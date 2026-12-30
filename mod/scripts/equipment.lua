-- Shared Engineering Equipment Runtime (Issue #33):
--   1. Starting engineer loadout (er-starter-suit + 4x solar + pre-charged 20 MJ battery
--      + pre-charged er-starter-roboport + 10 construction bots + 10 repair packs).
--   2. O(active_carriers) 1 Hz handling for er-portable-radar-scanner (chunk charting +
--      mineral patch survey) and er-auto-repair-monitor (conserved repair-pack field
--      maintenance + nearby faulted/tripped machine monitoring & alerts) across both
--      personal armor and mobile grid-equipped vehicles/trains.

local protection = require("scripts.util.protection")

local M = {}
local bus

local SCANNER_COST_J     = 120000 -- 120 kW while actively scanning
local SCANNER_BASE_TILES = 64
local SCANNER_STEP_TILES = 32

local MONITOR_IDLE_J     = 20000  -- 20 kW continuous telemetry draw
local REPAIR_ACTION_J    = 80000  -- 80 kJ per field repair action
local REPAIR_HP_PER_STEP = 150
local DURABILITY_PER_HP  = 0.5    -- 300 durability per pack => 600 HP repaired per pack
local MONITOR_BASE_TILES = 20
local MONITOR_STEP_TILES = 6
local ALERT_COOLDOWN_T   = 1800   -- 30s anti-spam cooldown per faulted entity

function M.bind(runtime_bus)
  bus = runtime_bus
end

local function eq_state()
  return bus.storage.get().equipment
end

local function carrier_key(entity)
  if not (entity and entity.valid) then return nil end
  if entity.type == "character" and entity.player then
    return "player:" .. tostring(entity.player.index)
  end
  return "unit:" .. tostring(entity.unit_number or 0)
end

local function resolve_character(target)
  if type(target) == "number" then
    target = game.get_player(target)
  end
  if not (target and target.valid) then return nil, nil end
  if target.object_name == "LuaPlayer" then
    return (target.character or target.cutscene_character), target
  end
  if target.type == "character" then
    return target, target.player
  end
  return nil, nil
end

function M.equip_starter_loadout(target)
  local character, player = resolve_character(target)
  local holder = character or player
  if not (holder and holder.valid) then return false end

  local armor_inv = holder.get_inventory(defines.inventory.character_armor)
  local main_inv = holder.get_main_inventory()
  if not (armor_inv and armor_inv.is_empty() and prototypes.item["er-starter-suit"]) then
    return false
  end

  local ok_set = armor_inv[1].set_stack({ name = "er-starter-suit", count = 1 })
  local grid = ok_set and armor_inv[1].valid_for_read and armor_inv[1].grid or nil
  if not grid then
    armor_inv.clear()
    return false
  end

  for _, pos in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
    grid.put({ name = "solar-panel-equipment", position = pos })
  end
  local bat = grid.put({ name = "battery-equipment", position = { 2, 0 } })
  if bat then bat.energy = bat.max_energy end
  local port = grid.put({ name = "er-starter-roboport", position = { 3, 0 } })
  if port then port.energy = port.max_energy end
  if not (bat and port) then
    armor_inv.clear()
    return false
  end

  if main_inv then
    for _, item_spec in ipairs({
      { name = "construction-robot", count = 10 },
      { name = "repair-pack", count = 10 }
    }) do
      if prototypes.item[item_spec.name] then
        local cur = main_inv.get_item_count(item_spec.name)
        if cur < item_spec.count then
          main_inv.insert({ name = item_spec.name, count = item_spec.count - cur })
        end
      end
    end
  end

  return true
end

local function try_provision_freeplay_player(player_index)
  local st = eq_state()
  if st.provisioned_players[player_index] then return end
  -- Only auto-equip in Freeplay so custom workshops/test scenarios keep explicit inventories.
  if not remote.interfaces.freeplay then return end
  if M.equip_starter_loadout(player_index) then
    st.provisioned_players[player_index] = true
  end
end

function M.on_player_created(event)
  try_provision_freeplay_player(event.player_index)
end

function M.on_player_joined_game(event)
  try_provision_freeplay_player(event.player_index)
end

function M.on_player_removed(event)
  local st = eq_state()
  st.provisioned_players[event.player_index] = nil
  local key = "player:" .. tostring(event.player_index)
  st.scanner_state[key] = nil
  st.monitor_state[key] = nil
end

function M.register_vehicle(entity)
  if not (entity and entity.valid and entity.unit_number and entity.grid) then return end
  local st = eq_state()
  local uid = entity.unit_number
  if st.vehicles[uid] == entity then return end
  st.vehicles[uid] = entity
  local reg = script.register_on_object_destroyed(entity)
  st.reg_to_unit[reg] = uid
end

function M.unregister_vehicle(unit_number)
  if not unit_number then return end
  local st = eq_state()
  st.vehicles[unit_number] = nil
  st.alert_cooldowns[unit_number] = nil
  local key = "unit:" .. tostring(unit_number)
  st.scanner_state[key] = nil
  st.monitor_state[key] = nil
end

function M.on_removed(_entity, unit_number)
  if unit_number then
    local st = eq_state()
    st.alert_cooldowns[unit_number] = nil
    if st.vehicles[unit_number] then
      M.unregister_vehicle(unit_number)
    end
  end
end

function M.on_object_destroyed(registration_number, useful_id)
  local st = eq_state()
  local uid = st.reg_to_unit[registration_number] or useful_id
  st.reg_to_unit[registration_number] = nil
  if uid and st.vehicles[uid] then
    M.unregister_vehicle(uid)
  end
end

local function collect_carrier_inventories(carrier)
  local invs = {}
  if carrier.type == "character" then
    local inv = carrier.get_main_inventory()
    if inv then invs[#invs + 1] = inv end
    return invs
  end

  for _, inv_id in ipairs({ defines.inventory.car_trunk, defines.inventory.spider_trunk, defines.inventory.cargo_wagon }) do
    if inv_id then
      local inv = carrier.get_inventory(inv_id)
      if inv then invs[#invs + 1] = inv end
    end
  end

  if carrier.type == "locomotive" and carrier.train then
    for _, wagon in ipairs(carrier.train.cargo_wagons or {}) do
      if wagon and wagon.valid then
        local inv = wagon.get_inventory(defines.inventory.cargo_wagon)
        if inv then invs[#invs + 1] = inv end
      end
    end
  end

  return invs
end

local function total_repair_pack_durability(invs)
  local total = 0
  for _, inv in ipairs(invs) do
    for i = 1, #inv do
      local st = inv[i]
      if st and st.valid_for_read and st.name == "repair-pack" then
        local proto_dur = st.prototype.get_durability(st.quality) or 300
        total = total + ((st.count - 1) * proto_dur) + (st.durability or proto_dur)
      end
    end
  end
  return total
end

local function drain_repair_pack_durability(invs, amount)
  local rem = amount
  for _, inv in ipairs(invs) do
    while rem > 1e-6 do
      local pack = inv.find_item_stack("repair-pack")
      if not (pack and pack.valid_for_read) then break end
      local proto_dur = pack.prototype.get_durability(pack.quality) or 300
      local cur_dur = pack.durability or proto_dur
      local step = math.min(rem, cur_dur)
      pack.drain_durability(step)
      rem = rem - step
    end
    if rem <= 1e-6 then break end
  end
end

local function get_carrier_grid(carrier)
  if not (carrier and carrier.valid) then return nil end
  if carrier.grid then return carrier.grid end
  if carrier.type == "character" then
    local armor_inv = carrier.get_inventory(defines.inventory.character_armor)
    if armor_inv and not armor_inv.is_empty() then
      return armor_inv[1].grid
    end
  end
  return nil
end

local function inspect_entity_fault(entity)
  local uid = entity.unit_number
  if not uid then return nil, nil end
  local er = bus.storage.get()
  if not er.entities[uid] then return nil, nil end
  local pstate = protection.get_state(uid)
  if pstate and pstate.tripped then
    return "protective_trip", pstate
  end
  for _, entry in ipairs(bus.module_list or {}) do
    local mod = entry.mod
    if mod ~= M and mod.get_inspector_data then
      local info = mod.get_inspector_data(uid)
      if info then
        if info.status_level == "error" then
          return info.status_text or "error", nil
        end
        return nil, nil
      end
    end
  end
  return nil, nil
end

local function run_scanner(st, key, carrier, scanners, tick)
  for _, eq in ipairs(scanners) do
    eq.energy = math.max(0, eq.energy - SCANNER_COST_J)
  end
  local radius = SCANNER_BASE_TILES + SCANNER_STEP_TILES * (#scanners - 1)
  local pos = carrier.position
  local surface = carrier.surface
  local area = { { pos.x - radius, pos.y - radius }, { pos.x + radius, pos.y + radius } }
  carrier.force.chart(surface, area)

  local prev = st.scanner_state[key]
  local resources = prev and prev.resources or {}
  if (not prev) or (tick - (prev.survey_tick or -9999) >= 300) then
    resources = {}
    local survey_r = math.min(radius, 64)
    local survey_area = { { pos.x - survey_r, pos.y - survey_r }, { pos.x + survey_r, pos.y + survey_r } }
    for _, res in ipairs(surface.find_entities_filtered({ type = "resource", area = survey_area })) do
      resources[res.name] = (resources[res.name] or 0) + (res.amount or 1)
    end
    st.scanner_state[key] = {
      tick = tick,
      survey_tick = tick,
      radius = radius,
      position = { x = pos.x, y = pos.y },
      resources = resources,
      distinct_types = table_size(resources)
    }
  else
    prev.tick = tick
    prev.radius = radius
    prev.position = { x = pos.x, y = pos.y }
  end
end

local function emit_fault_alert(st, force, entity, tick, pstate)
  local uid = entity.unit_number
  if not uid then return end
  local until_tick = st.alert_cooldowns[uid] or 0
  if tick < until_tick then return end
  st.alert_cooldowns[uid] = tick + ALERT_COOLDOWN_T
  local icon = { type = "item", name = "er-auto-repair-monitor" }
  local msg
  if pstate and pstate.tripped then
    msg = {
      "er-protection.monitor-trip-alert",
      entity.localised_name,
      { "er-protection.reason-" .. (pstate.reason_key or "chamber-overtemp") }
    }
  else
    msg = { "er-armor.monitor-alert", entity.localised_name }
  end
  for _, player in pairs(force.connected_players) do
    if player.valid then
      player.add_custom_alert(entity, icon, msg, true)
    end
  end
end

local function run_monitor(st, key, carrier, monitors, tick)
  monitors[1].energy = math.max(0, monitors[1].energy - MONITOR_IDLE_J)
  local radius = MONITOR_BASE_TILES + MONITOR_STEP_TILES * (#monitors - 1)
  local pos = carrier.position
  local area = { { pos.x - radius, pos.y - radius }, { pos.x + radius, pos.y + radius } }
  local nearby = carrier.surface.find_entities_filtered({ area = area, force = carrier.force })

  local max_repairs = 2 * #monitors
  local repaired_count = 0
  local healed_hp = 0
  local fault_count = 0
  local tripped_count = 0
  local first_fault_entity = nil
  local first_fault_pstate = nil
  local last_fault_name = nil
  local mon_idx = 1

  for _, ent in ipairs(nearby) do
    if ent.valid then
      if repaired_count < max_repairs and ent.max_health and ent.max_health > 0 and ent.health < ent.max_health then
        while mon_idx <= #monitors and monitors[mon_idx].energy < REPAIR_ACTION_J do
          mon_idx = mon_idx + 1
        end
        if mon_idx <= #monitors then
          local invs = collect_carrier_inventories(carrier)
          local avail_dur = total_repair_pack_durability(invs)
          if avail_dur > 0 then
            local missing = ent.max_health - ent.health
            local heal = math.min(missing, REPAIR_HP_PER_STEP, avail_dur / DURABILITY_PER_HP)
            if heal > 0 then
              drain_repair_pack_durability(invs, heal * DURABILITY_PER_HP)
              monitors[mon_idx].energy = math.max(0, monitors[mon_idx].energy - REPAIR_ACTION_J)
              ent.health = math.min(ent.max_health, ent.health + heal)
              repaired_count = repaired_count + 1
              healed_hp = healed_hp + heal
            end
          end
        end
      end

      local fault, pstate = inspect_entity_fault(ent)
      if fault then
        fault_count = fault_count + 1
        if pstate and pstate.tripped then
          tripped_count = tripped_count + 1
        end
        if (not first_fault_entity) or (pstate and pstate.tripped and not first_fault_pstate) then
          first_fault_entity = ent
          first_fault_pstate = pstate
          last_fault_name = ent.name
        end
      end
    end
  end

  if first_fault_entity then
    emit_fault_alert(st, carrier.force, first_fault_entity, tick, first_fault_pstate)
  end

  local prev_total = (st.monitor_state[key] and st.monitor_state[key].total_repaired_hp) or 0
  st.monitor_state[key] = {
    tick = tick,
    radius = radius,
    repaired_this_sweep = repaired_count,
    total_repaired_hp = prev_total + healed_hp,
    fault_count = fault_count,
    tripped_count = tripped_count,
    last_fault_name = last_fault_name
  }
end

local function process_carrier(st, carrier, tick)
  local grid = get_carrier_grid(carrier)
  if not grid then return end
  local scanners, monitors = {}, {}
  for _, eq in ipairs(grid.equipment) do
    local name = eq.name
    if name == "er-portable-radar-scanner" and eq.energy >= SCANNER_COST_J then
      scanners[#scanners + 1] = eq
    elseif name == "er-auto-repair-monitor" and eq.energy >= MONITOR_IDLE_J then
      monitors[#monitors + 1] = eq
    end
  end
  if #scanners == 0 and #monitors == 0 then return end
  local key = carrier_key(carrier)
  if not key then return end
  if #scanners > 0 then run_scanner(st, key, carrier, scanners, tick) end
  if #monitors > 0 then run_monitor(st, key, carrier, monitors, tick) end
end

function M.update(tick, _dt)
  local st = eq_state()
  for _, player in pairs(game.connected_players) do
    local ch = player.valid and player.character
    if ch and ch.valid then
      process_carrier(st, ch, tick)
    end
  end
  for uid, veh in pairs(st.vehicles) do
    if veh and veh.valid and veh.grid then
      process_carrier(st, veh, tick)
    else
      M.unregister_vehicle(uid)
    end
  end
end

function M.get_carrier_state(target)
  local st = eq_state()
  local key
  if type(target) == "number" then
    if st.vehicles[target] or st.scanner_state["unit:" .. tostring(target)] or st.monitor_state["unit:" .. tostring(target)] then
      key = "unit:" .. tostring(target)
    elseif game.get_player(target) then
      key = "player:" .. tostring(target)
    else
      key = "unit:" .. tostring(target)
    end
  elseif type(target) == "string" then
    if target:match("^player:%d+$") or target:match("^unit:%d+$") then
      key = target
    end
  elseif type(target) == "table" or type(target) == "userdata" then
    if target.object_name then
      if target.valid then
        if target.object_name == "LuaPlayer" then
          key = "player:" .. tostring(target.index)
        else
          key = carrier_key(target)
        end
      end
    elseif type(target.unit_number) == "number" then
      key = "unit:" .. tostring(target.unit_number)
    elseif type(target.player_index) == "number" and game.get_player(target.player_index) then
      key = "player:" .. tostring(target.player_index)
    end
  end
  if not key then return nil end
  return {
    key = key,
    scanner = st.scanner_state[key],
    monitor = st.monitor_state[key]
  }
end

return M
