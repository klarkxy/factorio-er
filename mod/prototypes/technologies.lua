-- Factorio: Megastructures — 8-Card Cross-Disciplinary Technology DAG (#24)
-- Builds all 59 canonical technologies from `prototypes/tech_catalog.lua` plus hidden
-- v0.1.0 save-migration stubs (`hidden = true, enabled = false, prerequisites = {}`).

local gfx = require("prototypes.sounds_and_sprites")
local catalog = require("prototypes.tech_catalog")

local techs = {}

for idx, node in ipairs(catalog.NODES) do
  local icons = node.practice_card
    and gfx.practice_tech_icons(node.practice_card)
    or gfx.tech_icons(node.icon_art or "er-tech-mechanical", node.domain or "mechanical")

  local proto = {
    type = "technology",
    name = node.name,
    icons = icons,
    prerequisites = table.deepcopy(node.prerequisites or {}),
    effects = catalog.build_effects(node),
    essential = node.is_core == true,
    order = string.format("er-r%02d-%02d[%s]", node.rank, idx, node.name)
  }

  if node.trigger then
    proto.research_trigger = table.deepcopy(node.trigger)
  elseif node.is_infinite then
    proto.unit = {
      count_formula = node.count_formula,
      ingredients = catalog.expand_cards(node.cards),
      time = node.time
    }
    proto.max_level = "infinite"
    proto.upgrade = true
  else
    proto.unit = {
      count = node.count,
      ingredients = catalog.expand_cards(node.cards),
      time = node.time
    }
  end

  techs[#techs + 1] = proto
end

-- Legacy v0.1.0 technology IDs retained as hidden, zero-edge migration stubs (`data.raw` never `= nil`)
local LEGACY_STUB_TECHS = {
  "er-pneumatics",
  "er-thermal-engineering",
  "er-steam-power",
  "er-industrial-ventilation",
  "er-reflux-chemistry",
  "er-precision-engineering",
  "er-cryogenics",
  "er-electromagnetism",
  "er-cryo-reflux",
  "er-beam-isotopes",
  "er-ground-joint-trial",
  "er-infinite-mechanical-efficiency",
  "er-infinite-thermal-recovery",
  "er-infinite-optical-focus",
  "er-infinite-beam-luminosity",
  "er-steam-defense"
}

for idx, legacy_name in ipairs(LEGACY_STUB_TECHS) do
  techs[#techs + 1] = {
    type = "technology",
    name = legacy_name,
    icons = gfx.tech_icons("er-tech-mechanical", "mechanical"),
    prerequisites = {},
    effects = {},
    hidden = true,
    enabled = false,
    essential = false,
    unit = {
      count = 1,
      time = 1,
      ingredients = { { "er-card-mechanical", 1 } }
    },
    order = string.format("z-er-legacy-%02d[%s]", idx, legacy_name)
  }
end

data:extend(techs)
