-- Factorio: Megastructures — Native Live Tips & Tricks Simulations (Issue #31)
-- Minimal, real-rule, reproducible physical setups running the mod's actual
-- simulation engine. Zero pre-made blueprints; demonstrates cause and effect.

local function make_sim(init_code, warmup, update_code)
  local sim = {
    mods = { "engineering-revolution" },
    init_update_count = warmup or 90,
    init = init_code
  }
  if update_code then
    sim.update = update_code
  end
  return sim
end

data:extend({
  {
    type = "tips-and-tricks-item-category",
    name = "engineering-revolution",
    order = "z-[engineering-revolution]"
  },

  -- 1. Mechanical Shaft Drive & Load Coupling (available from start)
  {
    type = "tips-and-tricks-item",
    name = "er-tip-mechanical-drive",
    category = "engineering-revolution",
    order = "a[mechanical-drive]",
    is_title = false,
    starting_status = "unlocked",
    tag = "[item=er-windmill]",
    simulation = make_sim([[
      local s = game.surfaces[1]
      s.build_checkerboard{{-12, -7}, {12, 7}}
      game.forces.player.research_all_technologies()
      local function put(name, x, y, dir)
        return s.create_entity{ name = name, position = {x, y}, direction = dir or defines.direction.north, force = "player", raise_built = true }
      end
      put("er-windmill", -5.5, 0.5)
      for x = -3.5, 1.5 do
        if x ~= -0.5 then put("er-shaft", x, 0.5) end
      end
      local clutch = put("er-clutch", -0.5, 0.5)
      local asm = put("er-mechanical-assembler", 3.5, 0.5)
      asm.set_recipe("iron-gear-wheel")
      local src = put("infinity-chest", 3.5, -2.5)
      src.set_infinity_container_filter(1, { name = "iron-plate", count = 20, mode = "at-least" })
      put("er-shaft", 1.5, -0.5)
      put("er-shaft", 1.5, -1.5); put("er-shaft", 2.5, -1.5)
      put("er-mechanical-inserter", 3.5, -1.5, defines.direction.north)
      put("er-shaft", 1.5, 1.5)
      put("er-shaft", 1.5, 2.5); put("er-shaft", 2.5, 2.5)
      put("er-mechanical-inserter", 3.5, 2.5, defines.direction.north)
      local dst = put("infinity-chest", 3.5, 3.5)
      dst.set_infinity_container_filter(1, { name = "iron-gear-wheel", count = 0, mode = "at-most" })
      storage._tip_clutch = clutch
      storage._tip_engaged = true
      game.simulation.camera_position = { 0, 0.5 }
      game.simulation.camera_zoom = 1.15
      game.simulation.camera_alt_info = true
    ]], 120, [[
      if game.tick % 240 == 0 and storage._tip_clutch and storage._tip_clutch.valid then
        storage._tip_engaged = not storage._tip_engaged
        remote.call("engineering_revolution", "set_mechanical_control", storage._tip_clutch.unit_number, { manual_engaged = storage._tip_engaged })
      end
    ]])
  },

  -- 2. Thermal Temperature Tiers & Open Airflow Boost
  {
    type = "tips-and-tricks-item",
    name = "er-tip-thermal-tiers",
    category = "engineering-revolution",
    order = "b[thermal-tiers]",
    starting_status = "unlocked",
    tag = "[item=er-central-smelter]",
    simulation = make_sim([[
      local s = game.surfaces[1]
      s.build_checkerboard{{-12, -7}, {12, 7}}
      game.forces.player.research_all_technologies()
      local function put(name, x, y, dir)
        return s.create_entity{ name = name, position = {x, y}, direction = dir or defines.direction.north, force = "player", raise_built = true }
      end
      local comb = put("er-combustion-chamber", -4.5, 0.5)
      comb.temperature = 620
      local fuel = put("infinity-chest", -7.5, 0.5)
      fuel.set_infinity_container_filter(1, { name = "coal", count = 40, mode = "at-least" })
      put("burner-inserter", -6.5, 0.5, defines.direction.west).insert{ name = "coal", count = 10 }
      for x = -2.5, -1.5 do put("er-heat-pipe", x, 0.5).temperature = 600 end
      local smelter = put("er-central-smelter", 0.5, 0.5)
      smelter.temperature = 580
      local ore = put("infinity-chest", 0.5, -2.5)
      ore.set_infinity_container_filter(1, { name = "iron-ore", count = 40, mode = "at-least" })
      put("burner-inserter", 0.5, -1.5, defines.direction.north).insert{ name = "coal", count = 10 }
      put("burner-inserter", 0.5, 2.5, defines.direction.north).insert{ name = "coal", count = 10 }
      local out = put("infinity-chest", 0.5, 3.5)
      out.set_infinity_container_filter(1, { name = "iron-plate", count = 0, mode = "at-most" })
      put("er-windmill", 6.5, 0.5)
      put("er-shaft", 4.5, 0.5)
      put("er-blower", 3.5, 0.5, defines.direction.west)
      game.simulation.camera_position = { 0, 0.5 }
      game.simulation.camera_zoom = 1.15
      game.simulation.camera_alt_info = true
    ]], 120)
  },

  -- 3. Optical Beam Routing, 8-Way Mirrors & Focusing Lenses
  {
    type = "tips-and-tricks-item",
    name = "er-tip-optics-beam",
    category = "engineering-revolution",
    order = "c[optics-beam]",
    starting_status = "unlocked",
    tag = "[item=er-laser-emitter]",
    simulation = make_sim([[
      local s = game.surfaces[1]
      s.build_checkerboard{{-12, -7}, {12, 7}}
      s.daytime, s.freeze_daytime = 0.08, true
      game.forces.player.research_all_technologies()
      local function put(name, x, y, dir)
        return s.create_entity{ name = name, position = {x, y}, direction = dir or defines.direction.north, force = "player", raise_built = true }
      end
      local eei = put("electric-energy-interface", -9.5, -4.5)
      eei.electric_buffer_size, eei.power_production, eei.power_usage, eei.energy = 1e9, 5e7/60, 0, 1e9
      put("substation", -6.5, -4.5)
      put("substation", 4.5, -4.5)
      put("er-laser-emitter", -7.5, 0.5, defines.direction.east)
      local lens = put("er-focusing-lens", -2.0, 1.0, defines.direction.east)
      lens.get_module_inventory().insert{ name = "speed-module-2", count = 2 }
      put("er-optical-mirror", 3.5, 0.5, defines.direction.east)
      local proc = put("er-optical-processor", 3.5, 4.5)
      proc.set_recipe("er-optical-advanced-circuit")
      local src = put("infinity-chest", 6.5, 4.5)
      src.set_infinity_container_filter(1, { name = "electronic-circuit", count = 40, mode = "at-least" })
      src.set_infinity_container_filter(2, { name = "plastic-bar", count = 40, mode = "at-least" })
      src.set_infinity_container_filter(3, { name = "copper-cable", count = 40, mode = "at-least" })
      put("fast-inserter", 5.5, 4.5, defines.direction.east)
      put("fast-inserter", 1.5, 4.5, defines.direction.east)
      local dst = put("infinity-chest", 0.5, 4.5)
      dst.set_infinity_container_filter(1, { name = "advanced-circuit", count = 0, mode = "at-most" })
      game.simulation.camera_position = { -1, 1.5 }
      game.simulation.camera_zoom = 1.0
      game.simulation.camera_alt_info = true
    ]], 120)
  },

  -- 4. Cryogenic Heat Pump & Superconducting Coil Cooling Loop
  {
    type = "tips-and-tricks-item",
    name = "er-tip-cryo-cooling",
    category = "engineering-revolution",
    order = "d[cryo-cooling]",
    starting_status = "unlocked",
    tag = "[item=er-heat-pump]",
    simulation = make_sim([[
      local s = game.surfaces[1]
      s.build_checkerboard{{-12, -7}, {12, 7}}
      game.forces.player.research_all_technologies()
      local function put(name, x, y, dir)
        return s.create_entity{ name = name, position = {x, y}, direction = dir or defines.direction.north, force = "player", raise_built = true }
      end
      local eei = put("electric-energy-interface", -8.5, -4.5)
      eei.electric_buffer_size, eei.power_production, eei.power_usage, eei.energy = 1e9, 5e7/60, 0, 1e9
      put("substation", 0.5, -4.5)
      local src = put("infinity-pipe", -5.5, -0.5)
      src.set_infinity_pipe_filter{ name = "er-thermal-coolant", mode = "at-least", percentage = 1, temperature = 15 }
      local hp = put("er-heat-pump", -3.5, 0.5)
      hp.set_recipe("er-heat-pump-chill")
      put("pipe", -1.5, -0.5)
      local coil = put("er-superconducting-coil", 0.0, -1.0)
      coil.set_recipe("er-cryo-coil-cooling")
      local cold_out = put("infinity-pipe", 1.5, -0.5)
      cold_out.set_infinity_pipe_filter{ name = "er-thermal-coolant", mode = "at-most", percentage = 0 }
      put("pipe", -1.5, 1.5)
      local tower = put("er-cooling-tower", 0.5, 1.5)
      tower.set_recipe("er-cooling-tower-reject")
      local hot_out = put("infinity-pipe", 0.5, 3.5)
      hot_out.set_infinity_pipe_filter{ name = "er-thermal-coolant", mode = "at-most", percentage = 0 }
      game.simulation.camera_position = { -1.5, 0.5 }
      game.simulation.camera_zoom = 1.15
      game.simulation.camera_alt_info = true
    ]], 120)
  },

  -- 5. Nuclear Fission Heat Network & Non-Destructive SCRAM Protection
  {
    type = "tips-and-tricks-item",
    name = "er-tip-nuclear-scram",
    category = "engineering-revolution",
    order = "e[nuclear-scram]",
    starting_status = "unlocked",
    tag = "[item=er-fission-reactor]",
    simulation = make_sim([[
      local s = game.surfaces[1]
      s.build_checkerboard{{-12, -7}, {12, 7}}
      game.forces.player.research_all_technologies()
      local function put(name, x, y, dir)
        return s.create_entity{ name = name, position = {x, y}, direction = dir or defines.direction.north, force = "player", raise_built = true }
      end
      local eei = put("electric-energy-interface", -1.0, 4.0)
      eei.electric_buffer_size, eei.power_production, eei.power_usage, eei.energy = 2e6, 0, 2e6/60, 2e6
      put("substation", 2.0, 4.0)
      local rx = put("er-fission-reactor", -3.5, 0.5)
      rx.temperature = 650
      rx.insert{ name = "uranium-fuel-cell", count = 4 }
      for x = -0.5, 0.5 do put("er-heat-pipe", x, 0.5).temperature = 630 end
      local hx = put("heat-exchanger", 2.0, 0.5, defines.direction.east)
      hx.temperature = 620
      local w = put("infinity-pipe", 1.5, -1.5)
      w.set_infinity_pipe_filter{ name = "water", mode = "at-least", percentage = 1, temperature = 15 }
      put("er-high-pressure-turbine", 5.5, 0.5, defines.direction.east)
      put("er-shaft", 5.5, 2.5)
      put("er-generator", 5.5, 4.5, defines.direction.east)
      game.simulation.camera_position = { 0.5, 1.5 }
      game.simulation.camera_zoom = 0.95
      game.simulation.camera_alt_info = true
    ]], 120)
  },

  -- 6. Regulated Bioreactor Warm Window (25-75 C Bonus & Overheat Trip)
  {
    type = "tips-and-tricks-item",
    name = "er-tip-bioreactor-warmth",
    category = "engineering-revolution",
    order = "f[bioreactor-warmth]",
    starting_status = "unlocked",
    tag = "[item=er-bioreactor]",
    simulation = make_sim([[
      local s = game.surfaces[1]
      s.build_checkerboard{{-12, -7}, {12, 7}}
      game.forces.player.research_all_technologies()
      local function put(name, x, y, dir)
        return s.create_entity{ name = name, position = {x, y}, direction = dir or defines.direction.north, force = "player", raise_built = true }
      end
      local eei = put("electric-energy-interface", -7.5, -4.5)
      eei.electric_buffer_size, eei.power_production, eei.power_usage, eei.energy = 1e9, 2e7/60, 0, 1e9
      put("substation", -3.5, -4.5)
      local bio = put("er-bioreactor", 0.5, 0.5)
      bio.set_recipe("er-bio-algae-biomass")
      local w = put("infinity-pipe", -1.5, 0.5)
      w.set_infinity_pipe_filter{ name = "water", mode = "at-least", percentage = 1, temperature = 15 }
      local src = put("infinity-chest", 0.5, -2.5)
      src.set_infinity_container_filter(1, { name = "er-ash", count = 40, mode = "at-least" })
      put("inserter", 0.5, -1.5, defines.direction.north)
      put("fast-inserter", 2.5, 0.5, defines.direction.west)
      local dst = put("infinity-chest", 3.5, 0.5)
      dst.set_infinity_container_filter(1, { name = "wood", count = 0, mode = "at-most" })
      dst.set_infinity_container_filter(2, { name = "er-bio-waste", count = 0, mode = "at-most" })
      local hp = put("er-heat-pipe", 0.5, 2.5)
      hp.temperature = 52
      game.simulation.camera_position = { 0.5, 0.5 }
      game.simulation.camera_zoom = 1.2
      game.simulation.camera_alt_info = true
    ]], 120)
  }
})
