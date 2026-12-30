-- Factorio: Megastructures — Nauvis 10-Biome Worldgen, Starter Plains, Clustered Mountains
-- & Issue #40 Space Age Declarative WORLDGEN_PROFILES Hook (Issue #25)

local resource_defs = require("prototypes.resource_defs")

local M = {}

local SPACE_AGE_ACTIVE = (mods and mods["space-age"] ~= nil) or false
M.WORLDGEN_PROFILES = resource_defs.build_worldgen_profiles(SPACE_AGE_ACTIVE)

-- ============================================================================
-- 1. Macro Terrain, Starter Plains (r <= 192), Clustered Mountains (r > 240)
--    & 10 Biome Region Noise Expressions
-- ============================================================================
data:extend({
  -- 0.0 inside r <= 196 (entire starter plains!), smooth ramp to 1.0 by r = 244
  {
    type = "noise-expression",
    name = "er_starter_plains_mask",
    expression = "clamp((distance - 196) / 48, 0, 1)"
  },

  -- Long-wavelength (wavelength >= 320 tiles) macro mountain ridge field
  {
    type = "noise-expression",
    name = "er_mountain_ridge_raw",
    expression = "1 - abs(multioctave_noise{x = x,\z
                                            y = y,\z
                                            seed0 = map_seed,\z
                                            seed1 = 2501,\z
                                            octaves = 3,\z
                                            persistence = 0.45,\z
                                            input_scale = nauvis_segmentation_multiplier / 320})"
  },
  {
    type = "noise-expression",
    name = "er_mountain_ridge_smooth",
    expression = "1 - abs(multioctave_noise{x = x,\z
                                            y = y,\z
                                            seed0 = map_seed,\z
                                            seed1 = 2501,\z
                                            octaves = 2,\z
                                            persistence = 0.38,\z
                                            input_scale = nauvis_segmentation_multiplier / 320})"
  },
  {
    type = "noise-expression",
    name = "er_mountain_ridge_field",
    expression = "er_starter_plains_mask * clamp((er_mountain_ridge_raw - 0.12) / 0.88, 0, 1)"
  },

  -- Wide strategic mountain passes (~260-tile spacing) so mountain belts form
  -- meaningful tactical chokepoints without sealing continents completely
  {
    type = "noise-expression",
    name = "er_mountain_pass_cutout",
    expression = "abs(multioctave_noise{x = x,\z
                                        y = y,\z
                                        seed0 = map_seed,\z
                                        seed1 = 2509,\z
                                        octaves = 2,\z
                                        persistence = 0.5,\z
                                        input_scale = nauvis_segmentation_multiplier / 260})"
  },

  -- Macro navigable river-valley & lake-basin ribbons outside starter plains
  {
    type = "noise-expression",
    name = "er_river_ribbon_field",
    expression = "er_starter_plains_mask * clamp(1 - 6.5 * abs(multioctave_noise{x = x,\z
                                                                                 y = y,\z
                                                                                 seed0 = map_seed,\z
                                                                                 seed1 = 2517,\z
                                                                                 octaves = 3,\z
                                                                                 persistence = 0.45,\z
                                                                                 input_scale = nauvis_segmentation_multiplier / 380}), 0, 1)"
  },

  -- Macro tectonic volcanic-rift & thermal-anomaly field
  {
    type = "noise-expression",
    name = "er_volcanic_tectonic_field",
    expression = "er_starter_plains_mask * clamp(0.5 + multioctave_noise{x = x,\z
                                                                         y = y,\z
                                                                         seed0 = map_seed,\z
                                                                         seed1 = 2531,\z
                                                                         octaves = 3,\z
                                                                         persistence = 0.5,\z
                                                                         input_scale = 1 / 420}, 0, 1)"
  },

  -- Macro boreal / arid climate axis
  {
    type = "noise-expression",
    name = "er_climate_cold_field",
    expression = "er_starter_plains_mask * clamp(0.48 + multioctave_noise{x = x,\z
                                                                          y = y,\z
                                                                          seed0 = map_seed,\z
                                                                          seed1 = 2543,\z
                                                                          octaves = 2,\z
                                                                          persistence = 0.5,\z
                                                                          input_scale = 1 / 520}, 0, 1)"
  },

  -- ==========================================================================
  -- Nauvis Elevation: >= 90-98% continuous buildable starter plains (r <= 192),
  -- compact starter pond, navigable outer river/coastal basins, elevated ridges
  -- ==========================================================================
  {
    type = "noise-expression",
    name = "er_elevation_nauvis",
    expression = "if(var('control:water:size') > 0, min(starter_safe_continent, compact_starting_lake), starter_safe_continent)",
    local_expressions = {
      base_continent = "elevation_nauvis_function(0.35 * nauvis_hills_plateaus)",
      starter_uplift = "24 * (1 - er_starter_plains_mask)",
      mountain_uplift = "22 * max(0, er_mountain_ridge_field - 0.54) * clamp(er_mountain_pass_cutout * 3.0, 0.25, 1)",
      river_carve = "9 * max(0, er_river_ribbon_field - 0.65) * (1 - clamp((er_mountain_ridge_field - 0.55) * 4, 0, 1))",
      starter_safe_continent = "max(base_continent + starter_uplift + mountain_uplift - river_carve, \z
                                    8 * (1 - er_starter_plains_mask))",
      starting_lake_distance = "distance_from_nearest_point{x = x, y = y, points = starting_lake_positions, maximum_distance = 1024}",
      starting_lake_noise = "quick_multioctave_noise_persistence{x = x,\z
                                                                 y = y,\z
                                                                 seed0 = map_seed,\z
                                                                 seed1 = 14,\z
                                                                 input_scale = 1/8,\z
                                                                 output_scale = 0.7,\z
                                                                 octaves = 4,\z
                                                                 octave_input_scale_multiplier = 0.5,\z
                                                                 persistence = 0.65}",
      compact_starting_lake = "20 * (-2.1 + (starting_lake_distance + starting_lake_noise) / 7.5) / 8"
    }
  },

  -- ==========================================================================
  -- Nauvis Clustered Mountain Cliffs:
  --   * 0 cliffs inside r <= 230 (guaranteed open starter plains!)
  --   * 0 scattered micro-cliffs in flatlands
  --   * Sweeping macro-wavelength (>= 280-320 tiles) ridges with passes at r > 240
  -- ==========================================================================
  {
    type = "noise-expression",
    name = "er_cliff_elevation_nauvis",
    expression = "10 + 95 * er_mountain_ridge_smooth"
  },
  {
    type = "noise-expression",
    name = "er_cliffiness_nauvis",
    expression = "(cliff_richness > 0) * (distance > 235) * (er_starter_plains_mask >= 0.8) * \z
                  (er_mountain_ridge_field > 0.58) * (er_mountain_pass_cutout > 0.14) * \z
                  (ridge_strength >= cliff_cutoff) * 10",
    local_expressions = {
      cliff_gap_size = "0.5 - 0.5 * slider_to_linear(cliff_richness, -1, 1)",
      cliff_cutoff = "0.35 + 1.15 * (cliff_gap_size ^ 1.5)",
      ridge_strength = "4.2 * (er_mountain_ridge_field - 0.56)"
    }
  },

  -- ==========================================================================
  -- Nauvis Moisture & Aux Climate Coupling for Rich 10-Biome Tile Diversity
  -- ==========================================================================
  {
    type = "noise-expression",
    name = "er_moisture_nauvis",
    expression = "lerp(outer_moisture, starter_temperate_moisture, 1 - er_starter_plains_mask)",
    local_expressions = {
      starter_temperate_moisture = "clamp(0.56 + 0.5 * moisture_noise, 0.38, 0.78)",
      outer_moisture = "clamp(0.44 + moisture_adjusted_bias + 1.25 * moisture_noise \z
                              + 0.20 * er_river_ribbon_field \z
                              - 0.22 * max(0, er_volcanic_tectonic_field - 0.58) \z
                              - 0.10 * max(0, er_mountain_ridge_field - 0.60), 0, 1)"
    }
  },
  {
    type = "noise-expression",
    name = "er_aux_nauvis",
    expression = "lerp(outer_aux, starter_temperate_aux, 1 - er_starter_plains_mask)",
    local_expressions = {
      starter_temperate_aux = "clamp(0.46 + 0.4 * aux_noise, 0.30, 0.62)",
      outer_aux = "clamp(0.50 + var('control:aux:bias') + 1.15 * aux_noise \z
                         + 0.32 * max(0, er_volcanic_tectonic_field - 0.55) \z
                         + 0.14 * max(0, er_mountain_ridge_field - 0.58) \z
                         - 0.18 * max(0, er_climate_cold_field - 0.60), 0, 1)"
    }
  },

  -- ==========================================================================
  -- 10 Canonical Biome Region Weights [0..1] (Queryable in C++ & LuaSurface)
  -- ==========================================================================
  -- 1. Temperate Starter Plains
  {
    type = "noise-expression",
    name = "er_biome_starter_plains",
    expression = "clamp(1 - (distance - 160) / 80, 0, 1) * clamp(elevation / 4, 0, 1)"
  },
  -- 2. Clustered Mountains
  {
    type = "noise-expression",
    name = "er_biome_clustered_mountains",
    expression = "er_starter_plains_mask * clamp((er_mountain_ridge_field - 0.52) / 0.32, 0, 1)"
  },
  -- 3. Karst Hills
  {
    type = "noise-expression",
    name = "er_biome_karst_hills",
    expression = "er_starter_plains_mask * clamp(1 - abs(er_mountain_ridge_field - 0.42) / 0.22, 0, 1) * \z
                  clamp(1 - abs(moisture - 0.48) / 0.28, 0, 1)"
  },
  -- 4. River Valleys & Navigable Lakes
  {
    type = "noise-expression",
    name = "er_biome_river_valleys",
    expression = "er_starter_plains_mask * max(er_river_ribbon_field, clamp(1 - abs(elevation - 2.5) / 4.5, 0, 1) * clamp((moisture - 0.45) / 0.3, 0, 1))"
  },
  -- 5. Quartz Desert
  {
    type = "noise-expression",
    name = "er_biome_quartz_desert",
    expression = "er_starter_plains_mask * clamp((0.36 - moisture) / 0.26, 0, 1) * clamp((0.62 - aux) / 0.35, 0, 1)"
  },
  -- 6. Salt Flats
  {
    type = "noise-expression",
    name = "er_biome_salt_flats",
    expression = "er_starter_plains_mask * clamp((0.34 - moisture) / 0.24, 0, 1) * \z
                  clamp((0.45 - er_mountain_ridge_field) / 0.30, 0, 1) * clamp(1 - abs(elevation - 5) / 8, 0, 1)"
  },
  -- 7. Volcanic Rift
  {
    type = "noise-expression",
    name = "er_biome_volcanic_rift",
    expression = "er_starter_plains_mask * clamp((er_volcanic_tectonic_field - 0.56) / 0.28, 0, 1) * \z
                  clamp((aux - 0.52) / 0.30, 0, 1)"
  },
  -- 8. Peat Swamp
  {
    type = "noise-expression",
    name = "er_biome_peat_swamp",
    expression = "er_starter_plains_mask * clamp((moisture - 0.62) / 0.24, 0, 1) * \z
                  clamp((12 - elevation) / 10, 0, 1) * (elevation > 0)"
  },
  -- 9. Boreal Snowfield / Tundra
  {
    type = "noise-expression",
    name = "er_biome_boreal_tundra",
    expression = "er_starter_plains_mask * clamp((er_climate_cold_field - 0.55) / 0.28, 0, 1) * \z
                  clamp((0.55 - aux) / 0.32, 0, 1)"
  },
  -- 10. Deep Coastal Ocean & Basin Shorelines
  {
    type = "noise-expression",
    name = "er_biome_coastal_ocean",
    expression = "er_starter_plains_mask * clamp((6 - elevation) / 10, 0, 1)"
  }
})

-- ============================================================================
-- 2. Bind Nauvis Default Terrain Generators (Preserves Island Preset Choice
--    & Leaves Space Age Off-World Planets Vulcanus/Gleba/Fulgora/Aquilo Untouched!)
-- ============================================================================
local nauvis_profile = M.WORLDGEN_PROFILES.planets and M.WORLDGEN_PROFILES.planets.nauvis
if nauvis_profile and nauvis_profile.active then
  local expr_overrides = {
    ["elevation_nauvis"]       = "er_elevation_nauvis",
    ["cliff_elevation_nauvis"] = "er_cliff_elevation_nauvis",
    ["cliffiness_nauvis"]      = "er_cliffiness_nauvis",
    ["moisture_nauvis"]        = "er_moisture_nauvis",
    ["aux_nauvis"]             = "er_aux_nauvis"
  }
  for target_name, replacement_expr in pairs(expr_overrides) do
    local ne = data.raw["noise-expression"] and data.raw["noise-expression"][target_name]
    if ne then
      ne.expression = replacement_expr
      ne.local_expressions = nil
      ne.local_functions = nil
    end
  end

  -- Suppress dense decorative boulders inside starter plains so starter construction stays clean,
  -- while clustering rock formations richly along outer mountain ridges!
  local rock_density = data.raw["noise-expression"] and data.raw["noise-expression"]["rock_density"]
  if rock_density then
    rock_density.expression = "(rock_noise - max(0, 1.4 - distance / 96)) * (0.25 + 0.75 * er_starter_plains_mask) \z
                               + 0.65 * er_biome_clustered_mountains"
  end

  -- ==========================================================================
  -- 3. Couple Regional Biome Affinities & Register Resources on Planet Nauvis
  -- ==========================================================================
  local biome_expr_by_id = {}
  for _, b in ipairs(resource_defs.BIOME_REGIONS) do
    biome_expr_by_id[b.id] = b.expr
  end

  local geo_mult = (nauvis_profile.environment and nauvis_profile.environment.geothermal_density) or 1.0

  for _, id in ipairs(nauvis_profile.enabled_resources) do
    local spec = resource_defs.RESOURCE_BY_ID[id]
    local res_proto = data.raw.resource and data.raw.resource[id]
    if spec and not spec.vanilla and res_proto and res_proto.autoplace then
      local terms = {}
      for _, bid in ipairs(spec.biomes or {}) do
        local bexpr = biome_expr_by_id[bid]
        if bexpr then
          terms[#terms + 1] = bexpr
        end
      end
      if #terms > 0 then
        local affinity = (#terms == 1) and terms[1] or ("max(" .. table.concat(terms, ", ") .. ")")
        -- Starter aquifer keeps full starter-area strength while boosting arid/inland oases outside
        local richness_factor
        if spec.has_starting then
          richness_factor = "lerp(1.0, lerp(0.60, 1.80, " .. affinity .. "), er_starter_plains_mask)"
        else
          local env_scale = (spec.category == "er-geothermal") and tostring(geo_mult) or "1.0"
          richness_factor = "(" .. env_scale .. " * lerp(0.45, 2.15, " .. affinity .. "))"
        end
        res_proto.autoplace.richness_expression = "(" .. res_proto.autoplace.richness_expression .. ") * " .. richness_factor
      end
    end
  end

  local nauvis = data.raw.planet and data.raw.planet["nauvis"]
  if nauvis and nauvis.map_gen_settings then
    local mgs = nauvis.map_gen_settings
    mgs.autoplace_controls = mgs.autoplace_controls or {}
    mgs.autoplace_settings = mgs.autoplace_settings or {}
    mgs.autoplace_settings.entity = mgs.autoplace_settings.entity or {}
    mgs.autoplace_settings.entity.settings = mgs.autoplace_settings.entity.settings or {}

    for _, id in ipairs(nauvis_profile.enabled_resources) do
      if data.raw["autoplace-control"] and data.raw["autoplace-control"][id] then
        mgs.autoplace_controls[id] = mgs.autoplace_controls[id] or {}
      end
      if data.raw.resource and data.raw.resource[id] then
        mgs.autoplace_settings.entity.settings[id] = mgs.autoplace_settings.entity.settings[id] or {}
      end
    end
  end
end

return M
