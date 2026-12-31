-- Both the interactive range and the menu use these physical supply lines.
-- This file is also a simulation init_file, where require is unavailable.
local N, E, S, W = defines.direction.north, defines.direction.east, defines.direction.south, defines.direction.west
local M = {}

local function apron(surface, x, y, left)
  local tiles = {}
  for dx = left - 7, 25 do
    for dy = -12, 13 do
      local ax, ay = math.abs(dx), math.abs(dy)
      local tile = "concrete"
      if dy == 11 or dy == -11 or dx == left-6 or dx == 24 then tile = "stone-path" end
      if dx >= left-3 and dx <= left+3 and ay <= 8 then tile = "refined-concrete" end
      if dx > left+3 and dx < -6 and (ay == 3 or ay == 4) then tile = "stone-path" end
      if dx >= 9 and dx <= 15 and ay <= 4 then tile = "refined-concrete" end
      if ax <= 6 and ay <= 6 then
        tile = "refined-concrete"
        if (ax == 6 and ay >= 4) or (ay == 6 and ax >= 4) then
          tile = dx*dy > 0 and "refined-hazard-concrete-left" or "refined-hazard-concrete-right"
        end
      end
      tiles[#tiles+1] = {name = tile, position = {x + dx, y + dy}}
    end
  end
  surface.set_tiles(tiles)
end

-- Towers and bays are supplied only with ingredients. The launch pad has no
-- stock chest or script conveyor. Everything crosses a belt or the south pipe.
function M.build(surface, x, y, menu)
  local left = menu and -23 or -12
  apron(surface, x, y, left)
  local function put(name, dx, dy, direction)
    local e = assert(surface.create_entity{
      name = name, position = {x + dx, y + dy}, direction = direction or N,
      force = "player", raise_built = true
    }, "Launch range: " .. name)
    return e
  end
  -- The walkable range balances two stage lines against one conditioner.
  -- The menu runs faster so that the full ascent fits in one shot.
  local function equip(e, recipe, count)
    if recipe then e.set_recipe(recipe) end
    local modules = e.get_module_inventory()
    if menu then count = #modules end
    if count > 0 then
      local module = not menu and e.type == "rocket-silo" and "speed-module" or "speed-module-3"
      modules.insert{name = module, count = count}
    end
    return e
  end
  local function fluid(dx, dy, name)
    put("infinity-pipe", dx, dy).set_infinity_pipe_filter{
      name = name, mode = "at-least", percentage = 1
    }
  end
  local function stock(dx, dy, name)
    local box = put("infinity-chest", dx, dy)
    box.set_infinity_container_filter(1, {name = name, mode = "at-least", count = 40})
  end
  local function feed(dx, dy, sign, name)
    stock(dx, dy+sign, name)
    put("bulk-inserter", dx, dy, sign < 0 and N or S)
  end
  local function lane(start, finish, dy, sign)
    local pickup = sign > 0 and W or E
    put("fast-inserter", start, dy, pickup)
    for dx = start+sign, finish-sign, sign do
      put("fast-transport-belt", dx, dy, sign > 0 and E or W)
    end
    put("fast-inserter", finish, dy, pickup)
  end

  -- In the wider title view the west apron becomes a live receiving yard.
  -- Bend each belt into a different bay slot without crossing its neighbors.
  local function delivery(dx, sign, index, name)
    local row = 7 + index
    local inbound = sign < 0 and S or N
    stock(left-18, sign*row, name)
    local unload = put(index == 1 and "fast-inserter" or "inserter", left-17, sign*row, W)
    unload.inserter_stack_size_override = 1
    for bx = left-16, dx-1 do put("fast-transport-belt", bx, sign*row, E) end
    for by = row, 8, -1 do put("fast-transport-belt", dx, sign*by, inbound) end
    put("fast-inserter", dx, sign*7, sign < 0 and N or S)
  end

  local grid = put("electric-energy-interface", left - (menu and 17.5 or 5.5), 0.5)
  grid.electric_buffer_size, grid.power_production, grid.power_usage = 1e9, 8e7/60, 0
  grid.energy = 1e9
  put("substation", left+0.5, 0.5)
  put("substation", -7.5, 5.5)
  put("substation", 7.5, 5.5)
  put("substation", 21.5, 0.5)

  local pad = equip(put("er-launch-pad", 0, 0), nil, 1)
  -- Only the short menu shot opens partway through the first integration.
  -- In the sandbox the very first rocket also takes twenty real stages.
  if menu then pad.rocket_parts = 17 end
  for _, sign in ipairs({-1, 1}) do
    equip(put("er-rocket-assembly-bay", left, sign*4), "er-rocket-stage", 2)
    if menu then
      put("substation", left-12.5, sign*4.5)
      put("storage-tank", left-9, sign*4-1)
      fluid(left-11, sign*4-2, "lubricant")
      for dx = left-7, left-3 do put("pipe", dx, sign*4) end
    else
      fluid(left-3, sign*4, "lubricant")
    end
    for i, name in ipairs({"low-density-structure", "er-precision-frame", "steel-plate"}) do
      local dx = left + (i-2)*2
      if menu then delivery(dx, sign, i, name) else feed(dx, sign*7, sign, name) end
    end
    lane(left+3, -5, sign*3, 1)
  end
  -- Pull the payload bay two tiles inward for the title shot. Leave a
  -- longer, walkable loading line beside the sandbox's player landing.
  local payload_x = menu and 10 or 12
  equip(put("er-rocket-assembly-bay", payload_x, 0), "er-orbital-payload", 0)
  for i, name in ipairs({"low-density-structure", "er-precision-frame", "processing-unit", "solar-panel", "accumulator"}) do
    feed(payload_x-3+i, -3, -1, name)
  end
  feed(payload_x, 3, 1, "radar")
  lane(payload_x-3, 5, 1, -1)

  equip(put("er-propellant-umbilical", 0, 8), "er-condition-propellant", 2)
  fluid(-2, 7, "water")
  feed(0, 10, 1, "rocket-fuel")
  put("pipe", 0, 6)
  put("pipe", 0, 5)

  -- An independently switched telemetry station. The short poles cannot
  -- bridge the gap on their own. Opening the switch really disarms the pad.
  local control = put("er-launch-control-station", 10, -8)
  control.set_recipe("er-decode-orbital-telemetry")
  local source = put("small-electric-pole", 6, 0)
  local receiver = put("small-electric-pole", 8, -8)
  put("small-electric-pole", 12, -9)
  local switch = put("power-switch", menu and 6.5 or 7.5, -4.5)
  local wire = defines.wire_connector_id
  source.get_wire_connector(wire.pole_copper, true).connect_to(switch.get_wire_connector(wire.power_switch_left_copper, true))
  receiver.get_wire_connector(wire.pole_copper, true).connect_to(switch.get_wire_connector(wire.power_switch_right_copper, true))
  switch.power_switch_state = true
  put("fast-inserter", 12, -8, W)
  local samples = put("infinity-chest", 13, -8)
  for i, card in ipairs({"mechanical", "thermal", "material", "fluid", "chemical", "electrical"}) do
    samples.set_infinity_container_filter(i, {name = "er-card-" .. card, count = 20, mode = "at-most"})
  end

  put("cargo-landing-pad", 19.5, -5.5)
  put("bulk-inserter", 19, -1, N)
  local telemetry = put("infinity-chest", 19, 0)
  telemetry.set_infinity_container_filter(1, {name = "er-orbital-telemetry", count = 20, mode = "at-most"})

  -- The payload has native launch products, even with Space Age. Enable
  -- automatic orbit delivery before the first payload enters the silo.
  if pad.prototype.launch_to_space_platforms then pad.use_transitional_requests = false end
  pad.send_to_orbit_automatically = true
end

if not (game and game.simulation) then return M end

local s = game.surfaces[1]
s.request_to_generate_chunks({0, 0}, 2)
s.force_generate_chunk_requests()
s.daytime, s.freeze_daytime = 0.18, true
local area = {{-55, -26}, {55, 26}}
for _, e in ipairs(s.find_entities(area)) do if e.valid and e.type ~= "character" then e.destroy() end end
s.destroy_decoratives{area = area}
local tiles = {}
for x = -54, 54 do
  for y = -25, 25 do
    local shore = 15 + math.floor(1.5 * math.sin(x / 6))
    local tile = y < -shore and "water" or "grass-2"
    if y < -shore-3 then tile = "deepwater" end
    if math.abs(y) <= 13 then tile = "stone-path" end
    tiles[#tiles+1] = {name = tile, position = {x, y}}
  end
end
s.set_tiles(tiles)
game.forces.player.research_all_technologies()
-- Keep the pad on the right, the two assembly lines on the left, and
-- nothing taller than the moving belts underneath the central menu.
M.build(s, 11.5, 1.5, true)
game.simulation.camera_surface_index = s.index
game.simulation.camera_zoom = 0.85
game.simulation.camera_position = {0, 0}
game.simulation.camera_alt_info = false
game.simulation.camera_show_alerts = false
game.simulation.hide_cursor = true
game.tick_paused = false
