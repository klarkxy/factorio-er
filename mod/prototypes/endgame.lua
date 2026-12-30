-- Engineering Revolution: Ground Joint-Run Endgame Prototype
-- Entity (1): er-joint-trial-hub (5x5 assembling-machine, 5 MW, 2 fluid inputs).
-- Note: Placeable item prototype is created in prototypes/items.lua.

local gfx = require("prototypes.sounds_and_sprites")

local STANDARD_FLAGS = { "placeable-neutral", "placeable-player", "player-creation" }

local ALLOWED_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

local function standard_effect_receiver()
  return {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.9999, high = 1000 }
  }
end

if not data.raw.item["er-joint-trial-hub"] then
  data:extend({
    {
      type = "item",
      name = "er-joint-trial-hub",
      icons = gfx.icons("er-joint-trial-hub", "endgame"),
      subgroup = "er-endgame",
      order = "z[er-joint-trial-hub]",
      place_result = "er-joint-trial-hub",
      stack_size = 50
    }
  })
end

data:extend({
  -- Ground Joint-Run Trial Hub (5x5 assembling-machine, 5 MW, accepts steam + er-thermal-coolant)
  {
    type = "assembling-machine",
    name = "er-joint-trial-hub",
    icons = gfx.icons("er-joint-trial-hub", "endgame"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.5, result = "er-joint-trial-hub" },
    max_health = 1000,
    collision_box = { { -2.2, -2.2 }, { 2.2, 2.2 } },
    selection_box = { { -2.5, -2.5 }, { 2.5, 2.5 } },
    crafting_categories = { "er-joint-trial" },
    crafting_speed = 1.0,
    energy_usage = "5MW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 4 }
    },
    fluid_boxes = {
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -2, -1 } }
        }
      },
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.east, position = { 2, -1 } }
        }
      }
    },
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = gfx.crafting_graphics_set("er-joint-trial-hub", 5, 5),
    working_sound = gfx.working_sound("endgame")
  }
})
