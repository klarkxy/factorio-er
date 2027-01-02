-- Issue #35 (PR-3b): Observable, Non-Destructive & Auto-Recoverable Engineering Failure Framework.
-- Exercises the shared 6-state deterministic protection engine (`mod/scripts/util/protection.lua`):
--   NOMINAL -> WARNING -> DERATED -> TRIPPED -> RECOVERING -> AUTO-RESUME (NOMINAL)
-- across all 5 live complex-industry operating envelopes (`er-heat-pump`, `er-combustion-chamber`,
-- `er-distillation-stage`, `er-induction-heater`, `er-accelerator-cavity` & `er-particle-target`),
-- plus Left Panel diagnostics, `er-sensor-bridge` (`signal-S` 0..100), `er-analog-gauge` (`1..16`),
-- `er-auto-repair-monitor` trip detection, twin-rig tick/stress determinism, zero HP damage, and
-- unsevered auxiliary recovery paths.
--
-- Dedicated isolated southwest arena: x in [-280, -212], y in [122, 194].

local M = {}

local API = "engineering_revolution"
local N = defines.direction.north
local E = defines.direction.east
local S = defines.direction.south
local W = defines.direction.west
local WIRE_RED = defines.wire_connector_id.circuit_red

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  local ent = assert(surface.create_entity(spec), "Failed to place " .. tostring(spec.name))
  if ent.electric_buffer_size and ent.electric_buffer_size > 0 then
    ent.energy = ent.electric_buffer_size
  end
  return ent
end

local function wire(a, cid_a, b, cid_b)
  local ca = a.get_wire_connector(cid_a, true)
  local cb = b.get_wire_connector(cid_b, true)
  assert(ca and cb, "Missing wire connector")
  ca.connect_to(cb, false)
end

local function read_pole_signal(pole, sig_name)
  local sigs = pole.get_signals(WIRE_RED)
  for _, entry in ipairs(sigs or {}) do
    if entry.signal and entry.signal.name == sig_name then
      return entry.count or 0
    end
  end
  return 0
end

local function inspect_protection(p, entity, reason, check)
  remote.call(API, "focus_inspector", p.index, nil)
  p.selected = entity
  local rows = serpent.line(entity.get_tooltip_fields())
  check(p.game_view_settings.show_entity_tooltip and rows:find("er-protection.reason-" .. reason, 1, true),
    "Native protection cause on " .. entity.name .. ": " .. reason)
  -- The detailed lamp, recovery instructions and ETA require an explicit inspection.
  remote.call(API, "focus_inspector", p.index, entity.unit_number)
  return p.gui.left.er_inspector_frame
end

local function find_gui(el, target_name)
  if not (el and el.valid) then return nil end
  if el.name == target_name then return el end
  for _, child in ipairs(el.children) do
    local found = find_gui(child, target_name)
    if found then return found end
  end
  return nil
end

local function collect_gui_strings(el, out)
  out = out or {}
  if not (el and el.valid) then return out end
  if el.caption ~= nil then
    out[#out + 1] = serpent.line(el.caption)
  end
  for _, child in ipairs(el.children) do
    collect_gui_strings(child, out)
  end
  return out
end

local function total_coal_joules(chamber)
  local inv = chamber.get_inventory(defines.inventory.fuel)
  local count = inv and inv.get_item_count("coal") or 0
  local rem = chamber.burner and chamber.burner.remaining_burning_fuel or 0
  return count * 4e6 + rem
end

local function build_heat_pump_rig(surface, cx, cy)
  local hp = place(surface, { name = "er-heat-pump", position = { cx, cy }, direction = N })
  hp.set_recipe("er-heat-pump-chill")
  hp.crafting_progress = 0.88

  local p_in = place(surface, { name = "infinity-pipe", position = { cx - 2.0, cy - 1.0 } })
  p_in.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" })

  local p_cold = place(surface, { name = "infinity-pipe", position = { cx + 2.0, cy - 1.0 } })
  p_cold.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })

  local valve = place(surface, { name = "pipe", position = { cx + 2.0, cy + 1.0 } })
  local ct = place(surface, { name = "er-cooling-tower", position = { cx + 4.0, cy + 1.0 }, direction = N })
  ct.set_recipe("er-cooling-tower-reject")

  local ct_drain = place(surface, { name = "infinity-pipe", position = { cx + 4.0, cy + 3.0 } })
  ct_drain.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })

  local fan = place(surface, { name = "er-electric-fan", position = { cx + 4.5, cy - 2.5 }, direction = S })

  return {
    cx = cx,
    cy = cy,
    hp = hp,
    valve = valve,
    ct = ct,
    fan = fan
  }
end

local function block_heat_pump_hot_outlet(rig)
  if rig.valve and rig.valve.valid then
    rig.valve.destroy()
    rig.valve = nil
  end
  local fc = rig.hp.fluids_count or 4
  local cur = rig.hp.get_fluid(fc)
  local cur_amt = (cur and cur.amount) or 0
  if cur_amt < 45.0 then
    rig.hp.add_fluid(fc, {
      name = "er-thermal-coolant",
      amount = 45.0 - cur_amt,
      temperature = 200
    })
  end
end

local function restore_heat_pump_hot_outlet(surface, rig)
  if not (rig.valve and rig.valve.valid) then
    rig.valve = place(surface, { name = "pipe", position = { rig.cx + 2.0, rig.cy + 1.0 } })
  end
end

-- ============================================================================
-- Tick 1 Setup
-- ============================================================================
function M.setup(surface, assert_true, tlog)
  surface.request_to_generate_chunks({ -246, 158 }, 4)
  surface.force_generate_chunk_requests()

  local tiles = {}
  for x = -280, -212 do
    for y = 122, 194 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  for _, e in ipairs(surface.find_entities({ { -280, 122 }, { -212, 194 } })) do
    if e.type ~= "character" then
      e.destroy()
    end
  end

  -- Clean 200 MW main grid across all non-brownout rigs
  local main_eei = surface.create_entity({
    name = "electric-energy-interface",
    position = { -273, 132 },
    force = "player"
  })
  main_eei.electric_buffer_size = 1e9
  main_eei.power_production = 2e8 / 60
  main_eei.power_usage = 0
  main_eei.energy = 1e9

  for _, pos in ipairs({
    { -270, 132 }, { -252, 132 }, { -234, 132 }, { -226, 148 },
    { -270, 150 }, { -252, 150 }, { -226, 166 },
    { -270, 168 }, { -252, 168 }
  }) do
    place(surface, { name = "substation", position = pos })
  end

  -- Electrically isolated switchable brownout grid at (-262, 187)
  -- Distance to (-270, 168) is sqrt(64+361)=20.6 > 18; distance to (-252, 168) is sqrt(100+361)=21.5 > 18!
  local brown_eei = surface.create_entity({
    name = "electric-energy-interface",
    position = { -265, 187 },
    force = "player"
  })
  brown_eei.electric_buffer_size = 5e7
  brown_eei.power_production = 2e7 / 60
  brown_eei.power_usage = 0
  brown_eei.energy = 5e7
  local brown_sub = place(surface, { name = "substation", position = { -262, 187 } })

  -- 1. Twin Cryogenics Rigs A & B + Transient Fluctuation Rig T
  local rig_a = build_heat_pump_rig(surface, -270.5, 134.5)
  local rig_b = build_heat_pump_rig(surface, -270.5, 148.5)
  local rig_t = build_heat_pump_rig(surface, -270.5, 162.5)

  -- Live ONI telemetry on Rig A: er-sensor-bridge (signal-S) + er-analog-gauge (1..16 needle)
  local sensor_a = place(surface, { name = "er-sensor-bridge", position = { -270.5, 136.5 }, direction = N })
  local pole_a = place(surface, { name = "small-electric-pole", position = { -272.5, 136.5 } })
  local gauge_a = place(surface, { name = "er-analog-gauge", position = { -271.5, 136.5 }, direction = N })
  wire(sensor_a, WIRE_RED, pole_a, WIRE_RED)
  remote.call(API, "set_control_element_config", gauge_a.unit_number, {
    channel = "stress",
    min_val = 0,
    max_val = 100
  })

  -- Mobile vehicle equipped with er-auto-repair-monitor within 20-tile monitor sweep radius
  local mon_car = place(surface, { name = "car", position = { -258.5, 141.5 }, direction = N })
  -- This is a stationary trip sensor. Random spawns outside the cleared site
  -- must not destroy it before the 19-second protection sample.
  mon_car.destructible = false
  assert(mon_car.grid.put({ name = "er-portable-fusion-core", position = { 0, 0 } }))
  local mon_eq = assert(mon_car.grid.put({ name = "er-auto-repair-monitor", position = { 4, 0 } }))
  mon_eq.energy = mon_eq.max_energy

  -- 2. Thermal Rig: forced-draft er-combustion-chamber exporting into thermal accumulator + cooling fin
  local cc_over = place(surface, { name = "er-combustion-chamber", position = { -250.5, 134.5 } })
  cc_over.insert({ name = "coal", count = 40 })
  cc_over.temperature = 420
  local cc_fan = place(surface, { name = "er-electric-fan", position = { -250.0, 131.0 }, direction = S })
  local cc_pipe = place(surface, { name = "er-heat-pipe", position = { -248.5, 134.5 } })
  local cc_sink = place(surface, { name = "er-thermal-accumulator", position = { -246.5, 134.5 } })
  cc_sink.temperature = 160
  local cc_fin = place(surface, { name = "er-cooling-fin", position = { -244.5, 134.5 } })

  -- 3. Chemistry Rig: er-distillation-stage running balanced crude cut at safe 360 °C
  --    Heat pipe connects to South-East heat port (-249.5, 152.5) -> heater at (-248.0, 152.0),
  --    leaving (-250.5, 152.5..156.5) 100% clear for Reflux Pipe + Reflux Condenser on recovery!
  local dist_over = place(surface, { name = "er-distillation-stage", position = { -250.5, 150.5 }, direction = N })
  dist_over.set_recipe("er-distill-crude-balanced")
  dist_over.temperature = 360
  dist_over.crafting_progress = 0.88
  local dist_in = place(surface, { name = "infinity-pipe", position = { -252.5, 150.5 } })
  dist_in.set_infinity_pipe_filter({ name = "crude-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
  for ox = -251.5, -249.5, 1.0 do
    local dp = place(surface, { name = "infinity-pipe", position = { ox, 148.5 } })
    dp.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" })
  end
  local dist_hp = place(surface, { name = "er-heat-pipe", position = { -249.5, 152.5 } })
  local dist_heater = place(surface, { name = "er-electric-heater", position = { -248.0, 152.0 } })
  dist_heater.temperature = 360

  -- 4. Electromagnetism Rig: single 10 T superconducting coil driving er-induction-heater cooled by electric fan
  local ind_coil = place(surface, { name = "er-superconducting-coil", position = { -234.0, 128.0 } })
  ind_coil.set_recipe("er-cryo-coil-cooling")
  local ind_cin = place(surface, { name = "infinity-pipe", position = { -235.5, 128.5 } })
  ind_cin.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -50, mode = "at-least" })
  local ind_cout = place(surface, { name = "infinity-pipe", position = { -232.5, 128.5 } })
  ind_cout.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })

  local ind_over = place(surface, { name = "er-induction-heater", position = { -234.5, 133.5 } })
  ind_over.insert({ name = "iron-ore", count = 400 })
  ind_over.crafting_progress = 0.88
  local ind_fan = place(surface, { name = "er-electric-fan", position = { -234.0, 137.0 }, direction = N })

  -- 5A. High-Energy Target Rig: 500 MeV @ 1.25x 3-Cavity Superconducting Ring centered on 10 T coil (-226.0, 168.0)
  local ring_coil = place(surface, { name = "er-superconducting-coil", position = { -226.0, 168.0 } })
  ring_coil.set_recipe("er-cryo-coil-cooling")
  local rcin = place(surface, { name = "infinity-pipe", position = { -227.5, 168.5 } })
  rcin.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -50, mode = "at-least" })
  local rcout = place(surface, { name = "infinity-pipe", position = { -224.5, 168.5 } })
  rcout.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })

  place(surface, { name = "er-bending-magnet", position = { -232.5, 162.5 }, direction = E })
  local hep_inj = place(surface, { name = "er-particle-injector", position = { -229.5, 162.5 }, direction = E })
  local hep_cav1 = place(surface, { name = "er-accelerator-cavity", position = { -226.5, 162.5 }, direction = E })
  place(surface, { name = "er-beam-extractor", position = { -223.5, 162.5 }, direction = N })
  place(surface, { name = "er-bending-magnet", position = { -220.5, 162.5 }, direction = S })
  place(surface, { name = "er-accelerator-cavity", position = { -220.5, 168.5 }, direction = S })
  place(surface, { name = "er-bending-magnet", position = { -220.5, 174.5 }, direction = W })
  place(surface, { name = "er-accelerator-cavity", position = { -226.5, 174.5 }, direction = W })
  place(surface, { name = "er-bending-magnet", position = { -232.5, 174.5 }, direction = N })

  local hep_tgt = place(surface, { name = "er-particle-target", position = { -223.5, 157.5 } })
  hep_tgt.set_recipe("er-beam-enrich-steel")
  hep_tgt.insert({ name = "iron-plate", count = 200 })
  hep_tgt.insert({ name = "coal", count = 200 })
  hep_tgt.crafting_progress = 0.88
  local hep_fan = place(surface, { name = "er-electric-fan", position = { -223.0, 154.0 }, direction = S })

  -- 5B. High-Energy RF Cavity Brownout Rig: Main-grid Injector (-268.5, 174.5, S) -> Brownout-grid Cavity (-268.5, 184.5, S)
  local lin_inj = place(surface, { name = "er-particle-injector", position = { -268.5, 174.5 }, direction = S })
  local hep_cav2 = place(surface, { name = "er-accelerator-cavity", position = { -268.5, 184.5 }, direction = S })

  storage.er_protection_rigs = {
    rig_a = rig_a,
    rig_b = rig_b,
    rig_t = rig_t,
    sensor_a = sensor_a,
    pole_a = pole_a,
    gauge_a = gauge_a,
    mon_car = mon_car,
    cc_over = cc_over,
    cc_fan = cc_fan,
    cc_pipe = cc_pipe,
    cc_sink = cc_sink,
    cc_fin = cc_fin,
    dist_over = dist_over,
    dist_hp = dist_hp,
    dist_heater = dist_heater,
    ind_over = ind_over,
    ind_fan = ind_fan,
    brown_eei = brown_eei,
    brown_sub = brown_sub,
    hep_inj = hep_inj,
    hep_cav1 = hep_cav1,
    lin_inj = lin_inj,
    hep_cav2 = hep_cav2,
    hep_tgt = hep_tgt,
    hep_fan = hep_fan,
    brownout_active = false,
    overtemp_distill = false,
    breach_start_tick = nil,
    restore_start_tick = nil
  }

  remote.call(API, "force_sync")
  remote.call(API, "sync_control_elements")
  assert_true(rig_a.hp.valid and rig_b.hp.valid and cc_over.valid and dist_over.valid and ind_over.valid and hep_tgt.valid and hep_cav2.valid,
    "Issue #35 Setup: all 5-domain protection & recovery rigs spawned in isolated arena")
  if tlog then
    tlog("Issue #35 Protection & Auto-Recovery rigs initialized at (-280..-212, 122..194)")
  end
end

-- ============================================================================
-- Deterministic 4-Phase Verification Timeline (Ticks 120 .. 2100)
-- ============================================================================
function M.step(tick, assert_true, tlog)
  local rigs = storage.er_protection_rigs
  if not rigs then return false end
  local surface = rigs.rig_a.hp.surface

  -- Maintain controlled brownout (< 25% electric buffer while > 0 J) & 585 °C unrefluxed jacket (> 520 °C, < 620 °C) during breach
  if rigs.brownout_active then
    rigs.brown_eei.power_production = 0
    rigs.brown_eei.energy = 0
    if rigs.hep_cav2 and rigs.hep_cav2.valid then
      local cap = rigs.hep_cav2.electric_buffer_size or 6e6
      rigs.hep_cav2.energy = math.max(5000, math.min(rigs.hep_cav2.energy or 0, cap * 0.20))
    end
  end
  if rigs.overtemp_distill and rigs.dist_heater and rigs.dist_heater.valid then
    rigs.dist_heater.temperature = 590
    if rigs.dist_over and rigs.dist_over.valid and rigs.dist_over.temperature < 580 then
      rigs.dist_over.temperature = 585
    end
  end
  -- Keep high-speed induction heater & particle target output slots clear so they never stall on full_output
  if tick % 30 == 0 then
    for _, ent in ipairs({ rigs.ind_over, rigs.hep_tgt }) do
      if ent and ent.valid then
        local out_inv = ent.get_inventory(defines.inventory.crafter_output)
        if out_inv and not out_inv.is_empty() then
          out_inv.clear()
        end
      end
    end
  end

  -- --------------------------------------------------------------------------
  -- PHASE 1 (Tick 120): Steady-State Nominal Operation + Trigger Breaches
  -- --------------------------------------------------------------------------
  if tick == 120 then
    remote.call(API, "force_sync")
    remote.call(API, "sync_control_elements")

    local pa = remote.call(API, "get_protection_state", rigs.rig_a.hp.unit_number)
    local pb = remote.call(API, "get_protection_state", rigs.rig_b.hp.unit_number)
    local pc = remote.call(API, "get_protection_state", rigs.cc_over.unit_number)
    local pd = remote.call(API, "get_protection_state", rigs.dist_over.unit_number)
    local pi = remote.call(API, "get_protection_state", rigs.ind_over.unit_number)
    local pcav = remote.call(API, "get_protection_state", rigs.hep_cav2.unit_number)
    local pt = remote.call(API, "get_protection_state", rigs.hep_tgt.unit_number)
    local sig_s = read_pole_signal(rigs.pole_a, "signal-S")

    assert_true(pa and pa.state == "nominal" and (pa.u or 1) == 0
      and pb and pb.state == "nominal" and (pb.u or 1) == 0
      and pc and pc.state == "nominal" and (pc.u or 1) == 0
      and pd and pd.state == "nominal" and (pd.u or 1) == 0
      and pi and pi.state == "nominal" and (pi.u or 1) == 0
      and pcav and pcav.state == "nominal" and (pcav.u or 1) == 0
      and pt and pt.state == "nominal" and (pt.u or 1) == 0,
      string.format("Phase 1 Steady State: all 5 complex-industry domains run NOMINAL (u={hp=%.2f,cc=%.2f,dist=%.2f,ind=%.2f,cav=%.2f,tgt=%.2f})",
        pa and pa.u or -1, pc and pc.u or -1, pd and pd.u or -1, pi and pi.u or -1, pcav and pcav.u or -1, pt and pt.u or -1))
    assert_true(rigs.rig_a.hp.products_finished >= 1 and rigs.dist_over.products_finished >= 1
      and rigs.ind_over.products_finished >= 1 and rigs.hep_tgt.products_finished >= 1,
      string.format("Phase 1 Steady State: active production (hp=%d, dist=%d, ind=%d, hep=%d)",
        rigs.rig_a.hp.products_finished, rigs.dist_over.products_finished,
        rigs.ind_over.products_finished, rigs.hep_tgt.products_finished))
    assert_true(sig_s == 0 and rigs.gauge_a.graphics_variation == 1,
      string.format("Phase 1 Telemetry: er-sensor-bridge signal-S=%d and er-analog-gauge needle variation=%d",
        sig_s, rigs.gauge_a.graphics_variation))

    -- Trigger Phase 2 transient fluctuation on Rig T AND Phase 3 sustained breaches on Twin Rigs A & B + 4 domains!
    rigs.breach_start_tick = tick
    block_heat_pump_hot_outlet(rigs.rig_t)
    block_heat_pump_hot_outlet(rigs.rig_a)
    block_heat_pump_hot_outlet(rigs.rig_b)

    -- Dead-head forced-draft combustion chamber at 845 °C (sever heat export pipe)
    if rigs.cc_pipe and rigs.cc_pipe.valid then
      rigs.cc_pipe.destroy()
      rigs.cc_pipe = nil
    end
    rigs.cc_over.temperature = 845.0

    -- Over-fire unrefluxed distillation column to 585 °C (> 520 °C unrefluxed ceiling, < 620 °C refluxed ceiling)
    rigs.overtemp_distill = true
    rigs.dist_heater.temperature = 590.0
    rigs.dist_over.temperature = 585.0

    -- Remove cooling airflow from 10 T superconducting induction heater
    if rigs.ind_fan and rigs.ind_fan.valid then
      rigs.ind_fan.destroy()
      rigs.ind_fan = nil
    end

    -- Remove cooling airflow from 500 MeV @ 1.25x particle target
    if rigs.hep_fan and rigs.hep_fan.valid then
      rigs.hep_fan.destroy()
      rigs.hep_fan = nil
    end

    -- Induce electric brownout (< 20% buffer) on isolated linear RF cavity 2
    rigs.brownout_active = true
    rigs.brown_eei.power_production = 0
    rigs.brown_eei.energy = 0
    rigs.hep_cav2.energy = (rigs.hep_cav2.electric_buffer_size or 6e6) * 0.18
    return false
  end

  -- --------------------------------------------------------------------------
  -- PHASE 2A (Tick 630, +8.5s): WARNING Envelope (0.50 <= u < 0.80) -> Restore Transient Rig T
  -- --------------------------------------------------------------------------
  if tick == 630 then
    remote.call(API, "sync_control_elements")
    local pt_rig = remote.call(API, "get_protection_state", rigs.rig_t.hp.unit_number)
    local pa = remote.call(API, "get_protection_state", rigs.rig_a.hp.unit_number)
    local pb = remote.call(API, "get_protection_state", rigs.rig_b.hp.unit_number)
    local sig_s = read_pole_signal(rigs.pole_a, "signal-S")

    assert_true(pt_rig and pt_rig.state == "warning" and pt_rig.u >= 0.50 and pt_rig.u < 0.80 and pt_rig.trip_count == 0,
      string.format("Phase 2 Transient Fluctuation: Rig T entered WARNING without tripping (u=%.3f)", pt_rig and pt_rig.u or -1))
    assert_true(pa and pb and pa.state == "warning" and math.abs(pa.u - pb.u) < 1e-9,
      string.format("Phase 2 Twin Determinism: Rig A and Rig B accumulate identical u=%.4f", pa and pa.u or -1))
    assert_true(sig_s >= 50 and sig_s < 80 and rigs.gauge_a.graphics_variation >= 8 and rigs.gauge_a.graphics_variation <= 14,
      string.format("Phase 2 Telemetry: signal-S=%d (50..79) and analog gauge variation=%d", sig_s, rigs.gauge_a.graphics_variation))

    -- Verify Left Panel displays amber lamp + warning badge + recovery hint during WARNING
    local p = game.players[1]
    if p and p.valid then
      local prev_sel = p.selected
      local frame = inspect_protection(p, rigs.rig_a.hp, "heat-pump-saturated", assert_true)
      local lamp = find_gui(frame, "lamp")
      local caps = table.concat(collect_gui_strings(frame), " | ")
      assert_true(frame ~= nil and lamp ~= nil and lamp.sprite == "utility/status_yellow"
        and (caps:find("badge-warning", 1, true) ~= nil or caps:find("Warning", 1, true) ~= nil)
        and (caps:find("heat-pump-drain-hot", 1, true) ~= nil or caps:find("Cooling Tower", 1, true) ~= nil),
        "Phase 2 Left Panel: WARNING displays amber status lamp, stress cause & Cooling Tower recovery hint")
      remote.call(API, "focus_inspector", p.index, nil)
      p.selected = prev_sel
    end

    -- Restore Rig T's cooling tower connection now so transient spike recovers without ever tripping!
    restore_heat_pump_hot_outlet(surface, rigs.rig_t)
    return false
  end

  -- --------------------------------------------------------------------------
  -- PHASE 3A (Tick 900, +13.0s): DERATED Smooth Throttling (0.80 <= u < 1.00)
  -- --------------------------------------------------------------------------
  if tick == 900 then
    remote.call(API, "sync_control_elements")
    local pa = remote.call(API, "get_protection_state", rigs.rig_a.hp.unit_number)
    local pb = remote.call(API, "get_protection_state", rigs.rig_b.hp.unit_number)
    local pt_rig = remote.call(API, "get_protection_state", rigs.rig_t.hp.unit_number)
    local sig_s = read_pole_signal(rigs.pole_a, "signal-S")

    assert_true(pa and pa.state == "derated" and pa.u >= 0.80 and pa.u < 1.00
      and pa.derate_mult < 1.0 and pa.derate_mult >= 0.50 and rigs.rig_a.hp.crafting_speed < 0.99,
      string.format("Phase 3A DERATED: Rig A smoothly throttled prior to trip (u=%.3f, mult=%.2f, speed=%.2f)",
        pa and pa.u or -1, pa and pa.derate_mult or -1, rigs.rig_a.hp.crafting_speed))
    assert_true(pb and pb.state == "derated" and math.abs(pa.u - pb.u) < 1e-9,
      "Phase 3A Twin Determinism: Rig A and Rig B match to 1e-9 in DERATED")
    assert_true(sig_s >= 80 and sig_s < 100,
      string.format("Phase 3A Telemetry: signal-S=%d in DERATED band [80..99]", sig_s))
    assert_true(pt_rig and pt_rig.state == "nominal" and pt_rig.u < 0.50 and pt_rig.trip_count == 0,
      string.format("Phase 2 Transient Recovery: Rig T decayed back into NOMINAL without tripping (u=%.3f)",
        pt_rig and pt_rig.u or -1))
    return false
  end

  -- --------------------------------------------------------------------------
  -- PHASE 3B (Tick 1140, +17.0s): Deterministic Protective TRIP + Zero Damage + Unsevered Auxiliaries
  -- --------------------------------------------------------------------------
  if tick == 1140 then
    remote.call(API, "force_sync")
    remote.call(API, "sync_control_elements")

    -- Verify Rig T completed full decay to u == 0.0 with 0 trips!
    local pt_rig = remote.call(API, "get_protection_state", rigs.rig_t.hp.unit_number)
    assert_true(pt_rig and pt_rig.state == "nominal" and (pt_rig.u or 1) <= 0.05 and pt_rig.trip_count == 0
      and not rigs.rig_t.hp.disabled_by_script,
      string.format("Phase 2 Complete: transient fluctuation fully cleared without tripping (u=%.3f, trips=%d)",
        pt_rig and pt_rig.u or -1, pt_rig and pt_rig.trip_count or -1))

    local pa = remote.call(API, "get_protection_state", rigs.rig_a.hp.unit_number)
    local pb = remote.call(API, "get_protection_state", rigs.rig_b.hp.unit_number)
    local pc = remote.call(API, "get_protection_state", rigs.cc_over.unit_number)
    local pd = remote.call(API, "get_protection_state", rigs.dist_over.unit_number)
    local pi = remote.call(API, "get_protection_state", rigs.ind_over.unit_number)
    local pcav = remote.call(API, "get_protection_state", rigs.hep_cav2.unit_number)
    local ptgt = remote.call(API, "get_protection_state", rigs.hep_tgt.unit_number)

    -- 1. All 5 domains tripped deterministically
    assert_true(pa and pa.tripped and pa.state == "tripped" and rigs.rig_a.hp.disabled_by_script,
      "Phase 3B Cryogenics Trip: er-heat-pump latched TRIPPED (disabled_by_script=true)")
    assert_true(pb and pb.tripped and pb.state == "tripped"
      and pa.last_trip_tick == pb.last_trip_tick and math.abs(pa.u - pb.u) < 1e-9,
      string.format("Phase 3B Twin Reproducibility: Rig A & Rig B tripped on identical tick=%s (accum=%d ticks)",
        tostring(pa and pa.last_trip_tick), (pa and pa.last_trip_tick or tick) - rigs.breach_start_tick))
    assert_true(pc and pc.tripped and pc.state == "tripped" and rigs.cc_over.disabled_by_script,
      string.format("Phase 3B Thermal Trip: dead-headed forced-draft er-combustion-chamber latched TRIPPED (u=%.2f)", pc and pc.u or -1))
    assert_true(pd and pd.tripped and pd.state == "tripped" and rigs.dist_over.disabled_by_script,
      "Phase 3B Chemistry Trip: over-heated unrefluxed er-distillation-stage latched TRIPPED")
    assert_true(pi and pi.tripped and pi.state == "tripped" and rigs.ind_over.disabled_by_script,
      string.format("Phase 3B Electromagnetism Trip: uncooled 10T er-induction-heater latched TRIPPED (u=%.2f)", pi and pi.u or -1))
    assert_true(pcav and pcav.tripped and ptgt and ptgt.tripped and rigs.hep_tgt.disabled_by_script,
      string.format("Phase 3B High-Energy Trip: browned-out cavity (u=%.2f) & uncooled 500MeV target (u=%.2f) latched TRIPPED",
        pcav and pcav.u or -1, ptgt and ptgt.u or -1))

    -- 2. ZERO entity HP damage & ZERO explosions across every tripped complex-industry machine
    for _, ent in ipairs({
      rigs.rig_a.hp, rigs.rig_b.hp, rigs.cc_over, rigs.dist_over,
      rigs.ind_over, rigs.hep_cav2, rigs.hep_tgt
    }) do
      assert_true(ent.valid and ent.health == ent.max_health,
        string.format("Phase 3B Non-Destructive Guarantee: %s took 0 HP damage (%d/%d)",
          ent.name, ent.health, ent.max_health))
    end

    -- 3. Unsevered Recovery Path Invariant: auxiliary cooling towers, fans, heat pipes & fins remain active!
    for _, aux in ipairs({
      rigs.rig_a.ct, rigs.rig_a.fan, rigs.rig_b.ct, rigs.rig_b.fan,
      rigs.cc_fan, rigs.cc_sink, rigs.cc_fin
    }) do
      assert_true(aux.valid and not aux.disabled_by_script,
        string.format("Phase 3B Unsevered Recovery Path: auxiliary %s remains 100%% active", aux.name))
    end

    -- 4. Live Telemetry: signal-S == 100, analog gauge == 16, auto-repair-monitor tripped_count >= 1
    local sig_s = read_pole_signal(rigs.pole_a, "signal-S")
    assert_true(sig_s == 100 and rigs.gauge_a.graphics_variation == 16,
      string.format("Phase 3B Telemetry: signal-S=%d and analog gauge needle variation=%d at full trip",
        sig_s, rigs.gauge_a.graphics_variation))

    local mon_info = remote.call(API, "get_equipment_carrier_state", { unit_number = rigs.mon_car.unit_number })
    assert_true(mon_info and mon_info.monitor and (mon_info.monitor.tripped_count or 0) >= 1,
      string.format("Phase 3B Field Monitor: er-auto-repair-monitor detected %d nearby tripped machines",
        (mon_info and mon_info.monitor and mon_info.monitor.tripped_count) or 0))

    -- 5. Left Panel displays red status lamp, exact trip cause & actionable recovery instruction
    local p = game.players[1]
    if p and p.valid then
      local prev_sel = p.selected
      for _, check_spec in ipairs({
        { ent = rigs.rig_a.hp,  reason = "heat-pump-saturated", rec = "heat-pump-drain-hot" },
        { ent = rigs.cc_over,   reason = "chamber-overtemp",    rec = "chamber-export-heat" },
        { ent = rigs.dist_over, reason = "distill-overdrive",   rec = "distill-restore-reflux" },
        { ent = rigs.ind_over,  reason = "induction-overload",  rec = "induction-cool-power" },
        { ent = rigs.hep_tgt,   reason = "hep-target-overload", rec = "hep-target-cool-power" }
      }) do
        local frame = inspect_protection(p, check_spec.ent, check_spec.reason, assert_true)
        local lamp = find_gui(frame, "lamp")
        local caps = table.concat(collect_gui_strings(frame), " | ")
        assert_true(frame ~= nil and lamp ~= nil and lamp.sprite == "utility/status_not_working"
          and caps:find(check_spec.reason, 1, true) ~= nil
          and caps:find(check_spec.rec, 1, true) ~= nil,
          string.format("Phase 3B Left Panel (%s): displays red trip badge, cause '%s' & recovery '%s'",
            check_spec.ent.name, check_spec.reason, check_spec.rec))
      end
      remote.call(API, "focus_inspector", p.index, nil)
      p.selected = prev_sel
    end

    -- Snapshot pre-recovery production & fuel (chamber waits 30 ticks to prove 0 coal burned while tripped)
    rigs.coal_j_at_trip = total_coal_joules(rigs.cc_over)
    rigs.prod_at_trip = {
      hp_a = rigs.rig_a.hp.products_finished,
      hp_b = rigs.rig_b.hp.products_finished,
      dist = rigs.dist_over.products_finished,
      ind  = rigs.ind_over.products_finished,
      hep  = rigs.hep_tgt.products_finished
    }
    rigs.restore_start_tick = tick

    -- Restore Twin Heat Pumps A & B, Distillation Reflux, Induction & Particle Target Cooling, and RF Cavity 2 Power
    restore_heat_pump_hot_outlet(surface, rigs.rig_a)
    restore_heat_pump_hot_outlet(surface, rigs.rig_b)

    rigs.overtemp_distill = false
    rigs.dist_heater.temperature = 380.0
    rigs.dist_hp.temperature = 380.0
    place(surface, { name = "pipe", position = { -250.5, 152.5 } })
    local cond = place(surface, { name = "er-reflux-condenser", position = { -250.5, 154.5 }, direction = N })
    cond.set_recipe("er-condense-reflux-cryo")
    local loil = place(surface, { name = "infinity-pipe", position = { -250.5, 156.5 } })
    loil.set_infinity_pipe_filter({ name = "light-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
    local ccool = place(surface, { name = "infinity-pipe", position = { -252.5, 154.5 } })
    ccool.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -40, mode = "at-least" })
    local cdrain = place(surface, { name = "infinity-pipe", position = { -248.5, 154.5 } })
    cdrain.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
    rigs.dist_cond = cond

    rigs.ind_over.insert({ name = "iron-ore", count = 50 })
    rigs.hep_tgt.insert({ name = "iron-plate", count = 100 })
    rigs.hep_tgt.insert({ name = "coal", count = 50 })
    rigs.ind_fan = place(surface, { name = "er-electric-fan", position = { -234.0, 137.0 }, direction = N })
    rigs.hep_fan = place(surface, { name = "er-electric-fan", position = { -223.0, 154.0 }, direction = S })

    rigs.brownout_active = false
    rigs.brown_eei.power_production = 2e7 / 60
    rigs.brown_eei.energy = 5e7
    return false
  end

  -- Tick 1170: Verify 0 coal burned while er-combustion-chamber sat paused in TRIPPED, then reconnect heat export!
  if tick == 1170 then
    local coal_after_pause = total_coal_joules(rigs.cc_over)
    assert_true(math.abs(coal_after_pause - rigs.coal_j_at_trip) < 1.0,
      "Phase 3B Zero Fuel Waste: tripped er-combustion-chamber consumed 0 J coal while safely paused")

    rigs.cc_sink.temperature = 150.0
    rigs.cc_pipe = place(surface, { name = "er-heat-pipe", position = { -248.5, 134.5 } })
    rigs.cc_pipe.temperature = 150.0
    return false
  end

  -- --------------------------------------------------------------------------
  -- PHASE 4A (Tick 1530, +6.0s into recovery): RECOVERING Hysteresis Decay & Progress/ETA
  -- --------------------------------------------------------------------------
  if tick == 1530 then
    remote.call(API, "sync_control_elements")
    local pa = remote.call(API, "get_protection_state", rigs.rig_a.hp.unit_number)
    local pb = remote.call(API, "get_protection_state", rigs.rig_b.hp.unit_number)
    local pc = remote.call(API, "get_protection_state", rigs.cc_over.unit_number)
    local pd = remote.call(API, "get_protection_state", rigs.dist_over.unit_number)
    local pi = remote.call(API, "get_protection_state", rigs.ind_over.unit_number)
    local pcav = remote.call(API, "get_protection_state", rigs.hep_cav2.unit_number)
    local ptgt = remote.call(API, "get_protection_state", rigs.hep_tgt.unit_number)
    local sig_s = read_pole_signal(rigs.pole_a, "signal-S")

    assert_true(pa and pa.state == "recovering" and pa.tripped == true
      and pa.recovery_pct > 15.0 and pa.recovery_pct < 95.0 and pa.eta_sec > 0.5,
      string.format("Phase 4A RECOVERING: Rig A decaying smoothly across hysteresis band (pct=%.1f%%, eta=%.1fs)",
        pa and pa.recovery_pct or -1, pa and pa.eta_sec or -1))
    assert_true(pb and pb.state == "recovering" and math.abs(pa.u - pb.u) < 1e-9,
      "Phase 4A Twin Determinism: Rig A & Rig B decay identically during RECOVERING")
    assert_true(pc and pc.state == "recovering"
      and pd and pd.state == "recovering"
      and pi and pi.state == "recovering"
      and pcav and pcav.state == "recovering"
      and ptgt and ptgt.state == "recovering",
      string.format("Phase 4A All Domains Recovering: cc=%s, dist=%s, ind=%s, cav=%s, tgt=%s",
        tostring(pc and pc.state), tostring(pd and pd.state), tostring(pi and pi.state),
        tostring(pcav and pcav.state), tostring(ptgt and ptgt.state)))
    assert_true(sig_s > 25 and sig_s < 95,
      string.format("Phase 4A Telemetry: signal-S=%d tracks live recovery stress decay", sig_s))

    local p = game.players[1]
    if p and p.valid then
      local prev_sel = p.selected
      local frame = inspect_protection(p, rigs.rig_a.hp, "heat-pump-saturated", assert_true)
      local caps = table.concat(collect_gui_strings(frame), " | ")
      assert_true(frame ~= nil and (caps:find("badge-recovering", 1, true) ~= nil or caps:find("Recovering", 1, true) ~= nil),
        "Phase 4A Left Panel: displays live RECOVERING progress % and ~ETA countdown")
      remote.call(API, "focus_inspector", p.index, nil)
      p.selected = prev_sel
    end

    -- Exercise full C++ save serialization while storage.er.protection.states holds mid-recovery records
    if (script.test_arg or "") == "protection" then
      game.auto_save("er_protection_mid_recovery")
    end
    return false
  end

  -- --------------------------------------------------------------------------
  -- PHASE 4B (Tick 2142, +16.2s after restore): Automatic Hysteresis Release & Production Recovery
  -- --------------------------------------------------------------------------
  if tick == 2142 then
    remote.call(API, "force_sync")
    remote.call(API, "sync_control_elements")

    local pa = remote.call(API, "get_protection_state", rigs.rig_a.hp.unit_number)
    local pb = remote.call(API, "get_protection_state", rigs.rig_b.hp.unit_number)
    local pc = remote.call(API, "get_protection_state", rigs.cc_over.unit_number)
    local pd = remote.call(API, "get_protection_state", rigs.dist_over.unit_number)
    local pi = remote.call(API, "get_protection_state", rigs.ind_over.unit_number)
    local pcav = remote.call(API, "get_protection_state", rigs.hep_cav2.unit_number)
    local ptgt = remote.call(API, "get_protection_state", rigs.hep_tgt.unit_number)
    local sig_s = read_pole_signal(rigs.pole_a, "signal-S")

    for _, spec in ipairs({
      { name = "er-heat-pump A",        st = pa,   ent = rigs.rig_a.hp },
      { name = "er-heat-pump B",        st = pb,   ent = rigs.rig_b.hp },
      { name = "er-combustion-chamber", st = pc,   ent = rigs.cc_over },
      { name = "er-distillation-stage", st = pd,   ent = rigs.dist_over },
      { name = "er-induction-heater",   st = pi,   ent = rigs.ind_over },
      { name = "er-accelerator-cavity", st = pcav, ent = rigs.hep_cav2 },
      { name = "er-particle-target",    st = ptgt, ent = rigs.hep_tgt }
    }) do
      assert_true(spec.st and (not spec.st.tripped) and spec.st.state == "nominal"
        and (spec.st.last_resume_tick or 0) > rigs.restore_start_tick
        and (not spec.ent.disabled_by_script) and spec.ent.health == spec.ent.max_health,
        string.format("Phase 4B Auto-Resume (%s): cleared latch to NOMINAL at tick=%s (0 HP lost)",
          spec.name, tostring(spec.st and spec.st.last_resume_tick)))
    end

    assert_true(pa.last_resume_tick == pb.last_resume_tick and math.abs(pa.u - pb.u) < 1e-9,
      string.format("Phase 4B Twin Determinism: Rig A & Rig B auto-resumed on identical tick=%s",
        tostring(pa.last_resume_tick)))

    assert_true(sig_s <= 5 and rigs.gauge_a.graphics_variation <= 2,
      string.format("Phase 4B Telemetry Cleared: signal-S=%d and analog gauge variation=%d",
        sig_s, rigs.gauge_a.graphics_variation))

    -- Verify measurable post-recovery craft output across every production rig
    local d_hpa  = rigs.rig_a.hp.products_finished - rigs.prod_at_trip.hp_a
    local d_hpb  = rigs.rig_b.hp.products_finished - rigs.prod_at_trip.hp_b
    local d_dist = rigs.dist_over.products_finished - rigs.prod_at_trip.dist
    local d_ind  = rigs.ind_over.products_finished - rigs.prod_at_trip.ind
    local d_hep  = rigs.hep_tgt.products_finished - rigs.prod_at_trip.hep
    local coal_resumed = rigs.coal_j_at_trip - total_coal_joules(rigs.cc_over)

    assert_true(d_hpa >= 1 and d_hpb >= 1 and d_dist >= 1 and d_ind >= 1 and d_hep >= 1 and coal_resumed > 0,
      string.format("Phase 4B Post-Recovery Output: hpA=+%d, hpB=+%d, distill=+%d, induction=+%d, hep_target=+%d, chamber_burn=%.1f kJ",
        d_hpa, d_hpb, d_dist, d_ind, d_hep, coal_resumed / 1e3))

    if tlog then
      local accum_ticks = (pa.last_trip_tick or 0) - rigs.breach_start_tick
      local recov_ticks = (pa.last_resume_tick or 0) - rigs.restore_start_tick
      tlog(string.format(
        "ISSUE #35 TELEMETRY: accum_ticks=%d (%.1fs), recovery_ticks=%d (%.1fs), post_resume_crafts={hp=%d/%d, distill=%d, ind=%d, hep=%d}",
        accum_ticks, accum_ticks / 60.0, recov_ticks, recov_ticks / 60.0,
        d_hpa, d_hpb, d_dist, d_ind, d_hep
      ))
    end
    return true
  end

  return false
end

return M
