-- Factorio: Megastructures — Macro-Transport (Shipping Water-Rails, Generic Seaport,
-- Ocean Freighter & Barges, Generic Airport Pad, and Free-Flight Cargo Aircraft).
-- Strictly 3 generic stations (vanilla train-stop, er-port, er-airport):
-- zero dedicated fuel stations and zero custom auto supply/demand dispatcher.

local util = require("util")
local collision_mask_util = require("collision-mask-util")
local gfx = require("prototypes.sounds_and_sprites")

local TRANSPORT_SUBGROUP = "er-transport"

data:extend({
  {
    type = "item-subgroup",
    name = TRANSPORT_SUBGROUP,
    group = "engineering-revolution",
    order = "n-transport",
    localised_name = { "item-subgroup-name." .. TRANSPORT_SUBGROUP }
  },
  { type = "collision-layer", name = "er-waterway-layer" },
  { type = "collision-layer", name = "er-land-rail-layer" },
  {
    type = "animation",
    name = "er-airport-radar-spin",
    filename = "__base__/graphics/entity/roboport/roboport-base-animation.png",
    priority = "medium",
    width = 83,
    height = 59,
    frame_count = 8,
    animation_speed = 0.35,
    scale = 0.55
  }
})

-- Shared 8x6 vehicle engineering equipment grid (#32 / #33)
if not (data.raw["equipment-category"] and data.raw["equipment-category"]["er-engineering-grid"]) then
  data:extend({
    { type = "equipment-category", name = "er-engineering-grid" }
  })
end
if not (data.raw["equipment-category"] and data.raw["equipment-category"]["er-vehicle-grid"]) then
  data:extend({
    { type = "equipment-category", name = "er-vehicle-grid" }
  })
end

if not (data.raw["equipment-grid"] and data.raw["equipment-grid"]["er-transport-equipment-grid"]) then
  data:extend({
    {
      type = "equipment-grid",
      name = "er-transport-equipment-grid",
      width = 8,
      height = 6,
      equipment_categories = { "er-engineering-grid", "er-vehicle-grid" }
    }
  })
end

-- Helper: dual-layer industrial icon using base Factorio icon + manifested ER domain badge
local function transport_icons(base_icon, base_tint, badge_entity, is_tech)
  local layers = {
    {
      icon = base_icon,
      icon_size = is_tech and 256 or 64,
      tint = base_tint
    }
  }
  if badge_entity then
    local badge = table.deepcopy(gfx.icons(badge_entity)[1])
    badge.scale = is_tech and 0.85 or 0.24
    badge.shift = is_tech and { 36, 36 } or { 8, 8 }
    layers[#layers + 1] = badge
  end
  return layers
end

local function tint_sprite_tree(node, tint)
  if type(node) ~= "table" then return end
  if node.filename or node.filenames or node.stripes then
    if not node.draw_as_shadow and not node.draw_as_glow and not node.draw_as_light then
      if not node.apply_runtime_tint then
        node.tint = tint
      end
    end
    return
  end
  for _, child in pairs(node) do
    tint_sprite_tree(child, tint)
  end
end

local function scale_sprite_tree(node, factor)
  if type(node) ~= "table" then return end
  if node.filename or node.filenames or node.stripes then
    node.scale = (node.scale or 1.0) * factor
    if type(node.shift) == "table" then
      local sx = node.shift[1] or node.shift.x or 0
      local sy = node.shift[2] or node.shift.y or 0
      node.shift = { sx * factor, sy * factor }
    end
    return
  end
  for _, child in pairs(node) do
    scale_sprite_tree(child, factor)
  end
end

-- ============================================================================
-- 1. Isolate Land Rails vs Water Rails via Disjoint Collision Layers
--    - Land rails carry `er-land-rail-layer` (blocks ships/barges from land rails).
--    - Land rolling stock carries `er-waterway-layer` (blocks trains from water rails).
-- ============================================================================
local RAIL_TYPES = {
  "straight-rail",
  "half-diagonal-rail",
  "curved-rail-a",
  "curved-rail-b"
}

local ALL_LAND_RAIL_TYPES = {
  "straight-rail",
  "half-diagonal-rail",
  "curved-rail-a",
  "curved-rail-b",
  "legacy-straight-rail",
  "legacy-curved-rail"
}

-- Snapshot clean copies of the 4 modern rail prototypes before mutating land rails
local base_rail_copies = {}
for _, rtype in ipairs(RAIL_TYPES) do
  base_rail_copies[rtype] = table.deepcopy(data.raw[rtype][rtype])
end

for _, rtype in ipairs(ALL_LAND_RAIL_TYPES) do
  for _, proto in pairs(data.raw[rtype] or {}) do
    local mask = collision_mask_util.get_mask(proto)
    mask.layers["er-land-rail-layer"] = true
    proto.collision_mask = mask
  end
end

for _, stype in ipairs({ "locomotive", "cargo-wagon", "fluid-wagon", "artillery-wagon", "infinity-cargo-wagon" }) do
  for _, proto in pairs(data.raw[stype] or {}) do
    local mask = collision_mask_util.get_mask(proto)
    mask.layers["er-waterway-layer"] = true
    proto.collision_mask = mask
  end
end

-- ============================================================================
-- 2. Waterway Shipping Lane (`er-shipping-lane` + 4 Water Rail Prototypes)
--    - Buildable exclusively on `water_tile`; collides with `ground_tile`.
--    - Clutter-free buoy/channel-marker visuals (underwater ties & gravel stripped).
-- ============================================================================
local BUOY_TINT = { r = 0.20, g = 0.78, b = 0.88, a = 0.72 }
local RAIL_DIRS = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }

for _, rtype in ipairs(RAIL_TYPES) do
  local r = base_rail_copies[rtype]
  r.name = "er-water-" .. rtype
  r.order = "b[water-rail]-" .. rtype
  r.icon, r.icon_size = nil, nil
  r.icons = transport_icons("__base__/graphics/icons/rail.png", { r = 0.30, g = 0.82, b = 0.96, a = 1.0 }, "er-waterwheel")
  r.localised_name = { "entity-name." .. r.name }
  r.localised_description = { "entity-description.er-shipping-lane" }
  local count = (r.minable and r.minable.count) or 1
  r.minable = { mining_time = 0.2, result = "er-shipping-lane", count = count }
  r.placeable_by = { item = "er-shipping-lane", count = count }
  if rtype ~= "straight-rail" then
    r.deconstruction_alternative = "er-water-straight-rail"
  else
    r.deconstruction_alternative = nil
  end
  r.factoriopedia_alternative = "er-water-straight-rail"
  r.factoriopedia_simulation = nil
  r.walking_sound = nil

  -- Water tiles have `floor=true, item=true, player=true, water_tile=true` in their tile mask,
  -- so water rails omit those layers while colliding with `ground_tile` and `er-waterway-layer`.
  r.collision_mask = {
    layers = {
      rail = true,
      ground_tile = true,
      ["er-waterway-layer"] = true
    }
  }
  r.tile_buildability_rules = {
    {
      area = { { -0.65, -0.65 }, { 0.65, 0.65 } },
      required_tiles = { layers = { water_tile = true } },
      colliding_tiles = { layers = { ground_tile = true } },
      remove_on_collision = true
    }
  }

  -- Strip underwater wooden sleepers and stone ballast; tint channel markers as steel buoys
  if type(r.pictures) == "table" then
    for _, dkey in ipairs(RAIL_DIRS) do
      local piece = r.pictures[dkey]
      if type(piece) == "table" then
        piece.ties = nil
        piece.stone_path = nil
        piece.stone_path_background = nil
        tint_sprite_tree(piece.metals, BUOY_TINT)
        tint_sprite_tree(piece.backplates, BUOY_TINT)
      end
    end
    tint_sprite_tree(r.pictures.rail_endings, BUOY_TINT)
  end

  data:extend({ r })
end

local shipping_lane = table.deepcopy(data.raw["rail-planner"]["rail"])
shipping_lane.name = "er-shipping-lane"
shipping_lane.subgroup = TRANSPORT_SUBGROUP
shipping_lane.order = "a[maritime]-a[er-shipping-lane]"
shipping_lane.icon, shipping_lane.icon_size = nil, nil
shipping_lane.icons = transport_icons("__base__/graphics/icons/rail.png", { r = 0.30, g = 0.82, b = 0.96, a = 1.0 }, "er-waterwheel")
shipping_lane.localised_name = { "item-name.er-shipping-lane" }
shipping_lane.localised_description = { "item-description.er-shipping-lane" }
shipping_lane.place_result = "er-water-straight-rail"
shipping_lane.stack_size = 100
shipping_lane.rails = {
  "er-water-straight-rail",
  "er-water-curved-rail-a",
  "er-water-curved-rail-b",
  "er-water-half-diagonal-rail"
}
data:extend({ shipping_lane })

-- ============================================================================
-- 3. Generic Seaport (`er-port` — Shoreline `TrainStopPrototype`)
-- ============================================================================
local port = table.deepcopy(data.raw["train-stop"]["train-stop"])
port.name = "er-port"
port.icon, port.icon_size = nil, nil
port.icons = transport_icons("__base__/graphics/icons/train-stop.png", { r = 0.35, g = 0.82, b = 0.98, a = 1.0 }, "er-waterwheel")
port.localised_name = { "entity-name.er-port" }
port.localised_description = { "entity-description.er-port" }
port.minable = { mining_time = 0.3, result = "er-port" }
port.fast_replaceable_group = nil
port.factoriopedia_simulation = nil
port.max_health = 600
port.color = { r = 0.12, g = 0.62, b = 0.86, a = 1.0 }
-- Buildable on shoreline quay (land) or coastal pier adjacent to water-rail
port.collision_mask = {
  layers = {
    object = true,
    player = true,
    is_object = true,
    is_lower_object = true
  }
}
tint_sprite_tree(port.animations, { r = 0.72, g = 0.88, b = 0.98, a = 1.0 })
tint_sprite_tree(port.rail_overlay_animations, BUOY_TINT)

local port_item = {
  type = "item",
  name = "er-port",
  icons = table.deepcopy(port.icons),
  subgroup = TRANSPORT_SUBGROUP,
  order = "a[maritime]-b[er-port]",
  place_result = "er-port",
  stack_size = 10
}
data:extend({ port, port_item })

-- ============================================================================
-- 4. Ocean Freighter Tug (`er-cargo-ship`), Bulk Cargo Barge (`er-cargo-barge`,
--    120 Filtered Slots), and Bulk Tanker Barge (`er-tanker-barge`, 150,000 L)
-- ============================================================================
local SHIP_HULL_TINT = { r = 0.68, g = 0.84, b = 0.96, a = 1.0 }
local SHIP_COLLISION_MASK = {
  layers = {
    train = true,
    ["er-land-rail-layer"] = true
  }
}

local cargo_ship = table.deepcopy(data.raw["locomotive"]["locomotive"])
cargo_ship.name = "er-cargo-ship"
cargo_ship.icon, cargo_ship.icon_size = nil, nil
cargo_ship.icons = transport_icons("__base__/graphics/icons/locomotive.png", { r = 0.32, g = 0.78, b = 0.96, a = 1.0 }, "er-steam-engine")
cargo_ship.localised_name = { "entity-name.er-cargo-ship" }
cargo_ship.localised_description = { "entity-description.er-cargo-ship" }
cargo_ship.minable = { mining_time = 0.6, result = "er-cargo-ship" }
cargo_ship.factoriopedia_simulation = nil
cargo_ship.collision_mask = table.deepcopy(SHIP_COLLISION_MASK)
cargo_ship.wheels = nil
cargo_ship.drive_over_tie_trigger = nil
cargo_ship.max_health = 2500
cargo_ship.weight = 6000
cargo_ship.max_speed = 0.45
cargo_ship.max_power = "2400kW"
cargo_ship.reversing_power_modifier = 0.75
cargo_ship.braking_force = 18
cargo_ship.friction_force = 0.35
cargo_ship.air_resistance = 0.005
cargo_ship.equipment_grid = "er-transport-equipment-grid"
cargo_ship.color = { r = 0.14, g = 0.48, b = 0.72, a = 1.0 }
cargo_ship.energy_source = {
  type = "burner",
  fuel_categories = { "chemical" },
  effectivity = 1.25,
  fuel_inventory_size = 4,
  smoke = cargo_ship.energy_source and cargo_ship.energy_source.smoke or nil
}
tint_sprite_tree(cargo_ship.pictures, SHIP_HULL_TINT)

local cargo_barge = table.deepcopy(data.raw["cargo-wagon"]["cargo-wagon"])
cargo_barge.name = "er-cargo-barge"
cargo_barge.icon, cargo_barge.icon_size = nil, nil
cargo_barge.icons = transport_icons("__base__/graphics/icons/cargo-wagon.png", { r = 0.38, g = 0.80, b = 0.95, a = 1.0 }, "er-precision-frame")
cargo_barge.localised_name = { "entity-name.er-cargo-barge" }
cargo_barge.localised_description = { "entity-description.er-cargo-barge" }
cargo_barge.minable = { mining_time = 0.6, result = "er-cargo-barge" }
cargo_barge.factoriopedia_simulation = nil
cargo_barge.collision_mask = table.deepcopy(SHIP_COLLISION_MASK)
cargo_barge.wheels = nil
cargo_barge.drive_over_tie_trigger = nil
cargo_barge.inventory_size = 120
cargo_barge.max_health = 1800
cargo_barge.weight = 2500
cargo_barge.max_speed = 0.45
cargo_barge.braking_force = 8
cargo_barge.friction_force = 0.35
cargo_barge.air_resistance = 0.006
cargo_barge.color = { r = 0.18, g = 0.52, b = 0.68, a = 1.0 }
tint_sprite_tree(cargo_barge.pictures, SHIP_HULL_TINT)
tint_sprite_tree(cargo_barge.horizontal_doors, SHIP_HULL_TINT)
tint_sprite_tree(cargo_barge.vertical_doors, SHIP_HULL_TINT)

local tanker_barge = table.deepcopy(data.raw["fluid-wagon"]["fluid-wagon"])
tanker_barge.name = "er-tanker-barge"
tanker_barge.icon, tanker_barge.icon_size = nil, nil
tanker_barge.icons = transport_icons("__base__/graphics/icons/fluid-wagon.png", { r = 0.40, g = 0.85, b = 0.98, a = 1.0 }, "er-molten-pool")
tanker_barge.localised_name = { "entity-name.er-tanker-barge" }
tanker_barge.localised_description = { "entity-description.er-tanker-barge" }
tanker_barge.minable = { mining_time = 0.6, result = "er-tanker-barge" }
tanker_barge.factoriopedia_simulation = nil
tanker_barge.collision_mask = table.deepcopy(SHIP_COLLISION_MASK)
tanker_barge.wheels = nil
tanker_barge.drive_over_tie_trigger = nil
tanker_barge.capacity = 150000
tanker_barge.max_health = 1800
tanker_barge.weight = 2500
tanker_barge.max_speed = 0.45
tanker_barge.braking_force = 8
tanker_barge.friction_force = 0.35
tanker_barge.air_resistance = 0.006
tint_sprite_tree(tanker_barge.pictures, SHIP_HULL_TINT)

data:extend({
  cargo_ship,
  cargo_barge,
  tanker_barge,
  {
    type = "item-with-entity-data",
    name = "er-cargo-ship",
    icons = table.deepcopy(cargo_ship.icons),
    subgroup = TRANSPORT_SUBGROUP,
    order = "a[maritime]-c[er-cargo-ship]",
    place_result = "er-cargo-ship",
    stack_size = 5
  },
  {
    type = "item-with-entity-data",
    name = "er-cargo-barge",
    icons = table.deepcopy(cargo_barge.icons),
    subgroup = TRANSPORT_SUBGROUP,
    order = "a[maritime]-d[er-cargo-barge]",
    place_result = "er-cargo-barge",
    stack_size = 5
  },
  {
    type = "item-with-entity-data",
    name = "er-tanker-barge",
    icons = table.deepcopy(tanker_barge.icons),
    subgroup = TRANSPORT_SUBGROUP,
    order = "a[maritime]-e[er-tanker-barge]",
    place_result = "er-tanker-barge",
    stack_size = 5
  }
})

-- ============================================================================
-- 5. Generic Airport Pad (`er-airport` — 6x6 Landing Pad + Red/Green Circuit)
--    - Implemented on ConstantCombinatorPrototype: unlike `container` or
--      `assembling-machine`, a constant combinator has NO physical item
--      `LuaInventory` (only virtual circuit signal sections used to emit
--      `signal-C`/`signal-T` telemetry), so perimeter inserters never drop
--      items into the pad itself and interact exclusively with landed aircraft!
-- ============================================================================
local airport = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
airport.name = "er-airport"
airport.icon, airport.icon_size = nil, nil
airport.icons = transport_icons("__base__/graphics/icons/roboport.png", { r = 0.92, g = 0.78, b = 0.42, a = 1.0 }, "er-blower")
airport.localised_name = { "entity-name.er-airport" }
airport.localised_description = { "entity-description.er-airport" }
airport.minable = { mining_time = 0.8, result = "er-airport" }
airport.fast_replaceable_group = nil
airport.factoriopedia_simulation = nil
airport.max_health = 1500
airport.collision_box = { { -2.8, -2.8 }, { 2.8, 2.8 } }
airport.selection_box = { { -3.0, -3.0 }, { 3.0, 3.0 } }
airport.tile_width = 6
airport.tile_height = 6
airport.selection_priority = 40
airport.circuit_wire_max_distance = 14

local airport_pad_sprite = {
  layers = {
    {
      filename = "__base__/graphics/entity/roboport/roboport-base.png",
      priority = "high",
      width = 228,
      height = 277,
      shift = util.by_pixel(2, -4),
      scale = 0.76,
      tint = { r = 0.82, g = 0.84, b = 0.86, a = 1.0 }
    },
    {
      filename = "__base__/graphics/entity/roboport/roboport-shadow.png",
      priority = "high",
      width = 294,
      height = 201,
      draw_as_shadow = true,
      shift = util.by_pixel(42, 14),
      scale = 0.76
    },
    {
      filename = "__base__/graphics/entity/radar/radar.png",
      priority = "high",
      width = 196,
      height = 254,
      x = 0,
      y = 0,
      shift = { -1.85, -1.95 },
      scale = 0.36,
      tint = { r = 0.90, g = 0.82, b = 0.65, a = 1.0 }
    },
    {
      filename = "__base__/graphics/entity/radar/radar-shadow.png",
      priority = "high",
      width = 336,
      height = 170,
      x = 0,
      y = 0,
      draw_as_shadow = true,
      shift = { -1.30, -1.70 },
      scale = 0.36
    }
  }
}
airport.sprites = {
  north = table.deepcopy(airport_pad_sprite),
  east  = table.deepcopy(airport_pad_sprite),
  south = table.deepcopy(airport_pad_sprite),
  west  = table.deepcopy(airport_pad_sprite)
}

local tower_wire_point = {
  shadow = { red = { -1.55, -1.65 }, green = { -1.45, -1.60 } },
  wire   = { red = { -1.85, -2.15 }, green = { -1.75, -2.10 } }
}
airport.circuit_wire_connection_points = {
  tower_wire_point,
  tower_wire_point,
  tower_wire_point,
  tower_wire_point
}

-- ============================================================================
-- 6. Heavy Cargo & Construction Aircraft (`er-cargo-aircraft` — `CarPrototype`)
--    - `collision_mask = { layers = {} }`, `render_layer = "air-object"`,
--      `has_belt_immunity = true`, `60` filtered `car_trunk` slots,
--      high-energy burner fuel, and `8x6` shared `equipment_grid`.
-- ============================================================================
local aircraft = table.deepcopy(data.raw["car"]["car"])
aircraft.name = "er-cargo-aircraft"
aircraft.icon, aircraft.icon_size = nil, nil
aircraft.icons = transport_icons("__base__/graphics/icons/car.png", { r = 0.95, g = 0.80, b = 0.38, a = 1.0 }, "er-electric-fan")
aircraft.localised_name = { "entity-name.er-cargo-aircraft" }
aircraft.localised_description = { "entity-description.er-cargo-aircraft" }
aircraft.minable = { mining_time = 0.6, result = "er-cargo-aircraft" }
aircraft.factoriopedia_simulation = nil
aircraft.collision_mask = { layers = {} }
aircraft.render_layer = "air-object"
aircraft.has_belt_immunity = true
aircraft.immune_to_all_impacts = true
aircraft.immune_to_cliff_impacts = true
aircraft.immune_to_rock_impacts = true
aircraft.immune_to_tree_impacts = true
aircraft.guns = nil
aircraft.turret_animation = nil
aircraft.turret_rotation_speed = nil
aircraft.turret_return_timeout = nil
aircraft.track_particle_triggers = nil

-- 5.2x5.2 physical hull box so 1-tile perimeter inserters around a 6x6 er-airport reach cleanly;
-- 4x4 selection box at higher priority so clicking a landed aircraft selects the aircraft first.
aircraft.collision_box = { { -2.6, -2.6 }, { 2.6, 2.6 } }
aircraft.selection_box = { { -2.0, -2.0 }, { 2.0, 2.0 } }
aircraft.tile_width = 5
aircraft.tile_height = 5
aircraft.selection_priority = 65

aircraft.max_health = 1200
aircraft.weight = 3500
aircraft.inventory_size = 60
aircraft.equipment_grid = "er-transport-equipment-grid"
aircraft.consumption = "2.4MW"
aircraft.effectivity = 0.90
aircraft.braking_force = (1800 * 1000) / 60
aircraft.friction_force = 0.003
aircraft.rotation_speed = 0.015
aircraft.energy_source = {
  type = "burner",
  fuel_categories = { "chemical" },
  effectivity = 1.0,
  fuel_inventory_size = 3,
  smoke = aircraft.energy_source and aircraft.energy_source.smoke or nil
}

scale_sprite_tree(aircraft.animation, 1.55)
scale_sprite_tree(aircraft.light_animation, 1.55)
tint_sprite_tree(aircraft.animation, { r = 0.86, g = 0.90, b = 0.95, a = 1.0 })

-- High-energy Aviation Fuel + Hidden Slot-Reservation Dummy Item (since car_trunk.supports_bar() == false)
local aviation_fuel = {
  type = "item",
  name = "er-aviation-fuel",
  icons = transport_icons("__base__/graphics/icons/rocket-fuel.png", { r = 0.50, g = 0.86, b = 1.0, a = 1.0 }, "er-distillation-stage"),
  subgroup = TRANSPORT_SUBGROUP,
  order = "b[aviation]-c[er-aviation-fuel]",
  fuel_categories = { "chemical" },
  fuel_value = "40MJ",
  fuel_acceleration_multiplier = 1.6,
  fuel_top_speed_multiplier = 1.25,
  stack_size = 20
}

local slot_lock_item = {
  type = "item",
  name = "er-aircraft-slot-lock",
  icons = {
    { icon = "__core__/graphics/cancel.png", icon_size = 64 }
  },
  subgroup = TRANSPORT_SUBGROUP,
  order = "z[hidden]-a[er-aircraft-slot-lock]",
  hidden = true,
  hidden_in_factoriopedia = true,
  stack_size = 1
}

data:extend({
  airport,
  aircraft,
  aviation_fuel,
  slot_lock_item,
  {
    type = "item",
    name = "er-airport",
    icons = table.deepcopy(airport.icons),
    subgroup = TRANSPORT_SUBGROUP,
    order = "b[aviation]-a[er-airport]",
    place_result = "er-airport",
    stack_size = 10
  },
  {
    type = "item-with-entity-data",
    name = "er-cargo-aircraft",
    icons = table.deepcopy(aircraft.icons),
    subgroup = TRANSPORT_SUBGROUP,
    order = "b[aviation]-b[er-cargo-aircraft]",
    place_result = "er-cargo-aircraft",
    stack_size = 5
  }
})

-- ============================================================================
-- 7. Crafting Recipes & Optional Macro-Transport Technologies
--    (Strictly optional branches; never gate main victory progression)
-- ============================================================================
local function item_ing(name, amount)
  return { type = "item", name = name, amount = amount }
end

data:extend({
  {
    type = "recipe",
    name = "er-shipping-lane",
    enabled = false,
    energy_required = 1.0,
    subgroup = TRANSPORT_SUBGROUP,
    order = "a[maritime]-a[er-shipping-lane]",
    ingredients = {
      item_ing("steel-plate", 1),
      item_ing("iron-stick", 2),
      item_ing("copper-plate", 1)
    },
    results = {
      { type = "item", name = "er-shipping-lane", amount = 2 }
    }
  },
  {
    type = "recipe",
    name = "er-port",
    enabled = false,
    energy_required = 4.0,
    subgroup = TRANSPORT_SUBGROUP,
    order = "a[maritime]-b[er-port]",
    ingredients = {
      item_ing("steel-plate", 10),
      item_ing("iron-gear-wheel", 6),
      item_ing("electronic-circuit", 6),
      item_ing("stone-brick", 12)
    },
    results = {
      { type = "item", name = "er-port", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-cargo-ship",
    enabled = false,
    energy_required = 8.0,
    subgroup = TRANSPORT_SUBGROUP,
    order = "a[maritime]-c[er-cargo-ship]",
    ingredients = {
      item_ing("engine-unit", 24),
      item_ing("steel-plate", 45),
      item_ing("iron-gear-wheel", 20),
      item_ing("electronic-circuit", 12)
    },
    results = {
      { type = "item", name = "er-cargo-ship", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-cargo-barge",
    enabled = false,
    energy_required = 6.0,
    subgroup = TRANSPORT_SUBGROUP,
    order = "a[maritime]-d[er-cargo-barge]",
    ingredients = {
      item_ing("steel-plate", 35),
      item_ing("iron-plate", 30),
      item_ing("iron-gear-wheel", 12)
    },
    results = {
      { type = "item", name = "er-cargo-barge", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-tanker-barge",
    enabled = false,
    energy_required = 6.0,
    subgroup = TRANSPORT_SUBGROUP,
    order = "a[maritime]-e[er-tanker-barge]",
    ingredients = {
      item_ing("steel-plate", 30),
      item_ing("storage-tank", 3),
      item_ing("pipe", 12),
      item_ing("iron-gear-wheel", 10)
    },
    results = {
      { type = "item", name = "er-tanker-barge", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-airport",
    enabled = false,
    energy_required = 10.0,
    subgroup = TRANSPORT_SUBGROUP,
    order = "b[aviation]-a[er-airport]",
    ingredients = {
      item_ing("concrete", 80),
      item_ing("steel-plate", 30),
      item_ing("advanced-circuit", 15),
      item_ing("radar", 1)
    },
    results = {
      { type = "item", name = "er-airport", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-cargo-aircraft",
    enabled = false,
    energy_required = 12.0,
    subgroup = TRANSPORT_SUBGROUP,
    order = "b[aviation]-b[er-cargo-aircraft]",
    ingredients = {
      item_ing("electric-engine-unit", 20),
      item_ing("er-precision-frame", 16),
      item_ing("steel-plate", 30),
      item_ing("advanced-circuit", 20)
    },
    results = {
      { type = "item", name = "er-cargo-aircraft", amount = 1 }
    }
  },
  {
    type = "recipe",
    name = "er-aviation-fuel",
    categories = { "chemistry" },
    enabled = false,
    energy_required = 6.0,
    allow_productivity = true,
    icons = table.deepcopy(aviation_fuel.icons),
    subgroup = TRANSPORT_SUBGROUP,
    order = "b[aviation]-c[er-aviation-fuel]",
    ingredients = {
      item_ing("solid-fuel", 2),
      { type = "fluid", name = "light-oil", amount = 20 },
      { type = "fluid", name = "petroleum-gas", amount = 10 }
    },
    results = {
      { type = "item", name = "er-aviation-fuel", amount = 1 }
    }
  },

  -- Optional Technologies
  {
    type = "technology",
    name = "er-maritime-shipping",
    icons = transport_icons("__base__/graphics/technology/railway.png", { r = 0.35, g = 0.84, b = 0.98, a = 1.0 }, "er-waterwheel", true),
    prerequisites = { "railway", "fluid-handling" },
    effects = {
      { type = "unlock-recipe", recipe = "er-shipping-lane" },
      { type = "unlock-recipe", recipe = "er-port" },
      { type = "unlock-recipe", recipe = "er-cargo-ship" },
      { type = "unlock-recipe", recipe = "er-cargo-barge" },
      { type = "unlock-recipe", recipe = "er-tanker-barge" }
    },
    unit = {
      count = 90,
      time = 20,
      ingredients = {
        { "automation-science-pack", 1 },
        { "logistic-science-pack", 1 }
      }
    },
    order = "c-er-transport-a[maritime-shipping]"
  },
  {
    type = "technology",
    name = "er-aviation-logistics",
    icons = transport_icons("__base__/graphics/technology/automobilism.png", { r = 0.96, g = 0.82, b = 0.40, a = 1.0 }, "er-electric-fan", true),
    prerequisites = { "er-maritime-shipping", "er-precision-engineering", "electric-engine", "concrete" },
    effects = {
      { type = "unlock-recipe", recipe = "er-airport" },
      { type = "unlock-recipe", recipe = "er-cargo-aircraft" },
      { type = "unlock-recipe", recipe = "er-aviation-fuel" }
    },
    unit = {
      count = 180,
      time = 25,
      ingredients = {
        { "automation-science-pack", 1 },
        { "logistic-science-pack", 1 },
        { "chemical-science-pack", 1 }
      }
    },
    order = "c-er-transport-b[aviation-logistics]"
  }
})
