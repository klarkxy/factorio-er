local scene = require("scene")
local api = "engineering_revolution"
local upgrade = require("upgrade")
if scene == "freeplay" then script.on_init(upgrade.prepare) end
local function verify_freeplay(mode)
  assert(remote.interfaces.freeplay, "Must run on the actual freeplay scenario")
  local space = script.active_mods["space-age"] ~= nil
  local iface = space and "space_finish_script" or "silo_script"
  local disabled = remote.call(iface, "get_no_victory")
  local version = script.active_mods["engineering-revolution"]
  log("[LINE] " .. mode .. " v" .. version .. " " .. iface .. " disabled=" .. tostring(disabled))
  if mode == "before" then
    assert(version == "0.1.0" and disabled, "Expected an affected 0.1.0 baseline")
  else
    assert(disabled == (not space), "Wrong native freeplay victory switch")
    local items = remote.call("freeplay", "get_created_items")
    assert(not items["stone-furnace"] and not items["burner-mining-drill"])
    assert(not remote.call(api, "get_storage_summary").ground_victory)
  end
  if scene == "freeplay" then upgrade.check(mode) end
  script.finish_test(true)
end

local test = scene ~= "freeplay" and require(scene) or nil
script.on_event(defines.events.on_tick, function(event)
  local mode = script.test_arg
  if mode == "freeplay" or mode == "before" or mode == "upgraded" then
    if event.tick >= 5 then verify_freeplay(mode) end
  elseif test then
    test.tick(event.tick, mode)
  end
end)
