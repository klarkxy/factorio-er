-- Factorio: Megastructures — Mechanical Domain Prototypes (Issues #20 & #21)
-- Active entities (16 in PR-1a; remaining 4 shared machines land in #24/#26/#34):
--   Prime Movers: er-hand-crank, er-windmill, er-large-windmill, er-waterwheel,
--                 er-combustion-engine, er-steam-engine, er-high-pressure-turbine
--   Transmission & Inertia: er-shaft (16-mask auto-connecting), er-underground-shaft,
--                           er-gearbox, er-clutch, er-flywheel
--   Pass-Through Logistics & Machines: er-mechanical-inserter, er-long-mechanical-inserter,
--                                      er-mechanical-drill, er-mechanical-assembler
-- Deprecated compatibility entities (hidden from player UI):
--   er-shaft-corner, er-shaft-junction, er-power-splitter

local gfx = require("prototypes.sounds_and_sprites")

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

if not (data.raw["recipe-category"] and data.raw["recipe-category"]["er-combustion-drive"]) then
  data:extend({
    { type = "recipe-category", name = "er-combustion-drive" }
  })
end
if not (data.raw["recipe-category"] and data.raw["recipe-category"]["er-passive-facility-drive"]) then
  data:extend({
    { type = "recipe-category", name = "er-passive-facility-drive" }
  })
end

-- Helper: clone storage-tank pictures structure cleanly for steam prime movers
local steam_engine_pictures = table.deepcopy(data.raw["storage-tank"]["storage-tank"].pictures)
steam_engine_pictures.picture = gfx.entity_sprite_4way("er-steam-engine", 3, 3)

local hp_turbine_pictures = table.deepcopy(data.raw["storage-tank"]["storage-tank"].pictures)
hp_turbine_pictures.picture = gfx.entity_sprite_4way("er-high-pressure-turbine", 3, 5)

-- Helper: clone circuit connector definition from small-lamp for er-clutch
local base_lamp = data.raw["lamp"]["small-lamp"]
local clutch_circuit_connector = base_lamp and base_lamp.circuit_connector and table.deepcopy(base_lamp.circuit_connector) or nil
local clutch_wire_dist = (base_lamp and base_lamp.circuit_wire_max_distance) or 9

-- Build 16-mask static housing SpriteVariations (1..16 -> mask 0..15) + Blender 5.2 Real-Motion Rotor AnimationPrototypes
local shaft_housing_variations = {}
local rotor_animations = {}

for mask = 0, 15 do
  local mtag = string.format("%02d", mask)
  local mstem = "__engineering-revolution__/graphics/pilot/er-shaft/er-shaft-m" .. mtag
  shaft_housing_variations[mask + 1] = {
    layers = {
      {
        filename = mstem .. "-base.png",
        priority = "high",
        width = 128,
        height = 128,
        scale = 0.5
      },
      {
        filename = mstem .. "-base-shadow.png",
        priority = "high",
        width = 128,
        height = 128,
        scale = 0.5,
        draw_as_shadow = true
      }
    }
  }

  rotor_animations[#rotor_animations + 1] = {
    type = "animation",
    name = "er-shaft-rotor-" .. mask,
    filename = mstem .. "-rotor.png",
    priority = "high",
    width = 128,
    height = 128,
    frame_count = 16,
    line_length = 8,
    scale = 0.5
  }
end

for _, dir_suf in ipairs({ "n", "e", "s", "w" }) do
  rotor_animations[#rotor_animations + 1] = {
    type = "animation",
    name = "er-gearbox-rotor-" .. dir_suf,
    filename = "__engineering-revolution__/graphics/pilot/er-gearbox/er-gearbox-" .. dir_suf .. "-anim.png",
    priority = "high",
    width = 128,
    height = 128,
    frame_count = 16,
    line_length = 8,
    scale = 0.5
  }

  rotor_animations[#rotor_animations + 1] = {
    type = "animation",
    name = "er-waterwheel-rotor-" .. dir_suf,
    layers = {
      {
        filename = "__engineering-revolution__/graphics/pilot/er-waterwheel/er-waterwheel-" .. dir_suf .. "-anim.png",
        priority = "high",
        width = 320,
        height = 320,
        frame_count = 24,
        line_length = 8,
        scale = 0.5
      },
      {
        filename = "__engineering-revolution__/graphics/pilot/er-waterwheel/er-waterwheel-" .. dir_suf .. "-anim-shadow.png",
        priority = "high",
        width = 320,
        height = 320,
        frame_count = 24,
        line_length = 8,
        scale = 0.5,
        draw_as_shadow = true
      }
    }
  }

  rotor_animations[#rotor_animations + 1] = {
    type = "animation",
    name = "er-windmill-rotor-" .. dir_suf,
    layers = {
      {
        filename = "__engineering-revolution__/graphics/pilot/er-windmill/er-windmill-" .. dir_suf .. "-anim.png",
        priority = "high",
        width = 320,
        height = 320,
        frame_count = 24,
        line_length = 8,
        scale = 0.5
      },
      {
        filename = "__engineering-revolution__/graphics/pilot/er-windmill/er-windmill-" .. dir_suf .. "-anim-shadow.png",
        priority = "high",
        width = 320,
        height = 320,
        frame_count = 24,
        line_length = 8,
        scale = 0.5,
        draw_as_shadow = true
      }
    }
  }
end

-- Upgrade-safety alias so retained LuaRenderObjects in existing saves never fail animation lookup before tick-1 refresh
rotor_animations[#rotor_animations + 1] = {
  type = "animation",
  name = "er-windmill-rotor",
  layers = {
    {
      filename = "__engineering-revolution__/graphics/pilot/er-windmill/er-windmill-n-anim.png",
      priority = "high",
      width = 320,
      height = 320,
      frame_count = 24,
      line_length = 8,
      scale = 0.5
    },
    {
      filename = "__engineering-revolution__/graphics/pilot/er-windmill/er-windmill-n-anim-shadow.png",
      priority = "high",
      width = 320,
      height = 320,
      frame_count = 24,
      line_length = 8,
      scale = 0.5,
      draw_as_shadow = true
    }
  }
}

rotor_animations[#rotor_animations + 1] = {
  type = "animation",
  name = "er-hand-crank-rotor",
  filename = "__engineering-revolution__/graphics/entity/er-hand-crank-rotor.png",
  priority = "high",
  width = 128,
  height = 128,
  frame_count = 16,
  line_length = 16,
  scale = 0.5
}

rotor_animations[#rotor_animations + 1] = {
  type = "animation",
  name = "er-large-windmill-rotor",
  layers = {
    {
      filename = "__engineering-revolution__/graphics/entity/er-large-windmill-rotor.png",
      priority = "high",
      width = 320,
      height = 320,
      frame_count = 16,
      line_length = 16,
      scale = 0.5
    },
    {
      filename = "__engineering-revolution__/graphics/entity/er-large-windmill-rotor-shadow.png",
      priority = "high",
      width = 320,
      height = 320,
      frame_count = 16,
      line_length = 16,
      scale = 0.5,
      draw_as_shadow = true
    }
  }
}

rotor_animations[#rotor_animations + 1] = {
  type = "animation",
  name = "er-combustion-engine-rotor",
  filename = "__engineering-revolution__/graphics/entity/er-combustion-engine-rotor.png",
  priority = "high",
  width = 192,
  height = 192,
  frame_count = 16,
  line_length = 16,
  scale = 0.5
}

data:extend(rotor_animations)

-- Helper: tint sprite node recursively for industrial mechanical inserters
local function tint_sprite_node(node, tint)
  if type(node) ~= "table" then return end
  if (node.filename or node.filenames or node.stripes) and not node.draw_as_shadow then
    node.tint = tint
    return
  end
  for _, v in pairs(node) do
    if type(v) == "table" then
      tint_sprite_node(v, tint)
    end
  end
end

local function make_mechanical_inserter(name, base_name, peak_watts, tint)
  local ins = table.deepcopy(data.raw["inserter"][base_name])
  ins.name = name
  ins.icon = nil
  ins.icon_size = nil
  ins.icons = gfx.icons(name, "mechanical")
  ins.minable = { mining_time = 0.1, result = name }
  ins.fast_replaceable_group = "er-mechanical-inserter"
  ins.next_upgrade = nil
  ins.factoriopedia_simulation = nil
  -- Calibrated so T = 60°C er-mech-drive supplies exact 100% peak swing watts (and T < 60°C slows arm proportionally!)
  local max_j_per_tick = peak_watts / 60.0
  ins.energy_source = {
    type = "fluid",
    burns_fluid = false,
    scale_fluid_usage = true,
    effectivity = 1.0,
    fluid_usage_per_tick = max_j_per_tick / (60.0 * 1000.0),
    hide_from_stats = true,
    fluid_box = {
      volume = 10,
      production_type = "input-output",
      filter = "er-mech-drive",
      pipe_covers = nil,
      pipe_connections = {
        {
          flow_direction = "input-output",
          direction = defines.direction.west,
          position = { 0, 0 },
          connection_category = "er-shaft",
          hide_connection_info = true
        },
        {
          flow_direction = "input-output",
          direction = defines.direction.east,
          position = { 0, 0 },
          connection_category = "er-shaft",
          hide_connection_info = true
        }
      }
    }
  }
  for _, key in ipairs({ "hand_base_picture", "hand_closed_picture", "hand_open_picture", "platform_picture" }) do
    tint_sprite_node(ins[key], tint)
  end
  return ins
end

-- Underground Shaft (PipeToGroundPrototype isolated via connection_category = "er-shaft")
local ug_shaft = table.deepcopy(data.raw["pipe-to-ground"]["pipe-to-ground"])
ug_shaft.name = "er-underground-shaft"
ug_shaft.icon = nil
ug_shaft.icon_size = nil
ug_shaft.icons = gfx.icons("er-underground-shaft", "mechanical")
ug_shaft.minable = { mining_time = 0.1, result = "er-underground-shaft" }
ug_shaft.max_health = 140
ug_shaft.fast_replaceable_group = "er-underground-shaft"
ug_shaft.next_upgrade = nil
ug_shaft.factoriopedia_simulation = nil
ug_shaft.fluid_box = {
  volume = 10,
  filter = "er-mech-drive",
  pipe_covers = nil,
  pipe_connections = {
    {
      direction = defines.direction.north,
      position = { 0, 0 },
      connection_category = "er-shaft",
      hide_connection_info = true
    },
    {
      connection_type = "underground",
      direction = defines.direction.south,
      position = { 0, 0 },
      max_underground_distance = 6,
      connection_category = "er-shaft",
      hide_connection_info = true
    }
  }
}
ug_shaft.pictures = gfx.entity_sprite_4way("er-underground-shaft", 1, 1)

local mech_inserter = make_mechanical_inserter(
  "er-mechanical-inserter",
  "inserter",
  14700.0, -- 245 J/tick exact peak for 0.014*5kJ + 0.035*5kJ
  { r = 0.88, g = 0.74, b = 0.48, a = 1.0 }
)

local long_mech_inserter = make_mechanical_inserter(
  "er-long-mechanical-inserter",
  "long-handed-inserter",
  21000.0, -- 350 J/tick exact peak for 0.020*5kJ + 0.050*5kJ
  { r = 0.86, g = 0.48, b = 0.36, a = 1.0 }
)

data:extend({
  -- 1. ER Hand Crank (2x2 human starter/emergency impulse prime mover: 60 RPM, 5 N*m)
  {
    type = "simple-entity-with-owner",
    name = "er-hand-crank",
    icons = gfx.icons("er-hand-crank", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.2, result = "er-hand-crank" },
    max_health = 180,
    collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
    selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
    picture = gfx.entity_sprite_4way("er-hand-crank", 2, 2),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 2. ER Small Windmill (3x3 constant wind prime mover: 90 RPM free / 15 N*m, W/E/S central shaft ports)
  {
    type = "simple-entity-with-owner",
    name = "er-windmill",
    icons = gfx.icons("er-windmill", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.3, result = "er-windmill" },
    max_health = 280,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    picture = gfx.pilot_sprite_4way("er-windmill", 320),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 3. ER Large Windmill (5x5 heavy aerodynamic rotor: 60 RPM, 180 N*m = 1.08 MW, 8-tile wake check, 2 module slots)
  {
    type = "assembling-machine",
    name = "er-large-windmill",
    icons = gfx.icons("er-large-windmill", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation", "no-automated-item-insertion", "no-automated-item-removal" },
    minable = { mining_time = 0.5, result = "er-large-windmill" },
    max_health = 650,
    collision_box = { { -2.2, -2.2 }, { 2.2, 2.2 } },
    selection_box = { { -2.5, -2.5 }, { 2.5, 2.5 } },
    crafting_categories = { "er-passive-facility-drive" },
    fixed_recipe = "er-passive-facility-cycle",
    show_recipe_icon = false,
    show_recipe_icon_on_map = false,
    crafting_speed = 1.0,
    module_slots = 2,
    energy_usage = "1W",
    energy_source = { type = "void" },
    allowed_effects = FULL_EFFECTS,
    effect_receiver = make_effect_receiver(),
    vector_to_place_result = { 0, -2.85 },
    graphics_set = gfx.crafting_graphics_set("er-large-windmill", 5, 5),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 4. ER Waterwheel (3x3 shoreline constant 60 RPM, 60 N*m = 360 kW source)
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
    picture = gfx.pilot_sprite_4way("er-waterwheel", 320),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 5. ER Internal Combustion Engine (3x3 solid/liquid fuel prime mover: 90 RPM, 50 N*m @ 80% eff)
  {
    type = "assembling-machine",
    name = "er-combustion-engine",
    icons = gfx.icons("er-combustion-engine", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-combustion-engine" },
    max_health = 350,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-combustion-drive" },
    fixed_recipe = "er-internal-combustion-cycle",
    show_recipe_icon = false,
    show_recipe_icon_on_map = false,
    crafting_speed = 1.0,
    energy_usage = "1W",
    energy_source = {
      type = "burner",
      fuel_categories = { "chemical" },
      effectivity = 1.0,
      fuel_inventory_size = 2,
      emissions_per_minute = { pollution = 10 }
    },
    fluid_boxes = {
      {
        production_type = "input",
        volume = 200,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.north, position = { 0, -1 } }
        }
      }
    },
    fluid_boxes_off_when_no_fluid_recipe = false,
    graphics_set = gfx.crafting_graphics_set("er-combustion-engine", 3, 3),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 6. ER Steam Engine (3x3 N/S pass-through 165°C+ steam -> W/E shaft: 120 RPM, 80 N*m @ 85% eff)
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

  -- 7. ER High-Pressure Steam Turbine (3x5 N/S >=350°C steam -> W/E shaft: 180 RPM, 250 N*m @ 88% eff)
  {
    type = "storage-tank",
    name = "er-high-pressure-turbine",
    icons = gfx.icons("er-high-pressure-turbine", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.45, result = "er-high-pressure-turbine" },
    max_health = 550,
    collision_box = { { -1.2, -2.2 }, { 1.2, 2.2 } },
    selection_box = { { -1.5, -2.5 }, { 1.5, 2.5 } },
    window_bounding_box = { { -0.1, -0.1 }, { 0.1, 0.1 } },
    flow_length_in_ticks = 360,
    two_direction_only = false,
    fluid_box = {
      volume = 800,
      filter = "steam",
      pipe_connections = {
        { flow_direction = "input-output", direction = defines.direction.north, position = { 0, -2 } },
        { flow_direction = "input-output", direction = defines.direction.south, position = { 0,  2 } }
      }
    },
    pictures = hp_turbine_pictures,
    working_sound = gfx.working_sound("power")
  },

  -- 8. ER Auto-Connecting Drive Shaft (1x1 single item, 16-mask graphics_variation 1..16 + phase-locked rotor)
  {
    type = "simple-entity-with-owner",
    name = "er-shaft",
    icons = gfx.icons("er-shaft", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.1, result = "er-shaft" },
    max_health = 100,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    pictures = shaft_housing_variations
  },

  -- 9. ER Underground Drive Shaft (1x1 pipe-to-ground, max_underground_distance = 6)
  ug_shaft,

  -- 10. ER Industrial Gearbox (1x1 inline N->S ratio converter: 2:1 Torque / 1:2 Speed, 96% eff)
  {
    type = "simple-entity-with-owner",
    name = "er-gearbox",
    icons = gfx.icons("er-gearbox", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.15, result = "er-gearbox" },
    max_health = 160,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.pilot_sprite_4way("er-gearbox", 128),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 11. ER Controllable Clutch (1x1 void lamp with circuit wire & GUI/interlock toggle)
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
    light = { intensity = 0, size = 0 },
    picture_off = gfx.entity_sprite("er-clutch", 1, 1, { tint = { r = 0.55, g = 0.55, b = 0.55, a = 1.0 } }),
    picture_on = gfx.entity_sprite("er-clutch", 1, 1),
    circuit_connector = clutch_circuit_connector,
    circuit_wire_max_distance = clutch_wire_dist
  },

  -- 12. ER Inertia Flywheel (3x3 rotational kinetic energy storage: 10 MJ base, 95% charge/discharge eff, 2 module slots)
  {
    type = "assembling-machine",
    name = "er-flywheel",
    icons = gfx.icons("er-flywheel", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation", "no-automated-item-insertion", "no-automated-item-removal" },
    minable = { mining_time = 0.35, result = "er-flywheel" },
    max_health = 400,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-passive-facility-drive" },
    fixed_recipe = "er-passive-facility-cycle",
    show_recipe_icon = false,
    show_recipe_icon_on_map = false,
    crafting_speed = 1.0,
    module_slots = 2,
    energy_usage = "1W",
    energy_source = { type = "void" },
    allowed_effects = FULL_EFFECTS,
    effect_receiver = make_effect_receiver(),
    vector_to_place_result = { 0, -1.85 },
    graphics_set = gfx.crafting_graphics_set("er-flywheel", 3, 3),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 13 & 14. ER Pass-Through Mechanical Inserters (W/E shaft fluid-segment coupled)
  mech_inserter,
  long_mech_inserter,

  -- 15. ER Mechanical Mining Drill (3x3 W/E pass-through shaft, 12 N*m @ 60 RPM)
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
    graphics_set = { animation = gfx.pilot_animation_4way("er-mechanical-drill", 320, 24, 8) },
    working_sound = gfx.working_sound("mechanical")
  },

  -- 16. ER Mechanical Assembler (3x3 W/E pass-through shaft, N/S fluid ports, 15 N*m @ 60 RPM)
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
    fluid_boxes_off_when_no_fluid_recipe = false,
    graphics_set = { animation = gfx.pilot_animation_4way("er-mechanical-assembler", 320, 24, 8) },
    working_sound = gfx.working_sound("mechanical")
  },

  -- Hidden fixed cycle recipe for er-combustion-engine so inserters auto-load solid fuel
  {
    type = "recipe",
    name = "er-internal-combustion-cycle",
    categories = { "er-combustion-drive" },
    enabled = true,
    hidden = true,
    hidden_in_factoriopedia = true,
    hide_from_stats = true,
    hide_from_player_crafting = true,
    allow_decomposition = false,
    allow_productivity = false,
    energy_required = 3600,
    ingredients = {},
    results = {},
    icons = gfx.icons("er-combustion-engine", "mechanical"),
    subgroup = "er-mechanical",
    order = "z[er-internal-combustion-cycle]"
  },

  -- ==========================================================================
  -- Deprecated Legacy v0.1.0 Entities (hidden; mine back into unified er-shaft)
  -- ==========================================================================
  {
    type = "simple-entity-with-owner",
    name = "er-shaft-corner",
    icons = gfx.icons("er-shaft-corner", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.1, result = "er-shaft" },
    max_health = 100,
    hidden = true,
    hidden_in_factoriopedia = true,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.entity_sprite_4way("er-shaft-corner", 1, 1)
  },
  {
    type = "simple-entity-with-owner",
    name = "er-shaft-junction",
    icons = gfx.icons("er-shaft-junction", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.1, result = "er-shaft" },
    max_health = 120,
    hidden = true,
    hidden_in_factoriopedia = true,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.entity_sprite_4way("er-shaft-junction", 1, 1)
  },
  {
    type = "simple-entity-with-owner",
    name = "er-power-splitter",
    icons = gfx.icons("er-power-splitter", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.15, result = "er-shaft" },
    max_health = 150,
    hidden = true,
    hidden_in_factoriopedia = true,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.entity_sprite_4way("er-power-splitter", 1, 1)
  },

  -- 17. ER Mechanical Crusher & Screener (3x3 shared mineral & material crushing/screening machine, W/E shaft)
  {
    type = "assembling-machine",
    name = "er-crusher-screener",
    icons = gfx.icons("er-crusher-screener", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.25, result = "er-crusher-screener" },
    max_health = 350,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-crushing-screening" },
    crafting_speed = 1.0,
    module_slots = 2,
    energy_usage = "1W",
    energy_source = { type = "void" },
    allowed_effects = FULL_EFFECTS,
    effect_receiver = make_effect_receiver(),
    fluid_boxes = {
      {
        production_type = "input",
        volume = 500,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.north, position = { 0, -1 } }
        },
        secondary_draw_orders = { north = -1 }
      }
    },
    fluid_boxes_off_when_no_fluid_recipe = false,
    graphics_set = gfx.crafting_graphics_set("er-rolling-mill", 3, 3, {
      tint = { r = 0.86, g = 0.78, b = 0.64, a = 1.0 }
    }),
    working_sound = gfx.working_sound("mechanical")
  },

  -- 18. ER Precision Lathe & Press (3x3 shared precision turning/hobbing/grinding machine, W/E shaft + N fluid)
  {
    type = "assembling-machine",
    name = "er-precision-lathe",
    icons = gfx.icons("er-precision-lathe", "mechanical"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.25, result = "er-precision-lathe" },
    max_health = 350,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-precision-machining" },
    crafting_speed = 1.25,
    module_slots = 2,
    energy_usage = "1W",
    energy_source = { type = "void" },
    allowed_effects = FULL_EFFECTS,
    effect_receiver = make_effect_receiver(),
    fluid_boxes = {
      {
        production_type = "input",
        volume = 500,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.north, position = { 0, -1 } }
        },
        secondary_draw_orders = { north = -1 }
      }
    },
    fluid_boxes_off_when_no_fluid_recipe = false,
    graphics_set = gfx.crafting_graphics_set("er-mechanical-assembler", 3, 3, {
      tint = { r = 0.76, g = 0.86, b = 0.96, a = 1.0 }
    }),
    working_sound = gfx.working_sound("mechanical")
  }
})

-- 19. ER Unified Research Center (3x3 shaft-powered lab accepting all 8 flat discipline cards)
local base_lab = data.raw["lab"] and data.raw["lab"]["lab"]
if base_lab then
  local rc = table.deepcopy(base_lab)
  rc.name = "er-research-center"
  rc.icon = nil
  rc.icon_size = nil
  rc.icons = gfx.icons("er-research-center", "mechanical")
  rc.minable = { mining_time = 0.3, result = "er-research-center" }
  rc.max_health = 350
  rc.fast_replaceable_group = "lab"
  rc.next_upgrade = nil
  rc.factoriopedia_simulation = nil
  rc.collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } }
  rc.selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } }
  rc.energy_source = { type = "void" }
  rc.energy_usage = "90kW"
  rc.researching_speed = 1.0
  rc.module_slots = 3
  rc.allowed_effects = { "speed", "consumption", "productivity", "pollution" }
  rc.effect_receiver = {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.98, high = 100 }
  }
  rc.inputs = {
    "er-card-mechanical",
    "er-card-thermal",
    "er-card-material",
    "er-card-fluid",
    "er-card-chemical",
    "er-card-electrical",
    "er-card-optical",
    "er-card-control"
  }
  local function tint_lab_anim(anim, tint)
    if type(anim) ~= "table" then return end
    if anim.layers then
      for _, layer in ipairs(anim.layers) do
        if not layer.draw_as_shadow and not layer.draw_as_glow and not layer.draw_as_light then
          layer.tint = tint
        end
      end
    elseif not anim.draw_as_shadow then
      anim.tint = tint
    end
  end
  tint_lab_anim(rc.on_animation, { r = 0.94, g = 0.82, b = 0.62, a = 1.0 })
  tint_lab_anim(rc.off_animation, { r = 0.86, g = 0.76, b = 0.58, a = 1.0 })
  data:extend({ rc })
end
