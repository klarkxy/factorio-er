-- Observe the shipped scenario in a separate mod, with no changes to the map.
local M = {}
function M.tick(t, mode)
  if mode ~= "tour" or t == 0 or t % 30 ~= 0 then return end
  assert(remote.interfaces.er_sandbox, "Missing demo scenario identity")
  assert(not game.finished, "The sandbox must not end after an automatic launch")
  local status = remote.call("engineering_revolution", "get_aerospace_state", "player")
  if status.launches >= 2 then
    assert(status.first_launch_tick and status.first_launch_tick < t)
    assert(status.telemetry_received >= 4, "No downlink on repeated launches")
    log("[LINE] Sandbox kept running. First flight "..status.first_launch_tick..
        ", flights "..status.launches..", downlink "..status.telemetry_received.." at tick "..t)
    script.finish_test(true)
  end
  assert(t < 11910, "The demonstration range failed to launch twice")
end
return M
