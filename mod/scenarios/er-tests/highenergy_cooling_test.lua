-- Standalone headless scenario. Stage this file as scenarios/er-fin/control.lua
-- in the test profile with the source mod, then use --test-scenario er-fin --test-ticks 3700.
local protection = require("__engineering-revolution__/scenarios/er-tests/protection_test")
local API = "engineering_revolution"

local function target()
  return storage.er_protection_rigs.hep_tgt
end

local function place_fin(dx, dy)
  local t = target()
  if storage.fin and storage.fin.valid then storage.fin.destroy{raise_destroy = true} end
  storage.fin = assert(t.surface.create_entity{
    name = "er-cooling-fin", position = {t.position.x + dx, t.position.y + dy},
    force = t.force, raise_built = true
  })
  -- Cold fins within two tiles also work through the cryogenic cooling path.
  -- Keep this fin above 60 C throughout each adjacency measurement.
  storage.fin.temperature = 280
end

local function measure(label, cooled)
  local t = target()
  remote.call(API, "force_sync")
  local p = assert(remote.call(API, "get_protection_state", t.unit_number))
  local info = remote.call(API, "get_entity_info", t.unit_number)
  local metrics = {}
  for _, row in ipairs(info.metrics) do metrics[row.label] = row.value end
  assert(metrics["Received Beam"] == "500 MeV" and metrics["Beam Current"] == "1.25x", label)
  assert(remote.call(API, "get_airflow_at_entity", t) == 0, "Unexpected airflow at " .. label)
  if storage.fin and storage.fin.valid then
    assert(storage.fin.temperature >= 60, "Cold-fin path would mask the test at " .. label)
  end
  log(("[ER-FIN] %s tick=%d stress=%.4f deficit=%.1f state=%s"):format(
    label, game.tick, p.u, p.last_deficit, p.state))
  assert(cooled and p.last_deficit < 0 or not cooled and p.last_deficit > 0, label)
  return p
end

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  if tick == 1 then
    for name, tech in pairs(game.forces.player.technologies) do
      if name:sub(1, 3) == "er-" and not name:match("^er%-infinite%-")
          and tech.enabled and not tech.prototype.hidden then
        tech.researched = true
      end
    end
    protection.setup(game.surfaces[1], assert, log)
  elseif tick == 120 then
    storage.er_protection_rigs.hep_fan.destroy{raise_destroy = true}
  elseif tick == 180 then
    measure("no fin", false)
    place_fin(3, 0)
  elseif tick == 240 then
    measure("one tile gap", false)
    place_fin(2, 0)
  elseif tick == 300 then
    measure("east edge", true)
    place_fin(-2, 0)
  elseif tick == 360 then
    measure("west edge", true)
    place_fin(0, -2)
  elseif tick == 420 then
    measure("north edge", true)
    place_fin(0, 2)
  elseif tick == 480 then
    measure("south edge", true)
  elseif tick == 1560 then
    local p = measure("steady cooling", true)
    assert(p.u == 0 and p.trip_count == 0 and not target().disabled_by_script)
    storage.fin.destroy{raise_destroy = true}
  elseif tick == 2580 then
    local p = measure("removed", false)
    assert(p.tripped and p.trip_count == 1 and target().disabled_by_script)
    place_fin(2, 0)
  elseif tick == 2700 then
    assert(measure("reinstalled", true).state == "recovering")
  elseif tick == 3660 then
    local p = measure("resumed", true)
    assert(p.state == "nominal" and p.trip_count == 1 and p.u == 0 and not target().disabled_by_script)
    script.finish_test(true)
  end
end)
