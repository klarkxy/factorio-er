-- Follow only the prerequisites of the ground trial. Unlike a topological
-- sort this must produce the packs, build a compatible machine and pay every
-- ingredient, including fluids used only after the recipe switch.
local M = {}
local target = "er-ground-joint-trial"

local function ancestors(name, seen)
  if seen[name] then return end
  local tech = prototypes.technology[name]
  seen[name] = tech
  for parent in pairs(tech.prerequisites) do ancestors(parent, seen) end
end

local function available(list, stock)
  for _, spec in pairs(list or {}) do
    if not stock[spec.name] then return false end
  end
  return true
end

local function has_category(recipe, recipes)
  for key, value in pairs(recipe.categories) do
    local name = type(key) == "string" and key or type(value) == "string" and value or value.name
    if recipes[name] then return true end
  end
  return false
end

local function triggered(t, stock)
  if not t then return true end
  if t.type == "craft-item" then return stock[t.item.name] end
  if t.type == "build-entity" then return stock[t.entity.name] end
  if t.type == "mine-entity" then
    for _, name in pairs(t.entities) do if stock[name] then return true end end
  end
  return false
end

function M.run(check)
  local main, done, enabled, made, categories = {}, {}, {}, {}, {}
  ancestors(target, main)
  check(table_size(main) == 22, "The stock ground route has 22 technologies including triggers")
  for _, id in ipairs({
    "military", "production-science-pack", "utility-science-pack", "rocket-silo",
    "er-cryogenics", "er-industrial-optics", "er-continuous-metallurgy",
    "er-reflux-chemistry", "er-industrial-ventilation", "er-work-suit",
    "er-oni-automation", "er-sequence-control"
  }) do check(not main[id], id .. " is an optional branch") end
  local stock = {
    character = true, wood = true, coal = true, stone = true,
    ["iron-ore"] = true, ["copper-ore"] = true
  }
  for name, recipe in pairs(prototypes.recipe) do
    if recipe.enabled and not name:match("%-recycling$") then enabled[name] = true end
  end
  for _ = 1, 80 do
    local moved = false
    if stock["offshore-pump"] then stock.water = true end
    if stock["er-heat-boiler"] and stock.water and stock["er-combustion-chamber"] then stock.steam = true end
    if stock.pumpjack and stock["er-generator"] then stock["crude-oil"] = true end
    for item in pairs(stock) do
      local entity = prototypes.entity[item]
      if entity and entity.crafting_categories then
        for cat in pairs(entity.crafting_categories) do categories[cat] = true end
      end
    end
    for name in pairs(enabled) do
      local r = prototypes.recipe[name]
      if not made[name] and available(r.ingredients, stock) and has_category(r, categories) then
        made[name], moved = true, true
        for _, product in pairs(r.products) do stock[product.name] = true end
      end
    end
    for name, tech in pairs(main) do
      if not done[name] and available(tech.prerequisites, done)
        and (tech.research_trigger or stock.lab)
        and available(tech.research_unit_ingredients, stock)
        and triggered(tech.research_trigger, stock) then
        done[name], moved = true, true
        for _, effect in ipairs(tech.effects) do
          if effect.type == "unlock-recipe" then enabled[effect.recipe] = true end
        end
      end
    end
    if not moved then break end
  end
  local missing = {}
  for name in pairs(main) do if not done[name] then missing[#missing+1] = name end end
  check(#missing == 0, "Stock route is self-sufficient. Unreachable: " .. table.concat(missing, ", "))
  for _, name in ipairs({"er-engineering-data", "er-high-energy-matrix", "er-thermal-coolant",
                        "er-joint-trial-hub", "steam", "processing-unit"}) do
    check(stock[name], "Required deliverable available without side research: " .. name)
  end
  for phase = 1, 3 do
    check(made["er-joint-trial-t1-p" .. phase], "Trial phase " .. phase .. " has every item, fluid and compatible machine")
  end
end

return M
