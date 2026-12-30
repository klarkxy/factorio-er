-- Industry shares the game's pollution cloud and enemy forces. Only the sandbox
-- creates enemies. A factory under attack decides which shafts it can spare.
local inspect = require("scripts.util.inspector")
local M = {}
local bus

local ALERT_RADIUS, HOLD_TICKS = 64, 12 * 60
local SCRUB, CAPTURE = "er-wet-scrubbing", 2
local EXHAUST = {
  ["er-mechanical-drill"] = 3.5,
  ["er-mechanical-assembler"] = 0.35,
  ["er-rolling-mill"] = 1.5
}
local TRIP_AT, RESET_AT = 15, 5
local NEXT_MODE = { manual = "air", air = "alarm", alarm = "manual" }

local function state()
  return bus.storage.get().defense
end

local function polluted(surface)
  local p = surface.pollutant_type
  return p and p.name == "pollution" and game.map_settings.pollution.enabled
end

local function track(ent)
  local d, id = state(), ent.unit_number
  local name = ent.name
  if name == "radar" then
    d.radars[id] = d.radars[id] or { entity = ent, count = 0, watch = false }
  elseif name == "er-cooling-tower" then
    d.towers[id] = d.towers[id] or { entity = ent, total = 0 }
  elseif name == "er-clutch" then
    d.clutches[id] = ent
  elseif EXHAUST[name] then
    d.sources[id] = ent
  end
end

local function setup()
  local er = bus.storage.get()
  er.defense = er.defense or {
    radars = {}, clutches = {}, towers = {}, sources = {}, pulses = {}, notifications = {}
  }
  for _, rec in pairs(er.entities) do
    if rec.entity.valid then track(rec.entity) end
  end
end

function M.bind(runtime_bus)
  bus = runtime_bus
  local register = bus.modules.milestones.register_guide_page
  for _, p in ipairs({
    { "defense", "er-steam-turret", "er-steam-defense" },
    { "alarm", "radar", "er-electrification" },
    { "arsenal", "er-induction-magazine", "er-induction-ammunition" },
    { "suits", "er-work-suit", "er-work-suit" }
  }) do
    local key = "er-defense.guide-" .. p[1]
    register{
      id = p[1], sprite = "item/" .. p[2], technology = p[3],
      title = { key }, diagram = { key .. "-diagram" },
      build = { key .. "-build" }, check = { key .. "-check" }
    }
  end
end

M.on_init, M.on_configuration_changed = setup, setup
M.on_built = track

function M.on_removed(_, unit)
  local d = state()
  if not d then return end
  d.radars[unit], d.towers[unit], d.clutches[unit], d.sources[unit] = nil, nil, nil, nil
end

-- The reactor's normal 4 MW is accounted for natively (15/min).
-- Only the actual joules taken out of the burner by forced draft are extra.
function M.on_extra_fuel(ent, joules)
  if joules > 0 and polluted(ent.surface) then
    ent.surface.pollute(ent.position, joules * 15 / (4e6 * 60), ent.name)
  end
end

local function dust(d, mech)
  if not game.map_settings.pollution.enabled then return end
  for id, ent in pairs(d.sources) do
    local work = mech.machine_state[id]
    if ent.valid and work and work.active and work.rpm > 0
      and ent.status == defines.entity_status.working and polluted(ent.surface) then
      ent.surface.pollute(ent.position, EXHAUST[ent.name] * work.rpm / 3600, ent.name)
    end
  end
end

local function scrubbing(entity)
  local recipe = entity.get_recipe()
  return recipe and recipe.name == SCRUB
end

local function scrub(rec)
  local ent = rec.entity
  if not scrubbing(ent) then
    if rec.paused then ent.disabled_by_script = false end
    rec.paused, rec.last = nil, nil
    return
  end
  local surface, pos = ent.surface, ent.position
  local enabled = polluted(surface)
  local cloud = enabled and surface.get_pollution(pos) or 0
  local count = ent.products_finished
  local batches = math.max(0, count - (rec.last or count))
  rec.last = count
  if batches > 0 and cloud > 0 then
    -- Only a completed wash removes pollution. Clamp simultaneous towers to
    -- what is left in this chunk. Cleaning never reverses global evolution.
    local removed = math.min(cloud, CAPTURE * batches)
    cloud = cloud - removed
    surface.set_pollution(pos, cloud)
    surface.pollution_statistics.on_flow(ent.name, -removed)
    rec.total = rec.total + removed
  end
  local pause = not enabled or cloud < CAPTURE
  if pause ~= rec.paused then
    if pause or rec.paused then ent.disabled_by_script = pause end
    rec.paused = pause
  end
end

local function active_radar(rec)
  local e = rec.entity
  return e.valid and e.energy > 0 and not e.disabled_by_script and not e.disabled_by_control_behavior
end

local function sweep(d, radar, tick)
  local e = radar.entity
  radar.count = 0
  if not active_radar(radar) then return end
  local units = e.surface.find_enemy_units(e.position, ALERT_RADIUS, e.force)
  radar.count = #units
  if radar.count == 0 then return end
  local fresh = not radar.until_tick or radar.until_tick < tick
  radar.until_tick = tick + HOLD_TICKS
  if not (fresh and radar.watch) then return end
  local key = e.surface_index .. "-" .. e.force.index
  if (d.notifications[key] or 0) > tick then return end
  d.notifications[key] = tick + 45 * 60
  local p = units[1].position
  e.force.print({ "er-defense.contact", radar.count,
    string.format("[gps=%.1f,%.1f,%s]", p.x, p.y, e.surface.name) })
end

local function under_attack(d, ent, tick)
  local p, radius2 = ent.position, ALERT_RADIUS * ALERT_RADIUS
  local covered = false
  for _, r in pairs(d.radars) do
    local radar = r.entity
    if active_radar(r) and radar.surface_index == ent.surface_index and radar.force == ent.force then
      local q = radar.position
      if (p.x - q.x)^2 + (p.y - q.y)^2 <= radius2 then
        covered = true
        if (r.until_tick or -1) >= tick then return true, true end
      end
    end
  end
  return false, covered
end

local function interlock(d, mech, node, tick)
  local ent, mode = node.entity, node.interlock or "manual"
  local open = false
  if mode == "air" and polluted(ent.surface) then
    local value = ent.surface.get_pollution(ent.position)
    open = value >= TRIP_AT or (node.interlock_open == true and value > RESET_AT)
  elseif mode == "alarm" then
    open, node.radar_covered = under_attack(d, ent, tick)
  end
  if open ~= (node.interlock_open == true) then
    node.interlock_open = open
    mech.dirty = true
  end
end

-- Re-evaluate new controls immediately. Re-applying an identical mode must
-- preserve the previous side of the 15/5 hysteresis window.
function M.on_controls_changed(entity)
  if entity.name ~= "er-clutch" then return end
  local mech = bus.storage.get().mechanical
  local node = mech.nodes[entity.unit_number]
  if node then interlock(state(), mech, node, game.tick) end
end
M.on_rotated = M.on_controls_changed

function M.update(tick)
  local d = state()
  local mech = bus.storage.get().mechanical
  for _, rec in pairs(d.towers) do
    if rec.entity.valid then scrub(rec) end
  end
  if tick % 60 ~= 0 or d.last_tick == tick then return end
  d.last_tick = tick
  dust(d, mech)
  for _, r in pairs(d.radars) do sweep(d, r, tick) end
  for unit, ent in pairs(d.clutches) do
    local node = mech.nodes[unit]
    if ent.valid and node and (node.interlock or node.interlock_open) then
      interlock(d, mech, node, tick)
    end
  end
end

function M.on_gui_action(unit, action, player)
  local d, mech = state(), bus.storage.get().mechanical
  local radar, node = d.radars[unit], mech.nodes[unit]
  if radar and action == "watch" then
    radar.watch = not radar.watch
    return true
  end
  if node and d.clutches[unit] then
    if action == "interlock" then
      node.interlock = NEXT_MODE[node.interlock or "manual"] or "manual"
      node.interlock_open = false
      interlock(d, mech, node, game.tick)
      mech.dirty = true
      bus.modules.mechanical.update(game.tick, 0)
      return true
    end
    return bus.modules.mechanical.on_gui_action(unit, action, player)
  end
  return false
end

function M.on_script_trigger_effect(event)
  if event.effect_id ~= "er-pulse-ring" then return end
  local pos = event.target_position or event.source_position
  local surface = game.surfaces[event.surface_index]
  if not (surface and pos) then return end
  local waves = state().pulses
  for i, radius in ipairs({9, 3}) do
    local obj = rendering.draw_circle{
      surface = surface, target = pos, color = i == 1 and {0.18,0.88,1,0.92} or {0.76,0.48,1,0.92},
      width = i == 1 and 4 or 8, radius = 0.1, filled = false, time_to_live = 28
    }
    waves[#waves + 1] = { object = obj, tick = event.tick, radius = radius }
  end
end

function M.on_tick(tick)
  local waves = state().pulses
  for i = #waves, 1, -1 do
    local w = waves[i]
    local age = tick - w.tick
    if not w.object.valid or age >= 27 then
      table.remove(waves, i)
    else
      local f = 1 - (1 - age / 27)^3
      w.object.radius = math.max(0.1, w.radius * f)
      w.object.width = math.max(0.5, (1 - age / 27) * 6)
    end
  end
end

local function pollution_metric(T, ent)
  return {
    label = T("pollution", "Chunk pollution"),
    value = polluted(ent.surface) and string.format("%.1f", ent.surface.get_pollution(ent.position))
      or T("off", "Off")
  }
end

function M.get_inspector_data(unit, localised)
  local d = state()
  local rec = bus.storage.get().entities[unit]
  if not rec or not rec.entity.valid then return nil end
  local e = rec.entity
  local T = inspect.translator(localised, "er-defense")
  if d.clutches[unit] then
    local info = bus.modules.mechanical.get_inspector_data(unit, localised)
    local node = bus.storage.get().mechanical.nodes[unit]
    if not (info and node) then return nil end
    local mode = node.interlock or "manual"
    local label = mode == "air" and T("mode-air", "Air quality")
      or mode == "alarm" and T("mode-alarm", "Raid reserve") or T("mode-manual", "Off")
    info.metrics[#info.metrics+1] = { label = T("lock", "Interlock"), value = label }
    if mode == "air" then
      info.metrics[#info.metrics+1] = pollution_metric(T, e)
      info.bottlenecks = { T("air-hint", "Open at 15 pollution and reconnect at 5. Keep the scrubber upstream.") }
    elseif mode == "alarm" then
      info.bottlenecks = { node.radar_covered
        and T("alarm-hint", "Shed this branch until 12 s after the last radar contact.")
        or T("no-radar", "Place a powered radar within 64 tiles. This branch stays connected without a signal.") }
    end
    if node.interlock_open then
      info.status_level, info.status_text = "warn", T("cut", "Load shed by interlock")
    end
    info.actions = info.actions or {}
    info.actions[#info.actions+1] = { id = "interlock",
      caption = T("change", "Interlock: %s", label) }
    return info
  end
  local metrics = {}
  local status, level, tips, actions = nil, "ok", nil, nil
  local radar, tower = d.radars[unit], d.towers[unit]
  if radar then
    local online = active_radar(radar)
    if not online then
      status, level = T("offline", "Radar offline"), "error"
    elseif radar.count > 0 then
      status, level = T("nearby", "%s hostiles within 64 tiles", radar.count), "error"
    elseif (radar.until_tick or -1) >= game.tick then
      status, level = T("hold", "All clear in %s s", math.ceil((radar.until_tick - game.tick) / 60)), "warn"
    else
      status = T("clear", "No hostiles within 64 tiles")
    end
    metrics[1] = pollution_metric(T, e)
    local enemy = game.forces.enemy
    if enemy then
      metrics[2] = { label = T("evolution", "Evolution"),
        value = string.format("%.1f%%", enemy.get_evolution_factor(e.surface) * 100) }
    end
    actions = { { id = "watch", caption = radar.watch and T("mute", "Mute alerts") or T("watch", "Enable raid alerts") } }
    tips = { T("radar-hint", "Nearby clutches in raid reserve mode automatically shed load on contact.") }
  elseif tower and scrubbing(e) then
    if not polluted(e.surface) then
      status, level = T("disabled", "This surface has no industrial pollution"), "warn"
    elseif tower.paused then
      status = T("clean", "Clean air · standing by")
    elseif e.status == defines.entity_status.working then
      status = T("wash", "Scrubbing exhaust")
    elseif e.energy <= 0 then
      status, level = T("power", "Supply 150 kW"), "error"
    else
      status, level = T("feed", "Waiting for stone and water"), "warn"
    end
    metrics = {
      pollution_metric(T, e),
      { label = T("capacity", "Capacity"), value = T("rate", "%s/min", string.format("%.1f", 12 * e.crafting_speed)) },
      { label = T("captured", "Removed here"), value = string.format("%.1f", tower.total) }
    }
    tips = { T("wash-hint", "One stone and 100 water remove 2 pollution here. Aim a blower at the tower to speed it up.") }
  elseif e.name == "er-steam-turret" then
    local steam = e.get_fluid_count("steam")
    if e.disabled_by_control_behavior then status, level = T("blocked", "Circuit disabled"), "warn"
    elseif steam < 1.8 then status, level = T("dry", "No steam"), "error"
    elseif e.shooting_target and e.shooting_target.valid then status = T("firing", "Suppressing targets")
    else status = T("ready", "Steam ready") end
    metrics = {
      { label = T("steam", "Steam"), value = string.format("%.0f", steam) },
      { label = T("arc", "Fire arc"), value = T("arc-value", "4–19 tiles · 120°") },
      { label = T("slow", "Slow"), value = "40% · 1.25 s" }
    }
    tips = { T("jet-hint", "Feed steam through either rear port. Cover the blind spot with a gun turret.") }
  else
    return nil
  end
  return { title = {"entity-name." .. e.name}, domain = "defense", metrics = metrics,
    status_text = status, status_level = level, actions = actions, bottlenecks = tips }
end

function M.get_selection_overlay(entity)
  local pos = entity.position
  if entity.name == "radar" then
    return {{ type = "circle", target = pos, radius = ALERT_RADIUS,
      color = {0.4,0.85,1,0.65}, width = 2, filled = false }}
  elseif entity.name == "er-cooling-tower" and scrubbing(entity) then
    local x, y = math.floor(pos.x/32)*32, math.floor(pos.y/32)*32
    return {{ type = "rectangle", left_top = {x,y}, right_bottom = {x+32,y+32},
      color = {0.45,0.95,0.7,0.65}, width = 3, filled = false }}
  end
end

return M
