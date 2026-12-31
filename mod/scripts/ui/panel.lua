-- Unified 6-Block Left-Side Engineering Diagnostic Panel (Issue #30 / #004).
-- Keeps the same native frame and action-button identities across refreshes for
-- a target so live buttons never jump or lose identity under the player's cursor.
-- Replaces cryptic icon-only header buttons with clear labeled controls and embeds
-- full health, recipe, fuel, fluid and inventory summaries while the native right
-- entity tooltip is dynamically suppressed.

local gfx = require("prototypes.sounds_and_sprites")
local protection = require("scripts.util.protection")
local M = {}

local ROOT = "er_inspector_frame"
local STATUS = {
  ok    = { icon = "utility/status_working",     color = { 0.61, 0.94, 0.64 } },
  warn  = { icon = "utility/status_yellow",      color = { 1.00, 0.83, 0.43 } },
  error = { icon = "utility/status_not_working", color = { 1.00, 0.58, 0.51 } }
}
local MUTED = { 0.78, 0.81, 0.84 }
local SECTION_HEAD = { 0.88, 0.84, 0.72 }
local STACK_BELOW = 248

local OPENABLE_TYPES = {
  ["assembling-machine"] = true,
  ["furnace"] = true,
  ["mining-drill"] = true,
  ["lab"] = true,
  ["reactor"] = true,
  ["boiler"] = true,
  ["storage-tank"] = true,
  ["inserter"] = true,
  ["lamp"] = true,
  ["constant-combinator"] = true,
  ["decider-combinator"] = true,
  ["arithmetic-combinator"] = true,
  ["selector-combinator"] = true,
  ["container"] = true,
  ["logistic-container"] = true,
  ["infinity-container"] = true,
  ["train-stop"] = true,
  ["locomotive"] = true,
  ["cargo-wagon"] = true,
  ["fluid-wagon"] = true,
  ["car"] = true,
  ["spider-vehicle"] = true,
  ["ammo-turret"] = true,
  ["fluid-turret"] = true,
  ["artillery-turret"] = true,
  ["rocket-silo"] = true
}

local function can_open_gui(entity)
  if not (entity and entity.valid and entity.operable) then return false end
  if entity.name == "er-geothermal-well" or entity.name == "er-underground-heat-pipe" then
    return false
  end
  return OPENABLE_TYPES[entity.type] == true
end

M.can_open_gui = can_open_gui

local function label(parent, name, width, font, color)
  local el = parent.add{ type = "label", name = name }
  el.style.font = font or "default"
  if color then el.style.font_color = color end
  el.style.single_line = false
  if width then el.style.width = width end
  return el
end

local function image(parent, name, size)
  local el = parent.add{ type = "sprite", name = name, resize_to_sprite = false }
  el.style.size = size
  el.style.stretch_image_to_widget_size = true
  return el
end

local function labeled_header_button(bar, name, caption, width)
  local btn = bar.add{
    type = "button",
    name = name,
    caption = caption,
    mouse_button_filter = { "left" }
  }
  btn.style.height = 24
  btn.style.minimal_width = width or 52
  btn.style.padding = { 1, 5 }
  btn.style.font = "default-small-semibold"
  return btn
end

-- Sanitize any string value so raw internal 1e-04 / -99.99% leaks can never render (#004)
local function sanitize_display_value(val)
  if type(val) == "string" then
    if val:find("1e%-04") or val:find("%-99%.99%%") then
      return "0.00x"
    end
  end
  return val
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

  local inner_w = width - 12

  -- ==========================================================================
  -- BLOCK 1: Identity Header (Icon, Name, Discipline Badge, Labeled Buttons, Health < 100%)
  -- ==========================================================================
  local bar = frame.add{ type = "flow", name = "bar", direction = "horizontal" }
  bar.style.horizontal_spacing = 6
  bar.style.vertical_align = "center"
  image(bar, "device", 28)
  local heading = bar.add{ type = "flow", name = "heading", direction = "vertical" }
  heading.style.vertical_spacing = 0
  local heading_width = inner_w - 34
  label(heading, "device_name", heading_width, "default-bold")
  label(heading, "domain", heading_width, "default-small-semibold")

  local hctrl = frame.add{ type = "flow", name = "header_controls", direction = "horizontal" }
  hctrl.style.horizontal_spacing = 4
  local btn_w = math.max(54, math.floor((inner_w - 12) / 4))
  labeled_header_button(hctrl, "er_inspector_pin", { "er-panel.btn-pin" }, btn_w)
  labeled_header_button(hctrl, "er_inspector_pick", { "er-panel.btn-pick" }, btn_w)
  labeled_header_button(hctrl, "er_inspector_configure", { "er-panel.btn-configure" }, btn_w)
  labeled_header_button(hctrl, "er_inspector_close", { "er-panel.btn-close" }, btn_w)

  local hp_row = frame.add{ type = "flow", name = "health_row", direction = "horizontal" }
  hp_row.style.horizontal_spacing = 6
  hp_row.style.vertical_align = "center"
  hp_row.visible = false
  local hp_bar = hp_row.add{ type = "progressbar", name = "hp_bar", value = 1.0 }
  local hp_bar_w = math.max(90, math.floor(inner_w * 0.48))
  hp_bar.style.width = hp_bar_w
  label(hp_row, "hp_text", inner_w - hp_bar_w - 8, "default-small-semibold")

  local hint = label(frame, "pick_hint", inner_w, "default-semibold", STATUS.warn.color)
  hint.caption = { "er-panel.pick-hint" }
  hint.visible = false

  -- ==========================================================================
  -- BLOCK 5 (Docked Stable Above Scroll): Operator Controls (`er-controls`) + [Configure]
  -- Kept above variable-length scroll content so live buttons never jump under cursor.
  -- ==========================================================================
  local actions = frame.add{ type = "flow", name = "actions", direction = "vertical" }
  actions.style.vertical_spacing = 4

  -- ==========================================================================
  -- Scrollable Diagnostic Body: BLOCK 2 (Status), BLOCK 3 (Physics), BLOCK 4 (Production), BLOCK 6 (Hints)
  -- ==========================================================================
  local body = frame.add{
    type = "frame", name = "details", style = "inside_shallow_frame_with_padding",
    direction = "vertical"
  }
  body.style.width = inner_w
  body.style.padding = 8
  local pane = body.add{
    type = "scroll-pane", name = "readings", style = "naked_scroll_pane",
    direction = "vertical", horizontal_scroll_policy = "never", vertical_scroll_policy = "auto"
  }
  pane.style.width = width - 28
  local content = width - 28 - 16

  -- BLOCK 2: Unified Status & Root Cause (single non-duplicate badge)
  local status = pane.add{ type = "flow", direction = "horizontal", name = "health" }
  status.style.horizontal_spacing = 6
  status.style.vertical_align = "center"
  image(status, "lamp", 16)
  label(status, "summary", content - 22, "default-semibold")

  -- BLOCK 3: Live Physics Readings
  local phys_sec = pane.add{ type = "flow", direction = "vertical", name = "physics_block" }
  phys_sec.style.vertical_spacing = 3
  phys_sec.add{ type = "line", name = "rule", direction = "horizontal" }
  label(phys_sec, "physics_title", content, "default-small-semibold", SECTION_HEAD).caption =
    { "er-panel.section-physics" }
  local stacked = content < STACK_BELOW
  local metrics = phys_sec.add{ type = "table", column_count = stacked and 1 or 2, name = "metrics" }
  metrics.style.horizontal_spacing = 8
  metrics.style.vertical_spacing = stacked and 1 or 3

  -- BLOCK 4: Production, Recipe, Craft Progress, Fuel, Fluid & Inventory Summary
  local prod_sec = pane.add{ type = "flow", direction = "vertical", name = "production_block" }
  prod_sec.style.vertical_spacing = 3
  prod_sec.visible = false
  prod_sec.add{ type = "line", direction = "horizontal" }
  label(prod_sec, "prod_title", content, "default-small-semibold", SECTION_HEAD).caption =
    { "er-panel.section-production" }

  local rec_row = prod_sec.add{ type = "flow", name = "recipe_row", direction = "horizontal" }
  rec_row.style.horizontal_spacing = 6
  rec_row.style.vertical_align = "center"
  rec_row.visible = false
  image(rec_row, "recipe_icon", 20)
  label(rec_row, "recipe_label", content - 26, "default-semibold")

  local prog_row = prod_sec.add{ type = "flow", name = "progress_row", direction = "horizontal" }
  prog_row.style.horizontal_spacing = 6
  prog_row.style.vertical_align = "center"
  prog_row.visible = false
  local pbar = prog_row.add{ type = "progressbar", name = "craft_bar", value = 0 }
  local pbar_w = math.max(96, math.floor(content * 0.52))
  pbar.style.width = pbar_w
  label(prog_row, "craft_count", content - pbar_w - 6, "default-small")

  prod_sec.add{ type = "flow", direction = "vertical", name = "buffer_lines" }

  -- BLOCK 6: Actionable Next-Step Troubleshooting Hint
  local notes = pane.add{ type = "flow", direction = "vertical", name = "notes" }
  notes.style.vertical_spacing = 4
  notes.add{ type = "line", direction = "horizontal" }
  label(notes, "notes_title", content, "default-semibold", STATUS.warn.color).caption =
    { "er-panel.diagnostics" }
  notes.add{ type = "flow", direction = "vertical", name = "entries" }

  return frame
end

local function set_heading(player, frame, ps, entity, info)
  local bar = frame.bar
  local hctrl = frame.header_controls
  local title = info.title or entity.localised_name
  local domain = info.domain or "mechanical"
  local domain_text = { "?", { "er-gui.domain-" .. domain }, { "er-gui.inspector-title" } }
  local tint = gfx.DOMAIN_COLORS[domain] or { r = 0.80, g = 0.78, b = 0.67 }
  local pinned = ps.pinned_unit == entity.unit_number
  local picking = ps.picking == true
  local pos = entity.position
  local where = { "er-panel.position", title, math.floor(pos.x), math.floor(pos.y) }

  local sprite_path = "entity/" .. entity.name
  if not (helpers and helpers.is_valid_sprite_path and helpers.is_valid_sprite_path(sprite_path)) then
    if prototypes.item[entity.name] then sprite_path = "item/" .. entity.name end
  end
  bar.device.sprite = sprite_path
  bar.device.tooltip = where
  bar.heading.device_name.caption = title
  bar.heading.device_name.tooltip = where
  bar.heading.domain.caption = pinned and { "er-panel.pinned", domain_text } or domain_text
  bar.heading.domain.style.font_color = {
    0.38 + tint.r * 0.62, 0.38 + tint.g * 0.62, 0.38 + tint.b * 0.62
  }

  hctrl.er_inspector_pin.toggled = pinned
  hctrl.er_inspector_pin.caption = { pinned and "er-panel.btn-pinned" or "er-panel.btn-pin" }
  hctrl.er_inspector_pin.tooltip = { pinned and "er-panel.unpin" or "er-panel.pin" }

  hctrl.er_inspector_pick.toggled = picking
  hctrl.er_inspector_pick.caption = { picking and "er-panel.btn-cancel" or "er-panel.btn-pick" }
  hctrl.er_inspector_pick.tooltip = { picking and "er-panel.cancel" or "er-panel.pick" }

  local openable = can_open_gui(entity)
  local already_open = (player.opened_gui_type == defines.gui_type.entity and player.opened == entity)
  hctrl.er_inspector_configure.enabled = openable and not picking
  hctrl.er_inspector_configure.toggled = already_open
  hctrl.er_inspector_configure.tooltip = { openable and "er-panel.configure" or "er-panel.configure-passive" }

  hctrl.er_inspector_close.tooltip = { "er-panel.close" }

  -- Health bar shown automatically whenever entity HP < 100% (preserving native right-tooltip info!)
  local hp_row = frame.health_row
  local max_hp = (entity.is_entity_with_health and entity.max_health) or 0
  local cur_hp = (max_hp > 0 and entity.health) or max_hp
  if max_hp > 0 and cur_hp < max_hp - 0.05 then
    local ratio = math.max(0.0, math.min(1.0, cur_hp / max_hp))
    hp_row.visible = true
    hp_row.hp_bar.value = ratio
    hp_row.hp_text.caption = string.format("%.0f / %.0f HP (%.0f%%)", cur_hp, max_hp, ratio * 100.0)
    hp_row.hp_text.style.font_color = (ratio < 0.35 and STATUS.error.color)
      or (ratio < 0.75 and STATUS.warn.color) or STATUS.ok.color
  else
    hp_row.visible = false
  end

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

-- Summarize inventory contents into a compact rich-text string (max 5 item icons)
local function summarize_inventory(inv, max_kinds)
  if not (inv and inv.valid and not inv.is_empty()) then return nil end
  local contents = inv.get_contents()
  if not contents or #contents == 0 then return nil end
  local limit = max_kinds or 5
  local parts = {}
  for i = 1, math.min(limit, #contents) do
    local entry = contents[i]
    local q_tag = (entry.quality and entry.quality ~= "normal") and (",quality=" .. entry.quality) or ""
    parts[#parts + 1] = string.format("[img=item/%s%s] %d", entry.name, q_tag, entry.count)
  end
  if #contents > limit then
    parts[#parts + 1] = string.format("+%d", #contents - limit)
  end
  return table.concat(parts, "  ")
end

local function effective_speed_multiplier(entity)
  if entity.disabled_by_script then
    return 0.0
  end
  local etype = entity.type
  local spd = 1.0
  if etype == "assembling-machine" or etype == "furnace" or etype == "rocket-silo" then
    spd = entity.crafting_speed or 1.0
  elseif etype == "mining-drill" then
    local base = (entity.prototype and entity.prototype.mining_speed) or 1.0
    local bonus = entity.speed_bonus or 0.0
    spd = math.max(0.0, base * (1.0 + bonus))
  elseif etype == "lab" then
    local base = 1.0
    if entity.prototype and entity.prototype.get_researching_speed then
      base = entity.prototype.get_researching_speed(entity.quality) or 1.0
    end
    local bonus = entity.speed_bonus or 0.0
    spd = math.max(0.0, base * (1.0 + bonus))
  end
  if spd < 0.005 then return 0.0 end
  return spd
end

local function update_production_block(prod_sec, entity, width)
  local rec_row = prod_sec.recipe_row
  local prog_row = prod_sec.progress_row
  local buf_flow = prod_sec.buffer_lines
  local lines = {}
  local has_recipe_block = false
  local has_progress_block = false

  local etype = entity.type
  local is_crafter = (etype == "assembling-machine" or etype == "furnace" or etype == "rocket-silo")
    and entity.name ~= "er-underground-heat-pipe"
    and entity.name ~= "er-thermal-accumulator"
    and entity.name ~= "er-blower"
    and entity.name ~= "er-electric-fan"
    and entity.name ~= "er-flywheel"
    and entity.name ~= "er-large-windmill"
    and entity.name ~= "er-focusing-lens"
    and entity.name ~= "er-heat-exchanger"

  if is_crafter then
    local ok_r, recipe, quality = pcall(entity.get_recipe)
    if ok_r and recipe then
      -- Active recipe + clean speed multiplier (ZERO duplicate "No recipe" when recipe is nil!)
      has_recipe_block = true
      rec_row.recipe_icon.sprite = "recipe/" .. recipe.name
      local spd = effective_speed_multiplier(entity)
      local pbonus = entity.productivity_bonus or 0
      local spd_str = (pbonus > 0.001)
        and string.format(" (%.2fx · +%.0f%%)", spd, pbonus * 100.0)
        or string.format(" (%.2fx)", spd)
      if quality and quality.name ~= "normal" then
        rec_row.recipe_label.caption = { "", "[quality=" .. quality.name .. "] ", recipe.localised_name, spd_str }
      else
        rec_row.recipe_label.caption = { "", recipe.localised_name, spd_str }
      end

      has_progress_block = true
      prog_row.craft_bar.value = math.max(0.0, math.min(1.0, entity.crafting_progress or 0))
      prog_row.craft_count.caption = { "er-panel.products-finished", tostring(entity.products_finished or 0) }
    end

    local in_str = summarize_inventory(entity.get_inventory(defines.inventory.crafter_input), 5)
    if in_str then
      lines[#lines + 1] = { "er-panel.buffer-inputs", in_str }
    end
    local out_str = summarize_inventory(entity.get_inventory(defines.inventory.crafter_output), 5)
    if out_str then
      lines[#lines + 1] = { "er-panel.buffer-outputs", out_str }
    end

  elseif etype == "mining-drill" and entity.name ~= "er-geothermal-well" then
    local tgt = entity.mining_target
    if tgt and tgt.valid then
      has_recipe_block = true
      local sp = prototypes.item[tgt.name] and ("item/" .. tgt.name) or ("entity/" .. tgt.name)
      rec_row.recipe_icon.sprite = sp
      rec_row.recipe_label.caption = { "", tgt.localised_name,
        string.format(" · %d (%.2fx)", tgt.amount or 0, effective_speed_multiplier(entity)) }
    end
    has_progress_block = true
    prog_row.craft_bar.value = math.max(0.0, math.min(1.0, entity.mining_progress or 0))
    prog_row.craft_count.caption = { "er-panel.mining-progress",
      string.format("%.0f%%", (entity.mining_progress or 0) * 100.0) }

  elseif etype == "lab" then
    local force = entity.force
    if force and force.current_research then
      has_progress_block = true
      prog_row.craft_bar.value = math.max(0.0, math.min(1.0, force.research_progress or 0))
      prog_row.craft_count.caption = string.format("%.1f%%", (force.research_progress or 0) * 100.0)
    end
    local lab_str = summarize_inventory(entity.get_inventory(defines.inventory.lab_input), 6)
    if lab_str then
      lines[#lines + 1] = { "er-panel.buffer-inputs", lab_str }
    end
  end

  -- Burner fuel summary
  local burner = entity.burner
  if burner then
    local fuel_str = summarize_inventory(burner.inventory, 3)
    local cur_burn = burner.currently_burning
    if cur_burn then
      local bproto, bname = nil, nil
      if type(cur_burn) == "string" then
        bname = cur_burn
        bproto = prototypes.item[bname]
      elseif type(cur_burn) == "table" or type(cur_burn) == "userdata" then
        local inner = cur_burn.name
        if type(inner) == "string" then
          bname = inner
          bproto = cur_burn.fuel_value and cur_burn or prototypes.item[bname]
        elseif inner and type(inner.name) == "string" then
          bproto = inner
          bname = inner.name
        end
      end
      if bname then
        local fval = (bproto and bproto.fuel_value and bproto.fuel_value > 0) and bproto.fuel_value or 1
        local pct = math.max(0, math.min(100, ((burner.remaining_burning_fuel or 0) / fval) * 100.0))
        local b_tag = string.format("[img=item/%s] %.0f%%", bname, pct)
        lines[#lines + 1] = { "er-panel.buffer-fuel", fuel_str and (b_tag .. "  " .. fuel_str) or b_tag }
      elseif fuel_str then
        lines[#lines + 1] = { "er-panel.buffer-fuel", fuel_str }
      end
    elseif fuel_str then
      lines[#lines + 1] = { "er-panel.buffer-fuel", fuel_str }
    end
  end

  -- Cargo / Container / Turret ammo summary
  if etype == "container" or etype == "logistic-container" then
    local c_str = summarize_inventory(entity.get_inventory(defines.inventory.chest), 5)
    if c_str then lines[#lines + 1] = { "er-panel.buffer-cargo", c_str } end
  elseif etype == "car" then
    local c_str = summarize_inventory(entity.get_inventory(defines.inventory.car_trunk), 5)
    if c_str then lines[#lines + 1] = { "er-panel.buffer-cargo", c_str } end
  elseif etype == "cargo-wagon" then
    local c_str = summarize_inventory(entity.get_inventory(defines.inventory.cargo_wagon), 5)
    if c_str then lines[#lines + 1] = { "er-panel.buffer-cargo", c_str } end
  elseif etype == "ammo-turret" or etype == "artillery-turret" then
    local a_str = summarize_inventory(entity.get_inventory(defines.inventory.turret_ammo), 3)
    if a_str then lines[#lines + 1] = { "er-panel.buffer-ammo", a_str } end
  end

  -- Fluidbox levels (excluding internal hidden er-mech-drive coupling fluid!)
  local fc = entity.fluids_count or 0
  if fc > 0 then
    local fparts = {}
    for i = 1, fc do
      local f = entity.get_fluid(i)
      if f and f.name ~= "er-mech-drive" and (f.amount or 0) > 0.05 then
        local cap = entity.get_fluid_capacity(i) or 0
        local t_str = f.temperature and string.format(" (%.0f°C)", f.temperature) or ""
        if cap > 0 then
          fparts[#fparts + 1] = string.format("[img=fluid/%s] %.0f/%.0f%s", f.name, f.amount, cap, t_str)
        else
          fparts[#fparts + 1] = string.format("[img=fluid/%s] %.0f%s", f.name, f.amount, t_str)
        end
        if #fparts >= 3 then break end
      end
    end
    if #fparts > 0 then
      lines[#lines + 1] = { "er-panel.buffer-fluids", table.concat(fparts, "  ") }
    end
  end

  rec_row.visible = has_recipe_block
  prog_row.visible = has_progress_block

  for i = 1, #lines do
    local lname = "buf_" .. i
    local item = buf_flow[lname] or label(buf_flow, lname, width, "default-small", { 0.90, 0.92, 0.94 })
    item.caption = lines[i]
  end
  trim(buf_flow, #lines)

  prod_sec.visible = has_recipe_block or has_progress_block or (#lines > 0)
end

-- Harmonize status badge across protection trips, overload slowdowns, power cuts, and waits
local function resolve_unified_status(entity, info)
  local unit = entity.unit_number
  local pblk = unit and protection.format_inspector_block(unit, true)
  if pblk and pblk.status_text then
    return pblk.status_level, pblk.status_text
  end

  local er = storage and storage.er

  -- Promote mechanical overload slowdown (alpha < 0.95 while spinning) to explicit Overload Slowdown badge!
  if unit and er and er.mechanical and er.mechanical.nodes then
    local node = er.mechanical.nodes[unit]
    local ms = er.mechanical.machine_state and er.mechanical.machine_state[unit]
    local nid = er.mechanical.node_to_net and er.mechanical.node_to_net[unit]
    local net = nid and er.mechanical.networks and er.mechanical.networks[nid]
    if node and node.role == "consumer" and ms and ms.active and (ms.rpm or 0) > 0.05
      and net and (net.speed_alpha or 1.0) < 0.95 then
      local mult = (ms.rpm or 0) / 60.0
      return "warn", { "er-panel.status-overload-slowdown",
        string.format("%.0f RPM", ms.rpm or 0),
        string.format("%.2fx", mult),
        string.format("%.0f%%", (net.speed_alpha or 1.0) * 100.0) }
    end
  end

  return info.status_level or "ok", sanitize_display_value(info.status_text) or { "er-gui.status-idle" }
end

local function set_details(pane, entity, info, width)
  local s_level, s_text = resolve_unified_status(entity, info)
  local status = STATUS[s_level] or STATUS.ok
  pane.health.lamp.sprite = status.icon
  pane.health.summary.caption = s_text
  pane.health.summary.style.font_color = status.color

  -- Block 3: Live Physics Readings (+ Stability row when tracked by protection framework)
  local raw_metrics = info.metrics or {}
  local metrics = {}
  for i = 1, #raw_metrics do
    metrics[i] = {
      label = raw_metrics[i].label,
      value = sanitize_display_value(raw_metrics[i].value)
    }
  end
  local pblk = entity.unit_number and protection.format_inspector_block(entity.unit_number, true)
  if pblk then
    metrics[#metrics + 1] = {
      label = { "er-panel.metric-stability" },
      value = pblk.stability_str
    }
    if pblk.tripped or (pblk.u or 0) > 0.01 then
      metrics[#metrics + 1] = {
        label = pblk.state_label,
        value = pblk.state_value
      }
    end
  end

  local phys_sec = pane.physics_block
  local grid = phys_sec.metrics
  local stacked = width < STACK_BELOW
  local keys = stacked and width or math.floor((width - 8) * 0.40)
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
  phys_sec.visible = #metrics > 0

  -- Block 4: Production, Fuel, Fluid & Inventory Summary
  update_production_block(pane.production_block, entity, width)

  -- Block 6: Actionable Next-Step Troubleshooting Hint
  local entries = pane.notes.entries
  local raw_tips = info.bottlenecks or {}
  local tips = {}
  if pblk and pblk.remedy then
    local rem_line = serpent.line(pblk.remedy)
    local already_present = false
    for i = 1, #raw_tips do
      if serpent.line(raw_tips[i]) == rem_line then
        already_present = true
        break
      end
    end
    if not already_present then
      tips[#tips + 1] = pblk.remedy
    end
  end
  for i = 1, #raw_tips do
    if raw_tips[i] ~= nil and raw_tips[i] ~= "" then
      tips[#tips + 1] = sanitize_display_value(raw_tips[i])
    end
  end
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
  local width = math.max(280, math.min(352, math.floor(resolution.width / scale * 0.29)))
  local frame = player.gui.left[ROOT]
  if frame and (frame.tags.unit_number ~= entity.unit_number or frame.tags.panel_width ~= width) then
    frame.destroy()
    frame = nil
  end
  frame = frame or create(player, entity.unit_number, width)
  set_heading(player, frame, ps, entity, info)
  local count = set_actions(frame.actions, info.actions, entity.unit_number, owner, width - 12, ps.picking)
  local pane = frame.details.readings
  local controls_height = (ps.picking and 64 or count * 34) + 28
  local available = math.floor(resolution.height / scale * 0.72) - 110 - controls_height
  pane.style.maximal_height = math.max(120, math.min(440, available))
  set_details(pane, entity, info, width - 44)
end

-- Accept events only for live controls in this player's current inspector.
function M.control(player, unit, el)
  if not (el and el.valid and el.player_index == player.index and el.enabled and el.visible) then return end
  local frame = player.gui.left[ROOT]
  if not (frame and frame.visible and frame.tags.unit_number == unit) then return end
  if el.parent == frame.header_controls or el.parent == frame.bar then
    if el.name == "er_inspector_pin" then return "pin" end
    if el.name == "er_inspector_pick" then return "pick" end
    if el.name == "er_inspector_configure" then return "configure" end
    if el.name == "er_inspector_close" then return "close" end
  elseif el.parent == frame.actions and frame.actions.visible then
    local tags = el.tags
    if tags.er_gui_action and tags.unit_number == unit then return "action", tags end
  end
end

return M
