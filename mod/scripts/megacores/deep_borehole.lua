-- Factorio: Megastructures — Wave 1 Core #2: Deep-Crust Borehole Core Runtime
-- Entity: er-deep-crust-borehole (7x7 assembling-machine, infinite deep crustal extraction on any land)
-- Physics Synergy (floor 0.15x -> max 2.20x, gamma 1.30):
--   1. mech_torque      (0.40): dual W/E shaft RPM/90 * alpha; base 280 N*m reduced linearly to 160 N*m at 4 MW irradiance
--   2. cryo_cooling     (0.30): inlet er-thermal-coolant T_in (+15 C -> 0.25, 0 C -> 0.65, <= -40 C -> 1.0)
--   3. optical_spalling (0.30): focused laser/heliostat beam irradiance at wellhead (4 MW full)
-- #35 Protection: hot coolant return or acid slurry outlet >= 90% fill (backpressure), OR high-power laser
--   spalling (>= 1.5 MW) with warm inlet coolant (> 5 C) triggers deterministic blowout-preventer trip in 15 s,
--   auto-recovers in 12 s once outlets drain < 70% and inlet cooling restored (0 HP loss).

local energy = require("scripts.util.energy")
local protection = require("scripts.util.protection")

local BASE_TAU_NM = 280.0
local SPALLED_TAU_NM = 160.0
local TARGET_RPM = 90.0
local TARGET_IRRADIANCE_W = 4.0e6
local LASER_OVERHEAT_IRRADIANCE_W = 1.5e6
local LASER_MAX_SAFE_COOLANT_C = 5.0
local LASER_GLOW_MIN_W = 250.0e3

local BACKPRESSURE_TRIP_FILL = 0.90
local BACKPRESSURE_RECOVER_FILL = 0.70

local S = defines.entity_status

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function clear_wellhead_glow(rec)
  if rec.visual_ids then
    for i = #rec.visual_ids, 1, -1 do
      local obj = rec.visual_ids[i]
      if obj and obj.valid then
        obj.destroy()
      end
      rec.visual_ids[i] = nil
    end
  end
end

local function sync_wellhead_glow(rec, entity, irradiance_w, d_opt, tripped)
  if tripped or irradiance_w < LASER_GLOW_MIN_W or not (entity and entity.valid) then
    clear_wellhead_glow(rec)
    return
  end
  if not (rendering and rendering.draw_light and entity.surface and entity.surface.valid) then
    return
  end
  local intensity = 0.30 + 0.55 * clamp(d_opt, 0.0, 1.0)
  local scale = 2.2 + 1.8 * clamp(d_opt, 0.0, 1.0)
  local existing = rec.visual_ids and rec.visual_ids[1]
  if existing and existing.valid then
    existing.intensity = intensity
    existing.scale = scale
    return
  end
  rec.visual_ids = rec.visual_ids or {}
  rec.visual_ids[1] = rendering.draw_light({
    sprite = "utility/light_medium",
    surface = entity.surface,
    target = entity,
    color = { r = 1.00, g = 0.62, b = 0.24 },
    intensity = intensity,
    scale = scale
  })
end

-- Read fluid temperature/amount from input box 1, falling back to connected pipe segment
-- so telemetry does not blink between crafting batches.
local function read_inlet_coolant(entity)
  local fc = entity.fluids_count or 0
  if fc < 1 then return false, 15.0, 0.0 end
  local f = entity.get_fluid(1)
  if f and f.name == "er-thermal-coolant" and (f.amount or 0) > 0.05 then
    return true, f.temperature or 15.0, f.amount or 0.0
  end
  local nbs = entity.get_fluid_box_neighbours(1)
  if nbs then
    for i = 1, #nbs do
      local nb = nbs[i]
      local ne = nb and nb.entity
      if ne and ne.valid and nb.index and nb.index >= 1 and nb.index <= (ne.fluids_count or 0) then
        local nf = ne.has_fluid_segment(nb.index)
          and ne.get_fluid_segment_fluid(nb.index)
          or  ne.get_fluid(nb.index)
        if nf and nf.name == "er-thermal-coolant" and (nf.amount or 0) > 0.05 then
          return true, nf.temperature or 15.0, nf.amount or 0.0
        end
      end
    end
  end
  return false, 15.0, 0.0
end

-- Map inlet coolant temperature to [0, 1]: +15 C -> 0.25, 0 C -> 0.65, <= -40 C -> 1.0
local function map_cryo_cooling_norm(has_coolant, temp_c)
  if not has_coolant then return 0.0 end
  if temp_c <= -40.0 then
    return 1.0
  elseif temp_c <= 0.0 then
    return 0.65 + 0.35 * ((0.0 - temp_c) / 40.0)
  elseif temp_c <= 15.0 then
    return 0.25 + 0.40 * ((15.0 - temp_c) / 15.0)
  end
  return clamp(0.25 * math.max(0.0, (45.0 - temp_c) / 30.0), 0.0, 0.25)
end

-- Extract recipe batch output sizes for hot coolant (box 3) and acid effluent (box 5)
local function get_recipe_output_batches(recipe)
  local hot_batch = 40.0
  local acid_batch = 25.0
  if recipe and recipe.products then
    for i = 1, #recipe.products do
      local p = recipe.products[i]
      if p.type == "fluid" then
        local amt = p.amount or p.amount_max or p.amount_min or 0
        if p.name == "er-thermal-coolant" and amt > 0 then
          hot_batch = amt
        elseif p.name == "er-acid-effluent" and amt > 0 then
          acid_batch = amt
        end
      end
    end
  end
  return hot_batch, acid_batch
end

-- Compute effective fill ratio in [0, 1] accounting for BOTH physical fluidbox capacity
-- and Factorio 2.1's native 2x-batch assembler output stall ceiling.
local function compute_outlet_fill(entity, box_idx, batch_amt, is_full_output)
  local fc = entity.fluids_count or 0
  if fc < box_idx then return 0.0, 0.0 end
  local f = entity.get_fluid(box_idx)
  local amt = (f and f.amount) or 0.0
  local cap = entity.get_fluid_capacity(box_idx) or 400.0
  local stall_cap = math.min(cap, math.max(batch_amt * 2.0, 40.0))
  local fill = math.max(amt / math.max(1.0, cap), amt / math.max(1.0, stall_cap))
  if is_full_output and amt >= batch_amt * 0.95 then
    fill = math.max(fill, 0.95)
  end
  return clamp(fill, 0.0, 1.0), amt
end

return {
  entity_names = { "er-deep-crust-borehole" },
  floor_mult   = 0.15,
  max_mult     = 2.20,
  curve_gamma  = 1.30,

  on_built = function(rec, _entity, _bus)
    rec.custom.was_running = false
    rec.custom.target_tau = BASE_TAU_NM
    rec.custom.irradiance_w = 0.0
    rec.custom.coolant_temp = 15.0
    rec.custom.max_backpressure = 0.0
  end,

  on_removed = function(rec, _unit, _surface_index, _bounds, _event, _bus)
    clear_wellhead_glow(rec)
  end,

  evaluate = function(rec, _tick, _dt_ticks, bus)
    local entity = rec.entity
    local unit = rec.unit_number
    local custom = rec.custom

    local recipe = entity.get_recipe()
    local st = entity.status
    local prev_p = protection.get_state(unit)
    local is_tripped = prev_p and prev_p.tripped == true
    local is_working = (not is_tripped) and (st == S.working or st == S.low_power or entity.is_crafting())

    if is_working then
      custom.was_running = true
    elseif not recipe then
      custom.was_running = false
    end

    -- 1. Sample focused optical beam irradiance at borehole wellhead
    local optics = bus and bus.modules and bus.modules.optics
    local beam_w, focus, irradiance_w = 0.0, 1.0, 0.0
    if optics and optics.get_received_beam then
      local w, f, irr = optics.get_received_beam(unit)
      beam_w = math.max(0.0, w or 0.0)
      focus = math.max(1.0, f or 1.0)
      irradiance_w = math.max(0.0, irr or (beam_w * focus))
    end
    local d_opt = clamp(irradiance_w / TARGET_IRRADIANCE_W, 0.0, 1.0)

    -- Thermal rock spalling linearly cuts required shaft torque from 280 N*m down to 160 N*m at 4 MW
    local target_tau = BASE_TAU_NM - (BASE_TAU_NM - SPALLED_TAU_NM) * d_opt

    -- 2. Apply dynamic load & sample dual-shaft RPM/alpha
    local mechanical = bus and bus.modules and bus.modules.mechanical
    local rpm, alpha = 0.0, 1.0
    if mechanical then
      if mechanical.set_dynamic_load then
        mechanical.set_dynamic_load(unit, (is_tripped or not recipe) and 0.0 or target_tau)
      end
      if mechanical.get_machine_rpm then
        local r, a = mechanical.get_machine_rpm(unit)
        rpm = math.max(0.0, r or 0.0)
        alpha = clamp(a or 1.0, 0.0, 1.0)
      end
    end
    local d_mech = clamp((rpm / TARGET_RPM) * alpha, 0.0, 1.0)

    -- 3. Sample inlet cryogenic drilling coolant temperature
    local has_coolant, coolant_temp = read_inlet_coolant(entity)
    local d_cryo = map_cryo_cooling_norm(has_coolant, coolant_temp)

    -- 4. Inspect hot coolant return (box 3) & mandatory acid slurry outlet (box 5) backpressure
    local hot_batch, acid_batch = get_recipe_output_batches(recipe)
    local is_full_out = (st == S.full_output)
    local hot_fill, hot_amt   = compute_outlet_fill(entity, 3, hot_batch, is_full_out)
    local acid_fill, acid_amt = compute_outlet_fill(entity, 5, acid_batch, is_full_out)
    local max_fill = math.max(hot_fill, acid_fill)

    local laser_overheat = (irradiance_w >= LASER_OVERHEAT_IRRADIANCE_W)
      and ((not has_coolant) or (coolant_temp > LASER_MAX_SAFE_COOLANT_C))

    custom.target_tau = target_tau
    custom.irradiance_w = irradiance_w
    custom.beam_w = beam_w
    custom.focus = focus
    custom.coolant_temp = coolant_temp
    custom.has_coolant = has_coolant
    custom.hot_fill = hot_fill
    custom.acid_fill = acid_fill
    custom.hot_amt = hot_amt
    custom.acid_amt = acid_amt
    custom.max_backpressure = max_fill
    custom.rpm = rpm
    custom.alpha = alpha

    -- Update lightweight wellhead optical spalling glow
    sync_wellhead_glow(rec, entity, irradiance_w, d_opt, is_tripped)

    -- 5. #35 Deterministic Blowout-Preventer Protection (0 HP loss, auto-recovery)
    local engaged = is_working or custom.was_running or is_full_out
      or (max_fill >= BACKPRESSURE_TRIP_FILL) or laser_overheat
      or (prev_p and ((prev_p.u or 0) > 0.001 or is_tripped))
    local deficit = -1.0
    local reason_arg = nil

    if recipe and engaged then
      if acid_fill >= BACKPRESSURE_TRIP_FILL then
        deficit = 1.0
        reason_arg = string.format("acid %.0f%%", acid_fill * 100.0)
      elseif hot_fill >= BACKPRESSURE_TRIP_FILL then
        deficit = 1.0
        reason_arg = string.format("coolant %.0f%%", hot_fill * 100.0)
      elseif laser_overheat then
        deficit = 1.0
        reason_arg = has_coolant
          and string.format("%.1f °C", coolant_temp)
          or  "no cryo"
      elseif is_tripped then
        -- Hold trip latched until both outlets drain < 70% AND laser thermal runaway is cleared
        if acid_fill >= BACKPRESSURE_RECOVER_FILL or hot_fill >= BACKPRESSURE_RECOVER_FILL or laser_overheat then
          deficit = 0.25
          reason_arg = (acid_fill >= hot_fill)
            and string.format("acid %.0f%%", acid_fill * 100.0)
            or  string.format("coolant %.0f%%", hot_fill * 100.0)
        else
          deficit = -1.0
        end
      elseif max_fill >= BACKPRESSURE_RECOVER_FILL then
        deficit = -0.25
      else
        deficit = -1.0
      end
    end

    local dims = {
      {
        id = "mech_torque",
        label_key = "dim-mech-torque",
        label_fallback = "Shaft Torque & Speed",
        weight = 0.40,
        norm = d_mech,
        raw_value = rpm,
        value_text = string.format("%s · %s (α=%.2f)", energy.format_rpm(rpm), energy.format_torque(target_tau), alpha),
        status = d_mech >= 0.85 and "ok" or (d_mech >= 0.35 and "warn" or "low")
      },
      {
        id = "cryo_cooling",
        label_key = "dim-cryo-cooling",
        label_fallback = "Drilling Coolant Temp",
        weight = 0.30,
        norm = d_cryo,
        raw_value = coolant_temp,
        value_text = has_coolant and energy.format_temp(coolant_temp) or "0",
        status = d_cryo >= 0.85 and "ok" or (d_cryo >= 0.40 and "warn" or "low")
      },
      {
        id = "optical_spalling",
        label_key = "dim-optical-spalling",
        label_fallback = "Optical Rock Spalling",
        weight = 0.30,
        norm = d_opt,
        raw_value = irradiance_w,
        value_text = string.format("%s (%.1fx)", energy.format_watts(irradiance_w), focus),
        status = d_opt >= 0.80 and "ok" or (d_opt >= 0.25 and "warn" or "low")
      }
    }

    local bottlenecks = {}
    if max_fill >= BACKPRESSURE_RECOVER_FILL then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-borehole-drain" }
    end
    if d_mech < 0.75 then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-borehole-shaft" }
    end
    if d_cryo < 0.80 then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-borehole-cryo" }
    end
    if d_opt < 0.75 then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-borehole-optics" }
    end

    return {
      dims = dims,
      prod_bonus = 0.0,
      prot_opts = {
        deficit = deficit,
        k_up = 1.0 / 15.0,
        k_down = 0.75 / 12.0,
        reason_key = "borehole-blowout-preventer",
        recovery_key = "borehole-clear-return-cool",
        reason_arg = reason_arg,
        manage_disable = true
      },
      extra = {
        bottlenecks = (#bottlenecks > 0) and bottlenecks or nil,
        extra_metrics = {
          {
            label = { "er-megacore.metric-borehole-torque" },
            value = energy.format_torque(target_tau)
          },
          {
            label = { "er-megacore.metric-borehole-backpressure" },
            value = string.format("%.0f%% / %.0f%%", hot_fill * 100.0, acid_fill * 100.0)
          }
        }
      }
    }
  end,

  get_selection_overlay = function(_rec, entity, bus)
    if not (entity and entity.valid) then return nil end
    local grid = bus and bus.grid
    if not grid then return nil end
    local pos = entity.position
    local dir = grid.snap_cardinal(entity.direction)
    local primitives = {}

    -- Highlight dual W/E heavy shaft ports ({-3,-1}, {-3,1}, {3,-1}, {3,1})
    for _, port in ipairs({
      { dx = -3, dy = -1, dir = defines.direction.west },
      { dx = -3, dy =  1, dir = defines.direction.west },
      { dx =  3, dy = -1, dir = defines.direction.east },
      { dx =  3, dy =  1, dir = defines.direction.east }
    }) do
      local rx, ry = grid.rotate_offset(port.dx, port.dy, dir)
      local wdir = (port.dir + dir) % 16
      local v = grid.dir_vector(wdir)
      local cx, cy = pos.x + rx, pos.y + ry
      primitives[#primitives + 1] = {
        type = "line",
        from = { cx, cy },
        to = { cx + v.x * 0.7, cy + v.y * 0.7 },
        color = { r = 0.96, g = 0.78, b = 0.24, a = 0.90 },
        width = 3
      }
    end

    -- Highlight central optical spalling wellhead target
    primitives[#primitives + 1] = {
      type = "circle",
      target = { pos.x, pos.y },
      radius = 1.15,
      color = { r = 0.36, g = 0.98, b = 0.62, a = 0.80 },
      filled = false,
      width = 2
    }

    return primitives
  end
}
