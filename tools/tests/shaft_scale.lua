-- Used by shaft_check.py. Each cell has one windmill, a 5-tile drive and two assemblers.
-- The connected grid adds a vertical shaft spine every 16 tiles, tied across the top.
local API = "engineering_revolution"
local function debug_drive(entity)
  return assert(remote.call(API, "get_mechanical_debug", entity.unit_number))
end

local function add(name, x, y)
  local e = assert(storage.surface.create_entity {
    name = name, position = {x + 0.5, y + 0.5}, direction = defines.direction.north,
    force = "player", raise_built = true
  }, name)
  storage.count = storage.count + 1
  return e
end

local params = require("layout")
local layout, cells = params.name, params.cells
local function build()
  storage.layout, storage.cells = layout, cells
  local interval = settings.global["er-mechanical-update-interval"].value
  storage.machines, storage.links, storage.count = {}, {}, 0
  local columns = math.ceil(math.sqrt(cells * 6 / 16))
  local rows = math.ceil(cells / columns)
  local s = game.create_surface("shaft-scale", {seed = 427520})
  storage.surface = s
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({columns * 8, rows * 3}, math.ceil(math.max(columns * 8, rows * 3) / 32) + 1)
  s.force_generate_chunk_requests()
  game.forces.player.recipes["iron-gear-wheel"].enabled = true
  local grid = layout == "grid" or layout == "reconnect"
  if grid then
    for x = 0, (columns - 1) * 16 do add("er-shaft", x, 0) end
    for col = 0, columns - 1 do
      local height = math.floor((cells - 1 - col) / columns) * 6 + 4
      for y = 1, height do add("er-shaft", col * 16, y) end
    end
  end
  storage.backbone = storage.count
  for i = 0, cells - 1 do
    local x, y = (i % columns) * 16, math.floor(i / columns) * 6 + 4
    add("er-windmill", x + 2, y)
    for dx = 4, 8 do
      local shaft = add("er-shaft", x + dx, y)
      if dx == 6 and i % 16 == 0 then
        storage.links[#storage.links+1] = {x = x + dx, y = y, shaft = shaft}
      end
    end
    for dx = 10, 13, 3 do
      local a = add("er-mechanical-assembler", x + dx, y)
      a.set_recipe("iron-gear-wheel")
      if layout ~= "idle" then a.insert{name = "iron-plate", count = 100} end
      storage.machines[#storage.machines+1] = a
    end
  end
  log(("[SHAFT] layout=%s cells=%d entities=%d consumers=%d interval=%d"):format(
    layout, cells, storage.count, #storage.machines, interval))
end

local function check_load()
  local first = debug_drive(storage.machines[1])
  local last = debug_drive(storage.machines[#storage.machines])
  local joined = storage.layout == "grid" or storage.layout == "reconnect"
  if storage.cells > 1 then assert((first.net_id == last.net_id) == joined, "unexpected shaft connectivity") end
  local finished, minimum = 0, math.huge
  storage.previous = storage.previous or {}
  for i, a in ipairs(storage.machines) do
    local products = a.products_finished
    minimum = math.min(minimum, products - (storage.previous[i] or 0))
    finished = finished + products
    storage.previous[i] = products
  end
  if storage.layout == "idle" then
    assert(finished == 0 and first.tau_demand == 0, "idle load")
  else
    assert(minimum > 0 and first.tau_demand > 0, "expected every assembler to work")
    assert(first.rpm > 0 and first.rpm < 90, "expected loaded shaft to slow")
  end
  log(("[SHAFT] tick=%d layout=%s cells=%d entities=%d gears=%d min_gain=%d first_rpm=%.3f last_rpm=%.3f"):format(
    game.tick, layout, cells, cells * 8 + storage.backbone, finished, minimum, first.rpm, last.rpm))
end

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  if tick == 1 then build() end
  if tick == 180 then
    check_load()
    storage.started = tick
    if game.is_multiplayer() then game.server_save("shaft") end
  end
  if tick <= 180 then return end
  local step = tick - storage.started
  if storage.layout == "reconnect" then
    if step % 240 == 60 then
      for _, l in ipairs(storage.links) do l.shaft.destroy{raise_destroy = true} end
    elseif step % 240 == 180 then
      for _, l in ipairs(storage.links) do l.shaft = add("er-shaft", l.x, l.y) end
    elseif step == 135 and script.test_arg == "resume" then
      assert(debug_drive(storage.machines[1]).rpm == 0, "removed link still transmits")
    end
  end
  -- Spread automated feeding across ticks. This cost is included in loaded benchmarks.
  if storage.layout ~= "idle" then
    for i = tick % 600 + 1, #storage.machines, 600 do
      local a = storage.machines[i]
      a.get_output_inventory().clear()
      a.insert{name = "iron-plate", count = 100}
    end
  end
  if script.test_arg == "resume" and step >= 270 and (step - 270) % 240 == 0 then
    local final = 270 + (params.cycles or 0) * 240
    if step == 270 or step == final or (step - 270) % 7200 == 0 then check_load() end
    if step == final then
      log("[SHAFT] PASS resumed factory")
      script.finish_test(true)
    end
  end
end)
