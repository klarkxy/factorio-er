-- Factorio: Megastructures — 34 Finite Natural Resources & Autoplace Controls (Issue #25)
-- Keeps vanilla 6 + adds 20 new Independent resources + 8 Composite multi-mineral deposits = 34 total.
-- Strictly finite & depletable (infinite = false across all 34 resources — zero infinite deep deposits!).

local resource_autoplace = require("resource-autoplace")
local sounds = require("__base__.prototypes.entity.sounds")
local tile_sounds = require("__base__.prototypes.tile.tile-sounds")
local resource_defs = require("prototypes.resource_defs")

local function tint_sprite_tree(node, tint)
  if type(node) ~= "table" then return end
  if node.filename or node.filenames or node.stripes then
    if not node.draw_as_shadow then
      node.tint = tint
    end
  end
  for _, v in pairs(node) do
    if type(v) == "table" then
      tint_sprite_tree(v, tint)
    end
  end
end

-- ============================================================================
-- 1. Enforce Finite Depletion on Vanilla Resources (incl. crude-oil!)
-- ============================================================================
local vanilla_oil = data.raw.resource and data.raw.resource["crude-oil"]
if vanilla_oil then
  vanilla_oil.infinite = false
  vanilla_oil.minimum = nil
  vanilla_oil.normal = nil
  vanilla_oil.infinite_depletion_amount = nil
end

for _, vname in ipairs({ "iron-ore", "copper-ore", "coal", "stone", "uranium-ore" }) do
  local vres = data.raw.resource and data.raw.resource[vname]
  if vres then
    vres.infinite = false
    vres.minimum = nil
    vres.normal = nil
    vres.infinite_depletion_amount = nil
  end
end

-- ============================================================================
-- 2. Initialize Dedicated Autoplace Patch Sets in Deterministic Order
--    (Keeps vanilla "default" set isolated so candidate_spot_count never overflows!)
-- ============================================================================
for _, spec in ipairs(resource_defs.RESOURCES) do
  if not spec.vanilla then
    resource_autoplace.initialize_patch_set(spec.id, spec.has_starting == true, spec.autoplace_set)
  end
end

-- ============================================================================
-- 3. Create 28 New Autoplace Controls & 28 Finite Resource Entity Prototypes
-- ============================================================================
local controls = {}
local resources = {}

local SOLID_STAGE_COUNTS_INDEPENDENT = { 15000, 9500, 5500, 2900, 1300, 400, 150, 80 }
local SOLID_STAGE_COUNTS_COMPOSITE   = { 18000, 11500, 6800, 3600, 1600, 520, 190, 90 }

local function make_ore_sheet(sheet_name, tint, scale_mul)
  return {
    filename = "__base__/graphics/entity/" .. sheet_name .. "/" .. sheet_name .. ".png",
    priority = "extra-high",
    size = 128,
    frame_count = 8,
    variation_count = 8,
    scale = 0.5 * (scale_mul or 1.0),
    tint = tint
  }
end

local function make_solid_resource(spec)
  local is_composite = (spec.deposit_class == "composite")
  local particle = resource_defs.PARTICLE_BY_SHEET[spec.base_sheet] or "stone-particle"

  local stages
  if is_composite then
    stages = {
      sheets = {
        make_ore_sheet(spec.base_sheet, spec.tint, 1.0),
        make_ore_sheet(spec.accent_sheet or "stone", spec.accent_tint, 0.88)
      }
    }
  else
    stages = {
      sheet = make_ore_sheet(spec.base_sheet, spec.tint, 1.0)
    }
  end

  local proto = {
    type = "resource",
    name = spec.id,
    icons = resource_defs.make_resource_icons(spec),
    flags = { "placeable-neutral" },
    category = spec.category,
    subgroup = is_composite and "er-composite-resources" or "er-raw-resources",
    order = string.format("a-er-%s-%02d[%s]", is_composite and "c" or "b", spec.index, spec.id),
    infinite = false,
    map_grid = true,
    tree_removal_probability = 0.8,
    tree_removal_max_distance = 32 * 32,
    walking_sound = tile_sounds.walking.ore,
    driving_sound = tile_sounds.driving.stone,
    mining_sound = (spec.base_sheet == "stone") and sounds.mining_stone or nil,
    minable = {
      mining_particle = particle,
      mining_time = spec.mining_time or 1.0,
      result = spec.product_name
    },
    collision_box = { { -0.1, -0.1 }, { 0.1, 0.1 } },
    selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
    autoplace = resource_autoplace.resource_autoplace_settings({
      name = spec.id,
      order = is_composite and "b-c" or "b-b",
      autoplace_set_name = spec.autoplace_set,
      autoplace_control_name = spec.id,
      seed1 = spec.seed1,
      base_density = spec.base_density,
      base_spots_per_km2 = spec.spots_per_km2,
      has_starting_area_placement = spec.has_starting == true,
      regular_rq_factor_multiplier = spec.regular_rq or 1.0,
      starting_rq_factor_multiplier = spec.starting_rq or 1.1,
      candidate_spot_count = spec.candidate_spots or 48
    }),
    stage_counts = is_composite and SOLID_STAGE_COUNTS_COMPOSITE or SOLID_STAGE_COUNTS_INDEPENDENT,
    stages = stages,
    map_color = spec.map_color,
    mining_visualisation_tint = spec.tint
  }

  if spec.glow then
    proto.stages_effect = {
      sheet = {
        filename = "__base__/graphics/entity/uranium-ore/uranium-ore-glow.png",
        priority = "extra-high",
        width = 128,
        height = 128,
        frame_count = 8,
        variation_count = 8,
        scale = 0.5,
        blend_mode = "additive",
        flags = { "light" },
        tint = spec.tint
      }
    }
    proto.effect_animation_period = 5
    proto.effect_animation_period_deviation = 1
    proto.effect_darkness_multiplier = 3.2
    proto.min_effect_alpha = 0.18
    proto.max_effect_alpha = 0.30
  end

  return proto
end

local function make_fluid_or_geothermal_resource(spec)
  local base_oil = data.raw.resource["crude-oil"]
  local proto = table.deepcopy(base_oil)
  proto.name = spec.id
  proto.icon = nil
  proto.icon_size = nil
  proto.icons = resource_defs.make_resource_icons(spec)
  proto.factoriopedia_simulation = nil
  proto.created_effect = nil
  proto.category = spec.category
  proto.subgroup = "mineable-fluids"
  proto.order = string.format("c-er-%02d[%s]", spec.index, spec.id)

  -- Strictly finite & depletable!
  proto.infinite = false
  proto.minimum = nil
  proto.normal = nil
  proto.infinite_depletion_amount = nil
  proto.highlight = true
  proto.map_grid = false
  proto.map_color = spec.map_color
  proto.mining_visualisation_tint = spec.tint
  proto.resource_patch_search_radius = 12

  if spec.category == "er-geothermal" then
    -- Matches PR-1b er-geothermal-well (MiningDrill with output_fluid_box = nil, HeatEnergySource 380 °C)
    proto.minable = {
      mining_time = 1,
      results = {}
    }
  else
    proto.minable = {
      mining_time = 1,
      results = {
        {
          type = "fluid",
          name = spec.product_name,
          amount = spec.fluid_amount or 10
        }
      }
    }
  end

  proto.autoplace = resource_autoplace.resource_autoplace_settings({
    name = spec.id,
    order = "c",
    autoplace_set_name = spec.autoplace_set,
    autoplace_control_name = spec.id,
    seed1 = spec.seed1,
    base_density = spec.base_density,
    base_spots_per_km2 = spec.spots_per_km2,
    random_probability = spec.random_probability or (1 / 36),
    random_spot_size_minimum = 1,
    random_spot_size_maximum = 1,
    additional_richness = spec.additional_richness or 24000,
    has_starting_area_placement = spec.has_starting == true,
    regular_rq_factor_multiplier = spec.regular_rq or 1.0,
    starting_rq_factor_multiplier = spec.starting_rq or 1.5,
    candidate_spot_count = spec.candidate_spots or 36
  })

  tint_sprite_tree(proto.stages, spec.tint)
  if proto.stateless_visualisation then
    tint_sprite_tree(proto.stateless_visualisation, spec.plume_tint or spec.tint)
  end

  return proto
end

for _, spec in ipairs(resource_defs.RESOURCES) do
  if not spec.vanilla then
    local order_prefix = (spec.deposit_class == "composite") and "b-m" or "b-a"
    controls[#controls + 1] = {
      type = "autoplace-control",
      name = spec.id,
      localised_name = { "", "[entity=" .. spec.id .. "] ", { "entity-name." .. spec.id } },
      richness = true,
      order = string.format("%s-%02d[%s]", order_prefix, spec.index, spec.id),
      category = "resource"
    }

    if spec.category == "basic-solid" then
      resources[#resources + 1] = make_solid_resource(spec)
    else
      resources[#resources + 1] = make_fluid_or_geothermal_resource(spec)
    end
  end
end

data:extend(controls)
data:extend(resources)
