-- Factorio: Megastructures — Post-DLC (`? quality`, `? elevated-rails`, `? space-age`) Tech & Recipe Reconciliation
-- Runs after optional DLC `data-updates.lua` scripts (`space-age/base-data-updates.lua`, `quality`, `recycler`)
-- so any vanilla prerequisites, science-pack ingredients, or `cliff-explosives` gates overwritten by DLCs
-- are cleanly reconciled back into the 100% cycle-free 8-card cross-disciplinary DAG (#24, #25, #40).

if mods["space-age"] then
  -- Keep `cliff-explosives` locally craftable on Nauvis under `er-catalytic-chemistry` (#25, #40)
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
    ce_tech.research_trigger = nil
  end
end

local overhaul = require("prototypes.vanilla_overhaul")
overhaul.apply()
