-- The crafting menu reads RecipePrototype.subgroup. Inventory, filters and
-- logistics read the item's subgroup. Change both, without changing machines,
-- research unlocks, hidden recipes or the native "tool" row (blueprints).
local M = {}

-- These are the six shared tab IDs used by industry_art.lua. Keep the base
-- groups themselves, including order_in_recipe and the signals/fluids tabs.
local tabs = {
  "logistics", "engineering-revolution", "er-thermal-process",
  "production", "intermediate-products", "combat"
}

local function move_row(name, group, order)
  local row = data.raw["item-subgroup"][name]
  if row then row.group, row.order = group, order end
end

local function beside(variant_name, main_name)
  local variant, main = data.raw.recipe[variant_name], data.raw.recipe[main_name]
  if variant and main then
    local item = data.raw.item[main_name]
    variant.subgroup = main.subgroup or (item and item.subgroup) or variant.subgroup
    variant.order = (main.order or (item and item.order) or main_name) .. "-" .. variant_name
  end
end

-- A process can make a different product or have several outputs. Move its
-- recipe only. An inventory item with the same name may belong to another mod.
local function processes(row, names)
  for index, name in ipairs(names) do
    local recipe = data.raw.recipe[name]
    if recipe then
      recipe.subgroup = row
      recipe.order = string.format("%02d[%s]", index, name)
    end
  end
end

local function arrange(row, names)
  processes(row, names)
  for index, name in ipairs(names) do
    local item = data.raw.item[name] or data.raw["item-with-entity-data"][name]
    if item then
      item.subgroup = row
      item.order = string.format("%02d[%s]", index, name)
    end
  end
end

function M.apply()
  for _, name in ipairs(tabs) do
    data.raw["item-group"][name].localised_name = {"er-industry-group." .. name}
  end

  -- These three rows are registered in other domain files.
  move_row("er-transport", "logistics", "f-a")
  move_row("er-modules", "production", "f-a")
  move_row("er-field-gear", "combat", "d-a")
  arrange("er-aviation", {"er-airport", "er-cargo-aircraft", "er-aviation-fuel"})
  arrange("er-sequencing", {
    "er-signal-delay", "er-signal-timer", "er-pulse-counter", "er-memory-latch",
    "er-hysteresis-switch", "er-step-sequencer"
  })

  -- Classify by what the shaft sees. An electric motor supplies torque and
  -- an alternator draws it. Keep the three starter rows below ten cells each.
  arrange("er-shaft-sources", {
    "er-hand-crank", "er-windmill", "er-large-windmill", "er-waterwheel",
    "er-combustion-engine", "er-steam-engine", "er-high-pressure-turbine", "er-electric-motor"
  })
  arrange("er-shaft-loads", {
    "er-mechanical-drill", "er-mechanical-assembler", "er-research-center",
    "er-mechanical-inserter", "er-long-mechanical-inserter", "er-crusher-screener",
    "er-precision-lathe", "er-rolling-mill", "er-scrap-recycler"
  })
  arrange("er-transmission", {
    "er-shaft", "er-underground-shaft", "er-gearbox", "er-clutch", "er-flywheel"
  })
  arrange("er-shaft-auxiliaries", {"er-generator", "er-blower", "er-mechanical-turret"})
  arrange("er-power", {"solar-panel", "accumulator"})

  arrange("er-heat-sources", {
    "er-firebox", "er-combustion-chamber", "er-geothermal-well", "er-electric-heater", "er-fission-reactor"
  })
  arrange("er-heat-loads", {
    "er-basic-smelter", "er-central-smelter", "er-blast-furnace", "er-heat-boiler", "heat-exchanger"
  })
  arrange("er-heat-transfer", {
    "er-heat-pipe", "er-underground-heat-pipe", "er-thermal-accumulator", "er-waste-heat-recoverer"
  })
  arrange("er-metalworking-machines", {"er-molten-pool", "er-casting-machine"})
  arrange("er-chemical-plants", {
    "oil-refinery", "er-distillation-stage", "er-reflux-condenser", "chemical-plant", "er-bioreactor"
  })
  arrange("er-cooling-equipment", {
    "er-heat-exchanger", "er-heat-pump", "er-cooling-tower", "er-fusion-reactor"
  })
  arrange("er-disposal", {"er-solid-incinerator", "er-flare-stack", "er-effluent-evaporator"})

  processes("er-metallurgy", {
    "er-melt-iron-ore", "er-flux-blast-iron", "er-melt-copper-ore", "er-melt-steel",
    "er-fluorite-flux-steel", "er-blast-glass-sheet"
  })
  processes("er-casting-recipes", {
    "er-cast-iron-plate", "er-cast-iron-gear", "er-cast-pipe", "er-cast-iron-stick",
    "er-cast-copper-plate", "er-cast-copper-cable", "er-cast-steel-plate"
  })
  processes("er-rolling-recipes", {
    "er-roll-steel-plate", "er-roll-rail", "er-roll-iron-rod", "er-roll-steel-ball", "er-roll-precision-frame"
  })
  processes("er-refining-recipes", {
    "er-distill-crude-balanced", "er-distill-crude-light-bias", "er-distill-crude-heavy-bias",
    "er-distill-heavy-cut", "er-distill-light-cut", "er-distill-coal-tar", "er-coal-coking-gas",
    "er-reform-natural-gas", "er-condense-reflux-vapor", "er-condense-reflux-cryo"
  })
  processes("er-biochemical-recipes", {
    "er-bio-algae-biomass", "er-bio-remediate-wastewater", "er-bio-methane-fermentation",
    "er-bio-lubricant-synthesis", "er-catalytic-plastic-high", "er-catalytic-rocket-fuel",
    "er-catalytic-lubricant-high", "er-catalytic-sulfur-high"
  })

  arrange("er-light-sources", {"er-laser-emitter", "er-solar-heliostat"})
  arrange("er-beam-routing", {
    "er-optical-mirror", "er-beam-splitter", "er-beam-combiner",
    "er-focusing-lens", "er-optical-shutter", "er-underground-optics"
  })
  arrange("er-flight-hardware", {
    "er-rocket-stage", "er-rocket-stage-aluminum", "er-rocket-stage-titanium",
    "er-condition-propellant", "er-condition-propellant-cryo", "er-orbital-payload",
    "er-orbital-telemetry", "er-telemetry-hardware-recovery"
  })

  processes("er-precision-processing", {
    "er-optical-precision-frame", "er-optical-advanced-circuit", "er-optical-processing-unit",
    "er-mag-sort-iron", "er-mag-sort-copper", "er-mag-superconducting-wire", "er-induct-steel",
    "er-cryo-coil-cooling"
  })
  processes("er-particle-treatment", {
    "er-beam-enrich-steel", "er-beam-enrich-uranium", "er-beam-high-energy-matrix"
  })
  arrange("er-megacores", {
    "er-bucket-wheel-excavator", "er-deep-crust-borehole", "er-forging-press",
    "er-mass-driver-launcher", "er-mass-driver-catcher"
  })
  processes("er-megacore-processes", {
    "er-deep-drill-ferrous-core", "er-deep-drill-cupro-polymetal", "er-deep-drill-rare-crust",
    "er-forge-lds-isothermal", "er-forge-precision-frame-bulk", "er-forge-rail-bulk",
    "er-forge-rocket-stage-isothermal", "er-forge-heavy-drivetrain"
  })

  -- Keep the standard card and component rows usable as alternate routes
  -- unlock. In particular, card items stay in the eight-discipline subgroup.
  processes("er-process-cards", {
    "er-card-mechanical-precision", "er-card-thermal-sinter", "er-card-thermal-high",
    "er-card-material-rolling", "er-card-material-induction", "er-card-fluid-coolant",
    "er-card-chemical-coal-gas", "er-card-chemical-catalytic"
  })
  processes("er-instrument-cards", {
    "er-card-electrical-supercond", "er-card-optical-focused", "er-card-control-integrated",
    "er-wafer-control-card", "er-decode-orbital-telemetry"
  })
  processes("er-machined-parts", {
    "er-lathe-iron-gear", "er-lathe-iron-rod", "er-lathe-steel-ball-high", "er-lathe-lubricated-bearing",
    "er-lathe-electromagnetic-coil", "er-lathe-superconducting-motor", "er-lathe-precision-frame",
    "er-lathe-optical-glass"
  })
  processes("er-specialty-smelting", {
    "er-bauxite-graphite-aluminum", "er-blast-titanium-alloy", "er-induct-tungsten-carbide", "er-induct-superalloy"
  })
  processes("er-alloy-parts", {
    "er-bronze-gear", "er-bronze-bearing", "er-brass-pipe", "er-aluminum-cable", "er-aluminum-lds",
    "er-titanium-precision-frame", "er-titanium-lds", "er-carbide-lathe-gear",
    "er-superalloy-frame", "er-superalloy-engine"
  })
  processes("er-precision-materials", {
    "er-monocrystal-wafer-copper", "er-wafer-processing-unit", "er-gold-processing-unit",
    "er-rare-earth-supercond-wire", "er-rare-earth-motor", "er-crystal-optical-glass", "er-crystal-optical-glass-quartz"
  })
  processes("er-raw-resources", {
    "er-crush-stone-quartz", "er-crush-iron-ore", "er-crush-copper-ore", "er-refine-sulfur-deposit"
  })
  processes("er-ore-leaching", {
    "er-leach-rare-earth-bastnasite", "er-leach-pegmatite-lithium", "er-wash-phosphorite-evaporite", "er-wash-oil-sand"
  })
  processes("er-ammunition-processes", {
    "er-lead-ammo", "er-brass-magazine", "er-roll-piercing-rounds", "er-carbide-ap-ammo"
  })

  -- Keep non-crafting Space Age entries (planets, connections, environment)
  -- on their own pages. Do not move another mod's subgroups wholesale.
  if mods["space-age"] then
    move_row("space-interactors", "production", "g-a")
    move_row("space-platform", "production", "g-b")
    move_row("space-rocket", "production", "g-c")
    move_row("space-material", "intermediate-products", "p-a")
    move_row("space-crushing", "intermediate-products", "p-b")
    move_row("space-processing", "intermediate-products", "p-c")
  end

  -- Leave suits in er-field-gear. Their equipment now sorts by function.
  arrange("er-field-power", {
    "er-thermal-pack", "er-flywheel-cell", "er-solar-concentrator",
    "er-portable-fusion-core", "er-supercapacitor-bank"
  })
  arrange("er-field-tools", {
    "er-starter-roboport", "er-field-roboport", "er-robo-fast-charger",
    "er-servo-boots", "er-vehicle-overdrive", "er-auto-repair-monitor"
  })
  arrange("er-field-defense", {"er-flux-shield", "er-point-defense-turret", "er-portable-radar-scanner"})

  -- Keep alternate equipment and fuel recipes next to their standard versions.
  -- Generated recycling recipes retain their native subgroups.
  beside("er-invar-heat-pipe", "er-heat-pipe")
  beside("er-invar-heat-exchanger", "er-heat-exchanger")
  beside("er-thorium-fuel-cell", "uranium-fuel-cell")
end

return M
