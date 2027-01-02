-- Deterministic dispatch. Domains are bound before any world is loaded.
local campaign = require("scripts.campaign")
local er_storage = require("scripts.util.storage")
local grid = require("scripts.util.grid")
local fmods = require("scripts.util.facility_modules")
local protection = require("scripts.util.protection")

local MODULE_NAMES = {
  "quality_hopper", "defense", "pneumatic", "thermal", "power", "mechanical", "metallurgy",
  "chemistry", "cryogenics", "electromagnetism", "optics", "highenergy",
  "megastructure_cores", "control_elements", "endgame", "terrain", "transport", "milestones",
  "commissions", "equipment", "research", "motion", "gui"
}

local modules, module_list = {}, {}
for _, name in ipairs(MODULE_NAMES) do
  local mod = require("scripts." .. name)
  modules[name] = mod
  module_list[#module_list + 1] = { name = name, mod = mod }
end

local function dispatch(method, ...)
  for _, entry in ipairs(module_list) do
    local fn = entry.mod[method]
    if fn then fn(...) end
  end
end

local runtime_bus = {
  modules = modules,
  module_list = module_list,
  storage = er_storage,
  grid = grid,
  protection = protection
}
modules.protection = protection
dispatch("bind", runtime_bus)
local rescan = require("scripts.util.registry")(runtime_bus, dispatch)

script.on_init(function()
  er_storage.init()
  dispatch("on_init")
  campaign.on_init()
  rescan()
end)

script.on_configuration_changed(function(data)
  er_storage.ensure()
  campaign.on_configuration_changed(data)
  dispatch("on_configuration_changed", data)
  rescan()
end)

script.on_event(defines.events.on_player_created, function(event)
  campaign.restore_crash_debits(event.player_index)
  dispatch("on_player_created", event)
end)

for _, method in ipairs({
  "on_selected_entity_changed", "on_gui_opened", "on_gui_closed", "on_gui_click",
  "on_gui_value_changed", "on_gui_text_changed", "on_gui_selection_state_changed",
  "on_gui_checked_state_changed", "on_gui_elem_changed", "on_gui_switch_state_changed",
  "on_player_joined_game", "on_player_removed",
  "on_player_changed_surface", "on_player_left_game", "on_runtime_mod_setting_changed",
  "on_script_trigger_effect", "on_forces_merged", "on_player_cursor_stack_changed",
  "on_pre_build", "on_rocket_launched"
}) do
  script.on_event(defines.events[method], function(event) dispatch(method, event) end)
end

for _, input_name in ipairs({
  "er-optics-input-rotate", "er-optics-input-reverse-rotate",
  "er-optics-input-flip-h", "er-optics-input-flip-v",
  "er-optics-input-pipette", "er-optics-input-build", "er-optics-input-build-ghost"
}) do
  if prototypes.custom_input and prototypes.custom_input[input_name] then
    script.on_event(input_name, function(event)
      if modules.optics and modules.optics.on_custom_input then
        modules.optics.on_custom_input(event)
      end
    end)
  end
end

if prototypes.custom_input["er-use-cliff-explosives"] then
  script.on_event("er-use-cliff-explosives", function(event)
    modules.terrain.on_use_cliff_explosives(event)
  end)
end

-- C++-filtered physical damage hook for Cryo Turret `er-brittle-frost` armor-shatter synergy (#34)
script.on_event(
  defines.events.on_entity_damaged,
  function(event)
    modules.defense.on_physical_entity_damaged(event)
  end,
  { { filter = "damage-type", type = "physical" } }
)

-- Sample the power grid before allocating shaft power. Settle slower processes
-- after the corresponding shaft state and update the UI last.
local function mechanical_step(tick, interval)
  if modules.quality_hopper and modules.quality_hopper.update_starved then
    modules.quality_hopper.update_starved(tick)
  end
  modules.pneumatic.update(tick, interval)
  modules.power.update_pre_mechanical(tick, interval)
  modules.mechanical.update(tick, interval)
  modules.power.update_post_mechanical(tick, interval)
end

-- Sample every process twice per second, spread across the interval. Keep
-- heat close to the shaft boundary. Cooling precedes magnets, optics and beamlines.
-- A forced sync still visits the same ordered list exactly once.
local processes = {
  {2, modules.thermal}, {3, modules.metallurgy}, {6, modules.chemistry},
  {9, modules.cryogenics}, {12, modules.electromagnetism}, {15, modules.control_elements},
  {18, modules.optics}, {21, modules.highenergy}, {22, modules.megastructure_cores},
  {23, modules.endgame}, {25, modules.motion}, {27, modules.transport},
  {29, modules.control_elements}
}
local scheduled = {}
for _, entry in ipairs(processes) do scheduled[entry[1]] = entry[2].update end

local function process_step(tick)
  local seen = {}
  for _, entry in ipairs(processes) do
    local m = entry[2]
    if not seen[m] then
      seen[m] = true
      m.update(tick, 30)
    end
  end
end

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  dispatch("on_tick", tick)
  local offset = tick % 30
  if offset == 0 then modules.defense.update(tick) end
  local interval = settings.global["er-mechanical-update-interval"].value
  if tick % interval == 0 then mechanical_step(tick, interval) end
  local update = scheduled[offset]
  if update then update(tick, 30) end
  if tick % 60 == 0 then
    modules.milestones.update(tick, 60)
    modules.commissions.update(tick, 60)
    modules.equipment.update(tick, 60)
    modules.gui.update(tick, 60)
  end
end)

-- Remote Interface for Scenarios, Tests & External Inspection
-- ============================================================================
remote.add_interface("engineering_revolution", {
  focus_inspector = modules.gui.focus_inspector,
  open_guide = modules.milestones.open_guide,
  get_loaded_modules = function()
    local names = {}
    for _, entry in ipairs(module_list) do
      names[#names + 1] = entry.name
    end
    return names
  end,
  get_entity_info = function(unit_number)
    local info = nil
    if modules.research and modules.research.get_inspector_data then
      info = modules.research.get_inspector_data(unit_number)
    end
    if not info and modules.megastructure_cores and modules.megastructure_cores.get_inspector_data then
      info = modules.megastructure_cores.get_inspector_data(unit_number)
    end
    if not info then
      for _, entry in ipairs(module_list) do
        if entry.mod.get_inspector_data then
          info = entry.mod.get_inspector_data(unit_number)
          if info then break end
        end
      end
    end
    if info and modules.quality_hopper and modules.quality_hopper.enrich_inspector_info then
      info = modules.quality_hopper.enrich_inspector_info(unit_number, info, false)
    end
    return info
  end,
  get_storage_summary = function()
    local er = er_storage.get()
    local pforce = er.endgame and er.endgame.launches_by_force and er.endgame.launches_by_force.player or nil
    return {
      entity_count = table_size(er.entities),
      mech_networks = table_size(er.mechanical.networks),
      rockets_launched = er.endgame.rockets_launched or 0,
      ground_victory = (pforce and pforce.victory == true) or false
    }
  end,
  get_aerospace_state = function(unit_or_force)
    if modules.endgame and modules.endgame.get_aerospace_state then
      return modules.endgame.get_aerospace_state(unit_or_force)
    end
    return nil
  end,
  get_megacore_state = function(unit_number)
    if modules.megastructure_cores and modules.megastructure_cores.get_megacore_state then
      return modules.megastructure_cores.get_megacore_state(unit_number)
    end
    return nil
  end,
  megacore_action = function(unit_number, action_id, value)
    if modules.megastructure_cores and modules.megastructure_cores.on_gui_action then
      return modules.megastructure_cores.on_gui_action(unit_number, action_id, nil, value)
    end
    return false
  end,
  set_megacore_channel = function(unit_number, channel)
    if modules.megastructure_cores and modules.megastructure_cores.set_channel then
      return modules.megastructure_cores.set_channel(unit_number, channel)
    end
    return nil
  end,
  force_sync = function()
    local tick = game.tick
    mechanical_step(tick, settings.global["er-mechanical-update-interval"].value)
    process_step(tick)
    modules.defense.update(tick)
    if modules.endgame and modules.endgame.update then modules.endgame.update(tick, 60) end
  end,
  sync_optics = function()
    modules.optics.update(game.tick, 30)
  end,
  optics_action = function(unit_number, action_id)
    if modules.optics and modules.optics.on_gui_action then
      modules.optics.on_gui_action(unit_number, action_id)
      return true
    end
    return false
  end,
  get_received_beam = function(unit_number)
    if modules.optics and modules.optics.get_received_beam then
      return modules.optics.get_received_beam(unit_number)
    end
    return 0, 1.0, 0, 15.0
  end,
  trace_optics_preview = function(surface_index, pos, dir, kind)
    if modules.optics and modules.optics.trace_preview then
      local surf = game.surfaces[surface_index or 1]
      local segs, hazards = modules.optics.trace_preview(surf, pos, dir, kind)
      local h_units = {}
      for i = 1, #(hazards or {}) do
        local e = hazards[i]
        if e and e.valid then
          h_units[#h_units + 1] = { unit_number = e.unit_number, name = e.name, position = e.position }
        end
      end
      return { segment_count = #(segs or {}), segments = segs, hazards = h_units }
    end
    return nil
  end,
  set_optics_cursor_state = function(player_index, pos, dir)
    if modules.optics and modules.optics.set_player_cursor_state then
      return modules.optics.set_player_cursor_state(player_index, pos, dir)
    end
    return false
  end,
  get_optics_diagnostics = function(unit_number)
    if modules.optics and modules.optics.get_diagnostics then
      return modules.optics.get_diagnostics(unit_number)
    end
    return nil
  end,
  equip_starter_loadout = modules.equipment.equip_starter_loadout,
  get_opening_loadout_spec = campaign.get_opening_loadout_spec,
  get_equipment_carrier_state = modules.equipment.get_carrier_state,
  set_mechanical_control = function(unit_number, opts)
    return modules.mechanical.set_control(unit_number, opts)
  end,
  get_mechanical_debug = function(unit_number)
    return modules.mechanical.get_debug_snapshot(unit_number)
  end,
  get_motion_debug = function(unit_number)
    return modules.motion.get_debug_snapshot(unit_number)
  end,
  get_airflow_at = function(surface_index, tx, ty)
    return modules.pneumatic.get_airflow_at(surface_index, tx, ty)
  end,
  get_airflow_at_entity = function(entity)
    return modules.pneumatic.get_airflow_at_entity(entity)
  end,
  get_wind_coupling_boost = function(entity)
    return modules.pneumatic.get_wind_coupling_boost(entity)
  end,
  simulate_wind_coupling = function(emitter, receivers)
    return modules.pneumatic.simulate_wind_coupling(emitter, receivers)
  end,
  get_temp_tier = function(temp_c)
    return modules.thermal.get_temp_tier(temp_c)
  end,
  excavate_canal = function(surface, position, opts)
    return modules.terrain.excavate_tile(surface, position, opts)
  end,
  blast_terrain = function(surface, position, opts)
    return modules.terrain.blast_at(surface, position, opts)
  end,
  get_aircraft_schedule = function(unit_number)
    return modules.transport.get_aircraft_schedule(unit_number)
  end,
  set_aircraft_schedule = function(unit_number, schedule_table)
    return modules.transport.set_aircraft_schedule(unit_number, schedule_table)
  end,
  get_aircraft_state = function(unit_number)
    return modules.transport.get_aircraft_state(unit_number)
  end,
  get_airport_config = function(unit_number)
    return modules.transport.get_airport_config(unit_number)
  end,
  set_airport_config = function(unit_number, cfg)
    return modules.transport.set_airport_config(unit_number, cfg)
  end,
  sync_control_elements = function()
    modules.control_elements.update(game.tick, 15)
    return true
  end,
  get_control_element_state = function(unit_number)
    return modules.control_elements.get_state(unit_number)
  end,
  set_control_element_config = function(unit_number, cfg)
    return modules.control_elements.set_config(unit_number, cfg)
  end,
  control_element_action = function(unit_number, action_id)
    return modules.control_elements.on_gui_action(unit_number, action_id)
  end,
  get_player_ui_state = function(player_index)
    if modules.gui and modules.gui.get_player_ui_state then
      return modules.gui.get_player_ui_state(player_index)
    end
    return nil
  end,
  set_player_inspector_mode = function(player_index, mode)
    local p = game.get_player(player_index)
    if p and p.valid then
      p.mod_settings["er-inspector-mode"] = { value = mode }
      return true
    end
    return false
  end,
  get_protection_state = function(unit_number)
    return protection.get_snapshot(unit_number)
  end,
  step_protection_unit = function(unit_number, opts)
    local rec = er_storage.get().entities[unit_number]
    if rec and rec.entity and rec.entity.valid then
      protection.step_unit(rec.entity, opts or {})
      return protection.get_snapshot(unit_number)
    end
    return nil
  end,
  rescan = function()
    rescan()
    return true
  end,
  get_hopper_state = function(unit_number)
    return modules.quality_hopper and modules.quality_hopper.get_hopper_state(unit_number) or nil
  end,
  get_hopper_count = function()
    return modules.quality_hopper and modules.quality_hopper.get_hopper_count() or 0
  end,
  install_facility_module = function(unit_number, module_name, count, quality_name)
    local rec = er_storage.get().entities[unit_number]
    if not (rec and rec.entity and rec.entity.valid) then return 0 end
    return fmods.install_module(rec.entity, module_name, count, quality_name)
  end,
  eject_facility_modules = function(unit_number)
    local rec = er_storage.get().entities[unit_number]
    local surf = rec and rec.surface_index and game.surfaces[rec.surface_index] or nil
    local b = rec and rec.bounds or nil
    local pos = (rec and rec.position)
      or (b and b.x1 and { x = (b.x1 + b.x2 + 1) * 0.5, y = (b.y1 + b.y2 + 1) * 0.5 })
      or nil
    return fmods.eject_modules(rec and rec.entity or nil, unit_number, nil, surf, pos)
  end,
  get_facility_modules = function(unit_number)
    local rec = er_storage.get().entities[unit_number]
    if not (rec and rec.entity and rec.entity.valid) then return nil end
    return fmods.get_effects(rec.entity, unit_number)
  end
})
