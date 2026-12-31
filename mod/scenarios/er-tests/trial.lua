-- Independent long run, selected by er-tests --test-arg trial --test-ticks 24000.
-- No handlers, state changes or time overrides in the ordinary test scenario.
local M = {}
local API = "engineering_revolution"
local INPUT = defines.inventory.crafter_input
local BULK = { "iron-plate", "copper-plate", "steel-plate", "iron-gear-wheel" }
local PRECISION = { "er-precision-frame", "processing-unit", "er-high-energy-matrix", "er-engineering-data" }
local BILL = {
  { 4, 4, 1, 2, 0, 0, 0, 0 },
  { 0, 0, 0, 0, 1, 1, 0, 0 },
  { 2, 2, 1, 0, 1, 1, 1, 1 }
}
local RETRY = 1020

local function check(ok, message)
  local t = storage.trial_cases
  t.checks = t.checks + 1
  if not ok then
    if t.failures < 20 then log("[ER-TRIAL] FAIL: tick " .. game.tick .. " " .. message) end
    t.failures = t.failures + 1
  end
end

local function info(hub)
  return remote.call(API, "get_entity_info", hub.unit_number)
end

local function metric(hub, label)
  for _, row in ipairs(info(hub).metrics) do
    if row.label == label then return row.value end
  end
end

local function action(hub, id)
  for _, entry in ipairs(info(hub).actions) do
    if entry.id == id then return true end
  end
  return false
end

local function start(hub, options)
  return remote.call(API, "start_joint_trial", hub.unit_number, options)
end

local function place(force, name, x, y, direction)
  return assert(game.surfaces[1].create_entity{
    name = name, position = { x, y }, direction = direction or defines.direction.north,
    force = force, raise_built = true
  }, "Cannot place " .. name)
end

local function rig(force, x, y, arm)
  local hub = place(force, "er-joint-trial-hub", x + 0.5, y + 0.5)
  local power = place(force, "electric-energy-interface", x + 8, y)
  power.electric_buffer_size = 1e9
  power.power_production, power.power_usage, power.energy = 30e6 / 60, 0, 1e9
  place(force, "substation", x + 5, y)
  if arm then
    -- One real inserter per item. The infinity sources cannot push items
    -- directly into the hub, and all fluids have to flow through its ports.
    for _, side in ipairs({ -1, 1 }) do
      local dir = side == -1 and defines.direction.north or defines.direction.south
      for i, name in ipairs(side == -1 and BULK or PRECISION) do
        local chest = place(force, "infinity-chest", x + i - 2.5, y + 0.5 + side * 4)
        chest.set_infinity_container_filter(1, { name = name, count = 200, mode = "at-least" })
        place(force, arm, x + i - 2.5, y + 0.5 + side * 3, dir)
      end
    end
    for i, name in ipairs({ "steam", "er-thermal-coolant" }) do
      local pipe = place(force, "infinity-pipe", x + (i == 1 and -2.5 or 3.5), y - 0.5)
      pipe.set_infinity_pipe_filter{ name = name, percentage = 1, temperature = i == 1 and 165 or 15, mode = "at-least" }
    end
  end
  return { hub = hub, power = power }
end

local function setup()
  local surface = game.surfaces[1]
  surface.request_to_generate_chunks({ 0, 0 }, 4)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -90, 96 do
    for y = -8, 39 do tiles[#tiles + 1] = { name = "grass-1", position = { x, y } } end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities({{-90, -8}, {97, 40}})) do
    if e.valid and e.type ~= "character" then e.destroy() end
  end
  local a, b = game.forces.player, game.create_force("er-trial-retry")
  a.research_all_technologies()
  b.research_all_technologies()
  local t = {
    checks = 0, failures = 0,
    live = { rig(a, -84, 0, "fast-inserter"), rig(a, -56, 0, "bulk-inserter"), rig(a, -28, 0, "bulk-inserter") },
    retry = rig(b, 0, 0), other = rig(b, 28, 0), wrong = rig(a, 56, 0),
    meter = rig(a, 84, 0), partial = rig(a, 0, 32), intermittent = rig(a, 28, 32), almost = rig(a, 56, 32)
  }
  storage.trial_cases = t
  t.retry.power.energy, t.retry.power.power_production = 0, 1e6 / 60
  -- Begin with a real, partly processed native batch.
  t.meter.hub.set_recipe("er-joint-trial-t1-p1")
  for i, name in ipairs(BULK) do
    t.meter.hub.insert{ name = name, count = BILL[1][i] * 12 }
  end
end

local function load_items(hub, phase, scale)
  for i, amount in ipairs(BILL[phase]) do
    if amount > 0 then
      local name = BULK[i] or PRECISION[i - 4]
      local n = amount * scale
      check(hub.insert{ name = name, count = n } == n, "could not insert " .. name)
    end
  end
end

local function fluids(hub, steam, coolant)
  local a = hub.add_fluid(1, { name = "steam", amount = steam, temperature = 165 })
  local b = hub.add_fluid(2, { name = "er-thermal-coolant", amount = coolant, temperature = 15 })
  check(a == steam and b == coolant, "could not deliver the fluid bill")
end

local function start_cases(t)
  for rank, r in ipairs(t.live) do
    check(start(r.hub, rank), "could not start full-length tier " .. rank)
  end
  local h = t.wrong.hub
  for _, bad in ipairs({ 0, -1, 1.5, 4, 999, "unknown", { tier = 4 } }) do
    check(not start(h, bad) and not h.get_recipe(), "bad tier accepted or mutated hub")
  end
  check(start(h, 2) and not start(h, 1), "simultaneous start accepted")
  check(h.recipe_locked and h.disabled_by_script, "native recipe not locked and stopped")
  load_items(h, 1, 8)
  local meter = t.meter.hub
  check(meter.crafting_progress > 0, "missing native pre-load")
  check(start(meter, 1), "meter did not start")
  check(meter.get_inventory(INPUT).get_item_count("iron-plate") == 48, "native reserved batch not returned")
  t.meter.power.power_production = 0
  local almost = t.almost
  almost.power.energy, almost.power.power_production = 0, 4.9e6 / 60
  check(start(almost.hub, 1), "near-threshold start")
  load_items(almost.hub, 1, 10)
  t.retry.power.energy = 0
  check(start(t.retry.hub, 1), "low power test did not start")
  load_items(t.retry.hub, 1, 10)
  check(start(t.partial.hub, { tier = 1, phase_duration = 1 }), "phase_duration alias")
  load_items(t.partial.hub, 1, 1)
  check(start(t.intermittent.hub, { tier = 1, duration_override = 8 }), "intermittent start")
end

local function fault_cases(t, tick)
  local h = t.wrong.hub
  if tick >= 61 and tick <= 361 and (tick - 61) % 60 == 0 then
    local index = (tick - 61) / 60 + 1
    local wrong = { "er-joint-trial-t1-p1", "er-joint-trial-t3-p1", "er-joint-trial-tier-2", "er-joint-trial-t2-p2", false }
    if index > 1 then
      check(h.get_recipe() and h.get_recipe().name == "er-joint-trial-t2-p1", "recipe not restored")
      check(metric(h, "Consecutive Deficit") == (index - 1) .. " / 15s", "wrong recipe did not cost one second")
      check(metric(h, "Phase Progress") == "Phase 1/3 — 0 / 60s", "wrong recipe progressed")
      if index <= 4 then check(h.get_inventory(INPUT).get_item_count("iron-plate") == 32, "wrong tier billed") end
    end
    if index <= 5 then h.set_recipe(wrong[index] or nil) else load_items(h, 1, 2) end
    remote.call(API, "force_sync")
    remote.call(API, "force_sync")
  end
  if tick == 61 then t.energy = t.meter.power.energy end
  if tick == 121 then
    check(metric(t.retry.hub, "Consecutive Deficit") == "1 / 15s", "1 MW powered a 5 MW hub")
    check(t.retry.hub.get_inventory(INPUT).get_item_count("iron-plate") == 40, "brownout spent items")
    load_items(t.partial.hub, 2, 1)
    fluids(t.partial.hub, 30, 19)
  elseif tick == 181 then
    check(metric(t.almost.hub, "Phase Progress") == "Phase 1/3 — 0 / 60s"
      and t.almost.hub.get_inventory(INPUT).get_item_count("iron-plate") == 40, "4.9 MW bypassed the full load")
    local p = t.partial.hub
    check(p.get_inventory(INPUT).get_item_count("processing-unit") == 1, "missing coolant spent items")
    check(p.get_fluid_count("steam") == 30 and p.get_fluid_count("er-thermal-coolant") == 19, "missing coolant spent fluids")
    p.add_fluid(2, { name = "er-thermal-coolant", amount = 1, temperature = 15 })
  elseif tick == 241 then
    check(metric(t.partial.hub, "Phase Progress") == "Phase 3/3 — 0 / 1s", "fluid refill did not recover")
    check(metric(t.partial.hub, "Phase Deficit Total") == "0 / 4s", "phase budget was not reset")
  elseif tick == 361 then
    local e = t.meter.hub
    check(e.products_finished == 0 and e.crafting_progress == 0, "native crafting ran during trial")
    check(e.get_inventory(INPUT).get_item_count("iron-plate") == 28, "five paid seconds should cost 20 plates")
    check(math.abs(t.energy - t.meter.power.energy - 25e6) < 1e5, "five seconds must draw 25 MJ")
  elseif tick == 362 then
    -- The previous tick was already sampled by force_sync. Inject the
    -- blackout before this tick's sample, then reconnect before the deadline.
    t.meter.hub.energy = 0
    remote.call(API, "force_sync")
  elseif tick == 421 then
    check(metric(h, "Phase Progress") == "Phase 1/3 — 1 / 60s", "correct recipe did not recover")
    check(metric(t.meter.hub, "Consecutive Deficit") == "1 / 15s", "brief blackout missed")
    check(t.meter.hub.get_inventory(INPUT).get_item_count("iron-plate") == 28, "blackout spent items")
  elseif tick == 481 then
    local e = t.intermittent.hub
    check(info(e).status_level == "error" and metric(e, "Consecutive Deficit") == "1 / 2s"
      and metric(e, "Phase Deficit Total") == "4 / 4s", "cumulative grace window")
  elseif tick == 961 then
    local e = t.retry.hub
    check(e.valid and info(e).status_level == "error" and metric(e, "Consecutive Deficit") == "15 / 15s",
      "continuous grace window or nondestructive failure")
    check(not e.disabled_by_script and not e.recipe_locked and not e.get_recipe(), "failure left locks or recipe")
    t.retry.power.power_production = 5e6 / 60
  end
  if tick == 150 or tick == 270 or tick == 390 then load_items(t.intermittent.hub, 1, 1) end
end

-- The failed run retained ten seconds of bulk material. Later deliveries
-- contain exactly one second each. Check both timing and inventory balance.
local function exact_retry(hub, age)
  if age < 0 or age > 10801 then return end
  if age == 0 then
    check(action(hub, "collect_trial_items"), "failed run did not retain its surplus")
    check(start(hub, 1), "retry failed")
    return
  end
  local sec = math.floor(age / 60)
  local phase = math.floor(sec / 60) + 1
  if age % 60 == 30 then
    if sec >= 10 then load_items(hub, phase, 1) end
    if phase > 1 then fluids(hub, 30, 20) end
  elseif age % 60 == 1 then
    if phase <= 3 then
      local expected = string.format("Phase %d/3 — %d / 60s", phase, sec % 60)
      check(metric(hub, "Phase Progress") == expected, "expected " .. expected .. ", got " .. info(hub).status_text)
      local inv = hub.get_inventory(INPUT)
      if sec < 10 then
        check(inv.get_item_count("iron-plate") == (10 - sec) * 4, "retained bulk not reused exactly once")
      else
        check(inv.is_empty(), "unpaid items at second " .. sec)
      end
      check(hub.get_fluid_count("steam") == 0 and hub.get_fluid_count("er-thermal-coolant") == 0, "unpaid fluids")
    else
      check(info(hub).status_level == "ok" and not action(hub, "collect_trial_items"), "exact run left a surplus")
      check(not hub.recipe_locked and not hub.disabled_by_script and not hub.get_recipe(), "completion left a lock")
    end
  end
end

local function no_drop(hub)
  local n = hub.surface.count_entities_filtered{ type = "item-entity", position = hub.position, radius = 12 }
  check(n == 0, "trial left " .. n .. " dropped item stacks")
end

function M.tick(tick)
  if tick == 0 then return end
  if tick == 1 then setup() end
  local t = storage.trial_cases
  if tick == 60 then start_cases(t) end
  if tick <= 961 then fault_cases(t, tick) end
  if tick >= RETRY then exact_retry(t.retry.hub, tick - RETRY) end
  if tick == 1000 then
    no_drop(t.retry.hub)
    no_drop(t.almost.hub)
    no_drop(t.intermittent.hub)
  elseif tick == 11200 then
    for rank, r in ipairs(t.live) do
      local data = info(r.hub)
      check(data.status_level == "ok" and not r.hub.get_recipe() and data.status_text:find("Complete", 1, true),
        "live inserter tier " .. rank .. " " .. data.status_text .. " " .. tostring(data.bottlenecks[1]))
      no_drop(r.hub)
      check(action(r.hub, "collect_trial_items"), "inserter surplus lost")
      log("[ER-TRIAL] Tier " .. rank .. " real inserters: " .. data.status_text)
    end
    check(metric(t.live[1].hub, "Tier 1 Completed") == "Yes" and metric(t.other.hub, "Tier 1 Completed") == "No",
      "victory leaked across forces")
    check(metric(t.other.hub, "Force Trials Completed") == "0", "other force credited early")
    check(start(t.live[3].hub, 3), "tier 3 restart")
  elseif tick == 11999 then
    check(metric(t.other.hub, "Tier 1 Completed") == "Yes" and metric(t.other.hub, "Force Trials Completed") == "1",
      "second force failed to earn its own victory")
    check(metric(t.live[1].hub, "Force Trials Completed") == "3", "first force total changed")
    no_drop(t.retry.hub)
  elseif tick == 22600 then
    local live = t.live[3].hub
    check(info(live).status_level == "ok" and not live.get_recipe(), "replayed tier 3 did not complete")
    no_drop(live)
    check(metric(live, "Force Trials Completed") == "4", "tier 3 replay not credited")
    check(metric(live, "Trials Completed") == "5" and remote.call(API, "get_storage_summary").trials_completed == 5,
      "global total must include all forces")
    game.merge_forces("er-trial-retry", "player")
  elseif tick == 22610 then
    check(metric(t.other.hub, "Force Trials Completed") == "5" and metric(t.other.hub, "Tier 1 Completed") == "Yes",
      "force merge lost history")
    t.other.hub.force = game.create_force("er-trial-retry")
    check(metric(t.other.hub, "Tier 1 Completed") == "No" and metric(t.other.hub, "Force Trials Completed") == "0",
      "reused force name inherited victory")
    log(string.format("[ER-TRIAL] SUMMARY: %d checks, %d failed", t.checks, t.failures))
    script.finish_test(t.failures == 0)
  end
end

return M
