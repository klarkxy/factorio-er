-- Factorio: Megastructures — Powered Defense, Cross-Weapon Synergies & Raid Interlocks (Issue #34)
--
-- Responsibilities:
--   1. Shaft-Driven Autocannon (`er-mechanical-turret`): Left-Panel diagnostics & flywheel backup telemetry
--      (rigid-shaft RPM, torque slowdown, 0 RPM cut, and flywheel inertia solved in `scripts/mechanical.lua`).
--   2. Prism Beam Defense Tower (`er-prism-tower`): 8-way multi-beam convergence & Red-Alert-style
--      tower-to-tower optical beam chaining (relays onward when idle or chaining into an engaged
--      downstream prism tower; converts converged optical Watts into long-range thermal-laser DPS).
--   3. Cryogenic Shock Turret (`er-cryo-turret`): `<= -40 C` coolant temperature gate + `er-brittle-frost`
--      armor-shatter synergy (-50% movement speed, -8 flat physical armor, -40% physical resistance for 4 s).
--   4. Open Airflow + Steam / Flame Synergy: `er-blower` / `er-electric-fan` open airflow `A >= 0.4`
--      aligned behind `er-steam-turret` or `flamethrower-turret` extends stream range +35% and boosts pressure.
--   5. Modular Heavy Artillery Battery: `er-fire-control-center` (3x3, 600 kW + R/G wire, links powered
--      same-force `radar`s within 128 tiles) gating `er-heavy-artillery` (4x4 + 500 kW servo power + ammo).
--   6. Industrial Pollution Scrubbing (`er-wet-scrubbing`), Mechanical Exhaust, Radar Raid Alerts &
--      Clutch Raid/Air Interlocks.

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")

local M = {}
local bus

local ALERT_RADIUS, HOLD_TICKS = 64, 12 * 60
local FCC_RADAR_RADIUS = 128.0
local FCC_ARTILLERY_RADIUS = 96.0
local PRISM_BASE_RANGE = 28.0
local PRISM_FOCUSED_RANGE = 34.0
local PRISM_MIN_FIRE_W = 100.0e3
local PRISM_DPS_PER_MW = 100.0
local CRYO_MAX_TEMP_C = -40.0
local BRITTLE_DURATION_TICKS = 240
local AIRFLOW_BOOST_THRESHOLD = 0.40
local AIRFLOW_RANGE_MULT = 1.35

local SCRUB, CAPTURE = "er-wet-scrubbing", 2
local EXHAUST = {
  ["er-mechanical-drill"] = 3.5,
  ["er-mechanical-assembler"] = 0.35,
  ["er-rolling-mill"] = 1.5
}
local TRIP_AT, RESET_AT = 15, 5
local NEXT_MODE = { manual = "air", air = "alarm", alarm = "manual" }

local FLAME_FLUIDS = { "light-oil", "heavy-oil", "crude-oil" }

local in_brittle_bonus = false

-- ============================================================================
-- Idempotent State & Circuit Helpers (Migration-Safe Across v1 -> v2)
-- ============================================================================

local function ensure_defense_tables(d)
  d.radars             = d.radars or {}
  d.clutches           = d.clutches or {}
  d.towers             = d.towers or {}
  d.sources            = d.sources or {}
  d.pulses             = d.pulses or {}
  d.notifications      = d.notifications or {}
  d.mechanical_turrets = d.mechanical_turrets or {}
  d.prism_towers       = d.prism_towers or {}
  d.cryo_turrets       = d.cryo_turrets or {}
  d.fire_control       = d.fire_control or {}
  d.artillery          = d.artillery or {}
  d.airflow_turrets    = d.airflow_turrets or {}
  d.frosted_units      = d.frosted_units or {}
  return d
end

local function state()
  local er = bus.storage.get()
  if type(er.defense) ~= "table" then
    er.defense = {}
  end
  return ensure_defense_tables(er.defense)
end

local function polluted(surface)
  local p = surface.pollutant_type
  return p and p.name == "pollution" and game.map_settings.pollution.enabled
end

local function is_circuit_disabled(entity)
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

-- ============================================================================
-- Entity Tracking & Co-Located Artillery Servo Power Lifecycle
-- ============================================================================

local function ensure_artillery_power_proxy(ent, rec)
  local existing = rec.power_proxy
  if existing and existing.valid then
    local dx = (existing.position.x or 0) - (ent.position.x or 0)
    local dy = (existing.position.y or 0) - (ent.position.y or 0)
    if existing.surface_index == ent.surface_index and (dx * dx + dy * dy) <= 0.25 then
      if existing.force ~= ent.force then
        existing.force = ent.force
      end
      return existing
    end
    existing.destroy()
    rec.power_proxy = nil
  end
  local surf = ent.surface
  if not (surf and surf.valid) then return nil end
  local found = surf.find_entities_filtered{
    name = "er-heavy-artillery-power",
    position = ent.position,
    radius = 0.5
  }
  local proxy = found and found[1]
  if not (proxy and proxy.valid) then
    proxy = surf.create_entity{
      name = "er-heavy-artillery-power",
      position = ent.position,
      force = ent.force
    }
  end
  rec.power_proxy = proxy
  return proxy
end

local function ensure_fcc_director_render(ent, rec)
  if rec.director_render and rec.director_render.valid then
    return rec.director_render
  end
  if rendering and rendering.draw_animation and ent.surface and ent.surface.valid then
    rec.director_render = rendering.draw_animation{
      animation = "er-fire-control-center-director",
      target = ent,
      surface = ent.surface,
      render_layer = "higher-object-under",
      animation_speed = 0.0
    }
  end
  return rec.director_render
end

local function sync_artillery_network(d)
  -- 1. Evaluate Fire-Control Centers (600 kW + R/G circuit + >=1 active radar within 128 tiles)
  local r2_radar = FCC_RADAR_RADIUS * FCC_RADAR_RADIUS
  for id, fcc in pairs(d.fire_control) do
    local ent = fcc.entity
    if not (ent and ent.valid) then
      if fcc.director_render and fcc.director_render.valid then
        fcc.director_render.destroy()
      end
      d.fire_control[id] = nil
    else
      local powered = (ent.energy or 0) > 1000.0
      local circuit_ok = not is_circuit_disabled(ent)
      local radar_cnt = 0
      if powered and circuit_ok then
        local fp = ent.position
        local sidx = ent.surface_index
        local fforce = ent.force
        for _, r in pairs(d.radars) do
          local re = r.entity
          if re and re.valid and re.surface_index == sidx and re.force == fforce
            and (re.energy or 0) > 0 and not re.disabled_by_script and not re.disabled_by_control_behavior then
            local rp = re.position
            local dx, dy = fp.x - rp.x, fp.y - rp.y
            if (dx * dx + dy * dy) <= r2_radar then
              radar_cnt = radar_cnt + 1
            end
          end
        end
      end
      fcc.powered = powered
      fcc.circuit_ok = circuit_ok
      fcc.linked_radars = radar_cnt
      fcc.linked_mounts = 0
      fcc.online = powered and circuit_ok and (radar_cnt > 0)

      local dir_ro = ensure_fcc_director_render(ent, fcc)
      if dir_ro and dir_ro.valid then
        local target_spd = (powered and circuit_ok) and 0.26 or 0.0
        if math.abs((fcc.anim_speed or -1) - target_spd) > 1e-3 then
          dir_ro.animation_speed = target_spd
          fcc.anim_speed = target_spd
        end
      end
    end
  end

  -- 2. Gate Modular Heavy Artillery Mounts (500 kW power + active FCC within 96 tiles)
  local r2_art = FCC_ARTILLERY_RADIUS * FCC_ARTILLERY_RADIUS
  for id, rec in pairs(d.artillery) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      if rec.power_proxy and rec.power_proxy.valid then
        rec.power_proxy.destroy()
      end
      d.artillery[id] = nil
    else
      local proxy = ensure_artillery_power_proxy(ent, rec)
      local mount_powered = (proxy ~= nil and proxy.valid and (proxy.energy or 0) > 1000.0)
      local circuit_ok = not is_circuit_disabled(ent)
      local best_fcc = nil
      local has_powered_unscouted_fcc = false
      local ap = ent.position
      local sidx = ent.surface_index
      local aforce = ent.force

      for _, fcc in pairs(d.fire_control) do
        local fe = fcc.entity
        if fe and fe.valid and fe.surface_index == sidx and fe.force == aforce then
          local fp = fe.position
          local dx, dy = ap.x - fp.x, ap.y - fp.y
          if (dx * dx + dy * dy) <= r2_art then
            if fcc.online then
              best_fcc = fcc
              fcc.linked_mounts = (fcc.linked_mounts or 0) + 1
              break
            elseif fcc.powered and fcc.circuit_ok then
              has_powered_unscouted_fcc = true
            end
          end
        end
      end

      rec.powered = mount_powered
      rec.circuit_ok = circuit_ok
      rec.linked_radars = best_fcc and best_fcc.linked_radars or 0
      rec.has_fcc = (best_fcc ~= nil)
      rec.unscouted_fcc = has_powered_unscouted_fcc

      local authorized = mount_powered and circuit_ok and (best_fcc ~= nil)
      rec.authorized = authorized
      ent.disabled_by_script = not authorized

      if authorized then
        ent.custom_status = nil
      elseif not circuit_ok then
        ent.custom_status = { diode = defines.entity_status_diode.yellow, label = { "er-defense.blocked" } }
      elseif not mount_powered then
        ent.custom_status = { diode = defines.entity_status_diode.red, label = { "er-defense.art-no-power" } }
      elseif has_powered_unscouted_fcc then
        ent.custom_status = { diode = defines.entity_status_diode.red, label = { "er-defense.art-no-radar" } }
      else
        ent.custom_status = { diode = defines.entity_status_diode.red, label = { "er-defense.art-no-fcc" } }
      end
    end
  end
end

local function track(ent)
  if not (ent and ent.valid and ent.unit_number) then return end
  local d, id = state(), ent.unit_number
  local name = ent.name
  if name == "radar" then
    d.radars[id] = d.radars[id] or { entity = ent, count = 0, watch = false }
    if next(d.fire_control) ~= nil then sync_artillery_network(d) end
  elseif name == "er-cooling-tower" then
    d.towers[id] = d.towers[id] or { entity = ent, total = 0 }
  elseif name == "er-clutch" then
    d.clutches[id] = ent
  elseif name == "er-mechanical-turret" then
    d.mechanical_turrets[id] = d.mechanical_turrets[id] or { entity = ent }
  elseif name == "er-prism-tower" then
    d.prism_towers[id] = d.prism_towers[id] or {
      entity = ent,
      engaged = false,
      last_dps = 0
    }
  elseif name == "er-cryo-turret" then
    d.cryo_turrets[id] = d.cryo_turrets[id] or {
      entity = ent,
      too_warm = false,
      temp = nil
    }
  elseif name == "er-fire-control-center" then
    local rec = d.fire_control[id] or {
      entity = ent,
      powered = false,
      circuit_ok = true,
      linked_radars = 0,
      linked_mounts = 0,
      online = false
    }
    rec.entity = ent
    d.fire_control[id] = rec
    ensure_fcc_director_render(ent, rec)
    sync_artillery_network(d)
  elseif name == "er-heavy-artillery" then
    local rec = d.artillery[id] or {
      entity = ent,
      powered = false,
      authorized = false,
      linked_radars = 0
    }
    rec.entity = ent
    d.artillery[id] = rec
    ensure_artillery_power_proxy(ent, rec)
    ent.disabled_by_script = true
    sync_artillery_network(d)
  elseif name == "er-steam-turret" or name == "flamethrower-turret" then
    d.airflow_turrets[id] = d.airflow_turrets[id] or {
      entity = ent,
      name = name,
      aligned_airflow = 0,
      boosted = false
    }
  elseif EXHAUST[name] then
    d.sources[id] = ent
  end
end

local function setup()
  local d = state()
  local er = bus.storage.get()
  for _, rec in pairs(er.entities) do
    if rec.entity and rec.entity.valid then track(rec.entity) end
  end
  sync_artillery_network(d)
end

function M.bind(runtime_bus)
  bus = runtime_bus
  local ms = bus.modules and bus.modules.milestones
  local register = ms and ms.register_guide_page
  if register then
    for _, p in ipairs({
      { "defense", "er-steam-turret", "er-thermal-fluid-defense" },
      { "alarm", "radar", "er-electrification" },
      { "arsenal", "er-induction-magazine", "er-induction-ammunition" },
      { "suits", "er-work-suit", "er-work-suit" }
    }) do
      local key = "er-defense.guide-" .. p[1]
      register{
        id = p[1], sprite = "item/" .. p[2], technology = p[3],
        title = { key }, diagram = { key .. "-diagram" },
        build = { key .. "-build" }, check = { key .. "-check" }
      }
    end
  end
end

M.on_init, M.on_configuration_changed = setup, setup
M.on_built = track

function M.on_removed(_, unit)
  local d = state()
  d.radars[unit], d.towers[unit], d.clutches[unit], d.sources[unit] = nil, nil, nil, nil
  d.mechanical_turrets[unit] = nil
  d.prism_towers[unit] = nil
  d.cryo_turrets[unit] = nil
  d.airflow_turrets[unit] = nil

  local fcc = d.fire_control[unit]
  if fcc then
    if fcc.director_render and fcc.director_render.valid then
      fcc.director_render.destroy()
    end
    d.fire_control[unit] = nil
    sync_artillery_network(d)
  end

  local art = d.artillery[unit]
  if art then
    if art.power_proxy and art.power_proxy.valid then
      art.power_proxy.destroy()
    end
    d.artillery[unit] = nil
  end
end

-- ============================================================================
-- 1. Cryo + Kinetic Synergy (`er-cryo-turret` <= -40 C Gate & `er-brittle-frost`)
-- ============================================================================

local function read_turret_coolant(ent)
  local total_amt = 0.0
  local min_temp = nil
  local weighted_temp = 0.0
  for i = 1, (ent.fluids_count or 0) do
    local f = ent.get_fluid(i)
    if f and (f.amount or 0) > 0.01 then
      local t = f.temperature or 15.0
      total_amt = total_amt + f.amount
      weighted_temp = weighted_temp + f.amount * t
      if min_temp == nil or t < min_temp then
        min_temp = t
      end
    end
  end
  if total_amt <= 0.01 then
    return 0.0, nil
  end
  return total_amt, (weighted_temp / total_amt)
end

local function step_cryo_turrets(d)
  for id, rec in pairs(d.cryo_turrets) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      d.cryo_turrets[id] = nil
    else
      local amt, temp = read_turret_coolant(ent)
      rec.amount = amt
      rec.temp = temp
      if amt > 0.05 and temp ~= nil and temp > CRYO_MAX_TEMP_C then
        rec.too_warm = true
        ent.disabled_by_script = true
        ent.custom_status = {
          diode = defines.entity_status_diode.red,
          label = { "er-defense.cryo-too-warm", string.format("%.0f", temp) }
        }
      else
        rec.too_warm = false
        if ent.disabled_by_script then
          ent.disabled_by_script = false
        end
        ent.custom_status = nil
      end
    end
  end
end

local function has_active_brittle_frost(d, entity, tick)
  local u = entity.unit_number
  local stickers = entity.stickers
  if stickers then
    for i = 1, #stickers do
      local st = stickers[i]
      if st and st.valid and st.name == "er-brittle-frost" then
        if u then
          local ttl = tonumber(st.time_to_live)
          local rem = ttl and math.min(BRITTLE_DURATION_TICKS, math.max(1, math.floor(ttl))) or 1
          local exp = tick + rem
          local prev = d.frosted_units[u]
          d.frosted_units[u] = (prev and prev < exp) and prev or exp
        end
        return true
      end
    end
    -- Live sticker list has no active `er-brittle-frost`: expire cache immediately
    if u then d.frosted_units[u] = nil end
    return false
  end
  if u then
    local exp = d.frosted_units[u]
    if exp then
      if exp >= tick then return true end
      d.frosted_units[u] = nil
    end
  end
  return false
end

function M.on_physical_entity_damaged(event)
  if in_brittle_bonus then return end
  local entity = event and event.entity
  if not (entity and entity.valid and (entity.health or 0) > 0) then return end

  local d = state()
  if next(d.frosted_units) == nil and next(d.cryo_turrets) == nil then return end
  if not has_active_brittle_frost(d, entity, event.tick) then return end

  local raw = event.original_damage_amount or 0
  if raw <= 0 then return end

  local res_map = entity.prototype and entity.prototype.resistances
  local pres = res_map and res_map["physical"]
  local d0 = (pres and pres.decrease) or 0.0
  local p0 = ((pres and pres.percent) or 0.0) / 100.0

  -- `er-brittle-frost`: -8 flat physical armor, -40% physical resistance (min -40% brittle vulnerability)
  local d_eff = math.max(0.0, d0 - 8.0)
  local p_eff = math.max(-0.40, p0 - 0.40)

  local after_flat
  if d_eff <= 0.0 then
    after_flat = raw
  elseif raw <= d_eff then
    after_flat = 1.0 / (1.0 + (d_eff - raw))
  else
    after_flat = math.max(1.0, raw - d_eff)
  end
  local target_final = math.max(0.0, after_flat * (1.0 - p_eff))
  local extra = target_final - (event.final_damage_amount or 0.0)
  if not (extra > 0.01 and extra < math.huge) or extra ~= extra then return end
  if extra > raw then extra = raw end

  in_brittle_bonus = true
  local cur_hp = entity.health or 0
  if cur_hp > extra then
    entity.health = cur_hp - extra
  else
    entity.die(event.force, event.cause)
  end
  in_brittle_bonus = false
end

-- ============================================================================
-- 2. Prism Beam Convergence & Tower-to-Tower Chaining (`er-prism-tower`)
-- ============================================================================

local function find_prism_target(ent, range)
  local surf = ent.surface
  if not (surf and surf.valid) then return nil end
  local pos = ent.position
  local force = ent.force
  local nearest = surf.find_nearest_enemy{
    position = pos,
    max_distance = range,
    force = force
  }
  if nearest and nearest.valid and nearest.is_entity_with_health and nearest.destructible then
    return nearest
  end
  local units = surf.find_enemy_units(pos, range, force)
  for i = 1, #units do
    local u = units[i]
    if u and u.valid and u.is_entity_with_health and u.destructible then
      return u
    end
  end
  return nil
end

local function draw_prism_attack_beam(ent, target_pos, watts, focus)
  if not (rendering and rendering.draw_sprite and rendering.draw_animation) then return end
  local surf = ent.surface
  if not (surf and surf.valid) then return end

  local from = { x = ent.position.x, y = ent.position.y - 0.48 }
  local dx = target_pos.x - from.x
  local dy = target_pos.y - from.y
  local len = math.sqrt(dx * dx + dy * dy)
  if len < 0.15 then return end

  local mid = { x = (from.x + target_pos.x) * 0.5, y = (from.y + target_pos.y) * 0.5 }
  local orient = ((math.atan2(dy, dx) / (2.0 * math.pi)) % 1.0)
  local p_norm = math.min(3.5, math.sqrt(math.max(0.10, watts / 1.0e6)))
  local w_scale = math.max(0.55, math.min(2.25, 0.58 + 0.38 * p_norm))
  local is_converged = watts >= 2.0e6 or (focus or 1.0) >= 2.0

  local halo_tint = is_converged
    and { r = 0.25, g = 0.82, b = 0.96, a = 0.28 }
    or  { r = 0.96, g = 0.58, b = 0.22, a = 0.26 }
  local core_tint = is_converged
    and { r = 0.78, g = 0.96, b = 1.00, a = 0.95 }
    or  { r = 1.00, g = 0.84, b = 0.48, a = 0.94 }

  rendering.draw_sprite{
    sprite = "er-optic-beam-halo",
    surface = surf,
    target = mid,
    x_scale = len,
    y_scale = w_scale * 1.45,
    orientation = orient,
    tint = halo_tint,
    render_layer = "light-effect",
    time_to_live = 16
  }
  rendering.draw_animation{
    animation = "er-optic-beam-core",
    surface = surf,
    target = mid,
    x_scale = len,
    y_scale = w_scale,
    orientation = orient,
    tint = core_tint,
    animation_speed = 0.65,
    render_layer = "light-effect",
    time_to_live = 16
  }
  rendering.draw_animation{
    animation = "er-optic-beam-flare",
    surface = surf,
    target = target_pos,
    x_scale = math.min(1.45, 0.62 + 0.24 * p_norm),
    y_scale = math.min(1.45, 0.62 + 0.24 * p_norm),
    tint = { r = 1.00, g = 0.52, b = 0.18, a = 0.95 },
    animation_speed = 0.75,
    render_layer = "light-effect",
    time_to_live = 16
  }
end

local function step_prism_towers(d, dt_s)
  if next(d.prism_towers) == nil then return end
  local opt_mod = bus and bus.modules and bus.modules.optics
  if not opt_mod then return end

  -- Pass 1: Locate candidate enemy targets for each prism tower
  local targets = {}
  local has_enemy = {}
  for id, rec in pairs(d.prism_towers) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      d.prism_towers[id] = nil
    else
      local _, focus = opt_mod.get_received_beam(id)
      local range = ((focus or 1.0) >= 2.0) and PRISM_FOCUSED_RANGE or PRISM_BASE_RANGE
      rec.range = range
      local onode = opt_mod.get_prism_tower_state and opt_mod.get_prism_tower_state(id)
      local mode = (onode and onode.prism_mode) or "auto"
      rec.mode = mode
      if mode ~= "relay" and not is_circuit_disabled(ent) then
        local tgt = find_prism_target(ent, range)
        if tgt then
          targets[id] = tgt
          has_enemy[id] = true
        end
      end
    end
  end

  -- Pass 2: If a prism tower is aimed directly into a reachable downstream prism tower that ALSO has
  -- a live enemy in range, chain into the downstream lead tower instead of splitting into weak beams.
  -- General cycle tie-break: if walking downstream returns to `id` (any cycle length >= 2), only the
  -- highest `unit_number` in that cycle fires while the rest chain into it.
  local down_map = {}
  if opt_mod.find_downstream_prism_tower then
    for id in pairs(has_enemy) do
      local down_id = opt_mod.find_downstream_prism_tower(id)
      if down_id and down_id ~= id and has_enemy[down_id] then
        down_map[id] = down_id
      end
    end
  end

  local graph_changed = false
  for id, rec in pairs(d.prism_towers) do
    local should_engage = false
    if has_enemy[id] then
      local nxt = down_map[id]
      if not nxt then
        should_engage = true
      else
        local visited = { [id] = true }
        local curr = nxt
        local max_id = id
        local in_own_cycle = false
        while curr do
          if curr == id then
            in_own_cycle = true
            break
          end
          if visited[curr] then
            break
          end
          visited[curr] = true
          if curr > max_id then max_id = curr end
          curr = down_map[curr]
        end
        should_engage = in_own_cycle and (id == max_id) or false
      end
    end
    rec.engaged = should_engage
    if opt_mod.set_prism_tower_engaged and opt_mod.set_prism_tower_engaged(id, should_engage) then
      graph_changed = true
    end
  end

  -- Settle converged beam watts immediately if relay -> engagement topology flipped
  if graph_changed and opt_mod.update then
    opt_mod.update(game.tick, 15)
  end

  -- Pass 3: Convert converged incoming optical power into thermal-laser target DPS
  for id, rec in pairs(d.prism_towers) do
    local ent = rec.entity
    if ent and ent.valid and rec.engaged then
      local watts, focus = opt_mod.get_received_beam(id)
      local tgt = targets[id]
      if watts >= PRISM_MIN_FIRE_W and tgt and tgt.valid then
        local focus_mult = 1.0 + 0.15 * math.min(4.0, math.max(0.0, (focus or 1.0) - 1.0))
        local dps = PRISM_DPS_PER_MW * (watts / 1.0e6) * focus_mult
        rec.last_dps = dps
        local dmg = dps * dt_s
        local tpos = { x = tgt.position.x, y = tgt.position.y }
        draw_prism_attack_beam(ent, tpos, watts, focus)
        pcall(function() tgt.damage(dmg * 0.60, ent.force, "laser", ent, ent) end)
        if tgt.valid then
          pcall(function() tgt.damage(dmg * 0.40, ent.force, "fire", ent, ent) end)
        end
        -- If target was eliminated and sector is now clear, resume downstream relay on next tick
        if not tgt.valid and not find_prism_target(ent, rec.range or PRISM_BASE_RANGE) then
          rec.engaged = false
          if opt_mod.set_prism_tower_engaged then
            opt_mod.set_prism_tower_engaged(id, false)
          end
        end
      else
        rec.last_dps = 0
      end
    else
      rec.last_dps = 0
    end
  end
end

-- ============================================================================
-- 3. Open Airflow + Steam / Flamethrower Turret Synergy (`A >= 0.4` from behind)
-- ============================================================================

local function get_flamethrower_fuel(ent)
  for idx = 1, #FLAME_FLUIDS do
    local fname = FLAME_FLUIDS[idx]
    local cnt = ent.get_fluid_count(fname)
    if cnt >= 0.8 then
      return fname, cnt
    end
  end
  return nil, 0
end

local function find_cone_target(ent, min_r, max_r)
  local surf = ent.surface
  if not (surf and surf.valid) then return nil end
  local dir = bus.grid.snap_cardinal(ent.direction)
  local fv = bus.grid.dir_vector(dir)
  local pos = ent.position
  local units = surf.find_enemy_units(pos, max_r, ent.force)
  local best_u, best_d2 = nil, 1e12
  local min_r2 = min_r * min_r
  local max_r2 = max_r * max_r

  for i = 1, #units do
    local u = units[i]
    if u and u.valid and u.is_entity_with_health and u.destructible then
      local dx = u.position.x - pos.x
      local dy = u.position.y - pos.y
      local d2 = dx * dx + dy * dy
      if d2 >= min_r2 and d2 <= max_r2 then
        local dist = math.sqrt(d2)
        -- 120-deg forward firing arc: cos(angle) >= cos(60 deg) = 0.5
        local dot = (dx * fv.x + dy * fv.y) / math.max(1e-4, dist)
        if dot >= 0.5 and d2 < best_d2 then
          best_d2 = d2
          best_u = u
        end
      end
    end
  end
  return best_u
end

local function consume_turret_fluid(ent, fluid_name, need)
  local rem = need
  for i = 1, (ent.fluids_count or 0) do
    if rem <= 1e-4 then break end
    local f = ent.get_fluid(i)
    if f and f.name == fluid_name and (f.amount or 0) > 0.01 then
      local taken = ent.remove_fluid(i, math.min(f.amount, rem))
      local amt = (type(taken) == "table" and taken.amount) or (type(taken) == "number" and taken) or 0
      rem = rem - amt
    end
  end
  return (need - rem)
end

local function step_airflow_turrets(d)
  if next(d.airflow_turrets) == nil then return end
  local pneu = bus and bus.modules and bus.modules.pneumatic
  if not (pneu and pneu.get_directional_entity_airflow) then return end

  for id, rec in pairs(d.airflow_turrets) do
    local ent = rec.entity
    if not (ent and ent.valid) then
      d.airflow_turrets[id] = nil
    else
      local dir = bus.grid.snap_cardinal(ent.direction)
      local aligned_a = pneu.get_directional_entity_airflow(ent, dir)
      local boosted = (aligned_a >= AIRFLOW_BOOST_THRESHOLD)
      rec.aligned_airflow = aligned_a
      rec.boosted = boosted

      if boosted and not ent.disabled_by_script and not is_circuit_disabled(ent) then
        local is_steam = (rec.name == "er-steam-turret")
        local fname, avail = nil, 0
        if is_steam then
          fname, avail = "steam", ent.get_fluid_count("steam")
        else
          fname, avail = get_flamethrower_fuel(ent)
        end

        local min_need = is_steam and 1.8 or 0.75
        if fname and avail >= min_need then
          local tgt = ent.shooting_target
          if not (tgt and tgt.valid) then
            -- Engage targets inside the +35% draft-extended forward cone!
            local min_r = is_steam and 4.0 or 6.0
            local max_r = (is_steam and 19.0 or 30.0) * AIRFLOW_RANGE_MULT
            tgt = find_cone_target(ent, min_r, max_r)
          end
          if tgt and tgt.valid then
            local used = consume_turret_fluid(ent, fname, min_need * 0.5)
            if used > 0.1 then
              local fv = bus.grid.dir_vector(dir)
              local nozzle = {
                x = ent.position.x + fv.x * 0.9,
                y = ent.position.y + fv.y * 0.9 - 0.25
              }
              local stream_name = is_steam and "er-steam-jet-boosted" or "flamethrower-fire-stream"
              local st_ent = ent.surface.create_entity{
                name = stream_name,
                position = nozzle,
                source = ent,
                target = tgt
              }
              if not st_ent then
                ent.surface.create_entity{
                  name = stream_name,
                  position = nozzle,
                  source_position = nozzle,
                  target_position = tgt.position
                }
              end
            end
          end
        end
      end
    end
  end
end

-- ============================================================================
-- 4. Industrial Pollution, Scrubbing & Raid Reserve Interlocks
-- ============================================================================

function M.on_extra_fuel(ent, joules)
  if joules > 0 and polluted(ent.surface) then
    ent.surface.pollute(ent.position, joules * 15 / (4e6 * 60), ent.name)
  end
end

local function dust(d, mech)
  if not game.map_settings.pollution.enabled then return end
  for id, ent in pairs(d.sources) do
    local work = mech.machine_state[id]
    if ent.valid and work and work.active and work.rpm > 0
      and ent.status == defines.entity_status.working and polluted(ent.surface) then
      ent.surface.pollute(ent.position, EXHAUST[ent.name] * work.rpm / 3600, ent.name)
    end
  end
end

local function scrubbing(entity)
  local recipe = entity.get_recipe()
  return recipe and recipe.name == SCRUB
end

local function scrub(rec)
  local ent = rec.entity
  if not scrubbing(ent) then
    if rec.paused then ent.disabled_by_script = false end
    rec.paused, rec.last = nil, nil
    return
  end
  local surface, pos = ent.surface, ent.position
  local enabled = polluted(surface)
  local cloud = enabled and surface.get_pollution(pos) or 0
  local count = ent.products_finished
  local batches = math.max(0, count - (rec.last or count))
  rec.last = count
  if batches > 0 and cloud > 0 then
    local removed = math.min(cloud, CAPTURE * batches)
    cloud = cloud - removed
    surface.set_pollution(pos, cloud)
    surface.pollution_statistics.on_flow(ent.name, -removed)
    rec.total = rec.total + removed
  end
  local pause = not enabled or cloud < CAPTURE
  if pause ~= rec.paused then
    if pause or rec.paused then ent.disabled_by_script = pause end
    rec.paused = pause
  end
end

local function active_radar(rec)
  local e = rec.entity
  return e.valid and e.energy > 0 and not e.disabled_by_script and not e.disabled_by_control_behavior
end

local function sweep(d, radar, tick)
  local e = radar.entity
  radar.count = 0
  if not active_radar(radar) then return end
  local units = e.surface.find_enemy_units(e.position, ALERT_RADIUS, e.force)
  radar.count = #units
  if radar.count == 0 then return end
  local fresh = not radar.until_tick or radar.until_tick < tick
  radar.until_tick = tick + HOLD_TICKS
  if not (fresh and radar.watch) then return end
  local key = e.surface_index .. "-" .. e.force.index
  if (d.notifications[key] or 0) > tick then return end
  d.notifications[key] = tick + 45 * 60
  local p = units[1].position
  e.force.print({ "er-defense.contact", radar.count,
    string.format("[gps=%.1f,%.1f,%s]", p.x, p.y, e.surface.name) })
end

local function under_attack(d, ent, tick)
  local p, radius2 = ent.position, ALERT_RADIUS * ALERT_RADIUS
  local covered = false
  for _, r in pairs(d.radars) do
    local radar = r.entity
    if active_radar(r) and radar.surface_index == ent.surface_index and radar.force == ent.force then
      local q = radar.position
      if (p.x - q.x)^2 + (p.y - q.y)^2 <= radius2 then
        covered = true
        if (r.until_tick or -1) >= tick then return true, true end
      end
    end
  end
  return false, covered
end

local function interlock(d, mech, node, tick)
  local ent, mode = node.entity, node.interlock or "manual"
  local open = false
  if mode == "air" and polluted(ent.surface) then
    local value = ent.surface.get_pollution(ent.position)
    open = value >= TRIP_AT or (node.interlock_open == true and value > RESET_AT)
  elseif mode == "alarm" then
    open, node.radar_covered = under_attack(d, ent, tick)
  end
  if open ~= (node.interlock_open == true) then
    node.interlock_open = open
    mech.dirty = true
  end
end

function M.on_controls_changed(entity)
  if not (entity and entity.valid) then return end
  if entity.name == "er-clutch" then
    local mech = bus.storage.get().mechanical
    local node = mech.nodes[entity.unit_number]
    if node then interlock(state(), mech, node, game.tick) end
  end
end
M.on_rotated = M.on_controls_changed

-- ============================================================================
-- 5. Cadenced Tick & Process Updates
-- ============================================================================

function M.update(tick)
  local d = state()
  local mech = bus.storage.get().mechanical
  for _, rec in pairs(d.towers) do
    if rec.entity.valid then scrub(rec) end
  end
  sync_artillery_network(d)

  if tick % 240 == 0 and next(d.frosted_units) ~= nil then
    for u, exp in pairs(d.frosted_units) do
      if exp < tick then d.frosted_units[u] = nil end
    end
  end

  if tick % 60 ~= 0 or d.last_tick == tick then return end
  d.last_tick = tick
  dust(d, mech)
  for _, r in pairs(d.radars) do sweep(d, r, tick) end
  for unit, ent in pairs(d.clutches) do
    local node = mech.nodes[unit]
    if ent.valid and node and (node.interlock or node.interlock_open) then
      interlock(d, mech, node, tick)
    end
  end
end

function M.on_script_trigger_effect(event)
  local eid = event.effect_id
  if eid == "er-apply-brittle-frost" then
    local tgt = event.target_entity
    if tgt and tgt.valid and tgt.unit_number then
      state().frosted_units[tgt.unit_number] = event.tick + BRITTLE_DURATION_TICKS
    end
    return
  end

  if eid ~= "er-pulse-ring" then return end
  local pos = event.target_position or event.source_position
  local surface = game.surfaces[event.surface_index]
  if not (surface and pos) then return end
  local waves = state().pulses
  for i, radius in ipairs({ 9, 3 }) do
    local obj = rendering.draw_circle{
      surface = surface, target = pos, color = i == 1 and { 0.18, 0.88, 1, 0.92 } or { 0.76, 0.48, 1, 0.92 },
      width = i == 1 and 4 or 8, radius = 0.1, filled = false, time_to_live = 28
    }
    waves[#waves + 1] = { object = obj, tick = event.tick, radius = radius }
  end
end

function M.on_tick(tick)
  local d = state()
  local waves = d.pulses
  for i = #waves, 1, -1 do
    local w = waves[i]
    local age = tick - w.tick
    if not w.object.valid or age >= 27 then
      table.remove(waves, i)
    else
      local f = 1 - (1 - age / 27)^3
      w.object.radius = math.max(0.1, w.radius * f)
      w.object.width = math.max(0.5, (1 - age / 27) * 6)
    end
  end

  if tick % 15 == 3 then
    step_cryo_turrets(d)
    step_airflow_turrets(d)
    step_prism_towers(d, 0.25)
  end
end

-- ============================================================================
-- 6. GUI Actions, Left Diagnostic Panel (`get_inspector_data`) & Selection Overlays
-- ============================================================================

function M.on_gui_action(unit, action, player)
  local d, mech = state(), bus.storage.get().mechanical
  local radar, node = d.radars[unit], mech.nodes[unit]
  if radar and action == "watch" then
    radar.watch = not radar.watch
    return true
  end
  if d.prism_towers[unit] and action == "cycle_prism_mode" then
    local opt_mod = bus.modules and bus.modules.optics
    if opt_mod and opt_mod.get_prism_tower_state and opt_mod.set_prism_tower_mode then
      local onode = opt_mod.get_prism_tower_state(unit)
      local cur = (onode and onode.prism_mode) or "auto"
      opt_mod.set_prism_tower_mode(unit, cur == "auto" and "relay" or "auto")
      step_prism_towers(d, 0.0)
      return true
    end
  end
  if node and d.clutches[unit] then
    if action == "interlock" then
      node.interlock = NEXT_MODE[node.interlock or "manual"] or "manual"
      node.interlock_open = false
      interlock(d, mech, node, game.tick)
      mech.dirty = true
      bus.modules.mechanical.update(game.tick, 0)
      return true
    end
    return bus.modules.mechanical.on_gui_action(unit, action, player)
  end
  return false
end

local function pollution_metric(T, ent)
  return {
    label = T("pollution", "Chunk pollution"),
    value = polluted(ent.surface) and string.format("%.1f", ent.surface.get_pollution(ent.position))
      or T("off", "Off")
  }
end

local function count_turret_ammo(ent)
  local inv = ent.get_inventory(defines.inventory.turret_ammo)
    or ent.get_inventory(defines.inventory.artillery_turret_ammo)
  if not inv or inv.is_empty() then return 0 end
  local total = 0
  for i = 1, #inv do
    local st = inv[i]
    if st and st.valid_for_read then
      total = total + st.count
    end
  end
  return total
end

function M.get_inspector_data(unit, localised)
  local d = state()
  local rec = bus.storage.get().entities[unit]
  if not rec or not rec.entity.valid then return nil end
  local e = rec.entity
  local T = inspect.translator(localised, "er-defense")

  -- 1. Clutch Raid / Air-Quality Interlock extension
  if d.clutches[unit] then
    local info = bus.modules.mechanical.get_inspector_data(unit, localised)
    local node = bus.storage.get().mechanical.nodes[unit]
    if not (info and node) then return nil end
    local mode = node.interlock or "manual"
    local label = mode == "air" and T("mode-air", "Air quality")
      or mode == "alarm" and T("mode-alarm", "Raid reserve") or T("mode-manual", "Off")
    info.metrics[#info.metrics + 1] = { label = T("lock", "Interlock"), value = label }
    if mode == "air" then
      info.metrics[#info.metrics + 1] = pollution_metric(T, e)
      info.bottlenecks = { T("air-hint", "Open at 15 pollution and reconnect at 5. Keep the scrubber upstream.") }
    elseif mode == "alarm" then
      info.bottlenecks = { node.radar_covered
        and T("alarm-hint", "Shed this branch until 12 s after the last radar contact.")
        or T("no-radar", "Place a powered radar within 64 tiles. This branch stays connected without a signal.") }
    end
    if node.interlock_open then
      info.status_level, info.status_text = "warn", T("cut", "Load shed by interlock")
    end
    info.actions = info.actions or {}
    info.actions[#info.actions + 1] = { id = "interlock", caption = T("change", "Interlock: %s", label) }
    return info
  end

  -- 2. Shaft-Driven Autocannon Turret (`er-mechanical-turret`)
  if e.name == "er-mechanical-turret" then
    local mech_mod = bus.modules and bus.modules.mechanical
    local snap = mech_mod and mech_mod.get_debug_snapshot and mech_mod.get_debug_snapshot(unit)
    local net = mech_mod and mech_mod.get_network_info and mech_mod.get_network_info(unit)
    local rpm = (snap and snap.rpm) or 0
    local alpha = (net and net.speed_alpha) or 1.0
    local fw_j = (net and net.flywheel_joules) or 0
    local fw_discharging = (net and (net.flywheel_tau or 0) > 0.05) or false
    local ammo_cnt = count_turret_ammo(e)
    local rate_pct = math.min(100.0, (rpm / energy.BASE_RPM) * math.min(1.0, alpha) * 100.0)

    local status, level, tips = nil, "ok", {}
    if is_circuit_disabled(e) then
      status, level = T("blocked", "Circuit disabled"), "warn"
    elseif rpm <= 0.25 then
      status, level = T("mt-no-shaft", "Stopped: No shaft power (0 RPM)"), "error"
      tips[1] = T("mt-hint-power", "Connect a live drive shaft to the West or East flange; add an Inertia Flywheel to survive outages.")
    elseif ammo_cnt <= 0 then
      status, level = T("mt-no-ammo", "Waiting for magazine ammo"), "warn"
      tips[1] = T("mt-hint-ammo", "Load firearm, piercing, or induction magazines via a pass-through mechanical inserter.")
    elseif fw_discharging then
      status, level = T("mt-flywheel", "Firing on Flywheel reserve (%s)", string.format("%.2f MJ", fw_j / 1e6)), "warn"
    elseif alpha < 0.95 then
      status, level = T("mt-slowed", "Slowed: Torque deficit (%s%%)", string.format("%.0f", alpha * 100)), "warn"
      tips[1] = T("mt-hint-power", "Connect a live drive shaft to the West or East flange; add an Inertia Flywheel to survive outages.")
    else
      status = T("mt-ready", "Shaft powered (%s)", energy.format_rpm(rpm))
    end

    local metrics = {
      { label = T("mt-rpm", "Shaft Speed"), value = energy.format_rpm(rpm) },
      { label = T("mt-rate", "Max Fire Rate"), value = string.format("%.0f%%", rate_pct) },
      { label = T("mt-flywheel-reserve", "Flywheel Backup"), value = string.format("%.2f MJ", fw_j / 1e6) },
      { label = T("mt-ammo", "Loaded Ammo"), value = tostring(ammo_cnt) }
    }
    return {
      title = { "entity-name.er-mechanical-turret" },
      domain = "defense",
      status_text = status,
      status_level = level,
      metrics = metrics,
      bottlenecks = (#tips > 0) and tips or nil
    }
  end

  -- 3. Prism Beam Defense Tower (`er-prism-tower`)
  if e.name == "er-prism-tower" then
    local opt_mod = bus.modules and bus.modules.optics
    local onode = opt_mod and opt_mod.get_prism_tower_state and opt_mod.get_prism_tower_state(unit)
    local prec = d.prism_towers[unit]
    local in_w, focus = 0, 1.0
    if opt_mod and opt_mod.get_received_beam then
      in_w, focus = opt_mod.get_received_beam(unit)
    end
    local out_w = (onode and onode.last_out_watts) or 0
    local beams = (onode and onode.beam_count) or 0
    local mode = (onode and onode.prism_mode) or "auto"
    local dname = bus.grid.DIR8_NAMES[bus.grid.snap_8way(e.direction)] or "N"
    local range = ((focus or 1.0) >= 2.0) and PRISM_FOCUSED_RANGE or PRISM_BASE_RANGE
    local mode_label = (mode == "relay")
      and T("prism-mode-relay", "Dedicated Relay Chainer")
      or  T("prism-mode-auto", "Auto (Engage / Relay)")

    local status, level = nil, "ok"
    local tips = nil
    if in_w < 1.0 then
      status, level = T("prism-idle", "No optical beam (0 W)"), "warn"
      tips = { T("prism-hint", "Feed up to 7 incoming 8-way beams from lasers, heliostats, or upstream prism towers; rotate (R) to aim relay chaining.") }
    elseif prec and prec.engaged and (prec.last_dps or 0) > 0 then
      status = T("prism-firing", "Engaging target (%s · %s DPS)",
        energy.format_watts(in_w), string.format("%.0f", prec.last_dps))
    else
      status = T("prism-relaying", "Idle · Relaying beam (%s -> %s)", energy.format_watts(out_w), dname)
    end

    local out_str = (prec and prec.engaged)
      and string.format("%.0f DPS", prec.last_dps or (PRISM_DPS_PER_MW * in_w / 1e6))
      or string.format("%s (%s)", energy.format_watts(out_w), dname)

    return {
      title = { "entity-name.er-prism-tower" },
      domain = "defense",
      status_text = status,
      status_level = level,
      metrics = {
        { label = T("prism-in", "Converged Beam In"), value = energy.format_watts(in_w) },
        { label = T("prism-beams", "Incoming Beams"), value = tostring(beams) },
        { label = T("prism-out", "Relay / Target Output"), value = out_str },
        { label = T("prism-range", "Engagement Range"), value = string.format("%.0f tiles", range) },
        { label = T("prism-mode", "Operating Mode"), value = mode_label }
      },
      actions = {
        { id = "cycle_prism_mode", caption = T("prism-cycle-mode", "Switch Prism Mode (%s)", mode_label) }
      },
      bottlenecks = tips
    }
  end

  -- 4. Cryogenic Shock Turret (`er-cryo-turret`)
  if e.name == "er-cryo-turret" then
    local amt, temp = read_turret_coolant(e)
    local status, level = nil, "ok"
    if is_circuit_disabled(e) then
      status, level = T("blocked", "Circuit disabled"), "warn"
    elseif amt <= 0.1 then
      status, level = T("cryo-dry", "Waiting for chilled coolant"), "error"
    elseif temp and temp > CRYO_MAX_TEMP_C then
      status, level = T("cryo-too-warm", "Stopped: Coolant too warm (%s °C > -40 °C)", string.format("%.0f", temp)), "error"
    elseif e.shooting_target and e.shooting_target.valid then
      status = T("cryo-firing", "Freezing targets (Brittle Frost)")
    else
      status = T("cryo-ready", "Cryo ready (%s °C)", string.format("%.0f", temp or -60))
    end

    return {
      title = { "entity-name.er-cryo-turret" },
      domain = "defense",
      status_text = status,
      status_level = level,
      metrics = {
        { label = T("cryo-fluid", "Coolant Buffer"), value = string.format("%.1f", amt) },
        { label = T("cryo-temp", "Coolant Temperature"), value = temp and string.format("%.1f °C", temp) or "—" },
        { label = T("cryo-debuff", "Brittle Frost Effect"), value = T("cryo-debuff-val", "-50% speed · -8 / -40% physical armor (4 s)") }
      },
      bottlenecks = { T("cryo-hint", "Pipe <= -40 °C thermal coolant from a Cryogenic Heat Pump; pair with Shaft Autocannons to shatter armored targets.") }
    }
  end

  -- 5. Ballistic Fire-Control Center (`er-fire-control-center`)
  if e.name == "er-fire-control-center" then
    sync_artillery_network(d)
    local fcc = d.fire_control[unit]
    local status, level = nil, "ok"
    if not (fcc and fcc.powered) then
      status, level = T("fcc-no-power", "Offline: Supply 600 kW electric power"), "error"
    elseif not fcc.circuit_ok then
      status, level = T("blocked", "Circuit disabled"), "warn"
    elseif (fcc.linked_radars or 0) <= 0 then
      status, level = T("fcc-no-radar", "Standby: No powered radar within 128 tiles"), "warn"
    else
      status = T("fcc-online", "Fire-Control Active (%s radars, %s mounts)",
        tostring(fcc.linked_radars), tostring(fcc.linked_mounts or 0))
    end
    return {
      title = { "entity-name.er-fire-control-center" },
      domain = "defense",
      status_text = status,
      status_level = level,
      metrics = {
        { label = T("fcc-radars", "Linked Radars (<= 128 tiles)"), value = tostring(fcc and fcc.linked_radars or 0) },
        { label = T("fcc-mounts", "Linked Artillery (<= 96 tiles)"), value = tostring(fcc and fcc.linked_mounts or 0) }
      },
      bottlenecks = (not (fcc and fcc.online))
        and { T("fcc-hint", "Keep powered with at least one active friendly radar within 128 tiles to authorize Modular Heavy Artillery within 96 tiles.") }
        or nil
    }
  end

  -- 6. Modular Heavy Artillery Mount (`er-heavy-artillery`)
  if e.name == "er-heavy-artillery" then
    sync_artillery_network(d)
    local art = d.artillery[unit]
    local shells = count_turret_ammo(e)
    local status, level = nil, "ok"
    if not (art and art.circuit_ok ~= false) then
      status, level = T("blocked", "Circuit disabled"), "warn"
    elseif not (art and art.powered) then
      status, level = T("art-no-power", "Disabled: Supply 500 kW electric power"), "error"
    elseif not art.has_fcc then
      if art.unscouted_fcc then
        status, level = T("art-no-radar", "Disabled: Fire-Control lacks powered radar (<= 128 tiles)"), "error"
      else
        status, level = T("art-no-fcc", "Disabled: No active Fire-Control Center (<= 96 tiles)"), "error"
      end
    elseif shells <= 0 then
      status, level = T("art-no-ammo", "Authorized · Waiting for artillery shells"), "warn"
    else
      status = T("art-ready", "Authorized & Powered (Ready)")
    end

    return {
      title = { "entity-name.er-heavy-artillery" },
      domain = "defense",
      status_text = status,
      status_level = level,
      metrics = {
        {
          label = T("art-power", "Mount Servo Power"),
          value = (art and art.powered) and T("art-power-ok", "Online (500 kW)") or T("art-power-off", "Unpowered (0 W)")
        },
        {
          label = T("art-fcc", "Fire-Control Link"),
          value = (art and art.has_fcc)
            and T("art-fcc-ok", "Linked (%s radars scouting)", tostring(art.linked_radars or 0))
            or  T("art-fcc-missing", "Unlinked")
        },
        { label = T("art-shells", "Loaded Shells"), value = tostring(shells) }
      },
      bottlenecks = (not (art and art.authorized))
        and { T("art-hint", "Requires 500 kW power, external shell loader, and an active Fire-Control Center (within 96 tiles) linked to a powered radar (within 128 tiles).") }
        or nil
    }
  end

  -- 7. Radar, Wet Scrubber, Steam Turret & Flamethrower Turret
  local metrics = {}
  local status, level, tips, actions = nil, "ok", nil, nil
  local radar, tower = d.radars[unit], d.towers[unit]
  if radar then
    local online = active_radar(radar)
    if not online then
      status, level = T("offline", "Radar offline"), "error"
    elseif radar.count > 0 then
      status, level = T("nearby", "%s hostiles within 64 tiles", radar.count), "error"
    elseif (radar.until_tick or -1) >= game.tick then
      status, level = T("hold", "All clear in %s s", math.ceil((radar.until_tick - game.tick) / 60)), "warn"
    else
      status = T("clear", "No hostiles within 64 tiles")
    end
    metrics[1] = pollution_metric(T, e)
    local enemy = game.forces.enemy
    if enemy then
      metrics[2] = { label = T("evolution", "Evolution"),
        value = string.format("%.1f%%", enemy.get_evolution_factor(e.surface) * 100) }
    end
    actions = { { id = "watch", caption = radar.watch and T("mute", "Mute alerts") or T("watch", "Enable raid alerts") } }
    tips = { T("radar-hint", "Nearby clutches in raid reserve mode automatically shed load on contact.") }

  elseif tower and scrubbing(e) then
    if not polluted(e.surface) then
      status, level = T("disabled", "This surface has no industrial pollution"), "warn"
    elseif tower.paused then
      status = T("clean", "Clean air · standing by")
    elseif e.status == defines.entity_status.working then
      status = T("wash", "Scrubbing exhaust")
    elseif e.energy <= 0 then
      status, level = T("power", "Supply 150 kW"), "error"
    else
      status, level = T("feed", "Waiting for stone and water"), "warn"
    end
    metrics = {
      pollution_metric(T, e),
      { label = T("capacity", "Capacity"), value = T("rate", "%s/min", string.format("%.1f", 12 * e.crafting_speed)) },
      { label = T("captured", "Removed here"), value = string.format("%.1f", tower.total) }
    }
    tips = { T("wash-hint", "One stone and 100 water remove 2 pollution here. Aim a blower at the tower to speed it up.") }

  elseif e.name == "er-steam-turret" then
    local steam = e.get_fluid_count("steam")
    local pneu = bus.modules and bus.modules.pneumatic
    local air = (pneu and pneu.get_directional_entity_airflow and pneu.get_directional_entity_airflow(e, e.direction)) or 0
    local boosted = air >= AIRFLOW_BOOST_THRESHOLD
    local air_pct = string.format("%.0f", air * 100)
    if e.disabled_by_control_behavior then
      status, level = T("blocked", "Circuit disabled"), "warn"
    elseif steam < 1.8 then
      status, level = T("dry", "No steam"), "error"
    elseif e.shooting_target and e.shooting_target.valid then
      status = boosted and T("firing-boosted", "Draft-boosted firing (+35% range)") or T("firing", "Suppressing targets")
    else
      status = boosted and T("ready-boosted", "Draft-boosted (+35% range)") or T("ready", "Steam ready")
    end
    metrics = {
      { label = T("steam", "Steam"), value = string.format("%.0f", steam) },
      { label = T("arc", "Fire arc"), value = boosted and T("arc-value-boosted", "4–25.6 tiles · 120° (Draft-boosted)") or T("arc-value", "4–19 tiles · 120°") },
      { label = T("airflow-draft", "Rear Airflow Draft"), value = boosted and T("airflow-boosted", "%s%% (+35%% Range & Pressure)", air_pct) or T("airflow-none", "%s%% (Aim blower >= 40%% from behind)", air_pct) },
      { label = T("slow", "Slow"), value = "40% · 1.25 s" }
    }
    tips = { T("jet-hint", "Feed steam through either rear port. Aim an open blower/fan (>= 40% airflow) from behind to extend range +35%.") }

  elseif e.name == "flamethrower-turret" then
    local _, fuel = get_flamethrower_fuel(e)
    local pneu = bus.modules and bus.modules.pneumatic
    local air = (pneu and pneu.get_directional_entity_airflow and pneu.get_directional_entity_airflow(e, e.direction)) or 0
    local boosted = air >= AIRFLOW_BOOST_THRESHOLD
    local air_pct = string.format("%.0f", air * 100)
    if e.disabled_by_control_behavior then
      status, level = T("blocked", "Circuit disabled"), "warn"
    elseif fuel < 0.8 then
      status, level = T("flame-dry", "Waiting for liquid fuel"), "error"
    else
      status = boosted and T("ready-boosted", "Draft-boosted (+35% range)") or T("flame-ready", "Fuel ready")
    end
    metrics = {
      { label = T("arc", "Fire arc"), value = boosted and T("flame-arc-boosted", "6–40.5 tiles · 120° (Draft-boosted)") or T("flame-arc-normal", "6–30 tiles · 120°") },
      { label = T("airflow-draft", "Rear Airflow Draft"), value = boosted and T("airflow-boosted", "%s%% (+35%% Range & Pressure)", air_pct) or T("airflow-none", "%s%% (Aim blower >= 40%% from behind)", air_pct) }
    }
    tips = { T("flame-hint", "Align open airflow (>= 40%) from a blower or electric fan behind the turret to extend stream range +35%.") }

  else
    return nil
  end

  return {
    title = { "entity-name." .. e.name },
    domain = "defense",
    metrics = metrics,
    status_text = status,
    status_level = level,
    actions = actions,
    bottlenecks = tips
  }
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid) then return nil end
  local pos = entity.position
  local name = entity.name
  if name == "radar" then
    return { {
      type = "circle", target = pos, radius = ALERT_RADIUS,
      color = { 0.4, 0.85, 1, 0.65 }, width = 2, filled = false
    } }
  elseif name == "er-cooling-tower" and scrubbing(entity) then
    local x, y = math.floor(pos.x / 32) * 32, math.floor(pos.y / 32) * 32
    return { {
      type = "rectangle", left_top = { x, y }, right_bottom = { x + 32, y + 32 },
      color = { 0.45, 0.95, 0.7, 0.65 }, width = 3, filled = false
    } }
  elseif name == "er-fire-control-center" then
    return {
      {
        type = "circle", target = pos, radius = FCC_ARTILLERY_RADIUS,
        color = { 0.95, 0.72, 0.25, 0.65 }, width = 2.5, filled = false
      },
      {
        type = "circle", target = pos, radius = FCC_RADAR_RADIUS,
        color = { 0.35, 0.85, 1.0, 0.45 }, width = 2.0, filled = false
      }
    }
  elseif name == "er-heavy-artillery" then
    local d = state()
    local primitives = {}
    local r2 = FCC_ARTILLERY_RADIUS * FCC_ARTILLERY_RADIUS
    for _, fcc in pairs(d.fire_control) do
      local fe = fcc.entity
      if fe and fe.valid and fe.surface_index == entity.surface_index and fe.force == entity.force then
        local dx, dy = pos.x - fe.position.x, pos.y - fe.position.y
        if (dx * dx + dy * dy) <= r2 then
          primitives[#primitives + 1] = {
            type = "line",
            from = pos,
            to = fe.position,
            color = fcc.online and { 0.30, 0.95, 0.48, 0.85 } or { 0.95, 0.32, 0.22, 0.80 },
            width = 2.5
          }
        end
      end
    end
    return (#primitives > 0) and primitives or nil
  end
  return nil
end

return M
