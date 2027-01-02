-- Factorio: Megastructures — Aerospace Launch Complex & First-Rocket-Launch Victory Runtime (#38)
-- Modular 4-Building Ground Launch Complex:
--   1. er-rocket-assembly-bay     (5x5, 1.5 MW, manufactures er-rocket-stage & er-orbital-payload)
--   2. er-propellant-umbilical    (3x3, 600 kW, conditions fuel + water/cryo into er-conditioned-propellant)
--   3. er-launch-control-station  (3x3, 500 kW + R/G wire, arms er-launch-pad within 24 tiles & decodes telemetry)
--   4. er-launch-pad              (9x9 rocket-silo, integrates 20 stages + 2000 propellant + payload -> Launch!)
-- Victory Contract (#38, #40):
--   * First successful rocket launch from `er-launch-pad` achieves Ground Victory in Base / Quality-only;
--     in `? space-age`, celebrates the ground milestone & delivers downlink telemetry without overriding SA victory.

local build_aerospace_inspector = require("scripts.util.launch_inspector")

local M = {}
local bus = nil

local links = require("scripts.util.launch_links")
local is_entity_powered, is_circuit_disabled = links.powered, links.held

local AEROSPACE_ENTITIES = {
  ["er-rocket-assembly-bay"] = "bays",
  ["er-propellant-umbilical"] = "umbilicals",
  ["er-launch-control-station"] = "control_stations",
  ["er-launch-pad"] = "pads"
}

local function get_eg()
  return bus.storage.get().endgame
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
  local frec = launch_force_record(eg, force)
  frec.launches = (frec.launches or 0) + 1
  eg.rockets_launched = (eg.rockets_launched or 0) + 1

  local prec = silo.unit_number and eg.pads[silo.unit_number] or nil
  if prec then
    links.refresh(eg, prec)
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
    -- Demonstration factories keep producing without ending the scenario or
    -- interrupting the player with the freeplay victory dialog.
    if game.simulation or remote.interfaces.er_sandbox then return end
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
  if type(unit_or_force) == "number" then
    local prec = eg.pads[unit_or_force]
    if prec and prec.entity and prec.entity.valid then
      links.refresh(eg, prec)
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
      links.station_counts(eg, srec)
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

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_configuration_changed()
  local eg = get_eg()
  links.rebuild(eg)
end

function M.on_forces_merged(event)
  local eg = get_eg()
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
  links.update(eg)
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local bucket_key = AEROSPACE_ENTITIES[entity.name]
  if not bucket_key then return end
  local eg = get_eg()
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
    links.attach(eg, entity)
  end
end

function M.on_rotated(entity)
  if not (entity and entity.valid) then return end
  if AEROSPACE_ENTITIES[entity.name] then
    links.attach(get_eg(), entity)
  end
end

function M.on_removed(_entity, unit_number)
  local eg = get_eg()
  links.detach(eg, unit_number)
  eg.pads[unit_number], eg.control_stations[unit_number] = nil, nil
  eg.bays[unit_number], eg.umbilicals[unit_number] = nil, nil
end

function M.update()
  links.update(get_eg())
end

function M.get_inspector_data(unit_number, localised)
  return build_aerospace_inspector(get_eg(), unit_number, localised)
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
        radius = links.radius,
        color = { r = 0.35, g = 0.90, b = 0.55, a = 0.45 },
        width = 2.0,
        filled = false
      }
    }
    local station = eg.control_stations[entity.unit_number]
    for id in pairs(station and station.nearby or {}) do
      local rec = eg.pads[id]
      if rec and rec.entity.valid and rec.entity.force == entity.force then
        local active = rec.linked_station_unit == entity.unit_number and rec.arm_state == "armed"
        shapes[#shapes + 1] = {
          type = "line", from = p, to = rec.entity.position,
          color = active and { r = 0.35, g = 0.95, b = 0.55, a = 0.75 }
            or { r = 0.95, g = 0.70, b = 0.25, a = 0.55 },
          width = active and 2.5 or 1.5
        }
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
  end
  return nil
end

return M
