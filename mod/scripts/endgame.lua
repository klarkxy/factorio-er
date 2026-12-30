-- Engineering Revolution: Ground Joint-Run Endgame Runtime
-- Repeatable 3-phase full-factory stress trial on er-joint-trial-hub:
--   Phase 1: Bulk Surge (iron, copper, steel, gears)
--   Phase 2: Precision & Thermal Load Switch (precision frames, processing units, steam, coolant)
--   Phase 3: Full Combined Peak (bulk + precision + high-energy matrix + engineering data + fluids)
-- Zero buildings destroyed on failure; records exact deficit_log diagnostics.
-- Tier 1 completion announces victory and calls game.set_game_state(player_won=true, can_continue=true).

local M = {}
local bus = nil

local DEFAULT_PHASE_SECONDS = 60
local DEFAULT_GRACE_SECONDS = 15
local MAX_DEFICIT_LOG       = 30

local PHASES = {
  [1] = {
    name = "Bulk Surge",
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
  local t = math.max(1, math.floor(tonumber(tier) or 1))
  return 2 ^ (t - 1)
end

local function format_missing_list(missing)
  if not missing or #missing == 0 then return "none" end
  local parts = {}
  for i = 1, #missing do
    local m = missing[i]
    if m.kind == "power" then
      parts[#parts + 1] = "Electric power (5 MW)"
    else
      parts[#parts + 1] = string.format("%s (%.0f/%.0f)", m.name, m.have or 0, m.need or 0)
    end
  end
  return table.concat(parts, ", ")
end

local function consume_entity_fluid(ent, fluid_name, amount)
  local remaining = amount or 0
  if remaining <= 0 then return 0 end
  local fc = ent.fluids_count or 0
  local removed_total = 0
  for i = 1, fc do
    if remaining <= 0 then break end
    local f = ent.get_fluid(i)
    if f and f.name == fluid_name and (f.amount or 0) > 0 then
      local take = math.min(remaining, f.amount)
      local res = ent.remove_fluid(i, take)
      local taken = (type(res) == "table" and res.amount) or (type(res) == "number" and res) or 0
      removed_total = removed_total + taken
      remaining = remaining - taken
    end
  end
  return removed_total
end

local function phase_recipe_name(tier, phase)
  local clamped_t = math.max(1, math.min(3, math.floor(tier or 1)))
  local clamped_p = math.max(1, math.min(3, math.floor(phase or 1)))
  local per_phase = "er-joint-trial-t" .. tostring(clamped_t) .. "-p" .. tostring(clamped_p)
  if prototypes and prototypes.recipe and prototypes.recipe[per_phase] then
    return per_phase, true
  end
  local legacy = "er-joint-trial-tier-" .. tostring(clamped_t)
  if prototypes and prototypes.recipe and prototypes.recipe[legacy] then
    return legacy, false
  end
  return nil, false
end

local function stage_returned_items(rec, returned)
  if not returned then return end
  rec.staged_items = rec.staged_items or {}
  for _, stack in ipairs(returned) do
    if stack and stack.name and (stack.count or 0) > 0 then
      local q = stack.quality or "normal"
      local key = stack.name .. "\0" .. q
      local entry = rec.staged_items[key]
      if entry then
        entry.count = entry.count + stack.count
      else
        rec.staged_items[key] = { name = stack.name, quality = q, count = stack.count }
      end
    end
  end
end

local function restore_staged_items_for_recipe(rec)
  local ent = rec.entity
  if not (ent and ent.valid and rec.staged_items) then return end
  local inv = ent.get_inventory(defines.inventory.crafter_input)
  if not inv then return end
  for key, entry in pairs(rec.staged_items) do
    if type(entry) == "table" and (entry.count or 0) > 0 then
      local inserted = inv.insert({ name = entry.name, quality = entry.quality, count = entry.count })
      if inserted and inserted > 0 then
        entry.count = entry.count - inserted
        if entry.count <= 0 then
          rec.staged_items[key] = nil
        end
      end
    else
      rec.staged_items[key] = nil
    end
  end
end

local function flush_staged_items(rec)
  if not (rec and rec.staged_items) then return end
  local ent = rec.entity
  if ent and ent.valid and ent.surface and ent.surface.valid then
    local surf = ent.surface
    local pos = ent.position
    for _, entry in pairs(rec.staged_items) do
      if type(entry) == "table" and (entry.count or 0) > 0 then
        pcall(function()
          surf.spill_item_stack{
            position = pos,
            stack = { name = entry.name, quality = entry.quality, count = entry.count },
            enable_looted = false,
            allow_belts = false
          }
        end)
      end
    end
  end
  rec.staged_items = {}
end

local function assign_phase_recipe(rec, tier, phase)
  local ent = rec.entity
  if not (ent and ent.valid) then return end
  local rname = phase_recipe_name(tier, phase)
  if not rname then return end
  local cur = ent.get_recipe()
  if not cur or cur.name ~= rname then
    local ok, returned = pcall(function()
      return ent.set_recipe(rname)
    end)
    if ok then
      stage_returned_items(rec, returned)
    end
  end
  restore_staged_items_for_recipe(rec)
  -- Snapshot crafting counters after recipe transition so crafting_progress reset never yields negative delta_work
  rec.last_products = ent.products_finished or 0
  rec.last_progress = ent.crafting_progress or 0
  rec.last_total_work = rec.last_products + rec.last_progress
end

local function clear_hub_recipe(rec)
  local ent = rec.entity
  if ent and ent.valid then
    local ok, returned = pcall(function()
      return ent.set_recipe(nil)
    end)
    if ok then
      stage_returned_items(rec, returned)
    end
  end
  flush_staged_items(rec)
end

local function get_recipe_trial_info(recipe)
  if not (recipe and recipe.name) then return nil, nil end
  local t, p = recipe.name:match("^er%-joint%-trial%-t(%d+)%-p(%d+)$")
  if t and p then
    return tonumber(t), tonumber(p)
  end
  local legacy_t = recipe.name:match("^er%-joint%-trial%-tier%-(%d+)$")
  if legacy_t then
    return tonumber(legacy_t), nil
  end
  return nil, nil
end

local function evaluate_phase_second(hub_rec, tick)
  local ent = hub_rec.entity
  local phase_def = PHASES[hub_rec.phase]
  local scale = tier_scale(hub_rec.tier)
  local missing = {}

  -- 1. Must be powered
  if (ent.energy or 0) <= 0 then
    missing[#missing + 1] = { kind = "power", name = "electric-power", have = 0, need = 5e6 }
    return false, missing
  end

  -- 2. Native crafting check: MUST match active trial tier AND current phase (when per-phase recipes exist)!
  local recipe = ent.get_recipe()
  local recipe_tier, recipe_phase = get_recipe_trial_info(recipe)
  local _, has_per_phase = phase_recipe_name(hub_rec.tier, hub_rec.phase)
  local cur_products = ent.products_finished or 0
  local cur_progress = ent.crafting_progress or 0
  local total_work = cur_products + cur_progress
  local delta_products = cur_products - (hub_rec.last_products or cur_products)
  local delta_work = total_work - (hub_rec.last_total_work or total_work)
  hub_rec.last_products = cur_products
  hub_rec.last_progress = cur_progress
  hub_rec.last_total_work = total_work

  local tier_matches = (recipe_tier ~= nil and recipe_tier >= math.min(3, hub_rec.tier))
  local phase_matches = (not has_per_phase) or (recipe_phase == hub_rec.phase)
  local min_delta_work = 0.19
  if recipe and recipe.energy and recipe.energy > 0 and recipe_tier then
    local tier_ratio = tier_scale(hub_rec.tier) / tier_scale(recipe_tier)
    min_delta_work = (1.0 / recipe.energy) * tier_ratio * 0.95
  end
  local actively_advancing = tier_matches
    and phase_matches
    and (delta_work >= min_delta_work)
    and ent.status ~= defines.entity_status.no_ingredients
    and ent.status ~= defines.entity_status.item_ingredient_shortage
    and ent.status ~= defines.entity_status.fluid_ingredient_shortage

  if actively_advancing then
    -- Always verify Phases 2 & 3 maintain full per-second fluid reserves (even on batch completion ticks)
    if #phase_def.fluids > 0 then
      for _, fl in ipairs(phase_def.fluids) do
        local need = fl.per_sec * scale
        local have = ent.get_fluid_count(fl.name)
        if have < need then
          missing[#missing + 1] = { kind = "fluid", name = fl.name, have = have, need = need }
        end
      end
      if #missing > 0 then
        return false, missing
      end
    end
    return true, missing
  end

  -- 3. Fallback / Direct delivery evaluation from Hub input inventory & fluid inputs
  local input_inv = ent.get_inventory(defines.inventory.crafter_input)
  local item_checks = {}
  for _, it in ipairs(phase_def.items) do
    local need = it.per_sec * scale
    local have = input_inv and input_inv.get_item_count(it.name) or 0
    if have < need then
      missing[#missing + 1] = { kind = "item", name = it.name, have = have, need = need }
    else
      item_checks[#item_checks + 1] = { name = it.name, count = need }
    end
  end

  local fluid_checks = {}
  for _, fl in ipairs(phase_def.fluids) do
    local need = fl.per_sec * scale
    local have = ent.get_fluid_count(fl.name)
    if have < need then
      missing[#missing + 1] = { kind = "fluid", name = fl.name, have = have, need = need }
    else
      fluid_checks[#fluid_checks + 1] = { name = fl.name, amount = need }
    end
  end

  if #missing > 0 then
    return false, missing
  end

  -- Consume this second's sustained throughput cleanly and verify actual removed quantities
  if input_inv then
    for _, ic in ipairs(item_checks) do
      local removed = input_inv.remove({ name = ic.name, count = ic.count })
      if (removed or 0) < ic.count then
        missing[#missing + 1] = { kind = "item", name = ic.name, have = removed or 0, need = ic.count }
      end
    end
  end
  for _, fc in ipairs(fluid_checks) do
    local removed = consume_entity_fluid(ent, fc.name, fc.amount)
    if (removed or 0) < fc.amount - 0.01 then
      missing[#missing + 1] = { kind = "fluid", name = fc.name, have = removed or 0, need = fc.amount }
    end
  end

  if #missing > 0 then
    return false, missing
  end

  return true, missing
end

-- ============================================================================
-- Public Trial Control API
-- ============================================================================

function M.start_trial(unit_number, tier_or_opts, duration_override)
  local eg = get_eg()
  local rec = eg.hubs[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then
    return false, "Invalid Joint-Run Trial Hub"
  end
  if rec.status == "running" then
    return false, "Trial already running (abort first)"
  end

  local tier = 1
  local dur = duration_override
  if type(tier_or_opts) == "table" then
    tier = tonumber(tier_or_opts.tier) or 1
    dur = tier_or_opts.duration_override or tier_or_opts.phase_duration or dur
  elseif tier_or_opts ~= nil then
    tier = tonumber(tier_or_opts) or 1
  end
  tier = math.max(1, math.floor(tier))

  local phase_dur = math.max(1, math.floor(tonumber(dur) or DEFAULT_PHASE_SECONDS))
  local grace_sec = (phase_dur < DEFAULT_PHASE_SECONDS)
    and math.max(2, math.floor(phase_dur * 0.25))
    or  DEFAULT_GRACE_SECONDS

  rec.staged_items = rec.staged_items or {}
  rec.status = "running"
  rec.tier = tier
  rec.phase = 1
  rec.phase_elapsed = 0
  rec.phase_duration = phase_dur
  rec.grace_window = grace_sec
  rec.deficit_streak = 0
  rec.phase_deficit_total = 0
  rec.deficit_log = {}
  rec.last_failure = nil
  rec.started_tick = game.tick
  rec.last_trial_tick = game.tick
  rec.tick_accum = 0

  assign_phase_recipe(rec, tier, 1)

  local force = rec.entity.force
  if force and force.valid then
    force.print(string.format(
      "[Engineering Revolution] Ground Joint-Run Trial (Tier %d) STARTED! Phase 1/3: %s (%ds/phase, %ds grace).",
      tier, PHASES[1].name, phase_dur, grace_sec
    ))
  end
  return true, "Trial started"
end

function M.abort_trial(unit_number)
  local eg = get_eg()
  local rec = eg.hubs[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then
    return false, "Invalid Joint-Run Trial Hub"
  end
  if rec.status ~= "running" then
    return false, "No trial currently running"
  end
  rec.status = "idle"
  rec.deficit_streak = 0
  rec.phase_deficit_total = 0
  rec.tick_accum = 0
  rec.entity.custom_status = nil
  clear_hub_recipe(rec)
  if rec.entity.force and rec.entity.force.valid then
    rec.entity.force.print("[Engineering Revolution] Ground Joint-Run Trial aborted by engineer.")
  end
  return true, "Trial aborted"
end

function M.on_gui_action(unit_number, action_id, _player)
  if action_id == "start_trial_1" then
    return M.start_trial(unit_number, 1)
  elseif action_id == "start_trial_2" then
    return M.start_trial(unit_number, 2)
  elseif action_id == "start_trial_3" then
    return M.start_trial(unit_number, 3)
  elseif action_id == "abort_trial" then
    return M.abort_trial(unit_number)
  end
  return false
end

-- ============================================================================
-- Standard Module Lifecycle
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  local eg = get_eg()
  eg.trials_completed = eg.trials_completed or 0
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  if entity.name ~= "er-joint-trial-hub" then return end
  local eg = get_eg()
  eg.hubs[entity.unit_number] = {
    entity = entity,
    name = entity.name,
    status = "idle",
    tier = 1,
    phase = 1,
    phase_elapsed = 0,
    phase_duration = DEFAULT_PHASE_SECONDS,
    grace_window = DEFAULT_GRACE_SECONDS,
    deficit_streak = 0,
    phase_deficit_total = 0,
    deficit_log = {},
    last_failure = nil,
    last_products = entity.products_finished or 0,
    last_progress = entity.crafting_progress or 0
  }
end

function M.on_removed(_entity, unit_number)
  local eg = get_eg()
  local rec = eg.hubs[unit_number]
  if rec then
    flush_staged_items(rec)
    eg.hubs[unit_number] = nil
  end
end

function M.update(tick, _dt_ticks)
  local eg = get_eg()
  for unit, rec in pairs(eg.hubs) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      eg.hubs[unit] = nil
    elseif rec.status == "running" then
      local prev_t = rec.last_trial_tick
      rec.last_trial_tick = tick
      local step_ticks = prev_t and math.max(0, tick - prev_t) or 60
      rec.tick_accum = (rec.tick_accum or 0) + step_ticks
      while rec.status == "running" and rec.tick_accum >= 60 do
        rec.tick_accum = rec.tick_accum - 60
        local ok, missing = evaluate_phase_second(rec, tick)
        if ok then
          rec.deficit_streak = 0
          rec.phase_elapsed = (rec.phase_elapsed or 0) + 1
          ent.custom_status = {
            diode = defines.entity_status_diode.green,
            label = string.format("Trial T%d P%d/3 (%d/%ds)", rec.tier, rec.phase, rec.phase_elapsed, rec.phase_duration)
          }

          if rec.phase_elapsed >= rec.phase_duration then
            rec.phase = rec.phase + 1
            rec.phase_elapsed = 0
            rec.phase_deficit_total = 0
            if rec.phase > 3 then
              -- Trial Completed!
              rec.status = "completed"
              rec.completed_tick = tick
              eg.trials_completed = (eg.trials_completed or 0) + 1
              clear_hub_recipe(rec)
              ent.custom_status = {
                diode = defines.entity_status_diode.green,
                label = string.format("Trial Tier %d COMPLETE!", rec.tier)
              }

              local force = ent.force
              if force and force.valid then
                force.print(string.format(
                  "[Engineering Revolution] VICTORY! Ground Joint-Run Trial (Tier %d) completed! Total trials won: %d.",
                  rec.tier, eg.trials_completed
                ))
                local ms = bus.modules.milestones
                if ms and ms.trigger then
                  ms.trigger(force, "first_joint_trial_victory")
                end
              end

              if rec.tier == 1 and not eg.victory_declared then
                eg.victory_declared = true
                game.set_game_state{
                  game_finished = true,
                  player_won = true,
                  can_continue = true
                }
              end
            else
              assign_phase_recipe(rec, rec.tier, rec.phase)
              local force = ent.force
              if force and force.valid then
                force.print(string.format(
                  "[Engineering Revolution] Trial Tier %d advancing to Phase %d/3: %s!",
                  rec.tier, rec.phase, PHASES[rec.phase].name
                ))
              end
            end
          end
        else
          rec.deficit_streak = (rec.deficit_streak or 0) + 1
          rec.phase_deficit_total = (rec.phase_deficit_total or 0) + 1
          local max_phase_deficit = (rec.grace_window or DEFAULT_GRACE_SECONDS) * 2
          local log_entry = {
            tick = tick,
            phase = rec.phase,
            phase_name = PHASES[rec.phase].name,
            elapsed = rec.phase_elapsed,
            missing = missing
          }
          rec.deficit_log[#rec.deficit_log + 1] = log_entry
          if #rec.deficit_log > MAX_DEFICIT_LOG then
            table.remove(rec.deficit_log, 1)
          end

          ent.custom_status = {
            diode = defines.entity_status_diode.yellow,
            label = string.format("Deficit %d/%ds (total %d/%ds): %s",
              rec.deficit_streak, rec.grace_window, rec.phase_deficit_total, max_phase_deficit, format_missing_list(missing))
          }

          if rec.deficit_streak >= rec.grace_window or rec.phase_deficit_total >= max_phase_deficit then
            -- Clean non-destructive failure with full diagnostics
            rec.status = "failed"
            rec.last_failure = {
              tick = tick,
              tier = rec.tier,
              phase = rec.phase,
              phase_name = PHASES[rec.phase].name,
              elapsed = rec.phase_elapsed,
              missing = missing
            }
            clear_hub_recipe(rec)
            ent.custom_status = {
              diode = defines.entity_status_diode.red,
              label = string.format("Trial Failed (P%d): %s", rec.phase, format_missing_list(missing))
            }
            local force = ent.force
            if force and force.valid then
              force.print(string.format(
                "[Engineering Revolution] Ground Joint-Run Trial (Tier %d) FAILED in Phase %d (%s) (streak %d/%ds, phase total %d/%ds). Zero structures harmed. Deficits: %s",
                rec.tier, rec.phase, PHASES[rec.phase].name,
                rec.deficit_streak, rec.grace_window, rec.phase_deficit_total, max_phase_deficit,
                format_missing_list(missing)
              ))
            end
          end
        end
      end
    end
  end
end

-- ============================================================================
-- Inspector & Selection Overlay
-- ============================================================================

function M.get_inspector_data(unit_number)
  local eg = get_eg()
  local rec = eg.hubs[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then
    return nil
  end

  local status_text
  local status_level = "ok"
  local bottlenecks = {}
  local actions = {}

  if rec.status == "running" then
    local pdef = PHASES[rec.phase] or PHASES[1]
    if (rec.deficit_streak or 0) > 0 then
      status_level = "warn"
      status_text = string.format("Phase %d/3 (%s) — DEFICIT %d/%ds", rec.phase, pdef.name, rec.deficit_streak, rec.grace_window)
      local last = rec.deficit_log and rec.deficit_log[#rec.deficit_log]
      if last then
        bottlenecks[#bottlenecks + 1] = "Shortage: " .. format_missing_list(last.missing)
      end
    else
      status_level = "ok"
      status_text = string.format("Phase %d/3: %s (%d/%ds)", rec.phase, pdef.name, rec.phase_elapsed, rec.phase_duration)
    end
    actions[#actions + 1] = { id = "abort_trial", caption = "Abort Trial" }

  elseif rec.status == "failed" then
    status_level = "error"
    local lf = rec.last_failure
    status_text = lf
      and string.format("Failed in Phase %d (%s) — Ready to Retry", lf.phase, lf.phase_name)
      or "Last Trial Failed — Ready to Retry"
    if lf then
      bottlenecks[#bottlenecks + 1] = "Failure Deficit: " .. format_missing_list(lf.missing)
    end
    actions[#actions + 1] = { id = "start_trial_1", caption = "Start Trial Tier 1" }
    actions[#actions + 1] = { id = "start_trial_2", caption = "Start Trial Tier 2" }
    actions[#actions + 1] = { id = "start_trial_3", caption = "Start Trial Tier 3" }

  elseif rec.status == "completed" then
    status_level = "ok"
    status_text = string.format("Tier %d Complete! (Total Wins: %d)", rec.tier or 1, eg.trials_completed or 0)
    actions[#actions + 1] = { id = "start_trial_1", caption = "Replay Tier 1" }
    actions[#actions + 1] = { id = "start_trial_2", caption = "Start Trial Tier 2" }
    actions[#actions + 1] = { id = "start_trial_3", caption = "Start Trial Tier 3" }

  else
    status_level = "warn"
    status_text = string.format("Standby (Total Wins: %d)", eg.trials_completed or 0)
    bottlenecks[#bottlenecks + 1] = "Connect Bulk + Precision + High-Energy lines + Steam & Thermal Coolant, then Start Trial"
    actions[#actions + 1] = { id = "start_trial_1", caption = "Start Trial Tier 1" }
    actions[#actions + 1] = { id = "start_trial_2", caption = "Start Trial Tier 2" }
    actions[#actions + 1] = { id = "start_trial_3", caption = "Start Trial Tier 3" }
  end

  local metrics = {
    { label = "Trials Completed", value = tostring(eg.trials_completed or 0) },
    { label = "Current Tier", value = string.format("Tier %d (%dx throughput)", rec.tier or 1, tier_scale(rec.tier)) },
    { label = "Steam Buffer", value = string.format("%.0f / 1000", rec.entity.get_fluid_count("steam")) },
    { label = "Coolant Buffer", value = string.format("%.0f / 1000", rec.entity.get_fluid_count("er-thermal-coolant")) }
  }
  if rec.status == "running" then
    metrics[#metrics + 1] = {
      label = "Phase Progress",
      value = string.format("Phase %d/3 — %d / %ds", rec.phase, rec.phase_elapsed, rec.phase_duration)
    }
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
