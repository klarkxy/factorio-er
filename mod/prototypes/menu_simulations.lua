-- Menu simulations use ordinary entities, recipes and runtime control scripts.
-- Keep the existing opt-in coexistence with the base game and other mods.
local defaults = data.raw["utility-constants"]["default"]
local replace = settings.startup["er-replace-menu-simulations"]
if not replace or replace.value or not defaults.main_menu_simulations then
  defaults.main_menu_simulations = {}
  defaults.main_menu_background_image_location = "__engineering-revolution__/graphics/main-menu-background.jpg"
end
local scenes = defaults.main_menu_simulations

local function scene(name, warmup, seconds, cx, cy, dx, dy)
  local length = seconds * 60
  scenes["er_" .. name] = {
    generate_map = true, checkboard = false,
    mods = {"engineering-revolution"},
    init_file = "__engineering-revolution__/menu-simulations/sim_" .. name .. ".lua",
    init_update_count = warmup,
    length = length,
    volume_modifier = 0.36,
    mute_alert_sounds = true,
    mute_wind_sounds = true,
    -- Use a slow, closed sweep. The busy machinery stays to either side
    -- of the menu, even at the two extremes of the camera movement.
    update = string.format([[
      if game.simulation then
        local t = ((game.tick - %d) %% %d) / %d * 2 * math.pi
        game.simulation.camera_position = {
          %.2f + %.2f * math.sin(t),
          %.2f + %.2f * (1 - math.cos(t))
        }
      end
    ]], warmup, length, length, cx, dx, cy, dy)
  }
end

scene("wind",                 240, 22, 0, 0, 0.10,  0.65)
scene("early_steam",          300, 22, 0, 1, 0.50, -0.50)
-- Optical beamlines, blast metallurgy, nuclear fission/fusion & cryogenics across wide flanks.
scene("optics_megastructure", 300, 24, 0, 0, 0.35,  0.45)
-- Warm up to integration, then tilt up as the pad opens and the rocket rises.
scene("launch",               840, 23, 0, 0, 0.00, -1.25)
