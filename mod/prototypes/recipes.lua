-- Engineering Revolution: Complete Crafting & Engineering Process Recipes
-- Factorio 2.1.28 RecipePrototype contract: uses `categories = { ... }`, explicit
-- `icons` + `subgroup` + `order` on all process & multi-output recipes, zero duplicate
-- ingredient names, and strict fluidbox-count alignment with all Wave 2 machines.

local gfx = require("prototypes.sounds_and_sprites")

-- Guarded dedicated cryogenic/cooling categories so 0 W passive heat exchangers
-- cannot steal 1 MW heat-pump, cooling-tower, or superconducting-coil recipes.
for _, cat in ipairs({ "er-heat-pump", "er-cooling-tower", "er-cryo-cooling" }) do
  if not (data.raw["recipe-category"] and data.raw["recipe-category"][cat]) then
    data:extend({ { type = "recipe-category", name = cat } })
  end
end

local recipes = {}

local function casting_icons(product)
  local item = data.raw.item[product]
  local layers = item.icons and table.deepcopy(item.icons)
    or { { icon = item.icon, icon_size = item.icon_size or 64 } }
  local badge = gfx.icons("er-casting-machine", "metallurgy")[1]
  badge.scale = 0.23
  badge.shift = { 8, 8 }
  layers[#layers + 1] = badge
  return layers
end

local function add_building_recipe(name, enabled, energy_required, ingredients, result_count, domain, order_idx)
  recipes[#recipes + 1] = {
    type = "recipe",
    name = name,
    enabled = enabled,
    energy_required = energy_required,
    ingredients = ingredients,
    results = {
      { type = "item", name = name, amount = result_count or 1 }
    },
    subgroup = "er-" .. domain,
    order = string.format("a-bldg-%02d[%s]", order_idx or 1, name)
  }
end

local function item_ing(name, amount)
  return { type = "item", name = name, amount = amount }
end

local function fallback_recipe_icons(product, domain, badge_item)
  local layers = gfx.icons(product, domain)
  layers[#layers + 1] = {
    icon = "__base__/graphics/icons/" .. (badge_item or "wood") .. ".png",
    icon_size = 64,
    scale = 0.26,
    shift = { -8, 8 }
  }
  return layers
end

-- Retired wood/stone fallback recipes kept hidden & disabled for save-migration safety
-- (superseded by the clean Freeplay starter kit in scripts/campaign.lua).
local function add_fallback_recipe(name, product, energy_required, ingredients, domain, order_idx, badge_item)
  recipes[#recipes + 1] = {
    type = "recipe",
    name = name,
    categories = { "crafting" },
    enabled = false,
    hidden = true,
    hidden_in_factoriopedia = true,
    hide_from_player_crafting = true,
    energy_required = energy_required,
    allow_decomposition = false,
    auto_recycle = false,
    icons = fallback_recipe_icons(product, domain, badge_item),
    ingredients = ingredients,
    results = {
      { type = "item", name = product, amount = 1 }
    },
    subgroup = "er-" .. domain,
    order = string.format("a-bldg-%02db[%s]", order_idx or 1, name)
  }
end

-- ============================================================================
-- 1. Building Recipes for ALL Active ER Entities
-- ============================================================================

-- Domain 1: Thermal & Starter Heat Smelting
-- Starter inventory gifts 1x firebox + 2x heat-pipe + 1x basic-smelter; smelting 10 iron plates
-- triggers `er-practice-thermal` and unlocks crafting additional thermal smelting equipment.
add_building_recipe("er-firebox", false, 2.0, {
  item_ing("stone-brick", 8),
  item_ing("iron-plate", 4)
}, 1, "thermal", 0)

add_fallback_recipe("er-firebox-stone-fallback", "er-firebox", 3.5, {
  item_ing("stone", 12),
  item_ing("wood", 4)
}, "thermal", 0, "stone")

add_building_recipe("er-combustion-chamber", false, 3.0, {
  item_ing("stone-brick", 15),
  item_ing("iron-plate", 15),
  item_ing("copper-plate", 10)
}, 1, "thermal", 1)

add_building_recipe("er-heat-pipe", false, 0.5, {
  item_ing("copper-plate", 2),
  item_ing("iron-plate", 1)
}, 1, "thermal", 2)

add_fallback_recipe("er-heat-pipe-stone-fallback", "er-heat-pipe", 1.5, {
  item_ing("stone", 4),
  item_ing("wood", 2)
}, "thermal", 2, "stone")

add_building_recipe("er-underground-heat-pipe", false, 2.0, {
  item_ing("er-heat-pipe", 4),
  item_ing("stone-brick", 6),
  item_ing("steel-plate", 4)
}, 2, "thermal", 2)

add_building_recipe("er-basic-smelter", false, 2.5, {
  item_ing("stone-brick", 10),
  item_ing("iron-plate", 6)
}, 1, "thermal", 3)

add_fallback_recipe("er-basic-smelter-stone-fallback", "er-basic-smelter", 4.0, {
  item_ing("stone", 16)
}, "thermal", 3, "stone")

add_building_recipe("er-central-smelter", false, 3.0, {
  item_ing("stone-brick", 12),
  item_ing("iron-plate", 12),
  item_ing("er-heat-pipe", 2)
}, 1, "thermal", 3)

add_building_recipe("er-heat-boiler", false, 2.5, {
  item_ing("er-heat-pipe", 2),
  item_ing("pipe", 6),
  item_ing("copper-plate", 8),
  item_ing("iron-plate", 10)
}, 1, "thermal", 4)

add_building_recipe("er-thermal-accumulator", false, 5.0, {
  item_ing("iron-plate", 20),
  item_ing("stone-brick", 30),
  item_ing("er-heat-pipe", 10),
  item_ing("copper-plate", 20)
}, 1, "thermal", 5)

add_building_recipe("er-waste-heat-recoverer", false, 4.0, {
  item_ing("iron-plate", 10),
  item_ing("er-heat-pipe", 6),
  item_ing("copper-plate", 16),
  item_ing("pipe", 4)
}, 1, "thermal", 6)

add_building_recipe("er-geothermal-well", false, 6.0, {
  item_ing("steel-plate", 20),
  item_ing("er-heat-pipe", 8),
  item_ing("pipe", 12),
  item_ing("iron-gear-wheel", 12)
}, 1, "thermal", 7)

add_building_recipe("er-solid-incinerator", false, 2.0, {
  item_ing("stone-brick", 8),
  item_ing("iron-plate", 4)
}, 1, "thermal", 8)

add_fallback_recipe("er-solid-incinerator-fallback", "er-solid-incinerator", 3.5, {
  item_ing("stone", 14),
  item_ing("coal", 2)
}, "thermal", 8, "stone")

-- Domain 2: Mechanical, Shared Process & Research (19 active entities; er-shaft-corner/junction/splitter retired!)
add_building_recipe("er-hand-crank", true, 1.5, {
  item_ing("iron-plate", 3),
  item_ing("iron-gear-wheel", 2)
}, 1, "mechanical", 1)

add_fallback_recipe("er-hand-crank-wood-fallback", "er-hand-crank", 2.5, {
  item_ing("wood", 4),
  item_ing("stone", 4)
}, "mechanical", 1, "wood")

add_building_recipe("er-windmill", true, 3.0, {
  item_ing("iron-plate", 8),
  item_ing("iron-gear-wheel", 4),
  item_ing("er-shaft", 2)
}, 1, "mechanical", 2)

add_fallback_recipe("er-windmill-wood-fallback", "er-windmill", 5.0, {
  item_ing("wood", 12),
  item_ing("stone", 10)
}, "mechanical", 2, "wood")

add_building_recipe("er-large-windmill", false, 8.0, {
  item_ing("er-precision-frame", 6),
  item_ing("steel-plate", 24),
  item_ing("iron-gear-wheel", 16),
  item_ing("er-shaft", 6)
}, 1, "mechanical", 3)

add_building_recipe("er-waterwheel", false, 2.0, {
  item_ing("iron-plate", 12),
  item_ing("iron-gear-wheel", 6),
  item_ing("stone", 10)
}, 1, "mechanical", 4)

add_building_recipe("er-combustion-engine", false, 3.0, {
  item_ing("iron-plate", 12),
  item_ing("iron-gear-wheel", 8),
  item_ing("pipe", 4),
  item_ing("er-shaft", 2)
}, 1, "mechanical", 5)

add_building_recipe("er-steam-engine", false, 3.0, {
  item_ing("iron-plate", 15),
  item_ing("iron-gear-wheel", 10),
  item_ing("pipe", 6),
  item_ing("er-shaft", 2)
}, 1, "mechanical", 6)

add_building_recipe("er-high-pressure-turbine", false, 6.0, {
  item_ing("steel-plate", 25),
  item_ing("iron-gear-wheel", 20),
  item_ing("pipe", 12),
  item_ing("er-shaft", 4)
}, 1, "mechanical", 7)

add_building_recipe("er-shaft", true, 0.5, {
  item_ing("iron-plate", 1),
  item_ing("er-iron-rod", 1)
}, 2, "mechanical", 8)

add_fallback_recipe("er-shaft-wood-fallback", "er-shaft", 1.0, {
  item_ing("wood", 2),
  item_ing("stone", 1)
}, "mechanical", 8, "wood")

add_building_recipe("er-underground-shaft", false, 1.0, {
  item_ing("er-shaft", 4),
  item_ing("iron-plate", 6),
  item_ing("iron-gear-wheel", 2)
}, 2, "mechanical", 9)

add_building_recipe("er-gearbox", false, 1.5, {
  item_ing("er-shaft", 2),
  item_ing("iron-gear-wheel", 6),
  item_ing("iron-plate", 4)
}, 1, "mechanical", 10)

add_building_recipe("er-clutch", false, 1.0, {
  item_ing("er-shaft", 1),
  item_ing("iron-gear-wheel", 2),
  item_ing("copper-cable", 2)
}, 1, "mechanical", 11)

add_building_recipe("er-flywheel", false, 3.0, {
  item_ing("iron-plate", 25),
  item_ing("iron-gear-wheel", 12),
  item_ing("er-shaft", 2)
}, 1, "mechanical", 12)

add_building_recipe("er-mechanical-inserter", false, 0.5, {
  item_ing("iron-plate", 1),
  item_ing("iron-gear-wheel", 1),
  item_ing("er-shaft", 1)
}, 1, "mechanical", 13)

add_building_recipe("er-long-mechanical-inserter", false, 0.5, {
  item_ing("iron-plate", 2),
  item_ing("iron-gear-wheel", 2),
  item_ing("er-shaft", 1)
}, 1, "mechanical", 14)

add_building_recipe("er-mechanical-drill", true, 2.0, {
  item_ing("iron-plate", 10),
  item_ing("iron-gear-wheel", 6),
  item_ing("er-shaft", 1)
}, 1, "mechanical", 15)

add_fallback_recipe("er-mechanical-drill-wood-fallback", "er-mechanical-drill", 5.0, {
  item_ing("wood", 10),
  item_ing("stone", 15)
}, "mechanical", 15, "wood")

add_building_recipe("er-mechanical-assembler", true, 2.0, {
  item_ing("iron-plate", 12),
  item_ing("iron-gear-wheel", 8),
  item_ing("copper-plate", 4)
}, 1, "mechanical", 16)

add_building_recipe("er-crusher-screener", false, 3.0, {
  item_ing("iron-plate", 12),
  item_ing("iron-gear-wheel", 6),
  item_ing("er-iron-rod", 4),
  item_ing("er-shaft", 2)
}, 1, "mechanical", 17)

add_building_recipe("er-precision-lathe", false, 3.5, {
  item_ing("iron-plate", 12),
  item_ing("iron-gear-wheel", 8),
  item_ing("er-iron-rod", 4),
  item_ing("er-shaft", 2)
}, 1, "mechanical", 18)

add_building_recipe("er-research-center", true, 4.0, {
  item_ing("iron-plate", 10),
  item_ing("copper-plate", 4),
  item_ing("iron-gear-wheel", 4),
  item_ing("er-shaft", 2)
}, 1, "mechanical", 19)

add_fallback_recipe("er-research-center-wood-fallback", "er-research-center", 5.0, {
  item_ing("wood", 14),
  item_ing("stone", 14)
}, "mechanical", 19, "wood")

add_building_recipe("er-mechanical-turret", false, 3.0, {
  item_ing("iron-plate", 12),
  item_ing("iron-gear-wheel", 8),
  item_ing("er-iron-rod", 4),
  item_ing("er-shaft", 2)
}, 1, "mechanical", 20)

-- Domain 3: Pneumatic (4)
add_building_recipe("er-blower", false, 1.5, {
  item_ing("iron-plate", 6),
  item_ing("iron-gear-wheel", 4),
  item_ing("pipe", 2)
}, 1, "pneumatic", 1)

add_building_recipe("er-electric-fan", false, 2.0, {
  item_ing("iron-plate", 8),
  item_ing("er-small-motor", 1),
  item_ing("electronic-circuit", 2)
}, 1, "pneumatic", 2)

-- Retired piped air duct recipe (hidden & disabled; airflow is strictly 4-way open-space propagation)
recipes[#recipes + 1] = {
  type = "recipe",
  name = "er-air-duct",
  enabled = false,
  hidden = true,
  hidden_in_factoriopedia = true,
  auto_recycle = false,
  energy_required = 0.5,
  ingredients = {
    item_ing("iron-plate", 2),
    item_ing("pipe", 1)
  },
  results = {
    { type = "item", name = "er-air-duct", amount = 2 }
  },
  subgroup = "er-pneumatic",
  order = "z-retired[er-air-duct]"
}

add_building_recipe("er-cooling-fin", false, 1.0, {
  item_ing("copper-plate", 4),
  item_ing("iron-plate", 2)
}, 1, "pneumatic", 4)

-- Domain 4: Power (3) — uses universal coils, small motors & bearings!
add_building_recipe("er-generator", false, 4.0, {
  item_ing("iron-plate", 12),
  item_ing("er-electromagnetic-coil", 6),
  item_ing("er-bearing", 2),
  item_ing("er-shaft", 2)
}, 1, "power", 1)

add_building_recipe("er-electric-motor", false, 4.0, {
  item_ing("iron-plate", 10),
  item_ing("er-small-motor", 2),
  item_ing("electronic-circuit", 4),
  item_ing("er-shaft", 2)
}, 1, "power", 2)

add_building_recipe("er-electric-heater", false, 3.0, {
  item_ing("iron-plate", 8),
  item_ing("er-heat-pipe", 2),
  item_ing("electronic-circuit", 4),
  item_ing("copper-plate", 10)
}, 1, "power", 3)

-- Domain 5: Metallurgy (4)
add_building_recipe("er-blast-furnace", false, 6.0, {
  item_ing("steel-plate", 25),
  item_ing("stone-brick", 30),
  item_ing("er-heat-pipe", 6),
  item_ing("pipe", 10)
}, 1, "metallurgy", 1)

add_building_recipe("er-molten-pool", false, 4.0, {
  item_ing("steel-plate", 20),
  item_ing("stone-brick", 20),
  item_ing("pipe", 8)
}, 1, "metallurgy", 2)

add_building_recipe("er-casting-machine", false, 4.0, {
  item_ing("steel-plate", 12),
  item_ing("iron-gear-wheel", 10),
  item_ing("er-iron-rod", 6),
  item_ing("pipe", 6)
}, 1, "metallurgy", 3)

add_building_recipe("er-rolling-mill", false, 4.0, {
  item_ing("steel-plate", 16),
  item_ing("iron-gear-wheel", 16),
  item_ing("er-shaft", 4),
  item_ing("pipe", 4)
}, 1, "metallurgy", 4)

add_building_recipe("er-scrap-recycler", false, 4.5, {
  item_ing("steel-plate", 16),
  item_ing("iron-gear-wheel", 12),
  item_ing("er-bearing", 4),
  item_ing("er-shaft", 4)
}, 1, "metallurgy", 5)

-- Domain 6: Chemistry & Flare Disposal (3)
add_building_recipe("er-distillation-stage", false, 5.0, {
  item_ing("steel-plate", 15),
  item_ing("er-heat-pipe", 4),
  item_ing("pipe", 12),
  item_ing("er-glass-sheet", 6)
}, 1, "chemistry", 1)

add_building_recipe("er-reflux-condenser", false, 4.0, {
  item_ing("steel-plate", 12),
  item_ing("copper-plate", 15),
  item_ing("pipe", 10),
  item_ing("er-glass-sheet", 4)
}, 1, "chemistry", 2)

add_building_recipe("er-flare-stack", false, 2.5, {
  item_ing("steel-plate", 6),
  item_ing("pipe", 8),
  item_ing("iron-gear-wheel", 2)
}, 1, "chemistry", 3)

add_building_recipe("er-bioreactor", false, 4.5, {
  item_ing("steel-plate", 10),
  item_ing("er-glass-sheet", 12),
  item_ing("pipe", 10),
  item_ing("er-precision-frame", 4),
  item_ing("electronic-circuit", 4)
}, 1, "chemistry", 4)

-- Domain 7: Cryogenics & Thermal Evaporation (4)
add_building_recipe("er-heat-exchanger", false, 4.0, {
  item_ing("copper-plate", 20),
  item_ing("iron-plate", 12),
  item_ing("pipe", 10),
  item_ing("er-heat-pipe", 4)
}, 1, "cryogenics", 1)

add_building_recipe("er-heat-pump", false, 6.0, {
  item_ing("er-precision-frame", 4),
  item_ing("electronic-circuit", 8),
  item_ing("pipe", 10),
  item_ing("er-electric-motor", 1)
}, 1, "cryogenics", 2)

add_building_recipe("er-cooling-tower", false, 5.0, {
  item_ing("er-electric-fan", 1),
  item_ing("steel-plate", 12),
  item_ing("pipe", 10),
  item_ing("er-cooling-fin", 4)
}, 1, "cryogenics", 3)

add_building_recipe("er-effluent-evaporator", false, 4.0, {
  item_ing("steel-plate", 8),
  item_ing("stone-brick", 10),
  item_ing("er-heat-pipe", 4),
  item_ing("pipe", 6)
}, 1, "cryogenics", 4)

-- Issue #36 Nuclear Fission & Cryogenic Fusion Reactors (100% optional parallel tracks)
add_building_recipe("er-fission-reactor", false, 10.0, {
  item_ing("concrete", 200),
  item_ing("steel-plate", 150),
  item_ing("er-precision-frame", 40),
  item_ing("advanced-circuit", 80),
  item_ing("copper-plate", 150)
}, 1, "thermal", 11)

add_building_recipe("er-fusion-reactor", false, 16.0, {
  item_ing("er-precision-frame", 80),
  item_ing("er-superconducting-wire", 120),
  item_ing("processing-unit", 80),
  item_ing("steel-plate", 200),
  item_ing("er-heat-pipe", 40)
}, 1, "cryogenics", 5)

-- Domain 8: Optics (8)
add_building_recipe("er-laser-emitter", false, 8.0, {
  item_ing("er-precision-frame", 6),
  item_ing("er-optical-glass", 4),
  item_ing("electronic-circuit", 12),
  item_ing("er-electromagnetic-coil", 8)
}, 1, "optics", 1)

add_building_recipe("er-optical-mirror", false, 2.0, {
  item_ing("er-optical-glass", 1),
  item_ing("steel-plate", 2),
  item_ing("copper-plate", 4)
}, 1, "optics", 2)

add_building_recipe("er-beam-splitter", false, 2.5, {
  item_ing("er-optical-glass", 2),
  item_ing("er-precision-frame", 1),
  item_ing("copper-plate", 4)
}, 1, "optics", 3)

add_building_recipe("er-beam-combiner", false, 3.0, {
  item_ing("er-optical-glass", 3),
  item_ing("er-precision-frame", 2),
  item_ing("copper-plate", 6)
}, 1, "optics", 4)

add_building_recipe("er-focusing-lens", false, 3.0, {
  item_ing("er-optical-glass", 2),
  item_ing("er-precision-frame", 2),
  item_ing("copper-plate", 4)
}, 1, "optics", 5)

add_building_recipe("er-optical-absorber", false, 4.0, {
  item_ing("er-optical-glass", 2),
  item_ing("er-heat-pipe", 6),
  item_ing("copper-plate", 12),
  item_ing("steel-plate", 4)
}, 1, "optics", 6)

add_building_recipe("er-optical-pv", false, 4.0, {
  item_ing("er-optical-glass", 2),
  item_ing("er-precision-frame", 2),
  item_ing("electronic-circuit", 8),
  item_ing("copper-plate", 8)
}, 1, "optics", 7)

add_building_recipe("er-optical-processor", false, 8.0, {
  item_ing("er-optical-glass", 4),
  item_ing("er-precision-frame", 4),
  item_ing("steel-plate", 12),
  item_ing("copper-plate", 12)
}, 1, "optics", 8)

add_building_recipe("er-solar-heliostat", false, 3.0, {
  item_ing("er-optical-glass", 2),
  item_ing("steel-plate", 6),
  item_ing("copper-plate", 6),
  item_ing("iron-gear-wheel", 4)
}, 1, "optics", 9)

add_building_recipe("er-optical-shutter", false, 2.0, {
  item_ing("er-precision-frame", 1),
  item_ing("electronic-circuit", 3),
  item_ing("copper-plate", 4)
}, 1, "optics", 10)

add_building_recipe("er-underground-optics", false, 3.0, {
  item_ing("er-optical-glass", 2),
  item_ing("er-precision-frame", 2),
  item_ing("steel-plate", 4),
  item_ing("pipe", 2)
}, 2, "optics", 11)

-- Domain 9: Electromagnetism (4)
add_building_recipe("er-magnet-pole", false, 4.0, {
  item_ing("er-precision-frame", 2),
  item_ing("steel-plate", 10),
  item_ing("er-electromagnetic-coil", 8),
  item_ing("electronic-circuit", 4)
}, 1, "electromagnetism", 1)

add_building_recipe("er-superconducting-coil", false, 8.0, {
  item_ing("er-precision-frame", 4),
  item_ing("er-superconducting-wire", 12),
  item_ing("pipe", 6),
  item_ing("electronic-circuit", 6)
}, 1, "electromagnetism", 2)

add_building_recipe("er-magnetic-sorter", false, 6.0, {
  item_ing("er-precision-frame", 4),
  item_ing("steel-plate", 12),
  item_ing("er-electromagnetic-coil", 6),
  item_ing("er-small-motor", 2)
}, 1, "electromagnetism", 3)

add_building_recipe("er-induction-heater", false, 6.0, {
  item_ing("er-precision-frame", 4),
  item_ing("er-electromagnetic-coil", 10),
  item_ing("electronic-circuit", 8),
  item_ing("stone-brick", 15)
}, 1, "electromagnetism", 4)

-- Domain 10: High-Energy (5)
add_building_recipe("er-particle-injector", false, 10.0, {
  item_ing("er-precision-frame", 10),
  item_ing("processing-unit", 12),
  item_ing("er-superconducting-wire", 10),
  item_ing("steel-plate", 20)
}, 1, "highenergy", 1)

add_building_recipe("er-accelerator-cavity", false, 10.0, {
  item_ing("er-precision-frame", 10),
  item_ing("processing-unit", 12),
  item_ing("er-superconducting-wire", 16),
  item_ing("copper-plate", 30)
}, 1, "highenergy", 2)

add_building_recipe("er-bending-magnet", false, 8.0, {
  item_ing("er-precision-frame", 8),
  item_ing("processing-unit", 8),
  item_ing("er-superconducting-wire", 12),
  item_ing("er-magnet-pole", 2)
}, 1, "highenergy", 3)

add_building_recipe("er-beam-extractor", false, 8.0, {
  item_ing("er-precision-frame", 8),
  item_ing("processing-unit", 10),
  item_ing("er-superconducting-wire", 8),
  item_ing("steel-plate", 15)
}, 1, "highenergy", 4)

add_building_recipe("er-particle-target", false, 10.0, {
  item_ing("er-precision-frame", 12),
  item_ing("processing-unit", 15),
  item_ing("er-superconducting-wire", 10),
  item_ing("steel-plate", 20)
}, 1, "highenergy", 5)

-- Domain 12: Control & Instrumentation (10 — Issue #30 ONI-style zero-code automation & gauges)
add_building_recipe("er-sensor-bridge", false, 1.5, {
  item_ing("copper-plate", 2),
  item_ing("copper-cable", 2),
  item_ing("electronic-circuit", 1)
}, 1, "control", 1)

add_building_recipe("er-analog-gauge", false, 1.0, {
  item_ing("copper-plate", 2),
  item_ing("iron-gear-wheel", 1),
  item_ing("iron-plate", 1)
}, 1, "control", 2)

add_building_recipe("er-signal-filter", false, 1.5, {
  item_ing("iron-plate", 2),
  item_ing("iron-gear-wheel", 1),
  item_ing("electronic-circuit", 2),
  item_ing("copper-cable", 2)
}, 1, "control", 3)

add_building_recipe("er-signal-delay", false, 1.5, {
  item_ing("iron-plate", 2),
  item_ing("copper-plate", 1),
  item_ing("electronic-circuit", 2),
  item_ing("copper-cable", 2)
}, 1, "control", 4)

add_building_recipe("er-signal-timer", false, 1.5, {
  item_ing("copper-plate", 2),
  item_ing("iron-gear-wheel", 2),
  item_ing("electronic-circuit", 2)
}, 1, "control", 5)

add_building_recipe("er-pulse-counter", false, 1.5, {
  item_ing("iron-plate", 2),
  item_ing("iron-gear-wheel", 2),
  item_ing("electronic-circuit", 2)
}, 1, "control", 6)

add_building_recipe("er-memory-latch", false, 1.5, {
  item_ing("iron-plate", 2),
  item_ing("copper-plate", 2),
  item_ing("electronic-circuit", 1),
  item_ing("copper-cable", 2)
}, 1, "control", 7)

add_building_recipe("er-hysteresis-switch", false, 1.5, {
  item_ing("copper-plate", 2),
  item_ing("steel-plate", 1),
  item_ing("electronic-circuit", 2)
}, 1, "control", 8)

add_building_recipe("er-signal-selector", false, 2.0, {
  item_ing("steel-plate", 2),
  item_ing("iron-gear-wheel", 2),
  item_ing("electronic-circuit", 4),
  item_ing("copper-cable", 4)
}, 1, "control", 9)

add_building_recipe("er-step-sequencer", false, 3.0, {
  item_ing("steel-plate", 4),
  item_ing("iron-gear-wheel", 6),
  item_ing("electronic-circuit", 6),
  item_ing("copper-plate", 4)
}, 1, "control", 10)

-- Domain 13: Modular Defense Structures (Issue #34 — unlocked by er-prism-beam-defense, er-cryogenic-engineering, er-modular-artillery)
for _, drec in ipairs({
  {
    name = "er-prism-tower",
    energy = 6.0,
    order = "b[turret]-c2[er-prism-tower]",
    ings = {
      item_ing("steel-plate", 12),
      item_ing("er-optical-glass", 4),
      item_ing("er-beam-combiner", 2),
      item_ing("electronic-circuit", 6)
    }
  },
  {
    name = "er-cryo-turret",
    energy = 5.0,
    order = "b[turret]-a3[er-cryo-turret]",
    ings = {
      item_ing("steel-plate", 12),
      item_ing("pipe", 8),
      item_ing("er-bearing", 4),
      item_ing("electronic-circuit", 4)
    }
  },
  {
    name = "er-fire-control-center",
    energy = 8.0,
    order = "b[turret]-d1[er-fire-control-center]",
    ings = {
      item_ing("steel-plate", 20),
      item_ing("radar", 1),
      item_ing("electronic-circuit", 10),
      item_ing("er-bearing", 6)
    }
  },
  {
    name = "er-heavy-artillery",
    energy = 12.0,
    order = "b[turret]-d2[er-heavy-artillery]",
    ings = {
      item_ing("steel-plate", 40),
      item_ing("concrete", 20),
      item_ing("iron-gear-wheel", 16),
      item_ing("er-bearing", 8),
      item_ing("er-small-motor", 2)
    }
  }
}) do
  recipes[#recipes + 1] = {
    type = "recipe",
    name = drec.name,
    enabled = false,
    energy_required = drec.energy,
    ingredients = drec.ings,
    results = { { type = "item", name = drec.name, amount = 1 } },
    subgroup = "defensive-structure",
    order = drec.order
  }
end

-- Domain 11: Aerospace Launch Complex (4 active buildings — #38) + hidden legacy er-joint-trial-hub
add_building_recipe("er-rocket-assembly-bay", false, 10.0, {
  item_ing("steel-plate", 20),
  item_ing("er-precision-frame", 10),
  item_ing("er-electric-motor", 6),
  item_ing("iron-gear-wheel", 15),
  item_ing("concrete", 30)
}, 1, "endgame", 1)

add_building_recipe("er-propellant-umbilical", false, 6.0, {
  item_ing("steel-plate", 12),
  item_ing("er-precision-frame", 6),
  item_ing("pump", 4),
  item_ing("pipe", 10),
  item_ing("electronic-circuit", 10)
}, 1, "endgame", 2)

add_building_recipe("er-launch-control-station", false, 8.0, {
  item_ing("steel-plate", 10),
  item_ing("er-precision-frame", 6),
  item_ing("processing-unit", 8),
  item_ing("radar", 2),
  item_ing("copper-cable", 10)
}, 1, "endgame", 3)

add_building_recipe("er-launch-pad", false, 25.0, {
  item_ing("steel-plate", 100),
  item_ing("concrete", 100),
  item_ing("er-precision-frame", 40),
  item_ing("pipe", 40),
  item_ing("processing-unit", 40),
  item_ing("er-electric-motor", 20)
}, 1, "endgame", 4)
recipes[#recipes + 1] = {
  type = "recipe", name = "er-joint-trial-hub", enabled = false, hidden = true,
  hidden_in_factoriopedia = true, auto_recycle = false, energy_required = 30.0,
  ingredients = {
    item_ing("er-precision-frame", 40),
    item_ing("er-high-energy-matrix", 20),
    item_ing("er-superconducting-wire", 40),
    item_ing("processing-unit", 40),
    item_ing("concrete", 100)
  },
  results = { { type = "item", name = "er-joint-trial-hub", amount = 1 } },
  subgroup = "er-endgame", order = "z-legacy[er-joint-trial-hub]"
}

-- ============================================================================
-- 2. Universal Reusable Intermediates & Multi-Route Alternatives (#24, #26)
--    Identical output items across distinct machines/materials; downstream never rebuilds!
-- ============================================================================
local universal_intermediate_recipes = {
  -- `iron-gear-wheel`: Route B (Precision Lathe gear hobbing; Route A is vanilla hand/assembler; Route C is er-cast-iron-gear)
  {
    type = "recipe",
    name = "er-lathe-iron-gear",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 0.8,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = {
      { icon = "__base__/graphics/icons/iron-gear-wheel.png", icon_size = 64 },
      { icon = "__engineering-revolution__/graphics/works/precision-lathe/icon.png", icon_size = 64, scale = 0.23, shift = { 8, 8 }, tint = { r = 0.76, g = 0.86, b = 0.96, a = 1.0 } }
    },
    subgroup = "er-intermediates",
    order = "00[iron-gear-wheel]-b[lathe]",
    ingredients = { item_ing("iron-plate", 3) },
    results = { { type = "item", name = "iron-gear-wheel", amount = 2 } }
  },

  -- `er-iron-rod`: Route A (Tick-0 hand + workshop), Route B (Precision Lathe), Route C (Rolling Mill)
  {
    type = "recipe",
    name = "er-iron-rod",
    categories = { "crafting", "er-mechanical-crafting" },
    enabled = true,
    energy_required = 0.5,
    allow_productivity = true,
    ingredients = { item_ing("iron-plate", 1) },
    results = { { type = "item", name = "er-iron-rod", amount = 2 } },
    subgroup = "er-intermediates",
    order = "01[er-iron-rod]-a[standard]"
  },
  {
    type = "recipe",
    name = "er-lathe-iron-rod",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 1.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-iron-rod", "intermediates"),
    subgroup = "er-intermediates",
    order = "01[er-iron-rod]-b[lathe]",
    ingredients = { item_ing("steel-plate", 1) },
    results = { { type = "item", name = "er-iron-rod", amount = 6 } }
  },
  {
    type = "recipe",
    name = "er-roll-iron-rod",
    categories = { "er-rolling" },
    enabled = false,
    energy_required = 0.8,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-iron-rod", "intermediates"),
    subgroup = "er-intermediates",
    order = "01[er-iron-rod]-c[roll]",
    ingredients = { { type = "fluid", name = "er-molten-iron", amount = 10 } },
    results = { { type = "item", name = "er-iron-rod", amount = 3 } }
  },

  -- `er-steel-ball`: Route A (Rank-2 Precision Lathe from iron rods), Route B (Alloy Steel Lathe), Route C (Hot Rolling)
  {
    type = "recipe",
    name = "er-steel-ball",
    categories = { "er-precision-machining", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = true,
    ingredients = { item_ing("er-iron-rod", 4) },
    results = { { type = "item", name = "er-steel-ball", amount = 2 } },
    subgroup = "er-intermediates",
    order = "02[er-steel-ball]-a[standard]"
  },
  {
    type = "recipe",
    name = "er-lathe-steel-ball-high",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-steel-ball", "intermediates"),
    subgroup = "er-intermediates",
    order = "02[er-steel-ball]-b[alloy]",
    ingredients = { item_ing("steel-plate", 1) },
    results = { { type = "item", name = "er-steel-ball", amount = 4 } }
  },
  {
    type = "recipe",
    name = "er-roll-steel-ball",
    categories = { "er-rolling" },
    enabled = false,
    energy_required = 1.2,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-steel-ball", "intermediates"),
    subgroup = "er-intermediates",
    order = "02[er-steel-ball]-c[roll]",
    ingredients = { { type = "fluid", name = "er-molten-steel", amount = 10 } },
    results = { { type = "item", name = "er-steel-ball", amount = 5 } }
  },

  -- `er-bearing`: Route A (Dry machined bearing), Route B (Lubricant-cooled high-yield lathe bearing)
  {
    type = "recipe",
    name = "er-bearing",
    categories = { "er-precision-machining", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = true,
    ingredients = {
      item_ing("er-steel-ball", 2),
      item_ing("iron-plate", 1)
    },
    results = { { type = "item", name = "er-bearing", amount = 1 } },
    subgroup = "er-intermediates",
    order = "03[er-bearing]-a[standard]"
  },
  {
    type = "recipe",
    name = "er-lathe-lubricated-bearing",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-bearing", "intermediates"),
    subgroup = "er-intermediates",
    order = "03[er-bearing]-b[lubricated]",
    ingredients = {
      item_ing("er-steel-ball", 3),
      item_ing("steel-plate", 1),
      { type = "fluid", name = "lubricant", amount = 10 }
    },
    results = { { type = "item", name = "er-bearing", amount = 3 } }
  },

  -- `er-electromagnetic-coil`: Route A (Workshop winding), Route B (Precision Lathe high-density winding)
  {
    type = "recipe",
    name = "er-electromagnetic-coil",
    categories = { "crafting", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = true,
    ingredients = {
      item_ing("er-iron-rod", 1),
      item_ing("copper-cable", 4)
    },
    results = { { type = "item", name = "er-electromagnetic-coil", amount = 1 } },
    subgroup = "er-intermediates",
    order = "04[er-electromagnetic-coil]-a[standard]"
  },
  {
    type = "recipe",
    name = "er-lathe-electromagnetic-coil",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-electromagnetic-coil", "intermediates"),
    subgroup = "er-intermediates",
    order = "04[er-electromagnetic-coil]-b[lathe]",
    ingredients = {
      item_ing("steel-plate", 1),
      item_ing("copper-cable", 6)
    },
    results = { { type = "item", name = "er-electromagnetic-coil", amount = 2 } }
  },

  -- `er-small-motor`: Route A (Standard coil+bearing motor), Route B (Superconducting high-yield motor)
  {
    type = "recipe",
    name = "er-small-motor",
    categories = { "crafting", "er-mechanical-crafting", "er-precision-machining" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    ingredients = {
      item_ing("er-electromagnetic-coil", 2),
      item_ing("er-bearing", 1),
      item_ing("er-iron-rod", 1)
    },
    results = { { type = "item", name = "er-small-motor", amount = 1 } },
    subgroup = "er-intermediates",
    order = "05[er-small-motor]-a[standard]"
  },
  {
    type = "recipe",
    name = "er-lathe-superconducting-motor",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-small-motor", "intermediates"),
    subgroup = "er-intermediates",
    order = "05[er-small-motor]-b[superconducting]",
    ingredients = {
      item_ing("er-superconducting-wire", 1),
      item_ing("er-bearing", 1),
      item_ing("steel-plate", 1)
    },
    results = { { type = "item", name = "er-small-motor", amount = 3 } }
  },

  -- `er-precision-frame`: Route A (Standard structural), Route B (Precision Lathe; + Route C Rolling Mill & Route D Optical)
  {
    type = "recipe",
    name = "er-precision-frame",
    categories = { "crafting", "advanced-crafting", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 6.0,
    allow_productivity = true,
    ingredients = {
      item_ing("steel-plate", 4),
      item_ing("copper-plate", 2),
      item_ing("er-iron-rod", 4)
    },
    results = { { type = "item", name = "er-precision-frame", amount = 1 } },
    subgroup = "er-intermediates",
    order = "06[er-precision-frame]-a[standard]"
  },
  {
    type = "recipe",
    name = "er-lathe-precision-frame",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-precision-frame", "intermediates"),
    subgroup = "er-intermediates",
    order = "06[er-precision-frame]-b[lathe]",
    ingredients = {
      item_ing("steel-plate", 5),
      item_ing("er-bearing", 2),
      item_ing("copper-plate", 2)
    },
    results = { { type = "item", name = "er-precision-frame", amount = 2 } }
  },

  -- `er-crusher-screener` Mineral Beneficiation Routes (Stone -> Quartz Sand; Ore crushing enrichment)
  {
    type = "recipe",
    name = "er-crush-stone-quartz",
    categories = { "er-crushing-screening" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-quartz-sand", "intermediates"),
    subgroup = "er-intermediates",
    order = "06b[er-quartz-sand]-a[crush]",
    ingredients = { item_ing("stone", 3) },
    results = { { type = "item", name = "er-quartz-sand", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-crush-iron-ore",
    categories = { "er-crushing-screening" },
    enabled = false,
    energy_required = 2.5,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = {
      { icon = "__base__/graphics/icons/iron-ore.png", icon_size = 64 },
      { icon = "__engineering-revolution__/graphics/works/crusher-screener/icon.png", icon_size = 64, scale = 0.23, shift = { 8, 8 } }
    },
    subgroup = "er-intermediates",
    order = "06c[beneficiation]-a[iron]",
    ingredients = { item_ing("iron-ore", 4), item_ing("er-mineral-tailings", 4) },
    results = {
      { type = "item", name = "iron-ore", amount = 5, ignored_by_productivity = 4 }
    }
  },
  {
    type = "recipe",
    name = "er-crush-copper-ore",
    categories = { "er-crushing-screening" },
    enabled = false,
    energy_required = 2.5,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = {
      { icon = "__base__/graphics/icons/copper-ore.png", icon_size = 64 },
      { icon = "__engineering-revolution__/graphics/works/crusher-screener/icon.png", icon_size = 64, scale = 0.23, shift = { 8, 8 } }
    },
    subgroup = "er-intermediates",
    order = "06c[beneficiation]-b[copper]",
    ingredients = { item_ing("copper-ore", 4), item_ing("er-mineral-tailings", 4) },
    results = {
      { type = "item", name = "copper-ore", amount = 5, ignored_by_productivity = 4 }
    }
  },

  -- `er-glass-sheet`: Route A (Smelter firing from quartz sand), Route B (Blast furnace continuous glass)
  {
    type = "recipe",
    name = "er-glass-sheet",
    categories = { "smelting", "er-central-smelting" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    ingredients = { item_ing("er-quartz-sand", 2) },
    results = { { type = "item", name = "er-glass-sheet", amount = 1 } },
    subgroup = "er-intermediates",
    order = "07[er-glass-sheet]-a[smelt]"
  },
  {
    type = "recipe",
    name = "er-blast-glass-sheet",
    categories = { "er-blast-smelting" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-glass-sheet", "intermediates"),
    subgroup = "er-intermediates",
    order = "07[er-glass-sheet]-b[blast]",
    ingredients = {
      item_ing("er-quartz-sand", 3),
      item_ing("stone", 1)
    },
    results = { { type = "item", name = "er-glass-sheet", amount = 3 } }
  },

  -- `er-optical-glass`: Route A (Thermal annealing in central smelter), Route B (Precision Lathe grinding)
  {
    type = "recipe",
    name = "er-optical-glass",
    categories = { "er-central-smelting" },
    enabled = false,
    energy_required = 6.0,
    allow_productivity = true,
    ingredients = { item_ing("er-glass-sheet", 3) },
    results = { { type = "item", name = "er-optical-glass", amount = 1 } },
    subgroup = "er-intermediates",
    order = "08[er-optical-glass]-a[anneal]"
  },
  {
    type = "recipe",
    name = "er-lathe-optical-glass",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 4.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-optical-glass", "intermediates"),
    subgroup = "er-intermediates",
    order = "08[er-optical-glass]-b[lathe]",
    ingredients = {
      item_ing("er-glass-sheet", 2),
      item_ing("er-quartz-sand", 1)
    },
    results = { { type = "item", name = "er-optical-glass", amount = 1 } }
  },

  -- Coal-Tar / Coal-Gasification Multi-Route Chemistry (oil-free identical sulfur & plastic-bar!)
  {
    type = "recipe",
    name = "er-distill-coal-tar",
    categories = { "er-distillation" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-coal-gas", "fluids"),
    subgroup = "er-chemistry",
    order = "b-distill-06[coal-tar]",
    ingredients = {
      item_ing("coal", 8),
      { type = "fluid", name = "steam", amount = 50 }
    },
    results = {
      { type = "fluid", name = "er-coal-gas", amount = 60 },
      { type = "fluid", name = "heavy-oil", amount = 20 },
      { type = "fluid", name = "light-oil", amount = 15 }
    }
  },
  {
    type = "recipe",
    name = "er-coal-gas-sulfur",
    categories = { "chemistry", "crafting-with-fluid", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = {
      { icon = "__base__/graphics/icons/sulfur.png", icon_size = 64 },
      { icon = "__base__/graphics/icons/coal.png", icon_size = 64, scale = 0.24, shift = { 8, 8 } }
    },
    subgroup = "er-chemistry",
    order = "d-chem-01[coal-gas-sulfur]",
    ingredients = {
      { type = "fluid", name = "er-coal-gas", amount = 30 },
      { type = "fluid", name = "water", amount = 30 }
    },
    results = { { type = "item", name = "sulfur", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-oil-gas-sulfur",
    categories = { "chemistry", "crafting-with-fluid", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = {
      { icon = "__base__/graphics/icons/sulfur.png", icon_size = 64 },
      { icon = "__base__/graphics/icons/fluid/petroleum-gas.png", icon_size = 64, scale = 0.24, shift = { 8, 8 } }
    },
    subgroup = "er-chemistry",
    order = "d-chem-02[oil-gas-sulfur]",
    ingredients = {
      { type = "fluid", name = "petroleum-gas", amount = 30 },
      { type = "fluid", name = "water", amount = 30 }
    },
    results = { { type = "item", name = "sulfur", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-coal-gas-plastic",
    categories = { "chemistry", "crafting-with-fluid" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = {
      { icon = "__base__/graphics/icons/plastic-bar.png", icon_size = 64 },
      { icon = "__base__/graphics/icons/coal.png", icon_size = 64, scale = 0.24, shift = { 8, 8 } }
    },
    subgroup = "er-chemistry",
    order = "d-chem-03[coal-gas-plastic]",
    ingredients = {
      { type = "fluid", name = "er-coal-gas", amount = 25 },
      item_ing("coal", 1)
    },
    results = { { type = "item", name = "plastic-bar", amount = 2 } }
  }
}

-- ============================================================================
-- 2B. 8 Flat, Tierless Discipline Science Cards — Multi-Route Shared Machines (#24)
--     Zero dedicated card-only factories; `er-card-mechanical` is hand-craftable at tick 0!
-- ============================================================================
local science_card_recipes = {
  -- 1. Mechanical Card (`M`): unlocked at Tick 0 (hand + workshop) + Precision Lathe high-yield route
  {
    type = "recipe",
    name = "er-card-mechanical",
    categories = { "crafting", "er-mechanical-crafting" },
    enabled = true,
    energy_required = 8.0,
    allow_productivity = true,
    subgroup = "er-science-cards",
    order = "01[mechanical]-a[common]",
    ingredients = {
      item_ing("iron-gear-wheel", 2),
      item_ing("er-iron-rod", 1)
    },
    results = { { type = "item", name = "er-card-mechanical", amount = 1 } }
  },
  {
    type = "recipe",
    name = "er-card-mechanical-precision",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "01[mechanical]-b[precision]",
    ingredients = {
      item_ing("er-bearing", 2),
      item_ing("er-shaft", 1)
    },
    results = { { type = "item", name = "er-card-mechanical", amount = 3 } }
  },

  -- 2. Thermal Card (`T`): Heat-pipe assay + Central Smelter sintering + High-temp Blast Furnace route
  {
    type = "recipe",
    name = "er-card-thermal",
    categories = { "er-mechanical-crafting", "er-cryo-exchange" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    subgroup = "er-science-cards",
    order = "02[thermal]-a[common]",
    ingredients = {
      item_ing("copper-plate", 2),
      item_ing("er-heat-pipe", 1),
      item_ing("coal", 1)
    },
    results = { { type = "item", name = "er-card-thermal", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-card-thermal-sinter",
    categories = { "er-central-smelting" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "02[thermal]-b[smelter]",
    ingredients = { item_ing("er-heat-pipe", 2) },
    results = { { type = "item", name = "er-card-thermal", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-card-thermal-high",
    categories = { "er-blast-smelting" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "02[thermal]-c[high]",
    ingredients = {
      item_ing("steel-plate", 1),
      item_ing("er-heat-pipe", 1)
    },
    results = { { type = "item", name = "er-card-thermal", amount = 4 } }
  },

  -- 3. Material Card (`A`): Crusher/Workshop metallurgical coupons + Hot Rolling route + Induction Vacuum route
  {
    type = "recipe",
    name = "er-card-material",
    categories = { "er-crushing-screening", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    subgroup = "er-science-cards",
    order = "03[material]-a[common]",
    ingredients = {
      item_ing("steel-plate", 1),
      item_ing("copper-plate", 1),
      item_ing("stone-brick", 1)
    },
    results = { { type = "item", name = "er-card-material", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-card-material-rolling",
    categories = { "er-rolling" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "03[material]-b[rolling]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel", amount = 20 },
      item_ing("copper-plate", 1)
    },
    results = { { type = "item", name = "er-card-material", amount = 4 } }
  },
  {
    type = "recipe",
    name = "er-card-material-induction",
    categories = { "er-induction-smelting" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "03[material]-c[induction]",
    ingredients = { item_ing("er-precision-frame", 1) },
    results = { { type = "item", name = "er-card-material", amount = 6 } }
  },

  -- 4. Fluid Card (`F`): Steam flowmetering route + Counterflow Heat-Exchanger coolant route
  {
    type = "recipe",
    name = "er-card-fluid",
    categories = { "crafting-with-fluid", "er-mechanical-crafting", "er-cryo-exchange" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    subgroup = "er-science-cards",
    order = "04[fluid]-a[common]",
    ingredients = {
      item_ing("pipe", 2),
      item_ing("iron-gear-wheel", 1),
      { type = "fluid", name = "steam", amount = 50 }
    },
    results = { { type = "item", name = "er-card-fluid", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-card-fluid-coolant",
    categories = { "er-cryo-exchange" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "04[fluid]-b[coolant]",
    ingredients = {
      item_ing("steel-plate", 1),
      item_ing("pipe", 1),
      { type = "fluid", name = "er-thermal-coolant", amount = 25 }
    },
    results = { { type = "item", name = "er-card-fluid", amount = 4 } }
  },

  -- 5. Chemical Card (`H`): Petroleum-gas route + Coal-gas oil-free route + Polymer/Acid high-yield route
  {
    type = "recipe",
    name = "er-card-chemical",
    categories = { "chemistry", "crafting-with-fluid", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    subgroup = "er-science-cards",
    order = "05[chemical]-a[petroleum]",
    ingredients = {
      item_ing("sulfur", 2),
      item_ing("er-glass-sheet", 2),
      { type = "fluid", name = "petroleum-gas", amount = 40 }
    },
    results = { { type = "item", name = "er-card-chemical", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-card-chemical-coal-gas",
    categories = { "chemistry", "crafting-with-fluid", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "05[chemical]-b[coal-gas]",
    ingredients = {
      item_ing("sulfur", 2),
      item_ing("er-glass-sheet", 2),
      { type = "fluid", name = "er-coal-gas", amount = 40 }
    },
    results = { { type = "item", name = "er-card-chemical", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-card-chemical-catalytic",
    categories = { "chemistry", "crafting-with-fluid" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "05[chemical]-c[catalytic]",
    ingredients = {
      item_ing("plastic-bar", 1),
      item_ing("er-glass-sheet", 1),
      { type = "fluid", name = "sulfuric-acid", amount = 20 }
    },
    results = { { type = "item", name = "er-card-chemical", amount = 5 } }
  },

  -- 6. Electrical Card (`E`): Coil/circuit bench route + Superconducting high-yield route
  {
    type = "recipe",
    name = "er-card-electrical",
    categories = { "er-mechanical-crafting", "er-precision-machining" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    subgroup = "er-science-cards",
    order = "06[electrical]-a[common]",
    ingredients = {
      item_ing("electronic-circuit", 2),
      item_ing("er-electromagnetic-coil", 2),
      item_ing("copper-plate", 1)
    },
    results = { { type = "item", name = "er-card-electrical", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-card-electrical-supercond",
    categories = { "er-magnetic-sorting", "er-precision-machining" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "06[electrical]-b[supercond]",
    ingredients = {
      item_ing("er-superconducting-wire", 1),
      item_ing("advanced-circuit", 1)
    },
    results = { { type = "item", name = "er-card-electrical", amount = 5 } }
  },

  -- 7. Optical Card (`O`): Optical Processor standard route + Focused lithography high-yield route
  {
    type = "recipe",
    name = "er-card-optical",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    subgroup = "er-science-cards",
    order = "07[optical]-a[common]",
    ingredients = {
      item_ing("er-optical-glass", 2),
      item_ing("steel-plate", 1),
      item_ing("copper-plate", 2)
    },
    results = { { type = "item", name = "er-card-optical", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-card-optical-focused",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "07[optical]-b[focused]",
    ingredients = {
      item_ing("er-optical-glass", 1),
      item_ing("advanced-circuit", 1),
      item_ing("processing-unit", 1)
    },
    results = { { type = "item", name = "er-card-optical", amount = 6 } }
  },

  -- 8. Control Card (`C`): Precision instrument route + Integrated processor high-yield route
  {
    type = "recipe",
    name = "er-card-control",
    categories = { "er-precision-machining", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    subgroup = "er-science-cards",
    order = "08[control]-a[common]",
    ingredients = {
      item_ing("electronic-circuit", 2),
      item_ing("er-bearing", 1),
      item_ing("copper-cable", 2)
    },
    results = { { type = "item", name = "er-card-control", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-card-control-integrated",
    categories = { "er-optical-processing", "er-precision-machining" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    subgroup = "er-science-cards",
    order = "08[control]-b[integrated]",
    ingredients = {
      item_ing("processing-unit", 1),
      item_ing("er-optical-glass", 1),
      item_ing("er-bearing", 1)
    },
    results = { { type = "item", name = "er-card-control", amount = 5 } }
  }
}

-- Legacy v0.1.0 `er-engineering-data` recipe kept hidden (never `= nil`!)
recipes[#recipes + 1] = {
  type = "recipe", name = "er-shaft-endurance-test",
  categories = { "er-mechanical-crafting" }, enabled = false, hidden = true,
  hidden_in_factoriopedia = true, auto_recycle = false,
  subgroup = "er-intermediates", order = "z-legacy[shaft-test]",
  icons = gfx.icons("er-engineering-data", "intermediates"),
  energy_required = 18, allow_productivity = true, allow_decomposition = false,
  ingredients = {
    item_ing("er-precision-frame", 1), item_ing("iron-gear-wheel", 6),
    item_ing("advanced-circuit", 3)
  },
  results = { { type = "item", name = "er-engineering-data", amount = 1 } }
}

-- 3. Metallurgy Engineering Process Recipes (Blast Smelting, Casting, Rolling)
-- ============================================================================
local metallurgy_recipes = {
  -- Blast Smelting (er-blast-furnace: 1 optional fluid in + 1 fluid out; +25% yield!)
  {
    type = "recipe",
    name = "er-melt-iron-ore",
    categories = { "er-blast-smelting" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    icons = gfx.icons("er-molten-iron", "fluids"),
    subgroup = "er-metallurgy",
    order = "b-melt-01[iron]",
    ingredients = {
      item_ing("iron-ore", 4)
    },
    results = {
      { type = "fluid", name = "er-molten-iron", amount = 50, temperature = 1500 }
    }
  },
  {
    type = "recipe",
    name = "er-melt-copper-ore",
    categories = { "er-blast-smelting" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    icons = gfx.icons("er-molten-copper", "fluids"),
    subgroup = "er-metallurgy",
    order = "b-melt-02[copper]",
    ingredients = {
      item_ing("copper-ore", 4)
    },
    results = {
      { type = "fluid", name = "er-molten-copper", amount = 50, temperature = 1100 }
    }
  },
  {
    type = "recipe",
    name = "er-melt-steel",
    categories = { "er-blast-smelting" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    icons = gfx.icons("er-molten-steel", "fluids"),
    subgroup = "er-metallurgy",
    order = "b-melt-03[steel]",
    ingredients = {
      { type = "fluid", name = "er-molten-iron", amount = 40 },
      item_ing("coal", 1)
    },
    results = {
      { type = "fluid", name = "er-molten-steel", amount = 10, temperature = 1600 }
    }
  },

  -- Direct Molten Casting (er-casting-machine: 1 fluid in + 0 fluid out)
  {
    type = "recipe",
    name = "er-cast-iron-plate",
    categories = { "er-casting" },
    enabled = false,
    energy_required = 1.6,
    allow_productivity = true,
    icons = casting_icons("iron-plate"),
    subgroup = "er-metallurgy",
    order = "c-cast-01[iron-plate]",
    ingredients = {
      { type = "fluid", name = "er-molten-iron", amount = 20 }
    },
    results = {
      { type = "item", name = "iron-plate", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-cast-iron-gear",
    categories = { "er-casting" },
    enabled = false,
    energy_required = 1.0,
    allow_productivity = true,
    icons = casting_icons("iron-gear-wheel"),
    subgroup = "er-metallurgy",
    order = "c-cast-02[iron-gear]",
    ingredients = {
      { type = "fluid", name = "er-molten-iron", amount = 15 }
    },
    results = {
      { type = "item", name = "iron-gear-wheel", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-cast-pipe",
    categories = { "er-casting" },
    enabled = false,
    energy_required = 0.8,
    allow_productivity = true,
    icons = casting_icons("pipe"),
    subgroup = "er-metallurgy",
    order = "c-cast-03[pipe]",
    ingredients = {
      { type = "fluid", name = "er-molten-iron", amount = 10 }
    },
    results = {
      { type = "item", name = "pipe", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-cast-iron-stick",
    categories = { "er-casting" },
    enabled = false,
    energy_required = 0.8,
    allow_productivity = true,
    icons = casting_icons("iron-stick"),
    subgroup = "er-metallurgy",
    order = "c-cast-04[iron-stick]",
    ingredients = {
      { type = "fluid", name = "er-molten-iron", amount = 10 }
    },
    results = {
      { type = "item", name = "iron-stick", amount = 3 }
    }
  },
  {
    type = "recipe",
    name = "er-cast-copper-plate",
    categories = { "er-casting" },
    enabled = false,
    energy_required = 1.6,
    allow_productivity = true,
    icons = casting_icons("copper-plate"),
    subgroup = "er-metallurgy",
    order = "c-cast-05[copper-plate]",
    ingredients = {
      { type = "fluid", name = "er-molten-copper", amount = 20 }
    },
    results = {
      { type = "item", name = "copper-plate", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-cast-copper-cable",
    categories = { "er-casting" },
    enabled = false,
    energy_required = 0.8,
    allow_productivity = true,
    icons = casting_icons("copper-cable"),
    subgroup = "er-metallurgy",
    order = "c-cast-06[copper-cable]",
    ingredients = {
      { type = "fluid", name = "er-molten-copper", amount = 10 }
    },
    results = {
      { type = "item", name = "copper-cable", amount = 3 }
    }
  },
  {
    type = "recipe",
    name = "er-cast-steel-plate",
    categories = { "er-casting" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = true,
    icons = casting_icons("steel-plate"),
    subgroup = "er-metallurgy",
    order = "c-cast-07[steel-plate]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel", amount = 10 }
    },
    results = {
      { type = "item", name = "steel-plate", amount = 1 }
    }
  },

  -- Mechanical Hot Rolling (er-rolling-mill: shaft-RPM driven, 1 fluid in + 0 fluid out)
  {
    type = "recipe",
    name = "er-roll-steel-plate",
    categories = { "er-rolling" },
    enabled = false,
    energy_required = 2.5,
    allow_productivity = true,
    icons = gfx.icons("er-rolling-mill", "metallurgy"),
    subgroup = "er-metallurgy",
    order = "d-roll-01[steel-plate]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel", amount = 20 }
    },
    results = {
      { type = "item", name = "steel-plate", amount = 3 }
    }
  },
  {
    type = "recipe",
    name = "er-roll-rail",
    categories = { "er-rolling" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = false,
    icons = gfx.icons("er-rolling-mill", "metallurgy"),
    subgroup = "er-metallurgy",
    order = "d-roll-02[rail]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel", amount = 10 },
      item_ing("stone", 1)
    },
    results = {
      { type = "item", name = "rail", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-roll-precision-frame",
    categories = { "er-rolling" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-precision-frame", "intermediates"),
    subgroup = "er-metallurgy",
    order = "d-roll-03[precision-frame]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel", amount = 20 },
      item_ing("copper-plate", 2),
      item_ing("er-iron-rod", 2)
    },
    results = {
      { type = "item", name = "er-precision-frame", amount = 2 }
    }
  }
}

-- ============================================================================
-- 4. Chemistry Engineering Process Recipes (Distillation & Reflux)
--    er-distillation-stage: 2 fluid inputs + 3 fluid outputs
--    er-reflux-condenser:   2 fluid inputs + 2 fluid outputs
-- ============================================================================
local chemistry_recipes = {
  {
    type = "recipe",
    name = "er-distill-crude-balanced",
    categories = { "er-distillation" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    icons = gfx.icons("er-distillation-stage", "chemistry"),
    subgroup = "er-chemistry",
    order = "b-distill-01[balanced]",
    ingredients = {
      { type = "fluid", name = "crude-oil", amount = 100 }
    },
    results = {
      { type = "fluid", name = "heavy-oil", amount = 30 },
      { type = "fluid", name = "light-oil", amount = 45 },
      { type = "fluid", name = "petroleum-gas", amount = 55 }
    }
  },
  {
    type = "recipe",
    name = "er-distill-crude-light-bias",
    categories = { "er-distillation" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    icons = gfx.icons("er-distillation-stage", "chemistry"),
    subgroup = "er-chemistry",
    order = "b-distill-02[light-bias]",
    ingredients = {
      { type = "fluid", name = "crude-oil", amount = 100 },
      { type = "fluid", name = "er-reflux-vapor", amount = 25 }
    },
    results = {
      { type = "fluid", name = "heavy-oil", amount = 10 },
      { type = "fluid", name = "light-oil", amount = 55 },
      { type = "fluid", name = "petroleum-gas", amount = 75 }
    }
  },
  {
    type = "recipe",
    name = "er-distill-crude-heavy-bias",
    categories = { "er-distillation" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    icons = gfx.icons("er-distillation-stage", "chemistry"),
    subgroup = "er-chemistry",
    order = "b-distill-03[heavy-bias]",
    ingredients = {
      { type = "fluid", name = "crude-oil", amount = 100 },
      { type = "fluid", name = "steam", amount = 25 }
    },
    results = {
      { type = "fluid", name = "heavy-oil", amount = 65 },
      { type = "fluid", name = "light-oil", amount = 35 },
      { type = "fluid", name = "petroleum-gas", amount = 25 }
    }
  },
  -- Downstream multi-stage cascade cuts (upstream heavy/light outputs feed downstream stages!)
  {
    type = "recipe",
    name = "er-distill-heavy-cut",
    categories = { "er-distillation" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    icons = gfx.icons("er-distillation-stage", "chemistry"),
    subgroup = "er-chemistry",
    order = "b-distill-04[heavy-cut]",
    ingredients = {
      { type = "fluid", name = "heavy-oil", amount = 60 },
      { type = "fluid", name = "er-reflux-vapor", amount = 15, ignored_by_stats = 10 }
    },
    results = {
      { type = "fluid", name = "light-oil", amount = 45 },
      { type = "fluid", name = "petroleum-gas", amount = 35 },
      { type = "fluid", name = "er-reflux-vapor", amount = 10, temperature = 220, ignored_by_productivity = 10, ignored_by_stats = 10 }
    }
  },
  {
    type = "recipe",
    name = "er-distill-light-cut",
    categories = { "er-distillation" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    icons = gfx.icons("er-distillation-stage", "chemistry"),
    subgroup = "er-chemistry",
    order = "b-distill-05[light-cut]",
    ingredients = {
      { type = "fluid", name = "light-oil", amount = 60 },
      { type = "fluid", name = "steam", amount = 20 }
    },
    results = {
      { type = "fluid", name = "petroleum-gas", amount = 65 },
      { type = "fluid", name = "er-reflux-vapor", amount = 20, temperature = 220 }
    }
  },
  {
    type = "recipe",
    name = "er-condense-reflux-vapor",
    categories = { "er-reflux" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    icons = gfx.icons("er-reflux-vapor", "fluids"),
    subgroup = "er-chemistry",
    order = "c-reflux-01[water]",
    ingredients = {
      { type = "fluid", name = "light-oil", amount = 30 },
      { type = "fluid", name = "water", amount = 50 }
    },
    results = {
      { type = "fluid", name = "er-reflux-vapor", amount = 50, temperature = 220 },
      { type = "fluid", name = "steam", amount = 50, temperature = 165, ignored_by_productivity = 50 }
    }
  },
  {
    type = "recipe",
    name = "er-condense-reflux-cryo",
    categories = { "er-reflux" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    icons = gfx.icons("er-reflux-condenser", "chemistry"),
    subgroup = "er-chemistry",
    order = "c-reflux-02[cryo]",
    ingredients = {
      { type = "fluid", name = "light-oil", amount = 30 },
      { type = "fluid", name = "er-thermal-coolant", amount = 50, maximum_temperature = 30, ignored_by_stats = 50 }
    },
    results = {
      { type = "fluid", name = "er-reflux-vapor", amount = 60, temperature = 220 },
      { type = "fluid", name = "er-thermal-coolant", amount = 50, temperature = 80, ignored_by_productivity = 50, ignored_by_stats = 50 }
    }
  }
}

-- ============================================================================
-- 5. Cryogenics & Thermal Exchange Recipes
--    Strictly obeys Q_hot == Q_cold + W_electric thermodynamic conservation!
-- ============================================================================
local cryo_recipes = {
  {
    type = "recipe",
    name = "er-make-thermal-coolant",
    categories = { "chemistry", "er-cryo-exchange" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    icons = gfx.icons("er-thermal-coolant", "fluids"),
    subgroup = "er-cryogenics",
    order = "b-coolant-01[make]",
    ingredients = {
      { type = "fluid", name = "water", amount = 100 },
      item_ing("iron-plate", 1),
      item_ing("copper-plate", 1)
    },
    results = {
      { type = "fluid", name = "er-thermal-coolant", amount = 100, temperature = 15 }
    }
  },
  -- Heat Pump Chill: 40 coolant @ 15°C + 3.6s * 1 MW (3600 kJ) ->
  --   20 coolant @ -80°C (Q_c = 3800 kJ removed) + 20 coolant @ 200°C (Q_h = 7400 kJ rejected = 3800 + 3600!)
  {
    type = "recipe",
    name = "er-heat-pump-chill",
    categories = { "er-heat-pump" },
    enabled = false,
    energy_required = 3.6,
    allow_productivity = false,
    allow_decomposition = false,
    icons = gfx.icons("er-heat-pump", "cryogenics"),
    subgroup = "er-cryogenics",
    order = "c-pump-01[chill]",
    ingredients = {
      { type = "fluid", name = "er-thermal-coolant", amount = 40, minimum_temperature = 15, maximum_temperature = 15, ignored_by_stats = 40 }
    },
    results = {
      { type = "fluid", name = "er-thermal-coolant", amount = 20, temperature = -80, fluidbox_index = 1, ignored_by_productivity = 20, ignored_by_stats = 20 },
      { type = "fluid", name = "er-thermal-coolant", amount = 20, temperature = 200, fluidbox_index = 2, ignored_by_productivity = 20, ignored_by_stats = 20 }
    }
  },
  -- Heat Pump Steam Co-Generation: chills 20 coolant -> -80°C while boiling 160 water -> 165°C steam!
  {
    type = "recipe",
    name = "er-heat-pump-steam",
    categories = { "er-heat-pump" },
    enabled = false,
    energy_required = 1.0,
    allow_productivity = false,
    allow_decomposition = false,
    icons = gfx.icons("er-heat-pump", "cryogenics"),
    subgroup = "er-cryogenics",
    order = "c-pump-02[steam]",
    ingredients = {
      { type = "fluid", name = "er-thermal-coolant", amount = 20, minimum_temperature = 15, maximum_temperature = 15, fluidbox_index = 1, ignored_by_stats = 20 },
      { type = "fluid", name = "water", amount = 160, fluidbox_index = 2 }
    },
    results = {
      { type = "fluid", name = "er-thermal-coolant", amount = 20, temperature = -80, fluidbox_index = 1, ignored_by_productivity = 20, ignored_by_stats = 20 },
      { type = "fluid", name = "steam", amount = 160, temperature = 165, fluidbox_index = 2, ignored_by_productivity = 160 }
    }
  },
  -- Counter-Flow Heat Exchanger recipe (alongside passive no-recipe coolant<->coolant crossover!)
  {
    type = "recipe",
    name = "er-counterflow-cool",
    categories = { "er-cryo-exchange" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = false,
    allow_decomposition = false,
    icons = gfx.icons("er-heat-exchanger", "cryogenics"),
    subgroup = "er-cryogenics",
    order = "d-exch-01[counterflow]",
    ingredients = {
      { type = "fluid", name = "steam", amount = 100, minimum_temperature = 165, maximum_temperature = 165, fluidbox_index = 1 },
      { type = "fluid", name = "er-thermal-coolant", amount = 15, minimum_temperature = 15, maximum_temperature = 15, fluidbox_index = 2, ignored_by_stats = 15 }
    },
    results = {
      { type = "fluid", name = "water", amount = 100, fluidbox_index = 1, ignored_by_productivity = 100 },
      { type = "fluid", name = "er-thermal-coolant", amount = 15, temperature = 115, fluidbox_index = 2, ignored_by_productivity = 15, ignored_by_stats = 15 }
    }
  },
  -- Cooling Tower Heat Rejection (1 fluid in + 1 fluid out, boosted by airflow!)
  {
    type = "recipe",
    name = "er-cooling-tower-reject",
    categories = { "er-cooling-tower" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = false,
    allow_decomposition = false,
    icons = gfx.icons("er-cooling-tower", "cryogenics"),
    subgroup = "er-cryogenics",
    order = "e-tower-01[reject-coolant]",
    ingredients = {
      { type = "fluid", name = "er-thermal-coolant", amount = 50, minimum_temperature = 40, ignored_by_stats = 50 }
    },
    results = {
      { type = "fluid", name = "er-thermal-coolant", amount = 50, temperature = 15, ignored_by_productivity = 50, ignored_by_stats = 50 }
    }
  },
  {
    type = "recipe",
    name = "er-cooling-tower-condense-steam",
    categories = { "er-cooling-tower" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = false,
    allow_decomposition = false,
    icons = gfx.icons("er-cooling-tower", "cryogenics"),
    subgroup = "er-cryogenics",
    order = "e-tower-02[condense-steam]",
    ingredients = {
      { type = "fluid", name = "steam", amount = 100 }
    },
    results = {
      { type = "fluid", name = "water", amount = 100, ignored_by_productivity = 100 }
    }
  },
  -- Superconducting Coil Cryogenic Circulation (chilled coolant < 0°C -> warmed 15°C)
  {
    type = "recipe",
    name = "er-cryo-coil-cooling",
    categories = { "er-cryo-cooling" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = false,
    allow_decomposition = false,
    icons = gfx.icons("er-superconducting-coil", "electromagnetism"),
    subgroup = "er-electromagnetism",
    order = "c-coil-01[cryo-cooling]",
    ingredients = {
      { type = "fluid", name = "er-thermal-coolant", amount = 20, maximum_temperature = -0.1, ignored_by_stats = 20 }
    },
    results = {
      { type = "fluid", name = "er-thermal-coolant", amount = 20, temperature = 15, ignored_by_productivity = 20, ignored_by_stats = 20 }
    }
  },
  -- Cryogenic Magnetic-Confinement Fusion Cycle (#36: 10 MW electric + cryo <= -20°C -> 58.2 MW 500°C steam + 320°C return)
  {
    type = "recipe",
    name = "er-fusion-confinement-cycle",
    categories = { "er-fusion-cycle" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = false,
    allow_decomposition = false,
    icons = gfx.icons("er-fusion-reactor", "cryogenics"),
    subgroup = "er-cryogenics",
    order = "f-fusion-01[confinement-cycle]",
    ingredients = {
      { type = "fluid", name = "er-subterranean-brine", amount = 30, fluidbox_index = 1 },
      { type = "fluid", name = "water", amount = 1200, fluidbox_index = 2 },
      { type = "fluid", name = "er-thermal-coolant", amount = 20, maximum_temperature = -20.0, fluidbox_index = 3, ignored_by_stats = 20 }
    },
    results = {
      { type = "fluid", name = "steam", amount = 1200, temperature = 500, fluidbox_index = 1, ignored_by_productivity = 1200 },
      { type = "fluid", name = "er-thermal-coolant", amount = 20, temperature = 320, fluidbox_index = 2, ignored_by_productivity = 20, ignored_by_stats = 20 }
    }
  }
}

-- ============================================================================
-- 6. Industrial Optics Processing Recipes (er-optical-processor, 0 fluidboxes)
-- ============================================================================
local optics_recipes = {
  {
    type = "recipe",
    name = "er-optical-precision-frame",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-precision-frame", "intermediates"),
    subgroup = "er-optics",
    order = "b-opt-01[precision-frame]",
    ingredients = {
      item_ing("steel-plate", 4),
      item_ing("copper-plate", 2),
      item_ing("advanced-circuit", 2)
    },
    results = {
      { type = "item", name = "er-precision-frame", amount = 3 }
    }
  },
  {
    type = "recipe",
    name = "er-optical-advanced-circuit",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-optical-processor", "optics"),
    subgroup = "er-optics",
    order = "b-opt-02[advanced-circuit]",
    ingredients = {
      item_ing("electronic-circuit", 2),
      item_ing("plastic-bar", 2),
      item_ing("copper-cable", 4)
    },
    results = {
      { type = "item", name = "advanced-circuit", amount = 3 }
    }
  },
  {
    type = "recipe",
    name = "er-optical-processing-unit",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 6.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-optical-processor", "optics"),
    subgroup = "er-optics",
    order = "b-opt-03[processing-unit]",
    ingredients = {
      item_ing("electronic-circuit", 12),
      item_ing("advanced-circuit", 2),
      item_ing("er-optical-glass", 1)
    },
    results = {
      { type = "item", name = "processing-unit", amount = 3 }
    }
  },
  {
    type = "recipe",
    name = "er-optical-engineering-data",
    categories = { "er-optical-processing" },
    enabled = false,
    hidden = true,
    hidden_in_factoriopedia = true,
    auto_recycle = false,
    energy_required = 10.0,
    allow_productivity = true,
    icons = gfx.icons("er-engineering-data", "intermediates"),
    subgroup = "er-optics",
    order = "z-legacy[optical-engineering-data]",
    ingredients = {
      item_ing("er-precision-frame", 1),
      item_ing("advanced-circuit", 3),
      item_ing("copper-cable", 6)
    },
    results = {
      { type = "item", name = "er-engineering-data", amount = 1 }
    }
  }
}

-- ============================================================================
-- 7. Electromagnetism Processing Recipes (Magnetic Sorting & Induction Smelting)
-- ============================================================================
local em_recipes = {
  {
    type = "recipe",
    name = "er-mag-sort-iron",
    categories = { "er-magnetic-sorting" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    auto_recycle = false,
    icons = gfx.icons("er-magnetic-sorter", "electromagnetism"),
    subgroup = "er-electromagnetism",
    order = "b-mag-01[iron]",
    ingredients = {
      item_ing("iron-ore", 4)
    },
    results = {
      { type = "item", name = "iron-plate", amount = 5 }
    }
  },
  {
    type = "recipe",
    name = "er-mag-sort-copper",
    categories = { "er-magnetic-sorting" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    auto_recycle = false,
    icons = gfx.icons("er-magnetic-sorter", "electromagnetism"),
    subgroup = "er-electromagnetism",
    order = "b-mag-02[copper]",
    ingredients = {
      item_ing("copper-ore", 4)
    },
    results = {
      { type = "item", name = "copper-plate", amount = 5 }
    }
  },
  {
    type = "recipe",
    name = "er-mag-superconducting-wire",
    categories = { "er-magnetic-sorting" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    icons = gfx.icons("er-superconducting-wire", "intermediates"),
    subgroup = "er-electromagnetism",
    order = "b-mag-03[superconducting-wire]",
    ingredients = {
      item_ing("copper-cable", 6),
      item_ing("er-electromagnetic-coil", 2),
      item_ing("steel-plate", 1)
    },
    results = {
      { type = "item", name = "er-superconducting-wire", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-induct-steel",
    categories = { "er-induction-smelting" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    auto_recycle = false,
    icons = gfx.icons("er-induction-heater", "electromagnetism"),
    subgroup = "er-electromagnetism",
    order = "b-mag-04[induct-steel]",
    ingredients = {
      item_ing("iron-plate", 4)
    },
    results = {
      { type = "item", name = "steel-plate", amount = 1 }
    }
  }
}

-- ============================================================================
-- 8. High-Energy Particle Beam Recipes (er-particle-target, 0 fluidboxes)
--    Low-energy (>= 30 MeV, works on 1-cavity linear line): enrich steel & uranium
--    High-energy (>= 150 MeV, multi-cavity / ring): high-energy matrix
-- ============================================================================
local highenergy_recipes = {
  {
    type = "recipe",
    name = "er-beam-enrich-steel",
    categories = { "er-particle-processing" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    auto_recycle = false,
    icons = gfx.icons("er-particle-target", "highenergy"),
    subgroup = "er-highenergy",
    order = "b-beam-01[enrich-steel]",
    ingredients = {
      item_ing("iron-plate", 3),
      item_ing("coal", 1)
    },
    results = {
      { type = "item", name = "steel-plate", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-beam-enrich-uranium",
    categories = { "er-particle-processing" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-particle-target", "highenergy"),
    subgroup = "er-highenergy",
    order = "b-beam-02[enrich-uranium]",
    ingredients = {
      item_ing("uranium-ore", 10)
    },
    results = {
      { type = "item", name = "uranium-235", amount = 1 },
      { type = "item", name = "uranium-238", amount = 6 }
    }
  },
  {
    type = "recipe",
    name = "er-beam-high-energy-matrix",
    categories = { "er-particle-processing" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    icons = gfx.icons("er-high-energy-matrix", "intermediates"),
    subgroup = "er-highenergy",
    order = "b-beam-03[high-energy-matrix]",
    ingredients = {
      item_ing("er-precision-frame", 1),
      item_ing("er-superconducting-wire", 2),
      item_ing("processing-unit", 1)
    },
    results = {
      { type = "item", name = "er-high-energy-matrix", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-beam-engineering-data",
    categories = { "er-particle-processing" },
    enabled = false,
    hidden = true,
    hidden_in_factoriopedia = true,
    auto_recycle = false,
    energy_required = 8.0,
    allow_productivity = true,
    icons = gfx.icons("er-engineering-data", "intermediates"),
    subgroup = "er-highenergy",
    order = "z-legacy[beam-engineering-data]",
    ingredients = {
      item_ing("er-high-energy-matrix", 1),
      item_ing("processing-unit", 1),
      item_ing("advanced-circuit", 2)
    },
    results = {
      { type = "item", name = "er-engineering-data", amount = 4 }
    }
  }
}

-- ============================================================================
-- 9. Legacy Ground Joint-Run Trial Recipes (kept hidden & non-blocking until #38)
-- ============================================================================
local function make_joint_trial_phase_recipe(tier, phase, scale)
  local ings
  if phase == 1 then
    ings = {
      item_ing("iron-plate", 20 * scale),
      item_ing("copper-plate", 20 * scale),
      item_ing("steel-plate", 5 * scale),
      item_ing("iron-gear-wheel", 10 * scale)
    }
  elseif phase == 2 then
    ings = {
      item_ing("er-precision-frame", 5 * scale),
      item_ing("processing-unit", 5 * scale),
      { type = "fluid", name = "steam", amount = 150 * scale },
      { type = "fluid", name = "er-thermal-coolant", amount = 100 * scale }
    }
  else
    ings = {
      item_ing("iron-plate", 10 * scale),
      item_ing("copper-plate", 10 * scale),
      item_ing("steel-plate", 5 * scale),
      item_ing("er-precision-frame", 5 * scale),
      item_ing("processing-unit", 5 * scale),
      item_ing("er-high-energy-matrix", 5 * scale),
      item_ing("er-engineering-data", 5 * scale),
      { type = "fluid", name = "steam", amount = 150 * scale },
      { type = "fluid", name = "er-thermal-coolant", amount = 100 * scale }
    }
  end

  return {
    type = "recipe",
    name = string.format("er-joint-trial-t%d-p%d", tier, phase),
    categories = { "er-joint-trial" },
    enabled = true,
    hidden = true,
    hidden_in_factoriopedia = true,
    auto_recycle = false,
    energy_required = 5.0,
    allow_productivity = false,
    allow_decomposition = false,
    hide_from_player_crafting = true,
    icons = gfx.icons("er-joint-trial-hub", "endgame"),
    subgroup = "er-endgame",
    order = string.format("z-trial-t%d-p%d", tier, phase),
    ingredients = ings,
    results = {}
  }
end

local function make_joint_trial_recipe(tier, scale)
  return {
    type = "recipe",
    name = "er-joint-trial-tier-" .. tostring(tier),
    categories = { "er-joint-trial" },
    enabled = true,
    hidden = true,
    hidden_in_factoriopedia = true,
    auto_recycle = false,
    energy_required = 5.0,
    allow_productivity = false,
    allow_decomposition = false,
    hide_from_player_crafting = true,
    icons = gfx.icons("er-joint-trial-hub", "endgame"),
    subgroup = "er-endgame",
    order = string.format("z-trial-combined-%02d[tier-%d]", tier, tier),
    ingredients = {
      item_ing("iron-plate", 20 * scale),
      item_ing("copper-plate", 20 * scale),
      item_ing("steel-plate", 5 * scale),
      item_ing("iron-gear-wheel", 10 * scale),
      item_ing("er-precision-frame", 5 * scale),
      item_ing("processing-unit", 5 * scale),
      item_ing("er-high-energy-matrix", 5 * scale),
      item_ing("er-engineering-data", 5 * scale),
      { type = "fluid", name = "steam", amount = 150 * scale },
      { type = "fluid", name = "er-thermal-coolant", amount = 100 * scale }
    },
    results = {}
  }
end

local endgame_recipes = {}
for tier, scale in ipairs({ 1, 2, 4 }) do
  for phase = 1, 3 do
    endgame_recipes[#endgame_recipes + 1] = make_joint_trial_phase_recipe(tier, phase, scale)
  end
end
endgame_recipes[#endgame_recipes + 1] = make_joint_trial_recipe(1, 1)
endgame_recipes[#endgame_recipes + 1] = make_joint_trial_recipe(2, 2)
endgame_recipes[#endgame_recipes + 1] = make_joint_trial_recipe(3, 4)

-- ============================================================================
-- 10. PR-2c (#26): Unconditional Byproduct Disposal, Composite Ore Separation,
--     Optional Recycling & Fixed-Recipe Specialty Alloys
-- ============================================================================
local function disposal_icons(base_layers, sink_id, sink_domain)
  local layers = table.deepcopy(base_layers)
  local badge = gfx.icons(sink_id, sink_domain)[1]
  badge.scale = 0.24
  badge.shift = { 8, 8 }
  layers[#layers + 1] = badge
  return layers
end

local function base_item_icon(name)
  local proto = data.raw.item[name] or data.raw.fluid[name] or data.raw.ammo[name]
    or data.raw.capsule[name] or data.raw.tool[name] or data.raw.module[name]
  if proto and proto.icons then
    return table.deepcopy(proto.icons)
  elseif proto and proto.icon then
    return { { icon = proto.icon, icon_size = proto.icon_size or 64 } }
  end
  return gfx.icons(name, "intermediates")
end

local function make_solid_disposal(rname, item_name, amount, order_idx)
  return {
    type = "recipe",
    name = rname,
    categories = { "er-solid-disposal" },
    enabled = true,
    energy_required = 1.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true,
    icons = disposal_icons(base_item_icon(item_name), "er-solid-incinerator", "thermal"),
    subgroup = "er-byproducts",
    order = string.format("x-disp-solid-%02d[%s]", order_idx, item_name),
    ingredients = { item_ing(item_name, amount) },
    results = {}
  }
end

local function make_gas_disposal(rname, fluid_name, amount, order_idx, clean_vent)
  return {
    type = "recipe",
    name = rname,
    categories = { "er-gas-disposal" },
    enabled = false,
    energy_required = 1.0,
    emissions_multiplier = clean_vent and 0 or 1,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true,
    icons = disposal_icons(base_item_icon(fluid_name), "er-flare-stack", "chemistry"),
    subgroup = "er-byproducts",
    order = string.format("y-disp-gas-%02d[%s]", order_idx, fluid_name),
    ingredients = { { type = "fluid", name = fluid_name, amount = amount } },
    results = {}
  }
end

local function make_liquid_disposal(rname, fluid_name, amount, order_idx, clean_evap)
  return {
    type = "recipe",
    name = rname,
    categories = { "er-liquid-disposal" },
    enabled = false,
    energy_required = 1.2,
    emissions_multiplier = clean_evap and 0 or 1,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true,
    icons = disposal_icons(base_item_icon(fluid_name), "er-effluent-evaporator", "cryogenics"),
    subgroup = "er-byproducts",
    order = string.format("z-disp-liq-%02d[%s]", order_idx, fluid_name),
    ingredients = { { type = "fluid", name = fluid_name, amount = amount } },
    results = {}
  }
end

local disposal_recipes = {
  -- Solid Incinerator (`enabled = true` at Tick 0 -> Rank 0 <= all solid byproduct producers!)
  make_solid_disposal("er-dispose-slag",      "er-slag",             4, 1),
  make_solid_disposal("er-dispose-tailings",  "er-mineral-tailings", 4, 2),
  make_solid_disposal("er-dispose-ash",       "er-ash",              4, 3),
  make_solid_disposal("er-dispose-bio-waste", "er-bio-waste",        4, 4),
  make_solid_disposal("er-dispose-stone",     "stone",               4, 5),
  make_solid_disposal("er-dispose-coal",      "coal",                4, 6),
  make_solid_disposal("er-dispose-wood",      "wood",                4, 7),

  -- Gas Flare Stack (unlocked at Rank 5 `er-fluid-handling` <= all gas byproduct producers!)
  make_gas_disposal("er-flare-coal-gas",      "er-coal-gas",     50, 1, false),
  make_gas_disposal("er-flare-petroleum-gas", "petroleum-gas",   50, 2, false),
  make_gas_disposal("er-flare-natural-gas",   "er-natural-gas",  50, 3, false),
  make_gas_disposal("er-flare-reflux-vapor",  "er-reflux-vapor", 50, 4, false),
  make_gas_disposal("er-vent-steam",          "steam",           80, 5, true),

  -- Thermal Effluent Evaporator (unlocked at Rank 5 `er-fluid-handling` <= all liquid byproduct producers!)
  make_liquid_disposal("er-evaporate-wastewater",    "er-wastewater",          50, 1, false),
  make_liquid_disposal("er-evaporate-acid-effluent", "er-acid-effluent",       50, 2, false),
  make_liquid_disposal("er-evaporate-heavy-oil",     "heavy-oil",              40, 3, false),
  make_liquid_disposal("er-evaporate-light-oil",     "light-oil",              40, 4, false),
  make_liquid_disposal("er-evaporate-brine",         "er-subterranean-brine",  60, 5, false),
  make_liquid_disposal("er-evaporate-water",         "water",                  80, 6, true)
}

-- All 8 Composite Deposit Separation Chains + Non-Core Independent Mineral Beneficiation (#25, #26)
local composite_and_mineral_recipes = {
  -- 1. Polymetal Sulfide (`er-polymetal-sulfide`)
  {
    type = "recipe",
    name = "er-crush-polymetal-sulfide",
    categories = { "er-crushing-screening" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-polymetal-sulfide"),
    subgroup = "er-composite-resources",
    order = "c-comp-01a[polymetal-crush]",
    ingredients = { item_ing("er-polymetal-sulfide", 4) },
    results = {
      { type = "item", name = "copper-ore", amount = 2 },
      { type = "item", name = "er-zinc-ore", amount = 1 },
      { type = "item", name = "er-lead-ore", amount = 1 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-sort-polymetal-sulfide",
    categories = { "er-magnetic-sorting" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("er-polymetal-sulfide"), "er-magnetic-sorter", "electromagnetism"),
    subgroup = "er-composite-resources",
    order = "c-comp-01b[polymetal-sort]",
    ingredients = { item_ing("er-polymetal-sulfide", 4) },
    results = {
      { type = "item", name = "copper-ore", amount = 3 },
      { type = "item", name = "er-zinc-ore", amount = 1 },
      { type = "item", name = "er-lead-ore", amount = 1 },
      { type = "item", name = "er-gold-ore", amount = 1, independent_probability = 0.5 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },

  -- 2. Ferro-Manganese Nodule (`er-ferro-manganese-nodule`)
  {
    type = "recipe",
    name = "er-crush-ferro-manganese",
    categories = { "er-crushing-screening" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-ferro-manganese-nodule"),
    subgroup = "er-composite-resources",
    order = "c-comp-02a[ferro-manganese-crush]",
    ingredients = { item_ing("er-ferro-manganese-nodule", 4) },
    results = {
      { type = "item", name = "iron-ore", amount = 3 },
      { type = "item", name = "er-nickel-ore", amount = 1 },
      { type = "item", name = "er-mineral-tailings", amount = 2, ignored_by_productivity = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-sort-ferro-manganese",
    categories = { "er-magnetic-sorting" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("er-ferro-manganese-nodule"), "er-magnetic-sorter", "electromagnetism"),
    subgroup = "er-composite-resources",
    order = "c-comp-02b[ferro-manganese-sort]",
    ingredients = { item_ing("er-ferro-manganese-nodule", 4) },
    results = {
      { type = "item", name = "iron-ore", amount = 4 },
      { type = "item", name = "er-catalyst-pellet", amount = 1 },
      { type = "item", name = "er-mineral-tailings", amount = 1, ignored_by_productivity = 1 }
    }
  },

  -- 3. Cupro-Nickel Matte Ore (`er-cupro-nickel-matte-ore`)
  {
    type = "recipe",
    name = "er-crush-cupro-nickel",
    categories = { "er-crushing-screening" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-cupro-nickel-matte-ore"),
    subgroup = "er-composite-resources",
    order = "c-comp-03a[cupro-nickel-crush]",
    ingredients = { item_ing("er-cupro-nickel-matte-ore", 4) },
    results = {
      { type = "item", name = "er-nickel-ore", amount = 2 },
      { type = "item", name = "copper-ore", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-sort-cupro-nickel",
    categories = { "er-magnetic-sorting" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("er-cupro-nickel-matte-ore"), "er-magnetic-sorter", "electromagnetism"),
    subgroup = "er-composite-resources",
    order = "c-comp-03b[cupro-nickel-sort]",
    ingredients = { item_ing("er-cupro-nickel-matte-ore", 4) },
    results = {
      { type = "item", name = "er-nickel-ore", amount = 3 },
      { type = "item", name = "copper-ore", amount = 2 },
      { type = "item", name = "er-catalyst-pellet", amount = 1 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },

  -- 4. Titanomagnetite Ore (`er-titanomagnetite-ore`)
  {
    type = "recipe",
    name = "er-crush-titanomagnetite",
    categories = { "er-crushing-screening" },
    enabled = false,
    energy_required = 3.2,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-titanomagnetite-ore"),
    subgroup = "er-composite-resources",
    order = "c-comp-04a[titanomagnetite-crush]",
    ingredients = { item_ing("er-titanomagnetite-ore", 4) },
    results = {
      { type = "item", name = "iron-ore", amount = 2 },
      { type = "item", name = "er-titanium-ore", amount = 1 },
      { type = "item", name = "er-mineral-tailings", amount = 2, ignored_by_productivity = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-sort-titanomagnetite",
    categories = { "er-magnetic-sorting" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("er-titanomagnetite-ore"), "er-magnetic-sorter", "electromagnetism"),
    subgroup = "er-composite-resources",
    order = "c-comp-04b[titanomagnetite-sort]",
    ingredients = { item_ing("er-titanomagnetite-ore", 4) },
    results = {
      { type = "item", name = "iron-ore", amount = 3 },
      { type = "item", name = "er-titanium-ore", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },

  -- 5. Rare-Earth Bastnasite (`er-rare-earth-bastnasite`)
  {
    type = "recipe",
    name = "er-leach-rare-earth-bastnasite",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 4.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-rare-earth-bastnasite"),
    subgroup = "er-composite-resources",
    order = "c-comp-05[rare-earth-leach]",
    ingredients = {
      item_ing("er-rare-earth-bastnasite", 4),
      { type = "fluid", name = "sulfuric-acid", amount = 20 }
    },
    results = {
      { type = "item", name = "er-rare-earth-oxide", amount = 2 },
      { type = "item", name = "er-thorium-ore", amount = 1, independent_probability = 0.5 },
      { type = "fluid", name = "er-acid-effluent", amount = 25, ignored_by_productivity = 25 }
    }
  },

  -- 6. Pegmatite Lithium-Crystal (`er-pegmatite-lithium-crystal`)
  {
    type = "recipe",
    name = "er-crush-pegmatite-crystal",
    categories = { "er-crushing-screening" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-pegmatite-lithium-crystal"),
    subgroup = "er-composite-resources",
    order = "c-comp-06a[pegmatite-crush]",
    ingredients = { item_ing("er-pegmatite-lithium-crystal", 4) },
    results = {
      { type = "item", name = "er-raw-crystal", amount = 2 },
      { type = "item", name = "er-quartz-sand", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-leach-pegmatite-lithium",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("battery"), "er-distillation-stage", "chemistry"),
    subgroup = "er-composite-resources",
    order = "c-comp-06b[pegmatite-lithium-battery]",
    ingredients = {
      item_ing("er-pegmatite-lithium-crystal", 3),
      item_ing("copper-plate", 1),
      { type = "fluid", name = "sulfuric-acid", amount = 15 }
    },
    results = {
      { type = "item", name = "battery", amount = 2 },
      { type = "item", name = "er-raw-crystal", amount = 1 },
      { type = "fluid", name = "er-wastewater", amount = 20, ignored_by_productivity = 20 }
    }
  },

  -- 7. Phosphorite-Evaporite (`er-phosphorite-evaporite`)
  {
    type = "recipe",
    name = "er-wash-phosphorite-evaporite",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-phosphorite-evaporite"),
    subgroup = "er-composite-resources",
    order = "c-comp-07[phosphorite-wash]",
    ingredients = {
      item_ing("er-phosphorite-evaporite", 4),
      { type = "fluid", name = "water", amount = 40 }
    },
    results = {
      { type = "item", name = "sulfur", amount = 2 },
      { type = "item", name = "er-limestone", amount = 1 },
      { type = "item", name = "er-bio-waste", amount = 1, ignored_by_productivity = 1 },
      { type = "fluid", name = "er-wastewater", amount = 30, ignored_by_productivity = 30 }
    }
  },

  -- 8. Oil Sand (`er-oil-sand`)
  {
    type = "recipe",
    name = "er-wash-oil-sand",
    categories = { "er-distillation", "chemistry" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-oil-sand"),
    subgroup = "er-composite-resources",
    order = "c-comp-08[oil-sand-wash]",
    ingredients = {
      item_ing("er-oil-sand", 4),
      { type = "fluid", name = "steam", amount = 40 }
    },
    results = {
      { type = "fluid", name = "heavy-oil", amount = 45 },
      { type = "fluid", name = "er-wastewater", amount = 25, ignored_by_productivity = 25 },
      { type = "item", name = "er-quartz-sand", amount = 2 }
    }
  },

  -- Independent Mineral Beneficiation & Multi-Route Process Extensions
  {
    type = "recipe",
    name = "er-coal-coking-gas",
    categories = { "chemistry", "er-distillation" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-coal-gas", "fluids"),
    subgroup = "er-chemistry",
    order = "b-distill-07[coal-coking]",
    ingredients = {
      item_ing("coal", 6),
      { type = "fluid", name = "water", amount = 30 }
    },
    results = {
      { type = "fluid", name = "er-coal-gas", amount = 45 },
      { type = "item", name = "solid-fuel", amount = 1 },
      { type = "item", name = "er-ash", amount = 2, ignored_by_productivity = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-refine-sulfur-deposit",
    categories = { "er-crushing-screening" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-sulfur-deposit"),
    subgroup = "er-raw-resources",
    order = "d-ind-01[sulfur-deposit]",
    ingredients = { item_ing("er-sulfur-deposit", 2) },
    results = {
      { type = "item", name = "sulfur", amount = 3 },
      { type = "item", name = "er-mineral-tailings", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-reform-natural-gas",
    categories = { "er-distillation", "chemistry" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-natural-gas"),
    subgroup = "er-chemistry",
    order = "b-distill-08[natural-gas]",
    ingredients = {
      { type = "fluid", name = "er-natural-gas", amount = 50 },
      { type = "fluid", name = "steam", amount = 20 }
    },
    results = {
      { type = "fluid", name = "petroleum-gas", amount = 60 },
      { type = "fluid", name = "er-wastewater", amount = 15, ignored_by_productivity = 15 }
    }
  },
  {
    type = "recipe",
    name = "er-extract-mineral-brine",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-subterranean-brine"),
    subgroup = "er-chemistry",
    order = "b-distill-09[mineral-brine]",
    ingredients = {
      { type = "fluid", name = "er-subterranean-brine", amount = 60 }
    },
    results = {
      { type = "item", name = "sulfur", amount = 1 },
      { type = "item", name = "er-limestone", amount = 1 },
      { type = "fluid", name = "er-wastewater", amount = 30, ignored_by_productivity = 30 }
    }
  },
  {
    type = "recipe",
    name = "er-flux-blast-iron",
    categories = { "er-blast-smelting" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-molten-iron", "fluids"),
    subgroup = "er-metallurgy",
    order = "b-melt-01b[iron-flux]",
    ingredients = {
      item_ing("iron-ore", 4),
      item_ing("er-limestone", 1)
    },
    results = {
      { type = "fluid", name = "er-molten-iron", amount = 70, temperature = 1500 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-fluorite-flux-steel",
    categories = { "er-blast-smelting" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-molten-steel", "fluids"),
    subgroup = "er-metallurgy",
    order = "b-melt-03b[steel-fluorite-flux]",
    ingredients = {
      { type = "fluid", name = "er-molten-iron", amount = 40 },
      item_ing("er-fluorite-ore", 1)
    },
    results = {
      { type = "fluid", name = "er-molten-steel", amount = 16, temperature = 1600 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-lead-ammo",
    categories = { "crafting", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 1.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("firearm-magazine"),
    subgroup = "er-intermediates",
    order = "09a[lead-ammo]",
    ingredients = {
      item_ing("iron-plate", 2),
      item_ing("er-lead-ore", 2)
    },
    results = { { type = "item", name = "firearm-magazine", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-lead-acid-battery",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("battery"),
    subgroup = "er-chemistry",
    order = "d-chem-04[lead-acid-battery]",
    ingredients = {
      item_ing("er-lead-ore", 2),
      item_ing("copper-plate", 1),
      { type = "fluid", name = "sulfuric-acid", amount = 15 }
    },
    results = {
      { type = "item", name = "battery", amount = 2 },
      { type = "fluid", name = "er-acid-effluent", amount = 10, ignored_by_productivity = 10 }
    }
  },
  {
    type = "recipe",
    name = "er-graphite-battery",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("battery"),
    subgroup = "er-chemistry",
    order = "d-chem-05[graphite-battery]",
    ingredients = {
      item_ing("er-graphite-ore", 2),
      item_ing("iron-plate", 1),
      { type = "fluid", name = "sulfuric-acid", amount = 15 }
    },
    results = { { type = "item", name = "battery", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-gold-processing-unit",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("processing-unit"),
    subgroup = "er-intermediates",
    order = "10b[gold-processing-unit]",
    ingredients = {
      item_ing("electronic-circuit", 14),
      item_ing("advanced-circuit", 2),
      item_ing("er-gold-ore", 1),
      { type = "fluid", name = "sulfuric-acid", amount = 10 }
    },
    results = {
      { type = "item", name = "processing-unit", amount = 2 },
      { type = "fluid", name = "er-acid-effluent", amount = 10, ignored_by_productivity = 10 }
    }
  },
  {
    type = "recipe",
    name = "er-thorium-fuel-cell",
    categories = { "crafting", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("uranium-fuel-cell"),
    subgroup = "er-highenergy",
    order = "c-nuclear-01[thorium-fuel-cell]",
    ingredients = {
      item_ing("er-thorium-ore", 5),
      item_ing("uranium-238", 5),
      item_ing("iron-plate", 5)
    },
    results = {
      { type = "item", name = "uranium-fuel-cell", amount = 5 },
      { type = "item", name = "er-slag", amount = 2, ignored_by_productivity = 2 }
    }
  }
}

-- Optional Byproduct Recycling & Mechanical Scrap Reclamation (#26 — strictly conserved, <100% loop gain)
local recycling_recipes = {
  {
    type = "recipe",
    name = "er-recycle-slag-concrete",
    categories = { "crafting-with-fluid", "er-mechanical-crafting", "chemistry" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("concrete"),
    subgroup = "er-byproducts",
    order = "r-rec-01[slag-concrete]",
    ingredients = {
      item_ing("er-slag", 4),
      item_ing("er-limestone", 2),
      { type = "fluid", name = "water", amount = 50 }
    },
    results = { { type = "item", name = "concrete", amount = 10 } }
  },
  {
    type = "recipe",
    name = "er-recycle-slag-landfill",
    categories = { "crafting", "er-mechanical-crafting", "er-crushing-screening" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("landfill"),
    subgroup = "er-byproducts",
    order = "r-rec-02[slag-landfill]",
    ingredients = {
      item_ing("er-slag", 10),
      item_ing("stone", 10)
    },
    results = { { type = "item", name = "landfill", amount = 1 } }
  },
  {
    type = "recipe",
    name = "er-recycle-tailings-iron",
    categories = { "er-magnetic-sorting" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("er-mineral-tailings"),
    subgroup = "er-byproducts",
    order = "r-rec-03[tailings-iron]",
    ingredients = { item_ing("er-mineral-tailings", 4) },
    results = {
      { type = "item", name = "iron-ore", amount = 1 },
      { type = "item", name = "stone", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-recycle-ash-brick",
    categories = { "er-mechanical-crafting", "chemistry" },
    enabled = false,
    energy_required = 2.5,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("stone-brick"),
    subgroup = "er-byproducts",
    order = "r-rec-04[ash-brick]",
    ingredients = {
      item_ing("er-ash", 4),
      item_ing("stone", 2)
    },
    results = { { type = "item", name = "stone-brick", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-compost-bio-waste",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = base_item_icon("solid-fuel"),
    subgroup = "er-byproducts",
    order = "r-rec-05[bio-waste-fuel]",
    ingredients = {
      item_ing("er-bio-waste", 2),
      item_ing("er-peat-lignite", 2)
    },
    results = {
      { type = "item", name = "solid-fuel", amount = 2 },
      { type = "item", name = "er-ash", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-treat-wastewater",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 2.5,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-wastewater", "fluids"),
    subgroup = "er-byproducts",
    order = "r-rec-06[treat-wastewater]",
    ingredients = {
      { type = "fluid", name = "er-wastewater", amount = 50 },
      item_ing("coal", 1)
    },
    results = {
      { type = "fluid", name = "water", amount = 40 },
      { type = "item", name = "er-ash", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-neutralize-acid-effluent",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-acid-effluent", "fluids"),
    subgroup = "er-byproducts",
    order = "r-rec-07[neutralize-acid-effluent]",
    ingredients = {
      { type = "fluid", name = "er-acid-effluent", amount = 40 },
      item_ing("er-limestone", 2)
    },
    results = {
      { type = "item", name = "sulfur", amount = 1 },
      { type = "fluid", name = "water", amount = 30 }
    }
  },

  -- Mechanical Scrap Recycler (`er-scrap-recycler` @ 35 N*m W/E shaft)
  {
    type = "recipe",
    name = "er-shred-iron-gear",
    categories = { "er-scrap-recycling" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true,
    icons = disposal_icons(base_item_icon("iron-gear-wheel"), "er-scrap-recycler", "metallurgy"),
    subgroup = "er-byproducts",
    order = "s-shred-01[iron-gear]",
    ingredients = { item_ing("iron-gear-wheel", 4) },
    results = {
      { type = "item", name = "iron-plate", amount = 5 },
      { type = "item", name = "er-slag", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-shred-pipe",
    categories = { "er-scrap-recycling" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true,
    icons = disposal_icons(base_item_icon("pipe"), "er-scrap-recycler", "metallurgy"),
    subgroup = "er-byproducts",
    order = "s-shred-02[pipe]",
    ingredients = { item_ing("pipe", 4) },
    results = {
      { type = "item", name = "iron-plate", amount = 2 },
      { type = "item", name = "er-slag", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-shred-belt",
    categories = { "er-scrap-recycling" },
    enabled = false,
    energy_required = 1.8,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true,
    icons = disposal_icons(base_item_icon("transport-belt"), "er-scrap-recycler", "metallurgy"),
    subgroup = "er-byproducts",
    order = "s-shred-03[belt]",
    ingredients = { item_ing("transport-belt", 4) },
    results = {
      { type = "item", name = "iron-plate", amount = 3 },
      { type = "item", name = "er-iron-rod", amount = 1 },
      { type = "item", name = "er-slag", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-shred-circuit",
    categories = { "er-scrap-recycling" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true,
    icons = disposal_icons(base_item_icon("electronic-circuit"), "er-scrap-recycler", "metallurgy"),
    subgroup = "er-byproducts",
    order = "s-shred-04[circuit]",
    ingredients = { item_ing("electronic-circuit", 4) },
    results = {
      { type = "item", name = "iron-plate", amount = 2 },
      { type = "item", name = "copper-cable", amount = 6 },
      { type = "item", name = "er-slag", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-shred-barrel",
    categories = { "er-scrap-recycling" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true,
    icons = disposal_icons(base_item_icon("barrel"), "er-scrap-recycler", "metallurgy"),
    subgroup = "er-byproducts",
    order = "s-shred-05[barrel]",
    ingredients = { item_ing("barrel", 2) },
    results = {
      { type = "item", name = "steel-plate", amount = 1 },
      { type = "item", name = "er-slag", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-shred-precision-frame",
    categories = { "er-scrap-recycling" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true,
    icons = disposal_icons(gfx.icons("er-precision-frame", "intermediates"), "er-scrap-recycler", "metallurgy"),
    subgroup = "er-byproducts",
    order = "s-shred-06[precision-frame]",
    ingredients = { item_ing("er-precision-frame", 2) },
    results = {
      { type = "item", name = "steel-plate", amount = 4 },
      { type = "item", name = "copper-plate", amount = 2 },
      { type = "item", name = "er-slag", amount = 1 }
    }
  }
}

-- Fixed-Recipe Optional Specialty Alloys & Higher-Yield Multi-Route Downstream Recipes (#26)
local specialty_alloy_recipes = {
  -- 1. Bronze Plate (`er-bronze-plate`) -> 2x Gear & 2x Bearing yield
  {
    type = "recipe",
    name = "er-bronze-plate",
    categories = { "er-mechanical-crafting", "advanced-crafting", "er-blast-smelting" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-bronze-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "01[er-bronze-plate]-a[make]",
    ingredients = {
      item_ing("copper-plate", 2),
      item_ing("er-tin-ore", 1)
    },
    results = {
      { type = "item", name = "er-bronze-plate", amount = 3 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-bronze-gear",
    categories = { "er-precision-machining", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 0.8,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("iron-gear-wheel"), "er-bronze-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "01[er-bronze-plate]-b[gear]",
    ingredients = { item_ing("er-bronze-plate", 1) },
    results = { { type = "item", name = "iron-gear-wheel", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-bronze-bearing",
    categories = { "er-precision-machining", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-bearing", "intermediates"), "er-bronze-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "01[er-bronze-plate]-c[bearing]",
    ingredients = {
      item_ing("er-steel-ball", 2),
      item_ing("er-bronze-plate", 1)
    },
    results = { { type = "item", name = "er-bearing", amount = 2 } }
  },

  -- 2. Brass Plate (`er-brass-plate`) -> 2x Pipe & 2x AP Magazine yield
  {
    type = "recipe",
    name = "er-brass-plate",
    categories = { "er-mechanical-crafting", "advanced-crafting", "er-blast-smelting" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-brass-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "02[er-brass-plate]-a[make]",
    ingredients = {
      item_ing("copper-plate", 2),
      item_ing("er-zinc-ore", 1)
    },
    results = {
      { type = "item", name = "er-brass-plate", amount = 3 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-brass-pipe",
    categories = { "er-mechanical-crafting", "er-precision-machining" },
    enabled = false,
    energy_required = 0.8,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("pipe"), "er-brass-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "02[er-brass-plate]-b[pipe]",
    ingredients = { item_ing("er-brass-plate", 1) },
    results = { { type = "item", name = "pipe", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-brass-magazine",
    categories = { "er-mechanical-crafting", "er-precision-machining" },
    enabled = false,
    energy_required = 2.5,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("piercing-rounds-magazine"), "er-brass-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "02[er-brass-plate]-c[ammo]",
    ingredients = {
      item_ing("er-brass-plate", 2),
      item_ing("iron-plate", 1),
      item_ing("firearm-magazine", 1)
    },
    results = { { type = "item", name = "piercing-rounds-magazine", amount = 2 } }
  },

  -- 3. Invar & Stainless Plate (`er-invar-stainless-plate`) -> 2x Heat Pipe & 2x Heat Exchanger yield
  {
    type = "recipe",
    name = "er-invar-stainless-plate",
    categories = { "er-blast-smelting", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-invar-stainless-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "03[er-invar-stainless-plate]-a[make]",
    ingredients = {
      item_ing("steel-plate", 2),
      item_ing("er-nickel-ore", 1),
      item_ing("er-chromium-ore", 1)
    },
    results = {
      { type = "item", name = "er-invar-stainless-plate", amount = 3 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-invar-heat-pipe",
    categories = { "er-mechanical-crafting", "er-precision-machining" },
    enabled = false,
    energy_required = 0.8,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-heat-pipe", "thermal"), "er-invar-stainless-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "03[er-invar-stainless-plate]-b[heat-pipe]",
    ingredients = {
      item_ing("er-invar-stainless-plate", 1),
      item_ing("copper-plate", 2)
    },
    results = { { type = "item", name = "er-heat-pipe", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-invar-heat-exchanger",
    categories = { "er-mechanical-crafting" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-heat-exchanger", "cryogenics"), "er-invar-stainless-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "03[er-invar-stainless-plate]-c[exchanger]",
    ingredients = {
      item_ing("er-invar-stainless-plate", 6),
      item_ing("copper-plate", 12),
      item_ing("pipe", 10),
      item_ing("er-heat-pipe", 4)
    },
    results = { { type = "item", name = "er-heat-exchanger", amount = 2 } }
  },

  -- 4. Aluminum Plate (`er-aluminum-plate`) -> 2x Cable & 2x Low-Density Structure yield
  {
    type = "recipe",
    name = "er-aluminum-plate",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-aluminum-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "04[er-aluminum-plate]-a[bauxite]",
    ingredients = {
      item_ing("er-bauxite-ore", 3),
      item_ing("coal", 1),
      { type = "fluid", name = "water", amount = 20 }
    },
    results = {
      { type = "item", name = "er-aluminum-plate", amount = 2 },
      { type = "item", name = "er-mineral-tailings", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-bauxite-graphite-aluminum",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-aluminum-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "04[er-aluminum-plate]-b[graphite]",
    ingredients = {
      item_ing("er-bauxite-ore", 3),
      item_ing("er-graphite-ore", 1),
      { type = "fluid", name = "water", amount = 20 }
    },
    results = {
      { type = "item", name = "er-aluminum-plate", amount = 3 },
      { type = "item", name = "er-mineral-tailings", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-aluminum-cable",
    categories = { "er-mechanical-crafting", "er-precision-machining" },
    enabled = false,
    energy_required = 0.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("copper-cable"), "er-aluminum-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "04[er-aluminum-plate]-c[cable]",
    ingredients = { item_ing("er-aluminum-plate", 1) },
    results = { { type = "item", name = "copper-cable", amount = 4 } }
  },
  {
    type = "recipe",
    name = "er-aluminum-lds",
    categories = { "er-mechanical-crafting", "advanced-crafting" },
    enabled = false,
    energy_required = 15.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("low-density-structure"), "er-aluminum-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "04[er-aluminum-plate]-d[lds]",
    ingredients = {
      item_ing("steel-plate", 2),
      item_ing("er-aluminum-plate", 8),
      item_ing("plastic-bar", 4)
    },
    results = { { type = "item", name = "low-density-structure", amount = 2 } }
  },

  -- 5. Titanium Alloy (`er-titanium-alloy`) -> 3x Precision Frame & 3x LDS yield
  {
    type = "recipe",
    name = "er-titanium-alloy",
    categories = { "er-induction-smelting" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-titanium-alloy", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "05[er-titanium-alloy]-a[induction]",
    ingredients = { item_ing("er-titanium-ore", 3) },
    results = {
      { type = "item", name = "er-titanium-alloy", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-blast-titanium-alloy",
    categories = { "er-blast-smelting" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-titanium-alloy", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "05[er-titanium-alloy]-b[blast]",
    ingredients = {
      item_ing("er-titanium-ore", 3),
      item_ing("steel-plate", 1)
    },
    results = {
      { type = "item", name = "er-titanium-alloy", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-titanium-precision-frame",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-precision-frame", "intermediates"), "er-titanium-alloy", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "05[er-titanium-alloy]-c[frame]",
    ingredients = {
      item_ing("er-titanium-alloy", 3),
      item_ing("er-bearing", 2),
      item_ing("copper-plate", 2)
    },
    results = { { type = "item", name = "er-precision-frame", amount = 3 } }
  },
  {
    type = "recipe",
    name = "er-titanium-lds",
    categories = { "er-precision-machining", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 15.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("low-density-structure"), "er-titanium-alloy", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "05[er-titanium-alloy]-d[lds]",
    ingredients = {
      item_ing("er-titanium-alloy", 4),
      item_ing("copper-plate", 6),
      item_ing("plastic-bar", 4)
    },
    results = { { type = "item", name = "low-density-structure", amount = 3 } }
  },

  -- 6. Tungsten Carbide (`er-tungsten-carbide`) -> 3x AP Ammo & 3x Lathe Gear yield
  {
    type = "recipe",
    name = "er-tungsten-carbide",
    categories = { "er-blast-smelting", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-tungsten-carbide", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "06[er-tungsten-carbide]-a[blast]",
    ingredients = {
      item_ing("er-tungsten-ore", 2),
      item_ing("er-graphite-ore", 1)
    },
    results = {
      { type = "item", name = "er-tungsten-carbide", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-induct-tungsten-carbide",
    categories = { "er-induction-smelting" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-tungsten-carbide", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "06[er-tungsten-carbide]-b[induction]",
    ingredients = { item_ing("er-tungsten-ore", 3) },
    results = {
      { type = "item", name = "er-tungsten-carbide", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-carbide-ap-ammo",
    categories = { "er-precision-machining", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 2.5,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("piercing-rounds-magazine"), "er-tungsten-carbide", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "06[er-tungsten-carbide]-c[ammo]",
    ingredients = {
      item_ing("er-tungsten-carbide", 1),
      item_ing("copper-plate", 2),
      item_ing("firearm-magazine", 1)
    },
    results = { { type = "item", name = "piercing-rounds-magazine", amount = 3 } }
  },
  {
    type = "recipe",
    name = "er-carbide-lathe-gear",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 1.2,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("iron-gear-wheel"), "er-tungsten-carbide", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "06[er-tungsten-carbide]-d[gear]",
    ingredients = {
      item_ing("er-tungsten-carbide", 1),
      item_ing("iron-plate", 2)
    },
    results = { { type = "item", name = "iron-gear-wheel", amount = 6 } }
  },

  -- 7. Nickel Superalloy Plate (`er-superalloy-plate`) -> 3x Precision Frame & 3x Engine Unit yield
  {
    type = "recipe",
    name = "er-superalloy-plate",
    categories = { "er-blast-smelting", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-superalloy-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "07[er-superalloy-plate]-a[blast]",
    ingredients = {
      item_ing("er-nickel-ore", 2),
      item_ing("er-chromium-ore", 1),
      item_ing("steel-plate", 1)
    },
    results = {
      { type = "item", name = "er-superalloy-plate", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-induct-superalloy",
    categories = { "er-induction-smelting" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-superalloy-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "07[er-superalloy-plate]-b[induction]",
    ingredients = { item_ing("er-nickel-ore", 3) },
    results = {
      { type = "item", name = "er-superalloy-plate", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-superalloy-frame",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-precision-frame", "intermediates"), "er-superalloy-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "07[er-superalloy-plate]-c[frame]",
    ingredients = {
      item_ing("er-superalloy-plate", 2),
      item_ing("copper-plate", 1),
      item_ing("er-iron-rod", 2)
    },
    results = { { type = "item", name = "er-precision-frame", amount = 3 } }
  },
  {
    type = "recipe",
    name = "er-superalloy-engine",
    categories = { "er-precision-machining", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("engine-unit"), "er-superalloy-plate", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "07[er-superalloy-plate]-d[engine]",
    ingredients = {
      item_ing("er-superalloy-plate", 1),
      item_ing("iron-gear-wheel", 1),
      item_ing("pipe", 2)
    },
    results = { { type = "item", name = "engine-unit", amount = 3 } }
  },

  -- 8. Monocrystal Silicon Wafer (`er-monocrystal-wafer`) -> 3x Processing Unit & 3x Control Card yield
  {
    type = "recipe",
    name = "er-monocrystal-wafer",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-monocrystal-wafer", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "08[er-monocrystal-wafer]-a[gold]",
    ingredients = {
      item_ing("er-quartz-sand", 3),
      item_ing("er-gold-ore", 1)
    },
    results = {
      { type = "item", name = "er-monocrystal-wafer", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-monocrystal-wafer-copper",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 5.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-monocrystal-wafer", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "08[er-monocrystal-wafer]-b[copper]",
    ingredients = {
      item_ing("er-quartz-sand", 4),
      item_ing("copper-plate", 2)
    },
    results = {
      { type = "item", name = "er-monocrystal-wafer", amount = 2 },
      { type = "item", name = "er-slag", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-wafer-processing-unit",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 6.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("processing-unit"), "er-monocrystal-wafer", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "08[er-monocrystal-wafer]-c[cpu]",
    ingredients = {
      item_ing("er-monocrystal-wafer", 1),
      item_ing("electronic-circuit", 6),
      item_ing("advanced-circuit", 1)
    },
    results = { { type = "item", name = "processing-unit", amount = 3 } }
  },
  {
    type = "recipe",
    name = "er-wafer-control-card",
    categories = { "er-optical-processing", "er-precision-machining" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-card-control", "intermediates"), "er-monocrystal-wafer", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "08[er-monocrystal-wafer]-d[card]",
    ingredients = {
      item_ing("er-monocrystal-wafer", 1),
      item_ing("er-bearing", 1)
    },
    results = { { type = "item", name = "er-card-control", amount = 6 } }
  },

  -- 9. Rare-Earth Oxide (`er-rare-earth-oxide`) -> 2x Superconducting Wire & 3x Small Motor yield
  {
    type = "recipe",
    name = "er-rare-earth-supercond-wire",
    categories = { "er-magnetic-sorting" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-superconducting-wire", "intermediates"), "er-rare-earth-oxide", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "09[er-rare-earth-oxide]-a[wire]",
    ingredients = {
      item_ing("er-rare-earth-oxide", 1),
      item_ing("copper-cable", 4),
      item_ing("er-electromagnetic-coil", 1)
    },
    results = { { type = "item", name = "er-superconducting-wire", amount = 4 } }
  },
  {
    type = "recipe",
    name = "er-rare-earth-motor",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-small-motor", "intermediates"), "er-rare-earth-oxide", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "09[er-rare-earth-oxide]-b[motor]",
    ingredients = {
      item_ing("er-rare-earth-oxide", 1),
      item_ing("er-electromagnetic-coil", 1),
      item_ing("er-bearing", 1)
    },
    results = { { type = "item", name = "er-small-motor", amount = 3 } }
  },

  -- 10. Raw Optical Crystal (`er-raw-crystal`) -> 2x Optical Glass yield
  {
    type = "recipe",
    name = "er-crystal-optical-glass",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-optical-glass", "intermediates"), "er-raw-crystal", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "10[er-raw-crystal]-a[fluorite]",
    ingredients = {
      item_ing("er-raw-crystal", 1),
      item_ing("er-fluorite-ore", 1)
    },
    results = { { type = "item", name = "er-optical-glass", amount = 2 } }
  },
  {
    type = "recipe",
    name = "er-crystal-optical-glass-quartz",
    categories = { "er-precision-machining" },
    enabled = false,
    energy_required = 4.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-optical-glass", "intermediates"), "er-raw-crystal", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "10[er-raw-crystal]-b[quartz]",
    ingredients = {
      item_ing("er-raw-crystal", 2),
      item_ing("er-quartz-sand", 1)
    },
    results = { { type = "item", name = "er-optical-glass", amount = 2 } }
  },

  -- 11. Supported Catalyst Pellet (`er-catalyst-pellet`) -> 2x Plastic & 2x Rocket Fuel yield
  {
    type = "recipe",
    name = "er-catalyst-pellet",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 3.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-catalyst-pellet", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "11[er-catalyst-pellet]-a[make]",
    ingredients = {
      item_ing("er-nickel-ore", 1),
      item_ing("er-limestone", 1),
      { type = "fluid", name = "sulfuric-acid", amount = 10 }
    },
    results = {
      { type = "item", name = "er-catalyst-pellet", amount = 3 },
      { type = "fluid", name = "er-acid-effluent", amount = 10, ignored_by_productivity = 10 }
    }
  },
  {
    type = "recipe",
    name = "er-catalytic-plastic-high",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 1.5,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("plastic-bar"), "er-catalyst-pellet", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "11[er-catalyst-pellet]-b[plastic]",
    ingredients = {
      item_ing("er-catalyst-pellet", 1),
      item_ing("coal", 1),
      { type = "fluid", name = "petroleum-gas", amount = 20 }
    },
    results = {
      { type = "item", name = "plastic-bar", amount = 4 },
      { type = "item", name = "er-ash", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-catalytic-rocket-fuel",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("rocket-fuel"), "er-catalyst-pellet", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "11[er-catalyst-pellet]-c[rocket-fuel]",
    ingredients = {
      item_ing("er-catalyst-pellet", 1),
      item_ing("solid-fuel", 8),
      { type = "fluid", name = "light-oil", amount = 10 }
    },
    results = {
      { type = "item", name = "rocket-fuel", amount = 2 },
      { type = "item", name = "er-ash", amount = 1, ignored_by_productivity = 1 }
    }
  },
  -- Issue #37 Fine Chemistry Catalytic Feedback Routes (2.25x lubricant & 3x sulfur yield)
  {
    type = "recipe",
    name = "er-catalytic-lubricant-high",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("lubricant"), "er-catalyst-pellet", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "11[er-catalyst-pellet]-d[lubricant]",
    ingredients = {
      item_ing("er-catalyst-pellet", 1),
      { type = "fluid", name = "heavy-oil", amount = 20 }
    },
    results = {
      { type = "fluid", name = "lubricant", amount = 45 },
      { type = "item", name = "er-ash", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-catalytic-sulfur-high",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 2.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("sulfur"), "er-catalyst-pellet", "intermediates"),
    subgroup = "er-specialty-materials",
    order = "11[er-catalyst-pellet]-e[sulfur]",
    ingredients = {
      item_ing("er-catalyst-pellet", 1),
      { type = "fluid", name = "petroleum-gas", amount = 30 },
      { type = "fluid", name = "water", amount = 30 }
    },
    results = {
      { type = "item", name = "sulfur", amount = 6 },
      { type = "item", name = "er-ash", amount = 1, ignored_by_productivity = 1 }
    }
  },
  -- Issue #37 Industrial Bio-Industry Recipes (er-bioreactor: zero useless intermediates, negative pollution)
  {
    type = "recipe",
    name = "er-bio-algae-biomass",
    categories = { "er-biotech" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("wood"), "er-bioreactor", "chemistry"),
    subgroup = "er-chemistry",
    order = "d-bio-01[algae-biomass]",
    ingredients = {
      item_ing("er-ash", 1),
      { type = "fluid", name = "water", amount = 40, fluidbox_index = 1 }
    },
    results = {
      { type = "item", name = "wood", amount = 4 },
      { type = "item", name = "er-bio-waste", amount = 2, ignored_by_productivity = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-bio-remediate-wastewater",
    categories = { "er-biotech" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("water"), "er-bioreactor", "chemistry"),
    subgroup = "er-chemistry",
    order = "d-bio-02[remediate-wastewater]",
    ingredients = {
      item_ing("er-bio-waste", 2),
      { type = "fluid", name = "er-wastewater", amount = 60, fluidbox_index = 2 }
    },
    results = {
      { type = "fluid", name = "water", amount = 50, fluidbox_index = 1 },
      { type = "item", name = "solid-fuel", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-bio-methane-fermentation",
    categories = { "er-biotech" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("er-natural-gas"), "er-bioreactor", "chemistry"),
    subgroup = "er-chemistry",
    order = "d-bio-03[methane-fermentation]",
    ingredients = {
      item_ing("er-bio-waste", 4),
      { type = "fluid", name = "water", amount = 30, fluidbox_index = 1 }
    },
    results = {
      { type = "fluid", name = "er-natural-gas", amount = 50, fluidbox_index = 1 },
      { type = "item", name = "er-ash", amount = 1, ignored_by_productivity = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-bio-lubricant-synthesis",
    categories = { "er-biotech" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(base_item_icon("lubricant"), "er-bioreactor", "chemistry"),
    subgroup = "er-chemistry",
    order = "d-bio-04[bio-lubricant]",
    ingredients = {
      item_ing("er-bio-waste", 4),
      item_ing("er-catalyst-pellet", 1),
      { type = "fluid", name = "water", amount = 30, fluidbox_index = 1 }
    },
    results = {
      { type = "fluid", name = "lubricant", amount = 40, fluidbox_index = 1 },
      { type = "item", name = "plastic-bar", amount = 2 }
    }
  }
}

local aerospace_recipes = {
  -- 1. Modular Rocket Stage: [CORE] Common Route (zero specialty alloys!)
  {
    type = "recipe",
    name = "er-rocket-stage",
    categories = { "er-rocket-assembly" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    icons = gfx.icons("er-rocket-stage", "endgame"),
    subgroup = "er-endgame",
    order = "e01[er-rocket-stage]-a[standard]",
    ingredients = {
      item_ing("low-density-structure", 5),
      item_ing("er-precision-frame", 2),
      item_ing("steel-plate", 2),
      { type = "fluid", name = "lubricant", amount = 20 }
    },
    results = {
      { type = "item", name = "er-rocket-stage", amount = 1 }
    }
  },
  -- 2. Modular Rocket Stage: Optional Aluminum Airframe Route (2x yield, #26/#38)
  {
    type = "recipe",
    name = "er-rocket-stage-aluminum",
    categories = { "er-rocket-assembly" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-rocket-stage", "endgame"), "er-aluminum-plate", "intermediates"),
    subgroup = "er-endgame",
    order = "e01[er-rocket-stage]-b[aluminum]",
    ingredients = {
      item_ing("er-aluminum-plate", 4),
      item_ing("low-density-structure", 3),
      item_ing("er-precision-frame", 2),
      { type = "fluid", name = "lubricant", amount = 20 }
    },
    results = {
      { type = "item", name = "er-rocket-stage", amount = 2 }
    }
  },
  -- 3. Modular Rocket Stage: Optional Titanium-Superalloy Route (3x yield, #26/#37/#38)
  {
    type = "recipe",
    name = "er-rocket-stage-titanium",
    categories = { "er-rocket-assembly" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-rocket-stage", "endgame"), "er-titanium-alloy", "intermediates"),
    subgroup = "er-endgame",
    order = "e01[er-rocket-stage]-c[titanium]",
    ingredients = {
      item_ing("er-titanium-alloy", 3),
      item_ing("er-superalloy-plate", 2),
      item_ing("er-precision-frame", 2),
      { type = "fluid", name = "lubricant", amount = 20 }
    },
    results = {
      { type = "item", name = "er-rocket-stage", amount = 3 }
    }
  },
  -- 4. Conditioned Propellant: [CORE] Common Route (rocket-fuel + water -> piped er-conditioned-propellant)
  {
    type = "recipe",
    name = "er-condition-propellant",
    categories = { "er-propellant-conditioning" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-conditioned-propellant", "fluids"),
    subgroup = "er-endgame",
    order = "e02[er-conditioned-propellant]-a[standard]",
    ingredients = {
      item_ing("rocket-fuel", 2),
      { type = "fluid", name = "water", amount = 50 }
    },
    results = {
      { type = "fluid", name = "er-conditioned-propellant", amount = 100, temperature = 5 }
    }
  },
  -- 5. Conditioned Propellant: Optional Cryogenic Sub-Cooled Boost (2x propellant yield, #36/#38)
  {
    type = "recipe",
    name = "er-condition-propellant-cryo",
    categories = { "er-propellant-conditioning" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-conditioned-propellant", "fluids"), "er-thermal-coolant", "fluids"),
    subgroup = "er-endgame",
    order = "e02[er-conditioned-propellant]-b[cryo]",
    ingredients = {
      item_ing("rocket-fuel", 2),
      { type = "fluid", name = "water", amount = 40 },
      { type = "fluid", name = "er-thermal-coolant", amount = 30, maximum_temperature = -20, ignored_by_stats = 30 }
    },
    results = {
      { type = "fluid", name = "er-conditioned-propellant", amount = 200, temperature = -35 },
      { type = "fluid", name = "er-thermal-coolant", amount = 30, temperature = 15, ignored_by_productivity = 30, ignored_by_stats = 30 }
    }
  },
  -- 6. Orbital Telemetry Payload ([CORE], craftable in Rocket Assembly Bay OR Launch Control Station)
  {
    type = "recipe",
    name = "er-orbital-payload",
    categories = { "er-rocket-assembly", "er-launch-telemetry" },
    enabled = false,
    energy_required = 15.0,
    allow_productivity = true,
    icons = gfx.icons("er-orbital-payload", "endgame"),
    subgroup = "er-endgame",
    order = "e03[er-orbital-payload]",
    ingredients = {
      item_ing("low-density-structure", 10),
      item_ing("er-precision-frame", 6),
      item_ing("processing-unit", 10),
      item_ing("solar-panel", 5),
      item_ing("accumulator", 5),
      item_ing("radar", 1)
    },
    results = {
      { type = "item", name = "er-orbital-payload", amount = 1 }
    }
  },
  -- 7. Flight Avionics & Telemetry Hardware Recovery (shared non-card process in Launch Control Station)
  {
    type = "recipe",
    name = "er-telemetry-hardware-recovery",
    categories = { "er-launch-telemetry" },
    enabled = false,
    energy_required = 6.0,
    allow_productivity = false,
    allow_decomposition = false,
    auto_recycle = false,
    icons = disposal_icons(gfx.icons("er-orbital-telemetry", "endgame"), "er-precision-frame", "intermediates"),
    subgroup = "er-endgame",
    order = "e04[er-orbital-telemetry]-b[recovery]",
    ingredients = {
      item_ing("er-orbital-telemetry", 2),
      item_ing("steel-plate", 2)
    },
    results = {
      { type = "item", name = "er-precision-frame", amount = 2 },
      { type = "item", name = "processing-unit", amount = 1 }
    }
  },
  -- 8. Orbital Telemetry Data Decoding -> Multi-Discipline Science Packs for Sustained Infinite SPM Sinks
  {
    type = "recipe",
    name = "er-decode-orbital-telemetry",
    categories = { "er-launch-telemetry", "er-precision-machining" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = gfx.icons("er-orbital-telemetry", "endgame"),
    subgroup = "er-science-cards",
    order = "09[er-decode-orbital-telemetry]",
    ingredients = {
      item_ing("er-orbital-telemetry", 1)
    },
    results = {
      { type = "item", name = "er-card-mechanical", amount = 2 },
      { type = "item", name = "er-card-thermal",    amount = 2 },
      { type = "item", name = "er-card-material",   amount = 2 },
      { type = "item", name = "er-card-fluid",      amount = 2 },
      { type = "item", name = "er-card-chemical",   amount = 2 },
      { type = "item", name = "er-card-electrical", amount = 2 }
    }
  },
  -- 9. Hidden Fixed Launch-Pad Vehicle Integration Recipe (1 modular stage + 100 conditioned propellant / step, 20 steps = 1 rocket)
  {
    type = "recipe",
    name = "er-launch-pad-integration",
    categories = { "er-rocket-integration" },
    enabled = true,
    hidden = true,
    hidden_in_factoriopedia = true,
    hide_from_player_crafting = true,
    auto_recycle = false,
    allow_productivity = true,
    allow_decomposition = false,
    energy_required = 2.5,
    icons = gfx.icons("er-launch-pad", "endgame"),
    subgroup = "er-endgame",
    order = "z-internal[er-launch-pad-integration]",
    ingredients = {
      item_ing("er-rocket-stage", 1),
      { type = "fluid", name = "er-conditioned-propellant", amount = 100 }
    },
    results = {
      { type = "item", name = "er-launch-pad-part", amount = 1 }
    }
  }
}

for _, list in ipairs({
  universal_intermediate_recipes,
  science_card_recipes,
  metallurgy_recipes,
  chemistry_recipes,
  cryo_recipes,
  optics_recipes,
  em_recipes,
  highenergy_recipes,
  endgame_recipes,
  aerospace_recipes,
  disposal_recipes,
  composite_and_mineral_recipes,
  recycling_recipes,
  specialty_alloy_recipes
}) do
  for i = 1, #list do
    recipes[#recipes + 1] = list[i]
  end
end

data:extend(recipes)
