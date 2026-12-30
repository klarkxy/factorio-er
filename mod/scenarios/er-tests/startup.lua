-- Rotating first and choosing a solid recipe used to reset the assembler
-- to north, even though the placement preview showed a vertical shaft.
local M = {}
local api = "engineering_revolution"
local function info(e) return remote.call(api, "get_entity_info", e.unit_number) end

function M.tick(t, check)
  local s, force = game.surfaces[1], game.forces.player
  if t == 1 then
    s.request_to_generate_chunks({0,0}, 2)
    s.force_generate_chunk_requests()
    for _, e in pairs(s.find_entities{{-28,-28},{28,28}}) do
      if e.type ~= "character" then e.destroy() end
    end
    local tiles = {}
    for x = -26, 26 do for y = -26, 26 do
      -- Only the wheel overhang reaches the water. The adjoining land must
      -- also support the entire western edge of both 3×3 assemblers.
      local water = x < -18 or (x == -18 and y >= 9 and y <= 11)
      tiles[#tiles+1] = {name=water and "water" or "grass-1", position={x,y}}
    end end
    s.set_tiles(tiles)
    local function build(name, x, y, dir)
      local args = { name = name, position = {x,y}, direction = dir, force = force, raise_built = true }
      check(s.can_place_entity(args), "Allowed position for " .. name)
      return assert(s.create_entity(args))
    end
    local W = defines.direction.west
    local wheel = build("er-waterwheel", -16.5, 10.5, W)
    local gear = build("er-mechanical-assembler", -16.5, 7.5, W)
    local board = build("er-mechanical-assembler", -16.5, 4.5, W)
    gear.set_recipe("iron-gear-wheel")
    board.set_recipe("electronic-circuit")
    gear.insert{name="iron-plate", count=20}
    board.insert{name="iron-plate", count=10}
    board.insert{name="copper-cable", count=30}
    check(not force.recipes["automation-science-pack"].enabled, "Red cards start behind the first five gears")
    storage.starter = {wheel=wheel, gear=gear, board=board, lab=build("lab",-12.5,4.5,0)}
    for i=0,3 do
      local e = build("er-rolling-mill", 2.5 + 5*i, -5.5, i*4)
      e.set_recipe("er-roll-steel-plate")
      check(e.direction==i*4, "Rolling mill keeps direction " .. (i*4))
    end
    return
  end

  local r = storage.starter
  if t==90 then
    check(r.gear.direction==r.wheel.direction and r.board.direction==r.wheel.direction,
          "Solid recipes retain west orientation")
    check(not r.gear.disabled_by_script and not r.board.disabled_by_script and
      math.abs(r.gear.crafting_speed-1)<0.01 and math.abs(r.board.crafting_speed-1)<0.01,
      "Vertical shaft drives two assemblers at 60 RPM each")
  elseif t==420 then
    check(r.gear.products_finished>=5 and r.board.products_finished>=5, "Row delivered real products")
    check(force.recipes["automation-science-pack"].enabled and force.recipes["inserter"].enabled,
          "Production unlocked card and inserter recipes")
    check(force.add_research("er-mechanical-transmission"),"Can begin mechanical research")
    r.lab.insert{name="automation-science-pack",count=10}
    r.gear.set_recipe("automation-science-pack")
    r.gear.insert{name="copper-plate",count=6}
    r.gear.insert{name="iron-gear-wheel",count=6}
  elseif t==1800 then
    local read = info(r.lab)
    local row = read.metrics[2]
    local produced, consumed = row.value:match("([%d.]+) / ([%d.]+)")
    check(read.domain=="research" and row.label=="automation-science-pack", "Lab reports active red cards")
    check(tonumber(produced)>0 and tonumber(consumed)>0, "Both production and consumption appear in the same minute")
    check(remote.call(api,"focus_inspector",1,r.lab.unit_number), "Lab has a native inspection panel")
  elseif t==6700 then
    check(force.technologies["er-mechanical-transmission"].researched, "Mechanical research completes without electricity")
    check(force.add_research("er-thermal-engineering"), "Can research centralized heating")
    r.lab.insert{name="automation-science-pack",count=20}
  elseif t==24800 then
    check(force.technologies["er-thermal-engineering"].researched, "Heating finishes on red cards")
    check(force.add_research("er-steam-power"), "Steam is an ordinary card-based technology")
    r.lab.insert{name="automation-science-pack",count=20}
  elseif t==43000 then
    check(force.technologies["er-steam-power"].researched and force.recipes["er-steam-engine"].enabled,
          "20 more red cards unlock shaft steam power without a scripted task")
    return true
  end
end
return M
