-- Engineering Revolution: Wave 1 Engine Tech-Spike Verification Scenario
-- Empirically proves Factorio 2.1.28 runtime/prototype APIs inside the real engine:
--   1. local_effect.speed + speed_limits on assembling-machine, furnace, mining-drill (0.5x, 1x, 5x, 10x)
--   2. Cold-start readiness & inserter loading under disabled_by_script=true vs speed=-0.9999
--   3. Reactor (chemical burner) + remaining_burning_fuel + temperature write + heat-pipe + HeatEnergySource boiler & smelter
--   4. tile_buildability_rules shoreline placement on er-waterwheel

local state = {}

local function tlog(msg)
  log("[ER-TEST] " .. msg)
end

local function assert_true(cond, msg)
  if not cond then
    tlog("FAIL: " .. msg)
    state.failed = true
    state.failures[#state.failures + 1] = msg
  else
    tlog("PASS: " .. msg)
  end
end

local function assert_near(actual, expected, tol, msg)
  local diff = math.abs((actual or 0) - expected)
  if diff > tol then
    assert_true(false, string.format("%s (actual=%.4f, expected=%.4f, tol=%.4f)", msg, actual or -999, expected, tol))
  else
    assert_true(true, string.format("%s (actual=%.4f, expected=%.4f)", msg, actual or 0, expected))
  end
end

local function build_test_arena(surface)
  -- Clear and lay flat grass-1 across [-40, 40] x [-40, 40]
  surface.request_to_generate_chunks({ 0, 0 }, 3)
  surface.force_generate_chunk_requests()

  local tiles = {}
  for x = -32, 32 do
    for y = -32, 32 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  -- Water strip at y in [-15, -10], x in [-10, 10] for shoreline waterwheel test
  for x = -10, 10 do
    for y = -15, -10 do
      tiles[#tiles + 1] = { name = "water", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  for _, e in ipairs(surface.find_entities({ { -32, -32 }, { 32, 32 } })) do
    if e.type ~= "character" then
      e.destroy()
    end
  end
end

-- ============================================================================
-- Setup all 4 Tech-Spike Fixtures on Tick 1
-- ============================================================================
local function setup_fixtures()
  local surface = game.surfaces[1]
  build_test_arena(surface)
  state.failed = false
  state.failures = {}
  state.surface = surface

  -- --------------------------------------------------------------------------
  -- FIXTURE 1: local_effect speed scaling (0.5x, 1x, 5x, 10x) on assembler & drill
  -- --------------------------------------------------------------------------
  state.assemblers = {}
  local speeds = {
    { label = "0.5x", bonus = -0.5, expected = 0.5 },
    { label = "1.0x", bonus =  0.0, expected = 1.0 },
    { label = "5.0x", bonus =  4.0, expected = 5.0 },
    { label = "10.0x", bonus = 9.0, expected = 10.0 }
  }
  for i, sp in ipairs(speeds) do
    local x = -20 + (i - 1) * 6
    local asm = surface.create_entity{
      name = "er-mechanical-assembler",
      position = { x, 0 },
      force = "player",
      raise_built = true
    }
    asm.set_recipe("iron-gear-wheel")
    asm.insert({ name = "iron-plate", count = 500 })
    asm.local_effect = { speed = sp.bonus }
    state.assemblers[i] = { entity = asm, spec = sp }
  end

  -- Drill over iron-ore at (10, 0) outputting into chest at (10, -2)
  for ox = 8, 12 do
    for oy = -2, 2 do
      surface.create_entity{ name = "iron-ore", position = { ox, oy }, amount = 5000 }
    end
  end
  local drill_chest = surface.create_entity{ name = "steel-chest", position = { 10, -2 }, force = "player" }
  local drill = surface.create_entity{
    name = "er-mechanical-drill",
    position = { 10, 0 },
    direction = defines.direction.north,
    force = "player",
    raise_built = true
  }
  drill.local_effect = { speed = 9.0 } -- 10x mining speed!
  state.drill = drill
  state.drill_chest = drill_chest

  -- --------------------------------------------------------------------------
  -- FIXTURE 2: Cold-start readiness & inserter loading test
  --   Case A: disabled_by_script = true  (at x = -20, y = 10)
  --   Case B: disabled_by_script = false + local_effect = { speed = -0.9999 } (at x = -10, y = 10)
  -- --------------------------------------------------------------------------
  local function make_cold_start_rig(x, y, mode)
    local src = surface.create_entity{ name = "steel-chest", position = { x, y + 3 }, force = "player" }
    src.insert({ name = "iron-plate", count = 100 })
    local ins = surface.create_entity{
      name = "burner-inserter",
      position = { x, y + 2 },
      direction = defines.direction.south, -- pickup south (y+3), drop north (y+1 inside assembler)
      force = "player"
    }
    ins.insert({ name = "coal", count = 10 })
    local asm = surface.create_entity{
      name = "er-mechanical-assembler",
      position = { x, y },
      force = "player",
      raise_built = true
    }
    asm.set_recipe("iron-gear-wheel")
    if mode == "disabled" then
      asm.disabled_by_script = true
      asm.custom_status = {
        diode = defines.entity_status_diode.red,
        label = "0 RPM (stalled)"
      }
    else
      asm.disabled_by_script = false
      asm.local_effect = { speed = -0.9999 }
    end
    return { src = src, ins = ins, asm = asm, mode = mode }
  end

  state.cold_a = make_cold_start_rig(-20, 10, "disabled")
  state.cold_b = make_cold_start_rig(-10, 10, "min_speed")

  -- --------------------------------------------------------------------------
  -- FIXTURE 3: Thermal Combustion Chamber + Heat Pipe + Heat Boiler + Central Smelter
  -- --------------------------------------------------------------------------
  local chamber = surface.create_entity{
    name = "er-combustion-chamber",
    position = { 0, 12 },
    force = "player",
    raise_built = true
  }
  chamber.insert({ name = "coal", count = 50 })

  -- Heat pipes going east from (2, 12) to (4, 12) and north to boiler / south to smelter
  for px = 2, 5 do
    surface.create_entity{ name = "er-heat-pipe", position = { px, 12 }, force = "player", raise_built = true }
  end
  -- Branch north to heat boiler at (5, 10.5) [3x2 boiler has south heat port at offset (0, +0.5) -> tile (5,11)]
  local boiler = surface.create_entity{
    name = "er-heat-boiler",
    position = { 5, 10.5 },
    direction = defines.direction.north,
    force = "player",
    raise_built = true
  }
  boiler.insert_fluid({ name = "water", amount = 200, temperature = 15 })
  local steam_tank = surface.create_entity{
    name = "storage-tank",
    position = { 5, 8 },
    direction = defines.direction.north,
    force = "player"
  }
  -- Connect boiler steam output (5, 10 north -> 5, 9) to tank
  surface.create_entity{ name = "pipe", position = { 5, 9.5 }, force = "player" }

  -- Branch east to central smelter at (7, 12) [west heat port at (6, 12) connects to heat pipe at (5, 12)]
  local smelter = surface.create_entity{
    name = "er-central-smelter",
    position = { 7, 12 },
    force = "player",
    raise_built = true
  }
  smelter.insert({ name = "iron-ore", count = 50 })
  smelter.local_effect = { speed = 4.0 } -- 5x crafting speed on furnace too!

  state.chamber = chamber
  state.boiler = boiler
  state.steam_tank = steam_tank
  state.smelter = smelter

  -- --------------------------------------------------------------------------
  -- FIXTURE 4: Waterwheel Shoreline Placement Rules
  -- Water is y in [-15, -10], grass is y >= -9.
  -- Waterwheel north-facing: body [-1.2..1.2, -0.4..1.2] on grass, paddle [-1..1, -2.2..-1.2] on water.
  -- At pos = (0.5, -8.5): body y in [-8.9, -7.3] (grass!), paddle y in [-10.7, -9.7]?
  -- Wait: y=-10 is water, y=-9 is grass. Let's place at pos = (0.5, -8.5) -> y-1.2 = -9.7 (in tile -10 = water!) and y-2.2 = -10.7 (in tile -11 = water!), body y-0.4 = -8.9 (in tile -9 = grass!).
  -- --------------------------------------------------------------------------
  local can_shore = surface.can_place_entity{
    name = "er-waterwheel",
    position = { 0.5, -8.5 },
    direction = defines.direction.north,
    force = "player"
  }
  local can_inland = surface.can_place_entity{
    name = "er-waterwheel",
    position = { 0.5, -2.5 },
    direction = defines.direction.north,
    force = "player"
  }
  local can_deep_water = surface.can_place_entity{
    name = "er-waterwheel",
    position = { 0.5, -12.5 },
    direction = defines.direction.north,
    force = "player"
  }
  assert_true(can_shore == true, "Waterwheel can_place_entity TRUE on valid shoreline (0.5, -8.5)")
  assert_true(can_inland == false, "Waterwheel can_place_entity FALSE on pure inland grass (0.5, -2.5)")
  assert_true(can_deep_water == false, "Waterwheel can_place_entity FALSE on pure water (0.5, -12.5)")

  local ww = surface.create_entity{
    name = "er-waterwheel",
    position = { 0.5, -8.5 },
    direction = defines.direction.north,
    force = "player",
    raise_built = true
  }
  assert_true(ww ~= nil and ww.valid, "Waterwheel created cleanly on shoreline")
  state.waterwheel = ww
end

-- ============================================================================
-- Run Assertions Across Ticks
-- ============================================================================
script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick

  if tick == 1 then
    setup_fixtures()
    return
  end

  -- Tick 10: Test immediate local_effect crafting_speed & burner fuel/temperature write
  if tick == 10 then
    for i, item in ipairs(state.assemblers) do
      local asm = item.entity
      assert_near(asm.crafting_speed, item.spec.expected, 0.001, "Assembler crafting_speed @ " .. item.spec.label)
    end
    -- Smelter base crafting_speed = 2.0, local_effect.speed = 4.0 -> 2.0 * (1 + 4.0) = 10.0
    assert_near(state.smelter.crafting_speed, 10.0, 0.001, "Furnace (er-central-smelter) crafting_speed @ 5x local_effect")

    -- Test reactor burner.remaining_burning_fuel + temperature write (simulating blower boost!)
    local burner = state.chamber.burner
    assert_true(burner ~= nil, "Combustion chamber has LuaBurner")
    local rem_before = burner.remaining_burning_fuel
    local temp_before = state.chamber.temperature
    assert_true(rem_before > 0, string.format("Combustion chamber actively burning coal (remaining=%.0f J)", rem_before))

    -- Simulate blower consuming extra 500 kJ from fuel and injecting into heat_buffer temperature
    burner.remaining_burning_fuel = math.max(0, rem_before - 500000)
    state.chamber.temperature = math.min(1000, temp_before + 300)
    local rem_after = burner.remaining_burning_fuel
    local temp_after = state.chamber.temperature
    assert_near(rem_after, math.max(0, rem_before - 500000), 1000, "LuaBurner.remaining_burning_fuel writable")
    assert_near(temp_after, math.min(1000, temp_before + 300), 1.0, "Reactor LuaEntity.temperature writable")
    return
  end

  -- Tick 120 (2 seconds): Check assembler throughput scaling (below 100-plate stack ceiling)
  if tick == 120 then
    local p05 = state.assemblers[1].entity.products_finished
    local p1  = state.assemblers[2].entity.products_finished
    local p5  = state.assemblers[3].entity.products_finished
    local p10 = state.assemblers[4].entity.products_finished
    tlog(string.format("Assembler products_finished in 2s: 0.5x=%d, 1x=%d, 5x=%d, 10x=%d", p05, p1, p5, p10))
    assert_true(p05 >= 1 and p05 <= 3, "0.5x assembler produced ~2 gears in 2s")
    assert_true(p1 >= 3 and p1 <= 5, "1.0x assembler produced ~4 gears in 2s")
    assert_true(p5 >= 18 and p5 <= 22, "5.0x assembler produced ~20 gears in 2s")
    assert_true(p10 >= 37 and p10 <= 42, "10.0x assembler produced ~40 gears in 2s")
    return
  end

  -- Tick 210 (3.5 seconds): Check cold-start inserter loading (burner-inserter completes >=2 swings) & wake up Case A
  if tick == 210 then
    local inv_a = state.cold_a.asm.get_inventory(defines.inventory.crafter_input)
    local inv_b = state.cold_b.asm.get_inventory(defines.inventory.crafter_input)
    local loaded_a = inv_a.get_item_count("iron-plate")
    local loaded_b = inv_b.get_item_count("iron-plate")
    tlog(string.format("Cold-start Case A (disabled_by_script=true): loaded=%d, status=%s (disabled_by_script=%s), is_crafting=%s, prog=%.6f",
      loaded_a, tostring(state.cold_a.asm.status), tostring(defines.entity_status.disabled_by_script), tostring(state.cold_a.asm.is_crafting()), state.cold_a.asm.crafting_progress))
    tlog(string.format("Cold-start Case B (local_effect=-0.9999): loaded=%d, status=%s (working=%s), is_crafting=%s, prog=%.6f",
      loaded_b, tostring(state.cold_b.asm.status), tostring(defines.entity_status.working), tostring(state.cold_b.asm.is_crafting()), state.cold_b.asm.crafting_progress))

    local rec = state.cold_a.asm.get_recipe()
    local has_ing_a = (loaded_a >= rec.ingredients[1].amount)
    assert_true(has_ing_a, "Case A (disabled_by_script=true) allowed inserter to load >= 1 recipe batch of ingredients")
    assert_true(state.cold_a.asm.products_finished == 0, "Case A (disabled_by_script=true) completed 0 crafts while stalled")
    assert_true(state.cold_b.asm.products_finished == 0, "Case B (speed=-0.9999) completed 0 crafts while stalled")

    -- Wake up Case A from 0 RPM cold-start to 60 RPM (1.0x) and top up plates for continuous craft test
    state.cold_a.asm.insert({ name = "iron-plate", count = 10 })
    state.cold_a.asm.disabled_by_script = false
    state.cold_a.asm.custom_status = nil
    state.cold_a.asm.local_effect = { speed = 0.0 }
    return
  end

  -- Tick 1200 (20 seconds): Check cold-start wake-up, drill throughput, and thermal chain
  if tick == 1200 then
    local woke_products = state.cold_a.asm.products_finished
    tlog(string.format("Cold-start Case A after wake-up @ 60 RPM: products_finished=%d, status=%s",
      woke_products, tostring(state.cold_a.asm.status)))
    assert_true(woke_products >= 4, "Cold-start Case A cleanly resumed crafting after disabled_by_script=false")

    local ore_mined = state.drill_chest.get_item_count("iron-ore")
    tlog(string.format("Mechanical drill (10x local_effect) mined %d iron-ore in 15s", ore_mined))
    assert_true(ore_mined >= 60, "Mechanical drill local_effect 10x mined >= 60 iron-ore in 15s")

    -- Thermal Chain: chamber -> heat-pipe -> heat-boiler (steam) + central-smelter (iron-plate)
    local smelter_plates = state.smelter.products_finished
    local boiler_steam = state.boiler.get_fluid_count("steam")
    local tank_steam = state.steam_tank.get_fluid_count("steam")
    tlog(string.format("Thermal chain @ tick 900: chamber=%.1fC, boiler=%.1fC (steam_out=%.1f, tank=%.1f), smelter=%.1fC (plates=%d)",
      state.chamber.temperature, state.boiler.temperature, boiler_steam, tank_steam, state.smelter.temperature, smelter_plates))
    assert_true(state.boiler.temperature >= 165, "Heat conducted from chamber -> heat-pipe -> er-heat-boiler (>=165C)")
    assert_true(boiler_steam + tank_steam > 10, "er-heat-boiler generated steam from heat-pipe energy")
    assert_true(state.smelter.temperature >= 150, "Heat conducted from chamber -> heat-pipe -> er-central-smelter (>=150C)")
    assert_true(smelter_plates >= 5, "er-central-smelter smelted iron-plates via HeatEnergySource + 5x local_effect")

    if state.failed then
      tlog("SUMMARY: FAILED (" .. #state.failures .. " failures)")
      script.finish_test(false)
    else
      tlog("SUMMARY: ALL WAVE 1 ENGINE TECH-SPIKE ASSERTIONS PASSED!")
      script.finish_test(true)
    end
  end
end)
