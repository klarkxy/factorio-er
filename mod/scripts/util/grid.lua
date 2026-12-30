-- Engineering Revolution: Deterministic 2D Spatial Grid, Direction & Raycast Utilities
-- Factorio 2.1 uses 16-way defines.direction: north=0, east=4, south=8, west=12.

local er_storage = require("scripts.util.storage")

local M = {}

local NORTH = defines.direction.north -- 0
local EAST  = defines.direction.east  -- 4
local SOUTH = defines.direction.south -- 8
local WEST  = defines.direction.west  -- 12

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
  return q * 4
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

function M.step_tile(tx, ty, dir, dist)
  local v = M.DIR_VECTORS[M.snap_cardinal(dir)]
  local d = dist or 1
  return tx + v.x * d, ty + v.y * d
end

-- Raycast along cardinal direction up to max_dist tiles.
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

return M
