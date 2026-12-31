-- Standalone level script. The installed mod owns all world events in the first
-- phase. Factorio cannot raise on_gui_click from a script. For button tests,
-- bind the same handlers to scenario-local storage and pass real GUI elements.
local base = "__engineering-revolution__.scripts."
local gui = require(base .. "gui")
local guide = require(base .. "milestones")
local defense = require(base .. "defense")
local mechanical = require(base .. "mechanical")
local endgame = require(base .. "endgame")
local store = require(base .. "util.storage")
local grid = require(base .. "util.grid")
local modules = {gui=gui, milestones=guide, defense=defense, mechanical=mechanical, endgame=endgame}
local bus = {storage=store, grid=grid, modules=modules}
for _, module in pairs(modules) do module.bind(bus) end
-- Motion adds a handbook page even before the first technology is researched.
-- Register its topic without starting the animation system in this scenario.
require(base .. "motion").bind(bus)

local player, clutch, shaft, column, radar, hub
local frame, primary, secondary, drawings, handbook, topic
local pending, passed = {}, 0

local function check(ok, description)
  if not ok then error("[ER-GUI] " .. description .. " at tick " .. game.tick) end
  passed = passed + 1
end

local function translate(caption)
  check(type(caption) == "table", "Expected a LocalisedString")
  pending[player.request_translation(caption)] = true
end

script.on_event(defines.events.on_string_translated, function(event)
  if not pending[event.id] then return end
  pending[event.id] = nil
  check(event.translated and event.result ~= "", "Translation failed for " .. serpent.line(event.localised_string))
end)

-- Locate by control identity or action id, independent of captions and order.
local function find(root, name, action)
  if not (root and root.valid) then return nil end
  if (name and root.name == name) or (action and root.tags.action_id == action) then return root end
  for _, child in ipairs(root.children) do
    local match = find(child, name, action)
    if match then return match end
  end
end

local function inspector()
  return player.gui.left.er_inspector_frame
end

local function action(id, owner)
  local button = find(inspector(), nil, id)
  check(button and button.enabled and button.tags.module_name == owner, "Missing or misrouted action " .. id)
  return button
end

local function click(element)
  check(element and element.valid and element.enabled and element.visible
    and element.player_index == player.index and not element.ignored_by_interaction,
    "Expected a visible, enabled player button")
  -- Native guide buttons use the combined flag in Factorio 2.1.28.
  local filter = element.mouse_button_filter
  check(filter.left or filter["left-and-right"], "Left click filtered out by " .. element.name)
  local event = {player_index=player.index, element=element, button=defines.mouse_button_type.left}
  guide.on_gui_click(event)
  gui.on_gui_click(event)
end

local function place(name, x, y, native)
  local entity = player.surface.create_entity{
    name=name, position={x, y}, force=player.force, raise_built=native == true
  }
  check(entity and entity.valid, "Could not place " .. name)
  if not native then
    -- These units belong to the level only. The mod never gets a build event.
    store.get().entities[entity.unit_number] = {
      name=name, entity=entity, surface_index=entity.surface_index, position=entity.position,
      direction=entity.direction, bounds=grid.register_entity(entity)
    }
    for _, module in pairs(modules) do
      if module.on_built then module.on_built(entity) end
    end
  end
  return entity
end

local function select_local(entity)
  player.selected = entity
  gui.on_selected_entity_changed{player_index=player.index}
end

-- Use the actual cursor path. A stamp over an existing entity must update
-- both controls immediately, before a periodic GUI refresh can mask a miss.
local pasted
script.on_event(defines.events.on_blueprint_settings_pasted, function(event)
  if event.entity == clutch then
    pasted = event.player_index == player.index and event.tags and event.tags["er-controls"]
  end
end)

local function stamp_clutch()
  local before = serpent.line(primary.action_text.caption)
  local before_mode = serpent.line(secondary.action_text.caption)
  local bp = player.cursor_stack
  bp.set_stack{name="blueprint", count=1}
  local mapping = bp.create_blueprint{surface=player.surface, force=player.force, area=clutch.selection_box}
  check(mapping[1] == clutch, "Wrong cursor blueprint source")
  bp.set_blueprint_entity_tag(1, "er-controls", {name=clutch.name, enabled=false, mode="alarm"})
  player.build_from_cursor{position=clutch.position}
  check(pasted and pasted.enabled == false and pasted.mode == "alarm",
    "Cursor stamp did not deliver the player's control tags")
  check(frame == inspector() and primary.valid and secondary.valid
    and before ~= serpent.line(primary.action_text.caption)
    and before_mode ~= serpent.line(secondary.action_text.caption),
    "Blueprint stamp did not refresh both live controls in place")
  player.clear_cursor()
  log("[ER-GUI] Player cursor stamp refreshed both clutch controls in place")
end

local function native_start()
  player = assert(game.get_player(1), "Use --test-scenario")
  local surface = player.surface
  surface.request_to_generate_chunks({0, 0}, 1)
  surface.force_generate_chunk_requests()
  clutch = place("er-clutch", 2.5, 2.5, true)
  shaft = place("er-shaft", 4.5, -3.5, true)
  column = place("er-distillation-stage", -3.5, 2.5, true)
  radar = place("radar", 4.5, 5.5, true)
  player.selected = clutch
  frame = inspector()
  check(frame and frame.tags.unit_number == clutch.unit_number, "Selection did not open inspector")
  primary = action("toggle_clutch", "defense")
  secondary = action("interlock", "defense")
  translate(secondary.action_text.caption)
  check(secondary.action_text.ignored_by_interaction and not secondary.action_text.style.single_line,
    "Action text must wrap without intercepting input")
  drawings = {}
  for _, obj in pairs(rendering.get_all_objects("engineering-revolution")) do
    if obj.players and #obj.players == 1 and obj.players[1] == player then
      drawings[#drawings+1] = obj
    end
  end
  check(#drawings > 0, "Missing private selection overlay")
  player.selected = radar
  player.selected = shaft
  player.selected = nil
  stamp_clutch()

  local launcher = player.gui.top.er_guide_button
  click(launcher)
  handbook = player.gui.screen.er_guide_window
  check(handbook and launcher.toggled and player.opened == handbook, "Handbook did not open")
  click(find(handbook, "er_guide_link_branches"))
  topic = find(find(handbook, "er_guide_body"), "er_guide_link_defense")
  check(topic and handbook.tags.page == "branches", "Missing registered handbook topic")
  translate(topic.tooltip)
end

local function native_refresh()
  check(frame.valid and inspector() == frame and primary.valid and secondary.valid,
    "Refresh, handbook or pointer travel replaced pinned controls")
  check(primary == action("toggle_clutch", "defense") and secondary == action("interlock", "defense"),
    "Action identities changed")
  check(topic.valid and handbook.valid, "Idle handbook refresh replaced navigation")
  click(topic)
  check(handbook.tags.page == "defense" and player.opened == handbook, "Topic navigation failed")
  player.opened = nil
  check(not handbook.valid and not player.gui.top.er_guide_button.toggled, "Native close left handbook open")
  player.opened = column
  check(inspector().tags.unit_number == column.unit_number and not primary.valid,
    "Opening a different entity kept the previous action target")
  action("cycle_reflux_bias", "chemistry")
  for _, obj in ipairs(drawings) do check(not obj.valid, "Stale overlay after target change") end
  player.opened = nil
  column.destroy{raise_destroy=true}
  check(not inspector(), "Raised destruction left an inspector")
  player.selected = radar
  action("watch", "defense")
  radar.destroy()
end

local function local_actions()
  check(not inspector(), "Cross-surface pin survived")
  clutch = place("er-clutch", 2.5, 2.5)
  shaft = place("er-shaft", -2.5, 2.5)
  hub = place("er-joint-trial-hub", 3.5, -3.5)
  mechanical.update(game.tick, 15)
  select_local(clutch)
  frame = inspector()
  primary = action("toggle_clutch", "defense")
  secondary = action("interlock", "defense")
  local node = store.get().mechanical.nodes[clutch.unit_number]
  local engaged, mode = node.manual_engaged, node.interlock
  select_local(nil)
  click(primary)
  check(node.manual_engaged ~= engaged and node.interlock == mode, "Clutch did not switch independently")
  click(secondary)
  check(node.interlock ~= mode and node.manual_engaged ~= engaged, "Interlock did not switch independently")
  select_local(clutch)
  local pin = find(frame, "er_inspector_pin")
  click(pin)
  gui.update()
  check(pin.valid and not pin.toggled, "Refresh undid an explicit unpin")
  click(pin)
  select_local(nil)
  click(find(frame, "er_inspector_pick"))
  select_local(shaft)
end

local function local_switch()
  frame = inspector()
  local pin = find(frame, "er_inspector_pin")
  check(pin.toggled and frame.tags.unit_number == shaft.unit_number and not primary.valid,
    "Explicit pick did not pin the passive shaft")
  click(pin)
  check(not pin.toggled, "Cannot unpin")
  select_local(nil)
  click(pin)
  check(pin.toggled, "Cannot pin after leaving a passive machine")
  click(find(frame, "er_inspector_close"))
  select_local(shaft)
  gui.update()
  check(not inspector() and #store.get().ui.players[player.index].overlays == 0,
    "Dismissed device or its overlays reopened")

  -- A pointer over the panel no longer selects the previous machine.
  select_local(nil)
  player.opened = hub
  check(player.opened == hub and inspector(), "Could not open the trial hub")
  frame = inspector()
  local start = action("start_trial_1", "endgame")
  click(start)
  local abort = action("abort_trial", "endgame")
  check(not start.valid and frame == inspector(), "Start was reused as Abort or the frame was rebuilt")
  gui.on_gui_click{player_index=player.index, element=start}
  check(abort.valid and store.get().endgame.hubs[hub.unit_number].status == "running",
    "Stale Start click aborted the trial")
  click(abort)
  check(not abort.valid and frame == inspector(), "Abort did not restore the trial choices")
  action("start_trial_1", "endgame")
  click(find(frame, "er_inspector_close"))
  gui.update()
  check(player.opened == hub, "Trial hub closed before dismissal could be checked")
  check(not inspector(), "Open native GUI undid inspector dismissal")
end

script.on_init(function()
  store.init()
  for _, module in ipairs{defense, mechanical, endgame, gui} do
    if module.on_init then module.on_init() end
  end
end)
script.on_event(defines.events.on_gui_closed, guide.on_gui_closed)
script.on_event(defines.events.on_gui_opened, function(event)
  if hub and event.entity == hub then gui.on_gui_opened(event) end
end)

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  if tick == 1 then
    native_start()
  elseif tick == 132 then -- allow two one-second updates
    native_refresh()
    log("[ER-GUI] Native refresh, targeting and handbook passed")
  elseif tick == 136 then -- after deferred destruction, before the next update
    check(not inspector(), "Silent destruction left a pinned radar")
    -- Verify mining-drill hover (panel.lua effective_speed_multiplier must never read crafting_speed on drills!)
    local ore_tile = game.surfaces[1].create_entity{name="iron-ore", position={12.5, 4.5}, amount=5000}
    local drill = game.surfaces[1].create_entity{name="er-mechanical-drill", position={12.5, 4.5}, force="player", raise_built=true}
    check(drill and drill.valid, "Cannot spawn er-mechanical-drill for inspector check")
    player.selected = drill
    check(inspector() and inspector().tags.unit_number == drill.unit_number, "Cannot inspect er-mechanical-drill")
    drill.destroy{raise_destroy=true}
    if ore_tile and ore_tile.valid then ore_tile.destroy() end
    player.selected = clutch
    check(inspector() and inspector().tags.unit_number == clutch.unit_number, "Cannot reacquire clutch")
    local next_surface = game.create_surface("er-gui-test", {default_enable_all_autoplace_controls=false})
    next_surface.request_to_generate_chunks({0, 0}, 1)
    next_surface.force_generate_chunk_requests()
    check(player.teleport({0, 0}, next_surface), "Cannot change surface")
  elseif tick == 140 then
    local_actions()
  elseif tick > 140 and tick < 210 then
    gui.on_tick(tick)
    if tick % 60 == 0 then gui.update() end
  elseif tick == 210 then
    local_switch()
    check(not next(pending), "Missing translation results")
    log("[ER-GUI] PASS (" .. passed .. " checks, " .. player.locale .. ")")
    script.finish_test(true)
  end
end)
