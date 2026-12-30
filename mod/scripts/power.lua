-- Engineering Revolution: Electrical Power Conversion Simulation
-- Entities:
--   1. er-generator (demand-driven: 0 RPM when idle electric grid, up to 600 RPM -> 2.55 MW at 85% eff)
--   2. er-electric-motor (strictly metered electric buffer draw -> up to 360 RPM at 85% eff; round-trip = 0.7225 < 1.0)
--   3. er-electric-heater (native electric reactor -> heat buffer)

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")

local M = {}

local bus = nil

local GEN_MAX_RPM = 600.0
local GEN_MAX_ELEC_W = energy.gen_rpm_to_electric_w(GEN_MAX_RPM)     -- 2.55 MW

local MOTOR_MAX_RPM = 360.0
local MOTOR_MAX_ELEC_W = energy.motor_rpm_to_electric_w(MOTOR_MAX_RPM) -- ~2.1176 MW

-- ============================================================================
-- Helpers
-- ============================================================================

local function get_power()
  return bus.storage.get().power
end

-- ============================================================================
-- Pre-Mechanical Update (runs right BEFORE mechanical.update)
--   1. Computes er-generator RPM demand from electric buffer deficit (0 when idle!)
--   2. Meters er-electric-motor actual electrical energy drawn -> pushes RPM into mechanical
-- ============================================================================

function M.update_pre_mechanical(tick, dt_ticks)
  local pwr = get_power()
  local mechanical = bus.modules.mechanical
  local elapsed_ticks
  if pwr.last_pre_tick ~= nil then
    elapsed_ticks = math.max(0, tick - pwr.last_pre_tick)
  else
    elapsed_ticks = math.max(0, dt_ticks or 15)
  end
  if elapsed_ticks <= 0 then
    -- Same-tick force_sync: do not double-drain motor energy buffer or divide by zero
    return
  end
  pwr.last_pre_tick = tick
  local dt_sec = math.min(2.0, elapsed_ticks / 60.0)

  -- 1. Generators: measure electric grid demand via target headroom buffer
  for unit, rec in pairs(pwr.generators) do
    local ent = rec.entity
    if ent and ent.valid then
      local cap = ent.electric_buffer_size or 5e6
      -- Target headroom holds >= 1.1 intervals of max output (snappy 0-RPM settle when idle!)
      local target_e = math.min(cap, math.max(700000.0, GEN_MAX_ELEC_W * dt_sec * 1.1))
      local cur_e = ent.energy or 0
      local deficit_j = math.max(0, target_e - cur_e)
      local demand_w = math.min(GEN_MAX_ELEC_W, deficit_j / dt_sec)
      if demand_w < 10.0 then
        demand_w = 0
      end

      local rpm_needed = math.min(GEN_MAX_RPM, energy.gen_electric_w_to_rpm(demand_w))
      rec.last_demand_w = demand_w
      rec.last_rpm_needed = rpm_needed

      if mechanical and mechanical.set_generator_rpm_demand then
        mechanical.set_generator_rpm_demand(unit, rpm_needed)
      end
    else
      pwr.generators[unit] = nil
    end
  end

  -- 2. Electric Motors: strictly deduct actual Joules from electric buffer -> mechanical RPM
  for unit, rec in pairs(pwr.motors) do
    local ent = rec.entity
    if ent and ent.valid then
      -- Always keep native power_usage = 0 so we meter exact electric energy directly from buffer!
      ent.power_usage = 0

      local wants_run = false
      if not ent.disabled_by_control_behavior and mechanical and mechanical.get_network_info then
        local net = mechanical.get_network_info(unit)
        if net then
          -- Draw electricity ONLY when connected shaft network has ready consumers,
          -- active generator demand, uncharged flywheels, or active downstream splitter demand
          wants_run = (net.ready_count > 0)
            or (net.total_gen_demand > 0)
            or net.flywheel_needs_charge
            or (net.has_downstream_demand == true)
        end
      end

      local actual_w = 0
      local rpm_out = 0
      if wants_run then
        local want_j = MOTOR_MAX_ELEC_W * dt_sec
        local avail_j = ent.energy or 0
        local used_j = math.min(avail_j, want_j)
        if used_j > 0 then
          ent.energy = math.max(0, avail_j - used_j)
          actual_w = used_j / dt_sec
          rpm_out = math.min(MOTOR_MAX_RPM, energy.motor_electric_w_to_rpm(actual_w))
        end
      end

      rec.last_elec_w = actual_w
      rec.last_rpm_out = rpm_out
      rec.last_standby = not wants_run

      if mechanical and mechanical.set_external_rpm_source then
        mechanical.set_external_rpm_source(unit, rpm_out)
      end
    else
      pwr.motors[unit] = nil
    end
  end
end

-- ============================================================================
-- Post-Mechanical Update (runs right AFTER mechanical.update)
--   Applies allocated mechanical RPM -> generator entity.power_production (J/tick)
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
      local prod_w = energy.gen_rpm_to_electric_w(alloc_rpm)
      ent.power_production = prod_w / 60.0 -- Factorio electric-energy-interface uses J/tick!
      rec.last_allocated_rpm = alloc_rpm
      rec.last_prod_w = prod_w

      if milestones and milestones.trigger and prod_w >= 10000 then
        milestones.trigger(ent.force, "first_electrical_generation")
      end
    else
      pwr.generators[unit] = nil
    end
  end

  -- Prune invalid electric heaters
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
-- GUI Inspector & Selection Overlays
-- ============================================================================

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
      hint = T("weak-shaft", "Shaft RPM insufficient for full electric demand.")
    end
    return {
      title = { "entity-name.er-generator" },
      domain = "power",
      status_text = status_text,
      status_level = status_level,
      metrics = {
        { label = T("shaft-network", "Shaft Network"), value = net and ("#" .. tostring(net.id)) or T("disconnected", "Disconnected") },
        { label = T("electric-output", "Electric Output"), value = T("demand", "%s (demand %s)", output, demand) },
        { label = T("used", "RPM Used"), value = string.format("%s / %s", energy.format_rpm(alloc_rpm), energy.format_rpm(req_rpm)) },
        { label = T("efficiency", "Efficiency"), value = T("generator-eff", "85% (4.25 kW / RPM, max 2.55 MW)") }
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
        { label = T("output-rpm", "Output RPM"), value = T("motor-speed", "%s (max 360 RPM)", energy.format_rpm(rpm_out)) },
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
    elseif temp >= 1000 then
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
        { label = T("temperature", "Temperature"), value = energy.format_temp(temp) },
        { label = T("rating", "Rated Output"), value = T("heater-rating", "3.80 MW Heat / 4.00 MW Elec (95% eff)") }
      },
      bottlenecks = hint and { hint } or nil
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  -- Delegate shaft port visualization for generator & electric motor to mechanical.lua
  if entity and entity.valid and (entity.name == "er-generator" or entity.name == "er-electric-motor") then
    local mechanical = bus.modules.mechanical
    if mechanical and mechanical.get_selection_overlay then
      return mechanical.get_selection_overlay(entity)
    end
  end
  return nil
end

return M
