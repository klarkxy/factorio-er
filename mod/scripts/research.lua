-- Factorio: Megastructures — Unified Shaft-Powered Research Center & Science Flow Inspector (#24)
-- 1. Drives `er-research-center`, `er-crusher-screener`, and `er-precision-lathe` via W/E pass-through
--    mechanical shafts (`local_effect = { speed = (rpm / 60) - 1 }` when `rpm > 0`, and clean
--    `disabled_by_script = true` + `local_effect = nil` at `0 RPM` so `-99.99%` never leaks!).
--    Automatically delegates to `bus.modules.mechanical.get_machine_rpm` once PR-1a (#20/#21) is present.
-- 2. Reports live mechanical shaft RPM + per-minute production/consumption of all 8 `er-card-*`
--    discipline science cards on `er-research-center` (and legacy `lab`).

local energy = require("scripts.util.energy")
local text = require("scripts.util.inspector")

local M = {}
local bus

local NORTH = defines.direction.north
local EAST  = defines.direction.east
local SOUTH = defines.direction.south
local WEST  = defines.direction.west
local S     = defines.entity_status

local TRACKED_MACHINES = {
  ["er-research-center"]  = "lab",
  ["er-crusher-screener"] = "crafter",
  ["er-precision-lathe"]  = "crafter"
}

-- Legacy v0.1.0 mechanical node port map (used ONLY when PR-1a's `get_machine_rpm` is not loaded yet)
local THROUGH_3X3 = {
  { dx = -1, dy = 0, dir = WEST },
  { dx =  1, dy = 0, dir = EAST }
}
local ALL_4WAY_1X1 = {
  { dx = 0, dy = 0, dir = NORTH },
  { dx = 0, dy = 0, dir = EAST  },
  { dx = 0, dy = 0, dir = SOUTH },
  { dx = 0, dy = 0, dir = WEST  }
}
local LEGACY_MECH_PORTS = {
  ["er-waterwheel"]           = { { dx = -1, dy = 0, dir = WEST }, { dx = 1, dy = 0, dir = EAST }, { dx = 0, dy = 1, dir = SOUTH } },
  ["er-steam-engine"]         = THROUGH_3X3,
  ["er-electric-motor"]       = THROUGH_3X3,
  ["er-flywheel"]             = THROUGH_3X3,
  ["er-generator"]            = THROUGH_3X3,
  ["er-mechanical-assembler"] = THROUGH_3X3,
  ["er-mechanical-drill"]     = THROUGH_3X3,
  ["er-rolling-mill"]         = THROUGH_3X3,
  ["er-blower"]               = {
    { dx = -0.5, dy = -0.5, dir = WEST  }, { dx = -0.5, dy =  0.5, dir = WEST  },
    { dx =  0.5, dy = -0.5, dir = EAST  }, { dx =  0.5, dy =  0.5, dir = EAST  },
    { dx = -0.5, dy =  0.5, dir = SOUTH }, { dx =  0.5, dy =  0.5, dir = SOUTH }
  },
  ["er-shaft"]                = { { dx = 0, dy = 0, dir = NORTH }, { dx = 0, dy = 0, dir = SOUTH } },
  ["er-shaft-corner"]         = { { dx = 0, dy = 0, dir = NORTH }, { dx = 0, dy = 0, dir = EAST  } },
  ["er-shaft-junction"]       = ALL_4WAY_1X1,
  ["er-clutch"]               = ALL_4WAY_1X1,
  ["er-power-splitter"]       = ALL_4WAY_1X1
}

function M.bind(runtime_bus)
  bus = runtime_bus
end

local function is_tracked_by_mechanical(unit)
  if not (bus and bus.storage) then return false end
  local mech = bus.storage.get().mechanical
  if not (mech and mech.nodes) then return false end
  if unit then
    return mech.nodes[unit] ~= nil
  end
  return false
end

local function get_bridge_state()
  local er = bus.storage.get()
  if type(er.research_bridge) ~= "table" then
    er.research_bridge = { units = {}, rpm_by_unit = {}, last_tick = nil }
  end
  return er.research_bridge
end

local function entity_we_ports(entity)
  local grid = bus.grid
  local dir = grid.snap_cardinal(entity.direction or NORTH)
  local pos = entity.position
  local out = {}
  for i = 1, #THROUGH_3X3 do
    local p = THROUGH_3X3[i]
    local rx, ry = grid.rotate_offset(p.dx, p.dy, dir)
    out[i] = {
      tx = math.floor(pos.x + rx),
      ty = math.floor(pos.y + ry),
      dir = (p.dir + dir) % 16
    }
  end
  return out
end

local function legacy_node_has_port(entity, node, tx, ty, want_dir)
  local pdefs = LEGACY_MECH_PORTS[entity.name]
  if not pdefs then return false end
  if entity.name == "er-clutch" then
    if node and (node.manual_engaged == false or node.interlock_open) then return false end
    if entity.disabled_by_control_behavior then return false end
    local cb = entity.get_control_behavior()
    if cb and cb.circuit_enable_disable and cb.circuit_condition and not cb.circuit_condition.fulfilled then
      return false
    end
  end
  local grid = bus.grid
  local dir = grid.snap_cardinal(entity.direction or NORTH)
  local pos = entity.position
  for i = 1, #pdefs do
    local p = pdefs[i]
    local rx, ry = grid.rotate_offset(p.dx, p.dy, dir)
    if math.floor(pos.x + rx) == tx and math.floor(pos.y + ry) == ty and ((p.dir + dir) % 16) == want_dir then
      return true
    end
  end
  return false
end

local function is_machine_ready(entity, kind)
  if not (entity and entity.valid) then return false, "Invalid" end
  if entity.disabled_by_control_behavior then return false, "Circuit" end
  local st = entity.status
  if st == S.frozen or st == S.marked_for_deconstruction then return false, "Paused" end

  if kind == "lab" then
    local tech = entity.force.current_research
    if not tech then return false, "No active research" end
    if st == S.missing_science_packs then return false, "Missing cards" end
    -- Check actual lab input inventory when paused by script so cold-start works immediately!
    local inv = entity.get_inventory(defines.inventory.lab_input)
    if inv then
      for _, ing in ipairs(tech.research_unit_ingredients or {}) do
        if inv.get_item_count(ing.name) <= 0 then
          return false, "Missing cards"
        end
      end
    end
    return true, "Researching"
  end

  -- Crafter (`er-crusher-screener`, `er-precision-lathe`)
  if bus.modules.mechanical and bus.modules.mechanical.get_crafter_status then
    local cst = bus.modules.mechanical.get_crafter_status(entity)
    if cst == S.no_recipe or cst == S.recipe_not_researched or cst == S.full_output
      or cst == S.item_ingredient_shortage or cst == S.fluid_ingredient_shortage or cst == S.no_ingredients then
      return false, "Waiting"
    end
    return true, "Working"
  end
  if not entity.get_recipe() then return false, "No recipe" end
  return true, "Working"
end

local function apply_machine_rpm(entity, kind, rpm)
  local ready = is_machine_ready(entity, kind)
  if rpm > 0.05 and ready then
    entity.disabled_by_script = false
    entity.local_effect = { speed = (rpm / 60.0) - 1.0 }
    entity.custom_status = nil
  elseif rpm <= 0.05 then
    entity.disabled_by_script = true
    entity.local_effect = nil
    entity.custom_status = {
      diode = defines.entity_status_diode.red,
      label = { "er-status.no-rpm" }
    }
  else
    -- Connected to live shaft (`rpm > 0`) while idle/waiting for cards or ingredients:
    -- keep `local_effect = nil` and let native Factorio status ("Missing science packs", etc.) show cleanly!
    entity.disabled_by_script = false
    entity.local_effect = nil
    entity.custom_status = nil
  end
end

local function step_pre_pr1a_bridge(tick, dt_ticks)
  local br = get_bridge_state()
  if next(br.units) == nil then return end

  local er = bus.storage.get()
  local mech = er.mechanical
  local grid = bus.grid
  local dt_sec = math.max(1, dt_ticks or 15) / 60.0

  -- Index our tracked bridge machines' W/E ports by (surface, tile_key, dir)
  local our_ports = {}
  local port_lookup = {}
  local valid_units = {}
  for unit, kind in pairs(br.units) do
    if not is_tracked_by_mechanical(unit) then
      local rec = er.entities[unit]
      local ent = rec and rec.entity
      if ent and ent.valid then
        valid_units[#valid_units + 1] = unit
        local sidx = ent.surface_index
        port_lookup[sidx] = port_lookup[sidx] or {}
        local wps = entity_we_ports(ent)
        our_ports[unit] = wps
        for i = 1, #wps do
          local wp = wps[i]
          local tk = grid.tile_key(wp.tx, wp.ty)
          port_lookup[sidx][tk] = port_lookup[sidx][tk] or {}
          port_lookup[sidx][tk][wp.dir] = unit
        end
      else
        br.units[unit] = nil
        br.rpm_by_unit[unit] = nil
      end
    end
  end
  if #valid_units == 0 then return end

  -- Group connected rows of bridge machines and collect touching legacy `mech.networks` IDs
  local visited = {}
  for _, start_u in ipairs(valid_units) do
    if not visited[start_u] then
      local group = {}
      local touched_nets = {}
      local q = { start_u }
      visited[start_u] = true
      local qh = 1
      while qh <= #q do
        local u = q[qh]
        qh = qh + 1
        group[#group + 1] = u
        local ent = er.entities[u].entity
        local sidx = ent.surface_index
        local force_idx = ent.force_index
        for _, wp in ipairs(our_ports[u]) do
          local ntx, nty = grid.step_tile(wp.tx, wp.ty, wp.dir, 1)
          local opp = grid.opposite(wp.dir)
          local ntk = grid.tile_key(ntx, nty)
          -- Check neighbor bridge machine
          local sibling = port_lookup[sidx] and port_lookup[sidx][ntk] and port_lookup[sidx][ntk][opp]
          if sibling and not visited[sibling] and er.entities[sibling].entity.force_index == force_idx then
            visited[sibling] = true
            q[#q + 1] = sibling
          end
          -- Check neighbor v0.1.0 mechanical network node
          local tile_units = grid.get_units_at_tile(sidx, ntx, nty)
          if tile_units and mech and mech.nodes then
            for cand_u in pairs(tile_units) do
              local mnode = mech.nodes[cand_u]
              local ment = mnode and mnode.entity
              if ment and ment.valid and ment.force_index == force_idx
                and legacy_node_has_port(ment, mnode, ntx, nty, opp) then
                local nid = mech.node_to_net and mech.node_to_net[cand_u]
                if nid and mech.networks and mech.networks[nid] then
                  touched_nets[nid] = mech.networks[nid]
                end
              end
            end
          end
        end
      end

      local ready_in_group = 0
      for _, u in ipairs(group) do
        if is_machine_ready(er.entities[u].entity, br.units[u]) then
          ready_in_group = ready_in_group + 1
        end
      end

      local total_rpm = 0
      local other_ready = 0
      for _, net in pairs(touched_nets) do
        other_ready = other_ready + (net.ready_count or 0)
        local avail = net.available_rpm or 0
        if avail <= 0 and ready_in_group > 0 and (net.ready_count or 0) == 0 then
          -- Wake standby electric motors or steam engines on this shaft when driving our bridge machines!
          for _, su in ipairs(net.sources or {}) do
            local snode = mech.nodes[su]
            local sent = snode and snode.entity
            if sent and sent.valid then
              if sent.name == "er-electric-motor" and not sent.disabled_by_control_behavior then
                local max_w = 1.8e6 / (energy.MOTOR_EFFICIENCY or 0.85)
                local used_j = math.min(sent.energy or 0, max_w * dt_sec)
                if used_j > 0 then
                  sent.energy = math.max(0, (sent.energy or 0) - used_j)
                  avail = avail + math.min(360.0, energy.motor_electric_w_to_rpm(used_j / dt_sec))
                end
              elseif sent.name == "er-steam-engine" and (sent.fluids_count or 0) >= 1 then
                local fl = sent.get_fluid(1)
                if fl and fl.name == "steam" and fl.amount > 0.01 then
                  local take = math.min(fl.amount, 60.0 * dt_sec)
                  local rem = sent.remove_fluid(1, take)
                  local got = (type(rem) == "table" and rem.amount) or (type(rem) == "number" and rem) or 0
                  local dt_c = math.max(0, (fl.temperature or 165) - 15)
                  local mw = (got / dt_sec) * dt_c * 200.0 * (energy.STEAM_ENGINE_EFFICIENCY or 0.85)
                  avail = avail + (mw / (energy.WATTS_PER_RPM or 5000.0))
                end
              end
            end
          end
        end
        total_rpm = total_rpm + avail
      end

      local denom = math.max(1, other_ready + ready_in_group)
      local alloc_rpm = (total_rpm > 0) and (total_rpm / denom) or 0
      local cap = energy.get_rpm_cap and energy.get_rpm_cap() or 0
      if cap and cap > 0 and alloc_rpm > cap then alloc_rpm = cap end

      for _, u in ipairs(group) do
        local ent = er.entities[u].entity
        br.rpm_by_unit[u] = alloc_rpm
        apply_machine_rpm(ent, br.units[u], alloc_rpm)
      end
    end
  end
end

local function register_if_tracked(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local kind = TRACKED_MACHINES[entity.name]
  if not kind then return end
  local br = get_bridge_state()
  br.units[entity.unit_number] = kind
  if not is_tracked_by_mechanical(entity.unit_number) then
    apply_machine_rpm(entity, kind, 0)
  end
end

function M.on_init()
  get_bridge_state()
end

function M.on_configuration_changed()
  local br = get_bridge_state()
  local er = bus.storage.get()
  for u, rec in pairs(er.entities or {}) do
    if rec.entity and rec.entity.valid and TRACKED_MACHINES[rec.entity.name] then
      br.units[u] = TRACKED_MACHINES[rec.entity.name]
    end
  end
end

function M.on_built(entity)
  register_if_tracked(entity)
end

function M.on_removed(_entity, unit)
  local br = get_bridge_state()
  br.units[unit] = nil
  br.rpm_by_unit[unit] = nil
end

function M.on_tick(tick)
  local interval = settings.global["er-mechanical-update-interval"].value
  -- Run 1 tick after mechanical_step (`tick % interval == 0`) AND on tick 1
  if tick == 1 or (tick % interval) == 1 then
    step_pre_pr1a_bridge(tick, interval)
  end
end

function M.get_machine_rpm(unit)
  if is_tracked_by_mechanical(unit) and bus.modules.mechanical and bus.modules.mechanical.get_machine_rpm then
    return bus.modules.mechanical.get_machine_rpm(unit)
  end
  return get_bridge_state().rpm_by_unit[unit] or 0
end

local function rate(stats, name, category)
  local n = 0
  for quality in pairs(prototypes.quality) do
    n = n + stats.get_flow_count{
      name = { name = name, quality = quality }, category = category,
      precision_index = defines.flow_precision_index.one_minute
    }
  end
  return n
end

function M.get_inspector_data(unit, localised)
  local rec = bus.storage.get().entities[unit]
  if not (rec and rec.entity.valid) then return end
  local ent = rec.entity

  -- Provide fallback inspector data for er-crusher-screener / er-precision-lathe before PR-1a merges
  if (ent.name == "er-crusher-screener" or ent.name == "er-precision-lathe") and not is_tracked_by_mechanical(unit) then
    local rpm = M.get_machine_rpm(unit)
    local T = text.translator(localised, "er-card")
    return {
      title = ent.localised_name,
      domain = "mechanical",
      status_level = rpm > 0.05 and "ok" or "error",
      status_text = rpm > 0.05 and string.format("%.1f RPM (%.2fx)", rpm, rpm / 60.0)
        or (localised and { "er-status.no-rpm" } or "No Mechanical RPM (0 RPM)"),
      metrics = {
        { label = T("shaft-rpm", "Shaft drive"), value = string.format("%.1f RPM (%.2fx)", rpm, rpm / 60.0) }
      }
    }
  end

  if ent.type ~= "lab" then return end
  local lab = ent
  local T = text.translator(localised, "er-card")
  local force, tech = lab.force, lab.force.current_research
  local stats = force.get_item_production_statistics(lab.surface)
  local demand = {}
  for _, ing in pairs(tech and tech.research_unit_ingredients or {}) do demand[ing.name] = true end

  local metrics = {}
  local is_shaft_lab = (lab.name == "er-research-center")
  local rpm = is_shaft_lab and M.get_machine_rpm(unit) or 60.0
  metrics[#metrics + 1] = { label = T("heading", "Surface · last minute"), value = T("columns", "Made / used") }

  local missing
  for _, name in ipairs(lab.prototype.lab_inputs) do
    if prototypes.item[name] and not prototypes.item[name].hidden then
      local produced, consumed = rate(stats, name, "input"), rate(stats, name, "output")
      if demand[name] or produced + consumed > 0 or lab.get_item_count(name) > 0 then
        local label = localised and { "", "[img=item/" .. name .. "] ", prototypes.item[name].localised_name } or name
        metrics[#metrics + 1] = { label = label, value = string.format("%.1f / %.1f", produced, consumed) }
        if not missing and demand[name] and consumed > produced + 0.05 then missing = label end
      end
    end
  end
  if is_shaft_lab then
    metrics[#metrics + 1] = {
      label = T("shaft-rpm", "Shaft drive"),
      value = string.format("%.1f RPM (%.2fx)", rpm, rpm / 60.0)
    }
  end

  local tip
  local status_level = "ok"
  if is_shaft_lab and rpm <= 0.05 then
    status_level = "error"
    tip = T("no-shaft-power", "Connect West or East shaft flange to a wind, water, steam, or electric motor drive.")
  elseif missing then
    status_level = "warn"
    tip = T("short", "Consumption of %s exceeds local output. Check stocks and imports.", missing)
  elseif not tech then
    status_level = "warn"
    tip = T("ready", "Select a technology and supply matching discipline cards.")
  end

  local status
  if is_shaft_lab and rpm <= 0.05 then
    status = localised and { "er-status.no-rpm" } or "No Mechanical RPM (0 RPM)"
  elseif tech then
    status = T("studying", "%s  %s%%", localised and tech.localised_name or tech.name,
      string.format("%.1f", force.research_progress * 100))
  else
    status = T("idle", "Select a technology")
  end

  return {
    title = lab.localised_name,
    domain = "research",
    metrics = metrics,
    status_level = status_level,
    status_text = status,
    bottlenecks = tip and { tip } or nil
  }
end

return M
