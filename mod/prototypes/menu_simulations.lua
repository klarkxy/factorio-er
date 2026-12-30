-- Engineering Revolution: Live Factorio 2.1.28 Main Menu Simulations
-- Uses generate_map = true + mods = { "engineering-revolution" } + self-contained init_file scripts
-- so all 3 live factory scenes render at 60 FPS with zero binary .zip saves in the repository.

local uc = data.raw["utility-constants"] and data.raw["utility-constants"]["default"]
if not uc then return end

local replace_setting = settings.startup["er-replace-menu-simulations"]
local replace_existing = (replace_setting == nil) or (replace_setting.value == true)

if replace_existing or not uc.main_menu_simulations then
  uc.main_menu_simulations = {}
end

local sims = uc.main_menu_simulations

local function make_pan_update(cx, cy, amp_x, amp_y, period_ticks)
  return string.format([[
    if game.simulation then
      local t = (game.tick %% %d) / %d * 6.2831853
      game.simulation.camera_position = {
        %.3f + math.sin(t) * %.3f,
        %.3f + math.cos(t * 0.5) * %.3f
      }
    end
  ]], period_ticks, period_ticks, cx, amp_x, cy, amp_y)
end

sims.er_early_steam_loop = {
  checkboard = false,
  generate_map = true,
  mods = { "engineering-revolution" },
  init_file = "__engineering-revolution__/menu-simulations/sim_early_steam.lua",
  init_update_count = 360,
  length = 60 * 16,
  volume_modifier = 0.5,
  mute_alert_sounds = true,
  mute_wind_sounds = true,
  update = make_pan_update(1.0, 0.5, 4.5, 1.2, 60 * 16)
}

sims.er_metallurgy_cryo = {
  checkboard = false,
  generate_map = true,
  mods = { "engineering-revolution" },
  init_file = "__engineering-revolution__/menu-simulations/sim_metallurgy_cryo.lua",
  init_update_count = 360,
  length = 60 * 16,
  volume_modifier = 0.5,
  mute_alert_sounds = true,
  mute_wind_sounds = true,
  update = make_pan_update(1.0, 0.0, 5.5, 1.0, 60 * 16)
}

sims.er_optics_particle_ring = {
  checkboard = false,
  generate_map = true,
  mods = { "engineering-revolution" },
  init_file = "__engineering-revolution__/menu-simulations/sim_optics_accelerator.lua",
  init_update_count = 360,
  length = 60 * 18,
  volume_modifier = 0.5,
  mute_alert_sounds = true,
  mute_wind_sounds = true,
  update = make_pan_update(0.0, -1.5, 5.5, 1.2, 60 * 18)
}
