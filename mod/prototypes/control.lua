-- Factorio: Megastructures — Control & Instrumentation Domain Prototypes (Issue #30)
-- 10 ONI-Style Zero-Code Ready-Made Industrial Control & Instrumentation Entities (ZERO PLC!):
--   1. er-sensor-bridge      (1x1 constant-combinator: live RPM/Torque/°C/Airflow/Beam/Stress tap)
--   2. er-analog-gauge       (1x1 simple-entity-with-owner: 16 needle-angle variations readable on-map)
--   3. er-signal-filter      (1x1 decider-combinator: sustain true >= T filter gate)
--   4. er-signal-delay       (1x1 decider-combinator: buffer hold / transport delay T gate)
--   5. er-signal-timer       (1x1 constant-combinator: periodic T_on / T_off cycle timer + reset)
--   6. er-pulse-counter      (1x1 arithmetic-combinator: rising/falling edge pulse & modulo-N counter)
--   7. er-memory-latch       (1x1 decider-combinator: bistable SR latch, Reset dominates tie)
--   8. er-hysteresis-switch  (1x1 decider-combinator: deadband [Low, High] thermostat/pressostat)
--   9. er-signal-selector    (1x2 decider-combinator: Ch-A Red / Ch-B Green / priority failover mux)
--  10. er-step-sequencer     (2x2 constant-combinator + 16f rotary brass cam drum: 2..8 stage sequencer)

local gfx = require("prototypes.sounds_and_sprites")

local STANDARD_FLAGS = { "placeable-neutral", "placeable-player", "player-creation" }

local function scale_wire_points(points, factor)
  if type(points) ~= "table" then return points end
  local out = table.deepcopy(points)
  for _, pt in ipairs(out) do
    for _, layer_name in ipairs({ "wire", "shadow" }) do
      local layer = pt[layer_name]
      if type(layer) == "table" then
        for _, color in ipairs({ "red", "green" }) do
          local v = layer[color]
          if type(v) == "table" then
            if v.x ~= nil then
              v.x = v.x * factor
              v.y = v.y * factor
            elseif v[1] ~= nil then
              v[1] = v[1] * factor
              v[2] = v[2] * factor
            end
          end
        end
      end
    end
  end
  return out
end

local function make_constant_instrument(name, tile_w, tile_h, max_hp, wire_dist)
  local p = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
  p.name = name
  p.icon = nil
  p.icon_size = nil
  p.icons = gfx.icons(name, "control")
  p.flags = STANDARD_FLAGS
  p.minable = { mining_time = 0.2, result = name }
  p.fast_replaceable_group = nil
  p.factoriopedia_simulation = nil
  p.max_health = max_hp or 150
  p.sprites = gfx.entity_sprite_4way(name, tile_w, tile_h)
  p.circuit_wire_max_distance = wire_dist or 12
  if tile_w == 2 and tile_h == 2 then
    p.collision_box = { { -0.85, -0.85 }, { 0.85, 0.85 } }
    p.selection_box = { { -1.0, -1.0 }, { 1.0, 1.0 } }
    p.corpse = "medium-remnants"
    p.circuit_wire_connection_points = scale_wire_points(p.circuit_wire_connection_points, 1.55)
  end
  return p
end

local function make_decider_gate(name, tile_w, tile_h, max_hp)
  local p = table.deepcopy(data.raw["decider-combinator"]["decider-combinator"])
  p.name = name
  p.icon = nil
  p.icon_size = nil
  p.icons = gfx.icons(name, "control")
  p.flags = STANDARD_FLAGS
  p.minable = { mining_time = 0.2, result = name }
  p.fast_replaceable_group = nil
  p.factoriopedia_simulation = nil
  p.max_health = max_hp or 150
  p.energy_source = { type = "void" }
  p.active_energy_usage = "1W"
  p.sprites = gfx.entity_sprite_4way(name, tile_w, tile_h)
  p.circuit_wire_max_distance = 12
  if tile_w == 1 and tile_h == 1 then
    p.collision_box = { { -0.35, -0.35 }, { 0.35, 0.35 } }
    p.selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } }
    p.input_connection_bounding_box = { { -0.5, 0.0 }, { 0.5, 0.5 } }
    p.output_connection_bounding_box = { { -0.5, -0.5 }, { 0.5, 0.0 } }
    p.corpse = "small-remnants"
    p.input_connection_points = scale_wire_points(p.input_connection_points, 0.58)
    p.output_connection_points = scale_wire_points(p.output_connection_points, 0.58)
  elseif tile_w == 1 and tile_h == 2 then
    p.collision_box = { { -0.35, -0.85 }, { 0.35, 0.85 } }
    p.selection_box = { { -0.5, -1.0 }, { 0.5, 1.0 } }
    p.input_connection_bounding_box = { { -0.5, 0.0 }, { 0.5, 1.0 } }
    p.output_connection_bounding_box = { { -0.5, -1.0 }, { 0.5, 0.0 } }
  end
  return p
end

local function make_arithmetic_gate(name, tile_w, tile_h, max_hp)
  local p = table.deepcopy(data.raw["arithmetic-combinator"]["arithmetic-combinator"])
  p.name = name
  p.icon = nil
  p.icon_size = nil
  p.icons = gfx.icons(name, "control")
  p.flags = STANDARD_FLAGS
  p.minable = { mining_time = 0.2, result = name }
  p.fast_replaceable_group = nil
  p.factoriopedia_simulation = nil
  p.max_health = max_hp or 150
  p.energy_source = { type = "void" }
  p.active_energy_usage = "1W"
  p.sprites = gfx.entity_sprite_4way(name, tile_w, tile_h)
  p.circuit_wire_max_distance = 12
  if tile_w == 1 and tile_h == 1 then
    p.collision_box = { { -0.35, -0.35 }, { 0.35, 0.35 } }
    p.selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } }
    p.input_connection_bounding_box = { { -0.5, 0.0 }, { 0.5, 0.5 } }
    p.output_connection_bounding_box = { { -0.5, -0.5 }, { 0.5, 0.0 } }
    p.corpse = "small-remnants"
    p.input_connection_points = scale_wire_points(p.input_connection_points, 0.58)
    p.output_connection_points = scale_wire_points(p.output_connection_points, 0.58)
  elseif tile_w == 1 and tile_h == 2 then
    p.collision_box = { { -0.35, -0.85 }, { 0.35, 0.85 } }
    p.selection_box = { { -0.5, -1.0 }, { 0.5, 1.0 } }
    p.input_connection_bounding_box = { { -0.5, 0.0 }, { 0.5, 1.0 } }
    p.output_connection_bounding_box = { { -0.5, -1.0 }, { 0.5, 0.0 } }
  end
  return p
end

local analog_gauge = {
  type = "simple-entity-with-owner",
  name = "er-analog-gauge",
  icons = gfx.icons("er-analog-gauge", "control"),
  flags = STANDARD_FLAGS,
  minable = { mining_time = 0.2, result = "er-analog-gauge" },
  max_health = 150,
  corpse = "small-remnants",
  dying_explosion = "lamp-explosion",
  collision_box = { { -0.35, -0.35 }, { 0.35, 0.35 } },
  selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
  pictures = gfx.entity_pictures_16way("er-analog-gauge", 1, 1)
}

local sequencer_cam_anim = {
  type = "animation",
  name = "er-step-sequencer-cam",
  filename = "__engineering-revolution__/graphics/entity/er-step-sequencer-cam.png",
  priority = "high",
  width = 128,
  height = 128,
  frame_count = 16,
  line_length = 4,
  animation_speed = 0.5,
  scale = 0.5
}

data:extend({
  make_constant_instrument("er-sensor-bridge", 1, 1, 140, 12),
  analog_gauge,
  make_decider_gate("er-signal-filter", 1, 1, 150),
  make_decider_gate("er-signal-delay", 1, 1, 150),
  make_constant_instrument("er-signal-timer", 1, 1, 140, 12),
  make_arithmetic_gate("er-pulse-counter", 1, 1, 150),
  make_decider_gate("er-memory-latch", 1, 1, 150),
  make_decider_gate("er-hysteresis-switch", 1, 1, 150),
  make_decider_gate("er-signal-selector", 1, 2, 180),
  make_constant_instrument("er-step-sequencer", 2, 2, 260, 14),
  sequencer_cam_anim
})
