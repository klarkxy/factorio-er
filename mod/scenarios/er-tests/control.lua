-- Engineering Revolution: Comprehensive Wave 3 Automated Verification Suite
-- Covers ALL 10 Engineering Domains + Ground Endgame + Playtests 1-3 + Energy Conservation
-- + Prototype/Tech-DAG Audit + 50-Entity GUI Inspector Smoke Test + 100/1000-Machine Stress Modes.
-- Run strictly via silent WSL2 headless:
--   pwsh -File .\tools\run_tests.ps1 -TestTicks 2400
--   pwsh -File .\tools\run_tests.ps1 -EnableOptionalMods -TestTicks 2400

local trial_test = require("__engineering-revolution__/scenarios/er-tests/trial")

local state = {
  failed = false,
  failures = {},
  passed_count = 0,
  failed_count = 0
}

local function tlog(msg)
  log("[ER-TEST] " .. msg)
end

local function assert_true(cond, msg)
  if not cond then
    state.failed = true
    state.failed_count = state.failed_count + 1
    state.failures[#state.failures + 1] = msg
    tlog("FAIL: " .. msg)
  else
    state.passed_count = state.passed_count + 1
    tlog("PASS: " .. msg)
  end
end

local function assert_near(actual, expected, tol, msg)
  local a = actual or -999999
  local diff = math.abs(a - expected)
  if diff > tol then
    assert_true(false, string.format("%s (actual=%.4f, expected=%.4f, tol=%.4f)", msg, a, expected, tol))
  else
    assert_true(true, string.format("%s (actual=%.4f, expected=%.4f)", msg, a, expected))
  end
end

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  local ent = surface.create_entity(spec)
  if not (ent and ent.valid) then
    assert_true(false, string.format("Failed to place %s at (%.1f, %.1f)", tostring(spec.name), spec.position[1], spec.position[2]))
  end
  return ent
end

local function spawn_power_hub(surface, x, y)
  local eei = surface.create_entity{
    name = "electric-energy-interface",
    position = { x, y },
    force = "player"
  }
  if eei and eei.valid then
    eei.electric_buffer_size = 1e9
    eei.power_production = 2e8 / 60 -- 200 MW test source
    eei.power_usage = 0
    eei.energy = 1e9
  end
  local pole = surface.create_entity{
    name = "substation",
    position = { x + 3, y },
    force = "player"
  }
  return eei, pole
end

local function unlock_all_er_techs()
  local force = game.forces["player"]
  for name, tech in pairs(force.technologies) do
    if name:sub(1, 3) == "er-" or name == "steel-processing" or name == "oil-processing"
      or name == "advanced-oil-processing" or name == "automation" or name == "automation-2"
      or name == "logistics" or name == "fluid-handling" or name == "electronics"
      or name == "circuit-network" or name == "laser" or name == "uranium-processing" then
      tech.researched = true
    end
  end
end

-- ============================================================================
-- Canonical Prototype Lists (50 Entities, 4 Custom Items, 5 Fluids, 17 ER Techs)
-- ============================================================================
local ALL_50_ENTITIES = {
  -- Thermal (6)
  "er-combustion-chamber", "er-heat-pipe", "er-central-smelter",
  "er-heat-boiler", "er-thermal-accumulator", "er-waste-heat-recoverer",
  -- Mechanical (10)
  "er-waterwheel", "er-mechanical-assembler", "er-mechanical-drill",
  "er-steam-engine", "er-shaft", "er-shaft-corner", "er-shaft-junction",
  "er-clutch", "er-power-splitter", "er-flywheel",
  -- Pneumatic (4)
  "er-blower", "er-electric-fan", "er-air-duct", "er-cooling-fin",
  -- Power (3)
  "er-generator", "er-electric-motor", "er-electric-heater",
  -- Metallurgy (4)
  "er-blast-furnace", "er-molten-pool", "er-casting-machine", "er-rolling-mill",
  -- Chemistry (2)
  "er-distillation-stage", "er-reflux-condenser",
  -- Cryogenics (3)
  "er-heat-exchanger", "er-heat-pump", "er-cooling-tower",
  -- Optics (8)
  "er-laser-emitter", "er-optical-mirror", "er-beam-splitter", "er-beam-combiner",
  "er-focusing-lens", "er-optical-absorber", "er-optical-pv", "er-optical-processor",
  -- Electromagnetism (4)
  "er-magnet-pole", "er-superconducting-coil", "er-magnetic-sorter", "er-induction-heater",
  -- High-Energy (5)
  "er-particle-injector", "er-accelerator-cavity", "er-bending-magnet",
  "er-beam-extractor", "er-particle-target",
  -- Endgame (1)
  "er-joint-trial-hub"
}

local ALL_4_ITEMS = {
  "er-precision-frame", "er-superconducting-wire",
  "er-high-energy-matrix", "er-engineering-data"
}

local ALL_5_FLUIDS = {
  "er-molten-iron", "er-molten-copper", "er-molten-steel",
  "er-thermal-coolant", "er-reflux-vapor"
}

local ALL_17_TECHS = {
  "er-mechanical-transmission", "er-pneumatics", "er-thermal-engineering", "er-steam-power",
  "er-electrification", "er-continuous-metallurgy", "er-reflux-chemistry",
  "er-thermal-recovery", "er-cryogenics", "er-industrial-optics", "er-electromagnetism",
  "er-particle-acceleration", "er-ground-joint-trial",
  "er-infinite-mechanical-efficiency", "er-infinite-thermal-recovery",
  "er-infinite-optical-focus", "er-infinite-beam-luminosity"
}

-- ============================================================================
-- Arena Builder (flat grass + long shoreline water strip at y in [-25, -20])
-- ============================================================================
local function build_arena(surface, radius_chunks, min_x, max_x, min_y, max_y)
  surface.request_to_generate_chunks({ 0, 0 }, radius_chunks)
  surface.force_generate_chunk_requests()

  local tiles = {}
  for x = min_x, max_x do
    for y = min_y, max_y do
      local tname = (y >= -25 and y <= -20) and "water" or "grass-1"
      tiles[#tiles + 1] = { name = tname, position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  for _, e in ipairs(surface.find_entities({ { min_x, min_y }, { max_x, max_y } })) do
    if e.type ~= "character" then
      e.destroy()
    end
  end
end

-- ============================================================================
-- SUITE 1: Prototype, Recipe, Tech-Tree DAG & Module Audit
-- ============================================================================
local function run_suite_1_audit()
  tlog("=== SUITE 1: Prototype, Tech-Tree DAG & Module Audit ===")

  local loaded = remote.call("engineering_revolution", "get_loaded_modules")
  assert_true(#loaded == 13, string.format("All 13 ER runtime modules loaded (count=%d)", #loaded))

  -- 50 Entities
  local ent_missing = {}
  for _, name in ipairs(ALL_50_ENTITIES) do
    if not prototypes.entity[name] then ent_missing[#ent_missing + 1] = name end
  end
  assert_true(#ent_missing == 0, string.format("All 50 ER entities exist (missing=%d)", #ent_missing))

  -- 50 Placeable Items + 4 Custom Intermediates
  local item_missing = {}
  for _, name in ipairs(ALL_50_ENTITIES) do
    if not prototypes.item[name] then item_missing[#item_missing + 1] = name end
  end
  for _, name in ipairs(ALL_4_ITEMS) do
    if not prototypes.item[name] then item_missing[#item_missing + 1] = name end
  end
  assert_true(#item_missing == 0, string.format("All 54 ER items exist (missing=%d)", #item_missing))

  local data_item = prototypes.item["er-engineering-data"]
  assert_true(data_item ~= nil and data_item.type == "tool", "er-engineering-data registered as type='tool' for vanilla lab")

  -- 5 Fluids
  local fluid_missing = {}
  for _, name in ipairs(ALL_5_FLUIDS) do
    if not prototypes.fluid[name] then fluid_missing[#fluid_missing + 1] = name end
  end
  assert_true(#fluid_missing == 0, string.format("All 5 custom fluids exist (missing=%d)", #fluid_missing))

  -- 102 ER Recipes (50 buildings + 41 core processes + 2 multi-stage distillation cuts + 9 per-phase trial recipes; excluding auto-generated recycler/barrel recipes)
  local er_recipe_count = 0
  local er_recipes = {}
  local extra_recipes = {}
  for name, rproto in pairs(prototypes.recipe) do
    if name:sub(1, 3) == "er-" and not name:match("%-recycling$") and not name:match("%-barrel$") then
      er_recipe_count = er_recipe_count + 1
      er_recipes[name] = rproto
    elseif name:sub(1, 3) == "er-" then
      extra_recipes[#extra_recipes + 1] = name
    end
  end
  tlog("Auto-generated ER recycler/barrel recipes excluded: " .. tostring(#extra_recipes))
  assert_true(er_recipe_count == 102, string.format("All 102 ER recipes exist (actual=%d)", er_recipe_count))

  -- 17 ER Technologies
  local tech_missing = {}
  for _, name in ipairs(ALL_17_TECHS) do
    if not prototypes.technology[name] then tech_missing[#tech_missing + 1] = name end
  end
  assert_true(#tech_missing == 0, string.format("All 17 ER technologies exist (missing=%d)", #tech_missing))

  -- Tech Tree DAG: Cycle Check (Kahn topological sort across ALL technologies) + Reachability
  local indeg = {}
  local dependents = {}
  local total_techs = 0
  for name, tproto in pairs(prototypes.technology) do
    total_techs = total_techs + 1
    indeg[name] = 0
    dependents[name] = dependents[name] or {}
  end
  for name, tproto in pairs(prototypes.technology) do
    for pname in pairs(tproto.prerequisites or {}) do
      if indeg[pname] ~= nil then
        indeg[name] = indeg[name] + 1
        dependents[pname] = dependents[pname] or {}
        dependents[pname][#dependents[pname] + 1] = name
      end
    end
  end

  local queue = {}
  local reachable = {}
  for name, deg in pairs(indeg) do
    if deg == 0 then
      queue[#queue + 1] = name
      reachable[name] = true
    end
  end
  local qhead = 1
  local visited_count = 0
  while qhead <= #queue do
    local cur = queue[qhead]
    qhead = qhead + 1
    visited_count = visited_count + 1
    for _, nxt in ipairs(dependents[cur] or {}) do
      indeg[nxt] = indeg[nxt] - 1
      if indeg[nxt] == 0 then
        reachable[nxt] = true
        queue[#queue + 1] = nxt
      end
    end
  end
  assert_true(visited_count == total_techs, string.format("Full tech tree DAG is 100%% cycle-free (%d/%d techs)", visited_count, total_techs))

  local unreachable_er = {}
  for _, name in ipairs(ALL_17_TECHS) do
    if not reachable[name] then unreachable_er[#unreachable_er + 1] = name end
  end
  assert_true(#unreachable_er == 0, string.format("All 17 ER technologies reachable from start (unreachable=%d)", #unreachable_er))

  -- Verify every ER recipe is either enabled at start OR unlocked by at least one reachable technology
  local unlocked_recipes = {}
  for rname, rproto in pairs(er_recipes) do
    if rproto.enabled then
      unlocked_recipes[rname] = true
    end
  end
  for tname, tproto in pairs(prototypes.technology) do
    if reachable[tname] then
      for _, eff in ipairs(tproto.effects or {}) do
        if eff.type == "unlock-recipe" and eff.recipe then
          unlocked_recipes[eff.recipe] = true
        end
      end
    end
  end
  local orphan_recipes = {}
  for rname in pairs(er_recipes) do
    if not unlocked_recipes[rname] then
      orphan_recipes[#orphan_recipes + 1] = rname
    end
  end
  assert_true(#orphan_recipes == 0, string.format("All 102 ER recipes craftable/unlockable (orphans=%d)", #orphan_recipes))

  -- Verify vanilla lab accepts er-engineering-data and void energy for Stage 1
  local lab_proto = prototypes.entity["lab"]
  local lab_has_er_data = false
  if lab_proto and lab_proto.lab_inputs then
    for _, inp in ipairs(lab_proto.lab_inputs) do
      if inp == "er-engineering-data" then lab_has_er_data = true end
    end
  end
  assert_true(lab_has_er_data, "Vanilla lab accepts er-engineering-data for infinite ER technologies")
end

-- ============================================================================
-- Setup All Interactive Engineering Rigs (Suites 2 through 6)
-- ============================================================================
local function setup_all_rigs(surface)
  unlock_all_er_techs()
  state.rigs = {}

  -- --------------------------------------------------------------------------
  -- SUITE 2: PLAYTEST 1 — Same Row 3 Products + Cold-Start Clutch + Power Splitter
  -- Shoreline is y=-20 water / y=-19 grass. Waterwheels sit at y=-18.5 facing NORTH.
  -- --------------------------------------------------------------------------
  -- 2A: Waterwheel (-89.5, -18.5) -> 3 assemblers (gears, pipes, transport-belt)
  local can_shore = surface.can_place_entity{ name = "er-waterwheel", position = { -89.5, -18.5 }, direction = defines.direction.north, force = "player" }
  local can_inland = surface.can_place_entity{ name = "er-waterwheel", position = { -89.5, -5.5 }, direction = defines.direction.north, force = "player" }
  local can_water = surface.can_place_entity{ name = "er-waterwheel", position = { -89.5, -22.5 }, direction = defines.direction.north, force = "player" }
  assert_true(can_shore and (not can_inland) and (not can_water), "Waterwheel shoreline placement rules strictly enforced")

  local p1_ww = place(surface, { name = "er-waterwheel", position = { -89.5, -18.5 }, direction = defines.direction.north })
  local p1_a1 = place(surface, { name = "er-mechanical-assembler", position = { -86.5, -18.5 }, direction = defines.direction.north })
  local p1_a2 = place(surface, { name = "er-mechanical-assembler", position = { -83.5, -18.5 }, direction = defines.direction.north })
  local p1_a3 = place(surface, { name = "er-mechanical-assembler", position = { -80.5, -18.5 }, direction = defines.direction.north })
  p1_a1.set_recipe("iron-gear-wheel")
  p1_a2.set_recipe("pipe")
  p1_a3.set_recipe("transport-belt")
  p1_a1.insert({ name = "iron-plate", count = 500 })
  p1_a2.insert({ name = "iron-plate", count = 500 })
  p1_a3.insert({ name = "iron-plate", count = 500 })
  p1_a3.insert({ name = "iron-gear-wheel", count = 500 })
  state.rigs.p1 = { ww = p1_ww, a1 = p1_a1, a2 = p1_a2, a3 = p1_a3 }

  -- 2B: Cold-Start Clutch Rig
  -- Waterwheel (-69.5, -18.5) -> Clutch (-67.5, -18.5) -> Assembler (-65.5, -18.5)
  -- Wait: Waterwheel East port is tile (-69, -19), exits East to (-68, -19).
  -- Clutch at (-67.5, -18.5) is tile (-68, -19) (4-way ports!), connects West to WW and East to (-67, -19).
  -- Assembler at (-65.5, -18.5) has West port at tile (-67, -19) -> PERFECT!
  local cs_ww = place(surface, { name = "er-waterwheel", position = { -69.5, -18.5 }, direction = defines.direction.north })
  local cs_clutch = place(surface, { name = "er-clutch", position = { -67.5, -18.5 }, direction = defines.direction.north })
  local cs_comb = place(surface, { name = "constant-combinator", position = { -67.5, -16.5 }, direction = defines.direction.north })
  -- Connect red circuit wire between combinator and clutch, set condition signal-A > 0 (initially off -> disengaged!)
  local c_conn = cs_comb.get_wire_connector(defines.wire_connector_id.circuit_red, true)
  local l_conn = cs_clutch.get_wire_connector(defines.wire_connector_id.circuit_red, true)
  c_conn.connect_to(l_conn, false)
  local cb = cs_clutch.get_or_create_control_behavior()
  cb.circuit_enable_disable = true
  cb.circuit_condition = {
    first_signal = { type = "virtual", name = "signal-A" },
    comparator = ">",
    constant = 0
  }
  local cs_asm = place(surface, { name = "er-mechanical-assembler", position = { -65.5, -18.5 }, direction = defines.direction.north })
  cs_asm.set_recipe("iron-gear-wheel")
  local cs_chest = place(surface, { name = "steel-chest", position = { -65.5, -15.5 } })
  cs_chest.insert({ name = "iron-plate", count = 100 })
  local cs_ins = place(surface, { name = "burner-inserter", position = { -65.5, -16.5 }, direction = defines.direction.south })
  cs_ins.insert({ name = "coal", count = 10 })
  state.rigs.cold = { ww = cs_ww, clutch = cs_clutch, comb = cs_comb, asm = cs_asm, ins = cs_ins }

  -- 2C: Power Splitter Rig (protects blower on North branch vs 4 bus assemblers)
  -- Waterwheel (-49.5, -18.5) -> South shaft (-49.5, -16.5) -> Power Splitter (-49.5, -15.5) facing EAST!
  -- Wait: Splitter facing EAST has PROTECTED port = EAST (exits to tile -49, -16), bus ports N/S/W!
  -- Let's make it super clean: Waterwheel (-49.5, -18.5) South port tile (-50, -18) exits S to (-50, -17).
  -- Shaft (-49.5, -16.5) tile (-50, -17) N/S -> Shaft (-49.5, -15.5) tile (-50, -16) N/S -> Splitter (-49.5, -14.5) tile (-50, -15) facing WEST (protected = WEST!).
  -- Protected West branch: Blower (2x2) at (-51.0, -14.0) facing NORTH -> covers x={-52,-51}, y={-15,-14}; East port at (-51,-15) connects to Splitter West port (-50,-15)!
  -- Main bus East of Splitter: 4 assemblers at (-47.5, -14.5), (-44.5, -14.5), (-41.5, -14.5), (-38.5, -14.5) -> first asm West port is (-49, -15) connecting to Splitter East port (-50, -15)!
  local sp_ww = place(surface, { name = "er-waterwheel", position = { -49.5, -18.5 }, direction = defines.direction.north })
  place(surface, { name = "er-shaft", position = { -49.5, -16.5 }, direction = defines.direction.north })
  place(surface, { name = "er-shaft", position = { -49.5, -15.5 }, direction = defines.direction.north })
  local sp_split = place(surface, { name = "er-power-splitter", position = { -49.5, -14.5 }, direction = defines.direction.west })
  local sp_blower = place(surface, { name = "er-blower", position = { -51.0, -14.0 }, direction = defines.direction.north })
  local sp_asms = {}
  for i = 1, 4 do
    local a = place(surface, { name = "er-mechanical-assembler", position = { -47.5 + (i - 1) * 3, -14.5 }, direction = defines.direction.north })
    a.set_recipe("iron-gear-wheel")
    a.insert({ name = "iron-plate", count = 500 })
    sp_asms[i] = a
  end
  state.rigs.splitter = { ww = sp_ww, splitter = sp_split, blower = sp_blower, asms = sp_asms }

  -- --------------------------------------------------------------------------
  -- SUITE 3: PLAYTEST 2 — Finite Coal + 1 Waterwheel + Thermal/Airflow/Steam + Conservation
  -- --------------------------------------------------------------------------
  -- 3A: Direct Waterwheel vs Blower->Combustion->Boiler->Steam->Flywheel+3 Assemblers
  -- Direct baseline is already p1 (3 assemblers @ 40 RPM = 0.667x).
  -- Rig B at x = -15..5:
  -- Waterwheel (-14.5, -18.5) -> Blower (-12.0, -18.0) facing SOUTH (blows South onto Combustion Chamber!)
  -- Wait: Waterwheel East port is tile (-14, -19), exits East to (-13, -19).
  -- Blower (2x2) at (-12.0, -18.0) covers x={-13,-12}, y={-19,-18}. Facing SOUTH:
  -- Local West ports (-0.5,-0.5) & (-0.5,0.5) rotated SOUTH (180°) become East ports; local East ports become West ports at (-13,-19) & (-13,-18) facing WEST!
  -- Connects cleanly to Waterwheel East port (-14,-19)! And blows SOUTH across y in [-17, -12], x in [-13, -12]!
  local p2_ww = place(surface, { name = "er-waterwheel", position = { -14.5, -18.5 }, direction = defines.direction.north })
  local p2_blower = place(surface, { name = "er-blower", position = { -12.0, -18.0 }, direction = defines.direction.south })
  local p2_chamber = place(surface, { name = "er-combustion-chamber", position = { -12.5, -14.5 } }) -- covers x={-14,-13,-12}, y={-16,-15,-14} -> overlaps blower cone!
  p2_chamber.insert({ name = "coal", count = 50 })
  -- Heat pipes going East from chamber (-10.5, -14.5) .. (-7.5, -14.5)
  for hx = -10, -7 do
    place(surface, { name = "er-heat-pipe", position = { hx - 0.5, -14.5 } })
  end
  -- Central Smelter at (-5.5, -14.5): West heat port at (-7, -15) connects to heat-pipe at (-8, -15)!
  -- Wait: hx=-7 -> x = -7.5 -> tile -8. Smelter at (-5.5, -14.5) covers tiles x={-7,-6,-5}, y={-16,-15,-14}. West heat port is (-7, -15), exits West to (-8, -15) -> PERFECT!
  local p2_smelter = place(surface, { name = "er-central-smelter", position = { -5.5, -14.5 } })
  p2_smelter.insert({ name = "iron-ore", count = 200 })

  -- Waste Heat Recoverer adjacent to Central Smelter (at (-5.5, -11.5)? Wait: 2x2 center is integer -> (-5.0, -12.0) covers x={-6,-5}, y={-13,-12}, distance 1 tile from smelter y=-14!)
  local p2_recov = place(surface, { name = "er-waste-heat-recoverer", position = { -5.0, -12.0 } })
  -- Attach a heat pipe & cooling fin to waste-heat recoverer for passive decay check later
  local p2_recov_pipe = place(surface, { name = "er-heat-pipe", position = { -4.5, -10.5 } })
  local p2_recov_fin = place(surface, { name = "er-cooling-fin", position = { -4.5, -9.5 } })

  -- Branch heat pipe South from (-9.5, -14.5) -> (-9.5, -13.5) -> Heat Boiler at (-9.5, -12.0) facing SOUTH?
  -- Easier: Heat Boiler facing NORTH at (-9.5, -16.0):
  -- Wait: Boiler (3x2) facing NORTH at (-9.5, -16.0) covers x={-11,-10,-9}, y={-17,-16}.
  -- Its South heat port is offset (0, +0.5) -> (-9.5, -15.5) = tile (-10, -16), exits SOUTH to (-10, -15)!
  -- And our heat pipe at hx=-9 -> (-9.5, -14.5) is tile (-10, -15) -> PERFECT direct connection!
  local p2_boiler = place(surface, { name = "er-heat-boiler", position = { -9.5, -16.0 }, direction = defines.direction.north })
  -- Attach water source tank on boiler West water port (-11, -16) -> pipe at (-11.5, -15.5)? Actually just keep boiler topped up or connect a storage tank with 20,000 water!
  local p2_water_tank = place(surface, { name = "storage-tank", position = { -12.5, -15.5 } })
  -- Wait: chamber is at (-12.5, -14.5), so put water tank on EAST side of boiler!
  -- Boiler East water port is offset (+1, +0.5) -> (-8.5, -15.5) = tile (-9, -16), exits East to (-8, -16).
  if p2_water_tank and p2_water_tank.valid then p2_water_tank.destroy() end
  place(surface, { name = "pipe", position = { -7.5, -15.5 } })
  local p2_wtank = place(surface, { name = "storage-tank", position = { -5.5, -17.5 }, direction = defines.direction.north })
  -- Connect pipe from (-7.5,-15.5) -> (-7.5,-16.5) -> (-6.5,-16.5)? Even simpler: just inject water periodically or connect pipe directly to infinity-pipe!
  if p2_wtank and p2_wtank.valid then p2_wtank.destroy() end
  -- Use Factorio built-in infinity-pipe for clean continuous 15C water supply (and we can clear it during cutoff test!)
  local p2_water_src = place(surface, { name = "infinity-pipe", position = { -7.5, -15.5 } })
  p2_water_src.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })

  -- Steam Engine directly North of Boiler:
  -- Boiler steam out (North) is (-9.5, -16.5) = tile (-10, -17), exits NORTH to (-10, -18).
  -- Steam Engine (3x3) at (-9.5, -18.5) has South steam port at (-9.5, -17.5) = tile (-10, -18), exits SOUTH to (-10, -17) -> PERFECT!
  -- Wait: y=-18.5 is grass (y=-19,-18,-17), y=-20 is water! Check Steam Engine collision box: y in [-19.7, -17.3] -> -19.7 is tile -20 (WATER)!
  -- Aha! Good catch! Move the entire Rig B south by 10 tiles (y = -8 .. 5) using shafts from the waterwheel!
  -- Let's destroy the temporary p2 entities above and place Rig B cleanly at y = -6..+4!
  p2_blower.destroy()
  p2_chamber.destroy()
  p2_smelter.destroy()
  p2_recov.destroy()
  p2_recov_pipe.destroy()
  p2_recov_fin.destroy()
  p2_boiler.destroy()
  p2_water_src.destroy()
  for _, e in ipairs(surface.find_entities_filtered{ name = { "er-heat-pipe", "pipe" }, area = { { -15, -18 }, { -4, -10 } } }) do
    e.destroy()
  end

  -- Clean Rig B (all strictly on grass y >= -18!):
  -- Waterwheel at (-14.5, -18.5) -> shafts South at (-14.5, -16.5) .. (-14.5, -11.5) -> Blower at (-14.0, -9.0) facing SOUTH (blows South onto Chamber at (-14.5, -5.5))!
  for sy = -16, -11 do
    place(surface, { name = "er-shaft", position = { -14.5, sy - 0.5 }, direction = defines.direction.north })
  end
  -- Blower at (-14.0, -10.0)? Let's check: shaft at (-14.5, -11.5) is tile (-15, -12), South port exits to (-15, -11).
  -- Blower (2x2) at (-14.0, -10.0) covers x={-15,-14}, y={-11,-10}. Facing SOUTH: local South ports rotated 180° are NORTH ports at (-15,-11) & (-14,-11) facing NORTH!
  -- So Blower at (-14.0, -10.0) facing SOUTH connects NORTH to shaft (-15,-12) and blows SOUTH across y in [-9..-4], x in [-15,-14]!
  p2_blower = place(surface, { name = "er-blower", position = { -14.0, -10.0 }, direction = defines.direction.south })
  p2_chamber = place(surface, { name = "er-combustion-chamber", position = { -14.5, -6.5 } }) -- covers x={-16,-15,-14}, y={-8,-7,-6}
  p2_chamber.insert({ name = "coal", count = 80 })
  for hx = -12, -8 do
    place(surface, { name = "er-heat-pipe", position = { hx - 0.5, -6.5 } })
  end
  -- Heat pipe at hx=-10 -> (-10.5, -6.5) = tile (-11, -7).
  -- Boiler at (-10.5, -8.0) facing NORTH covers x={-12,-11,-10}, y={-9,-8}; South heat port at tile (-11, -8) exits S to (-11, -7)!
  p2_boiler = place(surface, { name = "er-heat-boiler", position = { -10.5, -8.0 }, direction = defines.direction.north })
  -- Boiler East water port at (-10, -8) exits East to (-9, -8) -> infinity-pipe at (-8.5, -7.5)!
  p2_water_src = place(surface, { name = "infinity-pipe", position = { -8.5, -7.5 } })
  p2_water_src.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  -- Steam Engine at (-10.5, -10.5) facing NORTH: covers x={-12,-11,-10} (1-tile gap from blower x={-15,-14} -> pure steam shaft!)
  local p2_steam = place(surface, { name = "er-steam-engine", position = { -10.5, -10.5 }, direction = defines.direction.north })
  -- Flywheel + 3 Mechanical Assemblers East of Steam Engine along y = -10.5!
  local p2_fly = place(surface, { name = "er-flywheel", position = { -7.5, -10.5 }, direction = defines.direction.north })
  local p2_asms = {}
  for i = 1, 3 do
    local a = place(surface, { name = "er-mechanical-assembler", position = { -4.5 + (i - 1) * 3, -10.5 }, direction = defines.direction.north })
    a.set_recipe("iron-gear-wheel")
    a.insert({ name = "iron-plate", count = 500 })
    p2_asms[i] = a
  end
  -- Central Smelter East of heat pipe hx=-8 (-8.5, -6.5 = tile -9, -7) -> at (-6.5, -6.5) West heat port (-8, -7) exits W to (-9, -7)!
  p2_smelter = place(surface, { name = "er-central-smelter", position = { -6.5, -6.5 } })
  p2_smelter.insert({ name = "iron-ore", count = 300 })
  -- Waste Heat Recoverer 1 air tile South of Central Smelter (within 2-tile scan radius, zero direct heat-pipe conduction!)
  p2_recov = place(surface, { name = "er-waste-heat-recoverer", position = { -6.0, -3.0 } })
  p2_recov_pipe = place(surface, { name = "er-heat-pipe", position = { -5.5, -1.5 } })
  p2_recov_fin = place(surface, { name = "er-cooling-fin", position = { -5.5, -0.5 } })

  state.rigs.p2 = {
    ww = p2_ww, blower = p2_blower, chamber = p2_chamber, boiler = p2_boiler,
    water_src = p2_water_src, steam = p2_steam, flywheel = p2_fly, asms = p2_asms,
    smelter = p2_smelter, recov = p2_recov, recov_fin = p2_recov_fin
  }

  -- 3B: Combustion Chamber Conservation Pair (Unblown vs Blown, identical 20 coal + heat pipe + thermal accumulator sink)
  -- Unblown chamber at (10.5, -6.5) + heat pipe + accumulator sink (so temp stays < 995C and both burn actively!)
  local cc_unblown = place(surface, { name = "er-combustion-chamber", position = { 10.5, -6.5 } })
  cc_unblown.insert({ name = "coal", count = 20 })
  place(surface, { name = "er-heat-pipe", position = { 12.5, -6.5 } })
  local acc_unblown = place(surface, { name = "er-thermal-accumulator", position = { 14.5, -6.5 } })

  -- Blown chamber at (10.5, 4.5) + Waterwheel/Blower (via electric fan or waterwheel? Use waterwheel at (10.5, -18.5) or electric-fan! Wait: test blower specifically!)
  -- Place Waterwheel at (20.5, -18.5) -> Blower at (23.0, -18.0) facing SOUTH -> Blown chamber at (22.5, -14.5) + heat pipe + accumulator!
  local cc_ww = place(surface, { name = "er-waterwheel", position = { 20.5, -18.5 }, direction = defines.direction.north })
  local cc_blower = place(surface, { name = "er-blower", position = { 23.0, -18.0 }, direction = defines.direction.south })
  local cc_blown = place(surface, { name = "er-combustion-chamber", position = { 22.5, -14.5 } })
  cc_blown.insert({ name = "coal", count = 20 })
  place(surface, { name = "er-heat-pipe", position = { 24.5, -14.5 } })
  local acc_blown = place(surface, { name = "er-thermal-accumulator", position = { 26.5, -14.5 } })

  -- 3C: Stone Furnace Airflow Boost Pair (Unblown vs Blown)
  local sf_unblown = place(surface, { name = "stone-furnace", position = { 11.0, -11.0 } })
  sf_unblown.insert({ name = "coal", count = 20 })
  sf_unblown.insert({ name = "iron-ore", count = 100 })
  -- Blown stone furnace directly in front of cc_blower at (23.0, -16.0)? Wait: chamber is at (22.5, -14.5) occupying y={-16,-15,-14}.
  -- Place stone furnace at (23.0, -17.0)? No, 2x2 needs 2 tiles. Put a second blower off cc_ww's West port at (18.0, -18.0) facing SOUTH -> stone furnace at (18.0, -15.0)!
  local sf_blower = place(surface, { name = "er-blower", position = { 18.0, -18.0 }, direction = defines.direction.south })
  local sf_blown = place(surface, { name = "stone-furnace", position = { 18.0, -15.0 } })
  sf_blown.insert({ name = "coal", count = 20 })
  sf_blown.insert({ name = "iron-ore", count = 100 })

  state.rigs.thermal_cons = {
    cc_unblown = cc_unblown, acc_unblown = acc_unblown,
    cc_blown = cc_blown, acc_blown = acc_blown, cc_blower = cc_blower,
    sf_unblown = sf_unblown, sf_blown = sf_blown, sf_blower = sf_blower
  }

  -- --------------------------------------------------------------------------
  -- SUITE 4: PLAYTEST 3 — Electrification, Idle 0-RPM, Remote Motor & Closed Loop Decay
  -- --------------------------------------------------------------------------
  -- 4A: Idle Generator (0 RPM draw -> sibling assembler gets full 120 RPM = 2.0x!)
  local g_ww = place(surface, { name = "er-waterwheel", position = { 40.5, -18.5 }, direction = defines.direction.north })
  local g_gen = place(surface, { name = "er-generator", position = { 43.5, -18.5 }, direction = defines.direction.north })
  local g_asm = place(surface, { name = "er-mechanical-assembler", position = { 46.5, -18.5 }, direction = defines.direction.north })
  g_asm.set_recipe("iron-gear-wheel")
  g_asm.insert({ name = "iron-plate", count = 500 })
  local g_pole1 = place(surface, { name = "small-electric-pole", position = { 43.5, -16.5 } })
  -- Remote motor + drill + assembler (initially disconnected by power pole gap; we'll bridge it at tick 180!)
  for ox = 42, 48 do
    for oy = -6, -2 do
      surface.create_entity{ name = "iron-ore", position = { ox, oy }, amount = 5000 }
    end
  end
  local rem_motor = place(surface, { name = "er-electric-motor", position = { 43.5, -4.5 }, direction = defines.direction.north })
  local rem_drill = place(surface, { name = "er-mechanical-drill", position = { 46.5, -4.5 }, direction = defines.direction.north })
  local rem_chest = place(surface, { name = "steel-chest", position = { 46.5, -6.5 } })
  local rem_asm = place(surface, { name = "er-mechanical-assembler", position = { 40.5, -4.5 }, direction = defines.direction.north })
  rem_asm.set_recipe("iron-gear-wheel")
  rem_asm.insert({ name = "iron-plate", count = 500 })
  local rem_pole = place(surface, { name = "small-electric-pole", position = { 43.5, -6.5 } })

  -- 4B: Closed Generator <-> Motor Conservation Loop (strictly isolated electric & shaft network!)
  local loop_gen = place(surface, { name = "er-generator", position = { 60.5, -10.5 }, direction = defines.direction.north })
  local loop_mot = place(surface, { name = "er-electric-motor", position = { 63.5, -10.5 }, direction = defines.direction.north })
  local loop_asm = place(surface, { name = "er-mechanical-assembler", position = { 66.5, -10.5 }, direction = defines.direction.north })
  loop_asm.set_recipe("iron-gear-wheel")
  loop_asm.insert({ name = "iron-plate", count = 200 })
  place(surface, { name = "small-electric-pole", position = { 62.5, -8.5 } })
  loop_mot.energy = 1e6 -- Seed 1 MJ initial pulse (no external power!)

  state.rigs.p3 = {
    ww = g_ww, gen = g_gen, sibling_asm = g_asm, pole1 = g_pole1,
    rem_motor = rem_motor, rem_drill = rem_drill, rem_chest = rem_chest, rem_asm = rem_asm, rem_pole = rem_pole,
    loop_gen = loop_gen, loop_mot = loop_mot, loop_asm = loop_asm
  }

  -- --------------------------------------------------------------------------
  -- SUITE 5: Metallurgy + Chemistry + Cryogenics (all powered by dedicated test substation at y=20)
  -- --------------------------------------------------------------------------
  spawn_power_hub(surface, -60, 20)
  spawn_power_hub(surface, -42, 20)
  spawn_power_hub(surface, -24, 20)
  spawn_power_hub(surface, -6, 20)
  spawn_power_hub(surface, 12, 20)
  spawn_power_hub(surface, 30, 20)

  -- 5A: Metallurgy: Blast Furnace (4x4 at (-58, 16)) + electric-heater + electric-fan -> Molten Pool -> Casting + Rolling Mill
  local met_bf = place(surface, { name = "er-blast-furnace", position = { -58.0, 16.0 }, direction = defines.direction.north })
  met_bf.set_recipe("er-melt-iron-ore")
  met_bf.insert({ name = "iron-ore", count = 200 })
  -- Heat connections on blast furnace S (-0.5, 1.5) & (0.5, 1.5) -> tiles (-59, 17) & (-58, 17) exit S to y=18.
  -- Electric Heater (2x2) at (-58.0, 19.0) covers x={-59,-58}, y={18,19} -> direct heat connection!
  local met_heater = place(surface, { name = "er-electric-heater", position = { -58.0, 19.0 } })
  met_heater.temperature = 700
  met_bf.temperature = 650
  -- Electric Fan blowing EAST onto blast furnace from (-62.0, 16.0)
  local met_fan = place(surface, { name = "er-electric-fan", position = { -62.0, 16.0 }, direction = defines.direction.east })
  -- Molten Pool directly North of Blast Furnace: BF N out at (-58.5, 14.5) = tile (-59, 14) & (-58, 14) exits N to y=13.
  -- Molten Pool (3x3) at (-58.5, 12.5) covers y={11,12,13}, South port at (-59, 13) exits S to (-59, 14) -> PERFECT!
  local met_pool = place(surface, { name = "er-molten-pool", position = { -58.5, 12.5 }, direction = defines.direction.north })
  -- Casting Machine directly East of Molten Pool at (-55.5, 12.5): West molten in connects to Pool East out!
  local met_cast = place(surface, { name = "er-casting-machine", position = { -55.5, 12.5 }, direction = defines.direction.north })
  met_cast.set_recipe("er-cast-iron-gear")
  -- Rolling Mill (shaft RPM driven via electric-motor!) at (-50.5, 12.5), fed molten steel directly via infinity-pipe on North port!
  local met_rm_motor = place(surface, { name = "er-electric-motor", position = { -47.5, 12.5 }, direction = defines.direction.north })
  local met_rm = place(surface, { name = "er-rolling-mill", position = { -50.5, 12.5 }, direction = defines.direction.north })
  met_rm.set_recipe("er-roll-steel-plate")
  local met_steel_src = place(surface, { name = "infinity-pipe", position = { -50.5, 10.5 } })
  met_steel_src.set_infinity_pipe_filter({ name = "er-molten-steel", percentage = 1.0, temperature = 1600, mode = "at-least" })

  state.rigs.metallurgy = {
    bf = met_bf, heater = met_heater, fan = met_fan, pool = met_pool,
    cast = met_cast, rm = met_rm, rm_motor = met_rm_motor
  }

  -- 5B: Chemistry: Distillation Stage + Chilled Reflux Condenser (2x speed) vs Ambient Condenser (1x speed)
  local ch_stage = place(surface, { name = "er-distillation-stage", position = { -36.5, 14.5 }, direction = defines.direction.north })
  ch_stage.set_recipe("er-distill-crude-light-bias")
  ch_stage.temperature = 400
  -- Heat supply under distillation stage S ports (-38, 15) & (-36, 15) -> heat pipes + electric heater
  place(surface, { name = "er-heat-pipe", position = { -37.5, 16.5 } })
  local ch_heater = place(surface, { name = "er-electric-heater", position = { -37.0, 18.0 } })
  ch_heater.temperature = 450
  -- Crude oil into Stage West (-38.5, 14.5)
  local ch_oil = place(surface, { name = "infinity-pipe", position = { -38.5, 14.5 } })
  ch_oil.set_infinity_pipe_filter({ name = "crude-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
  -- Output void pipes on Stage N (-37.5, 12.5), (-36.5, 12.5), (-35.5, 12.5)
  for ox = -37.5, -35.5, 1 do
    local p = place(surface, { name = "infinity-pipe", position = { ox, 12.5 } })
    p.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" })
  end
  -- Reflux Condenser directly South of Stage (so Condenser N output er-reflux-vapor connects into Stage S input!):
  -- Stage S input is (-36.5, 15.5) = tile (-37, 15) exits South to (-37, 16).
  -- Put 1 pipe at (-36.5, 16.5) -> Condenser at (-36.5, 18.5)? Wait: heater is at (-37, 18). Move heater to (-35.0, 18.0) via pipe (-35.5, 16.5)!
  ch_heater.destroy()
  for _, e in ipairs(surface.find_entities_filtered{ name = "er-heat-pipe", area = { { -39, 15 }, { -34, 19 } } }) do e.destroy() end
  place(surface, { name = "er-heat-pipe", position = { -35.5, 16.5 } })
  ch_heater = place(surface, { name = "er-electric-heater", position = { -34.0, 17.0 } })
  ch_heater.temperature = 450
  -- Now Condenser directly South of Stage at (-36.5, 17.5): Condenser N out at (-37, 16) connects straight to Stage S in (-37, 15)!
  local ch_cond = place(surface, { name = "er-reflux-condenser", position = { -36.5, 17.5 }, direction = defines.direction.north })
  ch_cond.set_recipe("er-condense-reflux-cryo")
  local ch_loil = place(surface, { name = "infinity-pipe", position = { -36.5, 19.5 } })
  ch_loil.set_infinity_pipe_filter({ name = "light-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
  local ch_cool = place(surface, { name = "infinity-pipe", position = { -38.5, 17.5 } })
  ch_cool.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -40, mode = "at-least" })
  -- Ambient condenser comparison at (-30.5, 17.5) with 15C water
  local ch_cond_amb = place(surface, { name = "er-reflux-condenser", position = { -30.5, 17.5 }, direction = defines.direction.north })
  ch_cond_amb.set_recipe("er-condense-reflux-vapor")
  local ch_amb_l = place(surface, { name = "infinity-pipe", position = { -30.5, 19.5 } })
  ch_amb_l.set_infinity_pipe_filter({ name = "light-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
  local ch_amb_w = place(surface, { name = "infinity-pipe", position = { -32.5, 17.5 } })
  ch_amb_w.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })

  state.rigs.chemistry = {
    stage = ch_stage, cond_chilled = ch_cond, cond_ambient = ch_cond_amb
  }

  -- 5C: Cryogenics — True Counterflow Crossover (2 chained er-heat-exchanger, NO recipe!)
  local cf_e1 = place(surface, { name = "er-heat-exchanger", position = { -20.5, 14.5 }, direction = defines.direction.north })
  local cf_e2 = place(surface, { name = "er-heat-exchanger", position = { -17.5, 14.5 }, direction = defines.direction.north })
  -- Hot In: e1 Box 1 W (-1,-1) = (-21.5, 13.5) exits W to (-22.5, 13.5)
  local cf_hot_in = place(surface, { name = "infinity-pipe", position = { -22.5, 13.5 } })
  cf_hot_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 300, mode = "at-least" })
  -- Cold In: e2 Box 2 E (1,1) = (-16.5, 15.5) exits E to (-15.5, 15.5)
  local cf_cold_in = place(surface, { name = "infinity-pipe", position = { -15.5, 15.5 } })
  cf_cold_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 0, mode = "at-least" })
  -- Output pipes/tanks for measuring outlet temperatures cleanly:
  -- Hot Out: e2 Box 3 E (1,-1) = (-16.5, 13.5) -> pipe at (-15.5, 13.5)
  local cf_hot_out = place(surface, { name = "pipe", position = { -15.5, 13.5 } })
  -- Cold Out: e1 Box 4 W (-1,1) = (-21.5, 15.5) -> pipe at (-22.5, 15.5)
  local cf_cold_out = place(surface, { name = "pipe", position = { -22.5, 15.5 } })

  -- 5D: Heat Pump Conservation (Active + 5-tile Cryo Aura, then Hot-Output Blocked Stall)
  local hp = place(surface, { name = "er-heat-pump", position = { -6.5, 14.5 }, direction = defines.direction.north })
  hp.set_recipe("er-heat-pump-chill")
  local hp_in = place(surface, { name = "infinity-pipe", position = { -8.5, 13.5 } })
  hp_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" })
  local hp_cold_out = place(surface, { name = "storage-tank", position = { -3.5, 12.5 } })
  -- Wait: hp outputs are E-North (-5.5, 13.5 -> exits E to -4.5, 13.5) and E-South (-5.5, 15.5 -> exits E to -4.5, 15.5).
  hp_cold_out.destroy()
  local hp_cold_pipe = place(surface, { name = "infinity-pipe", position = { -4.5, 13.5 } })
  hp_cold_pipe.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
  local hp_hot_pipe = place(surface, { name = "infinity-pipe", position = { -4.5, 15.5 } })
  hp_hot_pipe.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
  -- Place an er-superconducting-coil within 4 tiles of heat pump (no fluid attached!) to verify 5-tile Cryo Aura!
  local hp_aura_coil = place(surface, { name = "er-superconducting-coil", position = { -6.0, 11.0 } })

  -- 5E: Cooling Tower Airflow Boost Pair (Unblown vs Blown)
  local ct_unblown = place(surface, { name = "er-cooling-tower", position = { 4.5, 14.5 }, direction = defines.direction.north })
  ct_unblown.set_recipe("er-cooling-tower-reject")
  local ct_u_in = place(surface, { name = "infinity-pipe", position = { 2.5, 14.5 } })
  ct_u_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 200, mode = "at-least" })

  local ct_blown = place(surface, { name = "er-cooling-tower", position = { 12.5, 14.5 }, direction = defines.direction.north })
  ct_blown.set_recipe("er-cooling-tower-reject")
  local ct_b_in = place(surface, { name = "infinity-pipe", position = { 10.5, 14.5 } })
  ct_b_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 200, mode = "at-least" })
  local ct_fan = place(surface, { name = "er-electric-fan", position = { 12.0, 18.0 }, direction = defines.direction.north })

  state.rigs.cryo = {
    cf_e1 = cf_e1, cf_e2 = cf_e2, cf_hot_out = cf_hot_out, cf_cold_out = cf_cold_out,
    hp = hp, hp_hot_pipe = hp_hot_pipe, hp_aura_coil = hp_aura_coil,
    ct_unblown = ct_unblown, ct_blown = ct_blown, ct_fan = ct_fan
  }

  -- --------------------------------------------------------------------------
  -- SUITE 6: Optics + Electromagnetism + High-Energy + Ground Endgame
  -- Powered substation grid along y = 45
  -- --------------------------------------------------------------------------
  for px = -60, 60, 18 do
    spawn_power_hub(surface, px, 46)
    spawn_power_hub(surface, px, 64)
  end

  -- 6A: Optics Rig 1 — Emitter -> Mirror -> Splitter -> Lens -> Processor (+25% prod) & Absorber (heat pipe)
  -- Emitter at (-56.5, 42.5) facing EAST -> beam goes East along y=42.5
  -- Mirror at (-50.5, 42.5) facing EAST ('\' reflects EAST -> SOUTH)
  -- Splitter at (-50.5, 47.5) -> incoming SOUTH: straight SOUTH (50%) + CW WEST (50%)!
  -- South branch: Lens at (-50.5, 50.5) facing SOUTH -> Processor at (-50.5, 55.5) (er-optical-precision-frame)
  -- West branch: Absorber (2x2) at (-56.0, 47.0) (covers y={46,47}, x={-57,-56} -> hits tile y=47!) + heat pipe at (-55.5, 48.5)?
  -- Wait: (-50.5, 47.5) is tile (-51, 47). Going WEST stays on ty=47! Absorber at (-56.0, 47.0) covers tx={-57,-56}, ty={46,47} -> HIT!
  local opt_em = place(surface, { name = "er-laser-emitter", position = { -56.5, 42.5 }, direction = defines.direction.east })
  local opt_mir = place(surface, { name = "er-optical-mirror", position = { -50.5, 42.5 }, direction = defines.direction.east })
  local opt_spl = place(surface, { name = "er-beam-splitter", position = { -50.5, 47.5 }, direction = defines.direction.south })
  local opt_lens = place(surface, { name = "er-focusing-lens", position = { -50.5, 50.5 }, direction = defines.direction.south })
  local opt_proc = place(surface, { name = "er-optical-processor", position = { -50.5, 55.5 } })
  opt_proc.set_recipe("er-optical-precision-frame")
  opt_proc.insert({ name = "steel-plate", count = 100 })
  opt_proc.insert({ name = "copper-plate", count = 100 })
  opt_proc.insert({ name = "advanced-circuit", count = 100 })
  local opt_abs = place(surface, { name = "er-optical-absorber", position = { -56.0, 47.0 } })
  local opt_hp = place(surface, { name = "er-heat-pipe", position = { -55.5, 48.5 } })

  -- 6A2: Optics PV Conservation Rig (Emitter 2 MW -> direct PV, verify round-trip <= 0.455)
  local opt_em2 = place(surface, { name = "er-laser-emitter", position = { -40.5, 42.5 }, direction = defines.direction.east })
  local opt_pv = place(surface, { name = "er-optical-pv", position = { -34.0, 42.0 } }) -- covers ty={41,42}, emitter on ty=42 -> HIT!

  state.rigs.optics = {
    em = opt_em, mir = opt_mir, spl = opt_spl, lens = opt_lens,
    proc = opt_proc, abs = opt_abs, hp = opt_hp,
    em2 = opt_em2, pv = opt_pv
  }

  -- 6B: Electromagnetism Rig — Isolated Sorter (stalled), 3T Pole Sorter & Induction Heater, 10T Cooled Coil Sorter (+30% prod)
  local em_stall = place(surface, { name = "er-magnetic-sorter", position = { -22.5, 42.5 } })
  em_stall.set_recipe("er-mag-sort-iron")
  em_stall.insert({ name = "iron-ore", count = 100 })

  local em_pole = place(surface, { name = "er-magnet-pole", position = { -8.0, 42.0 } })
  local em_sort3 = place(surface, { name = "er-magnetic-sorter", position = { -5.5, 42.5 } })
  em_sort3.set_recipe("er-mag-sort-iron")
  em_sort3.insert({ name = "iron-ore", count = 100 })
  local em_ind = place(surface, { name = "er-induction-heater", position = { -8.5, 45.5 } })
  em_ind.insert({ name = "iron-ore", count = 100 })

  local em_coil = place(surface, { name = "er-superconducting-coil", position = { 10.0, 42.0 } })
  em_coil.set_recipe("er-cryo-coil-cooling")
  local em_coil_in = place(surface, { name = "infinity-pipe", position = { 8.5, 42.5 } })
  em_coil_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -50, mode = "at-least" })
  local em_coil_out = place(surface, { name = "infinity-pipe", position = { 11.5, 42.5 } })
  em_coil_out.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
  local em_sort10 = place(surface, { name = "er-magnetic-sorter", position = { 13.5, 42.5 } })
  em_sort10.set_recipe("er-mag-sort-iron")
  em_sort10.insert({ name = "iron-ore", count = 100 })

  state.rigs.em = {
    stall = em_stall, pole = em_pole, sort3 = em_sort3, ind = em_ind,
    coil = em_coil, sort10 = em_sort10
  }

  -- 6C: High-Energy Accelerator Rig
  -- 6C1: Linear Beamline (Injector 10 MeV + Cavity +25 MeV = 35 MeV >= 30 MeV -> works immediately!)
  local he_lin_inj = place(surface, { name = "er-particle-injector", position = { 24.5, 42.5 }, direction = defines.direction.east })
  local he_lin_cav = place(surface, { name = "er-accelerator-cavity", position = { 30.5, 42.5 }, direction = defines.direction.east })
  local he_lin_tgt = place(surface, { name = "er-particle-target", position = { 36.5, 42.5 } })
  he_lin_tgt.set_recipe("er-beam-enrich-steel")
  he_lin_tgt.insert({ name = "iron-plate", count = 100 })
  he_lin_tgt.insert({ name = "coal", count = 100 })

  -- 6C2: Closed Ring (starts uncooled = 100 MeV < 150 MeV -> then we add SC coils -> >= 150 MeV -> then add 2nd target -> current sharing!)
  -- Ring corners: NW (24.5, 56.5), NE (40.5, 56.5), SE (40.5, 68.5), SW (24.5, 68.5)
  -- Clockwise loop:
  --   NW magnet facing EAST (receives NORTH from SW -> exits EAST)
  --   Top straight (y=56.5, going EAST): Injector at (28.5, 56.5) facing EAST, Cavity1 at (32.5, 56.5) facing EAST, Extractor1 at (36.5, 56.5) facing NORTH (taps NORTH to Target1 at (36.5, 50.5))
  --   NE magnet at (40.5, 56.5) facing SOUTH (receives EAST -> exits SOUTH)
  --   SE magnet at (40.5, 68.5) facing WEST (receives SOUTH -> exits WEST)
  --   Bottom straight (y=68.5, going WEST): Cavity2 at (32.5, 68.5) facing WEST
  --   SW magnet at (24.5, 68.5) facing NORTH (receives WEST -> exits NORTH to NW)
  local r_nw = place(surface, { name = "er-bending-magnet", position = { 24.5, 56.5 }, direction = defines.direction.east })
  local r_inj = place(surface, { name = "er-particle-injector", position = { 28.5, 56.5 }, direction = defines.direction.east })
  local r_cav1 = place(surface, { name = "er-accelerator-cavity", position = { 32.5, 56.5 }, direction = defines.direction.east })
  local r_ext1 = place(surface, { name = "er-beam-extractor", position = { 36.5, 56.5 }, direction = defines.direction.north })
  local r_tgt1 = place(surface, { name = "er-particle-target", position = { 36.5, 50.5 } })
  r_tgt1.set_recipe("er-beam-high-energy-matrix")
  r_tgt1.insert({ name = "er-precision-frame", count = 50 })
  r_tgt1.insert({ name = "er-superconducting-wire", count = 100 })
  r_tgt1.insert({ name = "processing-unit", count = 50 })
  local r_ne = place(surface, { name = "er-bending-magnet", position = { 40.5, 56.5 }, direction = defines.direction.south })
  local r_se = place(surface, { name = "er-bending-magnet", position = { 40.5, 68.5 }, direction = defines.direction.west })
  local r_cav2 = place(surface, { name = "er-accelerator-cavity", position = { 32.5, 68.5 }, direction = defines.direction.west })
  local r_sw = place(surface, { name = "er-bending-magnet", position = { 24.5, 68.5 }, direction = defines.direction.north })

  state.rigs.he = {
    lin_inj = he_lin_inj, lin_cav = he_lin_cav, lin_tgt = he_lin_tgt,
    nw = r_nw, ne = r_ne, se = r_se, sw = r_sw,
    inj = r_inj, cav1 = r_cav1, cav2 = r_cav2, ext1 = r_ext1, tgt1 = r_tgt1
  }

  -- 6D: Ground Endgame — Joint Trial Hub (Failure test first, then Tier 1 Victory test!)
  local eg_hub = place(surface, { name = "er-joint-trial-hub", position = { -10.5, 62.5 } })
  state.rigs.endgame = { hub = eg_hub }

  -- 6E: GUI Inspector Smoke Test — Spawn one of every remaining ER entity not already placed so we check ALL 50!
  local placed_by_name = {}
  for _, e in ipairs(surface.find_entities({ { -100, -30 }, { 90, 80 } })) do
    if e.valid and e.unit_number and e.name:sub(1, 3) == "er-" then
      placed_by_name[e.name] = e
    end
  end
  local sx = -60.5
  for _, name in ipairs(ALL_50_ENTITIES) do
    if not placed_by_name[name] then
      local ent = place(surface, { name = name, position = { sx, 64.5 } })
      placed_by_name[name] = ent
      sx = sx + 5
    end
  end
  state.rigs.all50 = placed_by_name
end

-- ============================================================================
-- Helper: Compute total remaining coal Joules in a combustion chamber
-- ============================================================================
local function total_coal_joules(chamber)
  local inv = chamber.get_inventory(defines.inventory.fuel)
  local count = inv and inv.get_item_count("coal") or 0
  local rem = chamber.burner and chamber.burner.remaining_burning_fuel or 0
  return count * 4e6 + rem
end

-- ============================================================================
-- Stress Benchmark Builder (for --test-arg stress100 / stress1000)
-- ============================================================================
local function setup_stress_factory(surface, target_count)
  unlock_all_er_techs()
  local cols = (target_count >= 500) and 20 or 5
  local rows = math.max(1, math.floor(target_count / (cols * 5)))
  build_arena(surface, 10, -160, 160, -40, 180)

  local total = 0
  -- Power grid
  for gx = -120, 120, 18 do
    for gy = -10, 140, 18 do
      spawn_power_hub(surface, gx, gy)
    end
  end

  -- 1. Mechanical rows (waterwheels along shoreline y=-18.5 + shafts + assemblers + blowers)
  local num_ww = (target_count >= 500) and 28 or 4
  for i = 0, num_ww - 1 do
    local wx = -126.5 + i * 9
    place(surface, { name = "er-waterwheel", position = { wx, -18.5 }, direction = defines.direction.north })
    total = total + 1
    for r = 1, 8 do
      if total >= math.floor(target_count * 0.48) then break end
      place(surface, { name = "er-shaft", position = { wx, -16.5 + (r - 1) * 3 }, direction = defines.direction.north })
      place(surface, { name = "er-shaft-junction", position = { wx, -15.5 + (r - 1) * 3 } })
      place(surface, { name = "er-shaft", position = { wx, -14.5 + (r - 1) * 3 }, direction = defines.direction.north })
      local a1 = place(surface, { name = "er-mechanical-assembler", position = { wx + 2.0, -15.5 + (r - 1) * 3 } })
      a1.set_recipe("iron-gear-wheel")
      a1.insert({ name = "iron-plate", count = 500 })
      local a2 = place(surface, { name = "er-mechanical-assembler", position = { wx + 5.0, -15.5 + (r - 1) * 3 } })
      a2.set_recipe("pipe")
      a2.insert({ name = "iron-plate", count = 500 })
      total = total + 5
    end
  end

  -- 2. Thermal + Pneumatic blocks (y = 20..65)
  local therm_blocks = (target_count >= 500) and 45 or 5
  for i = 0, therm_blocks - 1 do
    if total >= math.floor(target_count * 0.74) then break end
    local bx = -110.5 + (i % 15) * 14
    local by = 22.5 + math.floor(i / 15) * 14
    local cc = place(surface, { name = "er-combustion-chamber", position = { bx, by } })
    cc.insert({ name = "coal", count = 100 })
    place(surface, { name = "er-electric-fan", position = { bx - 3.5, by - 0.5 }, direction = defines.direction.east })
    place(surface, { name = "er-heat-pipe", position = { bx + 2.0, by } })
    place(surface, { name = "er-heat-pipe", position = { bx + 3.0, by } })
    local sm = place(surface, { name = "er-central-smelter", position = { bx + 5.0, by } })
    sm.insert({ name = "iron-ore", count = 300 })
    place(surface, { name = "er-waste-heat-recoverer", position = { bx + 5.5, by + 2.5 } })
    total = total + 6
  end

  -- 3. Optics + Electromagnetism + High-Energy blocks (y = 70..155)
  local opt_blocks = (target_count >= 500) and 40 or 5
  for i = 0, opt_blocks - 1 do
    if total >= target_count then break end
    local ox = -110.5 + (i % 12) * 18
    local oy = 72.5 + math.floor(i / 12) * 16
    place(surface, { name = "er-laser-emitter", position = { ox, oy }, direction = defines.direction.east })
    place(surface, { name = "er-optical-mirror", position = { ox + 5.0, oy }, direction = defines.direction.east })
    place(surface, { name = "er-focusing-lens", position = { ox + 5.0, oy + 3.0 }, direction = defines.direction.south })
    local pr = place(surface, { name = "er-optical-processor", position = { ox + 5.0, oy + 7.0 } })
    pr.set_recipe("er-optical-precision-frame")
    pr.insert({ name = "steel-plate", count = 100 })
    pr.insert({ name = "copper-plate", count = 100 })
    pr.insert({ name = "advanced-circuit", count = 100 })
    place(surface, { name = "er-magnet-pole", position = { ox + 10.5, oy + 0.5 } })
    local ms = place(surface, { name = "er-magnetic-sorter", position = { ox + 13.0, oy + 1.0 } })
    ms.set_recipe("er-mag-sort-iron")
    ms.insert({ name = "iron-ore", count = 200 })
    place(surface, { name = "er-particle-injector", position = { ox + 9.0, oy + 7.0 }, direction = defines.direction.east })
    place(surface, { name = "er-accelerator-cavity", position = { ox + 12.0, oy + 7.0 }, direction = defines.direction.east })
    local tgt = place(surface, { name = "er-particle-target", position = { ox + 15.0, oy + 7.0 } })
    tgt.set_recipe("er-beam-enrich-steel")
    tgt.insert({ name = "iron-plate", count = 100 })
    tgt.insert({ name = "coal", count = 100 })
    total = total + 9
  end

  local summary = remote.call("engineering_revolution", "get_storage_summary")
  tlog(string.format("STRESS FACTORY BUILT: target=%d, placed=%d, tracked_er_entities=%d, mech_networks=%d",
    target_count, total, summary.entity_count, summary.mech_networks))
end

-- ============================================================================
-- Tick-Driven Deterministic Verification Timeline
-- ============================================================================
script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  local mode = script.test_arg or ""
  if mode == "trial" then trial_test.tick(tick) return end

  if mode == "stress100" or mode == "stress1000" then
    if tick == 1 then
      local target = (mode == "stress1000") and 1000 or 100
      setup_stress_factory(game.surfaces[1], target)
    elseif tick == 60 then
      game.auto_save(mode)
    elseif tick == 120 then
      local summary = remote.call("engineering_revolution", "get_storage_summary")
      tlog(string.format("STRESS SAVE READY (%s): tracked=%d, mech_networks=%d", mode, summary.entity_count, summary.mech_networks))
      script.finish_test(true)
    end
    return
  end

  -- Tick 1: Build arena, run Suite 1 Audit, and spawn all rigs for Suites 2-6
  if tick == 1 then
    local surface = game.surfaces[1]
    build_arena(surface, 5, -100, 80, -28, 76)
    run_suite_1_audit()
    setup_all_rigs(surface)
    return
  end

  -- Tick 120 (2s): Initial steady-state checks across Playtests 1, 3, Optics, EM, HE Linear & Uncooled Ring, Cryo Heat Pump Active, GUI Inspector
  if tick == 120 then
    tlog("=== TICK 120: Playtest 1 (3-Row + Splitter), Playtest 3 (Idle Gen), Optics, EM, HE Linear ===")
    local p1 = state.rigs.p1
    assert_near(p1.a1.crafting_speed, 40 / 60, 0.02, "P1: 3-machine row asm1 = 40 RPM (0.667x)")
    assert_near(p1.a2.crafting_speed, 40 / 60, 0.02, "P1: 3-machine row asm2 = 40 RPM (0.667x)")
    assert_near(p1.a3.crafting_speed, 40 / 60, 0.02, "P1: 3-machine row asm3 = 40 RPM (0.667x)")

    -- Now JAM middle assembler (fill output inventory with pipes!)
    local mid_out = p1.a2.get_inventory(defines.inventory.crafter_output)
    mid_out.insert({ name = "pipe", count = 1000 })

    -- Power Splitter 50/50 check: blower gets 60 RPM (A = 1.00), 4 bus assemblers get 15 RPM (0.25x) each!
    local sp = state.rigs.splitter
    local sp_b_info = remote.call("engineering_revolution", "get_entity_info", sp.blower.unit_number)
    assert_near(sp.asms[1].crafting_speed, 15 / 60, 0.02, "P1 Splitter 50/50: bus asm1 gets 15 RPM (0.25x)")
    assert_near(sp.asms[4].crafting_speed, 15 / 60, 0.02, "P1 Splitter 50/50: bus asm4 gets 15 RPM (0.25x)")
    local sp_b_str = tostring(sp_b_info and sp_b_info.status_text)
    assert_true(sp_b_info ~= nil and sp_b_str:find("1.00", 1, true) ~= nil,
      "P1 Splitter 50/50: protected blower branch receives 60 RPM / A=1.00 (status=" .. sp_b_str .. ")")

    -- Clutch circuit condition checked at tick 240 (verified disengaged -> cold-start -> engaged)

    local surface = game.surfaces[1]
    -- Wait until tick 240 for P3 idle generator buffer fill settle (700 kJ @ shared RPM) before checking 0 RPM draw!

    -- Optics check: Mirror -> Splitter -> Lens -> Processor (+25% prod) & Absorber & PV Conservation
    local opt = state.rigs.optics
    assert_true(not opt.proc.disabled_by_script, "Optics: focused processor enabled via Emitter->Mirror->Splitter->Lens")
    assert_near(opt.proc.productivity_bonus, 0.25, 0.01, "Optics: focused beam grants +25% productivity on er-optical-processor")
    assert_true(opt.hp.temperature > 18.0, string.format("Optics: er-optical-absorber heats attached er-heat-pipe (%.1fC)", opt.hp.temperature))
    local pv_watts = (opt.pv.power_production or 0) * 60
    assert_true(pv_watts > 800000 and pv_watts <= 2e6 * 0.456,
      string.format("Optics PV round-trip conservation: %.0f W <= 912 kW (0.455 < 1.0)", pv_watts))

    -- Electromagnetism check: 0T stalled, 3T pole active (0% prod), 10T cooled coil active (+30% prod)
    local em = state.rigs.em
    assert_true(em.stall.disabled_by_script == true, "EM: magnetic sorter without >=2T field is stalled")
    assert_true(not em.sort3.disabled_by_script, "EM: magnetic sorter under 3T magnet pole is active")
    assert_near(em.sort3.crafting_speed, 1.0, 0.05, "EM: 3T magnet pole drives sorter at 1.0x speed")
    assert_near(em.sort3.productivity_bonus, 0.0, 0.01, "EM: 3T pole gives 0% prod bonus (<8T)")
    assert_true(not em.ind.disabled_by_script and em.ind.crafting_speed > 5.0,
      string.format("EM: 3T pole activates er-induction-heater (speed=%.2fx)", em.ind.crafting_speed))
    assert_true(not em.sort10.disabled_by_script, "EM: cooled 10T superconducting coil activates magnetic sorter")
    assert_true(em.sort10.crafting_speed >= 3.2, string.format("EM: 10T superconducting coil boosts sorter speed (%.2fx)", em.sort10.crafting_speed))
    assert_near(em.sort10.productivity_bonus, 0.30, 0.01, "EM: 10T superconducting coil grants +30% productivity")

    -- High-Energy check: Linear 35 MeV works immediately; Uncooled Ring capped at 100 MeV stalls 150 MeV recipe
    local he = state.rigs.he
    assert_true(not he.lin_tgt.disabled_by_script, "HE Linear: Injector(10) + Cavity(25) = 35 MeV >= 30 MeV works immediately")
    assert_true(he.tgt1.disabled_by_script == true, "HE Uncooled Ring: capped at 100 MeV < 150 MeV -> high-energy matrix target stalled")

    -- Now place cooled Superconducting Coils covering the 4 ring bending magnets (radius 7 covers each magnet!)
    local sc_positions = { { 24.0, 53.0 }, { 40.0, 53.0 }, { 40.0, 72.0 }, { 24.0, 72.0 } }
    state.rigs.he.sc_coils = {}
    for idx, pos in ipairs(sc_positions) do
      local c = place(surface, { name = "er-superconducting-coil", position = pos })
      c.set_recipe("er-cryo-coil-cooling")
      local ip = place(surface, { name = "infinity-pipe", position = { pos[1] - 1.5, pos[2] + 0.5 } })
      ip.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -50, mode = "at-least" })
      local op = place(surface, { name = "infinity-pipe", position = { pos[1] + 1.5, pos[2] + 0.5 } })
      op.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
      state.rigs.he.sc_coils[idx] = c
    end

    -- Start Ground Joint-Run FAILURE test (empty hub, duration_override = 6 -> grace = 2s!)
    local ok_fail_start = remote.call("engineering_revolution", "start_joint_trial", state.rigs.endgame.hub.unit_number, { tier = 1, duration_override = 6 })
    assert_true(ok_fail_start == true, "Endgame: started failure-diagnostic Joint Trial on empty Hub")

    -- GUI Inspector smoke test across ALL 50 ER entities!
    local insp_ok = 0
    local insp_bad = {}
    for _, name in ipairs(ALL_50_ENTITIES) do
      local ent = state.rigs.all50[name]
      local info = (ent and ent.valid) and remote.call("engineering_revolution", "get_entity_info", ent.unit_number) or nil
      if info and info.title and info.domain and info.status_text and info.status_level and type(info.metrics) == "table" then
        insp_ok = insp_ok + 1
      else
        insp_bad[#insp_bad + 1] = name
      end
    end
    assert_true(insp_ok == 50, string.format("GUI Inspector get_inspector_data valid on ALL 50 ER entities (%d/50, bad=%s)",
      insp_ok, table.concat(insp_bad, ",")))
    return
  end

  -- Tick 240 (4s): Check P1 Jam Yield, Cold-Start Clutch Loading, Metallurgy, Chemistry, Cryo Aura + Heat Pump
  if tick == 240 then
    tlog("=== TICK 240: P1 Jam Yield, Cold-Start Loading, Metallurgy, Chemistry, Cryo Aura ===")
    local p1 = state.rigs.p1
    assert_near(p1.a1.crafting_speed, 60 / 60, 0.02, "P1 Jammed Middle: outer asm1 jumps to 60 RPM (1.0x)")
    assert_near(p1.a3.crafting_speed, 60 / 60, 0.02, "P1 Jammed Middle: outer asm3 jumps to 60 RPM (1.0x, middle conducts!)")

    -- Unjam AND starve middle assembler (empty output & input!)
    p1.a2.get_inventory(defines.inventory.crafter_output).clear()
    p1.a2.get_inventory(defines.inventory.crafter_input).clear()

    -- Cold-start Clutch check (still disengaged!)
    local cold = state.rigs.cold
    local loaded = cold.asm.get_inventory(defines.inventory.crafter_input).get_item_count("iron-plate")
    assert_true(cold.asm.disabled_by_script == true, "P1 Cold-Start: disengaged clutch stalls assembler at 0 RPM")
    assert_true(loaded >= 2, string.format("P1 Cold-Start: inserter still loaded ingredients at 0 RPM (loaded=%d)", loaded))
    assert_true(cold.asm.products_finished == 0, "P1 Cold-Start: 0 crafts while clutch disengaged")

    -- Engage Clutch via circuit signal (signal-A = 1)!
    local comb_cb = cold.comb.get_or_create_control_behavior()
    local sec = comb_cb.sections[1]
    sec.set_slot(1, { value = { type = "virtual", name = "signal-A", quality = "normal" }, min = 1 })

    -- Playtest 3A: Idle generator buffer settled -> draws 0 RPM -> sibling assembler gets full 120 RPM (2.0x)!
    local p3 = state.rigs.p3
    assert_near(p3.sibling_asm.crafting_speed, 2.0, 0.05, "P3 Idle Generator draws 0 RPM -> sibling assembler keeps full 120 RPM (2.0x)")
    -- Now bridge electrical grid from generator to remote motor!
    place(game.surfaces[1], { name = "small-electric-pole", position = { 43.5, -11.5 } })

    -- Metallurgy check: Blast Furnace airflow boost, Casting direct gears, Rolling Mill RPM-driven
    local met = state.rigs.metallurgy
    assert_true(met.bf.crafting_speed > 2.5, string.format("Metallurgy: er-blast-furnace airflow boosted (speed=%.2fx > 2.0x)", met.bf.crafting_speed))
    assert_true(met.cast.products_finished >= 1, string.format("Metallurgy: er-casting-machine cast direct iron-gear-wheels (count=%d)", met.cast.products_finished))
    assert_true((not met.rm.disabled_by_script) and met.rm.products_finished >= 1,
      string.format("Metallurgy: shaft-driven er-rolling-mill rolled steel-plate (count=%d)", met.rm.products_finished))

    -- Chemistry check: Chilled Condenser 2.0x vs Ambient 1.0x + Distillation Stage reflux productivity bonus
    local ch = state.rigs.chemistry
    assert_near(ch.cond_chilled.crafting_speed, 2.0, 0.05, "Chemistry: chilled (<0C) er-reflux-condenser runs at 2.0x speed")
    assert_near(ch.cond_ambient.crafting_speed, 1.0, 0.05, "Chemistry: ambient water er-reflux-condenser runs at 1.0x speed")
    assert_true(ch.stage.productivity_bonus > 0.05,
      string.format("Chemistry: er-distillation-stage gains reflux productivity bonus (+%.0f%%)", ch.stage.productivity_bonus * 100))

    -- Cryogenics Heat Pump active + 5-tile Cryo Aura (activating adjacent er-superconducting-coil with NO coolant pipe!)
    local cryo = state.rigs.cryo
    local aura_coil_info = remote.call("engineering_revolution", "get_entity_info", cryo.hp_aura_coil.unit_number)
    assert_true(cryo.hp.products_finished >= 1, string.format("Cryogenics: er-heat-pump active when hot sink open (cycles=%d)", cryo.hp.products_finished))
    assert_true(aura_coil_info ~= nil and tostring(aura_coil_info.status_text):find("10.0 T", 1, true) ~= nil,
      "Cryogenics: active er-heat-pump 5-tile cryo aura cools adjacent superconducting coil to 10.0 T")

    -- Cooling Tower Airflow Boost check
    assert_true(cryo.ct_blown.crafting_speed > cryo.ct_unblown.crafting_speed + 0.5,
      string.format("Cryogenics: er-cooling-tower airflow boost (blown=%.2fx vs unblown=%.2fx)", cryo.ct_blown.crafting_speed, cryo.ct_unblown.crafting_speed))

    -- Now BLOCK er-heat-pump hot output (fill pipe to 100% @ 200C) to verify clean conservation stall!
    cryo.hp_hot_pipe.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 200, mode = "at-least" })
    cryo.hp_cycles_at_block = cryo.hp.products_finished

    -- Check High-Energy Superconducting Ring now unlocked (>= 150 MeV)!
    local he = state.rigs.he
    assert_true(not he.tgt1.disabled_by_script, "HE Superconducting Ring: >=150 MeV unlocks high-energy matrix crafting!")
    he.speed_single_target = he.tgt1.crafting_speed

    -- Add a 2nd Extractor + 2nd Target on the bottom straight (going WEST at y=68.5) to test multi-target current sharing!
    local surface = game.surfaces[1]
    local r_ext2 = place(surface, { name = "er-beam-extractor", position = { 28.5, 68.5 }, direction = defines.direction.south })
    local r_tgt2 = place(surface, { name = "er-particle-target", position = { 28.5, 74.5 } })
    r_tgt2.set_recipe("er-beam-high-energy-matrix")
    r_tgt2.insert({ name = "er-precision-frame", count = 50 })
    r_tgt2.insert({ name = "er-superconducting-wire", count = 100 })
    r_tgt2.insert({ name = "processing-unit", count = 50 })
    he.ext2 = r_ext2
    he.tgt2 = r_tgt2
    return
  end

  -- Tick 360 (6s): Check P1 Starve Yield + Refill, Cold-Start Resumed, HE Multi-Target Sharing, Endgame Non-Destructive Failure
  if tick == 360 then
    tlog("=== TICK 360: P1 Starve Yield, Cold-Start Wake, HE Sharing, Endgame Failure ===")
    local p1 = state.rigs.p1
    assert_near(p1.a1.crafting_speed, 60 / 60, 0.02, "P1 Starved Middle: outer asm1 gets 60 RPM (1.0x)")
    assert_near(p1.a3.crafting_speed, 60 / 60, 0.02, "P1 Starved Middle: outer asm3 gets 60 RPM (1.0x)")
    -- Refill middle assembler -> should auto re-enter at 40 RPM!
    p1.a2.insert({ name = "iron-plate", count = 200 })

    -- Cold-start resumed check
    local cold = state.rigs.cold
    assert_true((not cold.asm.disabled_by_script) and cold.asm.products_finished >= 2,
      string.format("P1 Cold-Start: reconnecting clutch immediately resumed crafting (products=%d)", cold.asm.products_finished))

    -- HE Multi-Target Sharing check: 2 targets on same ring must reduce per-target speed vs 1 target!
    local he = state.rigs.he
    assert_true((not he.tgt2.disabled_by_script) and he.tgt1.crafting_speed < he.speed_single_target * 0.85,
      string.format("HE Multi-Target Sharing: 2-target speed (%.3fx) < 1-target speed (%.3fx)", he.tgt1.crafting_speed, he.speed_single_target))
    assert_true(he.lin_tgt.products_finished >= 1, string.format("HE Linear: crafted steel-plate (count=%d)", he.lin_tgt.products_finished))

    -- Endgame Non-Destructive Failure check
    local hub = state.rigs.endgame.hub
    local hub_info = remote.call("engineering_revolution", "get_entity_info", hub.unit_number)
    assert_true(hub.valid, "Endgame Failure: Joint Trial Hub remains 100% intact (non-destructive)")
    assert_true(hub_info ~= nil and hub_info.status_level == "error" and hub_info.bottlenecks ~= nil and #hub_info.bottlenecks > 0,
      "Endgame Failure: recorded structured deficit diagnostics (" .. tostring(hub_info and hub_info.status_text) .. ")")

    -- Now supply full Tier 1 resources + steam + coolant and launch Tier 1 Victory Run (duration_override=3s/phase = 9s total)!
    local surface = game.surfaces[1]
    hub.set_recipe("er-joint-trial-tier-1")
    hub.insert({ name = "iron-plate", count = 400 })
    hub.insert({ name = "copper-plate", count = 400 })
    hub.insert({ name = "steel-plate", count = 200 })
    hub.insert({ name = "iron-gear-wheel", count = 200 })
    hub.insert({ name = "er-precision-frame", count = 100 })
    hub.insert({ name = "processing-unit", count = 100 })
    hub.insert({ name = "er-high-energy-matrix", count = 100 })
    hub.insert({ name = "er-engineering-data", count = 100 })
    -- Steam into West fluidbox (-10.5 - 2 = -12.5, 62.5 - 1 = 61.5 -> pipe at -13.5, 61.5)
    local st_pipe = place(surface, { name = "infinity-pipe", position = { -13.5, 61.5 } })
    st_pipe.set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 165, mode = "at-least" })
    -- Coolant into East fluidbox (-10.5 + 2 = -8.5, 61.5 -> pipe at -7.5, 61.5)
    local cl_pipe = place(surface, { name = "infinity-pipe", position = { -7.5, 61.5 } })
    cl_pipe.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" })

    local ok_win_start = remote.call("engineering_revolution", "start_joint_trial", hub.unit_number, { tier = 1, duration_override = 3 })
    assert_true(ok_win_start == true, "Endgame: started Tier 1 sustained Joint-Run Trial (3s/phase)")
    return
  end

  -- Tick 540 (9s): Check P1 Auto Re-Entry, P2 Coal Conservation & Stone Furnace, P3 Remote Motor & Loop Decay, Cryo Counterflow Crossover & Heat Pump Stall
  if tick == 540 then
    tlog("=== TICK 540: P1 Re-Entry, P2 Conservation & Stone Furnace, P3 Remote/Loop, Cryo Crossover & Stall ===")
    -- P1 Auto Re-Entry
    local p1 = state.rigs.p1
    assert_near(p1.a1.crafting_speed, 40 / 60, 0.02, "P1 Refill Re-Entry: asm1 returns to 40 RPM (0.667x)")
    assert_near(p1.a2.crafting_speed, 40 / 60, 0.02, "P1 Refill Re-Entry: asm2 returns to 40 RPM (0.667x)")

    -- Thermal Conservation (Unblown vs Blown Combustion Chamber)
    local tc = state.rigs.thermal_cons
    local fuel_unblown = 20 * 4e6 - total_coal_joules(tc.cc_unblown)
    local fuel_blown = 20 * 4e6 - total_coal_joules(tc.cc_blown)
    assert_true(fuel_blown > fuel_unblown * 1.25,
      string.format("P2 Conservation: blown chamber burned strictly more coal (%.2f MJ vs %.2f MJ)", fuel_blown / 1e6, fuel_unblown / 1e6))
    assert_true(tc.acc_blown.temperature > tc.acc_unblown.temperature + 5.0,
      string.format("P2 Airflow Boost: blown thermal accumulator hotter (%.1fC vs %.1fC)", tc.acc_blown.temperature, tc.acc_unblown.temperature))

    -- Stone Furnace Airflow Boost (speed AND coal burn!)
    assert_true(tc.sf_blown.crafting_speed > tc.sf_unblown.crafting_speed + 0.5,
      string.format("P2 Stone Furnace: airflow boosts crafting speed (%.2fx vs %.2fx)", tc.sf_blown.crafting_speed, tc.sf_unblown.crafting_speed))
    assert_true((tc.sf_blown.consumption_bonus or 0) > 0.5,
      string.format("P2 Stone Furnace: airflow proportionally increases coal consumption (+%.0f%%)", (tc.sf_blown.consumption_bonus or 0) * 100))

    -- Playtest 3: Remote Motor + Drill + Assembler powered by Generator
    local p3 = state.rigs.p3
    local mined = p3.rem_chest.get_item_count("iron-ore")
    assert_true(mined >= 1, string.format("P3 Remote Electrification: motor-driven er-mechanical-drill mined iron-ore (count=%d)", mined))
    assert_true(p3.rem_asm.products_finished >= 2,
      string.format("P3 Remote Electrification: motor-driven remote assembler crafted gears (count=%d)", p3.rem_asm.products_finished))

    -- Playtest 3 Conservation: Closed Generator <-> Motor loop strictly decays!
    assert_true(p3.loop_asm.crafting_speed < 0.15 or p3.loop_asm.disabled_by_script,
      string.format("P3 Conservation: closed Gen<->Motor loop strictly decayed (speed=%.3fx, disabled=%s)",
        p3.loop_asm.crafting_speed, tostring(p3.loop_asm.disabled_by_script)))

    -- Cryogenics Counterflow Crossover check!
    local cryo = state.rigs.cryo
    local hout = cryo.cf_hot_out.get_fluid(1) or cryo.cf_e2.get_fluid(3)
    local cout = cryo.cf_cold_out.get_fluid(1) or cryo.cf_e1.get_fluid(4)
    local hot_t = hout and hout.temperature or 999
    local cold_t = cout and cout.temperature or -999
    assert_true(hot_t < 150.0 and cold_t > 150.0,
      string.format("Cryogenics Counterflow Crossover: hot_out=%.1fC < 150C AND cold_out=%.1fC > 150C!", hot_t, cold_t))

    -- Cryogenics Heat Pump Hot-Blocked Stall check!
    local stalled = (cryo.hp.status == defines.entity_status.full_output) or (cryo.hp.products_finished <= cryo.hp_cycles_at_block + 2)
    assert_true(stalled,
      string.format("Cryogenics Conservation: er-heat-pump stalls cleanly when hot output blocked (status=%s, delta_cycles=%d)",
        tostring(cryo.hp.status), cryo.hp.products_finished - cryo.hp_cycles_at_block))
    return
  end

  -- Tick 1140 (19s): Check P2 Warmed-Up Steam Loop, Shared Thermal Smelter & Waste Heat Recoverer -> Trigger Cutoff!
  if tick == 1140 then
    tlog("=== TICK 1140: P2 Steam Loop Peak, Central Smelter & Waste Heat Recoverer -> Cutoff ===")
    local p2 = state.rigs.p2
    assert_true(p2.asms[1].crafting_speed > 0.85,
      string.format("P2 Steam Loop: 3 assemblers driven by steam engine + flywheel run faster than direct WW (%.2fx > 0.67x)", p2.asms[1].crafting_speed))
    assert_true(p2.smelter.products_finished >= 2,
      string.format("P2 Shared Thermal: er-central-smelter smelted iron-plate via shared heat pipe (count=%d)", p2.smelter.products_finished))
    assert_true(p2.recov.temperature > 15.5 and p2.recov.temperature <= 450.5,
      string.format("P2 Waste Heat Recoverer: active recovery >15C and <=450C (temp=%.1fC)", p2.recov.temperature))
    -- Remove ore from smelter so waste-heat recoverer stops receiving heat once in-flight plate completes!
    p2.smelter.get_inventory(defines.inventory.crafter_input).clear()

    -- Coal/water cutoff on P2 to test smooth spin-down -> refill -> autonomous cold-start recovery!
    p2.chamber.get_inventory(defines.inventory.fuel).clear()
    if p2.chamber.burner then p2.chamber.burner.remaining_burning_fuel = 0 end
    p2.water_src.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" })
    for idx = 1, (p2.boiler.fluids_count or 0) do p2.boiler.remove_fluid(idx, 1000) end
    for idx = 1, (p2.steam.fluids_count or 0) do p2.steam.remove_fluid(idx, 1000) end
    return
  end

  -- Tick 1260 (21s): Smelter finished its last in-flight craft -> snapshot recoverer temp & verify passive decay!
  if tick == 1260 then
    local p2 = state.rigs.p2
    -- Set recoverer to 200C to also verify active passive decay via attached cooling fin (and zero free re-heat when smelter idle!)
    p2.recov_idle_temp = p2.recov.temperature
    p2.recov.temperature = 200.0
    return
  end

  -- Tick 1560 (26s): Check P2 Spin-Down & Recoverer Passive Decay -> Refill Coal/Water for Autonomous Recovery!
  if tick == 1560 then
    tlog("=== TICK 1560: P2 Cutoff Spin-Down & Recoverer Decay -> Refill for Cold-Start Recovery ===")
    local p2 = state.rigs.p2
    assert_true(p2.asms[1].disabled_by_script == true or p2.asms[1].crafting_speed < 0.05,
      string.format("P2 Cutoff: steam loop spun down smoothly after coal/water cutoff (disabled=%s, speed=%.3fx)",
        tostring(p2.asms[1].disabled_by_script), p2.asms[1].crafting_speed))

    assert_true(p2.recov.temperature < 150.0,
      string.format("P2 Waste Heat Recoverer: decays passively with zero pinned heat when smelter idle (200.0C -> %.1fC)",
        p2.recov.temperature))

    -- Refill coal & water for autonomous cold-start recovery!
    p2.chamber.insert({ name = "coal", count = 40 })
    p2.water_src.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
    p2.products_at_refill = p2.asms[1].products_finished
    return
  end

  -- Tick 1980 (33s): Check P2 Autonomous Recovery & Endgame Tier 1 Victory!
  if tick == 1980 then
    tlog("=== TICK 1980: P2 Autonomous Cold-Start Recovery & Endgame Tier 1 Victory ===")
    local p2 = state.rigs.p2
    assert_true((not p2.asms[1].disabled_by_script) and p2.asms[1].products_finished > p2.products_at_refill,
      string.format("P2 Autonomous Recovery: coal/water refill autonomously restarted steam loop & assemblers (+%d gears)",
        p2.asms[1].products_finished - p2.products_at_refill))

    local summary = remote.call("engineering_revolution", "get_storage_summary")
    assert_true((summary.trials_completed or 0) >= 1,
      string.format("Endgame Tier 1 Victory: Ground Joint-Run Trial completed cleanly (trials_completed=%d)", summary.trials_completed or 0))

    -- Check HE Superconducting target actually crafted er-high-energy-matrix
    local he = state.rigs.he
    assert_true(he.tgt1.products_finished >= 1,
      string.format("HE Superconducting Ring: crafted er-high-energy-matrix (count=%d)", he.tgt1.products_finished))

    tlog(string.format("SUMMARY: %d PASSED, %d FAILED", state.passed_count, state.failed_count))
    if state.failed then
      for i, f in ipairs(state.failures) do
        tlog(string.format("  FAILURE #%d: %s", i, f))
      end
      script.finish_test(false)
    else
      tlog("ALL ENGINEERING REVOLUTION WAVE 3 VERIFICATION ASSERTIONS PASSED!")
      script.finish_test(true)
    end
  end
end)
