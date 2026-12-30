-- End-to-end opening progression & shaft orientation check (`--test-arg startup`).
-- Verifies West-rotated solid recipes on mechanical assemblers, lathes, crushers & rolling mills,
-- tick-0 hand-craftable Mechanical Science Card (`er-card-mechanical`), 0-RPM vs shaft-powered
-- Unified Research Center (`er-research-center`), native `er-practice-thermal` trigger, and
-- cross-disciplinary `er-steam-engineering` (`M + T`) completion without electricity.

local M = {}
local opening_deadlock_test = require("__engineering-revolution__/scenarios/er-tests/opening_deadlock_test")
local api = "engineering_revolution"
local function info(e) return remote.call(api, "get_entity_info", e.unit_number) end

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
    gear.insert({ name = "iron-plate", count = 40 })
    rod.insert({ name = "iron-plate", count = 40 })

    -- `lab_wheel` facing WEST at (-16.5, -4.5) has an EAST shaft output connecting directly to `lab`'s WEST shaft flange at (-13.5, -4.5)
    local lab_wheel = build("er-waterwheel", -16.5, -4.5, W)
    local lab = build("er-research-center", -13.5, -4.5, 0)
    local idle_lab = build("er-research-center", -8.5, -4.5, 0)
    lab.insert({ name = "er-card-mechanical", count = 12 })
    idle_lab.insert({ name = "er-card-mechanical", count = 12 })
    check(force.add_research("er-continuous-logistics"), "Can begin er-continuous-logistics research")

    check(force.recipes["er-card-mechanical"].enabled and force.recipes["er-iron-rod"].enabled,
      "Mechanical science card and iron rod start enabled at tick 0")
    check(not force.recipes["er-card-thermal"].enabled and not force.recipes["automation-science-pack"].enabled,
      "Thermal card starts behind smelting trigger and red bottles are hidden")

    storage.starter = {
      wheel = wheel, gear = gear, rod = rod,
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

  local r = storage.starter
  opening_deadlock_test.step(t, check, function(msg) log("[ER-STARTUP] " .. msg) end)
  if t == 90 then
    check(r.gear.direction == r.wheel.direction and r.rod.direction == r.wheel.direction,
      "Solid recipes retain west orientation")
    check(not r.gear.disabled_by_script and not r.rod.disabled_by_script
      and math.abs(r.gear.crafting_speed - 1) < 0.02 and math.abs(r.rod.crafting_speed - 1) < 0.02,
      "Vertical shaft drives two assemblers at 60 RPM each")
    check(r.idle_lab.disabled_by_script and not r.lab.disabled_by_script,
      "Unpowered Research Center pauses at 0 RPM while shaft-connected Research Center runs")
  elseif t == 420 then
    check(r.gear.products_finished >= 5 and r.rod.products_finished >= 5, "Row delivered gears and iron rods")
    r.gear.set_recipe("er-card-mechanical")
    r.gear.insert({ name = "iron-gear-wheel", count = 20 })
    r.gear.insert({ name = "er-iron-rod", count = 10 })

    -- Build centralized combustion-chamber + heat-pipe + central-smelter (>=350C T3 tier) to fire er-practice-thermal naturally!
    local cc = assert(s.create_entity({ name = "er-combustion-chamber", position = { 4.5, 6.5 }, force = force, raise_built = true }))
    cc.insert({ name = "coal", count = 40 })
    cc.temperature = 520
    local hp = assert(s.create_entity({ name = "er-heat-pipe", position = { 6.5, 6.5 }, force = force, raise_built = true }))
    hp.temperature = 470
    local sm = assert(s.create_entity({ name = "er-central-smelter", position = { 8.5, 6.5 }, force = force, raise_built = true }))
    sm.temperature = 420
    sm.insert({ name = "iron-ore", count = 30 })
    r.sm = sm
  elseif t == 1800 then
    local read = info(r.lab)
    local row = read.metrics[2]
    local produced, consumed = row.value:match("([%d.]+) / ([%d.]+)")
    check(read.domain == "research" and row.label == "er-card-mechanical",
      "Unified Research Center reports active er-card-mechanical")
    check(tonumber(produced) > 0 and tonumber(consumed) > 0,
      "Both production and consumption appear in the same minute")
    check(remote.call(api, "focus_inspector", 1, r.lab.unit_number),
      "Unified Research Center has a native inspection panel")
  elseif t == 6500 then
    check(force.technologies["er-continuous-logistics"].researched and force.recipes["transport-belt"].enabled,
      "Continuous logistics completes on shaft-driven Research Center without electricity")
    check(force.technologies["er-practice-thermal"].researched and force.recipes["er-card-thermal"].enabled,
      "Smelting 10 iron plates naturally triggered er-practice-thermal and unlocked er-card-thermal")
    check(force.add_research("er-mechanical-transmission"), "Can research er-mechanical-transmission")
    r.lab.insert({ name = "er-card-mechanical", count = 15 })
  elseif t == 16500 then
    check(force.technologies["er-mechanical-transmission"].researched, "Mechanical transmission finishes on M cards")
    check(force.add_research("er-steam-engineering"), "Cross-disciplinary steam engineering accepts M + T cards")
    r.rod.set_recipe("er-card-thermal")
    r.rod.insert({ name = "copper-plate", count = 20 })
    r.rod.insert({ name = "er-heat-pipe", count = 10 })
    r.rod.insert({ name = "coal", count = 10 })
    r.lab.insert({ name = "er-card-mechanical", count = 25 })
    r.lab.insert({ name = "er-card-thermal", count = 25 })
  elseif t == 42000 then
    check(force.technologies["er-steam-engineering"].researched
      and force.recipes["er-steam-engine"].enabled and force.recipes["er-heat-boiler"].enabled,
      "Cross-disciplinary M + T cards unlock heat-pipe boiler and shaft steam engine")
    return true
  end
end

return M
