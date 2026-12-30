-- Factorio: Megastructures — Headless Verification Suite for Issue #32 (Macro-Transport)
-- Verifies:
--  1. Strict 3 generic stations contract (no dedicated fuel stations, no custom auto supply/demand dispatcher).
--  2. Water-rail shipping lane placement on water + mutual shoreline isolation from land rails/stops.
--  3. Ocean Freighter Tug (`er-cargo-ship`, 8x6 grid) + 120-slot filtered `er-cargo-barge` + 150,000 L
--     `er-tanker-barge` sailing between `er-port`s on native `LuaSchedule` + conditional refueling
--     `ScheduleInterrupt` + direct shoreline Port <-> Land Train intermodal transfer via inserter & pump.
--  4. Free-flight `er-cargo-aircraft` (60 filtered slots, 8x6 grid, `collision_mask = {}`) flying
--     straight across ocean water, cliffs, and walls between `er-airport`s with zero route infra,
--     physical inserter filtered cargo & refueling while parked, conditional refueling interrupt,
--     circuit-disabled airport wait & automatic recovery, GUI construction, and settings copy/paste.

local M = {}

local function get_rigs()
  storage.transport_rigs = storage.transport_rigs or {}
  return storage.transport_rigs
end

local function place(surface, spec, assert_true)
  spec.force = spec.force or "player"
  spec.raise_built = true
  local ent = surface.create_entity(spec)
  if assert_true and not (ent and ent.valid) then
    assert_true(false, string.format("Transport test failed to place %s at (%.1f, %.1f)",
      tostring(spec.name), spec.position[1], spec.position[2]))
  end
  return ent
end

local function set_combinator_signal(comb, sig_type, sig_name, count)
  local cb = comb.get_or_create_control_behavior()
  local sec = cb.sections[1] or cb.add_section()
  if count and count ~= 0 then
    sec.set_slot(1, { value = { type = sig_type, name = sig_name, quality = "normal" }, min = count })
  else
    sec.clear_slot(1)
  end
end

function M.setup(surface, assert_true, tlog)
  tlog("=== SUITE 7 (Issue #32): Macro-Transport Setup (Maritime Water-Rail + Intermodal + Aviation) ===")

  -- Generate isolated northern coastal & ocean sector: x in [-112, 112], y in [-148, -52]
  -- Shoreline is at even rail boundary y = -100 (y < -100 is deep ocean water; y >= -100 is coastal land,
  -- plus two isolated offshore islands at (-60, -128) and (0, -128) surrounded completely by water).
  surface.request_to_generate_chunks({ 0, -100 }, 5)
  surface.force_generate_chunk_requests()

  local tiles = {}
  for x = -112, 112 do
    for y = -148, -52 do
      local is_island_a = (x >= -67 and x <= -53 and y >= -135 and y <= -121)
      local is_island_b = (x >= -7 and x <= 7 and y >= -135 and y <= -121)
      local tname = ((y < -100) and not is_island_a and not is_island_b) and "water" or "grass-1"
      tiles[#tiles + 1] = { name = tname, position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  for _, e in ipairs(surface.find_entities({ { -112, -148 }, { 112, -52 } })) do
    if e.type ~= "character" then e.destroy() end
  end

  -- Dedicated local electric power hubs for shoreline cranes, pumps, and airport inserters
  for _, pos in ipairs({
    { -76, -90 }, { -32, -90 }, { -4, -90 },
    { -60, -122 }, { 0, -122 }, { 60, -64 }
  }) do
    local eei = surface.create_entity{ name = "electric-energy-interface", position = pos, force = "player" }
    eei.electric_buffer_size = 1e9
    eei.power_production = 5e7
    eei.energy = 1e9
    surface.create_entity{ name = "substation", position = { pos[1], pos[2] - 3 }, force = "player" }
    surface.create_entity{ name = "substation", position = { pos[1] + 8, pos[2] - 3 }, force = "player" }
    surface.create_entity{ name = "substation", position = { pos[1] - 8, pos[2] - 3 }, force = "player" }
  end

  -- --------------------------------------------------------------------------
  -- 1. Strict 3 Generic Stations & Prototype Contract Assertions
  -- --------------------------------------------------------------------------
  assert_true(prototypes.entity["train-stop"] ~= nil
    and prototypes.entity["er-port"] ~= nil
    and prototypes.entity["er-airport"] ~= nil,
    "Transport: 3 generic stations exist (train-stop, er-port, er-airport)")

  for _, forbidden in ipairs({
    "er-fuel-station", "er-refuel-station", "er-fuel-port", "er-refuel-port",
    "er-fuel-airport", "er-refuel-airport", "er-logistics-dispatcher"
  }) do
    assert_true(prototypes.entity[forbidden] == nil and prototypes.item[forbidden] == nil,
      "Transport: zero dedicated fuel station / auto-dispatcher bloat (" .. forbidden .. ")")
  end

  for _, wr in ipairs({
    "er-water-straight-rail", "er-water-half-diagonal-rail",
    "er-water-curved-rail-a", "er-water-curved-rail-b"
  }) do
    assert_true(prototypes.entity[wr] ~= nil, "Transport: water rail prototype exists: " .. wr)
  end

  -- --------------------------------------------------------------------------
  -- 2. Water-Rail Buildability & Mutual Shoreline Isolation Assertions
  -- --------------------------------------------------------------------------
  local wr_on_water = surface.can_place_entity{
    name = "er-water-straight-rail", position = { -95, -105 }, direction = defines.direction.east, force = "player"
  }
  local wr_on_land = surface.can_place_entity{
    name = "er-water-straight-rail", position = { -95, -85 }, direction = defines.direction.east, force = "player"
  }
  local lr_on_land = surface.can_place_entity{
    name = "straight-rail", position = { -95, -85 }, direction = defines.direction.east, force = "player"
  }
  local lr_on_water = surface.can_place_entity{
    name = "straight-rail", position = { -95, -105 }, direction = defines.direction.east, force = "player"
  }
  assert_true(wr_on_water and (not wr_on_land), "Transport: er-shipping-lane builds strictly on water tiles")
  assert_true(lr_on_land and (not lr_on_water), "Transport: land straight-rail builds strictly on ground tiles")

  -- Test perpendicular shoreline end-to-end rail merge guard:
  -- Place land rail at (-105, -99) facing North (ends at y = -100 shoreline), then try placing water rail at (-105, -101) facing North!
  local test_lr = surface.create_entity{
    name = "straight-rail", position = { -105, -99 }, direction = defines.direction.north, force = "player", raise_built = true
  }
  local merged_wr = surface.create_entity{
    name = "er-water-straight-rail", position = { -105, -101 }, direction = defines.direction.north, force = "player", raise_built = true
  }
  local spilled_items = surface.find_entities_filtered{
    area = { { -110, -106 }, { -100, -96 } },
    type = "item-entity"
  }
  assert_true(test_lr ~= nil and test_lr.valid and (merged_wr == nil or not merged_wr.valid),
    "Transport: perpendicular shoreline water-rail <-> land-rail merge is strictly blocked")
  assert_true(#spilled_items == 0,
    "Transport: rejected script_raised_built shoreline rail spawns zero free items on ground")
  if test_lr and test_lr.valid then test_lr.destroy() end

  -- --------------------------------------------------------------------------
  -- 3. Coastal Waterway Shipping Channel + 3 Generic Seaports + Intermodal Land Rail
  --    Waterway runs East along y = -101 from x = -101 to x = +55.
  -- --------------------------------------------------------------------------
  for x = -101, 55, 2 do
    place(surface, { name = "er-water-straight-rail", position = { x, -101 }, direction = defines.direction.east }, assert_true)
  end
  for x = -5, 45, 2 do
    place(surface, { name = "straight-rail", position = { x, -97 }, direction = defines.direction.east }, assert_true)
  end

  -- Verify rolling stock mutual collision isolation (`er-waterway-layer` vs `er-land-rail-layer`)
  local ship_can_water = surface.can_place_entity{ name = "er-cargo-ship", position = { -90, -101 }, direction = defines.direction.east, force = "player" }
  local ship_can_land  = surface.can_place_entity{ name = "er-cargo-ship", position = { 10, -97 }, direction = defines.direction.east, force = "player" }
  local loco_can_land  = surface.can_place_entity{ name = "locomotive", position = { 10, -97 }, direction = defines.direction.east, force = "player" }
  local loco_can_water = surface.can_place_entity{ name = "locomotive", position = { -90, -101 }, direction = defines.direction.east, force = "player" }
  assert_true(ship_can_water and (not ship_can_land), "Transport: er-cargo-ship allowed on water-rail and blocked on land-rail")
  assert_true(loco_can_land and (not loco_can_water), "Transport: land locomotive allowed on land-rail and blocked on water-rail")

  -- Verify stop-binding guard: land train-stop cannot snap to water-rail; er-port cannot snap to land-rail
  local bad_tstop = surface.create_entity{
    name = "train-stop", position = { -85, -99 }, direction = defines.direction.east, force = "player", raise_built = true
  }
  local bad_port = surface.create_entity{
    name = "er-port", position = { 35, -95 }, direction = defines.direction.east, force = "player", raise_built = true
  }
  assert_true((bad_tstop == nil or not bad_tstop.valid) and (bad_port == nil or not bad_port.valid),
    "Transport: train-stop rejected on waterway and er-port rejected on land railway")

  -- Port 1: `PortSupply` at (-65, -99) -> docked ship=-68, cbarge=-75, tbarge=-82
  local port_supply = place(surface, { name = "er-port", position = { -65, -99 }, direction = defines.direction.east }, assert_true)
  port_supply.backer_name = "PortSupply"

  local sup_chest1 = place(surface, { name = "steel-chest", position = { -75.5, -98.5 } }, assert_true)
  sup_chest1.insert({ name = "iron-plate", count = 100 })
  sup_chest1.insert({ name = "stone", count = 100 }) -- must be rejected by cargo-barge slot filters!
  local sup_chest2 = place(surface, { name = "steel-chest", position = { -74.5, -98.5 } }, assert_true)
  sup_chest2.insert({ name = "copper-plate", count = 100 })
  sup_chest2.insert({ name = "stone", count = 100 })
  place(surface, { name = "fast-inserter", position = { -75.5, -99.5 }, direction = defines.direction.south }, assert_true)
  place(surface, { name = "fast-inserter", position = { -74.5, -99.5 }, direction = defines.direction.south }, assert_true)

  local sup_fluid = place(surface, { name = "infinity-pipe", position = { -82.5, -97.5 } }, assert_true)
  sup_fluid.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  place(surface, { name = "pump", position = { -82.5, -99.0 }, direction = defines.direction.north }, assert_true)

  -- Port 2: `PortBunker` (Generic `er-port` acting as refueling depot solely via adjacent coal inserter!) at (-35, -99) -> docked ship=-38
  local port_bunker = place(surface, { name = "er-port", position = { -35, -99 }, direction = defines.direction.east }, assert_true)
  port_bunker.backer_name = "PortBunker"
  local bunker_chest = place(surface, { name = "steel-chest", position = { -38.5, -98.5 } }, assert_true)
  bunker_chest.insert({ name = "coal", count = 50 })
  place(surface, { name = "fast-inserter", position = { -38.5, -99.5 }, direction = defines.direction.south }, assert_true)
  local bunker_chest2 = place(surface, { name = "steel-chest", position = { -37.5, -98.5 } }, assert_true)
  bunker_chest2.insert({ name = "coal", count = 50 })
  place(surface, { name = "fast-inserter", position = { -37.5, -99.5 }, direction = defines.direction.south }, assert_true)

  -- Port 3: `PortIntermodal` at (+5, -99) + parallel Land `train-stop` `RailIntermodal` at (+5, -95)
  -- Docked barges at y=-101: ship=+2, cbarge=-5, tbarge=-12
  -- Docked land train at y=-97: loco=+2, cargo-wagon=-5, fluid-wagon=-12
  local port_intermodal = place(surface, { name = "er-port", position = { 5, -99 }, direction = defines.direction.east }, assert_true)
  port_intermodal.backer_name = "PortIntermodal"
  local rail_intermodal = place(surface, { name = "train-stop", position = { 5, -95 }, direction = defines.direction.east }, assert_true)
  rail_intermodal.backer_name = "RailIntermodal"

  for x = -25, -7, 2 do
    place(surface, { name = "straight-rail", position = { x, -97 }, direction = defines.direction.east }, assert_true)
  end

  local land_loco = place(surface, { name = "locomotive", position = { 2, -97 }, direction = defines.direction.east }, assert_true)
  local land_cwagon = place(surface, { name = "cargo-wagon", position = { -5, -97 }, direction = defines.direction.east }, assert_true)
  local land_fwagon = place(surface, { name = "fluid-wagon", position = { -12, -97 }, direction = defines.direction.east }, assert_true)
  land_loco.insert({ name = "coal", count = 10 })
  land_loco.train.schedule = {
    current = 1,
    records = {
      { station = "RailIntermodal", wait_conditions = { { type = "time", ticks = 60000 } } }
    }
  }
  land_loco.train.manual_mode = false

  -- Direct shoreline quay cranes (`long-handed-inserter` + `pump`) bridging `er-port` barges -> land `train-stop` wagons!
  place(surface, { name = "long-handed-inserter", position = { -5.5, -99.0 }, direction = defines.direction.north }, assert_true)
  place(surface, { name = "long-handed-inserter", position = { -4.5, -99.0 }, direction = defines.direction.north }, assert_true)
  place(surface, { name = "pump", position = { -12.5, -99.0 }, direction = defines.direction.south }, assert_true)

  -- Spawn Ocean Freighter Tug + 120-slot Cargo Barge + 150,000 L Tanker Barge 8 tiles West of PortSupply
  local ship_e = place(surface, { name = "er-cargo-ship", position = { -76, -101 }, direction = defines.direction.east }, assert_true)
  local cbarge = place(surface, { name = "er-cargo-barge", position = { -83, -101 }, direction = defines.direction.east }, assert_true)
  local tbarge = place(surface, { name = "er-tanker-barge", position = { -90, -101 }, direction = defines.direction.east }, assert_true)

  -- Verify 8x6 grid on ship, 120 slots on cargo-barge, 150,000 L capacity on tanker-barge
  assert_true(ship_e.grid ~= nil and ship_e.grid.width == 8 and ship_e.grid.height == 6,
    "Transport: er-cargo-ship has 8x6 engineering equipment grid")
  local ship_batt = ship_e.grid.put({ name = "battery-equipment" })
  assert_true(ship_batt ~= nil, "Transport: er-cargo-ship accepts shared armor/engineering equipment")

  local cb_inv = cbarge.get_inventory(defines.inventory.cargo_wagon)
  assert_true(cb_inv ~= nil and #cb_inv == 120 and cb_inv.supports_filters(),
    "Transport: er-cargo-barge has 120 filterable cargo slots")
  assert_true(tbarge.prototype.fluid_capacity == 150000,
    "Transport: er-tanker-barge has 150,000 L fluid capacity")

  -- Configure mixed & reserved cargo filters on er-cargo-barge (slots 1..2 = iron, 3..4 = copper, bar at slot 5)
  cb_inv.set_filter(1, "iron-plate")
  cb_inv.set_filter(2, "iron-plate")
  cb_inv.set_filter(3, "copper-plate")
  cb_inv.set_filter(4, "copper-plate")
  cb_inv.set_bar(5)

  -- Also verify curved & half-diagonal water rails build cleanly on open ocean water and block on land
  for _, rname in ipairs({ "er-water-half-diagonal-rail", "er-water-curved-rail-a", "er-water-curved-rail-b" }) do
    local ok_w = surface.can_place_entity{ name = rname, position = { -95, -135 }, direction = defines.direction.north, force = "player" }
    local ok_l = surface.can_place_entity{ name = rname, position = { -95, -75 }, direction = defines.direction.north, force = "player" }
    assert_true(ok_w and (not ok_l), "Transport: " .. rname .. " builds on water and blocks on land")
  end

  -- Seed 2 coal + 50 kJ active burn so ship visits PortSupply first (2 >= 2), burns down to 1 coal en-route,
  -- and triggers native `MaritimeBunkerRefuel` (`coal < 2`) upon departing PortSupply for PortIntermodal!
  ship_e.insert({ name = "coal", count = 2 })
  if ship_e.burner then
    ship_e.burner.currently_burning = "coal"
    ship_e.burner.remaining_burning_fuel = 50000
  end
  local m_sched = ship_e.train.get_schedule()
  m_sched.set_records({
    {
      station = "PortSupply",
      wait_conditions = {
        {
          type = "item_count",
          compare_type = "and",
          condition = { first_signal = { type = "item", name = "iron-plate" }, comparator = ">=", constant = 6 }
        },
        {
          type = "item_count",
          compare_type = "and",
          condition = { first_signal = { type = "item", name = "copper-plate" }, comparator = ">=", constant = 6 }
        },
        {
          type = "fluid_count",
          compare_type = "and",
          condition = { first_signal = { type = "fluid", name = "water" }, comparator = ">=", constant = 2000 }
        }
      }
    },
    {
      station = "PortIntermodal",
      wait_conditions = {
        { type = "time", compare_type = "and", ticks = 60000 }
      }
    }
  })
  m_sched.add_interrupt({
    name = "MaritimeBunkerRefuel",
    inside_interrupt = false,
    conditions = {
      {
        type = "fuel_item_count_all",
        compare_type = "and",
        condition = { first_signal = { type = "item", name = "coal" }, comparator = "<", constant = 2 }
      }
    },
    targets = {
      {
        station = "PortBunker",
        wait_conditions = {
          {
            type = "fuel_item_count_all",
            compare_type = "and",
            condition = { first_signal = { type = "item", name = "coal" }, comparator = ">=", constant = 8 }
          }
        }
      }
    }
  })
  m_sched.go_to_station(1)
  ship_e.train.manual_mode = false

  -- --------------------------------------------------------------------------
  -- 4. Free-Flight Aviation Setup (Zero Route Infrastructure Across Ocean & Walls!)
  -- --------------------------------------------------------------------------
  -- Build a solid wall/obstacle barrier along y = -82 between ocean islands and AirDropoff
  for wx = 30, 85 do
    surface.create_entity{ name = "stone-wall", position = { wx + 0.5, -82.5 }, force = "player" }
  end

  -- Airport 1: `AirSupply` on offshore Island A (-60, -128)
  local air_supply = place(surface, { name = "er-airport", position = { -60, -128 } }, assert_true)
  remote.call("engineering_revolution", "set_airport_config", air_supply.unit_number, {
    station_name = "AirSupply",
    enabled = true
  })
  local air_sup_chest1 = place(surface, { name = "steel-chest", position = { -55.5, -128.5 } }, assert_true)
  air_sup_chest1.insert({ name = "iron-plate", count = 100 })
  air_sup_chest1.insert({ name = "stone", count = 100 }) -- must be rejected by aircraft trunk filters!
  local air_sup_chest2 = place(surface, { name = "steel-chest", position = { -55.5, -127.5 } }, assert_true)
  air_sup_chest2.insert({ name = "copper-plate", count = 100 })
  air_sup_chest2.insert({ name = "stone", count = 100 })
  place(surface, { name = "fast-inserter", position = { -56.5, -128.5 }, direction = defines.direction.east }, assert_true)
  place(surface, { name = "fast-inserter", position = { -56.5, -127.5 }, direction = defines.direction.east }, assert_true)

  -- Airport 2: `AirFuelDepot` on offshore Island B (0, -128) — generic airport with aviation fuel chest + inserter!
  local air_fuel = place(surface, { name = "er-airport", position = { 0, -128 } }, assert_true)
  remote.call("engineering_revolution", "set_airport_config", air_fuel.unit_number, {
    station_name = "AirFuelDepot",
    enabled = true
  })
  local air_fuel_chest = place(surface, { name = "steel-chest", position = { 4.5, -127.5 } }, assert_true)
  air_fuel_chest.insert({ name = "er-aviation-fuel", count = 20 })
  place(surface, { name = "fast-inserter", position = { 3.5, -127.5 }, direction = defines.direction.east }, assert_true)

  -- Airport 3: `AirDropoff` inland at (+60, -72), wired to circuit combinator (initially DISABLED: signal-green = 0!)
  local air_dropoff = place(surface, { name = "er-airport", position = { 60, -72 } }, assert_true)
  local air_drop_comb = place(surface, { name = "constant-combinator", position = { 60.5, -67.5 } }, assert_true)
  set_combinator_signal(air_drop_comb, "virtual", "signal-green", 0)
  local w_comb = air_drop_comb.get_wire_connector(defines.wire_connector_id.circuit_red, true)
  local w_pad  = air_dropoff.get_wire_connector(defines.wire_connector_id.circuit_red, true)
  w_comb.connect_to(w_pad, false)

  remote.call("engineering_revolution", "set_airport_config", air_dropoff.unit_number, {
    station_name = "AirDropoff",
    enabled = true,
    circuit_enable = true,
    circuit_condition = {
      first_signal = { type = "virtual", name = "signal-green" },
      comparator = ">",
      constant = 0
    },
    aircraft_limit = 1
  })

  local air_out_chest1 = place(surface, { name = "steel-chest", position = { 55.5, -72.5 } }, assert_true)
  local air_out_chest2 = place(surface, { name = "steel-chest", position = { 55.5, -71.5 } }, assert_true)
  place(surface, { name = "fast-inserter", position = { 56.5, -72.5 }, direction = defines.direction.east }, assert_true)
  place(surface, { name = "fast-inserter", position = { 56.5, -71.5 }, direction = defines.direction.east }, assert_true)

  -- Spawn Free-Flight Cargo Aircraft on `AirSupply`
  local aircraft = place(surface, { name = "er-cargo-aircraft", position = { -60, -128 } }, assert_true)
  local ac_trunk = aircraft.get_inventory(defines.inventory.car_trunk)
  assert_true(ac_trunk ~= nil and #ac_trunk == 60 and ac_trunk.supports_filters(),
    "Transport: er-cargo-aircraft has 60 filterable car_trunk slots")
  assert_true(aircraft.grid ~= nil and aircraft.grid.width == 8 and aircraft.grid.height == 6,
    "Transport: er-cargo-aircraft has 8x6 engineering equipment grid")
  local ac_batt = aircraft.grid.put({ name = "battery-equipment" })
  local ac_robo = aircraft.grid.put({ name = "er-field-roboport" })
  assert_true(ac_batt ~= nil and ac_robo ~= nil,
    "Transport: er-cargo-aircraft accepts shared battery + field roboport equipment")

  -- Filter slot 1 to iron-plate, slot 2 to copper-plate, and lock slots 3..60 via er-aircraft-slot-lock!
  ac_trunk.set_filter(1, "iron-plate")
  ac_trunk.set_filter(2, "copper-plate")
  for slot = 3, 60 do
    ac_trunk.set_filter(slot, "er-aircraft-slot-lock")
  end

  -- Seed 2 er-aviation-fuel (`< 4`) so conditional refueling interrupt fires upon departing AirSupply!
  aircraft.get_inventory(defines.inventory.fuel).insert({ name = "er-aviation-fuel", count = 2 })

  local ok_sched = remote.call("engineering_revolution", "set_aircraft_schedule", aircraft.unit_number, {
    current = 1,
    paused = false,
    records = {
      {
        station = "AirSupply",
        wait_conditions = {
          {
            type = "item_count",
            compare_type = "and",
            condition = { first_signal = { type = "item", name = "iron-plate" }, comparator = ">=", constant = 4 }
          },
          {
            type = "item_count",
            compare_type = "and",
            condition = { first_signal = { type = "item", name = "copper-plate" }, comparator = ">=", constant = 4 }
          }
        }
      },
      {
        station = "AirDropoff",
        wait_conditions = {
          { type = "empty", compare_type = "and" }
        }
      }
    },
    interrupts = {
      {
        name = "AviationRefuel",
        inside_interrupt = false,
        conditions = {
          {
            type = "fuel_item_count_all",
            compare_type = "and",
            condition = { comparator = "<", constant = 4 }
          }
        },
        targets = {
          {
            station = "AirFuelDepot",
            wait_conditions = {
              {
                type = "fuel_item_count_all",
                compare_type = "and",
                condition = { comparator = ">=", constant = 6 }
              }
            }
          }
        }
      }
    }
  })
  assert_true(ok_sched == true, "Transport: set unified ScheduleRecord + ScheduleInterrupt on er-cargo-aircraft")

  -- GUI smoke test + Shift-copy settings test on aircraft & airport
  local player = game.get_player(1)
  if player and player.valid then
    local saved_pos = player.position
    player.teleport({ -57, -128 })
    player.opened = aircraft
    assert_true(player.gui.relative["er_aircraft_schedule_frame"] ~= nil,
      "Transport GUI: opening er-cargo-aircraft attaches relative schedule & interrupt panel")
    player.teleport({ 57, -72 })
    player.opened = air_dropoff
    assert_true(player.gui.relative["er_airport_config_frame"] ~= nil,
      "Transport GUI: opening er-airport attaches relative airport configuration panel")
    player.opened = nil
    assert_true(remote.call("engineering_revolution", "focus_inspector", player.index, port_supply.unit_number) == true
      and remote.call("engineering_revolution", "focus_inspector", player.index, ship_e.unit_number) == true
      and remote.call("engineering_revolution", "focus_inspector", player.index, air_dropoff.unit_number) == true
      and remote.call("engineering_revolution", "focus_inspector", player.index, aircraft.unit_number) == true,
      "Transport GUI: focus_inspector resolves er-port, er-cargo-ship, er-airport, and er-cargo-aircraft via gui.lua")
    remote.call("engineering_revolution", "focus_inspector", player.index, nil)
    player.teleport(saved_pos)
  end

  local clone_plane = place(surface, { name = "er-cargo-aircraft", position = { -60, -90 } }, assert_true)
  clone_plane.copy_settings(aircraft, player)
  local copied_sched = remote.call("engineering_revolution", "get_aircraft_schedule", clone_plane.unit_number)
  local copied_f1 = clone_plane.get_inventory(defines.inventory.car_trunk).get_filter(1)
  local copied_f1_name = type(copied_f1) == "table" and copied_f1.name or copied_f1
  assert_true(copied_sched ~= nil and #copied_sched.records == 2 and #copied_sched.interrupts == 1 and copied_f1_name == "iron-plate",
    "Transport: copy_settings between er-cargo-aircraft copies schedule, interrupts, and cargo filters")

  -- Exercise remaining unified wait conditions (`full` with slot-locks, `time_passed`, `inactivity`, `circuit_condition`, `destination_full`)
  -- on a dedicated auxiliary pad + test aircraft so every WaitConditionType in the spec is verified!
  local aux_pad_a = place(surface, { name = "er-airport", position = { -90, -72 } }, assert_true)
  local aux_pad_b = place(surface, { name = "er-airport", position = { -72, -72 } }, assert_true)
  local aux_comb  = place(surface, { name = "constant-combinator", position = { -90.5, -67.5 } }, assert_true)
  set_combinator_signal(aux_comb, "virtual", "signal-A", 0)
  aux_comb.get_wire_connector(defines.wire_connector_id.circuit_green, true)
    .connect_to(aux_pad_a.get_wire_connector(defines.wire_connector_id.circuit_green, true), false)

  remote.call("engineering_revolution", "set_airport_config", aux_pad_a.unit_number, {
    station_name = "AuxPadA",
    enabled = true
  })
  remote.call("engineering_revolution", "set_airport_config", aux_pad_b.unit_number, {
    station_name = "AuxPadB",
    enabled = true,
    aircraft_limit = 0 -- initially full (limit = 0) to verify `destination_full` wait & recovery!
  })

  -- Pre-fill slot 1 to full stack (100 iron-plate) and lock slots 2..60 so `full` is satisfied;
  -- require `time_passed >= 30`, `inactivity >= 30`, AND `circuit_condition` (`signal-A >= 5`)!
  clone_plane.teleport({ -90, -72 })
  local aux_trunk = clone_plane.get_inventory(defines.inventory.car_trunk)
  aux_trunk.set_filter(1, "iron-plate")
  for slot = 2, 60 do aux_trunk.set_filter(slot, "er-aircraft-slot-lock") end
  aux_trunk.insert({ name = "iron-plate", count = 100 })
  clone_plane.get_inventory(defines.inventory.fuel).insert({ name = "er-aviation-fuel", count = 5 })

  remote.call("engineering_revolution", "set_aircraft_schedule", clone_plane.unit_number, {
    current = 1,
    paused = false,
    records = {
      {
        station = "AuxPadA",
        wait_conditions = {
          { type = "full", compare_type = "and" },
          { type = "time_passed", ticks = 30, compare_type = "and" },
          { type = "inactivity", ticks = 30, compare_type = "and" },
          {
            type = "circuit_condition",
            compare_type = "and",
            condition = { first_signal = { type = "virtual", name = "signal-A" }, comparator = ">=", constant = 5 }
          }
        }
      },
      {
        station = "AuxPadB",
        wait_conditions = { { type = "time", ticks = 60000 } }
      }
    },
    interrupts = {}
  })

  -- Regression checks for P2/P3 edge cases:
  -- (a) Zero-fuel interrupt rollback (must not insert orphan temp records) & read-only empty-target GUI render
  -- (b) Parked pad-contact release when manually driven/moved outside PAD_SNAP_RADIUS
  local edge_pad = place(surface, { name = "er-airport", position = { -90, -58 } }, assert_true)
  remote.call("engineering_revolution", "set_airport_config", edge_pad.unit_number, {
    station_name = "EdgePad",
    circuit_enable = true,
    circuit_condition = {
      first_signal = { type = "virtual", name = "signal-A" },
      second_signal = { type = "virtual", name = "signal-C" },
      comparator = ">="
    }
  })
  local dry_plane = place(surface, { name = "er-cargo-aircraft", position = { -90, -58 } }, assert_true)
  remote.call("engineering_revolution", "set_aircraft_schedule", dry_plane.unit_number, {
    current = 1,
    paused = false,
    records = { { station = "AirSupply", wait_conditions = { { type = "empty" } } } },
    interrupts = {
      { name = "EmptyTargetIntr", conditions = { { type = "empty" } }, targets = {} },
      { name = "DryRefuel", conditions = { { type = "empty" } }, targets = { { station = "AirFuelDepot", wait_conditions = { { type = "fuel_full" } } } } }
    }
  })
  if player and player.valid then
    local sp = player.position
    player.teleport({ -87, -58 })
    player.opened = dry_plane
    player.opened = nil
    player.teleport(sp)
  end
  local dry_sched = remote.call("engineering_revolution", "get_aircraft_schedule", dry_plane.unit_number)
  local dry_state = remote.call("engineering_revolution", "get_aircraft_state", dry_plane.unit_number)
  assert_true(dry_sched ~= nil and #dry_sched.records == 1 and #(dry_sched.interrupts[1].targets or {}) == 0
    and dry_state ~= nil and dry_state.status_reason == "no_fuel",
    "Transport Edge: zero-fuel interrupt rolls back temp stops and opening GUI keeps empty interrupt targets read-only")

  local edge_cb = edge_pad.get_or_create_control_behavior()
  local edge_sec = edge_cb and edge_cb.sections[1]
  local slot1 = edge_sec and edge_sec.get_slot(1)
  assert_true(not (slot1 and slot1.value),
    "Transport Edge: airport suppresses signal-C telemetry when circuit_condition.second_signal reads signal-C")

  dry_plane.teleport({ -78, -58 })
  remote.call("engineering_revolution", "set_aircraft_schedule", dry_plane.unit_number, {
    current = 1, paused = true, records = {}, interrupts = {}
  })

  local rigs = get_rigs()
  rigs.ship = ship_e
  rigs.cbarge = cbarge
  rigs.tbarge = tbarge
  rigs.port_supply = port_supply
  rigs.port_bunker = port_bunker
  rigs.port_intermodal = port_intermodal
  rigs.land_cwagon = land_cwagon
  rigs.land_fwagon = land_fwagon
  rigs.air_supply = air_supply
  rigs.air_fuel = air_fuel
  rigs.air_dropoff = air_dropoff
  rigs.air_drop_comb = air_drop_comb
  rigs.air_out_chest1 = air_out_chest1
  rigs.air_out_chest2 = air_out_chest2
  rigs.aircraft = aircraft
  rigs.aux_plane = clone_plane
  rigs.aux_pad_a = aux_pad_a
  rigs.aux_pad_b = aux_pad_b
  rigs.aux_comb = aux_comb
  rigs.dry_plane = dry_plane
  rigs.edge_pad = edge_pad
  rigs.checked_edge_pad = false
  rigs.saw_ship_bunker_refuel = false
  rigs.saw_air_in_flight = false
  rigs.saw_air_fuel_refuel = false
  rigs.saw_air_disabled_wait = false
  rigs.saw_aux_circuit_hold = false
  rigs.saw_aux_full_hold = false
  rigs.enabled_dropoff = false
  rigs.final_checked = false
  return rigs
end

function M.observe_tick(tick, assert_true, tlog)
  local rigs = get_rigs()
  if not (rigs.ship and rigs.ship.valid and rigs.aircraft and rigs.aircraft.valid) then return end

  if tick >= 30 and not rigs.checked_edge_pad and rigs.edge_pad and rigs.edge_pad.valid then
    rigs.checked_edge_pad = true
    local edge_after = remote.call("engineering_revolution", "get_airport_config", rigs.edge_pad.unit_number)
    assert_true(edge_after ~= nil and edge_after.reservations_count == 0 and edge_after.parked_unit == nil,
      "Transport Edge: moving parked aircraft off pad releases airport reservation & parked_unit cleanly")
  end

  -- Track maritime refueling interrupt completion (`coal` rose from 2 -> >= 6 at PortBunker!)
  local ship_fuel = rigs.ship.get_inventory(defines.inventory.fuel)
  if ship_fuel and ship_fuel.get_item_count("coal") >= 6 then
    rigs.saw_ship_bunker_refuel = true
  end

  -- Track aircraft flight state transitions
  local ac_state = remote.call("engineering_revolution", "get_aircraft_state", rigs.aircraft.unit_number)
  if ac_state then
    if ac_state.state == "TAKING_OFF" or ac_state.state == "CRUISING" or ac_state.state == "LANDING" then
      rigs.saw_air_in_flight = true
    end
    local ac_fuel = rigs.aircraft.get_inventory(defines.inventory.fuel)
    if ac_fuel and ac_fuel.get_item_count("er-aviation-fuel") >= 5 then
      rigs.saw_air_fuel_refuel = true
    end
    if ac_state.parked_station == "AirFuelDepot" and ac_state.status_reason == "destination_disabled" then
      rigs.saw_air_disabled_wait = true
    end
  end

  -- Auxiliary plane checks (`full` + `time_passed` + `inactivity` + `circuit_condition` -> `destination_full` -> recovery!)
  if rigs.aux_plane and rigs.aux_plane.valid then
    local aux_st = remote.call("engineering_revolution", "get_aircraft_state", rigs.aux_plane.unit_number)
    if tick == 90 and aux_st then
      if aux_st.parked_station == "AuxPadA" and aux_st.status_reason == "waiting_conditions" then
        rigs.saw_aux_circuit_hold = true
      end
      -- Now satisfy `signal-A >= 5` on AuxPadA's green wire; AuxPadB has limit=0 so aux_plane should hit `destination_full`!
      set_combinator_signal(rigs.aux_comb, "virtual", "signal-A", 8)
    elseif tick == 180 and aux_st then
      if aux_st.parked_station == "AuxPadA" and aux_st.status_reason == "destination_full" then
        rigs.saw_aux_full_hold = true
      end
      -- Now raise AuxPadB aircraft_limit to 1 -> aux_plane must take off and land at AuxPadB!
      remote.call("engineering_revolution", "set_airport_config", rigs.aux_pad_b.unit_number, {
        aircraft_limit = 1
      })
    end
  end

  -- At tick 540: Verify aircraft waited cleanly on circuit-disabled `AirDropoff`, then enable `AirDropoff` via circuit!
  if tick == 540 and not rigs.enabled_dropoff then
    rigs.enabled_dropoff = true
    assert_true(rigs.saw_air_in_flight, "Transport Aviation: er-cargo-aircraft flew across open ocean with zero route infra")
    assert_true(rigs.saw_air_fuel_refuel, "Transport Aviation: conditional refueling interrupt routed aircraft to AirFuelDepot & refueled")
    assert_true(rigs.saw_air_disabled_wait, "Transport Aviation: aircraft waited safely at pad while AirDropoff was circuit-disabled")

    local ac_trunk = rigs.aircraft.get_inventory(defines.inventory.car_trunk)
    assert_true(ac_trunk.get_item_count("stone") == 0
      and ac_trunk.get_item_count("iron-plate") >= 4
      and ac_trunk.get_item_count("copper-plate") >= 4,
      "Transport Aviation: physical inserters loaded filtered mixed cargo (iron+copper) and rejected unfiltered stone")

    -- Re-enable `AirDropoff` via circuit signal (`signal-green = 1`)!
    tlog("Transport: enabling AirDropoff via circuit wire (signal-green = 1)")
    set_combinator_signal(rigs.air_drop_comb, "virtual", "signal-green", 1)
  end

  -- Final assertion check at tick 1560 (or standalone tick 1320)
  if tick == 1560 then
    M.assert_final(assert_true, tlog)
  end
end

function M.assert_final(assert_true, tlog)
  local rigs = get_rigs()
  if rigs.final_checked then return end
  rigs.final_checked = true
  tlog("=== SUITE 7 (Issue #32): Final Maritime, Intermodal & Aviation Assertions ===")

  -- 1. Maritime Shipping + Refuel Interrupt + Port <-> Train Intermodal Assertions
  local cb_inv = rigs.cbarge.get_inventory(defines.inventory.cargo_wagon)
  local land_cw_inv = rigs.land_cwagon.get_inventory(defines.inventory.cargo_wagon)
  local train_iron = land_cw_inv.get_item_count("iron-plate")
  local train_copper = land_cw_inv.get_item_count("copper-plate")
  local train_stone = land_cw_inv.get_item_count("stone") + cb_inv.get_item_count("stone")
  local train_water = rigs.land_fwagon.get_fluid_count("water")

  assert_true(rigs.saw_ship_bunker_refuel,
    "Transport Maritime: native LuaSchedule interrupt routed low-fuel er-cargo-ship to PortBunker and refueled")
  assert_true(train_stone == 0,
    "Transport Maritime: 120-slot er-cargo-barge filters rejected unwanted stone (stone=0)")
  assert_true((train_iron + train_copper) >= 4,
    string.format("Transport Intermodal: shoreline inserters transferred mixed cargo from er-port barge to land train (iron=%d, copper=%d)",
      train_iron, train_copper))
  assert_true(train_water >= 1000,
    string.format("Transport Intermodal: shoreline pump transferred fluid from 150kL er-tanker-barge to land fluid-wagon (water=%.0f L)",
      train_water))

  -- 2. Aviation Recovery, Cross-Obstacle Delivery & Equipment Persistence Assertions
  local drop_iron = rigs.air_out_chest1.get_item_count("iron-plate") + rigs.air_out_chest2.get_item_count("iron-plate")
  local drop_copper = rigs.air_out_chest1.get_item_count("copper-plate") + rigs.air_out_chest2.get_item_count("copper-plate")
  local drop_stone = rigs.air_out_chest1.get_item_count("stone") + rigs.air_out_chest2.get_item_count("stone")

  assert_true((drop_iron + drop_copper) >= 8 and drop_iron >= 4 and drop_copper >= 4,
    string.format("Transport Aviation: re-enabled AirDropoff auto-recovered flight across ocean & walls and unloaded cargo (iron=%d, copper=%d)",
      drop_iron, drop_copper))
  assert_true(drop_stone == 0,
    "Transport Aviation: 0 unfiltered stone delivered to AirDropoff")
  assert_true(rigs.aircraft.grid ~= nil and #rigs.aircraft.grid.equipment == 2,
    "Transport Aviation: equipment grid modules preserved intact across flights")

  -- 3. Auxiliary Wait-Conditions (`full`, `time_passed`, `inactivity`, `circuit_condition`, `destination_full` -> recovery)
  local aux_st = rigs.aux_plane and rigs.aux_plane.valid
    and remote.call("engineering_revolution", "get_aircraft_state", rigs.aux_plane.unit_number) or nil
  assert_true(rigs.saw_aux_circuit_hold == true,
    "Transport Schedule: full + time_passed + inactivity + circuit_condition held aircraft until green-wire signal met")
  assert_true(rigs.saw_aux_full_hold == true and aux_st ~= nil and aux_st.parked_station == "AuxPadB",
    "Transport Schedule: aircraft_limit=0 held aircraft on destination_full and raising limit=1 delivered to AuxPadB")
end

-- Standalone runner for `--test-arg transport`
function M.tick(tick, assert_true, tlog)
  if tick == 1 then
    local force = game.forces["player"]
    for name, tech in pairs(force.technologies) do
      if name:sub(1, 3) == "er-" or name == "railway" or name == "fluid-handling" then
        tech.researched = true
      end
    end
    M.setup(game.surfaces[1], assert_true, tlog)
    return false
  end

  M.observe_tick(tick, assert_true, tlog)

  if tick >= 1320 then
    M.assert_final(assert_true, tlog)
    return true
  end
  return false
end

return M
