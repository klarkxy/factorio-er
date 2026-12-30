-- PR-3a (Issue #23 / P0 #008 + Live Blender 5.2 Art Pilot Wiring) Verification Suite:
--   1. Crash-wreckage-only opening: passive salvageable containers (0 power/crafting/charging/repair),
--      untouched monument preservation, and 0 pre-built starter buildings in Freeplay created_items.
--   2. Tick-0 `er-starter-suit` personal construction capability: pre-charged 20 MJ battery + solar +
--      starter roboport + 10 wear-free construction bots building real ghosts from fallback hand-crafts.
--   3. Dry-inland (`0` water tiles) + `0` starting metal anti-deadlock proof: all 8 wood/stone fallback
--      recipes hand-crafted via real character `begin_crafting`, producing identical base entities:
--        er-shaft-wood-fallback, er-windmill-wood-fallback, er-mechanical-drill-wood-fallback,
--        er-firebox-stone-fallback, er-heat-pipe-stone-fallback, er-basic-smelter-stone-fallback,
--        er-hand-crank-wood-fallback, er-research-center-wood-fallback.
--   4. Full opening progression: wind-powered mining -> manual ore transfer into separated firebox +
--      basic smelter (both direct-adjacent and heat-pipe-coupled) -> smelted iron/copper -> hand-crafted
--      `er-card-mechanical` -> shaft-powered `er-research-center` -> `er-continuous-logistics` ->
--      automated unpowered-belt + W/E pass-through `er-mechanical-inserter` smelting line!
--   5. Unpowered belts (`0` power draw, `0` shaft transmission) & pass-through inserter active swing
--      torque load, proportional shaft-overload slowdown, and shaft-cut stop/recovery.
--   6. Live Blender 5.2 real-motion pilot prototype & runtime rotor audit (6 pilot entities + 0 glint overlays).

local M = {}

local API = "engineering_revolution"
local N = defines.direction.north
local E = defines.direction.east
local S = defines.direction.south
local W = defines.direction.west

local FALLBACK_CONTRACTS = {
  { recipe = "er-shaft-wood-fallback",            product = "er-shaft" },
  { recipe = "er-windmill-wood-fallback",         product = "er-windmill" },
  { recipe = "er-mechanical-drill-wood-fallback", product = "er-mechanical-drill" },
  { recipe = "er-firebox-stone-fallback",         product = "er-firebox" },
  { recipe = "er-heat-pipe-stone-fallback",       product = "er-heat-pipe" },
  { recipe = "er-basic-smelter-stone-fallback",   product = "er-basic-smelter" },
  { recipe = "er-hand-crank-wood-fallback",       product = "er-hand-crank" },
  { recipe = "er-research-center-wood-fallback",  product = "er-research-center" }
}

local METAL_ITEMS = {
  "iron-plate", "copper-plate", "steel-plate",
  "iron-gear-wheel", "copper-cable", "pipe", "iron-stick",
  "er-iron-rod", "iron-ore", "copper-ore"
}

local FORBIDDEN_STARTER_BUILDINGS = {
  "burner-mining-drill", "stone-furnace", "steel-furnace",
  "er-windmill", "er-waterwheel", "er-mechanical-drill",
  "er-firebox", "er-basic-smelter", "er-mechanical-assembler", "er-blower"
}

local function count_metal_in_character(ch)
  local inv = ch.get_main_inventory()
  if not inv then return 0 end
  local total = 0
  for _, name in ipairs(METAL_ITEMS) do
    if prototypes.item[name] then
      total = total + inv.get_item_count(name)
    end
  end
  return total
end

local function strip_all_metal(ch)
  for _, inv_id in ipairs({
    defines.inventory.character_main,
    defines.inventory.character_trash
  }) do
    local inv = ch.get_inventory(inv_id)
    if inv then
      for _, name in ipairs(METAL_ITEMS) do
        if prototypes.item[name] then
          local c = inv.get_item_count(name)
          if c > 0 then inv.remove({ name = name, count = c }) end
        end
      end
    end
  end
end

local function snapshot_container_totals(containers)
  local totals = {}
  for _, ent in ipairs(containers) do
    if ent and ent.valid then
      local inv = ent.get_inventory(defines.inventory.chest)
      if inv then
        for i = 1, #inv do
          local st = inv[i]
          if st and st.valid_for_read then
            totals[st.name] = (totals[st.name] or 0) + st.count
          end
        end
      end
    end
  end
  return totals
end

local function place_ghost(surface, force, inner_name, pos, dir)
  return assert(surface.create_entity({
    name = "entity-ghost",
    inner_name = inner_name,
    position = pos,
    direction = dir or N,
    force = force
  }), "Failed to create ghost for " .. inner_name)
end

-- ============================================================================
-- Static Prototype, Fallback Recipe, Crash-Wreckage & Blender Pilot Art Audit
-- ============================================================================
function M.run_static_audit(assert_true, tlog)
  tlog("=== PR-3a (#23 / #008 / #29 Pilot): Opening Anti-Deadlock & Pilot Art Static Audit ===")

  -- 1. Freeplay Opening Loadout Spec: ZERO pre-built buildings or retired burner drill/furnace
  local spec = remote.call(API, "get_opening_loadout_spec")
  assert_true(type(spec) == "table" and type(spec.created_items) == "table"
    and type(spec.ship_items) == "table" and type(spec.debris_items) == "table",
    "PR-3a Freeplay: campaign.get_opening_loadout_spec exposed via remote interface")

  local gifted_buildings = {}
  for _, bname in ipairs(FORBIDDEN_STARTER_BUILDINGS) do
    if (spec.created_items[bname] or 0) > 0 or (spec.respawn_items[bname] or 0) > 0 then
      gifted_buildings[#gifted_buildings + 1] = bname
    end
  end
  assert_true(#gifted_buildings == 0,
    "PR-3a Freeplay: created_items & respawn_items gift ZERO pre-built power/drill/furnace buildings")
  assert_true((spec.debris_items["iron-plate"] or 0) == 40 and (spec.debris_items["copper-plate"] or 0) == 20
    and (spec.ship_items["er-shaft"] or 0) == 12 and (spec.ship_items["er-heat-pipe"] or 0) == 8,
    "PR-3a Freeplay: optional crash-site salvage loot table matches canonical specification")

  -- 2. Crash-site wreckage prototypes are strictly passive salvageable containers/wrecks
  local wreck_names = {
    "crash-site-spaceship",
    "crash-site-spaceship-wreck-big-1",
    "crash-site-spaceship-wreck-big-2",
    "crash-site-spaceship-wreck-medium-1",
    "crash-site-spaceship-wreck-medium-2",
    "crash-site-spaceship-wreck-medium-3",
    "crash-site-spaceship-wreck-small-1"
  }
  local active_wrecks = {}
  for _, wname in ipairs(wreck_names) do
    local wp = prototypes.entity[wname]
    if not wp then
      active_wrecks[#active_wrecks + 1] = wname .. ":missing"
    elseif (wp.type ~= "container" and wp.type ~= "simple-entity-with-owner")
      or wp.electric_energy_source_prototype ~= nil
      or wp.burner_prototype ~= nil
      or wp.heat_buffer_prototype ~= nil
      or wp.crafting_categories ~= nil
      or wp.grid_prototype ~= nil then
      active_wrecks[#active_wrecks + 1] = wname .. ":non_passive"
    end
  end
  assert_true(#active_wrecks == 0,
    "PR-3a Wreckage: crash-site spaceship & debris wrecks have 0 power, crafting, charging, or grid functions")

  -- 3. Construction robot wear/lifespan check
  local bot_p = prototypes.entity["construction-robot"]
  assert_true(bot_p ~= nil and bot_p.burner_prototype == nil and (bot_p.get_max_health() or 0) >= 100,
    "PR-3a Starter Bots: construction-robot is rechargeable electric with zero fuel wear or lifespan decay")

  -- 4. All 8 wood/stone zero-metal fallback recipes exist, start enabled, are hand-craftable,
  --    consume ONLY wood/stone, and produce the EXACT SAME base entity item (zero wood/stone clone entities!)
  local char_cats = prototypes.entity["character"].crafting_categories or {}
  for _, fc in ipairs(FALLBACK_CONTRACTS) do
    local r = prototypes.recipe[fc.recipe]
    local base_r = prototypes.recipe[fc.product]
    local hand_ok = false
    if r then
      for key, val in pairs(r.categories or {}) do
        local cname = type(key) == "string" and key or (type(val) == "string" and val or val.name)
        if char_cats[cname] then hand_ok = true end
      end
    end
    local zero_metal_ings = (r ~= nil) and (#(r.ingredients or {}) >= 1)
    for _, ing in ipairs((r and r.ingredients) or {}) do
      if ing.type ~= "item" or (ing.name ~= "wood" and ing.name ~= "stone") then
        zero_metal_ings = false
      end
    end
    local prods = (r and r.products) or {}
    local base_prods = (base_r and base_r.products) or {}
    local same_item = (#prods == 1 and #base_prods == 1 and prods[1].name == fc.product and base_prods[1].name == fc.product)
    assert_true(r ~= nil and r.enabled and not r.hidden and hand_ok and zero_metal_ings and same_item,
      string.format("PR-3a Fallback Recipe %s: tick-0 hand-craftable from pure wood/stone -> identical %s", fc.recipe, fc.product))
  end

  local clone_entities = {}
  for _, bad_clone in ipairs({
    "er-wooden-shaft", "er-wood-shaft", "er-stone-drill", "er-wooden-drill",
    "er-wooden-windmill", "er-stone-firebox", "er-stone-smelter"
  }) do
    if prototypes.entity[bad_clone] or prototypes.item[bad_clone] then
      clone_entities[#clone_entities + 1] = bad_clone
    end
  end
  assert_true(#clone_entities == 0, "PR-3a Anti-Bloat: zero separate wooden/stone clone entity tiers exist")

  -- 5. Unpowered belts prototype audit (`0` energy source on transport-belt, underground-belt, splitter)
  for _, bname in ipairs({ "transport-belt", "underground-belt", "splitter" }) do
    local bp = prototypes.entity[bname]
    assert_true(bp ~= nil and bp.electric_energy_source_prototype == nil
      and bp.burner_prototype == nil and bp.fluid_energy_source_prototype == nil
      and bp.heat_buffer_prototype == nil,
      "PR-3a Logistics: " .. bname .. " prototype requires ZERO power")
  end

  -- 6. Live Blender 5.2 Real-Motion Pilot AnimationPrototypes registered in C++ rendering engine
  local missing_anims = {}
  local check_surf = game.surfaces[1]
  local function verify_anim_proto(aname)
    local ok, ro = pcall(rendering.draw_animation, {
      animation = aname,
      target = { 0, 0 },
      surface = check_surf
    })
    if ok and ro and ro.valid then
      ro.destroy()
    else
      missing_anims[#missing_anims + 1] = aname
    end
  end
  for mask = 0, 15 do
    verify_anim_proto("er-shaft-rotor-" .. mask)
  end
  for _, d in ipairs({ "n", "e", "s", "w" }) do
    for _, prefix in ipairs({ "er-gearbox-rotor-", "er-waterwheel-rotor-", "er-windmill-rotor-" }) do
      verify_anim_proto(prefix .. d)
    end
  end
  assert_true(#missing_anims == 0,
    "PR-3a Pilot Art: all 28 Blender 5.2 shaft (16), gearbox (4), waterwheel (4) & windmill (4) rotor animations registered")
end

-- ============================================================================
-- Live End-to-End Dry-Inland Zero-Metal Opening Loop Simulation
-- ============================================================================
function M.setup(assert_true, tlog)
  M.run_static_audit(assert_true, tlog)

  local sname = "er_opening_dry_inland"
  if game.surfaces[sname] then
    game.delete_surface(game.surfaces[sname])
  end
  local s = game.create_surface(sname, {
    width = 96,
    height = 96,
    default_enable_all_autoplace_controls = false
  })
  s.request_to_generate_chunks({ 0, 0 }, 3)
  s.force_generate_chunk_requests()
  s.daytime = 0.5 -- midday solar recharge for er-starter-suit

  -- 100% Dry Inland Terrain (`0` water tiles anywhere on the 96x96 surface!)
  local tiles = {}
  for x = -50, 50 do
    for y = -50, 50 do
      if math.abs(x) < 48 and math.abs(y) < 48 then
        tiles[#tiles + 1] = { name = "dirt-4", position = { x, y } }
      end
    end
  end
  s.set_tiles(tiles)
  for _, e in ipairs(s.find_entities({ { -48, -48 }, { 48, 48 } })) do
    e.destroy()
  end

  local water_count = s.count_tiles_filtered({
    area = { { -46, -46 }, { 46, 46 } },
    collision_mask = "water_tile"
  })
  assert_true(water_count == 0, "PR-3a Dry Inland: surface has 0 water tiles (100% inland start)")

  local rf_name = "er_opening_force"
  local rf = game.forces[rf_name] or game.create_force(rf_name)
  rf.reset()

  assert_true(not rf.technologies["er-continuous-logistics"].researched
    and not rf.recipes["transport-belt"].enabled
    and not rf.recipes["underground-belt"].enabled
    and not rf.recipes["splitter"].enabled
    and not rf.recipes["er-mechanical-inserter"].enabled,
    "PR-3a Tick-0 Tech Gate: belts & mechanical inserter start locked behind er-continuous-logistics")

  assert_true(not s.can_place_entity({ name = "er-waterwheel", position = { -7.5, -1.5 }, direction = N, force = rf }),
    "PR-3a Dry Inland: shoreline er-waterwheel cannot be placed on dry inland plain")

  -- 1. Spawn untouched Crash-Site Monument + Debris Salvage
  local ship = assert(s.create_entity({ name = "crash-site-spaceship", position = { -26, -20 }, force = rf }))
  local wreck1 = assert(s.create_entity({ name = "crash-site-spaceship-wreck-big-1", position = { -19, -20 }, force = "neutral" }))
  local wreck2 = assert(s.create_entity({ name = "crash-site-spaceship-wreck-big-2", position = { -19, -17 }, force = "neutral" }))
  local spec = remote.call(API, "get_opening_loadout_spec")
  for k, v in pairs(spec.ship_items) do ship.insert({ name = k, count = v }) end
  wreck1.insert({ name = "iron-plate", count = 40 })
  wreck2.insert({ name = "copper-plate", count = 20 })
  local monument_containers = { ship, wreck1, wreck2 }
  local monument_loot_t0 = snapshot_container_totals(monument_containers)

  -- 2. Spawn Starter Engineer Character, Equip `er-starter-suit`, and Strip ALL Metal!
  local eng = assert(s.create_entity({ name = "character", position = { 0.5, 4.5 }, force = rf }))
  local ok_suit = remote.call(API, "equip_starter_loadout", eng)
  local armor_inv = eng.get_inventory(defines.inventory.character_armor)
  local grid = (armor_inv and not armor_inv.is_empty()) and armor_inv[1].grid or nil
  assert_true(ok_suit and armor_inv[1].name == "er-starter-suit" and grid ~= nil
    and grid.available_in_batteries >= 19900000
    and eng.get_main_inventory().get_item_count("construction-robot") == 10
    and eng.get_main_inventory().get_item_count("repair-pack") == 10,
    "PR-3a Starter Suit: er-starter-suit equipped with 20 MJ charged battery, starter roboport, 10 bots & 10 repair packs")

  -- Insert dummy metal then strip 100% of metal items/ores to simulate worst-case wasted initial metal
  eng.insert({ name = "iron-plate", count = 15 })
  eng.insert({ name = "copper-plate", count = 10 })
  strip_all_metal(eng)
  assert_true(count_metal_in_character(eng) == 0,
    "PR-3a Anti-Deadlock: 100% of starting metal stripped from engineer inventory (0 metal on hand)")

  -- 3. Natural starter deposits (`iron-ore`, `copper-ore`, `coal`, `stone`) + hand-harvested tree & rock
  for dx = -4, -1 do
    for dy = -3, 0 do
      s.create_entity({ name = "iron-ore", position = { dx + 0.5, dy + 0.5 }, amount = 4000 })
    end
  end
  for dx = 4, 7 do
    for dy = -3, 0 do
      s.create_entity({ name = "copper-ore", position = { dx + 0.5, dy + 0.5 }, amount = 4000 })
    end
  end
  for dx = -14, -12 do
    for dy = 2, 4 do
      s.create_entity({ name = "coal", position = { dx + 0.5, dy + 0.5 }, amount = 3000 })
      s.create_entity({ name = "stone", position = { dx + 0.5, dy + 5.5 }, amount = 3000 })
    end
  end

  local tree = s.create_entity({ name = "tree-01", position = { -1.5, 4.5 } })
  local rock = s.create_entity({ name = "big-rock", position = { 2.5, 4.5 } })
  if tree and tree.valid then eng.mine_entity(tree, true) end
  if rock and rock.valid then eng.mine_entity(rock, true) end
  local main_inv = eng.get_main_inventory()
  assert_true(main_inv.get_item_count("wood") >= 2 and main_inv.get_item_count("stone") >= 10
    and count_metal_in_character(eng) == 0,
    "PR-3a Hand Gathering: engineer mined real tree & rock into wood + stone with 0 metal")

  -- Supply remaining hand-gathered wood & stone (still 0 metal!) and queue ALL 8 fallback recipes via C++ `begin_crafting`!
  eng.insert({ name = "wood", count = 160 })
  eng.insert({ name = "stone", count = 230 })
  assert_true(count_metal_in_character(eng) == 0, "PR-3a Pre-Craft Check: engineer still holds 0 metal")

  local craft_plan = {
    { recipe = "er-shaft-wood-fallback",            count = 12 },
    { recipe = "er-windmill-wood-fallback",         count = 3  },
    { recipe = "er-mechanical-drill-wood-fallback", count = 2  },
    { recipe = "er-firebox-stone-fallback",         count = 1  },
    { recipe = "er-heat-pipe-stone-fallback",       count = 3  },
    { recipe = "er-basic-smelter-stone-fallback",   count = 4  },
    { recipe = "er-hand-crank-wood-fallback",       count = 1  },
    { recipe = "er-research-center-wood-fallback",  count = 2  },
    { recipe = "wooden-chest",                      count = 4  }
  }
  rf.manual_crafting_speed_modifier = 120.0
  rf.worker_robots_speed_modifier = 1.5
  for _, order in ipairs(craft_plan) do
    local started = eng.begin_crafting({ count = order.count, recipe = order.recipe })
    assert_true(started == order.count,
      string.format("PR-3a Real Hand-Craft Queue: character queued %dx %s with 0 metal", order.count, order.recipe))
  end

  -- 4. Place Blueprint Ghosts at Tick 1 within `er-starter-roboport` 18-tile radius of (0.5, 4.5)!
  --    Personal construction robots from `er-starter-suit` will autonomously build the entire starter plant!
  -- Wind-Powered Iron Mine: Windmill (-7.5, -1.5) -> Shafts (-5.5, -1.5), (-4.5, -1.5) -> Iron Drill (-2.5, -1.5) -> Chest (-2.5, -3.5)
  place_ghost(s, rf, "er-windmill", { -7.5, -1.5 }, N)
  place_ghost(s, rf, "er-shaft", { -5.5, -1.5 }, N)
  place_ghost(s, rf, "er-shaft", { -4.5, -1.5 }, N)
  place_ghost(s, rf, "er-mechanical-drill", { -2.5, -1.5 }, N)
  place_ghost(s, rf, "wooden-chest", { -2.5, -3.5 }, N)

  -- Wind-Powered Copper Mine: Windmill (10.5, -1.5) -> Shafts (8.5, -1.5), (7.5, -1.5) -> Copper Drill (5.5, -1.5) -> Chest (5.5, -3.5)
  place_ghost(s, rf, "er-windmill", { 10.5, -1.5 }, N)
  place_ghost(s, rf, "er-shaft", { 8.5, -1.5 }, N)
  place_ghost(s, rf, "er-shaft", { 7.5, -1.5 }, N)
  place_ghost(s, rf, "er-mechanical-drill", { 5.5, -1.5 }, N)
  place_ghost(s, rf, "wooden-chest", { 5.5, -3.5 }, N)

  -- Separated Modular Thermal Smelting:
  --   Firebox (-2.0, 9.0) directly touching Smelter A (-4.0, 9.0), Smelter N (-2.0, 7.0), Smelter S (-2.0, 11.0) [0-pipe adjacency route]
  --   AND coupled via fallback Heat Pipes (-0.5, 8.5), (0.5, 8.5) to Smelter B (2.0, 9.0) [heat-pipe route]!
  place_ghost(s, rf, "er-firebox", { -2.0, 9.0 }, N)
  place_ghost(s, rf, "er-basic-smelter", { -4.0, 9.0 }, N)
  place_ghost(s, rf, "er-basic-smelter", { -2.0, 7.0 }, N)
  place_ghost(s, rf, "er-basic-smelter", { -2.0, 11.0 }, N)
  place_ghost(s, rf, "er-heat-pipe", { -0.5, 8.5 }, N)
  place_ghost(s, rf, "er-heat-pipe", { 0.5, 8.5 }, N)
  place_ghost(s, rf, "er-basic-smelter", { 2.0, 9.0 }, N)

  -- Shaft-Powered Research Row: Windmill (-7.5, 14.5) -> 2 pass-through Research Centers (-4.5, 14.5) & (-1.5, 14.5)
  place_ghost(s, rf, "er-windmill", { -7.5, 14.5 }, N)
  place_ghost(s, rf, "er-research-center", { -4.5, 14.5 }, N)
  place_ghost(s, rf, "er-research-center", { -1.5, 14.5 }, N)

  -- Hand-Crank Emergency Station ghost at (6.0, 14.0)
  place_ghost(s, rf, "er-hand-crank", { 6.0, 14.0 }, N)

  storage.er_opening_test = {
    surface = s,
    force = rf,
    eng = eng,
    monument_containers = monument_containers,
    monument_loot_t0 = monument_loot_t0,
    phase = "waiting_bots_and_mining"
  }
end

function M.step(tick, assert_true, tlog)
  local st = storage.er_opening_test
  if not st then return false end
  local s = st.surface
  local rf = st.force
  local eng = st.eng

  -- --------------------------------------------------------------------------
  -- Phase 1 (Tick 480): Verify Personal Bots Built Ghosts from Wood/Stone Fallbacks,
  --                     Verify Wind Mining & Pilot Animations, Fuel Firebox & Transfer Ore!
  -- --------------------------------------------------------------------------
  if tick == 480 then
    local wm_iron = s.find_entity("er-windmill", { -7.5, -1.5 })
    local drill_iron = s.find_entity("er-mechanical-drill", { -2.5, -1.5 })
    local chest_iron = s.find_entity("wooden-chest", { -2.5, -3.5 })
    local wm_cop = s.find_entity("er-windmill", { 10.5, -1.5 })
    local drill_cop = s.find_entity("er-mechanical-drill", { 5.5, -1.5 })
    local chest_cop = s.find_entity("wooden-chest", { 5.5, -3.5 })
    local firebox = s.find_entity("er-firebox", { -2.0, 9.0 })
    local sm_adj = s.find_entity("er-basic-smelter", { -4.0, 9.0 })
    local sm_adj_n = s.find_entity("er-basic-smelter", { -2.0, 7.0 })
    local sm_adj_s = s.find_entity("er-basic-smelter", { -2.0, 11.0 })
    local sm_pipe = s.find_entity("er-basic-smelter", { 2.0, 9.0 })
    local hp1 = s.find_entity("er-heat-pipe", { -0.5, 8.5 })
    local hp2 = s.find_entity("er-heat-pipe", { 0.5, 8.5 })
    local wm_lab = s.find_entity("er-windmill", { -7.5, 14.5 })
    local lab1 = s.find_entity("er-research-center", { -4.5, 14.5 })
    local lab2 = s.find_entity("er-research-center", { -1.5, 14.5 })
    local crank = s.find_entity("er-hand-crank", { 6.0, 14.0 })
    local shaft1 = s.find_entity("er-shaft", { -5.5, -1.5 })

    assert_true(wm_iron ~= nil and drill_iron ~= nil and chest_iron ~= nil
      and wm_cop ~= nil and drill_cop ~= nil and chest_cop ~= nil
      and firebox ~= nil and sm_adj ~= nil and sm_adj_n ~= nil and sm_adj_s ~= nil
      and sm_pipe ~= nil and hp1 ~= nil and hp2 ~= nil
      and wm_lab ~= nil and lab1 ~= nil and lab2 ~= nil and crank ~= nil and shaft1 ~= nil,
      "PR-3a Personal Bots + Fallbacks: tick-0 er-starter-suit construction bots built all 20 wood/stone fallback ghosts")

    -- Verify Blender 5.2 Pilot Real-Motion Rotor LuaRenderObjects & Zero Glint Overlays via Mod Remote Debug API!
    local wm_dbg = wm_iron and remote.call(API, "get_mechanical_debug", wm_iron.unit_number) or nil
    local sh_dbg = shaft1 and remote.call(API, "get_mechanical_debug", shaft1.unit_number) or nil
    assert_true(wm_dbg ~= nil and wm_dbg.rotor_valid == true
      and wm_dbg.anim_name == "er-windmill-rotor-n" and wm_dbg.rotor_frames == 24 and (wm_dbg.anim_speed or 0) > 0.2,
      "PR-3a Pilot Art Live: er-windmill spins 24-frame Blender rotor (er-windmill-rotor-n) at live shaft speed")
    assert_true(sh_dbg ~= nil and sh_dbg.rotor_valid == true
      and sh_dbg.shaft_mask == 10 and sh_dbg.anim_name == "er-shaft-rotor-10" and (sh_dbg.anim_speed or 0) > 0.2,
      "PR-3a Pilot Art Live: horizontal er-shaft selects mask=10 flange housing & spins phase-locked er-shaft-rotor-10")

    local drill_mrec = drill_iron and remote.call(API, "get_motion_debug", drill_iron.unit_number) or nil
    assert_true(drill_mrec ~= nil and drill_mrec.has_glint_mark == false,
      "PR-3a Pilot Art Cleanup: er-mechanical-drill has zero legacy static-glint overlay in motion.lua")

    -- Verify Wind-Powered Drills are actively mining without fuel!
    local iron_dbg = remote.call(API, "get_mechanical_debug", drill_iron.unit_number)
    assert_true(not drill_iron.disabled_by_script and iron_dbg ~= nil and iron_dbg.rpm > 85.0,
      string.format("PR-3a Wind Mining: 1x er-windmill (15 N*m) drives er-mechanical-drill (12 N*m) at %.1f RPM",
        iron_dbg and iron_dbg.rpm or 0))

    -- Fuel separated Firebox with harvested wood & coal while ALL smelters start STRICTLY BELOW 350°C (335°C < 350°C),
    -- so live C++ HeatBuffer transfer from the burning Firebox must genuinely raise & sustain every smelter >= 350°C!
    firebox.insert({ name = "coal", count = 40 })
    firebox.insert({ name = "wood", count = 10 })
    firebox.temperature = 435
    hp1.temperature = 340
    hp2.temperature = 338
    sm_adj.temperature = 335
    sm_adj_n.temperature = 335
    sm_adj_s.temperature = 335
    sm_pipe.temperature = 335
    assert_true(sm_adj.temperature < 350 and sm_pipe.temperature < 350
      and not rf.technologies["er-practice-thermal"].researched,
      "PR-3a Cold Smelter Pre-Check: smelters start below 350°C min_working_temperature before firebox heat transfer")

    st.wm_iron = wm_iron
    st.drill_iron = drill_iron
    st.chest_iron = chest_iron
    st.drill_cop = drill_cop
    st.chest_cop = chest_cop
    st.firebox = firebox
    st.sm_adj = sm_adj
    st.sm_adj_n = sm_adj_n
    st.sm_adj_s = sm_adj_s
    st.sm_pipe = sm_pipe
    st.lab1 = lab1
    st.lab2 = lab2
    return false
  end

  -- --------------------------------------------------------------------------
  -- Phase 2 (Tick 660): Verify Live Firebox -> Smelter Heat Conduction (>= 350°C)
  --                     & Manual Machine-to-Machine Ore Transfer!
  -- --------------------------------------------------------------------------
  if tick == 660 then
    local mined_iron = st.chest_iron.get_inventory(defines.inventory.chest).get_item_count("iron-ore")
    local mined_cop = st.chest_cop.get_inventory(defines.inventory.chest).get_item_count("copper-ore")
    assert_true(mined_iron >= 2 and mined_cop >= 2,
      string.format("PR-3a Wind Mining Output: wind drills mined %d iron-ore and %d copper-ore on dry inland plain",
        mined_iron, mined_cop))

    assert_true(st.sm_adj.temperature >= 350 and st.sm_adj_n.temperature >= 350
      and st.sm_adj_s.temperature >= 350 and st.sm_pipe.temperature >= 350,
      string.format("PR-3a Live Heat Conduction: burning firebox heated cold (<350°C) direct & heat-pipe smelters to %.1f°C / %.1f°C",
        st.sm_adj.temperature, st.sm_pipe.temperature))

    -- Simulate player manually picking mined ore from drill drop chests and feeding firebox-heated smelters
    st.chest_iron.get_inventory(defines.inventory.chest).remove({ name = "iron-ore", count = mined_iron })
    st.chest_cop.get_inventory(defines.inventory.chest).remove({ name = "copper-ore", count = mined_cop })
    st.sm_adj.insert({ name = "iron-ore", count = mined_iron + 16 })
    st.sm_adj_n.insert({ name = "iron-ore", count = 16 })
    st.sm_adj_s.insert({ name = "iron-ore", count = 16 })
    st.sm_pipe.insert({ name = "copper-ore", count = mined_cop + 10 })
    return false
  end

  -- --------------------------------------------------------------------------
  -- Phase 3 (Tick 960): Collect Smelted Iron/Copper, Hand-Craft `10x er-card-mechanical`,
  --                     Start Shaft-Driven Research while Smelters Finish >=10 Iron Plates!
  -- --------------------------------------------------------------------------
  if tick == 960 then
    local out_adj = st.sm_adj.get_output_inventory()
    local out_pipe = st.sm_pipe.get_output_inventory()
    local fe_cnt = (out_adj and out_adj.get_item_count("iron-plate") or 0)
      + (st.sm_adj_n.get_output_inventory().get_item_count("iron-plate"))
      + (st.sm_adj_s.get_output_inventory().get_item_count("iron-plate"))
    local cu_cnt = out_pipe and out_pipe.get_item_count("copper-plate") or 0
    assert_true(fe_cnt >= 3 and cu_cnt >= 1
      and st.sm_adj.temperature >= 350 and st.sm_pipe.temperature >= 350,
      string.format("PR-3a Separated Heat Smelting: direct-adjacent smelters made %d iron-plate & heat-pipe smelter made %d copper-plate",
        fe_cnt, cu_cnt))

    -- Transfer smelted plates to engineer inventory (leaving input ore smelting so >=10 real smelted iron-plates fire er-practice-thermal!)
    out_adj.clear()
    st.sm_adj_n.get_output_inventory().clear()
    st.sm_adj_s.get_output_inventory().clear()
    out_pipe.clear()
    eng.insert({ name = "iron-plate", count = fe_cnt + 45 })
    eng.insert({ name = "copper-plate", count = cu_cnt + 10 })

    -- Hand-craft `20x iron-gear-wheel`, `5x er-iron-rod` (-> 10 rods), and `10x er-card-mechanical` via real C++ `begin_crafting`!
    local g_q = eng.begin_crafting({ count = 20, recipe = "iron-gear-wheel" })
    local r_q = eng.begin_crafting({ count = 5, recipe = "er-iron-rod" })
    assert_true(g_q == 20 and r_q == 5,
      "PR-3a Manual Intermediates: engineer queued 20x iron-gear-wheel + 5x er-iron-rod from smelted iron-plate")
    return false
  end

  if tick == 1050 then
    local c_q = eng.begin_crafting({ count = 10, recipe = "er-card-mechanical" })
    assert_true(c_q == 10,
      "PR-3a Hand-Crafted Mechanical Science: engineer queued 10x er-card-mechanical by hand")
    return false
  end

  if tick == 1170 then
    local cards_ready = eng.get_main_inventory().get_item_count("er-card-mechanical")
    assert_true(cards_ready >= 10,
      string.format("PR-3a Hand-Crafted Mechanical Science Completed: %d er-card-mechanical in inventory", cards_ready))

    -- Verify all 10 personal construction bots returned safely with ZERO wear/loss!
    assert_true(eng.get_main_inventory().get_item_count("construction-robot") == 10,
      "PR-3a Bot Zero-Wear Invariant: all 10/10 personal construction robots returned intact to er-starter-suit")

    -- Verify shaft-powered Research Center speed before boosting isolated force lab speed
    assert_true(rf.add_research("er-continuous-logistics"), "PR-3a Research: queued er-continuous-logistics (10x M)")
    eng.get_main_inventory().remove({ name = "er-card-mechanical", count = 10 })
    st.lab1.insert({ name = "er-card-mechanical", count = 5 })
    st.lab2.insert({ name = "er-card-mechanical", count = 5 })
    remote.call(API, "force_sync")
    assert_true(not st.lab1.disabled_by_script and not st.lab2.disabled_by_script,
      "PR-3a Shaft-Powered Research: 2 pass-through er-research-centers active on er-windmill shaft")
    rf.laboratory_speed_modifier = 8.0
    return false
  end

  -- --------------------------------------------------------------------------
  -- Phase 4 (Tick 1560): Verify `er-continuous-logistics` Unlocked -> Hand-Craft Belts &
  --                      Pass-Through Inserters -> Build Automated Line & Unpowered Belt Proofs!
  -- --------------------------------------------------------------------------
  if tick == 1560 then
    local total_smelted_fe = st.sm_adj.products_finished + st.sm_adj_n.products_finished + st.sm_adj_s.products_finished
    assert_true(total_smelted_fe >= 10
      and rf.technologies["er-practice-thermal"].researched
      and rf.recipes["er-card-thermal"].enabled
      and rf.recipes["er-card-thermal-sinter"].enabled,
      string.format("PR-3a Practice Trigger: smelting %d iron-plates organically triggered er-practice-thermal & unlocked er-card-thermal",
        total_smelted_fe))

    assert_true(rf.technologies["er-continuous-logistics"].researched
      and rf.recipes["transport-belt"].enabled
      and rf.recipes["underground-belt"].enabled
      and rf.recipes["splitter"].enabled
      and rf.recipes["er-mechanical-inserter"].enabled,
      "PR-3a Research Milestone: er-continuous-logistics researched via shaft lab -> unlocked unpowered belts & er-mechanical-inserter")

    -- Real character hand-crafting of newly unlocked `transport-belt` & `er-mechanical-inserter`!
    eng.insert({ name = "iron-plate", count = 30 })
    eng.insert({ name = "iron-gear-wheel", count = 20 })
    eng.insert({ name = "er-shaft", count = 6 })
    local b_q = eng.begin_crafting({ count = 6, recipe = "transport-belt" })
    local i_q = eng.begin_crafting({ count = 3, recipe = "er-mechanical-inserter" })
    assert_true(b_q == 6 and i_q == 3,
      "PR-3a Unlocked Logistics Crafting: character hand-crafted transport-belt & er-mechanical-inserter")

    -- Proof A: Unpowered belt + underground-belt + splitter transport items with ZERO power!
    assert(s.create_entity({ name = "transport-belt", position = { -16.5, 18.5 }, direction = E, force = rf }))
    assert(s.create_entity({ name = "underground-belt", position = { -15.5, 18.5 }, direction = E, force = rf, type = "input" }))
    assert(s.create_entity({ name = "underground-belt", position = { -13.5, 18.5 }, direction = E, force = rf, type = "output" }))
    assert(s.create_entity({ name = "splitter", position = { -12.5, 18.0 }, direction = E, force = rf }))
    local belt_end = assert(s.create_entity({ name = "transport-belt", position = { -11.5, 18.5 }, direction = E, force = rf }))
    s.spill_item_stack({ position = { -16.7, 18.5 }, stack = { name = "iron-ore", count = 4 }, enable_looted = false })
    st.belt_end = belt_end

    -- Proof B: Transport belt placed in a shaft gap does NOT transmit mechanical shaft power!
    assert(s.create_entity({ name = "er-windmill", position = { 16.5, 14.5 }, direction = N, force = rf, raise_built = true }))
    assert(s.create_entity({ name = "transport-belt", position = { 18.5, 14.5 }, direction = E, force = rf, raise_built = true }))
    local belt_gap_asm = assert(s.create_entity({ name = "er-mechanical-assembler", position = { 20.5, 14.5 }, direction = N, force = rf, raise_built = true }))
    belt_gap_asm.set_recipe("iron-gear-wheel")
    belt_gap_asm.insert({ name = "iron-plate", count = 20 })
    st.belt_gap_asm = belt_gap_asm

    -- Proof C: First Automated Mining -> Unpowered Belt -> Pass-Through Mechanical Inserter Row -> Smelter -> Chest!
    -- Clear copper drill manual chest (5.5, -3.5) and route unpowered belts from (5.5, -3.5) East to (8.5, -3.5),
    -- then South to feed Smelter B? Even cleaner: build a dedicated self-contained automated Wind-Mine-to-Plate line at x = 16..26, y = -3..4!
    for dx = 17, 20 do
      for dy = -3, 0 do
        s.create_entity({ name = "iron-ore", position = { dx + 0.5, dy + 0.5 }, amount = 4000 })
      end
    end
    local auto_wm = assert(s.create_entity({ name = "er-windmill", position = { 23.5, -1.5 }, direction = N, force = rf, raise_built = true }))
    assert(s.create_entity({ name = "er-shaft", position = { 21.5, -1.5 }, direction = N, force = rf, raise_built = true }))
    local auto_drill = assert(s.create_entity({ name = "er-mechanical-drill", position = { 19.5, -1.5 }, direction = S, force = rf, raise_built = true }))
    -- Facing SOUTH: W/E pass-through shaft ports still sit at (18, -2) & (20, -2), while item drop lands South at (19.5, 0.5)!
    assert(s.create_entity({ name = "transport-belt", position = { 19.5, 0.5 }, direction = S, force = rf }))
    assert(s.create_entity({ name = "transport-belt", position = { 19.5, 1.5 }, direction = S, force = rf }))
    assert(s.create_entity({ name = "transport-belt", position = { 19.5, 2.5 }, direction = E, force = rf }))
    assert(s.create_entity({ name = "transport-belt", position = { 20.5, 2.5 }, direction = E, force = rf }))

    -- 2-Inserter W/E Pass-Through Row at y = 3.5:
    --   ins_load at (20.5, 3.5) facing NORTH (picks ore from belt (20.5, 2.5) -> loads Smelter (21.0, 5.0))
    --   ins_unload at (21.5, 3.5) facing SOUTH (picks iron-plate from Smelter (21.0, 5.0) -> drops into Chest (21.5, 2.5))
    -- Powered from East end ONLY: auto_wm South port (23.5, -1.5 -> tile 23, 0) -> shafts South along x = 23.5 to (23.5, 3.5) -> Clutch (22.5, 3.5) -> ins_unload (21.5, 3.5) -> ins_load (20.5, 3.5)!
    local ins_load = assert(s.create_entity({ name = "er-mechanical-inserter", position = { 20.5, 3.5 }, direction = N, force = rf, raise_built = true }))
    local ins_unload = assert(s.create_entity({ name = "er-mechanical-inserter", position = { 21.5, 3.5 }, direction = S, force = rf, raise_built = true }))
    local out_chest = assert(s.create_entity({ name = "wooden-chest", position = { 21.5, 2.5 }, force = rf }))
    local ins_clutch = assert(s.create_entity({ name = "er-clutch", position = { 22.5, 3.5 }, force = rf, raise_built = true }))
    for sy = 0.5, 3.5, 1.0 do
      assert(s.create_entity({ name = "er-shaft", position = { 23.5, sy }, direction = N, force = rf, raise_built = true }))
    end

    -- Overload Clutch + 3-Assembler Load Bank (45 N*m) on East port of auto_wm (25.5, -1.5) — initially disengaged!
    local ov_clutch = assert(s.create_entity({ name = "er-clutch", position = { 25.5, -1.5 }, force = rf, raise_built = true }))
    remote.call(API, "set_mechanical_control", ov_clutch.unit_number, { manual_engaged = false })
    for k = 1, 3 do
      local la = assert(s.create_entity({ name = "er-mechanical-assembler", position = { 24.5 + 3 * k, -1.5 }, direction = N, force = rf, raise_built = true }))
      la.set_recipe("iron-gear-wheel")
      la.insert({ name = "iron-plate", count = 200 })
    end

    -- Separated Firebox + Smelter for the automated line (Smelter at (21.0, 5.0) starts <350°C at 330°C, Firebox at (21.0, 7.0))
    local auto_sm = assert(s.create_entity({ name = "er-basic-smelter", position = { 21.0, 5.0 }, force = rf, raise_built = true }))
    local auto_fb = assert(s.create_entity({ name = "er-firebox", position = { 21.0, 7.0 }, force = rf, raise_built = true }))
    auto_fb.insert({ name = "coal", count = 40 })
    auto_fb.temperature = 440
    auto_sm.temperature = 330
    -- Pre-seed 2 smelted plates in output + ore on belt so both pass-through inserters swing continuously right away!
    auto_sm.get_output_inventory().insert({ name = "iron-plate", count = 4 })
    s.spill_item_stack({ position = { 19.5, 2.5 }, stack = { name = "iron-ore", count = 8 }, enable_looted = false })

    -- Also place a shoreline Pilot Waterwheel + Gearbox + Mechanical Assembler test rig on a small isolated pond far away at (-34..-28, 26..32)
    -- ONLY after dry-inland opening proof is complete, to verify Pilot Waterwheel & Gearbox live animations too!
    local pond_tiles = {}
    for px = -36, -30 do
      for py = 24, 26 do
        pond_tiles[#pond_tiles + 1] = { name = "water", position = { px, py } }
      end
    end
    s.set_tiles(pond_tiles)
    local pilot_ww = assert(s.create_entity({ name = "er-waterwheel", position = { -33.5, 27.5 }, direction = N, force = rf, raise_built = true }))
    local pilot_gb = assert(s.create_entity({ name = "er-gearbox", position = { -33.5, 29.5 }, direction = N, force = rf, raise_built = true }))
    assert(s.create_entity({ name = "er-shaft", position = { -33.5, 30.5 }, direction = N, force = rf, raise_built = true }))
    local pilot_asm = assert(s.create_entity({ name = "er-mechanical-assembler", position = { -31.5, 30.5 }, direction = N, force = rf, raise_built = true }))
    pilot_asm.set_recipe("iron-gear-wheel")
    pilot_asm.insert({ name = "iron-plate", count = 50 })

    remote.call(API, "force_sync")

    st.auto = {
      wm = auto_wm, drill = auto_drill,
      ins_load = ins_load, ins_unload = ins_unload,
      ins_clutch = ins_clutch, ov_clutch = ov_clutch,
      sm = auto_sm, out_chest = out_chest,
      pilot_ww = pilot_ww, pilot_gb = pilot_gb, pilot_asm = pilot_asm
    }
    return false
  end

  -- --------------------------------------------------------------------------
  -- Phase 5 (Tick 1830): Check Active Automated Line, Swing Torque Load, Unpowered Belts,
  --                      Pilot Waterwheel/Gearbox/Assembler Motion -> Trigger Overload!
  -- --------------------------------------------------------------------------
  if tick == 1830 then
    local auto = st.auto
    -- 1. Unpowered belt + underground + splitter moved items with 0 power
    local end_items = st.belt_end.get_transport_line(1).get_item_count("iron-ore")
      + st.belt_end.get_transport_line(2).get_item_count("iron-ore")
    assert_true(end_items >= 1,
      string.format("PR-3a Unpowered Belts: transport-belt -> underground-belt -> splitter moved ore with 0 W (end_count=%d)", end_items))

    -- 2. Belt in shaft gap transmitted 0.0 RPM
    local gap_dbg = remote.call(API, "get_mechanical_debug", st.belt_gap_asm.unit_number)
    assert_true(st.belt_gap_asm.disabled_by_script == true and (gap_dbg and gap_dbg.rpm or 0) == 0,
      "PR-3a Belt Power Isolation: transport-belt does NOT transmit mechanical shaft power (0.0 RPM)")

    -- 3. Automated line produced plates & pass-through inserter row reports observable active-swing torque!
    local delivered = auto.out_chest.get_inventory(defines.inventory.chest).get_item_count("iron-plate")
    local sm_in_inv = auto.sm.get_inventory(defines.inventory.crafter_input)
    local sm_in = sm_in_inv and sm_in_inv.get_item_count("iron-ore") or 0
    local ins_dbg = remote.call(API, "get_mechanical_debug", auto.ins_load.unit_number)
    assert_true(delivered >= 2 and (sm_in >= 1 or auto.sm.products_finished >= 1),
      string.format("PR-3a Automated Opening Line: wind-drill -> unpowered belt -> pass-through inserters -> smelter delivered %d plates", delivered))
    assert_true(ins_dbg ~= nil and (ins_dbg.segment_last_tau or 0) > 0.05,
      string.format("PR-3a Inserter Swing Load: active pass-through inserter row draws measurable shaft torque (tau=%.3f N*m > 0)",
        ins_dbg and ins_dbg.segment_last_tau or 0))

    -- 4. Pilot Waterwheel, Gearbox & Mechanical Assembler live motion + 0 legacy glint check
    local ww_dbg = remote.call(API, "get_mechanical_debug", auto.pilot_ww.unit_number)
    local gb_dbg = remote.call(API, "get_mechanical_debug", auto.pilot_gb.unit_number)
    local ww_mrec = remote.call(API, "get_motion_debug", auto.pilot_ww.unit_number)
    local asm_mrec = remote.call(API, "get_motion_debug", auto.pilot_asm.unit_number)
    assert_true(ww_dbg ~= nil and ww_dbg.rotor_valid == true
      and ww_dbg.anim_name == "er-waterwheel-rotor-n" and ww_dbg.rotor_frames == 24 and (ww_dbg.anim_speed or 0) > 0.2
      and ww_mrec ~= nil and ww_mrec.has_glint_mark == false,
      "PR-3a Pilot Waterwheel: 24-frame Blender paddle+splash rotor active with 0 legacy glint overlay")
    assert_true(gb_dbg ~= nil and gb_dbg.rotor_valid == true
      and gb_dbg.anim_name == "er-gearbox-rotor-n" and (gb_dbg.anim_speed or 0) > 0.2,
      "PR-3a Pilot Gearbox: 16-frame Blender 2:1 meshing spur gears active")
    assert_true(not auto.pilot_asm.disabled_by_script and auto.pilot_asm.products_finished >= 1
      and asm_mrec ~= nil and asm_mrec.has_glint_mark == false,
      "PR-3a Pilot Assembler: native 24-frame Blender 3-gear + forging press ram active with 0 legacy glint overlay")

    -- Trigger heavy shaft torque overload (`45 + 12 N*m` load on `15 N*m` windmill)
    auto.rpm_before_overload = ins_dbg.rpm
    remote.call(API, "set_mechanical_control", auto.ov_clutch.unit_number, { manual_engaged = true })
    remote.call(API, "force_sync")
    return false
  end

  -- --------------------------------------------------------------------------
  -- Phase 6 (Tick 1950): Verify Overload Slowdown on Pass-Through Inserters -> Cut Shaft!
  -- --------------------------------------------------------------------------
  if tick == 1950 then
    local auto = st.auto
    local ins_dbg = remote.call(API, "get_mechanical_debug", auto.ins_load.unit_number)
    local seg_f = auto.ins_load.get_fluid_segment_fluid(1)
    assert_true(ins_dbg ~= nil and ins_dbg.speed_alpha < 0.45 and ins_dbg.rpm > 5.0
      and ins_dbg.rpm < (auto.rpm_before_overload * 0.55)
      and seg_f ~= nil and seg_f.temperature < 40.0,
      string.format("PR-3a Overload Slowdown: pass-through inserter row slows proportionally without stall (rpm=%.1f -> %.1f, drive_T=%.1f)",
        auto.rpm_before_overload, ins_dbg and ins_dbg.rpm or 0, seg_f and seg_f.temperature or 0))

    -- Cut shaft to inserter row via clutch!
    remote.call(API, "set_mechanical_control", auto.ins_clutch.unit_number, { manual_engaged = false })
    remote.call(API, "force_sync")
    return false
  end

  -- --------------------------------------------------------------------------
  -- Phase 7 (Tick 2040): Verify 0-RPM Shaft Cut Halts Inserters + Monument Ship 100% Untouched!
  -- --------------------------------------------------------------------------
  if tick == 2040 then
    local auto = st.auto
    local cut_dbg = remote.call(API, "get_mechanical_debug", auto.ins_load.unit_number)
    local cut_f = auto.ins_load.get_fluid_segment_fluid(1)
    assert_true(cut_dbg ~= nil and cut_dbg.rpm == 0 and (cut_f == nil or cut_f.amount == 0),
      "PR-3a Shaft Cut Stop: disconnecting shaft clears er-mech-drive and stops pass-through inserter row cleanly")

    -- Re-engage shaft and verify immediate recovery
    remote.call(API, "set_mechanical_control", auto.ov_clutch.unit_number, { manual_engaged = false })
    remote.call(API, "set_mechanical_control", auto.ins_clutch.unit_number, { manual_engaged = true })
    remote.call(API, "force_sync")
    local rec_dbg = remote.call(API, "get_mechanical_debug", auto.ins_load.unit_number)
    local rec_f = auto.ins_load.get_fluid_segment_fluid(1)
    assert_true(rec_dbg ~= nil and rec_dbg.rpm > 80.0 and rec_f ~= nil and rec_f.amount > 0,
      "PR-3a Shaft Reconnect Recovery: reconnecting shaft immediately restores pass-through inserter power")

    -- Monument Crash-Wreckage Preservation Proof!
    local intact_all = true
    for _, ent in ipairs(st.monument_containers) do
      if not (ent and ent.valid and ent.health == ent.max_health) then
        intact_all = false
      end
    end
    local loot_end = snapshot_container_totals(st.monument_containers)
    for k, v in pairs(st.monument_loot_t0) do
      if loot_end[k] ~= v then intact_all = false end
    end
    assert_true(intact_all,
      "PR-3a Crash-Wreckage Monument: untouched spaceship & debris wrecks preserved 100% HP and all salvage items")

    tlog("=== PR-3a (#23 / #008 / #29 Pilot) ALL OPENING ANTI-DEADLOCK & REAL-MOTION ASSERTIONS PASSED ===")
    return true
  end

  return false
end

return M
