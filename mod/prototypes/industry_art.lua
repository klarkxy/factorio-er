-- The slot shows the working end. Tile graphics and the renderer for actual
-- workshop machinery are independent. Apply after vanilla_style and the layout.
local M = {}
local art = "__engineering-revolution__/graphics/industry-art/"

-- File stem -> prototype kind. Deliberately scoped to authored inventory models.
-- In particular no inventory art is inferred from a tint or a recipe category.
local buildings = {
  ["er-hand-crank"] = "simple-entity-with-owner",
  ["er-windmill"] = "simple-entity-with-owner",
  ["er-shaft"] = "simple-entity-with-owner",
  ["er-mechanical-drill"] = "mining-drill",
  ["er-mechanical-assembler"] = "assembling-machine",
  ["er-research-center"] = "lab",
  ["er-large-windmill"] = "assembling-machine",
  ["er-waterwheel"] = "simple-entity-with-owner",
  ["er-combustion-engine"] = "assembling-machine",
  ["er-steam-engine"] = "storage-tank",
  ["er-high-pressure-turbine"] = "storage-tank",
  ["er-underground-shaft"] = "pipe-to-ground",
  ["er-gearbox"] = "simple-entity-with-owner",
  ["er-clutch"] = "lamp",
  ["er-flywheel"] = "assembling-machine",
  ["er-mechanical-inserter"] = "inserter",
  ["er-long-mechanical-inserter"] = "inserter",
  ["er-crusher-screener"] = "assembling-machine",
  ["er-precision-lathe"] = "assembling-machine",
  ["er-blower"] = "assembling-machine",
  ["er-electric-fan"] = "assembling-machine",
  ["er-cooling-fin"] = "heat-pipe",
  ["er-generator"] = "electric-energy-interface",
  ["er-electric-motor"] = "electric-energy-interface",
  ["er-electric-heater"] = "reactor",
  ["er-firebox"] = "reactor",
  ["er-heat-pipe"] = "heat-pipe",
  ["er-underground-heat-pipe"] = "assembling-machine",
  ["er-basic-smelter"] = "furnace",
  ["er-combustion-chamber"] = "reactor",
  ["er-central-smelter"] = "furnace",
  ["er-heat-boiler"] = "boiler",
  ["er-thermal-accumulator"] = "heat-pipe",
  ["er-waste-heat-recoverer"] = "heat-interface",
  ["er-fission-reactor"] = "reactor",
  ["er-geothermal-well"] = "mining-drill",
  ["er-solid-incinerator"] = "assembling-machine",
  ["er-blast-furnace"] = "assembling-machine",
  ["er-molten-pool"] = "storage-tank",
  ["er-casting-machine"] = "assembling-machine",
  ["er-rolling-mill"] = "assembling-machine",
  ["er-scrap-recycler"] = "assembling-machine",
  ["er-distillation-stage"] = "assembling-machine",
  ["er-reflux-condenser"] = "assembling-machine",
  ["er-flare-stack"] = "assembling-machine",
  ["er-bioreactor"] = "assembling-machine",
  ["er-heat-exchanger"] = "assembling-machine",
  ["er-heat-pump"] = "assembling-machine",
  ["er-cooling-tower"] = "assembling-machine",
  ["er-effluent-evaporator"] = "assembling-machine",
  ["er-fusion-reactor"] = "assembling-machine",
  ["er-laser-emitter"] = "electric-energy-interface",
  ["er-solar-heliostat"] = "simple-entity-with-owner",
  ["er-optical-mirror"] = "simple-entity-with-owner",
  ["er-beam-splitter"] = "simple-entity-with-owner",
  ["er-beam-combiner"] = "simple-entity-with-owner",
  ["er-focusing-lens"] = "assembling-machine",
  ["er-optical-shutter"] = "lamp",
  ["er-underground-optics"] = "simple-entity-with-owner",
  ["er-optical-absorber"] = "heat-interface",
  ["er-optical-pv"] = "electric-energy-interface",
  ["er-optical-processor"] = "assembling-machine",
  ["er-magnet-pole"] = "electric-energy-interface",
  ["er-superconducting-coil"] = "assembling-machine",
  ["er-magnetic-sorter"] = "assembling-machine",
  ["er-induction-heater"] = "furnace",
  ["er-particle-injector"] = "electric-energy-interface",
  ["er-accelerator-cavity"] = "electric-energy-interface",
  ["er-bending-magnet"] = "electric-energy-interface",
  ["er-beam-extractor"] = "simple-entity-with-owner",
  ["er-particle-target"] = "assembling-machine",
  ["er-sensor-bridge"] = "constant-combinator",
  ["er-analog-gauge"] = "simple-entity-with-owner",
  ["er-signal-filter"] = "decider-combinator",
  ["er-signal-delay"] = "decider-combinator",
  ["er-signal-timer"] = "constant-combinator",
  ["er-pulse-counter"] = "arithmetic-combinator",
  ["er-memory-latch"] = "decider-combinator",
  ["er-hysteresis-switch"] = "decider-combinator",
  ["er-signal-selector"] = "decider-combinator",
  ["er-step-sequencer"] = "constant-combinator",
  ["er-rocket-assembly-bay"] = "assembling-machine",
  ["er-propellant-umbilical"] = "assembling-machine",
  ["er-launch-control-station"] = "assembling-machine",
  ["er-launch-pad"] = "rocket-silo",
  ["er-mechanical-turret"] = "ammo-turret",
  ["er-steam-turret"] = "fluid-turret",
  ["er-prism-tower"] = "electric-energy-interface",
  ["er-cryo-turret"] = "fluid-turret",
  ["er-fire-control-center"] = "lamp",
  ["er-heavy-artillery"] = "artillery-turret",
  ["er-rock-embankment"] = "simple-entity-with-owner",
  ["er-shipping-lane"] = "straight-rail",
  ["er-port"] = "train-stop",
  ["er-cargo-ship"] = "locomotive",
  ["er-cargo-barge"] = "cargo-wagon",
  ["er-tanker-barge"] = "fluid-wagon",
  ["er-airport"] = "constant-combinator",
  ["er-cargo-aircraft"] = "car",
  ["er-bucket-wheel-excavator"] = "mining-drill",
  ["er-deep-crust-borehole"] = "assembling-machine",
  ["er-forging-press"] = "assembling-machine",
  ["er-mass-driver-launcher"] = "container",
  ["er-mass-driver-catcher"] = "container",

  -- Retained industrial buildings. Missing optional entities are skipped.
  ["accumulator"] = "accumulator",
  ["active-provider-chest"] = "logistic-container",
  ["arithmetic-combinator"] = "arithmetic-combinator",
  ["big-electric-pole"] = "electric-pole",
  ["buffer-chest"] = "logistic-container",
  ["bulk-inserter"] = "inserter",
  ["cargo-landing-pad"] = "cargo-landing-pad",
  ["centrifuge"] = "assembling-machine",
  ["chemical-plant"] = "assembling-machine",
  ["constant-combinator"] = "constant-combinator",
  ["decider-combinator"] = "decider-combinator",
  ["display-panel"] = "display-panel",
  ["electric-mining-drill"] = "mining-drill",
  ["express-splitter"] = "splitter",
  ["express-transport-belt"] = "transport-belt",
  ["express-underground-belt"] = "underground-belt",
  ["fast-inserter"] = "inserter",
  ["fast-splitter"] = "splitter",
  ["fast-transport-belt"] = "transport-belt",
  ["fast-underground-belt"] = "underground-belt",
  ["flamethrower-turret"] = "fluid-turret",
  ["gate"] = "gate",
  ["gun-turret"] = "ammo-turret",
  ["heat-exchanger"] = "boiler",
  ["inserter"] = "inserter",
  ["iron-chest"] = "container",
  ["land-mine"] = "land-mine",
  ["laser-turret"] = "electric-turret",
  ["long-handed-inserter"] = "inserter",
  ["medium-electric-pole"] = "electric-pole",
  ["offshore-pump"] = "offshore-pump",
  ["oil-refinery"] = "assembling-machine",
  ["passive-provider-chest"] = "logistic-container",
  ["pipe"] = "pipe",
  ["pipe-to-ground"] = "pipe-to-ground",
  ["power-switch"] = "power-switch",
  ["programmable-speaker"] = "programmable-speaker",
  ["pump"] = "pump",
  ["pumpjack"] = "mining-drill",
  ["radar"] = "radar",
  ["rail"] = "straight-rail",
  ["rail-chain-signal"] = "rail-chain-signal",
  ["rail-signal"] = "rail-signal",
  ["recycler"] = "furnace",
  ["requester-chest"] = "logistic-container",
  ["roboport"] = "roboport",
  ["selector-combinator"] = "selector-combinator",
  ["small-electric-pole"] = "electric-pole",
  ["small-lamp"] = "lamp",
  ["solar-panel"] = "solar-panel",
  ["splitter"] = "splitter",
  ["stack-inserter"] = "inserter",
  ["steam-turbine"] = "generator",
  ["steel-chest"] = "container",
  ["stone-wall"] = "wall",
  ["storage-chest"] = "logistic-container",
  ["storage-tank"] = "storage-tank",
  ["substation"] = "electric-pole",
  ["train-stop"] = "train-stop",
  ["transport-belt"] = "transport-belt",
  ["turbo-splitter"] = "splitter",
  ["turbo-transport-belt"] = "transport-belt",
  ["turbo-underground-belt"] = "underground-belt",
  ["underground-belt"] = "underground-belt",
  ["wooden-chest"] = "container",
}

-- Tabs have their own dioramas, even when only one machine is available.
local groups = {
  ["tab-logistics"] = "logistics",
  ["tab-production"] = "production",
  ["tab-intermediate-products"] = "intermediate-products",
  ["tab-engineering-revolution"] = "engineering-revolution",
  ["tab-er-thermal-process"] = "er-thermal-process",
  ["tab-er-advanced-tech"] = "er-advanced-tech",
  ["tab-er-control-logistics"] = "er-control-logistics",
  ["tab-er-materials-cards"] = "er-materials-cards",
  ["tab-combat"] = "combat",
  ["tab-space"] = "space",
  ["tab-fluids"] = "fluids",
  ["tab-signals"] = "signals",
}

local function single_icon(proto, path, size)
  if not proto then return end
  proto.icons = nil
  proto.icon = path
  proto.icon_size = size
end

local function item_named(name)
  return data.raw.item[name]
    or data.raw["item-with-entity-data"][name]
    or data.raw["rail-planner"][name]
end

local function place_icon(item, kind, path)
  local bucket = data.raw[kind]
  local entity = bucket and bucket[item.place_result]
  single_icon(entity, path, 64)
  -- The planner also places curves, diagonals and (optionally) elevated
  -- sections. A ramp has its own item, so it keeps its own silhouette.
  if item.type == "rail-planner" then
    for _, rail in ipairs(item.rails or {}) do
      local rail_kind = rail:gsub("^er%-water%-", "")
      if rail_kind ~= "rail-ramp" and data.raw[rail_kind] then
        single_icon(data.raw[rail_kind][rail], path, 64)
      end
    end
  end
end

-- Some recipes store a copy of the machine icon at data.lua time, e.g. the
-- lathe on a precision card or the heat pipe under an Invar plate. Update the
-- machine layer only. Preserve scale, shift, tint and the other route markers.
local function refresh_layers(proto, replacements)
  if proto.icon and replacements[proto.icon] then
    proto.icon = replacements[proto.icon]
    proto.icon_size = 64
  end
  for _, layer in ipairs(proto.icons or {}) do
    local path = replacements[layer.icon]
    if path then
      layer.icon = path
      layer.icon_size = 64
    end
  end
end

function M.apply()
  local replacements = {}
  for name, kind in pairs(buildings) do
    local item = item_named(name)
    if item and item.place_result then
      local path = art .. name .. ".png"
      -- Only unambiguous ER-owned pictures may propagate to composed recipes.
      -- A base pumpjack, for example, was shared with the geothermal well.
      local old = item.icon or (item.icons and #item.icons == 1 and item.icons[1].icon)
      if old and old:find("__engineering-revolution__/graphics/", 1, true) == 1 then
        replacements[old] = path
      end
      single_icon(item, path, 64)
      place_icon(item, kind, path)
      single_icon(data.raw.recipe[name], path, 64)
    end
  end
  -- Include module badges and turret ammo categories before the recycler
  -- copies their layers. Keep the tint, scale and offset of each badge.
  for _, kind in ipairs({"item", "recipe", "tool", "module", "ammo-category"}) do
    for name, prototype in pairs(data.raw[kind] or {}) do
      if name:sub(1, 3) == "er-" then refresh_layers(prototype, replacements) end
    end
  end
  -- The equipment grid reads a Sprite rather than the inventory icon layers.
  local batteries = data.raw["battery-equipment"]
  local cell = batteries and batteries["er-flywheel-cell"]
  local sprite = cell and cell.sprite
  if sprite and replacements[sprite.filename] then
    sprite.filename = replacements[sprite.filename]
  end
  -- Casting and alloy recipes use the pipe as their main layer. The mill
  -- recipe previously showed only the machine, so keep it as a route marker.
  for _, name in ipairs({"er-cast-pipe", "er-brass-pipe"}) do
    local recipe = data.raw.recipe[name]
    if recipe and recipe.icons and recipe.icons[1] then
      recipe.icons[1].icon = art .. "pipe.png"
      recipe.icons[1].icon_size = 64
    end
  end
  local rail = data.raw.recipe["er-roll-rail"]
  if rail then
    rail.icon, rail.icon_size = nil, nil
    rail.icons = {
      { icon = art .. "rail.png", icon_size = 64 },
      { icon = art .. "er-rolling-mill.png", icon_size = 64, scale = 0.24, shift = {8, 8} }
    }
  end
  for stem, name in pairs(groups) do
    single_icon(data.raw["item-group"][name], art .. stem .. ".png", 128)
  end
end

return M
