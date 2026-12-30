-- Scenario-only practice range. The freeplay control script never loads this file.
local M = {}
local BAR = "er_range_controls"
local function label(key, ...) return { "er-range." .. key, ... } end
local function put(s, name, x, y, dir)
  return assert(s.create_entity{
    name = name, position = {x, y}, force = "player", direction = dir or defines.direction.north,
    raise_built = true
  }, "Could not place " .. name)
end

local function sign(s, key, x, y)
  rendering.draw_text{
    text = label(key), target = {x, y}, surface = s, color = {0.67,0.92,1},
    alignment = "center", scale = 1.2
  }
end

local function supply(s, name, x, y)
  local pipe = put(s, "infinity-pipe", x, y)
  pipe.set_infinity_pipe_filter{
    name = name, percentage = 1, temperature = name == "steam" and 165 or 15, mode = "at-least"
  }
end

local function feeder(s, x, y, name)
  local box = put(s, "infinity-chest", x, y)
  box.set_infinity_container_filter(1, { name = name, count = 20, mode = "at-least" })
  put(s, "fast-inserter", x, y - 1, defines.direction.south)
end

function M.build(surface)
  local r = { surface = surface, targets = {}, sequence = 0 }
  storage.er_range = r
  local power = put(surface, "electric-energy-interface", 79, 16)
  power.electric_buffer_size = 1e8
  power.power_production = 2e7 / 60
  power.energy = 1e8
  put(surface, "substation", 78, 8)
  put(surface, "substation", 91, 8)
  put(surface, "radar", 91.5, 3.5)
  -- A dry gun and steam shutoff can both be tested by removing the supply.
  r.jet = put(surface, "er-steam-turret", 86, 3.5)
  supply(surface, "steam", 84.5, 4.5)
  local gun = put(surface, "gun-turret", 82, 3)
  gun.insert{ name = "firearm-magazine", count = 10 }
  feeder(surface, 82.5, 5.5, "firearm-magazine")
  for x = 78, 93 do
    local wall = put(surface, "stone-wall", x + 0.5, -2.5)
    wall.destructible = false
  end
  sign(surface, "line", 86, -5.1)

  r.tower = put(surface, "er-cooling-tower", 75.5, 11.5)
  r.tower.set_recipe("er-wet-scrubbing")
  r.tower.insert{ name = "stone", count = 10 }
  supply(surface, "water", 77.5, 11.5)
  put(surface, "er-electric-fan", 72, 11, defines.direction.east)
  feeder(surface, 75.5, 14.5, "stone")
  sign(surface, "tower", 75.5, 8.2)

  put(surface, "er-electric-motor", 90.5, 11.5)
  r.clutch = put(surface, "er-clutch", 92.5, 11.5)
  local machine = put(surface, "er-mechanical-assembler", 94.5, 11.5)
  machine.set_recipe("iron-gear-wheel")
  feeder(surface, 94.5, 14.5, "iron-plate")
  local waste = put(surface, "infinity-chest", 97.5, 11.5)
  waste.remove_unfiltered_items = true
  put(surface, "fast-inserter", 96.5, 11.5, defines.direction.west)
  sign(surface, "clutch", 93.5, 15.9)

  -- Loaner equipment stays in a chest. Arriving never replaces the player's armor.
  local rack = put(surface, "steel-chest", 83.5, 10.5)
  for _, name in ipairs({
    "er-work-suit", "er-mobility-armor", "er-engineering-exosuit", "er-thermal-pack",
    "er-flywheel-cell", "er-servo-boots", "er-field-roboport", "er-solar-concentrator",
    "er-flux-shield", "rocket-launcher", "submachine-gun"
  }) do rack.insert{ name = name, count = 1 } end
  for _, name in ipairs({"er-induction-magazine", "er-pulse-rocket", "coal", "construction-robot"}) do
    rack.insert{ name = name, count = 20 }
  end
  sign(surface, "locker", 83.5, 11.5)
end

local function in_range(player, r)
  if not (player and player.valid and player.character and player.character.valid
    and player.character.surface == r.surface and player.force == game.forces.player) then return false end
  local pos = player.character.position
  return pos.x > 68 and pos.x < 112 and pos.y > -23 and pos.y < 24
end

local function launch(r)
  if next(r.targets) then return end
  r.sequence = r.sequence + 1
  r.start = game.tick
  for i = 1, 12 do
    local x, y = 80.5 + i % 6 * 2, -14.5 - math.floor((i - 1) / 6) * 2
    local type_name = i % 4 == 0 and "big-biter" or i % 3 == 0 and "medium-biter" or "small-biter"
    local unit = r.surface.create_entity{ name = type_name, position = { x, y }, force = "enemy" }
    if unit then
      unit.commandable.set_command{
        type = defines.command.go_to_location, destination = { x, -3.8 }, radius = 0.5,
        distraction = defines.distraction.none
      }
      r.targets[#r.targets + 1] = unit
    end
  end
end

function M.on_gui_click(event)
  local r, el = storage.er_range, event.element
  if not (r and r.surface.valid and el and el.valid) then return end
  local player = game.get_player(event.player_index)
  if not in_range(player, r) or el.parent ~= player.gui.top[BAR] then return end
  if el.name == "er_range_test" then
    launch(r)
  elseif el.name == "er_range_exhaust" and r.tower.valid and game.map_settings.pollution.enabled then
    local pos = r.tower.position
    local room = 30 - r.surface.get_pollution(pos)
    if room > 0 then r.surface.pollute(pos, math.min(room, 18), "er-combustion-chamber") end
  end
end

script.on_nth_tick(45, function()
  local r = storage.er_range
  if not r or not r.surface.valid then return end
  for i = #r.targets, 1, -1 do
    local unit = r.targets[i]
    if unit.valid and (game.tick - r.start >= 18 * 60 or unit.position.y > -2
      or unit.position.x < 70 or unit.position.x > 108) then unit.destroy() end
    if not unit.valid then table.remove(r.targets, i) end
  end
  for _, player in pairs(game.connected_players) do
    local bar = player.gui.top[BAR]
    if in_range(player, r) then
      if not bar then
        bar = player.gui.top.add{ type = "frame", name = BAR, direction = "horizontal" }
        bar.add{ type = "button", name = "er_range_test", tooltip = label("test-tip") }
        bar.add{ type = "button", name = "er_range_exhaust", tooltip = label("exhaust-tip"), caption = label("exhaust") }
      end
      bar.er_range_test.enabled = #r.targets == 0
      bar.er_range_test.caption = #r.targets == 0 and label("test") or label("targets", #r.targets)
      bar.er_range_exhaust.enabled = r.tower.valid and game.map_settings.pollution.enabled
    elseif bar then
      bar.destroy()
    end
  end
end)

return M
