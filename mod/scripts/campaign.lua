-- Freeplay Opening & Crash-Wreckage Contract:
--   1. Starting inventory supplies a minimal mechanical-thermal starter kit (1x windmill, 6x shaft,
--      1x mechanical drill, 1x firebox, 2x heat pipes, 1x basic smelter) so players can start mining
--      and smelting cleanly without dismantling the wreck.
--      equipment.lua equips er-starter-suit + 4x solar + pre-charged 20 MJ battery + er-starter-roboport
--      + 10 construction bots + 10 repair packs.
--   2. Crash-site spaceship & debris wrecks remain strictly passive salvageable containers
--      (zero power, crafting, charging, or repair functions; keeping the ship untouched as a monument is 100% viable).
local M = {}

local CREATED_ITEMS = {
  ["pistol"] = 1,
  ["firearm-magazine"] = 10,
  ["er-windmill"] = 1,
  ["er-shaft"] = 6,
  ["er-mechanical-drill"] = 1,
  ["er-firebox"] = 1,
  ["er-heat-pipe"] = 2,
  ["er-basic-smelter"] = 1
}

local RESPAWN_ITEMS = {
  ["pistol"] = 1,
  ["firearm-magazine"] = 10
}

-- 5 distinct item stacks fit cleanly inside `crash-site-spaceship` (`inventory_size = 5`).
local SHIP_SALVAGE_ITEMS = {
  ["er-shaft"] = 12,
  ["er-heat-pipe"] = 8,
  ["iron-gear-wheel"] = 10,
  ["electronic-circuit"] = 6,
  ["repair-pack"] = 4
}

-- 2 distinct bulk metal stacks distribute cleanly across the 5 passive debris wreck containers (`7` total slots).
local DEBRIS_SALVAGE_ITEMS = {
  ["iron-plate"] = 40,
  ["copper-plate"] = 20
}

function M.get_opening_loadout_spec()
  return {
    created_items = table.deepcopy(CREATED_ITEMS),
    respawn_items = table.deepcopy(RESPAWN_ITEMS),
    ship_items = table.deepcopy(SHIP_SALVAGE_ITEMS),
    debris_items = table.deepcopy(DEBRIS_SALVAGE_ITEMS)
  }
end

local function filter_valid_items(item_map)
  local out = {}
  local protos = prototypes and prototypes.item
  for name, count in pairs(item_map) do
    if not protos or protos[name] then
      out[name] = count
    end
  end
  return out
end

local function configure_freeplay_opening(freeplay)
  local init_ran = freeplay.get_init_ran and remote.call("freeplay", "get_init_ran")
  if freeplay.set_created_items then
    remote.call("freeplay", "set_created_items", filter_valid_items(CREATED_ITEMS))
  end
  if freeplay.set_respawn_items then
    remote.call("freeplay", "set_respawn_items", filter_valid_items(RESPAWN_ITEMS))
  end
  if not init_ran then
    if freeplay.set_ship_items then
      remote.call("freeplay", "set_ship_items", filter_valid_items(SHIP_SALVAGE_ITEMS))
    end
    if freeplay.set_debris_items then
      remote.call("freeplay", "set_debris_items", filter_valid_items(DEBRIS_SALVAGE_ITEMS))
    end
  end
end

-- Freeplay gives the starter inventory, then debits ship/debris contents
-- from the first character. Restore only missing shared stacks, once, after
-- the scenario has built the crash site. Never grant extras on join/respawn.
function M.restore_crash_debits(index)
  local freeplay = remote.interfaces.freeplay
  if index ~= 1 or not (freeplay and freeplay.get_created_items and freeplay.get_ship_items) then return end
  local player = game.get_player(index)
  local character = player and (player.character or player.cutscene_character)
  local inventory = character and character.get_main_inventory()
  if not inventory then return end
  local kit = remote.call("freeplay", "get_created_items")
  local wreck = remote.call("freeplay", "get_ship_items")
  for _, name in ipairs({"er-shaft", "er-heat-pipe"}) do
    local target = math.min(CREATED_ITEMS[name], kit[name] or 0)
    local missing = math.min(wreck[name] or 0, target - inventory.get_item_count(name))
    if missing > 0 then inventory.insert{name=name, count=missing} end
  end
end

local function setup()
  local freeplay = remote.interfaces.freeplay
  if not freeplay then return end
  configure_freeplay_opening(freeplay)
  if freeplay.set_custom_intro_message then
    local current = freeplay.get_custom_intro_message and remote.call("freeplay", "get_custom_intro_message")
    if not current or (type(current) == "table" and current[1] == "er-campaign.intro") then
      remote.call("freeplay", "set_custom_intro_message", { "er-campaign.intro" })
    end
  end
  if script.active_mods["space-age"] then
    -- Preserve native Space Age victory conditions.
    return
  end
  local silo = remote.interfaces.silo_script
  if silo and silo.set_no_victory then remote.call("silo_script", "set_no_victory", true) end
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
