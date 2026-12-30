-- Engineering Revolution: Master Runtime Entry Point & Event Dispatcher
-- Automatically loads all Wave 2 domain runtime modules and routes Factorio lifecycle events.

local er_storage = require("scripts.util.storage")
local grid = require("scripts.util.grid")

local function safe_require(modname)
  local ok, res = pcall(require, modname)
  if ok then
    return res
  end
  local err = tostring(res)
  if err:find("no file", 1, true) or err:find("not found", 1, true) or err:find("module '" .. modname .. "' not found", 1, true) then
    return nil
  end
  error("Error loading runtime module " .. modname .. ": " .. err)
end

-- Ordered domain modules (deterministic update order!)
local MODULE_NAMES = {
  "pneumatic",
  "thermal",
  "power",
  "mechanical",
  "metallurgy",
  "chemistry",
  "cryogenics",
  "electromagnetism",
  "optics",
  "highenergy",
  "endgame",
  "milestones",
  "gui"
}

local modules = {}
local module_list = {}

for _, name in ipairs(MODULE_NAMES) do
  local mod = safe_require("scripts." .. name)
  if mod then
    modules[name] = mod
    module_list[#module_list + 1] = { name = name, mod = mod }
  end
end

-- Inject cross-module registry so systems can call documented peer APIs without circular require loops
local runtime_bus = {
  modules = modules,
  storage = er_storage,
  grid = grid
}

for _, entry in ipairs(module_list) do
  if entry.mod.bind then
    entry.mod.bind(runtime_bus)
  end
end

-- ============================================================================
-- Unified Entity Registration & Event Dispatch
-- ============================================================================

local function register_entity(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local er = er_storage.ensure()
  local unit = entity.unit_number
  local bounds = grid.register_entity(entity)
  er.entities[unit] = {
    entity = entity,
    name = entity.name,
    surface_index = entity.surface_index,
    position = { x = entity.position.x, y = entity.position.y },
    direction = entity.direction,
    bounds = bounds
  }
  for _, entry in ipairs(module_list) do
    if entry.mod.on_built then
      entry.mod.on_built(entity)
    end
  end
end

local function unregister_entity(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local er = er_storage.ensure()
  local unit = entity.unit_number
  local rec = er.entities[unit]
  for _, entry in ipairs(module_list) do
    if entry.mod.on_removed then
      entry.mod.on_removed(entity, unit)
    end
  end
  if rec then
    grid.unregister_entity(unit, rec.surface_index, rec.bounds)
    er.entities[unit] = nil
  end
end

local function on_entity_rotated(event)
  local entity = event.entity
  if not (entity and entity.valid and entity.unit_number) then return end
  local er = er_storage.ensure()
  local rec = er.entities[entity.unit_number]
  if rec then
    grid.unregister_entity(entity.unit_number, rec.surface_index, rec.bounds)
    rec.direction = entity.direction
    rec.bounds = grid.register_entity(entity)
  end
  for _, entry in ipairs(module_list) do
    if entry.mod.on_rotated then
      entry.mod.on_rotated(entity, event.previous_direction)
    end
  end
end

local function on_built_event(event)
  local entity = event.entity or event.destination
  register_entity(entity)
end

local function on_removed_event(event)
  unregister_entity(event.entity)
end

-- ============================================================================
-- Lifecycle Hooks
-- ============================================================================

script.on_init(function()
  er_storage.init()
  for _, entry in ipairs(module_list) do
    if entry.mod.on_init then
      entry.mod.on_init()
    end
  end
end)

script.on_configuration_changed(function(data)
  er_storage.migrate()
  for _, entry in ipairs(module_list) do
    if entry.mod.on_configuration_changed then
      entry.mod.on_configuration_changed(data)
    end
  end
end)

-- Entity creation / destruction / mutation events
script.on_event(defines.events.on_built_entity, on_built_event)
script.on_event(defines.events.on_robot_built_entity, on_built_event)
script.on_event(defines.events.script_raised_built, on_built_event)
script.on_event(defines.events.script_raised_revive, on_built_event)
script.on_event(defines.events.on_entity_cloned, on_built_event)

script.on_event(defines.events.on_player_mined_entity, on_removed_event)
script.on_event(defines.events.on_robot_mined_entity, on_removed_event)
script.on_event(defines.events.on_entity_died, on_removed_event)
script.on_event(defines.events.script_raised_destroy, on_removed_event)

script.on_event(defines.events.on_player_rotated_entity, on_entity_rotated)
script.on_event(defines.events.on_player_flipped_entity, on_entity_rotated)

script.on_event(defines.events.on_entity_settings_pasted, function(event)
  for _, entry in ipairs(module_list) do
    if entry.mod.on_settings_pasted then
      entry.mod.on_settings_pasted(event)
    end
  end
end)

-- UI & Player Selection Events
script.on_event(defines.events.on_selected_entity_changed, function(event)
  if modules.gui and modules.gui.on_selected_entity_changed then
    modules.gui.on_selected_entity_changed(event)
  end
end)

script.on_event(defines.events.on_gui_opened, function(event)
  if modules.gui and modules.gui.on_gui_opened then
    modules.gui.on_gui_opened(event)
  end
end)

script.on_event(defines.events.on_gui_closed, function(event)
  if modules.gui and modules.gui.on_gui_closed then
    modules.gui.on_gui_closed(event)
  end
end)

script.on_event(defines.events.on_gui_click, function(event)
  if modules.gui and modules.gui.on_gui_click then
    modules.gui.on_gui_click(event)
  end
end)

script.on_event(defines.events.on_gui_value_changed, function(event)
  if modules.gui and modules.gui.on_gui_value_changed then
    modules.gui.on_gui_value_changed(event)
  end
end)

script.on_event(defines.events.on_player_removed, function(event)
  if modules.gui and modules.gui.on_player_removed then
    modules.gui.on_player_removed(event)
  end
end)

-- Tick Dispatch
-- Fast cadence (every 15 ticks = 4 Hz by default; exact mechanical interval configurable)
script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  for _, entry in ipairs(module_list) do
    if entry.mod.on_tick then
      entry.mod.on_tick(tick)
    end
  end

  local mech_interval = settings.global["er-mechanical-update-interval"].value
  if mech_interval < 1 then mech_interval = 1 end

  if tick % mech_interval == 0 then
    if modules.pneumatic and modules.pneumatic.update then modules.pneumatic.update(tick, mech_interval) end
    if modules.power and modules.power.update_pre_mechanical then modules.power.update_pre_mechanical(tick, mech_interval) end
    if modules.mechanical and modules.mechanical.update then modules.mechanical.update(tick, mech_interval) end
    if modules.power and modules.power.update_post_mechanical then modules.power.update_post_mechanical(tick, mech_interval) end
  end

  if tick % 30 == 0 then
    if modules.thermal and modules.thermal.update then modules.thermal.update(tick, 30) end
    if modules.metallurgy and modules.metallurgy.update then modules.metallurgy.update(tick, 30) end
    if modules.chemistry and modules.chemistry.update then modules.chemistry.update(tick, 30) end
    if modules.cryogenics and modules.cryogenics.update then modules.cryogenics.update(tick, 30) end
    if modules.electromagnetism and modules.electromagnetism.update then modules.electromagnetism.update(tick, 30) end
    if modules.optics and modules.optics.update then modules.optics.update(tick, 30) end
    if modules.highenergy and modules.highenergy.update then modules.highenergy.update(tick, 30) end
  end

  if tick % 60 == 0 then
    if modules.endgame and modules.endgame.update then modules.endgame.update(tick, 60) end
    if modules.milestones and modules.milestones.update then modules.milestones.update(tick, 60) end
    if modules.gui and modules.gui.update then modules.gui.update(tick, 60) end
  end
end)

-- ============================================================================
-- Remote Interface for Scenarios, Tests & External Inspection
-- ============================================================================
remote.add_interface("engineering_revolution", {
  get_loaded_modules = function()
    local names = {}
    for _, entry in ipairs(module_list) do
      names[#names + 1] = entry.name
    end
    return names
  end,
  get_entity_info = function(unit_number)
    for _, entry in ipairs(module_list) do
      if entry.mod.get_inspector_data then
        local info = entry.mod.get_inspector_data(unit_number)
        if info then return info end
      end
    end
    return nil
  end,
  get_storage_summary = function()
    local er = er_storage.get()
    return {
      version = er.version,
      entity_count = table_size(er.entities),
      mech_networks = table_size(er.mechanical.networks),
      trials_completed = er.endgame.trials_completed
    }
  end,
  force_sync = function()
    local tick = game.tick
    if modules.pneumatic and modules.pneumatic.update then modules.pneumatic.update(tick, 15) end
    if modules.power and modules.power.update_pre_mechanical then modules.power.update_pre_mechanical(tick, 15) end
    if modules.mechanical and modules.mechanical.update then modules.mechanical.update(tick, 15) end
    if modules.power and modules.power.update_post_mechanical then modules.power.update_post_mechanical(tick, 15) end
    if modules.thermal and modules.thermal.update then modules.thermal.update(tick, 30) end
    if modules.metallurgy and modules.metallurgy.update then modules.metallurgy.update(tick, 30) end
    if modules.chemistry and modules.chemistry.update then modules.chemistry.update(tick, 30) end
    if modules.cryogenics and modules.cryogenics.update then modules.cryogenics.update(tick, 30) end
    if modules.electromagnetism and modules.electromagnetism.update then modules.electromagnetism.update(tick, 30) end
    if modules.optics and modules.optics.update then modules.optics.update(tick, 30) end
    if modules.highenergy and modules.highenergy.update then modules.highenergy.update(tick, 30) end
    if modules.endgame and modules.endgame.update then modules.endgame.update(tick, 60) end
  end,
  start_joint_trial = function(unit_number, tier)
    if modules.endgame and modules.endgame.start_trial then
      return modules.endgame.start_trial(unit_number, tier or 1)
    end
    return false
  end
})
