-- PR-1c (Issue #24): Cross-Disciplinary Science Cards, Shared Process Machines,
-- Cycle-Free Tech DAG, Core Rocket-Victory Subgraph & Multi-Route Swap Verification.
-- Runs inside default `er-tests` AND standalone via `-TestArg tech_production -TestTicks 1200`.

local catalog = require("__engineering-revolution__/prototypes/tech_catalog")
local progression = require("__engineering-revolution__/scenarios/er-tests/progression")
local tech_progression = require("__engineering-revolution__/scenarios/er-tests/tech_progression_test")
local tech_links = require("__engineering-revolution__/scenarios/er-tests/technology_links_test")

local M = {}

local EIGHT_CARDS = {
  "er-card-mechanical",
  "er-card-material",
  "er-card-thermal",
  "er-card-fluid",
  "er-card-chemical",
  "er-card-electrical",
  "er-card-optical",
  "er-card-control"
}

local SUPERSEDED_VANILLA = {
  "assembling-machine-1",
  "assembling-machine-2",
  "assembling-machine-3",
  "stone-furnace",
  "steel-furnace",
  "electric-furnace",
  "burner-mining-drill",
  "burner-inserter",
  "boiler",
  "steam-engine",
  "steam-turbine",
  "lab",
  "beacon",
  "nuclear-reactor",
  "heat-pipe"
}

local VANILLA_BASE_PACKS = {
  "automation-science-pack",
  "logistic-science-pack",
  "military-science-pack",
  "chemical-science-pack",
  "production-science-pack",
  "utility-science-pack"
}

local SPACE_AGE_PACKS = {
  "space-science-pack",
  "metallurgic-science-pack",
  "agricultural-science-pack",
  "electromagnetic-science-pack",
  "cryogenic-science-pack",
  "promethium-science-pack"
}

local MULTI_ROUTE_ITEMS = {
  "iron-gear-wheel",
  "er-iron-rod",
  "er-steel-ball",
  "er-bearing",
  "er-electromagnetic-coil",
  "er-small-motor",
  "er-precision-frame",
  "er-glass-sheet",
  "er-optical-glass",
  "sulfur",
  "plastic-bar"
}

local FORBIDDEN_IN_CORE = {
  -- Control & circuit automation
  "er-practice-control",
  "er-oni-automation",
  "er-sequence-control",
  -- Optics branch
  "er-optical-glassmaking",
  "er-practice-optical",
  "er-industrial-optics",
  "er-prism-beam-defense",
  -- Optional advanced megastructure tracks (#36/#37)
  "er-continuous-metallurgy",
  "er-cryogenic-engineering",
  "er-industrial-biotech",
  "er-vacuum-metallurgy",
  "er-fine-polymer-chemistry",
  "er-nuclear-fission",
  "er-superconductivity",
  "er-semiconductor-lithography",
  "er-particle-acceleration",
  "er-nuclear-fusion",
  -- Optional Wave 1 Megastructure Cores (#59)
  "er-megacore-excavation",
  "er-megacore-deep-drilling",
  "er-megacore-isothermal-forging",
  "er-megacore-mass-driver",
  -- Optional transport/modules/gear/defense
  "er-railway-transport",
  "er-maritime-shipping",
  "er-aviation-logistics",
  "er-industrial-modules",
  "er-field-robotics-grid",
  "er-exosuit-engineering",
  "er-work-suit"
}

local PRACTICE_CARD_UNLOCKS = {
  ["er-card-thermal"]    = "er-practice-thermal",
  ["er-card-material"]   = "er-practice-material",
  ["er-card-fluid"]      = "er-practice-fluid",
  ["er-card-chemical"]   = "er-practice-chemical",
  ["er-card-electrical"] = "er-practice-electrical",
  ["er-card-optical"]    = "er-practice-optical",
  ["er-card-control"]    = "er-practice-control"
}

local OX = 70

local function place(surface, spec, assert_true)
  spec.force = spec.force or "player"
  spec.raise_built = true
  if spec.position then
    spec.position = { spec.position[1] + OX, spec.position[2] }
  end
  local ent = surface.create_entity(spec)
  if not (ent and ent.valid) then
    assert_true(false, string.format("tech_production_test failed to place %s at (%.1f, %.1f)",
      tostring(spec.name), spec.position[1], spec.position[2]))
  end
  return ent
end

local function collect_ancestors(tech_name, out)
  local tech = prototypes.technology[tech_name]
  if not tech then return end
  for pname in pairs(tech.prerequisites or {}) do
    if not out[pname] then
      out[pname] = prototypes.technology[pname]
      collect_ancestors(pname, out)
    end
  end
end

-- ============================================================================
-- 1. Static Prototype, Card, Shared-Machine, Multi-Route & DAG Audit
-- ============================================================================
function M.run_static_audit(assert_true, tlog)
  tlog("=== PR-1c (#24): 8-Card, Shared-Machine, Multi-Route & Cross-Discipline Tech DAG Audit ===")
  local is_sa = script.active_mods["space-age"] ~= nil

  -- 1A. Eight discipline cards share a single research tier.
  local card_set = {}
  for _, cid in ipairs(EIGHT_CARDS) do
    card_set[cid] = true
    local proto = prototypes.item[cid]
    assert_true(proto ~= nil and proto.type == "tool" and not proto.hidden
      and proto.get_durability() == 1 and proto.stack_size == 200
      and proto.subgroup.name == "er-science-cards",
      string.format("Flat discipline card %s valid (tool, durability=1, stack=200, er-science-cards)", cid))
  end

  local tiered_cards = {}
  for iname, iproto in pairs(prototypes.item) do
    if iname:sub(1, 8) == "er-card-" and not card_set[iname] and not iproto.hidden then
      tiered_cards[#tiered_cards + 1] = iname
    end
  end
  assert_true(#tiered_cards == 0, "Zero tiered/numbered er-card-* prototypes exist (flat 8-card roster only)")

  -- 1B. Tick-0 Mechanical Card Hand-Craftability & Multi-Route Shared Process Machines
  local mech_card_rec = prototypes.recipe["er-card-mechanical"]
  local char_cats = prototypes.entity["character"] and prototypes.entity["character"].crafting_categories or {}
  local hand_craftable = false
  if mech_card_rec then
    for key, val in pairs(mech_card_rec.categories or {}) do
      local cname = type(key) == "string" and key or (type(val) == "string" and val or val.name)
      if char_cats[cname] then hand_craftable = true end
    end
  end
  assert_true(mech_card_rec ~= nil and mech_card_rec.enabled and hand_craftable,
    "er-card-mechanical starts enabled and hand-craftable at tick 0")

  for _, cid in ipairs(EIGHT_CARDS) do
    if cid ~= "er-card-mechanical" then
      local r = prototypes.recipe[cid]
      assert_true(r ~= nil and not r.enabled, cid .. " starts locked behind its engineering-practice trigger")
    end
  end

  -- Count non-hidden authored recipes per output item & verify shared process categories
  local routes_by_item = {}
  local non_card_recipes_by_cat = {}
  local card_cats = {}
  for rname, rproto in pairs(prototypes.recipe) do
    if not rproto.hidden and not rname:match("%-recycling$") and not rname:match("%-barrel$") then
      local produces_card = false
      for _, prod in ipairs(rproto.products or {}) do
        routes_by_item[prod.name] = (routes_by_item[prod.name] or 0) + 1
        if card_set[prod.name] then produces_card = true end
      end
      for key, val in pairs(rproto.categories or {}) do
        local cat = type(key) == "string" and key or (type(val) == "string" and val or val.name)
        if produces_card then
          card_cats[cat] = true
        else
          non_card_recipes_by_cat[cat] = (non_card_recipes_by_cat[cat] or 0) + 1
        end
      end
    end
  end

  for _, cid in ipairs(EIGHT_CARDS) do
    local n = routes_by_item[cid] or 0
    assert_true(n >= 2, string.format("Discipline card %s has >=2 multi-route recipes (routes=%d)", cid, n))
  end

  for cat in pairs(card_cats) do
    local shared_n = non_card_recipes_by_cat[cat] or 0
    assert_true(shared_n >= 1, string.format("Card crafting category '%s' is shared with general production (non_card_recipes=%d)", cat, shared_n))
  end

  -- Also verify zero single-purpose card-only crafting buildings exist
  local card_only_machines = {}
  for ename, eproto in pairs(prototypes.entity) do
    if eproto.crafting_categories then
      local crafts_card, non_card_total = false, 0
      for cat in pairs(eproto.crafting_categories) do
        if card_cats[cat] then crafts_card = true end
        non_card_total = non_card_total + (non_card_recipes_by_cat[cat] or 0)
      end
      if crafts_card and non_card_total < 2 then
        card_only_machines[#card_only_machines + 1] = ename
      end
    end
  end
  assert_true(#card_only_machines == 0, "Zero single-purpose science-card-only buildings exist")

  for _, item_id in ipairs(MULTI_ROUTE_ITEMS) do
    local n = routes_by_item[item_id] or 0
    assert_true(n >= 2, string.format("Universal intermediate %s has >=2 identical-output production routes (routes=%d)", item_id, n))
  end

  -- 1C. Unified Research Center, Shared Process Machines & Safe Vanilla Hiding
  local rc = prototypes.entity["er-research-center"]
  local rc_rec = prototypes.recipe["er-research-center"]
  assert_true(rc ~= nil and rc.type == "lab" and rc.module_inventory_size == 3
    and rc.effect_receiver.uses_beacon_effects == false and rc_rec ~= nil and rc_rec.enabled,
    "er-research-center is a 3x3 lab with 3 module slots, no beacon aura, and enabled at tick 0")

  local rc_inputs = {}
  for _, inp in ipairs((rc and rc.lab_inputs) or {}) do rc_inputs[inp] = true end
  local missing_cards = {}
  for _, cid in ipairs(EIGHT_CARDS) do
    if not rc_inputs[cid] then missing_cards[#missing_cards + 1] = cid end
  end
  assert_true(#missing_cards == 0, "er-research-center accepts all 8 flat discipline cards")

  if is_sa then
    local missing_sa = {}
    for _, sp in ipairs(SPACE_AGE_PACKS) do
      if prototypes.item[sp] and not rc_inputs[sp] then missing_sa[#missing_sa + 1] = sp end
    end
    assert_true(#missing_sa == 0, "er-research-center accepts Space Age planetary packs when space-age is active")
  end

  for _, mname in ipairs({ "er-crusher-screener", "er-precision-lathe" }) do
    local mp = prototypes.entity[mname]
    assert_true(mp ~= nil and mp.type == "assembling-machine"
      and mp.effect_receiver.uses_beacon_effects == false,
      mname .. " exists as shared process assembling-machine with beacon aura disabled")
  end

  local bad_superseded = {}
  for _, vname in ipairs(SUPERSEDED_VANILLA) do
    local r = prototypes.recipe[vname]
    local it = prototypes.item[vname]
    local ent = prototypes.entity[vname]
    if not (r and it and ent and r.enabled == false and r.hidden == true) then
      bad_superseded[#bad_superseded + 1] = vname
    end
  end
  assert_true(#bad_superseded == 0,
    "All 15 superseded vanilla MK1/2/3, furnace, drill, lab & beacon prototypes exist (not nil) with recipes safely hidden")

  if not is_sa then
    local unhidden_packs = {}
    for _, pname in ipairs(VANILLA_BASE_PACKS) do
      local r = prototypes.recipe[pname]
      if not (r and r.enabled == false and r.hidden == true) then
        unhidden_packs[#unhidden_packs + 1] = pname
      end
    end
    assert_true(#unhidden_packs == 0, "Vanilla sequential color science pack recipes safely hidden in non-SA mode")
  end

  -- 1D. 63-Node Cross-Disciplinary Tech Catalog, Triggers, Infinite Sinks & [CORE] Rocket Subgraph
  assert_true(#catalog.NODES == 63, string.format("Canonical tech catalog has 63 nodes (actual=%d)", #catalog.NODES))

  local bad_cards, bad_ancestors, infinite_count, trigger_count = {}, {}, 0, 0
  for _, spec in ipairs(catalog.NODES) do
    local tproto = prototypes.technology[spec.name]
    if not tproto or tproto.hidden then
      bad_cards[#bad_cards + 1] = spec.name .. "(missing/hidden)"
    elseif spec.trigger then
      trigger_count = trigger_count + 1
      local trig = tproto.research_trigger
      if not trig or (trig.type ~= "craft-item" and trig.type ~= "craft-fluid" and trig.type ~= "build-entity") then
        bad_cards[#bad_cards + 1] = spec.name .. "(bad_trigger)"
      end
    else
      if spec.is_infinite and tproto.max_level >= 4000000000 then
        infinite_count = infinite_count + 1
      end
      local expected = {}
      for _, pair in ipairs(catalog.expand_cards(spec.cards)) do expected[pair[1]] = true end
      local actual = {}
      for _, ing in ipairs(tproto.research_unit_ingredients or {}) do actual[ing.name] = true end
      for k in pairs(expected) do
        if not actual[k] then bad_cards[#bad_cards + 1] = spec.name .. ":missing_" .. k end
      end
      for k in pairs(actual) do
        if not expected[k] then bad_cards[#bad_cards + 1] = spec.name .. ":extra_" .. k end
      end

      local anc = {}
      collect_ancestors(spec.name, anc)
      for k in pairs(expected) do
        local unlocker = PRACTICE_CARD_UNLOCKS[k]
        if unlocker and not anc[unlocker] then
          bad_ancestors[#bad_ancestors + 1] = spec.name .. "<-" .. unlocker
        end
      end
    end
  end
  assert_true(trigger_count == 7, string.format("All 7 non-starter discipline cards use native research_trigger unlocks (%d/7)", trigger_count))
  assert_true(infinite_count == 5, string.format("All 5 multi-discipline infinite SPM sinks registered (%d/5)", infinite_count))
  assert_true(#bad_cards == 0, "All 63 canonical technologies match exact discipline science card sets (" .. table.concat(bad_cards, ", ") .. ")")
  assert_true(#bad_ancestors == 0, "Every technology unlocks all required discipline cards in its strict ancestors (" .. table.concat(bad_ancestors, ", ") .. ")")

  -- Base technologies use discipline cards in the absence of Space Age.
  if not is_sa then
    local bottle_set = {}
    for _, p in ipairs(VANILLA_BASE_PACKS) do bottle_set[p] = true end
    bottle_set["space-science-pack"] = true
    local leaked_techs = {}
    for tname, tproto in pairs(prototypes.technology) do
      if not tproto.hidden and tproto.enabled then
        for _, ing in ipairs(tproto.research_unit_ingredients or {}) do
          if bottle_set[ing.name] then
            leaked_techs[#leaked_techs + 1] = tname .. ":" .. ing.name
          end
        end
      end
    end
    assert_true(#leaked_techs == 0, "No non-SA research uses base science packs (" .. table.concat(leaked_techs, ", ") .. ")")
  end

  -- Verify [CORE] Rocket-Victory subgraph (`er-launch-complex` + ancestors == 22 nodes)
  local core = { ["er-launch-complex"] = prototypes.technology["er-launch-complex"] }
  collect_ancestors("er-launch-complex", core)
  local core_n = table_size(core)
  assert_true(core_n == 22, string.format("[CORE] rocket-clear subgraph has exact 22 technologies (actual=%d)", core_n))

  local core_forbidden_cards = {}
  for tname, tproto in pairs(core) do
    for _, ing in ipairs(tproto.research_unit_ingredients or {}) do
      if ing.name == "er-card-optical" or ing.name == "er-card-control" or not card_set[ing.name] then
        core_forbidden_cards[#core_forbidden_cards + 1] = tname .. ":" .. ing.name
      end
    end
  end
  assert_true(#core_forbidden_cards == 0, "[CORE] subgraph consumes ZERO Optical (O), ZERO Control (C), and ZERO non-card bottles")

  local leaked_opt = {}
  for _, opt_tech in ipairs(FORBIDDEN_IN_CORE) do
    if core[opt_tech] then leaked_opt[#leaked_opt + 1] = opt_tech end
  end
  assert_true(#leaked_opt == 0, "[CORE] subgraph excludes all circuit/ONI, optics, #36/#37 & optional tracks (" .. table.concat(leaked_opt, ", ") .. ")")

  -- Verify oil-free coal-gasification route ALSO achieves full [CORE] rocket self-sufficiency!
  progression.run_oil_free(assert_true)
  tech_progression.run(assert_true)
  tech_links.run(assert_true)
end

-- ============================================================================
-- 2. Live Runtime Rigs (Virgin Arena Zone x in [150..186], y in [-25..32], OX = 70)
-- ============================================================================
function M.setup_live_rigs(surface, assert_true)
  local rigs = {}

  surface.request_to_generate_chunks({ 168, 4 }, 3)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = 78 + OX, 118 + OX do
    for y = -28, 34 do
      local tname = (y >= -25 and y <= -20) and "water" or "grass-1"
      tiles[#tiles + 1] = { name = tname, position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities({ { 78 + OX, -28 }, { 118 + OX, 34 } })) do
    if e.type ~= "character" then e.destroy() end
  end

  -- Power hubs covering [150..186, -18..30]
  for _, pos in ipairs({ { 82, 10 }, { 92, -8 }, { 92, 10 }, { 108, 10 }, { 88, 22 }, { 102, 22 } }) do
    local eei = surface.create_entity({ name = "electric-energy-interface", position = { pos[1] + OX, pos[2] }, force = "player" })
    if eei and eei.valid then
      eei.electric_buffer_size = 1e9
      eei.power_production = 2e8 / 60
      eei.power_usage = 0
      eei.energy = 1e9
    end
    surface.create_entity({ name = "substation", position = { pos[1] + OX + 2, pos[2] }, force = "player" })
  end

  -- --------------------------------------------------------------------------
  -- RIG A: Fresh-Force External-Power Research Center (0 RPM Pause -> Shaft Row -> Prime-Mover Swap)
  -- --------------------------------------------------------------------------
  local rf = game.forces["er_tech_prod_force"] or game.create_force("er_tech_prod_force")
  assert_true(rf.recipes["er-card-mechanical"].enabled and rf.recipes["er-iron-rod"].enabled
    and rf.recipes["er-research-center"].enabled and not rf.recipes["er-card-thermal"].enabled
    and not rf.recipes["er-card-control"].enabled and not rf.recipes["er-card-optical"].enabled,
    "Fresh force tick-0 recipe state: er-card-mechanical/er-iron-rod/er-research-center enabled; other 7 cards locked")

  local lab_idle = place(surface, {
    name = "er-research-center", position = { 85.5, -12.5 },
    direction = defines.direction.north, force = rf
  }, assert_true)
  lab_idle.insert({ name = "er-card-mechanical", count = 5 })
  assert_true(rf.add_research("er-continuous-logistics"), "Fresh force queued er-continuous-logistics (5x M)")
  rigs.rf = rf
  rigs.lab_idle = lab_idle

  -- Dedicated power substation for er_tech_prod_force when swapping to er-electric-motor at tick 240
  local rf_eei = surface.create_entity({ name = "electric-energy-interface", position = { 83.5 + OX, -13.5 }, force = rf })
  rf_eei.electric_buffer_size = 1e9
  rf_eei.power_production = 5e7 / 60
  rf_eei.energy = 1e9
  surface.create_entity({ name = "substation", position = { 83.5 + OX, -15.5 }, force = rf })

  -- --------------------------------------------------------------------------
  -- RIG B: Native C++ `research_trigger` Unlocks on Fresh Trigger Force
  -- --------------------------------------------------------------------------
  local tf = game.forces["er_trigger_force"] or game.create_force("er_trigger_force")
  for _, pre in ipairs({
    "er-alloy-smelting", "er-steam-engineering", "er-distillation-processing",
    "er-electrification", "er-optical-glassmaking"
  }) do
    if tf.technologies[pre] then tf.technologies[pre].researched = true end
  end
  local tf_eei = surface.create_entity({ name = "electric-energy-interface", position = { 105.5 + OX, -8.5 }, force = tf })
  tf_eei.electric_buffer_size = 1e9
  tf_eei.power_production = 1e8 / 60
  tf_eei.energy = 1e9
  surface.create_entity({ name = "substation", position = { 105.5 + OX, -11.5 }, force = tf })

  -- Smelters + Boiler heated by electric heater for Thermal (10 iron-plate), Material (5 steel-plate), Fluid (500 steam)
  local function add_speed_mods(ent)
    local minv = ent and ent.get_module_inventory()
    if minv then minv.insert({ name = "speed-module-3", count = 2 }) end
  end
  local tf_htr = place(surface, { name = "er-electric-heater", position = { 104.0, -5.0 }, force = tf }, assert_true)
  tf_htr.temperature = 845
  place(surface, { name = "er-heat-pipe", position = { 105.5, -5.5 }, force = tf }, assert_true).temperature = 830
  place(surface, { name = "er-heat-pipe", position = { 105.5, -4.5 }, force = tf }, assert_true).temperature = 830
  place(surface, { name = "er-heat-pipe", position = { 105.5, -2.5 }, force = tf }, assert_true).temperature = 830
  local tf_sm_iron = place(surface, { name = "er-central-smelter", position = { 107.5, -5.5 }, force = tf }, assert_true)
  tf_sm_iron.temperature = 820
  tf_sm_iron.insert({ name = "iron-ore", count = 50 })
  add_speed_mods(tf_sm_iron)
  local tf_sm_iron2 = place(surface, { name = "er-central-smelter", position = { 107.5, -2.5 }, force = tf }, assert_true)
  tf_sm_iron2.temperature = 820
  tf_sm_iron2.insert({ name = "iron-ore", count = 50 })
  add_speed_mods(tf_sm_iron2)

  -- Dedicated T4 (>=750C) electric-heater manifold for steel-plate smelting (isolated from the 3.6 MW steam boiler!)
  local tf_htr_steel = place(surface, { name = "er-electric-heater", position = { 103.0, -2.0 }, force = tf }, assert_true)
  tf_htr_steel.temperature = 845
  local tf_htr_steel2 = place(surface, { name = "er-electric-heater", position = { 103.0, 1.0 }, force = tf }, assert_true)
  tf_htr_steel2.temperature = 845
  place(surface, { name = "er-heat-pipe", position = { 102.5, -5.5 }, force = tf }, assert_true).temperature = 835
  place(surface, { name = "er-heat-pipe", position = { 102.5, -4.5 }, force = tf }, assert_true).temperature = 835
  place(surface, { name = "er-heat-pipe", position = { 102.5, -3.5 }, force = tf }, assert_true).temperature = 835
  local tf_sm_steel = place(surface, { name = "er-central-smelter", position = { 100.5, -5.5 }, force = tf }, assert_true)
  tf_sm_steel.temperature = 830
  tf_sm_steel.insert({ name = "iron-plate", count = 60 })
  add_speed_mods(tf_sm_steel)
  local tf_sm_steel2 = place(surface, { name = "er-central-smelter", position = { 100.5, -2.5 }, force = tf }, assert_true)
  tf_sm_steel2.temperature = 830
  tf_sm_steel2.insert({ name = "iron-plate", count = 60 })
  add_speed_mods(tf_sm_steel2)
  local tf_sm_steel3 = place(surface, { name = "er-central-smelter", position = { 100.5, 0.5 }, force = tf }, assert_true)
  tf_sm_steel3.temperature = 830
  tf_sm_steel3.insert({ name = "iron-plate", count = 60 })
  add_speed_mods(tf_sm_steel3)

  -- Boiler North of heat-pipe (105.5, -5.5 = tile 105, -6): Boiler at (105.5, -7.0) facing NORTH
  local tf_boiler = place(surface, {
    name = "er-heat-boiler", position = { 105.5, -7.0 },
    direction = defines.direction.north, force = tf
  }, assert_true)
  tf_boiler.temperature = 750
  local tf_bin = place(surface, { name = "infinity-pipe", position = { 107.5, -6.5 }, force = tf }, assert_true)
  tf_bin.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  local tf_bout = place(surface, { name = "infinity-pipe", position = { 105.5, -8.5 }, force = tf }, assert_true)
  tf_bout.set_infinity_pipe_filter({ name = "steam", percentage = 0.0, mode = "at-most" })

  -- Shoreline waterwheel driving circuit assembler (10 electronic-circuit -> Control) & precision lathe (5 optical-glass -> Optical)
  place(surface, { name = "er-waterwheel", position = { 99.5, -18.5 }, direction = defines.direction.north, force = tf }, assert_true)
  local tf_ctrl_asm = place(surface, {
    name = "er-mechanical-assembler", position = { 102.5, -18.5 },
    direction = defines.direction.north, force = tf
  }, assert_true)
  tf_ctrl_asm.set_recipe("electronic-circuit")
  tf_ctrl_asm.insert({ name = "iron-plate", count = 40 })
  tf_ctrl_asm.insert({ name = "copper-cable", count = 120 })

  local tf_opt_lathe = place(surface, {
    name = "er-precision-lathe", position = { 105.5, -18.5 },
    direction = defines.direction.north, force = tf
  }, assert_true)
  tf_opt_lathe.set_recipe("er-lathe-optical-glass")
  tf_opt_lathe.insert({ name = "er-glass-sheet", count = 40 })
  tf_opt_lathe.insert({ name = "er-quartz-sand", count = 20 })
  add_speed_mods(tf_opt_lathe)

  local tf_opt_lathe2 = place(surface, {
    name = "er-precision-lathe", position = { 108.5, -18.5 },
    direction = defines.direction.north, force = tf
  }, assert_true)
  tf_opt_lathe2.set_recipe("er-lathe-optical-glass")
  tf_opt_lathe2.insert({ name = "er-glass-sheet", count = 40 })
  tf_opt_lathe2.insert({ name = "er-quartz-sand", count = 20 })
  add_speed_mods(tf_opt_lathe2)

  -- Chemical plant crafting sulfur via er-coal-gas-sulfur (5 sulfur -> Chemical)
  local tf_chem = place(surface, {
    name = "chemical-plant", position = { 110.5, -12.5 },
    direction = defines.direction.north, force = tf
  }, assert_true)
  tf_chem.set_recipe("er-coal-gas-sulfur")
  -- Chemical plant North-facing input fluidboxes are at (-1, -2) and (+1, -2) -> pipes at (109.5, -14.5) & (111.5, -14.5), or South (+-1, +2) -> check both!
  -- Even simpler: directly insert fluid into tf_chem fluidboxes or place pipes on South (-1,+1 -> 109.5,-10.5 & 111.5,-10.5)!
  local tf_cg = place(surface, { name = "infinity-pipe", position = { 109.5, -10.5 }, force = tf }, assert_true)
  tf_cg.set_infinity_pipe_filter({ name = "er-coal-gas", percentage = 1.0, temperature = 25, mode = "at-least" })
  local tf_wt = place(surface, { name = "infinity-pipe", position = { 111.5, -10.5 }, force = tf }, assert_true)
  tf_wt.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  tf_chem.insert_fluid({ name = "er-coal-gas", amount = 200 })
  tf_chem.insert_fluid({ name = "water", amount = 200 })

  rigs.tf = tf
  rigs.tf_chem = tf_chem

  -- --------------------------------------------------------------------------
  -- RIG C: Multi-Route Upstream Swap #1 — Solid Mechanical Intermediates -> Untouched `er-small-motor` Consumer
  -- --------------------------------------------------------------------------
  place(surface, { name = "er-electric-motor", position = { 85.5, 4.5 }, direction = defines.direction.north }, assert_true)
  local consumer_a = place(surface, {
    name = "er-mechanical-assembler", position = { 88.5, 4.5 }, direction = defines.direction.north
  }, assert_true)
  consumer_a.set_recipe("er-small-motor")
  add_speed_mods(consumer_a)
  place(surface, { name = "steel-chest", position = { 88.5, 1.5 } }, assert_true)
  place(surface, { name = "fast-inserter", position = { 88.5, 2.5 }, direction = defines.direction.south }, assert_true)
  local chest_a = place(surface, { name = "steel-chest", position = { 88.5, 7.5 } }, assert_true)
  place(surface, { name = "fast-inserter", position = { 88.5, 6.5 }, direction = defines.direction.south }, assert_true)

  -- Motors & inserters for the 3 upstream slots around chest_a (88.5, 7.5)
  place(surface, { name = "er-electric-motor", position = { 82.5, 7.5 }, direction = defines.direction.north }, assert_true)
  place(surface, { name = "fast-inserter", position = { 87.5, 7.5 }, direction = defines.direction.west }, assert_true)

  place(surface, { name = "er-electric-motor", position = { 85.5, 10.5 }, direction = defines.direction.north }, assert_true)
  place(surface, { name = "fast-inserter", position = { 88.5, 8.5 }, direction = defines.direction.south }, assert_true)
  -- Lubricant pipe ready at (88.5, 12.5) for Phase 2 south-facing er-precision-lathe!
  local lube_pipe = place(surface, { name = "infinity-pipe", position = { 88.5, 12.5 } }, assert_true)
  lube_pipe.set_infinity_pipe_filter({ name = "lubricant", percentage = 1.0, temperature = 25, mode = "at-least" })

  place(surface, { name = "er-electric-motor", position = { 94.5, 7.5 }, direction = defines.direction.north }, assert_true)
  place(surface, { name = "fast-inserter", position = { 89.5, 7.5 }, direction = defines.direction.east }, assert_true)

  -- Phase 1 Upstream Route 1: Standard er-mechanical-assemblers
  local up_w1 = place(surface, { name = "er-mechanical-assembler", position = { 85.5, 7.5 }, direction = defines.direction.north }, assert_true)
  up_w1.set_recipe("er-iron-rod")
  up_w1.insert({ name = "iron-plate", count = 2 })

  local up_s1 = place(surface, { name = "er-mechanical-assembler", position = { 88.5, 10.5 }, direction = defines.direction.north }, assert_true)
  up_s1.set_recipe("er-bearing")
  up_s1.insert({ name = "er-steel-ball", count = 100 })
  up_s1.insert({ name = "iron-plate", count = 100 })
  add_speed_mods(up_s1)

  local up_e1 = place(surface, { name = "er-mechanical-assembler", position = { 91.5, 7.5 }, direction = defines.direction.north }, assert_true)
  up_e1.set_recipe("er-electromagnetic-coil")
  up_e1.insert({ name = "er-iron-rod", count = 100 })
  up_e1.insert({ name = "copper-cable", count = 200 })
  add_speed_mods(up_e1)

  rigs.swap_a = {
    consumer = consumer_a,
    consumer_unit = consumer_a.unit_number,
    chest = chest_a,
    up_w = up_w1, up_s = up_s1, up_e = up_e1
  }

  -- --------------------------------------------------------------------------
  -- RIG D: Shared `er-crusher-screener` + Multi-Route Upstream Swap #2 (Petroleum-Gas vs Coal-Gas -> Untouched `sulfuric-acid` Consumer)
  -- --------------------------------------------------------------------------
  place(surface, { name = "er-electric-motor", position = { 82.5, 18.5 }, direction = defines.direction.north }, assert_true)
  local crusher = place(surface, { name = "er-crusher-screener", position = { 85.5, 18.5 }, direction = defines.direction.north }, assert_true)
  crusher.set_recipe("er-crush-stone-quartz")
  crusher.insert({ name = "stone", count = 120 })
  rigs.crusher = crusher

  -- Untouched Downstream Consumer B: chemical-plant at (102.5, 18.5) crafting `explosives` (1 sulfur + 1 coal + 10 water)
  -- Facing NORTH: chemical-plant input fluidboxes are on the NORTH edge (`x - 1, y - 2` and `x + 1, y - 2`)!
  local consumer_b = place(surface, { name = "chemical-plant", position = { 102.5, 18.5 }, direction = defines.direction.north }, assert_true)
  consumer_b.set_recipe("explosives")
  consumer_b.insert({ name = "coal", count = 200 })
  add_speed_mods(consumer_b)
  place(surface, { name = "steel-chest", position = { 105.5, 18.5 } }, assert_true)
  place(surface, { name = "fast-inserter", position = { 104.5, 18.5 }, direction = defines.direction.west }, assert_true)
  local cb_water = place(surface, { name = "infinity-pipe", position = { 101.5, 16.5 } }, assert_true)
  cb_water.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  local cb_water2 = place(surface, { name = "infinity-pipe", position = { 103.5, 16.5 } }, assert_true)
  cb_water2.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })

  local chest_b = place(surface, { name = "steel-chest", position = { 99.5, 18.5 } }, assert_true)
  place(surface, { name = "fast-inserter", position = { 100.5, 18.5 }, direction = defines.direction.west }, assert_true)
  place(surface, { name = "fast-inserter", position = { 98.5, 18.5 }, direction = defines.direction.west }, assert_true)

  -- Phase 1 Upstream Route 1: Petroleum-Gas Sulfur (`er-oil-gas-sulfur`)
  local up_chem1 = place(surface, { name = "chemical-plant", position = { 96.5, 18.5 }, direction = defines.direction.north }, assert_true)
  up_chem1.set_recipe("er-oil-gas-sulfur")
  add_speed_mods(up_chem1)
  local up_gas = place(surface, { name = "infinity-pipe", position = { 95.5, 16.5 } }, assert_true)
  up_gas.set_infinity_pipe_filter({ name = "petroleum-gas", percentage = 1.0, temperature = 25, mode = "at-least" })
  local up_wtr = place(surface, { name = "infinity-pipe", position = { 97.5, 16.5 } }, assert_true)
  up_wtr.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })

  -- Also run live Coal-Tar Gasification Stage (`er-distill-coal-tar`) producing `er-coal-gas` for Phase 2!
  local coal_stage = place(surface, { name = "er-distillation-stage", position = { 91.5, 24.5 }, direction = defines.direction.north }, assert_true)
  coal_stage.set_recipe("er-distill-coal-tar")
  coal_stage.temperature = 550
  coal_stage.insert({ name = "coal", count = 160 })
  add_speed_mods(coal_stage)
  place(surface, { name = "er-heat-pipe", position = { 90.5, 26.5 } }, assert_true)
  place(surface, { name = "er-heat-pipe", position = { 92.5, 26.5 } }, assert_true)
  local cs_htr = place(surface, { name = "er-electric-heater", position = { 91.0, 28.0 } }, assert_true)
  cs_htr.temperature = 650
  -- Steam into South center input (91.5, 26.5)
  local cs_steam = place(surface, { name = "infinity-pipe", position = { 91.5, 26.5 } }, assert_true)
  cs_steam.set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 165, mode = "at-least" })
  for ox = 90.5, 92.5, 1 do
    local p = place(surface, { name = "infinity-pipe", position = { ox, 22.5 } }, assert_true)
    p.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" })
  end

  rigs.swap_b = {
    consumer = consumer_b,
    consumer_unit = consumer_b.unit_number,
    chest = chest_b,
    up_chem = up_chem1,
    up_gas = up_gas,
    coal_stage = coal_stage
  }

  storage.er_tech_prod_rigs = rigs
end

function M.on_tick(tick, surface, assert_true, tlog)
  local rigs = storage.er_tech_prod_rigs
  if not rigs then return false end

  -- Tick 120 (2s): Verify unpowered `er-research-center` stays at 0 progress & zero -99.99% leak, then build shaft-powered row!
  if tick == 120 then
    local rf = rigs.rf
    local idle = rigs.lab_idle
    assert_true(idle.disabled_by_script == true, "Research Center: paused via disabled_by_script at 0 RPM")
    assert_true((idle.speed_bonus or 0) > -0.99,
      string.format("Research Center: zero -99.99%% speed_bonus leak when paused (speed_bonus=%.4f)", idle.speed_bonus or 0))
    assert_true(rf.research_progress == 0,
      string.format("Research Center: 0.0000 research progress without external shaft power (actual=%.5f)", rf.research_progress))

    -- Keep chemical trigger plant topped up
    if rigs.tf_chem and rigs.tf_chem.valid then
      rigs.tf_chem.insert_fluid({ name = "er-coal-gas", amount = 200 })
      rigs.tf_chem.insert_fluid({ name = "water", amount = 200 })
    end
    if rigs.swap_b.consumer and rigs.swap_b.consumer.valid then
      rigs.swap_b.consumer.insert_fluid({ name = "water", amount = 400 })
    end

    -- Now build Waterwheel -> 3 daisy-chained pass-through Research Centers on shoreline y=-18.5!
    local ww = place(surface, {
      name = "er-waterwheel", position = { 83.5, -18.5 },
      direction = defines.direction.north, force = rf
    }, assert_true)
    local labs = {}
    for i = 1, 3 do
      local lab = place(surface, {
        name = "er-research-center", position = { 83.5 + 3 * i, -18.5 },
        direction = defines.direction.north, force = rf
      }, assert_true)
      lab.insert({ name = "er-card-mechanical", count = 20 })
      local mod_inv = lab.get_module_inventory()
      if mod_inv then mod_inv.insert({ name = "speed-module-3", count = 3 }) end
      labs[i] = lab
    end
    rigs.ww = ww
    rigs.labs = labs
    return false
  end

  -- Tick 420 (7s): Verify Waterwheel-driven Research Centers advancing, swap WW -> Electric Motor, AND swap Multi-Route Upstreams!
  if tick == 420 then
    local rf = rigs.rf
    local labs = rigs.labs
    assert_true(not labs[1].disabled_by_script and not labs[3].disabled_by_script,
      "Research Center pass-through: 3 daisy-chained er-research-centers active on shared waterwheel shaft")
    assert_true(rf.research_progress > 0.03,
      string.format("Research Center: external mechanical shaft advances research (progress=%.4f)", rf.research_progress))

    local lab_info = remote.call("engineering_revolution", "get_entity_info", labs[1].unit_number)
    assert_true(lab_info ~= nil and lab_info.domain == "research",
      "Research Center: inspector telemetry reports domain='research'")

    -- Swap upstream Waterwheel -> Electric Motor WITHOUT touching any of the 3 Research Centers!
    rigs.progress_at_motor_swap = rf.research_progress
    rigs.ww.destroy({ raise_destroy = true })
    rigs.motor = place(surface, {
      name = "er-electric-motor", position = { 83.5, -18.5 },
      direction = defines.direction.north, force = rf
    }, assert_true)

    -- Check Multi-Route Swap #1 Phase 1 (Standard Workshop Assemblers -> er-small-motor)
    local sa = rigs.swap_a
    assert_true(sa.up_w.products_finished >= 2 and sa.up_s.products_finished >= 2 and sa.up_e.products_finished >= 2,
      "Multi-Route Phase 1 (Workshop): crafted er-iron-rod, er-bearing, and er-electromagnetic-coil")
    assert_true(sa.consumer.products_finished >= 1,
      string.format("Multi-Route Phase 1: downstream er-small-motor consumer produced from Route 1 (count=%d)", sa.consumer.products_finished))
    sa.count_before_swap = sa.consumer.products_finished

    -- Destroy Route 1 assemblers, flush intermediate buffer, and connect Route 2 (`er-precision-lathe`s)!
    sa.up_w.destroy({ raise_destroy = true })
    sa.up_s.destroy({ raise_destroy = true })
    sa.up_e.destroy({ raise_destroy = true })
    sa.chest.get_inventory(defines.inventory.chest).clear()
    sa.consumer.get_inventory(defines.inventory.crafter_input).clear()

    local lw = place(surface, { name = "er-precision-lathe", position = { 85.5, 7.5 }, direction = defines.direction.north }, assert_true)
    lw.set_recipe("er-lathe-iron-rod")
    lw.insert({ name = "steel-plate", count = 2 })

    -- Facing SOUTH: W/E shaft ports stay horizontal while fluid input faces SOUTH onto lube_pipe (88.5, 12.5)!
    local ls = place(surface, { name = "er-precision-lathe", position = { 88.5, 10.5 }, direction = defines.direction.south }, assert_true)
    ls.set_recipe("er-lathe-lubricated-bearing")
    ls.insert({ name = "er-steel-ball", count = 90 })
    ls.insert({ name = "steel-plate", count = 60 })

    local le = place(surface, { name = "er-precision-lathe", position = { 91.5, 7.5 }, direction = defines.direction.north }, assert_true)
    le.set_recipe("er-lathe-electromagnetic-coil")
    le.insert({ name = "steel-plate", count = 60 })
    le.insert({ name = "copper-cable", count = 200 })
    sa.up_w, sa.up_s, sa.up_e = lw, ls, le

    -- Check Shared Crusher-Screener & Multi-Route Swap #2 Phase 1 (Petroleum-Gas -> Sulfur -> Sulfuric Acid)
    assert_true(rigs.crusher.products_finished >= 2,
      string.format("Shared Process Machine: shaft-driven er-crusher-screener produced er-quartz-sand (count=%d)", rigs.crusher.products_finished))

    local sb = rigs.swap_b
    assert_true(sb.coal_stage.products_finished >= 1,
      string.format("Coal Gasification: er-distillation-stage produced er-coal-gas without crude oil (cycles=%d)", sb.coal_stage.products_finished))
    assert_true(sb.up_chem.products_finished >= 2 and sb.consumer.products_finished >= 1,
      string.format("Multi-Route Chemistry Phase 1 (Oil): downstream sulfuric-acid produced from oil-gas sulfur (cycles=%d)", sb.consumer.products_finished))
    sb.count_before_swap = sb.consumer.products_finished

    -- Swap Upstream Chemistry from Petroleum-Gas (`er-oil-gas-sulfur`) to Coal-Gas (`er-coal-gas-sulfur`) with ZERO downstream rebuild!
    sb.up_chem.destroy({ raise_destroy = true })
    sb.up_gas.set_infinity_pipe_filter({ name = "er-coal-gas", percentage = 1.0, temperature = 25, mode = "at-least" })
    sb.chest.get_inventory(defines.inventory.chest).clear()
    sb.consumer.get_inventory(defines.inventory.crafter_input).clear()
    sb.consumer.insert({ name = "coal", count = 200 })

    local up_chem2 = place(surface, { name = "chemical-plant", position = { 96.5, 18.5 }, direction = defines.direction.north }, assert_true)
    up_chem2.set_recipe("er-coal-gas-sulfur")
    local minv2 = up_chem2.get_module_inventory()
    if minv2 then minv2.insert({ name = "speed-module-3", count = 2 }) end
    sb.up_chem = up_chem2
    return false
  end

  -- Tick 840 (14s): Verify Prime-Mover Swap Research Continuation, Native Triggers, and Both Multi-Route Swaps!
  if tick == 840 then
    tlog("=== PR-1c (#24) TICK 840: Research Prime-Mover Swap, Native Practice Triggers & Zero-Rebuild Multi-Route Swaps ===")
    local rf = rigs.rf
    local done_or_advanced = rf.technologies["er-continuous-logistics"].researched
      or (rf.research_progress > (rigs.progress_at_motor_swap or 0) + 0.25)
    assert_true(done_or_advanced,
      string.format("Research Center Prime-Mover Swap: untouched labs continued on electric-motor shaft (done=%s, prog=%.4f -> %.4f)",
        tostring(rf.technologies["er-continuous-logistics"].researched), rigs.progress_at_motor_swap or 0, rf.research_progress))

    -- Verify native C++ `research_trigger` engineering-practice unlocks fired!
    local tf = rigs.tf
    for _, pair in ipairs({
      { "er-practice-thermal",  "er-card-thermal" },
      { "er-practice-material", "er-card-material" },
      { "er-practice-fluid",    "er-card-fluid" },
      { "er-practice-chemical", "er-card-chemical" },
      { "er-practice-control",  "er-card-control" },
      { "er-practice-optical",  "er-card-optical" }
    }) do
      local tname, cname = pair[1], pair[2]
      assert_true(tf.technologies[tname].researched and tf.recipes[cname].enabled,
        string.format("Native research_trigger %s fired live and unlocked %s", tname, cname))
    end

    -- Verify Multi-Route Swap #1 (Precision Lathe Route -> exact same untouched er-small-motor consumer!)
    local sa = rigs.swap_a
    assert_true(sa.consumer.valid and sa.consumer.unit_number == sa.consumer_unit,
      "Multi-Route Swap #1: downstream er-small-motor machine was never rebuilt or replaced")
    assert_true(sa.up_w.products_finished >= 1 and sa.up_s.products_finished >= 1 and sa.up_e.products_finished >= 1,
      "Multi-Route Phase 2 (Precision Lathe): crafted identical er-iron-rod, lubricated er-bearing, and coil")
    assert_true(sa.consumer.products_finished > sa.count_before_swap,
      string.format("Multi-Route Swap #1: untouched er-small-motor consumer continued crafting after lathe swap (%d -> %d)",
        sa.count_before_swap, sa.consumer.products_finished))

    -- Verify Multi-Route Swap #2 (Coal-Gas Route -> exact same untouched sulfuric-acid consumer!)
    local sb = rigs.swap_b
    assert_true(sb.consumer.valid and sb.consumer.unit_number == sb.consumer_unit,
      "Multi-Route Swap #2: downstream chemical consumer was never rebuilt or replaced")
    assert_true(sb.up_chem.products_finished >= 2 and sb.consumer.products_finished > sb.count_before_swap,
      string.format("Multi-Route Swap #2: untouched sulfuric-acid consumer continued crafting after oil->coal-gas swap (%d -> %d)",
        sb.count_before_swap, sb.consumer.products_finished))
    return false
  end

  -- Tick 1140: Also verify `er-continuous-logistics` finished 100% natively on `er_tech_prod_force`!
  if tick == 1140 then
    local rf = rigs.rf
    assert_true(rf.technologies["er-continuous-logistics"].researched and rf.recipes["transport-belt"].enabled,
      "Research Center: completed full er-continuous-logistics research and unlocked transport-belt")
    return true
  end

  return false
end

return M
