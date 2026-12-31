-- Engineering Revolution / Factorio: Megastructures — 5-Tier Native HeatBuffer Thermal Simulation
-- Confirmed Design Contract (Issue #22 / master_design_spec.md §1.2B/C & §5.2):
--   - 100% native C++ HeatBuffer conduction & storage (NO Lua ambient cooling simulation!).
--   - 5 Canonical Temperature Tiers: 90 °C (T1) / 165 °C (T2) / 350 °C (T3) / 750 °C (T4) / 1100 °C (T5).
--   - Handles:
--     1. er-firebox (2x2, 450 °C, 1.5 MW) & er-combustion-chamber (3x3, 850 °C, 4.5 MW) energy-conserving airflow boost
--     2. stone-furnace / steel-furnace airflow boost (speed & fuel consumption proportional)
--     3. er-basic-smelter (min 350 °C) & er-central-smelter (350 °C base / 750 °C T4 steel & alloys gate)
--     4. er-underground-heat-pipe (1x1 paired cardinal span <= 4 intervening tiles, exact 8% transfer loss)
--     5. er-geothermal-well (3x3 on finite er-geothermal-vent -> 380 °C T3 output up to 3.0 MW, depletes vent per MJ)
--     6. er-cooling-fin passive & airflow-boosted heat dissipation (> 60 °C)
--     7. er-waste-heat-recoverer recovery (<= 35% of adjacent working furnace power, capped strictly at 350 °C)
--     8. Peer APIs: thermal.add_heat_joules(entity, joules, max_temp_cap) & thermal.get_temp_tier(temp_c)

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")
local fmods = require("scripts.util.facility_modules")
local protection = require("scripts.util.protection")

local M = {}

local bus = nil

local ACCUM_BASE_SPECIFIC_HEAT = 5.0e6   -- 5.0 MJ / °C native HeatBuffer base capacity

-- Firebox (T3 starter burner core)
local FIREBOX_BASE_W = 1.5e6             -- 1.5 MW base thermal output
local FIREBOX_SPECIFIC_HEAT = 200000.0   -- 200 kJ / °C
local FIREBOX_MAX_TEMP = 450.0
local FIREBOX_BOOST_CEIL = 445.0

-- Forced-Draft Combustion Chamber (T4 industrial burner core)
local CHAMBER_BASE_W = 4.5e6             -- 4.5 MW base thermal output
local CHAMBER_SPECIFIC_HEAT = 250000.0   -- 250 kJ / °C
local CHAMBER_MAX_TEMP = 850.0
local CHAMBER_BOOST_CEIL = 845.0

-- Industrial Fission Reactor (#36, 5x5 nuclear reactor, 40 MW base + 100% neighbor bonus, 1000 °C max)
local FISSION_BASE_W = 40.0e6            -- 40 MW base thermal output per reactor
local FISSION_SPECIFIC_HEAT = 10.0e6     -- 10 MJ / °C native HeatBuffer thermal mass
local FISSION_MAX_TEMP = 1000.0
local FISSION_OVERTEMP_C = 940.0         -- >= 940 °C with fuel accumulates #35 SCRAM stress
local FISSION_RECOVER_C = 910.0          -- <= 910 °C clears SCRAM deterministically

-- Underground Insulated Heat Pipe (span <= 4 intervening tiles, 8% transfer loss)
local UG_PIPE_SPECIFIC_HEAT = 500000.0   -- 500 kJ / °C
local UG_PIPE_MAX_GAP_TILES = 4          -- up to 4 obstacle tiles between mouths (center-to-center dist 1..5)
local UG_PIPE_MAX_TRANSFER_W = 18.0e6    -- 18 MW max underground thermal transfer
local UG_PIPE_EFFICIENCY = energy.UNDERGROUND_HEAT_PIPE_EFFICIENCY -- 0.92 (8% transfer loss)

-- Geothermal Heat Well (380 °C T3 geothermal output on finite er-geothermal-vent)
local GEO_WELL_SPECIFIC_HEAT = 250000.0  -- 250 kJ / °C
local GEO_WELL_MAX_TEMP = 380.0
local GEO_WELL_MAX_POWER_W = 3.0e6       -- 3.0 MW rated geothermal draw
local GEO_JOULES_PER_VENT_UNIT = 2.0e6   -- 2.0 MJ extracted per unit of er-geothermal-vent amount

-- Cooling Fin
local FIN_SPECIFIC_HEAT = 50000.0        -- 50 kJ / °C
local FIN_BASE_DISSIPATION_W = 400000.0  -- 0.4 MW passive rejection
local FIN_MIN_TEMP = 60.0

-- Waste Heat Recoverer (<= 35% recovery, capped strictly at 350 °C)
local RECOVERER_MAX_TEMP = energy.WASTE_HEAT_MAX_TEMP_C -- 350.0 °C
local RECOVERER_SCAN_RADIUS = 2

-- Native heat conduction can settle a few ULPs above the working threshold.
-- Both smelters hold less than 0.4 mJ across this entire rounding interval.
local HEAT_ROUNDOFF_C = 1e-9

local RECOVERABLE_FURNACE_BASE_W = {
  ["er-basic-smelter"]    =  350000.0,
  ["er-central-smelter"]  =  450000.0,
  ["stone-furnace"]       =   90000.0,
  ["steel-furnace"]       =   90000.0,
  ["er-blast-furnace"]    = 1200000.0,
  ["er-induction-heater"] =  400000.0
}

-- Smelter recipes & inputs requiring T4 (>= 750 °C)
local HIGH_TEMP_750_RECIPES = {
  ["steel-plate"] = true,
  ["er-induct-steel"] = true,
  ["er-invar-stainless-plate"] = true
}

local HIGH_TEMP_750_INPUT_ITEMS = {
  ["iron-plate"] = true
}

-- ============================================================================
-- Helpers
-- ============================================================================

local function get_thermal()
  local thermal = bus.storage.get().thermal
  if type(thermal.fireboxes) ~= "table" then thermal.fireboxes = {} end
  if type(thermal.chambers) ~= "table" then thermal.chambers = {} end
  if type(thermal.fission_reactors) ~= "table" then thermal.fission_reactors = {} end
  if type(thermal.ug_pipes) ~= "table" then thermal.ug_pipes = {} end
  if type(thermal.ug_pairs) ~= "table" then thermal.ug_pairs = {} end
  if type(thermal.smelters) ~= "table" then thermal.smelters = {} end
  if type(thermal.accumulators) ~= "table" then thermal.accumulators = {} end
  if type(thermal.recoverers) ~= "table" then thermal.recoverers = {} end
  if type(thermal.geo_wells) ~= "table" then thermal.geo_wells = {} end
  if type(thermal.stone_furnaces) ~= "table" then thermal.stone_furnaces = {} end
  if thermal.ug_dirty == nil then thermal.ug_dirty = true end
  return thermal
end

local function get_entity_airflow(entity)
  local pneu = bus.modules.pneumatic
  if pneu and pneu.get_entity_airflow then
    return pneu.get_entity_airflow(entity)
  end
  return 0, nil
end

-- Determine whether a furnace (er-basic-smelter / er-central-smelter) is currently attempting a T4 (750 °C) recipe
local function smelter_requires_750(ent)
  local rec = ent.get_recipe and ent.get_recipe() or nil
  if rec and HIGH_TEMP_750_RECIPES[rec.name] then
    return true
  end
  local input = ent.get_inventory(defines.inventory.crafter_input)
  if input and not input.is_empty() then
    for slot = 1, #input do
      local st = input[slot]
      if st and st.valid_for_read then
        return HIGH_TEMP_750_INPUT_ITEMS[st.name] == true
      end
    end
  end
  return false
end

-- Strictly energy-conserving fuel deduction from a burner entity (returns actual Joules burned)
local function burn_extra_fuel_joules(entity, target_j)
  if target_j <= 0 then return 0 end
  local burner = entity.burner
  if not burner then return 0 end

  local burned_j = 0

  -- 1. First consume from currently burning fuel progress
  if burner.currently_burning ~= nil and (burner.remaining_burning_fuel or 0) > 0 then
    local rem = burner.remaining_burning_fuel
    local take = math.min(target_j - burned_j, rem)
    burner.remaining_burning_fuel = rem - take
    burned_j = burned_j + take
  end

  -- 2. Pull additional fuel items from fuel inventory if still needed
  if burned_j < target_j - 1.0 then
    local fuel_inv = burner.inventory or entity.get_inventory(defines.inventory.fuel)
    if fuel_inv and not fuel_inv.is_empty() then
      local safety = 0
      while burned_j < target_j - 1.0 and safety < 32 do
        safety = safety + 1
        local found_name = nil
        local found_val = 0
        for slot = 1, #fuel_inv do
          local stack = fuel_inv[slot]
          if stack and stack.valid_for_read then
            local fv = stack.prototype and stack.prototype.fuel_value or 0
            if fv > 0 then
              found_name = stack.name
              found_val = fv
              break
            end
          end
        end

        if not found_name then
          break
        end

        local removed = fuel_inv.remove({ name = found_name, count = 1 })
        if removed <= 0 then
          break
        end

        local need = target_j - burned_j
        if found_val <= need then
          burned_j = burned_j + found_val
        else
          burned_j = burned_j + need
          local leftover = found_val - need
          if burner.currently_burning == nil then
            burner.currently_burning = found_name
          end
          burner.remaining_burning_fuel = (burner.remaining_burning_fuel or 0) + leftover
        end
      end
    end
  end

  return burned_j
end

-- Rebuild coaxial cardinal pairings for er-underground-heat-pipe (span <= 4 intervening tiles)
local function rebuild_ug_heat_pairs(thermal)
  local grid = bus.grid
  local by_tile = {}
  local units = {}

  for unit, rec in pairs(thermal.ug_pipes) do
    local ent = rec.entity
    if ent and ent.valid then
      rec.partner_unit = nil
      rec.span_tiles = nil
      local sidx = ent.surface_index
      local smap = by_tile[sidx]
      if not smap then
        smap = {}
        by_tile[sidx] = smap
      end
      local tx, ty = grid.pos_to_tile(ent.position)
      rec.tx, rec.ty = tx, ty
      rec.dir = grid.snap_cardinal(ent.direction)
      smap[grid.tile_key(tx, ty)] = unit
      units[#units + 1] = unit
    else
      thermal.ug_pipes[unit] = nil
    end
  end

  table.sort(units)
  local pairs_list = {}
  local max_steps = UG_PIPE_MAX_GAP_TILES + 1 -- dist 1..5 => 0..4 intervening gap tiles

  for i = 1, #units do
    local u = units[i]
    local rec = thermal.ug_pipes[u]
    if rec and not rec.partner_unit then
      local sidx = rec.entity.surface_index
      local smap = by_tile[sidx]
      -- Surface heat connection faces rec.dir; insulated underground drop runs opposite(rec.dir)
      local ug_dir = grid.opposite(rec.dir)
      local tx, ty = rec.tx, rec.ty
      for step = 1, max_steps do
        tx, ty = grid.step_tile(tx, ty, ug_dir, 1)
        local hit_u = smap and smap[grid.tile_key(tx, ty)] or nil
        if hit_u and hit_u ~= u then
          local other = thermal.ug_pipes[hit_u]
          if other and not other.partner_unit then
            if other.dir == ug_dir and step >= 2 then
              rec.partner_unit = hit_u
              other.partner_unit = u
              rec.span_tiles = step - 1
              other.span_tiles = step - 1
              pairs_list[#pairs_list + 1] = { a = u, b = hit_u, span = step - 1 }
              break
            else
              -- Adjacent zero-gap mouth (step == 1) or same-direction entrance blocks underground span
              break
            end
          else
            break
          end
        end
      end
    end
  end

  thermal.ug_pairs = pairs_list
  thermal.ug_dirty = false
end

local function find_geothermal_vent(well_ent)
  local grid = bus.grid
  local x1, y1, x2, y2 = grid.entity_tile_bounds(well_ent)
  local vents = well_ent.surface.find_entities_filtered({
    name = "er-geothermal-vent",
    area = { { x1, y1 }, { x2 + 1, y2 + 1 } }
  })
  for i = 1, #vents do
    local v = vents[i]
    if v and v.valid and (v.amount or 0) > 0 then
      return v
    end
  end
  return nil
end

-- ============================================================================
-- Cross-System Peer APIs (master_design_spec.md §6.3)
-- ============================================================================

function M.get_temp_tier(temp_c)
  return energy.get_temp_tier(temp_c)
end

function M.add_heat_joules(entity, joules, max_temp_override)
  if not (entity and entity.valid) or (joules or 0) <= 0 then
    return 0
  end
  local proto = entity.prototype
  local hb = proto and proto.heat_buffer_prototype
  local specific_heat = (hb and hb.specific_heat) or 200000.0
  local max_temp = (hb and hb.max_temperature) or energy.HEAT_MAX_TEMP
  if max_temp_override and max_temp_override < max_temp then
    max_temp = max_temp_override
  end

  local cur_temp = entity.temperature or 15.0
  if cur_temp >= max_temp then
    return 0
  end

  local headroom_j = (max_temp - cur_temp) * specific_heat
  local actual_j = math.min(joules, headroom_j)
  if actual_j > 0 then
    entity.temperature = cur_temp + (actual_j / specific_heat)
  end
  return actual_j
end

-- ============================================================================
-- Simulation Step (runs every 30 ticks = 0.5s)
-- ============================================================================

local function step_forced_draft_reactor(ent, rec, base_w, coeff, specific_heat, max_temp, boost_ceil, dt_sec, milestones, derate_mult)
  local air = get_entity_airflow(ent)
  rec.last_airflow = air
  rec.last_boost_w = 0
  local mult = (derate_mult ~= nil) and derate_mult or 1.0

  if mult > 0 and air > 0 and (ent.temperature or 15) < boost_ceil then
    local headroom_j = math.max(0, (max_temp - (ent.temperature or 15)) * specific_heat)
    local extra_j = base_w * (coeff * air * mult) * dt_sec
    local target_j = math.min(extra_j, headroom_j)
    local burned_j = burn_extra_fuel_joules(ent, target_j)
    if burned_j > 0 then
      local delta_t = burned_j / specific_heat
      ent.temperature = math.min(max_temp, (ent.temperature or 15) + delta_t)
      rec.last_boost_w = burned_j / dt_sec
      -- Both fireboxes and chambers qualify only when draft actually adds heat.
      if milestones and milestones.trigger then milestones.trigger(ent.force, "first_blower_furnace") end
      if bus.modules.defense then bus.modules.defense.on_extra_fuel(ent, burned_j) end
    end
  end

  if milestones and milestones.trigger and (ent.temperature or 15) >= 170 then
    milestones.trigger(ent.force, "first_heat_network")
  end
end

function M.update(tick, dt_ticks)
  local er = bus.storage.get()
  local thermal = get_thermal()
  local grid = bus.grid
  local milestones = bus.modules.milestones

  if thermal.ug_dirty then
    rebuild_ug_heat_pairs(thermal)
  end

  local elapsed_ticks
  if thermal.last_sim_tick ~= nil then
    elapsed_ticks = math.max(0, tick - thermal.last_sim_tick)
  else
    elapsed_ticks = math.max(0, dt_ticks or 30)
  end
  thermal.last_sim_tick = tick
  local dt_sec = elapsed_ticks / 60.0

  -- 1. Stone / Steel Furnace Airflow Boost (speed +0.6*A, consumption +0.6*A) — idempotent
  for unit, rec in pairs(thermal.stone_furnaces) do
    local ent = rec.entity
    if ent and ent.valid then
      local air = get_entity_airflow(ent)
      rec.last_airflow = air
      if air > 0 then
        local bonus = 0.6 * air
        ent.local_effect = { speed = bonus, consumption = bonus }
        if milestones and milestones.trigger and ent.status == defines.entity_status.working then
          milestones.trigger(ent.force, "first_blower_furnace")
        end
      else
        if rec.had_airflow then
          ent.local_effect = nil
        end
      end
      rec.had_airflow = (air > 0)
    else
      thermal.stone_furnaces[unit] = nil
    end
  end

  -- 2. Smelter T4 (750 °C) High-Temperature Recipe Gate (idempotent even on dt_sec == 0 force_sync!)
  for unit, rec in pairs(thermal.smelters) do
    local ent = rec.entity
    if ent and ent.valid then
      local need_750 = smelter_requires_750(ent)
      local temp = ent.temperature or 15.0
      -- A dry network at 350.0000000000001 C otherwise reports "working"
      -- indefinitely and gains microscopic crafting progress. At exactly 350
      -- the next heat exchange can put the residue back. Round down once,
      -- leaving the native stop, heat supply and automatic restart in control.
      if dt_sec > 0 and temp > energy.TEMP_TIER_3 and temp < energy.TEMP_TIER_3 + HEAT_ROUNDOFF_C
        and ent.status == defines.entity_status.working then
        ent.temperature = energy.TEMP_TIER_3 - HEAT_ROUNDOFF_C
      end
      if need_750 and temp < energy.TEMP_TIER_4 then
        ent.disabled_by_script = true
        rec.gated_750 = true
      elseif rec.gated_750 then
        ent.disabled_by_script = false
        rec.gated_750 = false
      end
    else
      thermal.smelters[unit] = nil
    end
  end

  if dt_sec <= 0 then
    -- Same-tick force_sync: do not double-burn fuel, double-cool, or double-transfer
    return
  end

  -- 3A. Firebox (2x2, 450 °C, 1.5 MW) Strictly Energy-Conserving Airflow Boost
  for unit, rec in pairs(thermal.fireboxes) do
    local ent = rec.entity
    if ent and ent.valid then
      step_forced_draft_reactor(
        ent, rec, FIREBOX_BASE_W, 0.6, FIREBOX_SPECIFIC_HEAT, FIREBOX_MAX_TEMP, FIREBOX_BOOST_CEIL, dt_sec, milestones
      )
    else
      thermal.fireboxes[unit] = nil
    end
  end

  -- 3B. Forced-Draft Combustion Chamber (3x3, 850 °C, 4.5 MW) Strictly Energy-Conserving Airflow Boost
  --     + Issue #35 Deterministic Over-Temperature / Dead-Headed Heat Export Protection Envelope
  for unit, rec in pairs(thermal.chambers) do
    local ent = rec.entity
    if ent and ent.valid then
      local temp = ent.temperature or 15.0
      local air = get_entity_airflow(ent)
      rec.last_airflow = air
      local burner = ent.burner
      local has_fuel = burner and ((burner.remaining_burning_fuel or 0) > 0 or (burner.inventory and not burner.inventory.is_empty()))

      local deficit = -1.0
      if temp >= 835.0 and air >= 0.35 and has_fuel then
        deficit = math.min(1.0, math.max(0.60, (temp - 833.0) / 10.0))
      elseif temp > 815.0 and air >= 0.35 then
        -- Hysteresis band while still hot (> 815 °C) under active forced draft
        deficit = -0.20
      end

      local _, derate_mult, pstate = protection.step_unit(ent, {
        deficit = deficit,
        k_up = 1.0 / 15.0,     -- 15 s sustained dead-headed over-firing to protective trip
        k_down = 0.75 / 10.0,  -- ~10 s deterministic recovery once heat export draws core <= 815 °C
        dt_sec = dt_sec,
        reason_key = "chamber-overtemp",
        recovery_key = "chamber-export-heat",
        reason_arg = string.format("%.0f °C", temp),
        manage_disable = true
      })

      if pstate and pstate.tripped then
        rec.last_boost_w = 0
        -- Safety relief damper prevents runaway above 836 °C while dead-headed under forced draft,
        -- and vents down to 790 °C once forced draft is reduced or heat export draws heat away.
        local relief_floor = (air >= 0.35) and 836.0 or 790.0
        if temp > relief_floor then
          local relief_w = 450000.0 * (1.0 + 3.0 * math.min(1.0, air))
          local cool_dt = (relief_w * dt_sec) / CHAMBER_SPECIFIC_HEAT
          ent.temperature = math.max(relief_floor, temp - cool_dt)
        end
      else
        step_forced_draft_reactor(
          ent, rec, CHAMBER_BASE_W, 0.8, CHAMBER_SPECIFIC_HEAT, CHAMBER_MAX_TEMP, CHAMBER_BOOST_CEIL, dt_sec, milestones, derate_mult
        )
      end
    else
      thermal.chambers[unit] = nil
    end
  end

  -- 3C. Industrial Fission Reactor (#36, 5x5, 40 MW base + neighbor bonus, 1000 °C max)
  --     Deterministic #35 Non-Destructive SCRAM Protection when heat export stalls (>= 940 °C)
  for unit, rec in pairs(thermal.fission_reactors) do
    local ent = rec.entity
    if ent and ent.valid then
      local temp = ent.temperature or 15.0
      local burner = ent.burner
      local has_fuel = burner and ((burner.remaining_burning_fuel or 0) > 0 or (burner.inventory and not burner.inventory.is_empty()))
      local ok_nb, nb = pcall(function() return ent.neighbour_bonus end)
      local nb_bonus = (ok_nb and type(nb) == "number") and nb or 0.0
      rec.neighbour_bonus = nb_bonus
      rec.rated_w = FISSION_BASE_W * (1.0 + nb_bonus)

      local prev_p = protection.get_state(unit)
      local deficit = -1.0
      if temp >= FISSION_OVERTEMP_C and (has_fuel or (prev_p and prev_p.tripped)) then
        deficit = math.min(1.0, math.max(0.65, (temp - (FISSION_OVERTEMP_C - 5.0)) / 25.0))
      elseif temp > FISSION_RECOVER_C and (has_fuel or (prev_p and prev_p.tripped)) then
        deficit = (prev_p and prev_p.tripped) and 0.0 or -0.20
      end

      local _, _, pstate = protection.step_unit(ent, {
        deficit = deficit,
        k_up = 1.0 / 15.0,     -- 15 s sustained uncooled over-temp to deterministic SCRAM pause
        k_down = 0.75 / 12.0,  -- ~12 s deterministic recovery once heat export cools core <= 910 °C
        dt_sec = dt_sec,
        reason_key = "fission-overtemp",
        recovery_key = "fission-export-heat",
        reason_arg = string.format("%.0f °C", temp),
        manage_disable = true
      })

      if pstate and pstate.tripped and temp > (FISSION_OVERTEMP_C + 5.0) then
        -- Non-destructive SCRAM emergency condenser cools core safely down to <= 945 °C (never explodes)
        local cool_dt = (180.0e6 * dt_sec) / FISSION_SPECIFIC_HEAT
        ent.temperature = math.max(FISSION_OVERTEMP_C + 5.0, temp - cool_dt)
      end
      rec.active_w = (has_fuel and not (pstate and pstate.tripped) and ent.status == defines.entity_status.working) and rec.rated_w or 0.0
    else
      thermal.fission_reactors[unit] = nil
    end
  end

  -- 4. Underground Insulated Heat Pipes (paired cardinal span <= 4, exact 8% transfer loss)
  for _, rec in pairs(thermal.ug_pipes) do
    rec.last_transfer_w = 0
    rec.last_loss_w = 0
  end
  local max_ug_j = UG_PIPE_MAX_TRANSFER_W * dt_sec
  local eq_denom = (1.0 / UG_PIPE_SPECIFIC_HEAT) + (UG_PIPE_EFFICIENCY / UG_PIPE_SPECIFIC_HEAT)

  for i = 1, #thermal.ug_pairs do
    local pair = thermal.ug_pairs[i]
    local ra = thermal.ug_pipes[pair.a]
    local rb = thermal.ug_pipes[pair.b]
    local ea = ra and ra.entity
    local eb = rb and rb.entity
    if ea and ea.valid and eb and eb.valid then
      local ta = ea.temperature or 15.0
      local tb = eb.temperature or 15.0
      if math.abs(ta - tb) > 0.5 then
        local hot_ent, cold_ent, hot_rec, cold_rec, th, tc
        if ta > tb then
          hot_ent, cold_ent, hot_rec, cold_rec, th, tc = ea, eb, ra, rb, ta, tb
        else
          hot_ent, cold_ent, hot_rec, cold_rec, th, tc = eb, ea, rb, ra, tb, ta
        end
        local eq_j = (th - tc) / eq_denom
        local sent_j = math.min(eq_j, max_ug_j)
        if sent_j > 0 then
          local recv_j = sent_j * UG_PIPE_EFFICIENCY
          local loss_j = sent_j - recv_j
          hot_ent.temperature = math.max(15.0, th - (sent_j / UG_PIPE_SPECIFIC_HEAT))
          cold_ent.temperature = math.min(energy.HEAT_MAX_TEMP, tc + (recv_j / UG_PIPE_SPECIFIC_HEAT))
          local xfer_w = recv_j / dt_sec
          local loss_w = loss_j / dt_sec
          hot_rec.last_transfer_w = xfer_w
          cold_rec.last_transfer_w = xfer_w
          hot_rec.last_loss_w = loss_w
          cold_rec.last_loss_w = loss_w
        end
      end
    else
      thermal.ug_dirty = true
    end
  end

  -- 5. Geothermal Heat Wells (380 °C T3 output up to 3.0 MW while underlying finite er-geothermal-vent > 0)
  for unit, rec in pairs(thermal.geo_wells) do
    local ent = rec.entity
    if ent and ent.valid then
      local vent = rec.vent
      if not (vent and vent.valid and (vent.amount or 0) > 0) then
        vent = find_geothermal_vent(ent)
        rec.vent = vent
      end
      rec.last_output_w = 0
      if vent and not ent.disabled_by_control_behavior then
        local cur_t = ent.temperature or 15.0
        if cur_t < GEO_WELL_MAX_TEMP then
          local headroom_j = (GEO_WELL_MAX_TEMP - cur_t) * GEO_WELL_SPECIFIC_HEAT
          local max_from_vent_j = ((vent.amount or 0) * GEO_JOULES_PER_VENT_UNIT) - (rec.extracted_j_accum or 0)
          local supply_j = math.min(headroom_j, GEO_WELL_MAX_POWER_W * dt_sec, math.max(0, max_from_vent_j))
          if supply_j > 0 then
            ent.temperature = math.min(GEO_WELL_MAX_TEMP, cur_t + (supply_j / GEO_WELL_SPECIFIC_HEAT))
            rec.last_output_w = supply_j / dt_sec
            local accum = (rec.extracted_j_accum or 0) + supply_j
            local units_used = math.floor(accum / GEO_JOULES_PER_VENT_UNIT)
            if units_used > 0 then
              accum = accum - (units_used * GEO_JOULES_PER_VENT_UNIT)
              local rem_amt = (vent.amount or 0) - units_used
              if rem_amt <= 0 then
                vent.deplete()
                rec.vent = nil
                accum = 0
              else
                vent.amount = rem_amt
              end
            end
            rec.extracted_j_accum = accum
          end
        end
      end
    else
      thermal.geo_wells[unit] = nil
    end
  end

  -- 6. Cooling Fin Dissipation (0.4 MW * (1 + 2.5 * A) when temp > 60 °C)
  local fins = er.pneumatic and er.pneumatic.fins
  if fins then
    for unit, rec in pairs(fins) do
      local ent = rec.entity
      if ent and ent.valid then
        local temp = ent.temperature or 15
        if temp > FIN_MIN_TEMP then
          local air = get_entity_airflow(ent)
          local diss_w = FIN_BASE_DISSIPATION_W * (1.0 + 2.5 * air)
          local delta_t = (diss_w * dt_sec) / FIN_SPECIFIC_HEAT
          local new_temp = math.max(FIN_MIN_TEMP, temp - delta_t)
          ent.temperature = new_temp
          rec.last_dissipation_w = ((temp - new_temp) * FIN_SPECIFIC_HEAT) / dt_sec
        else
          rec.last_dissipation_w = 0
        end
      else
        fins[unit] = nil
      end
    end
  end

  -- 7. Waste Heat Recoverer (<= 35% of ACTUAL energy consumed by adjacent furnaces during interval, capped <= 350 °C)
  if type(thermal.furnace_work) ~= "table" then
    thermal.furnace_work = {}
  end
  local furnace_work = thermal.furnace_work
  local claimed_furnaces = {}
  local seen_furnaces = {}
  local rec_units = {}
  for unit in pairs(thermal.recoverers) do
    rec_units[#rec_units + 1] = unit
  end
  table.sort(rec_units)

  for i = 1, #rec_units do
    local unit = rec_units[i]
    local rec = thermal.recoverers[unit]
    local ent = rec and rec.entity
    if ent and ent.valid then
      local x1, y1, x2, y2 = grid.entity_tile_bounds(ent)
      local nearby = grid.get_units_in_rect(
        ent.surface_index,
        x1 - RECOVERER_SCAN_RADIUS,
        y1 - RECOVERER_SCAN_RADIUS,
        x2 + RECOVERER_SCAN_RADIUS,
        y2 + RECOVERER_SCAN_RADIUS
      )

      local total_recovered_j = 0
      local active_sources = 0

      for j = 1, #nearby do
        local nu = nearby[j]
        if nu ~= unit and not claimed_furnaces[nu] then
          local erec = er.entities[nu]
          local f_ent = erec and erec.entity
          local base_w = erec and RECOVERABLE_FURNACE_BASE_W[erec.name]
          if base_w and f_ent and f_ent.valid then
            claimed_furnaces[nu] = true
            seen_furnaces[nu] = true

            local prods = f_ent.products_finished or 0
            local prog = f_ent.crafting_progress or 0
            local total_crafts = prods + prog
            local recipe = f_ent.get_recipe and f_ent.get_recipe() or nil
            local rname = recipe and recipe.name or nil
            local r_energy = (recipe and recipe.energy) or 3.2
            local c_bonus = f_ent.consumption_bonus or 0
            local cur_power_w = base_w * math.max(0.2, 1.0 + c_bonus)
            local craft_speed = math.max(0.01, f_ent.crafting_speed or 1.0)
            local cur_j_per_craft = cur_power_w * (r_energy / craft_speed)

            local prev = furnace_work[nu]
            local consumed_j = 0
            if prev and prev.recipe == rname and total_crafts >= prev.total_crafts then
              local delta_crafts = total_crafts - prev.total_crafts
              if delta_crafts > 0 then
                local eff_power_w = math.min(prev.power_w or cur_power_w, cur_power_w)
                local eff_j_per_craft = math.min(prev.j_per_craft or cur_j_per_craft, cur_j_per_craft)
                consumed_j = math.min(eff_power_w * dt_sec, delta_crafts * eff_j_per_craft)
              end
            end
            furnace_work[nu] = {
              total_crafts = total_crafts,
              recipe = rname,
              power_w = cur_power_w,
              j_per_craft = cur_j_per_craft
            }

            if consumed_j > 0 then
              active_sources = active_sources + 1
              total_recovered_j = total_recovered_j + (consumed_j * energy.WASTE_HEAT_RECOVERY_CAP)
            end
          end
        end
      end

      rec.last_source_count = active_sources
      local cur_t = ent.temperature or 15.0
      if total_recovered_j > 0 and cur_t < RECOVERER_MAX_TEMP then
        local added_j = M.add_heat_joules(ent, total_recovered_j, RECOVERER_MAX_TEMP)
        rec.last_recovered_w = added_j / dt_sec
      else
        rec.last_recovered_w = 0
      end
    else
      thermal.recoverers[unit] = nil
    end
  end

  for nu in pairs(furnace_work) do
    if not seen_furnaces[nu] then
      furnace_work[nu] = nil
    end
  end

  -- 8. Thermal Accumulator Public-Facility Insulation Retention (100% 1st-Law Joule-Conserving!)
  --    `er-mod-thermal-insulation` adds +25% effective capacity per liner (`5.0 -> 6.25 -> 7.5 MJ/°C`)
  --    by diverting fraction beta = (m_cap - 1)/m_cap of real incoming delta-E into `rec.aux_joules`
  --    while charging and releasing it back along connected heat pipes while discharging (0.000 J free heat!).
  for unit, rec in pairs(thermal.accumulators) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      thermal.accumulators[unit] = nil
    else
      local cur_t = ent.temperature or 15.0
      local prev_t = rec.last_temp
      local fx = fmods.get_effects(ent, unit)
      local n_insul = fx.by_name["er-mod-thermal-insulation"] or 0
      local m_cap = 1.0 + 0.25 * n_insul + ((n_insul == 0) and (0.20 * math.max(0, -(fx.consumption or 0))) or 0)
      rec.eff_cap_mult = m_cap
      local aux_j = rec.aux_joules or 0.0

      if prev_t ~= nil then
        if m_cap <= 1.001 then
          if aux_j > 0.1 then
            local fit_j = math.max(0, (energy.HEAT_MAX_TEMP - cur_t) * ACCUM_BASE_SPECIFIC_HEAT)
            local ret_j = math.min(aux_j, fit_j)
            if ret_j > 0 then
              cur_t = cur_t + (ret_j / ACCUM_BASE_SPECIFIC_HEAT)
              ent.temperature = cur_t
              aux_j = aux_j - ret_j
            end
          end
        else
          local beta = (m_cap - 1.0) / m_cap
          local dt_temp = cur_t - prev_t
          if dt_temp > 0.005 then
            local max_aux = (m_cap - 1.0) * (energy.HEAT_MAX_TEMP - 15.0) * ACCUM_BASE_SPECIFIC_HEAT
            local divert_j = math.min(math.max(0, max_aux - aux_j), beta * (dt_temp * ACCUM_BASE_SPECIFIC_HEAT))
            if divert_j > 0 then
              cur_t = math.max(15.0, cur_t - (divert_j / ACCUM_BASE_SPECIFIC_HEAT))
              ent.temperature = cur_t
              aux_j = aux_j + divert_j
            end
          elseif dt_temp < -0.005 and aux_j > 0.1 then
            local headroom_j = math.max(0, (energy.HEAT_MAX_TEMP - cur_t) * ACCUM_BASE_SPECIFIC_HEAT)
            local give_j = math.min(aux_j, beta * ((-dt_temp) * ACCUM_BASE_SPECIFIC_HEAT), headroom_j)
            if give_j > 0 then
              cur_t = cur_t + (give_j / ACCUM_BASE_SPECIFIC_HEAT)
              ent.temperature = cur_t
              aux_j = aux_j - give_j
            end
          end
        end
      end

      rec.aux_joules = aux_j
      rec.last_temp = cur_t
    end
  end
end

-- ============================================================================
-- Lifecycle Hooks
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  local er = bus.storage.get()
  local thermal = get_thermal()
  thermal.ug_dirty = true
  thermal.tier_remapped_at_schema = tonumber(er and er.version) or 2
end

function M.on_configuration_changed()
  local er = bus.storage.get()
  local thermal = get_thermal()
  thermal.ug_dirty = true

  -- Prune stale domain handles and register any pre-existing er.entities missing from new v2 tables
  for _, tbl in ipairs({
    thermal.fireboxes, thermal.chambers, thermal.smelters, thermal.ug_pipes,
    thermal.geo_wells, thermal.recoverers, thermal.accumulators, thermal.stone_furnaces
  }) do
    for u, rec in pairs(tbl) do
      if not (rec and rec.entity and rec.entity.valid) then
        tbl[u] = nil
      end
    end
  end

  for u, erec in pairs(er.entities or {}) do
    local ent = erec and erec.entity
    if ent and ent.valid then
      local name = ent.name
      if (name == "er-firebox" and not thermal.fireboxes[u])
        or (name == "er-combustion-chamber" and not thermal.chambers[u])
        or ((name == "er-basic-smelter" or name == "er-central-smelter") and not thermal.smelters[u])
        or (name == "er-underground-heat-pipe" and not thermal.ug_pipes[u])
        or (name == "er-geothermal-well" and not thermal.geo_wells[u])
        or (name == "er-waste-heat-recoverer" and not thermal.recoverers[u])
        or (name == "er-thermal-accumulator" and not thermal.accumulators[u])
        or ((name == "stone-furnace" or name == "steel-furnace") and not thermal.stone_furnaces[u]) then
        M.on_built(ent)
      end
      if name == "er-central-smelter" and thermal.smelters[u] and not thermal.smelters[u].name then
        thermal.smelters[u].name = name
      end
    end
  end

  -- One-shot legacy v0.1.0 (150 °C smelter band) -> 5-tier T3 (350 °C+) temperature remap
  -- Runs once even when mod version in info.json stays 0.1.0 across saves without migration scripts.
  if (thermal.tier_remapped_at_schema or 0) < 2 then
    local legacy_names = { "er-combustion-chamber", "er-heat-pipe", "er-central-smelter" }
    for _, surface in pairs(game.surfaces) do
      local ents = surface.find_entities_filtered({ name = legacy_names })
      for i = 1, #ents do
        local e = ents[i]
        if e and e.valid and e.temperature then
          local t = e.temperature
          if t >= 150.0 and t < 455.0 then
            e.temperature = math.min(455.0, 355.0 + (t - 150.0) * (100.0 / 305.0))
          end
        end
      end
    end
    thermal.tier_remapped_at_schema = 2
  end
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local thermal = get_thermal()
  local unit = entity.unit_number
  local name = entity.name

  if name == "er-firebox" then
    thermal.fireboxes[unit] = { entity = entity, last_airflow = 0, last_boost_w = 0 }
  elseif name == "er-combustion-chamber" then
    thermal.chambers[unit] = { entity = entity, last_airflow = 0, last_boost_w = 0 }
  elseif name == "er-fission-reactor" then
    thermal.fission_reactors[unit] = { entity = entity, neighbour_bonus = 0, rated_w = FISSION_BASE_W, active_w = 0 }
  elseif name == "er-basic-smelter" or name == "er-central-smelter" then
    thermal.smelters[unit] = { entity = entity, name = name, gated_750 = false }
  elseif name == "er-underground-heat-pipe" then
    entity.operable = false
    thermal.ug_pipes[unit] = {
      entity = entity,
      partner_unit = nil,
      span_tiles = nil,
      last_transfer_w = 0,
      last_loss_w = 0
    }
    thermal.ug_dirty = true
  elseif name == "er-geothermal-well" then
    thermal.geo_wells[unit] = {
      entity = entity,
      vent = find_geothermal_vent(entity),
      extracted_j_accum = 0,
      last_output_w = 0
    }
  elseif name == "er-waste-heat-recoverer" then
    if entity.type == "heat-interface" then
      pcall(function()
        entity.mode = "at-least"
        entity.temperature = 15
      end)
    end
    thermal.recoverers[unit] = { entity = entity, last_recovered_w = 0, last_source_count = 0 }
  elseif name == "er-thermal-accumulator" then
    thermal.accumulators[unit] = {
      entity = entity,
      last_temp = entity.temperature or 15.0,
      aux_joules = 0.0,
      eff_cap_mult = 1.0
    }
  elseif name == "stone-furnace" or name == "steel-furnace" then
    thermal.stone_furnaces[unit] = { entity = entity, last_airflow = 0, had_airflow = false }
  end
end

function M.on_removed(entity, unit_number)
  local thermal = get_thermal()
  thermal.fireboxes[unit_number] = nil
  thermal.chambers[unit_number] = nil
  thermal.fission_reactors[unit_number] = nil
  thermal.smelters[unit_number] = nil
  if thermal.ug_pipes[unit_number] then
    thermal.ug_pipes[unit_number] = nil
    thermal.ug_dirty = true
  end
  thermal.geo_wells[unit_number] = nil
  thermal.recoverers[unit_number] = nil
  thermal.accumulators[unit_number] = nil
  thermal.stone_furnaces[unit_number] = nil
end

function M.on_rotated(entity)
  if entity and entity.valid and entity.name == "er-underground-heat-pipe" then
    get_thermal().ug_dirty = true
  end
end

-- ============================================================================
-- GUI Inspector, Facility Module Actions & Selection Overlays
-- ============================================================================

function M.on_gui_action(unit_number, action_id, player)
  local thermal = get_thermal()
  local arec = thermal.accumulators[unit_number]
  if not (arec and arec.entity and arec.entity.valid) then return false end

  if action_id == "install_facility_mod" then
    return fmods.install_from_player(arec.entity, player) > 0
  elseif action_id == "eject_facility_mods" then
    return fmods.eject_modules(arec.entity, unit_number, player) > 0
  end
  return false
end

local S = defines.entity_status
local PORT = { [0] = "↑", [4] = "→", [8] = "↓", [12] = "←" }

local function furnace_blocker(ent, T)
  local st = ent.status
  if st == S.working then return nil end
  if st == S.disabled_by_control_behavior then
    return T("circuit", "Disabled by circuit network"), T("check-circuit", "Check the enable condition and signal.")
  end
  local output = ent.get_output_inventory()
  if st == S.full_output or (output and not output.is_empty() and output.is_full()) then
    return T("output-full", "Output full"), T("clear-output", "Unload the finished items with an inserter.")
  end
  local input = ent.get_inventory(defines.inventory.crafter_input)
  if st == S.no_ingredients or st == S.item_ingredient_shortage or (not ent.is_crafting() and input and input.is_empty()) then
    return T("missing-items", "Missing ingredients"), T("feed-smelter", "Feed ore or other smeltable items. The furnace selects its recipe automatically.")
  end
end

local function inspect_reactor_core(ent, rec, base_w, max_temp, boost_ceil, T)
  local temp = ent.temperature or 15
  local air = rec.last_airflow or get_entity_airflow(ent)
  local boost_w = rec.last_boost_w or 0
  local burner = ent.burner
  local has_fuel = burner and ((burner.remaining_burning_fuel or 0) > 0 or (burner.inventory and not burner.inventory.is_empty()))
  local burning = has_fuel and ent.status == S.working and temp < max_temp
  local label, level, hint
  if not has_fuel then
    label, level = T("no-fuel", "Out of Fuel"), "error"
    hint = T("feed-fuel", "Refill the firebox or chamber with wood, coal or another accepted fuel.")
  elseif ent.status == S.disabled_by_control_behavior then
    label, level = T("circuit", "Disabled by circuit network"), "warn"
    hint = T("check-circuit", "Check the enable condition and signal.")
  elseif temp >= max_temp then
    label, level = T("heater-full", "At the temperature limit"), "ok"
    hint = T("heater-drain", "Connect heat pipes to a boiler or smelter.")
  elseif burning then
    label = T("burning", "Burning (%s, +%s airflow)", energy.format_temp(temp), energy.format_watts(boost_w))
    level = "ok"
    if air > 0 and temp >= boost_ceil then
      hint = T("heat-ceiling", "At %s °C the airflow boost stops. Draw heat through more pipes.",
        string.format("%.0f", boost_ceil))
    end
  else
    label, level = T("idle", "Idle"), "warn"
  end
  return {
    title = { "entity-name." .. ent.name },
    domain = "thermal",
    status_text = label,
    status_level = level,
    metrics = {
      { label = T("temperature", "Temperature"), value = string.format("%s / %.0f °C", energy.format_temp(temp), max_temp) },
      { label = T("base-output", "Base Output"), value = energy.format_watts(base_w) },
      { label = T("air-boost", "Airflow Boost"), value = string.format("A = %.2f (+%s)", air, energy.format_watts(boost_w)) },
      { label = T("thermal-output", "Total Thermal"), value = energy.format_watts((burning and base_w or 0) + boost_w) }
    },
    bottlenecks = hint and { hint } or nil
  }
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-drive")
  local er = bus.storage.get()
  local thermal = get_thermal()
  local erec = er.entities[unit_number]
  local ent = erec and erec.entity
  if not (ent and ent.valid) then return nil end
  local name = ent.name

  if name == "er-firebox" then
    local rec = thermal.fireboxes[unit_number] or {}
    return inspect_reactor_core(ent, rec, FIREBOX_BASE_W, FIREBOX_MAX_TEMP, FIREBOX_BOOST_CEIL, T)

  elseif name == "er-combustion-chamber" then
    local rec = thermal.chambers[unit_number] or {}
    local info = inspect_reactor_core(ent, rec, CHAMBER_BASE_W, CHAMBER_MAX_TEMP, CHAMBER_BOOST_CEIL, T)
    return protection.augment_inspector_data(unit_number, info, localised)

  elseif name == "er-fission-reactor" then
    local rec = thermal.fission_reactors[unit_number] or {}
    local temp = ent.temperature or 15.0
    local burner = ent.burner
    local has_fuel = burner and ((burner.remaining_burning_fuel or 0) > 0 or (burner.inventory and not burner.inventory.is_empty()))
    local ok_nb, nb = pcall(function() return ent.neighbour_bonus end)
    local nb_bonus = (ok_nb and type(nb) == "number") and nb or (rec.neighbour_bonus or 0.0)
    local rated_w = FISSION_BASE_W * (1.0 + nb_bonus)
    local active = has_fuel and (ent.status == S.working)
    local label, level, hint
    if not has_fuel then
      label, level = T("no-fuel", "Out of Fuel"), "error"
      hint = T("fission-fuel", "Insert Uranium or Thorium-derived fuel cells.")
    elseif ent.status == S.disabled_by_control_behavior then
      label, level = T("circuit", "Disabled by circuit network"), "warn"
      hint = T("check-circuit", "Check the enable condition and signal.")
    elseif active then
      label, level = T("fission-active", "Critical (%s · %s)", energy.format_temp(temp), energy.format_watts(rated_w)), "ok"
      if temp >= FISSION_OVERTEMP_C - 20.0 then
        hint = T("fission-heat-tip", "Core approaching 940 °C SCRAM threshold — add heat pipes, heat exchangers or accumulators.")
      end
    else
      label, level = T("idle", "Idle"), "warn"
    end
    local info = {
      title = { "entity-name.er-fission-reactor" },
      domain = "thermal",
      status_text = label,
      status_level = level,
      metrics = {
        { label = T("temperature", "Core Temperature"), value = string.format("%s / %.0f °C", energy.format_temp(temp), FISSION_MAX_TEMP) },
        { label = T("fission-neighbor", "Neighbor Bonus"), value = string.format("+%.0f%% (%s)", nb_bonus * 100.0, energy.format_watts(rated_w)) },
        { label = T("thermal-output", "Live Thermal Output"), value = energy.format_watts(active and rated_w or 0) }
      },
      bottlenecks = hint and { hint } or nil
    }
    return protection.augment_inspector_data(unit_number, info, localised)

  elseif name == "er-basic-smelter" or name == "er-central-smelter" then
    local srec = thermal.smelters[unit_number] or {}
    local temp = ent.temperature or 15
    local working = ent.status == S.working
    local req_temp = (srec.gated_750 or smelter_requires_750(ent)) and 750 or 350
    local req_str = tostring(req_temp) .. " °C"
    local label, hint = furnace_blocker(ent, T)
    local level = "warn"
    if working then
      label, level = T("smelt", "Smelting (%s)", energy.format_temp(temp)), "ok"
    elseif srec.gated_750 or (not label and (ent.status == S.low_temperature or temp < req_temp)) then
      -- At the heat floor the rounded thermometer reads 350.0 °C.
      if temp >= req_temp - 0.05 then
        label = localised and { "er-status.low-heat" } or "Insufficient heat"
      else
        label = T("smelter-cold", "Below %s", req_str)
      end
      level = "error"
      hint = T("heat-smelter", "Connect a heat pipe to a heat source reaching %s.", req_str)
    end
    return {
      title = { "entity-name." .. name },
      domain = "thermal",
      status_text = label or T("idle", "Idle"),
      status_level = level,
      metrics = {
        { label = T("temperature", "Temperature"), value = T("min-temperature", "%s (min %s)", energy.format_temp(temp), req_str) },
        { label = T("speed", "Crafting Speed"), value = string.format("%.2fx", ent.crafting_speed or (name == "er-central-smelter" and 2.0 or 1.0)) },
        { label = T("waste-heat", "Waste Heat"), value = working and T("recoverable", "Recoverable (up to 35%)") or T("none", "None") }
      },
      bottlenecks = hint and { hint } or nil
    }

  elseif name == "er-underground-heat-pipe" then
    if thermal.ug_dirty then rebuild_ug_heat_pairs(thermal) end
    local rec = thermal.ug_pipes[unit_number] or {}
    local temp = ent.temperature or 15
    local partner = rec.partner_unit and thermal.ug_pipes[rec.partner_unit] or nil
    local paired = (partner and partner.entity and partner.entity.valid)
    local dir = bus.grid.snap_cardinal(ent.direction)
    local ug_arrow = PORT[bus.grid.opposite(dir)]
    local label = paired
      and T("ug-heat-paired", "Paired (%s · span %s)", energy.format_temp(temp), tostring(rec.span_tiles or 0))
      or T("ug-heat-unpaired", "Unpaired (%s)", energy.format_temp(temp))
    local hint = (not paired)
      and T("ug-heat-tip", "Place an opposite Underground Heat Pipe within 4 tiles %s.", ug_arrow)
      or nil
    return {
      title = { "entity-name.er-underground-heat-pipe" },
      domain = "thermal",
      status_text = label,
      status_level = paired and "ok" or "warn",
      metrics = {
        { label = T("temperature", "Temperature"), value = energy.format_temp(temp) },
        { label = T("ug-heat-transfer", "Underground Flow"), value = string.format("%s (-8%% loss: %s)",
          energy.format_watts(rec.last_transfer_w or 0), energy.format_watts(rec.last_loss_w or 0)) }
      },
      bottlenecks = hint and { hint } or nil
    }

  elseif name == "er-geothermal-well" then
    local rec = thermal.geo_wells[unit_number] or {}
    local temp = ent.temperature or 15
    local vent = (rec.vent and rec.vent.valid and (rec.vent.amount or 0) > 0) and rec.vent or find_geothermal_vent(ent)
    local out_w = rec.last_output_w or 0
    local label, level, hint
    if ent.disabled_by_control_behavior then
      label, level = T("circuit", "Disabled by circuit network"), "warn"
      hint = T("check-circuit", "Check the enable condition and signal.")
    elseif not vent then
      label, level = T("no-ore", "No geothermal fissure"), "error"
      hint = T("geo-move", "Place over an active Geothermal Fissure.")
    elseif out_w > 0 or temp >= GEO_WELL_MAX_TEMP - 1.0 then
      label, level = T("heating", "Heating (%s)", energy.format_temp(temp)), "ok"
    else
      label, level = T("idle", "Warming up"), "ok"
    end
    return {
      title = { "entity-name.er-geothermal-well" },
      domain = "thermal",
      status_text = label,
      status_level = level,
      metrics = {
        { label = T("temperature", "Temperature"), value = string.format("%s (cap 380 °C)", energy.format_temp(temp)) },
        { label = T("thermal-output", "Thermal Output"), value = string.format("%s / 3.00 MW", energy.format_watts(out_w)) },
        { label = T("fill", "Reserve"), value = vent and tostring(vent.amount or 0) or "0" }
      },
      bottlenecks = hint and { hint } or nil
    }

  elseif name == "er-heat-boiler" then
    local temp = ent.temperature or 15
    local water = ent.get_fluid_count("water")
    local steam = ent.get_fluid_count("steam")
    local st = ent.status
    local dir = bus.grid.snap_cardinal(ent.direction)
    local tips, label, level = {}, nil, "warn"
    if st == S.disabled_by_control_behavior then
      label = T("circuit", "Disabled by circuit network")
      tips[1] = T("check-circuit", "Check the enable condition and signal.")
    elseif st == S.full_output or (steam > 0 and ent.fluids_count >= 2 and steam >= ent.get_fluid_capacity(2)) then
      label = T("steam-full", "Steam output full")
      tips[1] = T("drain-boiler", "Pipe steam from the outlet %s to an engine or tank.", PORT[dir])
    else
      if st == S.no_input_fluid or st == S.low_input_fluid or water <= 0 then
        label = water <= 0 and T("no-water", "No Water") or T("low-water", "Low water")
        tips[1] = T("water-tip", "Supply water through either side inlet (%s).", dir % 8 == 0 and "←→" or "↑↓")
      end
      if st == S.low_temperature or temp < 165 then
        label = label or T("boiler-cold", "Standby / Low Heat")
        tips[#tips + 1] = T("boiler-heat", "Below 165 °C boiling threshold. Connect %s heat port to heat pipe network.", PORT[bus.grid.opposite(dir)])
      elseif not label and st == S.working then
        label, level = T("boiling", "Boiling (%s)", energy.format_temp(temp)), "ok"
      end
    end
    return {
      title = { "entity-name.er-heat-boiler" },
      domain = "thermal",
      status_text = label or T("idle", "Idle"),
      status_level = level,
      metrics = {
        { label = T("temperature", "Temperature"), value = T("min-temperature", "%s (min %s)", energy.format_temp(temp), "165 °C") },
        { label = T("boiler-mix", "Water / Steam"), value = string.format("%.0f / %.0f", water, steam) },
        { label = T("rating", "Max Rating"), value = T("boiler-rating", "3.60 MW (120 steam/s)") }
      },
      bottlenecks = (#tips > 0) and tips or nil
    }

  elseif name == "er-thermal-accumulator" then
    local arec = thermal.accumulators[unit_number] or {}
    local fx = fmods.get_effects(ent, unit_number)
    local n_insul = fx.by_name["er-mod-thermal-insulation"] or 0
    local m_cap = 1.0 + 0.25 * n_insul + ((n_insul == 0) and (0.20 * math.max(0, -(fx.consumption or 0))) or 0)
    local temp = ent.temperature or 15
    local aux_mj = (arec.aux_joules or 0) / 1e6
    local stored_mj = math.max(0, temp - 15) * 5.0 + aux_mj
    local eff_spec_mj = 5.0 * m_cap
    local max_mj = (energy.HEAT_MAX_TEMP - 15) * eff_spec_mj
    local actions = {}
    if fx.count < fx.max_slots then
      actions[#actions + 1] = { id = "install_facility_mod", caption = T("install-mod", "Install Engineering Module (%s/%s)", tostring(fx.count), tostring(fx.max_slots)) }
    end
    if fx.count > 0 then
      actions[#actions + 1] = { id = "eject_facility_mods", caption = T("eject-mods", "Remove Installed Modules (%s)", tostring(fx.count)) }
    end
    return {
      title = { "entity-name.er-thermal-accumulator" },
      domain = "thermal",
      status_text = string.format("%s (%.0f / %.0f MJ)", energy.format_temp(temp), stored_mj, max_mj),
      status_level = "ok",
      actions = (#actions > 0) and actions or nil,
      metrics = {
        { label = T("temperature", "Temperature"), value = energy.format_temp(temp) },
        { label = T("stored-heat", "Stored Heat"), value = string.format("%.1f MJ (%.0f%%)", stored_mj, (stored_mj / math.max(1.0, max_mj)) * 100) },
        { label = T("heat-capacity", "Heat Capacity"), value = string.format("%.2f MJ / °C", eff_spec_mj) },
        { label = T("facility-modules", "Installed Modules"), value = fmods.format_summary(fx) }
      }
    }

  elseif name == "er-waste-heat-recoverer" then
    local rec = thermal.recoverers[unit_number] or {}
    local temp = ent.temperature or 15
    local rec_w = rec.last_recovered_w or 0
    local srcs = rec.last_source_count or 0
    local hint
    if temp >= RECOVERER_MAX_TEMP then
      hint = T("recover-limit", "At 350 °C grade cap: connect heat pipes to low-temp (90–165 °C) consumers.")
    elseif srcs == 0 then
      hint = T("recover-near", "Place within 2 tiles of working Smelters, Blast Furnaces, or Induction Heaters.")
    end
    return {
      title = { "entity-name.er-waste-heat-recoverer" },
      domain = "thermal",
      status_text = rec_w > 0 and T("recovering", "Recovering %s", energy.format_watts(rec_w)) or T("idle", "Idle"),
      status_level = rec_w > 0 and "ok" or "warn",
      metrics = {
        { label = T("temperature", "Temperature"), value = T("recover-temp", "%s (cap 350 °C)", energy.format_temp(temp)) },
        { label = T("recovered", "Recovered Power"), value = energy.format_watts(rec_w) },
        { label = T("furnaces", "Active Furnaces"), value = tostring(srcs) }
      },
      bottlenecks = hint and { hint } or nil
    }

  elseif name == "er-heat-pipe" then
    local temp = ent.temperature or 15
    return {
      title = { "entity-name.er-heat-pipe" },
      domain = "thermal",
      status_text = energy.format_temp(temp),
      status_level = temp >= 165 and "ok" or "warn",
      metrics = {
        { label = T("temperature", "Temperature"), value = energy.format_temp(temp) },
        { label = T("heat-capacity", "Heat Capacity"), value = T("pipe-capacity", "100 kJ / °C (24 MW max transfer)") }
      }
    }

  elseif name == "stone-furnace" or name == "steel-furnace" then
    local rec = thermal.stone_furnaces[unit_number]
    local air = (rec and rec.last_airflow) or get_entity_airflow(ent)
    if air <= 0 then return nil end
    local boost = string.format("+%.0f%%", air * 60)
    local label, hint = furnace_blocker(ent, T)
    local level = "warn"
    if ent.status == S.working then
      label, level = T("air-smelting", "Airflow Boosted (%s speed & burn)", boost), "ok"
    elseif not label and ent.status == S.no_fuel then
      label, level = T("no-fuel", "Out of Fuel"), "error"
      hint = T("feed-fuel", "Out of chemical fuel. Feed coal or solid fuel.")
    end
    return {
      title = { "entity-name." .. name },
      domain = "thermal",
      status_text = label or T("idle", "Idle"),
      status_level = level,
      metrics = {
        { label = T("airflow", "Airflow"), value = string.format("A = %.2f", air) },
        { label = T("smelt-speed", "Smelting Speed"), value = string.format("%.2fx", ent.crafting_speed or 1.0) },
        { label = T("burn-rate", "Fuel Burn Rate"), value = T("fuel-boost", "%s (conserved)", boost) }
      },
      bottlenecks = hint and { hint } or nil
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  if entity.name == "er-waste-heat-recoverer" then
    local x1, y1, x2, y2 = bus.grid.entity_tile_bounds(entity)
    return {
      {
        type = "rectangle",
        left_top = { x1 - RECOVERER_SCAN_RADIUS, y1 - RECOVERER_SCAN_RADIUS },
        right_bottom = { x2 + 1 + RECOVERER_SCAN_RADIUS, y2 + 1 + RECOVERER_SCAN_RADIUS },
        color = { r = 1.0, g = 0.55, b = 0.20, a = 0.35 },
        filled = false,
        width = 2
      }
    }
  elseif entity.name == "er-underground-heat-pipe" and entity.unit_number then
    local thermal = get_thermal()
    if thermal.ug_dirty then rebuild_ug_heat_pairs(thermal) end
    local rec = thermal.ug_pipes[entity.unit_number]
    local partner = rec and rec.partner_unit and thermal.ug_pipes[rec.partner_unit] or nil
    if partner and partner.entity and partner.entity.valid then
      return {
        {
          type = "line",
          from = entity.position,
          to = partner.entity.position,
          color = { r = 1.0, g = 0.58, b = 0.22, a = 0.85 },
          width = 3
        }
      }
    end
  end
  return nil
end

return M
