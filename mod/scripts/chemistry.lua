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
local inspect = require("scripts.util.inspector")
local protection = require("scripts.util.protection")

local M = {}

local bus = nil

local MIN_DISTILL_TEMP = 165.0
local MAX_STAGE_CHAIN = 4

local REFLUX_MODES = {
  low      = { ratio = 0.25, speed_mod =  0.20, recipe = "er-distill-crude-heavy-bias", next_mode = "balanced" },
  balanced = { ratio = 0.50, speed_mod =  0.00, recipe = "er-distill-crude-balanced",   next_mode = "high"     },
  high     = { ratio = 0.75, speed_mod = -0.15, recipe = "er-distill-crude-light-bias", next_mode = "low"      }
}

local ER_DISTILL_RECIPES = {
  ["er-distill-crude-heavy-bias"] = "low",
  ["er-distill-crude-balanced"]   = "balanced",
  ["er-distill-crude-light-bias"] = "high"
}

local function get_chem()
  local chem = er_storage.ensure().chemistry
  if type(chem.bioreactors) ~= "table" then chem.bioreactors = {} end
  return chem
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

-- Port-verified fallback for Input #2 (South reflux port {0, +1} in North frame) when a 1-fluid
-- recipe (e.g. er-distill-crude-balanced) leaves fluidbox #2 unassigned or omitted from fluids_count.
-- Strictly verifies coaxial port-tile alignment (zero lateral bounding-box overlap matches).
local function reflux_outward_step(dir)
  if dir == defines.direction.east then
    return -1.0, 0.0, defines.direction.west, defines.direction.east
  elseif dir == defines.direction.south then
    return 0.0, -1.0, defines.direction.north, defines.direction.south
  elseif dir == defines.direction.west then
    return 1.0, 0.0, defines.direction.east, defines.direction.west
  end
  return 0.0, 1.0, defines.direction.south, defines.direction.north
end

local function collect_reflux_port_links(entity, index, seg_set, direct_units)
  if index and index >= 1 and index <= (entity.fluids_count or 0) then
    collect_fluidbox_links(entity, index, seg_set, direct_units)
  end
  if next(seg_set) ~= nil or next(direct_units) ~= nil then
    return
  end
  if not (entity and entity.valid) then return end
  local ux, uy, _, into_stage_dir = reflux_outward_step(entity.direction)
  local sx, sy = entity.position.x, entity.position.y
  local port_tile_x, port_tile_y = sx + ux * 2.0, sy + uy * 2.0
  local cond_x, cond_y = sx + ux * 3.0, sy + uy * 3.0

  local hits = entity.surface.find_entities_filtered({
    area = {
      { math.min(port_tile_x, cond_x) - 0.35, math.min(port_tile_y, cond_y) - 0.35 },
      { math.max(port_tile_x, cond_x) + 0.35, math.max(port_tile_y, cond_y) + 0.35 }
    },
    force = entity.force
  })
  for i = 1, #hits do
    local ne = hits[i]
    if ne and ne.valid and ne ~= entity then
      if ne.name == "er-reflux-condenser"
        and ne.direction == entity.direction
        and math.abs(ne.position.x - cond_x) < 0.2
        and math.abs(ne.position.y - cond_y) < 0.2
        and ne.unit_number then
        direct_units[ne.unit_number] = true
      elseif ne.type == "pipe"
        and math.abs(ne.position.x - port_tile_x) < 0.2
        and math.abs(ne.position.y - port_tile_y) < 0.2
        and (ne.fluids_count or 0) >= 1 and ne.has_fluid_segment(1) then
        seg_set[ne.get_fluid_segment_id(1)] = true
      elseif ne.type == "pipe-to-ground"
        and ne.direction == into_stage_dir
        and math.abs(ne.position.x - port_tile_x) < 0.2
        and math.abs(ne.position.y - port_tile_y) < 0.2
        and (ne.fluids_count or 0) >= 1 and ne.has_fluid_segment(1) then
        seg_set[ne.get_fluid_segment_id(1)] = true
      elseif ne.type == "pump"
        and ne.direction == into_stage_dir
        and math.abs(ne.position.x - (sx + ux * 2.5)) < 0.2
        and math.abs(ne.position.y - (sy + uy * 2.5)) < 0.2
        and (ne.fluids_count or 0) >= 1 then
        local out_idx = ne.fluids_count
        if ne.has_fluid_segment(out_idx) then
          seg_set[ne.get_fluid_segment_id(out_idx)] = true
        elseif ne.has_fluid_segment(1) then
          seg_set[ne.get_fluid_segment_id(1)] = true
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
  elseif entity.name == "er-bioreactor" then
    chem.bioreactors[unit] = {
      entity = entity,
      culture_temp = 15.0,
      regime = "cold",
      cooled = false,
      speed_mult = 0.5,
      prod_bonus = 0.0,
      had_effect = false
    }
  end
end

function M.on_removed(entity, unit_number)
  local chem = get_chem()
  chem.stages[unit_number] = nil
  chem.condensers[unit_number] = nil
  chem.bioreactors[unit_number] = nil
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
            -- Also register exact coaxial direct-touching Distillation Stage when its 1-fluid recipe omits Input #2
            local _, _, _, out_dir = reflux_outward_step(entity.direction)
            local ox, oy = 0.0, -3.0
            if out_dir == defines.direction.east then ox, oy = 3.0, 0.0
            elseif out_dir == defines.direction.south then ox, oy = 0.0, 3.0
            elseif out_dir == defines.direction.west then ox, oy = -3.0, 0.0 end
            local tx, ty = entity.position.x + ox, entity.position.y + oy
            local near_stages = entity.surface.find_entities_filtered({
              name = "er-distillation-stage",
              area = { { tx - 0.25, ty - 0.25 }, { tx + 0.25, ty + 0.25 } },
              force = entity.force
            })
            for k = 1, #near_stages do
              local st = near_stages[k]
              if st and st.valid and st.direction == entity.direction and st.unit_number
                and math.abs(st.position.x - tx) < 0.2 and math.abs(st.position.y - ty) < 0.2 then
                direct_targets[st.unit_number] = true
              end
            end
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
            collect_reflux_port_links(entity, i, reflux_in_segs, reflux_in_units)
          end
        end
      end
      if in_ordinal < 2 then
        collect_reflux_port_links(entity, 0, reflux_in_segs, reflux_in_units)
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

      -- Issue #35 Column Thermal Cracking / Reflux Starvation Protection Envelope:
      -- Safe jacket window is [165 °C, 520 °C] standard (460 °C on reflux-cracking cuts without reflux;
      -- 620 °C when active overhead reflux vapor cools the column).
      local cur_t = entity.temperature or 15.0
      local recipe = entity.get_recipe()
      local rname = recipe and recipe.name or nil
      local needs_reflux_cut = (rname == "er-distill-crude-light-bias" or rname == "er-distill-heavy-cut")
      local safe_ceil = has_ref and 620.0 or (needs_reflux_cut and 460.0 or 520.0)
      local deficit = -1.0
      if recipe and cur_t > safe_ceil then
        deficit = math.min(1.0, 0.35 + (cur_t - safe_ceil) / 100.0)
      elseif recipe and cur_t > (safe_ceil - 25.0) and not has_ref then
        deficit = -0.25
      end

      local p_state, derate_mult, p_rec = protection.step_unit(entity, {
        deficit = deficit,
        k_up = 1.0 / 15.0,
        k_down = 0.75 / 12.0,
        reason_key = "distill-overdrive",
        recovery_key = "distill-restore-reflux",
        reason_arg = string.format("%.0f °C", cur_t),
        manage_disable = true
      })

      if p_rec and p_rec.tripped and cur_t > 450.0 then
        -- Column relief vent prevents runaway above safe_ceil + 4 °C without reflux, and cools to 450 °C once refluxed
        local relief_floor = has_ref and 450.0 or (safe_ceil + 4.0)
        if cur_t > relief_floor then
          local cool_step = has_ref and 18.0 or 6.0
          entity.temperature = math.max(relief_floor, cur_t - cool_step)
        end
      end

      local mode_cfg = REFLUX_MODES[rec.reflux_mode] or REFLUX_MODES.balanced
      local base_prod = 0
      local base_speed = 0
      if effective_stages > 0 then
        local reflux_ratio = has_ref and mode_cfg.ratio or 0
        base_prod = math.min(0.50, 0.15 * effective_stages + 0.20 * reflux_ratio)
        base_speed = math.max(-0.50, 0.15 * effective_stages + (has_ref and mode_cfg.speed_mod or 0))
      end
      local eff_speed = (p_state == "derated" and not (p_rec and p_rec.tripped))
        and math.max(energy.MIN_SPEED_BONUS, ((1.0 + base_speed) * derate_mult) - 1.0)
        or base_speed

      if not (p_rec and p_rec.tripped) and (effective_stages > 0 or p_state == "derated") then
        rec.prod_bonus = base_prod
        rec.speed_bonus = eff_speed
        entity.local_effect = {
          productivity = base_prod,
          speed = eff_speed
        }
        rec.had_effect = true
      else
        rec.prod_bonus = (p_rec and p_rec.tripped) and 0 or base_prod
        rec.speed_bonus = (p_rec and p_rec.tripped) and 0 or base_speed
        if rec.had_effect then
          entity.local_effect = nil
          rec.had_effect = false
        end
      end
    end
  end

  -- 4. Industrial Bioreactors (#37 Bio-Industry):
  --    Controlled warm bio-window (25..75 °C via waste heat or regulated heat pipe) -> 2.0x speed & +25% bio-yield;
  --    Cold (<25 °C) -> 0.5x baseline; Overheated (>80 °C) -> deterministic #35 sterilization pause (0 HP damage).
  local pneu = bus and bus.modules and bus.modules.pneumatic
  local grid = bus and bus.grid
  local er_all = er_storage.get()
  for unit, rec in pairs(chem.bioreactors) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      chem.bioreactors[unit] = nil
    else
      local raw_temp = 15.0
      local has_fin_cool = false
      if grid and grid.entity_tile_bounds and grid.get_units_in_rect and er_all and er_all.entities then
        local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
        local near = grid.get_units_in_rect(entity.surface_index, x1 - 1, y1 - 1, x2 + 1, y2 + 1)
        for k = 1, #near do
          local ne_rec = er_all.entities[near[k]]
          local ne = ne_rec and ne_rec.entity
          if ne and ne.valid and ne ~= entity then
            if ne.name == "er-cooling-fin" then
              has_fin_cool = true
            end
            local ok_t, nt = pcall(function() return ne.temperature end)
            if ok_t and type(nt) == "number" and nt > raw_temp then
              raw_temp = nt
            end
          end
        end
      end

      local air = (pneu and pneu.get_entity_airflow and pneu.get_entity_airflow(entity)) or 0.0
      local cryo_cooled = (cryo and cryo.is_entity_cooled and select(1, cryo.is_entity_cooled(entity))) or false
      local cooled = has_fin_cool or cryo_cooled or (air >= 0.25)
      local culture_temp = raw_temp
      if cooled and raw_temp > 25.0 then
        -- Active cooling moderates warm pipes into the biological sweet spot (up to -60% excess heat)
        local cool_frac = (cryo_cooled and 0.65) or (has_fin_cool and 0.50) or math.min(0.55, 0.35 * air)
        culture_temp = 20.0 + (raw_temp - 20.0) * (1.0 - cool_frac)
      end

      rec.culture_temp = culture_temp
      rec.cooled = cooled

      local prev_p = protection.get_state(unit)
      local recipe = entity.get_recipe()
      local deficit = -1.0
      if recipe and culture_temp > 80.0 then
        deficit = math.min(1.0, 0.60 + (culture_temp - 80.0) / 50.0)
      elseif recipe and culture_temp > 75.0 and prev_p and prev_p.tripped then
        deficit = 0.0
      end

      local p_state, derate_mult, p_rec = protection.step_unit(entity, {
        deficit = deficit,
        k_up = 1.0 / 15.0,    -- 15 s overheated (>80 °C) to deterministic sterilization pause
        k_down = 0.75 / 12.0, -- 12 s recovery once culture cools <= 75 °C
        reason_key = "bioreactor-overtemp",
        recovery_key = "bioreactor-cool-culture",
        reason_arg = string.format("%.0f °C", culture_temp),
        manage_disable = true
      })

      if p_rec and p_rec.tripped then
        rec.regime = "overheated"
        rec.speed_mult = 0.0
        rec.prod_bonus = 0.0
        if rec.had_effect then
          entity.local_effect = nil
          rec.had_effect = false
        end
      elseif culture_temp >= 25.0 and culture_temp <= 75.0 then
        rec.regime = "optimal"
        local sm = 2.0 * (derate_mult or 1.0)
        rec.speed_mult = sm
        rec.prod_bonus = 0.25
        entity.local_effect = {
          speed = math.max(energy.MIN_SPEED_BONUS, sm - 1.0),
          productivity = 0.25
        }
        rec.had_effect = true
      elseif culture_temp > 75.0 then
        rec.regime = "warm_warn"
        local sm = 1.0 * (derate_mult or 1.0)
        rec.speed_mult = sm
        rec.prod_bonus = 0.0
        entity.local_effect = { speed = math.max(energy.MIN_SPEED_BONUS, sm - 1.0) }
        rec.had_effect = true
      else
        rec.regime = "cold"
        rec.speed_mult = 0.5
        rec.prod_bonus = 0.0
        entity.local_effect = { speed = -0.50 }
        rec.had_effect = true
      end
    end
  end
end

local S = defines.entity_status
local PORT = { [0] = "↑", [4] = "→", [8] = "↓", [12] = "←" }

-- Recipe input order differs between the stage and the condenser. Mirroring
-- exchanges the side ports without moving the front and rear connections.
local function feed_hint(e, recipe, first, second, T, localised)
  local ordinal = 0
  for _, ing in ipairs(recipe.ingredients) do
    if ing.type == "fluid" then
      ordinal = ordinal + 1
      local port = ordinal == 1 and first or second
      local fluid = ordinal <= e.fluids_count and e.get_fluid(ordinal)
      if not fluid or fluid.name ~= ing.name or fluid.amount < ing.amount then
        local name = localised and prototypes.fluid[ing.name].localised_name or ing.name
        return T("feed-port", "Supply %s through the inlet %s.", name, port)
      elseif ing.name == "er-thermal-coolant" and (fluid.temperature or 15) > 30 then
        return T("lower-coolant", "Supply coolant at 30 °C or below through the inlet %s.", port)
      end
    end
  end
  return T("check-feed", "Check the recipe fluids and inlet temperatures.")
end

local function process_state(e, stage, T, localised)
  local mech = bus.modules.mechanical
  local st = mech and mech.get_crafter_status and mech.get_crafter_status(e) or e.status
  local recipe = e.get_recipe()
  local dir = bus.grid.snap_cardinal(e.direction)
  local front, rear = PORT[dir], PORT[bus.grid.opposite(dir)]
  local side = e.mirroring and bus.grid.rotate_cw(dir) or bus.grid.rotate_ccw(dir)
  local inlet, outlet = PORT[side], PORT[bus.grid.opposite(side)]
  local label, level, tips = nil, "warn", {}

  if st == S.disabled_by_control_behavior then
    label = T("circuit", "Disabled by circuit network")
    tips[1] = T("check-circuit", "Check the enable condition and signal.")
  elseif st == S.frozen then
    label, tips[1] = T("frozen", "Frozen"), T("thaw", "Heat the machine to thaw it.")
  elseif st == S.marked_for_deconstruction then
    label, tips[1] = T("deconstruction", "Marked for deconstruction"), T("cancel-removal", "Cancel deconstruction to resume.")
  elseif st == S.recipe_not_researched then
    label, tips[1] = T("locked", "Recipe locked"), T("unlock", "Research this recipe or choose an unlocked one.")
  elseif not recipe or st == S.no_recipe then
    label, tips[1] = T("no-recipe", "No Recipe"), T("choose-recipe", "Open the machine and select a recipe.")
  elseif st == S.full_output then
    if stage then
      label = T("fraction-full", "Fraction Output Full")
      tips[1] = T("drain-stage", "Route each product to a separate pipe or tank on the outlet side %s.", front)
    else
      label = T("output-full", "Output Full")
      tips[1] = T("condenser-drain", "Return vapor via %s. Drain the by-product via %s.", front, outlet)
    end
  elseif st == S.working then
    level = "ok"
    if stage then
      label = T("working", "Working")
      if not stage.has_reflux and (recipe.name == "er-distill-crude-light-bias" or recipe.name == "er-distill-heavy-cut") then
        tips[1] = T("reflux-tip", "Pipe vapor from a running condenser to the return inlet %s.", rear)
      elseif (stage.chain_size or 1) < 2 then
        tips[1] = T("series-tip", "Pipe a compatible fraction from %s to the next stage. Use up to 4 stages.", front)
      end
    else
      label = T("condensing", "Working (1.0x Standard)")
    end
  else
    if st == S.fluid_ingredient_shortage or st == S.no_input_fluid then
      label = T("missing-fluid", "Missing Feed Fluid")
      tips[1] = feed_hint(e, recipe, stage and inlet or rear, stage and rear or inlet, T, localised)
    elseif st == S.input_fluid_too_hot and not stage then
      label = T("coolant-warm", "Coolant too warm")
      tips[1] = T("lower-coolant", "Supply coolant at 30 °C or below through the inlet %s.", inlet)
    elseif st == S.item_ingredient_shortage then
      label, tips[1] = T("missing-items", "Missing ingredients"), T("supply-items", "Feed the listed items with an inserter.")
    end
    if stage and (st == S.low_temperature or (e.temperature or 15) < MIN_DISTILL_TEMP) then
      if not label then label, level = T("stage-cold", "Low Heat (< 165°C)"), "error" end
      tips[#tips + 1] = T("stage-heat", "Column temperature %s°C < 165°C — connect heat pipe to %s heat ports",
        string.format("%.0f", e.temperature or 15), rear)
    elseif not stage and (e.status == S.no_power or e.status == S.low_power) then
      if not label then
        label = e.status == S.no_power and T("no-power", "No Power") or T("low-power", "Low Power")
        level = e.status == S.no_power and "error" or "warn"
      end
      tips[#tips + 1] = T("condenser-power", "Connect the condenser to a grid supplying 200 kW.")
    end
  end
  return label or T("idle", "Idle"), level, tips, inlet
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-drive")
  local chem = get_chem()

  local st = chem.stages[unit_number]
  if st and st.entity and st.entity.valid then
    local e = st.entity
    local label, level, tips = process_state(e, st, T, localised)
    local bias
    if st.reflux_mode == "low" then
      bias = T("bias-low", "Low 25% (Heavy Bias / Fast)")
    elseif st.reflux_mode == "high" then
      bias = T("bias-high", "High 75% (Light Bias / Max)")
    else
      bias = T("bias-normal", "Balanced 50%")
    end
    local prod = string.format("+%.0f%%", (st.prod_bonus or 0) * 100)
    local speed = string.format("%+.0f%%", (st.speed_bonus or 0) * 100)
    local reflux = st.has_reflux and T("active", "Active") or T("no-reflux", "None")
    return protection.augment_inspector_data(unit_number, {
      title = { "entity-name.er-distillation-stage" },
      domain = "chemistry",
      status_text = localised and level ~= "ok" and label or T("stage-state", "%s (%s prod, %s speed)", label, prod, speed),
      status_level = level,
      metrics = {
        { label = T("temperature", "Temperature"), value = T("min-temperature", "%s (min %s)", energy.format_temp(e.temperature), "165°C") },
        { label = T("stages", "Series Column"), value = T("series", "%s stage(s) (reflux: %s)", tostring(st.chain_size or 1), reflux) },
        { label = T("bias", "Reflux Bias"), value = bias },
        { label = T("bonus", "Separation Bonus"), value = T("bonus-value", "%s productivity, %s speed", prod, speed) }
      },
      bottlenecks = tips,
      actions = {
        { id = "cycle_reflux_bias", caption = T("cycle-bias", "Cycle Reflux Bias (25% / 50% / 75%)") }
      }
    }, localised)
  end

  local cd = chem.condensers[unit_number]
  if cd and cd.entity and cd.entity.valid then
    local e = cd.entity
    local label, level, tips, inlet = process_state(e, nil, T, localised)
    if level == "ok" then
      if cd.chilled then
        label = T("chilled", "Working (2.0x Cryo Chilled!)")
      elseif e.get_recipe().name == "er-condense-reflux-cryo" then
        tips[1] = T("chill-tip", "Supply coolant below 0 °C through %s to double speed.", inlet)
      end
    end
    return {
      title = { "entity-name.er-reflux-condenser" },
      domain = "chemistry",
      status_text = label,
      status_level = level,
      metrics = {
        { label = T("cryo", "Cryo Boost"), value = cd.chilled and T("cryo-on", "ACTIVE 2.0x (%s)", energy.format_temp(cd.coolant_temp))
          or T("cryo-off", "Inactive (1.0x)") },
        { label = T("vapor", "Reflux Vapor Buffered"), value = string.format("%.0f", e.get_fluid_count("er-reflux-vapor") or 0) },
        { label = T("speed", "Effective Speed"), value = string.format("%.2fx", e.crafting_speed or 1.0) }
      },
      bottlenecks = tips
    }
  end

  local bio = chem.bioreactors and chem.bioreactors[unit_number]
  if bio and bio.entity and bio.entity.valid then
    local e = bio.entity
    local ct = bio.culture_temp or 15.0
    local reg = bio.regime or "cold"
    local speed = string.format("%.2fx", e.crafting_speed or (bio.speed_mult or 0.5))
    local prod = string.format("+%.0f%%", (bio.prod_bonus or 0) * 100)
    local label, level, tips = T("idle", "Idle"), "warn", {}
    if e.status == S.working then
      if reg == "optimal" then
        label, level = T("bio-optimal", "Thriving Bio-Window (%s · %s, %s yield)", energy.format_temp(ct), speed, prod), "ok"
      elseif reg == "cold" then
        label, level = T("bio-cold", "Cold Culture (%s · 0.5x)", energy.format_temp(ct)), "warn"
        tips[1] = T("bio-warm-tip", "Place near a Waste Heat Recoverer or mild heat pipe (25–75 °C) for 2.0x speed and +25% yield.")
      else
        label, level = T("bio-warm-warn", "Culture Overheating (%s)", energy.format_temp(ct)), "warn"
        tips[1] = T("bio-cool-tip", "Add a Cooling Fin or airflow to keep culture within 25–75 °C.")
      end
    elseif e.status == S.no_recipe then
      label = T("no-recipe", "No Recipe")
    elseif e.status == S.no_power or e.status == S.low_power then
      label, level = T("no-power", "Low / No Power"), "error"
    elseif e.status == S.full_output then
      label = T("output-full", "Output Full")
    elseif e.status == S.fluid_ingredient_shortage or e.status == S.item_ingredient_shortage or e.status == S.no_ingredients then
      label = T("missing-items", "Missing Inputs")
    end
    return protection.augment_inspector_data(unit_number, {
      title = { "entity-name.er-bioreactor" },
      domain = "chemistry",
      status_text = label,
      status_level = level,
      metrics = {
        { label = T("bio-temp", "Culture Window"), value = string.format("%s (optimal 25–75 °C)", energy.format_temp(ct)) },
        { label = T("speed", "Effective Speed"), value = speed },
        { label = T("bio-yield", "Bio-Yield Bonus"), value = prod }
      },
      bottlenecks = tips
    }, localised)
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
