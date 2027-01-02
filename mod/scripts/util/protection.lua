-- Factorio: Megastructures — Shared 6-State Deterministic Protection & Auto-Recovery Engine
-- Confirmed Design Contract (Issue #35 / master_design_spec.md §5.8 & §6.3):
--   - Strictly separates external intentional physical hazards (e.g. #28 optical beam damage)
--     from internal complex-industry operating envelope breaches.
--   - ZERO randomness, ZERO wear/maintenance, ZERO entity HP loss or factory explosions!
--   - Normalized scalar stress accumulator u in [0.0, 1.0] updated every 30 ticks (0.5 s):
--       1. NOMINAL     (u < 0.50, not tripped): 100% rate
--       2. WARNING     (0.50 <= u < 0.80, not tripped): 100% rate + amber warning + signal-S 50..79
--       3. DERATED     (0.80 <= u < 1.00, not tripped): rate throttled to 1.0 - 2.5*(u - 0.80) in [0.50, 1.00]
--       4. TRIPPED     (latched at u >= 1.00): disabled_by_script = true, exact cause & recovery condition
--       5. RECOVERING  (tripped == true, cause resolved so deficit < 0): u decays toward 0.25 with % & ETA
--       6. AUTO-RESUME (tripped == true and u <= 0.25 with deficit < 0): clears latch -> NOMINAL (100% rate)
--   - Anti-Self-Lockout Invariant: only pauses the tripped core; auxiliary cooling towers, heat pipes,
--     fins, blowers, condensers, and power grids stay 100% active so recovery paths are never severed.

local er_storage = require("__engineering-revolution__.scripts.util.storage")
local inspect = require("__engineering-revolution__.scripts.util.inspector")

local M = {}

M.WARN_THRESHOLD   = 0.50
M.DERATE_THRESHOLD = 0.80
M.TRIP_THRESHOLD   = 1.00
M.RESUME_THRESHOLD = 0.25

local ENGLISH_REASONS = {
  ["chamber-overtemp"]           = "Combustion Core Over-Temperature (> 835 °C Dead-Headed)",
  ["heat-pump-saturated"]        = "Hot-Side Rejection Outlet Saturated (> 90% Full)",
  ["distill-overdrive"]          = "Column Thermal Cracking / Reflux Starvation",
  ["induction-overload"]         = "Vacuum Induction Cooling / Power Envelope Breach",
  ["hep-target-overload"]        = "High-Current 500 MeV Beam-Dump Thermal Overload",
  ["hep-cavity-brownout"]        = "RF Cavity Power Phase-Lock Brownout (< 85%)",
  ["fusion-quench"]              = "Cryogenic Magnetic Confinement Quench",
  ["excavator-dust-clog"]        = "Bucket-Wheel Dust Curtain Failure / Drive Clogging",
  ["borehole-blowout-preventer"] = "Deep Borehole Blowout Preventer Triggered (Backpressure / Wellhead Overheat)",
  ["forging-die-overheat"]       = "Isothermal Forging Die Thermal Fatigue (Insufficient Cooling Draft)",
  ["mass-driver-rail-overheat"]  = "Electromagnetic Accelerator Rail Joule Overheat"
}

local ENGLISH_RECOVERIES = {
  ["chamber-export-heat"]        = "Connect heat pipes, boilers, smelters, or cooling fins to draw core <= 810 °C (or reduce forced draft).",
  ["heat-pump-drain-hot"]        = "Route the hot rejection outlet to an active Cooling Tower or industrial heat consumer (< 75% fill).",
  ["distill-restore-reflux"]     = "Connect overhead Reflux Vapor from a running Reflux Condenser or lower heat supply <= 450 °C.",
  ["induction-cool-power"]       = "Restore >= 95% electric power and place a Cooling Fin, Blower airflow (A >= 0.25), or cryo cooling.",
  ["hep-target-cool-power"]      = "Cool high-current 500 MeV targets with Blower airflow (A >= 0.25), Cooling Fins, or cryogenic cooling.",
  ["hep-cavity-restore-mw"]      = "Restore full 3.0 MW electric grid satisfaction (>= 95% buffer) to re-lock RF cavity phase.",
  ["fusion-restore-cryo"]        = "Restore <= -20 °C chilled coolant, drain 320 °C return coolant, and maintain >= 95% electric confinement power.",
  ["excavator-restore-air-lube"] = "Restore dust-suppression airflow (A >= 0.50) across the excavator hub or step down load.",
  ["borehole-clear-return-cool"] = "Drain acidic drilling slurry / hot return coolant (< 70%) and restore <= 5 °C cryogenic wellhead coolant.",
  ["forging-restore-airflow"]    = "Supply open airflow (A >= 0.40) across the forging press frame to anneal and cool the die.",
  ["mass-driver-cool-rails"]     = "Supply open airflow (A >= 0.45) along the accelerator rails or pause rapid volley firing."
}

function M.register_messages(reasons, recoveries)
  if type(reasons) == "table" then
    for k, v in pairs(reasons) do
      ENGLISH_REASONS[k] = v
    end
  end
  if type(recoveries) == "table" then
    for k, v in pairs(recoveries) do
      ENGLISH_RECOVERIES[k] = v
    end
  end
end

local function states_table()
  local er = er_storage.ensure()
  local prot = er.protection
  if type(prot) ~= "table" then
    prot = { states = {} }
    er.protection = prot
  end
  if type(prot.states) ~= "table" then
    prot.states = {}
  end
  return prot.states
end

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

function M.compute_derate_mult(u, tripped)
  if tripped then return 0.0 end
  if u >= M.DERATE_THRESHOLD then
    return clamp(1.0 - 2.5 * (u - M.DERATE_THRESHOLD), 0.50, 1.00)
  end
  return 1.0
end

function M.get_recovery_progress(rec)
  if not rec then return 0.0, 0.0 end
  local span = M.TRIP_THRESHOLD - M.RESUME_THRESHOLD -- 0.75
  local pct = clamp(((M.TRIP_THRESHOLD - (rec.u or 1.0)) / span) * 100.0, 0.0, 100.0)
  return pct, math.max(0.0, rec.eta_sec or 0.0)
end

function M.reason_text(reason_key, reason_arg, localised)
  local k = reason_key or "chamber-overtemp"
  if localised then
    if reason_arg and reason_arg ~= "" then
      return { "er-protection.reason-with-arg", { "er-protection.reason-" .. k }, tostring(reason_arg) }
    end
    return { "er-protection.reason-" .. k }
  end
  local base = ENGLISH_REASONS[k] or k
  if reason_arg and reason_arg ~= "" then
    return base .. " (" .. tostring(reason_arg) .. ")"
  end
  return base
end

function M.recovery_text(recovery_key, localised)
  local k = recovery_key or "chamber-export-heat"
  if localised then
    return { "er-protection.rec-" .. k }
  end
  return ENGLISH_RECOVERIES[k] or k
end

-- Low-level scalar step matching master_design_spec.md §6.3:
--   protection.step(unit, deficit, k_up, k_down, reason_key, recovery_key[, dt_sec, entity_name, reason_arg])
function M.step(unit, deficit, k_up, k_down, reason_key, recovery_key, dt_sec, entity_name, reason_arg)
  if not unit then return "nominal", 1.0, nil end
  local tbl = states_table()
  local tick = (game and game.tick) or 0
  local rec = tbl[unit]
  if not rec then
    rec = {
      unit_number = unit,
      entity_name = entity_name,
      u = 0.0,
      state = "nominal",
      tripped = false,
      derate_mult = 1.0,
      last_deficit = -1.0,
      last_tick = tick,
      trip_count = 0,
      last_trip_tick = nil,
      last_resume_tick = nil,
      just_tripped = false,
      just_resumed = false,
      owns_disable = false,
      owns_status = false,
      reason_key = nil,
      recovery_key = nil,
      reason_arg = nil,
      recovery_pct = 0.0,
      eta_sec = 0.0
    }
    tbl[unit] = rec
  end

  if entity_name then rec.entity_name = entity_name end

  local dt
  if dt_sec ~= nil then
    dt = math.max(0.0, math.min(5.0, dt_sec))
    rec.last_tick = tick
  else
    if rec.last_tick ~= nil then
      dt = math.max(0.0, math.min(5.0, (tick - rec.last_tick) / 60.0))
    else
      dt = 0.5
    end
    rec.last_tick = tick
  end

  local d = clamp(deficit or -1.0, -1.0, 1.0)
  local kup = math.max(0.001, k_up or (1.0 / 20.0))
  local kdn = math.max(0.001, k_down or (0.75 / 15.0))
  local rate = (d >= 0.0) and (kup * d) or (kdn * d)

  local u_prev = rec.u or 0.0
  local u_next = clamp(u_prev + rate * dt, 0.0, 1.0)

  rec.u = u_next
  rec.last_deficit = d
  rec.just_tripped = false
  rec.just_resumed = false

  if d > 0.0 or rec.tripped or u_next > 0.001 then
    if reason_key then rec.reason_key = reason_key end
    if recovery_key then rec.recovery_key = recovery_key end
    if reason_arg ~= nil then rec.reason_arg = reason_arg end
  end

  if (not rec.tripped) and u_next >= M.TRIP_THRESHOLD - 1e-9 then
    rec.u = 1.0
    rec.tripped = true
    rec.just_tripped = true
    rec.trip_count = (rec.trip_count or 0) + 1
    rec.last_trip_tick = tick
    rec.state = "tripped"
    rec.derate_mult = 0.0
    rec.recovery_pct = 0.0
    rec.eta_sec = 0.0
  elseif rec.tripped then
    if u_next <= M.RESUME_THRESHOLD + 1e-9 and d < 0.0 then
      rec.tripped = false
      rec.just_resumed = true
      rec.last_resume_tick = tick
      rec.state = "nominal"
      rec.derate_mult = 1.0
      rec.recovery_pct = 100.0
      rec.eta_sec = 0.0
    elseif d < 0.0 then
      rec.state = "recovering"
      rec.derate_mult = 0.0
      rec.recovery_pct = clamp(((M.TRIP_THRESHOLD - u_next) / (M.TRIP_THRESHOLD - M.RESUME_THRESHOLD)) * 100.0, 0.0, 100.0)
      rec.eta_sec = math.max(0.0, (u_next - M.RESUME_THRESHOLD) / math.max(1e-6, -rate))
    else
      rec.state = "tripped"
      rec.derate_mult = 0.0
      rec.recovery_pct = clamp(((M.TRIP_THRESHOLD - u_next) / (M.TRIP_THRESHOLD - M.RESUME_THRESHOLD)) * 100.0, 0.0, 100.0)
      rec.eta_sec = 0.0
    end
  else
    rec.recovery_pct = 100.0
    if u_next >= M.DERATE_THRESHOLD then
      rec.state = "derated"
      rec.derate_mult = M.compute_derate_mult(u_next, false)
      rec.eta_sec = (d > 0.0) and math.max(0.0, (M.TRIP_THRESHOLD - u_next) / math.max(1e-6, rate)) or 0.0
    elseif u_next >= M.WARN_THRESHOLD then
      rec.state = "warning"
      rec.derate_mult = 1.0
      rec.eta_sec = (d > 0.0) and math.max(0.0, (M.TRIP_THRESHOLD - u_next) / math.max(1e-6, rate)) or 0.0
    else
      rec.state = "nominal"
      rec.derate_mult = 1.0
      rec.eta_sec = 0.0
      if u_next <= 1e-6 and d <= 0.0 then
        rec.reason_key = nil
        rec.recovery_key = nil
        rec.reason_arg = nil
      end
    end
  end

  return rec.state, rec.derate_mult, rec
end

-- High-level entity wrapper that also manages non-destructive script pause & custom_status cleanly:
--   opts = { deficit, k_up, k_down, reason_key, recovery_key, reason_arg, dt_sec, manage_disable = true }
function M.step_unit(entity, opts)
  if not (entity and entity.valid and entity.unit_number and type(opts) == "table") then
    return "nominal", 1.0, nil
  end
  local state, mult, rec = M.step(
    entity.unit_number,
    opts.deficit,
    opts.k_up,
    opts.k_down,
    opts.reason_key,
    opts.recovery_key,
    opts.dt_sec,
    entity.name,
    opts.reason_arg
  )
  if not rec then return state, mult, nil end

  if opts.manage_disable ~= false then
    if rec.tripped then
      entity.disabled_by_script = true
      rec.owns_disable = true
      local pct = string.format("%.0f%%", rec.recovery_pct or 0)
      entity.custom_status = {
        diode = (rec.state == "recovering") and defines.entity_status_diode.yellow or defines.entity_status_diode.red,
        label = (rec.state == "recovering")
          and { "er-protection.custom-recovering", pct }
          or { "er-protection.custom-tripped" }
      }
      rec.owns_status = true
    else
      if rec.owns_disable then
        entity.disabled_by_script = false
        rec.owns_disable = false
      end
      if rec.state == "derated" then
        entity.custom_status = {
          diode = defines.entity_status_diode.yellow,
          label = { "er-protection.custom-derated", string.format("%.0f%%", (rec.derate_mult or 1.0) * 100.0) }
        }
        rec.owns_status = true
      elseif rec.state == "warning" then
        entity.custom_status = {
          diode = defines.entity_status_diode.yellow,
          label = { "er-protection.custom-warning", string.format("%.0f%%", (rec.u or 0.0) * 100.0) }
        }
        rec.owns_status = true
      elseif rec.owns_status then
        entity.custom_status = nil
        rec.owns_status = false
      end
    end
  end

  return state, mult, rec
end

function M.get_state(unit)
  if not unit then return nil end
  local er = storage and storage.er
  local states = er and er.protection and er.protection.states
  return states and states[unit] or nil
end

M.get_status = M.get_state

function M.get_snapshot(unit)
  local rec = M.get_state(unit)
  if not rec then return nil end
  local pct, eta = M.get_recovery_progress(rec)
  return {
    unit_number = rec.unit_number,
    entity_name = rec.entity_name,
    u = rec.u,
    stability_pct = math.max(0.0, (1.0 - (rec.u or 0.0)) * 100.0),
    stress_pct = math.min(100.0, (rec.u or 0.0) * 100.0),
    state = rec.state,
    tripped = rec.tripped == true,
    derate_mult = rec.derate_mult,
    last_deficit = rec.last_deficit,
    trip_count = rec.trip_count or 0,
    last_trip_tick = rec.last_trip_tick,
    last_resume_tick = rec.last_resume_tick,
    recovery_pct = pct,
    eta_sec = eta,
    reason_key = rec.reason_key,
    recovery_key = rec.recovery_key,
    reason_arg = rec.reason_arg
  }
end

function M.remove_unit(unit)
  if not unit then return end
  local er = storage and storage.er
  if er and er.protection and er.protection.states then
    er.protection.states[unit] = nil
  end
end

-- Reusable formatted inspector block for #35 / #36 / #37 / #38 domain inspectors & Left Panel
function M.format_inspector_block(unit, localised)
  local rec = M.get_state(unit)
  if not rec then return nil end
  local T = inspect.translator(localised, "er-protection")
  local u = rec.u or 0.0
  local st = rec.state or "nominal"
  local cause = M.reason_text(rec.reason_key, rec.reason_arg, localised)
  local remedy = M.recovery_text(rec.recovery_key, localised)
  local pct, eta = M.get_recovery_progress(rec)

  local status_level = "ok"
  local status_text = nil
  local state_value = T("state-nominal", "Nominal (100% rate)")

  if rec.tripped then
    status_level = "error"
    if st == "recovering" then
      status_text = T("badge-recovering", "Recovering (%s · ~%ss): %s",
        string.format("%.0f%%", pct), string.format("%.0f", math.ceil(eta)), cause)
      state_value = T("state-recovering", "Recovering (%s · ~%ss)",
        string.format("%.0f%%", pct), string.format("%.0f", math.ceil(eta)))
    else
      status_text = T("badge-tripped", "Protected Trip: %s", cause)
      state_value = T("state-tripped", "Tripped (0% rate — Safe Pause)")
    end
  elseif st == "derated" then
    status_level = "warn"
    local rate_s = string.format("%.0f%%", (rec.derate_mult or 1.0) * 100.0)
    local stress_s = string.format("%.0f%%", u * 100.0)
    status_text = T("badge-derated", "Derated (%s rate · %s stress): %s", rate_s, stress_s, cause)
    state_value = T("state-derated", "Derated (%s rate)", rate_s)
  elseif st == "warning" then
    status_level = "warn"
    local stress_s = string.format("%.0f%%", u * 100.0)
    status_text = T("badge-warning", "Envelope Warning (%s stress): %s", stress_s, cause)
    state_value = T("state-warning", "Warning (%s stress)", stress_s)
  end

  return {
    state = st,
    tripped = rec.tripped == true,
    u = u,
    stability_str = string.format("%.0f%%", math.max(0.0, (1.0 - u) * 100.0)),
    state_label = T("metric-protection", "Protection State"),
    state_value = state_value,
    status_level = status_level,
    status_text = status_text,
    cause = cause,
    remedy = (rec.tripped or u >= M.WARN_THRESHOLD) and remedy or nil,
    recovery_pct = pct,
    eta_sec = eta
  }
end

-- Enrich a domain `get_inspector_data` table in-place when unit is in WARNING / DERATED / TRIPPED / RECOVERING
function M.augment_inspector_data(unit, info, localised)
  if not (unit and type(info) == "table") then return info end
  local blk = M.format_inspector_block(unit, localised)
  if not blk then return info end

  if blk.status_text then
    info.status_level = blk.status_level
    info.status_text = blk.status_text
  end
  if blk.remedy then
    local tips = info.bottlenecks or {}
    local merged = { blk.remedy }
    for i = 1, #tips do
      merged[#merged + 1] = tips[i]
    end
    info.bottlenecks = merged
  end
  return info
end

return M
