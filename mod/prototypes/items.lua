-- Engineering Revolution: Placeable Entity Items (50) & Custom Intermediates (4)
-- Strictly restrained custom item roster per ARCHITECTURE.md §2.2 & §2.3.

local gfx = require("prototypes.sounds_and_sprites")
local resource_defs = require("prototypes.resource_defs")
local item_sounds = require("__base__.prototypes.item_sounds")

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

-- ============================================================================
-- Natural Solid Mineral Items (24 = 16 New Independent + 8 Composite Deposits)
-- ============================================================================
local function make_ore_belt_pictures(spec)
  local variations = {}
  local suffixes = { "", "-1", "-2", "-3" }
  local is_composite = (spec.deposit_class == "composite")
  for i, suf in ipairs(suffixes) do
    local base_pic = {
      size = 64,
      filename = "__base__/graphics/icons/" .. spec.base_sheet .. suf .. ".png",
      scale = 0.5,
      mipmap_count = 4,
      tint = spec.tint
    }
    if is_composite then
      local accent_suf = suffixes[((i + 1) % 4) + 1]
      variations[i] = {
        layers = {
          base_pic,
          {
            size = 64,
            filename = "__base__/graphics/icons/" .. (spec.accent_sheet or "stone") .. accent_suf .. ".png",
            scale = 0.34,
            mipmap_count = 4,
            tint = spec.accent_tint
          }
        }
      }
    else
      variations[i] = base_pic
    end
  end
  return variations
end

for _, spec in ipairs(resource_defs.NEW_SOLID_SPECS) do
  local is_composite = (spec.deposit_class == "composite")
  local item_proto = {
    type = "item",
    name = spec.id,
    icons = resource_defs.make_resource_icons(spec),
    pictures = make_ore_belt_pictures(spec),
    subgroup = is_composite and "er-composite-resources" or "er-raw-resources",
    order = string.format("%s-%02d[%s]", is_composite and "b-comp" or "a-ind", spec.index, spec.id),
    inventory_move_sound = item_sounds.resource_inventory_move,
    pick_sound = item_sounds.resource_inventory_pickup,
    drop_sound = item_sounds.resource_inventory_move,
    stack_size = 50,
    weight = 2 * kg
  }
  if spec.color_hint then
    item_proto.color_hint = { text = spec.color_hint }
  end
  if spec.fuel_value then
    item_proto.fuel_categories = { "chemical" }
    item_proto.fuel_value = spec.fuel_value
  end
  items[#items + 1] = item_proto
end

data:extend(items)
