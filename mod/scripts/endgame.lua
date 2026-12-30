-- Engineering Revolution: Ground Joint-Run Endgame Runtime
-- Repeatable 3-phase full-factory stress trial on er-joint-trial-hub:
--   Phase 1: Bulk Surge (iron, copper, steel, gears)
--   Phase 2: Precision & Thermal Load Switch (precision frames, processing units, steam, coolant)
--   Phase 3: Full Combined Peak (bulk + precision + high-energy matrix + engineering data + fluids)
-- Zero buildings destroyed on failure; records exact deficit_log diagnostics.
-- Each force earns its own first ground victory on completing tier 1.

local inspect = require("scripts.util.inspector")
local supply = require("scripts.util.trial_supply")

local M = {}
local bus = nil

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

local function get_eg()
  return bus.storage.get().endgame
end

local function tier_scale(tier)
  return tier == 3 and 4 or tier == 2 and 2 or 1
end

-- Keep IDs in the simulation and its logs. The inspector uses short names so
-- even the nine supplies at peak load fit in the same narrow column.
local SUPPLY_NAMES = {
  ["iron-plate"]            = { "er-advanced.supply-iron", "Iron plate" },
  ["copper-plate"]          = { "er-advanced.supply-copper", "Copper plate" },
  ["steel-plate"]           = { "er-advanced.supply-steel", "Steel plate" },
  ["iron-gear-wheel"]       = { "er-advanced.supply-gears", "Iron gears" },
  ["er-precision-frame"]    = { "er-advanced.supply-frame", "Precision frame" },
  ["processing-unit"]       = { "er-advanced.supply-cpu", "Processing unit" },
  ["er-high-energy-matrix"] = { "er-advanced.supply-matrix", "High-energy matrix" },
  ["er-engineering-data"]   = { "er-advanced.supply-data", "Engineering data card" },
  ["steam"]                 = { "er-advanced.supply-steam", "Steam" },
  ["er-thermal-coolant"]    = { "er-advanced.supply-coolant", "Thermal coolant" }
}

local function supply_name(name, localised)
  local entry = SUPPLY_NAMES[name]
  if not entry then return localised and { "er-advanced.supply-other" } or "Material" end
  return localised and { entry[1] } or entry[2]
end

local function join_supplies(parts, localised)
  if not localised then return table.concat(parts, ", ") end
  -- At most nine entries and eight separators, below the 20-parameter limit.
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
      -- Do not round a fractional fluid shortage up to an apparent full supply.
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

-- A pre-upgrade save has one global victory flag. Attribute known victories
-- only to their owner. Never use the global flag to lock out another force.
local function migrate_results(eg)
  if eg.forces then return end
  eg.forces = {}
  if not eg.victory_declared then return end
  local identified = false
  for _, rec in pairs(eg.hubs) do
    if rec.entity.valid and rec.status == "completed" and rec.tier == 1 then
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
  eg.trials_completed = eg.trials_completed or 0
  eg.running = eg.running or {}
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
          -- Preserve legacy progress, but take a fresh full second of power.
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
end

function M.on_forces_merged(event)
  local eg = get_eg()
  local src = eg.forces[event.source_name]
  if src then
    local dst = force_result(eg, event.destination)
    dst.wins = dst.wins + src.wins
    dst.victory = dst.victory or src.victory
    eg.forces[event.source_name] = nil
  end
  for unit in pairs(eg.running) do
    local rec = eg.hubs[unit]
    if rec and rec.owner == event.source_name then rec.owner = event.destination.name end
  end
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number and entity.name == "er-joint-trial-hub") then return end
  local eg = get_eg()
  eg.hubs[entity.unit_number] = {
    entity = entity, name = entity.name, status = "idle",
    tier = 1, phase = 1, phase_elapsed = 0,
    phase_duration = DEFAULT_PHASE_SECONDS, grace_window = DEFAULT_GRACE_SECONDS,
    deficit_streak = 0, phase_deficit_total = 0, deficit_log = {}
  }
end

function M.on_removed(_entity, unit_number)
  local eg = get_eg()
  local rec = eg.hubs[unit_number]
  if rec then
    supply.return_items(rec)
    eg.hubs[unit_number] = nil
    if eg.running then eg.running[unit_number] = nil end
  end
end

local function complete(eg, rec, tick)
  local force = rec.entity.force
  local result = force_result(eg, force)
  rec.status, rec.completed_tick = "completed", tick
  eg.trials_completed = (eg.trials_completed or 0) + 1
  result.wins = result.wins + 1
  close_trial(eg, rec)
  force.print({ "er-advanced.trial-won", tostring(rec.tier), tostring(result.wins) })
  if rec.tier == 1 and not result.victory then
    result.victory = true
    local ms = bus.modules.milestones
    if ms and ms.trigger then ms.trigger(force, "first_joint_trial_victory") end
    game.set_game_state{
      game_finished = true, player_won = true, can_continue = true,
      victorious_force = force
    }
  end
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

-- The dispatcher can call on_tick, update and remote.force_sync in the same
-- tick. Only count distinct sampled ticks, never extrapolate over a gap.
function M.on_tick(tick)
  local eg = get_eg()
  if not eg.running then M.on_configuration_changed() end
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

M.update = M.on_tick

-- ============================================================================
-- Inspector & Selection Overlay
-- ============================================================================

-- The three start buttons always use the default duration, even after a
-- shorter trial started by a scenario. Cache only immutable translation keys.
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

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-advanced")
  local eg = get_eg()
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

  -- Keep the original remote metrics in order. Append live supply and grace data.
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
    -- Normal running already shows the clock in the header. During shortages
    -- the header shows the streak instead, so keep the paused clock in view.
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
  if not (entity and entity.valid and entity.name == "er-joint-trial-hub") then
    return nil
  end
  local p = entity.position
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

return M
