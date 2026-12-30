-- Shared Engineering Equipment Grid & Expanded Field Modules (Issue #33).
-- Personal armors and vehicles (car, tank, locomotive, and future ships/aircraft)
-- share "er-engineering-grid" modules while keeping leg exoskeletons/boots armor-only
-- and drivetrain overdrives vehicle-only.

local gfx = require("prototypes.sounds_and_sprites")
local group = "er-field-gear"

if not (data.raw["equipment-category"] and data.raw["equipment-category"]["er-engineering-grid"]) then
  data:extend({ { type = "equipment-category", name = "er-engineering-grid" } })
end
if not (data.raw["equipment-category"] and data.raw["equipment-category"]["er-vehicle-grid"]) then
  data:extend({ { type = "equipment-category", name = "er-vehicle-grid" } })
end

data:extend({
  {
    type = "item-subgroup", name = group, group = "engineering-revolution", order = "n-field-gear",
    localised_name = { "item-subgroup-name." .. group }
  },
  -- Dedicated personal armor grids
  {
    type = "equipment-grid", name = "er-starter-equipment-grid",
    width = 6, height = 4, equipment_categories = { "armor", "er-engineering-grid" }
  },
  {
    type = "equipment-grid", name = "er-work-equipment-grid",
    width = 6, height = 6, equipment_categories = { "armor", "er-engineering-grid" }
  },
  {
    type = "equipment-grid", name = "er-mobility-equipment-grid",
    width = 8, height = 8, equipment_categories = { "armor", "er-engineering-grid" }
  },
  {
    type = "equipment-grid", name = "er-exosuit-equipment-grid",
    width = 10, height = 12, equipment_categories = { "armor", "er-engineering-grid" }
  },
  -- Dedicated vehicle grids (shared engineering modules + vehicle overdrive; no leg boots/exoskeletons)
  {
    type = "equipment-grid", name = "er-car-equipment-grid",
    width = 6, height = 6, equipment_categories = { "er-engineering-grid", "er-vehicle-grid" }
  },
  {
    type = "equipment-grid", name = "er-tank-equipment-grid",
    width = 8, height = 6, equipment_categories = { "er-engineering-grid", "er-vehicle-grid" }
  },
  {
    type = "equipment-grid", name = "er-locomotive-equipment-grid",
    width = 8, height = 6, equipment_categories = { "er-engineering-grid", "er-vehicle-grid" }
  },
  {
    type = "equipment-grid", name = "er-vehicle-equipment-grid",
    width = 8, height = 6, equipment_categories = { "er-engineering-grid", "er-vehicle-grid" }
  },
  {
    type = "equipment-grid", name = "er-transport-equipment-grid",
    width = 8, height = 6, equipment_categories = { "er-engineering-grid", "er-vehicle-grid" }
  }
})

local function append_unique(list, value)
  for _, existing in ipairs(list) do
    if existing == value then return end
  end
  list[#list + 1] = value
end

-- Allow vanilla & Space Age personal armors and spidertron to mount shared engineering modules.
for _, grid_name in ipairs({
  "small-equipment-grid", "medium-equipment-grid", "large-equipment-grid",
  "spidertron-equipment-grid", "huge-equipment-grid"
}) do
  local grid = data.raw["equipment-grid"][grid_name]
  if grid and grid.equipment_categories then
    append_unique(grid.equipment_categories, "er-engineering-grid")
  end
end

-- Allow eligible vanilla & Space Age equipment to transfer into vehicle engineering grids.
-- Legged movement, belt-immunity, and character toolbelts stay strictly in "armor".
for _, eq_type in ipairs({
  "solar-panel-equipment", "generator-equipment", "battery-equipment",
  "roboport-equipment", "energy-shield-equipment", "active-defense-equipment",
  "night-vision-equipment"
}) do
  for _, proto in pairs(data.raw[eq_type] or {}) do
    proto.categories = proto.categories or { "armor" }
    append_unique(proto.categories, "er-engineering-grid")
  end
end

-- Enable mobile construction & engineering grids on ground vehicles, rail locomotives,
-- and future ships/aircraft (#32) without mutating shared vanilla armor grids.
if data.raw.car["car"] then
  data.raw.car["car"].equipment_grid = "er-car-equipment-grid"
  data.raw.car["car"].trash_inventory_size = math.max(data.raw.car["car"].trash_inventory_size or 0, 20)
end
if data.raw.car["tank"] then
  data.raw.car["tank"].equipment_grid = "er-tank-equipment-grid"
  data.raw.car["tank"].trash_inventory_size = math.max(data.raw.car["tank"].trash_inventory_size or 0, 20)
end
if data.raw.locomotive["locomotive"] then
  data.raw.locomotive["locomotive"].equipment_grid = "er-locomotive-equipment-grid"
  data.raw.locomotive["locomotive"].allow_robot_dispatch_in_automatic_mode = true
end
for _, veh_spec in ipairs({
  { kind = "locomotive", name = "er-cargo-ship", grid = "er-vehicle-equipment-grid" },
  { kind = "car", name = "er-cargo-aircraft", grid = "er-vehicle-equipment-grid" }
}) do
  local veh = data.raw[veh_spec.kind] and data.raw[veh_spec.kind][veh_spec.name]
  if veh then
    if not veh.equipment_grid then
      veh.equipment_grid = veh_spec.grid
    else
      local g = data.raw["equipment-grid"][veh.equipment_grid]
      if g and g.equipment_categories then
        append_unique(g.equipment_categories, "er-engineering-grid")
        append_unique(g.equipment_categories, "er-vehicle-grid")
      end
    end
  end
end

local function marked_icon(source, badge, domain, tech)
  local base = source.icons and table.deepcopy(source.icons[1])
    or { icon = source.icon, icon_size = source.icon_size or (tech and 256 or 64) }
  local mark = gfx.icons(badge, domain)[1]
  mark.scale = tech and 0.9 or 0.23
  mark.shift = tech and { 32, 32 } or { 8, 8 }
  return { base, mark }
end

local function part(name, amount)
  return { type = "item", name = name, amount = amount }
end

-- No recipe consumes another suit. A loaded grid can stay intact as a second loadout.
local function craft(source, name, order, icons, seconds, ingredients, start_enabled)
  local item = table.deepcopy(source)
  item.name, item.order, item.subgroup = name, order, group
  item.icon, item.icons = nil, icons
  item.factoriopedia_simulation = nil
  item.localised_name = { "item-name." .. name }
  item.localised_description = { "item-description." .. name }
  data:extend({
    item,
    {
      type = "recipe", name = name, enabled = start_enabled == true,
      subgroup = group, order = order, energy_required = seconds,
      ingredients = ingredients, results = { part(name, 1) },
      allow_productivity = false
    }
  })
  return item
end

local function suit(base, name, order, domain, grid_name, bonus, resistances, seconds, ingredients, start_enabled)
  local armor = craft(data.raw.armor[base], name, order, gfx.icons(name, domain), seconds, ingredients, start_enabled)
  armor.equipment_grid = grid_name
  armor.inventory_size_bonus = bonus
  armor.resistances = resistances
  -- Reuse the corresponding character pose and corpse, without replacing any vanilla mappings.
  local character = data.raw.character.character
  for _, animation in ipairs(character and character.animations or {}) do
    for _, match in ipairs(animation.armors or {}) do
      if match == base then
        table.insert(animation.armors, name)
        break
      end
    end
  end
  local corpse = data.raw["character-corpse"]["character-corpse"]
  if corpse and corpse.armor_picture_mapping then
    corpse.armor_picture_mapping[name] = corpse.armor_picture_mapping[base]
  end
end

suit("modular-armor", "er-starter-suit", "a0", "mechanical", "er-starter-equipment-grid", 10, {
  { type = "physical", decrease = 2, percent = 15 },
  { type = "fire", percent = 35 },
  { type = "explosion", decrease = 2, percent = 10 }
}, 4, {
  part("iron-plate", 10), part("copper-plate", 6), part("er-shaft", 4)
}, true)

suit("modular-armor", "er-work-suit", "a1", "mechanical", "er-work-equipment-grid", 10, {
  { type = "physical", decrease = 3, percent = 20 },
  { type = "fire", percent = 50 },
  { type = "explosion", decrease = 5, percent = 15 }
}, 8, {
  part("steel-plate", 12), part("er-shaft", 4), part("copper-plate", 12), part("electronic-circuit", 8)
})

suit("power-armor", "er-mobility-armor", "a2", "power", "er-mobility-equipment-grid", 20, {
  { type = "physical", decrease = 6, percent = 25 },
  { type = "acid", percent = 30 },
  { type = "fire", percent = 65 },
  { type = "explosion", decrease = 25, percent = 30 }
}, 16, {
  part("er-precision-frame", 12), part("er-electric-motor", 4),
  part("steel-plate", 20), part("advanced-circuit", 20), part("battery", 12)
})

suit("power-armor-mk2", "er-engineering-exosuit", "a3", "highenergy", "er-exosuit-equipment-grid", 50, {
  { type = "physical", decrease = 8, percent = 30 },
  { type = "acid", percent = 45 },
  { type = "fire", percent = 80 },
  { type = "explosion", decrease = 40, percent = 40 }
}, 60, {
  part("er-high-energy-matrix", 40), part("er-precision-frame", 75), part("er-superconducting-wire", 100),
  part("processing-unit", 60), part("low-density-structure", 80), part("er-electric-motor", 8)
})

local function device(kind, base, name, order, badge, domain, categories, seconds, ingredients, start_enabled)
  local source = data.raw.item[base]
  local item = craft(source, name, order, marked_icon(source, badge, domain), seconds, ingredients, start_enabled)
  item.place_as_equipment_result = name
  local equipment = table.deepcopy(data.raw[kind][base])
  equipment.name, equipment.order, equipment.take_result = name, order, name
  equipment.localised_name, equipment.localised_description = item.localised_name, item.localised_description
  equipment.categories = table.deepcopy(categories)
  equipment.sprite = table.deepcopy(equipment.sprite)
  equipment.sprite.tint = gfx.DOMAIN_COLORS[domain]
  data:extend({ equipment })
  return equipment
end

local SHARED_CATS  = { "armor", "er-engineering-grid" }
local ARMOR_ONLY   = { "armor" }
local VEHICLE_ONLY = { "er-vehicle-grid" }

-- 1. Energy Generation
local pack = device("generator-equipment", "fission-reactor-equipment", "er-thermal-pack",
  "b1", "er-combustion-chamber", "thermal", SHARED_CATS, 5, {
    part("er-generator", 1), part("er-heat-pipe", 3), part("steel-plate", 4), part("electronic-circuit", 6)
  })
pack.shape = { type = "full", width = 2, height = 2 }
pack.sprite.scale = 0.25
pack.power = "120kW"
pack.burner = { type = "burner", fuel_categories = { "chemical" }, fuel_inventory_size = 1, effectivity = 0.8 }

local solar = device("solar-panel-equipment", "solar-panel-equipment", "er-solar-concentrator",
  "b3", "er-focusing-lens", "optics", SHARED_CATS, 10, {
    part("er-optical-pv", 2), part("er-focusing-lens", 2), part("er-optical-mirror", 4),
    part("advanced-circuit", 10)
  })
solar.shape = { type = "full", width = 2, height = 2 }
solar.sprite.scale = 1
solar.power = "200kW"

local fusion = device("generator-equipment", "fission-reactor-equipment", "er-portable-fusion-core",
  "b4", "er-particle-injector", "highenergy", SHARED_CATS, 30, {
    part("er-high-energy-matrix", 20), part("er-precision-frame", 25),
    part("er-superconducting-wire", 40), part("processing-unit", 30), part("low-density-structure", 20)
  })
fusion.shape = { type = "full", width = 4, height = 4 }
fusion.power = "1200kW"

-- 2. Energy Storage
local cell = device("battery-equipment", "battery-equipment", "er-flywheel-cell",
  "b2", "er-flywheel", "mechanical", SHARED_CATS, 3, {
    part("er-flywheel", 1), part("copper-cable", 10), part("electronic-circuit", 4)
  })
cell.shape = { type = "full", width = 1, height = 1 }
cell.sprite = { filename = gfx.icons("er-flywheel", "mechanical")[1].icon, size = 64, scale = 0.5 }
cell.energy_source.buffer_capacity = "3MJ"
cell.energy_source.input_flow_limit = "600kW"
cell.energy_source.output_flow_limit = "600kW"

local supercap = device("battery-equipment", "battery-mk2-equipment", "er-supercapacitor-bank",
  "b5", "er-superconducting-coil", "power", SHARED_CATS, 12, {
    part("er-superconducting-wire", 6), part("battery", 10),
    part("er-precision-frame", 4), part("advanced-circuit", 8)
  })
supercap.shape = { type = "full", width = 2, height = 2 }
supercap.sprite = {
  filename = "__base__/graphics/equipment/energy-shield-mk2-equipment.png",
  width = 128, height = 128, priority = "medium", scale = 0.5,
  tint = gfx.DOMAIN_COLORS.power
}
supercap.energy_source.buffer_capacity = "40MJ"
supercap.energy_source.input_flow_limit = "4MW"
supercap.energy_source.output_flow_limit = "4MW"

-- 3. Construction & Fast-Charging
local starter_port = device("roboport-equipment", "personal-roboport-equipment", "er-starter-roboport",
  "c0", "er-mechanical-assembler", "mechanical", SHARED_CATS, 8, {
    part("iron-plate", 10), part("iron-gear-wheel", 8),
    part("copper-plate", 6), part("electronic-circuit", 4)
  }, true)
starter_port.construction_radius, starter_port.robot_limit = 18, 10
starter_port.charging_station_count, starter_port.charging_energy = 2, "250kW"
starter_port.energy_source.buffer_capacity, starter_port.energy_source.input_flow_limit = "6MJ", "800kW"
starter_port.spawn_minimum = "500kJ"

local port = device("roboport-equipment", "personal-roboport-equipment", "er-field-roboport",
  "c2", "er-precision-frame", "pneumatic", SHARED_CATS, 12, {
    part("er-precision-frame", 6), part("flying-robot-frame", 2), part("battery", 12),
    part("advanced-circuit", 8)
  })
port.construction_radius, port.robot_limit = 24, 6
port.charging_station_count, port.charging_energy = 2, "500kW"
port.energy_source.buffer_capacity, port.energy_source.input_flow_limit = "12MJ", "1200kW"
port.spawn_minimum = "1MJ"

local charger = device("roboport-equipment", "personal-roboport-mk2-equipment", "er-robo-fast-charger",
  "c2b", "er-electric-heater", "power", SHARED_CATS, 10, {
    part("er-precision-frame", 4), part("copper-cable", 12),
    part("battery", 8), part("advanced-circuit", 6)
  })
charger.shape = { type = "full", width = 2, height = 1 }
charger.sprite.scale = 0.25
charger.construction_radius, charger.robot_limit = 8, 0
charger.charging_station_count, charger.charging_energy = 4, "800kW"
charger.energy_source.buffer_capacity, charger.energy_source.input_flow_limit = "16MJ", "3600kW"
charger.spawn_minimum = "1MJ"

-- 4. Mobility (Armor-only legs vs Vehicle-only drivetrain overdrive)
local boots = device("movement-bonus-equipment", "exoskeleton-equipment", "er-servo-boots",
  "c1", "er-clutch", "mechanical", ARMOR_ONLY, 4, {
    part("er-electric-motor", 1), part("er-clutch", 2), part("steel-plate", 4), part("electronic-circuit", 6)
  })
boots.shape = { type = "full", width = 1, height = 2 }
boots.sprite.scale = 0.25
boots.movement_bonus, boots.energy_consumption = 0.07, "50kW"

local overdrive = device("movement-bonus-equipment", "exoskeleton-equipment", "er-vehicle-overdrive",
  "c1b", "er-electric-motor", "power", VEHICLE_ONLY, 12, {
    part("er-electric-motor", 2), part("er-precision-frame", 4),
    part("iron-gear-wheel", 8), part("advanced-circuit", 8)
  })
overdrive.shape = { type = "full", width = 2, height = 2 }
overdrive.sprite.scale = 0.25
overdrive.movement_bonus, overdrive.energy_consumption = 0.25, "180kW"

-- 5. Shields & Point Defense
local shield = device("energy-shield-equipment", "energy-shield-equipment", "er-flux-shield",
  "c3", "er-superconducting-coil", "electromagnetism", SHARED_CATS, 12, {
    part("er-superconducting-coil", 1), part("er-precision-frame", 4),
    part("battery", 12), part("advanced-circuit", 8)
  })
shield.max_shield_value, shield.energy_per_shield = 80, "25kJ"
shield.energy_source.buffer_capacity, shield.energy_source.input_flow_limit = "300kJ", "600kW"

local pdt = device("active-defense-equipment", "personal-laser-defense-equipment", "er-point-defense-turret",
  "c4", "er-laser-emitter", "optics", SHARED_CATS, 14, {
    part("er-precision-frame", 4), part("er-focusing-lens", 2),
    part("er-electric-motor", 1), part("advanced-circuit", 10)
  })
pdt.shape = { type = "full", width = 2, height = 2 }
pdt.automatic = true
pdt.energy_source.buffer_capacity = "350kJ"
pdt.energy_source.input_flow_limit = "700kW"
pdt.attack_parameters.cooldown = 15
pdt.attack_parameters.range = 18
pdt.attack_parameters.damage_modifier = 0.6
pdt.attack_parameters.ammo_type.energy_consumption = "35kJ"

-- 6. Sensing, Resource Survey & Field Auto-Repair / Engineering Monitor
local scanner = device("active-defense-equipment", "discharge-defense-equipment", "er-portable-radar-scanner",
  "c5", "er-optical-mirror", "optics", SHARED_CATS, 10, {
    part("radar", 1), part("er-precision-frame", 4),
    part("electronic-circuit", 6), part("copper-cable", 4)
  })
scanner.shape = { type = "full", width = 2, height = 2 }
scanner.automatic = false
scanner.energy_source = {
  type = "electric", usage_priority = "secondary-input",
  buffer_capacity = "600kJ", input_flow_limit = "300kW"
}

local monitor = device("active-defense-equipment", "discharge-defense-equipment", "er-auto-repair-monitor",
  "c6", "er-waste-heat-recoverer", "thermal", SHARED_CATS, 10, {
    part("er-precision-frame", 4), part("advanced-circuit", 4),
    part("iron-gear-wheel", 4), part("copper-cable", 4)
  })
monitor.shape = { type = "full", width = 2, height = 2 }
monitor.automatic = false
monitor.energy_source = {
  type = "electric", usage_priority = "secondary-input",
  buffer_capacity = "600kJ", input_flow_limit = "300kW"
}

-- ============================================================================
-- Civilian Ground Equipment Technologies
-- ============================================================================
local function science(count, seconds, ...)
  local ingredients = { { "automation-science-pack", 1 }, { "logistic-science-pack", 1 } }
  for _, pack_name in ipairs({ ... }) do
    ingredients[#ingredients + 1] = { pack_name, 1 }
  end
  return { count = count, time = seconds, ingredients = ingredients }
end

local blue, purple, yellow, field = "chemical-science-pack", "production-science-pack",
  "utility-science-pack", "er-engineering-data"

local function research(name, icons, prerequisites, unit, recipes)
  local effects = {}
  for _, recipe in ipairs(recipes or { name }) do
    effects[#effects + 1] = { type = "unlock-recipe", recipe = recipe }
  end
  data:extend({ {
    type = "technology", name = name, order = "z-er-gear[" .. name .. "]",
    icons = icons,
    prerequisites = prerequisites, unit = unit, effects = effects
  } })
end

research("er-work-suit", gfx.tech_icons("er-work-suit", "mechanical"),
  { "er-electrification" }, science(60, 15),
  { "er-work-suit", "er-thermal-pack", "er-flywheel-cell", "er-servo-boots" })
research("er-mobility-armor", gfx.tech_icons("er-mobility-armor", "power"),
  { "er-work-suit", "er-precision-engineering", "battery" }, science(180, 30, blue))
research("er-field-roboport",
  marked_icon(data.raw.technology["personal-roboport-equipment"], "er-precision-frame", "pneumatic", true),
  { "er-mobility-armor", "construction-robotics" }, science(150, 20, blue),
  { "er-field-roboport", "er-robo-fast-charger", "er-auto-repair-monitor" })
research("er-vehicle-engineering",
  marked_icon(data.raw.technology["automobilism"], "er-electric-motor", "power", true),
  { "er-mobility-armor", "automobilism", "radar" }, science(160, 25, blue),
  { "er-vehicle-overdrive", "er-portable-radar-scanner" })
research("er-flux-shield",
  marked_icon(data.raw.technology["energy-shield-equipment"], "er-superconducting-coil", "electromagnetism", true),
  { "er-mobility-armor", "er-superconductivity" }, science(300, 30, blue, field),
  { "er-flux-shield", "er-supercapacitor-bank" })
research("er-solar-concentrator",
  marked_icon(data.raw.technology["solar-panel-equipment"], "er-focusing-lens", "optics", true),
  { "er-mobility-armor", "er-industrial-optics" }, science(250, 30, blue, field))
research("er-point-defense-turret",
  marked_icon(data.raw.technology["personal-laser-defense-equipment"] or data.raw.technology["er-industrial-optics"], "er-laser-emitter", "optics", true),
  { "er-solar-concentrator" }, science(220, 30, blue, field))
research("er-engineering-exosuit", gfx.tech_icons("er-engineering-exosuit", "highenergy"),
  { "er-mobility-armor", "er-particle-acceleration", yellow }, science(900, 45, blue, yellow, field))
research("er-portable-fusion-core",
  marked_icon(data.raw.technology["fission-reactor-equipment"] or data.raw.technology["er-particle-acceleration"], "er-particle-injector", "highenergy", true),
  { "er-engineering-exosuit" }, science(600, 45, blue, yellow, field))

-- A native craft trigger rewards building the suit. These are force bonuses,
-- independent of the currently equipped armor. Cap reach and crafting at three upgrades.
local calibration = science(nil, 45, blue, purple, yellow, field)
calibration.count_formula = "1000*3^(L-1)"
data:extend({
  {
    type = "technology", name = "er-field-commissioning", order = "z-er-gear[commissioning]",
    icons = marked_icon(data.raw.technology["power-armor-mk2"], "er-engineering-data", "intermediates", true),
    prerequisites = { "er-engineering-exosuit" },
    research_trigger = { type = "craft-item", item = "er-engineering-exosuit", count = 1 },
    effects = {
      { type = "character-build-distance", modifier = 2 },
      { type = "character-reach-distance", modifier = 2 }
    }
  },
  {
    type = "technology", name = "er-field-engineering-1", order = "z-er-gear[field-engineering]",
    icons = marked_icon(data.raw.technology["construction-robotics"], "er-high-energy-matrix", "highenergy", true),
    prerequisites = {
      "er-field-commissioning", "er-field-roboport", "er-flux-shield",
      "er-solar-concentrator", "er-ground-joint-trial", purple
    },
    max_level = 3, upgrade = true, unit = calibration,
    effects = {
      { type = "character-build-distance", modifier = 1 },
      { type = "character-reach-distance", modifier = 1 },
      { type = "character-crafting-speed", modifier = 0.2 }
    }
  }
})
