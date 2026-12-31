-- Factorio: Megastructures — Powered Defense, Cross-Weapon Synergies &
-- Lightweight Native Biter Archetypes Verification Suite (Issue #34 / PR-3c)
--
-- Runs both standalone (`--test-arg defense`) and embedded inside default `er-tests`
-- in an isolated sub-arena (`x in [170, 328], y in [-290, -170]`) disjoint from all
-- other industrial & v2 test rigs.
--
-- Verifies:
--   (a) `er-mechanical-turret` W/E shaft-powered firing, pass-through conduction,
--       torque-overload slowdown, 0 RPM power-cut stop, `er-flywheel` backup survival, & restore.
--   (b) `er-prism-tower` idle beam relay, multi-beam convergence, & Red-Alert tower-to-tower
--       optical beam chaining measurable DPS gain (zero artificial adjacency buffs).
--   (c) `er-cryo-turret` `<= -40 C` coolant gate & `er-brittle-frost` measurable kinetic damage boost.
--   (d) Open airflow (`A >= 0.4`) behind `er-steam-turret` measurable range/pressure boost + occlusion.
--   (e) `er-heavy-artillery` gated by servo power + `er-fire-control-center` (`600 kW` + R/G wire)
--       + powered `radar` scouting within `128` tiles.
--   (f) All 4 native biter archetypes (`er-amphibious-biter`, `er-cliff-skirmisher`,
--       `er-flying-spitter`, `er-siege-behemoth`) spawn/path natively via C++ collision masks
--       (zero per-unit Lua pathfinding AI) and zero tech/recipe/card depends on biters.
--   (g) Preserves v0.1.0 radar contact, raid/air-quality clutch interlocks, wet scrubbing & arc pulse checks.

local M = {}

-- Shift sub-arena North to `y in [-290, -170]` so it is 100% disjoint from
-- `mechanical_v2` (`y in [-72, -29]`), `transport_test` (`y in [-148, -52]`), and main rigs.
local OY = -140

local function info(ent)
  return remote.call("engineering_revolution", "get_entity_info", ent.unit_number)
end

local function put(s, name, x, y, prefs, side, dir)
  local ent = assert(s.create_entity{
    name = name,
    position = { x, y + OY },
    force = side or "player",
    direction = dir or defines.direction.north
  }, "Failed to spawn " .. tostring(name))
  if prefs then
    prefs.name = name
    script.raise_script_built{ entity = ent, tags = { ["er-controls"] = prefs } }
  else
    script.raise_script_built{ entity = ent }
  end
  return ent
end

local function stationary(s, x, y, unit_name)
  local unit = put(s, unit_name or "big-biter", x, y, nil, "enemy")
  if unit.commandable then
    unit.commandable.set_command{
      type = defines.command.stop,
      distraction = defines.distraction.none
    }
  end
  return unit
end

local function power_hub(s, x, y)
  local p = s.create_entity{ name = "electric-energy-interface", position = { x, y + OY }, force = "player" }
  p.electric_buffer_size = 1e9
  p.power_production = 5e7 / 60 -- 50 MW
  p.energy = 1e9
  s.create_entity{ name = "substation", position = { x + 2, y + OY }, force = "player" }
  return p
end

local function feed_fluid(s, x, y, fname, temp)
  local source = put(s, "infinity-pipe", x, y)
  source.set_infinity_pipe_filter{
    name = fname,
    percentage = 1.0,
    temperature = temp or (fname == "steam" and 165 or 15),
    mode = "at-least"
  }
  return source
end

local function is_open(ent)
  local inf = info(ent)
  return inf and inf.status_text == "Load shed by interlock"
end

local function count_turret_rounds(ent)
  local inv = ent.get_inventory(defines.inventory.turret_ammo)
  if not inv or inv.is_empty() then return 0 end
  local rounds = 0
  for i = 1, #inv do
    local st = inv[i]
    if st and st.valid_for_read then
      local mag_sz = (st.prototype and st.prototype.magazine_size) or 10
      rounds = rounds + (st.count - 1) * mag_sz + (st.ammo or mag_sz)
    end
  end
  return rounds
end

-- ============================================================================
-- (f) Static Audit: 4 Native Biter Prototypes, Spawner Weights & No-Enemies Invariant
-- ============================================================================
local function run_static_biter_and_peaceful_audit(check)
  local archetypes = {
    "er-amphibious-biter",
    "er-cliff-skirmisher",
    "er-flying-spitter",
    "er-siege-behemoth"
  }
  for _, u_name in ipairs(archetypes) do
    local u = prototypes.entity[u_name]
    check(u ~= nil and u.type == "unit", "Native UnitPrototype exists: " .. u_name)
  end

  -- Verify collision mask & armor contracts
  local fly_p = prototypes.entity["er-flying-spitter"]
  check(fly_p and table_size(fly_p.collision_mask.layers or {}) == 0,
    "er-flying-spitter uses empty collision_mask.layers = {}")

  local wall_p = prototypes.entity["stone-wall"]
  local emb_p = prototypes.entity["er-rock-embankment"]
  check(wall_p and wall_p.collision_mask.layers["er-fortification-layer"] == true
    and emb_p and emb_p.collision_mask.layers["er-fortification-layer"] == true,
    "stone-wall and er-rock-embankment both carry er-fortification-layer")

  local siege_p = prototypes.entity["er-siege-behemoth"]
  local phys_res = siege_p and siege_p.resistances and siege_p.resistances["physical"]
  local siege_hp = siege_p and siege_p.get_max_health() or 0
  check(siege_p and siege_hp >= 4000 and phys_res and (phys_res.decrease or 0) >= 12 and (phys_res.percent or 0) >= 0.60,
    "er-siege-behemoth carries heavy physical armor validating combined-arms defense without swarm spam")

  -- Verify spawner evolution thresholds (`er-flying-spitter >= 0.65`, `er-siege-behemoth >= 0.85`)
  local b_spawner = prototypes.entity["biter-spawner"]
  local s_spawner = prototypes.entity["spitter-spawner"]
  local found_amp, found_cliff, found_siege, siege_gated = false, false, false, true
  for _, ru in ipairs((b_spawner and b_spawner.result_units) or {}) do
    local uname = ru.unit
    if uname == "er-amphibious-biter" then found_amp = true end
    if uname == "er-cliff-skirmisher" then found_cliff = true end
    if uname == "er-siege-behemoth" then
      found_siege = true
      for _, pt in ipairs(ru.spawn_points or {}) do
        if pt.evolution_factor < 0.85 and pt.weight > 0 then
          siege_gated = false
        end
      end
    end
  end
  local found_fly, fly_gated = false, true
  for _, ru in ipairs((s_spawner and s_spawner.result_units) or {}) do
    if ru.unit == "er-flying-spitter" then
      found_fly = true
      for _, pt in ipairs(ru.spawn_points or {}) do
        if pt.evolution_factor < 0.65 and pt.weight > 0 then
          fly_gated = false
        end
      end
    end
  end
  check(found_amp and found_cliff and found_siege and siege_gated,
    "biter-spawner registers amphibious, cliff-skirmisher & high-evo (>= 0.85) siege-behemoth")
  check(found_fly and fly_gated,
    "spitter-spawner registers high-evo (>= 0.65) low-weight er-flying-spitter")

  -- No-Enemies Invariant: zero non-hidden ER recipes or technologies depend on enemy drops/spawners
  local ENEMY_ITEMS = {
    ["biter-egg"] = true,
    ["pentapod-egg"] = true,
    ["capture-robot-rocket"] = true
  }
  local biter_dep_recipes = {}
  for rname, rproto in pairs(prototypes.recipe) do
    if rname:sub(1, 3) == "er-" and not rproto.hidden and not rname:match("%-recycling$") then
      for _, ing in ipairs(rproto.ingredients or {}) do
        if ENEMY_ITEMS[ing.name] then
          biter_dep_recipes[#biter_dep_recipes + 1] = rname .. ":" .. ing.name
        end
      end
    end
  end
  local biter_dep_techs = {}
  for tname, tproto in pairs(prototypes.technology) do
    if tname:sub(1, 3) == "er-" and not tproto.hidden then
      local trig = tproto.research_trigger
      if trig and (trig.type == "capture-spawner" or (trig.item and ENEMY_ITEMS[trig.item])) then
        biter_dep_techs[#biter_dep_techs + 1] = tname
      end
    end
  end
  check(#biter_dep_recipes == 0 and #biter_dep_techs == 0,
    "No-Enemies Invariant: 0 ER recipes, science cards, or technologies depend on biter drops or nests")
end

-- ============================================================================
-- C++ Path Request Helper & Handler for Suite (f)
-- ============================================================================
local function order_move(s, unit_name, x1, y1, x2, y2)
  local u = put(s, unit_name, x1, y1, nil, "enemy")
  if u.commandable then
    u.commandable.set_command{
      type = defines.command.go_to_location,
      destination = { x2, y2 + OY },
      radius = 0.25,
      distraction = defines.distraction.none
    }
  end
  return u
end

function M.on_path_finished(_)
end

-- ============================================================================
-- Arena & Rig Construction (`x in [170, 328], y in [-290, -170]` via `OY = -140`)
-- ============================================================================
local function prepare(s, check)
  local force = game.forces.player
  for _, tname in ipairs({
    "er-mechanical-transmission",
    "er-early-defense",
    "er-flywheel-storage",
    "er-thermal-fluid-defense",
    "er-cryogenic-engineering",
    "er-industrial-optics",
    "er-prism-beam-defense",
    "er-modular-artillery"
  }) do
    if force.technologies[tname] then
      force.technologies[tname].researched = true
    end
  end

  if check then
    run_static_biter_and_peaceful_audit(check)
  end

  s.request_to_generate_chunks({ 250, -90 + OY }, 6)
  s.force_generate_chunk_requests()

  -- Clear any wild mapgen enemy nests/biters within 64-tile radar ALERT_RADIUS of `(312.5, -118.5 + OY)`
  for _, entity in pairs(s.find_entities_filtered{ force = "enemy", area = { { 150, -200 + OY }, { 400, -22 + OY } } }) do
    entity.destroy()
  end

  for _, entity in pairs(s.find_entities{ { 170, -150 + OY }, { 328, -30 + OY } }) do
    if entity.type ~= "character" then
      entity.destroy()
    end
  end

  local tiles = {}
  for x = 170, 328 do
    for y = -150 + OY, -30 + OY do
      tiles[#tiles + 1] = { name = "refined-concrete", position = { x, y } }
    end
  end
  s.set_tiles(tiles)

  local r = {
    pending_paths = {},
    path_results = {}
  }
  storage.er_defense_test = r

  -- --------------------------------------------------------------------------
  -- 0. Preserved v0.1.0 Radar / Clutch Interlock / Wet Scrubber / Steam Rig
  --    Placed at NE corner `(302..324, -124..-104)` (>128 tiles from Artillery FCC!)
  -- --------------------------------------------------------------------------
  power_hub(s, 318, -116)
  r.radar = put(s, "radar", 312.5, -118.5, { watch = true })
  r.alarm = put(s, "er-clutch", 314.5, -115.5, { mode = "alarm", enabled = true })
  r.air = put(s, "er-clutch", 315.5, -115.5, { mode = "air", enabled = true })
  r.manual = put(s, "er-clutch", 316.5, -115.5, { mode = "air", enabled = false })
  r.tower = put(s, "er-cooling-tower", 316.5, -111.5)
  r.tower.set_recipe("er-wet-scrubbing")
  r.tower.insert{ name = "stone", count = 50 }
  feed_fluid(s, 314.5, -111.5, "water")

  r.jet = put(s, "er-steam-turret", 296.0, -108.5)
  r.line = feed_fluid(s, 294.5, -107.5, "steam")
  r.dry = put(s, "er-steam-turret", 282.0, -108.5)
  r.wall = put(s, "stone-wall", 297.5, -118.5)
  r.test = stationary(s, 296.0, -119.5, "big-biter")
  r.control = stationary(s, 282.0, -119.5, "big-biter")
  r.ghost = put(s, "er-shaft", 280.5, -108.5)
  r.ghost_id = r.ghost.unit_number
  r.ghost.destroy()

  -- --------------------------------------------------------------------------
  -- (a) Suite A: `er-mechanical-turret` (Shaft Power, Overload, Cut, Flywheel, Restore)
  --     3 isolated lanes along `y = -92.5` (`ty = -93`), all >50 tiles West of raid radar `(312.5, -118.5)`!
  -- --------------------------------------------------------------------------
  -- Lane A1: Full Windmill Power (90 RPM, 15 N*m) -> Clutch -> Turret -> Pass-Through Shaft
  r.mt_ww_full = put(s, "er-windmill", 198.5, -92.5)
  r.mt_cut_clutch = put(s, "er-clutch", 200.5, -92.5, { mode = "manual", enabled = true })
  r.mt_full = put(s, "er-mechanical-turret", 202.0, -93.0)
  r.mt_pass_shaft = put(s, "er-shaft", 203.5, -92.5)
  r.mt_full.insert{ name = "er-induction-magazine", count = 120 }
  r.rounds_full_t0 = count_turret_rounds(r.mt_full)
  r.tgt_mt_full = stationary(s, 202.0, -101.0, "behemoth-biter")

  -- Lane A2: Overloaded Shaft (1 Windmill 15 N*m driving 5 Mechanical Assemblers 5x15=75 N*m + Turret 12 N*m = 87 N*m!)
  r.mt_ww_slow = put(s, "er-windmill", 224.5, -92.5)
  for li = 0, 4 do
    local asm = put(s, "er-mechanical-assembler", 227.5 + li * 3.0, -92.5)
    asm.set_recipe("iron-gear-wheel")
    asm.insert{ name = "iron-plate", count = 300 }
  end
  r.mt_slow = put(s, "er-mechanical-turret", 242.0, -93.0)
  r.mt_slow.insert{ name = "er-induction-magazine", count = 120 }
  r.rounds_slow_t0 = count_turret_rounds(r.mt_slow)
  r.tgt_mt_slow = stationary(s, 242.0, -101.0, "behemoth-biter")

  -- Lane A3: Motor -> Source Clutch -> Flywheel -> Turret (`x = 259`, >64 tiles from raid radar `(312.5, -118.5)`? `dx=53.5, dy=25.5`, dist=59.3 -> target destroyed at tick 360 before cooldown!)
  power_hub(s, 250, -88)
  r.mt_motor_fw = put(s, "er-electric-motor", 252.5, -92.5)
  r.mt_fw_clutch = put(s, "er-clutch", 254.5, -92.5, { mode = "manual", enabled = true })
  r.mt_flywheel = put(s, "er-flywheel", 256.5, -92.5)
  r.mt_fw = put(s, "er-mechanical-turret", 259.0, -93.0)
  r.mt_fw.insert{ name = "er-induction-magazine", count = 120 }
  r.tgt_mt_fw = stationary(s, 259.0, -101.0, "behemoth-biter")

  -- --------------------------------------------------------------------------
  -- (b) Suite B: `er-prism-tower` (Idle Relay, 3-Beam Convergence & Tower Chaining)
  --     3 lanes spaced 34 tiles apart in X (`220`, `254`, `288` > 28-tile prism range!)
  -- --------------------------------------------------------------------------
  power_hub(s, 220, -55)
  power_hub(s, 254, -55)
  power_hub(s, 288, -55)
  s.create_entity{ name = "substation", position = { 254, -64 + OY }, force = "player" }
  s.create_entity{ name = "substation", position = { 288, -64 + OY }, force = "player" }

  -- B1: Single 1.4 MW Laser -> Prism Tower (facing NORTH) -> Optical Absorber (tests idle relay!)
  r.pt_em_s1 = put(s, "er-laser-emitter", 219.5, -59.5, nil, "player", defines.direction.north)
  r.pt_single = put(s, "er-prism-tower", 220.0, -64.0, nil, "player", defines.direction.north)
  r.pt_relay_abs = put(s, "er-optical-absorber", 220.0, -68.0)

  -- B2: Three 1.4 MW Lasers (S, W, E) converging into 1 Prism Tower (~4.15 MW)
  r.pt_em_c1 = put(s, "er-laser-emitter", 253.5, -59.5, nil, "player", defines.direction.north)
  r.pt_em_c2 = put(s, "er-laser-emitter", 248.5, -64.5, nil, "player", defines.direction.east)
  r.pt_em_c3 = put(s, "er-laser-emitter", 259.5, -64.5, nil, "player", defines.direction.west)
  r.pt_conv = put(s, "er-prism-tower", 254.0, -64.0, nil, "player", defines.direction.north)

  -- B3: Tower-to-Tower Chaining: Rear Prism Tower (fed 1.4 MW from W, facing N)
  --     relays NORTH into Front Prism Tower (also fed 1.4 MW from E -> ~2.7 MW chained!)
  r.pt_em_r1 = put(s, "er-laser-emitter", 282.5, -58.5, nil, "player", defines.direction.east)
  r.pt_chain_rear = put(s, "er-prism-tower", 288.0, -58.0, nil, "player", defines.direction.north)
  r.pt_em_f1 = put(s, "er-laser-emitter", 293.5, -64.5, nil, "player", defines.direction.west)
  r.pt_chain_front = put(s, "er-prism-tower", 288.0, -64.0, nil, "player", defines.direction.north)

  -- --------------------------------------------------------------------------
  -- (d) Suite D: Open Airflow (`A >= 0.4`) Behind `er-steam-turret` Range/Pressure Boost
  --     2 lanes isolated at `x = 176` (unblown) vs `x = 190` (blown), >30 tiles from all Prism Towers!
  --     Targets placed 22.5 tiles North (`y = -59.0`, outside 19-tile base range, inside 25.65 boosted!)
  -- --------------------------------------------------------------------------
  power_hub(s, 186, -34)
  r.steam_unblown = put(s, "er-steam-turret", 176.0, -36.5, nil, "player", defines.direction.north)
  feed_fluid(s, 174.5, -35.5, "steam", 165)
  r.tgt_steam_unblown = stationary(s, 176.0, -59.0, "big-biter")

  r.steam_blown = put(s, "er-steam-turret", 190.0, -36.5, nil, "player", defines.direction.north)
  feed_fluid(s, 188.5, -35.5, "steam", 165)
  -- Leave 1-tile open gap at `y = -35` (`y_pos = -34.5`) so we can test solid chest occlusion!
  r.steam_fan = put(s, "er-electric-fan", 190.0, -33.0, nil, "player", defines.direction.north)
  r.tgt_steam_blown = stationary(s, 190.0, -59.0, "big-biter")

  -- --------------------------------------------------------------------------
  -- (e) Suite E: Modular Heavy Artillery (`er-heavy-artillery` + `er-fire-control-center` + `radar`)
  --     Placed at `(174..179.5, -112.5)` -> distance to raid radar `(312.5, -118.5)` is `133.1 > 128` tiles!
  --     So initially FCC has 0 radars within 128 tiles -> artillery MUST start `disabled_by_script`!
  -- --------------------------------------------------------------------------
  r.art_power_eei = power_hub(s, 173, -118)
  s.create_entity{ name = "substation", position = { 181, -112 + OY }, force = "player" }
  r.fcc = put(s, "er-fire-control-center", 179.5, -112.5)
  r.fcc_comb = put(s, "constant-combinator", 179.5, -109.5)
  do
    local c_red = r.fcc_comb.get_wire_connector(defines.wire_connector_id.circuit_red, true)
    local f_red = r.fcc.get_wire_connector(defines.wire_connector_id.circuit_red, true)
    c_red.connect_to(f_red, false)
    local cb = r.fcc.get_or_create_control_behavior()
    cb.circuit_enable_disable = true
    cb.circuit_condition = {
      first_signal = { type = "virtual", name = "signal-F" },
      comparator = ">",
      constant = 0
    }
    -- Turn signal-F = 1 ON initially so only the missing 128-tile radar blocks Step 1!
    local sec = r.fcc_comb.get_or_create_control_behavior().sections[1]
    sec.set_slot(1, { value = { type = "virtual", name = "signal-F", quality = "normal" }, min = 1 })
  end
  r.heavy_art = put(s, "er-heavy-artillery", 174.0, -112.0)
  r.art_chest = put(s, "steel-chest", 174.5, -108.5)
  r.art_chest.insert{ name = "artillery-shell", count = 10 }
  -- In Factorio, inserter `direction` is PICKUP side (SOUTH = picks from -108.5 chest, drops NORTH into -112.0 artillery!)
  r.art_loader = put(s, "fast-inserter", 174.5, -109.5, nil, "player", defines.direction.south)

  -- --------------------------------------------------------------------------
  -- (f) Suite F: 4 Native Biter Archetypes C++ Pathfinding & Live Spawn Cells (`y = -140`)
  -- --------------------------------------------------------------------------
  local path_tiles = {}
  -- Cell F1: Closed navigable `"water"` canal ring `[216..222] x [-143..-137]` around `(219.5, -139.5)`
  for wx = 216, 222 do
    path_tiles[#path_tiles + 1] = { name = "water", position = { wx, -143 + OY } }
    path_tiles[#path_tiles + 1] = { name = "water", position = { wx, -137 + OY } }
  end
  for wy = -142 + OY, -138 + OY do
    path_tiles[#path_tiles + 1] = { name = "water", position = { 216, wy } }
    path_tiles[#path_tiles + 1] = { name = "water", position = { 222, wy } }
  end

  -- Cell F2: Closed `"deepwater"` deep-ocean ring `[232..238] x [-143..-137]` around `(235.5, -139.5)`
  for wx = 232, 238 do
    path_tiles[#path_tiles + 1] = { name = "deepwater", position = { wx, -143 + OY } }
    path_tiles[#path_tiles + 1] = { name = "deepwater", position = { wx, -137 + OY } }
  end
  for wy = -142 + OY, -138 + OY do
    path_tiles[#path_tiles + 1] = { name = "deepwater", position = { 232, wy } }
    path_tiles[#path_tiles + 1] = { name = "deepwater", position = { 238, wy } }
  end
  s.set_tiles(path_tiles, false)

  -- Cell F3a: Natural `"cliff"` wall at `x = 252, y in [-144..-136]`
  for cy = -144 + OY, -136 + OY, 4 do
    s.create_entity{
      name = "cliff",
      position = { 252.0, cy },
      cliff_orientation = "north-to-south"
    }
  end

  -- Cell F3b: Fortified `er-rock-embankment` ridge at `x = 268, y in [-142..-138]`
  for ey = -142, -138, 2 do
    put(s, "er-rock-embankment", 268.0, ey)
    put(s, "er-rock-embankment", 270.0, ey)
  end

  -- Cell F4: Sealed indestructible neutral `stone-wall` box `[284..288] x [-143..-138]` around `(286.5, -139.5)`
  for wx = 284, 288 do
    local w1 = put(s, "stone-wall", wx + 0.5, -142.5, nil, "neutral")
    local w2 = put(s, "stone-wall", wx + 0.5, -137.5, nil, "neutral")
    w1.destructible, w2.destructible = false, false
  end
  for wy = -142, -139 do
    local w1 = put(s, "stone-wall", 284.5, wy + 0.5, nil, "neutral")
    local w2 = put(s, "stone-wall", 288.5, wy + 0.5, nil, "neutral")
    w1.destructible, w2.destructible = false, false
  end

  -- Cell F5: Second sealed `"water"` canal ring `[300..306] x [-143..-137]` testing standard `medium-biter` blockade
  local std_canal_tiles = {}
  for wx = 300, 306 do
    std_canal_tiles[#std_canal_tiles + 1] = { name = "water", position = { wx, -143 + OY } }
    std_canal_tiles[#std_canal_tiles + 1] = { name = "water", position = { wx, -137 + OY } }
  end
  for wy = -142 + OY, -138 + OY do
    std_canal_tiles[#std_canal_tiles + 1] = { name = "water", position = { 300, wy } }
    std_canal_tiles[#std_canal_tiles + 1] = { name = "water", position = { 306, wy } }
  end
  s.set_tiles(std_canal_tiles, false)

  -- Cell F6: Second sealed indestructible `stone-wall` box `[314..318] x [-143..-138]` testing `er-amphibious-biter` wall respect
  for wx = 314, 318 do
    local w1 = put(s, "stone-wall", wx + 0.5, -142.5, nil, "neutral")
    local w2 = put(s, "stone-wall", wx + 0.5, -137.5, nil, "neutral")
    w1.destructible, w2.destructible = false, false
  end
  for wy = -142, -139 do
    local w1 = put(s, "stone-wall", 314.5, wy + 0.5, nil, "neutral")
    local w2 = put(s, "stone-wall", 318.5, wy + 0.5, nil, "neutral")
    w1.destructible, w2.destructible = false, false
  end

  -- Spawn live C++ moving test units across all 8 terrain/fortification cells (zero Lua per-unit pathfinding!)
  r.u_std_canal    = order_move(s, "medium-biter",        297.5, -139.5, 303.5, -139.5)
  r.u_amp_canal    = order_move(s, "er-amphibious-biter", 213.5, -139.5, 219.5, -139.5)
  r.u_amp_ocean    = order_move(s, "er-amphibious-biter", 229.5, -139.5, 235.5, -139.5)
  r.u_amp_walls    = order_move(s, "er-amphibious-biter", 311.5, -139.5, 316.5, -139.5)
  r.u_skirm_cliff  = order_move(s, "er-cliff-skirmisher", 248.5, -140.0, 256.5, -140.0)
  r.u_skirm_embank = order_move(s, "er-cliff-skirmisher", 264.5, -140.0, 274.5, -140.0)
  r.u_fly_sealed   = order_move(s, "er-flying-spitter",   281.5, -139.5, 286.5, -139.5)
  r.u_siege_ground = order_move(s, "er-siege-behemoth",   195.0, -139.5, 203.0, -139.5)
  r.skirm_cliff_max_dev  = 0
  r.skirm_embank_max_dev = 0

  -- Also verify `er-flying-spitter` countered cleanly by shaft autocannon!
  r.aa_ww = put(s, "er-windmill", 175.5, -138.5)
  r.aa_turret = put(s, "er-mechanical-turret", 178.0, -139.0)
  r.aa_turret.insert{ name = "piercing-rounds-magazine", count = 50 }
  r.live_flyer = stationary(s, 178.0, -145.0, "er-flying-spitter")

  remote.call("engineering_revolution", "force_sync")
end

-- ============================================================================
-- Deterministic Timeline Step (Shared by Standalone & Embedded Runs)
-- ============================================================================
local function run_step(t, check)
  local s = game.surfaces[1]
  local r = storage.er_defense_test
  if not r then return false end

  -- Track live C++ unit trajectories during ticks 2..65, and snapshot inside/outside cell arrival!
  if t <= 65 then
    if r.u_skirm_cliff and r.u_skirm_cliff.valid then
      local d = math.abs(r.u_skirm_cliff.position.y - (-140.0 + OY))
      if d > (r.skirm_cliff_max_dev or 0) then r.skirm_cliff_max_dev = d end
    end
    if r.u_skirm_embank and r.u_skirm_embank.valid then
      local d = math.abs(r.u_skirm_embank.position.y - (-140.0 + OY))
      if d > (r.skirm_embank_max_dev or 0) then r.skirm_embank_max_dev = d end
    end
    if r.u_amp_canal and r.u_amp_canal.valid then
      local p = r.u_amp_canal.position
      if p.x > 217.2 and p.x < 221.8 and p.y > -142.2 + OY and p.y < -137.8 + OY then
        r.amp_entered_canal = true
      end
    end
    if r.u_fly_sealed and r.u_fly_sealed.valid then
      local p = r.u_fly_sealed.position
      if p.x > 285.2 and p.x < 288.0 and p.y > -141.8 + OY and p.y < -138.0 + OY then
        r.fly_entered_sealed = true
      end
    end
    if r.u_std_canal and r.u_std_canal.valid then
      local p = r.u_std_canal.position
      if p.x > 301.2 and p.x < 305.8 and p.y > -142.2 + OY and p.y < -137.8 + OY then
        r.std_entered_canal = true
      end
    end
    if r.u_amp_ocean and r.u_amp_ocean.valid then
      local p = r.u_amp_ocean.position
      if p.x > 233.2 and p.x < 237.8 and p.y > -142.2 + OY and p.y < -137.8 + OY then
        r.amp_entered_ocean = true
      end
    end
    if r.u_amp_walls and r.u_amp_walls.valid then
      local p = r.u_amp_walls.position
      if p.x > 315.2 and p.x < 318.0 and p.y > -141.8 + OY and p.y < -138.0 + OY then
        r.amp_entered_walls = true
      end
    end
  end

  if t == 65 then
    r.skirm_cliff_final_x  = r.u_skirm_cliff  and r.u_skirm_cliff.valid  and r.u_skirm_cliff.position.x  or 0
    r.skirm_embank_final_x = r.u_skirm_embank and r.u_skirm_embank.valid and r.u_skirm_embank.position.x or 0
    r.siege_final_x        = r.u_siege_ground and r.u_siege_ground.valid and r.u_siege_ground.position.x or 0
    r.all_4_spawned_ok     = (r.u_amp_canal and r.u_amp_canal.valid)
      and (r.u_skirm_cliff and r.u_skirm_cliff.valid)
      and (r.u_fly_sealed and r.u_fly_sealed.valid)
      and (r.u_siege_ground and r.u_siege_ground.valid)
    -- Clean up free-roaming path test units at tick 65 so they never wander into turret/radar test rigs
    for _, u in ipairs({
      r.u_std_canal, r.u_amp_canal, r.u_amp_ocean, r.u_amp_walls,
      r.u_skirm_cliff, r.u_skirm_embank, r.u_fly_sealed, r.u_siege_ground
    }) do
      if u and u.valid then u.destroy() end
    end
    return false
  end

  -- Tick 45: Check Prism Idle Relay + Artillery Unscouted Gate -> Spawn Prism Targets & Artillery Radar!
  if t == 45 then
    remote.call("engineering_revolution", "sync_optics")
    local relay_w = remote.call("engineering_revolution", "get_received_beam", r.pt_relay_abs.unit_number)
    check((relay_w or 0) > 1.20e6,
      string.format("Prism Tower Idle Relay: relays >1.20 MW beam onward into absorber when idle (got=%.2f MW)", (relay_w or 0) / 1e6))

    check(r.heavy_art.disabled_by_script == true,
      "Modular Heavy Artillery: disabled_by_script when Fire-Control Center lacks powered radar within 128 tiles")

    -- Place powered friendly radar 6 tiles from Fire-Control Center (<= 128 tiles!)
    r.art_radar = put(s, "radar", 183.5, -112.5)
    r.art_radar.energy = 100000
    remote.call("engineering_revolution", "force_sync")
    check(r.heavy_art.disabled_by_script == false,
      "Modular Heavy Artillery: automatically authorized once Fire-Control Center links powered radar within 128 tiles")

    -- Spawn identical 4500-HP er-siege-behemoth targets 11 tiles North of all 3 Prism Tower lanes!
    r.tgt_p_single = stationary(s, 220.0, -75.0, "er-siege-behemoth")
    r.tgt_p_conv   = stationary(s, 254.0, -75.0, "er-siege-behemoth")
    r.tgt_p_chain  = stationary(s, 288.0, -75.0, "er-siege-behemoth")

  -- Tick 90: Check Radar/Interlocks + Mechanical Turret Pass-Through + Airflow Boost
  elseif t == 90 then
    check(info(r.radar).metrics[2] and info(r.radar).status_level == "error", "Powered radar detects hostiles")
    check(is_open(r.alarm), "Nearby radar opens a raid reserve clutch")
    check(not is_open(r.air), "Air quality clutch stays closed in clean air")
    check(r.tower.disabled_by_script, "Washer pauses when there is no pollution")
    check(not remote.call("engineering_revolution", "get_entity_info", r.ghost_id), "Silent destruction invalidates the registry")
    s.set_pollution(r.tower.position, 28)

    -- Verify pass-through shaft east of er-mechanical-turret conducts full RPM
    local pass_snap = remote.call("engineering_revolution", "get_mechanical_debug", r.mt_pass_shaft.unit_number)
    check(pass_snap and (pass_snap.rpm or 0) > 60.0,
      string.format("er-mechanical-turret W/E pass-through conducts rigid-shaft RPM (rpm=%.1f)", pass_snap and pass_snap.rpm or 0))

    -- Verify er-flying-spitter was countered cleanly by shaft-powered autocannon
    check((not r.live_flyer.valid) or r.live_flyer.health < r.live_flyer.max_health * 0.5,
      "er-flying-spitter countered cleanly by shaft-powered kinetic turret")
    if r.live_flyer and r.live_flyer.valid then r.live_flyer.destroy() end
    check(r.all_4_spawned_ok == true,
      "All 4 native biter archetypes spawn cleanly without errors")

  -- Tick 150: Check Mechanical Turret Firing & Overload Slowdown + Cut Power on Lane A1 & Lane A3!
  elseif t == 150 then
    local dmg_full = r.tgt_mt_full.max_health - r.tgt_mt_full.health
    local shots_full = r.rounds_full_t0 - count_turret_rounds(r.mt_full)
    local shots_slow = r.rounds_slow_t0 - count_turret_rounds(r.mt_slow)
    local fw_snap = remote.call("engineering_revolution", "get_mechanical_debug", r.mt_flywheel.unit_number)
    check(dmg_full >= 80 and shots_full >= 14,
      string.format("er-mechanical-turret fires continuously under shaft power (shots=%d, dmg=%.1f)", shots_full, dmg_full))
    check(shots_slow >= 1 and shots_slow < shots_full * 0.45,
      string.format("er-mechanical-turret slows fire rate proportionally under shaft torque deficit (slow_shots=%d vs full_shots=%d)", shots_slow, shots_full))
    check(fw_snap and (fw_snap.stored_joules or 0) > 500000,
      string.format("Inline er-flywheel charged kinetic reserve before outage (%.2f MJ)", (fw_snap and fw_snap.stored_joules or 0) / 1e6))

    -- Cut shaft power on Lane A1 (no flywheel) AND cut motor source on Lane A3 (flywheel backup!)
    remote.call("engineering_revolution", "set_mechanical_control", r.mt_cut_clutch.unit_number, { manual_engaged = false })
    remote.call("engineering_revolution", "set_mechanical_control", r.mt_fw_clutch.unit_number, { manual_engaged = false })
    remote.call("engineering_revolution", "force_sync")
    r.fw_j_start   = fw_snap and fw_snap.stored_joules or 0

    -- Verify live C++ movement & collision-mask results for all 4 native biter archetypes!
    check(not r.std_entered_canal,
      "Biter Pathing: navigable 'water' canal blocks standard medium-biter")
    check(r.amp_entered_canal == true,
      "Biter Pathing: er-amphibious-biter traverses 'water' canal (counters 1-tile moat cheese)")
    check(not r.amp_entered_ocean,
      "Biter Pathing: er-amphibious-biter respects deep ocean ('deepwater')")
    check(not r.amp_entered_walls,
      "Biter Pathing: er-amphibious-biter respects stone-wall fortifications")
    check((r.skirm_cliff_final_x or 0) > 255.0 and (r.skirm_cliff_max_dev or 99) < 1.2,
      string.format("Biter Pathing: er-cliff-skirmisher climbs directly over natural cliffs (x=%.1f, y_dev=%.2f)",
        r.skirm_cliff_final_x or 0, r.skirm_cliff_max_dev or 99))
    check((r.skirm_embank_max_dev or 0) >= 2.0 or (r.skirm_embank_final_x or 999) < 268.0,
      string.format("Biter Pathing: er-cliff-skirmisher is funneled around fortified er-rock-embankment (x=%.1f, y_dev=%.2f)",
        r.skirm_embank_final_x or 0, r.skirm_embank_max_dev or 0))
    check(r.fly_entered_sealed == true,
      "Biter Pathing: er-flying-spitter flies unimpeded over sealed stone-wall perimeter")
    check((r.siege_final_x or 0) > 200.0,
      string.format("Biter Pathing: er-siege-behemoth paths cleanly via native C++ ground movement (x=%.1f)", r.siege_final_x or 0))

  -- Tick 162: Record post-cut baseline rounds & HP after any pre-paid 6-tick shot completes
  elseif t == 162 then
    r.ammo_cut_start = count_turret_rounds(r.mt_full)
    r.ammo_fw_start  = count_turret_rounds(r.mt_fw)
    r.hp_cut_start   = r.tgt_mt_full.health
    r.hp_fw_start    = r.tgt_mt_fw.health

  -- Tick 240: Check Prism Multi-Beam Convergence & Tower Chaining + Airflow Steam Boost + Artillery Gating!
  elseif t == 240 then
    check(is_open(r.air), "Dirty air trips clutch")
    check(r.test.valid and r.test.health < r.control.health, "Steam causes real damage")
    check(r.control.health == r.control.max_health, "Dry turret does not fire")
    check(r.wall.health == r.wall.max_health and s.count_entities_filtered{ type = "fire", area = { { 170, -150 + OY }, { 328, -30 + OY } } } == 0,
      "Steam neither hits allies nor starts fires")
    r.test.destroy()
    r.control.destroy()
    r.line.destroy()
    check(r.tower.crafting_progress > 0, "Stone and water run the scrubber")
    s.set_pollution(r.tower.position, 10)

    -- (b) Verify Prism Tower active beam diversion + 3-beam convergence + tower-to-tower chaining DPS gains!
    local engaged_relay_w = remote.call("engineering_revolution", "get_received_beam", r.pt_relay_abs.unit_number)
    check((engaged_relay_w or 0) < 1.0,
      "Prism Tower Engagement: diverts optical beam from downstream relay into target thermal-laser fire")
    local pdmg_single = r.tgt_p_single.max_health - (r.tgt_p_single.valid and r.tgt_p_single.health or 0)
    local pdmg_conv   = r.tgt_p_conv.max_health   - (r.tgt_p_conv.valid   and r.tgt_p_conv.health   or 0)
    local pdmg_chain  = r.tgt_p_chain.max_health  - (r.tgt_p_chain.valid  and r.tgt_p_chain.health  or 0)
    check(pdmg_single >= 100,
      string.format("Prism Tower single-beam deals continuous optical DPS (dmg=%.1f)", pdmg_single))
    check(pdmg_conv > pdmg_single * 2.4,
      string.format("Prism Tower 3-beam convergence yields measurable DPS gain (conv=%.1f vs single=%.1f)", pdmg_conv, pdmg_single))
    check(pdmg_chain > pdmg_single * 1.7,
      string.format("Prism Tower tower-to-tower chaining yields measurable DPS gain (chained=%.1f vs single=%.1f)", pdmg_chain, pdmg_single))

    -- Destroy Prism targets so `pt_single` returns to idle and resumes relaying into `pt_relay_abs`!
    if r.tgt_p_single.valid then r.tgt_p_single.destroy() end
    if r.tgt_p_conv.valid then r.tgt_p_conv.destroy() end
    if r.tgt_p_chain.valid then r.tgt_p_chain.destroy() end

    -- (d) Verify Open Airflow (`A >= 0.4`) behind `er-steam-turret` extended range (`22.5 > 19` tiles) + occlusion!
    check(r.tgt_steam_unblown.valid and r.tgt_steam_unblown.health == r.tgt_steam_unblown.max_health,
      "Unblown er-steam-turret cannot reach target at 22.5 tiles (> 19-tile base range)")
    check(r.tgt_steam_blown.valid and r.tgt_steam_blown.health < r.tgt_steam_blown.max_health,
      string.format("Airflow-boosted er-steam-turret reaches and damages target at 22.5 tiles (+35%% range, hp=%.1f/%.1f)",
        r.tgt_steam_blown.health, r.tgt_steam_blown.max_health))

    -- Occlude the 1-tile open gap (`y = -34.5`) between fan and steam turret with 2 solid steel chests!
    r.air_blk1 = put(s, "steel-chest", 189.5, -34.5)
    r.air_blk2 = put(s, "steel-chest", 190.5, -34.5)
    remote.call("engineering_revolution", "force_sync")
    local occ_info = info(r.steam_blown)
    check(occ_info and tostring(occ_info.status_text):find("Draft", 1, true) == nil,
      "Blocking open airflow corridor behind er-steam-turret immediately removes draft boost (zero adjacency cheat)")
    r.air_blk1.destroy{ raise_destroy = true }
    r.air_blk2.destroy{ raise_destroy = true }
    remote.call("engineering_revolution", "force_sync")
    local rec_info = info(r.steam_blown)
    check(rec_info and tostring(rec_info.status_text):find("Draft", 1, true) ~= nil,
      "Clearing blocker behind er-steam-turret immediately restores open-airflow draft boost")

    -- (e) Verify external loader inserted shells into `er-heavy-artillery`, then test circuit/power drop & restore!
    local art_shells = r.heavy_art.get_inventory(defines.inventory.artillery_turret_ammo).get_item_count("artillery-shell")
    check(art_shells >= 1 and r.heavy_art.disabled_by_script == false,
      string.format("Modular Heavy Artillery loaded externally (%d shells) and armed under active Fire-Control", art_shells))

    -- Drop Fire-Control via R/G circuit wire (`signal-F = 0`) -> artillery must disable!
    local sec = r.fcc_comb.get_or_create_control_behavior().sections[1]
    sec.set_slot(1, { value = { type = "virtual", name = "signal-F", quality = "normal" }, min = 0 })

  -- Tick 285: Check Mechanical Cut Stop vs Flywheel Survival, Prism Relay Recovery, Artillery Drop & Spawn Cryo Suite (c)!
  elseif t == 285 then
    -- (a) Verify Lane A1 stopped cleanly on cut (0 rounds consumed!) while Lane A3 kept firing off Flywheel reserve!
    local fw_after = remote.call("engineering_revolution", "get_mechanical_debug", r.mt_flywheel.unit_number)
    local ammo_cut_after = count_turret_rounds(r.mt_full)
    local ammo_fw_after  = count_turret_rounds(r.mt_fw)
    check(ammo_cut_after == r.ammo_cut_start and (r.mt_full.energy or 0) == 0,
      string.format("er-mechanical-turret stops firing cleanly when shaft power is cut (shots=%d, energy=%.0f)",
        r.ammo_cut_start - ammo_cut_after, r.mt_full.energy or 0))
    check((r.ammo_fw_start - ammo_fw_after) >= 4 and r.tgt_mt_fw.health < r.hp_fw_start - 20 and (fw_after.stored_joules or 0) < r.fw_j_start,
      string.format("er-mechanical-turret keeps firing off local er-flywheel buffer during prime-mover outage (shots=%d, dmg=%.1f)",
        r.ammo_fw_start - ammo_fw_after, r.hp_fw_start - r.tgt_mt_fw.health))

    -- Restore shaft power on Lane A1!
    remote.call("engineering_revolution", "set_mechanical_control", r.mt_cut_clutch.unit_number, { manual_engaged = true })
    r.hp_restore_start = r.tgt_mt_full.health

    -- Verify Prism Tower automatically resumed relaying into `pt_relay_abs` once sector cleared!
    remote.call("engineering_revolution", "sync_optics")
    local restored_relay_w = remote.call("engineering_revolution", "get_received_beam", r.pt_relay_abs.unit_number)
    check((restored_relay_w or 0) > 1.20e6,
      "Prism Tower automatically resumes downstream optical relay after enemy target is eliminated")

    -- (e) Verify Artillery disabled on Fire-Control circuit drop, then test power cut & restore!
    remote.call("engineering_revolution", "force_sync")
    check(r.heavy_art.disabled_by_script == true,
      "Modular Heavy Artillery disables automatically when Fire-Control Center drops offline")
    local sec = r.fcc_comb.get_or_create_control_behavior().sections[1]
    sec.set_slot(1, { value = { type = "virtual", name = "signal-F", quality = "normal" }, min = 1 })
    -- Cut electric power (`power_production = 0`, `energy = 0`)
    r.art_power_eei.power_production = 0
    r.art_power_eei.energy = 0

    -- (c) Setup Cryo + Kinetic Synergy Suite at cleared central band (`y = -74..-82`, `x = 224` vs `264`, 40 tiles apart!)
    for _, em in ipairs({ r.pt_em_s1, r.pt_single, r.pt_relay_abs, r.pt_em_c1, r.pt_em_c2, r.pt_em_c3, r.pt_conv, r.pt_em_r1, r.pt_chain_rear, r.pt_em_f1, r.pt_chain_front }) do
      if em and em.valid then em.destroy{ raise_destroy = true } end
    end

    -- Warm-coolant gate test (`+20 C` > `-40 C` -> must disable!)
    r.cryo_warm = put(s, "er-cryo-turret", 248.0, -56.0, nil, "player", defines.direction.north)
    r.cryo_warm_pipe = feed_fluid(s, 246.5, -55.5, "er-thermal-coolant", 20)

    -- Control Kinetic-Only lane (`x = 212, y = -56`, >30 tiles North of y=-93 turrets & >95 tiles from radar!):
    r.ck_ww_ctrl = put(s, "er-windmill", 209.5, -55.5)
    r.ck_mt_ctrl = put(s, "er-mechanical-turret", 212.0, -56.0)
    r.ck_mt_ctrl.insert{ name = "firearm-magazine", count = 120 }
    r.tgt_ck_ctrl = stationary(s, 212.0, -63.0, "er-siege-behemoth")

    -- Synergy Cryo + Kinetic lane (`x = 232, y = -56`): Windmill -> Autocannon + Chilled (-65 C) Cryo Turret!
    r.ck_ww_syn = put(s, "er-windmill", 229.5, -55.5)
    r.ck_mt_syn = put(s, "er-mechanical-turret", 232.0, -56.0)
    r.ck_mt_syn.insert{ name = "firearm-magazine", count = 120 }
    r.ck_cryo = put(s, "er-cryo-turret", 236.0, -56.0, nil, "player", defines.direction.north)
    r.ck_cryo_pipe = feed_fluid(s, 234.5, -55.5, "er-thermal-coolant", -65)
    r.tgt_ck_syn = stationary(s, 234.0, -63.0, "er-siege-behemoth")

  -- Tick 360: Check Mechanical Restore, Warm Coolant Gate, Artillery Power Drop -> Restore Artillery Power!
  elseif t == 360 then
    check(is_open(r.air), "Hysteresis holds between pollution thresholds")
    check(is_open(r.alarm), "Raid reserve holds after contact is lost")
    s.set_pollution(r.tower.position, 10)

    -- (a) Verify Lane A1 resumed firing automatically after shaft power restore!
    check(r.tgt_mt_full.health < r.hp_restore_start - 40,
      string.format("er-mechanical-turret resumes firing automatically when shaft power is restored (dmg=%.1f)",
        r.hp_restore_start - r.tgt_mt_full.health))
    -- Destroy mechanical turret combat targets at tick 360 so raid-reserve radar (`ALERT_RADIUS=64`) cools down before tick 1110!
    for _, u in ipairs({ r.tgt_mt_full, r.tgt_mt_slow, r.tgt_mt_fw }) do
      if u and u.valid then u.destroy() end
    end

    -- (c) Verify warm coolant (> -40 C) blocks er-cryo-turret, then chill it to -60 C!
    check(r.cryo_warm.disabled_by_script == true,
      "er-cryo-turret refuses warm (+20 C > -40 C) thermal coolant via protective gate")
    r.cryo_warm_pipe.set_infinity_pipe_filter{
      name = "er-thermal-coolant", percentage = 1.0, temperature = -60, mode = "at-least"
    }
    for idx = 1, (r.cryo_warm.fluids_count or 0) do
      r.cryo_warm.remove_fluid(idx, 200)
    end

    -- (e) Drain remaining capacitor buffers & verify power outage locks artillery, then restore 50 MW!
    r.fcc.energy = 0
    for _, p in ipairs(s.find_entities_filtered{ name = "er-heavy-artillery-power", position = r.heavy_art.position, radius = 1 }) do
      p.energy = 0
    end
    remote.call("engineering_revolution", "force_sync")
    check(r.heavy_art.disabled_by_script == true,
      "Modular Heavy Artillery disables cleanly when electric grid power drops")
    r.art_power_eei.power_production = 5e7 / 60
    r.art_power_eei.energy = 1e9

  -- Tick 480: Verify Cryo + Kinetic `er-brittle-frost` Measurable Damage Multiplier & Artillery Power Recovery!
  elseif t == 480 then
    remote.call("engineering_revolution", "force_sync")
    check(r.cryo_warm.disabled_by_script == false,
      "er-cryo-turret automatically enables once coolant temperature drops <= -40 C")
    check(r.heavy_art.disabled_by_script == false,
      "Modular Heavy Artillery resumes automatically when electric power and Fire-Control restore")

    local dmg_ctrl = r.tgt_ck_ctrl.max_health - (r.tgt_ck_ctrl.valid and r.tgt_ck_ctrl.health or 0)
    local dmg_syn  = r.tgt_ck_syn.max_health  - (r.tgt_ck_syn.valid  and r.tgt_ck_syn.health  or 0)
    -- Subtract modest direct cryo spray shock (~35 HP) and verify huge kinetic shatter gain against 16 / 70% armor!
    check(dmg_syn > math.max(120.0, dmg_ctrl * 2.4),
      string.format("Cryo + Kinetic Synergy: er-brittle-frost multiplies kinetic damage against heavy armor (cryo+kin=%.1f vs kin_only=%.1f)",
        dmg_syn, dmg_ctrl))

    -- Cleanup combat targets so remaining pollution/interlock cooldown ticks run quietly
    for _, u in ipairs({ r.tgt_ck_ctrl, r.tgt_ck_syn, r.tgt_steam_unblown, r.tgt_steam_blown }) do
      if u and u.valid then u.destroy() end
    end

  elseif t == 810 then
    check(tonumber(info(r.tower).metrics[3].value) >= 2, "A completed wash removes pollution")
    s.set_pollution(r.tower.position, 1)

  elseif t == 1110 then
    check(not is_open(r.air) and not is_open(r.alarm), "Both interlocks reset")
    check(info(r.manual).status_level ~= "ok", "Manual stop still overrides interlock reset")
    check(r.tower.disabled_by_script, "Clean air stops the tower again")
    r.tower.set_recipe("er-cooling-tower-reject")
    r.inner = stationary(s, 292.0, -120.0, "big-biter")
    r.outer = stationary(s, 298.0, -120.0, "big-biter")
    r.outside = stationary(s, 305.0, -120.0, "big-biter")
    r.ally = put(s, "stone-wall", 292.5, -118.5)
    s.create_entity{
      name = "er-pulse-projectile",
      force = "player",
      position = { 292.0, -127.0 + OY },
      target = { 292.0, -120.0 + OY },
      speed = 1
    }

  elseif t == 1170 then
    check(not r.tower.disabled_by_script, "Changing from a paused scrub recipe restores normal cooling")
    check(not r.inner.valid and r.outer.valid and r.outer.health < r.outer.max_health,
      "Pulse has a stronger centre and a damaging outer ring")
    check(r.outside.valid and r.outside.health == r.outside.max_health and r.ally.health == r.ally.max_health,
      "Pulse respects radius and friendly buildings")
    if r.outer and r.outer.valid then r.outer.destroy() end
    if r.outside and r.outside.valid then r.outside.destroy() end
    return true
  end

  return false
end

function M.setup_embedded(surface, check)
  prepare(surface, check)
end

function M.step_embedded(tick, check)
  if tick > 1 and tick <= 1175 then
    run_step(tick, check)
  end
end

function M.tick(t, check)
  local s = game.surfaces[1]
  if t == 1 then
    prepare(s, check)
    return false
  end
  return run_step(t, check)
end

return M
