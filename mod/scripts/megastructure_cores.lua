-- Factorio: Megastructures — Shared Megastructure Cores Runtime Framework (Wave 1+)
-- Single scheduling engine (control.lua Slot 22) managing plugin registration,
-- persistent CoreRecords, continuous multi-physics synergy evaluation, deterministic
-- Issue #35 protection integration, unified hover/inspector telemetry, and remote APIs.

local er_storage = require("scripts.util.storage")
local inspect = require("scripts.util.inspector")
local protection = require("scripts.util.protection")

local M = {}

local bus = nil

local HANDLER_IDS = {
  "bucket_wheel",
  "deep_borehole",
  "fusion_tokamak",
  "forging_press",
  "mass_driver"
}

local handlers = {}
local handler_order = {}
local entity_to_handler = {}
local tick_handlers = {}

-- ============================================================================
-- Helpers
-- ============================================================================

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function get_mc()
  local er = er_storage.ensure()
  local mc = er.megacores
  if type(mc) ~= "table" then
    mc = {
      units = {},
      by_name = {},
      in_flight_pods = {},
      next_pod_id = 1
    }
    er.megacores = mc
  end
  if type(mc.units) ~= "table" then mc.units = {} end
  if type(mc.by_name) ~= "table" then mc.by_name = {} end
  if type(mc.in_flight_pods) ~= "table" then mc.in_flight_pods = {} end
  if mc.next_pod_id == nil then mc.next_pod_id = 1 end
  return mc
end

local function destroy_visuals(rec)
  if not (rec and type(rec.visual_ids) == "table") then return end
  for i = #rec.visual_ids, 1, -1 do
    local obj = rec.visual_ids[i]
    if obj and obj.valid then
      obj.destroy()
    end
    rec.visual_ids[i] = nil
  end
end

local function resolve_dim_label(dim, localised)
  if localised then
    local lk = dim.label_key
    if type(lk) == "table" then
      return lk
    elseif type(lk) == "string" and lk ~= "" then
      if lk:find(".", 1, true) then
        return { lk }
      end
      return { "er-megacore." .. lk }
    end
    return dim.label_fallback or tostring(dim.id or "dim")
  end
  return dim.label_fallback or tostring(dim.id or dim.label_key or "dim")
end

local function sanitize_remote_value(v)
  local tv = type(v)
  if tv == "number" or tv == "string" or tv == "boolean" or tv == "nil" then
    return v
  elseif tv == "table" then
    local out = {}
    for k, val in pairs(v) do
      local tk = type(k)
      if tk == "number" or tk == "string" then
        local sv = sanitize_remote_value(val)
        if sv ~= nil then
          out[k] = sv
        end
      end
    end
    return out
  end
  return nil
end

-- ============================================================================
-- Plugin Registration
-- ============================================================================

function M.register_handler(handler_id, handler)
  if type(handler_id) ~= "string" or type(handler) ~= "table" then return end
  if not handlers[handler_id] then
    handler_order[#handler_order + 1] = handler_id
  end
  handlers[handler_id] = handler

  for _, ename in ipairs(handler.entity_names or {}) do
    entity_to_handler[ename] = { id = handler_id, handler = handler }
  end

  tick_handlers = {}
  for i = 1, #handler_order do
    local hid = handler_order[i]
    local h = handlers[hid]
    if h and h.needs_tick and type(h.on_tick) == "function" then
      tick_handlers[#tick_handlers + 1] = { id = hid, handler = h }
    end
  end
end

for i = 1, #HANDLER_IDS do
  local hid = HANDLER_IDS[i]
  local h = require("scripts.megacores." .. hid)
  if type(h) == "table" then
    M.register_handler(hid, h)
  end
end

-- ============================================================================
-- Continuous Multi-Physics Synergy Equation (MEGASTRUCTURE_CORES.md §2.3)
--   S     = clamp(sum(w_i * d_i), 0.0, 1.0)
--   M_raw = M_floor + (M_max - M_floor) * S^gamma
-- ============================================================================

function M.evaluate_synergy(spec, dims_result)
  local floor_m = (spec and spec.floor_mult) or 0.20
  local max_m = (spec and spec.max_mult) or 2.50
  local gamma = (spec and spec.curve_gamma) or 1.25

  local weighted_sum = 0.0
  if type(dims_result) == "table" then
    for i = 1, #dims_result do
      local d = dims_result[i]
      if type(d) == "table" then
        local w = math.max(0.0, tonumber(d.weight) or 0.0)
        local n = clamp(tonumber(d.norm) or 0.0, 0.0, 1.0)
        weighted_sum = weighted_sum + (w * n)
      end
    end
  end

  local score = clamp(weighted_sum, 0.0, 1.0)
  local raw_mult = floor_m + (max_m - floor_m) * (score ^ gamma)
  return score, raw_mult
end

-- ============================================================================
-- Peer & Handler Helpers
-- ============================================================================

function M.is_megacore_name(entity_name)
  return entity_to_handler[entity_name] ~= nil
end

function M.get_record(unit_number)
  if not unit_number then return nil end
  local mc = get_mc()
  return mc.units[unit_number]
end

function M.get_units_by_name(entity_name)
  local mc = get_mc()
  return mc.by_name[entity_name]
end

function M.track_visual(rec, render_obj)
  if rec and render_obj then
    rec.visual_ids = rec.visual_ids or {}
    rec.visual_ids[#rec.visual_ids + 1] = render_obj
  end
  return render_obj
end

function M.clear_visuals(rec)
  destroy_visuals(rec)
end

-- ============================================================================
-- Lifecycle Hooks
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
  for i = 1, #handler_order do
    local h = handlers[handler_order[i]]
    if h and h.bind then
      h.bind(runtime_bus)
    end
  end
end

function M.on_init()
  local mc = get_mc()
  for i = 1, #handler_order do
    local h = handlers[handler_order[i]]
    if h and h.on_init then
      h.on_init(mc, bus)
    end
  end
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local entry = entity_to_handler[entity.name]
  if not entry then return end

  local mc = get_mc()
  local unit = entity.unit_number
  local existing = mc.units[unit]
  if existing then
    existing.entity = entity
    existing.surface_index = entity.surface_index
    existing.force_index = entity.force_index
    return
  end

  local h = entry.handler
  local floor_m = h.floor_mult or 0.20
  local max_m = h.max_mult or 2.50
  local rec = {
    unit_number = unit,
    entity = entity,
    name = entity.name,
    handler_id = entry.id,
    surface_index = entity.surface_index,
    force_index = entity.force_index,
    score = 0.0,
    floor_mult = floor_m,
    max_mult = max_m,
    raw_mult = floor_m,
    effective_mult = floor_m,
    applied_speed = nil,
    applied_prod = nil,
    has_local_effect = false,
    prod_bonus = 0.0,
    dims = {},
    custom = {},
    visual_ids = {},
    last_tick = (game and game.tick) or 0,
    last_extra = nil
  }

  mc.units[unit] = rec
  local bucket = mc.by_name[entity.name]
  if not bucket then
    bucket = {}
    mc.by_name[entity.name] = bucket
  end
  bucket[unit] = true

  if h.on_built then
    h.on_built(rec, entity, bus)
  end
end

function M.on_removed(entity, unit_number, surface_index, bounds, event)
  if not unit_number then return end
  local mc = get_mc()
  local rec = mc.units[unit_number]
  if not rec then return end

  local h = handlers[rec.handler_id]
  if h and h.on_removed then
    h.on_removed(rec, unit_number, surface_index, bounds, event, bus)
  end

  destroy_visuals(rec)
  mc.units[unit_number] = nil
  local bucket = mc.by_name[rec.name]
  if bucket then
    bucket[unit_number] = nil
    if next(bucket) == nil then
      mc.by_name[rec.name] = nil
    end
  end
end

function M.on_rotated(entity, prev_dir)
  if not (entity and entity.valid and entity.unit_number) then return end
  local mc = get_mc()
  local rec = mc.units[entity.unit_number]
  if not rec then return end
  rec.surface_index = entity.surface_index
  local h = handlers[rec.handler_id]
  if h and h.on_rotated then
    h.on_rotated(rec, entity, prev_dir, bus)
  end
end

function M.on_controls_changed(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local mc = get_mc()
  local rec = mc.units[entity.unit_number]
  if not rec then return end
  local h = handlers[rec.handler_id]
  if h and h.on_controls_changed then
    h.on_controls_changed(rec, entity, bus)
  end
end

function M.on_forces_merged()
  local mc = get_mc()
  for _, rec in pairs(mc.units) do
    if rec.entity and rec.entity.valid then
      rec.force_index = rec.entity.force_index
    end
  end
end

function M.on_configuration_changed(data)
  local mc = get_mc()
  local er = er_storage.ensure()

  -- Prune stale records
  for unit, rec in pairs(mc.units) do
    if not (rec.entity and rec.entity.valid and entity_to_handler[rec.name]) then
      M.on_removed(rec.entity, unit, rec.surface_index, nil, nil)
    else
      local entry = entity_to_handler[rec.name]
      rec.handler_id = entry.id
      rec.floor_mult = entry.handler.floor_mult or rec.floor_mult or 0.20
      rec.max_mult = entry.handler.max_mult or rec.max_mult or 2.50
      mc.by_name[rec.name] = mc.by_name[rec.name] or {}
      mc.by_name[rec.name][unit] = true
    end
  end

  -- Migrate already-placed entities (e.g. pre-Wave-1 er-fusion-reactor) into megacores registry
  for unit, erec in pairs(er.entities or {}) do
    local ent = erec and erec.entity
    if ent and ent.valid and entity_to_handler[ent.name] and not mc.units[unit] then
      M.on_built(ent)
    end
  end

  for i = 1, #handler_order do
    local h = handlers[handler_order[i]]
    if h and h.on_configuration_changed then
      h.on_configuration_changed(data, mc, bus)
    end
  end
end

-- ============================================================================
-- Simulation Ticks (Slot 22 @ 2 Hz + O(1) Guarded Per-Tick Ballistic Hook)
-- ============================================================================

local function unpack_evaluate_result(r1, r2, r3, r4)
  if type(r1) == "table" and (r1.dims ~= nil or r1.prot_opts ~= nil or r1.extra ~= nil or r1.prod_bonus ~= nil) then
    return r1.dims or {}, tonumber(r1.prod_bonus) or 0.0, r1.prot_opts, r1.extra
  end
  return (type(r1) == "table" and r1) or {}, tonumber(r2) or 0.0, r3, r4
end

function M.update(tick, dt_ticks)
  local mc = get_mc()
  local unit_list = {}
  for unit in pairs(mc.units) do
    unit_list[#unit_list + 1] = unit
  end
  table.sort(unit_list)

  for i = 1, #unit_list do
    local unit = unit_list[i]
    local rec = mc.units[unit]
    if rec then
      local entity = rec.entity
      if not (entity and entity.valid) then
        M.on_removed(nil, unit, rec.surface_index, nil, nil)
      else
        local h = handlers[rec.handler_id]
        if h and h.evaluate then
          rec.surface_index = entity.surface_index
          rec.force_index = entity.force_index

          local r1, r2, r3, r4 = h.evaluate(rec, tick, dt_ticks, bus)
          local dims, prod_bonus, prot_opts, extra = unpack_evaluate_result(r1, r2, r3, r4)

          local score, raw_mult = M.evaluate_synergy(h, dims)
          local ov_score = extra and (extra.override_score ~= nil and extra.override_score or extra.score_override)
          if type(ov_score) == "number" then
            score = clamp(ov_score, 0.0, 1.0)
          end
          local ov_raw = extra and (extra.override_raw_mult ~= nil and extra.override_raw_mult or extra.raw_mult_override)
          if type(ov_raw) == "number" then
            raw_mult = math.max(0.0, ov_raw)
          end

          local derate_mult = 1.0
          local tripped = false
          if type(prot_opts) == "table" then
            local _, dmult, p_rec = protection.step_unit(entity, prot_opts)
            derate_mult = dmult or 1.0
            tripped = (p_rec ~= nil and p_rec.tripped == true)
          else
            local p_rec = protection.get_state(unit)
            if p_rec then
              derate_mult = p_rec.derate_mult or 1.0
              tripped = (p_rec.tripped == true)
            end
          end

          local effective_mult = tripped and 0.0 or (raw_mult * derate_mult)

          rec.score = score
          rec.floor_mult = h.floor_mult or 0.20
          rec.max_mult = h.max_mult or 2.50
          rec.raw_mult = raw_mult
          rec.effective_mult = effective_mult
          rec.prod_bonus = prod_bonus
          rec.dims = dims
          rec.last_tick = tick
          rec.last_extra = extra

          if not (extra and extra.skip_local_effect) and entity.type ~= "container" then
            if tripped then
              if rec.has_local_effect or entity.local_effect ~= nil then
                entity.local_effect = nil
              end
              rec.applied_speed = nil
              rec.applied_prod = nil
              rec.has_local_effect = false
            else
              -- Enforce strict [-0.95, 99.0] clamp (> -0.98) so `-99.99%` / `1e-04` never leaks
              local speed_bonus = clamp(effective_mult - 1.0, -0.95, 99.0)
              local prod = clamp(prod_bonus, 0.0, 10.0)
              local near_zero = (math.abs(speed_bonus) <= 0.005) and (math.abs(prod) <= 0.005)

              if near_zero then
                if rec.has_local_effect or entity.local_effect ~= nil then
                  entity.local_effect = nil
                  rec.has_local_effect = false
                end
                rec.applied_speed = 0.0
                rec.applied_prod = 0.0
              else
                local speed_changed = (rec.applied_speed == nil) or (math.abs(speed_bonus - rec.applied_speed) > 0.005)
                local prod_changed = (rec.applied_prod == nil) or (math.abs(prod - rec.applied_prod) > 0.005)
                if (not rec.has_local_effect) or speed_changed or prod_changed then
                  local eff = { speed = speed_bonus }
                  if prod > 0.005 then
                    eff.productivity = prod
                  end
                  entity.local_effect = eff
                  rec.applied_speed = speed_bonus
                  rec.applied_prod = prod
                  rec.has_local_effect = true
                end
              end
            end
          end
        end
      end
    end
  end
end

function M.on_tick(tick)
  if #tick_handlers == 0 then return end
  local er = storage and storage.er
  local mc = er and er.megacores
  if not mc then return end
  for i = 1, #tick_handlers do
    tick_handlers[i].handler.on_tick(tick, mc, bus)
  end
end

-- ============================================================================
-- Unified Inspector, Actions, Overlays & Remote Test API
-- ============================================================================

function M.get_inspector_data(unit_number, localised)
  local mc = get_mc()
  local rec = mc.units[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then return nil end

  local h = handlers[rec.handler_id]
  local T = inspect.translator(localised, "er-megacore")
  local extra = rec.last_extra
  local dims = rec.dims or {}

  -- Identify primary limiting physical dimension
  local worst_dim = nil
  local worst_norm = 1.01
  for i = 1, #dims do
    local d = dims[i]
    if type(d) == "table" then
      local dn = clamp(tonumber(d.norm) or 0.0, 0.0, 1.0)
      if dn < worst_norm then
        worst_norm = dn
        worst_dim = d
      end
    end
  end

  local mult_str = string.format("%.2f", rec.effective_mult or 0.0)
  local score_pct = string.format("%.0f", clamp(rec.score or 0.0, 0.0, 1.0) * 100.0)
  local prod_bonus = rec.prod_bonus or 0.0

  local synergy_val
  if prod_bonus > 0.005 then
    synergy_val = T("synergy-value-prod", "%s× · +%s%% prod (%s%%)",
      mult_str, string.format("%.0f", prod_bonus * 100.0), score_pct)
  else
    synergy_val = T("synergy-value", "%s× (%s%% synergy)", mult_str, score_pct)
  end

  local limiter_val
  if worst_dim and worst_norm < 0.98 then
    limiter_val = T("limiter-item", "%s (%s%%)",
      resolve_dim_label(worst_dim, localised), string.format("%.0f", worst_norm * 100.0))
  else
    limiter_val = T("limiter-none", "None (All systems optimal)")
  end

  local metrics = {
    { label = T("metric-synergy", "Synergy Multiplier"), value = synergy_val },
    { label = T("metric-limiter", "Primary Limiter"), value = limiter_val }
  }

  for i = 1, #dims do
    local d = dims[i]
    if type(d) == "table" then
      local dlabel = resolve_dim_label(d, localised)
      local dval = d.value_text
      if dval == nil then
        dval = string.format("%.0f%%", clamp(tonumber(d.norm) or 0.0, 0.0, 1.0) * 100.0)
      elseif (not localised) and type(dval) == "table" then
        dval = string.format("%.0f%%", clamp(tonumber(d.norm) or 0.0, 0.0, 1.0) * 100.0)
      end
      metrics[#metrics + 1] = { label = dlabel, value = dval }
    end
  end

  if extra and type(extra.extra_metrics) == "table" then
    for i = 1, #extra.extra_metrics do
      local em = extra.extra_metrics[i]
      if type(em) == "table" and em.label ~= nil and em.value ~= nil then
        metrics[#metrics + 1] = { label = em.label, value = em.value }
      end
    end
  end

  local status_text, status_level
  if extra and extra.custom_status_text ~= nil then
    status_text = extra.custom_status_text
    status_level = extra.status_level or "ok"
  elseif (rec.score or 0.0) >= 0.85 then
    status_text = T("status-optimal", "Full Synergy (%s×)", mult_str)
    status_level = "ok"
  elseif (rec.score or 0.0) >= 0.25 then
    status_text = T("status-nominal", "Operating (%s×)", mult_str)
    status_level = "ok"
  else
    status_text = T("status-floor", "Baseline Floor (%s×)", mult_str)
    status_level = "warn"
  end

  local bottlenecks = {}
  if extra and type(extra.bottlenecks) == "table" then
    for i = 1, #extra.bottlenecks do
      local tip = extra.bottlenecks[i]
      if tip ~= nil and tip ~= "" then
        bottlenecks[#bottlenecks + 1] = tip
      end
    end
  end
  if #bottlenecks == 0 and worst_dim and worst_norm < 0.75 then
    bottlenecks[1] = T("tip-boost-dim", "Improve %s (%s%%) to raise synergy multiplier.",
      resolve_dim_label(worst_dim, localised), string.format("%.0f", worst_norm * 100.0))
  end

  local actions = nil
  if h and h.get_actions then
    actions = h.get_actions(rec, localised, bus)
  end

  return protection.augment_inspector_data(unit_number, {
    title = { "entity-name." .. rec.name },
    domain = "megacore",
    status_text = status_text,
    status_level = status_level,
    metrics = metrics,
    bottlenecks = bottlenecks,
    actions = actions
  }, localised)
end

function M.on_gui_action(unit_number, action_id, player, value)
  local mc = get_mc()
  local rec = mc.units[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then return false end
  local h = handlers[rec.handler_id]
  if h and h.on_gui_action then
    local res = h.on_gui_action(rec, action_id, player, value, bus)
    return res ~= false
  end
  return false
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid and entity.unit_number) then return nil end
  local mc = get_mc()
  local rec = mc.units[entity.unit_number]
  if not rec then return nil end
  local h = handlers[rec.handler_id]
  if h and h.get_selection_overlay then
    return h.get_selection_overlay(rec, entity, bus)
  end
  return nil
end

function M.get_megacore_state(unit_number)
  local mc = get_mc()
  local rec = mc.units[unit_number]
  if not rec then return nil end
  return {
    unit_number = rec.unit_number,
    name = rec.name,
    handler_id = rec.handler_id,
    score = rec.score,
    floor_mult = rec.floor_mult,
    max_mult = rec.max_mult,
    raw_mult = rec.raw_mult,
    effective_mult = rec.effective_mult,
    applied_speed = rec.applied_speed,
    applied_prod = rec.applied_prod,
    prod_bonus = rec.prod_bonus or 0.0,
    dims = sanitize_remote_value(rec.dims) or {},
    custom = sanitize_remote_value(rec.custom) or {},
    protection = protection.get_snapshot(unit_number)
  }
end

function M.set_channel(unit_number, channel)
  local mc = get_mc()
  local rec = mc.units[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then return nil end
  local ch = math.floor(tonumber(channel) or 1)
  ch = clamp(ch, 1, 16)
  rec.custom = rec.custom or {}
  rec.custom.channel = ch
  local h = handlers[rec.handler_id]
  if h and h.on_controls_changed then
    h.on_controls_changed(rec, rec.entity, bus)
  end
  return ch
end

return M
