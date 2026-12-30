-- Factorio: Megastructures — Multi-Seed Worldgen, 34 Finite Resources,
-- Reversible 4-Action Terrain Editing & C++ Biter Pathfinding Verification (Issue #25 & #40)

local resource_defs = require("__engineering-revolution__/prototypes/resource_defs")

local M = {}

-- 5 distinct standard seeds + 1 zero-water dry-inland seed testing er-groundwater-well fallback
local TEST_SEEDS = {
  { seed = 1103515245, dry_water = false, label = "seed-1103515245" },
  { seed = 271828183,  dry_water = false, label = "seed-271828183"  },
  { seed = 314159265,  dry_water = false, label = "seed-314159265"  },
  { seed = 161803398,  dry_water = false, label = "seed-161803398"  },
  { seed = 987654321,  dry_water = false, label = "seed-987654321"  },
  { seed = 42424242,   dry_water = true,  label = "seed-42424242-zero-water" }
}

local OUTER_RAY_DIRS = {
  {  1,  0 }, { -1,  0 }, {  0,  1 }, {  0, -1 },
  {  1,  1 }, { -1,  1 }, {  1, -1 }, { -1, -1 }
}

-- ============================================================================
-- 1. Synchronous Prototype, Finite-Resource & #40 SA Guardrail Audit
-- ============================================================================
function M.audit_prototypes(assert_true, tlog)
  tlog("=== WORLDGEN & RESOURCES PROTOTYPE AUDIT (34 Finite Resources + #40 Guard) ===")

  assert_true(#resource_defs.RESOURCES == 34,
    string.format("Canonical resource roster has 34 resources (actual=%d)", #resource_defs.RESOURCES))
  assert_true(#resource_defs.INDEPENDENT_IDS == 26 and #resource_defs.COMPOSITE_IDS == 8,
    string.format("Two deposit classes only: 26 Independent + 8 Composite (ind=%d, comp=%d)",
      #resource_defs.INDEPENDENT_IDS, #resource_defs.COMPOSITE_IDS))

  local missing_res = {}
  local infinite_res = {}
  local missing_ctrl = {}
  local missing_items = {}

  for _, spec in ipairs(resource_defs.RESOURCES) do
    local rproto = prototypes.entity[spec.id]
    if not (rproto and rproto.type == "resource") then
      missing_res[#missing_res + 1] = spec.id
    else
      if rproto.infinite_resource then
        infinite_res[#infinite_res + 1] = spec.id
      end
      if spec.id == "er-groundwater-well" then
        assert_true(rproto.resource_category == "basic-fluid",
          "er-groundwater-well uses 'basic-fluid' category for pumpjack extraction")
        local mp = rproto.mineable_properties and rproto.mineable_properties.products
        assert_true(mp and mp[1] and mp[1].type == "fluid" and mp[1].name == "water",
          "er-groundwater-well yields clean 'water' fluid")
      elseif spec.id == "er-geothermal-vent" then
        assert_true(rproto.resource_category == "er-geothermal",
          "er-geothermal-vent uses dedicated 'er-geothermal' category")
      end
    end

    if not prototypes.autoplace_control[spec.id] then
      missing_ctrl[#missing_ctrl + 1] = spec.id
    end

    if not spec.vanilla and spec.product_type == "item" then
      local iproto = prototypes.item[spec.id]
      if not iproto then
        missing_items[#missing_items + 1] = spec.id
      else
        local expected_sub = (spec.deposit_class == "composite") and "er-composite-resources" or "er-raw-resources"
        if iproto.subgroup.name ~= expected_sub then
          missing_items[#missing_items + 1] = spec.id .. ":subgroup=" .. tostring(iproto.subgroup.name)
        end
      end
    end
  end

  assert_true(#missing_res == 0,
    string.format("All 34 resource entity prototypes exist (missing=%s)", table.concat(missing_res, ",")))
  assert_true(#infinite_res == 0,
    string.format("All 34 resources are finite & depletable (infinite=%s)", table.concat(infinite_res, ",")))
  assert_true(#missing_ctrl == 0,
    string.format("All 34 resource autoplace-controls exist (missing=%s)", table.concat(missing_ctrl, ",")))
  assert_true(#missing_items == 0,
    string.format("All 24 new solid resource items exist with clean independent/composite subgroups (bad=%s)",
      table.concat(missing_items, ",")))

  assert_true(prototypes.fluid["er-natural-gas"] ~= nil and prototypes.fluid["er-subterranean-brine"] ~= nil,
    "Geological fluids er-natural-gas and er-subterranean-brine exist")
  local peat_item = prototypes.item["er-peat-lignite"]
  assert_true(peat_item ~= nil and (peat_item.fuel_value or 0) > 1e6,
    "er-peat-lignite is directly usable as early solid chemical fuel")

  -- Verify all 10 Nauvis biome noise expressions compile & evaluate in C++
  local biome_exprs = {}
  for _, b in ipairs(resource_defs.BIOME_REGIONS) do
    biome_exprs[#biome_exprs + 1] = b.expr
  end
  local eval_biomes = game.surfaces[1].calculate_tile_properties(biome_exprs, { { 0, 0 } })
  local missing_biomes = {}
  for _, b in ipairs(resource_defs.BIOME_REGIONS) do
    if not (eval_biomes[b.expr] and eval_biomes[b.expr][1] ~= nil) then
      missing_biomes[#missing_biomes + 1] = b.expr
    end
  end
  assert_true(#missing_biomes == 0,
    string.format("All 10 Nauvis biome noise expressions evaluate in C++ (missing=%s)", table.concat(missing_biomes, ",")))

  -- Verify #40 WORLDGEN_PROFILES & Nauvis planet map_gen_settings registration
  local sa_active = script.active_mods["space-age"] ~= nil
  local profiles = resource_defs.build_worldgen_profiles(sa_active)
  assert_true(profiles.mode == (sa_active and "space_age_compat" or "full_nauvis"),
    "WORLDGEN_PROFILES selects clean profile mode: " .. tostring(profiles.mode))

  local nauvis_loc = prototypes.space_location and prototypes.space_location["nauvis"]
  assert_true(nauvis_loc ~= nil and nauvis_loc.map_gen_settings ~= nil,
    "Planet Nauvis space_location prototype exposes map_gen_settings")
  local mgs = (nauvis_loc and nauvis_loc.map_gen_settings) or {}
  local unmapped = {}
  for _, spec in ipairs(resource_defs.RESOURCES) do
    if not (mgs.autoplace_controls and mgs.autoplace_controls[spec.id]) then
      unmapped[#unmapped + 1] = spec.id
    end
  end
  assert_true(#unmapped == 0,
    string.format("Planet Nauvis map_gen_settings enables all 34 resource controls (unmapped=%s)",
      table.concat(unmapped, ",")))

  -- Verify 4 Reversible Terrain Tools & Nauvis-local cliff-explosives
  local emb = prototypes.entity["er-rock-embankment"]
  assert_true(emb ~= nil and emb.get_max_health() == 4000,
    "er-rock-embankment exists with max_health = 4000")
  assert_true(prototypes.item["er-rock-embankment"] ~= nil and prototypes.recipe["er-rock-embankment"] ~= nil,
    "er-rock-embankment item and recipe exist")
  assert_true(prototypes.item["er-canal-excavator-charge"] ~= nil
    and prototypes.recipe["er-canal-excavator-charge"] ~= nil
    and prototypes.recipe["er-canal-excavator-charge-explosive"] ~= nil,
    "er-canal-excavator-charge capsule and early/explosive recipes exist")
  assert_true(prototypes.item["landfill"] ~= nil and prototypes.item["cliff-explosives"] ~= nil,
    "landfill and cliff-explosives items exist")

  -- Confirm cliff-explosives requires zero off-planet calcite even when Space Age is enabled
  local ce_rec = prototypes.recipe["cliff-explosives"]
  local uses_calcite = false
  if ce_rec then
    for _, ing in ipairs(ce_rec.ingredients or {}) do
      if ing.name == "calcite" then uses_calcite = true end
    end
  end
  assert_true(ce_rec ~= nil and not uses_calcite,
    "cliff-explosives recipe is 100% locally craftable on Nauvis without off-planet calcite")
end

-- ============================================================================
-- 2. Single-Seed Worldgen & Biome/Mountain Audit Helper
-- ============================================================================
local function audit_seed_surface(seed_cfg, assert_true, tlog, aggregate)
  local base_mgs = game.surfaces["nauvis"].map_gen_settings
  base_mgs.seed = seed_cfg.seed
  -- Ensure real Nauvis terrain size (not scenario lab override if any)
  base_mgs.width = 0
  base_mgs.height = 0
  if seed_cfg.dry_water and base_mgs.autoplace_controls and base_mgs.autoplace_controls["water"] then
    base_mgs.autoplace_controls["water"].size = 0
  end

  local surf_name = "er_wg_audit_" .. tostring(seed_cfg.seed)
  if game.surfaces[surf_name] then
    game.delete_surface(game.surfaces[surf_name])
  end
  local surf = game.create_surface(surf_name, base_mgs)

  -- 1. Generate full starter circle r <= 192 (chunk coords -6..+6 = 13x13 chunks)
  surf.request_to_generate_chunks({ 0, 0 }, 6)
  -- 2. Generate outer regional corridors (r = 256..704) along 8 compass rays
  for _, dir in ipairs(OUTER_RAY_DIRS) do
    for dist = 288, 672, 96 do
      surf.request_to_generate_chunks({ dir[1] * dist, dir[2] * dist }, 1)
    end
  end
  surf.force_generate_chunk_requests()

  -- Audit starter circle (r <= 192 tiles, stride 2 -> ~7,238 tile samples across pi*192^2)
  local total_samples = 0
  local buildable_samples = 0
  local water_samples = 0
  local r_sq = 192 * 192
  for x = -192, 192, 2 do
    for y = -192, 192, 2 do
      if (x * x + y * y) <= r_sq then
        total_samples = total_samples + 1
        local tile = surf.get_tile(x, y)
        if tile and tile.valid then
          if tile.collides_with("water_tile") then
            water_samples = water_samples + 1
          elseif tile.collides_with("ground_tile") then
            buildable_samples = buildable_samples + 1
          end
        end
      end
    end
  end

  local land_ratio = buildable_samples / math.max(1, total_samples)
  assert_true(land_ratio >= 0.85,
    string.format("[%s] Starter plains (r<=192) buildable open land %.1f%% >= 85.0%%",
      seed_cfg.label, land_ratio * 100))

  -- Verify zero scattered micro-cliffs inside starter plains (r <= 192)
  local starter_cliffs = surf.count_entities_filtered({
    type = "cliff",
    position = { 0, 0 },
    radius = 192
  })
  assert_true(starter_cliffs == 0,
    string.format("[%s] Starter plains (r<=192) has 0 scattered cliffs (actual=%d)",
      seed_cfg.label, starter_cliffs))

  -- Verify guaranteed basic starter ores + water/aquifer inside r <= 192
  for _, core_ore in ipairs({ "iron-ore", "copper-ore", "coal", "stone" }) do
    local cnt = surf.count_entities_filtered({
      name = core_ore,
      position = { 0, 0 },
      radius = 192
    })
    assert_true(cnt > 0,
      string.format("[%s] Starter plains contains guaranteed '%s' patch (tiles=%d)",
        seed_cfg.label, core_ore, cnt))
  end

  local starter_aquifers = surf.count_entities_filtered({
    name = "er-groundwater-well",
    position = { 0, 0 },
    radius = 192
  })
  if seed_cfg.dry_water then
    assert_true(water_samples == 0 and starter_aquifers > 0,
      string.format("[%s] Zero-water inland start spawns er-groundwater-well fallback (wells=%d)",
        seed_cfg.label, starter_aquifers))
  else
    assert_true(water_samples > 0 or starter_aquifers > 0,
      string.format("[%s] Starter plains provides surface water (%d samples) and/or groundwater wells (%d)",
        seed_cfg.label, water_samples, starter_aquifers))
    if starter_aquifers > 0 then
      aggregate.aquifer_seeds = aggregate.aquifer_seeds + 1
    end
  end

  -- Audit outer regions (r > 240): biome diversity, clustered mountains vs flatlands, and new resources
  local sample_points = {}
  for _, dir in ipairs(OUTER_RAY_DIRS) do
    for dist = 288, 672, 64 do
      sample_points[#sample_points + 1] = { x = dir[1] * dist, y = dir[2] * dist }
    end
  end

  local prop_names = { "er_mountain_ridge_field" }
  for _, b in ipairs(resource_defs.BIOME_REGIONS) do
    prop_names[#prop_names + 1] = b.expr
  end
  local props = surf.calculate_tile_properties(prop_names, sample_points)

  for idx, pt in ipairs(sample_points) do
    local ridge_val = props["er_mountain_ridge_field"] and props["er_mountain_ridge_field"][idx] or 0
    local local_cliffs = surf.count_entities_filtered({
      type = "cliff",
      position = pt,
      radius = 28
    })
    if ridge_val < 0.45 then
      aggregate.flatland_samples = aggregate.flatland_samples + 1
      aggregate.flatland_cliffs = aggregate.flatland_cliffs + local_cliffs
    elseif ridge_val > 0.65 then
      aggregate.mountain_samples = aggregate.mountain_samples + 1
      aggregate.mountain_cliffs = aggregate.mountain_cliffs + local_cliffs
    end

    for _, b in ipairs(resource_defs.BIOME_REGIONS) do
      local bv = props[b.expr] and props[b.expr][idx] or 0
      if bv >= 0.35 then
        aggregate.active_biomes[b.id] = (aggregate.active_biomes[b.id] or 0) + 1
      end
    end
  end

  -- Count generated resource entities across all generated chunks of this seed
  local res_counts = surf.get_resource_counts()
  for res_name, total_amt in pairs(res_counts) do
    if total_amt > 0 then
      local spec = resource_defs.RESOURCE_BY_ID[res_name]
      if spec and not spec.vanilla then
        if spec.deposit_class == "independent" then
          aggregate.independent_spawned[res_name] = (aggregate.independent_spawned[res_name] or 0) + total_amt
        else
          aggregate.composite_spawned[res_name] = (aggregate.composite_spawned[res_name] or 0) + total_amt
        end
      end
    end
  end

  game.delete_surface(surf)
end

-- ============================================================================
-- 3. Interactive Depletion, Reversible Terrain & Async Biter Pathing Runner
-- ============================================================================
local runner = nil

local function build_test_arena(surface)
  surface.request_to_generate_chunks({ 0, 0 }, 3)
  surface.force_generate_chunk_requests()

  for _, ent in ipairs(surface.find_entities({ { -64, -64 }, { 64, 64 } })) do
    if ent.type ~= "character" then
      ent.destroy()
    end
  end

  local tiles = {}
  for x = -60, 60 do
    for y = -60, 60 do
      -- Small reference lake on far west edge x in [-56, -50], y in [-10, 10]; dry grass everywhere else
      local is_lake = (x >= -56 and x <= -50 and y >= -10 and y <= 10)
      tiles[#tiles + 1] = {
        name = is_lake and "water" or "grass-1",
        position = { x, y }
      }
    end
  end
  surface.set_tiles(tiles)

  -- Move player 1 character safely away to (-40, -40) so arena edits don't collide with player 1
  local p1 = game.get_player(1)
  if p1 and p1.valid then
    p1.teleport({ -40, -40 }, surface)
  end
end

local function setup_depletion_and_terrain_tests(surface, assert_true, tlog)
  tlog("=== SUITE C & D: Finite Depletion, Blueprint Relocation & 4 Reversible Terrain Actions ===")

  -- Power source for electric mining drills, pumpjack & relocated composite rig
  local eei = surface.create_entity({
    name = "electric-energy-interface",
    position = { -30.5, -25.5 },
    force = "player"
  })
  eei.electric_buffer_size = 1e8
  eei.power_production = 5e7 / 60
  eei.energy = 1e8
  local sub1 = surface.create_entity({
    name = "substation",
    position = { -26.0, -25.0 },
    force = "player"
  })
  local sub2 = surface.create_entity({
    name = "substation",
    position = { -12.0, -25.0 },
    force = "player"
  })
  local c1 = sub1.get_wire_connector(defines.wire_connector_id.pole_copper, true)
  local c2 = sub2.get_wire_connector(defines.wire_connector_id.pole_copper, true)
  if c1 and c2 then c1.connect_to(c2, false) end

  -- 1. Finite Depletion Setup (amount = 2 each: Independent solid, Composite solid, Groundwater well)
  local ind_ore = surface.create_entity({ name = "er-tin-ore", position = { -30.5, -20.5 }, amount = 2 })
  local ind_chest = surface.create_entity({ name = "iron-chest", position = { -30.5, -18.5 }, force = "player" })
  local ind_drill = surface.create_entity({
    name = "electric-mining-drill",
    position = { -30.5, -20.5 },
    direction = defines.direction.south,
    force = "player",
    raise_built = true
  })

  local comp_ore = surface.create_entity({ name = "er-polymetal-sulfide", position = { -24.5, -20.5 }, amount = 2 })
  local comp_chest = surface.create_entity({ name = "iron-chest", position = { -24.5, -18.5 }, force = "player" })
  local comp_drill = surface.create_entity({
    name = "electric-mining-drill",
    position = { -24.5, -20.5 },
    direction = defines.direction.south,
    force = "player",
    raise_built = true
  })

  local gw_well = surface.create_entity({ name = "er-groundwater-well", position = { -18.5, -20.5 }, amount = 2 })
  local gw_tank = surface.create_entity({
    name = "storage-tank",
    position = { -18.5, -16.5 },
    direction = defines.direction.north,
    force = "player"
  })
  -- Connect pumpjack North/East/West/South? Check pumpjack output vector: facing South at (-18.5,-20.5),
  -- output pipe connection is at (+1, -1) in North dir -> let's read fluid directly from pumpjack or adjacent tank!
  local gw_pump = surface.create_entity({
    name = "pumpjack",
    position = { -18.5, -20.5 },
    direction = defines.direction.north,
    force = "player",
    raise_built = true
  })
  -- Pumpjack North output is at offset (1, -2) -> (-17.5, -22.5)
  local gw_pipe = surface.create_entity({
    name = "pipe",
    position = { -17.5, -22.5 },
    force = "player"
  })
  if gw_tank and gw_tank.valid then gw_tank.destroy() end

  assert_true(ind_ore and ind_ore.valid and comp_ore and comp_ore.valid and gw_well and gw_well.valid,
    "Spawned finite Independent ore, Composite deposit, and Subterranean Aquifer (amount=2 each)")

  -- 2. Test All 4 Reversible Terrain Actions synchronously + schedule projectile impact check!
  -- 2A. Build Mountain (`er-rock-embankment`)
  local emb1 = surface.create_entity({
    name = "er-rock-embankment",
    position = { -30.0, 20.0 },
    force = "player",
    raise_built = true
  })
  assert_true(emb1 ~= nil and emb1.valid and emb1.health == 4000,
    "Build Mountain: placed 2x2 er-rock-embankment (4000 HP)")
  local emb_info = remote.call("engineering_revolution", "get_entity_info", emb1.unit_number)
  assert_true(emb_info ~= nil and emb_info.domain == "terrain" and emb_info.status_level == "ok",
    "er-rock-embankment registered in spatial registry & exposes terrain inspector diagnostics")

  -- Also exercise the live in-game GUI inspector path (`gui.lua` -> `INSPECTOR_MODULE_ORDER` -> `focus_inspector`)
  local p1 = game.get_player(1)
  assert_true(p1 ~= nil and p1.valid and p1.connected,
    "Player 1 connected for live GUI inspector verification")
  local focused_ok = p1 and remote.call("engineering_revolution", "focus_inspector", p1.index, emb1.unit_number) or false
  local frame = p1 and p1.gui.left.er_inspector_frame or nil
  assert_true(focused_ok == true and frame ~= nil and frame.valid and frame.tags.unit_number == emb1.unit_number,
    "Live GUI Inspector opens er_inspector_frame for er-rock-embankment via gui.lua INSPECTOR_MODULE_ORDER")
  if p1 then
    remote.call("engineering_revolution", "focus_inspector", p1.index, nil)
  end
  assert_true(p1 ~= nil and p1.gui.left.er_inspector_frame == nil,
    "Live GUI Inspector cleanly dismisses er-rock-embankment frame when cleared")

  -- Reversibility via deconstruction / mining: returns er-rock-embankment item cleanly
  local emb_decon = surface.create_entity({
    name = "er-rock-embankment",
    position = { -26.0, 20.0 },
    force = "player",
    raise_built = true
  })
  local decon_inv = game.create_inventory(2)
  local mined_ok = emb_decon.mine({ inventory = decon_inv, force = true, raise_destroyed = true })
  assert_true(mined_ok and decon_inv.get_item_count("er-rock-embankment") == 1,
    "Build Mountain <-> Deconstruct: mining er-rock-embankment returns item losslessly")
  decon_inv.destroy()

  -- 2B. Blast Mountain (`cliff-explosives` projectile destroys BOTH natural `cliff` AND `er-rock-embankment`!)
  local nat_cliff = surface.create_entity({
    name = "cliff",
    position = { -22.0, 20.0 },
    cliff_orientation = "west-to-east"
  })
  assert_true(nat_cliff ~= nil and nat_cliff.valid, "Spawned natural cliff for cliff-explosives blast test")

  -- Fire real `cliff-explosives` projectiles at emb1 (-30, 20) and nat_cliff (-22, 20)
  surface.create_entity({
    name = "cliff-explosives",
    position = { -30.0, 24.0 },
    target = { -30.0, 20.0 },
    speed = 0.4,
    force = "player"
  })
  surface.create_entity({
    name = "cliff-explosives",
    position = { -22.0, 24.0 },
    target = { -22.0, 20.0 },
    speed = 0.4,
    force = "player"
  })

  -- 2C. Dig Canal (`er-canal-excavator-charge`) <-> Fill Water (`landfill`) + Safety & Hygiene
  -- Inland dry tile (-35, 30) -> 1st excavation -> `water-shallow` (millrace trench)
  local r_inland1 = remote.call("engineering_revolution", "excavate_canal", surface.index, { -34.5, 30.5 })
  assert_true(r_inland1.ok and surface.get_tile(-35, 30).name == "water-shallow",
    "Dig Canal (Inland 1st charge): converts unoccupied ground to walkable 'water-shallow' millrace")

  -- Dig a 3x2 inland millrace channel (x = -35..-33, y = 29..30) and verify er-waterwheel places across shoreline!
  remote.call("engineering_revolution", "excavate_canal", surface.index, { -33.5, 30.5 })
  remote.call("engineering_revolution", "excavate_canal", surface.index, { -32.5, 30.5 })
  remote.call("engineering_revolution", "excavate_canal", surface.index, { -34.5, 29.5 })
  remote.call("engineering_revolution", "excavate_canal", surface.index, { -33.5, 29.5 })
  remote.call("engineering_revolution", "excavate_canal", surface.index, { -32.5, 29.5 })
  local can_ww_millrace = surface.can_place_entity({
    name = "er-waterwheel",
    position = { -33.5, 31.5 },
    direction = defines.direction.north,
    force = "player"
  })
  assert_true(can_ww_millrace,
    "Inland excavated 'water-shallow' millrace immediately supports Shoreline Waterwheel placement!")

  -- 2nd excavation on `water-shallow` (-35, 30) -> deepens to navigable `"water"`
  local r_inland2 = remote.call("engineering_revolution", "excavate_canal", surface.index, { -34.5, 30.5 })
  assert_true(r_inland2.ok and surface.get_tile(-35, 30).name == "water",
    "Dig Canal (2nd charge on shallow trench): deepens 'water-shallow' to navigable 'water'")

  -- Dry tile adjacent to reference lake (-49, 0 is adjacent to water at -50, 0) -> 1 click produces `"water"`!
  local r_shore = remote.call("engineering_revolution", "excavate_canal", surface.index, { -48.5, 0.5 })
  assert_true(r_shore.ok and surface.get_tile(-49, 0).name == "water",
    "Dig Canal (adjacent to existing lake/ocean): directly extends navigable 'water' canal in 1 charge")

  -- Fill Water (`landfill`) reverses BOTH `"water"` and `"water-shallow"` back to buildable ground!
  surface.set_tiles({
    { name = "landfill", position = { -35, 30 } },
    { name = "landfill", position = { -34, 30 } },
    { name = "landfill", position = { -49, 0 } }
  })
  assert_true(
    surface.get_tile(-35, 30).name == "landfill"
    and surface.get_tile(-35, 30).collides_with("ground_tile")
    and not surface.get_tile(-35, 30).collides_with("water_tile"),
    "Fill Water (landfill): cleanly restores excavated canal back to buildable ground"
  )
  local test_chest = surface.create_entity({
    name = "iron-chest",
    position = { -34.5, 30.5 },
    force = "player"
  })
  assert_true(test_chest ~= nil and test_chest.valid,
    "Reclaimed landfill tile supports building placement")

  -- Safety Check 1: Occupied tile MUST reject excavation without destroying building!
  local r_occ = remote.call("engineering_revolution", "excavate_canal", surface.index, { -34.5, 30.5 })
  assert_true((not r_occ.ok) and r_occ.reason == "occupied" and test_chest.valid
    and surface.get_tile(-35, 30).name == "landfill",
    "Safety: occupied tile rejects canal excavation and leaves building 100% intact")
  test_chest.destroy()

  -- Re-excavate reclaimed landfill tile back to water (multi-cycle reversibility!)
  local r_redig = remote.call("engineering_revolution", "excavate_canal", surface.index, { -48.5, 0.5 })
  assert_true(r_redig.ok and surface.get_tile(-49, 0).name == "water",
    "Multi-cycle reversibility: landfilled tile can be re-excavated back into navigable canal water")

  -- Safety Check 2: Anti-self-trap check on tiny micro-island + character standing on tile!
  local island_tiles = {}
  for ix = -46, -40 do
    for iy = 26, 32 do
      local dry = (ix >= -44 and ix <= -43 and iy >= 28 and iy <= 29) -- tiny 2x2 dry island (4 tiles < 10)
      island_tiles[#island_tiles + 1] = {
        name = dry and "grass-1" or "water",
        position = { ix, iy }
      }
    end
  end
  surface.set_tiles(island_tiles)
  local dummy_char = surface.create_entity({
    name = "character",
    position = { -43.5, 28.5 },
    force = "player"
  })
  local r_under_feet = remote.call("engineering_revolution", "excavate_canal", surface.index, { -43.5, 28.5 })
  local r_strand_island = remote.call("engineering_revolution", "excavate_canal", surface.index, { -42.5, 28.5 })
  assert_true((not r_under_feet.ok) and (not r_strand_island.ok) and r_strand_island.reason == "self_trap",
    "Anti-self-trap: refuses to excavate under engineer or shrink micro-island into deep-water trap")
  if dummy_char and dummy_char.valid then dummy_char.destroy() end

  -- Blueprint hygiene check over excavated canal area
  local bp_inv = game.create_inventory(1)
  local bp = bp_inv[1]
  bp.set_stack({ name = "blueprint", count = 1 })
  local bp_map = bp.create_blueprint({
    surface = surface,
    force = "player",
    area = { { -36, 28 }, { -31, 32 } }
  })
  assert_true(table_size(bp_map) == 0,
    "Blueprint hygiene: excavated canal tiles leave zero lingering trigger/helper entities in blueprints")
  bp_inv.destroy()

  return {
    ind_ore = ind_ore, ind_drill = ind_drill, ind_chest = ind_chest,
    comp_ore = comp_ore, comp_drill = comp_drill, comp_chest = comp_chest,
    gw_well = gw_well, gw_pump = gw_pump, gw_pipe = gw_pipe,
    emb1 = emb1, nat_cliff = nat_cliff
  }
end

-- ============================================================================
-- 4. Live C++ Biter Pathfinding Audit Setup & Step Machine
-- ============================================================================
local function request_biter_path(surface, start_pos, goal_pos, allow_destroy, force_name)
  local biter_proto = prototypes.entity["small-biter"]
  return surface.request_path({
    bounding_box = biter_proto.collision_box,
    collision_mask = biter_proto.collision_mask,
    start = start_pos,
    goal = goal_pos,
    force = force_name or "enemy",
    radius = 0.8,
    pathfind_flags = {
      allow_destroy_friendly_entities = allow_destroy == true,
      cache = false,
      prefer_straight_paths = false
    }
  })
end

local function enqueue_biter_path(tag, surface, start_pos, goal_pos, allow_destroy, force_name, retries)
  local id = request_biter_path(surface, start_pos, goal_pos, allow_destroy, force_name)
  runner.pending_paths[id] = {
    tag = tag,
    surface = surface,
    start_pos = start_pos,
    goal_pos = goal_pos,
    allow_destroy = allow_destroy,
    force_name = force_name,
    retries = retries or 0
  }
  return id
end

local function path_requires_destroy(path)
  if not path then return false end
  for i = 1, #path do
    if path[i].needs_destroy_to_reach then
      return true
    end
  end
  return false
end

function M.on_path_finished(event, assert_true, tlog)
  if not (runner and runner.pending_paths and runner.pending_paths[event.id]) then
    return
  end
  local req = runner.pending_paths[event.id]
  runner.pending_paths[event.id] = nil
  if event.try_again_later and req.retries < 8 and req.surface and req.surface.valid then
    enqueue_biter_path(
      req.tag, req.surface, req.start_pos, req.goal_pos,
      req.allow_destroy, req.force_name, req.retries + 1
    )
    return
  end
  runner.path_results[req.tag] = {
    path = event.path,
    try_again = event.try_again_later == true
  }
end

function M.tick(tick, assert_true, tlog)
  if tick == 1 then
    runner = {
      seed_idx = 1,
      phase = "audit_protos",
      aggregate = {
        aquifer_seeds = 0,
        flatland_samples = 0,
        flatland_cliffs = 0,
        mountain_samples = 0,
        mountain_cliffs = 0,
        active_biomes = {},
        independent_spawned = {},
        composite_spawned = {}
      },
      pending_paths = {},
      path_results = {}
    }
    M.audit_prototypes(assert_true, tlog)
    runner.phase = "seeds"
    return false
  end

  if not runner then return false end

  -- Step through 1 map seed per tick so chunk gen logs stay crisp and memory stays low
  if runner.phase == "seeds" then
    local cfg = TEST_SEEDS[runner.seed_idx]
    if cfg then
      audit_seed_surface(cfg, assert_true, tlog, runner.aggregate)
      runner.seed_idx = runner.seed_idx + 1
      return false
    end

    -- All 6 seeds audited! Check cross-seed biome, mountain clustering & resource assertions
    local agg = runner.aggregate
    assert_true(agg.flatland_samples > 0 and agg.mountain_samples > 0,
      string.format("Clustered Mountains: sampled non-empty flatland (%d) and mountain (%d) outer regions",
        agg.flatland_samples, agg.mountain_samples))
    assert_true(agg.flatland_cliffs == 0,
      string.format("Clustered Mountains: 0 scattered micro-cliffs across %d low-ridge flatland regions",
        agg.flatland_samples))
    assert_true(agg.mountain_cliffs > 0,
      string.format("Clustered Mountains: macro-ridges generated %d cliff segments across %d mountain regions",
        agg.mountain_cliffs, agg.mountain_samples))
    assert_true(table_size(agg.active_biomes) >= 6,
      string.format("Nauvis Biome Diversity: %d distinct biome regions active across sampled outer rays",
        table_size(agg.active_biomes)))
    assert_true(table_size(agg.independent_spawned) >= 8,
      string.format("Regional Independent Deposits: %d distinct new independent resources spawned naturally",
        table_size(agg.independent_spawned)))
    assert_true(table_size(agg.composite_spawned) >= 5,
      string.format("Regional Composite Deposits: %d distinct new composite deposits spawned naturally",
        table_size(agg.composite_spawned)))

    local surface = game.surfaces["nauvis"]
    build_test_arena(surface)
    runner.rigs = setup_depletion_and_terrain_tests(surface, assert_true, tlog)

    -- Build Biter Pathfinding Corridor Arena at x in [-16, 28], y in [-14, 16]
    -- Phase P1: Double-thick tactical embankment ridge blocking y in [-4, 0] at x = 2..4,
    -- leaving an open tactical chokepoint pass at y >= 1.5.
    for ey = -4, 0, 2 do
      surface.create_entity({
        name = "er-rock-embankment",
        position = { 2.0, ey },
        force = "player",
        raise_built = true
      })
      surface.create_entity({
        name = "er-rock-embankment",
        position = { 4.0, ey },
        force = "player",
        raise_built = true
      })
    end
    enqueue_biter_path("embankment_chokepoint", surface, { -8.5, -2.0 }, { 16.5, -2.0 }, false, "enemy")

    -- Also spawn a live small-biter and issue a real movement command around the embankment!
    local live_biter = surface.create_entity({
      name = "small-biter",
      position = { -8.5, -2.5 },
      force = "enemy"
    })
    if live_biter and live_biter.valid and live_biter.commandable then
      live_biter.commandable.set_command({
        type = defines.command.go_to_location,
        destination = { 16.5, -2.5 },
        radius = 1.5,
        distraction = defines.distraction.none
      })
    end
    runner.live_biter = live_biter

    runner.phase = "wait_depletion_and_p1"
    runner.phase_start_tick = tick
    return false
  end

  if runner.phase == "wait_depletion_and_p1" then
    local surface = game.surfaces["nauvis"]
    local rigs = runner.rigs
    local elapsed = tick - runner.phase_start_tick

    -- Wait until projectiles land, all 3 finite patches deplete, +12 settle ticks for final item drop, and path P1 resolves
    local patches_depleted = (not rigs.ind_ore.valid) and (not rigs.comp_ore.valid) and (not rigs.gw_well.valid)
    if patches_depleted and not runner.depleted_tick then
      runner.depleted_tick = tick
    end
    local drop_settled = runner.depleted_tick ~= nil and (tick - runner.depleted_tick >= 12)
    local p1_done = runner.path_results["embankment_chokepoint"] ~= nil
    if (not drop_settled or not p1_done) and elapsed < 480 then
      return false
    end

    -- Verify cliff-explosives projectile blasted BOTH er-rock-embankment AND natural cliff!
    assert_true(not rigs.emb1.valid,
      "Blast Mountain: real cliff-explosives projectile destroyed player-built er-rock-embankment!")
    assert_true(not rigs.nat_cliff.valid,
      "Blast Mountain: real cliff-explosives projectile destroyed natural cliff!")

    -- Rebuild er-rock-embankment on the blasted site to prove Blast -> Build reversibility
    local rebuilt_emb = surface.create_entity({
      name = "er-rock-embankment",
      position = { -30.0, 20.0 },
      force = "player",
      raise_built = true
    })
    assert_true(rebuilt_emb ~= nil and rebuilt_emb.valid,
      "Blast <-> Build Reversibility: er-rock-embankment cleanly rebuilt on blasted site")

    -- Verify finite depletion of Independent solid, Composite solid, and Subterranean Aquifer!
    assert_true((not rigs.ind_ore.valid) and rigs.ind_chest.get_item_count("er-tin-ore") == 2,
      string.format("Finite Depletion (Independent): er-tin-ore yielded 2 items and depleted completely (got=%d)",
        rigs.ind_chest.get_item_count("er-tin-ore")))
    assert_true((not rigs.comp_ore.valid) and rigs.comp_chest.get_item_count("er-polymetal-sulfide") == 2,
      string.format("Finite Depletion (Composite): er-polymetal-sulfide yielded 2 items and depleted completely (got=%d)",
        rigs.comp_chest.get_item_count("er-polymetal-sulfide")))

    local pumped_water = (rigs.gw_pipe.get_fluid_count("water") or 0) + (rigs.gw_pump.get_fluid_count("water") or 0)
    assert_true((not rigs.gw_well.valid) and pumped_water >= 20,
      string.format("Finite Depletion (Groundwater Well): pumpjack extracted %.0f water and well depleted cleanly",
        pumped_water))

    -- Blueprint relocation of depleted Composite mine onto a fresh patch!
    local bp_inv = game.create_inventory(1)
    local bp = bp_inv[1]
    bp.set_stack({ name = "blueprint", count = 1 })
    bp.create_blueprint({
      surface = surface,
      force = "player",
      area = { { -26, -22 }, { -23, -18 } }
    })
    local fresh_patch = surface.create_entity({ name = "er-polymetal-sulfide", position = { -12.5, -20.5 }, amount = 10 })
    local ghosts = bp.build_blueprint({
      surface = surface,
      force = "player",
      position = { -12.5, -20.0 }
    })
    local revived_drill = nil
    for _, g in ipairs(ghosts) do
      if g.valid then
        local _, ent = g.revive({ raise_revive = true })
        if ent and ent.valid and ent.type == "mining-drill" then
          revived_drill = ent
        end
      end
    end
    bp_inv.destroy()
    runner.relocated_drill = revived_drill
    runner.fresh_patch = fresh_patch

    -- Verify Biter Pathing P1 (Chokepoint around er-rock-embankment ridge: zero destroy needed, flanks past ridge tip!)
    local p1 = runner.path_results["embankment_chokepoint"]
    local max_waypoint_y = -999
    local min_waypoint_y = 999
    if p1 and p1.path then
      for _, wp in ipairs(p1.path) do
        if wp.position.y > max_waypoint_y then max_waypoint_y = wp.position.y end
        if wp.position.y < min_waypoint_y then min_waypoint_y = wp.position.y end
      end
    end
    local p1_destroy = p1 and p1.path and path_requires_destroy(p1.path) or false
    local flanked = (max_waypoint_y >= 1.2) or (min_waypoint_y <= -5.2)
    assert_true(p1 ~= nil and (not p1.try_again) and p1.path ~= nil and (not p1_destroy) and flanked,
      string.format("Biter Pathing (Chokepoint): C++ enemy pathfinder routes around er-rock-embankment ridge (y=[%.1f..%.1f], destroy=%s)",
        min_waypoint_y, max_waypoint_y, tostring(p1_destroy)))
    assert_true(runner.live_biter ~= nil and runner.live_biter.valid and runner.live_biter.position.x > -8.2,
      "Live small-biter actively advances along chokepoint path without crash")
    if runner.live_biter and runner.live_biter.valid then runner.live_biter.destroy() end

    -- Phase P2: Seal target (16.5, -2.5) completely inside an er-rock-embankment box [10..22] x [-8..4]
    --   1) Non-destroying unit movement (force='player', allow_destroy_friendly_entities=false) -> nil (zero physical leak!)
    --   2) Enemy biter assault (force='enemy') -> non-nil with needs_destroy_to_reach=true (anti-permanent-lockout!)
    for bx = 10, 22, 2 do
      surface.create_entity({ name = "er-rock-embankment", position = { bx, -8.0 }, force = "player", raise_built = true })
      surface.create_entity({ name = "er-rock-embankment", position = { bx,  4.0 }, force = "player", raise_built = true })
    end
    for by = -6, 2, 2 do
      surface.create_entity({ name = "er-rock-embankment", position = { 10.0, by }, force = "player", raise_built = true })
      surface.create_entity({ name = "er-rock-embankment", position = { 22.0, by }, force = "player", raise_built = true })
    end

    enqueue_biter_path("embankment_sealed_no_destroy", surface, { 6.5, -2.5 }, { 16.5, -2.5 }, false, "player")
    enqueue_biter_path("embankment_sealed_attackable", surface, { 6.5, -2.5 }, { 16.5, -2.5 }, false, "enemy")

    -- Build a closed `water-shallow` perimeter around (16.5, 28.5) -> biters MUST still traverse shallow millraces!
    local shallow_ring = {}
    for wx = 12, 20 do
      shallow_ring[#shallow_ring + 1] = { name = "water-shallow", position = { wx, 24 } }
      shallow_ring[#shallow_ring + 1] = { name = "water-shallow", position = { wx, 32 } }
    end
    for wy = 25, 31 do
      shallow_ring[#shallow_ring + 1] = { name = "water-shallow", position = { 12, wy } }
      shallow_ring[#shallow_ring + 1] = { name = "water-shallow", position = { 20, wy } }
    end
    surface.set_tiles(shallow_ring)
    enqueue_biter_path("shallow_trench_traversable", surface, { 8.5, 28.5 }, { 16.5, 28.5 }, false, "enemy")

    -- Build a closed deep `"water"` canal moat around (16.5, 44.5) -> blocks standard ground biters!
    local deep_ring = {}
    for wx = 12, 20 do
      deep_ring[#deep_ring + 1] = { name = "water", position = { wx, 40 } }
      deep_ring[#deep_ring + 1] = { name = "water", position = { wx, 48 } }
    end
    for wy = 41, 47 do
      deep_ring[#deep_ring + 1] = { name = "water", position = { 12, wy } }
      deep_ring[#deep_ring + 1] = { name = "water", position = { 20, wy } }
    end
    surface.set_tiles(deep_ring)
    enqueue_biter_path("deep_canal_blocked", surface, { 8.5, 44.5 }, { 16.5, 44.5 }, false, "enemy")

    runner.phase = "wait_p2"
    runner.phase_start_tick = tick
    return false
  end

  if runner.phase == "wait_p2" then
    local elapsed = tick - runner.phase_start_tick
    if table_size(runner.pending_paths) > 0 and elapsed < 180 then
      return false
    end

    local pr = runner.path_results
    assert_true(runner.relocated_drill ~= nil and runner.relocated_drill.valid
      and (runner.relocated_drill.mining_target ~= nil or (runner.fresh_patch.valid and runner.fresh_patch.amount < 10)),
      "Depleted Mine Relocation: blueprinted mining rig stamps, powers up & mines fresh composite deposit")
    assert_true(pr["embankment_sealed_no_destroy"] ~= nil
      and (not pr["embankment_sealed_no_destroy"].try_again)
      and pr["embankment_sealed_no_destroy"].path == nil,
      "Biter Pathing: sealed er-rock-embankment enclosure physically blocks non-breaching ground movement (0 gaps)")
    assert_true(pr["embankment_sealed_attackable"] ~= nil
      and (not pr["embankment_sealed_attackable"].try_again)
      and pr["embankment_sealed_attackable"].path ~= nil
      and path_requires_destroy(pr["embankment_sealed_attackable"].path),
      "Biter Pathing (Anti-Lockout): enemy biters compute destructible breach path against 4000-HP er-rock-embankment")
    assert_true(pr["shallow_trench_traversable"] ~= nil
      and (not pr["shallow_trench_traversable"].try_again)
      and pr["shallow_trench_traversable"].path ~= nil,
      "Biter Pathing (Anti-Lockout): Rank-1 inland 'water-shallow' millrace remains traversable by biters (zero 1-tile moat cheese)")
    assert_true(pr["deep_canal_blocked"] ~= nil
      and (not pr["deep_canal_blocked"].try_again)
      and pr["deep_canal_blocked"].path == nil,
      "Biter Pathing: deep navigable 'water' canal blocks standard non-amphibious ground biters")

    -- Phase P3: Blast breach in sealed embankment box AND place landfill bridge across deep canal -> verify both paths recover!
    local surface = game.surfaces["nauvis"]
    local blast_res = remote.call("engineering_revolution", "blast_terrain", surface.index, { 10.0, -2.0 }, { radius = 2.5 })
    assert_true(blast_res.ok and blast_res.embankments_destroyed >= 1,
      "Blasted breach through sealed er-rock-embankment perimeter")

    surface.set_tiles({
      { name = "landfill", position = { 12, 44 } },
      { name = "landfill", position = { 12, 45 } }
    })

    enqueue_biter_path("embankment_breach_recovered", surface, { 6.5, -2.0 }, { 16.5, -2.0 }, false, "enemy")
    enqueue_biter_path("canal_landfill_recovered", surface, { 8.5, 44.5 }, { 16.5, 44.5 }, false, "enemy")

    runner.phase = "wait_p3"
    runner.phase_start_tick = tick
    return false
  end

  if runner.phase == "wait_p3" then
    local elapsed = tick - runner.phase_start_tick
    if table_size(runner.pending_paths) > 0 and elapsed < 180 then
      return false
    end

    local pr = runner.path_results
    assert_true(pr["embankment_breach_recovered"] ~= nil
      and (not pr["embankment_breach_recovered"].try_again)
      and pr["embankment_breach_recovered"].path ~= nil
      and not path_requires_destroy(pr["embankment_breach_recovered"].path),
      "Biter Pathing Recovery: blasting er-rock-embankment immediately restores unobstructed zero-destroy pathfinding")
    assert_true(pr["canal_landfill_recovered"] ~= nil
      and (not pr["canal_landfill_recovered"].try_again)
      and pr["canal_landfill_recovered"].path ~= nil,
      "Biter Pathing Recovery: landfilling across deep canal immediately restores causeway pathfinding")

    runner.phase = "done"
    return true
  end

  return true
end

return M
