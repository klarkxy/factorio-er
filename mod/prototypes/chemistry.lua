-- Engineering Revolution: Domain 6 — Reflux Chemistry Prototypes
-- Entities: er-distillation-stage (3x3), er-reflux-condenser (3x3)
-- Note: Placeable type="item" prototypes are defined centrally in mod/prototypes/items.lua.

local gfx = require("prototypes.sounds_and_sprites")
local works = require("prototypes.works")

local FULL_ALLOWED_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

local function make_effect_receiver()
  return {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.98, high = 100 }
  }
end

if not (data.raw["recipe-category"] and data.raw["recipe-category"]["er-biotech"]) then
  data:extend({ { type = "recipe-category", name = "er-biotech" } })
end

data:extend({
  -- ==========================================================================
  -- 1. er-distillation-stage (3x3 assembling-machine, HeatEnergySource 600kW)
  --    2 input fluidboxes (W feed, S reflux/water) + 3 output fluidboxes (N x3)
  --    Fits BOTH vanilla "oil-processing" (2-in/3-out) AND "er-distillation" recipes!
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-distillation-stage",
    icons = gfx.icons("er-distillation-stage", "chemistry"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.4, result = "er-distillation-stage" },
    max_health = 400,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-distillation", "oil-processing" },
    crafting_speed = 1.0,
    energy_usage = "600kW",
    energy_source = {
      type = "heat",
      max_temperature = 1200,
      specific_heat = "200kJ",
      max_transfer = "24MW",
      min_working_temperature = 165,
      default_temperature = 15,
      minimum_glow_temperature = 350,
      connections = {
        { position = { -1, 1 }, direction = defines.direction.south },
        { position = {  1, 1 }, direction = defines.direction.south }
      }
    },
    fluid_boxes = {
      -- Input #1: Crude oil / hydrocarbon feed (West)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -1, 0 } }
        }
      },
      -- Input #2: Reflux vapor or process water (South center — aligns with stacked stage N center)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.south, position = { 0, 1 } }
        }
      },
      -- Output #1: Fraction 1 (North-West)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { -1, -1 } }
        }
      },
      -- Output #2: Fraction 2 / overhead vapor (North-Center)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { 0, -1 } }
        }
      },
      -- Output #3: Fraction 3 (North-East)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { 1, -1 } }
        }
      }
    },
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("chemistry"),
    graphics_set = works.machine("er-distillation-stage", .4)
  },

  -- ==========================================================================
  -- 2. er-reflux-condenser (3x3 assembling-machine, electric 200kW)
  --    2 input fluidboxes (S vapor, W coolant/water) + 2 output fluidboxes (N reflux, E warm coolant/steam)
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-reflux-condenser",
    icons = gfx.icons("er-reflux-condenser", "chemistry"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-reflux-condenser" },
    max_health = 350,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-reflux" },
    crafting_speed = 1.0,
    energy_usage = "200kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 1 }
    },
    fluid_boxes = {
      -- Input #1: Overhead fraction / vapor (South)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.south, position = { 0, 1 } }
        }
      },
      -- Input #2: Water or chilled er-thermal-coolant (West)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -1, 0 } }
        }
      },
      -- Output #1: Condensed er-reflux-vapor (North)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { 0, -1 } }
        }
      },
      -- Output #2: Warmed coolant or steam (East)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.east, position = { 1, 0 } }
        }
      }
    },
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("chemistry"),
    graphics_set = works.machine("er-reflux-condenser", .53)
  },

  -- ==========================================================================
  -- 3. er-bioreactor (3x3 assembling-machine, electric 120kW, -6 pollution/min)
  --    Controlled warm bio-window (25–75°C) yields 2.0x speed + 25% productivity;
  --    >80°C enters deterministic #35 thermal sterilization pause (0 HP damage).
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-bioreactor",
    icons = gfx.icons("er-bioreactor", "chemistry"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-bioreactor" },
    max_health = 350,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-biotech" },
    crafting_speed = 1.0,
    energy_usage = "120kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = -6 }
    },
    fluid_boxes = {
      -- Input #1: Process water / feed fluid (West)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -1, 0 } }
        }
      },
      -- Input #2: Secondary liquid / wastewater (South)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.south, position = { 0, 1 } }
        }
      },
      -- Output #1: Bio-methane / lubricant / remediated water (North)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { 0, -1 } }
        }
      },
      -- Output #2: Secondary fluid output (East)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.east, position = { 1, 0 } }
        }
      }
    },
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("chemistry"),
    graphics_set = {
      animation = {
        layers = {
          {
            filename = "__base__/graphics/entity/chemical-plant/chemical-plant.png",
            priority = "high",
            width = 220,
            height = 292,
            frame_count = 1,
            scale = 0.5,
            shift = { 0.015625, -0.28125 },
            tint = { r = 0.48, g = 0.92, b = 0.56, a = 1.0 }
          },
          {
            filename = "__base__/graphics/entity/chemical-plant/chemical-plant-shadow.png",
            priority = "high",
            width = 312,
            height = 222,
            frame_count = 1,
            scale = 0.5,
            shift = { 0.84375, 0.1875 },
            draw_as_shadow = true
          }
        }
      }
    }
  }
})

-- Guarded fallback items for standalone PR loading (no-op once prototypes/items.lua is present)
local fallback_items = {}
for idx, id in ipairs({ "er-distillation-stage", "er-reflux-condenser" }) do
  if not data.raw.item[id] then
    fallback_items[#fallback_items + 1] = {
      type = "item",
      name = id,
      icons = gfx.icons(id, "chemistry"),
      subgroup = "er-chemistry",
      order = string.format("a-%02d[%s]", idx, id),
      place_result = id,
      stack_size = 50
    }
  end
end
if #fallback_items > 0 then
  data:extend(fallback_items)
end
