-- Engineering Revolution: Thermal Domain Prototypes (6 Entities)
-- Entities: er-combustion-chamber, er-heat-pipe, er-central-smelter,
--           er-heat-boiler, er-thermal-accumulator, er-waste-heat-recoverer

local gfx = require("prototypes.sounds_and_sprites")

local FULL_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

local function make_effect_receiver()
  return {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.9999, high = 1000 }
  }
end

local function tint_sprite_tree(node, tint)
  if type(node) ~= "table" then return end
  if node.filename then
    node.tint = tint
  end
  for _, v in pairs(node) do
    if type(v) == "table" then
      tint_sprite_tree(v, tint)
    end
  end
end

local HEAT_PIPE_SPRITE_KEYS = {
  "single",
  "straight_vertical",
  "straight_horizontal",
  "corner_right_down",
  "corner_left_down",
  "corner_right_up",
  "corner_left_up",
  "t_up",
  "t_right",
  "t_down",
  "t_left",
  "ending_up",
  "ending_down",
  "ending_right",
  "ending_left",
  "cross"
}

local function make_uniform_heat_pipe_sprites(sprite, glow_sprite)
  local conn = {}
  local glow = {}
  for _, key in ipairs(HEAT_PIPE_SPRITE_KEYS) do
    conn[key] = table.deepcopy(sprite)
    glow[key] = table.deepcopy(glow_sprite)
  end
  return conn, glow
end

-- 1. ER Heat Pipe (1x1 heat-pipe, copper-tinted 16-way connections, 100kJ specific_heat)
local er_heat_pipe = table.deepcopy(data.raw["heat-pipe"]["heat-pipe"])
er_heat_pipe.name = "er-heat-pipe"
er_heat_pipe.icons = gfx.icons("er-heat-pipe", "thermal")
er_heat_pipe.icon = nil
er_heat_pipe.icon_size = nil
er_heat_pipe.minable = { mining_time = 0.1, result = "er-heat-pipe" }
er_heat_pipe.fast_replaceable_group = "heat-pipe"
er_heat_pipe.next_upgrade = nil
er_heat_pipe.heat_buffer = {
  max_temperature = 1000,
  specific_heat = "100kJ",
  max_transfer = "200MW",
  default_temperature = 15,
  minimum_glow_temperature = 350,
  connections = {
    { position = { 0, 0 }, direction = defines.direction.north },
    { position = { 0, 0 }, direction = defines.direction.east  },
    { position = { 0, 0 }, direction = defines.direction.south },
    { position = { 0, 0 }, direction = defines.direction.west  }
  }
}
tint_sprite_tree(er_heat_pipe.connection_sprites, { r = 1.0, g = 0.72, b = 0.45, a = 1.0 })

-- 2. ER Thermal Accumulator (3x3 heat-pipe with 5MJ/C thermal storage)
local accum_sprite = gfx.entity_sprite("er-thermal-accumulator", 3, 3)
local accum_glow = gfx.entity_sprite("er-thermal-accumulator", 3, 3, {
  tint = { r = 1.0, g = 0.55, b = 0.2, a = 0.65 },
  no_shadow = true
})
local accum_conn_sprites, accum_glow_sprites = make_uniform_heat_pipe_sprites(accum_sprite, accum_glow)

local er_thermal_accumulator = {
  type = "heat-pipe",
  name = "er-thermal-accumulator",
  icons = gfx.icons("er-thermal-accumulator", "thermal"),
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 0.4, result = "er-thermal-accumulator" },
  max_health = 500,
  collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
  selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
  heating_radius = 1,
  heat_buffer = {
    max_temperature = 1000,
    specific_heat = "5MJ",
    max_transfer = "400MW",
    default_temperature = 15,
    minimum_glow_temperature = 350,
    connections = {
      { position = {  0, -1 }, direction = defines.direction.north },
      { position = {  1,  0 }, direction = defines.direction.east  },
      { position = {  0,  1 }, direction = defines.direction.south },
      { position = { -1,  0 }, direction = defines.direction.west  }
    }
  },
  connection_sprites = accum_conn_sprites,
  heat_glow_sprites = accum_glow_sprites
}

-- 3. ER Combustion Chamber (3x3 chemical burner reactor, 4MW base, airflow-boostable)
local er_combustion_chamber = {
  type = "reactor",
  name = "er-combustion-chamber",
  icons = gfx.icons("er-combustion-chamber", "thermal"),
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 0.4, result = "er-combustion-chamber" },
  max_health = 400,
  collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
  selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
  consumption = "4MW",
  neighbour_bonus = 0,
  scale_energy_usage = true,
  energy_source = {
    type = "burner",
    fuel_categories = { "chemical" },
    effectivity = 1.0,
    fuel_inventory_size = 2,
    emissions_per_minute = { pollution = 15 }
  },
  heat_buffer = {
    max_temperature = 1000,
    specific_heat = "250kJ",
    max_transfer = "200MW",
    default_temperature = 15,
    minimum_glow_temperature = 350,
    connections = {
      { position = {  0, -1 }, direction = defines.direction.north },
      { position = {  1,  0 }, direction = defines.direction.east  },
      { position = {  0,  1 }, direction = defines.direction.south },
      { position = { -1,  0 }, direction = defines.direction.west  }
    }
  },
  picture = gfx.entity_sprite("er-combustion-chamber", 3, 3),
  working_sound = gfx.working_sound("thermal")
}

-- 4. ER Central Smelter (3x3 HeatEnergySource furnace + local_effect)
local er_central_smelter = {
  type = "furnace",
  name = "er-central-smelter",
  icons = gfx.icons("er-central-smelter", "thermal"),
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 0.3, result = "er-central-smelter" },
  max_health = 350,
  collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
  selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
  crafting_categories = { "smelting", "er-central-smelting" },
  crafting_speed = 2.0,
  source_inventory_size = 1,
  result_inventory_size = 1,
  module_slots = 2,
  energy_usage = "180kW",
  energy_source = {
    type = "heat",
    max_temperature = 1000,
    specific_heat = "100kJ",
    max_transfer = "100MW",
    min_working_temperature = 150,
    default_temperature = 15,
    minimum_glow_temperature = 350,
    connections = {
      { position = {  0, -1 }, direction = defines.direction.north },
      { position = {  1,  0 }, direction = defines.direction.east  },
      { position = {  0,  1 }, direction = defines.direction.south },
      { position = { -1,  0 }, direction = defines.direction.west  }
    }
  },
  allowed_effects = FULL_EFFECTS,
  effect_receiver = make_effect_receiver(),
  graphics_set = gfx.crafting_graphics_set("er-central-smelter", 3, 3),
  working_sound = gfx.working_sound("thermal")
}

-- 5. ER Heat Boiler (3x2 HeatEnergySource boiler -> 165C steam)
local er_heat_boiler = {
  type = "boiler",
  name = "er-heat-boiler",
  icons = gfx.icons("er-heat-boiler", "thermal"),
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 0.2, result = "er-heat-boiler" },
  max_health = 250,
  mode = "output-to-separate-pipe",
  collision_box = { { -1.29, -0.79 }, { 1.29, 0.79 } },
  selection_box = { { -1.5, -1.0 }, { 1.5, 1.0 } },
  target_temperature = 165,
  energy_consumption = "3.6MW",
  burning_cooldown = 20,
  fluid_box = {
    volume = 200,
    production_type = "input",
    filter = "water",
    pipe_connections = {
      { flow_direction = "input-output", direction = defines.direction.west, position = { -1, 0.5 } },
      { flow_direction = "input-output", direction = defines.direction.east, position = {  1, 0.5 } }
    }
  },
  output_fluid_box = {
    volume = 200,
    production_type = "output",
    filter = "steam",
    pipe_connections = {
      { flow_direction = "output", direction = defines.direction.north, position = { 0, -0.5 } }
    }
  },
  energy_source = {
    type = "heat",
    max_temperature = 1000,
    specific_heat = "100kJ",
    max_transfer = "200MW",
    min_working_temperature = 165,
    default_temperature = 15,
    minimum_glow_temperature = 350,
    connections = {
      { position = { 0, 0.5 }, direction = defines.direction.south }
    }
  },
  pictures = gfx.boiler_pictures("er-heat-boiler", 3, 2),
  working_sound = gfx.working_sound("thermal")
}

-- 6. ER Waste Heat Recoverer (2x2 heat-interface, passive buffer filled by thermal.lua <= 35%, capped 450C)
local er_waste_heat_recoverer = {
  type = "heat-interface",
  name = "er-waste-heat-recoverer",
  icons = gfx.icons("er-waste-heat-recoverer", "thermal"),
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 0.25, result = "er-waste-heat-recoverer" },
  max_health = 300,
  gui_mode = "none",
  collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
  selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
  heat_buffer = {
    max_temperature = 600,
    specific_heat = "100kJ",
    max_transfer = "100MW",
    default_temperature = 15,
    minimum_glow_temperature = 300,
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
  picture = gfx.entity_sprite("er-waste-heat-recoverer", 2, 2)
}

data:extend({
  er_heat_pipe,
  er_thermal_accumulator,
  er_combustion_chamber,
  er_central_smelter,
  er_heat_boiler,
  er_waste_heat_recoverer
})

-- Standalone fallback items (no-op when prototypes/items.lua loads first)
for i, id in ipairs({
  "er-combustion-chamber",
  "er-heat-pipe",
  "er-central-smelter",
  "er-heat-boiler",
  "er-thermal-accumulator",
  "er-waste-heat-recoverer"
}) do
  if not data.raw.item[id] then
    data:extend({
      {
        type = "item",
        name = id,
        icons = gfx.icons(id, "thermal"),
        subgroup = "er-thermal",
        order = string.format("a%02d[%s]", i, id),
        place_result = id,
        stack_size = 50
      }
    })
  end
end
