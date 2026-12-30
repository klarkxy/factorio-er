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

-- ============================================================================
-- 1. Building Recipes for ALL 50 ER Entities
-- ============================================================================

-- Domain 1: Thermal & Starter Heat Smelting
add_building_recipe("er-firebox", true, 2.0, {
  item_ing("stone-brick", 8),
  item_ing("iron-plate", 4)
}, 1, "thermal", 0)

recipes[#recipes + 1] = {
  type = "recipe",
  name = "er-firebox-fallback",
  enabled = true,
  energy_required = 3.5,
  allow_decomposition = false,
  ingredients = {
    item_ing("stone", 12),
    item_ing("wood", 4)
  },
  results = {
    { type = "item", name = "er-firebox", amount = 1 }
  },
  subgroup = "er-thermal",
  order = "a-bldg-00b[er-firebox-fallback]"
}

add_building_recipe("er-combustion-chamber", false, 3.0, {
  item_ing("stone-brick", 15),
  item_ing("iron-plate", 15),
  item_ing("copper-plate", 10)
}, 1, "thermal", 1)

add_building_recipe("er-heat-pipe", true, 0.5, {
  item_ing("copper-plate", 2),
  item_ing("iron-plate", 1)
}, 1, "thermal", 2)

recipes[#recipes + 1] = {
  type = "recipe",
  name = "er-heat-pipe-fallback",
  enabled = true,
  energy_required = 1.5,
  allow_decomposition = false,
  ingredients = {
    item_ing("stone", 4),
    item_ing("coal", 1)
  },
  results = {
    { type = "item", name = "er-heat-pipe", amount = 1 }
  },
  subgroup = "er-thermal",
  order = "a-bldg-02b[er-heat-pipe-fallback]"
}

add_building_recipe("er-underground-heat-pipe", false, 2.0, {
  item_ing("er-heat-pipe", 4),
  item_ing("stone-brick", 6),
  item_ing("steel-plate", 4)
}, 2, "thermal", 2)

add_building_recipe("er-basic-smelter", true, 2.5, {
  item_ing("stone-brick", 10),
  item_ing("iron-plate", 6)
}, 1, "thermal", 3)

recipes[#recipes + 1] = {
  type = "recipe",
  name = "er-basic-smelter-fallback",
  enabled = true,
  energy_required = 4.0,
  allow_decomposition = false,
  ingredients = {
    item_ing("stone", 15),
    item_ing("wood", 4)
  },
  results = {
    { type = "item", name = "er-basic-smelter", amount = 1 }
  },
  subgroup = "er-thermal",
  order = "a-bldg-03b[er-basic-smelter-fallback]"
}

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
  item_ing("steel-plate", 20),
  item_ing("stone-brick", 30),
  item_ing("er-heat-pipe", 10),
  item_ing("copper-plate", 20)
}, 1, "thermal", 5)

add_building_recipe("er-waste-heat-recoverer", false, 4.0, {
  item_ing("steel-plate", 10),
  item_ing("er-heat-pipe", 4),
  item_ing("copper-plate", 12),
  item_ing("advanced-circuit", 4)
}, 1, "thermal", 6)

add_building_recipe("er-geothermal-well", false, 6.0, {
  item_ing("steel-plate", 20),
  item_ing("er-heat-pipe", 8),
  item_ing("pipe", 12),
  item_ing("iron-gear-wheel", 12)
}, 1, "thermal", 7)

-- Domain 2: Mechanical (16 active entities; er-shaft-corner/junction/splitter retired!)
add_building_recipe("er-hand-crank", true, 1.5, {
  item_ing("iron-plate", 3),
  item_ing("iron-gear-wheel", 2)
}, 1, "mechanical", 1)

add_building_recipe("er-windmill", true, 3.0, {
  item_ing("iron-plate", 8),
  item_ing("iron-gear-wheel", 4),
  item_ing("er-shaft", 2)
}, 1, "mechanical", 2)

add_building_recipe("er-large-windmill", false, 8.0, {
  item_ing("er-precision-frame", 6),
  item_ing("steel-plate", 24),
  item_ing("iron-gear-wheel", 16),
  item_ing("er-shaft", 6)
}, 1, "mechanical", 3)

add_building_recipe("er-waterwheel", true, 2.0, {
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
  item_ing("iron-plate", 2),
  item_ing("iron-gear-wheel", 1)
}, 2, "mechanical", 8)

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

add_building_recipe("er-mechanical-drill", false, 2.0, {
  item_ing("iron-plate", 10),
  item_ing("iron-gear-wheel", 6),
  item_ing("er-shaft", 1)
}, 1, "mechanical", 15)

add_building_recipe("er-mechanical-assembler", true, 2.0, {
  item_ing("iron-plate", 12),
  item_ing("iron-gear-wheel", 8),
  item_ing("copper-plate", 4)
}, 1, "mechanical", 16)

-- Domain 3: Pneumatic (4) — er-blower enabled = true at game start!
add_building_recipe("er-blower", true, 1.5, {
  item_ing("iron-plate", 6),
  item_ing("iron-gear-wheel", 4),
  item_ing("pipe", 2)
}, 1, "pneumatic", 1)

add_building_recipe("er-electric-fan", false, 2.0, {
  item_ing("iron-plate", 8),
  item_ing("iron-gear-wheel", 4),
  item_ing("electronic-circuit", 4),
  item_ing("copper-cable", 6)
}, 1, "pneumatic", 2)

-- Retired piped air duct recipe (hidden & disabled; airflow is strictly 4-way open-space propagation)
recipes[#recipes + 1] = {
  type = "recipe",
  name = "er-air-duct",
  enabled = false,
  hidden = true,
  hidden_in_factoriopedia = true,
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

-- Domain 4: Power (3)
add_building_recipe("er-generator", false, 4.0, {
  item_ing("steel-plate", 8),
  item_ing("copper-cable", 20),
  item_ing("iron-gear-wheel", 10),
  item_ing("er-shaft", 2)
}, 1, "power", 1)

add_building_recipe("er-electric-motor", false, 4.0, {
  item_ing("steel-plate", 8),
  item_ing("copper-cable", 20),
  item_ing("electronic-circuit", 5),
  item_ing("er-shaft", 2)
}, 1, "power", 2)

add_building_recipe("er-electric-heater", false, 3.0, {
  item_ing("steel-plate", 6),
  item_ing("er-heat-pipe", 2),
  item_ing("electronic-circuit", 5),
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
  item_ing("electronic-circuit", 6),
  item_ing("pipe", 6)
}, 1, "metallurgy", 3)

add_building_recipe("er-rolling-mill", false, 4.0, {
  item_ing("steel-plate", 16),
  item_ing("iron-gear-wheel", 16),
  item_ing("er-shaft", 4),
  item_ing("pipe", 4)
}, 1, "metallurgy", 4)

-- Domain 6: Chemistry (2)
add_building_recipe("er-distillation-stage", false, 5.0, {
  item_ing("steel-plate", 15),
  item_ing("er-heat-pipe", 4),
  item_ing("pipe", 12),
  item_ing("electronic-circuit", 8)
}, 1, "chemistry", 1)

add_building_recipe("er-reflux-condenser", false, 4.0, {
  item_ing("steel-plate", 12),
  item_ing("copper-plate", 15),
  item_ing("pipe", 10),
  item_ing("electronic-circuit", 6)
}, 1, "chemistry", 2)

-- Domain 7: Cryogenics (3) — Stage 4 introduces er-precision-frame
add_building_recipe("er-heat-exchanger", false, 4.0, {
  item_ing("er-precision-frame", 2),
  item_ing("copper-plate", 20),
  item_ing("pipe", 10),
  item_ing("steel-plate", 8)
}, 1, "cryogenics", 1)

add_building_recipe("er-heat-pump", false, 6.0, {
  item_ing("er-precision-frame", 4),
  item_ing("advanced-circuit", 6),
  item_ing("pipe", 10),
  item_ing("er-electric-motor", 1)
}, 1, "cryogenics", 2)

add_building_recipe("er-cooling-tower", false, 5.0, {
  item_ing("er-electric-fan", 1),
  item_ing("steel-plate", 12),
  item_ing("pipe", 10),
  item_ing("er-cooling-fin", 4)
}, 1, "cryogenics", 3)

-- Domain 8: Optics (8)
add_building_recipe("er-laser-emitter", false, 8.0, {
  item_ing("er-precision-frame", 6),
  item_ing("advanced-circuit", 12),
  item_ing("battery", 8),
  item_ing("er-cooling-fin", 4)
}, 1, "optics", 1)

add_building_recipe("er-optical-mirror", false, 2.0, {
  item_ing("er-precision-frame", 1),
  item_ing("steel-plate", 2),
  item_ing("copper-plate", 4)
}, 1, "optics", 2)

add_building_recipe("er-beam-splitter", false, 2.5, {
  item_ing("er-precision-frame", 1),
  item_ing("advanced-circuit", 2),
  item_ing("copper-plate", 4)
}, 1, "optics", 3)

add_building_recipe("er-beam-combiner", false, 3.0, {
  item_ing("er-precision-frame", 2),
  item_ing("advanced-circuit", 4),
  item_ing("copper-plate", 6)
}, 1, "optics", 4)

add_building_recipe("er-focusing-lens", false, 3.0, {
  item_ing("er-precision-frame", 2),
  item_ing("advanced-circuit", 3),
  item_ing("plastic-bar", 4)
}, 1, "optics", 5)

add_building_recipe("er-optical-absorber", false, 4.0, {
  item_ing("er-precision-frame", 3),
  item_ing("er-heat-pipe", 6),
  item_ing("copper-plate", 12)
}, 1, "optics", 6)

add_building_recipe("er-optical-pv", false, 4.0, {
  item_ing("er-precision-frame", 3),
  item_ing("advanced-circuit", 8),
  item_ing("solar-panel", 2)
}, 1, "optics", 7)

add_building_recipe("er-optical-processor", false, 8.0, {
  item_ing("er-precision-frame", 8),
  item_ing("advanced-circuit", 15),
  item_ing("steel-plate", 15)
}, 1, "optics", 8)

add_building_recipe("er-solar-heliostat", false, 3.0, {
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
  item_ing("er-precision-frame", 2),
  item_ing("steel-plate", 4),
  item_ing("pipe", 2)
}, 2, "optics", 11)

-- Domain 9: Electromagnetism (4)
add_building_recipe("er-magnet-pole", false, 4.0, {
  item_ing("er-precision-frame", 2),
  item_ing("steel-plate", 10),
  item_ing("copper-cable", 30),
  item_ing("advanced-circuit", 4)
}, 1, "electromagnetism", 1)

add_building_recipe("er-superconducting-coil", false, 8.0, {
  item_ing("er-precision-frame", 4),
  item_ing("er-superconducting-wire", 12),
  item_ing("pipe", 6),
  item_ing("advanced-circuit", 6)
}, 1, "electromagnetism", 2)

add_building_recipe("er-magnetic-sorter", false, 6.0, {
  item_ing("er-precision-frame", 4),
  item_ing("steel-plate", 12),
  item_ing("advanced-circuit", 8),
  item_ing("transport-belt", 8)
}, 1, "electromagnetism", 3)

add_building_recipe("er-induction-heater", false, 6.0, {
  item_ing("er-precision-frame", 4),
  item_ing("copper-cable", 40),
  item_ing("advanced-circuit", 8),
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

-- Domain 11: Endgame (1)
add_building_recipe("er-joint-trial-hub", false, 30.0, {
  item_ing("er-precision-frame", 40),
  item_ing("er-high-energy-matrix", 20),
  item_ing("er-superconducting-wire", 40),
  item_ing("processing-unit", 40),
  item_ing("concrete", 100)
}, 1, "endgame", 1)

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

-- ============================================================================
-- 2. Baseline Intermediate Assembly Recipe (Stage 4)
--    (Alternative high-yield routes exist in Rolling Mill & Optical Processor!)
-- ============================================================================
recipes[#recipes + 1] = {
  type = "recipe",
  name = "er-precision-frame",
  categories = { "crafting", "advanced-crafting", "er-mechanical-crafting" },
  enabled = false,
  energy_required = 6.0,
  allow_productivity = true,
  ingredients = {
    item_ing("steel-plate", 4),
    item_ing("copper-plate", 4),
    item_ing("advanced-circuit", 2)
  },
  results = {
    { type = "item", name = "er-precision-frame", amount = 1 }
  },
  subgroup = "er-intermediates",
  order = "01[er-precision-frame]-a[standard]"
}

-- ============================================================================
-- A slow, non-handcraftable route. Early shafts can carry research all the
-- way to commissioning, while an optical line or beamline uses fewer inputs.
recipes[#recipes + 1] = {
  type = "recipe", name = "er-shaft-endurance-test",
  categories = { "er-mechanical-crafting" }, enabled = false,
  subgroup = "er-intermediates", order = "02[shaft-test]",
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
    icons = gfx.icons("er-precision-frame", "intermediates"),
    subgroup = "er-metallurgy",
    order = "d-roll-03[precision-frame]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel", amount = 20 },
      item_ing("copper-plate", 2),
      item_ing("advanced-circuit", 1)
    },
    results = {
      { type = "item", name = "er-precision-frame", amount = 1 }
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
      item_ing("plastic-bar", 1)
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
    icons = gfx.icons("er-precision-frame", "intermediates"),
    subgroup = "er-optics",
    order = "b-opt-01[precision-frame]",
    ingredients = {
      item_ing("steel-plate", 4),
      item_ing("copper-plate", 4),
      item_ing("advanced-circuit", 2)
    },
    results = {
      { type = "item", name = "er-precision-frame", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-optical-advanced-circuit",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    icons = gfx.icons("er-optical-processor", "optics"),
    subgroup = "er-optics",
    order = "b-opt-02[advanced-circuit]",
    ingredients = {
      item_ing("electronic-circuit", 2),
      item_ing("plastic-bar", 2),
      item_ing("copper-cable", 4)
    },
    results = {
      { type = "item", name = "advanced-circuit", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-optical-processing-unit",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 6.0,
    allow_productivity = true,
    icons = gfx.icons("er-optical-processor", "optics"),
    subgroup = "er-optics",
    order = "b-opt-03[processing-unit]",
    ingredients = {
      item_ing("electronic-circuit", 12),
      item_ing("advanced-circuit", 2),
      item_ing("battery", 1)
    },
    results = {
      { type = "item", name = "processing-unit", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-optical-engineering-data",
    categories = { "er-optical-processing" },
    enabled = false,
    energy_required = 10.0,
    allow_productivity = true,
    icons = gfx.icons("er-engineering-data", "intermediates"),
    subgroup = "er-optics",
    order = "b-opt-04[engineering-data]",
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
      item_ing("plastic-bar", 1),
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
--    High-energy (>= 150 MeV, multi-cavity / ring): high-energy matrix & engineering data
-- ============================================================================
local highenergy_recipes = {
  {
    type = "recipe",
    name = "er-beam-enrich-steel",
    categories = { "er-particle-processing" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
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
    energy_required = 8.0,
    allow_productivity = true,
    icons = gfx.icons("er-engineering-data", "intermediates"),
    subgroup = "er-highenergy",
    order = "b-beam-04[engineering-data]",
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
-- 9. Ground Joint-Run Endgame Trial Recipes (er-joint-trial-hub: 2 fluid in, 0 fluid out)
--    Exact per-phase 5-second consumption recipes (`er-joint-trial-t<1..3>-p<1..3>`)
--    matching `endgame.lua` PHASES[1..3] 1:1, plus combined staging recipes (`tier-1..3`).
--    `results = {}` prevents output-slot clogging and guarantees zero free science synthesis.
-- ============================================================================
local function make_joint_trial_phase_recipe(tier, phase, scale)
  local ings
  if phase == 1 then
    -- Phase 1: Bulk Surge (no fluids, no precision/high-energy items)
    ings = {
      item_ing("iron-plate", 20 * scale),
      item_ing("copper-plate", 20 * scale),
      item_ing("steel-plate", 5 * scale),
      item_ing("iron-gear-wheel", 10 * scale)
    }
  elseif phase == 2 then
    -- Phase 2: Precision & Thermal Load Switch
    ings = {
      item_ing("er-precision-frame", 5 * scale),
      item_ing("processing-unit", 5 * scale),
      { type = "fluid", name = "steam", amount = 150 * scale },
      { type = "fluid", name = "er-thermal-coolant", amount = 100 * scale }
    }
  else
    -- Phase 3: Full Combined Peak (matches endgame.lua PHASES[3] 1:1)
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
    enabled = false,
    energy_required = 5.0,
    allow_productivity = false,
    allow_decomposition = false,
    hide_from_player_crafting = true,
    icons = gfx.icons("er-joint-trial-hub", "endgame"),
    subgroup = "er-endgame",
    order = string.format("b-trial-t%d-p%d", tier, phase),
    ingredients = ings,
    results = {}
  }
end

local function make_joint_trial_recipe(tier, scale)
  return {
    type = "recipe",
    name = "er-joint-trial-tier-" .. tostring(tier),
    categories = { "er-joint-trial" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = false,
    allow_decomposition = false,
    hide_from_player_crafting = true,
    icons = gfx.icons("er-joint-trial-hub", "endgame"),
    subgroup = "er-endgame",
    order = string.format("c-trial-combined-%02d[tier-%d]", tier, tier),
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

for _, list in ipairs({
  metallurgy_recipes,
  chemistry_recipes,
  cryo_recipes,
  optics_recipes,
  em_recipes,
  highenergy_recipes,
  endgame_recipes
}) do
  for i = 1, #list do
    recipes[#recipes + 1] = list[i]
  end
end

data:extend(recipes)
