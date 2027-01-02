-- Issue #33 Verification: Shared Engineering Equipment Grids across Personal Armor & Vehicles,
-- Immediate Starter Suit Construction, Overdrive Mobility, Radar Survey, Point Defense & Auto-Repair.

local M = {}

local unlocks = {
  ["er-work-suit"] = { "er-work-suit", "er-thermal-pack", "er-flywheel-cell", "er-servo-boots" },
  ["er-mobility-armor"] = { "er-mobility-armor" },
  ["er-field-roboport"] = { "er-field-roboport", "er-robo-fast-charger", "er-auto-repair-monitor" },
  ["er-vehicle-engineering"] = { "er-vehicle-overdrive", "er-portable-radar-scanner" },
  ["er-flux-shield"] = { "er-flux-shield", "er-supercapacitor-bank" },
  ["er-solar-concentrator"] = { "er-solar-concentrator" },
  ["er-point-defense-turret"] = { "er-point-defense-turret" },
  ["er-engineering-exosuit"] = { "er-engineering-exosuit" },
  ["er-portable-fusion-core"] = { "er-portable-fusion-core" },
  ["er-field-commissioning"] = {},
  ["er-field-engineering-1"] = {}
}

local source_recipe = {
  ["er-superconducting-wire"] = "er-mag-superconducting-wire",
  ["er-high-energy-matrix"] = "er-beam-high-energy-matrix",
}

local function prerequisites(technology)
  local ancestors, recipes = {}, {}
  local function visit(tech)
    for name, parent in pairs(tech.prerequisites) do
      if not ancestors[name] then
        ancestors[name] = true
        for _, effect in ipairs(parent.effects) do
          if effect.type == "unlock-recipe" then recipes[effect.recipe] = true end
        end
        visit(parent)
      end
    end
  end
  visit(technology)
  return ancestors, recipes
end

local function audit(check)
  -- Starter gear must be craftable from tick 0 without research gating.
  for _, starter_id in ipairs({ "er-starter-suit", "er-starter-roboport" }) do
    local r = prototypes.recipe[starter_id]
    check(r and r.enabled, starter_id .. " starts enabled at tick 0")
  end
  for _, gname in ipairs({ "er-vehicle-equipment-grid", "er-transport-equipment-grid" }) do
    local g = prototypes.equipment_grid[gname]
    check(g ~= nil and g.width == 8 and g.height == 6,
      gname .. " exposes 8x6 shared engineering + vehicle grid for ships & aircraft")
  end

  local main = prerequisites(prototypes.technology["er-launch-complex"])
  for name, recipes in pairs(unlocks) do
    local tech = prototypes.technology[name]
    check(tech and not main[name], name .. " is outside the ground launch path")
    if tech then
      local parents, available = prerequisites(tech)
      local function supplied(item)
        local source = source_recipe[item] or item
        local recipe = prototypes.recipe[source]
        if recipe and (recipe.enabled or available[source]) then
          for _, product in ipairs(recipe.products) do
            if product.name == item then return true end
          end
        end
        return false
      end
      local missing = {}
      for _, pack in ipairs(tech.research_unit_ingredients) do
        if not supplied(pack.name) then missing[#missing + 1] = pack.name end
      end
      local effects = {}
      for _, effect in ipairs(tech.effects) do
        if effect.type == "unlock-recipe" then effects[effect.recipe] = true end
      end
      for _, id in ipairs(recipes) do
        local recipe = prototypes.recipe[id]
        check(recipe and not recipe.enabled and effects[id] and game.forces.player.recipes[id].enabled,
          id .. " has a gated recipe unlocked by " .. name)
        if recipe then
          for _, part in ipairs(recipe.ingredients) do
            if not supplied(part.name) then missing[#missing + 1] = part.name end
          end
        end
      end
      if name == "er-field-roboport" and not supplied("construction-robot") then
        missing[#missing + 1] = "construction-robot"
      end
      local details = #missing > 0 and " (missing " .. table.concat(missing, ", ") .. ")" or ""
      check(#missing == 0, name .. " covers its inputs and research packs" .. details)
      check(not parents["rocket-silo"] and not parents["space-science-pack"] and not parents["military-science-pack"],
        name .. " requires only civilian ground research")
    end
  end
  local fitting = prototypes.technology["er-field-commissioning"].research_trigger
  check(fitting and fitting.type == "craft-item" and fitting.count == 1 and fitting.item.name == "er-engineering-exosuit",
    "Field fitting requires crafting an exosuit")
  check(prototypes.technology["er-field-engineering-1"].max_level == 3, "Extended reach stops after three levels")
end

local suits = {
  { "er-starter-suit", 6, 4, 10 },
  { "er-work-suit", 6, 6, 10 },
  { "er-mobility-armor", 8, 8, 20 },
  { "er-engineering-exosuit", 10, 12, 50 },
  { "modular-armor", 5, 5, 10 },
  { "power-armor", 6, 8, 20 },
  { "power-armor-mk2", 10, 10, 30 }
}

local compact_layout = {
  { "er-thermal-pack", 0, 0 }, { "er-field-roboport", 2, 0 },
  { "er-flux-shield", 0, 2 }, { "er-solar-concentrator", 2, 2 },
  { "er-servo-boots", 4, 0 }, { "er-flywheel-cell", 4, 2 },
  { "solar-panel-equipment", 4, 3 }
}

local exosuit_full_layout = {
  { "er-portable-fusion-core", 0, 0 },
  { "er-supercapacitor-bank", 4, 0 },
  { "er-field-roboport", 6, 0 },
  { "er-robo-fast-charger", 8, 0 },
  { "er-point-defense-turret", 4, 2 },
  { "er-portable-radar-scanner", 6, 2 },
  { "er-auto-repair-monitor", 8, 2 },
  { "er-starter-roboport", 0, 4 },
  { "er-flux-shield", 2, 4 },
  { "er-solar-concentrator", 4, 4 },
  { "er-servo-boots", 6, 4 },
  { "er-flywheel-cell", 7, 4 }
}

local function fit(check, slot, spec)
  local name, width, height, bonus = table.unpack(spec)
  slot.set_stack({ name = name, count = 1 })
  local grid = slot.grid or slot.create_grid()
  check(grid and grid.width == width and grid.height == height and slot.prototype.get_inventory_size_bonus() == bonus,
    name .. " grid (" .. width .. "x" .. height .. ") and inventory bonus (" .. bonus .. ")")
  if not grid then return end

  -- Personal armors must reject vehicle-only drivetrain overdrives.
  check(not grid.put({ name = "er-vehicle-overdrive", position = { 0, 0 } }),
    name .. " rejects vehicle-only er-vehicle-overdrive")

  local chosen = (name == "er-engineering-exosuit") and exosuit_full_layout or compact_layout
  local placed = {}
  for _, entry in ipairs(chosen) do
    local id, x, y = table.unpack(entry)
    local result = prototypes.item[id].place_as_equipment_result
    local equipment = result and grid.put({ name = result.name, position = { x, y } })
    if equipment and equipment.name == id then
      placed[#placed + 1] = equipment
    else
      check(false, name .. " cannot install " .. id)
    end
  end
  if name == "er-engineering-exosuit" then
    local core = grid.get({ 0, 0 })
    check(#placed == #chosen and grid.max_shield == 80 and grid.battery_capacity == 43000000
      and core ~= nil and math.abs(core.generator_power - 1200000 / 60) < 0.01,
      "er-engineering-exosuit accepts 1.2 MW fusion core + 43 MJ storage + full engineering suite")
  else
    check(#placed == #chosen and grid.max_shield == 80 and grid.battery_capacity == 3000000,
      name .. " accepts the mixed shared layout with an 80 HP shield and 3 MJ reserve")
  end
  check(not grid.put({ name = "er-flywheel-cell", position = { 1, 1 } }), name .. " rejects overlapping equipment")
  for _, equipment in ipairs(placed) do
    local id = equipment.name
    local removed = grid.take({ equipment = equipment })
    if not removed or removed.name ~= id or removed.count ~= 1 then
      check(false, name .. " failed to return " .. id)
    end
  end
  check(grid.count() == 0, name .. " returns the complete loadout")
  slot.clear()
end

local function swap_loadouts(check, inv)
  local quality = prototypes.quality.rare and "rare" or "normal"
  inv[1].set_stack({ name = "er-mobility-armor", quality = quality })
  inv[2].set_stack({ name = "power-armor" })
  local grid = inv[1].grid or inv[1].create_grid()
  local pack = grid.put({ name = "er-thermal-pack", quality = quality, position = { 0, 0 } })
  local cell = grid.put({ name = "er-flywheel-cell", quality = quality, position = { 2, 0 } })
  pack.burner.inventory.insert({ name = "coal", count = 4 })
  cell.energy = 1000000
  inv[1].swap_stack(inv[2])
  local stored = inv[2].grid
  check(inv[1].name == "power-armor" and inv[2].name == "er-mobility-armor" and stored
    and stored.get({ 0, 0 }).burner.inventory.get_item_count("coal") == 4
    and stored.get({ 2, 0 }).quality.name == quality and stored.available_in_batteries == 1000000,
    "Swapping armor retains fuel, charge and " .. quality .. " equipment")
end

-- Verify bidirectional transfer of all 12 shared ER modules between personal armor and vehicles
-- (car 6x6, tank 8x6, locomotive 8x6, er-cargo-ship 8x6, er-cargo-aircraft 8x6) while keeping
-- boots/exoskeletons armor-only and drivetrain overdrive vehicle-only.
-- Placed in dedicated western corridor x in [-158, -116], y in [-24, 44] so zero coordinates
-- overlap Suites 2..6 (x >= -100), PR-1b (x >= 88), PR-1a (x >= 160), or PR-1g (y <= -52).
local SHARED_MODULES = {
  "er-thermal-pack", "er-solar-concentrator", "er-portable-fusion-core",
  "er-flywheel-cell", "er-supercapacitor-bank",
  "er-starter-roboport", "er-field-roboport", "er-robo-fast-charger",
  "er-flux-shield", "er-point-defense-turret",
  "er-portable-radar-scanner", "er-auto-repair-monitor"
}

local function ensure_armor_arena(s)
  s.request_to_generate_chunks({ -138, 24 }, 3)
  s.force_generate_chunk_requests()
  local tiles = {}
  for x = -158, -116 do
    for y = -24, 72 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  s.set_tiles(tiles)
  for _, e in ipairs(s.find_entities({ { -158, -24 }, { -116, 72 } })) do
    if e.type ~= "character" then e.destroy() end
  end
end

local function check_vehicle_transfer(check, armor_slot)
  local s = game.surfaces[1]
  ensure_armor_arena(s)
  local quality = prototypes.quality.rare and "rare" or "normal"
  armor_slot.set_stack({ name = "er-engineering-exosuit", quality = quality })
  local agrid = armor_slot.grid or armor_slot.create_grid()

  local water_tiles = {}
  for wx = -152, -124 do
    for wy = -22, -18 do
      water_tiles[#water_tiles + 1] = { name = "water", position = { wx, wy } }
    end
  end
  s.set_tiles(water_tiles)

  for rx = -149, -127, 2 do
    s.create_entity({ name = "straight-rail", position = { rx, -13 }, direction = defines.direction.east, force = "player" })
    if prototypes.entity["er-water-straight-rail"] then
      s.create_entity({ name = "er-water-straight-rail", position = { rx, -19 }, direction = defines.direction.east, force = "player" })
    end
  end
  local car = assert(s.create_entity({ name = "car", position = { -146, -6 }, force = "player", raise_built = true }))
  local tank = assert(s.create_entity({ name = "tank", position = { -138, -6 }, force = "player", raise_built = true }))
  local loco = assert(s.create_entity({ name = "locomotive", position = { -138, -13 }, direction = defines.direction.east, force = "player", raise_built = true }))

  local vehicles = {
    { label = "car", ent = car, w = 6, h = 6 },
    { label = "tank", ent = tank, w = 8, h = 6 },
    { label = "locomotive", ent = loco, w = 8, h = 6 }
  }
  if prototypes.entity["er-cargo-ship"] then
    local ship = assert(s.create_entity({ name = "er-cargo-ship", position = { -138, -19 }, direction = defines.direction.east, force = "player", raise_built = true }))
    vehicles[#vehicles + 1] = { label = "er-cargo-ship", ent = ship, w = 8, h = 6 }
  end
  if prototypes.entity["er-cargo-aircraft"] then
    local plane = assert(s.create_entity({ name = "er-cargo-aircraft", position = { -126, -6 }, force = "player", raise_built = true }))
    vehicles[#vehicles + 1] = { label = "er-cargo-aircraft", ent = plane, w = 8, h = 6 }
  end

  for _, v in ipairs(vehicles) do
    local vg = v.ent.grid
    check(vg ~= nil and vg.width == v.w and vg.height == v.h,
      v.label .. " exposes " .. v.w .. "x" .. v.h .. " shared engineering grid")
    check(not vg.put({ name = "er-servo-boots", position = { 0, 0 } }),
      v.label .. " rejects armor-only er-servo-boots")
    check(not vg.put({ name = "exoskeleton-equipment", position = { 0, 0 } }),
      v.label .. " rejects armor-only exoskeleton-equipment")
    local od = vg.put({ name = "er-vehicle-overdrive", quality = quality, position = { 0, 0 } })
    check(od ~= nil and od.quality.name == quality, v.label .. " accepts er-vehicle-overdrive")
    vg.clear()

    local transferred = 0
    for _, mod_name in ipairs(SHARED_MODULES) do
      local from_armor = agrid.put({ name = mod_name, quality = quality, position = { 0, 0 } })
      if from_armor then
        local taken = agrid.take({ equipment = from_armor })
        local into_veh = taken and vg.put({ name = taken.name, quality = taken.quality, position = { 0, 0 } })
        if into_veh and into_veh.quality.name == quality then
          local back = vg.take({ equipment = into_veh })
          local restored = back and agrid.put({ name = back.name, quality = back.quality, position = { 0, 0 } })
          if restored then
            transferred = transferred + 1
            agrid.clear()
          end
        end
      end
    end
    check(transferred == #SHARED_MODULES,
      string.format("%s bidirectionally transfers all %d/%d shared modules with armor", v.label, transferred, #SHARED_MODULES))
  end

  for _, v in ipairs(vehicles) do
    if v.ent and v.ent.valid then v.ent.destroy({ raise_destroy = true }) end
  end
  for _, r in ipairs(s.find_entities_filtered({ area = { { -154, -23 }, { -122, -10 } } })) do
    if r.type ~= "character" then r.destroy() end
  end
  local restore_grass = {}
  for wx = -152, -124 do
    for wy = -22, -18 do
      restore_grass[#restore_grass + 1] = { name = "grass-1", position = { wx, wy } }
    end
  end
  s.set_tiles(restore_grass)
  armor_slot.clear()
end

local function setup_live_field_trials(check)
  local s = game.surfaces[1]
  local p = game.get_player(1)

  -- 1. Starter suit immediate personal construction from tick 1!
  check(p ~= nil and p.character ~= nil, "Test player character exists for starter suit trial")
  local ok_starter = remote.call("engineering_revolution", "equip_starter_loadout", p.index)
  local armor_inv = p.character.get_inventory(defines.inventory.character_armor)
  local sgrid = (not armor_inv.is_empty()) and armor_inv[1].grid or nil
  check(ok_starter and armor_inv[1].name == "er-starter-suit" and sgrid ~= nil
    and sgrid.available_in_batteries >= 19900000
    and p.character.get_main_inventory().get_item_count("construction-robot") >= 10
    and p.character.get_main_inventory().get_item_count("repair-pack") >= 10,
    "Starter loadout equips er-starter-suit with pre-charged 20 MJ battery, starter roboport, 10 bots and 10 repair packs")
  -- Re-calling equip_starter_loadout with occupied armor slot must return false without duplicating items.
  p.character.get_main_inventory().remove({ name = "repair-pack", count = 5 })
  local ok_dup = remote.call("engineering_revolution", "equip_starter_loadout", p.index)
  check((not ok_dup) and p.character.get_main_inventory().get_item_count("repair-pack") == 5,
    "equip_starter_loadout returns false without topping up consumables when armor slot is occupied")

  -- Keep player 1 at y = -20.5 (> 52 tiles north of chunk {-5, 1} y in [32, 63]) so player vision never charts {-5, 1}.
  p.teleport({ -124.5, -20.5 }, s)
  p.character.insert({ name = "wooden-chest", count = 2 })
  assert(s.create_entity({ name = "entity-ghost", inner_name = "wooden-chest", position = { -121.5, -20.5 }, force = "player" }))

  -- 2. Mobile construction car in chunk {-5, 1} ({-144, 54}) with fusion core + field roboport + fast charger + scanner + monitor + point defense!
  local base_car = assert(s.create_entity({ name = "car", position = { -144, 54 }, direction = defines.direction.north, force = "player", raise_built = true }))
  local cg = base_car.grid
  assert(cg.put({ name = "er-portable-fusion-core", position = { 0, 0 } }))
  local crp = assert(cg.put({ name = "er-field-roboport", position = { 4, 0 } }))
  crp.energy = crp.max_energy
  local cfc = assert(cg.put({ name = "er-robo-fast-charger", position = { 4, 2 } }))
  cfc.energy = cfc.max_energy
  local csc = assert(cg.put({ name = "er-portable-radar-scanner", position = { 0, 4 } }))
  csc.energy = csc.max_energy
  local cmn = assert(cg.put({ name = "er-auto-repair-monitor", position = { 2, 4 } }))
  cmn.energy = cmn.max_energy
  local cpd = assert(cg.put({ name = "er-point-defense-turret", position = { 4, 4 } }))
  cpd.energy = cpd.max_energy

  base_car.insert({ name = "construction-robot", count = 6 })
  -- Separate the durability meter from the working roboport. Otherwise a
  -- construction bot can take a partially spent pack during the observation.
  local meter = assert(s.create_entity({name="car", position={-153,17}, force="player", raise_built=true}))
  meter.destructible = false
  assert(meter.grid.put({name="er-portable-fusion-core", position={0,0}}))
  local field = assert(meter.grid.put({name="er-auto-repair-monitor", position={4,0}}))
  field.energy = field.max_energy
  meter.insert({ name = "repair-pack", count = 3 })
  local car_trunk = meter.get_inventory(defines.inventory.car_trunk)
  local first_pack = car_trunk and car_trunk.find_item_stack("repair-pack")
  if first_pack then first_pack.durability = 25 end -- exercises cross-stack partial durability drain (75 > 25)
  base_car.insert({ name = "steel-chest", count = 2 })

  -- Ghost chest for vehicle construction bots
  assert(s.create_entity({ name = "entity-ghost", inner_name = "steel-chest", position = { -139.5, 54.5 }, force = "player" }))
  local damaged_wall = assert(s.create_entity({ name = "stone-wall", position = { -153.5, 21.5 }, force = "player" }))
  damaged_wall.destructible = false
  damaged_wall.health = 100
  -- Stalled ER machine (< 2.0 T magnetic sorter -> status_level == "error") for engineering fault detection
  local fault_sorter = assert(s.create_entity({ name = "er-magnetic-sorter", position = { -149.5, 58.5 }, force = "player", raise_built = true }))
  fault_sorter.set_recipe("er-mag-sort-iron")
  -- Local ore patch + unchart chunk {-5, 1} (x in [-160, -129], y in [32, 63]) far outside player 1 vision!
  s.create_entity({ name = "iron-ore", position = { -141.5, 51.5 }, amount = 3200 })
  p.force.unchart_chunk({ -5, 1 }, s)
  check(not p.force.is_chunk_charted(s, { -5, 1 }),
    "Chunk {-5, 1} starts uncharted outside player vision before er-portable-radar-scanner sweep")
  -- Stationary biter within 18-tile point-defense range
  local biter = assert(s.create_entity({ name = "small-biter", position = { -138, 50 }, force = "enemy" }))
  biter.commandable.set_command({ type = defines.command.stop, distraction = defines.distraction.none })

  -- 3. Drivetrain Overdrive live speed trial (two cars driving North across clear grass x=-150 & x=-146, y=0 -> -18)
  local slow_car = assert(s.create_entity({ name = "car", position = { -150, 0 }, direction = defines.direction.north, force = "player", raise_built = true }))
  local fast_car = assert(s.create_entity({ name = "car", position = { -146, 0 }, direction = defines.direction.north, force = "player", raise_built = true }))
  slow_car.insert({ name = "coal", count = 10 })
  fast_car.insert({ name = "coal", count = 10 })
  local fbat = assert(fast_car.grid.put({ name = "er-supercapacitor-bank", position = { 0, 0 } }))
  fbat.energy = fbat.max_energy
  assert(fast_car.grid.put({ name = "er-vehicle-overdrive", position = { 2, 0 } }))

  storage.er_armor_live = {
    base_car = base_car,
    damaged_wall = damaged_wall, meter = meter,
    biter = biter,
    biter_start_hp = biter.health,
    slow_car = slow_car,
    fast_car = fast_car
  }
end

function M.step(tick)
  local live = storage.er_armor_live
  if not live then return end
  if tick > 1 and tick < 75 then
    if live.slow_car.valid then
      live.slow_car.riding_state = { acceleration = defines.riding.acceleration.accelerating, direction = defines.riding.direction.straight }
    end
    if live.fast_car.valid then
      live.fast_car.riding_state = { acceleration = defines.riding.acceleration.accelerating, direction = defines.riding.direction.straight }
    end
  elseif tick == 75 then
    if live.slow_car.valid then
      live.slow_car.riding_state = { acceleration = defines.riding.acceleration.braking, direction = defines.riding.direction.straight }
    end
    if live.fast_car.valid then
      live.fast_car.riding_state = { acceleration = defines.riding.acceleration.braking, direction = defines.riding.direction.straight }
    end
  end
end

function M.verify_live(check)
  local live = storage.er_armor_live
  if not live then return end
  local s = game.surfaces[1]
  local force = game.forces.player

  local player_built = s.find_entity("wooden-chest", { -121.5, -20.5 })
  check(player_built ~= nil, "Starter suit personal construction bots built wooden-chest immediately from tick 1")

  local car_built = s.find_entity("steel-chest", { -139.5, 54.5 })
  check(car_built ~= nil, "Mobile construction car autonomously built distant steel-chest ghost")

  local state_info = remote.call("engineering_revolution", "get_equipment_carrier_state", { unit_number = live.base_car.unit_number })
  local measured = remote.call("engineering_revolution", "get_equipment_carrier_state", {unit_number=live.meter.unit_number})
  local healed = (measured and measured.monitor and measured.monitor.total_repaired_hp) or 0
  check(live.damaged_wall.valid and live.damaged_wall.health == 350 and healed == 250,
    string.format("er-auto-repair-monitor directly repaired damaged wall (hp=%.0f/350, monitor_healed=%.0f)",
      live.damaged_wall.health, healed))
  local trunk = live.meter.get_inventory(defines.inventory.car_trunk)
  local pack_stack = trunk and trunk.find_item_stack("repair-pack")
  check(pack_stack ~= nil and trunk.get_item_count("repair-pack") == 2 and pack_stack.durability == 200,
    "er-auto-repair-monitor drained durability across partial repair-pack stack boundary (no free HP)")

  check(state_info and state_info.scanner and (state_info.scanner.resources["iron-ore"] or 0) >= 3200
    and force.is_chunk_charted(s, { -5, 1 }),
    "er-portable-radar-scanner charted surrounding chunks and surveyed local iron-ore deposit")
  check(state_info and state_info.monitor and (state_info.monitor.fault_count or 0) >= 1
    and state_info.monitor.last_fault_name == "er-magnetic-sorter",
    "er-auto-repair-monitor detected nearby stalled er-magnetic-sorter engineering fault")

  check((not live.biter.valid) or (live.biter.health < live.biter_start_hp),
    "er-point-defense-turret automatically intercepted nearby enemy biter")

  check(live.fast_car.valid and live.slow_car.valid
    and live.fast_car.grid.movement_bonus >= 0.24
    and live.fast_car.position.y < live.slow_car.position.y - 0.8,
    string.format("er-vehicle-overdrive boosted car distance (fast_y=%.2f vs base_y=%.2f, bonus=%.2f)",
      live.fast_car.position.y, live.slow_car.position.y, live.fast_car.grid.movement_bonus))
end

function M.run(check)
  local inv = game.create_inventory(2)
  local ok, err = pcall(function()
    audit(check)
    for _, suit in ipairs(suits) do fit(check, inv[1], suit) end
    swap_loadouts(check, inv)
    check_vehicle_transfer(check, inv[1])
    setup_live_field_trials(check)
  end)
  inv.destroy()
  if not ok then check(false, "Armor checks interrupted by " .. tostring(err)) end
end

return M
