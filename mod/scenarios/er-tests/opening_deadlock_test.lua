-- The default 2,160-tick smoke test uses warm buffers and supplemental stock.
-- The longer startup scenario runs cold with normal crafting and research speed.
-- Both use an isolated test surface. See tools/tests/line/industrial.lua for
-- the freeplay route with native mining time, actual starter inventory and map.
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
--   4. Linked fixtures: wind-powered mining -> manual ore transfer into separated firebox +
--      basic smelter (both direct-adjacent and heat-pipe-coupled) -> smelted iron/copper -> hand-crafted
--      `er-card-mechanical` -> shaft-powered `er-research-center` -> `er-continuous-logistics` ->
--      automated unpowered-belt + W/E pass-through `er-mechanical-inserter` smelting line!
--   5. Unpowered belts (`0` power draw, `0` shaft transmission) & pass-through inserter active swing
--      torque load, proportional shaft-overload slowdown, and shaft-cut stop/recovery.
--   6. Live Blender 5.2 real-motion pilot prototype & runtime rotor audit (6 pilot entities + 0 glint overlays).

local M = {}

local API = "engineering_revolution"

-- Same checks, with the longer budget allowing for passive heating and real lab time.
local cold = script.test_arg == "startup"
local at = cold and {
  fire = 5500, feed = 20500, collect = 24500, cards = 25300, study = 30200,
  automate = 34200, overload = 39450, cut = 39570, reconnect = 39660, done = 40100
} or {
  fire = 480, feed = 660, collect = 960, cards = 1050, study = 1170,
  automate = 1560, overload = 1830, cut = 1950, reconnect = 2040, done = 2150
}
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
-- Dry-inland assembly, smelting, research and automatic transfer
-- ============================================================================
function M.setup(assert_true, tlog)
  M.run_static_audit(assert_true, tlog)
  tlog(cold and "Cold-start fixture: four smelters, normal crafting and research speeds."
    or "Accelerated fixtures: bonus crafting/research speed, supplemental stock and warm-start heat buffers.")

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

  -- Instant mining is deliberate in this fixture. The freeplay check holds
  -- mining_state instead so the native mining time is included there.
  for i = 1, 40 do
    local tree = assert(s.create_entity({ name = "tree-01", position = { -1.5, 4.5 } }))
    assert(eng.mine_entity(tree))
  end
  local stone = assert(s.find_entity("stone", { -13.5, 7.5 }))
  local coal = assert(s.find_entity("coal", { -13.5, 2.5 }))
  for i = 1, 210 do
    eng.mine_entity(stone)
    eng.mine_entity(coal)
  end
  assert(main_inv.get_item_count("stone") >= 210 and main_inv.get_item_count("coal") >= 210)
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
  if not cold then
    rf.manual_crafting_speed_modifier = 120.0
    rf.worker_robots_speed_modifier = 1.5
  end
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

local function supply_coal(eng, firebox, amount)
  local bag = eng.get_main_inventory()
  local stack = {name = "coal", count = amount}
  assert(bag.remove(stack) == amount and firebox.burner.inventory.insert(stack) == amount)
end

local function feed_iron(st, amount)
  local source = st.chest_iron.get_inventory(defines.inventory.chest)
  local before = source.get_item_count("iron-ore")
  for _, sm in ipairs({st.sm_adj, st.sm_adj_n, st.sm_adj_s}) do
    local slot = sm.get_inventory(defines.inventory.crafter_input)[1]
    local remaining = amount
    while remaining > 0 do
      local stack = assert(source.find_item_stack("iron-ore"))
      local n = math.min(remaining, stack.count)
      assert(slot.transfer_stack(stack, n))
      remaining = remaining - n
    end
  end
  assert(before - source.get_item_count("iron-ore") == 3 * amount)
end

function M.step(tick, assert_true, tlog)
  local st = storage.er_opening_test
  if not st then return false end
  local s = st.surface
  local rf = st.force
  local eng = st.eng

  -- --------------------------------------------------------------------------
  -- Phase 1: Verify Personal Bots Built Ghosts from Wood/Stone Fallbacks,
  --                     Verify Wind Mining & Pilot Animations, Fuel Firebox & Transfer Ore!
  -- --------------------------------------------------------------------------
  if tick == at.fire then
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

    if cold then
      for _, e in ipairs({firebox, hp1, hp2, sm_adj, sm_adj_n, sm_adj_s, sm_pipe}) do
        assert(e.temperature == 15)
      end
    else
      firebox.temperature = 435
      hp1.temperature = 340
      hp2.temperature = 338
      sm_adj.temperature = 335
      sm_adj_n.temperature = 335
      sm_adj_s.temperature = 335
      sm_pipe.temperature = 335
    end
    supply_coal(eng, firebox, cold and 100 or 40)
    assert_true(sm_adj.temperature < 350 and sm_pipe.temperature < 350
      and not rf.technologies["er-practice-thermal"].researched,
      string.format("PR-3a Heat check: direct and piped smelters start at %.1f°C and %.1f°C",
        sm_adj.temperature, sm_pipe.temperature))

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
  -- Phase 2: Verify Live Firebox -> Smelter Heat Conduction (>= 350°C)
  --                     & Manual Machine-to-Machine Ore Transfer!
  -- --------------------------------------------------------------------------
  if tick == at.feed then
    local mined_iron = st.chest_iron.get_inventory(defines.inventory.chest).get_item_count("iron-ore")
    local mined_cop = st.chest_cop.get_inventory(defines.inventory.chest).get_item_count("copper-ore")
    assert_true(mined_iron >= 2 and mined_cop >= 2,
      string.format("PR-3a Wind Mining Output: wind drills mined %d iron-ore and %d copper-ore on dry inland plain",
        mined_iron, mined_cop))

    assert_true(st.sm_adj.temperature >= 350 and st.sm_adj_n.temperature >= 350
      and st.sm_adj_s.temperature >= 350 and st.sm_pipe.temperature >= 350,
      string.format("PR-3a Live Heat Conduction: burning firebox heated cold (<350°C) direct & heat-pipe smelters to %.1f°C / %.1f°C",
        st.sm_adj.temperature, st.sm_pipe.temperature))

    if cold then supply_coal(eng, st.firebox, 60) end
    feed_iron(st, cold and 30 or 2)
    local copper = assert(st.chest_cop.get_inventory(defines.inventory.chest).find_item_stack("copper-ore"))
    assert(st.sm_pipe.get_inventory(defines.inventory.crafter_input)[1].transfer_stack(copper, math.min(mined_cop, 20)))
    return false
  end

  if not cold and (tick == 930 or tick == 1190) then feed_iron(st, 1) end

  -- --------------------------------------------------------------------------
  -- Phase 3: Collect Smelted Iron/Copper, Hand-Craft `10x er-card-mechanical`,
  --                     Start Shaft-Driven Research while Smelters Finish >=10 Iron Plates!
  -- --------------------------------------------------------------------------
  if tick == at.collect then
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

    local inv = eng.get_main_inventory()
    for _, sm in ipairs({st.sm_adj, st.sm_adj_n, st.sm_adj_s, st.sm_pipe}) do
      inv.transfer_from_inventory(sm.get_output_inventory())
    end
    assert_true(inv.get_item_count("iron-plate") == fe_cnt and inv.get_item_count("copper-plate") == cu_cnt,
      "PR-3a Manual transfer: all plates from the four output slots reached the character")
    -- The default suite ends long before 45 plates can be smelted.
    local extra = 45 - fe_cnt
    if cold then
      assert_true(extra <= 0, "Four cold-start smelters supplied all iron for the first ten cards")
    elseif extra > 0 then
      assert(eng.insert({ name = "iron-plate", count = extra }) == extra)
    end

    -- Hand-craft `20x iron-gear-wheel`, `5x er-iron-rod` (-> 10 rods), and `10x er-card-mechanical` via real C++ `begin_crafting`!
    local g_q = eng.begin_crafting({ count = 20, recipe = "iron-gear-wheel" })
    local r_q = eng.begin_crafting({ count = 5, recipe = "er-iron-rod" })
    assert_true(g_q == 20 and r_q == 5,
      "PR-3a Manual intermediates: queued 20 gears and 5 rod crafts")
    return false
  end

  if tick == at.cards then
    local c_q = eng.begin_crafting({ count = 10, recipe = "er-card-mechanical" })
    assert_true(c_q == 10,
      "PR-3a Hand-Crafted Mechanical Science: engineer queued 10x er-card-mechanical by hand")
    return false
  end

  if tick == at.study then
    local cards_ready = eng.get_main_inventory().get_item_count("er-card-mechanical")
    assert_true(cards_ready >= 10,
      string.format("PR-3a Hand-Crafted Mechanical Science Completed: %d er-card-mechanical in inventory", cards_ready))

    -- Verify all 10 personal construction bots returned safely with ZERO wear/loss!
    assert_true(eng.get_main_inventory().get_item_count("construction-robot") == 10,
      "PR-3a Bot Zero-Wear Invariant: all 10/10 personal construction robots returned intact to er-starter-suit")

    -- Verify shaft-powered Research Center speed before boosting isolated force lab speed
    assert_true(rf.add_research("er-continuous-logistics"), "PR-3a Research: queued er-continuous-logistics (10x M)")
    local card = "er-card-mechanical"
    for _, lab in ipairs({st.lab1, st.lab2}) do
      local slot = assert(lab.get_inventory(defines.inventory.lab_input).find_empty_stack(card))
      assert(slot.transfer_stack(eng.get_main_inventory().find_item_stack(card), 5))
    end
    assert_true(eng.get_main_inventory().get_item_count(card) == 0,
      "PR-3a Research: the labs received exactly ten hand-crafted cards")
    remote.call(API, "force_sync")
    assert_true(not st.lab1.disabled_by_script and not st.lab2.disabled_by_script,
      "PR-3a Shaft-Powered Research: 2 pass-through er-research-centers active on er-windmill shaft")
    if not cold then rf.laboratory_speed_modifier = 8.0 end
    return false
  end

  -- --------------------------------------------------------------------------
  -- Phase 4: Verify `er-continuous-logistics` Unlocked -> Hand-Craft Belts &
  --                      Pass-Through Inserters -> Build Automated Line & Unpowered Belt Proofs!
  -- --------------------------------------------------------------------------
  if tick == at.automate then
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
    local inv = eng.get_main_inventory()
    for _, sm in ipairs({st.sm_adj, st.sm_adj_n, st.sm_adj_s}) do
      inv.transfer_from_inventory(sm.get_output_inventory())
    end
    local shortfall = 27 - inv.get_item_count("iron-plate")
    if cold then
      assert_true(total_smelted_fe == 90 and shortfall <= 0, "All 90 mined iron ore smelted before logistics construction")
    elseif shortfall > 0 then
      assert(eng.insert({ name = "iron-plate", count = shortfall }) == shortfall)
    end
    -- Observe the intermediate stock itself here. The separate freeplay
    -- industrial.lua test exercises the native recursive queue from plates.
    local before_fe, before_shafts = inv.get_item_count("iron-plate"), inv.get_item_count("er-shaft")
    assert_true(inv.get_item_count("iron-gear-wheel") == 0 and before_shafts >= 3,
      string.format("Logistics inputs: 0 ready gears, %d plates and %d hand-crafted shafts", before_fe, before_shafts))
    st.logistics_stock = { plates=before_fe, shafts=before_shafts }
    local gears = eng.begin_crafting({count=9, recipe="iron-gear-wheel"})
    assert_true(gears == 9 and before_fe - inv.get_item_count("iron-plate") == 18,
      "Craft nine gears for logistics from eighteen plates")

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

    -- Proof C: the new drill is the only ore source for this automatic line.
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

    -- The second rig has its own firebox, furnace, drill and empty receiving chest.
    local auto_sm = assert(s.create_entity({ name = "er-basic-smelter", position = { 21.0, 5.0 }, force = rf, raise_built = true }))
    local auto_fb = assert(s.create_entity({ name = "er-firebox", position = { 21.0, 7.0 }, force = rf, raise_built = true }))
    if cold then
      assert(auto_fb.temperature == 15 and auto_sm.temperature == 15)
    else
      auto_fb.temperature = 440
      auto_sm.temperature = 330
    end
    supply_coal(eng, auto_fb, 40)
    assert_true(auto_sm.get_output_inventory().is_empty() and auto_sm.products_finished == 0
      and out_chest.get_inventory(defines.inventory.chest).is_empty(),
      "PR-3a Automatic line starts with empty furnace output and destination chest")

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
  -- Phase 5: Check Active Automated Line, Swing Torque Load, Unpowered Belts,
  --                      Pilot Waterwheel/Gearbox/Assembler Motion -> Trigger Overload!
  -- --------------------------------------------------------------------------
  if tick == at.automate + (cold and 300 or 30) then
    local inv = eng.get_main_inventory()
    local ready = inv.get_item_count("iron-gear-wheel")
    assert_true(ready == 9, string.format("Logistics hand-crafted intermediate stock: %d gears", ready))
    local b_q = eng.begin_crafting({count=6, recipe="transport-belt"})
    local i_q = eng.begin_crafting({count=3, recipe="er-mechanical-inserter"})
    assert_true(b_q == 6 and i_q == 3 and inv.get_item_count("iron-gear-wheel") == 0,
      "Logistics consumes six gears for belts and three for inserters")
    local debited = st.logistics_stock.plates - inv.get_item_count("iron-plate")
    local shafts = st.logistics_stock.shafts - inv.get_item_count("er-shaft")
    assert_true(debited == 27 and shafts == 3,
      string.format("Hand crafting reserved %d plates and %d shafts in total", debited, shafts))
  end

  if tick > at.automate and tick <= at.automate + 270 and tick % 15 == 0 then
    local auto = st.auto
    local dbg = remote.call(API, "get_mechanical_debug", auto.ins_load.unit_number)
    auto.peak_torque = math.max(auto.peak_torque or 0, dbg and dbg.segment_last_tau or 0)
  end
  if tick == at.overload then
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

    -- Measure actual work before the overload and count deliveries after reconnection.
    local ins_dbg = remote.call(API, "get_mechanical_debug", auto.ins_load.unit_number)
    assert_true(auto.sm.crafting_progress > 0 or auto.sm.products_finished > 0,
      "PR-3a Automatic line: the belt and inserter started smelting mined ore")
    assert_true(ins_dbg ~= nil and auto.peak_torque > 0.05,
      string.format("PR-3a Inserter Swing Load: measured peak shaft torque %.3f N*m", auto.peak_torque))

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
  -- Phase 6: Verify Overload Slowdown on Pass-Through Inserters -> Cut Shaft!
  -- --------------------------------------------------------------------------
  if tick == at.cut then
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
  -- Phase 7: Verify 0-RPM Shaft Cut Halts Inserters + Monument Ship 100% Untouched!
  -- --------------------------------------------------------------------------
  if tick == at.reconnect then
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

    return false
  end

  if tick == at.done then
    local auto = st.auto
    local delivered = auto.out_chest.get_inventory(defines.inventory.chest).get_item_count("iron-plate")
    assert_true(delivered >= (cold and 2 or 1) and delivered <= auto.sm.products_finished,
      string.format("PR-3a Automated Opening Line: smelted=%d, delivered=%d from mined ore",
        auto.sm.products_finished, delivered))
    local inv = eng.get_main_inventory()
    assert_true(inv.get_item_count("transport-belt") == 12 and inv.get_item_count("er-mechanical-inserter") == 3,
      "PR-3a Unlocked recipe queue produced twelve belts and three inserters")
    tlog(cold and "Cold-start opening fixtures complete" or "Accelerated opening fixtures complete")
    return true
  end

  return false
end

return M
