-- Factorio: Megastructures — Issue #27 (PR-2d): Mixed-Quality Input Hopper, 5 Industrial Modules,
-- and Public-Facility Connection Propagation Verification Suite.
-- Placed in dedicated virgin far-eastern corridor x in [263, 347], y in [0, 80] (OX = 275).
-- Runs inside default `er-tests` across ALL 3 presets (Base, -QualityOnly, -EnableOptionalMods)
-- AND standalone via `-TestArg quality_modules -TestTicks 900`.

local M = {}

local API = "engineering_revolution"
local OX = 275
local HOPPERS = { "er-quality-hopper-2", "er-quality-hopper", "er-quality-hopper-4" }
-- Only load the scenario-local copy in base games, where it binds no events.
local disabled_hoppers
if not script.active_mods.quality then
  disabled_hoppers = require("__engineering-revolution__/scripts/quality_hopper")
end

local N = defines.direction.north
local E = defines.direction.east
local S = defines.direction.south
local W = defines.direction.west

local FIVE_MODULES = {
  "er-mod-high-speed-bearing",
  "er-mod-carbide-tooling",
  "er-mod-thermal-insulation",
  "er-mod-catalyst-bed",
  "er-mod-precision-metrology"
}

local function place(surface, spec, assert_true)
  spec.force = spec.force or "player"
  spec.raise_built = true
  if spec.position then
    spec.position = { spec.position[1] + OX, spec.position[2] }
  end
  local ent = surface.create_entity(spec)
  if not (ent and ent.valid) then
    assert_true(false, string.format("quality_modules_test failed to place %s at (%.1f, %.1f)",
      tostring(spec.name), spec.position[1], spec.position[2]))
  end
  return ent
end

local function spawn_power(surface, lx, ly)
  local eei = surface.create_entity({
    name = "electric-energy-interface",
    position = { lx + OX, ly },
    force = "player"
  })
  if eei and eei.valid then
    eei.electric_buffer_size = 1e9
    eei.power_production = 2e8 / 60
    eei.power_usage = 0
    eei.energy = 1e9
  end
  local sub = surface.create_entity({
    name = "substation",
    position = { lx + OX + 2, ly },
    force = "player"
  })
  return eei, sub
end

local function count_chest_by_quality(chest, item_name)
  local inv = chest.get_inventory(defines.inventory.chest)
  local by_q = {}
  local total = 0
  if inv then
    for slot = 1, #inv do
      local st = inv[slot]
      if st and st.valid_for_read and (not item_name or st.name == item_name) then
        local qn = (st.quality and st.quality.name) or "normal"
        by_q[qn] = (by_q[qn] or 0) + st.count
        total = total + st.count
      end
    end
  end
  return total, by_q
end

-- ============================================================================
-- 1. Static Prototype, Zero-Beacon, Discipline Eligibility & Base/Quality Audit
-- ============================================================================
function M.run_static_audit(assert_true, assert_near, tlog)
  local has_quality = script.active_mods["quality"] ~= nil
  tlog(string.format("=== PR-2d (#27): Industrial Modules, Zero-Beacon & Quality Hopper Audit (quality=%s) ===",
    tostring(has_quality)))

  -- 1A. The metrology module improves quality only with the optional expansion.
  for _, mname in ipairs(FIVE_MODULES) do
    local expected = has_quality and mname == "er-mod-precision-metrology"
      and "quality-module" or "er-industrial-modules"
    local owners = {}
    for name, tech in pairs(prototypes.technology) do
      if not tech.hidden then
        for _, effect in ipairs(tech.effects or {}) do
          if effect.type == "unlock-recipe" and effect.recipe == mname then owners[#owners + 1] = name end
        end
      end
    end
    local item, recipe = prototypes.item[mname], prototypes.recipe[mname]
    assert_true(item and item.type == "module" and recipe and not recipe.enabled
      and #owners == 1 and owners[1] == expected,
      string.format("Module %s is unlocked only by %s", mname, expected))
  end

  local bearing_fx = prototypes.item["er-mod-high-speed-bearing"].module_effects
  assert_near(bearing_fx.speed or 0, 0.30, 1e-4, "er-mod-high-speed-bearing speed = +30%")
  assert_near(bearing_fx.consumption or 0, 0.40, 1e-4, "er-mod-high-speed-bearing consumption = +40%")

  local tooling_fx = prototypes.item["er-mod-carbide-tooling"].module_effects
  assert_near(tooling_fx.productivity or 0, 0.12, 1e-4, "er-mod-carbide-tooling productivity = +12%")
  assert_near(tooling_fx.speed or 0, -0.15, 1e-4, "er-mod-carbide-tooling speed = -15%")
  assert_near(tooling_fx.consumption or 0, 0.50, 1e-4, "er-mod-carbide-tooling consumption = +50%")

  local insul_fx = prototypes.item["er-mod-thermal-insulation"].module_effects
  assert_near(insul_fx.consumption or 0, -0.30, 1e-4, "er-mod-thermal-insulation consumption = -30%")
  assert_near(insul_fx.pollution or 0, -0.25, 1e-4, "er-mod-thermal-insulation pollution = -25%")

  local cat_fx = prototypes.item["er-mod-catalyst-bed"].module_effects
  assert_near(cat_fx.productivity or 0, 0.15, 1e-4, "er-mod-catalyst-bed productivity = +15%")
  assert_near(cat_fx.speed or 0, 0.15, 1e-4, "er-mod-catalyst-bed speed = +15%")

  for _, name in ipairs(HOPPERS) do
    local proto = prototypes.entity[name]
    assert_true(proto and proto.type == "container" and proto.hidden and not prototypes.item[name],
      "Hopper inventory survives configuration changes without exposing a buildable item: " .. name)
  end
  assert_true((prototypes.item["er-hopper-cap"] ~= nil) == has_quality,
    "Only active Quality feeders need the filter sentinel")

  local metro_fx = prototypes.item["er-mod-precision-metrology"].module_effects
  if has_quality then
    assert_near(bearing_fx.quality or 0, -0.015, 1e-4, "Quality mode: er-mod-high-speed-bearing quality = -1.5%")
    assert_near(metro_fx.quality or 0, 0.035, 1e-4, "Quality mode: er-mod-precision-metrology quality = +3.5%")
    assert_near(metro_fx.speed or 0, -0.10, 1e-4, "Quality mode: er-mod-precision-metrology speed = -10%")
    assert_true(prototypes.recipe["er-bearing"].on_crafted_event ~= nil
      and prototypes.recipe["electronic-circuit"].on_crafted_event ~= nil
      and prototypes.recipe["steel-plate"].on_crafted_event ~= nil,
      "Quality mode: raise_on_crafted allocated dynamic on_crafted_event IDs on ER & shared recipes")
    assert_true(prototypes.recipe["electronic-circuit"].can_set_quality ~= false
      and prototypes.recipe["steel-plate"].can_set_quality ~= false
      and prototypes.recipe["er-roll-steel-plate"].can_set_quality == false,
      "Quality mode: shared crafting/smelting recipes preserve can_set_quality while exclusive hopper recipes lock it")
  else
    assert_near(metro_fx.speed or 0, 0.15, 1e-4, "Pure Base mode: er-mod-precision-metrology fallback speed = +15%")
    assert_near(metro_fx.consumption or 0, -0.10, 1e-4, "Pure Base mode: er-mod-precision-metrology fallback consumption = -10%")
    assert_true((metro_fx.quality or 0) == 0, "Pure Base mode: er-mod-precision-metrology has 0 quality effect")
    assert_true(remote.call(API, "get_hopper_count") == 0,
      "Pure Base mode: ZERO runtime hoppers spawned")
  end

  -- 1B. Global Zero-Beacon Enforcement
  local beacon_rec = prototypes.recipe["beacon"]
  local beacon_ent = prototypes.entity["beacon"]
  assert_true(beacon_rec ~= nil and beacon_rec.hidden and not beacon_rec.enabled,
    "Zero-Beacon rule: vanilla beacon recipe is disabled and hidden")
  assert_true(beacon_ent ~= nil and (beacon_ent.distribution_effectivity or 0) == 0,
    "Zero-Beacon rule: beacon distribution_effectivity == 0")

  local beacon_leaks = {}
  for ename, eproto in pairs(prototypes.entity) do
    if ename:sub(1, 3) == "er-" and eproto.effect_receiver then
      if eproto.effect_receiver.uses_beacon_effects then
        beacon_leaks[#beacon_leaks + 1] = ename
      end
    end
  end
  assert_true(#beacon_leaks == 0, "Zero-Beacon rule: all ER machines have uses_beacon_effects == false")
end

-- Simulate the callback after Factorio has converted inventory stacks to normal.
-- The companion storage belongs to this scenario, never to the running mod.
local function check_disabled_hopper(surface, machine, check)
  local pos = machine.position
  check(surface.count_entities_filtered{name = HOPPERS, position = pos, radius = 0.2} == 0,
    "Base assembly does not spawn a hidden feeder")
  local hopper = assert(surface.create_entity{
    name = "er-quality-hopper", position = pos, force = machine.force, raise_built = false
  })
  assert(hopper.insert{name = "iron-plate", count = 9} == 9)
  local records = { [machine.unit_number] = { entity = machine, hopper = hopper } }
  local state = { quality_hoppers = { by_machine = records, starved = {}, pending_quality = {} } }
  disabled_hoppers.bind({ storage = { get = function() return state end } })
  disabled_hoppers.on_configuration_changed()
  disabled_hoppers.on_configuration_changed()
  local returned = 0
  for _, drop in pairs(surface.find_entities_filtered{type = "item-entity", position = pos, radius = 5}) do
    local stack = drop.stack
    if stack and stack.valid_for_read and stack.name == "iron-plate" then
      returned = returned + stack.count
      drop.destroy()
    end
  end
  check(not hopper.valid and not next(state.quality_hoppers.by_machine) and returned == 9,
    "Disabling Quality releases exactly nine plates once and removes the feeder")
end

-- ============================================================================
-- 2. Live Arena Setup: Quality Hoppers (when quality active) + 8 Public Facilities (all presets)
-- ============================================================================
function M.setup(surface, assert_true, assert_near, tlog)
  local has_quality = script.active_mods["quality"] ~= nil
  local force = game.forces["player"]

  -- Unlock all quality tiers on player force when `quality` mod is loaded
  if has_quality then
    for _, tech in pairs(force.technologies) do
      if tech.enabled and not tech.prototype.hidden and tech.name:find("quality", 1, true) then
        tech.researched = true
      end
    end
    if force.unlock_quality then
      for qname in pairs(prototypes.quality) do
        pcall(function() force.unlock_quality(qname) end)
      end
    end
  end

  surface.request_to_generate_chunks({ 305, 40 }, 4)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -12 + OX, 72 + OX do
    for y = -2, 82 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities({ { -12 + OX, -2 }, { 72 + OX, 82 } })) do
    if e.type ~= "character" then e.destroy() end
  end

  -- Power substations covering [OX-6..OX+66, 2..64] (avoiding blower corridor y=38..42 and leaving y >= 70 isolated!)
  for _, gx in ipairs({ -4, 14, 32, 50 }) do
    for _, gy in ipairs({ 6, 22, 33, 56 }) do
      spawn_power(surface, gx, gy)
    end
  end
  spawn_power(surface, 62, 44)

  local r = { has_quality = has_quality }
  storage.er_quality_mod_rigs = r

  -- Instant check: discipline module slot eligibility + zero footprint/port change on plug/unplug
  do
    local test_asm = place(surface, { name = "er-mechanical-assembler", position = { -6.5, 4.5 }, direction = N }, assert_true)
    test_asm.set_recipe("er-bearing")
    if not has_quality then check_disabled_hopper(surface, test_asm, assert_true) end
    local bb_before = test_asm.bounding_box
    local minv = test_asm.get_module_inventory()
    assert_true(minv ~= nil and #minv == 2, "er-mechanical-assembler has 2 module slots")
    assert_true(minv.can_insert({ name = "er-mod-high-speed-bearing", count = 1 })
      and minv.can_insert({ name = "er-mod-carbide-tooling", count = 1 })
      and minv.can_insert({ name = "er-mod-precision-metrology", count = 1 })
      and not minv.can_insert({ name = "er-mod-catalyst-bed", count = 1 }),
      "Discipline module categories enforced on er-mechanical-assembler (bearing/tooling/metrology accepted; catalyst rejected)")
    minv.insert({ name = "er-mod-high-speed-bearing", count = 1 })
    local bb_after = test_asm.bounding_box
    assert_near(bb_after.right_bottom.x - bb_after.left_top.x, bb_before.right_bottom.x - bb_before.left_top.x, 1e-5,
      "Module plug/unplug leaves building footprint 100% unchanged")
    minv.clear()
    test_asm.destroy({ raise_destroy = true })

    local test_dist = place(surface, { name = "er-distillation-stage", position = { -6.5, 4.5 }, direction = N }, assert_true)
    test_dist.set_recipe("er-distill-coal-tar")
    local dinv = test_dist.get_module_inventory()
    assert_true(dinv.can_insert({ name = "er-mod-catalyst-bed", count = 1 })
      and dinv.can_insert({ name = "er-mod-thermal-insulation", count = 1 })
      and not dinv.can_insert({ name = "er-mod-carbide-tooling", count = 1 }),
      "Discipline module categories enforced on er-distillation-stage (catalyst/thermal accepted; carbide tooling rejected)")
    test_dist.destroy({ raise_destroy = true })
  end

  -- ==========================================================================
  -- PART A: Mixed-Quality Input Hopper Rigs (`-QualityOnly` & `-EnableOptionalMods`)
  -- ==========================================================================
  if has_quality then
    -- Instant Lifecycle Hygiene Tests (Recipe Swap, Player Mine, Destruction Spill)
    do
      -- 1) Recipe Swap Hygiene: `electronic-circuit` -> `er-bearing` keeps `iron-plate` and spills `copper-cable` (0 loss/dup!)
      local sw_asm = place(surface, { name = "er-mechanical-assembler", position = { -6.5, 8.5 }, direction = N }, assert_true)
      sw_asm.set_recipe("electronic-circuit")
      local hs0 = remote.call(API, "get_hopper_state", sw_asm.unit_number)
      assert_true(hs0 ~= nil and hs0.hopper_valid and hs0.active_slots == 6 and hs0.bar == 7,
        "Hopper slot allocation: 2-ingredient electronic-circuit allocates exact 6 slots (3/ingredient, bar=7)")

      local sw_hopper = surface.find_entities_filtered({ name = "er-quality-hopper", position = sw_asm.position, radius = 0.2 })[1]
      local sw_hinv = sw_hopper.get_inventory(defines.inventory.chest)
      assert_true(sw_hinv.insert({ name = "iron-plate", count = 3, quality = "normal" }) == 3
        and sw_hinv.insert({ name = "iron-plate", count = 4, quality = "uncommon" }) == 4
        and sw_hinv.insert({ name = "copper-cable", count = 5, quality = "epic" }) == 5,
        "Hopper accepts mixed normal + uncommon + epic ingredients simultaneously via quality=nil slot filters")

      -- Check inspector exposes Mixed-Quality Hopper & Batch Base Quality
      local sw_info = remote.call(API, "get_entity_info", sw_asm.unit_number)
      local found_hopper_metric = false
      for _, m in ipairs((sw_info and sw_info.metrics) or {}) do
        if m.label == "Mixed-Quality Hopper" then found_hopper_metric = true end
      end
      assert_true(found_hopper_metric, "Inspector telemetry exposes live Mixed-Quality Hopper inventory summary")

      -- Swap recipe to `er-bearing` (needs `er-steel-ball` + `iron-plate`; `copper-cable` is incompatible!)
      sw_asm.set_recipe("er-bearing")
      remote.call(API, "force_sync")
      local kept_norm = sw_hinv.get_item_count({ name = "iron-plate", quality = "normal" })
      local kept_unc = sw_hinv.get_item_count({ name = "iron-plate", quality = "uncommon" })
      local left_cable = sw_hinv.get_item_count({ name = "copper-cable", quality = "epic" })
      local ground_items = surface.find_entities_filtered({
        type = "item-entity",
        area = { { sw_asm.position.x - 4, sw_asm.position.y - 4 }, { sw_asm.position.x + 4, sw_asm.position.y + 4 } }
      })
      local spilled_epic_cable = 0
      for _, gi in ipairs(ground_items) do
        if gi.stack and gi.stack.valid_for_read and gi.stack.name == "copper-cable" and gi.stack.quality.name == "epic" then
          spilled_epic_cable = spilled_epic_cable + gi.stack.count
        end
        gi.destroy()
      end
      assert_true(kept_norm == 3 and kept_unc == 4 and left_cable == 0 and spilled_epic_cable == 5,
        string.format("Hopper Recipe-Swap Hygiene: kept 3 norm + 4 unc iron-plate and spilled exact 5 epic copper-cable (kept=%d+%d, spilled=%d)",
          kept_norm, kept_unc, spilled_epic_cable))
      sw_hinv.clear()
      sw_asm.destroy({ raise_destroy = true })

      -- 2) Player Mining Hygiene (`event.buffer` transfer: 100% returned, 0 lost, 0 duplicated, 0 orphan hopper!)
      local p = game.get_player(1)
      if p and p.valid then
        local mine_asm = place(surface, { name = "er-mechanical-assembler", position = { -6.5, 8.5 }, direction = N }, assert_true)
        mine_asm.set_recipe("electronic-circuit")
        remote.call(API, "get_hopper_state", mine_asm.unit_number)
        local mh = surface.find_entities_filtered({ name = "er-quality-hopper", position = mine_asm.position, radius = 0.2 })[1]
        local mh_inv = mh.get_inventory(defines.inventory.chest)
        mh_inv.insert({ name = "iron-plate", count = 2, quality = "normal" })
        mh_inv.insert({ name = "iron-plate", count = 3, quality = "uncommon" })
        mh_inv.insert({ name = "copper-cable", count = 7, quality = "epic" })

        local pinv = p.get_main_inventory()
        local b_n = pinv.get_item_count({ name = "iron-plate", quality = "normal" })
        local b_u = pinv.get_item_count({ name = "iron-plate", quality = "uncommon" })
        local b_e = pinv.get_item_count({ name = "copper-cable", quality = "epic" })
        local mpos = mine_asm.position
        assert_true(p.mine_entity(mine_asm, true) == true, "Player mined mixed-quality assembler")
        local a_n = pinv.get_item_count({ name = "iron-plate", quality = "normal" })
        local a_u = pinv.get_item_count({ name = "iron-plate", quality = "uncommon" })
        local a_e = pinv.get_item_count({ name = "copper-cable", quality = "epic" })
        local rem_hoppers = surface.find_entities_filtered({ name = "er-quality-hopper", position = mpos, radius = 0.5 })
        assert_true((a_n - b_n) == 2 and (a_u - b_u) == 3 and (a_e - b_e) == 7 and #rem_hoppers == 0,
          string.format("Hopper Player-Mine Hygiene: returned exact 2 norm + 3 unc + 7 epic items to player & destroyed hopper (deltas=%d,%d,%d, orphans=%d)",
            a_n - b_n, a_u - b_u, a_e - b_e, #rem_hoppers))
      end

      -- 3) Destruction Spill Hygiene (`asm.destroy({ raise_destroy = true })`: 100% spilled, 0 lost/duplicated!)
      local die_asm = place(surface, { name = "er-mechanical-assembler", position = { -6.5, 8.5 }, direction = N }, assert_true)
      die_asm.set_recipe("er-bearing")
      remote.call(API, "get_hopper_state", die_asm.unit_number)
      local dh = surface.find_entities_filtered({ name = "er-quality-hopper", position = die_asm.position, radius = 0.2 })[1]
      local dh_inv = dh.get_inventory(defines.inventory.chest)
      dh_inv.insert({ name = "er-steel-ball", count = 4, quality = "uncommon" })
      dh_inv.insert({ name = "iron-plate", count = 5, quality = "epic" })
      local dpos = die_asm.position
      die_asm.destroy({ raise_destroy = true })
      local spilled = surface.find_entities_filtered({
        type = "item-entity",
        area = { { dpos.x - 4, dpos.y - 4 }, { dpos.x + 4, dpos.y + 4 } }
      })
      local sp_u, sp_e = 0, 0
      for _, gi in ipairs(spilled) do
        if gi.stack and gi.stack.valid_for_read then
          if gi.stack.name == "er-steel-ball" and gi.stack.quality.name == "uncommon" then sp_u = sp_u + gi.stack.count end
          if gi.stack.name == "iron-plate" and gi.stack.quality.name == "epic" then sp_e = sp_e + gi.stack.count end
        end
        gi.destroy()
      end
      local d_orphans = surface.find_entities_filtered({ name = "er-quality-hopper", position = dpos, radius = 0.5 })
      assert_true(sp_u == 4 and sp_e == 5 and #d_orphans == 0,
        string.format("Hopper Destruction Hygiene: spilled exact 4 unc + 5 epic items & 0 orphan hoppers (sp=%d,%d)", sp_u, sp_e))

      -- 4) Shared-Category Quality Selection Preservation on Non-Hopper Machines + Normalization on Hopper Machines!
      local van_asm = place(surface, { name = "assembling-machine-2", position = { -6.5, 8.5 }, direction = N }, assert_true)
      van_asm.set_recipe("electronic-circuit", "uncommon")
      local vr, vq = van_asm.get_recipe()
      assert_true(vr ~= nil and vr.name == "electronic-circuit" and vq ~= nil and vq.name == "uncommon",
        "Shared Recipe Quality Compatibility: non-hopper assembling-machine-2 can select uncommon electronic-circuit")
      van_asm.destroy({ raise_destroy = true })

      local hop_asm = place(surface, { name = "er-mechanical-assembler", position = { -6.5, 8.5 }, direction = N }, assert_true)
      hop_asm.set_recipe("electronic-circuit", "uncommon")
      remote.call(API, "get_hopper_state", hop_asm.unit_number)
      local hr, hq = hop_asm.get_recipe()
      assert_true(hr ~= nil and hr.name == "electronic-circuit" and hq ~= nil and hq.name == "normal",
        "Hopper Recipe Normalization: er-mechanical-assembler normalizes shared recipe selection to normal for mixed-quality feeding")
      hop_asm.destroy({ raise_destroy = true })

      -- 5) Proxy-Module Destruction Spill Hygiene (invalid entity fallback via registry bounds!)
      local die_tacc = place(surface, { name = "er-thermal-accumulator", position = { -6.5, 8.5 } }, assert_true)
      local dt_pos = die_tacc.position
      assert_true(remote.call(API, "install_facility_module", die_tacc.unit_number, "er-mod-thermal-insulation", 2) == 2,
        "Installed 2 thermal liners into test er-thermal-accumulator")
      die_tacc.destroy({ raise_destroy = true })
      remote.call(API, "rescan")
      local mod_spills = surface.find_entities_filtered({
        type = "item-entity",
        area = { { dt_pos.x - 4, dt_pos.y - 4 }, { dt_pos.x + 4, dt_pos.y + 4 } }
      })
      local spilled_liners = 0
      for _, gi in ipairs(mod_spills) do
        if gi.stack and gi.stack.valid_for_read and gi.stack.name == "er-mod-thermal-insulation" then
          spilled_liners = spilled_liners + gi.stack.count
        end
        gi.destroy()
      end
      assert_true(spilled_liners == 2,
        string.format("Proxy Module Destruction Hygiene: destroying er-thermal-accumulator spilled exact 2 thermal liners via bounds fallback (sp=%d)", spilled_liners))
    end

    -- Live Rig Q1: Deterministic `base_output_quality == min(consumed_input_qualities)` (0 quality modules!)
    -- Motor (2.5, 4.5) -> Asm1 (5.5, 4.5): uncommon steel-ball + epic iron-plate => 100% uncommon er-bearing!
    --                  -> Asm2 (8.5, 4.5): 4 normal + 8 epic steel-ball & 6 epic iron-plate => 2 normal + 4 epic er-bearing!
    place(surface, { name = "er-electric-motor", position = { 2.5, 4.5 }, direction = N }, assert_true)
    local q_det1 = place(surface, { name = "er-mechanical-assembler", position = { 5.5, 4.5 }, direction = N }, assert_true)
    q_det1.set_recipe("er-bearing")
    local q_det1_src = place(surface, { name = "steel-chest", position = { 5.5, 1.5 } }, assert_true)
    q_det1_src.insert({ name = "er-steel-ball", count = 16, quality = "uncommon" })
    q_det1_src.insert({ name = "iron-plate", count = 10, quality = "epic" })
    place(surface, { name = "fast-inserter", position = { 5.5, 2.5 }, direction = N }, assert_true)
    local q_det1_out = place(surface, { name = "steel-chest", position = { 5.5, 7.5 } }, assert_true)
    place(surface, { name = "fast-inserter", position = { 5.5, 6.5 }, direction = N }, assert_true)

    local q_det2 = place(surface, { name = "er-mechanical-assembler", position = { 8.5, 4.5 }, direction = N }, assert_true)
    q_det2.set_recipe("er-bearing")
    local q_det2_src1 = place(surface, { name = "steel-chest", position = { 8.0, 1.5 } }, assert_true)
    q_det2_src1.insert({ name = "er-steel-ball", count = 4, quality = "normal" })
    q_det2_src1.insert({ name = "er-steel-ball", count = 10, quality = "epic" })
    place(surface, { name = "fast-inserter", position = { 8.0, 2.5 }, direction = N }, assert_true)
    local q_det2_src2 = place(surface, { name = "steel-chest", position = { 9.0, 1.5 } }, assert_true)
    q_det2_src2.insert({ name = "iron-plate", count = 10, quality = "epic" })
    place(surface, { name = "fast-inserter", position = { 9.0, 2.5 }, direction = N }, assert_true)
    local q_det2_out = place(surface, { name = "steel-chest", position = { 8.5, 7.5 } }, assert_true)
    place(surface, { name = "fast-inserter", position = { 8.5, 6.5 }, direction = N }, assert_true)

    -- Live Rig Q2: Continuous Mixed `normal + uncommon + epic` Multi-Ingredient Assembler + Mixed-Quality Auto-Selecting Central Smelter!
    local q_mix = place(surface, { name = "er-mechanical-assembler", position = { 11.5, 4.5 }, direction = N }, assert_true)
    q_mix.set_recipe("electronic-circuit")
    q_mix.get_module_inventory().insert({ name = "speed-module-3", count = 2 })
    local q_mix_s1 = place(surface, { name = "steel-chest", position = { 11.0, 1.5 } }, assert_true)
    q_mix_s1.insert({ name = "iron-plate", count = 3, quality = "epic" })
    q_mix_s1.insert({ name = "iron-plate", count = 3, quality = "uncommon" })
    q_mix_s1.insert({ name = "iron-plate", count = 3, quality = "normal" })
    place(surface, { name = "fast-inserter", position = { 11.0, 2.5 }, direction = N }, assert_true)
    local q_mix_s2 = place(surface, { name = "steel-chest", position = { 12.0, 1.5 } }, assert_true)
    q_mix_s2.insert({ name = "copper-cable", count = 9, quality = "epic" })
    q_mix_s2.insert({ name = "copper-cable", count = 9, quality = "uncommon" })
    q_mix_s2.insert({ name = "copper-cable", count = 9, quality = "normal" })
    place(surface, { name = "fast-inserter", position = { 12.0, 2.5 }, direction = N }, assert_true)
    local q_mix_out = place(surface, { name = "steel-chest", position = { 11.5, 7.5 } }, assert_true)
    place(surface, { name = "fast-inserter", position = { 11.5, 6.5 }, direction = N }, assert_true)

    -- Heated 830 °C `er-central-smelter` fed mixed 5 epic + 2 uncommon + 3 normal iron-plate -> 2 steel-plate (1 normal + 1 epic)!
    local q_htr = place(surface, { name = "er-electric-heater", position = { 16.0, 5.0 } }, assert_true)
    q_htr.temperature = 845
    place(surface, { name = "er-heat-pipe", position = { 17.5, 4.5 } }, assert_true).temperature = 835
    local q_smelt = place(surface, { name = "er-central-smelter", position = { 19.5, 4.5 } }, assert_true)
    q_smelt.temperature = 825
    q_smelt.get_module_inventory().insert({ name = "speed-module-3", count = 2 })
    local q_smelt_src = place(surface, { name = "steel-chest", position = { 19.5, 1.5 } }, assert_true)
    q_smelt_src.insert({ name = "iron-plate", count = 6, quality = "epic" })
    q_smelt_src.insert({ name = "iron-plate", count = 2, quality = "uncommon" })
    q_smelt_src.insert({ name = "iron-plate", count = 3, quality = "normal" })
    place(surface, { name = "fast-inserter", position = { 19.5, 2.5 }, direction = N }, assert_true)
    local q_smelt_out = place(surface, { name = "steel-chest", position = { 19.5, 7.5 } }, assert_true)
    place(surface, { name = "fast-inserter", position = { 19.5, 6.5 }, direction = N }, assert_true)

    -- Live Rig Q3: Probabilistic Uplift (`2 x er-mod-precision-metrology` = +7.0% quality) + Active Quality Filtering!
    -- 4 high-speed assemblers (120 RPM motor + 1:2 Speed Gearbox = 240 RPM = 4.0x speed!) crafting `er-iron-rod` (0.5s)
    -- from pure `uncommon` iron-plate (~300+ crafts in 500 ticks => >99.9999999% chance of >= rare uplift!).
    -- Output filtered by two quality-filtered inserters per assembler:
    --   - Left output inserter: filter `quality > uncommon` (`rare`, `epic`, `legendary`) -> `uplift_hq_chest`!
    --   - Right output inserter: filter `quality == uncommon` -> `uplift_base_chest`!
    place(surface, { name = "er-electric-motor", position = { 24.5, 4.5 }, direction = N }, assert_true)
    local q_gb = place(surface, { name = "er-gearbox", position = { 26.5, 4.5 }, direction = W }, assert_true)
    remote.call(API, "set_mechanical_control", q_gb.unit_number, { gear_ratio_mode = "speed_1_2" })
    -- Add a second motor so 4 assemblers at 240 RPM have abundant torque!
    place(surface, { name = "er-electric-motor", position = { 41.5, 4.5 }, direction = N }, assert_true)
    local q_gb2 = place(surface, { name = "er-gearbox", position = { 39.5, 4.5 }, direction = E }, assert_true)
    remote.call(API, "set_mechanical_control", q_gb2.unit_number, { gear_ratio_mode = "speed_1_2" })

    local up_asms, up_hq_chests, up_base_chests = {}, {}, {}
    for i = 1, 4 do
      local ax = 28.5 + (i - 1) * 3.0
      local ua = place(surface, { name = "er-mechanical-assembler", position = { ax, 4.5 }, direction = N }, assert_true)
      ua.set_recipe("er-iron-rod")
      ua.get_module_inventory().insert({ name = "er-mod-precision-metrology", count = 2 })
      local usrc = place(surface, { name = "steel-chest", position = { ax, 1.5 } }, assert_true)
      usrc.insert({ name = "iron-plate", count = 200, quality = "uncommon" })
      place(surface, { name = "bulk-inserter", position = { ax, 2.5 }, direction = N }, assert_true)

      -- Quality-filtered output inserter #1 (`quality > uncommon` -> dedicated high-quality chest!)
      local ins_hq = place(surface, { name = "bulk-inserter", position = { ax - 0.5, 6.5 }, direction = N }, assert_true)
      ins_hq.use_filters = true
      ins_hq.set_filter(1, { name = "er-iron-rod", quality = "uncommon", comparator = ">" })
      local ch_hq = place(surface, { name = "steel-chest", position = { ax - 0.5, 7.5 } }, assert_true)

      -- Quality-filtered output inserter #2 (`quality == uncommon` -> standard base-quality chest!)
      local ins_base = place(surface, { name = "bulk-inserter", position = { ax + 0.5, 6.5 }, direction = N }, assert_true)
      ins_base.use_filters = true
      ins_base.set_filter(1, { name = "er-iron-rod", quality = "uncommon", comparator = "=" })
      local ch_base = place(surface, { name = "steel-chest", position = { ax + 0.5, 7.5 } }, assert_true)

      up_asms[i] = ua
      up_hq_chests[i] = ch_hq
      up_base_chests[i] = ch_base
    end

    r.q = {
      det1 = q_det1, det1_out = q_det1_out,
      det2 = q_det2, det2_out = q_det2_out,
      mix = q_mix, mix_out = q_mix_out,
      smelt = q_smelt, smelt_out = q_smelt_out,
      up_asms = up_asms, up_hq_chests = up_hq_chests, up_base_chests = up_base_chests
    }
  end

  -- ==========================================================================
  -- PART B: Public-Facility Connection Propagation & Disconnection Zeroing (ALL 3 PRESETS!)
  -- ==========================================================================

  -- 1. Flywheel (`er-flywheel` + 2 x `er-mod-high-speed-bearing` => 16.0 MJ > 10.0 MJ, 0 aura when disconnected!)
  local fw_base = place(surface, { name = "er-flywheel", position = { 2.5, 16.5 }, direction = N }, assert_true)
  local fw_mod = place(surface, { name = "er-flywheel", position = { 15.5, 16.5 }, direction = N }, assert_true)
  assert_true(fw_mod.get_module_inventory().insert({ name = "er-mod-high-speed-bearing", count = 2 }) == 2,
    "Public Facility: er-flywheel accepts 2 x er-mod-high-speed-bearing")
  -- Charge both from identical electric motors for 210 ticks, then cut motors and coast 2 connected assemblers!
  local fw_m_base = place(surface, { name = "er-electric-motor", position = { -0.5, 16.5 }, direction = N }, assert_true)
  local fw_a_base = place(surface, { name = "er-mechanical-assembler", position = { 5.5, 16.5 }, direction = N }, assert_true)
  fw_a_base.set_recipe("iron-gear-wheel")
  fw_a_base.insert({ name = "iron-plate", count = 400 })
  local fw_a_base2 = place(surface, { name = "er-mechanical-assembler", position = { 8.5, 16.5 }, direction = N }, assert_true)
  fw_a_base2.set_recipe("iron-gear-wheel")
  fw_a_base2.insert({ name = "iron-plate", count = 400 })

  local fw_m_mod = place(surface, { name = "er-electric-motor", position = { 12.5, 16.5 }, direction = N }, assert_true)
  local fw_cl_mod = place(surface, { name = "er-clutch", position = { 17.5, 16.5 } }, assert_true)
  local fw_a_mod = place(surface, { name = "er-mechanical-assembler", position = { 19.5, 16.5 }, direction = N }, assert_true)
  fw_a_mod.set_recipe("iron-gear-wheel")
  fw_a_mod.insert({ name = "iron-plate", count = 400 })
  local fw_a_mod2 = place(surface, { name = "er-mechanical-assembler", position = { 22.5, 16.5 }, direction = N }, assert_true)
  fw_a_mod2.set_recipe("iron-gear-wheel")
  fw_a_mod2.insert({ name = "iron-plate", count = 400 })
  -- Unconnected bystander assembler right next to modded flywheel (no shaft link -> must receive 0 RPM!)
  local fw_bystander = place(surface, { name = "er-mechanical-assembler", position = { 15.5, 19.5 }, direction = N }, assert_true)
  fw_bystander.set_recipe("iron-gear-wheel")
  fw_bystander.insert({ name = "iron-plate", count = 50 })

  -- 2. Large Windmill (`er-large-windmill` + 2 x `er-mod-high-speed-bearing` => 234 N*m > 180 N*m!)
  -- Space >= 24 tiles apart so zero 8.5-tile aerodynamic wake overlap!
  -- 5x5 windmill at x=3.5 covers [1.0, 6.0]; 3x3 rolling mill #1 at x=7.5 covers [6.0, 9.0] -> exact port seam!
  local lw_base = place(surface, { name = "er-large-windmill", position = { 3.5, 28.5 }, direction = N }, assert_true)
  local lw_base_loads = {}
  for i = 1, 5 do
    local rm = place(surface, { name = "er-rolling-mill", position = { 4.5 + i * 3.0, 28.5 }, direction = N }, assert_true)
    rm.set_recipe("er-roll-steel-plate")
    local ip = place(surface, { name = "infinity-pipe", position = { 4.5 + i * 3.0, 26.5 } }, assert_true)
    ip.set_infinity_pipe_filter({ name = "er-molten-steel", percentage = 1.0, temperature = 1600, mode = "at-least" })
    lw_base_loads[i] = rm
  end

  local lw_mod = place(surface, { name = "er-large-windmill", position = { 33.5, 28.5 }, direction = N }, assert_true)
  assert_true(lw_mod.get_module_inventory().insert({ name = "er-mod-high-speed-bearing", count = 2 }) == 2,
    "Public Facility: er-large-windmill accepts 2 x er-mod-high-speed-bearing")
  local lw_mod_loads = {}
  for i = 1, 5 do
    local rm = place(surface, { name = "er-rolling-mill", position = { 34.5 + i * 3.0, 28.5 }, direction = N }, assert_true)
    rm.set_recipe("er-roll-steel-plate")
    local ip = place(surface, { name = "infinity-pipe", position = { 34.5 + i * 3.0, 26.5 } }, assert_true)
    ip.set_infinity_pipe_filter({ name = "er-molten-steel", percentage = 1.0, temperature = 1600, mode = "at-least" })
    lw_mod_loads[i] = rm
  end

  -- 3. Blower & Electric Fan (`2 x er-mod-high-speed-bearing` => +60% plume A0 & +2 range, <= 0.525 wind conservation, 0 through wall!)
  local fan_base = place(surface, { name = "er-electric-fan", position = { 2.0, 38.0 }, direction = E }, assert_true)
  local fan_mod = place(surface, { name = "er-electric-fan", position = { 2.0, 42.0 }, direction = E }, assert_true)
  assert_true(fan_mod.get_module_inventory().insert({ name = "er-mod-high-speed-bearing", count = 2 }) == 2,
    "Public Facility: er-electric-fan accepts 2 x er-mod-high-speed-bearing")

  place(surface, { name = "er-electric-motor", position = { 24.5, 38.5 }, direction = N }, assert_true)
  local blw_base = place(surface, { name = "er-blower", position = { 27.0, 38.0 }, direction = E }, assert_true)
  place(surface, { name = "er-electric-motor", position = { 24.5, 42.5 }, direction = N }, assert_true)
  local blw_mod = place(surface, { name = "er-blower", position = { 27.0, 42.0 }, direction = E }, assert_true)
  assert_true(blw_mod.get_module_inventory().insert({ name = "er-mod-high-speed-bearing", count = 2 }) == 2,
    "Public Facility: er-blower accepts 2 x er-mod-high-speed-bearing")
  local blw_wm = place(surface, { name = "er-windmill", position = { 31.5, 42.5 }, direction = N }, assert_true)

  -- 4. Focusing Lens (`2 x er-mod-precision-metrology` => 8.0x focus > 2.0x base, raising Absorber T_max; 0 W when shutter closed!)
  local em_base = place(surface, { name = "er-laser-emitter", position = { 2.5, 50.5 }, direction = E }, assert_true)
  local lens_base = place(surface, { name = "er-focusing-lens", position = { 7.0, 50.0 }, direction = E }, assert_true)
  local abs_base = place(surface, { name = "er-optical-absorber", position = { 12.0, 50.0 } }, assert_true)

  local em_mod = place(surface, { name = "er-laser-emitter", position = { 2.5, 55.5 }, direction = E }, assert_true)
  local sh_mod = place(surface, { name = "er-optical-shutter", position = { 5.5, 55.5 }, direction = E }, assert_true)
  local lens_mod = place(surface, { name = "er-focusing-lens", position = { 8.0, 55.0 }, direction = E }, assert_true)
  assert_true(lens_mod.get_module_inventory().insert({ name = "er-mod-precision-metrology", count = 2 }) == 2,
    "Public Facility: er-focusing-lens accepts 2 x er-mod-precision-metrology")
  local abs_mod = place(surface, { name = "er-optical-absorber", position = { 13.0, 55.0 } }, assert_true)

  -- 5. Heat Pump (`2 x er-mod-high-speed-bearing` => higher piped -80C throughput; stalls when hot pipe blocked!)
  local hp_base = place(surface, { name = "er-heat-pump", position = { 28.5, 52.5 }, direction = N }, assert_true)
  hp_base.set_recipe("er-heat-pump-chill")
  place(surface, { name = "infinity-pipe", position = { 26.5, 51.5 } }, assert_true)
    .set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" })
  place(surface, { name = "infinity-pipe", position = { 30.5, 51.5 } }, assert_true)
    .set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
  place(surface, { name = "infinity-pipe", position = { 30.5, 53.5 } }, assert_true)
    .set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })

  local hp_mod = place(surface, { name = "er-heat-pump", position = { 38.5, 52.5 }, direction = N }, assert_true)
  hp_mod.set_recipe("er-heat-pump-chill")
  assert_true(hp_mod.get_module_inventory().insert({ name = "er-mod-high-speed-bearing", count = 2 }) == 2,
    "Public Facility: er-heat-pump accepts 2 x er-mod-high-speed-bearing")
  place(surface, { name = "infinity-pipe", position = { 36.5, 51.5 } }, assert_true)
    .set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 15, mode = "at-least" })
  local hp_mod_cold = place(surface, { name = "infinity-pipe", position = { 40.5, 51.5 } }, assert_true)
  hp_mod_cold.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
  local hp_mod_hot = place(surface, { name = "infinity-pipe", position = { 40.5, 53.5 } }, assert_true)
  hp_mod_hot.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 0.0, mode = "at-most" })
  -- Unconnected superconducting coil >6 tiles away (outside 5-tile aura -> must NOT be cooled!)
  local hp_far_coil = place(surface, { name = "er-superconducting-coil", position = { 38.0, 59.0 } }, assert_true)

  -- 6. Thermal Accumulator (`2 x er-mod-thermal-insulation` via proxy => 7.50 MJ/°C conserved buffer along heat pipes, 0 aura!)
  -- Closed-calorimeter verification:
  --   Phase 1 (ticks 1..209): Charge both organically from 15 °C up to identical 250 °C equilibrium via 4 direct 200 MW feeder faces
  --     (tacc_base absorbs ~1,175 MJ; tacc_mod absorbs ~1,762.5 MJ = 1.5x real Joules via conserved HeatBuffer + aux_joules).
  --   Phase 2 (ticks 210..660): Remove all 4 feeders and connect 2 identical 15 °C downstream thermal-load sinks on W & E ports;
  --     verify insulated accumulator & its connected loads sustain >12 °C higher temperature with 0.00 MJ free energy & 0 aura!
  local tacc_base = place(surface, { name = "er-thermal-accumulator", position = { 49.5, 38.5 } }, assert_true)
  local tacc_feeders_b = {
    place(surface, { name = "er-thermal-accumulator", position = { 49.5, 35.5 } }, assert_true),
    place(surface, { name = "er-thermal-accumulator", position = { 46.5, 38.5 } }, assert_true),
    place(surface, { name = "er-thermal-accumulator", position = { 52.5, 38.5 } }, assert_true),
    place(surface, { name = "er-thermal-accumulator", position = { 49.5, 41.5 } }, assert_true),
  }

  local tacc_mod = place(surface, { name = "er-thermal-accumulator", position = { 49.5, 48.5 } }, assert_true)
  assert_true(remote.call(API, "install_facility_module", tacc_mod.unit_number, "er-mod-thermal-insulation", 2) == 2,
    "Public Facility: er-thermal-accumulator 2-slot proxy accepts 2 x er-mod-thermal-insulation")
  local tacc_feeders_m = {
    place(surface, { name = "er-thermal-accumulator", position = { 49.5, 45.5 } }, assert_true),
    place(surface, { name = "er-thermal-accumulator", position = { 46.5, 48.5 } }, assert_true),
    place(surface, { name = "er-thermal-accumulator", position = { 52.5, 48.5 } }, assert_true),
    place(surface, { name = "er-thermal-accumulator", position = { 49.5, 51.5 } }, assert_true),
  }
  -- Unconnected smelter 2 tiles away from insulated thermal accumulator (no heat pipe -> must stay 15.0 °C!)
  local tacc_iso_sm = place(surface, { name = "er-basic-smelter", position = { 53.0, 52.0 } }, assert_true)

  -- 7. Generator (`2 x er-mod-high-speed-bearing` via proxy => tau_max 240 N*m > 150 N*m & eta 90% <= 92% < 100%, isolated grids at y = 74!)
  -- Grid 1 (Base Gen): HP Turbine (2.5, 74.5) [180 RPM, 250 N*m] -> Base Gen (5.5, 74.5) -> isolated pole -> heavy EEI sink (5.5, 77.5)
  local g_hpt_b = place(surface, { name = "er-high-pressure-turbine", position = { 2.5, 74.5 }, direction = N }, assert_true)
  place(surface, { name = "infinity-pipe", position = { 2.5, 71.5 } }, assert_true)
    .set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 500, mode = "at-least" })
  local gen_base = place(surface, { name = "er-generator", position = { 5.5, 74.5 }, direction = N }, assert_true)
  local gp_b = place(surface, { name = "small-electric-pole", position = { 5.5, 76.5 } }, assert_true)
  local gsink_b = place(surface, { name = "electric-energy-interface", position = { 5.5, 78.5 } }, assert_true)
  gsink_b.electric_buffer_size = 20e6; gsink_b.power_usage = 6e6 / 60; gsink_b.power_production = 0; gsink_b.energy = 0

  -- Grid 2 (Modded Gen): HP Turbine (16.5, 74.5) [180 RPM, 250 N*m] -> Modded Gen (19.5, 74.5) -> isolated pole -> heavy EEI sink (19.5, 78.5)
  local g_hpt_m = place(surface, { name = "er-high-pressure-turbine", position = { 16.5, 74.5 }, direction = N }, assert_true)
  place(surface, { name = "infinity-pipe", position = { 16.5, 71.5 } }, assert_true)
    .set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 500, mode = "at-least" })
  local gen_mod = place(surface, { name = "er-generator", position = { 19.5, 74.5 }, direction = N }, assert_true)
  assert_true(remote.call(API, "install_facility_module", gen_mod.unit_number, "er-mod-high-speed-bearing", 2) == 2,
    "Public Facility: er-generator 2-slot proxy accepts 2 x er-mod-high-speed-bearing")
  assert_true(remote.call(API, "install_facility_module", gen_mod.unit_number, "er-mod-catalyst-bed", 1) == 0,
    "Public Facility: er-generator rejects ineligible catalyst module")
  local gp_m = place(surface, { name = "small-electric-pole", position = { 19.5, 76.5 } }, assert_true)
  local gsink_m = place(surface, { name = "electric-energy-interface", position = { 19.5, 78.5 } }, assert_true)
  gsink_m.electric_buffer_size = 20e6; gsink_m.power_usage = 6e6 / 60; gsink_m.power_production = 0; gsink_m.energy = 0

  -- Grid 3 (Closed Motor <-> Modded Generator Loop Conservation: eta 0.85 * 0.90 = 0.765 < 1.0 -> MUST decay to 0!)
  local loop_gen = place(surface, { name = "er-generator", position = { 32.5, 74.5 }, direction = N }, assert_true)
  remote.call(API, "install_facility_module", loop_gen.unit_number, "er-mod-high-speed-bearing", 2)
  local loop_mot = place(surface, { name = "er-electric-motor", position = { 35.5, 74.5 }, direction = N }, assert_true)
  local loop_asm = place(surface, { name = "er-mechanical-assembler", position = { 38.5, 74.5 }, direction = N }, assert_true)
  loop_asm.set_recipe("iron-gear-wheel")
  loop_asm.insert({ name = "iron-plate", count = 200 })
  place(surface, { name = "small-electric-pole", position = { 34.0, 76.5 } }, assert_true)
  loop_mot.energy = 1.0e6 -- Finite 1 MJ seed, zero external power!

  r.pub = {
    fw_base = fw_base, fw_mod = fw_mod, fw_m_base = fw_m_base, fw_m_mod = fw_m_mod,
    fw_cl_mod = fw_cl_mod, fw_a_base = fw_a_base, fw_a_mod = fw_a_mod, fw_bystander = fw_bystander,
    lw_base = lw_base, lw_mod = lw_mod, lw_base_loads = lw_base_loads, lw_mod_loads = lw_mod_loads,
    fan_base = fan_base, fan_mod = fan_mod, blw_base = blw_base, blw_mod = blw_mod, blw_wm = blw_wm,
    em_base = em_base, lens_base = lens_base, abs_base = abs_base,
    em_mod = em_mod, sh_mod = sh_mod, lens_mod = lens_mod, abs_mod = abs_mod,
    hp_base = hp_base, hp_mod = hp_mod, hp_mod_hot = hp_mod_hot, hp_far_coil = hp_far_coil,
    tacc_feeders_b = tacc_feeders_b, tacc_base = tacc_base,
    tacc_feeders_m = tacc_feeders_m, tacc_mod = tacc_mod, tacc_iso_sm = tacc_iso_sm,
    gen_base = gen_base, gen_mod = gen_mod, gp_b = gp_b, gp_m = gp_m,
    loop_gen = loop_gen, loop_mot = loop_mot, loop_asm = loop_asm
  }
end

-- ============================================================================
-- 3. Timed Verification Steps (Tick 210 & Tick 660)
-- ============================================================================
function M.step(tick, surface, assert_true, assert_near, tlog)
  local r = storage.er_quality_mod_rigs
  if not r then return false end
  local p = r.pub

  -- Charge both thermal accumulators organically via 4 direct 200 MW feeder faces up to identical 250 °C cutoff during ticks 1..209
  if tick < 210 then
    local fb_t = (p.tacc_base and p.tacc_base.valid and p.tacc_base.temperature < 250.0) and 1000.0 or 250.0
    for _, f in ipairs(p.tacc_feeders_b or {}) do
      if f and f.valid then f.temperature = fb_t end
    end
    local fm_t = (p.tacc_mod and p.tacc_mod.valid and p.tacc_mod.temperature < 250.0) and 1000.0 or 250.0
    for _, f in ipairs(p.tacc_feeders_m or {}) do
      if f and f.valid then f.temperature = fm_t end
    end
  end

  -- Tick 210: Check Flywheel capacity, Windmill torque, Airflow range & conservation, Lens 8.0x focus, Generator boost -> then trigger disconnects/cutoffs!
  if tick == 210 then
    -- 1) Flywheel charged capacity boost & zero bystander aura
    local snap_fw_b = remote.call(API, "get_mechanical_debug", p.fw_base.unit_number)
    local snap_fw_m = remote.call(API, "get_mechanical_debug", p.fw_mod.unit_number)
    assert_near(snap_fw_m.max_joules / 1e6, 16.0, 0.05, "Public Facility (Flywheel): 2 bearings scale E_max from 10.0 MJ to 16.0 MJ")
    assert_true(snap_fw_m.stored_joules > snap_fw_b.stored_joules * 1.35,
      string.format("Public Facility (Flywheel): modded flywheel charged faster/higher along connected shaft (%.2f MJ vs %.2f MJ)",
        snap_fw_m.stored_joules / 1e6, snap_fw_b.stored_joules / 1e6))
    assert_true(p.fw_bystander.disabled_by_script == true and p.fw_bystander.products_finished == 0,
      "Public Facility (Flywheel): unconnected adjacent assembler receives 0 RPM (zero aura)")
    -- Cut both charging motors so flywheels coast their connected assemblers!
    p.fw_m_base.destroy({ raise_destroy = true })
    p.fw_m_mod.destroy({ raise_destroy = true })

    -- 2) Large Windmill torque ceiling boost along connected shaft
    local sp_lw_b = p.lw_base_loads[1].crafting_speed
    local sp_lw_m = p.lw_mod_loads[1].crafting_speed
    assert_true(sp_lw_m > sp_lw_b * 1.22,
      string.format("Public Facility (Large Windmill): 2 bearings boost shaft torque ceiling & connected rolling-mill speed (%.3fx vs %.3fx)",
        sp_lw_m, sp_lw_b))

    -- 3) Electric Fan & Mechanical Blower plume strength + extended range + windwheel <= 0.525 conservation + wall occlusion!
    local air_b_d5 = remote.call(API, "get_airflow_at", surface.index, 2 + OX + 5, 38)
    local air_m_d5 = remote.call(API, "get_airflow_at", surface.index, 2 + OX + 5, 42)
    local air_b_d9 = remote.call(API, "get_airflow_at", surface.index, 2 + OX + 9, 38)
    local air_m_d9 = remote.call(API, "get_airflow_at", surface.index, 2 + OX + 9, 42)
    assert_true(air_m_d5 > air_b_d5 * 1.45 and air_b_d9 == 0 and air_m_d9 > 0.40,
      string.format("Public Facility (Electric Fan): 2 bearings scale plume A(5) (%.2f vs %.2f) and extend range to d=9 (%.2f vs %.2f)",
        air_m_d5, air_b_d5, air_m_d9, air_b_d9))

    local blw_b_d7 = remote.call(API, "get_airflow_at", surface.index, 27 + OX + 7, 38)
    local blw_m_d7 = remote.call(API, "get_airflow_at", surface.index, 27 + OX + 7, 42)
    assert_true(blw_b_d7 == 0 and blw_m_d7 > 0.20,
      string.format("Public Facility (Blower): 2 bearings extend open plume range to d=7 (%.2f vs %.2f)", blw_m_d7, blw_b_d7))
    local _, wind_gain_w = remote.call(API, "get_wind_coupling_boost", p.blw_wm)
    local sim_gain_w, blw_in_w = remote.call(API, "simulate_wind_coupling", p.blw_mod, { p.blw_wm })
    assert_true(blw_in_w > 200000 and wind_gain_w <= blw_in_w * 0.526 and sim_gain_w <= blw_in_w * 0.526,
      string.format("Public Facility (Blower Conservation): modded wind coupling %.0f W <= 52.5%% of shaft input %.0f W (< 1.0)",
        wind_gain_w, blw_in_w))
    -- Block modded electric fan corridor with stone walls -> downstream airflow must drop to 0!
    place(surface, { name = "stone-wall", position = { 4.5, 41.5 } }, assert_true)
    place(surface, { name = "stone-wall", position = { 4.5, 42.5 } }, assert_true)

    -- 4) Optical Condenser Lens (`2 x er-mod-precision-metrology` => 8.0x focus > 2.0x base!)
    local w_b, foc_b, _, tmax_b = remote.call(API, "get_received_beam", p.abs_base.unit_number)
    local w_m, foc_m, _, tmax_m = remote.call(API, "get_received_beam", p.abs_mod.unit_number)
    assert_true(w_b > 1e6 and w_m > 1e6 and foc_m >= 7.9 and foc_b <= 2.1 and tmax_m > tmax_b + 300.0,
      string.format("Public Facility (Focusing Lens): 2 metrology rigs raise focus %.1fx -> %.1fx and absorber T_max %.0f°C -> %.0f°C",
        foc_b, foc_m, tmax_b, tmax_m))
    -- Close optical shutter to disconnect beam -> downstream boost must vanish to 0 W!
    remote.call(API, "optics_action", p.sh_mod.unit_number, "toggle_shutter_open")

    -- 5) Generator capacity & efficiency boost along connected shaft + electric network
    local gen_b_w = (p.gen_base.power_production or 0) * 60.0
    local gen_m_w = (p.gen_mod.power_production or 0) * 60.0
    assert_true(gen_m_w > gen_b_w * 1.15 and gen_m_w <= 4.50e6 * 0.921,
      string.format("Public Facility (Generator): 2 bearings boost output %.2f MW -> %.2f MW while respecting <=92%% turbine shaft conservation",
        gen_b_w / 1e6, gen_m_w / 1e6))

    -- Cut all 4 charging feeders at ~250 °C equilibrium and attach 2 cold (15 °C) downstream thermal sinks on W & E ports!
    assert_true(p.tacc_iso_sm.temperature <= 15.1,
      "Public Facility (Thermal Accumulator): unconnected smelter 2 tiles away stays at 15.0°C (zero thermal aura)")
    for _, f in ipairs(p.tacc_feeders_b or {}) do
      if f and f.valid then f.destroy({ raise_destroy = true }) end
    end
    for _, f in ipairs(p.tacc_feeders_m or {}) do
      if f and f.valid then f.destroy({ raise_destroy = true }) end
    end
    p.tacc_sinks_b = {
      place(surface, { name = "er-thermal-accumulator", position = { 46.5, 38.5 } }, assert_true),
      place(surface, { name = "er-thermal-accumulator", position = { 52.5, 38.5 } }, assert_true),
    }
    p.tacc_sinks_m = {
      place(surface, { name = "er-thermal-accumulator", position = { 46.5, 48.5 } }, assert_true),
      place(surface, { name = "er-thermal-accumulator", position = { 52.5, 48.5 } }, assert_true),
    }
    return false
  end

  if tick == 390 then
    -- Verify Heat Pump throughput boost before cutting hot outlet pipe
    assert_true(p.hp_mod.products_finished > p.hp_base.products_finished,
      string.format("Public Facility (Heat Pump): 2 bearings boost piped -80°C coolant cycles (%d > %d)",
        p.hp_mod.products_finished, p.hp_base.products_finished))
    local far_coil_info = remote.call(API, "get_entity_info", p.hp_far_coil.unit_number)
    assert_true(far_coil_info ~= nil and tostring(far_coil_info.status_text):find("10.0 T", 1, true) == nil,
      "Public Facility (Heat Pump): modules do NOT expand cryo aura to unconnected coil")
    p.hp_mod_hot.set_infinity_pipe_filter({ name = "er-thermal-coolant", percentage = 1.0, temperature = 200, mode = "at-least" })
    p.hp_mod.set_fluid(p.hp_mod.fluids_count, { name = "er-thermal-coolant", amount = 1000, temperature = 200 })
    return false
  end

  -- Tick 510: Disconnect modded flywheel clutch!
  if tick == 510 then
    assert_true(p.fw_a_mod.crafting_speed > p.fw_a_base.crafting_speed * 1.10,
      string.format("Public Facility (Flywheel Coast): modded flywheel sustains higher connected coast speed (%.3fx vs %.3fx)",
        p.fw_a_mod.crafting_speed, p.fw_a_base.crafting_speed))
    remote.call(API, "set_mechanical_control", p.fw_cl_mod.unit_number, { manual_engaged = false })
    return false
  end

  if tick == 565 then
    p.hp_cycles_post_full = p.hp_mod.products_finished
    p.hp_base_post_full = p.hp_base.products_finished
    return false
  end

  -- Tick 720: Final assertions for Disconnection Zeroing, Conservation Loops, Thermal Retention, Proxy Module Return & Live Mixed-Quality Hoppers!
  if tick == 720 then
    tlog("=== PR-2d (#27) TICK 720: Final Hopper, Uplift, Active Filtering & Public-Facility Disconnection Checks ===")

    -- 1) Disconnected public-facility gains vanish completely (0 aura!)
    assert_true(p.fw_a_mod.disabled_by_script == true,
      "Disconnection Check (Flywheel): opening clutch drops downstream assembler to 0 RPM")
    local blocked_air_d9 = remote.call(API, "get_airflow_at", surface.index, 2 + OX + 9, 42)
    assert_true(blocked_air_d9 == 0,
      "Disconnection Check (Electric Fan): solid wall drops downstream modded plume to 0")
    local w_closed = remote.call(API, "get_received_beam", p.abs_mod.unit_number)
    assert_true(w_closed == 0,
      "Disconnection Check (Focusing Lens): closing inline shutter drops downstream beam to 0 W")
    local hp_stalled = (p.hp_mod.status == defines.entity_status.full_output)
      and (p.hp_mod.products_finished == (p.hp_cycles_post_full or -1))
      and (p.hp_base.products_finished > (p.hp_base_post_full or 0))
    assert_true(hp_stalled,
      string.format("Conservation Check (Heat Pump): blocked modded heat pump hits full_output with 0 post-full cycles (%d -> %d, status=%s) while unblocked control advances (%d -> %d)",
        p.hp_cycles_post_full or -1, p.hp_mod.products_finished, tostring(p.hp_mod.status), p.hp_base_post_full or -1, p.hp_base.products_finished))

    -- 2) Closed Motor <-> Modded Generator (90% eff) loop strictly decays (< 1.0 round-trip, zero free energy!)
    assert_true(p.loop_asm.disabled_by_script == true or p.loop_asm.crafting_speed < 0.15,
      string.format("Conservation Check (Modded Generator): closed Motor<->Gen loop strictly decayed (speed=%.3fx, disabled=%s)",
        p.loop_asm.crafting_speed, tostring(p.loop_asm.disabled_by_script)))

    -- Verify mining modded `er-generator` returns its 2 proxy `er-mod-high-speed-bearing` modules cleanly!
    local pl = game.get_player(1)
    if pl and pl.valid and p.gen_mod.valid then
      local pinv = pl.get_main_inventory()
      local before_m = pinv.get_item_count("er-mod-high-speed-bearing")
      assert_true(pl.mine_entity(p.gen_mod, true) == true, "Player mined modded er-generator")
      local after_m = pinv.get_item_count("er-mod-high-speed-bearing")
      assert_true((after_m - before_m) == 2,
        string.format("Proxy Module Hygiene: mining er-generator returned exact 2 x er-mod-high-speed-bearing (delta=%d)", after_m - before_m))
    end

    -- 3) Insulated Thermal Accumulator delivered more heat & higher temperature along connected ports with 0 free Joules & 0 aura!
    local sb_avg = ((p.tacc_sinks_b[1].temperature or 15) + (p.tacc_sinks_b[2].temperature or 15)) * 0.5
    local sm_avg = ((p.tacc_sinks_m[1].temperature or 15) + (p.tacc_sinks_m[2].temperature or 15)) * 0.5
    assert_true(p.tacc_mod.temperature > p.tacc_base.temperature + 12.0
      and sm_avg > sb_avg + 10.0
      and p.tacc_iso_sm.temperature <= 15.1,
      string.format("Public Facility (Thermal Accumulator): insulated block & connected sinks retained higher temperature (block %.1f°C > %.1f°C, sinks %.1f°C > %.1f°C, unconnected %.1f°C)",
        p.tacc_mod.temperature, p.tacc_base.temperature, sm_avg, sb_avg, p.tacc_iso_sm.temperature))

    -- 4) Pure Base vs Quality Hopper Live Assertions
    if not r.has_quality then
      assert_true(remote.call(API, "get_hopper_count") == 0,
        "Pure Base Live Check: 0 quality hoppers exist after 660 ticks of full factory operation")
    else
      local q = r.q
      -- Q1A: `uncommon` + `epic` -> 100% deterministic `uncommon`!
      local det1_tot, det1_by_q = count_chest_by_quality(q.det1_out, "er-bearing")
      assert_true(det1_tot >= 4 and (det1_by_q["uncommon"] or 0) == det1_tot,
        string.format("Deterministic Base Quality (uncommon + epic -> uncommon): %d/%d uncommon (0 normal, 0 epic)",
          det1_by_q["uncommon"] or 0, det1_tot))

      -- Q1B: `4 normal + 10 epic steel-ball` + `epic iron-plate` -> lowest quality consumed first (2 normal, then epic)!
      local det2_tot, det2_by_q = count_chest_by_quality(q.det2_out, "er-bearing")
      assert_true(det2_tot >= 4 and (det2_by_q["normal"] or 0) == 2 and (det2_by_q["epic"] or 0) >= 2
        and ((det2_by_q["normal"] or 0) + (det2_by_q["epic"] or 0) == det2_tot),
        string.format("Lowest-Quality-First Deduction: exact 2 normal then %d epic er-bearing (total=%d)",
          det2_by_q["epic"] or 0, det2_tot))

      -- Q2A: Continuous 3-tier mixed `normal + uncommon + epic` multi-ingredient electronic-circuit line (zero clogging!)
      local mix_tot, mix_by_q = count_chest_by_quality(q.mix_out, "electronic-circuit")
      assert_true(mix_tot >= 7 and (mix_by_q["normal"] or 0) >= 2
        and (mix_by_q["uncommon"] or 0) >= 2 and (mix_by_q["epic"] or 0) >= 2,
        string.format("Mixed-Quality Continuous Line: crafted %d electronic-circuits across normal(%d)/uncommon(%d)/epic(%d) without clogging!",
          mix_tot, mix_by_q["normal"] or 0, mix_by_q["uncommon"] or 0, mix_by_q["epic"] or 0))

      -- Q2B: Auto-selecting furnace (`er-central-smelter`) mixed `2 norm + 2 unc + 11 epic iron-plate` -> `1 normal + 2 epic steel-plate`!
      local sm_tot, sm_by_q = count_chest_by_quality(q.smelt_out, "steel-plate")
      assert_true(sm_tot >= 2 and (sm_by_q["normal"] or 0) == 1 and (sm_by_q["epic"] or 0) >= 1,
        string.format("Mixed-Quality Auto-Furnace (5x iron-plate -> steel-plate): crafted %d steel-plates (normal=%d, epic=%d) without clogging!",
          sm_tot, sm_by_q["normal"] or 0, sm_by_q["epic"] or 0))

      -- Q3: Probabilistic Uplift (`2 x er-mod-precision-metrology` = +7.0%) + Active Quality Filtering!
      local hq_total, base_total, normal_leaks = 0, 0, 0
      for i = 1, 4 do
        local ht, hq_map = count_chest_by_quality(q.up_hq_chests[i], "er-iron-rod")
        local bt, bq_map = count_chest_by_quality(q.up_base_chests[i], "er-iron-rod")
        hq_total = hq_total + ht
        base_total = base_total + bt
        normal_leaks = normal_leaks + (hq_map["normal"] or 0) + (hq_map["uncommon"] or 0) + (bq_map["normal"] or 0)
      end
      assert_true(base_total >= 40 and hq_total >= 2 and normal_leaks == 0,
        string.format("Probabilistic Uplift & Active Quality Filtering: %d uplifted (>=rare) separated into HQ chests, %d base (uncommon) in main chests, 0 normal leaks!",
          hq_total, base_total))
    end

    return true
  end

  return false
end

return M
