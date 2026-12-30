-- Standalone Factorio 2.1 headless test scenario. Never load this in a player save.
-- Synthetic inputs and surplus electrical supply isolate the rate of each transformation.
local WARM, WINDOW = 600, 10800
local smoke = script.test_arg == "smoke"
local snapshot = { schema = 2, recipes = {}, techs = {}, machines = {}, benches = {}, trials = {}, production = {} }
local surface, rigs, hubs = nil, {}, {}
local owner = "player"
local windows, meters = {}, {}

local function keys(tab)
  local out = {}
  for k in pairs(tab or {}) do out[#out + 1] = k end
  table.sort(out)
  return out
end

local function amounts(parts)
  local result = {}
  for _, x in pairs(parts or {}) do
    if not x.amount or (x.probability and x.probability ~= 1) then return nil end
    result[x.name] = (result[x.name] or 0) + x.amount
  end
  return result
end

local function export_prototypes()
  assert(not script.active_mods["space-age"] and not script.active_mods.quality, "Use the base preset")
  local force = game.forces.player
  snapshot.mods = script.active_mods
  snapshot.rpm_cap = settings.startup["er-rpm-cap"].value
  snapshot.step = settings.global["er-mechanical-update-interval"].value
  snapshot.coal_joules = prototypes.item.coal.fuel_value
  snapshot.lab_inputs = prototypes.entity.lab.lab_inputs
  snapshot.peaceful = surface.peaceful_mode
  snapshot.time_factor = game.map_settings.enemy_evolution.time_factor
  snapshot.enemy_evolution = game.map_settings.enemy_evolution.enabled
  local levels = game.create_force("er-balance-prices")
  for id, t in pairs(force.technologies) do
    local tech = { pre = keys(t.prerequisites), packs = amounts(t.research_unit_ingredients),
      count = t.research_unit_count, seconds = t.research_unit_energy / 60, unlock = {},
      trigger = t.prototype.research_trigger, enabled = t.enabled, researched = t.researched }
    for _, eff in ipairs(t.prototype.effects) do
      if eff.type == "unlock-recipe" then
        table.insert(tech.unlock, eff.recipe)
      elseif eff.type == "laboratory-speed" or eff.type == "laboratory-productivity" then
        tech[eff.type] = eff.modifier
      end
    end
    table.sort(tech.unlock)
    if id:find("^er%-infinite%-") or id == "er-field-engineering-1" then
      tech.prices = {}
      local test = levels.technologies[id]
      for n = 1, math.min(t.prototype.max_level, 30) do
        test.level = n
        tech.prices[n] = test.research_unit_count
      end
    end
    snapshot.techs[id] = tech
  end
  for id, r in pairs(force.recipes) do
    local outputs = amounts(r.products)
    if outputs and not r.prototype.hidden and not id:find("%-recycling$") then
      snapshot.recipes[id] = { ins = amounts(r.ingredients), outs = outputs, seconds = r.energy,
        categories = r.prototype.categories, start = r.enabled }
    end
  end
  for id, item in pairs(prototypes.item) do
    local entity = item.place_result
    if entity and entity.crafting_categories then
      snapshot.machines[id] = keys(entity.crafting_categories)
    end
  end
end

local function place(name, x, y, dir)
  return assert(surface.create_entity { name = name, position = { x, y }, force = owner,
    direction = dir or defines.direction.north, raise_built = true }, name)
end

local function supply(x, y)
  place("substation", x, y)
  local eei = place("electric-energy-interface", x + 3, y)
  eei.electric_buffer_size, eei.power_production, eei.energy = 1e9, 1e8 / 60, 1e9
end

local function rig(id, machine, recipe, x, y, count)
  local record = { recipe = recipe, machine = machine, units = count or 1, samples = {} }
  snapshot.benches[id] = record
  local entities = {}
  for i = 1, record.units do
    local e = place(machine, x + (i - 1) * 3, y)
    if e.type ~= "furnace" then e.set_recipe(recipe) end
    entities[i] = e
  end
  local r = assert(snapshot.recipes[recipe], recipe)
  local product = next(r.outs)
  assert(product and not next(r.outs, product), recipe)
  rigs[id] = { machines = entities, record = record, ins = r.ins, product = product, collected = 0 }
end

local function build()
  surface.request_to_generate_chunks({ 0, 0 }, 3)
  surface.force_generate_chunk_requests()
  for _, e in pairs(surface.find_entities({ { -67, -53 }, { 68, 58 } })) do
    if e.valid and e.type ~= "character" then e.destroy() end
  end
  local tiles = {}
  for x = -67, 67 do
    for y = -52, 57 do
      tiles[#tiles + 1] = { name = y <= -40 and "water" or "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  -- Only recipe access is granted. No research bonuses, modules, beacons or editor speed.
  for id in pairs(snapshot.recipes) do game.forces.player.recipes[id].enabled = true end
  for i, line in ipairs({ {"shaft", 1}, {"shaft_pair", 2}, {"shaft_triple", 3},
    {"frame", 1, "er-precision-frame"}, {"red_chip", 1, "advanced-circuit"},
    {"blue_pack", 1, "chemical-science-pack"} }) do
    local x = -60.5 + (i - 1) * 21
    place("er-waterwheel", x, -38.5)
    rig(line[1], "er-mechanical-assembler", line[3] or "er-shaft-endurance-test", x + 3, -38.5, line[2])
  end
  for i, suffix in ipairs({"engineering-data", "precision-frame", "advanced-circuit", "processing-unit"}) do
    local x = -56.5 + (i - 1) * 30
    place("er-laser-emitter", x, -23.5, defines.direction.east)
    place("er-focusing-lens", x + 4, -23.5, defines.direction.east)
    rig("optical_" .. suffix, "er-optical-processor", "er-optical-" .. suffix, x + 8, -23.5)
    supply(math.floor(x) + 4, -19)
  end
  for i, count in ipairs({1, 3}) do
    local x = -51 + (i - 1) * 25
    for k = 1, count do place("er-magnet-pole", x - 3, -10 + (k - 2) * 2) end
    rig("wire_" .. count, "er-magnetic-sorter", "er-mag-superconducting-wire", x + 0.5, -9.5)
    supply(x, -5)
  end
  rig("stone", "stone-furnace", "iron-plate", 10, -10)
  rig("steel", "steel-furnace", "iron-plate", 17, -10)
  rig("gear", "assembling-machine-1", "iron-gear-wheel", 26.5, -9.5)
  supply(26, -5)
  -- A straight beam does not traverse a bending magnet. Keep the five-cavity negative control.
  for i, n in ipairs({5, 6, 6, 12}) do
    local y = 0.5 + (i - 1) * 13
    place("er-particle-injector", -56.5, y, defines.direction.east)
    for j = 1, n do place("er-accelerator-cavity", -56.5 + 4 * j, y, defines.direction.east) end
    for j = 0, math.floor(n / 4) do supply(-51 + j * 16, y + 4.5) end
    local mode = i == 3 and "engineering-data" or "high-energy-matrix"
    rig(i == 3 and "beam_data" or "matrix_" .. n, "er-particle-target", "er-beam-" .. mode,
      -56.5 + 4 * (n + 1), y)
  end
  -- Same injection and six cavities as the isolated targets; one tap followed by the main target.
  local inj = place("er-particle-injector", 34.5, 0.5, defines.direction.east)
  local cavity
  for j = 1, 6 do
    cavity = place("er-accelerator-cavity", 34.5 + 3 * j, 0.5, defines.direction.east)
  end
  place("er-beam-extractor", 55.5, 0.5, defines.direction.south)
  rig("tap_matrix", "er-particle-target", "er-beam-high-energy-matrix", 55.5, 8.5)
  rig("tap_data", "er-particle-target", "er-beam-engineering-data", 60.5, 0.5)
  supply(39, 5)
  supply(52, 5)
  snapshot.linear_watts = (inj.power_usage + 6 * cavity.power_usage) * 60
  -- Use isolated force statistics so the production benches cannot mask hub withdrawals.
  for tier = 1, 3 do
    owner = game.create_force("er-budget-tier-" .. tier)
    for phase = 1, 3 do
      owner.recipes["er-joint-trial-t" .. tier .. "-p" .. phase].enabled = true
    end
    local x, y = 25.5, tier * 16 - 8.5
    supply(x - 0.5, y + 5.5)
    local hub = place("er-joint-trial-hub", x, y)
    local steam = place("infinity-pipe", x - 3, y - 1)
    steam.set_infinity_pipe_filter({ name = "steam", percentage = 1, temperature = 165, mode = "at-least" })
    local coolant = place("infinity-pipe", x + 3, y - 1)
    coolant.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1, temperature = 15, mode = "at-least" })
    hubs[tier] = hub
    snapshot.trials[tier] = { tier = tier, transitions = {}, consumed = {} }
  end
end

-- The level observes the mod's previous tick. Keep observation ticks, not synthetic
-- timestamps. Read the old phase's last debit before observing a recipe change.
local function open_meter(hub, tier)
  local items = hub.force.get_item_production_statistics(surface)
  local fluids = hub.force.get_fluid_production_statistics(surface)
  local meter = {}
  for phase = 1, 3 do
    for name in pairs(snapshot.recipes["er-joint-trial-t" .. tier .. "-p" .. phase].ins) do
      local stats = prototypes.fluid[name] and fluids or items
      local start = stats.get_output_count(name)
      meter[name] = { stats = stats, start = start, previous = start }
    end
  end
  meters[tier] = meter
end

local function record_debit(tick, record)
  local active = record.transitions[#record.transitions]
  local spec = snapshot.recipes[active.recipe]
  local delta = {}
  for name, point in pairs(meters[record.tier]) do
    local now = point.stats.get_output_count(name)
    if now ~= point.previous then
      delta[name] = now - point.previous
      point.previous = now
    end
    record.consumed[name] = now - point.start
  end
  if not next(delta) then return end
  for name in pairs(delta) do
    assert(spec.ins[name], active.recipe .. " unexpected withdrawal of " .. name)
  end
  for name, batch in pairs(spec.ins) do
    local amount = delta[name] or 0
    assert(amount == batch / spec.seconds, active.recipe .. " debit mismatch for " .. name .. ": " .. amount)
    active.consumed[name] = (active.consumed[name] or 0) + amount
  end
  if active.last_draw then assert(tick - active.last_draw == 60, "Irregular trial settlement") end
  active.first_draw = active.first_draw or tick
  active.last_draw = tick
  active.draws = active.draws + 1
end

local function observe_hubs(tick)
  for tier, hub in ipairs(hubs) do
    local record = snapshot.trials[tier]
    if not record.elapsed then
      if tick == 0 then
        open_meter(hub, tier)
        assert(remote.call("engineering_revolution", "start_joint_trial", hub.unit_number, tier))
      else
        record_debit(tick, record)
      end
      local recipe = hub.get_recipe()
      local active = record.transitions[#record.transitions]
      if not recipe then
        assert(active and #record.transitions == 3, "Trial ended before phase 3")
        record.elapsed = tick
        log("[CHECK] tier " .. tier .. " withdrawals " .. helpers.table_to_json(record.consumed))
      else
        if not active or recipe.name ~= active.recipe then
          local phase = #record.transitions + 1
          assert(recipe.name == "er-joint-trial-t" .. tier .. "-p" .. phase, "Unexpected phase order")
          table.insert(record.transitions, { recipe = recipe.name, tick = tick, consumed = {}, draws = 0 })
        end
        if tick % 15 == 0 then
          for _, item in ipairs(recipe.ingredients) do
            if item.type == "item" then hub.insert({ name = item.name, count = item.amount }) end
          end
        end
      end
    end
  end
end

-- Multiple rigs may make the same item. Compare their summed inventory deltas
-- to the game's production counter for that item, independently in each window.
local function verify_output(tick)
  local totals = {}
  for _, line in pairs(rigs) do
    local name = line.product
    totals[name] = (totals[name] or 0) + line.collected
    line.collected = 0
  end
  local stats = game.forces.player.get_item_production_statistics(surface)
  for name, count in pairs(totals) do
    local actual = stats.get_input_count(name)
    if tick == WARM then
      snapshot.production[name] = {}
    else
      local increment = actual - windows[name]
      assert(count == increment, string.format("%s inventory=%d statistics=%d", name, count, increment))
      table.insert(snapshot.production[name], increment)
    end
    windows[name] = actual
  end
end

local function service(tick)
  for _, line in pairs(rigs) do
    for _, e in ipairs(line.machines) do
      if e.type == "furnace" then
        local fuel = e.get_fuel_inventory()
        if fuel.is_empty() then fuel.insert({ name = "coal", count = 20 }) end
      end
      for name, amount in pairs(line.ins) do e.insert({ name = name, count = 5 * amount }) end
      local inv = e.get_output_inventory()
      line.collected = line.collected + inv.get_item_count(line.product)
      inv.clear()
    end
    if tick > WARM and (tick - WARM) % WINDOW == 0 then
      local rec, e = line.record, line.machines[1]
      rec.speed, rec.productivity = e.crafting_speed, e.productivity_bonus
      table.insert(rec.samples, line.collected)
    end
  end
  if tick >= WARM and (tick - WARM) % WINDOW == 0 then verify_output(tick) end
end

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  if tick == 1 then
    surface = game.surfaces[1]
    export_prototypes()
    snapshot.warmup = WARM
    snapshot.window = WINDOW
    helpers.write_file("er-balance-start.json", helpers.table_to_json(snapshot), false)
    build()
  end
  if tick % 15 == 0 then service(tick) end
  if tick >= WARM then observe_hubs(tick - WARM) end
  if tick == (smoke and 1050 or WARM + 3 * WINDOW) then
    for id, line in pairs(rigs) do
      local r, e = line.record, line.machines[1]
      log(string.format("[CHECK] %s speed %.4f productivity %.3f samples %s", id,
        e.crafting_speed, e.productivity_bonus, table.concat(r.samples, ",")))
      if not smoke then
        for _, output in ipairs(r.samples) do assert((output == 0) == (id == "matrix_5"), id) end
      end
    end
    snapshot.wins = remote.call("engineering_revolution", "get_storage_summary").trials_completed
    log("SUMMARY: default trials completed=" .. snapshot.wins)
    helpers.write_file("er-balance.json", helpers.table_to_json(snapshot), false)
    script.finish_test(smoke or snapshot.wins == #hubs)
  end
end)
