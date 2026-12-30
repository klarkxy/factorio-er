-- Full gameplay integration. Pass --test-arg defense to run independently.
-- Only the test scenario seeds pollution and creates hostiles.
local M = {}
local function info(ent)
  return remote.call("engineering_revolution", "get_entity_info", ent.unit_number)
end

local function put(s, name, x, y, prefs, side)
  local ent = assert(s.create_entity{name=name, position={x,y}, force=side or "player"})
  if prefs then
    prefs.name = name
    script.raise_script_built{entity=ent, tags={["er-controls"]=prefs}}
  else
    script.raise_script_built{entity=ent}
  end
  return ent
end

local function stationary(s, x, y)
  local unit = put(s, "big-biter", x, y, nil, "enemy")
  unit.commandable.set_command{type=defines.command.stop, distraction=defines.distraction.none}
  return unit
end

local function prepare(s)
  local force = game.forces.player
  if force.technologies["er-cryogenic-engineering"] then
    force.technologies["er-cryogenic-engineering"].researched = true
  end
  if force.technologies["er-thermal-fluid-defense"] then
    force.technologies["er-thermal-fluid-defense"].researched = true
  end
  local tiles = {}
  s.request_to_generate_chunks({0,0},4)
  s.force_generate_chunk_requests()
  for _, entity in pairs(s.find_entities{{-60,-60},{60,60}}) do
    if entity.type ~= "character" then entity.destroy() end
  end
  for x=-60,60 do
    for y=-60,60 do tiles[#tiles+1] = {name="refined-concrete", position={x,y}} end
  end
  s.set_tiles(tiles)
  local r = {}
  storage.er_defense_test = r
  local function feed(x, y, name)
    local source = put(s, "infinity-pipe", x, y)
    source.set_infinity_pipe_filter{name=name, percentage=1, temperature=name=="steam" and 165 or 15, mode="at-least"}
    return source
  end
  local power = put(s, "electric-energy-interface", 17, 12)
  power.electric_buffer_size, power.power_production, power.energy = 1e8, 5e5, 1e8
  put(s, "substation", 14, 12)
  r.radar = put(s,"radar",11.5,10.5,{watch=true})
  r.alarm = put(s,"er-clutch",13.5,13.5,{mode="alarm",enabled=true})
  r.air = put(s,"er-clutch",14.5,13.5,{mode="air",enabled=true})
  r.manual = put(s,"er-clutch",15.5,13.5,{mode="air",enabled=false})
  r.tower = put(s, "er-cooling-tower", 15.5, 17.5)
  r.tower.set_recipe("er-wet-scrubbing")
  r.tower.insert{name="stone",count=50}
  feed(13.5,17.5,"water")
  r.jet = put(s, "er-steam-turret", -10, 10.5)
  r.line = feed(-11.5,11.5,"steam")
  r.dry = put(s, "er-steam-turret", -36, 10.5)
  r.wall = put(s, "stone-wall", -8.5, 0.5)
  r.test = stationary(s,-10,-0.5)
  r.control = stationary(s,-36,-0.5)
  r.ghost = put(s, "er-shaft", -38.5, 10.5)
  r.ghost_id = r.ghost.unit_number
  r.ghost.destroy()
end

local function is_open(ent)
  return info(ent).status_text == "Load shed by interlock"
end

function M.tick(t, check)
  local s = game.surfaces[1]
  if t==1 then prepare(s) return end
  local r=storage.er_defense_test
  if t==90 then
    check(info(r.radar).metrics[2] and info(r.radar).status_level=="error","Powered radar detects hostiles")
    check(is_open(r.alarm),"Nearby radar opens a raid reserve clutch")
    check(not is_open(r.air),"Air quality clutch stays closed in clean air")
    check(r.tower.disabled_by_script,"Washer pauses when there is no pollution")
    check(not remote.call("engineering_revolution","get_entity_info",r.ghost_id),"Silent destruction invalidates the registry")
    s.set_pollution(r.tower.position, 28)
  elseif t==240 then
    check(is_open(r.air),"Dirty air trips clutch")
    check(r.test.valid and r.test.health < r.control.health, "Steam causes real damage")
    check(r.control.health == r.control.max_health, "Dry turret does not fire")
    check(r.wall.health == r.wall.max_health and s.count_entities_filtered{type="fire"} == 0,
          "Steam neither hits allies nor starts fires")
    r.test.destroy()
    r.control.destroy()
    r.line.destroy()
    check(r.tower.crafting_progress > 0, string.format(
      "Stone and water run the scrubber (status %d, water %.1f, stone %d, energy %.1f)",
      r.tower.status, r.tower.get_fluid_count("water"), r.tower.get_item_count("stone"), r.tower.energy))
    s.set_pollution(r.tower.position, 10)
  elseif t==360 then
    check(is_open(r.air), "Hysteresis holds between pollution thresholds")
    check(is_open(r.alarm), "Raid reserve holds after contact is lost")
    -- Keep this batch supplied through the next diffusion sample.
    s.set_pollution(r.tower.position, 10)
  elseif t==810 then
    check(tonumber(info(r.tower).metrics[3].value) >= 2, "A completed wash removes pollution")
    s.set_pollution(r.tower.position, 1)
  elseif t==1110 then
    check(not is_open(r.air) and not is_open(r.alarm), "Both interlocks reset")
    check(info(r.manual).status_level ~= "ok", "Manual stop still overrides interlock reset")
    check(r.tower.disabled_by_script, "Clean air stops the tower again")
    r.tower.set_recipe("er-cooling-tower-reject")
    r.inner = stationary(s, -28,-20)
    r.outer = stationary(s, -22,-20)
    r.outside = stationary(s, -15,-20)
    r.ally = put(s,"stone-wall",-27.5,-18.5)
    s.create_entity{name="er-pulse-projectile",force="player",position={-28,-27},target={-28,-20},speed=1}
  elseif t==1170 then
    check(not r.tower.disabled_by_script, "Changing from a paused scrub recipe restores normal cooling")
    check(not r.inner.valid and r.outer.valid and r.outer.health < r.outer.max_health,
          "Pulse has a stronger centre and a damaging outer ring")
    check(r.outside.valid and r.outside.health==r.outside.max_health and r.ally.health==r.ally.max_health,
          "Pulse respects radius and friendly buildings")
    return true
  end
end
return M
