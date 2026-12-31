-- One consolidated left-side inspector per player (Issue #30 / #004).
-- Dynamically suppresses Factorio's native right-hand entity tooltip ONLY while
-- player.selected is an inspected Megastructures entity (restoring the player's
-- saved baseline immediately on vanilla entities, nil selection, mode="off",
-- surface change, disconnect, or configuration change).

local panel = require("scripts.ui.panel")
local overlays = require("scripts.ui.panel_overlays")
local M = {}
local bus

local INSPECTOR_MODULE_ORDER = {
  "research", "defense", -- active scrubbing and other shared prototypes take precedence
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
  return (s and s.value) or "hover"
end

local function available(player, entity)
  return entity and entity.valid and entity.unit_number
    and entity.surface_index == player.surface_index and entity.force == player.force
end

local function query_inspector_data(unit_number)
  for _, name in ipairs(INSPECTOR_MODULE_ORDER) do
    local mod = bus.modules[name]
    if mod and mod.get_inspector_data then
      local info = mod.get_inspector_data(unit_number, true)
      if info then
        local qh = bus.modules.quality_hopper
        if qh and qh.enrich_inspector_info then
          info = qh.enrich_inspector_info(unit_number, info, true)
        end
        return info, name
      end
    end
  end
end

local function restore_native_tooltip(player, ps)
  if not ps then return end
  if ps.tooltip_suppressed or ps.saved_native_tooltip ~= nil then
    if player and player.valid and player.game_view_settings and ps.saved_native_tooltip ~= nil then
      if player.game_view_settings.show_entity_tooltip ~= ps.saved_native_tooltip then
        player.game_view_settings.show_entity_tooltip = ps.saved_native_tooltip
      end
    end
    ps.tooltip_suppressed = false
    ps.saved_native_tooltip = nil
  end
end

local function sync_native_tooltip(player, ps)
  if not (player and player.valid and player.game_view_settings and ps) then return end
  if mode(player) == "off" then
    restore_native_tooltip(player, ps)
    return
  end
  local sel = player.selected
  local sel_unit = (available(player, sel) and query_inspector_data(sel.unit_number) ~= nil)
    and sel.unit_number or nil
  -- Only suppress the native right-hand tooltip when the left panel is actively
  -- inspecting (or mid-hover-dwell acquiring) `player.selected` itself. If the
  -- panel is pinned/opened on entity A or closed in `open` mode while hovering
  -- entity B, restore B's native tooltip so B is never left blank!
  local tracking_sel = sel_unit ~= nil and (ps.active_unit == sel_unit or ps.pending_unit == sel_unit)
  if tracking_sel then
    if ps.saved_native_tooltip == nil then
      ps.saved_native_tooltip = (player.game_view_settings.show_entity_tooltip ~= false)
    end
    ps.tooltip_suppressed = true
    if player.game_view_settings.show_entity_tooltip ~= false then
      player.game_view_settings.show_entity_tooltip = false
    end
  else
    restore_native_tooltip(player, ps)
  end
end

local function reset(index)
  local players = states()
  local ps = players[index]
  local player = game.get_player(index)
  restore_native_tooltip(player, ps)
  if ps then overlays.clear(ps) end
  if player and player.valid then panel.remove(player) end
  players[index] = nil
end

local function state_for(player)
  local players = states()
  local ps = players[player.index]
  if ps and ps.surface_index ~= player.surface_index then
    local saved = ps.saved_native_tooltip
    reset(player.index)
    ps = { surface_index = player.surface_index, overlays = {}, cursor_overlays = {}, saved_native_tooltip = saved }
    players[player.index] = ps
  end
  if not ps then
    ps = { surface_index = player.surface_index, overlays = {}, cursor_overlays = {} }
    players[player.index] = ps
  end
  ps.overlays = ps.overlays or {}
  ps.cursor_overlays = ps.cursor_overlays or {}
  return ps
end

local function cancel_pending(ps)
  ps.pending_unit, ps.pending_tick, ps.hide_tick = nil, nil, nil
end

local function hide(player, ps)
  if ps.overlays then
    for i = #ps.overlays, 1, -1 do
      if ps.overlays[i].valid then ps.overlays[i].destroy() end
      ps.overlays[i] = nil
    end
  end
  panel.remove(player)
  cancel_pending(ps)
  ps.active_entity, ps.active_unit, ps.pinned_unit, ps.opened_unit, ps.picking = nil, nil, nil, nil, nil
  sync_native_tooltip(player, ps)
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

  if ps.active_unit ~= unit and ps.overlays then
    for i = #ps.overlays, 1, -1 do
      if ps.overlays[i].valid then ps.overlays[i].destroy() end
      ps.overlays[i] = nil
    end
  end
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
  sync_native_tooltip(player, ps)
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

local function follow_selection_inner(player, ps)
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

local function follow_selection(player, ps)
  overlays.sync_cursor(player, ps, bus)
  follow_selection_inner(player, ps)
  sync_native_tooltip(player, ps)
end

local function inspect_current(player, ps)
  overlays.sync_cursor(player, ps, bus)
  if mode(player) == "off" then
    restore_native_tooltip(player, ps)
    return
  end
  if player.opened_gui_type == defines.gui_type.entity then
    local entity = player.opened
    if available(player, entity) and entity.unit_number ~= ps.dismissed_unit
      and focus(player, ps, entity, "open") then return end
  end
  follow_selection(player, ps)
end

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  states()
end

function M.on_configuration_changed()
  local previous = states()
  bus.storage.get().ui.players = {}
  for index, ps in pairs(previous) do
    local player = game.get_player(index)
    local pinned = ps.pinned_unit
    local saved_tt = ps.saved_native_tooltip
    local rec = pinned and bus.storage.get().entities[pinned]
    restore_native_tooltip(player, ps)
    overlays.clear(ps)
    if player and player.valid then panel.remove(player) end
    if player and player.valid and player.connected then
      local fresh = state_for(player)
      fresh.saved_native_tooltip = saved_tt
      if mode(player) ~= "off" then
        fresh.dismissed_unit = ps.dismissed_unit
        if not (rec and focus(player, fresh, rec.entity, "pick")) then
          inspect_current(player, fresh)
        else
          sync_native_tooltip(player, fresh)
        end
      end
    end
  end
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
    if mode(player) == "off" then
      restore_native_tooltip(player, ps)
      overlays.clear_cursor(ps)
    else
      inspect_current(player, ps)
    end
  else
    overlays.sync_cursor(player, ps, bus)
    refresh(player, ps)
  end
end

function M.on_removed(_entity, unit_number)
  if not unit_number then return end
  for index, ps in pairs(states()) do
    -- The entity may still be valid until the removal event returns. Only reset
    -- or resync players who were actually inspecting or pending on `unit_number`.
    if ps.active_unit == unit_number then
      reset(index)
    else
      local was_pending = (ps.pending_unit == unit_number)
      if was_pending then
        ps.pending_unit, ps.pending_tick = nil, nil
      end
      if ps.dismissed_unit == unit_number then
        ps.dismissed_unit = nil
      end
      if was_pending then
        local player = game.get_player(index)
        if player and player.valid then
          restore_native_tooltip(player, ps)
        end
      end
    end
  end
end

local function refresh_viewers(unit)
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
  if mode(player) == "off" then
    restore_native_tooltip(player, ps)
    return
  end
  follow_selection(player, ps)
end

function M.on_gui_opened(event)
  if event.gui_type ~= defines.gui_type.entity then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) or mode(player) == "off" then return end
  -- Opening an actual inspectable device is deliberate. Inventory, research
  -- and unrelated mod windows must never steal or release an existing pin.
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
  -- Re-check ownership and the live action list. Another player can start a
  -- trial, switch recipes or remove a machine while a click is in transit.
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
    -- Moving to the close button generally clears the native selection. Keep
    -- the dismissal across nil selections, refreshes and the native GUI close.
    ps.dismissed_unit = ps.active_unit
    hide(player, ps)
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
  if not unit then reset(index) return true end
  local rec = bus.storage.get().entities[unit]
  if not rec or not available(player, rec.entity) or mode(player) == "off" then return false end
  local prev = states()[index]
  local saved_tt = prev and prev.saved_native_tooltip
  reset(index)
  local fresh = state_for(player)
  fresh.saved_native_tooltip = saved_tt
  local ok = focus(player, fresh, rec.entity, "pick") == true
  sync_native_tooltip(player, fresh)
  return ok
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
    saved_native_tooltip = ps and ps.saved_native_tooltip,
    tooltip_suppressed = ps and ps.tooltip_suppressed == true or false,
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
          if available(player, entity) and entity.unit_number == expected and mode(player) ~= "off" then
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
    sync_native_tooltip(player, ps)
    overlays.sync_cursor(player, ps, bus)
    if ps.active_unit then
      if ps.opened_unit and (player.opened_gui_type ~= defines.gui_type.entity
          or player.opened ~= ps.active_entity) then
        ps.opened_unit = nil
        follow_selection(player, ps)
      end
      refresh(player, ps)
    elseif player.selected or player.opened_gui_type == defines.gui_type.entity then
      -- Covers newly eligible machines, e.g. a furnace receiving its first airflow.
      inspect_current(player, ps)
    end
  end
end

return M
