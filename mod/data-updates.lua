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

  -- Propagate Space Age space-platform launch & heating properties onto `er-launch-pad` (#38, #40)
  local base_silo = data.raw["rocket-silo"] and data.raw["rocket-silo"]["rocket-silo"]
  local er_pad = data.raw["rocket-silo"] and data.raw["rocket-silo"]["er-launch-pad"]
  if base_silo and er_pad then
    er_pad.launch_to_space_platforms = base_silo.launch_to_space_platforms
    er_pad.to_be_inserted_to_rocket_inventory_size = base_silo.to_be_inserted_to_rocket_inventory_size
    er_pad.logistic_trash_inventory_size = base_silo.logistic_trash_inventory_size
    er_pad.heating_energy = base_silo.heating_energy
  end
  local base_r = data.raw["rocket-silo-rocket"] and data.raw["rocket-silo-rocket"]["rocket-silo-rocket"]
  local pad_r = data.raw["rocket-silo-rocket"] and data.raw["rocket-silo-rocket"]["er-launch-pad-rocket"]
  if base_r and pad_r then
    pad_r.inventory_size = base_r.inventory_size
    pad_r.cargo_pod_entity = base_r.cargo_pod_entity
  end
  local pad_item = data.raw.item and data.raw.item["er-launch-pad"]
  if pad_item then
    pad_item.flags = pad_item.flags or {}
    local has_flag = false
    for _, fl in ipairs(pad_item.flags) do
      if fl == "draw-logistic-overlay" then has_flag = true end
    end
    if not has_flag then pad_item.flags[#pad_item.flags + 1] = "draw-logistic-overlay" end
  end
  for _, aname in ipairs({ "er-rocket-assembly-bay", "er-propellant-umbilical", "er-launch-control-station" }) do
    local am = data.raw["assembling-machine"] and data.raw["assembling-machine"][aname]
    if am then am.heating_energy = "150kW" end
  end
end

local overhaul = require("prototypes.vanilla_overhaul")
overhaul.apply()
