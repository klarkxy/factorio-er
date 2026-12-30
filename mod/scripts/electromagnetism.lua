-- Engineering Revolution: Domain 9 — Electromagnetism Runtime
-- Projects localized Tesla fields from Magnet Poles (3 T, R=5) and Cryo-Cooled
-- Superconducting Coils (10 T, R=7), superposing cleanly up to 20 T, and drives
-- Magnetic Sorters and Induction Heaters + High-Energy Bending Magnets.

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")
local protection = require("scripts.util.protection")

local M = {}
local bus = nil

local POLE_TESLA       = 3.0
local POLE_RADIUS      = 5   -- 11x11
local COIL_TESLA       = 10.0
local COIL_RADIUS      = 7   -- 15x15
local MAX_FIELD_TESLA  = 20.0
local MIN_WORK_TESLA   = 2.0
local SUPER_PROD_TESLA = 8.0

local POLES = {
  ["er-magnet-pole"]          = { tesla = POLE_TESLA, radius = POLE_RADIUS },
  ["er-superconducting-coil"] = { tesla = COIL_TESLA, radius = COIL_RADIUS }
}

local MACHINES = {
  ["er-magnetic-sorter"]  = true,
  ["er-induction-heater"] = true
}

local function get_em()
  return bus.storage.get().em
end

local function has_stagnant_chilled_fluid(entity)
  local fc = entity.fluids_count or 0
  for i = 1, fc do
    local f = entity.get_fluid(i)
    if f and f.name == "er-thermal-coolant" and (f.amount or 0) > 0.05 and (f.temperature or 15.0) < 0.0 then
      return true
    end
  end
  return false
end

local function has_active_heat_pump_aura(entity)
  local er = bus and bus.storage and bus.storage.get()
  local pumps = er and er.cryogenics and er.cryogenics.pumps
  if not pumps then return false end
  local sidx = entity.surface_index
  local pos = entity.position
  for _, prec in pairs(pumps) do
    if prec.active and prec.entity and prec.entity.valid and prec.surface_index == sidx then
      if math.abs(pos.x - (prec.x or prec.entity.position.x)) <= 5.0
         and math.abs(pos.y - (prec.y or prec.entity.position.y)) <= 5.0 then
        return true
      end
    end
  end
  return false
end

local function is_coil_actively_cooled(entity)
  if not (entity and entity.valid) then return false, "invalid" end

  -- 1. Actively consuming chilled coolant via its cooling recipe (requires real power + flow)
  if entity.status == defines.entity_status.working then
    return true, "coolant_recipe"
  end

  -- Remaining checks strictly require electrical power
  if (entity.energy or 0) <= 0 then
    return false, "no_power"
  end

  -- 2. Active cryogenic aura from a nearby working chilling er-heat-pump (<= 5 tiles, < 0 C)
  if has_active_heat_pump_aura(entity) then
    return true, "cryo_aura"
  end

  -- Fallback to cryogenics.is_entity_cooled ONLY when entity has no stagnant internal chilled fluid
  -- and the cooling source is truly cryogenic (< 0 C, never room-temperature cooling fins!)
  if not has_stagnant_chilled_fluid(entity) then
    local cryo = bus and bus.modules and bus.modules.cryogenics
    if cryo and cryo.is_entity_cooled then
      local ok, cooled, temp_c = pcall(cryo.is_entity_cooled, entity)
      if ok and cooled and (temp_c or 15.0) < 0.0 then
        return true, "cryo_aura"
      end
    end
  end

  return false, "not_cooled"
end

local function evaluate_pole_tesla(rec)
  local ent = rec.entity
  if not (ent and ent.valid) then return 0, "invalid" end
  if rec.name == "er-magnet-pole" then
    if (ent.energy or 0) > 0 then
      return POLE_TESLA, "active"
    end
    return 0, "no_power"
  else -- er-superconducting-coil
    local cooled, reason = is_coil_actively_cooled(ent)
    if cooled then
      return COIL_TESLA, reason
    end
    return 0, reason
  end
end

local function rebuild_field_map(em)
  em.tile_field = {}
  em.sc_tile_field = {}
  local grid = bus.grid
  local sc_active_force = nil

  for unit, rec in pairs(em.poles) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      em.poles[unit] = nil
    else
      local tesla, reason = evaluate_pole_tesla(rec)
      rec.active_tesla = tesla
      rec.reason = reason
      if tesla > 0 then
        local is_sc = (rec.name == "er-superconducting-coil")
        if is_sc then
          sc_active_force = ent.force
        end
        local sidx = ent.surface_index
        local sfield = em.tile_field[sidx]
        if not sfield then
          sfield = {}
          em.tile_field[sidx] = sfield
        end
        local scfield = nil
        if is_sc then
          scfield = em.sc_tile_field[sidx]
          if not scfield then
            scfield = {}
            em.sc_tile_field[sidx] = scfield
          end
        end
        local cx, cy = grid.pos_to_tile(ent.position)
        local r = rec.radius
        for tx = cx - r, cx + r do
          for ty = cy - r, cy + r do
            local k = grid.tile_key(tx, ty)
            local v = (sfield[k] or 0) + tesla
            if v > MAX_FIELD_TESLA then v = MAX_FIELD_TESLA end
            sfield[k] = v
            if scfield then
              local sv = (scfield[k] or 0) + tesla
              if sv > MAX_FIELD_TESLA then sv = MAX_FIELD_TESLA end
              scfield[k] = sv
            end
          end
        end
      end
    end
  end

  em.dirty = false

  -- Notify high-energy module that magnetic rigidity limits may have changed
  local he = bus.storage.get().highenergy
  if he then
    he.dirty = true
  end

  if sc_active_force then
    local ms = bus.modules.milestones
    if ms and ms.trigger then
      ms.trigger(sc_active_force, "first_superconducting_coil")
    end
  end
end

local function update_machines(em)
  for unit, rec in pairs(em.machines) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      em.machines[unit] = nil
    else
      local field = M.get_entity_field(ent)
      rec.field_tesla = field

      if field < MIN_WORK_TESLA then
        ent.disabled_by_script = true
        ent.local_effect = nil
        ent.custom_status = {
          diode = defines.entity_status_diode.red,
          label = { "er-advanced.em-required", string.format("%.1f", field), string.format("%.1f", MIN_WORK_TESLA) }
        }
        rec.speed_mult = 0
        rec.prod_bonus = 0
      else
        ent.disabled_by_script = false
        ent.custom_status = nil

        if rec.name == "er-magnetic-sorter" then
          local speed_mult = field / 3.0
          local speed_bonus = math.max(energy.MIN_SPEED_BONUS, math.min(energy.MAX_SPEED_BONUS, speed_mult - 1.0))
          local prod_bonus = (field >= SUPER_PROD_TESLA) and 0.30 or 0.0
          ent.local_effect = {
            speed = speed_bonus,
            productivity = prod_bonus
          }
          rec.speed_mult = speed_mult
          rec.prod_bonus = prod_bonus
        else -- er-induction-heater
          -- Issue #35 Vacuum Induction Cooling & Power Envelope:
          -- High-intensity superconducting induction (>= 8.0 T -> 5.0x+ melt rate) requires
          -- active cooling (Cooling Fin / Cryo / Blower airflow A >= 0.25), and active melts
          -- under electric brownout (< 85% buffer) accumulate vacuum-loss stress.
          local buf_cap = ent.electric_buffer_size or 0
          local elec_ratio = (buf_cap > 0) and ((ent.energy or 0) / buf_cap) or 1.0
          local pneu = bus.modules and bus.modules.pneumatic
          local air = (pneu and pneu.get_entity_airflow and pneu.get_entity_airflow(ent)) or 0
          local cryo = bus.modules and bus.modules.cryogenics
          local cooled = (cryo and cryo.is_entity_cooled and select(1, cryo.is_entity_cooled(ent))) or false
          local in_inv = ent.get_inventory(defines.inventory.crafter_input)
          local has_charge = ent.is_crafting() or (in_inv and not in_inv.is_empty())

          local deficit = -1.0
          local arg_str = nil
          if has_charge and elec_ratio < 0.85 then
            deficit = math.min(1.0, math.max(0.40, (0.90 - elec_ratio) / 0.50))
            arg_str = string.format("%.0f%% power", elec_ratio * 100.0)
          elseif field >= SUPER_PROD_TESLA and not cooled and air < 0.25 then
            deficit = math.min(1.0, 0.70 + (field - SUPER_PROD_TESLA) / 6.0)
            arg_str = string.format("%.1f T uncooled", field)
          elseif elec_ratio < 0.95 then
            deficit = -0.25
          end

          local _, derate_mult, p_rec = protection.step_unit(ent, {
            deficit = deficit,
            k_up = 1.0 / 15.0,
            k_down = 0.75 / 12.0,
            reason_key = "induction-overload",
            recovery_key = "induction-cool-power",
            reason_arg = arg_str,
            manage_disable = true
          })

          if p_rec and p_rec.tripped then
            ent.local_effect = nil
            rec.speed_mult = 0
            rec.prod_bonus = 0
          else
            local speed_mult = (1.0 + 0.5 * field) * derate_mult
            local speed_bonus = math.max(energy.MIN_SPEED_BONUS, math.min(energy.MAX_SPEED_BONUS, speed_mult - 1.0))
            ent.local_effect = {
              speed = speed_bonus
            }
            rec.speed_mult = speed_mult
            rec.prod_bonus = 0
          end
        end
      end
    end
  end
end

-- ============================================================================
-- Standard Module Lifecycle
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  get_em().dirty = true
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local name = entity.name
  local unit = entity.unit_number
  local em = get_em()

  local pspec = POLES[name]
  if pspec then
    em.poles[unit] = {
      entity = entity,
      name = name,
      max_tesla = pspec.tesla,
      radius = pspec.radius,
      active_tesla = 0,
      reason = "init"
    }
    em.dirty = true
  elseif MACHINES[name] then
    em.machines[unit] = {
      entity = entity,
      name = name,
      field_tesla = 0,
      speed_mult = 0,
      prod_bonus = 0
    }
    entity.disabled_by_script = true
    entity.custom_status = {
      diode = defines.entity_status_diode.red,
      label = { "er-advanced.em-required", "0.0", string.format("%.1f", MIN_WORK_TESLA) }
    }
  end
end

function M.on_removed(_entity, unit_number)
  local em = get_em()
  if em.poles[unit_number] then
    em.poles[unit_number] = nil
    em.dirty = true
  end
  if em.machines[unit_number] then
    em.machines[unit_number] = nil
  end
end

function M.on_rotated(entity, _prev_dir)
  if entity and entity.valid and POLES[entity.name] then
    get_em().dirty = true
  end
end

function M.update(_tick, _dt_ticks)
  local em = get_em()

  -- Detect pole power/cooling transitions and keep diagnostic reason fresh
  if not em.dirty then
    for unit, rec in pairs(em.poles) do
      local ent = rec.entity
      if not (ent and ent.valid) then
        em.poles[unit] = nil
        em.dirty = true
      else
        local tesla, new_reason = evaluate_pole_tesla(rec)
        if new_reason ~= rec.reason then
          rec.reason = new_reason
        end
        if tesla ~= (rec.active_tesla or -1) then
          em.dirty = true
          break
        end
      end
    end
  end

  if em.dirty then
    rebuild_field_map(em)
  end

  update_machines(em)
end

-- ============================================================================
-- Peer APIs, Inspector & Selection Overlay
-- ============================================================================

function M.get_field_at(surface_index, tx, ty)
  local em = get_em()
  local sfield = em.tile_field[surface_index]
  if not sfield then return 0.0 end
  return sfield[bus.grid.tile_key(tx, ty)] or 0.0
end

function M.get_entity_field(entity)
  if not (entity and entity.valid) then return 0.0 end
  local em = get_em()
  local sfield = em.tile_field[entity.surface_index]
  if not sfield then return 0.0 end
  local grid = bus.grid
  local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
  local best = 0.0
  for tx = x1, x2 do
    for ty = y1, y2 do
      local v = sfield[grid.tile_key(tx, ty)]
      if v and v > best then
        best = v
      end
    end
  end
  return best
end

function M.get_superconducting_field_at(surface_index, tx, ty)
  local em = get_em()
  local scfield = em.sc_tile_field and em.sc_tile_field[surface_index]
  if not scfield then return 0.0 end
  return scfield[bus.grid.tile_key(tx, ty)] or 0.0
end

function M.get_entity_superconducting_field(entity)
  if not (entity and entity.valid) then return 0.0 end
  local em = get_em()
  local scfield = em.sc_tile_field and em.sc_tile_field[entity.surface_index]
  if not scfield then return 0.0 end
  local grid = bus.grid
  local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
  local best = 0.0
  for tx = x1, x2 do
    for ty = y1, y2 do
      local v = scfield[grid.tile_key(tx, ty)]
      if v and v > best then
        best = v
      end
    end
  end
  return best
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-advanced")
  local em = get_em()
  local S = defines.entity_status

  local pole = em.poles[unit_number]
  if pole and pole.entity and pole.entity.valid then
    local active = (pole.active_tesla or 0) > 0
    local span = tostring(pole.radius * 2 + 1)
    local bottlenecks = {}
    local status_text
    if active then
      status_text = T("em-live", "Projecting %s T (%sx%s zone)", string.format("%.1f", pole.active_tesla), span, span)
    elseif pole.name == "er-magnet-pole" or pole.reason == "no_power" or pole.entity.status == S.no_power then
      status_text = T("em-off", "Unpowered (0.0 T)")
      bottlenecks[1] = pole.name == "er-magnet-pole"
        and T("em-power-pole", "Connect to electric grid (500 kW)")
        or T("em-power-coil", "Connect to electric grid (100 kW)")
    elseif pole.entity.status == S.full_output then
      status_text = T("em-return", "Coolant output blocked (0.0 T)")
      bottlenecks[1] = T("em-return-hint", "Drain the 15°C coolant or run a heat pump nearby.")
    else
      status_text = T("em-warm", "Quenched / Uncooled (0.0 T)")
      bottlenecks[1] = T("em-cool", "Requires chilled Thermal Coolant (< 0°C) or active Heat Pump cooling")
    end
    return {
      title = { "entity-name." .. pole.name },
      domain = "electromagnetism",
      status_text = status_text,
      status_level = active and "ok" or "error",
      metrics = {
        { label = T("em-field", "Field Output"), value = string.format("%.1f / %.1f T", pole.active_tesla or 0, pole.max_tesla) },
        { label = T("em-zone", "Coverage Zone"), value = T("em-span", "%sx%s tiles (R=%s)", span, span, tostring(pole.radius)) },
        { label = T("em-total", "Local Total Field"), value = T("em-cap", "%s T (cap 20.0 T)", string.format("%.1f", M.get_entity_field(pole.entity))) }
      },
      bottlenecks = bottlenecks
    }
  end

  local mach = em.machines[unit_number]
  if mach and mach.entity and mach.entity.valid then
    local field = mach.field_tesla or 0
    local tesla = string.format("%.1f", field)
    local minimum = string.format("%.1f", MIN_WORK_TESLA)
    local speed = string.format("%.2fx", mach.speed_mult or 0)
    local prod = string.format("+%.0f%%", (mach.prod_bonus or 0) * 100)
    local status = mach.entity.status
    local status_text, level = T("paused", "Paused"), "warn"
    local bottlenecks = {}
    if field < MIN_WORK_TESLA then
      status_text, level = T("em-required", "Low EM Field (%s / %s T)", tesla, minimum), "error"
      bottlenecks[1] = T("em-add", "Place an active Magnet Pole (3 T) or Superconducting Coil (10 T) nearby")
    elseif status == S.full_output then
      status_text = T("output-full", "Output full")
      bottlenecks[1] = T("unload-output", "Remove products from the output.")
    elseif status == S.no_power or status == S.low_power then
      status_text = status == S.no_power and T("no-power", "No Power") or T("low-power", "Low Power")
      level = "error"
    elseif status == S.no_recipe then
      status_text = T("select-recipe", "Select recipe")
    elseif status == S.no_ingredients or status == S.item_ingredient_shortage then
      status_text = T("item-shortage", "Missing ingredients")
    elseif status == S.recipe_not_researched then
      status_text = T("recipe-locked", "Recipe not researched")
    elseif status == S.disabled_by_control_behavior then
      status_text = T("circuit-off", "Disabled by circuit")
    elseif status == S.working then
      level = "ok"
      status_text = (mach.prod_bonus or 0) > 0
        and T("em-boosted", "Active @ %s T (%s, %s prod)", tesla, speed, prod)
        or T("em-working", "Active @ %s T (%s)", tesla, speed)
      if mach.name == "er-magnetic-sorter" and field < SUPER_PROD_TESLA then
        bottlenecks[1] = T("em-bonus", "Tip: Reach >= 8.0 T (Superconducting Coil) for +30% productivity")
      end
    end
    local metrics = {
      { label = T("em-local", "Local Magnetic Field"), value = T("em-threshold", "%s T (min %s T)", tesla, minimum) },
      { label = T("multiplier", "Speed Multiplier"), value = speed }
    }
    if mach.name == "er-magnetic-sorter" then
      metrics[#metrics + 1] = { label = T("em-productivity", "High-Field Productivity"), value = prod }
    end
    return protection.augment_inspector_data(unit_number, {
      title = { "entity-name." .. mach.name },
      domain = "electromagnetism",
      status_text = status_text,
      status_level = level,
      metrics = metrics,
      bottlenecks = bottlenecks
    }, localised)
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  local spec = POLES[entity.name]
  if not spec then return nil end
  local cx, cy = bus.grid.pos_to_tile(entity.position)
  local r = spec.radius
  local color = (entity.name == "er-superconducting-coil")
    and { r = 0.30, g = 0.88, b = 1.00, a = 0.45 }
    or  { r = 0.52, g = 0.45, b = 1.00, a = 0.40 }
  return {
    {
      type = "rectangle",
      left_top = { x = cx - r, y = cy - r },
      right_bottom = { x = cx + r + 1, y = cy + r + 1 },
      color = color,
      width = 2.0,
      filled = false
    }
  }
end

return M
