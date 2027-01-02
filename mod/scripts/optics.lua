-- Factorio: Megastructures — Optical Engineering Runtime (Issue #28)
-- Event-driven 8-way optical raytracer, solar heliostats, mirrors, 50/50 & +-45 deg
-- refracting splitters, 7-way prism combiners with deterministic closed-loop convergence,
-- inline 2x..8x focusing condenser lenses, circuit optical shutters, coaxial underground
-- couplers, irradiance-gated thermal absorber ceiling T_max(I), consistent friendly/enemy
-- hazard irradiation (I >= 500 kW), pre-placement cursor danger preview, and non-plastic
-- 3-layer additive sprite beam rendering + dynamic lighting.

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")

local M = {}
local bus = nil

local BASE_EMITTER_ELEC_W    = 2.0e6     -- 2 MW base -> 1.4 MW beam
local CRYO_EMITTER_ELEC_W    = 4.0e6     -- 4 MW cooled -> 2.8 MW beam
local HELIOSTAT_PEAK_W       = 400.0e3   -- 400 kW daytime solar concentrator beam
local BASE_BEAM_RANGE        = 48.0      -- 48 tiles unfocused collimated span
local FOCUSED_BEAM_RANGE     = 16.0      -- 16 tiles post-lens focal span
local PER_TILE_RETENTION     = 0.995     -- P(L) = P0 * (0.995)^L
local MIRROR_EFFICIENCY      = 0.98
local SPLITTER_HALF_EFF      = 0.485     -- 50/50 split: 0.485 straight + 0.485 90 deg CW (= 0.97 total)
local REFRACT_EFFICIENCY     = 0.96      -- +-45 deg prism refraction: 0.96
local COMBINER_EFFICIENCY    = 0.96      -- 7-way prism convergence: 0.96 * sum(P_in)
local PRISM_RELAY_EFFICIENCY = 0.94      -- 7-way er-prism-tower idle/chainer relay efficiency
local LENS_EFFICIENCY        = 0.95
local UNDERGROUND_EFFICIENCY = 0.94
local MAX_UNDERGROUND_SPAN   = 6         -- up to 6 tiles gap (1..7 tile center distance)
local MAX_HOPS               = 32        -- Single-wave bounce limit for combiner-free mirror loops
local MAX_COMBINER_WAVES     = 160       -- Converges early when wave delta < 1.0 W (or cumulative output hits 200 MW)
local HARD_POWER_CAP_W       = 200.0e6   -- 200 MW deterministic ceiling
local MAX_FOCUS_FACTOR       = 8.0
local HAZARD_IRRADIANCE_W    = 500.0e3   -- 500 kW hazard irradiation threshold
local HAZARD_INTERVAL_TICKS  = 15        -- 0.25 s deterministic damage cadence
local PREVIEW_INTERVAL_TICKS = 6         -- 10 Hz cursor preview cadence
local PROCESSOR_MIN_W        = 500.0e3
local PROCESSOR_BASE_W       = 1.0e6
local ABSORBER_SPEC_HEAT     = 150.0e3
local ABSORBER_MAX_TEMP      = 1200.0

local EMITTERS = {
  ["er-laser-emitter"] = true
}

local HELIOSTATS = {
  ["er-solar-heliostat"] = true
}

local NODES = {
  ["er-optical-mirror"] = true,
  ["er-beam-splitter"]  = true,
  ["er-beam-combiner"]  = true,
  ["er-focusing-lens"]  = true,
  ["er-prism-tower"]    = true
}

local SHUTTERS = {
  ["er-optical-shutter"] = true
}

local UG_COUPLERS = {
  ["er-underground-optics"] = true
}

local RECEIVERS = {
  ["er-optical-absorber"]   = true,
  ["er-optical-pv"]         = true,
  ["er-optical-processor"]  = true,
  ["er-deep-crust-borehole"] = true,
  ["er-fusion-reactor"]     = true
}

-- Externally managed optical receivers (owned by megastructure_cores.lua):
-- receive beam telemetry (watts/focus/irradiance) without touching local_effect or hazard damage.
local EXTERNAL_MANAGED_RECEIVERS = {
  ["er-deep-crust-borehole"] = true,
  ["er-fusion-reactor"]      = true
}

local EIGHT_WAY_VARIATION_ENTITIES = {
  ["er-solar-heliostat"]    = true,
  ["er-optical-mirror"]     = true,
  ["er-beam-splitter"]      = true,
  ["er-beam-combiner"]      = true,
  ["er-underground-optics"] = true
}

local ROTATABLE_8WAY_ENTITIES = {
  ["er-solar-heliostat"]    = true,
  ["er-optical-mirror"]     = true,
  ["er-beam-splitter"]      = true,
  ["er-beam-combiner"]      = true,
  ["er-focusing-lens"]      = true,
  ["er-underground-optics"] = true,
  ["er-prism-tower"]        = true
}

local ALL_OPTICAL_ENTITIES = {
  ["er-laser-emitter"]      = true,
  ["er-solar-heliostat"]    = true,
  ["er-optical-mirror"]     = true,
  ["er-beam-splitter"]      = true,
  ["er-beam-combiner"]      = true,
  ["er-focusing-lens"]      = true,
  ["er-optical-shutter"]    = true,
  ["er-underground-optics"] = true,
  ["er-optical-absorber"]   = true,
  ["er-optical-pv"]         = true,
  ["er-optical-processor"]   = true,
  ["er-prism-tower"]         = true,
  ["er-deep-crust-borehole"] = true,
  ["er-fusion-reactor"]      = true
}

-- Low-profile ground lines & non-blocking entity types (beams at table height Z ~ 0.8 m pass cleanly above)
local LOW_PROFILE_NAMES = {
  ["er-shaft"]                 = true,
  ["er-clutch"]                = true,
  ["er-gearbox"]               = true,
  ["er-underground-shaft"]     = true,
  ["er-heat-pipe"]             = true,
  ["er-underground-heat-pipe"] = true,
  ["er-cooling-fin"]           = true,
  ["er-quality-hopper"]        = true,
  ["er-quality-hopper-2"]      = true,
  ["er-quality-hopper-4"]      = true,
  ["er-mass-driver-power"]     = true,
  ["er-heavy-artillery-power"] = true,
  ["small-lamp"]               = true
}

local LOW_PROFILE_TYPES = {
  ["transport-belt"]        = true,
  ["underground-belt"]      = true,
  ["splitter"]              = true,
  ["loader"]                = true,
  ["loader-1x1"]            = true,
  ["lane-splitter"]         = true,
  ["linked-belt"]           = true,
  ["pipe"]                  = true,
  ["pipe-to-ground"]        = true,
  ["infinity-pipe"]         = true,
  ["heat-pipe"]             = true,
  ["straight-rail"]         = true,
  ["half-diagonal-rail"]    = true,
  ["curved-rail-a"]         = true,
  ["curved-rail-b"]         = true,
  ["legacy-straight-rail"]  = true,
  ["legacy-curved-rail"]    = true,
  ["rail-signal"]           = true,
  ["rail-chain-signal"]     = true,
  ["electric-pole"]         = true,
  ["inserter"]              = true,
  ["character"]             = true,
  ["unit"]                  = true,
  ["spider-unit"]           = true,
  ["car"]                   = true,
  ["spider-vehicle"]        = true,
  ["locomotive"]            = true,
  ["cargo-wagon"]           = true,
  ["fluid-wagon"]           = true,
  ["artillery-wagon"]       = true,
  ["logistic-robot"]        = true,
  ["construction-robot"]    = true,
  ["combat-robot"]          = true,
  ["entity-ghost"]          = true,
  ["tile-ghost"]            = true,
  ["item-entity"]           = true,
  ["item-request-proxy"]    = true,
  ["deconstructible-tile-proxy"] = true,
  ["corpse"]                = true,
  ["character-corpse"]      = true,
  ["resource"]              = true,
  ["projectile"]            = true,
  ["beam"]                  = true,
  ["stream"]                = true,
  ["sticker"]               = true,
  ["smoke-with-trigger"]    = true,
  ["explosion"]             = true,
  ["fire"]                  = true,
  ["particle-source"]       = true,
  ["speech-bubble"]         = true,
  ["flying-text"]           = true,
  ["highlight-box"]         = true,
  ["arrow"]                 = true
}

local SPLITTER_MODE_LIST = { "split_50_50", "refract_45_cw", "refract_45_ccw" }

local function get_opt()
  return bus.storage.get().optics
end

local function clear_render_list(list)
  if not list then return end
  for i = #list, 1, -1 do
    local obj = list[i]
    if obj and obj.valid then
      obj.destroy()
    end
    list[i] = nil
  end
end

local function clear_renders(opt)
  clear_render_list(opt.render_ids)
end

-- ============================================================================
-- 8-Way Visual Sync & Shutter Circuit State
-- ============================================================================

local function sync_8way_visual(entity, rec)
  if not (entity and entity.valid) then return end
  local name = entity.name
  if EIGHT_WAY_VARIATION_ENTITIES[name] then
    pcall(function()
      entity.graphics_variation = bus.grid.variation_8way(entity.direction)
    end)
  elseif (name == "er-focusing-lens" or name == "er-prism-tower") and rec then
    local var_idx = math.floor(bus.grid.snap_8way(entity.direction) / 2)
    local prefix = (name == "er-prism-tower") and "er-prism-tower-crown-" or "er-focusing-lens-turret-"
    local sprite_name = prefix .. tostring(var_idx)
    if rec.turret_render and rec.turret_render.valid then
      pcall(function() rec.turret_render.sprite = sprite_name end)
    elseif rendering and rendering.draw_sprite and entity.surface and entity.surface.valid then
      rec.turret_render = rendering.draw_sprite{
        sprite = sprite_name,
        surface = entity.surface,
        target = entity,
        render_layer = "object"
      }
    end
  end
end

local function is_shutter_circuit_blocked(entity)
  if not (entity and entity.valid) then return false end
  if entity.disabled_by_control_behavior then return true end
  if entity.status == defines.entity_status.disabled_by_control_behavior then return true end
  if entity.get_control_behavior then
    local cb = entity.get_control_behavior()
    if cb then
      if cb.circuit_enable_disable and cb.circuit_condition and not cb.circuit_condition.fulfilled then
        return true
      end
      if cb.connect_to_logistic_network and cb.logistic_condition and not cb.logistic_condition.fulfilled then
        return true
      end
    end
  end
  return false
end

local function is_shutter_open(entity, sh_rec)
  if not (entity and entity.valid) then return false end
  if sh_rec and sh_rec.manual_open == false then
    return false
  end
  if (not sh_rec) or sh_rec.circuit_mode ~= false then
    if is_shutter_circuit_blocked(entity) then
      return false
    end
  end
  return true
end

local function sync_shutter_visual(sh_rec, open)
  if not (sh_rec and sh_rec.entity and sh_rec.entity.valid) then return end
  sh_rec.last_open = open
  if open then
    if sh_rec.closed_render and sh_rec.closed_render.valid then
      sh_rec.closed_render.destroy()
    end
    sh_rec.closed_render = nil
  else
    if not (sh_rec.closed_render and sh_rec.closed_render.valid) then
      if rendering and rendering.draw_sprite and sh_rec.entity.surface and sh_rec.entity.surface.valid then
        sh_rec.closed_render = rendering.draw_sprite{
          sprite = "er-optical-shutter-closed-overlay",
          surface = sh_rec.entity.surface,
          target = sh_rec.entity,
          render_layer = "higher-object-under"
        }
      end
    end
  end
end

-- ============================================================================
-- Source Power, Cooling & Lens Module Helpers
-- ============================================================================

local function is_emitter_cooled(entity)
  local cryo = bus and bus.modules and bus.modules.cryogenics
  if cryo then
    if cryo.get_piped_coolant_temp then
      local ok, temp_c = pcall(cryo.get_piped_coolant_temp, entity)
      if ok and temp_c and temp_c <= 0.0 then
        return true
      end
    end
    if cryo.is_entity_cooled then
      local ok, cooled = pcall(cryo.is_entity_cooled, entity)
      if ok and cooled then
        return true
      end
    end
  end
  -- Also check adjacent W/E fluid pipes directly abutting the 3x3 emitter for <= 0 C coolant
  local surf = entity.surface
  if surf and surf.valid and entity.position then
    local p = entity.position
    for _, off in ipairs({ { -2.0, 0.0 }, { 2.0, 0.0 }, { 0.0, -2.0 }, { 0.0, 2.0 } }) do
      local nbs = surf.find_entities_filtered{
        position = { p.x + off[1], p.y + off[2] },
        radius = 0.45
      }
      for i = 1, #nbs do
        local nb = nbs[i]
        if nb and nb.valid and (nb.fluids_count or 0) >= 1 then
          local f = nb.get_fluid(1)
          if f and (f.amount or 0) > 0.1 and (f.temperature or 15.0) <= 0.0 then
            return true
          end
        end
      end
    end
  end
  return false
end

local function get_emitter_output_watts(entity)
  if not (entity and entity.valid) then return 0, false end
  local cooled = is_emitter_cooled(entity)
  local target_elec_w = cooled and CRYO_EMITTER_ELEC_W or BASE_EMITTER_ELEC_W
  local target_j_per_tick = target_elec_w / 60.0

  if entity.power_usage ~= nil and math.abs((entity.power_usage or 0) - target_j_per_tick) > 1.0 then
    entity.power_usage = target_j_per_tick
  end

  local stored = entity.energy or 0
  if stored <= 0 then
    return 0, cooled
  end
  local supply_ratio = math.min(1.0, stored / math.max(1.0, target_j_per_tick))
  local beam_w = target_elec_w * supply_ratio * energy.LASER_EFFICIENCY
  return beam_w, cooled
end

local function compute_surface_daylight(surface)
  if not surface then return 1.0 end
  if surface.always_day then return 1.0 end
  local t = surface.daytime or 0.0
  local dp = surface.daytime_parameters
  local dusk    = (dp and dp.dusk)    or 0.25
  local evening = (dp and dp.evening) or 0.45
  local morning = (dp and dp.morning) or 0.55
  local dawn    = (dp and dp.dawn)    or 0.75

  if t < dusk or t >= dawn then
    return 1.0
  elseif t >= evening and t < morning then
    return 0.0
  elseif t >= dusk and t < evening then
    return math.max(0.0, 1.0 - (t - dusk) / math.max(1e-4, evening - dusk))
  else
    return math.max(0.0, (t - morning) / math.max(1e-4, dawn - morning))
  end
end

local function get_heliostat_output_watts(entity)
  if not (entity and entity.valid) then return 0 end
  local surf = entity.surface
  local daylight = compute_surface_daylight(surf)
  local solar_mult = (surf and surf.solar_power_multiplier) or 1.0
  return HELIOSTAT_PEAK_W * daylight * solar_mult
end

local function get_lens_module_multiplier(entity)
  if not (entity and entity.valid) then return 1.0 end
  local bonus = 0.0
  if entity.get_module_inventory then
    local inv = entity.get_module_inventory()
    if inv then
      for i = 1, #inv do
        local st = inv[i]
        if st and st.valid_for_read then
          local qname = (st.quality and st.quality.name) or "normal"
          local qproto = prototypes and prototypes.quality and prototypes.quality[qname]
          local qmult = (qproto and qproto.default_multiplier) or 1.0
          if st.name == "er-mod-precision-metrology" then
            -- Precision Metrology Rig aligns lens optics up to 4.0x multiplier (2.0 * 4.0 = 8.0x focus ceiling!)
            bonus = bonus + (1.50 * qmult) * st.count
          else
            local eff = st.prototype and st.prototype.module_effects
            if eff then
              local sp = (eff.speed and eff.speed > 0) and (eff.speed * qmult) or 0
              local pr = (eff.productivity and eff.productivity > 0) and (eff.productivity * 1.5 * qmult) or 0
              local ql = (eff.quality and eff.quality > 0) and (eff.quality * 15.0 * qmult) or 0
              local m_add = sp + pr + ql
              if m_add <= 0 then m_add = 0.25 end
              bonus = bonus + m_add * st.count
            else
              bonus = bonus + 0.35 * st.count
            end
          end
        end
      end
    end
  end
  if bonus <= 0 and entity.effects then
    local sp = math.max(0, entity.effects.speed or 0)
    local pr = math.max(0, (entity.effects.productivity or 0) * 1.5)
    local ql = math.max(0, (entity.effects.quality or 0) * 15.0)
    bonus = sp + pr + ql
  end
  return math.min(4.0, 1.0 + bonus)
end

-- Attainable thermal absorber ceiling: T_max(I) = min(1200, 150 + 0.35 * sqrt(I [W]))
function M.compute_absorber_tmax(irradiance_w)
  if (irradiance_w or 0) <= 0 then
    return 15.0
  end
  return math.min(ABSORBER_MAX_TEMP, 150.0 + 0.35 * math.sqrt(irradiance_w))
end

-- Deterministic hazard DPS for I >= 500 kW: DPS = 40 * (I / 500000)^0.85
function M.compute_hazard_dps(irradiance_w)
  if (irradiance_w or 0) < HAZARD_IRRADIANCE_W then
    return 0.0
  end
  return 40.0 * ((irradiance_w / HAZARD_IRRADIANCE_W) ^ 0.85)
end

-- ============================================================================
-- Obstacle Classification & Chunk-Cached Raytracing
-- ============================================================================

local function is_opaque_obstacle_entity(entity)
  if not (entity and entity.valid) then return false end
  local name = entity.name
  if ALL_OPTICAL_ENTITIES[name] or LOW_PROFILE_NAMES[name] then
    return false
  end
  local etype = entity.type
  if etype and LOW_PROFILE_TYPES[etype] then
    return false
  end
  if etype == "gate" and entity.is_opened and entity.is_opened() then
    return false
  end
  return true
end

local function make_obstacle_cache()
  return {} -- [surface_index] = { chunks = { [chunk_key] = { [tile_key] = LuaEntity } }, gates = { [tile_key] = LuaEntity } }
end

local CHUNK_OFFSET = 65536
local CHUNK_STRIDE = 131073

local function get_untracked_obstacle_at_tile(obs_cache, surface_index, tx, ty)
  local surf = game and game.surfaces and game.surfaces[surface_index]
  if not (surf and surf.valid and surf.find_entities_filtered) then
    return nil
  end
  local scache = obs_cache[surface_index]
  if not scache then
    scache = { chunks = {}, gates = {} }
    obs_cache[surface_index] = scache
  end
  local cx = math.floor(tx / 32)
  local cy = math.floor(ty / 32)
  local ckey = (cx + CHUNK_OFFSET) * CHUNK_STRIDE + (cy + CHUNK_OFFSET)
  local chunk_map = scache.chunks[ckey]
  if not chunk_map then
    chunk_map = {}
    scache.chunks[ckey] = chunk_map
    local gate_map = scache.gates
    local x0, y0 = cx * 32, cy * 32
    local ents = surf.find_entities_filtered{
      area = { { x0, y0 }, { x0 + 32, y0 + 32 } },
      collision_mask = "object"
    }
    local grid = bus.grid
    for i = 1, #ents do
      local e = ents[i]
      if e and e.valid and e.bounding_box then
        local is_gate = (e.type == "gate")
        local is_opaque = is_opaque_obstacle_entity(e)
        if is_opaque or is_gate then
          local bx1, by1, bx2, by2 = grid.entity_tile_bounds(e)
          local cx1 = math.max(x0, bx1)
          local cy1 = math.max(y0, by1)
          local cx2 = math.min(x0 + 31, bx2)
          local cy2 = math.min(y0 + 31, by2)
          for ox = cx1, cx2 do
            for oy = cy1, cy2 do
              local tk = grid.tile_key(ox, oy)
              if is_gate and not gate_map[tk] then
                gate_map[tk] = e
              end
              if is_opaque and not chunk_map[tk] then
                chunk_map[tk] = e
              end
            end
          end
        end
      end
    end
  end
  return chunk_map[bus.grid.tile_key(tx, ty)]
end

local function watch_tile(watch_map, surface_index, tx, ty)
  if not watch_map then return end
  local stiles = watch_map[surface_index]
  if not stiles then
    stiles = {}
    watch_map[surface_index] = stiles
  end
  stiles[bus.grid.tile_key(tx, ty)] = true
end

local function register_blocker_watch(opt, entity)
  if not (opt and entity and entity.valid and script and script.register_on_object_destroyed) then
    return
  end
  local ok, reg = pcall(script.register_on_object_destroyed, entity)
  if ok and reg then
    opt.watched_blockers[reg] = true
  end
end

-- Check if tile (tx, ty) has an optical component OR an opaque obstacle.
-- preview_ovr (optional): { tx1, ty1, tx2, ty2, kind, dir, mode, open }
local function classify_tile(opt, obs_cache, surface_index, tx, ty, ignore_unit, er_entities, preview_ovr)
  local grid = bus.grid

  if preview_ovr and ignore_unit ~= -1 then
    if tx >= preview_ovr.tx1 and tx <= preview_ovr.tx2 and ty >= preview_ovr.ty1 and ty <= preview_ovr.ty2 then
      return preview_ovr.role, -1, preview_ovr
    end
  end

  local cell = grid.get_units_at_tile(surface_index, tx, ty)
  if cell then
    local tracked_blocker = nil
    for unit in pairs(cell) do
      if unit ~= ignore_unit then
        local node = opt.nodes[unit]
        if node and node.entity and node.entity.valid then
          return "node", unit, node
        end
        local sh = opt.shutters[unit]
        if sh and sh.entity and sh.entity.valid then
          return "shutter", unit, sh
        end
        local ug = opt.ug_couplers[unit]
        if ug and ug.entity and ug.entity.valid then
          return "ug_coupler", unit, ug
        end
        local recv = opt.receivers[unit]
        if recv and recv.entity and recv.entity.valid then
          return "receiver", unit, recv
        end
        local em = opt.emitters[unit] or opt.heliostats[unit]
        if em and em.entity and em.entity.valid then
          return "source_body", unit, em.entity
        end
        local erec = er_entities and er_entities[unit]
        if erec and erec.entity and erec.entity.valid and is_opaque_obstacle_entity(erec.entity) then
          tracked_blocker = erec.entity
        end
      end
    end
    if tracked_blocker then
      return "obstacle", tracked_blocker.unit_number, tracked_blocker
    end
  end

  local untracked = get_untracked_obstacle_at_tile(obs_cache, surface_index, tx, ty)
  if untracked and untracked.valid then
    if not (ignore_unit and untracked.unit_number and untracked.unit_number == ignore_unit) then
      return "obstacle", untracked.unit_number, untracked
    end
  end

  return nil, nil, nil
end

local function is_tile_opaque_only(opt, obs_cache, surface_index, tx, ty, ignore_unit, er_entities)
  local kind, _, obj = classify_tile(opt, obs_cache, surface_index, tx, ty, ignore_unit, er_entities, nil)
  if kind == "obstacle" then
    return obj
  end
  return nil
end

-- Compute the leading exit footprint tile (sx, sy) and exact collinear world launch point
-- so 1x1, 2x2 (corner-centered), and 3x3 (tile-centered) entities trace along their true
-- 8-way geometric axis with zero 1-tile diagonal offset and zero internal self-steps.
local function source_launch_origin(entity_pos, kind, dir)
  local v = bus.grid.dir8_vector(dir)
  if kind == "er-solar-heliostat" or kind == "er-focusing-lens" or kind == "er-prism-tower" then
    local fx = entity_pos.x - math.floor(entity_pos.x)
    local fy = entity_pos.y - math.floor(entity_pos.y)
    if math.abs(fx - 0.5) < 0.25 and math.abs(fy - 0.5) < 0.25 then
      -- Off-grid / tile-centered fallback
      local tx, ty = bus.grid.pos_to_tile(entity_pos)
      return tx, ty, { x = tx + 0.5 + v.x * 0.5, y = ty + 0.5 + v.y * 0.5 }
    end
    -- Standard 2x2 integer corner (cx, cy) covering {cx-1, cx} x {cy-1, cy}
    local cx = math.floor(entity_pos.x + 0.25)
    local cy = math.floor(entity_pos.y + 0.25)
    local sx = (v.x < 0) and (cx - 1) or cx
    local sy = (v.y < 0) and (cy - 1) or cy
    return sx, sy, { x = sx + 0.5 + v.x * 0.25, y = sy + 0.5 + v.y * 0.25 }
  elseif kind == "er-laser-emitter" then
    -- 3x3 sits on tile center (tx+0.5, ty+0.5) covering {tx-1..tx+1} x {ty-1..ty+1}
    local tx, ty = bus.grid.pos_to_tile(entity_pos)
    local sx, sy = tx + v.x, ty + v.y
    return sx, sy, { x = sx + 0.5 + v.x * 0.25, y = sy + 0.5 + v.y * 0.25 }
  else
    local tx, ty = bus.grid.pos_to_tile(entity_pos)
    return tx, ty, { x = tx + 0.5, y = ty + 0.5 }
  end
end

local function find_underground_partner(opt, surface_index, start_tx, start_ty, dir, ignore_unit)
  local grid = bus.grid
  local v = grid.dir8_vector(dir)
  local opp = grid.opposite_8way(dir)
  local tx, ty = start_tx, start_ty

  -- Up to MAX_UNDERGROUND_SPAN (6) intervening tiles -> max 7 steps center-to-center
  for step = 1, MAX_UNDERGROUND_SPAN + 1 do
    tx = tx + v.x
    ty = ty + v.y
    local cell = grid.get_units_at_tile(surface_index, tx, ty)
    if cell then
      for unit in pairs(cell) do
        if unit ~= ignore_unit then
          local ug = opt.ug_couplers[unit]
          if ug and ug.entity and ug.entity.valid then
            local udir = grid.snap_8way(ug.entity.direction)
            if udir == dir or udir == opp then
              return unit, ug, tx, ty, step * v.step_len
            end
          end
        end
      end
    end
  end
  return nil, nil, nil, nil, 0
end

local function find_optical_hit_8way(opt, obs_cache, watch_map, surface_index, start_tx, start_ty, dir, max_dist, ignore_unit, preview_ovr)
  local grid = bus.grid
  local v = grid.dir8_vector(dir)
  local er_entities = bus.storage.get().entities
  local tx, ty = start_tx, start_ty
  local outside_dist = 0.0
  local max_steps = math.ceil(max_dist / v.step_len) + 6

  for _ = 1, max_steps do
    local next_tx = tx + v.x
    local next_ty = ty + v.y
    local cell = grid.get_units_at_tile(surface_index, next_tx, next_ty)
    local is_self = false
    if ignore_unit then
      if ignore_unit == -1 and preview_ovr then
        is_self = (next_tx >= preview_ovr.tx1 and next_tx <= preview_ovr.tx2
               and next_ty >= preview_ovr.ty1 and next_ty <= preview_ovr.ty2)
      elseif cell and cell[ignore_unit] then
        is_self = true
      end
    end

    if is_self then
      tx, ty = next_tx, next_ty
      watch_tile(watch_map, surface_index, tx, ty)
    else
      -- Check diagonal corner-clipping before stepping outside into (next_tx, next_ty)
      if v.diag then
        local fx_a, fy_a = tx + v.x, ty
        local fx_b, fy_b = tx, ty + v.y
        watch_tile(watch_map, surface_index, fx_a, fy_a)
        watch_tile(watch_map, surface_index, fx_b, fy_b)
        local oa = is_tile_opaque_only(opt, obs_cache, surface_index, fx_a, fy_a, ignore_unit, er_entities)
        local ob = is_tile_opaque_only(opt, obs_cache, surface_index, fx_b, fy_b, ignore_unit, er_entities)
        if oa and ob then
          return "corner_obstacle", nil, { oa, ob }, tx, ty, outside_dist + v.step_len * 0.5, {
            x = tx + 0.5 + v.x * 0.5,
            y = ty + 0.5 + v.y * 0.5
          }
        end
      end

      if outside_dist + v.step_len > max_dist + 1e-6 then
        return nil, nil, nil, tx, ty, outside_dist, {
          x = start_tx + 0.5 + v.x * (outside_dist / v.step_len + 0.5),
          y = start_ty + 0.5 + v.y * (outside_dist / v.step_len + 0.5)
        }
      end

      tx, ty = next_tx, next_ty
      outside_dist = outside_dist + v.step_len
      watch_tile(watch_map, surface_index, tx, ty)

      local kind, hit_unit, hit_obj = classify_tile(opt, obs_cache, surface_index, tx, ty, ignore_unit, er_entities, preview_ovr)
      if kind then
        return kind, hit_unit, hit_obj, tx, ty, outside_dist, nil
      end

      if outside_dist >= max_dist - 1e-6 then
        return nil, nil, nil, tx, ty, outside_dist, { x = tx + 0.5, y = ty + 0.5 }
      end
    end
  end

  return nil, nil, nil, tx, ty, outside_dist, { x = tx + 0.5, y = ty + 0.5 }
end

-- ============================================================================
-- Recursive Wave Raytracer & Multi-Wave Combiner Fixed-Point Solver
-- ============================================================================

local function trace_ray(ctx, src_tx, src_ty, from_pos, src_unit, src_force, dir, watts, focus, max_range, hops)
  if watts < 1.0 or hops > MAX_HOPS or max_range <= 0.05 then
    return
  end

  local grid = bus.grid
  dir = grid.snap_8way(dir)

  local kind, hit_unit, hit_obj, hit_tx, hit_ty, dist, custom_end = find_optical_hit_8way(
    ctx.opt, ctx.obs_cache, ctx.watch_map, ctx.surface_index,
    src_tx, src_ty, dir, max_range, src_unit, ctx.preview_ovr
  )

  if ctx.preview_ovr and (hit_unit == -1 or hit_obj == ctx.preview_ovr) then
    ctx.hit_candidate = true
  end

  local arrival_w = math.min(HARD_POWER_CAP_W, watts * (PER_TILE_RETENTION ^ math.max(0.0, dist)))
  if arrival_w < 1.0 then
    return
  end

  local to_pos = custom_end
  local blockers = nil

  if kind == "corner_obstacle" then
    blockers = hit_obj
  elseif kind == "obstacle" then
    blockers = { hit_obj }
    to_pos = { x = hit_tx + 0.5, y = hit_ty + 0.5 }
  elseif kind == "source_body" then
    to_pos = { x = hit_tx + 0.5, y = hit_ty + 0.5 }
  elseif kind == "node" and hit_obj.name == "er-focusing-lens" then
    -- Coaxial inline pass: keep exact ray axis (hit_tx + 0.5, hit_ty + 0.5) so 2x2 lens never jogs a 1x1 beam!
    to_pos = { x = hit_tx + 0.5, y = hit_ty + 0.5 }
  elseif hit_obj and hit_obj.entity and hit_obj.entity.valid then
    local hp = hit_obj.entity.position
    to_pos = { x = hp.x, y = hp.y }
  elseif hit_obj and hit_obj.position then
    to_pos = { x = hit_obj.position.x, y = hit_obj.position.y }
  elseif not to_pos then
    to_pos = { x = hit_tx + 0.5, y = hit_ty + 0.5 }
  end

  ctx.raw_segments[#ctx.raw_segments + 1] = {
    surface_index = ctx.surface_index,
    from = from_pos,
    to = to_pos,
    dir = dir,
    watts = arrival_w,
    focus = focus,
    irradiance = arrival_w * focus,
    force = src_force,
    hit_kind = kind,
    blockers = blockers
  }

  if blockers and not ctx.is_preview then
    for i = 1, #blockers do
      register_blocker_watch(ctx.opt, blockers[i])
    end
  end

  if not kind or kind == "obstacle" or kind == "corner_obstacle" or kind == "source_body" then
    return
  end

  if kind == "receiver" then
    if not ctx.is_preview then
      local acc = ctx.recv_acc[hit_unit]
      if not acc then
        acc = { watts = 0.0, irradiance = 0.0, max_focus = 1.0 }
        ctx.recv_acc[hit_unit] = acc
      end
      acc.watts = math.min(HARD_POWER_CAP_W, acc.watts + arrival_w)
      acc.irradiance = math.min(HARD_POWER_CAP_W * MAX_FOCUS_FACTOR, acc.irradiance + arrival_w * focus)
      if focus > acc.max_focus then acc.max_focus = focus end
      if hops > 0 and hit_obj.entity and hit_obj.entity.valid then
        ctx.stats.bounced_to_receiver = true
        ctx.stats.force = hit_obj.entity.force
      end
    end
    return
  end

  if kind == "shutter" then
    if not ctx.is_preview then
      hit_obj.last_in_watts = (hit_obj.last_in_watts or 0) + arrival_w
    end
    local open = hit_obj.is_preview_override and (hit_obj.open ~= false) or is_shutter_open(hit_obj.entity, hit_obj)
    if not open then
      -- Closed tungsten iris safely dumps 100% of beam at 0 W output and 0 self-damage
      if not ctx.is_preview then
        hit_obj.last_out_watts = 0
      end
      return
    end
    if not ctx.is_preview then
      hit_obj.last_out_watts = (hit_obj.last_out_watts or 0) + arrival_w
    end
    local next_range = (focus >= 2.0) and (max_range - dist) or BASE_BEAM_RANGE
    trace_ray(ctx, hit_tx, hit_ty, to_pos, hit_unit, src_force, dir, arrival_w, focus, next_range, hops + 1)
    return
  end

  if kind == "ug_coupler" then
    if not ctx.is_preview then
      hit_obj.last_in_watts = (hit_obj.last_in_watts or 0) + arrival_w
    end
    local cdir = grid.snap_8way(hit_obj.dir or hit_obj.entity.direction)
    if cdir ~= dir and cdir ~= grid.opposite_8way(dir) then
      return
    end
    local p_unit, p_rec, p_tx, p_ty, _ = find_underground_partner(
      ctx.opt, ctx.surface_index, hit_tx, hit_ty, dir, hit_unit
    )
    if not (p_rec and p_rec.entity and p_rec.entity.valid) then
      return
    end
    local out_w = arrival_w * UNDERGROUND_EFFICIENCY
    if not ctx.is_preview then
      hit_obj.last_out_watts = (hit_obj.last_out_watts or 0) + out_w
      hit_obj.paired_unit = p_unit
      p_rec.last_in_watts = (p_rec.last_in_watts or 0) + arrival_w
      p_rec.last_out_watts = (p_rec.last_out_watts or 0) + out_w
      p_rec.paired_unit = hit_unit
    end
    local ep = p_rec.entity.position
    local next_range = (focus >= 2.0) and (max_range - dist) or BASE_BEAM_RANGE
    trace_ray(ctx, p_tx, p_ty, { x = ep.x, y = ep.y }, p_unit, src_force, dir, out_w, focus, next_range, hops + 1)
    return
  end

  -- Optical Node (mirror, splitter, combiner, focusing-lens)
  local name = hit_obj.name
  local ndir = grid.snap_8way(hit_obj.dir or hit_obj.entity.direction)
  if not ctx.is_preview then
    hit_obj.last_in_watts = math.min(HARD_POWER_CAP_W, (hit_obj.last_in_watts or 0) + arrival_w)
  end

  if name == "er-optical-mirror" then
    local out_dir = grid.reflect_8way(ndir, dir)
    if not out_dir then return end
    local out_w = arrival_w * MIRROR_EFFICIENCY
    if not ctx.is_preview then
      hit_obj.last_out_watts = math.min(HARD_POWER_CAP_W, (hit_obj.last_out_watts or 0) + out_w)
    end
    local next_range = (focus >= 2.0) and (max_range - dist) or BASE_BEAM_RANGE
    trace_ray(ctx, hit_tx, hit_ty, to_pos, hit_unit, src_force, out_dir, out_w, focus, next_range, hops + 1)

  elseif name == "er-beam-splitter" then
    local mode = hit_obj.mode or "split_50_50"
    local next_range = (focus >= 2.0) and (max_range - dist) or BASE_BEAM_RANGE
    if mode == "refract_45_cw" then
      local out_dir = grid.rotate_cw_45(dir)
      local out_w = arrival_w * REFRACT_EFFICIENCY
      if not ctx.is_preview then
        hit_obj.exits = hit_obj.exits or {}
        hit_obj.exits[out_dir] = true
        hit_obj.last_out_watts = math.min(HARD_POWER_CAP_W, (hit_obj.last_out_watts or 0) + out_w)
      end
      trace_ray(ctx, hit_tx, hit_ty, to_pos, hit_unit, src_force, out_dir, out_w, focus, next_range, hops + 1)
    elseif mode == "refract_45_ccw" then
      local out_dir = grid.rotate_ccw_45(dir)
      local out_w = arrival_w * REFRACT_EFFICIENCY
      if not ctx.is_preview then
        hit_obj.exits = hit_obj.exits or {}
        hit_obj.exits[out_dir] = true
        hit_obj.last_out_watts = math.min(HARD_POWER_CAP_W, (hit_obj.last_out_watts or 0) + out_w)
      end
      trace_ray(ctx, hit_tx, hit_ty, to_pos, hit_unit, src_force, out_dir, out_w, focus, next_range, hops + 1)
    else -- split_50_50
      local cw_dir = grid.rotate_cw_90(dir)
      local half_w = arrival_w * SPLITTER_HALF_EFF
      if not ctx.is_preview then
        hit_obj.exits = hit_obj.exits or {}
        hit_obj.exits[dir] = true
        hit_obj.exits[cw_dir] = true
        hit_obj.last_out_watts = math.min(HARD_POWER_CAP_W, (hit_obj.last_out_watts or 0) + half_w * 2.0)
      end
      trace_ray(ctx, hit_tx, hit_ty, to_pos, hit_unit, src_force, dir, half_w, focus, next_range, hops + 1)
      trace_ray(ctx, hit_tx, hit_ty, to_pos, hit_unit, src_force, cw_dir, half_w, focus, next_range, hops + 1)
    end

  elseif name == "er-focusing-lens" then
    local mod_mult = hit_obj.mod_mult or (hit_obj.entity and get_lens_module_multiplier(hit_obj.entity)) or 1.0
    local out_w = arrival_w * LENS_EFFICIENCY
    local out_focus = math.min(MAX_FOCUS_FACTOR, focus * 2.0 * mod_mult)
    if not ctx.is_preview then
      hit_obj.last_out_watts = math.min(HARD_POWER_CAP_W, (hit_obj.last_out_watts or 0) + out_w)
      hit_obj.last_focus_out = out_focus
    end
    trace_ray(ctx, hit_tx, hit_ty, to_pos, hit_unit, src_force, dir, out_w, out_focus, FOCUSED_BEAM_RANGE, hops + 1)

  elseif name == "er-beam-combiner" then
    -- Accepts up to 7 incoming directions (all except head-on into exit face)
    if dir == grid.opposite_8way(ndir) then
      return
    end
    local cacc = ctx.combiner_wave[hit_unit]
    if not cacc then
      cacc = {
        watts = 0.0,
        weighted_focus = 0.0,
        eff = COMBINER_EFFICIENCY,
        hops = hops + 1,
        force = src_force,
        rec = hit_obj,
        tx = hit_tx,
        ty = hit_ty,
        pos = to_pos,
        dir = ndir
      }
      ctx.combiner_wave[hit_unit] = cacc
    end
    cacc.watts = cacc.watts + arrival_w
    cacc.weighted_focus = cacc.weighted_focus + arrival_w * focus
    if hops + 1 < cacc.hops then
      cacc.hops = hops + 1
    end

  elseif name == "er-prism-tower" then
    -- Accepts up to 7 incoming 8-way beams (all except head-on into outgoing relay aperture)
    if dir == grid.opposite_8way(ndir) then
      return
    end
    if not ctx.is_preview then
      hit_obj.beam_count = (hit_obj.beam_count or 0) + 1
      hit_obj.prism_irradiance = math.min(
        HARD_POWER_CAP_W * MAX_FOCUS_FACTOR,
        (hit_obj.prism_irradiance or 0) + arrival_w * focus
      )
      if focus > (hit_obj.last_focus_out or 1.0) then
        hit_obj.last_focus_out = focus
      end
    end
    -- When engaged with an enemy target (and not in dedicated relay mode), tower diverts 100%
    -- of converged beam power into target thermal-laser fire instead of relaying onward!
    local engaged_fire = (not ctx.is_preview)
      and (hit_obj.prism_engaged == true)
      and ((hit_obj.prism_mode or "auto") ~= "relay")
    if engaged_fire then
      return
    end
    local epos = (hit_obj.entity and hit_obj.entity.valid and hit_obj.entity.position) or hit_obj.position or to_pos
    local ltx, lty, lfpos = source_launch_origin(epos, "er-prism-tower", ndir)
    local cacc = ctx.combiner_wave[hit_unit]
    if not cacc then
      cacc = {
        watts = 0.0,
        weighted_focus = 0.0,
        eff = PRISM_RELAY_EFFICIENCY,
        hops = hops + 1,
        force = src_force,
        rec = hit_obj,
        tx = ltx,
        ty = lty,
        pos = lfpos,
        dir = ndir
      }
      ctx.combiner_wave[hit_unit] = cacc
    end
    cacc.watts = cacc.watts + arrival_w
    cacc.weighted_focus = cacc.weighted_focus + arrival_w * focus
    if hops + 1 < cacc.hops then
      cacc.hops = hops + 1
    end
  end
end

local function coalesce_segments(raw_segments)
  local merged = {}
  local by_key = {}

  for i = 1, #raw_segments do
    local seg = raw_segments[i]
    local k = string.format("%d:%.2f:%.2f:%.2f:%.2f",
      seg.surface_index, seg.from.x, seg.from.y, seg.to.x, seg.to.y)
    local cur = by_key[k]
    if not cur then
      cur = {
        surface_index = seg.surface_index,
        from = seg.from,
        to = seg.to,
        dir = seg.dir,
        watts = math.min(HARD_POWER_CAP_W, seg.watts),
        irradiance = math.min(HARD_POWER_CAP_W * MAX_FOCUS_FACTOR, seg.irradiance),
        focus = seg.focus,
        force = seg.force,
        hit_kind = seg.hit_kind,
        blockers = seg.blockers
      }
      by_key[k] = cur
      merged[#merged + 1] = cur
    else
      cur.watts = math.min(HARD_POWER_CAP_W, cur.watts + seg.watts)
      cur.irradiance = math.min(HARD_POWER_CAP_W * MAX_FOCUS_FACTOR, cur.irradiance + seg.irradiance)
      cur.focus = math.min(MAX_FOCUS_FACTOR, cur.irradiance / math.max(1.0, cur.watts))
      if seg.blockers and not cur.blockers then
        cur.blockers = seg.blockers
        cur.hit_kind = seg.hit_kind
      end
    end
  end

  return merged
end

local function build_hazard_segment_geom(seg)
  local ax, ay = seg.from.x, seg.from.y
  local bx, by = seg.to.x, seg.to.y
  local dx, dy = bx - ax, by - ay
  local len2 = dx * dx + dy * dy
  local len = math.sqrt(len2)

  -- Partition into <= 6-tile sub-AABBs so long diagonal rays never scan wide empty map squares
  local steps = math.max(1, math.ceil(len / 6.0))
  local sub_boxes = {}
  local pad = 0.85
  for s = 0, steps - 1 do
    local t0 = s / steps
    local t1 = (s + 1) / steps
    local x0 = ax + dx * t0
    local y0 = ay + dy * t0
    local x1 = ax + dx * t1
    local y1 = ay + dy * t1
    sub_boxes[#sub_boxes + 1] = {
      { math.min(x0, x1) - pad, math.min(y0, y1) - pad },
      { math.max(x0, x1) + pad, math.max(y0, y1) + pad }
    }
  end

  return {
    surface_index = seg.surface_index,
    ax = ax,
    ay = ay,
    dx = dx,
    dy = dy,
    len2 = math.max(1e-6, len2),
    irradiance = seg.irradiance,
    dps = M.compute_hazard_dps(seg.irradiance),
    force = seg.force,
    blockers = seg.blockers,
    sub_boxes = sub_boxes
  }
end

-- ============================================================================
-- Non-Plastic 3-Layer Additive Beam Rendering + Dynamic Illumination
-- ============================================================================

local function render_beam_segments(opt, segments)
  clear_renders(opt)
  if not (rendering and rendering.draw_sprite and rendering.draw_animation and rendering.draw_light) then
    return
  end

  local light_nodes = {}

  for i = 1, #segments do
    local seg = segments[i]
    local surf = game and game.surfaces and game.surfaces[seg.surface_index]
    if surf and surf.valid then
      local dx = seg.to.x - seg.from.x
      local dy = seg.to.y - seg.from.y
      local seg_len = math.sqrt(dx * dx + dy * dy)
      if seg_len > 0.08 then
        local mid = {
          x = (seg.from.x + seg.to.x) * 0.5,
          y = (seg.from.y + seg.to.y) * 0.5
        }
        -- er-optic-beam-halo/core are authored horizontally along PNG +X (pointing East at orientation = 0);
        -- atan2(dy, dx) / (2*pi) rotates +X clockwise onto the ray vector (dx, dy).
        local orient = ((math.atan2(dy, dx) / (2.0 * math.pi)) % 1.0)
        local focused = (seg.focus or 1.0) >= 2.0
        local power_norm = math.min(3.5, math.sqrt(math.max(0.05, seg.watts / 1.0e6)))
        local width_scale = math.max(0.55, math.min(2.35, (0.62 + 0.36 * power_norm) * (focused and 0.80 or 1.0)))
        local is_burning_hit = (seg.blockers ~= nil) and (seg.irradiance >= HAZARD_IRRADIANCE_W)

        -- Industrial non-plastic palette: warm tungsten-amber (thermal/solar/collimated) vs deep steel-cyan (focused coherent)
        local halo_tint = focused
          and { r = 0.28, g = 0.70, b = 0.88, a = 0.24 }
          or  { r = 0.92, g = 0.55, b = 0.20, a = 0.25 }
        local core_tint = focused
          and { r = 0.72, g = 0.93, b = 1.00, a = 0.92 }
          or  { r = 1.00, g = 0.82, b = 0.46, a = 0.92 }
        local flare_tint = is_burning_hit
          and { r = 1.00, g = 0.45, b = 0.16, a = 0.95 }
          or (focused
            and { r = 0.62, g = 0.90, b = 1.00, a = 0.85 }
            or  { r = 1.00, g = 0.74, b = 0.34, a = 0.85 })
        local light_color = is_burning_hit
          and { r = 1.00, g = 0.52, b = 0.22 }
          or (focused
            and { r = 0.52, g = 0.86, b = 1.00 }
            or  { r = 1.00, g = 0.74, b = 0.38 })

        -- Layer 1: Wide soft atmospheric scatter halo
        opt.render_ids[#opt.render_ids + 1] = rendering.draw_sprite{
          sprite = "er-optic-beam-halo",
          surface = surf,
          target = mid,
          x_scale = seg_len,
          y_scale = width_scale * 1.48,
          orientation = orient,
          tint = halo_tint,
          render_layer = "light-effect"
        }

        -- Layer 2: 16-frame animated collimated core with longitudinal plasma shimmer
        opt.render_ids[#opt.render_ids + 1] = rendering.draw_animation{
          animation = "er-optic-beam-core",
          surface = surf,
          target = mid,
          x_scale = seg_len,
          y_scale = width_scale,
          orientation = orient,
          tint = core_tint,
          animation_speed = focused and 0.65 or 0.45,
          render_layer = "light-effect"
        }

        -- Layer 3: Impact / optical node hot-spot flare
        local flare_scale = math.max(0.45, math.min(1.45, (is_burning_hit and 0.78 or 0.52) + 0.22 * power_norm))
        opt.render_ids[#opt.render_ids + 1] = rendering.draw_animation{
          animation = "er-optic-beam-flare",
          surface = surf,
          target = seg.to,
          x_scale = flare_scale,
          y_scale = flare_scale,
          tint = flare_tint,
          animation_speed = is_burning_hit and 0.75 or 0.40,
          render_layer = "light-effect"
        }

        -- Dynamic lighting on impact / node points (deduplicated per tile)
        local lkey = string.format("%d:%d:%d", seg.surface_index, math.floor(seg.to.x), math.floor(seg.to.y))
        if not light_nodes[lkey] then
          light_nodes[lkey] = true
          opt.render_ids[#opt.render_ids + 1] = rendering.draw_light{
            sprite = "utility/light_medium",
            surface = surf,
            target = seg.to,
            scale = math.max(1.2, math.min(3.4, 1.3 + 0.6 * power_norm)),
            intensity = math.max(0.35, math.min(0.85, 0.40 + 0.18 * power_norm)),
            minimum_darkness = 0.0,
            color = light_color
          }
        end

        if seg_len >= 6.0 then
          opt.render_ids[#opt.render_ids + 1] = rendering.draw_light{
            sprite = "utility/light_medium",
            surface = surf,
            target = mid,
            scale = math.max(1.5, math.min(4.2, seg_len * 0.22)),
            intensity = 0.30,
            minimum_darkness = 0.0,
            color = light_color
          }
        end
      end
    end
  end
end

-- ============================================================================
-- Full Event-Driven Beam Graph Rebuild
-- ============================================================================

local function propagate_combiner_waves(opt, obs_cache, watch_map, combiner_wave_by_surf, raw_segments_all, recv_acc, stats, is_preview, preview_ovr, hit_tracker)
  local combiner_cum_out = {}

  for _ = 1, MAX_COMBINER_WAVES do
    local any_wave = false
    local next_by_surf = {}

    for sidx, cwave in pairs(combiner_wave_by_surf) do
      for cunit, cacc in pairs(cwave) do
        local crec = cacc.rec or opt.nodes[cunit]
        local valid_crec = crec and (crec.is_preview_override or (crec.entity and crec.entity.valid))
        if valid_crec and cacc.watts >= 1.0 then
          local prev_cum = combiner_cum_out[cunit] or 0.0
          local headroom = math.max(0.0, HARD_POWER_CAP_W - prev_cum)
          local out_w = math.min(headroom, cacc.watts * (cacc.eff or COMBINER_EFFICIENCY))
          if out_w >= 1.0 then
            any_wave = true
            combiner_cum_out[cunit] = prev_cum + out_w
            local avg_focus = math.min(MAX_FOCUS_FACTOR, cacc.weighted_focus / math.max(1.0, cacc.watts))
            if not is_preview then
              crec.last_out_watts = combiner_cum_out[cunit]
              crec.last_focus_out = avg_focus
            end

            next_by_surf[sidx] = next_by_surf[sidx] or {}
            local ctx = {
              opt = opt,
              obs_cache = obs_cache,
              watch_map = watch_map,
              surface_index = sidx,
              raw_segments = raw_segments_all,
              combiner_wave = next_by_surf[sidx],
              recv_acc = recv_acc,
              stats = stats,
              is_preview = is_preview,
              preview_ovr = preview_ovr,
              hit_candidate = false
            }
            local next_range = (avg_focus >= 2.0) and FOCUSED_BEAM_RANGE or BASE_BEAM_RANGE
            local cforce = cacc.force or (crec.entity and crec.entity.valid and crec.entity.force) or nil
            -- Per-wave independent hop budget (hops = 1) so closed feedback loops converge
            -- geometrically to < 1 W or HARD_POWER_CAP_W without premature MAX_HOPS truncation.
            trace_ray(ctx, cacc.tx, cacc.ty, cacc.pos, cunit, cforce,
              cacc.dir, out_w, avg_focus, next_range, 1)
            if hit_tracker and ctx.hit_candidate then
              hit_tracker.hit_candidate = true
            end
          end
        end
      end
    end

    if not any_wave then
      break
    end
    combiner_wave_by_surf = next_by_surf
  end
end

local function rebuild_beam_graph(opt)
  -- Reset node, shutter, coupler & receiver metrics
  for unit, rec in pairs(opt.nodes) do
    if not (rec.entity and rec.entity.valid) then
      if rec.turret_render and rec.turret_render.valid then rec.turret_render.destroy() end
      opt.nodes[unit] = nil
    else
      rec.exits = nil
      rec.last_in_watts = 0
      rec.last_out_watts = 0
      rec.last_focus_out = 1.0
      rec.beam_count = 0
      rec.prism_irradiance = 0
      if rec.name == "er-focusing-lens" then
        rec.mod_mult = get_lens_module_multiplier(rec.entity)
      end
    end
  end
  for unit, rec in pairs(opt.shutters) do
    if not (rec.entity and rec.entity.valid) then
      if rec.closed_render and rec.closed_render.valid then rec.closed_render.destroy() end
      opt.shutters[unit] = nil
    else
      rec.last_in_watts = 0
      rec.last_out_watts = 0
      sync_shutter_visual(rec, is_shutter_open(rec.entity, rec))
    end
  end
  for unit, rec in pairs(opt.ug_couplers) do
    if not (rec.entity and rec.entity.valid) then
      opt.ug_couplers[unit] = nil
    else
      rec.last_in_watts = 0
      rec.last_out_watts = 0
      rec.paired_unit = nil
    end
  end
  for unit, rec in pairs(opt.receivers) do
    if not (rec.entity and rec.entity.valid) then
      opt.receivers[unit] = nil
    else
      rec.watts = 0
      rec.focus = 1.0
      rec.irradiance = 0
      rec.t_max = 15.0
    end
  end

  opt.watched_tiles = {}
  opt.watched_blockers = {}
  opt.watched_gates = {}
  local obs_cache = make_obstacle_cache()
  local raw_segments_all = {}
  local recv_acc = {}
  local stats = { bounced_to_receiver = false, force = nil }
  local combiner_wave_by_surf = {}

  -- Wave 0a: powered laser emitters
  for unit, rec in pairs(opt.emitters) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      opt.emitters[unit] = nil
    else
      local beam_w, cooled = get_emitter_output_watts(ent)
      rec.beam_watts = beam_w
      rec.cooled = cooled
      if beam_w >= 1.0 then
        local sidx = ent.surface_index
        combiner_wave_by_surf[sidx] = combiner_wave_by_surf[sidx] or {}
        local ctx = {
          opt = opt,
          obs_cache = obs_cache,
          watch_map = opt.watched_tiles,
          surface_index = sidx,
          raw_segments = raw_segments_all,
          combiner_wave = combiner_wave_by_surf[sidx],
          recv_acc = recv_acc,
          stats = stats,
          is_preview = false
        }
        local dir = bus.grid.snap_8way(ent.direction)
        local sx, sy, fpos = source_launch_origin(ent.position, "er-laser-emitter", dir)
        trace_ray(ctx, sx, sy, fpos, unit, ent.force, dir, beam_w, 1.0, BASE_BEAM_RANGE, 0)
      end
    end
  end

  -- Wave 0b: daytime solar heliostats
  for unit, rec in pairs(opt.heliostats) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      opt.heliostats[unit] = nil
    else
      local beam_w = get_heliostat_output_watts(ent)
      rec.beam_watts = beam_w
      if beam_w >= 1.0 then
        local sidx = ent.surface_index
        combiner_wave_by_surf[sidx] = combiner_wave_by_surf[sidx] or {}
        local ctx = {
          opt = opt,
          obs_cache = obs_cache,
          watch_map = opt.watched_tiles,
          surface_index = sidx,
          raw_segments = raw_segments_all,
          combiner_wave = combiner_wave_by_surf[sidx],
          recv_acc = recv_acc,
          stats = stats,
          is_preview = false
        }
        local dir = bus.grid.snap_8way(ent.direction)
        local sx, sy, fpos = source_launch_origin(ent.position, "er-solar-heliostat", dir)
        trace_ray(ctx, sx, sy, fpos, unit, ent.force, dir, beam_w, 1.0, BASE_BEAM_RANGE, 0)
      end
    end
  end

  -- Waves 1..MAX_COMBINER_WAVES: iterative fixed-point propagation for cascaded & closed-loop combiners
  propagate_combiner_waves(opt, obs_cache, opt.watched_tiles, combiner_wave_by_surf,
    raw_segments_all, recv_acc, stats, false, nil, nil)

  -- Record watched gate open/close states along active beam tiles so gate toggling triggers opt.dirty
  for sidx, stiles in pairs(opt.watched_tiles) do
    local sgates = obs_cache[sidx] and obs_cache[sidx].gates
    if sgates then
      for tk in pairs(stiles) do
        local g = sgates[tk]
        if g and g.valid and g.unit_number and not opt.watched_gates[g.unit_number] then
          opt.watched_gates[g.unit_number] = {
            entity = g,
            opened = (g.is_opened and g.is_opened()) or false
          }
        end
      end
    end
  end

  -- Store receiver totals & absorber attainable ceiling T_max(I)
  for unit, acc in pairs(recv_acc) do
    local rec = opt.receivers[unit]
    if rec and acc.watts > 0 then
      rec.watts = acc.watts
      rec.irradiance = acc.irradiance
      rec.focus = math.min(MAX_FOCUS_FACTOR, acc.irradiance / math.max(1.0, acc.watts))
      rec.t_max = M.compute_absorber_tmax(acc.irradiance)
    end
  end

  local segments = coalesce_segments(raw_segments_all)
  render_beam_segments(opt, segments)

  -- Pre-filter hazard segments (I >= 500 kW) for bounded 15-tick irradiation
  local hazards = {}
  for i = 1, #segments do
    local seg = segments[i]
    if (seg.irradiance or 0) >= HAZARD_IRRADIANCE_W then
      hazards[#hazards + 1] = build_hazard_segment_geom(seg)
    end
  end
  opt.hazard_segments = hazards
  opt.active_segments = segments
  opt.last_segment_count = #segments
  opt.rebuild_count = (opt.rebuild_count or 0) + 1
  opt.dirty = false

  if stats.bounced_to_receiver and stats.force then
    local ms = bus.modules.milestones
    if ms and ms.trigger then
      ms.trigger(stats.force, "first_optical_bounce")
    end
  end
end

-- ============================================================================
-- Receiver Application & Consistent Hazard Irradiation (Buildings + Enemies)
-- ============================================================================

local function apply_receivers(opt, tick, dt_ticks)
  local eff_dt = dt_ticks
  if opt.last_sim_tick ~= nil then
    eff_dt = math.max(0, math.min(120, tick - opt.last_sim_tick))
  end
  opt.last_sim_tick = tick
  local dt_s = eff_dt / 60.0
  local thermal = bus.modules.thermal

  for unit, rec in pairs(opt.receivers) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      opt.receivers[unit] = nil
    else
      local watts = rec.watts or 0
      local focus = rec.focus or 1.0
      local irradiance = rec.irradiance or (watts * focus)

      if EXTERNAL_MANAGED_RECEIVERS[rec.name] then
        -- Managed externally by megastructure_cores.lua; keep watts/focus/irradiance telemetry only
      elseif rec.name == "er-optical-absorber" then
        local heat_w = watts * energy.OPTICAL_ABSORBER_EFFICIENCY
        local t_max = M.compute_absorber_tmax(irradiance)
        rec.thermal_watts = heat_w
        rec.t_max = t_max
        if heat_w > 0 and dt_s > 0 then
          local joules = heat_w * dt_s
          if thermal and thermal.add_heat_joules then
            thermal.add_heat_joules(ent, joules, t_max)
          else
            local cur_t = ent.temperature or 15.0
            if cur_t < t_max then
              ent.temperature = math.min(t_max, cur_t + (joules / ABSORBER_SPEC_HEAT))
            end
          end
        end

      elseif rec.name == "er-optical-pv" then
        local elec_w = watts * energy.OPTICAL_PV_EFFICIENCY
        rec.electric_watts = elec_w
        ent.power_production = elec_w / 60.0

      elseif rec.name == "er-optical-processor" then
        if watts < PROCESSOR_MIN_W then
          ent.disabled_by_script = true
          ent.local_effect = nil
          ent.custom_status = {
            diode = defines.entity_status_diode.red,
            label = { "er-advanced.op-required", energy.format_watts(watts) }
          }
          rec.speed_mult = 0
          rec.prod_bonus = 0
        else
          local speed_mult = watts / PROCESSOR_BASE_W
          local prod_bonus = (focus >= 2.0) and 0.25 or 0.0
          -- Issue #37 Semiconductor Precision Lithography Thermal Stability Bonus:
          -- Active cryogenic or forced-airflow cooling on a focused (>=2.0x) lithography stage boosts speed +15%.
          if focus >= 2.0 then
            local cryo = bus and bus.modules and bus.modules.cryogenics
            local pneu = bus and bus.modules and bus.modules.pneumatic
            local cooled = (cryo and cryo.is_entity_cooled and select(1, cryo.is_entity_cooled(ent)))
              or ((pneu and pneu.get_entity_airflow and (pneu.get_entity_airflow(ent) or 0) >= 0.25))
            if cooled then
              speed_mult = speed_mult * 1.15
              rec.litho_cooled = true
            else
              rec.litho_cooled = false
            end
          else
            rec.litho_cooled = false
          end
          local speed_bonus = math.max(energy.MIN_SPEED_BONUS, math.min(energy.MAX_SPEED_BONUS, speed_mult - 1.0))
          ent.disabled_by_script = false
          ent.custom_status = nil
          ent.local_effect = {
            speed = speed_bonus,
            productivity = prod_bonus
          }
          rec.speed_mult = speed_mult
          rec.prod_bonus = prod_bonus
        end
      end
    end
  end
end

local function deal_dual_beam_damage(target, total_dmg, attacker_force)
  if not (target and target.valid and total_dmg > 0) then return false end
  if not (target.is_entity_with_health and target.destructible) then return false end
  local force = attacker_force or (game and game.forces and game.forces["neutral"]) or "neutral"
  local half = total_dmg * 0.5
  pcall(function() target.damage(half, force, "laser") end)
  if target.valid then
    pcall(function() target.damage(half, force, "fire") end)
  end
  return not target.valid
end

local function point_to_segment_dist2(px, py, ax, ay, dx, dy, len2)
  local t = ((px - ax) * dx + (py - ay) * dy) / len2
  if t < 0.0 then t = 0.0 elseif t > 1.0 then t = 1.0 end
  local cx = ax + t * dx
  local cy = ay + t * dy
  local ex = px - cx
  local ey = py - cy
  return ex * ex + ey * ey
end

local function apply_hazard_irradiation(opt, dt_s)
  local hazards = opt.hazard_segments
  if not hazards or #hazards == 0 or dt_s <= 0 then return end

  local any_destroyed = false
  local pending_unit_hits = {}
  local pending_unit_order = {}

  for i = 1, #hazards do
    local h = hazards[i]
    local total_dmg = (h.dps or 0) * dt_s
    if total_dmg > 0 then
      -- 1. Blocking non-optical buildings (consistent across ALL forces, including player walls/machines!)
      if h.blockers then
        local share = total_dmg / #h.blockers
        for b_idx = 1, #h.blockers do
          local b = h.blockers[b_idx]
          if b and b.valid then
            if deal_dual_beam_damage(b, share, h.force) then
              any_destroyed = true
            end
          else
            any_destroyed = true
          end
        end
      end

      -- 2. Mobile enemies inside narrow segment sub-boxes within perpendicular beam corridor
      -- Deduplicated across crossing beams using order-independent max segment damage!
      local surf = game and game.surfaces and game.surfaces[h.surface_index]
      if surf and surf.valid and surf.find_entities_filtered then
        local src_force = h.force
        for sb = 1, #h.sub_boxes do
          local units = surf.find_entities_filtered{
            area = h.sub_boxes[sb],
            type = { "unit", "spider-unit" }
          }
          for u_idx = 1, #units do
            local u = units[u_idx]
            if u and u.valid then
              local is_foe = true
              if src_force and src_force.valid and u.force and u.force.valid then
                is_foe = src_force.is_enemy(u.force) or (u.force.name == "enemy")
              end
              if is_foe then
                local up = u.position
                local r_ent = (u.get_radius and u.get_radius()) or 0.45
                local max_d = 0.75 + r_ent
                if point_to_segment_dist2(up.x, up.y, h.ax, h.ay, h.dx, h.dy, h.len2) <= max_d * max_d then
                  local u_key = u.unit_number or tostring(u)
                  local prev = pending_unit_hits[u_key]
                  if not prev then
                    pending_unit_hits[u_key] = { entity = u, dmg = total_dmg, force = src_force }
                    pending_unit_order[#pending_unit_order + 1] = u_key
                  elseif total_dmg > prev.dmg then
                    prev.dmg = total_dmg
                    prev.force = src_force
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  for idx = 1, #pending_unit_order do
    local hit = pending_unit_hits[pending_unit_order[idx]]
    if hit and hit.entity and hit.entity.valid then
      deal_dual_beam_damage(hit.entity, hit.dmg, hit.force)
    end
  end

  if any_destroyed then
    opt.dirty = true
    rebuild_beam_graph(opt)
  end
end

-- ============================================================================
-- Pre-Placement Danger Preview (trace_preview + Live Cursor Hazard Reticles)
-- ============================================================================

local function snap_placement_box(pos, kind)
  local two_by_two = (kind == "er-solar-heliostat" or kind == "er-focusing-lens"
                   or kind == "er-optical-absorber" or kind == "er-optical-pv"
                   or kind == "er-prism-tower")
  local three_by_three = (kind == "er-laser-emitter" or kind == "er-optical-processor")
  if two_by_two then
    local cx = math.floor((pos.x or pos[1]) + 0.5)
    local cy = math.floor((pos.y or pos[2]) + 0.5)
    return { x = cx, y = cy }, cx - 1, cy - 1, cx, cy, 0.75
  elseif three_by_three then
    local tx = math.floor(pos.x or pos[1])
    local ty = math.floor(pos.y or pos[2])
    return { x = tx + 0.5, y = ty + 0.5 }, tx - 1, ty - 1, tx + 1, ty + 1, 1.25
  else
    local tx = math.floor(pos.x or pos[1])
    local ty = math.floor(pos.y or pos[2])
    return { x = tx + 0.5, y = ty + 0.5 }, tx, ty, tx, ty, 0.0
  end
end

-- Exported peer API (master_design_spec.md §6.3):
-- optics.trace_preview(surface, pos, dir, kind) -> segments, hazard_entities
function M.trace_preview(surface, pos, dir, kind)
  if not (surface and surface.valid and pos and ALL_OPTICAL_ENTITIES[kind]) then
    return {}, {}
  end
  if RECEIVERS[kind] then
    return {}, {}
  end

  local opt = get_opt()
  local grid = bus.grid
  local sidx = surface.index
  local d8 = grid.snap_8way(dir or 0)
  local cpos, tx1, ty1, tx2, ty2 = snap_placement_box(pos, kind)
  local obs_cache = make_obstacle_cache()
  local raw_segments = {}
  local combiner_wave = {}
  local force = (game and game.forces and game.forces["player"]) or nil

  local ctx = {
    opt = opt,
    obs_cache = obs_cache,
    watch_map = nil,
    surface_index = sidx,
    raw_segments = raw_segments,
    combiner_wave = combiner_wave,
    recv_acc = {},
    stats = {},
    is_preview = true,
    preview_ovr = nil,
    hit_candidate = false
  }

  if kind == "er-laser-emitter" or kind == "er-solar-heliostat" then
    local daylight = compute_surface_daylight(surface)
    local solar_mult = surface.solar_power_multiplier or 1.0
    local p0 = (kind == "er-laser-emitter")
      and (BASE_EMITTER_ELEC_W * energy.LASER_EFFICIENCY)
      or  (HELIOSTAT_PEAK_W * daylight * solar_mult)
    ctx.preview_ovr = {
      role = "source_body",
      name = kind,
      dir = d8,
      position = cpos,
      tx1 = tx1,
      ty1 = ty1,
      tx2 = tx2,
      ty2 = ty2,
      is_preview_override = true
    }
    local sx, sy, fpos = source_launch_origin(cpos, kind, d8)
    trace_ray(ctx, sx, sy, fpos, -1, force, d8, p0, 1.0, BASE_BEAM_RANGE, 0)
    propagate_combiner_waves(opt, obs_cache, nil, { [sidx] = ctx.combiner_wave },
      raw_segments, ctx.recv_acc, ctx.stats, true, ctx.preview_ovr, ctx)
  else
    -- Simulate inserting this optical routing node into the live beam field
    local role = NODES[kind] and "node" or (SHUTTERS[kind] and "shutter" or "ug_coupler")
    ctx.preview_ovr = {
      role = role,
      name = kind,
      dir = d8,
      position = cpos,
      tx1 = tx1,
      ty1 = ty1,
      tx2 = tx2,
      ty2 = ty2,
      mode = "split_50_50",
      open = true,
      is_preview_override = true
    }

    -- 1) Re-trace live powered emitters & heliostats on this surface through the candidate node
    for unit, rec in pairs(opt.emitters) do
      local ent = rec.entity
      if ent and ent.valid and ent.surface_index == sidx then
        local bw = get_emitter_output_watts(ent)
        if bw >= 1.0 then
          local edir = grid.snap_8way(ent.direction)
          local sx, sy, fpos = source_launch_origin(ent.position, "er-laser-emitter", edir)
          trace_ray(ctx, sx, sy, fpos, unit, ent.force, edir, bw, 1.0, BASE_BEAM_RANGE, 0)
        end
      end
    end
    for unit, rec in pairs(opt.heliostats) do
      local ent = rec.entity
      if ent and ent.valid and ent.surface_index == sidx then
        local bw = get_heliostat_output_watts(ent)
        if bw >= 1.0 then
          local edir = grid.snap_8way(ent.direction)
          local sx, sy, fpos = source_launch_origin(ent.position, "er-solar-heliostat", edir)
          trace_ray(ctx, sx, sy, fpos, unit, ent.force, edir, bw, 1.0, BASE_BEAM_RANGE, 0)
        end
      end
    end

    -- Propagate combiner waves using identical fixed-point headroom & wave budget as rebuild_beam_graph
    propagate_combiner_waves(opt, obs_cache, nil, { [sidx] = ctx.combiner_wave },
      raw_segments, ctx.recv_acc, ctx.stats, true, ctx.preview_ovr, ctx)

    -- If no live ray actually hit the candidate node, project a nominal 1.4 MW reference ray
    if not ctx.hit_candidate then
      raw_segments = {}
      ctx.raw_segments = raw_segments
      ctx.combiner_wave = {}
      ctx.preview_ovr = nil
      local ref_w = BASE_EMITTER_ELEC_W * energy.LASER_EFFICIENCY
      local sx, sy, fpos = source_launch_origin(cpos, kind, d8)
      if kind == "er-optical-mirror" then
        local n_out = (d8 + 6) % 16
        trace_ray(ctx, sx, sy, fpos, -1, force, n_out, ref_w * MIRROR_EFFICIENCY, 1.0, BASE_BEAM_RANGE, 1)
      elseif kind == "er-focusing-lens" then
        trace_ray(ctx, sx, sy, fpos, -1, force, d8, ref_w * LENS_EFFICIENCY, 2.0, FOCUSED_BEAM_RANGE, 1)
      else
        trace_ray(ctx, sx, sy, fpos, -1, force, d8, ref_w, 1.0, BASE_BEAM_RANGE, 1)
      end
      propagate_combiner_waves(opt, obs_cache, nil, { [sidx] = ctx.combiner_wave },
        raw_segments, ctx.recv_acc, ctx.stats, true, nil, nil)
    end
  end

  local segments = coalesce_segments(raw_segments)
  local hazard_entities = {}
  local seen_ent = {}

  for i = 1, #segments do
    local seg = segments[i]
    if (seg.irradiance or 0) >= HAZARD_IRRADIANCE_W and seg.blockers then
      for b = 1, #seg.blockers do
        local ent = seg.blockers[b]
        if ent and ent.valid then
          local key = ent.unit_number or tostring(ent)
          if not seen_ent[key] then
            seen_ent[key] = true
            hazard_entities[#hazard_entities + 1] = ent
          end
        end
      end
    end
  end

  return segments, hazard_entities
end

local function get_player_held_optical_kind(player)
  if not (player and player.valid) then return nil end
  local st = player.cursor_stack
  if st and st.valid_for_read then
    local proto = st.prototype
    local pr = proto and proto.place_result
    local ename = pr and pr.name or st.name
    if ALL_OPTICAL_ENTITIES[ename] and not RECEIVERS[ename] then
      return ename
    end
  end
  local gh = player.cursor_ghost
  if gh then
    local gproto = gh.name
    local item_p = type(gproto) == "string" and prototypes.item[gproto] or gproto
    local ename = (item_p and item_p.place_result and item_p.place_result.name)
      or (type(gproto) == "string" and gproto) or (gproto and gproto.name)
    if ename and ALL_OPTICAL_ENTITIES[ename] and not RECEIVERS[ename] then
      return ename
    end
  end
  return nil
end

local function clear_player_preview(opt, player_index)
  local ps = opt.preview_players and opt.preview_players[player_index]
  if ps and ps.renders then
    clear_render_list(ps.renders)
  end
end

local function draw_pulsing_hazard_reticle(renders, player, surface, entity, tick)
  if not (rendering and rendering.draw_circle and rendering.draw_line and entity and entity.valid) then
    return
  end
  local bb = entity.selection_box or entity.bounding_box
  if not bb then return end
  local cx = (bb.left_top.x + bb.right_bottom.x) * 0.5
  local cy = (bb.left_top.y + bb.right_bottom.y) * 0.5
  local hw = math.max(0.5, (bb.right_bottom.x - bb.left_top.x) * 0.5)
  local hh = math.max(0.5, (bb.right_bottom.y - bb.left_top.y) * 0.5)

  local pulse = 0.5 + 0.5 * math.sin((tick or 0) * 0.22)
  local expand = 0.08 + 0.14 * pulse
  local col = { r = 1.00, g = 0.26 + 0.22 * pulse, b = 0.10, a = 0.72 + 0.24 * pulse }

  -- Pulsing outer danger ring
  renders[#renders + 1] = rendering.draw_circle{
    surface = surface,
    players = { player },
    target = { x = cx, y = cy },
    radius = math.max(hw, hh) * 1.15 + expand,
    color = col,
    width = 2.5,
    filled = false,
    draw_on_ground = false
  }

  -- 4 corner hazard brackets around the endangered building
  local x1, y1 = cx - hw - expand, cy - hh - expand
  local x2, y2 = cx + hw + expand, cy + hh + expand
  local arm = math.min(0.45, math.min(hw, hh) * 0.65)
  local corners = {
    { { x1, y1 }, { x1 + arm, y1 }, { x1, y1 + arm } },
    { { x2, y1 }, { x2 - arm, y1 }, { x2, y1 + arm } },
    { { x2, y2 }, { x2 - arm, y2 }, { x2, y2 - arm } },
    { { x1, y2 }, { x1 + arm, y2 }, { x1, y2 - arm } }
  }
  for c = 1, 4 do
    local cr = corners[c]
    renders[#renders + 1] = rendering.draw_line{
      surface = surface, players = { player },
      from = cr[1], to = cr[2], color = col, width = 3.0, draw_on_ground = false
    }
    renders[#renders + 1] = rendering.draw_line{
      surface = surface, players = { player },
      from = cr[1], to = cr[3], color = col, width = 3.0, draw_on_ground = false
    }
  end
end

local function update_player_cursor_preview(opt, player, tick)
  local p_idx = player.index
  local kind = get_player_held_optical_kind(player)
  if not kind then
    clear_player_preview(opt, p_idx)
    return
  end

  opt.preview_players[p_idx] = opt.preview_players[p_idx] or { renders = {}, dir = 0 }
  local ps = opt.preview_players[p_idx]
  ps.renders = ps.renders or {}
  clear_render_list(ps.renders)

  local surf = player.surface
  if not (surf and surf.valid) then return end

  local pos = ps.pos
  if player.selected and player.selected.valid and player.selected.surface_index == surf.index then
    pos = player.selected.position
  end
  if not pos and player.position then
    pos = { x = player.position.x, y = player.position.y - 2.0 }
  end
  if not pos then return end

  local dir = ps.dir or 0
  local segs, hazards = M.trace_preview(surf, pos, dir, kind)

  if rendering and rendering.draw_line then
    for i = 1, #segs do
      local seg = segs[i]
      local danger = (seg.irradiance or 0) >= HAZARD_IRRADIANCE_W
      local line_col = danger
        and { r = 0.98, g = 0.56, b = 0.18, a = 0.55 }
        or  { r = 0.45, g = 0.80, b = 0.92, a = 0.42 }
      ps.renders[#ps.renders + 1] = rendering.draw_line{
        surface = surf,
        players = { player },
        from = seg.from,
        to = seg.to,
        color = line_col,
        width = danger and 2.5 or 1.8,
        dash_length = 0.45,
        gap_length = 0.25,
        draw_on_ground = false
      }
    end
  end

  for i = 1, #hazards do
    draw_pulsing_hazard_reticle(ps.renders, player, surf, hazards[i], tick)
  end
  ps.last_hazard_count = #hazards
end

function M.set_player_cursor_state(player_index, pos, dir)
  local opt = get_opt()
  opt.preview_players[player_index] = opt.preview_players[player_index] or { renders = {}, dir = 0 }
  local ps = opt.preview_players[player_index]
  if pos then ps.pos = { x = pos.x or pos[1], y = pos.y or pos[2] } end
  if dir ~= nil then ps.dir = bus.grid.snap_8way(dir) end
  local player = game and game.get_player(player_index)
  if player and player.valid then
    update_player_cursor_preview(opt, player, game.tick or 0)
  end
  return ps.last_hazard_count or 0
end

-- ============================================================================
-- Watched-Tile Invalidation & Custom Input 8-Way Rotation Handler
-- ============================================================================

local function invalidate_if_watched_bounds(opt, surface_index, bounds)
  if opt.dirty or not (surface_index and bounds) then return end
  local stiles = opt.watched_tiles and opt.watched_tiles[surface_index]
  if not stiles then return end
  local grid = bus.grid
  for tx = bounds.x1, bounds.x2 do
    for ty = bounds.y1, bounds.y2 do
      if stiles[grid.tile_key(tx, ty)] then
        opt.dirty = true
        return
      end
    end
  end
end

local function invalidate_if_watched_entity(opt, entity)
  if opt.dirty or not (entity and entity.valid and entity.bounding_box) then return end
  if not is_opaque_obstacle_entity(entity) then return end
  local stiles = opt.watched_tiles and opt.watched_tiles[entity.surface_index]
  if not stiles then return end
  local grid = bus.grid
  local x1, y1, x2, y2 = grid.entity_tile_bounds(entity)
  for tx = x1, x2 do
    for ty = y1, y2 do
      if stiles[grid.tile_key(tx, ty)] then
        opt.dirty = true
        return
      end
    end
  end
end

local function player_cursor_is_empty(player)
  local st = player.cursor_stack
  if st and st.valid_for_read then return false end
  if player.cursor_ghost then return false end
  if player.cursor_record then return false end
  return true
end

function M.on_custom_input(event)
  if not (event and event.player_index) then return end
  local player = game and game.get_player(event.player_index)
  if not (player and player.valid) then return end

  local opt = get_opt()
  opt.preview_players[player.index] = opt.preview_players[player.index] or { renders = {}, dir = 0 }
  local ps = opt.preview_players[player.index]
  if event.cursor_position then
    ps.pos = { x = event.cursor_position.x, y = event.cursor_position.y }
  end
  if event.cursor_direction ~= nil then
    ps.dir = bus.grid.snap_8way(event.cursor_direction)
  end

  local iname = event.input_name
  local held_kind = get_player_held_optical_kind(player)

  -- Factorio 2.1 C++ Entity::rotate() skips already-placed entities carrying "building-direction-8-way".
  -- Handle in-place 45-deg R / Shift+R / F / G smoothly when cursor is empty!
  if player_cursor_is_empty(player) and not event.in_gui then
    local sel = player.selected
    if sel and sel.valid and sel.force == player.force and ROTATABLE_8WAY_ENTITIES[sel.name] then
      local prev_dir = sel.direction
      local new_dir = nil
      if iname == "er-optics-input-rotate" then
        new_dir = bus.grid.rotate_cw_45(prev_dir)
      elseif iname == "er-optics-input-reverse-rotate" then
        new_dir = bus.grid.rotate_ccw_45(prev_dir)
      elseif iname == "er-optics-input-flip-h" then
        new_dir = bus.grid.flip_h_8way(prev_dir)
        M.on_flipped(sel, true)
      elseif iname == "er-optics-input-flip-v" then
        new_dir = bus.grid.flip_v_8way(prev_dir)
        M.on_flipped(sel, false)
      end

      if new_dir and new_dir ~= prev_dir then
        sel.direction = new_dir
        local erec = sel.unit_number and bus.storage.get().entities[sel.unit_number]
        if erec then erec.direction = new_dir end
        M.on_rotated(sel, prev_dir)
        rebuild_beam_graph(opt)
        if bus.modules.gui and bus.modules.gui.on_rotated then
          bus.modules.gui.on_rotated(sel)
        end
      end
      return
    end
  elseif held_kind then
    -- Note: CustomInputEvent fires with pre-key cursor_direction; advance 45 deg for 8-way items!
    if ROTATABLE_8WAY_ENTITIES[held_kind] then
      if iname == "er-optics-input-rotate" then
        ps.dir = bus.grid.rotate_cw_45(ps.dir)
      elseif iname == "er-optics-input-reverse-rotate" then
        ps.dir = bus.grid.rotate_ccw_45(ps.dir)
      elseif iname == "er-optics-input-flip-h" then
        ps.dir = bus.grid.flip_h_8way(ps.dir)
      elseif iname == "er-optics-input-flip-v" then
        ps.dir = bus.grid.flip_v_8way(ps.dir)
      end
    elseif held_kind == "er-laser-emitter" then
      if iname == "er-optics-input-rotate" then
        ps.dir = bus.grid.rotate_cw_90(ps.dir)
      elseif iname == "er-optics-input-reverse-rotate" then
        ps.dir = bus.grid.rotate_ccw_90(ps.dir)
      end
    end
    update_player_cursor_preview(opt, player, event.tick or game.tick)
  end
end

function M.on_pre_build(event)
  if not (event and event.player_index) then return end
  local opt = get_opt()
  opt.preview_players[event.player_index] = opt.preview_players[event.player_index] or { renders = {}, dir = 0 }
  local ps = opt.preview_players[event.player_index]
  if event.position then
    ps.pos = { x = event.position.x, y = event.position.y }
  end
  if event.direction ~= nil then
    ps.dir = bus.grid.snap_8way(event.direction)
  end
end

function M.on_player_cursor_stack_changed(event)
  if not (event and event.player_index) then return end
  local player = game and game.get_player(event.player_index)
  local opt = get_opt()
  if player and player.valid then
    update_player_cursor_preview(opt, player, game.tick or 0)
  else
    clear_player_preview(opt, event.player_index)
  end
end

function M.on_selected_entity_changed(event)
  if not (event and event.player_index) then return end
  local player = game and game.get_player(event.player_index)
  if player and player.valid and get_player_held_optical_kind(player) then
    update_player_cursor_preview(get_opt(), player, game.tick or 0)
  end
end

function M.on_player_left_game(event)
  if event and event.player_index then
    clear_player_preview(get_opt(), event.player_index)
  end
end

function M.on_player_removed(event)
  if event and event.player_index then
    local opt = get_opt()
    clear_player_preview(opt, event.player_index)
    opt.preview_players[event.player_index] = nil
  end
end

-- ============================================================================
-- Standard Module Lifecycle
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  local opt = get_opt()
  opt.dirty = true
end

function M.ensure_receiver(entity)
  if not (entity and entity.valid and entity.unit_number and RECEIVERS[entity.name]) then
    return false
  end
  local opt = get_opt()
  local unit = entity.unit_number
  if opt.receivers[unit] then
    opt.receivers[unit].entity = entity
    return false
  end
  opt.receivers[unit] = {
    entity = entity,
    name = entity.name,
    watts = 0,
    focus = 1.0,
    irradiance = 0,
    t_max = 15.0
  }
  opt.dirty = true
  return true
end

function M.on_configuration_changed()
  local opt = get_opt()
  for _, rec in pairs(opt.heliostats) do sync_8way_visual(rec.entity, rec) end
  for _, rec in pairs(opt.nodes) do sync_8way_visual(rec.entity, rec) end
  for _, rec in pairs(opt.ug_couplers) do sync_8way_visual(rec.entity, rec) end
  local er = bus and bus.storage and bus.storage.get()
  for _, erec in pairs((er and er.entities) or {}) do
    local ent = erec and erec.entity
    if ent and ent.valid and RECEIVERS[ent.name] then
      M.ensure_receiver(ent)
    end
  end
  opt.dirty = true
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local name = entity.name
  local unit = entity.unit_number
  local opt = get_opt()

  if EMITTERS[name] then
    opt.emitters[unit] = {
      entity = entity,
      name = name,
      beam_watts = 0,
      cooled = false
    }
    opt.dirty = true
  elseif HELIOSTATS[name] then
    local rec = {
      entity = entity,
      name = name,
      beam_watts = 0
    }
    opt.heliostats[unit] = rec
    sync_8way_visual(entity, rec)
    opt.dirty = true
  elseif NODES[name] then
    local rec = {
      entity = entity,
      name = name,
      mode = (name == "er-beam-splitter") and "split_50_50" or nil,
      last_in_watts = 0,
      last_out_watts = 0,
      last_focus_out = 1.0
    }
    opt.nodes[unit] = rec
    sync_8way_visual(entity, rec)
    opt.dirty = true
  elseif SHUTTERS[name] then
    local rec = {
      entity = entity,
      name = name,
      manual_open = true,
      circuit_mode = true,
      last_open = true,
      last_in_watts = 0,
      last_out_watts = 0
    }
    opt.shutters[unit] = rec
    sync_shutter_visual(rec, is_shutter_open(entity, rec))
    opt.dirty = true
  elseif UG_COUPLERS[name] then
    local rec = {
      entity = entity,
      name = name,
      last_in_watts = 0,
      last_out_watts = 0,
      paired_unit = nil
    }
    opt.ug_couplers[unit] = rec
    sync_8way_visual(entity, rec)
    opt.dirty = true
  elseif RECEIVERS[name] then
    opt.receivers[unit] = {
      entity = entity,
      name = name,
      watts = 0,
      focus = 1.0,
      irradiance = 0,
      t_max = 15.0
    }
    if name == "er-optical-processor" then
      entity.disabled_by_script = true
      entity.local_effect = nil
      entity.custom_status = {
        diode = defines.entity_status_diode.red,
        label = { "er-advanced.op-required", "0 W" }
      }
    end
    opt.dirty = true
  else
    -- Non-optical tracked entity built: invalidate only if overlapping an active beam tile!
    invalidate_if_watched_entity(opt, entity)
  end
end

function M.on_removed(entity, unit_number, surface_index, bounds)
  local opt = get_opt()
  local changed = false
  if opt.emitters[unit_number] then
    opt.emitters[unit_number] = nil
    changed = true
  end
  if opt.heliostats[unit_number] then
    opt.heliostats[unit_number] = nil
    changed = true
  end
  if opt.nodes[unit_number] then
    local rec = opt.nodes[unit_number]
    if rec.turret_render and rec.turret_render.valid then rec.turret_render.destroy() end
    opt.nodes[unit_number] = nil
    changed = true
  end
  if opt.shutters[unit_number] then
    local rec = opt.shutters[unit_number]
    if rec.closed_render and rec.closed_render.valid then rec.closed_render.destroy() end
    opt.shutters[unit_number] = nil
    changed = true
  end
  if opt.ug_couplers[unit_number] then
    opt.ug_couplers[unit_number] = nil
    changed = true
  end
  if opt.receivers[unit_number] then
    opt.receivers[unit_number] = nil
    changed = true
  end

  if changed then
    opt.dirty = true
    if next(opt.emitters) == nil and next(opt.heliostats) == nil then
      clear_renders(opt)
      opt.hazard_segments = {}
      opt.active_segments = {}
      opt.last_segment_count = 0
    end
  else
    if bounds and surface_index then
      invalidate_if_watched_bounds(opt, surface_index, bounds)
    elseif entity and entity.valid then
      invalidate_if_watched_entity(opt, entity)
    end
  end
end

function M.on_bounds_changed(surface_index, bounds)
  invalidate_if_watched_bounds(get_opt(), surface_index, bounds)
end

local function poll_watched_gates(opt)
  if opt.dirty or not opt.watched_gates then return end
  for gunit, grec in pairs(opt.watched_gates) do
    local g = grec.entity
    if not (g and g.valid) then
      opt.watched_gates[gunit] = nil
      opt.dirty = true
      return
    else
      local now_open = (g.is_opened and g.is_opened()) or false
      if now_open ~= grec.opened then
        opt.dirty = true
        return
      end
    end
  end
end

function M.on_world_entity_changed(entity)
  invalidate_if_watched_entity(get_opt(), entity)
end

function M.on_untracked_destroyed(event)
  local opt = get_opt()
  if event and event.registration_number and opt.watched_blockers[event.registration_number] then
    opt.watched_blockers[event.registration_number] = nil
    opt.dirty = true
  end
end

function M.on_flipped(entity, _horizontal)
  if not (entity and entity.valid and entity.unit_number) then return end
  local opt = get_opt()
  local node = opt.nodes[entity.unit_number]
  if node and node.name == "er-beam-splitter" then
    if node.mode == "refract_45_cw" then
      node.mode = "refract_45_ccw"
    elseif node.mode == "refract_45_ccw" then
      node.mode = "refract_45_cw"
    end
    opt.dirty = true
  end
end

function M.on_rotated(entity, _prev_dir)
  if not (entity and entity.valid) then return end
  local opt = get_opt()
  local unit = entity.unit_number
  local name = entity.name
  local rec = unit and (opt.nodes[unit] or opt.heliostats[unit] or opt.ug_couplers[unit])
  if rec then
    sync_8way_visual(entity, rec)
  end
  local sh = unit and opt.shutters[unit]
  if sh then
    sync_shutter_visual(sh, is_shutter_open(entity, sh))
  end
  if ALL_OPTICAL_ENTITIES[name] then
    opt.dirty = true
  else
    invalidate_if_watched_entity(opt, entity)
  end
end

function M.on_controls_changed(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local opt = get_opt()
  local sh = opt.shutters[entity.unit_number]
  if sh then
    sync_shutter_visual(sh, is_shutter_open(entity, sh))
  end
  if ALL_OPTICAL_ENTITIES[entity.name] then
    opt.dirty = true
  end
end

function M.on_tick(tick)
  local opt = get_opt()
  if tick % HAZARD_INTERVAL_TICKS == 0 then
    poll_watched_gates(opt)
    if opt.dirty then
      rebuild_beam_graph(opt)
    end
    apply_hazard_irradiation(opt, HAZARD_INTERVAL_TICKS / 60.0)
  end
  if tick % PREVIEW_INTERVAL_TICKS == 0 and game and game.connected_players then
    for _, player in pairs(game.connected_players) do
      if get_player_held_optical_kind(player) then
        update_player_cursor_preview(opt, player, tick)
      elseif opt.preview_players[player.index] and #(opt.preview_players[player.index].renders or {}) > 0 then
        clear_player_preview(opt, player.index)
      end
    end
  end
end

function M.update(tick, dt_ticks)
  local opt = get_opt()
  poll_watched_gates(opt)

  -- Check dynamic state transitions (emitter power/cryo, heliostat daylight, shutter circuit, lens modules)
  if not opt.dirty then
    for unit, rec in pairs(opt.emitters) do
      local ent = rec.entity
      if not (ent and ent.valid) then
        opt.emitters[unit] = nil
        opt.dirty = true
        break
      else
        local beam_w, cooled = get_emitter_output_watts(ent)
        local prev_w = rec.beam_watts or 0
        if (beam_w < 1.0) ~= (prev_w < 1.0)
           or math.abs(beam_w - prev_w) > 500.0
           or cooled ~= rec.cooled then
          opt.dirty = true
          break
        end
      end
    end
  end

  if not opt.dirty then
    for unit, rec in pairs(opt.heliostats) do
      local ent = rec.entity
      if not (ent and ent.valid) then
        opt.heliostats[unit] = nil
        opt.dirty = true
        break
      else
        local beam_w = get_heliostat_output_watts(ent)
        local prev_w = rec.beam_watts or 0
        if (beam_w < 1.0) ~= (prev_w < 1.0) or math.abs(beam_w - prev_w) > 2000.0 then
          opt.dirty = true
          break
        end
      end
    end
  end

  if not opt.dirty then
    for unit, rec in pairs(opt.shutters) do
      local ent = rec.entity
      if not (ent and ent.valid) then
        if rec.closed_render and rec.closed_render.valid then rec.closed_render.destroy() end
        opt.shutters[unit] = nil
        opt.dirty = true
        break
      else
        local now_open = is_shutter_open(ent, rec)
        if now_open ~= rec.last_open then
          sync_shutter_visual(rec, now_open)
          opt.dirty = true
          break
        end
      end
    end
  end

  if not opt.dirty then
    for unit, rec in pairs(opt.nodes) do
      local ent = rec.entity
      if not (ent and ent.valid) then
        if rec.turret_render and rec.turret_render.valid then rec.turret_render.destroy() end
        opt.nodes[unit] = nil
        opt.dirty = true
        break
      elseif rec.name == "er-focusing-lens" then
        local m_now = get_lens_module_multiplier(ent)
        if math.abs(m_now - (rec.mod_mult or 1.0)) > 1e-4 then
          opt.dirty = true
          break
        end
      end
    end
  end

  if not opt.dirty then
    for unit, rec in pairs(opt.ug_couplers) do
      if not (rec.entity and rec.entity.valid) then
        opt.ug_couplers[unit] = nil
        opt.dirty = true
        break
      end
    end
  end

  if not opt.dirty then
    for unit, rec in pairs(opt.receivers) do
      if not (rec.entity and rec.entity.valid) then
        opt.receivers[unit] = nil
        opt.dirty = true
        break
      end
    end
  end

  if opt.dirty then
    rebuild_beam_graph(opt)
  end

  apply_receivers(opt, tick, dt_ticks)
end

-- ============================================================================
-- GUI Actions, Peer APIs, Inspector & Selection Overlays
-- ============================================================================

function M.on_gui_action(unit_number, action_id)
  local opt = get_opt()
  local node = opt.nodes[unit_number]
  if node and node.name == "er-beam-splitter" and action_id == "cycle_splitter_mode" then
    local cur = node.mode or "split_50_50"
    local nxt = "split_50_50"
    for i = 1, #SPLITTER_MODE_LIST do
      if SPLITTER_MODE_LIST[i] == cur then
        nxt = SPLITTER_MODE_LIST[(i % #SPLITTER_MODE_LIST) + 1]
        break
      end
    end
    node.mode = nxt
    opt.dirty = true
    rebuild_beam_graph(opt)
    return
  end

  local sh = opt.shutters[unit_number]
  if sh then
    if action_id == "toggle_shutter_open" then
      sh.manual_open = (sh.manual_open == false)
      sync_shutter_visual(sh, is_shutter_open(sh.entity, sh))
      opt.dirty = true
      rebuild_beam_graph(opt)
    elseif action_id == "toggle_shutter_circuit" then
      sh.circuit_mode = (sh.circuit_mode == false)
      sync_shutter_visual(sh, is_shutter_open(sh.entity, sh))
      opt.dirty = true
      rebuild_beam_graph(opt)
    end
  end
end

-- Exported peer API (master_design_spec.md §6.3):
-- get_received_beam(unit) -> watts, focus, irradiance, max_temp_c
function M.get_received_beam(unit_number)
  local opt = get_opt()
  local node = opt.nodes[unit_number]
  if node and node.name == "er-prism-tower" then
    local w = node.last_in_watts or 0
    local irr = node.prism_irradiance or w
    local f = (w > 0) and math.min(MAX_FOCUS_FACTOR, irr / math.max(1.0, w)) or 1.0
    return w, f, irr, M.compute_absorber_tmax(irr)
  end
  local rec = opt.receivers[unit_number]
  if not rec then return 0, 1.0, 0, 15.0 end
  local w = rec.watts or 0
  local f = rec.focus or 1.0
  local irr = rec.irradiance or (w * f)
  local tmax = rec.t_max or M.compute_absorber_tmax(irr)
  return w, f, irr, tmax
end

function M.get_prism_tower_state(unit_number)
  local opt = get_opt()
  return opt.nodes[unit_number]
end

function M.set_prism_tower_engaged(unit_number, engaged)
  local opt = get_opt()
  local node = opt.nodes[unit_number]
  if node and node.name == "er-prism-tower" then
    local flag = (engaged == true)
    if (node.prism_engaged == true) ~= flag then
      node.prism_engaged = flag
      opt.dirty = true
      return true
    end
  end
  return false
end

function M.set_prism_tower_mode(unit_number, mode)
  local opt = get_opt()
  local node = opt.nodes[unit_number]
  if node and node.name == "er-prism-tower" and (mode == "auto" or mode == "relay") then
    if (node.prism_mode or "auto") ~= mode then
      node.prism_mode = mode
      opt.dirty = true
      rebuild_beam_graph(opt)
    end
    return true
  end
  return false
end

-- Check if `unit_number` prism tower's outgoing 8-way relay ray hits a reachable downstream `er-prism-tower`
function M.find_downstream_prism_tower(unit_number)
  local opt = get_opt()
  local node = opt.nodes[unit_number]
  if not (node and node.name == "er-prism-tower" and node.entity and node.entity.valid) then
    return nil
  end
  local ent = node.entity
  local dir = bus.grid.snap_8way(ent.direction)
  local sx, sy = source_launch_origin(ent.position, "er-prism-tower", dir)
  local w = node.last_in_watts or 0
  local irr = node.prism_irradiance or w
  local avg_focus = (w > 0) and math.min(MAX_FOCUS_FACTOR, irr / math.max(1.0, w)) or 1.0
  local relay_range = (avg_focus >= 2.0) and FOCUSED_BEAM_RANGE or BASE_BEAM_RANGE
  local kind, hit_unit, hit_obj = find_optical_hit_8way(
    opt, make_obstacle_cache(), nil, ent.surface_index, sx, sy, dir, relay_range, unit_number, nil
  )
  if kind == "node" and hit_obj and hit_obj.name == "er-prism-tower" then
    return hit_unit
  end
  return nil
end

function M.get_diagnostics()
  local opt = get_opt()
  local watched_count = 0
  for _, stiles in pairs(opt.watched_tiles or {}) do
    for _ in pairs(stiles) do watched_count = watched_count + 1 end
  end
  return {
    dirty = opt.dirty == true,
    rebuild_count = opt.rebuild_count or 0,
    segment_count = opt.last_segment_count or 0,
    render_count = #(opt.render_ids or {}),
    hazard_count = #(opt.hazard_segments or {}),
    watched_tile_count = watched_count
  }
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-advanced")
  local opt = get_opt()
  local grid = bus.grid

  local em = opt.emitters[unit_number]
  if em and em.entity and em.entity.valid then
    local watts = em.beam_watts or 0
    local cooled = em.cooled
    local bottlenecks = {}
    if watts <= 0 then
      bottlenecks[1] = T("op-power", "Connect the laser to the grid.")
    elseif not cooled then
      bottlenecks[1] = T("op-cool", "Cool the emitter for a 2.8 MW beam at 4 MW input.")
    end
    return {
      title = { "entity-name.er-laser-emitter" },
      domain = "optics",
      status_text = watts <= 0 and T("op-off", "No power · 0 W")
        or (cooled and T("op-cooled", "Emitting %s · cooled", energy.format_watts(watts))
          or T("op-emitting", "Emitting %s", energy.format_watts(watts))),
      status_level = watts > 0 and "ok" or "error",
      metrics = {
        { label = T("op-output", "Beam output"), value = energy.format_watts(watts) },
        { label = T("op-efficiency", "Efficiency"), value = T("op-conversion", "70% electric to optical") },
        { label = T("op-mode", "Power mode"), value = cooled
          and T("op-boost", "Cooled · 4 MW") or T("op-standard", "Standard · 2 MW") },
        { label = T("op-range", "Max range"), value = T("tiles", "%s tiles", tostring(math.floor(BASE_BEAM_RANGE))) }
      },
      bottlenecks = bottlenecks
    }
  end

  local hel = opt.heliostats[unit_number]
  if hel and hel.entity and hel.entity.valid then
    local watts = hel.beam_watts or get_heliostat_output_watts(hel.entity)
    local dname = grid.DIR8_NAMES[grid.snap_8way(hel.entity.direction)] or "N"
    return {
      title = { "entity-name.er-solar-heliostat" },
      domain = "optics",
      status_text = watts > 1.0 and T("op-emitting", "Emitting %s", energy.format_watts(watts))
        or T("op-night", "Nighttime · 0 W"),
      status_level = watts > 1.0 and "ok" or "warn",
      metrics = {
        { label = T("op-output", "Beam output"), value = energy.format_watts(watts) },
        { label = T("op-heading", "Heading (8-Way)"), value = dname },
        { label = T("op-range", "Max range"), value = T("tiles", "%s tiles", tostring(math.floor(BASE_BEAM_RANGE))) }
      },
      bottlenecks = watts <= 1.0 and { T("op-wait-day", "Heliostats reflect daytime sunlight; converge multiple arrays into a Thermal Absorber.") } or {}
    }
  end

  local sh = opt.shutters[unit_number]
  if sh and sh.entity and sh.entity.valid then
    local open = is_shutter_open(sh.entity, sh)
    local in_w = sh.last_in_watts or 0
    local out_w = sh.last_out_watts or 0
    local actions = {
      {
        id = "toggle_shutter_open",
        caption = (sh.manual_open ~= false)
          and T("op-shutter-close-btn", "Manual: Open (Click to Close)")
          or  T("op-shutter-open-btn", "Manual: Closed (Click to Open)")
      },
      {
        id = "toggle_shutter_circuit",
        caption = (sh.circuit_mode ~= false)
          and T("op-shutter-circuit-on", "Circuit Control: Enabled")
          or  T("op-shutter-circuit-off", "Circuit Control: Ignored")
      }
    }
    return {
      title = { "entity-name.er-optical-shutter" },
      domain = "optics",
      status_text = open
        and (out_w > 0 and T("op-passing", "Transmitting %s", energy.format_watts(out_w)) or T("op-shutter-open", "Iris Open (Ready)"))
        or  T("op-shutter-closed", "Iris Closed (Safe Tungsten Dump)"),
      status_level = open and "ok" or "warn",
      metrics = {
        { label = T("op-in", "Incoming beam"), value = energy.format_watts(in_w) },
        { label = T("op-out", "Outgoing beam"), value = energy.format_watts(out_w) },
        { label = T("op-shutter-state", "Shutter State"), value = open and T("op-open", "Open (100%)") or T("op-blocked-safe", "Closed (0 W Safe Dump)") }
      },
      actions = actions,
      bottlenecks = {}
    }
  end

  local ug = opt.ug_couplers[unit_number]
  if ug and ug.entity and ug.entity.valid then
    local in_w = ug.last_in_watts or 0
    local out_w = ug.last_out_watts or 0
    local dname = grid.DIR8_NAMES[grid.snap_8way(ug.entity.direction)] or "N"
    local paired = ug.paired_unit ~= nil
    return {
      title = { "entity-name.er-underground-optics" },
      domain = "optics",
      status_text = out_w > 0 and T("op-passing", "Transmitting %s", energy.format_watts(out_w))
        or (in_w > 0 and T("op-ug-unpaired", "No coaxial exit coupler within 6 tiles") or T("op-no-beam", "No incoming light")),
      status_level = out_w > 0 and "ok" or "warn",
      metrics = {
        { label = T("op-in", "Incoming beam"), value = energy.format_watts(in_w) },
        { label = T("op-out", "Outgoing beam"), value = energy.format_watts(out_w) },
        { label = T("op-heading", "Heading (8-Way)"), value = dname },
        {
          label = T("op-transmission", "Transmission"),
          value = paired
            and T("op-ug-trans-paired", "94% (paired <= 6 tiles)")
            or  T("op-ug-trans-max", "94% (max 6 tiles)")
        }
      },
      bottlenecks = (in_w > 0 and not paired)
        and { T("op-ug-hint", "Place a second Underground Optical Coupler coaxially within 6 tiles.") } or {}
    }
  end

  local node = opt.nodes[unit_number]
  if node and node.entity and node.entity.valid then
    if node.name == "er-prism-tower" then
      return nil -- Handled by defense.lua with full target & relay telemetry
    end
    local in_w = node.last_in_watts or 0
    local out_w = node.last_out_watts or 0
    local d8 = grid.snap_8way(node.entity.direction)
    local dname = grid.DIR8_NAMES[d8] or "N"
    local metrics = {
      { label = T("op-in", "Incoming beam"), value = energy.format_watts(in_w) },
      { label = T("op-out", "Outgoing beam"), value = energy.format_watts(out_w) },
      { label = T("op-heading", "Heading (8-Way)"), value = dname }
    }
    local actions = nil

    if node.name == "er-optical-mirror" then
      metrics[#metrics + 1] = { label = T("op-transmission", "Transmission"), value = "98%" }
    elseif node.name == "er-beam-splitter" then
      local mode = node.mode or "split_50_50"
      local mode_label = (mode == "refract_45_cw") and T("op-mode-cw45", "Refract +45° CW (96%)")
        or ((mode == "refract_45_ccw") and T("op-mode-ccw45", "Refract -45° CCW (96%)")
          or T("op-split-rule", "50% ahead · 50% right"))
      metrics[#metrics + 1] = { label = T("op-optical-mode", "Optical Mode"), value = mode_label }
      actions = {
        {
          id = "cycle_splitter_mode",
          caption = T("op-cycle-splitter", "Switch Optical Mode (50/50 · +45° · -45°)")
        }
      }
    elseif node.name == "er-beam-combiner" then
      metrics[#metrics + 1] = {
        label = T("op-combine", "Combiner"),
        value = T("op-combine-7way", "96%% (7-Way -> %s)", dname)
      }
      metrics[#metrics + 1] = { label = T("op-focus-out", "Output focus"), value = string.format("%.2fx", node.last_focus_out or 1.0) }
    elseif node.name == "er-focusing-lens" then
      metrics[#metrics + 1] = {
        label = T("op-focus-out", "Output focus"),
        value = T("op-focus-limit", "%s (max 8.0×)", string.format("%.2fx", node.last_focus_out or 1.0))
      }
      metrics[#metrics + 1] = {
        label = T("op-after-lens", "Focal range"),
        value = T("op-lens-range", "%s tiles · 95%%", tostring(math.floor(FOCUSED_BEAM_RANGE)))
      }
    end

    local status_text, bottlenecks
    if in_w <= 0 then
      status_text = T("op-no-beam", "No incoming light")
      bottlenecks = { T("op-align", "Aim a powered laser, heliostat, or mirror at the input.") }
    elseif out_w <= 0 then
      status_text = T("op-no-output", "Light received · no output")
      bottlenecks = { node.name == "er-beam-combiner"
        and T("op-combiner-hint", "Use any of the 7 non-exit directions.")
        or T("op-range-hint", "Rotate component (R / Shift+R) to align reflection angle.") }
    else
      status_text = T("op-passing", "Transmitting %s", energy.format_watts(out_w))
    end
    return {
      title = { "entity-name." .. node.name },
      domain = "optics",
      status_text = status_text,
      status_level = out_w > 0 and "ok" or "warn",
      metrics = metrics,
      actions = actions,
      bottlenecks = bottlenecks or {}
    }
  end

  local recv = opt.receivers[unit_number]
  if recv and recv.entity and recv.entity.valid then
    if EXTERNAL_MANAGED_RECEIVERS[recv.name] then
      return nil
    end
    local watts = recv.watts or 0
    local focus = recv.focus or 1.0
    local irradiance = recv.irradiance or (watts * focus)
    local bottlenecks = {}
    local metrics = {
      { label = T("op-received", "Received beam"), value = energy.format_watts(watts) },
      { label = T("op-focus", "Focus"), value = string.format("%.2fx", focus) }
    }
    local status_text = T("op-no-beam", "No incoming light")
    local status_level = watts > 0 and "ok" or "warn"
    local ent = recv.entity
    local S = defines.entity_status

    if recv.name == "er-optical-absorber" then
      local heat_w = recv.thermal_watts or 0
      local t_max = recv.t_max or M.compute_absorber_tmax(irradiance)
      metrics[#metrics + 1] = { label = T("op-heat", "Heat input"), value = energy.format_watts(heat_w) .. " (90%)" }
      metrics[#metrics + 1] = { label = T("op-tmax", "Irradiance Ceiling"), value = energy.format_temp(t_max) }
      metrics[#metrics + 1] = { label = T("op-temperature", "Temperature"), value = energy.format_temp(ent.temperature) }
      if watts > 0 and (ent.temperature or 15) >= t_max - 0.5 then
        status_text, status_level = T("op-hot", "At thermal limit"), "warn"
        bottlenecks[1] = T("op-converge-hint", "Converge more beams or add a Focusing Lens to raise irradiance ceiling up to 1200 °C.")
      elseif watts > 0 then
        status_text = T("op-heating", "Heating · %s", energy.format_watts(heat_w))
      end
    elseif recv.name == "er-optical-pv" then
      local elec_w = recv.electric_watts or 0
      local buffer = ent.electric_buffer_size or 0
      metrics[#metrics + 1] = { label = T("op-electric", "Electric output"), value = energy.format_watts(elec_w) .. " (65%)" }
      if watts > 0 and buffer > 0 and ent.energy >= buffer then
        status_text, status_level = T("op-full", "Power buffer full"), "warn"
        bottlenecks[1] = T("op-grid", "Connect a load or store the excess power.")
      elseif watts > 0 then
        status_text = T("op-generating", "Generating %s", energy.format_watts(elec_w))
      end
    else -- er-optical-processor
      local status = ent.status
      local prod = string.format("+%.0f%%", (recv.prod_bonus or 0) * 100)
      status_level = "warn"
      if watts < PROCESSOR_MIN_W then
        status_level = "error"
        status_text = T("op-required", "Beam too weak · %s / 500 kW", energy.format_watts(watts))
        bottlenecks[1] = T("op-increase", "Supply at least 500 kW of laser power.")
      elseif status == S.full_output then
        status_text = T("output-full", "Output full")
        bottlenecks[1] = T("unload-output", "Remove products from the output.")
      elseif status == S.no_recipe then
        status_text = T("select-recipe", "Select a recipe")
      elseif status == S.item_ingredient_shortage or status == S.no_ingredients then
        status_text = T("item-shortage", "Missing ingredients")
      elseif status == S.recipe_not_researched then
        status_text = T("recipe-locked", "Recipe not researched")
      elseif status == S.disabled_by_control_behavior then
        status_text = T("circuit-off", "Disabled by circuit")
      elseif status == S.working then
        local speed = string.format("%.2fx", recv.speed_mult or (watts / PROCESSOR_BASE_W))
        status_level = "ok"
        status_text = (recv.prod_bonus or 0) > 0
          and T("op-boosted", "Processing · %s · %s productivity", speed, prod)
          or T("op-working", "Processing · %s", speed)
        if focus < 2.0 then
          bottlenecks[1] = T("op-lens", "Use a lens for 2× focus and +25% productivity.")
        end
      else
        status_text = T("paused", "Paused")
      end
      metrics[#metrics + 1] = { label = T("multiplier", "Speed multiplier"), value = string.format("%.2fx", recv.speed_mult or 0) }
      metrics[#metrics + 1] = { label = T("op-productivity", "Focus bonus"), value = prod }
    end

    return {
      title = { "entity-name." .. recv.name },
      domain = "optics",
      status_text = status_text,
      status_level = status_level,
      metrics = metrics,
      bottlenecks = bottlenecks
    }
  end

  return nil
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  local name = entity.name
  if not (EMITTERS[name] or HELIOSTATS[name] or NODES[name] or UG_COUPLERS[name]) then
    return nil
  end

  local grid = bus.grid
  local p = entity.position
  local dir = grid.snap_8way(entity.direction)
  local v = grid.dir8_vector(dir)
  local color = { r = 0.95, g = 0.68, b = 0.28, a = 0.78 }

  if name == "er-laser-emitter" or name == "er-solar-heliostat" then
    local _, _, fpos = source_launch_origin(p, name, dir)
    return {
      {
        type = "line",
        from = fpos,
        to = { x = fpos.x + v.x * (BASE_BEAM_RANGE / v.step_len), y = fpos.y + v.y * (BASE_BEAM_RANGE / v.step_len) },
        color = color,
        width = 2.0
      }
    }
  elseif name == "er-optical-mirror" then
    local tang = (dir + 2) % 8
    local tv = grid.dir8_vector(tang)
    local scale = 0.45 / tv.step_len
    return {
      {
        type = "line",
        from = { x = p.x - tv.x * scale, y = p.y - tv.y * scale },
        to   = { x = p.x + tv.x * scale, y = p.y + tv.y * scale },
        color = color,
        width = 3.5
      }
    }
  elseif name == "er-beam-splitter" then
    local node = entity.unit_number and get_opt().nodes[entity.unit_number]
    if not (node and node.exits) then return nil end
    local lines = {}
    for _, heading in ipairs(grid.DIRS_8) do
      if node.exits[heading] then
        local d = grid.dir8_vector(heading)
        lines[#lines + 1] = {
          type = "line",
          from = p,
          to = { x = p.x + d.x, y = p.y + d.y },
          color = color,
          width = 2.5,
          draw_on_ground = false
        }
      end
    end
    return #lines > 0 and lines or nil
  elseif name == "er-beam-combiner" or name == "er-underground-optics" then
    local span = (name == "er-underground-optics") and (MAX_UNDERGROUND_SPAN + 1) or 8
    return {
      {
        type = "line",
        from = { x = p.x, y = p.y },
        to = { x = p.x + v.x * span, y = p.y + v.y * span },
        color = color,
        width = 2.5
      }
    }
  elseif name == "er-focusing-lens" then
    return {
      {
        type = "circle",
        target = { x = p.x, y = p.y },
        radius = 0.95,
        color = { r = 0.40, g = 0.84, b = 0.96, a = 0.80 },
        width = 2.0
      }
    }
  elseif name == "er-prism-tower" then
    local _, _, fpos = source_launch_origin(p, "er-prism-tower", dir)
    return {
      {
        type = "circle",
        target = { x = p.x, y = p.y },
        radius = 28.0,
        color = { r = 0.35, g = 0.92, b = 0.88, a = 0.55 },
        width = 2.0,
        filled = false
      },
      {
        type = "line",
        from = fpos,
        to = { x = fpos.x + v.x * 8.0, y = fpos.y + v.y * 8.0 },
        color = color,
        width = 2.5
      }
    }
  end

  return nil
end

return M
