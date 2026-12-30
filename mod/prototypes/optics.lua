-- Engineering Revolution: Domain 8 — Industrial Optics Prototypes
-- Entities (8): er-laser-emitter, er-optical-mirror, er-beam-splitter,
--   er-beam-combiner, er-focusing-lens, er-optical-absorber, er-optical-pv,
--   er-optical-processor.
-- Note: Placeable item prototypes are created in prototypes/items.lua.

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

local function make_optical_node(name, max_health)
  return {
    type = "simple-entity-with-owner",
    name = name,
    icons = gfx.icons(name, "optics"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.2, result = name },
    max_health = max_health or 150,
    collision_box = { { -0.35, -0.35 }, { 0.35, 0.35 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.entity_sprite_4way(name, 1, 1)
  }
end

local function ensure_fallback_item(id)
  if not data.raw.item[id] then
    data:extend({
      {
        type = "item",
        name = id,
        icons = gfx.icons(id, "optics"),
        subgroup = "er-optics",
        order = "z[" .. id .. "]",
        place_result = id,
        stack_size = 50
      }
    })
  end
end

local OPTICS_IDS = {
  "er-laser-emitter",
  "er-optical-mirror",
  "er-beam-splitter",
  "er-beam-combiner",
  "er-focusing-lens",
  "er-optical-absorber",
  "er-optical-pv",
  "er-optical-processor"
}
for _, id in ipairs(OPTICS_IDS) do
  ensure_fallback_item(id)
end

data:extend({
  -- 1. Laser Emitter (3x3 EEI, 2 MW base -> 1.4 MW beam; 4 MW cryo-cooled -> 2.8 MW beam)
  {
    type = "electric-energy-interface",
    name = "er-laser-emitter",
    icons = gfx.icons("er-laser-emitter", "optics"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.3, result = "er-laser-emitter" },
    max_health = 350,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      buffer_capacity = "8MJ",
      input_flow_limit = "8MW",
      output_flow_limit = "0W"
    },
    energy_usage = "2MW",
    energy_production = "0W",
    gui_mode = "none",
    pictures = gfx.entity_sprite_4way("er-laser-emitter", 3, 3)
  },

  -- 2. Optical Mirror (1x1 diagonal 90-degree reflector, 98% transmission)
  make_optical_node("er-optical-mirror", 150),

  -- 3. Beam Splitter (1x1 50% straight + 50% CW 90-degree splitter)
  make_optical_node("er-beam-splitter", 150),

  -- 4. Beam Combiner (1x1 merges W/S/E beams -> facing direction, 96% eff)
  make_optical_node("er-beam-combiner", 180),

  -- 5. Focusing Lens (1x1 doubles focus_factor up to 4.0, 95% eff, 16-tile focal range)
  make_optical_node("er-focusing-lens", 150),

  -- 6. Optical Absorber (2x2 heat-interface, converts laser Watts -> native heat @ 90%)
  {
    type = "heat-interface",
    name = "er-optical-absorber",
    icons = gfx.icons("er-optical-absorber", "optics"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.25, result = "er-optical-absorber" },
    max_health = 300,
    collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
    selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
    gui_mode = "none",
    picture = gfx.entity_sprite("er-optical-absorber", 2, 2),
    heat_buffer = {
      max_temperature = 1000,
      specific_heat = "150kJ",
      max_transfer = "200MW",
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
    }
  },

  -- 7. Optical Photovoltaic Receiver (2x2 EEI primary-output, 65% optical -> electric)
  {
    type = "electric-energy-interface",
    name = "er-optical-pv",
    icons = gfx.icons("er-optical-pv", "optics"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.25, result = "er-optical-pv" },
    max_health = 300,
    collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
    selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
    energy_source = {
      type = "electric",
      usage_priority = "primary-output",
      buffer_capacity = "20MJ",
      input_flow_limit = "0W",
      output_flow_limit = "20MW"
    },
    energy_usage = "0W",
    energy_production = "0W",
    gui_mode = "none",
    picture = gfx.entity_sprite("er-optical-pv", 2, 2)
  },

  -- 8. Optical Processor (3x3 void assembling-machine driven strictly by received beam)
  {
    type = "assembling-machine",
    name = "er-optical-processor",
    icons = gfx.icons("er-optical-processor", "optics"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.3, result = "er-optical-processor" },
    max_health = 350,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-optical-processing" },
    crafting_speed = 1.0,
    energy_usage = "1W",
    energy_source = { type = "void" },
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = gfx.crafting_graphics_set("er-optical-processor", 3, 3),
    working_sound = gfx.working_sound("optics")
  }
})
