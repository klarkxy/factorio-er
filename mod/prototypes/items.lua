-- Engineering Revolution: Placeable Entity Items (50) & Custom Intermediates (4)
-- Strictly restrained custom item roster per ARCHITECTURE.md §2.2 & §2.3.

local gfx = require("prototypes.sounds_and_sprites")

local items = {}

local function add_entity_group(domain, subgroup, ids)
  for idx, id in ipairs(ids) do
    items[#items + 1] = {
      type = "item",
      name = id,
      icons = gfx.icons(id, domain),
      subgroup = subgroup,
      order = string.format("%02d[%s]", idx, id),
      place_result = id,
      stack_size = 50
    }
  end
end

local function marked_base_icon(base_icon, badge_id, domain)
  local mark = table.deepcopy(gfx.icons(badge_id, domain)[1])
  mark.scale = 0.28
  mark.shift = { 8, 8 }
  return {
    { icon = base_icon, icon_size = 64 },
    mark
  }
end

-- Domain 1: Thermal (10)
items[#items + 1] = {
  type = "item",
  name = "er-firebox",
  icons = marked_base_icon("__base__/graphics/icons/stone-furnace.png", "er-heat-pipe", "thermal"),
  subgroup = "er-thermal",
  order = "00a[er-firebox]",
  place_result = "er-firebox",
  stack_size = 50
}

add_entity_group("thermal", "er-thermal", {
  "er-combustion-chamber",
  "er-heat-pipe",
  "er-central-smelter",
  "er-heat-boiler",
  "er-thermal-accumulator",
  "er-waste-heat-recoverer"
})

items[#items + 1] = {
  type = "item",
  name = "er-underground-heat-pipe",
  icons = marked_base_icon("__base__/graphics/icons/pipe-to-ground.png", "er-heat-pipe", "thermal"),
  subgroup = "er-thermal",
  order = "02b[er-underground-heat-pipe]",
  place_result = "er-underground-heat-pipe",
  stack_size = 50
}

items[#items + 1] = {
  type = "item",
  name = "er-basic-smelter",
  icons = marked_base_icon("__base__/graphics/icons/steel-furnace.png", "er-heat-pipe", "thermal"),
  subgroup = "er-thermal",
  order = "02c[er-basic-smelter]",
  place_result = "er-basic-smelter",
  stack_size = 50
}

items[#items + 1] = {
  type = "item",
  name = "er-geothermal-well",
  icons = marked_base_icon("__base__/graphics/icons/pumpjack.png", "er-heat-pipe", "thermal"),
  subgroup = "er-thermal",
  order = "07[er-geothermal-well]",
  place_result = "er-geothermal-well",
  stack_size = 50
}

-- Domain 2: Mechanical (10)
add_entity_group("mechanical", "er-mechanical", {
  "er-waterwheel",
  "er-mechanical-assembler",
  "er-mechanical-drill",
  "er-steam-engine",
  "er-shaft",
  "er-shaft-corner",
  "er-shaft-junction",
  "er-clutch",
  "er-power-splitter",
  "er-flywheel"
})

-- Domain 3: Pneumatic (3 active + 1 retired hidden er-air-duct for migration safety)
add_entity_group("pneumatic", "er-pneumatic", {
  "er-blower",
  "er-electric-fan",
  "er-cooling-fin"
})

items[#items + 1] = {
  type = "item",
  name = "er-air-duct",
  hidden = true,
  hidden_in_factoriopedia = true,
  icons = gfx.icons("er-air-duct", "pneumatic"),
  subgroup = "er-pneumatic",
  order = "99[er-air-duct]",
  place_result = "er-air-duct",
  stack_size = 50
}

-- Domain 4: Power (3)
add_entity_group("power", "er-power", {
  "er-generator",
  "er-electric-motor",
  "er-electric-heater"
})

-- Domain 5: Metallurgy (4)
add_entity_group("metallurgy", "er-metallurgy", {
  "er-blast-furnace",
  "er-molten-pool",
  "er-casting-machine",
  "er-rolling-mill"
})

-- Domain 6: Chemistry (2)
add_entity_group("chemistry", "er-chemistry", {
  "er-distillation-stage",
  "er-reflux-condenser"
})

-- Domain 7: Cryogenics (3)
add_entity_group("cryogenics", "er-cryogenics", {
  "er-heat-exchanger",
  "er-heat-pump",
  "er-cooling-tower"
})

-- Domain 8: Optics (8)
add_entity_group("optics", "er-optics", {
  "er-laser-emitter",
  "er-optical-mirror",
  "er-beam-splitter",
  "er-beam-combiner",
  "er-focusing-lens",
  "er-optical-absorber",
  "er-optical-pv",
  "er-optical-processor"
})

-- Domain 9: Electromagnetism (4)
add_entity_group("electromagnetism", "er-electromagnetism", {
  "er-magnet-pole",
  "er-superconducting-coil",
  "er-magnetic-sorter",
  "er-induction-heater"
})

-- Domain 10: High-Energy (5)
add_entity_group("highenergy", "er-highenergy", {
  "er-particle-injector",
  "er-accelerator-cavity",
  "er-bending-magnet",
  "er-beam-extractor",
  "er-particle-target"
})

-- Domain 11: Endgame (1)
add_entity_group("endgame", "er-endgame", {
  "er-joint-trial-hub"
})

-- Custom Intermediates (4 ONLY — strictly restrained!)
items[#items + 1] = {
  type = "item",
  name = "er-precision-frame",
  icons = gfx.icons("er-precision-frame", "intermediates"),
  subgroup = "er-intermediates",
  order = "01[er-precision-frame]",
  stack_size = 50
}

items[#items + 1] = {
  type = "item",
  name = "er-superconducting-wire",
  icons = gfx.icons("er-superconducting-wire", "intermediates"),
  subgroup = "er-intermediates",
  order = "02[er-superconducting-wire]",
  stack_size = 50
}

items[#items + 1] = {
  type = "item",
  name = "er-high-energy-matrix",
  icons = gfx.icons("er-high-energy-matrix", "intermediates"),
  subgroup = "er-intermediates",
  order = "03[er-high-energy-matrix]",
  stack_size = 50
}

items[#items + 1] = {
  type = "tool",
  name = "er-engineering-data",
  icons = gfx.icons("er-engineering-data", "intermediates"),
  subgroup = "er-intermediates",
  order = "04[er-engineering-data]",
  durability = 1,
  durability_description_key = "description.science-pack-remaining-amount-key",
  durability_description_value = "description.science-pack-remaining-amount-value",
  stack_size = 50
}

data:extend(items)
