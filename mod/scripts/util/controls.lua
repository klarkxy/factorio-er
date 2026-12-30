-- Blueprints carry operator choices only. Never duplicate fuel, flywheel
-- energy, trial progress, sensor readings, player pins or entity references.
local M = {}
local TAG = "er-controls"
local RATIOS = { ["50/50"]=true, ["25/75"]=true, ["75/25"]=true, priority_north=true }
local MODES = { manual=true, air=true, alarm=true }
local BIAS = { low=true, balanced=true, high=true }
local OPTIC_SPLITTER_MODES = { split_50_50=true, refract_45_cw=true, refract_45_ccw=true }

function M.read(er, entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local id = entity.unit_number
  local node = er.mechanical and er.mechanical.nodes and er.mechanical.nodes[id]
  if node and node.name == "er-clutch" then
    return { name = node.name, enabled = node.manual_engaged ~= false, mode = node.interlock or "manual" }
  elseif node and node.name == "er-power-splitter" then
    return { name = node.name, ratio = node.splitter_mode }
  end
  if er.optics then
    local onode = er.optics.nodes and er.optics.nodes[id]
    if onode and entity.name == "er-beam-splitter" then
      return { name = "er-beam-splitter", mode = onode.mode or "split_50_50" }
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
  elseif node and node.name == "er-power-splitter" and RATIOS[prefs.ratio] then
    node.splitter_mode = prefs.ratio
  elseif er.optics and er.optics.nodes and er.optics.nodes[id] and entity.name == "er-beam-splitter" then
    if OPTIC_SPLITTER_MODES[prefs.mode] then
      er.optics.nodes[id].mode = prefs.mode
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
