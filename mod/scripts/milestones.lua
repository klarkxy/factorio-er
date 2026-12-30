-- Real production events belong to a force. The handbook only reads their first tick.
local guide = require("scripts.ui.guide")
local M = {}
local bus

local milestones = {
  { id = "first_shared_mechanical_row", page = "mechanical" },
  { id = "first_blower_furnace",        page = "pneumatic" },
  { id = "first_heat_network",          page = "thermal" },
  { id = "first_steam_loop",            page = "steam" },
  { id = "first_electrical_generation", page = "power" },
  { id = "blast_furnace_active",        page = "metallurgy" },
  { id = "molten_casting_line",         page = "casting" },
  { id = "counterflow_exchanger_chain", page = "cryogenics" },
  { id = "first_optical_bounce",        page = "optics" },
  { id = "first_superconducting_coil",  page = "superconductivity" },
  { id = "first_accelerator_ring",      page = "ring" },
  { id = "first_joint_trial_victory",   page = "endgame" }
}

local known = {}
for _, entry in ipairs(milestones) do
  known[entry.id] = true
end

local FREEPLAY_STARTER_KIT = {
  ["er-waterwheel"] = 1,
  ["er-mechanical-assembler"] = 2,
  ["er-shaft"] = 8,
  ["iron-plate"] = 12,
  ["er-blower"] = 1
}

local function configure_freeplay_starter_kit()
  local iface = remote.interfaces.freeplay
  if not (iface and iface.get_created_items and iface.set_created_items) then return end

  -- Freeplay hands these to the character before the crash-site cutscene. Never
  -- insert on join or respawn, or take over inventory management in a scenario.
  local ok, items = pcall(remote.call, "freeplay", "get_created_items")
  if not ok or type(items) ~= "table" then return end
  for name, count in pairs(FREEPLAY_STARTER_KIT) do
    items[name] = math.max(items[name] or 0, count)
  end
  remote.call("freeplay", "set_created_items", items)
end

local function resolve_force(force)
  if not force then return game.forces.player end
  if type(force) == "string" then return game.forces[force] end
  if force.valid then return force end
end

local function unlocks()
  local ms = bus.storage.get().milestones
  if type(ms.unlocked) ~= "table" then ms.unlocked = {} end
  return ms.unlocked
end

local function force_records(force)
  return unlocks()[force.name]
end

function M.trigger(force_or_name, milestone_id)
  if not known[milestone_id] then return false end
  local force = resolve_force(force_or_name)
  if not (force and force.valid) then return false end

  local unlocked = unlocks()
  local records = unlocked[force.name]
  if not records then
    records = {}
    unlocked[force.name] = records
  end
  if records[milestone_id] ~= nil then return false end
  records[milestone_id] = game.tick
  return true
end

function M.is_unlocked(force_or_name, milestone_id)
  local force = resolve_force(force_or_name)
  if not (force and force.valid) then return false end
  local records = force_records(force)
  return records ~= nil and records[milestone_id] ~= nil
end

-- Merge by first occurrence. The source name can be reused for a new force.
function M.on_forces_merged(event)
  local all = unlocks()
  local source = all[event.source_name]
  if not source then return end
  local name = event.destination.name
  local target = all[name] or {}
  for id, tick in pairs(source) do
    if target[id] == nil or tick < target[id] then target[id] = tick end
  end
  all[name] = target
  all[event.source_name] = nil
end

function M.bind(runtime_bus)
  bus = runtime_bus
  guide.bind(milestones, force_records)
end

local function setup()
  configure_freeplay_starter_kit()
  local ms = bus.storage.get().milestones
  ms.welcomed_players = nil -- Old saves used a per-player chat greeting.
  for _, player in pairs(game.players) do
    guide.attach(player, true)
  end
end

M.on_init = setup
M.on_configuration_changed = setup

-- Register extra pages during control.lua loading, on every peer and every load.
M.register_guide_page = guide.register_page
M.open_guide = guide.open
M.on_gui_click = guide.on_gui_click
M.on_gui_closed = guide.on_gui_closed
M.on_player_created = guide.on_player_available
M.on_player_joined_game = guide.on_player_available
M.on_player_removed = guide.on_player_removed

function M.update(_tick, _dt_ticks)
  -- Only the steam engine's own output counts. A full tank on an idle
  -- shaft, or RPM supplied by a waterwheel on the same line, does not.
  local mech = bus.storage.get().mechanical
  for _, network in pairs(mech.networks) do
    for _, unit in ipairs(network.sources) do
      local node = mech.nodes[unit]
      if node and node.name == "er-steam-engine" and (node.last_rpm_out or 0) > 0 then
        local engine = node.entity
        if engine and engine.valid then M.trigger(engine.force, "first_steam_loop") end
      end
    end
  end
  for _, player in pairs(game.connected_players) do
    guide.refresh(player)
  end
end

return M
