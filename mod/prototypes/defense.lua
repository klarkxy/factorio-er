-- Factorio: Megastructures — Powered Mechanical Defense, Cross-Weapon Synergies &
-- Lightweight Native Biter Archetypes (Issue #34)
--
-- Entities:
--   1. `er-mechanical-turret` (2x2 `ammo-turret`, W/E pass-through shaft power via `ElectricEnergySource`
--      + `energy_per_shot` topped up strictly from shaft RPM / `er-flywheel` inertia; 0W grid draw)
--   2. `er-steam-turret` (2x3 `fluid-turret`, boosted in range & pressure by open rear `er-blower` airflow)
--   3. `er-prism-tower` (2x2 8-way optical receiver/chainer: converges up to 7 incoming beams, relays
--      onward when idle, or fires converged long-range thermal/laser beam when enemies enter range)
--   4. `er-cryo-turret` (2x2 `fluid-turret` fed chilled `er-thermal-coolant <= -40 C` / `er-liquid-nitrogen`,
--      applying `er-brittle-frost` sticker: -50% speed, -8 flat & -40% physical resistance for kinetic synergy)
--   5. `er-fire-control-center` (3x3 `lamp`, 600 kW + R/G wire, links powered `radar` scouting within 128 tiles)
--   6. `er-heavy-artillery` (4x4 `artillery-turret` + co-located `er-heavy-artillery-power`, gated by power,
--      external ammo loader, and active `er-fire-control-center` + `radar` coverage)
--
-- Native Biter Archetypes (zero per-unit Lua pathfinding AI, 100% optional/disableable):
--   - `er-amphibious-biter`, `er-cliff-skirmisher`, `er-flying-spitter` (evo >= 0.65), `er-siege-behemoth` (evo >= 0.85)

local util = require("util")
local collision_mask_util = require("collision-mask-util")
local gfx = require("prototypes.sounds_and_sprites")
local catalog = require("prototypes.tech_catalog")

local STANDARD_FLAGS = { "placeable-neutral", "placeable-player", "player-creation" }
local EIGHT_WAY_FLAGS = { "placeable-neutral", "placeable-player", "player-creation", "building-direction-8-way" }

-- ============================================================================
-- 0. Wet Scrubbing Process & Helpers
-- ============================================================================
data:extend({
  {
    type = "recipe", name = "er-wet-scrubbing",
    categories = { "er-cooling-tower" }, enabled = false,
    energy_required = 10, allow_productivity = false, allow_decomposition = false,
    auto_recycle = false,
    hide_from_player_crafting = true, subgroup = "er-cryogenics",
    icons = gfx.icons("er-cooling-tower", "cryogenics"), order = "b-scrub",
    ingredients = {
      { type = "item", name = "stone", amount = 1 },
      { type = "fluid", name = "water", amount = 100 }
    },
    results = {}
  },
  { type = "collision-layer", name = "er-deep-ocean-layer" },
  { type = "collision-layer", name = "er-canal-water-layer" },
  { type = "collision-layer", name = "er-fortification-layer" }
})

local function set_icon(prototype, name)
  prototype.icon = "__engineering-revolution__/graphics/icons/" .. name .. ".png"
  prototype.icon_size = 64
  prototype.icons = nil
end

local function defensive_technology(name, art, order, prereqs, card_codes, cost, time, recipe)
  return {
    type = "technology", name = name, order = "i-er-defense-" .. order,
    icon = "__engineering-revolution__/graphics/technology/" .. art .. ".png",
    icon_size = 256, prerequisites = prereqs,
    effects = { { type = "unlock-recipe", recipe = recipe } },
    unit = { count = cost, time = time, ingredients = catalog.expand_cards(card_codes) }
  }
end

local function tint_sprite_tree(sprite, main_tint, runtime_tint)
  if type(sprite) ~= "table" then return end
  if sprite.filename or sprite.filenames or sprite.stripes then
    if not sprite.draw_as_shadow and not sprite.draw_as_glow and not sprite.draw_as_light then
      if sprite.apply_runtime_tint then
        sprite.apply_runtime_tint = nil
        sprite.tint = runtime_tint or main_tint
      else
        sprite.tint = main_tint
      end
    end
    return
  end
  for _, layer in pairs(sprite) do
    tint_sprite_tree(layer, main_tint, runtime_tint)
  end
end

local function scale_sprite_tree(node, factor)
  if type(node) ~= "table" then return end
  if node.filename or node.filenames or node.stripes then
    node.scale = (node.scale or 1.0) * factor
    if type(node.shift) == "table" then
      local sx = node.shift[1] or node.shift.x or 0
      local sy = node.shift[2] or node.shift.y or 0
      node.shift = { sx * factor, sy * factor }
    end
    return
  end
  for _, child in pairs(node) do
    scale_sprite_tree(child, factor)
  end
end

-- ============================================================================
-- 1. Pressurized Steam Turret (`er-steam-turret`) + Airflow-Boosted Draft Stream
-- ============================================================================
local jet = table.deepcopy(data.raw["fluid-turret"]["flamethrower-turret"])
jet.name = "er-steam-turret"
jet.minable = { mining_time = 0.4, result = jet.name }
jet.max_health = 350
jet.resistances = { { type = "fire", percent = 60 } }
jet.prepare_range = 26
jet.fluid_box.filter = "steam"
jet.fluid_buffer_size = 60
jet.fluid_buffer_input_flow = 0.8
jet.activation_buffer_ratio = 0.15
jet.muzzle_animation, jet.muzzle_light = nil, nil
jet.fast_replaceable_group, jet.next_upgrade = nil, nil
jet.factoriopedia_simulation = nil
jet.localised_name, jet.localised_description = nil, { "entity-description.er-steam-turret" }
set_icon(jet, jet.name)
for _, key in ipairs({
  "graphics_set", "folded_animation", "preparing_animation", "prepared_animation",
  "attacking_animation", "ending_attack_animation", "folding_animation"
}) do
  tint_sprite_tree(jet[key], { 0.64, 0.90, 1, 1 }, { 0.12, 0.80, 1, 1 })
end

local attack = jet.attack_parameters
attack.fluids = { { type = "steam" } }
attack.range, attack.min_range = 19, 4
attack.cooldown, attack.fluid_consumption = 6, 1.8
attack.fire_penalty = 0
attack.ammo_category = "er-steam"
attack.ammo_type.action.action_delivery.stream = "er-steam-jet"

local slow = table.deepcopy(data.raw.sticker["slowdown-sticker"])
slow.name = "er-condensation"
slow.animation.tint = { 0.42, 0.90, 1, 0.72 }
slow.duration_in_ticks = 75
slow.target_movement_modifier = 0.60
slow.single_particle = true

-- Standard steam stream (4..19 tiles; neither starts ground fires nor harms allies)
local stream = table.deepcopy(data.raw.stream["flamethrower-fire-stream"])
stream.name = "er-steam-jet"
stream.smoke_sources, stream.spine_animation, stream.shadow = nil, nil, nil
stream.particle = {
  filename = "__base__/graphics/entity/smoke-fast/smoke-fast.png",
  width = 50, height = 50, frame_count = 16, line_length = 16,
  tint = { 0.62, 0.91, 1, 0.88 }, scale = 0.76
}
stream.particle_horizontal_speed = 0.44
stream.particle_horizontal_speed_deviation = 0.015
stream.particle_vertical_acceleration = 0.006
stream.particle_spawn_interval = 3
stream.particle_spawn_timeout = 6
stream.particle_start_scale = 0.32
stream.particle_end_alpha = 0.74
stream.action = {
  type = "area", force = "enemy", radius = 2.7,
  action_delivery = { type = "instant", target_effects = {
    { type = "create-sticker", sticker = slow.name, show_in_tooltip = true },
    { type = "damage", damage = { type = "fire", amount = 1.3 }, apply_damage_to_trees = false }
  } }
}

-- High-velocity draft-assisted steam stream (launched when open airflow A >= 0.4 blows from behind, +35% range & pressure!)
local boosted_stream = table.deepcopy(stream)
boosted_stream.name = "er-steam-jet-boosted"
boosted_stream.particle_horizontal_speed = 0.62
boosted_stream.particle.scale = 0.88
boosted_stream.action = {
  type = "area", force = "enemy", radius = 3.2,
  action_delivery = { type = "instant", target_effects = {
    { type = "create-sticker", sticker = slow.name, show_in_tooltip = true },
    { type = "damage", damage = { type = "fire", amount = 2.4 }, apply_damage_to_trees = false }
  } }
}

local function item(name, amount) return { type = "item", name = name, amount = amount } end
local jet_item = {
  type = "item", name = jet.name, place_result = jet.name, stack_size = 50,
  subgroup = "defensive-structure", order = "b[turret]-a2[steam]", weight = 400000
}
set_icon(jet_item, jet.name)

-- ============================================================================
-- 2. Shaft-Driven Autocannon Turret (`er-mechanical-turret` — 2x2 `ammo-turret`)
--    - W/E pass-through mechanical shaft power (`input_flow_limit = "0W"` blocks electric poles!)
--    - `energy_per_shot = "4.8kJ"` topped up exclusively from shaft RPM / `er-flywheel` inertia
-- ============================================================================
local mech_turret = table.deepcopy(data.raw["ammo-turret"]["gun-turret"])
mech_turret.name = "er-mechanical-turret"
mech_turret.icon, mech_turret.icon_size = nil, nil
mech_turret.icons = gfx.icons("er-mechanical-turret", "mechanical")
mech_turret.flags = table.deepcopy(STANDARD_FLAGS)
mech_turret.minable = { mining_time = 0.4, result = "er-mechanical-turret" }
mech_turret.fast_replaceable_group = nil
mech_turret.next_upgrade = nil
mech_turret.factoriopedia_simulation = nil
mech_turret.max_health = 500
mech_turret.collision_box = { { -0.7, -0.7 }, { 0.7, 0.7 } }
mech_turret.selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } }
mech_turret.automated_ammo_count = 12
mech_turret.energy_source = {
  type = "electric",
  buffer_capacity = "20kJ",
  input_flow_limit = "0W",
  usage_priority = "secondary-input",
  render_no_power_icon = false,
  render_no_network_icon = false
}
mech_turret.energy_per_shot = "9.6kJ"
mech_turret.attack_parameters.range = 20
mech_turret.attack_parameters.cooldown = 6
mech_turret.attack_parameters.damage_modifier = 1.15

for _, key in ipairs({
  "folded_animation", "preparing_animation", "prepared_animation",
  "attacking_animation", "folding_animation"
}) do
  tint_sprite_tree(mech_turret[key], { 0.84, 0.78, 0.66, 1.0 }, { 0.78, 0.62, 0.28, 1.0 })
end
mech_turret.graphics_set = {
  base_visualisation = {
    animation = gfx.entity_sprite("er-mechanical-turret", 2, 2, { suffix = "-base" })
  }
}

-- ============================================================================
-- 3. Prism Beam Defense Tower (`er-prism-tower` — 2x2 8-Way Optical Receiver/Chainer)
-- ============================================================================
local prism_crown_sprites = {}
for d = 0, 7 do
  local sp = gfx.entity_sprite("er-prism-tower", 2, 2, { suffix = "-v" .. tostring(d), no_shadow = true })
  sp.type = "sprite"
  sp.name = "er-prism-tower-crown-" .. tostring(d)
  prism_crown_sprites[#prism_crown_sprites + 1] = sp
end

local prism_tower = {
  type = "electric-energy-interface",
  name = "er-prism-tower",
  icons = gfx.icons("er-prism-tower", "optics"),
  flags = EIGHT_WAY_FLAGS,
  minable = { mining_time = 0.35, result = "er-prism-tower" },
  max_health = 650,
  tile_width = 2,
  tile_height = 2,
  diagonal_tile_grid_size = { 2, 2 },
  collision_box = { { -0.7, -0.7 }, { 0.7, 0.7 } },
  selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
  resistances = {
    { type = "laser", percent = 70 },
    { type = "fire", percent = 60 }
  },
  energy_source = {
    type = "electric",
    usage_priority = "secondary-input",
    buffer_capacity = "100kJ",
    input_flow_limit = "0W",
    output_flow_limit = "0W",
    render_no_power_icon = false,
    render_no_network_icon = false
  },
  energy_usage = "0W",
  energy_production = "0W",
  gui_mode = "none",
  picture = gfx.entity_sprite("er-prism-tower", 2, 2)
}

-- ============================================================================
-- 4. Cryogenic Shock Turret (`er-cryo-turret` — 2x2 `fluid-turret` + `er-brittle-frost`)
--    - Requires chilled `er-thermal-coolant <= -40 C` (or `er-liquid-nitrogen`)
--    - Applies `er-brittle-frost`: -50% movement speed, -8 flat & -40% physical armor for 4 s
-- ============================================================================
local brittle_frost = table.deepcopy(data.raw.sticker["slowdown-sticker"])
brittle_frost.name = "er-brittle-frost"
brittle_frost.animation.tint = { 0.25, 0.92, 1.00, 0.88 }
brittle_frost.duration_in_ticks = 240 -- 4.0 seconds
brittle_frost.target_movement_modifier = 0.50 -- -50% movement speed
brittle_frost.single_particle = true

local cryo_stream = table.deepcopy(stream)
cryo_stream.name = "er-cryo-jet"
cryo_stream.particle = {
  filename = "__base__/graphics/entity/smoke-fast/smoke-fast.png",
  width = 50, height = 50, frame_count = 16, line_length = 16,
  tint = { 0.30, 0.90, 1.00, 0.90 }, scale = 0.72
}
cryo_stream.particle_horizontal_speed = 0.46
cryo_stream.action = {
  type = "area", force = "enemy", radius = 2.6,
  action_delivery = {
    type = "instant",
    target_effects = {
      { type = "create-sticker", sticker = "er-brittle-frost", show_in_tooltip = true },
      { type = "script", effect_id = "er-apply-brittle-frost" },
      { type = "damage", damage = { type = "electric", amount = 2.0 }, apply_damage_to_trees = false }
    }
  }
}

local base_flame_cc = data.raw["fluid-turret"]["flamethrower-turret"].circuit_connector
local cryo_turret = table.deepcopy(data.raw["fluid-turret"]["flamethrower-turret"])
cryo_turret.name = "er-cryo-turret"
cryo_turret.flags = table.deepcopy(STANDARD_FLAGS) -- 4-way cardinal 2x2 footprint
cryo_turret.circuit_connector = {
  table.deepcopy(base_flame_cc[1]),
  table.deepcopy(base_flame_cc[3]),
  table.deepcopy(base_flame_cc[5]),
  table.deepcopy(base_flame_cc[7])
}
cryo_turret.icon, cryo_turret.icon_size = nil, nil
cryo_turret.icons = gfx.icons("er-cryo-turret", "cryogenics")
cryo_turret.minable = { mining_time = 0.4, result = "er-cryo-turret" }
cryo_turret.fast_replaceable_group, cryo_turret.next_upgrade = nil, nil
cryo_turret.factoriopedia_simulation = nil
cryo_turret.max_health = 500
cryo_turret.prepare_range = 22
cryo_turret.collision_box = { { -0.7, -0.7 }, { 0.7, 0.7 } }
cryo_turret.selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } }
cryo_turret.muzzle_animation, cryo_turret.muzzle_light = nil, nil
cryo_turret.fluid_box = {
  production_type = "none",
  secondary_draw_order = 0,
  render_layer = "lower-object",
  pipe_covers = table.deepcopy(data.raw["fluid-turret"]["flamethrower-turret"].fluid_box.pipe_covers),
  volume = 100,
  pipe_connections = {
    { direction = defines.direction.west,  position = { -0.5, 0.5 } },
    { direction = defines.direction.east,  position = {  0.5, 0.5 } },
    { direction = defines.direction.south, position = { -0.5, 0.5 } }
  }
}
cryo_turret.fluid_buffer_size = 60
cryo_turret.fluid_buffer_input_flow = 1.0
cryo_turret.activation_buffer_ratio = 0.15

for _, key in ipairs({
  "graphics_set", "folded_animation", "preparing_animation", "prepared_animation",
  "attacking_animation", "ending_attack_animation", "folding_animation"
}) do
  scale_sprite_tree(cryo_turret[key], 0.78)
  tint_sprite_tree(cryo_turret[key], { 0.52, 0.86, 0.98, 1.0 }, { 0.18, 0.92, 1.00, 1.0 })
end

local cryo_fluids = { { type = "er-thermal-coolant" } }
if data.raw.fluid and data.raw.fluid["er-liquid-nitrogen"] then
  cryo_fluids[#cryo_fluids + 1] = { type = "er-liquid-nitrogen", damage_modifier = 1.5 }
end
cryo_turret.attack_parameters.fluids = cryo_fluids
cryo_turret.attack_parameters.range = 18
cryo_turret.attack_parameters.min_range = 2.5
cryo_turret.attack_parameters.cooldown = 8
cryo_turret.attack_parameters.fluid_consumption = 1.5
cryo_turret.attack_parameters.fire_penalty = 0
cryo_turret.attack_parameters.ammo_category = "er-cryo"
cryo_turret.attack_parameters.ammo_type.action.action_delivery.stream = "er-cryo-jet"

-- ============================================================================
-- 5. Modular Heavy Artillery Battery:
--    `er-fire-control-center` (3x3, 600 kW + R/G wire) + `er-heavy-artillery` (4x4)
-- ============================================================================
local base_lamp = data.raw["lamp"] and data.raw["lamp"]["small-lamp"]
local fcc_circuit_connector = base_lamp and base_lamp.circuit_connector and table.deepcopy(base_lamp.circuit_connector) or nil

local fcc_director_anim = {
  type = "animation",
  name = "er-fire-control-center-director",
  filename = "__engineering-revolution__/graphics/entity/er-fire-control-center-director.png",
  priority = "high",
  width = 192,
  height = 192,
  frame_count = 16,
  line_length = 4,
  animation_speed = 0.25,
  scale = 0.5
}

local fire_control_center = {
  type = "lamp",
  name = "er-fire-control-center",
  icons = gfx.icons("er-fire-control-center", "control"),
  flags = STANDARD_FLAGS,
  minable = { mining_time = 0.5, result = "er-fire-control-center" },
  max_health = 900,
  collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
  selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
  resistances = {
    { type = "physical", decrease = 8, percent = 30 },
    { type = "explosion", decrease = 12, percent = 35 },
    { type = "fire", percent = 75 }
  },
  always_on = true,
  energy_source = {
    type = "electric",
    usage_priority = "secondary-input",
    buffer_capacity = "1.2MJ"
  },
  energy_usage_per_tick = "600kW",
  light = { intensity = 0.35, size = 8, color = { r = 0.45, g = 0.85, b = 1.0 } },
  picture_off = gfx.entity_sprite("er-fire-control-center", 3, 3, { suffix = "-off" }),
  picture_on = gfx.entity_sprite("er-fire-control-center", 3, 3),
  circuit_connector = fcc_circuit_connector,
  circuit_wire_max_distance = 14
}

local heavy_artillery = table.deepcopy(data.raw["artillery-turret"]["artillery-turret"])
heavy_artillery.name = "er-heavy-artillery"
heavy_artillery.icon, heavy_artillery.icon_size = nil, nil
heavy_artillery.icons = gfx.icons("er-heavy-artillery", "metallurgy")
heavy_artillery.minable = { mining_time = 0.8, result = "er-heavy-artillery" }
heavy_artillery.fast_replaceable_group = nil
heavy_artillery.next_upgrade = nil
heavy_artillery.factoriopedia_simulation = nil
heavy_artillery.max_health = 3200
heavy_artillery.collision_box = { { -1.7, -1.7 }, { 1.7, 1.7 } }
heavy_artillery.selection_box = { { -2.0, -2.0 }, { 2.0, 2.0 } }
heavy_artillery.automated_ammo_count = 5
heavy_artillery.ammo_stack_limit = 20
heavy_artillery.turret_rotation_speed = 0.0014
heavy_artillery.manual_range_modifier = 2.5

for _, key in ipairs({ "base_picture", "cannon_barrel_pictures", "cannon_base_pictures" }) do
  scale_sprite_tree(heavy_artillery[key], 1.30)
  tint_sprite_tree(heavy_artillery[key], { 0.78, 0.76, 0.72, 1.0 }, { 0.82, 0.64, 0.28, 1.0 })
end
if type(heavy_artillery.base_shift) == "table" then
  local bx = heavy_artillery.base_shift[1] or heavy_artillery.base_shift.x or 0
  local by = heavy_artillery.base_shift[2] or heavy_artillery.base_shift.y or 0
  heavy_artillery.base_shift = { bx * 1.30, by * 1.30 }
end

local heavy_artillery_power = {
  type = "electric-energy-interface",
  name = "er-heavy-artillery-power",
  icons = gfx.icons("er-heavy-artillery", "metallurgy"),
  localised_name = { "entity-name.er-heavy-artillery" },
  flags = {
    "placeable-off-grid",
    "not-on-map",
    "not-blueprintable",
    "not-deconstructable",
    "hide-alt-info"
  },
  hidden = true,
  hidden_in_factoriopedia = true,
  selectable_in_game = false,
  max_health = 100,
  collision_mask = { layers = {} },
  collision_box = { { -0.2, -0.2 }, { 0.2, 0.2 } },
  selection_box = { { -0.2, -0.2 }, { 0.2, 0.2 } },
  energy_source = {
    type = "electric",
    usage_priority = "secondary-input",
    buffer_capacity = "1MJ",
    input_flow_limit = "1.5MW",
    output_flow_limit = "0W"
  },
  energy_usage = "500kW",
  energy_production = "0W",
  gui_mode = "none",
  picture = util.empty_sprite()
}

-- ============================================================================
-- 6. Custom Ammunition & Crowd-Control Ordnance (Preserved from v0.1.0)
-- ============================================================================
local ammo = table.deepcopy(data.raw.ammo["piercing-rounds-magazine"])
ammo.name, ammo.order = "er-induction-magazine", "a[basic-clips]-bb[induction]"
set_icon(ammo, ammo.name)
local impacts = ammo.ammo_type.action.action_delivery.target_effects
for _, effect in ipairs(impacts) do
  if effect.type == "damage" then effect.damage.amount = 11 end
end
impacts[#impacts + 1] = { type = "damage", damage = { amount = 5, type = "electric" } }

local roll_icons = { { icon = data.raw.ammo["piercing-rounds-magazine"].icon, icon_size = 64 } }
local badge = gfx.icons("er-rolling-mill")[1]
badge.scale, badge.shift = 0.22, { 8, 8 }
roll_icons[2] = badge

data:extend(prism_crown_sprites)
data:extend({
  { type = "ammo-category", name = "er-steam", icon = jet.icon, icon_size = 64 },
  { type = "ammo-category", name = "er-cryo", icons = gfx.icons("er-cryo-turret", "cryogenics") },
  slow, stream, boosted_stream, jet_item, jet,
  mech_turret,
  prism_tower,
  brittle_frost, cryo_stream, cryo_turret,
  fcc_director_anim, fire_control_center,
  heavy_artillery, heavy_artillery_power,
  ammo,
  {
    type = "recipe", name = jet.name, enabled = false, energy_required = 6,
    ingredients = { item("iron-plate", 20), item("pipe", 8), item("iron-gear-wheel", 8), item("er-heat-pipe", 2) },
    results = { item(jet.name, 1) }
  },
  {
    type = "recipe", name = "er-roll-piercing-rounds", enabled = false,
    categories = { "er-rolling" }, energy_required = 6, icons = roll_icons,
    subgroup = "er-metallurgy", order = "d-roll-04", allow_decomposition = false,
    auto_recycle = false,
    ingredients = {
      item("firearm-magazine", 4), item("copper-plate", 3),
      { type = "fluid", name = "er-molten-steel", amount = 12 }
    },
    results = { item("piercing-rounds-magazine", 4) }
  },
  {
    type = "recipe", name = ammo.name, enabled = false,
    categories = { "er-magnetic-sorting" }, energy_required = 8, allow_productivity = true,
    ingredients = {
      item("piercing-rounds-magazine", 4), item("er-superconducting-wire", 2), item("advanced-circuit", 1)
    },
    results = { item(ammo.name, 4) }
  },
  defensive_technology("er-ammunition-rolling", "er-tech-metallurgy", "b",
    { "er-continuous-metallurgy", "er-early-defense" }, "MAT", 80, 20, "er-roll-piercing-rounds"),
  defensive_technology("er-induction-ammunition", ammo.name, "c",
    { "er-superconductivity", "er-early-defense" }, "MAE", 220, 25, ammo.name)
})

local pulse = table.deepcopy(data.raw.ammo["explosive-rocket"])
pulse.name, pulse.order = "er-pulse-rocket", "d[rocket-launcher]-bb[pulse]"
pulse.ammo_type.action.action_delivery.projectile = "er-pulse-projectile"
pulse.ammo_type.range_modifier = 1.25
pulse.stack_size = 50
set_icon(pulse, pulse.name)

local projectile = table.deepcopy(data.raw.projectile["explosive-rocket"])
projectile.name = "er-pulse-projectile"
projectile.action = {
  {
    type = "direct", action_delivery = { type = "instant", target_effects = {
      { type = "script", effect_id = "er-pulse-ring" },
      { type = "create-entity", entity_name = "big-explosion", only_when_visible = true }
    } }
  },
  {
    type = "area", radius = 9, force = "enemy",
    action_delivery = { type = "instant", target_effects = {
      { type = "damage", damage = { amount = 180, type = "electric" } },
      { type = "create-sticker", sticker = "er-pulse-drag", show_in_tooltip = true }
    } }
  },
  {
    type = "area", radius = 3, force = "enemy",
    action_delivery = { type = "instant", target_effects = {
      { type = "damage", damage = { amount = 320, type = "electric" } }
    } }
  }
}
local drag = table.deepcopy(slow)
drag.name, drag.duration_in_ticks, drag.target_movement_modifier = "er-pulse-drag", 180, 0.3
drag.animation.tint = { 0.42, 0.65, 1, 0.90 }
data:extend({
  drag, projectile, pulse,
  {
    type = "recipe", name = pulse.name, enabled = false,
    categories = { "er-particle-processing" }, energy_required = 10,
    ingredients = {
      item("rocket", 4), item("er-high-energy-matrix", 1),
      item("er-superconducting-wire", 4), item("processing-unit", 1)
    },
    results = { item(pulse.name, 4) }
  },
  defensive_technology("er-pulse-rocketry", pulse.name, "d",
    { "er-particle-acceleration", "rocketry", "er-early-defense" }, "MAHE", 320, 30, pulse.name)
})

-- ============================================================================
-- 7. Four Lightweight Native Biter Archetypes (Zero Per-Unit Lua Pathfinding AI)
--    100% Optional/Disableable via standard Map Gen Enemy Settings; 0 biter drops required!
-- ============================================================================
local function make_biter_unit(base_name, new_name, tint_a, tint_b, scale_mult)
  local u = table.deepcopy(data.raw.unit[base_name])
  u.name = new_name
  u.factoriopedia_simulation = nil
  u.icon, u.icon_size = nil, nil
  u.icons = {
    {
      icon = data.raw.unit[base_name].icon or "__base__/graphics/icons/medium-biter.png",
      icon_size = data.raw.unit[base_name].icon_size or 64,
      tint = tint_a
    }
  }
  if scale_mult and math.abs(scale_mult - 1.0) > 0.01 then
    scale_sprite_tree(u.run_animation, scale_mult)
    scale_sprite_tree(u.attack_parameters and u.attack_parameters.animation, scale_mult)
  end
  tint_sprite_tree(u.run_animation, tint_a, tint_b)
  if u.attack_parameters and u.attack_parameters.animation then
    tint_sprite_tree(u.attack_parameters.animation, tint_a, tint_b)
  end
  return u
end

-- 7A. Amphibious Biter (`er-amphibious-biter`):
--     Traverses shallow water AND dug `water` canals (countering 1-tile moat cheese)
--     while respecting walls, buildings, cliffs, and deep ocean (`er-deep-ocean-layer`).
local amphibious_biter = make_biter_unit(
  "medium-biter",
  "er-amphibious-biter",
  { r = 0.34, g = 0.82, b = 0.84, a = 1.0 },
  { r = 0.14, g = 0.68, b = 0.72, a = 0.90 },
  0.95
)
amphibious_biter.order = "b-a-b2[er-amphibious-biter]"
amphibious_biter.max_health = 95
amphibious_biter.movement_speed = 0.22
-- Zero-extent pathing collision_box selects C++ contiguous tile+layer pathfinder (bypassing coarse
-- chunk obstacle squares that hardcode water/cliffs) while preserving full sticker_box & selection_box!
amphibious_biter.collision_box = { { 0, 0 }, { 0, 0 } }
amphibious_biter.sticker_box = { { -0.35, -0.35 }, { 0.35, 0.35 } }
amphibious_biter.resistances = {
  { type = "physical", decrease = 4, percent = 10 },
  { type = "fire", percent = 35 },
  { type = "electric", percent = -25 } -- Wet hide vulnerable to induction rounds & arc pulse!
}
amphibious_biter.collision_mask = {
  layers = {
    train = true,
    is_object = true,
    cliff = true,
    out_of_map = true,
    lava_tile = true,
    ["er-deep-ocean-layer"] = true
  },
  not_colliding_with_itself = true
}

-- 7B. Cliff Skirmisher (`er-cliff-skirmisher`):
--     Narrow 0.28x0.28 box + cliff-traversing mask countering 1-tile natural cliff lockouts
--     while funneled cleanly by fortified `er-rock-embankment`s, walls, and buildings.
local cliff_skirmisher = make_biter_unit(
  "medium-biter",
  "er-cliff-skirmisher",
  { r = 0.92, g = 0.62, b = 0.34, a = 1.0 },
  { r = 0.84, g = 0.44, b = 0.18, a = 0.92 },
  0.88
)
cliff_skirmisher.order = "b-a-b3[er-cliff-skirmisher]"
cliff_skirmisher.max_health = 80
cliff_skirmisher.movement_speed = 0.26
cliff_skirmisher.collision_box = { { 0, 0 }, { 0, 0 } }
cliff_skirmisher.sticker_box = { { -0.30, -0.30 }, { 0.30, 0.30 } }
cliff_skirmisher.selection_box = { { -0.45, -0.75 }, { 0.45, 0.45 } }
cliff_skirmisher.resistances = {
  { type = "physical", decrease = 2, percent = 5 },
  { type = "explosion", percent = 10 }
}
cliff_skirmisher.collision_mask = {
  layers = {
    train = true,
    out_of_map = true,
    lava_tile = true,
    ["er-canal-water-layer"] = true,
    ["er-fortification-layer"] = true
  },
  not_colliding_with_itself = true
}

-- 7C. Flying Spitter (`er-flying-spitter`):
--     High evolution (>= 0.65), low spawn weight, empty collision mask (`{ layers = {} }`),
--     low HP, countered cleanly by kinetic turrets, `er-prism-tower`, and `er-point-defense-turret`.
local flying_spitter = make_biter_unit(
  "big-spitter",
  "er-flying-spitter",
  { r = 0.62, g = 0.82, b = 1.00, a = 1.0 },
  { r = 0.42, g = 0.68, b = 0.98, a = 0.88 },
  0.84
)
flying_spitter.order = "b-b-c2[er-flying-spitter]"
flying_spitter.max_health = 110
flying_spitter.movement_speed = 0.27
flying_spitter.has_belt_immunity = true
flying_spitter.collision_box = { { 0, 0 }, { 0, 0 } }
flying_spitter.sticker_box = { { -0.35, -0.35 }, { 0.35, 0.35 } }
flying_spitter.selection_box = { { -0.65, -0.95 }, { 0.65, 0.55 } }
flying_spitter.collision_mask = { layers = {} }
flying_spitter.resistances = {
  { type = "physical", percent = -20 },
  { type = "laser", percent = -20 },
  { type = "acid", percent = 40 }
}

-- 7D. Siege Behemoth (`er-siege-behemoth`):
--     High evolution (>= 0.85), low count (`size_in_group = 12`), heavy physical armor
--     validating Cryo+Kinetic (`er-brittle-frost`), Prism Beam Convergence, or Modular Artillery
--     without UPS-killing swarm spam.
local siege_behemoth = make_biter_unit(
  "behemoth-biter",
  "er-siege-behemoth",
  { r = 0.46, g = 0.42, b = 0.40, a = 1.0 },
  { r = 0.68, g = 0.26, b = 0.18, a = 0.95 },
  1.18
)
siege_behemoth.order = "b-a-e[er-siege-behemoth]"
siege_behemoth.max_health = 4500
siege_behemoth.movement_speed = 0.14
siege_behemoth.collision_mask = collision_mask_util.get_default_mask("unit")
if siege_behemoth.ai_settings then
  siege_behemoth.ai_settings.size_in_group = 12
end
siege_behemoth.resistances = {
  { type = "physical", decrease = 16, percent = 70 },
  { type = "explosion", decrease = 12, percent = 25 },
  { type = "fire", decrease = 8, percent = 45 },
  { type = "laser", decrease = 10, percent = 25 }
}

data:extend({
  amphibious_biter,
  cliff_skirmisher,
  flying_spitter,
  siege_behemoth
})

-- Register restrained spawn weights on native enemy spawners (0 custom wave scripts!)
local biter_spawner = data.raw["unit-spawner"] and data.raw["unit-spawner"]["biter-spawner"]
if biter_spawner and type(biter_spawner.result_units) == "table" then
  biter_spawner.result_units[#biter_spawner.result_units + 1] = {
    "er-amphibious-biter",
    { { 0.0, 0.0 }, { 0.25, 0.0 }, { 0.60, 0.08 }, { 1.0, 0.08 } }
  }
  biter_spawner.result_units[#biter_spawner.result_units + 1] = {
    "er-cliff-skirmisher",
    { { 0.0, 0.0 }, { 0.30, 0.0 }, { 0.65, 0.08 }, { 1.0, 0.08 } }
  }
  biter_spawner.result_units[#biter_spawner.result_units + 1] = {
    "er-siege-behemoth",
    { { 0.0, 0.0 }, { 0.849, 0.0 }, { 0.85, 0.02 }, { 1.0, 0.06 } }
  }
end

local spitter_spawner = data.raw["unit-spawner"] and data.raw["unit-spawner"]["spitter-spawner"]
if spitter_spawner and type(spitter_spawner.result_units) == "table" then
  spitter_spawner.result_units[#spitter_spawner.result_units + 1] = {
    "er-flying-spitter",
    { { 0.0, 0.0 }, { 0.649, 0.0 }, { 0.65, 0.02 }, { 1.0, 0.05 } }
  }
end

-- ============================================================================
-- 8. Native Industrial Smelter & Distillation Pollution Baseline
-- ============================================================================
if data.raw.furnace["er-basic-smelter"] then
  data.raw.furnace["er-basic-smelter"].energy_source.emissions_per_minute = { pollution = 0.4 }
end
data.raw.furnace["er-central-smelter"].energy_source.emissions_per_minute = { pollution = 0.6 }
data.raw["assembling-machine"]["er-blast-furnace"].energy_source.emissions_per_minute = { pollution = 5 }
data.raw["assembling-machine"]["er-distillation-stage"].energy_source.emissions_per_minute = { pollution = 3 }
