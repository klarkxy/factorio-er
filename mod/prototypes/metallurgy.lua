-- Engineering Revolution: Domain 5 — Continuous Metallurgy Prototypes
-- Entities: er-blast-furnace (4x4), er-molten-pool (3x3), er-casting-machine (3x3), er-rolling-mill (3x3)
-- Note: Placeable type="item" prototypes are defined centrally in mod/prototypes/items.lua.

local gfx = require("prototypes.sounds_and_sprites")

local FULL_ALLOWED_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

local function make_effect_receiver()
  return {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.9999, high = 1000 }
  }
end

data:extend({
  -- ==========================================================================
  -- 1. er-blast-furnace (4x4 assembling-machine, HeatEnergySource, airflow-boosted)
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-blast-furnace",
    icons = gfx.icons("er-blast-furnace", "metallurgy"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.5, result = "er-blast-furnace" },
    max_health = 600,
    corpse = "medium-remnants",
    collision_box = { { -1.7, -1.7 }, { 1.7, 1.7 } },
    selection_box = { { -2.0, -2.0 }, { 2.0, 2.0 } },
    crafting_categories = { "er-blast-smelting" },
    crafting_speed = 2.0,
    energy_usage = "1.2MW",
    energy_source = {
      type = "heat",
      max_temperature = 1000,
      specific_heat = "400kJ",
      max_transfer = "200MW",
      min_working_temperature = 450,
      default_temperature = 15,
      minimum_glow_temperature = 350,
      connections = {
        { position = { -0.5,  1.5 }, direction = defines.direction.south },
        { position = {  0.5,  1.5 }, direction = defines.direction.south },
        { position = { -1.5,  0.5 }, direction = defines.direction.west  },
        { position = {  1.5,  0.5 }, direction = defines.direction.east  }
      }
    },
    fluid_boxes = {
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input-output", direction = defines.direction.west, position = { -1.5, -0.5 } },
          { flow_direction = "input-output", direction = defines.direction.east, position = {  1.5, -0.5 } }
        }
      },
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { -0.5, -1.5 } },
          { flow_direction = "output", direction = defines.direction.north, position = {  0.5, -1.5 } }
        }
      }
    },
    fluid_boxes_off_when_no_fluid_recipe = false,
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("metallurgy"),
    graphics_set = gfx.crafting_graphics_set("er-blast-furnace", 4, 4)
  },

  -- ==========================================================================
  -- 2. er-molten-pool (3x3 storage-tank, 25,000 volume, 4-way N/E/S/W ports)
  -- ==========================================================================
  {
    type = "storage-tank",
    name = "er-molten-pool",
    icons = gfx.icons("er-molten-pool", "metallurgy"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.4, result = "er-molten-pool" },
    max_health = 500,
    corpse = "medium-remnants",
    collision_box = { { -1.3, -1.3 }, { 1.3, 1.3 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    window_bounding_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    flow_length_in_ticks = 360,
    two_direction_only = false,
    fluid_box = {
      volume = 25000,
      pipe_connections = {
        { flow_direction = "input-output", direction = defines.direction.north, position = {  0, -1 } },
        { flow_direction = "input-output", direction = defines.direction.east,  position = {  1,  0 } },
        { flow_direction = "input-output", direction = defines.direction.south, position = {  0,  1 } },
        { flow_direction = "input-output", direction = defines.direction.west,  position = { -1,  0 } }
      }
    },
    pictures = {
      picture = gfx.entity_sprite_4way("er-molten-pool", 3, 3)
    },
    working_sound = gfx.working_sound("metallurgy"),
    circuit_wire_max_distance = 9
  },

  -- ==========================================================================
  -- 3. er-casting-machine (3x3 assembling-machine, electric 150kW, pass-through molten bus)
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-casting-machine",
    icons = gfx.icons("er-casting-machine", "metallurgy"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.3, result = "er-casting-machine" },
    max_health = 350,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-casting" },
    crafting_speed = 2.0,
    energy_usage = "150kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 2 }
    },
    fluid_boxes = {
      {
        production_type = "input",
        volume = 500,
        pipe_connections = {
          { flow_direction = "input-output", direction = defines.direction.west, position = { -1, 0 } },
          { flow_direction = "input-output", direction = defines.direction.east, position = {  1, 0 } }
        }
      }
    },
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("metallurgy"),
    graphics_set = gfx.crafting_graphics_set("er-casting-machine", 3, 3)
  },

  -- ==========================================================================
  -- 4. er-rolling-mill (3x3 assembling-machine, void/RPM driven via mechanical shaft W/E)
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-rolling-mill",
    icons = gfx.icons("er-rolling-mill", "metallurgy"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-rolling-mill" },
    max_health = 400,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-rolling" },
    crafting_speed = 1.5,
    energy_usage = "1W",
    energy_source = { type = "void" },
    fluid_boxes = {
      {
        production_type = "input",
        volume = 500,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.north, position = { 0, -1 } }
        }
      }
    },
    fluid_boxes_off_when_no_fluid_recipe = false,
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("mechanical"),
    graphics_set = gfx.crafting_graphics_set("er-rolling-mill", 3, 3)
  }
})

-- Guarded fallback items for standalone PR loading (no-op once prototypes/items.lua is present)
local fallback_items = {}
for idx, id in ipairs({ "er-blast-furnace", "er-molten-pool", "er-casting-machine", "er-rolling-mill" }) do
  if not data.raw.item[id] then
    fallback_items[#fallback_items + 1] = {
      type = "item",
      name = id,
      icons = gfx.icons(id, "metallurgy"),
      subgroup = "er-metallurgy",
      order = string.format("a-%02d[%s]", idx, id),
      place_result = id,
      stack_size = 50
    }
  end
end
if #fallback_items > 0 then
  data:extend(fallback_items)
end
