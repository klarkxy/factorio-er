-- Engineering Revolution / Factorio: Megastructures — Thermal Domain Prototypes
-- 100% Native C++ HeatBuffer (max_temperature = 1200 °C, zero Lua ambient cooling simulation).
-- Canonical 5 Temperature Tiers: 90 °C (T1) / 165 °C (T2) / 350 °C (T3) / 750 °C (T4) / 1100 °C (T5).
-- Entities:
--   1. er-firebox (2x2 starter burner reactor, max_temp = 450 °C, 450 kW, porous airflow boost)
--   2. er-combustion-chamber (3x3 forced-draft reactor, max_temp = 850 °C, 4.5 MW, porous airflow boost)
--   3. er-heat-pipe (1x1 industrial copper heat pipe, max_temp = 1200 °C, tuned for series vs parallel routing)
--   4. er-underground-heat-pipe (1x1 rotatable underground heat pipe, cardinal span <= 4, 8% transfer loss)
--   5. er-heat-boiler (3x2 heat-pipe steam boiler, min_temp = 165 °C -> 165 °C steam)
--   6. er-thermal-accumulator (3x3 thermal storage block, 5 MJ/°C, max_temp = 1200 °C)
--   7. er-waste-heat-recoverer (2x2 economizer, max_temp = 350 °C, <= 35% adjacent furnace recovery)
--   8. er-geothermal-well (3x3 geothermal heat well on er-geothermal-vent -> 380 °C output)
--   9. er-basic-smelter (2x2 basic heat smelter, min_temp = 350 °C)
--  10. er-central-smelter (3x3 industrial alloy smelter, min_temp = 350 °C / 750 °C T4 high-temp tier)

local gfx = require("prototypes.sounds_and_sprites")
local works = require("prototypes.works")
local ratings = require("shared.thermal_ratings")

local FULL_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

local function make_effect_receiver()
  return {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.98, high = 100 }
  }
end

local function tint_sprite_tree(node, tint)
  if type(node) ~= "table" then return end
  if node.filename or node.filenames or node.stripes then
    if not node.draw_as_shadow and not node.draw_as_glow then
      node.tint = tint
    end
  end
  for _, v in pairs(node) do
    if type(v) == "table" then
      tint_sprite_tree(v, tint)
    end
  end
end

local function marked_icon(base_icon, badge_id, domain)
  local mark = table.deepcopy(gfx.icons(badge_id, domain)[1])
  mark.scale = 0.28
  mark.shift = { 8, 8 }
  return {
    { icon = base_icon, icon_size = 64 },
    mark
  }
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

local PERIMETER_2X2_HEAT_CONNECTIONS = {
  { position = { -0.5, -0.5 }, direction = defines.direction.north },
  { position = {  0.5, -0.5 }, direction = defines.direction.north },
  { position = {  0.5, -0.5 }, direction = defines.direction.east  },
  { position = {  0.5,  0.5 }, direction = defines.direction.east  },
  { position = {  0.5,  0.5 }, direction = defines.direction.south },
  { position = { -0.5,  0.5 }, direction = defines.direction.south },
  { position = { -0.5,  0.5 }, direction = defines.direction.west  },
  { position = { -0.5, -0.5 }, direction = defines.direction.west  }
}

local MIDPOINT_3X3_HEAT_CONNECTIONS = {
  { position = {  0, -1 }, direction = defines.direction.north },
  { position = {  1,  0 }, direction = defines.direction.east  },
  { position = {  0,  1 }, direction = defines.direction.south },
  { position = { -1,  0 }, direction = defines.direction.west  }
}

-- ============================================================================
-- 1. ER Firebox (2x2 starter burner reactor, max_temp = 450 °C, 450 kW)
-- ============================================================================
local er_firebox_icons = gfx.icons("er-firebox", "thermal")
local er_firebox = {
  type = "reactor",
  name = "er-firebox",
  icons = er_firebox_icons,
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 0.25, result = "er-firebox" },
  max_health = 260,
  corpse = "stone-furnace-remnants",
  dying_explosion = "stone-furnace-explosion",
  collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
  selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
  consumption = ratings.firebox_w .. "W",
  neighbour_bonus = 0,
  scale_energy_usage = true,
  energy_source = {
    type = "burner",
    fuel_categories = { "chemical" },
    effectivity = 1.0,
    fuel_inventory_size = 2,
    emissions_per_minute = { pollution = 8 }
  },
  heat_buffer = {
    max_temperature = 450,
    specific_heat = ratings.firebox_j_per_c .. "J",
    max_transfer = "36MW",
    default_temperature = 15,
    minimum_glow_temperature = 280,
    connections = table.deepcopy(PERIMETER_2X2_HEAT_CONNECTIONS)
  },
  picture = works.still("er-firebox"),
  working_light_picture = works.burner("er-firebox"),
  working_sound = gfx.working_sound("thermal")
}

-- ============================================================================
-- 2. ER Combustion Chamber (3x3 forced-draft burner reactor, max_temp = 850 °C, 4.5 MW)
-- ============================================================================
local er_combustion_chamber = {
  type = "reactor",
  name = "er-combustion-chamber",
  icons = gfx.icons("er-combustion-chamber", "thermal"),
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 0.4, result = "er-combustion-chamber" },
  max_health = 450,
  collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
  selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
  consumption = ratings.chamber_w .. "W",
  neighbour_bonus = 0,
  scale_energy_usage = true,
  energy_source = {
    type = "burner",
    fuel_categories = { "chemical" },
    effectivity = 1.0,
    fuel_inventory_size = 2,
    emissions_per_minute = { pollution = 16 }
  },
  heat_buffer = {
    max_temperature = 850,
    specific_heat = ratings.chamber_j_per_c .. "J",
    max_transfer = "100MW",
    default_temperature = 15,
    minimum_glow_temperature = 350,
    connections = table.deepcopy(MIDPOINT_3X3_HEAT_CONNECTIONS)
  },
  picture = works.still("er-combustion-chamber"),
  working_light_picture = works.burner("er-combustion-chamber"),
  working_sound = gfx.working_sound("thermal")
}

-- ============================================================================
-- 3. ER Heat Pipe (1x1 copper heat-pipe, max_temp = 1200 °C, tuned gradient & inertia)
-- ============================================================================
local er_heat_pipe = table.deepcopy(data.raw["heat-pipe"]["heat-pipe"])
er_heat_pipe.name = "er-heat-pipe"
er_heat_pipe.icons = gfx.icons("er-heat-pipe", "thermal")
er_heat_pipe.icon = nil
er_heat_pipe.icon_size = nil
er_heat_pipe.minable = { mining_time = 0.1, result = "er-heat-pipe" }
er_heat_pipe.fast_replaceable_group = "heat-pipe"
er_heat_pipe.next_upgrade = nil
er_heat_pipe.heat_buffer = {
  max_temperature = 1200,
  specific_heat = ratings.pipe_j_per_c .. "J",
  max_transfer = "24MW",
  min_temperature_gradient = 2.5,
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

-- ============================================================================
-- 4. ER Underground Heat Pipe (1x1 rotatable cardinal coupler, span <= 4, 8% transfer loss)
--    Uses 4-way rotatable assembling-machine + HeatEnergySource (North surface port, South underground drop).
-- ============================================================================
local ug_icons = gfx.icons("er-underground-heat-pipe", "thermal")
local ug_anim_4way = works.picture("er-underground-heat-pipe")

local er_underground_heat_pipe = {
  type = "assembling-machine",
  name = "er-underground-heat-pipe",
  icons = ug_icons,
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 0.15, result = "er-underground-heat-pipe" },
  max_health = 180,
  corpse = "pipe-to-ground-remnants",
  dying_explosion = "pipe-to-ground-explosion",
  collision_box = { { -0.35, -0.35 }, { 0.35, 0.35 } },
  selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
  crafting_categories = { "er-underground-heat-passive" },
  crafting_speed = 1.0,
  energy_usage = "1W",
  show_recipe_icon = false,
  show_recipe_icon_on_map = false,
  draw_entity_info_icon_background = false,
  energy_source = {
    type = "heat",
    max_temperature = 1200,
    specific_heat = "500kJ",
    max_transfer = "24MW",
    min_working_temperature = 15,
    min_temperature_gradient = 1.5,
    default_temperature = 15,
    minimum_glow_temperature = 350,
    connections = {
      { position = { 0, 0 }, direction = defines.direction.north }
    }
  },
  graphics_set = {
    animation = ug_anim_4way
  }
}

-- ============================================================================
-- 5. ER Heat Boiler (3x2 HeatEnergySource boiler, min_temp = 165 °C -> 165 °C steam)
-- ============================================================================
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
    max_temperature = 1200,
    specific_heat = "20kJ",
    max_transfer = "60MW",
    min_working_temperature = 165,
    default_temperature = 15,
    minimum_glow_temperature = 350,
    connections = {
      { position = { 0, 0.5 }, direction = defines.direction.south }
    }
  },
  pictures = works.boiler("er-heat-boiler"),
  working_sound = gfx.working_sound("thermal")
}

-- ============================================================================
-- 6. ER Thermal Accumulator (3x3 5 MJ/°C thermal storage block, max_temp = 1200 °C)
-- ============================================================================
local accum_sprite = works.still("er-thermal-accumulator")
local accum_glow = works.still("er-thermal-accumulator", {r=1,g=.4,b=.13,a=.65}).layers[1]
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
    max_temperature = 1200,
    specific_heat = "5MJ",
    max_transfer = "200MW",
    default_temperature = 15,
    minimum_glow_temperature = 350,
    connections = table.deepcopy(MIDPOINT_3X3_HEAT_CONNECTIONS)
  },
  connection_sprites = accum_conn_sprites,
  heat_glow_sprites = accum_glow_sprites
}

-- ============================================================================
-- 7. ER Waste Heat Recoverer (2x2 heat-interface, <= 35% capture, capped strictly at 350 °C)
-- ============================================================================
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
    max_temperature = 350,
    specific_heat = "150kJ",
    max_transfer = "18MW",
    default_temperature = 15,
    minimum_glow_temperature = 250,
    connections = table.deepcopy(PERIMETER_2X2_HEAT_CONNECTIONS)
  },
  picture = works.still("er-waste-heat-recoverer")
}

-- ============================================================================
-- 8. ER Geothermal Vent (finite resource) & ER Geothermal Well (3x3 380 °C T3 output)
-- ============================================================================
local er_geothermal_vent = table.deepcopy(data.raw["resource"]["crude-oil"])
er_geothermal_vent.name = "er-geothermal-vent"
er_geothermal_vent.category = "er-geothermal"
er_geothermal_vent.infinite = false
er_geothermal_vent.minimum = nil
er_geothermal_vent.normal = nil
er_geothermal_vent.infinite_depletion_amount = nil
er_geothermal_vent.autoplace = nil
er_geothermal_vent.factoriopedia_simulation = nil
er_geothermal_vent.icons = marked_icon("__base__/graphics/icons/fluid/steam.png", "er-heat-pipe", "thermal")
er_geothermal_vent.icon = nil
er_geothermal_vent.icon_size = nil
er_geothermal_vent.map_color = { r = 1.0, g = 0.46, b = 0.12 }
er_geothermal_vent.minable = { mining_time = 1000000, results = {} }
tint_sprite_tree(er_geothermal_vent.stages, { r = 1.0, g = 0.52, b = 0.18, a = 0.95 })
if er_geothermal_vent.stateless_visualisation then
  tint_sprite_tree(er_geothermal_vent.stateless_visualisation, { r = 1.0, g = 0.72, b = 0.45, a = 0.55 })
end

local geo_well_icons = marked_icon("__base__/graphics/icons/pumpjack.png", "er-heat-pipe", "thermal")
local er_geothermal_well = table.deepcopy(data.raw["mining-drill"]["pumpjack"])
er_geothermal_well.name = "er-geothermal-well"
er_geothermal_well.icons = geo_well_icons
er_geothermal_well.icon = nil
er_geothermal_well.icon_size = nil
er_geothermal_well.minable = { mining_time = 0.5, result = "er-geothermal-well" }
er_geothermal_well.fast_replaceable_group = nil
er_geothermal_well.next_upgrade = nil
er_geothermal_well.factoriopedia_simulation = nil
er_geothermal_well.resource_categories = { "er-geothermal" }
er_geothermal_well.output_fluid_box = nil
er_geothermal_well.vector_to_place_result = { 0, 0 }
er_geothermal_well.resource_searching_radius = 1.49
er_geothermal_well.module_slots = 0
er_geothermal_well.max_health = 400
er_geothermal_well.energy_usage = "1kW"
er_geothermal_well.mining_speed = 0.001
er_geothermal_well.energy_source = {
  type = "heat",
  max_temperature = 1200,
  specific_heat = "250kJ",
  max_transfer = "24MW",
  min_working_temperature = 15,
  default_temperature = 15,
  minimum_glow_temperature = 300,
  connections = table.deepcopy(MIDPOINT_3X3_HEAT_CONNECTIONS)
}
tint_sprite_tree(er_geothermal_well.graphics_set, { r = 1.0, g = 0.76, b = 0.52, a = 1.0 })
tint_sprite_tree(er_geothermal_well.graphics_set_flipped, { r = 1.0, g = 0.76, b = 0.52, a = 1.0 })

-- ============================================================================
-- 9. ER Basic Smelter (2x2 basic heat smelter, min_temp = 350 °C)
-- ============================================================================
local basic_smelter_icons = gfx.icons("er-basic-smelter", "thermal")
local basic_smelter_gfx = works.machine("er-basic-smelter", .25)

local er_basic_smelter = {
  type = "furnace",
  name = "er-basic-smelter",
  icons = basic_smelter_icons,
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 0.25, result = "er-basic-smelter" },
  max_health = 280,
  corpse = "steel-furnace-remnants",
  dying_explosion = "steel-furnace-explosion",
  collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
  selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
  crafting_categories = { "smelting" },
  crafting_speed = ratings.basic.speed,
  source_inventory_size = 1,
  result_inventory_size = 1,
  module_slots = 0,
  energy_usage = ratings.basic.watts .. "W",
  energy_source = {
    type = "heat",
    max_temperature = 1200,
    specific_heat = ratings.basic.j_per_c .. "J",
    max_transfer = "24MW",
    min_working_temperature = 350,
    min_temperature_gradient = 2.0,
    default_temperature = 15,
    minimum_glow_temperature = 350,
    emissions_per_minute = { pollution = 0.4 },
    connections = table.deepcopy(PERIMETER_2X2_HEAT_CONNECTIONS)
  },
  allowed_effects = FULL_EFFECTS,
  effect_receiver = make_effect_receiver(),
  graphics_set = basic_smelter_gfx,
  working_sound = gfx.working_sound("thermal")
}

-- ============================================================================
-- 10. ER Central Smelter (3x3 industrial alloy smelter, 350 °C base / 750 °C T4 steel & alloys)
-- ============================================================================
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
  crafting_speed = ratings.central.speed,
  source_inventory_size = 1,
  result_inventory_size = 1,
  module_slots = 2,
  energy_usage = ratings.central.watts .. "W",
  energy_source = {
    type = "heat",
    max_temperature = 1200,
    specific_heat = ratings.central.j_per_c .. "J",
    max_transfer = "36MW",
    min_working_temperature = 350,
    min_temperature_gradient = 2.0,
    default_temperature = 15,
    minimum_glow_temperature = 350,
    connections = table.deepcopy(MIDPOINT_3X3_HEAT_CONNECTIONS)
  },
  allowed_effects = FULL_EFFECTS,
  effect_receiver = make_effect_receiver(),
  graphics_set = works.machine("er-central-smelter", .22),
  working_sound = gfx.working_sound("thermal")
}

  -- ==========================================================================
  -- 11. ER Industrial Fission Reactor (5x5 nuclear reactor, 40 MW base, +100% neighbor bonus)
  --     Zero destructive meltdown: over-temperature triggers #35 deterministic SCRAM pause!
  -- ==========================================================================
local er_fission_reactor = table.deepcopy(data.raw.reactor["nuclear-reactor"])
er_fission_reactor.name = "er-fission-reactor"
er_fission_reactor.icons = gfx.icons("er-fission-reactor", "thermal")
er_fission_reactor.icon = nil
er_fission_reactor.icon_size = nil
er_fission_reactor.minable = { mining_time = 0.8, result = "er-fission-reactor" }
er_fission_reactor.max_health = 800
er_fission_reactor.consumption = "40MW"
er_fission_reactor.neighbour_bonus = 1.0
er_fission_reactor.scale_energy_usage = false
er_fission_reactor.meltdown_action = nil
er_fission_reactor.factoriopedia_simulation = nil
er_fission_reactor.fast_replaceable_group = nil
er_fission_reactor.next_upgrade = nil
er_fission_reactor.energy_source = {
  type = "burner",
  fuel_categories = { "nuclear" },
  effectivity = 1.0,
  fuel_inventory_size = 1,
  burnt_inventory_size = 1,
  emissions_per_minute = { pollution = 0 }
}
er_fission_reactor.heat_buffer = {
  max_temperature = 1000,
  specific_heat = "10MJ",
  max_transfer = "10GW",
  default_temperature = 15,
  minimum_glow_temperature = 350,
  connections = {
    { position = { -2, -2 }, direction = defines.direction.north },
    { position = {  0, -2 }, direction = defines.direction.north },
    { position = {  2, -2 }, direction = defines.direction.north },
    { position = {  2, -2 }, direction = defines.direction.east  },
    { position = {  2,  0 }, direction = defines.direction.east  },
    { position = {  2,  2 }, direction = defines.direction.east  },
    { position = {  2,  2 }, direction = defines.direction.south },
    { position = {  0,  2 }, direction = defines.direction.south },
    { position = { -2,  2 }, direction = defines.direction.south },
    { position = { -2,  2 }, direction = defines.direction.west  },
    { position = { -2,  0 }, direction = defines.direction.west  },
    { position = { -2, -2 }, direction = defines.direction.west  }
  }
}
er_fission_reactor.lower_layer_picture = nil
er_fission_reactor.heat_lower_layer_picture = nil
er_fission_reactor.connection_patches_connected = nil
er_fission_reactor.connection_patches_disconnected = nil
er_fission_reactor.heat_connection_patches_connected = nil
er_fission_reactor.heat_connection_patches_disconnected = nil
er_fission_reactor.picture = works.still("er-fission-reactor")
er_fission_reactor.working_light_picture = works.burner("er-fission-reactor")

data:extend({
  er_firebox,
  er_combustion_chamber,
  er_heat_pipe,
  er_underground_heat_pipe,
  er_heat_boiler,
  er_thermal_accumulator,
  er_waste_heat_recoverer,
  er_geothermal_well,
  er_basic_smelter,
  er_central_smelter,
  er_fission_reactor
})

if not (data.raw.resource and data.raw.resource["er-geothermal-vent"]) then
  data:extend({ er_geothermal_vent })
end
local gv_proto = data.raw.resource and data.raw.resource["er-geothermal-vent"]
if gv_proto and gv_proto.minable then
  gv_proto.minable.mining_time = 1000000
end

-- Standalone fallback items (no-op when prototypes/items.lua loads first)
local fallback_defs = {
  { id = "er-firebox",               icons = er_firebox_icons },
  { id = "er-combustion-chamber",    icons = gfx.icons("er-combustion-chamber", "thermal") },
  { id = "er-heat-pipe",             icons = gfx.icons("er-heat-pipe", "thermal") },
  { id = "er-underground-heat-pipe", icons = ug_icons },
  { id = "er-basic-smelter",         icons = basic_smelter_icons },
  { id = "er-central-smelter",       icons = gfx.icons("er-central-smelter", "thermal") },
  { id = "er-heat-boiler",           icons = gfx.icons("er-heat-boiler", "thermal") },
  { id = "er-thermal-accumulator",   icons = gfx.icons("er-thermal-accumulator", "thermal") },
  { id = "er-waste-heat-recoverer",  icons = gfx.icons("er-waste-heat-recoverer", "thermal") },
  { id = "er-geothermal-well",       icons = geo_well_icons }
}
for i, entry in ipairs(fallback_defs) do
  if not data.raw.item[entry.id] then
    data:extend({
      {
        type = "item",
        name = entry.id,
        icons = table.deepcopy(entry.icons),
        subgroup = "er-thermal",
        order = string.format("a%02d[%s]", i, entry.id),
        place_result = entry.id,
        stack_size = 50
      }
    })
  end
end
