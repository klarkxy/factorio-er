-- Run from repository root with lua tools/test_visuals.lua (no game required).
package.path = "mod/?.lua;" .. package.path
defines = {
  direction = { north = 0, east = 4, south = 8, west = 12 },
  entity_status = { disabled_by_control_behavior = 1 },
  entity_status_diode = { red = 1, green = 2 }
}
storage, game = {}, { tick = 0, surfaces = {} }
local gfx = require("prototypes.sounds_and_sprites")
local tint = { r = 0.5, g = 0.5, b = 0.5 }
local layers = gfx.entity_sprite("er-clutch", 1, 1, { tint = tint }).layers
assert(layers[1].tint == tint and not layers[2].tint)
assert(gfx.entity_sprite("er-cooling-fin", 1, 1, { tint = tint, no_shadow = true }).tint == tint)
for id, spec in pairs(gfx.ENTITY_SPECS) do
  if spec.directional then
    local boiler = spec.w ~= spec.h
    local sprites = boiler and gfx.boiler_pictures(id) or gfx.entity_sprite_4way(id)
    for dir, sprite in pairs(sprites) do
      local main = (sprite.structure or sprite).layers[1]
      local sideways = dir == "east" or dir == "west"
      assert(main.width == 64 * (sideways and spec.h or spec.w))
      assert(main.height == 64 * (sideways and spec.w or spec.h))
      assert(main.filename:find(id .. "-" .. dir:sub(1, 1) .. ".png", 1, true))
    end
  end
end

-- Exercise recipe construction against item prototypes like the base game's.
local cast_count = 0
data = { raw = { item = {} } }
for _, name in ipairs({"iron-plate","iron-gear-wheel","pipe","iron-stick","copper-plate","copper-cable","steel-plate"}) do
  data.raw.item[name] = { icon = name .. ".png", icon_size = 64 }
end
function data:extend(recipes)
  for _, recipe in ipairs(recipes) do
    if recipe.name:match("^er%-cast%-") then
      assert(recipe.icons[1].icon == recipe.results[1].name .. ".png")
      assert(recipe.icons[2].icon:find("er-casting-machine.png", 1, true))
      cast_count = cast_count + 1
    end
  end
end
require("prototypes.recipes")
assert(cast_count == 7)

local bus = { grid = require("scripts.util.grid"), storage = require("scripts.util.storage"), modules = {} }
local state = bus.storage.init()
local function entity(name, unit, x, y, dir)
  return { name = "er-" .. name, unit_number = unit, valid = true, surface_index = 1,
    position = { x = x, y = y }, direction = dir, energy = 1e6 }
end
local marker
rendering = { draw_circle = function(opts)
  opts.valid = true
  opts.destroy = function() opts.valid = false end
  marker = opts
  return opts
end }
local mech = require("scripts.mechanical")
mech.bind(bus)
local clutch = entity("clutch", 1, 0, 0, 0)
clutch.get_control_behavior = function() return nil end
mech.on_built(clutch)
mech.update(0, 0)
assert(marker.filled and marker.valid)
local previous = marker
mech.update(15, 15)
assert(marker == previous)
mech.on_gui_action(1, "toggle_clutch")
assert(not previous.valid and not marker.filled)
clutch.disabled_by_control_behavior = true
mech.on_gui_action(1, "toggle_clutch")
assert(not marker.filled)
clutch.disabled_by_control_behavior = false
mech.update(30, 15)
assert(marker.filled)
mech.on_removed(clutch, 1)
assert(not marker.valid)

-- A source at the origin encounters one component four tiles east.
bus.grid.get_units_at_tile = function(_, x, y)
  if x == 4 and y == 0 then return { [3] = true } end
end
local he = require("scripts.highenergy")
he.bind(bus)
local injector = entity("particle-injector", 2, 0, 0, 4)
local extractor = entity("beam-extractor", 3, 4, 0, 0)
he.on_built(injector)
he.on_built(extractor)
he.update(0, 0)
local rays = he.get_selection_overlay(extractor)
assert(#rays == 3 and rays[1].to.x < 4 and rays[2].to.x > 4 and rays[3].to.y < 0)
injector.energy = 0
he.update(15, 15)
assert(not state.highenergy.extractors[3].branch_dir and #he.get_selection_overlay(extractor) == 1)
he.on_removed(extractor, 3)
local magnet = entity("bending-magnet", 3, 4, 0, 8)
he.on_built(magnet)
injector.energy = 1e6
he.update(30, 15)
rays = he.get_selection_overlay(magnet)
assert(#rays == 2 and rays[1].to.x < 4 and rays[2].to.y > 0)

local optics = require("scripts.optics")
optics.bind(bus)
local emitter = entity("laser-emitter", 2, 0, 0, 4)
local splitter = entity("beam-splitter", 3, 4, 0, 0)
optics.on_built(emitter)
optics.on_built(splitter)
optics.update(0, 0)
rays = optics.get_selection_overlay(splitter)
assert(#rays == 2 and rays[1].to.x > 4 and rays[2].to.y > 0)
emitter.energy = 0
optics.update(15, 15)
assert(not optics.get_selection_overlay(splitter))
print("Visual state tests passed")
