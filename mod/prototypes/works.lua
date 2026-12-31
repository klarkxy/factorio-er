-- Native crafting layers and retained shaft rotors share the same model origin.
-- Keep one motion sheet for all views. The fixed sockets are below its envelope.
local models = require("prototypes.works_data")
local M = {}
local root = "__engineering-revolution__/graphics/works/"
local views = { north="n", east="e", south="s", west="w" }

local function file(id, key)
  return root .. id:sub(4) .. "/" .. key .. ".png"
end

function M.icon(id)
  if id == "er-shaft" then id = "er-shaft-10" end
  if id == "er-mechanical-inserter" then return nil end
  if models[id] then return {{ icon=file(id, "icon"), icon_size=64 }} end
end

local function sprite(id, key, shape)
  local size = models[id].size
  return {
    filename=file(id, key), priority="high", scale=0.5,
    width=shape and shape[1] or size, height=shape and shape[2] or size,
    shift=shape and {shape[3]/64, shape[4]/64} or nil
  }
end

local function mechanism(id, key, speed, parked)
  local def = models[id]
  local layer = sprite(id, key, def[key])
  if key == "shade" then layer.draw_as_shadow = true end
  if not parked then
    layer.frame_count, layer.line_length, layer.animation_speed = def.frames, 8, speed
  end
  return layer
end

local function view(id, suffix, mode, speed)
  local def = models[id]
  local key = def.variants == 1 and "n" or suffix
  if def.variants == 2 then key = (key == "n" or key == "s") and "n" or "e" end
  local base = sprite(id, "base-" .. key)
  local shadow = sprite(id, "shadow-" .. key)
  shadow.draw_as_shadow = true
  local layers = { base, shadow }
  if mode == "run" then
    base.repeat_count, shadow.repeat_count = def.frames, def.frames
    base.animation_speed, shadow.animation_speed = speed, speed
  end
  if mode then
    layers[3] = mechanism(id, "motion", speed, mode == "park")
    if def.shade then layers[4] = mechanism(id, "shade", speed, mode == "park") end
  end
  return {layers=layers}
end

function M.still(id, tint)
  local drawing = view(id, "n")
  drawing.layers[1].tint = tint
  return drawing
end

function M.still_dir(id, suffix)
  return view(id, suffix or "n")
end

function M.anim_view(id, suffix, speed)
  return view(id, suffix or "n", "run", speed or .45)
end

function M.motion_anim(id, speed)
  return mechanism(id, "motion", speed or .45)
end

function M.rotated_still(id, direction_count)
  local drawing = view(id, "n")
  for _, layer in ipairs(drawing.layers) do
    layer.direction_count = direction_count or 1
  end
  return drawing
end

function M.rotated_motion(id)
  local def = models[id]
  local mot = sprite(id, "motion", def.motion)
  mot.direction_count = def.frames
  mot.line_length = 8
  return { layers = { mot } }
end

function M.picture(id)
  local sides = {}
  for dir, suffix in pairs(views) do sides[dir] = view(id, suffix) end
  return sides
end

function M.machine(id, speed, hide_when_idle)
  local sides = {}
  for dir, suffix in pairs(views) do sides[dir] = view(id, suffix, "run", speed or .45) end
  local idle
  if hide_when_idle then
    idle = M.picture(id)
    for _, drawing in pairs(idle) do
      for _, layer in ipairs(drawing.layers) do
        layer.repeat_count, layer.animation_speed = models[id].frames, speed or .45
      end
    end
  end
  return {animation=sides, idle_animation=idle}
end

function M.lab(id, active)
  return view(id, "n", active and "run" or "park", .32)
end

function M.burner(id)
  local layer = mechanism(id, "motion", .53)
  layer.draw_as_glow = true
  return layer
end

function M.boiler(id)
  local sides = {}
  for dir, suffix in pairs(views) do
    sides[dir] = {structure=view(id, suffix), fire=mechanism(id, "motion", .38)}
  end
  return sides
end

function M.rotor(id, name)
  local layers = { mechanism(id, "motion", 1) }
  if models[id].shade then layers[2] = mechanism(id, "shade", 1) end
  return { type="animation", name=name, layers=layers }
end

return M
