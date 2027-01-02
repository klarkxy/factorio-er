-- Wave 1 Megastructure Cores (#59) — Headless Functional, Synergy, Protection & Conservation Suite
-- Exercises all 5 flagship Wave 1 cores:
--   #1 er-bucket-wheel-excavator (floor vs full synergy, hard-rock shaft load, #35 dust-clog trip & recovery)
--   #2 er-deep-crust-borehole    (barren-ground extraction + 350 C steam, dual shaft + cryo + laser spalling, #35 BOP trip & recovery)
--   #5 er-fusion-reactor         (1.0x -80 C baseline compat, 20 T + optical vs 20 T + 500 MeV particle decoupling, T5 heat export)
--   #8 er-forging-press          (T4 780 C vs T5 >= 1100 C +40% prod & -35% torque softening, #35 die-overheat trip & recovery)
--   #13 er-mass-driver-launcher & er-mass-driver-catcher
--       (0 T 350-tile hold, 20 T 1200-tile delivery + 100% conservation + <50% flywheel recovery,
--        full-catcher hold, mid-flight catcher removal conservation, save serialization, #35 rail-overheat trip & recovery)
--
-- Standalone: pwsh -File tools/run_tests.ps1 -WorkTag mc-w1-cores -TestArg megacores_wave1 -TestTicks 2400
-- Also runs embedded inside the default `er-tests` integration suite.

local M = {}

local API = "engineering_revolution"
local N = defines.direction.north
local E = defines.direction.east
local S = defines.direction.south
local W = defines.direction.west

local OX, OY = -460, 260
local DX, DY = 860.5, 320.5
local EX, EY = -95.5, 392.5 -- Rig 5E mid-flight removal catcher (240 tiles east of Launcher E)

local rigs = {}

local function clear_rect(surface, x1, y1, x2, y2)
  local cx = math.floor((x1 + x2) * 0.5)
  local cy = math.floor((y1 + y2) * 0.5)
  local r = math.max(2, math.ceil(math.max(x2 - x1, y2 - y1) / 64) + 1)
  surface.request_to_generate_chunks({ cx, cy }, r)
  surface.force_generate_chunk_requests()

  local tiles = {}
  for x = x1, x2 do
    for y = y1, y2 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  for _, ent in ipairs(surface.find_entities({ { x1, y1 }, { x2, y2 } })) do
    if ent.valid and ent.type ~= "character" then
      ent.destroy()
    end
  end
end

local function place(surface, spec, assert_true)
  spec.force = spec.force or "player"
  spec.raise_built = true
  local ent = surface.create_entity(spec)
  if assert_true then
    assert_true(ent ~= nil and ent.valid,
      string.format("Megacores W1 place %s at (%.1f, %.1f)", tostring(spec.name), spec.position[1], spec.position[2]))
  end
  if ent and ent.valid and ent.electric_buffer_size and ent.electric_buffer_size > 0 then
    ent.energy = ent.electric_buffer_size
  end
  return ent
end

local function spawn_power(surface, x, y)
  local eei = surface.create_entity({
    name = "electric-energy-interface",
    position = { x, y },
    force = "player"
  })
  if eei and eei.valid then
    eei.electric_buffer_size = 2e9
    eei.power_production = 5e8 / 60 -- 500 MW test source
    eei.power_usage = 0
    eei.energy = 2e9
  end
  surface.create_entity({ name = "substation", position = { x + 3, y }, force = "player" })
end

local function spawn_inf_pipe(surface, x, y, fluid_name, temp, mode, assert_true)
  local p = place(surface, { name = "infinity-pipe", position = { x, y } }, assert_true)
  if mode == "void" then
    p.set_infinity_pipe_filter({ name = fluid_name, percentage = 0.0, mode = "at-most" })
  else
    p.set_infinity_pipe_filter({ name = fluid_name, percentage = 1.0, temperature = temp or 15, mode = "at-least" })
  end
  return p
end

-- Spawns a 90 RPM / 480 N*m + Flywheel shaft train feeding EAST into tile (port_x, port_y).
local function spawn_high_torque_drive(surface, port_x, port_y, assert_true)
  local fw = place(surface, { name = "er-flywheel", position = { port_x - 1.0, port_y }, direction = N }, assert_true)
  local gb = place(surface, { name = "er-gearbox", position = { port_x - 3.0, port_y }, direction = W }, assert_true)
  remote.call(API, "set_mechanical_control", gb.unit_number, { gear_ratio_mode = "torque_2_1" })
  local turb = place(surface, { name = "er-high-pressure-turbine", position = { port_x - 5.0, port_y }, direction = N }, assert_true)
  spawn_inf_pipe(surface, port_x - 5.0, port_y + 3.0, "steam", 500, "supply", assert_true)
  return { flywheel = fw, gearbox = gb, turbine = turb }
end

local function spawn_cooled_sc_coil(surface, cx, cy, assert_true)
  local coil = place(surface, { name = "er-superconducting-coil", position = { cx, cy } }, assert_true)
  coil.set_recipe("er-cryo-coil-cooling")
  spawn_inf_pipe(surface, cx - 1.5, cy + 0.5, "er-thermal-coolant", -50, "supply", assert_true)
  spawn_inf_pipe(surface, cx + 1.5, cy + 0.5, "er-thermal-coolant", 15, "void", assert_true)
  return coil
end

local function spawn_fusion_base(surface, cx, cy, assert_true)
  local fusion = place(surface, { name = "er-fusion-reactor", position = { cx, cy }, direction = N }, assert_true)
  fusion.set_recipe("er-fusion-confinement-cycle")
  spawn_inf_pipe(surface, cx - 3.0, cy + 1.0, "er-subterranean-brine", 25, "supply", assert_true)
  spawn_inf_pipe(surface, cx - 1.0, cy + 3.0, "water", 15, "supply", assert_true)
  spawn_inf_pipe(surface, cx + 1.0, cy + 3.0, "water", 15, "supply", assert_true)
  local cryo = spawn_inf_pipe(surface, cx - 3.0, cy - 1.0, "er-thermal-coolant", -80, "supply", assert_true)
  spawn_inf_pipe(surface, cx - 1.0, cy - 3.0, "steam", 500, "void", assert_true)
  spawn_inf_pipe(surface, cx + 1.0, cy - 3.0, "steam", 500, "void", assert_true)
  spawn_inf_pipe(surface, cx + 3.0, cy, "er-thermal-coolant", 320, "void", assert_true)
  return fusion, cryo
end

local function precharge_launcher_proxy(surface, launcher)
  if not (launcher and launcher.valid) then return end
  local found = surface.find_entities_filtered({
    name = "er-mass-driver-power",
    position = launcher.position,
    radius = 0.6
  })
  for _, p in ipairs(found) do
    if p.valid and p.electric_buffer_size and p.electric_buffer_size > 0 then
      p.energy = p.electric_buffer_size
    end
  end
end

local function count_ground_items(surface, center, radius, item_name)
  local total = 0
  local items = surface.find_entities_filtered({
    type = "item-entity",
    position = center,
    radius = radius
  })
  for _, e in ipairs(items) do
    if e.valid and e.stack and e.stack.valid_for_read and e.stack.name == item_name then
      total = total + e.stack.count
    end
  end
  return total
end

function M.get_inspectable_entities()
  if not rigs.surface then return {} end
  local out = {}
  if rigs.ex_full and rigs.ex_full.valid then out["er-bucket-wheel-excavator"] = rigs.ex_full end
  if rigs.bh_full and rigs.bh_full.valid then out["er-deep-crust-borehole"] = rigs.bh_full end
  if rigs.fu_opt and rigs.fu_opt.valid then out["er-fusion-reactor"] = rigs.fu_opt end
  if rigs.fp_t5 and rigs.fp_t5.valid then out["er-forging-press"] = rigs.fp_t5 end
  if rigs.md_b_launcher and rigs.md_b_launcher.valid then out["er-mass-driver-launcher"] = rigs.md_b_launcher end
  if rigs.md_b_catcher and rigs.md_b_catcher.valid then out["er-mass-driver-catcher"] = rigs.md_b_catcher end
  return out
end

function M.setup(surface, assert_true, tlog)
  rigs = { surface = surface }

  clear_rect(surface, OX - 12, OY - 10, OX + 196, OY + 150)
  clear_rect(surface, math.floor(DX) - 16, math.floor(DY) - 16, math.floor(DX) + 18, math.floor(DY) + 38)
  clear_rect(surface, math.floor(EX) - 10, math.floor(EY) - 10, math.floor(EX) + 10, math.floor(EY) + 10)

  -- Main arena power grid
  for px = OX, OX + 154, 18 do
    for py = OY + 6, OY + 140, 18 do
      spawn_power(surface, px, py)
    end
  end
  spawn_power(surface, math.floor(DX) - 6, math.floor(DY) - 6)
  spawn_power(surface, math.floor(DX) - 6, math.floor(DY) + 14)

  -- 0. Prototype & Tech Optionality Check
  for _, ename in ipairs({
    "er-bucket-wheel-excavator", "er-deep-crust-borehole", "er-fusion-reactor",
    "er-forging-press", "er-mass-driver-launcher", "er-mass-driver-catcher"
  }) do
    assert_true(prototypes.entity[ename] ~= nil, "Wave 1 Core prototype registered: " .. ename)
  end
  for _, tname in ipairs({
    "er-megacore-excavation", "er-megacore-deep-drilling",
    "er-megacore-isothermal-forging", "er-megacore-mass-driver"
  }) do
    local tp = prototypes.technology[tname]
    assert_true(tp ~= nil and not tp.hidden and tp.enabled and not tp.essential,
      "Wave 1 optional technology registered with is_core=false: " .. tname)
  end

  -- ==========================================================================
  -- CORE #1: Bucket-Wheel Excavator Hub (Floor vs Full Synergy + Dust Clog)
  -- ==========================================================================
  local function seed_ore(cx, cy)
    for dx = -2, 2 do
      for dy = -2, 2 do
        surface.create_entity({ name = "iron-ore", position = { cx + dx, cy + dy }, amount = 50000 })
      end
    end
  end

  -- 1A: Electric Floor Control
  seed_ore(OX + 12.5, OY + 14.5)
  local ex_floor = place(surface, { name = "er-bucket-wheel-excavator", position = { OX + 12.5, OY + 14.5 }, direction = N }, assert_true)
  local ex_floor_chest = place(surface, { name = "steel-chest", position = { OX + 12.5, OY + 10.5 } }, assert_true)

  -- 1B: Full Multi-Physics Synergy (High-torque shaft + 2:1 gearbox + flywheel + dual fans + finite lubricant tank)
  seed_ore(OX + 42.5, OY + 14.5)
  local ex_full = place(surface, { name = "er-bucket-wheel-excavator", position = { OX + 42.5, OY + 14.5 }, direction = N }, assert_true)
  local ex_full_chest = place(surface, { name = "steel-chest", position = { OX + 42.5, OY + 10.5 } }, assert_true)
  spawn_high_torque_drive(surface, OX + 38.5, OY + 14.5, assert_true)
  place(surface, { name = "pipe", position = { OX + 43.5, OY + 18.5 } }, assert_true)
  -- storage-tank (3x3, N) has ports at NW (-1,-1) and SE (+1,+1); placing at (44.5, 20.5) aligns NW port (43.5, 19.5) with pipe (43.5, 18.5)
  local ex_lube_tank = place(surface, { name = "storage-tank", position = { OX + 44.5, OY + 20.5 }, direction = N }, assert_true)
  ex_lube_tank.add_fluid(1, { name = "lubricant", amount = 20000, temperature = 25 })
  local ex_fan1 = place(surface, { name = "er-electric-fan", position = { OX + 47.0, OY + 14.0 }, direction = W }, assert_true)
  local ex_fan2 = place(surface, { name = "er-electric-fan", position = { OX + 47.0, OY + 16.0 }, direction = W }, assert_true)

  -- 1C: Unpowered Excavator Zero-Shaft-Drain Regression (outside substation reach, driven by 15 N*m windmill)
  seed_ore(OX + 185.5, OY + 14.5)
  local ex_unpow = place(surface, { name = "er-bucket-wheel-excavator", position = { OX + 185.5, OY + 14.5 }, direction = N }, assert_true)
  ex_unpow.energy = 0
  place(surface, { name = "steel-chest", position = { OX + 185.5, OY + 10.5 } }, assert_true)
  place(surface, { name = "er-windmill", position = { OX + 180.5, OY + 14.5 }, direction = N }, assert_true)

  -- ==========================================================================
  -- CORE #2: Deep-Crust Borehole Core (Barren Floor vs Full Synergy + BOP)
  -- ==========================================================================
  -- 2A: Barren-Ground Floor Control (strictly zero ore beneath!)
  local bh_floor = place(surface, { name = "er-deep-crust-borehole", position = { OX + 12.5, OY + 46.5 }, direction = N }, assert_true)
  bh_floor.set_recipe("er-deep-drill-ferrous-core")
  spawn_inf_pipe(surface, OX + 8.5,  OY + 46.5, "er-thermal-coolant", 10, "supply", assert_true)
  spawn_inf_pipe(surface, OX + 12.5, OY + 50.5, "water", 15, "supply", assert_true)
  spawn_inf_pipe(surface, OX + 16.5, OY + 46.5, "er-thermal-coolant", 260, "void", assert_true)
  local bh_floor_steam = place(surface, { name = "pipe", position = { OX + 11.5, OY + 42.5 } }, assert_true)
  spawn_inf_pipe(surface, OX + 11.5, OY + 41.5, "steam", 350, "void", assert_true)
  spawn_inf_pipe(surface, OX + 13.5, OY + 42.5, "er-acid-effluent", 15, "void", assert_true)

  -- 2B: Full Synergy (Dual shaft high torque + -50 C cryo + 4.1 MW optical spalling)
  local bh_full = place(surface, { name = "er-deep-crust-borehole", position = { OX + 42.5, OY + 46.5 }, direction = N }, assert_true)
  bh_full.set_recipe("er-deep-drill-ferrous-core")
  spawn_inf_pipe(surface, OX + 38.5, OY + 46.5, "er-thermal-coolant", -50, "supply", assert_true)
  spawn_inf_pipe(surface, OX + 42.5, OY + 50.5, "water", 15, "supply", assert_true)
  spawn_inf_pipe(surface, OX + 46.5, OY + 46.5, "er-thermal-coolant", 260, "void", assert_true)
  -- Retain up to 50% steam in output pipe so 350 C co-product steam is strictly non-empty while never stalling
  local bh_full_steam_pipe = place(surface, { name = "pipe", position = { OX + 41.5, OY + 42.5 } }, assert_true)
  local bh_full_steam_sink = place(surface, { name = "infinity-pipe", position = { OX + 41.5, OY + 41.5 } }, assert_true)
  bh_full_steam_sink.set_infinity_pipe_filter({ name = "steam", percentage = 0.5, mode = "at-most" })
  local bh_full_acid_drain = spawn_inf_pipe(surface, OX + 43.5, OY + 42.5, "er-acid-effluent", 15, "void", assert_true)
  -- Connect West upper shaft port {-3, -1} cleanly around West coolant pipe
  place(surface, { name = "er-shaft", position = { OX + 38.5, OY + 45.5 } }, assert_true)
  place(surface, { name = "er-shaft", position = { OX + 37.5, OY + 45.5 } }, assert_true)
  place(surface, { name = "er-shaft", position = { OX + 37.5, OY + 44.5 } }, assert_true)
  spawn_high_torque_drive(surface, OX + 36.5, OY + 44.5, assert_true)
  -- 3x 1.4 MW laser emitters aimed SOUTH onto borehole wellhead (clearing pipes at x=41.5 and 43.5)
  place(surface, { name = "er-laser-emitter", position = { OX + 40.5, OY + 38.5 }, direction = S }, assert_true)
  place(surface, { name = "er-laser-emitter", position = { OX + 42.5, OY + 38.5 }, direction = S }, assert_true)
  place(surface, { name = "er-laser-emitter", position = { OX + 44.5, OY + 38.5 }, direction = S }, assert_true)

  -- ==========================================================================
  -- CORE #5: Tokamak Fusion Reactor (Baseline 1.0x vs 20T+Optical vs 20T+Particle)
  -- ==========================================================================
  -- 3A: Pure -80 C Baseline (backwards compatibility anchor = 1.00x)
  local fu_base = spawn_fusion_base(surface, OX + 12.5, OY + 82.5, assert_true)

  -- 3B: 20 T SC Coils + 8.4 MW Cooled Optical Beams + T5 Heat Pipe Export
  local fu_opt = spawn_fusion_base(surface, OX + 38.5, OY + 82.5, assert_true)
  spawn_cooled_sc_coil(surface, OX + 38.0, OY + 88.0, assert_true)
  -- Leave 1-tile air gap between fusion East hot-return void pipe (41.5) and Coil 2 West inlet (43.5)
  spawn_cooled_sc_coil(surface, OX + 45.0, OY + 82.0, assert_true)
  -- 3x cryo-cooled laser emitters (2.8 MW each = 8.4 MW >= 8.0 MW) cooled by nearby heat pump aura
  place(surface, { name = "er-laser-emitter", position = { OX + 36.5, OY + 75.5 }, direction = S }, assert_true)
  place(surface, { name = "er-laser-emitter", position = { OX + 38.5, OY + 75.5 }, direction = S }, assert_true)
  place(surface, { name = "er-laser-emitter", position = { OX + 40.5, OY + 75.5 }, direction = S }, assert_true)
  local fu_hp = place(surface, { name = "er-heat-pump", position = { OX + 38.5, OY + 72.5 }, direction = N }, assert_true)
  fu_hp.set_recipe("er-heat-pump-chill")
  spawn_inf_pipe(surface, OX + 36.5, OY + 71.5, "er-thermal-coolant", 15, "supply", assert_true)
  spawn_inf_pipe(surface, OX + 40.5, OY + 71.5, "er-thermal-coolant", -80, "void", assert_true)
  spawn_inf_pipe(surface, OX + 40.5, OY + 73.5, "er-thermal-coolant", 200, "void", assert_true)
  -- Adjacent T5 heat export targets: 5 MJ/C thermal storage block (continuous sink for conservation check) + T5 probe pipe
  local fu_acc = place(surface, { name = "er-thermal-accumulator", position = { OX + 42.5, OY + 79.5 } }, assert_true)
  local fu_pipe_t5 = place(surface, { name = "er-heat-pipe", position = { OX + 35.5, OY + 82.5 } }, assert_true)
  fu_pipe_t5.temperature = 1080.0

  -- 3C: 20 T SC Coils + 500 MeV Superconducting Particle Ring (ZERO optical beams!)
  local fu_part = spawn_fusion_base(surface, OX + 72.5, OY + 82.5, assert_true)
  spawn_cooled_sc_coil(surface, OX + 72.0, OY + 88.0, assert_true)
  spawn_cooled_sc_coil(surface, OX + 79.0, OY + 82.0, assert_true)
  -- 500 MeV clockwise SC accelerator ring centered on (OX + 69.0, OY + 66.0), extracting SOUTH along x = OX + 72.5
  spawn_cooled_sc_coil(surface, OX + 69.0, OY + 66.0, assert_true)
  place(surface, { name = "er-bending-magnet", position = { OX + 63.5, OY + 60.5 }, direction = E }, assert_true)
  place(surface, { name = "er-particle-injector", position = { OX + 66.5, OY + 60.5 }, direction = E }, assert_true)
  place(surface, { name = "er-accelerator-cavity", position = { OX + 69.5, OY + 60.5 }, direction = E }, assert_true)
  place(surface, { name = "er-bending-magnet", position = { OX + 75.5, OY + 60.5 }, direction = S }, assert_true)
  place(surface, { name = "er-accelerator-cavity", position = { OX + 75.5, OY + 66.5 }, direction = S }, assert_true)
  place(surface, { name = "er-bending-magnet", position = { OX + 75.5, OY + 72.5 }, direction = W }, assert_true)
  place(surface, { name = "er-beam-extractor", position = { OX + 72.5, OY + 72.5 }, direction = S }, assert_true)
  place(surface, { name = "er-accelerator-cavity", position = { OX + 67.5, OY + 72.5 }, direction = W }, assert_true)
  place(surface, { name = "er-bending-magnet", position = { OX + 63.5, OY + 72.5 }, direction = N }, assert_true)

  -- ==========================================================================
  -- CORE #8: T5 Isothermal Forging Press (T4 780 C vs T5 >= 1100 C + Die Overheat)
  -- ==========================================================================
  -- 4A: T4 (780 C) Baseline
  local fp_t4 = place(surface, { name = "er-forging-press", position = { OX + 104.5, OY + 14.5 }, direction = N }, assert_true)
  fp_t4.set_recipe("er-forge-lds-isothermal")
  fp_t4.insert({ name = "plastic-bar", count = 500 })
  fp_t4.temperature = 780.0
  spawn_high_torque_drive(surface, OX + 101.5, OY + 14.5, assert_true)
  spawn_inf_pipe(surface, OX + 107.5, OY + 13.5, "er-molten-steel", 1600, "supply", assert_true)
  spawn_inf_pipe(surface, OX + 107.5, OY + 15.5, "er-molten-copper", 1200, "supply", assert_true)
  local fp_t4_hp = place(surface, { name = "er-heat-pipe", position = { OX + 103.5, OY + 11.5 } }, assert_true)
  fp_t4_hp.temperature = 790.0
  local fp_t4_heater = place(surface, { name = "er-electric-heater", position = { OX + 104.0, OY + 10.0 } }, assert_true)
  fp_t4_heater.temperature = 800.0
  place(surface, { name = "er-electric-fan", position = { OX + 104.0, OY + 18.0 }, direction = N }, assert_true)

  -- 4B: T5 (>= 1100 C) Full Synergy (+40% prod, -35% torque) + Protection Cycle
  local fp_t5 = place(surface, { name = "er-forging-press", position = { OX + 104.5, OY + 46.5 }, direction = N }, assert_true)
  fp_t5.set_recipe("er-forge-lds-isothermal")
  fp_t5.insert({ name = "plastic-bar", count = 800 })
  fp_t5.temperature = 1150.0
  spawn_high_torque_drive(surface, OX + 101.5, OY + 46.5, assert_true)
  spawn_inf_pipe(surface, OX + 107.5, OY + 45.5, "er-molten-steel", 1600, "supply", assert_true)
  spawn_inf_pipe(surface, OX + 107.5, OY + 47.5, "er-molten-copper", 1200, "supply", assert_true)
  -- Bridge North heat ports {-1, -2} and {+1, -2} to thermal accumulator's center South port {0, +1}
  for hx = 103.5, 105.5, 1.0 do
    local hp = place(surface, { name = "er-heat-pipe", position = { OX + hx, OY + 43.5 } }, assert_true)
    hp.temperature = 1170.0
  end
  local fp_t5_acc = place(surface, { name = "er-thermal-accumulator", position = { OX + 104.5, OY + 41.5 } }, assert_true)
  fp_t5_acc.temperature = 1180.0
  local fp_t5_fan = place(surface, { name = "er-electric-fan", position = { OX + 104.0, OY + 50.0 }, direction = N }, assert_true)

  -- ==========================================================================
  -- CORE #13: Electromagnetic Mass Driver (5 Sub-Rigs)
  -- ==========================================================================
  -- 5A: 0 T Out-of-Range Hold (Channel 1, distance 1216 > 350)
  local md_a_launcher = place(surface, { name = "er-mass-driver-launcher", position = { OX + 104.5, OY + 82.5 } }, assert_true)
  local md_a_catcher = place(surface, { name = "er-mass-driver-catcher", position = { DX, DY + 22.5 } }, assert_true)
  remote.call(API, "set_megacore_channel", md_a_launcher.unit_number, 1)
  remote.call(API, "set_megacore_channel", md_a_catcher.unit_number, 1)
  precharge_launcher_proxy(surface, md_a_launcher)
  md_a_launcher.insert({ name = "iron-plate", count = 200 })

  -- 5B: 20 T 1200-Tile Delivery + 100% Conservation + Flywheel Recovery (Channel 2)
  local md_b_launcher = place(surface, { name = "er-mass-driver-launcher", position = { OX + 124.5, OY + 82.5 } }, assert_true)
  local md_b_catcher = place(surface, { name = "er-mass-driver-catcher", position = { DX, DY } }, assert_true)
  local md_b_fw = place(surface, { name = "er-flywheel", position = { DX + 4.0, DY }, direction = N }, assert_true)
  remote.call(API, "set_megacore_channel", md_b_launcher.unit_number, 2)
  remote.call(API, "set_megacore_channel", md_b_catcher.unit_number, 2)
  spawn_cooled_sc_coil(surface, OX + 124.0, OY + 75.0, assert_true)
  spawn_cooled_sc_coil(surface, OX + 130.0, OY + 82.0, assert_true)
  place(surface, { name = "er-electric-fan", position = { OX + 119.0, OY + 82.0 }, direction = E }, assert_true)
  precharge_launcher_proxy(surface, md_b_launcher)
  md_b_launcher.insert({ name = "iron-plate", count = 400 })

  -- 5C: Full Catcher Safe Hold (Channel 3, distance 20 tiles, 0 lost items)
  local md_c_launcher = place(surface, { name = "er-mass-driver-launcher", position = { OX + 104.5, OY + 108.5 } }, assert_true)
  local md_c_catcher = place(surface, { name = "er-mass-driver-catcher", position = { OX + 124.5, OY + 108.5 } }, assert_true)
  remote.call(API, "set_megacore_channel", md_c_launcher.unit_number, 3)
  remote.call(API, "set_megacore_channel", md_c_catcher.unit_number, 3)
  md_c_catcher.insert({ name = "stone", count = 3200 }) -- 64/64 slots completely full
  precharge_launcher_proxy(surface, md_c_launcher)
  md_c_launcher.insert({ name = "copper-plate", count = 200 })

  -- 5D: Rapid-Fire #35 Rail Overheat Trip & Recovery (Channel 4)
  local md_d_launcher = place(surface, { name = "er-mass-driver-launcher", position = { OX + 144.5, OY + 82.5 } }, assert_true)
  local md_d_catcher = place(surface, { name = "er-mass-driver-catcher", position = { OX + 144.5, OY + 108.5 } }, assert_true)
  place(surface, { name = "er-flywheel", position = { OX + 148.5, OY + 108.5 }, direction = N }, assert_true)
  remote.call(API, "set_megacore_channel", md_d_launcher.unit_number, 4)
  remote.call(API, "set_megacore_channel", md_d_catcher.unit_number, 4)
  spawn_cooled_sc_coil(surface, OX + 144.0, OY + 75.0, assert_true)
  spawn_cooled_sc_coil(surface, OX + 150.0, OY + 82.0, assert_true)
  local md_d_fan = place(surface, { name = "er-electric-fan", position = { OX + 144.0, OY + 88.0 }, direction = N }, assert_true)
  precharge_launcher_proxy(surface, md_d_launcher)
  md_d_launcher.insert({ name = "iron-plate", count = 2000 })

  -- 5E: Mid-Flight Catcher Removal Conservation (Channel 5, armed at Tick 660)
  local md_e_launcher = place(surface, { name = "er-mass-driver-launcher", position = { OX + 124.5, OY + 132.5 } }, assert_true)
  local md_e_catcher = place(surface, { name = "er-mass-driver-catcher", position = { EX, EY } }, assert_true)
  remote.call(API, "set_megacore_channel", md_e_launcher.unit_number, 5)
  remote.call(API, "set_megacore_channel", md_e_catcher.unit_number, 5)
  precharge_launcher_proxy(surface, md_e_launcher)

  rigs = {
    surface = surface,
    ex_floor = ex_floor,
    ex_floor_chest = ex_floor_chest,
    ex_full = ex_full,
    ex_full_chest = ex_full_chest,
    ex_lube_tank = ex_lube_tank,
    ex_unpow = ex_unpow,
    ex_fan1 = ex_fan1,
    ex_fan2 = ex_fan2,
    bh_floor = bh_floor,
    bh_floor_steam = bh_floor_steam,
    bh_full = bh_full,
    bh_full_steam_pipe = bh_full_steam_pipe,
    bh_full_acid_drain = bh_full_acid_drain,
    fu_base = fu_base,
    fu_opt = fu_opt,
    fu_acc = fu_acc,
    fu_pipe_t5 = fu_pipe_t5,
    fu_part = fu_part,
    fp_t4 = fp_t4,
    fp_t5 = fp_t5,
    fp_t5_acc = fp_t5_acc,
    fp_t5_fan = fp_t5_fan,
    md_a_launcher = md_a_launcher,
    md_a_catcher = md_a_catcher,
    md_b_launcher = md_b_launcher,
    md_b_catcher = md_b_catcher,
    md_b_fw = md_b_fw,
    md_c_launcher = md_c_launcher,
    md_c_catcher = md_c_catcher,
    md_d_launcher = md_d_launcher,
    md_d_catcher = md_d_catcher,
    md_d_fan = md_d_fan,
    md_e_launcher = md_e_launcher,
    md_e_catcher = md_e_catcher,
    ex_trip_mined = 0,
    bh_trip_crafts = 0,
    fp_trip_crafts = 0,
    md_d_trip_shots = 0,
    md_b_fw_energy_seen = 0,
    md_e_destroy_pos = { x = EX, y = EY }
  }

  if (script.test_arg or "") == "megacores_wave1" then
    remote.call(API, "force_sync")
  end
  if tlog then
    tlog("Wave 1 Megastructure Cores arena initialized at (" .. OX .. ", " .. OY .. ")")
  end
end

function M.step(tick, assert_true, tlog)
  if not rigs.surface then return false end
  local surface = rigs.surface

  -- Periodic housekeeping so high-speed test rigs never stall on full output chests or cool below T5
  if tick % 60 == 0 then
    if rigs.ex_full_chest and rigs.ex_full_chest.valid then
      local cnt = rigs.ex_full_chest.get_item_count("iron-ore")
      if cnt > 2000 then
        rigs.ex_full_chest.remove_item({ name = "iron-ore", count = cnt - 500 })
      end
    end
    for _, ent in ipairs({ rigs.bh_floor, rigs.bh_full, rigs.fp_t4, rigs.fp_t5 }) do
      if ent and ent.valid then
        local out_inv = ent.get_inventory(defines.inventory.crafter_output)
        if out_inv and not out_inv.is_empty() and tick > 250 then
          out_inv.clear()
        end
      end
    end
    if rigs.fp_t5_acc and rigs.fp_t5_acc.valid and rigs.fp_t5_acc.temperature < 1160 then
      rigs.fp_t5_acc.temperature = 1190.0
    end
    if rigs.fp_t5 and rigs.fp_t5.valid then
      local in_inv = rigs.fp_t5.get_inventory(defines.inventory.crafter_input)
      if in_inv and in_inv.get_item_count("plastic-bar") < 200 then
        rigs.fp_t5.insert({ name = "plastic-bar", count = 400 })
      end
    end
    if rigs.md_d_catcher and rigs.md_d_catcher.valid then
      rigs.md_d_catcher.get_inventory(defines.inventory.chest).clear()
    end
    if rigs.md_d_launcher and rigs.md_d_launcher.valid then
      local cur_iron = rigs.md_d_launcher.get_item_count("iron-plate")
      if cur_iron < 800 then
        rigs.md_d_launcher.insert({ name = "iron-plate", count = 800 })
      end
    end
  end

  -- Track peak flywheel kinetic recovery energy on Distant Catcher B right after landing (~ticks 450..660)
  if tick >= 420 and tick <= 660 and tick % 15 == 0 and rigs.md_b_fw and rigs.md_b_fw.valid then
    local fw_dbg = remote.call(API, "get_mechanical_debug", rigs.md_b_fw.unit_number)
    if fw_dbg then
      local j = fw_dbg.stored_joules or 0
      if j > (rigs.md_b_fw_energy_seen or 0) then
        rigs.md_b_fw_energy_seen = j
      end
    end
  end

  -- ==========================================================================
  -- TICK 120: Steady-State Multi-Physics Synergy & Baseline Comparisons -> Trigger Breaches
  -- ==========================================================================
  if tick == 120 then
    if (script.test_arg or "") == "megacores_wave1" then
      remote.call(API, "force_sync")
    end

    -- #1 Bucket-Wheel Excavator Hub
    local s1_fl = remote.call(API, "get_megacore_state", rigs.ex_floor.unit_number)
    local s1_fu = remote.call(API, "get_megacore_state", rigs.ex_full.unit_number)
    local ex_fl_mined = rigs.ex_floor_chest.get_item_count("iron-ore")
    local ex_fu_mined = rigs.ex_full_chest.get_item_count("iron-ore")
    assert_true(s1_fl ~= nil and s1_fl.effective_mult >= 0.12 and s1_fl.effective_mult <= 0.20,
      string.format("Core #1 Floor: electric-only excavator runs at ~0.15x floor (actual=%.2fx)", s1_fl and s1_fl.effective_mult or -1))
    assert_true(s1_fu ~= nil and s1_fu.effective_mult >= 2.00 and ex_fu_mined > ex_fl_mined * 2,
      string.format("Core #1 Full Synergy: shaft+airflow+lubricant boosts rate (%.2fx vs %.2fx, mined=%d vs %d)",
        s1_fu and s1_fu.effective_mult or -1, s1_fl and s1_fl.effective_mult or -1, ex_fu_mined, ex_fl_mined))

    -- #1 Unpowered excavator must not consume shaft torque or stall sibling prime mover
    local unpow_dbg = remote.call(API, "get_mechanical_debug", rigs.ex_unpow.unit_number)
    assert_true(unpow_dbg ~= nil and (unpow_dbg.tau_demand or 999) < 1.0 and (unpow_dbg.rpm or 0) >= 85.0,
      string.format("Core #1 Unpowered Zero-Drain: unpowered excavator draws 0 shaft torque (tau=%.1f, rpm=%.1f)",
        unpow_dbg and unpow_dbg.tau_demand or -1, unpow_dbg and unpow_dbg.rpm or -1))

    -- #2 Deep-Crust Borehole Core
    local s2_fl = remote.call(API, "get_megacore_state", rigs.bh_floor.unit_number)
    local s2_fu = remote.call(API, "get_megacore_state", rigs.bh_full.unit_number)
    assert_true(s2_fl ~= nil and s2_fu ~= nil and s2_fu.effective_mult >= 1.80
      and s2_fu.effective_mult > s2_fl.effective_mult * 2.0,
      string.format("Core #2 Synergy: dual-shaft+cryo+laser spalling multiplies borehole output (%.2fx vs %.2fx)",
        s2_fu and s2_fu.effective_mult or -1, s2_fl and s2_fl.effective_mult or -1))
    assert_true(s2_fu and s2_fu.custom and (s2_fu.custom.target_tau or 999) <= 175.0
      and (s2_fl.custom.target_tau or 0) >= 270.0,
      string.format("Core #2 Optical Spalling: 4 MW laser cuts drill torque demand (%.0f N·m vs %.0f N·m)",
        s2_fu and s2_fu.custom and s2_fu.custom.target_tau or -1,
        s2_fl and s2_fl.custom and s2_fl.custom.target_tau or -1))

    -- #5 Refactored Tokamak Fusion Reactor (3-Way Decoupling + T5 Heat Export + Total Power Conservation)
    local s5_base = remote.call(API, "get_megacore_state", rigs.fu_base.unit_number)
    local s5_opt  = remote.call(API, "get_megacore_state", rigs.fu_opt.unit_number)
    local s5_part = remote.call(API, "get_megacore_state", rigs.fu_part.unit_number)
    assert_true(s5_base ~= nil and math.abs((s5_base.effective_mult or 0) - 1.0) <= 0.05,
      string.format("Core #5 Baseline Compat: pure -80 C fusion reactor stays at 1.00x (actual=%.2fx)",
        s5_base and s5_base.effective_mult or -1))
    assert_true(s5_opt ~= nil and s5_opt.effective_mult >= 4.00
      and ((s5_opt.custom and s5_opt.custom.total_raw_mult) or s5_opt.raw_mult or 0) >= 5.40,
      string.format("Core #5 Optical Route: 20 T SC + optical ignition reaches 5.50x budget (total=%.2fx, steam=%.2fx)",
        (s5_opt and s5_opt.custom and s5_opt.custom.total_raw_mult) or (s5_opt and s5_opt.raw_mult) or -1,
        s5_opt and s5_opt.effective_mult or -1))
    assert_true(s5_part ~= nil and s5_part.effective_mult >= 4.00
      and (s5_part.custom.opt_irr or 0) < 1.0 and (s5_part.custom.beam_mev or 0) >= 450.0,
      string.format("Core #5 Particle Decoupling: 20 T SC + 500 MeV particle ring achieves >=4.0x with 0 optical (actual=%.2fx, MeV=%.0f)",
        s5_part and s5_part.effective_mult or -1,
        s5_part and s5_part.custom and s5_part.custom.beam_mev or -1))
    local t5_w = (s5_opt and s5_opt.custom and s5_opt.custom.t5_export_w) or 0.0
    local st_w = (s5_opt and s5_opt.custom and s5_opt.custom.steam_power_w) or 0.0
    local tot_w = (s5_opt and s5_opt.custom and s5_opt.custom.total_fusion_w) or 320.1e6
    assert_true(rigs.fu_acc.temperature > 18.0 and rigs.fu_pipe_t5.temperature >= 1100.0 and t5_w > 1.0e6,
      string.format("Core #5 T5 Blanket Export: adjacent storage & pipe receive direct T5 heat (acc=%.1f C, t5=%.1f C, export=%.1f MW)",
        rigs.fu_acc.temperature, rigs.fu_pipe_t5.temperature, t5_w / 1e6))
    assert_true(st_w + t5_w <= tot_w + 1.0e5 and st_w < tot_w - 0.5e6,
      string.format("Core #5 Energy Conservation: steam (%.1f MW) + T5 export (%.1f MW) = %.1f MW <= %.1f MW budget",
        st_w / 1e6, t5_w / 1e6, (st_w + t5_w) / 1e6, tot_w / 1e6))

    -- Non-localised remote get_entity_info must return plain strings (zero raw LocalisedString tables)
    local raw_tbl_bad = {}
    for ename, ent in pairs(M.get_inspectable_entities()) do
      local info = remote.call(API, "get_entity_info", ent.unit_number)
      if not info or type(info.status_text) ~= "string" then
        raw_tbl_bad[#raw_tbl_bad + 1] = ename .. ":status"
      end
      for _, m in ipairs((info and info.metrics) or {}) do
        if type(m.label) ~= "string" or type(m.value) ~= "string" then
          raw_tbl_bad[#raw_tbl_bad + 1] = ename .. ":metric"
          break
        end
      end
      for _, b in ipairs((info and info.bottlenecks) or {}) do
        if type(b) ~= "string" then
          raw_tbl_bad[#raw_tbl_bad + 1] = ename .. ":tip"
          break
        end
      end
    end
    assert_true(#raw_tbl_bad == 0,
      "Remote get_entity_info returns plain English strings for all 6 Wave 1 cores (bad=" .. table.concat(raw_tbl_bad, ",") .. ")")

    -- #8 T5 Isothermal Forging Press (T4 vs T5 +40% prod & -35% torque softening)
    local s8_t4 = remote.call(API, "get_megacore_state", rigs.fp_t4.unit_number)
    local s8_t5 = remote.call(API, "get_megacore_state", rigs.fp_t5.unit_number)
    assert_true(s8_t4 ~= nil and (rigs.fp_t4.productivity_bonus or 0) < 0.05,
      string.format("Core #8 T4 Baseline: 780 C press runs without T5 prod bonus (prod=%.2f, mult=%.2fx)",
        rigs.fp_t4.productivity_bonus or -1, s8_t4 and s8_t4.effective_mult or -1))
    assert_true(s8_t5 ~= nil and (rigs.fp_t5.productivity_bonus or 0) >= 0.39
      and s8_t5.effective_mult >= 2.00 and (rigs.fp_t5.products_finished or 0) >= 1,
      string.format("Core #8 T5 Synergy: >=1100 C press unlocks +40%% prod & full speed (prod=%.2f, mult=%.2fx, crafts=%d)",
        rigs.fp_t5.productivity_bonus or -1, s8_t5 and s8_t5.effective_mult or -1, rigs.fp_t5.products_finished or 0))
    assert_true(s8_t4.custom and s8_t5.custom
      and (s8_t5.custom.base_torque_nm or 999) < (s8_t4.custom.base_torque_nm or 0) * 0.72,
      string.format("Core #8 T5 Torque Softening: >=1100 C reduces forging torque by ~35%% (%.0f vs %.0f N·m)",
        s8_t5.custom and s8_t5.custom.base_torque_nm or -1,
        s8_t4.custom and s8_t4.custom.base_torque_nm or -1))

    -- #13 Mass Driver Handshake & Mid-Flight Serialization
    local s13_a = remote.call(API, "get_megacore_state", rigs.md_a_launcher.unit_number)
    local s13_b = remote.call(API, "get_megacore_state", rigs.md_b_launcher.unit_number)
    local s13_c = remote.call(API, "get_megacore_state", rigs.md_c_launcher.unit_number)
    assert_true(s13_a ~= nil and (s13_a.custom.total_shots or 0) == 0
      and rigs.md_a_launcher.get_item_count("iron-plate") == 200
      and rigs.md_a_catcher.get_item_count("iron-plate") == 0,
      string.format("Core #13 0T Range Hold: launcher holds safely at 1216 > 350 tiles with 0 items lost (state=%s)",
        tostring(s13_a and s13_a.custom and s13_a.custom.state_key)))
    assert_true(s13_c ~= nil and (s13_c.custom.total_shots or 0) == 0
      and rigs.md_c_launcher.get_item_count("copper-plate") == 200,
      string.format("Core #13 Full-Catcher Hold: launcher holds safely when catcher full (state=%s)",
        tostring(s13_c and s13_c.custom and s13_c.custom.state_key)))
    assert_true(s13_b ~= nil and (s13_b.custom.total_shots or 0) >= 1
      and (s13_b.custom.in_flight_count or 0) >= 1,
      string.format("Core #13 20T Launch: 1200-tile salvo launched cleanly (shots=%d, inflight=%d)",
        s13_b and s13_b.custom and s13_b.custom.total_shots or -1,
        s13_b and s13_b.custom and s13_b.custom.in_flight_count or -1))

    -- Exercise real Factorio save serialization while ballistic pods & megacore states are live!
    if (script.test_arg or "") == "megacores_wave1" then
      game.auto_save("er_megacores_w1_midflight")
    end

    -- Trigger #35 Protection Breaches on #1, #2, #8 now!
    if rigs.ex_fan1 and rigs.ex_fan1.valid then rigs.ex_fan1.destroy(); rigs.ex_fan1 = nil end
    if rigs.ex_fan2 and rigs.ex_fan2.valid then rigs.ex_fan2.destroy(); rigs.ex_fan2 = nil end

    if rigs.bh_full_acid_drain and rigs.bh_full_acid_drain.valid then
      rigs.bh_full_acid_drain.destroy()
      rigs.bh_full_acid_drain = nil
    end
    rigs.bh_full.add_fluid(5, { name = "er-acid-effluent", amount = 50, temperature = 15 })

    if rigs.fp_t5_fan and rigs.fp_t5_fan.valid then rigs.fp_t5_fan.destroy(); rigs.fp_t5_fan = nil end
    return false
  end

  -- ==========================================================================
  -- TICK 240: Verify 6 s / 4 s Initial Craft Completion, 350 C Steam & Same-Tick Force-Sync Guard
  -- ==========================================================================
  if tick == 240 then
    assert_true((rigs.bh_full.products_finished or 0) >= 1,
      string.format("Core #2 Barren Extraction: deep borehole extracts deep ores on barren grass (crafts=%d)",
        rigs.bh_full.products_finished or 0))
    local bh_steam_f = rigs.bh_full_steam_pipe.get_fluid(1)
    assert_true(bh_steam_f ~= nil and bh_steam_f.name == "steam" and (bh_steam_f.amount or 0) > 0.01 and (bh_steam_f.temperature or 0) >= 345.0,
      string.format("Core #2 Co-Product Steam: borehole actually outputs 350 C steam (amt=%.2f, temp=%.1f C)",
        bh_steam_f and bh_steam_f.amount or 0, bh_steam_f and bh_steam_f.temperature or 0))
    assert_true((rigs.fp_t4.products_finished or 0) >= 1,
      string.format("Core #8 T4 Production: 780 C press completes LDS forging without T5 bonus (crafts=%d)",
        rigs.fp_t4.products_finished or 0))

    -- Same-tick repeated force_sync must not double-consume bearing lubricant
    if (script.test_arg or "") == "megacores_wave1" and rigs.ex_lube_tank and rigs.ex_lube_tank.valid then
      remote.call(API, "force_sync")
      local f1 = rigs.ex_lube_tank.get_fluid(1)
      local a1 = (f1 and f1.amount) or 0
      remote.call(API, "force_sync")
      local f2 = rigs.ex_lube_tank.get_fluid(1)
      local a2 = (f2 and f2.amount) or 0
      assert_true(a1 < 19999.0 and math.abs(a2 - a1) < 0.01,
        string.format("Core #1 Same-Tick Force-Sync Guard: lube drawn then zero extra on same-tick sync (%.2f -> %.2f)", a1, a2))
    end
    return false
  end

  -- ==========================================================================
  -- TICK 510: Remove Fan on Core #13 Rapid-Fire Launcher D (after 3 shots @ 22, 262, 502)
  -- ==========================================================================
  if tick == 510 then
    if rigs.md_d_fan and rigs.md_d_fan.valid then
      rigs.md_d_fan.destroy()
      rigs.md_d_fan = nil
    end
    return false
  end

  -- ==========================================================================
  -- TICK 660: Verify 1200-Tile Mass Driver Delivery, Conservation & Flywheel Recovery
  --           Then Arm Mid-Flight Catcher Removal Conservation Rig (5E)
  -- ==========================================================================
  if tick == 660 then
    local l_rem = rigs.md_b_launcher.get_item_count("iron-plate")
    local c_got = rigs.md_b_catcher.get_item_count("iron-plate")
    local s13_b = remote.call(API, "get_megacore_state", rigs.md_b_launcher.unit_number)
    local s13_bc = remote.call(API, "get_megacore_state", rigs.md_b_catcher.unit_number)
    local shot_j = (s13_b and s13_b.custom and s13_b.custom.last_shot_j) or 14e6
    local rec_j = (s13_bc and s13_bc.custom and s13_bc.custom.total_recovered_j) or 0

    assert_true(l_rem == 0 and c_got == 400 and (s13_b.custom.in_flight_count or 0) == 0,
      string.format("Core #13 100%% Conservation: 400 iron-plate delivered 1196 tiles losslessly (launcher=%d, catcher=%d)",
        l_rem, c_got))
    assert_true(rec_j > 0 and rec_j <= 0.45 * shot_j + 1.0
      and (rigs.md_b_fw_energy_seen or 0) > 10000.0
      and (rigs.md_b_fw_energy_seen or 0) <= 0.46 * shot_j,
      string.format("Core #13 Conserved Flywheel Recovery: recovered=%.2f MJ & fw_peak=%.2f MJ <= 45%% of %.2f MJ shot",
        rec_j / 1e6, (rigs.md_b_fw_energy_seen or 0) / 1e6, shot_j / 1e6))

    -- Arm Rig 5E: insert 200 copper-plate so pod departs on next Slot 22 (tick 682, arrives ~772)
    rigs.md_e_launcher.insert({ name = "copper-plate", count = 200 })
    return false
  end

  -- Tick 710: Confirm pod is actually in mid-flight, THEN destroy Catcher E!
  if tick == 710 then
    local s13_e = remote.call(API, "get_megacore_state", rigs.md_e_launcher.unit_number)
    assert_true(s13_e ~= nil and (s13_e.custom.total_shots or 0) >= 1
      and (s13_e.custom.in_flight_count or 0) >= 1
      and rigs.md_e_launcher.get_item_count("copper-plate") == 0,
      string.format("Core #13 Mid-Flight Armed: pod departed before catcher removal (shots=%d, inflight=%d, rem=%d)",
        s13_e and s13_e.custom and s13_e.custom.total_shots or -1,
        s13_e and s13_e.custom and s13_e.custom.in_flight_count or -1,
        rigs.md_e_launcher.get_item_count("copper-plate")))
    if rigs.md_e_catcher and rigs.md_e_catcher.valid then
      rigs.md_e_catcher.destroy({ raise_destroy = true })
      rigs.md_e_catcher = nil
    end
    return false
  end

  -- Tick 840: Verify 0 lost & 0 duped items after mid-flight catcher removal!
  if tick == 840 then
    local back_in_launcher = rigs.md_e_launcher.get_item_count("copper-plate")
    local spilled = count_ground_items(surface, rigs.md_e_destroy_pos, 12.0, "copper-plate")
    local total = back_in_launcher + spilled
    assert_true(total == 200,
      string.format("Core #13 Mid-Flight Catcher Removal Conservation: 200 copper-plate intact (returned=%d, spilled=%d)",
        back_in_launcher, spilled))
    return false
  end

  -- ==========================================================================
  -- TICK 1380: Verify #1, #2, #8 Tripped Safely (0 HP Loss) -> Restore Cooling/Drains
  -- ==========================================================================
  if tick == 1380 then
    if (script.test_arg or "") == "megacores_wave1" then
      remote.call(API, "force_sync")
    end

    local p1 = remote.call(API, "get_protection_state", rigs.ex_full.unit_number)
    local p2 = remote.call(API, "get_protection_state", rigs.bh_full.unit_number)
    local p8 = remote.call(API, "get_protection_state", rigs.fp_t5.unit_number)

    assert_true(p1 and p1.tripped and p1.reason_key == "excavator-dust-clog"
      and rigs.ex_full.disabled_by_script and rigs.ex_full.health == rigs.ex_full.max_health,
      string.format("Core #1 #35 Dust-Clog Trip: safely paused with 0 HP loss (state=%s, reason=%s)",
        tostring(p1 and p1.state), tostring(p1 and p1.reason_key)))
    assert_true(p2 and p2.tripped and p2.reason_key == "borehole-blowout-preventer"
      and rigs.bh_full.disabled_by_script and rigs.bh_full.health == rigs.bh_full.max_health,
      string.format("Core #2 #35 BOP Trip: safely paused with 0 HP loss (state=%s, reason=%s)",
        tostring(p2 and p2.state), tostring(p2 and p2.reason_key)))
    assert_true(p8 and p8.tripped and p8.reason_key == "forging-die-overheat"
      and rigs.fp_t5.disabled_by_script and rigs.fp_t5.health == rigs.fp_t5.max_health,
      string.format("Core #8 #35 Die-Overheat Trip: safely paused with 0 HP loss (state=%s, reason=%s)",
        tostring(p8 and p8.state), tostring(p8 and p8.reason_key)))

    -- Snapshot pre-recovery counters
    rigs.ex_full_chest.get_inventory(defines.inventory.chest).clear()
    rigs.ex_trip_mined = rigs.ex_full_chest.get_item_count("iron-ore")
    rigs.bh_trip_crafts = rigs.bh_full.products_finished or 0
    rigs.fp_trip_crafts = rigs.fp_t5.products_finished or 0

    -- Restore cooling / drainage on #1, #2, #8
    rigs.ex_fan1 = place(surface, { name = "er-electric-fan", position = { OX + 47.0, OY + 14.0 }, direction = W }, assert_true)
    rigs.ex_fan2 = place(surface, { name = "er-electric-fan", position = { OX + 47.0, OY + 16.0 }, direction = W }, assert_true)
    rigs.bh_full.remove_fluid(5, 400)
    rigs.bh_full_acid_drain = spawn_inf_pipe(surface, OX + 43.5, OY + 42.5, "er-acid-effluent", 15, "void", assert_true)
    rigs.fp_t5_fan = place(surface, { name = "er-electric-fan", position = { OX + 104.0, OY + 50.0 }, direction = N }, assert_true)
    return false
  end

  -- ==========================================================================
  -- TICK 1620: Verify #13 Launcher D Rail-Overheat Trip (0 HP Loss) -> Restore Fan
  -- ==========================================================================
  if tick == 1620 then
    if (script.test_arg or "") == "megacores_wave1" then
      remote.call(API, "force_sync")
    end
    local p13 = remote.call(API, "get_protection_state", rigs.md_d_launcher.unit_number)
    local s13_d = remote.call(API, "get_megacore_state", rigs.md_d_launcher.unit_number)
    assert_true(p13 and p13.tripped and p13.reason_key == "mass-driver-rail-overheat"
      and rigs.md_d_launcher.health == rigs.md_d_launcher.max_health,
      string.format("Core #13 #35 Rail-Overheat Trip: rapid uncooled salvos locked out safely (u=%.2f, state=%s, shots30s=%d)",
        p13 and p13.u or -1, tostring(p13 and p13.state),
        s13_d and s13_d.custom and s13_d.custom.recent_shots_30s or -1))
    rigs.md_d_trip_shots = (s13_d and s13_d.custom and s13_d.custom.total_shots) or 0
    rigs.md_d_fan = place(surface, { name = "er-electric-fan", position = { OX + 144.0, OY + 88.0 }, direction = N }, assert_true)
    return false
  end

  -- ==========================================================================
  -- TICK 2250: Verify #1, #2, #8 Auto-Recovered to NOMINAL & Resumed Output
  --   (Restore at 1380 + 720 ticks recovery = ~2122 resume + 96 ticks LDS craft = ~2218)
  -- ==========================================================================
  if tick == 2250 then
    if (script.test_arg or "") == "megacores_wave1" then
      remote.call(API, "force_sync")
    end
    local p1 = remote.call(API, "get_protection_state", rigs.ex_full.unit_number)
    local p2 = remote.call(API, "get_protection_state", rigs.bh_full.unit_number)
    local p8 = remote.call(API, "get_protection_state", rigs.fp_t5.unit_number)

    assert_true(p1 and (not p1.tripped) and p1.state == "nominal" and (not rigs.ex_full.disabled_by_script)
      and rigs.ex_full_chest.get_item_count("iron-ore") > rigs.ex_trip_mined,
      string.format("Core #1 Auto-Recovery: cleared dust-clog to NOMINAL & resumed mining (+%d ore)",
        rigs.ex_full_chest.get_item_count("iron-ore") - rigs.ex_trip_mined))
    assert_true(p2 and (not p2.tripped) and p2.state == "nominal" and (not rigs.bh_full.disabled_by_script)
      and (rigs.bh_full.products_finished or 0) > rigs.bh_trip_crafts,
      string.format("Core #2 Auto-Recovery: cleared BOP trip to NOMINAL & resumed drilling (%d -> %d)",
        rigs.bh_trip_crafts, rigs.bh_full.products_finished or 0))
    assert_true(p8 and (not p8.tripped) and p8.state == "nominal" and (not rigs.fp_t5.disabled_by_script)
      and (rigs.fp_t5.products_finished or 0) > rigs.fp_trip_crafts,
      string.format("Core #8 Auto-Recovery: cleared die-overheat to NOMINAL & resumed forging (%d -> %d)",
        rigs.fp_trip_crafts, rigs.fp_t5.products_finished or 0))
    return false
  end

  -- ==========================================================================
  -- TICK 2370: Verify #13 Launcher D Auto-Recovered to NOMINAL & Actually Resumed Firing
  -- ==========================================================================
  if tick == 2370 then
    if (script.test_arg or "") == "megacores_wave1" then
      remote.call(API, "force_sync")
    end
    local p13 = remote.call(API, "get_protection_state", rigs.md_d_launcher.unit_number)
    local s13_d = remote.call(API, "get_megacore_state", rigs.md_d_launcher.unit_number)
    local post_shots = (s13_d and s13_d.custom and s13_d.custom.total_shots) or 0
    assert_true(p13 and (not p13.tripped) and p13.state == "nominal" and post_shots > rigs.md_d_trip_shots,
      string.format("Core #13 Auto-Recovery: cleared rail-overheat to NOMINAL & resumed firing (u=%.2f, state=%s, shots=%d -> %d)",
        p13 and p13.u or -1, tostring(p13 and p13.state), rigs.md_d_trip_shots, post_shots))
    if tlog then
      tlog("Wave 1 Megastructure Cores verification complete")
    end
    return true
  end

  return false
end

return M
