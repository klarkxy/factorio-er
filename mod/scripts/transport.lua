-- Factorio: Megastructures — Macro-Transport Runtime Controller (Issue #32)
-- 1. Enforces strict shoreline track & stop isolation between Water-Rails (`er-shipping-lane` /
--    `er-port`) and Land Rails (`rail` / `train-stop`) while supporting shoreline intermodal cranes.
-- 2. Manages Generic Airports (`er-airport`: station name, manual/circuit enable, aircraft limit,
--    priority, telemetry signals, and `er-controls` blueprint persistence).
-- 3. Runs the low-UPS Free-Flight Cargo Aircraft (`er-cargo-aircraft`) state machine
--    (`PARKED` -> `TAKING_OFF` -> `CRUISING` -> `LANDING` -> `PARKED`) and Unified
--    `ScheduleRecord` + `ScheduleInterrupt` dispatcher sharing identical semantics with `LuaSchedule`.

local util = require("util")
local inspector = require("scripts.util.inspector")
local schedule_ui = require("scripts.ui.aircraft_schedule")

local M = {}
local bus

local SLOT_LOCK_ITEM = "er-aircraft-slot-lock"

local WATER_RAILS = {
  ["er-water-straight-rail"]      = true,
  ["er-water-half-diagonal-rail"] = true,
  ["er-water-curved-rail-a"]      = true,
  ["er-water-curved-rail-b"]      = true
}

local LAND_RAILS = {
  ["straight-rail"]        = true,
  ["half-diagonal-rail"]   = true,
  ["curved-rail-a"]        = true,
  ["curved-rail-b"]        = true,
  ["legacy-straight-rail"] = true,
  ["legacy-curved-rail"]   = true
}

local RAIL_DIRECTIONS = {
  defines.rail_direction.front,
  defines.rail_direction.back
}

local RAIL_CONN_DIRS = {
  defines.rail_connection_direction.left,
  defines.rail_connection_direction.straight,
  defines.rail_connection_direction.right
}

-- Flight kinematics constants
local TAKEOFF_TICKS      = 30   -- 0.5 s climb out
local LANDING_TICKS      = 30   -- 0.5 s approach & touchdown
local BASE_CRUISE_SPEED  = 0.75 -- tiles/tick = 162 km/h base (up to ~245 km/h with aviation fuel + overdrive)
local LIMP_SPEED_FACTOR  = 0.35 -- low-efficiency limp-home speed when out of fuel mid-flight
local FLIGHT_POWER_WATTS = 2.4e6 -- 2.4 MW nominal burner consumption while airborne
local PAD_SNAP_RADIUS    = 3.4  -- auto-dock radius onto an er-airport pad

-- ============================================================================
-- Storage Helpers
-- ============================================================================
local function tr_store()
  local er = bus.storage.get()
  if type(er.transport) ~= "table" then
    er.transport = {}
  end
  local tr = er.transport
  tr.ports          = tr.ports or {}
  tr.ships          = tr.ships or {}
  tr.airports       = tr.airports or {}
  tr.aircraft       = tr.aircraft or {}
  tr.active_flights = tr.active_flights or {}
  return tr
end

-- ============================================================================
-- 1. Shoreline Rail & Stop Isolation Guard (Called on Build Events, 0 Tick Cost)
-- ============================================================================
local function refund_rejected_build(entity, event, msg_key)
  local surface = entity.surface
  local pos = entity.position
  local proto = entity.prototype
  local items = proto.items_to_place_this
  local item_spec = items and items[1]
  local ev_name = event and event.name
  local should_refund = (ev_name == defines.events.on_built_entity or ev_name == defines.events.on_robot_built_entity)

  if event and event.player_index then
    local player = game.get_player(event.player_index)
    if player and player.valid then
      player.create_local_flying_text{
        text = { msg_key },
        position = pos,
        color = { r = 1.0, g = 0.45, b = 0.30 }
      }
      if should_refund and item_spec then
        local inserted = player.insert({ name = item_spec.name, count = item_spec.count or 1 })
        local rem = (item_spec.count or 1) - inserted
        if rem > 0 then
          surface.spill_item_stack{ position = pos, stack = { name = item_spec.name, count = rem }, enable_looted = true }
        end
      end
      entity.destroy()
      return
    end
  end

  if should_refund and item_spec then
    surface.spill_item_stack{
      position = pos,
      stack = { name = item_spec.name, count = item_spec.count or 1 },
      enable_looted = true,
      force = entity.force
    }
  end
  entity.destroy()
end

local function handle_shoreline_violation(entity, event, msg_key, check_still_invalid)
  local ev_name = event and event.name
  if (ev_name == defines.events.on_player_rotated_entity or ev_name == defines.events.on_player_flipped_entity)
    and event.previous_direction ~= nil then
    entity.direction = event.previous_direction
    if not check_still_invalid() then
      if event.player_index then
        local player = game.get_player(event.player_index)
        if player and player.valid then
          player.create_local_flying_text{
            text = { msg_key },
            position = entity.position,
            color = { r = 1.0, g = 0.45, b = 0.30 }
          }
        end
      end
      return true
    end
  end
  refund_rejected_build(entity, event, msg_key)
  return true
end

function M.guard_rail_build(entity, event)
  if not (entity and entity.valid) then return true end
  local name = entity.name
  local is_water_rail = WATER_RAILS[name] == true
  local is_land_rail  = LAND_RAILS[name] == true

  if is_water_rail or is_land_rail then
    local function has_cross_rail()
      for i = 1, #RAIL_DIRECTIONS do
        local rd = RAIL_DIRECTIONS[i]
        for j = 1, #RAIL_CONN_DIRS do
          local cd = RAIL_CONN_DIRS[j]
          local neighbor = entity.get_connected_rail{ rail_direction = rd, rail_connection_direction = cd }
          if neighbor and neighbor.valid then
            if (is_water_rail and LAND_RAILS[neighbor.name]) or (is_land_rail and WATER_RAILS[neighbor.name]) then
              return true
            end
          end
        end
      end
      return false
    end
    if has_cross_rail() then
      return handle_shoreline_violation(entity, event, "er-transport-ui.err-rail-shoreline-merge", has_cross_rail)
    end
    return true -- Handled: rail segments are never stored in `er.entities`
  end

  -- Prevent land `train-stop` from snapping onto a water shipping lane, and `er-port` from snapping onto a land rail
  if name == "train-stop" then
    local function stop_on_water()
      local cr = entity.connected_rail
      return cr ~= nil and cr.valid and WATER_RAILS[cr.name] == true
    end
    if stop_on_water() then
      return handle_shoreline_violation(entity, event, "er-transport-ui.err-train-stop-on-waterway", stop_on_water)
    end
  elseif name == "er-port" then
    local function port_on_land()
      local cr = entity.connected_rail
      return cr ~= nil and cr.valid and LAND_RAILS[cr.name] == true
    end
    if port_on_land() then
      return handle_shoreline_violation(entity, event, "er-transport-ui.err-port-on-land-rail", port_on_land)
    end
  end

  return false
end

-- ============================================================================
-- 2. Circuit Condition & Signal Evaluation Helpers
-- ============================================================================
local function compare_values(lhs, comp, rhs)
  local c = comp or "<"
  if c == "<" then return lhs < rhs
  elseif c == "<=" or c == "≤" then return lhs <= rhs
  elseif c == "=" or c == "==" then return lhs == rhs
  elseif c == ">=" or c == "≥" then return lhs >= rhs
  elseif c == ">" then return lhs > rhs
  elseif c == "!=" or c == "≠" then return lhs ~= rhs
  end
  return lhs < rhs
end

local function normalize_signal_id(sig)
  if type(sig) == "string" then
    return { type = "item", name = sig }
  elseif type(sig) == "table" and sig.name then
    return {
      type = sig.type or "item",
      name = sig.name,
      quality = sig.quality
    }
  end
  return nil
end

local function read_entity_circuit_signal(entity, sig)
  if not (entity and entity.valid and sig and sig.name) then return 0 end
  local sid = { type = sig.type or "item", name = sig.name }
  if sig.quality then sid.quality = sig.quality end
  local total = 0
  local red = entity.get_circuit_network(defines.wire_connector_id.circuit_red)
  if red then total = total + (red.get_signal(sid) or 0) end
  local green = entity.get_circuit_network(defines.wire_connector_id.circuit_green)
  if green then total = total + (green.get_signal(sid) or 0) end
  return total
end

local function evaluate_circuit_condition_on_entity(entity, cond)
  if type(cond) ~= "table" then return false end
  local first = normalize_signal_id(cond.first_signal or cond.item)
  if not first then return false end
  local lhs = read_entity_circuit_signal(entity, first)
  local second = normalize_signal_id(cond.second_signal)
  local rhs = second and read_entity_circuit_signal(entity, second) or (tonumber(cond.constant) or 0)
  return compare_values(lhs, cond.comparator or ">", rhs)
end

-- ============================================================================
-- 3. Generic Airport (`er-airport`) Management
-- ============================================================================
local function sync_parked_units(ap)
  local tr = tr_store()
  ap.parked_units = ap.parked_units or {}
  if ap.parked_unit and not ap.parked_units[ap.parked_unit] then
    ap.parked_units[ap.parked_unit] = true
  end
  local first_id = nil
  for uid in pairs(ap.parked_units) do
    local ac = tr.aircraft[uid]
    if ac and ac.entity and ac.entity.valid and ac.parked_airport == ap.unit_number then
      if not first_id or uid < first_id then first_id = uid end
    else
      ap.parked_units[uid] = nil
    end
  end
  ap.parked_unit = first_id
  return first_id
end

local function sync_airport_combinator_outputs(ap)
  local ent = ap.entity
  if not (ent and ent.valid) then return end
  local cb = ent.get_or_create_control_behavior()
  if not cb then return end

  if ap.output_signals == false then
    cb.enabled = false
    return
  end

  cb.enabled = true
  local sec = cb.sections[1] or cb.add_section()
  if not sec then return end

  local res_count = M.get_airport_reservation_count(ap)
  local parked_id = sync_parked_units(ap) or 0

  -- Mirror vanilla train-stop signals: signal-C = aircraft count, signal-T = parked aircraft ID
  -- Suppress self-emitted signal if the airport reads it on first_signal, second_signal, or limit_signal
  local cc_sig1 = ap.circuit_enable and ap.circuit_condition and ap.circuit_condition.first_signal and ap.circuit_condition.first_signal.name
  local cc_sig2 = ap.circuit_enable and ap.circuit_condition and ap.circuit_condition.second_signal and ap.circuit_condition.second_signal.name
  local lim_sig = ap.use_circuit_limit and ap.limit_signal and ap.limit_signal.name

  if res_count > 0 and cc_sig1 ~= "signal-C" and cc_sig2 ~= "signal-C" and lim_sig ~= "signal-C" then
    sec.set_slot(1, { value = { type = "virtual", name = "signal-C", quality = "normal" }, min = res_count })
  else
    sec.clear_slot(1)
  end

  if parked_id > 0 and cc_sig1 ~= "signal-T" and cc_sig2 ~= "signal-T" and lim_sig ~= "signal-T" then
    sec.set_slot(2, { value = { type = "virtual", name = "signal-T", quality = "normal" }, min = parked_id })
  else
    sec.clear_slot(2)
  end
end

function M.get_airport_reservation_count(ap)
  local tr = tr_store()
  local count = 0
  for ac_unit in pairs(ap.reservations or {}) do
    local ac = tr.aircraft[ac_unit]
    if ac and ac.entity and ac.entity.valid and (ac.parked_airport == ap.unit_number or ac.target_airport == ap.unit_number) then
      count = count + 1
    else
      ap.reservations[ac_unit] = nil
    end
  end
  return count
end

function M.get_airport_effective_limit(ap)
  if ap.use_circuit_limit then
    local sig = ap.limit_signal or { type = "virtual", name = "signal-L" }
    local val = read_entity_circuit_signal(ap.entity, sig)
    return math.max(0, val)
  end
  return ap.aircraft_limit
end

function M.is_airport_enabled(ap)
  if not (ap and ap.entity and ap.entity.valid) then
    return false, "invalid"
  end
  if ap.enabled == false then
    return false, "disabled"
  end
  if ap.circuit_enable then
    local has_wire = (ap.entity.get_circuit_network(defines.wire_connector_id.circuit_red) ~= nil)
      or (ap.entity.get_circuit_network(defines.wire_connector_id.circuit_green) ~= nil)
    if has_wire and not evaluate_circuit_condition_on_entity(ap.entity, ap.circuit_condition) then
      return false, "circuit_disabled"
    end
  end
  return true, nil
end

function M.is_airport_open(ap, requesting_aircraft_unit)
  local en_ok, reason = M.is_airport_enabled(ap)
  if not en_ok then return false, reason end

  -- Physical pad occupancy: if another aircraft is already parked or landing on this single 6x6 pad,
  -- apply limit >= 1 default pad capacity or explicit limit
  local eff_limit = M.get_airport_effective_limit(ap)
  local count = M.get_airport_reservation_count(ap)
  if requesting_aircraft_unit and ap.reservations and ap.reservations[requesting_aircraft_unit] then
    count = math.max(0, count - 1)
  end

  -- A physical 6x6 pad also defaults to holding 1 aircraft unless player explicitly raises aircraft_limit
  local cap = eff_limit
  if cap == nil then cap = 1 end
  if count >= cap then
    return false, "full"
  end
  return true, nil
end

function M.on_airport_updated(ap)
  if not ap then return end
  sync_airport_combinator_outputs(ap)
end

function M.get_station_names(surface_index, force_name)
  local tr = tr_store()
  local seen, out = {}, {}
  for _, ap in pairs(tr.airports) do
    if ap.entity and ap.entity.valid and ap.surface_index == surface_index
      and (not force_name or ap.entity.force.name == force_name)
      and type(ap.station_name) == "string" and ap.station_name ~= "" then
      if not seen[ap.station_name] then
        seen[ap.station_name] = true
        out[#out + 1] = ap.station_name
      end
    end
  end
  table.sort(out)
  return out
end

-- Find best open airport matching `station_name`; returns `(best_ap, fail_status)`
-- where `fail_status` is `"no_station"`, `"destination_disabled"`, or `"destination_full"`.
local function find_best_airport(ac, station_name)
  if type(station_name) ~= "string" or station_name == "" then
    return nil, "no_station"
  end
  local tr = tr_store()
  local ent = ac.entity
  local sidx = ent.surface_index
  local fname = ent.force.name
  local pos = ent.position

  local any_matching = false
  local any_enabled = false
  local best_ap = nil
  local best_prio = -1
  local best_d2 = math.huge

  for _, ap in pairs(tr.airports) do
    if ap.entity and ap.entity.valid and ap.surface_index == sidx
      and ap.entity.force.name == fname and ap.station_name == station_name then
      any_matching = true
      local en_ok = M.is_airport_enabled(ap)
      if en_ok then
        any_enabled = true
        local open_ok = M.is_airport_open(ap, ac.unit_number)
        if open_ok then
          local prio = ap.priority or 50
          local dx = ap.entity.position.x - pos.x
          local dy = ap.entity.position.y - pos.y
          local d2 = dx * dx + dy * dy
          if prio > best_prio or (prio == best_prio and d2 < best_d2) then
            best_ap = ap
            best_prio = prio
            best_d2 = d2
          end
        end
      end
    end
  end

  if best_ap then
    return best_ap, nil
  end
  if not any_matching then
    return nil, "no_station"
  elseif not any_enabled then
    return nil, "destination_disabled"
  else
    return nil, "destination_full"
  end
end

-- ============================================================================
-- 4. Cargo Aircraft Slot Filtering, Inventory Fingerprinting & Schedule Engine
-- ============================================================================
function M.get_aircraft_active_slots(entity)
  local trunk = entity and entity.valid and entity.get_inventory(defines.inventory.car_trunk)
  if not trunk then return 0, 0 end
  local total = #trunk
  local active = 0
  for i = 1, total do
    local f = trunk.get_filter(i)
    local fname = type(f) == "table" and f.name or f
    if fname ~= SLOT_LOCK_ITEM then
      active = active + 1
    end
  end
  return active, total
end

function M.set_aircraft_active_slots(entity, active_count)
  local trunk = entity and entity.valid and entity.get_inventory(defines.inventory.car_trunk)
  if not trunk then return false end
  local total = #trunk
  local target = math.max(0, math.min(total, math.floor(tonumber(active_count) or total)))
  for i = 1, total do
    local f = trunk.get_filter(i)
    local fname = type(f) == "table" and f.name or f
    if i <= target then
      if fname == SLOT_LOCK_ITEM then
        trunk.set_filter(i, nil)
      end
    else
      if not trunk[i].valid_for_read and fname == nil then
        trunk.set_filter(i, SLOT_LOCK_ITEM)
      end
    end
  end
  return true
end

local function compute_activity_signature(entity)
  if not (entity and entity.valid) then return "0" end
  local parts = { tostring(math.floor(entity.health + 0.5)) }
  local trunk = entity.get_inventory(defines.inventory.car_trunk)
  if trunk then
    for _, row in ipairs(trunk.get_contents()) do
      parts[#parts + 1] = (row.name or "") .. ":" .. (row.quality or "") .. ":" .. tostring(row.count or 0)
    end
  end
  parts[#parts + 1] = "|F|"
  local fuel = entity.get_inventory(defines.inventory.fuel)
  if fuel then
    for _, row in ipairs(fuel.get_contents()) do
      parts[#parts + 1] = (row.name or "") .. ":" .. (row.quality or "") .. ":" .. tostring(row.count or 0)
    end
  end
  return table.concat(parts, ";")
end

local function update_aircraft_activity(ac, tick)
  local sig = compute_activity_signature(ac.entity)
  if sig ~= ac.last_activity_sig then
    ac.last_activity_sig = sig
    ac.last_activity_tick = tick
  end
end

local function count_inventory_matching(inv, sig)
  if not inv then return 0 end
  if not (sig and sig.name) then
    local total = 0
    for _, row in ipairs(inv.get_contents()) do
      if row.name ~= SLOT_LOCK_ITEM then
        total = total + (row.count or 0)
      end
    end
    return total
  end
  if sig.quality then
    return inv.get_item_count({ name = sig.name, quality = sig.quality })
  end
  return inv.get_item_count(sig.name)
end

local function is_trunk_full(trunk)
  if not trunk then return true end
  for i = 1, #trunk do
    local f = trunk.get_filter(i)
    local fname = type(f) == "table" and f.name or f
    if fname ~= SLOT_LOCK_ITEM then
      local stack = trunk[i]
      if not stack.valid_for_read then
        return false
      end
      if stack.count < stack.prototype.stack_size then
        return false
      end
    end
  end
  return true
end

local function is_trunk_empty(trunk)
  if not trunk then return true end
  for i = 1, #trunk do
    local f = trunk.get_filter(i)
    local fname = type(f) == "table" and f.name or f
    if fname ~= SLOT_LOCK_ITEM then
      if trunk[i].valid_for_read and trunk[i].count > 0 then
        return false
      end
    end
  end
  return true
end

local function is_fuel_full(fuel_inv)
  if not fuel_inv or #fuel_inv == 0 then return true end
  for i = 1, #fuel_inv do
    local stack = fuel_inv[i]
    if not stack.valid_for_read or stack.count < stack.prototype.stack_size then
      return false
    end
  end
  return true
end

function M.is_single_condition_met(ac, wc, tick)
  if type(wc) ~= "table" then return true end
  local ent = ac.entity
  if not (ent and ent.valid) then return false end
  local ctype = wc.type or "full"
  local trunk = ent.get_inventory(defines.inventory.car_trunk)
  local fuel_inv = ent.get_inventory(defines.inventory.fuel)

  if ctype == "full" then
    return is_trunk_full(trunk)
  elseif ctype == "empty" then
    return is_trunk_empty(trunk)
  elseif ctype == "not_empty" then
    return not is_trunk_empty(trunk)
  elseif ctype == "time" or ctype == "time_passed" then
    local arrived = ac.arrived_tick or tick
    return (tick - arrived) >= (tonumber(wc.ticks) or 0)
  elseif ctype == "inactivity" then
    update_aircraft_activity(ac, tick)
    local last = ac.last_activity_tick or tick
    return (tick - last) >= (tonumber(wc.ticks) or 0)
  elseif ctype == "item_count" then
    local cc = wc.condition or {}
    local sig = normalize_signal_id(cc.first_signal or cc.item)
    local lhs = count_inventory_matching(trunk, sig)
    local second = normalize_signal_id(cc.second_signal)
    local rhs = second and count_inventory_matching(trunk, second) or (tonumber(cc.constant) or 0)
    return compare_values(lhs, cc.comparator or ">=", rhs)
  elseif ctype == "fuel_item_count_all" or ctype == "fuel_item_count_any" then
    local cc = wc.condition or {}
    local sig = normalize_signal_id(cc.first_signal or cc.item)
    local lhs = count_inventory_matching(fuel_inv, sig)
    local rhs = tonumber(cc.constant) or 0
    return compare_values(lhs, cc.comparator or "<", rhs)
  elseif ctype == "fuel_full" then
    return is_fuel_full(fuel_inv)
  elseif ctype == "circuit" or ctype == "circuit_condition" then
    local ap = ac.parked_airport and tr_store().airports[ac.parked_airport]
    if not (ap and ap.entity and ap.entity.valid) then return false end
    return evaluate_circuit_condition_on_entity(ap.entity, wc.condition)
  elseif ctype == "passenger_present" then
    return (ent.get_driver() ~= nil) or (ent.get_passenger() ~= nil)
  elseif ctype == "passenger_not_present" then
    return (ent.get_driver() == nil) and (ent.get_passenger() == nil)
  elseif ctype == "specific_destination_full" then
    local target_ap = find_best_airport(ac, wc.station)
    return target_ap == nil
  elseif ctype == "specific_destination_not_full" then
    local target_ap = find_best_airport(ac, wc.station)
    return target_ap ~= nil
  elseif ctype == "destination_full_or_no_path" then
    local rec = ac.schedule.records[ac.schedule.current]
    if not rec then return false end
    local target_ap = find_best_airport(ac, rec.station)
    return target_ap == nil
  elseif ctype == "at_station" then
    local ap = ac.parked_airport and tr_store().airports[ac.parked_airport]
    return ap ~= nil and ap.station_name == wc.station
  elseif ctype == "not_at_station" then
    local ap = ac.parked_airport and tr_store().airports[ac.parked_airport]
    return ap == nil or ap.station_name ~= wc.station
  elseif ctype == "damage_taken" then
    local base_hp = ac.arrived_health or ent.max_health
    local lost = math.max(0, base_hp - ent.health)
    return lost >= (tonumber(wc.damage) or 1)
  end

  return false
end

-- Exact Factorio DNF (`AND` binds tighter than `OR`) evaluation over a condition array.
-- `empty_default` is `true` for record `wait_conditions` and `false` for `interrupt.conditions`.
local function evaluate_conditions_dnf(ac, conditions, tick, empty_default)
  if type(conditions) ~= "table" or #conditions == 0 then
    return empty_default
  end
  local clause_val = M.is_single_condition_met(ac, conditions[1], tick)
  for i = 2, #conditions do
    local cond = conditions[i]
    local val = M.is_single_condition_met(ac, cond, tick)
    if cond.compare_type == "or" then
      if clause_val then return true end
      clause_val = val
    else
      clause_val = clause_val and val
    end
  end
  return clause_val
end

local function normalize_condition(wc)
  if type(wc) ~= "table" then return { type = "full", compare_type = "and" } end
  local copy = table.deepcopy(wc)
  copy.type = copy.type or "full"
  copy.compare_type = (copy.compare_type == "or") and "or" or "and"
  if copy.condition and type(copy.condition) == "table" then
    if copy.condition.first_signal then
      copy.condition.first_signal = normalize_signal_id(copy.condition.first_signal)
    elseif copy.condition.item then
      copy.condition.first_signal = normalize_signal_id(copy.condition.item)
      copy.condition.item = nil
    end
    if copy.condition.second_signal then
      copy.condition.second_signal = normalize_signal_id(copy.condition.second_signal)
    end
    copy.condition.comparator = copy.condition.comparator or "<"
    if copy.condition.constant ~= nil then
      copy.condition.constant = tonumber(copy.condition.constant) or 0
    end
  end
  if copy.ticks ~= nil then
    copy.ticks = math.max(0, math.floor(tonumber(copy.ticks) or 0))
  end
  return copy
end

local function normalize_record(rec)
  local wcs = {}
  for i, wc in ipairs(rec.wait_conditions or {}) do
    wcs[i] = normalize_condition(wc)
  end
  return {
    station = tostring(rec.station or ""),
    wait_conditions = wcs,
    temporary = rec.temporary == true,
    created_by_interrupt = rec.created_by_interrupt == true,
    interrupt_name = rec.interrupt_name
  }
end

local function normalize_schedule(raw)
  local t = type(raw) == "table" and raw or {}
  local records = {}
  for i, r in ipairs(t.records or {}) do
    if type(r) == "table" then
      records[#records + 1] = normalize_record(r)
    end
  end
  local interrupts = {}
  for _, intr in ipairs(t.interrupts or {}) do
    if type(intr) == "table" then
      local conds = {}
      for idx, c in ipairs(intr.conditions or {}) do
        conds[idx] = normalize_condition(c)
      end
      local tgts = {}
      for idx, tr in ipairs(intr.targets or {}) do
        tgts[idx] = normalize_record(tr)
      end
      interrupts[#interrupts + 1] = {
        name = tostring(intr.name or ("Interrupt " .. tostring(#interrupts + 1))),
        inside_interrupt = intr.inside_interrupt == true,
        conditions = conds,
        targets = tgts
      }
    end
  end

  local paused
  if t.paused ~= nil then
    paused = (t.paused == true)
  elseif t.manual_mode ~= nil then
    paused = (t.manual_mode == true)
  else
    paused = (#records == 0)
  end

  local current = math.floor(tonumber(t.current) or 1)
  if #records == 0 then
    current = 1
  else
    current = math.max(1, math.min(#records, current))
  end

  return {
    current = current,
    paused = paused,
    tick_of_last_schedule_change = game and game.tick or 0,
    records = records,
    interrupts = interrupts
  }
end

-- ============================================================================
-- 5. Burner Fuel & Equipment Grid Speed Modifiers + Flight State Machine
-- ============================================================================
local function aircraft_has_any_fuel(entity)
  local burner = entity.burner
  if not burner then return true end
  if (burner.remaining_burning_fuel or 0) > 0 then return true end
  local fuel_inv = entity.get_inventory(defines.inventory.fuel)
  return fuel_inv ~= nil and not fuel_inv.is_empty()
end

local function consume_flight_fuel(entity, joules)
  local burner = entity.burner
  if not burner then return true, 1.0 end
  local fuel_inv = entity.get_inventory(defines.inventory.fuel)
  local burnt_inv = entity.get_inventory(defines.inventory.burnt_result)

  local needed = joules
  while needed > 0 do
    local rem = burner.remaining_burning_fuel or 0
    if rem > needed then
      burner.remaining_burning_fuel = rem - needed
      local cur = burner.currently_burning
      local proto = cur and (cur.name and cur or prototypes.item[cur]) or nil
      local mult = (proto and proto.fuel_top_speed_multiplier) or 1.0
      return true, mult
    end

    needed = needed - rem
    burner.remaining_burning_fuel = 0

    -- Pull next fuel item from fuel inventory
    local pulled = false
    if fuel_inv then
      for i = 1, #fuel_inv do
        local stack = fuel_inv[i]
        if stack.valid_for_read and stack.count > 0 then
          local fproto = stack.prototype
          if (fproto.fuel_value or 0) > 0 then
            if fproto.burnt_result and burnt_inv then
              burnt_inv.insert({ name = fproto.burnt_result.name, count = 1 })
            end
            burner.currently_burning = fproto.name
            burner.remaining_burning_fuel = fproto.fuel_value
            stack.count = stack.count - 1
            pulled = true
            break
          end
        end
      end
    end

    if not pulled then
      return false, LIMP_SPEED_FACTOR
    end
  end

  local cur = burner.currently_burning
  local proto = cur and (cur.name and cur or prototypes.item[cur]) or nil
  return true, (proto and proto.fuel_top_speed_multiplier) or 1.0
end

local function get_grid_speed_multiplier(entity)
  local grid = entity.grid
  if not grid then return 1.0 end
  local bonus = 0.0
  for _, eq in ipairs(grid.equipment) do
    if eq.valid and eq.name == "er-vehicle-overdrive" and (eq.energy or 0) > 0 then
      bonus = bonus + 0.25
    elseif eq.valid and eq.type == "movement-bonus-equipment" and (eq.energy or 0) > 0 then
      bonus = bonus + (eq.prototype.movement_bonus or 0) * 0.5
    end
  end
  return 1.0 + math.min(1.0, bonus)
end

local function destroy_shadow_render(ac)
  if ac.shadow_render and ac.shadow_render.valid then
    ac.shadow_render.destroy()
  end
  ac.shadow_render = nil
end

local function sync_flight_shadow(ac, pos, altitude)
  if altitude <= 0.01 then
    destroy_shadow_render(ac)
    return
  end
  local sx = pos.x + 1.85 * altitude
  local sy = pos.y + 1.55 * altitude
  local rad = 1.45 - 0.20 * altitude
  if not (ac.shadow_render and ac.shadow_render.valid) then
    ac.shadow_render = rendering.draw_circle{
      color = { r = 0, g = 0, b = 0, a = 0.22 },
      radius = rad,
      filled = true,
      target = { x = sx, y = sy },
      surface = ac.entity.surface,
      render_layer = "ground-layer-1"
    }
  else
    ac.shadow_render.target = { x = sx, y = sy }
    ac.shadow_render.radius = rad
  end
end

local function release_airport_reservations(ac)
  local tr = tr_store()
  if ac.parked_airport then
    local pap = tr.airports[ac.parked_airport]
    if pap then
      if pap.parked_units then pap.parked_units[ac.unit_number] = nil end
      if pap.parked_unit == ac.unit_number then pap.parked_unit = nil end
      if pap.reservations then pap.reservations[ac.unit_number] = nil end
      ac.parked_airport = nil
      sync_airport_combinator_outputs(pap)
    else
      ac.parked_airport = nil
    end
  end
  if ac.target_airport then
    local tap = tr.airports[ac.target_airport]
    if tap then
      if tap.reservations then tap.reservations[ac.unit_number] = nil end
      sync_airport_combinator_outputs(tap)
    end
    ac.target_airport = nil
  end
end

local function park_aircraft_at_airport(ac, ap, tick)
  local tr = tr_store()
  release_airport_reservations(ac)
  destroy_shadow_render(ac)

  ac.state = "PARKED"
  ac.altitude = 0.0
  ac.status_reason = nil
  tr.active_flights[ac.unit_number] = nil

  if ap and ap.entity and ap.entity.valid then
    ac.entity.teleport(ap.entity.position)
    ac.entity.speed = 0
    ac.parked_airport = ap.unit_number
    ap.parked_units = ap.parked_units or {}
    ap.parked_units[ac.unit_number] = true
    ap.parked_unit = ac.unit_number
    ap.reservations = ap.reservations or {}
    ap.reservations[ac.unit_number] = true
    sync_airport_combinator_outputs(ap)
  else
    ac.entity.speed = 0
  end

  ac.arrived_tick = tick
  ac.arrived_health = ac.entity.health
  ac.last_activity_sig = compute_activity_signature(ac.entity)
  ac.last_activity_tick = tick
end

local function begin_flight_to_airport(ac, target_ap, tick)
  local tr = tr_store()
  if not aircraft_has_any_fuel(ac.entity) then
    ac.status_reason = "no_fuel"
    return false
  end

  -- Release current parked pad and reserve destination pad
  if ac.parked_airport then
    local pap = tr.airports[ac.parked_airport]
    ac.origin_airport = ac.parked_airport
    ac.parked_airport = nil
    if pap then
      if pap.parked_units then pap.parked_units[ac.unit_number] = nil end
      if pap.parked_unit == ac.unit_number then pap.parked_unit = nil end
      if pap.reservations then pap.reservations[ac.unit_number] = nil end
      sync_airport_combinator_outputs(pap)
    end
  end

  ac.target_airport = target_ap.unit_number
  ac.target_station_name = target_ap.station_name
  target_ap.reservations = target_ap.reservations or {}
  target_ap.reservations[ac.unit_number] = true
  sync_airport_combinator_outputs(target_ap)

  ac.state = "TAKING_OFF"
  ac.phase_start_tick = tick
  ac.altitude = 0.02
  ac.status_reason = nil
  tr.active_flights[ac.unit_number] = ac
  return true
end

local function airport_has_other_parked_aircraft(ap, exclude_unit)
  sync_parked_units(ap)
  for uid in pairs(ap.parked_units) do
    if uid ~= exclude_unit then
      return true
    end
  end
  return false
end

local function try_snap_to_nearby_airport(ac, tick)
  if ac.parked_airport or ac.state ~= "PARKED" then return end
  local ent = ac.entity
  if not (ent and ent.valid) then return end
  local tr = tr_store()
  local pos = ent.position
  for _, ap in pairs(tr.airports) do
    if ap.entity and ap.entity.valid and ap.surface_index == ent.surface_index and ap.entity.force == ent.force then
      local dx = ap.entity.position.x - pos.x
      local dy = ap.entity.position.y - pos.y
      if (dx * dx + dy * dy) <= (PAD_SNAP_RADIUS * PAD_SNAP_RADIUS) then
        if not airport_has_other_parked_aircraft(ap, ac.unit_number) then
          park_aircraft_at_airport(ac, ap, tick)
          return
        end
      end
    end
  end
end

local function try_trigger_interrupt(ac, tick, inside_existing_interrupt)
  local sched = ac.schedule
  local interrupts = sched.interrupts
  if type(interrupts) ~= "table" or #interrupts == 0 then
    return false
  end

  for _, intr in ipairs(interrupts) do
    if (not inside_existing_interrupt) or (intr.inside_interrupt == true) then
      if type(intr.targets) == "table" and #intr.targets > 0 then
        if evaluate_conditions_dnf(ac, intr.conditions, tick, false) then
          if not aircraft_has_any_fuel(ac.entity) then
            ac.status_reason = "no_fuel"
            return false
          end
          -- Verify first target station has an open airport before committing interrupt
          local first_station = intr.targets[1].station
          local target_ap, fail_reason = find_best_airport(ac, first_station)
          if target_ap then
            local prev_current = sched.current
            local insert_at = math.min(#sched.records + 1, sched.current + 1)
            local inserted = #intr.targets
            for t_idx = 1, inserted do
              local temp_rec = normalize_record(intr.targets[t_idx])
              temp_rec.temporary = true
              temp_rec.created_by_interrupt = true
              temp_rec.interrupt_name = intr.name
              table.insert(sched.records, insert_at + (t_idx - 1), temp_rec)
            end
            sched.current = insert_at
            if not begin_flight_to_airport(ac, target_ap, tick) then
              for _ = 1, inserted do
                table.remove(sched.records, insert_at)
              end
              sched.current = prev_current
              return false
            end
            sched.tick_of_last_schedule_change = tick
            schedule_ui.refresh_for_unit(ac.unit_number, M)
            return true
          else
            ac.status_reason = fail_reason
          end
        end
      end
    end
  end
  return false
end

local function reconcile_parked_pad_contact(ac, tick)
  local ent = ac.entity
  if not (ent and ent.valid) then return nil end
  local tr = tr_store()
  if ac.parked_airport then
    local pap = tr.airports[ac.parked_airport]
    local still_on_pad = false
    if pap and pap.entity and pap.entity.valid and pap.surface_index == ent.surface_index then
      local dx = pap.entity.position.x - ent.position.x
      local dy = pap.entity.position.y - ent.position.y
      still_on_pad = (dx * dx + dy * dy) <= (PAD_SNAP_RADIUS * PAD_SNAP_RADIUS)
    end
    if not still_on_pad then
      release_airport_reservations(ac)
      ac.waiting_departure = false
      try_snap_to_nearby_airport(ac, tick)
    end
  end
  return ac.parked_airport and tr.airports[ac.parked_airport] or nil
end

local function evaluate_parked_aircraft(ac, tick)
  local ent = ac.entity
  if not (ent and ent.valid) then return end
  update_aircraft_activity(ac, tick)

  local parked_ap = reconcile_parked_pad_contact(ac, tick)
  if ent.get_driver() ~= nil and math.abs(ent.speed or 0) > 0.005 then
    ac.status_reason = "manual"
    return
  end

  local sched = ac.schedule
  if sched.paused then
    ac.status_reason = "manual"
    return
  end
  if #sched.records == 0 then
    ac.status_reason = "no_schedule"
    return
  end

  if sched.current < 1 or sched.current > #sched.records then
    sched.current = 1
  end

  local cur_rec = sched.records[sched.current]

  -- Case 1: Not currently parked at the scheduled station (e.g. freshly placed or redirected)
  if not parked_ap or parked_ap.station_name ~= cur_rec.station then
    -- Check interrupts first (e.g. low fuel before initial departure)
    if try_trigger_interrupt(ac, tick, cur_rec.created_by_interrupt == true) then
      return
    end
    if not aircraft_has_any_fuel(ent) then
      ac.status_reason = "no_fuel"
      return
    end
    local target_ap, fail_reason = find_best_airport(ac, cur_rec.station)
    if target_ap then
      begin_flight_to_airport(ac, target_ap, tick)
    else
      ac.status_reason = fail_reason
    end
    return
  end

  -- Case 2: Parked at `cur_rec.station` — check wait conditions!
  if not evaluate_conditions_dnf(ac, cur_rec.wait_conditions, tick, true) then
    ac.status_reason = "waiting_conditions"
    return
  end

  -- Wait conditions fulfilled! Clean up temporary record or prepare next permanent index.
  local was_inside_interrupt = (cur_rec.created_by_interrupt == true)
  if cur_rec.temporary then
    table.remove(sched.records, sched.current)
    sched.tick_of_last_schedule_change = tick
    if #sched.records == 0 then
      sched.current = 1
      ac.status_reason = "no_schedule"
      schedule_ui.refresh_for_unit(ac.unit_number, M)
      return
    end
    if sched.current > #sched.records then
      sched.current = 1
    end
    schedule_ui.refresh_for_unit(ac.unit_number, M)
    -- Note: `sched.current` now already points to the next record!
    if try_trigger_interrupt(ac, tick, was_inside_interrupt) then
      return
    end
  else
    -- Permanent record finished: check interrupts BEFORE advancing `sched.current`
    -- so temporary interrupt stops insert cleanly at `current + 1`!
    if try_trigger_interrupt(ac, tick, false) then
      return
    end
    if #sched.records <= 1 then
      -- Single-stop schedule: stay parked and reset arrival timer
      ac.arrived_tick = tick
      ac.status_reason = "waiting_conditions"
      return
    end
    sched.current = (sched.current % #sched.records) + 1
    sched.tick_of_last_schedule_change = tick
    schedule_ui.refresh_for_unit(ac.unit_number, M)
  end

  local next_rec = sched.records[sched.current]
  if not next_rec then return end
  if parked_ap.station_name == next_rec.station then
    ac.arrived_tick = tick
    ac.status_reason = "waiting_conditions"
    return
  end

  if not aircraft_has_any_fuel(ent) then
    ac.waiting_departure = true
    ac.status_reason = "no_fuel"
    return
  end
  local target_ap, fail_reason = find_best_airport(ac, next_rec.station)
  if target_ap then
    begin_flight_to_airport(ac, target_ap, tick)
  else
    -- Destination disabled or full: stay parked on current pad until destination opens!
    -- Keep `waiting_departure = true` so we don't re-advance `sched.current` every 30 ticks!
    ac.waiting_departure = true
    ac.status_reason = fail_reason
  end
end

local function step_single_active_flight(ac, tick)
  local ent = ac.entity
  if not (ent and ent.valid) then
    tr_store().active_flights[ac.unit_number] = nil
    return
  end

  local tr = tr_store()
  local target_ap = ac.target_airport and tr.airports[ac.target_airport] or nil

  -- If target airport was destroyed or disabled mid-flight, try alternate airport with same name or divert back
  if not (target_ap and target_ap.entity and target_ap.entity.valid and M.is_airport_enabled(target_ap)) then
    if target_ap and target_ap.reservations then
      target_ap.reservations[ac.unit_number] = nil
      sync_airport_combinator_outputs(target_ap)
    end
    ac.target_airport = nil

    local alt_ap, fail_reason = find_best_airport(ac, ac.target_station_name)
    if not alt_ap and ac.origin_airport then
      local orig = tr.airports[ac.origin_airport]
      if orig and M.is_airport_open(orig, ac.unit_number) then
        alt_ap = orig
      end
    end

    if alt_ap then
      ac.target_airport = alt_ap.unit_number
      alt_ap.reservations = alt_ap.reservations or {}
      alt_ap.reservations[ac.unit_number] = true
      sync_airport_combinator_outputs(alt_ap)
      target_ap = alt_ap
    else
      -- Both target and origin airports unavailable: land safely in place to `PARKED`
      -- so `active_flights` clears (0 per-tick cost) and 30-tick schedule evaluation resumes!
      park_aircraft_at_airport(ac, nil, tick)
      ac.waiting_departure = false
      ac.status_reason = fail_reason or "no_station"
      return
    end
  end

  local pos = ent.position
  local tpos = target_ap.entity.position
  local dx = tpos.x - pos.x
  local dy = tpos.y - pos.y
  local dist = math.sqrt(dx * dx + dy * dy)

  -- Orient nose toward target vector: Factorio orientation 0 = North (0,-1), 0.25 = East (+1,0)
  if dist > 0.05 then
    local ori = (math.atan2(dx, -dy) / (2.0 * math.pi)) % 1.0
    ent.orientation = ori
  end

  local has_fuel, fuel_mult = consume_flight_fuel(ent, FLIGHT_POWER_WATTS / 60.0)
  local grid_mult = get_grid_speed_multiplier(ent)
  local max_v = BASE_CRUISE_SPEED * fuel_mult * grid_mult
  if not has_fuel then
    ac.status_reason = "limp_no_fuel"
  else
    ac.status_reason = nil
  end

  if ac.state == "TAKING_OFF" then
    local elapsed = tick - (ac.phase_start_tick or tick)
    local progress = math.min(1.0, elapsed / TAKEOFF_TICKS)
    ac.altitude = progress
    local step_v = math.min(dist, max_v * (0.25 + 0.75 * progress))
    local nx, ny = pos.x, pos.y
    if dist > 0.001 then
      nx = pos.x + (dx / dist) * step_v
      ny = pos.y + (dy / dist) * step_v
      ent.teleport({ x = nx, y = ny })
    end
    ent.speed = 0
    sync_flight_shadow(ac, { x = nx, y = ny }, ac.altitude)
    if dist - step_v <= 6.0 then
      ac.state = "LANDING"
      ac.phase_start_tick = tick
    elseif progress >= 1.0 then
      ac.state = "CRUISING"
    end
  elseif ac.state == "CRUISING" then
    ac.altitude = 1.0
    local decel_dist = math.max(6.0, max_v * LANDING_TICKS * 0.65)
    local step_v = math.min(dist, max_v)
    local nx, ny = pos.x, pos.y
    if dist > 0.001 then
      nx = pos.x + (dx / dist) * step_v
      ny = pos.y + (dy / dist) * step_v
      ent.teleport({ x = nx, y = ny })
    end
    ent.speed = 0
    sync_flight_shadow(ac, { x = nx, y = ny }, 1.0)
    if (dist - step_v) <= decel_dist then
      ac.state = "LANDING"
      ac.phase_start_tick = tick
    end
  elseif ac.state == "LANDING" then
    local decel_span = math.max(6.0, max_v * LANDING_TICKS * 0.65)
    local frac = math.min(1.0, dist / decel_span)
    ac.altitude = frac
    local step_v = math.max(0.18, max_v * (0.20 + 0.80 * frac))
    if dist <= step_v + 0.05 then
      if airport_has_other_parked_aircraft(target_ap, ac.unit_number) then
        -- Hold on short final above occupied pad (e.g. aircraft_limit > 1 inbound queue) until pad clears
        ac.altitude = 0.20
        ent.speed = 0
        ac.status_reason = "destination_full"
        sync_flight_shadow(ac, pos, ac.altitude)
        return
      end
      park_aircraft_at_airport(ac, target_ap, tick)
      ac.waiting_departure = false
      schedule_ui.refresh_for_unit(ac.unit_number, M)
      return
    end
    local nx = pos.x + (dx / dist) * step_v
    local ny = pos.y + (dy / dist) * step_v
    ent.teleport({ x = nx, y = ny })
    ent.speed = 0
    sync_flight_shadow(ac, { x = nx, y = ny }, ac.altitude)
  end
end

-- ============================================================================
-- 6. Public & UI Helper API
-- ============================================================================
function M.get_aircraft_record(unit)
  return unit and tr_store().aircraft[unit] or nil
end

function M.get_airport_record(unit)
  return unit and tr_store().airports[unit] or nil
end

function M.set_aircraft_paused(ac, paused)
  if not ac then return end
  ac.schedule.paused = (paused == true)
  ac.schedule.tick_of_last_schedule_change = game.tick
  ac.waiting_departure = false
  if ac.schedule.paused then
    ac.status_reason = "manual"
  else
    try_snap_to_nearby_airport(ac, game.tick)
    if ac.state == "PARKED" then
      evaluate_parked_aircraft(ac, game.tick)
    end
  end
end

function M.fly_to_record(ac, rec_idx)
  if not (ac and ac.schedule and ac.schedule.records[rec_idx]) then return false end
  ac.schedule.current = rec_idx
  ac.schedule.paused = false
  ac.waiting_departure = false
  ac.schedule.tick_of_last_schedule_change = game.tick
  local rec = ac.schedule.records[rec_idx]
  local target_ap, fail_reason = find_best_airport(ac, rec.station)
  if target_ap then
    if ac.state == "PARKED" then
      if ac.parked_airport == target_ap.unit_number then
        ac.arrived_tick = game.tick
        return true
      end
      return begin_flight_to_airport(ac, target_ap, game.tick)
    else
      -- Redirect mid-flight cleanly
      local tr = tr_store()
      if ac.target_airport then
        local old_ap = tr.airports[ac.target_airport]
        if old_ap and old_ap.reservations then
          old_ap.reservations[ac.unit_number] = nil
          sync_airport_combinator_outputs(old_ap)
        end
      end
      ac.target_airport = target_ap.unit_number
      ac.target_station_name = target_ap.station_name
      target_ap.reservations = target_ap.reservations or {}
      target_ap.reservations[ac.unit_number] = true
      sync_airport_combinator_outputs(target_ap)
      return true
    end
  else
    ac.status_reason = fail_reason
    return false
  end
end

function M.format_aircraft_status(ac, localised)
  local tr = inspector.translator(localised, "er-transport-ui")
  if ac.state ~= "PARKED" then
    return tr("status-flying", "Flying (%s) -> %s", ac.state, tostring(ac.target_station_name or "?"))
  end
  local r = ac.status_reason
  if ac.schedule.paused or r == "manual" then
    return tr("status-manual", "Manual mode")
  elseif r == "no_schedule" then
    return tr("status-no-schedule", "No schedule")
  elseif r == "no_fuel" then
    return tr("status-no-fuel", "Out of fuel")
  elseif r == "no_station" then
    return tr("status-no-station", "Destination station missing")
  elseif r == "destination_disabled" then
    return tr("status-dest-disabled", "Waiting: destination disabled")
  elseif r == "destination_full" then
    return tr("status-dest-full", "Waiting: destination at limit")
  end
  local ap = ac.parked_airport and tr_store().airports[ac.parked_airport] or nil
  return tr("status-parked", "Parked at %s", ap and ap.station_name or "field")
end

-- Canonical Cross-Module & Remote Schedule API (`master_design_spec.md` §6.3)
function M.get_aircraft_schedule(unit)
  local ac = tr_store().aircraft[unit]
  if not ac then return nil end
  return table.deepcopy(ac.schedule)
end

function M.set_aircraft_schedule(unit, schedule_table)
  local ac = tr_store().aircraft[unit]
  if not (ac and ac.entity and ac.entity.valid) then return false end
  ac.schedule = normalize_schedule(schedule_table)
  ac.waiting_departure = false
  try_snap_to_nearby_airport(ac, game.tick)
  if not ac.schedule.paused and ac.state == "PARKED" then
    evaluate_parked_aircraft(ac, game.tick)
  end
  return true
end

function M.get_aircraft_state(unit)
  local ac = tr_store().aircraft[unit]
  if not (ac and ac.entity and ac.entity.valid) then return nil end
  local tr = tr_store()
  local pap = ac.parked_airport and tr.airports[ac.parked_airport] or nil
  local tap = ac.target_airport and tr.airports[ac.target_airport] or nil
  return {
    unit_number = unit,
    state = ac.state,
    altitude = ac.altitude or 0,
    status_reason = ac.status_reason,
    parked_station = pap and pap.station_name or nil,
    parked_airport_unit = ac.parked_airport,
    target_station = tap and tap.station_name or ac.target_station_name,
    target_airport_unit = ac.target_airport,
    position = { x = ac.entity.position.x, y = ac.entity.position.y },
    current_record = ac.schedule.current,
    paused = ac.schedule.paused
  }
end

function M.get_airport_config(unit)
  local ap = tr_store().airports[unit]
  if not (ap and ap.entity and ap.entity.valid) then return nil end
  local open_ok, reason = M.is_airport_open(ap)
  return {
    unit_number = unit,
    station_name = ap.station_name,
    enabled = ap.enabled ~= false,
    circuit_enable = ap.circuit_enable == true,
    circuit_condition = table.deepcopy(ap.circuit_condition),
    aircraft_limit = ap.aircraft_limit,
    use_circuit_limit = ap.use_circuit_limit == true,
    limit_signal = table.deepcopy(ap.limit_signal),
    priority = ap.priority or 50,
    output_signals = ap.output_signals ~= false,
    is_open = open_ok,
    closed_reason = reason,
    reservations_count = M.get_airport_reservation_count(ap),
    parked_unit = ap.parked_unit
  }
end

function M.set_airport_config(unit, cfg)
  local ap = tr_store().airports[unit]
  if not (ap and ap.entity and ap.entity.valid and type(cfg) == "table") then return false end
  if type(cfg.station_name) == "string" then ap.station_name = cfg.station_name end
  if type(cfg.enabled) == "boolean" then ap.enabled = cfg.enabled end
  if type(cfg.circuit_enable) == "boolean" then ap.circuit_enable = cfg.circuit_enable end
  if type(cfg.circuit_condition) == "table" then
    ap.circuit_condition = {
      first_signal = normalize_signal_id(cfg.circuit_condition.first_signal),
      second_signal = normalize_signal_id(cfg.circuit_condition.second_signal),
      comparator = cfg.circuit_condition.comparator or ">",
      constant = tonumber(cfg.circuit_condition.constant) or 0
    }
  end
  if cfg.aircraft_limit == false or cfg.clear_limit == true then
    ap.aircraft_limit = nil
  elseif type(cfg.aircraft_limit) == "number" then
    ap.aircraft_limit = math.max(0, math.floor(cfg.aircraft_limit))
  end
  if type(cfg.use_circuit_limit) == "boolean" then ap.use_circuit_limit = cfg.use_circuit_limit end
  if type(cfg.limit_signal) == "table" then
    ap.limit_signal = normalize_signal_id(cfg.limit_signal) or { type = "virtual", name = "signal-L" }
  end
  if type(cfg.priority) == "number" then
    ap.priority = math.max(0, math.min(255, math.floor(cfg.priority)))
  end
  if type(cfg.output_signals) == "boolean" then ap.output_signals = cfg.output_signals end
  sync_airport_combinator_outputs(ap)
  return true
end

-- ============================================================================
-- 7. Module Lifecycle, Events & Left-Side Diagnostic Inspector
-- ============================================================================
function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  tr_store()
end

function M.on_configuration_changed()
  local tr = tr_store()
  for uid, p in pairs(tr.ports) do
    if not (p.entity and p.entity.valid) then tr.ports[uid] = nil end
  end
  for uid, s in pairs(tr.ships) do
    if not (s.entity and s.entity.valid) then tr.ships[uid] = nil end
  end
  for uid, ap in pairs(tr.airports) do
    if not (ap.entity and ap.entity.valid) then
      tr.airports[uid] = nil
    else
      if not (ap.tower_render and ap.tower_render.valid) then
        ap.tower_render = rendering.draw_animation{
          animation = "er-airport-radar-spin",
          target = { entity = ap.entity, offset = { -1.85, -2.55 } },
          surface = ap.entity.surface,
          render_layer = "higher-object-under"
        }
      end
      sync_airport_combinator_outputs(ap)
    end
  end
  for uid, ac in pairs(tr.aircraft) do
    if not (ac.entity and ac.entity.valid) then
      tr.aircraft[uid] = nil
      tr.active_flights[uid] = nil
    elseif ac.state ~= "PARKED" then
      tr.active_flights[uid] = ac
    else
      tr.active_flights[uid] = nil
    end
  end
  local entities = bus and bus.storage and bus.storage.get().entities
  if entities then
    for _, rec in pairs(entities) do
      if rec and rec.entity and rec.entity.valid then
        M.on_built(rec.entity)
      end
    end
  end
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local tr = tr_store()
  local unit = entity.unit_number
  local name = entity.name

  if name == "er-port" then
    tr.ports[unit] = { unit_number = unit, entity = entity, surface_index = entity.surface_index }
  elseif name == "er-cargo-ship" or name == "er-cargo-barge" or name == "er-tanker-barge" then
    tr.ships[unit] = { unit_number = unit, entity = entity, name = name }
  elseif name == "er-airport" then
    if not tr.airports[unit] then
      local tower_anim = rendering.draw_animation{
        animation = "er-airport-radar-spin",
        target = { entity = entity, offset = { -1.85, -2.55 } },
        surface = entity.surface,
        render_layer = "higher-object-under"
      }
      tr.airports[unit] = {
        unit_number = unit,
        entity = entity,
        surface_index = entity.surface_index,
        station_name = "Airport #" .. tostring(unit),
        enabled = true,
        circuit_enable = false,
        circuit_condition = {
          first_signal = { type = "virtual", name = "signal-A" },
          comparator = ">",
          constant = 0
        },
        aircraft_limit = nil,
        use_circuit_limit = false,
        limit_signal = { type = "virtual", name = "signal-L" },
        priority = 50,
        output_signals = true,
        parked_unit = nil,
        reservations = {},
        tower_render = tower_anim
      }
      sync_airport_combinator_outputs(tr.airports[unit])
    end
  elseif name == "er-cargo-aircraft" then
    if not tr.aircraft[unit] then
      local ac = {
        unit_number = unit,
        entity = entity,
        state = "PARKED",
        altitude = 0.0,
        status_reason = "manual",
        parked_airport = nil,
        target_airport = nil,
        origin_airport = nil,
        arrived_tick = game.tick,
        arrived_health = entity.health,
        last_activity_sig = compute_activity_signature(entity),
        last_activity_tick = game.tick,
        schedule = normalize_schedule({ paused = true, records = {}, interrupts = {} })
      }
      tr.aircraft[unit] = ac
      try_snap_to_nearby_airport(ac, game.tick)
    end
  end
end

function M.on_removed(_entity, unit)
  if not unit then return end
  local tr = tr_store()

  tr.ports[unit] = nil
  tr.ships[unit] = nil

  local ap = tr.airports[unit]
  if ap then
    if ap.tower_render and ap.tower_render.valid then
      ap.tower_render.destroy()
    end
    for ac_unit in pairs(ap.reservations or {}) do
      local ac = tr.aircraft[ac_unit]
      if ac then
        if ac.parked_airport == unit then ac.parked_airport = nil end
        if ac.target_airport == unit then ac.target_airport = nil end
      end
    end
    tr.airports[unit] = nil
  end

  local ac = tr.aircraft[unit]
  if ac then
    release_airport_reservations(ac)
    destroy_shadow_render(ac)
    tr.active_flights[unit] = nil
    tr.aircraft[unit] = nil
  end
end

function M.on_settings_pasted(event)
  local src = event.source
  local dst = event.destination
  if not (src and src.valid and dst and dst.valid and src.force == dst.force) then return end
  if src.name == "er-cargo-aircraft" and dst.name == "er-cargo-aircraft" then
    local tr = tr_store()
    local src_ac = tr.aircraft[src.unit_number]
    local dst_ac = tr.aircraft[dst.unit_number]
    if src_ac and dst_ac then
      dst_ac.schedule = normalize_schedule(src_ac.schedule)
      dst_ac.waiting_departure = false
      -- Copy per-slot cargo trunk filters (including locked slots!) just like cargo-wagon copy/paste
      local s_trunk = src.get_inventory(defines.inventory.car_trunk)
      local d_trunk = dst.get_inventory(defines.inventory.car_trunk)
      if s_trunk and d_trunk then
        for i = 1, math.min(#s_trunk, #d_trunk) do
          d_trunk.set_filter(i, s_trunk.get_filter(i))
        end
      end
    end
  end
end

-- Fast per-tick flight update: runs ONLY when >= 1 aircraft is actively airborne!
function M.on_tick(tick)
  local active = tr_store().active_flights
  if next(active) == nil then return end
  for _, ac in pairs(active) do
    step_single_active_flight(ac, tick)
  end
end

-- 30-tick (0.5 s) parked aircraft schedule/interrupt & airport telemetry update
function M.update(tick)
  local tr = tr_store()
  for uid, ap in pairs(tr.airports) do
    if not (ap.entity and ap.entity.valid) then
      tr.airports[uid] = nil
    else
      sync_airport_combinator_outputs(ap)
    end
  end

  for uid, ac in pairs(tr.aircraft) do
    if not (ac.entity and ac.entity.valid) then
      tr.aircraft[uid] = nil
      tr.active_flights[uid] = nil
    elseif ac.state == "PARKED" then
      reconcile_parked_pad_contact(ac, tick)
      if ac.entity.get_driver() ~= nil and math.abs(ac.entity.speed or 0) > 0.005 then
        ac.status_reason = "manual"
      elseif ac.waiting_departure and not ac.schedule.paused then
        local rec = ac.schedule.records[ac.schedule.current]
        if rec then
          local target_ap, fail_reason = find_best_airport(ac, rec.station)
          if target_ap then
            ac.waiting_departure = false
            begin_flight_to_airport(ac, target_ap, tick)
          else
            ac.status_reason = fail_reason
          end
        else
          ac.waiting_departure = false
        end
      else
        evaluate_parked_aircraft(ac, tick)
      end
    end
  end
end

-- ============================================================================
-- GUI Event Hooks (Aircraft Schedule/Interrupts & Airport Config)
-- ============================================================================
function M.on_gui_opened(event)
  if event.gui_type ~= defines.gui_type.entity then return end
  local ent = event.entity
  if not (ent and ent.valid) then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid and ent.force == player.force) then return end

  if ent.name == "er-cargo-aircraft" then
    schedule_ui.show_aircraft_gui(player, ent, M)
  elseif ent.name == "er-airport" then
    schedule_ui.show_airport_gui(player, ent, M)
  end
end

function M.on_gui_closed(event)
  if event.gui_type ~= defines.gui_type.entity then return end
  local ent = event.entity
  if ent and ent.valid and (ent.name == "er-cargo-aircraft" or ent.name == "er-airport") then
    schedule_ui.remove_player_guis(game.get_player(event.player_index))
  end
end

function M.on_gui_click(event)
  schedule_ui.handle_event("click", event, M)
end

function M.on_gui_text_changed(event)
  schedule_ui.handle_event("text", event, M)
end

function M.on_gui_selection_state_changed(event)
  schedule_ui.handle_event("select", event, M)
end

function M.on_gui_checked_state_changed(event)
  schedule_ui.handle_event("check", event, M)
end

function M.on_gui_elem_changed(event)
  schedule_ui.handle_event("elem", event, M)
end

function M.on_gui_switch_state_changed(event)
  schedule_ui.handle_event("switch", event, M)
end

function M.on_gui_value_changed(event)
  schedule_ui.handle_event("value", event, M)
end

-- ============================================================================
-- Left-Side Diagnostic Inspector Integration
-- ============================================================================
function M.get_inspector_data(unit_number, localised)
  local tr = tr_store()
  local t = inspector.translator(localised, "er-transport-ui")

  local port_rec = tr.ports[unit_number]
  if port_rec and port_rec.entity and port_rec.entity.valid then
    local ent = port_rec.entity
    local cr = ent.connected_rail
    local linked = (cr ~= nil and cr.valid and WATER_RAILS[cr.name] == true)
    local limit = ent.trains_limit
    local lim_str = (limit and limit < 4000000000) and tostring(limit) or "∞"
    return {
      title = ent.localised_name,
      domain = "transport",
      status_level = linked and "ok" or "warn",
      status_text = linked and t("insp-port-ready", "Harbor quay active (%s)", ent.backer_name or "")
        or t("insp-port-unlinked", "Not adjacent to waterway shipping lane"),
      metrics = {
        { label = t("metric-station", "Station"), value = tostring(ent.backer_name or "-") },
        { label = t("metric-inbound", "Inbound / Limit"), value = string.format("%d / %s", ent.trains_count or 0, lim_str) },
        { label = t("metric-priority", "Priority"), value = tostring(ent.train_stop_priority or 50) }
      }
    }
  end

  local ship_rec = tr.ships[unit_number]
  if ship_rec and ship_rec.entity and ship_rec.entity.valid then
    local ent = ship_rec.entity
    local train = ent.train
    local spd = train and math.abs(train.speed * 216.0) or 0
    local metrics = {
      { label = t("metric-speed", "Speed"), value = string.format("%.1f km/h", spd) },
      { label = t("metric-consist", "Consist"), value = tostring(train and #train.carriages or 1) }
    }
    if ent.name == "er-cargo-barge" then
      local inv = ent.get_inventory(defines.inventory.cargo_wagon)
      metrics[#metrics + 1] = { label = t("metric-hold", "Cargo Hold"), value = string.format("%d slots", inv and #inv or 120) }
    elseif ent.name == "er-tanker-barge" then
      local fluids = ent.get_fluid_contents()
      local fname, famt = "-", 0
      for k, v in pairs(fluids) do fname, famt = k, v; break end
      metrics[#metrics + 1] = { label = t("metric-tank", "Liquid Hold"), value = string.format("%.0f / 150000 L (%s)", famt, fname) }
    end
    return {
      title = ent.localised_name,
      domain = "transport",
      status_level = "ok",
      status_text = (train and not train.manual_mode) and t("insp-ship-auto", "Automatic schedule") or t("insp-ship-manual", "Manual helm"),
      metrics = metrics
    }
  end

  local ap = tr.airports[unit_number]
  if ap and ap.entity and ap.entity.valid then
    local open_ok, reason = M.is_airport_open(ap)
    local res = M.get_airport_reservation_count(ap)
    local lim = M.get_airport_effective_limit(ap)
    return {
      title = ap.entity.localised_name,
      domain = "transport",
      status_level = open_ok and "ok" or "warn",
      status_text = open_ok and t("insp-airport-open", "Landing pad open (%s)", ap.station_name)
        or t("insp-airport-closed", "Pad closed (%s)", tostring(reason or "full")),
      metrics = {
        { label = t("metric-station", "Station"), value = tostring(ap.station_name or "-") },
        { label = t("metric-inbound", "Inbound / Limit"), value = string.format("%d / %s", res, lim and tostring(lim) or "1") },
        { label = t("metric-priority", "Priority"), value = tostring(ap.priority or 50) }
      }
    }
  end

  local ac = tr.aircraft[unit_number]
  if ac and ac.entity and ac.entity.valid then
    local active_slots, total_slots = M.get_aircraft_active_slots(ac.entity)
    local level = (ac.status_reason == "no_fuel" or ac.status_reason == "no_station" or ac.status_reason == "limp_no_fuel")
      and "warn" or "ok"
    return {
      title = ac.entity.localised_name,
      domain = "transport",
      status_level = level,
      status_text = M.format_aircraft_status(ac, localised),
      metrics = {
        { label = t("metric-flight-state", "Flight State"), value = tostring(ac.state) },
        { label = t("metric-cargo-slots", "Active Cargo Slots"), value = string.format("%d / %d", active_slots, total_slots) },
        { label = t("metric-schedule-stops", "Schedule Stops"), value = string.format("%d (%d interrupts)", #ac.schedule.records, #(ac.schedule.interrupts or {})) }
      }
    }
  end

  return nil
end

return M
