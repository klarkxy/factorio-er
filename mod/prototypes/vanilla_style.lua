-- Factorio: Megastructures — Unified Industrial Art Style for Active Vanilla Buildings
-- Replaces major active vanilla industrial buildings with matching Blender 5.2 Cycles
-- `works` models (weathered cast-iron, oxidized verdigris-teal, copper & brass) and
-- harmonizes remaining small/modular vanilla fixtures into the same palette without
-- disturbing shadows, glows, circuit connectors, collision boxes, or DLC compatibility.

local util = require("util")
local works = require("prototypes.works")

local function set_icon(proto_type, name, works_id)
  local icon = works.icon(works_id)
  if not icon then return end
  local ent = data.raw[proto_type] and data.raw[proto_type][name]
  if ent then
    ent.icon = nil
    ent.icon_size = nil
    ent.icons = table.deepcopy(icon)
  end
  local item = data.raw.item and data.raw.item[name]
  if item then
    item.icon = nil
    item.icon_size = nil
    item.icons = table.deepcopy(icon)
  end
end

-- ============================================================================
-- 1. Major Active Vanilla Industrial Buildings -> Blender 5.2 Works Models
-- ============================================================================

-- 1. Chemical Plant (3x3 assembling-machine, 4-way + stirring agitators)
do
  local e = data.raw["assembling-machine"] and data.raw["assembling-machine"]["chemical-plant"]
  if e then
    e.graphics_set = works.machine("er-van-chemical-plant", 0.45)
    set_icon("assembling-machine", "chemical-plant", "er-van-chemical-plant")
  end
end

-- 2. Oil Refinery (5x5 assembling-machine, 4-way + separator flywheel & flare)
do
  local e = data.raw["assembling-machine"] and data.raw["assembling-machine"]["oil-refinery"]
  if e then
    e.graphics_set = works.machine("er-van-oil-refinery", 0.36)
    set_icon("assembling-machine", "oil-refinery", "er-van-oil-refinery")
  end
end

-- 3. Centrifuge (3x3 assembling-machine, 1-way + twin counter-rotating drums)
do
  local e = data.raw["assembling-machine"] and data.raw["assembling-machine"]["centrifuge"]
  if e then
    e.graphics_set = works.machine("er-van-centrifuge", 0.56)
    set_icon("assembling-machine", "centrifuge", "er-van-centrifuge")
  end
end

-- 4. Heat Exchanger (3x2 boiler, 4-way + spinning brass circulation governor)
do
  local e = data.raw["boiler"] and data.raw["boiler"]["heat-exchanger"]
  if e then
    e.pictures = works.boiler("er-van-heat-exchanger")
    set_icon("boiler", "heat-exchanger", "er-van-heat-exchanger")
  end
end

-- 5. Steam Turbine (3x5 generator, Factorio 2.1 `pictures.{north,east,south,west}.animation`)
do
  local e = data.raw["generator"] and data.raw["generator"]["steam-turbine"]
  if e then
    local v_anim = works.anim_view("er-van-steam-turbine", "n", 0.55)
    local h_still = works.still_dir("er-van-steam-turbine", "e")
    for _, layer in ipairs(h_still.layers) do
      layer.frame_count = 1
      layer.line_length = 1
    end
    e.pictures = {
      north = { animation = v_anim },
      south = { animation = table.deepcopy(v_anim) },
      east  = { animation = h_still },
      west  = { animation = table.deepcopy(h_still) }
    }
    e.vertical_animation = nil
    e.horizontal_animation = nil
    set_icon("generator", "steam-turbine", "er-van-steam-turbine")
  end
end

-- 6. Storage Tank (3x3 storage-tank, 2-way N/E riveted pressure vessel)
do
  local e = data.raw["storage-tank"] and data.raw["storage-tank"]["storage-tank"]
  if e and e.pictures then
    local n_pic = works.still_dir("er-van-storage-tank", "n")
    local e_pic = works.still_dir("er-van-storage-tank", "e")
    e.pictures.picture = {
      north = n_pic,
      south = table.deepcopy(n_pic),
      east  = e_pic,
      west  = table.deepcopy(e_pic)
    }
    set_icon("storage-tank", "storage-tank", "er-van-storage-tank")
  end
end

-- 7. Solar Panel (3x3 solar-panel, 1-way matching er-optical-pv)
do
  local e = data.raw["solar-panel"] and data.raw["solar-panel"]["solar-panel"]
  if e then
    e.picture = works.still("er-van-solar-panel")
    e.overlay = nil
    set_icon("solar-panel", "solar-panel", "er-van-solar-panel")
  end
end

-- 8. Accumulator (2x2 accumulator, 1-way + animated capacitive charge ring)
do
  local e = data.raw["accumulator"] and data.raw["accumulator"]["accumulator"]
  if e and e.chargable_graphics then
    local base_still = works.still("er-van-accumulator")
    local run_anim = works.anim_view("er-van-accumulator", "n", 0.45)
    e.chargable_graphics.picture = base_still
    e.chargable_graphics.charge_animation = run_anim
    e.chargable_graphics.discharge_animation = table.deepcopy(run_anim)
    set_icon("accumulator", "accumulator", "er-van-accumulator")
  end
end

-- 9. Substation (2x2 electric-pole, 1-way cast-iron transformer & ceramic HV gantry)
do
  local e = data.raw["electric-pole"] and data.raw["electric-pole"]["substation"]
  if e then
    e.pictures = works.rotated_still("er-van-substation", 1)
    e.connection_points = {
      {
        shadow = {
          copper = util.by_pixel(115, 8),
          green  = util.by_pixel(105, 18),
          red    = util.by_pixel(125, 18)
        },
        wire = {
          copper = util.by_pixel(0, -78),
          green  = util.by_pixel(-16, -66),
          red    = util.by_pixel(16, -66)
        }
      }
    }
    set_icon("electric-pole", "substation", "er-van-substation")
  end
end

-- 10. Roboport (4x4 roboport, 1-way industrial hangar + rotating radar mast)
do
  local e = data.raw["roboport"] and data.raw["roboport"]["roboport"]
  if e then
    e.base = works.still("er-van-roboport")
    e.base_patch = util.empty_sprite()
    e.base_animation = works.motion_anim("er-van-roboport", 0.36)
    e.door_animation_up = util.empty_sprite()
    e.door_animation_down = util.empty_sprite()
    set_icon("roboport", "roboport", "er-van-roboport")
  end
end

-- 11. Radar (3x3 radar, static pedestal integration + 24-angle rotating lattice dish)
do
  local e = data.raw["radar"] and data.raw["radar"]["radar"]
  if e then
    e.integration_patch = works.still("er-van-radar")
    e.pictures = works.rotated_motion("er-van-radar")
    set_icon("radar", "radar", "er-van-radar")
  end
end

-- 12. Electric Mining Drill (3x3 mining-drill, 4-way + rotating heavy spiral auger)
do
  local e = data.raw["mining-drill"] and data.raw["mining-drill"]["electric-mining-drill"]
  if e then
    local anim = works.machine("er-van-electric-mining-drill", 0.52).animation
    e.graphics_set = {
      animation = anim
    }
    e.wet_mining_graphics_set = {
      animation = table.deepcopy(anim)
    }
    set_icon("mining-drill", "electric-mining-drill", "er-van-electric-mining-drill")
  end
end

-- ============================================================================
-- 2. Industrial Palette Harmonization for Remaining Active Vanilla Fixtures
-- ============================================================================
-- Applies a subtle cool cast-iron / oxidized verdigris tint to non-shadow,
-- non-glow, untinted sprite nodes on small vanilla fixtures so belts, pipes,
-- inserters, poles, chests, walls, turrets & combinators blend harmoniously
-- with the Blender 5.2 works buildings while preserving tier/color readability.

local HARMONY_TINT = { r = 0.87, g = 0.93, b = 0.91, a = 1.0 }

local function tint_sprite_tree(node, seen)
  if type(node) ~= "table" then return end
  seen = seen or {}
  if seen[node] then return end
  seen[node] = true

  if node.draw_as_shadow or node.draw_as_glow or node.draw_as_light then
    return
  end
  if type(node.filename) == "string" or type(node.filenames) == "table" or type(node.stripes) == "table" then
    if not node.tint then
      node.tint = table.deepcopy(HARMONY_TINT)
    end
  end
  for k, v in pairs(node) do
    if type(v) == "table" and k ~= "tint" and k ~= "shift" and k ~= "hr_version" and k ~= "stripes" then
      tint_sprite_tree(v, seen)
    end
  end
end

local HARMONIZE_FIXTURES = {
  { "electric-pole",         { "small-electric-pole", "medium-electric-pole", "big-electric-pole" } },
  { "container",             { "wooden-chest", "iron-chest", "steel-chest" } },
  { "logistic-container",    { "active-provider-chest", "passive-provider-chest", "storage-chest", "buffer-chest", "requester-chest" } },
  { "pipe",                  { "pipe" } },
  { "pipe-to-ground",        { "pipe-to-ground" } },
  { "pump",                  { "pump" } },
  { "offshore-pump",         { "offshore-pump" } },
  { "mining-drill",          { "pumpjack" } },
  { "inserter",              { "inserter", "long-handed-inserter", "fast-inserter", "bulk-inserter" } },
  { "transport-belt",        { "transport-belt", "fast-transport-belt", "express-transport-belt" } },
  { "underground-belt",      { "underground-belt", "fast-underground-belt", "express-underground-belt" } },
  { "splitter",              { "splitter", "fast-splitter", "express-splitter" } },
  { "wall",                  { "stone-wall" } },
  { "gate",                  { "gate" } },
  { "ammo-turret",           { "gun-turret" } },
  { "electric-turret",       { "laser-turret" } },
  { "fluid-turret",          { "flamethrower-turret" } },
  { "train-stop",            { "train-stop" } },
  { "lamp",                  { "small-lamp" } },
  { "arithmetic-combinator", { "arithmetic-combinator" } },
  { "decider-combinator",    { "decider-combinator" } },
  { "constant-combinator",   { "constant-combinator" } },
  { "selector-combinator",   { "selector-combinator" } },
  { "power-switch",          { "power-switch" } },
  { "programmable-speaker",  { "programmable-speaker" } },
  { "display-panel",         { "display-panel" } },
  { "cargo-landing-pad",     { "cargo-landing-pad" } }
}

local GRAPHICS_KEYS = {
  "picture", "pictures", "structure", "animations", "animation",
  "belt_animation_set", "graphics_set", "base_picture", "folded_animation",
  "preparing_animation", "prepared_animation", "attacking_animation",
  "folding_animation", "hand_base_picture", "hand_closed_picture",
  "hand_open_picture", "platform_picture", "sprites", "vertical_animation",
  "horizontal_animation", "top_wall_pictures", "wall_diode_green", "picture_off",
  "picture_on", "power_on_animation", "sprite", "base"
}

for _, group in ipairs(HARMONIZE_FIXTURES) do
  local bucket = data.raw[group[1]]
  if bucket then
    for _, name in ipairs(group[2]) do
      local ent = bucket[name]
      if ent then
        for _, gkey in ipairs(GRAPHICS_KEYS) do
          if type(ent[gkey]) == "table" then
            tint_sprite_tree(ent[gkey])
          end
        end
      end
    end
  end
end
