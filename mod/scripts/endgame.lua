-- Factorio: Megastructures — Aerospace Launch Complex & First-Rocket-Launch Victory Runtime (#38)
-- Modular 4-Building Ground Launch Complex:
--   1. er-rocket-assembly-bay     (5x5, 1.5 MW, manufactures er-rocket-stage & er-orbital-payload)
--   2. er-propellant-umbilical    (3x3, 600 kW, conditions fuel + water/cryo into er-conditioned-propellant)
--   3. er-launch-control-station  (3x3, 500 kW + R/G wire, arms er-launch-pad within 24 tiles & decodes telemetry)
--   4. er-launch-pad              (9x9 rocket-silo, integrates 20 stages + 2000 propellant + payload -> Launch!)
-- Victory Contract (#38, #40):
--   * First successful rocket launch from `er-launch-pad` achieves Ground Victory in Base / Quality-only;
--     in `? space-age`, celebrates the ground milestone & delivers downlink telemetry without overriding SA victory.
--   * Legacy `er-joint-trial-hub` is retired from victory blocking (kept functional & hidden for v0.1.0 save migration
--     and scenario/GUI backwards compatibility).

local inspect = require("scripts.util.inspector")
local supply = require("scripts.util.trial_supply")

local M = {}
local bus = nil

local LAUNCH_CONTROL_RADIUS = 24.0
local LAUNCH_CONTROL_R2 = LAUNCH_CONTROL_RADIUS * LAUNCH_CONTROL_RADIUS

local AEROSPACE_ENTITIES = {
  ["er-rocket-assembly-bay"] = "bays",
  ["er-propellant-umbilical"] = "umbilicals",
  ["er-launch-control-station"] = "control_stations",
  ["er-launch-pad"] = "pads"
}

local DEFAULT_PHASE_SECONDS = 60
local DEFAULT_GRACE_SECONDS = 15
local MAX_DEFICIT_LOG       = 30

local PHASES = {
  [1] = {
    name = "Bulk Surge",
    label = { "er-advanced.phase-bulk" },
    items = {
      { name = "iron-plate",      per_sec = 4 },
      { name = "copper-plate",    per_sec = 4 },
      { name = "steel-plate",     per_sec = 1 },
      { name = "iron-gear-wheel", per_sec = 2 }
    },
    fluids = {}
  },
  [2] = {
    name = "Precision & Thermal Load Switch",
    label = { "er-advanced.phase-thermal" },
    items = {
      { name = "er-precision-frame", per_sec = 1 },
      { name = "processing-unit",    per_sec = 1 }
    },
    fluids = {
      { name = "steam",              per_sec = 30 },
      { name = "er-thermal-coolant", per_sec = 20 }
    }
  },
  [3] = {
    name = "Full Combined Peak",
    label = { "er-advanced.phase-peak" },
    items = {
      { name = "iron-plate",            per_sec = 2 },
      { name = "copper-plate",          per_sec = 2 },
      { name = "steel-plate",           per_sec = 1 },
      { name = "er-precision-frame",    per_sec = 1 },
      { name = "processing-unit",       per_sec = 1 },
      { name = "er-high-energy-matrix", per_sec = 1 },
      { name = "er-engineering-data",   per_sec = 1 }
    },
    fluids = {
      { name = "steam",              per_sec = 30 },
      { name = "er-thermal-coolant", per_sec = 20 }
    }
  }
}

local function ensure_aerospace_tables(eg)
  if type(eg.hubs) ~= "table" then eg.hubs = {} end
  if type(eg.running) ~= "table" then eg.running = {} end
  if type(eg.bays) ~= "table" then eg.bays = {} end
  if type(eg.umbilicals) ~= "table" then eg.umbilicals = {} end
  if type(eg.control_stations) ~= "table" then eg.control_stations = {} end
  if type(eg.pads) ~= "table" then eg.pads = {} end
  if type(eg.launches_by_force) ~= "table" then eg.launches_by_force = {} end
  if eg.trials_completed == nil then eg.trials_completed = 0 end
  if eg.rockets_launched == nil then eg.rockets_launched = 0 end
  return eg
end

local function get_eg()
  return ensure_aerospace_tables(bus.storage.get().endgame)
end

local function launch_force_record(eg, force_or_name)
  local fname = type(force_or_name) == "string" and force_or_name or (force_or_name and force_or_name.name) or "player"
  local rec = eg.launches_by_force[fname]
  if not rec then
    rec = {
      launches = 0,
      victory = false,
      first_launch_tick = nil,
      telemetry_received = 0
    }
    eg.launches_by_force[fname] = rec
  end
  return rec
end

local function is_entity_powered(entity)
  if not (entity and entity.valid) then return false end
  local buf = entity.electric_buffer_size
  if not buf or buf <= 0 then return true end
  return (entity.energy or 0) > 1
end

local function is_circuit_disabled(entity)
  local cb = entity.get_control_behavior()
  if cb and cb.valid and cb.disabled then
    return true
  end
  return entity.status == defines.entity_status.disabled_by_control_behavior
end

-- Locate nearest Launch Control & Telemetry Center within 24 tiles on the same surface & force.
-- Returns: arm_state ("armed" | "station_circuit_hold" | "station_unpowered" | "no_station"), best_station_rec, best_dist
local function evaluate_pad_control_link(eg, pad_entity)
  local surf_idx = pad_entity.surface_index
  local fname = pad_entity.force.name
  local px, py = pad_entity.position.x, pad_entity.position.y

  local best_armed, best_armed_d2 = nil, math.huge
  local best_hold, best_hold_d2 = nil, math.huge
  local best_unpowered, best_unpowered_d2 = nil, math.huge

  for unit, srec in pairs(eg.control_stations) do
    local st = srec and srec.entity
    if not (st and st.valid) then
      eg.control_stations[unit] = nil
    elseif st.surface_index == surf_idx and st.force.name == fname then
      local dx = st.position.x - px
      local dy = st.position.y - py
      local d2 = dx * dx + dy * dy
      if d2 <= LAUNCH_CONTROL_R2 then
        local powered = is_entity_powered(st)
        local c_disabled = is_circuit_disabled(st) or st.disabled_by_script
        if powered and not c_disabled then
          if d2 < best_armed_d2 then
            best_armed, best_armed_d2 = srec, d2
          end
        elseif powered and c_disabled then
          if d2 < best_hold_d2 then
            best_hold, best_hold_d2 = srec, d2
          end
        else
          if d2 < best_unpowered_d2 then
            best_unpowered, best_unpowered_d2 = srec, d2
          end
        end
      end
    end
  end

  if best_armed then
    return "armed", best_armed, math.sqrt(best_armed_d2)
  elseif best_hold then
    return "station_circuit_hold", best_hold, math.sqrt(best_hold_d2)
  elseif best_unpowered then
    return "station_unpowered", best_unpowered, math.sqrt(best_unpowered_d2)
  end
  return "no_station", nil, nil
end

local function sync_launch_pads(eg)
  local diode = defines.entity_status_diode
  for _, srec in pairs(eg.control_stations) do
    srec.armed_pads = 0
    srec.pads_in_range = 0
  end

  for unit, prec in pairs(eg.pads) do
    local pad = prec and prec.entity
    if not (pad and pad.valid) then
      eg.pads[unit] = nil
    else
      local arm_state, srec, dist = evaluate_pad_control_link(eg, pad)
      prec.arm_state = arm_state
      prec.linked_station_unit = srec and srec.entity and srec.entity.valid and srec.entity.unit_number or nil
      prec.linked_station_dist = dist

      if srec then
        srec.pads_in_range = (srec.pads_in_range or 0) + 1
      end

      if arm_state == "armed" then
        if srec then srec.armed_pads = (srec.armed_pads or 0) + 1 end
        if pad.disabled_by_script then
          pad.disabled_by_script = false
        end
        local parts = pad.rocket_parts or 0
        local req = pad.prototype.rocket_parts_required or 20
        local prop = pad.get_fluid_count("er-conditioned-propellant")
        local in_inv = pad.get_inventory(defines.inventory.crafter_input)
        local stages = in_inv and in_inv.get_item_count("er-rocket-stage") or 0

        if not is_entity_powered(pad) then
          pad.custom_status = { diode = diode.red, label = { "er-advanced.no-power" } }
        elseif parts >= req or pad.rocket_silo_status == defines.rocket_silo_status.rocket_ready then
          pad.custom_status = { diode = diode.green, label = { "er-advanced.pad-custom-ready" } }
        elseif prop < 100 and (pad.crafting_progress or 0) == 0 then
          pad.custom_status = { diode = diode.yellow, label = { "er-advanced.pad-custom-no-propellant" } }
        elseif stages < 1 and (pad.crafting_progress or 0) == 0 then
          pad.custom_status = { diode = diode.yellow, label = { "er-advanced.pad-custom-no-stages" } }
        else
          pad.custom_status = {
            diode = diode.green,
            label = { "er-advanced.pad-custom-integrating", tostring(parts), tostring(req) }
          }
        end
      else
        if not pad.disabled_by_script then
          pad.disabled_by_script = true
        end
        if arm_state == "station_circuit_hold" then
          pad.custom_status = { diode = diode.yellow, label = { "er-advanced.pad-custom-circuit-hold" } }
        elseif arm_state == "station_unpowered" then
          pad.custom_status = { diode = diode.red, label = { "er-advanced.pad-custom-station-unpowered" } }
        else
          pad.custom_status = { diode = diode.red, label = { "er-advanced.pad-custom-no-station" } }
        end
      end
    end
  end
end

local function deliver_downlink_telemetry(srec, count)
  if not (srec and srec.entity and srec.entity.valid and prototypes.item["er-orbital-telemetry"]) then
    return 0
  end
  local st = srec.entity
  local rec_proto = st.get_recipe()
  local inserted = 0
  if rec_proto and (rec_proto.name == "er-decode-orbital-telemetry" or rec_proto.name == "er-telemetry-hardware-recovery") then
    local in_inv = st.get_inventory(defines.inventory.crafter_input)
    if in_inv then
      inserted = in_inv.insert({ name = "er-orbital-telemetry", count = count })
    end
  end
  if inserted < count then
    inserted = inserted + st.insert({ name = "er-orbital-telemetry", count = count - inserted })
  end
  if inserted > 0 then
    srec.telemetry_received = (srec.telemetry_received or 0) + inserted
  end
  return inserted
end

function M.on_rocket_launched(event)
  local silo = event and event.rocket_silo
  local rocket = event and event.rocket
  local force = (silo and silo.valid and silo.force) or (rocket and rocket.valid and rocket.force)
  if not (force and force.valid) then return end
  if not (silo and silo.valid and silo.name == "er-launch-pad") then return end

  local eg = get_eg()
  sync_launch_pads(eg)

  local frec = launch_force_record(eg, force)
  frec.launches = (frec.launches or 0) + 1
  eg.rockets_launched = (eg.rockets_launched or 0) + 1

  local prec = silo.unit_number and eg.pads[silo.unit_number] or nil
  if prec then
    prec.launches = (prec.launches or 0) + 1
    prec.last_launch_tick = game.tick
    local srec = prec.linked_station_unit and eg.control_stations[prec.linked_station_unit] or nil
    if srec then
      local delivered = deliver_downlink_telemetry(srec, 2)
      if delivered > 0 then
        frec.telemetry_received = (frec.telemetry_received or 0) + delivered
      end
    end
  end

  local ms = bus.modules and bus.modules.milestones
  if ms and ms.trigger then
    ms.trigger(force, "first_rocket_launch")
  end

  if not frec.victory then
    frec.victory = true
    frec.first_launch_tick = game.tick
    force.print({ "er-campaign.rocket-victory-notice", tostring(frec.launches) })
    if not (script.active_mods and script.active_mods["space-age"]) then
      game.set_game_state{
        game_finished = true,
        player_won = true,
        can_continue = true,
        victorious_force = force
      }
    end
  end
end

function M.get_aerospace_state(unit_or_force)
  local eg = get_eg()
  sync_launch_pads(eg)
  if type(unit_or_force) == "number" then
    local prec = eg.pads[unit_or_force]
    if prec and prec.entity and prec.entity.valid then
      local pad = prec.entity
      local frec = launch_force_record(eg, pad.force)
      return {
        kind = "pad",
        unit_number = unit_or_force,
        arm_state = prec.arm_state,
        disabled_by_script = pad.disabled_by_script,
        linked_station_unit = prec.linked_station_unit,
        linked_station_dist = prec.linked_station_dist,
        rocket_parts = pad.rocket_parts or 0,
        rocket_parts_required = pad.prototype.rocket_parts_required or 20,
        propellant = pad.get_fluid_count("er-conditioned-propellant"),
        launches = prec.launches or 0,
        force_launches = frec.launches or 0,
        force_victory = frec.victory == true
      }
    end
    local srec = eg.control_stations[unit_or_force]
    if srec and srec.entity and srec.entity.valid then
      return {
        kind = "control_station",
        unit_number = unit_or_force,
        powered = is_entity_powered(srec.entity),
        circuit_disabled = is_circuit_disabled(srec.entity),
        armed_pads = srec.armed_pads or 0,
        pads_in_range = srec.pads_in_range or 0,
        telemetry_received = srec.telemetry_received or 0
      }
    end
    return nil
  end
  local fname = type(unit_or_force) == "string" and unit_or_force or "player"
  local frec = launch_force_record(eg, fname)
  return {
    force = fname,
    launches = frec.launches or 0,
    victory = frec.victory == true,
    first_launch_tick = frec.first_launch_tick,
    telemetry_received = frec.telemetry_received or 0,
    total_rockets_launched = eg.rockets_launched or 0
  }
end

-- ============================================================================
-- Legacy v0.1.0 Joint-Run Trial Support (Non-Victory Migration & Scenario Safety)
-- ============================================================================

local function tier_scale(tier)
  return tier == 3 and 4 or tier == 2 and 2 or 1
end

local SUPPLY_NAMES = {
  ["iron-plate"]            = { "er-advanced.supply-iron", "Iron plate" },
  ["copper-plate"]          = { "er-advanced.supply-copper", "Copper plate" },
  ["steel-plate"]           = { "er-advanced.supply-steel", "Steel plate" },
  ["iron-gear-wheel"]       = { "er-advanced.supply-gears", "Iron gears" },
  ["er-precision-frame"]    = { "er-advanced.supply-frame", "Precision frame" },
  ["processing-unit"]       = { "er-advanced.supply-cpu", "Processing unit" },
  ["er-high-energy-matrix"] = { "er-advanced.supply-matrix", "High-energy matrix" },
  ["er-engineering-data"]   = { "er-engineering-data", "Engineering data card" },
  ["steam"]                 = { "er-advanced.supply-steam", "Steam" },
  ["er-thermal-coolant"]    = { "er-advanced.supply-coolant", "Thermal coolant" }
}
SUPPLY_NAMES["er-engineering-data"] = { "er-advanced.supply-data", "Engineering data card" }

local function supply_name(name, localised)
  local entry = SUPPLY_NAMES[name]
  if not entry then return localised and { "er-advanced.supply-other" } or "Material" end
  return localised and { entry[1] } or entry[2]
end

local function join_supplies(parts, localised)
  if not localised then return table.concat(parts, ", ") end
  local result = { "" }
  for i, part in ipairs(parts) do
    if i > 1 then result[#result + 1] = "  " end
    result[#result + 1] = part
  end
  return result
end

local function phase_demand(phase, scale, T, localised)
  local parts = {}
  for _, group in ipairs({ phase.items, phase.fluids }) do
    for _, entry in ipairs(group) do
      parts[#parts + 1] = T("supply-rate", "%s ×%s", supply_name(entry.name, localised),
        string.format("%.0f", entry.per_sec * scale))
    end
  end
  return join_supplies(parts, localised)
end

local function format_missing_list(missing, localised, compact)
  local T = inspect.translator(localised, "er-advanced")
  if not missing or #missing == 0 then return T("supply-none", "none") end
  local parts = {}
  for i, m in ipairs(missing) do
    if m.kind == "power" then
      parts[i] = T("supply-power", "Electric power (5 MW)")
    elseif m.kind == "recipe" then
      parts[i] = compact and T("supply-recipe-short", "Recipe reset")
        or T("supply-recipe", "Recipe changed. Restored the correct recipe. This second did not count.")
    elseif m.kind == "disabled" then
      parts[i] = compact and T("supply-disabled-short", "Hub disabled or frozen")
        or T("supply-disabled", "Check circuit conditions, research and freezing.")
    else
      local have = m.have or 0
      if localised and have < (m.need or 0) then have = math.floor(have * 10) / 10 end
      local ratio = string.format(localised and "%g/%.0f" or "%.0f/%.0f", have, m.need or 0)
      parts[i] = T("supply-gap", "%s (%s)", supply_name(m.name, localised), ratio)
    end
    if compact and #missing > 1 then
      return T("supply-more", "%s and %s more", parts[1], tostring(#missing - 1))
    end
  end
  return join_supplies(parts, localised)
end

local function refresh_trial_status(rec)
  local diode = defines.entity_status_diode
  local status
  if rec.status == "failed" then
    local failure = rec.last_failure
    status = {
      diode = diode.red,
      label = failure and { "er-advanced.trial-status-failed", tostring(failure.phase),
        format_missing_list(failure.missing, true, true) } or { "er-advanced.trial-failure-unknown" }
    }
  elseif rec.status == "completed" then
    status = { diode = diode.green, label = { "er-advanced.trial-status-complete", tostring(rec.tier) } }
  elseif rec.status == "running" then
    if (rec.deficit_streak or 0) > 0 then
      local last = rec.deficit_log and rec.deficit_log[#rec.deficit_log]
      local grace = rec.grace_window or DEFAULT_GRACE_SECONDS
      status = {
        diode = diode.yellow,
        label = { "er-advanced.trial-status-short", tostring(rec.deficit_streak), tostring(grace),
          tostring(rec.phase_deficit_total or 0), tostring(grace * 2), format_missing_list(last and last.missing, true, true) }
      }
    else
      status = {
        diode = (rec.phase_elapsed or 0) > 0 and diode.green or diode.yellow,
        label = { "er-advanced.trial-status", tostring(rec.tier), tostring(rec.phase),
          tostring(rec.phase_elapsed or 0), tostring(rec.phase_duration or DEFAULT_PHASE_SECONDS) }
      }
    end
  end
  rec.entity.custom_status = status
end

local function force_result(eg, force)
  local name = force.name
  local result = eg.forces[name]
  if not result then
    result = { wins = 0 }
    eg.forces[name] = result
  end
  return result
end

local function migrate_results(eg)
  ensure_aerospace_tables(eg)
  if eg.forces then return end
  eg.forces = {}
  if not eg.victory_declared then return end
  local identified = false
  for _, rec in pairs(eg.hubs) do
    if rec.entity and rec.entity.valid and rec.status == "completed" and rec.tier == 1 then
      local result = force_result(eg, rec.entity.force)
      result.victory = true
      result.wins = result.wins + 1
      identified = true
    end
  end
  if not identified then
    local records = bus.storage.get().milestones.unlocked or {}
    local owner, earliest
    for name, entries in pairs(records) do
      local tick = entries.first_joint_trial_victory
      if tick and game.forces[name] and (not earliest or tick < earliest) then
        owner, earliest = game.forces[name], tick
      end
    end
    local result = force_result(eg, owner or game.forces.player)
    result.victory, result.wins = true, 1
  end
  eg.victory_declared = nil
end

local function close_trial(eg, rec)
  eg.running[rec.entity.unit_number] = nil
  supply.finish(rec)
  rec.tick_accum = 0
end

function M.start_trial(unit_number, tier_or_opts, duration_override)
  local eg = get_eg()
  local rec = eg.hubs[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then
    return false, "Invalid Joint-Run Trial Hub"
  end
  if rec.status == "running" then return false, "Trial already running (abort first)" end

  local opts = type(tier_or_opts) == "table" and tier_or_opts or nil
  local requested = tier_or_opts
  if opts then requested = opts.tier end
  local tier = requested == nil and 1 or tonumber(requested)
  if not tier or tier ~= math.floor(tier) or tier < 1 or tier > 3 then
    return false, "Trial tier must be 1, 2 or 3"
  end
  local force = rec.entity.force
  if not eg.running or not eg.forces then M.on_configuration_changed() end
  local duration = (opts and (opts.duration_override or opts.phase_duration)) or duration_override
  local phase_dur = math.max(1, math.floor(tonumber(duration) or DEFAULT_PHASE_SECONDS))
  for i = 1, #PHASES do
    if not prototypes.recipe["er-joint-trial-t" .. tier .. "-p" .. i] then
      return false, "Trial phase recipe unavailable"
    end
  end
  local grace_sec = (phase_dur < DEFAULT_PHASE_SECONDS)
    and math.max(2, math.floor(phase_dur * 0.25)) or DEFAULT_GRACE_SECONDS

  rec.status = "running"
  rec.tier, rec.owner = tier, force.name
  rec.phase, rec.phase_elapsed = 1, 0
  rec.phase_duration, rec.grace_window = phase_dur, grace_sec
  rec.deficit_streak, rec.phase_deficit_total = 0, 0
  rec.deficit_log, rec.last_failure, rec.completed_tick = {}, nil, nil
  rec.started_tick, rec.last_trial_tick, rec.tick_accum = game.tick, game.tick, 0
  supply.begin(rec)
  eg.running[unit_number] = true
  refresh_trial_status(rec)
  force.print({ "er-advanced.trial-started", tostring(tier), PHASES[1].label,
    tostring(phase_dur), tostring(grace_sec), tostring(grace_sec * 2) })
  return true, "Trial started"
end

function M.abort_trial(unit_number)
  local eg = get_eg()
  local rec = eg.hubs[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then return false, "Invalid Joint-Run Trial Hub" end
  if rec.status ~= "running" then return false, "No trial currently running" end
  close_trial(eg, rec)
  rec.status = "idle"
  rec.deficit_streak, rec.phase_deficit_total = 0, 0
  rec.entity.custom_status = nil
  rec.entity.force.print({ "er-advanced.trial-aborted" })
  return true, "Trial aborted"
end

function M.on_gui_action(unit_number, action_id, player)
  if action_id == "start_trial_1" then
    return M.start_trial(unit_number, 1)
  elseif action_id == "start_trial_2" then
    return M.start_trial(unit_number, 2)
  elseif action_id == "start_trial_3" then
    return M.start_trial(unit_number, 3)
  elseif action_id == "collect_trial_items" then
    local rec = get_eg().hubs[unit_number]
    if rec and rec.entity.valid and rec.status ~= "running" then return supply.collect(rec, player) end
  elseif action_id == "abort_trial" then
    return M.abort_trial(unit_number)
  end
  return false
end

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  local eg = get_eg()
  migrate_results(eg)
end

function M.on_configuration_changed()
  local eg = get_eg()
  migrate_results(eg)
  eg.running = {}
  for unit, rec in pairs(eg.hubs) do
    if rec.entity and rec.entity.valid then
      if rec.status == "running" then
        if not rec.expected_recipe then
          rec.last_trial_tick, rec.tick_accum = game.tick, 0
          rec.owner = rec.entity.force.name
          if rec.tier >= 1 and rec.tier <= 3 and PHASES[rec.phase] then
            supply.begin(rec)
          else
            rec.tier, rec.phase = 1, 1
            M.abort_trial(unit)
          end
        end
        if rec.status == "running" then eg.running[unit] = true end
      end
      if rec.status ~= "idle" then refresh_trial_status(rec) end
    end
  end
  sync_launch_pads(eg)
end

function M.on_forces_merged(event)
  local eg = get_eg()
  if eg.forces then
    local src = eg.forces[event.source_name]
    if src then
      local dst = force_result(eg, event.destination)
      dst.wins = dst.wins + src.wins
      dst.victory = dst.victory or src.victory
      eg.forces[event.source_name] = nil
    end
  end
  local lsrc = eg.launches_by_force[event.source_name]
  if lsrc then
    local ldst = launch_force_record(eg, event.destination)
    ldst.launches = (ldst.launches or 0) + (lsrc.launches or 0)
    ldst.telemetry_received = (ldst.telemetry_received or 0) + (lsrc.telemetry_received or 0)
    ldst.victory = ldst.victory or lsrc.victory
    if lsrc.first_launch_tick and (not ldst.first_launch_tick or lsrc.first_launch_tick < ldst.first_launch_tick) then
      ldst.first_launch_tick = lsrc.first_launch_tick
    end
    eg.launches_by_force[event.source_name] = nil
  end
  for unit in pairs(eg.running) do
    local rec = eg.hubs[unit]
    if rec and rec.owner == event.source_name then rec.owner = event.destination.name end
  end
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local eg = get_eg()
  local bucket_key = AEROSPACE_ENTITIES[entity.name]
  if bucket_key then
    eg[bucket_key][entity.unit_number] = {
      entity = entity,
      name = entity.name,
      launches = 0,
      telemetry_received = 0,
      armed_pads = 0,
      pads_in_range = 0,
      arm_state = "no_station"
    }
    if entity.name == "er-launch-pad" or entity.name == "er-launch-control-station" then
      sync_launch_pads(eg)
    end
    return
  end

  if entity.name == "er-joint-trial-hub" then
    eg.hubs[entity.unit_number] = {
      entity = entity, name = entity.name, status = "idle",
      tier = 1, phase = 1, phase_elapsed = 0,
      phase_duration = DEFAULT_PHASE_SECONDS, grace_window = DEFAULT_GRACE_SECONDS,
      deficit_streak = 0, phase_deficit_total = 0, deficit_log = {}
    }
  end
end

function M.on_rotated(entity)
  if not (entity and entity.valid) then return end
  if AEROSPACE_ENTITIES[entity.name] then
    sync_launch_pads(get_eg())
  end
end

function M.on_removed(_entity, unit_number)
  local eg = get_eg()
  local need_pad_sync = false
  for _, bucket_key in pairs(AEROSPACE_ENTITIES) do
    if eg[bucket_key] and eg[bucket_key][unit_number] then
      if bucket_key == "pads" or bucket_key == "control_stations" then
        need_pad_sync = true
      end
      eg[bucket_key][unit_number] = nil
    end
  end
  if need_pad_sync then
    sync_launch_pads(eg)
  end

  local rec = eg.hubs[unit_number]
  if rec then
    supply.return_items(rec)
    eg.hubs[unit_number] = nil
    if eg.running then eg.running[unit_number] = nil end
  end
end

-- Legacy trial completion records force trial statistics ONLY; it NEVER blocks or triggers game victory (#38).
local function complete(eg, rec, tick)
  local force = rec.entity.force
  local result = force_result(eg, force)
  rec.status, rec.completed_tick = "completed", tick
  eg.trials_completed = (eg.trials_completed or 0) + 1
  result.wins = result.wins + 1
  if rec.tier == 1 then
    result.victory = true
  end
  close_trial(eg, rec)
  force.print({ "er-advanced.trial-won", tostring(rec.tier), tostring(result.wins) })
end

local function record_shortage(eg, rec, tick, missing)
  rec.deficit_streak = rec.deficit_streak + 1
  rec.phase_deficit_total = rec.phase_deficit_total + 1
  local limit = rec.grace_window * 2
  local entry = {
    tick = tick, phase = rec.phase, phase_name = PHASES[rec.phase].name,
    tier = rec.tier, elapsed = rec.phase_elapsed, missing = missing
  }
  rec.deficit_log[#rec.deficit_log + 1] = entry
  if #rec.deficit_log > MAX_DEFICIT_LOG then table.remove(rec.deficit_log, 1) end
  if rec.deficit_streak < rec.grace_window and rec.phase_deficit_total < limit then return end
  rec.status, rec.last_failure = "failed", entry
  close_trial(eg, rec)
  rec.entity.force.print({ "er-advanced.trial-lost", tostring(rec.tier), tostring(rec.phase),
    PHASES[rec.phase].label, tostring(rec.deficit_streak),
    tostring(rec.grace_window), tostring(rec.phase_deficit_total), tostring(limit), format_missing_list(missing, true) })
end

local function settle_second(eg, rec, tick)
  local ok, missing = supply.settle(rec, PHASES[rec.phase], tier_scale(rec.tier))
  if ok then
    rec.deficit_streak = 0
    rec.phase_elapsed = rec.phase_elapsed + 1
    if rec.phase_elapsed >= rec.phase_duration then
      rec.phase = rec.phase + 1
      rec.phase_elapsed, rec.phase_deficit_total = 0, 0
      if rec.phase > #PHASES then
        complete(eg, rec, tick)
      else
        supply.phase(rec)
        rec.entity.force.print({ "er-advanced.trial-advanced", tostring(rec.tier), tostring(rec.phase), PHASES[rec.phase].label })
      end
    end
  else
    record_shortage(eg, rec, tick, missing)
  end
  refresh_trial_status(rec)
end

function M.on_tick(tick)
  local eg = get_eg()
  if not eg.running or not eg.forces then M.on_configuration_changed() end
  for unit in pairs(eg.running) do
    local rec = eg.hubs[unit]
    if not (rec and rec.entity and rec.entity.valid) then
      eg.running[unit], eg.hubs[unit] = nil, nil
    elseif rec.owner ~= rec.entity.force.name then
      M.abort_trial(unit)
    elseif tick > rec.last_trial_tick then
      rec.last_trial_tick = tick
      supply.sample(rec)
      rec.tick_accum = rec.tick_accum + 1
      if rec.tick_accum == 60 then
        rec.tick_accum = 0
        settle_second(eg, rec, tick)
      end
    end
  end
end

function M.update(tick, _dt_ticks)
  local eg = get_eg()
  sync_launch_pads(eg)
  if tick then M.on_tick(tick) end
end

-- ============================================================================
-- Inspector & Selection Overlay (4 Aerospace Complex Buildings + Legacy Hub)
-- ============================================================================

local trial_previews = {}

local function buffer_value(rec, index, name, T, localised)
  local e = rec.entity
  local amount = e.get_fluid_count(name)
  if not localised then return string.format("%.0f / 1000", amount) end
  local held = rec.staged_fluids and rec.staged_fluids[name]
  if index > e.fluids_count then
    return held and T("trial-held", "%s in reserve", string.format("%.0f", held.amount)) or T("trial-empty-port", "Offline")
  end
  return string.format("%.0f / %.0f", amount, e.get_fluid_capacity(index))
end

local function diagnosis(missing, failed, T, localised)
  local first = missing and missing[1]
  if localised and first then
    if first.kind == "power" then return T("trial-supply-power", "Keep 5 MW available continuously.") end
    if first.kind == "recipe" or first.kind == "disabled" then
      return T("trial-cause", "Interrupted: %s", format_missing_list(missing, true))
    end
  end
  local details = format_missing_list(missing, localised)
  return failed and T("trial-failure-details", "Failure Deficit: %s", details)
    or T("trial-missing", "Shortage: %s", details)
end

local function build_aerospace_inspector(eg, unit_number, localised)
  local T = inspect.translator(localised, "er-advanced")

  -- 1. Modular Heavy Launch Pad (9x9 rocket-silo)
  local prec = eg.pads[unit_number]
  if prec and prec.entity and prec.entity.valid then
    sync_launch_pads(eg)
    local pad = prec.entity
    local frec = launch_force_record(eg, pad.force)
    local parts = pad.rocket_parts or 0
    local req = pad.prototype.rocket_parts_required or 20
    local prop = pad.get_fluid_count("er-conditioned-propellant")
    local in_inv = pad.get_inventory(defines.inventory.crafter_input)
    local stages = in_inv and in_inv.get_item_count("er-rocket-stage") or 0
    local cargo_inv = pad.get_inventory(defines.inventory.rocket_silo_rocket)
    local has_payload = cargo_inv and (not cargo_inv.is_empty()) or false

    local status_level = "ok"
    local status_text
    local bottlenecks = {}

    if prec.arm_state == "no_station" then
      status_level = "error"
      status_text = T("pad-status-no-station", "Unarmed — No Launch Control Center within 24 tiles")
      bottlenecks[1] = T("pad-hint-no-station", "Build and power a Launch Control & Telemetry Center within 24 tiles to arm launch readiness.")
    elseif prec.arm_state == "station_unpowered" then
      status_level = "error"
      status_text = T("pad-status-station-unpowered", "Unarmed — Launch Control Center has no electric power")
      bottlenecks[1] = T("pad-hint-station-unpowered", "Supply 500 kW electric power to the nearby Launch Control & Telemetry Center.")
    elseif prec.arm_state == "station_circuit_hold" then
      status_level = "warn"
      status_text = T("pad-status-circuit-hold", "Launch Hold — Disabled by circuit at Launch Control Center")
      bottlenecks[1] = T("pad-hint-circuit-hold", "Clear the circuit hold condition on the Launch Control & Telemetry Center to resume countdown.")
    elseif not is_entity_powered(pad) then
      status_level = "error"
      status_text = T("no-power", "No power")
      bottlenecks[1] = T("pad-hint-power", "Connect the Launch Pad to the electric grid (1.2 MW integration / 4.0 MW launch).")
    elseif parts >= req or pad.rocket_silo_status == defines.rocket_silo_status.rocket_ready then
      status_level = "ok"
      if has_payload then
        status_text = T("pad-status-launching", "Armed — Orbital vehicle fueled & launching")
      else
        status_text = T("pad-status-ready", "Armed — Vehicle 100% integrated (awaiting payload)")
        bottlenecks[1] = T("pad-hint-payload", "Insert an Orbital Telemetry Payload (or space platform pack) to launch.")
      end
    elseif prop < 100 and (pad.crafting_progress or 0) == 0 then
      status_level = "warn"
      status_text = T("pad-status-no-propellant", "Armed — Waiting for Conditioned Rocket Propellant")
      bottlenecks[1] = T("pad-hint-propellant", "Pipe Conditioned Rocket Propellant from a Propellant Umbilical Tower into the South, West or East flange.")
    elseif stages < 1 and (pad.crafting_progress or 0) == 0 then
      status_level = "warn"
      status_text = T("pad-status-no-stages", "Armed — Waiting for Modular Rocket Stages")
      bottlenecks[1] = T("pad-hint-stages", "Feed Modular Rocket Stages from a Rocket Stage Assembly Bay.")
    else
      status_level = "ok"
      status_text = T("pad-status-integrating", "Armed — Integrating rocket stages (%s / %s)", tostring(parts), tostring(req))
    end

    local link_val = prec.linked_station_dist
      and T("pad-link-dist", "%.1f / 24 tiles", string.format("%.1f", prec.linked_station_dist))
      or T("pad-link-none", "None (max 24 tiles)")

    local metrics = {
      { label = T("pad-metric-control", "Launch Control Link"), value = link_val },
      { label = T("pad-metric-stages", "Stage Integration"), value = string.format("%d / %d", parts, req) },
      { label = T("pad-metric-propellant", "Conditioned Propellant"), value = string.format("%.0f / 2000", prop) },
      { label = T("pad-metric-launches", "Rockets Launched"), value = tostring(frec.launches or 0) },
      { label = T("trial-victory", "Ground Victory"), value = frec.victory and T("trial-won-yes", "Yes") or T("trial-won-no", "No") }
    }
    return {
      title = { "entity-name.er-launch-pad" },
      domain = "endgame",
      status_text = status_text,
      status_level = status_level,
      metrics = metrics,
      bottlenecks = bottlenecks
    }
  end

  -- 2. Launch Control & Telemetry Center (3x3)
  local srec = eg.control_stations[unit_number]
  if srec and srec.entity and srec.entity.valid then
    sync_launch_pads(eg)
    local st = srec.entity
    local frec = launch_force_record(eg, st.force)
    local powered = is_entity_powered(st)
    local c_disabled = is_circuit_disabled(st)
    local status_level, status_text
    local bottlenecks = {}
    if not powered then
      status_level = "error"
      status_text = T("no-power", "No power")
      bottlenecks[1] = T("pad-hint-station-unpowered", "Supply 500 kW electric power to arm nearby Launch Pads.")
    elseif c_disabled then
      status_level = "warn"
      status_text = T("circuit-off", "Disabled by circuit")
      bottlenecks[1] = T("pad-hint-circuit-hold", "Circuit hold active — linked Launch Pads are safely paused.")
    elseif (srec.armed_pads or 0) > 0 then
      status_level = "ok"
      status_text = T("ctrl-status-arming", "Telemetry Lock — Arming %s Launch Pad(s)", tostring(srec.armed_pads))
    else
      status_level = "warn"
      status_text = T("ctrl-status-standby", "Standby — No Launch Pad within 24 tiles")
      bottlenecks[1] = T("ctrl-hint-place-pad", "Place a Modular Heavy Launch Pad within 24 tiles of this telemetry center.")
    end
    return {
      title = { "entity-name.er-launch-control-station" },
      domain = "endgame",
      status_text = status_text,
      status_level = status_level,
      metrics = {
        { label = T("ctrl-metric-pads", "Armed Launch Pads (24 tiles)"), value = string.format("%d / %d", srec.armed_pads or 0, srec.pads_in_range or 0) },
        { label = T("ctrl-metric-telemetry", "Orbital Downlinks Received"), value = tostring(srec.telemetry_received or 0) },
        { label = T("pad-metric-launches", "Rockets Launched"), value = tostring(frec.launches or 0) }
      },
      bottlenecks = bottlenecks
    }
  end

  -- 3. Propellant Umbilical Tower (3x3)
  local urec = eg.umbilicals[unit_number]
  if urec and urec.entity and urec.entity.valid then
    local umb = urec.entity
    local rec_proto = umb.get_recipe()
    local out_prop = umb.get_fluid_count("er-conditioned-propellant")
    local powered = is_entity_powered(umb)
    local status_level = (not powered and "error") or (rec_proto and "ok" or "warn")
    local status_text = (not powered and T("no-power", "No power"))
      or (rec_proto and T("umb-status-active", "Conditioning rocket propellant") or T("select-recipe", "Select a recipe"))
    local bottlenecks = {}
    if not rec_proto then
      bottlenecks[1] = T("umb-hint-recipe", "Select standard propellant conditioning (rocket fuel + water) or cryogenic 2× conditioning.")
    end
    return {
      title = { "entity-name.er-propellant-umbilical" },
      domain = "endgame",
      status_text = status_text,
      status_level = status_level,
      metrics = {
        { label = T("pad-metric-propellant", "Conditioned Propellant"), value = string.format("%.0f / 1000", out_prop) },
        { label = T("umb-metric-batches", "Batches Conditioned"), value = tostring(umb.products_finished or 0) }
      },
      bottlenecks = bottlenecks
    }
  end

  -- 4. Rocket Stage Assembly Bay (5x5)
  local brec = eg.bays[unit_number]
  if brec and brec.entity and brec.entity.valid then
    local bay = brec.entity
    local rec_proto = bay.get_recipe()
    local lube = bay.get_fluid_count("lubricant")
    local powered = is_entity_powered(bay)
    local status_level = (not powered and "error") or (rec_proto and "ok" or "warn")
    local status_text = (not powered and T("no-power", "No power"))
      or (rec_proto and T("bay-status-active", "Fabricating aerospace hardware") or T("select-recipe", "Select a recipe"))
    local bottlenecks = {}
    if not rec_proto then
      bottlenecks[1] = T("bay-hint-recipe", "Select Modular Rocket Stage or Orbital Telemetry Payload assembly.")
    end
    return {
      title = { "entity-name.er-rocket-assembly-bay" },
      domain = "endgame",
      status_text = status_text,
      status_level = status_level,
      metrics = {
        { label = T("bay-metric-lube", "Hydraulic Lubricant"), value = string.format("%.0f / 1000", lube) },
        { label = T("bay-metric-built", "Assemblies Completed"), value = tostring(bay.products_finished or 0) }
      },
      bottlenecks = bottlenecks
    }
  end

  return nil
end

function M.get_inspector_data(unit_number, localised)
  local eg = get_eg()
  local aero_info = build_aerospace_inspector(eg, unit_number, localised)
  if aero_info then return aero_info end

  local T = inspect.translator(localised, "er-advanced")
  local rec = eg.hubs[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then return nil end

  local result = eg.forces and eg.forces[rec.entity.force.name] or {}
  local tier = tostring(rec.tier or 1)
  local scale = tier_scale(rec.tier)
  local wins = tostring(localised and (result.wins or 0) or eg.trials_completed or 0)
  local phase = rec.phase or 1
  local elapsed = tostring(rec.phase_elapsed or 0)
  local duration = tostring(rec.phase_duration or DEFAULT_PHASE_SECONDS)
  local grace = rec.grace_window or DEFAULT_GRACE_SECONDS
  local streak = tostring(rec.deficit_streak or 0)
  local total = tostring(rec.phase_deficit_total or 0)
  local status_text, status_level
  local bottlenecks, actions = {}, {}

  if rec.status == "running" then
    local pdef = PHASES[phase] or PHASES[1]
    local name = localised and pdef.label or pdef.name
    if (rec.deficit_streak or 0) > 0 then
      status_level = "warn"
      status_text = T("trial-shortage", "Phase %s/3 (%s) — DEFICIT %s/%ss", tostring(phase), name, streak, tostring(grace))
      local last = rec.deficit_log and rec.deficit_log[#rec.deficit_log]
      if last then
        bottlenecks[1] = diagnosis(last.missing, false, T, localised)
      end
    else
      status_level = (rec.phase_elapsed or 0) > 0 and "ok" or "warn"
      status_text = T("trial-running", "Phase %s/3: %s (%s/%ss)", tostring(phase), name, elapsed, duration)
    end
    actions[1] = { id = "abort_trial", caption = T("trial-abort", "Abort Trial") }
  else
    if rec.status == "failed" then
      status_level = "error"
      local lf = rec.last_failure
      if lf and PHASES[lf.phase] then
        phase = lf.phase
        local name = localised and PHASES[phase].label or lf.phase_name or PHASES[phase].name
        status_text = T("trial-failure", "Failed in Phase %s (%s) — Ready to Retry", tostring(phase), name)
        bottlenecks[1] = diagnosis(lf.missing, true, T, localised)
      else
        status_text = T("trial-failure-unknown", "Last Trial Failed — Ready to Retry")
      end
    elseif rec.status == "completed" then
      status_level = "ok"
      status_text = T("trial-complete", "Tier %s Complete! (Total Wins: %s)", tier, wins)
    else
      status_level = "warn"
      status_text = T("trial-standby", "Standby (Total Wins: %s)", wins)
      bottlenecks[1] = T("trial-prepare", "Connect Bulk + Precision + High-Energy lines + Steam & Thermal Coolant, then Start Trial")
    end
    actions[1] = { id = "start_trial_1", caption = rec.status == "completed"
      and T("trial-replay", "Replay Tier 1") or T("trial-start-1", "Start Trial Tier 1") }
    actions[2] = { id = "start_trial_2", caption = T("trial-start-2", "Start Trial Tier 2") }
    actions[3] = { id = "start_trial_3", caption = T("trial-start-3", "Start Trial Tier 3") }
    if localised then
      for rank, action in ipairs(actions) do
        if not trial_previews[rank] then
          local rate = tier_scale(rank)
          trial_previews[rank] = T("trial-preview",
            "Tier %s, 5 MW, %s s per phase. Per second: 1) %s  2) %s  3) %s. Shortage limits: %s s consecutive, %s s total.",
            tostring(rank), tostring(DEFAULT_PHASE_SECONDS), phase_demand(PHASES[1], rate, T, true),
            phase_demand(PHASES[2], rate, T, true), phase_demand(PHASES[3], rate, T, true),
            tostring(DEFAULT_GRACE_SECONDS), tostring(DEFAULT_GRACE_SECONDS * 2))
        end
        action.tooltip = trial_previews[rank]
      end
    end
    local leftovers = 0
    for _, stack in pairs(rec.staged_items or {}) do leftovers = leftovers + stack.count end
    if leftovers > 0 then
      actions[#actions + 1] = {
        id = "collect_trial_items",
        caption = T("trial-collect", "Collect leftovers (%s)", tostring(leftovers)),
        tooltip = T("trial-auto-reuse", "The next trial reuses these items automatically. Collect them to move them to your inventory.")
      }
    end
  end

  local tier_label = T("trial-tier", "Current Tier")
  local tier_value = T("trial-scale", "Tier %s (%sx throughput)", tier, string.format("%d", scale))
  local metrics = {
    { label = tier_label, value = tier_value },
    { label = T("trial-steam", "Steam Buffer"), value = buffer_value(rec, 1, "steam", T, localised) },
    { label = T("trial-coolant", "Coolant Buffer"), value = buffer_value(rec, 2, "er-thermal-coolant", T, localised) }
  }
  local active_phase = rec.status == "running" or rec.status == "failed"
  if not localised or active_phase then
    table.insert(metrics, 1, { label = T("trial-wins", "Trials Completed"), value = wins })
  end
  if active_phase then
    if not localised or rec.status == "failed" or (rec.deficit_streak or 0) > 0 then
      metrics[#metrics + 1] = {
        label = T("trial-progress", "Phase Progress"),
        value = T("trial-time", "Phase %s/3 — %s / %ss", tostring(phase), elapsed, duration)
      }
    end
    metrics[#metrics + 1] = {
      label = T("trial-streak", "Consecutive Deficit"),
      value = T("trial-seconds", "%s / %ss", streak, tostring(grace))
    }
    metrics[#metrics + 1] = {
      label = T("trial-total", "Phase Deficit Total"),
      value = T("trial-seconds", "%s / %ss", total, tostring(grace * 2))
    }
  end
  for i, pdef in ipairs(PHASES) do
    local upcoming = rec.status == "running" and i == phase + 1
    if not active_phase or i == phase or upcoming then
      metrics[#metrics + 1] = {
        label = upcoming and T("trial-next", "Next phase per second") or T("trial-supply", "Phase %s per second", tostring(i)),
        value = phase_demand(pdef, scale, T, localised)
      }
    end
  end
  if not localised then
    metrics[#metrics + 1] = { label = T("trial-force-wins", "Force Trials Completed"), value = tostring(result.wins or 0) }
    metrics[#metrics + 1] = { label = T("trial-victory", "Ground Victory"),
      value = result.victory and T("trial-won-yes", "Yes") or T("trial-won-no", "No") }
  end

  return {
    title = { "entity-name.er-joint-trial-hub" },
    domain = "endgame",
    status_text = status_text,
    status_level = status_level,
    metrics = metrics,
    bottlenecks = bottlenecks,
    actions = actions
  }
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  local eg = get_eg()
  local p = entity.position

  if entity.name == "er-launch-control-station" then
    local shapes = {
      {
        type = "circle",
        target = p,
        radius = LAUNCH_CONTROL_RADIUS,
        color = { r = 0.35, g = 0.90, b = 0.55, a = 0.45 },
        width = 2.0,
        filled = false
      }
    }
    for _, prec in pairs(eg.pads) do
      local pad = prec and prec.entity
      if pad and pad.valid and pad.surface_index == entity.surface_index and pad.force.name == entity.force.name then
        local dx, dy = pad.position.x - p.x, pad.position.y - p.y
        if dx * dx + dy * dy <= LAUNCH_CONTROL_R2 then
          shapes[#shapes + 1] = {
            type = "line",
            from = p,
            to = pad.position,
            color = { r = 0.35, g = 0.95, b = 0.55, a = 0.75 },
            width = 2.5
          }
        end
      end
    end
    return shapes
  elseif entity.name == "er-launch-pad" then
    local prec = eg.pads[entity.unit_number]
    local armed = prec and prec.arm_state == "armed"
    local col = armed and { r = 0.35, g = 0.95, b = 0.55, a = 0.75 } or { r = 1.00, g = 0.35, b = 0.25, a = 0.75 }
    local shapes = {
      {
        type = "rectangle",
        left_top = { x = p.x - 4.6, y = p.y - 4.6 },
        right_bottom = { x = p.x + 4.6, y = p.y + 4.6 },
        color = col,
        width = 2.5,
        filled = false
      }
    }
    local srec = prec and prec.linked_station_unit and eg.control_stations[prec.linked_station_unit] or nil
    if srec and srec.entity and srec.entity.valid then
      shapes[#shapes + 1] = {
        type = "line",
        from = p,
        to = srec.entity.position,
        color = col,
        width = 2.5
      }
    end
    return shapes
  elseif entity.name == "er-joint-trial-hub" then
    return {
      {
        type = "rectangle",
        left_top = { x = p.x - 2.6, y = p.y - 2.6 },
        right_bottom = { x = p.x + 2.6, y = p.y + 2.6 },
        color = { r = 1.00, g = 0.85, b = 0.30, a = 0.70 },
        width = 2.5,
        filled = false
      }
    }
  end
  return nil
end

return M
