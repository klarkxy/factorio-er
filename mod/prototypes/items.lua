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

-- Domain 1: Thermal (6)
add_entity_group("thermal", "er-thermal", {
  "er-combustion-chamber",
  "er-heat-pipe",
  "er-central-smelter",
  "er-heat-boiler",
  "er-thermal-accumulator",
  "er-waste-heat-recoverer"
})

-- Domain 2: Mechanical (16 active + 3 deprecated legacy migration aliases)
add_entity_group("mechanical", "er-mechanical", {
  "er-hand-crank",
  "er-windmill",
  "er-large-windmill",
  "er-waterwheel",
  "er-combustion-engine",
  "er-steam-engine",
  "er-high-pressure-turbine",
  "er-shaft",
  "er-underground-shaft",
  "er-gearbox",
  "er-clutch",
  "er-flywheel",
  "er-mechanical-inserter",
  "er-long-mechanical-inserter",
  "er-mechanical-drill",
  "er-mechanical-assembler"
})

-- Deprecated v0.1.0 shaft/splitter items (hidden from player UI; kept for save & sandbox compatibility)
for idx, legacy_id in ipairs({ "er-shaft-corner", "er-shaft-junction", "er-power-splitter" }) do
  items[#items + 1] = {
    type = "item",
    name = legacy_id,
    icons = gfx.icons(legacy_id, "mechanical"),
    subgroup = "er-mechanical",
    order = string.format("z-legacy-%02d[%s]", idx, legacy_id),
    place_result = legacy_id,
    stack_size = 50,
    hidden = true,
    hidden_in_factoriopedia = true
  }
end

-- Domain 3: Pneumatic (4)
add_entity_group("pneumatic", "er-pneumatic", {
  "er-blower",
  "er-electric-fan",
  "er-air-duct",
  "er-cooling-fin"
})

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
