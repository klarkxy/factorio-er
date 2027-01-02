-- Factorio: Megastructures (internal ID: engineering-revolution)
-- Current persistent state. Initialization and configuration changes fill in
-- missing tables without resetting machines, inventories or operator settings.

local M = {}

local function ensure_table(parent, key)
  if type(parent[key]) ~= "table" then
    parent[key] = {}
  end
  return parent[key]
end

function M.ensure()
  local er = ensure_table(storage, "er")
  ensure_table(er, "entities")
  ensure_table(er, "grid")

  -- Thermal domain
  local thermal = ensure_table(er, "thermal")
  ensure_table(thermal, "fireboxes")
  ensure_table(thermal, "chambers")
  ensure_table(thermal, "fission_reactors")
  ensure_table(thermal, "smelters")
  ensure_table(thermal, "recoverers")
  ensure_table(thermal, "accumulators")
  ensure_table(thermal, "stone_furnaces")
  ensure_table(thermal, "geo_wells")
  ensure_table(thermal, "ug_pipes")
  ensure_table(thermal, "ug_pairs")
  ensure_table(thermal, "furnace_work")
  if thermal.ug_dirty == nil then thermal.ug_dirty = true end

  -- Mechanical domain
  local mech = ensure_table(er, "mechanical")
  ensure_table(mech, "networks")
  ensure_table(mech, "node_to_net")
  ensure_table(mech, "machine_state")
  ensure_table(mech, "nodes")
  ensure_table(mech, "inserter_segments")
  if mech.next_net_id == nil then mech.next_net_id = 1 end
  if mech.dirty == nil then mech.dirty = true end

  -- Pneumatic domain
  local pneu = ensure_table(er, "pneumatic")
  ensure_table(pneu, "blowers")
  ensure_table(pneu, "fins")
  ensure_table(pneu, "tile_airflow")
  if pneu.dirty == nil then pneu.dirty = true end

  -- Metallurgy domain
  local met = ensure_table(er, "metallurgy")
  ensure_table(met, "furnaces")
  ensure_table(met, "pools")
  ensure_table(met, "casters")
  ensure_table(met, "mills")
  ensure_table(met, "sinks")

  -- Power domain
  local pwr = ensure_table(er, "power")
  ensure_table(pwr, "generators")
  ensure_table(pwr, "motors")
  ensure_table(pwr, "heaters")

  -- Chemistry domain
  local chem = ensure_table(er, "chemistry")
  ensure_table(chem, "stages")
  ensure_table(chem, "condensers")
  ensure_table(chem, "bioreactors")

  -- Cryogenics domain
  local cryo = ensure_table(er, "cryogenics")
  ensure_table(cryo, "exchangers")
  ensure_table(cryo, "pumps")
  ensure_table(cryo, "towers")
  ensure_table(cryo, "fusion_reactors")

  -- Optics domain
  local opt = ensure_table(er, "optics")
  ensure_table(opt, "emitters")
  ensure_table(opt, "heliostats")
  ensure_table(opt, "nodes")
  ensure_table(opt, "shutters")
  ensure_table(opt, "ug_couplers")
  ensure_table(opt, "receivers")
  ensure_table(opt, "watched_tiles")
  ensure_table(opt, "watched_blockers")
  ensure_table(opt, "watched_gates")
  ensure_table(opt, "hazard_segments")
  ensure_table(opt, "render_ids")
  ensure_table(opt, "preview_players")
  if opt.dirty == nil then opt.dirty = true end

  -- Electromagnetism domain
  local em = ensure_table(er, "em")
  ensure_table(em, "poles")
  ensure_table(em, "machines")
  ensure_table(em, "tile_field")
  if em.dirty == nil then em.dirty = true end

  -- High-Energy domain
  local he = ensure_table(er, "highenergy")
  ensure_table(he, "injectors")
  ensure_table(he, "cavities")
  ensure_table(he, "magnets")
  ensure_table(he, "extractors")
  ensure_table(he, "targets")
  ensure_table(he, "rings")
  ensure_table(he, "render_ids")
  if he.next_ring_id == nil then he.next_ring_id = 1 end
  if he.dirty == nil then he.dirty = true end

  -- ONI-Style Control & Instrumentation domain (#30)
  local ce = ensure_table(er, "control_elements")
  ensure_table(ce, "sensors")
  ensure_table(ce, "gauges")
  ensure_table(ce, "gates")
  ensure_table(ce, "sequencers")

  -- Protective Failure & Recovery telemetry domain (#30 / #35)
  local prot = ensure_table(er, "protection")
  ensure_table(prot, "states")

  -- Aerospace launch complex
  local eg = ensure_table(er, "endgame")
  ensure_table(eg, "bays")
  ensure_table(eg, "umbilicals")
  ensure_table(eg, "control_stations")
  ensure_table(eg, "pads")
  ensure_table(eg, "launches_by_force")
  if eg.rockets_launched == nil then eg.rockets_launched = 0 end

  -- Terrain domain (#25)
  local terrain = ensure_table(er, "terrain")
  ensure_table(terrain, "embankments")
  ensure_table(terrain, "last_cliff_throw_tick")

  -- Macro-Transport domain (#32)
  local tr = ensure_table(er, "transport")
  ensure_table(tr, "ports")
  ensure_table(tr, "ships")
  ensure_table(tr, "airports")
  ensure_table(tr, "aircraft")
  ensure_table(tr, "active_flights")

  -- Modular Defense domain (#34)
  local def = ensure_table(er, "defense")
  ensure_table(def, "radars")
  ensure_table(def, "clutches")
  ensure_table(def, "towers")
  ensure_table(def, "sources")
  ensure_table(def, "pulses")
  ensure_table(def, "notifications")
  ensure_table(def, "mechanical_turrets")
  ensure_table(def, "prism_towers")
  ensure_table(def, "cryo_turrets")
  ensure_table(def, "fire_control")
  ensure_table(def, "artillery")
  ensure_table(def, "airflow_turrets")
  ensure_table(def, "frosted_units")

  -- Milestones, Equipment & UI
  ensure_table(er, "milestones")
  local eq = ensure_table(er, "equipment")
  ensure_table(eq, "provisioned_players")
  ensure_table(eq, "vehicles")
  ensure_table(eq, "reg_to_unit")
  ensure_table(eq, "scanner_state")
  ensure_table(eq, "monitor_state")
  ensure_table(eq, "alert_cooldowns")
  ensure_table(er, "ui")

  -- Issue #27: Mixed-Quality Input Hoppers (populated only when `quality` mod is active)
  -- and 2-slot Public-Facility Module Proxies (`er-generator`, `er-thermal-accumulator`)
  local qh = ensure_table(er, "quality_hoppers")
  ensure_table(qh, "by_machine")
  ensure_table(qh, "starved")
  ensure_table(qh, "pending_quality")
  ensure_table(er, "facility_modules")

  -- Megastructure Cores framework (Wave 1+)
  local mc = ensure_table(er, "megacores")
  ensure_table(mc, "units")
  ensure_table(mc, "by_name")
  ensure_table(mc, "in_flight_pods")
  if mc.next_pod_id == nil then mc.next_pod_id = 1 end

  return er
end

function M.init()
  return M.ensure()
end

function M.get()
  return storage.er or M.ensure()
end

return M
