-- Follow only the prerequisites of the [CORE] ground rocket victory (`er-launch-complex`).
-- Unlike a topological sort, this must produce every required discipline card, build a
-- compatible machine, satisfy every native research_trigger, and pay every ingredient —
-- verified BOTH with crude oil AND on an oil-free coal-gasification seed!

local M = {}
local target = "er-launch-complex"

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

local function proto_name(v)
  return type(v) == "string" and v or (v and v.name)
end

local function triggered(t, stock)
  if not t then return true end
  if t.type == "craft-item" then return stock[proto_name(t.item)] end
  if t.type == "craft-fluid" then return stock[proto_name(t.fluid)] end
  if t.type == "build-entity" then return stock[proto_name(t.entity)] end
  if t.type == "mine-entity" then
    for _, ent in pairs(t.entities or {}) do
      if stock[proto_name(ent)] then return true end
    end
  end
  return false
end

local function simulate_core(check, allow_crude_oil, label)
  local main, done, enabled, made, categories = {}, {}, {}, {}, {}
  ancestors(target, main)

  local stock = {
    character = true, wood = true, coal = true, stone = true,
    ["iron-ore"] = true, ["copper-ore"] = true
  }
  if remote.interfaces["engineering_revolution"] and remote.interfaces["engineering_revolution"]["get_opening_loadout_spec"] then
    local spec = remote.call("engineering_revolution", "get_opening_loadout_spec")
    for item_name, count in pairs((spec and spec.created_items) or {}) do
      if (count or 0) > 0 then stock[item_name] = true end
    end
  end
  for name, recipe in pairs(prototypes.recipe) do
    if recipe.enabled and not recipe.hidden and not name:match("%-recycling$") then
      enabled[name] = true
    end
  end

  for _ = 1, 100 do
    local moved = false
    if stock["offshore-pump"] then stock.water = true end
    local has_heat_source = stock["er-firebox"] or stock["er-combustion-chamber"]
    if stock["er-heat-boiler"] and stock.water and has_heat_source then stock.steam = true end
    if allow_crude_oil and stock.pumpjack and stock["er-generator"] then stock["crude-oil"] = true end

    for item in pairs(stock) do
      local entity = prototypes.entity[item]
      if entity and entity.crafting_categories then
        for cat in pairs(entity.crafting_categories) do categories[cat] = true end
      end
    end
    for name in pairs(enabled) do
      local r = prototypes.recipe[name]
      if r and not r.hidden and not made[name] and available(r.ingredients, stock) and has_category(r, categories) then
        made[name], moved = true, true
        for _, product in pairs(r.products) do stock[product.name] = true end
      end
    end
    for name, tech in pairs(main) do
      if not done[name] and available(tech.prerequisites, done)
        and (tech.research_trigger or stock["er-research-center"])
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
  for name in pairs(main) do if not done[name] then missing[#missing + 1] = name end end
  check(#missing == 0, label .. " [CORE] route is 100% self-sufficient. Unreachable: " .. table.concat(missing, ", "))

  local required_deliverables = {
    "er-research-center", "er-card-mechanical", "er-card-thermal", "er-card-material",
    "er-card-fluid", "er-card-chemical", "er-card-electrical",
    "steam", "lubricant", "low-density-structure", "rocket-fuel", "processing-unit",
    "er-rocket-assembly-bay", "er-propellant-umbilical", "er-launch-control-station", "er-launch-pad",
    "er-rocket-stage", "er-conditioned-propellant", "er-orbital-payload"
  }
  if script.active_mods and script.active_mods["space-age"] then
    required_deliverables[#required_deliverables + 1] = "space-platform-starter-pack"
  end
  for _, name in ipairs(required_deliverables) do
    check(stock[name], label .. " required rocket-victory deliverable available without side research: " .. name)
  end
  check(not stock["er-card-optical"] and not stock["er-card-control"],
    label .. " [CORE] victory never crafts er-card-optical or er-card-control")
end

function M.run(check)
  local main = {}
  ancestors(target, main)
  check(table_size(main) == 22, "The [CORE] rocket-victory route has exact 22 technologies including triggers")
  for _, id in ipairs({
    "er-practice-control", "er-oni-automation", "er-sequence-control",
    "er-optical-glassmaking", "er-practice-optical", "er-industrial-optics",
    "er-continuous-metallurgy", "er-cryogenic-engineering", "er-superconductivity",
    "er-vacuum-metallurgy", "er-semiconductor-lithography", "er-fine-polymer-chemistry",
    "er-industrial-biotech", "er-particle-acceleration", "er-nuclear-fusion",
    "er-work-suit"
  }) do
    check(not main[id], id .. " is strictly an optional parallel branch outside [CORE]")
  end
  simulate_core(check, true, "Standard")
end

function M.run_oil_free(check)
  simulate_core(check, false, "Oil-Free Coal-Gasification")
end

return M
