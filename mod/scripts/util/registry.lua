-- Index buildings used by engineering systems, including dynamically added er-*
-- prototypes, native furnaces/radars/labs, and spatial obstacle notifications for open airflow.
local gfx = require("prototypes.sounds_and_sprites")
local controls = require("scripts.util.controls")
local protection = require("scripts.util.protection")
local NON_TRACKED_TYPES = {
  ["resource"] = true,
  ["projectile"] = true,
  ["sticker"] = true,
  ["explosion"] = true,
  ["corpse"] = true,
  ["character-corpse"] = true,
  ["smoke-with-trigger"] = true,
  ["particle-source"] = true,
  ["item-entity"] = true,
  ["stream"] = true,
  ["beam"] = true,
  ["straight-rail"] = true,
  ["half-diagonal-rail"] = true,
  ["curved-rail-a"] = true,
  ["curved-rail-b"] = true,
  ["legacy-straight-rail"] = true,
  ["legacy-curved-rail"] = true
}

local MOBILE_TYPES = {
  car = true,
  locomotive = true,
  ["cargo-wagon"] = true,
  ["fluid-wagon"] = true
}

local tracked = {
  ["stone-furnace"] = true,
  ["steel-furnace"] = true,
  ["radar"] = true,
  ["lab"] = true,
  ["biolab"] = true,
  ["flamethrower-turret"] = true,
  ["er-steam-turret"] = true,
  ["er-rock-embankment"] = true,
  ["er-port"] = true,
  ["er-airport"] = true,
  ["er-cargo-aircraft"] = true,
  ["er-cargo-ship"] = true,
  ["er-cargo-barge"] = true,
  ["er-tanker-barge"] = true
}
for name in pairs(gfx.ENTITY_SPECS) do tracked[name] = true end
for name in pairs(gfx.TECH_PROD_SPECS or {}) do tracked[name] = true end
for name in pairs(gfx.MECH_V2_SPECS or {}) do tracked[name] = true end
for name in pairs(gfx.MAT_BYPROD_SPECS or {}) do tracked[name] = true end
for name in pairs(gfx.DEFENSE_SPECS or {}) do tracked[name] = true end
for name in pairs(gfx.AEROSPACE_SPECS or {}) do tracked[name] = true end
for name in pairs(gfx.NUCLEAR_SPECS or {}) do tracked[name] = true end
for name in pairs(gfx.MEGACORE_SPECS or {}) do tracked[name] = true end
for name, proto in pairs(prototypes.entity) do
  if name:sub(1, 3) == "er-"
    and name ~= "er-heavy-artillery-power"
    and name ~= "er-mass-driver-power"
    and not name:match("^er%-quality%-hopper")
    and not NON_TRACKED_TYPES[proto.type]
  then
    tracked[name] = true
  end
end
local names = {}
for name in pairs(tracked) do
  if prototypes.entity[name] then names[#names + 1] = name end
end
table.sort(names)

return function(bus, dispatch)
  local grid = bus.grid

  local function notify_spatial(entity)
    local pneu = bus.modules and bus.modules.pneumatic
    if pneu and pneu.on_spatial_entity_changed and entity and entity.valid then
      pneu.on_spatial_entity_changed(entity)
    end
  end

  local function register(entity, event)
    if not (entity and entity.valid) then return end
    if event and bus.modules.transport and bus.modules.transport.guard_rail_build(entity, event) then
      return
    end
    if entity.unit_number and entity.grid and bus.modules.equipment then
      bus.modules.equipment.register_vehicle(entity)
    end
    if not (tracked[entity.name] and entity.unit_number) then
      notify_spatial(entity)
      if event then dispatch("on_world_entity_changed", entity) end
      return
    end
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
    notify_spatial(entity)
    if event then
      controls.restore(er, entity, event)
      if entity.name == "er-clutch" then bus.modules.defense.on_controls_changed(entity) end
      if entity.name == "er-gearbox" and bus.modules.mechanical.on_controls_changed then
        bus.modules.mechanical.on_controls_changed(entity)
      end
      if bus.modules.optics and bus.modules.optics.on_controls_changed then
        bus.modules.optics.on_controls_changed(entity)
      end
      if entity.name == "er-airport" and bus.modules.transport then
        bus.modules.transport.on_airport_updated(er.transport and er.transport.airports and er.transport.airports[unit])
      end
      if bus.modules.control_elements and bus.modules.control_elements.CONTROL_ENTITIES[entity.name] then
        bus.modules.control_elements.on_controls_changed(entity)
      end
      if bus.modules.megastructure_cores and bus.modules.megastructure_cores.on_controls_changed then
        bus.modules.megastructure_cores.on_controls_changed(entity)
      end
    end
  end

  local function remove(unit, event)
    local er = bus.storage.get()
    local rec = er.entities[unit]
    if not rec then return end
    if rec.bounds then
      local pneu = bus.modules and bus.modules.pneumatic
      if pneu and pneu.on_bounds_changed then
        pneu.on_bounds_changed(rec.surface_index, rec.bounds)
      end
      local opt = bus.modules and bus.modules.optics
      if opt and opt.on_bounds_changed then
        opt.on_bounds_changed(rec.surface_index, rec.bounds)
      end
      grid.unregister_entity(unit, rec.surface_index, rec.bounds)
    end
    er.entities[unit] = nil
    protection.remove_unit(unit)
    dispatch("on_removed", rec.entity, unit, rec.surface_index, rec.bounds, event)
  end

  local function moved(event)
    local entity = event.entity
    if not (entity and entity.valid) then return end
    if bus.modules.transport and bus.modules.transport.guard_rail_build(entity, event) then
      if not entity.valid and entity.unit_number and bus.storage.get().entities[entity.unit_number] then
        remove(entity.unit_number)
      end
      return
    end
    if not entity.unit_number then
      notify_spatial(entity)
      dispatch("on_world_entity_changed", entity)
      return
    end
    local unit = entity.unit_number
    local rec = bus.storage.get().entities[unit]
    if not rec then
      notify_spatial(entity)
      dispatch("on_world_entity_changed", entity)
      return
    end
    local is_mobile = MOBILE_TYPES[entity.type] == true
    if rec.bounds then
      local pneu = bus.modules and bus.modules.pneumatic
      if pneu and pneu.on_bounds_changed then
        pneu.on_bounds_changed(rec.surface_index, rec.bounds)
      end
      local opt = bus.modules and bus.modules.optics
      if opt and opt.on_bounds_changed then
        opt.on_bounds_changed(rec.surface_index, rec.bounds)
      end
      grid.unregister_entity(unit, rec.surface_index, rec.bounds)
    end
    rec.direction, rec.surface_index, rec.position = entity.direction, entity.surface_index, entity.position
    rec.bounds = (not is_mobile) and grid.register_entity(entity) or nil
    if event.name == defines.events.on_player_flipped_entity then
      dispatch("on_flipped", entity, event.horizontal)
    end
    dispatch("on_rotated", entity, event.previous_direction)
    notify_spatial(entity)
  end

  local E = defines.events
  script.on_event({E.on_built_entity, E.on_robot_built_entity, E.script_raised_built,
                   E.script_raised_revive, E.on_entity_cloned}, function(event)
    register(event.destination or event.entity, event)
  end)
  script.on_event({E.on_player_mined_entity, E.on_robot_mined_entity, E.on_entity_died,
                   E.script_raised_destroy}, function(event)
    local entity = event.entity
    if entity and entity.valid then
      if entity.unit_number and bus.modules.equipment then
        bus.modules.equipment.unregister_vehicle(entity.unit_number)
      end
      if entity.unit_number and bus.storage.get().entities[entity.unit_number] then
        remove(entity.unit_number, event)
      else
        notify_spatial(entity)
        dispatch("on_world_entity_changed", entity)
      end
    end
  end)
  script.on_event(E.on_object_destroyed, function(event)
    if bus.modules.equipment then
      bus.modules.equipment.on_object_destroyed(event.registration_number, event.useful_id)
    end
    local rec = bus.storage.get().entities[event.useful_id]
    if rec and rec.registration == event.registration_number then
      remove(event.useful_id)
    else
      dispatch("on_untracked_destroyed", event)
    end
    local pneu = bus.modules and bus.modules.pneumatic
    if pneu and pneu.on_watched_object_destroyed then
      pneu.on_watched_object_destroyed(event)
    end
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
    if event.mirrored then
      dispatch("on_flipped", entity, true)
    end
    if rec.direction ~= entity.direction or event.mirrored then
      moved(event)
    end
    if entity and entity.valid then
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
    local er = bus.storage.get()
    er.grid[event.surface_index] = nil
    if er.pneumatic and er.pneumatic.watched_tiles then
      er.pneumatic.watched_tiles[event.surface_index] = nil
    end
    if er.optics and er.optics.watched_tiles then
      er.optics.watched_tiles[event.surface_index] = nil
    end
  end)

  -- Reconcile the registry after initialization, configuration changes or
  -- an explicit rescan. Keep live records and their operator settings intact.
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
      if bus.modules.equipment then
        for _, veh in pairs(surface.find_entities_filtered{type={"car", "locomotive", "spider-vehicle"}}) do
          if veh.valid and veh.grid then bus.modules.equipment.register_vehicle(veh) end
        end
      end
    end
  end
end
