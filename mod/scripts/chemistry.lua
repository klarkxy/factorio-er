-- Engineering Revolution: Domain 6 — Reflux Chemistry Runtime
-- Handles:
--   - er-distillation-stage: tracks fluid-connected er-reflux-condenser & multi-stage column chains (1..4),
--     applies dynamic reflux separation bonus (productivity + speed) via local_effect,
--     and supports player-configurable reflux bias ratio (Low 25% / Balanced 50% / High 75%).
--   - er-reflux-condenser: detects chilled er-thermal-coolant (< 0°C) or cryo cooling -> 2.0x speed!
-- Strictly uses Factorio 2.1 APIs: storage, get_fluid, get_fluid_count, get_fluid_box_neighbours,
-- has_fluid_segment / get_fluid_segment_id, local_effect.

local er_storage = require("scripts.util.storage")
local energy = require("scripts.util.energy")

local M = {}

local bus = nil

local MIN_DISTILL_TEMP = 250.0
local MAX_STAGE_CHAIN = 4

local REFLUX_MODES = {
  low      = { ratio = 0.25, speed_mod =  0.20, label = "Low 25% (Fast Throughput)",   next_mode = "balanced" },
  balanced = { ratio = 0.50, speed_mod =  0.00, label = "Balanced 50%",                next_mode = "high"     },
  high     = { ratio = 0.75, speed_mod = -0.15, label = "High 75% (Max Separation)",   next_mode = "low"      }
}

local function get_chem()
  return er_storage.ensure().chemistry
end

-- Collect fluid segment IDs and directly adjacent entity unit_numbers attached to a fluidbox index.
local function collect_fluidbox_links(entity, index, seg_set, direct_units)
  if not (entity and entity.valid) then return end
  if index > (entity.fluids_count or 0) then return end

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
        if nb.index and ne.has_fluid_segment(nb.index) then
          seg_set[ne.get_fluid_segment_id(nb.index)] = true
        end
      end
    end
  end
end

local function has_chilled_coolant(entity)
  local count = entity.fluids_count or 0
  for i = 1, count do
    local f = entity.get_fluid(i)
    if f and f.name == "er-thermal-coolant" and f.amount and f.amount > 0 and (f.temperature or 15) < 0 then
      return true, f.temperature
    end
  end
  -- Also check connected input pipe segments on box 2 (coolant input)
  if count >= 2 then
    local nbs = entity.get_fluid_box_neighbours(2)
    if nbs then
      for i = 1, #nbs do
        local nb = nbs[i]
        local ne = nb and nb.entity
        if ne and ne.valid and nb.index and ne.has_fluid_segment(nb.index) then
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
    local cur = REFLUX_MODES[rec.reflux_mode] or REFLUX_MODES.balanced
    rec.reflux_mode = cur.next_mode
    -- Re-run update immediately so inspector & machine speed reflect the toggle right away
    M.update(game.tick, 30)
    return true
  end
  return false
end

function M.update(tick, dt_ticks)
  local chem = get_chem()
  local cryo = bus and bus.modules and bus.modules.cryogenics

  -- Track active reflux condenser fluid segments & positions by surface
  local active_reflux_segs = {}   -- [surface_index][seg_id] = true
  local active_condensers = {}    -- [surface_index][unit] = { x, y }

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
        if not active_condensers[sidx] then active_condensers[sidx] = {} end
        active_condensers[sidx][unit] = { x = entity.position.x, y = entity.position.y }

        -- Output #1 (index 3) is condensed er-reflux-vapor; also scan all output boxes for robustness
        local dummy_units = {}
        collect_fluidbox_links(entity, 3, active_reflux_segs[sidx], dummy_units)
        collect_fluidbox_links(entity, 4, active_reflux_segs[sidx], dummy_units)
      end
    end
  end

  -- 2. Collect valid Distillation Stages per surface & build column connectivity graph
  local stages_by_surface = {}
  local stage_seg_map = {} -- [surface_index][seg_id] = { unit1, unit2, ... }

  for unit, rec in pairs(chem.stages) do
    local entity = rec.entity
    if not (entity and entity.valid) then
      chem.stages[unit] = nil
    else
      local sidx = entity.surface_index
      if not stages_by_surface[sidx] then
        stages_by_surface[sidx] = {}
        stage_seg_map[sidx] = {}
      end
      local segs = {}
      local direct = {}
      local fcount = entity.fluids_count or 0
      for i = 1, fcount do
        collect_fluidbox_links(entity, i, segs, direct)
      end
      for sid in pairs(segs) do
        local list = stage_seg_map[sidx][sid]
        if not list then
          list = {}
          stage_seg_map[sidx][sid] = list
        end
        list[#list + 1] = unit
      end

      stages_by_surface[sidx][unit] = {
        rec = rec,
        entity = entity,
        x = entity.position.x,
        y = entity.position.y,
        segs = segs,
        direct = direct
      }
    end
  end

  -- 3. Compute connected multi-stage columns (BFS) & apply reflux bonuses
  for sidx, stage_map in pairs(stages_by_surface) do
    local adj = {}
    local unit_list = {}
    for unit in pairs(stage_map) do
      adj[unit] = {}
      unit_list[#unit_list + 1] = unit
    end
    table.sort(unit_list)

    -- Link stages sharing a fluid segment
    for _, list in pairs(stage_seg_map[sidx]) do
      if #list >= 2 then
        for i = 1, #list do
          local u = list[i]
          for j = i + 1, #list do
            local v = list[j]
            adj[u][v] = true
            adj[v][u] = true
          end
        end
      end
    end

    -- Link directly adjacent 3x3 distillation stages (side-by-side or vertically stacked column)
    for i = 1, #unit_list do
      local u = unit_list[i]
      local su = stage_map[u]
      for j = i + 1, #unit_list do
        local v = unit_list[j]
        local sv = stage_map[v]
        local dx = math.abs(su.x - sv.x)
        local dy = math.abs(su.y - sv.y)
        -- Touching 3x3 centers are 3 tiles apart along one axis and <= 1 tile offset on the other
        if (dx <= 3.1 and dy <= 1.1) or (dy <= 3.1 and dx <= 1.1) or su.direct[v] or sv.direct[u] then
          adj[u][v] = true
          adj[v][u] = true
        end
      end
    end

    -- BFS to compute component chain_size & whether any stage in the column receives reflux
    local visited = {}
    local ref_segs = active_reflux_segs[sidx] or {}
    local cond_pos = active_condensers[sidx] or {}

    for i = 1, #unit_list do
      local start = unit_list[i]
      if not visited[start] then
        local comp = {}
        local queue = { start }
        visited[start] = true
        local head = 1
        local comp_has_reflux = false

        while head <= #queue do
          local cur = queue[head]
          head = head + 1
          comp[#comp + 1] = cur

          local sc = stage_map[cur]
          -- Check direct er-reflux-vapor fluid inside stage
          if (sc.entity.get_fluid_count("er-reflux-vapor") or 0) > 0.1 then
            comp_has_reflux = true
          end
          -- Check fluid segment link to active condenser
          if not comp_has_reflux then
            for sid in pairs(sc.segs) do
              if ref_segs[sid] then
                comp_has_reflux = true
                break
              end
            end
          end
          -- Check direct adjacency to an active condenser
          if not comp_has_reflux then
            for cunit, cpos in pairs(cond_pos) do
              if sc.direct[cunit] or (math.abs(sc.x - cpos.x) <= 3.5 and math.abs(sc.y - cpos.y) <= 3.5) then
                comp_has_reflux = true
                break
              end
            end
          end

          for nxt in pairs(adj[cur]) do
            if not visited[nxt] then
              visited[nxt] = true
              queue[#queue + 1] = nxt
            end
          end
        end

        local chain_size = math.min(MAX_STAGE_CHAIN, #comp)
        local extra_stages = math.max(0, chain_size - 1)
        local effective_stages = math.min(MAX_STAGE_CHAIN, extra_stages + (comp_has_reflux and 1 or 0))

        for k = 1, #comp do
          local u = comp[k]
          local sc = stage_map[u]
          local rec = sc.rec
          local entity = sc.entity

          rec.chain_size = chain_size
          rec.has_reflux = comp_has_reflux
          rec.effective_stages = effective_stages

          local mode_cfg = REFLUX_MODES[rec.reflux_mode] or REFLUX_MODES.balanced
          if effective_stages > 0 then
            local reflux_ratio = comp_has_reflux and mode_cfg.ratio or 0
            local prod_bonus = math.min(0.50, 0.15 * effective_stages + 0.20 * reflux_ratio)
            local speed_bonus = math.max(-0.50, 0.15 * effective_stages + (comp_has_reflux and mode_cfg.speed_mod or 0))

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
      bottlenecks[#bottlenecks + 1] = "No active Reflux Condenser connected — add a condenser returning Reflux Vapor for up to +50% separation productivity"
    end
    if st.chain_size < 2 then
      bottlenecks[#bottlenecks + 1] = "Tip: stack 2–4 Distillation Stages in a column to boost separation productivity & speed"
    end

    return {
      title = { "entity-name.er-distillation-stage" },
      domain = "chemistry",
      status_text = string.format("%s (+%.0f%% prod, %+.0f%% speed)", status_str, (st.prod_bonus or 0) * 100, (st.speed_bonus or 0) * 100),
      status_level = level,
      metrics = {
        { label = "Temperature", value = string.format("%s (min 250°C)", energy.format_temp(temp)) },
        { label = "Column Stages", value = string.format("%d stage(s) (reflux: %s)", st.chain_size or 1, st.has_reflux and "Active" or "None") },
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
