-- Mechanical feedback is a read-only consumer of the last simulation step.
-- The engine advances every animation between samples. Lamps are Alt-only.
local M = {}
local bus
local S = defines.entity_status
local links = require("scripts.util.launch_links")

-- The client draws the moving assemblies. Alt-mode lamps are a separate
-- diagnostic channel. Only the powered dish and standalone fan need a motor
-- outside the native crafting animations and the shaft simulation.
local function mount(kind, lamp_x, lamp_y)
  return { kind=kind, lens={lamp_x/64, lamp_y/64} }
end

local machines = {
  ["er-launch-control-station"] = mount("station", 43, 56),
  ["er-waterwheel"]           = mount("water",     38,  62),
  ["er-flywheel"]             = mount("flywheel",  34,  60),
  ["er-steam-engine"]         = mount("steam",    -55,  66),
  ["er-mechanical-assembler"] = mount("machine",   55,  55),
  ["er-mechanical-drill"]     = mount("machine",  -59,  62),
  ["er-crusher-screener"]     = mount("machine",   50,  58),
  ["er-scrap-recycler"]       = mount("machine",   50,  58),
  ["er-precision-lathe"]      = mount("machine",   50,  58),
  ["er-rolling-mill"]         = mount("machine",   44,  47),
  ["er-blower"]               = mount("blower",     0,  40),
  ["er-electric-fan"]         = mount("fan",       32,  31),
  ["er-generator"]            = mount("generator", 45,  59),
  ["er-electric-motor"]       = mount("motor",    -48,  62),
  ["er-particle-injector"]    = mount("eei_rotor", 46,  54),
  ["er-accelerator-cavity"]   = mount("eei_rotor", 46,  54),
  ["er-laser-emitter"]        = mount("eei_rotor", 46,  54)
}

local EEI_ROTORS = {
  ["er-particle-injector"]  = { anim = "er-particle-injector-rotor",  frames = 24, speed = 0.48 },
  ["er-accelerator-cavity"] = { anim = "er-accelerator-cavity-rotor", frames = 24, speed = 0.50 },
  ["er-laser-emitter"]      = { anim = "er-laser-emitter-rotor",      frames = 24, speed = 0.44 }
}

local RUN, WAIT, STOP = "er-motion-running", "er-motion-waiting", "er-motion-starved"

local function condition(er, unit, e, kind)
  local mech = er.mechanical
  if kind == "station" then
    if not links.powered(e) then return STOP end
    if links.held(e) or e.disabled_by_script then return WAIT end
    return RUN, 60
  elseif kind == "machine" or kind == "blower" then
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
  elseif kind == "eei_rotor" then
    if e.disabled_by_script or e.disabled_by_control_behavior then return WAIT end
    return (e.energy or 0) > 0 and RUN or STOP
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
  if record.mechanism and record.mechanism.valid then record.mechanism.destroy() end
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

  if spec.kind == "station" or spec.kind == "fan" or spec.kind == "eei_rotor" then
    local eei = EEI_ROTORS[record.name]
    local station = spec.kind == "station"
    local frames = eei and eei.frames or (station and 48 or 24)
    local anim_name = eei and eei.anim or (station and "er-range-dish" or "er-electric-fan-rotor")
    local run_speed = eei and eei.speed or (station and .31 or .79)
    -- Hold the last visible azimuth on a power cut, then resume at that angle.
    local speed = state == RUN and run_speed or 0
    local rotor = record.mechanism
    if not (rotor and rotor.valid) then
      record.mechanism = rendering.draw_animation{
        animation=anim_name, target=e, surface=e.surface, render_layer="object",
        animation_offset=unit % frames, animation_speed=speed
      }
    elseif math.abs(rotor.animation_speed - speed) > .0001 then
      rotor.animation_offset = (rotor.animation_offset + game.tick * (rotor.animation_speed - speed)) % frames
      rotor.animation_speed = speed
    end
    return
  end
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
  local record = { name = entity.name, entity = entity, surface = entity.surface_index }
  records[unit] = record
  -- The radio dish, fan blades and powered EEI rotors are part of the silhouette even at rest.
  local kind = machines[record.name].kind
  if kind == "station" or kind == "fan" or kind == "eei_rotor" then refresh(er, unit, record, -1) end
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
