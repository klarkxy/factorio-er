-- Factorio: Megastructures — Wave 1 Core #1: Bucket-Wheel Excavator Hub Runtime
-- Entity: er-bucket-wheel-excavator (7x7 mining-drill, 35x35 quarry coverage)
-- Physics Synergy (floor 0.15x -> max 2.50x, gamma 1.25):
--   1. mech_torque  (0.45): rigid W/E shaft RPM/90 * alpha; 160 N*m base with 2 s / 6 s 260 N*m hard-rock seams
--   2. airflow_dust (0.30): open-air dust suppression curtain (A >= 1.2 full)
--   3. bearing_lube (0.25): adjacent South-edge {-1..1, +4} or inlet fluid: water <=30 C (20/s -> 0.65), lubricant (6/s -> 1.0)
-- #35 Protection: dust-curtain failure (airflow < 0.35 while mining at score >= 0.45) trips safely in 20 s,
--   auto-recovers in 12 s once airflow >= 0.50 or load drops below 0.45 (0 HP loss).

local energy = require("scripts.util.energy")
local protection = require("scripts.util.protection")

local BASE_TAU_NM = 160.0
local HARD_ROCK_TAU_NM = 260.0
local ROCK_CYCLE_TICKS = 360
local ROCK_NORMAL_TICKS = 240 -- 0..239 normal (4 s), 240..359 hard-rock seam (2 s)

local TARGET_RPM = 90.0
local TARGET_AIRFLOW = 1.20
local LUBRICANT_RATE_PER_SEC = 6.0
local WATER_RATE_PER_SEC = 20.0
local WATER_MAX_TEMP_C = 30.0

local DUST_TRIP_SCORE_MIN = 0.45
local DUST_LOW_AIRFLOW = 0.35
local DUST_RECOVER_AIRFLOW = 0.50

-- Only draw bearing lubricant/water from dedicated fluid conduits/storage tanks
-- (never siphon process fluids out of adjacent crafting/thermal machines).
local FLUID_SUPPLY_TYPES = {
  ["pipe"] = true,
  ["pipe-to-ground"] = true,
  ["storage-tank"] = true,
  ["pump"] = true,
  ["infinity-pipe"] = true
}

local EXCLUDED_TANK_NAMES = {
  ["er-steam-engine"] = true,
  ["er-high-pressure-turbine"] = true,
  ["er-molten-pool"] = true
}

local S = defines.entity_status

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function read_box_fluid(ent, idx)
  if not (ent and ent.valid) or idx < 1 or idx > (ent.fluids_count or 0) then
    return nil, false
  end
  if ent.has_fluid_segment(idx) then
    local sf = ent.get_fluid_segment_fluid(idx)
    if sf and (sf.amount or 0) > 0.001 then
      return sf, true
    end
  end
  local f = ent.get_fluid(idx)
  if f and (f.amount or 0) > 0.001 then
    return f, false
  end
  return nil, false
end

local function take_box_fluid(ent, idx, amount, use_segment)
  if not (ent and ent.valid) or amount <= 1e-6 or idx < 1 or idx > (ent.fluids_count or 0) then
    return 0.0
  end
  local rem
  if use_segment and ent.has_fluid_segment(idx) then
    rem = ent.remove_fluid_segment_fluid(idx, amount)
  else
    rem = ent.remove_fluid(idx, amount)
  end
  if type(rem) == "table" then
    return rem.amount or 0.0
  elseif type(rem) == "number" then
    return rem
  end
  return 0.0
end

-- Sample bearing lubricant (preferred, 6/s -> up to 1.0) or cool water (<= 30 C, 20/s -> up to 0.65)
-- from adjacent South-edge {-1..1, +4} fluid pipes/tanks (rotated by entity.direction),
-- plus the drill's own input_fluid_box if it holds lubricant or cool water (never touches sulfuric acid!).
-- Scales continuously with actual consumed/available ratio so partial flow cannot grant 100% credit.
local function sample_and_consume_bearing_fluid(entity, dt_sec, consume, bus)
  local grid = bus and bus.grid
  local surface = entity.surface
  if not (surface and surface.valid) then
    return 0.0, "none", 0.0
  end

  local unit = entity.unit_number
  local pos = entity.position
  local dir = grid and grid.snap_cardinal(entity.direction) or entity.direction
  local eff_dt = consume and math.max(0.0, dt_sec or 0.0) or 0.5
  local need_lube = LUBRICANT_RATE_PER_SEC * eff_dt
  local need_water = WATER_RATE_PER_SEC * eff_dt

  local candidates = {}
  local seen_units = {}

  local function add_candidate(e)
    if not (e and e.valid) then return end
    local fc = e.fluids_count or 0
    if fc < 1 then return end
    local eu = e.unit_number
    if eu then
      if seen_units[eu] then return end
      seen_units[eu] = true
    end
    candidates[#candidates + 1] = e
  end

  -- 1. Scan the 3 rotated tiles immediately south of the 7x7 hull: local {-1..1, +4}
  --    Strictly restrict to fluid transport/storage entities so adjacent machines are never siphoned.
  local rx1, ry1 = -1.45, 3.55
  local rx2, ry2 =  1.45, 4.45
  if grid and grid.rotate_offset then
    rx1, ry1 = grid.rotate_offset(rx1, ry1, dir)
    rx2, ry2 = grid.rotate_offset(rx2, ry2, dir)
  end
  local found = surface.find_entities_filtered({
    area = {
      { pos.x + math.min(rx1, rx2), pos.y + math.min(ry1, ry2) },
      { pos.x + math.max(rx1, rx2), pos.y + math.max(ry1, ry2) }
    }
  })
  for i = 1, #found do
    local nb = found[i]
    if nb and nb.valid and nb.unit_number ~= unit
      and FLUID_SUPPLY_TYPES[nb.type]
      and not EXCLUDED_TANK_NAMES[nb.name] then
      add_candidate(nb)
    end
  end

  -- 2. Also allow direct connection into the drill's South input_fluid_box when mining dry ore
  add_candidate(entity)

  local best_lube = nil
  local best_water = nil

  for i = 1, #candidates do
    local cand = candidates[i]
    local fc = cand.fluids_count or 0
    for idx = 1, fc do
      local f, use_seg = read_box_fluid(cand, idx)
      if f then
        local amt = f.amount or 0.0
        if f.name == "lubricant" and amt > 0.01 then
          if (not best_lube) or amt > best_lube.amount then
            best_lube = { entity = cand, idx = idx, use_seg = use_seg, amount = amt, temp = f.temperature or 15.0 }
          end
        elseif f.name == "water" and (f.temperature or 15.0) <= WATER_MAX_TEMP_C and amt > 0.01 then
          if (not best_water) or amt > best_water.amount then
            best_water = { entity = cand, idx = idx, use_seg = use_seg, amount = amt, temp = f.temperature or 15.0 }
          end
        end
      end
    end
  end

  local lube_pot = (best_lube and need_lube > 1e-6)
    and clamp(best_lube.amount / need_lube, 0.0, 1.0) * 1.0 or 0.0
  local water_pot = (best_water and need_water > 1e-6)
    and clamp(best_water.amount / need_water, 0.0, 1.0) * 0.65 or 0.0

  if best_lube and lube_pot >= water_pot and lube_pot > 0.0 then
    if consume and need_lube > 1e-6 then
      local taken = take_box_fluid(best_lube.entity, best_lube.idx, need_lube, best_lube.use_seg)
      local ratio = clamp(taken / need_lube, 0.0, 1.0)
      if ratio > 0.001 then
        return 1.0 * ratio, "lubricant", taken / math.max(1.0 / 60.0, eff_dt)
      end
    else
      return lube_pot, "lubricant", LUBRICANT_RATE_PER_SEC * lube_pot
    end
  end

  if best_water and water_pot > 0.0 then
    if consume and need_water > 1e-6 then
      local taken = take_box_fluid(best_water.entity, best_water.idx, need_water, best_water.use_seg)
      local ratio = clamp(taken / need_water, 0.0, 1.0)
      if ratio > 0.001 then
        return 0.65 * ratio, "water", taken / math.max(1.0 / 60.0, eff_dt)
      end
    else
      return water_pot, "water", WATER_RATE_PER_SEC * (water_pot / 0.65)
    end
  end

  return 0.0, "none", 0.0
end

local SOURCE_BASE_RPM0 = {
  hand_crank     = 60.0,
  windmill       = 90.0,
  large_windmill = 60.0,
  waterwheel     = 60.0,
  combustion     = 90.0,
  steam          = 120.0,
  hp_turbine     = 180.0,
  motor          = 120.0,
  megacore_source = 120.0
}

-- Estimate the mechanical synergy d_mech this excavator would receive if unpaused on its
-- current shaft network (accounting for standby metered prime movers like steam/combustion/motor
-- that idled solely because tripping unloaded this sole consumer, while immediately reflecting
-- any swap to a lower-speed/lower-torque drive, gear step-down, or disconnected clutch).
local function estimate_potential_d_mech(unit, bus)
  local mechanical = bus and bus.modules and bus.modules.mechanical
  if not (mechanical and mechanical.get_network_info) then return 0.0 end
  local net = mechanical.get_network_info(unit)
  if not net or net.gear_conflict then return 0.0 end

  local mech = bus.storage and bus.storage.get().mechanical
  local mech_nodes = mech and mech.nodes
  local subshafts = mech and mech.subshafts
  if not (mech_nodes and subshafts) then return 0.0 end

  local my_node = mech_nodes[unit]
  local my_sub = my_node and my_node.sub_id and subshafts[my_node.sub_id]
  local my_rho = (my_sub and my_sub.rho) or 1.0

  local pot_tau_raw_ref = 0.0
  local rated_torque_ref = 0.0
  local weighted_rpm_num = 0.0
  local sources = net.sources
  if type(sources) == "table" then
    for i = 1, #sources do
      local sn = mech_nodes[sources[i]]
      if sn then
        local s_sub = sn.sub_id and subshafts[sn.sub_id]
        local s_rho = (s_sub and s_sub.rho) or 1.0
        local s_eff = (s_sub and s_sub.mesh_eff) or 1.0
        local kind = sn.kind
        local src_rpm0 = ((kind == "motor" or kind == "megacore_source") and sn.ext_rpm0 and sn.ext_rpm0 > 0)
          and sn.ext_rpm0 or (SOURCE_BASE_RPM0[kind] or 60.0)
        local src_tau = 0.0
        if kind == "steam" or kind == "hp_turbine" or kind == "combustion" then
          src_tau = math.max(sn.last_tau_out or 0.0, sn.potential_tau or 0.0)
        elseif kind == "motor" then
          local ent = sn.entity
          if ent and ent.valid and not ent.disabled_by_control_behavior and (ent.energy or 0.0) > 1000.0 then
            src_tau = math.max(sn.last_tau_out or 0.0, sn.ext_tau or 85.0)
          end
        else
          src_tau = math.max(0.0, sn.last_tau_out or 0.0)
        end
        if src_tau > 0.01 then
          local t_ideal = src_tau * s_rho
          pot_tau_raw_ref = pot_tau_raw_ref + t_ideal * s_eff
          rated_torque_ref = rated_torque_ref + t_ideal
          weighted_rpm_num = weighted_rpm_num + src_tau * src_rpm0
        end
      end
    end
  end

  if rated_torque_ref <= 0.01 then return 0.0 end
  local nom_root_rpm = weighted_rpm_num / rated_torque_ref
  local pot_tau_avail_ref = math.max(0.0, pot_tau_raw_ref - (net.tau_loss or 0.0))
  local my_load_ref = BASE_TAU_NM * my_rho
  local pot_tau_demand_ref = math.max(my_load_ref, (net.tau_demand or 0.0) + my_load_ref)
  local pot_alpha = clamp(pot_tau_avail_ref / math.max(1e-3, pot_tau_demand_ref), 0.0, 1.0)
  local pot_local_rpm = nom_root_rpm * my_rho * pot_alpha
  return clamp((pot_local_rpm / TARGET_RPM) * pot_alpha, 0.0, 1.0)
end

return {
  entity_names = { "er-bucket-wheel-excavator" },
  floor_mult   = 0.15,
  max_mult     = 2.50,
  curve_gamma  = 1.25,

  on_built = function(rec, _entity, _bus)
    local now = (game and game.tick) or 0
    rec.custom.built_tick = now
    rec.custom.last_lube_tick = now
    rec.custom.hard_rock = false
    rec.custom.target_tau = BASE_TAU_NM
    rec.custom.lube_mode = "none"
    rec.custom.last_d_lube = nil
    rec.custom.was_mining = false
  end,

  evaluate = function(rec, tick, dt_ticks, bus)
    local entity = rec.entity
    local unit = rec.unit_number
    local custom = rec.custom

    local built_tick = custom.built_tick or 0
    local phase = (tick - built_tick) % ROCK_CYCLE_TICKS
    local is_hard_rock = phase >= ROCK_NORMAL_TICKS
    local target_tau = is_hard_rock and HARD_ROCK_TAU_NM or BASE_TAU_NM

    local prev_p = protection.get_state(unit)
    local is_tripped = prev_p and prev_p.tripped == true
    local st = entity.status
    local is_mining = (not is_tripped) and (st == S.working or st == S.low_power)
    if is_mining then
      custom.was_mining = true
    elseif st == S.no_minable_resources or st == S.disabled_by_control_behavior then
      custom.was_mining = false
    end

    -- Apply dynamic hard-rock torque load to rigid shaft solver (unload cleanly when tripped)
    local mechanical = bus and bus.modules and bus.modules.mechanical
    local rpm, alpha = 0.0, 1.0
    if mechanical then
      if mechanical.set_dynamic_load then
        mechanical.set_dynamic_load(unit, is_tripped and 0.0 or target_tau)
      end
      if mechanical.get_machine_rpm then
        local r, a = mechanical.get_machine_rpm(unit)
        rpm = math.max(0.0, r or 0.0)
        alpha = clamp(a or 1.0, 0.0, 1.0)
      end
    end

    -- Sample open-air dust suppression curtain
    local pneu = bus and bus.modules and bus.modules.pneumatic
    local airflow = 0.0
    if pneu and pneu.get_entity_airflow then
      airflow = math.max(0.0, pneu.get_entity_airflow(entity) or 0.0)
    end

    -- Sample & consume adjacent bearing coolant / lubricant using true elapsed ticks
    -- so repeated same-tick force_sync() calls never double-drain fluid.
    local elapsed_ticks
    if custom.last_lube_tick ~= nil then
      elapsed_ticks = math.max(0, tick - custom.last_lube_tick)
    else
      elapsed_ticks = math.max(0, dt_ticks or 0)
    end

    local d_lube, lube_mode, lube_rate
    if is_mining then
      if elapsed_ticks > 0 then
        local consume_dt_sec = math.min(2.0, elapsed_ticks / 60.0)
        d_lube, lube_mode, lube_rate = sample_and_consume_bearing_fluid(entity, consume_dt_sec, true, bus)
        custom.last_lube_tick = tick
        custom.last_d_lube = d_lube
        custom.lube_mode = lube_mode
        custom.lube_rate = lube_rate
      elseif custom.last_d_lube ~= nil then
        d_lube = custom.last_d_lube
        lube_mode = custom.lube_mode or "none"
        lube_rate = custom.lube_rate or 0.0
      else
        d_lube, lube_mode, lube_rate = sample_and_consume_bearing_fluid(entity, 0.5, false, bus)
        custom.last_lube_tick = tick
        custom.last_d_lube = d_lube
      end
    else
      d_lube, lube_mode, lube_rate = sample_and_consume_bearing_fluid(entity, 0.5, false, bus)
      custom.last_lube_tick = tick
      custom.last_d_lube = d_lube
    end

    local d_mech = clamp((rpm / TARGET_RPM) * alpha, 0.0, 1.0)
    local d_air  = clamp(airflow / TARGET_AIRFLOW, 0.0, 1.0)

    local score = clamp(0.45 * d_mech + 0.30 * d_air + 0.25 * d_lube, 0.0, 1.0)

    custom.hard_rock = is_hard_rock
    custom.target_tau = target_tau
    custom.lube_mode = lube_mode
    custom.lube_rate = lube_rate
    custom.rpm = rpm
    custom.alpha = alpha
    custom.airflow = airflow

    -- #35 Deterministic Dust-Clog Protection (0 HP loss, auto-recovery)
    local deficit = -1.0
    if is_tripped then
      -- Evaluate live potential shaft drive so a dedicated standby prime mover keeps the trip
      -- latched (preventing oscillation without airflow), while swapping to a weaker/lower-speed
      -- prime mover or stepping down gears (< 0.45 potential score) cleanly unlocks recovery.
      local effective_d_mech = math.max(d_mech, estimate_potential_d_mech(unit, bus))
      local trip_hold_score = clamp(0.45 * effective_d_mech + 0.30 * d_air + 0.25 * d_lube, 0.0, 1.0)
      if trip_hold_score >= DUST_TRIP_SCORE_MIN - 1e-6 and airflow < DUST_RECOVER_AIRFLOW then
        deficit = 0.25
      else
        deficit = -1.0
      end
    elseif is_mining and score >= DUST_TRIP_SCORE_MIN - 1e-6 then
      if airflow < DUST_LOW_AIRFLOW then
        deficit = clamp((DUST_LOW_AIRFLOW - airflow) / DUST_LOW_AIRFLOW, 0.5, 1.0)
      elseif airflow < DUST_RECOVER_AIRFLOW then
        deficit = -0.25
      else
        deficit = -1.0
      end
    end

    local lube_text
    if lube_mode == "lubricant" then
      lube_text = { "er-megacore.val-lube-lubricant" }
    elseif lube_mode == "water" then
      lube_text = { "er-megacore.val-lube-water" }
    else
      lube_text = { "er-megacore.val-lube-none" }
    end

    local dims = {
      {
        id = "mech_torque",
        label_key = "dim-mech-torque",
        label_fallback = "Shaft Torque & Speed",
        weight = 0.45,
        norm = d_mech,
        raw_value = rpm,
        value_text = string.format("%s · %s (α=%.2f)", energy.format_rpm(rpm), energy.format_torque(target_tau), alpha),
        status = d_mech >= 0.85 and "ok" or (d_mech >= 0.35 and "warn" or "low")
      },
      {
        id = "airflow_dust",
        label_key = "dim-airflow-dust",
        label_fallback = "Dust Suppression Airflow",
        weight = 0.30,
        norm = d_air,
        raw_value = airflow,
        value_text = string.format("A = %.2f / %.2f", airflow, TARGET_AIRFLOW),
        status = d_air >= 0.80 and "ok" or (airflow >= DUST_LOW_AIRFLOW and "warn" or "low")
      },
      {
        id = "bearing_lube",
        label_key = "dim-bearing-lube",
        label_fallback = "Bearing Coolant / Lubricant",
        weight = 0.25,
        norm = d_lube,
        raw_value = lube_rate,
        value_text = lube_text,
        status = d_lube >= 0.95 and "ok" or (d_lube >= 0.50 and "warn" or "low")
      }
    }

    local bottlenecks = {}
    if d_mech < 0.75 then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-excavator-shaft" }
    end
    if airflow < TARGET_AIRFLOW * 0.80 then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-excavator-airflow" }
    end
    if d_lube < 0.95 then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-excavator-lube" }
    end

    local load_value = is_hard_rock
      and { "er-megacore.val-rock-hard", energy.format_torque(target_tau) }
      or  { "er-megacore.val-rock-normal", energy.format_torque(target_tau) }

    return {
      dims = dims,
      prod_bonus = 0.0,
      prot_opts = {
        deficit = deficit,
        k_up = 1.0 / 20.0,
        k_down = 0.75 / 12.0,
        reason_key = "excavator-dust-clog",
        recovery_key = "excavator-restore-air-lube",
        reason_arg = string.format("A=%.2f", airflow),
        manage_disable = true
      },
      extra = {
        bottlenecks = (#bottlenecks > 0) and bottlenecks or nil,
        extra_metrics = {
          {
            label = { "er-megacore.metric-excavator-load" },
            value = load_value
          }
        }
      }
    }
  end,

  get_selection_overlay = function(_rec, entity, bus)
    if not (entity and entity.valid) then return nil end
    local grid = bus and bus.grid
    if not grid then return nil end
    local pos = entity.position
    local dir = grid.snap_cardinal(entity.direction)
    local primitives = {}

    -- Highlight W/E rigid shaft ports ({-3, 0} W, {+3, 0} E)
    for _, port in ipairs({
      { dx = -3, dy = 0, dir = defines.direction.west },
      { dx =  3, dy = 0, dir = defines.direction.east }
    }) do
      local rx, ry = grid.rotate_offset(port.dx, port.dy, dir)
      local wdir = (port.dir + dir) % 16
      local v = grid.dir_vector(wdir)
      local cx, cy = pos.x + rx, pos.y + ry
      primitives[#primitives + 1] = {
        type = "line",
        from = { cx, cy },
        to = { cx + v.x * 0.7, cy + v.y * 0.7 },
        color = { r = 0.96, g = 0.78, b = 0.24, a = 0.90 },
        width = 3
      }
    end

    -- Highlight South-edge bearing lubricant/cooling intake zone ({-1..1, +4})
    local x1, y1 = grid.rotate_offset(-1.45, 3.55, dir)
    local x2, y2 = grid.rotate_offset( 1.45, 4.45, dir)
    primitives[#primitives + 1] = {
      type = "rectangle",
      left_top = { pos.x + math.min(x1, x2), pos.y + math.min(y1, y2) },
      right_bottom = { pos.x + math.max(x1, x2), pos.y + math.max(y1, y2) },
      color = { r = 0.28, g = 0.88, b = 0.56, a = 0.75 },
      filled = false,
      width = 2
    }

    return primitives
  end
}
