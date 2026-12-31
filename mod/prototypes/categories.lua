-- Engineering Revolution: Item Groups, Subgroups & Recipe Categories

data:extend({
  -- Dedicated domain crafting tabs (tabs auto-appear only once unlocked recipes exist)
  {
    type = "item-group",
    name = "engineering-revolution",
    order = "c-er-1",
    icon = "__engineering-revolution__/graphics/works/windmill/icon.png",
    icon_size = 64
  },
  {
    type = "item-group",
    name = "er-thermal-process",
    order = "c-er-2",
    icon = "__engineering-revolution__/graphics/works/blast-furnace/icon.png",
    icon_size = 64
  },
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
    icon = "__engineering-revolution__/graphics/icons/er-engineering-data.png",
    icon_size = 64
  },

  -- Tab 1: Mechanical, Airflow & Power
  { type = "item-subgroup", name = "er-mechanical",          group = "engineering-revolution", order = "a-mechanical" },
  { type = "item-subgroup", name = "er-pneumatic",           group = "engineering-revolution", order = "b-pneumatic" },
  { type = "item-subgroup", name = "er-power",               group = "engineering-revolution", order = "c-power" },

  -- Tab 2: Thermal, Metallurgy, Chemistry & Cryogenics
  { type = "item-subgroup", name = "er-thermal",             group = "er-thermal-process",     order = "a-thermal" },
  { type = "item-subgroup", name = "er-metallurgy",          group = "er-thermal-process",     order = "b-metallurgy" },
  { type = "item-subgroup", name = "er-chemistry",           group = "er-thermal-process",     order = "c-chemistry" },
  { type = "item-subgroup", name = "er-cryogenics",          group = "er-thermal-process",     order = "d-cryogenics" },

  -- Tab 3: Optics, Electromagnetism, High-Energy & Aerospace
  { type = "item-subgroup", name = "er-optics",              group = "er-advanced-tech",       order = "a-optics" },
  { type = "item-subgroup", name = "er-electromagnetism",    group = "er-advanced-tech",       order = "b-em" },
  { type = "item-subgroup", name = "er-highenergy",          group = "er-advanced-tech",       order = "c-highenergy" },
  { type = "item-subgroup", name = "er-endgame",             group = "er-advanced-tech",       order = "d-endgame" },

  -- Tab 4: Control, Macro-Transport & Terrain
  { type = "item-subgroup", name = "er-control",             group = "er-control-logistics",   order = "a-control" },
  { type = "item-subgroup", name = "er-terrain",             group = "er-control-logistics",   order = "c-terrain" },

  -- Tab 5: Science Cards, Materials, Modules, Resources & Fluids
  { type = "item-subgroup", name = "er-science-cards",       group = "er-materials-cards",     order = "a-science-cards" },
  { type = "item-subgroup", name = "er-intermediates",       group = "er-materials-cards",     order = "b-intermediates" },
  { type = "item-subgroup", name = "er-specialty-materials", group = "er-materials-cards",     order = "c-specialty-materials" },
  { type = "item-subgroup", name = "er-raw-resources",       group = "er-materials-cards",     order = "e-raw-resources" },
  { type = "item-subgroup", name = "er-composite-resources", group = "er-materials-cards",     order = "f-composite-resources" },
  { type = "item-subgroup", name = "er-byproducts",          group = "er-materials-cards",     order = "g-byproducts" },
  { type = "item-subgroup", name = "er-fluids",              group = "er-materials-cards",     order = "h-fluids" },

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
  { type = "recipe-category", name = "er-joint-trial" },
  { type = "recipe-category", name = "er-underground-heat-passive" },
  { type = "recipe-category", name = "er-solid-disposal" },
  { type = "recipe-category", name = "er-gas-disposal" },
  { type = "recipe-category", name = "er-liquid-disposal" },
  { type = "recipe-category", name = "er-scrap-recycling" },
  { type = "recipe-category", name = "er-rocket-assembly" },
  { type = "recipe-category", name = "er-propellant-conditioning" },
  { type = "recipe-category", name = "er-launch-telemetry" },
  { type = "recipe-category", name = "er-rocket-integration" }
})
