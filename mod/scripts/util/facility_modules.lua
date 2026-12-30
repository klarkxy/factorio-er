-- Factorio: Megastructures — Issue #27 (PR-2d): Public-Facility Module Slot & Proxy Reader
-- Reads module effects from:
--   1. Native 2-slot `entity.get_module_inventory()` on assembling-machine public facilities
--      (`er-flywheel`, `er-large-windmill`, `er-blower`, `er-electric-fan`, `er-focusing-lens`, `er-heat-pump`).
--   2. Persistent 2-slot storage proxy `storage.er.facility_modules[unit_number]` on C++ non-crafter
--      public facilities (`er-generator` = electric-energy-interface, `er-thermal-accumulator` = heat-pipe),
--      with full quality-tier effect scaling, Left-Inspector player install/eject actions, and 100%
--      zero-loss / zero-duplication return on player mine, robot mine, or destruction.

local er_storage = require("scripts.util.storage")

local M = {}

M.PROXY_MAX_SLOTS = 2

M.PROXY_ALLOWED_CATEGORIES = {
  ["er-generator"] = {
    ["er-mod-cat-bearing"] = true,
    ["speed"] = true,
    ["efficiency"] = true
  },
  ["er-thermal-accumulator"] = {
    ["er-mod-cat-thermal"] = true,
    ["efficiency"] = true
  }
}

local function get_proxy_map()
  local er = er_storage.get()
  if type(er.facility_modules) ~= "table" then
    er.facility_modules = {}
  end
  return er.facility_modules
end

local function quality_benefit_mult(quality_name)
  if not (quality_name and prototypes and prototypes.quality) then
    return 1.0
  end
  local qp = prototypes.quality[quality_name]
  return (qp and qp.default_multiplier) or 1.0
end

local function add_scaled_module_effect(acc, item_proto, quality_name, count)
  local me = item_proto and item_proto.module_effects
  if not me then return end
  local qmult = quality_benefit_mult(quality_name)
  local n = count or 1

  -- Factorio 2.1 rule: quality scales beneficial module effects; penalties remain unscaled.
  local sp = me.speed or 0
  if sp > 0 then sp = sp * qmult end
  acc.speed = acc.speed + sp * n

  local pr = me.productivity or 0
  if pr > 0 then pr = pr * qmult end
  acc.productivity = acc.productivity + pr * n

  local ql = me.quality or 0
  if ql > 0 then ql = ql * qmult end
  acc.quality = acc.quality + ql * n

  local co = me.consumption or 0
  if co < 0 then co = co * qmult end
  acc.consumption = acc.consumption + co * n

  local po = me.pollution or 0
  if po < 0 then po = po * qmult end
  acc.pollution = acc.pollution + po * n
end

function M.is_proxy_facility(entity_name)
  return M.PROXY_ALLOWED_CATEGORIES[entity_name] ~= nil
end

function M.can_accept_module(entity, module_name)
  if not (entity and entity.valid and module_name) then return false end
  local iproto = prototypes and prototypes.item and prototypes.item[module_name]
  if not (iproto and iproto.type == "module") then return false end

  local proxy_cats = M.PROXY_ALLOWED_CATEGORIES[entity.name]
  if proxy_cats then
    local cat = iproto.category
    return (cat ~= nil and proxy_cats[cat] == true)
  end

  if entity.get_module_inventory then
    local minv = entity.get_module_inventory()
    if minv then
      return minv.can_insert({ name = module_name, count = 1 })
    end
  end
  return false
end

function M.get_effects(entity, unit_number)
  local out = {
    speed = 0,
    consumption = 0,
    productivity = 0,
    pollution = 0,
    quality = 0,
    count = 0,
    max_slots = 0,
    by_name = {},
    items = {}
  }
  local unit = unit_number or (entity and entity.valid and entity.unit_number) or nil

  -- 1. Proxy 2-slot public facility (`er-generator`, `er-thermal-accumulator`)
  if entity and entity.valid and M.PROXY_ALLOWED_CATEGORIES[entity.name] then
    out.max_slots = M.PROXY_MAX_SLOTS
    local list = unit and get_proxy_map()[unit] or nil
    if list then
      for i = 1, #list do
        local entry = list[i]
        local iproto = entry and prototypes.item[entry.name]
        if iproto then
          out.count = out.count + 1
          out.by_name[entry.name] = (out.by_name[entry.name] or 0) + 1
          out.items[#out.items + 1] = { name = entry.name, quality = entry.quality or "normal", count = 1 }
          add_scaled_module_effect(out, iproto, entry.quality or "normal", 1)
        end
      end
    end
    return out
  end

  -- 2. Native `entity.get_module_inventory()` public facility
  if entity and entity.valid and entity.get_module_inventory then
    local minv = entity.get_module_inventory()
    if minv then
      out.max_slots = #minv
      for i = 1, #minv do
        local st = minv[i]
        if st and st.valid_for_read then
          local c = st.count
          local qname = (st.quality and st.quality.name) or "normal"
          out.count = out.count + c
          out.by_name[st.name] = (out.by_name[st.name] or 0) + c
          out.items[#out.items + 1] = { name = st.name, quality = qname, count = c }
          local iproto = prototypes.item[st.name]
          if iproto then
            add_scaled_module_effect(out, iproto, qname, c)
          end
        end
      end
    end
  end

  return out
end

function M.format_summary(fx)
  if not fx or (fx.max_slots or 0) <= 0 then
    return "0 / 0"
  end
  if (fx.count or 0) <= 0 then
    return string.format("0 / %d", fx.max_slots)
  end
  local parts = {}
  local names = {}
  for mname in pairs(fx.by_name or {}) do
    names[#names + 1] = mname
  end
  table.sort(names)
  for i = 1, #names do
    local mname = names[i]
    parts[#parts + 1] = string.format("[item=%s] ×%d", mname, fx.by_name[mname])
  end
  return string.format("%d / %d (%s)", fx.count, fx.max_slots, table.concat(parts, ", "))
end

-- Direct programmatic module installation (used by tests/remote interface and proxy helper)
function M.install_module(entity, module_name, count, quality_name)
  if not (entity and entity.valid and module_name) then return 0 end
  local want = math.max(1, math.floor(tonumber(count) or 1))
  local qname = quality_name or "normal"
  if not (prototypes.quality and prototypes.quality[qname]) then
    qname = "normal"
  end

  local iproto = prototypes.item[module_name]
  if not (iproto and iproto.type == "module") then return 0 end

  local proxy_cats = M.PROXY_ALLOWED_CATEGORIES[entity.name]
  if proxy_cats then
    if not proxy_cats[iproto.category or ""] then
      return 0
    end
    local unit = entity.unit_number
    if not unit then return 0 end
    local pmap = get_proxy_map()
    local list = pmap[unit]
    if not list then
      list = {}
      pmap[unit] = list
    end
    local added = 0
    while added < want and #list < M.PROXY_MAX_SLOTS do
      list[#list + 1] = { name = module_name, quality = qname }
      added = added + 1
    end
    return added
  end

  if entity.get_module_inventory then
    local minv = entity.get_module_inventory()
    if minv then
      return minv.insert({ name = module_name, count = want, quality = qname })
    end
  end
  return 0
end

-- Interactive Left-Inspector installation from player's cursor or main inventory (zero free items!)
function M.install_from_player(entity, player)
  if not (entity and entity.valid and player and player.valid) then return 0 end
  local proxy_cats = M.PROXY_ALLOWED_CATEGORIES[entity.name]
  if not proxy_cats then return 0 end
  local unit = entity.unit_number
  if not unit then return 0 end
  local pmap = get_proxy_map()
  local list = pmap[unit] or {}
  if #list >= M.PROXY_MAX_SLOTS then return 0 end

  -- 1. Check cursor stack first
  local cursor = player.cursor_stack
  if cursor and cursor.valid_for_read then
    local iproto = prototypes.item[cursor.name]
    if iproto and iproto.type == "module" and proxy_cats[iproto.category or ""] then
      local qname = (cursor.quality and cursor.quality.name) or "normal"
      list[#list + 1] = { name = cursor.name, quality = qname }
      pmap[unit] = list
      cursor.count = cursor.count - 1
      return 1
    end
  end

  -- 2. Otherwise pull 1 eligible module from player's main inventory
  local inv = player.get_main_inventory()
  if inv and not inv.is_empty() then
    for slot = 1, #inv do
      local st = inv[slot]
      if st and st.valid_for_read then
        local iproto = prototypes.item[st.name]
        if iproto and iproto.type == "module" and proxy_cats[iproto.category or ""] then
          local mname = st.name
          local qname = (st.quality and st.quality.name) or "normal"
          list[#list + 1] = { name = mname, quality = qname }
          pmap[unit] = list
          st.count = st.count - 1
          return 1
        end
      end
    end
  end

  return 0
end

local function return_or_spill_stack(stack_spec, target_inv, surface, position, force)
  local rem = stack_spec.count or 1
  if rem <= 0 then return 0 end
  if target_inv and target_inv.valid then
    local ins = target_inv.insert({
      name = stack_spec.name,
      count = rem,
      quality = stack_spec.quality or "normal"
    })
    rem = rem - (ins or 0)
  end
  if rem > 0 and surface and surface.valid and position then
    surface.spill_item_stack({
      position = position,
      stack = {
        name = stack_spec.name,
        count = rem,
        quality = stack_spec.quality or "normal"
      },
      enable_looted = true,
      force = force,
      allow_belts = false
    })
    rem = 0
  end
  return (stack_spec.count or 1) - rem
end

local function bounds_center(b)
  if b and b.x1 and b.x2 and b.y1 and b.y2 then
    return { x = (b.x1 + b.x2 + 1) * 0.5, y = (b.y1 + b.y2 + 1) * 0.5 }
  end
  return nil
end

-- Eject all modules from a facility (proxy or native) into player/buffer/ground with 0 loss & 0 duplication
function M.eject_modules(entity, unit_number, target_inv_or_player, surface_override, pos_override)
  local unit = unit_number or (entity and entity.valid and entity.unit_number) or nil
  local target_inv = nil
  if target_inv_or_player and target_inv_or_player.valid then
    if target_inv_or_player.object_name == "LuaPlayer" then
      target_inv = target_inv_or_player.get_main_inventory()
    else
      target_inv = target_inv_or_player
    end
  end

  local erec = (unit and storage and storage.er and storage.er.entities) and storage.er.entities[unit] or nil
  local surf = surface_override
    or (entity and entity.valid and entity.surface)
    or (erec and erec.surface_index and game and game.surfaces[erec.surface_index])
    or (game and game.surfaces[1])
    or nil
  local pos = pos_override
    or (entity and entity.valid and entity.position)
    or (erec and erec.position)
    or (erec and bounds_center(erec.bounds))
    or nil
  local force = (entity and entity.valid and entity.force)
    or (game and game.forces and game.forces["player"])
    or nil
  local total_ejected = 0

  if unit then
    local pmap = get_proxy_map()
    local list = pmap[unit]
    if list and ((target_inv and target_inv.valid) or (surf and surf.valid and pos)) then
      pmap[unit] = nil
      for i = 1, #list do
        total_ejected = total_ejected + return_or_spill_stack(
          { name = list[i].name, count = 1, quality = list[i].quality or "normal" },
          target_inv, surf, pos, force
        )
      end
    end
  end

  if entity and entity.valid and entity.get_module_inventory then
    local minv = entity.get_module_inventory()
    if minv and not minv.is_empty() then
      for slot = 1, #minv do
        local st = minv[slot]
        if st and st.valid_for_read then
          local spec = {
            name = st.name,
            count = st.count,
            quality = (st.quality and st.quality.name) or "normal"
          }
          st.clear()
          total_ejected = total_ejected + return_or_spill_stack(spec, target_inv, surf, pos, force)
        end
      end
    end
  end

  return total_ejected
end

return M
