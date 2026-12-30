-- Main Menu Simulation 2: Continuous Metallurgy, Reflux Chemistry & Counterflow Cryogenics
-- Self-contained init_file (no require available in Factorio simulation console chunks).

local surface = game.surfaces[1]
local force = game.forces["player"]
force.research_all_technologies()

surface.daytime = 0.08
surface.freeze_daytime = true
surface.request_to_generate_chunks({ 0, 0 }, 3)
surface.force_generate_chunk_requests()

for _, e in ipairs(surface.find_entities({ { -36, -24 }, { 36, 24 } })) do
  if e.type ~= "character" then
    e.destroy()
  end
end

-- Concrete industrial courtyard with hazard striping down the central avenue
local tiles = {}
for x = -34, 34 do
  for y = -22, 22 do
    local tname = "refined-concrete"
    if x == -2 or x == 0 then
      tname = "hazard-concrete-left"
    elseif x < -22 or x > 24 or y < -14 or y > 14 then
      tname = "concrete"
    end
    tiles[#tiles + 1] = { name = tname, position = { x, y } }
  end
end
surface.set_tiles(tiles)

local function place(spec)
  spec.force = spec.force or force
  spec.raise_built = true
  local e = surface.create_entity(spec)
  assert(e and e.valid, string.format("sim_metallurgy_cryo: failed to place %s at (%.1f, %.1f)", spec.name, spec.position[1], spec.position[2]))
  return e
end

-- Off-screen power source + clean non-overlapping substation coverage
local pwr = place({ name = "electric-energy-interface", position = { -28.5, 16.5 } })
pwr.electric_buffer_size = 5e8
pwr.power_production = 2e8 / 60
pwr.power_usage = 0
pwr.energy = 5e8

for _, pos in ipairs({
  { -24, 10 }, { -12, 10 }, { 0, 10 }, { 12, 10 }, { 22, 10 },
  { -16, -2 }, { 0, -2 }, { 12, -2 }, { 22, -2 }
}) do
  place({ name = "substation", position = pos })
end

-- ============================================================================
-- WEST WING: Continuous Metallurgy (Separate Iron & Copper Molten Buses -> Casting & Rolling)
-- ============================================================================
-- Iron Blast Furnace (4x4 at -15, 4 -> x in [-17,-13], y in [2,6])
local bf1 = place({ name = "er-blast-furnace", position = { -15.0, 4.0 } })
bf1.set_recipe("er-melt-iron-ore")
bf1.insert({ name = "iron-ore", count = 200 })
bf1.temperature = 720
local eh1 = place({ name = "er-electric-heater", position = { -15.0, 7.0 } })
eh1.temperature = 780
place({ name = "er-electric-fan", position = { -19.0, 5.0 }, direction = defines.direction.east })

local ore_iron = place({ name = "infinity-chest", position = { -18.5, 2.5 } })
ore_iron.set_infinity_container_filter(1, { name = "iron-ore", count = 200, mode = "at-least" })
place({ name = "fast-inserter", position = { -17.5, 2.5 }, direction = defines.direction.west })

-- Copper Blast Furnace (4x4 at -8, 4 -> x in [-10,-6], y in [2,6])
local bf2 = place({ name = "er-blast-furnace", position = { -8.0, 4.0 } })
bf2.set_recipe("er-melt-copper-ore")
bf2.insert({ name = "copper-ore", count = 200 })
bf2.temperature = 720
local eh2 = place({ name = "er-electric-heater", position = { -8.0, 7.0 } })
eh2.temperature = 780

local ore_cu = place({ name = "infinity-chest", position = { -11.5, 5.5 } })
ore_cu.set_infinity_container_filter(1, { name = "copper-ore", count = 200, mode = "at-least" })
place({ name = "fast-inserter", position = { -10.5, 5.5 }, direction = defines.direction.west })

-- Separate Molten Pools connected cleanly to Blast Furnaces AND their own Casting Buses
place({ name = "er-molten-pool", position = { -15.5, 0.5 } }) -- iron pool (x in [-17,-14], y in [-1,2])
place({ name = "er-molten-pool", position = {  -8.5, 0.5 } }) -- copper pool (x in [-10,-7], y in [-1,2])

-- Iron Casting Bus (c1 at -15.5, c2 at -12.5) fed directly from iron molten pool
local c1 = place({ name = "er-casting-machine", position = { -15.5, -3.5 } })
local c2 = place({ name = "er-casting-machine", position = { -12.5, -3.5 } })
c1.set_recipe("er-cast-iron-gear")
c2.set_recipe("er-cast-iron-plate")
place({ name = "pipe", position = { -15.5, -1.5 } })
place({ name = "pipe", position = { -16.5, -1.5 } })
place({ name = "pipe", position = { -17.5, -1.5 } })
place({ name = "pipe", position = { -17.5, -2.5 } })
place({ name = "pipe", position = { -17.5, -3.5 } })

-- 1-tile air gap at x = -10.5 keeps iron & copper casting buses strictly isolated!
-- Copper Casting Bus (c3 at -8.5, c4 at -5.5) fed directly from copper molten pool
local c3 = place({ name = "er-casting-machine", position = { -8.5, -3.5 } })
local c4 = place({ name = "er-casting-machine", position = { -5.5, -3.5 } })
c3.set_recipe("er-cast-copper-plate")
c4.set_recipe("er-cast-copper-cable")
place({ name = "pipe", position = { -8.5, -1.5 } })
place({ name = "pipe", position = { -7.5, -1.5 } })
place({ name = "pipe", position = { -6.5, -1.5 } })
place({ name = "pipe", position = { -5.5, -1.5 } })
place({ name = "pipe", position = { -4.5, -1.5 } })
place({ name = "pipe", position = { -3.5, -1.5 } })
place({ name = "pipe", position = { -3.5, -2.5 } })
place({ name = "pipe", position = { -3.5, -3.5 } })

-- Shaft-driven Rolling Mills powered by Electric Motor (y = -9.5)
place({ name = "er-electric-motor", position = { -14.5, -9.5 } })
local rm1 = place({ name = "er-rolling-mill", position = { -11.5, -9.5 } })
local rm2 = place({ name = "er-rolling-mill", position = {  -8.5, -9.5 } })
rm1.set_recipe("er-roll-steel-plate")
rm2.set_recipe("er-roll-steel-plate")
local ms1 = place({ name = "infinity-pipe", position = { -11.5, -11.5 } })
ms1.set_infinity_pipe_filter({ name = "er-molten-steel", percentage = 1.0, temperature = 1600, mode = "at-least" })
local ms2 = place({ name = "infinity-pipe", position = {  -8.5, -11.5 } })
ms2.set_infinity_pipe_filter({ name = "er-molten-steel", percentage = 1.0, temperature = 1600, mode = "at-least" })

-- Moving showcase fast belts carrying freshly cast gears, plates & rolled steel
for bx = -16.5, -3.5, 1 do
  place({ name = "fast-transport-belt", position = { bx, -6.5 }, direction = defines.direction.east })
end
for by = -6.5, 8.5, 1 do
  place({ name = "fast-transport-belt", position = { -2.5, by }, direction = defines.direction.south })
end
local met_sink = place({ name = "infinity-chest", position = { -2.5, 10.5 } })
met_sink.remove_unfiltered_items = true
place({ name = "fast-inserter", position = { -2.5, 9.5 }, direction = defines.direction.north })

for _, x in ipairs({ -15.5, -12.5, -8.5, -5.5 }) do
  place({ name = "fast-inserter", position = { x, -5.5 }, direction = defines.direction.south })
end
for _, x in ipairs({ -11.5, -8.5 }) do
  place({ name = "fast-inserter", position = { x, -7.5 }, direction = defines.direction.north })
end

-- ============================================================================
-- EAST WING: Reflux Chemistry & Multi-Stage Counterflow Cryogenics
-- ============================================================================
-- Reflux Distillation Stage + East Heat Source (zero collision with south condenser!)
local d1 = place({ name = "er-distillation-stage", position = { 3.5, -3.5 }, direction = defines.direction.north })
d1.set_recipe("er-distill-crude-light-bias")
d1.temperature = 420
local d_hp = place({ name = "er-heat-pipe", position = { 5.5, -3.5 } })
d_hp.temperature = 460
local dh = place({ name = "er-electric-heater", position = { 7.0, -3.0 } })
dh.temperature = 480

local oil_in = place({ name = "infinity-pipe", position = { 1.5, -3.5 } })
oil_in.set_infinity_pipe_filter({ name = "crude-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
for ox = 2.5, 4.5, 1 do
  local vo = place({ name = "infinity-pipe", position = { ox, -5.5 } })
  vo.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" })
end

local rc = place({ name = "er-reflux-condenser", position = { 3.5, -0.5 }, direction = defines.direction.north })
rc.set_recipe("er-condense-reflux-cryo")
local lo_in = place({ name = "infinity-pipe", position = { 3.5, 1.5 } })
lo_in.set_infinity_pipe_filter({ name = "light-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
local rc_cl = place({ name = "infinity-pipe", position = { 1.5, -0.5 } })
rc_cl.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -40, mode = "at-least" })

-- 3-Stage Counterflow Heat Exchanger Bank (300C <-> 0C)
place({ name = "er-heat-exchanger", position = { 11.5, -4.5 }, direction = defines.direction.north })
place({ name = "er-heat-exchanger", position = { 14.5, -4.5 }, direction = defines.direction.north })
place({ name = "er-heat-exchanger", position = { 17.5, -4.5 }, direction = defines.direction.north })
local hx_hot = place({ name = "infinity-pipe", position = { 9.5, -5.5 } })
hx_hot.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 300, mode = "at-least" })
local hx_cold = place({ name = "infinity-pipe", position = { 19.5, -3.5 } })
hx_cold.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 0, mode = "at-least" })
place({ name = "pipe", position = { 19.5, -5.5 } })
place({ name = "pipe", position = {  9.5, -3.5 } })

-- Two Active Heat Pumps chilling coolant + Two Blown Cooling Towers rejecting heat (spaced so I/O pipes never touch)
for _, hx in ipairs({ 10.5, 17.5 }) do
  local hp = place({ name = "er-heat-pump", position = { hx, 1.5 } })
  hp.set_recipe("er-heat-pump-chill")
  local hpi = place({ name = "infinity-pipe", position = { hx - 2.0, 0.5 } })
  hpi.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" })
  local hpc = place({ name = "infinity-pipe", position = { hx + 2.0, 0.5 } })
  hpc.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
  local hph = place({ name = "infinity-pipe", position = { hx + 2.0, 2.5 } })
  hph.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })

  local ct = place({ name = "er-cooling-tower", position = { hx, 6.5 } })
  ct.set_recipe("er-cooling-tower-reject")
  local cti = place({ name = "infinity-pipe", position = { hx - 2.0, 6.5 } })
  cti.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 200, mode = "at-least" })
  local cto = place({ name = "infinity-pipe", position = { hx, 8.5 } })
  cto.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
end
place({ name = "er-electric-fan", position = { 6.0, 6.5 }, direction = defines.direction.east })

if game.simulation then
  game.simulation.camera_surface_index = surface.index
  game.simulation.camera_position = { 1.0, 0.0 }
  game.simulation.camera_zoom = 0.80
  game.simulation.camera_alt_info = false
  game.simulation.camera_show_alerts = false
end
game.tick_paused = false
