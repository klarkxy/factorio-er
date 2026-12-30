-- Factorio: Megastructures — Canonical 34 Natural Resource & Biome Definitions
-- Pure data module (safe to require in both prototype data stage and runtime control/test stage).
-- Enforces strict two-class geology (26 Independent + 8 Composite = 34 Finite Depletable Resources)
-- and declarative WORLDGEN_PROFILES separating non-SA full Nauvis from Issue #40 Space Age hooks.

local M = {}

-- 10 Canonical Nauvis Biome Regions (Master Design Spec §4.2)
M.BIOME_REGIONS = {
  { id = "starter_plains",      expr = "er_biome_starter_plains",      order = 1 },
  { id = "clustered_mountains", expr = "er_biome_clustered_mountains", order = 2 },
  { id = "karst_hills",         expr = "er_biome_karst_hills",         order = 3 },
  { id = "river_valleys",       expr = "er_biome_river_valleys",       order = 4 },
  { id = "quartz_desert",       expr = "er_biome_quartz_desert",       order = 5 },
  { id = "salt_flats",          expr = "er_biome_salt_flats",          order = 6 },
  { id = "volcanic_rift",       expr = "er_biome_volcanic_rift",       order = 7 },
  { id = "peat_swamp",          expr = "er_biome_peat_swamp",          order = 8 },
  { id = "boreal_tundra",       expr = "er_biome_boreal_tundra",       order = 9 },
  { id = "coastal_ocean",       expr = "er_biome_coastal_ocean",       order = 10 }
}

-- Particle mapping for base ore templates (note: uranium-ore uses stone-particle in base Factorio)
M.PARTICLE_BY_SHEET = {
  ["iron-ore"]    = "iron-ore-particle",
  ["copper-ore"]  = "copper-ore-particle",
  ["coal"]        = "coal-particle",
  ["stone"]       = "stone-particle",
  ["uranium-ore"] = "stone-particle"
}

-- Complete 34 Finite Natural Resources (6 Vanilla + 20 New Independent + 8 Composite)
M.RESOURCES = {
  -- ==========================================================================
  -- Core Starter Independent Resources (1..6) — Only these 6 are [CORE]
  -- ==========================================================================
  {
    index = 1, id = "iron-ore", vanilla = true, core = true,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "iron-ore",
    biomes = { "starter_plains", "karst_hills", "clustered_mountains" }
  },
  {
    index = 2, id = "copper-ore", vanilla = true, core = true,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "copper-ore",
    biomes = { "starter_plains", "karst_hills", "quartz_desert" }
  },
  {
    index = 3, id = "coal", vanilla = true, core = true,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "coal",
    biomes = { "starter_plains", "boreal_tundra", "peat_swamp" }
  },
  {
    index = 4, id = "stone", vanilla = true, core = true,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "stone",
    biomes = { "starter_plains", "karst_hills", "clustered_mountains" }
  },
  {
    index = 5, id = "crude-oil", vanilla = true, core = true,
    deposit_class = "independent", category = "basic-fluid",
    product_type = "fluid", product_name = "crude-oil",
    biomes = { "starter_plains", "quartz_desert", "coastal_ocean" }
  },
  {
    index = 6, id = "er-groundwater-well", vanilla = false, core = true,
    deposit_class = "independent", category = "basic-fluid",
    product_type = "fluid", product_name = "water", fluid_amount = 20,
    autoplace_set = "er_starter_aquifer", seed1 = 4100,
    has_starting = true, base_density = 8.5, spots_per_km2 = 2.4,
    random_probability = 1 / 18, additional_richness = 24000,
    starting_rq = 1.6, regular_rq = 1.0, candidate_spots = 32,
    map_color = { r = 0.16, g = 0.66, b = 0.96 },
    tint = { r = 0.24, g = 0.76, b = 1.00, a = 0.95 },
    plume_tint = { r = 0.60, g = 0.88, b = 1.00, a = 0.24 },
    biomes = { "starter_plains", "quartz_desert", "river_valleys" }
  },

  -- ==========================================================================
  -- New Independent Base, Refractory, Precious & Nuclear Metals (7..17)
  -- ==========================================================================
  {
    index = 7, id = "er-tin-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-tin-ore",
    base_sheet = "iron-ore", mining_time = 1.0, color_hint = "Sn",
    autoplace_set = "er_base_metals", seed1 = 4200,
    has_starting = false, base_density = 6.5, spots_per_km2 = 1.8,
    regular_rq = 1.05, candidate_spots = 48,
    map_color = { r = 0.66, g = 0.70, b = 0.64 },
    tint = { r = 0.78, g = 0.82, b = 0.75, a = 1.0 },
    biomes = { "karst_hills", "starter_plains" }
  },
  {
    index = 8, id = "er-lead-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-lead-ore",
    base_sheet = "iron-ore", mining_time = 1.0, color_hint = "Pb",
    autoplace_set = "er_base_metals", seed1 = 4200,
    has_starting = false, base_density = 6.0, spots_per_km2 = 1.7,
    regular_rq = 1.0, candidate_spots = 48,
    map_color = { r = 0.32, g = 0.34, b = 0.42 },
    tint = { r = 0.44, g = 0.47, b = 0.58, a = 1.0 },
    biomes = { "karst_hills", "clustered_mountains" }
  },
  {
    index = 9, id = "er-zinc-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-zinc-ore",
    base_sheet = "stone", mining_time = 1.0, color_hint = "Zn",
    autoplace_set = "er_base_metals", seed1 = 4200,
    has_starting = false, base_density = 6.0, spots_per_km2 = 1.7,
    regular_rq = 1.0, candidate_spots = 48,
    map_color = { r = 0.52, g = 0.68, b = 0.70 },
    tint = { r = 0.64, g = 0.84, b = 0.86, a = 1.0 },
    biomes = { "karst_hills", "river_valleys" }
  },
  {
    index = 10, id = "er-bauxite-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-bauxite-ore",
    base_sheet = "copper-ore", mining_time = 1.0, color_hint = "Al",
    autoplace_set = "er_base_metals", seed1 = 4200,
    has_starting = false, base_density = 7.0, spots_per_km2 = 1.9,
    regular_rq = 1.1, candidate_spots = 48,
    map_color = { r = 0.76, g = 0.32, b = 0.24 },
    tint = { r = 0.88, g = 0.42, b = 0.32, a = 1.0 },
    biomes = { "river_valleys", "karst_hills" }
  },
  {
    index = 11, id = "er-nickel-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-nickel-ore",
    base_sheet = "iron-ore", mining_time = 1.2, color_hint = "Ni",
    autoplace_set = "er_base_metals", seed1 = 4200,
    has_starting = false, base_density = 5.5, spots_per_km2 = 1.6,
    regular_rq = 1.0, candidate_spots = 48,
    map_color = { r = 0.48, g = 0.68, b = 0.54 },
    tint = { r = 0.62, g = 0.86, b = 0.68, a = 1.0 },
    biomes = { "clustered_mountains", "volcanic_rift" }
  },
  {
    index = 12, id = "er-titanium-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-titanium-ore",
    base_sheet = "iron-ore", mining_time = 1.5, color_hint = "Ti",
    autoplace_set = "er_refractory_nuclear", seed1 = 4300,
    has_starting = false, base_density = 4.8, spots_per_km2 = 1.4,
    regular_rq = 0.95, candidate_spots = 48,
    map_color = { r = 0.74, g = 0.78, b = 0.90 },
    tint = { r = 0.84, g = 0.88, b = 1.00, a = 1.0 },
    biomes = { "clustered_mountains", "coastal_ocean" }
  },
  {
    index = 13, id = "er-tungsten-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-tungsten-ore",
    base_sheet = "coal", mining_time = 1.8, color_hint = "W",
    autoplace_set = "er_refractory_nuclear", seed1 = 4300,
    has_starting = false, base_density = 4.2, spots_per_km2 = 1.3,
    regular_rq = 0.9, candidate_spots = 48,
    map_color = { r = 0.36, g = 0.30, b = 0.52 },
    tint = { r = 0.58, g = 0.50, b = 0.78, a = 1.0 },
    biomes = { "volcanic_rift", "clustered_mountains" }
  },
  {
    index = 14, id = "er-chromium-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-chromium-ore",
    base_sheet = "iron-ore", mining_time = 1.4, color_hint = "Cr",
    autoplace_set = "er_refractory_nuclear", seed1 = 4300,
    has_starting = false, base_density = 4.6, spots_per_km2 = 1.4,
    regular_rq = 0.95, candidate_spots = 48,
    map_color = { r = 0.28, g = 0.54, b = 0.48 },
    tint = { r = 0.42, g = 0.76, b = 0.68, a = 1.0 },
    biomes = { "clustered_mountains", "volcanic_rift" }
  },
  {
    index = 15, id = "er-gold-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-gold-ore",
    base_sheet = "copper-ore", mining_time = 1.5, color_hint = "Au",
    autoplace_set = "er_refractory_nuclear", seed1 = 4300,
    has_starting = false, base_density = 3.6, spots_per_km2 = 1.2,
    regular_rq = 0.9, candidate_spots = 48,
    map_color = { r = 0.96, g = 0.78, b = 0.18 },
    tint = { r = 1.00, g = 0.86, b = 0.24, a = 1.0 },
    biomes = { "quartz_desert", "clustered_mountains" }
  },
  {
    index = 16, id = "uranium-ore", vanilla = true, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "uranium-ore",
    biomes = { "clustered_mountains", "karst_hills" }
  },
  {
    index = 17, id = "er-thorium-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-thorium-ore",
    base_sheet = "uranium-ore", mining_time = 1.6, color_hint = "Th",
    glow = true,
    autoplace_set = "er_refractory_nuclear", seed1 = 4300,
    has_starting = false, base_density = 3.4, spots_per_km2 = 1.1,
    regular_rq = 0.9, candidate_spots = 48,
    map_color = { r = 0.54, g = 0.84, b = 0.28 },
    tint = { r = 0.76, g = 0.94, b = 0.44, a = 1.0 },
    biomes = { "clustered_mountains", "quartz_desert" }
  },

  -- ==========================================================================
  -- New Independent Non-Metal, Fluid, Geothermal & Organic Resources (18..26)
  -- ==========================================================================
  {
    index = 18, id = "er-quartz-sand", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-quartz-sand",
    base_sheet = "stone", mining_time = 0.8, color_hint = "Si",
    autoplace_set = "er_industrial_minerals", seed1 = 4400,
    has_starting = false, base_density = 7.5, spots_per_km2 = 2.0,
    regular_rq = 1.15, candidate_spots = 48,
    map_color = { r = 0.92, g = 0.90, b = 0.82 },
    tint = { r = 0.98, g = 0.96, b = 0.90, a = 1.0 },
    biomes = { "quartz_desert", "river_valleys" }
  },
  {
    index = 19, id = "er-limestone", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-limestone",
    base_sheet = "stone", mining_time = 0.9, color_hint = "Ca",
    autoplace_set = "er_industrial_minerals", seed1 = 4400,
    has_starting = false, base_density = 7.5, spots_per_km2 = 2.0,
    regular_rq = 1.15, candidate_spots = 48,
    map_color = { r = 0.82, g = 0.80, b = 0.72 },
    tint = { r = 0.90, g = 0.88, b = 0.80, a = 1.0 },
    biomes = { "karst_hills", "starter_plains" }
  },
  {
    index = 20, id = "er-graphite-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-graphite-ore",
    base_sheet = "coal", mining_time = 1.0, color_hint = "C",
    autoplace_set = "er_industrial_minerals", seed1 = 4400,
    has_starting = false, base_density = 5.5, spots_per_km2 = 1.6,
    regular_rq = 1.0, candidate_spots = 48,
    map_color = { r = 0.24, g = 0.28, b = 0.32 },
    tint = { r = 0.56, g = 0.62, b = 0.68, a = 1.0 },
    biomes = { "karst_hills", "boreal_tundra" }
  },
  {
    index = 21, id = "er-sulfur-deposit", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-sulfur-deposit",
    base_sheet = "stone", mining_time = 0.9, color_hint = "S",
    autoplace_set = "er_industrial_minerals", seed1 = 4400,
    has_starting = false, base_density = 5.2, spots_per_km2 = 1.5,
    regular_rq = 1.0, candidate_spots = 48,
    map_color = { r = 0.94, g = 0.88, b = 0.16 },
    tint = { r = 1.00, g = 0.94, b = 0.24, a = 1.0 },
    biomes = { "volcanic_rift", "peat_swamp" }
  },
  {
    index = 22, id = "er-fluorite-ore", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-fluorite-ore",
    base_sheet = "uranium-ore", mining_time = 1.1, color_hint = "F",
    autoplace_set = "er_industrial_minerals", seed1 = 4400,
    has_starting = false, base_density = 4.6, spots_per_km2 = 1.4,
    regular_rq = 0.95, candidate_spots = 48,
    map_color = { r = 0.58, g = 0.36, b = 0.86 },
    tint = { r = 0.72, g = 0.48, b = 0.98, a = 1.0 },
    biomes = { "clustered_mountains", "karst_hills" }
  },
  {
    index = 23, id = "er-natural-gas", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-fluid",
    product_type = "fluid", product_name = "er-natural-gas", fluid_amount = 15,
    autoplace_set = "er_fluid_geothermal", seed1 = 4500,
    has_starting = false, base_density = 6.5, spots_per_km2 = 1.6,
    random_probability = 1 / 36, additional_richness = 26000,
    regular_rq = 1.0, candidate_spots = 36,
    map_color = { r = 0.92, g = 0.82, b = 0.34 },
    tint = { r = 0.96, g = 0.88, b = 0.46, a = 0.92 },
    plume_tint = { r = 0.95, g = 0.92, b = 0.65, a = 0.28 },
    biomes = { "boreal_tundra", "coastal_ocean" }
  },
  {
    index = 24, id = "er-subterranean-brine", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-fluid",
    product_type = "fluid", product_name = "er-subterranean-brine", fluid_amount = 12,
    autoplace_set = "er_fluid_geothermal", seed1 = 4500,
    has_starting = false, base_density = 6.0, spots_per_km2 = 1.5,
    random_probability = 1 / 36, additional_richness = 24000,
    regular_rq = 1.0, candidate_spots = 36,
    map_color = { r = 0.48, g = 0.88, b = 0.80 },
    tint = { r = 0.56, g = 0.94, b = 0.86, a = 0.95 },
    plume_tint = { r = 0.72, g = 0.96, b = 0.90, a = 0.22 },
    biomes = { "salt_flats", "quartz_desert" }
  },
  {
    index = 25, id = "er-geothermal-vent", vanilla = false, core = false,
    deposit_class = "independent", category = "er-geothermal",
    product_type = "geothermal", product_name = nil,
    autoplace_set = "er_fluid_geothermal", seed1 = 4500,
    has_starting = false, base_density = 5.5, spots_per_km2 = 1.4,
    random_probability = 1 / 36, additional_richness = 30000,
    regular_rq = 1.0, candidate_spots = 36,
    map_color = { r = 1.00, g = 0.46, b = 0.12 },
    tint = { r = 1.00, g = 0.52, b = 0.18, a = 0.95 },
    plume_tint = { r = 1.00, g = 0.72, b = 0.45, a = 0.45 },
    biomes = { "volcanic_rift", "clustered_mountains" }
  },
  {
    index = 26, id = "er-peat-lignite", vanilla = false, core = false,
    deposit_class = "independent", category = "basic-solid",
    product_type = "item", product_name = "er-peat-lignite",
    fuel_value = "1.8MJ",
    base_sheet = "coal", mining_time = 0.8, color_hint = "Pt",
    autoplace_set = "er_industrial_minerals", seed1 = 4400,
    has_starting = false, base_density = 7.0, spots_per_km2 = 1.9,
    regular_rq = 1.15, candidate_spots = 48,
    map_color = { r = 0.36, g = 0.26, b = 0.14 },
    tint = { r = 0.62, g = 0.46, b = 0.28, a = 1.0 },
    biomes = { "peat_swamp", "boreal_tundra" }
  },

  -- ==========================================================================
  -- 8 Composite Multi-Mineral Deposits (27..34) — Associated ores folded here!
  -- ==========================================================================
  {
    index = 27, id = "er-polymetal-sulfide", vanilla = false, core = false,
    deposit_class = "composite", category = "basic-solid",
    product_type = "item", product_name = "er-polymetal-sulfide",
    base_sheet = "copper-ore", accent_sheet = "iron-ore", mining_time = 1.4, color_hint = "PM",
    autoplace_set = "er_composite_deposits", seed1 = 4600,
    has_starting = false, base_density = 7.2, spots_per_km2 = 1.6,
    regular_rq = 1.1, candidate_spots = 64,
    map_color = { r = 0.72, g = 0.50, b = 0.30 },
    tint = { r = 0.84, g = 0.58, b = 0.34, a = 1.0 },
    accent_tint = { r = 0.56, g = 0.76, b = 0.84, a = 0.85 },
    biomes = { "clustered_mountains", "karst_hills" }
  },
  {
    index = 28, id = "er-ferro-manganese-nodule", vanilla = false, core = false,
    deposit_class = "composite", category = "basic-solid",
    product_type = "item", product_name = "er-ferro-manganese-nodule",
    base_sheet = "iron-ore", accent_sheet = "coal", mining_time = 1.4, color_hint = "FM",
    autoplace_set = "er_composite_deposits", seed1 = 4600,
    has_starting = false, base_density = 6.8, spots_per_km2 = 1.5,
    regular_rq = 1.1, candidate_spots = 64,
    map_color = { r = 0.30, g = 0.36, b = 0.52 },
    tint = { r = 0.44, g = 0.52, b = 0.72, a = 1.0 },
    accent_tint = { r = 0.78, g = 0.48, b = 0.36, a = 0.85 },
    biomes = { "coastal_ocean", "peat_swamp" }
  },
  {
    index = 29, id = "er-cupro-nickel-matte-ore", vanilla = false, core = false,
    deposit_class = "composite", category = "basic-solid",
    product_type = "item", product_name = "er-cupro-nickel-matte-ore",
    base_sheet = "copper-ore", accent_sheet = "iron-ore", mining_time = 1.5, color_hint = "CN",
    autoplace_set = "er_composite_deposits", seed1 = 4600,
    has_starting = false, base_density = 6.4, spots_per_km2 = 1.4,
    regular_rq = 1.05, candidate_spots = 64,
    map_color = { r = 0.62, g = 0.64, b = 0.40 },
    tint = { r = 0.82, g = 0.56, b = 0.38, a = 1.0 },
    accent_tint = { r = 0.54, g = 0.88, b = 0.70, a = 0.85 },
    biomes = { "volcanic_rift", "clustered_mountains" }
  },
  {
    index = 30, id = "er-titanomagnetite-ore", vanilla = false, core = false,
    deposit_class = "composite", category = "basic-solid",
    product_type = "item", product_name = "er-titanomagnetite-ore",
    base_sheet = "iron-ore", accent_sheet = "stone", mining_time = 1.6, color_hint = "TM",
    autoplace_set = "er_composite_deposits", seed1 = 4600,
    has_starting = false, base_density = 6.4, spots_per_km2 = 1.4,
    regular_rq = 1.05, candidate_spots = 64,
    map_color = { r = 0.46, g = 0.50, b = 0.64 },
    tint = { r = 0.52, g = 0.58, b = 0.74, a = 1.0 },
    accent_tint = { r = 0.88, g = 0.90, b = 0.98, a = 0.85 },
    biomes = { "boreal_tundra", "clustered_mountains" }
  },
  {
    index = 31, id = "er-rare-earth-bastnasite", vanilla = false, core = false,
    deposit_class = "composite", category = "basic-solid",
    product_type = "item", product_name = "er-rare-earth-bastnasite",
    base_sheet = "uranium-ore", accent_sheet = "stone", mining_time = 1.6, color_hint = "RE",
    autoplace_set = "er_composite_deposits", seed1 = 4600,
    has_starting = false, base_density = 5.4, spots_per_km2 = 1.3,
    regular_rq = 1.0, candidate_spots = 64,
    map_color = { r = 0.82, g = 0.44, b = 0.64 },
    tint = { r = 0.92, g = 0.54, b = 0.74, a = 1.0 },
    accent_tint = { r = 0.96, g = 0.86, b = 0.44, a = 0.85 },
    biomes = { "clustered_mountains", "salt_flats" }
  },
  {
    index = 32, id = "er-pegmatite-lithium-crystal", vanilla = false, core = false,
    deposit_class = "composite", category = "basic-solid",
    product_type = "item", product_name = "er-pegmatite-lithium-crystal",
    base_sheet = "stone", accent_sheet = "uranium-ore", mining_time = 1.5, color_hint = "Li",
    autoplace_set = "er_composite_deposits", seed1 = 4600,
    has_starting = false, base_density = 5.6, spots_per_km2 = 1.3,
    regular_rq = 1.0, candidate_spots = 64,
    map_color = { r = 0.74, g = 0.62, b = 0.92 },
    tint = { r = 0.86, g = 0.74, b = 0.98, a = 1.0 },
    accent_tint = { r = 0.64, g = 0.96, b = 0.94, a = 0.85 },
    biomes = { "salt_flats", "quartz_desert" }
  },
  {
    index = 33, id = "er-phosphorite-evaporite", vanilla = false, core = false,
    deposit_class = "composite", category = "basic-solid",
    product_type = "item", product_name = "er-phosphorite-evaporite",
    base_sheet = "stone", accent_sheet = "copper-ore", mining_time = 1.2, color_hint = "PK",
    autoplace_set = "er_composite_deposits", seed1 = 4600,
    has_starting = false, base_density = 6.2, spots_per_km2 = 1.5,
    regular_rq = 1.1, candidate_spots = 64,
    map_color = { r = 0.86, g = 0.74, b = 0.56 },
    tint = { r = 0.94, g = 0.84, b = 0.66, a = 1.0 },
    accent_tint = { r = 0.96, g = 0.64, b = 0.52, a = 0.85 },
    biomes = { "salt_flats", "river_valleys" }
  },
  {
    index = 34, id = "er-oil-sand", vanilla = false, core = false,
    deposit_class = "composite", category = "basic-solid",
    product_type = "item", product_name = "er-oil-sand",
    base_sheet = "coal", accent_sheet = "stone", mining_time = 1.2, color_hint = "OS",
    autoplace_set = "er_composite_deposits", seed1 = 4600,
    has_starting = false, base_density = 7.0, spots_per_km2 = 1.6,
    regular_rq = 1.15, candidate_spots = 64,
    map_color = { r = 0.28, g = 0.22, b = 0.18 },
    tint = { r = 0.42, g = 0.34, b = 0.26, a = 1.0 },
    accent_tint = { r = 0.86, g = 0.78, b = 0.54, a = 0.80 },
    biomes = { "quartz_desert", "boreal_tundra" }
  }
}

M.RESOURCE_BY_ID = {}
M.INDEPENDENT_IDS = {}
M.COMPOSITE_IDS = {}
M.NEW_SOLID_SPECS = {}

for _, spec in ipairs(M.RESOURCES) do
  M.RESOURCE_BY_ID[spec.id] = spec
  if spec.deposit_class == "independent" then
    M.INDEPENDENT_IDS[#M.INDEPENDENT_IDS + 1] = spec.id
  else
    M.COMPOSITE_IDS[#M.COMPOSITE_IDS + 1] = spec.id
  end
  if not spec.vanilla and spec.product_type == "item" then
    M.NEW_SOLID_SPECS[#M.NEW_SOLID_SPECS + 1] = spec
  end
end

-- Build layered Factorio 2.1 64px icons distinguishing Independent vs Composite deposits
function M.make_resource_icons(spec)
  if spec.category == "basic-fluid" then
    local base_fluid_icon = "__base__/graphics/icons/crude-oil-resource.png"
    if spec.id == "er-groundwater-well" then
      return {
        { icon = base_fluid_icon, icon_size = 64, tint = spec.tint },
        { icon = "__base__/graphics/icons/fluid/water.png", icon_size = 64, scale = 0.28, shift = { 8, -8 } }
      }
    elseif spec.id == "er-natural-gas" then
      return {
        { icon = base_fluid_icon, icon_size = 64, tint = spec.tint },
        { icon = "__base__/graphics/icons/fluid/petroleum-gas.png", icon_size = 64, scale = 0.28, shift = { 8, -8 }, tint = spec.tint }
      }
    else
      return {
        { icon = base_fluid_icon, icon_size = 64, tint = spec.tint },
        { icon = "__base__/graphics/icons/stone.png", icon_size = 64, scale = 0.26, shift = { 8, -8 }, tint = spec.tint }
      }
    end
  elseif spec.category == "er-geothermal" then
    return {
      { icon = "__base__/graphics/icons/crude-oil-resource.png", icon_size = 64, tint = spec.tint },
      { icon = "__base__/graphics/icons/fluid/steam.png", icon_size = 64, scale = 0.30, shift = { 8, -8 }, tint = { r = 1.0, g = 0.78, b = 0.45, a = 1.0 } }
    }
  end

  local base_icon = "__base__/graphics/icons/" .. spec.base_sheet .. ".png"
  if spec.deposit_class == "composite" then
    local accent_icon = "__base__/graphics/icons/" .. (spec.accent_sheet or "stone") .. "-1.png"
    return {
      { icon = base_icon, icon_size = 64, tint = spec.tint },
      { icon = accent_icon, icon_size = 64, scale = 0.34, shift = { 6, 6 }, tint = spec.accent_tint }
    }
  end
  return {
    { icon = base_icon, icon_size = 64, tint = spec.tint }
  }
end

-- Declarative WORLDGEN_PROFILES (Master Design Spec §4.2 & Issue #40 Space Age Guardrail)
function M.build_worldgen_profiles(space_age_active)
  local all_resource_ids = {}
  for _, spec in ipairs(M.RESOURCES) do
    all_resource_ids[#all_resource_ids + 1] = spec.id
  end

  local all_biome_ids = {}
  for _, b in ipairs(M.BIOME_REGIONS) do
    all_biome_ids[#all_biome_ids + 1] = b.id
  end

  if not space_age_active then
    return {
      mode = "full_nauvis",
      planets = {
        nauvis = {
          planet = "nauvis",
          active = true,
          starter_plains_radius = 192,
          mountain_cluster_min_radius = 240,
          mountain_macro_wavelength = 320,
          enabled_biomes = all_biome_ids,
          enabled_resources = all_resource_ids,
          environment = {
            wind_mult = 1.0,
            solar_mult = 1.0,
            geothermal_density = 1.0
          }
        }
      }
    }
  end

  -- Space Age Compatibility Hook (#40):
  -- Keeps Space Age's off-world planet prototypes 100% untouched (zero prototype conflicts)
  -- while preserving playable Nauvis starter plains, clustered mountains & FM resources on Nauvis,
  -- and declaring future #40 planetary environment & biome distribution targets cleanly.
  return {
    mode = "space_age_compat",
    planets = {
      nauvis = {
        planet = "nauvis",
        active = true,
        starter_plains_radius = 192,
        mountain_cluster_min_radius = 240,
        mountain_macro_wavelength = 320,
        enabled_biomes = all_biome_ids,
        enabled_resources = all_resource_ids,
        environment = {
          wind_mult = 1.0,
          solar_mult = 1.0,
          geothermal_density = 0.85
        }
      },
      vulcanus = {
        planet = "vulcanus",
        active = false, -- Reserved for future Issue #40 redistribution; untouched in SA compat mode
        candidate_biomes = { "volcanic_rift", "clustered_mountains" },
        candidate_resources = { "er-tungsten-ore", "er-sulfur-deposit", "er-geothermal-vent", "er-cupro-nickel-matte-ore" },
        environment = { wind_mult = 1.35, solar_mult = 4.0, geothermal_density = 2.5 }
      },
      fulgora = {
        planet = "fulgora",
        active = false,
        candidate_biomes = { "quartz_desert", "salt_flats" },
        candidate_resources = { "er-rare-earth-bastnasite", "er-thorium-ore", "er-pegmatite-lithium-crystal" },
        environment = { wind_mult = 1.6, solar_mult = 0.2, geothermal_density = 0.2 }
      },
      gleba = {
        planet = "gleba",
        active = false,
        candidate_biomes = { "peat_swamp", "river_valleys", "karst_hills" },
        candidate_resources = { "er-peat-lignite", "er-phosphorite-evaporite", "er-bauxite-ore", "er-ferro-manganese-nodule" },
        environment = { wind_mult = 0.9, solar_mult = 0.5, geothermal_density = 0.4 }
      },
      aquilo = {
        planet = "aquilo",
        active = false,
        candidate_biomes = { "boreal_tundra", "coastal_ocean" },
        candidate_resources = { "er-subterranean-brine", "er-natural-gas", "er-fluorite-ore" },
        environment = { wind_mult = 1.8, solar_mult = 0.05, geothermal_density = 0.3 }
      }
    }
  }
end

return M
