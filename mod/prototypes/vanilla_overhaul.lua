-- Factorio: Megastructures — Vanilla Prototype, Recipe & Technology Tree Overhaul (#24, #40)
-- Hard Contract (`master_design_spec.md` §1.4):
--   1. NEVER set `data.raw[type][name] = nil` on any vanilla prototype (`? quality` & `? space-age` index them!).
--   2. Safely disable & hide superseded MK1/2/3 clone tiers, burner miner/furnaces, vanilla lab, and beacon
--      (`enabled = false`, `hidden = true`, `hidden_in_factoriopedia = true`, `uses_beacon_effects = false`).
--   3. Keep a route to each discipline, active recipe and capability. Reconcile
--      the final bills in data-updates, when other mods' inputs are known.

local catalog = require("prototypes.tech_catalog")

local M = {}

-- Superseded MK1/2/3 clones, burner starters, lab, and aura beacons (`master_design_spec.md` §1.4)
M.SUPERSEDED_VANILLA_ENTITIES = {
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
  "heat-pipe",
  "artillery-turret"
}

M.VANILLA_BASE_SCIENCE_PACKS = {
  "automation-science-pack",
  "logistic-science-pack",
  "chemical-science-pack",
  "military-science-pack",
  "production-science-pack",
  "utility-science-pack",
  "space-science-pack"
}

M.SPACE_AGE_PLANETARY_PACKS = {
  "space-science-pack",
  "metallurgic-science-pack",
  "agricultural-science-pack",
  "electromagnetic-science-pack",
  "cryogenic-science-pack",
  "promethium-science-pack"
}

-- Vanilla technologies consolidated into FM's 59-node cross-disciplinary DAG
M.CONSOLIDATED_VANILLA_TECHS = {
  ["automation-science-pack"]      = "er-continuous-logistics",
  ["logistic-science-pack"]        = "er-continuous-logistics",
  ["chemical-science-pack"]        = "er-catalytic-chemistry",
  ["military-science-pack"]        = "military-2",
  ["production-science-pack"]      = "er-continuous-metallurgy",
  ["utility-science-pack"]         = "er-industrial-electronics",
  ["steam-power"]                  = "er-steam-engineering",
  ["repair-pack"]                  = "er-continuous-logistics",
  ["automation"]                   = "er-continuous-logistics",
  ["automation-2"]                 = "er-precision-machining",
  ["automation-3"]                 = "er-industrial-electronics",
  ["logistics"]                    = "er-continuous-logistics",
  ["logistics-2"]                  = "er-high-speed-belts",
  ["steel-processing"]             = "er-alloy-smelting",
  ["advanced-material-processing"] = "er-alloy-smelting",
  ["advanced-material-processing-2"] = "er-continuous-metallurgy",
  ["electronics"]                  = "er-electrification",
  ["fast-inserter"]                = "er-electric-distribution",
  ["bulk-inserter"]                = "er-industrial-electronics",
  ["electric-energy-distribution-1"] = "er-electric-distribution",
  ["electric-energy-distribution-2"] = "er-industrial-electronics",
  ["electric-energy-accumulators"] = "er-electrochemistry",
  ["solar-energy"]                 = "er-electric-distribution",
  ["electric-mining-drill"]        = "er-electric-distribution",
  ["engine"]                       = "er-alloy-smelting",
  ["electric-engine"]              = "er-industrial-electronics",
  ["fluid-handling"]               = "er-fluid-handling",
  ["concrete"]                     = "er-fluid-handling",
  ["oil-gathering"]                = "er-distillation-processing",
  ["flammables"]                   = "er-distillation-processing",
  ["oil-processing"]               = "er-distillation-processing",
  ["advanced-oil-processing"]      = "er-distillation-processing",
  ["sulfur-processing"]            = "er-practice-chemical",
  ["plastics"]                     = "er-catalytic-chemistry",
  ["lubricant"]                    = "er-catalytic-chemistry",
  ["explosives"]                   = "er-catalytic-chemistry",
  ["cliff-explosives"]             = "er-catalytic-chemistry",
  ["landfill"]                     = "er-mechanical-transmission",
  ["battery"]                      = "er-electrochemistry",
  ["advanced-circuit"]             = "er-industrial-electronics",
  ["processing-unit"]              = "er-industrial-electronics",
  ["circuit-network"]              = "er-oni-automation",
  ["lamp"]                         = "er-oni-automation",
  ["radar"]                        = "er-electrification",
  ["laser"]                        = "er-industrial-optics",
  ["railway"]                      = "er-railway-transport",
  ["automated-rail-transportation"] = "er-railway-transport",
  ["rail-signals"]                 = "er-railway-transport",
  ["stone-wall"]                   = "er-early-defense",
  ["gun-turret"]                   = "er-early-defense",
  ["flamethrower"]                 = "er-thermal-fluid-defense",
  ["laser-turret"]                 = "er-prism-beam-defense",
  ["artillery"]                    = "er-modular-artillery",
  ["modules"]                      = "er-industrial-modules",
  ["effect-transmission"]          = "er-industrial-modules",
  ["robotics"]                     = "er-field-robotics-grid",
  ["construction-robotics"]        = "er-field-robotics-grid",
  ["logistic-robotics"]            = "er-field-robotics-grid",
  ["modular-armor"]                = "er-field-robotics-grid",
  ["solar-panel-equipment"]        = "er-field-robotics-grid",
  ["battery-equipment"]            = "er-field-robotics-grid",
  ["personal-roboport-equipment"]  = "er-field-robotics-grid",
  ["exoskeleton-equipment"]        = "er-field-robotics-grid",
  ["energy-shield-equipment"]      = "er-field-robotics-grid",
  ["power-armor"]                  = "er-exosuit-engineering",
  ["battery-mk2-equipment"]        = "er-exosuit-engineering",
  ["personal-roboport-mk2-equipment"] = "er-exosuit-engineering",
  ["energy-shield-mk2-equipment"]  = "er-exosuit-engineering",
  ["low-density-structure"]        = "er-aerospace-structures",
  ["rocket-fuel"]                  = "er-rocket-propulsion",
  ["rocket-silo"]                  = "er-launch-complex",
  ["uranium-mining"]               = "er-catalytic-chemistry",
  ["uranium-processing"]           = "er-nuclear-fission",
  ["nuclear-power"]                = "er-nuclear-fission",
  ["nuclear-fuel-reprocessing"]    = "er-nuclear-fission"
}

local function find_item_like(name)
  for _, ptype in ipairs({ "item", "tool", "module", "armor", "ammo", "capsule", "gun", "item-with-entity-data", "rail-planner" }) do
    local bucket = data.raw[ptype]
    if bucket and bucket[name] then
      return bucket[name]
    end
  end
  return nil
end

local function hide_recipe_and_item(name, hide_item)
  local rec = data.raw.recipe and data.raw.recipe[name]
  if rec then
    rec.enabled = false
    rec.hidden = true
    rec.hidden_in_factoriopedia = true
    rec.auto_recycle = false
  end
  if hide_item then
    local it = find_item_like(name)
    if it then
      it.hidden = true
      it.hidden_in_factoriopedia = true
    end
  end
end

local function research_inputs(is_sa)
  local labs = data.raw.lab or {}
  local center = labs["er-research-center"]
  if not center then return end

  local replaced, cards, seen = {}, {}, {}
  for _, name in ipairs(M.VANILLA_BASE_SCIENCE_PACKS) do replaced[name] = true end
  if is_sa then replaced["space-science-pack"] = nil end
  for _, pair in ipairs(catalog.expand_cards("MTAFHEOC")) do cards[#cards + 1] = pair[1] end

  -- A mod may have extended the vanilla lab or the research center. Keep its
  -- own tools, even in a bill with both a new pack and a retired bottle.
  local inputs = {}
  local function include(name)
    if not replaced[name] and not seen[name] then
      inputs[#inputs + 1] = name
      seen[name] = true
    end
  end
  for _, name in ipairs(cards) do include(name) end
  if is_sa then
    for _, name in ipairs(M.SPACE_AGE_PLANETARY_PACKS) do
      if (data.raw.tool and data.raw.tool[name]) or (data.raw.item and data.raw.item[name]) then include(name) end
    end
  end
  for _, name in ipairs(center.inputs or {}) do include(name) end
  for _, name in ipairs(labs.lab and labs.lab.inputs or {}) do include(name) end
  center.inputs = inputs

  for _, lab in pairs(labs) do
    if lab ~= center and lab.inputs then
      local accepts, needs_cards = {}, false
      for _, name in ipairs(lab.inputs) do
        accepts[name] = true
        if replaced[name] then needs_cards = true end
      end
      if needs_cards then
        lab.inputs = table.deepcopy(lab.inputs)
        for _, card in ipairs(cards) do
          if not accepts[card] then lab.inputs[#lab.inputs + 1] = card end
        end
      end
    end
  end
  if labs.lab then labs.lab.energy_source = { type = "void" } end
end

local function configure_prototypes()
  local is_sa = mods and mods["space-age"] ~= nil

  -- 1. Support native local effects on base furnaces and disable beacon effects.
  local FURNACE_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }
  for _, fname in ipairs({ "stone-furnace", "steel-furnace" }) do
    local furnace = data.raw.furnace and data.raw.furnace[fname]
    if furnace then
      furnace.allowed_effects = FURNACE_EFFECTS
      furnace.effect_receiver = {
        uses_local_effects = true,
        uses_module_effects = true,
        uses_beacon_effects = false,
        uses_surface_effects = true,
        speed_limits = { low = -0.98, high = 100 }
      }
    end
  end

  for _, bucket_name in ipairs({ "assembling-machine", "furnace", "mining-drill", "lab", "rocket-silo" }) do
    local bucket = data.raw[bucket_name]
    if bucket then
      for _, proto in pairs(bucket) do
        if proto.effect_receiver then
          proto.effect_receiver.uses_beacon_effects = false
        else
          proto.effect_receiver = {
            uses_local_effects = true,
            uses_module_effects = true,
            uses_beacon_effects = false,
            uses_surface_effects = true
          }
        end
      end
    end
  end

  -- 2. Preserve compatible lab inputs while replacing vanilla science.
  research_inputs(is_sa)

  -- 3. Safely hide superseded vanilla MK1/2/3 clones, burner starters, lab, and beacon (NEVER `= nil`!)
  local hidden_recipes = {}
  local hidden_entities = {}
  for _, ename in ipairs(M.SUPERSEDED_VANILLA_ENTITIES) do
    hide_recipe_and_item(ename, true)
    hidden_recipes[ename] = true
    hidden_entities[ename] = true
  end

  -- Clear `next_upgrade` links targeting hidden superseded entities (Factorio 2.1 C++ requirement)
  for _, bucket in pairs(data.raw) do
    if type(bucket) == "table" then
      for ename, proto in pairs(bucket) do
        if type(proto) == "table" and proto.next_upgrade then
          if hidden_entities[ename] or hidden_entities[proto.next_upgrade] then
            proto.next_upgrade = nil
          end
        end
      end
    end
  end

  for _, pname in ipairs(M.VANILLA_BASE_SCIENCE_PACKS) do
    if not (is_sa and pname == "space-science-pack") then
      hide_recipe_and_item(pname, true)
      hidden_recipes[pname] = true
    end
  end

  -- Replace monolithic vanilla `rocket-silo` / `rocket-part` / `satellite` with the 4-building
  -- Modular Launch Complex (`er-launch-pad` + `er-rocket-assembly-bay` + `er-propellant-umbilical`
  -- + `er-launch-control-station`), while preserving prototypes in `data.raw` for DLCs (#38, #40).
  hide_recipe_and_item("rocket-silo", true)
  hidden_recipes["rocket-silo"] = true
  hidden_entities["rocket-silo"] = true
  hide_recipe_and_item("rocket-part", false)
  hidden_recipes["rocket-part"] = true
  if not is_sa then
    hide_recipe_and_item("satellite", true)
    hidden_recipes["satellite"] = true
  end

  -- Space Age recipe ingredient swaps so SA entities don't demand retired labs, boilers or heat pipes
  if is_sa and data.raw.recipe then
    local biolab_rec = data.raw.recipe["biolab"]
    if biolab_rec and biolab_rec.ingredients then
      for _, ing in ipairs(biolab_rec.ingredients) do
        if ing.name == "lab" then ing.name = "er-research-center" end
      end
    end
    local htower_rec = data.raw.recipe["heating-tower"]
    if htower_rec and htower_rec.ingredients then
      for _, ing in ipairs(htower_rec.ingredients) do
        if ing.name == "boiler" then ing.name = "er-heat-boiler" end
        if ing.name == "heat-pipe" then ing.name = "er-heat-pipe" end
      end
    end
  end

  -- 4. Configure starting vs tech-gated vanilla recipes (`transport-belt` & `electronic-circuit` gated!)
  local STARTING_ENABLED = {
    "iron-plate", "copper-plate", "stone-brick",
    "iron-gear-wheel", "copper-cable", "pipe", "iron-stick",
    "wooden-chest", "iron-chest", "repair-pack",
    "pistol", "firearm-magazine", "light-armor"
  }
  for _, rname in ipairs(STARTING_ENABLED) do
    local rec = data.raw.recipe and data.raw.recipe[rname]
    if rec and not hidden_recipes[rname] then
      rec.enabled = true
    end
  end

  local TECH_GATED_RECIPES = {
    "transport-belt", "underground-belt", "splitter",
    "inserter", "long-handed-inserter", "fast-inserter", "bulk-inserter",
    "offshore-pump", "pipe-to-ground", "pumpjack",
    "small-electric-pole", "medium-electric-pole", "big-electric-pole", "substation",
    "electronic-circuit", "advanced-circuit", "processing-unit",
    "steel-plate"
  }
  for _, rname in ipairs(TECH_GATED_RECIPES) do
    local rec = data.raw.recipe and data.raw.recipe[rname]
    if rec then
      rec.enabled = false
    end
  end

  -- The first splitter distributes ore before the factory has electronics.
  -- Change only its circuit input, including on the initial recycling pass.
  local splitter = data.raw.recipe.splitter
  for _, ingredient in ipairs(splitter and splitter.ingredients or {}) do
    if ingredient.name == "electronic-circuit" then
      ingredient.name, ingredient.amount = "iron-gear-wheel", 2
    end
  end

  -- Make belts, underground belts, and splitters strictly unpowered (`0 W`, no mechanical or electric draw)
  for _, belt_bucket in ipairs({ "transport-belt", "underground-belt", "splitter" }) do
    for _, bproto in pairs(data.raw[belt_bucket] or {}) do
      bproto.energy_source = nil
      bproto.heating_energy = nil
    end
  end

  return hidden_recipes
end

function M.apply()
  local retired = configure_prototypes()
  -- Pick up recipes registered later in data.lua without discarding effects
  -- supplied by another mod or reviving retired recipes.
  for _, node in ipairs(catalog.NODES) do
    local tech = data.raw.technology[node.name]
    local known = {}
    for _, effect in ipairs(tech.effects or {}) do
      if effect.type == "unlock-recipe" then known[effect.recipe] = true end
    end
    for _, recipe in ipairs(node.recipes or {}) do
      local proto = data.raw.recipe[recipe]
      if proto and not proto.hidden and not known[recipe] then
        tech.effects = tech.effects or {}
        known[recipe] = true
        tech.effects[#tech.effects + 1] = { type = "unlock-recipe", recipe = recipe }
      end
    end
  end

  local is_sa = mods["space-age"] ~= nil
  local merged = table.deepcopy(M.CONSOLIDATED_VANILLA_TECHS)
  if is_sa then
    merged.artillery = nil
    merged["personal-roboport-mk2-equipment"] = nil
  else
    merged["space-science-pack"] = "er-launch-complex"
  end
  require("prototypes.tech_progression").apply(merged, retired, is_sa and M.SPACE_AGE_PLANETARY_PACKS or {})
  require("prototypes.technology_links").apply(merged)
end

-- Hide superseded production before recycler generates recipes, but retain
-- native technologies until the explicit apply() from data-updates.lua.
configure_prototypes()

return M
