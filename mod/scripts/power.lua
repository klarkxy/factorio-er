-- Engineering Revolution / Factorio: Megastructures — Electrical Power Conversion Simulation
-- Confirmed Design Contract (Issue #22 / master_design_spec.md §1.2F, §5.1, §5.2):
--   1. er-generator: demand-driven mechanical -> electric at eta_gen = 0.85 (0 shaft draw when electric grid idle!)
--   2. er-electric-motor: metered electric -> mechanical at eta_motor = 0.85 (round-trip = 0.7225 < 1.0!)
--   3. er-electric-heater: native electric reactor -> HeatBuffer at eta_heater = 0.92 (3.68 MW heat / 4.00 MW elec, T4 850 °C max)
-- Strictly energy-conserving across BOTH v0.1.0 RPM-share mechanical.lua AND PR-1a rigid-shaft torque mechanical.lua.

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")
local fmods = require("scripts.util.facility_modules")

local M = {}

local bus = nil

local GEN_MAX_EQ_RPM = 720.0
local GEN_LEGACY_MAX_RPM = 600.0
local GEN_LEGACY_MAX_ELEC_W = energy.gen_rpm_to_electric_w(GEN_LEGACY_MAX_RPM)     -- 2.55 MW
local GEN_TORQUE_MAX_ELEC_W = 3.06e6                                               -- 3.06 MW (240 RPM * 150 N·m * 100 * 0.85)

local MOTOR_LEGACY_MAX_RPM = 360.0
local MOTOR_LEGACY_MAX_ELEC_W = energy.motor_rpm_to_electric_w(MOTOR_LEGACY_MAX_RPM) -- ~2.1176 MW

local MOTOR_NOMINAL_RPM = 120.0
local MOTOR_MAX_TORQUE_NM = 85.0
local MOTOR_TORQUE_MAX_ELEC_W = energy.mech_watts(MOTOR_NOMINAL_RPM, MOTOR_MAX_TORQUE_NM) / energy.MOTOR_EFFICIENCY -- 1.20 MW

local HEATER_MAX_TEMP = 850.0

-- ============================================================================
-- Helpers
-- ============================================================================

local function get_power()
  return bus.storage.get().power
end

local function is_torque_mechanical(mechanical)
  return mechanical ~= nil and mechanical.set_external_source ~= nil
end

-- ============================================================================
-- Pre-Mechanical Update (runs right BEFORE mechanical.update)
-- ============================================================================

function M.update_pre_mechanical(tick, dt_ticks)
  local pwr = get_power()
  local mechanical = bus.modules.mechanical
  local torque_mode = is_torque_mechanical(mechanical)

  local elapsed_ticks
  if pwr.last_pre_tick ~= nil then
    elapsed_ticks = math.max(0, tick - pwr.last_pre_tick)
  else
    elapsed_ticks = math.max(0, dt_ticks or 15)
  end
  if elapsed_ticks <= 0 then
    return
  end
  pwr.last_pre_tick = tick
  local dt_sec = math.min(2.0, elapsed_ticks / 60.0)

  -- 1. Generators: measure electric grid demand via target headroom buffer
  --    Public-facility modules scale tau_gen,max (150 N*m * m_cap) and eta_gen <= 0.92 (< 1.0, zero free energy!).
  local base_max_elec_w = torque_mode and GEN_TORQUE_MAX_ELEC_W or GEN_LEGACY_MAX_ELEC_W
  local base_max_rpm = torque_mode and GEN_MAX_EQ_RPM or GEN_LEGACY_MAX_RPM

  for unit, rec in pairs(pwr.generators) do
    local ent = rec.entity
    if ent and ent.valid then
      local fx = fmods.get_effects(ent, unit)
      local m_cap = math.max(0.5, 1.0 + math.max(0, fx.speed or 0))
      local eta_gen = math.min(
        0.92,
        energy.GENERATOR_EFFICIENCY
          + 0.025 * (fx.by_name["er-mod-high-speed-bearing"] or 0)
          + 0.05 * math.max(0, -(fx.consumption or 0))
      )
      rec.eta_gen = eta_gen
      rec.max_tau_nm = 150.0 * m_cap

      local max_gen_elec_w = base_max_elec_w * m_cap * (eta_gen / energy.GENERATOR_EFFICIENCY)
      local max_gen_rpm = base_max_rpm * m_cap

      if mechanical and mechanical.set_generator_max_tau then
        mechanical.set_generator_max_tau(unit, rec.max_tau_nm)
      end

      local cap = ent.electric_buffer_size or 8e6
      local shaft_cap_w = max_gen_elec_w
      if torque_mode and mechanical and mechanical.get_network_info then
        local net = mechanical.get_network_info(unit)
        if net and (net.nom_root_rpm or 0) > 0 and (net.tau_avail or 0) > 0 then
          shaft_cap_w = math.min(max_gen_elec_w, energy.mech_watts(net.nom_root_rpm, net.tau_avail) * eta_gen)
        end
      end
      local target_e = math.min(cap, math.max(150000.0, shaft_cap_w * dt_sec * 1.15))
      local cur_e = ent.energy or 0
      local deficit_j = math.max(0, target_e - cur_e)
      local demand_w = math.min(max_gen_elec_w, deficit_j / dt_sec)
      if demand_w < 10.0 or ent.disabled_by_control_behavior then
        demand_w = 0
      end

      local req_mech_w = (demand_w > 0) and (demand_w / eta_gen) or 0
      local rpm_needed = math.min(max_gen_rpm, req_mech_w / energy.WATTS_PER_RPM)
      rec.last_demand_w = demand_w
      rec.last_rpm_needed = rpm_needed

      -- Both v0.1.0 and PR-1a mechanical.lua translate gen_demand_rpm -> exact absorbed shaft work
      -- (accounting for overload slowdown alpha and setting has_active_work = true!).
      if mechanical and mechanical.set_generator_rpm_demand then
        mechanical.set_generator_rpm_demand(unit, rpm_needed)
      end
    else
      pwr.generators[unit] = nil
    end
  end

  -- 2. Electric Motors: strictly deduct actual Joules from electric buffer -> mechanical shaft drive
  for unit, rec in pairs(pwr.motors) do
    local ent = rec.entity
    if ent and ent.valid then
      ent.power_usage = 0

      local wants_run = false
      local net = (not ent.disabled_by_control_behavior and mechanical and mechanical.get_network_info)
        and mechanical.get_network_info(unit) or nil
      if net then
        wants_run = ((net.ready_count or 0) > 0)
          or ((net.tau_demand or 0) > 0)
          or ((net.total_gen_demand or 0) > 0)
          or (net.flywheel_needs_charge == true)
          or (net.has_downstream_demand == true)
      end

      local actual_w = 0
      local rpm_out = 0
      local tau_out = 0

      if wants_run then
        if torque_mode then
          local want_j = MOTOR_TORQUE_MAX_ELEC_W * dt_sec
          local avail_j = ent.energy or 0
          local used_j = math.min(avail_j, want_j)
          if used_j > 0 then
            ent.energy = math.max(0, avail_j - used_j)
            actual_w = used_j / dt_sec
            tau_out = math.min(MOTOR_MAX_TORQUE_NM, energy.motor_electric_to_torque_nm(actual_w, MOTOR_NOMINAL_RPM))
            rpm_out = MOTOR_NOMINAL_RPM
          end
        else
          local want_j = MOTOR_LEGACY_MAX_ELEC_W * dt_sec
          local avail_j = ent.energy or 0
          local used_j = math.min(avail_j, want_j)
          if used_j > 0 then
            ent.energy = math.max(0, avail_j - used_j)
            actual_w = used_j / dt_sec
            rpm_out = math.min(MOTOR_LEGACY_MAX_RPM, energy.motor_electric_w_to_rpm(actual_w))
          end
        end
      end

      rec.last_elec_w = actual_w
      rec.last_rpm_out = rpm_out
      rec.last_tau_out = tau_out
      rec.last_standby = not wants_run

      if torque_mode then
        mechanical.set_external_source(unit, (tau_out > 0) and MOTOR_NOMINAL_RPM or 0, tau_out)
      elseif mechanical and mechanical.set_external_rpm_source then
        mechanical.set_external_rpm_source(unit, rpm_out)
      end
    else
      pwr.motors[unit] = nil
    end
  end
end

-- ============================================================================
-- Post-Mechanical Update (runs right AFTER mechanical.update)
--   Converts exact absorbed shaft mechanical power -> electric power_production at eta_gen = 0.85
-- ============================================================================

function M.update_post_mechanical(tick, dt_ticks)
  local pwr = get_power()
  local mechanical = bus.modules.mechanical
  local milestones = bus.modules.milestones

  for unit, rec in pairs(pwr.generators) do
    local ent = rec.entity
    if ent and ent.valid then
      local alloc_rpm = (mechanical and mechanical.get_generator_allocated_rpm)
        and mechanical.get_generator_allocated_rpm(unit) or 0
      local eta_gen = math.min(0.92, rec.eta_gen or energy.GENERATOR_EFFICIENCY)
      local prod_w = (alloc_rpm * energy.WATTS_PER_RPM) * eta_gen
      ent.power_production = prod_w / 60.0 -- Factorio electric-energy-interface uses J/tick
      rec.last_allocated_rpm = alloc_rpm
      rec.last_prod_w = prod_w

      if milestones and milestones.trigger and prod_w >= 10000 then
        milestones.trigger(ent.force, "first_electrical_generation")
      end
    else
      pwr.generators[unit] = nil
    end
  end

  for unit, rec in pairs(pwr.heaters) do
    if not (rec.entity and rec.entity.valid) then
      pwr.heaters[unit] = nil
    end
  end
end

-- ============================================================================
-- Lifecycle Hooks
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local pwr = get_power()
  local unit = entity.unit_number
  local name = entity.name

  if name == "er-generator" then
    entity.power_production = 0
    entity.power_usage = 0
    pwr.generators[unit] = {
      entity = entity,
      last_demand_w = 0,
      last_rpm_needed = 0,
      last_allocated_rpm = 0,
      last_prod_w = 0
    }
  elseif name == "er-electric-motor" then
    entity.power_production = 0
    entity.power_usage = 0
    pwr.motors[unit] = {
      entity = entity,
      last_elec_w = 0,
      last_rpm_out = 0,
      last_tau_out = 0,
      last_standby = true
    }
  elseif name == "er-electric-heater" then
    pwr.heaters[unit] = { entity = entity }
  end
end

function M.on_removed(entity, unit_number)
  local pwr = get_power()
  pwr.generators[unit_number] = nil
  pwr.motors[unit_number] = nil
  pwr.heaters[unit_number] = nil
end

-- ============================================================================
-- GUI Inspector, Module Actions & Selection Overlays
-- ============================================================================

function M.on_gui_action(unit_number, action_id, player)
  local pwr = get_power()
  local grec = pwr.generators[unit_number]
  if not (grec and grec.entity and grec.entity.valid) then return false end

  if action_id == "install_facility_mod" then
    return fmods.install_from_player(grec.entity, player) > 0
  elseif action_id == "eject_facility_mods" then
    return fmods.eject_modules(grec.entity, unit_number, player) > 0
  end
  return false
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-drive")
  local pwr = get_power()
  local mechanical = bus.modules.mechanical
  local S = defines.entity_status

  local grec = pwr.generators[unit_number]
  if grec and grec.entity and grec.entity.valid then
    local net = mechanical and mechanical.get_network_info(unit_number) or nil
    local demand_w = grec.last_demand_w or 0
    local prod_w = grec.last_prod_w or 0
    local alloc_rpm = grec.last_allocated_rpm or 0
    local req_rpm = grec.last_rpm_needed or 0
    local output, demand = energy.format_watts(prod_w), energy.format_watts(demand_w)
    local status_text, status_level, hint
    if demand_w <= 0 then
      status_text, status_level = T("generator-idle", "Idle (0 RPM drawn from shaft)"), "ok"
    elseif prod_w >= demand_w * 0.9 then
      status_text, status_level = T("generating", "Generating %s", output), "ok"
    elseif alloc_rpm <= 0 then
      status_text = T("generator-stall", "Under-driven (%s / %s)", output, demand)
      status_level = "error"
      hint = T("drive", "No RPM supplied to shaft network. Connect a waterwheel, steam engine, or motor.")
    else
      status_text = T("under-driven", "Under-driven (%s / %s)", output, demand)
      status_level = "warn"
      hint = T("weak-shaft", "Shaft power insufficient for full electric demand.")
    end
    local fx = fmods.get_effects(grec.entity, unit_number)
    local eta_pct = (grec.eta_gen or energy.GENERATOR_EFFICIENCY) * 100.0
    local rt_pct = (grec.eta_gen or energy.GENERATOR_EFFICIENCY) * energy.MOTOR_EFFICIENCY * 100.0
    local actions = {}
    if fx.count < fx.max_slots then
      actions[#actions + 1] = { id = "install_facility_mod", caption = T("install-mod", "Install Engineering Module (%s/%s)", tostring(fx.count), tostring(fx.max_slots)) }
    end
    if fx.count > 0 then
      actions[#actions + 1] = { id = "eject_facility_mods", caption = T("eject-mods", "Remove Installed Modules (%s)", tostring(fx.count)) }
    end
    return {
      title = { "entity-name.er-generator" },
      domain = "power",
      status_text = status_text,
      status_level = status_level,
      actions = (#actions > 0) and actions or nil,
      metrics = {
        { label = T("shaft-network", "Shaft Network"), value = net and ("#" .. tostring(net.id)) or T("disconnected", "Disconnected") },
        { label = T("electric-output", "Electric Output"), value = T("demand", "%s (demand %s)", output, demand) },
        { label = T("used", "RPM Used"), value = string.format("%s / %s", energy.format_rpm(alloc_rpm), energy.format_rpm(req_rpm)) },
        { label = T("efficiency", "Efficiency"), value = (fx.count > 0)
          and string.format("%.1f%% (max %.0f N·m, round-trip %.2f%%)", eta_pct, grec.max_tau_nm or 150.0, rt_pct)
          or T("generator-eff", "85% (round-trip 72.25%)") },
        { label = T("facility-modules", "Installed Modules"), value = fmods.format_summary(fx) }
      },
      bottlenecks = hint and { hint } or nil
    }
  end

  local mrec = pwr.motors[unit_number]
  if mrec and mrec.entity and mrec.entity.valid then
    local net = mechanical and mechanical.get_network_info(unit_number) or nil
    local elec_w = mrec.last_elec_w or 0
    local rpm_out = mrec.last_rpm_out or 0
    local status_text, status_level, hint
    if mrec.entity.disabled_by_control_behavior then
      status_text, status_level = T("circuit", "Disabled by circuit network"), "warn"
      hint = T("check-circuit", "Check the enable condition and signal.")
    elseif mrec.last_standby then
      status_text, status_level = T("motor-idle", "Standby (0 shaft demand)"), "ok"
    elseif rpm_out > 0 then
      status_text, status_level = T("driving", "Driving %s", energy.format_rpm(rpm_out)), "ok"
    else
      status_text, status_level = T("no-power", "No Electric Power"), "error"
      hint = T("motor-power", "No electric power supplied to motor.")
    end
    return {
      title = { "entity-name.er-electric-motor" },
      domain = "power",
      status_text = status_text,
      status_level = status_level,
      metrics = {
        { label = T("shaft-network", "Shaft Network"), value = net and ("#" .. tostring(net.id)) or T("disconnected", "Disconnected") },
        { label = T("output-rpm", "Output RPM"), value = energy.format_rpm(rpm_out) },
        { label = T("electric-draw", "Electric Draw"), value = energy.format_watts(elec_w) },
        { label = T("efficiency", "Efficiency"), value = T("motor-eff", "85% (round-trip 72.25%)") }
      },
      bottlenecks = hint and { hint } or nil
    }
  end

  local hrec = pwr.heaters[unit_number]
  if hrec and hrec.entity and hrec.entity.valid then
    local ent = hrec.entity
    local temp = ent.temperature or 15
    local st = ent.status
    local label, level, hint
    if st == S.disabled_by_control_behavior then
      label, level = T("circuit", "Disabled by circuit network"), "warn"
      hint = T("check-circuit", "Check the enable condition and signal.")
    elseif st == S.no_power or st == S.low_power then
      label = st == S.no_power and T("no-power", "No Power") or T("low-power", "Low Power")
      level = st == S.no_power and "error" or "warn"
      hint = T("heater-power", "Connect a pole and allow 4 MW for the heater.")
    elseif temp >= HEATER_MAX_TEMP then
      label, level = T("heater-full", "At the temperature limit"), "ok"
      hint = T("heater-drain", "Connect heat pipes to a boiler or smelter.")
    elseif st == S.working then
      label, level = T("heating", "Heating (%s)", energy.format_temp(temp)), "ok"
    else
      label, level = T("idle", "Idle"), "warn"
    end
    return {
      title = { "entity-name.er-electric-heater" },
      domain = "power",
      status_text = label,
      status_level = level,
      metrics = {
        { label = T("temperature", "Temperature"), value = string.format("%s / 850 °C", energy.format_temp(temp)) },
        { label = T("rating", "Rated Output"), value = T("heater-rating", "3.68 MW Heat / 4.00 MW Elec (92% eff)") }
      },
      bottlenecks = hint and { hint } or nil
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if entity and entity.valid and (entity.name == "er-generator" or entity.name == "er-electric-motor") then
    local mechanical = bus.modules.mechanical
    if mechanical and mechanical.get_selection_overlay then
      return mechanical.get_selection_overlay(entity)
    end
  end
  return nil
end

return M
