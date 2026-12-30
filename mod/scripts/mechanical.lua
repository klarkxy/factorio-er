-- Engineering Revolution: Mechanical Shaft Network Simulation
-- Heart of the mod: dirty-flag BFS shaft networks, pure RPM sharing, cold-start readiness,
-- waterwheels, steam engines, electric motors, flywheels, clutches, power splitters, generators, blowers.

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")

local M = {}

local bus = nil

local NORTH = defines.direction.north
local EAST  = defines.direction.east
local SOUTH = defines.direction.south
local WEST  = defines.direction.west

local WATERWHEEL_RPM = 120.0
local STEAM_MAX_PER_SEC = 60.0
local STEAM_SPECIFIC_HEAT = 200.0 -- J / (unit * C), vanilla Factorio steam
local STEAM_BASE_TEMP = 15.0

local FLYWHEEL_CAPACITY = 3600.0          -- RPM * seconds (18 MJ mech)
local FLYWHEEL_MAX_CHARGE_RPM = 180.0
local FLYWHEEL_MAX_DISCHARGE_RPM = 180.0

local SPLITTER_MODES = { "50/50", "25/75", "75/25", "priority_north" }
local SPLITTER_RATIOS = {
  ["50/50"] = 0.50,
  ["25/75"] = 0.25,
  ["75/25"] = 0.75
}

-- Canonical North-facing local ports (rotated by grid.rotate_offset)
local THROUGH_3X3_PORTS = {
  { dx = -1, dy = 0, dir = WEST },
  { dx =  1, dy = 0, dir = EAST }
}

local ALL_4WAY_1X1_PORTS = {
  { dx = 0, dy = 0, dir = NORTH },
  { dx = 0, dy = 0, dir = EAST  },
  { dx = 0, dy = 0, dir = SOUTH },
  { dx = 0, dy = 0, dir = WEST  }
}

local ENTITY_SPECS = {
  ["er-waterwheel"] = {
    role = "source", kind = "waterwheel",
    ports = {
      { dx = -1, dy = 0, dir = WEST  },
      { dx =  1, dy = 0, dir = EAST  },
      { dx =  0, dy = 1, dir = SOUTH }
    }
  },
  ["er-steam-engine"] = {
    role = "source", kind = "steam",
    ports = THROUGH_3X3_PORTS
  },
  ["er-electric-motor"] = {
    role = "source", kind = "motor",
    ports = THROUGH_3X3_PORTS
  },
  ["er-flywheel"] = {
    role = "flywheel", kind = "flywheel",
    ports = THROUGH_3X3_PORTS
  },
  ["er-generator"] = {
    role = "generator", kind = "generator",
    ports = THROUGH_3X3_PORTS
  },
  ["er-mechanical-assembler"] = {
    role = "consumer", kind = "crafter",
    ports = THROUGH_3X3_PORTS
  },
  ["er-mechanical-drill"] = {
    role = "consumer", kind = "drill",
    ports = THROUGH_3X3_PORTS
  },
  ["er-rolling-mill"] = {
    role = "consumer", kind = "crafter",
    ports = THROUGH_3X3_PORTS
  },
  ["er-blower"] = {
    role = "consumer", kind = "blower",
    ports = {
      { dx = -0.5, dy = -0.5, dir = WEST  },
      { dx = -0.5, dy =  0.5, dir = WEST  },
      { dx =  0.5, dy = -0.5, dir = EAST  },
      { dx =  0.5, dy =  0.5, dir = EAST  },
      { dx = -0.5, dy =  0.5, dir = SOUTH },
      { dx =  0.5, dy =  0.5, dir = SOUTH }
    }
  },
  ["er-shaft"] = {
    role = "conductor", kind = "shaft",
    ports = {
      { dx = 0, dy = 0, dir = NORTH },
      { dx = 0, dy = 0, dir = SOUTH }
    }
  },
  ["er-shaft-corner"] = {
    role = "conductor", kind = "corner",
    ports = {
      { dx = 0, dy = 0, dir = NORTH },
      { dx = 0, dy = 0, dir = EAST  }
    }
  },
  ["er-shaft-junction"] = {
    role = "conductor", kind = "junction",
    ports = ALL_4WAY_1X1_PORTS
  },
  ["er-clutch"] = {
    role = "clutch", kind = "clutch",
    ports = ALL_4WAY_1X1_PORTS
  },
  ["er-power-splitter"] = {
    role = "splitter", kind = "splitter",
    ports = ALL_4WAY_1X1_PORTS
  }
}

-- ============================================================================
-- Helpers
-- ============================================================================

local function get_mech()
  return bus.storage.get().mechanical
end

local function is_clutch_circuit_blocked(entity)
  if not (entity and entity.valid) then return false end
  if entity.disabled_by_control_behavior then return true end
  if entity.status == defines.entity_status.disabled_by_control_behavior then return true end
  local cb = entity.get_control_behavior()
  if cb then
    if cb.circuit_enable_disable and cb.circuit_condition and not cb.circuit_condition.fulfilled then
      return true
    end
    if cb.connect_to_logistic_network and cb.logistic_condition and not cb.logistic_condition.fulfilled then
      return true
    end
  end
  return false
end

local function is_clutch_engaged(entity, node)
  if not (entity and entity.valid) then return false end
  if node.manual_engaged == false then return false end
  if node.interlock_open then return false end
  if is_clutch_circuit_blocked(entity) then return false end
  return true
end

-- Render only on state changes. Entity targets follow movement and disappear on mining.
local function show_clutch_state(node, engaged)
  local marker = node.indicator
  if marker and marker.valid then
    if node.last_engaged == engaged then return end
    marker.destroy()
  end
  node.indicator = rendering.draw_circle{
    surface = node.entity.surface,
    target = { entity = node.entity, offset = { 0, 0.21 } },
    color = engaged and { r = 0.2, g = 1, b = 0.45 } or { r = 1, g = 0.23, b = 0.10 },
    filled = engaged, radius = 0.115, width = 2, draw_on_ground = false
  }
end

local function get_world_ports(entity, spec, node)
  local grid = bus.grid
  if spec.role == "clutch" and not is_clutch_engaged(entity, node) then
    return {}
  end
  local dir = grid.snap_cardinal(entity.direction)
  local pos = entity.position
  local out = {}
  for i = 1, #spec.ports do
    local p = spec.ports[i]
    local rx, ry = grid.rotate_offset(p.dx, p.dy, dir)
    local wdir = (p.dir + dir) % 16
    local tx = math.floor(pos.x + rx)
    local ty = math.floor(pos.y + ry)
    local is_protected = (spec.role == "splitter") and (wdir == dir)
    out[#out + 1] = {
      tx = tx,
      ty = ty,
      dir = wdir,
      protected = is_protected
    }
  end
  return out
end

local S = defines.entity_status

-- Native status can be masked by script shutdown, low heat or loss of electricity.
-- Keep the running path cheap. Only inspect inventories on a cold start or a stall.
function M.get_crafter_status(entity)
  local st = entity.status
  if entity.disabled_by_control_behavior then return S.disabled_by_control_behavior end
  if st == S.frozen or st == S.marked_for_deconstruction or st == S.recipe_not_researched then
    return st
  end
  local recipe, quality = entity.get_recipe()
  if not recipe then return S.no_recipe end
  if st == S.working or st == S.low_power or (st == S.full_output and entity.fluids_count == 0)
    or st == S.item_ingredient_shortage or st == S.fluid_ingredient_shortage then
    return st
  end

  -- A blocked output takes precedence even if the next batch also lacks inputs.
  local output = entity.get_output_inventory()
  for _, product in ipairs(recipe.products) do
    local amount = product.amount or product.amount_min or 1
    if product.type == "item" and output and not output.is_empty() then
      local item = { name = product.name, quality = quality }
      if output.get_insertable_count(item) < math.max(1, math.floor(amount)) then
        return S.full_output
      end
    elseif product.type == "fluid" then
      for i = 1, entity.fluids_count do
        local f = entity.get_fluid(i)
        if f and f.name == product.name then
          local box = entity.get_fluid_box_prototype(i)
          if box and box.production_type ~= "input" and entity.get_fluid_capacity(i) - f.amount < amount then
            return S.full_output, "fluid"
          end
        end
      end
    end
  end

  if st == S.full_output then return st end

  -- Paused crafts have already consumed their inputs.
  if not entity.is_crafting() then
    local input = entity.get_inventory(defines.inventory.crafter_input)
    for _, ingredient in ipairs(recipe.ingredients) do
      if ingredient.type == "item" then
        local item = { name = ingredient.name, quality = quality }
        if not input or input.get_item_count(item) < ingredient.amount then
          return S.item_ingredient_shortage
        end
      elseif ingredient.type == "fluid" then
        -- An output containing the same fluid must not count as feed.
        local amount = 0
        for i = 1, entity.fluids_count do
          local f = entity.get_fluid(i)
          if f and f.name == ingredient.name then
            local box = entity.get_fluid_box_prototype(i)
            if box and box.production_type ~= "output" then amount = amount + f.amount end
          end
        end
        if amount < ingredient.amount then return S.fluid_ingredient_shortage end
      end
    end
  end
  return st
end

local WAIT_LABELS = {
  ["No recipe set"] = { "er-drive.no-recipe" },
  ["Recipe locked"] = { "er-drive.locked" },
  ["Output full"] = { "er-drive.output-full" },
  ["Fluid output full"] = { "er-drive.fluid-full" },
  ["Missing ingredients"] = { "er-drive.missing-items" },
  ["Missing fluid"] = { "er-drive.missing-fluid" },
  ["Output blocked"] = { "er-drive.blocked" },
  ["No minable resources"] = { "er-drive.no-ore" },
  ["Mining fluid required"] = { "er-drive.drill-fluid" },
  ["Disabled by circuit network"] = { "er-drive.circuit" },
  ["Frozen"] = { "er-drive.frozen" },
  ["Marked for deconstruction"] = { "er-drive.deconstruction" }
}

local function show_stall(entity, reason)
  local wait = WAIT_LABELS[reason]
  entity.custom_status = {
    diode = wait and defines.entity_status_diode.yellow or defines.entity_status_diode.red,
    label = wait or { "er-status.no-rpm" }
  }
end

-- Cold-start & active-only readiness check (docs/ARCHITECTURE.md §1.2)
local function check_consumer_ready(entity, kind)
  if not (entity and entity.valid) then return false, "Invalid" end
  local st, output_type
  if kind == "crafter" then
    st, output_type = M.get_crafter_status(entity)
  else
    st = entity.disabled_by_control_behavior and S.disabled_by_control_behavior or entity.status
  end
  if st == S.disabled_by_control_behavior then return false, "Disabled by circuit network" end
  if st == S.frozen then return false, "Frozen" end
  if st == S.marked_for_deconstruction then return false, "Marked for deconstruction" end
  if kind == "blower" then return true, "Active" end

  if kind == "crafter" then
    if st == S.no_recipe then return false, "No recipe set" end
    if st == S.recipe_not_researched then return false, "Recipe locked" end
    if st == S.full_output then
      return false, output_type == "fluid" and "Fluid output full" or "Output full"
    end
    if st == S.item_ingredient_shortage or st == S.no_ingredients then return false, "Missing ingredients" end
    if st == S.fluid_ingredient_shortage then return false, "Missing fluid" end
    if st == S.working or st == S.low_power then return true, "Working" end
    return true, entity.is_crafting() and "Resuming" or "Ready"
  end

  if kind == "drill" then
    if st == S.missing_required_fluid then return false, "Mining fluid required" end
    if st == S.waiting_for_space_in_destination or st == S.full_output then return false, "Output blocked" end
    local target = entity.mining_target
    if not (target and target.valid) then
      -- Freshly placed or script-disabled drills may have mining_target == nil until enabled;
      -- inspect actual resource tiles matching this drill's resource_categories!
      local pos = entity.position
      local proto = entity.prototype
      local r = (proto and proto.mining_drill_radius) or 2.49
      local allowed_cats = proto and proto.resource_categories or { ["basic-solid"] = true }
      local res = entity.surface.find_entities_filtered({
        type = "resource",
        area = { { pos.x - r, pos.y - r }, { pos.x + r, pos.y + r } }
      })
      for i = 1, #res do
        local candidate = res[i]
        local cproto = candidate and candidate.valid and candidate.prototype
        local rcat = cproto and cproto.resource_category
        if rcat and allowed_cats[rcat] then
          target = candidate
          break
        end
      end
    end
    if not (target and target.valid) then
      return false, "No minable resources"
    end
    if not entity.disabled_by_script then
      if st == S.working or st == S.low_power then return true, "Working" end
      if st == S.no_minable_resources then return false, "No minable resources" end
    end
    local drop = entity.drop_target
    if drop and drop.valid then
      local chest_inv = drop.get_inventory(defines.inventory.chest)
      if chest_inv then
        local mprops = target.prototype and target.prototype.mineable_properties
        local prods = mprops and mprops.products
        if prods and prods[1] and prods[1].type == "item" then
          if not chest_inv.can_insert({ name = prods[1].name, count = 1 }) then
            return false, "Output blocked"
          end
        end
      end
    end
    return true, "Ready"
  end

  return false, "Unknown"
end

-- ============================================================================
-- Dirty-Flag BFS Network Rebuild (O(N), respects clutches & power splitters)
-- ============================================================================

local function rebuild_networks()
  local mech = get_mech()
  local grid = bus.grid
  local nodes = mech.nodes

  -- Prune invalid entities & index ports per (surface, tile, dir)
  local port_map = {}   -- port_map[surface_index][tile_key][dir] = unit_number
  local node_ports = {} -- node_ports[unit] = list of world ports
  local valid_units = {}

  for unit, node in pairs(nodes) do
    local ent = node.entity
    if ent and ent.valid then
      local spec = ENTITY_SPECS[node.name]
      if spec then
        valid_units[#valid_units + 1] = unit
        local sidx = ent.surface_index
        local smap = port_map[sidx]
        if not smap then
          smap = {}
          port_map[sidx] = smap
        end
        local wports = get_world_ports(ent, spec, node)
        node_ports[unit] = wports
        for i = 1, #wports do
          local wp = wports[i]
          local tk = grid.tile_key(wp.tx, wp.ty)
          local tcell = smap[tk]
          if not tcell then
            tcell = {}
            smap[tk] = tcell
          end
          tcell[wp.dir] = unit
        end
      else
        nodes[unit] = nil
      end
    else
      nodes[unit] = nil
      mech.machine_state[unit] = nil
    end
  end

  table.sort(valid_units)

  -- Build adjacency list (normal edges) + record splitter protected edges separately
  local adj = {}
  local splitter_links = {} -- list of { splitter_unit, protected_neighbor_unit }

  for _, unit in ipairs(valid_units) do
    local node = nodes[unit]
    local ent = node.entity
    local sidx = ent.surface_index
    local smap = port_map[sidx]
    local wports = node_ports[unit]
    local neighbors = adj[unit]
    if not neighbors then
      neighbors = {}
      adj[unit] = neighbors
    end

    for i = 1, #wports do
      local wp = wports[i]
      local ntx, nty = grid.step_tile(wp.tx, wp.ty, wp.dir, 1)
      local ntk = grid.tile_key(ntx, nty)
      local ncell = smap and smap[ntk]
      if ncell then
        local opp = grid.opposite(wp.dir)
        local other = ncell[opp]
        if other and other ~= unit and nodes[other].entity.force_index == ent.force_index then
          -- Check if either side marks this edge as a splitter protected boundary
          local other_protected = false
          local other_ports = node_ports[other]
          if other_ports then
            for j = 1, #other_ports do
              local op = other_ports[j]
              if op.tx == ntx and op.ty == nty and op.dir == opp and op.protected then
                other_protected = true
                break
              end
            end
          end

          if wp.protected then
            splitter_links[#splitter_links + 1] = {
              splitter = unit,
              protected_target = other
            }
          elseif not other_protected then
            neighbors[#neighbors + 1] = other
          end
        end
      end
    end
  end

  -- BFS connected components (normal edges only; splitter protected edges link networks!)
  local networks = {}
  local node_to_net = {}
  local next_id = 1

  for _, start_unit in ipairs(valid_units) do
    if not node_to_net[start_unit] then
      local net_id = next_id
      next_id = next_id + 1

      local net = {
        id = net_id,
        surface_index = nodes[start_unit].entity.surface_index,
        nodes = {},
        sources = {},
        flywheels = {},
        generators = {},
        consumers = {},
        splitters_out = {}, -- { splitter_unit, target_net_id }
        -- Live metrics populated every update()
        raw_supply_rpm = 0,
        transfer_in_rpm = 0,
        transfer_out_rpm = 0,
        flywheel_delta_rpm = 0,
        available_rpm = 0,
        allocated_per_machine = 0,
        active_count = 0,
        ready_count = 0,
        consumer_count = 0,
        generator_count = 0,
        flywheel_count = 0,
        total_gen_demand = 0,
        total_gen_allocated = 0,
        flywheel_needs_charge = false,
        has_downstream_demand = false,
        potential_steam_rpm = 0
      }

      local queue = { start_unit }
      local qhead = 1
      node_to_net[start_unit] = net_id

      while qhead <= #queue do
        local u = queue[qhead]
        qhead = qhead + 1
        local n = nodes[u]
        local spec = ENTITY_SPECS[n.name]

        net.nodes[#net.nodes + 1] = u
        if spec.role == "source" then
          net.sources[#net.sources + 1] = u
        elseif spec.role == "flywheel" then
          net.flywheels[#net.flywheels + 1] = u
        elseif spec.role == "generator" then
          net.generators[#net.generators + 1] = u
        elseif spec.role == "consumer" then
          net.consumers[#net.consumers + 1] = u
        end

        local nbrs = adj[u]
        if nbrs then
          for i = 1, #nbrs do
            local nb = nbrs[i]
            if not node_to_net[nb] then
              node_to_net[nb] = net_id
              queue[#queue + 1] = nb
            end
          end
        end
      end

      table.sort(net.nodes)
      table.sort(net.sources)
      table.sort(net.flywheels)
      table.sort(net.generators)
      table.sort(net.consumers)
      net.consumer_count = #net.consumers
      net.generator_count = #net.generators
      net.flywheel_count = #net.flywheels

      networks[net_id] = net
    end
  end

  -- Attach power-splitter inter-network links (skip self-loops cleanly)
  for i = 1, #splitter_links do
    local link = splitter_links[i]
    local bus_net_id = node_to_net[link.splitter]
    local prot_net_id = node_to_net[link.protected_target]
    if bus_net_id and prot_net_id and bus_net_id ~= prot_net_id then
      local bnet = networks[bus_net_id]
      if bnet then
        bnet.splitters_out[#bnet.splitters_out + 1] = {
          splitter_unit = link.splitter,
          target_net_id = prot_net_id
        }
      end
    end
  end

  mech.networks = networks
  mech.node_to_net = node_to_net
  mech.next_net_id = next_id
  mech.dirty = false
end

-- ============================================================================
-- Steam Engine RPM Helper
-- ============================================================================

local function eval_steam_engine(entity, node, dt_sec, has_demand)
  if not (entity and entity.valid) or (entity.fluids_count or 0) < 1 then return 0, 0 end
  local fluid = entity.get_fluid(1)
  if not (fluid and fluid.name == "steam" and fluid.amount > 0.001) then
    node.last_rpm_out = 0
    node.last_steam_rate = 0
    node.potential_rpm = 0
    return 0, 0
  end

  local temp = math.max(STEAM_BASE_TEMP, math.min(500.0, fluid.temperature or 165.0))
  local delta_t = temp - STEAM_BASE_TEMP
  if delta_t <= 1.0 then
    node.last_rpm_out = 0
    node.last_steam_rate = 0
    node.potential_rpm = 0
    return 0, 0
  end

  if dt_sec <= 0 then
    -- Same-tick topology/UI refresh: avoid 0/0 NaN and preserve instantaneous rate without double-consuming steam
    local pot = node.potential_rpm or 0
    if pot <= 0 or pot ~= pot then
      local est_w = math.min(fluid.amount, STEAM_MAX_PER_SEC) * delta_t * STEAM_SPECIFIC_HEAT * energy.STEAM_ENGINE_EFFICIENCY
      pot = est_w / energy.WATTS_PER_RPM
      node.potential_rpm = pot
    end
    if not has_demand then
      return 0, pot
    end
    return math.min(node.last_rpm_out or 0, pot), pot
  end

  local max_consume = STEAM_MAX_PER_SEC * dt_sec
  local avail_consume = math.min(fluid.amount, max_consume)
  local potential_w = (avail_consume / dt_sec) * delta_t * STEAM_SPECIFIC_HEAT * energy.STEAM_ENGINE_EFFICIENCY
  local potential_rpm = potential_w / energy.WATTS_PER_RPM
  node.potential_rpm = potential_rpm

  if not has_demand then
    node.last_rpm_out = 0
    node.last_steam_rate = 0
    return 0, potential_rpm
  end

  local removed_fluid = entity.remove_fluid(1, avail_consume)
  local removed = (type(removed_fluid) == "table" and removed_fluid.amount) or (type(removed_fluid) == "number" and removed_fluid) or 0
  if removed <= 0 then
    node.last_rpm_out = 0
    node.last_steam_rate = 0
    return 0, potential_rpm
  end

  local steam_per_sec = removed / dt_sec
  local thermal_w = steam_per_sec * delta_t * STEAM_SPECIFIC_HEAT
  local mech_w = thermal_w * energy.STEAM_ENGINE_EFFICIENCY
  local rpm_out = mech_w / energy.WATTS_PER_RPM

  node.last_rpm_out = rpm_out
  node.last_steam_rate = steam_per_sec
  return rpm_out, potential_rpm
end

-- ============================================================================
-- Simulation Step
-- ============================================================================

function M.update(tick, dt_ticks)
  local mech = get_mech()
  local nodes = mech.nodes
  local elapsed_ticks
  if mech.last_sim_tick ~= nil then
    elapsed_ticks = math.max(0, tick - mech.last_sim_tick)
  else
    elapsed_ticks = math.max(0, dt_ticks or 15)
  end
  mech.last_sim_tick = tick
  local sim_dt_sec = elapsed_ticks / 60.0
  local steam_eval_dt = (sim_dt_sec > 0) and sim_dt_sec or (math.max(1, dt_ticks or 15) / 60.0)

  -- 1. Check clutch dynamic state changes (circuit network or manual toggle)
  for unit, node in pairs(nodes) do
    if node.entity.valid then
      local force_index = node.entity.force_index
      if node.force_index ~= force_index then
        node.force_index = force_index
        mech.dirty = true
      end
    end
    if node.name == "er-clutch" then
      local ent = node.entity
      if ent and ent.valid then
        local engaged = is_clutch_engaged(ent, node)
        show_clutch_state(node, engaged)
        if engaged ~= node.last_engaged then
          node.last_engaged = engaged
          mech.dirty = true
        end
        if not engaged then
          ent.custom_status = {
            diode = defines.entity_status_diode.red,
            label = { "er-status.clutch-disengaged" }
          }
        else
          ent.custom_status = {
            diode = defines.entity_status_diode.green,
            label = { "er-status.clutch-engaged" }
          }
        end
      else
        mech.dirty = true
      end
    end
  end

  if mech.dirty then
    rebuild_networks()
  end

  local networks = mech.networks
  local net_ids = {}
  for id in pairs(networks) do
    net_ids[#net_ids + 1] = id
  end
  table.sort(net_ids)

  -- Phase A: Readiness scan, generator demand sum, flywheel capacity check per network
  local ready_lists = {}
  for _, nid in ipairs(net_ids) do
    local net = networks[nid]
    local rlist = {}
    for i = 1, #net.consumers do
      local u = net.consumers[i]
      local node = nodes[u]
      local ent = node and node.entity
      local spec = node and ENTITY_SPECS[node.name]
      if ent and ent.valid and spec then
        local ready, reason = check_consumer_ready(ent, spec.kind)
        local mstate = mech.machine_state[u]
        if not mstate then
          mstate = {}
          mech.machine_state[u] = mstate
        end
        mstate.ready = ready
        mstate.reason = reason
        if ready then
          rlist[#rlist + 1] = u
        end
      end
    end
    ready_lists[nid] = rlist
    net.ready_count = #rlist

    local gen_demand = 0
    for i = 1, #net.generators do
      local u = net.generators[i]
      local node = nodes[u]
      if node and node.entity and node.entity.valid then
        gen_demand = gen_demand + math.max(0, node.gen_demand_rpm or 0)
      end
    end
    net.total_gen_demand = gen_demand

    local fw_needs_charge = false
    for i = 1, #net.flywheels do
      local u = net.flywheels[i]
      local node = nodes[u]
      if node and node.entity and node.entity.valid then
        -- The charge/discharge pass stops once demand is met. Clear all
        -- previous rates on real steps, including wheels it won't visit.
        if sim_dt_sec > 0 then node.last_delta_rpm = 0 end
        if (node.stored_rpm_s or 0) < FLYWHEEL_CAPACITY - 0.5 then
          fw_needs_charge = true
        end
      end
    end
    net.flywheel_needs_charge = fw_needs_charge

    net.transfer_in_rpm = 0
    net.transfer_out_rpm = 0
  end

  -- Propagate reachable downstream demand upstream across arbitrarily chained splitters (cycle-safe)
  local local_demand = {}
  local reachable_demand = {}
  for _, nid in ipairs(net_ids) do
    local net = networks[nid]
    local ld = (net.ready_count > 0) or (net.total_gen_demand > 0) or net.flywheel_needs_charge
    local_demand[nid] = ld
    reachable_demand[nid] = ld
    net.has_downstream_demand = false
  end

  local changed = true
  local iter = 0
  while changed and iter < #net_ids do
    changed = false
    iter = iter + 1
    for _, nid in ipairs(net_ids) do
      local net = networks[nid]
      if #net.splitters_out > 0 then
        for i = 1, #net.splitters_out do
          local tid = net.splitters_out[i].target_net_id
          if reachable_demand[tid] then
            if not net.has_downstream_demand then
              net.has_downstream_demand = true
              changed = true
            end
            if not reachable_demand[nid] then
              reachable_demand[nid] = true
              changed = true
            end
            break
          end
        end
      end
    end
  end

  local rpm_cap = energy.get_rpm_cap()
  local per_machine_base = (rpm_cap and rpm_cap > 0) and math.min(energy.BASE_RPM, rpm_cap) or energy.BASE_RPM

  -- Cycle-safe helper to compute priority RPM target across a downstream splitter subtree
  local function subtree_priority_target(start_nid, visited)
    if visited[start_nid] then return 0 end
    visited[start_nid] = true
    local n = networks[start_nid]
    if not n then return 0 end
    local target = n.ready_count * per_machine_base + n.total_gen_demand
    if target <= 0 and n.flywheel_needs_charge then
      target = FLYWHEEL_MAX_CHARGE_RPM
    end
    for i = 1, #n.splitters_out do
      local tid = n.splitters_out[i].target_net_id
      if reachable_demand[tid] then
        target = target + subtree_priority_target(tid, visited)
      end
    end
    return target
  end

  -- Phase B: Evaluate raw sources (waterwheel, electric motor, steam engine)
  for _, nid in ipairs(net_ids) do
    local net = networks[nid]
    local raw_rpm = 0
    local pot_steam = 0
    local any_demand = reachable_demand[nid] == true

    for i = 1, #net.sources do
      local u = net.sources[i]
      local node = nodes[u]
      local ent = node and node.entity
      local spec = node and ENTITY_SPECS[node.name]
      if ent and ent.valid and spec then
        if spec.kind == "waterwheel" then
          node.last_rpm_out = WATERWHEEL_RPM
          raw_rpm = raw_rpm + WATERWHEEL_RPM
        elseif spec.kind == "motor" then
          local mrpm = math.max(0, node.external_rpm or 0)
          node.last_rpm_out = mrpm
          raw_rpm = raw_rpm + mrpm
        elseif spec.kind == "steam" then
          local srpm, spot
          if sim_dt_sec > 0 then
            srpm, spot = eval_steam_engine(ent, node, steam_eval_dt, any_demand)
          else
            -- Same-tick refresh: keep instantaneous rate without double-burning steam
            srpm, spot = eval_steam_engine(ent, node, 0, any_demand)
          end
          raw_rpm = raw_rpm + srpm
          pot_steam = pot_steam + spot
        end
      end
    end

    net.raw_supply_rpm = raw_rpm
    net.potential_steam_rpm = pot_steam
  end

  -- Phase C: Power Splitter transfers in topological dependency order
  -- Single shared rem_supply[nid] conservation budget for BOTH forward & reverse transfers:
  -- sum(rem_supply) == sum(raw_supply_rpm) ALWAYS (strictly 100% RPM-conserving)!
  local rem_supply = {}
  local indeg = {}
  for _, nid in ipairs(net_ids) do
    rem_supply[nid] = networks[nid].raw_supply_rpm
    indeg[nid] = 0
  end
  for _, nid in ipairs(net_ids) do
    local links = networks[nid].splitters_out
    for i = 1, #links do
      local tid = links[i].target_net_id
      if indeg[tid] ~= nil then
        indeg[tid] = indeg[tid] + 1
      end
    end
  end

  local topo_order = {}
  local in_topo = {}
  local tq = {}
  for _, nid in ipairs(net_ids) do
    if indeg[nid] == 0 then
      tq[#tq + 1] = nid
    end
  end
  local tq_head = 1
  while tq_head <= #tq do
    local cur = tq[tq_head]
    tq_head = tq_head + 1
    topo_order[#topo_order + 1] = cur
    in_topo[cur] = true
    local links = networks[cur].splitters_out
    for i = 1, #links do
      local tid = links[i].target_net_id
      if indeg[tid] ~= nil then
        indeg[tid] = indeg[tid] - 1
        if indeg[tid] == 0 then
          tq[#tq + 1] = tid
        end
      end
    end
  end
  -- Append any remaining cycle nodes in deterministic sorted order
  for _, nid in ipairs(net_ids) do
    if not in_topo[nid] then
      topo_order[#topo_order + 1] = nid
    end
  end

  for _, nid in ipairs(topo_order) do
    local net = networks[nid]
    local links = net.splitters_out
    if #links > 0 then
      local bus_need_local = local_demand[nid] == true

      -- Count active outgoing branches so an idle intermediate bus splits cleanly across multiple child branches
      local active_out_count = 0
      for i = 1, #links do
        if reachable_demand[links[i].target_net_id] then
          active_out_count = active_out_count + 1
        end
      end

      local active_out_remaining = active_out_count
      for i = 1, #links do
        local link = links[i]
        local tid = link.target_net_id
        local snode = nodes[link.splitter_unit]
        local tnet = networks[tid]
        if snode and tnet then
          local prot_active = reachable_demand[tid] == true
          local mode = snode.splitter_mode or "50/50"
          local cur_bus_avail = rem_supply[nid] or 0
          local cur_prot_avail = rem_supply[tid] or 0
          local transfer = 0

          if cur_bus_avail > 0 and prot_active then
            local other_demand = bus_need_local or (active_out_remaining > 1)
            if mode == "priority_north" then
              if other_demand then
                local prot_target = subtree_priority_target(tid, { [nid] = true })
                transfer = math.min(cur_bus_avail, prot_target)
              else
                transfer = cur_bus_avail
              end
            else
              local ratio = SPLITTER_RATIOS[mode] or 0.50
              if other_demand then
                transfer = cur_bus_avail * ratio
              else
                transfer = cur_bus_avail
              end
            end

            transfer = math.min(transfer, cur_bus_avail)
            if transfer > 0 then
              rem_supply[nid] = cur_bus_avail - transfer
              rem_supply[tid] = cur_prot_avail + transfer
              net.transfer_out_rpm = net.transfer_out_rpm + transfer
              tnet.transfer_in_rpm = tnet.transfer_in_rpm + transfer
              snode.last_transfer_rpm = transfer
            else
              snode.last_transfer_rpm = 0
            end
            active_out_remaining = math.max(0, active_out_remaining - 1)
          elseif cur_bus_avail <= 0 and cur_prot_avail > 0 and bus_need_local then
            -- Reverse pass-through if source was placed on the protected branch;
            -- strictly deducts from the SAME shared rem_supply[tid] budget!
            local rev_ratio = 1.0 - (SPLITTER_RATIOS[mode] or 0.50)
            local rev = prot_active and (cur_prot_avail * rev_ratio) or cur_prot_avail
            rev = math.min(rev, cur_prot_avail)
            if rev > 0 then
              rem_supply[tid] = cur_prot_avail - rev
              rem_supply[nid] = cur_bus_avail + rev
              tnet.transfer_out_rpm = tnet.transfer_out_rpm + rev
              net.transfer_in_rpm = net.transfer_in_rpm + rev
              snode.last_transfer_rpm = -rev
            else
              snode.last_transfer_rpm = 0
            end
          else
            snode.last_transfer_rpm = 0
          end
        end
      end
    end
  end

  -- Phase D: Flywheel charge/discharge, generator allocation, consumer RPM sharing & application
  local milestones = bus.modules.milestones

  for _, nid in ipairs(net_ids) do
    local net = networks[nid]
    local supply = math.max(0, rem_supply[nid] or 0)
    local rlist = ready_lists[nid]
    local active_count = #rlist
    local gen_demand = net.total_gen_demand

    -- Flywheel smoothing (strictly RPM*s conserved, respects er-rpm-cap & sim_dt_sec > 0!)
    local fw_delta = 0
    if #net.flywheels > 0 and sim_dt_sec > 0 then
      local baseline_need = active_count * per_machine_base + gen_demand
      if supply > baseline_need then
        -- Charge flywheels from surplus above capped 1.0x baseline (or full supply when idle)
        local surplus = supply - baseline_need
        local total_charged_rpm = 0
        for i = 1, #net.flywheels do
          if surplus <= 0.001 then break end
          local fnode = nodes[net.flywheels[i]]
          if fnode and fnode.entity and fnode.entity.valid then
            local stored = fnode.stored_rpm_s or 0
            local room_s = math.max(0, FLYWHEEL_CAPACITY - stored)
            if room_s > 0.001 then
              local max_rate = math.min(FLYWHEEL_MAX_CHARGE_RPM, room_s / sim_dt_sec, surplus)
              fnode.stored_rpm_s = math.min(FLYWHEEL_CAPACITY, stored + max_rate * sim_dt_sec)
              fnode.last_delta_rpm = -max_rate -- negative = absorbing RPM from shaft
              surplus = surplus - max_rate
              total_charged_rpm = total_charged_rpm + max_rate
            end
          end
        end
        supply = math.max(0, supply - total_charged_rpm)
        fw_delta = -total_charged_rpm
      elseif supply < baseline_need then
        -- Discharge flywheels to cover deficit up to baseline_need
        local deficit = baseline_need - supply
        local total_discharged_rpm = 0
        for i = 1, #net.flywheels do
          if deficit <= 0.001 then break end
          local fnode = nodes[net.flywheels[i]]
          if fnode and fnode.entity and fnode.entity.valid then
            local stored = fnode.stored_rpm_s or 0
            if stored > 0.001 then
              local max_rate = math.min(FLYWHEEL_MAX_DISCHARGE_RPM, stored / sim_dt_sec, deficit)
              fnode.stored_rpm_s = math.max(0, stored - max_rate * sim_dt_sec)
              fnode.last_delta_rpm = max_rate -- positive = supplying RPM to shaft
              deficit = deficit - max_rate
              total_discharged_rpm = total_discharged_rpm + max_rate
            end
          end
        end
        supply = supply + total_discharged_rpm
        fw_delta = total_discharged_rpm
      end
    elseif #net.flywheels > 0 then
      -- Same-tick refresh (force_sync / toggle_clutch): preserve cached discharge/charge without double-stepping stored_rpm_s
      local cached_delta = 0
      for i = 1, #net.flywheels do
        local fnode = nodes[net.flywheels[i]]
        if fnode and fnode.entity and fnode.entity.valid then
          local d = fnode.last_delta_rpm or 0
          if d > 0 and (fnode.stored_rpm_s or 0) > 0.001 then
            cached_delta = cached_delta + d
          elseif d < 0 then
            cached_delta = cached_delta + d
          end
        end
      end
      supply = math.max(0, supply + cached_delta)
      fw_delta = cached_delta
    end

    net.flywheel_delta_rpm = fw_delta
    net.available_rpm = supply

    -- Allocate RPM between generators (demand-driven) and active mechanical consumers
    local gen_budget = 0
    if gen_demand > 0 and supply > 0 then
      if active_count == 0 then
        gen_budget = math.min(gen_demand, supply)
      else
        local gen_weight = gen_demand / energy.BASE_RPM
        local total_weight = active_count + gen_weight
        gen_budget = math.min(gen_demand, supply * (gen_weight / total_weight))
      end
    end
    net.total_gen_allocated = gen_budget

    for i = 1, #net.generators do
      local u = net.generators[i]
      local gnode = nodes[u]
      if gnode then
        local req = math.max(0, gnode.gen_demand_rpm or 0)
        if req > 0 and gen_demand > 0 and gen_budget > 0 then
          gnode.gen_allocated_rpm = gen_budget * (req / gen_demand)
        else
          gnode.gen_allocated_rpm = 0
        end
      end
    end

    local consumer_pool = math.max(0, supply - gen_budget)
    local share_rpm = 0
    if active_count > 0 and consumer_pool > 0 then
      share_rpm = energy.clamp_rpm(consumer_pool / active_count, rpm_cap)
    end

    net.active_count = (share_rpm > 0) and active_count or 0
    net.allocated_per_machine = share_rpm

    -- Apply speed / stall state to every consumer in this network
    local ready_set = {}
    for i = 1, #rlist do
      ready_set[rlist[i]] = true
    end

    for i = 1, #net.consumers do
      local u = net.consumers[i]
      local node = nodes[u]
      local ent = node and node.entity
      local spec = node and ENTITY_SPECS[node.name]
      if ent and ent.valid and spec then
        local mstate = mech.machine_state[u]
        if not mstate then
          mstate = {}
          mech.machine_state[u] = mstate
        end
        local is_ready = ready_set[u] == true
        local is_crafter_or_drill = (spec.kind == "crafter" or spec.kind == "drill")

        if is_ready and share_rpm > 0 then
          mstate.rpm = share_rpm
          mstate.active = true
          if is_crafter_or_drill then
            local bonus = energy.rpm_to_speed_bonus(share_rpm, rpm_cap)
            ent.disabled_by_script = false
            ent.custom_status = nil
            ent.local_effect = { speed = bonus }
          end
        elseif supply <= 0 or (is_ready and share_rpm <= 0) then
          -- 0 RPM allocated on this shaft network -> hard stall (inserters still load!)
          mstate.rpm = 0
          mstate.active = false
          if is_crafter_or_drill then
            ent.disabled_by_script = true
            show_stall(ent, mstate.reason)
            ent.local_effect = nil
          end
        else
          -- Live shaft has RPM, but this machine is starved/full/no-recipe/circuit-disabled:
          -- yield 100% of its RPM share while preserving native Factorio status (speed floored at 0.0001x)!
          mstate.rpm = 0
          mstate.active = false
          if is_crafter_or_drill then
            ent.disabled_by_script = false
            ent.custom_status = nil
            ent.local_effect = { speed = energy.MIN_SPEED_BONUS }
          end
        end
      end
    end

    -- Trigger organic milestone for first shared mechanical row (2+ active machines)
    if milestones and milestones.trigger and active_count >= 2 and share_rpm > 0 then
      local sample_node = nodes[rlist[1]]
      if sample_node and sample_node.entity and sample_node.entity.valid then
        milestones.trigger(sample_node.entity.force, "first_shared_mechanical_row")
      end
    end
  end
end

-- ============================================================================
-- Lifecycle Hooks
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  local mech = get_mech()
  mech.dirty = true
end

function M.on_configuration_changed()
  local er = bus.storage.get()
  local mech = er.mechanical
  -- Backfill any existing tracked entities matching ENTITY_SPECS that predate a module upgrade
  for unit, erec in pairs(er.entities) do
    local ent = erec and erec.entity
    if ent and ent.valid and ENTITY_SPECS[ent.name] and not mech.nodes[unit] then
      M.on_built(ent)
    end
  end
  mech.dirty = true
end

function M.on_built(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  local spec = ENTITY_SPECS[entity.name]
  if not spec then return end

  local mech = get_mech()
  local unit = entity.unit_number
  local node = {
    entity = entity,
    name = entity.name,
    role = spec.role,
    kind = spec.kind,
    manual_engaged = true,
    last_engaged = true,
    splitter_mode = "50/50",
    stored_rpm_s = 0,
    external_rpm = 0,
    gen_demand_rpm = 0,
    gen_allocated_rpm = 0,
    last_rpm_out = 0,
    last_steam_rate = 0,
    potential_rpm = 0,
    last_delta_rpm = 0,
    last_transfer_rpm = 0
  }
  mech.nodes[unit] = node
  mech.dirty = true

  -- Start void-powered mechanical crafters/drills stalled until first RPM tick
  if spec.kind == "crafter" or spec.kind == "drill" then
    entity.disabled_by_script = true
    local _, reason = check_consumer_ready(entity, spec.kind)
    show_stall(entity, reason)
  end
end

function M.on_removed(entity, unit_number)
  local mech = get_mech()
  if mech.nodes[unit_number] then
    local marker = mech.nodes[unit_number].indicator
    if marker and marker.valid then marker.destroy() end
    mech.nodes[unit_number] = nil
    mech.machine_state[unit_number] = nil
    mech.node_to_net[unit_number] = nil
    mech.dirty = true
  end
end

function M.on_rotated(entity, prev_direction)
  if not (entity and entity.valid and entity.unit_number) then return end
  if ENTITY_SPECS[entity.name] then
    get_mech().dirty = true
  end
end

function M.on_settings_pasted(event)
  local src = event.source
  local dst = event.destination
  if not (src and src.valid and dst and dst.valid) then return end
  local mech = get_mech()
  local sn = mech.nodes[src.unit_number]
  local dn = mech.nodes[dst.unit_number]
  if not (sn and dn and sn.name == dn.name) then return end

  if sn.name == "er-clutch" then
    dn.manual_engaged = sn.manual_engaged
    mech.dirty = true
  elseif sn.name == "er-power-splitter" then
    dn.splitter_mode = sn.splitter_mode
  end
end

-- ============================================================================
-- Cross-System Peer APIs (docs/ARCHITECTURE.md §3.4)
-- ============================================================================

function M.get_machine_rpm(unit_number)
  local mech = get_mech()
  local st = mech.machine_state[unit_number]
  return st and st.rpm or 0
end

function M.set_external_rpm_source(unit_number, rpm)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if node then
    node.external_rpm = math.max(0, rpm or 0)
  end
end

function M.set_generator_rpm_demand(unit_number, rpm)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if node then
    node.gen_demand_rpm = math.max(0, rpm or 0)
  end
end

function M.get_generator_allocated_rpm(unit_number)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  return node and (node.gen_allocated_rpm or 0) or 0
end

function M.get_network_info(unit_number)
  local mech = get_mech()
  local nid = mech.node_to_net[unit_number]
  if not nid then return nil end
  return mech.networks[nid]
end

-- ============================================================================
-- GUI Inspector, Interactive Actions & Selection Overlays
-- ============================================================================

function M.on_gui_action(unit_number, action_id, player)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if not (node and node.entity and node.entity.valid) then return false end

  if action_id == "toggle_clutch" and node.name == "er-clutch" then
    node.manual_engaged = not (node.manual_engaged ~= false)
    mech.dirty = true
    M.update(game.tick, 0)
    return true
  elseif action_id == "cycle_splitter_mode" and node.name == "er-power-splitter" then
    local cur = node.splitter_mode or "50/50"
    local next_mode = SPLITTER_MODES[1]
    for i = 1, #SPLITTER_MODES do
      if SPLITTER_MODES[i] == cur then
        next_mode = SPLITTER_MODES[(i % #SPLITTER_MODES) + 1]
        break
      end
    end
    node.splitter_mode = next_mode
    return true
  end

  return false
end

local ARROW = { [NORTH] = "↑", [EAST] = "→", [SOUTH] = "↓", [WEST] = "←" }

local function wait_hint(T, reason, dir, ent, localised)
  if reason == "No recipe set" then
    return T("choose-recipe", "Open the machine and select a recipe.")
  elseif reason == "Recipe locked" then
    return T("unlock", "Research this recipe or choose an unlocked one.")
  elseif reason == "Output full" then
    return T("clear-output", "Unload the finished items with an inserter.")
  elseif reason == "Fluid output full" then
    return T("drain-fluid", "Drain the outlet %s into a tank or another machine.", ARROW[bus.grid.opposite(dir)])
  elseif reason == "Missing ingredients" then
    local recipe, quality = ent.get_recipe()
    local input = ent.get_inventory(defines.inventory.crafter_input)
    for _, ing in ipairs(recipe and recipe.ingredients or {}) do
      if ing.type == "item" then
        local count = input and input.get_item_count({ name = ing.name, quality = quality }) or 0
        if count < ing.amount then
          local item = localised and prototypes.item[ing.name].localised_name or ing.name
          if localised and quality and quality.name ~= "normal" then
            item = { "", "[quality=" .. quality.name .. "] ", item }
          end
          return T("feed-item", "Use an inserter to add %s × %s.", item, tostring(ing.amount - count))
        end
      end
    end
    return T("supply-items", "Feed the listed items with an inserter.")
  elseif reason == "Missing fluid" then
    return T("feed-fluid", "Pipe the recipe fluid into the inlet %s.", ARROW[dir])
  elseif reason == "Output blocked" then
    return T("drill-clear", "Clear the belt or chest at the drill output %s.", ARROW[dir])
  elseif reason == "No minable resources" then
    return T("drill-move", "Move the drill over a compatible ore patch.")
  elseif reason == "Mining fluid required" then
    return T("drill-fluid-tip", "Use a drill with a fluid inlet for this resource.")
  elseif reason == "Disabled by circuit network" then
    return T("check-circuit", "Check the enable condition and signal.")
  elseif reason == "Frozen" then
    return T("thaw", "Heat the machine to thaw it.")
  elseif reason == "Marked for deconstruction" then
    return T("cancel-removal", "Cancel deconstruction to resume.")
  end
end

function M.get_inspector_data(unit_number, localised)
  local T = inspect.translator(localised, "er-drive")
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if not (node and node.entity and node.entity.valid) then return nil end

  -- Shared entities have their own domain inspectors.
  if node.name == "er-blower" or node.name == "er-generator"
    or node.name == "er-electric-motor" or node.name == "er-rolling-mill" then
    return nil
  end

  local ent = node.entity
  local dir = bus.grid.snap_cardinal(ent.direction)
  local nid = mech.node_to_net[unit_number]
  local net = nid and mech.networks[nid] or nil
  local avail = net and net.available_rpm or 0
  local total_m = net and net.consumer_count or 0
  local active_m = net and net.active_count or 0
  local metrics = {
    { label = T("network", "Network"), value = nid and T("machines", "#%s (%s machines, %s active)",
      tostring(nid), tostring(total_m), tostring(active_m)) or T("isolated", "Isolated") },
    { label = T("available", "Available RPM"), value = energy.format_rpm(avail) }
  }
  local bottlenecks = {}
  local actions
  local status_text, status_level = nil, "warn"

  if node.role == "consumer" then
    -- A machine can yield its share even on a live shaft. Read the current
    -- blocker before considering the allocation from the last network tick.
    local ready, reason = check_consumer_ready(ent, node.kind)
    local rpm = ready and M.get_machine_rpm(unit_number) or 0
    local mult = energy.rpm_to_speed_mult(rpm)
    metrics[#metrics + 1] = {
      label = T("allocated", "Allocated RPM"),
      value = localised and not ready and T("released", "No share requested")
        or string.format("%s (%.2fx)", energy.format_rpm(rpm), mult)
    }
    if not ready then
      status_text = localised and WAIT_LABELS[reason] or reason
      bottlenecks[1] = wait_hint(T, reason, dir, ent, localised)
    elseif rpm > 0 and ent.status == S.working then
      status_text = T("working-rpm", "Working (%s / %s)", energy.format_rpm(rpm), string.format("%.2fx", mult))
      status_level = "ok"
      if mult < 0.75 and active_m > 1 then
        bottlenecks[1] = T("load", "High load sharing: add RPM sources, use a clutch, or split branches.")
      end
    elseif rpm > 0 then
      status_text = T("waiting-start", "Ready (waiting to start)")
    elseif not net or avail > 0 or (net.potential_steam_rpm or 0) > 0 then
      status_text = T("waiting-shaft", "Standby (RPM yielded)")
    else
      status_text = T("stalled", "Stalled (0 RPM)")
      status_level = "error"
      bottlenecks[1] = T("drive", "No RPM supplied to shaft network. Connect a waterwheel, steam engine, or motor.")
    end

  elseif node.kind == "waterwheel" then
    local rpm = energy.format_rpm(WATERWHEEL_RPM)
    status_text = T("generating", "Generating %s", rpm)
    status_level = "ok"
    metrics[#metrics + 1] = { label = T("output", "Output"),
      value = T("equivalent", "%s (%s eq.)", rpm, energy.format_watts(energy.rpm_to_watts(WATERWHEEL_RPM))) }

  elseif node.kind == "steam" then
    local steam_cnt = ent.get_fluid_count("steam")
    local out = node.last_rpm_out or 0
    local pot = node.potential_rpm or 0
    metrics[#metrics + 1] = { label = T("output-rpm", "Output RPM"), value = energy.format_rpm(out) }
    metrics[#metrics + 1] = { label = T("steam-flow", "Steam Flow"), value = T("steam-rate", "%s /s (buffer %s)",
      string.format("%.1f", node.last_steam_rate or 0), string.format("%.0f", steam_cnt)) }
    if out > 0 then
      status_text = T("running", "Running (%s)", energy.format_rpm(out))
      status_level = "ok"
    elseif pot > 0 then
      status_text = T("steam-ready", "Standby (ready: %s)", energy.format_rpm(pot))
      status_level = "ok"
    else
      local vertical = dir == NORTH or dir == SOUTH
      local axis = localised and (vertical and "↑↓" or "←→") or (vertical and "North/South" or "West/East")
      status_text = steam_cnt > 0.001 and T("cold-steam", "Steam too cold") or T("no-steam", "No Steam")
      status_level = "error"
      bottlenecks[1] = T("steam-tip", "Connect 165°C+ steam from a Heat Boiler to %s pipe ports.", axis)
    end

  elseif node.kind == "flywheel" then
    local stored = node.stored_rpm_s or 0
    local pct = (stored / FLYWHEEL_CAPACITY) * 100
    local delta = node.last_delta_rpm or 0
    metrics[#metrics + 1] = { label = T("stored-energy", "Stored Energy"),
      value = string.format("%.0f / %.0f RPM·s (%.0f%%)", stored, FLYWHEEL_CAPACITY, pct) }
    if delta > 0.1 then
      status_text = T("discharging", "Discharging (+%s)", energy.format_rpm(delta))
    elseif delta < -0.1 then
      status_text = T("charging", "Charging (%s)", energy.format_rpm(-delta))
      status_level = "ok"
    elseif stored >= FLYWHEEL_CAPACITY - 1 then
      status_text = T("charged", "Charged (100%)")
      status_level = "ok"
    else
      status_text = T("standby", "Standby (%s)", string.format("%.0f%%", pct))
    end

  elseif node.kind == "clutch" then
    local circuit_blocked = is_clutch_circuit_blocked(ent)
    local engaged = is_clutch_engaged(ent, node)
    local manual = node.manual_engaged ~= false
    status_text = engaged and T("engaged-flow", "Engaged (Conducting)") or T("disengaged-flow", "Disengaged (Split)")
    status_level = engaged and "ok" or "warn"
    metrics[#metrics + 1] = { label = T("manual", "Manual State"),
      value = manual and T("engaged", "Engaged") or T("disengaged", "Disengaged") }
    metrics[#metrics + 1] = { label = T("signal", "Circuit Signal"),
      value = circuit_blocked and T("blocked-signal", "Blocked") or T("allowed-signal", "Allow") }
    if circuit_blocked then bottlenecks[1] = T("check-circuit", "Check the enable condition and signal.") end
    actions = {
      { id = "toggle_clutch", caption = manual and T("disengage", "Disengage Clutch") or T("engage", "Engage Clutch") }
    }

  elseif node.kind == "splitter" then
    local mode = node.splitter_mode or "50/50"
    local mode_label = mode == "priority_north" and T("priority", "Priority Output") or mode
    local connected = false
    for _, link in ipairs(net and net.splitters_out or {}) do
      if link.splitter_unit == unit_number then connected = true break end
    end
    local transfer = connected and node.last_transfer_rpm or 0
    status_text = T("split-flow", "Mode: %s (Transfer: %s)", mode_label, energy.format_rpm(transfer))
    status_level = connected and "ok" or "warn"
    metrics[#metrics + 1] = { label = T("split-mode", "Split Mode"), value = mode_label }
    metrics[#metrics + 1] = { label = T("branch", "Protected Branch%s", localised and ARROW[dir] or ""),
      value = energy.format_rpm(transfer) }
    if not connected then
      bottlenecks[1] = T("branch-tip", "Connect a separate shaft at the green port %s.", ARROW[dir])
    elseif transfer < 0 then
      bottlenecks[1] = T("reverse-tip", "Negative flow returns power from the protected branch to the main shaft.")
    end
    actions = {
      { id = "cycle_splitter_mode", caption = T("switch-mode", "Cycle Split Mode (%s)", mode_label) }
    }

  else
    status_text = avail > 0 and T("conducting", "Conducting (%s)", energy.format_rpm(avail)) or T("idle-shaft", "Idle (0 RPM)")
    status_level = avail > 0 and "ok" or "warn"
    if avail <= 0 and net and net.ready_count > 0 then
      bottlenecks[1] = T("drive", "No RPM supplied to shaft network. Connect a waterwheel, steam engine, or motor.")
    end
  end

  if localised and net and avail == 0 and (net.potential_steam_rpm or 0) > 0 and node.kind ~= "steam" then
    metrics[#metrics + 1] = { label = T("steam-reserve", "Steam on standby"), value = energy.format_rpm(net.potential_steam_rpm) }
  end

  return {
    title = { "entity-name." .. node.name },
    domain = "mechanical",
    status_text = status_text,
    status_level = status_level,
    metrics = metrics,
    bottlenecks = (#bottlenecks > 0) and bottlenecks or nil,
    actions = actions
  }
end

function M.get_selection_overlay(entity)
  if not (entity and entity.valid and entity.unit_number) then return nil end
  local spec = ENTITY_SPECS[entity.name]
  if not spec then return nil end

  local mech = get_mech()
  local unit = entity.unit_number
  local node = mech.nodes[unit]
  local grid = bus.grid
  local primitives = {}

  -- Highlight this entity's shaft ports
  local wports = get_world_ports(entity, spec, node or { manual_engaged = true })
  for i = 1, #wports do
    local wp = wports[i]
    local v = grid.dir_vector(wp.dir)
    local cx = wp.tx + 0.5
    local cy = wp.ty + 0.5
    local color = wp.protected and { r = 0.25, g = 0.95, b = 0.55, a = 0.9 } or { r = 0.95, g = 0.80, b = 0.25, a = 0.85 }
    primitives[#primitives + 1] = {
      type = "line",
      from = { cx, cy },
      to = { cx + v.x * 0.55, cy + v.y * 0.55 },
      color = color,
      width = 3
    }
    primitives[#primitives + 1] = {
      type = "circle",
      target = { cx + v.x * 0.45, cy + v.y * 0.45 },
      radius = 0.14,
      color = color,
      filled = true
    }
  end

  -- Highlight connected nodes in the same shaft network (capped to 48 nodes for crisp rendering)
  local nid = mech.node_to_net[unit]
  local net = nid and mech.networks[nid]
  if net then
    local shown = 0
    for i = 1, #net.nodes do
      if shown >= 48 then break end
      local nu = net.nodes[i]
      local nrec = mech.nodes[nu]
      if nrec and nrec.entity and nrec.entity.valid and nu ~= unit and nrec.entity.force_index == entity.force_index then
        local bb = nrec.entity.bounding_box
        local mstate = mech.machine_state[nu]
        local col
        if nrec.role == "source" then
          col = { r = 0.30, g = 0.95, b = 0.45, a = 0.55 }
        elseif mstate and mstate.active then
          col = { r = 0.95, g = 0.82, b = 0.28, a = 0.50 }
        else
          col = { r = 0.70, g = 0.70, b = 0.70, a = 0.35 }
        end
        primitives[#primitives + 1] = {
          type = "rectangle",
          left_top = { bb.left_top.x, bb.left_top.y },
          right_bottom = { bb.right_bottom.x, bb.right_bottom.y },
          color = col,
          filled = false,
          width = 2
        }
        shown = shown + 1
      end
    end
  end

  return primitives
end

return M
