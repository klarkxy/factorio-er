-- Factorio: Megastructures — Post-DLC Compatibility Guards (Issue #25 & Issue #40)
-- Ensures `cliff-explosives` remains locally craftable and researchable on Nauvis
-- even when optional `? space-age` is loaded (which otherwise moves cliff-explosives
-- behind Vulcanus `calcite` and `metallurgic-science-pack` in base-data-updates.lua).

if mods["space-age"] then
  local ce_capsule = data.raw.capsule and data.raw.capsule["cliff-explosives"]
  if ce_capsule then
    ce_capsule.default_import_location = "nauvis"
  end

  local ce_recipe = data.raw.recipe and data.raw.recipe["cliff-explosives"]
  if ce_recipe then
    ce_recipe.ingredients = {
      { type = "item", name = "explosives", amount = 10 },
      { type = "item", name = "grenade", amount = 1 },
      { type = "item", name = "barrel", amount = 1 }
    }
    ce_recipe.surface_conditions = nil
  end

  local ce_tech = data.raw.technology and data.raw.technology["cliff-explosives"]
  if ce_tech then
    local prereqs = {}
    for _, p in ipairs({ "explosives", "concrete" }) do
      if data.raw.technology[p] then
        prereqs[#prereqs + 1] = p
      end
    end
    ce_tech.prerequisites = prereqs
    ce_tech.research_trigger = nil
    ce_tech.unit = {
      count = 200,
      time = 30,
      ingredients = {
        { "automation-science-pack", 1 },
        { "logistic-science-pack", 1 },
        { "chemical-science-pack", 1 }
      }
    }
  end
end
