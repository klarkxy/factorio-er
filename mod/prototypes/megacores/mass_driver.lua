-- Factorio: Megastructures — Wave 1 Megastructure Core #13: Electromagnetic Mass Driver
-- Prototypes:
--   1. `er-mass-driver-launcher` (5x7 `container`, 48 slots, circuit-wired, zero recipe lock)
--   2. `er-mass-driver-power`    (hidden co-located `electric-energy-interface`, 80 MJ / 20 MW pulse bank)
--   3. `er-mass-driver-catcher`  (5x5 `container`, 64 slots, W/E flywheel kinetic recovery shaft ports)
-- Tech unlock (`er-megacore-mass-driver`, Rank 11, optional `is_core = false`) lives in `tech_catalog.lua`.

local util = require("util")
local gfx = require("prototypes.sounds_and_sprites")
local works = require("prototypes.works")
local works_models = require("prototypes.works_data")

local STANDARD_FLAGS = { "placeable-neutral", "placeable-player", "player-creation" }
local base_chest = data.raw["container"] and data.raw["container"]["steel-chest"]

local function resolve_subgroup()
  if data.raw["item-subgroup"] and data.raw["item-subgroup"]["er-megacores"] then
    return "er-megacores"
  end
  return "er-electromagnetism"
end

local function still_picture(id)
  if works_models[id] then
    return works.still(id)
  end
  if base_chest and base_chest.picture then
    return table.deepcopy(base_chest.picture)
  end
  return util.empty_sprite()
end

local function item_ing(name, amount)
  return { type = "item", name = name, amount = amount }
end

local megacore_subgroup = resolve_subgroup()

-- 1. Mass Driver Launcher (5x7 container, 48 slots, 12-tile circuit wire)
local launcher = {
  type = "container",
  name = "er-mass-driver-launcher",
  icons = gfx.icons("er-mass-driver-launcher", "megacore"),
  flags = table.deepcopy(STANDARD_FLAGS),
  minable = { mining_time = 0.8, result = "er-mass-driver-launcher" },
  max_health = 2400,
  corpse = "big-remnants",
  dying_explosion = "big-explosion",
  collision_box = { { -2.2, -3.2 }, { 2.2, 3.2 } },
  selection_box = { { -2.5, -3.5 }, { 2.5, 3.5 } },
  inventory_size = 48,
  open_sound = base_chest and base_chest.open_sound or nil,
  close_sound = base_chest and base_chest.close_sound or nil,
  impact_category = base_chest and base_chest.impact_category or "metal",
  resistances = {
    { type = "fire", percent = 85 },
    { type = "impact", percent = 60 }
  },
  circuit_wire_max_distance = 12,
  circuit_connector = base_chest and base_chest.circuit_connector and table.deepcopy(base_chest.circuit_connector) or nil,
  picture = still_picture("er-mass-driver-launcher")
}

-- 2. Hidden Co-Located Pulse Capacitor Bank (80 MJ buffer, 20 MW input flow)
local launcher_power = {
  type = "electric-energy-interface",
  name = "er-mass-driver-power",
  icons = gfx.icons("er-mass-driver-launcher", "megacore"),
  localised_name = { "entity-name.er-mass-driver-launcher" },
  flags = {
    "placeable-off-grid",
    "not-on-map",
    "not-blueprintable",
    "not-deconstructable",
    "hide-alt-info"
  },
  hidden = true,
  hidden_in_factoriopedia = true,
  selectable_in_game = false,
  max_health = 100,
  collision_mask = { layers = {} },
  collision_box = { { -0.2, -0.2 }, { 0.2, 0.2 } },
  selection_box = { { -0.2, -0.2 }, { 0.2, 0.2 } },
  energy_source = {
    type = "electric",
    usage_priority = "secondary-input",
    buffer_capacity = "80MJ",
    input_flow_limit = "20MW",
    output_flow_limit = "0W"
  },
  energy_usage = "0W",
  energy_production = "0W",
  gui_mode = "none",
  picture = util.empty_sprite()
}

-- 3. Mass Driver Catcher (5x5 container, 64 slots, W/E flywheel kinetic recovery ports)
local catcher = {
  type = "container",
  name = "er-mass-driver-catcher",
  icons = gfx.icons("er-mass-driver-catcher", "megacore"),
  flags = table.deepcopy(STANDARD_FLAGS),
  minable = { mining_time = 0.8, result = "er-mass-driver-catcher" },
  max_health = 2400,
  corpse = "big-remnants",
  dying_explosion = "big-explosion",
  collision_box = { { -2.2, -2.2 }, { 2.2, 2.2 } },
  selection_box = { { -2.5, -2.5 }, { 2.5, 2.5 } },
  inventory_size = 64,
  open_sound = base_chest and base_chest.open_sound or nil,
  close_sound = base_chest and base_chest.close_sound or nil,
  impact_category = base_chest and base_chest.impact_category or "metal",
  resistances = {
    { type = "fire", percent = 85 },
    { type = "impact", percent = 75 }
  },
  circuit_wire_max_distance = 12,
  circuit_connector = base_chest and base_chest.circuit_connector and table.deepcopy(base_chest.circuit_connector) or nil,
  picture = still_picture("er-mass-driver-catcher")
}

-- Items
local launcher_item = {
  type = "item",
  name = "er-mass-driver-launcher",
  icons = gfx.icons("er-mass-driver-launcher", "megacore"),
  subgroup = megacore_subgroup,
  order = "e[er-mass-driver-launcher]",
  place_result = "er-mass-driver-launcher",
  stack_size = 5,
  weight = 1000000
}

local catcher_item = {
  type = "item",
  name = "er-mass-driver-catcher",
  icons = gfx.icons("er-mass-driver-catcher", "megacore"),
  subgroup = megacore_subgroup,
  order = "f[er-mass-driver-catcher]",
  place_result = "er-mass-driver-catcher",
  stack_size = 5,
  weight = 1000000
}

-- Recipes (unlocked by Rank 11 optional tech `er-megacore-mass-driver`)
local launcher_recipe = {
  type = "recipe",
  name = "er-mass-driver-launcher",
  enabled = false,
  energy_required = 20,
  ingredients = {
    item_ing("er-superconducting-wire", 160),
    item_ing("er-titanium-alloy", 100),
    item_ing("er-precision-frame", 120),
    item_ing("processing-unit", 80),
    item_ing("accumulator", 20)
  },
  results = {
    item_ing("er-mass-driver-launcher", 1)
  },
  subgroup = megacore_subgroup,
  order = "e[er-mass-driver-launcher]"
}

local catcher_recipe = {
  type = "recipe",
  name = "er-mass-driver-catcher",
  enabled = false,
  energy_required = 16,
  ingredients = {
    item_ing("steel-plate", 200),
    item_ing("er-precision-frame", 80),
    item_ing("er-bearing", 80),
    item_ing("er-flywheel", 2),
    item_ing("processing-unit", 40)
  },
  results = {
    item_ing("er-mass-driver-catcher", 1)
  },
  subgroup = megacore_subgroup,
  order = "f[er-mass-driver-catcher]"
}

data:extend({
  launcher,
  launcher_power,
  catcher,
  launcher_item,
  catcher_item,
  launcher_recipe,
  catcher_recipe
})
