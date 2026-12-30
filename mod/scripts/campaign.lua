-- Keep the ordinary crash site, enemy settings and starter inventory. In
-- freeplay, the first ground commissioning run is the victory condition.
local M = {}

local function setup()
  local freeplay = remote.interfaces.freeplay
  if not freeplay then return end
  if freeplay.set_custom_intro_message then
    local current = freeplay.get_custom_intro_message and remote.call("freeplay", "get_custom_intro_message")
    if not current or (type(current) == "table" and current[1] == "er-campaign.intro") then
      remote.call("freeplay", "set_custom_intro_message", { "er-campaign.intro" })
    end
  end
  for _, name in ipairs({"silo_script", "space_finish_script"}) do
    local iface = remote.interfaces[name]
    if iface and iface.set_no_victory then remote.call(name, "set_no_victory", true) end
  end
  game.set_win_ending_info{
    image_path = "__engineering-revolution__/graphics/ground-victory.png",
    title = {"er-campaign.victory"},
    message = {"er-campaign.report"},
    bullet_points = { {"er-campaign.next-tiers"}, {"er-campaign.next-field"}, {"er-campaign.next-factory"} },
    final_message = {"er-campaign.continue"}
  }
end

M.on_init = setup
M.on_configuration_changed = setup

return M
