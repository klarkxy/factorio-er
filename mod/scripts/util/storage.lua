-- Engineering Revolution: Canonical Persistent Storage Schema & Migration
-- Factorio 2.1 uses `storage` (formerly `global`).

local M = {}

M.SCHEMA_VERSION = 1

local function ensure_table(parent, key)
  if type(parent[key]) ~= "table" then
    parent[key] = {}
  end
  return parent[key]
end

function M.ensure()
  local er = ensure_table(storage, "er")
  er.version = er.version or M.SCHEMA_VERSION

  ensure_table(er, "entities")
  ensure_table(er, "grid")

  -- Thermal domain
  local thermal = ensure_table(er, "thermal")
  ensure_table(thermal, "chambers")
  ensure_table(thermal, "smelters")
  ensure_table(thermal, "recoverers")
  ensure_table(thermal, "accumulators")
  ensure_table(thermal, "stone_furnaces")

  -- Mechanical domain
  local mech = ensure_table(er, "mechanical")
  ensure_table(mech, "networks")
  ensure_table(mech, "node_to_net")
  ensure_table(mech, "machine_state")
  ensure_table(mech, "nodes")
  if mech.next_net_id == nil then mech.next_net_id = 1 end
  if mech.dirty == nil then mech.dirty = true end

  -- Pneumatic domain
  local pneu = ensure_table(er, "pneumatic")
  ensure_table(pneu, "blowers")
  ensure_table(pneu, "ducts")
  ensure_table(pneu, "fins")
  ensure_table(pneu, "tile_airflow")
  if pneu.dirty == nil then pneu.dirty = true end

  -- Metallurgy domain
  local met = ensure_table(er, "metallurgy")
  ensure_table(met, "furnaces")
  ensure_table(met, "pools")
  ensure_table(met, "casters")
  ensure_table(met, "mills")

  -- Power domain
  local pwr = ensure_table(er, "power")
  ensure_table(pwr, "generators")
  ensure_table(pwr, "motors")
  ensure_table(pwr, "heaters")

  -- Chemistry domain
  local chem = ensure_table(er, "chemistry")
  ensure_table(chem, "stages")
  ensure_table(chem, "condensers")

  -- Cryogenics domain
  local cryo = ensure_table(er, "cryogenics")
  ensure_table(cryo, "exchangers")
  ensure_table(cryo, "pumps")
  ensure_table(cryo, "towers")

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

  -- Endgame Joint-Run domain
  local eg = ensure_table(er, "endgame")
  ensure_table(eg, "hubs")
  if eg.trials_completed == nil then eg.trials_completed = 0 end

  -- Milestones & UI
  ensure_table(er, "milestones")
  ensure_table(er, "ui")

  return er
end

function M.init()
  return M.ensure()
end

function M.migrate()
  local er = M.ensure()
  er.version = M.SCHEMA_VERSION
  return er
end

function M.get()
  return storage.er or M.ensure()
end

return M
