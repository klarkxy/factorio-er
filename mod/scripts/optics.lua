-- Engineering Revolution: Domain 8 — Industrial Optics Runtime
-- Implements tile-by-tile laser raytracing across the factory, mirror reflections,
-- energy-conserving splitters, iterative beam combiners, focusing lenses,
-- thermal/PV/processor receivers, and live LuaRendering beam visuals.

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")

local M = {}
local bus = nil

local NORTH = defines.direction.north
local EAST  = defines.direction.east
local SOUTH = defines.direction.south
local WEST  = defines.direction.west

local BASE_EMITTER_ELEC_W = 2.0e6   -- 2 MW base -> 1.4 MW beam
local CRYO_EMITTER_ELEC_W = 4.0e6   -- 4 MW cooled -> 2.8 MW beam
local BASE_BEAM_RANGE     = 48
local FOCUSED_BEAM_RANGE  = 16
local MIRROR_EFFICIENCY   = 0.98
local COMBINER_EFFICIENCY = 0.96
local LENS_EFFICIENCY     = 0.95
local MAX_BOUNCES         = 24
local MAX_COMBINER_WAVES  = 8
local MAX_FOCUS_FACTOR    = 4.0
local PROCESSOR_MIN_W     = 500.0e3 -- 500 kW threshold
local PROCESSOR_BASE_W    = 1.0e6   -- 1 MW = 1.0x speed
local ABSORBER_SPEC_HEAT  = 150.0e3 -- 150 kJ / degC
local ABSORBER_MAX_TEMP   = 1000.0

local EMITTERS = {
  ["er-laser-emitter"] = true
}

local NODES = {
  ["er-optical-mirror"] = true,
  ["er-beam-splitter"]  = true,
  ["er-beam-combiner"]  = true,
  ["er-focusing-lens"]  = true
}

local RECEIVERS = {
  ["er-optical-absorber"]  = true,
  ["er-optical-pv"]        = true,
  ["er-optical-processor"] = true
}

-- Diagonal mirror reflection tables (keyed by travel direction):
-- N/S orientation = '/' mirror reflecting N<->W and S<->E
local MIRROR_SLASH = {
  [SOUTH] = WEST,  -- arriving from North -> exits West
  [EAST]  = NORTH, -- arriving from West  -> exits North
  [NORTH] = EAST,  -- arriving from South -> exits East
  [WEST]  = SOUTH  -- arriving from East  -> exits South
}

-- E/W orientation = '\' mirror reflecting N<->E and S<->W
local MIRROR_BACKSLASH = {
  [SOUTH] = EAST,  -- arriving from North -> exits East
  [WEST]  = NORTH, -- arriving from East  -> exits North
  [NORTH] = WEST,  -- arriving from South -> exits West
  [EAST]  = SOUTH  -- arriving from West  -> exits South
}

local function get_opt()
  return bus.storage.get().optics
end

local function clear_renders(opt)
  if not opt.render_ids then
    opt.render_ids = {}
    return
  end
  for i = 1, #opt.render_ids do
    local obj = opt.render_ids[i]
    if obj and obj.valid then
      obj.destroy()
    end
  end
  opt.render_ids = {}
end

local function is_emitter_cooled(entity)
  local cryo = bus and bus.modules and bus.modules.cryogenics
  if cryo and cryo.is_entity_cooled then
    local ok, cooled = pcall(cryo.is_entity_cooled, entity)
    if ok and cooled then
      return true
    end
  end
  return false
end

local function get_emitter_output_watts(entity)
  if not (entity and entity.valid) then return 0, false end
  local cooled = is_emitter_cooled(entity)
  local target_elec_w = cooled and CRYO_EMITTER_ELEC_W or BASE_EMITTER_ELEC_W
  local target_j_per_tick = target_elec_w / 60.0

  if math.abs((entity.power_usage or 0) - target_j_per_tick) > 1.0 then
    entity.power_usage = target_j_per_tick
  end

  local stored = entity.energy or 0
  if stored <= 0 then
    return 0, cooled
  end
  local supply_ratio = math.min(1.0, stored / math.max(1.0, target_j_per_tick))
  local beam_w = target_elec_w * supply_ratio * energy.LASER_EFFICIENCY
  return beam_w, cooled
end

local function reflect_mirror(mirror_dir, travel_dir)
  local md = bus.grid.snap_cardinal(mirror_dir)
  local td = bus.grid.snap_cardinal(travel_dir)
  if md == NORTH or md == SOUTH then
    return MIRROR_SLASH[td]
  else
    return MIRROR_BACKSLASH[td]
  end
end

local function start_world_pos(entity, dir, is_emitter)
  local p = entity.position
  if not is_emitter then
    return { x = p.x, y = p.y }
  end
  local v = bus.grid.dir_vector(dir)
  return { x = p.x + v.x * 1.25, y = p.y + v.y * 1.25 }
end

local function find_optical_hit(opt, surface_index, start_tx, start_ty, dir, max_dist, ignore_unit)
  local grid = bus.grid
  local v = grid.dir_vector(dir)
  local tx, ty = start_tx, start_ty
  local outside_dist = 0

  -- Step tile-by-tile; ignore tiles belonging to ignore_unit, count distance once outside
  for _ = 1, max_dist + 4 do
    tx = tx + v.x
    ty = ty + v.y
    local cell = grid.get_units_at_tile(surface_index, tx, ty)
    local is_self = cell and ignore_unit and cell[ignore_unit]
    if not is_self then
      outside_dist = outside_dist + 1
      if cell then
        for unit in pairs(cell) do
          if unit ~= ignore_unit then
            local node = opt.nodes[unit]
            if node and node.entity and node.entity.valid then
              return "node", unit, node, tx, ty, outside_dist
            end
            local recv = opt.receivers[unit]
            if recv and recv.entity and recv.entity.valid then
              return "receiver", unit, recv, tx, ty, outside_dist
            end
          end
        end
      end
      if outside_dist >= max_dist then
        return nil, nil, nil, tx, ty, outside_dist
      end
    end
  end
  return nil, nil, nil, tx, ty, outside_dist
end

local function trace_ray(opt, surface_index, src_entity, src_unit, is_emitter, dir, watts, focus, max_range, bounces, visited_combiners, segments, combiner_acc, recv_acc, stats)
  if watts < 1.0 or bounces > MAX_BOUNCES then
    return
  end
  local start_tx, start_ty = bus.grid.pos_to_tile(src_entity.position)
  local from_pos = start_world_pos(src_entity, dir, is_emitter)

  local kind, hit_unit, hit_rec, hit_tx, hit_ty, dist = find_optical_hit(
    opt, surface_index, start_tx, start_ty, dir, max_range, src_unit
  )

  local to_pos
  if hit_rec and hit_rec.entity and hit_rec.entity.valid then
    local hp = hit_rec.entity.position
    to_pos = { x = hp.x, y = hp.y }
  else
    to_pos = { x = hit_tx + 0.5, y = hit_ty + 0.5 }
  end

  segments[#segments + 1] = {
    surface_index = surface_index,
    from = from_pos,
    to = to_pos,
    watts = watts,
    focus = focus
  }

  if not kind then
    return
  end

  if kind == "receiver" then
    local acc = recv_acc[hit_unit]
    if not acc then
      acc = { watts = 0, weighted_focus = 0, max_focus = 1.0 }
      recv_acc[hit_unit] = acc
    end
    acc.watts = acc.watts + watts
    acc.weighted_focus = acc.weighted_focus + watts * focus
    if focus > acc.max_focus then acc.max_focus = focus end
    if bounces > 0 then
      stats.bounced_to_receiver = true
      stats.force = hit_rec.entity.force
    end
    return
  end

  -- Optical node interaction
  local node_entity = hit_rec.entity
  local name = hit_rec.name
  hit_rec.last_in_watts = (hit_rec.last_in_watts or 0) + watts

  local rem_range = max_range - dist

  if name == "er-optical-mirror" then
    if rem_range <= 0 then return end
    local out_dir = reflect_mirror(node_entity.direction, dir)
    local out_w = watts * MIRROR_EFFICIENCY
    hit_rec.last_out_watts = (hit_rec.last_out_watts or 0) + out_w
    trace_ray(opt, surface_index, node_entity, hit_unit, false, out_dir, out_w, focus, rem_range, bounces + 1, visited_combiners, segments, combiner_acc, recv_acc, stats)

  elseif name == "er-beam-splitter" then
    if rem_range <= 0 then return end
    local half_w = watts * 0.5
    local cw_dir = bus.grid.rotate_cw(dir)
    hit_rec.exits = hit_rec.exits or {}
    hit_rec.exits[dir], hit_rec.exits[cw_dir] = true, true
    hit_rec.last_out_watts = (hit_rec.last_out_watts or 0) + watts
    trace_ray(opt, surface_index, node_entity, hit_unit, false, dir, half_w, focus, rem_range, bounces + 1, visited_combiners, segments, combiner_acc, recv_acc, stats)
    trace_ray(opt, surface_index, node_entity, hit_unit, false, cw_dir, half_w, focus, rem_range, bounces + 1, visited_combiners, segments, combiner_acc, recv_acc, stats)

  elseif name == "er-focusing-lens" then
    local out_w = watts * LENS_EFFICIENCY
    local out_focus = math.min(MAX_FOCUS_FACTOR, focus * 2.0)
    hit_rec.last_out_watts = (hit_rec.last_out_watts or 0) + out_w
    hit_rec.last_focus_out = out_focus
    trace_ray(opt, surface_index, node_entity, hit_unit, false, dir, out_w, out_focus, FOCUSED_BEAM_RANGE, bounces + 1, visited_combiners, segments, combiner_acc, recv_acc, stats)

  elseif name == "er-beam-combiner" then
    if rem_range <= 0 then return end
    -- Accept beams from any side except directly into the combiner's output face
    local cdir = bus.grid.snap_cardinal(node_entity.direction)
    if bus.grid.snap_cardinal(dir) == bus.grid.opposite(cdir) then
      return
    end
    if visited_combiners[hit_unit] then
      return -- Loop guard: never allow combiner feedback cycle
    end
    local cacc = combiner_acc[hit_unit]
    if not cacc then
      cacc = { watts = 0, weighted_focus = 0, max_range = rem_range, bounces = bounces + 1, visited = {} }
      combiner_acc[hit_unit] = cacc
    end
    cacc.watts = cacc.watts + watts
    cacc.weighted_focus = cacc.weighted_focus + watts * focus
    if rem_range < cacc.max_range then cacc.max_range = rem_range end
    if bounces + 1 > cacc.bounces then cacc.bounces = bounces + 1 end
    for k in pairs(visited_combiners) do
      cacc.visited[k] = true
    end
    cacc.visited[hit_unit] = true
  end
end

local function rebuild_beam_graph(opt)
  -- Reset node & receiver metrics
  for unit, rec in pairs(opt.nodes) do
    if not (rec.entity and rec.entity.valid) then
      opt.nodes[unit] = nil
    else
      rec.exits = nil
      rec.last_in_watts = 0
      rec.last_out_watts = 0
      rec.last_focus_out = 1.0
    end
  end
  for unit, rec in pairs(opt.receivers) do
    if not (rec.entity and rec.entity.valid) then
      opt.receivers[unit] = nil
    else
      rec.watts = 0
      rec.focus = 1.0
    end
  end

  local segments = {}
  local recv_acc = {}
  local combiner_wave = {}
  local stats = { bounced_to_receiver = false, force = nil }

  -- Wave 0: trace from every powered emitter
  for unit, rec in pairs(opt.emitters) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      opt.emitters[unit] = nil
    else
      local beam_w, cooled = get_emitter_output_watts(ent)
      rec.beam_watts = beam_w
      rec.cooled = cooled
      if beam_w > 0 then
        local dir = bus.grid.snap_cardinal(ent.direction)
        trace_ray(opt, ent.surface_index, ent, unit, true, dir, beam_w, 1.0, BASE_BEAM_RANGE, 0, {}, segments, combiner_wave, recv_acc, stats)
      end
    end
  end

  -- Waves 1..MAX_COMBINER_WAVES: iterative merge for combiners (supports cascaded combiners!)
  for _ = 1, MAX_COMBINER_WAVES do
    if next(combiner_wave) == nil then
      break
    end
    local next_wave = {}
    for cunit, cacc in pairs(combiner_wave) do
      local crec = opt.nodes[cunit]
      if crec and crec.entity and crec.entity.valid and cacc.watts >= 1.0 then
        local out_w = cacc.watts * COMBINER_EFFICIENCY
        local avg_focus = math.min(MAX_FOCUS_FACTOR, cacc.weighted_focus / cacc.watts)
        crec.last_out_watts = (crec.last_out_watts or 0) + out_w
        crec.last_focus_out = avg_focus
        local cdir = bus.grid.snap_cardinal(crec.entity.direction)
        trace_ray(opt, crec.entity.surface_index, crec.entity, cunit, false, cdir, out_w, avg_focus, cacc.max_range, cacc.bounces, cacc.visited, segments, next_wave, recv_acc, stats)
      end
    end
    combiner_wave = next_wave
  end

  -- Store receiver totals
  for unit, acc in pairs(recv_acc) do
    local rec = opt.receivers[unit]
    if rec and acc.watts > 0 then
      rec.watts = acc.watts
      rec.focus = math.min(MAX_FOCUS_FACTOR, acc.weighted_focus / acc.watts)
    end
  end

  -- Refresh crisp glowing beam visuals via LuaRendering
  clear_renders(opt)
  for i = 1, #segments do
    local seg = segments[i]
    local surf = game.surfaces[seg.surface_index]
    if surf and surf.valid then
      local focused = seg.focus >= 2.0
      local base_width = math.max(1.5, math.min(8.0, 1.5 + (seg.watts / 1.0e6) * 1.8))
      local outer_color = focused
        and { r = 0.18, g = 0.92, b = 1.00, a = 0.35 }
        or  { r = 0.20, g = 0.95, b = 0.48, a = 0.35 }
      local core_color = focused
        and { r = 0.65, g = 1.00, b = 1.00, a = 0.92 }
        or  { r = 0.42, g = 1.00, b = 0.62, a = 0.90 }

      local outer = rendering.draw_line{
        color = outer_color,
        width = base_width * 2.2,
        from = seg.from,
        to = seg.to,
        surface = surf,
        draw_on_ground = false
      }
      local core = rendering.draw_line{
        color = core_color,
        width = base_width,
        from = seg.from,
        to = seg.to,
        surface = surf,
        draw_on_ground = false
      }
      opt.render_ids[#opt.render_ids + 1] = outer
      opt.render_ids[#opt.render_ids + 1] = core
    end
  end

  opt.last_segment_count = #segments
  opt.dirty = false

  if stats.bounced_to_receiver and stats.force then
    local ms = bus.modules.milestones
    if ms and ms.trigger then
      ms.trigger(stats.force, "first_optical_bounce")
    end
  end
end

local function apply_receivers(opt, tick, dt_ticks)
  local eff_dt = dt_ticks
  if opt.last_sim_tick ~= nil then
    eff_dt = math.max(0, math.min(120, tick - opt.last_sim_tick))
  end
  opt.last_sim_tick = tick
  local dt_s = eff_dt / 60.0
  local thermal = bus.modules.thermal

  for unit, rec in pairs(opt.receivers) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      opt.receivers[unit] = nil
    else
      local watts = rec.watts or 0
      local focus = rec.focus or 1.0

      if rec.name == "er-optical-absorber" then
        local heat_w = watts * energy.OPTICAL_ABSORBER_EFFICIENCY
        rec.thermal_watts = heat_w
        if heat_w > 0 and dt_s > 0 then
          local joules = heat_w * dt_s
          if thermal and thermal.add_heat_joules then
            thermal.add_heat_joules(ent, joules)
          else
            local cur_t = ent.temperature or 15.0
            local new_t = math.min(ABSORBER_MAX_TEMP, cur_t + (joules / ABSORBER_SPEC_HEAT))
            ent.temperature = new_t
          end
        end

      elseif rec.name == "er-optical-pv" then
        local elec_w = watts * energy.OPTICAL_PV_EFFICIENCY
        rec.electric_watts = elec_w
        ent.power_production = elec_w / 60.0

      elseif rec.name == "er-optical-processor" then
        if watts < PROCESSOR_MIN_W then
          ent.disabled_by_script = true
          ent.local_effect = nil
          ent.custom_status = {
            diode = defines.entity_status_diode.red,
            label = { "er-advanced.op-required", energy.format_watts(watts) }
          }
          rec.speed_mult = 0
          rec.prod_bonus = 0
        else
          local speed_mult = watts / PROCESSOR_BASE_W
          local speed_bonus = math.max(energy.MIN_SPEED_BONUS, math.min(energy.MAX_SPEED_BONUS, speed_mult - 1.0))
          local prod_bonus = (focus >= 2.0) and 0.25 or 0.0
          ent.disabled_by_script = false
          ent.custom_status = nil
          ent.local_effect = {
            speed = speed_bonus,
            productivity = prod_bonus
          }
          rec.speed_mult = speed_mult
          rec.prod_bonus = prod_bonus
        end
      end
    end
  end
end

-- ============================================================================
-- Standard Module Lifecycle
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  local opt = get_opt()
  opt.dirty = true
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local name = entity.name
  local unit = entity.unit_number
  local opt = get_opt()

  if EMITTERS[name] then
    opt.emitters[unit] = {
      entity = entity,
      name = name,
      beam_watts = 0,
      cooled = false
    }
    opt.dirty = true
  elseif NODES[name] then
    opt.nodes[unit] = {
      entity = entity,
      name = name,
      last_in_watts = 0,
      last_out_watts = 0,
      last_focus_out = 1.0
    }
    opt.dirty = true
  elseif RECEIVERS[name] then
    opt.receivers[unit] = {
      entity = entity,
      name = name,
      watts = 0,
      focus = 1.0
    }
    if name == "er-optical-processor" then
      entity.disabled_by_script = true
      entity.custom_status = {
        diode = defines.entity_status_diode.red,
        label = { "er-advanced.op-required", "0 W" }
      }
    end
    opt.dirty = true
  end
end

function M.on_removed(entity, unit_number)
  local opt = get_opt()
  local changed = false
  if opt.emitters[unit_number] then
    opt.emitters[unit_number] = nil
    changed = true
  end
  if opt.nodes[unit_number] then
    opt.nodes[unit_number] = nil
    changed = true
  end
  if opt.receivers[unit_number] then
    opt.receivers[unit_number] = nil
    changed = true
  end
  if changed then
    opt.dirty = true
  end
end

function M.on_rotated(entity, _prev_dir)
  if not (entity and entity.valid) then return end
  local name = entity.name
  if EMITTERS[name] or NODES[name] or RECEIVERS[name] then
    get_opt().dirty = true
  end
end

function M.update(tick, dt_ticks)
  local opt = get_opt()

  -- Detect emitter power / cooling changes and invalid nodes so beams refresh immediately
  if not opt.dirty then
    for unit, rec in pairs(opt.emitters) do
      local ent = rec.entity
      if not (ent and ent.valid) then
        opt.emitters[unit] = nil
        opt.dirty = true
      else
        local beam_w, cooled = get_emitter_output_watts(ent)
        local prev_w = rec.beam_watts or 0
        if (beam_w == 0) ~= (prev_w == 0)
           or math.abs(beam_w - prev_w) > 500.0
           or cooled ~= rec.cooled then
          opt.dirty = true
          break
        end
      end
    end
  end

  if not opt.dirty then
    for unit, rec in pairs(opt.nodes) do
      if not (rec.entity and rec.entity.valid) then
        opt.nodes[unit] = nil
        opt.dirty = true
        break
      end
    end
  end

  if not opt.dirty then
    for unit, rec in pairs(opt.receivers) do
      if not (rec.entity and rec.entity.valid) then
        opt.receivers[unit] = nil
        opt.dirty = true
        break
      end
    end
  end

  if opt.dirty then
    rebuild_beam_graph(opt)
  end

  apply_receivers(opt, tick, dt_ticks)
end

-- ============================================================================
-- Peer APIs, Inspector & Selection Overlay
-- ============================================================================

function M.get_received_beam(unit_number)
  local opt = get_opt()
  local rec = opt.receivers[unit_number]
  if not rec then return 0, 1.0 end
  return rec.watts or 0, rec.focus or 1.0
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-advanced")
  local opt = get_opt()

  local em = opt.emitters[unit_number]
  if em and em.entity and em.entity.valid then
    local watts = em.beam_watts or 0
    local cooled = em.cooled
    local bottlenecks = {}
    if watts <= 0 then
      bottlenecks[1] = T("op-power", "No electric power supplied to laser emitter")
    elseif not cooled then
      bottlenecks[1] = T("op-cool", "Tip: Cool with Cryogenics for 4 MW -> 2.8 MW high-power beam")
    end
    return {
      title = { "entity-name.er-laser-emitter" },
      domain = "optics",
      status_text = watts <= 0 and T("op-off", "Unpowered (0 W)")
        or (cooled and T("op-cooled", "Emitting %s (Cryo Boost)", energy.format_watts(watts))
          or T("op-emitting", "Emitting %s", energy.format_watts(watts))),
      status_level = watts > 0 and "ok" or "error",
      metrics = {
        { label = T("op-output", "Beam Output"), value = energy.format_watts(watts) },
        { label = T("op-efficiency", "Efficiency"), value = T("op-conversion", "70% (Electric -> Optical)") },
        { label = T("op-mode", "Cooling Mode"), value = cooled
          and T("op-boost", "Cryo-Boosted (4 MW)") or T("op-standard", "Standard (2 MW)") },
        { label = T("op-range", "Max Range"), value = T("tiles", "%s tiles", tostring(BASE_BEAM_RANGE)) }
      },
      bottlenecks = bottlenecks
    }
  end

  local node = opt.nodes[unit_number]
  if node and node.entity and node.entity.valid then
    local in_w = node.last_in_watts or 0
    local out_w = node.last_out_watts or 0
    local metrics = {
      { label = T("op-in", "Incoming Beam"), value = energy.format_watts(in_w) },
      { label = T("op-out", "Outgoing Beam"), value = energy.format_watts(out_w) }
    }
    if node.name == "er-optical-mirror" then
      local md = bus.grid.snap_cardinal(node.entity.direction)
      local orient = (md == NORTH or md == SOUTH)
        and T("op-slash", "/ (N<->W, S<->E)") or T("op-backslash", "\\ (N<->E, S<->W)")
      metrics[#metrics + 1] = { label = T("op-mirror", "Mirror Diagonal"), value = orient }
      metrics[#metrics + 1] = { label = T("op-transmission", "Transmission"), value = "98%" }
    elseif node.name == "er-beam-splitter" then
      metrics[#metrics + 1] = { label = T("op-split", "Split Ratio"), value = T("op-split-rule", "50% Straight / 50% CW 90°") }
    elseif node.name == "er-beam-combiner" then
      local dir_names = {
        [NORTH] = T("op-north", "N"), [EAST] = T("op-east", "E"),
        [SOUTH] = T("op-south", "S"), [WEST] = T("op-west", "W")
      }
      local cdir = bus.grid.snap_cardinal(node.entity.direction)
      metrics[#metrics + 1] = {
        label = T("op-combine", "Combine Efficiency"),
        value = T("op-route", "96%% (%s/%s/%s -> %s)", dir_names[bus.grid.rotate_ccw(cdir)],
          dir_names[bus.grid.opposite(cdir)], dir_names[bus.grid.rotate_cw(cdir)], dir_names[cdir])
      }
      metrics[#metrics + 1] = { label = T("op-focus-out", "Output Focus"), value = string.format("%.2fx", node.last_focus_out or 1.0) }
    elseif node.name == "er-focusing-lens" then
      metrics[#metrics + 1] = {
        label = T("op-focus-out", "Output Focus"),
        value = T("op-focus-limit", "%s (max 4.0x)", string.format("%.2fx", node.last_focus_out or 1.0))
      }
      metrics[#metrics + 1] = {
        label = T("op-after-lens", "Post-Lens Range"),
        value = T("op-lens-range", "%s tiles (95%% eff)", tostring(FOCUSED_BEAM_RANGE))
      }
    end
    local status_text, bottlenecks
    if in_w <= 0 then
      status_text = T("op-no-beam", "Idle (No beam)")
      bottlenecks = { T("op-align", "Align a powered Laser Emitter or mirror toward this component") }
    elseif out_w <= 0 then
      status_text = T("op-no-output", "Beam received but no output")
      bottlenecks = { node.name == "er-beam-combiner"
        and T("op-combiner-hint", "Use the sides or rear. Check range and avoid loops.")
        or T("op-range-hint", "Shorten the incoming beam path.") }
    else
      status_text = T("op-passing", "Active (%s)", energy.format_watts(out_w))
    end
    return {
      title = { "entity-name." .. node.name },
      domain = "optics",
      status_text = status_text,
      status_level = out_w > 0 and "ok" or "warn",
      metrics = metrics,
      bottlenecks = bottlenecks or {}
    }
  end

  local recv = opt.receivers[unit_number]
  if recv and recv.entity and recv.entity.valid then
    local watts = recv.watts or 0
    local focus = recv.focus or 1.0
    local bottlenecks = {}
    local metrics = {
      { label = T("op-received", "Received Beam"), value = energy.format_watts(watts) },
      { label = T("op-focus", "Focus Factor"), value = string.format("%.2fx", focus) }
    }
    local status_text = T("op-no-beam", "Idle (No beam)")
    local status_level = watts > 0 and "ok" or "warn"
    local ent = recv.entity
    local S = defines.entity_status

    if recv.name == "er-optical-absorber" then
      local heat_w = recv.thermal_watts or 0
      metrics[#metrics + 1] = { label = T("op-heat", "Thermal Input"), value = energy.format_watts(heat_w) .. " (90%)" }
      metrics[#metrics + 1] = { label = T("op-temperature", "Temperature"), value = energy.format_temp(ent.temperature) }
      if watts > 0 and ent.temperature >= ABSORBER_MAX_TEMP then
        status_text, status_level = T("op-hot", "At thermal limit"), "warn"
        bottlenecks[1] = T("op-hot-hint", "Connect heat pipes to a heat consumer.")
      elseif watts > 0 then
        status_text = T("op-heating", "Heating (%s)", energy.format_watts(heat_w))
      end
    elseif recv.name == "er-optical-pv" then
      local elec_w = recv.electric_watts or 0
      local buffer = ent.electric_buffer_size or 0
      metrics[#metrics + 1] = { label = T("op-electric", "Electric Output"), value = energy.format_watts(elec_w) .. " (65%)" }
      if watts > 0 and buffer > 0 and ent.energy >= buffer then
        status_text, status_level = T("op-full", "Power buffer full"), "warn"
        bottlenecks[1] = T("op-grid", "Connect a load or store the excess power.")
      elseif watts > 0 then
        status_text = T("op-generating", "Generating %s", energy.format_watts(elec_w))
      end
    else -- er-optical-processor
      local status = ent.status
      local prod = string.format("+%.0f%%", (recv.prod_bonus or 0) * 100)
      status_level = "warn"
      if watts < PROCESSOR_MIN_W then
        status_level = "error"
        status_text = T("op-required", "Underpowered (%s / 500 kW)", energy.format_watts(watts))
        bottlenecks[1] = T("op-increase", "Needs >= 500 kW laser beam to operate")
      elseif status == S.full_output then
        status_text = T("output-full", "Output full")
        bottlenecks[1] = T("unload-output", "Remove products from the output.")
      elseif status == S.no_recipe then
        status_text = T("select-recipe", "Select recipe")
      elseif status == S.item_ingredient_shortage or status == S.no_ingredients then
        status_text = T("item-shortage", "Missing ingredients")
      elseif status == S.recipe_not_researched then
        status_text = T("recipe-locked", "Recipe not researched")
      elseif status == S.disabled_by_control_behavior then
        status_text = T("circuit-off", "Disabled by circuit")
      elseif status == S.working then
        local speed = string.format("%.2fx", recv.speed_mult or (watts / PROCESSOR_BASE_W))
        status_level = "ok"
        status_text = (recv.prod_bonus or 0) > 0
          and T("op-boosted", "Working (%s speed, %s prod)", speed, prod)
          or T("op-working", "Working (%s speed)", speed)
        if focus < 2.0 then
          bottlenecks[1] = T("op-lens", "Tip: Place a Focusing Lens inline for >= 2.0x focus (+25% productivity)")
        end
      else
        status_text = T("paused", "Paused")
      end
      metrics[#metrics + 1] = { label = T("multiplier", "Speed Multiplier"), value = string.format("%.2fx", recv.speed_mult or 0) }
      metrics[#metrics + 1] = { label = T("op-productivity", "Focus Productivity"), value = prod }
    end

    return {
      title = { "entity-name." .. recv.name },
      domain = "optics",
      status_text = status_text,
      status_level = status_level,
      metrics = metrics,
      bottlenecks = bottlenecks
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  local name = entity.name
  if not (EMITTERS[name] or NODES[name]) then return nil end

  local p = entity.position
  local dir = bus.grid.snap_cardinal(entity.direction)
  local v = bus.grid.dir_vector(dir)
  local color = { r = 0.35, g = 1.0, b = 0.58, a = 0.75 }

  if name == "er-laser-emitter" then
    return {
      {
        type = "line",
        from = { x = p.x + v.x * 1.25, y = p.y + v.y * 1.25 },
        to = { x = p.x + v.x * BASE_BEAM_RANGE, y = p.y + v.y * BASE_BEAM_RANGE },
        color = color,
        width = 2.0
      }
    }
  elseif name == "er-optical-mirror" then
    local slash = (dir == NORTH or dir == SOUTH)
    local from = slash and { x = p.x - 0.45, y = p.y + 0.45 } or { x = p.x - 0.45, y = p.y - 0.45 }
    local to   = slash and { x = p.x + 0.45, y = p.y - 0.45 } or { x = p.x + 0.45, y = p.y + 0.45 }
    return {
      { type = "line", from = from, to = to, color = color, width = 3.5 }
    }
  elseif name == "er-beam-splitter" then
    local node = entity.unit_number and get_opt().nodes[entity.unit_number]
    if not (node and node.exits) then return nil end
    local lines = {}
    for _, heading in ipairs(bus.grid.CARDINALS) do
      if node.exits[heading] then
        local d = bus.grid.dir_vector(heading)
        lines[#lines + 1] = {
          type = "line", from = p, to = { x = p.x + d.x, y = p.y + d.y },
          color = color, width = 2.5, draw_on_ground = false
        }
      end
    end
    return lines
  elseif name == "er-beam-combiner" then
    return {
      {
        type = "line",
        from = { x = p.x, y = p.y },
        to = { x = p.x + v.x * 8, y = p.y + v.y * 8 },
        color = color,
        width = 2.5
      }
    }
  elseif name == "er-focusing-lens" then
    return {
      {
        type = "circle",
        target = { x = p.x, y = p.y },
        radius = 0.65,
        color = { r = 0.35, g = 0.98, b = 1.0, a = 0.8 },
        width = 2.0
      }
    }
  end

  return nil
end

return M
