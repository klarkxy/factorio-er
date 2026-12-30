-- Factorio: Megastructures — Issue #28 Comprehensive 8-Way Optics Headless Test Suite
-- Verifies:
--   1. 8-way straight & diagonal routing (N/E/S/W + NE/SE/SW/NW) & diagonal corner-clipping
--   2. Crossing beams non-interference (cardinal x cardinal and diagonal x diagonal)
--   3. 8-way mirror reflection across 45-deg increments & graphics_variation = dir/2 + 1
--   4. Beam splitter 50/50 & +-45 deg refraction (refract_45_cw / refract_45_ccw)
--   5. Multi-beam prism convergence + focusing lens breaking single-source absorber T_max(I) ceiling
--   6. Closed optical feedback loop deterministic convergence (0.96^k -> 0, <= 200 MW, 0 W on power cut)
--   7. Controllable optical shutter circuit & manual open/close (safe tungsten dump, 0 self-damage)
--   8. Coaxial 8-way underground optical coupler (cardinal & diagonal <= 6 tiles under solid walls, 94% eff)
--   9. Zero residual beams after removal / break / power cut & 0 steady-state watched_tiles rebuilds
--  10. Consistent hazard irradiation (I >= 500 kW) damaging BOTH friendly blocking building AND enemy unit,
--      with automatic beam punch-through when blocking wall is destroyed!
--  11. Pre-placement cursor danger preview detecting endangered buildings & clearing cleanly
--  12. Large 200+ optical component array rebuild performance & clean teardown

local grid = require("__engineering-revolution__/scripts/util/grid")

local M = {}

local D = {
  N  = 0,
  NE = 2,
  E  = 4,
  SE = 6,
  S  = 8,
  SW = 10,
  W  = 12,
  NW = 14
}

local ctx = nil

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  local ent = surface.create_entity(spec)
  assert(ent and ent.valid, string.format("optics_suite: failed to place %s at (%.1f, %.1f)",
    tostring(spec.name), spec.position[1], spec.position[2]))
  return ent
end

local function power_emitter(surface, x, y, dir)
  local pwr = surface.create_entity{
    name = "electric-energy-interface",
    position = { x, y - 4 },
    force = "player"
  }
  pwr.electric_buffer_size = 1e9
  pwr.power_production = 1e8 / 60
  pwr.power_usage = 0
  pwr.energy = 1e9
  local sub = surface.create_entity{
    name = "substation",
    position = { x + 3, y - 4 },
    force = "player"
  }
  local em = place(surface, { name = "er-laser-emitter", position = { x, y }, direction = dir })
  em.energy = 8e6
  return em, pwr, sub
end

local function clear_zone(surface, x1, y1, x2, y2)
  for _, e in ipairs(surface.find_entities({ { x1, y1 }, { x2, y2 } })) do
    if e.valid and e.type ~= "character" then
      e.destroy{ raise_destroy = true }
    end
  end
end

local function prepare_flat_zone(surface, x1, y1, x2, y2)
  local cx_min, cx_max = math.floor(x1 / 32) - 1, math.ceil(x2 / 32) + 1
  local cy_min, cy_max = math.floor(y1 / 32) - 1, math.ceil(y2 / 32) + 1
  for cx = cx_min, cx_max do
    for cy = cy_min, cy_max do
      surface.request_to_generate_chunks({ cx * 32, cy * 32 }, 0)
    end
  end
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = x1, x2 do
    for y = y1, y2 do
      tiles[#tiles + 1] = { name = "refined-concrete", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  clear_zone(surface, x1, y1, x2, y2)
end

-- ============================================================================
-- Synchronous Physics, Routing, Convergence, Preview & Perf Checks
-- (Safe to call on isolated region x in [120, 310], y in [-60, 120])
-- ============================================================================
function M.run_instant_checks(surface, assert_true, assert_near, tlog)
  tlog("=== OPTICS SUITE (PR-1e / #28): Instant 8-Way Geometry, Routing, Convergence & Perf ===")
  prepare_flat_zone(surface, 120, -60, 310, 120)

  local prev_always_day = surface.always_day
  surface.always_day = true

  -- 1. Verify grid.lua 8-way unit vectors, step lengths, reflection & corner-clipping
  assert_near(grid.step_length_8way(D.N), 1.0, 1e-6, "Optics Grid: cardinal step length = 1.0")
  assert_near(grid.step_length_8way(D.SE), math.sqrt(2.0), 1e-6, "Optics Grid: diagonal step length = sqrt(2)")
  assert_true(grid.reflect_8way(D.E, D.E) == D.S, "Optics Grid: '\\' mirror (dir=E) reflects E -> S")
  assert_true(grid.reflect_8way(D.N, D.S) == D.W, "Optics Grid: '/' mirror (dir=N) reflects S -> W")
  assert_true(grid.reflect_8way(D.NE, D.SE) == D.NE, "Optics Grid: '-' horizontal mirror (dir=NE) reflects SE -> NE")
  assert_true(grid.reflect_8way(D.SE, D.NE) == D.NW, "Optics Grid: '|' vertical mirror (dir=SE) reflects NE -> NW")

  -- 2. 8-Way Diagonal Heliostat Routing + Diagonal Mirror Reflection + Corner-Clipping
  -- Heliostat at (130.0, -40.0) facing SE (6) -> shoots SE along (130+k+0.5, -40+k+0.5)!
  -- Wait: pos_to_tile({130.0, -40.0}) = (130, -40) (covering tiles x={129,130}, y={-41,-40}).
  -- Stepping SE (+1, +1) from (130, -40) visits (131, -39), (132, -38), (133, -37), (134, -36), (135, -35)!
  local h_diag = place(surface, { name = "er-solar-heliostat", position = { 130.0, -40.0 }, direction = D.SE })
  assert_true(h_diag.direction == D.SE and h_diag.graphics_variation == 4,
    "Optics 8-Way Prototype: er-solar-heliostat stores SE(6) and syncs graphics_variation=4")

  -- Horizontal mirror (dir = NE = 2) at tile (134, -36) -> pos (134.5, -35.5) bounces SE(6) -> NE(2)!
  -- Stepping NE (+1, -1) from (134, -36) visits (135, -37), (136, -38), (137, -39), (138, -40)!
  local m_horiz = place(surface, { name = "er-optical-mirror", position = { 134.5, -35.5 }, direction = D.NE })
  assert_true(m_horiz.direction == D.NE and m_horiz.graphics_variation == 2,
    "Optics 8-Way Prototype: er-optical-mirror stores NE(2) and syncs graphics_variation=2")

  local pv_diag = place(surface, { name = "er-optical-pv", position = { 139.0, -40.0 } }) -- covers x={138,139}, y={-41,-40} -> hits at (138, -40)!
  remote.call("engineering_revolution", "sync_optics")
  local w_diag = remote.call("engineering_revolution", "get_received_beam", pv_diag.unit_number)
  -- Expected: 400 kW * 0.995^(8*sqrt(2)) * 0.98 = 370,388 W (4 outside diag steps to mirror + 4 outside diag steps to PV)
  assert_near(w_diag, 400e3 * (0.995 ^ (8 * math.sqrt(2))) * 0.98, 500.0,
    "Optics 8-Way Diagonal: SE heliostat -> horizontal mirror (dir=NE) -> NE bounce reaches PV with exact sqrt(2) decay")

  -- Diagonal Corner-Clipping check on step (131, -39) -> (132, -38): flanking tiles are (132, -39) and (131, -38)!
  local wall_a = place(surface, { name = "stone-wall", position = { 132.5, -38.5 } }) -- tile (132, -39)
  remote.call("engineering_revolution", "sync_optics")
  local w_one_flank = remote.call("engineering_revolution", "get_received_beam", pv_diag.unit_number)
  assert_true(w_one_flank > 350e3, "Optics Corner-Clipping: single flanking wall allows diagonal beam through")

  local wall_b = place(surface, { name = "stone-wall", position = { 131.5, -37.5 } }) -- tile (131, -38)
  remote.call("engineering_revolution", "sync_optics")
  local w_two_flanks = remote.call("engineering_revolution", "get_received_beam", pv_diag.unit_number)
  assert_near(w_two_flanks, 0.0, 1.0, "Optics Corner-Clipping: BOTH flanking walls block diagonal beam cleanly")

  wall_a.destroy{ raise_destroy = true }
  remote.call("engineering_revolution", "sync_optics")
  local w_restored = remote.call("engineering_revolution", "get_received_beam", pv_diag.unit_number)
  assert_true(w_restored > 350e3, "Optics Corner-Clipping: removing one corner wall immediately restores diagonal beam")
  clear_zone(surface, 125, -48, 145, -30)

  -- 3. Crossing Non-Interference + Exact 2x2 Diagonal NE/SW True-Axis Collinearity Verification
  -- NE true 45-deg line through (130.0, -32.0) is x + y = 98 -> hits (137.0, -39.0), NOT off-axis (136.5, -37.5)!
  -- SW true 45-deg line through (138.0, -40.0) is x + y = 98 -> hits (131.5, -33.5), NOT off-axis (132.5, -33.5)!
  local h_se = place(surface, { name = "er-solar-heliostat", position = { 130.0, -40.0 }, direction = D.SE })
  local pv_se = place(surface, { name = "er-optical-pv", position = { 137.0, -33.0 } })
  local h_ne = place(surface, { name = "er-solar-heliostat", position = { 130.0, -32.0 }, direction = D.NE })
  local pv_ne = place(surface, { name = "er-optical-pv", position = { 137.0, -39.0 } })
  local spl_ne_off = place(surface, { name = "er-beam-splitter", position = { 135.5, -36.5 }, direction = D.NE }) -- x+y=99 (1 tile off axis -> must get 0 W!)
  remote.call("engineering_revolution", "sync_optics")
  local w_se = remote.call("engineering_revolution", "get_received_beam", pv_se.unit_number)
  local w_ne = remote.call("engineering_revolution", "get_received_beam", pv_ne.unit_number)
  local info_off_ne = remote.call("engineering_revolution", "get_entity_info", spl_ne_off.unit_number)
  assert_true(w_se > 375e3 and w_ne > 375e3 and math.abs(w_se - w_ne) < 100.0,
    string.format("Optics Crossing Non-Interference: diagonal SE (%.0f W) and NE (%.0f W) cross on true 45-deg axes with 0 interference", w_se, w_ne))
  assert_true(info_off_ne and info_off_ne.status_text == "No incoming light",
    "Optics 2x2 NE Axis Alignment: 1-tile-off splitter receives 0 W while true 45-deg PV receives full beam")
  clear_zone(surface, 125, -48, 145, -26)

  -- Also verify 2x2 SW heliostat hits exact 1x1 target on true 45-deg axis (x + y = 98) and misses 1-tile-off target!
  local h_sw = place(surface, { name = "er-solar-heliostat", position = { 138.0, -40.0 }, direction = D.SW })
  local m_sw_true = place(surface, { name = "er-optical-mirror", position = { 133.5, -35.5 }, direction = D.NE }) -- x+y=98, '-' reflects SW -> NW
  local m_sw_off = place(surface, { name = "er-optical-mirror", position = { 134.5, -35.5 }, direction = D.NE })  -- x+y=99 (1 tile off!)
  remote.call("engineering_revolution", "sync_optics")
  local info_sw_true = remote.call("engineering_revolution", "get_entity_info", m_sw_true.unit_number)
  local info_sw_off = remote.call("engineering_revolution", "get_entity_info", m_sw_off.unit_number)
  assert_true(info_sw_true and info_sw_true.status_level == "ok" and info_sw_off and info_sw_off.status_text == "No incoming light",
    "Optics 2x2 SW Axis Alignment: SW heliostat hits true 45-deg 1x1 mirror and misses 1-tile-off mirror")
  local _ = h_se; local _ = h_ne; local _ = h_sw
  clear_zone(surface, 125, -48, 145, -26)

  -- 4. Splitter 50/50 & +-45 deg Refraction (cardinal E -> refract_45_cw SE & refract_45_ccw NE)
  local em_sp = power_emitter(surface, 130.5, -20.5, D.E)
  local spl = place(surface, { name = "er-beam-splitter", position = { 135.5, -20.5 }, direction = D.E })
  local pv_straight = place(surface, { name = "er-optical-pv", position = { 141.0, -20.0 } })
  local pv_cw90 = place(surface, { name = "er-optical-pv", position = { 136.0, -15.0 } })
  -- SE diagonal target from splitter tile (135, -21): +4 steps SE -> (139, -17) -> PV at (140.0, -16.0) covers x={139,140}, y={-17,-16}!
  local pv_cw45 = place(surface, { name = "er-optical-pv", position = { 140.0, -16.0 } })
  -- NE diagonal target from splitter tile (135, -21): +4 steps NE -> (139, -25) -> PV at (140.0, -25.0) covers x={139,140}, y={-26,-25}!
  local pv_ccw45 = place(surface, { name = "er-optical-pv", position = { 140.0, -25.0 } })

  remote.call("engineering_revolution", "sync_optics")
  local w_st = remote.call("engineering_revolution", "get_received_beam", pv_straight.unit_number)
  local w_90 = remote.call("engineering_revolution", "get_received_beam", pv_cw90.unit_number)
  assert_true(w_st > 640e3 and w_90 > 640e3 and math.abs(w_st - w_90) < 5000.0,
    string.format("Optics Splitter 50/50: straight=%.0f W, cw90=%.0f W (0.485 split)", w_st, w_90))

  -- Cycle mode: split_50_50 -> refract_45_cw
  remote.call("engineering_revolution", "optics_action", spl.unit_number, "cycle_splitter_mode")
  remote.call("engineering_revolution", "sync_optics")
  local w_r_cw = remote.call("engineering_revolution", "get_received_beam", pv_cw45.unit_number)
  local w_st_off = remote.call("engineering_revolution", "get_received_beam", pv_straight.unit_number)
  assert_true(w_r_cw > 1.25e6 and w_st_off == 0,
    string.format("Optics Splitter +45 CW Refraction: cardinal E refracts onto diagonal SE at 96%% eff (%.0f W)", w_r_cw))

  -- Cycle mode: refract_45_cw -> refract_45_ccw
  remote.call("engineering_revolution", "optics_action", spl.unit_number, "cycle_splitter_mode")
  remote.call("engineering_revolution", "sync_optics")
  local w_r_ccw = remote.call("engineering_revolution", "get_received_beam", pv_ccw45.unit_number)
  assert_true(w_r_ccw > 1.25e6,
    string.format("Optics Splitter -45 CCW Refraction: cardinal E refracts onto diagonal NE at 96%% eff (%.0f W)", w_r_ccw))
  local _ = em_sp
  clear_zone(surface, 125, -30, 148, -10)

  -- 5. Multi-Beam Prism Convergence + Focusing Lens Breaking Single-Source T_max(I) Ceiling
  -- 5A: Single 400 kW heliostat -> absorber ceiling T_max ~ 371 C (< 400 C, cannot reach 750 C!)
  local h_single = place(surface, { name = "er-solar-heliostat", position = { 130.0, 0.0 }, direction = D.E })
  local abs_single = place(surface, { name = "er-optical-absorber", position = { 135.0, 0.0 } })
  -- 5B: 3 converged beams (1.4 MW W->E + 1.4 MW N->S + 1.4 MW SW->NE diagonal!) into 8-way Combiner -> 2x2 Focusing Lens -> Absorber!
  local comb = place(surface, { name = "er-beam-combiner", position = { 155.5, 0.5 }, direction = D.E }) -- tile (155, 0), exits E
  power_emitter(surface, 149.5, 0.5, D.E)  -- E into combiner
  power_emitter(surface, 155.5, -5.5, D.S) -- S into combiner
  -- Plus diagonal NE heliostat at (152.0, 4.0) (true 45-deg axis x+y=156 hits combiner at (155.5, 0.5)!)
  place(surface, { name = "er-solar-heliostat", position = { 152.0, 4.0 }, direction = D.NE })
  local lens_conv = place(surface, { name = "er-focusing-lens", position = { 159.0, 0.0 }, direction = D.E })
  local abs_conv = place(surface, { name = "er-optical-absorber", position = { 164.0, 0.0 } })

  for _ = 1, 4 do
    remote.call("engineering_revolution", "sync_optics")
  end
  local _, _, _, tmax_single = remote.call("engineering_revolution", "get_received_beam", abs_single.unit_number)
  local w_conv, f_conv, irr_conv, tmax_conv = remote.call("engineering_revolution", "get_received_beam", abs_conv.unit_number)
  assert_true(tmax_single > 350.0 and tmax_single < 385.0,
    string.format("Optics Single-Source Ceiling: 1 heliostat T_max=%.1fC (< 385C)", tmax_single))
  assert_true(w_conv > 2.6e6 and f_conv >= 1.95 and tmax_conv > 950.0,
    string.format("Optics Prism Convergence + Lens: converged %.2f MW @ %.2fx (I=%.2f MW) raises T_max=%.1fC > 950C (breaks single-source 564C laser & 369C heliostat limits!)",
      w_conv / 1e6, f_conv, irr_conv / 1e6, tmax_conv))

  -- Insert 2 speed-module-3 into er-focusing-lens public-facility module slots -> raises focus -> raises T_max past 1150C!
  lens_conv.get_module_inventory().insert({ name = "speed-module-3", count = 2 })
  remote.call("engineering_revolution", "sync_optics")
  local _, f_mod, irr_mod, tmax_mod = remote.call("engineering_revolution", "get_received_beam", abs_conv.unit_number)
  assert_true(f_mod > f_conv + 1.5 and tmax_mod >= 1150.0,
    string.format("Optics Lens Module Propagation: 2x speed-module-3 raises focus %.2fx -> %.2fx and T_max=%.1fC >= 1150C!",
      f_conv, f_mod, tmax_mod))
  local _ = h_single
  clear_zone(surface, 125, -12, 172, 10)

  -- 6. Closed Optical Feedback Loop Convergence (0.96^k -> 0, <= 200 MW, 0 W when emitter cut)
  -- Emitter (130.5, 20.5) E -> Combiner (135.5, 20.5) E -> Splitter (139.5, 20.5) 50/50:
  --   Straight E -> PV (144.0, 20.0)
  --   CW S -> Mirror1 (139.5, 24.5, dir=N '/' S->W) -> Mirror2 (135.5, 24.5, dir=E '\' W->N) -> back into Combiner (135.5, 20.5) from South!
  local em_loop = power_emitter(surface, 130.5, 20.5, D.E)
  place(surface, { name = "er-beam-combiner", position = { 135.5, 20.5 }, direction = D.E })
  place(surface, { name = "er-beam-splitter", position = { 139.5, 20.5 }, direction = D.E })
  place(surface, { name = "er-optical-mirror", position = { 139.5, 24.5 }, direction = D.N }) -- S -> W
  place(surface, { name = "er-optical-mirror", position = { 135.5, 24.5 }, direction = D.E }) -- W -> N (feeds combiner!)
  local pv_loop = place(surface, { name = "er-optical-pv", position = { 144.0, 20.0 } })

  remote.call("engineering_revolution", "sync_optics")
  local w_loop = remote.call("engineering_revolution", "get_received_beam", pv_loop.unit_number)
  -- Direct without feedback would be ~1.4MW * 0.96 * 0.485 ~ 651 kW; closed resonator boost ~ 1/(1 - 0.42) ~ 1.72x -> ~1.05 MW (<< 200 MW)
  assert_true(w_loop > 850e3 and w_loop <= 200e6,
    string.format("Optics Closed Feedback Loop: converges deterministically to %.0f W (> single-pass 651 kW, <= 200 MW)", w_loop))

  em_loop.energy = 0
  remote.call("engineering_revolution", "sync_optics")
  local w_loop_off = remote.call("engineering_revolution", "get_received_beam", pv_loop.unit_number)
  assert_near(w_loop_off, 0.0, 1.0, "Optics Closed Feedback Loop: cutting source power immediately drops loop to 0 W")
  clear_zone(surface, 125, 14, 150, 30)

  -- 7. Controllable Optical Shutter (R/G Circuit Wire Open/Close + Safe Tungsten Dump)
  local em_sh = power_emitter(surface, 130.5, 36.5, D.E)
  local shutter = place(surface, { name = "er-optical-shutter", position = { 135.5, 36.5 } })
  local comb_sh = place(surface, { name = "constant-combinator", position = { 135.5, 34.5 } })
  local pv_sh = place(surface, { name = "er-optical-pv", position = { 140.0, 36.0 } })

  local c_wire = comb_sh.get_wire_connector(defines.wire_connector_id.circuit_red, true)
  local s_wire = shutter.get_wire_connector(defines.wire_connector_id.circuit_red, true)
  c_wire.connect_to(s_wire, false)
  local sh_cb = shutter.get_or_create_control_behavior()
  sh_cb.circuit_enable_disable = true
  sh_cb.circuit_condition = {
    first_signal = { type = "virtual", name = "signal-L" },
    comparator = ">",
    constant = 0
  }

  -- Initially signal-L == 0 -> shutter CLOSED -> 0 W at PV, shutter takes 0 damage!
  remote.call("engineering_revolution", "sync_optics")
  local w_sh_closed = remote.call("engineering_revolution", "get_received_beam", pv_sh.unit_number)
  assert_near(w_sh_closed, 0.0, 1.0, "Optics Shutter Circuit Closed: blocks 1.4 MW beam completely (0 W leak)")
  assert_true(shutter.health == shutter.max_health, "Optics Shutter Closed: safe tungsten beam dump takes 0 self-damage")

  -- Toggle circuit_mode off -> manual open passes 100% immediately; toggle manual closed -> blocks 0 W!
  remote.call("engineering_revolution", "optics_action", shutter.unit_number, "toggle_shutter_circuit")
  local w_sh_manual_open = remote.call("engineering_revolution", "get_received_beam", pv_sh.unit_number)
  assert_true(w_sh_manual_open > 1.30e6, string.format("Optics Shutter Open: passes 100%% inline beam (%.0f W)", w_sh_manual_open))
  remote.call("engineering_revolution", "optics_action", shutter.unit_number, "toggle_shutter_open")
  local w_sh_manual_closed = remote.call("engineering_revolution", "get_received_beam", pv_sh.unit_number)
  assert_near(w_sh_manual_closed, 0.0, 1.0, "Optics Shutter Manual Close: safely dumps beam to 0 W")
  local _ = em_sh; local _ = comb_sh
  clear_zone(surface, 125, 31, 148, 42)

  -- 8. Coaxial 8-Way Underground Optical Coupler (<= 6 tiles tunneling under solid walls, 94% eff)
  local em_ug = power_emitter(surface, 130.5, 48.5, D.E)
  local ug_in = place(surface, { name = "er-underground-optics", position = { 134.5, 48.5 }, direction = D.E })
  -- Solid wall barrier across tiles x = 135..139 (5 tiles of solid stone walls!)
  for wx = 135, 139 do
    place(surface, { name = "stone-wall", position = { wx + 0.5, 48.5 } })
  end
  local ug_out = place(surface, { name = "er-underground-optics", position = { 140.5, 48.5 }, direction = D.E }) -- 5 intervening tiles <= 6!
  local pv_ug = place(surface, { name = "er-optical-pv", position = { 144.0, 48.0 } })

  remote.call("engineering_revolution", "sync_optics")
  local w_ug = remote.call("engineering_revolution", "get_received_beam", pv_ug.unit_number)
  assert_true(w_ug > 1.25e6,
    string.format("Optics Underground Coupler: tunnels 5 tiles under solid stone-wall barrier at 94%% eff (%.0f W)", w_ug))

  -- Also verify diagonal SE underground coupler pair across solid wall!
  local h_ug_d = place(surface, { name = "er-solar-heliostat", position = { 152.0, 45.0 }, direction = D.SE }) -- tile (152, 45)
  place(surface, { name = "er-underground-optics", position = { 154.5, 47.5 }, direction = D.SE }) -- tile (154, 47)
  place(surface, { name = "stone-wall", position = { 155.5, 48.5 } }) -- solid blocker on diagonal!
  place(surface, { name = "stone-wall", position = { 156.5, 49.5 } })
  place(surface, { name = "er-underground-optics", position = { 158.5, 51.5 }, direction = D.SE }) -- tile (158, 51), span 3 <= 6
  local pv_ug_d = place(surface, { name = "er-optical-pv", position = { 161.0, 54.0 } })
  remote.call("engineering_revolution", "sync_optics")
  local w_ug_d = remote.call("engineering_revolution", "get_received_beam", pv_ug_d.unit_number)
  assert_true(w_ug_d > 350e3,
    string.format("Optics Diagonal Underground Coupler: tunnels SE under diagonal wall at 94%% eff (%.0f W)", w_ug_d))
  local _ = em_ug; local _ = ug_in; local _ = ug_out; local _ = h_ug_d

  -- 9. Watched-Tiles Steady-State Zero-Rebuild Verification & Zero Residual Renders on Teardown
  local diag_before = remote.call("engineering_revolution", "get_optics_diagnostics")
  -- Run 5 steady-state syncs + build/destroy an unrelated wall outside watched_tiles: must do 0 rebuilds!
  local far_wall = place(surface, { name = "stone-wall", position = { 175.5, 48.5 } })
  for _ = 1, 5 do
    remote.call("engineering_revolution", "sync_optics")
  end
  far_wall.destroy{ raise_destroy = true }
  remote.call("engineering_revolution", "sync_optics")
  local diag_steady = remote.call("engineering_revolution", "get_optics_diagnostics")
  assert_true(diag_steady.rebuild_count == diag_before.rebuild_count,
    string.format("Optics Event-Driven Watched-Tiles: 0 steady-state rebuilds across 6 updates & off-path build/destroy (count=%d)",
      diag_steady.rebuild_count))

  clear_zone(surface, 125, 43, 178, 58)
  remote.call("engineering_revolution", "sync_optics")

  -- 9b. Terrain Rock Embankment (#25 `er-rock-embankment`) Optical Occlusion & Blast Restoration
  if prototypes.entity["er-rock-embankment"] then
    local h_emb = place(surface, { name = "er-solar-heliostat", position = { 130.0, 48.0 }, direction = D.E })
    local pv_emb = place(surface, { name = "er-optical-pv", position = { 140.0, 48.0 } })
    remote.call("engineering_revolution", "sync_optics")
    local w_clear = remote.call("engineering_revolution", "get_received_beam", pv_emb.unit_number)
    assert_true(w_clear > 370e3, "Optics Terrain Occlusion: clear line before er-rock-embankment delivers solar beam")
    local emb = place(surface, { name = "er-rock-embankment", position = { 135.0, 48.0 } })
    remote.call("engineering_revolution", "sync_optics")
    local w_emb_blocked = remote.call("engineering_revolution", "get_received_beam", pv_emb.unit_number)
    assert_near(w_emb_blocked, 0.0, 1.0, "Optics Terrain Occlusion: er-rock-embankment blocks optical beam cleanly (0 W)")
    emb.destroy{ raise_destroy = true }
    remote.call("engineering_revolution", "sync_optics")
    local w_emb_restored = remote.call("engineering_revolution", "get_received_beam", pv_emb.unit_number)
    assert_near(w_emb_restored, w_clear, 1.0, "Optics Terrain Occlusion: removing er-rock-embankment restores full optical beam")
    h_emb.destroy{ raise_destroy = true }
    pv_emb.destroy{ raise_destroy = true }
    remote.call("engineering_revolution", "sync_optics")
  end

  -- 10. Pre-Placement Cursor Danger Preview Verification (Direct + Source -> Combiner -> Downstream Hazard!)
  local endangered_chest = place(surface, { name = "steel-chest", position = { 138.5, 64.5 } })
  local preview_res = remote.call("engineering_revolution", "trace_optics_preview",
    surface.index, { x = 132.5, y = 64.5 }, D.E, "er-laser-emitter")
  assert_true(preview_res ~= nil and #preview_res.hazards == 1 and preview_res.hazards[1].unit_number == endangered_chest.unit_number,
    "Optics Pre-Placement Preview: trace_optics_preview identifies friendly steel-chest in >=500 kW danger zone")

  local prev_comb = place(surface, { name = "er-beam-combiner", position = { 136.5, 64.5 }, direction = D.S })
  local down_chest = place(surface, { name = "steel-chest", position = { 136.5, 70.5 } })
  local preview_comb_res = remote.call("engineering_revolution", "trace_optics_preview",
    surface.index, { x = 132.5, y = 64.5 }, D.E, "er-laser-emitter")
  assert_true(preview_comb_res ~= nil and #preview_comb_res.hazards == 1
    and preview_comb_res.hazards[1].unit_number == down_chest.unit_number,
    "Optics Pre-Placement Preview: previewing emitter into combiner propagates combiner wave & flags downstream chest")
  prev_comb.destroy{ raise_destroy = true }
  down_chest.destroy{ raise_destroy = true }

  local p1 = game.get_player(1)
  if p1 and p1.valid and p1.cursor_stack then
    p1.cursor_stack.set_stack({ name = "er-laser-emitter", count = 1 })
    local h_cnt = remote.call("engineering_revolution", "set_optics_cursor_state", p1.index, { x = 132.5, y = 64.5 }, D.E)
    assert_true(h_cnt == 1, "Optics Cursor Danger Preview: live player cursor holding er-laser-emitter renders pulsing hazard reticle")
    p1.cursor_stack.clear()
  end
  endangered_chest.destroy{ raise_destroy = true }

  -- 10b. Rotating Non-Square Tracked Obstacle Off Active Beam Tile Immediately Unblocks Beam
  local h_rot = place(surface, { name = "er-solar-heliostat", position = { 130.0, 64.0 }, direction = D.E }) -- beam runs along y = 64.5 (tile ty = 64)
  local pv_rot = place(surface, { name = "er-optical-pv", position = { 142.0, 64.0 } })
  -- 3x2 er-heat-boiler at (136.5, 64.0) facing N covers x={135,136,137}, y={63,64} -> blocks ty=64!
  -- Wait: rotated to E (2x3) at (136.0, 62.5)... even simpler: teleported/rotated! Place 3x2 at (136.5, 63.0) facing E (2x3 covers y={61,62,63},Wait: facing E at (136.0, 63.5) covers y={62,63,64} -> rotated to N (3x2) at same center... wait: 3x2 has oddx*eveny so Factorio rotate shifts or let's use script_raised_teleported / rotate!)
  local blk_boiler = place(surface, { name = "er-heat-boiler", position = { 136.5, 64.0 }, direction = D.N })
  remote.call("engineering_revolution", "sync_optics")
  local w_boiler_blk = remote.call("engineering_revolution", "get_received_beam", pv_rot.unit_number)
  assert_near(w_boiler_blk, 0.0, 1.0, "Optics Obstacle Move: 3x2 boiler on beam row blocks solar beam (0 W)")
  blk_boiler.teleport({ 136.5, 60.0 })
  script.raise_event(defines.events.script_raised_teleported, {
    entity = blk_boiler,
    old_surface_index = surface.index,
    old_position = { x = 136.5, y = 64.0 }
  })
  remote.call("engineering_revolution", "sync_optics")
  local w_boiler_clear = remote.call("engineering_revolution", "get_received_beam", pv_rot.unit_number)
  assert_true(w_boiler_clear > 370e3, "Optics Obstacle Move: moving tracked non-optical obstacle off beam invalidates old bounds & restores beam")
  blk_boiler.destroy{ raise_destroy = true }
  h_rot.destroy{ raise_destroy = true }
  pv_rot.destroy{ raise_destroy = true }
  remote.call("engineering_revolution", "sync_optics")

  -- 11. Large 210-Component Optical Array Rebuild Performance & Zero-Residual Teardown
  -- 30 strictly independent 7-component chains (64-tile column spacing > 48-tile BASE_BEAM_RANGE -> 30 * 7 = 210 exact segments!)
  surface.request_to_generate_chunks({ 260, 10 }, 6)
  surface.force_generate_chunk_requests()
  prepare_flat_zone(surface, 170, -58, 355, 105)
  local placed_large = {}
  for row = 0, 29 do
    local bx = 185.0 + (row % 3) * 64.0
    local by = -50.0 + math.floor(row / 3) * 14.0
    placed_large[#placed_large + 1] = place(surface, { name = "er-solar-heliostat", position = { bx, by }, direction = D.E })
    placed_large[#placed_large + 1] = place(surface, { name = "er-optical-mirror", position = { bx + 4.5, by + 0.5 }, direction = D.E })
    placed_large[#placed_large + 1] = place(surface, { name = "er-beam-splitter", position = { bx + 4.5, by + 4.5 }, direction = D.S })
    placed_large[#placed_large + 1] = place(surface, { name = "er-optical-mirror", position = { bx + 4.5, by + 8.5 }, direction = D.N })
    placed_large[#placed_large + 1] = place(surface, { name = "er-beam-combiner", position = { bx + 0.5, by + 8.5 }, direction = D.W })
    placed_large[#placed_large + 1] = place(surface, { name = "er-focusing-lens", position = { bx - 3.0, by + 8.0 }, direction = D.W })
    placed_large[#placed_large + 1] = place(surface, { name = "er-optical-pv", position = { bx - 7.0, by + 8.0 } })
  end
  local pre_diag = remote.call("engineering_revolution", "get_optics_diagnostics")
  local prof = helpers and helpers.create_profiler and helpers.create_profiler() or nil
  remote.call("engineering_revolution", "sync_optics")
  if prof then
    prof.stop()
    log({ "", "[ER-TEST] Optics Large 210-Entity Array full rebuild profiler: ", prof })
  end
  local diag_large = remote.call("engineering_revolution", "get_optics_diagnostics")
  assert_true(#placed_large == 210 and diag_large.segment_count == 210
    and diag_large.rebuild_count == pre_diag.rebuild_count + 1,
    string.format("Optics Large 210-Entity Array: 30 independent chains rebuilt exactly %d segments in 1 pass", diag_large.segment_count))

  -- Tear down all 210 entities in our isolated region and verify zero residual renders from this region
  for i = 1, #placed_large do
    if placed_large[i].valid then
      placed_large[i].destroy{ raise_destroy = true }
    end
  end
  clear_zone(surface, 120, -60, 360, 120)
  remote.call("engineering_revolution", "sync_optics")
  local diag_clean = remote.call("engineering_revolution", "get_optics_diagnostics")
  assert_true(diag_clean.render_count == 0 and diag_clean.segment_count == 0,
    string.format("Optics Zero Residual Beams: 0 renders and 0 segments after 210-entity teardown (renders=%d, segs=%d)",
      diag_clean.render_count, diag_clean.segment_count))
  surface.always_day = prev_always_day
end

-- ============================================================================
-- Multi-Tick Live Hazard Irradiation Rig (Friendly Wall + Enemy Biter + Punch-Through!)
-- ============================================================================
function M.setup_hazard_rig(surface)
  surface.request_to_generate_chunks({ 188, 76 }, 3)
  surface.force_generate_chunk_requests()
  prepare_flat_zone(surface, 160, 60, 215, 102)
  -- Cryo-cooled 2.8 MW laser emitter (piped -50 C coolant adjacent on West!) + Focusing Lens (2x focus -> I ~ 5.2 MW!)
  -- DPS = 40 * (5.2e6 / 5e5)^0.85 ~ 293 HP/s -> burns through a damaged friendly stone-wall & enemy biter rapidly!
  local em, pwr, sub = power_emitter(surface, 168.5, 76.5, D.E)
  local cryo_pipe = place(surface, { name = "infinity-pipe", position = { 166.5, 76.5 } })
  cryo_pipe.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -50, mode = "at-least" })

  local lens = place(surface, { name = "er-focusing-lens", position = { 173.0, 76.0 }, direction = D.E })
  -- Friendly blocking stone-wall on ray axis y=76.5 at (177.5, 76.5).
  -- Vanilla stone-wall has 100% fire + 70% laser resistance, so 5.2 MW (~290 raw DPS = 145 fire + 145 laser)
  -- deals ~43.5 net HP/s (~10.9 HP per 15 ticks): 85 HP stays intact at tick 35 (~63 HP) & tick 50 (~52 HP),
  -- then burns down around tick 120 (< 180) so tick 185 observes clean beam punch-through!
  local friendly_wall = place(surface, { name = "stone-wall", position = { 177.5, 76.5 }, force = "player" })
  friendly_wall.health = 85

  -- Enemy unit sitting directly in the active beam corridor BEFORE the wall at (175.5, 76.5), immobile so it stays in the beam
  local biter = surface.create_entity{
    name = "medium-biter",
    position = { 175.5, 76.5 },
    force = "enemy"
  }
  if biter and biter.valid then
    biter.disabled_by_script = true
  end

  -- Downstream Optical PV sitting BEHIND the friendly stone-wall at (181.0, 76.0):
  -- Must receive 0 W while wall stands, then automatically receive >2 MW as soon as beam burns down the wall!
  local downstream_pv = place(surface, { name = "er-optical-pv", position = { 181.0, 76.0 } })

  -- Also run a live multi-tick red-wire circuit shutter transition rig in parallel (y = 88.5)!
  local sh_em = power_emitter(surface, 168.5, 88.5, D.E)
  local sh_ent = place(surface, { name = "er-optical-shutter", position = { 173.5, 88.5 } })
  local sh_cc = place(surface, { name = "constant-combinator", position = { 173.5, 86.5 } })
  local sh_pv = place(surface, { name = "er-optical-pv", position = { 178.0, 88.0 } })
  sh_cc.get_wire_connector(defines.wire_connector_id.circuit_red, true)
    .connect_to(sh_ent.get_wire_connector(defines.wire_connector_id.circuit_red, true), false)
  local sh_cb = sh_ent.get_or_create_control_behavior()
  sh_cb.circuit_enable_disable = true
  sh_cb.circuit_condition = {
    first_signal = { type = "virtual", name = "signal-L" },
    comparator = ">",
    constant = 0
  }

  -- Also test live gate opening & closing on a watched beam tile (y = 98.5, powered laser emitter so 100% daylight-independent)!
  local gate_em = power_emitter(surface, 168.5, 98.5, D.E)
  local gate_ent = place(surface, { name = "gate", position = { 173.5, 98.5 }, direction = D.N, force = "player" })
  local gate_pv = place(surface, { name = "er-optical-pv", position = { 178.0, 98.0 } })
  remote.call("engineering_revolution", "sync_optics")

  ctx = {
    surface = surface,
    em = em,
    pwr = pwr,
    sub = sub,
    cryo_pipe = cryo_pipe,
    lens = lens,
    wall = friendly_wall,
    wall_init_hp = friendly_wall.health,
    biter = biter,
    biter_init_hp = biter and biter.health or 0,
    pv = downstream_pv,
    sh_em = sh_em,
    sh_ent = sh_ent,
    sh_cc = sh_cc,
    sh_pv = sh_pv,
    gate_em = gate_em,
    gate_ent = gate_ent,
    gate_pv = gate_pv,
    gate_open_watts = 0,
    t1_wall_blocked = (remote.call("engineering_revolution", "get_received_beam", downstream_pv.unit_number) == 0),
    t1_gate_blocked = (remote.call("engineering_revolution", "get_received_beam", gate_pv.unit_number) == 0),
    checked_initial_block = false,
    checked_damage = false,
    checked_punchthrough = false
  }
  gate_ent.request_to_open("player", 60)
end

function M.check_hazard_tick(tick, assert_true, assert_near)
  if not ctx then return false end

  if tick >= 30 and not ctx.checked_initial_block then
    ctx.checked_initial_block = true
    local w_blocked = remote.call("engineering_revolution", "get_received_beam", ctx.pv.unit_number)
    assert_true(ctx.t1_wall_blocked and ctx.wall.valid and math.abs(w_blocked) < 1.0,
      "Optics Hazard Occlusion: friendly stone-wall remains standing at tick 35 and blocks downstream PV (0 W)")

    local w_gate_open = remote.call("engineering_revolution", "get_received_beam", ctx.gate_pv.unit_number)
    ctx.gate_open_watts = w_gate_open
    assert_true(ctx.t1_gate_blocked and w_gate_open > 1.30e6,
      "Optics Gate Polling: closed gate blocked beam (0 W) and opening gate automatically passed beam")

    local w_sh0 = remote.call("engineering_revolution", "get_received_beam", ctx.sh_pv.unit_number)
    assert_near(w_sh0, 0.0, 1.0, "Optics Live Circuit Wire: signal-L=0 holds shutter closed")
    ctx.sh_cc.get_or_create_control_behavior().sections[1].set_slot(1, {
      value = { type = "virtual", name = "signal-L", quality = "normal" }, min = 1
    })
  end

  if tick >= 45 and not ctx.checked_damage then
    ctx.checked_damage = true
    local wall_hurt = (not ctx.wall.valid) or (ctx.wall.health < ctx.wall_init_hp)
    local biter_hurt = (not ctx.biter.valid) or (ctx.biter.health < ctx.biter_init_hp)
    assert_true(wall_hurt, "Optics Consistent Hazard: >=500 kW beam damages blocking friendly stone-wall")
    assert_true(biter_hurt, "Optics Consistent Hazard: >=500 kW beam damages enemy unit inside beam corridor")

    remote.call("engineering_revolution", "sync_optics")
    local w_sh1 = remote.call("engineering_revolution", "get_received_beam", ctx.sh_pv.unit_number)
    assert_true(w_sh1 > 1.30e6 and ctx.sh_ent.health == ctx.sh_ent.max_health,
      string.format("Optics Live Circuit Wire: signal-L=1 opens shutter to %.2f MW with 100%% shutter health", w_sh1 / 1e6))
  end

  if tick >= 180 and not ctx.checked_punchthrough then
    ctx.checked_punchthrough = true
    assert_true(not ctx.wall.valid, "Optics Hazard Destruction: sustained high-irradiance beam burned down blocking stone-wall")
    local w_punched = remote.call("engineering_revolution", "get_received_beam", ctx.pv.unit_number)
    assert_true(w_punched > 2.2e6,
      string.format("Optics Punch-Through: beam automatically punched through destroyed wall to downstream PV (%.2f MW)",
        w_punched / 1e6))

    local w_gate_reclosed = remote.call("engineering_revolution", "get_received_beam", ctx.gate_pv.unit_number)
    assert_true(ctx.gate_open_watts > 1.30e6 and math.abs(w_gate_reclosed) < 1.0,
      "Optics Gate Polling: gate closing again automatically re-blocks beam (1.34 MW -> 0 W)")

    -- Verify zero residual renders when entire hazard rig is removed!
    clear_zone(ctx.surface, 160, 60, 215, 102)
    return true
  end

  return false
end

-- Standalone runner for `--test-arg optics`
function M.tick_standalone(tick, assert_true, assert_near, tlog)
  local surface = game.surfaces[1]
  if tick == 1 then
    for name, tech in pairs(game.forces["player"].technologies) do
      if name:sub(1, 3) == "er-" then tech.researched = true end
    end
    M.run_instant_checks(surface, assert_true, assert_near, tlog)
    M.setup_hazard_rig(surface)
    return false
  end
  if tick == 210 then
    M.check_hazard_tick(30, assert_true, assert_near)
    M.check_hazard_tick(45, assert_true, assert_near)
    M.check_hazard_tick(180, assert_true, assert_near)
    local diag_clean = remote.call("engineering_revolution", "get_optics_diagnostics")
    assert_true(diag_clean.render_count == 0 and diag_clean.segment_count == 0,
      string.format("Optics Zero Residual Beams: 0 renders and 0 segments after full teardown (renders=%d, segs=%d)",
        diag_clean.render_count, diag_clean.segment_count))
    return true
  end
  if tick == 35 or tick == 50 or tick == 185 then
    M.check_hazard_tick(tick, assert_true, assert_near)
  end
  return false
end

return M
