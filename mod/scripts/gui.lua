-- Engineering Revolution: Contextual Inspector GUI & Live Selection Overlays
-- Renders a compact left-corner engineering inspector when a player selects or opens
-- any ER entity (or airflow-boosted vanilla furnace), routes interactive actions
-- (Clutch, Power Splitter, Reflux Bias, Ground Joint-Run Trial), and draws clean
-- per-player LuaRendering range/path/network overlays.

local gfx = require("prototypes.sounds_and_sprites")

local M = {}
local bus = nil

local FRAME_NAME = "er_inspector_frame"
local CLOSE_BTN_NAME = "er_inspector_close"
local MAX_OVERLAY_PRIMITIVES = 180

local INSPECTOR_MODULE_ORDER = {
  "thermal",
  "pneumatic",
  "power",
  "mechanical",
  "metallurgy",
  "chemistry",
  "cryogenics",
  "optics",
  "electromagnetism",
  "highenergy",
  "endgame"
}

local STATUS_BADGE = {
  ok    = { symbol = "● ", color = { r = 0.30, g = 0.92, b = 0.45 } },
  warn  = { symbol = "▲ ", color = { r = 1.00, g = 0.80, b = 0.25 } },
  error = { symbol = "■ ", color = { r = 1.00, g = 0.36, b = 0.36 } }
}

local function get_ui()
  local er = bus.storage.get()
  local ui = er.ui
  if type(ui.players) ~= "table" then
    ui.players = {}
  end
  return ui
end

local function ensure_player_state(ui, player_index)
  local ps = ui.players[player_index]
  if not ps then
    ps = {
      selected_unit = nil,
      opened_unit = nil,
      pinned_unit = nil,
      dismissed_unit = nil,
      active_unit = nil,
      overlays = {}
    }
    ui.players[player_index] = ps
  end
  if type(ps.overlays) ~= "table" then
    ps.overlays = {}
  end
  return ps
end

-- ============================================================================
-- LuaRendering Selection Overlays (Leak-Free Per-Player Lifecycle)
-- ============================================================================

local function clear_player_overlays(ps)
  if not ps or type(ps.overlays) ~= "table" then return end
  for i = 1, #ps.overlays do
    local obj = ps.overlays[i]
    if obj and obj.valid then
      obj.destroy()
    end
  end
  ps.overlays = {}
end

local function extract_xy(pt)
  if not pt then return nil, nil end
  local x = pt.x or pt[1]
  local y = pt.y or pt[2]
  return x, y
end

local function within_range(origin, pt, max_r2)
  local x, y = extract_xy(pt)
  if not (x and y) then return false end
  local dx = x - origin.x
  local dy = y - origin.y
  return (dx * dx + dy * dy) <= max_r2
end

local function get_user_overlay_prefs(player)
  local ok, pset = pcall(settings.get_player_settings, player)
  if not (ok and pset) then
    return true, 32
  end
  local show_s = pset["er-show-selection-overlays"]
  local range_s = pset["er-overlay-range"]
  local show = (show_s == nil) and true or (show_s.value == true)
  local range = (range_s and tonumber(range_s.value)) or 32
  return show, math.max(8, math.min(96, range))
end

local function refresh_player_overlays(player, ps, entity)
  clear_player_overlays(ps)
  if not (player and player.valid and entity and entity.valid) then
    return
  end

  local show_overlays, max_range = get_user_overlay_prefs(player)
  if not show_overlays then
    return
  end

  local max_r2 = (max_range + 4) * (max_range + 4)
  local origin = entity.position
  local surface = entity.surface
  local players_arg = { player }
  local drawn = 0

  for i = 1, #INSPECTOR_MODULE_ORDER do
    local mod_name = INSPECTOR_MODULE_ORDER[i]
    local mod = bus.modules[mod_name]
    if mod and mod.get_selection_overlay then
      local list = mod.get_selection_overlay(entity)
      if type(list) == "table" then
        for j = 1, #list do
          if drawn >= MAX_OVERLAY_PRIMITIVES then break end
          local prim = list[j]
          if type(prim) == "table" and prim.color then
            local ptype = prim.type
            if ptype == "line" and prim.from and prim.to then
              if within_range(origin, prim.from, max_r2) or within_range(origin, prim.to, max_r2) then
                ps.overlays[#ps.overlays + 1] = rendering.draw_line({
                  color = prim.color,
                  width = prim.width or 2,
                  from = prim.from,
                  to = prim.to,
                  surface = surface,
                  players = players_arg,
                  draw_on_ground = prim.draw_on_ground == true
                })
                drawn = drawn + 1
              end
            elseif ptype == "rectangle" and prim.left_top and prim.right_bottom then
              if within_range(origin, prim.left_top, max_r2) or within_range(origin, prim.right_bottom, max_r2) then
                ps.overlays[#ps.overlays + 1] = rendering.draw_rectangle({
                  color = prim.color,
                  width = prim.width or 2,
                  filled = prim.filled == true,
                  left_top = prim.left_top,
                  right_bottom = prim.right_bottom,
                  surface = surface,
                  players = players_arg,
                  draw_on_ground = prim.draw_on_ground ~= false
                })
                drawn = drawn + 1
              end
            elseif ptype == "circle" and prim.target and prim.radius then
              if within_range(origin, prim.target, max_r2) then
                ps.overlays[#ps.overlays + 1] = rendering.draw_circle({
                  color = prim.color,
                  radius = prim.radius,
                  width = prim.width or 2,
                  filled = prim.filled == true,
                  target = prim.target,
                  surface = surface,
                  players = players_arg,
                  draw_on_ground = prim.draw_on_ground ~= false
                })
                drawn = drawn + 1
              end
            end
          end
        end
      end
    end
  end
end

-- ============================================================================
-- Inspector Data Resolution & GUI Frame Rendering
-- ============================================================================

local function query_inspector_data(unit_number)
  if not unit_number then return nil, nil end
  for i = 1, #INSPECTOR_MODULE_ORDER do
    local mod_name = INSPECTOR_MODULE_ORDER[i]
    local mod = bus.modules[mod_name]
    if mod and mod.get_inspector_data then
      local info = mod.get_inspector_data(unit_number)
      if info then
        return info, mod_name
      end
    end
  end
  return nil, nil
end

local function resolve_entity_by_unit(player, unit_number)
  if not unit_number then return nil end
  local er = bus.storage.get()
  local rec = er.entities[unit_number]
  if rec and rec.entity and rec.entity.valid then
    return rec.entity
  end
  if player and player.valid then
    local sel = player.selected
    if sel and sel.valid and sel.unit_number == unit_number then
      return sel
    end
    if player.opened_gui_type == defines.gui_type.entity then
      local op = player.opened
      if op and op.valid and op.unit_number == unit_number then
        return op
      end
    end
  end
  return nil
end

local function destroy_inspector_frame(player)
  if not (player and player.valid) then return end
  local left = player.gui.left
  if left[FRAME_NAME] and left[FRAME_NAME].valid then
    left[FRAME_NAME].destroy()
  end
end

local function domain_rgb_rich(domain)
  local c = gfx.DOMAIN_COLORS[domain] or gfx.DOMAIN_COLORS.mechanical
  local r = math.floor((c.r or 0.85) * 255 + 0.5)
  local g = math.floor((c.g or 0.72) * 255 + 0.5)
  local b = math.floor((c.b or 0.36) * 255 + 0.5)
  return string.format("%d,%d,%d", r, g, b), c
end

local function render_inspector_frame(player, ps, unit_number, info, owner_mod_name)
  destroy_inspector_frame(player)
  if not (player and player.valid and info) then return end

  local dom = info.domain or "mechanical"
  local rgb_str, dom_color = domain_rgb_rich(dom)

  local frame = player.gui.left.add({
    type = "frame",
    name = FRAME_NAME,
    direction = "vertical"
  })
  frame.style.maximal_width = 340
  frame.style.minimal_width = 270
  frame.style.padding = 6

  -- Header row: colored domain dot + entity title + domain badge + close button
  local header = frame.add({
    type = "flow",
    direction = "horizontal"
  })
  header.style.vertical_align = "center"
  header.style.horizontally_stretchable = true

  local dot = header.add({
    type = "label",
    caption = "[color=" .. rgb_str .. "]◆[/color]"
  })
  dot.style.font = "default-bold"

  local title_lbl = header.add({
    type = "label",
    caption = info.title or { "er-gui.inspector-title" }
  })
  title_lbl.style.font = "default-large-bold"
  title_lbl.style.font_color = { r = 0.98, g = 0.95, b = 0.86 }

  local spacer = header.add({
    type = "empty-widget"
  })
  spacer.style.horizontally_stretchable = true
  spacer.style.minimal_width = 8

  local dom_lbl = header.add({
    type = "label",
    caption = { "er-gui.domain-" .. dom }
  })
  dom_lbl.style.font = "default-small-semibold"
  dom_lbl.style.font_color = { r = dom_color.r, g = dom_color.g, b = dom_color.b }

  local close_btn = header.add({
    type = "sprite-button",
    name = CLOSE_BTN_NAME,
    sprite = "utility/close",
    style = "frame_action_button",
    tooltip = { "er-gui.close-tooltip" }
  })
  close_btn.style.size = 20

  -- Inner body panel
  local body = frame.add({
    type = "frame",
    style = "inside_shallow_frame_with_padding",
    direction = "vertical"
  })
  body.style.horizontally_stretchable = true
  body.style.padding = 8

  -- Status badge row
  local badge = STATUS_BADGE[info.status_level or "ok"] or STATUS_BADGE.ok
  local status_flow = body.add({
    type = "flow",
    direction = "horizontal"
  })
  status_flow.style.vertical_align = "center"

  local badge_lbl = status_flow.add({
    type = "label",
    caption = badge.symbol
  })
  badge_lbl.style.font = "default-bold"
  badge_lbl.style.font_color = badge.color

  local status_lbl = status_flow.add({
    type = "label",
    caption = info.status_text or { "er-gui.status-idle" }
  })
  status_lbl.style.font = "default-semibold"
  status_lbl.style.font_color = badge.color
  status_lbl.style.single_line = false
  status_lbl.style.maximal_width = 285

  -- Live Metrics Table
  if type(info.metrics) == "table" and #info.metrics > 0 then
    local sep1 = body.add({ type = "line", direction = "horizontal" })
    sep1.style.top_margin = 4
    sep1.style.bottom_margin = 4

    local tbl = body.add({
      type = "table",
      column_count = 2
    })
    tbl.style.horizontally_stretchable = true
    tbl.style.horizontal_spacing = 10
    tbl.style.vertical_spacing = 2

    for i = 1, #info.metrics do
      local m = info.metrics[i]
      if m then
        local kl = tbl.add({
          type = "label",
          caption = m.label or ""
        })
        kl.style.font = "default-semibold"
        kl.style.font_color = { r = 0.76, g = 0.80, b = 0.86 }

        local vl = tbl.add({
          type = "label",
          caption = m.value or ""
        })
        vl.style.font = "default"
        vl.style.font_color = { r = 1.0, g = 1.0, b = 1.0 }
        vl.style.single_line = false
        vl.style.maximal_width = 185
      end
    end
  end

  -- Bottlenecks & Engineering Diagnostics
  if type(info.bottlenecks) == "table" and #info.bottlenecks > 0 then
    local sep2 = body.add({ type = "line", direction = "horizontal" })
    sep2.style.top_margin = 6
    sep2.style.bottom_margin = 4

    local b_hdr = body.add({
      type = "label",
      caption = { "er-gui.section-bottlenecks" }
    })
    b_hdr.style.font = "default-small-bold"
    b_hdr.style.font_color = { r = 1.0, g = 0.82, b = 0.36 }

    for i = 1, #info.bottlenecks do
      local tip = info.bottlenecks[i]
      if tip then
        local bl = body.add({
          type = "label",
          caption = (type(tip) == "string") and ("• " .. tip) or tip
        })
        bl.style.font = "default-small"
        bl.style.font_color = { r = 0.96, g = 0.88, b = 0.68 }
        bl.style.single_line = false
        bl.style.maximal_width = 300
      end
    end
  end

  -- Interactive Controls (Clutch, Power Splitter, Reflux Bias, Ground Joint-Run Trial)
  if type(info.actions) == "table" and #info.actions > 0 then
    local sep3 = body.add({ type = "line", direction = "horizontal" })
    sep3.style.top_margin = 6
    sep3.style.bottom_margin = 4

    local act_flow = body.add({
      type = "flow",
      direction = "vertical"
    })
    act_flow.style.vertical_spacing = 4

    for i = 1, #info.actions do
      local act = info.actions[i]
      if act and act.id then
        local btn = act_flow.add({
          type = "button",
          caption = act.caption or act.id,
          tags = {
            er_gui_action = true,
            action_id = act.id,
            unit_number = unit_number,
            module_name = owner_mod_name or ""
          }
        })
        btn.style.horizontally_stretchable = true
        btn.style.height = 28
      end
    end
  end

  ps.active_unit = unit_number
end

local function has_interactive_actions(info)
  return info and type(info.actions) == "table" and #info.actions > 0
end

local function sync_player_view(player, refresh_overlay)
  if not (player and player.valid) then return end
  local ui = get_ui()
  local ps = ensure_player_state(ui, player.index)

  -- Validate existing pinned interactive entity (must remain valid on player's current surface)
  local valid_pin_ent = nil
  local valid_pin_info = nil
  local valid_pin_mod = nil
  if ps.pinned_unit then
    local pin_ent = resolve_entity_by_unit(player, ps.pinned_unit)
    if pin_ent and pin_ent.valid and pin_ent.surface_index == player.surface_index then
      local pin_info, pin_mod = query_inspector_data(ps.pinned_unit)
      if pin_info then
        valid_pin_ent = pin_ent
        valid_pin_info = pin_info
        valid_pin_mod = pin_mod
      else
        ps.pinned_unit = nil
      end
    else
      ps.pinned_unit = nil
    end
  end

  -- Priority: 1. Opened ER entity -> 2. Hovered interactive ER entity -> 3. Active pinned entity -> 4. Hovered non-interactive ER entity
  local target_unit = nil
  local target_info = nil
  local target_mod = nil

  if ps.opened_unit then
    local op_ent = resolve_entity_by_unit(player, ps.opened_unit)
    if op_ent and op_ent.valid and op_ent.surface_index == player.surface_index then
      local op_info, op_mod = query_inspector_data(ps.opened_unit)
      if op_info then
        target_unit = ps.opened_unit
        target_info = op_info
        target_mod = op_mod
      end
    else
      ps.opened_unit = nil
    end
  end

  if not target_unit then
    local sel = player.selected
    if sel and sel.valid and sel.unit_number then
      ps.selected_unit = sel.unit_number
      local sel_info, sel_mod = query_inspector_data(sel.unit_number)
      if sel_info then
        if has_interactive_actions(sel_info) then
          -- Hovering an interactive ER entity replaces any prior pin (unless just dismissed)
          if ps.dismissed_unit ~= sel.unit_number then
            ps.pinned_unit = sel.unit_number
            valid_pin_ent = sel
            valid_pin_info = sel_info
            valid_pin_mod = sel_mod
            target_unit = sel.unit_number
            target_info = sel_info
            target_mod = sel_mod
          end
        elseif not valid_pin_ent then
          -- Hovering a non-interactive ER entity (e.g. er-shaft) NEVER replaces an active pinned panel!
          if ps.dismissed_unit ~= sel.unit_number then
            target_unit = sel.unit_number
            target_info = sel_info
            target_mod = sel_mod
          end
        end
      end
    else
      ps.selected_unit = nil
      ps.dismissed_unit = nil
    end
  end

  if not target_unit and valid_pin_ent then
    target_unit = ps.pinned_unit
    target_info = valid_pin_info
    target_mod = valid_pin_mod
  end

  -- Overlays always match the displayed target entity (falling back to hovered ER entity if none)
  if refresh_overlay then
    local overlay_ent = resolve_entity_by_unit(player, target_unit)
    if not (overlay_ent and overlay_ent.valid)
      and player.selected and player.selected.valid
      and query_inspector_data(player.selected.unit_number) then
      overlay_ent = player.selected
    end
    if overlay_ent and overlay_ent.valid then
      refresh_player_overlays(player, ps, overlay_ent)
    else
      clear_player_overlays(ps)
    end
  end

  if not target_unit or not target_info then
    ps.active_unit = nil
    destroy_inspector_frame(player)
    return
  end

  render_inspector_frame(player, ps, target_unit, target_info, target_mod)
end

-- ============================================================================
-- Standard Module Lifecycle & GUI Event Handlers
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

local function prune_invalid_players(ui)
  if not (ui and type(ui.players) == "table") then return end
  for p_idx, ps in pairs(ui.players) do
    local p = game.get_player(p_idx)
    if not (p and p.valid) then
      clear_player_overlays(ps)
      ui.players[p_idx] = nil
    end
  end
end

local function can_player_control_unit(player, unit_number)
  if not (player and player.valid and unit_number) then return false end
  local ent = resolve_entity_by_unit(player, unit_number)
  if not (ent and ent.valid) then return false end
  return ent.force == player.force
end

function M.on_init()
  get_ui()
end

function M.on_configuration_changed(_data)
  local ui = get_ui()
  prune_invalid_players(ui)
  for _, player in pairs(game.players) do
    local ps = ensure_player_state(ui, player.index)
    clear_player_overlays(ps)
    destroy_inspector_frame(player)
  end
end

function M.on_player_removed(event)
  if not (event and event.player_index) then return end
  local ui = get_ui()
  local ps = ui.players[event.player_index]
  if ps then
    clear_player_overlays(ps)
    ui.players[event.player_index] = nil
  end
end

function M.on_removed(_entity, unit_number)
  if not unit_number then return end
  local ui = get_ui()
  for p_idx, ps in pairs(ui.players) do
    if ps.active_unit == unit_number or ps.pinned_unit == unit_number or ps.selected_unit == unit_number or ps.opened_unit == unit_number then
      if ps.pinned_unit == unit_number then ps.pinned_unit = nil end
      if ps.opened_unit == unit_number then ps.opened_unit = nil end
      if ps.selected_unit == unit_number then ps.selected_unit = nil end
      local player = game.get_player(p_idx)
      if player and player.valid then
        sync_player_view(player, true)
      else
        clear_player_overlays(ps)
      end
    end
  end
end

function M.on_rotated(entity, _prev_direction)
  if not (entity and entity.valid and entity.unit_number) then return end
  local unit = entity.unit_number
  local ui = get_ui()
  for p_idx, ps in pairs(ui.players) do
    if ps.active_unit == unit or ps.pinned_unit == unit or ps.selected_unit == unit or ps.opened_unit == unit then
      local player = game.get_player(p_idx)
      if player and player.valid then
        sync_player_view(player, true)
      end
    end
  end
end

function M.on_selected_entity_changed(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local ui = get_ui()
  local ps = ensure_player_state(ui, player.index)
  local sel = player.selected
  if not (sel and sel.valid and sel.unit_number == ps.dismissed_unit) then
    ps.dismissed_unit = nil
  end
  sync_player_view(player, true)
end

function M.on_gui_opened(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end

  local ui = get_ui()
  local ps = ensure_player_state(ui, player.index)
  local had_pin = (ps.pinned_unit ~= nil)
  ps.pinned_unit = nil

  if event.gui_type == defines.gui_type.entity then
    local entity = event.entity
    if entity and entity.valid and entity.unit_number then
      local info = query_inspector_data(entity.unit_number)
      if info then
        ps.opened_unit = entity.unit_number
        ps.dismissed_unit = nil
        sync_player_view(player, true)
        return
      end
    end
  end

  if had_pin then
    sync_player_view(player, true)
  end
end

function M.on_gui_closed(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local ui = get_ui()
  local ps = ensure_player_state(ui, player.index)
  if ps.opened_unit then
    ps.opened_unit = nil
    sync_player_view(player, true)
  end
end

function M.on_gui_click(event)
  local el = event.element
  if not (el and el.valid) then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end

  if el.name == CLOSE_BTN_NAME then
    local ui = get_ui()
    local ps = ensure_player_state(ui, player.index)
    ps.dismissed_unit = ps.active_unit
    ps.pinned_unit = nil
    ps.opened_unit = nil
    ps.active_unit = nil
    clear_player_overlays(ps)
    destroy_inspector_frame(player)
    return
  end

  local tags = el.tags
  if type(tags) == "table" and tags.er_gui_action then
    local unit = tags.unit_number
    local action_id = tags.action_id
    local mod_name = tags.module_name
    if not can_player_control_unit(player, unit) then
      sync_player_view(player, true)
      return
    end
    local handled = false

    if mod_name and bus.modules[mod_name] and bus.modules[mod_name].on_gui_action then
      handled = bus.modules[mod_name].on_gui_action(unit, action_id, player) and true or false
    end
    if not handled then
      for i = 1, #INSPECTOR_MODULE_ORDER do
        local m = bus.modules[INSPECTOR_MODULE_ORDER[i]]
        if m and m.on_gui_action and m.on_gui_action(unit, action_id, player) then
          break
        end
      end
    end

    sync_player_view(player, true)
  end
end

function M.on_gui_value_changed(event)
  local el = event.element
  if not (el and el.valid) then return end
  local tags = el.tags
  if type(tags) ~= "table" or not tags.er_gui_action then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  if not can_player_control_unit(player, tags.unit_number) then
    sync_player_view(player, true)
    return
  end

  local mod = tags.module_name and bus.modules[tags.module_name]
  if mod and mod.on_gui_action then
    mod.on_gui_action(tags.unit_number, tags.action_id, player, el.slider_value)
  end
  sync_player_view(player, true)
end

function M.update(_tick, _dt_ticks)
  local ui = get_ui()
  prune_invalid_players(ui)
  for _, player in pairs(game.connected_players) do
    local ps = ui.players[player.index]
    if ps and (ps.active_unit or ps.pinned_unit or ps.opened_unit or (player.selected and player.selected.valid)) then
      sync_player_view(player, true)
    end
  end
end

return M
