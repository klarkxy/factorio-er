-- A working riverside mill. Bare shafts and two flywheels frame the
-- menu. The center is reserved for the low outfeed belts and the quay.
local surface = game.surfaces[1]
local N, E, S, W = defines.direction.north, defines.direction.east, defines.direction.south, defines.direction.west
local area = {{-55, -26}, {55, 26}}
surface.request_to_generate_chunks({0, 0}, 2)
surface.force_generate_chunk_requests()
surface.daytime, surface.freeze_daytime = 0.11, true
for _, e in ipairs(surface.find_entities(area)) do if e.valid and e.type ~= "character" then e.destroy() end end
surface.destroy_decoratives{area = area}
game.forces.player.research_all_technologies()

local tiles = {}
for x = -54, 54 do
  for y = -25, 25 do
    local ax = math.abs(x + 0.5)
    local tile = "grass-2"
    if y >= -8 and y <= 11 and ax < 27 then
      tile = ax < 4 and "stone-path" or "concrete"
      if y == -8 or y == 11 then tile = "stone-path" end
      if y >= 2 and y <= 8 and ax > 9 and ax <= 23 then tile = "refined-concrete" end
    elseif y <= -9 and y >= -17 + math.floor(1.8 * math.cos(x * 0.22)) then
      tile = (y >= -13 and y <= -11) and "deepwater" or "water"
    elseif y > 11 and y < 14 and ax < 32 then
      tile = "dirt-5"
    end
    tiles[#tiles+1] = {name = tile, position = {x, y}}
  end
end
surface.set_tiles(tiles)
for x = -40, 40, 3 do
  local tree = {name = "tree-02", position = {x + math.sin(x), -20 + math.cos(x * 0.45)}}
  if surface.can_place_entity(tree) then surface.create_entity(tree) end
end

-- The east wing draws copper wire and the west wing cuts gears. The waterwheels
-- drive the blower and generator. Only the boiler supplies steam to the mill.
local function workshop(d)
  local inward, pickup = d > 0 and W or E, d > 0 and E or W
  -- A four-tile central aisle plus the low outfeed keeps the lathe's
  -- carriage outside the center of the screen throughout the sweep.
  local function put(name, x, y, dir)
    local e = surface.create_entity{
      name = name, position = {d * (x + 2.5), y + 0.5},
      force = "player", direction = dir or N, raise_built = true
    }
    assert(e, "Steam quay: " .. name)
    return e
  end
  local function stock(x, y, item)
    local box = put("infinity-chest", x, y)
    if item then
      box.set_infinity_container_filter(1, {name = item, count = 40, mode = "at-least"})
    else
      box.remove_unfiltered_items = true
    end
  end
  local function heat(x, y)
    put("er-heat-pipe", x, y).temperature = 475
  end

  -- No free electricity. A common grid starts from two wheels per bank.
  put("er-waterwheel", 19, -7)
  put("er-waterwheel", 13, -7)
  for x = 15, 17 do put("er-shaft", x, -7) end
  put("er-shaft", 11, -7)
  put("er-generator", 9, -7)
  for _, at in ipairs({{7, -6}, {17, -4}, {22, 7}, {5, 7}}) do
    put("substation", at[1]-0.5, at[2]-0.5)
  end
  for y = -5, -3 do put("er-shaft", 19, y) end
  put("er-blower", 18.5, -1.5, S)

  local fire = put("er-combustion-chamber", 19, 2)
  fire.temperature = 565
  fire.insert{name = "coal", count = 10}
  stock(22, 2, "coal")
  put("fast-inserter", 21, 2, pickup)
  for x = 8, 17 do heat(x, 2) end
  put("er-heat-boiler", 15, 0.5).temperature = 455
  put("infinity-pipe", 13, 1).set_infinity_pipe_filter{
    name = "water", mode = "at-least", temperature = 15, percentage = 1
  }
  put("er-steam-engine", 15, -2)
  put("infinity-pipe", 15, -4).set_infinity_pipe_filter{
    name = "steam", mode = "at-most", temperature = 165, percentage = 0.5
  }
  put("er-flywheel", 12, -2)

  local metal = d > 0 and "copper" or "iron"
  local press = put("er-mechanical-assembler", 9, -2)
  press.set_recipe(d > 0 and "copper-cable" or "iron-gear-wheel")
  stock(9, -5, metal .. "-plate")
  put("er-precision-lathe", 6, -2).set_recipe("er-lathe-iron-rod")
  stock(6, -5, "steel-plate")
  for _, x in ipairs({6, 9}) do
    put("bulk-inserter", x, -4, N)
    put("bulk-inserter", x, 0, N)
  end
  -- A lathe makes six rods per cycle. Give it a second outlet so it
  -- cannot saturate the shared belt or starve the press of output space.
  put("bulk-inserter", 4, -2, pickup)
  stock(3, -2)
  for x = 2, 10 do put("fast-transport-belt", x, 1, inward) end
  put("bulk-inserter", 1, 1, pickup)
  stock(0, 1)

  -- The same heat main has three real furnace taps. Feed the near side
  -- of the moving ore line, unloading plates on the far side.
  stock(22, 9, metal .. "-ore")
  put("fast-inserter", 21, 9, pickup)
  for x = 8, 20 do put("transport-belt", x, 9, inward) end
  put("fast-inserter", 7, 9, pickup)
  stock(6, 9)
  for x = 9, 17, 4 do
    heat(x, 3)
    heat(x, 4)
    local furnace = put("er-central-smelter", x, 6)
    furnace.temperature = 465
    furnace.insert{name = metal .. "-ore", count = 4}
    put("fast-inserter", x, 8, S)
    put("fast-inserter", x-1, 4, S)
    stock(x-1, 3)
  end
end

workshop(-1)
workshop(1)
if game.simulation then
  game.simulation.camera_surface_index = surface.index
  game.simulation.camera_position = {0, 1}
  game.simulation.camera_zoom = 0.84
  game.simulation.camera_alt_info = false
  game.simulation.camera_show_alerts = false
  game.simulation.hide_cursor = true
end
game.tick_paused = false
