-- Engineering Revolution: Mechanical Shaft Network Simulation
-- Heart of the mod: dirty-flag BFS shaft networks, pure RPM sharing, cold-start readiness,
-- waterwheels, steam engines, electric motors, flywheels, clutches, power splitters, generators, blowers.

local energy = require("scripts.util.energy")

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

local function is_clutch_engaged(entity, node)
  if not (entity and entity.valid) then return false end
  if node.manual_engaged == false then return false end
  if entity.disabled_by_control_behavior then return false end
  return true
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

-- Cold-start & active-only readiness check (docs/ARCHITECTURE.md §1.2)
local function check_consumer_ready(entity, kind)
  if not (entity and entity.valid) then
    return false, "Invalid"
  end
  if entity.disabled_by_control_behavior then
    return false, "Disabled by circuit network"
  end

  if kind == "blower" then
    return true, "Active"
  end

  if kind == "crafter" then
    local recipe = entity.get_recipe()
    if not recipe then
      return false, "No recipe set"
    end

    if not entity.disabled_by_script then
      local st = entity.status
      if st == defines.entity_status.working or st == defines.entity_status.low_power then
        return true, "Working"
      end
      if st == defines.entity_status.full_output then
        return false, "Output full"
      end
      if st == defines.entity_status.item_ingredient_shortage
        or st == defines.entity_status.fluid_ingredient_shortage
        or st == defines.entity_status.no_ingredients then
        return false, "Missing ingredients"
      end
      if st == defines.entity_status.no_recipe then
        return false, "No recipe set"
      end
      if st == defines.entity_status.disabled_by_control_behavior then
        return false, "Disabled by circuit network"
      end
      if entity.is_crafting() then
        return true, "Working"
      end
    else
      if entity.is_crafting() then
        return true, "Resuming"
      end
    end

    -- Detailed inventory + fluid readiness check for cold-start & transient ticks
    local input_inv = entity.get_inventory(defines.inventory.crafter_input)
    local output_inv = entity.get_inventory(defines.inventory.crafter_output)

    local ingredients = recipe.ingredients
    if ingredients then
      for i = 1, #ingredients do
        local ing = ingredients[i]
        if ing.type == "item" then
          if (not input_inv) or input_inv.get_item_count(ing.name) < ing.amount then
            return false, "Missing ingredients"
          end
        elseif ing.type == "fluid" then
          if entity.get_fluid_count(ing.name) < ing.amount then
            return false, "Missing fluid"
          end
        end
      end
    end

    local products = recipe.products
    if products and output_inv and not output_inv.is_empty() then
      for i = 1, #products do
        local prod = products[i]
        if prod.type == "item" then
          if not output_inv.can_insert({ name = prod.name, count = 1 }) then
            return false, "Output full"
          end
        end
      end
    end

    return true, "Ready"
  end

  if kind == "drill" then
    local target = entity.mining_target
    if not (target and target.valid) then
      return false, "No minable resources"
    end
    if not entity.disabled_by_script then
      local st = entity.status
      if st == defines.entity_status.working or st == defines.entity_status.low_power then
        return true, "Working"
      end
      if st == defines.entity_status.waiting_for_space_in_destination
        or st == defines.entity_status.full_output then
        return false, "Output blocked"
      end
      if st == defines.entity_status.no_minable_resources then
        return false, "No minable resources"
      end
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
        if other and other ~= unit then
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
  if not (entity and entity.valid) then return 0, 0 end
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
  local dt_sec = math.max(1, dt_ticks or 15) / 60.0

  -- 1. Check clutch dynamic state changes (circuit network or manual toggle)
  for unit, node in pairs(nodes) do
    if node.name == "er-clutch" then
      local ent = node.entity
      if ent and ent.valid then
        local engaged = is_clutch_engaged(ent, node)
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
        if (node.stored_rpm_s or 0) < FLYWHEEL_CAPACITY - 0.5 then
          fw_needs_charge = true
          break
        end
      end
    end
    net.flywheel_needs_charge = fw_needs_charge

    net.transfer_in_rpm = 0
    net.transfer_out_rpm = 0
  end

  -- Check if any downstream protected branch via splitter needs power
  local has_downstream_demand = {}
  for _, nid in ipairs(net_ids) do
    local net = networks[nid]
    local downstream = false
    for i = 1, #net.splitters_out do
      local tnet = networks[net.splitters_out[i].target_net_id]
      if tnet and (tnet.ready_count > 0 or tnet.total_gen_demand > 0 or tnet.flywheel_needs_charge) then
        downstream = true
        break
      end
    end
    has_downstream_demand[nid] = downstream
    net.has_downstream_demand = downstream
  end

  -- Phase B: Evaluate raw sources (waterwheel, electric motor, steam engine)
  for _, nid in ipairs(net_ids) do
    local net = networks[nid]
    local raw_rpm = 0
    local pot_steam = 0
    local any_demand = (net.ready_count > 0) or (net.total_gen_demand > 0) or net.flywheel_needs_charge or (has_downstream_demand[nid] == true)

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
          local srpm, spot = eval_steam_engine(ent, node, dt_sec, any_demand)
          raw_rpm = raw_rpm + srpm
          pot_steam = pot_steam + spot
        end
      end
    end

    net.raw_supply_rpm = raw_rpm
    net.potential_steam_rpm = pot_steam
  end

  -- Phase C: Power Splitter transfers between bus networks and protected output branches
  -- Strictly RPM-conserving: transfer_out <= raw_supply_rpm
  for _, nid in ipairs(net_ids) do
    local net = networks[nid]
    local links = net.splitters_out
    if #links > 0 then
      local bus_pool = net.raw_supply_rpm
      local bus_need_active = (net.ready_count > 0 or net.total_gen_demand > 0)
      local remaining_bus = bus_pool

      for i = 1, #links do
        local link = links[i]
        local snode = nodes[link.splitter_unit]
        local tnet = networks[link.target_net_id]
        if snode and tnet then
          local prot_active = (tnet.ready_count > 0 or tnet.total_gen_demand > 0 or tnet.flywheel_needs_charge)
          local mode = snode.splitter_mode or "50/50"
          local transfer = 0

          if remaining_bus > 0 and prot_active then
            if mode == "priority_north" then
              if bus_need_active then
                local prot_target = tnet.ready_count * energy.BASE_RPM + tnet.total_gen_demand
                if prot_target <= 0 and tnet.flywheel_needs_charge then
                  prot_target = FLYWHEEL_MAX_CHARGE_RPM
                end
                transfer = math.min(remaining_bus, prot_target)
              else
                transfer = remaining_bus
              end
            else
              local ratio = SPLITTER_RATIOS[mode] or 0.50
              if bus_need_active then
                transfer = remaining_bus * ratio
              else
                transfer = remaining_bus
              end
            end
          elseif remaining_bus == 0 and tnet.raw_supply_rpm > 0 and bus_need_active then
            -- Reverse pass-through if source was placed on the North branch
            local rev_ratio = 1.0 - (SPLITTER_RATIOS[mode] or 0.50)
            local rev = prot_active and (tnet.raw_supply_rpm * rev_ratio) or tnet.raw_supply_rpm
            rev = math.min(rev, math.max(0, tnet.raw_supply_rpm - tnet.transfer_out_rpm))
            if rev > 0 then
              tnet.transfer_out_rpm = tnet.transfer_out_rpm + rev
              net.transfer_in_rpm = net.transfer_in_rpm + rev
            end
          end

          if transfer > 0 then
            transfer = math.min(transfer, remaining_bus)
            remaining_bus = remaining_bus - transfer
            net.transfer_out_rpm = net.transfer_out_rpm + transfer
            tnet.transfer_in_rpm = tnet.transfer_in_rpm + transfer
            snode.last_transfer_rpm = transfer
          else
            snode.last_transfer_rpm = 0
          end
        end
      end
    end
  end

  -- Phase D: Flywheel charge/discharge, generator allocation, consumer RPM sharing & application
  local rpm_cap = energy.get_rpm_cap()
  local milestones = bus.modules.milestones

  for _, nid in ipairs(net_ids) do
    local net = networks[nid]
    local supply = math.max(0, net.raw_supply_rpm + net.transfer_in_rpm - net.transfer_out_rpm)
    local rlist = ready_lists[nid]
    local active_count = #rlist
    local gen_demand = net.total_gen_demand

    -- Flywheel smoothing (strictly RPM*s conserved!)
    local fw_delta = 0
    if #net.flywheels > 0 then
      local baseline_need = active_count * energy.BASE_RPM + gen_demand
      if supply > baseline_need then
        -- Charge flywheels from surplus above 1.0x baseline (or full supply when idle)
        local surplus = supply - baseline_need
        local total_charged_rpm = 0
        for i = 1, #net.flywheels do
          if surplus <= 0.001 then break end
          local fnode = nodes[net.flywheels[i]]
          if fnode and fnode.entity and fnode.entity.valid then
            local stored = fnode.stored_rpm_s or 0
            local room_s = math.max(0, FLYWHEEL_CAPACITY - stored)
            if room_s > 0.001 then
              local max_rate = math.min(FLYWHEEL_MAX_CHARGE_RPM, room_s / dt_sec, surplus)
              fnode.stored_rpm_s = math.min(FLYWHEEL_CAPACITY, stored + max_rate * dt_sec)
              fnode.last_delta_rpm = -max_rate -- negative = absorbing RPM from shaft
              surplus = surplus - max_rate
              total_charged_rpm = total_charged_rpm + max_rate
            else
              fnode.last_delta_rpm = 0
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
              local max_rate = math.min(FLYWHEEL_MAX_DISCHARGE_RPM, stored / dt_sec, deficit)
              fnode.stored_rpm_s = math.max(0, stored - max_rate * dt_sec)
              fnode.last_delta_rpm = max_rate -- positive = supplying RPM to shaft
              deficit = deficit - max_rate
              total_discharged_rpm = total_discharged_rpm + max_rate
            else
              fnode.last_delta_rpm = 0
            end
          end
        end
        supply = supply + total_discharged_rpm
        fw_delta = total_discharged_rpm
      else
        for i = 1, #net.flywheels do
          local fnode = nodes[net.flywheels[i]]
          if fnode then fnode.last_delta_rpm = 0 end
        end
      end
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
        elseif supply <= 0 then
          -- Truly 0 RPM on this shaft network -> hard stall (inserters still load!)
          mstate.rpm = 0
          mstate.active = false
          if is_crafter_or_drill then
            ent.disabled_by_script = true
            ent.custom_status = {
              diode = defines.entity_status_diode.red,
              label = { "er-status.no-rpm" }
            }
            ent.local_effect = nil
          end
        else
          -- Live shaft has RPM, but this machine is starved/full/no-recipe/circuit-disabled:
          -- yield 100% of its RPM share to siblings while preserving native Factorio status!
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
  local mech = get_mech()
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
    entity.custom_status = {
      diode = defines.entity_status_diode.red,
      label = { "er-status.no-rpm" }
    }
  end
end

function M.on_removed(entity, unit_number)
  local mech = get_mech()
  if mech.nodes[unit_number] then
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
    M.update(game.tick, 15)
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

function M.get_inspector_data(unit_number)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if not (node and node.entity and node.entity.valid) then return nil end

  -- Power & pneumatic & metallurgy modules provide their own specialized inspectors for shared entities
  if node.name == "er-blower"
    or node.name == "er-generator"
    or node.name == "er-electric-motor"
    or node.name == "er-rolling-mill" then
    return nil
  end

  local ent = node.entity
  local nid = mech.node_to_net[unit_number]
  local net = nid and mech.networks[nid] or nil
  local avail = net and net.available_rpm or 0
  local total_m = net and net.consumer_count or 0
  local active_m = net and net.active_count or 0

  local metrics = {
    { label = "Network", value = nid and string.format("#%d (%d machines, %d active)", nid, total_m, active_m) or "Isolated" },
    { label = "Available RPM", value = energy.format_rpm(avail) }
  }
  local bottlenecks = {}
  local actions = nil
  local status_text = "Idle"
  local status_level = "warn"

  if node.role == "consumer" then
    local mstate = mech.machine_state[unit_number] or {}
    local rpm = mstate.rpm or 0
    local mult = energy.rpm_to_speed_mult(rpm)
    metrics[#metrics + 1] = {
      label = "Allocated RPM",
      value = string.format("%s (%.2fx)", energy.format_rpm(rpm), mult)
    }
    if rpm > 0 then
      status_text = string.format("Working (%s / %.2fx)", energy.format_rpm(rpm), mult)
      status_level = "ok"
      if mult < 0.75 and active_m > 1 then
        bottlenecks[#bottlenecks + 1] = "High load sharing: add RPM sources, use a clutch, or split branches."
      end
    elseif avail <= 0 then
      status_text = "Stalled (0 RPM)"
      status_level = "error"
      bottlenecks[#bottlenecks + 1] = "No RPM supplied to shaft network. Connect a waterwheel, steam engine, or motor."
    else
      status_text = mstate.reason or "Standby (RPM yielded)"
      status_level = "warn"
      if mstate.reason then
        bottlenecks[#bottlenecks + 1] = mstate.reason .. " -> 100% of RPM share redistributed to active siblings."
      end
    end

  elseif node.kind == "waterwheel" then
    status_text = string.format("Generating %s", energy.format_rpm(WATERWHEEL_RPM))
    status_level = "ok"
    metrics[#metrics + 1] = { label = "Output", value = string.format("%s (%s eq.)", energy.format_rpm(WATERWHEEL_RPM), energy.format_watts(energy.rpm_to_watts(WATERWHEEL_RPM))) }

  elseif node.kind == "steam" then
    local steam_cnt = ent.get_fluid_count("steam")
    local out = node.last_rpm_out or 0
    local pot = node.potential_rpm or 0
    metrics[#metrics + 1] = { label = "Output RPM", value = energy.format_rpm(out) }
    metrics[#metrics + 1] = { label = "Steam Flow", value = string.format("%.1f /s (buffer %.0f)", node.last_steam_rate or 0, steam_cnt) }
    if out > 0 then
      status_text = string.format("Running (%s)", energy.format_rpm(out))
      status_level = "ok"
    elseif pot > 0 then
      status_text = string.format("Standby (ready: %s)", energy.format_rpm(pot))
      status_level = "ok"
    else
      status_text = "No Steam"
      status_level = "error"
      bottlenecks[#bottlenecks + 1] = "Connect 165°C+ steam from a Heat Boiler to North/South pipe ports."
    end

  elseif node.kind == "flywheel" then
    local stored = node.stored_rpm_s or 0
    local pct = (stored / FLYWHEEL_CAPACITY) * 100
    local delta = node.last_delta_rpm or 0
    metrics[#metrics + 1] = { label = "Stored Energy", value = string.format("%.0f / %.0f RPM·s (%.0f%%)", stored, FLYWHEEL_CAPACITY, pct) }
    if delta > 0.1 then
      status_text = string.format("Discharging (+%s)", energy.format_rpm(delta))
      status_level = "warn"
    elseif delta < -0.1 then
      status_text = string.format("Charging (%s)", energy.format_rpm(-delta))
      status_level = "ok"
    elseif stored >= FLYWHEEL_CAPACITY - 1 then
      status_text = "Charged (100%)"
      status_level = "ok"
    else
      status_text = string.format("Standby (%.0f%%)", pct)
      status_level = "warn"
    end

  elseif node.kind == "clutch" then
    local engaged = is_clutch_engaged(ent, node)
    status_text = engaged and "Engaged (Conducting)" or "Disengaged (Split)"
    status_level = engaged and "ok" or "warn"
    metrics[#metrics + 1] = { label = "Manual State", value = (node.manual_engaged ~= false) and "Engaged" or "Disengaged" }
    metrics[#metrics + 1] = { label = "Circuit Signal", value = ent.disabled_by_control_behavior and "Blocked" or "Allow" }
    actions = {
      { id = "toggle_clutch", caption = (node.manual_engaged ~= false) and "Disengage Clutch" or "Engage Clutch" }
    }

  elseif node.kind == "splitter" then
    local mode = node.splitter_mode or "50/50"
    local mode_label = (mode == "priority_north") and "Priority Output" or mode
    status_text = string.format("Mode: %s (Transfer: %s)", mode_label, energy.format_rpm(node.last_transfer_rpm or 0))
    status_level = "ok"
    metrics[#metrics + 1] = { label = "Split Mode", value = mode_label }
    metrics[#metrics + 1] = { label = "Protected Branch", value = energy.format_rpm(node.last_transfer_rpm or 0) }
    actions = {
      { id = "cycle_splitter_mode", caption = "Cycle Split Mode (" .. mode_label .. ")" }
    }

  else
    -- Shaft / corner / junction conductor
    status_text = avail > 0 and string.format("Conducting (%s)", energy.format_rpm(avail)) or "Idle (0 RPM)"
    status_level = avail > 0 and "ok" or "warn"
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
      if nrec and nrec.entity and nrec.entity.valid and nu ~= unit then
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
