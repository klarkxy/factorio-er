-- Native freeplay, seed 427520. Mining, crafting, heating and research run at
-- normal speed. Movement, building clicks and hand transfers are scripted.
-- No terrain edits, inventory grants, temperature overrides or forced updates.
local M = {}
local D = defines.direction
local I = defines.inventory
local TECH, CARD = "er-continuous-logistics", "er-card-mechanical"
local LOGISTICS = { "transport-belt", "underground-belt", "splitter", "er-mechanical-inserter" }
local SITE = { { -2, 55 }, { 26, 80 } }
local START = {
  ["construction-robot"] = 10, ["repair-pack"] = 10,
  ["er-windmill"] = 1, ["er-shaft"] = 6, ["er-mechanical-drill"] = 1,
  ["er-firebox"] = 1, ["er-heat-pipe"] = 2, ["er-basic-smelter"] = 1
}
local COLD_BATCH = 13
local WOOD, REFUEL = 3, 4
local HOUR = 60 * 60 * 60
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

-- Count the actual recipe batches, including rod leftovers shared between
-- cards and replacement shafts. The native character still crafts every item.
local function plan(force)
  local tech = force.technologies[TECH]
  local packs = tech.research_unit_ingredients
  assert(#packs == 1 and packs[1].name == CARD and packs[1].amount == 1 and tech.research_unit_count == 5,
    "Continuous logistics must cost exactly five mechanical cards at default research cost")
  local cards = tech.research_unit_count * packs[1].amount
  report("continuous logistics: %d units at %.1f seconds each", tech.research_unit_count, tech.research_unit_energy / 60)
  -- One shaft each for the drill and lab, five more to reach the two arms.
  local need = { ["er-shaft"] = 1 + 1 + 5 - START["er-shaft"] }
  local function batches(name, quantity)
    local recipe = force.recipes[name]
    local product = recipe.products[1]
    assert(product.name == name and product.amount > 0, "Unexpected product for " .. name)
    local n = math.ceil(quantity / product.amount)
    for _, ingredient in ipairs(recipe.ingredients) do
      local key = ingredient.name
      need[key] = (need[key] or 0) + n * ingredient.amount
    end
    return n
  end
  batches("er-research-center", 1)
  assert(batches(CARD, cards) == cards, "Expected one mechanical card per hand craft")
  batches("iron-chest", 1)
  local belts = batches("transport-belt", 4)
  batches("er-mechanical-inserter", 2)
  local shafts = batches("er-shaft", need["er-shaft"])
  batches("iron-gear-wheel", need["iron-gear-wheel"])
  batches("er-iron-rod", need["er-iron-rod"])
  return {cards = cards, iron = need["iron-plate"], copper = need["copper-plate"], shafts = shafts, belts = belts}
end

local function begin(p, recovery, soak)
  assert(remote.interfaces.freeplay and remote.call("freeplay", "get_init_ran"))
  if p.controller_type == defines.controllers.cutscene then p.exit_cutscene() end
  assert(p.character and p.controller_type == defines.controllers.character and not p.cheat_mode)
  assert(p.force.manual_crafting_speed_modifier == 0 and p.force.laboratory_speed_modifier == 0)
  assert(p.character_crafting_speed_modifier == 0 and p.character_mining_speed_modifier == 0)
  local s, inv = p.surface, p.get_main_inventory()
  assert(s.count_tiles_filtered{area = SITE, collision_mask = "water_tile"} == 0)
  assert(not s.can_place_entity{name = "er-waterwheel", position = pos(4.5, 0.5), force = p.force})
  local total = 0
  local shafts, pipes = count(inv, "er-shaft"), count(inv, "er-heat-pipe")
  report("starter inventory: %d shafts, %d heat pipes", shafts, pipes)
  if shafts ~= START["er-shaft"] or pipes ~= START["er-heat-pipe"] then
    local created, ship = remote.call("freeplay", "get_created_items"), remote.call("freeplay", "get_ship_items")
    report("first player after crash: created %d shafts/%d pipes, ship %d shafts/%d pipes, recovery=%s",
      created["er-shaft"] or 0, created["er-heat-pipe"] or 0, ship["er-shaft"] or 0, ship["er-heat-pipe"] or 0,
      tostring(recovery))
  end
  -- Check actual post-crash inventory. The native scenario can debit items
  -- that appear in both created_items and ship_items from the first player.
  for name, n in pairs(START) do
    assert(count(inv, name) == n, string.format("Expected %d %s in starter inventory, got %d", n, name, count(inv, name)))
    total = total + n
  end
  assert(inv.get_item_count() == total, "Expected only the starter kit, bots and repair packs")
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
  local bill = plan(p.force)
  report("freeplay %s, dry worksite (8,60), starter kit, no raw materials, %d salvage containers", s.name, #wrecks)
  report("target: %d mechanical cards, %d iron plates, %d copper plates including automation", bill.cards, bill.iron, bill.copper)
  storage.industry = { phase = recovery and "recover" or "wood", wrecks = wrecks, bill = bill,
    soak = soak, recovery = recovery and { step = 1 } or nil }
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

local function gathered(p, st, name, amount)
  if count(p.get_main_inventory(), name) < amount then
    if name == "wood" then mine(p, st) else mine(p, st, name) end
    return false
  end
  p.mining_state = {mining = false}
  p.selected, st.target = nil, nil
  return true
end

-- Optional zero-link run. Set aside any starting shafts and pipes, then
-- hand-mine and rebuild both stacks without ever touching the wreckage.
local START_MATERIALS = {{"wood", 6}, {"iron-ore", 10}, {"copper-ore", 4}}
local function recover(p, st)
  local inv, r = p.get_main_inventory(), st.recovery
  local task = START_MATERIALS[r.step]
  if task then
    if gathered(p, st, task[1], task[2]) then r.step = r.step + 1 end
  elseif not r.box then
    if not r.queued then
      craft(p, "wooden-chest", 1)
      r.queued = true
    elseif p.crafting_queue_size == 0 then
      assert(p.teleport(pos(-1, 4)))
      r.box = build(p, "wooden-chest", -1.5, 7.5)
      for _, name in ipairs({"er-shaft", "er-heat-pipe"}) do
        local n = count(inv, name)
        if n > 0 then move(inv, chest(r.box), name, n) end
      end
      assert(count(inv, "er-shaft") == 0 and count(inv, "er-heat-pipe") == 0)
      r.sm = build(p, "er-basic-smelter", 2, 7)
      r.fire = build(p, "er-firebox", 2, 9)
      move(inv, input(r.sm), "iron-ore", 10)
      move(inv, r.fire.burner.inventory, "wood", 4)
      report("recovery: no shafts or pipes; heating hand-mined ore with adjacent starter firebox")
    end
  elseif not st.thermal then
    if not p.force.technologies["er-practice-thermal"].researched then return end
    assert(count(output(r.sm), "iron-plate") == 10 and p.force.recipes["er-heat-pipe"].enabled)
    move(output(r.sm), inv, "iron-plate", 10)
    move(inv, input(r.sm), "copper-ore", 4)
    st.thermal = true
    report("thermal practice unlocked on the tenth plate")
  elseif not r.crafting then
    if count(output(r.sm), "copper-plate") < 4 then return end
    move(output(r.sm), inv, "copper-plate", 4)
    assert(p.can_reach_entity(r.sm) and p.mine_entity(r.sm))
    assert(p.can_reach_entity(r.fire) and p.mine_entity(r.fire))
    craft(p, "er-shaft", 3)
    craft(p, "er-heat-pipe", 2)
    r.crafting = true
  elseif p.crafting_queue_size == 0 then
    -- Quarantine the surplus, so the normal opening must still pay its full bill.
    move(inv, chest(r.box), "iron-plate", 3)
    move(inv, chest(r.box), "er-iron-rod", 1)
    assert(count(inv, "er-shaft") == START["er-shaft"] and count(inv, "er-heat-pipe") == START["er-heat-pipe"])
    report("recovery: hand crafted all 6 shafts and 2 pipes from 10 iron and 4 copper; surplus stored")
    st.phase = "wood"
  end
end

local function start_drill(p, st)
  assert(p.teleport(pos(-1, 4)))
  build(p, "er-windmill", 4.5, 0.5)
  st.drill_link = build(p, "er-shaft", 2.5, 0.5)
  st.drill = build(p, "er-mechanical-drill", 0.5, 0.5, D.south)
  st.box = build(p, "wooden-chest", 0.5, 2.5)
  assert(chest(st.box).is_empty())
  st.mining, st.phase = game.tick, "stone"
  report("starter windmill drives mechanical drill at (8.5,60.5); wooden ore chest empty")
end

local function gather(p, st)
  if st.phase == "wood" and gathered(p, st, "wood", 2) then
    craft(p, "wooden-chest", 1)
    st.phase = "drill"
  elseif st.phase == "drill" and p.crafting_queue_size == 0 then
    start_drill(p, st)
  elseif st.phase == "stone" and gathered(p, st, "stone", 10) then
    -- The second hearth is made with the ordinary opening recipes. No metal,
    -- no salvaged material and no need to unlock heat pipes first.
    craft(p, "er-firebox", 1)
    craft(p, "er-basic-smelter", 1)
    assert(count(p.get_main_inventory(), "stone") == 0)
    st.phase = "copper"
  elseif st.phase == "copper" and gathered(p, st, "copper-ore", st.bill.copper) then
    st.phase = "coal-start"
  elseif st.phase == "coal-start" and gathered(p, st, "coal", 2) then
    st.phase = "fuel"
  elseif st.phase == "fuel" and gathered(p, st, "wood", 2 * WOOD + REFUEL) then
    st.phase = "build"
    report("hand mined 10 stone, %d copper ore and 2 coal, gathered wood for firing and restart", st.bill.copper)
  end
end

local function assemble(p, st)
  local inv = p.get_main_inventory()
  assert(count(inv, "er-basic-smelter") == 2 and count(inv, "er-firebox") == 2)
  assert(p.teleport(pos(-1, 4)))
  st.near = build(p, "er-basic-smelter", 2, 7)
  st.fire = build(p, "er-firebox", 2, 9)
  st.far = build(p, "er-basic-smelter", -4, 7)
  local watts = st.near.prototype.get_max_energy_usage() * 60
  assert(watts == 90000 and st.near.crafting_speed == 2 and st.far.crafting_speed == 2,
    "Expected normal-quality 90 kW, speed 2 basic smelters")
  st.cycle = 60 * p.force.recipes["iron-plate"].energy / st.near.crafting_speed
  report("basic smelter: %.1f kW, %.1fx, %.1f ticks per plate", watts / 1000, st.near.crafting_speed, st.cycle)
  build(p, "er-heat-pipe", -4.5, 8.5)
  build(p, "er-heat-pipe", -4.5, 9.5)
  st.remote_fire = build(p, "er-firebox", -4, 11)
  assert(p.teleport(pos(-1, 6)))
  st.layout = {{key = "near", sm = st.near, fire = st.fire}, {key = "far", sm = st.far, fire = st.remote_fire}}
  st.phase = "ore"
end

local function ignite(p, st)
  local inv, n = p.get_main_inventory(), st.bill.iron
  if count(chest(st.box), "iron-ore") < COLD_BATCH * 2 then return end
  assert(p.can_reach_entity(st.box) and count(inv, "iron-ore") == 0)
  move(chest(st.box), inv, "iron-ore", COLD_BATCH * 2)
  report("wind mining: %d iron ore from chest in %d ticks", COLD_BATCH * 2, game.tick - st.mining)
  -- Feed both cold furnaces before lighting them. Otherwise a fast new
  -- firebox can finish heating while we are still waiting for the ore.
  for i, line in ipairs(st.layout) do
    for _, e in ipairs({line.sm, line.fire}) do
      assert(e.temperature == 15 and p.can_reach_entity(e), "Not cold or unreachable: " .. e.name)
    end
    line.ore = i == 1 and math.floor(n / 2) or math.ceil(n / 2)
    assert(line.ore >= COLD_BATCH)
    move(inv, input(line.sm), "iron-ore", COLD_BATCH)
    move(inv, line.fire.burner.inventory, "coal", 1)
  end
  -- Isolate the mine while both furnaces work off the measured batches.
  assert(p.can_reach_entity(st.drill_link) and p.mine_entity(st.drill_link))
  st.started, st.phase = game.tick, "smelt"
  report("cold start: two 15 C fireboxes, one coal each; direct vs two pipes")
end

local function inspect(e)
  return remote.call("engineering_revolution", "get_entity_info", e.unit_number)
end

local function check_drill(p, st, elapsed)
  local n = count(chest(st.box), "iron-ore")
  if elapsed == 90 then
    assert(st.drill.disabled_by_script, "Mine still powered without its shaft")
    st.held_ore = n
  elseif elapsed == 390 then
    assert(st.drill.disabled_by_script and st.held_ore == n, "Disconnected drill kept mining")
    st.drill_link = build(p, "er-shaft", 2.5, 0.5)
  elseif elapsed > 390 and n > st.held_ore then
    assert(not st.drill.disabled_by_script)
    st.drill_resumed = true
    report("mine stopped for 300 ticks without its shaft; first new ore %d ticks after reconnect", elapsed - 390)
  end
end

local function smelt(p, st)
  local inv, t = p.get_main_inventory(), game.tick
  if not st.drill_resumed then check_drill(p, st, t - st.started) end
  for _, line in ipairs(st.layout) do
    local sm, burner = line.sm, line.fire.burner
    if not line.hot and sm.temperature >= 350 then
      line.hot = t
      report("%s reached 350 C after %d ticks", line.key, t - st.started)
    end
    if not line.first and sm.products_finished > 0 then
      line.first = t
      assert(line.hot)
      line.used = prototypes.item.coal.fuel_value - burner.remaining_burning_fuel
      report("%s first plate after %d ticks, %.3f MJ of coal burned", line.key, t - st.started, line.used / 1e6)
    elseif not line.batch and sm.products_finished == COLD_BATCH then
      assert(count(output(sm), "iron-plate") == COLD_BATCH)
      line.batch = t
      report("%s delivered %d plates from one coal at %d ticks, %.3f MJ burned", line.key, COLD_BATCH,
        t - st.started, (prototypes.item.coal.fuel_value - burner.remaining_burning_fuel) / 1e6)
    end
  end
  local made = st.near.products_finished + st.far.products_finished
  if not st.thermal and p.force.technologies["er-practice-thermal"].researched then
    assert(made == 10 and p.force.recipes["er-card-thermal"].enabled)
    st.thermal = true
    report("thermal practice unlocked on the tenth plate")
  end
  if not st.fed then
    local a, b = st.layout[1], st.layout[2]
    if not (a.batch and b.batch) then
      assert(t - st.started < 3600, "One coal must smelt 13 plates from cold, including through two pipes")
      return
    end
    assert(st.drill_resumed, "Drill never resumed after shaft replacement")
    local rest = st.bill.iron - COLD_BATCH * 2
    if count(chest(st.box), "iron-ore") < rest then return end
    assert(a.hot < b.hot and a.first < b.first and a.used < b.used)
    local near_time, far_time = a.batch - a.first, b.batch - b.first
    assert(math.abs(near_time - (COLD_BATCH - 1) * st.cycle) <= 1, "Direct heating below rated speed")
    assert(math.abs(near_time - far_time) <= 1, "A fully supplied pipe run must sustain the same output")
    report("two pipes added %d ticks and %.3f MJ to first plate, plates 2-%d took %d vs %d ticks",
      b.first - a.first, (b.used - a.used) / 1e6, COLD_BATCH, near_time, far_time)
    assert(p.can_reach_entity(st.box))
    move(chest(st.box), inv, "iron-ore", rest)
    for _, line in ipairs(st.layout) do
      move(inv, input(line.sm), "iron-ore", line.ore - COLD_BATCH)
      move(inv, line.fire.burner.inventory, "wood", WOOD)
    end
    st.fed = t
  end
  if made < st.bill.iron then return end
  assert(st.thermal and made == st.bill.iron)
  for _, line in ipairs(st.layout) do
    assert(p.can_reach_entity(line.sm) and line.sm.products_finished == line.ore)
    move(output(line.sm), inv, "iron-plate", line.ore)
  end
  assert(count(inv, "iron-plate") == st.bill.iron)
  move(inv, input(st.far), "copper-ore", st.bill.copper)
  st.phase = "lab"
end

local function make_lab(p, st)
  local inv = p.get_main_inventory()
  if count(output(st.far), "copper-plate") < st.bill.copper then return end
  assert(p.can_reach_entity(st.far))
  move(output(st.far), inv, "copper-plate", st.bill.copper)
  verify_logistics(p.force, false)
  craft(p, "er-research-center", 1)
  st.phase = "study"
  report("smelted %d iron and %d copper plates, hand crafting the research center", st.bill.iron, st.bill.copper)
end

local function study(p, st)
  local inv, force = p.get_main_inventory(), p.force
  assert(count(inv, "copper-plate") == 0 and count(inv, CARD) == 0)
  assert(p.teleport(pos(7, 4)))
  st.lab = build(p, "er-research-center", 8.5, 0.5)
  st.link = build(p, "er-shaft", 6.5, 0.5)
  local before = count(inv, "iron-plate")
  assert(count(inv, "iron-gear-wheel") == 0 and count(inv, "er-iron-rod") == 0, "Prebuilt card ingredients")
  craft(p, CARD, st.bill.cards)
  local paid = before - count(inv, "iron-plate")
  assert(paid == 13, "Expected five hand-crafted cards to reserve exactly 13 iron plates, got " .. paid)
  assert(force.add_research(TECH))
  st.science, st.loaded, st.phase = game.tick, 0, "research"
  report("queued %d hand-made mechanical cards from %d plates; lab and drill share the original windmill",
    st.bill.cards, paid)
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
    st.cut, st.cut_ore = now, count(chest(st.box), "iron-ore")
  elseif st.cut and now == st.cut + 90 then
    assert(st.lab.disabled_by_script and inspect(st.lab).status_level == "error")
    st.paused = force.research_progress
  elseif st.cut and now == st.cut + 390 then
    assert(st.paused == force.research_progress and not force.technologies[TECH].researched)
    assert(count(chest(st.box), "iron-ore") > st.cut_ore, "The drill branch must keep mining")
    st.link = build(p, "er-shaft", 6.5, 0.5)
    st.rejoined = now
    report("shaft cut held research at %.2f%% for 300 ticks while mining continued; shaft replaced", st.paused * 100)
  elseif st.rejoined and not st.resumed and force.research_progress > st.paused then
    assert(not st.lab.disabled_by_script)
    st.resumed = now
    report("research resumed after %d ticks", now - st.rejoined)
  end
  if not force.technologies[TECH].researched then return end
  local stats, cards = force.get_item_production_statistics(p.surface), st.bill.cards
  assert(st.resumed and st.loaded == cards and st.lab.get_item_count(CARD) == 0)
  assert(stats.get_input_count(normal(CARD)) == cards and stats.get_output_count(normal(CARD)) == cards)
  assert(count(inv, "er-iron-rod") == 1 and count(inv, "iron-gear-wheel") == 0,
    "Five hand-crafted cards must leave one spare rod and no gears")
  report("completed continuous logistics, %d normal cards made and consumed", cards)
  verify_logistics(force, true)
  craft(p, "transport-belt", st.bill.belts)
  craft(p, "er-mechanical-inserter", 2)
  craft(p, "er-shaft", st.bill.shafts)
  -- A wooden chest can no longer hold an hour of production at the new speed.
  craft(p, "iron-chest", 1)
  st.phase = "automate"
end

local function automate(p, st)
  local inv = p.get_main_inventory()
  assert(count(inv, "transport-belt") == 4 and count(inv, "er-mechanical-inserter") == 2)
  assert(count(inv, "iron-plate") == 0 and count(inv, "iron-gear-wheel") == 0)
  assert(input(st.near).is_empty() and output(st.near).is_empty())
  assert(p.teleport(pos(-1, 4)))
  -- Reuse the original drill and furnace. No ore or plates are transferred
  -- after this point. Only the live drill can put ore on this new belt.
  assert(p.can_reach_entity(st.box) and p.mine_entity(st.box))
  build(p, "transport-belt", 0.5, 2.5, D.south)
  build(p, "transport-belt", 0.5, 3.5, D.south)
  build(p, "transport-belt", 0.5, 4.5, D.east)
  st.belt = build(p, "transport-belt", 1.5, 4.5, D.east)
  st.loader = build(p, "er-mechanical-inserter", 1.5, 5.5, D.north)
  st.unloader = build(p, "er-mechanical-inserter", 2.5, 5.5, D.south)
  st.box = build(p, "iron-chest", 2.5, 4.5)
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
  report("automatic: reused miner and smelter; all belt, input, output and box slots empty")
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

-- Count both the finished plate waiting in the output and any plate in flight.
local function verify_production(p, st, delivered)
  local stats = p.force.get_item_production_statistics(p.surface)
  local iron = stats.get_input_count(normal("iron-plate"))
  local copper = stats.get_input_count(normal("copper-plate"))
  local pending = count(output(st.near), "iron-plate")
  if holding(st.unloader, "iron-plate") then pending = pending + st.unloader.held_stack.count end
  local early_iron, early_copper = st.recovery and 10 or 0, st.recovery and 4 or 0
  assert(copper == st.bill.copper + early_copper)
  assert(iron + copper == st.near.products_finished + st.far.products_finished + early_iron + early_copper)
  assert(iron == early_iron + st.bill.iron + delivered + pending, "Plate ledger does not balance")
  return iron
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
    move(p.get_main_inventory(), fire.burner.inventory, "wood", REFUEL)
    st.refuel, st.at_stop = now, delivered
  elseif st.restarted and delivered >= st.at_stop + 40 then
    local further, duration = delivered - st.at_stop - 1, now - st.restarted
    assert(further >= 39 and duration <= further * st.cycle / 0.95, "Slow or intermittent output after refueling")
    report("sustained %d further automatic deliveries in %d ticks", further, duration)
    verify_wrecks(st)
    local plates = verify_production(p, st, delivered)
    report("PASS %d plates, %d automatic, %d after refuel, wreckage intact, normal quality, no wiring",
      plates, delivered, delivered - st.at_stop)
    if st.soak then
      st.phase = "coal"
    else
      script.finish_test(true)
    end
  end
end

-- Optional one-hour load test. Keep the automatic line intact, switching
-- only from the adjacent wood fire to coal via the two recovered pipes.
local function reroute(p, st)
  -- Two stacks cover an hour at 90 kW including the new cold connection.
  if not gathered(p, st, "coal", 100) then return end
  local inv = p.get_main_inventory()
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
  assert(st.base > st.delivered and st.fire.temperature == 15)
  local stack = prototypes.item["iron-plate"].stack_size
  local slots = math.floor(st.base / stack) + 1
  st.capacity = slots * stack
  chest(st.box).set_bar(slots + 1)
  move(inv, st.fire.burner.inventory, "coal", 50)
  st.swapped, st.phase = game.tick, "soak"
  report("rerouted same furnace through two recovered pipes; switched wood to hand-mined coal at %d plates", st.base)
end

local function soak(p, st)
  local sm, box, now = st.near, chest(st.box), game.tick
  local delivered = count(box, "iron-plate")
  local fuel, inv = st.fire.burner.inventory, p.get_main_inventory()
  if fuel.is_empty() and count(inv, "coal") > 0 then
    assert(p.can_reach_entity(st.fire))
    local n = math.min(50, count(inv, "coal"))
    move(inv, fuel, "coal", n)
    report("replenished %d hand-mined coal; %d plates delivered", n, delivered)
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
      assert(delivered == st.capacity and not output(sm).is_empty())
      st.blocked, st.blocked_count = now, sm.products_finished
      assert(inspect(sm).status_level == "warn")
      report("restricted box saturated at %d plates, furnace stopped with %d plates in output",
        delivered, count(output(sm), "iron-plate"))
    end
    return
  end
  if not st.unbarred and now - st.blocked >= 900 then
    assert(sm.products_finished == st.blocked_count and delivered == st.capacity)
    assert(p.can_reach_entity(st.box))
    box.set_bar()
    st.unbarred = now
    report("opened box after 900 ticks with no new production")
  elseif st.unbarred and not st.cleared and delivered > st.capacity and sm.products_finished > st.blocked_count then
    st.cleared = now
    report("automatic unloading and smelting recovered within %d ticks", now - st.unbarred)
  end
  if st.cleared then
    if st.sample ~= delivered then st.sample, st.last_delivery = delivered, now end
    if (now - st.first_coal) % (HOUR / 4) == 0 then
      report("piped coal: %d ticks, %d additional deliveries", now - st.first_coal, delivered - st.base)
    end
    assert(now - st.last_delivery < 720, "Unexpected stall during continuous production")
  end
  if now - st.first_coal < HOUR then return end
  local expected = HOUR / st.cycle
  assert(st.cleared and delivered - st.base >= 0.95 * expected, "Below 95% of rated one-hour throughput")
  assert(delivered - st.base <= math.ceil(expected) + 1, "More than one hour of rated output")
  report("one-hour throughput: %d of %.0f rated plates including blocked output", delivered - st.base, expected)
  local made = verify_production(p, st, delivered)
  verify_wrecks(st)
  report("SOAK PASS %d ticks on piped coal, delivered %d new plates, %d total in box, %d made",
    now - st.first_coal, delivered - st.base, delivered, made)
  script.finish_test(true)
end

function M.tick(tick, mode)
  if tick < 15 then return end
  local recovery = mode == "industrial-recovery" or mode == "industrial-recovery-soak"
  local long_run = mode == "industrial-soak" or mode == "industrial-recovery-soak"
  if not recovery and not long_run and mode ~= "industrial" then return end
  local p = assert(game.get_player(1))
  if tick == 15 then begin(p, recovery, long_run) end
  local st = storage.industry
  if st.phase == "recover" then
    recover(p, st)
  elseif st.phase == "wood" or st.phase == "drill" or st.phase == "stone" or st.phase == "copper"
    or st.phase == "coal-start" or st.phase == "fuel" then
    gather(p, st)
  elseif st.phase == "build" and p.crafting_queue_size == 0 then
    assemble(p, st)
  elseif st.phase == "ore" then
    ignite(p, st)
  elseif st.phase == "smelt" then
    smelt(p, st)
  elseif st.phase == "lab" then
    make_lab(p, st)
  elseif st.phase == "study" and p.crafting_queue_size == 0 then
    study(p, st)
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
  local limit = st.soak and 339900 or 49900
  if tick >= limit then error("Industrial timeout: " .. st.phase) end
end
return M
