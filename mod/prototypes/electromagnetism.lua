-- Engineering Revolution: Domain 9 — Electromagnetism Prototypes
-- Entities (4): er-magnet-pole, er-superconducting-coil,
--   er-magnetic-sorter, er-induction-heater.
-- Note: Placeable item prototypes are created in prototypes/items.lua.

local gfx = require("prototypes.sounds_and_sprites")
local works = require("prototypes.works")

local STANDARD_FLAGS = { "placeable-neutral", "placeable-player", "player-creation" }

local ALLOWED_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

local function standard_effect_receiver()
  return {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.98, high = 100 }
  }
end

if not data.raw["recipe-category"]["er-cryo-cooling"] then
  data:extend({
    { type = "recipe-category", name = "er-cryo-cooling" }
  })
end

local function ensure_fallback_item(id)
  if not data.raw.item[id] then
    data:extend({
      {
        type = "item",
        name = id,
        icons = gfx.icons(id, "electromagnetism"),
        subgroup = "er-electromagnetism",
        order = "z[" .. id .. "]",
        place_result = id,
        stack_size = 50
      }
    })
  end
end

for _, id in ipairs({
  "er-magnet-pole",
  "er-superconducting-coil",
  "er-magnetic-sorter",
  "er-induction-heater"
}) do
  ensure_fallback_item(id)
end

data:extend({
  -- 1. Magnet Pole (2x2 EEI, 500 kW -> 3.0 Tesla over radius 5 tiles / 11x11)
  {
    type = "electric-energy-interface",
    name = "er-magnet-pole",
    icons = gfx.icons("er-magnet-pole", "electromagnetism"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.25, result = "er-magnet-pole" },
    max_health = 300,
    collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
    selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      buffer_capacity = "1MJ",
      input_flow_limit = "1MW",
      output_flow_limit = "0W"
    },
    energy_usage = "500kW",
    energy_production = "0W",
    gui_mode = "none",
    picture = works.still("er-magnet-pole")
  },

  -- 2. Superconducting Coil (2x2 assembling-machine, 100 kW + chilled coolant -> 10.0 Tesla over radius 7 / 15x15)
  {
    type = "assembling-machine",
    name = "er-superconducting-coil",
    icons = gfx.icons("er-superconducting-coil", "electromagnetism"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.3, result = "er-superconducting-coil" },
    max_health = 350,
    collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
    selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
    crafting_categories = { "er-cryo-cooling" },
    crafting_speed = 1.0,
    energy_usage = "100kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input"
    },
    fluid_boxes = {
      {
        production_type = "input",
        volume = 200,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -0.5, 0.5 } }
        }
      },
      {
        production_type = "output",
        volume = 200,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.east, position = { 0.5, 0.5 } }
        }
      }
    },
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = gfx.crafting_graphics_set("er-superconducting-coil", 2, 2),
    working_sound = gfx.working_sound("electromagnetism")
  },

  -- 3. Magnetic Sorter (3x3 assembling-machine, 200 kW, requires >= 2.0 T, +30% prod at >= 8.0 T)
  {
    type = "assembling-machine",
    name = "er-magnetic-sorter",
    icons = gfx.icons("er-magnetic-sorter", "electromagnetism"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.3, result = "er-magnetic-sorter" },
    max_health = 350,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-magnetic-sorting" },
    crafting_speed = 1.0,
    module_slots = 2,
    energy_usage = "200kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 2 }
    },
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = works.machine("er-magnetic-sorter", .53),
    working_sound = gfx.working_sound("electromagnetism")
  },

  -- 4. Induction Heater (3x3 furnace, 400 kW, requires >= 2.0 T, speed = 1.0 + 0.5 * field)
  {
    type = "furnace",
    name = "er-induction-heater",
    icons = gfx.icons("er-induction-heater", "electromagnetism"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.3, result = "er-induction-heater" },
    max_health = 380,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "smelting", "er-central-smelting", "er-induction-smelting" },
    crafting_speed = 2.5,
    module_slots = 2,
    source_inventory_size = 1,
    result_inventory_size = 2,
    energy_usage = "400kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 1 }
    },
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = gfx.crafting_graphics_set("er-induction-heater", 3, 3),
    working_sound = gfx.working_sound("electromagnetism")
  }
})
