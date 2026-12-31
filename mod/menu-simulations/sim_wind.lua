-- This file is both a scenario module and a self-contained menu init_file.
-- Simulation console commands cannot require modules. Keep the plant identical.
local N, E, S, W = defines.direction.north, defines.direction.east, defines.direction.south, defines.direction.west
local M = { study = "er-infinite-mechanical-drive" }

function M.research(force)
  local drive = force.technologies[M.study]
  if drive.researched then drive.researched = false end
  force.add_research(drive)
end

-- A few pockets of native trees soften the cleared edges. Leave the
-- foreground and all approaches to the machinery open.
function M.grove(surface, x, y)
  for i, offset in ipairs({{-2.3, 0.7}, {-1, -1.8}, {0, 0}, {1.6, 1.2}, {2.9, -1}}) do
    local tree = {name = i % 2 == 0 and "tree-02" or "tree-05", position = {x + offset[1], y + offset[2]}}
    if surface.can_place_entity(tree) then surface.create_entity(tree) end
  end
end

-- Positions are tile offsets from the middle of the service aisle.
function M.build(surface, x, y)
  local function put(name, dx, dy, direction)
    local e = assert(surface.create_entity{
      name = name, position = {x + dx, y + dy}, direction = direction or N,
      force = "player", raise_built = true
    }, "Wind workshop: " .. name)
    return e
  end
  local function stock(dx, dy, name, outlet)
    put("infinity-chest", dx, dy).set_infinity_container_filter(1, {
      name = name, count = 20, mode = outlet and "at-most" or "at-least"
    })
  end
  local function shaft(dx, dy) put("er-shaft", dx, dy) end
  local function arm(dx, dy, dir) put("er-mechanical-inserter", dx, dy, dir) end
  local function press(dx, dy, recipe)
    local e = put("er-mechanical-assembler", dx, dy)
    e.set_recipe(recipe)
    return e
  end

  -- Light stone under the machine beds, darker drive galleries and two
  -- exposed ore patches. The short hazard stripes mark only the hot crossing.
  local tiles = {}
  for dx = -12, 12 do
    for dy = -10, 12 do
      local ax = math.abs(dx)
      local bed = ax <= 6 or math.abs(dy + 8) <= 2 or math.abs(dy - 2) <= 2 or dy >= 6
      local tile = bed and "stone-path" or "grass-2"
      if ax >= 8 and ax <= 11 and dy >= -6 and dy < 1 then tile = "concrete" end
      if dy >= -3 and dy <= -1 and ax <= 5 then tile = "refined-concrete" end
      if dy == 0 and ax <= 2 then tile = "hazard-concrete-left" end
      if dy < -5 and ax >= 2 and ax <= 6 then tile = "dirt-5" end
      tiles[#tiles+1] = {name = tile, position = {x + dx, y + dy}}
    end
  end
  surface.set_tiles(tiles)

  -- Each upper mill turns a drill and its own two rows of take-off arms.
  -- The west clutch stops just the west drill. The other line keeps moving.
  for _, d in ipairs({-1, 1}) do
    for ox = -2, 2 do
      for oy = -2, 2 do
        if math.abs(ox) + math.abs(oy) < 4 then
          surface.create_entity{
            name = "iron-ore", position = {x + d * 4 + ox, y - 8 + oy}, amount = 50000
          }
        end
      end
    end
    put("er-windmill", d*10, -8)
    shaft(d*8, -8)
    put(d < 0 and "er-clutch" or "er-shaft", d*7, -8)
    shaft(d*6, -8)
    put("er-mechanical-drill", d*4, -8, S)
    for dy = -6, -5 do put("transport-belt", d*4, dy, S) end
    for dy = -6, 0 do shaft(d*10, dy) end
    for dx = 5, 9 do
      shaft(d*dx, -4)
      shaft(d*dx, 0)
    end
    arm(d*4, -4, N)

    -- Start with a hot bed and a small working inventory. After that, only
    -- the drills supply ore. One arm takes plates straight to the press.
    local furnace = put("er-central-smelter", d*4, -2)
    furnace.temperature = 505
    furnace.insert{name = "iron-ore", count = 2}
    put("er-heat-pipe", d*2, -2).temperature = 525
    arm(d*4, 0, N)
    put("er-windmill", d*10, 2)
    for dx = 6, 8 do shaft(d*dx, 2) end
    local machine = press(d*4, 2, d < 0 and "iron-gear-wheel" or "er-iron-rod")
    machine.insert{name = "iron-plate", count = 2}

    for dx = (d > 0 and 6 or 5), 10 do shaft(d*dx, 4) end
    arm(d*4, 4, N)
    for dx = 1, 4 do put("transport-belt", d*dx, 5, d < 0 and E or W) end
    arm(d, 6, N)
  end
  -- The rod press produces a surplus. Keep samples instead of blocking it.
  arm(5, 4, N)
  stock(5, 5, "er-iron-rod", true)
  for dx = 1, 3 do shaft(dx, -4) end
  arm(0, -4, N)
  stock(0, -5, "coal")
  local chamber = put("er-combustion-chamber", 0, -2)
  chamber.temperature = 560
  chamber.insert{name = "coal", count = 5}

  -- Gears and rods meet at the card press. The lab's other disciplines
  -- arrive from the two southern supply boxes. No electric grid here.
  put("er-windmill", -6, 8, S)
  for dx = -6, -2 do shaft(dx, 6) end
  shaft(0, 6)
  for dx = -4, -2 do shaft(dx, 8) end
  local cards = press(0, 8, "er-card-mechanical")
  cards.insert{name = "iron-gear-wheel", count = 2}
  cards.insert{name = "er-iron-rod", count = 1}
  arm(2, 8, W)
  shaft(2, 9)
  put("er-windmill", 9, 8)
  shaft(6, 8)
  shaft(7, 8)
  local lab = put("er-research-center", 4, 8)
  for i, name in ipairs({"er-card-material", "er-card-fluid"}) do
    stock(3+i, 11, name)
    arm(3+i, 10, S)
    lab.insert{name = name, count = 1}
  end
  lab.insert{name = "er-card-mechanical", count = 2}
  for dx = 1, 9 do
    if dx ~= 4 and dx ~= 5 then shaft(dx, 10) end
  end
  arm(0, 10, N)
  stock(0, 11, "er-card-mechanical", true)
end

if not (game and game.simulation) then return M end

local s = game.surfaces[1]
s.request_to_generate_chunks({0, 0}, 2)
s.force_generate_chunk_requests()
s.daytime, s.freeze_daytime = 0.07, true
local area = {{-55, -26}, {55, 26}}
for _, e in ipairs(s.find_entities(area)) do if e.valid and e.type ~= "character" then e.destroy() end end
s.destroy_decoratives{area = area}
-- A quiet river down the middle leaves room for the menu. Both banks
-- carry the same chain, staggered by a few tiles along the current.
local tiles = {}
for x = -54, 54 do
  for y = -25, 25 do
    local bank = math.abs(x - math.floor(1.4 * math.sin(y * 0.16)))
    local tile = bank <= 1 and "deepwater" or bank <= 3 and "water" or bank == 4 and "sand-1" or "grass-1"
    if math.abs(x) <= 6 and y >= 0 and y <= 1 then tile = "stone-path" end
    if math.abs(y) >= 15 and math.abs(x) >= 9 then tile = "grass-2" end
    tiles[#tiles+1] = {name = tile, position = {x, y}}
  end
end
s.set_tiles(tiles)
game.forces.player.research_all_technologies()
M.build(s, -18.5, 0.5)
M.build(s, 18.5, -1.5)
for _, p in ipairs({{-35, -9}, {-33, 5}, {-24, -14}, {-10, -16}, {-16, 17},
                    {34, -5}, {35, 10}, {25, -16}, {12, 15}, {29, 15}}) do
  M.grove(s, p[1], p[2])
end
M.research(game.forces.player)
game.simulation.camera_surface_index = s.index
game.simulation.camera_zoom = 0.82
game.simulation.camera_position = {0, 0}
game.simulation.camera_alt_info = false
game.simulation.camera_show_alerts = false
game.simulation.hide_cursor = true
game.tick_paused = false
