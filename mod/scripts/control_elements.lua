-- Factorio: Megastructures — ONI-Style Zero-Code Control & Instrumentation Runtime (Issue #30)
-- Strictly ZERO PLC / ZERO scripting language! Ready-made physical instrumentation & relays:
--   1. er-sensor-bridge      (reads adjacent machine/tile -> signal-R, T, C, A, W, S)
--   2. er-analog-gauge       (16 needle-angle variations readable on-map from machine OR wire)
--   3. er-signal-filter      (ONI FILTER gate: sustain input true >= T before firing)
--   4. er-signal-delay       (ONI BUFFER hold T after drop, or pure transport delay T)
--   5. er-signal-timer       (periodic T_on / T_off cycle clock + external signal-R reset)
--   6. er-pulse-counter      (rising/falling/dual edge monostable pulse OR modulo-N counter + reset)
--   7. er-memory-latch       (bistable SR latch; Reset dominates simultaneous Set+Reset tie!)
--   8. er-hysteresis-switch  (deadband [Low, High] thermostat / pressostat controller)
--   9. er-signal-selector    (Channel-A Red / Channel-B Green / priority failover mux)
--  10. er-step-sequencer     (2..8 stage rotary brass cam sequencer with timer + signal-H handshake)

local energy = require("__engineering-revolution__.scripts.util.energy")
local inspect = require("__engineering-revolution__.scripts.util.inspector")

local M = {}
local bus

local NORTH = defines.direction.north
local EAST  = defines.direction.east
local SOUTH = defines.direction.south
local WEST  = defines.direction.west
local CARDINALS = { NORTH, EAST, SOUTH, WEST }
local DIR_ARROWS = { [NORTH] = "↑", [EAST] = "→", [SOUTH] = "↓", [WEST] = "←" }

local WIRE_RED      = defines.wire_connector_id.circuit_red
local WIRE_GREEN    = defines.wire_connector_id.circuit_green
local COMB_IN_RED   = defines.wire_connector_id.combinator_input_red
local COMB_IN_GREEN = defines.wire_connector_id.combinator_input_green
local COMB_OUT_RED  = defines.wire_connector_id.combinator_output_red
local COMB_OUT_GREEN = defines.wire_connector_id.combinator_output_green

local DURATION_PRESETS = { 30, 60, 180, 300, 600, 1800 } -- 0.5s, 1s, 3s, 5s, 10s, 30s
local SEQ_TIME_PRESETS = { 0, 60, 180, 300, 600, 1800 }
local GAUGE_CHANNELS = { "auto", "rpm", "torque", "temp", "airflow", "beam", "stress", "wire" }
local GAUGE_SCALE_MAX = { 100, 180, 450, 850, 1200, 3000 }
local WATCH_SIGNALS = { "signal-C", "signal-R", "signal-T", "signal-A", "signal-W", "signal-S", "any" }
local HYST_BANDS = {
  { 25, 80 },
  { 165, 220 },
  { 300, 400 },
  { 350, 430 },
  { 750, 830 }
}
local SELECTOR_MODES = { "control", "ch_a", "ch_b", "priority_a", "priority_b" }
local COUNTER_MODES = { "rising_pulse", "falling_pulse", "dual_pulse", "counter" }

local CONTROL_ENTITY_SET = {
  ["er-sensor-bridge"]     = "sensor",
  ["er-analog-gauge"]      = "gauge",
  ["er-signal-filter"]     = "gate",
  ["er-signal-delay"]      = "gate",
  ["er-signal-timer"]      = "gate",
  ["er-pulse-counter"]     = "gate",
  ["er-memory-latch"]      = "gate",
  ["er-hysteresis-switch"] = "gate",
  ["er-signal-selector"]   = "gate",
  ["er-step-sequencer"]    = "sequencer"
}

M.CONTROL_ENTITIES = CONTROL_ENTITY_SET

local function get_ce()
  return bus.storage.get().control_elements
end

local function round_int(v)
  if not v or v ~= v then return 0 end
  if v >= 0 then
    return math.floor(v + 0.5)
  end
  return -math.floor(-v + 0.5)
end

local function clamp_int32(v)
  local n = round_int(v)
  if n > 2147483647 then return 2147483647 end
  if n < -2147483648 then return -2147483648 end
  return n
end

local function vsig(name)
  return { type = "virtual", name = name }
end

local function vsig_slot(name)
  return { type = "virtual", name = name, quality = "normal" }
end

local function next_in_cycle(list, current)
  for i = 1, #list do
    if list[i] == current then
      return list[(i % #list) + 1]
    end
  end
  return list[1]
end

-- ============================================================================
-- Low-Allocation Combinator Read / Write Helpers
-- ============================================================================

local function read_combinator_inputs(entity)
  local list = entity.get_signals(COMB_IN_RED, COMB_IN_GREEN)
  return list or {}
end

local function read_single_wire_inputs(entity, connector_id)
  local list = entity.get_signals(connector_id)
  return list or {}
end

local function find_signal_value(signals, sig_name)
  for i = 1, #signals do
    local entry = signals[i]
    local s = entry.signal
    if s and s.name == sig_name then
      return entry.count or 0, s
    end
  end
  return 0, nil
end

local function eval_watch_condition(signals, watch_signal, threshold, ignore_reset)
  local thresh = threshold or 0
  if not watch_signal or watch_signal == "any" then
    for i = 1, #signals do
      local entry = signals[i]
      local s = entry.signal
      local cnt = entry.count or 0
      if s and (not ignore_reset or s.name ~= "signal-R") then
        if cnt > thresh then
          return true, cnt, s
        end
      end
    end
    return false, 0, nil
  end
  local cnt, sig = find_signal_value(signals, watch_signal)
  return (cnt > thresh), cnt, sig
end

local function write_decider_outputs(entity, rec, out_entries)
  -- Build compact deterministic hash so steady-state ticks make 0 C++ API writes!
  local parts = {}
  local valid_outs = {}
  for i = 1, #(out_entries or {}) do
    local e = out_entries[i]
    local c = clamp_int32(e.count or 0)
    if c ~= 0 and e.signal and e.signal.name then
      valid_outs[#valid_outs + 1] = {
        signal = e.signal,
        copy_count_from_input = false,
        constant = c
      }
      parts[#parts + 1] = (e.signal.type or "item") .. ":" .. e.signal.name .. ":" .. (e.signal.quality or "") .. "=" .. tostring(c)
    end
  end
  local hash = table.concat(parts, ";")
  if rec.last_out_hash == hash then
    return
  end
  rec.last_out_hash = hash

  local cb = entity.get_or_create_control_behavior()
  if not cb then return end
  if #valid_outs == 0 then
    cb.parameters = {
      conditions = { { comparator = "<", constant = 0 } },
      outputs = {}
    }
  else
    cb.parameters = {
      conditions = { { comparator = "=", constant = 0 } },
      outputs = valid_outs
    }
  end
end

local function write_arithmetic_output(entity, rec, sig, count)
  local c = clamp_int32(count or 0)
  local hash = (c ~= 0 and sig and sig.name) and (sig.name .. "=" .. tostring(c)) or ""
  if rec.last_out_hash == hash then
    return
  end
  rec.last_out_hash = hash

  local cb = entity.get_or_create_control_behavior()
  if not cb then return end
  if c == 0 or not (sig and sig.name) then
    cb.parameters = {
      first_constant = 0,
      operation = "+",
      second_constant = 0,
      output_signal = nil
    }
  else
    cb.parameters = {
      first_constant = c,
      operation = "+",
      second_constant = 0,
      output_signal = sig
    }
  end
end

local function get_clean_section(entity)
  local cb = entity.get_or_create_control_behavior()
  if not cb then return nil, nil end
  cb.enabled = true
  local sec = cb.sections and cb.sections[1]
  if not sec then
    sec = cb.add_section()
  end
  if sec and sec.group ~= "" then
    sec.group = ""
  end
  return cb, sec
end

local function write_constant_single_signal(entity, rec, sig_name, count)
  local c = clamp_int32(count or 0)
  local active_name = (c ~= 0 and sig_name) or ""
  local hash = active_name ~= "" and (active_name .. "=" .. tostring(c)) or ""
  if rec.last_out_hash == hash then
    return
  end
  rec.last_out_hash = hash
  rec.emitted_signal = active_name ~= "" and active_name or nil
  rec.emitted_value = active_name ~= "" and c or 0

  local _, sec = get_clean_section(entity)
  if not sec then return end
  local sc = sec.filters_count or 0
  for i = 2, sc do
    sec.clear_slot(i)
  end
  if active_name == "" then
    sec.clear_slot(1)
  else
    sec.set_slot(1, { value = vsig_slot(active_name), min = c })
  end
end

local function read_constant_external_signals(entity, rec)
  local raw = entity.get_signals(WIRE_RED, WIRE_GREEN)
  if not raw then return {} end
  local own_sig = rec.emitted_signal
  local own_val = rec.emitted_value or 0
  if not own_sig or own_val == 0 then
    return raw
  end
  local out = {}
  for i = 1, #raw do
    local e = raw[i]
    local s = e.signal
    local cnt = e.count or 0
    if s and s.type == "virtual" and s.name == own_sig then
      cnt = cnt - own_val
    end
    if cnt ~= 0 then
      out[#out + 1] = { signal = s, count = cnt }
    end
  end
  return out
end

-- ============================================================================
-- Adjacent Entity & Live Physics Sensor Discovery
-- ============================================================================

local function ordered_probe_dirs(entity)
  local d0 = bus.grid.snap_cardinal(entity.direction)
  return {
    d0,
    (d0 + 4) % 16,
    (d0 + 8) % 16,
    (d0 + 12) % 16
  }
end

local function find_adjacent_industrial_target(entity)
  local er = bus.storage.get()
  local grid = bus.grid
  local sidx = entity.surface_index
  local tx = math.floor(entity.position.x)
  local ty = math.floor(entity.position.y)
  local self_unit = entity.unit_number
  local dirs = ordered_probe_dirs(entity)

  for i = 1, #dirs do
    local d = dirs[i]
    local v = grid.dir_vector(d)
    local ntx, nty = tx + v.x, ty + v.y
    local units = grid.get_units_at_tile(sidx, ntx, nty)
    if units then
      local best_u = nil
      for u in pairs(units) do
        if u ~= self_unit then
          local erec = er.entities[u]
          if erec and erec.entity and erec.entity.valid and not CONTROL_ENTITY_SET[erec.name] then
            if not best_u or u < best_u then
              best_u = u
            end
          end
        end
      end
      if best_u then
        return er.entities[best_u].entity, ntx, nty, d
      end
    end
  end

  -- Fallback scan on facing tile for untracked vanilla thermal/fluid entities (boilers, tanks, furnaces, reactors)
  local vf = grid.dir_vector(dirs[1])
  local ftx, fty = tx + vf.x, ty + vf.y
  local found = entity.surface.find_entities_filtered{
    area = { { ftx + 0.05, fty + 0.05 }, { ftx + 0.95, fty + 0.95 } },
    force = entity.force
  }
  for i = 1, #found do
    local e = found[i]
    if e and e.valid and e.unit_number and e.unit_number ~= self_unit and not CONTROL_ENTITY_SET[e.name] then
      if e.temperature ~= nil or (e.fluids_count or 0) > 0 then
        return e, ftx, fty, dirs[1]
      end
    end
  end

  return nil, ftx, fty, dirs[1]
end

local function read_primary_fluid_temp(target)
  local fc = target.fluids_count or 0
  for i = 1, fc do
    local f = target.get_fluid(i)
    if f and f.name ~= "er-mech-drive" and (f.amount or 0) > 0 and f.temperature ~= nil then
      return f.temperature
    end
  end
  return nil
end

local function sample_physics_readings(sensor_ent, target, probe_tx, probe_ty)
  local er = bus.storage.get()
  local sidx = sensor_ent.surface_index
  local rpm, torque, temp_c, airflow_pct, beam_kw, stress_pct = 0, 0, 0, 0, 0, 0
  local has_temp = false

  local pneu = bus.modules.pneumatic
  if target and target.valid then
    local u = target.unit_number
    local name = target.name
    local mech = bus.modules.mechanical
    local opt = bus.modules.optics
    local he = bus.modules.highenergy

    -- 1. Mechanical RPM & Torque (N*m)
    if u and er.mechanical and er.mechanical.nodes and er.mechanical.nodes[u] then
      local node = er.mechanical.nodes[u]
      local nid = er.mechanical.node_to_net and er.mechanical.node_to_net[u]
      local net = nid and er.mechanical.networks and er.mechanical.networks[nid]
      local sub = (er.mechanical.subshafts and node.sub_id and er.mechanical.subshafts[node.sub_id]) or nil
      local rho = (sub and sub.rho) or 1.0

      local RATED_CONSUMER_TORQUE_NM = {
        ["er-mechanical-drill"]     = 12.0,
        ["er-mechanical-assembler"] = 15.0,
        ["er-research-center"]      = 15.0,
        ["er-blower"]               = energy.BLOWER_RATED_TORQUE_NM,
        ["er-crusher-screener"]     = 25.0,
        ["er-precision-lathe"]      = 30.0,
        ["er-scrap-recycler"]       = 35.0,
        ["er-rolling-mill"]         = 45.0
      }

      if node.role == "consumer" then
        local mrpm = (mech and mech.get_machine_rpm and mech.get_machine_rpm(u)) or 0
        rpm = mrpm
        local ms = er.mechanical.machine_state and er.mechanical.machine_state[u]
        local rated_tau = node.tau or RATED_CONSUMER_TORQUE_NM[name] or 15.0
        if name == "er-blower" then
          rpm = (sub and sub.rpm) or node.sub_rpm or 0
          torque = (rpm > 0.05) and rated_tau or 0
        elseif name == "er-rolling-mill" then
          torque = ((ms and ms.active) or mrpm > 0.05) and rated_tau or 0
        else
          torque = (ms and ms.active) and rated_tau or 0
        end
      elseif node.role == "generator" then
        rpm = (sub and sub.rpm) or node.sub_rpm or 0
        torque = node.gen_allocated_tau or 0
        if torque <= 0 and (node.gen_allocated_rpm or 0) > 0 and rpm > 0.1 then
          torque = (node.gen_allocated_rpm * energy.WATTS_PER_RPM) / (energy.KAPPA * rpm)
        end
      elseif node.role == "inserter" then
        rpm = (sub and sub.rpm) or node.sub_rpm or 0
        local seg_id = target.get_fluid_segment_id(1)
        local seg = seg_id and er.mechanical.inserter_segments and er.mechanical.inserter_segments[seg_id]
        torque = (seg and seg.last_tau) or 0
      elseif node.role == "source" then
        rpm = (node.last_rpm_out and node.last_rpm_out > 0 and node.last_rpm_out)
          or (sub and sub.rpm) or node.sub_rpm or 0
        torque = node.last_tau_out or 0
        if name == "er-electric-motor" then
          local mrec = er.power and er.power.motors and er.power.motors[u]
          if mrec then
            rpm = mrec.last_rpm_out or rpm
            torque = energy.motor_electric_to_torque_nm(mrec.last_elec_w or 0, math.max(1.0, rpm))
          end
        end
      else
        rpm = (sub and sub.rpm) or node.sub_rpm or 0
        if net and not net.gear_conflict then
          torque = (net.tau_avail or 0) / math.max(0.0625, rho)
        end
      end

      if net then
        if net.gear_conflict then
          stress_pct = 100
        elseif (net.tau_demand or 0) > 1e-3 and (net.speed_alpha or 1.0) < 0.995 then
          stress_pct = math.max(stress_pct, math.min(100, (1.0 - (net.speed_alpha or 1.0)) * 100.0))
        end
      end
    end

    -- 2. Temperature (°C) from HeatBuffer or active working fluid
    if target.temperature ~= nil then
      temp_c = target.temperature
      has_temp = true
    else
      local ftemp = read_primary_fluid_temp(target)
      if ftemp ~= nil then
        temp_c = ftemp
        has_temp = true
      end
    end

    -- 3. Open Airflow (0..100+ %)
    if pneu then
      local brec = u and er.pneumatic and er.pneumatic.blowers and er.pneumatic.blowers[u]
      if brec then
        airflow_pct = (brec.last_strength or 0) * 100.0
      elseif pneu.get_entity_airflow then
        airflow_pct = (pneu.get_entity_airflow(target) or 0) * 100.0
      end
    end

    -- 4. Optical / High-Energy Beam (kW)
    if u and er.optics then
      local em = er.optics.emitters and er.optics.emitters[u]
      local hel = er.optics.heliostats and er.optics.heliostats[u]
      local onode = er.optics.nodes and er.optics.nodes[u]
      local sh = er.optics.shutters and er.optics.shutters[u]
      local ug = er.optics.ug_couplers and er.optics.ug_couplers[u]
      local recv = er.optics.receivers and er.optics.receivers[u]
      if em then
        beam_kw = (em.beam_watts or 0) / 1000.0
      elseif hel then
        beam_kw = (hel.beam_watts or 0) / 1000.0
      elseif onode then
        beam_kw = math.max(onode.last_out_watts or 0, onode.last_in_watts or 0) / 1000.0
      elseif sh then
        beam_kw = math.max(sh.last_out_watts or 0, sh.last_in_watts or 0) / 1000.0
      elseif ug then
        beam_kw = math.max(ug.last_out_watts or 0, ug.last_in_watts or 0) / 1000.0
      elseif recv then
        local rw = (opt and opt.get_received_beam and select(1, opt.get_received_beam(u))) or recv.watts or 0
        beam_kw = rw / 1000.0
      end
    end
    if beam_kw <= 0 and u and he and he.get_target_beam then
      local mev = he.get_target_beam(u)
      if (mev or 0) > 0 then
        beam_kw = mev * 10.0
      end
    end

    -- 5. Protection / Trip Accumulation Stress (0..100 %; 100 reserved strictly for latched trip)
    local pstate = u and er.protection and er.protection.states and er.protection.states[u]
    if pstate then
      if pstate.state == "tripped" then
        stress_pct = 100
      else
        stress_pct = math.max(stress_pct, math.min(99, math.floor((pstate.u or 0) * 100.0 + 0.5)))
      end
    elseif has_temp and temp_c >= 900.0 then
      stress_pct = math.max(stress_pct, math.min(99, ((temp_c - 850.0) / 250.0) * 100.0))
    end
  else
    -- No adjacent building: sample open-corridor tile airflow directly!
    if pneu and pneu.get_airflow_at then
      airflow_pct = (pneu.get_airflow_at(sidx, probe_tx, probe_ty) or 0) * 100.0
    end
  end

  return {
    rpm = clamp_int32(rpm),
    torque = clamp_int32(torque),
    temp = has_temp and clamp_int32(temp_c) or 0,
    has_temp = has_temp,
    airflow = clamp_int32(airflow_pct),
    beam = clamp_int32(beam_kw),
    stress = clamp_int32(stress_pct)
  }
end

-- Read circuit signals from an adjacent circuit-wired terminal (for er-analog-gauge in control rooms!)
local function read_adjacent_wire_signals(gauge_ent)
  local grid = bus.grid
  local tx = math.floor(gauge_ent.position.x)
  local ty = math.floor(gauge_ent.position.y)
  local surf = gauge_ent.surface
  local force = gauge_ent.force
  local self_unit = gauge_ent.unit_number
  local dirs = ordered_probe_dirs(gauge_ent)

  local CONNECTOR_CANDIDATES = {
    COMB_OUT_RED, COMB_OUT_GREEN,
    WIRE_RED, WIRE_GREEN
  }

  for i = 1, #dirs do
    local v = grid.dir_vector(dirs[i])
    local ntx, nty = tx + v.x, ty + v.y
    local list = surf.find_entities_filtered{
      area = { { ntx + 0.05, nty + 0.05 }, { ntx + 0.95, nty + 0.95 } },
      force = force
    }
    for j = 1, #list do
      local e = list[j]
      if e and e.valid and e.unit_number ~= self_unit and e.name ~= "er-analog-gauge" and e.get_wire_connector then
        local seen_nets = {}
        local acc = {}
        local has_any_wire = false
        for c = 1, #CONNECTOR_CANDIDATES do
          local cid = CONNECTOR_CANDIDATES[c]
          local ok, conn = pcall(e.get_wire_connector, cid, false)
          if ok and conn and conn.valid and (conn.connection_count or 0) > 0 then
            has_any_wire = true
            local nid = conn.network_id
            if not nid or not seen_nets[nid] then
              if nid then seen_nets[nid] = true end
              local net = e.get_circuit_network(cid)
              local sigs = net and net.signals
              if sigs then
                for k = 1, #sigs do
                  local sg = sigs[k]
                  if sg.signal and sg.signal.name then
                    local key = (sg.signal.type or "virtual") .. ":" .. sg.signal.name
                    local prev = acc[key]
                    if prev then
                      prev.count = prev.count + (sg.count or 0)
                    else
                      acc[key] = { signal = sg.signal, count = sg.count or 0 }
                    end
                  end
                end
              end
            end
          end
        end
        if has_any_wire then
          local flat = {}
          for _, entry in pairs(acc) do
            if entry.count ~= 0 then flat[#flat + 1] = entry end
          end
          return e, flat
        end
      end
    end
  end

  return nil, nil
end

-- ============================================================================
-- Per-Class Deterministic Step Functions
-- ============================================================================

local function update_sensor(rec)
  local ent = rec.entity
  if not (ent and ent.valid) then return false end
  local target, ptx, pty, pdir = find_adjacent_industrial_target(ent)
  rec.target_entity = target
  rec.probe_dir = pdir

  if rec.enabled == false then
    rec.readings = { rpm = 0, torque = 0, temp = 0, airflow = 0, beam = 0, stress = 0 }
    if rec.last_out_hash ~= "OFF" then
      rec.last_out_hash = "OFF"
      local cb, sec = get_clean_section(ent)
      if cb then cb.enabled = false end
      if sec then
        for i = 1, (sec.filters_count or 0) do sec.clear_slot(i) end
      end
    end
    return true
  end

  local r = sample_physics_readings(ent, target, ptx, pty)
  rec.readings = r
  local hash = string.format("%d,%d,%d,%d,%d,%d", r.rpm, r.torque, r.temp, r.airflow, r.beam, r.stress)
  if rec.last_out_hash == hash then
    return true
  end
  rec.last_out_hash = hash

  local _, sec = get_clean_section(ent)
  if not sec then return true end
  local slots = {
    { "signal-R", r.rpm },
    { "signal-T", r.torque },
    { "signal-C", r.temp },
    { "signal-A", r.airflow },
    { "signal-W", r.beam },
    { "signal-S", r.stress }
  }
  for i = 1, 6 do
    sec.set_slot(i, { value = vsig_slot(slots[i][1]), min = slots[i][2] })
  end
  for i = 7, (sec.filters_count or 0) do
    sec.clear_slot(i)
  end
  return true
end

local function resolve_auto_gauge_channel(target, readings)
  if not (target and target.valid) then
    if (readings.airflow or 0) > 0 then
      return "airflow", 0, 100, "Airflow %"
    end
    return "rpm", 0, 120, "RPM"
  end
  local u = target.unit_number
  local er = bus.storage.get()
  if u and er.optics and (er.optics.emitters[u] or er.optics.heliostats[u]
      or er.optics.nodes[u] or er.optics.shutters[u] or er.optics.ug_couplers[u] or er.optics.receivers[u]) then
    return "beam", 0, 3000, "kW"
  end
  if u and er.pneumatic and er.pneumatic.blowers and er.pneumatic.blowers[u] then
    return "airflow", 0, 150, "Airflow %"
  end
  if readings.has_temp and not (u and er.mechanical and er.mechanical.nodes and er.mechanical.nodes[u]) then
    local name = target.name
    local hi = (name == "er-firebox" or name == "er-geothermal-well" or name == "er-waste-heat-recoverer" or name == "er-heat-boiler") and 450
      or ((name == "er-heat-pump" or name == "er-reflux-condenser") and 200 or 850)
    local lo = (name == "er-heat-pump" or name == "er-reflux-condenser") and -100 or 15
    return "temp", lo, hi, "°C"
  end
  return "rpm", 0, 180, "RPM"
end

local function update_gauge(rec)
  local ent = rec.entity
  if not (ent and ent.valid) then return false end

  local ch = rec.channel or "auto"
  local val = 0
  local lo = rec.min_val or 0
  local hi = rec.max_val or 100
  local unit_str = ""
  local source_ent = nil

  local wire_node, wire_sigs = read_adjacent_wire_signals(ent)
  local adj_target, ptx, pty = find_adjacent_industrial_target(ent)

  local use_wire = (ch == "wire") or (wire_node ~= nil and (adj_target == nil or wire_node.name == "er-sensor-bridge"))
  if use_wire and wire_sigs then
    source_ent = wire_node
    if ch == "auto" then
      -- Auto-detect active physics telemetry signal on the wire and adopt its matching scale!
      local AUTO_WIRE_CHANNELS = {
        { sig = "signal-W", lo = 0,  hi = 3000, unit = "kW"  },
        { sig = "signal-C", lo = 15, hi = 850,  unit = "°C"  },
        { sig = "signal-A", lo = 0,  hi = 150,  unit = "%"   },
        { sig = "signal-R", lo = 0,  hi = 180,  unit = "RPM" },
        { sig = "signal-T", lo = 0,  hi = 180,  unit = "N·m" },
        { sig = "signal-S", lo = 0,  hi = 100,  unit = "%"   }
      }
      local matched = nil
      for i = 1, #AUTO_WIRE_CHANNELS do
        local spec = AUTO_WIRE_CHANNELS[i]
        local fv, fs = find_signal_value(wire_sigs, spec.sig)
        if fs and fv ~= 0 then
          matched = spec
          val = fv
          break
        end
      end
      if not matched then
        for i = 1, #AUTO_WIRE_CHANNELS do
          local spec = AUTO_WIRE_CHANNELS[i]
          local fv, fs = find_signal_value(wire_sigs, spec.sig)
          if fs then
            matched = spec
            val = fv
            break
          end
        end
      end
      if matched then
        unit_str = matched.unit
        if not rec.custom_scale then
          lo, hi = matched.lo, matched.hi
        end
      else
        local best_abs = -1
        for i = 1, #wire_sigs do
          local e = wire_sigs[i]
          if math.abs(e.count or 0) > best_abs then
            best_abs = math.abs(e.count or 0)
            val = e.count or 0
            unit_str = e.signal and e.signal.name or ""
          end
        end
        if not rec.custom_scale then
          lo, hi = 0, 180
        end
      end
    else
      local wanted = rec.signal or "signal-R"
      if ch == "rpm" then wanted = "signal-R"; unit_str = "RPM"
      elseif ch == "torque" then wanted = "signal-T"; unit_str = "N·m"
      elseif ch == "temp" then wanted = "signal-C"; unit_str = "°C"
      elseif ch == "airflow" then wanted = "signal-A"; unit_str = "%"
      elseif ch == "beam" then wanted = "signal-W"; unit_str = "kW"
      elseif ch == "stress" then wanted = "signal-S"; unit_str = "%"
      end
      local found_v, found_s = find_signal_value(wire_sigs, wanted)
      if found_s then
        val = found_v
        unit_str = (unit_str ~= "" and unit_str) or wanted
      elseif ch == "wire" then
        local best_abs = -1
        for i = 1, #wire_sigs do
          local e = wire_sigs[i]
          if math.abs(e.count or 0) > best_abs then
            best_abs = math.abs(e.count or 0)
            val = e.count or 0
            unit_str = e.signal and e.signal.name or ""
          end
        end
      end
    end
  else
    source_ent = adj_target
    local r = sample_physics_readings(ent, adj_target, ptx, pty)
    local eff_ch = ch
    if ch == "auto" then
      local auto_lo, auto_hi, auto_u
      eff_ch, auto_lo, auto_hi, auto_u = resolve_auto_gauge_channel(adj_target, r)
      if not rec.custom_scale then
        lo, hi = auto_lo, auto_hi
      end
      unit_str = auto_u
    end
    if eff_ch == "rpm" then val = r.rpm; unit_str = "RPM"
    elseif eff_ch == "torque" then val = r.torque; unit_str = "N·m"
    elseif eff_ch == "temp" then val = r.temp; unit_str = "°C"
    elseif eff_ch == "airflow" then val = r.airflow; unit_str = "%"
    elseif eff_ch == "beam" then val = r.beam; unit_str = "kW"
    elseif eff_ch == "stress" then val = r.stress; unit_str = "%"
    end
  end

  local span = math.max(1e-6, hi - lo)
  local frac = math.min(1.0, math.max(0.0, (val - lo) / span))
  local variation = 1 + math.floor(frac * 15.0 + 0.5)
  if variation < 1 then variation = 1 elseif variation > 16 then variation = 16 end

  rec.source_entity = source_ent
  rec.last_val = val
  rec.eff_min = lo
  rec.eff_max = hi
  rec.last_unit = unit_str
  rec.last_frac = frac
  if rec.last_variation ~= variation then
    ent.graphics_variation = variation
    rec.last_variation = variation
  end
  return true
end

local function update_gate(rec, tick)
  local ent = rec.entity
  if not (ent and ent.valid) then return false end

  local dt = 0
  if rec.last_tick ~= nil then
    dt = math.max(0, math.min(300, tick - rec.last_tick))
  end
  rec.last_tick = tick
  local kind = rec.name

  if kind == "er-signal-filter" then
    local sigs = read_combinator_inputs(ent)
    local dur = math.max(1, rec.duration_ticks or 180)
    local cond, in_val, in_sig = eval_watch_condition(sigs, rec.watch_signal or "any", rec.threshold or 0, false)
    if cond then
      rec.sustained_ticks = math.min(dur, (rec.sustained_ticks or 0) + dt)
    else
      rec.sustained_ticks = 0
    end
    local active = cond and (rec.sustained_ticks >= dur)
    rec.active = active
    rec.last_in_val = in_val
    if active then
      if rec.pass_through and #sigs > 0 then
        write_decider_outputs(ent, rec, sigs)
      else
        local out_sig = (rec.pass_through and in_sig) or vsig(rec.output_signal or "signal-green")
        local out_val = rec.pass_through and in_val or 1
        write_decider_outputs(ent, rec, { { signal = out_sig, count = out_val } })
      end
    else
      write_decider_outputs(ent, rec, nil)
    end

  elseif kind == "er-signal-delay" then
    local sigs = read_combinator_inputs(ent)
    local dur = math.max(1, rec.duration_ticks or 180)
    local mode = rec.mode or "buffer"
    local cond, in_val = eval_watch_condition(sigs, rec.watch_signal or "any", rec.threshold or 0, false)
    rec.last_in_val = in_val

    if mode == "buffer" then
      if cond then
        rec.hold_remaining = dur
      else
        rec.hold_remaining = math.max(0, (rec.hold_remaining or 0) - dt)
      end
      local active = cond or ((rec.hold_remaining or 0) > 0)
      rec.active = active
      if active then
        write_decider_outputs(ent, rec, { { signal = vsig(rec.output_signal or "signal-green"), count = 1 } })
      else
        write_decider_outputs(ent, rec, nil)
      end
    else
      -- Pure transport delay line: enqueue edge transitions with exact due_tick = tick + dur
      local q = rec.delay_queue
      if not q then
        q = {}
        rec.delay_queue = q
      end
      if rec.last_raw_cond == nil then
        rec.last_raw_cond = false
      end
      if cond ~= rec.last_raw_cond and #q < 64 then
        q[#q + 1] = { due = tick + dur, state = cond }
        rec.last_raw_cond = cond
      end
      while #q > 0 and tick >= q[1].due do
        rec.delayed_state = q[1].state
        table.remove(q, 1)
      end
      local active = rec.delayed_state == true
      rec.active = active
      rec.hold_remaining = (#q > 0) and math.max(0, q[1].due - tick) or 0
      if active then
        write_decider_outputs(ent, rec, { { signal = vsig(rec.output_signal or "signal-green"), count = 1 } })
      else
        write_decider_outputs(ent, rec, nil)
      end
    end

  elseif kind == "er-signal-timer" then
    local ext = read_constant_external_signals(ent, rec)
    local reset_v = find_signal_value(ext, "signal-R")
    local on_t = math.max(15, rec.on_ticks or 180)
    local off_t = math.max(15, rec.off_ticks or 180)
    local period = on_t + off_t
    if reset_v > 0 then
      rec.phase_ticks = 0
      rec.in_reset = true
      rec.active = false
      write_constant_single_signal(ent, rec, rec.output_signal or "signal-green", 0)
    else
      if rec.in_reset then
        rec.in_reset = false
        rec.phase_ticks = 0
      elseif not rec.paused then
        rec.phase_ticks = ((rec.phase_ticks or 0) + dt) % period
      end
      local active = (rec.phase_ticks or 0) < on_t
      rec.active = active
      write_constant_single_signal(ent, rec, rec.output_signal or "signal-green", active and 1 or 0)
    end

  elseif kind == "er-pulse-counter" then
    local sigs = read_combinator_inputs(ent)
    local reset_v = find_signal_value(sigs, "signal-R")
    local cond = eval_watch_condition(sigs, rec.watch_signal or "any", 0, true)
    local prev = rec.prev_cond == true
    local rising = (not prev) and cond
    local falling = prev and (not cond)
    rec.prev_cond = cond

    local mode = rec.mode or "counter"
    local pulse_len = math.max(5, rec.pulse_ticks or 15)
    local mod_n = math.max(2, rec.modulo_n or 5)

    if reset_v > 0 then
      rec.count = 0
      rec.pulse_remaining = 0
      rec.active = false
      write_arithmetic_output(ent, rec, nil, 0)
    elseif mode == "counter" then
      if (rec.pulse_remaining or 0) > 0 then
        rec.pulse_remaining = math.max(0, rec.pulse_remaining - dt)
      end
      if rising then
        local c = (rec.count or 0) + 1
        if c >= mod_n then
          rec.count = 0
          rec.pulse_remaining = pulse_len
          rec.total_wraps = (rec.total_wraps or 0) + 1
        else
          rec.count = c
        end
      end
      if (rec.pulse_remaining or 0) > 0 then
        rec.active = true
        write_arithmetic_output(ent, rec, vsig(rec.output_signal or "signal-green"), 1)
      elseif (rec.count or 0) > 0 then
        rec.active = false
        write_arithmetic_output(ent, rec, vsig(rec.count_signal or "signal-N"), rec.count)
      else
        rec.active = false
        write_arithmetic_output(ent, rec, nil, 0)
      end
    else
      local trigger = (mode == "rising_pulse" and rising)
        or (mode == "falling_pulse" and falling)
        or (mode == "dual_pulse" and (rising or falling))
      if trigger then
        rec.pulse_remaining = pulse_len
        rec.count = (rec.count or 0) + 1
      elseif (rec.pulse_remaining or 0) > 0 then
        rec.pulse_remaining = math.max(0, rec.pulse_remaining - dt)
      end
      local active = (rec.pulse_remaining or 0) > 0
      rec.active = active
      write_arithmetic_output(ent, rec, vsig(rec.output_signal or "signal-green"), active and 1 or 0)
    end

  elseif kind == "er-memory-latch" then
    local set_on, rst_on = false, false
    if rec.mode == "wire_color" then
      local r_sigs = read_single_wire_inputs(ent, COMB_IN_RED)
      local g_sigs = read_single_wire_inputs(ent, COMB_IN_GREEN)
      set_on = eval_watch_condition(r_sigs, "any", 0, false)
      rst_on = eval_watch_condition(g_sigs, "any", 0, false)
    else
      local sigs = read_combinator_inputs(ent)
      set_on = find_signal_value(sigs, rec.set_signal or "signal-S") > 0
      rst_on = find_signal_value(sigs, rec.reset_signal or "signal-R") > 0
    end
    -- Safety invariant: Reset strictly dominates simultaneous Set + Reset tie!
    if rst_on then
      rec.latched = false
    elseif set_on then
      rec.latched = true
    end
    rec.last_set = set_on
    rec.last_rst = rst_on
    rec.active = rec.latched == true
    if rec.active then
      write_decider_outputs(ent, rec, { { signal = vsig(rec.output_signal or "signal-green"), count = 1 } })
    else
      write_decider_outputs(ent, rec, nil)
    end

  elseif kind == "er-hysteresis-switch" then
    local sigs = read_combinator_inputs(ent)
    local watch = rec.watch_signal or "signal-C"
    local val = 0
    if watch == "any" then
      _, val = eval_watch_condition(sigs, "any", -2147483648, false)
    else
      val = find_signal_value(sigs, watch)
    end
    local lo = rec.low or 300
    local hi = math.max(lo, rec.high or 400)
    local pol = rec.polarity or "low_on"
    local active = rec.active == true
    if pol == "low_on" then
      if val <= lo then active = true
      elseif val >= hi then active = false end
    else -- "high_on"
      if val >= hi then active = true
      elseif val <= lo then active = false end
    end
    rec.last_in_val = val
    rec.active = active
    if active then
      write_decider_outputs(ent, rec, { { signal = vsig(rec.output_signal or "signal-green"), count = 1 } })
    else
      write_decider_outputs(ent, rec, nil)
    end

  elseif kind == "er-signal-selector" then
    local r_sigs = read_single_wire_inputs(ent, COMB_IN_RED)
    local g_sigs = read_single_wire_inputs(ent, COMB_IN_GREEN)
    local ctrl_name = rec.control_signal or "signal-S"
    local mode = rec.mode or "control"

    local function filter_channel(list)
      local out = {}
      for i = 1, #list do
        local e = list[i]
        if e.signal and (mode ~= "control" or e.signal.name ~= ctrl_name) and (e.count or 0) ~= 0 then
          out[#out + 1] = e
        end
      end
      return out
    end

    local ch_a = filter_channel(r_sigs)
    local ch_b = filter_channel(g_sigs)
    local chosen, selected_label = ch_a, "A"

    if mode == "ch_a" then
      chosen, selected_label = ch_a, "A"
    elseif mode == "ch_b" then
      chosen, selected_label = ch_b, "B"
    elseif mode == "priority_a" then
      if #ch_a > 0 then chosen, selected_label = ch_a, "A"
      else chosen, selected_label = ch_b, "B" end
    elseif mode == "priority_b" then
      if #ch_b > 0 then chosen, selected_label = ch_b, "B"
      else chosen, selected_label = ch_a, "A" end
    else -- "control"
      local ctrl_v = find_signal_value(r_sigs, ctrl_name) + find_signal_value(g_sigs, ctrl_name)
      rec.last_ctrl_val = ctrl_v
      if ctrl_v > 0 then
        chosen, selected_label = ch_b, "B"
      else
        chosen, selected_label = ch_a, "A"
      end
    end

    rec.selected_channel = selected_label
    rec.active = (#chosen > 0)
    write_decider_outputs(ent, rec, chosen)
  end

  return true
end

local function ensure_sequencer_cam_render(rec)
  local ent = rec.entity
  if not (rendering and rendering.draw_animation and ent and ent.valid) then return nil end
  local ro = rec.cam_render
  if ro and ro.valid then return ro end
  ro = rendering.draw_animation{
    animation = "er-step-sequencer-cam",
    target = ent,
    surface = ent.surface,
    render_layer = "higher-object-above",
    animation_speed = 0.0,
    animation_offset = 0
  }
  rec.cam_render = ro
  return ro
end

local function sync_sequencer_cam_visual(rec)
  local ro = ensure_sequencer_cam_render(rec)
  if not (ro and ro.valid) then return end
  local stages = math.max(2, math.min(8, rec.stages or 4))
  local stage = math.max(1, math.min(stages, rec.stage or 1))
  local frame = math.floor(((stage - 1) / stages) * 16.0) % 16
  if rec.last_cam_frame ~= frame then
    ro.animation_offset = frame
    rec.last_cam_frame = frame
  end
end

local function update_sequencer(rec, tick)
  local ent = rec.entity
  if not (ent and ent.valid) then return false end
  local dt = 0
  if rec.last_tick ~= nil then
    dt = math.max(0, math.min(300, tick - rec.last_tick))
  end
  rec.last_tick = tick

  local stages = math.max(2, math.min(8, rec.stages or 4))
  local stage_ticks = math.max(0, rec.stage_ticks or 180)
  local req_hs = (rec.require_handshake == true) or (stage_ticks == 0)
  local ext = read_constant_external_signals(ent, rec)
  local reset_v = find_signal_value(ext, "signal-R")
  local hs_sig = rec.handshake_signal or "signal-H"
  local hs_ok = find_signal_value(ext, hs_sig) > 0
  rec.last_hs = hs_ok
  if not hs_ok then
    rec.prev_hs = false
  end

  if reset_v > 0 then
    rec.stage = 1
    rec.elapsed_ticks = 0
    rec.in_reset = true
    rec.prev_hs = hs_ok
  else
    rec.in_reset = false
    if not rec.paused then
      local hs_rising = (not rec.prev_hs) and hs_ok
      rec.prev_hs = hs_ok
      rec.elapsed_ticks = (rec.elapsed_ticks or 0) + dt
      local timer_done = (stage_ticks == 0) or (rec.elapsed_ticks >= stage_ticks)
      local can_advance = false
      if req_hs then
        if stage_ticks == 0 then
          can_advance = hs_rising
        else
          can_advance = timer_done and hs_ok
        end
      else
        can_advance = (stage_ticks > 0) and timer_done
      end
      if can_advance then
        rec.stage = ((rec.stage or 1) % stages) + 1
        rec.elapsed_ticks = 0
      end
    end
  end

  if (rec.stage or 1) > stages then rec.stage = 1 end
  local out_name = "signal-" .. tostring(rec.stage or 1)
  write_constant_single_signal(ent, rec, out_name, 1)
  sync_sequencer_cam_visual(rec)
  return true
end

-- ============================================================================
-- Lifecycle Hooks & Scheduled Cadence
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_configuration_changed()
  local ce = get_ce()
  local er = bus.storage.get()
  for unit, erec in pairs(er.entities) do
    local ent = erec and erec.entity
    if ent and ent.valid and CONTROL_ENTITY_SET[ent.name] then
      local cls = CONTROL_ENTITY_SET[ent.name]
      if (cls == "sensor" and not ce.sensors[unit])
        or (cls == "gauge" and not ce.gauges[unit])
        or (cls == "gate" and not ce.gates[unit])
        or (cls == "sequencer" and not ce.sequencers[unit]) then
        M.on_built(ent)
      end
    end
  end
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local cls = CONTROL_ENTITY_SET[entity.name]
  if not cls then return end

  local ce = get_ce()
  local unit = entity.unit_number
  local tick = (game and game.tick) or 0

  if cls == "sensor" then
    ce.sensors[unit] = {
      entity = entity,
      name = entity.name,
      enabled = true,
      readings = { rpm = 0, torque = 0, temp = 0, airflow = 0, beam = 0, stress = 0 }
    }
    update_sensor(ce.sensors[unit])

  elseif cls == "gauge" then
    ce.gauges[unit] = {
      entity = entity,
      name = entity.name,
      channel = "auto",
      min_val = 0,
      max_val = 180,
      custom_scale = false,
      signal = "signal-R",
      last_val = 0,
      last_variation = 1
    }
    entity.graphics_variation = 1
    update_gauge(ce.gauges[unit])

  elseif cls == "gate" then
    local rec = {
      entity = entity,
      name = entity.name,
      last_tick = tick,
      active = false
    }
    if entity.name == "er-signal-filter" then
      rec.duration_ticks = 180
      rec.sustained_ticks = 0
      rec.watch_signal = "any"
      rec.threshold = 0
      rec.output_signal = "signal-green"
      rec.pass_through = false
    elseif entity.name == "er-signal-delay" then
      rec.mode = "buffer"
      rec.duration_ticks = 180
      rec.hold_remaining = 0
      rec.watch_signal = "any"
      rec.threshold = 0
      rec.output_signal = "signal-green"
      rec.delay_queue = {}
    elseif entity.name == "er-signal-timer" then
      rec.on_ticks = 180
      rec.off_ticks = 180
      rec.phase_ticks = 0
      rec.output_signal = "signal-green"
      rec.paused = false
    elseif entity.name == "er-pulse-counter" then
      rec.mode = "counter"
      rec.modulo_n = 5
      rec.pulse_ticks = 15
      rec.count = 0
      rec.pulse_remaining = 0
      rec.watch_signal = "any"
      rec.count_signal = "signal-N"
      rec.output_signal = "signal-green"
    elseif entity.name == "er-memory-latch" then
      rec.mode = "signal"
      rec.set_signal = "signal-S"
      rec.reset_signal = "signal-R"
      rec.output_signal = "signal-green"
      rec.latched = false
    elseif entity.name == "er-hysteresis-switch" then
      rec.polarity = "low_on"
      rec.watch_signal = "signal-C"
      rec.low = 300
      rec.high = 400
      rec.output_signal = "signal-green"
    elseif entity.name == "er-signal-selector" then
      rec.mode = "control"
      rec.control_signal = "signal-S"
      rec.selected_channel = "A"
    end
    ce.gates[unit] = rec
    update_gate(rec, tick)

  elseif cls == "sequencer" then
    local rec = {
      entity = entity,
      name = entity.name,
      last_tick = tick,
      stages = 4,
      stage = 1,
      stage_ticks = 180,
      elapsed_ticks = 0,
      require_handshake = false,
      handshake_signal = "signal-H",
      paused = false
    }
    ce.sequencers[unit] = rec
    update_sequencer(rec, tick)
  end
end

function M.on_removed(_entity, unit_number)
  local ce = get_ce()
  ce.sensors[unit_number] = nil
  ce.gauges[unit_number] = nil
  ce.gates[unit_number] = nil
  local seq = ce.sequencers[unit_number]
  if seq then
    if seq.cam_render and seq.cam_render.valid then
      seq.cam_render.destroy()
    end
    ce.sequencers[unit_number] = nil
  end
end

function M.on_rotated(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local ce = get_ce()
  local u = entity.unit_number
  if ce.sensors[u] then update_sensor(ce.sensors[u]) end
  if ce.gauges[u] then update_gauge(ce.gauges[u]) end
end

function M.on_controls_changed(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local ce = get_ce()
  local u = entity.unit_number
  local tick = (game and game.tick) or 0
  if ce.sensors[u] then
    ce.sensors[u].last_out_hash = nil
    update_sensor(ce.sensors[u])
  elseif ce.gauges[u] then
    update_gauge(ce.gauges[u])
  elseif ce.gates[u] then
    ce.gates[u].last_out_hash = nil
    update_gate(ce.gates[u], tick)
  elseif ce.sequencers[u] then
    ce.sequencers[u].last_out_hash = nil
    update_sequencer(ce.sequencers[u], tick)
  end
end

-- Fast 5-tick cadence for active ONI logic gates & cam sequencers (0.000 ms when none placed)
function M.on_tick(tick)
  if tick % 5 ~= 0 then return end
  local ce = get_ce()
  if next(ce.gates) ~= nil then
    for unit, rec in pairs(ce.gates) do
      if not update_gate(rec, tick) then ce.gates[unit] = nil end
    end
  end
  if next(ce.sequencers) ~= nil then
    for unit, rec in pairs(ce.sequencers) do
      if not update_sequencer(rec, tick) then ce.sequencers[unit] = nil end
    end
  end
end

-- 15-tick / scheduled cadence for physics sensor bridges & analog dial gauges
function M.update(tick, _dt_ticks)
  local ce = get_ce()
  for unit, rec in pairs(ce.sensors) do
    if not update_sensor(rec) then ce.sensors[unit] = nil end
  end
  for unit, rec in pairs(ce.gauges) do
    if not update_gauge(rec) then ce.gauges[unit] = nil end
  end
  for unit, rec in pairs(ce.gates) do
    if not update_gate(rec, tick) then ce.gates[unit] = nil end
  end
  for unit, rec in pairs(ce.sequencers) do
    if not update_sequencer(rec, tick) then ce.sequencers[unit] = nil end
  end
end

-- ============================================================================
-- Blueprint Tag Serialization Helpers (`er-controls` via controls.lua)
-- ============================================================================

function M.read_controls(er, entity)
  local ce = er.control_elements
  if not (ce and entity and entity.valid and entity.unit_number) then return nil end
  local u = entity.unit_number
  local name = entity.name

  if name == "er-sensor-bridge" and ce.sensors[u] then
    return { name = name, enabled = ce.sensors[u].enabled ~= false }
  elseif name == "er-analog-gauge" and ce.gauges[u] then
    local g = ce.gauges[u]
    return {
      name = name,
      channel = g.channel or "auto",
      min_val = g.min_val or 0,
      max_val = g.max_val or 180,
      custom_scale = g.custom_scale == true,
      signal = g.signal or "signal-R"
    }
  elseif ce.gates[u] then
    local g = ce.gates[u]
    if name == "er-signal-filter" then
      return {
        name = name,
        duration_ticks = g.duration_ticks or 180,
        watch_signal = g.watch_signal or "any",
        threshold = g.threshold or 0,
        output_signal = g.output_signal or "signal-green",
        pass_through = g.pass_through == true
      }
    elseif name == "er-signal-delay" then
      return {
        name = name,
        mode = g.mode or "buffer",
        duration_ticks = g.duration_ticks or 180,
        watch_signal = g.watch_signal or "any",
        threshold = g.threshold or 0,
        output_signal = g.output_signal or "signal-green"
      }
    elseif name == "er-signal-timer" then
      return {
        name = name,
        on_ticks = g.on_ticks or 180,
        off_ticks = g.off_ticks or 180,
        output_signal = g.output_signal or "signal-green",
        paused = g.paused == true
      }
    elseif name == "er-pulse-counter" then
      return {
        name = name,
        mode = g.mode or "counter",
        modulo_n = g.modulo_n or 5,
        pulse_ticks = g.pulse_ticks or 15,
        watch_signal = g.watch_signal or "any",
        count_signal = g.count_signal or "signal-N",
        output_signal = g.output_signal or "signal-green"
      }
    elseif name == "er-memory-latch" then
      return {
        name = name,
        mode = g.mode or "signal",
        set_signal = g.set_signal or "signal-S",
        reset_signal = g.reset_signal or "signal-R",
        output_signal = g.output_signal or "signal-green"
      }
    elseif name == "er-hysteresis-switch" then
      return {
        name = name,
        polarity = g.polarity or "low_on",
        watch_signal = g.watch_signal or "signal-C",
        low = g.low or 300,
        high = g.high or 400,
        output_signal = g.output_signal or "signal-green"
      }
    elseif name == "er-signal-selector" then
      return {
        name = name,
        mode = g.mode or "control",
        control_signal = g.control_signal or "signal-S"
      }
    end
  elseif name == "er-step-sequencer" and ce.sequencers[u] then
    local s = ce.sequencers[u]
    return {
      name = name,
      stages = s.stages or 4,
      stage_ticks = s.stage_ticks or 180,
      require_handshake = s.require_handshake == true,
      handshake_signal = s.handshake_signal or "signal-H",
      paused = s.paused == true
    }
  end
  return nil
end

function M.apply_controls(er, entity, prefs)
  local ce = er.control_elements
  if not (ce and entity and entity.valid and entity.unit_number and type(prefs) == "table") then return false end
  local u = entity.unit_number
  local name = entity.name
  if prefs.name and prefs.name ~= name then return false end

  if name == "er-sensor-bridge" and ce.sensors[u] then
    if type(prefs.enabled) == "boolean" then ce.sensors[u].enabled = prefs.enabled end
    ce.sensors[u].last_out_hash = nil
    return true

  elseif name == "er-analog-gauge" and ce.gauges[u] then
    local g = ce.gauges[u]
    if type(prefs.channel) == "string" then
      for i = 1, #GAUGE_CHANNELS do
        if GAUGE_CHANNELS[i] == prefs.channel then g.channel = prefs.channel; break end
      end
    end
    if type(prefs.min_val) == "number" then
      g.min_val = prefs.min_val
      g.custom_scale = true
    end
    if type(prefs.max_val) == "number" and prefs.max_val > (g.min_val or 0) then
      g.max_val = prefs.max_val
      g.custom_scale = true
    end
    if type(prefs.custom_scale) == "boolean" then g.custom_scale = prefs.custom_scale end
    if type(prefs.signal) == "string" and prefs.signal ~= "" then g.signal = prefs.signal end
    return true

  elseif ce.gates[u] then
    local g = ce.gates[u]
    if name == "er-signal-filter" then
      if type(prefs.duration_ticks) == "number" then g.duration_ticks = math.max(5, math.min(216000, math.floor(prefs.duration_ticks))) end
      if type(prefs.watch_signal) == "string" and prefs.watch_signal ~= "" then g.watch_signal = prefs.watch_signal end
      if type(prefs.threshold) == "number" then g.threshold = math.floor(prefs.threshold) end
      if type(prefs.output_signal) == "string" and prefs.output_signal ~= "" then g.output_signal = prefs.output_signal end
      if type(prefs.pass_through) == "boolean" then g.pass_through = prefs.pass_through end
    elseif name == "er-signal-delay" then
      if prefs.mode == "buffer" or prefs.mode == "delay" then
        g.mode = prefs.mode
        g.delay_queue = {}
        g.delayed_state = false
      end
      if type(prefs.duration_ticks) == "number" then g.duration_ticks = math.max(5, math.min(216000, math.floor(prefs.duration_ticks))) end
      if type(prefs.watch_signal) == "string" and prefs.watch_signal ~= "" then g.watch_signal = prefs.watch_signal end
      if type(prefs.threshold) == "number" then g.threshold = math.floor(prefs.threshold) end
      if type(prefs.output_signal) == "string" and prefs.output_signal ~= "" then g.output_signal = prefs.output_signal end
    elseif name == "er-signal-timer" then
      if type(prefs.on_ticks) == "number" then g.on_ticks = math.max(5, math.min(216000, math.floor(prefs.on_ticks))) end
      if type(prefs.off_ticks) == "number" then g.off_ticks = math.max(5, math.min(216000, math.floor(prefs.off_ticks))) end
      if type(prefs.output_signal) == "string" and prefs.output_signal ~= "" then g.output_signal = prefs.output_signal end
      if type(prefs.paused) == "boolean" then g.paused = prefs.paused end
    elseif name == "er-pulse-counter" then
      for i = 1, #COUNTER_MODES do
        if COUNTER_MODES[i] == prefs.mode then g.mode = prefs.mode; break end
      end
      if type(prefs.modulo_n) == "number" then g.modulo_n = math.max(2, math.min(100000, math.floor(prefs.modulo_n))) end
      if type(prefs.pulse_ticks) == "number" then g.pulse_ticks = math.max(5, math.min(3600, math.floor(prefs.pulse_ticks))) end
      if type(prefs.watch_signal) == "string" and prefs.watch_signal ~= "" then g.watch_signal = prefs.watch_signal end
      if type(prefs.count_signal) == "string" and prefs.count_signal ~= "" then g.count_signal = prefs.count_signal end
      if type(prefs.output_signal) == "string" and prefs.output_signal ~= "" then g.output_signal = prefs.output_signal end
    elseif name == "er-memory-latch" then
      if prefs.mode == "signal" or prefs.mode == "wire_color" then g.mode = prefs.mode end
      if type(prefs.set_signal) == "string" and prefs.set_signal ~= "" then g.set_signal = prefs.set_signal end
      if type(prefs.reset_signal) == "string" and prefs.reset_signal ~= "" then g.reset_signal = prefs.reset_signal end
      if type(prefs.output_signal) == "string" and prefs.output_signal ~= "" then g.output_signal = prefs.output_signal end
    elseif name == "er-hysteresis-switch" then
      if prefs.polarity == "low_on" or prefs.polarity == "high_on" then g.polarity = prefs.polarity end
      if type(prefs.watch_signal) == "string" and prefs.watch_signal ~= "" then g.watch_signal = prefs.watch_signal end
      if type(prefs.low) == "number" then g.low = math.floor(prefs.low) end
      if type(prefs.high) == "number" then g.high = math.floor(prefs.high) end
      if g.high < g.low then g.high = g.low end
      if type(prefs.output_signal) == "string" and prefs.output_signal ~= "" then g.output_signal = prefs.output_signal end
    elseif name == "er-signal-selector" then
      for i = 1, #SELECTOR_MODES do
        if SELECTOR_MODES[i] == prefs.mode then g.mode = prefs.mode; break end
      end
      if type(prefs.control_signal) == "string" and prefs.control_signal ~= "" then g.control_signal = prefs.control_signal end
    end
    g.last_out_hash = nil
    return true

  elseif name == "er-step-sequencer" and ce.sequencers[u] then
    local s = ce.sequencers[u]
    if type(prefs.stages) == "number" then
      s.stages = math.max(2, math.min(8, math.floor(prefs.stages)))
      if (s.stage or 1) > s.stages then s.stage = 1 end
    end
    if type(prefs.stage_ticks) == "number" then s.stage_ticks = math.max(0, math.min(216000, math.floor(prefs.stage_ticks))) end
    if type(prefs.require_handshake) == "boolean" then s.require_handshake = prefs.require_handshake end
    if s.stage_ticks == 0 and not s.require_handshake then
      s.require_handshake = true
    end
    if type(prefs.handshake_signal) == "string" and prefs.handshake_signal ~= "" then s.handshake_signal = prefs.handshake_signal end
    if type(prefs.paused) == "boolean" then s.paused = prefs.paused end
    s.last_out_hash = nil
    return true
  end
  return false
end

-- ============================================================================
-- Left-Panel Zero-Code GUI Actions, Inspector Data & Overlays
-- ============================================================================

function M.on_gui_action(unit_number, action_id)
  local ce = get_ce()
  local tick = (game and game.tick) or 0

  local srec = ce.sensors[unit_number]
  if srec and srec.entity and srec.entity.valid then
    if action_id == "toggle_sensor" then
      srec.enabled = (srec.enabled == false)
      srec.last_out_hash = nil
      update_sensor(srec)
      return true
    end
  end

  local grec = ce.gauges[unit_number]
  if grec and grec.entity and grec.entity.valid then
    if action_id == "cycle_gauge_channel" then
      grec.channel = next_in_cycle(GAUGE_CHANNELS, grec.channel or "auto")
      if grec.channel == "auto" then grec.custom_scale = false end
      update_gauge(grec)
      return true
    elseif action_id == "cycle_gauge_scale" then
      grec.min_val = 0
      grec.max_val = next_in_cycle(GAUGE_SCALE_MAX, grec.max_val or 180)
      grec.custom_scale = true
      update_gauge(grec)
      return true
    end
  end

  local gate = ce.gates[unit_number]
  if gate and gate.entity and gate.entity.valid then
    local name = gate.name
    if name == "er-signal-filter" then
      if action_id == "cycle_duration" then
        gate.duration_ticks = next_in_cycle(DURATION_PRESETS, gate.duration_ticks or 180)
        gate.sustained_ticks = math.min(gate.sustained_ticks or 0, gate.duration_ticks)
      elseif action_id == "toggle_passthrough" then
        gate.pass_through = not (gate.pass_through == true)
      end
    elseif name == "er-signal-delay" then
      if action_id == "toggle_delay_mode" then
        gate.mode = (gate.mode == "delay") and "buffer" or "delay"
        gate.hold_remaining = 0
        gate.delay_queue = {}
        gate.delayed_state = false
      elseif action_id == "cycle_duration" then
        gate.duration_ticks = next_in_cycle(DURATION_PRESETS, gate.duration_ticks or 180)
      end
    elseif name == "er-signal-timer" then
      if action_id == "cycle_on_time" then
        gate.on_ticks = next_in_cycle(DURATION_PRESETS, gate.on_ticks or 180)
      elseif action_id == "cycle_off_time" then
        gate.off_ticks = next_in_cycle(DURATION_PRESETS, gate.off_ticks or 180)
      elseif action_id == "toggle_timer_pause" then
        gate.paused = not (gate.paused == true)
      elseif action_id == "reset_timer" then
        gate.phase_ticks = 0
      end
    elseif name == "er-pulse-counter" then
      if action_id == "cycle_counter_mode" then
        gate.mode = next_in_cycle(COUNTER_MODES, gate.mode or "counter")
        gate.count = 0
        gate.pulse_remaining = 0
      elseif action_id == "inc_modulo" then
        local cur = gate.modulo_n or 5
        gate.modulo_n = (cur >= 20) and 2 or (cur + 1)
      elseif action_id == "reset_counter" then
        gate.count = 0
        gate.pulse_remaining = 0
      end
    elseif name == "er-memory-latch" then
      if action_id == "toggle_latch_mode" then
        gate.mode = (gate.mode == "wire_color") and "signal" or "wire_color"
      elseif action_id == "manual_set" then
        gate.latched = true
      elseif action_id == "manual_reset" then
        gate.latched = false
      end
    elseif name == "er-hysteresis-switch" then
      if action_id == "toggle_polarity" then
        gate.polarity = (gate.polarity == "high_on") and "low_on" or "high_on"
      elseif action_id == "cycle_watch_signal" then
        gate.watch_signal = next_in_cycle(WATCH_SIGNALS, gate.watch_signal or "signal-C")
      elseif action_id == "cycle_band_preset" then
        local idx = 1
        for i = 1, #HYST_BANDS do
          if HYST_BANDS[i][1] == gate.low and HYST_BANDS[i][2] == gate.high then
            idx = (i % #HYST_BANDS) + 1
            break
          end
        end
        gate.low = HYST_BANDS[idx][1]
        gate.high = HYST_BANDS[idx][2]
      end
    elseif name == "er-signal-selector" then
      if action_id == "cycle_selector_mode" then
        gate.mode = next_in_cycle(SELECTOR_MODES, gate.mode or "control")
      end
    end
    gate.last_out_hash = nil
    update_gate(gate, tick)
    return true
  end

  local seq = ce.sequencers[unit_number]
  if seq and seq.entity and seq.entity.valid then
    if action_id == "cycle_stages" then
      seq.stages = ((seq.stages or 4) - 1) % 7 + 2 -- cycles 2..8
      if (seq.stage or 1) > seq.stages then seq.stage = 1 end
    elseif action_id == "cycle_stage_time" then
      seq.stage_ticks = next_in_cycle(SEQ_TIME_PRESETS, seq.stage_ticks or 180)
      if seq.stage_ticks == 0 then
        seq.require_handshake = true
      end
    elseif action_id == "toggle_handshake" then
      seq.require_handshake = not (seq.require_handshake == true)
      if not seq.require_handshake and (seq.stage_ticks or 0) == 0 then
        seq.stage_ticks = 60
      end
    elseif action_id == "step_now" then
      seq.stage = ((seq.stage or 1) % (seq.stages or 4)) + 1
      seq.elapsed_ticks = 0
    elseif action_id == "reset_sequencer" then
      seq.stage = 1
      seq.elapsed_ticks = 0
    end
    seq.last_out_hash = nil
    update_sequencer(seq, tick)
    return true
  end

  return false
end

local function fmt_secs(ticks)
  return string.format("%.1f s", (ticks or 0) / 60.0)
end

local function fmt_vsig(sig, localised)
  if not sig or sig == "any" then return sig or "any" end
  if localised and sig:sub(1, 7) == "signal-" then
    return "[virtual-signal=" .. sig .. "]"
  end
  return sig
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-control")
  local ce = get_ce()

  local srec = ce.sensors[unit_number]
  if srec and srec.entity and srec.entity.valid then
    update_sensor(srec)
    local r = srec.readings or {}
    local tgt = (srec.target_entity and srec.target_entity.valid) and srec.target_entity or nil
    local tgt_label = tgt and (localised and tgt.localised_name or tgt.name) or T("corridor-tile", "Open Tile / No Machine")
    local enabled = srec.enabled ~= false
    local dir = DIR_ARROWS[srec.probe_dir or NORTH] or "↑"
    return {
      title = { "entity-name.er-sensor-bridge" },
      domain = "control",
      status_text = not enabled and T("sensor-paused", "Telemetry Output Muted")
        or (tgt and T("sensing-target", "Sensing %s", tgt_label) or T("sensing-corridor", "Sampling Open Airflow (%s)", dir)),
      status_level = enabled and (tgt and "ok" or "warn") or "warn",
      metrics = {
        { label = T("target", "Sensed Target"), value = tgt_label },
        { label = T("sig-mech", "R / T (RPM · Torque)"), value = string.format("%d RPM · %d N·m", r.rpm or 0, r.torque or 0) },
        { label = T("sig-env", "C / A (Temp · Airflow)"), value = string.format("%d °C · %d%%", r.temp or 0, r.airflow or 0) },
        { label = T("sig-beam-stress", "W / S (Beam · Stress)"), value = string.format("%d kW · %d%%", r.beam or 0, r.stress or 0) }
      },
      actions = {
        { id = "toggle_sensor", caption = enabled and T("mute-sensor", "Mute Telemetry Output") or T("enable-sensor", "Enable Telemetry Output") }
      },
      bottlenecks = (not tgt and (r.airflow or 0) == 0)
        and { T("sensor-hint", "Place adjacent to a shaft, furnace, pipe, optical unit, or airflow corridor and connect Red/Green wire.") }
        or nil
    }
  end

  local grec = ce.gauges[unit_number]
  if grec and grec.entity and grec.entity.valid then
    update_gauge(grec)
    local src = (grec.source_entity and grec.source_entity.valid) and grec.source_entity or nil
    local src_label = src and (localised and src.localised_name or src.name) or T("no-source", "No Adjacent Machine or Wire")
    local ch = grec.channel or "auto"
    local val_str = string.format("%d %s", round_int(grec.last_val or 0), grec.last_unit or "")
    local scale_str = string.format("%d .. %d (Needle %d/16)", round_int(grec.eff_min or 0), round_int(grec.eff_max or 100), grec.last_variation or 1)
    return {
      title = { "entity-name.er-analog-gauge" },
      domain = "control",
      status_text = src and T("gauge-reading", "%s (%s)", val_str, string.format("%.0f%%", (grec.last_frac or 0) * 100))
        or T("gauge-disconnected", "Awaiting Adjacent Machine or Circuit Terminal"),
      status_level = src and (((grec.last_frac or 0) >= 0.90) and "warn" or "ok") or "warn",
      metrics = {
        { label = T("source", "Input Source"), value = src_label },
        { label = T("channel", "Watched Channel"), value = string.upper(ch) },
        { label = T("live-reading", "Dial Reading"), value = val_str },
        { label = T("dial-scale", "Dial Scale"), value = scale_str }
      },
      actions = {
        { id = "cycle_gauge_channel", caption = T("btn-gauge-channel", "Switch Channel (%s)", string.upper(ch)) },
        { id = "cycle_gauge_scale", caption = T("btn-gauge-scale", "Switch Full-Scale Range (%s)", tostring(round_int(grec.eff_max or 180))) }
      },
      bottlenecks = (not src)
        and { T("gauge-hint", "Place beside any machine to read it directly, or beside a wired pole/sensor in a remote control room.") }
        or nil
    }
  end

  local gate = ce.gates[unit_number]
  if gate and gate.entity and gate.entity.valid then
    local name = gate.name
    if name == "er-signal-filter" then
      local dur = gate.duration_ticks or 180
      local sus = gate.sustained_ticks or 0
      return {
        title = { "entity-name.er-signal-filter" },
        domain = "control",
        status_text = gate.active and T("gate-open", "Output ON (Sustained >= %s)", fmt_secs(dur))
          or (sus > 0 and T("gate-filtering", "Filtering (%s / %s)", fmt_secs(sus), fmt_secs(dur)) or T("gate-idle", "Output OFF (Waiting)")),
        status_level = gate.active and "ok" or "warn",
        metrics = {
          { label = T("sustain-window", "Sustain Threshold"), value = fmt_secs(dur) },
          { label = T("sustain-elapsed", "Held True"), value = string.format("%s / %s", fmt_secs(sus), fmt_secs(dur)) },
          { label = T("output-mode", "Output Mode"), value = gate.pass_through and T("mode-passthrough", "Pass-Through Input") or T("mode-green", "signal-green = 1") }
        },
        actions = {
          { id = "cycle_duration", caption = T("btn-sustain-time", "Sustain Time: %s", fmt_secs(dur)) },
          { id = "toggle_passthrough", caption = gate.pass_through and T("btn-pass-on", "Output: Pass-Through") or T("btn-pass-off", "Output: signal-green = 1") }
        }
      }

    elseif name == "er-signal-delay" then
      local dur = gate.duration_ticks or 180
      local mode = gate.mode or "buffer"
      local rem = gate.hold_remaining or 0
      local mode_lbl = (mode == "delay") and T("delay-shift", "Shift Delay") or T("delay-buffer", "Buffer Hold")
      return {
        title = { "entity-name.er-signal-delay" },
        domain = "control",
        status_text = gate.active and T("delay-active", "Output ON (%s · %s)", mode_lbl, fmt_secs(rem))
          or T("gate-idle", "Output OFF (Waiting)"),
        status_level = gate.active and "ok" or "warn",
        metrics = {
          { label = T("gate-mode", "Relay Mode"), value = mode_lbl },
          { label = T("duration", "Duration"), value = fmt_secs(dur) },
          { label = T("remaining", "Remaining"), value = fmt_secs(rem) }
        },
        actions = {
          { id = "toggle_delay_mode", caption = T("btn-delay-mode", "Mode: %s", mode_lbl) },
          { id = "cycle_duration", caption = T("btn-delay-time", "Duration: %s", fmt_secs(dur)) }
        }
      }

    elseif name == "er-signal-timer" then
      local on_t = gate.on_ticks or 180
      local off_t = gate.off_ticks or 180
      local ph = gate.phase_ticks or 0
      return {
        title = { "entity-name.er-signal-timer" },
        domain = "control",
        status_text = gate.in_reset and T("timer-reset", "Held in Reset (signal-R > 0)")
          or (gate.paused and T("timer-paused", "Paused")
            or (gate.active and T("timer-green", "Green Phase ON (%s / %s)", fmt_secs(ph), fmt_secs(on_t))
              or T("timer-red", "Red Phase OFF (%s / %s)", fmt_secs(math.max(0, ph - on_t)), fmt_secs(off_t)))),
        status_level = gate.active and "ok" or "warn",
        metrics = {
          { label = T("green-on", "Green ON Window"), value = fmt_secs(on_t) },
          { label = T("red-off", "Red OFF Window"), value = fmt_secs(off_t) },
          { label = T("reset-input", "External Reset"), value = fmt_vsig("signal-R", localised) .. " > 0" }
        },
        actions = {
          { id = "cycle_on_time", caption = T("btn-on-time", "Green ON: %s", fmt_secs(on_t)) },
          { id = "cycle_off_time", caption = T("btn-off-time", "Red OFF: %s", fmt_secs(off_t)) },
          { id = "toggle_timer_pause", caption = gate.paused and T("btn-resume", "Resume Timer") or T("btn-pause", "Pause Timer") },
          { id = "reset_timer", caption = T("btn-reset-phase", "Reset Cycle Phase") }
        }
      }

    elseif name == "er-pulse-counter" then
      local mode = gate.mode or "counter"
      local mod_n = gate.modulo_n or 5
      local cnt = gate.count or 0
      return {
        title = { "entity-name.er-pulse-counter" },
        domain = "control",
        status_text = (mode == "counter")
          and (gate.active and T("counter-carry", "Carry Pulse ON (Wrapped %s)", tostring(mod_n))
            or T("counter-state", "Count %s / %s", tostring(cnt), tostring(mod_n)))
          or (gate.active and T("pulse-firing", "Edge Pulse Firing") or T("pulse-armed", "Armed (%s)", mode)),
        status_level = gate.active and "ok" or "warn",
        metrics = {
          { label = T("gate-mode", "Operating Mode"), value = mode },
          { label = T("count-progress", "Count / Modulo N"), value = string.format("%d / %d", cnt, mod_n) },
          { label = T("reset-input", "Reset Signal"), value = fmt_vsig("signal-R", localised) .. " > 0" }
        },
        actions = {
          { id = "cycle_counter_mode", caption = T("btn-counter-mode", "Mode: %s", mode) },
          { id = "inc_modulo", caption = T("btn-modulo-n", "Modulo Target N = %s", tostring(mod_n)) },
          { id = "reset_counter", caption = T("btn-zero-count", "Zero Counter") }
        }
      }

    elseif name == "er-memory-latch" then
      local wire_mode = (gate.mode == "wire_color")
      local mode_lbl = wire_mode and T("latch-wires", "Red=Set · Green=Reset") or T("latch-signals", "signal-S=Set · signal-R=Reset")
      return {
        title = { "entity-name.er-memory-latch" },
        domain = "control",
        status_text = gate.active and T("latched-on", "Latched SET (Q = 1)") or T("latched-off", "Cleared RESET (Q = 0)"),
        status_level = gate.active and "ok" or "warn",
        metrics = {
          { label = T("input-wiring", "Set / Reset Rule"), value = mode_lbl },
          { label = T("tie-rule", "Simultaneous Tie"), value = T("reset-dominates", "Reset Dominates (Safe Off)") },
          { label = T("state-q", "Latched Output Q"), value = gate.active and ("1 (" .. fmt_vsig("signal-green", localised) .. ")") or "0" }
        },
        actions = {
          { id = "toggle_latch_mode", caption = T("btn-latch-mode", "Trigger: %s", mode_lbl) },
          { id = "manual_set", caption = T("btn-set-q", "Manual SET (Q = 1)") },
          { id = "manual_reset", caption = T("btn-reset-q", "Manual RESET (Q = 0)") }
        }
      }

    elseif name == "er-hysteresis-switch" then
      local pol = gate.polarity or "low_on"
      local pol_lbl = (pol == "high_on") and T("pol-high", "ON >= High · OFF <= Low")
        or T("pol-low", "ON <= Low · OFF >= High")
      local band_str = string.format("[%d .. %d]", gate.low or 300, gate.high or 400)
      return {
        title = { "entity-name.er-hysteresis-switch" },
        domain = "control",
        status_text = gate.active and T("hyst-on", "Active ON (Input %s · %s)", tostring(gate.last_in_val or 0), band_str)
          or T("hyst-off", "Standby OFF (Input %s · %s)", tostring(gate.last_in_val or 0), band_str),
        status_level = gate.active and "ok" or "warn",
        metrics = {
          { label = T("watched-sig", "Watched Signal"), value = fmt_vsig(gate.watch_signal or "signal-C", localised) },
          { label = T("deadband", "Deadband [Low, High]"), value = band_str },
          { label = T("polarity", "Switching Rule"), value = pol_lbl },
          { label = T("live-input", "Current Input"), value = tostring(gate.last_in_val or 0) }
        },
        actions = {
          { id = "toggle_polarity", caption = T("btn-polarity", "Rule: %s", pol_lbl) },
          { id = "cycle_watch_signal", caption = T("btn-watch-sig", "Watch: %s", fmt_vsig(gate.watch_signal or "signal-C", localised)) },
          { id = "cycle_band_preset", caption = T("btn-band", "Deadband Preset: %s", band_str) }
        }
      }

    elseif name == "er-signal-selector" then
      local mode = gate.mode or "control"
      local ch = gate.selected_channel or "A"
      return {
        title = { "entity-name.er-signal-selector" },
        domain = "control",
        status_text = T("selector-routing", "Routing Channel %s (%s)", ch, ch == "A" and "Red Wire" or "Green Wire"),
        status_level = gate.active and "ok" or "warn",
        metrics = {
          { label = T("selector-mode", "Selector Mode"), value = mode },
          { label = T("active-channel", "Active Input"), value = (ch == "A") and "Channel A (Red Wire)" or "Channel B (Green Wire)" },
          { label = T("control-sig", "Control Signal"), value = (mode == "control") and fmt_vsig(gate.control_signal or "signal-S", localised) or "—" }
        },
        actions = {
          { id = "cycle_selector_mode", caption = T("btn-selector-mode", "Mode: %s", mode) }
        }
      }
    end
  end

  local seq = ce.sequencers[unit_number]
  if seq and seq.entity and seq.entity.valid then
    local k = seq.stages or 4
    local s = seq.stage or 1
    local st_t = seq.stage_ticks or 180
    local el_t = seq.elapsed_ticks or 0
    return {
      title = { "entity-name.er-step-sequencer" },
      domain = "control",
      status_text = seq.in_reset and T("timer-reset", "Held in Reset (signal-R > 0)")
        or T("seq-stage", "Stage S%s / S%s (signal-%s = 1)", tostring(s), tostring(k), tostring(s)),
      status_level = "ok",
      metrics = {
        { label = T("active-stage", "Active Cam Stage"), value = string.format("S%d / S%d → %s", s, k, fmt_vsig("signal-" .. tostring(s), localised)) },
        { label = T("stage-timer", "Stage Timer"), value = (st_t > 0) and string.format("%s / %s", fmt_secs(el_t), fmt_secs(st_t)) or T("handshake-only", "Handshake Edge Only") },
        { label = T("handshake", "Process Handshake"), value = seq.require_handshake
          and string.format("%s (%s)", fmt_vsig(seq.handshake_signal or "signal-H", localised), seq.last_hs and "Ready" or "Waiting")
          or T("not-required", "Off (Pure Timed Cam)") }
      },
      actions = {
        { id = "cycle_stages", caption = T("btn-seq-stages", "Cam Stages: %s", tostring(k)) },
        { id = "cycle_stage_time", caption = T("btn-seq-time", "Stage Dwell: %s", fmt_secs(st_t)) },
        { id = "toggle_handshake", caption = seq.require_handshake and T("btn-hs-on", "Handshake (signal-H): Required") or T("btn-hs-off", "Handshake (signal-H): Optional") },
        { id = "step_now", caption = T("btn-step-now", "Advance Cam Step >>") },
        { id = "reset_sequencer", caption = T("btn-reset-s1", "Reset to Stage S1") }
      }
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid and entity.unit_number) then return nil end
  local cls = CONTROL_ENTITY_SET[entity.name]
  if not cls then return nil end

  local ce = get_ce()
  local grid = bus.grid
  local u = entity.unit_number
  local pos = entity.position
  local primitives = {}
  local amber = { r = 0.95, g = 0.75, b = 0.30, a = 0.85 }
  local cyan = { r = 0.35, g = 0.88, b = 0.95, a = 0.85 }

  if cls == "sensor" then
    local srec = ce.sensors[u]
    local d = (srec and srec.probe_dir) or grid.snap_cardinal(entity.direction)
    local v = grid.dir_vector(d)
    local tx = math.floor(pos.x) + v.x
    local ty = math.floor(pos.y) + v.y
    primitives[#primitives + 1] = {
      type = "line",
      from = pos,
      to = { tx + 0.5, ty + 0.5 },
      color = cyan,
      width = 2.5
    }
    if srec and srec.target_entity and srec.target_entity.valid then
      local bb = srec.target_entity.selection_box
      primitives[#primitives + 1] = {
        type = "rectangle",
        left_top = bb.left_top,
        right_bottom = bb.right_bottom,
        color = cyan,
        filled = false,
        width = 2
      }
    else
      primitives[#primitives + 1] = {
        type = "rectangle",
        left_top = { tx + 0.1, ty + 0.1 },
        right_bottom = { tx + 0.9, ty + 0.9 },
        color = amber,
        filled = false,
        width = 2
      }
    end
  elseif cls == "gauge" then
    local grec = ce.gauges[u]
    local src = grec and grec.source_entity
    if src and src.valid then
      primitives[#primitives + 1] = {
        type = "line",
        from = pos,
        to = src.position,
        color = amber,
        width = 2.5
      }
      local bb = src.selection_box
      primitives[#primitives + 1] = {
        type = "rectangle",
        left_top = bb.left_top,
        right_bottom = bb.right_bottom,
        color = amber,
        filled = false,
        width = 1.8
      }
    end
  elseif cls == "gate" and entity.name ~= "er-signal-timer" then
    local d = grid.snap_cardinal(entity.direction)
    local v = grid.dir_vector(d)
    local span = (entity.name == "er-signal-selector") and 1.1 or 0.65
    primitives[#primitives + 1] = {
      type = "line",
      from = { pos.x - v.x * span, pos.y - v.y * span },
      to = { pos.x + v.x * span, pos.y + v.y * span },
      color = amber,
      width = 2.5
    }
    primitives[#primitives + 1] = {
      type = "circle",
      target = { pos.x + v.x * span, pos.y + v.y * span },
      radius = 0.14,
      color = { r = 0.35, g = 0.95, b = 0.50, a = 0.90 },
      filled = true
    }
  end

  return (#primitives > 0) and primitives or nil
end

-- ============================================================================
-- Remote & Test Introspection Helpers
-- ============================================================================

function M.get_state(unit_number)
  local ce = get_ce()
  local s = ce.sensors[unit_number]
  if s then
    return {
      class = "sensor",
      name = s.name,
      enabled = s.enabled ~= false,
      readings = s.readings and table.deepcopy(s.readings) or nil,
      target_unit = (s.target_entity and s.target_entity.valid) and s.target_entity.unit_number or nil
    }
  end
  local g = ce.gauges[unit_number]
  if g then
    return {
      class = "gauge",
      name = g.name,
      channel = g.channel,
      min_val = g.eff_min or g.min_val,
      max_val = g.eff_max or g.max_val,
      value = g.last_val,
      variation = g.last_variation or (g.entity and g.entity.valid and g.entity.graphics_variation) or 1,
      source_unit = (g.source_entity and g.source_entity.valid) and g.source_entity.unit_number or nil
    }
  end
  local gate = ce.gates[unit_number]
  if gate then
    return {
      class = "gate",
      name = gate.name,
      active = gate.active == true,
      mode = gate.mode,
      polarity = gate.polarity,
      duration_ticks = gate.duration_ticks,
      sustained_ticks = gate.sustained_ticks,
      hold_remaining = gate.hold_remaining,
      on_ticks = gate.on_ticks,
      off_ticks = gate.off_ticks,
      phase_ticks = gate.phase_ticks,
      modulo_n = gate.modulo_n,
      count = gate.count,
      latched = gate.latched,
      low = gate.low,
      high = gate.high,
      watch_signal = gate.watch_signal,
      selected_channel = gate.selected_channel
    }
  end
  local seq = ce.sequencers[unit_number]
  if seq then
    return {
      class = "sequencer",
      name = seq.name,
      stages = seq.stages,
      stage = seq.stage,
      stage_ticks = seq.stage_ticks,
      elapsed_ticks = seq.elapsed_ticks,
      require_handshake = seq.require_handshake == true
    }
  end
  return nil
end

function M.set_config(unit_number, cfg)
  local er = bus.storage.get()
  local erec = er.entities[unit_number]
  local ent = erec and erec.entity
  if not (ent and ent.valid and type(cfg) == "table") then return false end
  local payload = table.deepcopy(cfg)
  payload.name = ent.name
  if M.apply_controls(er, ent, payload) then
    M.on_controls_changed(ent)
    return true
  end
  return false
end

return M
