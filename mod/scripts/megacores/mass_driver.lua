-- Factorio: Megastructures — Wave 1 Megastructure Core #13: Electromagnetic Mass Driver
-- Dual-end point-to-point bulk electromagnetic logistics cannon:
--   - `er-mass-driver-launcher` (5x7 container + hidden 80 MJ / 20 MW `er-mass-driver-power`):
--       * Superconducting field (0..20 T) scales range (350 -> 3,200 tiles) & payload (4 -> 24 stacks).
--       * Pulse capacitor bank supplies E_shot = 10 MJ + 1 MJ * stacks per launch.
--       * Open airflow cools accelerator rails (A >= 1.0 -> 4 s min salvo vs 25 s baseline) and
--         prevents `#35` non-destructive rail overheat lockouts (`mass-driver-rail-overheat`).
--   - `er-mass-driver-catcher` (5x5 container + W/E mechanical flywheel recovery ports):
--       * Channel 1..16 lossless handshake + in-flight slot reservation guarantees 0 lost / 0 duped items.
--       * Flywheel-coupled shaft network recovers <= 45% of shot energy (strictly < 1.0 conservation!)
--         as a smooth 4 s torque pulse via `mechanical.set_external_source` and halves reset time (6 s -> 3 s).
--       * Fallback hydraulic damping works without shafts (6 s reset, never deadlocks).

local protection = require("scripts.util.protection")
local inspect = require("scripts.util.inspector")

local LAUNCHER_NAME    = "er-mass-driver-launcher"
local POWER_PROXY_NAME = "er-mass-driver-power"
local CATCHER_NAME     = "er-mass-driver-catcher"

local MIN_CHANNEL = 1
local MAX_CHANNEL = 16

local BASE_RANGE       = 350.0   -- tiles @ 0 T superconducting field
local RANGE_PER_TESLA  = 142.5   -- +2850 tiles @ 20 T -> 3200 tiles
local MAX_SC_TESLA     = 20.0
local BASE_STACKS      = 4       -- 4..24 full stacks per launch

local BASE_SHOT_J      = 10.0e6  -- 10 MJ base pulse
local PER_STACK_J      = 1.0e6   -- +1 MJ per stack
local MAX_BUFFER_J     = 80.0e6  -- 80 MJ companion capacitor

local MAX_SALVO_TICKS  = 1500    -- 25 s baseline
local MIN_SALVO_TICKS  = 240     -- 4 s full-synergy ceiling

local FLIGHT_SPEED_TPS = 160.0   -- 160 tiles/sec deterministic ballistic speed
local MIN_FLIGHT_TICKS = 15      -- 0.25 s minimum visible arc

local RESET_HYDRAULIC_TICKS = 360 -- 6 s hydraulic fallback reset
local RESET_FLYWHEEL_TICKS  = 180 -- 3 s flywheel-damped reset
local RECOVERY_EFFICIENCY   = 0.45 -- strictly < 0.50 & < 1.0 (zero perpetual motion)
local RECOVERY_PULSE_TICKS  = 240 -- 4.0 s smooth torque recovery pulse
local RECOVERY_RPM          = 120.0
local KAPPA                 = 100.0 -- P_mech [W] = 100 * RPM * Torque [N*m]

local OVERHEAT_WINDOW_TICKS = 1800 -- 30 s sliding window
local OVERHEAT_MIN_SHOTS    = 3
local OVERHEAT_AIR_LOW      = 0.35
local OVERHEAT_AIR_SAFE     = 0.45
local OVERHEAT_K_UP         = 1.0 / 16.0
local OVERHEAT_K_DOWN       = 0.75 / 12.0

local WIRE_RED   = defines.wire_connector_id.circuit_red
local WIRE_GREEN = defines.wire_connector_id.circuit_green
local RED_SIGNAL = { type = "virtual", name = "signal-red" }

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function sanitize_channel(ch)
  local n = math.floor(tonumber(ch) or 1)
  if n < MIN_CHANNEL then return MIN_CHANNEL end
  if n > MAX_CHANNEL then return MAX_CHANNEL end
  return n
end

local function get_mc(bus)
  local er = bus and bus.storage and bus.storage.get()
  if not er then return nil end
  if type(er.megacores) ~= "table" then
    er.megacores = { units = {}, by_name = {}, in_flight_pods = {}, next_pod_id = 1 }
  end
  local mc = er.megacores
  if type(mc.units) ~= "table" then mc.units = {} end
  if type(mc.by_name) ~= "table" then mc.by_name = {} end
  if type(mc.in_flight_pods) ~= "table" then mc.in_flight_pods = {} end
  if mc.next_pod_id == nil then mc.next_pod_id = 1 end
  if type(mc.active_catcher_pulses) ~= "table" then mc.active_catcher_pulses = {} end
  return mc
end

local function set_custom_status_safe(entity, status)
  if not (entity and entity.valid) then return end
  pcall(function() entity.custom_status = status end)
end

local function is_circuit_held(entity)
  if not (entity and entity.valid) then return false end
  local total = 0
  local red = entity.get_circuit_network(WIRE_RED)
  if red then total = total + (red.get_signal(RED_SIGNAL) or 0) end
  local green = entity.get_circuit_network(WIRE_GREEN)
  if green then total = total + (green.get_signal(RED_SIGNAL) or 0) end
  return total > 0
end

-- ============================================================================
-- Co-Located Power Proxy Lifecycle (1:1 with `er-mass-driver-launcher`)
-- ============================================================================

local function ensure_power_proxy(rec, entity)
  local c = rec.custom
  local existing = c.power_proxy
  if existing and existing.valid then
    local dx = (existing.position.x or 0) - (entity.position.x or 0)
    local dy = (existing.position.y or 0) - (entity.position.y or 0)
    if existing.surface_index == entity.surface_index and (dx * dx + dy * dy) <= 0.25 then
      if existing.force ~= entity.force then
        existing.force = entity.force
      end
      return existing
    end
    existing.destroy()
    c.power_proxy = nil
  end

  local surf = entity.surface
  if not (surf and surf.valid) then return nil end
  local found = surf.find_entities_filtered{
    name = POWER_PROXY_NAME,
    position = entity.position,
    radius = 0.5
  }
  local proxy = found and found[1]
  if not (proxy and proxy.valid) then
    proxy = surf.create_entity{
      name = POWER_PROXY_NAME,
      position = entity.position,
      force = entity.force
    }
  elseif #found > 1 then
    for i = 2, #found do
      if found[i] and found[i].valid then found[i].destroy() end
    end
  end
  c.power_proxy = proxy
  return proxy
end

local function destroy_power_proxy(rec)
  if not (rec and rec.custom) then return end
  local proxy = rec.custom.power_proxy
  if proxy and proxy.valid then
    proxy.destroy()
  end
  rec.custom.power_proxy = nil
end

-- ============================================================================
-- Lossless Item Serialization, Slot Counting & Conservation Helpers
-- ============================================================================

local function is_bulk_transferable(stack)
  if not (stack and stack.valid and stack.valid_for_read and (stack.count or 0) > 0) then
    return false
  end
  if stack.is_blueprint or stack.is_blueprint_book
    or stack.is_upgrade_item or stack.is_deconstruction_item
    or stack.is_item_with_inventory or stack.is_item_with_entity_data
    or stack.is_armor or stack.is_item_with_tags or stack.is_item_with_label then
    return false
  end
  return true
end

local function snapshot_stack(stack)
  local entry = {
    name = stack.name,
    count = stack.count,
    quality = (stack.quality and stack.quality.name) or "normal"
  }
  if stack.health and stack.health < 1.0 then
    entry.health = stack.health
  end
  if stack.is_tool and stack.durability then
    entry.durability = stack.durability
  end
  if stack.is_ammo and stack.ammo then
    entry.ammo = stack.ammo
  end
  local ok_sp, sp = pcall(function() return stack.spoil_percent end)
  if ok_sp and type(sp) == "number" and sp > 0 then
    entry.spoil_percent = sp
  end
  return entry
end

local function to_simple_stack(entry, count_override)
  local cnt = count_override or entry.count or 0
  if cnt <= 0 then return nil end
  local spec = {
    name = entry.name,
    count = cnt,
    quality = entry.quality or "normal"
  }
  if entry.health ~= nil then spec.health = entry.health end
  if entry.durability ~= nil then spec.durability = entry.durability end
  if entry.ammo ~= nil then spec.ammo = entry.ammo end
  if entry.spoil_percent ~= nil then spec.spoil_percent = entry.spoil_percent end
  return spec
end

local function count_free_chest_slots(inv)
  if not (inv and inv.valid) then return 0, 0 end
  local total = #inv
  local limit = total
  if inv.supports_bar and inv.supports_bar() then
    local bar = inv.get_bar()
    if bar and bar >= 1 and bar <= total + 1 then
      limit = bar - 1
    end
  end
  local free = 0
  for i = 1, limit do
    if not inv[i].valid_for_read then
      free = free + 1
    end
  end
  return free, limit
end

local function count_reserved_slots(mc, catcher_unit)
  local reserved = 0
  for _, pod in pairs(mc.in_flight_pods) do
    if pod.catcher_unit == catcher_unit and pod.stacks then
      reserved = reserved + #pod.stacks
    end
  end
  return reserved
end

local function collect_candidate_slots(inv, max_stacks)
  if not (inv and inv.valid) then return {} end
  local slots = {}
  local cap = math.max(1, math.floor(max_stacks or BASE_STACKS))
  for i = 1, #inv do
    local st = inv[i]
    if is_bulk_transferable(st) then
      slots[#slots + 1] = i
      if #slots >= cap then break end
    end
  end
  return slots
end

local function extract_selected_slots(inv, slot_indices)
  local extracted = {}
  local total_items = 0
  for i = 1, #slot_indices do
    local st = inv[slot_indices[i]]
    if is_bulk_transferable(st) then
      local entry = snapshot_stack(st)
      st.clear()
      if not st.valid_for_read then
        extracted[#extracted + 1] = entry
        total_items = total_items + entry.count
      end
    end
  end
  return extracted, total_items
end

-- ============================================================================
-- Visual Effects (Zero-Leak TTL Rendering — Normal-Zoom Readable Without Alt-Mode)
-- ============================================================================

local function draw_launcher_charge_fx(entity, b_sc, power_frac, tripped)
  if not (rendering and rendering.draw_line and rendering.draw_circle and entity.surface and entity.surface.valid) then
    return
  end
  local surf = entity.surface
  local pos = entity.position

  if tripped then
    -- Hot glowing accelerator rails so rail-overheat trip is unmistakable on-map
    rendering.draw_line{
      surface = surf,
      from = { pos.x - 0.55, pos.y + 2.4 },
      to   = { pos.x - 0.55, pos.y - 2.6 },
      color = { r = 1.00, g = 0.28, b = 0.12, a = 0.85 },
      width = 4,
      time_to_live = 34
    }
    rendering.draw_line{
      surface = surf,
      from = { pos.x + 0.55, pos.y + 2.4 },
      to   = { pos.x + 0.55, pos.y - 2.6 },
      color = { r = 1.00, g = 0.28, b = 0.12, a = 0.85 },
      width = 4,
      time_to_live = 34
    }
    return
  end

  if power_frac > 0.05 then
    local span = 4.6 * clamp(power_frac, 0.05, 1.0)
    local is_sc = (b_sc or 0) >= 4.0
    local col = is_sc
      and { r = 0.24, g = 0.88, b = 1.00, a = 0.45 + 0.40 * power_frac }
      or  { r = 0.58, g = 0.78, b = 1.00, a = 0.30 + 0.35 * power_frac }
    rendering.draw_line{
      surface = surf,
      from = { pos.x - 0.48, pos.y + 2.2 },
      to   = { pos.x - 0.48, pos.y + 2.2 - span },
      color = col,
      width = is_sc and 3.5 or 2.5,
      time_to_live = 34
    }
    rendering.draw_line{
      surface = surf,
      from = { pos.x + 0.48, pos.y + 2.2 },
      to   = { pos.x + 0.48, pos.y + 2.2 - span },
      color = col,
      width = is_sc and 3.5 or 2.5,
      time_to_live = 34
    }
  end
end

local function draw_launch_burst(surface, from_pos, to_pos)
  if not (rendering and surface and surface.valid) then return end
  local dx = to_pos.x - from_pos.x
  local dy = to_pos.y - from_pos.y
  local len = math.max(1.0, math.sqrt(dx * dx + dy * dy))
  local ux, uy = dx / len, dy / len
  local muzzle = { x = from_pos.x + ux * 1.4, y = from_pos.y - 1.2 + uy * 1.4 }

  rendering.draw_circle{
    surface = surface,
    target = muzzle,
    radius = 1.35,
    width = 4,
    filled = false,
    color = { r = 0.35, g = 0.94, b = 1.00, a = 0.92 },
    time_to_live = 18
  }
  rendering.draw_line{
    surface = surface,
    from = { x = from_pos.x, y = from_pos.y - 1.0 },
    to   = { x = from_pos.x + ux * 7.5, y = from_pos.y - 2.4 + uy * 7.5 },
    color = { r = 0.72, g = 0.97, b = 1.00, a = 0.95 },
    width = 5,
    time_to_live = 14
  }
  if rendering.draw_light then
    rendering.draw_light{
      sprite = "utility/light_medium",
      surface = surface,
      target = muzzle,
      scale = 4.5,
      intensity = 0.85,
      color = { r = 0.35, g = 0.90, b = 1.00 },
      time_to_live = 16
    }
  end
end

local function draw_pod_frame(surface, pod, tick)
  if not (rendering and surface and surface.valid) then return end
  local span = math.max(1, (pod.arrive_tick or tick) - (pod.depart_tick or tick))
  local u = clamp((tick - (pod.depart_tick or tick)) / span, 0.0, 1.0)
  local prev_u = clamp((tick - 2 - (pod.depart_tick or tick)) / span, 0.0, 1.0)

  local fx, fy = pod.from_pos.x, pod.from_pos.y
  local tx, ty = pod.to_pos.x, pod.to_pos.y
  local gx = fx + (tx - fx) * u
  local gy = fy + (ty - fy) * u
  local peak = math.min(18.0, 2.8 + (pod.dist or 50.0) * 0.015)
  local arc_h = peak * 4.0 * u * (1.0 - u)

  local pgx = fx + (tx - fx) * prev_u
  local pgy = fy + (ty - fy) * prev_u
  local parc_h = peak * 4.0 * prev_u * (1.0 - prev_u)

  local pod_pos = { x = gx, y = gy - arc_h }
  local prev_pos = { x = pgx, y = pgy - parc_h }

  -- Ground shadow
  rendering.draw_circle{
    surface = surface,
    target = { x = gx + arc_h * 0.28, y = gy + 0.15 },
    radius = 0.42,
    filled = true,
    color = { r = 0.0, g = 0.0, b = 0.0, a = 0.34 },
    draw_on_ground = true,
    time_to_live = 2
  }
  -- Glowing supersonic ballistic streak & payload capsule
  rendering.draw_line{
    surface = surface,
    from = prev_pos,
    to = pod_pos,
    color = { r = 0.38, g = 0.92, b = 1.00, a = 0.88 },
    width = 4.0,
    time_to_live = 6
  }
  rendering.draw_circle{
    surface = surface,
    target = pod_pos,
    radius = 0.46,
    filled = true,
    color = { r = 1.00, g = 0.88, b = 0.46, a = 0.98 },
    time_to_live = 2
  }
  rendering.draw_circle{
    surface = surface,
    target = pod_pos,
    radius = 0.78,
    filled = false,
    width = 2.0,
    color = { r = 0.32, g = 0.94, b = 1.00, a = 0.72 },
    time_to_live = 2
  }
  if tick % 2 == 0 then
    rendering.draw_circle{
      surface = surface,
      target = pod_pos,
      radius = 0.22,
      filled = true,
      color = { r = 0.65, g = 0.95, b = 1.00, a = 0.50 },
      time_to_live = 16
    }
  end
end

local function draw_catcher_impact_fx(surface, pos, flywheel_recovered)
  if not (rendering and surface and surface.valid) then return end
  rendering.draw_circle{
    surface = surface,
    target = pos,
    radius = 2.0,
    width = 4,
    filled = false,
    color = { r = 0.86, g = 0.95, b = 1.00, a = 0.88 },
    time_to_live = 22
  }
  if flywheel_recovered then
    rendering.draw_circle{
      surface = surface,
      target = pos,
      radius = 1.35,
      width = 3,
      filled = false,
      color = { r = 1.00, g = 0.80, b = 0.26, a = 0.92 },
      time_to_live = 26
    }
  end
  if rendering.draw_light then
    rendering.draw_light{
      sprite = "utility/light_medium",
      surface = surface,
      target = pos,
      scale = 4.0,
      intensity = 0.75,
      color = flywheel_recovered and { r = 1.00, g = 0.84, b = 0.35 } or { r = 0.70, g = 0.92, b = 1.00 },
      time_to_live = 18
    }
  end
end

-- ============================================================================
-- Catcher Search, Handshake & Kinetic Recovery Pulse Helpers
-- ============================================================================

local function catcher_has_flywheel_network(catcher_unit, bus)
  local mech = bus and bus.modules and bus.modules.mechanical
  if not (mech and mech.get_network_info) then return false, nil end
  local net = mech.get_network_info(catcher_unit)
  if not net then return false, nil end
  local has_fw = ((net.flywheel_capacity_j or 0) > 0) or (net.flywheels and #net.flywheels > 0)
  return has_fw == true, net
end

local function update_catcher_pulse(rec, tick, mc, bus)
  local c = rec.custom
  local mech = bus and bus.modules and bus.modules.mechanical
  if not (c and c.pulse_end_tick) then
    if mc and mc.active_catcher_pulses then
      mc.active_catcher_pulses[rec.unit_number] = nil
    end
    return false
  end

  local ent = rec.entity
  if not (ent and ent.valid) or tick >= c.pulse_end_tick or (c.pulse_power_w or 0) <= 1.0 then
    c.kinetic_reserve_j = 0
    c.pulse_power_w = 0
    c.pulse_tau_nm = 0
    c.pulse_end_tick = nil
    if mech and mech.set_external_source then
      mech.set_external_source(rec.unit_number, 0, 0)
    end
    if mc and mc.active_catcher_pulses then
      mc.active_catcher_pulses[rec.unit_number] = nil
    end
    return false
  end

  local rem_sec = math.max(0.0, (c.pulse_end_tick - tick) / 60.0)
  c.kinetic_reserve_j = (c.pulse_power_w or 0) * rem_sec
  if mech and mech.set_external_source then
    mech.set_external_source(rec.unit_number, RECOVERY_RPM, c.pulse_tau_nm or 0)
  end
  return true
end

local function start_catcher_recovery(catcher_rec, e_shot_j, tick, mc, bus)
  local c = catcher_rec.custom
  local unit = catcher_rec.unit_number
  local mech = bus and bus.modules and bus.modules.mechanical
  local has_fw, net = catcher_has_flywheel_network(unit, bus)

  if has_fw and mech and mech.set_external_source then
    local e_rec = RECOVERY_EFFICIENCY * math.max(0, e_shot_j or BASE_SHOT_J)
    local cap_j = math.max(30.0e6, (net and net.flywheel_capacity_j) or 10.0e6)
    local prev_rem = 0
    if c.pulse_end_tick and c.pulse_end_tick > tick and (c.pulse_power_w or 0) > 0 then
      prev_rem = c.pulse_power_w * ((c.pulse_end_tick - tick) / 60.0)
    end
    local total_j = math.min(cap_j, prev_rem + e_rec)
    local pulse_w = total_j / (RECOVERY_PULSE_TICKS / 60.0)
    local pulse_tau = pulse_w / (KAPPA * RECOVERY_RPM)

    c.kinetic_reserve_j = total_j
    c.pulse_power_w = pulse_w
    c.pulse_tau_nm = pulse_tau
    c.pulse_end_tick = tick + RECOVERY_PULSE_TICKS
    c.last_recovered_j = e_rec
    c.total_recovered_j = (c.total_recovered_j or 0) + e_rec
    c.ready_tick = tick + RESET_FLYWHEEL_TICKS

    mech.set_external_source(unit, RECOVERY_RPM, pulse_tau)
    mc.active_catcher_pulses = mc.active_catcher_pulses or {}
    mc.active_catcher_pulses[unit] = true
    return true
  end

  -- Fallback: hydraulic damping without shafts (6 s reset, zero deadlock)
  c.ready_tick = tick + RESET_HYDRAULIC_TICKS
  c.last_recovered_j = 0
  if mech and mech.set_external_source then
    mech.set_external_source(unit, 0, 0)
  end
  return false
end

-- Find nearest valid catcher matching surface, force, channel, range, readiness, and free slot count.
-- Returns: (target_rec, dist, reason_code, nearest_any_dist)
local function find_matching_catcher(launcher_rec, max_range, needed_slots, tick, mc)
  local lent = launcher_rec.entity
  local sidx = lent.surface_index
  local fidx = lent.force_index
  local channel = sanitize_channel(launcher_rec.custom.channel)
  local lpos = lent.position

  local catcher_units = mc.by_name and mc.by_name[CATCHER_NAME]
  if not catcher_units then
    return nil, nil, "no_catcher", nil
  end

  local any_on_channel = false
  local any_in_range = false
  local any_has_space = false
  local nearest_any_dist = nil

  local best_rec = nil
  local best_dist = math.huge
  local best_unit = math.huge

  for cunit in pairs(catcher_units) do
    local crec = mc.units[cunit]
    local cent = crec and crec.entity
    if cent and cent.valid and cent.surface_index == sidx and cent.force_index == fidx then
      local cch = sanitize_channel(crec.custom and crec.custom.channel)
      if cch == channel then
        any_on_channel = true
        local dx = cent.position.x - lpos.x
        local dy = cent.position.y - lpos.y
        local dist = math.sqrt(dx * dx + dy * dy)
        if nearest_any_dist == nil or dist < nearest_any_dist then
          nearest_any_dist = dist
        end
        if dist <= max_range and dist >= 1.0 then
          any_in_range = true
          local cinv = cent.get_inventory(defines.inventory.chest)
          local free_slots = count_free_chest_slots(cinv)
          local reserved = count_reserved_slots(mc, cunit)
          local avail = free_slots - reserved
          if avail >= needed_slots then
            any_has_space = true
            local ready_tick = (crec.custom and crec.custom.ready_tick) or 0
            local held = is_circuit_held(cent)
            if tick >= ready_tick and not held then
              if dist < best_dist - 1e-6 or (math.abs(dist - best_dist) <= 1e-6 and cunit < best_unit) then
                best_rec = crec
                best_dist = dist
                best_unit = cunit
              end
            end
          end
        end
      end
    end
  end

  if best_rec then
    return best_rec, best_dist, "ok", nearest_any_dist
  end
  if not any_on_channel then
    return nil, nil, "no_catcher", nil
  elseif not any_in_range then
    return nil, nil, "out_of_range", nearest_any_dist
  elseif not any_has_space then
    return nil, nil, "catcher_full", nearest_any_dist
  else
    return nil, nil, "catcher_busy", nearest_any_dist
  end
end

-- ============================================================================
-- Atomic Pod Delivery with 100% Material Conservation Fallback Chain
-- ============================================================================

local function insert_entries_into_inventory(inv, entries)
  if not (inv and inv.valid) then
    return entries, 0
  end
  local overflow = {}
  local delivered_total = 0
  for i = 1, #entries do
    local entry = entries[i]
    if entry.count > 0 and prototypes.item[entry.name] then
      local spec = to_simple_stack(entry)
      local inserted = spec and inv.insert(spec) or 0
      delivered_total = delivered_total + inserted
      local rem = entry.count - inserted
      if rem > 0 then
        local copy = {}
        for k, v in pairs(entry) do copy[k] = v end
        copy.count = rem
        overflow[#overflow + 1] = copy
      end
    end
  end
  return overflow, delivered_total
end

local function find_nearby_backup_catcher(mc, pod)
  local catcher_units = mc.by_name and mc.by_name[CATCHER_NAME]
  if not catcher_units then return nil end
  local tx, ty = pod.to_pos.x, pod.to_pos.y
  local best_rec, best_d2, best_u = nil, 256.0, math.huge -- <= 16 tiles
  for cunit in pairs(catcher_units) do
    local crec = mc.units[cunit]
    local cent = crec and crec.entity
    if cent and cent.valid and cent.surface_index == pod.surface_index
      and cent.force_index == pod.force_index
      and sanitize_channel(crec.custom and crec.custom.channel) == pod.channel then
      local dx = cent.position.x - tx
      local dy = cent.position.y - ty
      local d2 = dx * dx + dy * dy
      if d2 <= best_d2 and (d2 < best_d2 - 1e-6 or cunit < best_u) then
        best_rec, best_d2, best_u = crec, d2, cunit
      end
    end
  end
  return best_rec
end

local function deliver_pod(pod, mc, tick, bus)
  -- Remove from in-flight registry FIRST so a pod can never double-deliver
  mc.in_flight_pods[pod.id] = nil

  local surface = game.surfaces[pod.surface_index]
  if not (surface and surface.valid) then return end
  local force = game.forces[pod.force_index] or game.forces.player

  local remaining = pod.stacks or {}
  local target_rec = mc.units[pod.catcher_unit]
  local target_ent = target_rec and target_rec.entity
  if not (target_ent and target_ent.valid and target_ent.surface_index == pod.surface_index) then
    target_rec = find_nearby_backup_catcher(mc, pod)
    target_ent = target_rec and target_rec.entity
  end

  local delivered_to_catcher = 0
  local impact_pos = pod.to_pos
  local recovered_fw = false

  -- 1. Primary delivery into destination catcher
  if target_ent and target_ent.valid then
    impact_pos = target_ent.position
    local cinv = target_ent.get_inventory(defines.inventory.chest)
    remaining, delivered_to_catcher = insert_entries_into_inventory(cinv, remaining)
    target_rec.custom.total_pods_received = (target_rec.custom.total_pods_received or 0) + 1
    target_rec.custom.total_items_received = (target_rec.custom.total_items_received or 0) + delivered_to_catcher
    recovered_fw = start_catcher_recovery(target_rec, pod.e_shot_j, tick, mc, bus)
  end

  -- 2. Lossless fallback A: if catcher was removed or stuffed mid-flight, try returning overflow to launcher
  if #remaining > 0 then
    local lrec = mc.units[pod.launcher_unit]
    local lent = lrec and lrec.entity
    if lent and lent.valid and lent.surface_index == pod.surface_index then
      local linv = lent.get_inventory(defines.inventory.chest)
      remaining = insert_entries_into_inventory(linv, remaining)
    end
  end

  -- 3. Lossless fallback B: spill any still-undeliverable remainder safely on the ground at impact_pos
  if #remaining > 0 then
    for i = 1, #remaining do
      local entry = remaining[i]
      if entry.count > 0 and prototypes.item[entry.name] then
        local spec = to_simple_stack(entry)
        if spec then
          surface.spill_item_stack{
            position = impact_pos,
            stack = spec,
            enable_looted = true,
            force = force,
            allow_belts = false
          }
        end
      end
    end
  end

  draw_catcher_impact_fx(surface, impact_pos, recovered_fw)
end

-- ============================================================================
-- Sliding Window Helper for `#35` Rail Overheat Protection
-- ============================================================================

local function prune_and_count_recent_shots(shot_ticks, tick)
  if type(shot_ticks) ~= "table" then return 0, {} end
  local cutoff = tick - OVERHEAT_WINDOW_TICKS
  local kept = {}
  for i = 1, #shot_ticks do
    if shot_ticks[i] >= cutoff then
      kept[#kept + 1] = shot_ticks[i]
    end
  end
  return #kept, kept
end

-- ============================================================================
-- Launcher & Catcher Evaluation (Called Every 30 Ticks by Framework)
-- ============================================================================

local function evaluate_launcher(rec, tick, _dt_ticks, bus)
  local entity = rec.entity
  local c = rec.custom
  local mc = get_mc(bus)
  local channel = sanitize_channel(c.channel)
  c.channel = channel

  local proxy = ensure_power_proxy(rec, entity)
  local cur_j = (proxy and proxy.valid and proxy.energy) or 0
  local cap_j = (proxy and proxy.valid and proxy.electric_buffer_size) or MAX_BUFFER_J
  if cap_j <= 0 then cap_j = MAX_BUFFER_J end

  local em = bus.modules and bus.modules.electromagnetism
  local b_sc = (em and em.get_entity_superconducting_field and em.get_entity_superconducting_field(entity)) or 0.0
  b_sc = clamp(b_sc, 0.0, MAX_SC_TESLA)

  local pneu = bus.modules and bus.modules.pneumatic
  local airflow = (pneu and pneu.get_entity_airflow and pneu.get_entity_airflow(entity)) or 0.0

  local d_em = clamp(b_sc / MAX_SC_TESLA, 0.0, 1.0)
  local d_power = clamp(cur_j / cap_j, 0.0, 1.0)
  local d_air = clamp(airflow / 1.0, 0.0, 1.0)

  local max_range = BASE_RANGE + RANGE_PER_TESLA * b_sc
  local max_stacks = math.floor(BASE_STACKS + b_sc)

  -- Salvo interval: 25 s (1500 ticks) at 0 T / 0 airflow -> 4 s (240 ticks) at 20 T / A >= 1.0
  local fire_drive = clamp(0.55 * d_em + 0.45 * d_air, 0.0, 1.0)
  local base_salvo_sec = 25.0 / (1.0 + 5.25 * (fire_drive ^ 0.85))
  local salvo_ticks = math.max(MIN_SALVO_TICKS, math.min(MAX_SALVO_TICKS, math.floor(base_salvo_sec * 60.0 + 0.5)))

  -- Check existing `#35` protection state for rail overheat
  local pstate = protection.get_state(rec.unit_number)
  local tripped = (pstate and pstate.tripped == true) or false
  local derate_mult = (pstate and pstate.derate_mult) or 1.0
  local cur_u = (pstate and pstate.u) or 0.0

  if derate_mult < 0.999 and not tripped then
    -- Gentle derate slowdown before tripping so high-cadence uncooled firing still progresses to trip
    salvo_ticks = math.floor(salvo_ticks / (0.65 + 0.35 * clamp(derate_mult, 0.5, 1.0)) + 0.5)
  end

  local inv = entity.get_inventory(defines.inventory.chest)
  local cand_slots = collect_candidate_slots(inv, max_stacks)
  local pod_stack_count = #cand_slots
  local e_shot_j = BASE_SHOT_J + PER_STACK_J * math.max(1, pod_stack_count)

  local manual_hold = (c.manual_hold == true)
  local circuit_hold = is_circuit_held(entity)
  local next_fire = c.next_fire_tick or 0
  local cooldown_rem = math.max(0, next_fire - tick)

  local status_key = "md-status-no-cargo"
  local status_args = { tostring(channel) }
  local status_level = "warn"
  local bottlenecks = {}
  local linked_catcher_unit = nil
  local nearest_dist = nil

  if tripped then
    status_level = "error"
  elseif manual_hold then
    status_key = "md-status-paused"
    status_args = { tostring(channel) }
    status_level = "warn"
  elseif circuit_hold then
    status_key = "md-status-circuit-hold"
    status_args = { tostring(channel) }
    status_level = "warn"
  elseif pod_stack_count == 0 then
    status_key = "md-status-no-cargo"
    status_args = { tostring(channel) }
    status_level = "ok"
  else
    -- Handshake check against same-channel catchers
    local target_rec, dist, reason, any_dist = find_matching_catcher(rec, max_range, pod_stack_count, tick, mc)
    nearest_dist = any_dist

    if target_rec then
      linked_catcher_unit = target_rec.unit_number
      if cooldown_rem > 0 then
        status_key = "md-status-cooldown"
        status_args = { string.format("%.1f", cooldown_rem / 60.0) }
        status_level = "ok"
      elseif cur_j < e_shot_j then
        status_key = "md-status-charging"
        status_args = { string.format("%.1f", cur_j / 1e6), string.format("%.1f", e_shot_j / 1e6) }
        status_level = "warn"
        bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-md-power" }
      else
        -- Atomic Lossless Launch Transaction!
        local extracted, total_items = extract_selected_slots(inv, cand_slots)
        if #extracted > 0 and total_items > 0 then
          local actual_e_shot = BASE_SHOT_J + PER_STACK_J * #extracted
          proxy.energy = math.max(0, cur_j - actual_e_shot)
          cur_j = proxy.energy
          d_power = clamp(cur_j / cap_j, 0.0, 1.0)

          local flight_ticks = math.max(MIN_FLIGHT_TICKS, math.floor((dist / FLIGHT_SPEED_TPS) * 60.0 + 0.5))
          local pod_id = mc.next_pod_id or 1
          mc.next_pod_id = pod_id + 1

          local from_pos = { x = entity.position.x, y = entity.position.y }
          local to_pos = { x = target_rec.entity.position.x, y = target_rec.entity.position.y }

          mc.in_flight_pods[pod_id] = {
            id = pod_id,
            surface_index = entity.surface_index,
            force_index = entity.force_index,
            channel = channel,
            launcher_unit = rec.unit_number,
            catcher_unit = target_rec.unit_number,
            from_pos = from_pos,
            to_pos = to_pos,
            depart_tick = tick,
            arrive_tick = tick + flight_ticks,
            dist = dist,
            e_shot_j = actual_e_shot,
            stacks = extracted,
            total_items = total_items
          }

          local history = c.shot_ticks or {}
          history[#history + 1] = tick
          c.shot_ticks = history
          c.next_fire_tick = tick + salvo_ticks
          c.total_shots = (c.total_shots or 0) + 1
          c.total_items_sent = (c.total_items_sent or 0) + total_items
          c.last_shot_j = actual_e_shot
          c.last_dist = dist

          draw_launch_burst(entity.surface, from_pos, to_pos)

          status_key = "md-status-ready"
          status_args = { tostring(channel), string.format("%.0f", max_range), tostring(max_stacks) }
          status_level = "ok"
        end
      end
    elseif reason == "no_catcher" then
      status_key = "md-status-no-catcher"
      status_args = { tostring(channel) }
      status_level = "error"
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-md-no-catcher", tostring(channel) }
    elseif reason == "out_of_range" then
      status_key = "md-status-out-of-range"
      status_args = { string.format("%.0f", nearest_dist or 0), string.format("%.0f", max_range) }
      status_level = "error"
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-md-out-of-range" }
    elseif reason == "catcher_full" then
      status_key = "md-status-catcher-full"
      status_args = { tostring(channel) }
      status_level = "warn"
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-md-catcher-full" }
    else
      status_key = "md-status-catcher-busy"
      status_args = { tostring(channel) }
      status_level = "ok"
    end
  end

  -- Advisory hints when running sub-optimally
  if d_air < 0.45 and #bottlenecks < 2 then
    bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-md-airflow" }
  end
  if d_power < 0.25 and #bottlenecks < 2 then
    bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-md-power" }
  end

  -- Evaluate `#35` non-destructive rail overheat protection (manage_disable = false on containers!)
  local recent_shots, pruned_history = prune_and_count_recent_shots(c.shot_ticks, tick)
  c.shot_ticks = pruned_history
  c.recent_shots_30s = recent_shots
  c.max_range = max_range
  c.max_stacks = max_stacks
  c.salvo_sec = salvo_ticks / 60.0
  c.b_sc = b_sc
  c.airflow = airflow
  c.buffer_mj = cur_j / 1e6
  c.linked_catcher_unit = linked_catcher_unit
  c.state_key = status_key

  local deficit = -1.0
  local reason_arg = nil
  if airflow < OVERHEAT_AIR_LOW and (recent_shots >= OVERHEAT_MIN_SHOTS or (cur_u > 0.05 and recent_shots >= 2)) then
    local heat_ratio = clamp((OVERHEAT_AIR_LOW - airflow) / OVERHEAT_AIR_LOW, 0.55, 1.0)
    local cadence_factor = (recent_shots >= OVERHEAT_MIN_SHOTS) and 1.0 or 0.75
    deficit = clamp(heat_ratio * cadence_factor, 0.50, 1.0)
    reason_arg = string.format("%d shots/30s · A=%.2f", recent_shots, airflow)
  elseif airflow < OVERHEAT_AIR_SAFE and recent_shots >= OVERHEAT_MIN_SHOTS then
    -- Neutral band between 0.35 and 0.45 while rapid-firing: slow cooling
    deficit = -0.25
  else
    -- Airflow >= 0.45 OR firing stopped: full natural/forced cooldown
    deficit = -1.0
  end

  -- Count pods currently in flight from this launcher
  local inflight_from_me = 0
  for _, pod in pairs(mc.in_flight_pods) do
    if pod.launcher_unit == rec.unit_number then
      inflight_from_me = inflight_from_me + 1
    end
  end
  c.in_flight_count = inflight_from_me

  -- Update visual rail charge / heat state and container custom_status
  draw_launcher_charge_fx(entity, b_sc, d_power, tripped)
  if tripped then
    local pct = string.format("%.0f%%", (pstate and pstate.recovery_pct) or 0)
    set_custom_status_safe(entity, {
      diode = (pstate and pstate.state == "recovering") and defines.entity_status_diode.yellow or defines.entity_status_diode.red,
      label = (pstate and pstate.state == "recovering")
        and { "er-protection.custom-recovering", pct }
        or { "er-protection.custom-tripped" }
    })
  else
    local diode = (status_level == "error") and defines.entity_status_diode.red
      or ((status_level == "warn") and defines.entity_status_diode.yellow or defines.entity_status_diode.green)
    local lbl = { "er-megacore." .. status_key }
    for i = 1, #status_args do lbl[#lbl + 1] = status_args[i] end
    set_custom_status_safe(entity, { diode = diode, label = lbl })
  end

  local custom_status_text = { "er-megacore." .. status_key }
  for i = 1, #status_args do custom_status_text[#custom_status_text + 1] = status_args[i] end

  local dims = {
    {
      id = "em_field",
      label_key = "dim-em-field",
      label_fallback = "Superconducting Field",
      weight = 0.45,
      norm = d_em,
      raw_value = b_sc,
      value_text = string.format("%.1f / %.0f T (R=%.0f)", b_sc, MAX_SC_TESLA, max_range),
      status = (d_em >= 0.50 and "ok") or (d_em > 0.05 and "warn") or "low"
    },
    {
      id = "pulse_power",
      label_key = "dim-pulse-power",
      label_fallback = "Pulse Capacitor Charge",
      weight = 0.30,
      norm = d_power,
      raw_value = cur_j / 1e6,
      value_text = string.format("%.1f / %.0f MJ", cur_j / 1e6, cap_j / 1e6),
      status = (cur_j >= e_shot_j and "ok") or (cur_j > 0 and "warn") or "low"
    },
    {
      id = "rail_airflow",
      label_key = "dim-rail-airflow",
      label_fallback = "Rail Cooling Airflow",
      weight = 0.25,
      norm = d_air,
      raw_value = airflow,
      value_text = string.format("A=%.2f (%.1f s)", airflow, salvo_ticks / 60.0),
      status = (airflow >= OVERHEAT_AIR_SAFE and "ok") or (airflow >= OVERHEAT_AIR_LOW and "warn") or "low"
    }
  }

  local extra_metrics = {
    { label = { "er-megacore.metric-md-channel" }, value = string.format("Ch.%d", channel) },
    { label = { "er-megacore.metric-md-range" }, value = string.format("%.0f tiles · %d stacks", max_range, max_stacks) },
    { label = { "er-megacore.metric-md-salvo" }, value = string.format("%.1f s (%d / 30s)", salvo_ticks / 60.0, recent_shots) },
    { label = { "er-megacore.metric-md-inflight" }, value = string.format("%d pods · %d sent", inflight_from_me, c.total_shots or 0) }
  }

  return {
    dims = dims,
    prod_bonus = 0.0,
    prot_opts = {
      deficit = deficit,
      k_up = OVERHEAT_K_UP,
      k_down = OVERHEAT_K_DOWN,
      reason_key = "mass-driver-rail-overheat",
      recovery_key = "mass-driver-cool-rails",
      reason_arg = reason_arg,
      manage_disable = false
    },
    extra = {
      skip_local_effect = true,
      custom_status_text = tripped and nil or custom_status_text,
      status_level = status_level,
      bottlenecks = bottlenecks,
      extra_metrics = extra_metrics
    }
  }
end

local function evaluate_catcher(rec, tick, _dt_ticks, bus)
  local entity = rec.entity
  local c = rec.custom
  local mc = get_mc(bus)
  local channel = sanitize_channel(c.channel)
  c.channel = channel

  -- Keep kinetic recovery pulse strictly synchronized & bounded
  local recovering = update_catcher_pulse(rec, tick, mc, bus)
  local has_fw, net = catcher_has_flywheel_network(rec.unit_number, bus)

  local inv = entity.get_inventory(defines.inventory.chest)
  local free_slots, slot_limit = count_free_chest_slots(inv)
  local reserved = count_reserved_slots(mc, rec.unit_number)
  local avail_slots = math.max(0, free_slots - reserved)
  local d_buffer = (slot_limit > 0) and clamp(avail_slots / math.max(1, slot_limit), 0.0, 1.0) or 0.0
  local d_fw = has_fw and 1.0 or 0.0

  local ready_rem = math.max(0, (c.ready_tick or 0) - tick)
  local pulse_rem = (recovering and c.pulse_end_tick) and math.max(0, c.pulse_end_tick - tick) or 0
  local pulse_mw = recovering and ((c.pulse_power_w or 0) / 1e6) or 0.0
  local circuit_hold = is_circuit_held(entity)

  c.has_flywheel = has_fw
  c.free_slots = free_slots
  c.available_slots = avail_slots
  c.reserved_slots = reserved
  c.reset_sec = has_fw and (RESET_FLYWHEEL_TICKS / 60.0) or (RESET_HYDRAULIC_TICKS / 60.0)

  local status_text, status_level
  local bottlenecks = {}

  if circuit_hold then
    status_text = { "er-megacore.md-status-circuit-hold", tostring(channel) }
    status_level = "warn"
  elseif avail_slots <= 0 then
    status_text = { "er-megacore.md-status-catcher-full-self", tostring(channel) }
    status_level = "warn"
    bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-md-catcher-full" }
  elseif recovering then
    status_text = {
      "er-megacore.md-status-catcher-recovering",
      string.format("%.2f", pulse_mw),
      string.format("%.1f", pulse_rem / 60.0)
    }
    status_level = "ok"
  elseif ready_rem > 0 then
    status_text = { "er-megacore.md-status-catcher-reset", string.format("%.1f", ready_rem / 60.0) }
    status_level = "ok"
  else
    status_text = { "er-megacore.md-status-catcher-ready", tostring(channel), tostring(avail_slots) }
    status_level = "ok"
  end

  if not has_fw then
    bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-md-flywheel" }
  end

  local diode = (status_level == "warn") and defines.entity_status_diode.yellow or defines.entity_status_diode.green
  set_custom_status_safe(entity, { diode = diode, label = status_text })

  if recovering and rendering and rendering.draw_circle and entity.surface and entity.surface.valid then
    rendering.draw_circle{
      surface = entity.surface,
      target = entity.position,
      radius = 2.15,
      width = 3,
      filled = false,
      color = { r = 1.00, g = 0.80, b = 0.25, a = 0.72 },
      time_to_live = 34
    }
  end

  local fw_mj = (net and net.flywheel_joules or 0) / 1e6
  local fw_cap_mj = (net and net.flywheel_capacity_j or 0) / 1e6

  local dims = {
    {
      id = "flywheel_damping",
      label_key = "dim-flywheel-damping",
      label_fallback = "Flywheel Kinetic Recovery",
      weight = 0.60,
      norm = d_fw,
      raw_value = has_fw and 1 or 0,
      value_text = has_fw
        and string.format("%.1f / %.1f MJ (3.0 s)", fw_mj, fw_cap_mj)
        or "Hydraulic Fallback (6.0 s)",
      status = has_fw and "ok" or "warn"
    },
    {
      id = "catcher_buffer",
      label_key = "dim-catcher-buffer",
      label_fallback = "Receiver Buffer Capacity",
      weight = 0.40,
      norm = d_buffer,
      raw_value = avail_slots,
      value_text = string.format("%d / %d free (%d in-flight)", avail_slots, slot_limit, reserved),
      status = (avail_slots >= 8 and "ok") or (avail_slots > 0 and "warn") or "low"
    }
  }

  local extra_metrics = {
    { label = { "er-megacore.metric-md-channel" }, value = string.format("Ch.%d", channel) },
    {
      label = { "er-megacore.metric-md-recovery" },
      value = recovering
        and string.format("%.2f MW · %.1f s (%.1f MJ total)", pulse_mw, pulse_rem / 60.0, (c.total_recovered_j or 0) / 1e6)
        or string.format("Standby (%.1f MJ total)", (c.total_recovered_j or 0) / 1e6)
    },
    {
      label = { "er-megacore.metric-md-catcher-state" },
      value = string.format("%d pods · %d items", c.total_pods_received or 0, c.total_items_received or 0)
    }
  }

  return {
    dims = dims,
    prod_bonus = 0.0,
    prot_opts = nil,
    extra = {
      skip_local_effect = true,
      custom_status_text = status_text,
      status_level = status_level,
      bottlenecks = bottlenecks,
      extra_metrics = extra_metrics
    }
  }
end

-- ============================================================================
-- Plugin Export
-- ============================================================================

return {
  entity_names = { LAUNCHER_NAME, CATCHER_NAME },
  floor_mult   = 0.20,
  max_mult     = 2.50,
  curve_gamma  = 1.25,
  needs_tick   = true,

  on_built = function(rec, entity, _bus)
    local c = rec.custom
    c.channel = sanitize_channel(c.channel or 1)
    if entity.name == LAUNCHER_NAME then
      c.next_fire_tick = c.next_fire_tick or 0
      c.shot_ticks = c.shot_ticks or {}
      c.total_shots = c.total_shots or 0
      c.total_items_sent = c.total_items_sent or 0
      c.manual_hold = (c.manual_hold == true)
      ensure_power_proxy(rec, entity)
    elseif entity.name == CATCHER_NAME then
      c.ready_tick = c.ready_tick or 0
      c.kinetic_reserve_j = c.kinetic_reserve_j or 0
      c.total_recovered_j = c.total_recovered_j or 0
      c.total_pods_received = c.total_pods_received or 0
      c.total_items_received = c.total_items_received or 0
    end
  end,

  on_removed = function(rec, unit, surface_index, bounds, _event, bus)
    if rec and rec.name == LAUNCHER_NAME then
      destroy_power_proxy(rec)
      -- Also sweep any orphaned co-located proxy at the launcher's footprint
      local surf = surface_index and game.surfaces[surface_index]
      if surf and surf.valid and bounds then
        local cx = (bounds.x1 + bounds.x2 + 1) * 0.5
        local cy = (bounds.y1 + bounds.y2 + 1) * 0.5
        local stray = surf.find_entities_filtered{
          name = POWER_PROXY_NAME,
          position = { x = cx, y = cy },
          radius = 0.6
        }
        for i = 1, #stray do
          if stray[i] and stray[i].valid then stray[i].destroy() end
        end
      end
    elseif rec and rec.name == CATCHER_NAME then
      local mech = bus and bus.modules and bus.modules.mechanical
      if mech and mech.set_external_source then
        mech.set_external_source(unit, 0, 0)
      end
      local mc = get_mc(bus)
      if mc and mc.active_catcher_pulses then
        mc.active_catcher_pulses[unit] = nil
      end
    end
  end,

  on_controls_changed = function(rec, _entity, _bus)
    if rec and rec.custom then
      rec.custom.channel = sanitize_channel(rec.custom.channel)
    end
  end,

  evaluate = function(rec, tick, dt_ticks, bus)
    if rec.name == LAUNCHER_NAME then
      return evaluate_launcher(rec, tick, dt_ticks, bus)
    elseif rec.name == CATCHER_NAME then
      return evaluate_catcher(rec, tick, dt_ticks, bus)
    end
    return { dims = {}, extra = { skip_local_effect = true } }
  end,

  on_tick = function(tick, mc, bus)
    if not mc then return end
    local pods = mc.in_flight_pods
    local pulses = mc.active_catcher_pulses
    local has_pods = (pods ~= nil and next(pods) ~= nil)
    local has_pulses = (pulses ~= nil and next(pulses) ~= nil)
    if not has_pods and not has_pulses then
      return
    end

    -- 1. Advance in-flight ballistic pods deterministically (sorted by pod id on arrival)
    if has_pods then
      local arrived = nil
      for pod_id, pod in pairs(pods) do
        if tick >= (pod.arrive_tick or 0) then
          arrived = arrived or {}
          arrived[#arrived + 1] = pod_id
        else
          local surface = game.surfaces[pod.surface_index]
          if surface and surface.valid then
            draw_pod_frame(surface, pod, tick)
          else
            pods[pod_id] = nil
          end
        end
      end
      if arrived then
        table.sort(arrived)
        for i = 1, #arrived do
          local pod = pods[arrived[i]]
          if pod then
            deliver_pod(pod, mc, tick, bus)
          end
        end
      end
    end

    -- 2. Terminate expired catcher kinetic recovery pulses on exact tick for strict <45% conservation
    if has_pulses then
      local done = nil
      for cunit in pairs(pulses) do
        local crec = mc.units and mc.units[cunit]
        if not (crec and crec.entity and crec.entity.valid) then
          done = done or {}
          done[#done + 1] = cunit
        else
          local c = crec.custom
          if not (c and c.pulse_end_tick) or tick >= c.pulse_end_tick then
            done = done or {}
            done[#done + 1] = cunit
          end
        end
      end
      if done then
        local mech = bus and bus.modules and bus.modules.mechanical
        for i = 1, #done do
          local cunit = done[i]
          pulses[cunit] = nil
          local crec = mc.units and mc.units[cunit]
          if crec and crec.custom then
            crec.custom.kinetic_reserve_j = 0
            crec.custom.pulse_power_w = 0
            crec.custom.pulse_tau_nm = 0
            crec.custom.pulse_end_tick = nil
          end
          if mech and mech.set_external_source then
            mech.set_external_source(cunit, 0, 0)
          end
        end
      end
    end
  end,

  get_actions = function(rec, localised, _bus)
    local T = inspect.translator(localised, "er-megacore")
    local ch = sanitize_channel(rec.custom and rec.custom.channel)
    local next_ch = (ch % MAX_CHANNEL) + 1
    local prev_ch = ((ch - 2) % MAX_CHANNEL) + 1
    local actions = {
      {
        id = "channel_next",
        caption = T("btn-md-channel-next", "Channel +1 (Ch.%s -> Ch.%s)", tostring(ch), tostring(next_ch))
      },
      {
        id = "channel_prev",
        caption = T("btn-md-channel-prev", "Channel -1 (Ch.%s -> Ch.%s)", tostring(ch), tostring(prev_ch))
      }
    }
    if rec.name == LAUNCHER_NAME then
      local held = (rec.custom and rec.custom.manual_hold == true)
      actions[#actions + 1] = {
        id = "toggle_manual_hold",
        caption = held
          and T("btn-md-resume", "Resume Launch")
          or  T("btn-md-pause", "Hold Fire (Safe Lock)")
      }
    end
    return actions
  end,

  on_gui_action = function(rec, action_id, _player, value, _bus)
    local c = rec.custom
    local ch = sanitize_channel(c.channel)
    if action_id == "channel_next" then
      c.channel = (ch % MAX_CHANNEL) + 1
      return true
    elseif action_id == "channel_prev" then
      c.channel = ((ch - 2) % MAX_CHANNEL) + 1
      return true
    elseif action_id == "set_channel" and value ~= nil then
      c.channel = sanitize_channel(value)
      return true
    elseif action_id == "toggle_manual_hold" and rec.name == LAUNCHER_NAME then
      c.manual_hold = not (c.manual_hold == true)
      return true
    end
    return false
  end,

  get_selection_overlay = function(rec, entity, bus)
    if not (entity and entity.valid) then return nil end
    local mc = get_mc(bus)
    if not mc then return nil end
    local channel = sanitize_channel(rec.custom and rec.custom.channel)
    local primitives = {}
    local pos = entity.position

    if entity.name == LAUNCHER_NAME then
      local max_r = (rec.custom and rec.custom.max_range) or BASE_RANGE
      local catcher_units = mc.by_name and mc.by_name[CATCHER_NAME]
      if catcher_units then
        local shown = 0
        for cunit in pairs(catcher_units) do
          if shown >= 12 then break end
          local crec = mc.units[cunit]
          local cent = crec and crec.entity
          if cent and cent.valid and cent.surface_index == entity.surface_index
            and cent.force_index == entity.force_index
            and sanitize_channel(crec.custom and crec.custom.channel) == channel then
            local dx = cent.position.x - pos.x
            local dy = cent.position.y - pos.y
            local dist = math.sqrt(dx * dx + dy * dy)
            local in_range = (dist <= max_r)
            local col = in_range
              and { r = 0.26, g = 0.92, b = 1.00, a = 0.72 }
              or  { r = 1.00, g = 0.36, b = 0.24, a = 0.55 }
            primitives[#primitives + 1] = {
              type = "line",
              from = pos,
              to = cent.position,
              color = col,
              width = 2.5
            }
            primitives[#primitives + 1] = {
              type = "circle",
              target = cent.position,
              radius = 2.8,
              color = col,
              width = 2.5,
              filled = false
            }
            shown = shown + 1
          end
        end
      end
      -- Local range halo around launcher
      primitives[#primitives + 1] = {
        type = "circle",
        target = pos,
        radius = math.min(48.0, max_r),
        color = { r = 0.30, g = 0.85, b = 1.00, a = 0.35 },
        width = 2.0,
        filled = false
      }
    elseif entity.name == CATCHER_NAME then
      -- Highlight paired same-channel launchers pointing to this catcher
      local launcher_units = mc.by_name and mc.by_name[LAUNCHER_NAME]
      if launcher_units then
        local shown = 0
        for lunit in pairs(launcher_units) do
          if shown >= 12 then break end
          local lrec = mc.units[lunit]
          local lent = lrec and lrec.entity
          if lent and lent.valid and lent.surface_index == entity.surface_index
            and lent.force_index == entity.force_index
            and sanitize_channel(lrec.custom and lrec.custom.channel) == channel then
            local max_r = (lrec.custom and lrec.custom.max_range) or BASE_RANGE
            local dx = lent.position.x - pos.x
            local dy = lent.position.y - pos.y
            local dist = math.sqrt(dx * dx + dy * dy)
            local col = (dist <= max_r)
              and { r = 0.35, g = 0.96, b = 0.65, a = 0.68 }
              or  { r = 1.00, g = 0.48, b = 0.25, a = 0.48 }
            primitives[#primitives + 1] = {
              type = "line",
              from = lent.position,
              to = pos,
              color = col,
              width = 2.0
            }
            shown = shown + 1
          end
        end
      end
    end

    return (#primitives > 0) and primitives or nil
  end
}
