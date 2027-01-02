-- Factorio: Megastructures — Post-DLC (`? quality`, `? elevated-rails`, `? space-age`) Tech, Module & Hopper Reconciliation
-- Runs after optional DLC `data-updates.lua` scripts (`space-age/base-data-updates.lua`, `quality`, `recycler`)
-- so any vanilla prerequisites, science-pack ingredients, beacon effects, or quality flags overwritten by DLCs
-- are cleanly reconciled back into the 100% cycle-free 8-card cross-disciplinary DAG (#24, #25, #27, #40).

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

  local FORCE_FORTIFICATION = {
    ["stone-wall"] = true,
    ["gate"] = true,
    ["er-rock-embankment"] = true
  }

  for ptype in pairs(defines.prototypes.entity) do
    local bucket = data.raw[ptype]
    if not EXCLUDED_TYPES[ptype] and type(bucket) == "table" then
      local ok_def, _ = pcall(collision_mask_util.get_default_mask, ptype)
      if ok_def then
        for pname, proto in pairs(bucket) do
          if type(proto) == "table" then
            local mask = collision_mask_util.get_mask(proto)
            if mask and mask.layers and (mask.layers.is_object or mask.layers.object or FORCE_FORTIFICATION[pname]) then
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

-- Extend Space Age `rocket-part-productivity` to the Wave 1 T5 isothermal rocket-stage route (#59)
if mods["space-age"] and data.raw.technology and data.raw.technology["rocket-part-productivity"]
  and data.raw.recipe and data.raw.recipe["er-forge-rocket-stage-isothermal"] then
  local rpp = data.raw.technology["rocket-part-productivity"]
  local effects = rpp.effects or {}
  local template = nil
  local already = false
  for i = 1, #effects do
    local eff = effects[i]
    if eff.type == "change-recipe-productivity" then
      if eff.recipe == "er-forge-rocket-stage-isothermal" then
        already = true
        break
      elseif (not template) and eff.recipe == "er-rocket-stage" then
        template = eff
      end
    end
  end
  if (not already) and template then
    local bonus = table.deepcopy(template)
    bonus.recipe = "er-forge-rocket-stage-isothermal"
    effects[#effects + 1] = bonus
    rpp.effects = effects
  end
end

-- ============================================================================
-- Issue #27 (PR-2d): Zero-Beacon Enforcement, Discipline Module Categories,
-- and Conditional Mixed-Quality Hopper Wiring (`mods["quality"]` ONLY)
-- ============================================================================

-- 1. Re-assert zero aura beacons after all DLC `data-updates` (`beacon` kept non-nil with 0 effectivity)
if data.raw.beacon then
  for _, beacon_proto in pairs(data.raw.beacon) do
    beacon_proto.distribution_effectivity = 0
    beacon_proto.distribution_effectivity_bonus_per_quality_level = 0
    beacon_proto.supply_area_distance = 0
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

-- 2. Discipline-authentic `allowed_module_categories` across industrial machines & public facilities
--    (Preserves vanilla speed/productivity/efficiency/quality categories for sandbox/test compatibility
--     while restricting the 5 physical `er-mod-cat-*` assemblies to their matching engineering equipment.)
do
  local base_cats = {}
  for _, vc in ipairs({ "speed", "productivity", "efficiency", "quality" }) do
    if data.raw["module-category"] and data.raw["module-category"][vc] then
      base_cats[#base_cats + 1] = vc
    end
  end

  local EXTRA_MOD_CATS_BY_ENTITY = {
    -- Mechanical & machining
    ["er-mechanical-assembler"] = { "er-mod-cat-bearing", "er-mod-cat-tooling", "er-mod-cat-metrology" },
    ["er-precision-lathe"]      = { "er-mod-cat-bearing", "er-mod-cat-tooling", "er-mod-cat-metrology" },
    ["er-crusher-screener"]     = { "er-mod-cat-bearing", "er-mod-cat-tooling" },
    ["er-mechanical-drill"]     = { "er-mod-cat-bearing", "er-mod-cat-tooling" },
    ["er-scrap-recycler"]       = { "er-mod-cat-bearing", "er-mod-cat-tooling" },
    ["er-research-center"]      = { "er-mod-cat-bearing", "er-mod-cat-metrology" },
    -- Public mechanical & airflow facilities
    ["er-flywheel"]             = { "er-mod-cat-bearing" },
    ["er-large-windmill"]       = { "er-mod-cat-bearing" },
    ["er-blower"]               = { "er-mod-cat-bearing" },
    ["er-electric-fan"]         = { "er-mod-cat-bearing" },
    -- Thermal & metallurgy
    ["er-basic-smelter"]        = { "er-mod-cat-thermal" },
    ["er-central-smelter"]      = { "er-mod-cat-thermal", "er-mod-cat-metrology" },
    ["er-blast-furnace"]        = { "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    ["er-casting-machine"]      = { "er-mod-cat-tooling", "er-mod-cat-thermal", "er-mod-cat-metrology" },
    ["er-rolling-mill"]         = { "er-mod-cat-bearing", "er-mod-cat-tooling", "er-mod-cat-metrology" },
    -- Chemistry, bio & refining
    ["er-distillation-stage"]   = { "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    ["er-reflux-condenser"]     = { "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    ["chemical-plant"]          = { "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    ["oil-refinery"]            = { "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    ["er-chemical-reactor"]     = { "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    ["er-polymerizer"]          = { "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    ["er-bioreactor"]           = { "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    ["er-algae-photobioreactor"] = { "er-mod-cat-catalyst", "er-mod-cat-metrology" },
    ["er-electrolyzer"]         = { "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    -- Cryogenics & heat rejection
    ["er-heat-exchanger"]       = { "er-mod-cat-thermal" },
    ["er-heat-pump"]            = { "er-mod-cat-bearing", "er-mod-cat-thermal" },
    ["er-cooling-tower"]        = { "er-mod-cat-bearing", "er-mod-cat-thermal" },
    ["er-cryo-air-separator"]   = { "er-mod-cat-bearing", "er-mod-cat-thermal", "er-mod-cat-catalyst" },
    -- Optics, Electromagnetism, High-Energy & Aerospace
    ["er-focusing-lens"]        = { "er-mod-cat-metrology" },
    ["er-optical-processor"]    = { "er-mod-cat-metrology" },
    ["er-magnetic-sorter"]      = { "er-mod-cat-tooling", "er-mod-cat-metrology" },
    ["er-induction-heater"]     = { "er-mod-cat-thermal", "er-mod-cat-metrology" },
    ["er-particle-target"]      = { "er-mod-cat-thermal", "er-mod-cat-metrology" },
    ["centrifuge"]              = { "er-mod-cat-bearing", "er-mod-cat-metrology" },
    ["er-rocket-assembly-bay"]  = { "er-mod-cat-bearing", "er-mod-cat-tooling", "er-mod-cat-metrology" },
    -- Wave 1 Megastructure Cores (#59)
    ["er-bucket-wheel-excavator"] = { "er-mod-cat-bearing", "er-mod-cat-tooling" },
    ["er-deep-crust-borehole"]    = { "er-mod-cat-bearing", "er-mod-cat-tooling", "er-mod-cat-thermal" },
    ["er-fusion-reactor"]         = { "er-mod-cat-thermal", "er-mod-cat-metrology" },
    ["er-forging-press"]          = { "er-mod-cat-bearing", "er-mod-cat-tooling", "er-mod-cat-thermal", "er-mod-cat-metrology" }
  }

  local function find_mod_holder(ename)
    for _, bname in ipairs({ "assembling-machine", "furnace", "mining-drill", "lab", "rocket-silo" }) do
      local b = data.raw[bname]
      if b and b[ename] then return b[ename] end
    end
    return nil
  end

  -- Default all module-bearing prototypes to `base_cats` first so `er-mod-cat-*` never leak onto random vanilla machines
  for _, bname in ipairs({ "assembling-machine", "furnace", "mining-drill", "lab", "rocket-silo" }) do
    local bucket = data.raw[bname]
    if bucket then
      for _, proto in pairs(bucket) do
        if (proto.module_slots or 0) > 0 and not proto.allowed_module_categories then
          proto.allowed_module_categories = table.deepcopy(base_cats)
        end
      end
    end
  end

  for ename, extra_list in pairs(EXTRA_MOD_CATS_BY_ENTITY) do
    local proto = find_mod_holder(ename)
    if proto and (proto.module_slots or 0) > 0 then
      local cats = table.deepcopy(base_cats)
      local seen = {}
      for i = 1, #cats do seen[cats[i]] = true end
      for i = 1, #extra_list do
        local c = extra_list[i]
        if data.raw["module-category"] and data.raw["module-category"][c] and not seen[c] then
          seen[c] = true
          cats[#cats + 1] = c
        end
      end
      proto.allowed_module_categories = cats
    end
  end
end

-- 3. Mixed-Quality Input Hopper Wiring (active ONLY when `mods["quality"]` is loaded!)
if mods["quality"] then
  -- Non-burner solid-ingredient ER crafting machines paired with co-located `er-quality-hopper*`.
  -- Burner machines (`er-combustion-engine`, `stone-furnace`, `steel-furnace`, `er-firebox`, `er-combustion-chamber`)
  -- are deliberately excluded so automated fuel inserters work 100% natively!
  local HOPPER_ELIGIBLE_MACHINES = {
    "er-basic-smelter",
    "er-central-smelter",
    "er-mechanical-assembler",
    "er-precision-lathe",
    "er-crusher-screener",
    "er-blast-furnace",
    "er-casting-machine",
    "er-rolling-mill",
    "er-distillation-stage",
    "er-optical-processor",
    "er-magnetic-sorter",
    "er-induction-heater",
    "er-particle-target",
    -- Forward-compatible Wave 2 non-burner process machines (no-op until defined)
    "er-chemical-reactor",
    "er-polymerizer",
    "er-electrolyzer",
    "er-bioreactor",
    "er-scrap-recycler",
    "er-rocket-assembly-bay"
  }

  local hopper_eligible_set = {}
  for _, mname in ipairs(HOPPER_ELIGIBLE_MACHINES) do
    hopper_eligible_set[mname] = true
  end

  local hopper_categories = {}
  local non_hopper_categories = {}
  local IGNORED_CYCLE_CATEGORIES = {
    ["er-combustion-drive"] = true,
    ["er-passive-facility-drive"] = true,
    ["er-electric-fan-drive"] = true,
    ["er-optical-focusing"] = true,
    ["recycling"] = true
  }

  local function add_flag_once(proto, flag)
    local flags = proto.flags or {}
    for i = 1, #flags do
      if flags[i] == flag then return end
    end
    -- Prototypes can share a flags table. Only hopper owners should reject
    -- native inserters, not their siblings (e.g. the propellant tower).
    proto.flags = table.deepcopy(flags)
    proto.flags[#flags + 1] = flag
  end

  for _, mname in ipairs(HOPPER_ELIGIBLE_MACHINES) do
    local proto = (data.raw["assembling-machine"] and data.raw["assembling-machine"][mname])
      or (data.raw["furnace"] and data.raw["furnace"][mname])
    if proto and (not proto.energy_source or proto.energy_source.type ~= "burner") then
      add_flag_once(proto, "no-automated-item-insertion")
      for _, cat in ipairs(proto.crafting_categories or {}) do
        if not IGNORED_CYCLE_CATEGORIES[cat] then
          hopper_categories[cat] = true
        end
      end
    end
  end

  -- Record crafting categories also served by non-hopper machines (vanilla assemblers, electric-furnace,
  -- chemical-plant, character hand-crafting, burner disposal, etc.) so shared categories NEVER lose
  -- `can_set_quality` on non-hopper machines!
  for _, bucket_name in ipairs({ "assembling-machine", "furnace", "character" }) do
    local bucket = data.raw[bucket_name]
    if bucket then
      for ename, proto in pairs(bucket) do
        if not hopper_eligible_set[ename] then
          for _, cat in ipairs(proto.crafting_categories or {}) do
            non_hopper_categories[cat] = true
          end
        end
      end
    end
  end

  -- Configure hopper-reachable recipes:
  --   `raise_on_crafted = true` on all hopper-reachable recipes (so `on_crafted_event` drives 0-polling batch feeding).
  --   `can_set_quality = false` ONLY on recipes whose crafting categories are exclusively served by
  --   `HOPPER_ELIGIBLE_MACHINES` (shared `crafting`, `smelting`, `chemistry`, etc. stay selectable on non-hopper machines,
  --   while hopper-managed ER machines normalize any non-normal recipe selection at runtime).
  for rname, rec in pairs(data.raw.recipe or {}) do
    if not rname:match("%-recycling$") then
      local cats = {}
      if rec.categories and #rec.categories > 0 then
        for i = 1, #rec.categories do
          cats[#cats + 1] = rec.categories[i]
        end
      else
        cats[1] = rec.category or "crafting"
      end

      local in_hopper = false
      local in_non_hopper = false
      local all_ignored = true
      for i = 1, #cats do
        local c = cats[i]
        if not IGNORED_CYCLE_CATEGORIES[c] then
          all_ignored = false
          if hopper_categories[c] then
            in_hopper = true
          end
          if non_hopper_categories[c] then
            in_non_hopper = true
          end
        end
      end

      if not all_ignored and (in_hopper or rname:sub(1, 3) == "er-") then
        rec.raise_on_crafted = true
        if in_hopper and not in_non_hopper then
          rec.can_set_quality = false
        end
      end
    end
  end
end

-- 4. Unify active vanilla building art style with our Blender 5.2 Cycles industrial aesthetic
require("prototypes.vanilla_style")

-- Assign rows after every domain has registered its item and recipe prototypes.
require("prototypes.industry_layout").apply()
require("prototypes.industry_art").apply()
require("prototypes.research_art").apply()
