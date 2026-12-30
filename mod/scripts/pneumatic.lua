-- Engineering Revolution: Pneumatic Airflow Simulation
-- Entities: er-blower (RPM-driven 2x6 cone), er-electric-fan (250kW 2x8 cone),
--           er-air-duct (1x1 chained conduit up to 16 tiles, 4% decay/tile),
--           er-cooling-fin (tracked for thermal dissipation).

local energy = require("scripts.util.energy")

local M = {}

local bus = nil

local NORTH = defines.direction.north
local EAST  = defines.direction.east
local SOUTH = defines.direction.south
local WEST  = defines.direction.west

local BLOWER_RANGE = 6
local BLOWER_MAX_STRENGTH = 2.0

local FAN_RANGE = 8
local FAN_STRENGTH = 1.5
local FAN_MIN_ENERGY_J = 100.0

local DUCT_MAX_CHAIN = 16
local DUCT_DECAY_PER_TILE = 0.96 -- 4% attenuation per duct tile
local DUCT_EXIT_JET_RANGE = 4

local MAX_TOTAL_AIRFLOW = 2.5

-- ============================================================================
-- Helpers
-- ============================================================================

local function get_pneu()
  return bus.storage.get().pneumatic
end

-- Compute the 2 front-edge origin tiles of a 2x2 blower/fan facing `dir`
local function get_outlet_origins(entity)
  local grid = bus.grid
  local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
  local dir = grid.snap_cardinal(entity.direction)
  if dir == NORTH then
    return { { x = x1, y = y1 }, { x = x2, y = y1 } }, dir
  elseif dir == SOUTH then
    return { { x = x1, y = y2 }, { x = x2, y = y2 } }, dir
  elseif dir == EAST then
    return { { x = x2, y = y1 }, { x = x2, y = y2 } }, dir
  else -- WEST
    return { { x = x1, y = y1 }, { x = x1, y = y2 } }, dir
  end
end

-- Build fast lookup of valid ducts by [surface_index][tile_key] -> duct_record
-- When read_only is true (selection overlay preview), never mutates pneu.ducts or last_strength!
local function build_duct_index(ducts, read_only)
  local grid = bus.grid
  local index = {}
  for unit, rec in pairs(ducts) do
    local ent = rec.entity
    if ent and ent.valid then
      local sidx = ent.surface_index
      local sidx_map = index[sidx]
      if not sidx_map then
        sidx_map = {}
        index[sidx] = sidx_map
      end
      local tx, ty = grid.pos_to_tile(ent.position)
      sidx_map[grid.tile_key(tx, ty)] = {
        unit = unit,
        entity = ent,
        dir = grid.snap_cardinal(ent.direction),
        tx = tx,
        ty = ty
      }
      if not read_only then
        rec.last_strength = 0
      end
    elseif not read_only then
      ducts[unit] = nil
    end
  end
  return index
end

-- Trace a single airflow ray from (start_tx, start_ty) in direction `dir` for `range` tiles,
-- entering and chaining cleanly through any `er-air-duct` tiles encountered.
local function trace_airflow_ray(sidx, start_tx, start_ty, dir, range, strength, duct_smap, out_tiles, visited_ducts, read_only)
  local grid = bus.grid
  local tx, ty = start_tx, start_ty
  local cur_dir = dir
  local cur_str = strength
  local duct_steps = 0

  local function emit_tile(x, y, s, d, is_duct)
    out_tiles[#out_tiles + 1] = {
      tx = x,
      ty = y,
      strength = s,
      dir = d,
      is_duct = is_duct
    }
  end

  local steps_left = range
  local in_duct = false

  while steps_left > 0 and cur_str > 1e-6 do
    tx, ty = grid.step_tile(tx, ty, cur_dir, 1)
    local tk = grid.tile_key(tx, ty)
    local duct = duct_smap and duct_smap[tk] or nil

    if duct then
      -- Accept airflow entering from rear or sides (reject strictly head-on reverse flow)
      if cur_dir ~= grid.opposite(duct.dir) and not visited_ducts[tk] and duct_steps < DUCT_MAX_CHAIN then
        visited_ducts[tk] = true
        duct_steps = duct_steps + 1
        cur_dir = duct.dir
        cur_str = cur_str * DUCT_DECAY_PER_TILE
        in_duct = true
        steps_left = DUCT_MAX_CHAIN - duct_steps + 1
        emit_tile(tx, ty, cur_str, cur_dir, true)
        -- Update duct telemetry only during live simulation step
        if not read_only then
          local pneu = get_pneu()
          local drec = pneu.ducts[duct.unit]
          if drec and cur_str > (drec.last_strength or 0) then
            drec.last_strength = cur_str
          end
        end
      else
        -- Blocked by reverse/visited/maxed duct
        break
      end
    else
      if in_duct then
        -- Exited duct chain: project clean exit jet of DUCT_EXIT_JET_RANGE tiles!
        in_duct = false
        steps_left = DUCT_EXIT_JET_RANGE
      end
      emit_tile(tx, ty, cur_str, cur_dir, false)
      steps_left = steps_left - 1
    end
  end
end

local function compute_emitter_tiles(entity, strength, range, duct_smap, read_only)
  local origins, dir = get_outlet_origins(entity)
  local sidx = entity.surface_index
  local tiles = {}
  for i = 1, #origins do
    local o = origins[i]
    local visited_ducts = {}
    trace_airflow_ray(sidx, o.x, o.y, dir, range, strength, duct_smap, tiles, visited_ducts, read_only)
  end
  return tiles
end

-- ============================================================================
-- Simulation Step
-- ============================================================================

function M.update(tick, dt_ticks)
  local pneu = get_pneu()
  local grid = bus.grid
  local mechanical = bus.modules.mechanical

  local duct_index = build_duct_index(pneu.ducts)
  local tile_airflow = {}

  -- Deterministic blower iteration
  local blower_units = {}
  for unit in pairs(pneu.blowers) do
    blower_units[#blower_units + 1] = unit
  end
  table.sort(blower_units)

  for i = 1, #blower_units do
    local unit = blower_units[i]
    local rec = pneu.blowers[unit]
    local ent = rec and rec.entity
    if ent and ent.valid then
      local strength = 0
      local range = BLOWER_RANGE

      if rec.name == "er-blower" then
        local rpm = mechanical and mechanical.get_machine_rpm(unit) or 0
        rec.last_rpm = rpm
        if rpm > 0 then
          strength = math.min(BLOWER_MAX_STRENGTH, rpm / energy.BASE_RPM)
        end
        range = BLOWER_RANGE
      elseif rec.name == "er-electric-fan" then
        local powered = (not ent.disabled_by_control_behavior) and ((ent.energy or 0) >= FAN_MIN_ENERGY_J)
        rec.last_powered = powered
        if powered then
          strength = FAN_STRENGTH
        end
        range = FAN_RANGE
      end

      rec.last_strength = strength

      if strength > 0 then
        local sidx = ent.surface_index
        local stiles = tile_airflow[sidx]
        if not stiles then
          stiles = {}
          tile_airflow[sidx] = stiles
        end
        local emitted = compute_emitter_tiles(ent, strength, range, duct_index[sidx])
        -- Within a single emitter, deduplicate tiles by max strength so 2 rays don't double-count
        local per_emitter = {}
        for j = 1, #emitted do
          local t = emitted[j]
          local tk = grid.tile_key(t.tx, t.ty)
          local prev = per_emitter[tk]
          if (not prev) or t.strength > prev.strength then
            per_emitter[tk] = t
          end
        end
        -- Across multiple blowers, airflow sums up to MAX_TOTAL_AIRFLOW (2.5)
        for tk, t in pairs(per_emitter) do
          local cur = stiles[tk]
          if cur then
            cur.strength = math.min(MAX_TOTAL_AIRFLOW, cur.strength + t.strength)
          else
            stiles[tk] = {
              strength = math.min(MAX_TOTAL_AIRFLOW, t.strength),
              dir = t.dir
            }
          end
        end
      end
    else
      pneu.blowers[unit] = nil
    end
  end

  pneu.tile_airflow = tile_airflow
  pneu.dirty = false
end

-- ============================================================================
-- Lifecycle Hooks
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  get_pneu().dirty = true
end

function M.on_configuration_changed()
  get_pneu().dirty = true
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local pneu = get_pneu()
  local unit = entity.unit_number
  local name = entity.name

  if name == "er-blower" or name == "er-electric-fan" then
    pneu.blowers[unit] = {
      entity = entity,
      name = name,
      last_rpm = 0,
      last_powered = false,
      last_strength = 0
    }
    pneu.dirty = true
  elseif name == "er-air-duct" then
    pneu.ducts[unit] = {
      entity = entity,
      name = name,
      last_strength = 0
    }
    pneu.dirty = true
  elseif name == "er-cooling-fin" then
    pneu.fins[unit] = {
      entity = entity,
      name = name,
      last_dissipation_w = 0
    }
  end
end

function M.on_removed(entity, unit_number)
  local pneu = get_pneu()
  if pneu.blowers[unit_number] then
    pneu.blowers[unit_number] = nil
    pneu.dirty = true
  end
  if pneu.ducts[unit_number] then
    pneu.ducts[unit_number] = nil
    pneu.dirty = true
  end
  if pneu.fins[unit_number] then
    pneu.fins[unit_number] = nil
  end
end

function M.on_rotated(entity, prev_direction)
  if not (entity and entity.valid) then return end
  local name = entity.name
  if name == "er-blower" or name == "er-electric-fan" or name == "er-air-duct" then
    get_pneu().dirty = true
  end
end

-- ============================================================================
-- Cross-System Peer APIs (docs/ARCHITECTURE.md §3.4)
-- ============================================================================

function M.get_airflow_at(surface_index, tx, ty)
  local pneu = get_pneu()
  local stiles = pneu.tile_airflow[surface_index]
  if not stiles then return 0, nil end
  local entry = stiles[bus.grid.tile_key(tx, ty)]
  if not entry then return 0, nil end
  return entry.strength or 0, entry.dir
end

function M.get_entity_airflow(entity)
  if not (entity and entity.valid) then return 0 end
  local pneu = get_pneu()
  local stiles = pneu.tile_airflow[entity.surface_index]
  if not stiles then return 0 end
  local grid = bus.grid
  local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
  local max_str = 0
  for tx = x1, x2 do
    for ty = y1, y2 do
      local entry = stiles[grid.tile_key(tx, ty)]
      if entry and entry.strength > max_str then
        max_str = entry.strength
      end
    end
  end
  return math.min(MAX_TOTAL_AIRFLOW, max_str)
end

-- ============================================================================
-- GUI Inspector & Selection Overlays
-- ============================================================================

function M.get_inspector_data(unit_number)
  local pneu = get_pneu()

  local brec = pneu.blowers[unit_number]
  if brec and brec.entity and brec.entity.valid then
    local str = brec.last_strength or 0
    if brec.name == "er-blower" then
      local mechanical = bus.modules.mechanical
      local rpm = brec.last_rpm or (mechanical and mechanical.get_machine_rpm(unit_number) or 0)
      local net = mechanical and mechanical.get_network_info(unit_number) or nil
      local bottlenecks = {}
      if rpm <= 0 then
        bottlenecks[#bottlenecks + 1] = "No mechanical RPM. Connect a shaft to East, West, or South side."
      end
      return {
        title = { "entity-name.er-blower" },
        domain = "pneumatic",
        status_text = str > 0 and string.format("Blowing (A = %.2f)", str) or "Stalled (0 RPM)",
        status_level = str > 0 and "ok" or "error",
        metrics = {
          { label = "Shaft Network", value = net and ("#" .. tostring(net.id)) or "Disconnected" },
          { label = "Input RPM", value = energy.format_rpm(rpm) },
          { label = "Airflow Strength", value = string.format("%.2f (max 2.00)", str) },
          { label = "Cone Coverage", value = "2 × 6 tiles (+ Air Ducts)" }
        },
        bottlenecks = (#bottlenecks > 0) and bottlenecks or nil
      }
    else
      local powered = brec.last_powered == true
      local bottlenecks = {}
      if not powered then
        bottlenecks[#bottlenecks + 1] = "Insufficient electric power (requires 250 kW)."
      end
      return {
        title = { "entity-name.er-electric-fan" },
        domain = "pneumatic",
        status_text = powered and string.format("Blowing (A = %.2f)", str) or "No Power",
        status_level = powered and "ok" or "error",
        metrics = {
          { label = "Power Draw", value = powered and "250 kW" or "0 W" },
          { label = "Airflow Strength", value = string.format("%.2f", str) },
          { label = "Cone Coverage", value = "2 × 8 tiles (+ Air Ducts)" }
        },
        bottlenecks = (#bottlenecks > 0) and bottlenecks or nil
      }
    end
  end

  local drec = pneu.ducts[unit_number]
  if drec and drec.entity and drec.entity.valid then
    local ent = drec.entity
    local tx, ty = bus.grid.pos_to_tile(ent.position)
    local merged_str = M.get_airflow_at(ent.surface_index, tx, ty)
    local str = (merged_str > 0) and merged_str or (drec.last_strength or 0)
    return {
      title = { "entity-name.er-air-duct" },
      domain = "pneumatic",
      status_text = str > 0 and string.format("Channeling (A = %.2f)", str) or "No Airflow",
      status_level = str > 0 and "ok" or "warn",
      metrics = {
        { label = "Local Airflow", value = string.format("%.2f", str) },
        { label = "Attenuation", value = "4% per tile (max 16 tiles)" }
      }
    }
  end

  local frec = pneu.fins[unit_number]
  if frec and frec.entity and frec.entity.valid then
    local ent = frec.entity
    local temp = ent.temperature or 15
    local air = M.get_entity_airflow(ent)
    local diss_w = frec.last_dissipation_w
    if diss_w == nil then
      diss_w = (temp > 60) and (400000 * (1.0 + 2.5 * air)) or 0
    end
    return {
      title = { "entity-name.er-cooling-fin" },
      domain = "pneumatic",
      status_text = diss_w > 0 and string.format("Cooling (%s)", energy.format_watts(diss_w)) or "Ambient (< 60 °C)",
      status_level = "ok",
      metrics = {
        { label = "Temperature", value = energy.format_temp(temp) },
        { label = "Airflow Boost", value = string.format("A = %.2f (%.2fx)", air, 1.0 + 2.5 * air) },
        { label = "Heat Rejection", value = energy.format_watts(diss_w) }
      }
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid and entity.unit_number) then return nil end
  local name = entity.name
  if name ~= "er-blower" and name ~= "er-electric-fan" and name ~= "er-air-duct" then
    return nil
  end

  local pneu = get_pneu()
  local grid = bus.grid
  local duct_index = build_duct_index(pneu.ducts, true)
  local sidx = entity.surface_index
  local tiles = {}

  if name == "er-blower" or name == "er-electric-fan" then
    local rec = pneu.blowers[entity.unit_number]
    local live_str = rec and rec.last_strength or 0
    local preview_str = (live_str > 0) and live_str or ((name == "er-electric-fan") and FAN_STRENGTH or 1.0)
    local range = (name == "er-electric-fan") and FAN_RANGE or BLOWER_RANGE
    tiles = compute_emitter_tiles(entity, preview_str, range, duct_index[sidx], true)
  else
    local tx, ty = grid.pos_to_tile(entity.position)
    local dir = grid.snap_cardinal(entity.direction)
    local visited = { [grid.tile_key(tx, ty)] = true }
    trace_airflow_ray(sidx, tx, ty, dir, DUCT_EXIT_JET_RANGE, 1.0, duct_index[sidx], tiles, visited, true)
  end

  local primitives = {}
  local seen = {}
  for i = 1, #tiles do
    local t = tiles[i]
    local tk = grid.tile_key(t.tx, t.ty)
    if not seen[tk] then
      seen[tk] = true
      local alpha = math.min(0.45, 0.14 + 0.16 * t.strength)
      local color = t.is_duct
        and { r = 0.40, g = 0.90, b = 1.00, a = alpha + 0.12 }
        or  { r = 0.55, g = 0.85, b = 0.98, a = alpha }
      primitives[#primitives + 1] = {
        type = "rectangle",
        left_top = { t.tx + 0.08, t.ty + 0.08 },
        right_bottom = { t.tx + 0.92, t.ty + 0.92 },
        color = color,
        filled = true
      }
      local v = grid.dir_vector(t.dir)
      local cx = t.tx + 0.5
      local cy = t.ty + 0.5
      primitives[#primitives + 1] = {
        type = "line",
        from = { cx - v.x * 0.28, cy - v.y * 0.28 },
        to = { cx + v.x * 0.28, cy + v.y * 0.28 },
        color = { r = 0.85, g = 0.97, b = 1.00, a = 0.85 },
        width = 2
      }
    end
  end

  return primitives
end

return M
