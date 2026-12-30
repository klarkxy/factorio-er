-- Keep the standard item IDs, durability, spoilage, quality, recipes, science
-- counts and statistics. All card graphics are a tint of one original mould.
local cards = {
  ["automation-science-pack"]      = {1, 0.22, 0.17},
  ["logistic-science-pack"]        = {0.26, 1, 0.34},
  ["chemical-science-pack"]        = {0.19, 0.7, 1},
  ["military-science-pack"]        = {0.48, 0.51, 0.56},
  ["production-science-pack"]      = {0.77, 0.27, 1},
  ["utility-science-pack"]         = {1, 0.93, 0.16},
  ["space-science-pack"]           = {1, 1, 1},
  ["metallurgic-science-pack"]     = {1, 0.54, 0.13},
  ["agricultural-science-pack"]    = {0.76, 0.93, 0.18},
  ["electromagnetic-science-pack"] = {1, 0.33, 0.72},
  ["cryogenic-science-pack"]       = {0.39, 0.96, 1},
  ["promethium-science-pack"]      = {0.62, 0.18, 0.27},
  ["er-engineering-data"]          = {0.14, 1, 0.85}
}

local function icon(size, tint)
  local dir = size == 256 and "technology" or "icons"
  return { icon = "__engineering-revolution__/graphics/" .. dir .. "/er-research-card.png",
           icon_size = size, tint = tint }
end

local function card(prototype, size, name, tint)
  prototype.icon, prototype.icon_size = nil, nil
  prototype.icons = { icon(size, tint) }
  prototype.localised_name = { "er-card." .. name }
end

for name, tint in pairs(cards) do
  local item = data.raw.item[name] or data.raw.tool[name]
  if item then
    card(item, 64, name, tint)
    item.pictures = nil
    item.localised_description = { "er-card.description" }
    if name == "er-engineering-data" then
      item.color_hint = { text = "E" }
      item.subgroup = "science-pack"
      item.order = "c1[engineering]"
    end
    local tech = data.raw.technology[name]
    if tech then card(tech, 256, name, tint) end
    local recipe = data.raw.recipe[name]
    if recipe then card(recipe, 64, name, tint) end
  end
end

-- Keep the production route visible when picking a recipe from a machine.
for _, route in ipairs({
  { "er-shaft-endurance-test", "er-mechanical-assembler" },
  { "er-optical-engineering-data", "er-optical-processor" },
  { "er-beam-engineering-data", "er-particle-target" }
}) do
  local badge = require("prototypes.sounds_and_sprites").icons(route[2])[1]
  badge.scale, badge.shift = 0.23, {8,8}
  data.raw.recipe[route[1]].icons = {icon(64, cards["er-engineering-data"]), badge}
end
