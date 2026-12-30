-- Shared deterministic factory builders & dynamic workloads for Issue #19 performance baselines.
-- Lives under scenarios/er-tests/ (excluded from player release packages).

local M = {}

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  return assert(surface.create_entity(spec), "Failed to place " .. tostring(spec.name))
end

function M.unlock_all_er_techs()
  local force = game.forces["player"]
  for name, tech in pairs(force.technologies) do
    if name:sub(1, 3) == "er-" or name == "steel-processing" or name == "oil-processing"
      or name == "advanced-oil-processing" or name == "automation" or name == "automation-2"
      or name == "logistics" or name == "fluid-handling" or name == "electronics"
      or name == "circuit-network" or name == "laser" or name == "uranium-processing" then
      tech.researched = true
    end
  end
end

function M.spawn_power_hub(surface, x, y)
  local eei = surface.create_entity({
    name = "electric-energy-interface",
    position = { x, y },
    force = "player"
  })
  if eei and eei.valid then
    eei.electric_buffer_size = 1e9
    eei.power_production = 2e8 / 60 -- 200 MW test source
    eei.power_usage = 0
    eei.energy = 1e9
  end
  local pole = surface.create_entity({
    name = "substation",
    position = { x + 3, y },
    force = "player"
  })
  return eei, pole
end

function M.build_arena(surface, radius_chunks, min_x, max_x, min_y, max_y)
  surface.request_to_generate_chunks({ 0, 0 }, radius_chunks)
  surface.force_generate_chunk_requests()

  local tiles = {}
  for x = min_x, max_x do
    for y = min_y, max_y do
      local tname = (y >= -25 and y <= -20) and "water" or "grass-1"
      tiles[#tiles + 1] = { name = tname, position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  for _, e in ipairs(surface.find_entities({ { min_x, min_y }, { max_x, max_y } })) do
    if e.valid and e.type ~= "character" then
      e.destroy({ raise_destroy = true })
    end
  end
end

function M.setup_empty(surface)
  M.build_arena(surface, 10, -160, 160, -40, 180)
  remote.call("engineering_revolution", "force_sync")
  return remote.call("engineering_revolution", "get_storage_summary")
end

function M.setup_idle_factory(surface, target_count)
  M.unlock_all_er_techs()
  M.build_arena(surface, 10, -160, 160, -40, 180)
  local total = 0

  for i = 0, 27 do
    local wx = -126.5 + i * 9
    place(surface, { name = "er-waterwheel", position = { wx, -18.5 }, direction = defines.direction.north })
    -- Perpendicular shaft at y=-16.5 keeps all downstream machines geometrically isolated at 0 RPM.
    place(surface, { name = "er-shaft", position = { wx, -16.5 }, direction = defines.direction.east })
    total = total + 2
    for r = 1, 8 do
      if total >= math.floor(target_count * 0.50) then break end
      place(surface, { name = "er-shaft", position = { wx, -15.5 + (r - 1) * 3 }, direction = defines.direction.north })
      place(surface, { name = "er-shaft-junction", position = { wx, -14.5 + (r - 1) * 3 } })
      place(surface, { name = "er-mechanical-assembler", position = { wx + 2.0, -14.5 + (r - 1) * 3 } })
      place(surface, { name = "er-mechanical-assembler", position = { wx + 5.0, -14.5 + (r - 1) * 3 } })
      total = total + 4
    end
  end

  for i = 0, 44 do
    if total >= math.floor(target_count * 0.76) then break end
    local bx = -110.5 + (i % 15) * 14
    local by = 22.5 + math.floor(i / 15) * 14
    place(surface, { name = "er-combustion-chamber", position = { bx, by } })
    place(surface, { name = "er-electric-fan", position = { bx - 3.5, by - 0.5 }, direction = defines.direction.east })
    place(surface, { name = "er-heat-pipe", position = { bx + 2.0, by } })
    place(surface, { name = "er-heat-pipe", position = { bx + 3.0, by } })
    place(surface, { name = "er-central-smelter", position = { bx + 5.0, by } })
    place(surface, { name = "er-waste-heat-recoverer", position = { bx + 5.5, by + 2.5 } })
    total = total + 6
  end

  for i = 0, 39 do
    if total >= target_count then break end
    local ox = -110.5 + (i % 12) * 18
    local oy = 72.5 + math.floor(i / 12) * 16
    place(surface, { name = "er-laser-emitter", position = { ox, oy }, direction = defines.direction.east })
    place(surface, { name = "er-optical-mirror", position = { ox + 5.0, oy }, direction = defines.direction.east })
    place(surface, { name = "er-focusing-lens", position = { ox + 5.0, oy + 3.0 }, direction = defines.direction.south })
    place(surface, { name = "er-optical-processor", position = { ox + 5.0, oy + 7.0 } })
    place(surface, { name = "er-magnet-pole", position = { ox + 10.5, oy + 0.5 } })
    place(surface, { name = "er-magnetic-sorter", position = { ox + 13.0, oy + 1.0 } })
    total = total + 6
  end

  remote.call("engineering_revolution", "force_sync")
  return remote.call("engineering_revolution", "get_storage_summary"), total
end

function M.setup_active_factory(surface, target_count, include_south_power)
  M.unlock_all_er_techs()
  M.build_arena(surface, 10, -160, 160, -40, 180)

  local total = 0
  local max_gy = include_south_power and 164 or 140
  for gx = -126, 126, 18 do
    for gy = -10, max_gy, 18 do
      M.spawn_power_hub(surface, gx, gy)
    end
  end

  local num_ww = (target_count >= 500) and 28 or 4
  for i = 0, num_ww - 1 do
    local wx = -126.5 + i * 9
    place(surface, { name = "er-waterwheel", position = { wx, -18.5 }, direction = defines.direction.north })
    total = total + 1
    for r = 1, 8 do
      if total >= math.floor(target_count * 0.48) then break end
      place(surface, { name = "er-shaft", position = { wx, -16.5 + (r - 1) * 3 }, direction = defines.direction.north })
      place(surface, { name = "er-shaft-junction", position = { wx, -15.5 + (r - 1) * 3 } })
      place(surface, { name = "er-shaft", position = { wx, -14.5 + (r - 1) * 3 }, direction = defines.direction.north })
      local a1 = place(surface, { name = "er-mechanical-assembler", position = { wx + 2.0, -15.5 + (r - 1) * 3 } })
      a1.set_recipe("iron-gear-wheel")
      a1.insert({ name = "iron-plate", count = 500 })
      local a2 = place(surface, { name = "er-mechanical-assembler", position = { wx + 5.0, -15.5 + (r - 1) * 3 } })
      a2.set_recipe("pipe")
      a2.insert({ name = "iron-plate", count = 500 })
      total = total + 5
    end
  end

  local therm_blocks = (target_count >= 500) and 45 or 5
  for i = 0, therm_blocks - 1 do
    if total >= math.floor(target_count * 0.74) then break end
    local bx = -110.5 + (i % 15) * 14
    local by = 22.5 + math.floor(i / 15) * 14
    local cc = place(surface, { name = "er-combustion-chamber", position = { bx, by } })
    cc.insert({ name = "coal", count = 100 })
    place(surface, { name = "er-electric-fan", position = { bx - 3.5, by - 0.5 }, direction = defines.direction.east })
    place(surface, { name = "er-heat-pipe", position = { bx + 2.0, by } })
    place(surface, { name = "er-heat-pipe", position = { bx + 3.0, by } })
    local sm = place(surface, { name = "er-central-smelter", position = { bx + 5.0, by } })
    sm.insert({ name = "iron-ore", count = 300 })
    place(surface, { name = "er-waste-heat-recoverer", position = { bx + 5.5, by + 2.5 } })
    total = total + 6
  end

  local opt_blocks = (target_count >= 500) and 40 or 5
  for i = 0, opt_blocks - 1 do
    if total >= target_count then break end
    local ox = -110.5 + (i % 12) * 18
    local oy = 72.5 + math.floor(i / 12) * 16
    place(surface, { name = "er-laser-emitter", position = { ox, oy }, direction = defines.direction.east })
    place(surface, { name = "er-optical-mirror", position = { ox + 5.0, oy }, direction = defines.direction.east })
    place(surface, { name = "er-focusing-lens", position = { ox + 5.0, oy + 3.0 }, direction = defines.direction.south })
    local pr = place(surface, { name = "er-optical-processor", position = { ox + 5.0, oy + 7.0 } })
    pr.set_recipe("er-optical-precision-frame")
    pr.insert({ name = "steel-plate", count = 100 })
    pr.insert({ name = "copper-plate", count = 100 })
    pr.insert({ name = "advanced-circuit", count = 100 })
    place(surface, { name = "er-magnet-pole", position = { ox + 10.5, oy + 0.5 } })
    local ms = place(surface, { name = "er-magnetic-sorter", position = { ox + 13.0, oy + 1.0 } })
    ms.set_recipe("er-mag-sort-iron")
    ms.insert({ name = "iron-ore", count = 200 })
    place(surface, { name = "er-particle-injector", position = { ox + 9.0, oy + 7.0 }, direction = defines.direction.east })
    place(surface, { name = "er-accelerator-cavity", position = { ox + 12.0, oy + 7.0 }, direction = defines.direction.east })
    local tgt = place(surface, { name = "er-particle-target", position = { ox + 15.0, oy + 7.0 } })
    tgt.set_recipe("er-beam-enrich-steel")
    tgt.insert({ name = "iron-plate", count = 100 })
    tgt.insert({ name = "coal", count = 100 })
    total = total + 9
  end

  remote.call("engineering_revolution", "force_sync")
  return remote.call("engineering_revolution", "get_storage_summary"), total
end

function M.collect_reconnect_links(surface)
  local specs = {}
  for i = 0, 27 do
    local pos = { -126.5 + i * 9, -15.5 }
    local found = surface.find_entity("er-shaft-junction", pos)
    if found then
      specs[#specs + 1] = { name = "er-shaft-junction", position = pos, direction = found.direction }
    end
  end
  for i = 0, 14 do
    local pos = { -108.5 + i * 14, 22.5 }
    local found = surface.find_entity("er-heat-pipe", pos)
    if found then
      specs[#specs + 1] = { name = "er-heat-pipe", position = pos, direction = found.direction }
    end
  end
  for i = 0, 11 do
    local pos = { -105.5 + i * 18, 72.5 }
    local found = surface.find_entity("er-optical-mirror", pos)
    if found then
      specs[#specs + 1] = { name = "er-optical-mirror", position = pos, direction = found.direction }
    end
  end
  return specs
end

function M.burst_step(tick)
  if tick % 100 ~= 0 then return end
  local surface = game.surfaces[1]
  local active = storage.perf_burst_entities
  if active and #active > 0 then
    for i = #active, 1, -1 do
      local e = active[i]
      if e and e.valid then e.destroy({ raise_destroy = true }) end
    end
    storage.perf_burst_entities = {}
    return
  end

  local batch = {}
  for col = 0, 14 do
    local bx = -126.5 + col * 16
    local m = surface.create_entity({ name = "er-electric-motor", position = { bx, 150.5 }, direction = defines.direction.north, force = "player", raise_built = true })
    local s1 = surface.create_entity({ name = "er-shaft", position = { bx + 2.0, 150.5 }, direction = defines.direction.east, force = "player", raise_built = true })
    local j1 = surface.create_entity({ name = "er-shaft-junction", position = { bx + 3.0, 150.5 }, force = "player", raise_built = true })
    local a1 = surface.create_entity({ name = "er-mechanical-assembler", position = { bx + 5.0, 150.5 }, force = "player", raise_built = true })
    if a1 then a1.set_recipe("iron-gear-wheel"); a1.insert({ name = "iron-plate", count = 100 }) end
    local a2 = surface.create_entity({ name = "er-mechanical-assembler", position = { bx + 8.0, 150.5 }, force = "player", raise_built = true })
    if a2 then a2.set_recipe("pipe"); a2.insert({ name = "iron-plate", count = 100 }) end
    local htr = surface.create_entity({ name = "er-electric-heater", position = { bx + 0.5, 156.0 }, force = "player", raise_built = true })
    if htr then htr.temperature = 500 end
    local hp1 = surface.create_entity({ name = "er-heat-pipe", position = { bx + 2.0, 156.5 }, force = "player", raise_built = true })
    local hp2 = surface.create_entity({ name = "er-heat-pipe", position = { bx + 3.0, 156.5 }, force = "player", raise_built = true })
    local sm = surface.create_entity({ name = "er-central-smelter", position = { bx + 5.0, 156.5 }, force = "player", raise_built = true })
    if sm then sm.insert({ name = "iron-ore", count = 100 }) end
    local em = surface.create_entity({ name = "er-laser-emitter", position = { bx, 162.5 }, direction = defines.direction.east, force = "player", raise_built = true })
    local mir = surface.create_entity({ name = "er-optical-mirror", position = { bx + 4.0, 162.5 }, direction = defines.direction.east, force = "player", raise_built = true })
    local fl = surface.create_entity({ name = "er-focusing-lens", position = { bx + 4.0, 164.5 }, direction = defines.direction.south, force = "player", raise_built = true })
    local pr = surface.create_entity({ name = "er-optical-processor", position = { bx + 4.0, 167.5 }, force = "player", raise_built = true })
    local mp = surface.create_entity({ name = "er-magnet-pole", position = { bx + 8.5, 162.0 }, force = "player", raise_built = true })
    for _, ent in ipairs({ m, s1, j1, a1, a2, htr, hp1, hp2, sm, em, mir, fl, pr, mp }) do
      if ent then batch[#batch + 1] = ent end
    end
  end
  storage.perf_burst_entities = batch
end

function M.reconnect_step(tick)
  if tick % 100 ~= 0 then return end
  local surface = game.surfaces[1]
  local specs = storage.perf_link_specs or {}
  if not storage.perf_links_severed then
    for _, spec in ipairs(specs) do
      local e = surface.find_entity(spec.name, spec.position)
      if e and e.valid then e.destroy({ raise_destroy = true }) end
    end
    storage.perf_links_severed = true
  else
    for _, spec in ipairs(specs) do
      surface.create_entity({
        name = spec.name,
        position = spec.position,
        direction = spec.direction,
        force = "player",
        raise_built = true
      })
    end
    storage.perf_links_severed = false
  end
end

function M.topup_step(tick)
  if tick % 900 ~= 0 then return end
  local surface = game.surfaces[1]
  for _, e in ipairs(surface.find_entities_filtered({ force = "player" })) do
    if e.valid then
      local name = e.name
      if name == "er-mechanical-assembler" then
        e.get_inventory(defines.inventory.crafter_output).clear()
        if e.get_item_count("iron-plate") < 100 then e.insert({ name = "iron-plate", count = 400 }) end
      elseif name == "er-combustion-chamber" then
        if e.get_item_count("coal") < 40 then e.insert({ name = "coal", count = 80 }) end
      elseif name == "er-central-smelter" or name == "er-magnetic-sorter" then
        local out = e.get_inventory(defines.inventory.crafter_output)
        if out then out.clear() end
        if e.get_item_count("iron-ore") < 80 then e.insert({ name = "iron-ore", count = 200 }) end
      elseif name == "er-optical-processor" then
        e.get_inventory(defines.inventory.crafter_output).clear()
        if e.get_item_count("steel-plate") < 30 then
          e.insert({ name = "steel-plate", count = 80 })
          e.insert({ name = "copper-plate", count = 80 })
          e.insert({ name = "advanced-circuit", count = 80 })
        end
      elseif name == "er-particle-target" then
        e.get_inventory(defines.inventory.crafter_output).clear()
        if e.get_item_count("iron-plate") < 30 then
          e.insert({ name = "iron-plate", count = 80 })
          e.insert({ name = "coal", count = 80 })
        end
      end
    end
  end
end

return M
