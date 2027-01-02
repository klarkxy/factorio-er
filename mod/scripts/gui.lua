-- Native entity details for ordinary inspection. The optional, per-player
-- diagnostics panel owns the operator controls, target pin and private overlays.
local native = require("scripts.ui.inspector_tooltip")
local energy = require("scripts.util.energy")
local panel = require("scripts.ui.panel")
local overlays = require("scripts.ui.panel_overlays")
local M = {}
local bus

local INSPECTOR_MODULE_ORDER = {
  "research", "defense", "megastructure_cores", -- active scrubbing, megacores and shared prototypes take precedence
  "thermal", "pneumatic", "power", "mechanical", "metallurgy", "chemistry",
  "cryogenics", "optics", "electromagnetism", "highenergy", "control_elements",
  "endgame", "terrain", "transport"
}

local HOVER_DELAY = 12
local PICK_DELAY = 24
local LEAVE_GRACE = 150

local function states()
  local ui = bus.storage.get().ui
  ui.players = ui.players or {}
  return ui.players
end

local function mode(player)
  local s = player and player.valid and player.mod_settings and player.mod_settings["er-inspector-mode"]
  return (s and s.value) or "native"
end

local function available(player, entity)
  return entity and entity.valid and entity.unit_number
    and entity.surface_index == player.surface_index and entity.force == player.force
end

local function query_inspector_data(unit_number, summary)
  if not bus.storage.get().entities[unit_number] then return end
  for _, name in ipairs(INSPECTOR_MODULE_ORDER) do
    local mod = bus.modules[name]
    if mod and mod.get_inspector_data then
      local info = mod.get_inspector_data(unit_number, true)
      if info then
        local qh = bus.modules.quality_hopper
        if not summary and qh and qh.enrich_inspector_info then
          info = qh.enrich_inspector_info(unit_number, info, true)
        end
        return info, name
      end
    end
  end
end

-- A laboratory's detailed report uses force-wide production statistics. Only
-- the shaft speed has a place on the machine's public tooltip.
local function summary_for(entity)
  local research = bus.modules.research
  if entity.type == "lab" and research then
    local metrics = {}
    if entity.name == "er-research-center" then
      metrics[1] = {
        label = { "er-drive.shaft-rpm" },
        value = energy.format_rpm(research.get_machine_rpm(entity.unit_number))
      }
    end
    return { domain = "research", metrics = metrics }
  end
  return query_inspector_data(entity.unit_number, true)
end

local function reset(index)
  local players = states()
  local ps = players[index]
  local player = game.get_player(index)
  native.release(bus.storage.get().ui, index, ps)
  if ps then overlays.clear(ps) end
  if player and player.valid then panel.remove(player) end
  players[index] = nil
end

local function state_for(player)
  local players = states()
  local ps = players[player.index]
  if ps and (ps.surface_index ~= player.surface_index or (ps.force_index and ps.force_index ~= player.force_index)) then
    reset(player.index)
    ps = nil
  end
  if not ps then
    ps = { surface_index = player.surface_index, overlays = {}, cursor_overlays = {} }
    players[player.index] = ps
  end
  ps.force_index = player.force_index
  ps.overlays = ps.overlays or {}
  ps.cursor_overlays = ps.cursor_overlays or {}
  return ps
end

local function cancel_pending(ps)
  ps.pending_unit, ps.pending_tick, ps.hide_tick = nil, nil, nil
end

local function hide(player, ps)
  overlays.clear_selection(ps)
  panel.remove(player)
  cancel_pending(ps)
  ps.active_entity, ps.active_unit, ps.pinned_unit, ps.opened_unit, ps.picking = nil, nil, nil, nil, nil
end

local function dismiss(player, ps)
  -- Don't let an open native window or a periodic hover refresh immediately
  -- recreate a closed panel. Never close the machine's own window here.
  ps.dismissed_unit = ps.active_unit
  hide(player, ps)
end

local function render(player, ps, info, owner)
  panel.show(player, ps, ps.active_entity, info, owner)
  overlays.sync(player, ps, ps.active_entity, bus.modules, INSPECTOR_MODULE_ORDER)
end

local function focus(player, ps, entity, source)
  if not available(player, entity) then return false end
  local unit = entity.unit_number
  if source == "hover" and unit == ps.dismissed_unit then return false end
  local info, owner = query_inspector_data(unit)
  if not info then return false end

  if ps.active_unit ~= unit then overlays.clear_selection(ps) end
  -- Pin on acquisition, never during refresh: unpinning must work even when
  -- this device still exposes actions and the pointer hasn't moved yet.
  local auto_pin = mode(player) == "hover" and info.actions and #info.actions > 0
  local pin = source == "pick" or ps.picking or ps.pinned_unit == unit or auto_pin
  ps.active_entity, ps.active_unit = entity, unit
  ps.opened_unit = source == "open" and unit or nil
  ps.pinned_unit = pin and unit or nil
  ps.dismissed_unit, ps.picking = nil, nil
  cancel_pending(ps)
  render(player, ps, info, owner)
  return true
end

local function refresh(player, ps)
  if not ps.active_unit then return end
  if available(player, ps.active_entity) and mode(player) ~= "off" then
    local info, owner = query_inspector_data(ps.active_unit)
    if info then
      render(player, ps, info, owner)
      return
    end
  end
  hide(player, ps)
end

local function follow_selection(player, ps)
  if not ps.picking then
    if ps.pinned_unit or ps.opened_unit then return end
    if mode(player) ~= "hover" then
      if ps.active_unit then hide(player, ps) end
      return
    end
  end
  local entity = player.selected
  local unit = available(player, entity) and entity.unit_number or nil
  if unit and unit == ps.active_unit then
    cancel_pending(ps)
    refresh(player, ps)
    return
  end

  -- A passive panel must still be reachable after leaving the entity. Crossing
  -- a row of machines en route to its pin button must not step through the row.
  if not ps.picking and ps.active_unit then
    ps.hide_tick = ps.hide_tick or game.tick + LEAVE_GRACE
  end
  if unit == ps.dismissed_unit and not ps.picking then unit = nil end
  if not unit then
    ps.pending_unit, ps.pending_tick = nil, nil
  elseif not ps.active_unit then
    focus(player, ps, entity, "hover")
  elseif ps.pending_unit ~= unit then
    ps.pending_unit = unit
    ps.pending_tick = game.tick + (ps.picking and PICK_DELAY or HOVER_DELAY)
  end
end

-- Hover belongs to the pointer, even if a different device is pinned or open.
-- Only the selected machine gets runtime fields. Never touch custom_status,
-- the native tooltip visibility switch, or any fields owned by another mod.
local function sync_selection(player, ps)
  local er = bus.storage.get()
  local selected = player.selected
  local setting = mode(player)
  local target = setting ~= "off" and available(player, selected)
    and er.entities[selected.unit_number] and selected or nil
  native.sync(er.ui, player.index, ps, player.game_view_settings.show_entity_tooltip and target or nil, summary_for)
  if not ps.active_unit then
    if setting == "native" and target and ps.dismissed_unit ~= target.unit_number then
      overlays.sync(player, ps, target, bus.modules, INSPECTOR_MODULE_ORDER)
    else
      overlays.clear_selection(ps)
    end
  end
end

local function inspect_current(player, ps)
  local setting = mode(player)
  if setting == "off" or setting == "native" then return end
  if player.opened_gui_type == defines.gui_type.entity then
    local entity = player.opened
    if available(player, entity) and entity.unit_number ~= ps.dismissed_unit
      and focus(player, ps, entity, "open") then return end
  end
  follow_selection(player, ps)
end

function M.bind(runtime_bus)
  bus = runtime_bus
  -- The standalone GUI regression binds a second copy as a level script.
  if script.mod_name == "engineering-revolution" and prototypes.custom_input["er-inspect-entity"] then
    script.on_event("er-inspect-entity", M.on_custom_input)
    script.on_event("er-open-passive", M.on_custom_input)
  end
end

function M.on_init()
  states()
end

function M.on_configuration_changed()
  local previous = states()
  local er = bus.storage.get()
  native.clear(er.ui)
  er.ui.players = {}
  for index, ps in pairs(previous) do
    local player = game.get_player(index)
    overlays.clear(ps)
    if player and player.valid then panel.remove(player) end
    if player and player.valid and player.connected then
      local fresh = state_for(player)
      if mode(player) ~= "off" then
        fresh.dismissed_unit = ps.dismissed_unit
        local rec = ps.pinned_unit and er.entities[ps.pinned_unit]
        if not (rec and focus(player, fresh, rec.entity, "pick")) then inspect_current(player, fresh) end
      end
      sync_selection(player, fresh)
      overlays.sync_cursor(player, fresh, bus)
    end
  end
end

function M.on_player_joined_game(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local ps = state_for(player)
  if not ps.active_unit then inspect_current(player, ps) end
  sync_selection(player, ps)
end

function M.on_player_removed(event)
  reset(event.player_index)
end

function M.on_player_left_game(event)
  reset(event.player_index)
end

function M.on_player_changed_surface(event)
  reset(event.player_index)
end

function M.on_player_cursor_stack_changed(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local ps = state_for(player)
  overlays.sync_cursor(player, ps, bus)
end

function M.on_runtime_mod_setting_changed(event)
  local key = event.setting
  if key ~= "er-inspector-mode" and key ~= "er-show-selection-overlays" and key ~= "er-overlay-range" then
    return
  end
  if not event.player_index then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local ps = state_for(player)
  if key == "er-inspector-mode" then
    hide(player, ps)
    ps.dismissed_unit = nil
    inspect_current(player, ps)
  else
    refresh(player, ps)
  end
  sync_selection(player, ps)
  overlays.sync_cursor(player, ps, bus)
end

function M.on_removed(_entity, unit_number)
  if not unit_number then return end
  for index, ps in pairs(states()) do
    if ps.native_unit == unit_number then
      native.release(bus.storage.get().ui, index, ps)
      if not ps.active_unit then overlays.clear_selection(ps) end
    end
    if ps.active_unit == unit_number then
      local player = game.get_player(index)
      if player and player.valid then hide(player, ps) else reset(index) end
    end
    if ps.pending_unit == unit_number then ps.pending_unit, ps.pending_tick = nil, nil end
    if ps.dismissed_unit == unit_number then ps.dismissed_unit = nil end
  end
end

local function refresh_viewers(unit)
  native.changed(bus.storage.get().ui, unit, summary_for)
  for index, ps in pairs(states()) do
    if ps.active_unit == unit then
      local player = game.get_player(index)
      if player and player.valid and player.connected then refresh(player, ps) else reset(index) end
    end
  end
end

function M.on_rotated(entity)
  if entity and entity.valid and entity.unit_number then refresh_viewers(entity.unit_number) end
end

M.on_controls_changed = M.on_rotated

function M.on_selected_entity_changed(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local ps = state_for(player)
  -- Manual details stay closed without a dismissal latch. On a fresh hover,
  -- restore normal port and range previews for the previously pinned device.
  if ps.dismissed_unit and mode(player) == "native" then ps.dismissed_unit = nil end
  follow_selection(player, ps)
  sync_selection(player, ps)
  overlays.sync_cursor(player, ps, bus)
end

function M.on_custom_input(event)
  if event.in_gui then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) or mode(player) == "off" then return end
  local entity = player.selected
  if not entity and event.input_name == "er-inspect-entity" then
    local current = states()[player.index]
    if current and current.active_unit then dismiss(player, current) end
    return
  end
  if not available(player, entity) then return end
  if event.input_name == "er-open-passive" then
    -- Never turn a build, blueprint, wire drag or native window click into a pin.
    if player.opened or player.cursor_ghost or (player.cursor_stack and player.cursor_stack.valid_for_read)
        or panel.can_open_gui(entity) then return end
  end
  local ps = state_for(player)
  if ps.pinned_unit == entity.unit_number then
    dismiss(player, ps)
  else
    focus(player, ps, entity, "pick")
  end
end

function M.on_gui_opened(event)
  if event.gui_type ~= defines.gui_type.entity then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local setting = mode(player)
  if setting == "off" or setting == "native" then return end
  -- Automatic details on opening a window are opt-in. Unrelated windows never
  -- steal a pin, and the ordinary inventory stays entirely native by default.
  focus(player, state_for(player), event.entity, "open")
end

function M.on_gui_closed(event)
  if event.gui_type ~= defines.gui_type.entity then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local ps = state_for(player)
  if not ps.opened_unit then return end
  if event.entity and event.entity.valid and event.entity.unit_number ~= ps.opened_unit then return end
  ps.opened_unit = nil
  follow_selection(player, ps)
  refresh(player, ps)
end

local function dispatch(player, ps, tags, value)
  -- Other players can switch recipes or remove a machine before a click
  -- arrives. Re-check ownership and the available actions on the live target.
  local info, owner = query_inspector_data(ps.active_unit)
  if info and owner == tags.module_name then
    for _, action in ipairs(info.actions or {}) do
      if action.id == tags.action_id and action.enabled ~= false then
        local mod = bus.modules[owner]
        if mod.on_gui_action then
          mod.on_gui_action(ps.active_unit, action.id, player, value)
        end
        break
      end
    end
  end
  refresh_viewers(tags.unit_number)
end

local function handle_control(event, slider)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local ps = states()[player.index]
  if not (ps and ps.active_unit) then return end
  local command, tags = panel.control(player, ps.active_unit, event.element)
  if not command then return end
  if not available(player, ps.active_entity) or mode(player) == "off" then
    hide(player, ps)
    return
  end
  if slider then
    if command == "action" and event.element.type == "slider" then
      dispatch(player, ps, tags, event.element.slider_value)
    end
    return
  end
  if command == "close" then
    dismiss(player, ps)
  elseif command == "configure" then
    if panel.can_open_gui(ps.active_entity) then
      if player.opened_gui_type == defines.gui_type.entity and player.opened == ps.active_entity then
        player.opened = nil
      else
        player.opened = ps.active_entity
      end
      refresh(player, ps)
    end
  elseif command == "action" then
    dispatch(player, ps, tags)
  else
    cancel_pending(ps)
    if command == "pin" then
      ps.picking = nil
      if ps.pinned_unit then ps.pinned_unit = nil else ps.pinned_unit = ps.active_unit end
    else
      ps.picking = not ps.picking
    end
    follow_selection(player, ps)
    refresh(player, ps)
  end
end

-- Scenario travel is an explicit request to inspect a new station, so it
-- supersedes a previous auto-pin. It cannot inspect another force or surface.
function M.focus_inspector(index, unit)
  local player = game.get_player(index)
  if not (player and player.valid) then return false end
  local ps = state_for(player)
  if not unit then
    ps.dismissed_unit = nil
    hide(player, ps)
    return true
  end
  local rec = bus.storage.get().entities[unit]
  if not player.connected or not rec or not available(player, rec.entity) or mode(player) == "off" then return false end
  return focus(player, ps, rec.entity, "pick")
end

function M.get_player_ui_state(index)
  local player = game.get_player(index)
  local ps = states()[index]
  if player and player.valid and ps then
    overlays.sync_cursor(player, ps, bus)
  end
  local show_tt = nil
  if player and player.valid and player.game_view_settings then
    show_tt = player.game_view_settings.show_entity_tooltip
  end
  return {
    has_state = ps ~= nil,
    active_unit = ps and ps.active_unit or nil,
    pinned_unit = ps and ps.pinned_unit or nil,
    native_unit = ps and ps.native_unit or nil,
    show_entity_tooltip = show_tt,
    selection_overlay_count = (ps and ps.overlays and #ps.overlays) or 0,
    cursor_overlay_count = (ps and ps.cursor_overlays and #ps.cursor_overlays) or 0
  }
end

function M.on_gui_click(event)
  handle_control(event, false)
end

function M.on_gui_value_changed(event)
  handle_control(event, true)
end

-- The existing dispatcher provides this short cadence for dwell and grace
-- timers. No polling of inspector data or drawings on ordinary mouse movement.
function M.on_tick(tick)
  if tick % 6 ~= 0 then return end
  for index, ps in pairs(states()) do
    if (ps.pending_tick and tick >= ps.pending_tick) or (ps.hide_tick and tick >= ps.hide_tick) then
      local player = game.get_player(index)
      if not (player and player.valid and player.connected) or ps.surface_index ~= player.surface_index then
        reset(index)
      else
        if ps.pending_tick and tick >= ps.pending_tick then
          local entity, expected = player.selected, ps.pending_unit
          ps.pending_unit, ps.pending_tick = nil, nil
          local setting = mode(player)
          if available(player, entity) and entity.unit_number == expected
            and (setting == "hover" or (ps.picking and setting ~= "off")) then
            focus(player, ps, entity, ps.picking and "pick" or "hover")
          end
        end
        if ps.hide_tick and tick >= ps.hide_tick and not ps.pending_tick then hide(player, ps) end
      end
    end
  end
end

function M.update()
  local players = states()
  for index in pairs(players) do
    local player = game.get_player(index)
    if not (player and player.valid and player.connected) then reset(index) end
  end
  for _, player in pairs(game.connected_players) do
    local ps = state_for(player)
    local setting = mode(player)
    if ps.active_unit then
      if (setting == "native" and not ps.pinned_unit and not ps.picking)
        or (ps.opened_unit and (player.opened_gui_type ~= defines.gui_type.entity
          or player.opened ~= ps.active_entity)) then
        ps.opened_unit = nil
        follow_selection(player, ps)
      end
      refresh(player, ps)
    elseif (setting == "hover" and player.selected) or player.opened_gui_type == defines.gui_type.entity then
      -- Covers newly eligible machines, e.g. a furnace receiving its first airflow.
      inspect_current(player, ps)
    end
    sync_selection(player, ps)
    overlays.sync_cursor(player, ps, bus)
  end
end

return M
