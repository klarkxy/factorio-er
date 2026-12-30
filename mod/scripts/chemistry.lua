-- Engineering Revolution: Domain 6 — Reflux Chemistry Runtime
-- Handles:
--   - er-distillation-stage: tracks port-verified reflux-vapor connections from active er-reflux-condenser
--     and directed output->input multi-stage series cascades (1..4), applies dynamic reflux separation bonus
--     (productivity + speed) via local_effect, and wires cycle_reflux_bias (Low 25% / Balanced 50% / High 75%)
--     to switch fractionation recipes when unlocked (gracefully preserving vanilla oil-processing).
--   - er-reflux-condenser: detects chilled er-thermal-coolant (< 0°C) or cryo cooling -> 2.0x speed!
-- Strictly uses Factorio 2.1 APIs: storage, get_fluid, get_fluid_count, get_fluid_box_neighbours,
-- get_fluid_box_prototype, has_fluid_segment / get_fluid_segment_id, local_effect.

local er_storage = require("scripts.util.storage")
local energy = require("scripts.util.energy")

local M = {}

local bus = nil

local MIN_DISTILL_TEMP = 250.0
local MAX_STAGE_CHAIN = 4

local REFLUX_MODES = {
  low      = { ratio = 0.25, speed_mod =  0.20, recipe = "er-distill-crude-heavy-bias", label = "Low 25% (Heavy Bias / Fast)", next_mode = "balanced" },
  balanced = { ratio = 0.50, speed_mod =  0.00, recipe = "er-distill-crude-balanced",   label = "Balanced 50%",                next_mode = "high"     },
  high     = { ratio = 0.75, speed_mod = -0.15, recipe = "er-distill-crude-light-bias", label = "High 75% (Light Bias / Max)", next_mode = "low"      }
}

local ER_DISTILL_RECIPES = {
  ["er-distill-crude-heavy-bias"] = "low",
  ["er-distill-crude-balanced"]   = "balanced",
  ["er-distill-crude-light-bias"] = "high"
}

local function get_chem()
  return er_storage.ensure().chemistry
end

-- Collect fluid segment IDs and directly adjacent entity unit_numbers attached to a fluidbox index.
local function collect_fluidbox_links(entity, index, seg_set, direct_units)
  if not (entity and entity.valid) then return end
  if index < 1 or index > (entity.fluids_count or 0) then return end

  if entity.has_fluid_segment(index) then
    seg_set[entity.get_fluid_segment_id(index)] = true
  end

  local neighbours = entity.get_fluid_box_neighbours(index)
  if neighbours then
    for i = 1, #neighbours do
      local nb = neighbours[i]
      local ne = nb and nb.entity
      if ne and ne.valid then
        if ne.unit_number then
          direct_units[ne.unit_number] = true
        end
        if nb.index and nb.index >= 1 and nb.index <= (ne.fluids_count or 0) and ne.has_fluid_segment(nb.index) then
          seg_set[ne.get_fluid_segment_id(nb.index)] = true
        end
      end
    end
  end
end

-- Returns true only for an output fluidbox on er-reflux-condenser that actually carries/produces er-reflux-vapor.
local function is_reflux_vapor_output_box(entity, idx)
  local fbp = entity.get_fluid_box_prototype(idx)
  if fbp and fbp.production_type ~= "output" then
    return false
  end
  local f = entity.get_fluid(idx)
  if f and f.name then
    return f.name == "er-reflux-vapor"
  end
  local flt = entity.get_fluid_filter(idx)
  if flt and flt.name then
    return flt.name == "er-reflux-vapor"
  end
  local recipe = entity.get_recipe()
  if recipe and recipe.products then
    local out_ordinal = 0
    for i = 1, idx do
      local p = entity.get_fluid_box_prototype(i)
      if p and p.production_type == "output" then
        out_ordinal = out_ordinal + 1
      end
    end
    local fluid_out_idx = 0
    for i = 1, #recipe.products do
      local prod = recipe.products[i]
      if prod.type == "fluid" then
        fluid_out_idx = fluid_out_idx + 1
        if fluid_out_idx == out_ordinal then
          return prod.name == "er-reflux-vapor"
        end
      end
    end
  end
  return false
end

local function has_chilled_coolant(entity)
  local count = entity.fluids_count or 0
  for i = 1, count do
    local f = entity.get_fluid(i)
    if f and f.name == "er-thermal-coolant" and f.amount and f.amount > 0 and (f.temperature or 15) < 0 then
      return true, f.temperature
    end
  end
  -- Also check connected input pipe segments across active fluidboxes
  for idx = 1, count do
    local nbs = entity.get_fluid_box_neighbours(idx)
    if nbs then
      for i = 1, #nbs do
        local nb = nbs[i]
        local ne = nb and nb.entity
        if ne and ne.valid and nb.index and nb.index >= 1 and nb.index <= (ne.fluids_count or 0) and ne.has_fluid_segment(nb.index) then
          local sf = ne.get_fluid_segment_fluid(nb.index)
          if sf and sf.name == "er-thermal-coolant" and sf.amount and sf.amount > 0 and (sf.temperature or 15) < 0 then
            return true, sf.temperature
          end
        end
      end
    end
  end
  return false, nil
end

-- Cycle-safe bounded longest simple directed path length starting from `node` along `edges` (max MAX_STAGE_CHAIN).
local function longest_directed_depth(node, edges, visited, depth)
  if depth >= MAX_STAGE_CHAIN then
    return MAX_STAGE_CHAIN
  end
  local best = depth
  local outs = edges[node]
  if outs then
    for nxt in pairs(outs) do
      if not visited[nxt] then
        visited[nxt] = true
        local d = longest_directed_depth(nxt, edges, visited, depth + 1)
        visited[nxt] = nil
        if d > best then
          best = d
          if best >= MAX_STAGE_CHAIN then return MAX_STAGE_CHAIN end
        end
      end
    end
  end
  return best
end

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  er_storage.ensure()
end

function M.on_configuration_changed()
  er_storage.ensure()
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local chem = get_chem()
  local unit = entity.unit_number

  if entity.name == "er-distillation-stage" then
    chem.stages[unit] = {
      entity = entity,
      reflux_mode = "balanced",
      has_reflux = false,
      chain_size = 1,
      effective_stages = 0,
      prod_bonus = 0,
      speed_bonus = 0,
      had_effect = false
    }
  elseif entity.name == "er-reflux-condenser" then
    chem.condensers[unit] = {
      entity = entity,
      chilled = false,
      coolant_temp = 15,
      active = false,
      had_effect = false
    }
  end
end

function M.on_removed(entity, unit_number)
  local chem = get_chem()
  chem.stages[unit_number] = nil
  chem.condensers[unit_number] = nil
end

function M.on_rotated(entity)
  -- Topology is re-evaluated cleanly on the 2 Hz chemistry tick.
end

function M.on_settings_pasted(event)
  local src = event.source
  local dst = event.destination
  if not (src and src.valid and dst and dst.valid) then return end
  if src.name == "er-distillation-stage" and dst.name == "er-distillation-stage" then
    local chem = get_chem()
    local srec = chem.stages[src.unit_number]
    local drec = chem.stages[dst.unit_number]
    if srec and drec then
      drec.reflux_mode = srec.reflux_mode or "balanced"
    end
  end
end

function M.on_gui_action(unit_number, action_id, player)
  local chem = get_chem()
  local rec = chem.stages[unit_number]
  if not (rec and rec.entity and rec.entity.valid) then return false end

  if action_id == "cycle_reflux_bias" then
    local entity = rec.entity
    local cur = REFLUX_MODES[rec.reflux_mode] or REFLUX_MODES.balanced
    local next_mode = cur.next_mode
    rec.reflux_mode = next_mode

    -- Switch to corresponding ER fractionation recipe when unlocked (preserving non-ER vanilla oil-processing if player picked it)
    local next_cfg = REFLUX_MODES[next_mode]
    if next_cfg and next_cfg.recipe then
      local cur_recipe = entity.get_recipe()
      local should_switch = (cur_recipe == nil) or (ER_DISTILL_RECIPES[cur_recipe.name] ~= nil)
      if should_switch then
        local frec = entity.force and entity.force.recipes and entity.force.recipes[next_cfg.recipe]
        if frec and frec.enabled then
          entity.set_recipe(next_cfg.recipe)
        end
      end
    end

    -- Re-run update immediately so inspector & machine speed reflect the toggle right away
    M.update(game.tick, 30)
    return true
  end
  return false
end

function M.update(tick, dt_ticks)
  local chem = get_chem()
  local cryo = bus and bus.modules and bus.modules.cryogenics

  -- Track port-verified active reflux-vapor output segments & condenser units by surface
  local active_reflux_segs = {}        -- [surface_index][seg_id] = true
  local active_reflux_condensers = {}  -- [surface_index][unit] = true

  -- 1. Update Reflux Condensers first
  for unit, rec in pairs(chem.condensers) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      chem.condensers[unit] = nil
    else
      local chilled, ctemp = has_chilled_coolant(entity)
      if not chilled and cryo and cryo.is_entity_cooled then
        local is_cooled, t = cryo.is_entity_cooled(entity)
        if is_cooled and (t or 15) < 0 then
          chilled = true
          ctemp = t
        end
      end

      rec.chilled = chilled
      rec.coolant_temp = ctemp or 15

      if chilled then
        entity.local_effect = { speed = 1.0 } -- 2.0x condensation speed!
        rec.had_effect = true
      elseif rec.had_effect then
        entity.local_effect = nil
        rec.had_effect = false
      end

      -- Condenser counts as an active reflux supplier if working OR holding reflux vapor in output
      local has_vapor = (entity.get_fluid_count("er-reflux-vapor") or 0) > 0.1
      local working = (entity.status == defines.entity_status.working) or entity.is_crafting() or has_vapor
      rec.active = working

      if working then
        local sidx = entity.surface_index
        if not active_reflux_segs[sidx] then active_reflux_segs[sidx] = {} end
        if not active_reflux_condensers[sidx] then active_reflux_condensers[sidx] = {} end

        local fc = entity.fluids_count or 0
        local found_reflux_out = false
        for idx = 1, fc do
          if is_reflux_vapor_output_box(entity, idx) then
            found_reflux_out = true
            local direct_targets = {}
            collect_fluidbox_links(entity, idx, active_reflux_segs[sidx], direct_targets)
            if next(direct_targets) ~= nil then
              active_reflux_condensers[sidx][unit] = direct_targets
            end
          end
        end
        if found_reflux_out and not active_reflux_condensers[sidx][unit] then
          active_reflux_condensers[sidx][unit] = {}
        end
      end
    end
  end

  -- 2. Collect valid Distillation Stages per surface, separating INPUT vs OUTPUT ports (O(N))
  local stages_by_surface = {}
  local in_seg_to_stages = {}  -- [surface_index][seg_id] = { unit1, ... }

  for unit, rec in pairs(chem.stages) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      chem.stages[unit] = nil
    else
      local sidx = entity.surface_index
      if not stages_by_surface[sidx] then
        stages_by_surface[sidx] = {}
        in_seg_to_stages[sidx] = {}
      end

      local feed_in_segs = {}
      local feed_in_units = {}
      local reflux_in_segs = {}
      local reflux_in_units = {}
      local all_in_segs = {}
      local all_in_units = {}
      local out_segs = {}
      local out_units = {}
      local in_ordinal = 0
      local fcount = entity.fluids_count or 0
      for i = 1, fcount do
        local fbp = entity.get_fluid_box_prototype(i)
        if fbp and fbp.production_type == "output" then
          collect_fluidbox_links(entity, i, out_segs, out_units)
        else
          in_ordinal = in_ordinal + 1
          collect_fluidbox_links(entity, i, all_in_segs, all_in_units)
          if in_ordinal == 1 then
            collect_fluidbox_links(entity, i, feed_in_segs, feed_in_units)
          else
            -- Input #2 (South port {0, 1}) is the dedicated reflux input port
            collect_fluidbox_links(entity, i, reflux_in_segs, reflux_in_units)
          end
        end
      end

      for sid in pairs(all_in_segs) do
        local list = in_seg_to_stages[sidx][sid]
        if not list then
          list = {}
          in_seg_to_stages[sidx][sid] = list
        end
        list[#list + 1] = unit
      end

      stages_by_surface[sidx][unit] = {
        rec = rec,
        entity = entity,
        feed_in_segs = feed_in_segs,
        feed_in_units = feed_in_units,
        reflux_in_segs = reflux_in_segs,
        reflux_in_units = reflux_in_units,
        all_in_segs = all_in_segs,
        all_in_units = all_in_units,
        out_segs = out_segs,
        out_units = out_units
      }
    end
  end

  -- 3. Build DIRECTED output->input series graph, compute series cascade depth & port-verified reflux
  for sidx, stage_map in pairs(stages_by_surface) do
    local out_edges = {} -- u -> { v = true } (u's output feeds v's input)
    local in_edges = {}  -- v -> { u = true }
    local undir_series = {} -- for propagating reflux along linked series column only
    local unit_list = {}

    for unit in pairs(stage_map) do
      out_edges[unit] = {}
      in_edges[unit] = {}
      undir_series[unit] = {}
      unit_list[#unit_list + 1] = unit
    end
    table.sort(unit_list)

    local in_map = in_seg_to_stages[sidx]
    for i = 1, #unit_list do
      local u = unit_list[i]
      local su = stage_map[u]

      -- Output fluid segment -> downstream stage input fluid segment
      for sid in pairs(su.out_segs) do
        local consumers = in_map[sid]
        if consumers then
          for k = 1, #consumers do
            local v = consumers[k]
            if v ~= u then
              out_edges[u][v] = true
              in_edges[v][u] = true
              undir_series[u][v] = true
              undir_series[v][u] = true
            end
          end
        end
      end

      -- Direct output-port -> input-port attachment (zero-pipe stacked distillation column!)
      for v in pairs(su.out_units) do
        if v ~= u and stage_map[v] and stage_map[v].all_in_units[u] then
          out_edges[u][v] = true
          in_edges[v][u] = true
          undir_series[u][v] = true
          undir_series[v][u] = true
        end
      end
    end

    -- Determine direct port-verified reflux per stage strictly on reflux input fluidbox #2 (South port)
    -- Disconnecting the condenser reflux pipe immediately removes the bonus (never triggered by stale fluid).
    local ref_segs = active_reflux_segs[sidx] or {}
    local ref_conds = active_reflux_condensers[sidx] or {}
    local stage_direct_reflux = {}

    for i = 1, #unit_list do
      local u = unit_list[i]
      local su = stage_map[u]
      local has_ref = false

      -- Check active condenser reflux-vapor output segment -> this stage's South reflux input (#2)
      for sid in pairs(su.reflux_in_segs) do
        if ref_segs[sid] then
          has_ref = true
          break
        end
      end

      -- Check direct active condenser reflux-vapor output port -> this stage's South reflux input (#2)
      if not has_ref then
        for cunit, targets in pairs(ref_conds) do
          if su.reflux_in_units[cunit] and targets[u] then
            has_ref = true
            break
          end
        end
      end

      stage_direct_reflux[u] = has_ref
    end

    -- Compute weakly connected component size (to cap cyclic cascade depth strictly <= #comp)
    local comp_size = {}
    local visited_comp = {}
    for i = 1, #unit_list do
      local start = unit_list[i]
      if not visited_comp[start] then
        local comp = {}
        local queue = { start }
        visited_comp[start] = true
        local head = 1
        while head <= #queue do
          local cur = queue[head]
          head = head + 1
          comp[#comp + 1] = cur
          for nxt in pairs(undir_series[cur]) do
            if not visited_comp[nxt] then
              visited_comp[nxt] = true
              queue[#queue + 1] = nxt
            end
          end
        end
        local csz = #comp
        for k = 1, csz do
          comp_size[comp[k]] = csz
        end
      end
    end

    -- Propagate reflux strictly along directed paths (forward along out_edges and separately backward
    -- along in_edges — never turning corners across un-refluxed parallel sibling branches!)
    local stage_has_reflux = {}
    local fwd_q = {}
    local fwd_vis = {}
    local bwd_q = {}
    local bwd_vis = {}
    for i = 1, #unit_list do
      local u = unit_list[i]
      if stage_direct_reflux[u] then
        stage_has_reflux[u] = true
        fwd_vis[u] = true
        fwd_q[#fwd_q + 1] = u
        bwd_vis[u] = true
        bwd_q[#bwd_q + 1] = u
      end
    end
    local fh = 1
    while fh <= #fwd_q do
      local cur = fwd_q[fh]
      fh = fh + 1
      for nxt in pairs(out_edges[cur]) do
        if not fwd_vis[nxt] then
          fwd_vis[nxt] = true
          stage_has_reflux[nxt] = true
          fwd_q[#fwd_q + 1] = nxt
        end
      end
    end
    local bh = 1
    while bh <= #bwd_q do
      local cur = bwd_q[bh]
      bh = bh + 1
      for prev in pairs(in_edges[cur]) do
        if not bwd_vis[prev] then
          bwd_vis[prev] = true
          stage_has_reflux[prev] = true
          bwd_q[#bwd_q + 1] = prev
        end
      end
    end

    -- Apply directed series cascade depth & reflux bonus to each stage
    for i = 1, #unit_list do
      local u = unit_list[i]
      local su = stage_map[u]
      local rec = su.rec
      local entity = su.entity

      local vis_in = { [u] = true }
      local vis_out = { [u] = true }
      local d_in = longest_directed_depth(u, in_edges, vis_in, 1)
      local d_out = longest_directed_depth(u, out_edges, vis_out, 1)
      local chain_size = math.min(MAX_STAGE_CHAIN, comp_size[u] or 1, d_in + d_out - 1)

      local has_ref = stage_has_reflux[u] or false
      local extra_stages = math.max(0, chain_size - 1)
      local effective_stages = math.min(MAX_STAGE_CHAIN, extra_stages + (has_ref and 1 or 0))

      rec.chain_size = chain_size
      rec.has_reflux = has_ref
      rec.effective_stages = effective_stages

      local mode_cfg = REFLUX_MODES[rec.reflux_mode] or REFLUX_MODES.balanced
      if effective_stages > 0 then
        local reflux_ratio = has_ref and mode_cfg.ratio or 0
        local prod_bonus = math.min(0.50, 0.15 * effective_stages + 0.20 * reflux_ratio)
        local speed_bonus = math.max(-0.50, 0.15 * effective_stages + (has_ref and mode_cfg.speed_mod or 0))

        rec.prod_bonus = prod_bonus
        rec.speed_bonus = speed_bonus
        entity.local_effect = {
          productivity = prod_bonus,
          speed = speed_bonus
        }
        rec.had_effect = true
      else
        rec.prod_bonus = 0
        rec.speed_bonus = 0
        if rec.had_effect then
          entity.local_effect = nil
          rec.had_effect = false
        end
      end
    end
  end
end

function M.get_inspector_data(unit_number)
  local chem = get_chem()

  -- Distillation Stage
  local st = chem.stages[unit_number]
  if st and st.entity and st.entity.valid then
    local e = st.entity
    local temp = e.temperature or 15
    local mode_cfg = REFLUX_MODES[st.reflux_mode] or REFLUX_MODES.balanced
    local status_str = "Working"
    local level = "ok"
    if e.status == defines.entity_status.low_temperature then
      status_str = "Low Heat (< 250°C)"
      level = "error"
    elseif e.status == defines.entity_status.no_recipe then
      status_str = "No Recipe"
      level = "warn"
    elseif e.status == defines.entity_status.fluid_ingredient_shortage then
      status_str = "Missing Feed Fluid"
      level = "warn"
    elseif e.status == defines.entity_status.full_output then
      status_str = "Fraction Output Full"
      level = "warn"
    elseif e.status ~= defines.entity_status.working then
      status_str = "Idle"
      level = "warn"
    end

    local bottlenecks = {}
    if temp < MIN_DISTILL_TEMP then
      bottlenecks[#bottlenecks + 1] = string.format("Column temperature %.0f°C < 250°C — connect heat pipe to South heat ports", temp)
    end
    if not st.has_reflux then
      bottlenecks[#bottlenecks + 1] = "No active Reflux Condenser piped to input — connect Reflux Vapor return for up to +50% separation productivity"
    end
    if st.chain_size < 2 then
      bottlenecks[#bottlenecks + 1] = "Tip: pipe 2–4 Distillation Stages in series (North out -> South in) for multi-stage separation bonuses"
    end

    return {
      title = { "entity-name.er-distillation-stage" },
      domain = "chemistry",
      status_text = string.format("%s (+%.0f%% prod, %+.0f%% speed)", status_str, (st.prod_bonus or 0) * 100, (st.speed_bonus or 0) * 100),
      status_level = level,
      metrics = {
        { label = "Temperature", value = string.format("%s (min 250°C)", energy.format_temp(temp)) },
        { label = "Series Column", value = string.format("%d stage(s) (reflux: %s)", st.chain_size or 1, st.has_reflux and "Active" or "None") },
        { label = "Reflux Bias", value = mode_cfg.label },
        { label = "Separation Bonus", value = string.format("+%.0f%% productivity, %+.0f%% speed", (st.prod_bonus or 0) * 100, (st.speed_bonus or 0) * 100) }
      },
      bottlenecks = bottlenecks,
      actions = {
        { id = "cycle_reflux_bias", caption = "Cycle Reflux Bias (25% / 50% / 75%)" }
      }
    }
  end

  -- Reflux Condenser
  local cd = chem.condensers[unit_number]
  if cd and cd.entity and cd.entity.valid then
    local e = cd.entity
    local level = (e.status == defines.entity_status.working) and "ok" or "warn"
    local st_text = (e.status == defines.entity_status.working)
      and (cd.chilled and "Working (2.0x Cryo Chilled!)" or "Working (1.0x Standard)")
      or "Idle / Waiting"
    if e.status == defines.entity_status.no_power then
      st_text = "No Power"
      level = "error"
    end

    local vapor = e.get_fluid_count("er-reflux-vapor") or 0
    local bottlenecks = {}
    if not cd.chilled then
      bottlenecks[#bottlenecks + 1] = "Tip: supply chilled Thermal Coolant (< 0°C) from a Heat Pump to double condensation speed (2.0x)!"
    end
    if e.status == defines.entity_status.full_output then
      bottlenecks[#bottlenecks + 1] = "Condenser output backed up — route Reflux Vapor to Distillation Stages and reject warm coolant"
    end

    return {
      title = { "entity-name.er-reflux-condenser" },
      domain = "chemistry",
      status_text = st_text,
      status_level = level,
      metrics = {
        { label = "Cryo Boost", value = cd.chilled and string.format("ACTIVE 2.0x (%s)", energy.format_temp(cd.coolant_temp)) or "Inactive (1.0x)" },
        { label = "Reflux Vapor Buffered", value = string.format("%.0f", vapor) },
        { label = "Effective Speed", value = string.format("%.2fx", e.crafting_speed or 1.0) }
      },
      bottlenecks = bottlenecks
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  local pos = entity.position
  if entity.name == "er-distillation-stage" then
    return {
      {
        type = "rectangle",
        left_top = { pos.x - 1.5, pos.y - 1.5 },
        right_bottom = { pos.x + 1.5, pos.y + 1.5 },
        color = { r = 0.88, g = 0.82, b = 0.25, a = 0.8 },
        width = 2
      }
    }
  elseif entity.name == "er-reflux-condenser" then
    return {
      {
        type = "circle",
        target = { pos.x, pos.y },
        radius = 1.6,
        color = { r = 0.30, g = 0.88, b = 0.95, a = 0.75 },
        width = 2
      }
    }
  end
  return nil
end

return M
