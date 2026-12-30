-- Mechanical feedback is a read-only consumer of the last simulation step.
-- The engine advances every animation between samples. Lamps are Alt-only.
local M = {}
local bus
local S = defines.entity_status

-- Offsets from the centre of the original artwork (64 px per tile). Directional
-- variants move the pipe/shaft connections, not the chassis or the wheel hubs.
local function mount(kind, lamp_x, lamp_y, animation, x, y, frames)
  return {
    kind = kind, lens = { lamp_x / 64, lamp_y / 64 },
    animation = animation and ("er-motion-" .. animation),
    hub = animation and { x / 64, y / 64 }, frames = frames
  }
end

-- Pilot entities with real Blender 5.2 mechanism animations (`er-waterwheel`,
-- `er-mechanical-assembler`, `er-mechanical-drill`) mount Alt-only status diodes
-- with zero legacy static-glint overlays (#29 / #003 / #009).
local machines = {
  ["er-waterwheel"]           = mount("water",     38,  62),
  ["er-flywheel"]             = mount("flywheel",  34,  60, "rim",      -1,  -1, 32),
  ["er-steam-engine"]         = mount("steam",    -55,  66, "pinion",   40,  14, 16),
  ["er-mechanical-assembler"] = mount("machine",   55,  55),
  ["er-mechanical-drill"]     = mount("machine",  -59,  62),
  ["er-rolling-mill"]         = mount("machine",   44,  47, "roller",  -35, -65, 16),
  ["er-blower"]               = mount("blower",     0,  40, "impeller",  4,  -2, 24),
  ["er-electric-fan"]         = mount("fan",       32,  31, "impeller",  0,  -3, 24),
  ["er-generator"]            = mount("generator", 45,  59),
  ["er-electric-motor"]       = mount("motor",    -48,  62)
}

local RUN, WAIT, STOP = "er-motion-running", "er-motion-waiting", "er-motion-starved"

local function condition(er, unit, e, kind)
  local mech = er.mechanical
  if kind == "machine" or kind == "blower" then
    local work = mech.machine_state[unit]
    if not (work and work.ready) then return WAIT end
    local rpm = work.rpm or 0
    if kind == "machine" then
      local status = e.status
      if rpm > 0 and status == S.working then return RUN, rpm end
      -- Only a ready load stalled by the shaft controller is short of power.
      -- Missing inputs, no recipe, full output and circuit stops are standby.
      if rpm <= 0 and status == S.disabled_by_script then return STOP end
      return WAIT
    end
    if rpm <= 0 then return STOP end
    local blower = er.pneumatic.blowers[unit]
    if blower and blower.last_strength > 0 then return RUN, rpm end
    return WAIT
  elseif kind == "fan" then
    local fan = er.pneumatic.blowers[unit]
    if not fan or e.disabled_by_control_behavior then return WAIT end
    if fan.last_powered then return RUN, 120 end
    return STOP
  elseif kind == "motor" then
    local motor = er.power.motors[unit]
    if not motor or e.disabled_by_control_behavior or motor.last_standby then return WAIT end
    return motor.last_rpm_out > 0 and RUN or STOP
  elseif kind == "generator" then
    local gen = er.power.generators[unit]
    if not gen or gen.last_demand_w <= 0 then return WAIT end
    return gen.last_prod_w > 0 and RUN or STOP
  end

  local node = mech.nodes[unit]
  if not node then return WAIT end
  if kind == "flywheel" then
    local rate = math.abs(node.last_delta_rpm or 0)
    if rate > 0.1 then return RUN, rate end
    if (node.stored_joules or 0) > 1000 and (node.sub_rpm or 0) > 0.5 then
      return RUN, node.sub_rpm
    end
  elseif (node.last_rpm_out or 0) > 0 then
    return RUN, node.last_rpm_out
  elseif kind == "steam" and (node.potential_tau or node.potential_rpm or 0) <= 0 then
    return STOP
  end
  return WAIT
end

local function destroy(record)
  local lamp, mark = record.lamp, record.mark
  if lamp and lamp.valid then lamp.destroy() end
  if mark and mark.valid then mark.destroy() end
end

local function refresh(er, unit, record, audit)
  local e = record.entity
  local spec = machines[record.name]
  local state, rpm = condition(er, unit, e, spec.kind)
  -- Check the retained render handles on changes and once every two
  -- seconds per unit. Explicit removals and invalid targets are always
  -- handled immediately, independently of this repair pass.
  if record.state == state and record.rpm == rpm and unit % 4 ~= audit then return end
  record.rpm = rpm
  local lamp = record.lamp
  if not (lamp and lamp.valid) then
    record.lamp = rendering.draw_sprite{
      sprite = state, target = { entity = e, offset = spec.lens },
      surface = e.surface, forces = { e.force }, render_layer = "higher-object-above",
      only_in_alt_mode = true, light_mode = "glow"
    }
  elseif state ~= record.state then
    lamp.sprite = state
  end
  record.state = state

  if not spec.animation then return end
  local mark = record.mark
  if not rpm then
    if record.speed and mark and mark.valid then
      mark.animation_speed = 0
      mark.visible = false
    end
    record.speed = nil
    return
  end

  -- A few speed bands keep the marks legible under heavy load and prevent
  -- rapid spinning or repeated property writes on a fluctuating shaft.
  local band = math.max(2, math.min(10, math.floor(5 * math.sqrt(rpm / 60) + 0.5)))
  local speed = spec.frames * band / 600
  if not (mark and mark.valid) then
    record.mark = rendering.draw_animation{
      animation = spec.animation, animation_speed = speed,
      animation_offset = (unit * 13) % spec.frames,
      target = { entity = e, offset = spec.hub }, surface = e.surface,
      forces = { e.force }, render_layer = "higher-object-above"
    }
  elseif speed ~= record.speed then
    mark.animation_speed = speed
    if not record.speed then mark.visible = true end
  end
  record.speed = speed
end

function M.bind(runtime_bus)
  bus = runtime_bus
  local book = bus.modules.milestones
  if book and book.register_guide_page then
    book.register_guide_page{
      id = "motion", sprite = "item/er-flywheel",
      title = { "er-motion.title" }, diagram = { "er-motion.diagram" },
      build = { "er-motion.build" }, check = { "er-motion.check" }
    }
  end
end

function M.on_built(entity)
  if not (entity and entity.valid and machines[entity.name]) then return end
  local unit = entity.unit_number
  if not unit then return end
  local er = bus.storage.get()
  if not er.motion then M.on_init() end
  local records = er.motion
  local old = records[unit]
  if old and old.entity == entity and old.surface == entity.surface_index then return end
  if old then destroy(old) end
  -- Defer drawing until the first sample, after all domains have registered.
  records[unit] = { name = entity.name, entity = entity, surface = entity.surface_index }
end

function M.on_removed(_, unit)
  local records = bus.storage.get().motion
  if records and records[unit] then
    destroy(records[unit])
    records[unit] = nil
  end
end

-- The registry also dispatches script-raised teleports here. Entity targets
-- follow a move on the same surface automatically.
function M.on_rotated(entity)
  M.on_built(entity)
end

local function setup()
  local er = bus.storage.get()
  if er.motion then
    for _, record in pairs(er.motion) do destroy(record) end
  end
  er.motion = {}
  -- Existing entries are skipped by the registry's subsequent world rescan.
  for _, entry in pairs(er.entities) do M.on_built(entry.entity) end
end

M.on_init = setup
M.on_configuration_changed = setup

function M.update(tick, _dt_ticks)
  local er = bus.storage.get()
  if not er.motion then setup() end
  local audit = math.floor(tick / 30) % 4
  for unit, record in pairs(er.motion) do
    if record.entity.valid then
      refresh(er, unit, record, audit)
    else
      destroy(record)
      er.motion[unit] = nil
    end
  end
end

function M.get_debug_snapshot(unit_number)
  local er = bus and bus.storage.get()
  local rec = er and er.motion and er.motion[unit_number]
  if not rec then return nil end
  return {
    name = rec.name,
    state = rec.state,
    rpm = rec.rpm,
    has_alt_lamp = (rec.lamp ~= nil and rec.lamp.valid),
    has_glint_mark = (rec.mark ~= nil and rec.mark.valid)
  }
end

return M
