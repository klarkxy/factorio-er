-- Engineering Revolution: Domain 10 — High-Energy Particle Accelerator Prototypes
-- Entities (5): er-particle-injector, er-accelerator-cavity, er-bending-magnet,
--   er-beam-extractor, er-particle-target.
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

local function ensure_fallback_item(id)
  if not data.raw.item[id] then
    data:extend({
      {
        type = "item",
        name = id,
        icons = gfx.icons(id, "highenergy"),
        subgroup = "er-highenergy",
        order = "z[" .. id .. "]",
        place_result = id,
        stack_size = 50
      }
    })
  end
end

for _, id in ipairs({
  "er-particle-injector",
  "er-accelerator-cavity",
  "er-bending-magnet",
  "er-beam-extractor",
  "er-particle-target"
}) do
  ensure_fallback_item(id)
end

data:extend({
  -- 1. Particle Injector (3x3 EEI, 2 MW -> injects 10 MeV beam in facing direction)
  {
    type = "electric-energy-interface",
    name = "er-particle-injector",
    icons = gfx.icons("er-particle-injector", "highenergy"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.35, result = "er-particle-injector" },
    max_health = 450,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      buffer_capacity = "4MJ",
      input_flow_limit = "4MW",
      output_flow_limit = "0W"
    },
    energy_usage = "2MW",
    energy_production = "0W",
    gui_mode = "none",
    pictures = gfx.entity_sprite_4way("er-particle-injector", 3, 3)
  },

  -- 2. Accelerator Cavity (3x3 EEI, 3 MW -> adds +25 MeV per beam pass)
  {
    type = "electric-energy-interface",
    name = "er-accelerator-cavity",
    icons = gfx.icons("er-accelerator-cavity", "highenergy"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.35, result = "er-accelerator-cavity" },
    max_health = 450,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      buffer_capacity = "6MJ",
      input_flow_limit = "6MW",
      output_flow_limit = "0W"
    },
    energy_usage = "3MW",
    energy_production = "0W",
    gui_mode = "none",
    pictures = gfx.entity_sprite_4way("er-accelerator-cavity", 3, 3)
  },

  -- 3. Bending Magnet (3x3 EEI, 1 MW -> 90-degree beam deflection; 100 MeV base, 500 MeV at >= 8T)
  {
    type = "electric-energy-interface",
    name = "er-bending-magnet",
    icons = gfx.icons("er-bending-magnet", "highenergy"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.35, result = "er-bending-magnet" },
    max_health = 450,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      buffer_capacity = "2MJ",
      input_flow_limit = "2MW",
      output_flow_limit = "0W"
    },
    energy_usage = "1MW",
    energy_production = "0W",
    gui_mode = "none",
    pictures = gfx.entity_sprite_4way("er-bending-magnet", 3, 3)
  },

  -- 4. Beam Extractor (3x3 simple-entity-with-owner, taps CW 90-degree branch while passing main beam straight)
  {
    type = "simple-entity-with-owner",
    name = "er-beam-extractor",
    icons = gfx.icons("er-beam-extractor", "highenergy"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.3, result = "er-beam-extractor" },
    max_health = 400,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    picture = gfx.entity_sprite_4way("er-beam-extractor", 3, 3)
  },

  -- 5. Particle Target (3x3 void assembling-machine driven by extracted particle beam MeV & current)
  {
    type = "assembling-machine",
    name = "er-particle-target",
    icons = gfx.icons("er-particle-target", "highenergy"),
    flags = STANDARD_FLAGS,
    minable = { mining_time = 0.35, result = "er-particle-target" },
    max_health = 450,
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-particle-processing" },
    crafting_speed = 1.0,
    module_slots = 2,
    energy_usage = "1W",
    energy_source = { type = "void" },
    allowed_effects = ALLOWED_EFFECTS,
    effect_receiver = standard_effect_receiver(),
    graphics_set = gfx.crafting_graphics_set("er-particle-target", 3, 3),
    working_sound = gfx.working_sound("highenergy")
  }
})
