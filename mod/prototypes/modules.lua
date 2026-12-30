-- Factorio: Megastructures — Issue #27 (PR-2d): Industrial Engineering Modules & Mixed-Quality Hoppers
-- 1. 5 Industrial-Identity Engineering Modules (zero wear, zero footprint/port changes, zero beacons):
--      - er-mod-high-speed-bearing  (+30% speed, +40% consumption/torque, -1.5% quality when quality active)
--      - er-mod-carbide-tooling     (+12% productivity, -15% speed, +50% consumption/torque, +15% pollution)
--      - er-mod-thermal-insulation  (-30% energy/heat draw, -25% pollution; +25% thermal/cryo retention on public vessels)
--      - er-mod-catalyst-bed        (+15% productivity, +15% speed, +30% consumption)
--      - er-mod-precision-metrology (+3.5% quality, -10% speed when quality active; +15% speed, -10% consumption in pure Base!)
-- 2. Passive public-facility cycle categories so 2-slot public engineering facilities expose module slots natively.
-- 3. Conditional hidden `er-quality-hopper*` ContainerPrototypes (active ONLY when `mods["quality"]` is loaded).

local gfx = require("prototypes.sounds_and_sprites")

local has_quality = mods and mods["quality"] ~= nil

for _, cat in ipairs({
  "er-passive-facility-drive",
  "er-electric-fan-drive",
  "er-optical-focusing"
}) do
  if not (data.raw["recipe-category"] and data.raw["recipe-category"][cat]) then
    data:extend({ { type = "recipe-category", name = cat } })
  end
end

local function hidden_cycle_recipe(name, category, icon_id, domain)
  return {
    type = "recipe",
    name = name,
    categories = { category },
    enabled = true,
    hidden = true,
    hidden_in_factoriopedia = true,
    hide_from_stats = true,
    hide_from_player_crafting = true,
    allow_decomposition = false,
    allow_productivity = false,
    auto_recycle = false,
    energy_required = 3600,
    ingredients = {},
    results = {},
    icons = gfx.icons(icon_id, domain),
    subgroup = "er-" .. domain,
    order = "z[" .. name .. "]"
  }
end

data:extend({
  -- Dedicated Modules Subgroup & 5 Discipline Module Categories
  {
    type = "item-subgroup",
    name = "er-modules",
    group = "engineering-revolution",
    order = "l2-modules"
  },
  { type = "module-category", name = "er-mod-cat-bearing"   },
  { type = "module-category", name = "er-mod-cat-tooling"   },
  { type = "module-category", name = "er-mod-cat-thermal"   },
  { type = "module-category", name = "er-mod-cat-catalyst"  },
  { type = "module-category", name = "er-mod-cat-metrology" },

  -- Hidden fixed cycles for 2-slot public engineering facilities
  hidden_cycle_recipe("er-passive-facility-cycle", "er-passive-facility-drive", "er-flywheel", "mechanical"),
  hidden_cycle_recipe("er-electric-fan-cycle", "er-electric-fan-drive", "er-electric-fan", "pneumatic"),
  hidden_cycle_recipe("er-optical-focusing-cycle", "er-optical-focusing", "er-focusing-lens", "optics"),

  -- ==========================================================================
  -- 5 Industrial-Identity Engineering Module Items (`ModulePrototype`)
  -- ==========================================================================
  {
    type = "module",
    name = "er-mod-high-speed-bearing",
    icons = gfx.icons("er-mod-high-speed-bearing", "mechanical"),
    subgroup = "er-modules",
    category = "er-mod-cat-bearing",
    tier = 1,
    order = "a-01[er-mod-high-speed-bearing]",
    stack_size = 50,
    effect = has_quality
      and { speed = 0.30, consumption = 0.40, quality = -0.015 }
      or  { speed = 0.30, consumption = 0.40 }
  },
  {
    type = "module",
    name = "er-mod-carbide-tooling",
    icons = gfx.icons("er-mod-carbide-tooling", "metallurgy"),
    subgroup = "er-modules",
    category = "er-mod-cat-tooling",
    tier = 1,
    order = "a-02[er-mod-carbide-tooling]",
    stack_size = 50,
    effect = {
      productivity = 0.12,
      speed = -0.15,
      consumption = 0.50,
      pollution = 0.15
    }
  },
  {
    type = "module",
    name = "er-mod-thermal-insulation",
    icons = gfx.icons("er-mod-thermal-insulation", "thermal"),
    subgroup = "er-modules",
    category = "er-mod-cat-thermal",
    tier = 1,
    order = "a-03[er-mod-thermal-insulation]",
    stack_size = 50,
    effect = {
      consumption = -0.30,
      pollution = -0.25
    }
  },
  {
    type = "module",
    name = "er-mod-catalyst-bed",
    icons = gfx.icons("er-mod-catalyst-bed", "chemistry"),
    subgroup = "er-modules",
    category = "er-mod-cat-catalyst",
    tier = 1,
    order = "a-04[er-mod-catalyst-bed]",
    stack_size = 50,
    effect = {
      productivity = 0.15,
      speed = 0.15,
      consumption = 0.30
    }
  },
  {
    type = "module",
    name = "er-mod-precision-metrology",
    icons = gfx.icons("er-mod-precision-metrology", "optics"),
    subgroup = "er-modules",
    category = "er-mod-cat-metrology",
    tier = 1,
    order = "a-05[er-mod-precision-metrology]",
    stack_size = 50,
    effect = has_quality
      and { quality = 0.035, speed = -0.10 }
      or  { speed = 0.15, consumption = -0.10 }
  },

  -- ==========================================================================
  -- 5 Module Crafting Recipes (unlocked by `er-industrial-modules` in tech_catalog.lua)
  --   100% strict ancestor-unlocked reusable industrial intermediates (zero oil lock!)
  -- ==========================================================================
  {
    type = "recipe",
    name = "er-mod-high-speed-bearing",
    categories = { "advanced-crafting", "er-precision-machining" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = false,
    ingredients = {
      { type = "item", name = "er-bearing", amount = 4 },
      { type = "item", name = "er-precision-frame", amount = 2 },
      { type = "item", name = "electronic-circuit", amount = 2 }
    },
    results = {
      { type = "item", name = "er-mod-high-speed-bearing", amount = 1 }
    },
    subgroup = "er-modules",
    order = "a-01[er-mod-high-speed-bearing]"
  },
  {
    type = "recipe",
    name = "er-mod-carbide-tooling",
    categories = { "advanced-crafting", "er-precision-machining" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = false,
    ingredients = {
      { type = "item", name = "steel-plate", amount = 6 },
      { type = "item", name = "er-steel-ball", amount = 4 },
      { type = "item", name = "er-precision-frame", amount = 2 },
      { type = "item", name = "electronic-circuit", amount = 2 }
    },
    results = {
      { type = "item", name = "er-mod-carbide-tooling", amount = 1 }
    },
    subgroup = "er-modules",
    order = "a-02[er-mod-carbide-tooling]"
  },
  {
    type = "recipe",
    name = "er-mod-thermal-insulation",
    categories = { "advanced-crafting", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = false,
    ingredients = {
      { type = "item", name = "stone-brick", amount = 6 },
      { type = "item", name = "er-glass-sheet", amount = 4 },
      { type = "item", name = "steel-plate", amount = 2 },
      { type = "item", name = "electronic-circuit", amount = 2 }
    },
    results = {
      { type = "item", name = "er-mod-thermal-insulation", amount = 1 }
    },
    subgroup = "er-modules",
    order = "a-03[er-mod-thermal-insulation]"
  },
  {
    type = "recipe",
    name = "er-mod-catalyst-bed",
    categories = { "advanced-crafting", "er-mechanical-crafting" },
    enabled = false,
    energy_required = 12.0,
    allow_productivity = false,
    ingredients = {
      { type = "item", name = "copper-plate", amount = 4 },
      { type = "item", name = "er-quartz-sand", amount = 4 },
      { type = "item", name = "er-electromagnetic-coil", amount = 2 },
      { type = "item", name = "electronic-circuit", amount = 2 }
    },
    results = {
      { type = "item", name = "er-mod-catalyst-bed", amount = 1 }
    },
    subgroup = "er-modules",
    order = "a-04[er-mod-catalyst-bed]"
  },
  {
    type = "recipe",
    name = "er-mod-precision-metrology",
    categories = { "advanced-crafting", "er-precision-machining" },
    enabled = false,
    energy_required = 15.0,
    allow_productivity = false,
    ingredients = {
      { type = "item", name = "er-precision-frame", amount = 2 },
      { type = "item", name = "er-glass-sheet", amount = 4 },
      { type = "item", name = "er-electromagnetic-coil", amount = 2 },
      { type = "item", name = "electronic-circuit", amount = 4 }
    },
    results = {
      { type = "item", name = "er-mod-precision-metrology", amount = 1 }
    },
    subgroup = "er-modules",
    order = "a-05[er-mod-precision-metrology]"
  }
})

-- ============================================================================
-- Conditional Mixed-Quality Input Hoppers (ONLY when `mods["quality"]` is loaded!)
-- Pure Base mode loads ZERO hopper prototypes and ZERO runtime hopper hooks.
-- ============================================================================
if has_quality then
  local HOPPER_FLAGS = {
    "placeable-off-grid",
    "not-on-map",
    "not-blueprintable",
    "not-deconstructable",
    "no-automated-item-removal",
    "hide-alt-info"
  }

  local function make_hopper_proto(name, half_extent)
    return {
      type = "container",
      name = name,
      icons = gfx.icons("er-mechanical-assembler", "mechanical"),
      hidden = true,
      hidden_in_factoriopedia = true,
      selectable_in_game = false,
      collision_mask = { layers = {} },
      collision_box = { { -half_extent, -half_extent }, { half_extent, half_extent } },
      selection_box = { { -0.1, -0.1 }, { 0.1, 0.1 } },
      inventory_size = 24,
      inventory_type = "with_filters_and_bar",
      picture = {
        filename = "__core__/graphics/empty.png",
        width = 1,
        height = 1
      },
      flags = HOPPER_FLAGS
    }
  end

  data:extend({
    -- Hidden uncraftable sentinel item used to cap unused quality overflow slots
    -- once a hopper ingredient already holds >= max(2 * amount, 4) items across qualities.
    {
      type = "item",
      name = "er-hopper-cap",
      icon = "__core__/graphics/empty.png",
      icon_size = 1,
      hidden = true,
      hidden_in_factoriopedia = true,
      stack_size = 1
    },
    make_hopper_proto("er-quality-hopper-2", 0.8), -- 2x2 machines (er-basic-smelter)
    make_hopper_proto("er-quality-hopper",   1.2), -- 3x3 machines (er-mechanical-assembler, er-central-smelter, etc.)
    make_hopper_proto("er-quality-hopper-4", 1.7)  -- 4x4 machines (er-blast-furnace)
  })
end
