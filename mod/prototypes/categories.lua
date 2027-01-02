-- Engineering Revolution: Item Groups, Subgroups & Recipe Categories

local function row(name, group, order)
  return { type = "item-subgroup", name = name, group = group, order = order }
end

data:extend({
  -- Two additional tabs between base logistics and production.
  {
    type = "item-group",
    name = "engineering-revolution",
    order = "a-er-1",
    icon = "__engineering-revolution__/graphics/works/windmill/icon.png",
    icon_size = 64
  },
  {
    type = "item-group",
    name = "er-thermal-process",
    order = "a-er-2",
    icon = "__engineering-revolution__/graphics/works/blast-furnace/icon.png",
    icon_size = 64
  },
  -- Keep old group IDs for third parties and for the module and transport
  -- prototypes registered later in data.lua. After layout they have no ER rows.
  {
    type = "item-group",
    name = "er-advanced-tech",
    order = "c-er-3",
    icon = "__engineering-revolution__/graphics/works/laser-emitter/icon.png",
    icon_size = 64
  },
  {
    type = "item-group",
    name = "er-control-logistics",
    order = "c-er-4",
    icon = "__engineering-revolution__/graphics/icons/er-analog-gauge.png",
    icon_size = 64
  },
  {
    type = "item-group",
    name = "er-materials-cards",
    order = "c-er-5",
    icon = "__engineering-revolution__/graphics/industry-art/tab-er-materials-cards.png",
    icon_size = 128
  },

  -- Construction tools, including the blueprint book and planners, stay in
  -- vanilla's "tool" row. Native logistics rows retain their familiar order.
  row("er-aviation",                "logistics", "f-b"),
  row("er-control",                 "logistics", "h-a"),
  row("er-sequencing",              "logistics", "h-b"),
  row("er-terrain",                 "logistics", "i-a"),

  -- Keep the three starter rows in place when more machinery unlocks.
  row("er-shaft-sources",           "engineering-revolution", "a"),
  row("er-shaft-loads",             "engineering-revolution", "b"),
  row("er-transmission",            "engineering-revolution", "c"),
  row("er-shaft-auxiliaries",       "engineering-revolution", "d"),
  row("er-pneumatic",               "engineering-revolution", "e"),
  row("er-power",                   "engineering-revolution", "f"),
  row("er-mechanical",              "engineering-revolution", "z"), -- internal drives

  -- Put equipment ahead of machine-only processes.
  row("er-heat-sources",            "er-thermal-process", "a"),
  row("er-heat-loads",              "er-thermal-process", "b"),
  row("er-heat-transfer",           "er-thermal-process", "c"),
  row("er-metalworking-machines",   "er-thermal-process", "d"),
  row("er-chemical-plants",         "er-thermal-process", "e"),
  row("er-cooling-equipment",       "er-thermal-process", "f"),
  row("er-disposal",                "er-thermal-process", "g"),
  row("er-metallurgy",              "er-thermal-process", "h-a"),
  row("er-casting-recipes",         "er-thermal-process", "h-b"),
  row("er-rolling-recipes",         "er-thermal-process", "h-c"),
  row("er-refining-recipes",        "er-thermal-process", "i-a"),
  row("er-chemistry",               "er-thermal-process", "i-b"),
  row("er-biochemical-recipes",     "er-thermal-process", "i-c"),
  row("er-cryogenics",              "er-thermal-process", "j"),
  row("er-thermal",                 "er-thermal-process", "z"),

  row("er-light-sources",           "production", "f-b"),
  row("er-beam-routing",            "production", "f-c"),
  row("er-optics",                  "production", "f-d"),
  row("er-electromagnetism",        "production", "f-e"),
  row("er-highenergy",              "production", "f-f"),
  row("er-endgame",                 "production", "f-g"),
  row("er-flight-hardware",         "production", "f-h"),
  row("er-megacores",               "production", "f-i"),
  row("er-precision-processing",    "production", "h-a"),
  row("er-particle-treatment",      "production", "h-b"),
  row("er-megacore-processes",      "production", "h-c"),

  -- Show the eight standard card recipes together, ahead of alternatives.
  row("er-intermediates",           "intermediate-products", "g-a"),
  row("er-science-cards",           "intermediate-products", "g-b"),
  row("er-process-cards",           "intermediate-products", "g-c"),
  row("er-instrument-cards",        "intermediate-products", "g-d"),
  row("er-machined-parts",          "intermediate-products", "g-e"),
  row("er-specialty-materials",     "intermediate-products", "g-f"),
  row("er-specialty-smelting",      "intermediate-products", "g-g"),
  row("er-alloy-parts",             "intermediate-products", "g-h"),
  row("er-precision-materials",     "intermediate-products", "g-i"),
  row("er-raw-resources",           "intermediate-products", "h-a"),
  row("er-composite-resources",     "intermediate-products", "h-b"),
  row("er-ore-leaching",            "intermediate-products", "h-c"),
  row("er-byproducts",              "intermediate-products", "h-d"),
  row("er-fluids",                  "intermediate-products", "h-e"),

  row("er-ammunition-processes",    "combat", "b-a"),
  row("er-field-power",             "combat", "e-er-power"),
  row("er-field-tools",             "combat", "f-er-tools"),
  row("er-field-defense",           "combat", "g-er-defense"),

  -- Resource Categories
  { type = "resource-category", name = "er-geothermal" },

  -- Recipe Categories
  { type = "recipe-category", name = "er-mechanical-crafting" },
  { type = "recipe-category", name = "er-crushing-screening" },
  { type = "recipe-category", name = "er-precision-machining" },
  { type = "recipe-category", name = "er-central-smelting" },
  { type = "recipe-category", name = "er-blast-smelting" },
  { type = "recipe-category", name = "er-casting" },
  { type = "recipe-category", name = "er-rolling" },
  { type = "recipe-category", name = "er-distillation" },
  { type = "recipe-category", name = "er-reflux" },
  { type = "recipe-category", name = "er-cryo-exchange" },
  { type = "recipe-category", name = "er-optical-processing" },
  { type = "recipe-category", name = "er-magnetic-sorting" },
  { type = "recipe-category", name = "er-induction-smelting" },
  { type = "recipe-category", name = "er-particle-processing" },
  { type = "recipe-category", name = "er-underground-heat-passive" },
  { type = "recipe-category", name = "er-solid-disposal" },
  { type = "recipe-category", name = "er-gas-disposal" },
  { type = "recipe-category", name = "er-liquid-disposal" },
  { type = "recipe-category", name = "er-scrap-recycling" },
  { type = "recipe-category", name = "er-rocket-assembly" },
  { type = "recipe-category", name = "er-propellant-conditioning" },
  { type = "recipe-category", name = "er-launch-telemetry" },
  { type = "recipe-category", name = "er-rocket-integration" },
  { type = "recipe-category", name = "er-deep-drilling" },
  { type = "recipe-category", name = "er-isothermal-forging" }
})
