-- Real engine drives and vanilla recipes. The harness supplies materials and takes output.
-- Debit actual native inventories, meters and fluid boxes. No scripted craft progress.
local API = "engineering_revolution"
local function drive(e)
  return assert(remote.call(API, "get_mechanical_debug", e.unit_number))
end

local function control(e, opts)
  assert(remote.call(API, "set_mechanical_control", e.unit_number, opts))
end

local function check(condition, fmt, ...)
  local msg = fmt:format(...)
  log("[SHAFT] " .. (condition and "ok " or "FAIL ") .. msg)
  if not condition then storage.failures = storage.failures + 1 end
end

local function place(name, x, y, direction)
  return assert(storage.surface.create_entity{
    name = name, position = {x + 0.5, y + 0.5}, direction = direction or defines.direction.north,
    force = "player", raise_built = true
  }, name)
end

local function row(x, y, count)
  local machines = {}
  for i = 1, count do
    local a = place("er-mechanical-assembler", x + (i - 1) * 3, y)
    a.set_recipe("iron-gear-wheel")
    assert(a.insert{name = "iron-plate", count = 100} > 0)
    machines[i] = a
    storage.machines[#storage.machines + 1] = a
  end
  return machines
end

local function gears(machines)
  local count = 0
  for _, a in ipairs(machines) do count = count + a.products_finished end
  return count
end

local function shaft_work(machines)
  local cycles = gears(machines)
  for _, a in ipairs(machines) do cycles = cycles + a.crafting_progress end
  -- Each ordinary assembler consumes 15 N.m at 60 RPM for one rated recipe duration.
  return cycles * prototypes.recipe["iron-gear-wheel"].energy * 15 * 60 * 100
end

local function source(name, x, y)
  local e = place(name, x, y)
  if name == "er-combustion-engine" then
    assert(e.insert{name = "coal", count = 10} == 10)
  elseif name == "er-electric-motor" then
    e.energy = 5000000
  elseif name == "er-steam-engine" then
    e.set_fluid(1, {name = "steam", amount = 400, temperature = 165})
  end
  return e
end

local function reserve(e)
  if e.name == "er-combustion-engine" then
    return e.get_inventory(defines.inventory.fuel).get_item_count("coal") * prototypes.item.coal.fuel_value
      + e.burner.remaining_burning_fuel
  elseif e.name == "er-steam-engine" then
    local f = e.get_fluid(1)
    return f and f.amount * (f.temperature - 15) * 200 or 0
  end
  return e.energy
end

local function test_line(name, y, length, count)
  local x = -42
  local src = source(name, x, y)
  for i = 1, length do place("er-shaft", x + 1 + i, y) end
  return {source = src, machines = row(x + length + 3, y, count)}
end

local function slow_line(y, bearings)
  local motor = source("er-electric-motor", -42, y)
  for x = -40, -33 do place("er-gearbox", x, y, defines.direction.west) end
  local machines = row(-31, y, 1)
  if bearings > 0 then
    assert(machines[1].get_module_inventory().insert{name = "er-mod-high-speed-bearing", count = bearings} == bearings)
  end
  return {source = motor, machines = machines, bearings = bearings}
end

-- Two pairs of machines, two windmills and four shafts in each layout.
local function parallel_lines(y, shared)
  local a = test_line("er-windmill", y, shared and 1 or 2, 2)
  local b
  if shared then
    a.source = source("er-windmill", -48, y) -- remove the outer source, leaving the common shaft intact
    for x = -46, -44 do place("er-shaft", x, y) end
    b = row(-32, y, 2)
  else
    source("er-windmill", -22, y)
    for x = -20, -19 do place("er-shaft", x, y) end
    b = row(-17, y, 2)
  end
  return {left = a.machines, right = b, first = a.source}
end

local function build()
  storage.failures, storage.machines = 0, {}
  local s = game.create_surface("shaft-balance", {seed = 427520})
  storage.surface = s
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0, 0}, 4)
  s.force_generate_chunk_requests()
  game.forces.player.recipes["iron-gear-wheel"].enabled = true
  log("[SHAFT] interval=" .. settings.global["er-mechanical-update-interval"].value)
  local r = {}
  storage.r = r
  r.short = test_line("er-windmill", -78, 1, 2)
  r.long = test_line("er-windmill", -68, 61, 2)
  r.pair = test_line("er-windmill", -58, 1, 2)
  place("er-windmill", -48, -58)
  for x = -46, -44 do place("er-shaft", x, -58) end
  r.coal = test_line("er-combustion-engine", -48, 0, 10)
  r.steam = test_line("er-steam-engine", -38, 0, 8)
  r.motor = test_line("er-electric-motor", -28, 0, 1)
  r.swap = test_line("er-windmill", -18, 1, 2)
  r.swap.link = s.find_entity("er-shaft", {-39.5, -17.5})
  r.swap.ids = {r.swap.machines[1].unit_number, r.swap.machines[2].unit_number}
  r.idle = place("er-electric-motor", -42, -8)
  r.idle.energy = 1e6
  r.arm_motor = source("er-electric-motor", 20, -8)
  r.arm_use, r.boxes = 0, {}
  for x = 22, 26 do
    local inlet = place("steel-chest", x, -9)
    assert(inlet.insert{name = "iron-plate", count = 60} == 60)
    r.arm = place("er-mechanical-inserter", x, -8)
    r.boxes[#r.boxes + 1] = place("steel-chest", x, -7)
  end
  r.fw_motor = source("er-electric-motor", -42, 2)
  r.wheel = place("er-flywheel", -39, 2)
  r.clutch = place("er-clutch", -37, 2)
  control(r.clutch, {manual_engaged = false})
  r.coast = row(-35, 2, 2)
  r.generator = place("er-generator", -42, 12)
  r.loop_motor = place("er-electric-motor", -39, 12)
  r.loop = row(-36, 12, 1)
  place("small-electric-pole", -40, 14)
  r.loop_motor.energy = 3e6
  r.loop_start = r.loop_motor.energy + r.generator.energy
  r.loop_peak = 0
  r.gear_src = source("er-combustion-engine", -42, 22)
  r.gearbox = place("er-gearbox", -40, 22, defines.direction.west)
  control(r.gearbox, {gear_ratio_mode = "speed_1_2"})
  r.geared = row(-38, 22, 4)
  r.hybrid = test_line("er-steam-engine", 32, 0, 14)
  r.hybrid.motor = source("er-electric-motor", -45, 32)
  r.hybrid.coal = source("er-combustion-engine", -48, 32)
  r.slow, r.bearings = slow_line(42, 0), slow_line(52, 2)
  -- An unused gearbox spur must not make a local load cross a mesh.
  place("er-clutch", -36, 62)
  place("er-gearbox", -37, 62, defines.direction.west)
  r.spur = test_line("er-combustion-engine", 62, 0, 1)
  r.shared, r.split = parallel_lines(72, true), parallel_lines(82, false)
  -- Large tile keys exercise the exact numeric range of the compact port
  -- map. The same position on another surface has no corresponding source.
  local edge = 950000
  r.edge = {}
  for i = 1, 2 do
    local other = game.create_surface("shaft-edge-" .. i, {seed = 427520})
    other.generate_with_lab_tiles = true
    other.request_to_generate_chunks({edge, edge}, 1)
    other.force_generate_chunk_requests()
    storage.surface = other
    if i == 1 then place("er-windmill", edge, edge) end
    local shaft = place("er-shaft", edge + 2, edge)
    r.edge[i] = {shaft = shaft, load = row(edge + 4, edge, 1)[1]}
  end
  storage.surface = s
  r.foreign = test_line("er-windmill", 102, 1, 1)
  r.foreign.link = s.find_entity("er-shaft", {-39.5, 102.5})
  r.wake = {place("er-windmill", -2, 92), place("er-windmill", 1, 92),
    place("er-large-windmill", 9, 92), place("er-windmill", 18, 92)}
  r.output = place("er-generator", 7, 12)
  r.input = source("er-electric-motor", 4, 12)
  place("small-electric-pole", 9, 14)
  r.output.energy = 0
  if script.active_mods.quality then
    local e = place("er-combustion-engine", 5, 32)
    assert(e.insert{name = "coal", count = 10, quality = "uncommon"} == 10)
    r.quality = {source = e, machines = row(8, 32, 2)}
  end
end

local function track(rig)
  rig.start_work, rig.start_input = shaft_work(rig.machines), reserve(rig.source)
end

local function measure(rig, efficiency, label)
  local work = shaft_work(rig.machines) - rig.start_work
  local fuel = rig.start_input - reserve(rig.source)
  local ratio = work / math.max(1, fuel)
  check(work > 0 and math.abs(ratio - efficiency) < 0.005,
    "%s shaft %.1f J / debit %.1f J = %.5f expected %.5f", label, work, fuel, ratio, efficiency)
end

local function hybrid_budget(r)
  return (reserve(r.hybrid.source) + reserve(r.hybrid.motor)) * 0.85 + reserve(r.hybrid.coal) * 0.80
end

local function swap(r, name)
  local rig = r.swap
  local products = gears(rig.machines)
  local a, b = rig.machines[1], rig.machines[2]
  local speed = drive(a).rpm
  check(a.unit_number == rig.ids[1] and b.unit_number == rig.ids[2]
      and a.get_recipe().name == "iron-gear-wheel" and b.get_recipe().name == "iron-gear-wheel"
      and speed > 0 and speed == drive(b).rpm and products > rig.previous,
    "%s same downstream ids %d/%d, %.3f RPM, +%d gears in 480 ticks",
    rig.source.name, rig.ids[1], rig.ids[2], speed, products - rig.previous)
  rig.previous = products
  if name then
    rig.source.destroy{raise_destroy = true}
    rig.source = source(name, -42, -18)
  end
end

local function shaft_layout(t, r)
  if t == 121 then
    for _, pair in ipairs{r.shared, r.split} do
      pair.base = gears(pair.left)
    end
  elseif t == 721 then
    check(math.abs(gears(r.shared.left) - r.shared.base - gears(r.split.left) + r.split.base) <= 2
      and gears(r.split.left) > r.split.base, "equal cost balanced: shared %d, split %d gears per pair in 600 ticks",
      gears(r.shared.left) - r.shared.base, gears(r.split.left) - r.split.base)
    for _, pair in ipairs{r.shared, r.split} do
      for _, a in ipairs(pair.right) do a.set_recipe(nil) end
    end
  elseif t == 841 then
    for _, pair in ipairs{r.shared, r.split} do pair.base = gears(pair.left) end
  elseif t == 1441 then
    local a, b = gears(r.shared.left) - r.shared.base, gears(r.split.left) - r.split.base
    check(a > b * 1.8 and b > 0, "right pair idle: shared %d, split %d gears on left in 600 ticks", a, b)
    for _, pair in ipairs{r.shared, r.split} do
      for _, e in ipairs(pair.right) do e.set_recipe("iron-gear-wheel") end
      pair.first.destroy{raise_destroy = true}
    end
  elseif t == 1561 then
    for _, pair in ipairs{r.shared, r.split} do
      pair.base, pair.rest = gears(pair.left), gears(pair.right)
    end
  elseif t == 2161 then
    local a, b = gears(r.shared.left) - r.shared.base, gears(r.shared.right) - r.shared.rest
    local c, d = gears(r.split.left) - r.split.base, gears(r.split.right) - r.split.rest
    check(a > 0 and b > 0 and c == 0 and d > b,
      "left source removed: shared %d/%d, split %d/%d gears in 600 ticks", a, b, c, d)
  end
end

local function run(t, r)
  shaft_layout(t, r)
  -- The scenario runs before the mod. Read the native segment just before
  -- each refill to measure the energy the five actual arms consumed.
  if t % 15 == 0 then
    local f = r.arm.get_fluid_segment_fluid(1)
    if f then
      r.arm_use = r.arm_use + (r.arm.get_fluid_segment_capacity(1) - f.amount) * f.temperature * 1000
    end
  end
  if t % 60 == 0 then
    for _, a in ipairs(storage.machines) do
      a.get_output_inventory().clear()
      a.insert{name = "iron-plate", count = 100}
    end
  end
  if t % 15 == 1 then
    local loop = r.loop_motor.energy + r.generator.energy
    r.loop_peak = math.max(r.loop_peak, loop + shaft_work(r.loop))
    r.max_generation = math.max(r.max_generation or 0, r.generator.power_production * 60)
  end
  if t == 61 then
    track(r.motor)
    r.hybrid.start_budget = hybrid_budget(r)
    r.hybrid.start_work = shaft_work(r.hybrid.machines)
  elseif t == 121 then
    check(drive(r.wake[1]).last_tau_out == 7.5 and drive(r.wake[2]).last_tau_out == 7.5
      and drive(r.wake[3]).last_tau_out == 90 and drive(r.wake[4]).last_tau_out == 15,
      "small and large wind wakes across both sides of zero")
    r.wake[2].destroy{raise_destroy = true}
    track(r.slow)
    track(r.bearings)
    track(r.spur)
    track(r.coal)
    track(r.steam)
    r.gear = {source = r.gear_src, machines = r.geared}
    track(r.gear)
    r.swap.previous = gears(r.swap.machines)
    for _, rig in ipairs{r.long, r.short, r.pair} do rig.start = gears(rig.machines) end
  elseif t == 181 then
    measure(r.motor, 0.85, "one motor, one assembler")
    local debit = r.hybrid.start_budget - hybrid_budget(r)
    local work = shaft_work(r.hybrid.machines) - r.hybrid.start_work
    check(work > 0 and math.abs(work / debit - 1) < 0.005,
      "motor + steam + coal, shaft %.1f J / usable input %.1f J", work, debit)
  elseif t == 241 then
    local input = 5e6 - r.fw_motor.energy
    local stored = drive(r.wheel).stored_joules
    r.charged = stored
    check(stored > 0 and stored <= input * 0.85 * 0.95 + 1 and stored > input * 0.80,
      "motor to wheel %.1f J stored / %.1f J electric input", stored, input)
    r.fw_motor.destroy{raise_destroy = true}
  elseif t == 271 then
    local unloaded = drive(r.wheel)
    check(unloaded.rpm > 0 and unloaded.stored_joules < r.charged and gears(r.coast) == 0,
      "unloaded wheel coasts at %.3f RPM behind an open clutch", unloaded.rpm)
    control(r.clutch, {manual_engaged = true})
  elseif t == 300 then
    remote.call(API, "force_sync")
    local once = drive(r.wheel)
    remote.call(API, "force_sync")
    local twice = drive(r.wheel)
    check(once.rpm > 0 and once.rpm == twice.rpm and once.stored_joules == twice.stored_joules,
      "same-tick resample %.3f -> %.3f RPM, %.1f -> %.1f J", once.rpm, twice.rpm,
      once.stored_joules, twice.stored_joules)
  elseif t == 361 then
    check(drive(r.wheel).stored_joules < r.charged and shaft_work(r.coast) > 0,
      "coasting wheel %.1f J and %d gears before save", drive(r.wheel).stored_joules, gears(r.coast))
    r.before_save = drive(r.wheel).stored_joules
    r.coast_before_save = shaft_work(r.coast)
    if game.is_multiplayer() then game.server_save("shaft") end
  elseif t == 601 then
    check(r.edge[1].load.products_finished > 0 and r.edge[2].load.products_finished == 0
      and drive(r.edge[1].shaft).shaft_mask == 10 and drive(r.edge[2].shaft).shaft_mask == 2
      and drive(r.edge[1].load).net_id ~= drive(r.edge[2].load).net_id,
      "matching far-edge coordinates remain isolated on different surfaces")
    check(drive(r.wake[1]).last_tau_out == 15 and drive(r.wake[3]).last_tau_out == 180,
      "wake penalty clears after removal")
    if r.quality then
      local e = r.quality.source
      local remaining = e.get_inventory(defines.inventory.fuel).get_item_count{name = "coal", quality = "uncommon"}
      local fuel = (10 - remaining) * prototypes.item.coal.fuel_value - e.burner.remaining_burning_fuel
      -- Forty 15-tick payments at 90 RPM and 30 N.m, plus the 1 W native burner.
      check(gears(r.quality.machines) > 0 and math.abs(fuel - 3375000) < 50,
        "non-normal coal debited %.1f J", fuel)
    end
    local moved = 0
    for _, box in ipairs(r.boxes) do moved = moved + box.get_item_count("iron-plate") end
    local billed = (5e6 - r.arm_motor.energy) * 0.85
    check(moved >= 20 and r.arm_use > 0 and math.abs(billed - r.arm_use) < 100,
      "five arms moved %d plates, segment used %.1f J, shaft billed %.1f J", moved, r.arm_use, billed)
    local used = 5e6 - r.input.energy
    check(used > 0 and math.abs(r.output.energy / used - 0.7225) < 0.001,
      "motor/alternator %.1f J recovered from %.1f J", r.output.energy, used)
    measure(r.spur, 0.80, "idle spur, local load")
    measure(r.coal, 0.8, "coal, 10 assemblers")
    measure(r.steam, 0.85, "steam, 8 assemblers")
    measure(r.gear, 0.8 * 0.96, "coal, speed gearbox, 4 assemblers")
    check(drive(r.wheel).stored_joules < r.before_save and shaft_work(r.coast) > r.coast_before_save,
      "wheel discharges after checkpoint, work %.1f J", shaft_work(r.coast))
    swap(r, "er-combustion-engine")
    r.foreign.link.force = game.create_force("shaft-test-force")
  elseif t == 616 then
    check(drive(r.foreign.machines[1]).rpm == 0, "a foreign link isolates the load on the next solve")
    game.merge_forces("shaft-test-force", "player")
  elseif t == 646 then
    check(drive(r.foreign.machines[1]).rpm > 0, "same-force power restored after force merge")
    r.foreign.link.destroy()
  elseif t == 676 then
    check(drive(r.foreign.machines[1]).rpm == 0, "silently destroyed link no longer transmits power")
  elseif t == 1081 then
    swap(r, "er-steam-engine")
  elseif t == 1561 then
    swap(r, "er-electric-motor")
  elseif t == 1921 then
    for _, rig in ipairs{r.slow, r.bearings} do
      local w = shaft_work(rig.machines) - rig.start_work
      local expected = 30 * 15 * 100 * (120 / 256) * (1 + rig.bearings * 0.30)
      check(math.abs(w - expected) < 600, "eight reductions, %d bearings: %.1f J expected %.1f J",
        rig.bearings, w, expected)
    end
    local short = gears(r.short.machines) - r.short.start
    local long = gears(r.long.machines) - r.long.start
    local pair = gears(r.pair.machines) - r.pair.start
    check(long > 0 and long < short * 0.75 and pair > short * 1.8,
      "1800 ticks: 1 tile %d (%.2f RPM), 61 tiles %d (%.2f RPM), 2 sources %d (%.2f RPM)", short,
      drive(r.short.source).rpm, long, drive(r.long.source).rpm, pair, drive(r.pair.source).rpm)
  elseif t == 2041 then
    swap(r)
    r.swap.link.destroy{raise_destroy = true}
  elseif t == 2101 then
    r.cut = shaft_work(r.swap.machines)
    r.cut_input = r.swap.source.energy
  elseif t == 2281 then
    check(drive(r.swap.machines[1]).rpm == 0 and shaft_work(r.swap.machines) == r.cut
        and r.swap.source.energy == r.cut_input, "shaft cut, no work or motor draw for 180 ticks")
    place("er-shaft", -40, -18)
  elseif t == 2401 then
    check(drive(r.swap.machines[1]).rpm > 0 and shaft_work(r.swap.machines) > r.cut,
      "same machines restart, +%.1f J work", shaft_work(r.swap.machines) - r.cut)
  elseif t == 3601 then
    local work = shaft_work(r.coast)
    check(drive(r.wheel).stored_joules == 0 and drive(r.coast[1]).rpm == 0
      and work > r.charged * 0.90 and work <= r.charged * 0.95 + 1000,
      "coast work %.1f J / stored %.1f J, then stopped", work, r.charged)
    check(r.idle.energy == 1e6, "unconnected motor consumes no energy")
    local left = r.loop_motor.energy + r.generator.energy
    check(r.max_generation > 0 and r.loop_peak <= r.loop_start + 1000 and left < 1000 and drive(r.loop[1]).rpm == 0,
      "closed loop seed %.1f J peak (buffers + products) %.1f J remaining %.1f J peak output %.1f W",
      r.loop_start, r.loop_peak, left, r.max_generation)
    log(("[SHAFT] %s %s failures=%d"):format(storage.failures == 0 and "PASS" or "FAILED",
      script.test_arg == "resume" and "resumed" or "uninterrupted", storage.failures))
    script.finish_test(storage.failures == 0)
  end
end

script.on_event(defines.events.on_tick, function(event)
  if event.tick == 1 then build() end
  if event.tick >= 1 then run(event.tick, storage.r) end
end)
