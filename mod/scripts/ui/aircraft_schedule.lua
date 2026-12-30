-- Factorio: Megastructures — Unified Aircraft Schedule/Interrupt & Airport Station GUIs
-- Anchored via `player.gui.relative` to `car_gui` (`er-cargo-aircraft`) and
-- `constant_combinator_gui` (`er-airport`) so players configure aircraft schedules,
-- interrupts, cargo slot limits, and generic airport stops with the same mental model
-- as vanilla Trains and Maritime Ships.

local M = {}

local AIRCRAFT_GUI_NAME = "er_aircraft_schedule_frame"
local AIRPORT_GUI_NAME  = "er_airport_config_frame"

local CONDITION_TYPES = {
  "full",
  "empty",
  "not_empty",
  "item_count",
  "time",
  "inactivity",
  "fuel_item_count_all",
  "fuel_full",
  "circuit",
  "passenger_present",
  "passenger_not_present"
}

local CONDITION_TYPE_INDEX = {}
for i, t in ipairs(CONDITION_TYPES) do
  CONDITION_TYPE_INDEX[t] = i
end

local COMPARATORS = { "<", "<=", "=", ">=", ">", "!=" }
local COMPARATOR_INDEX = {
  ["<"]  = 1,
  ["<="] = 2, ["≤"] = 2,
  ["="]  = 3, ["=="] = 3,
  [">="] = 4, ["≥"] = 4,
  [">"]  = 5,
  ["!="] = 6, ["≠"] = 6
}

local function condition_type_items()
  local out = {}
  for i, t in ipairs(CONDITION_TYPES) do
    out[i] = { "er-transport-ui.cond-" .. t }
  end
  return out
end

local function normalize_comp_idx(comp)
  return COMPARATOR_INDEX[comp or ">="] or 4
end

local function destroy_if_valid(el)
  if el and el.valid then el.destroy() end
end

function M.remove_player_guis(player)
  if not (player and player.valid) then return end
  destroy_if_valid(player.gui.relative[AIRCRAFT_GUI_NAME])
  destroy_if_valid(player.gui.relative[AIRPORT_GUI_NAME])
end

local function add_condition_row(parent, cond, idx, scope_tags, is_fulfilled)
  local row = parent.add{
    type = "flow",
    direction = "horizontal"
  }
  row.style.vertical_align = "center"
  row.style.horizontal_spacing = 4

  if idx > 1 then
    local cmp = (cond.compare_type == "or") and "OR" or "AND"
    local cmp_btn = row.add{
      type = "button",
      caption = cmp,
      tags = {
        er_transport_action = "toggle_compare",
        unit = scope_tags.unit,
        scope = scope_tags.scope,
        rec_idx = scope_tags.rec_idx,
        int_idx = scope_tags.int_idx,
        tgt_idx = scope_tags.tgt_idx,
        cond_idx = idx
      }
    }
    cmp_btn.style.minimal_width = 42
    cmp_btn.style.height = 24
  end

  local ctype = cond.type or "full"
  if ctype == "time_passed" then ctype = "time" end
  if ctype == "circuit_condition" then ctype = "circuit" end

  local badge = row.add{
    type = "label",
    caption = is_fulfilled and "[color=#55dd66]●[/color]" or "[color=#99a0a8]○[/color]"
  }
  badge.tooltip = is_fulfilled and { "er-transport-ui.cond-met" } or { "er-transport-ui.cond-waiting" }

  local type_dd = row.add{
    type = "drop-down",
    items = condition_type_items(),
    selected_index = CONDITION_TYPE_INDEX[ctype] or 1,
    tags = {
      er_transport_action = "change_cond_type",
      unit = scope_tags.unit,
      scope = scope_tags.scope,
      rec_idx = scope_tags.rec_idx,
      int_idx = scope_tags.int_idx,
      tgt_idx = scope_tags.tgt_idx,
      cond_idx = idx
    }
  }
  type_dd.style.minimal_width = 122

  if ctype == "time" or ctype == "inactivity" then
    local secs = math.floor(((cond.ticks or 120) / 60) * 10 + 0.5) / 10
    local tf = row.add{
      type = "textfield",
      text = tostring(secs),
      numeric = true,
      allow_decimal = true,
      allow_negative = false,
      tags = {
        er_transport_action = "change_cond_seconds",
        unit = scope_tags.unit,
        scope = scope_tags.scope,
        rec_idx = scope_tags.rec_idx,
        int_idx = scope_tags.int_idx,
        tgt_idx = scope_tags.tgt_idx,
        cond_idx = idx
      }
    }
    tf.style.width = 52
    row.add{ type = "label", caption = "s" }
  elseif ctype == "item_count" or ctype == "fuel_item_count_all" or ctype == "circuit" then
    local cc = cond.condition or {}
    local elem_type = (ctype == "circuit") and "signal" or "item"
    local elem_val = nil
    if cc.first_signal and cc.first_signal.name then
      if elem_type == "item" then
        elem_val = cc.first_signal.name
      else
        elem_val = {
          type = cc.first_signal.type or "item",
          name = cc.first_signal.name
        }
      end
    end
    local choose = row.add{
      type = "choose-elem-button",
      elem_type = elem_type,
      item = (elem_type == "item") and elem_val or nil,
      signal = (elem_type == "signal") and elem_val or nil,
      tags = {
        er_transport_action = "change_cond_signal",
        elem_kind = elem_type,
        unit = scope_tags.unit,
        scope = scope_tags.scope,
        rec_idx = scope_tags.rec_idx,
        int_idx = scope_tags.int_idx,
        tgt_idx = scope_tags.tgt_idx,
        cond_idx = idx
      }
    }
    choose.style.size = 26

    local comp_dd = row.add{
      type = "drop-down",
      items = COMPARATORS,
      selected_index = normalize_comp_idx(cc.comparator),
      tags = {
        er_transport_action = "change_cond_comp",
        unit = scope_tags.unit,
        scope = scope_tags.scope,
        rec_idx = scope_tags.rec_idx,
        int_idx = scope_tags.int_idx,
        tgt_idx = scope_tags.tgt_idx,
        cond_idx = idx
      }
    }
    comp_dd.style.width = 54

    local c_tf = row.add{
      type = "textfield",
      text = tostring(cc.constant or 0),
      numeric = true,
      allow_decimal = false,
      allow_negative = (ctype == "circuit"),
      tags = {
        er_transport_action = "change_cond_const",
        unit = scope_tags.unit,
        scope = scope_tags.scope,
        rec_idx = scope_tags.rec_idx,
        int_idx = scope_tags.int_idx,
        tgt_idx = scope_tags.tgt_idx,
        cond_idx = idx
      }
    }
    c_tf.style.width = 56
  end

  local del_btn = row.add{
    type = "button",
    caption = "×",
    tooltip = { "er-transport-ui.remove-condition" },
    tags = {
      er_transport_action = "delete_condition",
      unit = scope_tags.unit,
      scope = scope_tags.scope,
      rec_idx = scope_tags.rec_idx,
      int_idx = scope_tags.int_idx,
      tgt_idx = scope_tags.tgt_idx,
      cond_idx = idx
    }
  }
  del_btn.style.width = 24
  del_btn.style.height = 24
end

function M.show_aircraft_gui(player, entity, api)
  if not (player and player.valid and entity and entity.valid) then return end
  destroy_if_valid(player.gui.relative[AIRCRAFT_GUI_NAME])

  local unit = entity.unit_number
  local ac = api.get_aircraft_record(unit)
  if not ac then return end
  local sched = ac.schedule
  local station_names = api.get_station_names(entity.surface_index, entity.force.name)

  local frame = player.gui.relative.add{
    type = "frame",
    name = AIRCRAFT_GUI_NAME,
    direction = "vertical",
    caption = { "er-transport-ui.aircraft-schedule-title" },
    anchor = {
      gui = defines.relative_gui_type.car_gui,
      position = defines.relative_gui_position.right,
      names = { "er-cargo-aircraft" }
    },
    tags = { unit = unit }
  }
  frame.style.minimal_width = 370
  frame.style.maximal_height = 680

  local inner = frame.add{
    type = "frame",
    style = "inside_shallow_frame_with_padding",
    direction = "vertical"
  }
  inner.style.vertically_stretchable = true

  -- Top bar: Automatic / Manual switch + Flight Status + Active Cargo Slots
  local top_row = inner.add{ type = "flow", direction = "horizontal" }
  top_row.style.vertical_align = "center"
  top_row.style.horizontal_spacing = 8

  top_row.add{
    type = "switch",
    switch_state = sched.paused and "right" or "left",
    left_label_caption = { "er-transport-ui.mode-automatic" },
    right_label_caption = { "er-transport-ui.mode-manual" },
    tags = { er_transport_action = "toggle_auto_mode", unit = unit }
  }

  local spacer = top_row.add{ type = "empty-widget" }
  spacer.style.horizontally_stretchable = true

  local status_lbl = top_row.add{
    type = "label",
    caption = api.format_aircraft_status(ac, true)
  }
  status_lbl.style.font = "default-semibold"

  -- Cargo slot limit control (mirrors cargo-wagon red bar via slot lock filter)
  local slot_row = inner.add{ type = "flow", direction = "horizontal" }
  slot_row.style.vertical_align = "center"
  slot_row.style.horizontal_spacing = 6
  slot_row.style.top_margin = 4
  slot_row.add{ type = "label", caption = { "er-transport-ui.active-cargo-slots" } }
  local active_slots, total_slots = api.get_aircraft_active_slots(entity)
  local slot_slider = slot_row.add{
    type = "slider",
    minimum_value = 0,
    maximum_value = total_slots,
    value = active_slots,
    value_step = 1,
    tags = { er_transport_action = "change_active_slots", unit = unit }
  }
  slot_slider.style.horizontally_stretchable = true
  slot_row.add{
    type = "label",
    caption = string.format("%d / %d", active_slots, total_slots)
  }

  inner.add{ type = "line", direction = "horizontal" }.style.top_margin = 6

  local scroll = inner.add{
    type = "scroll-pane",
    direction = "vertical"
  }
  scroll.style.maximal_height = 530
  scroll.style.horizontally_stretchable = true
  scroll.style.top_margin = 4

  -- ==========================================================================
  -- Section 1: Schedule Records
  -- ==========================================================================
  local sec_hdr = scroll.add{ type = "flow", direction = "horizontal" }
  sec_hdr.style.vertical_align = "center"
  local s_lbl = sec_hdr.add{ type = "label", caption = { "er-transport-ui.section-schedule" } }
  s_lbl.style.font = "heading-2"

  for r_idx, rec in ipairs(sched.records) do
    local is_cur = (sched.current == r_idx)
    local card = scroll.add{
      type = "frame",
      style = "bordered_frame",
      direction = "vertical"
    }
    card.style.horizontally_stretchable = true
    card.style.top_margin = 4

    local hdr = card.add{ type = "flow", direction = "horizontal" }
    hdr.style.vertical_align = "center"
    hdr.style.horizontal_spacing = 4

    local go_btn = hdr.add{
      type = "button",
      caption = is_cur and "▶" or "▷",
      tooltip = { "er-transport-ui.fly-to-station" },
      tags = { er_transport_action = "fly_to_record", unit = unit, rec_idx = r_idx, sched_rev = sched.tick_of_last_schedule_change or 0 }
    }
    go_btn.style.width = 28
    go_btn.style.height = 26

    local st_tf = hdr.add{
      type = "textfield",
      text = rec.station or "",
      tags = { er_transport_action = "rename_record_station", unit = unit, rec_idx = r_idx, sched_rev = sched.tick_of_last_schedule_change or 0 }
    }
    st_tf.style.minimal_width = 135
    st_tf.style.horizontally_stretchable = true

    if #station_names > 0 then
      local pick_items = { { "er-transport-ui.pick-airport" } }
      for i = 1, #station_names do
        pick_items[i + 1] = station_names[i]
      end
      local pick_dd = hdr.add{
        type = "drop-down",
        items = pick_items,
        selected_index = 1,
        tags = { er_transport_action = "pick_record_station", unit = unit, rec_idx = r_idx, sched_rev = sched.tick_of_last_schedule_change or 0 }
      }
      pick_dd.style.width = 92
    end

    if rec.temporary then
      local tmp = hdr.add{ type = "label", caption = { "er-transport-ui.badge-interrupt" } }
      tmp.style.font_color = { r = 1.0, g = 0.78, b = 0.30 }
    end

    local del_rec = hdr.add{
      type = "button",
      caption = "×",
      tooltip = { "er-transport-ui.remove-station" },
      tags = { er_transport_action = "delete_record", unit = unit, rec_idx = r_idx, sched_rev = sched.tick_of_last_schedule_change or 0 }
    }
    del_rec.style.width = 26
    del_rec.style.height = 26

    for c_idx, cond in ipairs(rec.wait_conditions or {}) do
      local met = is_cur and api.is_single_condition_met(ac, cond, game.tick) or false
      add_condition_row(card, cond, c_idx, {
        unit = unit,
        scope = "record",
        rec_idx = r_idx,
        sched_rev = sched.tick_of_last_schedule_change or 0
      }, met)
    end

    local add_c_row = card.add{ type = "flow", direction = "horizontal" }
    add_c_row.style.top_margin = 2
    local add_c_items = { { "er-transport-ui.add-wait-condition" } }
    local c_labels = condition_type_items()
    for i = 1, #c_labels do add_c_items[i + 1] = c_labels[i] end
    local add_c_dd = add_c_row.add{
      type = "drop-down",
      items = add_c_items,
      selected_index = 1,
      tags = {
        er_transport_action = "add_condition",
        unit = unit,
        scope = "record",
        rec_idx = r_idx,
        sched_rev = sched.tick_of_last_schedule_change or 0
      }
    }
    add_c_dd.style.horizontally_stretchable = true
  end

  -- Add station row
  local add_st_row = scroll.add{ type = "flow", direction = "horizontal" }
  add_st_row.style.top_margin = 6
  add_st_row.style.horizontal_spacing = 6
  local add_st_btn = add_st_row.add{
    type = "button",
    caption = { "er-transport-ui.add-station" },
    tags = { er_transport_action = "add_record", unit = unit }
  }
  add_st_btn.style.horizontally_stretchable = true

  -- ==========================================================================
  -- Section 2: Schedule Interrupts (matching Factorio 2.1 Train Interrupts)
  -- ==========================================================================
  scroll.add{ type = "line", direction = "horizontal" }.style.top_margin = 10
  local int_hdr = scroll.add{ type = "flow", direction = "horizontal" }
  int_hdr.style.vertical_align = "center"
  int_hdr.style.top_margin = 4
  local i_lbl = int_hdr.add{ type = "label", caption = { "er-transport-ui.section-interrupts" } }
  i_lbl.style.font = "heading-2"

  for i_idx, intr in ipairs(sched.interrupts or {}) do
    local icard = scroll.add{
      type = "frame",
      style = "bordered_frame",
      direction = "vertical"
    }
    icard.style.horizontally_stretchable = true
    icard.style.top_margin = 4

    local ih = icard.add{ type = "flow", direction = "horizontal" }
    ih.style.vertical_align = "center"
    ih.style.horizontal_spacing = 4

    local name_tf = ih.add{
      type = "textfield",
      text = intr.name or ("Interrupt " .. i_idx),
      tags = { er_transport_action = "rename_interrupt", unit = unit, int_idx = i_idx }
    }
    name_tf.style.horizontally_stretchable = true

    ih.add{
      type = "checkbox",
      state = intr.inside_interrupt == true,
      caption = { "er-transport-ui.inside-interrupt" },
      tooltip = { "er-transport-ui.inside-interrupt-tip" },
      tags = { er_transport_action = "toggle_inside_interrupt", unit = unit, int_idx = i_idx }
    }

    local del_i = ih.add{
      type = "button",
      caption = "×",
      tooltip = { "er-transport-ui.remove-interrupt" },
      tags = { er_transport_action = "delete_interrupt", unit = unit, int_idx = i_idx }
    }
    del_i.style.width = 26
    del_i.style.height = 26

    icard.add{ type = "label", caption = { "er-transport-ui.interrupt-triggers" } }.style.font = "default-semibold"
    for c_idx, cond in ipairs(intr.conditions or {}) do
      local met = api.is_single_condition_met(ac, cond, game.tick)
      add_condition_row(icard, cond, c_idx, {
        unit = unit,
        scope = "interrupt_cond",
        int_idx = i_idx
      }, met)
    end

    local add_ic_items = { { "er-transport-ui.add-trigger-condition" } }
    local c_labels = condition_type_items()
    for i = 1, #c_labels do add_ic_items[i + 1] = c_labels[i] end
    local add_ic_dd = icard.add{
      type = "drop-down",
      items = add_ic_items,
      selected_index = 1,
      tags = {
        er_transport_action = "add_condition",
        unit = unit,
        scope = "interrupt_cond",
        int_idx = i_idx
      }
    }
    add_ic_dd.style.horizontally_stretchable = true

    -- Target station(s) for this interrupt (read-only render: never mutate `intr.targets` on open!)
    icard.add{ type = "label", caption = { "er-transport-ui.interrupt-target" } }.style.font = "default-semibold"
    local tgt = (intr.targets and intr.targets[1]) or { station = "", wait_conditions = {} }
    local th = icard.add{ type = "flow", direction = "horizontal" }
    th.style.vertical_align = "center"
    th.style.horizontal_spacing = 4
    local tgt_tf = th.add{
      type = "textfield",
      text = tgt.station or "",
      tags = { er_transport_action = "rename_interrupt_target", unit = unit, int_idx = i_idx, tgt_idx = 1 }
    }
    tgt_tf.style.horizontally_stretchable = true
    if #station_names > 0 then
      local pick_items = { { "er-transport-ui.pick-airport" } }
      for i = 1, #station_names do pick_items[i + 1] = station_names[i] end
      local pick_dd = th.add{
        type = "drop-down",
        items = pick_items,
        selected_index = 1,
        tags = { er_transport_action = "pick_interrupt_target", unit = unit, int_idx = i_idx, tgt_idx = 1 }
      }
      pick_dd.style.width = 92
    end

    for wc_idx, wc in ipairs(tgt.wait_conditions or {}) do
      add_condition_row(icard, wc, wc_idx, {
        unit = unit,
        scope = "interrupt_target",
        int_idx = i_idx,
        tgt_idx = 1
      }, false)
    end

    local add_twc_items = { { "er-transport-ui.add-wait-condition" } }
    for i = 1, #c_labels do add_twc_items[i + 1] = c_labels[i] end
    local add_twc_dd = icard.add{
      type = "drop-down",
      items = add_twc_items,
      selected_index = 1,
      tags = {
        er_transport_action = "add_condition",
        unit = unit,
        scope = "interrupt_target",
        int_idx = i_idx,
        tgt_idx = 1
      }
    }
    add_twc_dd.style.horizontally_stretchable = true
  end

  local add_int_row = scroll.add{ type = "flow", direction = "horizontal" }
  add_int_row.style.top_margin = 6
  add_int_row.style.horizontal_spacing = 6
  local add_int_btn = add_int_row.add{
    type = "button",
    caption = { "er-transport-ui.add-interrupt" },
    tags = { er_transport_action = "add_interrupt", unit = unit, preset = "custom" }
  }
  add_int_btn.style.horizontally_stretchable = true

  local add_refuel_btn = add_int_row.add{
    type = "button",
    caption = { "er-transport-ui.add-refuel-interrupt" },
    tags = { er_transport_action = "add_interrupt", unit = unit, preset = "refuel" }
  }
  add_refuel_btn.style.horizontally_stretchable = true
end

-- ============================================================================
-- Generic Airport Station Configuration GUI (`er-airport`)
-- ============================================================================
function M.show_airport_gui(player, entity, api)
  if not (player and player.valid and entity and entity.valid) then return end
  destroy_if_valid(player.gui.relative[AIRPORT_GUI_NAME])

  local unit = entity.unit_number
  local ap = api.get_airport_record(unit)
  if not ap then return end

  local frame = player.gui.relative.add{
    type = "frame",
    name = AIRPORT_GUI_NAME,
    direction = "vertical",
    caption = { "er-transport-ui.airport-config-title" },
    anchor = {
      gui = defines.relative_gui_type.constant_combinator_gui,
      position = defines.relative_gui_position.right,
      names = { "er-airport" }
    },
    tags = { unit = unit }
  }
  frame.style.minimal_width = 330

  local inner_frame = frame.add{
    type = "frame",
    style = "inside_shallow_frame_with_padding",
    direction = "vertical"
  }
  local inner = inner_frame.add{
    type = "flow",
    direction = "vertical"
  }
  inner.style.vertical_spacing = 6

  -- Station Name
  local name_row = inner.add{ type = "flow", direction = "horizontal" }
  name_row.style.vertical_align = "center"
  name_row.style.horizontal_spacing = 6
  name_row.add{ type = "label", caption = { "er-transport-ui.airport-station-name" } }
  local name_tf = name_row.add{
    type = "textfield",
    text = ap.station_name or "",
    tags = { er_transport_action = "airport_rename", unit = unit }
  }
  name_tf.style.horizontally_stretchable = true

  -- Live status
  local open_ok, reason = api.is_airport_open(ap)
  local res_count = api.get_airport_reservation_count(ap)
  local eff_limit = api.get_airport_effective_limit(ap)
  local lim_str = tostring(eff_limit ~= nil and eff_limit or 1)
  local st_lbl = inner.add{
    type = "label",
    caption = {
      "er-transport-ui.airport-status-line",
      open_ok and { "er-transport-ui.airport-open" } or { "er-transport-ui.airport-closed", reason or "" },
      tostring(res_count),
      lim_str
    }
  }
  st_lbl.style.font = "default-semibold"

  inner.add{ type = "line", direction = "horizontal" }

  -- Manual & Circuit Enable/Disable
  inner.add{
    type = "checkbox",
    state = ap.enabled ~= false,
    caption = { "er-transport-ui.airport-enabled" },
    tags = { er_transport_action = "airport_toggle_enabled", unit = unit }
  }

  inner.add{
    type = "checkbox",
    state = ap.circuit_enable == true,
    caption = { "er-transport-ui.airport-circuit-enable" },
    tags = { er_transport_action = "airport_toggle_circuit_enable", unit = unit }
  }

  local cc = ap.circuit_condition or { first_signal = { type = "virtual", name = "signal-A" }, comparator = ">", constant = 0 }
  local cc_row = inner.add{ type = "flow", direction = "horizontal" }
  cc_row.style.vertical_align = "center"
  cc_row.style.horizontal_spacing = 6
  local sig_val = (cc.first_signal and cc.first_signal.name) and { type = cc.first_signal.type or "virtual", name = cc.first_signal.name } or nil
  local sig_btn = cc_row.add{
    type = "choose-elem-button",
    elem_type = "signal",
    signal = sig_val,
    tags = { er_transport_action = "airport_circuit_signal", unit = unit }
  }
  sig_btn.style.size = 28

  local comp_dd = cc_row.add{
    type = "drop-down",
    items = COMPARATORS,
    selected_index = normalize_comp_idx(cc.comparator),
    tags = { er_transport_action = "airport_circuit_comp", unit = unit }
  }
  comp_dd.style.width = 58

  local const_tf = cc_row.add{
    type = "textfield",
    text = tostring(cc.constant or 0),
    numeric = true,
    allow_negative = true,
    tags = { er_transport_action = "airport_circuit_const", unit = unit }
  }
  const_tf.style.width = 68

  inner.add{ type = "line", direction = "horizontal" }

  -- Aircraft Limit & Priority
  local lim_row = inner.add{ type = "flow", direction = "horizontal" }
  lim_row.style.vertical_align = "center"
  lim_row.style.horizontal_spacing = 6
  lim_row.add{
    type = "checkbox",
    state = ap.aircraft_limit ~= nil,
    caption = { "er-transport-ui.airport-set-limit" },
    tags = { er_transport_action = "airport_toggle_limit", unit = unit }
  }
  local lim_tf = lim_row.add{
    type = "textfield",
    text = tostring(ap.aircraft_limit or 1),
    numeric = true,
    allow_negative = false,
    enabled = ap.aircraft_limit ~= nil,
    tags = { er_transport_action = "airport_change_limit", unit = unit }
  }
  lim_tf.style.width = 56

  inner.add{
    type = "checkbox",
    state = ap.use_circuit_limit == true,
    caption = { "er-transport-ui.airport-circuit-limit" },
    tags = { er_transport_action = "airport_toggle_circuit_limit", unit = unit }
  }

  local prio_row = inner.add{ type = "flow", direction = "horizontal" }
  prio_row.style.vertical_align = "center"
  prio_row.style.horizontal_spacing = 6
  prio_row.add{ type = "label", caption = { "er-transport-ui.airport-priority" } }
  local prio_tf = prio_row.add{
    type = "textfield",
    text = tostring(ap.priority or 50),
    numeric = true,
    allow_negative = false,
    tags = { er_transport_action = "airport_change_priority", unit = unit }
  }
  prio_tf.style.width = 56

  inner.add{
    type = "checkbox",
    state = ap.output_signals ~= false,
    caption = { "er-transport-ui.airport-output-signals" },
    tags = { er_transport_action = "airport_toggle_output_signals", unit = unit }
  }
end

-- ============================================================================
-- Unified GUI Event Router
-- ============================================================================
local function resolve_cond_list(ac, tags)
  local sched = ac.schedule
  if tags.scope == "record" then
    local rec = sched.records[tags.rec_idx]
    if not rec then return nil end
    rec.wait_conditions = rec.wait_conditions or {}
    return rec.wait_conditions
  elseif tags.scope == "interrupt_cond" then
    local intr = sched.interrupts and sched.interrupts[tags.int_idx]
    if not intr then return nil end
    intr.conditions = intr.conditions or {}
    return intr.conditions
  elseif tags.scope == "interrupt_target" then
    local intr = sched.interrupts and sched.interrupts[tags.int_idx]
    if not intr then return nil end
    intr.targets = intr.targets or {}
    local tidx = tags.tgt_idx or 1
    intr.targets[tidx] = intr.targets[tidx] or { station = "", wait_conditions = {} }
    local tgt = intr.targets[tidx]
    tgt.wait_conditions = tgt.wait_conditions or {}
    return tgt.wait_conditions
  end
  return nil
end

local function make_default_condition(ctype)
  if ctype == "time" or ctype == "inactivity" then
    return { type = ctype, compare_type = "and", ticks = 180 }
  elseif ctype == "item_count" then
    return {
      type = "item_count",
      compare_type = "and",
      condition = { first_signal = nil, comparator = ">=", constant = 50 }
    }
  elseif ctype == "fuel_item_count_all" then
    return {
      type = "fuel_item_count_all",
      compare_type = "and",
      condition = { first_signal = nil, comparator = "<", constant = 5 }
    }
  elseif ctype == "circuit" then
    return {
      type = "circuit",
      compare_type = "and",
      condition = {
        first_signal = { type = "virtual", name = "signal-green" },
        comparator = ">",
        constant = 0
      }
    }
  end
  return { type = ctype, compare_type = "and" }
end

function M.handle_event(kind, event, api)
  local el = event.element
  if not (el and el.valid and type(el.tags) == "table" and el.tags.er_transport_action) then
    return false
  end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return false end

  local act = el.tags.er_transport_action
  local unit = el.tags.unit

  -- Airport GUI actions
  if act:sub(1, 8) == "airport_" then
    local ap = api.get_airport_record(unit)
    if not (ap and ap.entity and ap.entity.valid and ap.entity.force == player.force) then return true end
    local rebuild = false

    if kind == "text" and act == "airport_rename" then
      ap.station_name = el.text
      api.on_airport_updated(ap)
    elseif kind == "check" and act == "airport_toggle_enabled" then
      ap.enabled = el.state
      api.on_airport_updated(ap)
      rebuild = true
    elseif kind == "check" and act == "airport_toggle_circuit_enable" then
      ap.circuit_enable = el.state
      api.on_airport_updated(ap)
      rebuild = true
    elseif kind == "elem" and act == "airport_circuit_signal" then
      ap.circuit_condition = ap.circuit_condition or { comparator = ">", constant = 0 }
      ap.circuit_condition.first_signal = el.elem_value and { type = el.elem_value.type or "item", name = el.elem_value.name } or nil
      api.on_airport_updated(ap)
    elseif kind == "select" and act == "airport_circuit_comp" then
      ap.circuit_condition = ap.circuit_condition or { constant = 0 }
      ap.circuit_condition.comparator = COMPARATORS[el.selected_index] or ">"
      api.on_airport_updated(ap)
    elseif kind == "text" and act == "airport_circuit_const" then
      ap.circuit_condition = ap.circuit_condition or { comparator = ">" }
      ap.circuit_condition.constant = tonumber(el.text) or 0
      api.on_airport_updated(ap)
    elseif kind == "check" and act == "airport_toggle_limit" then
      ap.aircraft_limit = el.state and 1 or nil
      api.on_airport_updated(ap)
      rebuild = true
    elseif kind == "text" and act == "airport_change_limit" then
      local v = tonumber(el.text)
      ap.aircraft_limit = v and math.max(0, math.floor(v)) or 0
      api.on_airport_updated(ap)
    elseif kind == "check" and act == "airport_toggle_circuit_limit" then
      ap.use_circuit_limit = el.state
      api.on_airport_updated(ap)
      rebuild = true
    elseif kind == "text" and act == "airport_change_priority" then
      local v = tonumber(el.text) or 50
      ap.priority = math.max(0, math.min(255, math.floor(v)))
      api.on_airport_updated(ap)
    elseif kind == "check" and act == "airport_toggle_output_signals" then
      ap.output_signals = el.state
      api.on_airport_updated(ap)
    end

    if rebuild then
      M.show_airport_gui(player, ap.entity, api)
    end
    return true
  end

  -- Aircraft GUI actions
  local ac = api.get_aircraft_record(unit)
  if not (ac and ac.entity and ac.entity.valid and ac.entity.force == player.force) then return true end
  local sched = ac.schedule
  if el.tags.sched_rev ~= nil and el.tags.sched_rev ~= (sched.tick_of_last_schedule_change or 0) then
    M.show_aircraft_gui(player, ac.entity, api)
    return true
  end
  local rebuild = false

  if kind == "switch" and act == "toggle_auto_mode" then
    api.set_aircraft_paused(ac, el.switch_state == "right")
    rebuild = true
  elseif kind == "value" and act == "change_active_slots" then
    api.set_aircraft_active_slots(ac.entity, math.floor(el.slider_value + 0.5))
    rebuild = true
  elseif kind == "click" then
    if act == "add_record" then
      local names = api.get_station_names(ac.entity.surface_index, ac.entity.force.name)
      sched.records[#sched.records + 1] = {
        station = names[1] or "Airport 1",
        wait_conditions = { { type = "inactivity", compare_type = "and", ticks = 120 } },
        temporary = false,
        created_by_interrupt = false
      }
      sched.tick_of_last_schedule_change = game.tick
      rebuild = true
    elseif act == "delete_record" then
      table.remove(sched.records, el.tags.rec_idx)
      if sched.current > #sched.records then
        sched.current = math.max(1, #sched.records)
      end
      sched.tick_of_last_schedule_change = game.tick
      rebuild = true
    elseif act == "fly_to_record" then
      api.fly_to_record(ac, el.tags.rec_idx)
      rebuild = true
    elseif act == "toggle_compare" then
      local list = resolve_cond_list(ac, el.tags)
      local cond = list and list[el.tags.cond_idx]
      if cond then
        cond.compare_type = (cond.compare_type == "or") and "and" or "or"
        sched.tick_of_last_schedule_change = game.tick
        rebuild = true
      end
    elseif act == "delete_condition" then
      local list = resolve_cond_list(ac, el.tags)
      if list and list[el.tags.cond_idx] then
        table.remove(list, el.tags.cond_idx)
        sched.tick_of_last_schedule_change = game.tick
        rebuild = true
      end
    elseif act == "add_interrupt" then
      local names = api.get_station_names(ac.entity.surface_index, ac.entity.force.name)
      sched.interrupts = sched.interrupts or {}
      if el.tags.preset == "refuel" then
        sched.interrupts[#sched.interrupts + 1] = {
          name = "Refuel",
          inside_interrupt = false,
          conditions = {
            {
              type = "fuel_item_count_all",
              compare_type = "and",
              condition = { first_signal = nil, comparator = "<", constant = 5 }
            }
          },
          targets = {
            {
              station = names[1] or "Fuel Airport",
              wait_conditions = {
                { type = "fuel_full", compare_type = "and" }
              }
            }
          }
        }
      else
        sched.interrupts[#sched.interrupts + 1] = {
          name = "Interrupt " .. tostring(#sched.interrupts + 1),
          inside_interrupt = false,
          conditions = {
            { type = "empty", compare_type = "and" }
          },
          targets = {
            {
              station = names[1] or "Airport 1",
              wait_conditions = {
                { type = "full", compare_type = "and" }
              }
            }
          }
        }
      end
      sched.tick_of_last_schedule_change = game.tick
      rebuild = true
    elseif act == "delete_interrupt" then
      if sched.interrupts and sched.interrupts[el.tags.int_idx] then
        table.remove(sched.interrupts, el.tags.int_idx)
        sched.tick_of_last_schedule_change = game.tick
        rebuild = true
      end
    end
  elseif kind == "select" then
    if act == "pick_record_station" and el.selected_index > 1 then
      local names = api.get_station_names(ac.entity.surface_index, ac.entity.force.name)
      local picked = names[el.selected_index - 1]
      local rec = sched.records[el.tags.rec_idx]
      if rec and picked then
        rec.station = picked
        sched.tick_of_last_schedule_change = game.tick
        rebuild = true
      end
    elseif act == "pick_interrupt_target" and el.selected_index > 1 then
      local names = api.get_station_names(ac.entity.surface_index, ac.entity.force.name)
      local picked = names[el.selected_index - 1]
      local intr = sched.interrupts and sched.interrupts[el.tags.int_idx]
      if intr and picked then
        intr.targets = intr.targets or {}
        local tidx = el.tags.tgt_idx or 1
        intr.targets[tidx] = intr.targets[tidx] or { station = "", wait_conditions = { { type = "fuel_full", compare_type = "and" } } }
        intr.targets[tidx].station = picked
        sched.tick_of_last_schedule_change = game.tick
        rebuild = true
      end
    elseif act == "add_condition" and el.selected_index > 1 then
      local ctype = CONDITION_TYPES[el.selected_index - 1]
      local list = resolve_cond_list(ac, el.tags)
      if list and ctype then
        list[#list + 1] = make_default_condition(ctype)
        sched.tick_of_last_schedule_change = game.tick
        rebuild = true
      end
    elseif act == "change_cond_type" then
      local ctype = CONDITION_TYPES[el.selected_index]
      local list = resolve_cond_list(ac, el.tags)
      if list and list[el.tags.cond_idx] and ctype then
        local prev_cmp = list[el.tags.cond_idx].compare_type or "and"
        local fresh = make_default_condition(ctype)
        fresh.compare_type = prev_cmp
        list[el.tags.cond_idx] = fresh
        sched.tick_of_last_schedule_change = game.tick
        rebuild = true
      end
    elseif act == "change_cond_comp" then
      local list = resolve_cond_list(ac, el.tags)
      local cond = list and list[el.tags.cond_idx]
      if cond then
        cond.condition = cond.condition or { constant = 0 }
        cond.condition.comparator = COMPARATORS[el.selected_index] or ">="
        sched.tick_of_last_schedule_change = game.tick
      end
    end
  elseif kind == "text" then
    if act == "rename_record_station" then
      local rec = sched.records[el.tags.rec_idx]
      if rec then
        rec.station = el.text
        sched.tick_of_last_schedule_change = game.tick
      end
    elseif act == "rename_interrupt" then
      local intr = sched.interrupts and sched.interrupts[el.tags.int_idx]
      if intr then
        intr.name = el.text
        sched.tick_of_last_schedule_change = game.tick
      end
    elseif act == "rename_interrupt_target" then
      local intr = sched.interrupts and sched.interrupts[el.tags.int_idx]
      if intr then
        intr.targets = intr.targets or {}
        local tidx = el.tags.tgt_idx or 1
        intr.targets[tidx] = intr.targets[tidx] or { station = "", wait_conditions = { { type = "fuel_full", compare_type = "and" } } }
        intr.targets[tidx].station = el.text
        sched.tick_of_last_schedule_change = game.tick
      end
    elseif act == "change_cond_seconds" then
      local list = resolve_cond_list(ac, el.tags)
      local cond = list and list[el.tags.cond_idx]
      if cond then
        local secs = tonumber(el.text) or 0
        cond.ticks = math.max(0, math.floor(secs * 60 + 0.5))
        sched.tick_of_last_schedule_change = game.tick
      end
    elseif act == "change_cond_const" then
      local list = resolve_cond_list(ac, el.tags)
      local cond = list and list[el.tags.cond_idx]
      if cond then
        cond.condition = cond.condition or { comparator = ">=" }
        cond.condition.constant = math.floor(tonumber(el.text) or 0)
        sched.tick_of_last_schedule_change = game.tick
      end
    end
  elseif kind == "elem" and act == "change_cond_signal" then
    local list = resolve_cond_list(ac, el.tags)
    local cond = list and list[el.tags.cond_idx]
    if cond then
      cond.condition = cond.condition or { comparator = ">=", constant = 0 }
      if el.tags.elem_kind == "item" then
        cond.condition.first_signal = el.elem_value and { type = "item", name = el.elem_value } or nil
      else
        cond.condition.first_signal = el.elem_value and { type = el.elem_value.type or "item", name = el.elem_value.name } or nil
      end
      sched.tick_of_last_schedule_change = game.tick
    end
  elseif kind == "check" and act == "toggle_inside_interrupt" then
    local intr = sched.interrupts and sched.interrupts[el.tags.int_idx]
    if intr then
      intr.inside_interrupt = el.state
      sched.tick_of_last_schedule_change = game.tick
    end
  end

  if rebuild then
    M.show_aircraft_gui(player, ac.entity, api)
  end
  return true
end

function M.refresh_for_unit(unit, api)
  if not (game and game.connected_players) then return end
  local ac = api.get_aircraft_record(unit)
  if not (ac and ac.entity and ac.entity.valid) then return end
  for _, player in pairs(game.connected_players) do
    if player.valid and player.opened == ac.entity and player.gui.relative[AIRCRAFT_FRAME] then
      M.show_aircraft_gui(player, ac.entity, api)
    end
  end
end

return M
