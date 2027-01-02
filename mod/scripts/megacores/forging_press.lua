-- Factorio: Megastructures — Wave 1 Megastructure Core #8: Heavy Shaft-Driven T5 Isothermal Forging Press
-- Runtime handler for `er-forging-press` (5x5):
--   1. Multi-physics synergy (floor=0.25x, max=2.50x, gamma=1.25):
--        - `t5_temp`        (0.35): clamp((T - 750) / 350, 0, 1); T >= 1100 °C unlocks +40% molding productivity
--        - `mech_stroke`    (0.40): clamp((rpm / 90) * alpha, 0, 1) via W/E rigid shaft network
--        - `airflow_descale`(0.25): clamp(airflow / 1.0, 0, 1) via open pneumatic airflow
--   2. Periodic Heavy Hammer Impact Stroke & T5 Yield-Strength Softening:
--        - 180-tick (3 s) cycle: 60 ticks (1 s) downstroke impact (2.0x peak torque) + 120 ticks return (1.0x).
--        - Base/peak torque 180/360 N·m at 750 °C continuously drops by 35% to 117/234 N·m at >= 1100 °C,
--          creating a direct engineering tradeoff between T5 heating and 2:1 Gearbox + Flywheel torque buffering.
--   3. Deterministic Issue #35 Protection (`forging-die-overheat` / `forging-restore-airflow`):
--        - High-load forging (score >= 0.40) with insufficient die cooling airflow (< 0.30) trips safely
--          in 18 s (0 HP loss); latches until cooling airflow >= 0.40 (or core < 750 °C) and auto-resumes in 12 s.

local protection = require("scripts.util.protection")

local M = {
  entity_names = { "er-forging-press" },
  floor_mult   = 0.25,
  max_mult     = 2.50,
  curve_gamma  = 1.25
}

local MIN_WORK_TEMP_C     = 750.0
local T5_TEMP_C           = 1100.0
local T5_TEMP_SPAN_C      = T5_TEMP_C - MIN_WORK_TEMP_C -- 350 °C
local T5_PROD_BONUS       = 0.40
local T5_TORQUE_REDUCTION = 0.35

local BASE_RETURN_TAU_NM  = 180.0
local BASE_IMPACT_TAU_NM  = 360.0
local STROKE_PERIOD_TICKS = 180   -- 3.0 s full forging cycle
local IMPACT_WINDOW_TICKS = 60    -- 1.0 s heavy downstroke peak (2.0x torque)

local REF_RPM             = 90.0
local REF_AIRFLOW         = 1.0
local MIN_SAFE_AIRFLOW    = 0.30
local RECOVER_AIRFLOW     = 0.40
local HIGH_LOAD_SCORE     = 0.40

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function clear_glow(rec)
  local custom = rec and rec.custom
  if custom and custom.die_glow then
    if custom.die_glow.valid then
      custom.die_glow.destroy()
    end
    custom.die_glow = nil
  end
end

local function update_die_glow(rec, entity, show, is_impact)
  local custom = rec.custom
  if not show then
    clear_glow(rec)
    return
  end

  local intensity = is_impact and 0.85 or 0.50
  local scale = is_impact and 3.8 or 3.1
  local light = custom.die_glow
  if light and light.valid then
    light.intensity = intensity
    light.scale = scale
  else
    custom.die_glow = rendering.draw_light({
      sprite = "utility/light_medium",
      target = entity,
      surface = entity.surface,
      color = { r = 1.00, g = 0.62, b = 0.20 },
      intensity = intensity,
      scale = scale
    })
  end
end

function M.on_built(rec, _entity, _bus)
  local c = rec.custom
  c.temp_c = 15.0
  c.is_t5 = false
  c.torque_scale = 1.0
  c.base_torque_nm = BASE_RETURN_TAU_NM
  c.peak_torque_nm = BASE_IMPACT_TAU_NM
  c.torque_demand_nm = 0.0
  c.stroke_phase = "idle"
  c.rpm = 0.0
  c.alpha = 1.0
  c.airflow = 0.0
  c.die_glow = nil
end

function M.on_removed(rec, _unit, _surface_index, _bounds, _event, _bus)
  clear_glow(rec)
end

function M.evaluate(rec, tick, _dt_ticks, bus)
  local entity = rec.entity
  local unit = rec.unit_number
  local custom = rec.custom

  -- 1. T5 Die Temperature & Yield-Strength Softening
  local temp = entity.temperature or 15.0
  local d_temp = clamp((temp - MIN_WORK_TEMP_C) / T5_TEMP_SPAN_C, 0.0, 1.0)
  local is_t5 = (temp >= T5_TEMP_C)
  local prod_bonus = is_t5 and T5_PROD_BONUS or 0.0

  local torque_scale = 1.0 - (T5_TORQUE_REDUCTION * d_temp) -- 1.00 @ 750 °C -> 0.65 @ 1100 °C
  local base_tau = BASE_RETURN_TAU_NM * torque_scale        -- 180 -> 117 N·m
  local peak_tau = BASE_IMPACT_TAU_NM * torque_scale        -- 360 -> 234 N·m

  -- 2. Mechanical Shaft Drive (RPM * alpha) & Periodic 2x Downstroke Impact Load
  local mech = bus and bus.modules and bus.modules.mechanical
  local rpm, alpha = 0.0, 1.0
  if mech and mech.get_machine_rpm then
    local r, a = mech.get_machine_rpm(unit)
    rpm = r or 0.0
    alpha = a or 1.0
  end
  local d_mech = clamp((rpm / REF_RPM) * alpha, 0.0, 1.0)

  -- 3. Open Pneumatic Airflow (Descaling & Die Cooling)
  local pneu = bus and bus.modules and bus.modules.pneumatic
  local airflow = (pneu and pneu.get_entity_airflow) and (pneu.get_entity_airflow(entity) or 0.0) or 0.0
  local d_air = clamp(airflow / REF_AIRFLOW, 0.0, 1.0)

  -- 4. Synergy Score & Active Forging State
  local score = clamp(0.35 * d_temp + 0.40 * d_mech + 0.25 * d_air, 0.0, 1.0)
  local prev_p = protection.get_state(unit)
  local is_tripped = (prev_p ~= nil and prev_p.tripped == true)
  local recipe = entity.get_recipe()
  local is_forging = (entity.status == defines.entity_status.working) or entity.is_crafting()

  -- Deterministic 180-tick forging stroke cycle (60-tick downstroke impact + 120-tick return)
  local phase_tick = (tick + ((unit * 37) % STROKE_PERIOD_TICKS)) % STROKE_PERIOD_TICKS
  local is_impact = (phase_tick < IMPACT_WINDOW_TICKS)

  local applied_tau = 0.0
  local stroke_phase = "idle"
  if (not is_tripped) and recipe ~= nil and temp >= MIN_WORK_TEMP_C and is_forging then
    applied_tau = is_impact and peak_tau or base_tau
    stroke_phase = is_impact and "impact" or "return"
  end

  if mech and mech.set_dynamic_load then
    mech.set_dynamic_load(unit, applied_tau)
  end

  -- Persist rich telemetry for inspector & remote test assertions
  custom.temp_c = temp
  custom.is_t5 = is_t5
  custom.torque_scale = torque_scale
  custom.base_torque_nm = base_tau
  custom.peak_torque_nm = peak_tau
  custom.torque_demand_nm = applied_tau
  custom.stroke_phase = stroke_phase
  custom.rpm = rpm
  custom.alpha = alpha
  custom.airflow = airflow

  -- 5. Deterministic Issue #35 Protection (`forging-die-overheat` / `forging-restore-airflow`)
  local deficit = -1.0
  local reason_arg = nil
  if is_tripped then
    -- Remain latched until cooling airflow >= 0.40 (or furnace cools below working threshold)
    if airflow < RECOVER_AIRFLOW and temp >= MIN_WORK_TEMP_C then
      deficit = 0.25
      reason_arg = string.format("A=%.2f / %.2f", airflow, RECOVER_AIRFLOW)
    else
      deficit = -1.0
    end
  elseif is_forging and score >= HIGH_LOAD_SCORE and airflow < MIN_SAFE_AIRFLOW then
    deficit = clamp((MIN_SAFE_AIRFLOW - airflow) / MIN_SAFE_AIRFLOW, 0.55, 1.0)
    reason_arg = string.format("A=%.2f", airflow)
  elseif is_forging and score >= HIGH_LOAD_SCORE and airflow < RECOVER_AIRFLOW then
    -- Hysteresis band [0.30, 0.40): gradual stress decay without oscillation
    deficit = -0.25
  end

  local prot_opts = {
    deficit = deficit,
    k_up = 1.0 / 18.0,    -- 18 s sustained uncooled high-load forging -> protective trip
    k_down = 0.75 / 12.0, -- 12 s deterministic annealing recovery once airflow >= 0.40
    reason_key = "forging-die-overheat",
    recovery_key = "forging-restore-airflow",
    reason_arg = reason_arg,
    manage_disable = true
  }

  -- 6. Subtle T5 Molten Die Glow (pulses on impact stroke)
  update_die_glow(rec, entity, is_t5 and is_forging and (not is_tripped), is_impact)

  -- 7. Dimensions, Extra Metrics & Actionable Bottlenecks
  local dims = {
    {
      id = "t5_temp",
      label_key = "dim-t5-temp",
      label_fallback = "Die Temperature (T5)",
      weight = 0.35,
      norm = d_temp,
      raw_value = temp,
      value_text = is_t5
        and string.format("%.0f °C (T5 +40%%)", temp)
        or string.format("%.0f / 1100 °C", temp),
      status = is_t5 and "ok" or (temp >= MIN_WORK_TEMP_C and "warn" or "low")
    },
    {
      id = "mech_stroke",
      label_key = "dim-mech-stroke",
      label_fallback = "Press Shaft Drive",
      weight = 0.40,
      norm = d_mech,
      raw_value = rpm * alpha,
      value_text = string.format("%.1f / 90 RPM (α=%.2f)", rpm, alpha),
      status = (d_mech >= 0.80 and "ok") or (d_mech > 0.05 and "warn") or "low"
    },
    {
      id = "airflow_descale",
      label_key = "dim-airflow-descale",
      label_fallback = "Descaling Airflow",
      weight = 0.25,
      norm = d_air,
      raw_value = airflow,
      value_text = string.format("A=%.2f / 1.00", airflow),
      status = (d_air >= 0.75 and "ok") or (airflow >= MIN_SAFE_AIRFLOW and "warn") or "low"
    }
  }

  local stroke_val
  if stroke_phase == "impact" then
    stroke_val = string.format("IMPACT %.0f N·m (base %.0f / peak %.0f)", applied_tau, base_tau, peak_tau)
  elseif stroke_phase == "return" then
    stroke_val = string.format("RETURN %.0f N·m (base %.0f / peak %.0f)", applied_tau, base_tau, peak_tau)
  else
    stroke_val = string.format("IDLE (base %.0f / peak %.0f N·m)", base_tau, peak_tau)
  end

  local t5_bonus_val = is_t5
    and string.format("+40%% prod · -%.0f%% torque", (1.0 - torque_scale) * 100.0)
    or string.format("0%% prod · -%.0f%% torque (need >= 1100 °C)", (1.0 - torque_scale) * 100.0)

  local extra_metrics = {
    { label = { "er-megacore.metric-forging-stroke" }, value = stroke_val },
    { label = { "er-megacore.metric-forging-t5-prod" }, value = t5_bonus_val }
  }

  local bottlenecks = {}
  if not is_t5 then
    bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-forging-t5-temp" }
  end
  if d_mech < 0.75 then
    bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-forging-mech-stroke" }
  end
  if airflow < MIN_SAFE_AIRFLOW then
    bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-forging-airflow" }
  end

  return {
    dims = dims,
    prod_bonus = prod_bonus,
    prot_opts = prot_opts,
    extra = {
      extra_metrics = extra_metrics,
      bottlenecks = bottlenecks
    }
  }
end

return M
