-- Factorio: Megastructures — 4 Reversible Terrain Editing Tools (Issue #25)
--   1. Blast Mountain: `cliff-explosives` (Nauvis-accessible; destroys natural `cliff` + `er-rock-embankment`)
--   2. Build Mountain: `er-rock-embankment` (`2x2` 4000-HP natural rock ridge; blocks biters, vehicles & open airflow)
--   3. Fill Water:     `landfill` (converts `water` / `water-shallow` back to buildable ground)
--   4. Dig Canal:      `er-canal-excavator-charge` (capsule excavating unoccupied ground -> `water-shallow` / `water`)

local sounds = require("__base__.prototypes.entity.sounds")
local item_sounds = require("__base__.prototypes.item_sounds")

-- ============================================================================
-- 1. Build Mountain: `er-rock-embankment` (2x2 High-Mass Natural Rock Ridge)
-- ============================================================================
local huge_rock = data.raw["simple-entity"] and data.raw["simple-entity"]["huge-rock"]

local embankment_pictures = {}
if huge_rock and huge_rock.pictures then
  for i, pic in ipairs(huge_rock.pictures) do
    local p = table.deepcopy(pic)
    p.scale = (p.scale or 0.5) * 0.72
    if p.shift then
      p.shift = { p.shift[1] * 0.45, p.shift[2] * 0.45 }
    end
    embankment_pictures[i] = p
  end
else
  embankment_pictures[1] = {
    filename = "__base__/graphics/icons/huge-rock.png",
    width = 64,
    height = 64,
    scale = 1.0
  }
end

local embankment_icons = {
  { icon = "__base__/graphics/icons/huge-rock.png", icon_size = 64 },
  { icon = "__base__/graphics/icons/concrete.png", icon_size = 64, scale = 0.28, shift = { 8, 8 } }
}

local er_rock_embankment_entity = {
  type = "simple-entity-with-owner",
  name = "er-rock-embankment",
  icons = table.deepcopy(embankment_icons),
  flags = { "placeable-neutral", "placeable-player", "player-creation" },
  minable = {
    mining_particle = "stone-particle",
    mining_time = 3.0,
    result = "er-rock-embankment"
  },
  max_health = 4000,
  collision_box = { { -0.92, -0.92 }, { 0.92, 0.92 } },
  selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } },
  damaged_trigger_effect = huge_rock and table.deepcopy(huge_rock.damaged_trigger_effect) or nil,
  dying_trigger_effect = huge_rock and table.deepcopy(huge_rock.dying_trigger_effect) or nil,
  mining_sound = sounds.mining_stone,
  mined_sound = sounds.deconstruct_bricks(1.0),
  impact_category = "stone",
  render_layer = "object",
  map_color = { 129, 105, 78 },
  resistances = {
    { type = "fire", percent = 100 },
    { type = "physical", decrease = 15, percent = 50 },
    { type = "acid", percent = 70 },
    { type = "impact", decrease = 40, percent = 75 },
    { type = "explosion", percent = 20 }
  },
  pictures = embankment_pictures
}

local er_rock_embankment_item = {
  type = "item",
  name = "er-rock-embankment",
  icons = table.deepcopy(embankment_icons),
  subgroup = "er-terrain",
  order = "a[er-rock-embankment]",
  place_result = "er-rock-embankment",
  inventory_move_sound = item_sounds.brick_inventory_move,
  pick_sound = item_sounds.brick_inventory_pickup,
  drop_sound = item_sounds.brick_inventory_move,
  stack_size = 50,
  weight = 20 * kg
}

local er_rock_embankment_recipe = {
  type = "recipe",
  name = "er-rock-embankment",
  enabled = false,
  energy_required = 2.0,
  ingredients = {
    { type = "item", name = "stone", amount = 20 },
    { type = "item", name = "concrete", amount = 5 }
  },
  results = {
    { type = "item", name = "er-rock-embankment", amount = 1 }
  },
  subgroup = "er-terrain",
  order = "a[er-rock-embankment]"
}

-- ============================================================================
-- 2. Dig Canal: `er-canal-excavator-charge` (Reversible against `landfill`)
-- ============================================================================
local canal_charge_icons = {
  {
    icon = "__base__/graphics/icons/cliff-explosives.png",
    icon_size = 64,
    tint = { r = 0.36, g = 0.86, b = 1.00, a = 1.0 }
  },
  {
    icon = "__base__/graphics/icons/fluid/water.png",
    icon_size = 64,
    scale = 0.30,
    shift = { 8, 8 }
  }
}

local er_canal_excavator_charge = {
  type = "capsule",
  name = "er-canal-excavator-charge",
  icons = table.deepcopy(canal_charge_icons),
  flags = { "hide-from-bonus-gui" },
  subgroup = "er-terrain",
  order = "b[er-canal-excavator-charge]",
  radius_color = { r = 0.20, g = 0.82, b = 0.98, a = 0.35 },
  capsule_action = {
    type = "throw",
    uses_stack = true,
    attack_parameters = {
      type = "projectile",
      activation_type = "throw",
      ammo_category = "grenade",
      cooldown = 12,
      range = 12,
      ammo_type = {
        target_type = "position",
        action = {
          type = "direct",
          action_delivery = {
            type = "instant",
            target_effects = {
              {
                type = "script",
                effect_id = "er-canal-excavate"
              }
            }
          }
        }
      }
    }
  },
  inventory_move_sound = item_sounds.explosive_inventory_move,
  pick_sound = item_sounds.explosive_inventory_pickup,
  drop_sound = item_sounds.explosive_inventory_move,
  stack_size = 50,
  weight = 10 * kg
}

-- Early Rank-1 mechanical/black-powder excavation recipe (pairs with early waterwheel & landfill!)
local er_canal_excavator_recipe_early = {
  type = "recipe",
  name = "er-canal-excavator-charge",
  enabled = false,
  energy_required = 2.0,
  ingredients = {
    { type = "item", name = "iron-stick", amount = 8 },
    { type = "item", name = "coal", amount = 10 },
    { type = "item", name = "stone", amount = 4 }
  },
  results = {
    { type = "item", name = "er-canal-excavator-charge", amount = 1 }
  },
  subgroup = "er-terrain",
  order = "b[er-canal-excavator-charge]-a[early]"
}

-- High-yield chemical explosives excavation recipe
local er_canal_excavator_recipe_explosive = {
  type = "recipe",
  name = "er-canal-excavator-charge-explosive",
  enabled = false,
  energy_required = 1.5,
  icons = {
    canal_charge_icons[1],
    canal_charge_icons[2],
    { icon = "__base__/graphics/icons/explosives.png", icon_size = 64, scale = 0.26, shift = { -8, 8 } }
  },
  ingredients = {
    { type = "item", name = "explosives", amount = 1 },
    { type = "item", name = "iron-plate", amount = 2 }
  },
  results = {
    { type = "item", name = "er-canal-excavator-charge", amount = 2 }
  },
  subgroup = "er-terrain",
  order = "b[er-canal-excavator-charge]-b[explosive]"
}

-- ============================================================================
-- 3. Blast Mountain: `cliff-explosives` Projectile Hook + Custom Input
--    (Allows `cliff-explosives` to blast BOTH natural `cliff` AND `er-rock-embankment`)
-- ============================================================================
local er_use_cliff_explosives_input = {
  type = "custom-input",
  name = "er-use-cliff-explosives",
  key_sequence = "",
  linked_game_control = "use-item",
  consuming = "none"
}

data:extend({
  er_rock_embankment_entity,
  er_rock_embankment_item,
  er_rock_embankment_recipe,
  er_canal_excavator_charge,
  er_canal_excavator_recipe_early,
  er_canal_excavator_recipe_explosive,
  er_use_cliff_explosives_input
})

-- Attach script detonation hook to vanilla `cliff-explosives` projectile
local cliff_proj = data.raw.projectile and data.raw.projectile["cliff-explosives"]
if cliff_proj and cliff_proj.action and cliff_proj.action[1]
  and cliff_proj.action[1].action_delivery and cliff_proj.action[1].action_delivery.target_effects then
  local effects = cliff_proj.action[1].action_delivery.target_effects
  local already = false
  for i = 1, #effects do
    if effects[i].type == "script" and effects[i].effect_id == "er-cliff-explosives-detonated" then
      already = true
      break
    end
  end
  if not already then
    effects[#effects + 1] = {
      type = "script",
      effect_id = "er-cliff-explosives-detonated"
    }
  end
end

-- ============================================================================
-- 4. Wire Unlocks into Reachable Nauvis Technologies
-- ============================================================================
local function add_tech_unlock(tech_name, recipe_name)
  local tech = data.raw.technology and data.raw.technology[tech_name]
  if not (tech and data.raw.recipe and data.raw.recipe[recipe_name]) then return end
  tech.effects = tech.effects or {}
  for i = 1, #tech.effects do
    local eff = tech.effects[i]
    if eff.type == "unlock-recipe" and eff.recipe == recipe_name then
      return
    end
  end
  tech.effects[#tech.effects + 1] = { type = "unlock-recipe", recipe = recipe_name }
end

-- Early canal digging + reversible landfill unlock in Stage 1 mechanical transmission
add_tech_unlock("er-mechanical-transmission", "er-canal-excavator-charge")
add_tech_unlock("er-mechanical-transmission", "landfill")

-- Mountain building & explosive canal digging unlock alongside cliff-explosives
add_tech_unlock("cliff-explosives", "er-rock-embankment")
add_tech_unlock("cliff-explosives", "er-canal-excavator-charge-explosive")
