-- Snapshot the actual loaded prototypes (including data-updates and optional mods).
-- This runs only in a standalone --test-scenario level, never in a player save.
local function names(set)
  local out = {}
  for key, value in pairs(set or {}) do
    out[#out+1] = type(key) == "string" and key or value
  end
  table.sort(out)
  return out
end

local function amounts(entries)
  local result = {}
  for _, part in pairs(entries or {}) do
    if not part.amount or (part.probability and part.probability ~= 1) then return nil end
    result[part.name] = (result[part.name] or 0) + part.amount
  end
  return result
end

script.on_event(defines.events.on_tick, function()
  if game.tick < 2 then return end
  local force = game.forces.player
  local data = {
    schema = 1,
    steam_j = prototypes.fluid.steam.heat_capacity * (165 - prototypes.fluid.water.default_temperature),
    mods = script.active_mods, coal_j = prototypes.item.coal.fuel_value,
    tech = {}, recipes = {}, machines = {}, hand = names(prototypes.entity.character.crafting_categories)
  }
  local pricing = game.create_force("er-price-levels")
  for name, tech in pairs(force.technologies) do
    if tech.enabled and not tech.prototype.hidden then
      local unlocked = {}
      for _, effect in ipairs(tech.prototype.effects) do
        if effect.type == "unlock-recipe" then unlocked[#unlocked+1] = effect.recipe end
      end
      table.sort(unlocked)
      local first, last = tech.prototype.level, tech.prototype.max_level
      local prices = {}
      if last > first and last < 4294967295 then
        assert(last-first < 10000, "Unexpected level count for " .. name)
        for level=first,last do
          local priced = pricing.technologies[name]
          priced.level = level
          prices[#prices+1] = priced.research_unit_count
        end
      end
      data.tech[name] = {
        level = first, max_level = last, prices = prices,
        formula = tech.prototype.research_unit_count_formula ~= nil,
        pre = names(tech.prerequisites), unlock = unlocked,
        ingredients = amounts(tech.research_unit_ingredients),
        count = tech.research_unit_count, seconds = tech.research_unit_energy / 60,
        trigger = tech.prototype.research_trigger, researched = tech.researched
      }
    end
  end
  for name, recipe in pairs(force.recipes) do
    local products = amounts(recipe.products)
    if products and (not recipe.prototype.hidden or name == "er-launch-pad-integration")
      and not name:find("%-recycling$") then
      data.recipes[name] = {
        inputs = amounts(recipe.ingredients), outputs = products, seconds = recipe.energy,
        categories = names(recipe.prototype.categories), start = recipe.enabled
      }
    end
  end
  for name, item in pairs(prototypes.item) do
    local machine = item.place_result
    if machine and machine.crafting_categories then
      data.machines[name] = {
        categories = names(machine.crafting_categories), speed = machine.get_crafting_speed(),
        watts = machine.get_max_energy_usage() * 60
      }
    end
  end
  local pad = prototypes.entity["er-launch-pad"]
  if pad then data.parts = pad.rocket_parts_required end
  helpers.write_file("industry.json", helpers.table_to_json(data), false)
  script.finish_test(true)
end)
