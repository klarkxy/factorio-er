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
  return surface.create_entity(spec)
end

-- Off-screen power source + clean substation coverage
local pwr = place({ name = "electric-energy-interface", position = { -28.5, 16.5 } })
if pwr and pwr.valid then
  pwr.electric_buffer_size = 5e8
  pwr.power_production = 2e8 / 60
  pwr.power_usage = 0
  pwr.energy = 5e8
end
for _, pos in ipairs({ { -24, 12 }, { -12, 10 }, { -12, -6 }, { 4, 10 }, { 4, -6 }, { 16, 10 }, { 16, -6 } }) do
  place({ name = "substation", position = pos })
end

-- ============================================================================
-- WEST WING: Continuous Metallurgy (Blast Furnaces -> Molten Pool -> Casting & Rolling)
-- ============================================================================
local bf1 = place({ name = "er-blast-furnace", position = { -14.0, 4.0 } })
local bf2 = place({ name = "er-blast-furnace", position = {  -8.0, 4.0 } })
if bf1 then bf1.set_recipe("er-melt-iron-ore");   bf1.insert({ name = "iron-ore",   count = 200 }); bf1.temperature = 720 end
if bf2 then bf2.set_recipe("er-melt-copper-ore"); bf2.insert({ name = "copper-ore", count = 200 }); bf2.temperature = 720 end

local eh1 = place({ name = "er-electric-heater", position = { -14.0, 7.0 } })
local eh2 = place({ name = "er-electric-heater", position = {  -8.0, 7.0 } })
if eh1 then eh1.temperature = 780 end
if eh2 then eh2.temperature = 780 end
place({ name = "er-electric-fan", position = { -18.0, 4.0 }, direction = defines.direction.east })

-- Ore feed belts from south
local ore_iron = place({ name = "infinity-chest", position = { -16.5, 1.5 } })
if ore_iron then ore_iron.set_infinity_container_filter(1, { name = "iron-ore", count = 200, mode = "at-least" }) end
place({ name = "fast-inserter", position = { -16.5, 2.5 }, direction = defines.direction.north })
place({ name = "fast-inserter", position = { -10.5, 2.5 }, direction = defines.direction.north })
local ore_cu = place({ name = "infinity-chest", position = { -10.5, 1.5 } })
if ore_cu then ore_cu.set_infinity_container_filter(1, { name = "copper-ore", count = 200, mode = "at-least" }) end

-- Molten Pools + Casting Machines lined up on shared molten bus
place({ name = "er-molten-pool", position = { -14.5, 0.5 } })
place({ name = "er-molten-pool", position = {  -8.5, 0.5 } })

local c1 = place({ name = "er-casting-machine", position = { -14.5, -3.5 } })
local c2 = place({ name = "er-casting-machine", position = { -11.5, -3.5 } })
local c3 = place({ name = "er-casting-machine", position = {  -8.5, -3.5 } })
local c4 = place({ name = "er-casting-machine", position = {  -5.5, -3.5 } })
if c1 then c1.set_recipe("er-cast-iron-gear") end
if c2 then c2.set_recipe("er-cast-iron-plate") end
if c3 then c3.set_recipe("er-cast-copper-plate") end
if c4 then c4.set_recipe("er-cast-copper-cable") end
-- Pipe links from pools into casting bus
local mi_sup = place({ name = "infinity-pipe", position = { -16.5, -3.5 } })
if mi_sup then mi_sup.set_infinity_pipe_filter({ name = "er-molten-iron", percentage = 1.0, temperature = 1500, mode = "at-least" }) end
local mc_sup = place({ name = "infinity-pipe", position = { -3.5, -3.5 } })
if mc_sup then mc_sup.set_infinity_pipe_filter({ name = "er-molten-copper", percentage = 1.0, temperature = 1100, mode = "at-least" }) end

-- Shaft-driven Rolling Mills powered by Electric Motor
place({ name = "er-electric-motor", position = { -14.5, -9.5 } })
local rm1 = place({ name = "er-rolling-mill", position = { -11.5, -9.5 } })
local rm2 = place({ name = "er-rolling-mill", position = {  -8.5, -9.5 } })
if rm1 then rm1.set_recipe("er-roll-steel-plate") end
if rm2 then rm2.set_recipe("er-roll-steel-plate") end
local ms1 = place({ name = "infinity-pipe", position = { -11.5, -11.5 } })
if ms1 then ms1.set_infinity_pipe_filter({ name = "er-molten-steel", percentage = 1.0, temperature = 1600, mode = "at-least" }) end
local ms2 = place({ name = "infinity-pipe", position = {  -8.5, -11.5 } })
if ms2 then ms2.set_infinity_pipe_filter({ name = "er-molten-steel", percentage = 1.0, temperature = 1600, mode = "at-least" }) end

-- Moving showcase express belts carrying freshly cast gears, plates & rolled steel
for bx = -15.5, -3.5, 1 do
  place({ name = "fast-transport-belt", position = { bx, -6.5 }, direction = defines.direction.east })
end
for by = -6.5, 8.5, 1 do
  place({ name = "fast-transport-belt", position = { -2.5, by }, direction = defines.direction.south })
end
local met_sink = place({ name = "infinity-chest", position = { -2.5, 10.5 } })
if met_sink then met_sink.remove_unfiltered_items = true end
place({ name = "fast-inserter", position = { -2.5, 9.5 }, direction = defines.direction.north })

for _, x in ipairs({ -14.5, -11.5, -8.5, -5.5 }) do
  place({ name = "fast-inserter", position = { x, -5.5 }, direction = defines.direction.south })
end
for _, x in ipairs({ -11.5, -8.5 }) do
  place({ name = "fast-inserter", position = { x, -7.5 }, direction = defines.direction.north })
end

-- ============================================================================
-- EAST WING: Reflux Chemistry & Multi-Stage Counterflow Cryogenics
-- ============================================================================
-- 2-Stage Reflux Distillation Column
local d1 = place({ name = "er-distillation-stage", position = { 3.5, -3.5 }, direction = defines.direction.north })
if d1 then d1.set_recipe("er-distill-crude-light-bias"); d1.temperature = 420 end
place({ name = "er-heat-pipe", position = { 4.5, -1.5 } })
local dh = place({ name = "er-electric-heater", position = { 6.0, -1.0 } })
if dh then dh.temperature = 480 end
local oil_in = place({ name = "infinity-pipe", position = { 1.5, -3.5 } })
if oil_in then oil_in.set_infinity_pipe_filter({ name = "crude-oil", percentage = 1.0, temperature = 25, mode = "at-least" }) end
for ox = 2.5, 4.5, 1 do
  local vo = place({ name = "infinity-pipe", position = { ox, -5.5 } })
  if vo then vo.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" }) end
end

local rc = place({ name = "er-reflux-condenser", position = { 3.5, -0.5 }, direction = defines.direction.north })
if rc then rc.set_recipe("er-condense-reflux-cryo") end
local lo_in = place({ name = "infinity-pipe", position = { 3.5, 1.5 } })
if lo_in then lo_in.set_infinity_pipe_filter({ name = "light-oil", percentage = 1.0, temperature = 25, mode = "at-least" }) end
local rc_cl = place({ name = "infinity-pipe", position = { 1.5, -0.5 } })
if rc_cl then rc_cl.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -40, mode = "at-least" }) end

-- 3-Stage Counterflow Heat Exchanger Bank (300C <-> 0C)
place({ name = "er-heat-exchanger", position = { 10.5, -4.5 }, direction = defines.direction.north })
place({ name = "er-heat-exchanger", position = { 13.5, -4.5 }, direction = defines.direction.north })
place({ name = "er-heat-exchanger", position = { 16.5, -4.5 }, direction = defines.direction.north })
local hx_hot = place({ name = "infinity-pipe", position = { 8.5, -5.5 } })
if hx_hot then hx_hot.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 300, mode = "at-least" }) end
local hx_cold = place({ name = "infinity-pipe", position = { 18.5, -3.5 } })
if hx_cold then hx_cold.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 0, mode = "at-least" }) end
place({ name = "pipe", position = { 18.5, -5.5 } })
place({ name = "pipe", position = {  8.5, -3.5 } })

-- Two Active Heat Pumps chilling coolant + Two Blown Cooling Towers rejecting heat
for _, hx in ipairs({ 10.5, 15.5 }) do
  local hp = place({ name = "er-heat-pump", position = { hx, 1.5 } })
  if hp then hp.set_recipe("er-heat-pump-chill") end
  local hpi = place({ name = "infinity-pipe", position = { hx - 2.0, 0.5 } })
  if hpi then hpi.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" }) end
  local hpc = place({ name = "infinity-pipe", position = { hx + 2.0, 0.5 } })
  if hpc then hpc.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" }) end
  local hph = place({ name = "infinity-pipe", position = { hx + 2.0, 2.5 } })
  if hph then hph.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" }) end

  local ct = place({ name = "er-cooling-tower", position = { hx, 6.5 } })
  if ct then ct.set_recipe("er-cooling-tower-reject") end
  local cti = place({ name = "infinity-pipe", position = { hx - 2.0, 6.5 } })
  if cti then cti.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 200, mode = "at-least" }) end
  local cto = place({ name = "infinity-pipe", position = { hx, 8.5 } })
  if cto then cto.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" }) end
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
