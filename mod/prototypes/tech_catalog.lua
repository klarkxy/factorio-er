-- Factorio: Megastructures — Canonical 59-Node Cross-Disciplinary Technology DAG (#24)
-- Single declarative source of truth shared by `prototypes/technologies.lua` and `data-updates.lua`.
-- Invariants:
--   1. Strict topological rank: every edge (u -> v) satisfies rank(u) < rank(v) => 100% cycle-free DAG.
--   2. Cross-disciplinary costs: every tech consumes ONLY the science cards matching its disciplines:
--        M = er-card-mechanical, T = er-card-thermal, A = er-card-material, F = er-card-fluid,
--        H = er-card-chemical,   E = er-card-electrical, O = er-card-optical, C = er-card-control.
--   3. Ancestor card completeness: every card consumed by tech `v` is unlocked by a strict ancestor of `v`
--      (with `M` unlocked & hand-craftable at tick 0).
--   4. 22-node `[CORE]` Rocket-Victory subgraph (`is_core = true`, ending at `er-launch-complex`):
--      consumes ZERO `O` or `C` cards, requires ZERO deep specialty materials, ZERO circuit wiring,
--      and ZERO `#36/#37` optional megastructure tracks!

local CARD_BY_CODE = {
  M = "er-card-mechanical",
  T = "er-card-thermal",
  A = "er-card-material",
  F = "er-card-fluid",
  H = "er-card-chemical",
  E = "er-card-electrical",
  O = "er-card-optical",
  C = "er-card-control"
}

local PRACTICE_TECH_BY_CODE = {
  T = "er-practice-thermal",
  A = "er-practice-material",
  F = "er-practice-fluid",
  H = "er-practice-chemical",
  E = "er-practice-electrical",
  O = "er-practice-optical",
  C = "er-practice-control"
}

local function expand_cards(codes)
  local out = {}
  for i = 1, #codes do
    local ch = codes:sub(i, i)
    local card_id = assert(CARD_BY_CODE[ch], "Unknown discipline card code: " .. tostring(ch))
    out[#out + 1] = { card_id, 1 }
  end
  return out
end

local NODES = {
  -- ==========================================================================
  -- TIER 0–1: Opening, Parallel Prime Movers & Basic Infrastructure (Rank 1..2)
  -- ==========================================================================
  {
    name = "er-continuous-logistics",
    rank = 1, is_core = true,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = {},
    cards = "M", count = 10, time = 8,
    recipes = {
      "transport-belt", "underground-belt", "splitter",
      "er-mechanical-inserter", "er-solid-incinerator"
    }
  },
  {
    name = "er-mechanical-transmission",
    rank = 1, is_core = true,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = {},
    cards = "M", count = 15, time = 10,
    recipes = {
      "er-underground-shaft", "er-gearbox", "er-clutch",
      "er-long-mechanical-inserter", "er-canal-excavator-charge", "landfill"
    }
  },
  {
    name = "er-water-power",
    rank = 2, is_core = false,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-mechanical-transmission" },
    cards = "M", count = 10, time = 10,
    recipes = {
      "er-waterwheel", "er-canal-excavator-charge"
    }
  },
  {
    name = "er-practice-thermal",
    rank = 1, is_core = true,
    practice_card = "er-card-thermal",
    prerequisites = {},
    trigger = { type = "craft-item", item = "iron-plate", count = 10 },
    recipes = {
      "er-firebox", "er-heat-pipe", "er-basic-smelter",
      "er-card-thermal", "er-card-thermal-sinter"
    }
  },
  {
    name = "er-internal-combustion",
    rank = 2, is_core = false,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-mechanical-transmission" },
    cards = "M", count = 20, time = 12,
    recipes = {
      "er-combustion-engine", "engine-unit"
    }
  },
  {
    name = "er-flywheel-storage",
    rank = 2, is_core = false,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-mechanical-transmission" },
    cards = "M", count = 25, time = 12,
    recipes = {
      "er-flywheel"
    }
  },
  {
    name = "er-mineral-beneficiation",
    rank = 2, is_core = true,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-continuous-logistics" },
    cards = "M", count = 20, time = 10,
    recipes = {
      "er-crusher-screener",
      "er-crush-stone-quartz",
      "er-crush-iron-ore",
      "er-crush-copper-ore",
      "er-crush-polymetal-sulfide",
      "er-crush-ferro-manganese",
      "er-crush-cupro-nickel",
      "er-crush-titanomagnetite",
      "er-crush-pegmatite-crystal",
      "er-refine-sulfur-deposit"
    }
  },
  {
    name = "er-precision-machining",
    rank = 2, is_core = true,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-mechanical-transmission" },
    cards = "M", count = 30, time = 12,
    recipes = {
      "er-precision-lathe",
      "er-lathe-iron-gear",
      "er-steel-ball",
      "er-bearing",
      "er-card-mechanical-precision"
    }
  },
  {
    name = "er-early-defense",
    rank = 2, is_core = false,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-mechanical-transmission" },
    cards = "M", count = 15, time = 10,
    recipes = {
      "er-mechanical-turret",
      "gun-turret",
      "stone-wall",
      "gate",
      "piercing-rounds-magazine",
      "grenade",
      "er-lead-ammo"
    }
  },

  -- ==========================================================================
  -- TIER 2: Thermal, Fluid, Base Materials & Steam (Rank 2..5)
  -- ==========================================================================
  {
    name = "er-forced-airflow",
    rank = 2, is_core = true,
    icon_art = "er-tech-pneumatic", domain = "pneumatic",
    prerequisites = { "er-practice-thermal", "er-continuous-logistics" },
    cards = "MT", count = 20, time = 12,
    recipes = {
      "er-blower", "er-cooling-fin", "er-combustion-chamber"
    }
  },
  {
    name = "er-alloy-smelting",
    rank = 3, is_core = true,
    icon_art = "er-tech-thermal", domain = "thermal",
    prerequisites = { "er-forced-airflow", "er-mineral-beneficiation" },
    cards = "MT", count = 30, time = 15,
    recipes = {
      "er-central-smelter",
      "steel-plate",
      "engine-unit",
      "er-glass-sheet",
      "er-precision-frame",
      "er-lathe-iron-rod",
      "er-lathe-steel-ball-high",
      "er-lathe-precision-frame",
      "er-bronze-plate",
      "er-bronze-gear",
      "er-bronze-bearing",
      "er-brass-plate",
      "er-brass-pipe",
      "er-brass-magazine"
    }
  },
  {
    name = "er-practice-material",
    rank = 4, is_core = true,
    practice_card = "er-card-material",
    prerequisites = { "er-alloy-smelting" },
    trigger = { type = "craft-item", item = "steel-plate", count = 5 },
    recipes = {
      "er-card-material"
    }
  },
  {
    name = "er-steam-engineering",
    rank = 3, is_core = true,
    icon_art = "er-tech-thermal", domain = "thermal",
    prerequisites = { "er-practice-thermal", "er-mechanical-transmission" },
    cards = "MT", count = 25, time = 15,
    recipes = {
      "offshore-pump", "pipe", "pipe-to-ground",
      "er-heat-boiler", "er-steam-engine", "pumpjack"
    }
  },
  {
    name = "er-practice-fluid",
    rank = 4, is_core = true,
    practice_card = "er-card-fluid",
    prerequisites = { "er-steam-engineering" },
    trigger = { type = "craft-fluid", fluid = "steam", amount = 500 },
    recipes = {
      "er-card-fluid"
    }
  },
  {
    name = "er-fluid-handling",
    rank = 5, is_core = true,
    icon_art = "er-tech-cryogenics", domain = "cryogenics",
    prerequisites = { "er-practice-fluid" },
    cards = "MF", count = 40, time = 15,
    recipes = {
      "storage-tank", "pump", "barrel",
      "er-heat-exchanger", "er-counterflow-cool",
      "er-flare-stack", "er-effluent-evaporator",
      "er-flare-coal-gas", "er-flare-petroleum-gas", "er-flare-natural-gas",
      "er-flare-reflux-vapor", "er-vent-steam",
      "er-evaporate-wastewater", "er-evaporate-acid-effluent",
      "er-evaporate-heavy-oil", "er-evaporate-light-oil",
      "er-evaporate-brine", "er-evaporate-water",
      "er-recycle-slag-concrete", "er-recycle-slag-landfill", "er-recycle-ash-brick",
      "concrete", "hazard-concrete", "refined-concrete", "refined-hazard-concrete"
    }
  },
  {
    name = "er-thermal-recovery",
    rank = 5, is_core = false,
    icon_art = "er-tech-thermal", domain = "thermal",
    prerequisites = { "er-practice-fluid", "er-forced-airflow" },
    cards = "MTF", count = 50, time = 20,
    recipes = {
      "er-thermal-accumulator",
      "er-waste-heat-recoverer",
      "er-underground-heat-pipe",
      "er-geothermal-well"
    }
  },
  {
    name = "er-wind-megastructures",
    rank = 5, is_core = false,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-practice-material", "er-practice-fluid", "er-precision-machining" },
    cards = "MAF", count = 80, time = 20,
    recipes = {
      "er-large-windmill"
    }
  },
  {
    name = "er-continuous-metallurgy",
    rank = 5, is_core = false,
    icon_art = "er-tech-metallurgy", domain = "metallurgy",
    prerequisites = { "er-practice-material", "er-forced-airflow" },
    cards = "MAT", count = 90, time = 20,
    recipes = {
      "er-blast-furnace", "er-molten-pool", "er-casting-machine", "er-rolling-mill", "er-scrap-recycler",
      "er-melt-iron-ore", "er-melt-copper-ore", "er-melt-steel",
      "er-cast-iron-plate", "er-cast-iron-gear", "er-cast-pipe", "er-cast-iron-stick",
      "er-cast-copper-plate", "er-cast-copper-cable", "er-cast-steel-plate",
      "er-roll-steel-plate", "er-roll-rail", "er-roll-precision-frame",
      "er-roll-iron-rod", "er-roll-steel-ball", "er-blast-glass-sheet",
      "er-card-thermal-high", "er-card-material-rolling",
      "er-flux-blast-iron", "er-fluorite-flux-steel",
      "er-invar-stainless-plate", "er-invar-heat-pipe", "er-invar-heat-exchanger",
      "er-shred-iron-gear", "er-shred-pipe", "er-shred-belt",
      "er-shred-circuit", "er-shred-barrel", "er-shred-precision-frame"
    }
  },

  -- ==========================================================================
  -- TIER 3: Chemistry, Electrification, Control & Optics (Rank 5..9)
  -- ==========================================================================
  {
    name = "er-distillation-processing",
    rank = 6, is_core = true,
    icon_art = "er-tech-chemistry", domain = "chemistry",
    prerequisites = { "er-fluid-handling", "er-alloy-smelting" },
    cards = "MTF", count = 50, time = 20,
    recipes = {
      "er-distillation-stage", "er-reflux-condenser",
      "er-distill-crude-balanced", "er-distill-crude-light-bias", "er-distill-crude-heavy-bias",
      "er-distill-heavy-cut", "er-distill-light-cut", "er-distill-coal-tar",
      "er-condense-reflux-vapor",
      "chemical-plant", "oil-refinery",
      "basic-oil-processing", "advanced-oil-processing",
      "heavy-oil-cracking", "light-oil-cracking",
      "solid-fuel-from-heavy-oil", "solid-fuel-from-light-oil", "solid-fuel-from-petroleum-gas",
      "sulfur", "er-oil-gas-sulfur", "er-coal-gas-sulfur",
      "er-wash-oil-sand", "er-wash-phosphorite-evaporite",
      "er-coal-coking-gas", "er-reform-natural-gas", "er-extract-mineral-brine",
      "er-treat-wastewater"
    }
  },
  {
    name = "er-practice-chemical",
    rank = 7, is_core = true,
    practice_card = "er-card-chemical",
    prerequisites = { "er-distillation-processing" },
    trigger = { type = "craft-item", item = "sulfur", count = 5 },
    recipes = {
      "er-card-chemical", "er-card-chemical-coal-gas"
    }
  },
  {
    name = "er-catalytic-chemistry",
    rank = 8, is_core = true,
    icon_art = "er-tech-chemistry", domain = "chemistry",
    prerequisites = { "er-practice-chemical", "er-practice-material" },
    cards = "ATHF", count = 75, time = 20,
    recipes = {
      "er-chemical-reactor",
      "sulfuric-acid", "plastic-bar", "er-coal-gas-plastic",
      "lubricant", "er-lathe-lubricated-bearing",
      "explosives", "cliff-explosives", "er-rock-embankment",
      "er-canal-excavator-charge-explosive", "landfill",
      "er-leach-rare-earth-bastnasite", "er-catalyst-pellet",
      "er-neutralize-acid-effluent"
    }
  },
  {
    name = "er-electrification",
    rank = 5, is_core = true,
    icon_art = "er-tech-power", domain = "power",
    prerequisites = { "er-steam-engineering", "er-precision-machining" },
    cards = "MT", count = 45, time = 15,
    recipes = {
      "er-electromagnetic-coil", "er-lathe-electromagnetic-coil",
      "er-small-motor",
      "er-generator", "er-electric-motor", "er-electric-heater",
      "small-electric-pole", "electronic-circuit", "radar"
    }
  },
  {
    name = "er-practice-electrical",
    rank = 6, is_core = true,
    practice_card = "er-card-electrical",
    prerequisites = { "er-electrification" },
    trigger = { type = "build-entity", entity = "er-generator" },
    recipes = {
      "er-card-electrical"
    }
  },
  {
    name = "er-electric-distribution",
    rank = 7, is_core = true,
    icon_art = "er-tech-power", domain = "power",
    prerequisites = { "er-practice-electrical", "er-practice-material" },
    cards = "MAE", count = 70, time = 20,
    recipes = {
      "medium-electric-pole", "big-electric-pole", "substation",
      "accumulator", "solar-panel", "er-electric-fan",
      "inserter", "long-handed-inserter", "fast-inserter", "bulk-inserter",
      "electric-mining-drill"
    }
  },
  {
    name = "er-electrochemistry",
    rank = 8, is_core = true,
    icon_art = "er-tech-em", domain = "electromagnetism",
    prerequisites = { "er-practice-electrical", "er-practice-chemical", "er-practice-material" },
    cards = "AHE", count = 80, time = 20,
    recipes = {
      "er-electrolyzer", "battery", "er-aluminum-plate",
      "er-bauxite-graphite-aluminum", "er-aluminum-cable",
      "er-magnet-pole", "er-magnetic-sorter",
      "er-mag-sort-iron", "er-mag-sort-copper",
      "er-sort-polymetal-sulfide", "er-sort-ferro-manganese",
      "er-sort-cupro-nickel", "er-sort-titanomagnetite",
      "er-leach-pegmatite-lithium", "er-lead-acid-battery", "er-graphite-battery",
      "er-recycle-tailings-iron", "er-rare-earth-motor"
    }
  },
  {
    name = "er-industrial-electronics",
    rank = 9, is_core = true,
    icon_art = "er-tech-power", domain = "power",
    prerequisites = { "er-catalytic-chemistry", "er-electric-distribution", "er-electrochemistry" },
    cards = "AHE", count = 100, time = 25,
    recipes = {
      "advanced-circuit", "processing-unit", "electric-engine-unit", "er-high-pressure-turbine",
      "er-gold-processing-unit"
    }
  },
  {
    name = "er-practice-control",
    rank = 6, is_core = false,
    practice_card = "er-card-control",
    prerequisites = { "er-electrification" },
    trigger = { type = "craft-item", item = "electronic-circuit", count = 10 },
    recipes = {
      "er-card-control"
    }
  },
  {
    name = "er-oni-automation",
    rank = 7, is_core = false,
    icon_art = "er-tech-control", domain = "control",
    prerequisites = { "er-practice-control" },
    cards = "MC", count = 50, time = 15,
    bonus_effects = {
      { type = "nothing", effect_description = { "technology-description.er-oni-automation" } }
    },
    recipes = {
      "small-lamp", "display-panel", "power-switch", "programmable-speaker",
      "arithmetic-combinator", "decider-combinator", "constant-combinator", "selector-combinator",
      "er-sensor-bridge", "er-analog-gauge",
      "er-signal-filter", "er-signal-delay", "er-signal-timer",
      "er-pulse-counter", "er-memory-latch", "er-hysteresis-switch"
    }
  },
  {
    name = "er-sequence-control",
    rank = 8, is_core = false,
    icon_art = "er-tech-control", domain = "control",
    prerequisites = { "er-oni-automation", "er-practice-electrical" },
    cards = "MEC", count = 90, time = 20,
    recipes = {
      "radar", "er-signal-selector", "er-step-sequencer"
    }
  },
  {
    name = "er-optical-glassmaking",
    rank = 5, is_core = false,
    icon_art = "er-tech-optics", domain = "optics",
    prerequisites = { "er-alloy-smelting" },
    cards = "MT", count = 40, time = 15,
    recipes = {
      "er-optical-glass", "er-lathe-optical-glass",
      "er-crystal-optical-glass", "er-crystal-optical-glass-quartz",
      "er-solar-heliostat", "er-optical-mirror", "er-optical-absorber"
    }
  },
  {
    name = "er-practice-optical",
    rank = 6, is_core = false,
    practice_card = "er-card-optical",
    prerequisites = { "er-optical-glassmaking" },
    trigger = { type = "craft-item", item = "er-optical-glass", count = 5 },
    recipes = {
      "er-card-optical", "er-optical-processor"
    }
  },
  {
    name = "er-industrial-optics",
    rank = 7, is_core = false,
    icon_art = "er-tech-optics", domain = "optics",
    prerequisites = { "er-practice-optical", "er-practice-electrical" },
    cards = "MEO", count = 110, time = 25,
    recipes = {
      "er-laser-emitter", "er-beam-splitter", "er-beam-combiner",
      "er-focusing-lens", "er-optical-shutter", "er-underground-optics",
      "er-optical-pv", "er-optical-precision-frame", "night-vision-equipment"
    }
  },

  -- ==========================================================================
  -- TIER 4: Macro-Transport, Engineering Modules, Equipment & Defense (Rank 6..10)
  -- ==========================================================================
  {
    name = "er-high-speed-belts",
    rank = 6, is_core = false,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-practice-material", "er-precision-machining" },
    cards = "MA", count = 60, time = 20,
    recipes = {
      "fast-transport-belt", "fast-underground-belt", "fast-splitter",
      "express-transport-belt", "express-underground-belt", "express-splitter"
    }
  },
  {
    name = "er-railway-transport",
    rank = 6, is_core = false,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-practice-material", "er-practice-fluid" },
    cards = "MTF", count = 70, time = 20,
    recipes = {
      "engine-unit", "rail", "train-stop", "rail-signal", "rail-chain-signal",
      "locomotive", "cargo-wagon", "fluid-wagon", "car"
    }
  },
  {
    name = "er-maritime-shipping",
    rank = 7, is_core = false,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-railway-transport", "er-fluid-handling" },
    cards = "MAF", count = 90, time = 20,
    recipes = {
      "er-port", "er-shipping-lane", "er-cargo-ship", "er-cargo-barge", "er-tanker-barge"
    }
  },
  {
    name = "er-aviation-logistics",
    rank = 10, is_core = false,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-maritime-shipping", "er-industrial-electronics", "er-catalytic-chemistry", "er-precision-machining" },
    cards = "MAFH", count = 150, time = 25,
    recipes = {
      "er-airport", "er-cargo-aircraft", "er-aviation-fuel"
    }
  },
  {
    name = "er-industrial-modules",
    rank = 8, is_core = false,
    icon_art = "er-tech-power", domain = "power",
    prerequisites = { "er-practice-material", "er-practice-electrical" },
    cards = "MAE", count = 100, time = 25,
    recipes = {
      "speed-module", "productivity-module", "efficiency-module",
      "er-mod-high-speed-bearing", "er-mod-carbide-tooling",
      "er-mod-thermal-insulation", "er-mod-catalyst-bed", "er-mod-precision-metrology"
    }
  },
  {
    name = "er-field-robotics-grid",
    rank = 9, is_core = false,
    icon_art = "er-tech-power", domain = "power",
    prerequisites = { "er-electric-distribution", "er-electrochemistry", "er-catalytic-chemistry" },
    cards = "MAE", count = 110, time = 25,
    recipes = {
      "engine-unit", "electric-engine-unit", "flying-robot-frame",
      "roboport", "construction-robot", "logistic-robot",
      "passive-provider-chest", "storage-chest", "active-provider-chest", "buffer-chest", "requester-chest",
      "modular-armor", "solar-panel-equipment", "battery-equipment", "personal-roboport-equipment",
      "exoskeleton-equipment", "energy-shield-equipment"
    }
  },
  {
    name = "er-exosuit-engineering",
    rank = 10, is_core = false,
    icon_art = "er-tech-highenergy", domain = "highenergy",
    prerequisites = { "er-field-robotics-grid", "er-industrial-electronics" },
    cards = "MAHE", count = 250, time = 30,
    recipes = {
      "power-armor", "power-armor-mk2",
      "battery-mk2-equipment", "personal-roboport-mk2-equipment",
      "energy-shield-mk2-equipment", "fission-reactor-equipment"
    }
  },
  {
    name = "er-thermal-fluid-defense",
    rank = 6, is_core = false,
    icon_art = "er-tech-thermal", domain = "thermal",
    prerequisites = { "er-fluid-handling", "er-early-defense" },
    cards = "MTF", count = 50, time = 15,
    recipes = {
      "er-steam-turret", "flamethrower-turret", "flamethrower", "flamethrower-ammo"
    }
  },
  {
    name = "er-prism-beam-defense",
    rank = 9, is_core = false,
    icon_art = "er-tech-optics", domain = "optics",
    prerequisites = { "er-industrial-optics", "er-early-defense", "er-electrochemistry" },
    cards = "MEO", count = 120, time = 25,
    recipes = {
      "er-prism-tower", "laser-turret", "personal-laser-defense-equipment"
    }
  },
  {
    name = "er-modular-artillery",
    rank = 9, is_core = false,
    icon_art = "er-tech-metallurgy", domain = "metallurgy",
    prerequisites = { "er-catalytic-chemistry", "er-practice-electrical", "er-early-defense" },
    cards = "MAHE", count = 180, time = 30,
    recipes = {
      "er-fire-control-center", "er-heavy-artillery", "artillery-turret",
      "artillery-wagon", "artillery-shell", "artillery-targeting-remote"
    }
  },

  -- ==========================================================================
  -- TIER 5: Core Aerospace Launch Complex & Base Victory (Rank 9..11, #38)
  --   ZERO `O`/`C` cards, ZERO deep materials, ZERO circuits, ZERO #36/#37!
  -- ==========================================================================
  {
    name = "er-aerospace-structures",
    rank = 9, is_core = true,
    icon_art = "er-tech-metallurgy", domain = "metallurgy",
    prerequisites = { "er-practice-material", "er-catalytic-chemistry", "er-precision-machining" },
    cards = "MAH", count = 160, time = 30,
    recipes = {
      "low-density-structure", "er-aluminum-lds", "er-rocket-assembly-bay", "er-rocket-stage"
    }
  },
  {
    name = "er-rocket-propulsion",
    rank = 10, is_core = true,
    icon_art = "er-tech-chemistry", domain = "chemistry",
    prerequisites = { "er-aerospace-structures", "er-fluid-handling" },
    cards = "MTFH", count = 180, time = 30,
    recipes = {
      "rocket-fuel", "er-catalytic-rocket-fuel", "er-propellant-umbilical", "er-condition-propellant"
    }
  },
  {
    name = "er-launch-complex",
    rank = 11, is_core = true,
    icon_art = "er-tech-endgame", domain = "endgame",
    prerequisites = { "er-rocket-propulsion", "er-industrial-electronics" },
    cards = "MATFHE", count = 250, time = 30,
    recipes = {
      "er-launch-control-station", "er-launch-pad", "er-orbital-payload",
      "er-rocket-stage-aluminum", "er-decode-orbital-telemetry", "er-telemetry-hardware-recovery",
      "cargo-landing-pad", "space-platform-starter-pack", "space-platform-foundation"
    }
  },

  -- ==========================================================================
  -- TIER 5 PARALLEL: Optional Advanced Megastructure Tracks (Rank 8..11, #36/#37)
  --   100% Skippable & Parallel to Aerospace!
  -- ==========================================================================
  {
    name = "er-cryogenic-engineering",
    rank = 8, is_core = false,
    icon_art = "er-tech-cryogenics", domain = "cryogenics",
    prerequisites = { "er-fluid-handling", "er-electric-distribution" },
    cards = "TFE", count = 180, time = 30,
    recipes = {
      "er-make-thermal-coolant",
      "er-heat-pump", "er-heat-pump-chill", "er-heat-pump-steam",
      "er-cryo-air-separator",
      "er-cooling-tower", "er-cooling-tower-reject", "er-cooling-tower-condense-steam", "er-wet-scrubbing",
      "er-condense-reflux-cryo", "er-card-fluid-coolant", "er-cryo-turret",
      "er-condition-propellant-cryo"
    }
  },
  {
    name = "er-industrial-biotech",
    rank = 8, is_core = false,
    icon_art = "er-tech-chemistry", domain = "chemistry",
    prerequisites = { "er-practice-chemical", "er-fluid-handling" },
    cards = "TFH", count = 120, time = 25,
    recipes = {
      "er-bioreactor", "er-bio-algae-biomass", "er-bio-remediate-wastewater",
      "er-bio-methane-fermentation", "er-bio-lubricant-synthesis", "er-compost-bio-waste"
    }
  },
  {
    name = "er-vacuum-metallurgy",
    rank = 9, is_core = false,
    icon_art = "er-tech-metallurgy", domain = "metallurgy",
    prerequisites = { "er-continuous-metallurgy", "er-electric-distribution" },
    cards = "ATE", count = 200, time = 30,
    recipes = {
      "er-induction-heater", "er-induct-steel", "er-card-material-induction",
      "er-titanium-alloy", "er-blast-titanium-alloy",
      "er-titanium-precision-frame", "er-titanium-lds",
      "er-tungsten-carbide", "er-induct-tungsten-carbide",
      "er-carbide-ap-ammo", "er-carbide-lathe-gear",
      "er-superalloy-plate", "er-induct-superalloy",
      "er-superalloy-frame", "er-superalloy-engine",
      "er-rocket-stage-titanium"
    }
  },
  {
    name = "er-fine-polymer-chemistry",
    rank = 9, is_core = false,
    icon_art = "er-tech-chemistry", domain = "chemistry",
    prerequisites = { "er-catalytic-chemistry" },
    cards = "THF", count = 180, time = 30,
    recipes = {
      "er-card-chemical-catalytic", "er-catalytic-plastic-high",
      "er-catalytic-lubricant-high", "er-catalytic-sulfur-high"
    }
  },
  {
    name = "er-nuclear-fission",
    rank = 10, is_core = false,
    icon_art = "er-tech-power", domain = "power",
    prerequisites = { "er-industrial-electronics", "er-fluid-handling" },
    cards = "ATFE", count = 220, time = 30,
    recipes = {
      "centrifuge", "uranium-processing", "uranium-fuel-cell", "er-thorium-fuel-cell",
      "nuclear-fuel-reprocessing", "kovarex-enrichment-process", "nuclear-fuel",
      "heat-exchanger", "er-fission-reactor"
    }
  },
  {
    name = "er-superconductivity",
    rank = 10, is_core = false,
    icon_art = "er-tech-em", domain = "electromagnetism",
    prerequisites = { "er-cryogenic-engineering", "er-electrochemistry", "er-industrial-electronics" },
    cards = "AFE", count = 260, time = 30,
    recipes = {
      "er-mag-superconducting-wire", "er-rare-earth-supercond-wire",
      "er-superconducting-coil", "er-cryo-coil-cooling",
      "er-lathe-superconducting-motor", "er-card-electrical-supercond"
    }
  },
  {
    name = "er-semiconductor-lithography",
    rank = 10, is_core = false,
    icon_art = "er-tech-optics", domain = "optics",
    prerequisites = { "er-industrial-optics", "er-industrial-electronics" },
    cards = "AHEO", count = 220, time = 30,
    recipes = {
      "er-optical-advanced-circuit", "er-optical-processing-unit",
      "er-card-control-integrated", "er-card-optical-focused",
      "er-monocrystal-wafer", "er-monocrystal-wafer-copper",
      "er-wafer-processing-unit", "er-wafer-control-card"
    }
  },
  {
    name = "er-particle-acceleration",
    rank = 11, is_core = false,
    icon_art = "er-tech-highenergy", domain = "highenergy",
    prerequisites = { "er-industrial-electronics", "er-superconductivity" },
    cards = "MAFE", count = 320, time = 35,
    recipes = {
      "er-particle-injector", "er-accelerator-cavity", "er-bending-magnet",
      "er-beam-extractor", "er-particle-target",
      "er-beam-enrich-steel", "er-beam-enrich-uranium", "er-beam-high-energy-matrix"
    }
  },
  {
    name = "er-nuclear-fusion",
    rank = 11, is_core = false,
    icon_art = "er-tech-highenergy", domain = "highenergy",
    prerequisites = { "er-nuclear-fission", "er-superconductivity" },
    cards = "ATFE", count = 500, time = 45,
    recipes = {
      "er-fusion-reactor", "er-fusion-confinement-cycle"
    }
  },

  -- ==========================================================================
  -- TIER 6: Endgame & Infinite Multi-Discipline SPM Sinks (Rank 12, #38)
  -- ==========================================================================
  {
    name = "er-infinite-mechanical-drive",
    rank = 12, is_core = false, is_infinite = true,
    icon_art = "er-tech-mechanical", domain = "mechanical",
    prerequisites = { "er-launch-complex" },
    cards = "MAF", count_formula = "500*(1.5^(L-1))", time = 60,
    bonus_effects = {
      { type = "mining-drill-productivity-bonus", modifier = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-precision-frame", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-lathe-precision-frame", change = 0.10 }
    }
  },
  {
    name = "er-infinite-thermal-metallurgy",
    rank = 12, is_core = false, is_infinite = true,
    icon_art = "er-tech-metallurgy", domain = "metallurgy",
    prerequisites = { "er-launch-complex", "er-continuous-metallurgy" },
    cards = "MAT", count_formula = "500*(1.5^(L-1))", time = 60,
    bonus_effects = {
      { type = "change-recipe-productivity", recipe = "er-melt-iron-ore", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-melt-copper-ore", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-melt-steel", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-roll-steel-plate", change = 0.10 }
    }
  },
  {
    name = "er-infinite-chemical-synthesis",
    rank = 12, is_core = false, is_infinite = true,
    icon_art = "er-tech-chemistry", domain = "chemistry",
    prerequisites = { "er-launch-complex", "er-fine-polymer-chemistry" },
    cards = "TFH", count_formula = "500*(1.5^(L-1))", time = 60,
    bonus_effects = {
      { type = "change-recipe-productivity", recipe = "er-distill-crude-balanced", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-distill-coal-tar", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "plastic-bar", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "rocket-fuel", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-condition-propellant", change = 0.10 }
    }
  },
  {
    name = "er-infinite-optical-energy",
    rank = 12, is_core = false, is_infinite = true,
    icon_art = "er-tech-optics", domain = "optics",
    prerequisites = { "er-launch-complex", "er-industrial-optics" },
    cards = "ETO", count_formula = "500*(1.5^(L-1))", time = 60,
    bonus_effects = {
      { type = "ammo-damage", ammo_category = "laser", modifier = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-optical-precision-frame", change = 0.05 },
      { type = "change-recipe-productivity", recipe = "er-card-optical", change = 0.05 }
    }
  },
  {
    name = "er-infinite-research-coordination",
    rank = 12, is_core = false, is_infinite = true,
    icon_art = "er-tech-endgame", domain = "endgame",
    prerequisites = { "er-launch-complex", "er-sequence-control", "er-industrial-optics" },
    cards = "MATFHEOC", count_formula = "600*(1.6^(L-1))", time = 60,
    bonus_effects = {
      { type = "laboratory-speed", modifier = 0.10 },
      { type = "laboratory-productivity", modifier = 0.05 }
    }
  }
}

local BY_NAME = {}
for i = 1, #NODES do
  BY_NAME[NODES[i].name] = NODES[i]
end

local function build_effects(node)
  local effects = {}
  local seen_rec = {}
  local raw_rec = data and data.raw and data.raw.recipe or {}

  if node.bonus_effects then
    for i = 1, #node.bonus_effects do
      local eff = node.bonus_effects[i]
      if eff.type ~= "change-recipe-productivity" or (raw_rec[eff.recipe] and not raw_rec[eff.recipe].hidden) then
        effects[#effects + 1] = table.deepcopy(eff)
      end
    end
  end

  if node.name == "er-launch-complex" and mods and mods["space-age"] then
    effects[#effects + 1] = {
      type = "unlock-space-platforms",
      modifier = true,
      hidden = true
    }
  end

  for _, rname in ipairs(node.recipes or {}) do
    if not seen_rec[rname] and raw_rec[rname] and not raw_rec[rname].hidden then
      seen_rec[rname] = true
      effects[#effects + 1] = { type = "unlock-recipe", recipe = rname }
    end
  end
  return effects
end

return {
  NODES = NODES,
  BY_NAME = BY_NAME,
  CARD_BY_CODE = CARD_BY_CODE,
  PRACTICE_TECH_BY_CODE = PRACTICE_TECH_BY_CODE,
  expand_cards = expand_cards,
  build_effects = build_effects
}
