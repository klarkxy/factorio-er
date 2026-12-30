-- Factorio: Megastructures — 8 Flat, Tierless Discipline Science Cards & Route Badging (#24)
-- Styles the 8 flat discipline cards (`er-card-*`), badges multi-route card recipes by shared
-- process machine so players can read production routes directly in crafting GUIs, and keeps
-- vanilla/Space-Age/legacy `er-engineering-data` tool prototypes intact (`data.raw` never `= nil`).

local gfx = require("prototypes.sounds_and_sprites")

local function mould_icon(size, tint)
  local dir = size == 256 and "technology" or "icons"
  return {
    icon = "__engineering-revolution__/graphics/" .. dir .. "/er-research-card.png",
    icon_size = size,
    tint = tint
  }
end

-- 1. Style all 8 flat discipline cards (`ToolPrototype`, `durability = 1`, `stack_size = 200`)
for card_id, cspec in pairs(gfx.DISCIPLINE_CARDS) do
  local tool = data.raw.tool and data.raw.tool[card_id]
  if tool then
    tool.icon, tool.icon_size = nil, nil
    tool.icons = gfx.icons(card_id, "intermediates")
    tool.pictures = nil
    tool.color_hint = { text = cspec.code }
    tool.subgroup = "er-science-cards"
    tool.order = cspec.order
    tool.durability = 1
    tool.stack_size = 200
  end
end

-- 2. Preserve legacy `er-engineering-data` & optional Space Age / vanilla packs safely (never `= nil`)
local legacy_cards = {
  ["automation-science-pack"]      = { 1.00, 0.22, 0.17 },
  ["logistic-science-pack"]        = { 0.26, 1.00, 0.34 },
  ["chemical-science-pack"]        = { 0.19, 0.70, 1.00 },
  ["military-science-pack"]        = { 0.48, 0.51, 0.56 },
  ["production-science-pack"]      = { 0.77, 0.27, 1.00 },
  ["utility-science-pack"]         = { 1.00, 0.93, 0.16 },
  ["space-science-pack"]           = { 1.00, 1.00, 1.00 },
  ["metallurgic-science-pack"]     = { 1.00, 0.54, 0.13 },
  ["agricultural-science-pack"]    = { 0.76, 0.93, 0.18 },
  ["electromagnetic-science-pack"] = { 1.00, 0.33, 0.72 },
  ["cryogenic-science-pack"]       = { 0.39, 0.96, 1.00 },
  ["promethium-science-pack"]      = { 0.62, 0.18, 0.27 },
  ["er-engineering-data"]          = { 0.14, 1.00, 0.85 }
}

for name, tint in pairs(legacy_cards) do
  local item = (data.raw.tool and data.raw.tool[name]) or (data.raw.item and data.raw.item[name])
  if item then
    item.icon, item.icon_size = nil, nil
    item.icons = { mould_icon(64, tint) }
    item.pictures = nil
    item.localised_name = { "er-card." .. name }
    item.localised_description = { "er-card.description" }
    if name == "er-engineering-data" then
      item.color_hint = { text = "E" }
      item.hidden = true
      item.hidden_in_factoriopedia = true
    end
  end
end

-- 3. Badge multi-route science card recipes with their shared process machine icon
local CARD_ROUTE_BADGES = {
  -- Mechanical (M): hand-craftable/assembler common route + precision lathe high-yield route
  { "er-card-mechanical",             "er-card-mechanical", "er-mechanical-assembler" },
  { "er-card-mechanical-precision",   "er-card-mechanical", "er-precision-lathe" },
  -- Thermal (T): heat-pipe bench route + central smelter sintering + blast furnace high-temp route
  { "er-card-thermal",                "er-card-thermal",    "er-heat-exchanger" },
  { "er-card-thermal-sinter",         "er-card-thermal",    "er-central-smelter" },
  { "er-card-thermal-high",           "er-card-thermal",    "er-blast-furnace" },
  -- Material (A): structural alloy assay + hot rolling mill route + induction vacuum route
  { "er-card-material",               "er-card-material",   "er-crusher-screener" },
  { "er-card-material-rolling",       "er-card-material",   "er-rolling-mill" },
  { "er-card-material-induction",     "er-card-material",   "er-induction-heater" },
  -- Fluid (F): steam bench route + counterflow heat-exchanger coolant route
  { "er-card-fluid",                  "er-card-fluid",      "er-mechanical-assembler" },
  { "er-card-fluid-coolant",          "er-card-fluid",      "er-heat-exchanger" },
  -- Chemical (H): petroleum-gas route + coal-gas oil-free route + polymer/acid high-yield route
  { "er-card-chemical",               "er-card-chemical",   "er-distillation-stage" },
  { "er-card-chemical-coal-gas",      "er-card-chemical",   "er-distillation-stage" },
  { "er-card-chemical-catalytic",     "er-card-chemical",   "er-reflux-condenser" },
  -- Electrical (E): coil/circuit route + superconducting high-yield route
  { "er-card-electrical",             "er-card-electrical", "er-mechanical-assembler" },
  { "er-card-electrical-supercond",   "er-card-electrical", "er-magnetic-sorter" },
  -- Control (C): precision instrument route + wafer/processor high-yield route
  { "er-card-control",                "er-card-control",    "er-precision-lathe" },
  { "er-card-control-integrated",     "er-card-control",    "er-mechanical-assembler" },
  -- Optical (O): optical processor standard route + focused high-yield crystal/beam route
  { "er-card-optical",                "er-card-optical",    "er-optical-processor" },
  { "er-card-optical-focused",        "er-card-optical",    "er-focusing-lens" }
}

for _, entry in ipairs(CARD_ROUTE_BADGES) do
  local recipe_name, card_id, machine_id = entry[1], entry[2], entry[3]
  local rec = data.raw.recipe and data.raw.recipe[recipe_name]
  if rec then
    local layers = gfx.icons(card_id, "intermediates")
    local badge = table.deepcopy(gfx.icons(machine_id)[1])
    badge.scale = 0.23
    badge.shift = { -8, 8 }
    layers[#layers + 1] = badge
    rec.icon, rec.icon_size = nil, nil
    rec.icons = layers
  end
end
