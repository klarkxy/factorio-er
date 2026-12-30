-- Engineering Revolution / Factorio: Megastructures — Open Airflow & Cooling Fin Prototypes
-- Active Entities:
--   1. er-blower (2x2 mechanical centrifugal blower -> open 4-way 2x6 plume)
--   2. er-electric-fan (2x2 250 kW electric axial fan -> open 4-way 2x8 plume)
--   3. er-cooling-fin (1x1 porous heat-pipe radiator, 50 kJ/°C, max_temp = 1200 °C)
-- Retired Prototype (kept hidden in data.raw for save-copy migration safety only):
--   - er-air-duct (piped airflow retired; never craftable and never channels airflow at runtime)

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

for _, cat in ipairs({ "er-passive-facility-drive", "er-electric-fan-drive" }) do
  if not (data.raw["recipe-category"] and data.raw["recipe-category"][cat]) then
    data:extend({ { type = "recipe-category", name = cat } })
  end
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

-- 3. ER Cooling Fin (1x1 porous heat-pipe with 50kJ specific_heat, passive + open-airflow heat rejection)
local er_cooling_fin = table.deepcopy(data.raw["heat-pipe"]["heat-pipe"])
er_cooling_fin.name = "er-cooling-fin"
er_cooling_fin.icons = gfx.icons("er-cooling-fin", "pneumatic")
er_cooling_fin.icon = nil
er_cooling_fin.icon_size = nil
er_cooling_fin.minable = { mining_time = 0.1, result = "er-cooling-fin" }
er_cooling_fin.fast_replaceable_group = "heat-pipe"
er_cooling_fin.next_upgrade = nil
er_cooling_fin.heat_buffer = {
  max_temperature = 1200,
  specific_heat = "50kJ",
  max_transfer = "24MW",
  default_temperature = 15,
  minimum_glow_temperature = 350,
  connections = {
    { position = { 0, 0 }, direction = defines.direction.north },
    { position = { 0, 0 }, direction = defines.direction.east  },
    { position = { 0, 0 }, direction = defines.direction.south },
    { position = { 0, 0 }, direction = defines.direction.west  }
  }
}

if gfx.USE_CUSTOM_SPRITES then
  local fin_sp = gfx.entity_sprite("er-cooling-fin", 1, 1)
  local fin_glow = gfx.entity_sprite("er-cooling-fin", 1, 1, {
    tint = { r = 0.55, g = 0.85, b = 1.0, a = 0.6 },
    no_shadow = true
  })
  local conn, glow = {}, {}
  for _, key in ipairs(HEAT_PIPE_SPRITE_KEYS) do
    conn[key] = table.deepcopy(fin_sp)
    glow[key] = table.deepcopy(fin_glow)
  end
  er_cooling_fin.connection_sprites = conn
  er_cooling_fin.heat_glow_sprites = glow
else
  tint_sprite_tree(er_cooling_fin.connection_sprites, { r = 0.55, g = 0.85, b = 1.0, a = 1.0 })
end

data:extend({
  -- 1. ER Blower (2x2 RPM-driven open 4-way airflow plume 2x6, 2 module slots)
  {
    type = "assembling-machine",
    name = "er-blower",
    icons = gfx.icons("er-blower", "pneumatic"),
    flags = { "placeable-neutral", "placeable-player", "player-creation", "no-automated-item-insertion", "no-automated-item-removal" },
    minable = { mining_time = 0.2, result = "er-blower" },
    max_health = 200,
    collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
    selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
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
    vector_to_place_result = { 0, -1.35 },
    graphics_set = gfx.crafting_graphics_set("er-blower", 2, 2),
    working_sound = gfx.working_sound("pneumatic")
  },

  -- 2. ER Electric Fan (2x2 electric 250kW open 4-way airflow plume 2x8, base strength 1.4, 2 module slots)
  {
    type = "assembling-machine",
    name = "er-electric-fan",
    icons = gfx.icons("er-electric-fan", "pneumatic"),
    flags = { "placeable-neutral", "placeable-player", "player-creation", "no-automated-item-insertion", "no-automated-item-removal" },
    minable = { mining_time = 0.2, result = "er-electric-fan" },
    max_health = 200,
    collision_box = { { -0.8, -0.8 }, { 0.8, 0.8 } },
    selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
    crafting_categories = { "er-electric-fan-drive" },
    fixed_recipe = "er-electric-fan-cycle",
    show_recipe_icon = false,
    show_recipe_icon_on_map = false,
    crafting_speed = 1.0,
    module_slots = 2,
    energy_usage = "250kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      buffer_capacity = "500kJ"
    },
    allowed_effects = FULL_EFFECTS,
    effect_receiver = make_effect_receiver(),
    vector_to_place_result = { 0, -1.35 },
    graphics_set = gfx.crafting_graphics_set("er-electric-fan", 2, 2),
    working_sound = gfx.working_sound("pneumatic")
  },

  -- Retired Legacy Prototype: er-air-duct (hidden & inert; airflow is strictly 4-way open-space propagation)
  {
    type = "simple-entity-with-owner",
    name = "er-air-duct",
    hidden = true,
    hidden_in_factoriopedia = true,
    icons = gfx.icons("er-air-duct", "pneumatic"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.1, result = "iron-plate", count = 1 },
    max_health = 100,
    collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    picture = gfx.entity_sprite_4way("er-air-duct", 1, 1)
  },

  er_cooling_fin
})

-- Standalone fallback items (no-op when prototypes/items.lua loads first)
for i, id in ipairs({
  "er-blower",
  "er-electric-fan",
  "er-cooling-fin"
}) do
  if not data.raw.item[id] then
    data:extend({
      {
        type = "item",
        name = id,
        icons = gfx.icons(id, "pneumatic"),
        subgroup = "er-pneumatic",
        order = string.format("c%02d[%s]", i, id),
        place_result = id,
        stack_size = 50
      }
    })
  end
end
