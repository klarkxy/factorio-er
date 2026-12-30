-- Main Menu Simulation 1: Riverside Early Thermal, Airflow & Steam-Mechanical Workshop
-- Self-contained init_file (no require available in Factorio simulation console chunks).

local surface = game.surfaces[1]
local force = game.forces["player"]
force.research_all_technologies()

surface.daytime = 0.05
surface.freeze_daytime = true
surface.request_to_generate_chunks({ 0, 0 }, 3)
surface.force_generate_chunk_requests()

-- Clear wild entities/trees in showcase arena
for _, e in ipairs(surface.find_entities({ { -36, -24 }, { 36, 24 } })) do
  if e.type ~= "character" then
    e.destroy()
  end
end

-- Lush riverside terrain + water channel (y in [-15, -9]) + stone industrial yard
local tiles = {}
for x = -34, 34 do
  for y = -22, 22 do
    local tname = ((x + y) % 5 == 0) and "grass-2" or "grass-1"
    if y >= -15 and y <= -9 then
      tname = (y >= -13 and y <= -11) and "deepwater" or "water"
    elseif y == -16 then
      tname = "sand-1"
    elseif x >= -16 and x <= 18 and y >= -4 and y <= 11 then
      tname = "stone-path"
    end
    tiles[#tiles + 1] = { name = tname, position = { x, y } }
  end
end
surface.set_tiles(tiles)

local function place(spec)
  spec.force = spec.force or force
  spec.raise_built = true
  return surface.create_entity(spec)
end

-- Subtle off-screen electric grid for showcase inserters/lamps
local pwr = place({ name = "electric-energy-interface", position = { -28.5, 16.5 } })
if pwr and pwr.valid then
  pwr.electric_buffer_size = 1e8
  pwr.power_production = 5e7 / 60
  pwr.power_usage = 0
  pwr.energy = 1e8
end
place({ name = "substation", position = { -24.0, 14.0 } })
place({ name = "substation", position = { -10.0, 14.0 } })
place({ name = "substation", position = {   6.0, 14.0 } })
place({ name = "substation", position = {  16.0, 14.0 } })
place({ name = "substation", position = {   6.0,  0.0 } })

-- 1. Two Shoreline Waterwheels along the south bank (water ends at y=-9 -> body at y=-7.5)
place({ name = "er-waterwheel", position = { -11.5, -7.5 }, direction = defines.direction.north })
place({ name = "er-waterwheel", position = {  -5.5, -7.5 }, direction = defines.direction.north })

-- Left waterwheel drives shafts south to a Blower aimed at the Combustion Chamber
for sy = -5.5, -2.5, 1 do
  place({ name = "er-shaft", position = { -11.5, sy }, direction = defines.direction.north })
end
place({ name = "er-blower", position = { -11.0, -1.0 }, direction = defines.direction.south })

-- Right waterwheel drives a Generator feeding local power poles + distant Motor/Drill
place({ name = "er-generator", position = { -2.5, -7.5 } })
place({ name = "small-electric-pole", position = { -2.5, -5.5 } })
place({ name = "small-electric-pole", position = {  4.5, -5.5 } })
place({ name = "small-electric-pole", position = { 11.5, -5.5 } })

-- 2. Combustion Chambers + live moving coal belt
local cc1 = place({ name = "er-combustion-chamber", position = { -11.5, 2.5 } })
local cc2 = place({ name = "er-combustion-chamber", position = { -11.5, 6.5 } })
if cc1 then cc1.insert({ name = "coal", count = 50 }); cc1.temperature = 620 end
if cc2 then cc2.insert({ name = "coal", count = 50 }); cc2.temperature = 580 end

local coal_src = place({ name = "infinity-chest", position = { -15.5, 0.5 } })
if coal_src then coal_src.set_infinity_container_filter(1, { name = "coal", count = 200, mode = "at-least" }) end
place({ name = "fast-inserter", position = { -15.5, 1.5 }, direction = defines.direction.north })
for by = 2.5, 7.5, 1 do
  place({ name = "transport-belt", position = { -15.5, by }, direction = defines.direction.south })
end
local coal_sink = place({ name = "infinity-chest", position = { -15.5, 8.5 } })
if coal_sink then coal_sink.remove_unfiltered_items = true end
place({ name = "fast-inserter", position = { -14.5, 2.5 }, direction = defines.direction.west })
place({ name = "fast-inserter", position = { -14.5, 6.5 }, direction = defines.direction.west })

-- 3. Glowing Heat-Pipe Main Bus (y = 2.5 & y = 6.5)
for hx = -9.5, 9.5, 1 do
  local hp1 = place({ name = "er-heat-pipe", position = { hx, 2.5 } })
  if hp1 then hp1.temperature = 560 end
end
for hy = 3.5, 5.5, 1 do
  local hpv = place({ name = "er-heat-pipe", position = { -9.5, hy } })
  if hpv then hpv.temperature = 550 end
end
for hx = -9.5, 9.5, 1 do
  if hx < -4.5 or (hx > -1.5 and hx < 0.5) or (hx > 3.5 and hx < 5.5) or hx > 8.5 then
    local hp2 = place({ name = "er-heat-pipe", position = { hx, 6.5 } })
    if hp2 then hp2.temperature = 520 end
  end
end

-- 4. Two Heat Boilers -> Two Steam Engines -> Flywheel -> 4 Mechanical Assemblers
local b1 = place({ name = "er-heat-boiler", position = { -5.5, 1.0 }, direction = defines.direction.north })
local b2 = place({ name = "er-heat-boiler", position = { -1.5, 1.0 }, direction = defines.direction.north })
if b1 then b1.temperature = 520 end
if b2 then b2.temperature = 520 end
place({ name = "pipe", position = { -3.5, 1.5 } })
local wp = place({ name = "infinity-pipe", position = { -7.5, 1.5 } })
if wp then wp.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" }) end

place({ name = "er-steam-engine", position = { -5.5, -1.5 }, direction = defines.direction.north })
place({ name = "er-shaft", position = { -3.5, -1.5 }, direction = defines.direction.east })
place({ name = "er-steam-engine", position = { -1.5, -1.5 }, direction = defines.direction.north })
place({ name = "er-flywheel", position = { 1.5, -1.5 }, direction = defines.direction.north })

local asm_recipes = {
  { x =  4.5, recipe = "iron-gear-wheel", ing = "iron-plate" },
  { x =  7.5, recipe = "pipe",            ing = "iron-plate" },
  { x = 10.5, recipe = "iron-gear-wheel", ing = "iron-plate" },
  { x = 13.5, recipe = "iron-stick",      ing = "iron-plate" }
}
-- Live input belt north of assemblers (y = -4.5) and output belt south (y = 1.5 -> east)
local plate_src = place({ name = "infinity-chest", position = { 2.5, -4.5 } })
if plate_src then plate_src.set_infinity_container_filter(1, { name = "iron-plate", count = 200, mode = "at-least" }) end
place({ name = "fast-inserter", position = { 3.5, -4.5 }, direction = defines.direction.west })
for bx = 4.5, 15.5, 1 do
  place({ name = "transport-belt", position = { bx, -4.5 }, direction = defines.direction.east })
  place({ name = "transport-belt", position = { bx,  1.5 }, direction = defines.direction.east })
end
local out_sink1 = place({ name = "infinity-chest", position = { 17.5, 1.5 } })
if out_sink1 then out_sink1.remove_unfiltered_items = true end
place({ name = "fast-inserter", position = { 16.5, 1.5 }, direction = defines.direction.west })

for _, spec in ipairs(asm_recipes) do
  local a = place({ name = "er-mechanical-assembler", position = { spec.x, -1.5 } })
  if a then
    a.set_recipe(spec.recipe)
    a.insert({ name = spec.ing, count = 40 })
  end
  place({ name = "fast-inserter", position = { spec.x, -3.5 }, direction = defines.direction.north })
  place({ name = "fast-inserter", position = { spec.x,  0.5 }, direction = defines.direction.north })
end

-- 5. Three Central Smelters + Thermal Accumulator + Waste Heat Recoverer + Cooling Fins
local smelter_xs = { -3.5, 1.5, 6.5 }
local ore_src = place({ name = "infinity-chest", position = { -7.5, 9.5 } })
if ore_src then ore_src.set_infinity_container_filter(1, { name = "iron-ore", count = 200, mode = "at-least" }) end
place({ name = "fast-inserter", position = { -6.5, 9.5 }, direction = defines.direction.west })
for bx = -5.5, 8.5, 1 do
  place({ name = "transport-belt", position = { bx, 9.5 }, direction = defines.direction.east })
  place({ name = "transport-belt", position = { bx, 3.5 }, direction = defines.direction.east })
end
local plate_sink = place({ name = "infinity-chest", position = { 10.5, 3.5 } })
if plate_sink then plate_sink.remove_unfiltered_items = true end
place({ name = "fast-inserter", position = { 9.5, 3.5 }, direction = defines.direction.west })

for _, sx in ipairs(smelter_xs) do
  local sm = place({ name = "er-central-smelter", position = { sx, 6.5 } })
  if sm then
    sm.temperature = 500
    sm.insert({ name = "iron-ore", count = 50 })
  end
  place({ name = "fast-inserter", position = { sx, 8.5 }, direction = defines.direction.south })
  place({ name = "fast-inserter", position = { sx, 4.5 }, direction = defines.direction.south })
end

local acc = place({ name = "er-thermal-accumulator", position = { 11.5, 6.5 } })
if acc then acc.temperature = 520 end
place({ name = "er-waste-heat-recoverer", position = { 1.0, 11.0 } })
place({ name = "er-heat-pipe", position = { 2.5, 11.5 } })
place({ name = "er-cooling-fin", position = { 3.5, 11.5 } })
place({ name = "er-cooling-fin", position = { 4.5, 11.5 } })

-- 6. Mechanical Mining Drill patch on the eastern edge
for ox = 17, 20 do
  for oy = 5, 8 do
    surface.create_entity({ name = "iron-ore", position = { ox, oy }, amount = 50000 })
  end
end
place({ name = "er-electric-motor", position = { 15.5, 6.5 } })
place({ name = "er-mechanical-drill", position = { 18.5, 6.5 }, direction = defines.direction.north })
for by = 4.5, 3.5, -1 do
  place({ name = "transport-belt", position = { 18.5, by }, direction = defines.direction.north })
end
local ore_sink = place({ name = "infinity-chest", position = { 18.5, 1.5 } })
if ore_sink then ore_sink.remove_unfiltered_items = true end
place({ name = "fast-inserter", position = { 18.5, 2.5 }, direction = defines.direction.south })

-- Configure simulation camera
if game.simulation then
  game.simulation.camera_surface_index = surface.index
  game.simulation.camera_position = { 1.0, 0.5 }
  game.simulation.camera_zoom = 0.85
  game.simulation.camera_alt_info = false
  game.simulation.camera_show_alerts = false
end
game.tick_paused = false
