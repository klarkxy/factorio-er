-- Native freeplay acceptance test. The only fixtures are a prepared site, the
-- launch technology's ancestors, ordinary buildings and finite ground stock.
-- No runtime shortcuts for assembly, payload loading, launches or nightfall.
local M = {}
local api = "engineering_revolution"
local north, south = defines.direction.north, defines.direction.south
local east, west = defines.direction.east, defines.direction.west
local station = "er-launch-control-station"
local origin = 64
local telemetry = "er-orbital-telemetry"

local function report(format, ...)
  log("[LINE] orbit tick=" .. game.tick .. " " .. string.format(format, ...))
end

local function state(key)
  return remote.call(api, "get_aerospace_state", key)
end

-- Resolve the actual graph of this save. Never turn on every recipe or grant
-- a production, quality, control or specialist technology on the side.
local function prepare_tech(force)
  local done = {}
  local function visit(tech)
    if done[tech.name] then return end
    for _, dep in pairs(tech.prerequisites) do visit(dep) end
    assert(tech.enabled and not tech.prototype.hidden, "Inaccessible " .. tech.name)
    for _, card in pairs(tech.research_unit_ingredients) do
      assert(card.name ~= "er-card-control" and card.name ~= "er-card-optical", tech.name)
    end
    tech.researched = true
    done[tech.name] = true
  end
  visit(force.technologies["er-launch-complex"])
  assert(table_size(done) == 22, "Unexpected change in launch prerequisites")
  report("fixture granted %d prerequisite technologies including er-launch-complex", table_size(done))
end

local function place(name, x, y, dir, force)
  local surface = game.surfaces.nauvis
  local p = prototypes.entity[name]
  local spec = {
    name = name, position = {x + p.tile_width % 2 * 0.5, origin + y + p.tile_height % 2 * 0.5},
    direction = dir or north, force = force or "player", raise_built = true
  }
  local recipe = game.forces.player.recipes[name]
  assert(recipe and recipe.enabled and not recipe.prototype.hidden, "Not unlocked: " .. name)
  assert(surface.can_place_entity(spec), "Blocked " .. name .. " at " .. x .. "," .. y)
  local e = assert(surface.create_entity(spec), name)
  assert(e.quality.name == "normal" and e.position.x == spec.position[1] and e.position.y == spec.position[2],
    name .. " snapped " .. serpent.line(e.position) .. " requested " .. serpent.line(spec.position))
  return e
end

local function recipe(e, name)
  local r = e.force.recipes[name]
  assert(r and r.enabled, "Recipe disabled: " .. name)
  e.set_recipe(name)
  assert(e.get_recipe() and e.get_recipe().name == name, "Cannot craft " .. name)
  return e
end

local function prepare_site()
  local s = game.surfaces.nauvis
  s.request_to_generate_chunks({-28, origin}, 3)
  s.force_generate_chunk_requests()
  local tiles = {}
  for x = -86, 32 do
    for y = -38, 38 do
      tiles[#tiles + 1] = { name = "grass-1", position = {x, origin + y} }
    end
  end
  for _, e in pairs(s.find_entities({{-86, origin - 38}, {33, origin + 39}})) do
    if e.valid and e.type ~= "character" then e.destroy({raise_destroy = true}) end
  end
  s.set_tiles(tiles)

  -- Native day/night cycle. Every 16x16 block powers 14 panels and 15
  -- accumulators from one substation. No infinite or precharged power source.
  for x = -72, -24, 16 do
    for y = -24, 24, 16 do
      place("substation", x, y)
      for i = -2, 2 do
        for j = 1, 3 do
          if i ~= 0 or j ~= 3 then place("solar-panel", x + i * 3, y - 9 + j * 3) end
          place("accumulator", x + i * 2, y + j * 2 + 1)
        end
      end
    end
  end
  for _, at in ipairs({{-7,-6},{-7,6},{7,-6},{7,6},{0,18}}) do
    place("substation", at[1], at[2])
  end
end

local function add(e, name, count)
  assert(e.insert{name = name, count = count, quality = "normal"} == count, "Cannot stock " .. name)
end

local function tank(x, y, fluid, amount)
  local t = place("storage-tank", x, y)
  assert(t.insert_fluid{name = fluid, amount = amount} == amount)
  return t
end

local function stage_count(a)
  return a.stage.products_finished + (a.second and a.second.products_finished or 0)
end

local function build(mode)
  local twin = mode == "twin"
  assert(remote.interfaces.freeplay and not script.active_mods["space-age"], "Requires base or quality freeplay")
  assert(remote.call("silo_script", "get_no_victory"), "Native base victory must defer to the mod")
  if mode == "research" then
    assert(game.forces.player.technologies["er-launch-complex"].researched)
  else
    prepare_tech(game.forces.player)
  end
  prepare_site()
  local a = {orders = 0, flights = 0, moved_stages = 0, moved_second = 0, moved_payloads = 0}
  a.target = mode == "endurance" and 12 or 2
  a.stock, a.lots = {}, 1
  local function feed(x, y, name, count)
    local box = place("iron-chest", x, y)
    place("fast-inserter", x, y + (y < 0 and 1 or -1), y < 0 and north or south)
    add(box, name, count)
    a.stock[#a.stock + 1] = {box = box, name = name, count = name == "rocket-fuel" and 80 or count}
    return box
  end

  a.pad = place("er-launch-pad", 0, 0)
  a.pad.send_to_orbit_automatically = true
  assert(a.pad.send_to_orbit_automatically and a.pad.prototype.rocket_parts_required == 20)
  assert(a.pad.rocket_parts == 0 and a.pad.get_fluid_count("er-conditioned-propellant") == 0)
  a.landing = place("cargo-landing-pad", 16, -12)
  a.stage = recipe(place("er-rocket-assembly-bay", -8, 0), "er-rocket-stage")
  a.payload = recipe(place("er-rocket-assembly-bay", 8, 0), "er-orbital-payload")
  a.stage_arm = place("fast-inserter", -5, 1, west)
  a.payload_arm = place("fast-inserter", 5, 1, east)
  a.tower = recipe(place("er-propellant-umbilical", 0, 8), "er-condition-propellant")
  place("pipe", 0, 5)
  place("pipe", 0, 6)

  -- Two launches per lot. One separate input arm per stock item, no filters
  -- or circuit control. Water and lubricant enter through real tank ports.
  local count = twin and 20 or 40
  a.lube = tank(-12, -1, "lubricant", count * 20)
  a.water = tank(-3, 6, "water", 2000)
  feed(-10, -4, "low-density-structure", count * 5)
  feed(-8, -4, "er-precision-frame", count * 2)
  feed(-6, -4, "steel-plate", count * 2)
  if twin then
    -- Same stock, split between west and north. One tower and one pad.
    a.second = recipe(place("er-rocket-assembly-bay", 0, -8), "er-rocket-stage")
    a.second_arm = place("fast-inserter", -1, -5, north)
    a.second_lube = tank(-4, -9, "lubricant", count * 20)
    feed(-2, -12, "low-density-structure", count * 5)
    feed(0, -12, "er-precision-frame", count * 2)
    feed(2, -12, "steel-plate", count * 2)
  end
  feed(6, -4, "low-density-structure", 20)
  feed(7, -4, "er-precision-frame", 12)
  feed(8, -4, "processing-unit", 20)
  feed(9, -4, "solar-panel", 10)
  feed(10, -4, "accumulator", 10)
  feed(8, 4, "radar", 2)
  a.fuel = feed(0, 11, "rocket-fuel", 8)

  a.far = place(station, 0, 25)
  local other = game.create_force("orbit-other")
  a.foreign = place(station, 11, 11, north, other)
  place("small-electric-pole", 13, 11, north, other)
  place("solar-panel", 15, 11, north, other)
  a.primary_pole = place("substation", 4, -18)
  a.backup_pole = place("substation", 18, 0)
  -- The working station's decoder is the only science source. A mechanical
  -- research center receives its output directly from one ordinary inserter.
  a.lab = place("er-research-center", 0, -20)
  place("er-electric-motor", -3, -20)
  place("fast-inserter", 0, -22, north)
  report("base=%s quality=%s; stocked 220 LDS, 92 frames, 80 steel, 800 lubricant, 2000 water, 20 processors, 10 panels, 10 accumulators, 2 radars, 8 fuel (+72 on recovery)",
    script.active_mods.base, script.active_mods.quality or "off")
  return a
end

local function assert_link(a, target, distance)
  local p = state(a.pad.unit_number)
  assert(p.arm_state == "armed" and not p.disabled_by_script and p.linked_station_unit == target.unit_number
    and p.linked_station_dist == distance, "Bad station assignment " .. serpent.line(p))
end

local function exercise_links(a, tick)
  if tick == 60 then
    assert(a.fuel.get_item_count("rocket-fuel") < 8, "Inserter cannot supply the propellant tower")
    assert(state(a.far.unit_number).powered and state(a.foreign.unit_number).powered)
    assert(state(a.far.unit_number).pads_in_range == 0 and state(a.foreign.unit_number).pads_in_range == 0)
    assert(a.pad.disabled_by_script and state(a.pad.unit_number).arm_state == "no_station")
    a.primary = recipe(place(station, 0, -24), "er-decode-orbital-telemetry")
    a.backup = recipe(place(station, 24, 0), "er-decode-orbital-telemetry")
    report("powered foreign station at 15.56 and same-force station at 25 excluded")
  elseif tick == 120 then
    assert_link(a, a.primary, 24)
    local b = state(a.backup.unit_number)
    assert(b.powered and b.pads_in_range == 1 and b.armed_pads == 0)
    assert(state(a.primary.unit_number).armed_pads == 1)
    a.primary_pole.destroy{raise_destroy = true}
  elseif tick == 300 then
    assert(not state(a.primary.unit_number).powered)
    assert_link(a, a.backup, 24)
    report("tie at range 24 settled by unit number; backup took over on power loss")
    a.primary_pole = place("substation", 4, -18)
    a.near = place(station, 0, 15)
  elseif tick == 360 then
    assert_link(a, a.near, 15)
    a.near.destroy{raise_destroy = true}
    assert_link(a, a.primary, 24)
    report("nearer station at 15 preferred; standby restored after removal")
  end
end

local function inspect(entity)
  return assert(remote.call(api, "get_entity_info", entity.unit_number))
end

local function exercise_supply(a, tick)
  local pad = a.pad
  if tick <= 360 then
    exercise_links(a, tick)
  elseif not a.restocked then
    if pad.rocket_parts == 4 and stage_count(a) >= 5 and pad.crafting_progress == 0 then
      a.starved = a.starved or tick
      if tick - a.starved == 180 then
        assert(a.tower.products_finished == 4 and pad.get_fluid_count("er-conditioned-propellant") < 1)
        assert(pad.get_inventory(defines.inventory.crafter_input).get_item_count("er-rocket-stage") > 0)
        local tower, silo = inspect(a.tower), inspect(pad)
        assert(not pad.disabled_by_script and silo.status_level == "warn" and silo.status_text:find("Propellant"))
        assert(tower.status_level == "warn" and tower.bottlenecks[1] == "rocket-fuel 0 / 2", serpent.line(tower))
        local payload_level = a.payload.products_finished == 2 and "warn" or "ok"
        assert(inspect(a.payload).status_level == payload_level and inspect(a.stage).status_level == "ok")
        report("shortage diagnostics: %s; %s", tower.bottlenecks[1], silo.status_text)
        add(a.fuel, "rocket-fuel", 72)
        a.restocked = tick
        report("fuel exhausted, stalled at 4/20 with stages waiting; restocked 72 fuel")
      end
    end
  elseif not a.cut and pad.rocket_parts >= 5 and pad.crafting_progress > 0.25 then
    assert(inspect(a.tower).status_level == "ok")
    a.cut = tick
    a.primary_pole.destroy{raise_destroy = true}
    a.backup_pole.destroy{raise_destroy = true}
    report("delivery restored in %d ticks; disconnecting both control feeds", tick - a.restocked)
  elseif a.cut and not a.restored then
    if pad.disabled_by_script and not a.paused then
      assert(state(pad.unit_number).arm_state == "station_unpowered")
      a.paused = {tick = tick, parts = pad.rocket_parts, progress = pad.crafting_progress}
    elseif a.paused and tick - a.paused.tick >= 240 then
      assert(pad.disabled_by_script and pad.rocket_parts == a.paused.parts and pad.crafting_progress == a.paused.progress)
      a.primary_pole = place("substation", 4, -18)
      a.backup_pole = place("substation", 18, 0)
      a.restored = tick
      report("power loss held %d parts + %.4f progress for 240 ticks; restoring", a.paused.parts, a.paused.progress)
    end
  end
end

local function watch_arm(a, arm, item, key)
  local held = arm.held_stack
  if held.valid_for_read then
    assert(held.name == item and held.quality.name == "normal" and arm.drop_target == a.pad, "Unexpected feed: " .. item)
    if not a[key .. "_held"] then a[key] = a[key] + held.count end
    a[key .. "_held"] = true
  else
    a[key .. "_held"] = false
  end
end

script.on_event(defines.events.on_rocket_launch_ordered, function(event)
  local a = storage.orbit
  if not a then return end
  assert(event.rocket_silo == a.pad and not event.player_index and a.pad.send_to_orbit_automatically)
  if a.orders == 0 then
    assert(not game.finished and not game.finished_but_continuing and not state("player").victory,
      "Ordering the first launch must not award victory before ascent")
  end
  a.orders = a.orders + 1
  assert(a.orders <= a.target and a.moved_payloads >= a.orders and a.moved_stages + a.moved_second >= a.orders * 20)
  assert(stage_count(a) >= a.orders * 20 and a.tower.products_finished >= a.orders * 20)
  report("automatic order %d; loaded stages=%d payloads=%d", a.orders, a.moved_stages + a.moved_second, a.moved_payloads)
end)

script.on_event(defines.events.on_rocket_launched, function(event)
  local a = storage.orbit
  if not a then return end
  assert(event.rocket_silo == a.pad)
  a.flights = a.flights + 1
  assert(a.flights == a.orders)
  if a.last then
    -- Normal-grade tower output is one batch / 4s. A bay makes one stage
    -- / 8s. Check each interval with one second of inserter scheduling slack.
    local expected = a.second and 80 or 160
    local interval = (event.tick - a.last) / 60
    assert(math.abs(interval - expected) < 1, "Unexpected launch interval " .. interval)
    report("flight %d interval=%.2f s; daytime=%.4f", a.flights, interval, a.pad.surface.daytime)
  end
  a.first = a.first or event.tick
  a.last = event.tick
  report("completed ascent %d", a.flights)
end)

local function check_launch_display(a)
  local status, S = a.pad.status, defines.entity_status
  local preparing = status == S.preparing_rocket_for_launch
  local launching = status == S.launching_rocket
  if not preparing and not launching then return end
  -- Native status changes one tick before the order event can reach us.
  if launching and a.orders == a.flights then return end
  local key = preparing and "preparing" or "launching"
  local number = preparing and a.orders + 1 or a.orders
  if a[key] == number then return end
  local info = inspect(a.pad)
  local label = preparing and "Preparing rocket for launch" or "Launching rocket"
  assert(info.status_level == "ok" and info.status_text == label and #info.bottlenecks == 0, serpent.line(info))
  assert(info.metrics[2].value == "20 / 20", "Reported progress of the next vehicle")
  a[key] = number
  report("vehicle %d inspector: %s (20/20)", number, label)
end

local function check_progress(a)
  local f = state("player")
  local summary = remote.call(api, "get_storage_summary")
  local p = state(a.pad.unit_number)
  assert(f.launches == a.flights and f.first_launch_tick == a.first and p.launches == a.flights)
  local finished = game.finished or game.finished_but_continuing
  assert(finished == (a.flights > 0) and f.victory == finished and summary.ground_victory == finished,
    "Native game state and recorded first launch disagree")
  report("verified launches=%d, engine finished=%s, continuing=%s, first tick=%s",
    a.flights, tostring(game.finished), tostring(game.finished_but_continuing), tostring(f.first_launch_tick))
  assert(f.total_rockets_launched == a.flights and summary.rockets_launched == a.flights)
  local other = state("orbit-other")
  assert(other.launches == 0 and not other.victory)
  assert_link(a, a.primary, 24)
end

-- Factorio 2.1.28 services server_save on a local headless server; it
-- does not write auto_save requests during --test-save. Keep both paths
-- identical in-game, and use --test-save to exercise every real checkpoint.
local saving = false
local function checkpoint(a, name)
  check_progress(a)
  if not game.is_multiplayer() then return end
  a.checkpoint = {mode = name, tick = game.tick, parts = a.pad.rocket_parts, progress = a.pad.crafting_progress}
  saving = true
  report("saving %s at %d parts + %.4f progress; launches=%d", name, a.checkpoint.parts, a.checkpoint.progress, a.flights)
  game.server_save(name)
end

local function check_reload(a, mode)
  local cp = a.checkpoint
  report("loaded %s at %d parts + %.4f progress; launches=%d; requested at tick %d",
    cp.mode, a.pad.rocket_parts, a.pad.crafting_progress, a.flights, cp.tick)
  assert(game.tick == cp.tick + 1, "Unexpected save delay " .. (game.tick - cp.tick))
  assert(not mode or (mode == "launched" and cp.mode == "assembly" and a.flights == 0)
    or (mode == "repeat" and cp.mode == "launched" and a.flights == 1))
  assert(a.pad.rocket_parts == cp.parts and math.abs(a.pad.crafting_progress - cp.progress) < 0.01)
  assert(a.pad.send_to_orbit_automatically)
  check_progress(a)
  a.checkpoint = nil
end

local function check_costs(a)
  local items = a.pad.force.get_item_production_statistics(a.pad.surface)
  local fluids = a.pad.force.get_fluid_production_statistics(a.pad.surface)
  for _, row in ipairs({
    {"low-density-structure", 0, 220}, {"er-precision-frame", 0, 92}, {"steel-plate", 0, 80},
    {"processing-unit", 0, 20}, {"solar-panel", 0, 10}, {"accumulator", 0, 10}, {"radar", 0, 2},
    {"rocket-fuel", 0, 80}, {"lubricant", 0, 800}, {"water", 0, 2000},
    {"er-rocket-stage", 40, 40}, {"er-orbital-payload", 2, 2}, {"er-launch-pad-part", 40, 0},
    {"er-conditioned-propellant", 4000, 4000}
  }) do
    local name, made, used = row[1], row[2], row[3]
    local stats = prototypes.fluid[name] and fluids or items
    local produced = stats.get_input_count(name) + stats.get_current_input_sample(name)
    local consumed = stats.get_output_count(name) + stats.get_current_output_sample(name)
    assert(produced == made * a.lots and consumed == used * a.lots,
      name .. " produced=" .. produced .. " consumed=" .. consumed)
  end
  report("verified production ledger; per launch 110 LDS, 46 frames, 40 steel, 10 processors, 5 panels, 5 accumulators, 1 radar, 40 fuel, 400 lubricant, 1000 water")
end

function M.tick(tick, mode)
  if tick == 0 or (mode == "research" and not storage.orbit) then
    assert(not mode or mode == "assembly" or mode == "twin" or mode == "endurance" or mode == "research")
    storage.orbit = build(mode)
    storage.orbit.started = tick
  end
  local a = assert(storage.orbit)
  if saving and tick == a.checkpoint.tick + 2 then
    helpers.write_file(a.checkpoint.mode .. ".ready", tostring(tick))
  elseif a.checkpoint and not saving then
    check_reload(a, mode)
  end
  check_launch_display(a)
  watch_arm(a, a.stage_arm, "er-rocket-stage", "moved_stages")
  if a.second then watch_arm(a, a.second_arm, "er-rocket-stage", "moved_second") end
  watch_arm(a, a.payload_arm, "er-orbital-payload", "moved_payloads")
  if tick % 2400 == 0 then
    report("parts=%d stages=%d batches=%d payloads=%d moved=%d/%d flights=%d state=%s", a.pad.rocket_parts,
      stage_count(a), a.tower.products_finished, a.payload.products_finished, a.moved_stages + a.moved_second, a.moved_payloads,
      a.flights, state(a.pad.unit_number).arm_state)
  end
  -- Endurance only: replenish one two-rocket lot before the line runs dry.
  -- Reuse the original source chests and tanks. Never touch a machine buffer.
  if a.lots * 2 < a.target and stage_count(a) >= a.lots * 40 - 10 then
    for _, row in ipairs(a.stock) do add(row.box, row.name, row.count) end
    assert(a.lube.insert_fluid{name = "lubricant", amount = 800} == 800)
    assert(a.water.insert_fluid{name = "water", amount = 2000} == 2000)
    a.lots = a.lots + 1
    report("ground replenishment %d/%d", a.lots, a.target / 2)
  end
  if a.second and a.first then
    if tick == a.first + 900 then
      a.primary_pole.destroy{raise_destroy = true}
    elseif tick == a.first + 1080 then
      assert_link(a, a.backup, 24)
    elseif a.flights == 2 and tick == a.last + 20 then
      assert_link(a, a.backup, 24)
      assert(state(a.backup.unit_number).telemetry_received == 2)
      a.primary_pole = place("substation", 4, -18)
      report("second launch downlink received by standby; restoring primary")
    end
  end
  if not a.saved_assembly then
    exercise_supply(a, tick - (a.started or 0))
    if a.restored and a.pad.rocket_parts == 8 and a.pad.crafting_progress > 0.3 then
      assert(a.flights == 0 and a.orders == 0)
      a.saved_assembly = true
      checkpoint(a, "assembly")
    end
  elseif not a.saved_launch then
    if a.flights == 1 and tick == a.first + 1 then
      assert(game.forces.player.add_research("er-infinite-mechanical-drive"))
    end
    if a.flights == 1 and tick > a.first + 15 then
      a.saved_launch = true
      checkpoint(a, "launched")
    end
  elseif a.flights == a.target and a.landing.get_item_count(telemetry) == 10 * a.target then
    check_costs(a)
    check_progress(a)
    local force = a.pad.force
    report("decoder batches=%d; post-launch research=%.6f", a.primary.products_finished, force.research_progress)
    assert(a.primary.products_finished >= 2 and not a.lab.disabled_by_script)
    assert(force.current_research and force.current_research.name == "er-infinite-mechanical-drive" and force.research_progress > 0)
    assert(a.preparing == a.target and a.launching == a.target)
    assert(a.moved_second == (a.second and 20 or 0))
    assert(a.moved_stages + a.moved_second == 20 * a.target)
    assert(a.moved_payloads == a.target and a.orders == a.target)
    assert(a.lube.get_fluid_count("lubricant") < 1 and a.water.get_fluid_count("water") < 1)
    assert(stage_count(a) == 20 * a.target and a.payload.products_finished == a.target)
    assert(a.tower.products_finished == 20 * a.target and a.pad.get_fluid_count("er-conditioned-propellant") < 1)
    local standby = a.second and 2 or 0
    assert(state(a.primary.unit_number).telemetry_received == 2 * a.target - standby)
    assert(state(a.backup.unit_number).telemetry_received == standby)
    assert(force.rockets_launched == a.target)
    if a.second then assert(a.second_lube.get_fluid_count("lubricant") < 1) end
    report("stage bays=%d; west=%d north=%d", a.second and 2 or 1, a.moved_stages, a.moved_second)
    report("PASS %d native launches first=%d last=%d; mean cycle %.2f s; %d stages, %d propellant, %d payloads, %d telemetry landed",
      a.target, a.first, a.last, (a.last - a.first) / (60 * (a.target - 1)),
      stage_count(a), a.tower.products_finished * 100, a.moved_payloads, a.landing.get_item_count(telemetry))
    script.finish_test(true)
  end
end

return M
