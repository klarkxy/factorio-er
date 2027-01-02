-- Translation of the remaining base, expansion and external research into
-- Megastructures. Runs once in data-updates, after the expansion edits and
-- after the non-catalog armor / defense technologies have been registered.
local catalog = require("prototypes.tech_catalog")
local M = {}

-- A bottle has one destination. In particular, two different ingredients never
-- turn into a single cheap mechanical card because a practice is missing.
-- Thermal logistics = steam, military = materials, production = bulk fluids.
-- Without Space Age, orbital coordination is a post-launch control application.
local PACK_CODES = {
  ["automation-science-pack"] = "M",
  ["logistic-science-pack"] = "T",
  ["military-science-pack"] = "A",
  ["chemical-science-pack"] = "H",
  ["production-science-pack"] = "F",
  ["utility-science-pack"] = "E",
  ["space-science-pack"] = "C"
}

local CARD_PRACTICE = {}
for code, practice in pairs(catalog.PRACTICE_TECH_BY_CODE) do
  CARD_PRACTICE[catalog.CARD_BY_CODE[code]] = practice
end

-- These are additions to the original bill, never replacements for an
-- expansion's packs, formula, multiplier, effects, or higher unit cost.
local REQUIREMENTS = {
  ["military"] = { after = { "er-early-defense" }, add = "T", count = 30 },
  ["military-2"] = { add = "A", count = 75, time = 20 },
  ["military-3"] = { count = 150 },
  ["military-4"] = { count = 350 },
  ["heavy-armor"] = { add = "A" },
  ["gate"] = { add = "E" },
  ["rocketry"] = { after = { "er-catalytic-chemistry" }, add = "H", count = 200, time = 30 },
  ["explosive-rocketry"] = { add = "E", count = 300 },
  ["land-mine"] = { add = "H" },
  ["stronger-explosives-1"] = { after = { "er-catalytic-chemistry" } },
  ["laser-weapons-damage-1"] = { after = { "er-prism-beam-defense" } },
  ["laser-shooting-speed-1"] = { after = { "er-prism-beam-defense" } },
  ["defender"] = { add = "E" },
  ["tank"] = { after = { "er-industrial-electronics" }, add = "E" },
  ["distractor"] = { after = { "er-industrial-electronics" }, add = "E" },
  ["night-vision-equipment"] = { after = { "er-industrial-optics" }, add = "O" },
  ["automobilism"] = { add = "A" },
  ["logistics-3"] = { after = { "er-high-speed-belts", "er-industrial-electronics" }, add = "A" },
  ["elevated-rail"] = { after = { "er-railway-transport" } },
  ["logistic-system"] = { after = { "er-field-robotics-grid" } },
  ["advanced-combinators"] = { after = { "er-industrial-electronics" }, add = "C" },
  ["belt-immunity-equipment"] = { add = "E" },

  -- Quality is an optional optimization of a complete six-discipline factory.
  -- The ground route never points back to these nodes or any planetary pack.
  ["quality-module"] = { after = { "er-launch-complex" }, add = "AE", count = 500 },
  ["quality-module-2"] = { after = { "quality-module" }, add = "AE", count = 750, time = 45 },
  ["quality-module-3"] = { after = { "quality-module-2" }, add = "AFE", count = 1500, time = 60 },
  ["epic-quality"] = { after = { "quality-module-2" }, add = "A" },
  ["legendary-quality"] = { after = { "quality-module-3" }, add = "A" }
}

for _, name in ipairs({ "speed-module", "productivity-module", "efficiency-module" }) do
  REQUIREMENTS[name] = { after = { "er-industrial-electronics" }, add = "AE", count = 75 }
  REQUIREMENTS[name .. "-2"] = { add = "AE", count = 200 }
  REQUIREMENTS[name .. "-3"] = { add = "AE", count = 500 }
end

local SERIES = {
  ["stronger-explosives"] = "H",
  ["refined-flammables"] = "F",
  ["laser-weapons-damage"] = "OE",
  ["laser-shooting-speed"] = "OE",
  ["worker-robots-speed"] = "E",
  ["worker-robots-storage"] = "E",
  ["inserter-capacity-bonus"] = "AE",
  ["mining-productivity"] = "AE",
  ["braking-force"] = "A",
  ["research-speed"] = "A"
}

local function additional_cards(name)
  local family, level = name:match("^(.*)%-(%d+)$")
  if family == "physical-projectile-damage" or family == "weapon-shooting-speed" then
    -- Hardened parts, powered feed systems, then the production-scale line.
    if level == "1" then return "A", nil end
    if level == "2" then return "A", "military-2" end
    if tonumber(level) >= 6 then return "EF", nil end
    return "E", nil
  end
  return SERIES[family], nil
end

local function has_ancestor(techs, name, ancestor, seen)
  if name == ancestor then return true end
  if seen[name] or not techs[name] then return false end
  seen[name] = true
  for _, parent in ipairs(techs[name].prerequisites or {}) do
    if has_ancestor(techs, parent, ancestor, seen) then return true end
  end
  return false
end

-- Guard only new prerequisites. Preserve other mods' original dependencies.
local function require_parent(techs, name, parent)
  if not parent or not techs[parent] or has_ancestor(techs, name, parent, {}) then return end
  if has_ancestor(techs, parent, name, {}) then
    log("[ER] Skipped cyclic technology link " .. name .. " -> " .. parent)
    return
  end
  local tech = techs[name]
  tech.prerequisites = tech.prerequisites or {}
  tech.prerequisites[#tech.prerequisites + 1] = parent
end

local function translate_bill(techs, name, planetary)
  local unit = techs[name].unit
  if not (unit and unit.ingredients) then return end
  local ingredients, by_name = {}, {}
  local function add(item, amount)
    local entry = by_name[item]
    if entry then
      entry[2] = entry[2] + amount
    else
      entry = { item, amount }
      ingredients[#ingredients + 1] = entry
      by_name[item] = entry
    end
  end

  local converted, uses_space = false, false
  for _, pair in ipairs(unit.ingredients) do
    local item = pair[1] or pair.name
    local code = not planetary[item] and PACK_CODES[item]
    if code then
      converted = true
      if item == "space-science-pack" then uses_space = true end
      item = catalog.CARD_BY_CODE[code]
    end
    add(item, pair[2] or pair.amount or 1)
  end

  local rule = REQUIREMENTS[name]
  local extra, after = additional_cards(name)
  if rule or extra or converted then
    for code in ((rule and rule.add or "") .. (extra or "")):gmatch(".") do
      local item = catalog.CARD_BY_CODE[code]
      if not by_name[item] then add(item, 1) end
    end
    unit.ingredients = ingredients
    if rule then
      if rule.count and unit.count then unit.count = math.max(rule.count, unit.count) end
      if rule.time then unit.time = math.max(rule.time, unit.time) end
      for _, parent in ipairs(rule.after or {}) do require_parent(techs, name, parent) end
    end
    require_parent(techs, name, after)
    if uses_space then require_parent(techs, name, "er-launch-complex") end
  end

  for _, pair in ipairs(ingredients) do
    local item = pair[1]
    -- Require the actual practice, not an arbitrary global stage. This also
    -- handles direct ER card users outside the catalog and DLC artillery whose
    -- original parent no longer implies access to metallurgic science.
    require_parent(techs, name, CARD_PRACTICE[item] or (planetary[item] and item))
  end
end

local function redirect_parents(techs, name, merged)
  local tech = techs[name]
  if not tech.prerequisites then return end
  local kept, replaced, seen = {}, {}, {}
  for _, old in ipairs(tech.prerequisites) do
    if merged[old] then
      replaced[#replaced + 1] = merged[old]
    elseif not seen[old] then
      seen[old] = true
      kept[#kept + 1] = old
    end
  end
  tech.prerequisites = kept
  for _, parent in ipairs(replaced) do require_parent(techs, name, parent) end
end

-- Retain capability effects (personal logistics, circuit controls, mining
-- with fluids, cliffs, etc.) and orphan recipe unlocks such as barreling.
-- An explicit owner in the catalog or a separate technology takes priority.
local function transfer_effects(source, target, owned, retired)
  target.effects = target.effects or {}
  for _, effect in ipairs(source.effects or {}) do
    local keep = true
    if effect.type == "unlock-recipe" then
      local rec = data.raw.recipe[effect.recipe]
      keep = rec and rec.enabled == false and not rec.hidden and not retired[effect.recipe] and not owned[effect.recipe]
    elseif effect.modifier == true then
      for _, existing in ipairs(target.effects) do
        if existing.type == effect.type and existing.modifier == true then keep = false break end
      end
    end
    if keep then target.effects[#target.effects + 1] = table.deepcopy(effect) end
  end
end

-- The parent of a parent can be translated later in the pass. Once the tree
-- is stable, hide redundant links introduced by this code (e.g. a module II
-- already requires industrial electronics through module I). Keep all other
-- direct links exactly where the original mod placed them.
local function trim_imported_links(techs, original)
  for name, old in pairs(original) do
    local links = techs[name].prerequisites
    if links and #links > 1 then
      local keep, direct = {}, {}
      for _, id in ipairs(old) do direct[id] = true end
      for _, parent in ipairs(links) do
        local implied = false
        if not direct[parent] then
          for _, other in ipairs(links) do
            if other ~= parent and has_ancestor(techs, other, parent, {}) then implied = true break end
          end
        end
        if not implied then keep[#keep + 1] = parent end
      end
      techs[name].prerequisites = keep
    end
  end
end

function M.apply(merged, retired, planetary_packs)
  local techs = data.raw.technology
  local planetary, owned, original = {}, {}, {}
  for _, pack in ipairs(planetary_packs) do planetary[pack] = true end

  if mods["space-age"] then
    require_parent(techs, "artillery", "er-modular-artillery")
    require_parent(techs, "personal-roboport-mk2-equipment", "er-exosuit-engineering")
  end
  if techs["military-2"] then
    local military = techs["military-2"].effects or {}
    techs["military-2"].effects = military
    military[#military + 1] = { type = "unlock-recipe", recipe = "er-brass-magazine" }
  end
  if mods.quality and techs["quality-module"] then
    local effects = techs["quality-module"].effects or {}
    techs["quality-module"].effects = effects
    effects[#effects + 1] = { type = "unlock-recipe", recipe = "er-mod-precision-metrology" }
  end

  for name, tech in pairs(techs) do
    if not merged[name] and not tech.hidden then
      if not catalog.BY_NAME[name] then original[name] = tech.prerequisites or {} end
      redirect_parents(techs, name, merged)
      local effects = {}
      for _, effect in ipairs(tech.effects or {}) do
        if name == "rocket-part-productivity" and effect.type == "change-recipe-productivity"
          and effect.recipe == "rocket-part" then
          -- Space Age's upgrade should affect the parts the player actually
          -- makes. Never give a productivity bonus to the launch itself.
          for _, recipe in ipairs({ "er-rocket-stage", "er-rocket-stage-aluminum", "er-rocket-stage-titanium" }) do
            local bonus = table.deepcopy(effect)
            bonus.recipe = recipe
            effects[#effects + 1] = bonus
          end
        elseif mods["space-age"] and name == "artillery" and effect.type == "unlock-recipe"
            and (effect.recipe == "artillery-shell" or effect.recipe == "artillery-targeting-remote") then
          -- The shared shell and targeting control already belong to ground artillery.
        elseif effect.type ~= "unlock-recipe" or not retired[effect.recipe] then
          effects[#effects + 1] = effect
          if effect.type == "unlock-recipe" then owned[effect.recipe] = true end
        end
      end
      if tech.effects then tech.effects = effects end
    end
  end

  for name, destination in pairs(merged) do
    local source = techs[name]
    if source then
      transfer_effects(source, assert(techs[destination], destination), owned, retired)
      -- Base and expansion scripts reference these prototypes by ID during loading.
      source.hidden, source.enabled, source.essential = true, false, false
      source.prerequisites, source.effects, source.research_trigger = {}, {}, nil
      source.unit = { count = 1, time = 1, ingredients = { { "er-card-mechanical", 1 } } }
    end
  end

  for name, tech in pairs(techs) do
    if not tech.hidden and not catalog.BY_NAME[name] then
      translate_bill(techs, name, planetary)
    end
  end
  trim_imported_links(techs, original)
end

return M
