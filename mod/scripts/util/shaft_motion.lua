-- Stable rotors advance in the engine. Resample the full set only when
-- topology or speed changes, plus independently disengaged drives.
local grid = require("scripts.util.grid")
local D = defines.direction
local DIR_SUFFIX = { [D.north]="n", [D.east]="e", [D.south]="s", [D.west]="w" }
local ROTOR_FRAMES = 16

local function resolve_node_rotor_anim(node, spec)
  local ent = node and node.entity
  if not (ent and ent.valid and spec) then return nil, ROTOR_FRAMES end
  if node.name == "er-gearbox" then
    local d = grid.snap_cardinal(ent.direction)
    return "er-gearbox-rotor-" .. (DIR_SUFFIX[d] or "n"), ROTOR_FRAMES
  elseif spec.rotor_dir_prefix then
    local d = grid.snap_cardinal(ent.direction)
    return spec.rotor_dir_prefix .. (DIR_SUFFIX[d] or "n"), (spec.rotor_frames or ROTOR_FRAMES)
  elseif spec.rotor_anim then
    return spec.rotor_anim, (spec.rotor_frames or ROTOR_FRAMES)
  end
  return nil, ROTOR_FRAMES
end

-- Sync a node's retained rotor animation with exact phase continuity:
--   phi_new = ((tick * (s_old - s_new) + phi_old) % F + F) % F
local function sync_node_rotor(node, anim_name, target_speed, shared_offset, tick, num_frames)
  local ent = node.entity
  if not (ent and ent.valid and anim_name) then return end

  local frames = num_frames or node.rotor_frames or ROTOR_FRAMES
  node.rotor_frames = frames
  local ro = node.rotor_render
  local cur_tick = tick or (game and game.tick) or 0
  local s_old = node.anim_speed or 0
  local phi_old = node.anim_offset or 0

  local phi_new
  if shared_offset ~= nil then
    phi_new = shared_offset
  else
    phi_new = ((cur_tick * (s_old - target_speed) + phi_old) % frames + frames) % frames
  end

  if not (ro and ro.valid) then
    node.rotor_render = rendering.draw_animation{
      animation = anim_name,
      target = ent,
      surface = ent.surface,
      render_layer = "object",
      animation_speed = target_speed,
      animation_offset = phi_new
    }
    node.anim_name = anim_name
    node.anim_speed = target_speed
    node.anim_offset = phi_new
    return
  end

  if node.anim_name ~= anim_name then
    ro.animation = anim_name
    node.anim_name = anim_name
  end

  if math.abs(s_old - target_speed) > 1e-4 or math.abs(phi_old - phi_new) > 1e-3 then
    ro.animation_speed = target_speed
    ro.animation_offset = phi_new
    node.anim_speed = target_speed
    node.anim_offset = phi_new
  end
end

local function refresh(node, subshafts, specs, tick)
  local sub = node and node.sub_id and subshafts[node.sub_id]
  if not sub then return end
  node.sub_rpm = sub.rpm
  if node.name == "er-shaft" then
    sync_node_rotor(node, "er-shaft-rotor-" .. (node.shaft_mask or 0),
                    sub.anim_speed, sub.anim_offset, tick, ROTOR_FRAMES)
    return
  end
  local spec = specs[node.name]
  if not (spec.rotor_anim or spec.rotor_dir_prefix or node.name == "er-gearbox") then return end
  local anim, frames = resolve_node_rotor_anim(node, spec)
  if not anim then return end
  local speed = sub.anim_speed
  if node.name == "er-gearbox" then
    local output = node.sub_out and subshafts[node.sub_out]
    speed = math.max(speed, output and output.anim_speed or 0)
  elseif (spec.role == "source" and (node.last_rpm_out or 0) <= .25)
      or (spec.kind == "blower" and node.entity.disabled_by_control_behavior) then
    speed = 0
  end
  sync_node_rotor(node, anim, speed, nil, tick, frames)
end

local function update(net, nodes, subshafts, specs, rpm, tick, phase)
  if net.visual_rpm ~= rpm then
    -- A rebuilt network has no visual_rpm, even if it begins at a standstill.
    for i = 1, #net.nodes do refresh(nodes[net.nodes[i]], subshafts, specs, tick) end
    net.visual_rpm = rpm
    return
  end
  -- Disengaging a drive need not change the speed of the shared shaft.
  for i = 1, #net.sources do
    local n = nodes[net.sources[i]]
    if n and ((n.last_rpm_out or 0) > .25) ~= ((n.anim_speed or 0) > 0) then
      refresh(n, subshafts, specs, tick)
    end
  end
  for i = 1, #net.consumers do
    local n = nodes[net.consumers[i]]
    if n and n.kind == "blower" then refresh(n, subshafts, specs, tick) end
  end
  -- Check a different subset for lost handles at each sample, even when the
  -- factory consists of a single connected shaft.
  for i = phase % 16 + 1, #net.nodes, 16 do
    local n = nodes[net.nodes[i]]
    if n and n.rotor_render and not n.rotor_render.valid then
      refresh(n, subshafts, specs, tick)
    end
  end
end

return { update=update, resolve=resolve_node_rotor_anim, sync=sync_node_rotor, frames=ROTOR_FRAMES }
