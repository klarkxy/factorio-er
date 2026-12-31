-- Water-driven workshop and research integration test (--test-arg startup).
-- Building placement and bulk ingredients are fixtures. All cards are made in
-- the workshop, and the heat network starts cold. See tools/tests/line/industrial.lua
-- for the complete freeplay route from natural deposits.
-- Verifies West-rotated solid recipes on mechanical assemblers, lathes, crushers & rolling mills,
-- tick-0 hand-craftable Mechanical Science Card (`er-card-mechanical`), 0-RPM vs shaft-powered
-- Unified Research Center (`er-research-center`), native `er-practice-thermal` trigger, and
-- cross-disciplinary `er-steam-engineering` (`M + T`) completion without electricity.

local M = {}
local opening_deadlock_test = require("__engineering-revolution__/scenarios/er-tests/opening_deadlock_test")
local draft = require("__engineering-revolution__/scenarios/er-tests/blower_milestone")
local api = "engineering_revolution"
local function info(e) return remote.call(api, "get_entity_info", e.unit_number) end

local function transfer(source, destination, item, amount)
  assert(source.get_item_count(item) == amount, "Unexpected batch size for " .. item)
  assert(destination.transfer_from_inventory(source, item) == amount, "Transfer failed for " .. item)
end

local function deliver_cards(machine, lab, card)
  local out = machine.get_output_inventory()
  local n = out.get_item_count(card)
  if n > 0 then transfer(out, lab.get_inventory(defines.inventory.lab_input), card, n) end
end

function M.tick(t, check)
  local s, force = game.surfaces[1], game.forces.player
  if t == 1 then
    opening_deadlock_test.setup(check, function(msg) log("[ER-STARTUP] " .. msg) end)
    s.request_to_generate_chunks({ 0, 0 }, 2)
    s.force_generate_chunk_requests()
    for _, e in pairs(s.find_entities({ { -28, -28 }, { 28, 28 } })) do
      if e.type ~= "character" then e.destroy() end
    end
    local tiles = {}
    for x = -26, 26 do
      for y = -26, 26 do
        local water = x < -18 or (x == -18 and ((y >= 9 and y <= 11) or (y >= -6 and y <= -4)))
        tiles[#tiles + 1] = { name = water and "water" or "grass-1", position = { x, y } }
      end
    end
    s.set_tiles(tiles)
    draft.tick(t, check)

    local function build(name, x, y, dir)
      local args = { name = name, position = { x, y }, direction = dir, force = force, raise_built = true }
      check(s.can_place_entity(args), "Allowed position for " .. name)
      return assert(s.create_entity(args))
    end

    local W = defines.direction.west
    local wheel = build("er-waterwheel", -16.5, 10.5, W)
    local gear = build("er-mechanical-assembler", -16.5, 7.5, W)
    local rod = build("er-mechanical-assembler", -16.5, 4.5, W)
    gear.set_recipe("iron-gear-wheel")
    rod.set_recipe("er-iron-rod")
    assert(gear.insert({ name = "iron-plate", count = 40 }) == 40)
    assert(rod.insert({ name = "iron-plate", count = 25 }) == 25)

    -- `lab_wheel` facing WEST at (-16.5, -4.5) has an EAST shaft output connecting directly to `lab`'s WEST shaft flange at (-13.5, -4.5)
    local lab_wheel = build("er-waterwheel", -16.5, -4.5, W)
    local lab = build("er-research-center", -13.5, -4.5, 0)
    local idle_lab = build("er-research-center", -8.5, -4.5, 0)
    local buffer = build("wooden-chest", -12.5, 7.5, 0)
    check(force.add_research("er-continuous-logistics"), "Can begin er-continuous-logistics research")

    check(force.recipes["er-card-mechanical"].enabled and force.recipes["er-iron-rod"].enabled,
      "Mechanical science card and iron rod start enabled at tick 0")
    check(not force.recipes["er-card-thermal"].enabled and not force.recipes["automation-science-pack"].enabled,
      "Thermal card starts behind smelting trigger and red bottles are hidden")

    storage.starter = {
      wheel = wheel, gear = gear, rod = rod, buffer = buffer.get_inventory(defines.inventory.chest),
      lab_wheel = lab_wheel, lab = lab, idle_lab = idle_lab
    }

    for i = 0, 3 do
      local rm = build("er-rolling-mill", 2.5 + 5 * i, -5.5, i * 4)
      rm.set_recipe("er-roll-steel-plate")
      check(rm.direction == i * 4, "Rolling mill keeps direction " .. (i * 4))

      local pl = build("er-precision-lathe", 2.5 + 5 * i, -10.5, i * 4)
      pl.set_recipe("er-lathe-iron-gear")
      check(pl.direction == i * 4, "Precision lathe keeps direction " .. (i * 4))

      local cs = build("er-crusher-screener", 2.5 + 5 * i, -15.5, i * 4)
      cs.set_recipe("er-crush-stone-quartz")
      check(cs.direction == i * 4, "Crusher-screener keeps direction " .. (i * 4))
    end
    return
  end

  if t <= 4100 then draft.tick(t, check) end
  local r = storage.starter
  opening_deadlock_test.step(t, check, function(msg) log("[ER-STARTUP] " .. msg) end)
  if t % 15 == 0 and t >= 1500 then
    deliver_cards(r.gear, r.lab, "er-card-mechanical")
    if t > 16500 then deliver_cards(r.rod, r.lab, "er-card-thermal") end
  end
  if t == 90 then
    check(r.gear.direction == r.wheel.direction and r.rod.direction == r.wheel.direction,
      "Solid recipes retain west orientation")
    check(not r.gear.disabled_by_script and not r.rod.disabled_by_script
      and math.abs(r.gear.crafting_speed - 1) < 0.02 and math.abs(r.rod.crafting_speed - 1) < 0.02,
      "Vertical shaft drives two assemblers at 60 RPM each")
    local view = info(r.lab)
    check(r.idle_lab.disabled_by_script and not r.lab.disabled_by_script
      and view.status_level == "warn" and view.bottlenecks[1]:find("er-card-mechanical", 1, true)
      and view.metrics[#view.metrics].value:find("60.0 RPM", 1, true),
      "Powered empty lab reports its rotating shaft and the missing card")
  elseif t == 420 then
    check(r.gear.products_finished >= 5 and r.rod.products_finished >= 5, "Row delivered gears and iron rods")
    -- A cold chamber, one pipe and the central smelter need more than 40 coal to reach 350 C.
    local cc = assert(s.create_entity({ name = "er-combustion-chamber", position = { 4.5, 6.5 }, force = force, raise_built = true }))
    assert(cc.insert({ name = "coal", count = 60 }) == 60)
    local hp = assert(s.create_entity({ name = "er-heat-pipe", position = { 6.5, 6.5 }, force = force, raise_built = true }))
    local sm = assert(s.create_entity({ name = "er-central-smelter", position = { 8.5, 6.5 }, force = force, raise_built = true }))
    check(cc.temperature == 15 and hp.temperature == 15 and sm.temperature == 15,
      "Central heat network starts at ambient temperature")
    assert(sm.insert({ name = "iron-ore", count = 30 }) == 30)
    r.sm = sm
  elseif t == 900 then
    -- 25 plates -> 50 rods. The other 200 plates yield 100 gears in three lots.
    transfer(r.gear.get_output_inventory(), r.buffer, "iron-gear-wheel", 20)
    transfer(r.rod.get_output_inventory(), r.buffer, "er-iron-rod", 50)
    r.gear.set_recipe("er-card-mechanical")
    r.rod.set_recipe("iron-gear-wheel")
    local input = r.gear.get_inventory(defines.inventory.crafter_input)
    transfer(r.buffer, input, "iron-gear-wheel", 20)
    transfer(r.buffer, input, "er-iron-rod", 50)
    assert(r.rod.insert({ name = "iron-plate", count = 80 }) == 80)
  elseif t == 1410 then
    deliver_cards(r.gear, r.idle_lab, "er-card-mechanical")
  elseif t == 1500 then
    local inv = defines.inventory.lab_input
    check(r.idle_lab.get_item_count("er-card-mechanical") == 1 and force.research_progress == 0
      and info(r.idle_lab).status_level == "error", "Unpowered lab cannot spend the first workshop card")
    transfer(r.idle_lab.get_inventory(inv), r.lab.get_inventory(inv), "er-card-mechanical", 1)
  elseif t == 2400 then
    local read = info(r.lab)
    local row = read.metrics[2]
    local produced, consumed = row.value:match("([%d.]+) / ([%d.]+)")
    check(read.domain == "research" and row.label == "er-card-mechanical",
      "Unified Research Center reports active er-card-mechanical")
    check(tonumber(produced) > 0 and tonumber(consumed) > 0,
      "Both production and consumption appear in the same minute")
    check(remote.call(api, "focus_inspector", 1, r.lab.unit_number),
      "Unified Research Center has a native inspection panel")
  elseif t == 2700 or t == 4800 then
    transfer(r.rod.get_output_inventory(), r.gear.get_inventory(defines.inventory.crafter_input), "iron-gear-wheel", 40)
    if t == 2700 then assert(r.rod.insert({ name = "iron-plate", count = 80 }) == 80) end
  elseif t == 6500 then
    check(force.technologies["er-continuous-logistics"].researched and force.recipes["transport-belt"].enabled,
      "Continuous logistics completes on shaft-driven Research Center without electricity")
    check(r.sm.products_finished >= 10 and force.technologies["er-practice-thermal"].researched
      and force.recipes["er-card-thermal"].enabled,
      "Smelting 10 iron plates naturally triggered er-practice-thermal and unlocked er-card-thermal")
    check(force.add_research("er-mechanical-transmission"), "Can research er-mechanical-transmission")
    r.rod.set_recipe("er-card-thermal")
    assert(r.rod.insert({ name = "copper-plate", count = 26 }) == 26)
    assert(r.rod.insert({ name = "er-heat-pipe", count = 13 }) == 13)
    assert(r.rod.insert({ name = "coal", count = 13 }) == 13)
  elseif t == 16500 then
    check(force.technologies["er-mechanical-transmission"].researched, "Mechanical transmission finishes on M cards")
    check(force.add_research("er-steam-engineering"), "Cross-disciplinary steam engineering accepts M + T cards")
  elseif t == 42000 then
    local stats = force.get_item_production_statistics(s)
    local m = { name = "er-card-mechanical", quality = "normal" }
    local h = { name = "er-card-thermal", quality = "normal" }
    check(stats.get_input_count(m) == 50 and stats.get_output_count(m) == 50
      and stats.get_input_count(h) == 26 and stats.get_output_count(h) == 25
      and r.lab.get_item_count("er-card-thermal") == 1,
      "Workshop made 50 mechanical and 26 thermal cards, research used 50 and 25")
    check(force.technologies["er-steam-engineering"].researched
      and force.recipes["er-steam-engine"].enabled and force.recipes["er-heat-boiler"].enabled,
      "Cross-disciplinary M + T cards unlock heat-pipe boiler and shaft steam engine")
    return true
  end
end

return M
