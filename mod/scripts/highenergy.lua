-- Engineering Revolution: Domain 10 — High-Energy Particle Accelerator Runtime
-- Supports immediate linear beamlines (Injector -> Cavity -> Target) AND closed
-- recirculating rings that accumulate MeV across laps, bounded by bending magnet
-- magnetic rigidity (100 MeV base, 500 MeV under >= 8 T superconducting EM field)
-- and multi-target extraction sharing.

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")
local protection = require("scripts.util.protection")

local M = {}
local bus = nil

local INJECTOR_MEV       = 10.0
local CAVITY_GAIN_MEV    = 25.0
local RING_MAX_LAPS      = 8      -- Effective lap accumulation per extraction refill cycle
local MAX_SEGMENT_TILES  = 32
local MAX_HOPS           = 64
local BASE_RIGIDITY_MEV  = 100.0
local SUPER_RIGIDITY_MEV = 500.0
local SUPER_FIELD_TESLA  = 8.0
local LOW_ENERGY_REQ_MEV = 30.0
local HIGH_ENERGY_REQ_MEV = 150.0

local ACCEL_NAMES = {
  ["er-particle-injector"]  = "injector",
  ["er-accelerator-cavity"] = "cavity",
  ["er-bending-magnet"]     = "magnet",
  ["er-beam-extractor"]     = "extractor",
  ["er-particle-target"]    = "target",
  ["er-fusion-reactor"]     = "target"
}

-- Externally managed particle beam targets (owned by megastructure_cores.lua):
-- receive beam_mev/current/ring_id telemetry without modifying local_effect or disabled_by_script.
local EXTERNAL_MANAGED_TARGETS = {
  ["er-fusion-reactor"] = true
}

local function get_he()
  return bus.storage.get().highenergy
end

local function clear_renders(he)
  for i = 1, #he.render_ids do
    local obj = he.render_ids[i]
    if obj and obj.valid then
      obj.destroy()
    end
  end
  he.render_ids = {}
end

local function is_powered(entity)
  return entity and entity.valid and (entity.energy or 0) > 0
end

local function electric_ratio(entity)
  if not (entity and entity.valid) then return 0.0 end
  local buf = entity.electric_buffer_size or 0
  if buf <= 0 then
    -- Void-energy entities (e.g. er-particle-target) have no electric buffer to brown out
    return 1.0
  end
  return math.max(0.0, math.min(1.0, (entity.energy or 0) / buf))
end

local function is_cavity_available(entity)
  if not is_powered(entity) then return false end
  local p = entity.unit_number and protection.get_state(entity.unit_number) or nil
  if p and p.tripped then return false end
  return true
end

local function has_adjacent_cooling_fin(entity)
  local grid = bus and bus.grid
  local er = bus and bus.storage and bus.storage.get()
  if not (grid and grid.get_units_in_rect and er and er.entities and entity and entity.valid) then
    return false
  end
  local box = entity.bounding_box
  local min_x = math.floor(box.left_top.x) - 1
  local min_y = math.floor(box.left_top.y) - 1
  local max_x = math.ceil(box.right_bottom.x)
  local max_y = math.ceil(box.right_bottom.y)
  local near = grid.get_units_in_rect(entity.surface_index, min_x, min_y, max_x, max_y)
  for i = 1, #near do
    local rec = er.entities[near[i]]
    if rec and rec.name == "er-cooling-fin" and rec.entity and rec.entity.valid then
      return true
    end
  end
  return false
end

local function is_target_cooled(entity)
  local cryo = bus and bus.modules and bus.modules.cryogenics
  if cryo and cryo.is_entity_cooled and cryo.is_entity_cooled(entity) then
    return true
  end
  local pneu = bus and bus.modules and bus.modules.pneumatic
  local air = (pneu and pneu.get_entity_airflow) and pneu.get_entity_airflow(entity) or 0.0
  if air >= 0.25 then
    return true
  end
  return has_adjacent_cooling_fin(entity)
end

local function step_cavity_protection(he)
  for unit, rec in pairs(he.cavities) do
    local ent = rec.entity
    if ent and ent.valid then
      local prev = protection.get_state(unit)
      local eratio = electric_ratio(ent)
      local had_beam = ((rec.beam_mev or 0) > 0) or (prev and ((prev.u or 0) > 0.001 or prev.tripped))
      local deficit = -1.0
      local reason_arg = nil
      if had_beam and eratio < 0.85 then
        deficit = math.min(1.0, math.max(0.65, (0.95 - eratio) / 0.50))
        reason_arg = string.format("%.0f%% MW", eratio * 100.0)
      elseif eratio < 0.95 and prev and prev.tripped then
        deficit = 0.0
      end
      local _, _, p_rec = protection.step(
        unit,
        deficit,
        1.0 / 15.0,
        0.75 / 12.0,
        "hep-cavity-brownout",
        "hep-cavity-restore-mw",
        nil,
        ent.name,
        reason_arg
      )
      if p_rec and (p_rec.just_tripped or p_rec.just_resumed) then
        he.dirty = true
      end
    end
  end
end

local function get_magnet_rigidity(entity)
  local em = bus and bus.modules and bus.modules.electromagnetism
  local total_field = (em and em.get_entity_field) and em.get_entity_field(entity) or 0.0
  local sc_field = (em and em.get_entity_superconducting_field) and em.get_entity_superconducting_field(entity) or 0.0
  local limit = (sc_field >= SUPER_FIELD_TESLA) and SUPER_RIGIDITY_MEV or BASE_RIGIDITY_MEV
  return limit, total_field, sc_field
end

-- Intuitive bend rule:
-- 1. Beam entering from either perpendicular side (CW or CCW of magnet facing) exits along magnet facing dir.
-- 2. Beam entering straight from behind (travel == magnet facing) bends 90 deg CW.
-- 3. Head-on entry into the exit face terminates.
local function compute_bend_exit(magnet_dir, travel_dir)
  local grid = bus.grid
  local md = grid.snap_cardinal(magnet_dir)
  local td = grid.snap_cardinal(travel_dir)
  if td == grid.rotate_cw(md) or td == grid.rotate_ccw(md) then
    return md
  elseif td == md then
    return grid.rotate_cw(md)
  end
  return nil
end

-- Extractor branch rule:
-- If extractor faces perpendicular to main beam, tap in extractor's facing direction;
-- otherwise tap 90 deg CW of main beam direction. Main beam always continues straight.
local function compute_extractor_branch(ext_dir, travel_dir)
  local grid = bus.grid
  local ed = grid.snap_cardinal(ext_dir)
  local td = grid.snap_cardinal(travel_dir)
  if ed == grid.rotate_cw(td) or ed == grid.rotate_ccw(td) then
    return ed
  end
  return grid.rotate_cw(td)
end

local function get_recipe_req_mev(entity)
  local recipe = entity.get_recipe()
  if not recipe then return nil, nil end
  local rname = recipe.name or ""
  if rname:find("high-energy", 1, true) or rname:find("matrix", 1, true) then
    return HIGH_ENERGY_REQ_MEV, rname
  end
  if recipe.products then
    for _, prod in ipairs(recipe.products) do
      if prod.name == "er-high-energy-matrix" then
        return HIGH_ENERGY_REQ_MEV, rname
      end
    end
  end
  return LOW_ENERGY_REQ_MEV, rname
end

local function lookup_accel_entity(he, unit)
  if he.injectors[unit]  then return "injector",  he.injectors[unit] end
  if he.cavities[unit]   then return "cavity",    he.cavities[unit] end
  if he.magnets[unit]    then return "magnet",    he.magnets[unit] end
  if he.extractors[unit] then return "extractor", he.extractors[unit] end
  if he.targets[unit]    then return "target",    he.targets[unit] end
  return nil, nil
end

local function raycast_next_component(he, surface_index, src_entity, src_unit, dir)
  local grid = bus.grid
  local start_tx, start_ty = grid.pos_to_tile(src_entity.position)
  local v = grid.dir_vector(dir)
  local tx, ty = start_tx, start_ty
  local outside_dist = 0

  for _ = 1, MAX_SEGMENT_TILES + 5 do
    tx = tx + v.x
    ty = ty + v.y
    local cell = grid.get_units_at_tile(surface_index, tx, ty)
    local is_self = cell and cell[src_unit]
    if not is_self then
      outside_dist = outside_dist + 1
      if cell then
        for unit in pairs(cell) do
          if unit ~= src_unit then
            local kind, rec = lookup_accel_entity(he, unit)
            if kind and rec and rec.entity and rec.entity.valid then
              return kind, unit, rec, tx, ty, outside_dist
            end
          end
        end
      end
      if outside_dist >= MAX_SEGMENT_TILES then
        return nil, nil, nil, tx, ty, outside_dist
      end
    end
  end
  return nil, nil, nil, tx, ty, outside_dist
end

-- Trace an extracted branch from an extractor toward a particle target (allows inline branch cavities!)
local function trace_extraction_branch(he, surface_index, ext_entity, ext_unit, branch_dir, base_mev, segments)
  local cur_ent = ext_entity
  local cur_unit = ext_unit
  local cur_dir = branch_dir
  local mev = base_mev
  local seen = { [ext_unit] = true }

  for _ = 1, 12 do
    local kind, hit_unit, hit_rec = raycast_next_component(he, surface_index, cur_ent, cur_unit, cur_dir)
    if not kind then
      return nil, mev
    end
    local p1 = cur_ent.position
    local p2 = hit_rec.entity.position
    segments[#segments + 1] = {
      surface_index = surface_index,
      from = { x = p1.x, y = p1.y },
      to = { x = p2.x, y = p2.y },
      mev = mev,
      is_ring = false
    }
    if kind == "target" then
      return hit_unit, mev
    elseif kind == "cavity" and not seen[hit_unit] then
      seen[hit_unit] = true
      if is_cavity_available(hit_rec.entity) then
        mev = mev + CAVITY_GAIN_MEV
      end
      hit_rec.beam_mev = math.max(hit_rec.beam_mev or 0, mev)
      cur_ent = hit_rec.entity
      cur_unit = hit_unit
    elseif kind == "magnet" and not seen[hit_unit] then
      seen[hit_unit] = true
      if not is_powered(hit_rec.entity) then return nil, mev end
      local limit, field = get_magnet_rigidity(hit_rec.entity)
      hit_rec.rigidity_mev = limit
      hit_rec.field_tesla = field
      mev = math.min(mev, limit)
      hit_rec.beam_mev = math.max(hit_rec.beam_mev or 0, mev)
      hit_rec.last_beam_dir = cur_dir
      local next_dir = compute_bend_exit(hit_rec.entity.direction, cur_dir)
      if not next_dir then return nil, mev end
      cur_dir = next_dir
      cur_ent = hit_rec.entity
      cur_unit = hit_unit
    else
      return nil, mev
    end
  end
  return nil, mev
end

local function rebuild_beamlines(he)
  -- Prune invalid entries, snapshot power state, and reset runtime telemetry
  local function prune_and_reset(tbl, track_power)
    for unit, rec in pairs(tbl) do
      if not (rec.entity and rec.entity.valid) then
        tbl[unit] = nil
      else
        rec.beam_mev = 0
        rec.ring_id = nil
        rec.current = 0
        rec.last_beam_dir = nil
        rec.branch_dir = nil
        if track_power then
          rec.powered = is_powered(rec.entity)
        end
      end
    end
  end
  prune_and_reset(he.injectors, true)
  prune_and_reset(he.cavities, false)
  for _, rec in pairs(he.cavities) do
    if rec.entity and rec.entity.valid then
      rec.powered = is_cavity_available(rec.entity)
    end
  end
  prune_and_reset(he.magnets, true)
  prune_and_reset(he.extractors, false)
  prune_and_reset(he.targets, false)

  he.rings = {}
  he.next_ring_id = 1
  local segments = {}
  local ring_by_sig = {}
  local ring_found_force = nil

  -- Track best delivery per target: prefer meeting recipe req_mev, then highest throughput (mev * current)
  local target_beams = {}
  local function offer_target(tunit, mev, current, ring_id)
    local prev = target_beams[tunit]
    if not prev then
      target_beams[tunit] = { mev = mev, current = current, ring_id = ring_id }
      return
    end
    local trec = he.targets[tunit]
    if trec and EXTERNAL_MANAGED_TARGETS[trec.name] then
      if mev > prev.mev or (mev == prev.mev and current > prev.current) then
        target_beams[tunit] = { mev = mev, current = current, ring_id = ring_id }
      end
      return
    end
    local req = (trec and trec.entity and trec.entity.valid) and (select(1, get_recipe_req_mev(trec.entity))) or LOW_ENERGY_REQ_MEV
    local cand_meets = (mev >= req and current > 0)
    local prev_meets = (prev.mev >= req and prev.current > 0)
    if cand_meets ~= prev_meets then
      if cand_meets then
        target_beams[tunit] = { mev = mev, current = current, ring_id = ring_id }
      end
    elseif (mev * current) > (prev.mev * prev.current) or ((mev * current) == (prev.mev * prev.current) and mev > prev.mev) then
      target_beams[tunit] = { mev = mev, current = current, ring_id = ring_id }
    end
  end

  -- Trace from every powered injector
  for inj_unit, inj_rec in pairs(he.injectors) do
    local inj_ent = inj_rec.entity
    inj_rec.powered = is_powered(inj_ent)
    if inj_rec.powered then
      local sidx = inj_ent.surface_index
      local cur_ent = inj_ent
      local cur_unit = inj_unit
      local cur_dir = bus.grid.snap_cardinal(inj_ent.direction)
      local mev = INJECTOR_MEV
      inj_rec.beam_mev = mev

      local path = {
        { unit = inj_unit, kind = "injector", rec = inj_rec, out_dir = cur_dir }
      }
      local visited = {
        [tostring(inj_unit) .. ":" .. tostring(cur_dir)] = 1
      }
      local linear_extractors = {}
      local closed_ring = nil

      for _ = 1, MAX_HOPS do
        local kind, hit_unit, hit_rec = raycast_next_component(he, sidx, cur_ent, cur_unit, cur_dir)
        if not kind then
          break
        end

        local p1 = cur_ent.position
        local p2 = hit_rec.entity.position

        local next_dir = cur_dir
        local stop_trace = false

        if kind == "target" then
          segments[#segments + 1] = {
            surface_index = sidx,
            from = { x = p1.x, y = p1.y },
            to = { x = p2.x, y = p2.y },
            mev = mev,
            is_ring = false
          }
          offer_target(hit_unit, mev, 1.0, nil)
          stop_trace = true

        elseif kind == "cavity" then
          hit_rec.powered = is_cavity_available(hit_rec.entity)
          if hit_rec.powered then
            mev = mev + CAVITY_GAIN_MEV
          end
          hit_rec.beam_mev = math.max(hit_rec.beam_mev or 0, mev)

        elseif kind == "magnet" then
          hit_rec.powered = is_powered(hit_rec.entity)
          local limit, field = get_magnet_rigidity(hit_rec.entity)
          hit_rec.rigidity_mev = limit
          hit_rec.field_tesla = field
          if not hit_rec.powered then
            stop_trace = true
          else
            mev = math.min(mev, limit)
            hit_rec.beam_mev = math.max(hit_rec.beam_mev or 0, mev)
            hit_rec.last_beam_dir = cur_dir
            next_dir = compute_bend_exit(hit_rec.entity.direction, cur_dir)
            if not next_dir then
              stop_trace = true
            end
          end

        elseif kind == "extractor" then
          hit_rec.beam_mev = math.max(hit_rec.beam_mev or 0, mev)
          hit_rec.last_beam_dir = cur_dir
          local bdir = compute_extractor_branch(hit_rec.entity.direction, cur_dir)
          hit_rec.branch_dir = bdir
          linear_extractors[#linear_extractors + 1] = {
            unit = hit_unit,
            rec = hit_rec,
            branch_dir = bdir,
            path_index = #path + 1,
            linear_mev = mev
          }

        elseif kind == "injector" then
          -- Only allow returning ring beam to pass through an inline injector facing the SAME direction
          local idir = bus.grid.snap_cardinal(hit_rec.entity.direction)
          if idir == cur_dir then
            next_dir = idir
          else
            stop_trace = true
          end
        end

        if not stop_trace then
          local state_key = tostring(hit_unit) .. ":" .. tostring(next_dir)
          local loop_start = visited[state_key]
          if loop_start then
            -- Closed ring detected!
            segments[#segments + 1] = {
              surface_index = sidx,
              from = { x = p1.x, y = p1.y },
              to = { x = p2.x, y = p2.y },
              mev = mev,
              is_ring = true
            }
            closed_ring = { start_idx = loop_start, entry_mev = mev, sidx = sidx }
            break
          end

          segments[#segments + 1] = {
            surface_index = sidx,
            from = { x = p1.x, y = p1.y },
            to = { x = p2.x, y = p2.y },
            mev = mev,
            is_ring = false
          }

          path[#path + 1] = {
            unit = hit_unit,
            kind = kind,
            rec = hit_rec,
            out_dir = next_dir
          }
          visited[state_key] = #path
          cur_ent = hit_rec.entity
          cur_unit = hit_unit
          cur_dir = next_dir
        else
          break
        end
      end

      -- Resolve closed ring equilibrium energy, rigidity cap, and shared extraction current
      if closed_ring then
        local ring_units = {}
        local cavity_count = 0
        local magnet_count = 0
        local rigidity_cap = SUPER_RIGIDITY_MEV
        local ring_extractors = {}

        for i = closed_ring.start_idx, #path do
          local step = path[i]
          ring_units[#ring_units + 1] = step.unit
          if step.kind == "cavity" and is_cavity_available(step.rec.entity) then
            cavity_count = cavity_count + 1
          elseif step.kind == "magnet" and is_powered(step.rec.entity) then
            magnet_count = magnet_count + 1
            local limit = step.rec.rigidity_mev or BASE_RIGIDITY_MEV
            if limit < rigidity_cap then
              rigidity_cap = limit
            end
          elseif step.kind == "extractor" then
            ring_extractors[#ring_extractors + 1] = step
          end
        end

        -- A physical 2D closed ring must traverse at least 4 powered bending magnets
        if magnet_count >= 4 then
          table.sort(ring_units)
          local sig = table.concat(ring_units, ",")

          if not ring_by_sig[sig] then
            local ring_id = he.next_ring_id
            he.next_ring_id = ring_id + 1

            local base_mev = math.max(INJECTOR_MEV, closed_ring.entry_mev or INJECTOR_MEV)
            local raw_mev = (cavity_count > 0)
              and (base_mev + CAVITY_GAIN_MEV * cavity_count * RING_MAX_LAPS)
              or  base_mev
            local ring_mev = math.min(rigidity_cap, raw_mev)

            -- Trace all extraction branches leaving this ring (keep highest branch MeV per target)
            local extracted_targets = {}
            local target_idx = {}
            for _, ext_step in ipairs(ring_extractors) do
              local bdir = ext_step.rec.branch_dir
              if bdir then
                local tunit, branch_mev = trace_extraction_branch(he, closed_ring.sidx, ext_step.rec.entity, ext_step.unit, bdir, ring_mev, segments)
                if tunit then
                  local existing = target_idx[tunit]
                  if not existing then
                    local idx = #extracted_targets + 1
                    target_idx[tunit] = idx
                    extracted_targets[idx] = { unit = tunit, mev = branch_mev }
                  elseif branch_mev > extracted_targets[existing].mev then
                    extracted_targets[existing].mev = branch_mev
                  end
                end
              end
            end

            -- Compute beam current sharing across targets on this ring
            local active_k = 0
            for _, et in ipairs(extracted_targets) do
              local trec = he.targets[et.unit]
              if trec and trec.entity and trec.entity.valid and trec.entity.get_recipe() ~= nil then
                active_k = active_k + 1
              end
            end
            local divisor = math.max(1, active_k > 0 and active_k or #extracted_targets)
            local refill_factor = math.min(2.0, 0.5 + 0.25 * math.max(1, cavity_count))
            local current_per_target = refill_factor / divisor

            local ring_info = {
              id = ring_id,
              cavity_count = cavity_count,
              rigidity_cap = rigidity_cap,
              mev = ring_mev,
              target_count = #extracted_targets,
              active_targets = active_k,
              current_per_target = current_per_target
            }
            he.rings[ring_id] = ring_info
            ring_by_sig[sig] = ring_info
            ring_found_force = inj_ent.force

            -- Tag ring components & add bright ring segments
            for i = closed_ring.start_idx, #path do
              local step = path[i]
              step.rec.ring_id = ring_id
              step.rec.beam_mev = ring_mev
              local next_step = path[(i < #path) and (i + 1) or closed_ring.start_idx]
              local p1 = step.rec.entity.position
              local p2 = next_step.rec.entity.position
              segments[#segments + 1] = {
                surface_index = closed_ring.sidx,
                from = { x = p1.x, y = p1.y },
                to = { x = p2.x, y = p2.y },
                mev = ring_mev,
                is_ring = true
              }
            end

            for _, et in ipairs(extracted_targets) do
              offer_target(et.unit, et.mev, current_per_target, ring_id)
            end
          end
        end

        -- Trace any linear extractors BEFORE the ring entry
        for _, le in ipairs(linear_extractors) do
          if le.path_index < closed_ring.start_idx and le.branch_dir then
            local tunit, branch_mev = trace_extraction_branch(he, sidx, le.rec.entity, le.unit, le.branch_dir, le.linear_mev, segments)
            if tunit then
              offer_target(tunit, branch_mev, 1.0, nil)
            end
          end
        end
      else
        -- Pure linear beamline: resolve any extractors along it
        for _, le in ipairs(linear_extractors) do
          if le.branch_dir then
            local tunit, branch_mev = trace_extraction_branch(he, sidx, le.rec.entity, le.unit, le.branch_dir, le.linear_mev, segments)
            if tunit then
              offer_target(tunit, branch_mev, 1.0, nil)
            end
          end
        end
      end
    end
  end

  -- Save resolved target beam states
  for tunit, tb in pairs(target_beams) do
    local trec = he.targets[tunit]
    if trec then
      trec.beam_mev = tb.mev
      trec.current = tb.current
      trec.ring_id = tb.ring_id
    end
  end

  he.segments = segments
  he.dirty = false

  if ring_found_force then
    local ms = bus.modules.milestones
    if ms and ms.trigger then
      ms.trigger(ring_found_force, "first_accelerator_ring")
    end
  end
end

local function refresh_renders(he, tick, changed)
  if changed then clear_renders(he) end
  local segments = he.segments
  if not segments or #segments == 0 then return end

  local pulse = 0.80 + 0.20 * math.sin((tick or 0) * 0.12)
  for i = 1, #segments do
    local seg = segments[i]
    local surf = game.surfaces[seg.surface_index]
    if surf and surf.valid then
      local width = math.max(1.5, math.min(4.5, 1.5 + (seg.mev or 0) / 150)) * pulse
      local k = i * 2
      local halo, core = he.render_ids[k-1], he.render_ids[k]
      if halo and halo.valid and core and core.valid then
        -- Preserve the draw objects until the ray path actually changes.
        halo.width, core.width = width * 2.2, width
      else
        if halo and halo.valid then halo.destroy() end
        if core and core.valid then core.destroy() end
        local high = (seg.mev or 0) >= HIGH_ENERGY_REQ_MEV
        he.render_ids[k-1] = rendering.draw_line{
          color = high and {0.96,0.22,1,0.38} or {0.72,0.30,0.98,0.32},
          width = width * 2.2, from = seg.from, to = seg.to, surface = surf
        }
        he.render_ids[k] = rendering.draw_line{
          color = high and {1,0.72,1,0.95} or {0.90,0.45,1,0.88},
          width = width, from = seg.from, to = seg.to, surface = surf
        }
      end
    end
  end
end

local function apply_targets(he)
  for unit, rec in pairs(he.targets) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      he.targets[unit] = nil
    elseif EXTERNAL_MANAGED_TARGETS[rec.name] then
      -- Managed externally by megastructure_cores.lua; still cache recipe_name so
      -- ring current-sharing stays synced without rebuilding beamlines every tick.
      local r = ent.get_recipe()
      rec.recipe_name = r and r.name or nil
    else
      local mev = rec.beam_mev or 0
      local current = rec.current or 0
      local req_mev, rname = get_recipe_req_mev(ent)
      rec.req_mev = req_mev
      rec.recipe_name = rname

      local eratio = electric_ratio(ent)
      local cooled = is_target_cooled(ent)
      local prev = protection.get_state(unit)
      local beam_ready = (req_mev ~= nil and mev >= req_mev and current > 0)
      local deficit = -1.0
      local reason_arg = nil

      if beam_ready and eratio < 0.85 then
        deficit = math.min(1.0, math.max(0.65, (0.95 - eratio) / 0.50))
        reason_arg = string.format("%.0f%% power @ %.0f MeV", eratio * 100.0, mev)
      elseif beam_ready and mev >= 495.0 and current >= 1.25 and (not cooled) then
        deficit = 1.0
        reason_arg = string.format("%.0f MeV @ %.2fx uncooled", mev, current)
      elseif prev and prev.tripped and ((eratio < 0.95) or (mev >= 495.0 and current >= 1.25 and (not cooled))) and beam_ready then
        deficit = 0.0
      end

      local p_state, derate_mult, p_rec = protection.step_unit(ent, {
        deficit = deficit,
        k_up = 1.0 / 15.0,
        k_down = 0.75 / 12.0,
        reason_key = "hep-target-overload",
        recovery_key = "hep-target-cool-power",
        reason_arg = reason_arg,
        manage_disable = false
      })

      if p_rec and p_rec.tripped then
        ent.disabled_by_script = true
        ent.local_effect = nil
        local pct = string.format("%.0f%%", p_rec.recovery_pct or 0)
        ent.custom_status = {
          diode = (p_state == "recovering") and defines.entity_status_diode.yellow or defines.entity_status_diode.red,
          label = (p_state == "recovering")
            and { "er-protection.custom-recovering", pct }
            or { "er-protection.custom-tripped" }
        }
        rec.speed_mult = 0
      elseif not req_mev then
        -- Keep target script-disabled until a recipe & valid beam are both present
        ent.disabled_by_script = true
        ent.local_effect = nil
        ent.custom_status = {
          diode = defines.entity_status_diode.yellow,
          label = { "er-advanced.he-select", string.format("%.0f", mev) }
        }
        rec.speed_mult = 0
      elseif mev < req_mev or current <= 0 then
        ent.disabled_by_script = true
        ent.local_effect = nil
        ent.custom_status = {
          diode = defines.entity_status_diode.red,
          label = { "er-advanced.he-required", string.format("%.0f", mev), string.format("%.0f", req_mev) }
        }
        rec.speed_mult = 0
      else
        local speed_mult = (mev / req_mev) * current * (derate_mult or 1.0)
        local speed_bonus = math.max(energy.MIN_SPEED_BONUS, math.min(energy.MAX_SPEED_BONUS, speed_mult - 1.0))
        ent.disabled_by_script = false
        if p_state == "derated" then
          ent.custom_status = {
            diode = defines.entity_status_diode.yellow,
            label = { "er-protection.custom-derated", string.format("%.0f%%", (derate_mult or 1.0) * 100.0) }
          }
        elseif p_state == "warning" then
          ent.custom_status = {
            diode = defines.entity_status_diode.yellow,
            label = { "er-protection.custom-warning", string.format("%.0f%%", ((p_rec and p_rec.u) or 0.0) * 100.0) }
          }
        else
          ent.custom_status = nil
        end
        ent.local_effect = {
          speed = speed_bonus
        }
        rec.speed_mult = speed_mult
      end
    end
  end
end

-- ============================================================================
-- Standard Module Lifecycle
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.ensure_target(entity)
  if not (entity and entity.valid and entity.unit_number) then return false end
  if ACCEL_NAMES[entity.name] ~= "target" then return false end
  local he = get_he()
  local unit = entity.unit_number
  if he.targets[unit] then
    he.targets[unit].entity = entity
    return false
  end
  local r = entity.get_recipe and entity.get_recipe() or nil
  he.targets[unit] = {
    entity = entity,
    name = entity.name,
    beam_mev = 0,
    current = 0,
    ring_id = nil,
    recipe_name = r and r.name or nil
  }
  if not EXTERNAL_MANAGED_TARGETS[entity.name] then
    entity.disabled_by_script = true
    entity.custom_status = {
      diode = defines.entity_status_diode.red,
      label = { "er-advanced.he-no-beam" }
    }
  end
  he.dirty = true
  return true
end

function M.on_configuration_changed()
  -- Beam paths and recipe requirements depend on the active prototypes.
  local he = get_he()
  local er = bus and bus.storage and bus.storage.get()
  for _, erec in pairs((er and er.entities) or {}) do
    local ent = erec and erec.entity
    if ent and ent.valid and ACCEL_NAMES[ent.name] == "target" then
      M.ensure_target(ent)
    end
  end
  he.dirty = true
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local kind = ACCEL_NAMES[entity.name]
  if not kind then return end
  local he = get_he()
  local unit = entity.unit_number
  local rec = {
    entity = entity,
    name = entity.name,
    beam_mev = 0,
    current = 0,
    ring_id = nil
  }

  if kind == "injector" then
    he.injectors[unit] = rec
  elseif kind == "cavity" then
    he.cavities[unit] = rec
  elseif kind == "magnet" then
    he.magnets[unit] = rec
  elseif kind == "extractor" then
    he.extractors[unit] = rec
  elseif kind == "target" then
    local r = entity.get_recipe and entity.get_recipe() or nil
    rec.recipe_name = r and r.name or nil
    he.targets[unit] = rec
    if not EXTERNAL_MANAGED_TARGETS[entity.name] then
      entity.disabled_by_script = true
      entity.custom_status = {
        diode = defines.entity_status_diode.red,
        label = { "er-advanced.he-no-beam" }
      }
    end
  end
  he.dirty = true
end

function M.on_removed(_entity, unit_number)
  local he = get_he()
  local changed = false
  if he.injectors[unit_number]  then he.injectors[unit_number] = nil;  changed = true end
  if he.cavities[unit_number]   then he.cavities[unit_number] = nil;   changed = true end
  if he.magnets[unit_number]    then he.magnets[unit_number] = nil;    changed = true end
  if he.extractors[unit_number] then he.extractors[unit_number] = nil; changed = true end
  if he.targets[unit_number]    then he.targets[unit_number] = nil;    changed = true end
  if changed then
    he.dirty = true
  end
end

function M.on_rotated(entity, _prev_dir)
  if entity and entity.valid and ACCEL_NAMES[entity.name] then
    get_he().dirty = true
  end
end

function M.update(tick, _dt_ticks)
  local he = get_he()

  step_cavity_protection(he)

  -- Check if any powered status or target recipe changed
  if not he.dirty then
    for _, spec in ipairs({
      { tbl = he.injectors, fn = is_powered },
      { tbl = he.cavities,  fn = is_cavity_available },
      { tbl = he.magnets,   fn = is_powered }
    }) do
      local tbl = spec.tbl
      local check_fn = spec.fn
      for unit, rec in pairs(tbl) do
        local ent = rec.entity
        if not (ent and ent.valid) then
          tbl[unit] = nil
          he.dirty = true
        else
          local pwr = check_fn(ent)
          if pwr ~= rec.powered then
            he.dirty = true
            break
          end
        end
      end
      if he.dirty then break end
    end
  end

  if not he.dirty then
    for unit, rec in pairs(he.extractors) do
      if not (rec.entity and rec.entity.valid) then
        he.extractors[unit] = nil
        he.dirty = true
        break
      end
    end
  end

  if not he.dirty then
    for unit, rec in pairs(he.targets) do
      local ent = rec.entity
      if not (ent and ent.valid) then
        he.targets[unit] = nil
        he.dirty = true
      else
        local r = ent.get_recipe()
        local rname = r and r.name or nil
        if rname ~= rec.recipe_name then
          he.dirty = true
          break
        end
      end
    end
  end

  local changed = he.dirty
  if changed then rebuild_beamlines(he) end

  apply_targets(he)

  if he.segments and #he.segments > 0 then
    refresh_renders(he, tick, changed)
  else
    clear_renders(he)
  end
end

-- ============================================================================
-- Peer APIs, Inspector & Selection Overlay
-- ============================================================================

function M.get_target_beam(unit_number)
  local he = get_he()
  local rec = he.targets[unit_number]
  if not rec then return 0, 0, nil end
  return rec.beam_mev or 0, rec.current or 0, rec.ring_id
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-advanced")
  local he = get_he()
  local kind, rec = lookup_accel_entity(he, unit_number)
  if not (kind and rec and rec.entity and rec.entity.valid) then
    return nil
  end
  if EXTERNAL_MANAGED_TARGETS[rec.name] then
    return nil
  end

  local ring = rec.ring_id and he.rings[rec.ring_id] or nil
  local bottlenecks = {}
  local metrics = {}
  local status_text = T("idle", "Idle")
  local status_level = "warn"
  local mev = rec.beam_mev or 0
  local beam = string.format("%.0f", mev)

  if kind == "injector" then
    local pwr = is_powered(rec.entity)
    status_level = pwr and "ok" or "error"
    status_text = pwr and T("he-inject", "Injecting %s MeV", string.format("%.0f", INJECTOR_MEV))
      or T("no-power", "Unpowered")
    metrics[#metrics + 1] = { label = T("he-injection", "Injection Energy"), value = string.format("%.0f MeV", pwr and INJECTOR_MEV or 0) }
    metrics[#metrics + 1] = { label = T("he-span", "Max Segment Span"), value = T("tiles", "%s tiles", tostring(MAX_SEGMENT_TILES)) }
    if not pwr then
      bottlenecks[1] = T("he-power-injector", "Supply 2 MW electric power to Particle Injector")
    end

  elseif kind == "cavity" then
    local pwr = is_powered(rec.entity)
    local gain = string.format("%.0f", pwr and CAVITY_GAIN_MEV or 0)
    if not pwr then
      status_text, status_level = T("he-off", "Unpowered (+0 MeV)"), "error"
      bottlenecks[1] = T("he-power-cavity", "Supply 3 MW electric power to Accelerator Cavity")
    elseif mev <= 0 then
      status_text = T("he-waiting", "Powered (No beam)")
      bottlenecks[1] = T("he-align", "Align the upstream beam. Keep each segment within 32 tiles.")
    else
      status_text, status_level = T("he-accelerating", "Accelerating (+%s MeV/pass)", gain), "ok"
    end
    metrics[#metrics + 1] = { label = T("he-gain", "Energy Gain"), value = T("he-per-pass", "+%s MeV / pass", gain) }
    metrics[#metrics + 1] = { label = T("he-energy", "Beam Energy"), value = beam .. " MeV" }

  elseif kind == "magnet" then
    local pwr = is_powered(rec.entity)
    local limit, total_field, sc_field = get_magnet_rigidity(rec.entity)
    local cap = string.format("%.0f", limit)
    if not pwr then
      status_text, status_level = T("he-magnet-off", "Unpowered (Beam cannot bend)"), "error"
      bottlenecks[1] = T("he-power-magnet", "Supply 1 MW electric power to Bending Magnet")
    elseif mev <= 0 then
      status_text = T("he-waiting", "Powered (No beam)")
      bottlenecks[1] = T("he-align", "Align the upstream beam. Keep each segment within 32 tiles.")
    elseif not ring and rec.last_beam_dir and not compute_bend_exit(rec.entity.direction, rec.last_beam_dir) then
      status_text = T("he-reversed", "Beam hits the exit face")
      bottlenecks[1] = T("he-turn", "Rotate the magnet for side or rear entry.")
    else
      status_text, status_level = T("he-bending", "Bending (Rigidity cap: %s MeV)", cap), "ok"
      if sc_field < SUPER_FIELD_TESLA and not ring then
        bottlenecks[1] = T("he-upgrade", "Tip: Place a cooled Superconducting Coil (>= 8.0 T SC) nearby to raise rigidity from 100 MeV to 500 MeV")
      end
    end
    metrics[#metrics + 1] = { label = T("he-limit", "Rigidity Limit"), value = cap .. " MeV" }
    metrics[#metrics + 1] = {
      label = T("he-super", "Superconducting Field"),
      value = T("he-total", "%s T (total %s T, need >= 8.0 T SC)", string.format("%.1f", sc_field), string.format("%.1f", total_field))
    }
    metrics[#metrics + 1] = { label = T("he-energy", "Beam Energy"), value = beam .. " MeV" }
    metrics[#metrics + 1] = { label = T("he-bend", "Bend Rule"), value = T("he-bend-rule", "Perp entry -> Facing; Straight -> CW 90°") }

  elseif kind == "extractor" then
    status_level = mev > 0 and "ok" or "warn"
    status_text = mev > 0 and T("he-extract", "Extracting %s MeV branch", beam) or T("he-idle", "Idle (No beam)")
    metrics[#metrics + 1] = { label = T("he-passed", "Passed Beam Energy"), value = beam .. " MeV" }
    metrics[#metrics + 1] = {
      label = T("he-tap", "Tap Rule"),
      value = T("he-tap-rule", "Main straight; Branch CW 90° (or facing if perp)")
    }

  elseif kind == "target" then
    local current = rec.current or 0
    local req = get_recipe_req_mev(rec.entity)
    local speed = string.format("%.2fx", rec.speed_mult or 0)
    local status = rec.entity.status
    local S = defines.entity_status
    if not req then
      status_text = T("he-select", "No recipe (Beam: %s MeV)", beam)
    elseif mev < req or current <= 0 then
      status_level = "error"
      status_text = T("he-required", "Insufficient Beam (%s / %s MeV)", beam, string.format("%.0f", req))
      if req >= HIGH_ENERGY_REQ_MEV then
        bottlenecks[1] = T("he-strong", "Requires >= 150 MeV (build a Superconducting Ring with >= 8 T Bending Magnets, or chain 6+ Accelerator Cavities)")
      else
        bottlenecks[1] = T("he-basic", "Connect a Particle Injector + Accelerator Cavity (>= 30 MeV linear or closed ring)")
      end
    elseif status == S.full_output then
      status_text = T("output-full", "Output full")
      bottlenecks[1] = T("unload-output", "Remove products from the output.")
    elseif status == S.item_ingredient_shortage or status == S.no_ingredients then
      status_text = T("item-shortage", "Missing ingredients")
    elseif status == S.recipe_not_researched then
      status_text = T("recipe-locked", "Recipe not researched")
    elseif status == S.disabled_by_control_behavior then
      status_text = T("circuit-off", "Disabled by circuit")
    elseif status == S.working then
      status_text, status_level = T("he-active", "Active @ %s MeV (%s speed)", beam, speed), "ok"
    else
      status_text = T("paused", "Paused")
    end
    metrics[#metrics + 1] = { label = T("he-received", "Received Beam"), value = beam .. " MeV" }
    metrics[#metrics + 1] = { label = T("he-current", "Beam Current"), value = string.format("%.2fx", current) }
    metrics[#metrics + 1] = {
      label = T("he-needed", "Required Energy"),
      value = req and string.format("%.0f MeV", req) or T("select-recipe", "Select recipe")
    }
    metrics[#metrics + 1] = { label = T("speed", "Effective Speed"), value = speed }
  end

  if ring then
    metrics[#metrics + 1] = {
      label = T("he-ring", "Recirculating Ring"),
      value = T("he-ring-value", "#%s (%s MeV, %s cavities, %s targets)", tostring(ring.id),
        string.format("%.0f", ring.mev), tostring(ring.cavity_count), tostring(ring.target_count))
    }
    if ring.target_count > 1 and ring.cavity_count < ring.target_count then
      bottlenecks[#bottlenecks + 1] = T("he-share", "Multiple targets sharing ring: add Accelerator Cavities or split low-energy recipes")
    end
    if ring.rigidity_cap <= BASE_RIGIDITY_MEV and ring.cavity_count >= 1 then
      bottlenecks[#bottlenecks + 1] = T("he-cap", "Ring rigidity capped at 100 MeV: cool Bending Magnets with >= 8 T Superconducting Coils for 500 MeV")
    end
  end

  return protection.augment_inspector_data(unit_number, {
    title = { "entity-name." .. rec.name },
    domain = "highenergy",
    status_text = status_text,
    status_level = status_level,
    metrics = metrics,
    bottlenecks = bottlenecks
  }, localised)
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  local kind = ACCEL_NAMES[entity.name]
  if not kind or kind == "target" then return nil end

  local p = entity.position
  local grid = bus.grid
  local dir = grid.snap_cardinal(entity.direction)
  local v = grid.dir_vector(dir)
  local col = { r = 0.90, g = 0.35, b = 1.00, a = 0.80 }

  if kind == "injector" then
    return {
      {
        type = "line",
        from = { x = p.x, y = p.y },
        to = { x = p.x + v.x * MAX_SEGMENT_TILES, y = p.y + v.y * MAX_SEGMENT_TILES },
        color = col,
        width = 2.5
      }
    }
  elseif kind == "magnet" or kind == "extractor" then
    local he = get_he()
    local records = kind == "magnet" and he.magnets or he.extractors
    local rec = entity.unit_number and records[entity.unit_number]
    local incoming = rec and rec.last_beam_dir
    local lines = {}
    local function ray(heading, length, color)
      local d = grid.dir_vector(heading)
      lines[#lines + 1] = {
        type = "line", from = p,
        to = { x = p.x + d.x * length, y = p.y + d.y * length },
        color = color, width = 2.5, draw_on_ground = false
      }
    end
    if not incoming then
      -- Before a beam arrives only the housing orientation is known.
      ray(dir, 1.8, col)
    else
      ray(grid.opposite(incoming), 2, col)
      if kind == "magnet" then
        local outgoing = compute_bend_exit(dir, incoming)
        if outgoing then ray(outgoing, 3, col) end
      else
        ray(incoming, 3, col)
        ray(compute_extractor_branch(dir, incoming), 3, { r = 1, g = 0.65, b = 0.9, a = 0.8 })
      end
    end
    return lines
  end

  return nil
end

return M
