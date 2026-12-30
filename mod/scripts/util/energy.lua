-- Engineering Revolution: Unified Energy Accounting & Conservation Constants
-- Every cross-domain conversion is strictly dissipative or energy-conserving (no free-energy loops).

local M = {}

-- Mechanical Sharing & Rigid-Shaft Torque Reference (#20)
M.BASE_RPM = 60.0                      -- 60 RPM = 1.0x crafting / mining speed
M.KAPPA_WATTS_PER_RPM_NM = 100.0       -- P_mech [W] = 100 * RPM * Torque [N*m] (60 RPM * 1 N*m = 6 kW)
M.WATTS_PER_RPM = 5000.0               -- Legacy bridge unit for power.lua (1 eq RPM = 5 kW mechanical)
M.MIN_SPEED_BONUS = -0.9999            -- Factorio 2.1 speed_limits.low floor (never applied to idle UI!)
M.MAX_SPEED_BONUS = 1000.0             -- Factorio 2.1 speed_limits.high ceiling

-- Mechanical Transmission Losses & Efficiencies (strictly < 1.0 on every closed round-trip!)
M.SHAFT_DRAG_NM                = 0.08  -- Surface shaft bearing drag torque per tile (N*m)
M.UG_SHAFT_DRAG_NM             = 0.35  -- Underground shaft drop-gear drag per paired span (N*m)
M.GEARBOX_EFFICIENCY           = 0.96  -- Per-gearbox mesh efficiency (< 1.0)
M.FLYWHEEL_EFFICIENCY          = 0.95  -- Charge & discharge efficiency each way (round-trip 0.9025 < 1.0)
M.COMBUSTION_ENGINE_EFFICIENCY = 0.80  -- Chemical fuel -> Mechanical shaft work
M.STEAM_ENGINE_EFFICIENCY      = 0.85  -- 165C+ Steam thermal -> Mechanical shaft work
M.HP_TURBINE_EFFICIENCY        = 0.88  -- 350C+ High-pressure steam -> Mechanical shaft work
M.GENERATOR_EFFICIENCY         = 0.85  -- Mechanical W -> Electric W
M.MOTOR_EFFICIENCY             = 0.85  -- Electric W -> Mechanical W (round-trip = 0.7225 < 1.0)
M.ELECTRIC_HEATER_EFFICIENCY  = 0.95 -- Electric W -> Thermal W
M.WASTE_HEAT_RECOVERY_CAP     = 0.35 -- Max fraction of consumed thermal power recoverable
M.HEAT_PUMP_DEFAULT_COP       = 2.50 -- Q_cold = COP * W_elec; Q_hot = Q_cold + W_elec (strictly conserved)
M.LASER_EFFICIENCY            = 0.70 -- Electric W -> Optical beam W
M.OPTICAL_PV_EFFICIENCY       = 0.65 -- Optical beam W -> Electric W (round-trip = 0.455 < 1.0)
M.OPTICAL_ABSORBER_EFFICIENCY = 0.90 -- Optical beam W -> Thermal W

-- Mechanical <-> Speed Bonus (for LuaEntity.local_effect.speed)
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

-- Mechanical <-> Power (Watts)
function M.rpm_to_watts(rpm)
  return math.max(0, rpm) * M.WATTS_PER_RPM
end

function M.watts_to_rpm(watts)
  return math.max(0, watts) / M.WATTS_PER_RPM
end

-- Generator: mechanical RPM -> electric Watts (and inverse demand)
function M.gen_rpm_to_electric_w(rpm)
  return M.rpm_to_watts(rpm) * M.GENERATOR_EFFICIENCY
end

function M.gen_electric_w_to_rpm(electric_w)
  if electric_w <= 0 then return 0 end
  return electric_w / (M.WATTS_PER_RPM * M.GENERATOR_EFFICIENCY)
end

-- Electric Motor: electric Watts -> mechanical RPM (and inverse demand)
function M.motor_electric_w_to_rpm(electric_w)
  if electric_w <= 0 then return 0 end
  return (electric_w * M.MOTOR_EFFICIENCY) / M.WATTS_PER_RPM
end

function M.motor_rpm_to_electric_w(rpm)
  if rpm <= 0 then return 0 end
  return (rpm * M.WATTS_PER_RPM) / M.MOTOR_EFFICIENCY
end

-- Heat Pump Thermodynamic Conservation: Q_hot == Q_cold + W_elec
function M.heat_pump_balance(electric_w, cop)
  local w = math.max(0, electric_w)
  local c = math.max(0.1, cop or M.HEAT_PUMP_DEFAULT_COP)
  local q_cold = w * c
  local q_hot = q_cold + w
  return q_cold, q_hot
end

-- Formatting helpers for inspector GUIs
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

function M.mech_watts(rpm, torque_nm)
  return math.max(0, rpm or 0) * math.max(0, torque_nm or 0) * M.KAPPA_WATTS_PER_RPM_NM
end

function M.format_temp(c)
  return string.format("%.1f °C", c or 15)
end

return M
