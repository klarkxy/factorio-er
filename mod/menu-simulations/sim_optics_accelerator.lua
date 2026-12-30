-- Main Menu Simulation 3: Dusk Optics, Electromagnetism, Superconducting Particle Ring & Joint Trial Hub
-- Self-contained init_file (no require available in Factorio simulation console chunks).

local surface = game.surfaces[1]
local force = game.forces["player"]
force.research_all_technologies()

-- Atmospheric industrial dusk so laser beams, particle ring pulses, and lamps shine vividly
surface.daytime = 0.36
surface.freeze_daytime = true
surface.request_to_generate_chunks({ 0, 0 }, 3)
surface.force_generate_chunk_requests()

for _, e in ipairs(surface.find_entities({ { -36, -24 }, { 36, 24 } })) do
  if e.type ~= "character" then
    e.destroy()
  end
end

-- High-tech concrete deck with hazard perimeter around the Accelerator Ring & Hub
local tiles = {}
for x = -34, 34 do
  for y = -22, 22 do
    local tname = "refined-concrete"
    if (x == -2 or x == 19) and y >= -12 and y <= 8 then
      tname = "hazard-concrete-left"
    elseif (y == -12 or y == 8) and x >= -2 and x <= 19 then
      tname = "hazard-concrete-left"
    end
    tiles[#tiles + 1] = { name = tname, position = { x, y } }
  end
end
surface.set_tiles(tiles)

local function place(spec)
  spec.force = spec.force or force
  spec.raise_built = true
  local e = surface.create_entity(spec)
  assert(e and e.valid, string.format("sim_optics_accelerator: failed to place %s at (%.1f, %.1f)", spec.name, spec.position[1], spec.position[2]))
  return e
end

-- Off-screen power source + full non-overlapping substation network
local pwr = place({ name = "electric-energy-interface", position = { -28.5, 16.5 } })
pwr.electric_buffer_size = 1e9
pwr.power_production = 5e8 / 60
pwr.power_usage = 0
pwr.energy = 1e9

for _, pos in ipairs({
  { -24, 12 }, { -22, 0 }, { -16, -11 }, { -4, 7 }, { -4, -9 },
  { 8, -14 }, { 13, 11 }, { 14, -2 }, { 22, -6 }, { 22, 6 }
}) do
  place({ name = "substation", position = pos })
end

-- Warm architectural dusk lamps
for _, lpos in ipairs({
  { -19.5, -9.5 }, { -8.5, -9.5 }, { -8.5, 9.5 }, { -19.5, 9.5 },
  { -2.5, -10.5 }, { 19.5, -10.5 }, { 19.5, 6.5 }, { -2.5, 6.5 },
  { 4.5, -5.5 }, { 12.5, -5.5 }, { 12.5, 0.5 }, { 4.5, 0.5 }
}) do
  place({ name = "small-lamp", position = lpos })
end

-- ============================================================================
-- WEST WING: Directed Industrial Laser Optics + Electromagnetism
-- ============================================================================
-- Top laser line: Emitter East -> Mirror (\) South -> Splitter -> Focused Processor & Thermal Absorber
place({ name = "er-laser-emitter", position = { -19.5, -7.5 }, direction = defines.direction.east })
place({ name = "er-optical-mirror", position = { -11.5, -7.5 }, direction = defines.direction.east })
place({ name = "er-beam-splitter", position = { -11.5, -1.5 }, direction = defines.direction.south })
place({ name = "er-focusing-lens", position = { -11.5,  2.5 }, direction = defines.direction.south })

local proc = place({ name = "er-optical-processor", position = { -11.5, 6.5 } })
proc.set_recipe("er-optical-precision-frame")
proc.insert({ name = "steel-plate", count = 200 })
proc.insert({ name = "copper-plate", count = 200 })
proc.insert({ name = "advanced-circuit", count = 200 })
-- Processor occupies y in [5, 8]: inserter at y=8.5 picks north (7.5 inside proc) and drops south (9.5 chest)
place({ name = "fast-inserter", position = { -11.5, 8.5 }, direction = defines.direction.north })
local proc_out = place({ name = "infinity-chest", position = { -11.5, 9.5 } })
proc_out.remove_unfiltered_items = true

-- West split branch -> Optical Thermal Absorber heating glowing heat pipes
place({ name = "er-optical-absorber", position = { -16.0, -2.0 } })
for hx = -18.5, -15.5, 1 do
  local hp = place({ name = "er-heat-pipe", position = { hx, -0.5 } })
  hp.temperature = 580
end

-- Second laser line feeding Optical PV via mirror bounce (zero substation overlap!)
place({ name = "er-laser-emitter", position = { -19.5, 3.5 }, direction = defines.direction.east })
place({ name = "er-optical-mirror", position = { -15.5, 3.5 }, direction = defines.direction.east })
place({ name = "er-optical-pv", position = { -16.0, 7.0 } })

-- Electromagnetism bay: Magnet Pole powering Magnetic Sorter & Induction Heater
place({ name = "er-magnet-pole", position = { -6.0, -1.0 } })
local sorter = place({ name = "er-magnetic-sorter", position = { -6.5, -5.5 } })
sorter.set_recipe("er-mag-superconducting-wire")
sorter.insert({ name = "copper-cable", count = 200 })
sorter.insert({ name = "plastic-bar", count = 200 })
sorter.insert({ name = "steel-plate", count = 200 })
local ind = place({ name = "er-induction-heater", position = { -6.5, 3.5 } })
ind.insert({ name = "iron-ore", count = 200 })

-- ============================================================================
-- EAST/CENTER SHOWCASE: Superconducting Particle Accelerator Ring + Joint Trial Hub
-- ============================================================================
-- Closed 4-magnet rectangular ring: x in [0.5, 16.5], y in [-8.5, 3.5]
place({ name = "er-bending-magnet",     position = {  0.5, -8.5 }, direction = defines.direction.east  })
place({ name = "er-particle-injector",  position = {  4.5, -8.5 }, direction = defines.direction.east  })
place({ name = "er-accelerator-cavity", position = {  8.5, -8.5 }, direction = defines.direction.east  })
place({ name = "er-beam-extractor",     position = { 12.5, -8.5 }, direction = defines.direction.north })
place({ name = "er-bending-magnet",     position = { 16.5, -8.5 }, direction = defines.direction.south })

place({ name = "er-accelerator-cavity", position = { 16.5, -2.5 }, direction = defines.direction.south })

place({ name = "er-bending-magnet",     position = { 16.5,  3.5 }, direction = defines.direction.west  })
place({ name = "er-accelerator-cavity", position = { 12.5,  3.5 }, direction = defines.direction.west  })
place({ name = "er-beam-extractor",     position = {  8.5,  3.5 }, direction = defines.direction.south })
place({ name = "er-accelerator-cavity", position = {  4.5,  3.5 }, direction = defines.direction.west  })
place({ name = "er-bending-magnet",     position = {  0.5,  3.5 }, direction = defines.direction.north })

-- Two High-Energy Particle Targets tapped off the ring
local tgt_n = place({ name = "er-particle-target", position = { 12.5, -13.5 } })
tgt_n.set_recipe("er-beam-high-energy-matrix")
tgt_n.insert({ name = "er-precision-frame", count = 100 })
tgt_n.insert({ name = "er-superconducting-wire", count = 200 })
tgt_n.insert({ name = "processing-unit", count = 100 })

local tgt_s = place({ name = "er-particle-target", position = { 8.5, 8.5 } })
tgt_s.set_recipe("er-beam-engineering-data")
tgt_s.insert({ name = "er-high-energy-matrix", count = 100 })
tgt_s.insert({ name = "processing-unit", count = 100 })
tgt_s.insert({ name = "advanced-circuit", count = 100 })

-- 4 Chilled Superconducting Coils flanking all 4 bending magnets (10 T field -> 500 MeV ring!)
for _, cpos in ipairs({ { 0.0, -12.0 }, { 16.0, -12.0 }, { 16.0, 7.0 }, { 0.0, 7.0 } }) do
  local coil = place({ name = "er-superconducting-coil", position = cpos })
  coil.set_recipe("er-cryo-coil-cooling")
  local ip = place({ name = "infinity-pipe", position = { cpos[1] - 1.5, cpos[2] + 0.5 } })
  ip.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -50, mode = "at-least" })
  local op = place({ name = "infinity-pipe", position = { cpos[1] + 1.5, cpos[2] + 0.5 } })
  op.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
end

-- Central 5x5 Ground Joint-Run Trial Hub running inside the superconducting ring!
-- Hub occupies x in [6, 11], y in [-5, 0].
-- North inserters at y=-5.5 (dir=north: pick north y=-6.5 chest -> drop south y=-4.5 hub)
-- South inserters at y=+0.5 (dir=south: pick south y=+1.5 chest -> drop north y=-0.5 hub)
local hub = place({ name = "er-joint-trial-hub", position = { 8.5, -2.5 } })
hub.set_recipe("er-joint-trial-tier-1")

local hub_inputs = {
  { name = "iron-plate",            x =  6.5, y = -6.5, iy = -5.5, dir = defines.direction.north },
  { name = "copper-plate",          x =  7.5, y = -6.5, iy = -5.5, dir = defines.direction.north },
  { name = "steel-plate",           x =  9.5, y = -6.5, iy = -5.5, dir = defines.direction.north },
  { name = "iron-gear-wheel",       x = 10.5, y = -6.5, iy = -5.5, dir = defines.direction.north },
  { name = "er-precision-frame",    x =  6.5, y =  1.5, iy =  0.5, dir = defines.direction.south },
  { name = "processing-unit",       x =  7.5, y =  1.5, iy =  0.5, dir = defines.direction.south },
  { name = "er-high-energy-matrix", x =  9.5, y =  1.5, iy =  0.5, dir = defines.direction.south },
  { name = "er-engineering-data",   x = 10.5, y =  1.5, iy =  0.5, dir = defines.direction.south }
}
for _, s in ipairs(hub_inputs) do
  local ch = place({ name = "infinity-chest", position = { s.x, s.y } })
  ch.set_infinity_container_filter(1, { name = s.name, count = 200, mode = "at-least" })
  place({ name = "fast-inserter", position = { s.x, s.iy }, direction = s.dir })
end
local h_steam = place({ name = "infinity-pipe", position = { 5.5, -3.5 } })
h_steam.set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 165, mode = "at-least" })
local h_cool = place({ name = "infinity-pipe", position = { 11.5, -3.5 } })
h_cool.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" })

if game.simulation then
  game.simulation.camera_surface_index = surface.index
  game.simulation.camera_position = { 0.0, -1.5 }
  game.simulation.camera_zoom = 0.78
  game.simulation.camera_alt_info = false
  game.simulation.camera_show_alerts = false
end
game.tick_paused = false
