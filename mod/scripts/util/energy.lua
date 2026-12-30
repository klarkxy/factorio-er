-- Engineering Revolution / Factorio: Megastructures — Unified Energy Accounting & Conservation Constants
-- Every cross-domain conversion is strictly dissipative or energy-conserving (no free-energy loops).

local M = {}

-- Mechanical Sharing & Rigid-Shaft Torque Reference (#20, #22)
M.BASE_RPM = 60.0                      -- 60 RPM = 1.0x crafting / mining speed
M.KAPPA = 100.0                        -- P_mech [W] = 100 * RPM * Torque [N*m] (60 RPM * 1 N*m = 6 kW)
M.KAPPA_WATTS_PER_RPM_NM = 100.0       -- Alias matching PR-1a mechanical.lua
M.WATTS_PER_RPM = 5000.0               -- Bridge unit (1 eq RPM = 5 kW mechanical)
M.BLOWER_RATED_TORQUE_NM = 20.0        -- 120 kW mechanical input @ 60 RPM
M.MIN_SPEED_BONUS = -0.98              -- Clean 0.02 (-98%) floor; prevents 1e-04 (-99.99%) UI leak (#30, #004)
M.MAX_SPEED_BONUS = 100.0              -- Factorio 2.1 speed_limits.high ceiling

-- Canonical 5 Native HeatBuffer Temperature Tiers (Celsius, zero Lua ambient cooling)
M.AMBIENT_TEMP_C = 15.0
M.TEMP_TIER_1 = 90.0                   -- T1: Low-grade / waste heat (evaporator, bioreactor jacket)
M.TEMP_TIER_2 = 165.0                  -- T2: Low-pressure steam & distillation
M.TEMP_TIER_3 = 350.0                  -- T3: Base metallurgy & HP steam
M.TEMP_TIER_4 = 750.0                  -- T4: Heavy continuous metallurgy & steel/alloys
M.TEMP_TIER_5 = 1100.0                 -- T5: Refractory, nuclear & converged optical
M.HEAT_MAX_TEMP = 1200.0               -- Universal native HeatBuffer ceiling

-- Mechanical Transmission & Cross-Domain Conversion Efficiencies (strictly < 1.0 on every closed round-trip!)
M.SHAFT_DRAG_NM                    = 0.08   -- Surface shaft bearing drag torque per tile (N*m)
M.UG_SHAFT_DRAG_NM                 = 0.35   -- Underground shaft drop-gear drag per paired span (N*m)
M.GEARBOX_EFFICIENCY               = 0.96   -- Per-gearbox mesh efficiency (< 1.0)
M.FLYWHEEL_EFFICIENCY              = 0.95   -- Charge & discharge efficiency each way (round-trip 0.9025 < 1.0)
M.COMBUSTION_ENGINE_EFFICIENCY     = 0.80   -- Chemical fuel -> Mechanical shaft work
M.STEAM_ENGINE_EFFICIENCY          = 0.85   -- 165C+ Steam thermal -> Mechanical shaft work
M.HP_TURBINE_EFFICIENCY            = 0.88   -- 350C+ High-pressure steam -> Mechanical shaft work
M.GENERATOR_EFFICIENCY             = 0.85   -- Mechanical W -> Electric W
M.GENERATOR_MAX_EFFICIENCY         = 0.92   -- Module-boosted ceiling for er-generator
M.MOTOR_EFFICIENCY                 = 0.85   -- Electric W -> Mechanical W
M.ELECTRIC_ROUND_TRIP_EFFICIENCY   = M.GENERATOR_EFFICIENCY * M.MOTOR_EFFICIENCY -- 0.7225 < 1.0
M.ELECTRIC_HEATER_EFFICIENCY       = 0.92   -- Electric W -> Thermal W (3.68 MW / 4.00 MW)
M.UNDERGROUND_HEAT_PIPE_EFFICIENCY = 0.92   -- 8% transfer loss across underground heat-pipe span
M.WASTE_HEAT_RECOVERY_CAP          = 0.35   -- Max fraction of consumed furnace thermal power recoverable
M.WASTE_HEAT_MAX_TEMP_C            = 350.0  -- Thermodynamic grade cap (<= 350 °C)
M.BLOWER_AERO_EFFICIENCY           = 0.75   -- Shaft/Fan input -> Open airflow jet kinetic power
M.WIND_CAPTURE_EFFICIENCY          = 0.70   -- Open airflow jet -> Windwheel shaft power
M.WIND_COUPLING_MAX_EFFICIENCY     = M.BLOWER_AERO_EFFICIENCY * M.WIND_CAPTURE_EFFICIENCY -- 0.525 < 1.0
M.HEAT_PUMP_DEFAULT_COP            = 2.50   -- Q_cold = COP * W_elec; Q_hot = Q_cold + W_elec (strictly conserved)
M.LASER_EFFICIENCY                 = 0.70   -- Electric W -> Optical beam W
M.OPTICAL_PV_EFFICIENCY            = 0.65   -- Optical beam W -> Electric W (round-trip = 0.455 < 1.0)
M.OPTICAL_ABSORBER_EFFICIENCY      = 0.90   -- Optical beam W -> Thermal W

function M.get_temp_tier(temp_c)
  local t = temp_c or M.AMBIENT_TEMP_C
  if t >= M.TEMP_TIER_5 then
    return "tier_5", 5
  elseif t >= M.TEMP_TIER_4 then
    return "tier_4", 4
  elseif t >= M.TEMP_TIER_3 then
    return "tier_3", 3
  elseif t >= M.TEMP_TIER_2 then
    return "tier_2", 2
  elseif t >= M.TEMP_TIER_1 then
    return "tier_1", 1
  end
  return "tier_0", 0
end

function M.get_rpm_cap()
  local setting = settings and settings.startup and settings.startup["er-rpm-cap"]
  local cap = setting and setting.value or 0
  return cap > 0 and cap or nil
end

function M.clamp_rpm(rpm, cap_override)
  if rpm <= 0 then return 0 end
  local cap = cap_override ~= nil and cap_override or M.get_rpm_cap()
  if cap and cap > 0 and rpm > cap then
    return cap
  end
  return rpm
end

function M.rpm_to_speed_mult(rpm, cap_override)
  local eff = M.clamp_rpm(rpm, cap_override)
  return eff / M.BASE_RPM
end

function M.rpm_to_speed_bonus(rpm, cap_override)
  local mult = M.rpm_to_speed_mult(rpm, cap_override)
  local bonus = mult - 1.0
  if bonus < M.MIN_SPEED_BONUS then
    return M.MIN_SPEED_BONUS
  elseif bonus > M.MAX_SPEED_BONUS then
    return M.MAX_SPEED_BONUS
  end
  return bonus
end

-- Rigid-Shaft Torque × RPM <-> Mechanical Power (Watts)
function M.mech_watts(rpm, torque_nm)
  return math.max(0, rpm or 0) * math.max(0, torque_nm or 0) * M.KAPPA_WATTS_PER_RPM_NM
end

M.mech_power_watts = M.mech_watts

function M.gen_mech_to_electric_w(rpm, torque_nm, eff_override)
  local eff = math.min(M.GENERATOR_MAX_EFFICIENCY, math.max(0, eff_override or M.GENERATOR_EFFICIENCY))
  return M.mech_watts(rpm, torque_nm) * eff
end

function M.motor_electric_to_torque_nm(electric_w, ref_rpm, eff_override)
  if (electric_w or 0) <= 0 or (ref_rpm or 0) <= 0 then return 0 end
  local eff = math.min(0.95, math.max(0, eff_override or M.MOTOR_EFFICIENCY))
  return (electric_w * eff) / (M.KAPPA_WATTS_PER_RPM_NM * ref_rpm)
end

-- Bridge RPM <-> Power (Watts)
function M.rpm_to_watts(rpm)
  return math.max(0, rpm) * M.WATTS_PER_RPM
end

function M.watts_to_rpm(watts)
  return math.max(0, watts) / M.WATTS_PER_RPM
end

function M.gen_rpm_to_electric_w(rpm)
  return M.rpm_to_watts(rpm) * M.GENERATOR_EFFICIENCY
end

function M.gen_electric_w_to_rpm(electric_w)
  if electric_w <= 0 then return 0 end
  return electric_w / (M.WATTS_PER_RPM * M.GENERATOR_EFFICIENCY)
end

function M.motor_electric_w_to_rpm(electric_w)
  if electric_w <= 0 then return 0 end
  return (electric_w * M.MOTOR_EFFICIENCY) / M.WATTS_PER_RPM
end

function M.motor_rpm_to_electric_w(rpm)
  if rpm <= 0 then return 0 end
  return (rpm * M.WATTS_PER_RPM) / M.MOTOR_EFFICIENCY
end

function M.heat_pump_balance(electric_w, cop)
  local w = math.max(0, electric_w)
  local c = math.max(0.1, cop or M.HEAT_PUMP_DEFAULT_COP)
  local q_cold = w * c
  local q_hot = q_cold + w
  return q_cold, q_hot
end

function M.format_watts(w)
  local a = math.abs(w or 0)
  if a >= 1e9 then
    return string.format("%.2f GW", w / 1e9)
  elseif a >= 1e6 then
    return string.format("%.2f MW", w / 1e6)
  elseif a >= 1e3 then
    return string.format("%.1f kW", w / 1e3)
  end
  return string.format("%.0f W", w or 0)
end

function M.format_rpm(rpm)
  return string.format("%.1f RPM", rpm or 0)
end

function M.format_torque(nm)
  return string.format("%.1f N·m", nm or 0)
end

function M.format_temp(c)
  return string.format("%.1f °C", c or M.AMBIENT_TEMP_C)
end

return M
