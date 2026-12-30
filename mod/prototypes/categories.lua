-- Engineering Revolution: Item Groups, Subgroups & Recipe Categories

data:extend({
  {
    type = "item-group",
    name = "engineering-revolution",
    order = "c-er",
    icon = "__base__/graphics/icons/assembling-machine-2.png",
    icon_size = 64
  },

  -- Item Subgroups (ordered by progression / domain)
  { type = "item-subgroup", name = "er-thermal",             group = "engineering-revolution", order = "a-thermal" },
  { type = "item-subgroup", name = "er-mechanical",          group = "engineering-revolution", order = "b-mechanical" },
  { type = "item-subgroup", name = "er-pneumatic",           group = "engineering-revolution", order = "c-pneumatic" },
  { type = "item-subgroup", name = "er-power",               group = "engineering-revolution", order = "d-power" },
  { type = "item-subgroup", name = "er-metallurgy",          group = "engineering-revolution", order = "e-metallurgy" },
  { type = "item-subgroup", name = "er-chemistry",           group = "engineering-revolution", order = "f-chemistry" },
  { type = "item-subgroup", name = "er-cryogenics",          group = "engineering-revolution", order = "g-cryogenics" },
  { type = "item-subgroup", name = "er-optics",              group = "engineering-revolution", order = "h-optics" },
  { type = "item-subgroup", name = "er-control",             group = "engineering-revolution", order = "h2-control" },
  { type = "item-subgroup", name = "er-electromagnetism",    group = "engineering-revolution", order = "i-em" },
  { type = "item-subgroup", name = "er-highenergy",          group = "engineering-revolution", order = "j-highenergy" },
  { type = "item-subgroup", name = "er-endgame",             group = "engineering-revolution", order = "k-endgame" },
  { type = "item-subgroup", name = "er-science-cards",       group = "engineering-revolution", order = "k2-science-cards" },
  { type = "item-subgroup", name = "er-raw-resources",       group = "engineering-revolution", order = "l0a-raw-resources" },
  { type = "item-subgroup", name = "er-composite-resources", group = "engineering-revolution", order = "l0b-composite-resources" },
  { type = "item-subgroup", name = "er-specialty-materials", group = "engineering-revolution", order = "l0c-specialty-materials" },
  { type = "item-subgroup", name = "er-intermediates",       group = "engineering-revolution", order = "l-intermediates" },
  { type = "item-subgroup", name = "er-byproducts",          group = "engineering-revolution", order = "l2-byproducts" },
  { type = "item-subgroup", name = "er-fluids",              group = "engineering-revolution", order = "m-fluids" },
  { type = "item-subgroup", name = "er-terrain",             group = "engineering-revolution", order = "n-terrain" },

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
