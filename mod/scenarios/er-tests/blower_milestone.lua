-- Read the actual handbook milestone for each force. No simulated plume,
-- injected RPM, temperature override or direct call to the milestone code.
local M = {}
local API = "engineering_revolution"
local EVENT = "er-milestone.title-first_blower_furnace"

local function record_state(el)
  if el.type == "label" then
    local c = el.caption
    if type(c) == "table" and type(c[2]) == "table" and c[2][1] == EVENT then
      if c[1] == "er-guide.recorded" then return true end
      if c[1] == "er-guide.try" then return false end
    end
  end
  for _, child in pairs(el.children) do
    local done = record_state(child)
    if done ~= nil then return done end
  end
end

local function recorded(entity)
  local p = assert(game.get_player(1))
  local original = p.force
  p.force = entity.force
  assert(remote.call(API, "open_guide", 1, "pneumatic"))
  local done = record_state(assert(p.gui.screen.er_guide_window))
  p.opened = nil
  p.force = original
  assert(done ~= nil, "Missing first_blower_furnace in the pneumatic guide")
  return done
end

local function place(s, force, name, x, y)
  local spec = { name = name, position = {x, y}, direction = defines.direction.north, force = force, raise_built = true }
  assert(s.can_place_entity(spec), "Invalid draft test placement: " .. name)
  return assert(s.create_entity(spec))
end

local function drive(s, force, x)
  place(s, force, "er-blower", x, 21)
  return place(s, force, "er-windmill", x - 2.5, 20.5)
end

local function airflow(e)
  return remote.call(API, "get_airflow_at_entity", e)
end

local function remaining(e)
  -- Include the native burner's internal buffer on the first ignition tick.
  return e.burner.inventory.get_item_count("wood") * prototypes.item.wood.fuel_value
    + e.burner.remaining_burning_fuel + e.burner.heat
end

local function verify_burn(check, e, initial, capacity, nominal)
  local spent = initial.fuel - remaining(e)
  local stored = (e.temperature - initial.temp) * capacity
  local baseline = nominal * (game.tick - initial.tick) / 60
  local air = airflow(e)
  check(air > 0 and spent > baseline and math.abs(stored - spent) < 1,
    string.format("Draft %s: airflow %.3f, burned %.3f MJ, stored %.3f MJ, base %.3f MJ",
      e.name, air, spent / 1e6, stored / 1e6, baseline / 1e6))
  check(recorded(e), e.name .. " earned first_blower_furnace after boosted combustion")
end

local function sample(e)
  return {tick = game.tick, temp = e.temperature, fuel = remaining(e)}
end

function M.tick(t, check)
  local s = game.surfaces[1]
  if t == 1 then
    local a = game.create_force("er-draft-blocked")
    local b = game.create_force("er-draft-empty")
    local c = game.create_force("er-draft-capped")
    local rig = {
      basic = place(s, a, "er-firebox", -10, 18),
      left = place(s, a, "wooden-chest", -10.5, 19.5),
      right = place(s, a, "wooden-chest", -9.5, 19.5),
      chamber = place(s, b, "er-combustion-chamber", 2.5, 17.5),
      capped = place(s, c, "er-firebox", 14, 18)
    }
    rig.wind = drive(s, a, -10)
    drive(s, b, 2)
    assert(rig.basic.insert{name = "wood", count = 50} == 50)
    assert(rig.capped.insert{name = "wood", count = 50} == 50)
    storage.draft_milestone = rig
    return
  end
  local r = storage.draft_milestone
  if t == 60 then
    check(airflow(r.basic) == 0 and r.basic.temperature > 15 and not recorded(r.basic),
      "A burning firebox behind a blocked plume earns no draft record")
    check(airflow(r.chamber) > 0 and r.chamber.temperature == 15 and not recorded(r.chamber),
      "An unfueled chamber in the plume earns no draft record")
    r.before = sample(r.basic)
    r.left.destroy{raise_destroy = true}
    r.right.destroy{raise_destroy = true}
  elseif t == 90 then
    verify_burn(check, r.basic, r.before, 2100, 450000)
    check(not recorded(r.chamber), "Draft milestones do not cross forces")
    r.wind.destroy{raise_destroy = true}
    assert(r.chamber.insert{name = "wood", count = 50} == 50)
    r.before = sample(r.chamber)
  elseif t == 240 then
    verify_burn(check, r.chamber, r.before, 24000, 4.5e6)
    check(airflow(r.basic) == 0 and recorded(r.basic), "Removing the blower drive preserves the record")
  elseif t == 3800 then
    check(r.capped.temperature >= 445 and not recorded(r.capped), "Unassisted heat alone earns no draft record")
    drive(s, r.capped.force, 14)
  elseif t == 3950 then
    check(airflow(r.capped) > 0 and r.capped.temperature >= 445 and remaining(r.capped) > 0 and not recorded(r.capped),
      "Fuel and airflow at the boost ceiling earn no draft record")
    place(s, r.capped.force, "er-heat-pipe", 15.5, 18.5)
    place(s, r.capped.force, "er-thermal-accumulator", 17.5, 18.5)
  elseif t == 4100 then
    check(r.capped.temperature < 445 and recorded(r.capped),
      "A new cold heat sink permits a real boost and the first draft record")
  end
end

return M
