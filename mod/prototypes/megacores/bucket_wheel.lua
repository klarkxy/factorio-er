-- Factorio: Megastructures — Wave 1 Core #1: Bucket-Wheel Excavator Hub
-- Entity: er-bucket-wheel-excavator (7x7 mining-drill, 35x35 coverage, 2.5 MW electric floor +
-- rigid W/E mechanical shaft drive + open-air dust suppression + adjacent water/lubricant cooling).

local gfx = require("prototypes.sounds_and_sprites")
local works = require("prototypes.works")
local works_data = require("prototypes.works_data")

local FULL_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

local function build_module_categories(extras)
  local cats = {}
  local seen = {}
  for _, c in ipairs({ "speed", "productivity", "efficiency", "quality" }) do
    if data.raw["module-category"] and data.raw["module-category"][c] and not seen[c] then
      seen[c] = true
      cats[#cats + 1] = c
    end
  end
  for _, c in ipairs(extras or {}) do
    if data.raw["module-category"] and data.raw["module-category"][c] and not seen[c] then
      seen[c] = true
      cats[#cats + 1] = c
    end
  end
  return cats
end

local function make_effect_receiver()
  return {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.98, high = 100 }
  }
end

local base_drill = data.raw["mining-drill"] and data.raw["mining-drill"]["electric-mining-drill"]

local resource_categories = { "basic-solid" }
if data.raw["resource-category"] and data.raw["resource-category"]["hard-solid"] then
  resource_categories[#resource_categories + 1] = "hard-solid"
end

local graphics_set = works_data["er-bucket-wheel-excavator"]
  and works.machine("er-bucket-wheel-excavator", 0.45)
  or works.machine("er-mechanical-drill", 0.45)

local drill_entity = {
  type = "mining-drill",
  name = "er-bucket-wheel-excavator",
  icons = gfx.icons("er-bucket-wheel-excavator", "megacore"),
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = { mining_time = 1.0, result = "er-bucket-wheel-excavator" },
  max_health = 3500,
  corpse = "big-remnants",
  dying_explosion = "big-explosion",
  collision_box = { { -3.2, -3.2 }, { 3.2, 3.2 } },
  selection_box = { { -3.5, -3.5 }, { 3.5, 3.5 } },
  resource_categories = resource_categories,
  mining_speed = 20.0,
  resource_searching_radius = 17.5, -- 35x35 full-patch giant quarry coverage
  radius_visualisation_picture = base_drill and base_drill.radius_visualisation_picture
    and table.deepcopy(base_drill.radius_visualisation_picture) or nil,
  vector_to_place_result = { 0, -3.85 }, -- North primary discharge chute
  energy_usage = "2.5MW",
  energy_source = {
    type = "electric",
    usage_priority = "secondary-input",
    emissions_per_minute = { pollution = 36 }
  },
  -- South fluid inlet {0, 3}: supports fluid-bearing deposits (e.g. uranium ore with sulfuric acid)
  -- without conflicting with adjacent bearing coolant/lubricant lines sampled at runtime.
  input_fluid_box = {
    volume = 400,
    production_type = "input",
    pipe_connections = {
      { flow_direction = "input", direction = defines.direction.south, position = { 0, 3 } }
    }
  },
  module_slots = 4,
  allowed_effects = FULL_EFFECTS,
  allowed_module_categories = build_module_categories({ "er-mod-cat-bearing", "er-mod-cat-tooling" }),
  effect_receiver = make_effect_receiver(),
  graphics_set = graphics_set,
  wet_mining_graphics_set = table.deepcopy(graphics_set),
  working_sound = gfx.working_sound("mechanical")
}

if base_drill and base_drill.circuit_connector then
  drill_entity.circuit_connector = table.deepcopy(base_drill.circuit_connector)
  drill_entity.circuit_wire_max_distance = 12
end

data:extend({
  drill_entity,

  {
    type = "item",
    name = "er-bucket-wheel-excavator",
    icons = gfx.icons("er-bucket-wheel-excavator", "megacore"),
    subgroup = "er-megacores",
    order = "z-mc-01[er-bucket-wheel-excavator]",
    place_result = "er-bucket-wheel-excavator",
    stack_size = 5
  },

  {
    type = "recipe",
    name = "er-bucket-wheel-excavator",
    enabled = false,
    energy_required = 30.0,
    allow_productivity = false,
    ingredients = {
      { type = "item", name = "steel-plate", amount = 300 },
      { type = "item", name = "er-precision-frame", amount = 120 },
      { type = "item", name = "er-bearing", amount = 120 },
      { type = "item", name = "processing-unit", amount = 60 },
      { type = "item", name = "electric-engine-unit", amount = 40 }
    },
    results = {
      { type = "item", name = "er-bucket-wheel-excavator", amount = 1 }
    },
    subgroup = "er-megacores",
    order = "z-mc-01[er-bucket-wheel-excavator]"
  }
})
