-- Optical, Thermal-Metallurgy, Nuclear & Cryogenic Megastructure showcase.
-- Self-contained menu simulation init_file and importable verification module.
-- Both wings sit outside the central title menu so 16:9 and 21:9 remain clear.
local N, E, S, W = defines.direction.north, defines.direction.east, defines.direction.south, defines.direction.west
local SE, SW = defines.direction.southeast, defines.direction.southwest
local M = {}

function M.grove(surface, x, y)
  for i, offset in ipairs({{-2.1, 0.8}, {-0.9, -1.7}, {0.2, 0.1}, {1.8, 1.1}, {2.7, -1.2}}) do
    local tree = {name = i % 2 == 0 and "tree-02" or "tree-05", position = {x + offset[1], y + offset[2]}}
    if surface.can_place_entity(tree) then surface.create_entity(tree) end
  end
end

function M.build(surface, x, y)
  local function put(name, dx, dy, direction)
    return assert(surface.create_entity{
      name = name, position = {x + dx, y + dy}, direction = direction or N,
      force = "player", raise_built = true
    }, "Optics megastructure: " .. name)
  end

  local function stock(dx, dy, items, drain)
    local box = put("infinity-chest", dx, dy)
    for i, item in ipairs(items) do
      box.set_infinity_container_filter(i, {
        name = item, count = drain and 0 or 40, mode = drain and "at-most" or "at-least"
      })
    end
    return box
  end

  local function fluid(dx, dy, name, temp, drain)
    local pipe = put("infinity-pipe", dx, dy)
    pipe.set_infinity_pipe_filter{
      name = name,
      mode = drain and "at-most" or "at-least",
      percentage = drain and 0 or 1,
      temperature = temp
    }
    return pipe
  end

  -- Industrial concrete deck spanning both 16:9 and 21:9 viewports.
  local tiles = {}
  for dx = -40, 40 do
    for dy = -22, 22 do
      local ax, ay = math.abs(dx), math.abs(dy)
      local tile = "grass-2"
      if ax <= 31 and ay <= 16 then tile = "stone-path" end
      if ax <= 28 and ay <= 14 then tile = "concrete" end
      if (dx <= -8 and dx >= -27 and ay <= 13) or (dx >= 9 and dx <= 27 and ay <= 13) then
        tile = "refined-concrete"
      end
      if ax <= 7 and (dy == -8 or dy == 9) then
        tile = "refined-hazard-concrete-left"
      end
      tiles[#tiles + 1] = {name = tile, position = {x + dx, y + dy}}
    end
  end
  surface.set_tiles(tiles)

  -- Off-screen power grid with clean substations across both wings.
  local grid = put("electric-energy-interface", -31.5, -14.5)
  grid.electric_buffer_size = 1e9
  grid.power_production = 2e8 / 60
  grid.power_usage = 0
  grid.energy = 1e9
  for _, p in ipairs({
    {-25.5, -13.5}, {-18.5, -1.5}, {-19.5, 14.5},
    {-11.5, -13.5}, {0.5, -13.5}, {12.5, -13.5},
    {10.5, -3.5}, {19.5, 6.5}, {25.5, -13.5}
  }) do
    put("substation", p[1], p[2])
  end

  -- ==========================================================================
  -- WEST WING: 3-Layer Optical Beamline, Lithography & Optical-Blast Metallurgy
  -- ==========================================================================
  -- Top laser: (-24.5, -7.5) E -> focusing lens (-18, -7) -> splitter (-12.5, -7.5)
  --   Straight E across plaza -> optical PV (+10, -7)
  --   90 deg S branch -> optical processor (-12.5, -0.5)
  put("er-laser-emitter", -24.5, -7.5, E)
  local lens = put("er-focusing-lens", -18.0, -7.0, E)
  lens.get_module_inventory().insert{name = "speed-module-2", count = 2}
  put("er-beam-splitter", -12.5, -7.5, E)
  -- Inline optical repeater resets beam range across the central menu boulevard
  put("er-beam-combiner", -2.5, -7.5, E)
  put("er-optical-pv", 10.0, -7.0)

  local proc = put("er-optical-processor", -12.5, -0.5)
  proc.set_recipe("er-optical-advanced-circuit")
  stock(-15.5, -1.5, {"electronic-circuit", "plastic-bar", "copper-cable"}, false)
  put("fast-inserter", -14.5, -1.5, W)
  put("fast-inserter", -10.5, -0.5, W)
  for bx = -9.5, -8.5 do put("fast-transport-belt", bx, -0.5, E) end
  put("fast-inserter", -7.5, -0.5, W)
  stock(-6.5, -0.5, {"advanced-circuit"}, true)

  -- Lower optical concentrator: laser + diagonal SE heliostat -> absorber -> blast furnace -> molten pool -> caster
  put("er-laser-emitter", -24.5, 11.5, E)
  put("er-solar-heliostat", -20.0, 7.0, SE)
  local absorber = put("er-optical-absorber", -16.0, 11.0)
  absorber.temperature = 920

  put("er-heat-pipe", -14.5, 11.5).temperature = 920
  put("er-heat-pipe", -13.5, 11.5).temperature = 920
  local bf = put("er-blast-furnace", -11.0, 11.0)
  bf.set_recipe("er-melt-iron-ore")
  bf.temperature = 900
  stock(-11.5, 14.5, {"iron-ore"}, false)
  put("fast-inserter", -11.5, 13.5, S)

  local pool = put("er-molten-pool", -11.5, 6.5)
  put("pipe", -11.5, 8.5)
  local caster = put("er-casting-machine", -8.5, 6.5)
  caster.set_recipe("er-cast-iron-gear")
  put("fast-inserter", -8.5, 4.5, S)
  for by = 3.5, 2.5, -1 do put("fast-transport-belt", -8.5, by, N) end
  put("fast-inserter", -8.5, 1.5, S)
  stock(-8.5, 0.5, {"iron-gear-wheel"}, true)

  -- South cross-plaza solar beam framing the bottom of the menu cleanly:
  put("er-solar-heliostat", 8.0, 9.0, W)
  put("er-optical-pv", -5.0, 9.0)

  -- ==========================================================================
  -- EAST WING: Nuclear Fission, Tokamak Fusion, Cryogenics & Bioreactor
  -- ==========================================================================
  -- 1. Fission Reactor (5x5) at (15.5, -9.5) -> Heat Pipes -> Heat Exchanger + Steam Turbine
  local fission = put("er-fission-reactor", 15.5, -9.5)
  fission.temperature = 640
  fission.insert{name = "uranium-fuel-cell", count = 4}
  stock(15.5, -13.5, {"uranium-fuel-cell"}, false)
  put("inserter", 15.5, -12.5, N)
  put("inserter", 14.5, -12.5, S)
  stock(14.5, -13.5, {"depleted-uranium-fuel-cell"}, true)
  for hx = 18.5, 19.5 do put("er-heat-pipe", hx, -9.5).temperature = 620 end
  local hex = put("heat-exchanger", 21.0, -9.5, E)
  hex.temperature = 620
  fluid(20.5, -11.5, "water", 15, false)
  put("er-high-pressure-turbine", 24.5, -9.5, E)
  put("er-shaft", 24.5, -7.5)
  put("er-generator", 24.5, -5.5, E)

  -- 2. Magnetic Fusion Reactor (5x5) at (15.5, 2.5) running continuous cryo-confinement cycle
  local fusion = put("er-fusion-reactor", 15.5, 2.5)
  fusion.set_recipe("er-fusion-confinement-cycle")
  fluid(12.5, 1.5, "er-thermal-coolant", -80, false)
  fluid(12.5, 3.5, "er-subterranean-brine", 15, false)
  fluid(14.5, 5.5, "water", 15, false)
  fluid(16.5, 5.5, "water", 15, false)
  put("pipe", 14.5, -0.5)
  put("er-high-pressure-turbine", 14.5, -3.5, N)
  put("er-shaft", 16.5, -3.5)
  put("er-generator", 18.5, -3.5, N)
  fluid(16.5, -0.5, "steam", 500, true)
  put("pipe", 18.5, 2.5)
  local ftower = put("er-cooling-tower", 20.5, 2.5)
  ftower.set_recipe("er-cooling-tower-reject")
  fluid(20.5, 4.5, "er-thermal-coolant", 15, true)

  -- 3. Cryogenic Heat Pump + Superconducting Coil + Cooling Tower
  local hp = put("er-heat-pump", 13.5, 10.5)
  hp.set_recipe("er-heat-pump-chill")
  fluid(11.5, 9.5, "er-thermal-coolant", 15, false)
  put("pipe", 15.5, 9.5)
  local coil = put("er-superconducting-coil", 17.0, 9.0)
  coil.set_recipe("er-cryo-coil-cooling")
  fluid(18.5, 9.5, "er-thermal-coolant", 15, true)
  put("pipe", 15.5, 11.5)
  local ct2 = put("er-cooling-tower", 17.5, 11.5)
  ct2.set_recipe("er-cooling-tower-reject")
  fluid(17.5, 13.5, "er-thermal-coolant", 15, true)

  -- 4. Regulated Bioreactor at (23.5, 9.5) warmed gently in the 25-75 C window
  local bio = put("er-bioreactor", 23.5, 9.5)
  bio.set_recipe("er-bio-algae-biomass")
  fluid(21.5, 9.5, "water", 15, false)
  stock(23.5, 6.5, {"er-ash"}, false)
  put("inserter", 23.5, 7.5, N)
  put("fast-inserter", 25.5, 9.5, W)
  stock(26.5, 9.5, {"wood", "er-bio-waste"}, true)
  local warm = put("er-heat-pipe", 23.5, 11.5)
  warm.temperature = 55

  return {
    absorber = absorber,
    blast_furnace = bf,
    processor = proc,
    caster = caster,
    fission = fission,
    fusion = fusion,
    heat_pump = hp,
    bioreactor = bio,
    pool = pool,
    coil = coil,
    hex = hex
  }
end

if not (game and game.simulation) then return M end

local s = game.surfaces[1]
s.request_to_generate_chunks({0, 0}, 2)
s.force_generate_chunk_requests()
s.daytime, s.freeze_daytime = 0.08, true
local area = {{-56, -28}, {56, 28}}
for _, e in ipairs(s.find_entities(area)) do if e.valid and e.type ~= "character" then e.destroy() end end
s.destroy_decoratives{area = area}

local bg = {}
for x = -54, 54 do
  for y = -26, 26 do
    bg[#bg + 1] = {name = ((x + y) % 3 == 0) and "grass-1" or "grass-2", position = {x, y}}
  end
end
s.set_tiles(bg)
game.forces.player.research_all_technologies()
M.build(s, 0, 0)
for _, p in ipairs({{-36, -12}, {-35, 8}, {-28, -18}, {-12, 19}, {35, -10}, {36, 9}, {28, -18}, {14, 19}}) do
  M.grove(s, p[1], p[2])
end

game.simulation.camera_surface_index = s.index
game.simulation.camera_zoom = 0.78
game.simulation.camera_position = {0, 0}
game.simulation.camera_alt_info = false
game.simulation.camera_show_alerts = false
game.simulation.hide_cursor = true
game.tick_paused = false
