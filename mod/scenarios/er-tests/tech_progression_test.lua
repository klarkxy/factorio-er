-- Point-in-time checks against loaded prototypes, not only the source catalog.
-- The scenario uses the default research price multiplier.
local catalog = require("__engineering-revolution__/prototypes/tech_catalog")
local routes = require("__engineering-revolution__/scenarios/er-tests/tech_routes")
local M = {}

local function has_effect(tech, kind, recipe)
  for _, effect in ipairs(tech.effects or {}) do
    if effect.type == kind and (not recipe or effect.recipe == recipe) then return true end
  end
  return false
end

local function needs(recipe, item)
  for _, ingredient in pairs(prototypes.recipe[recipe].ingredients) do
    if ingredient.name == item then return true end
  end
  return false
end

local function ingredients(tech)
  local out = {}
  for _, ingredient in ipairs(tech.research_unit_ingredients or {}) do
    out[ingredient.name] = ingredient.amount
  end
  return out
end

-- Validate every active prerequisite, including research outside the catalog.
local function graph(check)
  local cache, visiting, errors = {}, {}, {}
  local function ancestors(name)
    if cache[name] then return cache[name] end
    if visiting[name] then
      errors[#errors + 1] = "cycle:" .. name
      return {}
    end
    visiting[name] = true
    local set = {}
    for parent, proto in pairs(prototypes.technology[name].prerequisites or {}) do
      if proto.hidden or not proto.enabled then errors[#errors + 1] = name .. "<-" .. parent end
      set[parent] = true
      for id in pairs(ancestors(parent)) do set[id] = true end
    end
    visiting[name] = nil
    cache[name] = set
    return set
  end

  local practice = {}
  for code, id in pairs(catalog.PRACTICE_TECH_BY_CODE) do practice[catalog.CARD_BY_CODE[code]] = id end
  local inputs = {}
  for _, pack in ipairs(prototypes.entity["er-research-center"].lab_inputs) do inputs[pack] = true end

  for name, tech in pairs(prototypes.technology) do
    if not tech.hidden and tech.enabled then
      local parents = ancestors(name)
      for item in pairs(ingredients(tech)) do
        local producer = practice[item]
        if item:match("%-science%-pack$") and inputs[item] then producer = item end
        if producer and not parents[producer] then errors[#errors + 1] = name .. ":" .. item end
      end
    end
  end
  check(#errors == 0, "Every active technology has a valid DAG and research inputs in its ancestry: "
    .. table.concat(errors, ", "))
  return cache
end

local function research_budget(check, parents)
  local force = game.forces.player
  local total, seconds, aerospace = 0, 0, 0
  local expected_cards, expected_seconds = 0, 0
  local terminal = {
    ["er-aerospace-structures"] = true, ["er-rocket-propulsion"] = true, ["er-launch-complex"] = true
  }
  local invalid = {}
  for _, node in ipairs(catalog.NODES) do
    local on_path = node.name == "er-launch-complex" or parents["er-launch-complex"][node.name] == true
    if on_path ~= node.is_core then invalid[#invalid + 1] = node.name .. ":core" end
    for _, parent in ipairs(node.prerequisites) do
      if catalog.BY_NAME[parent].rank >= node.rank then invalid[#invalid + 1] = node.name .. ":rank" end
    end
    if not node.trigger and not node.is_infinite then
      local tech = force.technologies[node.name]
      local count, time = tech.research_unit_count, tech.research_unit_energy / 60
      if count ~= node.count or time ~= node.time or count <= 0 or time <= 0 then
        invalid[#invalid + 1] = node.name .. ":bill"
      end
      if on_path then
        expected_cards = expected_cards + node.count * #node.cards
        expected_seconds = expected_seconds + node.count * node.time
        seconds = seconds + count * time
        for _, cost in ipairs(tech.research_unit_ingredients) do
          total = total + count * cost.amount
          if terminal[node.name] then aerospace = aerospace + count * cost.amount end
        end
      end
    end
  end
  check(#invalid == 0, "Loaded prices, ground route and catalog ranks agree: " .. table.concat(invalid, ", "))
  check(total == expected_cards and seconds == expected_seconds and aerospace > 0 and aerospace < total,
    string.format("Ground route costs %d cards, %d standard lab-seconds, final three %d cards", total, seconds, aerospace))
  check(not parents["er-electrification"]["er-steam-engineering"]
    and not parents["er-steam-engineering"]["er-electrification"]
    and not parents["er-rocket-propulsion"]["er-aerospace-structures"]
    and not parents["er-aerospace-structures"]["er-rocket-propulsion"],
    "Dry-shaft power and steam can start independently, as can airframe and propellant")
  check(not parents["er-maritime-shipping"]["er-railway-transport"]
    and not parents["er-aviation-logistics"]["er-maritime-shipping"],
    "Shipping and aviation do not require a different freight network")
end

local function check_imports(check, parents)
  local techs = prototypes.technology
  local sa = script.active_mods["space-age"] ~= nil
  local function bill(name, count, time, cards)
    local tech = game.forces.player.technologies[name]
    local list = ingredients(tech)
    local matches = table_size(list) == #cards
    for _, item in ipairs(cards) do matches = matches and list[item] == 1 end
    check(matches and tech.research_unit_count == count and tech.research_unit_energy == time * 60,
      string.format("%s: %d x %d s with %d distinct inputs", name, count, time, #cards))
  end
  local function cards(codes, ...)
    local list = { ... }
    for _, v in ipairs(catalog.expand_cards(codes)) do list[#list + 1] = v[1] end
    return list
  end

  bill("er-continuous-logistics", 5, catalog.BY_NAME["er-continuous-logistics"].time, cards("M"))
  bill("er-mechanical-transmission", 8, catalog.BY_NAME["er-mechanical-transmission"].time, cards("M"))
  check(needs("splitter", "iron-gear-wheel") and not needs("splitter", "electronic-circuit"),
    "A hand-built splitter only needs materials available with the first belts")
  check(has_effect(techs["military-2"], "unlock-recipe", "er-brass-magazine")
    and not has_effect(techs["er-alloy-smelting"], "unlock-recipe", "er-brass-magazine")
    and parents["er-ammunition-rolling"]["military-2"],
    "Brass and rolled AP rounds both follow military research")
  bill("military", 30, 15, cards("MT"))
  bill("military-2", 75, 20, cards("MTA"))
  bill("military-3", 150, 30, cards("MTAH"))
  bill("military-4", 350, 45, cards("MTAHE"))
  bill("rocketry", 200, 30, cards("MTAH"))
  bill("physical-projectile-damage-1", 100, 30, cards("MA"))
  bill("weapon-shooting-speed-2", 200, 30, cards("MTA"))
  bill("research-speed-1", 100, 30, cards("MTA"))
  check(parents.rocketry["military-2"] and parents.rocketry["er-catalytic-chemistry"]
    and parents["laser-weapons-damage-1"]["er-prism-beam-defense"]
    and parents["refined-flammables-1"]["er-thermal-fluid-defense"]
    and parents["physical-projectile-damage-7"]["er-launch-complex"],
    "Weapon upgrades follow the working weapon and post-launch research follows launch engineering")

  local quality = script.active_mods.quality ~= nil
  check((techs["quality-module"] ~= nil) == quality, "Quality branch follows the optional dependency")
  if quality then
    bill("quality-module", 500, 30, cards("MTAE"))
    bill("quality-module-2", 750, 45, sa and cards("MTAHE", "space-science-pack") or cards("MTAHE"))
    bill("quality-module-3", sa and 2000 or 1500, 60, sa
      and cards("MATFHE", "space-science-pack", "electromagnetic-science-pack") or cards("MATFHE"))
    local previous = "er-industrial-modules"
    for _, name in ipairs({ "quality-module", "quality-module-2", "quality-module-3" }) do
      local owners = {}
      for id, tech in pairs(techs) do
        if not tech.hidden and has_effect(tech, "unlock-recipe", name) then owners[#owners + 1] = id end
      end
      check(not prototypes.recipe[name].enabled and #owners == 1 and owners[1] == name
        and parents[name]["er-launch-complex"] and parents[name][previous] and not parents["er-launch-complex"][name],
        name .. " has one owner, requires the previous step and stays optional after launch technology")
      previous = name
    end
    check(has_effect(techs["quality-module"], "unlock-quality")
      and parents["epic-quality"]["quality-module-2"] and parents["legendary-quality"]["quality-module-3"]
      and parents["legendary-quality"]["epic-quality"], "Quality tiers retain their actual quality effects and ordering")
    for _, name in ipairs({ "quality-module-2", "quality-module-3", "epic-quality", "legendary-quality" }) do
      check(parents[name]["er-launch-complex"] and not techs[name].prerequisites["er-launch-complex"],
        name .. " inherits launch research through the quality branch")
    end
  end
  if sa then
    check(parents["artillery"]["metallurgic-science-pack"]
      and parents["personal-roboport-mk2-equipment"]["electromagnetic-science-pack"]
      and has_effect(techs.artillery, "unlock-recipe", "artillery-wagon")
      and not has_effect(techs["er-modular-artillery"], "unlock-recipe", "artillery-wagon")
      and not has_effect(techs["er-exosuit-engineering"], "unlock-recipe", "personal-roboport-mk2-equipment"),
      "Planets unlock their own tungsten wagon and superconducting roboport")
    check(parents["quality-module-3"]["electromagnetic-plant"] and needs("quality-module-3", "superconductor")
      and parents["epic-quality"]["agricultural-science-pack"]
      and parents["legendary-quality"]["cryogenic-science-pack"]
      and parents["artillery-shell-damage-1"]["metallurgic-science-pack"],
      "Space Age retains planetary manufacturing and science dependencies")
    check(needs("heating-tower", "er-heat-pipe") and needs("heating-tower", "er-heat-boiler")
      and needs("biolab", "er-research-center"), "DLC factories no longer need retired buildings")
    local bonus = techs["rocket-part-productivity"]
    check(has_effect(bonus, "change-recipe-productivity", "er-rocket-stage")
      and has_effect(bonus, "change-recipe-productivity", "er-rocket-stage-aluminum")
      and has_effect(bonus, "change-recipe-productivity", "er-rocket-stage-titanium")
      and not has_effect(bonus, "change-recipe-productivity", "rocket-part"),
      "Space Age rocket productivity targets all three stage routes, not the hidden silo recipe")
  end
end

local function module_paths(check, parents)
  local techs = prototypes.technology
  for _, name in ipairs({ "speed-module", "efficiency-module", "productivity-module" }) do
    check(has_effect(techs[name], "unlock-recipe", name) and not prototypes.recipe[name].enabled
      and parents[name]["er-industrial-modules"] and parents[name]["er-industrial-electronics"]
      and not parents[name]["er-launch-complex"] and not parents[name]["quality-module"]
      and parents[name .. "-2"][name] and parents[name .. "-3"][name .. "-2"],
      name .. " and its upgrades retain a working, Quality-independent chain")
  end
  if not script.active_mods.quality then return end
  local positive, leaks = {}, {}
  for id, proto in pairs(prototypes.item) do
    if proto.type == "module" and (proto.module_effects.quality or 0) > 0 then positive[id] = true end
  end
  -- A recycler may return a lower-quality module only when fed an existing
  -- quality module. Test every other source, not just the four familiar IDs.
  for id, recipe in pairs(prototypes.recipe) do
    local yields, consumes = false, false
    for _, item in pairs(recipe.products) do if positive[item.name] then yields = true end end
    if yields then
      for _, item in pairs(recipe.ingredients) do if positive[item.name] then consumes = true end end
      if not consumes then
        if recipe.enabled then leaks[#leaks + 1] = "start:" .. id end
        for owner, ancestor in pairs(parents) do
          if owner ~= "quality-module" and not ancestor["quality-module"]
            and has_effect(techs[owner], "unlock-recipe", id) then leaks[#leaks + 1] = owner .. ":" .. id end
        end
      end
    end
  end
  check(positive["er-mod-precision-metrology"] and #leaks == 0,
    "No early production route to a positive quality bonus: " .. table.concat(leaks, ", "))
end

-- Exercise actual force unlocks separately from the recipe closure. Grant the
-- prerequisites in graph order. No packs are simulated by this check.
local function force_unlocks(check)
  local force = game.create_force("er_tech_unlocks")
  local function learn(name)
    local tech = force.technologies[name]
    if tech.researched then return end
    for parent in pairs(tech.prerequisites) do learn(parent) end
    tech.researched = true
  end
  local function enabled(name) return force.recipes[name].enabled end
  local quality = script.active_mods.quality ~= nil
  learn("er-industrial-modules")
  check(enabled("er-mod-high-speed-bearing") and enabled("er-mod-precision-metrology") == (not quality),
    "Industrial research enables metrology only in the non-Quality game")
  learn("er-industrial-electronics")
  for _, name in ipairs({ "speed-module", "efficiency-module", "productivity-module" }) do
    local locked = not enabled(name)
    learn(name)
    check(locked and enabled(name) and not force.technologies["er-launch-complex"].researched,
      name .. " unlocks with its own research before launch")
  end
  if not quality then return end
  learn("er-launch-complex")
  check(not enabled("quality-module") and not enabled("er-mod-precision-metrology")
    and not force.is_quality_unlocked(prototypes.quality.uncommon),
    "Even a launch-ready factory has no implicit quality uplift")
  learn("quality-module")
  check(enabled("quality-module") and enabled("er-mod-precision-metrology")
    and force.is_quality_unlocked(prototypes.quality.uncommon) and force.is_quality_unlocked(prototypes.quality.rare)
    and not enabled("quality-module-2"), "First quality research enables both introductory modules and two grades")
  learn("quality-module-2")
  check(enabled("quality-module-2") and not enabled("quality-module-3"), "Quality II cannot grant Quality III")
  learn("quality-module-3")
  check(enabled("quality-module-3") and not force.is_quality_unlocked(prototypes.quality.legendary),
    "Quality III is usable before optional legendary research")
  learn("legendary-quality")
  check(force.is_quality_unlocked(prototypes.quality.legendary), "Legendary quality can still be unlocked")
end

function M.run(check)
  local parents = graph(check)
  research_budget(check, parents)
  check_imports(check, parents)
  module_paths(check, parents)
  force_unlocks(check)
  local techs = prototypes.technology
  for _, name in ipairs({ "er-basic-smelter", "er-firebox" }) do
    local recipe = prototypes.recipe[name]
    check(recipe.enabled and routes.handcraftable(recipe) and #recipe.ingredients == 1
      and recipe.ingredients[1].name == "stone" and recipe.ingredients[1].amount == 5
      and not has_effect(techs["er-practice-thermal"], "unlock-recipe", name),
      "Cold restart: handcraft " .. name .. " with five stone before iron or research")
  end
  check(has_effect(techs["er-alloy-smelting"], "unlock-recipe", "steel-chest")
    and has_effect(techs["er-fluid-handling"], "unlock-recipe", "water-barrel")
    and has_effect(techs["er-fluid-handling"], "unlock-recipe", "empty-water-barrel"),
    "Imported steel storage and filling / emptying barrels both work")
  check(has_effect(techs["er-oni-automation"], "unlock-circuit-network")
    and has_effect(techs["er-field-robotics-grid"], "character-logistic-requests")
    and has_effect(techs["er-field-robotics-grid"], "unlock-logistic-network")
    and has_effect(techs["er-industrial-electronics"], "bulk-inserter-capacity-bonus")
    and has_effect(techs["er-catalytic-chemistry"], "cliff-deconstruction-enabled")
    and has_effect(techs["er-catalytic-chemistry"], "mining-with-fluid"),
    "Consolidation retains native force capabilities")
  local inactive = {}
  for id, tech in pairs(techs) do
    if id:sub(1, 3) == "er-" and (tech.hidden or not tech.enabled) then inactive[#inactive + 1] = id end
  end
  check(#inactive == 0, "All ER research nodes are playable. Inactive IDs: " .. table.concat(inactive, ", "))
  routes.run(check, parents)
end

return M
