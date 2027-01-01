-- Run as a separate level under both base and ER. No forced heat, RPM, mining
-- productivity, modules or artificial speed bonuses. Refills replace a belt.
local er = script.active_mods["engineering-revolution"] ~= nil
local qty = {1, 10, 100, 1000}

local function put(surface, name, x, y)
  local ent = surface.create_entity{name=name, position={x,y}, force="player", raise_built=true}
  assert(ent, name)
  return ent
end

local function coal_left(e)
  local b = e.burner
  return b.inventory.get_item_count("coal") +
    (b.remaining_burning_fuel + b.heat) / prototypes.item.coal.fuel_value
end

local function build(s, y, length, kind)
  local stove = kind == "central" and "er-central-smelter" or "er-basic-smelter"
  local fire, furnace
  if er then
    fire = put(s, "er-firebox", -10, y)
    for i=1,length do put(s, "er-heat-pipe", -9.5+i, y-0.5) end
    if kind == "central" then
      furnace = put(s, stove, -7.5+length, y-0.5)
    else
      furnace = put(s, stove, -8+length, y)
    end
  else
    fire = put(s, "stone-furnace", -10, y)
    furnace = fire
  end
  local count = fire.insert{name="coal", count=kind == "one-coal" and 1 or 100}
  assert(count > 0)
  assert(furnace.insert{name="iron-ore", count=kind == "interrupt" and 10 or 50} > 0)
  return {id=kind,fire=fire,furnace=furnace,loaded=count,start=game.tick,checkpoints={}}
end

local function sample(rig)
  local sm = rig.furnace
  return {seconds=(game.tick-rig.start)/60, coal=rig.loaded-coal_left(rig.fire),
    plates=sm.products_finished, temperature=er and sm.temperature or nil}
end

-- One windmill, one shaft, a drill dropping directly into the starter
-- furnace and an adjacent firebox. Output is never removed until blocked.
local function mining_line(s)
  for x=11,13 do for y=-14,-12 do
    assert(s.create_entity{name="iron-ore", position={x+0.5,y+0.5}, amount=2000})
  end end
  put(s, "er-windmill", 16.5, -12.5)
  put(s, "er-shaft", 14.5, -12.5)
  local drill=assert(s.create_entity{name="er-mechanical-drill", position={12.5,-12.5},
    direction=defines.direction.south, force="player", raise_built=true})
  local hearth=put(s, "er-basic-smelter", 12, -10)
  local fire=put(s, "er-firebox", 12, -8)
  assert(fire.insert{name="coal", count=20}==20)
  return {drill=drill, fire=fire, furnace=hearth, loaded=20, start=game.tick}
end

local function mining_check(line)
  local elapsed=game.tick-line.start
  local events={[7200]="producing",[10800]="blocked",[14400]="paused",[18000]="resumed"}
  if not events[elapsed] then return end
  local state=sample(line)
  local debug=remote.call("engineering_revolution", "get_mechanical_debug", line.drill.unit_number)
  state.demand=debug.tau_demand
  state.rpm=debug.rpm
  line[events[elapsed]]=state
  log("[INDUSTRY] "..events[elapsed].." "..helpers.table_to_json(state))
  if elapsed==14400 then
    line.removed=line.furnace.get_output_inventory().remove{name="iron-plate",count=100}
  end
end

local function observe(rig)
  local sm = rig.furnace
  local n = sm.products_finished
  local ticks = game.tick-rig.start
  if rig.id=="one-coal" then
    if n>0 and not rig.first then rig.first=sample(rig) end
    if ticks>=3600 then rig.done=sample(rig) end
    return
  end
  if rig.id=="interrupt" then
    if n>=10 and not rig.empty then rig.empty=sample(rig);rig.restart=game.tick+7200 end
    if not rig.restart then return end
    if game.tick==rig.restart-3600 then rig.idle=sample(rig) end
    if game.tick==rig.restart then
      rig.restock=sample(rig)
      assert(sm.insert{name="iron-ore",count=50}==50)
    elseif n>=20 then rig.done=sample(rig) end
    return
  end
  local index=#rig.checkpoints+1
  if n>=qty[index] then
    rig.checkpoints[index]=sample(rig)
    if index==#qty then rig.done=sample(rig);return end
  end
  if game.tick%60==0 then
    rig.loaded=rig.loaded+rig.fire.insert{name="coal",count=50}
    sm.remove_item{name="iron-plate",count=100}
    sm.insert{name="iron-ore",count=50}
  end
end

script.on_event(defines.events.on_tick,function()
  if not storage.rigs then
    local s=game.surfaces[1]
    game.map_settings.pollution.enabled=false
    s.request_to_generate_chunks({0,0},1)
    s.force_generate_chunk_requests()
    for _, e in pairs(s.find_entities_filtered{area={{-26,-26},{26,26}}}) do
      if e.valid and e.type~="character" then e.destroy{raise_destroy=true} end
    end
    local ground={}
    for x=-26,26 do for y=-26,26 do
      ground[#ground+1]={name="grass-1",position={x,y}}
    end end
    s.set_tiles(ground)
    storage.rigs={build(s,0,2,"starter"),build(s,6,2,"one-coal"),build(s,-6,2,"interrupt")}
    if er then
      table.insert(storage.rigs,build(s,-12,8,"long"))
      storage.line=mining_line(s)
      table.insert(storage.rigs,build(s,12,2,"central"))
    end
    return
  end
  if storage.written then return end
  if storage.line and game.tick<=18000 and game.tick%3600==0 then mining_check(storage.line) end
  local busy=false
  for _, rig in ipairs(storage.rigs) do
    if not rig.done then
      observe(rig)
      if rig.done then
        log("[INDUSTRY] "..rig.id.." "..helpers.table_to_json(rig.done))
        rig.fire=nil;rig.furnace=nil
      else busy=true end
    end
  end
  if game.tick==33000 or game.tick==6000 or not busy or game.tick>=216000 then
    local report={}
    for _, rig in ipairs(storage.rigs) do
      local row={}
      for k,v in pairs(rig) do if k~="fire" and k~="furnace" then row[k]=v end end
      if not rig.done then row.current=sample(rig) end
      report[rig.id]=row
    end
    if storage.line then
      local r=storage.line
      report.mining={producing=r.producing,blocked=r.blocked,paused=r.paused,resumed=r.resumed,removed=r.removed}
    end
    helpers.write_file("iron.json",helpers.table_to_json(report),false)
    if not busy or game.tick>=216000 then
      assert(not busy,"Iron smelting failed to complete")
      storage.written=true
      script.finish_test(true)
    end
  end
end)
