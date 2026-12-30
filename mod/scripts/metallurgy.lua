-- Engineering Revolution: Domain 5 — Continuous Metallurgy Runtime
-- Handles:
--   - er-blast-furnace (airflow-boosted speed & proportional heat consumption via local_effect)
--   - er-molten-pool (25k shared molten metal reservoir tracking & inspector)
--   - er-casting-machine (pass-through molten bus direct casting tracking & inspector)
--   - er-rolling-mill (linked to mechanical shaft RPM via scripts/mechanical.lua)
-- Strictly uses Factorio 2.1 APIs: storage, get_fluid/get_fluid_capacity, local_effect.

local er_storage = require("scripts.util.storage")
local energy = require("scripts.util.energy")

local M = {}

local bus = nil

local OWNED = {
  ["er-blast-furnace"]   = "furnaces",
  ["er-molten-pool"]     = "pools",
  ["er-casting-machine"] = "casters",
  ["er-rolling-mill"]    = "mills"
}

local BLAST_MIN_TEMP = 450.0
local BLAST_AIRFLOW_COEFF = 0.50 -- +50% speed & consumption per unit airflow (up to +100% at A=2.0)
local BLAST_MAX_BOOST = 1.00     -- cap at +100% (2.0x total)

local function get_met()
  return er_storage.ensure().metallurgy
end

local function status_label(status)
  if status == defines.entity_status.working then
    return "Working", "ok"
  elseif status == defines.entity_status.low_temperature then
    return "Low Temperature (< 450°C)", "error"
  elseif status == defines.entity_status.no_recipe then
    return "No Recipe Selected", "warn"
  elseif status == defines.entity_status.no_ingredients or status == defines.entity_status.item_ingredient_shortage then
    return "Missing Solid Inputs", "warn"
  elseif status == defines.entity_status.fluid_ingredient_shortage then
    return "Missing Molten Metal", "warn"
  elseif status == defines.entity_status.full_output then
    return "Output Full", "warn"
  elseif status == defines.entity_status.no_power or status == defines.entity_status.low_power then
    return "Low / No Power", "error"
  elseif status == defines.entity_status.disabled_by_script then
    return "No Shaft RPM", "error"
  elseif status == defines.entity_status.disabled_by_control_behavior then
    return "Circuit Disabled", "warn"
  end
  return "Idle", "warn"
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
  end
end

function M.on_removed(entity, unit_number)
  local met = get_met()
  met.furnaces[unit_number] = nil
  met.pools[unit_number] = nil
  met.casters[unit_number] = nil
  met.mills[unit_number] = nil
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
          entity.active = true
          entity.disabled_by_script = false
          entity.custom_status = nil
          rec.stalled_no_mech = false
        end
        rec.last_rpm = mech.get_machine_rpm(unit) or 0
      else
        rec.last_rpm = 0
        entity.active = false
        entity.disabled_by_script = true
        entity.custom_status = {
          diode = defines.entity_status_diode.red,
          label = { "er-status.no-rpm" }
        }
        rec.stalled_no_mech = true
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

function M.get_inspector_data(unit_number)
  local met = get_met()

  -- Blast Furnace
  local bf = met.furnaces[unit_number]
  if bf and bf.entity and bf.entity.valid then
    local e = bf.entity
    local st_text, st_level = status_label(e.status)
    local temp = e.temperature or 15
    local airflow = bf.airflow or 0
    local boost = bf.boost or 0
    local eff_speed = e.crafting_speed or (2.0 * (1.0 + boost))
    local out_fluid, out_cap = read_first_fluid(e, 1, e.fluids_count, "output")
    local molten_str = out_fluid
      and string.format("%s: %.0f / %.0f (%.0f°C)", out_fluid.name, out_fluid.amount, out_cap, out_fluid.temperature or 0)
      or "Empty"

    local bottlenecks = {}
    if temp < BLAST_MIN_TEMP then
      bottlenecks[#bottlenecks + 1] = string.format("Core temperature %.0f°C < 450°C — connect heat pipe from Combustion Chamber or Electric Heater", temp)
    end
    if e.status == defines.entity_status.full_output then
      bottlenecks[#bottlenecks + 1] = "Molten output backed up — pipe North ports to a Molten Pool or Casting Machines"
    elseif e.status == defines.entity_status.no_recipe then
      bottlenecks[#bottlenecks + 1] = "Select a molten metal smelting recipe (iron, copper, or steel)"
    elseif airflow <= 0.01 then
      bottlenecks[#bottlenecks + 1] = "Optional: direct a Blower or Electric Fan at this furnace for up to +100% smelting speed"
    end

    return {
      title = { "entity-name.er-blast-furnace" },
      domain = "metallurgy",
      status_text = string.format("%s (%.2fx speed)", st_text, eff_speed),
      status_level = st_level,
      metrics = {
        { label = "Temperature", value = string.format("%s (min 450°C)", energy.format_temp(temp)) },
        { label = "Airflow Boost", value = string.format("%.2f (+%.0f%% speed & heat)", airflow, boost * 100) },
        { label = "Effective Speed", value = string.format("%.2fx", eff_speed) },
        { label = "Molten Output", value = molten_str }
      },
      bottlenecks = bottlenecks
    }
  end

  -- Molten Pool
  local pool = met.pools[unit_number]
  if pool and pool.entity and pool.entity.valid then
    local e = pool.entity
    local fc = e.fluids_count or 0
    local f = fc >= 1 and e.get_fluid(1) or nil
    local cap = (fc >= 1 and e.get_fluid_capacity(1)) or 25000
    local pct = f and (f.amount / cap * 100) or 0
    local status_str = f and string.format("Storing %s (%.1f%%)", f.name, pct) or "Empty Reservoir"
    local level = (f and pct > 98) and "warn" or "ok"

    local bottlenecks = {}
    if not f then
      bottlenecks[#bottlenecks + 1] = "Connect Blast Furnace outputs to share molten metal across casting lines"
    elseif pct > 98 then
      bottlenecks[#bottlenecks + 1] = "Reservoir nearly full — add Casting Machines or Rolling Mills to consume molten metal"
    end

    return {
      title = { "entity-name.er-molten-pool" },
      domain = "metallurgy",
      status_text = status_str,
      status_level = level,
      metrics = {
        { label = "Fluid", value = f and f.name or "None" },
        { label = "Fill Level", value = string.format("%.0f / %.0f (%.1f%%)", f and f.amount or 0, cap, pct) },
        { label = "Temperature", value = f and energy.format_temp(f.temperature) or "—" }
      },
      bottlenecks = bottlenecks
    }
  end

  -- Casting Machine
  local caster = met.casters[unit_number]
  if caster and caster.entity and caster.entity.valid then
    local e = caster.entity
    local st_text, st_level = status_label(e.status)
    local f, cap = read_first_fluid(e, 1, e.fluids_count)
    local recipe = e.get_recipe()
    local bottlenecks = {}
    if e.status == defines.entity_status.fluid_ingredient_shortage then
      bottlenecks[#bottlenecks + 1] = "Molten bus starved — feed W/E pass-through pipe from a Molten Pool or Blast Furnace"
    elseif e.status == defines.entity_status.full_output then
      bottlenecks[#bottlenecks + 1] = "Cast product output full — unload finished parts via inserter"
    end

    return {
      title = { "entity-name.er-casting-machine" },
      domain = "metallurgy",
      status_text = string.format("%s (%.2fx)", st_text, e.crafting_speed or 2.0),
      status_level = st_level,
      metrics = {
        { label = "Recipe", value = recipe and recipe.name or "None" },
        { label = "Molten Bus (W/E)", value = f and string.format("%s: %.0f / %.0f", f.name, f.amount, cap) or "Empty" },
        { label = "Speed", value = string.format("%.2fx", e.crafting_speed or 2.0) }
      },
      bottlenecks = bottlenecks
    }
  end

  -- Rolling Mill
  local mill = met.mills[unit_number]
  if mill and mill.entity and mill.entity.valid then
    local e = mill.entity
    local mech = bus and bus.modules and bus.modules.mechanical
    local rpm = (mech and mech.get_machine_rpm and mech.get_machine_rpm(unit_number)) or mill.last_rpm or 0
    local net = mech and mech.get_network_info and mech.get_network_info(unit_number)
    local st_text, st_level = status_label(e.status)
    local f, cap = read_first_fluid(e, 1, e.fluids_count)
    local bottlenecks = {}
    if rpm <= 0.01 then
      bottlenecks[#bottlenecks + 1] = "No mechanical shaft RPM — connect W/E through-shaft to Waterwheel, Steam Engine, or Electric Motor"
    elseif e.status == defines.entity_status.fluid_ingredient_shortage then
      bottlenecks[#bottlenecks + 1] = "Connect molten metal supply to North input port"
    end

    return {
      title = { "entity-name.er-rolling-mill" },
      domain = "metallurgy",
      status_text = string.format("%s (%s)", st_text, energy.format_rpm(rpm)),
      status_level = rpm > 0.01 and st_level or "error",
      metrics = {
        { label = "Shaft RPM", value = string.format("%s (%.2fx base 1.5)", energy.format_rpm(rpm), energy.rpm_to_speed_mult(rpm)) },
        { label = "Shaft Network", value = net and string.format("#%d (%d active)", net.id or 0, net.active_count or 0) or "Unconnected" },
        { label = "Molten Input (N)", value = f and string.format("%s: %.0f / %.0f", f.name, f.amount, cap) or "None" }
      },
      bottlenecks = bottlenecks
    }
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
