-- Engineering Revolution / Factorio: Megastructures — Power Domain Prototypes (3 Entities)
-- Entities:
--   1. er-generator (3x3 shaft-driven alternator, primary-output, eta_gen = 0.85)
--   2. er-electric-motor (3x3 industrial electric motor, secondary-input, eta_motor = 0.85, round-trip 0.7225 < 1.0)
--   3. er-electric-heater (2x2 electric resistance heater, eta_heater = 0.92: 3.68 MW heat / 4.00 MW elec, T4 750+ °C)

local gfx = require("prototypes.sounds_and_sprites")
local works = require("prototypes.works")

data:extend({
  -- 1. ER Generator (3x3 demand-driven mechanical shaft -> electric primary-output, 85% eff)
  {
    type = "electric-energy-interface",
    name = "er-generator",
    icons = gfx.icons("er-generator", "power"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-generator" },
    max_health = 350,
    gui_mode = "none",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    energy_source = {
      type = "electric",
      usage_priority = "primary-output",
      buffer_capacity = "8MJ",
      output_flow_limit = "8MW"
    },
    energy_production = "0W",
    energy_usage = "0W",
    pictures = works.picture("er-generator"),
    working_sound = gfx.working_sound("power")
  },

  -- 2. ER Electric Motor (3x3 electric secondary-input -> mechanical shaft drive at 85% eff)
  {
    type = "electric-energy-interface",
    name = "er-electric-motor",
    icons = gfx.icons("er-electric-motor", "power"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-electric-motor" },
    max_health = 350,
    gui_mode = "none",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      buffer_capacity = "5MJ",
      input_flow_limit = "2.5MW"
    },
    energy_production = "0W",
    energy_usage = "0W",
    pictures = works.picture("er-electric-motor"),
    working_sound = gfx.working_sound("power")
  },

  -- 3. ER Electric Heater (2x2 native electric reactor -> HeatBuffer, 3.68 MW heat / 4.00 MW elec = exact 92% eff)
  --    max_temperature = 850 °C supplies T4 (750 °C) metallurgy across heat-pipe gradients while staying below T5 (1100 °C).
  {
    type = "reactor",
    name = "er-electric-heater",
    icons = gfx.icons("er-electric-heater", "power"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.3, result = "er-electric-heater" },
    max_health = 300,
    collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
    selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
    consumption = "3.68MW",
    neighbour_bonus = 0,
    scale_energy_usage = true,
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      drain = "320kW"
    },
    heat_buffer = {
      max_temperature = 850,
      specific_heat = "250kJ",
      max_transfer = "30MW",
      default_temperature = 15,
      minimum_glow_temperature = 350,
      connections = {
        { position = { -0.5, -0.5 }, direction = defines.direction.north },
        { position = {  0.5, -0.5 }, direction = defines.direction.north },
        { position = {  0.5, -0.5 }, direction = defines.direction.east  },
        { position = {  0.5,  0.5 }, direction = defines.direction.east  },
        { position = {  0.5,  0.5 }, direction = defines.direction.south },
        { position = { -0.5,  0.5 }, direction = defines.direction.south },
        { position = { -0.5,  0.5 }, direction = defines.direction.west  },
        { position = { -0.5, -0.5 }, direction = defines.direction.west  }
      }
    },
    picture = works.still("er-electric-heater"),
    working_light_picture = works.burner("er-electric-heater"),
    working_sound = gfx.working_sound("power")
  }
})

-- Standalone fallback items (no-op when prototypes/items.lua loads first)
for i, id in ipairs({
  "er-generator",
  "er-electric-motor",
  "er-electric-heater"
}) do
  if not data.raw.item[id] then
    data:extend({
      {
        type = "item",
        name = id,
        icons = gfx.icons(id, "power"),
        subgroup = "er-power",
        order = string.format("d%02d[%s]", i, id),
        place_result = id,
        stack_size = 50
      }
    })
  end
end
