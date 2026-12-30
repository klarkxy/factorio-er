-- Engineering Revolution · interactive workshop
-- All supplies and outlets are real, removable entities, built once in this scenario.
local defense = require("__engineering-revolution__/scripts/defense_lab")

local N, E, S, W = defines.direction.north, defines.direction.east, defines.direction.south, defines.direction.west
local COOLANT = "er-thermal-coolant"
local HUB = { 18.5, 42.5 }

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  return surface.create_entity(spec)
end

local function put(surface, name, x, y, direction, recipe)
  local entity = place(surface, { name = name, position = { x, y }, direction = direction })
  if recipe then entity.set_recipe(recipe) end
  return entity
end

local function draw_sign(surface, text_key, x, y, color)
  rendering.draw_text{
    text = { "er-sandbox." .. text_key }, surface = surface, target = { x, y },
    color = color, scale = 1.25, alignment = "center"
  }
end

local function spawn_power_hub(surface, x, y, pole_x, pole_y)
  local eei = put(surface, "electric-energy-interface", x, y)
  eei.electric_buffer_size = 1e9
  eei.power_production = 2e8 / 60
  eei.power_usage = 0
  eei.energy = 1e9
  put(surface, "substation", pole_x or x + 3, pole_y or y)
end

-- The side always points away from the machine. Outlets keep a sample for the player.
local SIDES = { [N] = { 0, -1, S }, [E] = { 1, 0, W }, [S] = { 0, 1, N }, [W] = { -1, 0, E } }

local function stock(surface, x, y, item, outlet)
  local chest = put(surface, "infinity-chest", x, y)
  chest.set_infinity_container_filter(1, {
    name = item, count = outlet and 20 or 200, mode = outlet and "at-most" or "at-least"
  })
end

local function feed(surface, x, y, side, item, bulk)
  local d = SIDES[side]
  stock(surface, x + d[1], y + d[2], item, false)
  put(surface, bulk and "bulk-inserter" or "fast-inserter", x, y, side)
end

local function collect(surface, x, y, side, item, bulk)
  local d = SIDES[side]
  stock(surface, x + d[1], y + d[2], item, true)
  put(surface, bulk and "bulk-inserter" or "fast-inserter", x, y, d[3])
end

local function supply(surface, x, y, fluid, temperature)
  put(surface, "infinity-pipe", x, y).set_infinity_pipe_filter{
    name = fluid, temperature = temperature, mode = "at-least", percentage = 1
  }
end

-- An overflow must match the hot fluid temperature or it empties the entire segment.
local function drain(surface, x, y, fluid, level, temperature)
  put(surface, "infinity-pipe", x, y).set_infinity_pipe_filter{
    name = fluid, mode = "at-most", percentage = level or 0, temperature = temperature
  }
end

local function build_row(surface)
  draw_sign(surface, "zone-p1", -51, -25, { r = 1, g = 0.8, b = 0.35 })
  spawn_power_hub(surface, -51, -13)
  put(surface, "er-waterwheel", -55.5, -18.5, N)
  for i, product in ipairs({ "iron-gear-wheel", "pipe", "transport-belt" }) do
    local x = -52.5 + (i - 1) * 3
    put(surface, "er-mechanical-assembler", x, -18.5, N, product)
    feed(surface, x - 1, -20.5, N, "iron-plate")
    if product == "transport-belt" then feed(surface, x, -20.5, N, "iron-gear-wheel") end
    collect(surface, x + 1, -20.5, N, product)
  end

  put(surface, "er-shaft", -55.5, -16.5, N)
  put(surface, "er-clutch", -55.5, -15.5, N)
  put(surface, "er-power-splitter", -55.5, -14.5, W)
  put(surface, "er-blower", -57, -14, N)
  put(surface, "er-mechanical-assembler", -53.5, -14.5, N, "iron-gear-wheel")
  feed(surface, -54.5, -12.5, S, "iron-plate")
  collect(surface, -52.5, -12.5, S, "iron-gear-wheel")
end

local function build_steam(surface)
  draw_sign(surface, "zone-p2", -9, -24, { r = 1, g = 0.62, b = 0.22 })
  spawn_power_hub(surface, -7, -16, -7, -13)
  put(surface, "er-waterwheel", -14.5, -18.5, N)
  for sy = -16, -11 do put(surface, "er-shaft", -14.5, sy - 0.5, N) end
  put(surface, "er-blower", -14, -10, S)
  put(surface, "er-combustion-chamber", -14.5, -6.5)
  feed(surface, -15.5, -4.5, S, "coal")
  -- Preheat the buffer once. Two fins sit in the jet and four outside it, so
  -- the chamber stays below its boost cutoff and turning the shaft matters.
  local buffer = put(surface, "er-thermal-accumulator", -17.5, -6.5)
  buffer.temperature = 280
  put(surface, "er-heat-pipe", -14.5, -4.5)
  for x = -13.5, -12.5 do
    for y = -4.5, -2.5 do put(surface, "er-cooling-fin", x, y) end
  end
  for hx = -12, -8 do put(surface, "er-heat-pipe", hx - 0.5, -6.5) end
  put(surface, "er-heat-boiler", -10.5, -8, N)
  supply(surface, -8.5, -7.5, "water", 15)
  put(surface, "er-steam-engine", -10.5, -10.5, N)
  -- The boiler can make twice what this engine consumes. Bleed only the surplus.
  drain(surface, -10.5, -12.5, "steam", 0.5, 165)
  put(surface, "er-flywheel", -7.5, -10.5, N)
  for i = 0, 2 do
    local x = -4.5 + i * 3
    put(surface, "er-mechanical-assembler", x, -10.5, N, "iron-gear-wheel")
    feed(surface, x - 1, -12.5, N, "iron-plate")
    collect(surface, x, -12.5, N, "iron-gear-wheel")
  end
  put(surface, "er-central-smelter", -6.5, -6.5)
  feed(surface, -4.5, -7.5, E, "iron-ore")
  collect(surface, -4.5, -5.5, E, "iron-plate")
  put(surface, "er-waste-heat-recoverer", -6, -3)
  put(surface, "er-heat-pipe", -5.5, -1.5)
  put(surface, "er-cooling-fin", -5.5, -0.5)
end

local function build_power(surface)
  draw_sign(surface, "zone-p3", 28, -24, { r = 0.35, g = 0.85, b = 1 })
  put(surface, "er-waterwheel", 24.5, -18.5, N)
  put(surface, "er-generator", 27.5, -18.5)
  put(surface, "er-mechanical-assembler", 30.5, -18.5, N, "iron-gear-wheel")
  feed(surface, 29.5, -16.5, S, "iron-plate")
  collect(surface, 31.5, -16.5, S, "iron-gear-wheel")

  -- Keep the mine off the workshop grid. The poles are too far apart to bypass the switch.
  local source = put(surface, "small-electric-pole", 27.5, -16.5)
  put(surface, "small-electric-pole", 30.5, -16.5)
  local mine = put(surface, "small-electric-pole", 27.5, -6.5)
  local switch = put(surface, "power-switch", 28, -11)
  local wire = defines.wire_connector_id
  local left = switch.get_wire_connector(wire.power_switch_left_copper, true)
  local right = switch.get_wire_connector(wire.power_switch_right_copper, true)
  source.get_wire_connector(wire.pole_copper, true).connect_to(left)
  mine.get_wire_connector(wire.pole_copper, true).connect_to(right)
  switch.power_switch_state = true

  for ox = 28, 34 do
    for oy = -6, -2 do
      surface.create_entity{ name = "iron-ore", position = { ox, oy }, amount = 50000 }
    end
  end
  put(surface, "er-electric-motor", 27.5, -4.5)
  put(surface, "er-mechanical-drill", 30.5, -4.5, N)
  stock(surface, 30.5, -6.5, "iron-ore", true)
end

local function build_industry(surface)
  draw_sign(surface, "zone-ind", -42, 5, { r = 0.30, g = 0.95, b = 1 })
  spawn_power_hub(surface, -52, 22)
  put(surface, "substation", -52, 7)
  put(surface, "substation", -31, 22)
  put(surface, "substation", -13, 22)

  -- Two casting outlets can consume the full airflow-boosted melt rate.
  local furnace = put(surface, "er-blast-furnace", -54, 16, N, "er-melt-iron-ore")
  furnace.temperature = 650
  feed(surface, -51.5, 16.5, E, "iron-ore")
  local heater = put(surface, "er-electric-heater", -54, 19)
  heater.temperature = 700
  put(surface, "er-electric-fan", -58, 16, E)
  put(surface, "er-molten-pool", -54.5, 12.5)
  put(surface, "er-casting-machine", -51.5, 12.5, N, "er-cast-iron-gear")
  collect(surface, -51.5, 10.5, N, "iron-gear-wheel")
  put(surface, "er-casting-machine", -57.5, 12.5, N, "er-cast-iron-plate")
  collect(surface, -57.5, 10.5, N, "iron-plate")
  put(surface, "er-electric-motor", -43.5, 12.5)
  put(surface, "er-rolling-mill", -46.5, 12.5, N, "er-roll-steel-plate")
  supply(surface, -46.5, 10.5, "er-molten-steel", 1600)
  collect(surface, -46.5, 14.5, S, "steel-plate", true)

  local stage = put(surface, "er-distillation-stage", -36.5, 14.5, N, "er-distill-crude-light-bias")
  stage.temperature = 400
  put(surface, "er-heat-pipe", -35.5, 16.5)
  local heat = put(surface, "er-electric-heater", -34, 17)
  heat.temperature = 450
  supply(surface, -38.5, 14.5, "crude-oil", 25)
  -- Route the middle fraction underground so the three adjacent outlets never mix.
  drain(surface, -37.5, 12.5, "heavy-oil")
  put(surface, "pipe-to-ground", -36.5, 12.5, S)
  put(surface, "pipe-to-ground", -36.5, 10.5, N)
  drain(surface, -36.5, 9.5, "light-oil")
  drain(surface, -35.5, 12.5, "petroleum-gas")

  -- Leave a real tile between the vessels for the heat connection and reflux tee.
  put(surface, "er-reflux-condenser", -36.5, 18.5, N, "er-condense-reflux-cryo")
  put(surface, "pipe", -36.5, 16.5)
  drain(surface, -37.5, 16.5, "er-reflux-vapor", 0.5, 220)
  supply(surface, -36.5, 20.5, "light-oil", 25)
  supply(surface, -38.5, 18.5, COOLANT, -40)
  drain(surface, -34.5, 18.5, COOLANT)

  put(surface, "er-heat-exchanger", -26.5, 14.5, N)
  put(surface, "er-heat-exchanger", -23.5, 14.5, N)
  supply(surface, -28.5, 13.5, COOLANT, 300)
  supply(surface, -21.5, 15.5, COOLANT, 0)
  drain(surface, -21.5, 13.5, COOLANT, 0.25)
  drain(surface, -28.5, 15.5, COOLANT, 0.25)
  put(surface, "er-heat-pump", -14.5, 14.5, N, "er-heat-pump-chill")
  supply(surface, -16.5, 13.5, COOLANT, 15)
  drain(surface, -12.5, 13.5, COOLANT)
  drain(surface, -12.5, 15.5, COOLANT)
end

local function build_optics(surface)
  draw_sign(surface, "zone-front", 14, 6, { r = 0.94, g = 0.65, b = 1 })
  spawn_power_hub(surface, 4, 22)
  spawn_power_hub(surface, 22, 40)
  for _, pos in ipairs({ { 25, 22 }, { 43, 22 }, { 20, 11 }, { 31, 9 }, { 45, 11 } }) do
    put(surface, "substation", pos[1], pos[2])
  end

  put(surface, "er-laser-emitter", 4.5, 14.5, E)
  put(surface, "er-optical-mirror", 10.5, 14.5, E)
  put(surface, "er-beam-splitter", 10.5, 19.5, S)
  put(surface, "er-focusing-lens", 10.5, 22.5, S)
  put(surface, "er-optical-processor", 10.5, 27.5, N, "er-optical-precision-frame")
  for i, item in ipairs({ "steel-plate", "copper-plate", "advanced-circuit" }) do
    feed(surface, 8.5 + i, 29.5, S, item)
  end
  collect(surface, 12.5, 27.5, E, "er-precision-frame")
  put(surface, "er-optical-absorber", 5, 19)
  put(surface, "er-heat-pipe", 5.5, 20.5)

  put(surface, "er-bending-magnet", 24.5, 14.5, E)
  put(surface, "er-particle-injector", 28.5, 14.5, E)
  put(surface, "er-accelerator-cavity", 32.5, 14.5, E)
  put(surface, "er-beam-extractor", 36.5, 14.5, N)
  put(surface, "er-particle-target", 36.5, 9.5, N, "er-beam-high-energy-matrix")
  for i, item in ipairs({ "er-precision-frame", "er-superconducting-wire", "processing-unit" }) do
    feed(surface, 34.5 + i, 7.5, N, item)
  end
  collect(surface, 34.5, 9.5, W, "er-high-energy-matrix")
  put(surface, "er-bending-magnet", 40.5, 14.5, S)
  put(surface, "er-bending-magnet", 40.5, 26.5, W)
  put(surface, "er-accelerator-cavity", 32.5, 26.5, W)
  put(surface, "er-bending-magnet", 24.5, 26.5, N)
  for _, pos in ipairs({ { 24, 11 }, { 40, 11 }, { 40, 30 }, { 24, 30 } }) do
    put(surface, "er-superconducting-coil", pos[1], pos[2], N, "er-cryo-coil-cooling")
    supply(surface, pos[1] - 1.5, pos[2] + 0.5, COOLANT, -50)
    drain(surface, pos[1] + 1.5, pos[2] + 0.5, COOLANT)
  end
end

local function build_trial(surface)
  draw_sign(surface, "zone-trial", HUB[1], 35, { r = 0.66, g = 1, b = 0.65 })
  local hub = place(surface, { name = "er-joint-trial-hub", position = HUB })
  hub.set_recipe(nil)
  local bulk = { "iron-plate", "copper-plate", "steel-plate", "iron-gear-wheel" }
  local precision = { "er-precision-frame", "processing-unit", "er-high-energy-matrix", "er-engineering-data" }
  for i = 1, 4 do
    local x = HUB[1] + i - 3
    -- The iron and copper feeds need four plates each in the very first second.
    feed(surface, x, HUB[2] - 3, N, bulk[i], i <= 2)
    feed(surface, x, HUB[2] + 3, S, precision[i])
  end
  supply(surface, HUB[1] - 3, HUB[2] - 1, "steam", 165)
  supply(surface, HUB[1] + 3, HUB[2] - 1, COOLANT, 15)
end

local function build_sandbox()
  if storage.sandbox_built then return end
  storage.sandbox_built = true
  local surface = game.surfaces[1]
  surface.always_day = true
  -- Keep the workshop peaceful without disabling deliberately spawned test targets.
  surface.peaceful_mode = true
  game.map_settings.enemy_expansion.enabled = false
  surface.request_to_generate_chunks({ 0, 0 }, 4)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -72, 120 do
    for y = -28, 60 do
      local pier = x >= -54 and x <= -46 and y >= -22
      local tile = "refined-concrete"
      if x < 68 and not pier then
        if y >= -25 and y <= -20 then tile = "water" end
        if y == -19 or y == -18 then tile = "grass-1" end
      end
      tiles[#tiles + 1] = { name = tile, position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities({ { -72, -28 }, { 121, 61 } })) do
    if e.valid and e.type ~= "character" then e.destroy() end
  end

  local force = game.forces.player
  force.research_all_technologies()
  build_row(surface)
  build_steam(surface)
  build_power(surface)
  build_industry(surface)
  build_optics(surface)
  build_trial(surface)
  defense.build(surface)
end

-- One entry per destination. A new stop only needs an id, a clear landing and
-- go-<id> / hint-<id> locale keys. A focus and a live readout are optional.
local STOPS = {
  { id = "p1", landing = { -56.5, -11.5 }, focus = { "er-clutch", -55.5, -15.5 },
    watch = { "er-mechanical-assembler", -52.5, -18.5 } },
  { id = "p2", landing = { -12.5, -14.5 }, focus = { "er-shaft", -14.5, -13.5 },
    watch = { "er-combustion-chamber", -14.5, -6.5 } },
  { id = "p3", landing = { 30.5, -11.5 }, focus = { "power-switch", 28, -11 },
    watch = { "er-generator", 27.5, -18.5 } },
  { id = "ind", landing = { -58.5, 18.5 }, focus = { "er-electric-fan", -58, 16 },
    watch = { "er-blast-furnace", -54, 16 } },
  { id = "front", landing = { 12.5, 17.5 }, focus = { "er-optical-mirror", 10.5, 14.5 },
    watch = { "er-optical-processor", 10.5, 27.5 } },
  { id = "defense", landing = { 85.5, 7.5 }, focus = { "er-steam-turret", 86, 3.5 } },
  { id = "trial", landing = { 14.5, 43.5 }, focus = { "er-joint-trial-hub", HUB[1], HUB[2] } }
}

local TOGGLE, GUIDE = "er_sandbox_toggle", "er_sandbox_guide"

local function find(spec)
  return game.surfaces[1].find_entity(spec[1], { spec[2], spec[3] })
end

-- The remote interface exposes stable English metric names, while each player
-- sees their own locale. Look up the named row since trial rows change by phase.
local function metric(info, label)
  for _, entry in ipairs(info and info.metrics or {}) do
    if entry.label == label then return entry.value end
  end
end

local function readout(stop)
  if stop.id == "defense" then
    -- The landing and scrubber share a chunk. Leave controls and targets to the range.
    if not game.map_settings.pollution.enabled then return nil end
    local pollution = game.surfaces[1].get_pollution(stop.landing)
    return { "er-sandbox.pollution", string.format("%.1f", pollution) }
  end
  if not stop.focus then return nil end
  local machine = find(stop.watch or stop.focus)
  if not machine or (stop.watch and not find(stop.focus)) then return { "er-sandbox.missing" } end

  if stop.id == "p1" or stop.id == "p2" or stop.id == "trial" then
    local info = remote.call("engineering_revolution", "get_entity_info", machine.unit_number)
    if stop.id == "p1" then
      return { "er-sandbox.speed-p1", metric(info, "Allocated RPM") or "–", machine.products_finished }
    elseif stop.id == "p2" then
      return { "er-sandbox.air", metric(info, "Airflow Boost") or "–", math.floor(machine.temperature) }
    end
    -- Use the real clock. A supply deficit can pause it or fail the trial.
    local timer = metric(info, "Phase Progress")
    if type(timer) == "string" then
      local phase, elapsed, duration = timer:match("(%d+)/3.-(%d+)%s*/%s*(%d+)")
      if phase then
        if info.status_level == "error" then return { "er-sandbox.trial-failed", phase } end
        if info.bottlenecks and info.bottlenecks[1] then
          return { "er-sandbox.trial-paused", phase, metric(info, "Consecutive Deficit") or "–" }
        end
        return { "er-sandbox.phase", phase, elapsed, duration }
      end
    end
    return { "er-sandbox.wins", metric(info, "Trials Completed") or 0 }
  elseif stop.id == "p3" then
    return { "er-sandbox.output", string.format("%.1f", machine.power_production * 60 / 1000) }
  end

  if stop.id ~= "ind" and stop.id ~= "front" then return nil end
  local speed = machine.is_crafting() and not machine.disabled_by_script and machine.crafting_speed or 0
  return { "er-sandbox.speed-" .. stop.id, string.format("%.2f", speed), machine.products_finished }
end

local function refresh(guide)
  local stop = STOPS[guide.tags.stop]
  local reading = stop and readout(stop)
  guide.reading.visible = reading ~= nil
  guide.reading.caption = reading or ""
end

local function ensure_guide(player)
  local top, left = player.gui.top, player.gui.left
  if not top[TOGGLE] then
    top.add{ type = "button", name = TOGGLE, caption = { "er-sandbox.nav" }, tooltip = { "er-sandbox.nav-tip" } }
  end
  if left[GUIDE] then return left[GUIDE] end
  local guide = left.add{ type = "frame", name = GUIDE, direction = "vertical" }
  guide.style.padding = 6
  local routes = guide.add{ type = "table", name = "routes", column_count = 3 }
  routes.style.horizontal_spacing = 4
  routes.style.vertical_spacing = 3
  for i, stop in ipairs(STOPS) do
    local row = stop.id == "trial" and guide or routes
    local button = row.add{
      type = "button", name = "jump_" .. stop.id, tags = { er_sandbox_stop = i },
      caption = { "er-sandbox.go-" .. stop.id }, tooltip = { "er-sandbox.hint-" .. stop.id }
    }
    button.style.width = row == guide and 284 or 92
    button.style.height = 28
  end
  local hint = guide.add{ type = "label", name = "hint", caption = { "er-sandbox.welcome-guide" } }
  hint.style.single_line = false
  hint.style.maximal_width = 284
  local reading = guide.add{ type = "label", name = "reading", visible = false }
  reading.style.font = "default-bold"
  reading.style.font_color = { r = 0.55, g = 0.94, b = 1 }
  reading.style.single_line = false
  reading.style.maximal_width = 284
  return guide
end

local function travel(player, index)
  local stop = STOPS[index]
  if not stop then return end
  local character = player.character
  if not character or player.vehicle or player.controller_type ~= defines.controllers.character then
    player.print({ "er-sandbox.on-foot" })
    return
  end
  local surface = game.surfaces[1]
  local here = character.position
  if character.surface ~= surface or here.x ~= stop.landing[1] or here.y ~= stop.landing[2] then
    local pos = surface.find_non_colliding_position(character.name, stop.landing, 8, 0.5)
    if not pos or not player.teleport(pos, surface) then
      player.print({ "er-sandbox.blocked" })
      return
    end
  end
  local guide = ensure_guide(player)
  local previous = guide.tags.marker and rendering.get_object_by_id(guide.tags.marker)
  if previous and previous.valid then previous.destroy() end
  guide.tags = { stop = index }
  for i, route in ipairs(STOPS) do
    local row = route.id == "trial" and guide or guide.routes
    row["jump_" .. route.id].toggled = i == index
  end
  guide.hint.caption = { "er-sandbox.hint-" .. stop.id }
  refresh(guide)

  -- Show only this player's experiment target, briefly and without another map label.
  local target = stop.focus and find(stop.focus)
  if target then
    local marker = rendering.draw_circle{
      surface = surface, players = { player }, target = target, time_to_live = 300,
      radius = target.prototype.tile_width * 0.5 + 0.25, width = 4,
      color = { r = 1, g = 0.8, b = 0.16 }, filled = false
    }
    guide.tags = { stop = index, marker = marker.id }
  end

  -- Moving the character does not release an inspector pinned in the old workshop.
  local er = remote.interfaces.engineering_revolution
  if er and er.focus_inspector then
    local unit = target and target.valid and target.unit_number or nil
    local focused = remote.call("engineering_revolution", "focus_inspector", player.index, unit)
    if unit and focused == false then
      -- The vanilla power switch has no engineering panel of its own.
      remote.call("engineering_revolution", "focus_inspector", player.index, nil)
    end
  end
end

script.on_event(defines.events.on_gui_click, function(event)
  defense.on_gui_click(event)
  local button = event.element
  if not (button and button.valid) then return end
  local player = game.get_player(event.player_index)
  if not player then return end
  if button == player.gui.top[TOGGLE] then
    local guide = ensure_guide(player)
    guide.visible = not guide.visible
    if guide.visible then refresh(guide) end
  elseif button.tags.er_sandbox_stop then
    travel(player, button.tags.er_sandbox_stop)
  end
end)

script.on_event(defines.events.on_tick, function(event)
  if not storage.sandbox_built and event.tick >= 1 then
    build_sandbox()
    for _, player in pairs(game.players) do travel(player, 1) end
  end
  if event.tick % 30 == 0 then
    for _, player in pairs(game.connected_players) do
      local guide = player.gui.left[GUIDE]
      if guide and guide.visible then refresh(guide) end
    end
  end
end)

script.on_event(defines.events.on_player_joined_game, function(event)
  local player = game.get_player(event.player_index)
  if player then ensure_guide(player) end
end)

script.on_event(defines.events.on_player_created, function(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  player.cheat_mode = true
  if game.tick >= 1 then build_sandbox() end
  if storage.sandbox_built then travel(player, 1) end

  local starter = {
    ["er-waterwheel"] = 5,
    ["er-mechanical-assembler"] = 10,
    ["er-shaft"] = 50,
    ["er-shaft-corner"] = 20,
    ["er-shaft-junction"] = 20,
    ["er-clutch"] = 10,
    ["er-power-splitter"] = 10,
    ["er-blower"] = 10,
    ["er-combustion-chamber"] = 5,
    ["er-heat-pipe"] = 50,
    ["er-heat-boiler"] = 5,
    ["er-steam-engine"] = 5,
    ["er-flywheel"] = 5,
    ["er-generator"] = 5,
    ["er-electric-motor"] = 5,
    ["er-laser-emitter"] = 5,
    ["er-optical-mirror"] = 20,
    ["er-beam-splitter"] = 10,
    ["er-focusing-lens"] = 10
  }
  for name, cnt in pairs(starter) do
    player.insert({ name = name, count = cnt })
  end

  player.print({ "er-sandbox.welcome-title" })
end)
