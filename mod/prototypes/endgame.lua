-- Factorio: Megastructures — Aerospace Launch Complex & Legacy Joint-Trial Migration Prototypes (#38)
-- Active Modular Launch Complex Entities (4):
--   1. er-rocket-assembly-bay     (5x5 assembling-machine, 1.5 MW, 4 module slots, W/E fluid ports)
--   2. er-propellant-umbilical    (3x3 rotatable assembling-machine, 600 kW, 2 module slots, Wx2 in -> N propellant out)
--   3. er-launch-control-station  (3x3 assembling-machine, 500 kW + R/G wire telemetry, arms er-launch-pad within 24 tiles)
--   4. er-launch-pad              (9x9 rocket-silo, modular stages + piped er-conditioned-propellant + payload -> Ground Victory!)
-- Legacy Migration-Safe Prototype (1, hidden):
--   *  er-joint-trial-hub         (5x5 assembling-machine, hidden & retired from victory path; kept for v0.1.0 save safety)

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

local base_asm2 = data.raw["assembling-machine"] and data.raw["assembling-machine"]["assembling-machine-2"]
local base_silo = assert(data.raw["rocket-silo"] and data.raw["rocket-silo"]["rocket-silo"],
  "Missing base rocket-silo prototype")
local base_rocket = assert(data.raw["rocket-silo-rocket"] and data.raw["rocket-silo-rocket"]["rocket-silo-rocket"],
  "Missing base rocket-silo-rocket prototype")

local pad_rocket = table.deepcopy(base_rocket)
pad_rocket.name = "er-launch-pad-rocket"
pad_rocket.rising_speed = 1 / (2.5 * 60)
pad_rocket.engine_starting_speed = 1 / (1.5 * 60)
pad_rocket.flying_speed = 1 / (240 * 60)
pad_rocket.flying_acceleration = 0.05

-- Build 9x9 Modular Heavy Launch Pad from native rocket-silo (preserving animated doors, erector arms & rising rocket)
local launch_pad = table.deepcopy(base_silo)
launch_pad.name = "er-launch-pad"
launch_pad.rocket_entity = "er-launch-pad-rocket"
launch_pad.times_to_blink = 2
launch_pad.light_blinking_speed = 1 / (1.0 * 60)
launch_pad.door_opening_speed = 1 / (1.5 * 60)
launch_pad.icons = gfx.icons("er-launch-pad", "endgame")
launch_pad.icon = nil
launch_pad.icon_size = nil
launch_pad.minable = { mining_time = 1.0, result = "er-launch-pad" }
launch_pad.max_health = 6000
launch_pad.crafting_categories = { "er-rocket-integration" }
launch_pad.fixed_recipe = "er-launch-pad-integration"
launch_pad.rocket_parts_required = 20
launch_pad.crafting_speed = 1.0
launch_pad.module_slots = 4
launch_pad.energy_usage = "1200kW"
launch_pad.active_energy_usage = "4000kW"
launch_pad.allowed_effects = { "consumption", "speed", "productivity", "pollution" }
launch_pad.effect_receiver = {
  uses_local_effects = true,
  uses_module_effects = true,
  uses_beacon_effects = false,
  uses_surface_effects = true
}
launch_pad.fluid_boxes = {
  {
    production_type = "input",
    filter = "er-conditioned-propellant",
    volume = 2000,
    pipe_connections = {
      { flow_direction = "input-output", direction = defines.direction.south, position = {  0, 4 } },
      { flow_direction = "input-output", direction = defines.direction.west,  position = { -4, 0 } },
      { flow_direction = "input-output", direction = defines.direction.east,  position = {  4, 0 } }
    }
  }
}
launch_pad.fluid_boxes_off_when_no_fluid_recipe = false
-- Keep the native shutters and clamp timings clear of the three new service
-- manifolds. The open center leaves the actual vehicle visible through liftoff.
local apron = works.still("er-launch-pad").layers
launch_pad.base_front_sprite = { layers = {launch_pad.base_front_sprite, apron[1]} }
launch_pad.shadow_sprite = { layers = {launch_pad.shadow_sprite, apron[2]} }

data:extend({
  -- 1. Rocket Stage Assembly Bay (5x5, 1.5 MW, 4 module slots, W/E lubricant/hydraulic ports)
  {
    type = "assembling-machine",
    name = "er-rocket-assembly-bay",
    icons = gfx.icons("er-rocket-assembly-bay", "endgame"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.6, result = "er-rocket-assembly-bay" },
    max_health = 1200,
    corpse = "big-remnants",
    dying_explosion = "big-explosion",
    collision_box = { { -2.2, -2.2 }, { 2.2, 2.2 } },
    selection_box = { { -2.5, -2.5 }, { 2.5, 2.5 } },
    crafting_categories = { "er-rocket-assembly" },
    crafting_speed = 1.0,
    module_slots = 4,
    energy_usage = "1500kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 6 }
    },
    fluid_boxes = {
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input-output", direction = defines.direction.west, position = { -2, 0 } },
          { flow_direction = "input-output", direction = defines.direction.east, position = {  2, 0 } }
        }
      }
    },
    fluid_boxes_off_when_no_fluid_recipe = true,
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = works.machine("er-rocket-assembly-bay", .31),
    working_sound = gfx.working_sound("endgame")
  },

  -- 2. Propellant Umbilical Tower (3x3 rotatable, 600 kW, 2 module slots, Wx2 inputs -> N conditioned propellant)
  {
    type = "assembling-machine",
    name = "er-propellant-umbilical",
    icons = gfx.icons("er-propellant-umbilical", "endgame"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.4, result = "er-propellant-umbilical" },
    max_health = 650,
    corpse = "medium-remnants",
    dying_explosion = "medium-explosion",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-propellant-conditioning" },
    crafting_speed = 1.0,
    module_slots = 2,
    energy_usage = "600kW",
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
          { flow_direction = "input", direction = defines.direction.west, position = { -1, -1 } }
        }
      },
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -1,  1 } }
        }
      },
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { 0, -1 } }
        }
      },
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.east, position = { 1,  0 } }
        }
      }
    },
    fluid_boxes_off_when_no_fluid_recipe = true,
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = works.machine("er-propellant-umbilical", .53),
    working_sound = gfx.working_sound("cryogenics")
  },

  -- Radar power is independent of whether a telemetry recipe is selected.
  works.rotor("er-launch-control-station", "er-range-dish"),
  {
    type = "assembling-machine",
    name = "er-launch-control-station",
    icons = gfx.icons("er-launch-control-station", "endgame"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.4, result = "er-launch-control-station" },
    max_health = 800,
    corpse = "medium-remnants",
    dying_explosion = "medium-explosion",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-launch-telemetry" },
    crafting_speed = 1.0,
    module_slots = 2,
    energy_usage = "500kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 1 }
    },
    circuit_wire_max_distance = (base_asm2 and base_asm2.circuit_wire_max_distance) or 9,
    circuit_connector = base_asm2 and table.deepcopy(base_asm2.circuit_connector) or nil,
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = { animation=works.picture("er-launch-control-station") },
    working_sound = gfx.working_sound("endgame")
  },

  -- 4. Modular Heavy Launch Pad (9x9 rocket-silo) + Heavy-Lift Rocket Vehicle
  pad_rocket,
  launch_pad,

  -- Legacy v0.1.0 Ground Joint-Run Trial Hub (kept hidden for save-copy migration & scenario compatibility)
  {
    type = "assembling-machine",
    name = "er-joint-trial-hub",
    icons = gfx.icons("er-joint-trial-hub", "endgame"),
    flags = STANDARD_FLAGS,
    hidden = true,
    hidden_in_factoriopedia = true,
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
