-- Engineering Revolution: Domain 9 — Electromagnetism Runtime
-- Projects localized Tesla fields from Magnet Poles (3 T, R=5) and Cryo-Cooled
-- Superconducting Coils (10 T, R=7), superposing cleanly up to 20 T, and drives
-- Magnetic Sorters and Induction Heaters + High-Energy Bending Magnets.

local energy = require("scripts.util.energy")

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
          label = string.format("Need >= 2.0 T EM field (%.1f T)", field)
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
          local speed_mult = 1.0 + 0.5 * field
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
      label = "Need >= 2.0 T EM field (0.0 T)"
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

function M.get_inspector_data(unit_number)
  local em = get_em()

  local pole = em.poles[unit_number]
  if pole and pole.entity and pole.entity.valid then
    local active = (pole.active_tesla or 0) > 0
    local bottlenecks = {}
    if not active then
      if pole.name == "er-magnet-pole" then
        bottlenecks[#bottlenecks + 1] = "Connect to electric grid (500 kW)"
      elseif pole.reason == "no_power" then
        bottlenecks[#bottlenecks + 1] = "Connect to electric grid (100 kW)"
      else
        bottlenecks[#bottlenecks + 1] = "Requires chilled Thermal Coolant (< 0°C) or active Heat Pump cooling"
      end
    end
    local span = pole.radius * 2 + 1
    return {
      title = { "entity-name." .. pole.name },
      domain = "electromagnetism",
      status_text = active
        and string.format("Projecting %.1f T (%dx%d zone)", pole.active_tesla, span, span)
        or (pole.name == "er-superconducting-coil" and "Quenched / Uncooled (0.0 T)" or "Unpowered (0.0 T)"),
      status_level = active and "ok" or "error",
      metrics = {
        { label = "Field Output", value = string.format("%.1f / %.1f T", pole.active_tesla or 0, pole.max_tesla) },
        { label = "Coverage Zone", value = string.format("%dx%d tiles (R=%d)", span, span, pole.radius) },
        { label = "Local Total Field", value = string.format("%.1f T (cap 20.0 T)", M.get_entity_field(pole.entity)) }
      },
      bottlenecks = bottlenecks
    }
  end

  local mach = em.machines[unit_number]
  if mach and mach.entity and mach.entity.valid then
    local field = mach.field_tesla or 0
    local active = field >= MIN_WORK_TESLA
    local bottlenecks = {}
    if not active then
      bottlenecks[#bottlenecks + 1] = "Place an active Magnet Pole (3 T) or Superconducting Coil (10 T) nearby"
    elseif mach.name == "er-magnetic-sorter" and field < SUPER_PROD_TESLA then
      bottlenecks[#bottlenecks + 1] = "Tip: Reach >= 8.0 T (Superconducting Coil) for +30% productivity"
    end
    local metrics = {
      { label = "Local Magnetic Field", value = string.format("%.1f T (min %.1f T)", field, MIN_WORK_TESLA) },
      { label = "Speed Multiplier", value = string.format("%.2fx", mach.speed_mult or 0) }
    }
    if mach.name == "er-magnetic-sorter" then
      metrics[#metrics + 1] = { label = "High-Field Productivity", value = string.format("+%.0f%%", (mach.prod_bonus or 0) * 100) }
    end
    return {
      title = { "entity-name." .. mach.name },
      domain = "electromagnetism",
      status_text = active
        and string.format("Active @ %.1f T (%.2fx%s)", field, mach.speed_mult or 1, (mach.prod_bonus or 0) > 0 and ", +30% prod" or "")
        or string.format("Low EM Field (%.1f / 2.0 T)", field),
      status_level = active and "ok" or "error",
      metrics = metrics,
      bottlenecks = bottlenecks
    }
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
