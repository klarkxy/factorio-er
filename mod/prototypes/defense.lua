-- Cold-side equipment starts as a wet air scrubber. The same tower can be
-- switched to heat rejection when closed coolant loops become available.
local gfx = require("prototypes.sounds_and_sprites")

data:extend({
  {
    type = "technology", name = "er-industrial-ventilation",
    icons = gfx.tech_icons("er-tech-pneumatic", "pneumatic"),
    prerequisites = { "er-electrification", "er-pneumatics" },
    effects = {
      { type = "unlock-recipe", recipe = "er-cooling-tower" },
      { type = "unlock-recipe", recipe = "er-wet-scrubbing" }
    },
    unit = {
      count = 40, time = 15,
      ingredients = { { "automation-science-pack", 1 }, { "logistic-science-pack", 1 } }
    },
    order = "b-er-2b[ventilation]"
  },
  {
    type = "recipe", name = "er-wet-scrubbing",
    categories = { "er-cooling-tower" }, enabled = false,
    energy_required = 10, allow_productivity = false, allow_decomposition = false,
    hide_from_player_crafting = true, subgroup = "er-cryogenics",
    icons = gfx.icons("er-cooling-tower", "cryogenics"), order = "b-scrub",
    ingredients = {
      { type = "item", name = "stone", amount = 1 },
      { type = "fluid", name = "water", amount = 100 }
    },
    results = {}
  }
})

-- The game handles aiming, collision, ammo consumption and kill credit.
-- No scripted damage loop or artificial waves in freeplay.
local function set_icon(prototype, name)
  prototype.icon = "__engineering-revolution__/graphics/icons/" .. name .. ".png"
  prototype.icon_size = 64
  prototype.icons = nil
end

local function defensive_technology(name, art, order, prereqs, packs, cost, time, recipe)
  local ingredients = {}
  for _, pack in ipairs(packs) do
    ingredients[#ingredients + 1] = { pack, 1 }
  end
  return {
    type = "technology", name = name, order = "i-er-defense-" .. order,
    icon = "__engineering-revolution__/graphics/technology/" .. art .. ".png",
    icon_size = 256, prerequisites = prereqs,
    effects = { { type = "unlock-recipe", recipe = recipe } },
    unit = { count = cost, time = time, ingredients = ingredients }
  }
end

local red, green, blue = "automation-science-pack", "logistic-science-pack", "chemical-science-pack"
local grey, field = "military-science-pack", "er-engineering-data"

-- Retain the native animated gun mount and the matching eight-direction
-- fluid connections. Ice-blue metal and condensation distinguish the nozzle.
local function frost_tint(sprite)
  if type(sprite) ~= "table" then return end
  if sprite.filename or sprite.filenames or sprite.stripes then
    if not sprite.draw_as_shadow and not sprite.draw_as_glow then
      if sprite.apply_runtime_tint then
        sprite.apply_runtime_tint = nil
        sprite.tint = { 0.12, 0.80, 1, 1 }
      else
        sprite.tint = { 0.64, 0.90, 1, 1 }
      end
    end
    return
  end
  for _, layer in pairs(sprite) do frost_tint(layer) end
end

local jet = table.deepcopy(data.raw["fluid-turret"]["flamethrower-turret"])
jet.name = "er-steam-turret"
jet.minable = { mining_time = 0.4, result = jet.name }
jet.max_health = 350
jet.resistances = { { type = "fire", percent = 60 } }
jet.prepare_range = 23
jet.fluid_box.filter = "steam"
jet.fluid_buffer_size = 60
jet.fluid_buffer_input_flow = 0.8
jet.activation_buffer_ratio = 0.15
jet.muzzle_animation, jet.muzzle_light = nil, nil
jet.fast_replaceable_group, jet.next_upgrade = nil, nil
jet.localised_name, jet.localised_description = nil, { "entity-description.er-steam-turret" }
set_icon(jet, jet.name)
for _, key in ipairs({
  "graphics_set", "folded_animation", "preparing_animation", "prepared_animation",
  "attacking_animation", "ending_attack_animation", "folding_animation"
}) do
  frost_tint(jet[key])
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

-- One impact per packet. The cloud neither starts fires nor wets allied units.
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

local function item(name, amount) return { type = "item", name = name, amount = amount } end
local jet_item = {
  type = "item", name = jet.name, place_result = jet.name, stack_size = 50,
  subgroup = "defensive-structure", order = "b[turret]-a2[steam]", weight = 400000
}
set_icon(jet_item, jet.name)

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
badge.scale, badge.shift = 0.22, {8, 8}
roll_icons[2] = badge
data:extend({
  { type = "ammo-category", name = "er-steam", icon = jet.icon, icon_size = 64 },
  slow, stream, jet_item, jet, ammo,
  {
    type = "recipe", name = jet.name, enabled = false, energy_required = 6,
    ingredients = { item("iron-plate", 20), item("pipe", 8), item("iron-gear-wheel", 8), item("er-heat-pipe", 2) },
    results = { item(jet.name, 1) }
  },
  {
    type = "recipe", name = "er-roll-piercing-rounds", enabled = false,
    categories = {"er-rolling"}, energy_required = 6, icons = roll_icons,
    subgroup = "er-metallurgy", order = "d-roll-04", allow_decomposition = false,
    ingredients = {
      item("firearm-magazine", 4), item("copper-plate", 3),
      {type = "fluid", name = "er-molten-steel", amount = 12}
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
  defensive_technology("er-steam-defense", jet.name, "a", { "er-steam-power", "gun-turret" },
    {red}, 25, 15, jet.name),
  defensive_technology("er-ammunition-rolling", "er-tech-metallurgy", "b",
    { "er-continuous-metallurgy", "military-2" }, {red, green}, 80, 20, "er-roll-piercing-rounds"),
  defensive_technology("er-induction-ammunition", ammo.name, "c",
    { "er-electromagnetism", "military-3" }, {red, green, grey, blue}, 300, 25, ammo.name)
})

-- A directable crowd-control alternative to explosives. The two concentric
-- hits share an impact tick. Only the enemy force receives either hit.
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
    { "er-particle-acceleration", "rocketry" }, {red, green, grey, blue, field}, 600, 30, pulse.name)
})

-- Native emissions scale with actual energy use. Extra burner fuel consumed
-- outside the engine and void-powered mechanical work are metered at runtime.
if data.raw.furnace["er-basic-smelter"] then
  data.raw.furnace["er-basic-smelter"].energy_source.emissions_per_minute = { pollution = 0.4 }
end
data.raw.furnace["er-central-smelter"].energy_source.emissions_per_minute = { pollution = 0.6 }
data.raw["assembling-machine"]["er-blast-furnace"].energy_source.emissions_per_minute = { pollution = 5 }
data.raw["assembling-machine"]["er-distillation-stage"].energy_source.emissions_per_minute = { pollution = 3 }
