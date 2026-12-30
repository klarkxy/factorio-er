-- Engineering Revolution: Master Data-Stage Entry Point
-- Loads shared categories/graphics helpers, then all domain prototypes cleanly.
-- Wave 2 workers own their respective prototype files and never need to edit this file.

local function safe_require(modname)
  local ok, res = pcall(require, modname)
  if ok then
    return res
  end
  local err = tostring(res)
  -- Ignore only genuinely missing optional/incremental domain modules; re-throw real Lua errors!
  if err:find("no file", 1, true) or err:find("not found", 1, true) or err:find("module '" .. modname .. "' not found", 1, true) then
    log("[ER] Optional/pending data module not yet present: " .. modname)
    return nil
  end
  error("Error loading " .. modname .. ": " .. err)
end

-- Core shared registries (owned by architect)
require("prototypes.categories")
local gfx = require("prototypes.sounds_and_sprites")

-- Wave 2 domain prototypes (strictly partitioned ownership)
safe_require("prototypes.items")              -- progression-ui
safe_require("prototypes.fluids")             -- industry-eng
safe_require("prototypes.thermal")            -- core-eng
safe_require("prototypes.mechanical")         -- core-eng
safe_require("prototypes.pneumatic")          -- core-eng
safe_require("prototypes.power")              -- core-eng
safe_require("prototypes.metallurgy")         -- industry-eng
safe_require("prototypes.chemistry")          -- industry-eng
safe_require("prototypes.cryogenics")         -- industry-eng
safe_require("prototypes.optics")             -- frontier-eng
safe_require("prototypes.electromagnetism")   -- frontier-eng
safe_require("prototypes.highenergy")         -- frontier-eng
safe_require("prototypes.endgame")            -- frontier-eng
safe_require("prototypes.recipes")            -- progression-ui
safe_require("prototypes.technologies")       -- progression-ui
safe_require("prototypes.vanilla_overhaul")   -- progression-ui
safe_require("prototypes.menu_simulations")   -- architect

-- ============================================================================
-- Wave 1 Engine Tech-Spike Fallback Prototypes
-- Automatically bypassed the instant Wave 2 `prototypes.mechanical` lands!
-- ============================================================================
if not data.raw["assembling-machine"]["er-mechanical-assembler"] then
  local base_heat_pipe = table.deepcopy(data.raw["heat-pipe"]["heat-pipe"])
  base_heat_pipe.name = "er-heat-pipe"
  base_heat_pipe.minable = { mining_time = 0.1, result = "er-heat-pipe" }
  base_heat_pipe.icons = gfx.icons("er-heat-pipe", "thermal")
  base_heat_pipe.icon = nil
  base_heat_pipe.heat_buffer.specific_heat = "100kJ"
  base_heat_pipe.heat_buffer.max_transfer = "200MW"

  local spike_items = {}
  local function add_item(name, subgroup)
    spike_items[#spike_items + 1] = {
      type = "item",
      name = name,
      icons = gfx.icons(name),
      subgroup = subgroup,
      order = "a[" .. name .. "]",
      place_result = name,
      stack_size = 50
    }
  end

  add_item("er-mechanical-assembler", "er-mechanical")
  add_item("er-mechanical-drill", "er-mechanical")
  add_item("er-waterwheel", "er-mechanical")
  add_item("er-combustion-chamber", "er-thermal")
  add_item("er-heat-pipe", "er-thermal")
  add_item("er-central-smelter", "er-thermal")
  add_item("er-heat-boiler", "er-thermal")

  data:extend(spike_items)

  data:extend({
    base_heat_pipe,

    -- Mechanical Assembler (void energy + local_effect speed_limits)
    {
      type = "assembling-machine",
      name = "er-mechanical-assembler",
      icons = gfx.icons("er-mechanical-assembler", "mechanical"),
      flags = { "placeable-neutral", "placeable-player", "player-creation" },
      minable = { mining_time = 0.2, result = "er-mechanical-assembler" },
      max_health = 300,
      collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
      selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
      crafting_categories = { "crafting", "advanced-crafting", "er-mechanical-crafting" },
      crafting_speed = 1.0,
      energy_usage = "1W",
      energy_source = { type = "void" },
      allowed_effects = { "speed", "consumption", "productivity", "pollution", "quality" },
      effect_receiver = {
        uses_local_effects = true,
        uses_module_effects = true,
        uses_beacon_effects = false,
        uses_surface_effects = true,
        speed_limits = { low = -0.9999, high = 1000 }
      },
      graphics_set = gfx.crafting_graphics_set("er-mechanical-assembler", 3, 3)
    },

    -- Mechanical Mining Drill (void energy + local_effect speed_limits)
    {
      type = "mining-drill",
      name = "er-mechanical-drill",
      icons = gfx.icons("er-mechanical-drill", "mechanical"),
      flags = { "placeable-neutral", "player-creation" },
      minable = { mining_time = 0.3, result = "er-mechanical-drill" },
      max_health = 300,
      collision_box = { { -1.4, -1.4 }, { 1.4, 1.4 } },
      selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
      resource_categories = { "basic-solid" },
      mining_speed = 0.5,
      resource_searching_radius = 2.49,
      vector_to_place_result = { 0, -1.85 },
      energy_usage = "1W",
      energy_source = { type = "void" },
      allowed_effects = { "speed", "consumption", "productivity", "pollution", "quality" },
      effect_receiver = {
        uses_local_effects = true,
        uses_module_effects = true,
        uses_beacon_effects = false,
        uses_surface_effects = true,
        speed_limits = { low = -0.9999, high = 1000 }
      },
      graphics_set = gfx.mining_graphics_set("er-mechanical-drill", 3, 3)
    },

    -- Waterwheel (3x3 shoreline buildable via tile_buildability_rules)
    {
      type = "simple-entity-with-owner",
      name = "er-waterwheel",
      icons = gfx.icons("er-waterwheel", "mechanical"),
      flags = { "placeable-neutral", "player-creation", "filter-directions" },
      minable = { mining_time = 0.3, result = "er-waterwheel" },
      max_health = 300,
      collision_mask = { layers = { object = true, train = true, is_object = true, is_lower_object = true } },
      collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
      selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
      tile_buildability_rules = {
        -- South/center body must rest on ground tiles
        {
          area = { { -1.2, -0.4 }, { 1.2, 1.2 } },
          required_tiles = { layers = { ground_tile = true } },
          colliding_tiles = { layers = { water_tile = true } },
          remove_on_collision = true
        },
        -- North paddle wheel overhang must be over water tiles
        {
          area = { { -1.0, -2.2 }, { 1.0, -1.2 } },
          required_tiles = { layers = { water_tile = true } },
          colliding_tiles = { layers = {} }
        }
      },
      picture = gfx.entity_sprite_4way("er-waterwheel", 3, 3)
    },

    -- Combustion Chamber (chemical burner reactor with heat buffer)
    {
      type = "reactor",
      name = "er-combustion-chamber",
      icons = gfx.icons("er-combustion-chamber", "thermal"),
      flags = { "placeable-neutral", "player-creation" },
      minable = { mining_time = 0.4, result = "er-combustion-chamber" },
      max_health = 400,
      collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
      selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
      consumption = "4MW",
      neighbour_bonus = 0,
      scale_energy_usage = true,
      energy_source = {
        type = "burner",
        fuel_categories = { "chemical" },
        effectivity = 1.0,
        fuel_inventory_size = 2
      },
      heat_buffer = {
        max_temperature = 1000,
        specific_heat = "250kJ",
        max_transfer = "200MW",
        default_temperature = 15,
        minimum_glow_temperature = 350,
        connections = {
          { position = { 0, -1 }, direction = defines.direction.north },
          { position = { 1,  0 }, direction = defines.direction.east  },
          { position = { 0,  1 }, direction = defines.direction.south },
          { position = { -1, 0 }, direction = defines.direction.west  }
        }
      },
      picture = gfx.entity_sprite("er-combustion-chamber", 3, 3)
    },

    -- Central Smelter (HeatEnergySource furnace + local_effect support)
    {
      type = "furnace",
      name = "er-central-smelter",
      icons = gfx.icons("er-central-smelter", "thermal"),
      flags = { "placeable-neutral", "placeable-player", "player-creation" },
      minable = { mining_time = 0.3, result = "er-central-smelter" },
      max_health = 350,
      collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
      selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
      crafting_categories = { "smelting", "er-central-smelting" },
      crafting_speed = 2.0,
      source_inventory_size = 1,
      result_inventory_size = 1,
      energy_usage = "180kW",
      energy_source = {
        type = "heat",
        max_temperature = 1000,
        specific_heat = "100kJ",
        max_transfer = "100MW",
        min_working_temperature = 150,
        default_temperature = 15,
        minimum_glow_temperature = 350,
        connections = {
          { position = { 0, -1 }, direction = defines.direction.north },
          { position = { 1,  0 }, direction = defines.direction.east  },
          { position = { 0,  1 }, direction = defines.direction.south },
          { position = { -1, 0 }, direction = defines.direction.west  }
        }
      },
      allowed_effects = { "speed", "consumption", "productivity", "pollution", "quality" },
      effect_receiver = {
        uses_local_effects = true,
        uses_module_effects = true,
        uses_beacon_effects = false,
        uses_surface_effects = true,
        speed_limits = { low = -0.9999, high = 1000 }
      },
      graphics_set = gfx.crafting_graphics_set("er-central-smelter", 3, 3)
    },

    -- Heat Boiler (3x2 HeatEnergySource boiler producing 165C steam)
    {
      type = "boiler",
      name = "er-heat-boiler",
      icons = gfx.icons("er-heat-boiler", "thermal"),
      flags = { "placeable-neutral", "player-creation" },
      minable = { mining_time = 0.2, result = "er-heat-boiler" },
      max_health = 250,
      mode = "output-to-separate-pipe",
      collision_box = { { -1.29, -0.79 }, { 1.29, 0.79 } },
      selection_box = { { -1.5, -1.0 }, { 1.5, 1.0 } },
      target_temperature = 165,
      energy_consumption = "3.6MW",
      burning_cooldown = 20,
      fluid_box = {
        volume = 200,
        production_type = "input",
        filter = "water",
        pipe_connections = {
          { flow_direction = "input-output", direction = defines.direction.west, position = { -1, 0.5 } },
          { flow_direction = "input-output", direction = defines.direction.east, position = {  1, 0.5 } }
        }
      },
      output_fluid_box = {
        volume = 200,
        production_type = "output",
        filter = "steam",
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { 0, -0.5 } }
        }
      },
      energy_source = {
        type = "heat",
        max_temperature = 1000,
        specific_heat = "100kJ",
        max_transfer = "200MW",
        min_working_temperature = 165,
        default_temperature = 15,
        minimum_glow_temperature = 350,
        connections = {
          { position = { 0, 0.5 }, direction = defines.direction.south }
        }
      },
      pictures = gfx.boiler_pictures("er-heat-boiler", 3, 2)
    }
  })
end
