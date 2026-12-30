-- Engineering Revolution: Thermal Network Simulation
-- Handles:
--   1. stone-furnace / steel-furnace airflow boost (speed & fuel consumption proportional)
--   2. er-combustion-chamber strictly energy-conserving airflow boost (deducts exact fuel J -> heat J)
--   3. er-cooling-fin passive & airflow-boosted heat dissipation (> 60C)
--   4. er-waste-heat-recoverer recovery (<= 35% of adjacent working furnace power, capped at 450C)
--   5. Peer API thermal.add_heat_joules(entity, joules) for optics & internal use

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")

local M = {}

local bus = nil

local CHAMBER_BASE_W = 4e6               -- 4 MW base thermal output
local CHAMBER_SPECIFIC_HEAT = 250000.0   -- 250 kJ / C
local CHAMBER_MAX_TEMP = 1000.0
local CHAMBER_BOOST_CEIL = 995.0

local FIN_SPECIFIC_HEAT = 50000.0        -- 50 kJ / C
local FIN_BASE_DISSIPATION_W = 400000.0  -- 0.4 MW passive rejection
local FIN_MIN_TEMP = 60.0

local RECOVERER_SPECIFIC_HEAT = 100000.0 -- 100 kJ / C
local RECOVERER_MAX_TEMP = 450.0         -- Strict thermodynamic grade cap (< 100% loop)
local RECOVERER_SCAN_RADIUS = 2

local RECOVERABLE_FURNACE_BASE_W = {
  ["er-central-smelter"]  = 180000.0,
  ["stone-furnace"]       =  90000.0,
  ["steel-furnace"]       =  90000.0,
  ["er-blast-furnace"]    = 1200000.0,
  ["er-induction-heater"] = 400000.0
}

-- ============================================================================
-- Helpers
-- ============================================================================

local function get_thermal()
  return bus.storage.get().thermal
end

local function get_entity_airflow(entity)
  local pneu = bus.modules.pneumatic
  if pneu and pneu.get_entity_airflow then
    return pneu.get_entity_airflow(entity)
  end
  return 0
end

-- Strictly energy-conserving fuel deduction from a burner entity (returns actual Joules burned)
local function burn_extra_fuel_joules(entity, target_j)
  if target_j <= 0 then return 0 end
  local burner = entity.burner
  if not burner then return 0 end

  local burned_j = 0

  -- 1. First consume from currently burning fuel progress
  if burner.currently_burning ~= nil and (burner.remaining_burning_fuel or 0) > 0 then
    local rem = burner.remaining_burning_fuel
    local take = math.min(target_j - burned_j, rem)
    burner.remaining_burning_fuel = rem - take
    burned_j = burned_j + take
  end

  -- 2. Pull additional fuel items from fuel inventory if still needed
  if burned_j < target_j - 1.0 then
    local fuel_inv = burner.inventory or entity.get_inventory(defines.inventory.fuel)
    if fuel_inv and not fuel_inv.is_empty() then
      local safety = 0
      while burned_j < target_j - 1.0 and safety < 32 do
        safety = safety + 1
        local found_name = nil
        local found_val = 0
        for slot = 1, #fuel_inv do
          local stack = fuel_inv[slot]
          if stack and stack.valid_for_read then
            local fv = stack.prototype and stack.prototype.fuel_value or 0
            if fv > 0 then
              found_name = stack.name
              found_val = fv
              break
            end
          end
        end

        if not found_name then
          break
        end

        local removed = fuel_inv.remove({ name = found_name, count = 1 })
        if removed <= 0 then
          break
        end

        local need = target_j - burned_j
        if found_val <= need then
          burned_j = burned_j + found_val
        else
          burned_j = burned_j + need
          local leftover = found_val - need
          if burner.currently_burning == nil then
            burner.currently_burning = found_name
          end
          burner.remaining_burning_fuel = (burner.remaining_burning_fuel or 0) + leftover
        end
      end
    end
  end

  return burned_j
end

-- ============================================================================
-- Cross-System Peer API (docs/ARCHITECTURE.md §3.4)
-- ============================================================================

function M.add_heat_joules(entity, joules, max_temp_override)
  if not (entity and entity.valid) or (joules or 0) <= 0 then
    return 0
  end
  local proto = entity.prototype
  local hb = proto and proto.heat_buffer_prototype
  local specific_heat = (hb and hb.specific_heat) or 150000.0
  local max_temp = (hb and hb.max_temperature) or 1000.0
  if max_temp_override and max_temp_override < max_temp then
    max_temp = max_temp_override
  end

  local cur_temp = entity.temperature or 15.0
  if cur_temp >= max_temp then
    return 0
  end

  local headroom_j = (max_temp - cur_temp) * specific_heat
  local actual_j = math.min(joules, headroom_j)
  if actual_j > 0 then
    entity.temperature = cur_temp + (actual_j / specific_heat)
  end
  return actual_j
end

-- ============================================================================
-- Simulation Step (runs every 30 ticks = 0.5s)
-- ============================================================================

function M.update(tick, dt_ticks)
  local er = bus.storage.get()
  local thermal = er.thermal
  local grid = bus.grid
  local milestones = bus.modules.milestones

  local elapsed_ticks
  if thermal.last_sim_tick ~= nil then
    elapsed_ticks = math.max(0, tick - thermal.last_sim_tick)
  else
    elapsed_ticks = math.max(0, dt_ticks or 30)
  end
  thermal.last_sim_tick = tick
  local dt_sec = elapsed_ticks / 60.0

  -- 1. Stone / Steel Furnace Airflow Boost (speed +0.6*A, consumption +0.6*A) — idempotent
  for unit, rec in pairs(thermal.stone_furnaces) do
    local ent = rec.entity
    if ent and ent.valid then
      local air = get_entity_airflow(ent)
      rec.last_airflow = air
      if air > 0 then
        local bonus = 0.6 * air
        ent.local_effect = { speed = bonus, consumption = bonus }
        if milestones and milestones.trigger and ent.status == defines.entity_status.working then
          milestones.trigger(ent.force, "first_blower_furnace")
        end
      else
        if rec.had_airflow then
          ent.local_effect = nil
        end
      end
      rec.had_airflow = (air > 0)
    else
      thermal.stone_furnaces[unit] = nil
    end
  end

  if dt_sec <= 0 then
    -- Same-tick force_sync: do not double-burn fuel, double-cool, or double-recover waste heat
    return
  end

  -- 2. Combustion Chamber Strictly Energy-Conserving Airflow Boost
  for unit, rec in pairs(thermal.chambers) do
    local ent = rec.entity
    if ent and ent.valid then
      local air = get_entity_airflow(ent)
      rec.last_airflow = air
      rec.last_boost_w = 0

      if air > 0 and (ent.temperature or 15) < CHAMBER_BOOST_CEIL then
        local headroom_j = math.max(0, (CHAMBER_MAX_TEMP - (ent.temperature or 15)) * CHAMBER_SPECIFIC_HEAT)
        local extra_j = CHAMBER_BASE_W * (0.8 * air) * dt_sec
        local target_j = math.min(extra_j, headroom_j)
        local burned_j = burn_extra_fuel_joules(ent, target_j)
        if burned_j > 0 then
          local delta_t = burned_j / CHAMBER_SPECIFIC_HEAT
          ent.temperature = math.min(CHAMBER_MAX_TEMP, (ent.temperature or 15) + delta_t)
          rec.last_boost_w = burned_j / dt_sec
          if bus.modules.defense then bus.modules.defense.on_extra_fuel(ent, burned_j) end
        end
      end

      if milestones and milestones.trigger and (ent.temperature or 15) >= 170 then
        milestones.trigger(ent.force, "first_heat_network")
      end
    else
      thermal.chambers[unit] = nil
    end
  end

  -- 3. Cooling Fin Dissipation (0.4 MW * (1 + 2.5 * A) when temp > 60C)
  local fins = er.pneumatic and er.pneumatic.fins
  if fins then
    for unit, rec in pairs(fins) do
      local ent = rec.entity
      if ent and ent.valid then
        local temp = ent.temperature or 15
        if temp > FIN_MIN_TEMP then
          local air = get_entity_airflow(ent)
          local diss_w = FIN_BASE_DISSIPATION_W * (1.0 + 2.5 * air)
          local delta_t = (diss_w * dt_sec) / FIN_SPECIFIC_HEAT
          local new_temp = math.max(FIN_MIN_TEMP, temp - delta_t)
          ent.temperature = new_temp
          rec.last_dissipation_w = ((temp - new_temp) * FIN_SPECIFIC_HEAT) / dt_sec
        else
          rec.last_dissipation_w = 0
        end
      else
        fins[unit] = nil
      end
    end
  end

  -- 4. Waste Heat Recoverer (<= 35% of ACTUAL energy consumed by adjacent furnaces during interval, capped at 450C)
  if type(thermal.furnace_work) ~= "table" then
    thermal.furnace_work = {}
  end
  local furnace_work = thermal.furnace_work
  local claimed_furnaces = {}
  local seen_furnaces = {}
  local rec_units = {}
  for unit in pairs(thermal.recoverers) do
    rec_units[#rec_units + 1] = unit
  end
  table.sort(rec_units)

  for i = 1, #rec_units do
    local unit = rec_units[i]
    local rec = thermal.recoverers[unit]
    local ent = rec and rec.entity
    if ent and ent.valid then
      local x1, y1, x2, y2 = grid.entity_tile_bounds(ent)
      local nearby = grid.get_units_in_rect(
        ent.surface_index,
        x1 - RECOVERER_SCAN_RADIUS,
        y1 - RECOVERER_SCAN_RADIUS,
        x2 + RECOVERER_SCAN_RADIUS,
        y2 + RECOVERER_SCAN_RADIUS
      )

      local total_recovered_j = 0
      local active_sources = 0

      for j = 1, #nearby do
        local nu = nearby[j]
        if nu ~= unit and not claimed_furnaces[nu] then
          local erec = er.entities[nu]
          local f_ent = erec and erec.entity
          local base_w = erec and RECOVERABLE_FURNACE_BASE_W[erec.name]
          if base_w and f_ent and f_ent.valid then
            claimed_furnaces[nu] = true
            seen_furnaces[nu] = true

            local prods = f_ent.products_finished or 0
            local prog = f_ent.crafting_progress or 0
            local total_crafts = prods + prog
            local recipe = f_ent.get_recipe and f_ent.get_recipe() or nil
            local rname = recipe and recipe.name or nil
            local r_energy = (recipe and recipe.energy) or 3.2
            local c_bonus = f_ent.consumption_bonus or 0
            local cur_power_w = base_w * math.max(0.2, 1.0 + c_bonus)
            local craft_speed = math.max(0.01, f_ent.crafting_speed or 1.0)
            local cur_j_per_craft = cur_power_w * (r_energy / craft_speed)

            local prev = furnace_work[nu]
            local consumed_j = 0
            if prev and prev.recipe == rname and total_crafts >= prev.total_crafts then
              local delta_crafts = total_crafts - prev.total_crafts
              if delta_crafts > 0 then
                -- Conservative min(prev, cur) prevents module-swapping mid-interval from crediting > 35%
                local eff_power_w = math.min(prev.power_w or cur_power_w, cur_power_w)
                local eff_j_per_craft = math.min(prev.j_per_craft or cur_j_per_craft, cur_j_per_craft)
                consumed_j = math.min(eff_power_w * dt_sec, delta_crafts * eff_j_per_craft)
              end
            end
            furnace_work[nu] = {
              total_crafts = total_crafts,
              recipe = rname,
              power_w = cur_power_w,
              j_per_craft = cur_j_per_craft
            }

            if consumed_j > 0 then
              active_sources = active_sources + 1
              total_recovered_j = total_recovered_j + (consumed_j * energy.WASTE_HEAT_RECOVERY_CAP)
            end
          end
        end
      end

      rec.last_source_count = active_sources
      local cur_t = ent.temperature or 15.0
      if total_recovered_j > 0 and cur_t < RECOVERER_MAX_TEMP then
        local added_j = M.add_heat_joules(ent, total_recovered_j, RECOVERER_MAX_TEMP)
        rec.last_recovered_w = added_j / dt_sec
      else
        rec.last_recovered_w = 0
      end
    else
      thermal.recoverers[unit] = nil
    end
  end

  -- Prune stale furnace_work entries no longer adjacent to any recoverer
  for nu in pairs(furnace_work) do
    if not seen_furnaces[nu] then
      furnace_work[nu] = nil
    end
  end

  -- Prune invalid smelters & accumulators
  for unit, rec in pairs(thermal.smelters) do
    if not (rec.entity and rec.entity.valid) then
      thermal.smelters[unit] = nil
    end
  end
  for unit, rec in pairs(thermal.accumulators) do
    if not (rec.entity and rec.entity.valid) then
      thermal.accumulators[unit] = nil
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
  local thermal = get_thermal()
  local unit = entity.unit_number
  local name = entity.name

  if name == "er-combustion-chamber" then
    thermal.chambers[unit] = { entity = entity, last_airflow = 0, last_boost_w = 0 }
  elseif name == "er-central-smelter" then
    thermal.smelters[unit] = { entity = entity }
  elseif name == "er-waste-heat-recoverer" then
    -- Ensure heat-interface does not act as a free constant-temperature source
    if entity.type == "heat-interface" then
      pcall(function()
        entity.mode = "at-least"
        entity.temperature = 15
      end)
    end
    thermal.recoverers[unit] = { entity = entity, last_recovered_w = 0, last_source_count = 0 }
  elseif name == "er-thermal-accumulator" then
    thermal.accumulators[unit] = { entity = entity }
  elseif name == "stone-furnace" or name == "steel-furnace" then
    thermal.stone_furnaces[unit] = { entity = entity, last_airflow = 0, had_airflow = false }
  end
end

function M.on_removed(entity, unit_number)
  local thermal = get_thermal()
  thermal.chambers[unit_number] = nil
  thermal.smelters[unit_number] = nil
  thermal.recoverers[unit_number] = nil
  thermal.accumulators[unit_number] = nil
  thermal.stone_furnaces[unit_number] = nil
end

-- ============================================================================
-- GUI Inspector & Selection Overlays
-- ============================================================================

local S = defines.entity_status
local PORT = { [0] = "↑", [4] = "→", [8] = "↓", [12] = "←" }

-- Furnaces pick recipes automatically. A cold or unfuelled furnace may
-- hide a blocked output or an empty input behind its energy status.
local function furnace_blocker(ent, T)
  local st = ent.status
  if st == S.working then return nil end
  if st == S.disabled_by_control_behavior then
    return T("circuit", "Disabled by circuit network"), T("check-circuit", "Check the enable condition and signal.")
  end
  local output = ent.get_output_inventory()
  if st == S.full_output or (output and not output.is_empty() and output.is_full()) then
    return T("output-full", "Output full"), T("clear-output", "Unload the finished items with an inserter.")
  end
  local input = ent.get_inventory(defines.inventory.crafter_input)
  if st == S.no_ingredients or st == S.item_ingredient_shortage or (not ent.is_crafting() and input and input.is_empty()) then
    return T("missing-items", "Missing ingredients"), T("feed-smelter", "Feed ore or other smeltable items. The furnace selects its recipe automatically.")
  end
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-drive")
  local er = bus.storage.get()
  local thermal = er.thermal
  local erec = er.entities[unit_number]
  local ent = erec and erec.entity
  if not (ent and ent.valid) then return nil end
  local name = ent.name

  if name == "er-combustion-chamber" then
    local rec = thermal.chambers[unit_number] or {}
    local temp = ent.temperature or 15
    local air = rec.last_airflow or get_entity_airflow(ent)
    local boost_w = rec.last_boost_w or 0
    local burner = ent.burner
    local has_fuel = burner and ((burner.remaining_burning_fuel or 0) > 0 or (burner.inventory and not burner.inventory.is_empty()))
    local burning = has_fuel and ent.status == S.working and temp < CHAMBER_MAX_TEMP
    local label, level, hint
    if not has_fuel then
      label, level = T("no-fuel", "Out of Fuel"), "error"
      hint = T("feed-fuel", "Out of chemical fuel. Feed coal or solid fuel.")
    elseif ent.status == S.disabled_by_control_behavior then
      label, level = T("circuit", "Disabled by circuit network"), "warn"
      hint = T("check-circuit", "Check the enable condition and signal.")
    elseif temp >= CHAMBER_MAX_TEMP then
      label, level = T("heater-full", "At the temperature limit"), "ok"
      hint = T("heater-drain", "Connect heat pipes to a boiler or smelter.")
    elseif burning then
      label = T("burning", "Burning (%s, +%s airflow)", energy.format_temp(temp), energy.format_watts(boost_w))
      level = "ok"
      if air > 0 and temp >= CHAMBER_BOOST_CEIL then
        hint = T("heat-ceiling", "Airflow boost stops at 995 °C. Connect more heat pipes or heat consumers.")
      end
    else
      label, level = T("idle", "Idle"), "warn"
    end
    return {
      title = { "entity-name.er-combustion-chamber" },
      domain = "thermal",
      status_text = label,
      status_level = level,
      metrics = {
        { label = T("temperature", "Temperature"), value = energy.format_temp(temp) },
        { label = T("base-output", "Base Output"), value = "4.00 MW" },
        { label = T("air-boost", "Airflow Boost"), value = string.format("A = %.2f (+%s)", air, energy.format_watts(boost_w)) },
        { label = T("thermal-output", "Total Thermal"), value = energy.format_watts((burning and CHAMBER_BASE_W or 0) + boost_w) }
      },
      bottlenecks = hint and { hint } or nil
    }

  elseif name == "er-central-smelter" then
    local temp = ent.temperature or 15
    local working = ent.status == S.working
    local label, hint = furnace_blocker(ent, T)
    local level = "warn"
    if working then
      label, level = T("smelt", "Smelting (%s)", energy.format_temp(temp)), "ok"
    elseif not label and (ent.status == S.low_temperature or temp < 150) then
      label, level = T("smelter-cold", "Low Temperature (< 150 °C)"), "error"
      hint = T("heat-smelter", "Below 150 °C minimum working temperature. Connect heat pipes to a Combustion Chamber.")
    end
    return {
      title = { "entity-name.er-central-smelter" },
      domain = "thermal",
      status_text = label or T("idle", "Idle"),
      status_level = level,
      metrics = {
        { label = T("temperature", "Temperature"), value = T("min-temperature", "%s (min %s)", energy.format_temp(temp), "150 °C") },
        { label = T("speed", "Crafting Speed"), value = string.format("%.2fx", ent.crafting_speed or 2.0) },
        { label = T("waste-heat", "Waste Heat"), value = working and T("recoverable", "Recoverable (up to 35%)") or T("none", "None") }
      },
      bottlenecks = hint and { hint } or nil
    }

  elseif name == "er-heat-boiler" then
    local temp = ent.temperature or 15
    local water = ent.get_fluid_count("water")
    local steam = ent.get_fluid_count("steam")
    local st = ent.status
    local dir = bus.grid.snap_cardinal(ent.direction)
    local tips, label, level = {}, nil, "warn"
    if st == S.disabled_by_control_behavior then
      label = T("circuit", "Disabled by circuit network")
      tips[1] = T("check-circuit", "Check the enable condition and signal.")
    elseif st == S.full_output or (steam > 0 and ent.fluids_count >= 2 and steam >= ent.get_fluid_capacity(2)) then
      label = T("steam-full", "Steam output full")
      tips[1] = T("drain-boiler", "Pipe steam from the outlet %s to an engine or tank.", PORT[dir])
    else
      if st == S.no_input_fluid or st == S.low_input_fluid or water <= 0 then
        label = water <= 0 and T("no-water", "No Water") or T("low-water", "Low water")
        tips[1] = T("water-tip", "Supply water through either side inlet (%s).", dir % 8 == 0 and "←→" or "↑↓")
      end
      if st == S.low_temperature or temp < 165 then
        label = label or T("boiler-cold", "Standby / Low Heat")
        tips[#tips + 1] = T("boiler-heat", "Below 165 °C boiling threshold. Connect %s heat port to heat pipe network.", PORT[bus.grid.opposite(dir)])
      elseif not label and st == S.working then
        label, level = T("boiling", "Boiling (%s)", energy.format_temp(temp)), "ok"
      end
    end
    return {
      title = { "entity-name.er-heat-boiler" },
      domain = "thermal",
      status_text = label or T("idle", "Idle"),
      status_level = level,
      metrics = {
        { label = T("temperature", "Temperature"), value = T("min-temperature", "%s (min %s)", energy.format_temp(temp), "165 °C") },
        { label = T("boiler-mix", "Water / Steam"), value = string.format("%.0f / %.0f", water, steam) },
        { label = T("rating", "Max Rating"), value = T("boiler-rating", "3.60 MW (120 steam/s)") }
      },
      bottlenecks = (#tips > 0) and tips or nil
    }

  elseif name == "er-thermal-accumulator" then
    local temp = ent.temperature or 15
    local stored_mj = math.max(0, temp - 15) * 5.0
    local max_mj = (1000 - 15) * 5.0
    return {
      title = { "entity-name.er-thermal-accumulator" },
      domain = "thermal",
      status_text = string.format("%s (%.0f / %.0f MJ)", energy.format_temp(temp), stored_mj, max_mj),
      status_level = "ok",
      metrics = {
        { label = T("temperature", "Temperature"), value = energy.format_temp(temp) },
        { label = T("stored-heat", "Stored Heat"), value = string.format("%.1f MJ (%.0f%%)", stored_mj, (stored_mj / max_mj) * 100) },
        { label = T("heat-capacity", "Heat Capacity"), value = "5.0 MJ / °C" }
      }
    }

  elseif name == "er-waste-heat-recoverer" then
    local rec = thermal.recoverers[unit_number] or {}
    local temp = ent.temperature or 15
    local rec_w = rec.last_recovered_w or 0
    local srcs = rec.last_source_count or 0
    local hint
    if temp >= RECOVERER_MAX_TEMP then
      hint = T("recover-limit", "At 450 °C grade cap: connect heat pipes to low-temp consumers.")
    elseif srcs == 0 then
      hint = T("recover-near", "Place within 2 tiles of working Central Smelters, Blast Furnaces, or Induction Heaters.")
    end
    return {
      title = { "entity-name.er-waste-heat-recoverer" },
      domain = "thermal",
      status_text = rec_w > 0 and T("recovering", "Recovering %s", energy.format_watts(rec_w)) or T("idle", "Idle"),
      status_level = rec_w > 0 and "ok" or "warn",
      metrics = {
        { label = T("temperature", "Temperature"), value = T("recover-temp", "%s (cap 450 °C)", energy.format_temp(temp)) },
        { label = T("recovered", "Recovered Power"), value = energy.format_watts(rec_w) },
        { label = T("furnaces", "Active Furnaces"), value = tostring(srcs) }
      },
      bottlenecks = hint and { hint } or nil
    }

  elseif name == "er-heat-pipe" then
    local temp = ent.temperature or 15
    return {
      title = { "entity-name.er-heat-pipe" },
      domain = "thermal",
      status_text = energy.format_temp(temp),
      status_level = temp >= 150 and "ok" or "warn",
      metrics = {
        { label = T("temperature", "Temperature"), value = energy.format_temp(temp) },
        { label = T("heat-capacity", "Heat Capacity"), value = T("pipe-capacity", "100 kJ / °C (200 MW max transfer)") }
      }
    }

  elseif name == "stone-furnace" or name == "steel-furnace" then
    local rec = thermal.stone_furnaces[unit_number]
    local air = (rec and rec.last_airflow) or get_entity_airflow(ent)
    if air <= 0 then return nil end
    local boost = string.format("+%.0f%%", air * 60)
    local label, hint = furnace_blocker(ent, T)
    local level = "warn"
    if ent.status == S.working then
      label, level = T("air-smelting", "Airflow Boosted (%s speed & burn)", boost), "ok"
    elseif not label and ent.status == S.no_fuel then
      label, level = T("no-fuel", "Out of Fuel"), "error"
      hint = T("feed-fuel", "Out of chemical fuel. Feed coal or solid fuel.")
    end
    return {
      title = { "entity-name." .. name },
      domain = "thermal",
      status_text = label or T("idle", "Idle"),
      status_level = level,
      metrics = {
        { label = T("airflow", "Airflow"), value = string.format("A = %.2f", air) },
        { label = T("smelt-speed", "Smelting Speed"), value = string.format("%.2fx", ent.crafting_speed or 1.0) },
        { label = T("burn-rate", "Fuel Burn Rate"), value = T("fuel-boost", "%s (conserved)", boost) }
      },
      bottlenecks = hint and { hint } or nil
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  if entity.name == "er-waste-heat-recoverer" then
    local x1, y1, x2, y2 = bus.grid.entity_tile_bounds(entity)
    return {
      {
        type = "rectangle",
        left_top = { x1 - RECOVERER_SCAN_RADIUS, y1 - RECOVERER_SCAN_RADIUS },
        right_bottom = { x2 + 1 + RECOVERER_SCAN_RADIUS, y2 + 1 + RECOVERER_SCAN_RADIUS },
        color = { r = 1.0, g = 0.55, b = 0.20, a = 0.35 },
        filled = false,
        width = 2
      }
    }
  end
  return nil
end

return M
