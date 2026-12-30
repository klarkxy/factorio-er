-- Engineering Revolution: Restructured 7-Stage Technology Tree & Infinite Engineering Research
-- The defense branch is optional. Its recipes and research live in prototypes/defense.lua.

local gfx = require("prototypes.sounds_and_sprites")

local function unlock_recipes(list)
  local out = {}
  for i = 1, #list do
    out[i] = { type = "unlock-recipe", recipe = list[i] }
  end
  return out
end

local PACKS_RED = {
  { "automation-science-pack", 1 }
}

local PACKS_RG = {
  { "automation-science-pack", 1 },
  { "logistic-science-pack", 1 }
}

local PACKS_RGB = {
  { "automation-science-pack", 1 },
  { "logistic-science-pack", 1 },
  { "chemical-science-pack", 1 }
}

local PACKS_FIELD = {
  { "automation-science-pack", 1 },
  { "logistic-science-pack", 1 },
  { "chemical-science-pack", 1 },
  { "er-engineering-data", 1 }
}

local PACKS_ENGINEERING = {
  { "automation-science-pack", 1 },
  { "logistic-science-pack", 1 },
  { "chemical-science-pack", 1 },
  { "production-science-pack", 1 },
  { "utility-science-pack", 1 },
  { "er-engineering-data", 1 }
}

data:extend({
  -- ==========================================================================
  -- STAGE 1: CONCENTRATED POWER (Mechanical, Pneumatic, Thermal, Steam)
  -- ==========================================================================
  {
    type = "technology",
    name = "er-mechanical-transmission",
    icons = gfx.tech_icons("er-tech-mechanical", "mechanical"),
    prerequisites = { "automation-science-pack" },
    essential = true,
    effects = unlock_recipes({
      "er-underground-shaft",
      "er-gearbox",
      "er-clutch",
      "er-flywheel",
      "er-mechanical-inserter",
      "er-long-mechanical-inserter",
      "er-mechanical-drill",
      "er-combustion-engine"
    }),
    unit = {
      count = 10,
      ingredients = PACKS_RED,
      time = 10
    },
    order = "a-er-1a[mechanical-transmission]"
  },
  {
    type = "technology",
    name = "er-pneumatics",
    icons = gfx.tech_icons("er-tech-pneumatic", "pneumatic"),
    prerequisites = { "er-mechanical-transmission" },
    effects = unlock_recipes({
      "er-cooling-fin"
    }),
    unit = {
      count = 15,
      ingredients = PACKS_RED,
      time = 10
    },
    order = "a-er-1b[pneumatics]"
  },
  {
    type = "technology",
    name = "er-thermal-engineering",
    icons = gfx.tech_icons("er-tech-thermal", "thermal"),
    prerequisites = { "er-mechanical-transmission" },
    essential = true,
    effects = unlock_recipes({
      "er-combustion-chamber",
      "er-central-smelter"
    }),
    unit = {
      count = 20,
      ingredients = PACKS_RED,
      time = 15
    },
    order = "a-er-1c[thermal-engineering]"
  },
  {
    type = "technology",
    name = "er-steam-power",
    icons = gfx.tech_icons("er-tech-mechanical", "mechanical"),
    prerequisites = { "er-thermal-engineering" },
    effects = unlock_recipes({
      "er-heat-boiler",
      "er-steam-engine",
      "er-high-pressure-turbine"
    }),
    essential = true,
    unit = { count = 20, time = 15, ingredients = PACKS_RED },
    order = "a-er-1d[steam-power]"
  },

  -- ==========================================================================
  -- STAGE 2: ELECTRIFICATION & OPTIONAL ZERO-CODE AUTOMATION (#30)
  -- ==========================================================================
  {
    type = "technology",
    name = "er-electrification",
    icons = gfx.tech_icons("er-tech-power", "power"),
    prerequisites = { "er-steam-power", "logistic-science-pack", "steel-processing" },
    essential = true,
    effects = unlock_recipes({
      "er-generator",
      "er-electric-motor",
      "er-electric-fan",
      "er-electric-heater"
    }),
    unit = {
      count = 50,
      ingredients = PACKS_RG,
      time = 20
    },
    order = "b-er-2a[electrification]"
  },
  {
    type = "technology",
    name = "er-oni-automation",
    icons = gfx.tech_icons("er-tech-control", "control"),
    prerequisites = { "er-electrification", "circuit-network" },
    effects = unlock_recipes({
      "er-sensor-bridge",
      "er-analog-gauge",
      "er-signal-filter",
      "er-signal-delay",
      "er-signal-timer",
      "er-pulse-counter",
      "er-memory-latch",
      "er-hysteresis-switch"
    }),
    unit = {
      count = 50,
      ingredients = PACKS_RG,
      time = 15
    },
    order = "b-er-2b[oni-automation]"
  },
  {
    type = "technology",
    name = "er-sequence-control",
    icons = gfx.tech_icons("er-tech-control", "control"),
    prerequisites = { "er-oni-automation" },
    effects = unlock_recipes({
      "er-signal-selector",
      "er-step-sequencer"
    }),
    unit = {
      count = 90,
      ingredients = PACKS_RG,
      time = 20
    },
    order = "b-er-2c[sequence-control]"
  },

  -- ==========================================================================
  -- STAGE 3: CONTINUOUS PRODUCTION (Molten Metallurgy & Reflux Chemistry)
  -- ==========================================================================
  {
    type = "technology",
    name = "er-continuous-metallurgy",
    icons = gfx.tech_icons("er-tech-metallurgy", "metallurgy"),
    prerequisites = { "er-electrification" },
    effects = unlock_recipes({
      "er-blast-furnace",
      "er-molten-pool",
      "er-casting-machine",
      "er-rolling-mill",
      "er-melt-iron-ore",
      "er-melt-copper-ore",
      "er-melt-steel",
      "er-cast-iron-plate",
      "er-cast-iron-gear",
      "er-cast-pipe",
      "er-cast-iron-stick",
      "er-cast-copper-plate",
      "er-cast-copper-cable",
      "er-cast-steel-plate",
      "er-roll-steel-plate",
      "er-roll-rail"
    }),
    unit = {
      count = 120,
      ingredients = PACKS_RG,
      time = 30
    },
    order = "c-er-3a[continuous-metallurgy]"
  },
  {
    type = "technology",
    name = "er-reflux-chemistry",
    icons = gfx.tech_icons("er-tech-chemistry", "chemistry"),
    prerequisites = { "oil-processing" },
    effects = unlock_recipes({
      "er-distillation-stage",
      "er-reflux-condenser",
      "er-distill-crude-balanced",
      "er-distill-crude-light-bias",
      "er-distill-crude-heavy-bias",
      "er-distill-heavy-cut",
      "er-distill-light-cut",
      "er-condense-reflux-vapor"
    }),
    unit = {
      count = 150,
      ingredients = PACKS_RG,
      time = 30
    },
    order = "c-er-3b[reflux-chemistry]"
  },

  -- ==========================================================================
  -- Engineering data has a low-throughput mechanical path on the original shaft.
  -- Optics and beam processing are optional efficiency upgrades.
  {
    type = "technology", name = "er-precision-engineering",
    icons = gfx.tech_icons("er-tech-mechanical", "mechanical"),
    prerequisites = { "chemical-science-pack" }, essential = true,
    effects = unlock_recipes({ "er-precision-frame", "er-large-windmill", "er-shaft-endurance-test", "er-make-thermal-coolant" }),
    unit = { count = 250, time = 30, ingredients = PACKS_RGB },
    order = "d-er-4[precision]"
  },

  -- STAGE 4: ENERGY RECOVERY & CRYOGENICS
  -- ==========================================================================
  {
    type = "technology",
    name = "er-thermal-recovery",
    icons = gfx.tech_icons("er-tech-thermal", "thermal"),
    prerequisites = { "er-continuous-metallurgy", "er-precision-engineering" },
    effects = unlock_recipes({
      "er-thermal-accumulator",
      "er-waste-heat-recoverer",
      "er-underground-heat-pipe",
      "er-geothermal-well",
      "er-roll-precision-frame"
    }),
    unit = {
      count = 200,
      ingredients = PACKS_RGB,
      time = 30
    },
    order = "d-er-4a[thermal-recovery]"
  },
  {
    type = "technology",
    name = "er-cryogenics",
    icons = gfx.tech_icons("er-tech-cryogenics", "cryogenics"),
    prerequisites = { "er-precision-engineering", "er-industrial-ventilation" },
    effects = unlock_recipes({
      "er-heat-exchanger",
      "er-heat-pump",
      "er-heat-pump-chill",
      "er-heat-pump-steam",
      "er-counterflow-cool",
      "er-cooling-tower-reject",
      "er-cooling-tower-condense-steam"
    }),
    unit = {
      count = 250,
      ingredients = PACKS_RGB,
      time = 30
    },
    order = "d-er-4b[cryogenics]"
  },

  -- ==========================================================================
  -- STAGE 5: PRECISION INDUSTRY (Industrial Optics & Electromagnetism)
  -- ==========================================================================
  {
    type = "technology",
    name = "er-industrial-optics",
    icons = gfx.tech_icons("er-tech-optics", "optics"),
    prerequisites = { "er-precision-engineering", "laser", "solar-energy", "er-pneumatics" },
    effects = unlock_recipes({
      "er-laser-emitter",
      "er-solar-heliostat",
      "er-optical-mirror",
      "er-beam-splitter",
      "er-beam-combiner",
      "er-focusing-lens",
      "er-optical-shutter",
      "er-underground-optics",
      "er-optical-absorber",
      "er-optical-pv",
      "er-optical-processor",
      "er-optical-precision-frame",
      "er-optical-advanced-circuit",
      "er-optical-processing-unit",
      "er-optical-engineering-data"
    }),
    unit = {
      count = 350,
      ingredients = PACKS_RGB,
      time = 30
    },
    order = "e-er-5a[industrial-optics]"
  },
  {
    type = "technology",
    name = "er-electromagnetism",
    icons = gfx.tech_icons("er-tech-em", "electromagnetism"),
    prerequisites = { "er-precision-engineering" },
    essential = true,
    effects = unlock_recipes({
      "er-magnet-pole",
      "er-magnetic-sorter",
      "er-induction-heater",
      "er-mag-sort-iron",
      "er-mag-sort-copper",
      "er-mag-superconducting-wire",
      "er-induct-steel"
    }),
    unit = {
      count = 600,
      ingredients = PACKS_RGB,
      time = 30
    },
    order = "e-er-5b[electromagnetism]"
  },

  -- ==========================================================================
  -- Hybrid upgrades sit at the intersection of two optional branches.
  {
    type = "technology", name = "er-superconductivity",
    icons = gfx.tech_icons("er-tech-em", "electromagnetism"),
    prerequisites = { "er-cryogenics", "er-electromagnetism" },
    effects = unlock_recipes({ "er-superconducting-coil", "er-cryo-coil-cooling" }),
    unit = { count = 450, time = 30, ingredients = PACKS_RGB },
    order = "e-er-5c[superconductivity]"
  },
  {
    type = "technology", name = "er-cryo-reflux",
    icons = gfx.tech_icons("er-tech-chemistry", "chemistry"),
    prerequisites = { "er-cryogenics", "er-reflux-chemistry" },
    effects = unlock_recipes({ "er-condense-reflux-cryo" }),
    unit = { count = 100, time = 20, ingredients = PACKS_RGB },
    order = "e-er-5d[cryo-reflux]"
  },
  {
    type = "technology", name = "er-beam-isotopes",
    icons = gfx.tech_icons("er-tech-highenergy", "highenergy"),
    prerequisites = { "er-particle-acceleration", "uranium-processing", "electric-mining-drill" },
    effects = unlock_recipes({ "er-beam-enrich-uranium" }),
    unit = { count = 600, time = 30, ingredients = PACKS_FIELD },
    order = "f-er-6b[isotopes]"
  },

  -- STAGE 6: HIGH-ENERGY PARTICLE ACCELERATION
  -- ==========================================================================
  {
    type = "technology",
    name = "er-particle-acceleration",
    icons = gfx.tech_icons("er-tech-highenergy", "highenergy"),
    prerequisites = { "er-electromagnetism", "processing-unit" },
    essential = true,
    effects = unlock_recipes({
      "er-particle-injector",
      "er-accelerator-cavity",
      "er-bending-magnet",
      "er-beam-extractor",
      "er-particle-target",
      "er-beam-enrich-steel",
      "er-beam-high-energy-matrix",
      "er-beam-engineering-data"
    }),
    unit = {
      count = 1800,
      ingredients = PACKS_FIELD,
      time = 30
    },
    order = "f-er-6a[particle-acceleration]"
  },

  -- ==========================================================================
  -- STAGE 7: GROUND ENDGAME — FULL-FACTORY JOINT-RUN TRIAL
  -- ==========================================================================
  {
    type = "technology",
    name = "er-ground-joint-trial",
    icons = gfx.tech_icons("er-tech-endgame", "endgame"),
    essential = true,
    prerequisites = { "er-particle-acceleration", "concrete" },
    effects = unlock_recipes({
      "er-joint-trial-hub",
      "er-joint-trial-t1-p1",
      "er-joint-trial-t1-p2",
      "er-joint-trial-t1-p3",
      "er-joint-trial-t2-p1",
      "er-joint-trial-t2-p2",
      "er-joint-trial-t2-p3",
      "er-joint-trial-t3-p1",
      "er-joint-trial-t3-p2",
      "er-joint-trial-t3-p3",
      "er-joint-trial-tier-1",
      "er-joint-trial-tier-2",
      "er-joint-trial-tier-3"
    }),
    unit = {
      count = 6000,
      ingredients = PACKS_FIELD,
      time = 40
    },
    order = "g-er-7a[ground-joint-trial]"
  },

  -- ==========================================================================
  -- Repeatable research belongs to the extended science tree.
  -- ==========================================================================
  {
    type = "technology",
    name = "er-infinite-mechanical-efficiency",
    icons = gfx.tech_icons("er-tech-mechanical", "mechanical"),
    prerequisites = { "er-ground-joint-trial", "production-science-pack", "utility-science-pack", "er-thermal-recovery" },
    effects = {
      { type = "laboratory-productivity", modifier = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-precision-frame", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-roll-precision-frame", change = 0.10 }
    },
    unit = {
      count_formula = "500*(1.5^(L-1))",
      ingredients = PACKS_ENGINEERING,
      time = 60
    },
    max_level = "infinite",
    upgrade = true,
    order = "h-er-inf-1[mechanical-efficiency]"
  },
  {
    type = "technology",
    name = "er-infinite-thermal-recovery",
    icons = gfx.tech_icons("er-tech-thermal", "thermal"),
    prerequisites = { "er-ground-joint-trial", "production-science-pack", "utility-science-pack", "er-continuous-metallurgy" },
    effects = {
      { type = "mining-drill-productivity-bonus", modifier = 0.05 },
      { type = "change-recipe-productivity", recipe = "er-melt-iron-ore", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-melt-copper-ore", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-melt-steel", change = 0.10 }
    },
    unit = {
      count_formula = "500*(1.5^(L-1))",
      ingredients = PACKS_ENGINEERING,
      time = 60
    },
    max_level = "infinite",
    upgrade = true,
    order = "h-er-inf-2[thermal-recovery]"
  },
  {
    type = "technology",
    name = "er-infinite-optical-focus",
    icons = gfx.tech_icons("er-tech-optics", "optics"),
    prerequisites = { "er-ground-joint-trial", "production-science-pack", "utility-science-pack", "er-industrial-optics" },
    effects = {
      { type = "ammo-damage", ammo_category = "laser", modifier = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-optical-precision-frame", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-optical-advanced-circuit", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-optical-processing-unit", change = 0.10 }
    },
    unit = {
      count_formula = "500*(1.5^(L-1))",
      ingredients = PACKS_ENGINEERING,
      time = 60
    },
    max_level = "infinite",
    upgrade = true,
    order = "h-er-inf-3[optical-focus]"
  },
  {
    type = "technology",
    name = "er-infinite-beam-luminosity",
    icons = gfx.tech_icons("er-tech-highenergy", "highenergy"),
    prerequisites = { "er-ground-joint-trial", "production-science-pack", "utility-science-pack" },
    effects = {
      { type = "laboratory-speed", modifier = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-beam-high-energy-matrix", change = 0.10 },
      { type = "change-recipe-productivity", recipe = "er-beam-engineering-data", change = 0.10 }
    },
    unit = {
      count_formula = "500*(1.5^(L-1))",
      ingredients = PACKS_ENGINEERING,
      time = 60
    },
    max_level = "infinite",
    upgrade = true,
    order = "h-er-inf-4[beam-luminosity]"
  }
})
