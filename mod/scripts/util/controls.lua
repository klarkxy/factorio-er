-- Blueprints carry operator choices only. Never duplicate fuel, flywheel
-- energy, sensor readings, player pins or entity references.
local util = require("util")
local control_elements = require("__engineering-revolution__.scripts.control_elements")
local M = {}
local TAG = "er-controls"
local GEAR_RATIOS = { torque_2_1=true, speed_1_2=true }
local MODES = { manual=true, air=true, alarm=true }
local BIAS = { low=true, balanced=true, high=true }
local OPTIC_SPLITTER_MODES = { split_50_50=true, refract_45_cw=true, refract_45_ccw=true }
local PRISM_TOWER_MODES = { auto=true, relay=true }
local COMPARATORS = { ["<"]=true, ["<="]=true, ["≤"]=true, ["="]=true, ["=="]=true, [">="]=true, ["≥"]=true, [">"]=true, ["!="]=true, ["≠"]=true }

function M.read(er, entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local id = entity.unit_number
  local node = er.mechanical and er.mechanical.nodes and er.mechanical.nodes[id]
  if node and node.name == "er-clutch" then
    return { name = node.name, enabled = node.manual_engaged ~= false, mode = node.interlock or "manual" }
  elseif node and node.name == "er-gearbox" then
    return { name = node.name, ratio = node.gear_ratio_mode or "torque_2_1" }
  end
  if er.optics then
    local onode = er.optics.nodes and er.optics.nodes[id]
    if onode and entity.name == "er-beam-splitter" then
      return { name = "er-beam-splitter", mode = onode.mode or "split_50_50" }
    elseif onode and entity.name == "er-prism-tower" then
      return { name = "er-prism-tower", mode = onode.prism_mode or "auto" }
    end
    local sh = er.optics.shutters and er.optics.shutters[id]
    if sh and entity.name == "er-optical-shutter" then
      return {
        name = "er-optical-shutter",
        open = sh.manual_open ~= false,
        circuit_mode = sh.circuit_mode ~= false
      }
    end
  end
  local column = er.chemistry and er.chemistry.stages and er.chemistry.stages[id]
  if column then return { name = entity.name, bias = column.reflux_mode } end
  local radar = er.defense and er.defense.radars and er.defense.radars[id]
  if radar then return { name = entity.name, watch = radar.watch == true } end
  local ap = er.transport and er.transport.airports and er.transport.airports[id]
  if ap then
    return {
      name = "er-airport",
      station_name = ap.station_name,
      enabled = ap.enabled ~= false,
      circuit_enable = ap.circuit_enable == true,
      circuit_condition = ap.circuit_condition and table.deepcopy(ap.circuit_condition) or nil,
      aircraft_limit = ap.aircraft_limit,
      clear_limit = (ap.aircraft_limit == nil),
      use_circuit_limit = ap.use_circuit_limit == true,
      limit_signal = ap.limit_signal and table.deepcopy(ap.limit_signal) or nil,
      priority = ap.priority or 50,
      output_signals = ap.output_signals ~= false
    }
  end
  local mc_unit = er.megacores and er.megacores.units and er.megacores.units[id]
  if mc_unit and mc_unit.custom and (mc_unit.custom.channel ~= nil or mc_unit.custom.manual_hold ~= nil) then
    return {
      name = entity.name,
      channel = mc_unit.custom.channel,
      manual_hold = (mc_unit.custom.manual_hold == true)
    }
  end
  if control_elements.CONTROL_ENTITIES[entity.name] then
    return control_elements.read_controls(er, entity)
  end
end

function M.apply(er, entity, prefs)
  if type(prefs) ~= "table" or prefs.name ~= entity.name then return end
  local id = entity.unit_number
  local node = er.mechanical and er.mechanical.nodes and er.mechanical.nodes[id]
  if node and node.name == "er-clutch" then
    if type(prefs.enabled) == "boolean" then node.manual_engaged = prefs.enabled end
    if MODES[prefs.mode] and prefs.mode ~= (node.interlock or "manual") then
      node.interlock = prefs.mode
      node.interlock_open = false
      node.radar_covered = nil
    end
    er.mechanical.dirty = true
  elseif node and node.name == "er-gearbox" and GEAR_RATIOS[prefs.ratio] then
    if node.gear_ratio_mode ~= prefs.ratio then
      node.gear_ratio_mode = prefs.ratio
      er.mechanical.dirty = true
    end
  elseif er.optics and er.optics.nodes and er.optics.nodes[id] and entity.name == "er-beam-splitter" then
    if OPTIC_SPLITTER_MODES[prefs.mode] then
      er.optics.nodes[id].mode = prefs.mode
      er.optics.dirty = true
    end
  elseif er.optics and er.optics.nodes and er.optics.nodes[id] and entity.name == "er-prism-tower" then
    if PRISM_TOWER_MODES[prefs.mode] then
      er.optics.nodes[id].prism_mode = prefs.mode
      er.optics.dirty = true
    end
  elseif er.optics and er.optics.shutters and er.optics.shutters[id] and entity.name == "er-optical-shutter" then
    local sh = er.optics.shutters[id]
    local changed = false
    if type(prefs.open) == "boolean" and sh.manual_open ~= prefs.open then
      sh.manual_open = prefs.open
      changed = true
    end
    if type(prefs.circuit_mode) == "boolean" and sh.circuit_mode ~= prefs.circuit_mode then
      sh.circuit_mode = prefs.circuit_mode
      changed = true
    end
    if changed then
      er.optics.dirty = true
    end
  elseif er.chemistry and er.chemistry.stages and er.chemistry.stages[id] and BIAS[prefs.bias] then
    er.chemistry.stages[id].reflux_mode = prefs.bias
  elseif er.defense and er.defense.radars and er.defense.radars[id] and type(prefs.watch) == "boolean" then
    er.defense.radars[id].watch = prefs.watch
  elseif er.transport and er.transport.airports and er.transport.airports[id] then
    local ap = er.transport.airports[id]
    if type(prefs.station_name) == "string" and prefs.station_name ~= "" then
      ap.station_name = prefs.station_name
    end
    if type(prefs.enabled) == "boolean" then ap.enabled = prefs.enabled end
    if type(prefs.circuit_enable) == "boolean" then ap.circuit_enable = prefs.circuit_enable end
    if type(prefs.circuit_condition) == "table" and COMPARATORS[prefs.circuit_condition.comparator or ">"] then
      ap.circuit_condition = table.deepcopy(prefs.circuit_condition)
    end
    if prefs.aircraft_limit == nil then
      -- keep existing unless explicit clear flag or valid number
      if prefs.clear_limit == true then ap.aircraft_limit = nil end
    elseif type(prefs.aircraft_limit) == "number" and prefs.aircraft_limit >= 0 then
      ap.aircraft_limit = math.floor(prefs.aircraft_limit)
    end
    if type(prefs.use_circuit_limit) == "boolean" then ap.use_circuit_limit = prefs.use_circuit_limit end
    if type(prefs.limit_signal) == "table" and type(prefs.limit_signal.name) == "string" then
      ap.limit_signal = table.deepcopy(prefs.limit_signal)
    end
    if type(prefs.priority) == "number" then
      ap.priority = math.max(0, math.min(255, math.floor(prefs.priority)))
    end
    if type(prefs.output_signals) == "boolean" then ap.output_signals = prefs.output_signals end
  elseif er.megacores and er.megacores.units and er.megacores.units[id] then
    local mc_unit = er.megacores.units[id]
    mc_unit.custom = mc_unit.custom or {}
    if type(prefs.channel) == "number" then
      local ch = math.floor(prefs.channel)
      if ch >= 1 and ch <= 16 then
        mc_unit.custom.channel = ch
      end
    end
    if type(prefs.manual_hold) == "boolean" then
      mc_unit.custom.manual_hold = prefs.manual_hold
    end
  elseif control_elements.CONTROL_ENTITIES[entity.name] then
    control_elements.apply_controls(er, entity, prefs)
  end
end

local function usable(stack)
  return stack and stack.valid and stack.valid_for_read and stack.is_blueprint and stack.is_blueprint_setup()
end

function M.save(event)
  local er = storage.er
  local player = game.get_player(event.player_index)
  local blueprint = event.record
  -- A personal library record has temporary write permission during this
  -- event, even when the generic permission flag describes a read-only record.
  if blueprint and (not blueprint.valid or blueprint.type ~= "blueprint") then return end
  if not blueprint and usable(event.stack) then blueprint = event.stack end
  if not blueprint and player then
    local setup = player.blueprint_to_setup
    if usable(setup) then blueprint = setup
    elseif usable(player.cursor_stack) then blueprint = player.cursor_stack end
  end
  if not blueprint then return end
  local entities
  for index, entity in pairs(event.mapping.get()) do
    local prefs = M.read(er, entity)
    if prefs then
      entities = entities or blueprint.get_blueprint_entities() or {}
      local target = entities[index]
      if target and target.name == prefs.name then
        blueprint.set_blueprint_entity_tag(index, TAG, prefs)
      end
    end
  end
end

function M.restore(er, entity, event)
  local prefs = event.tags and event.tags[TAG] or M.read(er, event.source)
  if prefs then M.apply(er, entity, prefs) end
end

return M
