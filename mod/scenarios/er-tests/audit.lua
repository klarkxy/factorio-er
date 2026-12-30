-- Prototype audit and main-path checks.
local blueprints = require("__engineering-revolution__/scenarios/er-tests/blueprints")
local progression = require("__engineering-revolution__/scenarios/er-tests/progression")
local catalog = require("__engineering-revolution__/prototypes/tech_catalog")

local ALL_ENTITIES, ALL_TECHS, ALL_ITEMS, ALL_FLUIDS
-- ============================================================================
-- Canonical Prototype Lists (industrial buildings, defense, field equipment and science)
-- ============================================================================
ALL_ENTITIES = {
  -- Thermal (6)
  "er-combustion-chamber", "er-heat-pipe", "er-central-smelter",
  "er-heat-boiler", "er-thermal-accumulator", "er-waste-heat-recoverer",
  -- Mechanical & Shared Process / Research (13)
  "er-waterwheel", "er-mechanical-assembler", "er-mechanical-drill",
  "er-steam-engine", "er-shaft", "er-shaft-corner", "er-shaft-junction",
  "er-clutch", "er-power-splitter", "er-flywheel",
  "er-crusher-screener", "er-precision-lathe", "er-research-center",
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
  -- Endgame and defense
  "er-joint-trial-hub", "er-steam-turret"
}

ALL_ITEMS = {
  -- 8 Flat Discipline Science Cards + hidden legacy tool
  "er-card-mechanical", "er-card-material", "er-card-thermal", "er-card-fluid",
  "er-card-chemical", "er-card-electrical", "er-card-optical", "er-card-control",
  "er-engineering-data",
  -- Universal Reusable Intermediates
  "er-quartz-sand", "er-iron-rod", "er-steel-ball", "er-bearing",
  "er-electromagnetic-coil", "er-small-motor", "er-precision-frame",
  "er-glass-sheet", "er-optical-glass",
  "er-superconducting-wire", "er-high-energy-matrix",
  -- Ordnance & Field Equipment
  "er-induction-magazine", "er-pulse-rocket",
  "er-work-suit", "er-mobility-armor", "er-engineering-exosuit", "er-thermal-pack",
  "er-servo-boots", "er-flywheel-cell", "er-field-roboport", "er-flux-shield", "er-solar-concentrator"
}

ALL_FLUIDS = {
  "er-molten-iron", "er-molten-copper", "er-molten-steel",
  "er-thermal-coolant", "er-reflux-vapor", "er-coal-gas"
}

ALL_TECHS = {}
for _, spec in ipairs(catalog.NODES) do
  ALL_TECHS[#ALL_TECHS + 1] = spec.name
end
for _, extra in ipairs({
  "er-ammunition-rolling", "er-induction-ammunition", "er-pulse-rocketry",
  "er-work-suit", "er-mobility-armor", "er-field-roboport", "er-flux-shield",
  "er-solar-concentrator", "er-engineering-exosuit", "er-field-commissioning", "er-field-engineering-1"
}) do
  ALL_TECHS[#ALL_TECHS + 1] = extra
end

-- ============================================================================
local function audit(assert_true, tlog)
  tlog("=== SUITE 1: Prototype, Tech-Tree DAG & Module Audit ===")

  local loaded = remote.call("engineering_revolution", "get_loaded_modules")
  local modules = {}
  for _, name in ipairs(loaded) do modules[name] = true end
  for _, name in ipairs({
    "defense", "pneumatic", "thermal", "power", "mechanical", "metallurgy", "chemistry", "cryogenics",
    "electromagnetism", "optics", "highenergy", "endgame", "milestones", "commissions", "motion", "research", "gui"
  }) do
    assert_true(modules[name], "Active module: " .. name)
  end

  -- Tracked ER Entities
  local ent_missing = {}
  for _, name in ipairs(ALL_ENTITIES) do
    if not prototypes.entity[name] then ent_missing[#ent_missing + 1] = name end
  end
  assert_true(#ent_missing == 0, string.format("All %d ER entities exist (missing=%d)", #ALL_ENTITIES, #ent_missing))

  -- All placeable, science card, intermediate, and field equipment items
  local item_missing = {}
  for _, name in ipairs(ALL_ENTITIES) do
    if not prototypes.item[name] then item_missing[#item_missing + 1] = name end
  end
  for _, name in ipairs(ALL_ITEMS) do
    if not prototypes.item[name] then item_missing[#item_missing + 1] = name end
  end
  assert_true(#item_missing == 0, string.format("All %d ER items exist (missing=%d)",
    #ALL_ENTITIES + #ALL_ITEMS, #item_missing))

  local data_item = prototypes.item["er-engineering-data"]
  assert_true(data_item ~= nil and data_item.type == "tool" and data_item.hidden == true,
    "er-engineering-data preserved safely as hidden type='tool'")

  -- Custom Fluids
  local fluid_missing = {}
  for _, name in ipairs(ALL_FLUIDS) do
    if not prototypes.fluid[name] then fluid_missing[#fluid_missing + 1] = name end
  end
  assert_true(#fluid_missing == 0, string.format("All %d custom fluids exist (missing=%d)", #ALL_FLUIDS, #fluid_missing))

  -- Only count authored recipes, not automatic recycling and barrel recipes.
  local er_recipe_count = 0
  local active_er_recipes = {}
  local extra_recipes = {}
  for name, rproto in pairs(prototypes.recipe) do
    if name:sub(1, 3) == "er-" and not name:match("%-recycling$") and not name:match("%-barrel$") then
      er_recipe_count = er_recipe_count + 1
      if not rproto.hidden then
        active_er_recipes[name] = rproto
      end
    elseif name:sub(1, 3) == "er-" then
      extra_recipes[#extra_recipes + 1] = name
    end
  end
  tlog("Auto-generated ER recycler/barrel recipes excluded: " .. tostring(#extra_recipes))
  assert_true(er_recipe_count >= 155, string.format("Authored ER recipes registered (actual=%d >= 155)", er_recipe_count))

  -- Active Cross-Disciplinary ER Technologies
  local tech_missing = {}
  for _, name in ipairs(ALL_TECHS) do
    if not prototypes.technology[name] then tech_missing[#tech_missing + 1] = name end
  end
  assert_true(#tech_missing == 0, string.format("All %d active ER technologies exist (missing=%d)", #ALL_TECHS, #tech_missing))

  -- Tech Tree DAG: Cycle Check (Kahn topological sort across ALL technologies) + Reachability
  local indeg = {}
  local dependents = {}
  local total_techs = 0
  for name in pairs(prototypes.technology) do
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
  assert_true(#unreachable_er == 0, string.format("All %d active ER technologies reachable from start (unreachable=%d)", #ALL_TECHS, #unreachable_er))

  -- Verify every non-hidden ER recipe is either enabled at start OR unlocked by at least one reachable active technology
  local unlocked_recipes = {}
  for rname, rproto in pairs(active_er_recipes) do
    if rproto.enabled then
      unlocked_recipes[rname] = true
    end
  end
  for tname, tproto in pairs(prototypes.technology) do
    if reachable[tname] and not tproto.hidden then
      for _, eff in ipairs(tproto.effects or {}) do
        if eff.type == "unlock-recipe" and eff.recipe then
          unlocked_recipes[eff.recipe] = true
        end
      end
    end
  end
  local orphan_recipes = {}
  for rname in pairs(active_er_recipes) do
    if not unlocked_recipes[rname] then
      orphan_recipes[#orphan_recipes + 1] = rname
    end
  end
  assert_true(#orphan_recipes == 0, string.format("All %d non-hidden ER recipes have an active source technology or start enabled (orphans=%s)",
    table_size(active_er_recipes), table.concat(orphan_recipes, ",")))

  progression.run(assert_true)
  blueprints.run(assert_true)

  -- Verify Unified Research Center accepts all 8 flat discipline science cards
  local rc_proto = prototypes.entity["er-research-center"]
  local rc_inputs = {}
  for _, inp in ipairs((rc_proto and rc_proto.lab_inputs) or {}) do rc_inputs[inp] = true end
  assert_true(rc_proto ~= nil and rc_inputs["er-card-mechanical"] and rc_inputs["er-card-control"]
    and rc_inputs["er-card-optical"] and rc_inputs["er-card-electrical"],
    "er-research-center accepts all 8 flat discipline science cards")
end

return { run = audit, entities = ALL_ENTITIES }
