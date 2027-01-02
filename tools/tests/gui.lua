-- Standalone level script. The installed mod owns all world events in the first
-- phase. Factorio cannot raise on_gui_click from a script. For button tests,
-- bind the same handlers to scenario-local storage and pass real GUI elements.
local base = "__engineering-revolution__.scripts."
local gui = require(base .. "gui")
local tooltip = require(base .. "ui.inspector_tooltip")
local API = "engineering_revolution"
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

local player, clutch, shaft, column, radar, bay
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

local function mode(value)
  remote.call(API, "set_player_inspector_mode", player.index, value)
  check(player.mod_settings["er-inspector-mode"].value == value, "Inspector mode not applied")
end

local function inspect(entity)
  check(remote.call(API, "focus_inspector", player.index, entity.unit_number), "Explicit focus failed")
  check(inspector() and inspector().tags.unit_number == entity.unit_number, "Wrong inspector target")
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
  check(player.mod_settings["er-inspector-mode"].value == "native", "New games must default to native details")
  check(prototypes.custom_input["er-inspect-entity"] and prototypes.custom_input["er-open-passive"],
    "Missing inspector controls")
  player.selected = clutch
  local rows = clutch.get_tooltip_fields()
  check(not inspector() and player.game_view_settings.show_entity_tooltip and #rows > 0 and #rows <= 3,
    "Ordinary hover must add only compact native fields, even for a controllable clutch")
  translate(rows[1].name)
  player.opened = column
  check(player.opened == column and not inspector(), "Opening a machine created an unsolicited panel")
  player.opened = nil
  inspect(clutch)
  frame = inspector()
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
  check(frame == inspector() and frame.tags.unit_number == clutch.unit_number and primary.valid,
    "Opening a native window stole an explicit pin")
  mode("open")
  check(inspector().tags.unit_number == column.unit_number and not primary.valid,
    "Opening a different entity in open mode kept the previous action target")
  action("cycle_reflux_bias", "chemistry")
  for _, obj in ipairs(drawings) do check(not obj.valid, "Stale overlay after target change") end
  player.opened = nil
  column.destroy{raise_destroy=true}
  check(not inspector(), "Raised destruction left an inspector")
  mode("hover")
  player.selected = radar
  check(player.game_view_settings.show_entity_tooltip, "Optional hover panel suppressed native details")
  action("watch", "defense")
  radar.destroy()
end

-- Use two viewer records and one real LuaEntity. The test runner supplies
-- only one LuaPlayer; the ownership/cleanup path does not need a second client.
local function shared_rows()
  local ui, first, second = {}, {}, {}
  local samples, rpm = 0, "10 RPM"
  local function sample()
    samples = samples + 1
    return {domain="mechanical", metrics={{label={"er-drive.shaft-rpm"}, value=rpm}}}
  end
  tooltip.sync(ui, 1, first, shaft, sample)
  local id = shaft.get_tooltip_fields()[1].id
  tooltip.sync(ui, 2, second, shaft, sample)
  check(samples == 1 and #shaft.get_tooltip_fields() == 2, "Same-tick viewers duplicated a reading")
  tooltip.release(ui, 1, first)
  check(not first.native_unit and second.native_unit == shaft.unit_number and shaft.get_tooltip_field(id),
    "Leaving cleared the second viewer's readings")
  rpm = "30 RPM"
  tooltip.changed(ui, shaft.unit_number, sample)
  check(shaft.get_tooltip_field(id).value == rpm, "A live change did not update the field in place")
  shaft.clear_tooltip_field(id)
  local other = shaft.set_tooltip_field{name="Private row", value="Keep"}
  tooltip.changed(ui, shaft.unit_number, sample)
  check(shaft.get_tooltip_field(other).value == "Keep" and #shaft.get_tooltip_fields() == 3,
    "Updating readings overwrote a reused field ID")
  local rec_ids = ui.inspector_tooltips[shaft.unit_number].ids
  local slot1, slot2 = rec_ids[1], rec_ids[2]
  shaft.clear_tooltip_field(slot1)
  local other2 = shaft.set_tooltip_field{name="Private row 2", value="Takeover"}
  shaft.clear_tooltip_field(slot2)
  tooltip.changed(ui, shaft.unit_number, sample)
  check(shaft.get_tooltip_field(other).value == "Keep"
    and shaft.get_tooltip_field(other2).value == "Takeover"
    and #shaft.get_tooltip_fields() == 4
    and rec_ids[1] ~= rec_ids[2],
    "Replacing an earlier field while freeing a later ID aliased or dropped an engineering row")
  tooltip.release(ui, 2, second)
  check(not next(ui.inspector_tooltips) and #shaft.get_tooltip_fields() == 2
    and shaft.get_tooltip_field(other) and shaft.get_tooltip_field(other2),
    "Last viewer failed to remove exactly the engineering fields")
  shaft.clear_tooltip_field(other)
  shaft.clear_tooltip_field(other2)
end

local function manual_details()
  local event = {player_index=player.index, input_name="er-open-passive"}
  select_local(shaft)
  player.cursor_stack.set_stack{name="er-shaft",count=1}
  gui.on_custom_input(event)
  check(not inspector(), "A build click opened the panel")
  player.clear_cursor()
  select_local(clutch)
  gui.on_custom_input(event)
  check(not inspector(), "The linked input intercepted a native window")
  select_local(shaft)
  gui.on_custom_input(event)
  local ps = store.get().ui.players[player.index]
  check(inspector() and ps.pinned_unit == shaft.unit_number, "Passive shaft could not be inspected")
  select_local(clutch)
  check(inspector().tags.unit_number == shaft.unit_number and ps.native_unit == clutch.unit_number,
    "Moving to another machine stole a manual pin")
  event.input_name = "er-inspect-entity"
  event.in_gui = true
  gui.on_custom_input(event)
  check(ps.pinned_unit == shaft.unit_number, "Input over a window changed the pin")
  event.in_gui = false
  gui.on_custom_input(event)
  check(ps.pinned_unit == clutch.unit_number, "Explicit shortcut failed to change target")
  action("toggle_clutch", "defense")

  -- Rebuild the pinned controls while the pointer is over another machine.
  -- The player's display preference determines whether that machine gets rows.
  local visibility = player.game_view_settings.show_entity_tooltip
  local preference = player.mod_settings["er-inspector-mode"].value
  select_local(shaft)
  for _, show in ipairs({false, true}) do
    local previous = inspector()
    local previous_button = action("toggle_clutch", "defense")
    player.game_view_settings.show_entity_tooltip = show
    gui.on_configuration_changed()
    ps = store.get().ui.players[player.index]
    local rebuilt = inspector()
    check(not previous.valid and not previous_button.valid and rebuilt and rebuilt.valid,
      "Configuration change did not rebuild the inspector and its controls")
    check(player.game_view_settings.show_entity_tooltip == show
        and player.mod_settings["er-inspector-mode"].value == preference,
      "Configuration change altered personal display settings")
    check(ps.pinned_unit == clutch.unit_number and ps.active_unit == clutch.unit_number
        and rebuilt.tags.unit_number == clutch.unit_number and find(rebuilt, "er_inspector_pin").toggled,
      "Rebuilding the panel lost the pin or followed the pointer")
    check(ps.native_unit == (show and shaft.unit_number or nil)
        and (#shaft.get_tooltip_fields() > 0) == show and #clutch.get_tooltip_fields() == 0,
      "Rebuilt native readings must follow the selection and visibility preference")
    action("toggle_clutch", "defense")
  end
  player.game_view_settings.show_entity_tooltip = visibility
  select_local(clutch)
  gui.on_custom_input(event)
  check(not inspector() and player.game_view_settings.show_entity_tooltip == visibility,
    "Shortcut failed to dismiss details or changed the tooltip setting")
  select_local(nil)
  select_local(clutch)
  check(not inspector() and #ps.overlays > 0, "Closing details permanently hid port previews")
  gui.on_custom_input(event)
  player.opened = bay
  select_local(nil)
  gui.on_custom_input(event)
  check(not inspector() and player.opened == bay, "Shortcut on empty ground disturbed the open native machine")
  player.opened = nil
  select_local(clutch)
  local field_count = #clutch.get_tooltip_fields()
  gui.on_configuration_changed()
  check(not inspector() and not store.get().ui.players[player.index].pinned_unit
      and player.game_view_settings.show_entity_tooltip == visibility
      and #clutch.get_tooltip_fields() == field_count and field_count > 0,
    "Configuration change reopened dismissed details or duplicated native readings")
  select_local(nil)
  local old_force = shaft.force
  shaft.force = game.forces.enemy
  select_local(shaft)
  gui.on_custom_input(event)
  check(not inspector() and #shaft.get_tooltip_fields() == 0, "Inspected another force's machine")
  shaft.force = old_force
  select_local(nil)
  mode("off")
  select_local(shaft)
  gui.on_custom_input(event)
  check(not inspector() and #shaft.get_tooltip_fields() == 0, "Off mode accepted a shortcut or injected readings")
  select_local(nil)
end

local function local_actions()
  check(not inspector(), "Cross-surface pin survived")
  clutch = place("er-clutch", 2.5, 2.5)
  shaft = place("er-shaft", -2.5, 2.5)
  bay = place("er-rocket-assembly-bay", 3.5, -3.5)
  local pad = place("er-launch-pad", -9.5, -9.5)
  local pad_info = endgame.get_inspector_data(pad.unit_number, true)
  check(pad_info and pad_info.domain == "endgame" and pad_info.status_level == "error",
    "An isolated launch pad should report missing control")
  local first_launch = pad_info.metrics[#pad_info.metrics]
  check(first_launch.label[1] == "er-campaign.victory" and first_launch.value[1] == "gui.no",
    "Launch pad reported a first launch before takeoff")
  translate(first_launch.label)
  translate(first_launch.value)
  mechanical.update(game.tick, 15)
  shared_rows()
  manual_details()
  mode("hover")
  gui.on_runtime_mod_setting_changed{setting="er-inspector-mode", player_index=player.index}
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

  -- A queued click from the old clutch panel must not affect either device
  -- after the player opens the assembly bay.
  select_local(nil)
  player.opened = bay
  frame = inspector()
  check(player.opened == bay and frame and frame.tags.unit_number == bay.unit_number,
    "Could not inspect the rocket assembly bay")
  local node = store.get().mechanical.nodes[clutch.unit_number]
  local engaged = node.manual_engaged
  gui.on_gui_click{player_index=player.index, element=primary}
  check(node.manual_engaged == engaged and frame == inspector() and frame.tags.unit_number == bay.unit_number,
    "Stale clutch click changed the machine or moved the inspector")
  click(find(frame, "er_inspector_close"))
  gui.update()
  check(player.opened == bay, "Closing the inspector closed the assembly bay")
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
  if bay and event.entity == bay then gui.on_gui_opened(event) end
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
    mode("native")
    -- Verify both the native tooltip and the detailed drill panel.
    local ore_tile = game.surfaces[1].create_entity{name="iron-ore", position={12.5, 4.5}, amount=5000}
    local drill = game.surfaces[1].create_entity{name="er-mechanical-drill", position={12.5, 4.5}, force="player", raise_built=true}
    check(drill and drill.valid, "Cannot spawn er-mechanical-drill for inspector check")
    player.selected = drill
    check(not inspector() and #drill.get_tooltip_fields() > 0, "Drill hover did not stay native")
    inspect(drill)
    drill.destroy{raise_destroy=true}
    if ore_tile and ore_tile.valid then ore_tile.destroy() end
    player.selected = clutch
    inspect(clutch)
    local next_surface = game.create_surface("er-gui-test", {default_enable_all_autoplace_controls=false})
    next_surface.request_to_generate_chunks({0, 0}, 1)
    next_surface.force_generate_chunk_requests()
    check(player.teleport({0, 0}, next_surface), "Cannot change surface")
  elseif tick == 137 then -- the surface change event runs after the teleporting handler
    check(not inspector() and #clutch.get_tooltip_fields() == 0 and player.game_view_settings.show_entity_tooltip,
      "Surface change left a pin, stale fields or a hidden tooltip")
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
