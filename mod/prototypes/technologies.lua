-- Factorio: Megastructures — 8-Card Cross-Disciplinary Technology DAG (#24)
-- The catalog defines the playable research nodes and their unlock effects.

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

data:extend(techs)
