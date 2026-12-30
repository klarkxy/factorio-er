-- Engineering Revolution: Organic Engineering Milestones & Freeplay Starter Kit
-- Tracks real functional engineering breakthroughs across all 10 domains with
-- zero rigid blueprint/shape checks, and gently equips new freeplay starts without
-- interfering with cutscenes or headless test scenarios.

local M = {}
local bus = nil

local MILESTONE_ORDER = {
  "first_blower_furnace",
  "first_shared_mechanical_row",
  "first_heat_network",
  "first_steam_loop",
  "first_electrical_generation",
  "blast_furnace_active",
  "molten_casting_line",
  "counterflow_exchanger_chain",
  "first_optical_bounce",
  "first_superconducting_coil",
  "first_accelerator_ring",
  "first_joint_trial_victory"
}

local VALID_MILESTONES = {}
for i = 1, #MILESTONE_ORDER do
  VALID_MILESTONES[MILESTONE_ORDER[i]] = i
end

local FREEPLAY_STARTER_KIT = {
  ["er-waterwheel"] = 1,
  ["er-mechanical-assembler"] = 2,
  ["er-shaft"] = 8,
  ["er-blower"] = 1
}

local function get_ms()
  local er = bus.storage.get()
  local ms = er.milestones
  if type(ms.unlocked) ~= "table" then
    ms.unlocked = {}
  end
  if type(ms.welcomed_players) ~= "table" then
    ms.welcomed_players = {}
  end
  return ms
end

local function configure_freeplay_starter_kit()
  if not (remote and remote.interfaces and remote.interfaces["freeplay"]) then
    return
  end
  local iface = remote.interfaces["freeplay"]
  if not (iface["get_created_items"] and iface["set_created_items"]) then
    return
  end
  pcall(function()
    local items = remote.call("freeplay", "get_created_items") or {}
    for name, count in pairs(FREEPLAY_STARTER_KIT) do
      items[name] = math.max(items[name] or 0, count)
    end
    remote.call("freeplay", "set_created_items", items)
  end)
end

local function welcome_new_players(ms)
  for _, player in pairs(game.connected_players) do
    if player and player.valid and not ms.welcomed_players[player.index] then
      ms.welcomed_players[player.index] = true
      player.print({ "er-milestone.welcome-title" })
      player.print({ "er-milestone.welcome-tip" })
    end
  end
end

local function resolve_force(force_or_name)
  if not force_or_name then
    return game.forces["player"]
  end
  if type(force_or_name) == "string" then
    return game.forces[force_or_name]
  end
  if force_or_name.valid then
    return force_or_name
  end
  return nil
end

-- ============================================================================
-- Cross-System Peer API: milestones.trigger(force, milestone_id)
-- ============================================================================

function M.trigger(force_or_name, milestone_id)
  if not (milestone_id and VALID_MILESTONES[milestone_id]) then
    return false
  end
  local force = resolve_force(force_or_name)
  if not (force and force.valid) then
    return false
  end

  local ms = get_ms()
  local fname = force.name
  local funlocked = ms.unlocked[fname]
  if not funlocked then
    funlocked = {}
    ms.unlocked[fname] = funlocked
  end
  if funlocked[milestone_id] then
    return false
  end

  funlocked[milestone_id] = game.tick or 0

  -- Announce to real connected players on this force (stays quiet in 0-player headless unit tests)
  if #force.connected_players > 0 then
    force.print({
      "er-milestone.toast-format",
      { "er-milestone.title-" .. milestone_id },
      { "er-milestone.desc-" .. milestone_id }
    })
  end
  return true
end

function M.is_unlocked(force_or_name, milestone_id)
  local force = resolve_force(force_or_name)
  if not (force and force.valid) then return false end
  local ms = get_ms()
  local funlocked = ms.unlocked[force.name]
  return (funlocked and funlocked[milestone_id] ~= nil) or false
end

-- ============================================================================
-- Standard Runtime Lifecycle
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  local ms = get_ms()
  configure_freeplay_starter_kit()
  welcome_new_players(ms)
end

function M.on_configuration_changed(_data)
  get_ms()
end

function M.update(_tick, _dt_ticks)
  local ms = get_ms()
  welcome_new_players(ms)

  -- Detect first active Mechanical Steam Engine loop (Heat Boiler -> Steam -> Mechanical Steam Engine -> Shaft RPM)
  local er = bus.storage.get()
  local mech = er.mechanical
  if mech and type(mech.nodes) == "table" then
    for unit, node in pairs(mech.nodes) do
      if node and node.name == "er-steam-engine" and node.entity and node.entity.valid then
        local force = node.entity.force
        if force and force.valid and not M.is_unlocked(force, "first_steam_loop") then
          local nid = mech.node_to_net and mech.node_to_net[unit]
          local net = nid and mech.networks and mech.networks[nid]
          local own_rpm = node.last_rpm_out or node.last_rpm or 0
          if own_rpm > 0 and net and (net.available_rpm or 0) > 0 and node.entity.get_fluid_count("steam") > 0 then
            M.trigger(force, "first_steam_loop")
          end
        end
      end
    end
  end
end

return M
