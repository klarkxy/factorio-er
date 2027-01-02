-- Factorio: Megastructures — Wave 1 Core #2: Deep-Crust Borehole Core
-- Entity: er-deep-crust-borehole (7x7 assembling-machine, infinite deep crustal extraction on any land,
-- dual W/E high-torque shafts + focused optical spalling + cryogenic drilling coolant + mandatory slag/acid disposal).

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

local function make_drill_recipe_icons(primary_item, badge_item)
  local layers = {}
  local p = data.raw.item and data.raw.item[primary_item]
  if p and p.icons then
    for i = 1, #p.icons do
      layers[#layers + 1] = table.deepcopy(p.icons[i])
    end
  elseif p and p.icon then
    layers[#layers + 1] = { icon = p.icon, icon_size = p.icon_size or 64 }
  else
    layers[#layers + 1] = { icon = "__base__/graphics/icons/iron-ore.png", icon_size = 64 }
  end

  local b = data.raw.item and data.raw.item[badge_item]
  if b then
    local b_layer
    if b.icons and b.icons[1] then
      b_layer = table.deepcopy(b.icons[1])
    elseif b.icon then
      b_layer = { icon = b.icon, icon_size = b.icon_size or 64 }
    end
    if b_layer then
      b_layer.scale = 0.28
      b_layer.shift = { 8, 8 }
      layers[#layers + 1] = b_layer
    end
  end
  return layers
end

if not (data.raw["recipe-category"] and data.raw["recipe-category"]["er-deep-drilling"]) then
  data:extend({
    { type = "recipe-category", name = "er-deep-drilling" }
  })
end

local graphics_set = works_data["er-deep-crust-borehole"]
  and works.machine("er-deep-crust-borehole", 0.50)
  or works.machine("er-fusion-reactor", 0.50)

data:extend({
  {
    type = "assembling-machine",
    name = "er-deep-crust-borehole",
    icons = gfx.icons("er-deep-crust-borehole", "megacore"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 1.2, result = "er-deep-crust-borehole" },
    max_health = 4000,
    corpse = "big-remnants",
    dying_explosion = "big-explosion",
    collision_box = { { -3.2, -3.2 }, { 3.2, 3.2 } },
    selection_box = { { -3.5, -3.5 }, { 3.5, 3.5 } },
    crafting_categories = { "er-deep-drilling" },
    crafting_speed = 1.0,
    energy_usage = "6MW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 28 }
    },
    -- 5 isolated fluid boxes (North-facing canonical layout, zero fluid mixing):
    --   Box 1 (Input #1):  West center {-3, 0}  -> chilled er-thermal-coolant IN (<= 15 C / <= 0 C)
    --   Box 2 (Input #2):  South center {0, 3}  -> injection water IN
    --   Box 3 (Output #1): East center {3, 0}   -> hot er-thermal-coolant OUT (260-280 C)
    --   Box 4 (Output #2): North-West {-1, -3}  -> co-produced high-pressure steam OUT (350 C)
    --   Box 5 (Output #3): North-East {1, -3}   -> mandatory er-acid-effluent slurry OUT
    fluid_boxes = {
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -3, 0 } }
        }
      },
      {
        production_type = "input",
        volume = 2000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.south, position = { 0, 3 } }
        }
      },
      {
        production_type = "output",
        volume = 400,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.east, position = { 3, 0 } }
        }
      },
      {
        production_type = "output",
        volume = 2000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { -1, -3 } }
        }
      },
      {
        production_type = "output",
        volume = 400,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { 1, -3 } }
        }
      }
    },
    fluid_boxes_off_when_no_fluid_recipe = false,
    module_slots = 2,
    allowed_effects = FULL_EFFECTS,
    allowed_module_categories = build_module_categories({
      "er-mod-cat-bearing",
      "er-mod-cat-tooling",
      "er-mod-cat-thermal"
    }),
    effect_receiver = make_effect_receiver(),
    graphics_set = graphics_set,
    working_sound = gfx.working_sound("mechanical")
  },

  {
    type = "item",
    name = "er-deep-crust-borehole",
    icons = gfx.icons("er-deep-crust-borehole", "megacore"),
    subgroup = "er-megacores",
    order = "z-mc-02[er-deep-crust-borehole]",
    place_result = "er-deep-crust-borehole",
    stack_size = 5
  },

  {
    type = "recipe",
    name = "er-deep-crust-borehole",
    enabled = false,
    energy_required = 40.0,
    allow_productivity = false,
    ingredients = {
      { type = "item", name = "er-titanium-alloy", amount = 120 },
      { type = "item", name = "er-tungsten-carbide", amount = 80 },
      { type = "item", name = "er-precision-frame", amount = 150 },
      { type = "item", name = "er-optical-glass", amount = 40 },
      { type = "item", name = "processing-unit", amount = 80 }
    },
    results = {
      { type = "item", name = "er-deep-crust-borehole", amount = 1 }
    },
    subgroup = "er-megacores",
    order = "z-mc-02[er-deep-crust-borehole]"
  },

  -- ==========================================================================
  -- 3 Deep-Crustal Extraction Recipes (zero redundant intermediates; reuses existing ores & byproducts)
  -- ==========================================================================
  {
    type = "recipe",
    name = "er-deep-drill-ferrous-core",
    categories = { "er-deep-drilling" },
    enabled = false,
    energy_required = 6.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = make_drill_recipe_icons("iron-ore", "er-titanomagnetite-ore"),
    subgroup = "er-megacore-processes",
    order = "z-drill-01[ferrous-core]",
    ingredients = {
      { type = "fluid", name = "er-thermal-coolant", amount = 40, maximum_temperature = 15.0, fluidbox_index = 1, ignored_by_stats = 40 },
      { type = "fluid", name = "water", amount = 200, fluidbox_index = 2 }
    },
    results = {
      { type = "item", name = "iron-ore", amount = 30 },
      { type = "item", name = "er-titanomagnetite-ore", amount = 8 },
      { type = "item", name = "er-slag", amount = 18, ignored_by_productivity = 18 },
      { type = "fluid", name = "er-thermal-coolant", amount = 40, temperature = 260.0, fluidbox_index = 1, ignored_by_productivity = 40, ignored_by_stats = 40 },
      { type = "fluid", name = "steam", amount = 200, temperature = 350.0, fluidbox_index = 2, ignored_by_productivity = 200 },
      { type = "fluid", name = "er-acid-effluent", amount = 25, fluidbox_index = 3, ignored_by_productivity = 25 }
    }
  },

  {
    type = "recipe",
    name = "er-deep-drill-cupro-polymetal",
    categories = { "er-deep-drilling" },
    enabled = false,
    energy_required = 6.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = make_drill_recipe_icons("copper-ore", "er-polymetal-sulfide"),
    subgroup = "er-megacore-processes",
    order = "z-drill-02[cupro-polymetal]",
    ingredients = {
      { type = "fluid", name = "er-thermal-coolant", amount = 40, maximum_temperature = 15.0, fluidbox_index = 1, ignored_by_stats = 40 },
      { type = "fluid", name = "water", amount = 200, fluidbox_index = 2 }
    },
    results = {
      { type = "item", name = "copper-ore", amount = 28 },
      { type = "item", name = "er-polymetal-sulfide", amount = 10 },
      { type = "item", name = "er-slag", amount = 18, ignored_by_productivity = 18 },
      { type = "fluid", name = "er-thermal-coolant", amount = 40, temperature = 260.0, fluidbox_index = 1, ignored_by_productivity = 40, ignored_by_stats = 40 },
      { type = "fluid", name = "steam", amount = 200, temperature = 350.0, fluidbox_index = 2, ignored_by_productivity = 200 },
      { type = "fluid", name = "er-acid-effluent", amount = 25, fluidbox_index = 3, ignored_by_productivity = 25 }
    }
  },

  {
    type = "recipe",
    name = "er-deep-drill-rare-crust",
    categories = { "er-deep-drilling" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = make_drill_recipe_icons("er-rare-earth-bastnasite", "er-tungsten-ore"),
    subgroup = "er-megacore-processes",
    order = "z-drill-03[rare-crust]",
    ingredients = {
      { type = "fluid", name = "er-thermal-coolant", amount = 60, maximum_temperature = 0.0, fluidbox_index = 1, ignored_by_stats = 60 },
      { type = "fluid", name = "water", amount = 200, fluidbox_index = 2 }
    },
    results = {
      { type = "item", name = "er-rare-earth-bastnasite", amount = 6 },
      { type = "item", name = "er-tungsten-ore", amount = 6 },
      { type = "item", name = "er-titanium-ore", amount = 8 },
      { type = "item", name = "er-slag", amount = 24, ignored_by_productivity = 24 },
      { type = "fluid", name = "er-thermal-coolant", amount = 60, temperature = 280.0, fluidbox_index = 1, ignored_by_productivity = 60, ignored_by_stats = 60 },
      { type = "fluid", name = "steam", amount = 200, temperature = 350.0, fluidbox_index = 2, ignored_by_productivity = 200 },
      { type = "fluid", name = "er-acid-effluent", amount = 40, fluidbox_index = 3, ignored_by_productivity = 40 }
    }
  }
})
