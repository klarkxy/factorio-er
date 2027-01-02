-- Factorio: Megastructures — Wave 1 Megastructure Core #5: Magnetic-Confinement Tokamak Fusion Reactor
-- Runtime handler for `er-fusion-reactor` (5x5):
--   1. Exact backward compatibility with Issue #36 saves & `nuclear_cryo_test.lua`:
--        - Standard -80 °C chilled coolant with zero external coils / beams -> exact 1.00x (58.2 MW);
--          minimum -20 °C cryo coolant threshold runs at 0.7375x (~42.9 MW) and scales up to 1.00x at -80 °C.
--        - Cryo loss (< 5 units or > -20 °C), hot return blockage, or electric brownout (< 85%)
--          triggers deterministic #35 `fusion-quench` / `fusion-restore-cryo` (15 s trip, 12 s auto-resume).
--   2. True multi-physics high-Q synergy up to 5.50x (320.1 MW total thermal budget):
--        M_total = 0.65 + 0.35 * d_cryo + 4.50 * (0.55 * d_sc + 0.45 * d_aux)^1.25
--        - `cryo_margin`: -20 °C -> 0.25, -50 °C -> 0.65, <= -80 °C -> 1.00
--        - `sc_field`: true superconducting coils 4..20 T -> 0.0..1.0
--        - `aux_heating`: max(optical irradiance / 8 MW, particle beam (MeV - 100) / 400 for >= 150 MeV)
--   3. Strictly energy-conserving direct T5 blanket heat export (up to 40 MW * d_sc at <= 1150 °C)
--      into orthogonally adjacent `er-heat-pipe` / `er-thermal-accumulator` when d_sc >= 0.35 (>= 9.6 T):
--        steam_power_w + t5_export_w == total_fusion_w (exported T5 heat is deducted from steam rate!).

local energy = require("scripts.util.energy")
local protection = require("scripts.util.protection")

local M = {
  entity_names = { "er-fusion-reactor" },
  floor_mult   = 0.65,
  max_mult     = 5.50,
  curve_gamma  = 1.25
}

local BASE_STEAM_WATTS     = 58.2e6  -- 1200 steam @ 500 °C per 2.0 s = 58.2 MW @ 1.0x
local SC_MIN_TESLA         = 4.0
local SC_FULL_TESLA        = 20.0
local OPT_FULL_IRRADIANCE  = 8.0e6   -- 8.0 MW focused irradiance -> full optical heating
local PART_MIN_MEV         = 150.0   -- minimum particle beam energy for ignition assist
local PART_BASE_MEV        = 100.0
local PART_SPAN_MEV        = 400.0   -- 500 MeV -> 1.0
local T5_MIN_SC_NORM       = 0.35    -- >= 9.6 T superconducting field activates blanket heat export
local T5_MAX_EXPORT_WATTS  = 40.0e6  -- up to 40 MW diverted from high-Q blanket into adjacent heat pipes
local T5_TEMP_CAP_C        = 1150.0  -- T5 ceiling (safely above 1100 °C T5 threshold, below 1200 °C pipe cap)
local MAX_HEAT_DT_SEC      = 2.0
local PIPE_CACHE_TTL_TICKS = 60      -- refresh 20-tile perimeter pipe cache at most once per second while exporting

local HEAT_EXPORT_TARGETS = {
  ["er-heat-pipe"] = true,
  ["er-thermal-accumulator"] = true
}

local S = defines.entity_status

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function compute_cryo_norm(cryo_in)
  if not cryo_in or (cryo_in.amount or 0) < 0.5 then
    return 0.0
  end
  local t = cryo_in.temperature or 15.0
  if t > -20.0 then
    return 0.0
  elseif t <= -80.0 then
    return 1.0
  elseif t <= -50.0 then
    return 0.65 + 0.35 * ((-50.0 - t) / 30.0)
  else
    return 0.25 + 0.40 * ((-20.0 - t) / 30.0)
  end
end

local function clear_glow(rec)
  local custom = rec and rec.custom
  if custom and custom.glow_light then
    if custom.glow_light.valid then
      custom.glow_light.destroy()
    end
    custom.glow_light = nil
  end
end

local function update_glow(rec, entity, active, raw_mult, d_sc, d_aux)
  local custom = rec.custom
  local show = active and (d_sc > 0.01 or d_aux > 0.01)
  if not show then
    clear_glow(rec)
    return
  end

  local intensity = clamp(0.35 + 0.14 * raw_mult, 0.35, 1.15)
  local scale = clamp(2.8 + 0.45 * raw_mult, 3.0, 5.5)
  local light = custom.glow_light
  if light and light.valid then
    light.intensity = intensity
    light.scale = scale
  else
    custom.glow_light = rendering.draw_light({
      sprite = "utility/light_medium",
      target = entity,
      surface = entity.surface,
      color = { r = 0.45, g = 0.72, b = 1.00 },
      intensity = intensity,
      scale = scale
    })
  end
end

-- Scan only the 20 orthogonal perimeter tiles around the 5x5 reactor footprint (zero interior/corner scan).
local function scan_perimeter_heat_pipes(entity, bus)
  local grid = bus and bus.grid
  local er = bus and bus.storage and bus.storage.get()
  if not (grid and grid.get_units_at_tile and er and er.entities) then
    return {}
  end

  local sidx = entity.surface_index
  local self_unit = entity.unit_number
  local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
  local seen = {}
  local pipes = {}

  local function collect_tile(tx, ty)
    local cell = grid.get_units_at_tile(sidx, tx, ty)
    if not cell then return end
    for nu in pairs(cell) do
      if nu ~= self_unit and not seen[nu] then
        seen[nu] = true
        local erec = er.entities[nu]
        local ent = erec and erec.entity
        if ent and ent.valid and HEAT_EXPORT_TARGETS[erec.name] then
          local pos = ent.position
          pipes[#pipes + 1] = {
            entity = ent,
            x = pos.x,
            y = pos.y,
            surface_index = ent.surface_index
          }
        end
      end
    end
  end

  for tx = x1, x2 do
    collect_tile(tx, y1 - 1)
    collect_tile(tx, y2 + 1)
  end
  for ty = y1, y2 do
    collect_tile(x1 - 1, ty)
    collect_tile(x2 + 1, ty)
  end

  return pipes
end

local function get_cached_adjacent_pipes(rec, entity, tick, bus)
  local custom = rec.custom
  local cached = custom.cached_pipes
  local scan_tick = custom.pipe_scan_tick
  local rpos = entity.position
  local rsidx = entity.surface_index
  local need_scan = (cached == nil)
    or (scan_tick == nil)
    or ((tick - scan_tick) >= PIPE_CACHE_TTL_TICKS)
    or (custom.pipe_scan_surface ~= rsidx)
    or (custom.pipe_scan_x == nil)
    or (custom.pipe_scan_y == nil)
    or (math.abs(rpos.x - custom.pipe_scan_x) > 0.05)
    or (math.abs(rpos.y - custom.pipe_scan_y) > 0.05)

  if not need_scan then
    for i = 1, #cached do
      local entry = cached[i]
      local p = entry and entry.entity
      if not (p and p.valid)
        or p.surface_index ~= entry.surface_index
        or math.abs(p.position.x - entry.x) > 0.05
        or math.abs(p.position.y - entry.y) > 0.05
      then
        need_scan = true
        break
      end
    end
  end

  if need_scan then
    cached = scan_perimeter_heat_pipes(entity, bus)
    custom.cached_pipes = cached
    custom.pipe_scan_tick = tick
    custom.pipe_scan_x = rpos.x
    custom.pipe_scan_y = rpos.y
    custom.pipe_scan_surface = rsidx
  end
  return cached
end

local function export_t5_blanket_heat(pipes, budget_j, bus)
  local thermal = bus and bus.modules and bus.modules.thermal
  if not (thermal and thermal.add_heat_joules) or budget_j <= 0 or #pipes == 0 then
    return 0.0
  end

  local remaining = budget_j
  local total_added = 0.0

  -- Up to 2 balanced distribution passes so pipes near 1150 °C spill excess budget cleanly to cooler neighbors
  for _ = 1, 2 do
    if remaining <= 1.0 then break end
    local eligible = {}
    for i = 1, #pipes do
      local entry = pipes[i]
      local p = entry and entry.entity
      if p and p.valid and (p.temperature or 15.0) < T5_TEMP_CAP_C - 0.05 then
        eligible[#eligible + 1] = p
      end
    end
    if #eligible == 0 then break end

    local share = remaining / #eligible
    local pass_added = 0.0
    for i = 1, #eligible do
      local added = thermal.add_heat_joules(eligible[i], share, T5_TEMP_CAP_C) or 0.0
      pass_added = pass_added + added
    end
    total_added = total_added + pass_added
    remaining = remaining - pass_added
    if pass_added <= 1.0 then break end
  end

  return total_added
end

function M.on_built(rec, entity, bus)
  local c = rec.custom
  local er = bus and bus.storage and bus.storage.get()
  local old_cryo = er and er.cryogenics and er.cryogenics.fusion_reactors
    and er.cryogenics.fusion_reactors[entity.unit_number]
  local had_prior_run = (old_cryo ~= nil and old_cryo.was_running == true)
    or (entity.get_recipe() ~= nil and ((entity.products_finished or 0) > 0 or (entity.crafting_progress or 0) > 0))

  c.was_running = had_prior_run
  c.cryo_temp = (old_cryo and old_cryo.cryo_temp) or 15.0
  c.hot_amt = (old_cryo and old_cryo.hot_amt) or 0.0
  c.sc_tesla = 0.0
  c.opt_watts = 0.0
  c.opt_irr = 0.0
  c.beam_mev = 0.0
  c.beam_current = 0.0
  c.aux_route = "none"
  c.total_raw_mult = M.floor_mult
  c.steam_raw_mult = M.floor_mult
  c.total_fusion_w = 0.0
  c.steam_power_w = 0.0
  c.t5_export_w = 0.0
  c.t5_pipe_count = 0
  c.cached_pipes = nil
  c.pipe_scan_tick = nil
  c.last_heat_tick = (game and game.tick) or nil
  c.glow_light = nil
end

function M.on_rotated(rec, _entity, _prev_dir, _bus)
  if rec and rec.custom then
    rec.custom.cached_pipes = nil
    rec.custom.pipe_scan_tick = nil
  end
end

function M.on_removed(rec, _unit, _surface_index, _bounds, _event, _bus)
  clear_glow(rec)
  if rec and rec.custom then
    rec.custom.cached_pipes = nil
  end
end

function M.evaluate(rec, tick, dt_ticks, bus)
  local entity = rec.entity
  local unit = rec.unit_number
  local custom = rec.custom

  -- 1. Cryogenic Confinement Coolant (fluidbox 3) & Hot Return (fluidbox 5)
  local fc = entity.fluids_count or 0
  local cryo_in = (fc >= 3) and entity.get_fluid(3) or nil
  local hot_out = (fc >= 5) and entity.get_fluid(5) or nil
  local cryo_amt = (cryo_in and cryo_in.amount) or 0.0
  local cryo_temp = (cryo_in and cryo_in.temperature) or 15.0
  local cryo_ok = (cryo_in ~= nil and cryo_amt >= 5.0 and cryo_temp <= -20.0)
  local hot_amt = (hot_out and hot_out.amount) or 0.0

  local d_cryo = compute_cryo_norm(cryo_in)
  custom.cryo_temp = cryo_temp
  custom.hot_amt = hot_amt

  -- 2. True Superconducting Magnetic Field (electromagnetism.get_entity_superconducting_field)
  local em = bus and bus.modules and bus.modules.electromagnetism
  local sc_tesla = (em and em.get_entity_superconducting_field)
    and (em.get_entity_superconducting_field(entity) or 0.0) or 0.0
  local d_sc = (sc_tesla >= SC_MIN_TESLA)
    and clamp((sc_tesla - SC_MIN_TESLA) / (SC_FULL_TESLA - SC_MIN_TESLA), 0.0, 1.0)
    or 0.0
  custom.sc_tesla = sc_tesla

  -- 3. Dual-Route Decoupled Auxiliary Heating (Focused Optical Laser OR 500 MeV Particle Beam)
  local opt = bus and bus.modules and bus.modules.optics
  local opt_w, opt_focus, opt_irr = 0.0, 1.0, 0.0
  if opt and opt.get_received_beam then
    local w, f, irr = opt.get_received_beam(unit)
    opt_w = w or 0.0
    opt_focus = f or 1.0
    opt_irr = irr or (opt_w * opt_focus)
  end
  local d_opt = clamp(opt_irr / OPT_FULL_IRRADIANCE, 0.0, 1.0)

  local he = bus and bus.modules and bus.modules.highenergy
  local beam_mev, beam_curr = 0.0, 0.0
  if he and he.get_target_beam then
    local mev, curr = he.get_target_beam(unit)
    beam_mev = mev or 0.0
    beam_curr = curr or 0.0
  end
  local d_part = (beam_mev >= PART_MIN_MEV)
    and clamp((beam_mev - PART_BASE_MEV) / PART_SPAN_MEV, 0.0, 1.0)
    or 0.0

  local d_aux = math.max(d_opt, d_part)
  custom.opt_watts = opt_w
  custom.opt_irr = opt_irr
  custom.beam_mev = beam_mev
  custom.beam_current = beam_curr
  custom.d_opt = d_opt
  custom.d_part = d_part
  if d_opt > 0.05 and d_part > 0.05 then
    custom.aux_route = "dual"
  elseif d_opt >= d_part and d_opt > 0.001 then
    custom.aux_route = "optical"
  elseif d_part > 0.001 then
    custom.aux_route = "particle"
  else
    custom.aux_route = "none"
  end

  -- 4. Exact Anchor Synergy Formula (MEGASTRUCTURE_CORES.md §3.4):
  --      Standard -80 °C baseline (d_cryo=1, d_sc=0, d_aux=0) -> exact 1.00x (58.2 MW)
  --      Minimum  -20 °C baseline (d_cryo=0.25) -> 0.7375x (42.9 MW)
  --      Full 20 T SC + 8 MW optical or 500 MeV particle + -80 °C -> exact 5.50x (320.1 MW total)
  local aux_combo = clamp(0.55 * d_sc + 0.45 * d_aux, 0.0, 1.0)
  local total_raw_mult = 0.65 + 0.35 * d_cryo + 4.50 * (aux_combo ^ 1.25)
  local score = clamp((total_raw_mult - M.floor_mult) / (M.max_mult - M.floor_mult), 0.0, 1.0)

  -- 5. Deterministic Issue #35 Confinement Protection (`fusion-quench` / `fusion-restore-cryo`)
  --    Preserves exact nuclear_cryo_test trip/recovery contract while scaling hot-buffer
  --    threshold safely for high-Q 5.50x throughput.
  local recipe = entity.get_recipe()
  local status = entity.status
  local is_working = (status == S.working) or entity.is_crafting()
  if is_working then
    custom.was_running = true
  elseif not recipe then
    custom.was_running = false
  end

  local prev_p = protection.get_state(unit)
  local engaged = custom.was_running or (prev_p ~= nil and ((prev_p.u or 0.0) > 0.001 or prev_p.tripped))
  local buf = entity.electric_buffer_size or 0.0
  local eratio = (buf > 0.0) and clamp((entity.energy or 0.0) / buf, 0.0, 1.0) or 1.0
  local hot_thresh = math.max(36.0, 22.0 * math.max(1.0, total_raw_mult))
  local hot_blocked = (status == S.full_output and hot_amt >= 19.5) or (hot_amt >= hot_thresh)

  local deficit = -1.0
  local reason_arg = nil
  if recipe and engaged then
    if hot_blocked then
      deficit = 1.0
      reason_arg = string.format("hot %.0f", hot_amt)
    elseif not cryo_ok then
      deficit = 1.0
      reason_arg = cryo_in and string.format("cryo %.0f °C", cryo_temp) or "no cryo"
    elseif eratio < 0.85 then
      deficit = clamp((0.95 - eratio) / 0.50, 0.65, 1.0)
      reason_arg = string.format("%.0f%% MW", eratio * 100.0)
    elseif prev_p and prev_p.tripped and (hot_amt >= 28.0 or eratio < 0.95) then
      deficit = 0.20
    end
  end

  local prot_opts = {
    deficit = deficit,
    k_up = 1.0 / 15.0,    -- 15 s sustained confinement fault -> safe quench trip
    k_down = 0.75 / 12.0, -- 12 s deterministic auto-resume once cryo & return restored
    reason_key = "fusion-quench",
    recovery_key = "fusion-restore-cryo",
    reason_arg = reason_arg,
    manage_disable = true
  }

  -- 6. Strictly Conserved T5 Blanket Heat Export (<= 1150 °C, deducted from steam power budget!)
  local elapsed_ticks
  if custom.last_heat_tick ~= nil then
    elapsed_ticks = math.max(0, tick - custom.last_heat_tick)
  else
    elapsed_ticks = math.max(0, dt_ticks or 30)
  end
  custom.last_heat_tick = tick
  local dt_sec = math.min(MAX_HEAT_DT_SEC, elapsed_ticks / 60.0)

  local is_tripped = (prev_p ~= nil and prev_p.tripped == true)
  local derate_est = (prev_p and prev_p.derate_mult) or 1.0
  local active_plasma = is_working and (not is_tripped) and cryo_ok

  local pipe_count = 0
  if active_plasma and d_sc >= T5_MIN_SC_NORM then
    local adj_pipes = get_cached_adjacent_pipes(rec, entity, tick, bus)
    pipe_count = #adj_pipes
    if dt_sec > 0.0 then
      if pipe_count > 0 then
        local max_divert_w = math.max(0.0, (total_raw_mult - M.floor_mult) * BASE_STEAM_WATTS * derate_est)
        local budget_w = math.min(T5_MAX_EXPORT_WATTS * d_sc * derate_est, max_divert_w)
        local added_j = export_t5_blanket_heat(adj_pipes, budget_w * dt_sec, bus)
        custom.t5_export_w = added_j / dt_sec
      else
        custom.t5_export_w = 0.0
      end
    end
  else
    custom.t5_export_w = 0.0
    if custom.cached_pipes ~= nil then
      pipe_count = #custom.cached_pipes
    end
  end
  custom.t5_pipe_count = pipe_count

  -- Energy conservation: deduct actual exported T5 blanket heat from steam crafting multiplier
  -- so (steam_power_w + t5_export_w) == (BASE_STEAM_WATTS * total_raw_mult * derate_est) <= 320.1 MW!
  local exported_w = custom.t5_export_w or 0.0
  local steam_raw_mult = total_raw_mult
  if active_plasma and exported_w > 0.0 and derate_est > 0.01 then
    local diverted_mult = (exported_w / derate_est) / BASE_STEAM_WATTS
    steam_raw_mult = math.max(M.floor_mult, total_raw_mult - diverted_mult)
  end

  local total_fusion_w = active_plasma and (BASE_STEAM_WATTS * total_raw_mult * derate_est) or 0.0
  local est_steam_w = active_plasma and (BASE_STEAM_WATTS * steam_raw_mult * derate_est) or 0.0

  custom.total_raw_mult = total_raw_mult
  custom.steam_raw_mult = steam_raw_mult
  custom.total_fusion_w = total_fusion_w
  custom.steam_power_w = est_steam_w

  -- 7. Lightweight Plasma Confinement Glow (scales with Q-gain, extinguishes on quench/idle)
  update_glow(rec, entity, active_plasma, total_raw_mult, d_sc, d_aux)

  -- 8. Telemetry Dimensions, Native Status, Localised Metrics & Actionable Hints
  local aux_text
  if d_opt > 0.05 and d_part > 0.05 then
    aux_text = string.format("%s + %.0f MeV", energy.format_watts(opt_irr), beam_mev)
  elseif d_part > d_opt and beam_mev > 0.1 then
    aux_text = string.format("%.0f / 500 MeV", beam_mev)
  elseif opt_irr > 1.0 then
    aux_text = string.format("%s / 8.00 MW", energy.format_watts(opt_irr))
  else
    aux_text = "0 MW / 0 MeV"
  end

  local dims = {
    {
      id = "cryo_margin",
      label_key = "dim-cryo-margin",
      label_fallback = "Cryogenic Confinement Margin",
      weight = 0.25,
      norm = d_cryo,
      raw_value = cryo_temp,
      value_text = (cryo_in and cryo_amt >= 0.5) and string.format("%.0f °C", cryo_temp) or "0",
      status = cryo_ok and (d_cryo >= 0.85 and "ok" or "warn") or "low"
    },
    {
      id = "sc_field",
      label_key = "dim-sc-field",
      label_fallback = "Superconducting Magnetic Field",
      weight = 0.4125,
      norm = d_sc,
      raw_value = sc_tesla,
      value_text = string.format("%.1f / 20.0 T", sc_tesla),
      status = (d_sc >= 0.75 and "ok") or (d_sc > 0.0 and "warn") or "low"
    },
    {
      id = "aux_heating",
      label_key = "dim-aux-heating",
      label_fallback = "Auxiliary Ignition (Optical / Particle)",
      weight = 0.3375,
      norm = d_aux,
      raw_value = (d_part > d_opt) and beam_mev or opt_irr,
      value_text = aux_text,
      status = (d_aux >= 0.75 and "ok") or (d_aux > 0.0 and "warn") or "low"
    }
  }

  local t5_val, t5_fallback
  if not active_plasma then
    t5_val = { "er-megacore.val-fusion-t5-idle" }
    t5_fallback = "0 W (Standby)"
  elseif d_sc < T5_MIN_SC_NORM then
    t5_val = { "er-megacore.val-fusion-t5-low-field" }
    t5_fallback = "0 W (< 9.6 T)"
  elseif pipe_count == 0 then
    t5_val = { "er-megacore.val-fusion-t5-no-pipes" }
    t5_fallback = "0 W (0 pipes)"
  else
    local w_str = energy.format_watts(exported_w)
    t5_val = { "er-megacore.val-fusion-t5-active", w_str, tostring(pipe_count) }
    t5_fallback = string.format("%s (%d pipes, <=1150 °C)", w_str, pipe_count)
  end

  local extra_metrics = {
    {
      label = { "er-megacore.metric-fusion-steam-mw" },
      label_fallback = "Steam Blanket Output",
      value = energy.format_watts(est_steam_w),
      value_fallback = energy.format_watts(est_steam_w)
    },
    {
      label = { "er-megacore.metric-fusion-t5-export" },
      label_fallback = "1150 °C Blanket Heat Export",
      value = t5_val,
      value_fallback = t5_fallback
    }
  }

  local custom_status_text = nil
  local custom_status_fallback = nil
  local status_level = nil
  local bottlenecks = {}

  if (not is_working) and (not is_tripped) then
    if status == S.no_recipe then
      custom_status_text = { "er-megacore.status-fusion-no-recipe" }
      custom_status_fallback = "Select fusion confinement recipe"
      status_level = "warn"
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-fusion-select-recipe" }
    elseif status == S.no_power or status == S.low_power then
      custom_status_text = { "er-megacore.status-fusion-no-power" }
      custom_status_fallback = "Low / No Confinement Power (10 MW)"
      status_level = "error"
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-fusion-power" }
    elseif status == S.full_output then
      custom_status_text = { "er-megacore.status-fusion-output-full" }
      custom_status_fallback = "Output Blocked (Steam / Hot Coolant)"
      status_level = "error"
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-fusion-drain" }
    elseif status == S.fluid_ingredient_shortage or status == S.no_ingredients or status == S.input_fluid_too_hot then
      custom_status_text = { "er-megacore.status-fusion-fluid-shortage" }
      custom_status_fallback = "Missing Brine / Water / Cryo Coolant"
      status_level = "error"
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-fusion-feed" }
    elseif status == S.disabled_by_control_behavior then
      custom_status_text = { "er-megacore.status-circuit-off" }
      custom_status_fallback = "Disabled by Circuit"
      status_level = "warn"
    end
  end

  if #bottlenecks == 0 then
    if d_sc < T5_MIN_SC_NORM then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-fusion-sc-field" }
    elseif d_aux < 0.50 then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-fusion-aux-heating" }
    elseif pipe_count == 0 then
      bottlenecks[#bottlenecks + 1] = { "er-megacore.hint-fusion-t5-pipes" }
    end
  end

  return {
    dims = dims,
    prod_bonus = 0.0,
    prot_opts = prot_opts,
    extra = {
      override_raw_mult = steam_raw_mult,
      override_score = score,
      custom_status_text = custom_status_text,
      custom_status_fallback = custom_status_fallback,
      status_level = status_level,
      extra_metrics = extra_metrics,
      bottlenecks = bottlenecks
    }
  }
end

return M
