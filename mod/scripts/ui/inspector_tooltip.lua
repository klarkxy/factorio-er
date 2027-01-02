-- RuntimeTooltipFields belong to a LuaEntity, not a player. Keep one small set
-- per inspected unit, shared until the last viewer moves away. Store only
-- localized, public machine readings here. Controls and inventories stay private.
local protection = require("scripts.util.protection")
local M = {}

-- Match the existing untranslated metric keys, never the displayed language or
-- the index of a row (which changes with the recipe, modules and operating state).
-- Prefer a device's own measurement to generic network statistics.
local METRICS = {
  mechanical = {
    "er-drive.gear-io", "er-drive.gear-ratio", "er-drive.shaft-rpm", "er-drive.stored-energy",
    "er-defense.lock", "er-drive.torque-balance", "er-drive.load-torque", "er-drive.output"
  },
  thermal = {
    "er-drive.temperature", "er-drive.thermal-output", "er-drive.stored-heat",
    "er-drive.recovered", "er-drive.ug-heat-transfer", "er-drive.waste-heat",
    "er-drive.airflow", "er-drive.burn-rate"
  },
  pneumatic = { "er-drive.strength", "er-drive.input-rpm", "er-drive.air-boost", "er-drive.heat-rejection" },
  power = { "er-drive.electric-output", "er-drive.used", "er-drive.output-rpm", "er-drive.electric-draw", "er-drive.temperature" },
  metallurgy = { "er-drive.temperature", "er-drive.air-boost", "er-drive.allocated", "er-drive.fill", "er-drive.cast-bus" },
  chemistry = { "er-drive.temperature", "er-drive.stages", "er-drive.cryo", "er-drive.vapor", "er-drive.bio-yield" },
  cryogenics = {
    "er-advanced.cr-transfer", "er-advanced.cr-series", "er-advanced.cr-balance",
    "er-advanced.cr-reject", "er-advanced.cr-hot-target", "er-advanced.cr-airflow",
    "er-advanced.cr-fusion-cryo", "er-drive.temperature"
  },
  optics = {
    "er-advanced.op-output", "er-advanced.op-in", "er-advanced.op-out",
    "er-advanced.op-received", "er-advanced.op-focus", "er-advanced.op-heading"
  },
  electromagnetism = { "er-advanced.em-field", "er-advanced.em-total", "er-advanced.em-local", "er-advanced.multiplier" },
  highenergy = { "er-advanced.he-energy", "er-advanced.he-gain", "er-advanced.he-limit", "er-advanced.he-injection",
    "er-advanced.he-passed", "er-advanced.he-received", "er-advanced.he-current" },
  defense = { "er-defense.mt-rpm", "er-defense.mt-rate", "er-defense.prism-in", "er-defense.prism-beams",
    "er-defense.cryo-temp", "er-defense.pollution", "er-defense.airflow-draft", "er-defense.art-power",
    "er-defense.fcc-radars", "er-defense.fcc-mounts" },
  control = {
    "er-control.sig-mech", "er-control.sig-env", "er-control.channel", "er-control.live-reading",
    "er-control.sustain-elapsed", "er-control.remaining", "er-control.green-on", "er-control.red-off",
    "er-control.count-progress", "er-control.state-q", "er-control.live-input", "er-control.deadband",
    "er-control.active-stage", "er-control.stage-timer", "er-control.selector-mode", "er-control.control-sig"
  },
  endgame = {
    "er-advanced.pad-metric-stages", "er-advanced.pad-metric-propellant",
    "er-advanced.bay-metric-lube", "er-advanced.bay-metric-built", "er-advanced.ctrl-metric-pads"
  },
  megacore = { "er-megacore.metric-synergy", "er-megacore.metric-limiter" },
  terrain = { "er-terrain.metric-reversible" },
  transport = { "er-transport-ui.metric-speed", "er-transport-ui.metric-inbound", "er-transport-ui.metric-cargo-slots" },
  research = { "er-drive.shaft-rpm" }
}

local function readings(entity, info)
  local rows = {}
  local function add(name, value)
    rows[#rows + 1] = { name = { "er-panel.native-field", name }, value = value, order = 89 + #rows }
  end

  -- Factorio already shows the native status, including any domain custom_status.
  -- Surface the actual cause during protection and otherwise keep long advice in
  -- the inspector. A passive shaft has no native status for an unpaired end.
  local state = protection.get_state(entity.unit_number)
  local status = type(info.status_text) == "table" and info.status_text[1]
  if state and state.reason_key and (state.tripped or state.state == "derated" or state.state == "warning") then
    add({ "er-panel.protection" }, protection.reason_text(state.reason_key, state.reason_arg, true))
  elseif status == "er-drive.disconnected" or status == "er-drive.ug-heat-unpaired"
      or status == "er-defense.cut" or (status == "er-drive.gear-conflict" and not entity.custom_status) then
    add({ "er-panel.transmission" }, info.status_text)
  elseif entity.name == "er-solid-incinerator" or entity.name == "er-flare-stack" then
    add({ "er-panel.processed" }, tostring(entity.products_finished or 0))
  end

  local by_key = {}
  for _, metric in ipairs(info.metrics or {}) do
    if type(metric.label) == "table" and metric.label[1] then
      by_key[metric.label[1]] = metric
    end
  end
  for _, key in ipairs(METRICS[info.domain] or {}) do
    local row = by_key[key]
    if row and row.value ~= nil then
      local label, value = row.label, row.value
      if key == "er-drive.torque-balance" then
        label = { "er-panel.torque-compact" }
        if type(value) == "string" then value = value:gsub(" N·m / ", " / ") end
      elseif key == "er-control.selector-mode" then
        value = { "er-panel.selector-" .. value }
      end
      add(label, value)
      if #rows >= 2 then break end
    end
  end
  if prototypes.custom_input["er-inspect-entity"] then
    add({ "er-panel.details" }, { "er-panel.details-key" })
  end
  return rows
end

-- 2.1.28 reuses IDs after deletion. An ID saved by us can now refer to a row
-- written by another mod. Check our localized wrapper before updating/removing.
local function owned(entity, id)
  if not id then return end
  local field = entity.get_tooltip_field(id)
  if field and type(field.name) == "table" and field.name[1] == "er-panel.native-field" then return field end
end

local function same_text(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then return false end
  for i = 1, #a do
    if not same_text(a[i], b[i]) then return false end
  end
  return true
end

local function publish(record, rows)
  local entity, ids = record.entity, record.ids
  if not entity.valid then return end
  for i = #ids, #rows + 1, -1 do
    if owned(entity, ids[i]) then entity.clear_tooltip_field(ids[i]) end
    ids[i] = nil
  end
  -- Snapshot owned slots before allocating any new IDs. If another mod replaced
  -- an earlier slot and deleted a later one, allocating a fresh ID for row 1
  -- can reuse the freed later ID; checking ownership lazily would mistake it
  -- for our old row and alias both slots to the same ID.
  local existing, used = {}, {}
  for i = 1, #rows do
    local id = ids[i]
    if id and not used[id] then
      local field = owned(entity, id)
      if field then
        existing[i] = field
        used[id] = true
      else
        ids[i] = nil
      end
    else
      ids[i] = nil
    end
  end
  for i, row in ipairs(rows) do
    local old = existing[i]
    if not old or old.order ~= row.order or not same_text(old.name, row.name) or not same_text(old.value, row.value) then
      row.id = old and old.id
      ids[i] = entity.set_tooltip_field(row)
    end
  end
end

function M.release(ui, index, ps)
  local unit = ps and ps.native_unit
  if not unit then return end
  ps.native_unit = nil
  local record = ui.inspector_tooltips and ui.inspector_tooltips[unit]
  if not record then return end
  record.viewers[index] = nil
  if not next(record.viewers) then
    publish(record, {})
    ui.inspector_tooltips[unit] = nil
  end
end

function M.clear(ui)
  for _, record in pairs(ui.inspector_tooltips or {}) do publish(record, {}) end
  ui.inspector_tooltips = nil
end

local function refresh(record, query)
  local info = record.entity.valid and query(record.entity)
  publish(record, info and readings(record.entity, info) or {})
  record.tick = game.tick
end

function M.changed(ui, unit, query)
  local record = ui.inspector_tooltips and ui.inspector_tooltips[unit]
  if record then refresh(record, query) end
end

function M.sync(ui, index, ps, entity, query)
  local unit = entity and entity.unit_number
  if ps.native_unit ~= unit then M.release(ui, index, ps) end
  if not unit then return end
  ui.inspector_tooltips = ui.inspector_tooltips or {}
  local record = ui.inspector_tooltips[unit]
  if not record then
    record = { entity = entity, ids = {}, viewers = {} }
    ui.inspector_tooltips[unit] = record
  end
  record.viewers[index] = true
  ps.native_unit = unit
  if record.tick ~= game.tick then refresh(record, query) end
  return #record.ids > 0
end

return M
