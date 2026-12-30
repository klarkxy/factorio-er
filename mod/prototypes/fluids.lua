-- Engineering Revolution: Custom Fluids (5 restrained industrial fluids)
-- Continuous-temperature thermal/cryo coolant (-100°C to +1000°C), molten metals, and reflux vapor.

local gfx = require("prototypes.sounds_and_sprites")

data:extend({
  {
    type = "fluid",
    name = "er-molten-iron",
    subgroup = "er-fluids",
    order = "a[er-molten-iron]",
    icons = gfx.icons("er-molten-iron", "fluids"),
    default_temperature = 1500,
    max_temperature = 1600,
    heat_capacity = "1kJ",
    base_color = { r = 0.95, g = 0.35, b = 0.10 },
    flow_color = { r = 1.00, g = 0.62, b = 0.25 },
    auto_barrel = false
  },
  {
    type = "fluid",
    name = "er-molten-copper",
    subgroup = "er-fluids",
    order = "b[er-molten-copper]",
    icons = gfx.icons("er-molten-copper", "fluids"),
    default_temperature = 1100,
    max_temperature = 1200,
    heat_capacity = "1kJ",
    base_color = { r = 0.95, g = 0.55, b = 0.20 },
    flow_color = { r = 1.00, g = 0.78, b = 0.42 },
    auto_barrel = false
  },
  {
    type = "fluid",
    name = "er-molten-steel",
    subgroup = "er-fluids",
    order = "c[er-molten-steel]",
    icons = gfx.icons("er-molten-steel", "fluids"),
    default_temperature = 1600,
    max_temperature = 1700,
    heat_capacity = "1kJ",
    base_color = { r = 0.95, g = 0.85, b = 0.65 },
    flow_color = { r = 1.00, g = 0.96, b = 0.82 },
    auto_barrel = false
  },
  {
    -- Single continuous-temperature cryogenic & thermal transfer medium (-100°C..1000°C).
    -- In Factorio 2.1, default_temperature acts as minimum valid temperature.
    type = "fluid",
    name = "er-thermal-coolant",
    subgroup = "er-fluids",
    order = "d[er-thermal-coolant]",
    icons = gfx.icons("er-thermal-coolant", "fluids"),
    default_temperature = -100,
    max_temperature = 1000,
    heat_capacity = "2kJ",
    base_color = { r = 0.20, g = 0.85, b = 0.95 },
    flow_color = { r = 0.55, g = 0.95, b = 1.00 },
    auto_barrel = true
  },
  {
    type = "fluid",
    name = "er-reflux-vapor",
    subgroup = "er-fluids",
    order = "e[er-reflux-vapor]",
    icons = gfx.icons("er-reflux-vapor", "fluids"),
    default_temperature = 200,
    max_temperature = 400,
    gas_temperature = 200,
    heat_capacity = "500J",
    base_color = { r = 0.90, g = 0.85, b = 0.45 },
    flow_color = { r = 0.98, g = 0.95, b = 0.70 },
    auto_barrel = false
  }
})

-- Coal Gas (oil-free hydrocarbon synthesis & chemical multi-route carrier, #24/#26)
if not (data.raw.fluid and data.raw.fluid["er-coal-gas"]) then
  data:extend({
    {
      type = "fluid",
      name = "er-coal-gas",
      subgroup = "er-fluids",
      order = "f[er-coal-gas]",
      icons = gfx.icons("er-coal-gas", "fluids"),
      default_temperature = 25,
      max_temperature = 500,
      gas_temperature = 25,
      heat_capacity = "500J",
      base_color = { r = 0.62, g = 0.54, b = 0.28 },
      flow_color = { r = 0.88, g = 0.78, b = 0.42 },
      auto_barrel = false
    }
  })
end
