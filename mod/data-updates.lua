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

  -- Keep `artillery-shell` locally craftable on Nauvis under `er-modular-artillery` (#34, #40)
  local as_recipe = data.raw.recipe and data.raw.recipe["artillery-shell"]
  if as_recipe then
    as_recipe.ingredients = {
      { type = "item", name = "steel-plate", amount = 8 },
      { type = "item", name = "explosives", amount = 8 },
      { type = "item", name = "radar", amount = 1 }
    }
    as_recipe.surface_conditions = nil
  end
end

-- Apply lightweight native biter terrain/fortification collision layers (#34):
--   1. `er-deep-ocean-layer` on deep ocean (`deepwater`, `deepwater-green`) so `er-amphibious-biter`
--      traverses shallow water AND dug `water` canals while respecting deep ocean & walls.
--   2. `er-canal-water-layer` on navigable `water` and `deepwater` so `er-cliff-skirmisher`
--      does not swim across canals/oceans.
--   3. `er-fortification-layer` uniformly across all non-cliff, non-mobile `is_object` structures
--      (`er-rock-embankment`, `stone-wall`, closed `gate`, turrets, buildings) so `er-cliff-skirmisher`
--      climbs natural `cliff`s while being funneled by fortified embankments & walls (and preserving
--      identical masks within every `fast_replaceable_group`).
do
  local collision_mask_util = require("collision-mask-util")

  for _, tname in ipairs({ "deepwater", "deepwater-green" }) do
    local tproto = data.raw.tile and data.raw.tile[tname]
    if tproto and tproto.collision_mask and tproto.collision_mask.layers then
      tproto.collision_mask.layers["er-deep-ocean-layer"] = true
      tproto.collision_mask.layers["er-canal-water-layer"] = true
    end
  end

  for _, tname in ipairs({ "water", "water-green" }) do
    local tproto = data.raw.tile and data.raw.tile[tname]
    if tproto and tproto.collision_mask and tproto.collision_mask.layers then
      tproto.collision_mask.layers["er-canal-water-layer"] = true
    end
  end

  local EXCLUDED_TYPES = {
    ["cliff"] = true,
    ["unit"] = true,
    ["car"] = true,
    ["character"] = true,
    ["spider-unit"] = true,
    ["spider-vehicle"] = true,
    ["segment"] = true,
    ["segmented-unit"] = true,
    ["tile"] = true
  }

  for ptype in pairs(defines.prototypes.entity) do
    local bucket = data.raw[ptype]
    if not EXCLUDED_TYPES[ptype] and type(bucket) == "table" then
      local ok_def, _ = pcall(collision_mask_util.get_default_mask, ptype)
      if ok_def then
        for _, proto in pairs(bucket) do
          if type(proto) == "table" then
            local mask = collision_mask_util.get_mask(proto)
            if mask and mask.layers and mask.layers.is_object then
              mask.layers["er-fortification-layer"] = true
              proto.collision_mask = mask
            end
          end
        end
      end
    end
  end
end

local overhaul = require("prototypes.vanilla_overhaul")
overhaul.apply()
