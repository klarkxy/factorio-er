-- Rendering objects belong to one viewer and exactly one inspector target.
local M = {}
local LIMIT = 180

local function trim(objects, keep)
  for i = #objects, keep + 1, -1 do
    if objects[i].valid then objects[i].destroy() end
    objects[i] = nil
  end
end

function M.clear(ps)
  if ps.overlays then trim(ps.overlays, 0) end
end

local function in_range(point, origin, radius2)
  if not point then return false end
  local x, y = point.x or point[1], point.y or point[2]
  if not (x and y) then return false end
  local dx, dy = x - origin.x, y - origin.y
  return dx * dx + dy * dy <= radius2
end

local function visible(prim, origin, radius2)
  if not prim.color then return false end
  if prim.type == "line" and prim.from and prim.to then
    return in_range(prim.from, origin, radius2) or in_range(prim.to, origin, radius2)
  elseif prim.type == "rectangle" and prim.left_top and prim.right_bottom then
    return in_range(prim.left_top, origin, radius2) or in_range(prim.right_bottom, origin, radius2)
  elseif prim.type == "circle" and prim.radius then
    return in_range(prim.target, origin, radius2)
  end
  return false
end

local function draw(obj, prim, player, surface)
  local kind = prim.type
  local ground = prim.draw_on_ground
  if ground == nil then ground = kind ~= "line" end
  -- LuaRenderObject geometry is writable. A changing path doesn't require
  -- destroying and allocating the entire network once per second.
  local reuse = obj and obj.valid and obj.type == kind and obj.surface == surface
  if not reuse then
    if obj and obj.valid then obj.destroy() end
    obj = { surface = surface, players = { player }, forces = { player.force } }
  end
  obj.color = prim.color
  obj.width = prim.width or 2
  obj.draw_on_ground = ground
  if kind == "line" then
    obj.from, obj.to = prim.from, prim.to
    if not reuse then return rendering.draw_line(obj) end
  elseif kind == "rectangle" then
    obj.left_top, obj.right_bottom = prim.left_top, prim.right_bottom
    obj.filled = prim.filled == true
    if not reuse then return rendering.draw_rectangle(obj) end
  else
    obj.target, obj.radius = prim.target, prim.radius
    obj.filled = prim.filled == true
    if not reuse then return rendering.draw_circle(obj) end
  end
  return obj
end

function M.sync(player, ps, entity, modules, order)
  local prefs = player.mod_settings
  if not prefs["er-show-selection-overlays"].value then
    M.clear(ps)
    return
  end
  local origin, surface = entity.position, entity.surface
  local radius2 = (prefs["er-overlay-range"].value + 4) ^ 2
  local objects = ps.overlays
  local n = 0
  -- Keep the exact pinned machine identifiable among identical neighbours,
  -- including devices with no domain-specific drawing of their own.
  if ps.pinned_unit == entity.unit_number then
    local box = entity.selection_box
    n = 1
    objects[1] = draw(objects[1], {
      type = "rectangle", left_top = box.left_top, right_bottom = box.right_bottom,
      color = { 1, 0.78, 0.32, 0.65 }, width = 1.5, draw_on_ground = false
    }, player, surface)
  end
  -- Shared machines may have overlays from several domains.
  for _, name in ipairs(order) do
    local mod = modules[name]
    if mod and mod.get_selection_overlay then
      local list = mod.get_selection_overlay(entity)
      for _, prim in ipairs(list or {}) do
        if visible(prim, origin, radius2) then
          n = n + 1
          objects[n] = draw(objects[n], prim, player, surface)
          if n == LIMIT then break end
        end
      end
    end
    if n == LIMIT then break end
  end
  trim(objects, n)
end

return M
