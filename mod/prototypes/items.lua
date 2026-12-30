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

-- Domain 2: Mechanical (10 base + 3 PR-1c shared process & research buildings)
add_entity_group("mechanical", "er-mechanical", {
  "er-waterwheel",
  "er-mechanical-assembler",
  "er-crusher-screener",
  "er-precision-lathe",
  "er-research-center",
  "er-mechanical-drill",
  "er-steam-engine",
  "er-shaft",
  "er-shaft-corner",
  "er-shaft-junction",
  "er-clutch",
  "er-power-splitter",
  "er-flywheel"
})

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

-- ============================================================================
-- Universal Reusable Intermediates (#24, #26 — zero single-use filler parts)
-- ============================================================================
local UNIVERSAL_INTERMEDIATES = {
  { name = "er-iron-rod",             stack_size = 100, order = "01[er-iron-rod]" },
  { name = "er-steel-ball",           stack_size = 100, order = "02[er-steel-ball]" },
  { name = "er-bearing",              stack_size = 100, order = "03[er-bearing]" },
  { name = "er-electromagnetic-coil", stack_size = 100, order = "04[er-electromagnetic-coil]" },
  { name = "er-small-motor",          stack_size = 50,  order = "05[er-small-motor]" },
  { name = "er-precision-frame",      stack_size = 50,  order = "06[er-precision-frame]" },
  { name = "er-glass-sheet",          stack_size = 100, order = "07[er-glass-sheet]" },
  { name = "er-optical-glass",        stack_size = 50,  order = "08[er-optical-glass]" },
  { name = "er-superconducting-wire", stack_size = 50,  order = "09[er-superconducting-wire]" },
  { name = "er-high-energy-matrix",   stack_size = 50,  order = "10[er-high-energy-matrix]" }
}

for _, spec in ipairs(UNIVERSAL_INTERMEDIATES) do
  items[#items + 1] = {
    type = "item",
    name = spec.name,
    icons = gfx.icons(spec.name, "intermediates"),
    subgroup = "er-intermediates",
    order = spec.order,
    stack_size = spec.stack_size
  }
end

-- Guarded Quartz Sand intermediate (merges cleanly when PR-1d natural mineral item is also present)
if not (data.raw.item and data.raw.item["er-quartz-sand"]) then
  items[#items + 1] = {
    type = "item",
    name = "er-quartz-sand",
    icons = gfx.icons("er-quartz-sand", "intermediates"),
    subgroup = "er-intermediates",
    order = "06b[er-quartz-sand]",
    stack_size = 50
  }
end

-- ============================================================================
-- 8 Flat, Tierless Discipline Science Cards (`ToolPrototype`, durability = 1, stack_size = 200)
-- ============================================================================
local DISCIPLINE_CARD_ORDER = {
  "er-card-mechanical",
  "er-card-thermal",
  "er-card-material",
  "er-card-fluid",
  "er-card-chemical",
  "er-card-electrical",
  "er-card-optical",
  "er-card-control"
}

for _, card_id in ipairs(DISCIPLINE_CARD_ORDER) do
  local cspec = gfx.DISCIPLINE_CARDS[card_id]
  items[#items + 1] = {
    type = "tool",
    name = card_id,
    icons = gfx.icons(card_id, "intermediates"),
    subgroup = "er-science-cards",
    order = cspec.order,
    color_hint = { text = cspec.code },
    durability = 1,
    durability_description_key = "description.science-pack-remaining-amount-key",
    durability_description_value = "description.science-pack-remaining-amount-value",
    stack_size = 200
  }
end

-- Legacy v0.1.0 `er-engineering-data` kept safely hidden in `data.raw.tool` (NEVER `= nil`!)
items[#items + 1] = {
  type = "tool",
  name = "er-engineering-data",
  icons = gfx.icons("er-engineering-data", "intermediates"),
  subgroup = "er-intermediates",
  order = "z-legacy[er-engineering-data]",
  durability = 1,
  durability_description_key = "description.science-pack-remaining-amount-key",
  durability_description_value = "description.science-pack-remaining-amount-value",
  stack_size = 50,
  hidden = true,
  hidden_in_factoriopedia = true
}

data:extend(items)
