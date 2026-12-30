-- Factorio: Megastructures — Reversible Terrain Engineering Runtime (Issue #25)
-- Manages:
--   1. `er-rock-embankment` (2x2 high-mass rock ridge: grid registration, airflow/beam occlusion, inspector)
--   2. `cliff-explosives` detonation against `er-rock-embankment` (both nearby cliff throws & direct throws)
--   3. `er-canal-excavator-charge` ground -> `water-shallow` / `water` excavation with occupied-tile
--      safety, anti-self-trap flood-fill guard, zero-loss refund on invalid target, and undo/blueprint hygiene.

local inspect = require("scripts.util.inspector")

local M = {}

local bus = nil

local DEEP_WATER_TILES = {
  ["water"] = true,
  ["deepwater"] = true,
  ["water-green"] = true,
  ["deepwater-green"] = true
}

local SHALLOW_WATER_TILES = {
  ["water-shallow"] = true,
  ["water-mud"] = true
}

local IGNORED_OCCUPANCY_TYPES = {
  ["particle"] = true,
  ["leaf-particle"] = true,
  ["particle-source"] = true,
  ["explosion"] = true,
  ["smoke-with-trigger"] = true,
  ["trivial-smoke"] = true,
  ["corpse"] = true,
  ["character-corpse"] = true,
  ["flying-text"] = true,
  ["highlight-box"] = true,
  ["speech-bubble"] = true,
  ["projectile"] = true,
  ["deconstructible-tile-proxy"] = true
}

local CARDINAL_OFFSETS = {
  { 0, -1 },
  { 1,  0 },
  { 0,  1 },
  { -1, 0 }
}

local MIN_SAFE_WALKABLE_ISLAND_TILES = 10

local function get_terrain_state()
  local er = bus.storage.get()
  if type(er.terrain) ~= "table" then
    er.terrain = { embankments = {}, last_cliff_throw_tick = {} }
  end
  er.terrain.embankments = er.terrain.embankments or {}
  er.terrain.last_cliff_throw_tick = er.terrain.last_cliff_throw_tick or {}
  return er.terrain
end

local function mark_spatial_solvers_dirty()
  local er = bus.storage.get()
  if er.pneumatic then er.pneumatic.dirty = true end
  if er.optics then er.optics.dirty = true end
end

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  get_terrain_state()
end

function M.on_configuration_changed()
  get_terrain_state()
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.name == "er-rock-embankment") then return end
  local st = get_terrain_state()
  if entity.unit_number then
    st.embankments[entity.unit_number] = entity
  end
  mark_spatial_solvers_dirty()
end

function M.on_removed(_entity, unit_number)
  local st = get_terrain_state()
  if unit_number and st.embankments[unit_number] then
    st.embankments[unit_number] = nil
    mark_spatial_solvers_dirty()
  end
end

function M.get_inspector_data(unit_number, localised)
  local st = get_terrain_state()
  local ent = st.embankments[unit_number]
  if not (ent and ent.valid) then
    local er = bus.storage.get()
    local rec = er.entities and er.entities[unit_number]
    if rec and rec.name == "er-rock-embankment" and rec.entity and rec.entity.valid then
      ent = rec.entity
      st.embankments[unit_number] = ent
    else
      return nil
    end
  end

  local tr = inspect.translator(localised, "er-terrain")
  local hp = math.floor((ent.health or 4000) + 0.5)
  local max_hp = ent.max_health or 4000
  return {
    title = tr("embankment-title", "Rock Embankment Ridge"),
    domain = "terrain",
    status_level = "ok",
    status_text = tr("embankment-status", "Active terrain barrier (blocks ground units, vehicles & open airflow)"),
    metrics = {
      {
        label = tr("metric-integrity", "Structural Integrity"),
        value = string.format("%d / %d HP", hp, max_hp)
      },
      {
        label = tr("metric-reversible", "Reversal Methods"),
        value = tr("metric-reversible-val", "Cliff Explosives or Deconstruct (3.0 s)")
      }
    }
  }
end

-- ============================================================================
-- Anti-Self-Trap Walkable Flood-Fill Check
-- Verifies that turning (block_tx, block_ty) into non-walkable deep `water`
-- neither drops a character into water nor strands any nearby character on
-- a micro-island (< MIN_SAFE_WALKABLE_ISLAND_TILES walkable tiles).
-- ============================================================================
local function would_trap_nearby_character(surface, block_tx, block_ty)
  local center = { x = block_tx + 0.5, y = block_ty + 0.5 }

  -- Reject immediately if any character or ground vehicle overlaps or hugs the tile edge
  local immediate = surface.find_entities_filtered({
    area = { { block_tx - 0.25, block_ty - 0.25 }, { block_tx + 1.25, block_ty + 1.25 } },
    type = { "character", "car", "spider-vehicle" }
  })
  if #immediate > 0 then
    return true
  end

  local nearby_chars = surface.find_entities_filtered({
    position = center,
    radius = 6.5,
    type = "character"
  })
  if #nearby_chars == 0 then
    return false
  end

  for _, ch in ipairs(nearby_chars) do
    if ch.valid then
      local cx = math.floor(ch.position.x)
      local cy = math.floor(ch.position.y)
      if cx == block_tx and cy == block_ty then
        return true
      end

      -- Bounded BFS over walkable tiles assuming (block_tx, block_ty) becomes non-walkable water
      local visited = {}
      local queue_x = { cx }
      local queue_y = { cy }
      visited[cx .. ":" .. cy] = true
      local head = 1
      local count = 0

      while head <= #queue_x and count < MIN_SAFE_WALKABLE_ISLAND_TILES do
        local x = queue_x[head]
        local y = queue_y[head]
        head = head + 1
        count = count + 1

        for i = 1, 4 do
          local nx = x + CARDINAL_OFFSETS[i][1]
          local ny = y + CARDINAL_OFFSETS[i][2]
          local key = nx .. ":" .. ny
          if not visited[key] and not (nx == block_tx and ny == block_ty) then
            visited[key] = true
            local t = surface.get_tile(nx, ny)
            if t and t.valid and not t.collides_with("player") then
              queue_x[#queue_x + 1] = nx
              queue_y[#queue_y + 1] = ny
            end
          end
        end
      end

      if count < MIN_SAFE_WALKABLE_ISLAND_TILES then
        return true
      end
    end
  end

  return false
end

-- ============================================================================
-- Public API: Excavate 1x1 Canal / Millrace Tile (`er-canal-excavator-charge`)
-- ============================================================================
function M.excavate_tile(surface, position, opts)
  if type(surface) == "number" or type(surface) == "string" then
    surface = game.surfaces[surface]
  end
  if not (surface and surface.valid and position) then
    return { ok = false, reason = "invalid_surface" }
  end

  local px = position.x or position[1]
  local py = position.y or position[2]
  if not (px and py) then
    return { ok = false, reason = "invalid_position" }
  end

  local tx = math.floor(px)
  local ty = math.floor(py)

  if not surface.is_chunk_generated({ math.floor(tx / 32), math.floor(ty / 32) }) then
    return { ok = false, reason = "uncharted", position = { x = tx, y = ty } }
  end

  local cur_tile = surface.get_tile(tx, ty)
  if not (cur_tile and cur_tile.valid) or cur_tile.name == "out-of-map" then
    return { ok = false, reason = "invalid_tile", position = { x = tx, y = ty } }
  end

  if DEEP_WATER_TILES[cur_tile.name] then
    return { ok = false, reason = "already_water", position = { x = tx, y = ty } }
  end

  local is_shallow = SHALLOW_WATER_TILES[cur_tile.name] == true
  if not is_shallow and not cur_tile.collides_with("ground_tile") then
    return { ok = false, reason = "not_ground", position = { x = tx, y = ty } }
  end

  -- Occupied-tile check (buildings, belts, ghosts, resources, cliffs, characters, items)
  local overlapping = surface.find_entities_filtered({
    area = { { tx + 0.02, ty + 0.02 }, { tx + 0.98, ty + 0.98 } }
  })
  for i = 1, #overlapping do
    local ent = overlapping[i]
    if ent and ent.valid and not IGNORED_OCCUPANCY_TYPES[ent.type] then
      return {
        ok = false,
        reason = "occupied",
        blocker = ent.name,
        position = { x = tx, y = ty }
      }
    end
  end

  -- Determine water depth:
  --   * Adjacent to navigable `water`/`deepwater` OR deepening existing `water-shallow` -> `"water"`
  --   * Inland dry ground -> `"water-shallow"` (walkable millrace trench; prevents self-trap & 1-tile moat cheese)
  local touches_deep_water = false
  for i = 1, 4 do
    local nt = surface.get_tile(tx + CARDINAL_OFFSETS[i][1], ty + CARDINAL_OFFSETS[i][2])
    if nt and nt.valid and DEEP_WATER_TILES[nt.name] then
      touches_deep_water = true
      break
    end
  end

  local target_tile
  if opts and opts.target_tile and (DEEP_WATER_TILES[opts.target_tile] or SHALLOW_WATER_TILES[opts.target_tile]) then
    target_tile = opts.target_tile
  elseif is_shallow or touches_deep_water then
    target_tile = "water"
  else
    target_tile = "water-shallow"
  end

  -- Anti-self-trap safety check before placing non-walkable deep water
  if DEEP_WATER_TILES[target_tile] then
    if would_trap_nearby_character(surface, tx, ty) then
      return { ok = false, reason = "self_trap", position = { x = tx, y = ty } }
    end
  end

  local prev_name = cur_tile.name
  -- Omit `player` argument on non-mineable water placement so Ctrl+Z undo queue stays clean
  surface.set_tiles(
    { { name = target_tile, position = { tx, ty } } },
    true,
    "abort_on_collision",
    true,
    true
  )

  local after_tile = surface.get_tile(tx, ty)
  if not (after_tile and after_tile.valid and after_tile.name == target_tile) then
    return { ok = false, reason = "collision_aborted", position = { x = tx, y = ty } }
  end

  if prototypes.entity["water-splash"] then
    surface.create_entity({
      name = "water-splash",
      position = { tx + 0.5, ty + 0.5 }
    })
  end

  mark_spatial_solvers_dirty()
  return {
    ok = true,
    tile_name = target_tile,
    previous_tile = prev_name,
    position = { x = tx, y = ty }
  }
end

-- ============================================================================
-- Public API: Blast Embankments (& Optional Cliffs) at Target Position
-- ============================================================================
function M.blast_at(surface, position, opts)
  if type(surface) == "number" or type(surface) == "string" then
    surface = game.surfaces[surface]
  end
  if not (surface and surface.valid and position) then
    return { ok = false, embankments_destroyed = 0, cliffs_destroyed = 0 }
  end

  local radius = (opts and opts.radius) or 2.2
  local also_cliffs = (opts and opts.also_cliffs) == true

  local embankments = surface.find_entities_filtered({
    name = "er-rock-embankment",
    position = position,
    radius = radius
  })
  local emb_count = 0
  for i = 1, #embankments do
    local emb = embankments[i]
    if emb and emb.valid then
      local epos = emb.position
      if prototypes.entity["ground-explosion"] then
        surface.create_entity({ name = "ground-explosion", position = epos })
      end
      emb.destroy({ raise_destroy = true })
      emb_count = emb_count + 1
    end
  end

  local cliff_count = 0
  if also_cliffs then
    local cliffs = surface.find_entities_filtered({
      type = "cliff",
      position = position,
      radius = radius
    })
    for i = 1, #cliffs do
      local cl = cliffs[i]
      if cl and cl.valid then
        local cpos = cl.position
        if prototypes.entity["ground-explosion"] then
          surface.create_entity({ name = "ground-explosion", position = cpos })
        end
        cl.destroy({ do_cliff_correction = true, raise_destroy = true })
        cliff_count = cliff_count + 1
      end
    end
  end

  if emb_count > 0 or cliff_count > 0 then
    mark_spatial_solvers_dirty()
  end

  return {
    ok = true,
    embankments_destroyed = emb_count,
    cliffs_destroyed = cliff_count
  }
end

local function resolve_actor_player(entity)
  if not (entity and entity.valid) then return nil end
  if entity.type == "character" and entity.player then
    return entity.player
  end
  if entity.type == "car" or entity.type == "spider-vehicle" then
    local driver = entity.get_driver()
    if driver and driver.valid then
      if driver.is_player() then return driver end
      if driver.type == "character" and driver.player then return driver.player end
    end
  end
  return nil
end

local function refund_canal_charge(actor_entity, player, surface, pos, quality_name)
  local stack = {
    name = "er-canal-excavator-charge",
    count = 1,
    quality = quality_name or "normal"
  }
  if player and player.valid then
    local inserted = player.insert(stack)
    if inserted > 0 then return end
  end
  if actor_entity and actor_entity.valid and actor_entity.insert then
    local inserted = actor_entity.insert(stack)
    if inserted > 0 then return end
  end
  if surface and surface.valid and pos then
    surface.spill_item_stack({
      position = pos,
      stack = stack,
      enable_looted = true,
      allow_belts = false
    })
  end
end

local VALID_EXCAVATE_REASONS = {
  occupied = true,
  already_water = true,
  self_trap = true,
  not_ground = true,
  invalid_tile = true,
  uncharted = true,
  collision_aborted = true
}

function M.on_script_trigger_effect(event)
  if not event then return end
  local eid = event.effect_id
  if eid ~= "er-canal-excavate" and eid ~= "er-cliff-explosives-detonated" then
    return
  end

  local actor = event.cause_entity or event.source_entity
  local player = resolve_actor_player(actor)
  local surface = (event.surface_index and game.surfaces[event.surface_index])
    or (actor and actor.valid and actor.surface)
    or nil
  local pos = event.target_position
    or (event.target_entity and event.target_entity.position)
    or event.source_position
    or (actor and actor.valid and actor.position)
    or nil

  if eid == "er-cliff-explosives-detonated" then
    if surface and surface.valid and pos then
      M.blast_at(surface, pos, { radius = 2.2, also_cliffs = false })
    end
    return
  end

  -- eid == "er-canal-excavate"
  if not (surface and surface.valid and pos) then
    refund_canal_charge(actor, player, surface, pos, event.quality)
    return
  end

  local ok_call, res = pcall(M.excavate_tile, surface, pos)
  if (not ok_call) or type(res) ~= "table" or (not res.ok) then
    refund_canal_charge(actor, player, surface, pos, event.quality)
    if player and player.valid then
      local reason = (ok_call and type(res) == "table" and VALID_EXCAVATE_REASONS[res.reason] and res.reason)
        or "invalid_tile"
      player.create_local_flying_text({
        text = { "er-terrain.excavate-blocked-" .. reason },
        position = pos,
        color = { r = 1.0, g = 0.68, b = 0.28 }
      })
    end
  end
end

-- Direct player throw of `cliff-explosives` onto isolated `er-rock-embankment`
-- when zero natural `cliff` entities are within vanilla DestroyCliffsCapsuleAction radius (1.5).
function M.on_use_cliff_explosives(event)
  if not event or event.in_gui then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end

  local stack = player.cursor_stack
  if not (stack and stack.valid_for_read and stack.name == "cliff-explosives") then
    return
  end

  local surface = player.surface
  local target_pos = event.cursor_position
  if not (surface and surface.valid and target_pos) then return end

  -- If a natural cliff is within 1.6 tiles, let C++ DestroyCliffsCapsuleAction throw natively
  if surface.count_entities_filtered({ type = "cliff", position = target_pos, radius = 1.6 }) > 0 then
    return
  end

  -- Otherwise check if an `er-rock-embankment` is at cursor target
  if surface.count_entities_filtered({ name = "er-rock-embankment", position = target_pos, radius = 2.2 }) == 0 then
    return
  end

  local st = get_terrain_state()
  local last_tick = st.last_cliff_throw_tick[player.index] or -999
  if event.tick - last_tick < 30 then
    return
  end

  local src_entity = player.character
  local src_pos = (src_entity and src_entity.valid and src_entity.position) or player.position
  if src_entity and src_entity.valid then
    local dx = target_pos.x - src_pos.x
    local dy = target_pos.y - src_pos.y
    if (dx * dx + dy * dy) > (10.5 * 10.5) then
      player.create_local_flying_text({
        text = { "er-terrain.out-of-range" },
        position = target_pos,
        color = { r = 1.0, g = 0.55, b = 0.25 }
      })
      return
    end
  end

  st.last_cliff_throw_tick[player.index] = event.tick
  stack.count = stack.count - 1

  surface.create_entity({
    name = "cliff-explosives",
    position = src_pos,
    target = target_pos,
    speed = 0.3,
    max_range = 15,
    force = player.force,
    source = src_entity
  })
end

return M
