-- Index only buildings used by an engineering system, including existing
-- furnaces and radars when the mod is first enabled in a populated factory.
local gfx = require("prototypes.sounds_and_sprites")
local controls = require("scripts.util.controls")
local tracked = {
  ["stone-furnace"]=true, ["steel-furnace"]=true, radar=true, lab=true, biolab=true, ["er-steam-turret"]=true,
  ["er-port"]=true, ["er-airport"]=true, ["er-cargo-aircraft"]=true,
  ["er-cargo-ship"]=true, ["er-cargo-barge"]=true, ["er-tanker-barge"]=true
}
local MOBILE_TYPES = {
  car = true,
  locomotive = true,
  ["cargo-wagon"] = true,
  ["fluid-wagon"] = true
}
for name in pairs(gfx.ENTITY_SPECS) do tracked[name] = true end
local names = {}
for name in pairs(tracked) do
  if prototypes.entity[name] then names[#names + 1] = name end
end
table.sort(names)

return function(bus, dispatch)
  local grid = bus.grid

  local function register(entity, event)
    if not (entity and entity.valid) then return end
    if event and bus.modules.transport and bus.modules.transport.guard_rail_build(entity, event) then
      return
    end
    if not (tracked[entity.name] and entity.unit_number) then return end
    local er, unit = bus.storage.get(), entity.unit_number
    if er.entities[unit] then return end
    local is_mobile = MOBILE_TYPES[entity.type] == true
    er.entities[unit] = {
      entity = entity, name = entity.name, surface_index = entity.surface_index,
      position = entity.position, direction = entity.direction,
      bounds = (not is_mobile) and grid.register_entity(entity) or nil,
      registration = script.register_on_object_destroyed(entity)
    }
    dispatch("on_built", entity)
    if event then
      controls.restore(er, entity, event)
      if entity.name == "er-clutch" then bus.modules.defense.on_controls_changed(entity) end
      if entity.name == "er-airport" and bus.modules.transport then
        bus.modules.transport.on_airport_updated(er.transport and er.transport.airports and er.transport.airports[unit])
      end
    end
  end

  local function remove(unit)
    local er = bus.storage.get()
    local rec = er.entities[unit]
    if not rec then return end
    if rec.bounds then
      grid.unregister_entity(unit, rec.surface_index, rec.bounds)
    end
    er.entities[unit] = nil
    dispatch("on_removed", rec.entity, unit)
  end

  local function moved(event)
    local entity = event.entity
    if not (entity and entity.valid and entity.unit_number) then return end
    local unit = entity.unit_number
    local rec = bus.storage.get().entities[unit]
    if not rec then return end
    local is_mobile = MOBILE_TYPES[entity.type] == true
    if rec.bounds then
      grid.unregister_entity(unit, rec.surface_index, rec.bounds)
    end
    rec.direction, rec.surface_index, rec.position = entity.direction, entity.surface_index, entity.position
    rec.bounds = (not is_mobile) and grid.register_entity(entity) or nil
    dispatch("on_rotated", entity, event.previous_direction)
  end

  local E = defines.events
  script.on_event({E.on_built_entity, E.on_robot_built_entity, E.script_raised_built,
                   E.script_raised_revive, E.on_entity_cloned}, function(event)
    register(event.destination or event.entity, event)
  end)
  script.on_event({E.on_player_mined_entity, E.on_robot_mined_entity, E.on_entity_died,
                   E.script_raised_destroy}, function(event)
    local entity = event.entity
    if entity and entity.valid and entity.unit_number then remove(entity.unit_number) end
  end)
  script.on_event(E.on_object_destroyed, function(event)
    local rec = bus.storage.get().entities[event.useful_id]
    if rec and rec.registration == event.registration_number then remove(event.useful_id) end
  end)
  script.on_event({E.on_player_rotated_entity, E.on_player_flipped_entity, E.script_raised_teleported}, moved)
  script.on_event(E.on_player_setup_blueprint, controls.save)
  -- Pasting over an existing structure does not emit a build event. Ghosts
  -- retain their own tags until revival, which goes through register() above.
  script.on_event(E.on_blueprint_settings_pasted, function(event)
    local entity = event.entity
    if not (entity and entity.valid and entity.type ~= "entity-ghost" and entity.unit_number) then return end
    local er = bus.storage.get()
    local rec = er.entities[entity.unit_number]
    if not rec then return end
    if event.player_index then
      local player = game.get_player(event.player_index)
      if not player or player.force ~= entity.force then return end
    end
    controls.restore(er, entity, event)
    if rec.direction ~= entity.direction or event.mirrored then
      moved(event)
    else
      dispatch("on_controls_changed", entity)
    end
  end)
  script.on_event(E.on_entity_settings_pasted, function(event)
    local er = bus.storage.get()
    if event.destination.valid and event.source.valid and event.source.force == event.destination.force then
      controls.apply(er, event.destination, controls.read(er, event.source))
      dispatch("on_settings_pasted", event)
      dispatch("on_controls_changed", event.destination)
    end
  end)
  script.on_event(E.on_surface_deleted, function(event)
    bus.storage.get().grid[event.surface_index] = nil
  end)

  -- Repair legacy saves without changing in-progress machines or their controls.
  return function()
    local er = bus.storage.get()
    for id, rec in pairs(er.entities) do
      if not rec.entity.valid or not tracked[rec.name] then
        remove(id)
      elseif not rec.registration then
        rec.registration = script.register_on_object_destroyed(rec.entity)
      end
    end
    for _, surface in pairs(game.surfaces) do
      for _, entity in pairs(surface.find_entities_filtered{name=names}) do register(entity) end
    end
  end
end
