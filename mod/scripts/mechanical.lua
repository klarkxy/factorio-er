-- Factorio: Megastructures — Rigid-Shaft Mechanical Power & Transmission Runtime (Issues #20 & #21)
-- Architecture:
--   1. Event-driven 2-stage BFS (recomputed ONLY when mech.dirty == true):
--      - Stage 1 groups rigid 1:1 port connections + paired er-underground-shaft spans into Rigid Sub-Shafts.
--      - Stage 2 traverses er-gearbox ratio edges (2:1 Torque / 1:2 Speed, 96% mesh eff) into Components,
--        detecting conflicting parallel gear loops deterministically without crashing or consuming energy.
--   2. Rigid-Shaft RPM x Torque Physics (P_mech [W] = 100 * RPM * Torque [N*m]):
--      - Same rigid sub-shaft shares one uniform RPM; drive torques superpose in reference frame.
--      - Distance friction drag (0.08 N*m/tile surface, 0.35 N*m/underground pair).
--      - Torque deficit causes smooth proportional slowdown alpha = min(1, tau_drive / tau_demand);
--        shaft stops (0 RPM) ONLY when net drive torque + flywheel reserve <= 0.
--      - Flywheel rotational kinetic inertia (E = 1/2 I w^2, 10 MJ @ 120 RPM, 95% charge/discharge eff).
--      - Strict energy conservation across hybrid Steam, Combustion, Wind/Blower, and Motor/Generator loops.
--   3. Visual & Logistics Parity (#21, #29, #30):
--      - Event-driven O(1) 16-mask auto-connecting er-shaft (graphics_variation = mask + 1) +
--        phase-locked retained LuaRenderObject rotor (phi_new = (t*(s_old - s_new) + phi_old) % 16).
--      - Pass-through er-mechanical-inserter & er-long-mechanical-inserter rows via C++ fluid_segment_id.
--      - Zero `-99.99% (1e-04)` speed_limits UI leak on idle/stopped machines!

local energy = require("scripts.util.energy")
local inspect = require("scripts.util.inspector")
local fmods = require("scripts.util.facility_modules")

local M = {}

local bus = nil

local NORTH = defines.direction.north -- 0
local EAST  = defines.direction.east  -- 4
local SOUTH = defines.direction.south -- 8
local WEST  = defines.direction.west  -- 12

local KAPPA = energy.KAPPA_WATTS_PER_RPM_NM -- 100 W / (RPM * N*m)
local BASE_RPM = energy.BASE_RPM            -- 60 RPM = 1.0x speed
local GEAR_EFF = energy.GEARBOX_EFFICIENCY  -- 0.96
local FW_EFF   = energy.FLYWHEEL_EFFICIENCY -- 0.95

local FLYWHEEL_MAX_JOULES = 10.0e6          -- 10 MJ rotational kinetic capacity at 120 RPM
local FLYWHEEL_REF_RPM    = 120.0
local FLYWHEEL_MAX_CHG_NM = 35.0
local FLYWHEEL_MAX_DIS_NM = 90.0
local FLYWHEEL_BLEED_W    = 500.0           -- 0.5 kW bearing loss while spinning

local STEAM_SPECIFIC_HEAT = 200.0           -- J / (unit * C)
local STEAM_AMBIENT_TEMP  = 15.0
local STEAM_ENGINE_MAX_FLOW = 60.0          -- units/sec
local HP_TURBINE_MAX_FLOW   = 120.0         -- units/sec

local CRANK_IMPULSE_TICKS = 600             -- 10 seconds per manual crank impulse
local shaft_motion = require("scripts.util.shaft_motion")
local ROTOR_FRAMES = shaft_motion.frames
local resolve_node_rotor_anim, sync_node_rotor = shaft_motion.resolve, shaft_motion.sync
local BASE_ANIM_SPEED = 0.45                -- frames/tick at 60 RPM

local LIQUID_FUEL_VALUES = {
  ["light-oil"]     = 60000.0,              -- 60 kJ / fluid unit
  ["petroleum-gas"] = 45000.0,
  ["heavy-oil"]     = 40000.0
}

-- Canonical North-facing local port tables (rotated by grid.rotate_offset)
local THROUGH_3X3_PORTS = {
  { dx = -1, dy = 0, dir = WEST },
  { dx =  1, dy = 0, dir = EAST }
}

local THREE_WAY_3X3_PORTS = {
  { dx = -1, dy = 0, dir = WEST  },
  { dx =  1, dy = 0, dir = EAST  },
  { dx =  0, dy = 1, dir = SOUTH }
}

local THREE_WAY_5X5_PORTS = {
  { dx = -2, dy = 0, dir = WEST  },
  { dx =  2, dy = 0, dir = EAST  },
  { dx =  0, dy = 2, dir = SOUTH }
}

local THROUGH_5X5_PORTS = {
  { dx = -2, dy = 0, dir = WEST },
  { dx =  2, dy = 0, dir = EAST }
}

local THROUGH_7X7_PORTS = {
  { dx = -3, dy = 0, dir = WEST },
  { dx =  3, dy = 0, dir = EAST }
}

local DUAL_7X7_PORTS = {
  { dx = -3, dy = -1, dir = WEST },
  { dx = -3, dy =  1, dir = WEST },
  { dx =  3, dy = -1, dir = EAST },
  { dx =  3, dy =  1, dir = EAST }
}

local THROUGH_2X2_PORTS = {
  { dx = -0.5, dy = -0.5, dir = WEST },
  { dx = -0.5, dy =  0.5, dir = WEST },
  { dx =  0.5, dy = -0.5, dir = EAST },
  { dx =  0.5, dy =  0.5, dir = EAST }
}

local THROUGH_1X1_WE_PORTS = {
  { dx = 0, dy = 0, dir = WEST },
  { dx = 0, dy = 0, dir = EAST }
}

local ALL_4WAY_1X1_PORTS = {
  { dx = 0, dy = 0, dir = NORTH },
  { dx = 0, dy = 0, dir = EAST  },
  { dx = 0, dy = 0, dir = SOUTH },
  { dx = 0, dy = 0, dir = WEST  }
}

local ENTITY_SPECS = {
  -- Prime Movers (8)
  ["er-hand-crank"] = {
    role = "source", kind = "hand_crank", rpm0 = 60.0, tau = 5.0, continuous = true,
    rotor_anim = "er-hand-crank-rotor", rotor_frames = 24, ports = THROUGH_2X2_PORTS
  },
  ["er-windmill"] = {
    role = "source", kind = "windmill", rpm0 = 90.0, tau = 15.0, continuous = true,
    wake_radius = 4.5, rotor_dir_prefix = "er-windmill-rotor-", rotor_frames = 24, ports = THREE_WAY_3X3_PORTS
  },
  ["er-large-windmill"] = {
    role = "source", kind = "large_windmill", rpm0 = 60.0, tau = 180.0, continuous = true,
    wake_radius = 8.5, rotor_anim = "er-large-windmill-rotor", rotor_frames = 32, ports = THREE_WAY_5X5_PORTS
  },
  ["er-waterwheel"] = {
    role = "source", kind = "waterwheel", rpm0 = 60.0, tau = 60.0, continuous = true,
    rotor_dir_prefix = "er-waterwheel-rotor-", rotor_frames = 24, ports = THREE_WAY_3X3_PORTS
  },
  ["er-combustion-engine"] = {
    role = "source", kind = "combustion", rpm0 = 90.0, tau = 50.0, continuous = false,
    rotor_anim = "er-combustion-engine-rotor", rotor_frames = 24, ports = THROUGH_3X3_PORTS
  },
  ["er-steam-engine"] = {
    role = "source", kind = "steam", rpm0 = 120.0, tau = 80.0, min_temp = 150.0,
    rotor_anim = "er-steam-engine-rotor", rotor_frames = 24,
    max_flow = STEAM_ENGINE_MAX_FLOW, eff = energy.STEAM_ENGINE_EFFICIENCY,
    continuous = false, ports = THROUGH_3X3_PORTS
  },
  ["er-high-pressure-turbine"] = {
    role = "source", kind = "hp_turbine", rpm0 = 180.0, tau = 250.0, min_temp = 350.0,
    rotor_anim = "er-high-pressure-turbine-rotor", rotor_frames = 24,
    max_flow = HP_TURBINE_MAX_FLOW, eff = energy.HP_TURBINE_EFFICIENCY,
    continuous = false, ports = THROUGH_3X3_PORTS
  },
  ["er-electric-motor"] = {
    rotor_anim = "er-electric-motor-rotor", rotor_frames = 24,
    role = "source", kind = "motor", rpm0 = 120.0, tau = 85.0, continuous = false,
    ports = THROUGH_3X3_PORTS
  },

  -- Transmission, Gearing, Switching & Storage
  ["er-shaft"] = {
    role = "conductor", kind = "shaft", drag_nm = energy.SHAFT_DRAG_NM,
    ports = ALL_4WAY_1X1_PORTS
  },
  ["er-underground-shaft"] = {
    role = "underground", kind = "underground", max_span = 6, drag_nm = energy.UG_SHAFT_DRAG_NM,
    ports = { { dx = 0, dy = 0, dir = NORTH } }
  },
  ["er-gearbox"] = {
    role = "gearbox", kind = "gearbox",
    ports = {
      { dx = 0, dy = 0, dir = NORTH, side = "in"  },
      { dx = 0, dy = 0, dir = SOUTH, side = "out" }
    }
  },
  ["er-clutch"] = {
    role = "clutch", kind = "clutch", ports = ALL_4WAY_1X1_PORTS
  },
  ["er-flywheel"] = {
    rotor_anim = "er-flywheel-rotor", rotor_frames = 24,
    role = "flywheel", kind = "flywheel", ports = THROUGH_3X3_PORTS
  },

  -- Pass-Through Powered Inserters (#21, #23)
  ["er-mechanical-inserter"] = {
    role = "inserter", kind = "inserter", tau = 1.5, ports = THROUGH_1X1_WE_PORTS
  },
  ["er-long-mechanical-inserter"] = {
    role = "inserter", kind = "inserter", tau = 2.0, ports = THROUGH_1X1_WE_PORTS
  },

  -- Generator and shaft-driven loads
  ["er-generator"] = {
    rotor_anim = "er-generator-rotor", rotor_frames = 24,
    role = "generator", kind = "generator", tau_max = 150.0, ports = THROUGH_3X3_PORTS
  },
  ["er-mechanical-drill"] = {
    role = "consumer", kind = "drill", tau = 12.0, ports = THROUGH_3X3_PORTS
  },
  ["er-mechanical-assembler"] = {
    role = "consumer", kind = "crafter", tau = 15.0, ports = THROUGH_3X3_PORTS
  },
  ["er-research-center"] = {
    role = "consumer", kind = "lab", tau = 15.0, ports = THROUGH_3X3_PORTS
  },
  ["er-blower"] = {
    rotor_anim = "er-blower-rotor", rotor_frames = 24,
    role = "consumer", kind = "blower", tau = 20.0,
    ports = {
      { dx = -0.5, dy = -0.5, dir = WEST  },
      { dx = -0.5, dy =  0.5, dir = WEST  },
      { dx =  0.5, dy = -0.5, dir = EAST  },
      { dx =  0.5, dy =  0.5, dir = EAST  },
      { dx = -0.5, dy =  0.5, dir = SOUTH },
      { dx =  0.5, dy =  0.5, dir = SOUTH }
    }
  },
  ["er-crusher-screener"] = {
    role = "consumer", kind = "crafter", tau = 25.0, ports = THROUGH_3X3_PORTS
  },
  ["er-precision-lathe"] = {
    role = "consumer", kind = "crafter", tau = 30.0, ports = THROUGH_3X3_PORTS
  },
  ["er-scrap-recycler"] = {
    role = "consumer", kind = "crafter", tau = 35.0, ports = THROUGH_3X3_PORTS
  },
  ["er-rolling-mill"] = {
    role = "consumer", kind = "crafter", tau = 45.0, ports = THROUGH_3X3_PORTS
  },
  ["er-mechanical-turret"] = {
    role = "turret", kind = "turret", tau = 12.0, ports = THROUGH_2X2_PORTS
  },

  -- Wave 1 Megastructure Cores (single-writer: speed/disable owned by megastructure_cores.lua)
  ["er-bucket-wheel-excavator"] = {
    role = "consumer", kind = "megacore", tau = 160.0, ports = THROUGH_7X7_PORTS
  },
  ["er-deep-crust-borehole"] = {
    role = "consumer", kind = "megacore", tau = 280.0, ports = DUAL_7X7_PORTS
  },
  ["er-forging-press"] = {
    role = "consumer", kind = "megacore", tau = 180.0, ports = THROUGH_5X5_PORTS
  },
  ["er-mass-driver-catcher"] = {
    role = "source", kind = "megacore_source", rpm0 = 120.0, tau = 0.0, continuous = true,
    ports = THROUGH_5X5_PORTS
  }
}

local MASK_BIT = {
  [NORTH] = 1,
  [EAST]  = 2,
  [SOUTH] = 4,
  [WEST]  = 8
}

local S = defines.entity_status

-- ============================================================================
-- Helpers
-- ============================================================================

local function get_mech()
  return bus.storage.get().mechanical
end

local function is_clutch_circuit_blocked(entity)
  if not (entity and entity.valid) then return false end
  if entity.disabled_by_control_behavior then return true end
  if entity.status == S.disabled_by_control_behavior then return true end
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

local function destroy_node_renders(node)
  if not node then return end
  if node.indicator and node.indicator.valid then
    node.indicator.destroy()
  end
  node.indicator = nil
  if node.rotor_render and node.rotor_render.valid then
    node.rotor_render.destroy()
  end
  node.rotor_render = nil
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
    out[#out + 1] = {
      idx = i,
      tx = tx,
      ty = ty,
      dir = wdir,
      side = p.side
    }
  end
  return out
end

-- O(1) Local 16-Mask Computation for an `er-shaft` entity (used on same-tick build/remove/rotate!)
local function refresh_single_shaft_mask_immediate(shaft_node, tick)
  if not (shaft_node and shaft_node.name == "er-shaft") then return end
  local ent = shaft_node.entity
  if not (ent and ent.valid) then return end

  local grid = bus.grid
  local mech = get_mech()
  local nodes = mech.nodes
  local sidx = ent.surface_index
  local fidx = ent.force_index
  local tx, ty = grid.pos_to_tile(ent.position)

  local mask = 0
  for _, d in ipairs(grid.CARDINALS) do
    local ntx, nty = grid.step_tile(tx, ty, d, 1)
    local cell = grid.get_units_at_tile(sidx, ntx, nty)
    if cell then
      local opp = grid.opposite(d)
      for other_u in pairs(cell) do
        local onode = nodes[other_u]
        local oent = onode and onode.entity
        if oent and oent.valid and oent.force_index == fidx then
          if onode.name == "er-shaft" then
            mask = mask + MASK_BIT[d]
            break
          else
            local ospec = ENTITY_SPECS[onode.name]
            if ospec then
              local owports = get_world_ports(oent, ospec, onode)
              local hit = false
              for i = 1, #owports do
                local op = owports[i]
                if op.tx == ntx and op.ty == nty and op.dir == opp then
                  hit = true
                  break
                end
              end
              if hit then
                mask = mask + MASK_BIT[d]
                break
              end
            end
          end
        end
      end
    end
  end

  shaft_node.shaft_mask = mask
  ent.graphics_variation = mask + 1
  sync_node_rotor(shaft_node, "er-shaft-rotor-" .. mask, shaft_node.anim_speed or 0, nil, tick)
end

local function refresh_perimeter_shafts_around_bounds(surface_index, bounds, tick)
  if not (surface_index and bounds) then return end
  local grid = bus.grid
  local nodes = get_mech().nodes
  local units = grid.get_units_in_rect(
    surface_index,
    bounds.x1 - 1, bounds.y1 - 1,
    bounds.x2 + 1, bounds.y2 + 1
  )
  for i = 1, #units do
    local n = nodes[units[i]]
    if n and n.name == "er-shaft" then
      refresh_single_shaft_mask_immediate(n, tick)
    end
  end
end

-- ============================================================================
-- Readiness & Burner Helpers
-- ============================================================================

function M.get_crafter_status(entity)
  local st = entity.status
  if entity.disabled_by_control_behavior then return S.disabled_by_control_behavior end
  if st == S.frozen or st == S.marked_for_deconstruction or st == S.recipe_not_researched then
    return st
  end
  if st == S.working or st == S.low_power or st == S.no_recipe
    or (st == S.full_output and entity.fluids_count == 0)
    or st == S.item_ingredient_shortage or st == S.fluid_ingredient_shortage then
    return st
  end
  local recipe, quality = entity.get_recipe()
  if not recipe then return S.no_recipe end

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

  if not entity.is_crafting() then
    local input = entity.get_inventory(defines.inventory.crafter_input)
    for _, ingredient in ipairs(recipe.ingredients) do
      if ingredient.type == "item" then
        local item = { name = ingredient.name, quality = quality }
        if not input or input.get_item_count(item) < ingredient.amount then
          return S.item_ingredient_shortage
        end
      elseif ingredient.type == "fluid" then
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
  ["No recipe set"]               = { "er-drive.no-recipe" },
  ["Recipe locked"]               = { "er-drive.locked" },
  ["Output full"]                 = { "er-drive.output-full" },
  ["Fluid output full"]           = { "er-drive.fluid-full" },
  ["Missing ingredients"]         = { "er-drive.missing-items" },
  ["Missing fluid"]               = { "er-drive.missing-fluid" },
  ["Output blocked"]              = { "er-drive.blocked" },
  ["No minable resources"]        = { "er-drive.no-ore" },
  ["Mining fluid required"]       = { "er-drive.drill-fluid" },
  ["Disabled by circuit network"] = { "er-drive.circuit" },
  ["Frozen"]                      = { "er-drive.frozen" },
  ["Marked for deconstruction"]   = { "er-drive.deconstruction" },
  ["No active research"]          = { "er-drive.idle" }
}

local function show_stall(entity, reason, conflict)
  if conflict then
    entity.custom_status = {
      diode = defines.entity_status_diode.red,
      label = { "er-drive.gear-conflict" }
    }
    return
  end
  local wait = WAIT_LABELS[reason]
  entity.custom_status = {
    diode = wait and defines.entity_status_diode.yellow or defines.entity_status_diode.red,
    label = wait or { "er-status.no-rpm" }
  }
end

-- Native speed bonuses add together. Apply shaft speed to the whole machine,
-- including installed speed modules, so a small bonus cannot bypass an overload.
-- Below the native 2% floor, accumulate paid running time and release it in
-- whole update intervals. The fractional remainder survives a save/reload.
local MIN_RATE = 1 + energy.MIN_SPEED_BONUS

local function apply_consumer_speed(ent, ms, rpm, elapsed_s)
  local bonus, paused, reason = 0, true, ms.reason
  if rpm > 0 then
    local module_speed = ms.module_speed or 0
    local rate = (rpm / BASE_RPM) * math.max(MIN_RATE, 1 + module_speed)
    paused, reason = false, nil
    if rate < MIN_RATE then
      if elapsed_s > 0 then
        local credit = (ms.slow_credit or 0) + rate * elapsed_s
        local quantum = MIN_RATE * elapsed_s
        paused = credit < quantum
        ms.slow_credit = paused and credit or (credit - quantum)
      else
        paused = ms.paused ~= false
      end
      rate = MIN_RATE
    else
      ms.slow_credit = nil
    end
    bonus = math.min(energy.MAX_SPEED_BONUS, rate - 1 - module_speed)
  else
    ms.slow_credit = nil
  end

  -- Reapplying local_effect every sample rebuilds native crafting effects
  -- on thousands of stable machines. Only cross the engine boundary on change.
  if ms.applied_bonus ~= bonus then
    ent.local_effect = math.abs(bonus) > 1e-5 and {speed = bonus} or nil
    ms.applied_bonus = bonus
  end
  if ms.paused ~= paused or ms.stall_reason ~= reason or ent.disabled_by_script ~= paused then
    ent.disabled_by_script = paused
    if paused and rpm <= 0 then
      show_stall(ent, reason, false)
    elseif paused then
      ent.custom_status = {diode = defines.entity_status_diode.yellow, label = {"er-drive.overload-slow"}}
    else
      ent.custom_status = nil
    end
    ms.paused, ms.stall_reason = paused, reason
  end
end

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

  if kind == "lab" then
    if not entity.force.current_research then return false, "No active research" end
    if st == S.missing_science_packs then return false, "Missing ingredients" end
    return true, "Working"
  end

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

  if kind == "megacore" then
    if entity.disabled_by_script then return false, "Protected pause" end
    local mst = entity.status
    if mst == S.no_power then return false, "No power" end
    if (entity.electric_buffer_size or 0) > 0 and (entity.energy or 0) <= 0 then
      return false, "No power"
    end
    if mst == S.low_temperature then return false, "Low temperature" end
    if entity.type == "mining-drill" then
      return check_consumer_ready(entity, "drill")
    elseif entity.type == "assembling-machine" or entity.type == "furnace" then
      return check_consumer_ready(entity, "crafter")
    end
    return true, "Ready"
  end

  return false, "Unknown"
end

-- Measure available chemical/liquid fuel Joules in er-combustion-engine without consuming
local function peek_combustion_joules(entity)
  local avail_j = 0
  local burner = entity.burner
  if burner then
    avail_j = avail_j + (burner.remaining_burning_fuel or 0)
    local fuel_inv = burner.inventory or entity.get_inventory(defines.inventory.fuel)
    if fuel_inv and not fuel_inv.is_empty() then
      for slot = 1, #fuel_inv do
        local stack = fuel_inv[slot]
        if stack and stack.valid_for_read then
          local fv = stack.prototype and stack.prototype.fuel_value or 0
          avail_j = avail_j + fv * stack.count
        end
      end
    end
  end
  if (entity.fluids_count or 0) >= 1 then
    local f = entity.get_fluid(1)
    local lfv = f and LIQUID_FUEL_VALUES[f.name]
    if lfv and f.amount > 0.001 then
      avail_j = avail_j + f.amount * lfv
    end
  end
  return avail_j
end

-- Deduct exact fuel Joules from er-combustion-engine (liquid fuel first, then solid burner)
local function consume_combustion_joules(entity, target_j)
  if target_j <= 0 then return 0 end
  local burned_j = 0

  if (entity.fluids_count or 0) >= 1 then
    local f = entity.get_fluid(1)
    local lfv = f and LIQUID_FUEL_VALUES[f.name]
    if lfv and f.amount > 0.001 then
      local need_units = math.min(f.amount, (target_j - burned_j) / lfv)
      local rem = entity.remove_fluid(1, need_units)
      local taken = (type(rem) == "table" and rem.amount) or (type(rem) == "number" and rem) or 0
      burned_j = burned_j + taken * lfv
    end
  end

  local burner = entity.burner
  if burned_j < target_j - 1.0 and burner then
    if burner.currently_burning ~= nil and (burner.remaining_burning_fuel or 0) > 0 then
      local rem = burner.remaining_burning_fuel
      local take = math.min(target_j - burned_j, rem)
      burner.remaining_burning_fuel = rem - take
      burned_j = burned_j + take
    end

    if burned_j < target_j - 1.0 then
      local fuel_inv = burner.inventory or entity.get_inventory(defines.inventory.fuel)
      if fuel_inv and not fuel_inv.is_empty() then
        local safety = 0
        while burned_j < target_j - 1.0 and safety < 16 do
          safety = safety + 1
          local found_fuel, found_val = nil, 0
          for slot = 1, #fuel_inv do
            local stack = fuel_inv[slot]
            if stack and stack.valid_for_read then
              local fv = stack.prototype and stack.prototype.fuel_value or 0
              if fv > 0 then
                found_fuel, found_val = {name = stack.name, quality = stack.quality.name}, fv
                break
              end
            end
          end
          if not found_fuel then break end
          if fuel_inv.remove({name = found_fuel.name, quality = found_fuel.quality, count = 1}) <= 0 then break end
          local need = target_j - burned_j
          if found_val <= need then
            burned_j = burned_j + found_val
          else
            burned_j = burned_j + need
            if burner.currently_burning == nil then
              burner.currently_burning = found_fuel
            end
            burner.remaining_burning_fuel = (burner.remaining_burning_fuel or 0) + (found_val - need)
          end
        end
      end
    end
  end

  return burned_j
end

-- ============================================================================
-- Two-Stage Dirty-Flag BFS Network & Sub-Shaft Rebuild
-- ============================================================================

local function rebuild_networks(tick)
  local mech = get_mech()
  local grid = bus.grid
  local nodes = mech.nodes

  -- Preserve previous sub-shaft animation state by representative node unit so rebuilds don't phase-jump!
  local prev_node_anim = {}
  for u, n in pairs(nodes) do
    if n.anim_speed ~= nil then
      prev_node_anim[u] = { speed = n.anim_speed, offset = n.anim_offset or 0 }
    end
  end

  local function term_id(unit, port_idx)
    if nodes[unit].name == "er-gearbox" then
      return unit * 4 + (port_idx or 1)
    end
    return unit * 4
  end

  -- 1. Prune invalid entities and index facing terminals directly. Reserve
  -- four low bits for Factorio directions. Even at the map edge the integer
  -- key fits exactly in a double. Derive steps from the grid's tile stride.
  local opposite_step = {}
  for _, dir in ipairs(grid.CARDINALS) do
    local x, y = grid.step_tile(0, 0, dir, 1)
    opposite_step[dir] = 16 * (grid.tile_key(x, y) - grid.tile_key(0, 0)) + grid.opposite(dir) - dir
  end
  local port_map = {}
  local node_ports = {}
  local valid_units = {}
  local windmills_by_surface = {}
  local ug_by_surface_tile = {}
  local clutches = {}

  for unit, node in pairs(nodes) do
    local ent = node.entity
    if ent and ent.valid then
      local spec = ENTITY_SPECS[node.name]
      if spec then
        valid_units[#valid_units + 1] = unit
        node.force_index = ent.force_index
        node.ug_partner = nil
        local sidx = ent.surface_index
        local smap = port_map[sidx]
        if not smap then
          smap = {}
          port_map[sidx] = smap
        end
        local ports
        if spec.role == "conductor" and spec.ports == ALL_4WAY_1X1_PORTS then
          -- Four-way tile shafts expose the same ports in every orientation.
          local key = 16 * grid.tile_key(grid.pos_to_tile(ent.position))
          ports = {key + NORTH, key + EAST, key + SOUTH, key + WEST}
        else
          ports = get_world_ports(ent, spec, node)
          for i = 1, #ports do
            local p = ports[i]
            ports[i] = 16 * grid.tile_key(p.tx, p.ty) + p.dir
          end
        end
        for i = 1, #ports do smap[ports[i]] = term_id(unit, i) end
        ports.surface_index = sidx
        node_ports[unit] = ports

        if spec.wake_radius then
          local wlist = windmills_by_surface[sidx]
          if not wlist then
            wlist = {}
            windmills_by_surface[sidx] = wlist
          end
          wlist[#wlist + 1] = unit
        elseif spec.role == "clutch" then
          clutches[unit] = node
        elseif spec.role == "underground" then
          local umap = ug_by_surface_tile[sidx]
          if not umap then
            umap = {}
            ug_by_surface_tile[sidx] = umap
          end
          local tx, ty = grid.pos_to_tile(ent.position)
          umap[grid.tile_key(tx, ty)] = unit
        end
      else
        destroy_node_renders(node)
        nodes[unit] = nil
      end
    else
      destroy_node_renders(node)
      nodes[unit] = nil
      mech.machine_state[unit] = nil
    end
  end

  table.sort(valid_units)

  -- A wake can cross at most one bucket edge per axis. Compare each pair
  -- once, only on its own surface, with the larger wheel's original radius.
  local bucket_size = math.max(ENTITY_SPECS["er-windmill"].wake_radius,
    ENTITY_SPECS["er-large-windmill"].wake_radius)
  for _, wlist in pairs(windmills_by_surface) do
    local buckets = {}
    for _, u in ipairs(wlist) do
      local n = nodes[u]
      n.in_wake = false
      local p = n.entity.position
      local r = ENTITY_SPECS[n.name].wake_radius
      local bx, by = math.floor(p.x / bucket_size), math.floor(p.y / bucket_size)
      for x = bx - 1, bx + 1 do
        for y = by - 1, by + 1 do
          local near = buckets[grid.tile_key(x, y)]
          if near then
            for i = 1, #near do
              local other = near[i]
              local dx, dy = p.x - other.x, p.y - other.y
              local limit = math.max(r, other.radius)
              if dx * dx + dy * dy < limit * limit then
                n.in_wake, other.node.in_wake = true, true
              end
            end
          end
        end
      end
      local key = grid.tile_key(bx, by)
      local bucket = buckets[key] or {}
      buckets[key] = bucket
      bucket[#bucket + 1] = {x = p.x, y = p.y, node = n, radius = r}
    end
  end

  -- Pair facing er-underground-shaft mouths up to max_span = 6 tiles along tunnel axis
  local ug_pairs = {}
  for _, unit in ipairs(valid_units) do
    local node = nodes[unit]
    if node.name == "er-underground-shaft" and not node.ug_partner then
      local ent = node.entity
      local sidx = ent.surface_index
      local umap = ug_by_surface_tile[sidx]
      local dir = grid.snap_cardinal(ent.direction)
      local tunnel_dir = grid.opposite(dir)
      local tx, ty = grid.pos_to_tile(ent.position)
      local max_span = ENTITY_SPECS["er-underground-shaft"].max_span or 6
      for dist = 1, max_span do
        local sx, sy = grid.step_tile(tx, ty, tunnel_dir, dist)
        local cand_u = umap and umap[grid.tile_key(sx, sy)]
        if cand_u and cand_u ~= unit then
          local cnode = nodes[cand_u]
          if cnode and cnode.entity.force_index == ent.force_index then
            local cdir = grid.snap_cardinal(cnode.entity.direction)
            if cdir == tunnel_dir and not cnode.ug_partner then
              node.ug_partner = cand_u
              cnode.ug_partner = unit
              ug_pairs[#ug_pairs + 1] = { u1 = unit, u2 = cand_u }
              break
            elseif cdir == dir then
              -- Same-direction underground shaft blocks line-of-sight just like vanilla pipes
              break
            end
          end
        end
      end
    end
  end

  -- Build terminal graph:
  -- Non-gearbox entity `u` has 1 internal vertex `T(u) = u * 4`.
  -- Gearbox `u` has 2 distinct vertices: `T_in(u) = u * 4 + 1` (port 1) and `T_out(u) = u * 4 + 2` (port 2),
  -- allowing back-to-back gearboxes [GB1]->[GB2] with 0 intermediate shaft tiles!
  local all_terms = {}
  local term_owner = {}
  local rigid_adj = {}

  local function ensure_term(tid, owner_unit)
    if not rigid_adj[tid] then
      rigid_adj[tid] = {}
      term_owner[tid] = owner_unit
      all_terms[#all_terms + 1] = tid
    end
  end

  local function add_rigid_edge(t1, t2)
    if t1 == t2 then return end
    rigid_adj[t1][#rigid_adj[t1] + 1] = t2
    rigid_adj[t2][#rigid_adj[t2] + 1] = t1
  end

  for _, unit in ipairs(valid_units) do
    local node = nodes[unit]
    if node.name == "er-gearbox" then
      ensure_term(unit * 4 + 1, unit)
      ensure_term(unit * 4 + 2, unit)
    else
      ensure_term(unit * 4, unit)
    end
  end

  -- Connect facing tile ports + update er-shaft 16-masks simultaneously
  for _, unit in ipairs(valid_units) do
    local node = nodes[unit]
    local ent = node.entity
    local ports = node_ports[unit]
    local smap = port_map[ports.surface_index]
    local shaft_mask = 0

    for i = 1, #ports do
      local key = ports[i]
      local dir = key % 16
      local other_term = smap[key + opposite_step[dir]]
      local other = other_term and term_owner[other_term]
      if other and other ~= unit and nodes[other].force_index == node.force_index then
        shaft_mask = shaft_mask + (MASK_BIT[dir] or 0)
        -- Both ports see the seam. The edge helper already adds both directions.
        if unit < other then add_rigid_edge(term_id(unit, i), other_term) end
      end
    end

    if node.name == "er-shaft" then
      node.shaft_mask = shaft_mask
      ent.graphics_variation = shaft_mask + 1
      sync_node_rotor(node, "er-shaft-rotor-" .. shaft_mask, node.anim_speed or 0, nil, tick)
    end
  end

  -- Add paired underground shaft rigid edges
  for i = 1, #ug_pairs do
    local p = ug_pairs[i]
    add_rigid_edge(term_id(p.u1, 1), term_id(p.u2, 1))
  end

  -- Terms were appended in ascending unit and port order.

  -- Stage 1 BFS: Rigid Sub-Shafts
  local subshafts = {}
  local term_to_sub = {}
  local next_sub_id = 1

  for _, start_t in ipairs(all_terms) do
    if not term_to_sub[start_t] then
      local sid = next_sub_id
      next_sub_id = next_sub_id + 1
      local sub = {
        id = sid,
        units = {},
        shaft_count = 0,
        ug_half_count = 0,
        drag_nm = 0,
        rho = 1.0,
        gear_hops = 0,
        rpm = 0,
        anim_speed = 0,
        anim_offset = 0
      }

      local q = { start_t }
      local qh = 1
      term_to_sub[start_t] = sid

      while qh <= #q do
        local cur_t = q[qh]
        qh = qh + 1
        local u = term_owner[cur_t]
        local n = nodes[u]
        -- Every non-gearbox has exactly one vertex, visited once by the BFS.
        if n and n.name ~= "er-gearbox" then
          sub.units[#sub.units + 1] = u
          n.sub_id = sid
          local sp = ENTITY_SPECS[n.name]
          if sp.role == "conductor" then
            sub.shaft_count = sub.shaft_count + 1
            sub.drag_nm = sub.drag_nm + (sp.drag_nm or energy.SHAFT_DRAG_NM)
          elseif sp.role == "underground" and n.ug_partner then
            sub.ug_half_count = sub.ug_half_count + 1
          end
        end

        local nbrs = rigid_adj[cur_t]
        for i = 1, #nbrs do
          local nt = nbrs[i]
          if not term_to_sub[nt] then
            term_to_sub[nt] = sid
            q[#q + 1] = nt
          end
        end
      end

      sub.drag_nm = sub.drag_nm + (sub.ug_half_count * 0.5) * energy.UG_SHAFT_DRAG_NM
      table.sort(sub.units)
      -- Seed initial visual phase from first existing node on this sub-shaft for seamless continuity
      for i = 1, #sub.units do
        local prev = prev_node_anim[sub.units[i]]
        if prev then
          sub.anim_speed = prev.speed
          sub.anim_offset = prev.offset
          break
        end
      end

      subshafts[sid] = sub
    end
  end

  -- Build Gearbox ratio edges between Sub-Shafts
  local gear_adj = {}
  for sid in pairs(subshafts) do gear_adj[sid] = {} end

  for _, unit in ipairs(valid_units) do
    local node = nodes[unit]
    if node.name == "er-gearbox" then
      local s_in = term_to_sub[unit * 4 + 1]
      local s_out = term_to_sub[unit * 4 + 2]
      node.sub_in = s_in
      node.sub_out = s_out
      node.sub_id = s_in
      local mode = node.gear_ratio_mode or "torque_2_1"
      local r = (mode == "speed_1_2") and 2.0 or 0.5 -- w_out / w_in
      if s_in and s_out then
        gear_adj[s_in][#gear_adj[s_in] + 1] = { to = s_out, ratio = r, gb_unit = unit }
        gear_adj[s_out][#gear_adj[s_out] + 1] = { to = s_in, ratio = 1.0 / r, gb_unit = unit }
      end
    end
  end

  -- Stage 2 BFS: Connected Mechanical Components across Gearboxes
  local networks = {}
  local node_to_net = {}
  local sub_to_net = {}
  local next_net_id = 1

  -- A component's arbitrary first unit may be an unused spur. Anchor mesh
  -- distances at a mover, with physical position resolving multiple choices.
  local anchors = {}
  for sid = 1, next_sub_id - 1 do
    if #gear_adj[sid] > 0 then
      local source_key, wheel_key
      for _, unit in ipairs(subshafts[sid].units) do
        local n = nodes[unit]
        if n.role == "source" or n.role == "flywheel" then
          local p = n.entity.position
          local key = grid.tile_key(math.floor(p.x), math.floor(p.y))
          if n.role == "source" and n.kind ~= "megacore_source" then
            source_key = math.min(source_key or key, key)
          elseif n.role == "flywheel" then
            wheel_key = math.min(wheel_key or key, key)
          end
        end
      end
      if source_key or wheel_key then
        anchors[#anchors + 1] = {sid = sid, key = source_key or wheel_key, powered = source_key ~= nil}
      end
    end
  end
  table.sort(anchors, function(a, b)
    if a.powered ~= b.powered then return a.powered end
    if a.key ~= b.key then return a.key < b.key end
    return a.sid < b.sid
  end)
  for seed = 1, #anchors + next_sub_id - 1 do
    local sid = anchors[seed] and anchors[seed].sid or (seed - #anchors)
    if not sub_to_net[sid] then
      local nid = next_net_id
      next_net_id = next_net_id + 1

      local net = {
        id = nid,
        subshafts = {},
        nodes = {},
        node_seen = {},
        sources = {},
        flywheels = {},
        generators = {},
        consumers = {},
        inserters = {},
        turrets = {},
        gearboxes = {},
        gear_conflict = false,
        conflict_gearboxes = {},
        -- Live solved telemetry
        nom_root_rpm = 0,
        root_rpm = 0,
        speed_alpha = 0,
        tau_raw = 0,
        tau_loss = 0,
        tau_avail = 0,
        tau_demand = 0,
        flywheel_tau = 0,
        flywheel_joules = 0,
        flywheel_capacity_j = 0,
        -- Shared shaft telemetry for the power system, operator displays and tests
        available_rpm = 0,
        active_count = 0,
        ready_count = 0,
        consumer_count = 0,
        potential_steam_rpm = 0
      }

      subshafts[sid].rho = 1.0
      subshafts[sid].gear_hops = 0
      sub_to_net[sid] = nid
      local q = { sid }
      local qh = 1

      while qh <= #q do
        local cur_s = q[qh]
        qh = qh + 1
        local sub = subshafts[cur_s]
        net.subshafts[#net.subshafts + 1] = cur_s

        for i = 1, #sub.units do
          local u = sub.units[i]
          if not net.node_seen[u] then
            net.node_seen[u] = true
            net.nodes[#net.nodes + 1] = u
            node_to_net[u] = nid
            local sp = ENTITY_SPECS[nodes[u].name]
            if sp.role == "source" then
              net.sources[#net.sources + 1] = u
            elseif sp.role == "flywheel" then
              net.flywheels[#net.flywheels + 1] = u
            elseif sp.role == "generator" then
              net.generators[#net.generators + 1] = u
            elseif sp.role == "consumer" then
              net.consumers[#net.consumers + 1] = u
            elseif sp.role == "inserter" then
              net.inserters[#net.inserters + 1] = u
            elseif sp.role == "turret" then
              net.turrets[#net.turrets + 1] = u
            end
          end
        end

        local edges = gear_adj[cur_s]
        for i = 1, #edges do
          local e = edges[i]
          local gbu = e.gb_unit
          if not net.node_seen[gbu] then
            net.node_seen[gbu] = true
            net.nodes[#net.nodes + 1] = gbu
            net.gearboxes[#net.gearboxes + 1] = gbu
            node_to_net[gbu] = nid
          end
          local expected_rho = sub.rho * e.ratio
          local next_hops = math.min(16, sub.gear_hops + 1)
          if not sub_to_net[e.to] then
            sub_to_net[e.to] = nid
            subshafts[e.to].rho = expected_rho
            subshafts[e.to].gear_hops = next_hops
            q[#q + 1] = e.to
          else
            local existing_rho = subshafts[e.to].rho
            if math.abs(existing_rho - expected_rho) > 1e-5 * math.max(math.abs(existing_rho), math.abs(expected_rho)) then
              net.gear_conflict = true
              net.conflict_gearboxes[gbu] = true
            elseif next_hops < subshafts[e.to].gear_hops then
              subshafts[e.to].gear_hops = next_hops
            end
          end
        end
      end

      net.node_seen = nil
      table.sort(net.nodes)
      table.sort(net.sources)
      table.sort(net.flywheels)
      table.sort(net.generators)
      table.sort(net.consumers)
      table.sort(net.inserters)
      table.sort(net.turrets)
      table.sort(net.gearboxes)
      net.consumer_count = #net.consumers
      if #net.nodes > 0 then
        net.surface_index = nodes[net.nodes[1]].entity.surface_index
      end

      networks[nid] = net
    end
  end

  mech.subshafts = subshafts
  mech.clutches = clutches
  mech.networks = networks
  mech.node_to_net = node_to_net
  mech.next_net_id = next_net_id
  mech.dirty = false
end

-- ============================================================================
-- Main Rigid-Shaft Simulation Step
-- ============================================================================

-- The registry reports destruction, but other scripts may reassign a single
-- entity without an event. Test every force each solve. If a native handle
-- expired before its destruction event, fall back to the validating rebuild.
local function forces_unchanged(nodes)
  for _, node in pairs(nodes) do
    if node.entity.force_index ~= node.force_index then return false end
  end
  return true
end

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
  local eval_dt_sec = (sim_dt_sec > 0) and sim_dt_sec or (math.max(1, dt_ticks or 15) / 60.0)

  -- 1. Check dynamic force changes & clutch state transitions
  local to_check = nodes
  if not mech.dirty and mech.clutches then
    local valid, same = pcall(forces_unchanged, nodes)
    if valid and same then
      to_check = mech.clutches
    else
      mech.dirty = true
    end
  end
  for _, node in pairs(to_check) do
    local ent = node.entity
    if ent and ent.valid then
      if node.force_index ~= ent.force_index then
        node.force_index = ent.force_index
        mech.dirty = true
      end
      if node.name == "er-clutch" then
        local engaged = is_clutch_engaged(ent, node)
        show_clutch_state(node, engaged)
        if engaged ~= node.last_engaged then
          node.last_engaged = engaged
          mech.dirty = true
        end
        ent.custom_status = {
          diode = engaged and defines.entity_status_diode.green or defines.entity_status_diode.red,
          label = { engaged and "er-status.clutch-engaged" or "er-status.clutch-disengaged" }
        }
      end
    else
      mech.dirty = true
    end
  end

  if mech.dirty or not mech.subshafts or not mech.clutches then
    rebuild_networks(tick)
  end

  local subshafts = mech.subshafts
  local networks = mech.networks
  local seg_records = mech.inserter_segments
  if not seg_records then
    seg_records = {}
    mech.inserter_segments = seg_records
  end


  local pneumatic = bus.modules.pneumatic
  local milestones = bus.modules.milestones
  local rpm_cap = energy.get_rpm_cap()
  local active_seg_seen = {}
  local motion_phase = math.floor(tick / math.max(1, dt_ticks or 15))

  -- Components are densely numbered, in deterministic traversal order.
  for nid = 1, #networks do
    local net = networks[nid]

    -- Handle Parallel Gear Ratio Conflict Deterministically
    if net.gear_conflict then
      net.nom_root_rpm = 0
      net.root_rpm = 0
      net.speed_alpha = 0
      net.available_rpm = 0
      net.active_count = 0
      net.ready_count = 0
      for i = 1, #net.subshafts do
        subshafts[net.subshafts[i]].rpm = 0
      end
      for i = 1, #net.consumers do
        local u = net.consumers[i]
        local n = nodes[u]
        local sp = n and ENTITY_SPECS[n.name]
        if n and n.entity.valid and sp then
          local ms = mech.machine_state[u] or {}
          mech.machine_state[u] = ms
          ms.rpm, ms.active, ms.ready, ms.reason = 0, false, false, "Gear ratio conflict"
          ms.applied_bonus, ms.paused, ms.slow_credit = nil, nil, nil
          if sp.kind == "crafter" or sp.kind == "drill" or sp.kind == "lab" then
            n.entity.disabled_by_script = true
            n.entity.local_effect = nil
            show_stall(n.entity, nil, true)
          end
        end
      end
      for i = 1, #net.generators do
        nodes[net.generators[i]].gen_allocated_rpm = 0
      end
      for i = 1, #net.inserters do
        local ins = nodes[net.inserters[i]].entity
        if ins and ins.valid then ins.clear_fluid_segment_fluid(1) end
      end
      for i = 1, #net.turrets do
        local tur = nodes[net.turrets[i]].entity
        if tur and tur.valid then tur.energy = 0 end
      end
      for i = 1, #net.nodes do
        local n = nodes[net.nodes[i]]
        if n then
          n.sub_rpm = 0
          n.last_rpm_out = 0
          n.last_tau_out = 0
          n.last_delta_rpm = 0
          n.last_delta_w = 0
          if n.name == "er-combustion-engine" and n.entity and n.entity.valid then
            n.entity.disabled_by_script = true
            show_stall(n.entity, nil, true)
          end
          if n.rotor_render and n.rotor_render.valid then
            sync_node_rotor(n, n.anim_name, 0, nil, tick)
          end
        end
      end
    else
      -- ----------------------------------------------------------------------
      -- Normal Component Solve:
      -- Step A: Survey active loads (Consumers, Inserter Segments, Turrets, Generators)
      -- Track ideal lossless referred load per sub-shaft so drive & load on the SAME
      -- rigid sub-shaft couple at 100% without paying phantom cross-gearbox losses!
      -- ----------------------------------------------------------------------
      local prelim_drag_ref = 0
      for i = 1, #net.subshafts do
        local sub = subshafts[net.subshafts[i]]
        sub.work_ideal, sub.drive_ideal = 0, 0
        sub.mesh_eff = sub.mesh_eff or GEAR_EFF ^ (sub.gear_hops or 0)
        prelim_drag_ref = prelim_drag_ref + (sub.drag_nm * sub.rho) / sub.mesh_eff
      end

      local ready_count, first_ready = 0, nil

      for i = 1, #net.consumers do
        local u = net.consumers[i]
        local n = nodes[u]
        local ent = n and n.entity
        local sp = n and ENTITY_SPECS[n.name]
        if ent and ent.valid and sp then
          local ready, reason = check_consumer_ready(ent, sp.kind)
          local ms = mech.machine_state[u]
          if not ms then
            ms = {}
            mech.machine_state[u] = ms
          end
          ms.ready = ready
          ms.reason = reason
          ms.module_speed = 0
          if ready then
            ready_count = ready_count + 1
            first_ready = first_ready or u
            local sub = subshafts[n.sub_id]
            local m_tau = 1.0
            if sp.kind == "blower" then
              m_tau = math.max(0.2, 1.0 + (ent.consumption_bonus or 0))
            else
              local inv = ent.get_module_inventory()
              if inv and not inv.is_empty() then
                local fx = fmods.get_effects(ent, u)
                ms.module_speed = fx.speed or 0
                local er_cons = 0.40 * (fx.by_name["er-mod-high-speed-bearing"] or 0)
                  + 0.50 * (fx.by_name["er-mod-carbide-tooling"] or 0)
                  - 0.30 * (fx.by_name["er-mod-thermal-insulation"] or 0)
                  + 0.30 * (fx.by_name["er-mod-catalyst-bed"] or 0)
                m_tau = math.max(0.2, 1.0 + er_cons)
              end
            end
            local base_tau = sp.tau or 15.0
            if sp.kind == "megacore" and n.dynamic_tau ~= nil then
              base_tau = n.dynamic_tau
            end
            sub.work_ideal = sub.work_ideal + base_tau * m_tau * sub.rho
          end
        end
      end

      -- Group pass-through inserters by C++ fluid_segment_id & meter actual swing Joules
      local net_segs = {}
      local net_seg_list = {}
      local tau_inserters_ref = 0
      local has_unprimed_inserters = false

      for i = 1, #net.inserters do
        local u = net.inserters[i]
        local n = nodes[u]
        local ent = n and n.entity
        if ent and ent.valid then
          local seg_id = ent.get_fluid_segment_id(1)
          if seg_id then
            active_seg_seen[seg_id] = true
            local srec = net_segs[seg_id]
            if not srec then
              local persisted = seg_records[seg_id]
              if not persisted then
                persisted = { last_filled_amt = 0, last_temp = 0, last_tau = 0 }
                seg_records[seg_id] = persisted
              end
              srec = {
                seg_id = seg_id,
                anchor = ent,
                sub_id = n.sub_id,
                count = 0,
                persisted = persisted
              }
              net_segs[seg_id] = srec
              net_seg_list[#net_seg_list + 1] = srec
            end
            srec.count = srec.count + 1
          end
        end
      end

      for i = 1, #net_seg_list do
        local srec = net_seg_list[i]
        local p = srec.persisted
        -- A changed segment volume is not a swing. Start a fresh meter
        -- rather than charging the surviving arms for removed fluid boxes.
        if p.members and p.members ~= srec.count then
          p.last_filled_amt, p.last_tau = 0, 0
        end
        p.members = srec.count
        local sub = subshafts[srec.sub_id]
        local eff_pow = sub.mesh_eff
        local seg_tau = p.last_tau or 0

        if sim_dt_sec > 0 then
          if (p.last_filled_amt or 0) > 0 then
            local f = srec.anchor.get_fluid_segment_fluid(1)
            local cur_amt = (f and f.name == "er-mech-drive") and f.amount or 0
            local used_amt = math.max(0, p.last_filled_amt - cur_amt)
            local used_j = used_amt * math.max(1.0, p.last_temp or 60.0) * 1000.0
            local used_w = used_j / sim_dt_sec
            -- The native segment accounts for joules at the previous shaft
            -- speed. Referring these watts to 60 RPM bills twice at 120 RPM.
            local sampled_rpm = p.last_shaft_rpm or p.last_temp or BASE_RPM
            seg_tau = used_w / (KAPPA * math.max(0.25, sampled_rpm))
            p.last_tau = seg_tau
          else
            seg_tau = 0
            p.last_tau = 0
            has_unprimed_inserters = true
          end
        elseif (p.last_filled_amt or 0) <= 0 then
          has_unprimed_inserters = true
        end

        srec.tau_local = seg_tau
        sub.work_ideal = sub.work_ideal + seg_tau * sub.rho
        tau_inserters_ref = tau_inserters_ref + (seg_tau * sub.rho) / eff_pow
      end

      -- Survey shaft-powered mechanical turrets needing capacitor top-up
      local active_turrets = {}
      for i = 1, #net.turrets do
        local u = net.turrets[i]
        local n = nodes[u]
        local ent = n and n.entity
        local sp = n and ENTITY_SPECS[n.name]
        if ent and ent.valid and sp then
          local cap = ent.electric_buffer_size or 0
          local deficit_j = math.max(0, cap - (ent.energy or 0))
          if deficit_j > 100.0 then
            local sub = subshafts[n.sub_id]
            local max_tau = sp.tau or 8.0
            local req_tau = math.min(max_tau, (deficit_j / eval_dt_sec) / (KAPPA * BASE_RPM))
            active_turrets[#active_turrets + 1] = { node = n, tau = req_tau, cap = cap }
            sub.work_ideal = sub.work_ideal + req_tau * sub.rho
          end
        end
      end

      -- Survey Flywheels (module-scaled kinetic capacity & torque rate along real shaft connections!)
      local fw_total_j = 0
      local fw_cap_j = 0
      local fw_max_dis_sum_nm = 0
      local fw_needs_charge = false
      for i = 1, #net.flywheels do
        local f_unit = net.flywheels[i]
        local fn = nodes[f_unit]
        if fn and fn.entity.valid then
          local fx = fmods.get_effects(fn.entity, f_unit)
          local m_cap = math.max(0.5, 1.0 + math.max(0, fx.speed or 0))
          local m_rate = math.max(0.5, 1.0 + (fx.speed or 0))
          local m_bleed = math.max(0.2, 1.0 + math.min(0, fx.consumption or 0))
          local max_j = FLYWHEEL_MAX_JOULES * m_cap
          fn.max_joules = max_j
          fn.max_chg_nm = FLYWHEEL_MAX_CHG_NM * m_rate
          fn.max_dis_nm = FLYWHEEL_MAX_DIS_NM * m_rate
          fw_cap_j = fw_cap_j + max_j
          fw_max_dis_sum_nm = fw_max_dis_sum_nm + fn.max_dis_nm
          -- 1st-Law kinetic energy conservation: if bearings are removed while charged above new `max_j`,
          -- do NOT destroy stored Joules — block further charging (`sj >= max_j`) and let excess discharge!
          if sim_dt_sec > 0 then
            fn.last_delta_rpm = 0
            fn.last_delta_w = 0
            fn.discharge_offer = nil
            -- Passive bearing bleed when spinning
            if (fn.stored_joules or 0) > 0 then
              fn.stored_joules = math.max(0, fn.stored_joules - (FLYWHEEL_BLEED_W * m_bleed) * sim_dt_sec)
            end
          end
          -- A same-tick refresh reuses the initial energy offer. The live
          -- meter below still reports the post-discharge balance.
          local sj = fn.discharge_offer or fn.stored_joules or 0
          fw_total_j = fw_total_j + sj
          if sj < max_j - 500.0 then
            fw_needs_charge = true
          end
        end
      end

      -- Any electrical demand can wake a metered source. The torque solve
      -- below still accounts for each generator at its local shaft speed.
      local generator_demand = false
      for i = 1, #net.generators do
        local gn = nodes[net.generators[i]]
        if gn and gn.entity.valid and (gn.gen_demand_rpm or 0) > 0 then
          generator_demand = true
          break
        end
      end

      local has_active_work = (ready_count > 0)
        or (tau_inserters_ref > 1e-4)
        or has_unprimed_inserters
        or (#active_turrets > 0)
        or generator_demand
        or ( sim_dt_sec > 0 and fw_needs_charge )

      -- ----------------------------------------------------------------------
      -- Step B: Evaluate Prime Movers (continuous natural + metered fuel/steam/electric)
      -- ----------------------------------------------------------------------
      local tau_raw_ref = 0
      local weighted_rpm_num = 0
      local pot_steam_w = 0
      local metered_sources = {}
      local rated_torque_ref = 0

      for i = 1, #net.sources do
        local u = net.sources[i]
        local n = nodes[u]
        local ent = n and n.entity
        local sp = n and ENTITY_SPECS[n.name]
        if ent and ent.valid and sp then
          local sub = subshafts[n.sub_id]
          local eff_pow = sub.mesh_eff
          local src_rpm0 = sp.rpm0
          local src_tau = 0

          if sp.kind == "waterwheel" then
            src_tau = sp.tau
            n.last_rpm_out = src_rpm0
            n.last_tau_out = src_tau

          elseif sp.kind == "hand_crank" then
            if tick < (n.crank_until_tick or 0) then
              src_tau = sp.tau
              n.last_rpm_out = src_rpm0
              n.last_tau_out = src_tau
            else
              n.last_rpm_out = 0
              n.last_tau_out = 0
            end

          elseif sp.kind == "windmill" or sp.kind == "large_windmill" then
            local wake_mult = n.in_wake and 0.50 or 1.0
            local m_wind = 1.0
            if sp.kind == "large_windmill" then
              local fx = fmods.get_effects(ent, u)
              m_wind = math.max(0.5, 1.0 + 0.5 * (fx.speed or 0))
            end
            local base_tau = sp.tau * wake_mult * m_wind
            local air_tau = 0
            if pneumatic and pneumatic.get_wind_coupling_boost then
              local _, gain_w = pneumatic.get_wind_coupling_boost(ent)
              if (gain_w or 0) > 0.1 then
                -- Strictly bounded by sum_w P_wind_gain <= 0.525 * P_blower_in (< 1.0, zero perpetual motion!)
                air_tau = gain_w / (KAPPA * src_rpm0)
              end
            elseif pneumatic and pneumatic.get_entity_airflow then
              local air = pneumatic.get_entity_airflow(ent) or 0
              if air > 0.01 then
                local max_gain_w = 60000.0 * math.min(1.0, air)
                air_tau = max_gain_w / (KAPPA * src_rpm0)
              end
            end
            src_tau = base_tau + air_tau
            n.last_rpm_out = src_rpm0
            n.last_tau_out = src_tau

          elseif sp.kind == "megacore_source" then
            src_rpm0 = (n.ext_rpm0 and n.ext_rpm0 > 0) and n.ext_rpm0 or sp.rpm0
            src_tau = math.max(0, n.ext_tau or 0)
            n.last_rpm_out = (src_tau > 0) and src_rpm0 or 0
            n.last_tau_out = src_tau

          elseif sp.kind == "motor" then
            src_rpm0 = n.ext_rpm0 or sp.rpm0
            if n.ext_tau ~= nil and has_active_work and not ent.disabled_by_control_behavior then
              -- GUI solves may occur between samples. Cap the offer again so
              -- two solves cannot spend the same electric buffer.
              src_tau = math.min(n.ext_tau,
                energy.motor_electric_to_torque_nm(ent.energy / eval_dt_sec, src_rpm0))
              metered_sources[#metered_sources + 1] = {
                node = n, kind = sp.kind, rated_w = KAPPA * src_rpm0 * src_tau
              }
            end
            n.last_rpm_out = (src_tau > 0) and src_rpm0 or 0
            n.last_tau_out = src_tau

          elseif sp.kind == "steam" or sp.kind == "hp_turbine" then
            local f = ((ent.fluids_count or 0) >= 1) and ent.get_fluid(1) or nil
            local temp = f and f.name == "steam" and (f.temperature or 165.0) or 0
            local amt = f and f.name == "steam" and (f.amount or 0) or 0
            n.last_steam_temp = temp
            if amt > 0.001 and temp >= sp.min_temp then
              local delta_t = math.min(1200.0, temp) - STEAM_AMBIENT_TEMP
              local max_units = math.min(amt, sp.max_flow * eval_dt_sec)
              local pot_therm_w = (max_units / eval_dt_sec) * delta_t * STEAM_SPECIFIC_HEAT
              local pot_mech_w = pot_therm_w * sp.eff
              local pot_tau = math.min(sp.tau, pot_mech_w / (KAPPA * src_rpm0))
              n.potential_tau = pot_tau
              n.potential_rpm = pot_mech_w / energy.WATTS_PER_RPM
              pot_steam_w = pot_steam_w + pot_mech_w
              if has_active_work and pot_tau > 0 then
                src_tau = pot_tau
                metered_sources[#metered_sources + 1] = {
                  node = n, kind = sp.kind, delta_t = delta_t, eff = sp.eff,
                  rated_w = KAPPA * src_rpm0 * src_tau
                }
              else
                n.last_rpm_out = 0
                n.last_tau_out = 0
                n.last_steam_rate = 0
              end
            else
              n.potential_tau = 0
              n.potential_rpm = 0
              n.last_rpm_out = 0
              n.last_tau_out = 0
              n.last_steam_rate = 0
            end

          elseif sp.kind == "combustion" then
            local avail_fuel_j = peek_combustion_joules(ent)
            if avail_fuel_j > 100.0 then
              local max_mech_j = avail_fuel_j * energy.COMBUSTION_ENGINE_EFFICIENCY
              local max_mech_w = max_mech_j / eval_dt_sec
              local pot_tau = math.min(sp.tau, max_mech_w / (KAPPA * src_rpm0))
              n.potential_tau = pot_tau
              if has_active_work and pot_tau > 0 then
                src_tau = pot_tau
                metered_sources[#metered_sources + 1] = {
                  node = n, kind = "combustion", eff = energy.COMBUSTION_ENGINE_EFFICIENCY,
                  rated_w = KAPPA * src_rpm0 * src_tau
                }
              else
                n.last_rpm_out = 0
                n.last_tau_out = 0
                ent.disabled_by_script = true
                ent.custom_status = {
                  diode = defines.entity_status_diode.yellow,
                  label = { "er-drive.idle" }
                }
              end
            else
              n.potential_tau = 0
              n.last_rpm_out = 0
              n.last_tau_out = 0
              ent.disabled_by_script = true
              ent.custom_status = {
                diode = defines.entity_status_diode.red,
                label = { "entity-status.no-fuel" }
              }
            end
          end

          if src_tau > 0 then
            local t_ideal = src_tau * sub.rho
            sub.drive_ideal = sub.drive_ideal + t_ideal
            tau_raw_ref = tau_raw_ref + t_ideal * eff_pow
            -- Sum rated watts before applying mesh losses. Mixing different
            -- speeds must not spend a slow source at a faster source's RPM.
            rated_torque_ref = rated_torque_ref + t_ideal
            weighted_rpm_num = weighted_rpm_num + src_tau * src_rpm0
          end
        end
      end


      local nom_root_rpm = (rated_torque_ref > 0) and (weighted_rpm_num / rated_torque_ref) or 0
      -- If no prime movers are active, coasting flywheels set nominal root speed from stored kinetic energy!
      if nom_root_rpm <= 0 and fw_total_j > 100.0 then
        for i = 1, #net.flywheels do
          local fn = nodes[net.flywheels[i]]
          local sub = fn and subshafts[fn.sub_id]
          local offer = fn and (fn.discharge_offer or fn.stored_joules) or 0
          if sub and offer > 100.0 then
            local max_j = fn.max_joules or FLYWHEEL_MAX_JOULES
            local fw_local_rpm = FLYWHEEL_REF_RPM * math.sqrt(math.min(1.0, offer / max_j))
            nom_root_rpm = math.max(nom_root_rpm, fw_local_rpm / sub.rho)
          end
        end
      end

      local prelim_avail_ref = math.max(0, tau_raw_ref - prelim_drag_ref)

      -- Convert generator electric demand into referred torque at current nominal sub-shaft speed
      local gen_entries = {}
      for i = 1, #net.generators do
        local u = net.generators[i]
        local gn = nodes[u]
        if gn and gn.entity.valid then
          local sub = subshafts[gn.sub_id]
          local eff_pow = sub.mesh_eff
          local gen_tau_cap = gn.gen_max_tau or 150.0
          local g_tau = 0
          if (gn.gen_demand_tau_override or 0) > 0 then
            g_tau = math.min(gen_tau_cap, gn.gen_demand_tau_override)
          elseif (gn.gen_demand_rpm or 0) > 0 and nom_root_rpm > 0.5 then
            local req_mech_w = gn.gen_demand_rpm * energy.WATTS_PER_RPM
            local est_local_rpm = math.max(15.0, nom_root_rpm * sub.rho)
            local max_drive_ref = prelim_avail_ref + ((fw_total_j > 100.0) and (math.max(FLYWHEEL_MAX_DIS_NM, fw_max_dis_sum_nm) * sub.rho) or 0)
            local gov_cap_local = (max_drive_ref > 0) and (0.85 * max_drive_ref * eff_pow / sub.rho) or 0
            g_tau = math.min(gen_tau_cap, gov_cap_local, req_mech_w / (KAPPA * est_local_rpm))
          end
          if g_tau > 0 then
            sub.work_ideal = sub.work_ideal + g_tau * sub.rho
            gen_entries[#gen_entries + 1] = { node = gn, sub = sub, tau_local = g_tau }
          else
            gn.gen_allocated_rpm = 0
            gn.gen_allocated_tau = 0
          end
        end
      end

      -- Net-flow sub-shaft gearbox loss accounting:
      -- Drive torque consumed on the SAME rigid sub-shaft pays 0 gearbox mesh loss;
      -- only net cross-subshaft exported/imported torque pays GEAR_EFF ^ gear_hops!
      tau_raw_ref = 0
      local tau_loss_ref = 0
      local tau_demand_ref = 0
      for i = 1, #net.subshafts do
        local sid = net.subshafts[i]
        local sub = subshafts[sid]
        local eff_pow = sub.mesh_eff
        local d_s = sub.drive_ideal
        local drag_s = sub.drag_nm * sub.rho
        local work_s = sub.work_ideal

        local local_drag = math.min(d_s, drag_s)
        local rem_d = d_s - local_drag
        local rem_drag = drag_s - local_drag

        local local_work = math.min(rem_d, work_s)
        local exp_d = rem_d - local_work
        local imp_work = work_s - local_work

        tau_raw_ref = tau_raw_ref + local_drag + local_work + (exp_d * eff_pow)
        tau_loss_ref = tau_loss_ref + local_drag + (rem_drag / eff_pow)
        tau_demand_ref = tau_demand_ref + local_work + (imp_work / eff_pow)
      end
      local tau_avail_ref = math.max(0, tau_raw_ref - tau_loss_ref)

      -- ----------------------------------------------------------------------
      -- Step C: Flywheel Rotational Inertia Charge / Discharge (95% eff each way)
      -- ----------------------------------------------------------------------
      local fw_tau_delta_ref = 0 -- positive = supplying torque, negative = absorbing torque
      local coasting = false
      if #net.flywheels > 0 and nom_root_rpm > 0 then
        -- A second solve in the same tick must still see reserve torque.
        -- Use a normal interval for the rate limit but debit zero elapsed time.
        if sim_dt_sec > 0 or tau_avail_ref <= tau_demand_ref then
          if tau_avail_ref > tau_demand_ref then
            local surplus_ref = tau_avail_ref - tau_demand_ref
            for i = 1, #net.flywheels do
              if surplus_ref <= 1e-4 then break end
              local fn = nodes[net.flywheels[i]]
              local sub = fn and subshafts[fn.sub_id]
              if fn and fn.entity.valid and sub then
                local eff_pow = sub.mesh_eff
                local local_nom_rpm = nom_root_rpm * sub.rho
                local max_j = fn.max_joules or FLYWHEEL_MAX_JOULES
                local max_chg_nm = fn.max_chg_nm or FLYWHEEL_MAX_CHG_NM
                local target_j = max_j * math.min(1.0, (local_nom_rpm / FLYWHEEL_REF_RPM) ^ 2)
                local cur_j = fn.stored_joules or 0
                if target_j > cur_j + 10.0 then
                  local room_j = target_j - cur_j
                  local max_tau_local = math.min(
                    max_chg_nm,
                    room_j / (FW_EFF * KAPPA * math.max(1.0, local_nom_rpm) * sim_dt_sec)
                  )
                  local max_tau_ref = (max_tau_local * sub.rho) / eff_pow
                  local take_ref = math.min(surplus_ref, max_tau_ref)
                  if take_ref > 1e-4 then
                    local mech_in_w = KAPPA * nom_root_rpm * take_ref * eff_pow
                    local added_j = mech_in_w * FW_EFF * sim_dt_sec
                    fn.stored_joules = math.min(max_j, cur_j + added_j)
                    fn.last_delta_w = -mech_in_w
                    fn.last_delta_rpm = -mech_in_w / energy.WATTS_PER_RPM
                    surplus_ref = surplus_ref - take_ref
                    fw_tau_delta_ref = fw_tau_delta_ref - take_ref
                  end
                end
              end
            end
          else
            -- Deficit (or pure coasting when tau_raw_ref == 0)
            local extra_loss = math.max(0, tau_loss_ref - tau_raw_ref)
            local deficit_ref = (tau_demand_ref - tau_avail_ref) + extra_loss
            if deficit_ref > 1e-4 then
              local supplied_ref = 0
              for i = 1, #net.flywheels do
                if deficit_ref <= 1e-4 then break end
                local fn = nodes[net.flywheels[i]]
                local sub = fn and subshafts[fn.sub_id]
                local cur_j = fn and (fn.discharge_offer or fn.stored_joules) or 0
                if fn and fn.entity.valid and sub and cur_j > 50.0 then
                  local eff_pow = sub.mesh_eff
                  local max_dis_nm = fn.max_dis_nm or FLYWHEEL_MAX_DIS_NM
                  local max_out_w = (cur_j * FW_EFF) / eval_dt_sec
                  local max_tau_ref_energy = (max_out_w * eff_pow) / (KAPPA * nom_root_rpm)
                  local max_tau_ref_cap = max_dis_nm * sub.rho * eff_pow
                  local give_ref = math.min(deficit_ref, max_tau_ref_energy, max_tau_ref_cap)
                  if give_ref > 1e-4 then
                    local delivered_w = (KAPPA * nom_root_rpm * give_ref) / eff_pow
                    if sim_dt_sec > 0 then
                      fn.discharge_offer = cur_j
                      fn.stored_joules = math.max(0, cur_j - (delivered_w / FW_EFF) * sim_dt_sec)
                      fn.last_delta_w = delivered_w
                      fn.last_delta_rpm = delivered_w / energy.WATTS_PER_RPM
                    end
                    deficit_ref = deficit_ref - give_ref
                    supplied_ref = supplied_ref + give_ref
                  end
                end
              end
              fw_tau_delta_ref = math.max(0, supplied_ref - extra_loss)
            end
            coasting = fw_total_j > 100 and deficit_ref <= 1e-4
          end
        end
      end

      -- Recompute total stored joules after step
      fw_total_j = 0
      fw_needs_charge = false
      for i = 1, #net.flywheels do
        local fn = nodes[net.flywheels[i]]
        local sj = (fn and fn.stored_joules) or 0
        local max_j = (fn and fn.max_joules) or FLYWHEEL_MAX_JOULES
        fw_total_j = fw_total_j + sj
        if sj < max_j - 500.0 then fw_needs_charge = true end
      end

      -- ----------------------------------------------------------------------
      -- Step D: Solve Shared Root RPM & Proportional Slowdown Factor `alpha`
      -- ----------------------------------------------------------------------
      local tau_drive_ref = math.max(0, tau_avail_ref + math.max(0, fw_tau_delta_ref))
      local alpha = 0
      if tau_demand_ref > 1e-6 then
        if tau_drive_ref > 0 and nom_root_rpm > 0 then
          alpha = math.min(1.0, tau_drive_ref / tau_demand_ref)
        else
          alpha = 0
        end
      else
        -- An unloaded wheel retains angular velocity even at zero net torque.
        if (tau_drive_ref > 0 or coasting) and nom_root_rpm > 0 then
          alpha = 1.0
        else
          alpha = 0
        end
      end

      local root_rpm = nom_root_rpm * alpha

      -- The load slows once: work = K * nominal RPM * alpha * load torque.
      -- Each mover offers its rated watts (already limited by fuel/charge).
      -- Applying alpha to the input RPM again would create work under overload.
      if sim_dt_sec > 0 and #metered_sources > 0 and root_rpm > 0 then
        local used_ref = tau_loss_ref + alpha * tau_demand_ref + math.max(0, -fw_tau_delta_ref)
        local util_frac = tau_raw_ref > 0 and math.min(1, used_ref / tau_raw_ref) or 0
        for i = 1, #metered_sources do
          local ms = metered_sources[i]
          local sn = ms.node
          local sent = sn.entity
          local local_rpm = root_rpm * subshafts[sn.sub_id].rho
          local mech_work_j = ms.rated_w * util_frac * sim_dt_sec
          local used_tau = mech_work_j / (KAPPA * local_rpm * sim_dt_sec)
          if ms.kind == "motor" then
            bus.modules.power.settle_motor(sent.unit_number, mech_work_j, sim_dt_sec, local_rpm)
            sn.last_rpm_out = mech_work_j > 0 and local_rpm or 0
            sn.last_tau_out = used_tau
          elseif ms.kind == "steam" or ms.kind == "hp_turbine" then
            local req_steam = (mech_work_j / ms.eff) / (ms.delta_t * STEAM_SPECIFIC_HEAT)
            if req_steam > 1e-5 then
              local rem = sent.remove_fluid(1, req_steam)
              local taken = (type(rem) == "table" and rem.amount) or (type(rem) == "number" and rem) or 0
              sn.last_steam_rate = taken / sim_dt_sec
            else
              sn.last_steam_rate = 0
            end
            sn.last_rpm_out = local_rpm
            sn.last_tau_out = used_tau
          elseif ms.kind == "combustion" then
            local req_fuel_j = mech_work_j / ms.eff
            consume_combustion_joules(sent, req_fuel_j)
            sn.last_rpm_out = local_rpm
            sn.last_tau_out = used_tau
            local burner = sent.burner
            local fuel_inv = (burner and burner.inventory) or sent.get_inventory(defines.inventory.fuel)
            local has_solid = (burner and (burner.remaining_burning_fuel or 0) > 0) or (fuel_inv and not fuel_inv.is_empty())
            if used_tau > 0.01 and has_solid then
              sent.disabled_by_script = false
              sent.custom_status = nil
            elseif used_tau > 0.01 then
              sent.disabled_by_script = true
              sent.custom_status = {
                diode = defines.entity_status_diode.green,
                label = { "entity-status.working" }
              }
            else
              sent.disabled_by_script = true
              sent.custom_status = {
                diode = defines.entity_status_diode.yellow,
                label = { "er-drive.idle" }
              }
            end
          end
        end
      elseif sim_dt_sec > 0 and #metered_sources > 0 then
        for i = 1, #metered_sources do
          local sn = metered_sources[i].node
          sn.last_rpm_out = 0
          sn.last_tau_out = 0
          sn.last_steam_rate = 0
          if metered_sources[i].kind == "motor" then
            bus.modules.power.settle_motor(sn.entity.unit_number, 0, sim_dt_sec, 0)
          elseif metered_sources[i].kind == "combustion" and sn.entity and sn.entity.valid then
            sn.entity.disabled_by_script = true
            sn.entity.custom_status = {
              diode = defines.entity_status_diode.yellow,
              label = { "er-drive.idle" }
            }
          end
        end
      end

      -- ----------------------------------------------------------------------
      -- Step E: Apply Sub-Shaft RPMs, Rotors, Consumers, Inserter Segments, Turrets & Generators
      -- ----------------------------------------------------------------------
      for i = 1, #net.subshafts do
        local sub = subshafts[net.subshafts[i]]
        sub.rpm = root_rpm * sub.rho
        local q_rpm = (sub.rpm >= 0.25) and (math.floor(sub.rpm * 2.0 + 0.5) * 0.5) or 0
        local s_new = math.min(2.2, (q_rpm / BASE_RPM) * BASE_ANIM_SPEED)
        local s_old = sub.anim_speed or 0
        local phi_old = sub.anim_offset or 0
        sub.anim_offset = ((tick * (s_old - s_new) + phi_old) % ROTOR_FRAMES + ROTOR_FRAMES) % ROTOR_FRAMES
        sub.anim_speed = s_new
      end

      shaft_motion.update(net, nodes, subshafts, ENTITY_SPECS, root_rpm, tick, motion_phase + nid)

      -- Apply allocated mechanical power to Generators (strictly energy-conserving!)
      for i = 1, #gen_entries do
        local ge = gen_entries[i]
        local local_rpm = ge.sub.rpm
        local actual_tau = ge.tau_local -- already slowed through ge.sub.rpm
        local absorbed_mech_w = KAPPA * local_rpm * actual_tau
        ge.node.gen_allocated_rpm = absorbed_mech_w / energy.WATTS_PER_RPM
        ge.node.gen_allocated_tau = actual_tau
      end

      -- Apply C++ fluid-segment refill/clear to Pass-Through Mechanical Inserter rows
      for i = 1, #net_seg_list do
        local srec = net_seg_list[i]
        local p = srec.persisted
        local local_rpm = subshafts[srec.sub_id].rpm
        local eff_rpm = energy.clamp_rpm(local_rpm, rpm_cap)
        if eff_rpm > 0.25 then
          local cap = srec.anchor.get_fluid_segment_capacity(1)
          local temp = math.max(1.0, math.min(240.0, eff_rpm))
          srec.anchor.set_fluid_segment_fluid(1, {
            name = "er-mech-drive",
            amount = cap,
            temperature = temp
          })
          p.last_filled_amt = cap
          p.last_temp = temp
          p.last_shaft_rpm = local_rpm
        else
          srec.anchor.clear_fluid_segment_fluid(1)
          p.last_filled_amt = 0
          p.last_temp = 0
          p.last_tau = 0
        end
      end

      -- Top up shaft-driven Mechanical Turrets (and drain shot buffer immediately on 0 RPM shaft cut!)
      for i = 1, #net.turrets do
        local tn = nodes[net.turrets[i]]
        if tn and tn.entity and tn.entity.valid then
          local t_rpm = subshafts[tn.sub_id] and subshafts[tn.sub_id].rpm or 0
          if t_rpm <= 0.25 then
            tn.entity.energy = 0
          end
        end
      end
      if sim_dt_sec > 0 then
        for i = 1, #active_turrets do
          local tr = active_turrets[i]
          local local_rpm = subshafts[tr.node.sub_id].rpm
          if local_rpm > 0.25 then
            local add_j = KAPPA * local_rpm * tr.tau * sim_dt_sec
            tr.node.entity.energy = math.min(tr.cap, (tr.node.entity.energy or 0) + add_j)
          end
        end
      end

      -- Apply rigid sub-shaft speed to Consumers (ZERO `-99.99%` local_effect leak!)
      local active_machines = 0

      for i = 1, #net.consumers do
        local u = net.consumers[i]
        local n = nodes[u]
        local ent = n and n.entity
        local sp = n and ENTITY_SPECS[n.name]
        if ent and ent.valid and sp then
          local ms = mech.machine_state[u]
          local local_rpm = energy.clamp_rpm(subshafts[n.sub_id].rpm, rpm_cap)
          ms.active = ms.ready and local_rpm > 0
          if sp.kind == "megacore" then
            -- Megacore speed & local_effect are exclusively owned by megastructure_cores.lua.
            -- Report live shaft RPM continuously so synergy scoring never flickers between crafts.
            ms.rpm = local_rpm
          else
            ms.rpm = ms.active and local_rpm or 0
          end
          if ms.active then
            active_machines = active_machines + 1
          end
          if sp.kind == "crafter" or sp.kind == "drill" or sp.kind == "lab" then
            apply_consumer_speed(ent, ms, local_rpm, sim_dt_sec)
          end
        end
      end

      -- Populate network telemetry summary
      net.nom_root_rpm = nom_root_rpm
      net.root_rpm = root_rpm
      net.speed_alpha = alpha
      net.tau_raw = tau_raw_ref
      net.tau_loss = tau_loss_ref
      net.tau_avail = tau_avail_ref
      net.tau_demand = tau_demand_ref
      net.flywheel_tau = fw_tau_delta_ref
      net.flywheel_joules = fw_total_j
      net.flywheel_capacity_j = fw_cap_j
      net.available_rpm = root_rpm
      net.active_count = active_machines
      net.ready_count = ready_count
      net.potential_steam_rpm = pot_steam_w / energy.WATTS_PER_RPM

      if milestones and milestones.trigger and active_machines >= 2 then
        local sample = nodes[first_ready]
        if sample and sample.entity.valid then
          milestones.trigger(sample.entity.force, "first_shared_mechanical_row")
        end
      end
    end
  end

  -- Prune stale inserter fluid segment cache entries
  for seg_id in pairs(seg_records) do
    if not active_seg_seen[seg_id] then
      seg_records[seg_id] = nil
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
  mech.inserter_segments = mech.inserter_segments or {}
  mech.dirty = true
end

function M.on_configuration_changed()
  local er = bus.storage.get()
  local mech = er.mechanical
  mech.inserter_segments = mech.inserter_segments or {}
  for unit, erec in pairs(er.entities) do
    local ent = erec and erec.entity
    if ent and ent.valid and ENTITY_SPECS[ent.name] and not mech.nodes[unit] then
      M.on_built(ent)
    end
  end
  for _, node in pairs(mech.nodes) do
    local spec = ENTITY_SPECS[node.name]
    if spec then
      node.role = spec.role
      node.kind = spec.kind
    end
  end
  mech.dirty = true
  rebuild_networks((game and game.tick) or 0)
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
    force_index = entity.force_index,
    manual_engaged = true,
    last_engaged = true,
    gear_ratio_mode = "torque_2_1",
    stored_joules = 0,
    gen_demand_rpm = 0,
    gen_allocated_rpm = 0,
    gen_allocated_tau = 0,
    last_rpm_out = 0,
    last_tau_out = 0,
    last_steam_rate = 0,
    potential_tau = 0,
    potential_rpm = 0,
    last_delta_rpm = 0,
    last_delta_w = 0,
    sub_rpm = 0,
    shaft_mask = 0
  }
  mech.nodes[unit] = node
  mech.dirty = true

  if spec.kind == "crafter" or spec.kind == "drill" or spec.kind == "lab" then
    entity.disabled_by_script = true
    entity.local_effect = nil
    local _, reason = check_consumer_ready(entity, spec.kind)
    show_stall(entity, reason, false)
  elseif spec.kind == "combustion" then
    entity.disabled_by_script = true
    entity.custom_status = {
      diode = defines.entity_status_diode.red,
      label = { "entity-status.no-fuel" }
    }
  elseif spec.kind == "turret" then
    entity.energy = 0
  end

  -- Immediate same-tick O(1) visual mask & rotor spawn for placed entity & adjacent er-shafts!
  local tick = (game and game.tick) or 0
  if entity.name == "er-shaft" then
    refresh_single_shaft_mask_immediate(node, tick)
  else
    local anim, nframes = resolve_node_rotor_anim(node, spec)
    if anim then
      sync_node_rotor(node, anim, 0, nil, tick, nframes)
    end
  end
  local erec = bus.storage.get().entities[unit]
  if erec and erec.bounds then
    refresh_perimeter_shafts_around_bounds(entity.surface_index, erec.bounds, tick)
  end
end

function M.on_removed(entity, unit_number, surface_index, registered_bounds)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if node then
    -- The registry retains the last footprint even when the native entity
    -- has already been destroyed. Avoid scanning every surviving shaft.
    local sidx = surface_index or (entity and entity.valid and entity.surface_index)
    local bounds = registered_bounds
    if entity and entity.valid then
      local x1, y1, x2, y2 = bus.grid.entity_tile_bounds(entity)
      bounds = { x1 = x1, y1 = y1, x2 = x2, y2 = y2 }
      if node.role == "inserter" then
        entity.clear_fluid(1)
      end
    end
    destroy_node_renders(node)
    mech.nodes[unit_number] = nil
    mech.machine_state[unit_number] = nil
    mech.node_to_net[unit_number] = nil
    mech.dirty = true

    -- Update neighbor shaft visual end-caps on the exact removal tick!
    if sidx and bounds then
      refresh_perimeter_shafts_around_bounds(sidx, bounds, (game and game.tick) or 0)
    else
      for _, other in pairs(mech.nodes) do
        if other.name == "er-shaft" then
          refresh_single_shaft_mask_immediate(other, (game and game.tick) or 0)
        end
      end
    end
  end
end

function M.on_rotated(entity, _prev_direction)
  if not (entity and entity.valid and entity.unit_number) then return end
  local spec = ENTITY_SPECS[entity.name]
  if spec then
    local mech = get_mech()
    mech.dirty = true
    local tick = (game and game.tick) or 0
    local node = mech.nodes[entity.unit_number]
    if node then
      local anim, nframes = resolve_node_rotor_anim(node, spec)
      if anim then
        sync_node_rotor(node, anim, node.anim_speed or 0, nil, tick, nframes)
      end
    end
    local erec = bus.storage.get().entities[entity.unit_number]
    if erec and erec.bounds then
      refresh_perimeter_shafts_around_bounds(entity.surface_index, erec.bounds, tick)
    end
  end
end

function M.on_controls_changed(entity)
  if entity and entity.valid and ENTITY_SPECS[entity.name] then
    get_mech().dirty = true
  end
end

M.on_flipped = M.on_controls_changed

function M.on_forces_merged()
  get_mech().dirty = true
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
  elseif sn.name == "er-gearbox" then
    dn.gear_ratio_mode = sn.gear_ratio_mode
    mech.dirty = true
  end
end

-- ============================================================================
-- Shaft telemetry, torque offers and demand
-- ============================================================================

function M.get_machine_rpm(unit_number)
  local mech = get_mech()
  local nid = mech.node_to_net[unit_number]
  local net = nid and mech.networks[nid]
  local alpha = (net and net.speed_alpha) or 1.0
  local st = mech.machine_state[unit_number]
  if st and st.rpm then
    return st.rpm, alpha
  end
  local node = mech.nodes[unit_number]
  return (node and node.sub_rpm) or 0, alpha
end

function M.get_shaft_state(unit_number)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if not node then return nil end
  local sub = mech.subshafts and node.sub_id and mech.subshafts[node.sub_id]
  return {
    rpm = sub and sub.rpm or (node.sub_rpm or 0),
    rho = sub and sub.rho or 1.0,
    mask = node.shaft_mask,
    ug_partner = node.ug_partner,
    gear_ratio_mode = node.gear_ratio_mode
  }
end

function M.set_external_source(unit_number, rpm0, tau)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if node then
    node.ext_rpm0 = math.max(0, rpm0 or 0)
    node.ext_tau = math.max(0, tau or 0)
  end
end

function M.set_generator_rpm_demand(unit_number, rpm)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if node then
    node.gen_demand_rpm = math.max(0, rpm or 0)
  end
end

function M.set_generator_max_tau(unit_number, max_tau)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if node then
    node.gen_max_tau = math.max(10.0, max_tau or 150.0)
  end
end

function M.set_dynamic_load(unit_number, tau_demand)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if not node then return 0 end
  local clamped = math.max(0, tau_demand or 0)
  node.gen_demand_tau_override = clamped
  if node.kind == "megacore" then
    node.dynamic_tau = clamped
  end
  return node.sub_rpm or 0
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

function M.set_control(unit_number, opts)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if not (node and type(opts) == "table") then return false end
  if opts.manual_engaged ~= nil and node.manual_engaged ~= (opts.manual_engaged == true) then
    node.manual_engaged = opts.manual_engaged == true
    mech.dirty = true
  end
  if (opts.gear_ratio_mode == "torque_2_1" or opts.gear_ratio_mode == "speed_1_2")
    and node.gear_ratio_mode ~= opts.gear_ratio_mode then
    node.gear_ratio_mode = opts.gear_ratio_mode
    mech.dirty = true
  end
  if opts.crank_until_tick ~= nil then
    node.crank_until_tick = tonumber(opts.crank_until_tick) or 0
  end
  return true
end

function M.get_debug_snapshot(unit_number)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if not node then return nil end
  local nid = mech.node_to_net[unit_number]
  local net = nid and mech.networks[nid]
  local sub = mech.subshafts and node.sub_id and mech.subshafts[node.sub_id]
  local seg_tau = nil
  if node.role == "inserter" and node.entity and node.entity.valid then
    local seg_id = node.entity.get_fluid_segment_id(1)
    local p = seg_id and mech.inserter_segments and mech.inserter_segments[seg_id]
    seg_tau = p and p.last_tau or 0
  end
  return {
    name = node.name,
    role = node.role,
    manual_engaged = node.manual_engaged,
    gear_ratio_mode = node.gear_ratio_mode,
    stored_joules = node.stored_joules or 0,
    max_joules = node.max_joules or FLYWHEEL_MAX_JOULES,
    max_dis_nm = node.max_dis_nm or FLYWHEEL_MAX_DIS_NM,
    last_tau_out = node.last_tau_out or 0,
    shaft_mask = node.shaft_mask,
    ug_partner = node.ug_partner,
    rotor_valid = (node.rotor_render ~= nil and node.rotor_render.valid),
    anim_name = node.anim_name,
    anim_speed = node.anim_speed or 0,
    rotor_frames = node.rotor_frames or ROTOR_FRAMES,
    rpm = sub and sub.rpm or (node.sub_rpm or 0),
    rho = sub and sub.rho or 1.0,
    net_id = nid,
    gear_conflict = net and net.gear_conflict == true or false,
    root_rpm = net and net.root_rpm or 0,
    speed_alpha = net and net.speed_alpha or 0,
    tau_avail = net and net.tau_avail or 0,
    tau_demand = net and net.tau_demand or 0,
    segment_last_tau = seg_tau
  }
end

-- ============================================================================
-- GUI Inspector, Interactive Operator Actions & Selection Overlays
-- ============================================================================

function M.on_gui_action(unit_number, action_id, _player)
  local mech = get_mech()
  local node = mech.nodes[unit_number]
  if not (node and node.entity and node.entity.valid) then return false end

  if action_id == "toggle_clutch" and node.name == "er-clutch" then
    node.manual_engaged = not (node.manual_engaged ~= false)
    mech.dirty = true
    M.update(game.tick, 0)
    return true
  elseif action_id == "toggle_gear_ratio" and node.name == "er-gearbox" then
    node.gear_ratio_mode = (node.gear_ratio_mode == "speed_1_2") and "torque_2_1" or "speed_1_2"
    mech.dirty = true
    M.update(game.tick, 0)
    return true
  elseif action_id == "crank_impulse" and node.name == "er-hand-crank" then
    node.crank_until_tick = game.tick + CRANK_IMPULSE_TICKS
    M.update(game.tick, 0)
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

  if node.name == "er-blower" or node.name == "er-generator"
    or node.name == "er-electric-motor" or node.name == "er-rolling-mill"
    or node.name == "er-mechanical-turret"
    or node.kind == "megacore" or node.kind == "megacore_source" then
    return nil
  end

  local ent = node.entity
  local spec = ENTITY_SPECS[node.name]
  local dir = bus.grid.snap_cardinal(ent.direction)
  local nid = mech.node_to_net[unit_number]
  local net = nid and mech.networks[nid] or nil
  local sub = (mech.subshafts and node.sub_id and mech.subshafts[node.sub_id]) or nil
  local local_rpm = sub and sub.rpm or 0
  local rho = sub and sub.rho or 1.0
  local total_m = net and net.consumer_count or 0
  local active_m = net and net.active_count or 0

  local metrics = {
    {
      label = T("network", "Shaft Network"),
      value = nid and T("machines", "#%s (%s machines, %s active)",
        tostring(nid), tostring(total_m), tostring(active_m)) or T("isolated", "Isolated")
    },
    {
      label = T("shaft-rpm", "Shaft Speed"),
      value = energy.format_rpm(local_rpm)
    }
  }

  if net and not net.gear_conflict then
    local avail_local = (net.tau_avail or 0) / math.max(0.0625, rho)
    local dem_local = (net.tau_demand or 0) / math.max(0.0625, rho)
    metrics[#metrics + 1] = {
      label = T("torque-balance", "Torque (Supply / Load)"),
      value = string.format("%s / %s", energy.format_torque(avail_local), energy.format_torque(dem_local))
    }
  end

  local bottlenecks = {}
  local actions
  local status_text, status_level = nil, "warn"

  if net and net.gear_conflict then
    status_text = T("gear-conflict", "Jammed: Parallel Gear Ratio Conflict")
    status_level = "error"
    bottlenecks[1] = T("gear-conflict-tip", "Align parallel gearboxes to matching ratios or separate the closed loop with a clutch.")
    if node.name == "er-gearbox" then
      local mode = node.gear_ratio_mode or "torque_2_1"
      local label = (mode == "speed_1_2") and T("ratio-speed", "1:2 Speed (2x RPM, 0.5x Torque)")
        or T("ratio-torque", "2:1 Torque (0.5x RPM, 2x Torque)")
      actions = { { id = "toggle_gear_ratio", caption = T("switch-gear", "Switch Gear Ratio (%s)", label) } }
    end

  elseif node.role == "consumer" then
    local ready, reason = check_consumer_ready(ent, node.kind)
    local rpm = ready and M.get_machine_rpm(unit_number) or 0
    local mult = energy.rpm_to_speed_mult(rpm)
    metrics[#metrics + 1] = {
      label = T("load-torque", "Rated Load Torque"),
      value = energy.format_torque(spec.tau or 15.0)
    }
    if not ready then
      status_text = localised and WAIT_LABELS[reason] or reason
      bottlenecks[1] = wait_hint(T, reason, dir, ent, localised)
    elseif rpm > 0.05 then
      local alpha = (net and net.speed_alpha) or 1.0
      status_text = T("working-rpm", "Working (%s / %s)", energy.format_rpm(rpm), string.format("%.2fx", mult))
      status_level = (alpha < 0.95) and "warn" or "ok"
      if alpha < 0.95 then
        bottlenecks[1] = T("overload-slow", "Torque overload slowdown: add prime movers or step down speed with a 2:1 Gearbox.")
      end
    else
      status_text = T("stalled", "No shaft power (0 RPM)")
      status_level = "error"
      bottlenecks[1] = T("drive", "Connect a windmill, waterwheel, engine, or motor to the shaft ports.")
    end

  elseif node.role == "inserter" then
    local seg_id = ent.get_fluid_segment_id(1)
    local p = seg_id and mech.inserter_segments and mech.inserter_segments[seg_id]
    local row_tau = p and p.last_tau or 0
    metrics[#metrics + 1] = {
      label = T("row-torque", "Active Row Load"),
      value = energy.format_torque(row_tau)
    }
    if local_rpm > 0.25 then
      status_text = T("conducting", "Powered (%s)", energy.format_rpm(local_rpm))
      status_level = ((net and net.speed_alpha or 1.0) < 0.95) and "warn" or "ok"
    else
      status_text = T("stalled", "No shaft power (0 RPM)")
      status_level = "error"
      bottlenecks[1] = T("inserter-tip", "Connect a live shaft to either end of this pass-through inserter row.")
    end

  elseif node.kind == "waterwheel" or node.kind == "windmill" or node.kind == "large_windmill" then
    local out_tau = node.last_tau_out or spec.tau
    status_text = T("driving-torque", "Driving %s · %s", energy.format_rpm(spec.rpm0), energy.format_torque(out_tau))
    status_level = node.in_wake and "warn" or "ok"
    metrics[#metrics + 1] = {
      label = T("output", "Rated Output"),
      value = string.format("%s · %s", energy.format_rpm(spec.rpm0), energy.format_torque(out_tau))
    }
    if node.in_wake then
      bottlenecks[1] = T("wind-wake", "Aerodynamic wake overlap (-50% torque): space wind turbines further apart.")
    end

  elseif node.kind == "hand_crank" then
    local rem_ticks = math.max(0, (node.crank_until_tick or 0) - game.tick)
    if rem_ticks > 0 then
      status_text = T("cranking", "Cranking (%s s left)", string.format("%.1f", rem_ticks / 60.0))
      status_level = "ok"
    else
      status_text = T("idle-shaft", "Standby (Click to Crank)")
      status_level = "warn"
    end
    metrics[#metrics + 1] = {
      label = T("output", "Impulse Output"),
      value = string.format("%s · %s", energy.format_rpm(spec.rpm0), energy.format_torque(spec.tau))
    }
    actions = { { id = "crank_impulse", caption = T("turn-crank", "Turn Hand Crank (10 s)") } }

  elseif node.kind == "combustion" then
    local out_rpm = node.last_rpm_out or 0
    local pot_tau = node.potential_tau or 0
    metrics[#metrics + 1] = {
      label = T("output", "Engine Output"),
      value = string.format("%s · %s", energy.format_rpm(out_rpm), energy.format_torque(node.last_tau_out or 0))
    }
    if out_rpm > 0 then
      status_text, status_level = T("running", "Running (%s)", energy.format_rpm(out_rpm)), "ok"
    elseif pot_tau > 0 then
      status_text, status_level = T("steam-ready", "Standby (%s ready)", energy.format_torque(pot_tau)), "ok"
    else
      status_text, status_level = T("no-fuel", "Out of fuel"), "error"
      bottlenecks[1] = T("feed-fuel", "Supply solid chemical fuel or pipe liquid hydrocarbon fuel into the inlet.")
    end

  elseif node.kind == "steam" or node.kind == "hp_turbine" then
    local steam_cnt = ent.get_fluid_count("steam")
    local out_rpm = node.last_rpm_out or 0
    local pot_tau = node.potential_tau or 0
    metrics[#metrics + 1] = {
      label = T("output", "Steam Output"),
      value = string.format("%s · %s", energy.format_rpm(out_rpm), energy.format_torque(node.last_tau_out or 0))
    }
    metrics[#metrics + 1] = {
      label = T("steam-flow", "Steam Flow"),
      value = T("steam-rate", "%s /s (buffer %s)", string.format("%.1f", node.last_steam_rate or 0), string.format("%.0f", steam_cnt))
    }
    if out_rpm > 0 then
      status_text, status_level = T("running", "Running (%s)", energy.format_rpm(out_rpm)), "ok"
    elseif pot_tau > 0 then
      status_text, status_level = T("steam-ready", "Standby (%s ready)", energy.format_torque(pot_tau)), "ok"
    else
      status_text = steam_cnt > 0.001 and T("cold-steam-min", "Steam below %s°C", tostring(spec.min_temp)) or T("no-steam", "No Steam")
      status_level = "error"
      bottlenecks[1] = T("steam-min-tip", "Pipe >=%s°C steam into the inlet.", tostring(spec.min_temp))
    end

  elseif node.kind == "flywheel" then
    local sj = node.stored_joules or 0
    local max_j = node.max_joules or FLYWHEEL_MAX_JOULES
    local pct = math.min(160.0, (sj / math.max(1.0, max_j)) * 100.0)
    local dw = node.last_delta_w or 0
    metrics[#metrics + 1] = {
      label = T("stored-energy", "Stored Kinetic Energy"),
      value = string.format("%.2f / %.2f MJ (%.0f%%)", sj / 1e6, max_j / 1e6, pct)
    }
    if dw > 500 then
      status_text, status_level = T("discharging", "Discharging (+%s)", energy.format_watts(dw)), "warn"
    elseif dw < -500 then
      status_text, status_level = T("charging", "Charging (%s)", energy.format_watts(-dw)), "ok"
    elseif pct >= 99.0 then
      status_text, status_level = T("charged", "Charged (100%)"), "ok"
    else
      status_text, status_level = T("standby", "Standby (%s)", string.format("%.0f%%", pct)), "ok"
    end

  elseif node.kind == "gearbox" then
    local mode = node.gear_ratio_mode or "torque_2_1"
    local is_speed = (mode == "speed_1_2")
    local mode_label = is_speed and T("ratio-speed", "1:2 Speed (2x RPM, 0.5x Torque)")
      or T("ratio-torque", "2:1 Torque (0.5x RPM, 2x Torque)")
    local rpm_in = (node.sub_in and mech.subshafts[node.sub_in] and mech.subshafts[node.sub_in].rpm) or 0
    local rpm_out = (node.sub_out and mech.subshafts[node.sub_out] and mech.subshafts[node.sub_out].rpm) or 0
    status_text = T("gear-status", "%s · %s → %s", mode_label, energy.format_rpm(rpm_in), energy.format_rpm(rpm_out))
    status_level = (rpm_in > 0 or rpm_out > 0) and "ok" or "warn"
    metrics[#metrics + 1] = { label = T("gear-ratio", "Gear Ratio (96% eff)"), value = mode_label }
    metrics[#metrics + 1] = { label = T("gear-io", "Input / Output Speed"),
      value = string.format("%s → %s", energy.format_rpm(rpm_in), energy.format_rpm(rpm_out)) }
    actions = {
      { id = "toggle_gear_ratio", caption = T("switch-gear", "Switch Gear Ratio (%s)", mode_label) }
    }

  elseif node.kind == "underground" then
    local paired = node.ug_partner ~= nil
    status_text = paired and T("conducting", "Coupled Underground (%s)", energy.format_rpm(local_rpm))
      or T("disconnected", "Unpaired Underground End")
    status_level = paired and "ok" or "warn"
    if not paired then
      bottlenecks[1] = T("ug-tip", "Place a facing underground shaft exit within 6 tiles.")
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

  else
    status_text = local_rpm > 0.05 and T("conducting", "Transmitting %s", energy.format_rpm(local_rpm))
      or T("idle-shaft", "Idle (0 RPM)")
    status_level = local_rpm > 0.05 and "ok" or "warn"
    if local_rpm <= 0.05 and net and net.ready_count > 0 then
      bottlenecks[1] = T("drive", "No torque supplied to shaft network. Connect a windmill, waterwheel, engine, or motor.")
    end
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

  local wports = get_world_ports(entity, spec, node or { manual_engaged = true })
  for i = 1, #wports do
    local wp = wports[i]
    local v = grid.dir_vector(wp.dir)
    local cx = wp.tx + 0.5
    local cy = wp.ty + 0.5
    local color = (wp.side == "out") and { r = 0.25, g = 0.95, b = 0.55, a = 0.9 }
      or { r = 0.95, g = 0.80, b = 0.25, a = 0.85 }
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

  if node and node.ug_partner and mech.nodes[node.ug_partner] and mech.nodes[node.ug_partner].entity.valid then
    primitives[#primitives + 1] = {
      type = "line",
      from = entity.position,
      to = mech.nodes[node.ug_partner].entity.position,
      color = { r = 0.95, g = 0.82, b = 0.25, a = 0.8 },
      width = 2
    }
  end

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
        if net.gear_conflict and net.conflict_gearboxes[nu] then
          col = { r = 1.00, g = 0.20, b = 0.15, a = 0.85 }
        elseif nrec.role == "source" then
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
