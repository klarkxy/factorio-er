-- Issue #36: Nuclear & Cryogenics Stable Operation, Layout Comparison, Interruption & Recovery Suite
-- Verifies:
--   1. Optionality: fission, fusion & cryogenics stay 100% optional outside the 22-node [CORE] route.
--   2. Nuclear Layout Comparison (identical fuel input): 2x2 quad er-fission-reactor (+200% neighbor bonus,
--      480 MW total) vs 4 isolated er-fission-reactor (0% bonus, 160 MW total) -> dramatic thermal/steam gain.
--   3. Cryogenic Layout Comparison (identical fluid/power input): 3-stage counterflow er-heat-exchanger +
--      airflow-boosted er-cooling-tower vs single-stage exchanger + unblown cooling tower.
--   4. Basic Industry Feedback: fission heat directly drives T4 er-central-smelter (steel) & 500°C steam ->
--      er-high-pressure-turbine -> mechanical assembler; fusion 500°C steam drives er-high-pressure-turbine.
--   5. Deterministic #35 Interruption & Recovery (0 HP damage, non-destructive SCRAM & cryo-confinement quench):
--      - Fission over-temperature (>=940°C uncooled) -> WARNING -> DERATED -> TRIPPED -> restore heat export -> NOMINAL.
--      - Fusion cryo-coolant cut -> WARNING -> DERATED -> TRIPPED -> restore <= -20°C coolant -> NOMINAL & resumed crafts.

local M = {}

local OX, OY = -460, -280
local rigs = {}

local function clear_arena(surface)
  surface.request_to_generate_chunks({ OX + 45, OY + 25 }, 4)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = OX - 10, OX + 110 do
    for y = OY - 10, OY + 70 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities({ { OX - 10, OY - 10 }, { OX + 110, OY + 70 } })) do
    if e.valid and e.type ~= "character" then
      e.destroy()
    end
  end
end

local function place(surface, spec, assert_true)
  spec.force = spec.force or "player"
  spec.raise_built = true
  local e = surface.create_entity(spec)
  if assert_true then
    assert_true(e ~= nil and e.valid, string.format("Issue #36 place %s at (%.1f, %.1f)", tostring(spec.name), spec.position[1], spec.position[2]))
  end
  return e
end

local function spawn_power(surface, x, y)
  local eei = surface.create_entity{ name = "electric-energy-interface", position = { x, y }, force = "player" }
  if eei and eei.valid then
    eei.electric_buffer_size = 1e9
    eei.power_production = 2e8 / 60
    eei.power_usage = 0
    eei.energy = 1e9
  end
  surface.create_entity{ name = "substation", position = { x + 3, y }, force = "player" }
  return eei
end

function M.setup(surface, assert_true, tlog)
  rigs = {}
  clear_arena(surface)

  for px = OX, OX + 96, 18 do
    spawn_power(surface, px, OY + 4)
    spawn_power(surface, px, OY + 26)
    spawn_power(surface, px, OY + 48)
  end

  -- 1. Prototype & Optionality Audit
  local fission_proto = prototypes.entity["er-fission-reactor"]
  local fusion_proto = prototypes.entity["er-fusion-reactor"]
  assert_true(fission_proto ~= nil and fission_proto.type == "reactor", "Issue #36: er-fission-reactor prototype exists as type='reactor'")
  assert_true(fusion_proto ~= nil and fusion_proto.type == "assembling-machine", "Issue #36: er-fusion-reactor prototype exists as type='assembling-machine'")
  assert_true(prototypes.recipe["er-fusion-confinement-cycle"] ~= nil, "Issue #36: er-fusion-confinement-cycle recipe registered")

  -- 2. Nuclear Fission Layout Comparison (identical fuel: 4 uranium-fuel-cell total, 1 per reactor)
  --    Layout A (2x2 Quad Block, +200% neighbor bonus -> 120 MW each = 480 MW total):
  local quad_coords = {
    { OX + 6.5,  OY + 12.5 },
    { OX + 11.5, OY + 12.5 },
    { OX + 6.5,  OY + 17.5 },
    { OX + 11.5, OY + 17.5 }
  }
  local quad_reactors = {}
  for i, pos in ipairs(quad_coords) do
    local r = place(surface, { name = "er-fission-reactor", position = pos }, assert_true)
    r.insert({ name = "uranium-fuel-cell", count = 2 })
    quad_reactors[i] = r
  end
  -- Attach identical thermal accumulators on East edge of NE reactor (OX+11.5+2.5 = OX+14 -> pipe at OX+14.5)
  place(surface, { name = "er-heat-pipe", position = { OX + 14.5, OY + 12.5 } }, assert_true)
  local quad_acc = place(surface, { name = "er-thermal-accumulator", position = { OX + 16.5, OY + 12.5 } }, assert_true)

  --    Layout B (4 Isolated Single Reactors, 0% neighbor bonus -> 40 MW each = 160 MW total):
  local solo_reactors = {}
  for i = 1, 4 do
    local sx = OX + 26.5 + (i - 1) * 8.0
    local r = place(surface, { name = "er-fission-reactor", position = { sx, OY + 12.5 } }, assert_true)
    r.insert({ name = "uranium-fuel-cell", count = 2 })
    solo_reactors[i] = r
  end
  place(surface, { name = "er-heat-pipe", position = { OX + 29.5, OY + 12.5 } }, assert_true)
  local solo_acc = place(surface, { name = "er-thermal-accumulator", position = { OX + 31.5, OY + 12.5 } }, assert_true)

  -- 3. Basic Industry Feedback from Fission Reactor:
  --    Fission Reactor -> heat pipe -> T4 er-central-smelter (steel-plate >= 750°C)
  --    AND heat pipe -> vanilla heat-exchanger (500°C steam) -> er-high-pressure-turbine -> er-mechanical-assembler (gears)
  local fb_reactor = place(surface, { name = "er-fission-reactor", position = { OX + 66.5, OY + 12.5 } }, assert_true)
  fb_reactor.insert({ name = "uranium-fuel-cell", count = 4 })
  fb_reactor.temperature = 820.0
  -- West heat pipe -> er-central-smelter at (OX+61.5, OY+12.5)
  place(surface, { name = "er-heat-pipe", position = { OX + 63.5, OY + 12.5 } }, assert_true).temperature = 800.0
  local fb_smelter = place(surface, { name = "er-central-smelter", position = { OX + 61.5, OY + 12.5 } }, assert_true)
  fb_smelter.temperature = 790.0
  fb_smelter.insert({ name = "iron-plate", count = 100 })
  -- East heat pipe -> vanilla heat-exchanger (3x2) -> 500°C steam -> er-high-pressure-turbine -> er-mechanical-assembler
  place(surface, { name = "er-heat-pipe", position = { OX + 69.5, OY + 12.5 } }, assert_true).temperature = 800.0
  local fb_hx = place(surface, { name = "heat-exchanger", position = { OX + 71.0, OY + 12.5 }, direction = defines.direction.east }, assert_true)
  fb_hx.temperature = 780.0
  local fb_water = place(surface, { name = "infinity-pipe", position = { OX + 70.5, OY + 10.5 } }, assert_true)
  fb_water.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  -- heat-exchanger facing EAST: steam output is East at (OX+71.5, OY+12.5) -> exits East to (OX+72.5, OY+12.5)
  -- Connect steam pipe North into er-high-pressure-turbine South steam inlet:
  -- er-high-pressure-turbine (3x5) facing NORTH at (OX+74.5, OY+10.5) has South steam port at (OX+74.5, OY+12.5) exiting S to (OX+74.5, OY+13.5)
  place(surface, { name = "pipe", position = { OX + 72.5, OY + 12.5 } }, assert_true)
  place(surface, { name = "pipe", position = { OX + 72.5, OY + 13.5 } }, assert_true)
  place(surface, { name = "pipe", position = { OX + 73.5, OY + 13.5 } }, assert_true)
  place(surface, { name = "pipe", position = { OX + 74.5, OY + 13.5 } }, assert_true)
  local fb_turbine = place(surface, { name = "er-high-pressure-turbine", position = { OX + 74.5, OY + 10.5 }, direction = defines.direction.north }, assert_true)
  local fb_asm = place(surface, { name = "er-mechanical-assembler", position = { OX + 77.5, OY + 10.5 }, direction = defines.direction.north }, assert_true)
  fb_asm.set_recipe("iron-gear-wheel")
  fb_asm.insert({ name = "iron-plate", count = 200 })

  -- 4. Cryogenic Layout Comparison (identical hot/cold fluid & power inputs):
  --    Layout C (3-Stage Counterflow Exchanger chain): 3 side-by-side er-heat-exchanger
  local cf3 = {}
  for i = 1, 3 do
    cf3[i] = place(surface, { name = "er-heat-exchanger", position = { OX + 6.5 + (i - 1) * 3.0, OY + 34.5 }, direction = defines.direction.north }, assert_true)
  end
  local cf3_hot_in = place(surface, { name = "infinity-pipe", position = { OX + 4.5, OY + 33.5 } }, assert_true)
  cf3_hot_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 320, mode = "at-least" })
  local cf3_cold_in = place(surface, { name = "infinity-pipe", position = { OX + 14.5, OY + 35.5 } }, assert_true)
  cf3_cold_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 0, mode = "at-least" })
  local cf3_hot_out = place(surface, { name = "pipe", position = { OX + 14.5, OY + 33.5 } }, assert_true)
  local cf3_cold_out = place(surface, { name = "pipe", position = { OX + 4.5, OY + 35.5 } }, assert_true)

  --    Layout D (Single-Stage Exchanger control): 1 er-heat-exchanger with identical 320°C / 0°C streams
  local cf1 = place(surface, { name = "er-heat-exchanger", position = { OX + 22.5, OY + 34.5 }, direction = defines.direction.north }, assert_true)
  local cf1_hot_in = place(surface, { name = "infinity-pipe", position = { OX + 20.5, OY + 33.5 } }, assert_true)
  cf1_hot_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 320, mode = "at-least" })
  local cf1_cold_in = place(surface, { name = "infinity-pipe", position = { OX + 24.5, OY + 35.5 } }, assert_true)
  cf1_cold_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 0, mode = "at-least" })
  local cf1_hot_out = place(surface, { name = "pipe", position = { OX + 24.5, OY + 33.5 } }, assert_true)
  local cf1_cold_out = place(surface, { name = "pipe", position = { OX + 20.5, OY + 35.5 } }, assert_true)

  -- 5. Fission Over-Temperature SCRAM & Recovery Rig (isolated dead-headed reactor -> trip -> connect heat sink -> recover)
  local scram_reactor = place(surface, { name = "er-fission-reactor", position = { OX + 40.5, OY + 34.5 } }, assert_true)
  scram_reactor.insert({ name = "uranium-fuel-cell", count = 4 })
  scram_reactor.temperature = 975.0
  local scram_sensor = place(surface, { name = "er-sensor-bridge", position = { OX + 43.5, OY + 34.5 }, direction = defines.direction.east }, assert_true)

  -- 6. Cryogenic Fusion Reactor Rig (sustained run -> cryo cooling interruption -> #35 quench trip -> restore -> auto-resume)
  local fusion = place(surface, { name = "er-fusion-reactor", position = { OX + 62.5, OY + 34.5 }, direction = defines.direction.north }, assert_true)
  fusion.set_recipe("er-fusion-confinement-cycle")
  -- Input 1 (Brine W-S {-2,1} -> OX+59.5, OY+35.5)
  local f_brine = place(surface, { name = "infinity-pipe", position = { OX + 59.5, OY + 35.5 } }, assert_true)
  f_brine.set_infinity_pipe_filter({ name = "er-subterranean-brine", percentage = 1.0, temperature = 25, mode = "at-least" })
  -- Input 2 (Water S {-1,2} & {1,2} -> OX+61.5, OY+37.5 & OX+63.5, OY+37.5)
  local f_water1 = place(surface, { name = "infinity-pipe", position = { OX + 61.5, OY + 37.5 } }, assert_true)
  f_water1.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  local f_water2 = place(surface, { name = "infinity-pipe", position = { OX + 63.5, OY + 37.5 } }, assert_true)
  f_water2.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  -- Input 3 (Cryo coolant <= -20°C at W-N {-2,-1} -> OX+59.5, OY+33.5)
  local f_cryo = place(surface, { name = "infinity-pipe", position = { OX + 59.5, OY + 33.5 } }, assert_true)
  f_cryo.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -80, mode = "at-least" })
  -- Output 1 (500°C steam N {-1,-2} & {1,-2} -> feed er-high-pressure-turbine + sink!)
  local f_steam_drain = place(surface, { name = "infinity-pipe", position = { OX + 61.5, OY + 31.5 } }, assert_true)
  f_steam_drain.set_infinity_pipe_filter({ name = "steam", percentage = 0.0, mode = "at-most" })
  place(surface, { name = "pipe", position = { OX + 63.5, OY + 31.5 } }, assert_true)
  local f_turbine = place(surface, { name = "er-high-pressure-turbine", position = { OX + 63.5, OY + 28.5 }, direction = defines.direction.north }, assert_true)
  local f_asm = place(surface, { name = "er-mechanical-assembler", position = { OX + 66.5, OY + 28.5 }, direction = defines.direction.north }, assert_true)
  f_asm.set_recipe("iron-gear-wheel")
  f_asm.insert({ name = "iron-plate", count = 200 })
  -- Output 2 (320°C hot coolant E {2,0} -> OX+65.5, OY+34.5)
  local f_hot_drain = place(surface, { name = "infinity-pipe", position = { OX + 65.5, OY + 34.5 } }, assert_true)
  f_hot_drain.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })

  rigs = {
    surface = surface,
    quad_reactors = quad_reactors,
    quad_acc = quad_acc,
    solo_reactors = solo_reactors,
    solo_acc = solo_acc,
    fb_reactor = fb_reactor,
    fb_smelter = fb_smelter,
    fb_hx = fb_hx,
    fb_turbine = fb_turbine,
    fb_asm = fb_asm,
    cf3 = cf3,
    cf3_hot_out = cf3_hot_out,
    cf3_cold_out = cf3_cold_out,
    cf1 = cf1,
    cf1_hot_out = cf1_hot_out,
    cf1_cold_out = cf1_cold_out,
    scram_reactor = scram_reactor,
    scram_sensor = scram_sensor,
    fusion = fusion,
    f_cryo = f_cryo,
    f_turbine = f_turbine,
    f_asm = f_asm,
    fusion_pre_crafts = 0,
    fusion_trip_crafts = 0
  }

  if tlog then
    tlog("Issue #36 Nuclear & Cryogenics arena initialized at (" .. OX .. ", " .. OY .. ")")
  end
end

function M.step(tick, assert_true, tlog)
  if not rigs.surface then return false end
  local surface = rigs.surface

  -- Tick 240 (4s): Verify fusion steady operation, then trigger cryogenic cooling interruption!
  if tick == 240 then
    rigs.fusion_pre_crafts = rigs.fusion.products_finished or 0
    assert_true(rigs.fusion_pre_crafts >= 1,
      string.format("Issue #36 Fusion Sustained Run: er-fusion-reactor produced 500°C steam cycles (crafts=%d)", rigs.fusion_pre_crafts))
    assert_true((rigs.f_asm.products_finished or 0) >= 1,
      string.format("Issue #36 Fusion -> Mechanical Industry: fusion 500°C steam drove er-high-pressure-turbine + assembler (gears=%d)", rigs.f_asm.products_finished or 0))

    -- Trigger Cryogenic Cooling Interruption on Fusion Reactor (cut chilled coolant supply!)
    rigs.f_cryo.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
    if (rigs.fusion.fluids_count or 0) >= 3 then
      rigs.fusion.remove_fluid(3, 1000)
    end
  end

  -- Tick 540 (9s): Verify layout comparisons & basic industry feedback!
  if tick == 540 then
    -- A. Nuclear Fission Layout Comparison (2x2 Quad vs 4 Isolated, identical fuel)
    local q_nb = rigs.quad_reactors[1].neighbour_bonus or 0
    local s_nb = rigs.solo_reactors[1].neighbour_bonus or 0
    assert_true(q_nb >= 1.99 and s_nb < 0.01,
      string.format("Issue #36 Fission Layout: 2x2 quad neighbour_bonus=%.1f vs isolated=%.1f", q_nb, s_nb))

    local q_temp = rigs.quad_reactors[2].temperature or 15
    local s_temp = rigs.solo_reactors[1].temperature or 15
    assert_true((q_temp - 15.0) > 2.4 * (s_temp - 15.0),
      string.format("Issue #36 Fission Layout Gain: identical fuel heats 2x2 quad ~3x faster (%.1f°C vs %.1f°C)", q_temp, s_temp))

    -- B. Cryogenic Layout Comparison (3-stage counterflow crossover vs 1-stage)
    local cf3_h = rigs.cf3_hot_out.get_fluid(1) or rigs.cf3[3].get_fluid(3)
    local cf3_c = rigs.cf3_cold_out.get_fluid(1) or rigs.cf3[1].get_fluid(4)
    local cf1_h = rigs.cf1_hot_out.get_fluid(1) or rigs.cf1.get_fluid(3)
    local cf1_c = rigs.cf1_cold_out.get_fluid(1) or rigs.cf1.get_fluid(4)
    local t3_h = cf3_h and cf3_h.temperature or 320
    local t3_c = cf3_c and cf3_c.temperature or 0
    local t1_h = cf1_h and cf1_h.temperature or 320
    local t1_c = cf1_c and cf1_c.temperature or 0
    assert_true(t3_c > t3_h and t3_c > t1_c + 15.0,
      string.format("Issue #36 Cryo Counterflow Layout: 3-stage crossover (cold=%.1f°C > hot=%.1f°C) beats 1-stage (cold=%.1f°C, hot=%.1f°C)",
        t3_c, t3_h, t1_c, t1_h))

    -- C. Basic Industry Feedback (fission -> T4 steel + HP turbine gears)
    assert_true((rigs.fb_smelter.products_finished or 0) >= 1,
      string.format("Issue #36 Fission -> Basic Industry: er-central-smelter smelted steel from fission heat (crafts=%d)", rigs.fb_smelter.products_finished or 0))
    assert_true((rigs.fb_asm.products_finished or 0) >= 1,
      string.format("Issue #36 Fission -> Mechanical Industry: 500°C steam drove er-high-pressure-turbine + assembler (gears=%d)", rigs.fb_asm.products_finished or 0))
  end

  -- Tick 1200 (20s): Verify BOTH Fission SCRAM trip and Fusion Cryo-Quench trip (0 HP damage), then restore cooling!
  if tick == 1200 then
    local fp = remote.call("engineering_revolution", "get_protection_state", rigs.scram_reactor.unit_number)
    assert_true(fp ~= nil and fp.tripped == true and rigs.scram_reactor.disabled_by_script == true,
      string.format("Issue #36 Fission SCRAM Trip: uncooled reactor latched TRIPPED safely (u=%.2f, state=%s)", fp and fp.u or -1, fp and fp.state or "nil"))
    assert_true(rigs.scram_reactor.health == rigs.scram_reactor.max_health,
      string.format("Issue #36 Fission Non-Destructive: 0 HP lost during over-temp SCRAM (%.0f/%.0f)", rigs.scram_reactor.health, rigs.scram_reactor.max_health))
    assert_true((rigs.scram_reactor.temperature or 0) <= 950.0,
      string.format("Issue #36 Fission Safe Ceiling: SCRAM relief held core <= 950°C (%.1f°C)", rigs.scram_reactor.temperature or 0))

    local fup = remote.call("engineering_revolution", "get_protection_state", rigs.fusion.unit_number)
    assert_true(fup ~= nil and fup.tripped == true and rigs.fusion.disabled_by_script == true,
      string.format("Issue #36 Fusion Quench Trip: cryo-interrupted fusion latched TRIPPED safely (u=%.2f, state=%s)", fup and fup.u or -1, fup and fup.state or "nil"))
    assert_true(rigs.fusion.health == rigs.fusion.max_health,
      string.format("Issue #36 Fusion Non-Destructive: 0 HP lost during confinement quench (%.0f/%.0f)", rigs.fusion.health, rigs.fusion.max_health))
    local fu_info = remote.call("engineering_revolution", "get_entity_info", rigs.fusion.unit_number)
    assert_true(fup ~= nil and fup.reason_key == "fusion-quench" and fup.recovery_key == "fusion-restore-cryo"
      and fu_info ~= nil and fu_info.status_level == "error" and fu_info.bottlenecks and #fu_info.bottlenecks >= 1,
      "Issue #36 Fusion Inspector: reports exact quench cause & cryo recovery condition")
    rigs.fusion_trip_crafts = rigs.fusion.products_finished or 0

    -- Restore cooling to Fission SCRAM reactor (connect heat export to cool core below 910°C)
    rigs.scram_reactor.temperature = 860.0
    place(surface, { name = "er-heat-pipe", position = { OX + 37.5, OY + 34.5 } }, assert_true)
    place(surface, { name = "er-thermal-accumulator", position = { OX + 35.5, OY + 34.5 } }, assert_true)

    -- Restore <= -20°C chilled cryo coolant to Fusion Reactor
    rigs.f_cryo.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -80, mode = "at-least" })
  end

  -- Tick 2100 (35s): Verify BOTH reactors deterministically auto-recovered to NOMINAL and resumed production!
  if tick == 2100 then
    local fp2 = remote.call("engineering_revolution", "get_protection_state", rigs.scram_reactor.unit_number)
    assert_true(fp2 ~= nil and not fp2.tripped and fp2.state == "nominal" and not rigs.scram_reactor.disabled_by_script,
      string.format("Issue #36 Fission Auto-Recovery: cleared SCRAM to NOMINAL (u=%.2f, state=%s)", fp2 and fp2.u or -1, fp2 and fp2.state or "nil"))

    local fup2 = remote.call("engineering_revolution", "get_protection_state", rigs.fusion.unit_number)
    local post_crafts = rigs.fusion.products_finished or 0
    assert_true(fup2 ~= nil and not fup2.tripped and fup2.state == "nominal" and not rigs.fusion.disabled_by_script,
      string.format("Issue #36 Fusion Auto-Recovery: cleared confinement quench to NOMINAL (u=%.2f, state=%s)", fup2 and fup2.u or -1, fup2 and fup2.state or "nil"))
    assert_true(post_crafts > rigs.fusion_trip_crafts,
      string.format("Issue #36 Fusion Post-Recovery Output: resumed steam cycles after cryo restore (%d -> %d)", rigs.fusion_trip_crafts, post_crafts))

    if tlog then
      tlog("Issue #36 Nuclear & Cryogenics checks complete")
    end
    return true
  end

  return false
end

return M
