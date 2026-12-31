-- Launch complex inspection is kept separate from the legacy joint trial.
local inspect = require("scripts.util.inspector")
local links = require("scripts.util.launch_links")
local quality_hopper = require("scripts.quality_hopper")

-- A conditioning tower can hold the same coolant at two temperatures.
-- Returning warm liquid is not available to the inlet of the next batch.
local function usable_fluid(entity, ing)
  local total, rejected = 0, nil
  for i = 1, entity.fluids_count do
    local box = entity.get_fluid_box_prototype(i)
    if box and box.production_type ~= "output" then
      local liquid = entity.get_fluid(i)
      if liquid and liquid.name == ing.name then
        local temp = liquid.temperature
        if (ing.maximum_temperature and temp > ing.maximum_temperature)
            or (ing.minimum_temperature and temp < ing.minimum_temperature) then
          rejected = temp
        else
          total = total + liquid.amount
        end
      end
    end
  end
  return total, rejected
end

-- Only inspect the selected producer. A recipe alone does not mean that a
-- tower is pumping, or that a bay is receiving everything it needs.
local function producer_status(entity, T, localised, is_tower)
  local recipe, quality = entity.get_recipe()
  local status, S = entity.status, defines.entity_status
  if not recipe then
    local hint = is_tower and T("umb-hint-recipe", "Select standard or cryogenic conditioning.")
      or T("bay-hint-recipe", "Select stage or payload assembly.")
    return "warn", T("select-recipe", "Select a recipe"), {hint}
  end
  if not links.powered(entity) or status == S.no_power then
    return "error", T("no-power", "No power"), {}
  end
  if links.held(entity) then return "warn", T("circuit-off", "Disabled by circuit"), {} end
  if status == S.low_power then return "warn", T("low-power", "Low power"), {} end
  if status == S.recipe_not_researched then return "warn", T("recipe-locked", "Recipe not researched"), {} end
  if status == S.full_output or status == S.fluid_production_overload then
    return "warn", T("output-full", "Output full"), {T("unload-output", "Remove products from the output.")}
  end
  if status == S.working then
    local active = is_tower and T("umb-status-active", "Conditioning rocket propellant")
      or T("bay-status-active", "Fabricating aerospace hardware")
    return "ok", active, {}
  end
  local temperature_fault = status == S.input_fluid_too_hot or status == S.input_fluid_too_cold
  if temperature_fault or status == S.item_ingredient_shortage or status == S.fluid_ingredient_shortage
    or status == S.no_ingredients or status == S.no_input_fluid then
    local input = entity.get_inventory(defines.inventory.crafter_input)
    local missing, staged = {}, {}
    local hopper = not is_tower and quality_hopper.get_hopper_state(entity.unit_number)
    for _, stack in ipairs(hopper and hopper.items or {}) do
      staged[stack.name] = (staged[stack.name] or 0) + stack.count
    end
    local fluid = status == S.fluid_ingredient_shortage or status == S.no_input_fluid
    for _, ing in pairs(recipe.ingredients) do
      local is_fluid = ing.type == "fluid"
      local count, rejected
      if is_fluid then
        count, rejected = usable_fluid(entity, ing)
      else
        count = input.get_item_count{name=ing.name, quality=quality} + (staged[ing.name] or 0)
      end
      if count < ing.amount then
        local proto = (is_fluid and prototypes.fluid or prototypes.item)[ing.name]
        local label = localised and proto.localised_name or ing.name
        local amount = string.format("%g / %g", count, ing.amount)
        if rejected then
          local too_hot = ing.maximum_temperature and rejected > ing.maximum_temperature
          local limit = too_hot and ing.maximum_temperature or ing.minimum_temperature
          missing[#missing + 1] = T("inlet-temperature", "%s inlet %s °C. Needs %s °C.",
            label, string.format("%g", rejected), (too_hot and "≤ " or "≥ ") .. string.format("%g", limit))
        else
          missing[#missing + 1] = T("supply-gap", "%s %s", label, amount)
        end
      end
    end
    local reason = temperature_fault and T("inlet-fault", "Check inlet temperature")
      or fluid and T("fluid-shortage", "Missing input fluid") or T("item-shortage", "Missing ingredients")
    return "warn", reason, missing
  end
  return "warn", T("idle", "Idle"), {}
end

return function(eg, unit_number, localised)
  local T = inspect.translator(localised, "er-advanced")

  -- 1. Modular Heavy Launch Pad (9x9 rocket-silo)
  local prec = eg.pads[unit_number]
  if prec and prec.entity and prec.entity.valid then
    links.refresh(eg, prec)
    local state = prec.last_state
    local pad = prec.entity
    local frec = eg.launches_by_force[pad.force.name] or {}
    local parts = pad.rocket_parts or 0
    local req = pad.prototype.rocket_parts_required or 20
    local prop = pad.get_fluid_count("er-conditioned-propellant")
    local cargo_inv = pad.get_inventory(defines.inventory.rocket_silo_rocket)
    local has_payload = cargo_inv and (not cargo_inv.is_empty()) or false

    local status_level = "ok"
    local status_text
    local bottlenecks = {}

    if prec.arm_state == "no_station" then
      status_level = "error"
      status_text = T("pad-status-no-station", "Unarmed — No Launch Control Center within 24 tiles")
      bottlenecks[1] = T("pad-hint-no-station", "Build and power a Launch Control & Telemetry Center within 24 tiles to arm launch readiness.")
    elseif prec.arm_state == "station_unpowered" then
      status_level = "error"
      status_text = T("pad-status-station-unpowered", "Unarmed — Launch Control Center has no electric power")
      bottlenecks[1] = T("pad-hint-station-unpowered", "Supply 500 kW electric power to the nearby Launch Control & Telemetry Center.")
    elseif prec.arm_state == "station_circuit_hold" then
      status_level = "warn"
      status_text = T("pad-status-circuit-hold", "Launch Hold — Disabled by circuit at Launch Control Center")
      bottlenecks[1] = T("pad-hint-circuit-hold", "Clear the circuit hold condition on the Launch Control & Telemetry Center to resume countdown.")
    elseif state == "pad_hold" then
      status_level = "warn"
      status_text = T("circuit-off", "Disabled by circuit")
      bottlenecks[1] = T("pad-hint-local-hold", "Check the circuit condition on this pad.")
    elseif state == "no_power" then
      status_level = "error"
      status_text = T("no-power", "No power")
      bottlenecks[1] = T("pad-hint-power", "Connect the Launch Pad to the electric grid (1.2 MW integration / 4.0 MW launch).")
    elseif state == "preparing" then
      status_text = localised and {"entity-status.preparing-rocket-for-launch"} or "Preparing rocket for launch"
    elseif state == "launching" then
      status_text = localised and {"entity-status.launching-rocket"} or "Launching rocket"
    elseif state == "ready" then
      status_level = "ok"
      if has_payload then
        status_text = T("pad-status-launching", "Assembly complete · cargo loaded")
      else
        status_text = T("pad-status-ready", "Assembly complete · awaiting cargo")
        bottlenecks[1] = T("pad-hint-payload", "Load a telemetry payload and check launch settings. With Space Age, load cargo for a platform delivery.")
      end
    elseif state == "no_propellant" then
      status_level = "warn"
      status_text = T("pad-status-no-propellant", "Armed — Waiting for Conditioned Rocket Propellant")
      bottlenecks[1] = T("pad-hint-propellant", "Pipe Conditioned Rocket Propellant from a Propellant Umbilical Tower into the South, West or East flange.")
    elseif state == "no_stages" then
      status_level = "warn"
      status_text = T("pad-status-no-stages", "Armed — Waiting for Modular Rocket Stages")
      bottlenecks[1] = T("pad-hint-stages", "Feed Modular Rocket Stages from a Rocket Stage Assembly Bay.")
    else
      status_level = "ok"
      status_text = T("pad-status-integrating", "Armed — Integrating rocket stages (%s / %s)", tostring(parts), tostring(req))
    end

    -- The engine may already be assembling the next rocket behind this one.
    local active_vehicle = state == "preparing" or state == "ready" or state == "launching"
    local link_val = prec.linked_station_dist
      and T("pad-link-dist", "%.1f / 24 tiles", string.format("%.1f", prec.linked_station_dist))
      or T("pad-link-none", "None (max 24 tiles)")

    local metrics = {
      { label = T("pad-metric-control", "Launch Control Link"), value = link_val },
      { label = T("pad-metric-stages", "Stage Integration"), value = string.format("%d / %d", active_vehicle and req or parts, req) },
      { label = T("pad-metric-propellant", "Conditioned Propellant"), value = string.format("%.0f / 2000", prop) },
      { label = T("pad-metric-launches", "Rockets Launched"), value = tostring(frec.launches or 0) },
      { label = T("trial-victory", "Ground Victory"), value = frec.victory and T("trial-won-yes", "Yes") or T("trial-won-no", "No") }
    }
    return {
      title = { "entity-name.er-launch-pad" },
      domain = "endgame",
      status_text = status_text,
      status_level = status_level,
      metrics = metrics,
      bottlenecks = bottlenecks
    }
  end

  -- 2. Launch Control & Telemetry Center (3x3)
  local srec = eg.control_stations[unit_number]
  if srec and srec.entity and srec.entity.valid then
    links.station_counts(eg, srec)
    local st = srec.entity
    local frec = eg.launches_by_force[st.force.name] or {}
    local powered = links.powered(st)
    local c_disabled = links.held(st)
    local status_level, status_text
    local bottlenecks = {}
    if not powered then
      status_level = "error"
      status_text = T("no-power", "No power")
      bottlenecks[1] = T("pad-hint-station-unpowered", "Supply 500 kW electric power to arm nearby Launch Pads.")
    elseif c_disabled then
      status_level = "warn"
      status_text = T("circuit-off", "Disabled by circuit")
      bottlenecks[1] = T("pad-hint-circuit-hold", "Circuit hold active — linked Launch Pads are safely paused.")
    elseif (srec.armed_pads or 0) > 0 then
      status_level = "ok"
      status_text = T("ctrl-status-arming", "Telemetry Lock — Arming %s Launch Pad(s)", tostring(srec.armed_pads))
    elseif srec.pads_in_range > 0 then
      status_level = "ok"
      status_text = T("ctrl-status-backup", "Backup for %s pad(s)", tostring(srec.pads_in_range))
    else
      status_level = "warn"
      status_text = T("ctrl-status-standby", "Standby — No Launch Pad within 24 tiles")
      bottlenecks[1] = T("ctrl-hint-place-pad", "Place a Modular Heavy Launch Pad within 24 tiles of this telemetry center.")
    end
    return {
      title = { "entity-name.er-launch-control-station" },
      domain = "endgame",
      status_text = status_text,
      status_level = status_level,
      metrics = {
        { label = T("ctrl-metric-pads", "Armed Launch Pads (24 tiles)"), value = string.format("%d / %d", srec.armed_pads or 0, srec.pads_in_range or 0) },
        { label = T("ctrl-metric-telemetry", "Orbital Downlinks Received"), value = tostring(srec.telemetry_received or 0) },
        { label = T("pad-metric-launches", "Rockets Launched"), value = tostring(frec.launches or 0) }
      },
      bottlenecks = bottlenecks
    }
  end

  -- 3. Propellant Umbilical Tower (3x3)
  local urec = eg.umbilicals[unit_number]
  if urec and urec.entity and urec.entity.valid then
    local umb = urec.entity
    local out_prop = umb.get_fluid_count("er-conditioned-propellant")
    local status_level, status_text, bottlenecks = producer_status(umb, T, localised, true)
    return {
      title = { "entity-name.er-propellant-umbilical" },
      domain = "endgame",
      status_text = status_text,
      status_level = status_level,
      metrics = {
        { label = T("pad-metric-propellant", "Conditioned Propellant"), value = string.format("%.0f / 1000", out_prop) },
        { label = T("umb-metric-batches", "Batches Conditioned"), value = tostring(umb.products_finished or 0) }
      },
      bottlenecks = bottlenecks
    }
  end

  -- 4. Rocket Stage Assembly Bay (5x5)
  local brec = eg.bays[unit_number]
  if brec and brec.entity and brec.entity.valid then
    local bay = brec.entity
    local lube = bay.get_fluid_count("lubricant")
    local status_level, status_text, bottlenecks = producer_status(bay, T, localised, false)
    return {
      title = { "entity-name.er-rocket-assembly-bay" },
      domain = "endgame",
      status_text = status_text,
      status_level = status_level,
      metrics = {
        { label = T("bay-metric-lube", "Hydraulic Lubricant"), value = string.format("%.0f / 1000", lube) },
        { label = T("bay-metric-built", "Assemblies Completed"), value = tostring(bay.products_finished or 0) }
      },
      bottlenecks = bottlenecks
    }
  end

  return nil
end
