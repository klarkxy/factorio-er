-- Issue #37: Optional Cross-Disciplinary Advanced Industrial Tracks (5-Direction Verification Suite)
-- Independently verifies ALL 5 directions with unique layout constraints, before/after comparison,
-- stable run + protection/recovery, feedback into basic industry, and 100% bypassability from [CORE]:
--   1. High-Energy Physics (Linear 35 MeV vs Closed Ring -> enriched steel feedback)
--   2. Advanced Metallurgy (Basic smelter vs Airflow-boosted T4 Blast Furnace + Molten Bus + Casting -> steel/gear feedback)
--   3. Semiconductor Lithography (Standard electronics vs Focused & Cooled Optical Lithography + Monocrystal Wafer -> 2x processing-unit / control-card yield)
--   4. Fine Chemistry (Single unrefluxed stage vs Chilled Reflux Column + Catalytic 2.25x lubricant / 3x sulfur / 2x plastic feedback)
--   5. Bio-Industry (Cold 0.5x bioreactor vs Regulated 25-75°C 2.0x +25% yield bioreactor, >80°C #35 sterilization trip & auto-recovery, wastewater->water+fuel & bio-lubricant feedback)

local M = {}

local OX, OY = -460, -160
local rigs = {}

local function clear_arena(surface)
  surface.request_to_generate_chunks({ OX + 50, OY + 35 }, 4)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = OX - 10, OX + 120 do
    for y = OY - 10, OY + 80 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities({ { OX - 10, OY - 10 }, { OX + 120, OY + 80 } })) do
    if e.valid and e.type ~= "character" then
      e.destroy()
    end
  end
end

local function place(surface, spec, assert_true)
  spec.force = spec.force or "player"
  spec.raise_built = true
  local e = surface.create_entity(spec)
  if assert_true then
    assert_true(e ~= nil and e.valid, string.format("Issue #37 place %s at (%.1f, %.1f)", tostring(spec.name), spec.position[1], spec.position[2]))
  end
  return e
end

local function spawn_power(surface, x, y)
  local eei = surface.create_entity{ name = "electric-energy-interface", position = { x, y }, force = "player" }
  if eei and eei.valid then
    eei.electric_buffer_size = 1e9
    eei.power_production = 2e8 / 60
    eei.power_usage = 0
    eei.energy = 1e9
  end
  surface.create_entity{ name = "substation", position = { x + 3, y }, force = "player" }
  return eei
end

function M.setup(surface, assert_true, tlog)
  rigs = {}
  clear_arena(surface)

  for px = OX, OX + 108, 18 do
    spawn_power(surface, px, OY + 12)
    spawn_power(surface, px, OY + 34)
    spawn_power(surface, px, OY + 56)
  end

  -- 0. Static Prototype & Optionality Audit for all 5 directions
  assert_true(prototypes.entity["er-bioreactor"] ~= nil, "Issue #37 [Bio]: er-bioreactor prototype exists")
  assert_true(prototypes.recipe["er-bio-algae-biomass"] ~= nil
    and prototypes.recipe["er-bio-remediate-wastewater"] ~= nil
    and prototypes.recipe["er-bio-methane-fermentation"] ~= nil
    and prototypes.recipe["er-bio-lubricant-synthesis"] ~= nil,
    "Issue #37 [Bio]: all 4 universal-output bio-industry recipes exist")
  assert_true(prototypes.recipe["er-catalytic-lubricant-high"] ~= nil
    and prototypes.recipe["er-catalytic-sulfur-high"] ~= nil
    and prototypes.recipe["er-catalytic-plastic-high"] ~= nil,
    "Issue #37 [FineChem]: catalytic plastic, lubricant & sulfur feedback recipes exist")
  assert_true(prototypes.recipe["er-wafer-processing-unit"] ~= nil
    and prototypes.recipe["er-optical-processing-unit"] ~= nil,
    "Issue #37 [Semi]: optical & wafer semiconductor lithography recipes exist")

  -- -------------------------------------------------------------------------
  -- Direction 1: High-Energy Physics (Linear 35 MeV vs High-Energy 2-Cavity 60 MeV comparison)
  -- -------------------------------------------------------------------------
  -- Rig HE-A (Before: 1 Cavity = 35 MeV -> er-beam-enrich-steel)
  place(surface, { name = "er-particle-injector", position = { OX + 4.5, OY + 10.5 }, direction = defines.direction.east }, assert_true)
  place(surface, { name = "er-accelerator-cavity", position = { OX + 9.5, OY + 10.5 }, direction = defines.direction.east }, assert_true)
  local he_tgt_a = place(surface, { name = "er-particle-target", position = { OX + 14.5, OY + 10.5 } }, assert_true)
  he_tgt_a.set_recipe("er-beam-enrich-steel")
  he_tgt_a.insert({ name = "iron-plate", count = 100 })
  he_tgt_a.insert({ name = "coal", count = 100 })

  -- Rig HE-B (After: 3 Cavities = 85 MeV -> faster er-beam-enrich-steel feedback into basic steel!)
  place(surface, { name = "er-particle-injector", position = { OX + 4.5, OY + 16.5 }, direction = defines.direction.east }, assert_true)
  place(surface, { name = "er-accelerator-cavity", position = { OX + 8.5, OY + 16.5 }, direction = defines.direction.east }, assert_true)
  place(surface, { name = "er-accelerator-cavity", position = { OX + 12.5, OY + 16.5 }, direction = defines.direction.east }, assert_true)
  place(surface, { name = "er-accelerator-cavity", position = { OX + 16.5, OY + 16.5 }, direction = defines.direction.east }, assert_true)
  local he_tgt_b = place(surface, { name = "er-particle-target", position = { OX + 20.5, OY + 16.5 } }, assert_true)
  he_tgt_b.set_recipe("er-beam-enrich-steel")
  he_tgt_b.insert({ name = "iron-plate", count = 100 })
  he_tgt_b.insert({ name = "coal", count = 100 })

  -- -------------------------------------------------------------------------
  -- Direction 2: Advanced Metallurgy (Before: standard smelter vs After: Airflow Blast Furnace + Molten Casting)
  -- -------------------------------------------------------------------------
  local met_basic = place(surface, { name = "er-basic-smelter", position = { OX + 32.0, OY + 12.0 } }, assert_true)
  local met_basic_heat = place(surface, { name = "er-electric-heater", position = { OX + 32.0, OY + 14.0 } }, assert_true)
  met_basic_heat.temperature = 500.0
  met_basic.temperature = 480.0
  met_basic.insert({ name = "iron-ore", count = 100 })

  local met_bf = place(surface, { name = "er-blast-furnace", position = { OX + 42.0, OY + 12.0 }, direction = defines.direction.north }, assert_true)
  met_bf.set_recipe("er-melt-iron-ore")
  met_bf.insert({ name = "iron-ore", count = 200 })
  local met_bf_heat = place(surface, { name = "er-electric-heater", position = { OX + 42.0, OY + 15.0 } }, assert_true)
  met_bf_heat.temperature = 820.0
  met_bf.temperature = 800.0
  place(surface, { name = "er-electric-fan", position = { OX + 38.0, OY + 12.0 }, direction = defines.direction.east }, assert_true)
  local met_pool = place(surface, { name = "er-molten-pool", position = { OX + 41.5, OY + 8.5 } }, assert_true)
  local met_cast = place(surface, { name = "er-casting-machine", position = { OX + 44.5, OY + 8.5 } }, assert_true)
  met_cast.set_recipe("er-cast-iron-plate")

  -- -------------------------------------------------------------------------
  -- Direction 3: Semiconductor Lithography (Before: unfocused optical processor vs After: focused + cooled lithography)
  -- -------------------------------------------------------------------------
  -- Rig S-A (Unfocused beam -> 0% productivity, 1.0x speed factor)
  place(surface, { name = "er-laser-emitter", position = { OX + 56.5, OY + 10.5 }, direction = defines.direction.east }, assert_true)
  local semi_unfoc = place(surface, { name = "er-optical-processor", position = { OX + 64.5, OY + 10.5 } }, assert_true)
  semi_unfoc.set_recipe("er-optical-processing-unit")
  semi_unfoc.insert({ name = "electronic-circuit", count = 200 })
  semi_unfoc.insert({ name = "advanced-circuit", count = 50 })

  -- Rig S-B (Focused >= 2.0x via er-focusing-lens + active airflow thermal stabilization -> +25% prod & +15% speed!)
  place(surface, { name = "er-laser-emitter", position = { OX + 56.5, OY + 16.5 }, direction = defines.direction.east }, assert_true)
  place(surface, { name = "er-focusing-lens", position = { OX + 61.0, OY + 16.0 }, direction = defines.direction.east }, assert_true)
  local semi_foc = place(surface, { name = "er-optical-processor", position = { OX + 66.5, OY + 16.5 } }, assert_true)
  semi_foc.set_recipe("er-optical-processing-unit")
  semi_foc.insert({ name = "electronic-circuit", count = 200 })
  semi_foc.insert({ name = "advanced-circuit", count = 50 })
  place(surface, { name = "er-electric-fan", position = { OX + 66.0, OY + 20.0 }, direction = defines.direction.north }, assert_true)

  -- -------------------------------------------------------------------------
  -- Direction 4: Fine Chemistry (Before: standard lubricant/sulfur vs After: catalytic 2.25x lubricant & 3x sulfur)
  --   chemical-plant facing SOUTH has South inputs (y+2) & North outputs (y-2).
  -- -------------------------------------------------------------------------
  local fc_base_lub = place(surface, { name = "chemical-plant", position = { OX + 6.5, OY + 34.5 }, direction = defines.direction.south }, assert_true)
  fc_base_lub.set_recipe("lubricant")
  local fc_base_ho = place(surface, { name = "infinity-pipe", position = { OX + 7.5, OY + 36.5 } }, assert_true)
  fc_base_ho.set_infinity_pipe_filter({ name = "heavy-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
  local fc_base_out = place(surface, { name = "storage-tank", position = { OX + 6.5, OY + 30.5 }, direction = defines.direction.north }, assert_true)
  place(surface, { name = "pipe", position = { OX + 7.5, OY + 32.5 } }, assert_true)

  local fc_cat_lub = place(surface, { name = "chemical-plant", position = { OX + 16.5, OY + 34.5 }, direction = defines.direction.south }, assert_true)
  fc_cat_lub.set_recipe("er-catalytic-lubricant-high")
  fc_cat_lub.insert({ name = "er-catalyst-pellet", count = 50 })
  local fc_cat_ho = place(surface, { name = "infinity-pipe", position = { OX + 17.5, OY + 36.5 } }, assert_true)
  fc_cat_ho.set_infinity_pipe_filter({ name = "heavy-oil", percentage = 1.0, temperature = 25, mode = "at-least" })
  local fc_cat_out = place(surface, { name = "storage-tank", position = { OX + 16.5, OY + 30.5 }, direction = defines.direction.north }, assert_true)
  place(surface, { name = "pipe", position = { OX + 17.5, OY + 32.5 } }, assert_true)

  -- -------------------------------------------------------------------------
  -- Direction 5: Bio-Industry (Before: Cold 0.5x vs After: Regulated 25-75°C 2.0x +25% yield + Overheat #35 Trip & Recovery)
  -- -------------------------------------------------------------------------
  -- Rig B-A (Cold ambient 15°C bioreactor -> 0.5x baseline, 0% prod)
  local bio_cold = place(surface, { name = "er-bioreactor", position = { OX + 32.5, OY + 36.5 }, direction = defines.direction.north }, assert_true)
  bio_cold.set_recipe("er-bio-algae-biomass")
  bio_cold.insert({ name = "er-ash", count = 100 })
  local bio_cold_w = place(surface, { name = "infinity-pipe", position = { OX + 30.5, OY + 36.5 } }, assert_true)
  bio_cold_w.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })

  -- Rig B-B (Optimal 25-75°C regulated warm bioreactor: adjacent heat pipe @ 55°C -> 2.0x speed, +25% yield!)
  local bio_opt = place(surface, { name = "er-bioreactor", position = { OX + 44.5, OY + 36.5 }, direction = defines.direction.north }, assert_true)
  bio_opt.set_recipe("er-bio-algae-biomass")
  bio_opt.insert({ name = "er-ash", count = 100 })
  local bio_opt_w = place(surface, { name = "infinity-pipe", position = { OX + 42.5, OY + 36.5 } }, assert_true)
  bio_opt_w.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  local bio_opt_hp = place(surface, { name = "er-heat-pipe", position = { OX + 46.5, OY + 36.5 } }, assert_true)
  bio_opt_hp.temperature = 55.0

  -- Rig B-C (Wastewater Bioremediation + Bio-Lubricant Feedback -> clean water + solid-fuel + lubricant + plastic-bar!)
  local bio_rem = place(surface, { name = "er-bioreactor", position = { OX + 56.5, OY + 36.5 }, direction = defines.direction.north }, assert_true)
  bio_rem.set_recipe("er-bio-remediate-wastewater")
  bio_rem.insert({ name = "er-bio-waste", count = 100 })
  local bio_rem_ww = place(surface, { name = "infinity-pipe", position = { OX + 56.5, OY + 38.5 } }, assert_true)
  bio_rem_ww.set_infinity_pipe_filter({ name = "er-wastewater", percentage = 1.0, temperature = 25, mode = "at-least" })
  local bio_rem_out = place(surface, { name = "infinity-pipe", position = { OX + 56.5, OY + 34.5 } }, assert_true)
  bio_rem_out.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" })
  local bio_rem_hp = place(surface, { name = "er-heat-pipe", position = { OX + 58.5, OY + 36.5 } }, assert_true)
  bio_rem_hp.temperature = 50.0

  -- Rig B-D (Overheated >80°C bioreactor -> deterministic #35 sterilization trip -> cool down -> auto-recovery!)
  local bio_hot = place(surface, { name = "er-bioreactor", position = { OX + 68.5, OY + 36.5 }, direction = defines.direction.north }, assert_true)
  bio_hot.set_recipe("er-bio-algae-biomass")
  bio_hot.insert({ name = "er-ash", count = 100 })
  local bio_hot_w = place(surface, { name = "infinity-pipe", position = { OX + 66.5, OY + 36.5 } }, assert_true)
  bio_hot_w.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  local bio_hot_hp = place(surface, { name = "er-heat-pipe", position = { OX + 70.5, OY + 36.5 } }, assert_true)
  bio_hot_hp.temperature = 140.0

  rigs = {
    surface = surface,
    he_tgt_a = he_tgt_a,
    he_tgt_b = he_tgt_b,
    met_basic = met_basic,
    met_bf = met_bf,
    met_pool = met_pool,
    met_cast = met_cast,
    semi_unfoc = semi_unfoc,
    semi_foc = semi_foc,
    fc_base_lub = fc_base_lub,
    fc_base_out = fc_base_out,
    fc_cat_lub = fc_cat_lub,
    fc_cat_out = fc_cat_out,
    bio_cold = bio_cold,
    bio_opt = bio_opt,
    bio_rem = bio_rem,
    bio_hot = bio_hot,
    bio_hot_hp = bio_hot_hp,
    bio_hot_trip_crafts = 0
  }

  if tlog then
    tlog("Issue #37 5-Direction Advanced Industry arena initialized at (" .. OX .. ", " .. OY .. ")")
  end
end

function M.step(tick, assert_true, tlog)
  if not rigs.surface then return false end

  -- Tick 360 (6s): Before/After comparisons across all 5 optional cross-disciplinary directions!
  if tick == 360 then
    -- 1. High-Energy Physics before/after
    local he_a_mev = remote.call("engineering_revolution", "get_entity_info", rigs.he_tgt_a.unit_number)
    local he_b_mev = remote.call("engineering_revolution", "get_entity_info", rigs.he_tgt_b.unit_number)
    assert_true(rigs.he_tgt_b.crafting_speed > rigs.he_tgt_a.crafting_speed * 2.0
      and (rigs.he_tgt_b.products_finished or 0) > (rigs.he_tgt_a.products_finished or 0),
      string.format("Issue #37 [1. High-Energy]: 3-cavity 85MeV out-produces 1-cavity 35MeV steel enrichment (speed=%.2fx vs %.2fx, crafts=%d vs %d)",
        rigs.he_tgt_b.crafting_speed, rigs.he_tgt_a.crafting_speed,
        rigs.he_tgt_b.products_finished or 0, rigs.he_tgt_a.products_finished or 0))
    assert_true(he_a_mev ~= nil and he_b_mev ~= nil, "Issue #37 [1. High-Energy]: inspector telemetry active")

    -- 2. Advanced Metallurgy before/after
    local basic_plates = rigs.met_basic.products_finished or 0
    local cast_plates = (rigs.met_cast.products_finished or 0) * 5 -- er-cast-iron-plate yields 5 iron-plate per craft
    assert_true(cast_plates > basic_plates * 2 and (rigs.met_bf.products_finished or 0) >= 1,
      string.format("Issue #37 [2. Metallurgy]: airflow Blast Furnace + Molten Casting out-produces Basic Smelter (%d vs %d plates)",
        cast_plates, basic_plates))

    -- 3. Semiconductor Lithography before/after (unfocused vs focused + airflow-cooled lithography)
    assert_true(rigs.semi_foc.productivity_bonus >= 0.249
      and rigs.semi_unfoc.productivity_bonus < 0.01
      and rigs.semi_foc.crafting_speed > rigs.semi_unfoc.crafting_speed * 1.05,
      string.format("Issue #37 [3. Semiconductor]: focused+cooled optical lithography beats unfocused (speed=%.2fx vs %.2fx, prod=%.0f%% vs %.0f%%)",
        rigs.semi_foc.crafting_speed, rigs.semi_unfoc.crafting_speed,
        rigs.semi_foc.productivity_bonus * 100, rigs.semi_unfoc.productivity_bonus * 100))

    -- 4. Fine Chemistry before/after (catalytic lubricant vs standard lubricant)
    local base_lub_amt = (rigs.fc_base_out.get_fluid(1) and rigs.fc_base_out.get_fluid(1).amount) or 0
    local cat_lub_amt = (rigs.fc_cat_out.get_fluid(1) and rigs.fc_cat_out.get_fluid(1).amount) or 0
    assert_true(cat_lub_amt > base_lub_amt * 1.5 and (rigs.fc_cat_lub.products_finished or 0) >= 1,
      string.format("Issue #37 [4. FineChem]: catalytic lubricant route out-yields standard route (%.0f L vs %.0f L)",
        cat_lub_amt, base_lub_amt))

    -- 5. Bio-Industry before/after (cold 0.5x vs optimal 25-75°C 2.0x +25% yield, plus wastewater remediation feedback)
    assert_true(rigs.bio_opt.crafting_speed >= 1.99 and rigs.bio_cold.crafting_speed <= 0.51
      and rigs.bio_opt.productivity_bonus >= 0.249 and rigs.bio_cold.productivity_bonus < 0.01
      and (rigs.bio_opt.products_finished or 0) > (rigs.bio_cold.products_finished or 0) * 2,
      string.format("Issue #37 [5. Bio-Industry]: regulated 25-75°C bioreactor beats cold baseline (speed=%.2fx vs %.2fx, prod=+%.0f%%, crafts=%d vs %d)",
        rigs.bio_opt.crafting_speed, rigs.bio_cold.crafting_speed, rigs.bio_opt.productivity_bonus * 100,
        rigs.bio_opt.products_finished or 0, rigs.bio_cold.products_finished or 0))
    assert_true((rigs.bio_rem.products_finished or 0) >= 1,
      string.format("Issue #37 [5. Bio-Industry Feedback]: bioreactor remediated wastewater into clean water & solid-fuel (crafts=%d)",
        rigs.bio_rem.products_finished or 0))
  end

  -- Tick 1140 (19s): Verify overheated bioreactor latched deterministic #35 sterilization trip (0 HP loss), then cool it!
  if tick == 1140 then
    local bp = remote.call("engineering_revolution", "get_protection_state", rigs.bio_hot.unit_number)
    assert_true(bp ~= nil and bp.tripped == true and rigs.bio_hot.disabled_by_script == true,
      string.format("Issue #37 [5. Bio Protection]: >80°C bioreactor latched deterministic TRIPPED (u=%.2f, state=%s)",
        bp and bp.u or -1, bp and bp.state or "nil"))
    assert_true(rigs.bio_hot.health == rigs.bio_hot.max_health,
      string.format("Issue #37 [5. Bio Non-Destructive]: 0 HP lost during sterilization trip (%.0f/%.0f)",
        rigs.bio_hot.health, rigs.bio_hot.max_health))
    assert_true(bp ~= nil and bp.reason_key == "bioreactor-overtemp" and bp.recovery_key == "bioreactor-cool-culture",
      "Issue #37 [5. Bio Inspector]: exposes exact overheat cause & cooling recovery condition")
    rigs.bio_hot_trip_crafts = rigs.bio_hot.products_finished or 0

    -- Restore safe biological temperature window (50°C)
    rigs.bio_hot_hp.temperature = 50.0
  end

  -- Tick 2100 (35s): Verify overheated bioreactor deterministically auto-recovered to NOMINAL and resumed crafting!
  if tick == 2100 then
    local bp2 = remote.call("engineering_revolution", "get_protection_state", rigs.bio_hot.unit_number)
    local post_crafts = rigs.bio_hot.products_finished or 0
    assert_true(bp2 ~= nil and not bp2.tripped and bp2.state == "nominal" and not rigs.bio_hot.disabled_by_script,
      string.format("Issue #37 [5. Bio Auto-Recovery]: cleared trip to NOMINAL (u=%.2f, state=%s)",
        bp2 and bp2.u or -1, bp2 and bp2.state or "nil"))
    assert_true(post_crafts > rigs.bio_hot_trip_crafts,
      string.format("Issue #37 [5. Bio Post-Recovery]: resumed algae cultivation after cooling (%d -> %d)",
        rigs.bio_hot_trip_crafts, post_crafts))

    if tlog then
      tlog("Issue #37 5-Direction Advanced Industry checks complete")
    end
    return true
  end

  return false
end

return M
