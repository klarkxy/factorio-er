-- Engineering Revolution: Playable Interactive Sandbox Scenario
-- Showcases Playtests 1-3, all 10 Engineering Domains, and the Ground Joint-Run Trial Hub.

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  return surface.create_entity(spec)
end

local function draw_sign(surface, text_key, x, y, color)
  rendering.draw_text{
    text = { "er-sandbox." .. text_key },
    surface = surface,
    target = { x, y },
    color = color or { r = 1.0, g = 0.92, b = 0.55 },
    scale = 1.6,
    alignment = "center"
  }
end

local function spawn_power_hub(surface, x, y)
  local eei = surface.create_entity{ name = "electric-energy-interface", position = { x, y }, force = "player" }
  if eei and eei.valid then
    eei.electric_buffer_size = 1e9
    eei.power_production = 2e8 / 60
    eei.power_usage = 0
    eei.energy = 1e9
  end
  surface.create_entity{ name = "substation", position = { x + 3, y }, force = "player" }
end

local function build_sandbox()
  if storage.sandbox_built then return end
  storage.sandbox_built = true

  local surface = game.surfaces[1]
  surface.always_day = true
  surface.request_to_generate_chunks({ 0, 0 }, 4)
  surface.force_generate_chunk_requests()

  -- Flat showcase ground + northern river shoreline (y in [-25, -20] = water)
  local tiles = {}
  for x = -72, 72 do
    for y = -28, 60 do
      local tname = (y >= -25 and y <= -20) and "water" or "refined-concrete"
      if y > -20 and y < -17 then tname = "grass-1" end
      tiles[#tiles + 1] = { name = tname, position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  for _, e in ipairs(surface.find_entities({ { -72, -28 }, { 72, 60 } })) do
    if e.type ~= "character" then
      e.destroy()
    end
  end

  local force = game.forces["player"]
  force.research_all_technologies()

  -- ==========================================================================
  -- ZONE 1 (NW): Playtest 1 — Same-Row 3 Products + Clutch + Power Splitter
  -- ==========================================================================
  draw_sign(surface, "zone-p1", -45, -22, { r = 0.95, g = 0.80, b = 0.35 })

  place(surface, { name = "er-waterwheel", position = { -55.5, -18.5 }, direction = defines.direction.north })
  local a1 = place(surface, { name = "er-mechanical-assembler", position = { -52.5, -18.5 } })
  local a2 = place(surface, { name = "er-mechanical-assembler", position = { -49.5, -18.5 } })
  local a3 = place(surface, { name = "er-mechanical-assembler", position = { -46.5, -18.5 } })
  a1.set_recipe("iron-gear-wheel"); a1.insert({ name = "iron-plate", count = 500 })
  a2.set_recipe("pipe");            a2.insert({ name = "iron-plate", count = 500 })
  a3.set_recipe("transport-belt");  a3.insert({ name = "iron-plate", count = 500 }); a3.insert({ name = "iron-gear-wheel", count = 500 })

  -- Clutch + Power Splitter demo branch south of the waterwheel
  place(surface, { name = "er-shaft", position = { -55.5, -16.5 }, direction = defines.direction.north })
  place(surface, { name = "er-clutch", position = { -55.5, -15.5 }, direction = defines.direction.north })
  place(surface, { name = "er-power-splitter", position = { -55.5, -14.5 }, direction = defines.direction.west })
  place(surface, { name = "er-blower", position = { -57.0, -14.0 }, direction = defines.direction.north })
  local sa = place(surface, { name = "er-mechanical-assembler", position = { -53.5, -14.5 } })
  sa.set_recipe("iron-gear-wheel"); sa.insert({ name = "iron-plate", count = 500 })

  -- ==========================================================================
  -- ZONE 2 (North): Playtest 2 — Blower + Combustion Chamber + Heat + Steam + Flywheel
  -- ==========================================================================
  draw_sign(surface, "zone-p2", -8, -22, { r = 1.00, g = 0.52, b = 0.18 })

  place(surface, { name = "er-waterwheel", position = { -14.5, -18.5 }, direction = defines.direction.north })
  for sy = -16, -11 do
    place(surface, { name = "er-shaft", position = { -14.5, sy - 0.5 }, direction = defines.direction.north })
  end
  place(surface, { name = "er-blower", position = { -14.0, -10.0 }, direction = defines.direction.south })
  local cc = place(surface, { name = "er-combustion-chamber", position = { -14.5, -6.5 } })
  cc.insert({ name = "coal", count = 100 })
  for hx = -12, -8 do
    place(surface, { name = "er-heat-pipe", position = { hx - 0.5, -6.5 } })
  end
  place(surface, { name = "er-heat-boiler", position = { -10.5, -8.0 }, direction = defines.direction.north })
  local wp = place(surface, { name = "infinity-pipe", position = { -8.5, -7.5 } })
  wp.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  place(surface, { name = "er-steam-engine", position = { -10.5, -10.5 }, direction = defines.direction.north })
  place(surface, { name = "er-flywheel", position = { -7.5, -10.5 }, direction = defines.direction.north })
  for i = 1, 3 do
    local ma = place(surface, { name = "er-mechanical-assembler", position = { -4.5 + (i - 1) * 3, -10.5 } })
    ma.set_recipe("iron-gear-wheel"); ma.insert({ name = "iron-plate", count = 500 })
  end
  local sm = place(surface, { name = "er-central-smelter", position = { -6.5, -6.5 } })
  sm.insert({ name = "iron-ore", count = 500 })
  place(surface, { name = "er-waste-heat-recoverer", position = { -6.0, -3.0 } })
  place(surface, { name = "er-heat-pipe", position = { -5.5, -1.5 } })
  place(surface, { name = "er-cooling-fin", position = { -5.5, -0.5 } })

  -- ==========================================================================
  -- ZONE 3 (NE): Playtest 3 — Demand-Driven Generator & Remote Motor Outpost
  -- ==========================================================================
  draw_sign(surface, "zone-p3", 32, -22, { r = 0.35, g = 0.78, b = 1.00 })

  place(surface, { name = "er-waterwheel", position = { 24.5, -18.5 }, direction = defines.direction.north })
  place(surface, { name = "er-generator", position = { 27.5, -18.5 } })
  local sib = place(surface, { name = "er-mechanical-assembler", position = { 30.5, -18.5 } })
  sib.set_recipe("iron-gear-wheel"); sib.insert({ name = "iron-plate", count = 500 })
  place(surface, { name = "small-electric-pole", position = { 27.5, -16.5 } })
  place(surface, { name = "small-electric-pole", position = { 27.5, -11.5 } })
  place(surface, { name = "small-electric-pole", position = { 27.5, -6.5 } })

  for ox = 28, 34 do
    for oy = -6, -2 do
      surface.create_entity{ name = "iron-ore", position = { ox, oy }, amount = 50000 }
    end
  end
  place(surface, { name = "er-electric-motor", position = { 27.5, -4.5 } })
  place(surface, { name = "er-mechanical-drill", position = { 30.5, -4.5 }, direction = defines.direction.north })
  place(surface, { name = "steel-chest", position = { 30.5, -6.5 } })

  -- ==========================================================================
  -- ZONE 4 (SW): Metallurgy + Reflux Chemistry + Counterflow Cryogenics
  -- ==========================================================================
  draw_sign(surface, "zone-ind", -32, 6, { r = 0.30, g = 0.88, b = 0.95 })
  spawn_power_hub(surface, -52, 22)
  spawn_power_hub(surface, -34, 22)
  spawn_power_hub(surface, -16, 22)

  -- Metallurgy
  local bf = place(surface, { name = "er-blast-furnace", position = { -54.0, 16.0 } })
  bf.set_recipe("er-melt-iron-ore"); bf.insert({ name = "iron-ore", count = 500 }); bf.temperature = 650
  local bh = place(surface, { name = "er-electric-heater", position = { -54.0, 19.0 } }); bh.temperature = 700
  place(surface, { name = "er-electric-fan", position = { -58.0, 16.0 }, direction = defines.direction.east })
  place(surface, { name = "er-molten-pool", position = { -54.5, 12.5 } })
  local cast = place(surface, { name = "er-casting-machine", position = { -51.5, 12.5 } })
  cast.set_recipe("er-cast-iron-gear")
  place(surface, { name = "er-electric-motor", position = { -43.5, 12.5 } })
  local rm = place(surface, { name = "er-rolling-mill", position = { -46.5, 12.5 } })
  rm.set_recipe("er-roll-steel-plate")
  local sp_ms = place(surface, { name = "infinity-pipe", position = { -46.5, 10.5 } })
  sp_ms.set_infinity_pipe_filter({ name = "er-molten-steel", percentage = 1.0, temperature = 1600, mode = "at-least" })

  -- Reflux Chemistry (Distillation Stage + Chilled Reflux Condenser + Heat Source)
  local ch_stage = place(surface, { name = "er-distillation-stage", position = { -36.5, 14.5 }, direction = defines.direction.north })
  ch_stage.set_recipe("er-distill-crude-light-bias")
  ch_stage.temperature = 400
  place(surface, { name = "er-heat-pipe", position = { -35.5, 16.5 } })
  local ch_heater = place(surface, { name = "er-electric-heater", position = { -34.0, 17.0 } })
  ch_heater.temperature = 450
  local ch_oil = place(surface, { name = "infinity-pipe", position = { -38.5, 14.5 } })
  ch_oil.set_infinity_pipe_filter({ name = "crude-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
  for ox = -37.5, -35.5, 1 do
    local vp = place(surface, { name = "infinity-pipe", position = { ox, 12.5 } })
    vp.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" })
  end
  local ch_cond = place(surface, { name = "er-reflux-condenser", position = { -36.5, 17.5 }, direction = defines.direction.north })
  ch_cond.set_recipe("er-condense-reflux-cryo")
  local ch_loil = place(surface, { name = "infinity-pipe", position = { -36.5, 19.5 } })
  ch_loil.set_infinity_pipe_filter({ name = "light-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
  local ch_cool = place(surface, { name = "infinity-pipe", position = { -38.5, 17.5 } })
  ch_cool.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -40, mode = "at-least" })

  -- Counterflow Cryogenics (300C / 0C passive crossover)
  place(surface, { name = "er-heat-exchanger", position = { -26.5, 14.5 }, direction = defines.direction.north })
  place(surface, { name = "er-heat-exchanger", position = { -23.5, 14.5 }, direction = defines.direction.north })
  local hi = place(surface, { name = "infinity-pipe", position = { -28.5, 13.5 } })
  hi.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 300, mode = "at-least" })
  local ci = place(surface, { name = "infinity-pipe", position = { -21.5, 15.5 } })
  ci.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 0, mode = "at-least" })
  place(surface, { name = "pipe", position = { -21.5, 13.5 } })
  place(surface, { name = "pipe", position = { -28.5, 15.5 } })

  -- Heat Pump + Cooling Tower
  local hp = place(surface, { name = "er-heat-pump", position = { -14.5, 14.5 } })
  hp.set_recipe("er-heat-pump-chill")
  local hpi = place(surface, { name = "infinity-pipe", position = { -16.5, 13.5 } })
  hpi.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" })
  local hpc = place(surface, { name = "infinity-pipe", position = { -12.5, 13.5 } })
  hpc.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
  local hph = place(surface, { name = "infinity-pipe", position = { -12.5, 15.5 } })
  hph.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })

  -- ==========================================================================
  -- ZONE 5 (SE): Optics + Electromagnetism + Accelerator Ring + Joint Trial Hub
  -- ==========================================================================
  draw_sign(surface, "zone-front", 28, 6, { r = 0.88, g = 0.38, b = 1.00 })
  for px = 4, 58, 18 do
    spawn_power_hub(surface, px, 22)
    spawn_power_hub(surface, px, 40)
  end
  -- Ensure north superconducting coils & particle target (y = 9.5..11.0) have full substation coverage
  surface.create_entity{ name = "substation", position = { 20, 11 }, force = "player" }
  surface.create_entity{ name = "substation", position = { 45, 11 }, force = "player" }

  -- Optics
  place(surface, { name = "er-laser-emitter", position = { 4.5, 14.5 }, direction = defines.direction.east })
  place(surface, { name = "er-optical-mirror", position = { 10.5, 14.5 }, direction = defines.direction.east })
  place(surface, { name = "er-beam-splitter", position = { 10.5, 19.5 }, direction = defines.direction.south })
  place(surface, { name = "er-focusing-lens", position = { 10.5, 22.5 }, direction = defines.direction.south })
  local proc = place(surface, { name = "er-optical-processor", position = { 10.5, 27.5 } })
  proc.set_recipe("er-optical-precision-frame")
  proc.insert({ name = "steel-plate", count = 200 })
  proc.insert({ name = "copper-plate", count = 200 })
  proc.insert({ name = "advanced-circuit", count = 200 })
  place(surface, { name = "er-optical-absorber", position = { 5.0, 19.0 } })
  place(surface, { name = "er-heat-pipe", position = { 5.5, 20.5 } })

  -- Superconducting Accelerator Ring (y = 14..28, x = 24..42)
  place(surface, { name = "er-bending-magnet", position = { 24.5, 14.5 }, direction = defines.direction.east })
  place(surface, { name = "er-particle-injector", position = { 28.5, 14.5 }, direction = defines.direction.east })
  place(surface, { name = "er-accelerator-cavity", position = { 32.5, 14.5 }, direction = defines.direction.east })
  place(surface, { name = "er-beam-extractor", position = { 36.5, 14.5 }, direction = defines.direction.north })
  local tgt = place(surface, { name = "er-particle-target", position = { 36.5, 9.5 } })
  tgt.set_recipe("er-beam-high-energy-matrix")
  tgt.insert({ name = "er-precision-frame", count = 100 })
  tgt.insert({ name = "er-superconducting-wire", count = 200 })
  tgt.insert({ name = "processing-unit", count = 100 })
  place(surface, { name = "er-bending-magnet", position = { 40.5, 14.5 }, direction = defines.direction.south })
  place(surface, { name = "er-bending-magnet", position = { 40.5, 26.5 }, direction = defines.direction.west })
  place(surface, { name = "er-accelerator-cavity", position = { 32.5, 26.5 }, direction = defines.direction.west })
  place(surface, { name = "er-bending-magnet", position = { 24.5, 26.5 }, direction = defines.direction.north })
  for _, pos in ipairs({ { 24.0, 11.0 }, { 40.0, 11.0 }, { 40.0, 30.0 }, { 24.0, 30.0 } }) do
    local c = place(surface, { name = "er-superconducting-coil", position = pos })
    c.set_recipe("er-cryo-coil-cooling")
    local ip = place(surface, { name = "infinity-pipe", position = { pos[1] - 1.5, pos[2] + 0.5 } })
    ip.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = -50, mode = "at-least" })
    local op = place(surface, { name = "infinity-pipe", position = { pos[1] + 1.5, pos[2] + 0.5 } })
    op.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
  end

  -- Ground Joint-Run Trial Hub (idle with NO recipe until player clicks "Start Trial Tier 1";
  -- surrounded by stocked supply chests + bulk inserters so materials never drain while exploring!)
  local hub = place(surface, { name = "er-joint-trial-hub", position = { 18.5, 42.5 } })
  hub.set_recipe(nil)
  local supply_items = {
    { name = "iron-plate",            dx = -2, dy = -4, ins_dy = -3, dir = defines.direction.north },
    { name = "copper-plate",          dx = -1, dy = -4, ins_dy = -3, dir = defines.direction.north },
    { name = "steel-plate",           dx =  0, dy = -4, ins_dy = -3, dir = defines.direction.north },
    { name = "iron-gear-wheel",       dx =  1, dy = -4, ins_dy = -3, dir = defines.direction.north },
    { name = "er-precision-frame",    dx = -2, dy =  4, ins_dy =  3, dir = defines.direction.south },
    { name = "processing-unit",       dx = -1, dy =  4, ins_dy =  3, dir = defines.direction.south },
    { name = "er-high-energy-matrix", dx =  0, dy =  4, ins_dy =  3, dir = defines.direction.south },
    { name = "er-engineering-data",   dx =  1, dy =  4, ins_dy =  3, dir = defines.direction.south }
  }
  for _, s in ipairs(supply_items) do
    local chest = place(surface, { name = "infinity-chest", position = { 18.5 + s.dx, 42.5 + s.dy } })
    chest.set_infinity_container_filter(1, { name = s.name, count = 200, mode = "at-least" })
    place(surface, { name = "fast-inserter", position = { 18.5 + s.dx, 42.5 + s.ins_dy }, direction = s.dir })
  end
  local hst = place(surface, { name = "infinity-pipe", position = { 15.5, 41.5 } })
  hst.set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 165, mode = "at-least" })
  local hcl = place(surface, { name = "infinity-pipe", position = { 21.5, 41.5 } })
  hcl.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" })
end

script.on_event(defines.events.on_tick, function(event)
  if not storage.sandbox_built and event.tick >= 1 then
    build_sandbox()
  end
end)

script.on_event(defines.events.on_player_created, function(event)
  if game.tick >= 1 then
    build_sandbox()
  end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  player.cheat_mode = true
  player.teleport({ 0, -4 }, game.surfaces[1])

  local starter = {
    ["er-waterwheel"] = 5,
    ["er-mechanical-assembler"] = 10,
    ["er-shaft"] = 50,
    ["er-shaft-corner"] = 20,
    ["er-shaft-junction"] = 20,
    ["er-clutch"] = 10,
    ["er-power-splitter"] = 10,
    ["er-blower"] = 10,
    ["er-combustion-chamber"] = 5,
    ["er-heat-pipe"] = 50,
    ["er-heat-boiler"] = 5,
    ["er-steam-engine"] = 5,
    ["er-flywheel"] = 5,
    ["er-generator"] = 5,
    ["er-electric-motor"] = 5,
    ["er-laser-emitter"] = 5,
    ["er-optical-mirror"] = 20,
    ["er-beam-splitter"] = 10,
    ["er-focusing-lens"] = 10
  }
  for name, cnt in pairs(starter) do
    player.insert({ name = name, count = cnt })
  end

  player.print({ "er-sandbox.welcome-title" })
  player.print({ "er-sandbox.welcome-guide" })
end)
