-- Prototype audit and main-path checks.
local blueprints = require("__engineering-revolution__/scenarios/er-tests/blueprints")
local progression = require("__engineering-revolution__/scenarios/er-tests/progression")
local worldgen_test = require("__engineering-revolution__/scenarios/er-tests/worldgen_test")
local ALL_ENTITIES, ALL_TECHS, ALL_ITEMS, ALL_7_FLUIDS
-- ============================================================================
-- Canonical Prototype Lists (industrial buildings, defense, terrain, resources, field equipment and science)
-- ============================================================================
ALL_ENTITIES = {
  -- Thermal (10)
  "er-firebox", "er-combustion-chamber", "er-heat-pipe", "er-underground-heat-pipe",
  "er-basic-smelter", "er-central-smelter", "er-heat-boiler", "er-thermal-accumulator",
  "er-waste-heat-recoverer", "er-geothermal-well",
  -- Mechanical (16 active in PR-1a; er-shaft-corner/junction/splitter retired to deprecated migration aliases)
  "er-hand-crank", "er-windmill", "er-large-windmill",
  "er-waterwheel", "er-combustion-engine", "er-steam-engine", "er-high-pressure-turbine",
  "er-shaft", "er-underground-shaft", "er-gearbox", "er-clutch", "er-flywheel",
  "er-mechanical-inserter", "er-long-mechanical-inserter",
  "er-mechanical-drill", "er-mechanical-assembler",
  -- Pneumatic (3 active; er-air-duct retired)
  "er-blower", "er-electric-fan", "er-cooling-fin",
  -- Power (3)
  "er-generator", "er-electric-motor", "er-electric-heater",
  -- Metallurgy (4)
  "er-blast-furnace", "er-molten-pool", "er-casting-machine", "er-rolling-mill",
  -- Chemistry (2)
  "er-distillation-stage", "er-reflux-condenser",
  -- Cryogenics (3)
  "er-heat-exchanger", "er-heat-pump", "er-cooling-tower",
  -- Optics (11)
  "er-laser-emitter", "er-solar-heliostat", "er-optical-mirror", "er-beam-splitter", "er-beam-combiner",
  "er-focusing-lens", "er-optical-shutter", "er-underground-optics",
  "er-optical-absorber", "er-optical-pv", "er-optical-processor",
  -- Electromagnetism (4)
  "er-magnet-pole", "er-superconducting-coil", "er-magnetic-sorter", "er-induction-heater",
  -- High-Energy (5)
  "er-particle-injector", "er-accelerator-cavity", "er-bending-magnet",
  "er-beam-extractor", "er-particle-target",
  -- Control & Instrumentation (10)
  "er-sensor-bridge", "er-analog-gauge", "er-signal-filter", "er-signal-delay",
  "er-signal-timer", "er-pulse-counter", "er-memory-latch", "er-hysteresis-switch",
  "er-signal-selector", "er-step-sequencer",
  -- Endgame, defense and terrain (3)
  "er-joint-trial-hub", "er-steam-turret", "er-rock-embankment",
  -- Macro-Transport (6)
  "er-port", "er-cargo-ship", "er-cargo-barge", "er-tanker-barge",
  "er-airport", "er-cargo-aircraft"
}

ALL_ITEMS = {
  "er-precision-frame", "er-superconducting-wire",
  "er-high-energy-matrix", "er-engineering-data",
  "er-induction-magazine", "er-pulse-rocket",
  "er-starter-suit", "er-work-suit", "er-mobility-armor", "er-engineering-exosuit",
  "er-thermal-pack", "er-servo-boots", "er-vehicle-overdrive",
  "er-flywheel-cell", "er-supercapacitor-bank",
  "er-starter-roboport", "er-field-roboport", "er-robo-fast-charger",
  "er-flux-shield", "er-solar-concentrator", "er-portable-fusion-core",
  "er-point-defense-turret", "er-portable-radar-scanner", "er-auto-repair-monitor",
  "er-canal-excavator-charge", "er-shipping-lane", "er-aviation-fuel",
  -- 16 Independent solid resource items
  "er-tin-ore", "er-lead-ore", "er-zinc-ore", "er-bauxite-ore",
  "er-nickel-ore", "er-titanium-ore", "er-tungsten-ore", "er-chromium-ore",
  "er-gold-ore", "er-thorium-ore", "er-quartz-sand", "er-limestone",
  "er-graphite-ore", "er-sulfur-deposit", "er-fluorite-ore", "er-peat-lignite",
  -- 8 Composite solid resource items
  "er-polymetal-sulfide", "er-ferro-manganese-nodule", "er-cupro-nickel-matte-ore",
  "er-titanomagnetite-ore", "er-rare-earth-bastnasite", "er-pegmatite-lithium-crystal",
  "er-phosphorite-evaporite", "er-oil-sand"
}

ALL_7_FLUIDS = {
  "er-molten-iron", "er-molten-copper", "er-molten-steel",
  "er-thermal-coolant", "er-reflux-vapor",
  "er-natural-gas", "er-subterranean-brine", "er-mech-drive"
}

ALL_TECHS = {
  "er-mechanical-transmission",
  "er-pneumatics",
  "er-thermal-engineering",
  "er-steam-power",
  "er-electrification",
  "er-industrial-ventilation",
  "er-continuous-metallurgy",
  "er-reflux-chemistry",
  "er-precision-engineering",
  "er-thermal-recovery",
  "er-cryogenics",
  "er-industrial-optics",
  "er-electromagnetism",
  "er-superconductivity",
  "er-cryo-reflux",
  "er-particle-acceleration",
  "er-beam-isotopes",
  "er-ground-joint-trial",
  "er-infinite-mechanical-efficiency",
  "er-infinite-thermal-recovery",
  "er-infinite-optical-focus",
  "er-infinite-beam-luminosity",
  "er-steam-defense",
  "er-ammunition-rolling",
  "er-induction-ammunition",
  "er-pulse-rocketry",
  "er-field-commissioning",
  "er-engineering-exosuit",
  "er-field-roboport",
  "er-flux-shield",
  "er-mobility-armor",
  "er-solar-concentrator",
  "er-work-suit",
  "er-vehicle-engineering",
  "er-point-defense-turret",
  "er-portable-fusion-core",
  "er-field-engineering-1",
  "er-maritime-shipping",
  "er-aviation-logistics",
  "er-oni-automation",
  "er-sequence-control",
}

-- ============================================================================
local function audit(assert_true, tlog)
  tlog("=== SUITE 1: Prototype, Tech-Tree DAG & Module Audit ===")

  local loaded = remote.call("engineering_revolution", "get_loaded_modules")
  local modules = {}
  for _, name in ipairs(loaded) do modules[name] = true end
  for _, name in ipairs({
    "defense", "pneumatic", "thermal", "power", "mechanical", "metallurgy", "chemistry", "cryogenics",
    "electromagnetism", "optics", "highenergy", "control_elements", "endgame", "terrain", "transport",
    "milestones", "commissions", "equipment", "motion", "research", "gui"
  }) do
    assert_true(modules[name], "Active module: " .. name)
  end

  -- 70 Active Placeable ER Entities (+ 3 deprecated mechanical migration aliases still loadable)
  local ent_missing = {}
  for _, name in ipairs(ALL_ENTITIES) do
    if not prototypes.entity[name] then ent_missing[#ent_missing + 1] = name end
  end
  assert_true(#ent_missing == 0, string.format("All %d active ER entities exist (missing=%d)", #ALL_ENTITIES, #ent_missing))
  for _, legacy_id in ipairs({ "er-shaft-corner", "er-shaft-junction", "er-power-splitter" }) do
    assert_true(prototypes.entity[legacy_id] ~= nil and prototypes.recipe[legacy_id] == nil,
      "Legacy " .. legacy_id .. " retired from active recipes while preserving entity migration safety")
  end

  -- Finite Geothermal Fissure resource & retired piped er-air-duct contract
  local geo_vent = prototypes.entity["er-geothermal-vent"]
  assert_true(geo_vent ~= nil and geo_vent.type == "resource" and not geo_vent.infinite_resource,
    "er-geothermal-vent registered as finite resource")
  local duct_rec = prototypes.recipe["er-air-duct"]
  assert_true(duct_rec ~= nil and duct_rec.hidden and not duct_rec.enabled,
    "Retired er-air-duct recipe is hidden and disabled")

  -- All placeable, resource, terrain, transport and field equipment items (103 active)
  local item_missing = {}
  for _, name in ipairs(ALL_ENTITIES) do
    if not prototypes.item[name] then item_missing[#item_missing + 1] = name end
  end
  for _, name in ipairs(ALL_ITEMS) do
    if not prototypes.item[name] then item_missing[#item_missing + 1] = name end
  end
  assert_true(#item_missing == 0, string.format("All %d active ER items exist (missing=%d)", #ALL_ENTITIES + #ALL_ITEMS, #item_missing))

  local data_item = prototypes.item["er-engineering-data"]
  assert_true(data_item ~= nil and data_item.type == "tool", "er-engineering-data registered as type='tool' for vanilla lab")

  -- 8 Custom Fluids (7 process/natural fluids + hidden er-mech-drive coupling fluid)
  local fluid_missing = {}
  for _, name in ipairs(ALL_7_FLUIDS) do
    if not prototypes.fluid[name] then fluid_missing[#fluid_missing + 1] = name end
  end
  assert_true(#fluid_missing == 0, string.format("All 8 custom fluids exist (missing=%d)", #fluid_missing))

  -- Only count active authored recipes, excluding hidden retired recipes and automatic recycling/barrel recipes.
  local er_recipe_count = 0
  local er_recipes = {}
  local extra_recipes = {}
  for name, rproto in pairs(prototypes.recipe) do
    if name:sub(1, 3) == "er-" and not name:match("%-recycling$") and not name:match("%-barrel$") and not rproto.hidden then
      er_recipe_count = er_recipe_count + 1
      er_recipes[name] = rproto
    elseif name:sub(1, 3) == "er-" then
      extra_recipes[#extra_recipes + 1] = name
    end
  end
  tlog("Auto-generated/retired ER recipes excluded: " .. tostring(#extra_recipes))
  assert_true(er_recipe_count == 162, string.format("All 162 active ER recipes exist (actual=%d)", er_recipe_count))

  -- 41 ER Technologies
  local tech_missing = {}
  for _, name in ipairs(ALL_TECHS) do
    if not prototypes.technology[name] then tech_missing[#tech_missing + 1] = name end
  end
  assert_true(#tech_missing == 0, string.format("All 41 ER technologies exist (missing=%d)", #tech_missing))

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
  for _, name in ipairs(ALL_TECHS) do
    if not reachable[name] then unreachable_er[#unreachable_er + 1] = name end
  end
  assert_true(#unreachable_er == 0, string.format("All 41 ER technologies reachable from start (unreachable=%d)", #unreachable_er))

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
  assert_true(#orphan_recipes == 0, string.format("All %d active ER recipes have a source technology or start enabled (orphans=%d)", er_recipe_count, #orphan_recipes))

  -- Verify retired er-air-duct is never unlocked by any technology
  local duct_unlocked = false
  for _, tproto in pairs(prototypes.technology) do
    for _, eff in ipairs(tproto.effects or {}) do
      if eff.type == "unlock-recipe" and eff.recipe == "er-air-duct" then
        duct_unlocked = true
      end
    end
  end
  assert_true(not duct_unlocked, "Retired er-air-duct is not unlocked by any technology")

  worldgen_test.audit_prototypes(assert_true, tlog)
  progression.run(assert_true)
  blueprints.run(assert_true)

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


return { run=audit, entities=ALL_ENTITIES }
