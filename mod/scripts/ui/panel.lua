-- Keep the same native controls (including scroll position and button identity)
-- for the lifetime of a target. Only data rows and actions can change shape.
local gfx = require("prototypes.sounds_and_sprites")
local M = {}

local ROOT = "er_inspector_frame"
local STATUS = {
  ok    = { icon = "utility/status_working",     color = { 0.61, 0.94, 0.64 } },
  warn  = { icon = "utility/status_yellow",      color = { 1.00, 0.83, 0.43 } },
  error = { icon = "utility/status_not_working", color = { 1.00, 0.58, 0.51 } }
}
local MUTED = { 0.78, 0.81, 0.84 }
local STACK_BELOW = 260 -- width available to readings, in GUI pixels

local function label(parent, name, width, font, color)
  local el = parent.add{ type = "label", name = name }
  el.style.font = font or "default"
  if color then el.style.font_color = color end
  el.style.single_line = false
  el.style.width = width
  return el
end

local function image(parent, name, size)
  local el = parent.add{ type = "sprite", name = name, resize_to_sprite = false }
  el.style.size = size
  el.style.stretch_image_to_widget_size = true
  return el
end

local function header_button(bar, name, sprite)
  return bar.add{
    type = "sprite-button", name = name, sprite = "utility/" .. sprite,
    style = "frame_action_button", mouse_button_filter = { "left" }
  }
end

function M.remove(player)
  local frame = player.gui.left[ROOT]
  if frame then frame.destroy() end
end

local function create(player, unit, width)
  local frame = player.gui.left.add{
    type = "frame", name = ROOT, direction = "vertical",
    tags = { unit_number = unit, panel_width = width }
  }
  frame.style.width = width
  frame.style.padding = 6

  local bar = frame.add{ type = "flow", name = "bar", direction = "horizontal" }
  bar.style.horizontal_spacing = 4
  bar.style.vertical_align = "center"
  image(bar, "device", 28)
  local heading = bar.add{ type = "flow", name = "heading", direction = "vertical" }
  heading.style.vertical_spacing = 0
  -- Two frame paddings, one entity icon, three 24px buttons, four gaps.
  local heading_width = width - 12 - 28 - 3 * 24 - 4 * 4
  label(heading, "device_name", heading_width, "default-bold")
  label(heading, "domain", heading_width, "default-small-semibold")
  header_button(bar, "er_inspector_pin", "track_button_white")
  header_button(bar, "er_inspector_pick", "select_icon_white")
  header_button(bar, "er_inspector_close", "close").tooltip = { "er-panel.close" }

  local hint = label(frame, "pick_hint", width - 12, "default-semibold", STATUS.warn.color)
  hint.caption = { "er-panel.pick-hint" }
  hint.visible = false

  -- Keep controls above variable-length diagnostics; changing metrics must
  -- never move the button under the pointer or scroll it out of reach.
  local actions = frame.add{ type = "flow", name = "actions", direction = "vertical" }
  actions.style.vertical_spacing = 4

  local body = frame.add{
    type = "frame", name = "details", style = "inside_shallow_frame_with_padding",
    direction = "vertical"
  }
  body.style.width = width - 12
  body.style.padding = 8
  local pane = body.add{
    type = "scroll-pane", name = "readings", style = "naked_scroll_pane",
    direction = "vertical", horizontal_scroll_policy = "never", vertical_scroll_policy = "auto"
  }
  pane.style.width = width - 28
  -- Leave a gutter for the native scrollbar even when it is hidden.
  local content = width - 28 - 16
  local status = pane.add{ type = "flow", direction = "horizontal", name = "health" }
  status.style.horizontal_spacing = 5
  status.style.vertical_align = "center"
  image(status, "lamp", 16)
  label(status, "summary", content - 21, "default-semibold")

  pane.add{ type = "line", name = "rule", direction = "horizontal" }
  local stacked = content < STACK_BELOW
  local metrics = pane.add{ type = "table", column_count = stacked and 1 or 2, name = "metrics" }
  metrics.style.horizontal_spacing = 8
  metrics.style.vertical_spacing = stacked and 1 or 3

  local notes = pane.add{ type = "flow", direction = "vertical", name = "notes" }
  notes.style.vertical_spacing = 4
  notes.add{ type = "line", direction = "horizontal" }
  label(notes, "notes_title", content, "default-semibold", STATUS.warn.color).caption =
    { "er-panel.diagnostics" }
  notes.add{ type = "flow", direction = "vertical", name = "entries" }
  return frame
end

local function set_heading(frame, ps, entity, info)
  local bar = frame.bar
  local title = info.title or entity.localised_name
  local domain = info.domain or "mechanical"
  local domain_text = { "?", { "er-gui.domain-" .. domain }, { "er-gui.inspector-title" } }
  local tint = gfx.DOMAIN_COLORS[domain] or { r = 0.80, g = 0.78, b = 0.67 }
  local pinned = ps.pinned_unit == entity.unit_number
  local picking = ps.picking == true
  local pos = entity.position
  local where = { "er-panel.position", title, math.floor(pos.x), math.floor(pos.y) }
  bar.device.sprite = "entity/" .. entity.name
  bar.device.tooltip = where
  bar.heading.device_name.caption = title
  bar.heading.device_name.tooltip = where
  bar.heading.domain.caption = pinned and { "er-panel.pinned", domain_text } or domain_text
  bar.heading.domain.style.font_color = {
    0.38 + tint.r * 0.62, 0.38 + tint.g * 0.62, 0.38 + tint.b * 0.62
  }
  bar.er_inspector_pin.toggled = pinned
  bar.er_inspector_pin.tooltip = { pinned and "er-panel.unpin" or "er-panel.pin" }
  bar.er_inspector_pick.toggled = picking
  bar.er_inspector_pick.tooltip = { picking and "er-panel.cancel" or "er-panel.pick" }
  frame.pick_hint.visible = picking
end

local function trim(parent, count)
  local children = parent.children
  for i = #children, count + 1, -1 do children[i].destroy() end
end

local function set_actions(flow, actions, unit, owner, width, picking)
  local n = 0
  for _, action in ipairs(actions or {}) do
    if action.id then
      n = n + 1
      local name = "command_" .. n
      local btn = flow[name]
      -- Never reuse a Start button for an Abort action, even at the same index.
      if btn and (btn.tags.action_id ~= action.id or btn.tags.module_name ~= owner) then
        btn.destroy()
        btn = nil
      end
      if not btn then
        btn = flow.add{
          type = "button", name = name, index = n, mouse_button_filter = { "left" },
          tags = { er_gui_action = true, action_id = action.id,
                   unit_number = unit, module_name = owner }
        }
        btn.style.width = width
        btn.style.padding = { 4, 6 }
        -- Only labels support single_line = false. Let clicks pass through the
        -- wrapping text to its native button, including on scaled displays.
        local text = label(btn, "action_text", width - 12, "default-semibold", { 0.1, 0.1, 0.1 })
        text.style.horizontal_align = "center"
        text.ignored_by_interaction = true
      end
      btn.enabled = not picking and action.enabled ~= false
      btn.action_text.caption = action.caption or action.id
      btn.tooltip = action.tooltip or action.caption or action.id
    end
  end
  trim(flow, n)
  flow.visible = n > 0 and not picking
  return n
end

local function set_details(pane, info, width)
  local status = STATUS[info.status_level] or STATUS.ok
  pane.health.lamp.sprite = status.icon
  pane.health.summary.caption = info.status_text or { "er-gui.status-idle" }
  pane.health.summary.style.font_color = status.color

  local metrics = info.metrics or {}
  local grid = pane.metrics
  local stacked = width < STACK_BELOW
  local keys = stacked and width or math.floor((width - 8) * 0.38)
  local values = stacked and width or (width - 8 - keys)
  local font = stacked and "default-small-semibold" or "default-semibold"
  for i, metric in ipairs(metrics) do
    local key = grid["metric_" .. i] or label(grid, "metric_" .. i, keys, font, MUTED)
    local value = grid["value_" .. i] or label(grid, "value_" .. i, values)
    if stacked then value.style.bottom_margin = 3 end
    key.caption = metric.label or ""
    value.caption = metric.value or ""
  end
  trim(grid, 2 * #metrics)
  grid.visible = #metrics > 0
  pane.rule.visible = grid.visible

  local entries = pane.notes.entries
  local tips = info.bottlenecks or {}
  for i, tip in ipairs(tips) do
    local name = "tip_" .. i
    local item = entries[name] or label(entries, name, width, "default", { 0.94, 0.90, 0.79 })
    item.caption = tip
  end
  trim(entries, #tips)
  pane.notes.visible = #tips > 0
end

function M.show(player, ps, entity, info, owner)
  local resolution, scale = player.display_resolution, player.display_scale
  local width = math.max(272, math.min(344, math.floor(resolution.width / scale * 0.29)))
  local frame = player.gui.left[ROOT]
  if frame and (frame.tags.unit_number ~= entity.unit_number or frame.tags.panel_width ~= width) then
    frame.destroy()
    frame = nil
  end
  frame = frame or create(player, entity.unit_number, width)
  set_heading(frame, ps, entity, info)
  local count = set_actions(frame.actions, info.actions, entity.unit_number, owner, width - 12, ps.picking)
  local pane = frame.details.readings
  local controls_height = ps.picking and 64 or count * 34
  local available = math.floor(resolution.height / scale * 0.68) - 110 - controls_height
  pane.style.maximal_height = math.max(104, math.min(410, available))
  set_details(pane, info, width - 44)
end

-- Accept events only for live controls in this player's current inspector.
function M.control(player, unit, el)
  if not (el and el.valid and el.player_index == player.index and el.enabled and el.visible) then return end
  local frame = player.gui.left[ROOT]
  if not (frame and frame.visible and frame.tags.unit_number == unit) then return end
  if el.parent == frame.bar then
    if el.name == "er_inspector_pin" then return "pin" end
    if el.name == "er_inspector_pick" then return "pick" end
    if el.name == "er_inspector_close" then return "close" end
  elseif el.parent == frame.actions and frame.actions.visible then
    local tags = el.tags
    if tags.er_gui_action and tags.unit_number == unit then return "action", tags end
  end
end

return M
