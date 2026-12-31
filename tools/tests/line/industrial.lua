-- Native freeplay, seed 427520. Mining, crafting, heating and research run at
-- normal speed. Movement, building clicks and hand transfers are scripted.
-- No terrain edits, inventory grants, temperature overrides or forced updates.
local M = {}
local D = defines.direction
local I = defines.inventory
local TECH, CARD = "er-continuous-logistics", "er-card-mechanical"
local LOGISTICS = { "transport-belt", "underground-belt", "splitter", "er-mechanical-inserter" }
local SITE = { { -2, 55 }, { 26, 80 } }
local function pos(x, y) return { x = 8 + x, y = 60 + y } end
local function report(fmt, ...) log("[LINE] t=" .. game.tick .. " " .. string.format(fmt, ...)) end
local function normal(name) return { name = name, quality = "normal" } end
local function count(inv, name) return inv.get_item_count(normal(name)) end
local function chest(e) return e.get_inventory(I.chest) end
local function input(e) return e.get_inventory(I.crafter_input) end
local function output(e) return e.get_output_inventory() end

local function move(from, to, name, n)
  local before, after = count(from, name), count(to, name)
  assert(n > 0 and before >= n, "Missing " .. name .. " for manual transfer")
  local left = n
  while left > 0 do
    local src = assert(from.find_item_stack(normal(name)))
    local dst = to.find_item_stack(normal(name))
    if not dst or dst.count == dst.prototype.stack_size then
      dst = assert(to.find_empty_stack(normal(name)), "No free slot for " .. name)
    end
    local room = src.prototype.stack_size - (dst.valid_for_read and dst.count or 0)
    local take = math.min(left, src.count, room)
    assert(take > 0 and dst.transfer_stack(src, take), "Failed transfer of " .. name)
    left = left - take
  end
  assert(count(from, name) == before - n and count(to, name) == after + n, "Lost or duplicated " .. name)
end

local function build(p, name, x, y, direction)
  local before = count(p.get_main_inventory(), name)
  local stack = assert(p.get_main_inventory().find_item_stack(normal(name)), "Not crafted: " .. name)
  assert(not p.cursor_stack.valid_for_read and p.cursor_stack.transfer_stack(stack, 1))
  local opt = { position = pos(x, y), direction = direction or D.north }
  assert(p.can_build_from_cursor(opt), "Cannot place " .. name .. " at " .. x .. "," .. y)
  p.build_from_cursor(opt)
  local e = assert(p.surface.find_entity(name, opt.position), "Placement failed: " .. name)
  assert(p.clear_cursor() and e.quality.name == "normal")
  assert(count(p.get_main_inventory(), name) == before - 1, "Build cost: " .. name)
  return e
end

local function craft(p, name, n)
  assert(p.force.recipes[name].enabled, "Locked recipe: " .. name)
  assert(p.begin_crafting{recipe = name, count = n} == n, "Cannot handcraft " .. n .. "x " .. name)
end

local function verify_logistics(force, enabled)
  assert(force.technologies[TECH].researched == enabled)
  for _, name in ipairs(LOGISTICS) do assert(force.recipes[name].enabled == enabled, name) end
end

local function begin(p)
  assert(remote.interfaces.freeplay and remote.call("freeplay", "get_init_ran"))
  if p.controller_type == defines.controllers.cutscene then p.exit_cutscene() end
  assert(p.character and p.controller_type == defines.controllers.character and not p.cheat_mode)
  assert(p.force.manual_crafting_speed_modifier == 0 and p.force.laboratory_speed_modifier == 0)
  assert(p.character_crafting_speed_modifier == 0 and p.character_mining_speed_modifier == 0)
  local s, inv = p.surface, p.get_main_inventory()
  assert(s.count_tiles_filtered{area = SITE, collision_mask = "water_tile"} == 0)
  assert(not s.can_place_entity{name = "er-waterwheel", position = pos(4.5, 0.5), force = p.force})
  assert(count(inv, "construction-robot") == 10 and count(inv, "repair-pack") == 10
    and inv.get_item_count() == 20, "Unexpected starter materials")
  assert(p.get_inventory(I.character_armor)[1].name == "er-starter-suit")
  verify_logistics(p.force, false)
  assert(not p.force.technologies["er-practice-thermal"].researched)
  local wrecks, ship = {}, false
  for _, e in pairs(s.find_entities_filtered{type = "container"}) do
    if e.name:find("^crash%-site%-spaceship") then
      wrecks[#wrecks + 1] = { e = e, hp = e.health, items = serpent.line(chest(e).get_contents()) }
      ship = ship or e.name == "crash-site-spaceship"
    end
  end
  assert(ship and #wrecks > 1, "Expected the freeplay ship and debris")
  report("freeplay %s, dry worksite, empty material inventory, %d salvage containers", s.name, #wrecks)
  storage.industry = { phase = "stone", wrecks = wrecks }
end

-- Native mining_state includes character mining time and resource depletion.
local function mine(p, st, resource)
  if st.target and st.target.valid then return end
  local filter = resource and { name = resource } or { type = "tree" }
  filter.position, filter.radius = {0, 0}, 140
  for _, e in pairs(p.surface.find_entities_filtered(filter)) do
    local nearby = p.surface.find_non_colliding_position("character", e.position, 2, 0.25)
    if nearby and p.teleport(nearby) and p.can_reach_entity(e) then
      p.selected = e
      if p.selected == e then
        p.mining_state = {mining = true, position = e.position}
        st.target = e
        return
      end
    end
  end
  error("No accessible " .. (resource or "trees") .. " near spawn")
end

local function gather(p, st)
  local inv = p.get_main_inventory()
  if st.phase == "stone" and count(inv, "stone") >= 126 then
    p.mining_state = { mining = false }
    st.target, st.phase = nil, "wood"
    report("hand mined %d stone", count(inv, "stone"))
  elseif st.phase == "wood" and count(inv, "wood") >= 84 then
    -- Start the eight fallback crafts while chopping fuel.
    craft(p, "er-windmill-wood-fallback", 2)
    craft(p, "er-shaft-wood-fallback", 9)
    craft(p, "er-mechanical-drill-wood-fallback", 1)
    craft(p, "er-firebox-stone-fallback", 2)
    craft(p, "er-basic-smelter-stone-fallback", 2)
    craft(p, "er-heat-pipe-stone-fallback", 2)
    craft(p, "er-research-center-wood-fallback", 1)
    craft(p, "er-hand-crank-wood-fallback", 1)
    craft(p, "wooden-chest", 1)
    st.phase = "fuel"
  elseif st.phase == "fuel" and count(inv, "wood") >= 240 then
    p.mining_state = { mining = false }
    p.selected = nil
    st.target, st.phase = nil, "build"
    report("hand gathered wood for all eight fallbacks and %d wood fuel", count(inv, "wood"))
    return
  end
  mine(p, st, st.phase == "stone" and "stone" or nil)
end

local function assemble(p, st)
  local inv = p.get_main_inventory()
  assert(count(inv, "er-hand-crank") == 1)
  assert(p.teleport(pos(-1, 4)))
  build(p, "er-windmill", 4.5, 0.5)
  build(p, "er-shaft", 2.5, 0.5)
  st.drill = build(p, "er-mechanical-drill", 0.5, 0.5, D.south)
  st.box = build(p, "wooden-chest", 0.5, 2.5)
  assert(chest(st.box).is_empty())
  st.near = build(p, "er-basic-smelter", 2, 7)
  st.fire = build(p, "er-firebox", 2, 9)
  st.far = build(p, "er-basic-smelter", -4, 7)
  build(p, "er-heat-pipe", -4.5, 8.5)
  build(p, "er-heat-pipe", -4.5, 9.5)
  st.remote_fire = build(p, "er-firebox", -4, 11)
  assert(p.teleport(pos(11, 4)))
  st.lab = build(p, "er-research-center", 10.5, 0.5)
  st.link = build(p, "er-shaft", 12.5, 0.5)
  build(p, "er-windmill", 14.5, 0.5)
  assert(p.teleport(pos(-1, 6)))
  for _, e in ipairs({st.near, st.far, st.fire, st.remote_fire}) do
    assert(e.temperature == 15 and p.can_reach_entity(e), "Not cold or unreachable: " .. e.name)
  end
  for _, fire in ipairs({st.fire, st.remote_fire}) do
    move(inv, fire.burner.inventory, "wood", 120)
  end
  st.started = game.tick
  st.layout = {{key = "near", sm = st.near, fire = st.fire}, {key = "far", sm = st.far, fire = st.remote_fire}}
  st.phase = "smelt"
  report("cold start: two 15 C fireboxes, 120 wood each; direct vs two pipes")
end

local function inspect(e)
  return remote.call("engineering_revolution", "get_entity_info", e.unit_number)
end

local function smelt(p, st)
  local inv, t = p.get_main_inventory(), game.tick
  if not st.ore and count(chest(st.box), "iron-ore") >= 57 then
    assert(p.can_reach_entity(st.box) and p.can_reach_entity(st.near) and p.can_reach_entity(st.far))
    move(chest(st.box), inv, "iron-ore", 57)
    move(inv, input(st.near), "iron-ore", 27)
    move(inv, input(st.far), "iron-ore", 30)
    assert(st.near.temperature < 350 and st.far.temperature < 350)
    st.ore = t
    report("wind mining: moved 57 iron ore by hand from chest to cold smelters")
  end
  for _, line in ipairs(st.layout) do
    local sm, burner = line.sm, line.fire.burner
    if not line.hot and sm.temperature >= 350 then
      line.hot = t
      report("%s reached 350 C after %d ticks", line.key, t - st.started)
    end
    if not line.first and sm.products_finished > 0 then
      line.first = t
      assert(st.ore and line.hot)
      local spent = 120 - count(burner.inventory, "wood")
      line.used = spent * prototypes.item.wood.fuel_value - burner.remaining_burning_fuel
      report("%s first plate after %d ticks, %.2f MJ of wood burned", line.key, t - st.started, line.used / 1e6)
      if sm == st.near then
        assert(st.far.temperature < 350 and st.far.products_finished == 0)
        -- Reserve wood for relighting. Let the direct furnace run out on its own.
        move(st.fire.burner.inventory, inv, "wood", 40)
      end
    elseif not line.tenth and sm.products_finished == 10 then
      line.tenth = t
    end
  end
  local made = st.near.products_finished + st.far.products_finished
  if not st.thermal and p.force.technologies["er-practice-thermal"].researched then
    assert(made == 10 and p.force.recipes["er-card-thermal"].enabled)
    st.thermal = true
    report("thermal practice unlocked on the tenth plate")
  end
  if made < 45 then return end
  local a, b = st.layout[1], st.layout[2]
  assert(a.hot < b.hot and a.first < b.first and a.used < b.used)
  local near_time, far_time = a.tenth - a.first, b.tenth - b.first
  assert(math.abs(near_time - far_time) <= 1, "A fully supplied pipe run must sustain the same output")
  report("two pipes added %d ticks and %.2f MJ to first plate, plates 2-10 took %d vs %d ticks",
    b.first - a.first, (b.used - a.used) / 1e6, near_time, far_time)
  assert(st.thermal and made == 45)
  for _, e in ipairs({st.near, st.far}) do
    assert(p.can_reach_entity(e))
    move(output(e), inv, "iron-plate", e.products_finished)
  end
  assert(count(inv, "iron-plate") == 45)
  verify_logistics(p.force, false)
  craft(p, CARD, 10)
  assert(count(inv, "iron-plate") == 0 and p.force.add_research(TECH))
  assert(p.teleport(pos(11, 4)))
  st.science, st.loaded, st.phase = t, 0, "research"
  report("first 45 smelted plates queued for 10 hand-made mechanical cards")
end

local function research(p, st)
  local inv, force = p.get_main_inventory(), p.force
  local now = game.tick
  if now == st.science + 90 then
    assert(force.research_progress == 0)
    local view = inspect(st.lab)
    local rpm = remote.call("engineering_revolution", "get_mechanical_debug", st.lab.unit_number).rpm
    assert(st.lab.status == defines.entity_status.missing_science_packs and rpm > 0)
    assert(view.status_level == "warn" and view.bottlenecks[1]:find(CARD, 1, true))
    assert(view.metrics[#view.metrics].value:find(string.format("%.1f RPM", rpm), 1, true))
    report("powered empty lab at %.1f RPM correctly reports missing %s", rpm, CARD)
  end
  local ready = count(inv, CARD)
  if ready > 0 then
    assert(p.can_reach_entity(st.lab))
    move(inv, st.lab.get_inventory(I.lab_input), CARD, ready)
    st.loaded = st.loaded + ready
    if st.loaded == 1 then report("first card entered lab") end
  end
  if not st.cut and force.research_progress > 0.1 then
    assert(p.can_reach_entity(st.link) and p.mine_entity(st.link))
    st.cut = now
  elseif st.cut and now == st.cut + 90 then
    assert(st.lab.disabled_by_script and inspect(st.lab).status_level == "error")
    st.paused = force.research_progress
  elseif st.cut and now == st.cut + 390 then
    assert(st.paused == force.research_progress and not force.technologies[TECH].researched)
    st.link = build(p, "er-shaft", 12.5, 0.5)
    report("shaft cut held research at %.2f%% for 300 ticks; shaft replaced", st.paused * 100)
  end
  if not force.technologies[TECH].researched then return end
  local stats = force.get_item_production_statistics(p.surface)
  assert(st.paused and st.loaded == 10 and st.lab.get_item_count(CARD) == 0)
  assert(stats.get_input_count(normal(CARD)) == 10 and stats.get_output_count(normal(CARD)) == 10)
  report("completed continuous logistics, ten normal cards made and consumed")
  verify_logistics(force, true)
  assert(p.teleport(pos(-1, 6)))
  assert(st.near.products_finished == 27 and st.far.products_finished == 30)
  assert(count(output(st.near), "iron-plate") == 0 and p.can_reach_entity(st.far))
  move(output(st.far), inv, "iron-plate", 12)
  craft(p, "transport-belt", 2)
  craft(p, "er-mechanical-inserter", 2)
  st.phase = "automate"
end

local function automate(p, st)
  local inv = p.get_main_inventory()
  assert(count(inv, "transport-belt") == 4 and count(inv, "er-mechanical-inserter") == 2)
  assert(count(inv, "iron-plate") == 0 and count(inv, "iron-gear-wheel") == 0)
  assert(input(st.near).is_empty() and output(st.near).is_empty())
  assert(p.teleport(pos(-1, 4)))
  -- Reuse the original drill, furnace and box. No ore or plates are transferred
  -- after this point. Only the live drill can put ore on this new belt.
  assert(p.can_reach_entity(st.box) and p.mine_entity(st.box))
  build(p, "transport-belt", 0.5, 2.5, D.south)
  build(p, "transport-belt", 0.5, 3.5, D.south)
  build(p, "transport-belt", 0.5, 4.5, D.east)
  st.belt = build(p, "transport-belt", 1.5, 4.5, D.east)
  st.loader = build(p, "er-mechanical-inserter", 1.5, 5.5, D.north)
  st.unloader = build(p, "er-mechanical-inserter", 2.5, 5.5, D.south)
  st.box = build(p, "wooden-chest", 2.5, 4.5)
  for y = 2.5, 5.5 do build(p, "er-shaft", 4.5, y) end
  build(p, "er-shaft", 3.5, 5.5)
  assert(chest(st.box).is_empty() and st.near.crafting_progress == 0)
  for _, e in pairs(p.surface.find_entities_filtered{area = SITE, force = p.force}) do
    assert(e.quality.name == "normal")
    for _, connector in pairs(e.get_wire_connectors(false)) do assert(connector.connection_count == 0) end
    if e.type == "transport-belt" then
      for i = 1, 2 do assert(e.get_transport_line(i).get_item_count() == 0) end
    end
  end
  st.start_count, st.last_delivery, st.delivered = st.near.products_finished, game.tick, 0
  st.phase = "run"
  report("automatic: reused miner, box and smelter; all belt, input, output and box slots empty")
end

local function holding(e, name)
  local stack = e.held_stack
  return stack.valid_for_read and stack.name == name and stack.quality.name == "normal"
end

local function verify_wrecks(st)
  for _, wreck in ipairs(st.wrecks) do
    assert(wreck.e.valid and wreck.e.health == wreck.hp and serpent.line(chest(wreck.e).get_contents()) == wreck.items,
      "Freeplay wreckage changed")
  end
end

local function run(p, st)
  local sm, fire, now = st.near, st.fire, game.tick
  if not st.belt_ore then
    for i = 1, 2 do
      if st.belt.get_transport_line(i).get_item_count("iron-ore") > 0 then st.belt_ore = true end
    end
  end
  st.moved_ore = st.moved_ore or holding(st.loader, "iron-ore")
  st.moved_plate = st.moved_plate or holding(st.unloader, "iron-plate")
  local delivered = count(chest(st.box), "iron-plate")
  if delivered > st.delivered then
    assert(st.belt_ore and st.moved_ore and st.moved_plate)
    assert(delivered <= sm.products_finished - st.start_count)
    if st.delivered == 0 then report("first automatically smelted plate delivered") end
    if st.refuel and not st.restarted then
      st.restarted = now
      assert(now - st.refuel < 480 and inspect(sm).status_level == "ok")
      report("first delivery after refueling in %d ticks", now - st.refuel)
    end
    st.last_delivery, st.delivered = now, delivered
  end
  if not st.refuel and now - st.last_delivery == 420 then
    st.progress = sm.crafting_progress
  end
  if not st.refuel and now - st.last_delivery == 720 then
    assert(delivered > 0 and delivered == sm.products_finished - st.start_count)
    assert(fire.burner.inventory.is_empty() and fire.burner.remaining_burning_fuel <= 0)
    local ore = count(input(sm), "iron-ore")
    local hopper = remote.call("engineering_revolution", "get_hopper_state", sm.unit_number)
    for _, item in ipairs(hopper and hopper.items or {}) do
      assert(item.name == "iron-ore" and item.quality == "normal")
      ore = ore + item.count
    end
    assert(ore > 0 and sm.crafting_progress > 0, "Fuel outage must occur during an ore-fed craft")
    local view = inspect(sm)
    assert(st.progress == sm.crafting_progress and sm.energy == 0)
    assert(sm.status ~= defines.entity_status.working and view.status_level == "error")
    local burner = inspect(fire)
    assert(view.metrics[3].value == "None" and burner.status_level == "error")
    assert(burner.bottlenecks[1]:find("wood", 1, true))
    report("fuel exhausted, %d automatic plates, no delivery for 720 ticks, %s, 0 J", delivered, view.status_text)
    assert(p.can_reach_entity(fire))
    move(p.get_main_inventory(), fire.burner.inventory, "wood", 40)
    st.refuel, st.at_stop = now, delivered
  elseif st.restarted and delivered >= st.at_stop + 40 then
    report("sustained %d further automatic deliveries in %d ticks", delivered - st.at_stop - 1, now - st.restarted)
    verify_wrecks(st)
    local stats = p.force.get_item_production_statistics(p.surface)
    local plates = stats.get_input_count(normal("iron-plate"))
    assert(plates == st.near.products_finished + st.far.products_finished and plates == 57 + delivered)
    report("PASS %d plates, %d automatic, %d after refuel, wreckage intact, normal quality, no wiring",
      plates, delivered, delivered - st.at_stop)
    if script.test_arg == "industrial-soak" then
      st.phase = "coal"
    else
      script.finish_test(true)
    end
  end
end

-- Optional one-hour load test. In the --mode industrial run folder use the
-- same config, mods and fresh.zip with --test-arg industrial-soak --test-ticks 340000.
-- Keep the original miner, belt, arms, smelter and chest throughout the swap.
local function reroute(p, st)
  local inv = p.get_main_inventory()
  if count(inv, "coal") < 400 then
    mine(p, st, "coal")
    return
  end
  p.mining_state = {mining = false}
  p.selected = nil
  assert(p.teleport(pos(-1, 6)))
  assert(st.near.energy == 0 and st.fire.burner.inventory.is_empty())
  assert(st.near.status ~= defines.entity_status.working and inspect(st.near).status_level == "error")
  assert(p.can_reach_entity(st.fire) and p.mine_entity(st.fire))
  for _, y in ipairs({8.5, 9.5}) do
    local pipe = assert(p.surface.find_entity("er-heat-pipe", pos(-4.5, y)))
    assert(p.can_reach_entity(pipe) and p.mine_entity(pipe))
    build(p, "er-heat-pipe", 1.5, y)
  end
  st.fire = build(p, "er-firebox", 2, 11)
  st.base = count(chest(st.box), "iron-plate")
  assert(st.base > st.delivered and st.base < 100 and st.fire.temperature == 15)
  move(inv, st.fire.burner.inventory, "coal", 100)
  chest(st.box).set_bar(2)
  st.swapped, st.phase = game.tick, "soak"
  report("rerouted same furnace through two recovered pipes; switched wood to hand-mined coal at %d plates", st.base)
end

local function soak(p, st)
  local sm, box, now = st.near, chest(st.box), game.tick
  local delivered = count(box, "iron-plate")
  local fuel, inv = st.fire.burner.inventory, p.get_main_inventory()
  if fuel.is_empty() and count(inv, "coal") > 0 then
    assert(p.can_reach_entity(st.fire))
    move(inv, fuel, "coal", 100)
    report("replenished 100 hand-mined coal; %d plates delivered", delivered)
  end
  if not st.first_coal then
    if delivered > st.base then
      st.first_coal = now
      report("first plate after switching to coal and two pipes in %d ticks", now - st.swapped)
    end
    return
  end
  if not st.blocked then
    if sm.status == defines.entity_status.full_output then
      assert(delivered == 100 and not output(sm).is_empty())
      st.blocked, st.blocked_count = now, sm.products_finished
      assert(inspect(sm).status_level == "warn")
      report("restricted box saturated at %d plates, furnace stopped with %d plates in output",
        delivered, count(output(sm), "iron-plate"))
    end
    return
  end
  if not st.unbarred and now - st.blocked >= 900 then
    assert(sm.products_finished == st.blocked_count and delivered == 100)
    assert(p.can_reach_entity(st.box))
    box.set_bar()
    st.unbarred = now
    report("opened box after 900 ticks with no new production")
  elseif st.unbarred and not st.cleared and delivered > 100 and sm.products_finished > st.blocked_count then
    st.cleared = now
    report("automatic unloading and smelting recovered within %d ticks", now - st.unbarred)
  end
  if now - st.first_coal < 216000 then return end
  assert(st.cleared and delivered - st.base >= 1050 and sm.status == defines.entity_status.working)
  local pending = count(output(sm), "iron-plate")
  if holding(st.unloader, "iron-plate") then pending = pending + st.unloader.held_stack.count end
  local made = p.force.get_item_production_statistics(p.surface).get_input_count(normal("iron-plate"))
  assert(made == 57 + delivered + pending and made == sm.products_finished + st.far.products_finished)
  verify_wrecks(st)
  report("SOAK PASS 216000 ticks on piped coal, delivered %d new plates, %d total in box, %d made",
    delivered - st.base, delivered, made)
  script.finish_test(true)
end

function M.tick(tick, mode)
  if (mode ~= "industrial" and mode ~= "industrial-soak") or tick < 15 then return end
  local p = assert(game.get_player(1))
  if tick == 15 then begin(p) end
  local st = storage.industry
  if st.phase == "stone" or st.phase == "wood" or st.phase == "fuel" then
    gather(p, st)
  elseif st.phase == "build" and p.crafting_queue_size == 0 then
    assemble(p, st)
  elseif st.phase == "smelt" then
    smelt(p, st)
  elseif st.phase == "research" then
    research(p, st)
  elseif st.phase == "automate" and p.crafting_queue_size == 0 then
    automate(p, st)
  elseif st.phase == "run" then
    run(p, st)
  elseif st.phase == "coal" then
    reroute(p, st)
  elseif st.phase == "soak" and tick % 15 == 0 then
    soak(p, st)
  end
  local limit = mode == "industrial-soak" and 339900 or 49900
  if tick >= limit then error("Industrial timeout: " .. st.phase) end
end
return M
