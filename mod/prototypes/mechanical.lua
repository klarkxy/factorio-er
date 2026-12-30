-- Engineering Revolution: Mechanical Domain Prototypes (10 Entities)
-- Entities: er-waterwheel, er-mechanical-assembler, er-mechanical-drill, er-steam-engine,
--           er-shaft, er-shaft-corner, er-shaft-junction, er-clutch, er-power-splitter, er-flywheel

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

-- Helper: clone storage-tank pictures structure cleanly for er-steam-engine
local steam_engine_pictures = table.deepcopy(data.raw["storage-tank"]["storage-tank"].pictures)
steam_engine_pictures.picture = gfx.entity_sprite_4way("er-steam-engine", 3, 3)

-- Helper: clone circuit connector definition from small-lamp for er-clutch
local base_lamp = data.raw["lamp"]["small-lamp"]
local clutch_circuit_connector = base_lamp and base_lamp.circuit_connector and table.deepcopy(base_lamp.circuit_connector) or nil
local clutch_wire_dist = (base_lamp and base_lamp.circuit_wire_max_distance) or 9

data:extend({
  -- 1. ER Waterwheel (3x3 shoreline constant 120 RPM source)
  {
    type = "simple-entity-with-owner",
    name = "er-waterwheel",
    icons = gfx.icons("er-waterwheel", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation", "filter-directions" },
    minable = { mining_time = 0.3, result = "er-waterwheel" },
    max_health = 300,
    collision_mask = { layers = { object = true, train = true, is_object = true, is_lower_object = true } },
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    tile_buildability_rules = {
      {
        area = { { -1.2, -0.4 }, { 1.2, 1.2 } },
        required_tiles = { layers = { ground_tile = true } },
        colliding_tiles = { layers = { water_tile = true } },
        remove_on_collision = true
      },
      {
        area = { { -1.0, -2.2 }, { 1.0, -1.2 } },
        required_tiles = { layers = { water_tile = true } },
        colliding_tiles = { layers = {} }
      }
    },
    picture = gfx.entity_sprite_4way("er-waterwheel", 3, 3),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 2. ER Mechanical Assembler (3x3 through-shaft W/E, void energy, local_effect RPM speed)
  {
    type = "assembling-machine",
    name = "er-mechanical-assembler",
    icons = gfx.icons("er-mechanical-assembler", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.2, result = "er-mechanical-assembler" },
    max_health = 300,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "crafting", "advanced-crafting", "crafting-with-fluid", "er-mechanical-crafting" },
    crafting_speed = 1.0,
    module_slots = 2,
    energy_usage = "1W",
    energy_source = { type = "void" },
    allowed_effects = FULL_EFFECTS,
    effect_receiver = make_effect_receiver(),
    fluid_boxes = {
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.north, position = { 0, -1 } }
        },
        secondary_draw_orders = { north = -1 }
      },
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.south, position = { 0, 1 } }
        },
        secondary_draw_orders = { north = -1 }
      }
    },
    -- Shaft orientation must survive selecting ordinary solid recipes.
    fluid_boxes_off_when_no_fluid_recipe = false,
    graphics_set = gfx.crafting_graphics_set("er-mechanical-assembler", 3, 3),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 3. ER Mechanical Drill (3x3 through-shaft W/E, drop N, void energy, local_effect RPM speed)
  {
    type = "mining-drill",
    name = "er-mechanical-drill",
    icons = gfx.icons("er-mechanical-drill", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.3, result = "er-mechanical-drill" },
    max_health = 300,
    collision_box = { { -1.4, -1.4 }, { 1.4, 1.4 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    resource_categories = { "basic-solid" },
    mining_speed = 0.5,
    resource_searching_radius = 2.49,
    vector_to_place_result = { 0, -1.85 },
    module_slots = 2,
    energy_usage = "1W",
    energy_source = { type = "void" },
    allowed_effects = FULL_EFFECTS,
    effect_receiver = make_effect_receiver(),
    graphics_set = gfx.mining_graphics_set("er-mechanical-drill", 3, 3),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 4. ER Steam Engine (3x3 storage-tank pass-through N/S steam -> W/E shaft RPM up to 306 RPM)
  {
    type = "storage-tank",
    name = "er-steam-engine",
    icons = gfx.icons("er-steam-engine", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-steam-engine" },
    max_health = 350,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    window_bounding_box = { { -0.1, -0.1 }, { 0.1, 0.1 } },
    flow_length_in_ticks = 360,
    two_direction_only = false,
    fluid_box = {
      volume = 400,
      filter = "steam",
      pipe_connections = {
        { flow_direction = "input-output", direction = defines.direction.north, position = { 0, -1 } },
        { flow_direction = "input-output", direction = defines.direction.south, position = { 0,  1 } }
      }
    },
    pictures = steam_engine_pictures,
    working_sound = gfx.working_sound("mechanical")
  },

  -- 5. ER Shaft (1x1 straight N/S rotatable to E/W)
  {
    type = "simple-entity-with-owner",
    name = "er-shaft",
    icons = gfx.icons("er-shaft", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.1, result = "er-shaft" },
    max_health = 100,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.entity_sprite_4way("er-shaft", 1, 1)
  },

  -- 6. ER Shaft Corner (1x1 90-degree N/E elbow rotatable to all 4 orientations)
  {
    type = "simple-entity-with-owner",
    name = "er-shaft-corner",
    icons = gfx.icons("er-shaft-corner", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.1, result = "er-shaft-corner" },
    max_health = 100,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.entity_sprite_4way("er-shaft-corner", 1, 1)
  },

  -- 7. ER Shaft Junction (1x1 4-way hub)
  {
    type = "simple-entity-with-owner",
    name = "er-shaft-junction",
    icons = gfx.icons("er-shaft-junction", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.1, result = "er-shaft-junction" },
    max_health = 120,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.entity_sprite_4way("er-shaft-junction", 1, 1)
  },

  -- 8. ER Clutch (1x1 void lamp with circuit wire & GUI toggle to connect/disconnect shafts)
  {
    type = "lamp",
    name = "er-clutch",
    icons = gfx.icons("er-clutch", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.15, result = "er-clutch" },
    max_health = 150,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    always_on = true,
    energy_source = { type = "void" },
    energy_usage_per_tick = "1W",
    -- The indicator follows the simulated clutch, including manual disengagement.
    light = { intensity = 0, size = 0 },
    picture_off = gfx.entity_sprite("er-clutch", 1, 1, { tint = { r = 0.55, g = 0.55, b = 0.55, a = 1.0 } }),
    picture_on = gfx.entity_sprite("er-clutch", 1, 1),
    circuit_connector = clutch_circuit_connector,
    circuit_wire_max_distance = clutch_wire_dist
  },

  -- 9. ER Power Splitter (1x1 4-way node with protected North output branch)
  {
    type = "simple-entity-with-owner",
    name = "er-power-splitter",
    icons = gfx.icons("er-power-splitter", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.15, result = "er-power-splitter" },
    max_health = 150,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.entity_sprite_4way("er-power-splitter", 1, 1)
  },

  -- 10. ER Flywheel (3x3 mechanical RPM accumulator, 3600 RPM*s, up to 180 RPM discharge)
  {
    type = "simple-entity-with-owner",
    name = "er-flywheel",
    icons = gfx.icons("er-flywheel", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-flywheel" },
    max_health = 400,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    picture = gfx.entity_sprite_4way("er-flywheel", 3, 3),
    working_sound = gfx.working_sound("mechanical")
  }
})

-- Standalone fallback items (no-op when prototypes/items.lua loads first)
for i, id in ipairs({
  "er-waterwheel",
  "er-mechanical-assembler",
  "er-mechanical-drill",
  "er-steam-engine",
  "er-shaft",
  "er-shaft-corner",
  "er-shaft-junction",
  "er-clutch",
  "er-power-splitter",
  "er-flywheel"
}) do
  if not data.raw.item[id] then
    data:extend({
      {
        type = "item",
        name = id,
        icons = gfx.icons(id, "mechanical"),
        subgroup = "er-mechanical",
        order = string.format("b%02d[%s]", i, id),
        place_result = id,
        stack_size = 50
      }
    })
  end
end
