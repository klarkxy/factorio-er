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

items[#items + 1] = {
  type = "item",
  name = "er-solid-incinerator",
  icons = gfx.icons("er-solid-incinerator", "thermal"),
  subgroup = "er-thermal",
  order = "08[er-solid-incinerator]",
  place_result = "er-solid-incinerator",
  stack_size = 50
}

-- Domain 2: Mechanical, Shared Process, Research & Shaft Defense (20 active + 3 deprecated legacy migration aliases)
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
  "er-mechanical-assembler",
  "er-crusher-screener",
  "er-precision-lathe",
  "er-research-center",
  "er-mechanical-turret"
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

-- Domain 5: Metallurgy & Scrap Reclamation (5)
add_entity_group("metallurgy", "er-metallurgy", {
  "er-blast-furnace",
  "er-molten-pool",
  "er-casting-machine",
  "er-rolling-mill",
  "er-scrap-recycler"
})

-- Domain 6: Chemistry & Flare Disposal (3)
add_entity_group("chemistry", "er-chemistry", {
  "er-distillation-stage",
  "er-reflux-condenser",
  "er-flare-stack"
})

-- Domain 7: Cryogenics & Thermal Evaporation (4)
add_entity_group("cryogenics", "er-cryogenics", {
  "er-heat-exchanger",
  "er-heat-pump",
  "er-cooling-tower",
  "er-effluent-evaporator"
})

-- Domain 8: Optics (11)
add_entity_group("optics", "er-optics", {
  "er-laser-emitter",
  "er-solar-heliostat",
  "er-optical-mirror",
  "er-beam-splitter",
  "er-beam-combiner",
  "er-focusing-lens",
  "er-optical-shutter",
  "er-underground-optics",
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

-- Domain 11: Aerospace Launch Complex (4 active buildings — #38; legacy er-joint-trial-hub hidden below)
items[#items + 1] = {
  type = "item",
  name = "er-rocket-assembly-bay",
  icons = gfx.icons("er-rocket-assembly-bay", "endgame"),
  subgroup = "er-endgame",
  order = "01[er-rocket-assembly-bay]",
  place_result = "er-rocket-assembly-bay",
  stack_size = 10
}
items[#items + 1] = {
  type = "item",
  name = "er-propellant-umbilical",
  icons = gfx.icons("er-propellant-umbilical", "endgame"),
  subgroup = "er-endgame",
  order = "02[er-propellant-umbilical]",
  place_result = "er-propellant-umbilical",
  stack_size = 20
}
items[#items + 1] = {
  type = "item",
  name = "er-launch-control-station",
  icons = gfx.icons("er-launch-control-station", "endgame"),
  subgroup = "er-endgame",
  order = "03[er-launch-control-station]",
  place_result = "er-launch-control-station",
  stack_size = 20
}
items[#items + 1] = {
  type = "item",
  name = "er-launch-pad",
  icons = gfx.icons("er-launch-pad", "endgame"),
  subgroup = "er-endgame",
  order = "04[er-launch-pad]",
  place_result = "er-launch-pad",
  stack_size = 5
}
items[#items + 1] = {
  type = "item",
  name = "er-rocket-stage",
  icons = gfx.icons("er-rocket-stage", "endgame"),
  subgroup = "er-endgame",
  order = "05[er-rocket-stage]",
  stack_size = 10,
  weight = 100 * 1000
}
items[#items + 1] = {
  type = "item",
  name = "er-orbital-payload",
  icons = gfx.icons("er-orbital-payload", "endgame"),
  subgroup = "er-endgame",
  order = "06[er-orbital-payload]",
  stack_size = 1,
  weight = 1000 * 1000,
  send_to_orbit_mode = "automated",
  rocket_launch_products = {
    { type = "item", name = "er-orbital-telemetry", amount = 10 }
  }
}
items[#items + 1] = {
  type = "item",
  name = "er-orbital-telemetry",
  icons = gfx.icons("er-orbital-telemetry", "endgame"),
  subgroup = "er-endgame",
  order = "07[er-orbital-telemetry]",
  stack_size = 50,
  weight = 10 * 1000
}
items[#items + 1] = {
  type = "item",
  name = "er-launch-pad-part",
  icons = gfx.icons("er-rocket-stage", "endgame"),
  subgroup = "er-endgame",
  order = "z-internal[er-launch-pad-part]",
  stack_size = 5,
  hidden = true,
  hidden_in_factoriopedia = true,
  auto_recycle = false
}
items[#items + 1] = {
  type = "item",
  name = "er-joint-trial-hub",
  icons = gfx.icons("er-joint-trial-hub", "endgame"),
  subgroup = "er-endgame",
  order = "z-legacy[er-joint-trial-hub]",
  place_result = "er-joint-trial-hub",
  stack_size = 50,
  hidden = true,
  hidden_in_factoriopedia = true,
  auto_recycle = false
}

-- Domain 12: Control & Instrumentation (10 — Issue #30 ONI-style zero-code automation & gauges)
add_entity_group("control", "er-control", {
  "er-sensor-bridge",
  "er-analog-gauge",
  "er-signal-filter",
  "er-signal-delay",
  "er-signal-timer",
  "er-pulse-counter",
  "er-memory-latch",
  "er-hysteresis-switch",
  "er-signal-selector",
  "er-step-sequencer"
})

-- Domain 13: Modular Defense Structures (Issue #34; er-steam-turret defined in defense.lua, er-mechanical-turret in mechanical)
for idx, def_spec in ipairs({
  { id = "er-prism-tower",         domain = "optics",     stack = 50, order = "b[turret]-c2[er-prism-tower]" },
  { id = "er-cryo-turret",         domain = "cryogenics", stack = 50, order = "b[turret]-a3[er-cryo-turret]" },
  { id = "er-fire-control-center", domain = "control",    stack = 20, order = "b[turret]-d1[er-fire-control-center]" },
  { id = "er-heavy-artillery",     domain = "metallurgy", stack = 10, order = "b[turret]-d2[er-heavy-artillery]" }
}) do
  items[#items + 1] = {
    type = "item",
    name = def_spec.id,
    icons = gfx.icons(def_spec.id, def_spec.domain),
    subgroup = "defensive-structure",
    order = def_spec.order or string.format("b[turret]-z%02d[%s]", idx, def_spec.id),
    place_result = def_spec.id,
    stack_size = def_spec.stack
  }
end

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

-- ============================================================================
-- Fixed-Recipe Optional Specialty Alloys & Materials (#26 — 100% optional outside [CORE])
-- ============================================================================
local SPECIALTY_MATERIALS = {
  { name = "er-bronze-plate",          stack_size = 100, order = "01[er-bronze-plate]" },
  { name = "er-brass-plate",           stack_size = 100, order = "02[er-brass-plate]" },
  { name = "er-invar-stainless-plate", stack_size = 100, order = "03[er-invar-stainless-plate]" },
  { name = "er-aluminum-plate",        stack_size = 100, order = "04[er-aluminum-plate]" },
  { name = "er-titanium-alloy",        stack_size = 100, order = "05[er-titanium-alloy]" },
  { name = "er-tungsten-carbide",      stack_size = 100, order = "06[er-tungsten-carbide]" },
  { name = "er-superalloy-plate",      stack_size = 100, order = "07[er-superalloy-plate]" },
  { name = "er-monocrystal-wafer",     stack_size = 100, order = "08[er-monocrystal-wafer]" },
  { name = "er-rare-earth-oxide",      stack_size = 100, order = "09[er-rare-earth-oxide]" },
  { name = "er-raw-crystal",           stack_size = 100, order = "10[er-raw-crystal]" },
  { name = "er-catalyst-pellet",       stack_size = 100, order = "11[er-catalyst-pellet]" }
}

for _, spec in ipairs(SPECIALTY_MATERIALS) do
  items[#items + 1] = {
    type = "item",
    name = spec.name,
    icons = gfx.icons(spec.name, "intermediates"),
    subgroup = "er-specialty-materials",
    order = spec.order,
    stack_size = spec.stack_size
  }
end

-- ============================================================================
-- Solid Industrial Byproducts (#26 — always paired with Rank-0 disposal & optional recycling)
-- ============================================================================
local SOLID_BYPRODUCTS = {
  { name = "er-slag",             stack_size = 200, order = "01[er-slag]" },
  { name = "er-mineral-tailings", stack_size = 200, order = "02[er-mineral-tailings]" },
  { name = "er-ash",              stack_size = 200, order = "03[er-ash]" },
  { name = "er-bio-waste",        stack_size = 200, order = "04[er-bio-waste]" }
}

for _, spec in ipairs(SOLID_BYPRODUCTS) do
  items[#items + 1] = {
    type = "item",
    name = spec.name,
    icons = gfx.icons(spec.name, "intermediates"),
    subgroup = "er-byproducts",
    order = spec.order,
    stack_size = spec.stack_size
  }
end

-- Note: `er-quartz-sand` item is registered below via `resource_defs.NEW_SOLID_SPECS`
-- (minable from natural Silica Quartz Sand deposits AND craftable via `er-crush-stone-quartz`).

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
