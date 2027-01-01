-- Standalone Factorio 2.1 test scenario. Copy this file to a temporary
-- scenario as control.lua and run --test-scenario <name> --test-ticks 2200.
-- The level owns its own storage and uses the shipped modules unmodified.
local C = require("__engineering-revolution__/scripts/commissions")
local drive = require("__engineering-revolution__/scripts/mechanical")
local milestones = require("__engineering-revolution__/scripts/milestones")
local base = require("__engineering-revolution__/scripts/util/storage")
local grid = require("__engineering-revolution__/scripts/util/grid")
local bus = { storage = base, grid = grid, modules = { milestones = milestones, mechanical = drive } }
C.bind(bus)
drive.bind(bus)
milestones.bind(bus)

local function ok(message)
  log("[CHECK] " .. message)
end

local function find(elem, name)
  if elem.name == name then return elem end
  for _, child in ipairs(elem.children) do
    local match = find(child, name)
    if match then return match end
  end
end

local function click(p, action)
  local root = action == "button" and p.gui.top or p.gui.screen.er_comm_window
  local el = assert(find(root, "er_comm_" .. action), "No control for " .. action)
  assert(el.enabled, "Disabled control " .. action)
  C.on_gui_click{ player_index = p.index, element = el }
end

local function team(p)
  return base.get().commissions.teams[p.force.name]
end

local function poll(p, dt)
  -- Fast-forward only the test level's commission clock for deadline checks.
  local j = team(p).job
  local t = (j and j.last_tick or game.tick) + (dt or 60)
  if t == base.get().commissions.last_tick then t = t + 1 end
  C.update(t, 60)
  return t
end

local function withdraw(p)
  click(p, "cancel")
  assert(team(p).job, "First press must not discard the bid")
  click(p, "withdraw")
  assert(not team(p).job)
end

local function build_row(p, x)
  local surface = p.surface
  local function machine(name, offset)
    local entity = assert(surface.create_entity{
      name = name, force = p.force, position = { x + offset, -18.5 },
      direction = defines.direction.north, raise_built = false
    })
    drive.on_built(entity)
    return entity
  end
  machine("er-waterwheel", 0)
  for i, name in ipairs({ "iron-gear-wheel", "pipe" }) do
    local asm = machine("er-mechanical-assembler", 3 * i)
    asm.set_recipe(name)
    asm.insert{ name = "iron-plate", count = 100 }
    storage.lines[#storage.lines + 1] = asm
  end
end

local function setup(p)
  base.init()
  drive.on_init()
  C.on_init()
  assert(not p.gui.top.er_comm_button, "Entry before electrification")
  p.force.technologies["er-electrification"].researched = true
  C.update(game.tick, 60)
  assert(p.gui.top.er_comm_button and not p.gui.screen.er_comm_window)
  click(p, "button")
  local frame = p.gui.screen.er_comm_window
  assert(frame == p.opened and frame.tags.unlocks == "drive/grid")
  assert(not find(frame, "er_comm_pin").enabled)
  local stranger = p.gui.screen.add{ type = "button", name = "er_comm_rush" }
  C.on_gui_click{ player_index = p.index, element = stranger }
  assert(not team(p).job, "Foreign GUI started a bid")
  stranger.destroy()
  ok("Technology gate, default closed, disabled reward and foreign GUI isolation")

  local tiles = {}
  for x = -24, 23 do
    for y = -25, -10 do
      tiles[#tiles + 1] = { position = { x, y }, name = y <= -20 and "water" or "grass-1" }
    end
  end
  p.surface.set_tiles(tiles)
  storage.lines = {}
  for x = -20.5, 9.5, 10 do build_row(p, x) end
  local stats = p.force.get_item_production_statistics(p.surface)
  stats.on_flow("pipe", 1000)
  stats.on_flow("iron-gear-wheel", 1000)
  click(p, "steady")
  assert(team(p).job.a == 0 and team(p).job.b == 0)
  click(p, "close")
  assert(not p.opened and team(p).job, "Closing UI cancelled the job")
end

local function drive_lines(p, tick)
  if tick % 15 == 0 then drive.update(tick, 15) end
  if tick % 60 ~= 0 then return end
  local t = team(p)
  C.update(tick, 60)
  if tick == 60 then
    assert(t.job and t.job.a > 0 and t.job.a < 48 and t.job.b > 0 and t.job.b < 12,
      "Old stock or no native production: " .. serpent.line(t.job))
    assert(t.job.seen, "Running shaft was not detected")
  end
  for _, asm in ipairs(storage.lines) do
    asm.get_inventory(defines.inventory.crafter_output).clear()
    asm.insert{ name = "iron-plate", count = 100 }
  end
  if not t.job then
    local gears, pipes = 0, 0
    for i, asm in ipairs(storage.lines) do
      if i % 2 == 1 then gears = gears + asm.products_finished else pipes = pipes + asm.products_finished end
    end
    assert(gears >= 120 and pipes >= 60 and t.records.drive.level == 1)
    ok("Three batches from real waterwheels: " .. gears .. " gears, " .. pipes .. " pipes at tick " .. tick)
    return true
  end
  assert(tick < 2100, "Production stalled: " .. serpent.line(t.job))
end

-- Inject native statistic flows and controlled domain readings only for the
-- accounting edge cases below. These checks never modify production code.
local function boundaries(p)
  local er, t = base.get(), team(p)
  local f, surface = p.force, p.surface
  local stats = f.get_item_production_statistics(surface)
  local other = game.create_force("commissions-other")
  local away = game.create_surface("commissions-remote", { width = 64, height = 64 })
  local function flow(count_a, count_b, where, who)
    local source = (who or f).get_item_production_statistics(where or surface)
    source.on_flow("electronic-circuit", count_a)
    source.on_flow("copper-cable", count_b)
  end
  local function fill()
    local job = t.job
    flow(job.need_a, job.need_b)
    poll(p)
  end
  local engine = surface.create_entity{ name = "er-generator", position = { 0.5, -11.5 }, force = f }
  local rec = { entity = engine, last_prod_w = 0 }
  er.power.generators[engine.unit_number] = rec
  click(p, "button")
  click(p, "topic_drive")
  click(p, "pin")
  assert(#er.commissions.players[p.index].pins == 1)
  click(p, "topic_grid")
  click(p, "steady")
  flow(1000, 1000, away)
  flow(1000, 1000, surface, other)
  poll(p)
  assert(t.job.a == 0 and t.job.b == 0)
  if prototypes.quality.rare then
    stats.on_flow({ name = "electronic-circuit", quality = "rare" }, 3)
    poll(p)
    assert(t.job.a == 3, "Quality was not counted exactly once")
  end
  fill()
  assert(t.job.batch == 1 and not t.job.seen, "Quota bypassed the live work check")
  rec.last_prod_w = 50000
  local sampled = poll(p)
  assert(t.job.batch == 2 and not t.job.seen and t.job.a == 0)
  C.update(sampled, 60)
  assert(t.job.elapsed == 0, "Same tick charged twice")
  poll(p, t.job.limit)
  assert(t.job.batch == 2 and t.job.restarts == 1 and t.job.elapsed == 0)
  click(p, "cancel")
  click(p, "keep")
  withdraw(p)
  assert(not t.records.grid)
  ok("Surface and team isolation, quality, work gate, duplicate tick, steady retry and cancellation")

  click(p, "rush")
  fill()
  assert(t.job.batch == 2)
  poll(p, t.job.limit)
  assert(t.job.batch == 1 and t.job.restarts == 1)
  C.on_player_left_game{ player_index = p.index }
  flow(1000, 1000)
  poll(p)
  assert(t.job.a == 0 and t.job.b == 0, "Offline credit")
  flow(2, 3)
  poll(p)
  assert(t.job.a == 2 and t.job.b == 3)
  C.on_configuration_changed{}
  flow(100, 100)
  poll(p)
  assert(t.job.a == 2 and t.job.b == 3, "Configuration change lost progress or added stock")
  fill() fill() fill()
  assert(not t.job and t.records.grid.level == 2)
  ok("Rush reset, offline pause, configuration change and two-grade promotion")

  click(p, "lower")
  click(p, "lower")
  click(p, "steady")
  assert(t.job.grade == 1)
  fill() fill() fill()
  assert(t.records.grid.level == 2, "Replay farmed mastery")
  click(p, "steady")
  assert(t.job.grade == 3)
  fill() fill() fill()
  assert(t.records.grid.level == 3)
  click(p, "rush")
  assert(t.job.grade == 4 and t.job.carry == 25)
  flow(5000, 5000)
  poll(p)
  assert(t.job.a == math.floor(t.job.need_a / 4) and t.job.b == math.floor(t.job.need_b / 4))
  fill() fill()
  assert(t.records.grid.level == 5)
  click(p, "pin")
  assert(#er.commissions.players[p.index].pins == 2)
  ok("No replay farming, bounded carryover, two personal gauges")

  click(p, "strict")
  assert(t.job.grade == 6 and t.job.strict and t.job.carry == 0)
  click(p, "cancel")
  flow(t.job.need_a * 2, 0)
  poll(p)
  assert(t.job.restarts == 1 and t.job.a == 0 and t.job.warning[1] == "er-commissions.excess")
  assert(find(p.gui.screen.er_comm_window, "er_comm_withdraw"), "A rapid retry hid confirmation")
  click(p, "keep")
  fill()
  assert(t.job.batch == 2)
  flow(t.job.need_a, t.job.need_b * 2)
  poll(p)
  assert(t.job.restarts == 2 and t.job.batch == 2)
  fill() fill()
  assert(t.records.grid.level == 8)
  ok("Precision rejects overproduction in either lane, keeps earlier batches and grants a new best")

  click(p, "rush")
  rec.last_prod_w = 50000
  engine.destroy()
  fill()
  assert(not t.job.seen and t.job.batch == 1, "Recycled generator was still credited")
  withdraw(p)
  f.research_all_technologies()
  C.on_player_joined_game{ player_index = p.index }
  assert(not find(p.gui.screen.er_comm_window, "er_comm_topic_expo"))
  milestones.trigger(f, "first_rocket_launch")
  C.on_player_joined_game{ player_index = p.index }
  assert(find(p.gui.screen.er_comm_window, "er_comm_topic_expo"))
  er.defense = { towers = {} }
  for _, id in ipairs({ "drive", "grid", "air", "foundry", "reflux", "bench", "recovery", "cold",
    "light", "field", "beam", "orbit", "expo" }) do
    if id ~= "air" or game.map_settings.pollution.enabled then
      click(p, "topic_" .. id)
      click(p, "steady")
      assert(t.job.id == id)
      poll(p)
      withdraw(p)
    end
  end
  -- Controlled receiver readings check the three distinct customer inspections.
  -- No real workshop is modified by these synthetic threshold probes.
  local function machine(name)
    return { name = name, valid = true, surface_index = surface.index, force = f,
      status = defines.entity_status.working }
  end
  er.power.generators[9171] = { entity = machine("er-generator"), last_prod_w = 50000 }
  er.em.machines[9172] = { entity = machine("er-magnetic-sorter"), field_tesla = 1.9 }
  er.highenergy.targets[9173] = { entity = machine("er-particle-target"), beam_mev = 149, current = 1 }
  click(p, "topic_expo")
  click(p, "steady")
  local function relay_batch()
    stats.on_flow("er-precision-frame", t.job.need_a)
    stats.on_flow("er-card-electrical", t.job.need_b)
    poll(p)
  end
  relay_batch()
  assert(t.job.batch == 2)
  relay_batch()
  assert(t.job.batch == 2 and not t.job.seen)
  er.em.machines[9172].field_tesla = 2
  poll(p)
  assert(t.job.batch == 3)
  relay_batch()
  assert(t.job and not t.job.seen)
  er.highenergy.targets[9173].beam_mev = 150
  poll(p)
  assert(t.records.expo.level == 1)
  click(p, "topic_orbit")
  click(p, "steady")
  stats.on_flow("er-high-energy-matrix", t.job.need_a)
  stats.on_flow("er-superconducting-wire", t.job.need_b)
  poll(p)
  assert(t.job.batch == 1, "A straight line passed a ring contract")
  er.highenergy.targets[9173].ring_id = 21
  poll(p)
  assert(t.job.batch == 2)
  withdraw(p)
  ok("Plant relay checks each workshop separately. A straight beam cannot satisfy Orbit")

  if game.map_settings.pollution.enabled then
    local tower = { entity = machine("er-cooling-tower"), total = 60 }
    er.defense.towers[9174] = tower
    click(p, "topic_air")
    click(p, "steady")
    stats.on_flow("stone-brick", t.job.need_a)
    stats.on_flow("steel-plate", t.job.need_b)
    poll(p)
    assert(not t.job.seen, "Old scrubber output was credited")
    tower.total = 62
    poll(p)
    assert(t.job.batch == 2)
    poll(p)
    assert(not t.job.seen, "A wash counted again in the next batch")
    withdraw(p)
    ok("Wet scrubbing requires a fresh increase in defense.towers.total per batch")
  end

  click(p, "topic_foundry")
  click(p, "steady")
  f.get_fluid_production_statistics(surface).on_flow("er-molten-iron", 34.5)
  poll(p)
  assert(math.abs(t.job.a - 34.5) < 0.001)
  withdraw(p)
  click(p, "guide")
  assert(p.opened == p.gui.screen.er_guide_window and p.opened.tags.page == "casting")
  p.opened = nil
  assert(not p.gui.screen.er_comm_window and not p.gui.screen.er_guide_window)
  ok("Recycled machine, all topics, victory gate, fluid counters, handbook handoff")

  er.commissions.teams[other.name] = { records = { drive = { level = 4, time = 80 } }, revision = 0 }
  game.merge_forces(other, f)
  storage.merge_at = game.tick + 2
end

script.on_event(defines.events.on_gui_closed, function(event)
  C.on_gui_closed(event)
  milestones.on_gui_closed(event)
end)
script.on_event(defines.events.on_forces_merged, C.on_forces_merged)
script.on_event(defines.events.on_tick, function(event)
  local tick, p = event.tick, game.get_player(1)
  if tick == 0 then return end
  if tick == 1 then
    setup(p)
  elseif storage.merge_at then
    if tick == storage.merge_at then
      assert(team(p).records.drive.level == 4 and team(p).records.grid.level == 8)
      assert(not base.get().commissions.teams["commissions-other"])
      C.on_player_joined_game{ player_index = p.index }
      local pins = base.get().commissions.players[p.index].pins
      assert(#pins == 2 and #pins[2].history == 1)
      p.force.get_item_production_statistics(p.surface).on_flow("electronic-circuit", 17)
    elseif tick == storage.merge_at + 300 then
      C.update(tick, 60)
      local samples = base.get().commissions.players[p.index].pins[2].history
      assert(#samples == 2 and samples[2].a - samples[1].a == 17, serpent.line(samples))
      C.on_player_removed{ player_index = p.index }
      assert(not base.get().commissions.players[p.index])
      ok("Merged best levels, fresh five-second gauge delta, player removal cleanup")
      script.finish_test(true)
    end
  elseif drive_lines(p, tick) then
    boundaries(p)
  end
end)
