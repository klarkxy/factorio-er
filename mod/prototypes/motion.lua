-- Native running marks. All texture samples are small patches of this mod's
-- own machinery, including the transparent upper-left corner. The engine
-- advances the animation; Lua only has to start, pause or change its speed.
local root = "__engineering-revolution__/graphics/entity/"
local metal = root .. "er-rolling-mill-n.png"
local silver = root .. "er-electric-fan-n.png"
local brass = root .. "er-waterwheel-n.png"

local function patch(file, x, y)
  return { filename = file, x = x, y = y, width_in_frames = 1, height_in_frames = 1 }
end

-- A reflected edge travels around the rim. Reuse the same three samples in
-- each layer and stagger their frame sequences. The return glint is dimmer.
local function rotor(name, steps, rx, ry, size, shade_base)
  local layers = {}
  for i = 0, steps - 1 do
    local angle = 2 * math.pi * i / steps
    local x, y = math.sin(angle), -math.cos(angle)
    local strength = shade_base and y > 0.55 and 0.15 or 0.52
    local sequence = {}
    for frame = 0, steps - 1 do
      local phase = (frame - i) % steps
      sequence[frame + 1] = phase == 0 and 3 or ((phase == 1 or phase == steps / 2) and 2 or 1)
    end
    layers[#layers + 1] = {
      width = size, height = size, scale = 0.5,
      shift = { rx * x / 64, ry * y / 64 },
      frame_count = 3, frame_sequence = sequence,
      stripes = { patch(brass, 0, 0), patch(brass, 102, 85), patch(metal, 62 - math.floor(size / 2), 100 - math.floor(size / 2)) },
      tint = { strength, strength * 0.82, strength * 0.55, 1 },
      blend_mode = "additive"
    }
  end
  return { type = "animation", name = "er-motion-" .. name, layers = layers }
end

-- The little lens is recessed in a bronze socket. Different silhouettes
-- distinguish running, waiting and missing power even without colour.
local function lamp(name, width, height, colour)
  return {
    type = "sprite", name = "er-motion-" .. name,
    layers = {
      { filename = brass, x = 98, y = 81, width = 16, height = 16, scale = 0.5, tint = { 0.65, 0.62, 0.58, 1 } },
      { filename = silver, x = 35, y = 59, width = width, height = height,
        tint = colour, draw_as_glow = true },
      { filename = metal, x = 61, y = 98, width = 3, height = 1,
        scale = 0.5, shift = { 0, (1 - height) / 64 }, tint = { 0.16, 0.16, 0.15, 1 }, blend_mode = "additive" }
    }
  }
end

local works = require("prototypes.works")

data:extend{
  rotor("rim", 32, 39, 39, 8),
  rotor("impeller", 24, 25, 25, 7),
  rotor("pinion", 16, 12, 12, 5),
  rotor("roller", 16, 12, 5, 5),
  lamp("running", 4, 4, { 0.18, 0.92, 0.54, 1 }),
  lamp("waiting", 5, 2, { 0.98, 0.66, 0.18, 1 }),
  lamp("starved", 3, 6, { 1.0, 0.25, 0.14, 1 }),
  works.rotor("er-particle-injector", "er-particle-injector-rotor"),
  works.rotor("er-accelerator-cavity", "er-accelerator-cavity-rotor"),
  works.rotor("er-laser-emitter", "er-laser-emitter-rotor")
}
