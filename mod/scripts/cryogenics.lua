-- Engineering Revolution: Domain 7 — Cryogenics & Thermal Exchange Runtime
-- Handles:
--   - er-heat-exchanger:
--       1) Directed multi-stage counter-flow series cascade detection (+40%/stage up to +120% at 4 stages)
--       2) Real-time passive counter-flow heat transfer (Q = m * c * ΔT) when no recipe is set,
--          with shared-segment capacity reservation, zero-loss fluid refund, same-tick dedup, and
--          genuine >midpoint temperature crossover across chained counter-flow stages!
--   - er-heat-pump:
--       1) Thermodynamic balance Q_hot == Q_cold + W_elec (stalls natively via full_output if hot sink blocks)
--       2) Projects live 5-tile cryogenic cooling aura (-80°C) ONLY while actively working on a chilling process
--   - er-cooling-tower:
--       1) Rejects hot coolant / steam to ambient 15°C; airflow boosts speed by +100% * A
--   - Peer API: is_entity_cooled(entity) -> bool, temp_c (spatial-grid accelerated, live pump status)
-- Strictly uses Factorio 2.1 APIs: storage, get_fluid/add_fluid/remove_fluid(index, amount), prototypes.fluid, local_effect.

local er_storage = require("scripts.util.storage")
local energy = require("scripts.util.energy")

local M = {}

local bus = nil

local HEAT_PUMP_AURA_RADIUS = 5.5   -- 5-tile cryo cooling aura around active heat pump
local MAX_COUNTERFLOW_CHAIN = 4     -- up to 4 series stages (+120% speed/efficiency)
local STAGE_BONUS_PER_LINK = 0.40   -- +40% per chained series stage
local SINGLE_STAGE_NTU_EFF = 0.45   -- < 50% per single stage; 2+ chained counterflow stages achieve >midpoint crossover!
local BASE_PASSIVE_FLOW_PER_SEC = 60.0
local MAX_PASSIVE_DT_SEC = 2.0

local FLUID_PROP_CACHE = {}

local function get_cryo()
  return er_storage.ensure().cryogenics
end

local function get_fluid_props(name)
  local cached = FLUID_PROP_CACHE[name]
  if cached then return cached end
  local proto = prototypes and prototypes.fluid and prototypes.fluid[name]
  local props = {
    heat_capacity = (proto and proto.heat_capacity and proto.heat_capacity > 0) and proto.heat_capacity or 1000.0,
    min_temp = (proto and proto.default_temperature) or -100.0,
    max_temp = (proto and proto.max_temperature) or 1000.0
  }
  FLUID_PROP_CACHE[name] = props
  return props
end

-- Collect segment IDs & direct neighbor units for one fluidbox index
local function get_box_links(entity, index)
  local segs = {}
  local units = {}
  if not (entity and entity.valid) or index < 1 or index > (entity.fluids_count or 0) then
    return segs, units
  end
  if entity.has_fluid_segment(index) then
    segs[entity.get_fluid_segment_id(index)] = true
  end
  local nbs = entity.get_fluid_box_neighbours(index)
  if nbs then
    for i = 1, #nbs do
      local nb = nbs[i]
      local ne = nb and nb.entity
      if ne and ne.valid then
        if ne.unit_number then
          units[ne.unit_number] = true
        end
        if nb.index and nb.index >= 1 and nb.index <= (ne.fluids_count or 0) and ne.has_fluid_segment(nb.index) then
          segs[ne.get_fluid_segment_id(nb.index)] = true
        end
      end
    end
  end
  return segs, units
end

local function tables_intersect(a, b)
  for k in pairs(a) do
    if b[k] then return true end
  end
  return false
end

-- Directed counter-flow edge su -> sv (hot stream flows su -> sv, cold stream flows sv -> su):
--   1) Fluid-segment / direct-port counter-flow link:
--      su Hot Out (box 3) -> sv Hot In (box 1) AND sv Cold Out (box 4) -> su Cold In (box 2)
--   2) Exact aligned rotated-port side-by-side placement:
--      du == dv and sv sits +3 tiles along rotate_cw(du) (where su's East ports align directly onto sv's West ports)
local function is_directed_counterflow_edge(su, sv)
  if su.unit == sv.unit then return false end

  local hot_link = tables_intersect(su.out1_segs, sv.in1_segs) or su.out1_units[sv.unit]
  local cold_link = tables_intersect(sv.out2_segs, su.in2_segs) or sv.out2_units[su.unit]
  if hot_link and cold_link then
    return true
  end

  local grid = bus and bus.grid
  local du = grid and grid.snap_cardinal(su.dir) or su.dir
  local dv = grid and grid.snap_cardinal(sv.dir) or sv.dir
  if du == dv and grid and grid.rotate_cw and grid.dir_vector then
    local flow_dir = grid.rotate_cw(du) -- Hot stream flows W -> E in North-facing local frame
    local vec = grid.dir_vector(flow_dir)
    if vec then
      local exp_dx = vec.x * 3.0
      local exp_dy = vec.y * 3.0
      local dx = sv.x - su.x
      local dy = sv.y - su.y
      if math.abs(dx - exp_dx) <= 0.2 and math.abs(dy - exp_dy) <= 0.2 then
        return true
      end
    end
  end

  return false
end

-- Cycle-safe bounded longest simple directed path depth (capped at MAX_COUNTERFLOW_CHAIN)
local function longest_directed_depth(node, edges, visited, depth)
  if depth >= MAX_COUNTERFLOW_CHAIN then
    return MAX_COUNTERFLOW_CHAIN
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
          if best >= MAX_COUNTERFLOW_CHAIN then return MAX_COUNTERFLOW_CHAIN end
        end
      end
    end
  end
  return best
end

-- Helper to read available fluid from an input box OR its directly connected pipe segment
local function read_passive_input(entity, index)
  if index < 1 or index > (entity.fluids_count or 0) then
    return nil, nil, nil, nil
  end
  local f = entity.get_fluid(index)
  if f and f.amount and f.amount > 0.05 then
    return f, "box", nil, nil
  end
  -- Fallback: pull from connected fluid segment if machine has no recipe set and pipe didn't auto-push
  local nbs = entity.get_fluid_box_neighbours(index)
  if nbs then
    for i = 1, #nbs do
      local nb = nbs[i]
      local ne = nb and nb.entity
      if ne and ne.valid and nb.index and nb.index >= 1 and nb.index <= (ne.fluids_count or 0) then
        if ne.has_fluid_segment(nb.index) then
          local sf = ne.get_fluid_segment_fluid(nb.index)
          if sf and sf.amount and sf.amount > 0.05 then
            return sf, "segment", ne, nb.index
          end
        else
          local nf = ne.get_fluid(nb.index)
          if nf and nf.amount and nf.amount > 0.05 then
            return nf, "neighbor_box", ne, nb.index
          end
        end
      end
    end
  end
  return nil, nil, nil, nil
end

local function consume_passive_input(entity, index, amount, src_kind, src_ent, src_idx)
  if src_kind == "box" then
    if index < 1 or index > (entity.fluids_count or 0) then return 0 end
    local removed = entity.remove_fluid(index, amount)
    return removed and removed.amount or 0
  elseif src_kind == "segment" and src_ent and src_ent.valid and src_idx and src_idx <= (src_ent.fluids_count or 0) then
    local removed = src_ent.remove_fluid_segment_fluid(src_idx, amount)
    return removed and removed.amount or 0
  elseif src_kind == "neighbor_box" and src_ent and src_ent.valid and src_idx and src_idx <= (src_ent.fluids_count or 0) then
    local removed = src_ent.remove_fluid(src_idx, amount)
    return removed and removed.amount or 0
  end
  return 0
end

local function refund_passive_input(entity, index, fluid_table, src_kind, src_ent, src_idx)
  if (fluid_table.amount or 0) <= 1e-6 then return end
  if src_kind == "box" then
    if index >= 1 and index <= (entity.fluids_count or 0) then
      entity.add_fluid(index, fluid_table)
    end
  elseif src_kind == "segment" and src_ent and src_ent.valid and src_idx and src_idx <= (src_ent.fluids_count or 0) then
    src_ent.add_fluid_segment_fluid(src_idx, fluid_table)
  elseif src_kind == "neighbor_box" and src_ent and src_ent.valid and src_idx and src_idx <= (src_ent.fluids_count or 0) then
    src_ent.add_fluid(src_idx, fluid_table)
  end
end

local function get_passive_out_space(entity, index, fluid_name)
  if index < 1 or index > (entity.fluids_count or 0) then
    return 0
  end
  local f = entity.get_fluid(index)
  local cap = entity.get_fluid_capacity(index) or 1000
  if not f then
    return cap
  end
  if f.name == fluid_name then
    return math.max(0, cap - (f.amount or 0))
  end
  return 0
end

local function write_passive_output(entity, index, fluid_table)
  local rem = fluid_table.amount or 0
  if rem <= 1e-6 or index < 1 or index > (entity.fluids_count or 0) then return 0 end

  -- Push directly into downstream chained er-heat-exchanger first so zero-pipe chains prime immediately
  local nbs = entity.get_fluid_box_neighbours(index)
  if nbs then
    for i = 1, #nbs do
      local nb = nbs[i]
      local ne = nb and nb.entity
      if ne and ne.valid and nb.index and nb.index >= 1 and nb.index <= (ne.fluids_count or 0) then
        if ne.name == "er-heat-exchanger" then
          local pushed = ne.add_fluid(nb.index, {
            name = fluid_table.name,
            amount = rem,
            temperature = fluid_table.temperature
          })
          rem = rem - (pushed or 0)
          if rem <= 1e-6 then break end
        end
      end
    end
  end

  if rem > 1e-6 then
    local added = entity.add_fluid(index, {
      name = fluid_table.name,
      amount = rem,
      temperature = fluid_table.temperature
    })
    rem = rem - (added or 0)
  end

  if rem > 1e-6 and nbs then
    for i = 1, #nbs do
      local nb = nbs[i]
      local ne = nb and nb.entity
      if ne and ne.valid and nb.index and nb.index >= 1 and nb.index <= (ne.fluids_count or 0) and ne.has_fluid_segment(nb.index) then
        local seg_added = ne.add_fluid_segment_fluid(nb.index, {
          name = fluid_table.name,
          amount = rem,
          temperature = fluid_table.temperature
        })
        rem = rem - (seg_added or 0)
        if rem <= 1e-6 then break end
      end
    end
  end

  return (fluid_table.amount or 0) - math.max(0, rem)
end

-- Returns (local_box_space, seg_space_by_id) so shared output segments can reserve capacity cleanly
local function inspect_downstream_out_space(entity, index, fluid_name)
  if index < 1 or index > (entity.fluids_count or 0) then
    return 0, {}
  end
  local local_space = get_passive_out_space(entity, index, fluid_name)
  local seg_spaces = {}
  local nbs = entity.get_fluid_box_neighbours(index)
  if nbs then
    for i = 1, #nbs do
      local nb = nbs[i]
      local ne = nb and nb.entity
      if ne and ne.valid and nb.index and nb.index >= 1 and nb.index <= (ne.fluids_count or 0) then
        if ne.has_fluid_segment(nb.index) then
          local sid = ne.get_fluid_segment_id(nb.index)
          if not seg_spaces[sid] then
            local sf = ne.get_fluid_segment_fluid(nb.index)
            if (not sf) or sf.name == fluid_name then
              seg_spaces[sid] = math.max(0, (ne.get_fluid_segment_capacity(nb.index) or 0) - (sf and sf.amount or 0))
            else
              seg_spaces[sid] = 0
            end
          end
        elseif ne.name == "er-heat-exchanger" then
          local_space = local_space + get_passive_out_space(ne, nb.index, fluid_name)
        end
      end
    end
  end
  return local_space, seg_spaces
end

local function total_out_space(local_space, seg_spaces, shared_segs)
  local total = local_space
  for sid, sp in pairs(seg_spaces) do
    if shared_segs and shared_segs[sid] then
      total = total + (sp * 0.5)
    else
      total = total + sp
    end
  end
  return total
end

-- Real-time passive counter-flow heat transfer: strictly conserves Q = m * c * ΔT and fluid mass!
-- Fluidbox layout:
--   1 = Hot In (W {-1,-1}),  3 = Hot Out (E {1,-1})
--   2 = Cold In (E {1,1}),   4 = Cold Out (W {-1,1})
local function step_passive_heat_exchange(entity, rec, tick, dt_ticks)
  if (entity.fluids_count or 0) < 4 then
    rec.passive_q_watts = 0
    return
  end

  -- Initialize baseline tick on first sight (no free 0.5s pulse on newly placed exchangers)
  -- and skip duplicate passive exchange when force_sync() is called multiple times on the same tick.
  if rec.last_exchange_tick == nil then
    rec.last_exchange_tick = tick
    return
  end
  local elapsed_ticks = tick - rec.last_exchange_tick
  if elapsed_ticks <= 0 then
    return
  end
  rec.last_exchange_tick = tick
  local dt_sec = math.min(MAX_PASSIVE_DT_SEC, elapsed_ticks / 60.0)

  local hot_in, h_kind, h_ent, h_idx = read_passive_input(entity, 1)
  local cold_in, c_kind, c_ent, c_idx = read_passive_input(entity, 2)

  local chain_mult = 1.0 + STAGE_BONUS_PER_LINK * math.max(0, (rec.chain_size or 1) - 1)
  local max_flow = BASE_PASSIVE_FLOW_PER_SEC * dt_sec * chain_mult

  -- Single-stream pass-through priming: prevents startup deadlock in multi-stage counter-flow chains
  if hot_in and not cold_in then
    local l_h, s_h = inspect_downstream_out_space(entity, 3, hot_in.name)
    local space_h = total_out_space(l_h, s_h, nil)
    local mh = math.min(hot_in.amount, space_h, max_flow)
    if mh > 0.05 then
      local removed = consume_passive_input(entity, 1, mh, h_kind, h_ent, h_idx)
      if removed > 1e-6 then
        local written = write_passive_output(entity, 3, {
          name = hot_in.name,
          amount = removed,
          temperature = hot_in.temperature
        })
        if removed - written > 1e-6 then
          refund_passive_input(entity, 1, {
            name = hot_in.name,
            amount = removed - written,
            temperature = hot_in.temperature
          }, h_kind, h_ent, h_idx)
        end
      end
    end
    rec.passive_q_watts = 0
    return
  elseif cold_in and not hot_in then
    local l_c, s_c = inspect_downstream_out_space(entity, 4, cold_in.name)
    local space_c = total_out_space(l_c, s_c, nil)
    local mc = math.min(cold_in.amount, space_c, max_flow)
    if mc > 0.05 then
      local removed = consume_passive_input(entity, 2, mc, c_kind, c_ent, c_idx)
      if removed > 1e-6 then
        local written = write_passive_output(entity, 4, {
          name = cold_in.name,
          amount = removed,
          temperature = cold_in.temperature
        })
        if removed - written > 1e-6 then
          refund_passive_input(entity, 2, {
            name = cold_in.name,
            amount = removed - written,
            temperature = cold_in.temperature
          }, c_kind, c_ent, c_idx)
        end
      end
    end
    rec.passive_q_watts = 0
    return
  elseif not (hot_in and cold_in) then
    rec.passive_q_watts = 0
    return
  end

  local h_props = get_fluid_props(hot_in.name)
  local c_props = get_fluid_props(cold_in.name)

  local l_hot, segs_hot = inspect_downstream_out_space(entity, 3, hot_in.name)
  local l_cold, segs_cold = inspect_downstream_out_space(entity, 4, cold_in.name)

  -- Reserve shared capacity cleanly when hot and cold outputs share a fluid segment
  local shared_segs = {}
  for sid in pairs(segs_hot) do
    if segs_cold[sid] ~= nil then
      shared_segs[sid] = true
    end
  end

  local space_hot_out = total_out_space(l_hot, segs_hot, shared_segs)
  local space_cold_out = total_out_space(l_cold, segs_cold, shared_segs)

  local m = math.min(hot_in.amount, cold_in.amount, space_hot_out, space_cold_out, max_flow)
  if m <= 0.05 then
    rec.passive_q_watts = 0
    return
  end

  local t_hot_in = hot_in.temperature or h_props.min_temp
  local t_cold_in = cold_in.temperature or c_props.min_temp

  local t_hot_out = t_hot_in
  local t_cold_out = t_cold_in
  local q_transferred = 0

  -- 2nd Law of Thermodynamics: heat flows strictly from Hot -> Cold
  if t_hot_in > t_cold_in + 0.1 then
    local cap_hot = m * h_props.heat_capacity
    local cap_cold = m * c_props.heat_capacity
    local cap_min = math.min(cap_hot, cap_cold)

    -- Single-stage NTU effectiveness ~0.45 (< 50% midpoint);
    -- chaining 2+ counter-flow stages naturally crosses midpoint!
    local q_ideal = SINGLE_STAGE_NTU_EFF * cap_min * (t_hot_in - t_cold_in)

    -- Enforce valid prototype temperature bounds on both streams
    local q_max_hot = math.max(0, cap_hot * (t_hot_in - h_props.min_temp))
    local q_max_cold = math.max(0, cap_cold * (c_props.max_temp - t_cold_in))
    q_transferred = math.min(q_ideal, q_max_hot, q_max_cold)

    t_hot_out = t_hot_in - (q_transferred / cap_hot)
    t_cold_out = t_cold_in + (q_transferred / cap_cold)
  end

  -- Clamp softly for floating-point safety
  if t_hot_out < h_props.min_temp then t_hot_out = h_props.min_temp end
  if t_hot_out > h_props.max_temp then t_hot_out = h_props.max_temp end
  if t_cold_out < c_props.min_temp then t_cold_out = c_props.min_temp end
  if t_cold_out > c_props.max_temp then t_cold_out = c_props.max_temp end

  local mh = consume_passive_input(entity, 1, m, h_kind, h_ent, h_idx)
  local mc = consume_passive_input(entity, 2, m, c_kind, c_ent, c_idx)

  if mh > 1e-6 then
    local written_h = write_passive_output(entity, 3, {
      name = hot_in.name,
      amount = mh,
      temperature = t_hot_out
    })
    if mh - written_h > 1e-6 then
      refund_passive_input(entity, 1, {
        name = hot_in.name,
        amount = mh - written_h,
        temperature = t_hot_in
      }, h_kind, h_ent, h_idx)
    end
  end

  if mc > 1e-6 then
    local written_c = write_passive_output(entity, 4, {
      name = cold_in.name,
      amount = mc,
      temperature = t_cold_out
    })
    if mc - written_c > 1e-6 then
      refund_passive_input(entity, 2, {
        name = cold_in.name,
        amount = mc - written_c,
        temperature = t_cold_in
      }, c_kind, c_ent, c_idx)
    end
  end

  rec.passive_q_watts = q_transferred / math.max(0.01, dt_sec)
  rec.last_hot_in_t = t_hot_in
  rec.last_hot_out_t = t_hot_out
  rec.last_cold_in_t = t_cold_in
  rec.last_cold_out_t = t_cold_out
end

-- Live check whether an er-heat-pump is actively running a sub-zero chilling process.
local function evaluate_live_heat_pump(pe)
  if not (pe and pe.valid) then
    return false, -80.0
  end
  if pe.status ~= defines.entity_status.working then
    return false, -80.0
  end

  -- Verify recipe produces a chilled (< 0°C) fluid OR machine currently holds sub-zero fluid
  local cold_temp = nil
  local fc = pe.fluids_count or 0
  for i = 1, fc do
    local f = pe.get_fluid(i)
    if f and f.amount and f.amount > 0 and f.temperature and f.temperature < 0 then
      if (not cold_temp) or f.temperature < cold_temp then
        cold_temp = f.temperature
      end
    end
  end
  if cold_temp ~= nil then
    return true, cold_temp
  end

  local recipe = pe.get_recipe()
  if recipe and recipe.products then
    for i = 1, #recipe.products do
      local prod = recipe.products[i]
      if prod.type == "fluid" and prod.temperature and prod.temperature < 0 then
        return true, prod.temperature
      end
    end
  end

  return false, 15.0
end

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  er_storage.ensure()
end

function M.on_configuration_changed()
  er_storage.ensure()
  FLUID_PROP_CACHE = {}
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local cryo = get_cryo()
  local unit = entity.unit_number

  if entity.name == "er-heat-exchanger" then
    cryo.exchangers[unit] = {
      entity = entity,
      chain_size = 1,
      bonus = 0,
      had_effect = false,
      passive_q_watts = 0,
      last_exchange_tick = game and game.tick or nil
    }
  elseif entity.name == "er-heat-pump" then
    cryo.pumps[unit] = {
      entity = entity,
      active = false,
      cold_temp = -80,
      hot_temp = 200,
      surface_index = entity.surface_index,
      x = entity.position.x,
      y = entity.position.y
    }
  elseif entity.name == "er-cooling-tower" then
    cryo.towers[unit] = {
      entity = entity,
      airflow = 0,
      boost = 0,
      had_effect = false
    }
  end
end

function M.on_removed(entity, unit_number)
  local cryo = get_cryo()
  cryo.exchangers[unit_number] = nil
  cryo.pumps[unit_number] = nil
  cryo.towers[unit_number] = nil
end

function M.on_rotated(entity)
  -- Topology & chain bonuses refresh cleanly on the 2 Hz cryogenics tick.
end

function M.update(tick, dt_ticks)
  local cryo = get_cryo()
  local pneu = bus and bus.modules and bus.modules.pneumatic
  local milestones = bus and bus.modules and bus.modules.milestones
  local grid = bus and bus.grid

  -- 1. Heat Exchangers: O(N) directed counter-flow series cascade detection + passive heat exchange
  local ex_by_surface = {}
  local in1_seg_map = {} -- [sidx][seg_id] = { unit, ... }

  for unit, rec in pairs(cryo.exchangers) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      cryo.exchangers[unit] = nil
    else
      local sidx = entity.surface_index
      if not ex_by_surface[sidx] then
        ex_by_surface[sidx] = {}
        in1_seg_map[sidx] = {}
      end
      local in1_s, in1_u = get_box_links(entity, 1)
      local in2_s, in2_u = get_box_links(entity, 2)
      local out1_s, out1_u = get_box_links(entity, 3)
      local out2_s, out2_u = get_box_links(entity, 4)

      for sid in pairs(in1_s) do
        local list = in1_seg_map[sidx][sid]
        if not list then
          list = {}
          in1_seg_map[sidx][sid] = list
        end
        list[#list + 1] = unit
      end

      ex_by_surface[sidx][unit] = {
        unit = unit,
        rec = rec,
        entity = entity,
        x = entity.position.x,
        y = entity.position.y,
        dir = entity.direction,
        in1_segs = in1_s, in1_units = in1_u,
        in2_segs = in2_s, in2_units = in2_u,
        out1_segs = out1_s, out1_units = out1_u,
        out2_segs = out2_s, out2_units = out2_u
      }
    end
  end

  for sidx, ex_map in pairs(ex_by_surface) do
    local unit_list = {}
    local out_edges = {} -- directed u -> v (hot flows u -> v, cold flows v -> u)
    local in_edges = {}
    for u in pairs(ex_map) do
      unit_list[#unit_list + 1] = u
      out_edges[u] = {}
      in_edges[u] = {}
    end
    table.sort(unit_list)

    local seg_in1 = in1_seg_map[sidx]
    for i = 1, #unit_list do
      local u = unit_list[i]
      local su = ex_map[u]
      local candidates = {}

      -- Candidate downstream exchangers via Hot Out fluid segment or direct port
      for sid in pairs(su.out1_segs) do
        local list = seg_in1[sid]
        if list then
          for k = 1, #list do
            candidates[list[k]] = true
          end
        end
      end
      for v in pairs(su.out1_units) do
        if ex_map[v] then candidates[v] = true end
      end

      -- Candidate side-by-side aligned exchanger via spatial grid (O(1) local rect!)
      if grid and grid.get_units_in_rect then
        local cx, cy = math.floor(su.x), math.floor(su.y)
        local near = grid.get_units_in_rect(sidx, cx - 4, cy - 4, cx + 4, cy + 4)
        for k = 1, #near do
          local v = near[k]
          if v ~= u and ex_map[v] then
            candidates[v] = true
          end
        end
      end

      for v in pairs(candidates) do
        local sv = ex_map[v]
        if sv and is_directed_counterflow_edge(su, sv) then
          out_edges[u][v] = true
          in_edges[v][u] = true
        end
      end
    end

    -- Compute weakly connected component size to cap cyclic cascade depth strictly <= #comp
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
          for nxt in pairs(out_edges[cur]) do
            if not visited_comp[nxt] then
              visited_comp[nxt] = true
              queue[#queue + 1] = nxt
            end
          end
          for prev in pairs(in_edges[cur]) do
            if not visited_comp[prev] then
              visited_comp[prev] = true
              queue[#queue + 1] = prev
            end
          end
        end
        local csz = #comp
        for k = 1, csz do
          comp_size[comp[k]] = csz
        end
      end
    end

    -- Compute exact directed series cascade depth per exchanger (parallel branches never inflate depth!)
    for i = 1, #unit_list do
      local u = unit_list[i]
      local su = ex_map[u]
      local rec = su.rec
      local entity = su.entity

      local vis_in = { [u] = true }
      local vis_out = { [u] = true }
      local d_in = longest_directed_depth(u, in_edges, vis_in, 1)
      local d_out = longest_directed_depth(u, out_edges, vis_out, 1)
      local chain_size = math.min(MAX_COUNTERFLOW_CHAIN, comp_size[u] or 1, d_in + d_out - 1)
      local bonus = STAGE_BONUS_PER_LINK * math.max(0, chain_size - 1)

      rec.chain_size = chain_size
      rec.bonus = bonus

      if bonus > 0.001 then
        entity.local_effect = { speed = bonus }
        rec.had_effect = true
        if milestones and milestones.trigger then
          milestones.trigger(entity.force, "counterflow_exchanger_chain")
        end
      elseif rec.had_effect then
        entity.local_effect = nil
        rec.had_effect = false
      end

      -- Passive real-time counter-flow transfer when no crafting recipe is set
      if entity.get_recipe() == nil then
        step_passive_heat_exchange(entity, rec, tick, dt_ticks)
      else
        rec.passive_q_watts = 0
        rec.last_exchange_tick = tick
      end
    end
  end

  -- 2. Heat Pumps: track live status & temperatures safely across dynamic fluids_count
  for unit, rec in pairs(cryo.pumps) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      cryo.pumps[unit] = nil
    else
      local is_chilling, live_cold = evaluate_live_heat_pump(entity)
      rec.active = is_chilling
      rec.surface_index = entity.surface_index
      rec.x = entity.position.x
      rec.y = entity.position.y

      local fc = entity.fluids_count or 0
      local min_t, max_t = nil, nil
      for i = 1, fc do
        local f = entity.get_fluid(i)
        if f and f.amount and f.amount > 0 and f.temperature then
          if (not min_t) or f.temperature < min_t then min_t = f.temperature end
          if (not max_t) or f.temperature > max_t then max_t = f.temperature end
        end
      end
      rec.cold_temp = (min_t and min_t < 0) and min_t or live_cold
      rec.hot_temp = (max_t and max_t > 15) and max_t or 200.0
    end
  end

  -- 3. Cooling Towers: airflow boost (+100% speed per unit airflow!)
  for unit, rec in pairs(cryo.towers) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      cryo.towers[unit] = nil
    else
      local airflow = 0
      if pneu and pneu.get_entity_airflow then
        airflow = pneu.get_entity_airflow(entity) or 0
      end
      rec.airflow = airflow

      if airflow > 0.01 then
        local boost = math.min(2.5, 1.0 * airflow)
        rec.boost = boost
        entity.local_effect = { speed = boost }
        rec.had_effect = true
      else
        rec.boost = 0
        if rec.had_effect then
          entity.local_effect = nil
          rec.had_effect = false
        end
      end
    end
  end
end

-- ============================================================================
-- Peer API: cryogenics.is_entity_cooled(entity) -> bool, temp_c
-- Used by electromagnetism (er-superconducting-coil), optics (er-laser-emitter),
-- and chemistry (er-reflux-condenser).
-- Priority:
--   1. Entity holds chilled er-thermal-coolant (< 0°C) in any fluidbox
--   2. Entity sits inside a LIVE actively chilling er-heat-pump 5-tile aura (-80°C)
--   3. Entity is adjacent (within 2 tiles) to a low-temp er-cooling-fin (< 60°C)
-- ============================================================================
function M.is_entity_cooled(entity)
  if not (entity and entity.valid) then
    return false, 15.0
  end

  -- 1. Check entity's own fluidboxes for chilled er-thermal-coolant (< 0°C)
  local fcount = entity.fluids_count or 0
  for i = 1, fcount do
    local f = entity.get_fluid(i)
    if f and f.name == "er-thermal-coolant" and f.amount and f.amount > 0.05 and (f.temperature or 15) < 0 then
      return true, f.temperature
    end
  end

  -- 2. Check nearby er-heat-pump entities via spatial grid with LIVE working & chilling check
  local sidx = entity.surface_index
  local pos = entity.position
  local grid = bus and bus.grid
  local er = er_storage.get()
  local best_cryo_temp = nil

  if grid and grid.get_units_in_rect then
    local rx = math.ceil(HEAT_PUMP_AURA_RADIUS) + 2
    local cx, cy = math.floor(pos.x), math.floor(pos.y)
    local units = grid.get_units_in_rect(sidx, cx - rx, cy - rx, cx + rx, cy + rx)
    for i = 1, #units do
      local erec = er.entities[units[i]]
      if erec and erec.name == "er-heat-pump" and erec.entity and erec.entity.valid then
        local pe = erec.entity
        local dx = math.abs(pos.x - pe.position.x)
        local dy = math.abs(pos.y - pe.position.y)
        if dx <= HEAT_PUMP_AURA_RADIUS and dy <= HEAT_PUMP_AURA_RADIUS then
          local is_chilling, t = evaluate_live_heat_pump(pe)
          if is_chilling then
            if (not best_cryo_temp) or t < best_cryo_temp then
              best_cryo_temp = t
            end
          end
        end
      end
    end
  end

  if best_cryo_temp ~= nil then
    return true, best_cryo_temp
  end

  -- 3. Check adjacent er-cooling-fin at low temperature (< 60°C) via spatial grid
  if grid and grid.entity_tile_bounds and grid.get_units_in_rect then
    local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
    local units = grid.get_units_in_rect(sidx, x1 - 2, y1 - 2, x2 + 2, y2 + 2)
    local best_fin_temp = nil
    for i = 1, #units do
      local erec = er.entities[units[i]]
      if erec and erec.name == "er-cooling-fin" and erec.entity and erec.entity.valid then
        local ft = erec.entity.temperature or 15.0
        if ft < 60.0 then
          if (not best_fin_temp) or ft < best_fin_temp then
            best_fin_temp = ft
          end
        end
      end
    end
    if best_fin_temp ~= nil then
      return true, best_fin_temp
    end
  end

  return false, 15.0
end

function M.get_inspector_data(unit_number)
  local cryo = get_cryo()

  -- Heat Exchanger
  local ex = cryo.exchangers[unit_number]
  if ex and ex.entity and ex.entity.valid then
    local e = ex.entity
    local recipe = e.get_recipe()
    local chain = ex.chain_size or 1
    local bonus = ex.bonus or 0
    local mode_str = recipe and ("Recipe: " .. recipe.name) or "Passive Counter-Flow (No Recipe)"
    local st_text = string.format("%s (%d-stage, +%.0f%%)", recipe and "Active" or "Passive", chain, bonus * 100)

    local metrics = {
      { label = "Mode", value = mode_str },
      { label = "Counter-Flow Series", value = string.format("%d stage(s) (+%.0f%% efficiency)", chain, bonus * 100) }
    }
    if not recipe then
      metrics[#metrics + 1] = { label = "Passive Heat Transfer", value = energy.format_watts(ex.passive_q_watts or 0) }
      if ex.last_hot_in_t and ex.last_hot_out_t then
        metrics[#metrics + 1] = {
          label = "Hot Stream (W->E)",
          value = string.format("%.1f°C -> %.1f°C", ex.last_hot_in_t, ex.last_hot_out_t)
        }
      end
      if ex.last_cold_in_t and ex.last_cold_out_t then
        metrics[#metrics + 1] = {
          label = "Cold Stream (E->W)",
          value = string.format("%.1f°C -> %.1f°C", ex.last_cold_in_t, ex.last_cold_out_t)
        }
      end
    else
      metrics[#metrics + 1] = { label = "Effective Speed", value = string.format("%.2fx", e.crafting_speed or 1.0) }
    end

    local bottlenecks = {}
    if chain < 2 then
      bottlenecks[#bottlenecks + 1] = "Tip: chain 2–4 Heat Exchangers side-by-side in counter-flow for up to +120% efficiency and >midpoint crossover!"
    end

    return {
      title = { "entity-name.er-heat-exchanger" },
      domain = "cryogenics",
      status_text = st_text,
      status_level = "ok",
      metrics = metrics,
      bottlenecks = bottlenecks
    }
  end

  -- Heat Pump
  local hp = cryo.pumps[unit_number]
  if hp and hp.entity and hp.entity.valid then
    local e = hp.entity
    local is_chilling, live_cold = evaluate_live_heat_pump(e)
    local q_cold, q_hot = energy.heat_pump_balance(1e6)
    local st_text = "Idle"
    local level = "warn"
    if e.status == defines.entity_status.working then
      st_text = is_chilling and "Working (5-tile Cryo Aura Active)" or "Working (Non-Chilling Recipe)"
      level = "ok"
    elseif e.status == defines.entity_status.full_output then
      st_text = "STALLED — Hot Output Blocked!"
      level = "error"
    elseif e.status == defines.entity_status.no_power or e.status == defines.entity_status.low_power then
      st_text = "Low / No Power (1 MW)"
      level = "error"
    elseif e.status == defines.entity_status.fluid_ingredient_shortage then
      st_text = "Missing Coolant / Water Input"
      level = "warn"
    end

    local bottlenecks = {}
    if e.status == defines.entity_status.full_output then
      bottlenecks[#bottlenecks + 1] = "Hot-side output full (Q_hot = Q_cold + W)! Connect a Cooling Tower or industrial heat consumer to reject waste heat."
    elseif e.status == defines.entity_status.no_recipe then
      bottlenecks[#bottlenecks + 1] = "Select a Heat Pump chilling recipe to generate -80°C coolant and activate the 5-tile cryo aura."
    end

    return {
      title = { "entity-name.er-heat-pump" },
      domain = "cryogenics",
      status_text = st_text,
      status_level = level,
      metrics = {
        { label = "Thermodynamic Balance", value = string.format("Qc %s + W 1.0 MW = Qh %s", energy.format_watts(q_cold), energy.format_watts(q_hot)) },
        { label = "Cryo Aura (5 tiles)", value = is_chilling and string.format("ACTIVE (%s)", energy.format_temp(live_cold)) or "Inactive" },
        { label = "Hot Reject Temp", value = energy.format_temp(hp.hot_temp) }
      },
      bottlenecks = bottlenecks
    }
  end

  -- Cooling Tower
  local ct = cryo.towers[unit_number]
  if ct and ct.entity and ct.entity.valid then
    local e = ct.entity
    local airflow = ct.airflow or 0
    local boost = ct.boost or 0
    local level = (e.status == defines.entity_status.working) and "ok" or "warn"
    local st_text = (e.status == defines.entity_status.working)
      and string.format("Rejecting Heat (%.2fx)", e.crafting_speed or (1.0 + boost))
      or "Idle"
    if e.status == defines.entity_status.no_power then
      st_text = "No Power"
      level = "error"
    end

    local bottlenecks = {}
    if airflow <= 0.01 then
      bottlenecks[#bottlenecks + 1] = "Tip: aim a Blower or Electric Fan at this Cooling Tower for +100% cooling speed per unit airflow!"
    end

    return {
      title = { "entity-name.er-cooling-tower" },
      domain = "cryogenics",
      status_text = st_text,
      status_level = level,
      metrics = {
        { label = "Airflow Boost", value = string.format("%.2f (+%.0f%% speed)", airflow, boost * 100) },
        { label = "Effective Speed", value = string.format("%.2fx", e.crafting_speed or (1.0 + boost)) }
      },
      bottlenecks = bottlenecks
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  local pos = entity.position

  if entity.name == "er-heat-pump" then
    return {
      {
        type = "rectangle",
        left_top = { pos.x - HEAT_PUMP_AURA_RADIUS, pos.y - HEAT_PUMP_AURA_RADIUS },
        right_bottom = { pos.x + HEAT_PUMP_AURA_RADIUS, pos.y + HEAT_PUMP_AURA_RADIUS },
        color = { r = 0.25, g = 0.90, b = 1.00, a = 0.65 },
        width = 2
      }
    }
  elseif entity.name == "er-heat-exchanger" then
    local grid = bus and bus.grid
    local h1x, h1y = -1.2, -1.0
    local h2x, h2y =  1.2, -1.0
    local c1x, c1y =  1.2,  1.0
    local c2x, c2y = -1.2,  1.0
    if grid and grid.rotate_offset then
      h1x, h1y = grid.rotate_offset(h1x, h1y, entity.direction)
      h2x, h2y = grid.rotate_offset(h2x, h2y, entity.direction)
      c1x, c1y = grid.rotate_offset(c1x, c1y, entity.direction)
      c2x, c2y = grid.rotate_offset(c2x, c2y, entity.direction)
    end
    return {
      {
        type = "line",
        from = { pos.x + h1x, pos.y + h1y },
        to = { pos.x + h2x, pos.y + h2y },
        color = { r = 1.0, g = 0.35, b = 0.15, a = 0.9 },
        width = 3
      },
      {
        type = "line",
        from = { pos.x + c1x, pos.y + c1y },
        to = { pos.x + c2x, pos.y + c2y },
        color = { r = 0.20, g = 0.85, b = 1.0, a = 0.9 },
        width = 3
      }
    }
  end

  return nil
end

return M
