-- Factorio: Megastructures — Wave 1 Megastructure Core #8: Heavy Shaft-Driven T5 Isothermal Forging Press
-- First dedicated T5 (>= 1100 °C) industrial consumer:
--   - 5x5 HeatEnergySource assembling-machine (750 °C min working, 1200 °C max, 12 MW, 60 MW max transfer)
--   - Dual pass-through molten metal headers (W/E at y=-1 and y=+1), N/S heat connections (x=±1, y=±2),
--     and W/E rigid mechanical drive shafts (x=±2, y=0; registered in mechanical.lua)
--   - 5 high-throughput single-stroke isothermal forging recipes (all productivity-enabled for T5 +40% bonus)

local gfx = require("prototypes.sounds_and_sprites")
local works = require("prototypes.works")
local works_data = require("prototypes.works_data")

local FULL_ALLOWED_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

local function make_effect_receiver()
  return {
    uses_local_effects = true,
    uses_module_effects = true,
    uses_beacon_effects = false,
    uses_surface_effects = true,
    speed_limits = { low = -0.98, high = 100 }
  }
end

-- Guarded recipe category creation (also registered in prototypes/categories.lua)
if not (data.raw["recipe-category"] and data.raw["recipe-category"]["er-isothermal-forging"]) then
  data:extend({ { type = "recipe-category", name = "er-isothermal-forging" } })
end

local function build_allowed_module_categories()
  local cats = {}
  local seen = {}
  for _, c in ipairs({
    "speed", "productivity", "efficiency", "quality",
    "er-mod-cat-bearing", "er-mod-cat-tooling", "er-mod-cat-thermal", "er-mod-cat-metrology"
  }) do
    if data.raw["module-category"] and data.raw["module-category"][c] and not seen[c] then
      seen[c] = true
      cats[#cats + 1] = c
    end
  end
  return (#cats > 0) and cats or nil
end

local function forging_recipe_icons(product_name)
  local item = (data.raw.item and data.raw.item[product_name])
    or (data.raw["rail-planner"] and data.raw["rail-planner"][product_name])
  local layers
  if item and item.icons then
    layers = table.deepcopy(item.icons)
  elseif item and item.icon then
    layers = { { icon = item.icon, icon_size = item.icon_size or 64 } }
  else
    layers = gfx.icons("er-forging-press", "megacore")
  end
  local badge_list = gfx.icons("er-molten-steel", "fluids")
  if badge_list and badge_list[1] then
    local badge = table.deepcopy(badge_list[1])
    badge.scale = 0.24
    badge.shift = { 8, 8 }
    layers[#layers + 1] = badge
  end
  return layers
end

local building_subgroup = (data.raw["item-subgroup"] and data.raw["item-subgroup"]["er-megacores"])
  and "er-megacores" or "er-metallurgy"
local process_subgroup = (data.raw["item-subgroup"] and data.raw["item-subgroup"]["er-megacore-processes"])
  and "er-megacore-processes" or "er-metallurgy"

local press_graphics = works_data["er-forging-press"]
  and works.machine("er-forging-press", 0.48)
  or { animation = gfx.entity_sprite("er-forging-press", 5, 5, { domain = "metallurgy" }) }

local defs = {
  -- ==========================================================================
  -- Entity: er-forging-press (5x5 Heat + Shaft + Dual Molten Header Press)
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-forging-press",
    icons = gfx.icons("er-forging-press", "megacore"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 1.0, result = "er-forging-press" },
    max_health = 1400,
    corpse = "big-remnants",
    collision_box = { { -2.2, -2.2 }, { 2.2, 2.2 } },
    selection_box = { { -2.5, -2.5 }, { 2.5, 2.5 } },
    crafting_categories = { "er-isothermal-forging" },
    crafting_speed = 1.0,
    energy_usage = "12MW",
    energy_source = {
      type = "heat",
      max_temperature = 1200,
      specific_heat = "6MJ",
      max_transfer = "60MW",
      min_working_temperature = 750,
      default_temperature = 15,
      minimum_glow_temperature = 500,
      emissions_per_minute = { pollution = 18 },
      connections = {
        { position = { -1, -2 }, direction = defines.direction.north },
        { position = {  1, -2 }, direction = defines.direction.north },
        { position = { -1,  2 }, direction = defines.direction.south },
        { position = {  1,  2 }, direction = defines.direction.south }
      }
    },
    fluid_boxes = {
      -- Input #1: Primary molten steel / iron pass-through header (West-North <-> East-North)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input-output", direction = defines.direction.west, position = { -2, -1 } },
          { flow_direction = "input-output", direction = defines.direction.east, position = {  2, -1 } }
        }
      },
      -- Input #2: Secondary molten copper pass-through header (West-South <-> East-South)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input-output", direction = defines.direction.west, position = { -2,  1 } },
          { flow_direction = "input-output", direction = defines.direction.east, position = {  2,  1 } }
        }
      }
    },
    fluid_boxes_off_when_no_fluid_recipe = false,
    allowed_effects = FULL_ALLOWED_EFFECTS,
    allowed_module_categories = build_allowed_module_categories(),
    effect_receiver = make_effect_receiver(),
    module_slots = 4,
    working_sound = gfx.working_sound("metallurgy"),
    graphics_set = press_graphics
  },

  -- ==========================================================================
  -- Building Recipe: er-forging-press (unlocked by er-megacore-isothermal-forging)
  -- ==========================================================================
  {
    type = "recipe",
    name = "er-forging-press",
    enabled = false,
    energy_required = 16.0,
    ingredients = {
      { type = "item", name = "er-superalloy-plate", amount = 80 },
      { type = "item", name = "er-titanium-alloy",   amount = 100 },
      { type = "item", name = "er-precision-frame",  amount = 100 },
      { type = "item", name = "er-heat-pipe",        amount = 60 },
      { type = "item", name = "er-bearing",          amount = 80 }
    },
    results = {
      { type = "item", name = "er-forging-press", amount = 1 }
    },
    subgroup = building_subgroup,
    order = "d[er-forging-press]"
  },

  -- ==========================================================================
  -- 5 Single-Stroke T5 Isothermal Forging Recipes (all productivity-eligible)
  -- ==========================================================================
  {
    type = "recipe",
    name = "er-forge-lds-isothermal",
    categories = { "er-isothermal-forging" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = forging_recipe_icons("low-density-structure"),
    subgroup = process_subgroup,
    order = "b-forge-01[lds]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel",  amount = 60,  fluidbox_index = 1 },
      { type = "fluid", name = "er-molten-copper", amount = 120, fluidbox_index = 2 },
      { type = "item",  name = "plastic-bar",      amount = 15 }
    },
    results = {
      { type = "item", name = "low-density-structure", amount = 10 }
    }
  },
  {
    type = "recipe",
    name = "er-forge-precision-frame-bulk",
    categories = { "er-isothermal-forging" },
    enabled = false,
    energy_required = 4.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = forging_recipe_icons("er-precision-frame"),
    subgroup = process_subgroup,
    order = "b-forge-02[precision-frame]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel", amount = 100, fluidbox_index = 1 },
      { type = "item",  name = "er-bearing",      amount = 10 }
    },
    results = {
      { type = "item", name = "er-precision-frame", amount = 10 }
    }
  },
  {
    type = "recipe",
    name = "er-forge-rail-bulk",
    categories = { "er-isothermal-forging" },
    enabled = false,
    energy_required = 3.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = forging_recipe_icons("rail"),
    subgroup = process_subgroup,
    order = "b-forge-03[rail]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel", amount = 80, fluidbox_index = 1 },
      { type = "item",  name = "stone",           amount = 20 }
    },
    results = {
      { type = "item", name = "rail", amount = 40 }
    }
  },
  {
    type = "recipe",
    name = "er-forge-rocket-stage-isothermal",
    categories = { "er-isothermal-forging" },
    enabled = false,
    energy_required = 8.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = forging_recipe_icons("er-rocket-stage"),
    subgroup = process_subgroup,
    order = "b-forge-04[rocket-stage]",
    ingredients = {
      { type = "fluid", name = "er-molten-steel",       amount = 160, fluidbox_index = 1 },
      { type = "item",  name = "er-titanium-alloy",     amount = 8 },
      { type = "item",  name = "low-density-structure", amount = 6 }
    },
    results = {
      { type = "item", name = "er-rocket-stage", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-forge-heavy-drivetrain",
    categories = { "er-isothermal-forging" },
    enabled = false,
    energy_required = 5.0,
    allow_productivity = true,
    allow_decomposition = false,
    auto_recycle = false,
    icons = forging_recipe_icons("engine-unit"),
    subgroup = process_subgroup,
    order = "b-forge-05[heavy-drivetrain]",
    ingredients = {
      { type = "item",  name = "er-superalloy-plate", amount = 8 },
      { type = "fluid", name = "er-molten-steel",     amount = 80, fluidbox_index = 1 },
      { type = "item",  name = "er-bearing",          amount = 12 }
    },
    results = {
      { type = "item", name = "er-precision-frame", amount = 16 },
      { type = "item", name = "engine-unit",        amount = 8 }
    }
  }
}

-- Placeable item definition (guarded in case items.lua ever adds it)
if not (data.raw.item and data.raw.item["er-forging-press"]) then
  defs[#defs + 1] = {
    type = "item",
    name = "er-forging-press",
    icons = gfx.icons("er-forging-press", "megacore"),
    subgroup = building_subgroup,
    order = "d[er-forging-press]",
    place_result = "er-forging-press",
    stack_size = 10
  }
end

data:extend(defs)
