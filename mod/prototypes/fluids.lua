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
  },
  {
    type = "fluid",
    name = "er-natural-gas",
    subgroup = "er-fluids",
    order = "f[er-natural-gas]",
    icons = {
      {
        icon = "__base__/graphics/icons/fluid/petroleum-gas.png",
        icon_size = 64,
        tint = { r = 0.96, g = 0.88, b = 0.42, a = 1.0 }
      }
    },
    default_temperature = 15,
    max_temperature = 500,
    gas_temperature = 15,
    heat_capacity = "1kJ",
    fuel_value = "1.2MJ",
    base_color = { r = 0.88, g = 0.80, b = 0.30 },
    flow_color = { r = 0.98, g = 0.94, b = 0.58 },
    auto_barrel = false
  },
  {
    type = "fluid",
    name = "er-subterranean-brine",
    subgroup = "er-fluids",
    order = "g[er-subterranean-brine]",
    icons = {
      {
        icon = "__base__/graphics/icons/fluid/water.png",
        icon_size = 64,
        tint = { r = 0.52, g = 0.92, b = 0.82, a = 1.0 }
      },
      {
        icon = "__base__/graphics/icons/stone.png",
        icon_size = 64,
        scale = 0.26,
        shift = { 8, 8 },
        tint = { r = 0.88, g = 0.98, b = 0.95, a = 0.95 }
      }
    },
    default_temperature = 15,
    max_temperature = 200,
    heat_capacity = "2kJ",
    base_color = { r = 0.36, g = 0.78, b = 0.70 },
    flow_color = { r = 0.68, g = 0.96, b = 0.90 },
    auto_barrel = false
  },
  {
    -- Hidden virtual mechanical transmission medium for C++ fluid-segment pass-through inserters
    -- and underground shaft pairing (connection_category = "er-shaft", isolated from fluid pipes).
    type = "fluid",
    name = "er-mech-drive",
    subgroup = "er-fluids",
    order = "z[er-mech-drive]",
    icon = "__engineering-revolution__/graphics/icons/er-mech-drive.png",
    icon_size = 64,
    default_temperature = 0,
    max_temperature = 240,
    heat_capacity = "1kJ",
    base_color = { r = 0.55, g = 0.58, b = 0.62 },
    flow_color = { r = 0.78, g = 0.82, b = 0.86 },
    auto_barrel = false,
    hidden = true,
    hidden_in_factoriopedia = true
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

-- Industrial Liquid Byproducts (#26: Industrial Wastewater & Acid Leach Effluent)
data:extend({
  {
    type = "fluid",
    name = "er-wastewater",
    subgroup = "er-fluids",
    order = "h[er-wastewater]",
    icons = gfx.icons("er-wastewater", "fluids"),
    default_temperature = 15,
    max_temperature = 200,
    heat_capacity = "2kJ",
    base_color = { r = 0.38, g = 0.46, b = 0.28 },
    flow_color = { r = 0.62, g = 0.72, b = 0.46 },
    auto_barrel = false
  },
  {
    type = "fluid",
    name = "er-acid-effluent",
    subgroup = "er-fluids",
    order = "i[er-acid-effluent]",
    icons = gfx.icons("er-acid-effluent", "fluids"),
    default_temperature = 15,
    max_temperature = 200,
    heat_capacity = "2kJ",
    base_color = { r = 0.54, g = 0.62, b = 0.18 },
    flow_color = { r = 0.78, g = 0.88, b = 0.34 },
    auto_barrel = false
  },
  {
    -- Conditioned Bipropellant for Modular Heavy Launch Pad (#38)
    type = "fluid",
    name = "er-conditioned-propellant",
    subgroup = "er-fluids",
    order = "j[er-conditioned-propellant]",
    icons = gfx.icons("er-conditioned-propellant", "fluids"),
    default_temperature = -40,
    max_temperature = 100,
    heat_capacity = "1.5kJ",
    base_color = { r = 0.22, g = 0.72, b = 0.96 },
    flow_color = { r = 0.65, g = 0.92, b = 1.00 },
    auto_barrel = false
  }
})
