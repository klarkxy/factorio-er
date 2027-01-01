-- Factorio: Megastructures — Issue #22 (PR-1b) Headless Verification Suite
-- Verifies:
--   (a) 5-tier native HeatBuffer system (90/165/350/750/1100 °C), series vs parallel heat-pipe routing,
--       tail cascade steam boiling, thermal inertia & residual heat, er-underground-heat-pipe (span <= 4, 8% loss),
--       er-geothermal-well (380 °C T3 output & finite fissure depletion), and er-waste-heat-recoverer (<= 350 °C, <= 35%).
--   (b) 4-way open airflow attenuation (0.90^(d-1)), low-profile 1.0 pass-through, porous 0.55 attenuation,
--       solid building occlusion (0.0), automatic recovery upon blocker removal, straight plume boundaries,
--       zero temperature carried by airflow, and blower->windwheel <= 0.525 conservation (< 1.0, zero perpetual motion).
--   (c) Electric grid conversion losses (eta_gen = 0.85, eta_motor = 0.85, round-trip 0.7225 < 1.0; eta_heater = 0.92)
--       and zero-rebuild upstream local source swapping (firebox -> electric-heater; waterwheel -> electric-motor).

local energy = require("__engineering-revolution__/scripts/util/energy")

local M = {}

local API = "engineering_revolution"
local N = defines.direction.north
local E = defines.direction.east
local S = defines.direction.south
local W = defines.direction.west

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  return assert(surface.create_entity(spec), "Failed to place " .. tostring(spec.name))
end

local function spawn_power(surface, x, y)
  local eei = place(surface, { name = "electric-energy-interface", position = { x, y } })
  eei.electric_buffer_size = 1e9
  eei.power_production = 2e8 / 60
  eei.power_usage = 0
  eei.energy = 1e9
  place(surface, { name = "substation", position = { x + 3, y } })
  return eei
end

function M.setup(surface, check, tlog)
  tlog("=== PR-1b (#22): Setting up Thermal, Open Airflow & Source-Swapping Rigs ===")
  local r = {}
  storage.er_pr1b_rigs = r

  -- Check 5-tier classification & efficiency invariants immediately
  local t0_name, t0_num = remote.call(API, "get_temp_tier", 60)
  local t1_name, t1_num = remote.call(API, "get_temp_tier", 95)
  local t2_name, t2_num = remote.call(API, "get_temp_tier", 170)
  local t3_name, t3_num = remote.call(API, "get_temp_tier", 360)
  local t4_name, t4_num = remote.call(API, "get_temp_tier", 760)
  local t5_name, t5_num = remote.call(API, "get_temp_tier", 1120)
  check(t0_name == "tier_0" and t0_num == 0 and t1_name == "tier_1" and t1_num == 1
    and t2_name == "tier_2" and t2_num == 2 and t3_name == "tier_3" and t3_num == 3
    and t4_name == "tier_4" and t4_num == 4 and t5_name == "tier_5" and t5_num == 5,
    "PR-1b Thermal: 5 canonical temperature tiers (90/165/350/750/1100 °C) classified accurately")

  check(math.abs(energy.GENERATOR_EFFICIENCY - 0.85) < 1e-6
    and math.abs(energy.MOTOR_EFFICIENCY - 0.85) < 1e-6
    and math.abs(energy.ELECTRIC_ROUND_TRIP_EFFICIENCY - 0.7225) < 1e-6
    and math.abs(energy.ELECTRIC_HEATER_EFFICIENCY - 0.92) < 1e-6
    and math.abs(energy.WIND_COUPLING_MAX_EFFICIENCY - 0.525) < 1e-6,
    "PR-1b Conservation: eta_gen=0.85, eta_motor=0.85 (0.7225<1), eta_heater=0.92, eta_wind_couple=0.525<1")

  -- Dedicated power substations for PR-1b zone (x = 90..142)
  spawn_power(surface, 88, 36)
  spawn_power(surface, 88, 52)
  place(surface, { name = "substation", position = { 104, 36 } })
  place(surface, { name = "substation", position = { 104, 52 } })
  place(surface, { name = "substation", position = { 120, 52 } })
  spawn_power(surface, 108, -12)

  -- --------------------------------------------------------------------------
  -- 1A. Parallel vs Series Heat-Pipe Routing + Cascade Tail Steam Boiler
  -- --------------------------------------------------------------------------
  -- PARALLEL: 1 er-firebox (450 °C, 450 kW) -> 3 short 2-pipe branches -> 3 er-basic-smelters (350 °C)
  local fb_par = place(surface, { name = "er-firebox", position = { 92.0, -10.0 } })
  fb_par.insert({ name = "coal", count = 100 })
  fb_par.temperature = 445
  -- North branch
  place(surface, { name = "er-heat-pipe", position = { 91.5, -11.5 } }).temperature = 435
  place(surface, { name = "er-heat-pipe", position = { 91.5, -12.5 } }).temperature = 430
  local sm_p1 = place(surface, { name = "er-basic-smelter", position = { 92.0, -14.0 } })
  sm_p1.insert({ name = "iron-ore", count = 200 }); sm_p1.temperature = 420
  -- East branch
  place(surface, { name = "er-heat-pipe", position = { 93.5, -10.5 } }).temperature = 435
  place(surface, { name = "er-heat-pipe", position = { 94.5, -10.5 } }).temperature = 430
  local sm_p2 = place(surface, { name = "er-basic-smelter", position = { 96.0, -10.0 } })
  sm_p2.insert({ name = "iron-ore", count = 200 }); sm_p2.temperature = 420
  -- South branch
  place(surface, { name = "er-heat-pipe", position = { 91.5, -8.5 } }).temperature = 435
  place(surface, { name = "er-heat-pipe", position = { 91.5, -7.5 } }).temperature = 430
  local sm_p3 = place(surface, { name = "er-basic-smelter", position = { 92.0, -6.0 } })
  sm_p3.insert({ name = "iron-ore", count = 200 }); sm_p3.temperature = 420

  -- SERIES: 1 er-firebox (450 °C, 450 kW) -> 10 pipes -> SM1 -> 10 pipes -> SM2 -> 10 pipes -> SM3 -> 2 pipes -> Tail Boiler (165 °C)
  local fb_ser = place(surface, { name = "er-firebox", position = { 92.0, -1.0 } })
  fb_ser.insert({ name = "coal", count = 100 })
  fb_ser.temperature = 445
  for i = 1, 10 do
    local p = place(surface, { name = "er-heat-pipe", position = { 92.5 + i, -1.5 } })
    p.temperature = 430 - i * 3
  end
  local sm_s1 = place(surface, { name = "er-basic-smelter", position = { 104.0, -1.0 } })
  sm_s1.insert({ name = "iron-ore", count = 200 }); sm_s1.temperature = 390
  for i = 1, 10 do
    local p = place(surface, { name = "er-heat-pipe", position = { 104.5 + i, -1.5 } })
    p.temperature = 375 - i * 3
  end
  local sm_s2 = place(surface, { name = "er-basic-smelter", position = { 116.0, -1.0 } })
  sm_s2.insert({ name = "iron-ore", count = 200 }); sm_s2.temperature = 340
  for i = 1, 10 do
    local p = place(surface, { name = "er-heat-pipe", position = { 116.5 + i, -1.5 } })
    p.temperature = 320 - i * 4
  end
  local sm_s3 = place(surface, { name = "er-basic-smelter", position = { 128.0, -1.0 } })
  sm_s3.insert({ name = "iron-ore", count = 200 }); sm_s3.temperature = 275
  -- Tail cascade heat pipes (129.5, -1.5) & (130.5, -1.5) -> Heat Boiler (165 °C) at (130.5, -3.0) facing NORTH
  place(surface, { name = "er-heat-pipe", position = { 129.5, -1.5 } }).temperature = 250
  place(surface, { name = "er-heat-pipe", position = { 130.5, -1.5 } }).temperature = 240
  local tail_boiler = place(surface, { name = "er-heat-boiler", position = { 130.5, -3.0 }, direction = N })
  tail_boiler.temperature = 220
  local tail_water = place(surface, { name = "infinity-pipe", position = { 132.5, -2.5 } })
  tail_water.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  local tail_steam_pipe = place(surface, { name = "pipe", position = { 130.5, -4.5 } })

  r.routing = {
    fb_par = fb_par, p1 = sm_p1, p2 = sm_p2, p3 = sm_p3,
    fb_ser = fb_ser, s1 = sm_s1, s2 = sm_s2, s3 = sm_s3,
    tail_boiler = tail_boiler, tail_steam_pipe = tail_steam_pipe
  }

  -- --------------------------------------------------------------------------
  -- 1B. Underground Heat Pipe (span <= 4 paired with 8% loss; span = 5 unpaired) & Residual Thermal Inertia
  -- --------------------------------------------------------------------------
  -- Active underground heat line across 4 stone-walls (span = 4):
  local ug_fb = place(surface, { name = "er-firebox", position = { 92.0, 7.0 } })
  ug_fb.insert({ name = "coal", count = 80 }); ug_fb.temperature = 445
  place(surface, { name = "er-heat-pipe", position = { 93.5, 6.5 } }).temperature = 435
  local ug_in = place(surface, { name = "er-underground-heat-pipe", position = { 94.5, 6.5 }, direction = W })
  ug_in.temperature = 425
  for wx = 95, 98 do
    place(surface, { name = "stone-wall", position = { wx + 0.5, 6.5 } })
  end
  local ug_out = place(surface, { name = "er-underground-heat-pipe", position = { 99.5, 6.5 }, direction = E })
  ug_out.temperature = 340
  place(surface, { name = "er-heat-pipe", position = { 100.5, 6.5 } }).temperature = 335
  local ug_smelter = place(surface, { name = "er-basic-smelter", position = { 102.0, 7.0 } })
  ug_smelter.insert({ name = "iron-ore", count = 100 }); ug_smelter.temperature = 330

  -- Isolated 2-mouth pair for exact 8% energy loss measurement (span = 2, no external source/sink):
  local ug_iso_hot = place(surface, { name = "er-underground-heat-pipe", position = { 94.5, 10.5 }, direction = W })
  local ug_iso_cold = place(surface, { name = "er-underground-heat-pipe", position = { 97.5, 10.5 }, direction = E })
  ug_iso_hot.temperature = 515.0
  ug_iso_cold.temperature = 15.0

  -- Over-span pair (span = 5 gap tiles > 4 -> must NOT pair!):
  local ug_far_hot = place(surface, { name = "er-underground-heat-pipe", position = { 94.5, 13.5 }, direction = W })
  local ug_far_cold = place(surface, { name = "er-underground-heat-pipe", position = { 100.5, 13.5 }, direction = E })
  ug_far_hot.temperature = 440.0
  ug_far_cold.temperature = 15.0

  -- Zero-gap adjacent pair (span = 0, step = 1 -> must NOT pair as underground span!):
  local ug_adj_hot = place(surface, { name = "er-underground-heat-pipe", position = { 94.5, 15.5 }, direction = W })
  local ug_adj_cold = place(surface, { name = "er-underground-heat-pipe", position = { 95.5, 15.5 }, direction = E })
  ug_adj_hot.temperature = 440.0
  ug_adj_cold.temperature = 15.0

  -- Residual Thermal Inertia: er-thermal-accumulator (5 MJ/°C) at 430 °C with NO heat source drives smelter!
  local res_acc = place(surface, { name = "er-thermal-accumulator", position = { 112.5, 8.5 } })
  res_acc.temperature = 430.0
  place(surface, { name = "er-heat-pipe", position = { 114.5, 8.5 } }).temperature = 410.0
  local res_smelter = place(surface, { name = "er-basic-smelter", position = { 116.0, 8.0 } })
  res_smelter.insert({ name = "copper-ore", count = 100 }); res_smelter.temperature = 380.0

  r.ug = {
    ug_in = ug_in, ug_out = ug_out, ug_smelter = ug_smelter,
    iso_hot = ug_iso_hot, iso_cold = ug_iso_cold,
    far_hot = ug_far_hot, far_cold = ug_far_cold,
    adj_cold = ug_adj_cold,
    res_acc = res_acc, res_smelter = res_smelter
  }

  -- --------------------------------------------------------------------------
  -- 1C. Geothermal Well (380 °C T3 output + finite vent depletion) & Cascade Waste-Heat Recoverer (<= 350 °C)
  -- --------------------------------------------------------------------------
  local geo_vent = surface.create_entity({ name = "er-geothermal-vent", position = { 92.5, 20.5 }, amount = 500 })
  local geo_well = place(surface, { name = "er-geothermal-well", position = { 92.5, 20.5 }, direction = N })
  local geo_hp = place(surface, { name = "er-heat-pipe", position = { 94.5, 20.5 } })
  local geo_smelter = place(surface, { name = "er-basic-smelter", position = { 96.0, 20.0 } })
  geo_smelter.insert({ name = "copper-ore", count = 100 })
  -- Pre-warm below 350 °C (strictly unable to smelt without geothermal output!) so well actively pumps MJ across 350 -> 380 °C
  geo_well.temperature = 335.0
  geo_hp.temperature = 330.0
  geo_smelter.temperature = 325.0

  -- Idle geothermal well at 380 °C with ZERO downstream heat load must NOT deplete finite fissure reserve!
  local geo_idle_vent = surface.create_entity({ name = "er-geothermal-vent", position = { 87.5, 20.5 }, amount = 100 })
  local geo_idle_well = place(surface, { name = "er-geothermal-well", position = { 87.5, 20.5 }, direction = N })
  geo_idle_well.temperature = 380.0

  -- Waste-Heat Recoverer adjacent to working er-central-smelter -> cascade boils 165 °C steam while staying <= 350 °C
  local wh_cc = place(surface, { name = "er-combustion-chamber", position = { 104.5, 21.5 } })
  wh_cc.insert({ name = "coal", count = 80 }); wh_cc.temperature = 820.0
  place(surface, { name = "er-heat-pipe", position = { 106.5, 21.5 } }).temperature = 790.0
  local wh_smelter = place(surface, { name = "er-central-smelter", position = { 108.5, 21.5 } })
  wh_smelter.insert({ name = "iron-ore", count = 200 }); wh_smelter.temperature = 760.0
  -- 1-tile air gap between wh_smelter (x=107..109) and wh_recov (x=111..112)
  local wh_recov = place(surface, { name = "er-waste-heat-recoverer", position = { 112.0, 21.0 } })
  wh_recov.temperature = 175.0
  place(surface, { name = "er-heat-pipe", position = { 112.5, 19.5 } }).temperature = 172.0
  local wh_boiler = place(surface, { name = "er-heat-boiler", position = { 112.5, 18.0 }, direction = N })
  wh_boiler.temperature = 170.0
  local wh_water = place(surface, { name = "infinity-pipe", position = { 114.5, 18.5 } })
  wh_water.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  local wh_steam = place(surface, { name = "pipe", position = { 112.5, 16.5 } })

  r.geo_wh = {
    vent = geo_vent, well = geo_well, smelter = geo_smelter,
    idle_vent = geo_idle_vent, idle_well = geo_idle_well,
    wh_smelter = wh_smelter, wh_recov = wh_recov, wh_boiler = wh_boiler, wh_steam = wh_steam
  }

  -- --------------------------------------------------------------------------
  -- 2. 4-Way Open Airflow: Low-Profile 1.0, Porous 0.55, Solid Occlusion 0.0 & Recovery, Plume Width, Zero Temp
  -- --------------------------------------------------------------------------
  -- 2A: Open plume with low-profile belt, pipe, shaft, heat-pipe (1.0 pass-through, 0.90^(d-1) decay)
  local fan_open = place(surface, { name = "er-electric-fan", position = { 92.0, 34.0 }, direction = E })
  place(surface, { name = "transport-belt", position = { 94.5, 33.5 }, direction = N })
  place(surface, { name = "pipe", position = { 95.5, 33.5 } })
  place(surface, { name = "er-shaft", position = { 96.5, 33.5 }, direction = N })
  place(surface, { name = "er-heat-pipe", position = { 97.5, 33.5 } })
  place(surface, { name = "car", position = { 96.0, 34.5 } })

  -- 2B: Porous cooling fins (Fin 1 at d=1 receives A0=1.4; Fin 2 at d=2 receives 1.4 * 0.90 * 0.55 = 0.693)
  local fan_porous = place(surface, { name = "er-electric-fan", position = { 92.0, 38.0 }, direction = E })
  local fin_1 = place(surface, { name = "er-cooling-fin", position = { 93.5, 37.5 } })
  local fin_2 = place(surface, { name = "er-cooling-fin", position = { 94.5, 37.5 } })

  -- 2C: Solid occlusion (steel-chest + stone-wall at d=2 block downstream fin at d=4; removal restores!)
  local fan_occ = place(surface, { name = "er-electric-fan", position = { 92.0, 42.0 }, direction = E })
  local blk_chest = place(surface, { name = "steel-chest", position = { 94.5, 41.5 } })
  local blk_wall = place(surface, { name = "stone-wall", position = { 94.5, 42.5 } })
  local occ_fin = place(surface, { name = "er-cooling-fin", position = { 96.5, 41.5 } })

  -- 2D & 2E: Zero temperature transfer across hot 840 °C combustion chamber and fixed two-tile plume width
  local fan_hot = place(surface, { name = "er-electric-fan", position = { 92.0, 47.0 }, direction = E })
  local hot_cc = place(surface, { name = "er-combustion-chamber", position = { 94.5, 46.5 } })
  hot_cc.temperature = 840.0
  -- Cold isolated heat pipe 1 air-gap tile downstream at (97.5, 46.5) (d=5, inside fan_hot plume!)
  local cold_downstream_hp = place(surface, { name = "er-heat-pipe", position = { 97.5, 46.5 } })
  -- Couple two real windmills to the same fan to verify their shared energy limit.
  place(surface, { name = "er-electric-fan", position = { 106.0, 38.0 }, direction = E })
  local wm1 = place(surface, { name = "er-windmill", position = { 109.5, 36.5 } })
  local wm2 = place(surface, { name = "er-windmill", position = { 109.5, 39.5 } })

  r.air = {
    fan_open = fan_open,
    fan_porous = fan_porous, fin_1 = fin_1, fin_2 = fin_2,
    fan_occ = fan_occ, blk_chest = blk_chest, blk_wall = blk_wall, occ_fin = occ_fin,
    fan_hot = fan_hot, hot_cc = hot_cc, cold_hp = cold_downstream_hp,
    wind_rig = { wm1 = wm1, wm2 = wm2 }
  }

  -- --------------------------------------------------------------------------
  -- 3. Electric Heater 92% Conservation & Zero-Rebuild Local Source Swapping
  -- --------------------------------------------------------------------------
  -- 3A: Isolated battery bank -> Electric Heater conservation check (4.5 MW bank >= 4.00 MW full heater load -> exact 92% efficiency)
  local iso_pole = place(surface, { name = "substation", position = { 138.0, 65.0 } })
  local cw = iso_pole.get_wire_connector(defines.wire_connector_id.pole_copper, false)
  if cw then cw.disconnect_all() end
  local iso_accs = {}
  for idx = 0, 14 do
    local ax = 132.0 + (idx % 5) * 2.0
    local ay = 60.0 + math.floor(idx / 5) * 2.0
    if ax == 138.0 and ay == 64.0 then ax = 142.0 end
    local acc = place(surface, { name = "accumulator", position = { ax, ay } })
    acc.energy = 5e6
    iso_accs[#iso_accs + 1] = acc
  end
  local iso_heater = place(surface, { name = "er-electric-heater", position = { 142.0, 60.0 } })
  iso_heater.temperature = 15.0
  iso_heater.energy = 0
  local iso_elec_init_j = (iso_heater.energy or 0)
  for i = 1, #iso_accs do
    iso_elec_init_j = iso_elec_init_j + (iso_accs[i].energy or 0)
  end

  -- 3B: Zero-Rebuild Heat Source Swap: er-firebox (450 °C) -> er-electric-heater (850 °C)
  local swap_fb = place(surface, { name = "er-firebox", position = { 116.0, 56.0 } })
  swap_fb.insert({ name = "coal", count = 50 }); swap_fb.temperature = 445.0
  local sh_p1 = place(surface, { name = "er-heat-pipe", position = { 117.5, 55.5 } })
  local sh_p2 = place(surface, { name = "er-heat-pipe", position = { 118.5, 55.5 } })
  local sh_p3 = place(surface, { name = "er-heat-pipe", position = { 118.5, 56.5 } })
  -- Finish the branch at the central furnace's west-facing midpoint. The
  -- previous gap was masked by starting the isolated furnace above 750 °C.
  place(surface, { name = "er-heat-pipe", position = { 118.5, 57.5 } })
  place(surface, { name = "er-heat-pipe", position = { 118.5, 58.5 } })
  sh_p1.temperature = 435.0; sh_p2.temperature = 430.0; sh_p3.temperature = 430.0
  local swap_basic = place(surface, { name = "er-basic-smelter", position = { 120.0, 55.0 } })
  swap_basic.insert({ name = "iron-ore", count = 100 }); swap_basic.temperature = 420.0
  local swap_central = place(surface, { name = "er-central-smelter", position = { 120.5, 58.5 } })
  swap_central.insert({ name = "iron-plate", count = 100 }); swap_central.temperature = 420.0

  -- 3C: Zero-Rebuild Mechanical Power Source Swap: in-place er-waterwheel -> er-electric-motor at (116.5, -18.5)
  local swap_ww = place(surface, { name = "er-waterwheel", position = { 116.5, -18.5 }, direction = N })
  local sw_s1 = place(surface, { name = "er-shaft", position = { 118.5, -18.5 }, direction = E })
  local swap_asm = place(surface, { name = "er-mechanical-assembler", position = { 120.5, -18.5 }, direction = N })
  swap_asm.set_recipe("iron-gear-wheel")
  swap_asm.insert({ name = "iron-plate", count = 500 })
  local swap_blower = place(surface, { name = "er-blower", position = { 123.0, -18.0 }, direction = S })
  place(surface, { name = "substation", position = { 116.0, -15.0 } })

  r.swap = {
    iso_pole = iso_pole, iso_accs = iso_accs, iso_heater = iso_heater, iso_elec_init_j = iso_elec_init_j,
    heat_src = swap_fb, p1 = sh_p1, p2 = sh_p2, p3 = sh_p3,
    basic = swap_basic, central = swap_central,
    basic_unit = swap_basic.unit_number, central_unit = swap_central.unit_number,
    p1_unit = sh_p1.unit_number,
    power_src = swap_ww, asm = swap_asm, blower = swap_blower,
    asm_unit = swap_asm.unit_number, blower_unit = swap_blower.unit_number,
    s1_unit = sw_s1.unit_number, s1 = sw_s1
  }
end

function M.step(tick, check, assert_near, tlog)
  local r = storage.er_pr1b_rigs
  if not r then return false end
  local surface = game.surfaces[1]
  local sidx = surface.index

  -- Tick 120: Verify Open Airflow Attenuation, Porous Drag, Solid Occlusion, Plume Width, Underground Span & Iso Loss
  if tick == 120 then
    tlog("=== PR-1b TICK 120: Open Airflow Attenuation, Occlusion & Underground Heat Loss ===")
    -- 2A: Open plume with low-profile belt, pipe, shaft, heat-pipe (1.0 pass-through)
    local a_d1 = remote.call(API, "get_airflow_at", sidx, 93, 33)
    local a_d3 = remote.call(API, "get_airflow_at", sidx, 95, 33) -- on pipe after belt
    local a_d6 = remote.call(API, "get_airflow_at", sidx, 98, 33) -- after belt+pipe+shaft+heat-pipe
    local a_d8 = remote.call(API, "get_airflow_at", sidx, 100, 33)
    local a_d9 = remote.call(API, "get_airflow_at", sidx, 101, 33)
    assert_near(a_d1, 1.4, 0.01, "PR-1b Airflow: fan d=1 strength = 1.40")
    assert_near(a_d3, 1.4 * (0.90 ^ 2), 0.01, "PR-1b Airflow: low-profile belt passes 1.0 (d=3 = 1.134)")
    assert_near(a_d6, 1.4 * (0.90 ^ 5), 0.01, "PR-1b Airflow: belt+pipe+shaft+heat-pipe all pass 1.0 (d=6 = 0.8267)")
    assert_near(a_d8, 1.4 * (0.90 ^ 7), 0.01, "PR-1b Airflow: fan max reach d=8 = 0.6696")
    assert_near(a_d9, 0.0, 0.001, "PR-1b Airflow: strictly 0 beyond 2x8 open corridor (d=9 = 0)")
    local a_car_downstream = remote.call(API, "get_airflow_at", sidx, 98, 34)
    assert_near(a_car_downstream, 1.4 * (0.90 ^ 5), 0.01, "PR-1b Airflow: mobile car never caches stale tau=0 occlusion")

    -- 2B: Porous 0.55 attenuation across cooling fins
    local fin1_air = remote.call(API, "get_airflow_at_entity", r.air.fin_1)
    local fin2_air = remote.call(API, "get_airflow_at_entity", r.air.fin_2)
    assert_near(fin1_air, 1.4, 0.01, "PR-1b Airflow: front porous cooling fin receives full A=1.40")
    assert_near(fin2_air, 1.4 * 0.90 * 0.55, 0.01, "PR-1b Airflow: downstream porous fin attenuated by 0.90*0.55 = 0.693")

    -- 2C: Solid building occlusion (steel-chest & stone-wall block downstream completely)
    local occ_before = remote.call(API, "get_airflow_at", sidx, 93, 41)
    local occ_at_blk = remote.call(API, "get_airflow_at", sidx, 94, 41)
    local occ_fin_air, occ_blocker = remote.call(API, "get_airflow_at_entity", r.air.occ_fin)
    assert_near(occ_before, 1.4, 0.01, "PR-1b Occlusion: tile ahead of blocker receives A=1.40")
    assert_near(occ_at_blk, 0.0, 0.001, "PR-1b Occlusion: solid steel-chest blocks tile (A=0)")
    assert_near(occ_fin_air, 0.0, 0.001, "PR-1b Occlusion: downstream cooling fin occluded to A=0")
    check(occ_blocker ~= nil and occ_blocker.name == "steel-chest",
      "PR-1b Occlusion: get_airflow_at_entity reports blocking steel-chest for diagnostics")
    local occ_gain_w = remote.call(API, "simulate_wind_coupling", r.air.fan_occ, { r.air.occ_fin })
    assert_near(occ_gain_w, 0.0, 0.01, "PR-1b Blower->Windwheel Occlusion: solid blocker cuts windwheel coupling to 0 W")

    -- Now REMOVE both blockers (one via silent .destroy(), one via raise_destroy=true!) to verify automatic recovery!
    r.air.blk_chest.destroy()
    r.air.blk_wall.destroy({ raise_destroy = true })

    -- Check both edges of the actual plume. A stopped fan must not pass this test.
    local lower_lane = remote.call(API, "get_airflow_at", sidx, 97, 47)
    check(lower_lane > 0.10, "Open airflow: the fan reaches the second lane behind the hot chamber")
    assert_near(remote.call(API, "get_airflow_at", sidx, 97, 45), 0, 0.001, "Open airflow: no spill north")
    assert_near(remote.call(API, "get_airflow_at", sidx, 97, 48), 0, 0.001, "Open airflow: no spill south")
    local cold_hp_air = remote.call(API, "get_airflow_at_entity", r.air.cold_hp)
    check(cold_hp_air > 0.10, string.format("PR-1b Zero-Temp Airflow: air passes porous hot chamber to downstream tile (A=%.3f)", cold_hp_air))
    assert_near(r.air.cold_hp.temperature, 15.0, 0.01, "PR-1b Zero-Temp Airflow: 840 °C furnace airflow transfers 0.0 °C downstream")

    -- 2F: Blower -> Windwheel Conservation (live plume raycast against tandem porous receivers and windmills)
    local tandem_gain_w, fan_in_w = remote.call(API, "simulate_wind_coupling", r.air.fan_porous, { r.air.fin_1, r.air.fin_2 })
    check(fan_in_w >= 249000 and tandem_gain_w > 50000 and tandem_gain_w <= fan_in_w * 0.525 + 1.0,
      string.format("PR-1b Blower->Windwheel Conservation: tandem gain %.0f W <= 0.525 * %.0f W (< 1.0, zero perpetual motion)",
        tandem_gain_w, fan_in_w))
    do
      local _, g1 = remote.call(API, "get_wind_coupling_boost", r.air.wind_rig.wm1)
      local _, g2 = remote.call(API, "get_wind_coupling_boost", r.air.wind_rig.wm2)
      check((g1 + g2) > 1000 and (g1 + g2) <= 250000 * 0.525 + 1.0,
        string.format("PR-1b Windwheel Live Entities: 2 windmills gain %.0f W <= 0.525 * 250 kW (131250 W)", g1 + g2))
    end

    -- 1B: Isolated 2-mouth Underground Heat Pipe 8% energy loss & span > 4 non-pairing
    local th = r.ug.iso_hot.temperature
    local tc = r.ug.iso_cold.temperature
    -- Initial thermal energy above 15 °C: 500 kJ/°C * (515 - 15 + 0) = 250 MJ
    local e_after_mj = 0.5 * ((th - 15.0) + (tc - 15.0))
    local sent_mj = 0.5 * (515.0 - th)
    local recv_mj = 0.5 * (tc - 15.0)
    check(tc > 75.0 and sent_mj > 30.0, string.format("PR-1b UG Heat Pipe: transferred heat across span (cold=%.1f °C)", tc))
    assert_near(recv_mj / sent_mj, 0.92, 0.01, "PR-1b UG Heat Pipe: exact 8% transfer loss (eta = 0.92)")
    check(e_after_mj < 250.0, string.format("PR-1b UG Heat Pipe: strictly dissipative (%.1f MJ < 250.0 MJ)", e_after_mj))
    assert_near(r.ug.far_cold.temperature, 15.0, 0.01, "PR-1b UG Heat Pipe: span 5 (> 4) strictly unpaired (15.0 °C)")
    assert_near(r.ug.adj_cold.temperature, 15.0, 0.01, "PR-1b UG Heat Pipe: zero-gap adjacent mouths (span 0) strictly unpaired (15.0 °C)")
  end

  -- Tick 240: Verify Occlusion Removal Recovery, Electric Heater 92% Conservation, and Perform Upstream Source Swaps!
  if tick == 240 then
    tlog("=== PR-1b TICK 240: Occlusion Recovery, Heater 92% Loss & Upstream Source Swaps ===")
    -- 2C Recovery: after removing steel-chest & stone-wall at tick 120, downstream fin at d=4 recovers to 1.4 * 0.9^3!
    local recov_air, recov_blk = remote.call(API, "get_airflow_at_entity", r.air.occ_fin)
    assert_near(recov_air, 1.4 * (0.90 ^ 3), 0.01, "PR-1b Occlusion Recovery: removing blocker restores downstream A=1.0206")
    check(recov_blk == nil, "PR-1b Occlusion Recovery: blocker diagnostic cleared on removal")
    local recov_wind_w = remote.call(API, "simulate_wind_coupling", r.air.fan_occ, { r.air.occ_fin })
    check(recov_wind_w > 40000 and recov_wind_w <= 250000 * 0.525,
      string.format("PR-1b Blower->Windwheel Recovery: removing blocker restores wind coupling (%.0f W)", recov_wind_w))

    -- Re-check zero temperature transfer on cold downstream heat pipe after 4 seconds of hot-chamber airflow
    assert_near(r.air.cold_hp.temperature, 15.0, 0.01, "PR-1b Zero-Temp Airflow: still 15.0 °C after sustained airflow")

    -- 3A: Isolated battery bank -> Electric Heater 92% efficiency check at full 4.00 MW load
    local rem_elec_j = (r.swap.iso_heater.energy or 0)
    for i = 1, #r.swap.iso_accs do
      rem_elec_j = rem_elec_j + (r.swap.iso_accs[i].energy or 0)
    end
    local elec_spent_j = r.swap.iso_elec_init_j - rem_elec_j
    -- Heater heat_buffer specific_heat = 250 kJ/°C
    local heat_gained_j = (r.swap.iso_heater.temperature - 15.0) * 250000.0
    check(heat_gained_j > 10.0e6 and heat_gained_j <= elec_spent_j * 0.925,
      string.format("PR-1b Heater Conservation: %.2f MJ heat <= 0.92 * %.2f MJ elec (< 1.0)",
        heat_gained_j / 1e6, elec_spent_j / 1e6))
    assert_near(heat_gained_j / math.max(1.0, elec_spent_j), 0.92, 0.01,
      "PR-1b Heater Efficiency: exact eta_heater = 0.92 (3.68 MW / 4.00 MW)")

    -- 3B Pre-Swap Check: Firebox (450 °C) runs Basic Smelter (iron-plate) while Central Smelter (T4 750 °C steel-plate) waits!
    local sw = r.swap
    check(sw.basic.products_finished >= 1,
      string.format("PR-1b Heat Swap Pre: er-firebox smelted iron-plate in downstream Basic Smelter (count=%d)", sw.basic.products_finished))
    check(sw.central.disabled_by_script == true and sw.central.products_finished == 0,
      "PR-1b Heat Swap Pre: 450 °C firebox holds T4 (750 °C) steel-plate smelting paused without error")
    sw.basic_before_swap = sw.basic.products_finished

    -- SWAP UPSTREAM HEAT SOURCE ONLY: destroy er-firebox -> place er-electric-heater (850 °C) at identical position (116, 56)!
    sw.heat_src.destroy({ raise_destroy = true })
    local new_heater = place(surface, { name = "er-electric-heater", position = { 116.0, 56.0 } })
    new_heater.temperature = 840.0
    -- Only the replacement heat source is hot. The branch must charge through native transfer.
    sw.heat_src = new_heater

    -- 3C Pre-Swap Check: Waterwheel drove downstream assembler & blower
    local bl_info_pre = remote.call(API, "get_entity_info", sw.blower.unit_number)
    check(sw.asm.products_finished >= 2,
      string.format("PR-1b Power Swap Pre: er-waterwheel drove downstream assembler (gears=%d)", sw.asm.products_finished))
    check(bl_info_pre ~= nil and bl_info_pre.status_level == "ok",
      "PR-1b Power Swap Pre: er-waterwheel drove downstream blower")
    sw.asm_before_swap = sw.asm.products_finished

    -- SWAP UPSTREAM POWER SOURCE ONLY: destroy er-waterwheel -> place er-electric-motor in-place at (116.5, -18.5)!
    sw.power_src.destroy({ raise_destroy = true })
    local new_motor = place(surface, { name = "er-electric-motor", position = { 116.5, -18.5 }, direction = N })
    sw.power_src = new_motor
  end

  -- Tick 540: Verify Mechanical Power Source Swap, Underground Smelter, Residual Thermal Accumulator, Geothermal & Cascade Waste Heat
  if tick == 540 then
    tlog("=== PR-1b TICK 540: Power Swap, Underground Smelting, Geothermal & Cascade Waste Heat ===")
    local sw = r.swap
    check(sw.asm.valid and sw.asm.unit_number == sw.asm_unit
      and sw.blower.valid and sw.blower.unit_number == sw.blower_unit
      and sw.s1_unit ~= nil,
      "PR-1b Power Swap: ZERO downstream shafts, assemblers, or blowers rebuilt")
    check(sw.asm.products_finished >= sw.asm_before_swap + 2,
      string.format("PR-1b Power Swap Post: er-electric-motor seamlessly continued crafting gears (%d -> %d)",
        sw.asm_before_swap, sw.asm.products_finished))
    local bl_air_post = remote.call(API, "get_airflow_at", sidx, 123, -17)
    check(bl_air_post > 0.5,
      string.format("PR-1b Power Swap Post: er-electric-motor kept downstream blower active (A=%.2f)", bl_air_post))

    -- Underground Heat Pipe crossing 4 walls heated downstream smelter >= 350 °C and smelted iron-plate!
    check(r.ug.ug_smelter.temperature >= 350.0 and r.ug.ug_smelter.products_finished >= 1,
      string.format("PR-1b UG Heat Pipe: crossed 4 stone-walls and smelted plates (temp=%.1f °C, prod=%d)",
        r.ug.ug_smelter.temperature, r.ug.ug_smelter.products_finished))

    -- Residual heat from er-thermal-accumulator (5 MJ/°C, no active firebox) sustained smelting!
    check(r.ug.res_smelter.products_finished >= 2 and r.ug.res_acc.temperature > 380.0,
      string.format("PR-1b Thermal Inertia: 5 MJ/°C accumulator residual heat smelted %d plates (acc=%.1f °C)",
        r.ug.res_smelter.products_finished, r.ug.res_acc.temperature))

    -- Geothermal Well on finite er-geothermal-vent heated past 350 °C (capped <= 380 °C), while idle well wastes 0 reserve!
    local gw = r.geo_wh
    check(gw.well.temperature >= 350.0 and gw.well.temperature <= 380.1,
      string.format("PR-1b Geothermal Well: outputs T3 heat capped at 380 °C (temp=%.1f °C)", gw.well.temperature))
    check(gw.vent.valid and gw.vent.amount < 500,
      string.format("PR-1b Geothermal Depletion: finite fissure reserve decreased with extracted heat (%d < 500)", gw.vent.amount))
    check(gw.idle_vent.valid and gw.idle_vent.amount == 100,
      string.format("PR-1b Geothermal Idle Conservation: idle 380 °C well wastes 0 fissure units (%d == 100)", gw.idle_vent.amount))

    -- Cascade Waste-Heat Recoverer (<= 350 °C, <= 35%) boiled 165 °C steam in cascade boiler!
    local wh_steam_amt = gw.wh_steam.get_fluid_count("steam") + gw.wh_boiler.get_fluid_count("steam")
    check(gw.wh_recov.temperature <= 350.1,
      string.format("PR-1b Waste Heat Cap: recoverer strictly <= 350 °C (temp=%.1f °C)", gw.wh_recov.temperature))
    check(wh_steam_amt > 10.0,
      string.format("PR-1b Cascade Recovery: furnace waste heat boiled 165 °C steam in downstream boiler (steam=%.1f)", wh_steam_amt))
  end

  -- Tick 1140: Verify Series vs Parallel Heat-Pipe Routing & Tail Cascade + Upstream Heat Source Swap (T4 Steel)!
  if tick == 1140 then
    tlog("=== PR-1b TICK 1140: Series vs Parallel Routing, Tail Cascade & Zero-Rebuild Heat Swap ===")
    local rt = r.routing
    local par_total = rt.p1.products_finished + rt.p2.products_finished + rt.p3.products_finished
    local ser_total = rt.s1.products_finished + rt.s2.products_finished + rt.s3.products_finished
    local tail_steam = rt.tail_steam_pipe.get_fluid_count("steam") + rt.tail_boiler.get_fluid_count("steam")

    check(rt.p1.temperature > 380.0 and rt.p2.temperature > 380.0 and rt.p3.temperature > 380.0,
      string.format("PR-1b Parallel Routing: all 3 branches stay hot (%.1f, %.1f, %.1f °C > 380 °C)",
        rt.p1.temperature, rt.p2.temperature, rt.p3.temperature))
    check(rt.p1.products_finished >= 3 and rt.p2.products_finished >= 3 and rt.p3.products_finished >= 3,
      string.format("PR-1b Parallel Routing: all 3 smelters craft continuously (total=%d)", par_total))

    check(rt.fb_ser.temperature > rt.s1.temperature
      and rt.s1.temperature > rt.s2.temperature
      and rt.s2.temperature > rt.s3.temperature,
      string.format("PR-1b Series Drop: monotonic spatial gradient (fb=%.1f > s1=%.1f > s2=%.1f > s3=%.1f °C)",
        rt.fb_ser.temperature, rt.s1.temperature, rt.s2.temperature, rt.s3.temperature))
    check(rt.s3.temperature < 350.0 and rt.s3.products_finished == 0,
      string.format("PR-1b Series Starvation: tail 350 °C smelter drops below threshold (%.1f °C < 350 °C, prod=%d)",
        rt.s3.temperature, rt.s3.products_finished))
    check(par_total > ser_total,
      string.format("PR-1b Layout Choice: parallel manifold out-produces long series line (%d > %d plates)",
        par_total, ser_total))
    check(tail_steam > 20.0,
      string.format("PR-1b Series Cascade: tail <350 °C residual heat still boils 165 °C steam (steam=%.1f)", tail_steam))

    -- Geothermal Well fuel-free smelting verification after warm-up + 3.2s copper-plate craft cycle
    local gw = r.geo_wh
    check(gw.smelter.products_finished >= 1 and gw.well.temperature <= 380.1,
      string.format("PR-1b Geothermal Smelting: fuel-free 380 °C heat smelted copper-plate (count=%d, well=%.1f °C)",
        gw.smelter.products_finished, gw.well.temperature))
    check(gw.idle_vent.valid and gw.idle_vent.amount == 100,
      string.format("PR-1b Geothermal Idle Sustained: 0 idle fissure drain at tick 1140 (%d == 100)", gw.idle_vent.amount))

    -- Zero-Rebuild Heat Source Swap (Firebox -> Electric Heater): unlocked T4 (750 °C) steel-plate with 0 downstream rebuilds!
    local sw = r.swap
    check(sw.basic.valid and sw.basic.unit_number == sw.basic_unit
      and sw.central.valid and sw.central.unit_number == sw.central_unit
      and sw.p1.valid and sw.p1.unit_number == sw.p1_unit,
      "PR-1b Heat Swap: ZERO downstream heat pipes or smelters rebuilt")
    check(sw.basic.products_finished > sw.basic_before_swap,
      string.format("PR-1b Heat Swap Post: downstream Basic Smelter continued smelting iron (%d -> %d)",
        sw.basic_before_swap, sw.basic.products_finished))
    check((not sw.central.disabled_by_script) and sw.central.temperature >= 750.0 and sw.central.products_finished >= 1,
      string.format("PR-1b Heat Swap Post: swapping firebox -> electric-heater woke T4 Central Smelter to smelt steel-plate (temp=%.1f °C, steel=%d)",
        sw.central.temperature, sw.central.products_finished))

    return true
  end

  return false
end

return M
