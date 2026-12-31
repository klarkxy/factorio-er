-- Engineering Revolution / Factorio: Megastructures — 4-Way Open Airflow Solver
-- Confirmed Design Contract (Issue #22 / master_design_spec.md §5.2):
--   - Strictly 4-way cardinal open-space propagation (N/E/S/W).
--   - er-air-duct piped channeling is RETIRED; airflow never travels in pipes and never carries temperature.
--   - er-blower: 2 wide x 6 range, A0 = 1.0 * min(2.0, rpm / 60) * m_mod
--   - er-electric-fan: 2 wide x 8 range (250 kW), A0 = 1.4 * elec_ratio * m_mod
--   - Distance & Occlusion equation at step d in [1, D_max]:
--       A(d) = A0 * (0.90)^(d - 1) * prod_{j=1}^{d-1} tau_occ(j)
--     where tau_occ:
--       * 1.00 for empty tiles & low-profile lines (belts, pipes, shafts, heat-pipes, rails, inserters, poles, combinators)
--       * 0.55 for porous airflow receivers (cooling fins, fireboxes, chambers, furnaces/smelters, cooling towers, windmills, etc.)
--       * 0.00 for opaque solid buildings / chests / walls / cliffs (ray terminates; removing blocker restores flow!)
--   - Windwheel coupling conservation:
--       sum_{windmills} P_wind_gain <= 0.525 * P_blower_in (eta_blower 0.75 * eta_wind 0.70 = 0.525 < 1.0, zero perpetual motion!)

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")

local M = {}

local bus = nil

local NORTH = defines.direction.north
local EAST  = defines.direction.east
local SOUTH = defines.direction.south
local WEST  = defines.direction.west

local BLOWER_RANGE = 6
local BLOWER_MAX_STRENGTH = 2.0

local FAN_RANGE = 8
local FAN_BASE_STRENGTH = 1.4
local FAN_RATED_ELEC_W = 250000.0
local FAN_FULL_INTERVAL_J = 62500.0 -- 250 kW * 0.25 s (15 ticks)

local STEP_DECAY = 0.90
local POROUS_TAU = 0.55
local MAX_TOTAL_AIRFLOW = 2.5

-- Non-physical / transient / ground entities that never occlude open air
local IGNORED_TYPES = {
  ["entity-ghost"] = true,
  ["tile-ghost"] = true,
  ["character"] = true,
  ["character-corpse"] = true,
  ["corpse"] = true,
  ["item-entity"] = true,
  ["item-on-ground"] = true,
  ["item-request-proxy"] = true,
  ["deconstructible-tile-proxy"] = true,
  ["resource"] = true,
  ["decorative"] = true,
  ["explosion"] = true,
  ["fire"] = true,
  ["stream"] = true,
  ["projectile"] = true,
  ["beam"] = true,
  ["sticker"] = true,
  ["particle-source"] = true,
  ["smoke-with-trigger"] = true,
  ["speech-bubble"] = true,
  ["highlight-box"] = true,
  ["arrow"] = true,
  ["flying-text"] = true,
  ["unit"] = true,
  ["spider-unit"] = true,
  ["construction-robot"] = true,
  ["logistic-robot"] = true,
  ["combat-robot"] = true,
  ["car"] = true,
  ["spider-vehicle"] = true,
  ["locomotive"] = true,
  ["cargo-wagon"] = true,
  ["fluid-wagon"] = true,
  ["artillery-wagon"] = true
}

-- Porous airflow receivers: receive incoming A(d) and attenuate downstream column by 0.55
local POROUS_NAMES = {
  ["er-cooling-fin"] = true,
  ["er-firebox"] = true,
  ["er-combustion-chamber"] = true,
  ["stone-furnace"] = true,
  ["steel-furnace"] = true,
  ["er-basic-smelter"] = true,
  ["er-central-smelter"] = true,
  ["er-blast-furnace"] = true,
  ["er-cooling-tower"] = true,
  ["er-windmill"] = true,
  ["er-large-windmill"] = true,
  ["er-combustion-engine"] = true,
  ["er-bioreactor"] = true,
  ["er-cryo-air-separator"] = true,
  ["er-optical-processor"] = true,
  ["er-induction-heater"] = true,
  ["er-particle-target"] = true,
  ["flamethrower-turret"] = true,
  ["er-steam-turret"] = true
}

local WINDMILL_NAMES = {
  ["er-windmill"] = true,
  ["er-large-windmill"] = true
}

-- Explicit low-profile ER entities (1.0 pass-through)
local LOW_PROFILE_NAMES = {
  ["er-shaft"] = true,
  ["er-shaft-corner"] = true,
  ["er-shaft-junction"] = true,
  ["er-power-splitter"] = true,
  ["er-underground-shaft"] = true,
  ["er-gearbox"] = true,
  ["er-clutch"] = true,
  ["er-heat-pipe"] = true,
  ["er-underground-heat-pipe"] = true,
  ["er-optical-mirror"] = true,
  ["er-beam-splitter"] = true,
  ["er-beam-combiner"] = true,
  ["er-optical-shutter"] = true,
  ["er-underground-optics"] = true,
  ["er-sensor-bridge"] = true,
  ["er-analog-gauge"] = true
}

-- Explicit opaque multi-tile ER structures whose prototype type might otherwise look low-profile
local OPAQUE_NAMES = {
  ["er-thermal-accumulator"] = true, -- 3x3 tall storage cylinder (type="heat-pipe")
  ["er-rock-embankment"] = true,
  ["er-air-duct"] = true             -- retired duct never channels air
}

-- Low-profile vanilla/shared prototype types (1.0 pass-through)
local LOW_PROFILE_TYPES = {
  ["transport-belt"] = true,
  ["underground-belt"] = true,
  ["splitter"] = true,
  ["lane-splitter"] = true,
  ["loader"] = true,
  ["loader-1x1"] = true,
  ["linked-belt"] = true,
  ["pipe"] = true,
  ["pipe-to-ground"] = true,
  ["heat-pipe"] = true,
  ["straight-rail"] = true,
  ["half-diagonal-rail"] = true,
  ["curved-rail-a"] = true,
  ["curved-rail-b"] = true,
  ["legacy-straight-rail"] = true,
  ["legacy-curved-rail"] = true,
  ["rail-ramp"] = true,
  ["elevated-straight-rail"] = true,
  ["elevated-half-diagonal-rail"] = true,
  ["elevated-curved-rail-a"] = true,
  ["elevated-curved-rail-b"] = true,
  ["rail-support"] = true,
  ["rail-signal"] = true,
  ["rail-chain-signal"] = true,
  ["inserter"] = true,
  ["electric-pole"] = true,
  ["lamp"] = true,
  ["constant-combinator"] = true,
  ["arithmetic-combinator"] = true,
  ["decider-combinator"] = true,
  ["selector-combinator"] = true,
  ["power-switch"] = true,
  ["programmable-speaker"] = true,
  ["display-panel"] = true,
  ["land-mine"] = true
}

-- ============================================================================
-- Helpers
-- ============================================================================

local function get_pneu()
  local pneu = bus.storage.get().pneumatic
  if type(pneu.blowers) ~= "table" then pneu.blowers = {} end
  if type(pneu.fins) ~= "table" then pneu.fins = {} end
  if type(pneu.ducts) ~= "table" then pneu.ducts = {} end
  if type(pneu.tile_airflow) ~= "table" then pneu.tile_airflow = {} end
  if type(pneu.entity_blockers) ~= "table" then pneu.entity_blockers = {} end
  if type(pneu.wind_coupling) ~= "table" then pneu.wind_coupling = {} end
  if type(pneu.watched_tiles) ~= "table" then pneu.watched_tiles = {} end
  if type(pneu.watched_destroy_regs) ~= "table" then pneu.watched_destroy_regs = {} end
  if pneu.dirty == nil then pneu.dirty = true end
  return pneu
end

-- Returns tau_occ in {1.0, 0.55, 0.0} or nil if entity is completely ignored
local function classify_entity_occlusion(entity, emitter_unit)
  if not (entity and entity.valid) then return nil end
  if emitter_unit and entity.unit_number == emitter_unit then return nil end
  local etype = entity.type
  if IGNORED_TYPES[etype] then return nil end

  local ename = entity.name
  if ename:sub(1, 17) == "er-quality-hopper" then
    return nil
  end
  if POROUS_NAMES[ename] then
    return POROUS_TAU
  end
  if OPAQUE_NAMES[ename] then
    return 0.0
  end
  if LOW_PROFILE_NAMES[ename] then
    return 1.0
  end
  if LOW_PROFILE_TYPES[etype] then
    return 1.0
  end
  -- All other solid buildings, chests, tanks, walls, gates, and cliffs block open airflow
  return 0.0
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

-- Compute bounding box of the 2xRange open plume corridor ahead of `entity`
local function get_corridor_tile_bounds(origins, dir, range)
  local grid = bus.grid
  local min_x, min_y = 1e9, 1e9
  local max_x, max_y = -1e9, -1e9
  for i = 1, #origins do
    local o = origins[i]
    local sx, sy = grid.step_tile(o.x, o.y, dir, 1)
    local ex, ey = grid.step_tile(o.x, o.y, dir, range)
    if sx < min_x then min_x = sx end
    if ex < min_x then min_x = ex end
    if sy < min_y then min_y = sy end
    if ey < min_y then min_y = ey end
    if sx > max_x then max_x = sx end
    if ex > max_x then max_x = ex end
    if sy > max_y then max_y = sy end
    if ey > max_y then max_y = ey end
  end
  return min_x, min_y, max_x, max_y
end

-- Build per-tile occlusion map for a single blower's 2xRange corridor.
-- Called ONLY during dirty topology rebuilds or read-only overlay previews.
local function build_corridor_occlusion(entity, origins, dir, range, register_watch, wind_override)
  local grid = bus.grid
  local surface = entity.surface
  local sidx = entity.surface_index
  local emitter_unit = entity.unit_number
  local min_x, min_y, max_x, max_y = get_corridor_tile_bounds(origins, dir, range)

  local pneu = register_watch and get_pneu() or nil
  local swatched = nil
  if pneu then
    swatched = pneu.watched_tiles[sidx]
    if not swatched then
      swatched = {}
      pneu.watched_tiles[sidx] = swatched
    end
    for tx = min_x, max_x do
      for ty = min_y, max_y do
        swatched[grid.tile_key(tx, ty)] = true
      end
    end
  end

  local occ_map = {}
  local found = surface.find_entities({
    { min_x + 0.01, min_y + 0.01 },
    { max_x + 0.99, max_y + 0.99 }
  })

  for i = 1, #found do
    local obs = found[i]
    local tau = classify_entity_occlusion(obs, emitter_unit)
    if tau ~= nil and tau < 1.0 then
      if pneu then
        local reg_id = script.register_on_object_destroyed(obs)
        pneu.watched_destroy_regs[reg_id] = true
      end
      local bx1, by1, bx2, by2 = grid.entity_tile_bounds(obs)
      local cx1 = math.max(min_x, bx1)
      local cy1 = math.max(min_y, by1)
      local cx2 = math.min(max_x, bx2)
      local cy2 = math.min(max_y, by2)
      local is_wind = WINDMILL_NAMES[obs.name] == true
        or (wind_override ~= nil and obs.unit_number ~= nil and wind_override[obs.unit_number] == true)
      local is_porous = (tau > 0 and tau < 1.0)

      for tx = cx1, cx2 do
        for ty = cy1, cy2 do
          local tk = grid.tile_key(tx, ty)
          local cell = occ_map[tk]
          if not cell then
            cell = { tau = 1.0, blocker = nil, porous_units = nil, windmills = nil }
            occ_map[tk] = cell
          end
          if tau < cell.tau then
            cell.tau = tau
            if tau <= 0 then
              cell.blocker = obs
            end
          elseif tau <= 0 and not cell.blocker then
            cell.blocker = obs
          end
          if is_porous and obs.unit_number then
            cell.porous_units = cell.porous_units or {}
            cell.porous_units[obs.unit_number] = true
          end
          if is_wind and obs.unit_number then
            cell.windmills = cell.windmills or {}
            cell.windmills[obs.unit_number] = obs
          end
        end
      end
    end
  end

  return occ_map
end

local function trace_emitter_plume(entity, strength, input_power_w, range, corridor_occ)
  local grid = bus.grid
  local origins, dir = get_outlet_origins(entity)
  local tiles = {}
  local blocked_tiles = {}
  local shadowed_units = {}
  local wind_gains = {}
  local first_blocker = nil
  local first_blocker_dist = nil

  local col_init_jet_w = 0.5 * ((input_power_w or 0) * energy.BLOWER_AERO_EFFICIENCY)

  for col = 1, #origins do
    local o = origins[col]
    local tx, ty = o.x, o.y
    local cur_str = strength
    local cur_jet_w = col_init_jet_w
    local hit_windmills_col = {}
    local col_blocker = nil

    for d = 1, range do
      tx, ty = grid.step_tile(tx, ty, dir, 1)
      local tk = grid.tile_key(tx, ty)
      local occ = corridor_occ and corridor_occ[tk] or nil

      if col_blocker then
        -- Already occluded upstream on this column: record shadowed receivers for diagnostics
        if occ and occ.porous_units then
          for p_unit in pairs(occ.porous_units) do
            shadowed_units[p_unit] = col_blocker
          end
        end
      else
        if d > 1 then
          cur_str = cur_str * STEP_DECAY
          cur_jet_w = cur_jet_w * STEP_DECAY
        end

        local tau = occ and occ.tau or 1.0
        if tau <= 0 then
          col_blocker = occ and occ.blocker or nil
          blocked_tiles[#blocked_tiles + 1] = { tx = tx, ty = ty, blocker = col_blocker, step = d }
          if (not first_blocker_dist) or d < first_blocker_dist then
            first_blocker_dist = d
            first_blocker = col_blocker
          end
        else
          tiles[#tiles + 1] = {
            tx = tx,
            ty = ty,
            strength = cur_str,
            dir = dir,
            porous = (tau < 1.0)
          }

          local captured_on_tile = false
          if occ and occ.windmills and cur_jet_w > 0 then
            for w_unit, w_ent in pairs(occ.windmills) do
              if not hit_windmills_col[w_unit] and w_ent and w_ent.valid then
                hit_windmills_col[w_unit] = true
                local gain_w = cur_jet_w * energy.WIND_CAPTURE_EFFICIENCY
                wind_gains[w_unit] = (wind_gains[w_unit] or 0) + gain_w
                cur_jet_w = cur_jet_w * (1.0 - energy.WIND_CAPTURE_EFFICIENCY)
                captured_on_tile = true
              end
            end
          end

          cur_str = cur_str * tau
          if not captured_on_tile then
            cur_jet_w = cur_jet_w * tau
          end
        end
      end
    end
  end

  -- Enforce strict per-blower conservation cap: sum_w P_wind_gain <= 0.525 * P_in
  local max_wind_w = (input_power_w or 0) * energy.WIND_COUPLING_MAX_EFFICIENCY
  local total_wind_w = 0
  for _, gw in pairs(wind_gains) do
    total_wind_w = total_wind_w + gw
  end
  if total_wind_w > max_wind_w and total_wind_w > 0 then
    local scale = max_wind_w / total_wind_w
    for w_unit, gw in pairs(wind_gains) do
      wind_gains[w_unit] = gw * scale
    end
  end

  return tiles, blocked_tiles, first_blocker, first_blocker_dist, shadowed_units, wind_gains
end

-- ============================================================================
-- Simulation Step
-- ============================================================================

function M.update(tick, dt_ticks)
  local pneu = get_pneu()
  local grid = bus.grid
  local mechanical = bus.modules.mechanical
  local topology_dirty = (pneu.dirty == true)

  if topology_dirty then
    pneu.watched_tiles = {}
    pneu.watched_destroy_regs = {}
  end

  -- Deterministic blower iteration + fast check if any strength changed when topology is clean
  local blower_units = {}
  for unit in pairs(pneu.blowers) do
    blower_units[#blower_units + 1] = unit
  end
  table.sort(blower_units)

  local any_strength_changed = topology_dirty
  for i = 1, #blower_units do
    local unit = blower_units[i]
    local rec = pneu.blowers[unit]
    local ent = rec and rec.entity
    if ent and ent.valid then
      local strength = 0
      local input_power_w = 0
      local range = BLOWER_RANGE
      local s_bonus = ent.speed_bonus or 0
      local m_speed = math.max(0.2, 1.0 + s_bonus)
      local m_cons = math.max(0.2, 1.0 + (ent.consumption_bonus or 0))
      local extra_range = math.max(0, math.min(4, math.floor(3.0 * math.max(0, s_bonus) + 0.5)))

      if rec.name == "er-blower" then
        local rpm = (not ent.disabled_by_control_behavior)
          and (mechanical and mechanical.get_machine_rpm(unit) or 0) or 0
        rec.last_rpm = rpm
        if rpm > 0 then
          strength = math.min(BLOWER_MAX_STRENGTH, rpm / energy.BASE_RPM) * m_speed
          input_power_w = energy.mech_power_watts(rpm, energy.BLOWER_RATED_TORQUE_NM) * m_cons
        end
        range = BLOWER_RANGE + extra_range
      elseif rec.name == "er-electric-fan" then
        local avail_e = ent.energy or 0
        local buf_cap = ent.electric_buffer_size or FAN_FULL_INTERVAL_J
        local ref_j = math.max(1.0, math.min(FAN_FULL_INTERVAL_J * m_cons, buf_cap * 0.85))
        local elec_ratio = (not ent.disabled_by_control_behavior)
          and math.min(1.0, math.max(0.0, avail_e / ref_j)) or 0.0
        rec.last_powered = (elec_ratio >= 0.05)
        rec.last_elec_ratio = elec_ratio
        if rec.last_powered then
          strength = FAN_BASE_STRENGTH * elec_ratio * m_speed
          input_power_w = FAN_RATED_ELEC_W * elec_ratio * m_cons
        end
        range = FAN_RANGE + extra_range
      end

      if rec.range and rec.range ~= range then
        rec.corridor_occ = nil
        topology_dirty = true
        any_strength_changed = true
      end
      rec.next_strength = strength
      rec.next_input_w = input_power_w
      rec.range = range
      if math.abs(strength - (rec.last_strength or -1)) > 1e-4
        or math.abs(input_power_w - (rec.last_input_w or -1)) > 1.0
        or rec.corridor_occ == nil then
        any_strength_changed = true
      end
    else
      pneu.blowers[unit] = nil
      any_strength_changed = true
    end
  end

  -- 0.000 ms steady-state skip when layout and blower drives are completely unchanged!
  if not any_strength_changed then
    return
  end

  local tile_airflow = {}
  local entity_blockers = {}
  local wind_coupling = {}

  for i = 1, #blower_units do
    local unit = blower_units[i]
    local rec = pneu.blowers[unit]
    local ent = rec and rec.entity
    if ent and ent.valid then
      local strength = rec.next_strength or 0
      local input_w = rec.next_input_w or 0
      local range = rec.range or BLOWER_RANGE
      rec.last_strength = strength
      rec.last_input_w = input_w

      local origins, dir = get_outlet_origins(ent)
      if topology_dirty or rec.corridor_occ == nil or rec.cached_dir ~= dir then
        rec.corridor_occ = build_corridor_occlusion(ent, origins, dir, range, true)
        rec.cached_dir = dir
      end

      local emitted, _, first_blocker, first_dist, shadowed, wind_gains =
        trace_emitter_plume(ent, strength, input_w, range, rec.corridor_occ)
      rec.first_blocker = first_blocker
      rec.first_blocker_dist = first_dist

      for p_unit, blk in pairs(shadowed) do
        if blk and blk.valid and not entity_blockers[p_unit] then
          entity_blockers[p_unit] = blk
        end
      end

      if strength > 0 then
        local sidx = ent.surface_index
        local stiles = tile_airflow[sidx]
        if not stiles then
          stiles = {}
          tile_airflow[sidx] = stiles
        end
        -- Deduplicate within a single emitter by max strength across its 2 columns
        local per_emitter = {}
        for j = 1, #emitted do
          local t = emitted[j]
          local tk = grid.tile_key(t.tx, t.ty)
          local prev = per_emitter[tk]
          if (not prev) or t.strength > prev.strength then
            per_emitter[tk] = t
          end
        end
        for tk, t in pairs(per_emitter) do
          local cur = stiles[tk]
          if cur then
            cur.strength = math.min(MAX_TOTAL_AIRFLOW, cur.strength + t.strength)
            cur.by_dir = cur.by_dir or {}
            cur.by_dir[t.dir] = math.min(MAX_TOTAL_AIRFLOW, (cur.by_dir[t.dir] or 0) + t.strength)
          else
            stiles[tk] = {
              strength = math.min(MAX_TOTAL_AIRFLOW, t.strength),
              dir = t.dir,
              by_dir = { [t.dir] = math.min(MAX_TOTAL_AIRFLOW, t.strength) }
            }
          end
        end

        for w_unit, gw in pairs(wind_gains) do
          if gw > 0 then
            wind_coupling[w_unit] = (wind_coupling[w_unit] or 0) + gw
          end
        end
      end
    end
  end

  pneu.tile_airflow = tile_airflow
  pneu.entity_blockers = entity_blockers
  pneu.wind_coupling = wind_coupling
  pneu.dirty = false
end

-- ============================================================================
-- Spatial Obstacle & Lifecycle Hooks
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  get_pneu().dirty = true
end

function M.on_configuration_changed()
  local pneu = get_pneu()
  pneu.ducts = {}
  pneu.dirty = true
end

function M.on_bounds_changed(surface_index, bounds)
  if not (surface_index and bounds) then return end
  local pneu = get_pneu()
  if pneu.dirty then return end
  local swatched = pneu.watched_tiles[surface_index]
  if not swatched then return end
  local grid = bus.grid
  for tx = bounds.x1, bounds.x2 do
    for ty = bounds.y1, bounds.y2 do
      if swatched[grid.tile_key(tx, ty)] then
        pneu.dirty = true
        return
      end
    end
  end
end

function M.on_spatial_entity_changed(entity)
  if not (entity and entity.valid) then return end
  if IGNORED_TYPES[entity.type] or entity.name:sub(1, 17) == "er-quality-hopper" then return end
  local pneu = get_pneu()
  if pneu.dirty then return end
  local swatched = pneu.watched_tiles[entity.surface_index]
  if not swatched then return end
  local grid = bus.grid
  local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
  for tx = x1, x2 do
    for ty = y1, y2 do
      if swatched[grid.tile_key(tx, ty)] then
        pneu.dirty = true
        return
      end
    end
  end
end

function M.on_watched_object_destroyed(event)
  local reg_id = event and event.registration_number
  if not reg_id then return end
  local pneu = get_pneu()
  if pneu.watched_destroy_regs[reg_id] then
    pneu.watched_destroy_regs[reg_id] = nil
    pneu.dirty = true
  end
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
      last_elec_ratio = 0,
      last_strength = 0,
      last_input_w = 0,
      corridor_occ = nil
    }
    pneu.dirty = true
  elseif name == "er-cooling-fin" then
    pneu.fins[unit] = {
      entity = entity,
      name = name,
      last_dissipation_w = 0
    }
    M.on_spatial_entity_changed(entity)
  else
    M.on_spatial_entity_changed(entity)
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
  end
  if pneu.fins[unit_number] then
    pneu.fins[unit_number] = nil
  end
end

function M.on_rotated(entity, prev_direction)
  if not (entity and entity.valid) then return end
  local name = entity.name
  if name == "er-blower" or name == "er-electric-fan" then
    local pneu = get_pneu()
    local rec = entity.unit_number and pneu.blowers[entity.unit_number]
    if rec then rec.corridor_occ = nil end
    pneu.dirty = true
  else
    M.on_spatial_entity_changed(entity)
  end
end

-- ============================================================================
-- Cross-System Peer APIs (master_design_spec.md §5.2 & §6.3)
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
  if not (entity and entity.valid) then return 0, nil end
  local pneu = get_pneu()
  local stiles = pneu.tile_airflow[entity.surface_index]
  local max_str = 0
  if stiles then
    local grid = bus.grid
    local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
    for tx = x1, x2 do
      for ty = y1, y2 do
        local entry = stiles[grid.tile_key(tx, ty)]
        if entry and entry.strength > max_str then
          max_str = entry.strength
        end
      end
    end
  end
  local clamped = math.min(MAX_TOTAL_AIRFLOW, max_str)
  local blocker = entity.unit_number and pneu.entity_blockers[entity.unit_number] or nil
  if blocker and not blocker.valid then
    blocker = nil
  end
  return clamped, blocker
end

-- Alias matching PR-1b spec signature
M.get_airflow_at_entity = M.get_entity_airflow

-- Returns aligned open airflow strength hitting `entity` specifically along `target_dir`
function M.get_directional_entity_airflow(entity, target_dir)
  if not (entity and entity.valid) then return 0, 0, nil end
  local pneu = get_pneu()
  local stiles = pneu.tile_airflow[entity.surface_index]
  local max_aligned = 0
  local max_total = 0
  local snap_dir = bus.grid.snap_cardinal(target_dir or entity.direction)
  if stiles then
    local grid = bus.grid
    local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
    for tx = x1, x2 do
      for ty = y1, y2 do
        local entry = stiles[grid.tile_key(tx, ty)]
        if entry then
          if (entry.strength or 0) > max_total then
            max_total = entry.strength
          end
          local d_str = (entry.by_dir and entry.by_dir[snap_dir])
            or ((entry.dir == snap_dir) and entry.strength) or 0
          if d_str > max_aligned then
            max_aligned = d_str
          end
        end
      end
    end
  end
  local blocker = entity.unit_number and pneu.entity_blockers[entity.unit_number] or nil
  if blocker and not blocker.valid then blocker = nil end
  return math.min(MAX_TOTAL_AIRFLOW, max_aligned), math.min(MAX_TOTAL_AIRFLOW, max_total), blocker
end

-- Returns (torque_boost_nm, power_gain_w, airflow_strength) for a windmill receiving open blower airflow.
-- Strictly bounded by sum_w P_wind_gain <= 0.525 * P_blower_in (< 1.0, zero perpetual motion!).
function M.get_wind_coupling_boost(windmill)
  if not (windmill and windmill.valid and windmill.unit_number) then
    return 0, 0, 0
  end
  if not WINDMILL_NAMES[windmill.name] then
    return 0, 0, 0
  end
  local pneu = get_pneu()
  local gain_w = pneu.wind_coupling[windmill.unit_number] or 0
  local air = M.get_entity_airflow(windmill)
  if gain_w <= 0 then
    return 0, 0, air
  end
  local torque_boost_nm = gain_w / (energy.KAPPA * energy.BASE_RPM)
  return torque_boost_nm, gain_w, air
end

-- Evaluates live plume raycast wind-coupling gain (Watts) and input power (Watts) against candidate receivers
function M.simulate_wind_coupling(emitter, receivers)
  if not (emitter and emitter.valid and emitter.unit_number) then return 0, 0 end
  local pneu = get_pneu()
  local rec = pneu.blowers[emitter.unit_number]
  if not rec then return 0, 0 end
  local override = {}
  for i = 1, #(receivers or {}) do
    local r = receivers[i]
    if r and r.valid and r.unit_number then
      override[r.unit_number] = true
    end
  end
  local origins, dir = get_outlet_origins(emitter)
  local range = rec.range or BLOWER_RANGE
  local strength = rec.last_strength or 0
  local input_w = rec.last_input_w or 0
  local occ = build_corridor_occlusion(emitter, origins, dir, range, false, override)
  local _, _, _, _, _, wind_gains = trace_emitter_plume(emitter, strength, input_w, range, occ)
  local total_gain_w = 0
  for _, gw in pairs(wind_gains) do
    total_gain_w = total_gain_w + gw
  end
  return total_gain_w, input_w, wind_gains
end

-- ============================================================================
-- GUI Inspector & Selection Overlays
-- ============================================================================

local OUTLET = { [NORTH] = "↑", [EAST] = "→", [SOUTH] = "↓", [WEST] = "←" }

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-drive")
  local pneu = get_pneu()

  local brec = pneu.blowers[unit_number]
  if brec and brec.entity and brec.entity.valid then
    local ent = brec.entity
    local mechanical = bus.modules.mechanical
    local blower = brec.name == "er-blower"
    local rpm = blower and mechanical and mechanical.get_machine_rpm(unit_number) or 0
    local str = brec.last_strength or 0
    if (blower and rpm <= 0) or ent.disabled_by_control_behavior then str = 0 end
    local dir = OUTLET[bus.grid.snap_cardinal(ent.direction)]
    local blocker = (brec.first_blocker and brec.first_blocker.valid) and brec.first_blocker or nil
    local bdist = brec.first_blocker_dist
    local label, level, hint
    if ent.disabled_by_control_behavior then
      label, level = T("circuit", "Disabled by circuit network"), "warn"
      hint = T("check-circuit", "Check the enable condition and signal.")
    elseif blower and rpm <= 0 then
      label, level = T("stalled", "Stalled (0 RPM)"), "error"
      hint = T("blower-connect", "No mechanical RPM. Outlet faces %s. Connect a shaft to either side or the back.", dir)
    elseif not blower and not brec.last_powered then
      label, level = T("no-power", "No Power"), "error"
      hint = T("fan-power", "Insufficient electric power (requires 250 kW).")
    elseif str > 0 then
      label, level = T("blowing", "Blowing (A = %s)", string.format("%.2f", str)), "ok"
      if blocker then
        local bname = localised and blocker.localised_name or blocker.name
        hint = T("airflow-blocked", "Airflow blocked %s tiles ahead (%s) by %s — clear the open corridor.",
          tostring(bdist or 1), dir, bname)
      end
    else
      label, level = T("starting-fan", "Spinning up"), "warn"
    end

    local metrics = {}
    if blower then
      local net = mechanical and mechanical.get_network_info(unit_number)
      metrics[1] = { label = T("shaft-network", "Shaft Network"), value = net and ("#" .. tostring(net.id)) or T("disconnected", "Disconnected") }
      metrics[2] = { label = T("input-rpm", "Input RPM"), value = energy.format_rpm(rpm) }
    else
      metrics[1] = { label = T("electric-draw", "Power Draw"), value = brec.last_powered and energy.format_watts(brec.last_input_w or FAN_RATED_ELEC_W) or "0 W" }
    end
    local strength = string.format("%.2f", str)
    metrics[#metrics + 1] = { label = T("strength", "Airflow Strength"),
      value = blower and T("blower-max", "%s (max 2.00)", strength) or strength }
    local reach = (brec and brec.range) or (blower and BLOWER_RANGE or FAN_RANGE)
    local size = "2 × " .. tostring(reach)
    metrics[#metrics + 1] = { label = T("cone", "Airflow Reach"),
      value = T("cone-size", "%s open corridor %s", size, localised and dir or "") }
    return {
      title = { "entity-name." .. brec.name },
      domain = "pneumatic",
      status_text = label,
      status_level = level,
      metrics = metrics,
      bottlenecks = hint and { hint } or nil
    }
  end

  local frec = pneu.fins[unit_number]
  if frec and frec.entity and frec.entity.valid then
    local ent = frec.entity
    local temp = ent.temperature or 15
    local air, blocker = M.get_entity_airflow(ent)
    local diss_w = frec.last_dissipation_w or 0
    local hint
    if air <= 0 and blocker then
      local bname = localised and blocker.localised_name or blocker.name
      hint = T("fin-occluded", "Airflow blocked upstream by %s.", bname)
    end
    return {
      title = { "entity-name.er-cooling-fin" },
      domain = "pneumatic",
      status_text = diss_w > 0 and T("cooling", "Cooling (%s)", energy.format_watts(diss_w))
        or (temp <= 60 and T("ambient", "Ambient (< 60 °C)") or T("idle", "Idle")),
      status_level = "ok",
      metrics = {
        { label = T("temperature", "Temperature"), value = energy.format_temp(temp) },
        { label = T("air-boost", "Airflow Boost"), value = string.format("A = %.2f (%.2fx)", air, 1.0 + 2.5 * air) },
        { label = T("heat-rejection", "Heat Rejection"), value = energy.format_watts(diss_w) }
      },
      bottlenecks = hint and { hint } or nil
    }
  end

  -- Legacy retired er-air-duct fallback inspector (only if present in an unmigrated save)
  local er = bus.storage.get()
  local erec = er.entities[unit_number]
  if erec and erec.name == "er-air-duct" and erec.entity and erec.entity.valid then
    return {
      title = { "entity-name.er-air-duct" },
      domain = "pneumatic",
      status_text = T("duct-retired", "Retired (open airflow only)"),
      status_level = "warn",
      metrics = {
        { label = T("airflow", "Local Airflow"), value = "0.00" }
      }
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid and entity.unit_number) then return nil end
  local name = entity.name
  if name ~= "er-blower" and name ~= "er-electric-fan" then
    return nil
  end

  local pneu = get_pneu()
  local grid = bus.grid
  local rec = pneu.blowers[entity.unit_number]
  local live_str = rec and rec.last_strength or 0
  local preview_str = (live_str > 0) and live_str or ((name == "er-electric-fan") and FAN_BASE_STRENGTH or 1.0)
  local range = (rec and rec.range) or ((name == "er-electric-fan") and FAN_RANGE or BLOWER_RANGE)
  local origins, dir = get_outlet_origins(entity)
  local occ = (rec and rec.cached_dir == dir and rec.corridor_occ)
    or build_corridor_occlusion(entity, origins, dir, range, false)
  local tiles, blocked = trace_emitter_plume(entity, preview_str, 0, range, occ)

  local primitives = {}
  local seen = {}
  for i = 1, #tiles do
    local t = tiles[i]
    local tk = grid.tile_key(t.tx, t.ty)
    if not seen[tk] then
      seen[tk] = true
      local alpha = math.min(0.45, 0.14 + 0.16 * t.strength)
      local color = t.porous
        and { r = 0.42, g = 0.92, b = 0.78, a = alpha + 0.08 }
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

  for i = 1, #blocked do
    local b = blocked[i]
    local tk = grid.tile_key(b.tx, b.ty)
    if not seen[tk] then
      seen[tk] = true
      primitives[#primitives + 1] = {
        type = "rectangle",
        left_top = { b.tx + 0.08, b.ty + 0.08 },
        right_bottom = { b.tx + 0.92, b.ty + 0.92 },
        color = { r = 1.00, g = 0.28, b = 0.18, a = 0.55 },
        filled = false,
        width = 2
      }
    end
  end

  return primitives
end

return M
