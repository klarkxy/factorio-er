-- Keep only physical, local candidates. Power and circuit conditions are sampled
-- independently of topology, so a standby station can take over without rebuilding.
local radius = 24
local M = { radius = radius }
local diode = defines.entity_status_diode
local station_name = "er-launch-control-station"
local pad_name = "er-launch-pad"

function M.powered(entity)
  if not (entity and entity.valid) then return false end
  local buf = entity.electric_buffer_size
  return not buf or buf <= 0 or (entity.energy or 0) > 1
end

function M.held(entity)
  local cb = entity.get_control_behavior()
  return (cb and cb.valid and cb.disabled)
    or entity.status == defines.entity_status.disabled_by_control_behavior
end

-- Nearest available station wins. Tie-break by unit number even after a
-- reload, a force merge, or a different order of blueprint construction.
local states = { "armed", "station_circuit_hold", "station_unpowered" }
local function choose(eg, rec)
  local pad = rec.entity
  local best, priority, distance = nil, 4, math.huge
  for id, d2 in pairs(rec.nearby) do
    local station = eg.control_stations[id]
    local e = station and station.entity
    if e and e.valid and e.force == pad.force then
      local rank = not M.powered(e) and 3 or (M.held(e) or e.disabled_by_script) and 2 or 1
      if rank < priority or (rank == priority and (d2 < distance or (d2 == distance and id < best))) then
        best, priority, distance = id, rank, d2
      end
    end
  end
  rec.linked_station_unit = best
  rec.linked_station_dist = best and math.sqrt(distance) or nil
  rec.arm_state = states[priority] or "no_station"
end

function M.condition(rec)
  local pad = rec.entity
  if rec.arm_state ~= "armed" then return rec.arm_state end
  if not M.powered(pad) then return "no_power" end
  if M.held(pad) then return "pad_hold" end
  -- The engine resets rocket_parts for the *next* rocket as soon as it
  -- raises the current one. Its doors and launch take priority over shortages.
  local status = pad.status
  if status == defines.entity_status.preparing_rocket_for_launch then return "preparing" end
  if status == defines.entity_status.launching_rocket then return "launching" end
  if pad.rocket_parts >= pad.prototype.rocket_parts_required
    or pad.rocket_silo_status == defines.rocket_silo_status.rocket_ready then
    return "ready"
  end
  if pad.crafting_progress == 0 then
    if pad.get_fluid_count("er-conditioned-propellant") < 100 then return "no_propellant" end
    local inv = pad.get_inventory(defines.inventory.crafter_input)
    if not inv or inv.get_item_count("er-rocket-stage") < 1 then return "no_stages" end
  end
  return "integrating"
end

local labels = {
  no_station = { diode.red, "pad-custom-no-station" },
  station_unpowered = { diode.red, "pad-custom-station-unpowered" },
  station_circuit_hold = { diode.yellow, "pad-custom-circuit-hold" },
  pad_hold = { diode.yellow, "circuit-off" },
  no_power = { diode.red, "no-power" },
  no_propellant = { diode.yellow, "pad-custom-no-propellant" },
  no_stages = { diode.yellow, "pad-custom-no-stages" },
  preparing = { diode.green, "preparing-rocket-for-launch", "entity-status." },
  launching = { diode.green, "launching-rocket", "entity-status." },
  ready = { diode.green, "pad-custom-ready" },
  integrating = { diode.green, "pad-custom-integrating" }
}

function M.refresh(eg, rec)
  local pad = rec.entity
  if not pad.valid then return end
  choose(eg, rec)
  local hold = rec.arm_state ~= "armed"
  if pad.disabled_by_script ~= hold then pad.disabled_by_script = hold end
  local state = M.condition(rec)
  local parts = state == "integrating" and pad.rocket_parts or nil
  if state == rec.last_state and parts == rec.last_parts then return end
  local status = labels[state]
  local label = { (status[3] or "er-advanced.") .. status[2] }
  if parts then
    label[2], label[3] = tostring(parts), tostring(pad.prototype.rocket_parts_required)
  end
  pad.custom_status = { diode = status[1], label = label }
  rec.last_state, rec.last_parts = state, parts
end

-- Only an open inspector / remote query needs the reverse counts. Include
-- standby coverage separately from pads currently assigned to this station.
function M.station_counts(eg, station)
  local covered, assigned = 0, 0
  local e = station.entity
  for id in pairs(station.nearby) do
    local pad = eg.pads[id]
    if pad and pad.entity.valid and pad.entity.force == e.force then
      M.refresh(eg, pad)
      covered = covered + 1
      if pad.linked_station_unit == e.unit_number and pad.arm_state == "armed" then
        assigned = assigned + 1
      end
    end
  end
  station.pads_in_range, station.armed_pads = covered, assigned
end

local function connect(eg, rec, is_pad)
  local e = rec.entity
  local at = e.position
  local others = is_pad and eg.control_stations or eg.pads
  for _, other in pairs(e.surface.find_entities_filtered{
    name = is_pad and station_name or pad_name, position = at, radius = radius
  }) do
    local id = other.unit_number
    local peer = others[id]
    if peer then
      local pos = other.position
      local dx, dy = at.x - pos.x, at.y - pos.y
      local d2 = dx * dx + dy * dy
      if d2 <= radius * radius then
        rec.nearby[id] = d2
        peer.nearby[e.unit_number] = d2
        if not is_pad then M.refresh(eg, peer) end
      end
    end
  end
  if is_pad then M.refresh(eg, rec) end
end

function M.detach(eg, unit)
  local pad = eg.pads[unit]
  local rec = pad or eg.control_stations[unit]
  if not rec then return end
  local others = pad and eg.control_stations or eg.pads
  for id in pairs(rec.nearby or {}) do
    local peer = others[id]
    if peer then
      peer.nearby[unit] = nil
      if not pad then M.refresh(eg, peer) end
    end
  end
  rec.nearby = {}
end

function M.attach(eg, e)
  local unit = e.unit_number
  local pad = eg.pads[unit]
  local rec = pad or eg.control_stations[unit]
  if not rec then return end
  M.detach(eg, unit)
  connect(eg, rec, pad ~= nil)
end

function M.rebuild(eg)
  for _, s in pairs(eg.control_stations) do s.nearby = {} end
  for _, pad in pairs(eg.pads) do
    pad.nearby, pad.last_state = {}, nil
    if pad.entity.valid then connect(eg, pad, true) end
  end
end

function M.update(eg)
  for _, pad in pairs(eg.pads) do M.refresh(eg, pad) end
end

return M
