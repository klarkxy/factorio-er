-- Factorio: Megastructures — Optical Engineering Prototypes (Issue #28)
-- Entities (11):
--   er-laser-emitter (3x3), er-solar-heliostat (2x2, 8-way),
--   er-optical-mirror (1x1, 8-way), er-beam-splitter (1x1, 8-way),
--   er-beam-combiner (1x1, 8-way), er-focusing-lens (2x2 passive + 2 mod slots, 8-way),
--   er-optical-shutter (1x1 circuit lamp), er-underground-optics (1x1, 8-way, span 6),
--   er-optical-absorber (2x2, 1200 C), er-optical-pv (2x2), er-optical-processor (3x3, 3 mod slots).
-- Also defines non-plastic 3-layer additive beam sprites/animations and non-consuming
-- linked game control inputs for live 8-way in-place rotation and pre-placement danger preview.

local gfx = require("prototypes.sounds_and_sprites")

local STANDARD_FLAGS = { "placeable-neutral", "placeable-player", "player-creation" }
local EIGHT_WAY_FLAGS = { "placeable-neutral", "placeable-player", "player-creation", "building-direction-8-way" }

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

-- Dedicated empty recipe category so er-focusing-lens acts as a pure passive 2-module-slot optical condenser
if not (data.raw["recipe-category"] and data.raw["recipe-category"]["er-optical-focusing"]) then
  data:extend({ { type = "recipe-category", name = "er-optical-focusing" } })
end

-- Circuit wire connector cloned from small-lamp for er-optical-shutter
local base_lamp = data.raw["lamp"] and data.raw["lamp"]["small-lamp"]
local shutter_circuit_connector = base_lamp and base_lamp.circuit_connector and table.deepcopy(base_lamp.circuit_connector) or nil
local shutter_wire_dist = (base_lamp and base_lamp.circuit_wire_max_distance) or 9

local function make_8way_optical_node(name, tile_w, tile_h, max_health, mining_time)
  local hw = (tile_w == 2) and 0.7 or 0.35
  local sw = tile_w * 0.5
  return {
    type = "simple-entity-with-owner",
    name = name,
    icons = gfx.icons(name, "optics"),
    flags = EIGHT_WAY_FLAGS,
    minable = { mining_time = mining_time or 0.2, result = name },
    max_health = max_health or 150,
    tile_width = tile_w,
    tile_height = tile_h,
    diagonal_tile_grid_size = { tile_w, tile_h },
    collision_box = { { -hw, -hw }, { hw, hw } },
    selection_box = { { -sw, -sw }, { sw, sw } },
    random_variation_on_create = false,
    pictures = gfx.entity_pictures_8way(name, tile_w, tile_h)
  }
end

local function make_lens_4way_base_animation()
  local sp = gfx.entity_sprite("er-focusing-lens", 2, 2, { suffix = "-base" })
  if sp.layers then
    for _, layer in ipairs(sp.layers) do
      layer.frame_count = 1
      layer.line_length = 1
    end
  else
    sp.frame_count = 1
    sp.line_length = 1
  end
  return { north = sp, east = sp, south = sp, west = sp }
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
  "er-solar-heliostat",
  "er-optical-mirror",
  "er-beam-splitter",
  "er-beam-combiner",
  "er-focusing-lens",
  "er-optical-shutter",
  "er-underground-optics",
  "er-optical-absorber",
  "er-optical-pv",
  "er-optical-processor"
}
for _, id in ipairs(OPTICS_IDS) do
  ensure_fallback_item(id)
end

-- ============================================================================
-- 1. Non-Plastic 3-Layer Additive Beam Visuals & 8-Way Lens Turret Sprites
-- ============================================================================
local visual_protos = {
  -- Layer 1: Wide desaturated atmospheric scatter halo
  {
    type = "sprite",
    name = "er-optic-beam-halo",
    filename = "__engineering-revolution__/graphics/entity/er-optic-beam-halo.png",
    priority = "extra-high",
    width = 64,
    height = 64,
    scale = 0.5,
    blend_mode = "additive",
    draw_as_glow = true
  },
  -- Layer 2: 16-frame animated collimated core with longitudinal plasma shimmer (stacked vertically so x_scale never bleeds)
  {
    type = "animation",
    name = "er-optic-beam-core",
    filename = "__engineering-revolution__/graphics/entity/er-optic-beam-core.png",
    priority = "extra-high",
    width = 64,
    height = 64,
    frame_count = 16,
    line_length = 1,
    animation_speed = 0.45,
    scale = 0.5,
    blend_mode = "additive",
    draw_as_glow = true
  },
  -- Layer 3: 16-frame impact / aperture hot-spot scintillation flare
  {
    type = "animation",
    name = "er-optic-beam-flare",
    filename = "__engineering-revolution__/graphics/entity/er-optic-beam-flare.png",
    priority = "extra-high",
    width = 128,
    height = 128,
    frame_count = 16,
    line_length = 4,
    animation_speed = 0.40,
    scale = 0.5,
    blend_mode = "additive",
    draw_as_glow = true
  }
}

-- 8-way overlay sprites for 2x2 er-focusing-lens (assembling-machine) + shutter manual-closed overlay
for d = 0, 7 do
  local sp = gfx.entity_sprite("er-focusing-lens", 2, 2, { suffix = "-v" .. tostring(d), no_shadow = true })
  sp.type = "sprite"
  sp.name = "er-focusing-lens-turret-" .. tostring(d)
  visual_protos[#visual_protos + 1] = sp
end
do
  local sh_closed = gfx.entity_sprite("er-optical-shutter", 1, 1, { suffix = "-closed", no_shadow = true })
  sh_closed.type = "sprite"
  sh_closed.name = "er-optical-shutter-closed-overlay"
  visual_protos[#visual_protos + 1] = sh_closed
end

-- Linked non-consuming custom inputs for in-place 8-way R/Shift+R/F/G rotation & cursor danger preview
for _, spec in ipairs({
  { name = "er-optics-input-rotate",         control = "rotate" },
  { name = "er-optics-input-reverse-rotate", control = "reverse-rotate" },
  { name = "er-optics-input-flip-h",         control = "flip-horizontal" },
  { name = "er-optics-input-flip-v",         control = "flip-vertical" },
  { name = "er-optics-input-pipette",        control = "pipette" },
  { name = "er-optics-input-build",          control = "build" },
  { name = "er-optics-input-build-ghost",    control = "build-ghost" }
}) do
  visual_protos[#visual_protos + 1] = {
    type = "custom-input",
    name = spec.name,
    key_sequence = "",
    linked_game_control = spec.control,
    consuming = "none",
    action = "lua"
  }
end

data:extend(visual_protos)

-- ============================================================================
-- 2. Placeable Optical Entities
-- ============================================================================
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

  -- 2. Solar-Thermal Heliostat (2x2 8-way daytime 400 kW solar concentrator mirror array)
  make_8way_optical_node("er-solar-heliostat", 2, 2, 250, 0.25),

  -- 3. Optical Mirror (1x1 8-way geometric reflector, 98% transmission)
  make_8way_optical_node("er-optical-mirror", 1, 1, 150, 0.2),

  -- 4. Beam Splitter & Refractor (1x1 8-way: 50/50 split OR +-45 deg refraction via er-controls)
  make_8way_optical_node("er-beam-splitter", 1, 1, 150, 0.2),

  -- 5. Prism Beam Combiner (1x1 8-way: 7 incoming directions -> 1 facing exit, 96% eff)
  make_8way_optical_node("er-beam-combiner", 1, 1, 180, 0.2),

  -- 6. Optical Condenser Lens (2x2 passive assembling-machine, 2 module slots, 8-way inline 2x..8x focus, 95% eff)
  {
    type = "assembling-machine",
    name = "er-focusing-lens",
    icons = gfx.icons("er-focusing-lens", "optics"),
    flags = { "placeable-neutral", "placeable-player", "player-creation", "building-direction-8-way", "no-automated-item-insertion", "no-automated-item-removal" },
    minable = { mining_time = 0.25, result = "er-focusing-lens" },
    max_health = 220,
    tile_width = 2,
    tile_height = 2,
    diagonal_tile_grid_size = { 2, 2 },
    collision_box = { { -0.7, -0.7 }, { 0.7, 0.7 } },
    selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
    crafting_categories = { "er-optical-focusing" },
    fixed_recipe = "er-optical-focusing-cycle",
    crafting_speed = 1.0,
    energy_usage = "1W",
    energy_source = { type = "void" },
    module_slots = 2,
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    vector_to_place_result = { 0, -1.2 },
    show_recipe_icon = false,
    show_recipe_icon_on_map = false,
    graphics_set = {
      animation = make_lens_4way_base_animation()
    }
  },

  -- 7. Controllable Optical Shutter (1x1 circuit-connected lamp, 100% pass when open, safe tungsten dump when closed)
  {
    type = "lamp",
    name = "er-optical-shutter",
    icons = gfx.icons("er-optical-shutter", "optics"),
    flags = EIGHT_WAY_FLAGS,
    minable = { mining_time = 0.15, result = "er-optical-shutter" },
    max_health = 200,
    collision_box = { { -0.35, -0.35 }, { 0.35, 0.35 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    always_on = true,
    energy_source = { type = "void" },
    energy_usage_per_tick = "1W",
    light = { intensity = 0, size = 0 },
    picture_off = gfx.entity_sprite("er-optical-shutter", 1, 1, { suffix = "-closed" }),
    picture_on = gfx.entity_sprite("er-optical-shutter", 1, 1),
    circuit_connector = shutter_circuit_connector,
    circuit_wire_max_distance = shutter_wire_dist
  },

  -- 8. Underground Optical Coupler (1x1 8-way coaxial evacuated waveguide periscope, max span 6 tiles, 94% eff)
  make_8way_optical_node("er-underground-optics", 1, 1, 200, 0.2),

  -- 9. Optical Thermal Absorber (2x2 heat-interface, max_temp = 1200 C, 90% eff, ceiling T_max(I) = min(1200, 150 + 0.35*sqrt(I)))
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
      max_temperature = 1200,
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

  -- 10. Optical Photovoltaic Receiver (2x2 EEI primary-output, 65% optical -> electric)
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

  -- 11. Laser & Lithography Processor (3x3 void assembling-machine driven strictly by received beam, 3 module slots)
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
    module_slots = 3,
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = gfx.crafting_graphics_set("er-optical-processor", 3, 3),
    working_sound = gfx.working_sound("optics")
  }
})
