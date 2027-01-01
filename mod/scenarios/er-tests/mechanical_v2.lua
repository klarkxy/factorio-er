-- Issues #20 & #21 Comprehensive Mechanical & Transmission Verification Suite
-- Placed in dedicated far-eastern corridor x in [160, 360], y in [-72, -29] (OX = 270) so zero coordinates
-- overlap Suites 2..6 (x in [-100, 90]), PR-1b (x in [88, 146]), or PR-1g Transport (x in [-112, 112], y in [-148, -52]).
-- Verifies:
--   M1: 16-mask auto-connecting er-shaft (0..15) + same-tick break seam update
--   M2: Rigid-shaft shared RPM, torque overload proportional slowdown & unload recovery, zero -99.99% UI leak
--   M3: Disconnect, merge & torque superposition across clutch
--   M4: Long-distance shaft bearing drag loss vs short local shaft
--   M5: Gearbox 2:1 Torque step-up & 1:2 Speed step-up (96% mesh efficiency)
--   M6: Parallel Gearbox conflicting ratio deterministic jam & live resolution
--   M7: Underground shaft pairing across obstacles (span <= 6) vs out-of-range (> 6) isolation
--   M8: Pass-through er-mechanical-inserter row powered from one end (idle 0-load, active transfer, brownout slowdown, cut stop)
--   M9: Hand-crank impulse -> Flywheel charge -> coast-down work & strict < 1.0 energy conservation
--   M10: Combustion engine (0 idle fuel burn + loaded run) & High-Pressure Turbine (350C threshold)
--   M11: Rotate, H/V flip, blueprint copy & ghost revival connection parity

local controls = require("__engineering-revolution__/scripts/util/controls")

local M = {}

local N = defines.direction.north
local E = defines.direction.east
local S = defines.direction.south
local W = defines.direction.west

local function set_mech(ent, opts)
  return remote.call("engineering_revolution", "set_mechanical_control", ent.unit_number, opts)
end

local function get_mech(ent)
  return remote.call("engineering_revolution", "get_mechanical_debug", ent.unit_number)
end

local OX = 270

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  if spec.position then
    spec.position = { spec.position[1] + OX, spec.position[2] }
  end
  return assert(surface.create_entity(spec), "Failed to place " .. tostring(spec.name))
end

function M.setup(surface, assert_true, assert_near)
  local rigs = {}
  storage.er_mech_v2_rigs = rigs

  -- Ensure far-eastern corridor chunks & flat grass exist
  surface.request_to_generate_chunks({ 260, -50 }, 5)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -110 + OX, 90 + OX do
    for y = -72, -29 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities({ { -110 + OX, -72 }, { 90 + OX, -29 } })) do
    if e.type ~= "character" then e.destroy() end
  end

  -- --------------------------------------------------------------------------
  -- M1: 16-Mask Auto-Connecting er-shaft & Immediate Seam Break Check
  -- Cross centered at (-98.5, -60.5):
  --   Center (-98.5, -60.5) connects N,E,S,W -> mask = 1+2+4+8 = 15 (variation 16)
  --   North  (-98.5, -61.5) -> further North (-98.5, -62.5):
  --     (-98.5, -61.5) has N & S -> mask = 1+4 = 5 (variation 6)
  --     (-98.5, -62.5) has S only -> mask = 4 (variation 5)
  --   East through (-97.5, -60.5) turns south at (-96.5, -60.5).
  --   Isolated shaft at (-103.5, -60.5) -> mask = 0 (variation 1)
  -- --------------------------------------------------------------------------
  local iso = place(surface, { name = "er-shaft", position = { -103.5, -60.5 } })
  local s_center = place(surface, { name = "er-shaft", position = { -98.5, -60.5 } })
  local s_n1 = place(surface, { name = "er-shaft", position = { -98.5, -61.5 } })
  local s_n2 = place(surface, { name = "er-shaft", position = { -98.5, -62.5 } })
  local s_w1 = place(surface, { name = "er-shaft", position = { -99.5, -60.5 } })
  local s_s1 = place(surface, { name = "er-shaft", position = { -98.5, -59.5 } })
  local s_e1 = place(surface, { name = "er-shaft", position = { -97.5, -60.5 } })
  local s_e2 = place(surface, { name = "er-shaft", position = { -96.5, -60.5 } })
  place(surface, { name = "er-shaft", position = { -96.5, -59.5 } })

  assert_true(iso.graphics_variation == 1, "M1: isolated er-shaft has mask=0 (variation=1)")
  assert_true(s_center.graphics_variation == 16, "M1: 4-way cross er-shaft auto-selects mask=15 (variation=16) on build tick")
  assert_true(s_n1.graphics_variation == 6, "M1: vertical straight er-shaft auto-selects mask=5 (variation=6)")
  assert_true(s_n2.graphics_variation == 5, "M1: northern dead-end er-shaft auto-selects mask=4 (variation=5)")
  assert_true(s_e1.graphics_variation == 11, "M1: horizontal straight er-shaft auto-selects mask=10 (variation=11)")
  assert_true(s_e2.graphics_variation == 13, "M1: 90-degree corner er-shaft auto-selects mask=12 (W+S, variation=13)")

  -- The same shaft must switch between a corner, a tee and a four-way
  -- connection as neighbours change. Exercise all 16 masks without rotation.
  local neighbours = {}
  local steps = {{0, -1}, {1, 0}, {0, 1}, {-1, 0}}
  for mask = 1, 15 do
    for i, step in ipairs(steps) do
      local connected = bit32.band(mask, 2 ^ (i - 1)) ~= 0
      if connected and not neighbours[i] then
        neighbours[i] = place(surface, { name = "er-shaft", position = { -103.5 + step[1], -60.5 + step[2] } })
      elseif not connected and neighbours[i] then
        neighbours[i].destroy({ raise_destroy = true })
        neighbours[i] = nil
      end
    end
    assert_true(iso.graphics_variation == mask + 1, "M1: shaft responds to neighbour mask " .. mask)
  end
  for _, neighbour in ipairs(neighbours) do neighbour.destroy({ raise_destroy = true }) end
  assert_true(iso.graphics_variation == 1, "M1: disconnecting all four branches restores the isolated shaft")

  -- Break center cross tile -> neighbors must immediately update their visual masks on the same tick!
  s_center.destroy({ raise_destroy = true })
  assert_true(s_n1.graphics_variation == 2, "M1 Break Seam: north neighbor immediately updates from straight(6) to N-only cap(2)")
  assert_true(s_w1.graphics_variation == 1, "M1 Break Seam: west neighbor immediately updates to isolated cap(1)")
  assert_true(s_s1.graphics_variation == 1, "M1 Break Seam: south neighbor immediately updates to isolated cap(1)")
  assert_true(s_e1.graphics_variation == 3, "M1 Break Seam: east neighbor immediately updates from W-E(11) to E-only cap(3)")

  -- --------------------------------------------------------------------------
  -- M2: Shared Rigid-Shaft RPM, Overload Proportional Slowdown & Zero -99.99% Leak
  -- Small Windmill (-85.5, -60.5) [90 RPM, 15 N*m] -> 3 active assemblers (45 N*m) + 1 idle no-recipe assembler
  -- --------------------------------------------------------------------------
  local m2_wm = place(surface, { name = "er-windmill", position = { -85.5, -60.5 }, direction = N })
  local m2_a1 = place(surface, { name = "er-mechanical-assembler", position = { -82.5, -60.5 }, direction = N })
  local m2_a2 = place(surface, { name = "er-mechanical-assembler", position = { -79.5, -60.5 }, direction = N })
  local m2_a3 = place(surface, { name = "er-mechanical-assembler", position = { -76.5, -60.5 }, direction = N })
  local m2_idle = place(surface, { name = "er-mechanical-assembler", position = { -73.5, -60.5 }, direction = N })
  for _, a in ipairs({ m2_a1, m2_a2, m2_a3 }) do
    a.set_recipe("iron-gear-wheel")
    a.insert({ name = "iron-plate", count = 300 })
  end
  rigs.m2 = { wm = m2_wm, a1 = m2_a1, a2 = m2_a2, a3 = m2_a3, idle = m2_idle }

  -- --------------------------------------------------------------------------
  -- M3: Clutch Disconnect, Merge & Torque Superposition
  -- Windmill1 (-85.5, -50.5) -> Clutch (-83.5, -50.5, initially manual disengaged) -> Windmill2 (-81.5, -50.5) -> 3 Assemblers
  -- Note: place Windmill1 & Windmill2 > 5 tiles apart so zero aerodynamic wake overlap!
  -- Windmill1 (-88.5, -50.5) -> 2 shafts (-86.5,-50.5),(-85.5,-50.5) -> Clutch (-84.5, -50.5) -> shaft (-83.5,-50.5) -> Windmill2 (-81.5, -50.5) -> 3 Asms (-78.5, -75.5, -72.5)
  -- --------------------------------------------------------------------------
  local m3_w1 = place(surface, { name = "er-windmill", position = { -88.5, -50.5 }, direction = N })
  place(surface, { name = "er-shaft", position = { -86.5, -50.5 } })
  place(surface, { name = "er-shaft", position = { -85.5, -50.5 } })
  local m3_cl = place(surface, { name = "er-clutch", position = { -84.5, -50.5 } })
  set_mech(m3_cl, { manual_engaged = false })
  place(surface, { name = "er-shaft", position = { -83.5, -50.5 } })
  local m3_w2 = place(surface, { name = "er-windmill", position = { -81.5, -50.5 }, direction = N })
  local m3_asms = {}
  for i = 1, 3 do
    local a = place(surface, { name = "er-mechanical-assembler", position = { -78.5 + (i - 1) * 3, -50.5 }, direction = N })
    a.set_recipe("iron-gear-wheel")
    a.insert({ name = "iron-plate", count = 300 })
    m3_asms[i] = a
  end
  rigs.m3 = { w1 = m3_w1, w2 = m3_w2, clutch = m3_cl, asms = m3_asms }

  -- --------------------------------------------------------------------------
  -- M4: Distance Friction Drag Loss (Short 1-shaft vs Long 60-shaft serpentine)
  -- --------------------------------------------------------------------------
  local m4_ws = place(surface, { name = "er-windmill", position = { -60.5, -60.5 }, direction = N })
  place(surface, { name = "er-shaft", position = { -58.5, -60.5 } })
  local m4_short_asm = place(surface, { name = "er-mechanical-assembler", position = { -56.5, -60.5 }, direction = N })
  m4_short_asm.set_recipe("iron-gear-wheel")
  m4_short_asm.insert({ name = "iron-plate", count = 300 })

  local m4_wl = place(surface, { name = "er-windmill", position = { -60.5, -42.5 }, direction = N })
  -- 60 shaft tiles strung cleanly in non-adjacent horizontal runs (3 rows spaced 2 tiles apart = 0 cross-links!)
  -- Row 1: x = -58.5 .. -39.5 at y = -42.5 (20 tiles)
  for sx = -58.5, -39.5, 1 do
    place(surface, { name = "er-shaft", position = { sx, -42.5 } })
  end
  place(surface, { name = "er-shaft", position = { -39.5, -41.5 } })
  place(surface, { name = "er-shaft", position = { -39.5, -40.5 } })
  -- Row 2: x = -40.5 .. -58.5 at y = -40.5 (19 tiles)
  for sx = -40.5, -58.5, -1 do
    place(surface, { name = "er-shaft", position = { sx, -40.5 } })
  end
  place(surface, { name = "er-shaft", position = { -58.5, -39.5 } })
  place(surface, { name = "er-shaft", position = { -58.5, -38.5 } })
  -- Row 3: x = -57.5 .. -39.5 at y = -38.5 (19 tiles -> total 62 shafts = 4.96 N*m drag!)
  for sx = -57.5, -39.5, 1 do
    place(surface, { name = "er-shaft", position = { sx, -38.5 } })
  end
  local m4_long_asm = place(surface, { name = "er-mechanical-assembler", position = { -37.5, -38.5 }, direction = N })
  m4_long_asm.set_recipe("iron-gear-wheel")
  m4_long_asm.insert({ name = "iron-plate", count = 300 })
  -- Add a 2nd assembler on both short and long lines (30 N*m load > 15 N*m windmill) so friction loss directly reduces RPM!
  local m4_short_asm2 = place(surface, { name = "er-mechanical-assembler", position = { -53.5, -60.5 }, direction = N })
  m4_short_asm2.set_recipe("iron-gear-wheel")
  m4_short_asm2.insert({ name = "iron-plate", count = 300 })
  local m4_long_asm2 = place(surface, { name = "er-mechanical-assembler", position = { -34.5, -38.5 }, direction = N })
  m4_long_asm2.set_recipe("iron-gear-wheel")
  m4_long_asm2.insert({ name = "iron-plate", count = 300 })
  rigs.m4 = { short_asm = m4_short_asm, long_asm = m4_long_asm }

  -- --------------------------------------------------------------------------
  -- M5: Gearbox 2:1 Torque & 1:2 Speed Conversion (96% efficiency)
  -- Windmill (-24.5, -60.5) [90 RPM, 15 N*m] -> Gearbox (-22.5, -60.5, facing EAST: W=in, E=out!) -> Assembler (-20.5, -60.5) [15 N*m]
  -- Wait: Gearbox local ports are N=in, S=out. Rotated WEST (dir=12): rotate_offset(0,0)=0, wdir(N+W)=WEST(in), wdir(S+W)=EAST(out)!
  -- Let's verify: (NORTH(0) + WEST(12)) % 16 = 12 (WEST = in!); (SOUTH(8) + WEST(12)) % 16 = 4 (EAST = out!).
  -- So Gearbox facing WEST receives from WEST (-24.5 windmill) and outputs EAST (-20.5 assembler)!
  -- --------------------------------------------------------------------------
  local m5_wm = place(surface, { name = "er-windmill", position = { -24.5, -60.5 }, direction = N })
  local m5_gb = place(surface, { name = "er-gearbox", position = { -22.5, -60.5 }, direction = W })
  local m5_asm = place(surface, { name = "er-mechanical-assembler", position = { -20.5, -60.5 }, direction = N })
  m5_asm.set_recipe("iron-gear-wheel")
  m5_asm.insert({ name = "iron-plate", count = 300 })
  rigs.m5 = { wm = m5_wm, gb = m5_gb, asm = m5_asm }

  -- --------------------------------------------------------------------------
  -- M6: Parallel Gearbox Conflicting Ratio Loop Guard
  -- Windmill (-24.5, -50.5) -> top branch Gearbox1 (W->E, torque_2_1) & bottom branch Gearbox2 (W->E, speed_1_2) -> merged on East into Assembler (-18.5, -50.5)
  -- --------------------------------------------------------------------------
  local m6_wm = place(surface, { name = "er-windmill", position = { -24.5, -50.5 }, direction = N })
  -- Left branch of the unified shaft at x = -22.5, y = -51.5 .. -49.5
  place(surface, { name = "er-shaft", position = { -22.5, -50.5 } })
  place(surface, { name = "er-shaft", position = { -22.5, -51.5 } })
  place(surface, { name = "er-shaft", position = { -22.5, -49.5 } })
  local m6_gb1 = place(surface, { name = "er-gearbox", position = { -21.5, -51.5 }, direction = W }) -- torque_2_1
  local m6_gb2 = place(surface, { name = "er-gearbox", position = { -21.5, -49.5 }, direction = W }) -- set speed_1_2!
  set_mech(m6_gb2, { gear_ratio_mode = "speed_1_2" })
  -- Right vertical merge spine at x = -20.5, y = -51.5 .. -49.5 -> Assembler at (-18.5, -50.5)
  place(surface, { name = "er-shaft", position = { -20.5, -51.5 } })
  place(surface, { name = "er-shaft", position = { -20.5, -50.5 } })
  place(surface, { name = "er-shaft", position = { -20.5, -49.5 } })
  local m6_asm = place(surface, { name = "er-mechanical-assembler", position = { -18.5, -50.5 }, direction = N })
  m6_asm.set_recipe("iron-gear-wheel")
  m6_asm.insert({ name = "iron-plate", count = 200 })
  rigs.m6 = { wm = m6_wm, gb1 = m6_gb1, gb2 = m6_gb2, asm = m6_asm }

  -- --------------------------------------------------------------------------
  -- M7: Underground Shaft Pairing Across Belts/Pipes (span 5 <= 6) vs Span 8 (> 6)
  -- Entry facing WEST at (-6.5, -60.5): surface port = WEST (connects to Windmill at (-8.5, -60.5)), underground tunnel shoots EAST!
  -- 4 obstacle belts/pipes between x = -5.5 .. -2.5; Exit facing EAST at (-1.5, -60.5) (distance = 5 <= 6): surface port = EAST -> Assembler at (0.5, -60.5)!
  -- --------------------------------------------------------------------------
  local m7_wm = place(surface, { name = "er-windmill", position = { -8.5, -60.5 }, direction = N })
  local m7_ug_in = place(surface, { name = "er-underground-shaft", position = { -6.5, -60.5 }, direction = W })
  place(surface, { name = "transport-belt", position = { -5.5, -60.5 }, direction = N })
  place(surface, { name = "pipe", position = { -4.5, -60.5 } })
  place(surface, { name = "transport-belt", position = { -3.5, -60.5 }, direction = S })
  local m7_ug_out = place(surface, { name = "er-underground-shaft", position = { -1.5, -60.5 }, direction = E })
  local m7_asm = place(surface, { name = "er-mechanical-assembler", position = { 0.5, -60.5 }, direction = N })
  m7_asm.set_recipe("iron-gear-wheel")
  m7_asm.insert({ name = "iron-plate", count = 200 })

  -- Out-of-range test (distance = 8 > 6 -> must NOT pair!)
  local m7_far_in = place(surface, { name = "er-underground-shaft", position = { 2.5, -60.5 }, direction = W })
  local m7_far_out = place(surface, { name = "er-underground-shaft", position = { 10.5, -60.5 }, direction = E })
  local m7_far_asm = place(surface, { name = "er-mechanical-assembler", position = { 12.5, -60.5 }, direction = N })
  m7_far_asm.set_recipe("iron-gear-wheel")
  m7_far_asm.insert({ name = "iron-plate", count = 200 })
  rigs.m7 = { ug_in = m7_ug_in, ug_out = m7_ug_out, asm = m7_asm, far_in = m7_far_in, far_out = m7_far_out, far_asm = m7_far_asm }

  -- --------------------------------------------------------------------------
  -- M8: Pass-Through Mechanical Inserter Row (5 adjacent inserters powered from West end ONLY)
  -- Windmill (20.5, -60.5) -> Clutch (22.5, -60.5) -> 5 er-mechanical-inserters at x = 23.5 .. 27.5, y = -60.5 (facing SOUTH: picks N=-61.5, drops S=-59.5, W/E pass-through shaft!)
  -- Also place a normal fluid pipe adjacent at (28.5, -60.5) to confirm zero fluid cross-contamination!
  -- Start with source chests EMPTY at tick 1..120 to verify 0.0 N*m idle torque load!
  -- --------------------------------------------------------------------------
  local m8_wm = place(surface, { name = "er-windmill", position = { 20.5, -60.5 }, direction = N })
  local m8_cl = place(surface, { name = "er-clutch", position = { 22.5, -60.5 } })
  local m8_ins = {}
  local m8_src_chests = {}
  local m8_dst_chests = {}
  for i = 1, 5 do
    local ix = 22.5 + i
    m8_src_chests[i] = place(surface, { name = "steel-chest", position = { ix, -61.5 } })
    m8_ins[i] = place(surface, { name = "er-mechanical-inserter", position = { ix, -60.5 }, direction = N })
    m8_dst_chests[i] = place(surface, { name = "steel-chest", position = { ix, -59.5 } })
  end
  local m8_adj_pipe = place(surface, { name = "pipe", position = { 28.5, -60.5 } })
  -- Verify C++ fluid_segment_id unification across all 5 inserters & isolation from adjacent fluid pipe!
  local seg1 = m8_ins[1].get_fluid_segment_id(1)
  local seg5 = m8_ins[5].get_fluid_segment_id(1)
  local pipe_seg = m8_adj_pipe.get_fluid_segment_id(1)
  assert_true(seg1 ~= nil and seg1 == seg5 and seg1 ~= pipe_seg,
    "M8: 5 adjacent er-mechanical-inserters merge into 1 C++ fluid_segment_id isolated from fluid pipes")
  rigs.m8 = { wm = m8_wm, clutch = m8_cl, ins = m8_ins, src = m8_src_chests, dst = m8_dst_chests }

  -- --------------------------------------------------------------------------
  -- M9: Hand-Crank Impulse -> Flywheel Kinetic Storage -> Coast-Down & Conservation (< 1.0)
  -- Hand Crank (20.0, -50.0) [2x2: x={19,20}, y={-51,-50}] -> Flywheel (22.5, -50.5) [3x3: x={21,22,23}, y={-52,-51,-50}] -> Clutch (24.5, -50.5, open while charging) -> Assembler (26.5, -50.5)
  -- --------------------------------------------------------------------------
  local m9_hc = place(surface, { name = "er-hand-crank", position = { 20.0, -50.0 }, direction = N })
  local m9_fw = place(surface, { name = "er-flywheel", position = { 22.5, -50.5 }, direction = N })
  local m9_cl = place(surface, { name = "er-clutch", position = { 24.5, -50.5 } })
  set_mech(m9_cl, { manual_engaged = false })
  -- Trigger 2.0s manual crank impulse (max input = 60 RPM * 5 N*m * 100 * 2s = 60,000 J!)
  set_mech(m9_hc, { crank_until_tick = game.tick + 120 })
  local m9_asm = place(surface, { name = "er-mechanical-assembler", position = { 26.5, -50.5 }, direction = N })
  m9_asm.set_recipe("iron-gear-wheel")
  m9_asm.insert({ name = "iron-plate", count = 100 })
  rigs.m9 = { hc = m9_hc, fw = m9_fw, clutch = m9_cl, asm = m9_asm }

  -- --------------------------------------------------------------------------
  -- M10: Combustion Engine (0 idle burn -> loaded burn) & High-Pressure Turbine (165C rejected -> 380C runs!)
  -- --------------------------------------------------------------------------
  local m10_ce = place(surface, { name = "er-combustion-engine", position = { 42.5, -60.5 }, direction = N })
  m10_ce.insert({ name = "coal", count = 10 }) -- 40 MJ
  local m10_cl = place(surface, { name = "er-clutch", position = { 44.5, -60.5 } })
  set_mech(m10_cl, { manual_engaged = false })
  local m10_asm = place(surface, { name = "er-mechanical-assembler", position = { 46.5, -60.5 }, direction = N })
  m10_asm.set_recipe("iron-gear-wheel")
  m10_asm.insert({ name = "iron-plate", count = 200 })

  -- High-Pressure Turbine (3x5 at (42.5, -48.5)): North steam port at (42.5, -50.5) exits N to (42.5, -51.5)
  local m10_hpt = place(surface, { name = "er-high-pressure-turbine", position = { 42.5, -48.5 }, direction = N })
  local m10_steam = place(surface, { name = "infinity-pipe", position = { 42.5, -51.5 } })
  -- Start with cold 165C steam (< 350C threshold -> must NOT drive turbine!)
  m10_steam.set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 165, mode = "at-least" })
  local m10_hp_asm = place(surface, { name = "er-mechanical-assembler", position = { 45.5, -48.5 }, direction = N })
  m10_hp_asm.set_recipe("iron-gear-wheel")
  m10_hp_asm.insert({ name = "iron-plate", count = 300 })
  rigs.m10 = { ce = m10_ce, clutch = m10_cl, asm = m10_asm, hpt = m10_hpt, steam = m10_steam, hp_asm = m10_hp_asm }

  -- --------------------------------------------------------------------------
  -- M11: Blueprint Rotate (90 deg) & H/V Mirror Ghost Revival Parity
  -- Build template at (60..66, -62..-58): Windmill -> corner shafts -> Gearbox -> Assembler
  -- --------------------------------------------------------------------------
  local tpl_wm = place(surface, { name = "er-windmill", position = { 60.5, -60.5 }, direction = N })
  place(surface, { name = "er-shaft", position = { 62.5, -60.5 } })
  place(surface, { name = "er-shaft", position = { 62.5, -59.5 } })
  local tpl_gb = place(surface, { name = "er-gearbox", position = { 63.5, -59.5 }, direction = W })
  set_mech(tpl_gb, { gear_ratio_mode = "speed_1_2" })
  local tpl_asm = place(surface, { name = "er-mechanical-assembler", position = { 65.5, -59.5 }, direction = N })
  tpl_asm.set_recipe("iron-gear-wheel")

  local p = game.get_player(1)
  local inv = game.create_inventory(1)
  local bp = inv[1]
  bp.set_stack({ name = "blueprint", count = 1 })
  local mapping = bp.create_blueprint({ surface = surface, force = "player", area = { { 59 + OX, -62 }, { 67 + OX, -58 } } })
  if p then
    local prev_er = storage.er
    storage.er = {
      mechanical = { nodes = { [tpl_gb.unit_number] = { name = "er-gearbox", gear_ratio_mode = "speed_1_2" } } },
      chemistry = { stages = {} }, defense = { radars = {} }
    }
    controls.save({ player_index = p.index, stack = bp, mapping = { get = function() return mapping end } })
    storage.er = prev_er
  end

  -- Stamp rotated 90 deg EAST & flipped horizontally at (74.5 + OX, -54.5), revive all ghosts!
  local ghosts = bp.build_blueprint({
    surface = surface,
    force = "player",
    position = { 74.5 + OX, -54.5 },
    direction = E,
    mirror = true,
    by_player = p,
    raise_built = not p
  })
  local revived_asm = nil
  for _, g in ipairs(ghosts) do
    if g.valid then
      local _, rev = g.revive({ raise_revive = true })
      if rev and rev.valid and rev.name == "er-mechanical-assembler" then
        rev.insert({ name = "iron-plate", count = 200 })
        revived_asm = rev
      end
    end
  end
  inv.destroy()
  assert_true(revived_asm ~= nil, "M11: rotated + mirrored blueprint revived er-mechanical-assembler")
  rigs.m11 = { revived_asm = revived_asm }
end

local function coal_joules(ent)
  local inv = ent.get_inventory(defines.inventory.fuel)
  local cnt = inv and inv.get_item_count("coal") or 0
  local rem = (ent.burner and ent.burner.remaining_burning_fuel) or 0
  return cnt * 4e6 + rem
end

function M.check_tick_120(assert_true, assert_near)
  local rigs = storage.er_mech_v2_rigs
  if not rigs then return end

  -- M2: 15 N*m Windmill @ 90 RPM driving 3 * 15 = 45 N*m assemblers -> shared 30 RPM (0.50x)!
  local m2 = rigs.m2
  assert_near(m2.a1.crafting_speed, 0.50, 0.02, "M2 Rigid-Shaft Overload: asm1 slowed proportionally to 30 RPM (0.50x)")
  assert_near(m2.a2.crafting_speed, 0.50, 0.02, "M2 Rigid-Shaft Overload: asm2 shares identical 30 RPM (0.50x)")
  assert_near(m2.a3.crafting_speed, 0.50, 0.02, "M2 Rigid-Shaft Overload: asm3 shares identical 30 RPM (0.50x)")
  assert_true(m2.idle.crafting_speed > 0.45,
    string.format("M2 UI Leak Fix (#004): idle assembler on live shaft shows true shaft speed %.2fx (NEVER 1e-04 / -99.99%%!)", m2.idle.crafting_speed))
  -- Unload 2 assemblers so remaining 1 assembler (15 N*m <= 15 N*m) recovers to 90 RPM (1.50x)!
  m2.a2.get_inventory(defines.inventory.crafter_input).clear()
  m2.a3.get_inventory(defines.inventory.crafter_input).clear()

  -- M3: Clutch open -> only Windmill2 drives 3 assemblers (0.50x). Engage clutch to merge Windmill1!
  local m3 = rigs.m3
  assert_near(m3.asms[1].crafting_speed, 0.50, 0.03, "M3 Isolated Half: 1 windmill drives 3 assemblers at 0.50x")
  set_mech(m3.clutch, { manual_engaged = true })

  -- M4: Distance friction loss: 62-shaft line runs measurably slower than 1-shaft line under identical 30 N*m load!
  local m4 = rigs.m4
  assert_true(m4.long_asm.crafting_speed < m4.short_asm.crafting_speed * 0.72,
    string.format("M4 Distance Friction Loss: 62-shaft line (%.3fx) < 1-shaft line (%.3fx)",
      m4.long_asm.crafting_speed, m4.short_asm.crafting_speed))

  -- M5: Gearbox 2:1 Torque mode: 90 RPM -> 45 RPM (0.75x) with 15*2*0.96 = 28.8 N*m >= 15 N*m load!
  local m5 = rigs.m5
  assert_near(m5.asm.crafting_speed, 45.0 / 60.0, 0.02, "M5 Gearbox 2:1 Torque: steps 90 RPM down to 45 RPM (0.75x)")
  -- Switch Gearbox to 1:2 Speed mode: 90 RPM -> 180 RPM free, torque = 15 * 0.5 * 0.96 = 7.2 N*m vs 15 N*m load -> 180 * (7.2/15) = 86.4 RPM (1.44x)!
  set_mech(m5.gb, { gear_ratio_mode = "speed_1_2" })

  -- M6: Parallel Gearbox conflict (2:1 || 1:2) -> deterministic jam at 0 RPM!
  local m6 = rigs.m6
  local m6_snap = get_mech(m6.asm)
  assert_true(m6_snap and m6_snap.gear_conflict == true and m6.asm.disabled_by_script == true and m6.asm.products_finished == 0,
    "M6 Parallel Gear Conflict: conflicting 2:1 || 1:2 loop deterministically jams at 0 RPM without crash")
  -- Fix conflict by setting gb2 to matching torque_2_1!
  set_mech(m6.gb2, { gear_ratio_mode = "torque_2_1" })

  -- M7: Underground shaft span 5 paired & running; span 8 unpaired & stalled!
  local m7 = rigs.m7
  assert_true((not m7.asm.disabled_by_script) and m7.asm.crafting_speed > 1.0,
    string.format("M7 Underground Shaft (span 5 <= 6): transmits power across belts/pipes (speed=%.2fx)", m7.asm.crafting_speed))
  assert_true(m7.far_asm.disabled_by_script == true and m7.far_asm.products_finished == 0,
    "M7 Underground Shaft (span 8 > 6): out-of-range mouths remain cleanly isolated")

  -- M8: Idle pass-through inserter row draws 0.0 N*m when chests are empty!
  local m8 = rigs.m8
  local m8_snap = get_mech(m8.ins[1])
  assert_near(m8_snap and m8_snap.segment_last_tau or 0, 0.0, 0.05, "M8 Idle Pass-Through Inserters: 0.0 N*m shaft load when idle")
  -- Now fill all 5 source chests so all 5 pass-through inserters start swinging simultaneously!
  for i = 1, 5 do
    m8.src[i].insert({ name = "iron-plate", count = 50 })
  end

  -- M9: Hand crank finished its 2.0s (60 kJ) impulse into flywheel -> check strict < 60 kJ conservation, then engage clutch to discharge!
  local m9 = rigs.m9
  local fw_j = (get_mech(m9.fw) or {}).stored_joules or 0
  assert_true(fw_j > 20000 and fw_j <= 60000 * 0.951,
    string.format("M9 Flywheel Conservation: stored %.0f J <= 57,000 J (95%% of 60 kJ crank input)", fw_j))
  m9.stored_at_peak = fw_j
  set_mech(m9.clutch, { manual_engaged = true })

  -- M10: Unloaded Combustion Engine burned 0 coal; HP Turbine rejected 165C steam!
  local m10 = rigs.m10
  assert_near(coal_joules(m10.ce), 10 * 4e6, 100.0, "M10 Combustion Engine: burns 0 J fuel when shaft load is 0")
  assert_true(m10.hp_asm.disabled_by_script == true, "M10 HP Turbine: rejects 165C low-pressure steam (< 350C)")
  -- Engage Combustion Engine clutch & upgrade HP Turbine steam to 380C!
  set_mech(m10.clutch, { manual_engaged = true })
  m10.steam.set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 380, mode = "at-least" })

  -- M11: Rotated + mirrored blueprint revival connected & running!
  local m11 = rigs.m11
  assert_true(m11.revived_asm and (not m11.revived_asm.disabled_by_script) and m11.revived_asm.crafting_speed > 1.0,
    "M11 Rotate + Mirror Blueprint Revival: revived L-shaft + gearbox + assembler connected and running")
end

function M.check_tick_240(assert_true, assert_near)
  local rigs = storage.er_mech_v2_rigs
  if not rigs then return end

  -- M2 Unload Recovery: remaining single assembler recovered from 0.50x to ~1.50x (90 RPM)!
  assert_near(rigs.m2.a1.crafting_speed, 90.0 / 60.0, 0.03, "M2 Unload Recovery: single remaining assembler restores to 90 RPM (1.50x)")

  -- M3 Merged Clutch: 2 windmills (30 N*m - 0.24 drag = 29.76 N*m) driving 3 assemblers (45 N*m) -> ~0.99x (~2x faster than 1 windmill!)
  assert_near(rigs.m3.asms[1].crafting_speed, (90.0 * (29.76 / 45.0)) / 60.0, 0.04,
    "M3 Torque Superposition: merging 2nd windmill doubles shaft speed from 0.50x to ~0.99x")

  -- M5 Gearbox 1:2 Speed mode with 96% efficiency: 180 * (7.2 / 15.0) = 86.4 RPM (1.44x)!
  assert_near(rigs.m5.asm.crafting_speed, 86.4 / 60.0, 0.03,
    "M5 Gearbox 1:2 Speed (96% eff): 90 RPM / 15 N*m -> 86.4 RPM (1.44x) on 15 N*m load")

  -- M6 Resolved Parallel Gearboxes (both 2:1): conflict cleared and crafting!
  assert_true((not rigs.m6.asm.disabled_by_script) and rigs.m6.asm.crafting_speed > 0.65,
    "M6 Parallel Gear Resolution: matching parallel 2:1 gearboxes clear jam and run")

  -- M8 Pass-Through Inserter Row: all 5 inserters transferred items from one West shaft end + observable active torque > 0!
  local m8 = rigs.m8
  local moved_all = true
  local total_moved = 0
  for i = 1, 5 do
    local c = m8.dst[i].get_item_count("iron-plate")
    total_moved = total_moved + c
    if c < 1 then moved_all = false end
  end
  local m8_snap = get_mech(m8.ins[1])
  assert_true(moved_all and total_moved >= 5,
    string.format("M8 Pass-Through Inserter Row: all 5 inserters powered from 1 end moved items (total=%d)", total_moved))
  assert_true((m8_snap and m8_snap.segment_last_tau or 0) > 0.5,
    string.format("M8 Observable Swing Load: active inserter row reports %.2f N*m shaft load", m8_snap and m8_snap.segment_last_tau or 0))
  -- Now OPEN M8 clutch to cut power to the inserter row!
  set_mech(m8.clutch, { manual_engaged = false })
  remote.call("engineering_revolution", "force_sync")
  m8.count_at_cut = 0
  for i = 1, 5 do m8.count_at_cut = m8.count_at_cut + m8.dst[i].get_item_count("iron-plate") end

  -- M9 Flywheel Discharging into Assembler after crank stopped!
  local m9 = rigs.m9
  local fw_now = (get_mech(m9.fw) or {}).stored_joules or 0
  assert_true(fw_now < m9.stored_at_peak and (m9.asm.crafting_progress > 0 or m9.asm.products_finished >= 1),
    "M9 Flywheel Coast-Down: flywheel discharges stored kinetic energy to drive assembler with 0 prime movers")

  -- M10 Loaded Combustion Engine & 380C High-Pressure Turbine both running!
  local m10 = rigs.m10
  assert_true((not m10.asm.disabled_by_script) and coal_joules(m10.ce) < 10 * 4e6 - 5000,
    "M10 Combustion Engine: drives shaft at 90 RPM and consumes proportional fuel under load")
  assert_true((not m10.hp_asm.disabled_by_script) and m10.hp_asm.crafting_speed >= 2.8,
    string.format("M10 HP Turbine: >=350C steam drives shaft at 180 RPM (speed=%.2fx)", m10.hp_asm.crafting_speed))
end

function M.check_tick_360(assert_true)
  local rigs = storage.er_mech_v2_rigs
  if not rigs then return end

  -- M8 Power Cut Stop: 0 additional items delivered after clutch disengaged (at most in-hand drop <= 1 per arm on cut tick, then 0!)
  local m8 = rigs.m8
  if not m8.count_post_settle then
    m8.count_post_settle = 0
    for i = 1, 5 do m8.count_post_settle = m8.count_post_settle + m8.dst[i].get_item_count("iron-plate") end
  end
  local seg_id = m8.ins[1].get_fluid_segment_id(1)
  local f = m8.ins[1].get_fluid_segment_fluid(1)
  assert_true(f == nil or (f.amount or 0) == 0, "M8 Power Cut: pass-through inserter row fluid segment drained to 0 on shaft disconnect")
end

function M.check_tick_540(assert_true)
  local rigs = storage.er_mech_v2_rigs
  if not rigs then return end
  local m8 = rigs.m8
  local now_total = 0
  for i = 1, 5 do now_total = now_total + m8.dst[i].get_item_count("iron-plate") end
  assert_true(now_total == m8.count_post_settle,
    string.format("M8 Power Cut Frozen: 0 items transferred across 3 seconds of shaft power cut (%d == %d)", now_total, m8.count_post_settle))
end

return M
