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
local inspect = require("scripts.util.inspector")
local fmods = require("scripts.util.facility_modules")
local protection = require("scripts.util.protection")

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
  local cryo = er_storage.ensure().cryogenics
  if type(cryo.fusion_reactors) ~= "table" then cryo.fusion_reactors = {} end
  return cryo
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
    rec.passive_issue = "inputs"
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
    rec.passive_issue = space_h <= 0.05 and "hot_full" or "cold_in"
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
    rec.passive_issue = space_c <= 0.05 and "cold_full" or "hot_in"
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
    rec.passive_issue = "inputs"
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
    rec.passive_issue = space_hot_out <= 0.05 and "hot_full" or "cold_full"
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

  rec.passive_issue = q_transferred <= 0 and "temperature" or nil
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
  elseif entity.name == "er-fusion-reactor" then
    cryo.fusion_reactors[unit] = {
      entity = entity,
      was_running = false,
      cryo_temp = 15.0,
      hot_amt = 0.0,
      had_effect = false
    }
  end
end

function M.on_removed(entity, unit_number)
  local cryo = get_cryo()
  cryo.exchangers[unit_number] = nil
  cryo.pumps[unit_number] = nil
  cryo.towers[unit_number] = nil
  cryo.fusion_reactors[unit_number] = nil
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
        rec.passive_issue = nil
        rec.passive_q_watts = 0
        rec.last_exchange_tick = tick
      end
    end
  end

  -- 2. Heat Pumps: track live status, sub-zero insulation jacket bonus, temperatures & Issue #35 protection envelope
  for unit, rec in pairs(cryo.pumps) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      cryo.pumps[unit] = nil
    else
      local fx = fmods.get_effects(entity, unit)
      local n_insul = fx.by_name["er-mod-thermal-insulation"] or 0
      local insul_speed = (n_insul > 0) and (0.15 * n_insul) or 0.0

      local fc = entity.fluids_count or 0
      local recipe = entity.get_recipe()
      local hot_amt = 0.0
      local cold_amt = 0.0
      if recipe and fc >= 3 then
        local hot_f = entity.get_fluid(fc)
        if hot_f and (hot_f.temperature or 15.0) > 25.0 then
          hot_amt = hot_f.amount or 0.0
        end
        local cold_f = entity.get_fluid(fc - 1)
        if cold_f and (cold_f.temperature or 15.0) <= 0.0 then
          cold_amt = cold_f.amount or 0.0
        end
      end

      -- Factorio 2.0 assembler output buffer stalls (`full_output`) at ~2x batch (40 units for 20-unit hot reject).
      local hot_fill = math.min(1.0, hot_amt / 40.0)
      local hot_blocked_stall = (entity.status == defines.entity_status.full_output)
        and (hot_amt >= 19.5)
        and (hot_amt >= cold_amt - 0.5)
      if hot_blocked_stall and hot_fill < 0.95 then
        hot_fill = 0.95
      end

      local prev_p = protection.get_state(unit)
      local deficit = -1.0
      if recipe and (hot_blocked_stall or hot_fill >= 0.90) then
        deficit = 1.0
      elseif recipe and (prev_p and prev_p.tripped) and hot_amt >= 28.0 then
        -- Keep trip latched while trapped hot rejection fluid has not yet been drained (< 70% of stall buffer)
        deficit = 0.25
      elseif recipe and hot_fill >= 0.70 then
        deficit = -0.25
      end

      local p_state, derate_mult, p_rec = protection.step_unit(entity, {
        deficit = deficit,
        k_up = 1.0 / 15.0,    -- 15 s sustained hot-rejection block to protective trip
        k_down = 0.75 / 12.0, -- 12 s deterministic recovery once Cooling Tower drains hot buffer < 70%
        reason_key = "heat-pump-saturated",
        recovery_key = "heat-pump-drain-hot",
        reason_arg = string.format("%.0f%%", hot_fill * 100.0),
        manage_disable = true
      })

      if p_state == "derated" and not (p_rec and p_rec.tripped) then
        local total_speed = math.max(energy.MIN_SPEED_BONUS, ((1.0 + insul_speed) * derate_mult) - 1.0)
        entity.local_effect = { speed = total_speed }
        rec.had_local_effect = true
      elseif insul_speed > 0 then
        entity.local_effect = { speed = insul_speed }
        rec.had_local_effect = true
      elseif rec.had_local_effect or rec.had_derate or rec.had_insul_effect then
        entity.local_effect = nil
        rec.had_local_effect = false
        rec.had_derate = false
        rec.had_insul_effect = false
      end

      local is_chilling, live_cold = false, 15.0
      if not (p_rec and p_rec.tripped) then
        is_chilling, live_cold = evaluate_live_heat_pump(entity)
      end
      rec.active = is_chilling
      rec.surface_index = entity.surface_index
      rec.x = entity.position.x
      rec.y = entity.position.y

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

  -- 4. Cryogenic Fusion Reactors (#36): deterministic #35 confinement protection on cryo loss,
  --    hot-coolant return blockage, or electric confinement brownout (0 HP loss, auto-recovers).
  for unit, rec in pairs(cryo.fusion_reactors) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      cryo.fusion_reactors[unit] = nil
    else
      local recipe = entity.get_recipe()
      local fc = entity.fluids_count or 0
      local cryo_in = (fc >= 3) and entity.get_fluid(3) or nil
      local hot_out = (fc >= 5) and entity.get_fluid(5) or nil
      local cryo_ok = (cryo_in ~= nil and (cryo_in.amount or 0) >= 5.0 and (cryo_in.temperature or 15.0) <= -20.0)
      local hot_amt = (hot_out and hot_out.amount) or 0.0
      rec.cryo_temp = (cryo_in and cryo_in.temperature) or 15.0
      rec.hot_amt = hot_amt

      local buf = entity.electric_buffer_size or 0
      local eratio = (buf > 0) and math.max(0.0, math.min(1.0, (entity.energy or 0) / buf)) or 1.0
      local hot_blocked = (entity.status == defines.entity_status.full_output and hot_amt >= 19.5) or (hot_amt >= 36.0)
      if entity.status == defines.entity_status.working or entity.is_crafting() then
        rec.was_running = true
      elseif not recipe then
        rec.was_running = false
      end

      local prev_p = protection.get_state(unit)
      local engaged = rec.was_running or (prev_p and ((prev_p.u or 0) > 0.001 or prev_p.tripped))
      local deficit = -1.0
      local reason_arg = nil
      if recipe and engaged then
        if hot_blocked then
          deficit = 1.0
          reason_arg = string.format("hot %.0f/40", hot_amt)
        elseif not cryo_ok then
          deficit = 1.0
          reason_arg = cryo_in and string.format("cryo %.0f °C", cryo_in.temperature or 15.0) or "no cryo"
        elseif eratio < 0.85 then
          deficit = math.min(1.0, math.max(0.65, (0.95 - eratio) / 0.50))
          reason_arg = string.format("%.0f%% MW", eratio * 100.0)
        elseif prev_p and prev_p.tripped and (hot_amt >= 28.0 or eratio < 0.95) then
          deficit = 0.20
        end
      end

      local p_state, derate_mult, p_rec = protection.step_unit(entity, {
        deficit = deficit,
        k_up = 1.0 / 15.0,    -- 15 s sustained confinement fault to safe quench trip
        k_down = 0.75 / 12.0, -- 12 s deterministic recovery once cryo <= -20 °C & return cleared
        reason_key = "fusion-quench",
        recovery_key = "fusion-restore-cryo",
        reason_arg = reason_arg,
        manage_disable = true
      })

      if p_state == "derated" and not (p_rec and p_rec.tripped) then
        entity.local_effect = { speed = math.max(energy.MIN_SPEED_BONUS, derate_mult - 1.0) }
        rec.had_effect = true
      elseif rec.had_effect then
        entity.local_effect = nil
        rec.had_effect = false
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

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-advanced")
  local S = defines.entity_status
  local cryo = get_cryo()

  -- Heat Exchanger
  local ex = cryo.exchangers[unit_number]
  if ex and ex.entity and ex.entity.valid then
    local e = ex.entity
    local recipe = e.get_recipe()
    local chain = ex.chain_size or 1
    local stages = tostring(chain)
    local bonus = string.format("+%.0f%%", (ex.bonus or 0) * 100)
    local mode_str = recipe and T("cr-recipe", "Recipe: %s", localised and recipe.localised_name or recipe.name)
      or T("cr-passive-mode", "Passive Counter-Flow (No Recipe)")
    local metrics = {
      { label = T("cr-mode", "Mode"), value = mode_str },
      { label = T("cr-series", "Counter-Flow Series"), value = T("cr-bonus", "%s stage(s) (%s efficiency)", stages, bonus) }
    }
    local st_text, level = T("paused", "Paused"), "warn"
    local bottlenecks = {}
    if not recipe then
      local watts = ex.passive_q_watts or 0
      metrics[#metrics + 1] = { label = T("cr-transfer", "Passive Heat Transfer"), value = energy.format_watts(watts) }
      if ex.last_hot_in_t and ex.last_hot_out_t then
        metrics[#metrics + 1] = {
          label = T("cr-hot", "Hot Stream (W->E)"),
          value = string.format("%.1f°C -> %.1f°C", ex.last_hot_in_t, ex.last_hot_out_t)
        }
      end
      if ex.last_cold_in_t and ex.last_cold_out_t then
        metrics[#metrics + 1] = {
          label = T("cr-cold", "Cold Stream (E->W)"),
          value = string.format("%.1f°C -> %.1f°C", ex.last_cold_in_t, ex.last_cold_out_t)
        }
      end
      -- A recipe-less exchanger is simulated by the script, so native no_recipe
      -- says nothing about flow. Use the same sample as the heat-transfer metric.
      local issue = ex.passive_issue
      if watts > 0 then
        st_text, level = T("cr-passive", "Passive (%s-stage, %s)", stages, bonus), "ok"
      elseif issue == "hot_full" or issue == "cold_full" then
        st_text = issue == "hot_full" and T("cr-hot-full", "Hot outlet blocked") or T("cr-cold-full", "Cold outlet blocked")
        bottlenecks[1] = T("cr-drain", "Drain both outlets and check for incompatible fluids.")
      elseif issue == "temperature" then
        st_text = T("cr-no-transfer", "No heat transfer")
        bottlenecks[1] = T("cr-gradient", "Check the flow direction and inlet temperatures.")
      else
        st_text = issue == "hot_in" and T("cr-hot-in", "Waiting for hot input")
          or issue == "cold_in" and T("cr-cold-in", "Waiting for cold input")
          or T("cr-flows", "Waiting for both streams")
        bottlenecks[1] = T("cr-feed", "Feed both inlets in opposite directions.")
      end
    else
      metrics[#metrics + 1] = { label = T("speed", "Effective Speed"), value = string.format("%.2fx", e.crafting_speed or 1.0) }
      if e.status == S.working then
        st_text, level = T("cr-active", "Active (%s-stage, %s)", stages, bonus), "ok"
      elseif e.status == S.full_output then
        st_text = T("cr-full", "Fluid output blocked")
        bottlenecks[1] = T("cr-drain", "Drain both outlets and check for incompatible fluids.")
      elseif e.status == S.fluid_ingredient_shortage or e.status == S.no_ingredients then
        st_text = T("fluid-shortage", "Missing input fluid")
        bottlenecks[1] = T("cr-feed-recipe", "Supply 165°C steam and 15°C coolant.")
      elseif e.status == S.recipe_not_researched then
        st_text = T("recipe-locked", "Recipe not researched")
      elseif e.status == S.disabled_by_control_behavior then
        st_text = T("circuit-off", "Disabled by circuit")
      end
    end

    if chain < 2 and level == "ok" then
      bottlenecks[1] = T("cr-chain", "Tip: chain 2–4 Heat Exchangers side-by-side in counter-flow for up to +120% efficiency and >midpoint crossover!")
    end

    return {
      title = { "entity-name.er-heat-exchanger" },
      domain = "cryogenics",
      status_text = st_text,
      status_level = level,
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
    local st_text, level = T("paused", "Paused"), "warn"
    local bottlenecks = {}
    if e.status == S.working then
      st_text = is_chilling and T("cr-pumping", "Working (5-tile Cryo Aura Active)")
        or T("cr-non-chilling", "Working (Non-Chilling Recipe)")
      level = "ok"
    elseif e.status == S.full_output then
      st_text, level = T("cr-stalled", "STALLED — Hot Output Blocked!"), "error"
      bottlenecks[1] = T("cr-pump-drain", "Drain both outputs and connect a Cooling Tower or industrial heat consumer.")
    elseif e.status == S.no_power or e.status == S.low_power then
      st_text, level = T("cr-power", "Low / No Power (1 MW)"), "error"
    elseif e.status == S.fluid_ingredient_shortage or e.status == S.no_ingredients then
      local recipe = e.get_recipe()
      if localised and recipe and recipe.name == "er-heat-pump-chill" then
        st_text = T("cr-coolant-input", "Needs 15°C coolant")
      else
        st_text = T("cr-pump-input", "Missing Coolant / Water Input")
        bottlenecks[1] = T("cr-pump-feed", "Supply 15°C coolant. Steam production also needs water.")
      end
    elseif e.status == S.no_recipe then
      st_text = T("select-recipe", "Select recipe")
      bottlenecks[1] = T("cr-choose", "Select a Heat Pump chilling recipe to generate -80°C coolant and activate the 5-tile cryo aura.")
    elseif e.status == S.recipe_not_researched then
      st_text = T("recipe-locked", "Recipe not researched")
    elseif e.status == S.disabled_by_control_behavior then
      st_text = T("circuit-off", "Disabled by circuit")
    end

    local hot_label = T("cr-reject", "Hot Reject Temp")
    local hot_value = energy.format_temp(hp.hot_temp)
    if localised then
      -- Both pump recipes put the hot stream last (box 3 or 4). The legacy
      -- remote value defaults to 200°C even with an empty steam outlet.
      local count = e.fluids_count or 0
      local hot = count >= 3 and e.get_fluid(count)
      if hot and hot.amount > 0 then
        hot_value = energy.format_temp(hot.temperature)
      else
        hot_value = T("cr-empty", "No fluid")
        local recipe = e.get_recipe()
        for _, product in ipairs(recipe and recipe.products or {}) do
          if product.type == "fluid" and (product.temperature or 0) > 15 then
            hot_label = T("cr-hot-target", "Hot-side target")
            hot_value = energy.format_temp(product.temperature)
            break
          end
        end
      end
    end

    return protection.augment_inspector_data(unit_number, {
      title = { "entity-name.er-heat-pump" },
      domain = "cryogenics",
      status_text = st_text,
      status_level = level,
      metrics = {
        { label = T("cr-balance", "Thermodynamic Balance"),
          value = T("cr-heat", "Qc %s + W 1.0 MW = Qh %s", energy.format_watts(q_cold), energy.format_watts(q_hot)) },
        { label = T("cr-aura", "Cryo Aura (5 tiles)"), value = is_chilling
          and T("cr-cooled", "ACTIVE (%s)", energy.format_temp(live_cold)) or T("cr-inactive", "Inactive") },
        { label = hot_label, value = hot_value }
      },
      bottlenecks = bottlenecks
    }, localised)
  end

  -- Cooling Tower
  local ct = cryo.towers[unit_number]
  if ct and ct.entity and ct.entity.valid then
    local e = ct.entity
    local airflow = ct.airflow or 0
    local boost = ct.boost or 0
    local speed = string.format("%.2fx", e.crafting_speed or (1.0 + boost))
    local st_text, level = T("paused", "Paused"), "warn"
    local bottlenecks = {}
    if e.status == S.working then
      st_text, level = T("cr-tower", "Rejecting Heat (%s)", speed), "ok"
      if airflow <= 0.01 then
        bottlenecks[1] = T("cr-fans", "Tip: aim a Blower or Electric Fan at this Cooling Tower for +100% cooling speed per unit airflow!")
      end
    elseif e.status == S.full_output then
      st_text = T("cr-full", "Fluid output blocked")
      bottlenecks[1] = T("cr-tower-drain", "Drain the cooled fluid from the outlet.")
    elseif e.status == S.no_power or e.status == S.low_power then
      st_text = e.status == S.no_power and T("no-power", "No Power") or T("low-power", "Low Power")
      level = "error"
      bottlenecks[1] = T("cr-tower-power", "Supply 150 kW to the cooling tower.")
    elseif e.status == S.no_recipe then
      st_text = T("select-recipe", "Select recipe")
    elseif e.status == S.fluid_ingredient_shortage or e.status == S.no_ingredients then
      st_text = T("fluid-shortage", "Missing input fluid")
      bottlenecks[1] = T("cr-tower-feed", "Supply steam or coolant at 40°C or above, as the recipe requires.")
    elseif e.status == S.recipe_not_researched then
      st_text = T("recipe-locked", "Recipe not researched")
    elseif e.status == S.disabled_by_control_behavior then
      st_text = T("circuit-off", "Disabled by circuit")
    end

    return {
      title = { "entity-name.er-cooling-tower" },
      domain = "cryogenics",
      status_text = st_text,
      status_level = level,
      metrics = {
        { label = T("cr-airflow", "Airflow Boost"), value = T("cr-air-bonus", "%s (%s speed)",
          string.format("%.2f", airflow), string.format("+%.0f%%", boost * 100)) },
        { label = T("speed", "Effective Speed"), value = speed }
      },
      bottlenecks = bottlenecks
    }
  end

  -- Cryogenic Fusion Reactor (#36)
  local fr = cryo.fusion_reactors and cryo.fusion_reactors[unit_number]
  if fr and fr.entity and fr.entity.valid then
    local e = fr.entity
    local fc = e.fluids_count or 0
    local cryo_in = (fc >= 3) and e.get_fluid(3) or nil
    local cryo_temp = (cryo_in and cryo_in.temperature) or fr.cryo_temp or 15.0
    local cryo_ok = (cryo_in ~= nil and (cryo_in.amount or 0) >= 5.0 and cryo_temp <= -20.0)
    local st_text, level = T("paused", "Paused"), "warn"
    local bottlenecks = {}
    if e.status == S.working then
      st_text, level = T("cr-fusion-active", "Plasma Confined (500 °C Steam)"), "ok"
    elseif e.status == S.no_recipe then
      st_text = T("select-recipe", "Select recipe")
      bottlenecks[1] = T("cr-fusion-recipe", "Select the Cryogenic Fusion Confinement Cycle recipe.")
    elseif e.status == S.no_power or e.status == S.low_power then
      st_text, level = T("cr-fusion-power", "Low / No Power (10 MW)"), "error"
      bottlenecks[1] = T("cr-fusion-grid", "Supply 10 MW stable electric confinement power.")
    elseif e.status == S.full_output then
      st_text, level = T("cr-stalled", "STALLED — Output Blocked!"), "error"
      bottlenecks[1] = T("cr-fusion-drain", "Export 500 °C steam to turbines and cool 320 °C return coolant via Heat Exchanger / Cooling Tower.")
    elseif e.status == S.fluid_ingredient_shortage or e.status == S.no_ingredients or e.status == S.input_fluid_too_hot then
      st_text, level = T("fluid-shortage", "Missing / Warm Input Fluid"), "error"
      bottlenecks[1] = T("cr-fusion-feed", "Supply brine (W), water (S), and <= -20 °C chilled coolant from a Heat Pump (NW).")
    elseif e.status == S.disabled_by_control_behavior then
      st_text = T("circuit-off", "Disabled by circuit")
    end

    return protection.augment_inspector_data(unit_number, {
      title = { "entity-name.er-fusion-reactor" },
      domain = "cryogenics",
      status_text = st_text,
      status_level = level,
      metrics = {
        { label = T("cr-fusion-cryo", "Confinement Coolant"), value = cryo_ok
          and T("cr-cooled", "ACTIVE (%s)", energy.format_temp(cryo_temp))
          or T("cr-fusion-cryo-miss", "Need <= -20 °C (%s)", cryo_in and energy.format_temp(cryo_temp) or "0") },
        { label = T("cr-fusion-steam", "Steam Blanket Output"), value = "58.2 MW (600/s @ 500 °C)" },
        { label = T("cr-fusion-draw", "Confinement Power"), value = "10.0 MW" }
      },
      bottlenecks = bottlenecks
    }, localised)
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
