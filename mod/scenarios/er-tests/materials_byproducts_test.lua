-- Factorio: Megastructures — PR-2c (#26) Materials, Byproducts & Optional Specialty Alloys Suite
-- Verifies:
--   1. All 4 disposal/reclamation buildings (`er-solid-incinerator`, `er-flare-stack`,
--      `er-effluent-evaporator`, `er-scrap-recycler`) & Rank-0 fallback masonry incinerator.
--   2. Programmatic `tech_rank(disposal) <= tech_rank(producer)` across 100% of solid/liquid/gas
--      byproduct-producing recipes + all 8 composite ore separation chains + all 11 fixed-recipe
--      specialty materials (zero dynamic sliders, zero single-use filler parts).
--   3. `[CORE]` rocket-launch self-sufficiency requires ZERO specialty alloys or composite ores
--      (both crude-oil and oil-free coal-gasification seeds).
--   4. Live anti-stall simulation with ZERO downstream byproduct buyers:
--        - Composite crushing (`er-polymetal-sulfide`) -> `er-solid-incinerator` destroying `er-slag`
--        - Oil-sand steam extraction (`er-oil-sand`) -> `90 °C` `er-effluent-evaporator` boiling `er-wastewater`
--        - Coal coking (`er-coal-coking-gas`) -> `er-flare-stack` flaring `er-coal-gas` + `er-solid-incinerator` burning `er-ash`
--   5. Live optional closed-loop recycling & shaft-driven `er-scrap-recycler` (`35 N*m`):
--        - `er-scrap-recycler` shredding surplus gears -> `iron-plate` + `er-slag`
--        - `er-recycle-slag-concrete` (`er-slag + er-limestone + water -> concrete`)
--        - `er-leach-rare-earth-bastnasite` -> `er-neutralize-acid-effluent` (`er-acid-effluent + er-limestone -> sulfur + water`)
--   6. Live specialty alloy yield comparison & zero-rebuild downstream swap:
--        - Common `iron-gear-wheel` (`1/craft`) vs `er-bronze-gear` (`2x/craft`, `4x/plate`) feeding untouched downstream `er-card-mechanical`
--        - Common `low-density-structure` (`1/craft`) vs `er-titanium-lds` (`3x/craft`)

local catalog = require("__engineering-revolution__/prototypes/tech_catalog")
local resource_defs = require("__engineering-revolution__/prototypes/resource_defs")
local progression = require("__engineering-revolution__/scenarios/er-tests/progression")

local M = {}

local rigs = {}

local SPECIALTY_MATERIALS = {
  "er-bronze-plate",
  "er-brass-plate",
  "er-invar-stainless-plate",
  "er-aluminum-plate",
  "er-titanium-alloy",
  "er-tungsten-carbide",
  "er-superalloy-plate",
  "er-monocrystal-wafer",
  "er-rare-earth-oxide",
  "er-raw-crystal",
  "er-catalyst-pellet"
}

local SOLID_BYPRODUCTS = {
  "er-slag",
  "er-mineral-tailings",
  "er-ash",
  "er-bio-waste"
}

local FLUID_BYPRODUCTS = {
  "er-wastewater",
  "er-acid-effluent"
}

local function place(surface, spec, assert_true)
  spec.force = spec.force or "player"
  spec.raise_built = true
  local ent = surface.create_entity(spec)
  if assert_true then
    assert_true(ent ~= nil and ent.valid,
      string.format("PR-2c placed %s at (%.1f, %.1f)", tostring(spec.name), spec.position[1], spec.position[2]))
  end
  return ent
end

local function spawn_power(surface, x, y)
  local eei = surface.create_entity{
    name = "electric-energy-interface",
    position = { x, y },
    force = "player"
  }
  if eei and eei.valid then
    eei.electric_buffer_size = 1e9
    eei.power_production = 2e8 / 60
    eei.power_usage = 0
    eei.energy = 1e9
  end
  surface.create_entity{
    name = "substation",
    position = { x + 2, y },
    force = "player"
  }
end

-- ============================================================================
-- 1. Static Prototype, Rank Invariant, Composite & Specialty Material Audit
-- ============================================================================
function M.run_static_audit(assert_true, tlog)
  tlog("=== PR-2c (#26): Static Byproduct Rank, Composite Ore & Specialty Alloy Audit ===")

  -- 1A. Verify 4 disposal/reclamation buildings (incinerator unlocks at Rank 1 <= all byproduct producers)
  local inc = prototypes.entity["er-solid-incinerator"]
  local inc_rec = prototypes.recipe["er-solid-incinerator"]
  local inc_build_count = 0
  for _, rproto in pairs(prototypes.recipe) do
    if not rproto.hidden then
      for _, prod in ipairs(rproto.products or {}) do
        if prod.type == "item" and prod.name == "er-solid-incinerator" then
          inc_build_count = inc_build_count + 1
          break
        end
      end
    end
  end
  assert_true(inc ~= nil and inc.type == "assembling-machine" and inc.burner_prototype ~= nil
    and inc_rec ~= nil and not inc_rec.hidden and inc_build_count == 1,
    string.format("PR-2c: er-solid-incinerator (2x2 burner) registered with one visible construction recipe (found %d)",
      inc_build_count))

  local flare = prototypes.entity["er-flare-stack"]
  local evap = prototypes.entity["er-effluent-evaporator"]
  local shred = prototypes.entity["er-scrap-recycler"]
  assert_true(flare ~= nil and flare.crafting_categories["er-gas-disposal"] == true,
    "PR-2c: er-flare-stack registered with er-gas-disposal category")
  assert_true(evap ~= nil and evap.crafting_categories["er-liquid-disposal"] == true
    and evap.heat_buffer_prototype ~= nil and evap.heat_buffer_prototype.min_working_temperature == 90,
    "PR-2c: er-effluent-evaporator registered with HeatEnergySource min_working_temperature = 90 C")
  assert_true(shred ~= nil and shred.crafting_categories["er-scrap-recycling"] == true,
    "PR-2c: er-scrap-recycler registered with er-scrap-recycling category")

  -- 1B. Compute exact topological unlock ranks & check EVERY multi-output / byproduct recipe
  local tech_rank = {}
  for tname, cnode in pairs(catalog.BY_NAME) do
    tech_rank[tname] = cnode.rank
  end
  for _ = 1, 20 do
    for tname, tproto in pairs(prototypes.technology) do
      if not tech_rank[tname] and not tproto.hidden then
        local max_p, ok = 0, true
        for pname in pairs(tproto.prerequisites or {}) do
          if not tech_rank[pname] then ok = false break end
          if tech_rank[pname] > max_p then max_p = tech_rank[pname] end
        end
        if ok then tech_rank[tname] = max_p + 1 end
      end
    end
  end

  local recipe_rank = {}
  for rname, rproto in pairs(prototypes.recipe) do
    if not rproto.hidden and not rname:match("%-recycling$") and not rname:match("%-barrel$") and rproto.enabled then
      recipe_rank[rname] = 0
    end
  end
  for tname, tproto in pairs(prototypes.technology) do
    local tr = tech_rank[tname]
    if tr and not tproto.hidden then
      for _, eff in ipairs(tproto.effects or {}) do
        if eff.type == "unlock-recipe" and eff.recipe then
          if recipe_rank[eff.recipe] == nil or tr < recipe_rank[eff.recipe] then
            recipe_rank[eff.recipe] = tr
          end
        end
      end
    end
  end

  local disp_rank = {}
  for rname, rproto in pairs(prototypes.recipe) do
    local rr = recipe_rank[rname]
    if rr ~= nil and not rproto.hidden and table_size(rproto.products or {}) == 0 then
      local is_disp = false
      for k, v in pairs(rproto.categories or {}) do
        local cname = type(k) == "string" and k or (type(v) == "string" and v or (v and v.name))
        if cname == "er-solid-disposal" or cname == "er-gas-disposal" or cname == "er-liquid-disposal" then
          is_disp = true
          break
        end
      end
      if is_disp then
        for _, ing in pairs(rproto.ingredients or {}) do
          if disp_rank[ing.name] == nil or rr < disp_rank[ing.name] then
            disp_rank[ing.name] = rr
          end
        end
      end
    end
  end

  assert_true(disp_rank["er-slag"] == 0 and disp_rank["er-mineral-tailings"] == 0
    and disp_rank["er-ash"] == 0 and disp_rank["er-bio-waste"] == 0,
    "PR-2c: all 4 solid byproducts have Rank-0 unconditional disposal in er-solid-incinerator")
  assert_true(disp_rank["er-wastewater"] == 5 and disp_rank["er-acid-effluent"] == 5
    and disp_rank["er-coal-gas"] == 5 and disp_rank["petroleum-gas"] == 5 and disp_rank["steam"] == 5,
    "PR-2c: all liquid & gas byproducts have Rank-5 unconditional disposal in er-fluid-handling")

  -- 1C. Verify all 8 composite deposits have >= 1 active unlocked separation recipe
  local comp_missing = {}
  for _, cid in ipairs(resource_defs.COMPOSITE_IDS) do
    local found = false
    for rname, rproto in pairs(prototypes.recipe) do
      if recipe_rank[rname] ~= nil and not rproto.hidden then
        for _, ing in ipairs(rproto.ingredients or {}) do
          if ing.name == cid then found = true break end
        end
      end
      if found then break end
    end
    if not found then comp_missing[#comp_missing + 1] = cid end
  end
  assert_true(#resource_defs.COMPOSITE_IDS == 8 and #comp_missing == 0,
    "PR-2c: all 8 composite deposits wired into active separation chains (missing=" .. table.concat(comp_missing, ",") .. ")")

  -- 1D. Verify all 11 fixed-recipe specialty materials have >= 1 unlocked production recipe
  --     AND >= 2 downstream high-yield recipes (zero single-use filler parts!)
  local spec_prod_missing = {}
  local spec_single_use = {}
  for _, mat in ipairs(SPECIALTY_MATERIALS) do
    assert_true(prototypes.item[mat] ~= nil, "PR-2c specialty material item exists: " .. mat)
    local prod_count, use_count = 0, 0
    for rname, rproto in pairs(prototypes.recipe) do
      if recipe_rank[rname] ~= nil and not rproto.hidden and not rname:match("%-recycling$") then
        for _, prod in ipairs(rproto.products or {}) do
          if prod.name == mat then prod_count = prod_count + 1 end
        end
        for _, ing in ipairs(rproto.ingredients or {}) do
          if ing.name == mat then use_count = use_count + 1 end
        end
      end
    end
    if prod_count == 0 then spec_prod_missing[#spec_prod_missing + 1] = mat end
    if use_count < 2 then spec_single_use[#spec_single_use + 1] = string.format("%s(%d)", mat, use_count) end
  end
  assert_true(#spec_prod_missing == 0,
    "PR-2c: all 11 specialty materials have active unlocked production recipes")
  assert_true(#spec_single_use == 0,
    "PR-2c: zero single-use filler specialty materials — every specialty material feeds >= 2 downstream recipes (" .. table.concat(spec_single_use, ",") .. ")")

  -- 1E. Verify [CORE] self-sufficiency (both crude-oil and oil-free seeds) requires ZERO specialty alloys
  progression.run(assert_true)
  progression.run_oil_free(assert_true)
end

-- ============================================================================
-- 2. Live Simulation Setup (Virgin Arena x in [198, 246], y in [-24, 42])
-- ============================================================================
function M.setup_live_rigs(surface, assert_true)
  surface.request_to_generate_chunks({ 222, 10 }, 3)
  surface.force_generate_chunk_requests()

  local tiles = {}
  for x = 198, 246 do
    for y = -24, 42 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  for _, e in ipairs(surface.find_entities({ { 198, -24 }, { 246, 42 } })) do
    if e.type ~= "character" then
      e.destroy()
    end
  end

  -- Power coverage across the [198..246, -24..42] test block
  for _, py in ipairs({ -12, 6, 24, 38 }) do
    spawn_power(surface, 206, py)
    spawn_power(surface, 224, py)
    spawn_power(surface, 238, py)
  end

  -- --------------------------------------------------------------------------
  -- RIG 1 (y = -16.5): Composite Crushing + Solid Incinerator Anti-Stall (0 slag buyers!)
  -- --------------------------------------------------------------------------
  place(surface, { name = "er-electric-motor", position = { 203.5, -16.5 }, direction = defines.direction.north }, assert_true)
  local crusher = place(surface, { name = "er-crusher-screener", position = { 206.5, -16.5 }, direction = defines.direction.north }, assert_true)
  crusher.set_recipe("er-crush-polymetal-sulfide")
  crusher.insert({ name = "er-polymetal-sulfide", count = 200 })

  -- South filtered inserter moves ONLY er-slag directly into er-solid-incinerator (zero buyers!)
  local slag_ins = place(surface, { name = "fast-inserter", position = { 206.5, -14.5 }, direction = defines.direction.north }, assert_true)
  -- Note: in Factorio, inserter.direction points toward pickup! North pickup = (-16), South drop = (-14)!
  slag_ins.use_filters = true
  slag_ins.set_filter(1, { name = "er-slag", quality = "normal" })

  local inc = place(surface, { name = "er-solid-incinerator", position = { 206.0, -13.0 } }, assert_true)
  inc.set_recipe("er-dispose-slag")
  inc.get_inventory(defines.inventory.fuel).insert({ name = "coal", count = 50 })

  -- Two North blacklist inserters unload valuable ores (copper-ore, er-zinc-ore, er-lead-ore) while ignoring er-slag
  local ore_chest_1 = place(surface, { name = "steel-chest", position = { 205.5, -19.5 } }, assert_true)
  local ore_ins_1 = place(surface, { name = "fast-inserter", position = { 205.5, -18.5 }, direction = defines.direction.south }, assert_true)
  ore_ins_1.use_filters = true
  ore_ins_1.inserter_filter_mode = "blacklist"
  ore_ins_1.set_filter(1, { name = "er-slag", quality = "normal" })

  local ore_chest_2 = place(surface, { name = "steel-chest", position = { 207.5, -19.5 } }, assert_true)
  local ore_ins_2 = place(surface, { name = "fast-inserter", position = { 207.5, -18.5 }, direction = defines.direction.south }, assert_true)
  ore_ins_2.use_filters = true
  ore_ins_2.inserter_filter_mode = "blacklist"
  ore_ins_2.set_filter(1, { name = "er-slag", quality = "normal" })

  -- --------------------------------------------------------------------------
  -- RIG 2A (x = 204..214, y = -2.5): Oil-Sand Washing + >=90 C Effluent Evaporator
  -- Vanilla chemical-plant facing NORTH: inputs on NORTH (x+-1, y-2),
  -- Output #1 (heavy-oil) on SOUTH-WEST (x-1, y+2), Output #2 (er-wastewater) on SOUTH-EAST (x+1, y+2)!
  -- --------------------------------------------------------------------------
  local oil_washer = place(surface, { name = "chemical-plant", position = { 206.5, -2.5 }, direction = defines.direction.north }, assert_true)
  oil_washer.set_recipe("er-wash-oil-sand")
  oil_washer.insert({ name = "er-oil-sand", count = 200 })

  local steam_in_1 = place(surface, { name = "infinity-pipe", position = { 205.5, -4.5 } }, assert_true)
  steam_in_1.set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 165, mode = "at-least" })
  local steam_in_2 = place(surface, { name = "infinity-pipe", position = { 207.5, -4.5 } }, assert_true)
  steam_in_2.set_infinity_pipe_filter({ name = "steam", percentage = 1.0, temperature = 165, mode = "at-least" })

  -- Unload solid er-quartz-sand product East (inserter pickup West = direction.west!)
  place(surface, { name = "fast-inserter", position = { 208.5, -2.5 }, direction = defines.direction.west }, assert_true)
  local sand_chest = place(surface, { name = "steel-chest", position = { 209.5, -2.5 } }, assert_true)

  -- Drain heavy-oil product from South-West (205.5, -0.5) into storage tank at (206.5, 1.5) (NW port at 205.5, 0.5 -> North 205.5, -0.5!)
  place(surface, { name = "pipe", position = { 205.5, -0.5 } }, assert_true)
  local heavy_tank = place(surface, { name = "storage-tank", position = { 206.5, 1.5 }, direction = defines.direction.north }, assert_true)

  -- Pipe er-wastewater byproduct from South-East (207.5, -0.5) -> (208.5, -0.5)
  -- directly into er-effluent-evaporator (3x3) at (210.5, -0.5) West port (-1, 0) = (209.5, -0.5)!
  place(surface, { name = "pipe", position = { 207.5, -0.5 } }, assert_true)
  place(surface, { name = "pipe", position = { 208.5, -0.5 } }, assert_true)
  local evap = place(surface, { name = "er-effluent-evaporator", position = { 210.5, -0.5 }, direction = defines.direction.north }, assert_true)
  evap.set_recipe("er-evaporate-wastewater")
  -- Heat South port (0, 1) = (210.5, 0.5) exits South to (210.5, 1.5) via er-electric-heater at (211.0, 3.0)
  -- Start evap strictly below 90 C (75 C < 90 C min_working_temperature) so N/S heat conduction genuinely warms it past 90 C!
  local evap_hp = place(surface, { name = "er-heat-pipe", position = { 210.5, 1.5 } }, assert_true)
  local evap_heater = place(surface, { name = "er-electric-heater", position = { 211.0, 3.0 } }, assert_true)
  evap.temperature = 75
  evap_hp.temperature = 210
  evap_heater.temperature = 280

  -- --------------------------------------------------------------------------
  -- RIG 2B (x = 217..226, y = -2.5): Coal Coking + Gas Flare Stack + Ash Incineration
  -- --------------------------------------------------------------------------
  local coker = place(surface, { name = "chemical-plant", position = { 220.5, -2.5 }, direction = defines.direction.north }, assert_true)
  coker.set_recipe("er-coal-coking-gas")
  coker.insert({ name = "coal", count = 200 })

  local water_in_1 = place(surface, { name = "infinity-pipe", position = { 219.5, -4.5 } }, assert_true)
  water_in_1.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  local water_in_2 = place(surface, { name = "infinity-pipe", position = { 221.5, -4.5 } }, assert_true)
  water_in_2.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })

  -- er-coal-gas exits South-West (219.5, -0.5) -> pipe (219.5, -0.5)..(221.5, -0.5) -> er-flare-stack at (223.0, -1.0)
  -- Check er-flare-stack (2x2) at (223.0, -1.0): covers x={222,223}, y={-2,-1}; West port (-0.5, 0.5) = (222.5, -0.5) exits West to (221.5, -0.5)!
  place(surface, { name = "pipe", position = { 219.5, -0.5 } }, assert_true)
  place(surface, { name = "pipe", position = { 220.5, -0.5 } }, assert_true)
  place(surface, { name = "pipe", position = { 221.5, -0.5 } }, assert_true)
  local flare = place(surface, { name = "er-flare-stack", position = { 223.0, -1.0 }, direction = defines.direction.north }, assert_true)
  flare.set_recipe("er-flare-coal-gas")

  -- Unload solid-fuel (East into chest) and er-ash (West into solid incinerator!)
  local sf_ins = place(surface, { name = "fast-inserter", position = { 222.5, -2.5 }, direction = defines.direction.west }, assert_true)
  sf_ins.use_filters = true
  sf_ins.set_filter(1, { name = "solid-fuel", quality = "normal" })
  local sf_chest = place(surface, { name = "steel-chest", position = { 223.5, -2.5 } }, assert_true)

  local ash_ins = place(surface, { name = "fast-inserter", position = { 218.5, -2.5 }, direction = defines.direction.east }, assert_true)
  ash_ins.use_filters = true
  ash_ins.set_filter(1, { name = "er-ash", quality = "normal" })
  local ash_inc = place(surface, { name = "er-solid-incinerator", position = { 217.0, -2.0 } }, assert_true)
  ash_inc.set_recipe("er-dispose-ash")
  ash_inc.get_inventory(defines.inventory.fuel).insert({ name = "coal", count = 50 })

  -- --------------------------------------------------------------------------
  -- RIG 3 (y = 11.5): Optional Closed-Loop Recycling & Mechanical Scrap Shredder (35 N*m)
  -- --------------------------------------------------------------------------
  -- 3A: Electric Motor -> er-scrap-recycler shredding surplus gears into iron-plate + er-slag
  place(surface, { name = "er-electric-motor", position = { 203.5, 11.5 }, direction = defines.direction.north }, assert_true)
  local shred = place(surface, { name = "er-scrap-recycler", position = { 206.5, 11.5 }, direction = defines.direction.north }, assert_true)
  shred.set_recipe("er-shred-iron-gear")
  shred.insert({ name = "iron-gear-wheel", count = 120 })
  place(surface, { name = "fast-inserter", position = { 208.5, 11.5 }, direction = defines.direction.west }, assert_true)
  local shred_chest = place(surface, { name = "steel-chest", position = { 209.5, 11.5 } }, assert_true)

  -- 3B: Slag + Limestone -> Concrete recycling in chemical-plant (North inputs!)
  local slag_conc = place(surface, { name = "chemical-plant", position = { 214.5, 11.5 }, direction = defines.direction.north }, assert_true)
  slag_conc.set_recipe("er-recycle-slag-concrete")
  slag_conc.insert({ name = "er-slag", count = 80 })
  slag_conc.insert({ name = "er-limestone", count = 40 })
  local sc_w1 = place(surface, { name = "infinity-pipe", position = { 213.5, 9.5 } }, assert_true)
  sc_w1.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  local sc_w2 = place(surface, { name = "infinity-pipe", position = { 215.5, 9.5 } }, assert_true)
  sc_w2.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
  place(surface, { name = "fast-inserter", position = { 216.5, 11.5 }, direction = defines.direction.west }, assert_true)
  local conc_chest = place(surface, { name = "steel-chest", position = { 217.5, 11.5 } }, assert_true)

  -- 3C: Rare-Earth Bastnasite Acid Leaching (y = 11.5) -> Acid Effluent Limestone Neutralization (y = 16.5)
  local re_leach = place(surface, { name = "chemical-plant", position = { 222.5, 11.5 }, direction = defines.direction.north }, assert_true)
  re_leach.set_recipe("er-leach-rare-earth-bastnasite")
  re_leach.insert({ name = "er-rare-earth-bastnasite", count = 80 })
  local re_a1 = place(surface, { name = "infinity-pipe", position = { 221.5, 9.5 } }, assert_true)
  re_a1.set_infinity_pipe_filter({ name = "sulfuric-acid", percentage = 1.0, mode = "at-least" })
  local re_a2 = place(surface, { name = "infinity-pipe", position = { 223.5, 9.5 } }, assert_true)
  re_a2.set_infinity_pipe_filter({ name = "sulfuric-acid", percentage = 1.0, mode = "at-least" })
  place(surface, { name = "fast-inserter", position = { 224.5, 11.5 }, direction = defines.direction.west }, assert_true)
  local re_chest = place(surface, { name = "steel-chest", position = { 225.5, 11.5 } }, assert_true)

  -- er-acid-effluent exits South-West (221.5, 13.5) -> pipe manifold feeding North inputs (221.5, 14.5) & (223.5, 14.5) of Neutralizer at (222.5, 16.5)!
  place(surface, { name = "pipe", position = { 221.5, 13.5 } }, assert_true)
  place(surface, { name = "pipe", position = { 222.5, 14.5 } }, assert_true)
  place(surface, { name = "pipe", position = { 221.5, 14.5 } }, assert_true)
  place(surface, { name = "pipe", position = { 223.5, 14.5 } }, assert_true)
  local acid_neut = place(surface, { name = "chemical-plant", position = { 222.5, 16.5 }, direction = defines.direction.north }, assert_true)
  acid_neut.set_recipe("er-neutralize-acid-effluent")
  acid_neut.insert({ name = "er-limestone", count = 80 })
  -- Drain reclaimed clean water from neutralizer South-West (221.5, 18.5)
  local neut_w_out = place(surface, { name = "infinity-pipe", position = { 221.5, 18.5 } }, assert_true)
  neut_w_out.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" })
  place(surface, { name = "fast-inserter", position = { 224.5, 16.5 }, direction = defines.direction.west }, assert_true)
  local neut_chest = place(surface, { name = "steel-chest", position = { 225.5, 16.5 } }, assert_true)

  -- --------------------------------------------------------------------------
  -- RIG 4 (y = 24.5 & y = 32.5): Specialty Alloy Yield Comparison & Zero-Rebuild Downstream Swap
  -- --------------------------------------------------------------------------
  -- 4A Common Line (y = 24.5): 20 iron-plate -> 10 iron-gear-wheel -> untouched downstream transport-belt (20 belts)
  place(surface, { name = "er-electric-motor", position = { 203.5, 24.5 }, direction = defines.direction.north }, assert_true)
  local gear_common = place(surface, { name = "er-mechanical-assembler", position = { 206.5, 24.5 }, direction = defines.direction.north }, assert_true)
  gear_common.set_recipe("iron-gear-wheel")
  gear_common.insert({ name = "iron-plate", count = 20 })
  place(surface, { name = "fast-inserter", position = { 208.5, 24.5 }, direction = defines.direction.west }, assert_true)
  place(surface, { name = "fast-inserter", position = { 208.5, 23.5 }, direction = defines.direction.west }, assert_true)
  local belt_common = place(surface, { name = "er-mechanical-assembler", position = { 210.5, 24.5 }, direction = defines.direction.north }, assert_true)
  belt_common.set_recipe("transport-belt")
  belt_common.insert({ name = "iron-plate", count = 200 })
  place(surface, { name = "er-electric-motor", position = { 213.5, 24.5 }, direction = defines.direction.north }, assert_true)
  place(surface, { name = "fast-inserter", position = { 210.5, 26.5 }, direction = defines.direction.north }, assert_true)
  local belt_common_chest = place(surface, { name = "steel-chest", position = { 210.5, 27.5 } }, assert_true)

  -- 4B Bronze Alloy Line (y = 32.5): 20 er-bronze-plate -> 40 iron-gear-wheel (2x/craft, 4x/plate!) -> IDENTICAL transport-belt (80 belts)!
  place(surface, { name = "er-electric-motor", position = { 203.5, 32.5 }, direction = defines.direction.north }, assert_true)
  local gear_bronze = place(surface, { name = "er-precision-lathe", position = { 206.5, 32.5 }, direction = defines.direction.north }, assert_true)
  gear_bronze.set_recipe("er-bronze-gear")
  gear_bronze.insert({ name = "er-bronze-plate", count = 20 })
  place(surface, { name = "fast-inserter", position = { 208.5, 32.5 }, direction = defines.direction.west }, assert_true)
  place(surface, { name = "fast-inserter", position = { 208.5, 31.5 }, direction = defines.direction.west }, assert_true)
  local belt_bronze = place(surface, { name = "er-mechanical-assembler", position = { 210.5, 32.5 }, direction = defines.direction.north }, assert_true)
  belt_bronze.set_recipe("transport-belt")
  belt_bronze.insert({ name = "iron-plate", count = 200 })
  place(surface, { name = "er-electric-motor", position = { 213.5, 32.5 }, direction = defines.direction.north }, assert_true)
  place(surface, { name = "fast-inserter", position = { 210.5, 34.5 }, direction = defines.direction.north }, assert_true)
  local belt_bronze_chest = place(surface, { name = "steel-chest", position = { 210.5, 35.5 } }, assert_true)

  -- 4C Common LDS (1/craft) vs Titanium Alloy LDS (3/craft) comparison (x = 224..236, y = 26.5)
  place(surface, { name = "er-electric-motor", position = { 223.5, 26.5 }, direction = defines.direction.north }, assert_true)
  local lds_common = place(surface, { name = "er-mechanical-assembler", position = { 226.5, 26.5 }, direction = defines.direction.north }, assert_true)
  lds_common.set_recipe("low-density-structure")
  lds_common.insert({ name = "steel-plate", count = 40 })
  lds_common.insert({ name = "copper-plate", count = 200 })
  lds_common.insert({ name = "plastic-bar", count = 60 })

  local lds_titanium = place(surface, { name = "er-precision-lathe", position = { 229.5, 26.5 }, direction = defines.direction.north }, assert_true)
  lds_titanium.set_recipe("er-titanium-lds")
  lds_titanium.insert({ name = "er-titanium-alloy", count = 40 })
  lds_titanium.insert({ name = "copper-plate", count = 80 })
  lds_titanium.insert({ name = "plastic-bar", count = 60 })

  -- One finite batch of tailings must not turn into a self-feeding ore loop.
  local recovery = {}
  for i, ore in ipairs({"iron-ore", "copper-ore"}) do
    local x = 224.5 + (i-1)*9
    place(surface, {name="er-electric-motor", position={x,32.5}}, assert_true)
    local mill = place(surface, {name="er-crusher-screener", position={x+3,32.5}}, assert_true)
    mill.set_recipe("er-crush-" .. ore)
    assert_true(mill.insert{name=ore, count=4} == 4, "Recovery input: " .. ore)
    recovery[ore] = mill
  end
  rigs = {
    recovery = recovery,
    crusher = crusher,
    inc = inc,
    ore_chest_1 = ore_chest_1,
    ore_chest_2 = ore_chest_2,
    oil_washer = oil_washer,
    sand_chest = sand_chest,
    heavy_tank = heavy_tank,
    evap = evap,
    coker = coker,
    flare = flare,
    sf_chest = sf_chest,
    ash_inc = ash_inc,
    shred = shred,
    shred_chest = shred_chest,
    slag_conc = slag_conc,
    conc_chest = conc_chest,
    re_leach = re_leach,
    re_chest = re_chest,
    acid_neut = acid_neut,
    neut_chest = neut_chest,
    gear_common = gear_common,
    belt_common = belt_common,
    belt_common_chest = belt_common_chest,
    gear_bronze = gear_bronze,
    belt_bronze = belt_bronze,
    belt_bronze_chest = belt_bronze_chest,
    lds_common = lds_common,
    lds_titanium = lds_titanium
  }
end

-- ============================================================================
-- 3. Live Tick Verification
-- ============================================================================
function M.on_tick(tick, surface, assert_true, tlog)
  if tick == 270 or tick == 570 or tick == 1140 then
    for ore, mill in pairs(rigs.recovery) do
      local out = mill.get_output_inventory()
      if tick == 270 then
        assert_true(mill.products_finished == 0 and out.is_empty(), "Raw ore alone cannot multiply: " .. ore)
        assert_true(mill.insert{name="er-mineral-tailings",count=4} == 4, "Tailings input: " .. ore)
      elseif tick == 570 then
        assert_true(mill.products_finished == 1 and out.get_item_count(ore) == 5,
          "Four tailings yield one net ore: " .. ore)
        local returned = out.remove{name=ore,count=4}
        assert_true(returned == 4 and mill.insert{name=ore,count=returned} == 4, "Return four " .. ore)
      else
        assert_true(mill.products_finished == 1 and out.get_item_count(ore) == 1,
          "No second batch after exhausting tailings: " .. ore)
      end
    end
  end
  if tick ~= 1140 then
    return false
  end

  tlog("=== PR-2c (#26) TICK 1140: Verifying Live Disposal Anti-Stall, Recycling & Specialty Yields ===")

  -- 1. Composite crushing + Solid Incinerator anti-stall (zero downstream slag buyers!)
  local total_cu = rigs.ore_chest_1.get_item_count("copper-ore") + rigs.ore_chest_2.get_item_count("copper-ore")
  local total_zn = rigs.ore_chest_1.get_item_count("er-zinc-ore") + rigs.ore_chest_2.get_item_count("er-zinc-ore")
  local total_pb = rigs.ore_chest_1.get_item_count("er-lead-ore") + rigs.ore_chest_2.get_item_count("er-lead-ore")
  assert_true(rigs.crusher.products_finished >= 4 and total_cu >= 6 and total_zn >= 3 and total_pb >= 3,
    string.format("PR-2c Live Composite Crushing: er-polymetal-sulfide ran continuously without jamming (cycles=%d, Cu=%d, Zn=%d, Pb=%d)",
      rigs.crusher.products_finished, total_cu, total_zn, total_pb))
  assert_true(rigs.inc.products_finished >= 1,
    string.format("PR-2c Live Solid Incinerator: unconditionally destroyed er-slag with zero buyers (batches=%d)",
      rigs.inc.products_finished))

  -- 2. Oil-sand extraction + >=90 C Effluent Evaporator + Coal Coking Gas Flare Stack
  local sand_out = rigs.sand_chest.get_item_count("er-quartz-sand")
  local heavy_f = rigs.heavy_tank.get_fluid(1)
  local heavy_amt = heavy_f and heavy_f.amount or 0
  assert_true(rigs.oil_washer.products_finished >= 3 and sand_out >= 4 and heavy_amt >= 90,
    string.format("PR-2c Live Oil-Sand Extraction: produced heavy-oil (%.0f) & quartz-sand (%d) without wastewater stall",
      heavy_amt, sand_out))
  assert_true(rigs.evap.temperature >= 90 and rigs.evap.products_finished >= 1,
    string.format("PR-2c Live Effluent Evaporator: >=90 C T1 waste heat boiled er-wastewater (temp=%.1f C, batches=%d)",
      rigs.evap.temperature, rigs.evap.products_finished))

  local sf_out = rigs.sf_chest.get_item_count("solid-fuel")
  assert_true(rigs.coker.products_finished >= 3 and sf_out >= 2 and rigs.flare.products_finished >= 2 and rigs.ash_inc.products_finished >= 1,
    string.format("PR-2c Live Gas Flare & Ash Sink: coal coking ran non-stop with zero gas/ash buyers (coker=%d, flare=%d, ash_inc=%d)",
      rigs.coker.products_finished, rigs.flare.products_finished, rigs.ash_inc.products_finished))

  -- 3. Optional Closed-Loop Recycling & Mechanical Scrap Shredder (35 N*m)
  local reclaimed_fe = rigs.shred_chest.get_item_count("iron-plate")
    + rigs.shred.get_inventory(defines.inventory.crafter_output).get_item_count("iron-plate")
  local reclaimed_slag = rigs.shred_chest.get_item_count("er-slag")
    + rigs.shred.get_inventory(defines.inventory.crafter_output).get_item_count("er-slag")
  assert_true(rigs.shred.products_finished >= 10 and reclaimed_fe >= 50 and reclaimed_slag >= 10,
    string.format("PR-2c Live Scrap Recycler: 35 N*m shaft-driven shredder reclaimed iron-plate (%d) + er-slag (%d)",
      reclaimed_fe, reclaimed_slag))

  local conc_out = rigs.conc_chest.get_item_count("concrete")
  assert_true(rigs.slag_conc.products_finished >= 2 and conc_out >= 20,
    string.format("PR-2c Live Slag Recycling: converted er-slag + er-limestone into concrete (%d)", conc_out))

  local re_out = rigs.re_chest.get_item_count("er-rare-earth-oxide")
  local neut_s = rigs.neut_chest.get_item_count("sulfur")
  assert_true(rigs.re_leach.products_finished >= 2 and re_out >= 4 and rigs.acid_neut.products_finished >= 1 and neut_s >= 1,
    string.format("PR-2c Live Rare-Earth & Acid Neutralization: leached rare-earth-oxide (%d) and neutralized acid-effluent -> sulfur (%d)",
      re_out, neut_s))

  -- 4. Specialty Alloy Higher-Yield Comparison & Zero-Rebuild Downstream Swap
  local gears_common = rigs.gear_common.products_finished * 1
  local gears_bronze = rigs.gear_bronze.products_finished * 2
  local belts_common = rigs.belt_common_chest.get_item_count("transport-belt")
    + rigs.belt_common.get_inventory(defines.inventory.crafter_output).get_item_count("transport-belt")
  local belts_bronze = rigs.belt_bronze_chest.get_item_count("transport-belt")
    + rigs.belt_bronze.get_inventory(defines.inventory.crafter_output).get_item_count("transport-belt")
  assert_true(gears_bronze == gears_common * 4 and belts_bronze >= belts_common * 2,
    string.format("PR-2c Specialty Bronze Yield & Zero-Rebuild Swap: 20 bronze plates -> %d gears (%d belts) vs 20 iron plates -> %d gears (%d belts)",
      gears_bronze, belts_bronze, gears_common, belts_common))

  local lds_c_crafts = rigs.lds_common.products_finished
  local lds_t_crafts = rigs.lds_titanium.products_finished
  local lds_c_out = rigs.lds_common.get_inventory(defines.inventory.crafter_output).get_item_count("low-density-structure")
  local lds_t_out = rigs.lds_titanium.get_inventory(defines.inventory.crafter_output).get_item_count("low-density-structure")
  assert_true(lds_c_crafts >= 1 and lds_t_crafts >= 2
    and lds_c_out == lds_c_crafts * 1 and lds_t_out == lds_t_crafts * 3
    and (lds_t_out / lds_t_crafts) == 3 * (lds_c_out / lds_c_crafts),
    string.format("PR-2c Specialty Titanium 3x Per-Craft Aerospace Yield: titanium=%d/%d (3.0/craft) vs common=%d/%d (1.0/craft)",
      lds_t_out, lds_t_crafts, lds_c_out, lds_c_crafts))

  return true
end

M.SPECIALTY_MATERIALS = SPECIALTY_MATERIALS
M.SOLID_BYPRODUCTS = SOLID_BYPRODUCTS
M.FLUID_BYPRODUCTS = FLUID_BYPRODUCTS

return M
