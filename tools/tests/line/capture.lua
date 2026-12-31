-- Capture from the actual client at 60 UPS. These are visual rigs; all production
-- and save/load assertions live separately in industrial.lua and orbit.lua.
local M = {}
local api = "engineering_revolution"
local options = require("camera")
-- Suppress the stock introduction on this test map only. In single player its
-- modal dialog pauses the simulation just after the crash-site flyover.
script.on_init(function()
  remote.call("freeplay", "set_skip_intro", true)
  remote.call("freeplay", "set_disable_crashsite", true)
end)
local N,E,S,W = defines.direction.north,defines.direction.east,defines.direction.south,defines.direction.west
local function xy(x,y) return {x+140,y+156} end

local function build(name,x,y,dir)
  return assert(game.surfaces[1].create_entity{name=name, position=xy(x,y), direction=dir,
    force="player", raise_built=true}, name)
end

local function yard(s)
  s.request_to_generate_chunks(xy(0,0), 2)
  s.force_generate_chunk_requests()
  for _, e in pairs(s.find_entities{xy(-29,-21),xy(29,21)}) do
    if e.valid and e.type ~= "character" then e.destroy{raise_destroy=true} end
  end
  local tiles = {}
  for y=-20,20 do for x=-28,28 do
    local tile = "grass-2"
    local edge = math.abs(x+.5)>16 or math.abs(y+.5)>10
    if not edge then
      local lane = y == -8 or y == 8 or (x == -13 or x == 12) and math.abs(y)<8
      tile = lane and "stone-path" or "concrete"
      if (y == -3 or y == 3) and math.abs(x)<11 then
        tile = math.abs(x)%8 < 3 and "hazard-concrete-left" or "refined-concrete"
      end
      if math.abs(y)<3 and math.abs(x)<12 then tile = "refined-concrete" end
    end
    tiles[#tiles+1]={position=xy(x,y),name=tile}
  end end
  s.set_tiles(tiles)
  s.daytime = 0
  s.freeze_daytime = true
  game.forces.player.chart(s, {xy(-28,-20),xy(28,20)})
end

local function water(x,y,fluid,temp)
  local pipe = build("infinity-pipe",x,y)
  pipe.set_infinity_pipe_filter{name=fluid,percentage=1,mode="at-least",temperature=temp}
  return pipe
end

local function power()
  local eei = build("electric-energy-interface",-17,-6)
  eei.electric_buffer_size,eei.power_production,eei.energy = 1e9,8e7/60,1e9
  for _,x in pairs{-12,0,12} do
    for _,y in pairs{-8,8} do build("substation",x==0 and y>0 and 4 or x,y) end
  end
end

local function feed(machine,recipe,items)
  if recipe then machine.set_recipe(recipe) end
  for name,count in pairs(items) do machine.insert{name=name,count=count} end
  return machine
end

-- Compare identification at 32 pixels per tile. Pair machines of the same
-- size, with empty inputs and the same north-facing camera, without labels.
local function lineup()
  local pairs_of_machines = {
    {"generator","electric-motor", "crusher-screener","scrap-recycler", "steam-engine","combustion-engine"},
    {"firebox","basic-smelter", "blower","electric-fan", "hand-crank","electric-heater"},
    {"mechanical-drill","mechanical-assembler", "precision-lathe","rolling-mill", "windmill","research-center"},
    {"launch-control-station","propellant-umbilical", "reflux-condenser","heat-exchanger", "flywheel","magnetic-sorter"}
  }
  for j,row in ipairs(pairs_of_machines) do
    for i,name in ipairs(row) do
      local x,y = ({-13,-9,-2,2,9,13})[i], ({-6.5,-2,2.5,7})[j]
      local offset = j==2 and 0 or .5
      build("er-"..name,x+offset,y,N)
    end
  end
end

local function ground(s)
  local r = storage.rig
  r.wind = build("er-windmill",-7.5,.5)
  for x=-6,-4 do
    local shaft=build("er-shaft",x+.5,.5)
    if x==-5 then r.link=shaft end
  end
  r.presses={}
  for x=-2,7,3 do
    local e = build("er-mechanical-assembler",x+.5,.5)
    e.set_recipe("iron-gear-wheel")
    r.presses[#r.presses+1]=e
  end
  r.presses[1].insert{name="iron-plate",count=100}
  for _, x in pairs{-7.5,1.5} do
    build("er-windmill",x,-5.5)
    for j=2,3 do build("er-shaft",x+j,-5.5) end
    for i=4,6 do for j=-1,1 do
      s.create_entity{name="iron-ore",position=xy(x+i,-5.5+j),amount=25000}
    end end
    build("er-mechanical-drill",x+5,-5.5,S)
    build("iron-chest",x+5,-3.5)
  end
  r.fire=feed(build("er-firebox",-7,6),nil,{coal=50})
  r.fire.temperature=430
  r.smelter=feed(build("er-basic-smelter",-5,6),nil,{["iron-ore"]=50})
  r.smelter.temperature=382
  for x=-4,-2 do build("er-heat-pipe",x+.5,5.5).temperature=395 end
  r.chamber=feed(build("er-combustion-chamber",.5,5.5),nil,{coal=50})
  r.chamber.temperature=518
  build("er-heat-pipe",2.5,5.5).temperature=471
  r.foundry=feed(build("er-central-smelter",4.5,5.5),nil,{["copper-ore"]=50})
  r.foundry.temperature=445
  build("er-heat-pipe",6.5,5.5).temperature=462
  feed(build("er-combustion-chamber",8.5,5.5),nil,{coal=50}).temperature=515
  build("er-windmill",12.5,.5)
  build("er-shaft",14.5,.5)
  local lab = build("er-research-center",16.5,.5)
  local force=game.forces.player
  force.add_research("er-continuous-logistics")
  lab.insert{name="er-card-mechanical",count=40}
end

local function orbit(s)
  -- This camera starts at launch technology, without skipping any crafting animation.
  for _,name in ipairs{"er-rocket-stage","er-orbital-payload","er-condition-propellant","er-decode-orbital-telemetry"} do
    game.forces.player.recipes[name].enabled = true
  end
  power()
  local r = storage.rig
  build("cargo-landing-pad",17,-8)
  r.pad = build("er-launch-pad",.5,.5)
  r.station = build("er-launch-control-station",8.5,-2.5)
  r.station.set_recipe("er-decode-orbital-telemetry")
  -- One side of the stage hall supplies the pad via a real inserter.
  r.bay = feed(build("er-rocket-assembly-bay",-7.5,.5),"er-rocket-stage",
    {["low-density-structure"]=100,["er-precision-frame"]=40,["steel-plate"]=40})
  water(-10.5,.5,"lubricant",25)
  build("fast-inserter",-4.5,.5,W)
  r.pump = feed(build("er-propellant-umbilical",.5,7.5),"er-condition-propellant",
    {["rocket-fuel"]=40})
  water(-1.5,6.5,"water",15)
  build("pipe",.5,5.5)
  feed(build("steel-chest",6.5,1.5),nil,{["er-orbital-payload"]=2})
  build("fast-inserter",5.5,1.5,E)
  feed(build("er-rocket-assembly-bay",-7.5,-5.5),"er-orbital-payload",
    {["low-density-structure"]=20,["er-precision-frame"]=12,["processing-unit"]=20,
     ["solar-panel"]=10,accumulator=10,radar=2})
  feed(build("er-propellant-umbilical",8.5,3.5),"er-condition-propellant",
    {["rocket-fuel"]=40})
  water(6.5,2.5,"water",15)
  if not script.active_mods["space-age"] then
    r.pad.send_to_orbit_automatically = true
    -- Only the visual demo starts on the last stage. orbit.lua builds all 20.
    r.pad.rocket_parts=19
  end
end

local function screenshot(s,name,x,y,zoom,w,h)
  game.take_screenshot{
    surface=s, position=xy(x,y), resolution={w,h}, zoom=zoom, show_gui=false,
    show_entity_info=false, force_render=true, path="ground/"..name..".png"
  }
end

local function drive(t,r)
  if t==210 then
    for i=2,4 do r.presses[i].insert{name="iron-plate",count=90} end
  elseif t==440 then
    r.link.destroy{raise_destroy=true}
  elseif t==580 then
    r.link = build("er-shaft",-4.5,.5)
  elseif t==750 then
    for i=2,4 do r.presses[i].set_recipe(nil) end
  end
  if t%60==0 then
    local function rpm(e) return remote.call(api,"get_mechanical_debug",e.unit_number).rpm end
    log(("[LINE] tick=%d wind=%.1f rpm, press=%.1f rpm, crafts=%d, smelted=%d"):format(
      t,rpm(r.wind),rpm(r.presses[1]),r.presses[1].products_finished,r.smelter.products_finished))
  end
end

local function launch(t,r)
  if t%120==0 then
    local a=remote.call(api,"get_aerospace_state",r.pad.unit_number)
    if t==240 or t==1440 or t==2040 then
      for _,e in ipairs{r.bay,r.pump,r.pad} do
        local info=remote.call(api,"get_entity_info",e.unit_number)
        log("[LINE] "..e.name.." "..tostring(info.status_text).." energy="..e.energy.." status="..e.status.." progress="..e.crafting_progress)
      end
    end
    log(("[LINE] tick=%d armed=%s parts=%d launches=%d bay=%d fuel=%d"):format(
      t,a.arm_state,a.rocket_parts,a.launches,r.bay.products_finished,r.pump.products_finished))
  end
end

function M.tick(t, mode)
  if t == options.ticks+5 then helpers.write_file("ground/finished.txt", tostring(t)) end
  if t==0 or t>options.ticks then return end
  local s = game.surfaces[1]
  local space = options.scene=="orbit"
  local gallery = options.scene=="lineup"
  if t==1 then
    storage.rig={}
    yard(s)
    if gallery then lineup() elseif space then orbit(s) else ground(s) end
  end
  if not gallery then
    if space then launch(t,storage.rig) else drive(t,storage.rig) end
  end
  if mode == "preflight" then
    if t == options.ticks then
      if space and not script.active_mods["space-age"] then
        assert(storage.rig.bay.products_finished >= 1 and storage.rig.pump.products_finished >= 1)
        assert(remote.call(api,"get_aerospace_state",storage.rig.pad.unit_number).launches >= 1)
      end
      script.finish_test(true)
    end
    return
  end
  if t==60 or t==117 or t==370 or t==505 or t==690 or t==820 then
    screenshot(s,"overview-"..t,0,0,1,1088,608)
    screenshot(s,"detail-"..t,0,0,2,gallery and 2048 or 1536,gallery and 1216 or 960)
  end
  if options.record and t>60 and t<=options.ticks and t%2==0 then
    local frame = string.format("%04d",(t-60)/2)
    screenshot(s,"clip/"..frame,space and 0 or 3.5,space and .25 or -.4,space and 1.22 or 1.294,1280,720)
  end
end

-- A visible victory dialog pauses a single-player graphics run. Leave the
-- native ending untouched in the separate gameplay and persistence tests.
script.on_event(defines.events.on_rocket_launched, function(event)
  if event.rocket_silo and event.rocket_silo.name == "er-launch-pad" and script.test_arg ~= "preflight" then
    log("[LINE] flight captured at tick " .. game.tick)
    game.reset_game_state()
  end
end)

return M
