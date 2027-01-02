-- Verify the real switch from research to launch without granting any techs.
-- A separate surface keeps the rocket ledger independent of steel and water
-- used during the five practice events. Production buildings and inputs are
-- fixtures. Manufacture each card's first lot and supply the rest from stock.
-- Only research speed is accelerated. Clock time here is NOT a playtime metric.
local orbit = require("orbit")
local M = {}
local sequence = {
  "practice-thermal", "continuous-logistics", "mechanical-transmission",
  "precision-machining", "electrification", "practice-electrical",
  "mineral-beneficiation", "forced-airflow", "alloy-smelting", "practice-material",
  "steam-engineering", "practice-fluid", "fluid-handling", "distillation-processing",
  "practice-chemical", "electrochemistry", "catalytic-chemistry", "electric-distribution",
  "industrial-electronics", "rocket-propulsion", "aerospace-structures", "launch-complex"
}

local function report(msg)
  log("[LINE] research "..game.tick.." "..msg)
end

local function place(s, name, x, y, fixture)
  local rec = game.forces.player.recipes[name]
  assert(fixture or (rec and rec.enabled and not rec.prototype.hidden), "Not unlocked: "..name)
  local spec = {name=name, position={x,y}, force="player", raise_built=true}
  assert(s.can_place_entity(spec), "Obstructed "..name)
  return assert(s.create_entity(spec))
end

local function init()
  local force = game.forces.player
  local s = game.create_surface("er-lab-test", {width=128,height=128,autoplace_controls={}})
  s.request_to_generate_chunks({0,0},2)
  s.force_generate_chunk_requests()
  for _, ent in pairs(s.find_entities({{-40,-32},{40,32}})) do ent.destroy{raise_destroy=true} end
  local tiles = {}
  for x=-40,40 do for y=-32,32 do
    tiles[#tiles+1] = {name="grass-1",position={x,y}}
  end end
  s.set_tiles(tiles)
  place(s,"er-windmill",-26.5,-21.5)
  local lab = place(s,"er-research-center",-23.5,-21.5)
  storage.research = {surface=s, lab=lab, index=1, made={}, issued={}, speed=force.laboratory_speed_modifier}
  force.laboratory_speed_modifier = 199
end

local function practice(s, key)
  if key == "practice-thermal" then
    local fire = place(s,"er-firebox",-12,-21)
    local sm = place(s,"er-basic-smelter",-10,-21)
    assert(fire.insert{name="coal",count=1}==1)
    assert(sm.insert{name="iron-ore",count=10}==10)
  elseif key == "practice-electrical" then
    place(s,"er-windmill",-26.5,-13.5)
    -- Script-created entities bypass the player's build-entity trigger.
    local player = assert(game.get_player(1))
    if player.controller_type == defines.controllers.cutscene then player.exit_cutscene() end
    assert(player.teleport({-23.5,-10.5},s))
    assert(player.force.recipes["er-generator"].enabled)
    assert(player.clear_cursor() and player.cursor_stack.set_stack{name="er-generator",count=1})
    local spec = {position={-23.5,-13.5},direction=defines.direction.north}
    assert(player.can_build_from_cursor(spec))
    player.build_from_cursor(spec)
    assert(s.find_entity("er-generator",spec.position) and player.clear_cursor())
  elseif key == "practice-material" then
    local cc = place(s,"er-combustion-chamber",-1.5,-21.5)
    local sm = place(s,"er-central-smelter",1.5,-21.5)
    assert(cc.insert{name="coal",count=15}==15)
    assert(sm.insert{name="iron-plate",count=25}==25)
  elseif key == "practice-fluid" then
    local cc = place(s,"er-combustion-chamber",11.5,-19.5)
    assert(cc.insert{name="coal",count=35}==35)
    place(s,"er-heat-boiler",11.5,-22)
    local water = place(s,"infinity-pipe",13.5,-21.5,true)
    water.set_infinity_pipe_filter{name="water",percentage=1,temperature=15,mode="at-least"}
    local out = place(s,"infinity-pipe",11.5,-23.5,true)
    out.set_infinity_pipe_filter{name="steam",percentage=0,mode="at-most"}
  elseif key == "practice-chemical" then
    local plant = place(s,"chemical-plant",25.5,-21.5)
    assert(plant.force.recipes["sulfur"].enabled)
    plant.set_recipe("sulfur")
    assert(plant.insert_fluid{name="water",amount=90}>=90)
    assert(plant.insert_fluid{name="petroleum-gas",amount=90}>=90)
    place(s,"small-electric-pole",23.5,-21.5)
    local power = place(s,"electric-energy-interface",21,-21,true)
    power.power_production = 1e6/60
    power.electric_buffer_size = 1e7
    power.energy = 1e7
  else
    error("Unknown practice "..key)
  end
end

local function make_sample(st, id)
  local recipe = game.forces.player.recipes[id]
  assert(recipe and recipe.enabled, "Card not available: "..id)
  local x = -33.5 + 11 * table_size(st.made)
  place(st.surface,"er-windmill",x,5.5)
  local machine = place(st.surface,"er-mechanical-assembler",x+3,5.5)
  machine.set_recipe(id)
  assert(machine.get_recipe().name==id)
  for _, part in ipairs(recipe.ingredients) do
    if part.type=="fluid" then
      local temp = part.name=="steam" and 165 or prototypes.fluid[part.name].default_temperature
      assert(machine.insert_fluid{name=part.name,amount=part.amount,temperature=temp}==part.amount)
    else
      assert(machine.insert{name=part.name,count=part.amount}==part.amount)
    end
  end
  st.made[id] = machine
end

local function account(st, name, count)
  st.issued[name]=(st.issued[name] or 0)+count
  st.remaining[name]=st.remaining[name]-count
end

local function start(st, tech, key)
  for _, pre in pairs(tech.prerequisites) do assert(pre.researched, pre.name.." before "..key) end
  assert(tech.enabled and not tech.prototype.hidden, key)
  st.started = game.tick
  if tech.prototype.research_trigger then
    practice(st.surface,key)
    return
  end
  st.remaining = {}
  st.samples = {}
  for _, ing in pairs(tech.research_unit_ingredients) do
    st.remaining[ing.name] = tech.research_unit_count * ing.amount
    if not st.made[ing.name] then
      make_sample(st,ing.name)
      st.samples[ing.name] = true
    end
  end
  assert(game.forces.player.add_research(tech.name), tech.name)
end

local function supply(st)
  local inv = st.lab.get_inventory(defines.inventory.lab_input)
  for id in pairs(st.samples) do
    local from = st.made[id].get_output_inventory()
    if from.get_item_count(id)==0 then return end
    local n=inv.transfer_from_inventory(from,id)
    assert(n>0)
    account(st,id,n)
    st.samples[id]=nil
  end
  for id, count in pairs(st.remaining) do
    if count>0 then account(st,id,inv.insert{name=id,count=count}) end
  end
end

local function reconcile(st)
  local stats = game.forces.player.get_item_production_statistics(st.surface)
  local total = 0
  for id, issued in pairs(st.issued) do
    local used = stats.get_output_count(id) + stats.get_current_output_sample(id)
    assert(issued == used, id.." used "..used.." out of "..issued)
    total = total + used
    report(id.." consumed="..used)
  end
  assert(table_size(st.made)==6 and total==21953)
  assert(st.lab.get_inventory(defines.inventory.lab_input).is_empty())
  game.forces.player.laboratory_speed_modifier = st.speed
  report("all 22 ground nodes earned, 6 workshop samples and "..total.." paid cards")
end

function M.tick(tick, mode)
  if tick==0 then init() end
  local st = storage.research
  if st.flight then return orbit.tick(tick,mode) end
  if tick%10~=0 then return end
  local key = sequence[st.index]
  if not key then
    reconcile(st)
    st.flight = true
    return orbit.tick(tick,mode)
  end
  local tech = game.forces.player.technologies["er-"..key]
  if tech.researched then
    assert(st.started, "Premature unlock "..key)
    report("earned "..key)
    st.started,st.remaining=nil,nil
    st.index=st.index+1
  elseif not st.started then
    start(st,tech,key)
  else
    assert(tick-st.started<20000, "Stalled "..key.." at "..tostring(game.forces.player.research_progress))
    if st.remaining then supply(st) end
  end
end

return M
