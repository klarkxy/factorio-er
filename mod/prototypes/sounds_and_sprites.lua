-- Engineering Revolution: Unified Sprite, Icon & Sound Helper Library
-- Set USE_CUSTOM_SPRITES = true once art-director populates mod/graphics/**.
-- All custom entity sprites follow exact tile_w*64 x tile_h*64 dimensions at scale = 0.5.

local M = {}

M.USE_CUSTOM_SPRITES = true

M.DOMAIN_COLORS = {
  thermal          = { r = 1.00, g = 0.52, b = 0.18, a = 1.0 },
  mechanical       = { r = 0.85, g = 0.72, b = 0.36, a = 1.0 },
  pneumatic        = { r = 0.55, g = 0.82, b = 0.96, a = 1.0 },
  metallurgy       = { r = 0.95, g = 0.36, b = 0.16, a = 1.0 },
  power            = { r = 0.32, g = 0.74, b = 1.00, a = 1.0 },
  chemistry        = { r = 0.88, g = 0.82, b = 0.25, a = 1.0 },
  cryogenics       = { r = 0.30, g = 0.88, b = 0.95, a = 1.0 },
  optics           = { r = 0.35, g = 1.00, b = 0.58, a = 1.0 },
  electromagnetism = { r = 0.52, g = 0.45, b = 1.00, a = 1.0 },
  highenergy       = { r = 0.90, g = 0.32, b = 1.00, a = 1.0 },
  control          = { r = 0.86, g = 0.68, b = 0.34, a = 1.0 },
  transport        = { r = 0.42, g = 0.78, b = 0.90, a = 1.0 },
  endgame          = { r = 1.00, g = 0.85, b = 0.30, a = 1.0 },
  intermediates    = { r = 0.80, g = 0.84, b = 0.88, a = 1.0 },
  fluids           = { r = 0.90, g = 0.60, b = 0.30, a = 1.0 }
}

-- Canonical Entity Footprint & Sprite Registry (50 entities)
M.ENTITY_SPECS = {
  -- Thermal (6)
  ["er-combustion-chamber"]   = { w = 3, h = 3, domain = "thermal",          directional = false },
  ["er-heat-pipe"]            = { w = 1, h = 1, domain = "thermal",          directional = false },
  ["er-central-smelter"]      = { w = 3, h = 3, domain = "thermal",          directional = false },
  ["er-heat-boiler"]          = { w = 3, h = 2, domain = "thermal",          directional = true  },
  ["er-thermal-accumulator"]  = { w = 3, h = 3, domain = "thermal",          directional = false },
  ["er-waste-heat-recoverer"] = { w = 2, h = 2, domain = "thermal",          directional = false },

  -- Mechanical (10)
  ["er-waterwheel"]           = { w = 3, h = 3, domain = "mechanical",       directional = true  },
  ["er-mechanical-assembler"] = { w = 3, h = 3, domain = "mechanical",       directional = true  },
  ["er-mechanical-drill"]     = { w = 3, h = 3, domain = "mechanical",       directional = true  },
  ["er-steam-engine"]         = { w = 3, h = 3, domain = "mechanical",       directional = true  },
  ["er-shaft"]                = { w = 1, h = 1, domain = "mechanical",       directional = true  },
  ["er-shaft-corner"]         = { w = 1, h = 1, domain = "mechanical",       directional = true  },
  ["er-shaft-junction"]       = { w = 1, h = 1, domain = "mechanical",       directional = false },
  ["er-clutch"]               = { w = 1, h = 1, domain = "mechanical",       directional = false },
  ["er-power-splitter"]       = { w = 1, h = 1, domain = "mechanical",       directional = true  },
  ["er-flywheel"]             = { w = 3, h = 3, domain = "mechanical",       directional = true  },

  -- Pneumatic (4)
  ["er-blower"]               = { w = 2, h = 2, domain = "pneumatic",        directional = true  },
  ["er-electric-fan"]         = { w = 2, h = 2, domain = "pneumatic",        directional = true  },
  ["er-air-duct"]             = { w = 1, h = 1, domain = "pneumatic",        directional = true  },
  ["er-cooling-fin"]          = { w = 1, h = 1, domain = "pneumatic",        directional = false },

  -- Metallurgy (4)
  ["er-blast-furnace"]        = { w = 4, h = 4, domain = "metallurgy",       directional = false },
  ["er-molten-pool"]          = { w = 3, h = 3, domain = "metallurgy",       directional = false },
  ["er-casting-machine"]      = { w = 3, h = 3, domain = "metallurgy",       directional = false },
  ["er-rolling-mill"]         = { w = 3, h = 3, domain = "metallurgy",       directional = true  },

  -- Power (3)
  ["er-generator"]            = { w = 3, h = 3, domain = "power",            directional = true  },
  ["er-electric-motor"]       = { w = 3, h = 3, domain = "power",            directional = true  },
  ["er-electric-heater"]      = { w = 2, h = 2, domain = "power",            directional = false },

  -- Chemistry (2)
  ["er-distillation-stage"]   = { w = 3, h = 3, domain = "chemistry",        directional = false },
  ["er-reflux-condenser"]     = { w = 3, h = 3, domain = "chemistry",        directional = false },

  -- Cryogenics (3)
  ["er-heat-exchanger"]       = { w = 3, h = 3, domain = "cryogenics",       directional = true  },
  ["er-heat-pump"]            = { w = 3, h = 3, domain = "cryogenics",       directional = false },
  ["er-cooling-tower"]        = { w = 3, h = 3, domain = "cryogenics",       directional = false },

  -- Optics (8 + 3 Megastructures 8-way additions)
  ["er-laser-emitter"]        = { w = 3, h = 3, domain = "optics",           directional = true  },
  ["er-optical-mirror"]       = { w = 1, h = 1, domain = "optics",           directional = true  },
  ["er-beam-splitter"]        = { w = 1, h = 1, domain = "optics",           directional = false },
  ["er-beam-combiner"]        = { w = 1, h = 1, domain = "optics",           directional = true  },
  ["er-focusing-lens"]        = { w = 2, h = 2, domain = "optics",           directional = false },
  ["er-solar-heliostat"]      = { w = 2, h = 2, domain = "optics",           directional = false },
  ["er-optical-shutter"]      = { w = 1, h = 1, domain = "optics",           directional = false },
  ["er-underground-optics"]   = { w = 1, h = 1, domain = "optics",           directional = false },
  ["er-optical-absorber"]     = { w = 2, h = 2, domain = "optics",           directional = false },
  ["er-optical-pv"]           = { w = 2, h = 2, domain = "optics",           directional = false },
  ["er-optical-processor"]    = { w = 3, h = 3, domain = "optics",           directional = false },

  -- Electromagnetism (4)
  ["er-magnet-pole"]          = { w = 2, h = 2, domain = "electromagnetism", directional = false },
  ["er-superconducting-coil"] = { w = 2, h = 2, domain = "electromagnetism", directional = false },
  ["er-magnetic-sorter"]      = { w = 3, h = 3, domain = "electromagnetism", directional = false },
  ["er-induction-heater"]     = { w = 3, h = 3, domain = "electromagnetism", directional = false },

  -- High-Energy (5)
  ["er-particle-injector"]    = { w = 3, h = 3, domain = "highenergy",       directional = true  },
  ["er-accelerator-cavity"]   = { w = 3, h = 3, domain = "highenergy",       directional = false },
  ["er-bending-magnet"]       = { w = 3, h = 3, domain = "highenergy",       directional = true  },
  ["er-beam-extractor"]       = { w = 3, h = 3, domain = "highenergy",       directional = true  },
  ["er-particle-target"]      = { w = 3, h = 3, domain = "highenergy",       directional = false },

  -- Endgame & Aerospace Launch Complex (4 — er-joint-trial-hub retired to hidden migration prototype; #38)
  ["er-joint-trial-hub"]        = { w = 5, h = 5, domain = "endgame",          directional = false },
  ["er-rocket-assembly-bay"]    = { w = 5, h = 5, domain = "endgame",          directional = false },
  ["er-propellant-umbilical"]   = { w = 3, h = 3, domain = "endgame",          directional = true  },
  ["er-launch-control-station"] = { w = 3, h = 3, domain = "endgame",          directional = false },

  -- Control & Instrumentation (10 — Issue #30 ONI-style zero-code automation & gauges)
  ["er-sensor-bridge"]        = { w = 1, h = 1, domain = "control",          directional = true  },
  ["er-analog-gauge"]         = { w = 1, h = 1, domain = "control",          directional = false },
  ["er-signal-filter"]        = { w = 1, h = 1, domain = "control",          directional = true  },
  ["er-signal-delay"]         = { w = 1, h = 1, domain = "control",          directional = true  },
  ["er-signal-timer"]         = { w = 1, h = 1, domain = "control",          directional = false },
  ["er-pulse-counter"]        = { w = 1, h = 1, domain = "control",          directional = true  },
  ["er-memory-latch"]         = { w = 1, h = 1, domain = "control",          directional = true  },
  ["er-hysteresis-switch"]    = { w = 1, h = 1, domain = "control",          directional = true  },
  ["er-signal-selector"]      = { w = 1, h = 2, domain = "control",          directional = true  },
  ["er-step-sequencer"]       = { w = 2, h = 2, domain = "control",          directional = false },

  -- Modular Defense (Issue #34 — custom 3D orthographic prism tower & fire-control center)
  ["er-prism-tower"]          = { w = 2, h = 2, domain = "optics",           directional = false },
  ["er-fire-control-center"]  = { w = 3, h = 3, domain = "control",          directional = false }
}

-- PR-1a (#20, #21) Expanded Mechanical Entities
M.MECH_V2_SPECS = {
  ["er-hand-crank"]               = { w = 2, h = 2, domain = "mechanical", rot4 = true  },
  ["er-windmill"]                 = { w = 3, h = 3, domain = "mechanical", rot4 = true  },
  ["er-large-windmill"]           = { w = 5, h = 5, domain = "mechanical", rot4 = true  },
  ["er-combustion-engine"]        = { w = 3, h = 3, domain = "mechanical", rot4 = true  },
  ["er-high-pressure-turbine"]    = { w = 3, h = 5, domain = "mechanical", rot4 = true  },
  ["er-underground-shaft"]        = { w = 1, h = 1, domain = "mechanical", rot4 = true  },
  ["er-gearbox"]                  = { w = 1, h = 1, domain = "mechanical", rot4 = true  },
  ["er-mechanical-inserter"]      = { w = 1, h = 1, domain = "mechanical", rot4 = false },
  ["er-long-mechanical-inserter"] = { w = 1, h = 1, domain = "mechanical", rot4 = false },
  ["er-mechanical-turret"]        = { w = 2, h = 2, domain = "mechanical", rot4 = false }
}

-- PR-1c (#24) Unified Research Center & Shared Process Machines
-- Kept in a separate table using `rot4` so ENTITY_SPECS stays at the 50 canonical v0.1.0 entries
-- validated by tools/build_sprites.py and tools/test_visuals.py before full art redraw (#29).
M.TECH_PROD_SPECS = {
  ["er-crusher-screener"] = { w = 3, h = 3, domain = "mechanical", rot4 = true  },
  ["er-precision-lathe"]  = { w = 3, h = 3, domain = "mechanical", rot4 = true  },
  ["er-research-center"]  = { w = 3, h = 3, domain = "mechanical", rot4 = false }
}

-- PR-2c (#26) Unconditional Byproduct Disposal Sinks & Mechanical Scrap Recycler
M.MAT_BYPROD_SPECS = {
  ["er-solid-incinerator"]   = { w = 2, h = 2, domain = "thermal",    rot4 = false },
  ["er-flare-stack"]         = { w = 2, h = 2, domain = "chemistry",  rot4 = false },
  ["er-effluent-evaporator"] = { w = 3, h = 3, domain = "cryogenics", rot4 = false },
  ["er-scrap-recycler"]      = { w = 3, h = 3, domain = "metallurgy", rot4 = true  }
}

-- PR-3c (#34) Modular Defense Turrets & Heavy Artillery Mount
M.DEFENSE_SPECS = {
  ["er-cryo-turret"]     = { w = 2, h = 2, domain = "cryogenics", rot4 = true  },
  ["er-heavy-artillery"] = { w = 4, h = 4, domain = "metallurgy", rot4 = false }
}

-- PR-4e (#38) 9x9 Modular Heavy Launch Pad (uses native RocketSilo multi-layer door/rocket rig + custom icon)
M.AEROSPACE_SPECS = {
  ["er-launch-pad"] = { w = 9, h = 9, domain = "endgame", rot4 = false }
}

-- 8 Flat Tierless Discipline Science Card Palette & Codes (#24)
M.DISCIPLINE_CARDS = {
  ["er-card-mechanical"] = { code = "M", order = "01[mechanical]", badge = "__base__/graphics/icons/iron-gear-wheel.png",       tint = { r = 0.96, g = 0.72, b = 0.24, a = 1.0 } },
  ["er-card-thermal"]    = { code = "T", order = "02[thermal]",    badge = "__engineering-revolution__/graphics/icons/er-heat-pipe.png", tint = { r = 1.00, g = 0.42, b = 0.16, a = 1.0 } },
  ["er-card-material"]   = { code = "A", order = "03[material]",   badge = "__base__/graphics/icons/steel-plate.png",           tint = { r = 0.86, g = 0.30, b = 0.28, a = 1.0 } },
  ["er-card-fluid"]      = { code = "F", order = "04[fluid]",      badge = "__base__/graphics/icons/fluid/steam.png",           tint = { r = 0.24, g = 0.82, b = 0.94, a = 1.0 } },
  ["er-card-chemical"]   = { code = "H", order = "05[chemical]",   badge = "__base__/graphics/icons/sulfur.png",                tint = { r = 0.82, g = 0.90, b = 0.22, a = 1.0 } },
  ["er-card-electrical"] = { code = "E", order = "06[electrical]", badge = "__base__/graphics/icons/copper-cable.png",          tint = { r = 0.30, g = 0.56, b = 1.00, a = 1.0 } },
  ["er-card-optical"]    = { code = "O", order = "07[optical]",    badge = "__engineering-revolution__/graphics/icons/er-optical-mirror.png", tint = { r = 0.26, g = 0.96, b = 0.62, a = 1.0 } },
  ["er-card-control"]    = { code = "C", order = "08[control]",    badge = "__base__/graphics/icons/electronic-circuit.png",    tint = { r = 0.74, g = 0.52, b = 0.98, a = 1.0 } }
}

-- Blender 5.2 Real-Motion Pilot Icons (#29 / PR #42)
M.PILOT_ICONS = {
  ["er-shaft"]                = "__engineering-revolution__/graphics/pilot/icons/er-shaft.png",
  ["er-gearbox"]              = "__engineering-revolution__/graphics/pilot/icons/er-gearbox.png",
  ["er-waterwheel"]           = "__engineering-revolution__/graphics/pilot/icons/er-waterwheel.png",
  ["er-windmill"]             = "__engineering-revolution__/graphics/pilot/icons/er-windmill.png",
  ["er-mechanical-drill"]     = "__engineering-revolution__/graphics/pilot/icons/er-mechanical-drill.png",
  ["er-mechanical-assembler"] = "__engineering-revolution__/graphics/pilot/icons/er-mechanical-assembler.png"
}

M.CUSTOM_ICONS = {
  -- Shared Process Machines & Unified Research Center
  ["er-research-center"] = {
    { icon = "__base__/graphics/icons/lab.png", icon_size = 64, tint = { r = 0.92, g = 0.78, b = 0.52, a = 1.0 } },
    { icon = "__engineering-revolution__/graphics/pilot/icons/er-shaft.png", icon_size = 64, scale = 0.26, shift = { -8, 8 } }
  },
  ["er-crusher-screener"] = {
    { icon = "__engineering-revolution__/graphics/icons/er-rolling-mill.png", icon_size = 64, tint = { r = 0.86, g = 0.78, b = 0.64, a = 1.0 } },
    { icon = "__base__/graphics/icons/stone.png", icon_size = 64, scale = 0.25, shift = { 8, 8 } }
  },
  ["er-precision-lathe"] = {
    { icon = "__engineering-revolution__/graphics/pilot/icons/er-mechanical-assembler.png", icon_size = 64, tint = { r = 0.76, g = 0.86, b = 0.96, a = 1.0 } },
    { icon = "__base__/graphics/icons/iron-gear-wheel.png", icon_size = 64, scale = 0.25, shift = { 8, 8 }, tint = { r = 0.95, g = 0.84, b = 0.52, a = 1.0 } }
  },

  -- Universal Reusable Intermediates (#24, #26)
  ["er-iron-rod"] = {
    { icon = "__base__/graphics/icons/iron-stick.png", icon_size = 64, tint = { r = 0.86, g = 0.90, b = 0.96, a = 1.0 } }
  },
  ["er-steel-ball"] = {
    { icon = "__base__/graphics/icons/cannon-shell.png", icon_size = 64, tint = { r = 0.82, g = 0.88, b = 0.95, a = 1.0 } },
    { icon = "__base__/graphics/icons/steel-plate.png", icon_size = 64, scale = 0.23, shift = { 8, 8 } }
  },
  ["er-bearing"] = {
    { icon = "__base__/graphics/icons/iron-gear-wheel.png", icon_size = 64, tint = { r = 0.88, g = 0.76, b = 0.44, a = 1.0 } },
    { icon = "__base__/graphics/icons/steel-plate.png", icon_size = 64, scale = 0.24, shift = { -7, 7 } }
  },
  ["er-electromagnetic-coil"] = {
    { icon = "__base__/graphics/icons/copper-cable.png", icon_size = 64, tint = { r = 1.00, g = 0.66, b = 0.34, a = 1.0 } },
    { icon = "__base__/graphics/icons/iron-stick.png", icon_size = 64, scale = 0.26, shift = { 7, 7 } }
  },
  ["er-small-motor"] = {
    { icon = "__base__/graphics/icons/electric-engine-unit.png", icon_size = 64, tint = { r = 0.84, g = 0.88, b = 0.96, a = 1.0 } }
  },
  ["er-quartz-sand"] = {
    { icon = "__base__/graphics/icons/stone.png", icon_size = 64, tint = { r = 0.96, g = 0.94, b = 0.86, a = 1.0 } }
  },
  ["er-glass-sheet"] = {
    { icon = "__base__/graphics/icons/plastic-bar.png", icon_size = 64, tint = { r = 0.74, g = 0.94, b = 0.98, a = 0.92 } }
  },
  ["er-optical-glass"] = {
    { icon = "__base__/graphics/icons/plastic-bar.png", icon_size = 64, tint = { r = 0.56, g = 0.98, b = 0.88, a = 0.95 } },
    { icon = "__engineering-revolution__/graphics/icons/er-focusing-lens.png", icon_size = 64, scale = 0.25, shift = { 8, 8 } }
  },

  -- Multi-route Coal Gasification Hydrocarbon Fluid
  ["er-coal-gas"] = {
    { icon = "__base__/graphics/icons/fluid/petroleum-gas.png", icon_size = 64, tint = { r = 0.88, g = 0.76, b = 0.38, a = 1.0 } },
    { icon = "__base__/graphics/icons/coal.png", icon_size = 64, scale = 0.24, shift = { 8, 8 } }
  },

  -- 5 Industrial-Identity Engineering Modules (#27)
  ["er-mod-high-speed-bearing"] = {
    { icon = "__base__/graphics/icons/speed-module.png", icon_size = 64, tint = { r = 0.90, g = 0.82, b = 0.62, a = 1.0 } },
    { icon = "__base__/graphics/icons/iron-gear-wheel.png", icon_size = 64, scale = 0.25, shift = { 8, 8 }, tint = { r = 0.96, g = 0.88, b = 0.56, a = 1.0 } }
  },
  ["er-mod-carbide-tooling"] = {
    { icon = "__base__/graphics/icons/productivity-module.png", icon_size = 64, tint = { r = 0.92, g = 0.56, b = 0.38, a = 1.0 } },
    { icon = "__base__/graphics/icons/steel-plate.png", icon_size = 64, scale = 0.25, shift = { 8, 8 } }
  },
  ["er-mod-thermal-insulation"] = {
    { icon = "__base__/graphics/icons/efficiency-module.png", icon_size = 64, tint = { r = 0.72, g = 0.90, b = 0.96, a = 1.0 } },
    { icon = "__engineering-revolution__/graphics/icons/er-heat-pipe.png", icon_size = 64, scale = 0.25, shift = { 8, 8 } }
  },
  ["er-mod-catalyst-bed"] = {
    { icon = "__base__/graphics/icons/productivity-module-2.png", icon_size = 64, tint = { r = 0.94, g = 0.86, b = 0.38, a = 1.0 } },
    { icon = "__base__/graphics/icons/copper-cable.png", icon_size = 64, scale = 0.25, shift = { 8, 8 } }
  },
  ["er-mod-precision-metrology"] = {
    { icon = "__base__/graphics/icons/speed-module-3.png", icon_size = 64, tint = { r = 0.48, g = 0.96, b = 0.76, a = 1.0 } },
    { icon = "__engineering-revolution__/graphics/icons/er-focusing-lens.png", icon_size = 64, scale = 0.25, shift = { 8, 8 } }
  },

  -- PR-2c (#26) Unconditional Byproduct Disposal Buildings & Mechanical Scrap Recycler
  ["er-solid-incinerator"] = {
    { icon = "__base__/graphics/icons/steel-furnace.png", icon_size = 64, tint = { r = 0.74, g = 0.54, b = 0.44, a = 1.0 } },
    { icon = "__base__/graphics/icons/coal.png", icon_size = 64, scale = 0.25, shift = { 8, 8 }, tint = { r = 1.00, g = 0.56, b = 0.22, a = 1.0 } }
  },
  ["er-flare-stack"] = {
    { icon = "__engineering-revolution__/graphics/icons/er-waste-heat-recoverer.png", icon_size = 64, tint = { r = 0.94, g = 0.68, b = 0.34, a = 1.0 } },
    { icon = "__base__/graphics/icons/fluid/petroleum-gas.png", icon_size = 64, scale = 0.25, shift = { 8, -8 } }
  },
  ["er-effluent-evaporator"] = {
    { icon = "__engineering-revolution__/graphics/icons/er-cooling-tower.png", icon_size = 64, tint = { r = 0.72, g = 0.90, b = 0.78, a = 1.0 } },
    { icon = "__base__/graphics/icons/fluid/water.png", icon_size = 64, scale = 0.25, shift = { 8, 8 }, tint = { r = 0.62, g = 0.74, b = 0.48, a = 1.0 } }
  },
  ["er-scrap-recycler"] = {
    { icon = "__engineering-revolution__/graphics/icons/er-rolling-mill.png", icon_size = 64, tint = { r = 0.70, g = 0.76, b = 0.86, a = 1.0 } },
    { icon = "__base__/graphics/icons/iron-gear-wheel.png", icon_size = 64, scale = 0.25, shift = { -8, 8 } }
  },

  -- PR-2c (#26) Solid & Liquid Industrial Byproducts
  ["er-slag"] = {
    { icon = "__base__/graphics/icons/stone.png", icon_size = 64, tint = { r = 0.44, g = 0.38, b = 0.34, a = 1.0 } }
  },
  ["er-mineral-tailings"] = {
    { icon = "__base__/graphics/icons/stone.png", icon_size = 64, tint = { r = 0.68, g = 0.60, b = 0.48, a = 1.0 } }
  },
  ["er-ash"] = {
    { icon = "__base__/graphics/icons/coal.png", icon_size = 64, tint = { r = 0.72, g = 0.72, b = 0.74, a = 1.0 } }
  },
  ["er-bio-waste"] = {
    { icon = "__base__/graphics/icons/wood.png", icon_size = 64, tint = { r = 0.50, g = 0.62, b = 0.32, a = 1.0 } }
  },
  ["er-wastewater"] = {
    { icon = "__base__/graphics/icons/fluid/water.png", icon_size = 64, tint = { r = 0.54, g = 0.64, b = 0.42, a = 1.0 } }
  },
  ["er-acid-effluent"] = {
    { icon = "__base__/graphics/icons/fluid/sulfuric-acid.png", icon_size = 64, tint = { r = 0.68, g = 0.78, b = 0.28, a = 1.0 } }
  },

  -- PR-2c (#26) Fixed-Recipe Optional Specialty Alloys & Materials
  ["er-bronze-plate"] = {
    { icon = "__base__/graphics/icons/copper-plate.png", icon_size = 64, tint = { r = 0.88, g = 0.68, b = 0.36, a = 1.0 } }
  },
  ["er-brass-plate"] = {
    { icon = "__base__/graphics/icons/copper-plate.png", icon_size = 64, tint = { r = 0.98, g = 0.86, b = 0.38, a = 1.0 } }
  },
  ["er-aluminum-plate"] = {
    { icon = "__base__/graphics/icons/iron-plate.png", icon_size = 64, tint = { r = 0.92, g = 0.96, b = 1.00, a = 1.0 } }
  },
  ["er-invar-stainless-plate"] = {
    { icon = "__base__/graphics/icons/steel-plate.png", icon_size = 64, tint = { r = 0.78, g = 0.88, b = 0.84, a = 1.0 } }
  },
  ["er-titanium-alloy"] = {
    { icon = "__base__/graphics/icons/steel-plate.png", icon_size = 64, tint = { r = 0.82, g = 0.86, b = 1.00, a = 1.0 } }
  },
  ["er-tungsten-carbide"] = {
    { icon = "__base__/graphics/icons/steel-plate.png", icon_size = 64, tint = { r = 0.56, g = 0.50, b = 0.72, a = 1.0 } }
  },
  ["er-superalloy-plate"] = {
    { icon = "__base__/graphics/icons/steel-plate.png", icon_size = 64, tint = { r = 0.96, g = 0.72, b = 0.48, a = 1.0 } }
  },
  ["er-monocrystal-wafer"] = {
    { icon = "__base__/graphics/icons/plastic-bar.png", icon_size = 64, tint = { r = 0.44, g = 0.62, b = 0.96, a = 1.0 } },
    { icon = "__base__/graphics/icons/processing-unit.png", icon_size = 64, scale = 0.24, shift = { 8, 8 } }
  },
  ["er-rare-earth-oxide"] = {
    { icon = "__base__/graphics/icons/sulfur.png", icon_size = 64, tint = { r = 0.94, g = 0.56, b = 0.78, a = 1.0 } }
  },
  ["er-raw-crystal"] = {
    { icon = "__base__/graphics/icons/uranium-235.png", icon_size = 64, tint = { r = 0.68, g = 0.96, b = 0.98, a = 1.0 } }
  },
  ["er-catalyst-pellet"] = {
    { icon = "__base__/graphics/icons/solid-fuel.png", icon_size = 64, tint = { r = 0.58, g = 0.88, b = 0.68, a = 1.0 } }
  }
}

for card_id, cspec in pairs(M.DISCIPLINE_CARDS) do
  M.CUSTOM_ICONS[card_id] = {
    { icon = "__engineering-revolution__/graphics/icons/er-research-card.png", icon_size = 64, tint = cspec.tint },
    { icon = cspec.badge, icon_size = 64, scale = 0.24, shift = { 8, 8 } }
  }
end
local FALLBACK_ICONS = {
  thermal          = "__base__/graphics/icons/nuclear-reactor.png",
  mechanical       = "__base__/graphics/icons/assembling-machine-1.png",
  pneumatic        = "__base__/graphics/icons/pump.png",
  metallurgy       = "__base__/graphics/icons/steel-furnace.png",
  power            = "__base__/graphics/icons/steam-engine.png",
  chemistry        = "__base__/graphics/icons/chemical-plant.png",
  cryogenics       = "__base__/graphics/icons/heat-boiler.png",
  optics           = "__base__/graphics/icons/laser-turret.png",
  electromagnetism = "__base__/graphics/icons/beacon.png",
  highenergy       = "__base__/graphics/icons/centrifuge.png",
  control          = "__base__/graphics/icons/decider-combinator.png",
  endgame          = "__base__/graphics/icons/lab.png",
  intermediates    = "__base__/graphics/icons/iron-gear-wheel.png",
  fluids           = "__base__/graphics/icons/fluid/steam.png"
}

local FALLBACK_TECH_ICON = "__base__/graphics/technology/automation-1.png"

local function resolve_spec(id, tile_w, tile_h, opts)
  local spec = M.ENTITY_SPECS[id] or M.TECH_PROD_SPECS[id] or M.MECH_V2_SPECS[id] or M.MAT_BYPROD_SPECS[id] or (M.DEFENSE_SPECS and M.DEFENSE_SPECS[id]) or (M.AEROSPACE_SPECS and M.AEROSPACE_SPECS[id])
  local w = tile_w or (spec and spec.w) or 1
  local h = tile_h or (spec and spec.h) or 1
  local domain = (opts and opts.domain) or (spec and spec.domain) or "mechanical"
  local is_dir = (spec and (spec.directional or spec.rot4)) or false
  local directional = (opts and opts.directional ~= nil) and opts.directional or is_dir
  return w, h, domain, directional
end

function M.icons(id, domain)
  if M.CUSTOM_ICONS and M.CUSTOM_ICONS[id] then
    return table.deepcopy(M.CUSTOM_ICONS[id])
  end
  if M.PILOT_ICONS and M.PILOT_ICONS[id] then
    return {
      {
        icon = M.PILOT_ICONS[id],
        icon_size = 64
      }
    }
  end
  local spec = M.ENTITY_SPECS[id] or M.TECH_PROD_SPECS[id] or M.MECH_V2_SPECS[id] or M.MAT_BYPROD_SPECS[id] or (M.DEFENSE_SPECS and M.DEFENSE_SPECS[id]) or (M.AEROSPACE_SPECS and M.AEROSPACE_SPECS[id])
  local dom = domain or (spec and spec.domain) or "mechanical"
  if M.USE_CUSTOM_SPRITES then
    return {
      {
        icon = "__engineering-revolution__/graphics/icons/" .. id .. ".png",
        icon_size = 64
      }
    }
  end
  return {
    {
      icon = FALLBACK_ICONS[dom] or "__base__/graphics/icons/iron-gear-wheel.png",
      icon_size = 64,
      tint = M.DOMAIN_COLORS[dom]
    }
  }
end

function M.practice_tech_icons(card_id)
  local cspec = M.DISCIPLINE_CARDS and M.DISCIPLINE_CARDS[card_id]
  if not cspec then
    return M.tech_icons("er-tech-mechanical", "mechanical")
  end
  return {
    {
      icon = "__engineering-revolution__/graphics/technology/er-research-card.png",
      icon_size = 256,
      tint = cspec.tint
    },
    {
      icon = cspec.badge,
      icon_size = 64,
      scale = 0.85,
      shift = { 34, 34 }
    }
  }
end

function M.tech_icons(id, domain)
  local dom = domain or "mechanical"
  if M.USE_CUSTOM_SPRITES then
    return {
      {
        icon = "__engineering-revolution__/graphics/technology/" .. id .. ".png",
        icon_size = 256
      }
    }
  end
  return {
    {
      icon = FALLBACK_TECH_ICON,
      icon_size = 256,
      tint = M.DOMAIN_COLORS[dom]
    }
  }
end

local function make_fallback_sprite(w, h, domain, opts)
  local tint = (opts and opts.tint) or M.DOMAIN_COLORS[domain] or { r = 0.8, g = 0.8, b = 0.8, a = 1 }
  -- Use vanilla 64x64 iron-chest / assembling-machine icon scaled cleanly to footprint
  local scale_x = w * 0.5
  local scale_y = h * 0.5
  local scale = math.min(scale_x, scale_y)
  return {
    filename = "__base__/graphics/icons/assembling-machine-2.png",
    priority = "high",
    width = 64,
    height = 64,
    scale = scale,
    shift = (opts and opts.shift) or { 0, 0 },
    tint = tint
  }
end

local function make_custom_sprite(id, suffix, w, h, opts)
  local px_w = w * 64
  local px_h = h * 64
  local suf = suffix or ""
  local file = "__engineering-revolution__/graphics/entity/" .. id .. suf .. ".png"
  local shadow_file = "__engineering-revolution__/graphics/entity/" .. id .. suf .. "-shadow.png"
  local main = {
    filename = file,
    priority = "high",
    width = px_w,
    height = px_h,
    tint = opts and opts.tint,
    scale = 0.5,
    shift = (opts and opts.shift) or { 0, 0 }
  }
  if opts and opts.no_shadow then
    return main
  end
  return {
    layers = {
      main,
      {
        filename = shadow_file,
        priority = "high",
        width = px_w,
        height = px_h,
        scale = 0.5,
        shift = (opts and opts.shadow_shift) or { 0, 0 },
        draw_as_shadow = true
      }
    }
  }
end

function M.entity_sprite(id, tile_w, tile_h, opts)
  local w, h, domain = resolve_spec(id, tile_w, tile_h, opts)
  if not M.USE_CUSTOM_SPRITES then
    return make_fallback_sprite(w, h, domain, opts)
  end
  return make_custom_sprite(id, (opts and opts.suffix) or nil, w, h, opts)
end

-- 8-way SpriteVariations (1..8 corresponding to N, NE, E, SE, S, SW, W, NW via -v0..-v7)
function M.entity_pictures_8way(id, tile_w, tile_h, opts)
  local w, h, domain = resolve_spec(id, tile_w, tile_h, opts)
  local variations = {}
  for i = 0, 7 do
    if not M.USE_CUSTOM_SPRITES then
      variations[i + 1] = make_fallback_sprite(w, h, domain, opts)
    else
      variations[i + 1] = make_custom_sprite(id, "-v" .. tostring(i), w, h, opts)
    end
  end
  return variations
end

-- 16-step SpriteVariations (1..16 via -v0..-v15, e.g. er-analog-gauge needle sweep)
function M.entity_pictures_16way(id, tile_w, tile_h, opts)
  local w, h, domain = resolve_spec(id, tile_w, tile_h, opts)
  local variations = {}
  for i = 0, 15 do
    if not M.USE_CUSTOM_SPRITES then
      variations[i + 1] = make_fallback_sprite(w, h, domain, opts)
    else
      variations[i + 1] = make_custom_sprite(id, "-v" .. tostring(i), w, h, opts)
    end
  end
  return variations
end

function M.entity_sprite_4way(id, tile_w, tile_h, opts)
  local w, h, domain, directional = resolve_spec(id, tile_w, tile_h, opts)
  if not M.USE_CUSTOM_SPRITES then
    local sp = make_fallback_sprite(w, h, domain, opts)
    return { north = sp, east = sp, south = sp, west = sp }
  end
  if directional then
    return {
      north = make_custom_sprite(id, "-n", w, h, opts),
      east  = make_custom_sprite(id, "-e", h, w, opts),
      south = make_custom_sprite(id, "-s", w, h, opts),
      west  = make_custom_sprite(id, "-w", h, w, opts)
    }
  end
  local sp = make_custom_sprite(id, nil, w, h, opts)
  return { north = sp, east = sp, south = sp, west = sp }
end

function M.entity_animation(id, tile_w, tile_h, opts)
  local sp = M.entity_sprite(id, tile_w, tile_h, opts)
  if sp.layers then
    for _, layer in ipairs(sp.layers) do
      layer.frame_count = 1
      layer.line_length = 1
    end
  else
    sp.frame_count = 1
    sp.line_length = 1
  end
  return sp
end

function M.entity_animation_4way(id, tile_w, tile_h, opts)
  local s4 = M.entity_sprite_4way(id, tile_w, tile_h, opts)
  for _, dir in ipairs({ "north", "east", "south", "west" }) do
    local sp = s4[dir]
    if sp.layers then
      for _, layer in ipairs(sp.layers) do
        layer.frame_count = 1
        layer.line_length = 1
      end
    else
      sp.frame_count = 1
      sp.line_length = 1
    end
  end
  return s4
end

function M.crafting_graphics_set(id, tile_w, tile_h, opts)
  return {
    animation = M.entity_animation_4way(id, tile_w, tile_h, opts)
  }
end

function M.mining_graphics_set(id, tile_w, tile_h, opts)
  return {
    animation = M.entity_animation_4way(id, tile_w, tile_h, opts)
  }
end

-- Blender 5.2 Dual-Pass Holdout Pilot Sprite4Way & Animation4Way Helpers (#29 / PR #42)
function M.pilot_sprite_4way(id, frame_px)
  local out = {}
  for dir_name, suf in pairs({ north = "n", east = "e", south = "s", west = "w" }) do
    local stem = "__engineering-revolution__/graphics/pilot/" .. id .. "/" .. id .. "-" .. suf
    out[dir_name] = {
      layers = {
        {
          filename = stem .. "-base.png",
          priority = "high",
          width = frame_px,
          height = frame_px,
          scale = 0.5
        },
        {
          filename = stem .. "-base-shadow.png",
          priority = "high",
          width = frame_px,
          height = frame_px,
          scale = 0.5,
          draw_as_shadow = true
        }
      }
    }
  end
  return out
end

function M.pilot_animation_4way(id, frame_px, frame_count, line_length)
  local out = {}
  for dir_name, suf in pairs({ north = "n", east = "e", south = "s", west = "w" }) do
    local stem = "__engineering-revolution__/graphics/pilot/" .. id .. "/" .. id .. "-" .. suf
    out[dir_name] = {
      layers = {
        {
          filename = stem .. "-base.png",
          priority = "high",
          width = frame_px,
          height = frame_px,
          frame_count = 1,
          repeat_count = frame_count,
          animation_speed = 0.5,
          scale = 0.5
        },
        {
          filename = stem .. "-anim.png",
          priority = "high",
          width = frame_px,
          height = frame_px,
          frame_count = frame_count,
          line_length = line_length,
          scale = 0.5
        },
        {
          filename = stem .. "-base-shadow.png",
          priority = "high",
          width = frame_px,
          height = frame_px,
          frame_count = 1,
          repeat_count = frame_count,
          scale = 0.5,
          draw_as_shadow = true
        },
        {
          filename = stem .. "-anim-shadow.png",
          priority = "high",
          width = frame_px,
          height = frame_px,
          frame_count = frame_count,
          line_length = line_length,
          scale = 0.5,
          draw_as_shadow = true
        }
      }
    }
  end
  return out
end

function M.boiler_pictures(id, tile_w, tile_h, opts)
  local w, h, domain = resolve_spec(id, tile_w, tile_h, opts)
  if not M.USE_CUSTOM_SPRITES then
    local anim = M.entity_animation(id, w, h, opts)
    local pic_set = { structure = anim }
    return { north = pic_set, east = pic_set, south = pic_set, west = pic_set }
  end
  local function anim_for(suf, aw, ah)
    local sp = make_custom_sprite(id, suf, aw, ah, opts)
    if sp.layers then
      for _, layer in ipairs(sp.layers) do
        layer.frame_count = 1
        layer.line_length = 1
      end
    else
      sp.frame_count = 1
      sp.line_length = 1
    end
    return { structure = sp }
  end
  if w ~= h then
    return {
      north = anim_for("-n", w, h),
      east  = anim_for("-e", h, w),
      south = anim_for("-s", w, h),
      west  = anim_for("-w", h, w)
    }
  end
  local pic = anim_for(nil, w, h)
  return { north = pic, east = pic, south = pic, west = pic }
end

function M.working_sound(kind)
  local map = {
    mechanical       = { filename = "__base__/sound/assembling-machine-t1-1.ogg", volume = 0.45 },
    thermal          = { filename = "__base__/sound/furnace.ogg", volume = 0.55 },
    pneumatic        = { filename = "__base__/sound/steam-engine-90bpm.ogg", volume = 0.35 },
    metallurgy       = { filename = "__base__/sound/electric-furnace.ogg", volume = 0.55 },
    power            = { filename = "__base__/sound/steam-turbine.ogg", volume = 0.45 },
    chemistry        = { filename = "__base__/sound/chemical-plant.ogg", volume = 0.45 },
    cryogenics       = { filename = "__base__/sound/heat-pipe.ogg", volume = 0.40 },
    optics           = { filename = "__base__/sound/lab.ogg", volume = 0.40 },
    electromagnetism = { filename = "__base__/sound/beacon-1.ogg", volume = 0.45 },
    highenergy       = { filename = "__base__/sound/centrifuge-1.ogg", volume = 0.50 },
    control          = { filename = "__base__/sound/combinator.ogg", volume = 0.35 },
    endgame          = { filename = "__base__/sound/lab.ogg", volume = 0.50 }
  }
  local entry = map[kind] or map.mechanical
  return {
    main_sounds = {
      {
        sound = {
          filename = entry.filename,
          volume = entry.volume,
          audible_distance_modifier = 0.5
        },
        fade_in_ticks = 4,
        fade_out_ticks = 20
      }
    }
  }
end

return M
