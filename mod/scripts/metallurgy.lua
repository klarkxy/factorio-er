-- Engineering Revolution: Domain 5 — Continuous Metallurgy Runtime
-- Handles:
--   - er-blast-furnace (airflow-boosted speed & proportional heat consumption via local_effect)
--   - er-molten-pool (25k shared molten metal reservoir tracking & inspector)
--   - er-casting-machine (pass-through molten bus direct casting tracking & inspector)
--   - er-rolling-mill (linked to mechanical shaft RPM via scripts/mechanical.lua)
-- Strictly uses Factorio 2.1 APIs: storage, get_fluid/get_fluid_capacity, local_effect.

local er_storage = require("scripts.util.storage")
local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")

local M = {}

local bus = nil

local OWNED = {
  ["er-blast-furnace"]       = "furnaces",
  ["er-molten-pool"]         = "pools",
  ["er-casting-machine"]     = "casters",
  ["er-rolling-mill"]        = "mills",
  ["er-solid-incinerator"]   = "sinks",
  ["er-flare-stack"]         = "sinks",
  ["er-effluent-evaporator"] = "sinks"
}

local BLAST_MIN_TEMP = 750.0
local BLAST_AIRFLOW_COEFF = 0.50 -- +50% speed & consumption per unit airflow (up to +100% at A=2.0)
local BLAST_MAX_BOOST = 1.00     -- cap at +100% (2.0x total)

local function get_met()
  return er_storage.ensure().metallurgy
end

local S = defines.entity_status
local PORT = { [0] = "↑", [4] = "→", [8] = "↓", [12] = "←" }
local COMPASS = { [0] = "N", [4] = "E", [8] = "S", [12] = "W" }

local function machine_state(e, T)
  local mech = bus.modules.mechanical
  local st = mech and mech.get_crafter_status and mech.get_crafter_status(e) or e.status
  if st == S.working then
    return st, T("working", "Working"), "ok"
  elseif st == S.low_temperature then
    return st, T("cold-blast", "Low Temperature (< 750°C)"), "error"
  elseif st == S.no_recipe then
    return st, T("no-recipe", "No Recipe Selected"), "warn", T("choose-recipe", "Open the machine and select a recipe.")
  elseif st == S.no_ingredients or st == S.item_ingredient_shortage then
    return st, T("missing-items", "Missing Solid Inputs"), "warn", T("supply-items", "Feed the listed items with an inserter.")
  elseif st == S.fluid_ingredient_shortage then
    return st, T("no-molten", "Missing Molten Metal"), "warn"
  elseif st == S.full_output then
    return st, T("output-full", "Output Full"), "warn", T("clear-output", "Unload the finished items with an inserter.")
  elseif st == S.no_power or st == S.low_power then
    if st == S.low_power then return st, T("low-power", "Low / No Power"), "warn" end
    return st, T("no-power", "Low / No Power"), "error"
  elseif st == S.disabled_by_control_behavior then
    return st, T("circuit", "Circuit Disabled"), "warn", T("check-circuit", "Check the enable condition and signal.")
  elseif st == S.recipe_not_researched then
    return st, T("locked", "Recipe locked"), "warn", T("unlock", "Research this recipe or choose an unlocked one.")
  elseif st == S.frozen then
    return st, T("frozen", "Frozen"), "warn", T("thaw", "Heat the machine to thaw it.")
  elseif st == S.marked_for_deconstruction then
    return st, T("deconstruction", "Marked for deconstruction"), "warn", T("cancel-removal", "Cancel deconstruction to resume.")
  end
  return st, T("idle", "Idle"), "warn"
end

local function metal_name(f, localised)
  return localised and prototypes.fluid[f.name].localised_name or f.name
end

local function molten_level(f, cap, T, localised)
  return T("metal-level", "%s: %s / %s", metal_name(f, localised), string.format("%.0f", f.amount), string.format("%.0f", cap))
end

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  er_storage.ensure()
end

function M.on_configuration_changed()
  er_storage.ensure()
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local bucket = OWNED[entity.name]
  if not bucket then return end
  local met = get_met()
  local unit = entity.unit_number

  if bucket == "furnaces" then
    met.furnaces[unit] = {
      entity = entity,
      airflow = 0,
      boost = 0,
      had_effect = false,
      temperature = entity.temperature or 15
    }
  elseif bucket == "pools" then
    met.pools[unit] = {
      entity = entity
    }
  elseif bucket == "casters" then
    met.casters[unit] = {
      entity = entity
    }
  elseif bucket == "mills" then
    met.mills[unit] = {
      entity = entity,
      last_rpm = 0
    }
  elseif bucket == "sinks" then
    met.sinks = met.sinks or {}
    met.sinks[unit] = {
      entity = entity,
      name = entity.name
    }
  end
end

function M.on_removed(entity, unit_number)
  local met = get_met()
  met.furnaces[unit_number] = nil
  met.pools[unit_number] = nil
  met.casters[unit_number] = nil
  met.mills[unit_number] = nil
  if met.sinks then
    met.sinks[unit_number] = nil
  end
end

function M.on_rotated(entity)
  -- No directional cached state required for metallurgy machines.
end

function M.update(tick, dt_ticks)
  local met = get_met()
  local pneu = bus and bus.modules and bus.modules.pneumatic
  local mech = bus and bus.modules and bus.modules.mechanical
  local milestones = bus and bus.modules and bus.modules.milestones

  -- 1. Blast Furnaces: airflow boost (proportional speed + heat consumption, strictly conserved!)
  for unit, rec in pairs(met.furnaces) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      met.furnaces[unit] = nil
    else
      local airflow = 0
      if pneu and pneu.get_entity_airflow then
        airflow = pneu.get_entity_airflow(entity) or 0
      end
      rec.airflow = airflow
      rec.temperature = entity.temperature or 15

      if airflow > 0.01 then
        local boost = math.min(BLAST_MAX_BOOST, BLAST_AIRFLOW_COEFF * airflow)
        rec.boost = boost
        entity.local_effect = {
          speed = boost,
          consumption = boost
        }
        rec.had_effect = true
      else
        rec.boost = 0
        if rec.had_effect then
          entity.local_effect = nil
          rec.had_effect = false
        end
      end

      if milestones and milestones.trigger and entity.status == defines.entity_status.working then
        milestones.trigger(entity.force, "blast_furnace_active")
      end
    end
  end

  -- 2. Molten Pools: prune invalid references
  for unit, rec in pairs(met.pools) do
    if not (rec.entity and rec.entity.valid) then
      met.pools[unit] = nil
    end
  end

  -- 3. Casting Machines: prune invalid & milestone trigger
  for unit, rec in pairs(met.casters) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      met.casters[unit] = nil
    elseif milestones and milestones.trigger and entity.status == defines.entity_status.working then
      milestones.trigger(entity.force, "molten_casting_line")
    end
  end

  -- 4. Rolling Mills: read mechanical RPM link (mechanical.lua owns local_effect & disabled_by_script!)
  --    If mechanical module is absent (standalone load), stall rolling mills cleanly so they cannot craft at 0 RPM.
  for unit, rec in pairs(met.mills) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      met.mills[unit] = nil
    else
      if mech and mech.get_machine_rpm then
        if rec.stalled_no_mech then
          entity.disabled_by_script = false
          entity.custom_status = nil
          rec.stalled_no_mech = false
        end
        rec.last_rpm = mech.get_machine_rpm(unit) or 0
      else
        rec.last_rpm = 0
        entity.disabled_by_script = true
        entity.custom_status = {
          diode = defines.entity_status_diode.red,
          label = { "er-status.no-rpm" }
        }
        rec.stalled_no_mech = true
      end
    end
  end

  -- 5. Unconditional Byproduct Disposal Sinks: prune invalid handles
  if met.sinks then
    for unit, rec in pairs(met.sinks) do
      if not (rec.entity and rec.entity.valid) then
        met.sinks[unit] = nil
      end
    end
  end
end

-- Helper to inspect fluidbox contents cleanly via Factorio 2.1 API
local function read_first_fluid(entity, start_idx, end_idx, required_prod_type)
  local count = entity.fluids_count or 0
  local lo = math.max(1, start_idx or 1)
  local hi = math.min(count, end_idx or count)
  for i = lo, hi do
    local match_type = true
    if required_prod_type then
      local fbp = entity.get_fluid_box_prototype(i)
      match_type = (fbp ~= nil and fbp.production_type == required_prod_type)
    end
    if match_type then
      local f = entity.get_fluid(i)
      if f and f.amount and f.amount > 0 then
        local cap = entity.get_fluid_capacity(i) or 0
        return f, cap, i
      end
    end
  end
  return nil, 0, nil
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-drive")
  local met = get_met()

  local bf = met.furnaces[unit_number]
  if bf and bf.entity and bf.entity.valid then
    local e = bf.entity
    local st, label, level, hint = machine_state(e, T)
    local temp = e.temperature or 15
    local airflow = bf.airflow or 0
    local boost = bf.boost or 0
    local speed = string.format("%.2fx", e.crafting_speed or (2.0 * (1.0 + boost)))
    local f, cap = read_first_fluid(e, 1, e.fluids_count, "output")
    local molten = f and T("molten-hot", "%s: %s / %s (%s)", metal_name(f, localised),
      string.format("%.0f", f.amount), string.format("%.0f", cap), string.format("%.0f°C", f.temperature or 0))
      or T("empty", "Empty")
    local dir = bus.grid.snap_cardinal(e.direction)
    if st == S.full_output then
      hint = T("drain-blast", "Pipe molten metal from the two outlets %s to a pool or caster.", PORT[dir])
    elseif st == S.no_recipe then
      hint = T("choose-blast", "Select a molten metal smelting recipe (iron, copper, or steel)")
    elseif st == S.fluid_ingredient_shortage then
      hint = T("supply-iron", "Pipe molten iron into either side inlet (%s).", dir % 8 == 0 and "←→" or "↑↓")
    elseif st == S.working and airflow <= 0.01 then
      hint = T("boost-blast", "Optional: direct a Blower or Electric Fan at this furnace for up to +100% smelting speed")
    end
    local tips = { hint }
    if st == S.low_temperature or (temp < BLAST_MIN_TEMP and (st == S.item_ingredient_shortage or st == S.fluid_ingredient_shortage)) then
      tips[#tips + 1] = T("heat-blast", "Core temperature %s°C < 750°C — connect heat pipe from Forced-Draft Combustion Chamber or Electric Heater",
        string.format("%.0f", temp))
    end
    return {
      title = { "entity-name.er-blast-furnace" },
      domain = "metallurgy",
      status_text = localised and st ~= S.working and label or T("metal-speed", "%s (%s speed)", label, speed),
      status_level = level,
      metrics = {
        { label = T("temperature", "Temperature"), value = T("min-temperature", "%s (min %s)", energy.format_temp(temp), "750°C") },
        { label = T("air-boost", "Airflow Boost"), value = T("blast-boost", "%s (%s speed & heat)",
          string.format("%.2f", airflow), string.format("+%.0f%%", boost * 100)) },
        { label = T("speed", "Effective Speed"), value = speed },
        { label = T("molten-out", "Molten Output"), value = molten }
      },
      bottlenecks = tips
    }
  end

  local pool = met.pools[unit_number]
  if pool and pool.entity and pool.entity.valid then
    local e = pool.entity
    local f = e.fluids_count >= 1 and e.get_fluid(1) or nil
    local cap = (e.fluids_count >= 1 and e.get_fluid_capacity(1)) or 25000
    local pct = f and cap > 0 and (f.amount / cap * 100) or 0
    local name = f and metal_name(f, localised) or T("none", "None")
    local tips = {}
    if not f then
      tips[1] = T("supply-pool", "Connect Blast Furnace outputs to share molten metal across casting lines")
    elseif pct > 98 then
      tips[1] = T("drain-pool", "Reservoir nearly full — add Casting Machines or Rolling Mills to consume molten metal")
    end
    return {
      title = { "entity-name.er-molten-pool" },
      domain = "metallurgy",
      status_text = f and T("pool-storage", "Storing %s (%s)", name, string.format("%.1f%%", pct)) or T("pool-empty", "Empty Reservoir"),
      status_level = pct > 98 and "warn" or "ok",
      metrics = {
        { label = T("fluid", "Fluid"), value = name },
        { label = T("fill", "Fill Level"), value = string.format("%.0f / %.0f (%.1f%%)", f and f.amount or 0, cap, pct) },
        { label = T("temperature", "Temperature"), value = f and energy.format_temp(f.temperature) or "—" }
      },
      bottlenecks = tips
    }
  end

  local caster = met.casters[unit_number]
  if caster and caster.entity and caster.entity.valid then
    local e = caster.entity
    local st, label, level, hint = machine_state(e, T)
    local f, cap = read_first_fluid(e, 1, e.fluids_count)
    local recipe = e.get_recipe()
    local speed = string.format("%.2fx", e.crafting_speed or 2.0)
    local horizontal = bus.grid.snap_cardinal(e.direction) % 8 == 0
    local axis = localised and (horizontal and "←→" or "↑↓") or (horizontal and "W/E" or "N/S")
    if st == S.fluid_ingredient_shortage then
      hint = T("supply-caster", "Molten bus starved — feed %s pass-through pipe from a Molten Pool or Blast Furnace", axis)
    elseif st == S.full_output then
      hint = T("clear-output", "Cast product output full — unload finished parts via inserter")
    end
    local tips = { hint }
    if (e.status == S.no_power or e.status == S.low_power) and st ~= S.no_recipe and st ~= S.full_output then
      tips[#tips + 1] = T("cast-power", "Connect the caster to a grid supplying 150 kW.")
    end
    return {
      title = { "entity-name.er-casting-machine" },
      domain = "metallurgy",
      status_text = localised and st ~= S.working and label or T("metal-speed", "%s (%s)", label, speed),
      status_level = level,
      metrics = {
        { label = T("recipe", "Recipe"), value = recipe and (localised and recipe.localised_name or recipe.name) or T("none", "None") },
        { label = T("cast-bus", "Molten Bus (%s)", axis), value = f and molten_level(f, cap, T, localised) or T("empty", "Empty") },
        { label = T("speed", "Speed"), value = speed }
      },
      bottlenecks = tips
    }
  end

  local mill = met.mills[unit_number]
  if mill and mill.entity and mill.entity.valid then
    local e = mill.entity
    local mech = bus.modules.mechanical
    local rpm = (mech and mech.get_machine_rpm and mech.get_machine_rpm(unit_number)) or mill.last_rpm or 0
    local net = mech and mech.get_network_info and mech.get_network_info(unit_number)
    local st, label, level, hint = machine_state(e, T)
    local f, cap = read_first_fluid(e, 1, e.fluids_count)
    local dir = bus.grid.snap_cardinal(e.direction)
    local inlet = localised and PORT[dir] or COMPASS[dir]
    local horizontal = dir % 8 == 0
    local axis = localised and (horizontal and "←→" or "↑↓") or (horizontal and "W/E" or "N/S")
    local ready = st == S.disabled_by_script or st == S.working or st == S.normal
    if st == S.fluid_ingredient_shortage then
      hint = T("supply-mill", "Connect molten metal supply to %s input port", inlet)
    elseif ready then
      if rpm <= 0 then
        if mech and (not net or net.available_rpm > 0 or (net.potential_steam_rpm or 0) > 0) then
          label, level = T("waiting-shaft", "Standby (RPM yielded)"), "warn"
        else
          label, level = T("no-shaft", "No Shaft RPM"), "error"
          hint = T("mill-power", "No mechanical shaft RPM — connect %s through-shaft to Waterwheel, Steam Engine, or Electric Motor", axis)
        end
      elseif st ~= S.working then
        label, level = T("waiting-start", "Ready (waiting to start)"), "warn"
      end
    end
    local metrics = {
      { label = T("allocated", "Shaft RPM"), value = localised and not ready and T("released", "No share requested")
        or T("mill-speed", "%s (%s base 1.5)", energy.format_rpm(rpm), string.format("%.2fx", energy.rpm_to_speed_mult(rpm))) },
      { label = T("shaft-network", "Shaft Network"), value = net and T("mill-network", "#%s (%s active)",
        tostring(net.id or 0), tostring(net.active_count or 0)) or T("disconnected", "Unconnected") },
      { label = T("mill-input", "Molten Input (%s)", inlet), value = f and molten_level(f, cap, T, localised) or T("none", "None") }
    }
    if localised then
      metrics[#metrics + 1] = { label = T("available", "Available RPM"), value = energy.format_rpm(net and net.available_rpm or 0) }
    end
    return {
      title = { "entity-name.er-rolling-mill" },
      domain = "metallurgy",
      status_text = localised and level ~= "ok" and label or T("metal-speed", "%s (%s)", label, energy.format_rpm(rpm)),
      status_level = level,
      metrics = metrics,
      bottlenecks = { hint }
    }
  end

  local sink = met.sinks and met.sinks[unit_number]
  if sink and sink.entity and sink.entity.valid then
    local e = sink.entity
    local st, label, level, hint = machine_state(e, T)
    local recipe = e.get_recipe()
    local rlabel = recipe and (localised and recipe.localised_name or recipe.name) or T("none", "None")
    local speed = string.format("%.2fx", e.crafting_speed or 2.0)

    if e.name == "er-solid-incinerator" then
      local fuel_inv = e.get_inventory(defines.inventory.fuel)
      local fuel_empty = (not fuel_inv or fuel_inv.is_empty()) and (not e.burner or (e.burner.remaining_burning_fuel or 0) <= 0)
      if fuel_empty then
        level = "warn"
        hint = T("incinerator-fuel", "Insert wood, coal, peat, or solid fuel to incinerate solid byproducts.")
      elseif st == S.no_recipe then
        hint = T("incinerator-recipe", "Select a solid disposal recipe (slag, tailings, ash, bio-waste, or surplus stone, coal, or wood).")
      end
      return {
        title = { "entity-name.er-solid-incinerator" },
        domain = "thermal",
        status_text = label,
        status_level = level,
        metrics = {
          { label = T("recipe", "Recipe"), value = rlabel },
          { label = T("speed", "Speed"), value = speed },
          { label = T("disposed-batches", "Disposed batches"), value = tostring(e.products_finished or 0) }
        },
        bottlenecks = hint and { hint } or {}
      }
    elseif e.name == "er-flare-stack" then
      local f, cap = read_first_fluid(e, 1, e.fluids_count)
      if st == S.no_recipe then
        hint = T("flare-recipe", "Select a gas flare or steam vent recipe so upstream gas lines never back up.")
      elseif st == S.fluid_ingredient_shortage then
        hint = T("flare-feed", "Connect a gas line to either pass-through port on the flare stack.")
      end
      return {
        title = { "entity-name.er-flare-stack" },
        domain = "chemistry",
        status_text = label,
        status_level = level,
        metrics = {
          { label = T("recipe", "Recipe"), value = rlabel },
          { label = T("fluid", "Fluid"), value = f and molten_level(f, cap, T, localised) or T("empty", "Empty") },
          { label = T("flared-batches", "Flared batches"), value = tostring(e.products_finished or 0) }
        },
        bottlenecks = hint and { hint } or {}
      }
    elseif e.name == "er-effluent-evaporator" then
      local temp = e.temperature or 15
      local f, cap = read_first_fluid(e, 1, e.fluids_count)
      if temp < 90.0 then
        level = "error"
        label = T("evap-cold", "Below 90 °C")
        hint = T("evap-heat", "Connect the N/S heat port to a ≥ 90 °C heat source (Firebox, Waste-Heat Recoverer, or heat pipe).")
      elseif st == S.no_recipe then
        hint = T("evap-recipe", "Select an evaporation recipe (wastewater, acid effluent, brine, or surplus oil fractions).")
      end
      return {
        title = { "entity-name.er-effluent-evaporator" },
        domain = "cryogenics",
        status_text = label,
        status_level = level,
        metrics = {
          { label = T("temperature", "Temperature"), value = T("min-temperature", "%s (min %s)", energy.format_temp(temp), "90 °C") },
          { label = T("recipe", "Recipe"), value = rlabel },
          { label = T("fluid", "Fluid"), value = f and molten_level(f, cap, T, localised) or T("empty", "Empty") }
        },
        bottlenecks = hint and { hint } or {}
      }
    end
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  local pos = entity.position
  if entity.name == "er-blast-furnace" then
    return {
      {
        type = "rectangle",
        left_top = { pos.x - 2.0, pos.y - 2.0 },
        right_bottom = { pos.x + 2.0, pos.y + 2.0 },
        color = { r = 0.95, g = 0.36, b = 0.16, a = 0.7 },
        width = 2
      }
    }
  elseif entity.name == "er-casting-machine" or entity.name == "er-rolling-mill" then
    local grid = bus and bus.grid
    local dx1, dy1 = -1.5, 0
    local dx2, dy2 = 1.5, 0
    if grid and grid.rotate_offset then
      dx1, dy1 = grid.rotate_offset(-1.5, 0, entity.direction)
      dx2, dy2 = grid.rotate_offset(1.5, 0, entity.direction)
    end
    return {
      {
        type = "line",
        from = { pos.x + dx1, pos.y + dy1 },
        to = { pos.x + dx2, pos.y + dy2 },
        color = entity.name == "er-rolling-mill"
          and { r = 0.85, g = 0.72, b = 0.36, a = 0.85 }
          or { r = 0.95, g = 0.45, b = 0.16, a = 0.85 },
        width = 3
      }
    }
  end
  return nil
end

return M
