-- Run via industry_layout_check.py in an isolated Factorio 2.1 profile.
-- Tests the resolved engine layout, not just the defaults from items.lua.
local tabs = {
  "logistics", "engineering-revolution", "er-thermal-process",
  "production", "intermediate-products", "combat"
}
local pending = {}
local checks = 0

local function check(value, message)
  assert(value, "[ER-LAYOUT] " .. message)
  checks = checks + 1
end

local function request(player, prototype)
  pending[player.request_translation(prototype.localised_name)] = prototype.name
end

script.on_event(defines.events.on_string_translated, function(event)
  local name = pending[event.id]
  if not name then return end
  check(event.translated and event.result ~= "", "Missing translation for " .. name)
  pending[event.id] = nil
end)

local function check_row(tab, row, names)
  for _, name in ipairs(names) do
    local item, recipe = prototypes.item[name], prototypes.recipe[name]
    check(item and not item.hidden and item.group.name == tab and item.subgroup.name == row,
      "Missing or misplaced item " .. name)
    check(recipe and not recipe.hidden and not recipe.hide_from_player_crafting
      and recipe.group.name == tab and recipe.subgroup.name == row,
      "Missing or misplaced recipe " .. name)
  end
  local subgroup = prototypes.item[names[1]].subgroup
  return subgroup.order
end

local function check_menu(player)
  local visible, counts, start = {}, {}, {}
  local last = ""
  for _, tab in ipairs(tabs) do
    local group = prototypes.item_group[tab]
    check(group and last < group.order, "Missing or unordered tab " .. tab)
    request(player, group)
    last = group.order
    visible[tab] = 0
  end
  -- All visible recipes, including machine-only recipes shown in red.
  -- Parameters are native blueprint placeholders, not a crafting tab.
  for name, recipe in pairs(prototypes.recipe) do
    local row, tab = recipe.subgroup.name, recipe.group.name
    if not recipe.hidden and not recipe.hide_from_player_crafting and row ~= "parameters" then
      check(visible[tab], "Unexpected tab " .. tab .. " for " .. name)
      visible[tab] = visible[tab] + 1
      counts[row] = (counts[row] or 0) + 1
      if player.force.recipes[name].enabled then start[row] = (start[row] or 0) + 1 end
      if name:sub(1, 3) == "er-" and prototypes.item[name] then
        local item = prototypes.item[name]
        check(item.subgroup.name == row, "Item and recipe disagree for " .. name)
      end
    end
  end
  for _, tab in ipairs(tabs) do check(visible[tab] > 0, "Empty tab " .. tab) end
  check(start["er-shaft-sources"] == 2 and start["er-shaft-loads"] == 3 and start["er-transmission"] == 1,
    "Starter crafting menu must expose separate power, load and transmission rows")
  local shaft = tabs[2]
  local sources = check_row(shaft, "er-shaft-sources", {
    "er-hand-crank", "er-windmill", "er-waterwheel", "er-electric-motor"
  })
  local loads = check_row(shaft, "er-shaft-loads", {
    "er-mechanical-drill", "er-mechanical-assembler", "er-research-center", "er-mechanical-inserter"
  })
  local shafts = check_row(shaft, "er-transmission", {
    "er-shaft", "er-underground-shaft", "er-gearbox", "er-clutch", "er-flywheel"
  })
  check(sources < loads and loads < shafts, "Power generation, use and transmission order")
  for row, count in pairs(counts) do
    if row:sub(1, 3) == "er-" then
      check(count <= 10, "Crafting row wraps at ten columns: " .. row)
      request(player, prototypes.item_subgroup[row])
    end
  end
  check_row(shaft, "er-shaft-auxiliaries", {"er-generator", "er-blower"})
  check_row(tabs[3], "er-heat-sources", {"er-firebox", "er-electric-heater"})
  check_row(tabs[3], "er-heat-loads", {"er-basic-smelter", "er-heat-boiler", "heat-exchanger"})
  check_row(tabs[3], "er-heat-transfer", {"er-heat-pipe", "er-underground-heat-pipe"})
  check_row(tabs[1], "belt", {"transport-belt", "splitter"})
  check_row(tabs[1], "er-transport", {"er-shipping-lane", "er-cargo-ship"})
  check_row(tabs[1], "er-aviation", {"er-airport", "er-cargo-aircraft"})
  check_row(tabs[4], "tool", {"repair-pack"})
  check_row(tabs[4], "er-modules", {"er-mod-high-speed-bearing"})
  check_row(tabs[4], "er-endgame", {"er-launch-pad"})
  check_row(tabs[5], "intermediate-product", {"iron-gear-wheel", "electronic-circuit"})
  check_row(tabs[3], "er-chemical-plants", {"er-distillation-stage", "chemical-plant"})
  check_row(tabs[5], "er-science-cards", {"er-card-mechanical", "er-card-material", "er-card-control"})
  check(counts["er-science-cards"] == 8, "Standard card recipes no longer fit one row")
  check(prototypes.recipe["er-card-mechanical-precision"].subgroup.name == "er-process-cards",
    "Alternate card recipe mixed into the standard card row")
  check(prototypes.recipe["er-invar-heat-pipe"].subgroup.name == "er-heat-transfer",
    "Alternate heat pipe missing from its equipment row")
  check(prototypes.recipe["er-thorium-fuel-cell"].subgroup.name == prototypes.recipe["uranium-fuel-cell"].subgroup.name,
    "Thorium route missing from nuclear fuel recipes")
  check_row(tabs[6], "ammo", {"firearm-magazine"})
  check_row(tabs[6], "er-field-tools", {"er-starter-roboport"})
  if script.active_mods["space-age"] then
    check_row(tabs[4], "space-platform", {"space-platform-foundation", "asteroid-collector"})
  end
  for name, item in pairs(prototypes.item) do
    if item.hidden and item.place_result and name:sub(1, 3) == "er-" then
      local row = item.subgroup.name
      check(row ~= "er-mechanical" and row ~= "er-pneumatic", "Obsolete placeable item " .. name)
    end
  end
  check(prototypes.recipe["er-passive-facility-cycle"].hidden, "Internal drive visible")
  log("[ER-LAYOUT] Recipe totals " .. serpent.line(visible))
end

local function check_start(player)
  for _, name in ipairs{"er-windmill", "er-mechanical-drill", "er-shaft", "iron-gear-wheel"} do
    local recipe = player.force.recipes[name]
    check(recipe.enabled, "Starter recipe disabled: " .. name)
    for _, ingredient in pairs(recipe.ingredients) do
      player.insert{name = ingredient.name, count = ingredient.amount}
    end
    check(player.get_craftable_count(name) >= 1, "Cannot hand craft " .. name)
    check(player.begin_crafting{count = 1, recipe = name} == 1, "Cannot queue " .. name)
    player.cancel_crafting{index = 1, count = 1}
  end
end

local function check_tools(player, surface)
  local cursor = player.cursor_stack
  for _, name in ipairs{"blueprint-book", "deconstruction-planner", "upgrade-planner", "blueprint"} do
    local item = prototypes.item[name]
    check(item and not item.hidden and item.group.name == "production" and item.subgroup.name == "tool",
      "Tool not in original row: " .. name)
    check(item.has_flag("always-show") and item.has_flag("spawnable"), "Planner flags lost for " .. name)
    check(cursor.set_stack{name = name, count = 1} and cursor.name == name, "Cannot pick up " .. name)
  end
  cursor.set_blueprint_entities{
    {entity_number = 1, name = "er-mechanical-drill", position = {0.5, 0.5}},
    {entity_number = 2, name = "er-shaft", position = {2.5, 0.5}},
    {entity_number = 3, name = "wooden-chest", position = {0.5, -1.5}}
  }
  -- Factorio skips mining drill ghosts on barren ground.
  assert(surface.create_entity{name = "iron-ore", position = {15.5, 10.5}, amount = 500})
  local built = cursor.build_blueprint{
    surface = surface, position = {15, 10}, force = player.force,
    direction = defines.direction.east, skip_fog_of_war = false
  }
  local ghosts = {}
  for _, entity in ipairs(built) do ghosts[entity.ghost_name] = entity end
  check(ghosts["er-mechanical-drill"] and ghosts["er-shaft"] and ghosts["wooden-chest"],
    "Mixed vanilla/ER blueprint could not be rotated and placed")
  check(ghosts["er-mechanical-drill"].direction == defines.direction.east, "Blueprint rotation lost")
  cursor.clear()
end

local function check_mining(player, surface)
  local name = "er-mechanical-drill"
  check(prototypes.entity[name].mining_drill_radius == prototypes.entity["electric-mining-drill"].mining_drill_radius,
    "Drill no longer matches the vanilla 5x5 coverage")
  local center = {x = 3.5, y = 0.5}
  storage.edge = surface.create_entity{name = "iron-ore", position = {5.5, 2.5}, amount = 1}
  storage.outside = surface.create_entity{name = "iron-ore", position = {6.5, 0.5}, amount = 100}
  player.cursor_stack.set_stack{name = name, count = 1}
  -- Move north by one tile. Both deposits are now just outside the area.
  check(not player.can_build_from_cursor{position = {3.5, -0.5}}, "Drill accepts ore outside its area")
  check(player.can_build_from_cursor{position = center}, "Cannot place drill over corner deposit")
  player.build_from_cursor{position = center}
  local drill = assert(surface.find_entity(name, center))
  storage.drill = drill
  local area = drill.mining_area
  check(area.left_top.x > 0.5 and area.left_top.x <= 1.5 and area.left_top.y > -2.5 and area.left_top.y <= -1.5
    and area.right_bottom.x >= 5.5 and area.right_bottom.x < 6.5
    and area.right_bottom.y >= 2.5 and area.right_bottom.y < 3.5, "Incorrect live mining area")
  assert(surface.create_entity{name = "er-windmill", position = {-0.5, 0.5}, force = player.force, raise_built = true})
  assert(surface.create_entity{name = "er-shaft", position = {1.5, 0.5}, force = player.force, raise_built = true})
  assert(surface.create_entity{name = "wooden-chest", position = {3.5, -1.5}, force = player.force})
end

-- Check actual render objects. Reading get_player_ui_state would refresh the
-- cursor overlays itself and could hide a missed engine event.
local function check_coverage(player, expected)
  local drill = storage.drill
  local area = drill.mining_area
  local function matches(corner, pos)
    return corner.entity == drill
      and math.abs(drill.position.x + corner.offset[1] - pos.x) < 0.001
      and math.abs(drill.position.y + corner.offset[2] - pos.y) < 0.001
  end
  local found = 0
  for _, obj in pairs(rendering.get_all_objects("engineering-revolution")) do
    if obj.valid and obj.type == "rectangle" and obj.surface == player.surface
        and matches(obj.left_top, area.left_top) and matches(obj.right_bottom, area.right_bottom) then
      check(obj.draw_on_ground and not obj.filled, "Coverage must leave the ore visible")
      check(obj.players and #obj.players == 1 and obj.players[1] == player
        and obj.forces and #obj.forces == 1 and obj.forces[1] == player.force, "Coverage leaked to other viewers")
      storage.outline = obj
      found = found + 1
    end
  end
  check(found == expected, "Expected " .. expected .. " drill outline(s), saw " .. found)
end

local shaft_tools = {
  "er-research-center", "er-crusher-screener", "er-precision-lathe",
  "er-scrap-recycler", "er-mechanical-turret"
}

local function check_cursor(player, tick)
  local drill = storage.drill
  if tick == 5 then
    player.clear_cursor()
    player.selected = nil
    player.selected = drill
    check_coverage(player, 1)
    remote.call("engineering_revolution", "set_player_inspector_mode", player.index, "off")
    check_coverage(player, 0)
    remote.call("engineering_revolution", "set_player_inspector_mode", player.index, "native")
    check_coverage(player, 1)
  elseif tick == 6 then
    player.cursor_stack.set_stack{name = "er-mechanical-drill", count = 1}
  elseif tick == 9 then
    check_coverage(player, 0)
    player.clear_cursor()
  elseif tick == 12 then
    check(player.selected == drill, "Hover target lost while clearing the cursor")
    check_coverage(player, 1)
    player.selected = nil
    check_coverage(player, 0)
  elseif tick >= 18 and tick < 18 + #shaft_tools * 6 then
    -- The cursor-stack change event runs after the requesting script finishes.
    local name = shaft_tools[math.floor((tick - 18) / 6) + 1]
    local phase = (tick - 18) % 6
    if phase == 0 then
      check(player.cursor_stack.set_stack{name = name, count = 1}, "Cannot pick up " .. name)
    elseif phase == 2 or phase == 5 then
      local frames = 0
      for _, obj in pairs(rendering.get_all_objects("engineering-revolution")) do
        if obj.valid and obj.type == "rectangle" and obj.surface == player.surface then frames = frames + 1 end
      end
      if phase == 2 then
        check(frames == 3, "Missing windmill, shaft or drill preview for " .. name)
        player.clear_cursor()
      else
        check(frames == 0, "Stale preview after clearing " .. name)
      end
    end
  end
end

script.on_event(defines.events.on_tick, function(event)
  if event.tick == 1 then
    local player = assert(game.get_player(1))
    local surface = game.create_surface("er-layout", {seed = 427520})
    surface.generate_with_lab_tiles = true
    surface.request_to_generate_chunks({0, 0}, 1)
    surface.force_generate_chunk_requests()
    assert(player.teleport({1.5, 3.5}, surface))
    check_menu(player)
    check_start(player)
    check_tools(player, surface)
    check_mining(player, surface)
  elseif event.tick <= 48 then
    check_cursor(game.get_player(1), event.tick)
  elseif event.tick == 360 then
    check(not next(pending), "Missing translation result")
    check(not storage.edge.valid and storage.outside.amount == 100, "Live mining disagrees with the preview")
    local player = game.get_player(1)
    player.selected = storage.drill
    check_coverage(player, 1)
    storage.drill.destroy{raise_destroy = true}
    check(not storage.outline.valid, "Mining outline survived removal")
    log("[ER-LAYOUT] PASS " .. checks .. " checks, " .. game.get_player(1).locale)
    script.finish_test(true)
  end
end)
