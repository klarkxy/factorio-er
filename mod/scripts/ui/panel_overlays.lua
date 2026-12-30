-- Rendering objects belong to one viewer: selection overlays for the active
-- inspector target + on-demand network overlays while holding an industrial item.
local M = {}
local LIMIT = 180
local CURSOR_LIMIT = 120

local MECH_CURSOR_ITEMS = {
  ["er-shaft"] = true, ["er-underground-shaft"] = true, ["er-gearbox"] = true,
  ["er-clutch"] = true, ["er-flywheel"] = true, ["er-hand-crank"] = true,
  ["er-windmill"] = true, ["er-large-windmill"] = true, ["er-waterwheel"] = true,
  ["er-combustion-engine"] = true, ["er-steam-engine"] = true, ["er-high-pressure-turbine"] = true,
  ["er-mechanical-inserter"] = true, ["er-long-mechanical-inserter"] = true,
  ["er-mechanical-drill"] = true, ["er-mechanical-assembler"] = true,
  ["er-rolling-mill"] = true, ["er-generator"] = true, ["er-electric-motor"] = true
}

local THERMAL_CURSOR_ITEMS = {
  ["er-heat-pipe"] = true, ["er-underground-heat-pipe"] = true,
  ["er-firebox"] = true, ["er-combustion-chamber"] = true,
  ["er-basic-smelter"] = true, ["er-central-smelter"] = true,
  ["er-heat-boiler"] = true, ["er-thermal-accumulator"] = true,
  ["er-waste-heat-recoverer"] = true, ["er-geothermal-well"] = true,
  ["er-electric-heater"] = true, ["er-blast-furnace"] = true
}

local AIRFLOW_CURSOR_ITEMS = {
  ["er-blower"] = true, ["er-electric-fan"] = true, ["er-cooling-fin"] = true
}

local CONTROL_CURSOR_ITEMS = {
  ["er-sensor-bridge"] = true, ["er-analog-gauge"] = true,
  ["er-signal-filter"] = true, ["er-signal-delay"] = true,
  ["er-signal-timer"] = true, ["er-pulse-counter"] = true,
  ["er-memory-latch"] = true, ["er-hysteresis-switch"] = true,
  ["er-signal-selector"] = true, ["er-step-sequencer"] = true
}

local function trim(objects, keep)
  for i = #objects, keep + 1, -1 do
    if objects[i].valid then objects[i].destroy() end
    objects[i] = nil
  end
end

function M.clear_cursor(ps)
  if ps and ps.cursor_overlays then trim(ps.cursor_overlays, 0) end
end

function M.clear(ps)
  if ps then
    if ps.overlays then trim(ps.overlays, 0) end
    if ps.cursor_overlays then trim(ps.cursor_overlays, 0) end
  end
end

local function in_range(point, origin, radius2)
  if not point then return false end
  local x, y = point.x or point[1], point.y or point[2]
  if not (x and y) then return false end
  local dx, dy = x - origin.x, y - origin.y
  return dx * dx + dy * dy <= radius2
end

local function visible(prim, origin, radius2)
  if not prim.color then return false end
  if prim.type == "line" and prim.from and prim.to then
    return in_range(prim.from, origin, radius2) or in_range(prim.to, origin, radius2)
  elseif prim.type == "rectangle" and prim.left_top and prim.right_bottom then
    return in_range(prim.left_top, origin, radius2) or in_range(prim.right_bottom, origin, radius2)
  elseif prim.type == "circle" and prim.radius then
    return in_range(prim.target, origin, radius2)
  end
  return false
end

local function draw(obj, prim, player, surface)
  local kind = prim.type
  local ground = prim.draw_on_ground
  if ground == nil then ground = kind ~= "line" end
  -- LuaRenderObject geometry is writable. A changing path doesn't require
  -- destroying and allocating the entire network once per second.
  local reuse = obj and obj.valid and obj.type == kind and obj.surface == surface
  if not reuse then
    if obj and obj.valid then obj.destroy() end
    obj = { surface = surface, players = { player }, forces = { player.force } }
  end
  obj.color = prim.color
  obj.width = prim.width or 2
  obj.draw_on_ground = ground
  if kind == "line" then
    obj.from, obj.to = prim.from, prim.to
    if not reuse then return rendering.draw_line(obj) end
  elseif kind == "rectangle" then
    obj.left_top, obj.right_bottom = prim.left_top, prim.right_bottom
    obj.filled = prim.filled == true
    if not reuse then return rendering.draw_rectangle(obj) end
  else
    obj.target, obj.radius = prim.target, prim.radius
    obj.filled = prim.filled == true
    if not reuse then return rendering.draw_circle(obj) end
  end
  return obj
end

function M.sync(player, ps, entity, modules, order)
  local prefs = player.mod_settings
  if not prefs["er-show-selection-overlays"].value then
    if ps.overlays then trim(ps.overlays, 0) end
    return
  end
  local origin, surface = entity.position, entity.surface
  local radius2 = (prefs["er-overlay-range"].value + 4) ^ 2
  local objects = ps.overlays
  local n = 0
  -- Keep the exact pinned machine identifiable among identical neighbours,
  -- including devices with no domain-specific drawing of their own.
  if ps.pinned_unit == entity.unit_number then
    local box = entity.selection_box
    n = 1
    objects[1] = draw(objects[1], {
      type = "rectangle", left_top = box.left_top, right_bottom = box.right_bottom,
      color = { 1, 0.78, 0.32, 0.65 }, width = 1.5, draw_on_ground = false
    }, player, surface)
  end
  -- Shared machines may have overlays from several domains.
  for _, name in ipairs(order) do
    local mod = modules[name]
    if mod and mod.get_selection_overlay then
      local list = mod.get_selection_overlay(entity)
      for _, prim in ipairs(list or {}) do
        if visible(prim, origin, radius2) then
          n = n + 1
          objects[n] = draw(objects[n], prim, player, surface)
          if n == LIMIT then break end
        end
      end
    end
    if n == LIMIT then break end
  end
  trim(objects, n)
end

local function resolve_place_entity_name(item_proto, fallback_name)
  local pr = item_proto and item_proto.place_result
  if type(pr) == "string" then return pr end
  if pr and type(pr.name) == "string" then return pr.name end
  if type(fallback_name) == "string" and prototypes.entity[fallback_name] then
    return fallback_name
  end
  return nil
end

local function get_held_entity_name(player)
  if not (player and player.valid) then return nil end
  local st = player.cursor_stack
  if st and st.valid_for_read then
    local ename = resolve_place_entity_name(st.prototype, st.name)
    if ename then return ename end
  end
  local gh = player.cursor_ghost
  if gh then
    local gproto = gh.name
    local gname = type(gproto) == "string" and gproto or (gproto and gproto.name)
    local item_p = (type(gproto) == "string" and prototypes.item[gproto]) or gproto
    local ename = resolve_place_entity_name(item_p, gname)
    if ename then return ename end
  end
  return nil
end

local function heat_tier_color(temp)
  local t = temp or 15
  if t >= 750 then
    return { r = 1.00, g = 0.28, b = 0.14, a = 0.65 }
  elseif t >= 350 then
    return { r = 1.00, g = 0.56, b = 0.18, a = 0.60 }
  elseif t >= 165 then
    return { r = 0.98, g = 0.84, b = 0.28, a = 0.55 }
  elseif t >= 90 then
    return { r = 0.55, g = 0.82, b = 0.52, a = 0.48 }
  end
  return { r = 0.48, g = 0.66, b = 0.82, a = 0.38 }
end

function M.sync_cursor(player, ps, bus)
  if not (player and player.valid and ps and bus and bus.storage) then return end
  ps.cursor_overlays = ps.cursor_overlays or {}
  local prefs = player.mod_settings
  if not (prefs and prefs["er-show-selection-overlays"] and prefs["er-show-selection-overlays"].value) then
    trim(ps.cursor_overlays, 0)
    return
  end

  local held = get_held_entity_name(player)
  if not held then
    trim(ps.cursor_overlays, 0)
    return
  end

  local is_mech = MECH_CURSOR_ITEMS[held]
  local is_therm = THERMAL_CURSOR_ITEMS[held]
  local is_air = AIRFLOW_CURSOR_ITEMS[held]
  local is_ctrl = CONTROL_CURSOR_ITEMS[held]
  if not (is_mech or is_therm or is_air or is_ctrl) then
    trim(ps.cursor_overlays, 0)
    return
  end

  local er = bus.storage.get()
  local surface = player.surface
  local sidx = surface.index
  local anchor = (player.selected and player.selected.valid and player.selected.surface_index == sidx)
    and player.selected.position or player.position
  local radius = math.min(24, prefs["er-overlay-range"] and prefs["er-overlay-range"].value or 18)
  local radius2 = radius * radius
  local f_idx = player.force_index
  local objects = ps.cursor_overlays
  local n = 0

  local function push(prim)
    if n >= CURSOR_LIMIT then return end
    if visible(prim, anchor, radius2) then
      n = n + 1
      objects[n] = draw(objects[n], prim, player, surface)
    end
  end

  if is_mech and er.mechanical and er.mechanical.nodes then
    for unit, node in pairs(er.mechanical.nodes) do
      if n >= CURSOR_LIMIT then break end
      local e = node.entity
      if e and e.valid and e.surface_index == sidx and e.force_index == f_idx and in_range(e.position, anchor, radius2) then
        local bb = e.selection_box
        local col = (node.role == "source") and { r = 0.30, g = 0.95, b = 0.48, a = 0.55 }
          or ((node.sub_rpm or 0) > 0.05 and { r = 0.95, g = 0.80, b = 0.28, a = 0.48 }
            or { r = 0.68, g = 0.72, b = 0.76, a = 0.35 })
        push({
          type = "rectangle", left_top = bb.left_top, right_bottom = bb.right_bottom,
          color = col, filled = false, width = 2
        })
      end
    end
  end

  if is_therm then
    for _, rec in pairs(er.entities or {}) do
      if n >= CURSOR_LIMIT then break end
      local e = rec.entity
      if e and e.valid and e.surface_index == sidx and e.force_index == f_idx
        and e.temperature ~= nil and in_range(e.position, anchor, radius2) then
        local bb = e.selection_box
        push({
          type = "rectangle", left_top = bb.left_top, right_bottom = bb.right_bottom,
          color = heat_tier_color(e.temperature), filled = false, width = 2
        })
      end
    end
    local therm_mod = bus.modules and bus.modules.thermal
    if therm_mod and therm_mod.get_selection_overlay and er.thermal and er.thermal.recoverers then
      for _, rrec in pairs(er.thermal.recoverers) do
        if n >= CURSOR_LIMIT then break end
        if rrec.entity and rrec.entity.valid and rrec.entity.surface_index == sidx and in_range(rrec.entity.position, anchor, radius2) then
          local list = therm_mod.get_selection_overlay(rrec.entity)
          for _, prim in ipairs(list or {}) do push(prim) end
        end
      end
    end
  end

  if is_air and bus.modules and bus.modules.pneumatic and er.pneumatic and er.pneumatic.blowers then
    local pneu_mod = bus.modules.pneumatic
    for _, brec in pairs(er.pneumatic.blowers) do
      if n >= CURSOR_LIMIT then break end
      local e = brec.entity
      if e and e.valid and e.surface_index == sidx and e.force_index == f_idx and in_range(e.position, anchor, radius2) then
        local list = pneu_mod.get_selection_overlay(e)
        for _, prim in ipairs(list or {}) do push(prim) end
      end
    end
  end

  if is_ctrl then
    for _, rec in pairs(er.entities or {}) do
      if n >= CURSOR_LIMIT then break end
      local e = rec.entity
      if e and e.valid and e.surface_index == sidx and e.force_index == f_idx and in_range(e.position, anchor, radius2) then
        local bb = e.selection_box
        local is_c = CONTROL_CURSOR_ITEMS[rec.name]
        push({
          type = "rectangle", left_top = bb.left_top, right_bottom = bb.right_bottom,
          color = is_c and { r = 0.95, g = 0.72, b = 0.30, a = 0.60 } or { r = 0.35, g = 0.86, b = 0.94, a = 0.38 },
          filled = false, width = is_c and 2.2 or 1.5
        })
      end
    end
  end

  trim(objects, n)
end

return M
