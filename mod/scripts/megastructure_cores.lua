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

local PLAIN_TEXT = {
  ["er-megacore.dim-mech-torque"] = "Shaft Torque & Speed",
  ["er-megacore.dim-airflow-dust"] = "Dust Suppression Airflow",
  ["er-megacore.dim-bearing-lube"] = "Bearing Coolant / Lubricant",
  ["er-megacore.dim-cryo-cooling"] = "Drilling Coolant Temp",
  ["er-megacore.dim-optical-spalling"] = "Optical Rock Spalling",
  ["er-megacore.metric-excavator-load"] = "Rock Seam Torque Load",
  ["er-megacore.metric-borehole-torque"] = "Drill String Torque Demand",
  ["er-megacore.metric-borehole-backpressure"] = "Return / Acid Outlet Fill",
  ["er-megacore.val-rock-normal"] = "Standard Seam (__1__)",
  ["er-megacore.val-rock-hard"] = "Hard-Rock Surge (__1__)",
  ["er-megacore.val-lube-lubricant"] = "Lubricant (100% optimal)",
  ["er-megacore.val-lube-water"] = "Cold Water (65% boost)",
  ["er-megacore.val-lube-none"] = "Not Connected (0%)",
  ["er-megacore.hint-excavator-shaft"] = "Connect >=90 RPM high-torque shaft power east-west with a 2:1 gearbox and flywheel to ride through hard-rock torque surges.",
  ["er-megacore.hint-excavator-airflow"] = "Cover the 7x7 hull with blowers or electric fans to airflow >=1.20 for full speed and dust-clog protection.",
  ["er-megacore.hint-excavator-lube"] = "Pipe lubricant (100%) or <=30 C water (65%) adjacent to the south hull edge.",
  ["er-megacore.hint-borehole-shaft"] = "Supply high-torque shaft power to the dual east-west shaft ports, or apply laser spalling to reduce drill torque demand.",
  ["er-megacore.hint-borehole-cryo"] = "Feed <=-40 C chilled thermal coolant into the west inlet for full cryo synergy and safe laser spalling.",
  ["er-megacore.hint-borehole-optics"] = "Aim focused lasers or heliostats at the wellhead (4 MW full) to boost speed and lower shaft torque from 280 to 160 N*m.",
  ["er-megacore.hint-borehole-drain"] = "Clear the east hot-coolant return and north-east acid effluent outlet immediately to prevent a blowout-preventer trip.",
  ["er-megacore.dim-cryo-margin"] = "Cryogenic Confinement Margin",
  ["er-megacore.dim-sc-field"] = "Superconducting Magnetic Field",
  ["er-megacore.dim-aux-heating"] = "Auxiliary Ignition (Optical / Particle)",
  ["er-megacore.metric-fusion-t5-export"] = "1150 C Blanket Heat Export",
  ["er-megacore.metric-fusion-steam-mw"] = "Steam Blanket Output",
  ["er-megacore.hint-fusion-sc-field"] = "Place 1-2 cooled Cryogenic Superconducting Coils nearby (up to 20 T) to multiply fusion gain and unlock 1150 C blanket heat export.",
  ["er-megacore.hint-fusion-aux-heating"] = "Supply either an 8 MW focused optical beam or a 500 MeV particle beam (fully decoupled) to push output toward 320 MW.",
  ["er-megacore.hint-fusion-t5-pipes"] = "While running at high field (>=9.6 T), abut Industrial Heat Pipes or Thermal Storage Blocks against the 5x5 hull to export up to 1150 C heat.",
  ["er-megacore.status-fusion-no-recipe"] = "Select a fusion confinement recipe",
  ["er-megacore.status-fusion-no-power"] = "Insufficient power (needs 10 MW stable confinement power)",
  ["er-megacore.status-fusion-output-full"] = "Steam or hot return outlet full",
  ["er-megacore.status-fusion-fluid-shortage"] = "Missing brine, water, or chilled coolant",
  ["er-megacore.status-circuit-off"] = "Disabled by circuit signal",
  ["er-megacore.hint-fusion-select-recipe"] = "Select the Cryogenic Fusion Confinement Cycle recipe to start the reactor.",
  ["er-megacore.hint-fusion-power"] = "Connect a stable 10 MW electric grid to energize the confinement coils.",
  ["er-megacore.hint-fusion-drain"] = "Drain the north 500 C steam outlets and east 320 C hot coolant return.",
  ["er-megacore.hint-fusion-feed"] = "Supply subterranean brine west, water south, and <=-20 C chilled coolant north-west.",
  ["er-megacore.val-fusion-t5-low-field"] = "0 W (< 9.6 T)",
  ["er-megacore.val-fusion-t5-no-pipes"] = "0 W (0 pipes)",
  ["er-megacore.val-fusion-t5-idle"] = "0 W (Standby)",
  ["er-megacore.val-fusion-t5-active"] = "__1__ (__2__ pipes, <= 1150 C)",
  ["er-megacore.dim-t5-temp"] = "Die Temperature",
  ["er-megacore.dim-mech-stroke"] = "Press Stroke Shaft Drive",
  ["er-megacore.dim-airflow-descale"] = "Descaling & Die Cooling Air",
  ["er-megacore.metric-forging-stroke"] = "Stroke Phase & Torque Demand",
  ["er-megacore.metric-forging-t5-prod"] = "1100 C Die Productivity Bonus",
  ["er-megacore.hint-forging-t5-temp"] = "Raise press temperature to >=1100 C (via fusion blanket heat export or a focused optical absorber) to unlock +40% die productivity and -35% stroke torque.",
  ["er-megacore.hint-forging-mech-stroke"] = "Couple high-torque shaft drive with a 2:1 Industrial Gearbox and Inertia Flywheel on the east-west ports to absorb periodic heavy forging strokes.",
  ["er-megacore.hint-forging-airflow"] = "Maintain >=1.00 open airflow from blowers or electric fans to descale forgings and prevent protective die-overheat trips.",
  ["er-megacore.status-forging-no-recipe"] = "Select an isothermal forging recipe",
  ["er-megacore.status-forging-cold"] = "Die temperature too low (needs >= 750 C)",
  ["er-megacore.status-forging-output-full"] = "Product output slot full",
  ["er-megacore.status-forging-input-shortage"] = "Missing molten metal or forging ingredients",
  ["er-megacore.val-forging-impact"] = "Impact __1__ N*m (base __2__ / peak __3__)",
  ["er-megacore.val-forging-return"] = "Return __1__ N*m (base __2__ / peak __3__)",
  ["er-megacore.val-forging-idle"] = "Idle (base __1__ / peak __2__ N*m)",
  ["er-megacore.val-forging-t5-active"] = "+40% prod / -__1__% torque",
  ["er-megacore.val-forging-t5-warm"] = "0% prod / -__1__% torque (needs >= 1100 C)",
  ["er-megacore.dim-em-field"] = "Superconducting Accelerator Field",
  ["er-megacore.dim-pulse-power"] = "Pulse Capacitor Charge",
  ["er-megacore.dim-rail-airflow"] = "Rail Cooling Airflow",
  ["er-megacore.dim-flywheel-damping"] = "Flywheel Kinetic Recovery",
  ["er-megacore.dim-catcher-buffer"] = "Catcher Cargo Headroom",
  ["er-megacore.metric-md-channel"] = "Transponder Channel",
  ["er-megacore.metric-md-range"] = "Effective Ballistic Range",
  ["er-megacore.metric-md-salvo"] = "Max Salvo Payload",
  ["er-megacore.metric-md-inflight"] = "Pods In Flight",
  ["er-megacore.metric-md-recovery"] = "Flywheel Recovery Power",
  ["er-megacore.metric-md-catcher-state"] = "Catcher Status",
  ["er-megacore.md-status-ready"] = "Ch #__1__ Ready - Range __2__ tiles - Salvo __3__ stacks",
  ["er-megacore.md-status-charging"] = "Charging pulse capacitor (__1__ / __2__ MJ)",
  ["er-megacore.md-status-cooldown"] = "Rail cooldown (__1__ s left)",
  ["er-megacore.md-status-paused"] = "Ch #__1__ Manually paused",
  ["er-megacore.md-status-circuit-hold"] = "Ch #__1__ Held by circuit condition",
  ["er-megacore.md-status-no-cargo"] = "Ch #__1__ Standby - cargo bay empty",
  ["er-megacore.md-status-no-catcher"] = "Ch #__1__ No matching catcher found",
  ["er-megacore.md-status-out-of-range"] = "Target catcher out of range (nearest __1__ / max __2__ tiles)",
  ["er-megacore.md-status-catcher-full"] = "Ch #__1__ Target catcher full - holding safely",
  ["er-megacore.md-status-catcher-busy"] = "Ch #__1__ Target catcher resetting - holding safely",
  ["er-megacore.md-status-catcher-ready"] = "Ch #__1__ Ready - __2__ free slots",
  ["er-megacore.md-status-catcher-recovering"] = "Recovering flywheel torque (__1__ MW - __2__ s left)",
  ["er-megacore.md-status-catcher-full-self"] = "Ch #__1__ Cargo bay full - holding intake",
  ["er-megacore.md-status-catcher-reset"] = "Hydraulic reset (__1__ s left)",
  ["er-megacore.hint-md-power"] = "Connect the launcher to a 20 MW electric grid for fast pulse capacitor charging.",
  ["er-megacore.hint-md-no-catcher"] = "Place a Mass Driver Catcher on the same surface and force tuned to channel #__1__.",
  ["er-megacore.hint-md-out-of-range"] = "Place cooled Cryogenic Superconducting Coils nearby (up to 20 T) to extend range from 350 to 3,200 tiles.",
  ["er-megacore.hint-md-catcher-full"] = "Unload the target catcher to free enough inventory slots; launches resume automatically.",
  ["er-megacore.hint-md-airflow"] = "Direct blowers or electric fans onto the launcher (airflow >= 1.00) to cut salvo cooldown to 4 s and prevent rail overheating.",
  ["er-megacore.hint-md-flywheel"] = "Connect the catcher east-west shaft ports to an Inertia Flywheel shaft network to recover up to 45% of launch energy and halve reset time.",
  ["er-megacore.btn-md-channel-next"] = "Channel +1 (#__1__ -> #__2__)",
  ["er-megacore.btn-md-channel-prev"] = "Channel -1 (#__1__ -> #__2__)",
  ["er-megacore.btn-md-pause"] = "Pause Launch",
  ["er-megacore.btn-md-resume"] = "Resume Launch"
}

local function flatten_for_remote(val)
  local tv = type(val)
  if tv == "string" then
    return val
  elseif tv == "number" or tv == "boolean" then
    return tostring(val)
  elseif tv ~= "table" then
    return ""
  end
  local head = val[1]
  if head == "" then
    local parts = {}
    for i = 2, #val do
      parts[#parts + 1] = flatten_for_remote(val[i])
    end
    return table.concat(parts)
  elseif type(head) == "string" then
    local args = {}
    for i = 2, #val do
      args[#args + 1] = flatten_for_remote(val[i])
    end
    local tmpl = PLAIN_TEXT[head]
    if tmpl then
      local rendered = tmpl:gsub("__(%d+)__", function(idx)
        return args[tonumber(idx)] or ""
      end)
      return rendered
    end
    local clean = head:gsub("^[^%.]+%.", ""):gsub("%-", " ")
    if #args > 0 then
      return clean .. " (" .. table.concat(args, ", ") .. ")"
    end
    return clean
  end
  return ""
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
  if type(dim.label_fallback) == "string" and dim.label_fallback ~= "" then
    return dim.label_fallback
  end
  local lk = dim.label_key
  if type(lk) == "table" then
    return flatten_for_remote(lk)
  elseif type(lk) == "string" and lk ~= "" then
    local full_key = lk:find(".", 1, true) and lk or ("er-megacore." .. lk)
    if PLAIN_TEXT[full_key] then
      return PLAIN_TEXT[full_key]
    end
    return lk:gsub("^[^%.]+%.", ""):gsub("%-", " ")
  end
  return tostring(dim.id or "dim")
end

local function apply_entity_effect(rec, entity, effective_mult, prod_bonus, tripped, skip)
  if skip or not (entity and entity.valid) or entity.type == "container" then
    return
  end
  if tripped then
    if rec.has_local_effect or entity.local_effect ~= nil then
      entity.local_effect = nil
    end
    rec.applied_speed = nil
    rec.applied_prod = nil
    rec.has_local_effect = false
    return
  end

  -- Enforce strict [-0.95, 99.0] clamp (> -0.98) so `-99.99%` / `1e-04` never leaks
  local speed_bonus = clamp(effective_mult - 1.0, -0.95, 99.0)
  local prod = clamp(prod_bonus or 0.0, 0.0, 10.0)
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
    last_eval_tick = (game and game.tick) or 0,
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

  -- Apply baseline floor multiplier immediately so freshly placed machines never run at 1.0x
  -- prototype speed during the up to 29 ticks before the first Slot 22 evaluation.
  local p_init = protection.get_state(unit)
  local init_tripped = (p_init ~= nil and p_init.tripped == true)
  apply_entity_effect(rec, entity, floor_m, 0.0, init_tripped, h.skip_local_effect == true)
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

local function migrate_legacy_entities(mc)
  local er = er_storage.ensure()
  local legacy_fusion = er.cryogenics and er.cryogenics.fusion_reactors or nil
  local opt_mod = bus and bus.modules and bus.modules.optics
  local he_mod = bus and bus.modules and bus.modules.highenergy

  for unit, erec in pairs(er.entities or {}) do
    local ent = erec and erec.entity
    if ent and ent.valid and entity_to_handler[ent.name] then
      local was_new = (mc.units[unit] == nil)
      if was_new then
        M.on_built(ent)
      end
      local rec = mc.units[unit]
      if rec and ent.name == "er-fusion-reactor" and legacy_fusion and legacy_fusion[unit] then
        local old = legacy_fusion[unit]
        rec.custom = rec.custom or {}
        if old.was_running == true then
          rec.custom.was_running = true
        end
        if old.cryo_temp ~= nil then
          rec.custom.cryo_temp = old.cryo_temp
        end
        if old.hot_amt ~= nil then
          rec.custom.hot_amt = old.hot_amt
        end
        if old.had_effect and ent.local_effect ~= nil then
          rec.has_local_effect = true
        end
      end
      -- Backfill cross-domain receiver/target registration so pre-Wave-1 saves immediately
      -- receive optical laser & particle-beam ignition telemetry.
      if opt_mod and opt_mod.ensure_receiver then
        opt_mod.ensure_receiver(ent)
      end
      if he_mod and he_mod.ensure_target then
        he_mod.ensure_target(ent)
      end
    end
  end

  if type(legacy_fusion) == "table" and next(legacy_fusion) ~= nil then
    er.cryogenics.fusion_reactors = {}
  end
  mc.legacy_migrated = true
end

function M.on_configuration_changed(data)
  local mc = get_mc()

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

  migrate_legacy_entities(mc)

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
  -- Lazy O(1) migration fallback for same-version overwrite loads where on_configuration_changed did not fire
  local er = er_storage.get()
  local cryo_fr = er and er.cryogenics and er.cryogenics.fusion_reactors
  if (not mc.legacy_migrated) or (type(cryo_fr) == "table" and next(cryo_fr) ~= nil) then
    migrate_legacy_entities(mc)
  end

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

          local elapsed_ticks
          if rec.last_eval_tick ~= nil then
            elapsed_ticks = clamp(tick - rec.last_eval_tick, 0, 300)
          else
            elapsed_ticks = clamp(tonumber(dt_ticks) or 30, 0, 300)
          end
          rec.last_eval_tick = tick

          local r1, r2, r3, r4 = h.evaluate(rec, tick, elapsed_ticks, bus)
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

          apply_entity_effect(rec, entity, effective_mult, prod_bonus, tripped,
            (extra and extra.skip_local_effect == true) or (h.skip_local_effect == true))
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
      elseif not localised then
        dval = flatten_for_remote(dval)
      end
      metrics[#metrics + 1] = { label = dlabel, value = dval }
    end
  end

  if extra and type(extra.extra_metrics) == "table" then
    for i = 1, #extra.extra_metrics do
      local em = extra.extra_metrics[i]
      if type(em) == "table" and em.label ~= nil and em.value ~= nil then
        metrics[#metrics + 1] = {
          label = localised and em.label or (type(em.label_fallback) == "string" and em.label_fallback or flatten_for_remote(em.label)),
          value = localised and em.value or (type(em.value_fallback) == "string" and em.value_fallback or flatten_for_remote(em.value))
        }
      end
    end
  end

  local status_text, status_level
  if extra and extra.custom_status_text ~= nil then
    status_text = localised and extra.custom_status_text or flatten_for_remote(extra.custom_status_text)
    status_level = extra.status_level or "ok"
  else
    -- Respect real Factorio machine status (no_recipe / no_power / low_temperature / shortages / full_output)
    -- before falling back to synergy-score status so idle or stalled machines never report "Operating".
    local ent = rec.entity
    local S = defines.entity_status
    local st = (ent.type ~= "container") and ent.status or nil
    if st == S.no_recipe then
      status_text = localised and { "er-advanced.select-recipe" } or "Select a recipe"
      status_level = "warn"
    elseif st == S.no_power then
      status_text = localised and { "er-advanced.no-power" } or "No power"
      status_level = "error"
    elseif st == S.low_power then
      status_text = localised and { "er-advanced.low-power" } or "Low power"
      status_level = "warn"
    elseif st == S.low_temperature then
      status_text = localised and { "entity-status.low-temperature" } or "Low temperature"
      status_level = "warn"
    elseif st == S.full_output or st == S.waiting_for_space_in_destination then
      status_text = localised and { "er-advanced.output-full" } or "Output full"
      status_level = "warn"
    elseif st == S.item_ingredient_shortage or st == S.no_ingredients then
      status_text = localised and { "er-advanced.item-shortage" } or "Missing ingredients"
      status_level = "warn"
    elseif st == S.fluid_ingredient_shortage or st == S.input_fluid_too_hot or st == S.missing_required_fluid then
      status_text = localised and { "er-advanced.fluid-shortage" } or "Missing input fluid"
      status_level = "warn"
    elseif st == S.no_minable_resources then
      status_text = localised and { "er-drive.no-ore" } or "No minable resources"
      status_level = "warn"
    elseif st == S.disabled_by_control_behavior then
      status_text = localised and { "er-advanced.circuit-off" } or "Disabled by circuit"
      status_level = "warn"
    elseif st == S.recipe_not_researched then
      status_text = localised and { "er-advanced.recipe-locked" } or "Recipe not researched"
      status_level = "warn"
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
  end

  local bottlenecks = {}
  if extra and type(extra.bottlenecks) == "table" then
    for i = 1, #extra.bottlenecks do
      local tip = extra.bottlenecks[i]
      if tip ~= nil and tip ~= "" then
        bottlenecks[#bottlenecks + 1] = localised and tip or flatten_for_remote(tip)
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
    if (not localised) and type(actions) == "table" then
      local plain_actions = {}
      for i = 1, #actions do
        local a = actions[i]
        if type(a) == "table" then
          plain_actions[#plain_actions + 1] = {
            id = a.id,
            caption = flatten_for_remote(a.caption),
            tooltip = a.tooltip ~= nil and flatten_for_remote(a.tooltip) or nil,
            enabled = a.enabled
          }
        end
      end
      actions = plain_actions
    end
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
