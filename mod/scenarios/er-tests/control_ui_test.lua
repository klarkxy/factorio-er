-- Native inspection, optional detailed diagnostics, cursor overlays and zero-code controls.
-- Runs both standalone (`-TestArg control_ui`) and inside the full 3-preset integration suite.
-- Dedicated southern arena: x in [-76, 76], y in [96, 156] (zero overlap with Suites 1..6,
-- PR-1a [160..360], PR-1b [88..146], or PR-1g [-112..112, -148..-52]).

local controls = require("__engineering-revolution__/scripts/util/controls")

local M = {}

local N = defines.direction.north
local E = defines.direction.east
local S = defines.direction.south
local W = defines.direction.west

local WIRE_RED       = defines.wire_connector_id.circuit_red
local WIRE_GREEN     = defines.wire_connector_id.circuit_green
local COMB_IN_RED    = defines.wire_connector_id.combinator_input_red
local COMB_IN_GREEN  = defines.wire_connector_id.combinator_input_green
local COMB_OUT_RED   = defines.wire_connector_id.combinator_output_red
local COMB_OUT_GREEN = defines.wire_connector_id.combinator_output_green

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  return assert(surface.create_entity(spec), "Failed to place " .. tostring(spec.name))
end

local function wire(a, cid_a, b, cid_b)
  local ca = a.get_wire_connector(cid_a, true)
  local cb = b.get_wire_connector(cid_b, true)
  assert(ca and cb, "Missing wire connector")
  ca.connect_to(cb, false)
end

local function set_const_signals(comb, slots)
  local cb = comb.get_or_create_control_behavior()
  cb.enabled = true
  local sec = cb.sections[1] or cb.add_section()
  for i = 1, (sec.filters_count or 0) do sec.clear_slot(i) end
  for idx, entry in ipairs(slots or {}) do
    sec.set_slot(idx, {
      value = { type = entry.type or "virtual", name = entry.name, quality = "normal" },
      min = entry.count
    })
  end
end

local function read_pole_signal(pole, sig_name, connector)
  local sigs = pole.get_signals(connector or WIRE_RED)
  for _, e in ipairs(sigs or {}) do
    if e.signal and e.signal.name == sig_name then
      return e.count or 0
    end
  end
  return 0
end

local function collect_gui_strings(el, out)
  out = out or {}
  if not (el and el.valid) then return out end
  if el.caption ~= nil then
    out[#out + 1] = serpent.line(el.caption)
  end
  for _, child in ipairs(el.children) do
    collect_gui_strings(child, out)
  end
  return out
end

local function find_gui(el, target_name)
  if not (el and el.valid) then return nil end
  if el.name == target_name then return el end
  for _, child in ipairs(el.children) do
    local found = find_gui(child, target_name)
    if found then return found end
  end
  return nil
end

local function sync_all()
  remote.call("engineering_revolution", "force_sync")
  remote.call("engineering_revolution", "sync_control_elements")
end

-- ============================================================================
-- Setup Arena & All Test Rigs (Tick 1)
-- ============================================================================

function M.setup(surface, assert_true)
  surface.request_to_generate_chunks({ 0, 126 }, 5)
  surface.force_generate_chunk_requests()

  local tiles = {}
  for x = -78, 78 do
    for y = 94, 158 do
      local tname = (y >= 96 and y <= 99 and x >= -74 and x <= -56) and "water" or "grass-1"
      tiles[#tiles + 1] = { name = tname, position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  for _, e in ipairs(surface.find_entities({ { -78, 94 }, { 78, 158 } })) do
    if e.type ~= "character" then e.destroy() end
  end

  local rigs = {}
  storage.er_control_ui_rigs = rigs

  -- Vanilla objects must never acquire engineering rows or lose their tooltip.
  local ore = surface.create_entity{ name = "iron-ore", position = { -70.5, 108.5 }, amount = 2500 }
  local chest = place(surface, { name = "steel-chest", position = { -68.5, 108.5 } })
  rigs.vanilla = { ore = ore, chest = chest }

  -- --------------------------------------------------------------------------
  -- Diagnostic State Rigs (6 canonical states + no-recipe deduplication)
  -- --------------------------------------------------------------------------
  -- 1) Power Cut (disconnected 0 RPM assembler with recipe & ingredients)
  local st_cut = place(surface, { name = "er-mechanical-assembler", position = { -58.5, 110.5 }, direction = N })
  st_cut.set_recipe("iron-gear-wheel")
  st_cut.insert({ name = "iron-plate", count = 50 })

  -- 2) Overload Slowdown (1 Small Windmill [90 RPM, 15 N*m] -> 3 active assemblers [45 N*m -> 30 RPM = 0.50x, alpha=0.333])
  local st_wm = place(surface, { name = "er-windmill", position = { -50.5, 110.5 }, direction = N })
  local st_ov1 = place(surface, { name = "er-mechanical-assembler", position = { -47.5, 110.5 }, direction = N })
  local st_ov2 = place(surface, { name = "er-mechanical-assembler", position = { -44.5, 110.5 }, direction = N })
  local st_ov3 = place(surface, { name = "er-mechanical-assembler", position = { -41.5, 110.5 }, direction = N })
  for _, a in ipairs({ st_ov1, st_ov2, st_ov3 }) do
    a.set_recipe("iron-gear-wheel")
    a.insert({ name = "iron-plate", count = 200 })
  end

  -- 3, 4, 6 + No-Recipe: Shoreline Waterwheel (-65.5, 101.5) [60 RPM, 60 N*m] driving:
  --   running_asm (-62.5, 101.5), missing_asm (-59.5, 101.5), full_asm (-56.5, 101.5), norec_asm (-53.5, 101.5)
  local st_ww = place(surface, { name = "er-waterwheel", position = { -65.5, 101.5 }, direction = N })
  local st_run = place(surface, { name = "er-mechanical-assembler", position = { -62.5, 101.5 }, direction = N })
  st_run.set_recipe("iron-gear-wheel")
  st_run.insert({ name = "iron-plate", count = 200 })

  local st_miss = place(surface, { name = "er-mechanical-assembler", position = { -59.5, 101.5 }, direction = N })
  st_miss.set_recipe("iron-gear-wheel") -- 0 plates -> Missing ingredients!

  local st_full = place(surface, { name = "er-mechanical-assembler", position = { -56.5, 101.5 }, direction = N })
  st_full.set_recipe("iron-gear-wheel")
  st_full.insert({ name = "iron-plate", count = 100 })
  st_full.get_inventory(defines.inventory.crafter_output).insert({ name = "iron-gear-wheel", count = 1000 })
  st_full.crafting_progress = 0.99

  local st_norec = place(surface, { name = "er-mechanical-assembler", position = { -53.5, 101.5 }, direction = N })

  -- 5) Temp Below Tier: Basic Smelter at 120C < 350C
  local st_cold = place(surface, { name = "er-basic-smelter", position = { -35.0, 110.0 } })
  st_cold.insert({ name = "iron-ore", count = 50 })
  st_cold.temperature = 120

  rigs.diag = {
    cut = st_cut, overload = st_ov1, running = st_run,
    missing = st_miss, full = st_full, norec = st_norec, cold = st_cold, ww = st_ww
  }

  -- --------------------------------------------------------------------------
  -- Section C: All 10 ONI-Style Control & Instrumentation Rigs
  -- --------------------------------------------------------------------------
  -- Power hub for laser emitter & electric fan
  local eei = surface.create_entity{ name = "electric-energy-interface", position = { -20, 125 }, force = "player" }
  eei.electric_buffer_size = 1e9
  eei.power_production = 5e7 / 60
  eei.energy = 1e9
  place(surface, { name = "substation", position = { -20, 122 } })

  -- C1: er-sensor-bridge rigs:
  -- (a) Mech sensor facing NORTH onto overloaded st_ov2 (-44.5, 110.5 -> sensor at -44.5, 112.5)
  local sb_mech = place(surface, { name = "er-sensor-bridge", position = { -44.5, 112.5 }, direction = N })
  local sb_mech_pole = place(surface, { name = "small-electric-pole", position = { -44.5, 114.5 } })
  wire(sb_mech, WIRE_RED, sb_mech_pole, WIRE_RED)

  -- (b) Thermal + Airflow sensor facing NORTH onto heated Firebox (-26.0, 120.0) blown by Electric Fan (-26.0, 116.0 facing SOUTH)
  local sb_fan = place(surface, { name = "er-electric-fan", position = { -26.0, 116.0 }, direction = S })
  local sb_fire = place(surface, { name = "er-firebox", position = { -26.0, 120.0 } })
  sb_fire.insert({ name = "coal", count = 40 })
  sb_fire.temperature = 415
  local sb_therm = place(surface, { name = "er-sensor-bridge", position = { -25.5, 121.5 }, direction = N })
  local sb_therm_pole = place(surface, { name = "small-electric-pole", position = { -25.5, 123.5 } })
  wire(sb_therm, WIRE_RED, sb_therm_pole, WIRE_RED)

  -- (c) Optical sensor facing NORTH onto Optical Absorber (-14.0, 120.0) hit by Laser Emitter (-18.5, 120.5 facing EAST)
  local sb_laser = place(surface, { name = "er-laser-emitter", position = { -18.5, 120.5 }, direction = E })
  local sb_abs = place(surface, { name = "er-optical-absorber", position = { -14.0, 120.0 } })
  local sb_opt = place(surface, { name = "er-sensor-bridge", position = { -13.5, 121.5 }, direction = N })
  local sb_opt_pole = place(surface, { name = "small-electric-pole", position = { -13.5, 123.5 } })
  wire(sb_opt, WIRE_RED, sb_opt_pole, WIRE_RED)

  -- C2: er-analog-gauge (Adjacent machine mode + Remote Control-Room Wire mode)
  local g_pipe = place(surface, { name = "er-heat-pipe", position = { -6.5, 120.5 } })
  g_pipe.temperature = 15
  local g_adj = place(surface, { name = "er-analog-gauge", position = { -6.5, 121.5 }, direction = N })
  remote.call("engineering_revolution", "set_control_element_config", g_adj.unit_number, {
    channel = "temp", min_val = 15, max_val = 850
  })

  local g_src = place(surface, { name = "constant-combinator", position = { -2.5, 123.5 } })
  local g_pole = place(surface, { name = "small-electric-pole", position = { -2.5, 121.5 } })
  wire(g_src, WIRE_RED, g_pole, WIRE_RED)
  local g_wire = place(surface, { name = "er-analog-gauge", position = { -2.5, 120.5 }, direction = S })
  remote.call("engineering_revolution", "set_control_element_config", g_wire.unit_number, {
    channel = "rpm", min_val = 0, max_val = 180
  })

  -- C3: er-signal-filter (duration_ticks = 20)
  local flt_in = place(surface, { name = "constant-combinator", position = { 4.5, 123.5 } })
  local flt = place(surface, { name = "er-signal-filter", position = { 4.5, 121.5 }, direction = N })
  local flt_out = place(surface, { name = "small-electric-pole", position = { 4.5, 119.5 } })
  wire(flt_in, WIRE_RED, flt, COMB_IN_RED)
  wire(flt, COMB_OUT_RED, flt_out, WIRE_RED)
  remote.call("engineering_revolution", "set_control_element_config", flt.unit_number, { duration_ticks = 20 })

  -- C4: er-signal-delay (Buffer hold duration_ticks = 25)
  local dly_in = place(surface, { name = "constant-combinator", position = { 8.5, 123.5 } })
  local dly = place(surface, { name = "er-signal-delay", position = { 8.5, 121.5 }, direction = N })
  local dly_out = place(surface, { name = "small-electric-pole", position = { 8.5, 119.5 } })
  wire(dly_in, WIRE_RED, dly, COMB_IN_RED)
  wire(dly, COMB_OUT_RED, dly_out, WIRE_RED)
  remote.call("engineering_revolution", "set_control_element_config", dly.unit_number, { mode = "buffer", duration_ticks = 25 })

  -- C5: er-signal-timer (on_ticks = 15, off_ticks = 15)
  local tmr_rst = place(surface, { name = "constant-combinator", position = { 12.5, 123.5 } })
  local tmr = place(surface, { name = "er-signal-timer", position = { 12.5, 121.5 }, direction = N })
  local tmr_out = place(surface, { name = "small-electric-pole", position = { 12.5, 119.5 } })
  wire(tmr_rst, WIRE_RED, tmr, WIRE_RED)
  wire(tmr, WIRE_RED, tmr_out, WIRE_RED)
  remote.call("engineering_revolution", "set_control_element_config", tmr.unit_number, { on_ticks = 15, off_ticks = 15 })

  -- C6: er-pulse-counter (modulo_n = 3, pulse_ticks = 15)
  local cnt_in = place(surface, { name = "constant-combinator", position = { 16.5, 123.5 } })
  local cnt = place(surface, { name = "er-pulse-counter", position = { 16.5, 121.5 }, direction = N })
  local cnt_out = place(surface, { name = "small-electric-pole", position = { 16.5, 119.5 } })
  wire(cnt_in, WIRE_RED, cnt, COMB_IN_RED)
  wire(cnt, COMB_OUT_RED, cnt_out, WIRE_RED)
  remote.call("engineering_revolution", "set_control_element_config", cnt.unit_number, {
    mode = "counter", modulo_n = 3, pulse_ticks = 15
  })

  -- C7: er-memory-latch (SR latch, Reset dominates tie)
  local lat_in = place(surface, { name = "constant-combinator", position = { 20.5, 123.5 } })
  local lat = place(surface, { name = "er-memory-latch", position = { 20.5, 121.5 }, direction = N })
  local lat_out = place(surface, { name = "small-electric-pole", position = { 20.5, 119.5 } })
  wire(lat_in, WIRE_RED, lat, COMB_IN_RED)
  wire(lat, COMB_OUT_RED, lat_out, WIRE_RED)

  -- C8: er-hysteresis-switch ([300, 400], low_on)
  local hys_in = place(surface, { name = "constant-combinator", position = { 24.5, 123.5 } })
  local hys = place(surface, { name = "er-hysteresis-switch", position = { 24.5, 121.5 }, direction = N })
  local hys_out = place(surface, { name = "small-electric-pole", position = { 24.5, 119.5 } })
  wire(hys_in, WIRE_RED, hys, COMB_IN_RED)
  wire(hys, COMB_OUT_RED, hys_out, WIRE_RED)
  remote.call("engineering_revolution", "set_control_element_config", hys.unit_number, {
    polarity = "low_on", watch_signal = "signal-C", low = 300, high = 400
  })

  -- C9: er-signal-selector (1x2: Ch-A Red vs Ch-B Green + signal-S mux + priority_a failover)
  local sel_a = place(surface, { name = "constant-combinator", position = { 28.5, 124.5 } })
  local sel_b = place(surface, { name = "constant-combinator", position = { 30.5, 124.5 } })
  local sel = place(surface, { name = "er-signal-selector", position = { 29.5, 122.0 }, direction = N })
  local sel_out = place(surface, { name = "small-electric-pole", position = { 29.5, 119.5 } })
  wire(sel_a, WIRE_RED, sel, COMB_IN_RED)
  wire(sel_b, WIRE_GREEN, sel, COMB_IN_GREEN)
  wire(sel, COMB_OUT_RED, sel_out, WIRE_RED)
  set_const_signals(sel_a, { { name = "signal-R", count = 60 } })
  set_const_signals(sel_b, { { name = "signal-R", count = 120 } })

  -- C10: er-step-sequencer (2x2: stages = 3, stage_ticks = 35 + signal-H handshake)
  local seq_in = place(surface, { name = "constant-combinator", position = { 36.0, 124.5 } })
  local seq = place(surface, { name = "er-step-sequencer", position = { 36.0, 121.0 }, direction = N })
  local seq_out = place(surface, { name = "small-electric-pole", position = { 36.0, 118.5 } })
  wire(seq_in, WIRE_RED, seq, WIRE_RED)
  wire(seq, WIRE_RED, seq_out, WIRE_RED)
  remote.call("engineering_revolution", "set_control_element_config", seq.unit_number, {
    stages = 3, stage_ticks = 35, require_handshake = false
  })

  rigs.ctrl = {
    sb_mech = sb_mech, sb_mech_pole = sb_mech_pole,
    sb_fan = sb_fan, sb_fire = sb_fire, sb_therm = sb_therm, sb_therm_pole = sb_therm_pole,
    sb_laser = sb_laser, sb_abs = sb_abs, sb_opt = sb_opt, sb_opt_pole = sb_opt_pole,
    g_pipe = g_pipe, g_adj = g_adj, g_src = g_src, g_wire = g_wire,
    flt_in = flt_in, flt = flt, flt_out = flt_out,
    dly_in = dly_in, dly = dly, dly_out = dly_out,
    tmr_rst = tmr_rst, tmr = tmr, tmr_out = tmr_out,
    cnt_in = cnt_in, cnt = cnt, cnt_out = cnt_out,
    lat_in = lat_in, lat = lat, lat_out = lat_out,
    hys_in = hys_in, hys = hys, hys_out = hys_out,
    sel_a = sel_a, sel_b = sel_b, sel = sel, sel_out = sel_out,
    seq_in = seq_in, seq = seq, seq_out = seq_out
  }

  assert_true(true, "Control & UI verification arena initialized cleanly")
end

-- ============================================================================
-- Deterministic Timeline Steps (Ticks 45 .. 160)
-- ============================================================================

function M.step(tick, assert_true, tlog)
  local rigs = storage.er_control_ui_rigs
  if not rigs then return false end
  local c = rigs.ctrl

  -- Tick 30: Verify tooltip ownership, 6 diagnostic states, sensor-bridge & analog-gauge,
  -- and drive initial wave of ONI gate stimulus signals!
  if tick == 30 then
    sync_all()
    remote.call("engineering_revolution", "sync_optics")
    sync_all()

    local p = game.get_player(1)
    assert_true(p ~= nil and p.valid, "Control UI Test: player 1 present in headless scenario")

    -- (a) Native hover and optional panel are independent. Use the actual
    -- selection and setting events, including a sibling mod reusing our ID.
    local api = "engineering_revolution"
    local function ui() return remote.call(api, "get_player_ui_state", p.index) end
    local function mode(value)
      remote.call(api, "set_player_inspector_mode", p.index, value)
    end
    local function fields(entity)
      local result = {}
      for _, field in ipairs(entity.get_tooltip_fields()) do
        if type(field.name) == "table" and field.name[1] == "er-panel.native-field" then
          result[field.name[2][1]] = field
        end
      end
      return result
    end
    local old_mode = p.mod_settings["er-inspector-mode"].value
    local old_native = p.game_view_settings.show_entity_tooltip
    p.selected = nil
    remote.call(api, "focus_inspector", p.index, nil)
    mode("native")
    p.game_view_settings.show_entity_tooltip = true
    local running = rigs.diag.running
    local external = running.set_tooltip_field{name = "Third-party field", value = "Keep"}
    p.selected = running
    local rows, initial = fields(running), ui()
    assert_true(initial.show_entity_tooltip and initial.saved_native_tooltip == nil and not initial.tooltip_suppressed
        and not initial.active_unit and not p.gui.left.er_inspector_frame,
      "Native hover: no left panel, suppression or saved visibility")
    local rpm, torque = rows["er-drive.shaft-rpm"], rows["er-panel.torque-compact"]
    assert_true(rpm and rpm.value:find("RPM", 1, true) and torque and torque.value:find("N·m", 1, true),
      "Native hover: working machine exposes shaft speed and torque in the engine's tooltip")
    local reused = running.set_tooltip_field{id = rpm.id, name = "Replaced by another mod", value = "Still theirs"}
    p.selected = c.sb_therm
    assert_true(p.game_view_settings.show_entity_tooltip and not p.gui.left.er_inspector_frame
        and fields(c.sb_therm)["er-control.sig-env"] and not next(fields(running)),
      "Native hover: moving to an actionable sensor changes readings without opening or pinning")
    assert_true(running.get_tooltip_field(external).value == "Keep" and running.get_tooltip_field(reused).value == "Still theirs",
      "Native hover: leaving preserves third-party fields including a reused ID")
    running.clear_tooltip_field(external)
    running.clear_tooltip_field(reused)
    p.selected = c.sb_fire
    assert_true(fields(c.sb_fire)["er-drive.thermal-output"] and not next(fields(c.sb_therm)),
      "Native hover: the firebox provides live thermal output")
    p.selected = rigs.diag.cold
    local furnace = fields(rigs.diag.cold)["er-drive.temperature"]
    assert_true(furnace and type(furnace.value) == "table" and furnace.value[1] == "er-drive.min-temperature"
        and not next(fields(c.sb_fire)), "Native hover: temperature and heat requirement follow the actual furnace")
    p.selected = rigs.vanilla.ore
    assert_true(ui().show_entity_tooltip and not ui().native_unit and not next(fields(rigs.diag.cold)),
      "Native hover: ore restores no stale engineering rows")
    p.selected = rigs.vanilla.chest
    assert_true(ui().show_entity_tooltip and not next(fields(rigs.vanilla.chest)),
      "Native hover: vanilla chest remains unchanged")
    p.selected = running
    p.selected = nil
    assert_true(ui().show_entity_tooltip and not next(fields(running)) and ui().selection_overlay_count == 0,
      "Native hover: clearing selection removes readings and private drawings")
    p.selected = running
    mode("off")
    assert_true(ui().show_entity_tooltip and not next(fields(running)) and not p.gui.left.er_inspector_frame
        and not remote.call(api, "focus_inspector", p.index, running.unit_number),
      "Inspector off: remove our fields, block explicit focus and leave the native tooltip enabled")
    mode("hover")
    p.selected = nil
    remote.call(api, "focus_inspector", p.index, nil)
    p.selected = c.sb_therm
    assert_true(ui().pinned_unit == c.sb_therm.unit_number and ui().show_entity_tooltip,
      "Opt-in hover mode keeps the action panel and the native tooltip")
    p.selected = running
    assert_true(ui().show_entity_tooltip and ui().pinned_unit == c.sb_therm.unit_number
        and fields(running)["er-drive.shaft-rpm"] and not next(fields(c.sb_therm)),
      "Pinned A, hovering B: engineering rows follow B while controls stay on A")

    p.selected = nil
    mode("native")
    p.game_view_settings.show_entity_tooltip = false
    p.selected = running
    local hidden = ui()
    assert_true(hidden.show_entity_tooltip == false and hidden.saved_native_tooltip == nil
        and not hidden.active_unit and not next(fields(running)),
      "Disabled native tooltips stay disabled without injecting rows or a replacement panel")
    p.selected = rigs.vanilla.chest
    mode("off")
    assert_true(p.game_view_settings.show_entity_tooltip == false,
      "Toggling the inspector never enables a previously disabled tooltip")
    p.selected = nil
    p.game_view_settings.show_entity_tooltip = old_native
    mode(old_mode)

    -- Verify labeled header controls (NO cryptic icon-only sprite-buttons!) & < 100% health bar
    rigs.diag.running.health = rigs.diag.running.max_health * 0.60
    p.selected = nil
    p.selected = rigs.diag.running
    remote.call(api, "focus_inspector", p.index, rigs.diag.running.unit_number)
    local frame = p.gui.left.er_inspector_frame
    assert_true(frame ~= nil and frame.valid, "Explicit inspection opens er_inspector_frame")
    local btn_pin = find_gui(frame, "er_inspector_pin")
    local btn_pick = find_gui(frame, "er_inspector_pick")
    local btn_cfg = find_gui(frame, "er_inspector_configure")
    local btn_cls = find_gui(frame, "er_inspector_close")
    assert_true(btn_pin and btn_pin.type == "button"
      and btn_pick and btn_pick.type == "button"
      and btn_cfg and btn_cfg.type == "button"
      and btn_cls and btn_cls.type == "button",
      "6-Block Header (#004): [Pin], [Switch], [Configure], [Close] are clear labeled text buttons (zero cryptic sprite-buttons)")
    local hp_row = find_gui(frame, "health_row")
    assert_true(hp_row ~= nil and hp_row.visible == true, "6-Block Header: damaged entity (< 100% HP) displays live health bar")
    rigs.diag.running.health = rigs.diag.running.max_health

    -- Verify On-Demand Cursor Network Overlays when holding er-shaft vs empty cursor
    local prior_pos = { x = p.position.x, y = p.position.y }
    if not p.character and p.controller_type ~= defines.controllers.god then
      p.set_controller({ type = defines.controllers.god })
    end
    p.teleport({ -62.5, 104.5 })
    p.cursor_stack.set_stack({ name = "er-shaft", count = 5 })
    local uis_cur = remote.call("engineering_revolution", "get_player_ui_state", p.index)
    assert_true((uis_cur.cursor_overlay_count or 0) > 0,
      string.format("On-Demand Overlays: holding er-shaft highlights nearby mechanical network (count=%d)", uis_cur.cursor_overlay_count or 0))
    p.cursor_stack.clear()
    local uis_empty = remote.call("engineering_revolution", "get_player_ui_state", p.index)
    assert_true((uis_empty.cursor_overlay_count or 0) == 0,
      "On-Demand Overlays: clearing cursor immediately removes network highlights (0 default-zoom clutter)")
    p.teleport(prior_pos)

    -- (b) Verify ALL 6 Left-Panel Diagnostic States + No-Recipe Deduplication + Zero 1e-04 / -99.99%
    local cases = {
      { key = "cut",      ent = rigs.diag.cut,      diode = "utility/status_not_working", need_prod = true,  desc = "State 1 (Power Cut 0 RPM)" },
      { key = "overload", ent = rigs.diag.overload, diode = "utility/status_yellow",      need_prod = true,  desc = "State 2 (Overload Slowdown)" },
      { key = "missing",  ent = rigs.diag.missing,  diode = "utility/status_yellow",      need_prod = true,  desc = "State 3 (Missing Ingredients)" },
      { key = "full",     ent = rigs.diag.full,     diode = "utility/status_yellow",      need_prod = true,  desc = "State 4 (Output Full)" },
      { key = "cold",     ent = rigs.diag.cold,     diode = "utility/status_not_working", need_prod = true,  desc = "State 5 (Temp Below 350C Tier)" },
      { key = "running",  ent = rigs.diag.running,  diode = "utility/status_working",     need_prod = true,  desc = "State 6 (Normal Running)" },
      { key = "norec",    ent = rigs.diag.norec,    diode = "utility/status_yellow",      need_prod = false, desc = "No-Recipe Deduplication" }
    }

    for _, tc in ipairs(cases) do
      assert_true(remote.call("engineering_revolution", "focus_inspector", p.index, tc.ent.unit_number) == true,
        tc.desc .. ": focus_inspector succeeded")
      local f = p.gui.left.er_inspector_frame
      local lamp = f and find_gui(f, "lamp")
      local prod_blk = f and find_gui(f, "production_block")
      local rec_row = f and find_gui(f, "recipe_row")
      assert_true(lamp and lamp.sprite == tc.diode,
        string.format("%s: expected status diode %s, got %s", tc.desc, tc.diode, tostring(lamp and lamp.sprite)))
      if tc.need_prod then
        assert_true(prod_blk and prod_blk.visible == true, tc.desc .. ": Block 4 Production & Buffers summary visible")
      else
        assert_true(rec_row and rec_row.visible == false,
          "No-Recipe Deduplication (#004): Block 4 hides recipe_row so 'No recipe' is never duplicated")
      end

      local all_text = table.concat(collect_gui_strings(f), " | ")
      assert_true(not all_text:find("1e%-04") and not all_text:find("%-99%.99%%"),
        tc.desc .. " (#004): zero raw 1e-04 or -99.99% strings anywhere in left panel")
    end
    remote.call("engineering_revolution", "focus_inspector", p.index, nil)
    p.selected = nil

    -- (c1) Verify er-sensor-bridge live physics signals (R, T, C, A, W, S) on Red wires!
    local sig_r = read_pole_signal(c.sb_mech_pole, "signal-R")
    local sig_t = read_pole_signal(c.sb_mech_pole, "signal-T")
    local sig_s = read_pole_signal(c.sb_mech_pole, "signal-S")
    assert_true(sig_r == 30 and sig_t >= 14 and sig_s >= 60,
      string.format("Sensor Bridge (Mechanical): emits R=%d RPM, T=%d N*m, S=%d%% overload stress", sig_r, sig_t, sig_s))

    local sig_c = read_pole_signal(c.sb_therm_pole, "signal-C")
    local sig_a = read_pole_signal(c.sb_therm_pole, "signal-A")
    assert_true(sig_c >= 380 and sig_a >= 90,
      string.format("Sensor Bridge (Thermal+Airflow): emits C=%d °C, A=%d%% open airflow", sig_c, sig_a))

    local sig_w = read_pole_signal(c.sb_opt_pole, "signal-W")
    assert_true(sig_w >= 1350,
      string.format("Sensor Bridge (Optics): emits W=%d kW laser beam power", sig_w))

    -- (c2) Verify er-analog-gauge 16 needle-angle variations (Adjacent Machine + Remote Wire)
    assert_true(c.g_adj.graphics_variation == 1,
      "Analog Gauge (Adjacent 15°C): min-stop needle graphics_variation == 1")
    c.g_pipe.temperature = 432
    sync_all()
    assert_true(c.g_adj.graphics_variation >= 8 and c.g_adj.graphics_variation <= 9,
      string.format("Analog Gauge (Adjacent 432°C): mid-scale needle graphics_variation == %d", c.g_adj.graphics_variation))
    c.g_pipe.temperature = 850
    sync_all()
    assert_true(c.g_adj.graphics_variation == 16,
      "Analog Gauge (Adjacent 850°C): full-scale redline needle graphics_variation == 16")

    -- Remote control-room wire gauge: verify gv0 == 1 at 0 RPM, then drive 90 RPM (checked at tick 40) and 180 RPM (checked at tick 50)
    c.gv0 = c.g_wire.graphics_variation
    set_const_signals(c.g_src, { { name = "signal-R", count = 90 } })

    -- (c7, c8, c9) Drive Stimulus Phase 1 for Filter, Delay, Counter, Latch, Hysteresis, Selector!
    -- Filter: send short 10-tick glitch pulse (< 20t threshold)
    set_const_signals(c.flt_in, { { name = "signal-A", count = 1 } })
    -- Delay: send short 5-tick pulse
    set_const_signals(c.dly_in, { { name = "signal-A", count = 1 } })
    -- Counter: Rising edge #1
    set_const_signals(c.cnt_in, { { name = "signal-A", count = 1 } })
    -- Latch: Set pulse (signal-S = 1)
    set_const_signals(c.lat_in, { { name = "signal-S", count = 1 } })
    -- Hysteresis ([300, 400] low_on): start at 280 <= 300 -> must engage ON!
    set_const_signals(c.hys_in, { { name = "signal-C", count = 280 } })
    -- Sequencer: check initial Stage S1 (signal-1 == 1) BEFORE tick-30 advance!
    assert_true(read_pole_signal(c.seq_out, "signal-1") == 1, "Step Sequencer: starts on Stage S1 (signal-1 = 1)")
    -- Selector: signal-S == 0 -> routes Channel A (Red = 60)!
    sync_all()
    return false
  end

  if tick == 40 then
    sync_all()
    c.gv_mid = c.g_wire.graphics_variation
    set_const_signals(c.g_src, { { name = "signal-R", count = 180 } })
    -- Check Latch SET, Hysteresis ON at 280, Counter == 1, Selector Ch-A == 60, Delay ON
    assert_true(read_pole_signal(c.flt_out, "signal-green") == 0,
      "Signal Filter: rejects short 10-tick spike (< 20t sustain threshold)")
    assert_true(read_pole_signal(c.dly_out, "signal-green") == 1,
      "Signal Delay (Buffer): turns ON immediately on input pulse")
    assert_true(read_pole_signal(c.cnt_out, "signal-N") == 1,
      "Pulse Counter (Modulo 3): rising edge #1 increments count to 1")
    assert_true(read_pole_signal(c.lat_out, "signal-green") == 1,
      "Memory Latch: signal-S latches output Q = 1")
    assert_true(read_pole_signal(c.hys_out, "signal-green") == 1,
      "Hysteresis Switch: 280 <= 300 activates output ON")
    assert_true(read_pole_signal(c.sel_out, "signal-R") == 60,
      "Signal Selector: S=0 routes Channel A (Red = 60)")
    -- Timer (15t ON / 15t OFF): check ON/OFF transition
    c.tmr_saw_on = (c.tmr_saw_on or false) or (read_pole_signal(c.tmr_out, "signal-green") == 1)

    -- Drop Filter spike to 0 (proving glitch rejection!), drop Delay input to 0 (testing 25t hold!),
    -- drop Counter input to 0, clear Latch inputs (testing memory retention!), move Hysteresis to 350 (inside deadband!),
    -- switch Selector control signal-S = 1 (routes Channel B = 120!)
    set_const_signals(c.flt_in, {})
    set_const_signals(c.dly_in, {})
    set_const_signals(c.cnt_in, {})
    set_const_signals(c.lat_in, {})
    set_const_signals(c.hys_in, { { name = "signal-C", count = 350 } })
    set_const_signals(c.sel_a, { { name = "signal-R", count = 60 }, { name = "signal-S", count = 1 } })
    sync_all()
    return false
  end

  if tick == 50 then
    sync_all()
    local gv_max = c.g_wire.graphics_variation
    assert_true(c.gv0 == 1 and (c.gv_mid == 8 or c.gv_mid == 9) and gv_max == 16,
      string.format("Analog Gauge (Remote Control-Room Wire): needle variations sweep %d -> %d -> %d",
        c.gv0 or -1, c.gv_mid or -1, gv_max or -1))
    c.tmr_saw_on = (c.tmr_saw_on or false) or (read_pole_signal(c.tmr_out, "signal-green") == 1)
    c.tmr_saw_off = (c.tmr_saw_off or false) or (read_pole_signal(c.tmr_out, "signal-green") == 0)

    -- Delay must STILL be holding ON (10t elapsed < 25t buffer)!
    assert_true(read_pole_signal(c.dly_out, "signal-green") == 1,
      "Signal Delay (Buffer): holds output ON after input dropped to 0 (10t < 25t)")
    -- Latch must STILL retain Q = 1 with S=0, R=0!
    assert_true(read_pole_signal(c.lat_out, "signal-green") == 1,
      "Memory Latch: retains latched Q = 1 when both Set and Reset are 0")
    -- Hysteresis must STAY ON inside deadband [300, 400] at 350!
    assert_true(read_pole_signal(c.hys_out, "signal-green") == 1,
      "Hysteresis Switch: holds ON inside deadband at 350")
    -- Selector with S=1 must route Channel B (Green = 120)!
    assert_true(read_pole_signal(c.sel_out, "signal-R") == 120,
      "Signal Selector: S=1 switches cleanly to Channel B (Green = 120)")
    -- Sequencer (15t/stage): should have advanced past S1!
    assert_true(read_pole_signal(c.seq_out, "signal-2") == 1 or read_pole_signal(c.seq_out, "signal-3") == 1,
      "Step Sequencer: timed cam advances automatically from S1 -> S2/S3")

    -- Now start sustained Filter input (>= 20t), Counter rising edge #2, Latch SIMULTANEOUS TIE (S=1, R=1),
    -- Hysteresis cross high threshold (420 >= 400), Selector priority_a failover (drop Ch-A to empty)!
    set_const_signals(c.flt_in, { { name = "signal-A", count = 1 } })
    set_const_signals(c.cnt_in, { { name = "signal-A", count = 1 } })
    set_const_signals(c.lat_in, { { name = "signal-S", count = 1 }, { name = "signal-R", count = 1 } })
    set_const_signals(c.hys_in, { { name = "signal-C", count = 420 } })
    remote.call("engineering_revolution", "set_control_element_config", c.sel.unit_number, { mode = "priority_a" })
    set_const_signals(c.sel_a, {}) -- Ch-A dead -> must failover to Ch-B (120)!
    -- Enable Sequencer handshake gate (signal-H required, currently 0 -> must HOLD current stage!)
    remote.call("engineering_revolution", "set_control_element_config", c.seq.unit_number, {
      stages = 3, stage_ticks = 10, require_handshake = true
    })
    sync_all()
    c.seq_held_stage = (remote.call("engineering_revolution", "get_control_element_state", c.seq.unit_number) or {}).stage
    return false
  end

  if tick == 60 then
    sync_all()
    c.tmr_saw_on = (c.tmr_saw_on or false) or (read_pole_signal(c.tmr_out, "signal-green") == 1)
    c.tmr_saw_off = (c.tmr_saw_off or false) or (read_pole_signal(c.tmr_out, "signal-green") == 0)

    assert_true(read_pole_signal(c.cnt_out, "signal-N") == 2,
      "Pulse Counter (Modulo 3): rising edge #2 increments count to 2")
    assert_true(read_pole_signal(c.lat_out, "signal-green") == 0,
      "Memory Latch Safety Tie-Break: simultaneous Set=1 + Reset=1 strictly favors Reset (Q = 0)")
    assert_true(read_pole_signal(c.hys_out, "signal-green") == 0,
      "Hysteresis Switch: 420 >= 400 cuts output OFF")
    assert_true(read_pole_signal(c.sel_out, "signal-R") == 120,
      "Signal Selector (priority_a): automatically fails over to Channel B when Channel A drops")

    -- Drop Counter to 0 before edge #3, cool Hysteresis back into deadband (350 -> must STAY OFF!)
    set_const_signals(c.cnt_in, {})
    set_const_signals(c.hys_in, { { name = "signal-C", count = 350 } })
    sync_all()
    return false
  end

  if tick == 75 then
    sync_all()
    -- Filter held true from tick 50 -> 75 (25t >= 20t) -> MUST BE ON!
    assert_true(read_pole_signal(c.flt_out, "signal-green") == 1,
      "Signal Filter: passes output ON after input sustained >= 20 ticks")
    -- Delay buffer (dropped at tick 40, 35t > 25t) -> MUST HAVE EXPIRED TO OFF!
    assert_true(read_pole_signal(c.dly_out, "signal-green") == 0,
      "Signal Delay (Buffer): turns OFF cleanly once 25-tick hold window expires")
    -- Timer must have alternated both ON and OFF! Now assert external Reset (signal-R = 1) forces 0!
    assert_true(c.tmr_saw_on == true and c.tmr_saw_off == true,
      "Signal Timer: alternated periodic Green ON and Red OFF phases")
    set_const_signals(c.tmr_rst, { { name = "signal-R", count = 1 } })
    -- Hysteresis cooled from 420 -> 350 (inside deadband) -> MUST STAY OFF!
    assert_true(read_pole_signal(c.hys_out, "signal-green") == 0,
      "Hysteresis Switch: remains OFF when cooling back into deadband at 350")
    -- Sequencer with require_handshake=true and signal-H=0 -> MUST STILL HOLD same stage after 25t > 10t!
    local seq_st = remote.call("engineering_revolution", "get_control_element_state", c.seq.unit_number)
    assert_true(seq_st and seq_st.stage == c.seq_held_stage,
      string.format("Step Sequencer Handshake Hold: waits at stage S%d while signal-H == 0", seq_st and seq_st.stage or -1))

    -- Fire Counter rising edge #3 (reaches modulo 3 -> carry pulse + wrap!) AND assert signal-H = 1 on Sequencer!
    set_const_signals(c.cnt_in, { { name = "signal-A", count = 1 } })
    set_const_signals(c.seq_in, { { name = "signal-H", count = 1 } })
    sync_all()
    return false
  end

  if tick == 85 then
    sync_all()
    -- Timer held in external Reset -> 0!
    assert_true(read_pole_signal(c.tmr_out, "signal-green") == 0,
      "Signal Timer: external signal-R > 0 holds timer in Reset (output = 0)")
    -- Counter hit modulo 3 -> emits carry signal-green == 1 and wrapped internal count to 0!
    local cnt_st = remote.call("engineering_revolution", "get_control_element_state", c.cnt.unit_number)
    assert_true(read_pole_signal(c.cnt_out, "signal-green") == 1 and cnt_st and cnt_st.count == 0,
      "Pulse Counter (Modulo 3): rising edge #3 emits carry signal-green = 1 and auto-wraps count to 0")
    -- Sequencer received signal-H = 1 -> advanced to next stage!
    local expected_next = (c.seq_held_stage % 3) + 1
    local seq_st = remote.call("engineering_revolution", "get_control_element_state", c.seq.unit_number)
    assert_true(seq_st and seq_st.stage == expected_next and read_pole_signal(c.seq_out, "signal-" .. tostring(expected_next)) == 1,
      string.format("Step Sequencer Handshake Advance: signal-H = 1 advances cam S%d -> S%d", c.seq_held_stage, expected_next))

    -- (d) Blueprint `er-controls` serialization, overlay paste, ghost revival & copy_settings parity
    local p = game.get_player(1)
    local s = p.surface
    local inv = game.create_inventory(1)
    local bp = inv[1]
    bp.set_stack({ name = "blueprint", count = 1 })

    -- Configure hysteresis source to [180, 260] high_on & watch signal-R, then blueprint -> paste -> ghost revive -> copy_settings!
    remote.call("engineering_revolution", "set_control_element_config", c.hys.unit_number, {
      polarity = "high_on", watch_signal = "signal-R", low = 180, high = 260
    })
    local hmap = bp.create_blueprint({ surface = s, force = p.force, area = c.hys.selection_box })
    assert_true(hmap[1] == c.hys, "Control Blueprint: mapped er-hysteresis-switch")
    bp.set_blueprint_entity_tag(1, "er-controls", {
      name = "er-hysteresis-switch", polarity = "high_on", watch_signal = "signal-R", low = 180, high = 260
    })

    local hys_dst = place(s, { name = "er-hysteresis-switch", position = { 44.5, 121.5 }, direction = N })
    bp.build_blueprint({ surface = s, force = p.force, position = hys_dst.position, by_player = p })
    local dst_st = remote.call("engineering_revolution", "get_control_element_state", hys_dst.unit_number)
    assert_true(dst_st and dst_st.polarity == "high_on" and dst_st.watch_signal == "signal-R"
      and dst_st.low == 180 and dst_st.high == 260,
      "Control Blueprint Overlay: pasting blueprint over existing er-hysteresis-switch updates deadband & polarity")

    local hys_ghost = bp.build_blueprint({ surface = s, force = p.force, position = { 46.5, 121.5 }, by_player = p })[1]
    local _, hys_rev = hys_ghost.revive({ raise_revive = true })
    local rev_st = remote.call("engineering_revolution", "get_control_element_state", hys_rev.unit_number)
    assert_true(rev_st and rev_st.polarity == "high_on" and rev_st.low == 180 and rev_st.high == 260,
      "Control Blueprint Ghost Revival: revived er-hysteresis-switch preserves er-controls deadband")

    local hys_copy = place(s, { name = "er-hysteresis-switch", position = { 48.5, 121.5 }, direction = N })
    hys_copy.copy_settings(hys_rev, p)
    local copy_st = remote.call("engineering_revolution", "get_control_element_state", hys_copy.unit_number)
    assert_true(copy_st and copy_st.polarity == "high_on" and copy_st.low == 180 and copy_st.high == 260,
      "Control Settings Paste: Shift+Click copy_settings transfers er-hysteresis-switch configuration")

    -- Also verify Step Sequencer ghost revival (stages = 6, require_handshake = true)
    bp.create_blueprint({ surface = s, force = p.force, area = c.seq.selection_box })
    bp.set_blueprint_entity_tag(1, "er-controls", {
      name = "er-step-sequencer", stages = 6, stage_ticks = 60, require_handshake = true
    })
    local seq_ghost = bp.build_blueprint({ surface = s, force = p.force, position = { 53.0, 121.0 }, by_player = p })[1]
    local _, seq_rev = seq_ghost.revive({ raise_revive = true })
    local srev_st = remote.call("engineering_revolution", "get_control_element_state", seq_rev.unit_number)
    assert_true(srev_st and srev_st.stages == 6 and srev_st.stage_ticks == 60 and srev_st.require_handshake == true,
      "Control Blueprint Ghost Revival: revived er-step-sequencer preserves 6-stage handshake config")

    for _, ent in ipairs({ hys_dst, hys_rev, hys_copy, seq_rev }) do
      if ent and ent.valid then ent.destroy({ raise_destroy = true }) end
    end
    inv.destroy()

    tlog("Issue #30 Control & Unified Left-Panel Diagnostic Suite PASSED")
    return true
  end

  return false
end

return M
