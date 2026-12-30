-- Optional field equipment. The engine owns all charge, fuel, robots and armor swaps.
local gfx = require("prototypes.sounds_and_sprites")
local group = "er-field-gear"
data:extend({ {
  type = "item-subgroup", name = group, group = "engineering-revolution", order = "n-field-gear",
  localised_name = { "item-subgroup-name." .. group }
} })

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
local function craft(source, name, order, icons, seconds, ingredients)
  local item = table.deepcopy(source)
  item.name, item.order, item.subgroup = name, order, group
  item.icon, item.icons = nil, icons
  item.factoriopedia_simulation = nil
  item.localised_name = { "item-name." .. name }
  item.localised_description = { "item-description." .. name }
  data:extend({
    item,
    {
      type = "recipe", name = name, enabled = false,
      subgroup = group, order = order, energy_required = seconds,
      ingredients = ingredients, results = { part(name, 1) },
      allow_productivity = false
    }
  })
  return item
end

local function suit(base, name, order, domain, bonus, resistances, seconds, ingredients)
  local armor = craft(data.raw.armor[base], name, order, gfx.icons(name, domain), seconds, ingredients)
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

suit("modular-armor", "er-work-suit", "a1", "mechanical", 5, {
  { type = "physical", decrease = 3, percent = 20 },
  { type = "fire", percent = 50 },
  { type = "explosion", decrease = 5, percent = 15 }
}, 8, {
  part("steel-plate", 12), part("er-shaft", 4), part("copper-plate", 12), part("electronic-circuit", 8)
})

suit("power-armor", "er-mobility-armor", "a2", "power", 20, {
  { type = "physical", decrease = 6, percent = 25 },
  { type = "acid", percent = 30 },
  { type = "fire", percent = 65 },
  { type = "explosion", decrease = 25, percent = 30 }
}, 16, {
  part("er-precision-frame", 12), part("er-electric-motor", 4),
  part("steel-plate", 20), part("advanced-circuit", 20), part("battery", 12)
})

suit("power-armor-mk2", "er-engineering-exosuit", "a3", "highenergy", 50, {
  { type = "physical", decrease = 8, percent = 30 },
  { type = "acid", percent = 45 },
  { type = "fire", percent = 80 },
  { type = "explosion", decrease = 40, percent = 40 }
}, 60, {
  part("er-high-energy-matrix", 40), part("er-precision-frame", 75), part("er-superconducting-wire", 100),
  part("processing-unit", 60), part("low-density-structure", 80), part("er-electric-motor", 8)
})

local function device(kind, base, name, order, badge, domain, seconds, ingredients)
  local source = data.raw.item[base]
  local item = craft(source, name, order, marked_icon(source, badge, domain), seconds, ingredients)
  item.place_as_equipment_result = name
  local equipment = table.deepcopy(data.raw[kind][base])
  equipment.name, equipment.order, equipment.take_result = name, order, name
  equipment.localised_name, equipment.localised_description = item.localised_name, item.localised_description
  equipment.sprite.tint = gfx.DOMAIN_COLORS[domain]
  data:extend({ equipment })
  return equipment
end

-- A single pack can power two pairs of boots. Extra pairs draw down the flywheel.
local pack = device("generator-equipment", "fission-reactor-equipment", "er-thermal-pack",
  "b1", "er-combustion-chamber", "thermal", 5, {
    part("er-generator", 1), part("er-heat-pipe", 3), part("steel-plate", 4), part("electronic-circuit", 6)
  })
pack.shape = { type = "full", width = 2, height = 2 }
pack.sprite.scale = 0.25
pack.power = "120kW"
pack.burner = { type = "burner", fuel_categories = { "chemical" }, fuel_inventory_size = 1, effectivity = 0.8 }

local cell = device("battery-equipment", "battery-equipment", "er-flywheel-cell",
  "b2", "er-flywheel", "mechanical", 3, {
    part("er-flywheel", 1), part("copper-cable", 10), part("electronic-circuit", 4)
  })
cell.shape = { type = "full", width = 1, height = 1 }
cell.sprite = { filename = gfx.icons("er-flywheel", "mechanical")[1].icon, size = 64, scale = 0.5 }
cell.energy_source.buffer_capacity = "3MJ"
cell.energy_source.input_flow_limit = "600kW"
cell.energy_source.output_flow_limit = "600kW"

local boots = device("movement-bonus-equipment", "exoskeleton-equipment", "er-servo-boots",
  "c1", "er-clutch", "mechanical", 4, {
    part("er-electric-motor", 1), part("er-clutch", 2), part("steel-plate", 4), part("electronic-circuit", 6)
  })
boots.shape = { type = "full", width = 1, height = 2 }
boots.sprite.scale = 0.25
boots.movement_bonus, boots.energy_consumption = 0.07, "50kW"

-- Long reach for scattered jobs. Dense builds still favor the vanilla ports.
local port = device("roboport-equipment", "personal-roboport-equipment", "er-field-roboport",
  "c2", "er-precision-frame", "pneumatic", 12, {
    part("er-precision-frame", 6), part("flying-robot-frame", 2), part("battery", 12),
    part("advanced-circuit", 8)
  })
port.construction_radius, port.robot_limit = 24, 6
port.charging_station_count, port.charging_energy = 2, "500kW"
port.energy_source.buffer_capacity, port.energy_source.input_flow_limit = "12MJ", "1200kW"
port.spawn_minimum = "1MJ"

local shield = device("energy-shield-equipment", "energy-shield-equipment", "er-flux-shield",
  "c3", "er-superconducting-coil", "electromagnetism", 12, {
    part("er-superconducting-coil", 1), part("er-precision-frame", 4),
    part("battery", 12), part("advanced-circuit", 8)
  })
shield.max_shield_value, shield.energy_per_shield = 80, "25kJ"
shield.energy_source.buffer_capacity, shield.energy_source.input_flow_limit = "300kJ", "600kW"

local solar = device("solar-panel-equipment", "solar-panel-equipment", "er-solar-concentrator",
  "b3", "er-focusing-lens", "optics", 10, {
    part("er-optical-pv", 2), part("er-focusing-lens", 2), part("er-optical-mirror", 4),
    part("advanced-circuit", 10)
  })
solar.shape = { type = "full", width = 2, height = 2 }
solar.sprite.scale = 1
solar.power = "200kW"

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
  { "er-mobility-armor", "construction-robotics" }, science(150, 20, blue))
research("er-flux-shield",
  marked_icon(data.raw.technology["energy-shield-equipment"], "er-superconducting-coil", "electromagnetism", true),
  { "er-mobility-armor", "er-superconductivity" }, science(300, 30, blue, field))
research("er-solar-concentrator",
  marked_icon(data.raw.technology["solar-panel-equipment"], "er-focusing-lens", "optics", true),
  { "er-mobility-armor", "er-industrial-optics" }, science(250, 30, blue, field))
research("er-engineering-exosuit", gfx.tech_icons("er-engineering-exosuit", "highenergy"),
  { "er-mobility-armor", "er-particle-acceleration", yellow }, science(900, 45, blue, yellow, field))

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
