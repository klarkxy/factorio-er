-- Engineering Revolution: Domain 7 — Cryogenics & Thermal Exchange Prototypes
-- Entities: er-heat-exchanger (3x3), er-heat-pump (3x3), er-cooling-tower (3x3)
-- Note: Placeable type="item" prototypes are defined centrally in mod/prototypes/items.lua.

local gfx = require("prototypes.sounds_and_sprites")
local works = require("prototypes.works")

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

-- Dedicated recipe categories so 0W er-heat-exchanger cannot craft 1MW heat-pump or cooling-tower recipes
for _, cat in ipairs({ "er-heat-pump", "er-cooling-tower", "er-fusion-cycle" }) do
  if not data.raw["recipe-category"][cat] then
    data:extend({ { type = "recipe-category", name = cat } })
  end
end

data:extend({
  -- ==========================================================================
  -- 1. er-heat-exchanger (3x3 assembling-machine, void passive counter-flow)
  --    True counter-flow layout:
  --      Hot stream:  In1 W {-1, -1}  --->  Out1 E {1, -1}
  --      Cold stream: Out2 W {-1, 1}  <---  In2 E {1, 1}
  --    Placing two exchangers side-by-side connects Hot Out -> Hot In AND Cold Out -> Cold In
  --    with zero crossing pipes, unlocking multi-stage counterflow efficiency!
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-heat-exchanger",
    icons = gfx.icons("er-heat-exchanger", "cryogenics"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-heat-exchanger" },
    max_health = 350,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-cryo-exchange" },
    crafting_speed = 1.0,
    energy_usage = "1W",
    energy_source = { type = "void" },
    fluid_boxes = {
      -- Index 1 (Input #1): Hot stream IN (West-North)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -1, -1 } }
        }
      },
      -- Index 2 (Input #2): Cold stream IN (East-South)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.east, position = { 1, 1 } }
        }
      },
      -- Index 3 (Output #1): Hot stream OUT / cooled (East-North)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.east, position = { 1, -1 } }
        }
      },
      -- Index 4 (Output #2): Cold stream OUT / warmed (West-South)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.west, position = { -1, 1 } }
        }
      }
    },
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("cryogenics"),
    graphics_set = works.machine("er-heat-exchanger", .44)
  },

  -- ==========================================================================
  -- 2. er-heat-pump (3x3 assembling-machine, electric 1MW, Q_hot == Q_cold + W)
  --    2 inputs (Cold In W {-1,-1}, Hot Sink In W {-1,1})
  --    2 outputs (Chilled Out E {1,-1} -80°C, Heated Out E {1,1} 200°C/steam)
  --    Projects 5-tile cryogenic aura while actively working.
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-heat-pump",
    icons = gfx.icons("er-heat-pump", "cryogenics"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.4, result = "er-heat-pump" },
    max_health = 400,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-heat-pump" },
    crafting_speed = 1.0,
    energy_usage = "1MW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 0 }
    },
    fluid_boxes = {
      -- Index 1 (Input #1): Cold-side coolant IN (West-North)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -1, -1 } }
        }
      },
      -- Index 2 (Input #2): Hot-sink coolant/water IN (West-South)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -1, 1 } }
        }
      },
      -- Index 3 (Output #1): Chilled coolant OUT (-80°C, East-North)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.east, position = { 1, -1 } }
        }
      },
      -- Index 4 (Output #2): Heated coolant/steam OUT (East-South; stalls if blocked!)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.east, position = { 1, 1 } }
        }
      }
    },
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("cryogenics"),
    graphics_set = gfx.crafting_graphics_set("er-heat-pump", 3, 3)
  },

  -- ==========================================================================
  -- 3. er-cooling-tower (3x3 assembling-machine, electric 150kW, airflow-boosted)
  --    Rejects hot coolant / steam back to ambient 15°C coolant / water.
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-cooling-tower",
    icons = gfx.icons("er-cooling-tower", "cryogenics"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 0.35, result = "er-cooling-tower" },
    max_health = 350,
    corpse = "medium-remnants",
    collision_box = { { -1.2, -1.2 }, { 1.2, 1.2 } },
    selection_box = { { -1.5, -1.5 }, { 1.5, 1.5 } },
    crafting_categories = { "er-cooling-tower" },
    crafting_speed = 1.0,
    energy_usage = "150kW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 0 }
    },
    fluid_boxes = {
      -- Input #1: Hot coolant / steam pass-through (West & East)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input-output", direction = defines.direction.west, position = { -1, 0 } },
          { flow_direction = "input-output", direction = defines.direction.east, position = {  1, 0 } }
        }
      },
      -- Output #1: Cooled ambient 15°C coolant / water (South)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.south, position = { 0, 1 } }
        }
      }
    },
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("cryogenics"),
    graphics_set = gfx.crafting_graphics_set("er-cooling-tower", 3, 3)
  },

  -- ==========================================================================
  -- 4. er-fusion-reactor (5x5 assembling-machine, 10 MW electric magnetic confinement)
  --    Consumes brine + water + sub-zero chilled coolant (<= -20°C) and exports
  --    500°C high-pressure steam + 320°C hot coolant return.
  --    Zero meltdown: cryo loss, hot-return block or brownout triggers #35 quench trip.
  -- ==========================================================================
  {
    type = "assembling-machine",
    name = "er-fusion-reactor",
    icons = gfx.icons("er-fusion-reactor", "cryogenics"),
    flags = { "placeable-neutral", "placeable-player", "player-creation" },
    minable = { mining_time = 1.0, result = "er-fusion-reactor" },
    max_health = 1200,
    corpse = "big-remnants",
    collision_box = { { -2.2, -2.2 }, { 2.2, 2.2 } },
    selection_box = { { -2.5, -2.5 }, { 2.5, 2.5 } },
    crafting_categories = { "er-fusion-cycle" },
    crafting_speed = 1.0,
    energy_usage = "10MW",
    energy_source = {
      type = "electric",
      usage_priority = "secondary-input",
      emissions_per_minute = { pollution = 0 }
    },
    fluid_boxes = {
      -- Index 1 (Input #1): Subterranean Brine feedstock (West-South, 1-tile gap from cryo inlet)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -2, 1 } }
        }
      },
      -- Index 2 (Input #2): Feedwater for 500°C steam blanket (South dual ports)
      {
        production_type = "input",
        volume = 3000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.south, position = { -1, 2 } },
          { flow_direction = "input", direction = defines.direction.south, position = {  1, 2 } }
        }
      },
      -- Index 3 (Input #3): Cryogenic Confinement Coolant <= -20°C (West-North)
      {
        production_type = "input",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "input", direction = defines.direction.west, position = { -2, -1 } }
        }
      },
      -- Index 4 (Output #1): 500°C Superheated Steam OUT (North dual ports)
      {
        production_type = "output",
        volume = 3000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.north, position = { -1, -2 } },
          { flow_direction = "output", direction = defines.direction.north, position = {  1, -2 } }
        }
      },
      -- Index 5 (Output #2): 320°C Hot Cryo-Blanket Coolant Return OUT (East center)
      {
        production_type = "output",
        volume = 1000,
        pipe_connections = {
          { flow_direction = "output", direction = defines.direction.east, position = { 2, 0 } }
        }
      }
    },
    allowed_effects = FULL_ALLOWED_EFFECTS,
    effect_receiver = make_effect_receiver(),
    module_slots = 2,
    working_sound = gfx.working_sound("highenergy"),
    graphics_set = {
      animation = {
        layers = {
          {
            filename = "__base__/graphics/entity/nuclear-reactor/reactor.png",
            priority = "high",
            width = 302,
            height = 318,
            scale = 0.5,
            shift = { -0.03, -0.18 },
            tint = { r = 0.45, g = 0.86, b = 1.00, a = 1.0 }
          },
          {
            filename = "__base__/graphics/entity/nuclear-reactor/reactor-shadow.png",
            priority = "high",
            width = 525,
            height = 323,
            scale = 0.5,
            shift = { 1.62, 0.0 },
            draw_as_shadow = true
          }
        }
      },
      working_visualisations = {
        {
          animation = {
            filename = "__base__/graphics/entity/nuclear-reactor/reactor-lights-color.png",
            priority = "high",
            width = 320,
            height = 320,
            scale = 0.5,
            shift = { -0.03, -0.18 },
            draw_as_glow = true,
            tint = { r = 0.25, g = 0.85, b = 1.00, a = 0.9 }
          }
        }
      }
    }
  }
})

-- Guarded fallback items for standalone PR loading (no-op once prototypes/items.lua is present)
local fallback_items = {}
for idx, id in ipairs({ "er-heat-exchanger", "er-heat-pump", "er-cooling-tower" }) do
  if not data.raw.item[id] then
    fallback_items[#fallback_items + 1] = {
      type = "item",
      name = id,
      icons = gfx.icons(id, "cryogenics"),
      subgroup = "er-cryogenics",
      order = string.format("a-%02d[%s]", idx, id),
      place_result = id,
      stack_size = 50
    }
  end
end
if #fallback_items > 0 then
  data:extend(fallback_items)
end
