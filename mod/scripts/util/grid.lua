-- Factorio: Megastructures — Deterministic 2D Spatial Grid, 4-Way & 8-Way Raycast Utilities
-- Factorio 2.1 uses 16-way defines.direction:
--   0:N, 2:NE, 4:E, 6:SE, 8:S, 10:SW, 12:W, 14:NW.

local er_storage = require("scripts.util.storage")

local M = {}

local NORTH     = defines.direction.north              -- 0
local NORTHEAST = defines.direction.northeast or 2     -- 2
local EAST      = defines.direction.east               -- 4
local SOUTHEAST = defines.direction.southeast or 6     -- 6
local SOUTH     = defines.direction.south              -- 8
local SOUTHWEST = defines.direction.southwest or 10    -- 10
local WEST      = defines.direction.west               -- 12
local NORTHWEST = defines.direction.northwest or 14    -- 14

local SQRT2 = math.sqrt(2.0)
M.SQRT2 = SQRT2

-- ============================================================================
-- 4-Way Cardinal API (100% backwards-compatible)
-- ============================================================================

M.CARDINALS = { NORTH, EAST, SOUTH, WEST }

M.DIR_VECTORS = {
  [NORTH] = { x =  0, y = -1 },
  [EAST]  = { x =  1, y =  0 },
  [SOUTH] = { x =  0, y =  1 },
  [WEST]  = { x = -1, y =  0 }
}

function M.snap_cardinal(dir)
  if not dir then return NORTH end
  local q = math.floor(((dir + 2) % 16) / 4)
  return (q * 4) % 16
end

function M.opposite(dir)
  return (M.snap_cardinal(dir) + 8) % 16
end

function M.rotate_cw(dir)
  return (M.snap_cardinal(dir) + 4) % 16
end

function M.rotate_ccw(dir)
  return (M.snap_cardinal(dir) + 12) % 16
end

function M.dir_vector(dir)
  return M.DIR_VECTORS[M.snap_cardinal(dir)]
end

-- Rotate a North-facing local offset (dx, dy) into world coordinates for entity direction
function M.rotate_offset(dx, dy, dir)
  local d = M.snap_cardinal(dir)
  if d == NORTH then
    return dx, dy
  elseif d == EAST then
    return -dy, dx
  elseif d == SOUTH then
    return -dx, -dy
  else -- WEST
    return dy, -dx
  end
end

-- ============================================================================
-- 8-Way Direction & Geometric Optics API (0:N, 2:NE, 4:E, 6:SE, 8:S, 10:SW, 12:W, 14:NW)
-- ============================================================================

M.DIRS_8 = { NORTH, NORTHEAST, EAST, SOUTHEAST, SOUTH, SOUTHWEST, WEST, NORTHWEST }

M.DIR8_NAMES = {
  [NORTH]     = "N",
  [NORTHEAST] = "NE",
  [EAST]      = "E",
  [SOUTHEAST] = "SE",
  [SOUTH]     = "S",
  [SOUTHWEST] = "SW",
  [WEST]      = "W",
  [NORTHWEST] = "NW"
}

M.DIR8_VECTORS = {
  [NORTH]     = { x =  0, y = -1, step_len = 1.0,   diag = false },
  [NORTHEAST] = { x =  1, y = -1, step_len = SQRT2, diag = true  },
  [EAST]      = { x =  1, y =  0, step_len = 1.0,   diag = false },
  [SOUTHEAST] = { x =  1, y =  1, step_len = SQRT2, diag = true  },
  [SOUTH]     = { x =  0, y =  1, step_len = 1.0,   diag = false },
  [SOUTHWEST] = { x = -1, y =  1, step_len = SQRT2, diag = true  },
  [WEST]      = { x = -1, y =  0, step_len = 1.0,   diag = false },
  [NORTHWEST] = { x = -1, y = -1, step_len = SQRT2, diag = true  }
}

function M.snap_8way(dir)
  if not dir then return NORTH end
  local oct = math.floor(((dir + 1) % 16) / 2)
  return (oct * 2) % 16
end

function M.dir8_vector(dir)
  return M.DIR8_VECTORS[M.snap_8way(dir)]
end

function M.step_length_8way(dir)
  return M.DIR8_VECTORS[M.snap_8way(dir)].step_len
end

function M.is_diagonal_8way(dir)
  return M.DIR8_VECTORS[M.snap_8way(dir)].diag
end

function M.opposite_8way(dir)
  return (M.snap_8way(dir) + 8) % 16
end

function M.rotate_8way(dir, steps_45)
  local s = steps_45 or 1
  return (M.snap_8way(dir) + s * 2) % 16
end

function M.rotate_cw_45(dir)
  return (M.snap_8way(dir) + 2) % 16
end

function M.rotate_ccw_45(dir)
  return (M.snap_8way(dir) + 14) % 16
end

function M.rotate_cw_90(dir)
  return (M.snap_8way(dir) + 4) % 16
end

function M.rotate_ccw_90(dir)
  return (M.snap_8way(dir) + 12) % 16
end

function M.flip_h_8way(dir)
  return (16 - M.snap_8way(dir)) % 16
end

function M.flip_v_8way(dir)
  return (8 - M.snap_8way(dir)) % 16
end

function M.variation_8way(dir)
  return math.floor(M.snap_8way(dir) / 2) + 1
end

-- Exact 8-way geometric mirror reflection across mirror normal n = (mirror_dir + 6) % 16:
--   mirror_dir=0 (N): '/' plane (NE-SW tangent=2), normal SE/NW (reflects S->W, E->N, N->E, W->S)
--   mirror_dir=2 (NE): '-' plane (E-W tangent=4), normal S/N (reflects NE->SE, SE->NE, SW->NW, NW->SW)
--   mirror_dir=4 (E): '\' plane (NW-SE tangent=6), normal SW/NE (reflects E->S, S->E, N->W, W->N)
--   mirror_dir=6 (SE): '|' plane (N-S tangent=0), normal W/E (reflects NE->NW, NW->NE, SE->SW, SW->SE)
-- Returns nil if the incoming ray travels edge-on parallel to the mirror plane.
function M.reflect_8way(mirror_dir, travel_dir)
  local md = M.snap_8way(mirror_dir)
  local td = M.snap_8way(travel_dir)
  local tangent_axis = (md + 2) % 8
  if (td % 8) == tangent_axis then
    return nil
  end
  local normal = (md + 6) % 16
  return (2 * normal - td + 8) % 16
end

-- ============================================================================
-- Spatial Tile Hash & Entity Occupancy
-- ============================================================================

-- Allocation-free integer tile key supporting coordinates in [-1,000,000, +1,000,000]
local TILE_OFFSET = 1000000
local TILE_STRIDE = 2000001

function M.tile_key(tx, ty)
  return (tx + TILE_OFFSET) * TILE_STRIDE + (ty + TILE_OFFSET)
end

function M.pos_to_tile(pos)
  return math.floor(pos.x), math.floor(pos.y)
end

function M.entity_tile_bounds(entity)
  local bb = entity.bounding_box
  local x1 = math.floor(bb.left_top.x + 0.001)
  local y1 = math.floor(bb.left_top.y + 0.001)
  local x2 = math.floor(bb.right_bottom.x - 0.001)
  local y2 = math.floor(bb.right_bottom.y - 0.001)
  if x2 < x1 then x2 = x1 end
  if y2 < y1 then y2 = y1 end
  return x1, y1, x2, y2
end

function M.register_entity(entity)
  if not (entity and entity.valid and entity.unit_number) then return nil end
  local er = er_storage.get()
  local sidx = entity.surface_index
  local sgrid = er.grid[sidx]
  if not sgrid then
    sgrid = {}
    er.grid[sidx] = sgrid
  end
  local x1, y1, x2, y2 = M.entity_tile_bounds(entity)
  local unit = entity.unit_number
  for tx = x1, x2 do
    for ty = y1, y2 do
      local k = M.tile_key(tx, ty)
      local cell = sgrid[k]
      if not cell then
        cell = {}
        sgrid[k] = cell
      end
      cell[unit] = true
    end
  end
  return { x1 = x1, y1 = y1, x2 = x2, y2 = y2 }
end

function M.unregister_entity(unit_number, surface_index, bounds)
  if not (unit_number and surface_index and bounds) then return end
  local er = er_storage.get()
  local sgrid = er.grid[surface_index]
  if not sgrid then return end
  for tx = bounds.x1, bounds.x2 do
    for ty = bounds.y1, bounds.y2 do
      local k = M.tile_key(tx, ty)
      local cell = sgrid[k]
      if cell then
        cell[unit_number] = nil
        if next(cell) == nil then
          sgrid[k] = nil
        end
      end
    end
  end
end

function M.get_units_at_tile(surface_index, tx, ty)
  local er = er_storage.get()
  local sgrid = er.grid[surface_index]
  if not sgrid then return nil end
  return sgrid[M.tile_key(tx, ty)]
end

function M.get_units_in_rect(surface_index, x1, y1, x2, y2)
  local er = er_storage.get()
  local sgrid = er.grid[surface_index]
  local seen = {}
  local out = {}
  if not sgrid then return out end
  for tx = x1, x2 do
    for ty = y1, y2 do
      local cell = sgrid[M.tile_key(tx, ty)]
      if cell then
        for unit in pairs(cell) do
          if not seen[unit] then
            seen[unit] = true
            out[#out + 1] = unit
          end
        end
      end
    end
  end
  return out
end

-- ============================================================================
-- 4-Way & 8-Way Stepping & Raycasts
-- ============================================================================

function M.step_tile(tx, ty, dir, dist)
  local v = M.DIR_VECTORS[M.snap_cardinal(dir)]
  local d = dist or 1
  return tx + v.x * d, ty + v.y * d
end

function M.step_tile_8way(tx, ty, dir, steps)
  local v = M.DIR8_VECTORS[M.snap_8way(dir)]
  local s = steps or 1
  return tx + v.x * s, ty + v.y * s, v.step_len * s
end

-- Diagonal corner-clipping rule:
-- Stepping diagonally (tx, ty) -> (tx + dx, ty + dy) is occluded iff BOTH
-- flanking cardinal neighbors (tx + dx, ty) AND (tx, ty + dy) hold opaque obstacles.
-- is_opaque_tile_fn(surface_index, fx, fy) -> truthy obstacle value or nil/false.
function M.is_corner_clipped_8way(surface_index, tx, ty, dx, dy, is_opaque_tile_fn)
  if dx == 0 or dy == 0 or not is_opaque_tile_fn then
    return false, nil, nil
  end
  local obs_a = is_opaque_tile_fn(surface_index, tx + dx, ty)
  local obs_b = is_opaque_tile_fn(surface_index, tx, ty + dy)
  if obs_a and obs_b then
    return true, obs_a, obs_b
  end
  return false, obs_a, obs_b
end

-- Raycast along cardinal direction up to max_dist tiles (4-way backwards-compatible).
-- predicate(tx, ty, cell_units, step) -> return truthy value to stop and return (hit_val, tx, ty, step).
function M.raycast_tiles(surface_index, start_tx, start_ty, dir, max_dist, predicate)
  local v = M.DIR_VECTORS[M.snap_cardinal(dir)]
  local er = er_storage.get()
  local sgrid = er.grid[surface_index]
  local tx, ty = start_tx, start_ty
  for step = 1, max_dist do
    tx = tx + v.x
    ty = ty + v.y
    local cell = sgrid and sgrid[M.tile_key(tx, ty)] or nil
    if predicate then
      local res = predicate(tx, ty, cell, step)
      if res then
        return res, tx, ty, step
      end
    elseif cell then
      return cell, tx, ty, step
    end
  end
  return nil, tx, ty, max_dist
end

-- Raycast along 8-way direction up to max_dist Euclidean tile distance.
-- Accumulates step_len = 1.0 (cardinal) or sqrt(2) (diagonal).
-- If corner_opaque_fn(surface_index, fx, fy) is provided, checks diagonal corner-clipping
-- before each diagonal transition and returns ({ corner_clipped = true, obs_a, obs_b }, tx, ty, dist).
-- predicate(tx, ty, cell_units, dist, step) -> return truthy value to stop.
function M.raycast_tiles_8way(surface_index, start_tx, start_ty, dir, max_dist, predicate, corner_opaque_fn)
  local v = M.DIR8_VECTORS[M.snap_8way(dir)]
  local er = er_storage.get()
  local sgrid = er.grid[surface_index]
  local tx, ty = start_tx, start_ty
  local dist = 0.0
  local step = 0
  local max_steps = math.ceil((max_dist or 0) / v.step_len) + 2

  for _ = 1, max_steps do
    if dist + v.step_len > max_dist + 1e-6 then
      break
    end
    if v.diag and corner_opaque_fn then
      local clipped, obs_a, obs_b = M.is_corner_clipped_8way(surface_index, tx, ty, v.x, v.y, corner_opaque_fn)
      if clipped then
        return { corner_clipped = true, obs_a = obs_a, obs_b = obs_b }, tx, ty, dist + v.step_len * 0.5
      end
    end
    tx = tx + v.x
    ty = ty + v.y
    step = step + 1
    dist = dist + v.step_len
    local cell = sgrid and sgrid[M.tile_key(tx, ty)] or nil
    if predicate then
      local res = predicate(tx, ty, cell, dist, step)
      if res then
        return res, tx, ty, dist
      end
    elseif cell then
      return cell, tx, ty, dist
    end
  end
  return nil, tx, ty, dist
end

return M
