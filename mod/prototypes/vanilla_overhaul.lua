-- Engineering Revolution: Vanilla Entity, Recipe & Technology Tree Overhaul
-- Safely restructures vanilla Factorio 2.1 progression around ER's 7 engineering stages
-- while preserving 100% compatibility with optional `? quality` and `? space-age`.

-- ============================================================================
-- 1. Enable Native `local_effect` Airflow Speed Scaling on Vanilla Furnaces
-- ============================================================================
local FURNACE_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }

for _, fname in ipairs({ "stone-furnace", "steel-furnace" }) do
  local furnace = data.raw["furnace"] and data.raw["furnace"][fname]
  if furnace then
    furnace.allowed_effects = FURNACE_EFFECTS
    furnace.effect_receiver = {
      uses_local_effects = true,
      uses_module_effects = true,
      uses_beacon_effects = false,
      uses_surface_effects = true,
      speed_limits = { low = -0.9999, high = 1000 }
    }
  end
end

-- ============================================================================
-- 2. Lab Overhaul: Accept `er-engineering-data` & Pre-Electric Bench Operation
-- ============================================================================
if data.raw["lab"] then
  for lab_name, lab in pairs(data.raw["lab"]) do
    if type(lab.inputs) == "table" then
      local found = false
      for i = 1, #lab.inputs do
        if lab.inputs[i] == "er-engineering-data" then
          found = true
          break
        end
      end
      if not found and data.raw["tool"] and data.raw["tool"]["er-engineering-data"] then
        lab.inputs[#lab.inputs + 1] = "er-engineering-data"
      end
    end
    -- Allow base `lab` to operate during Stage 0–1 Mechanical/Thermal age before Stage 2 Electrification
    if lab_name == "lab" then
      lab.energy_source = { type = "void" }
    end
  end
end

-- ============================================================================
-- 3. Starting Vanilla Recipes & Bootstrap Adjustments
-- ============================================================================
local STARTING_VANILLA_RECIPES = {
  "stone-furnace",
  "burner-inserter",
  "transport-belt",
  "iron-gear-wheel",
  "pipe",
  "pipe-to-ground",
  "offshore-pump",
  "copper-cable",
  "electronic-circuit",
  "lab",
  "automation-science-pack"
}

for i = 1, #STARTING_VANILLA_RECIPES do
  local rec = data.raw["recipe"] and data.raw["recipe"][STARTING_VANILLA_RECIPES[i]]
  if rec then
    rec.enabled = true
  end
end

local function ensure_recipe_unlock(tech, recipe_name)
  if not (tech and data.raw["recipe"] and data.raw["recipe"][recipe_name]) then return end
  tech.effects = tech.effects or {}
  for i = 1, #tech.effects do
    local eff = tech.effects[i]
    if eff.type == "unlock-recipe" and eff.recipe == recipe_name then
      return
    end
  end
  tech.effects[#tech.effects + 1] = { type = "unlock-recipe", recipe = recipe_name }
end

local function remove_recipe_unlocks(tech, remove_set)
  if not (tech and tech.effects) then return end
  local kept = {}
  for i = 1, #tech.effects do
    local eff = tech.effects[i]
    if not (eff.type == "unlock-recipe" and remove_set[eff.recipe]) then
      kept[#kept + 1] = eff
    end
  end
  tech.effects = kept
end

-- ============================================================================
-- 4. Cycle-Safe DAG Helpers for Vanilla Technology Reparenting
-- ============================================================================

-- Returns true if `target` is reachable by walking prerequisites starting from `start`.
local function prereq_reaches(start_name, target_name)
  if start_name == target_name then return true end
  local techs = data.raw["technology"]
  if not techs then return false end
  local visited = { [start_name] = true }
  local queue = { start_name }
  local head = 1
  while head <= #queue do
    local cur = queue[head]
    head = head + 1
    local t = techs[cur]
    local pre = t and t.prerequisites
    if pre then
      for i = 1, #pre do
        local p = pre[i]
        if p == target_name then
          return true
        end
        if not visited[p] then
          visited[p] = true
          queue[#queue + 1] = p
        end
      end
    end
  end
  return false
end

local function set_prerequisites_safe(tech_name, desired_prereqs)
  local techs = data.raw["technology"]
  local tech = techs and techs[tech_name]
  if not tech then return end
  local clean = {}
  local seen = {}
  for i = 1, #desired_prereqs do
    local p = desired_prereqs[i]
    if p ~= tech_name and not seen[p] and techs[p] and not prereq_reaches(p, tech_name) then
      seen[p] = true
      clean[#clean + 1] = p
    end
  end
  tech.prerequisites = clean
end

local function add_prerequisite_safe(tech_name, prereq_name)
  local techs = data.raw["technology"]
  local tech = techs and techs[tech_name]
  if not (tech and techs[prereq_name]) then return end
  if tech_name == prereq_name or prereq_reaches(prereq_name, tech_name) then
    return
  end
  tech.prerequisites = tech.prerequisites or {}
  for i = 1, #tech.prerequisites do
    if tech.prerequisites[i] == prereq_name then
      return
    end
  end
  tech.prerequisites[#tech.prerequisites + 1] = prereq_name
end

local function set_research_unit(tech_name, count, time, packs)
  local tech = data.raw["technology"] and data.raw["technology"][tech_name]
  if not tech then return end
  tech.research_trigger = nil
  tech.unit = {
    count = count,
    time = time,
    ingredients = packs
  }
end

local PACKS_RED = {
  { "automation-science-pack", 1 }
}

local PACKS_RG = {
  { "automation-science-pack", 1 },
  { "logistic-science-pack", 1 }
}

-- ============================================================================
-- 5. Restructure Vanilla Technologies Across ER Stages 0–7
-- ============================================================================

-- Root science pack trigger: detach from `steam-power` and `electronics` so those
-- can sit cleanly under Stage 1 (`er-steam-power`) and Stage 2 (`er-electrification`)!
local auto_sci = data.raw["technology"] and data.raw["technology"]["automation-science-pack"]
if auto_sci then
  auto_sci.prerequisites = {}
  auto_sci.research_trigger = {
    type = "craft-item",
    item = "iron-gear-wheel",
    count = 5
  }
end

-- Stage 1: Concentrated Power reparentings
set_prerequisites_safe("logistics", { "er-mechanical-transmission" })

local logi_sci = data.raw["technology"] and data.raw["technology"]["logistic-science-pack"]
if logi_sci then
  set_prerequisites_safe("logistic-science-pack", { "er-mechanical-transmission", "automation-science-pack" })
  -- Ensure `inserter` component is craftable for Green Science before Stage 2 Electrification
  ensure_recipe_unlock(logi_sci, "inserter")
end

set_prerequisites_safe("steel-processing", { "er-thermal-engineering" })

-- Defer vanilla integrated coal boiler + electric steam-engine behind ER's heat-boiler + mechanical steam-engine
local vanilla_steam = data.raw["technology"] and data.raw["technology"]["steam-power"]
if vanilla_steam then
  remove_recipe_unlocks(vanilla_steam, {
    ["pipe"] = true,
    ["pipe-to-ground"] = true,
    ["offshore-pump"] = true
  })
  set_research_unit("steam-power", 45, 20, PACKS_RG)
  set_prerequisites_safe("steam-power", { "er-steam-power", "er-electrification" })
end

set_prerequisites_safe("engine", { "er-steam-power", "steel-processing", "logistic-science-pack" })
set_prerequisites_safe("fluid-handling", { "er-steam-power", "engine" })

-- Stage 2: Electrification reparentings
-- Defer electric `assembling-machine-1` ("automation") behind `er-electrification`!
if data.raw["technology"] and data.raw["technology"]["automation"] then
  set_research_unit("automation", 50, 20, PACKS_RG)
  set_prerequisites_safe("automation", { "er-electrification" })
end

local vanilla_elec = data.raw["technology"] and data.raw["technology"]["electronics"]
if vanilla_elec then
  remove_recipe_unlocks(vanilla_elec, {
    ["copper-cable"] = true,
    ["electronic-circuit"] = true,
    ["lab"] = true
  })
  set_research_unit("electronics", 40, 15, PACKS_RG)
  set_prerequisites_safe("electronics", { "er-electrification" })
end

if data.raw["technology"] and data.raw["technology"]["electric-mining-drill"] then
  set_research_unit("electric-mining-drill", 50, 20, PACKS_RG)
  set_prerequisites_safe("electric-mining-drill", { "er-electrification" })
end

if data.raw["technology"] and data.raw["technology"]["fast-inserter"] then
  set_research_unit("fast-inserter", 40, 15, PACKS_RG)
  set_prerequisites_safe("fast-inserter", { "er-electrification", "electronics" })
end

set_prerequisites_safe("electric-energy-distribution-1", { "er-electrification", "steel-processing" })
set_prerequisites_safe("circuit-network", { "er-electrification", "electronics" })
set_prerequisites_safe("solar-energy", { "er-electrification", "steel-processing", "electronics" })
set_prerequisites_safe("railway", { "er-electrification", "logistics-2", "engine" })
add_prerequisite_safe("oil-gathering", "er-electrification")
add_prerequisite_safe("oil-processing", "oil-gathering")

-- Stage 3: Continuous Production reparentings
set_prerequisites_safe("advanced-material-processing", { "er-continuous-metallurgy", "steel-processing" })
set_prerequisites_safe("automation-2", { "er-continuous-metallurgy", "automation" })
set_prerequisites_safe("concrete", { "advanced-material-processing", "automation-2" })

set_prerequisites_safe("plastics", { "er-reflux-chemistry" })
set_prerequisites_safe("sulfur-processing", { "er-reflux-chemistry" })
set_prerequisites_safe("chemical-science-pack", { "er-reflux-chemistry", "advanced-circuit", "sulfur-processing" })
set_prerequisites_safe("advanced-oil-processing", { "er-reflux-chemistry", "chemical-science-pack" })

-- Stage 4: Energy Recovery & Cryogenics reparentings
set_prerequisites_safe("advanced-material-processing-2", { "er-thermal-recovery", "advanced-material-processing" })
set_prerequisites_safe("electric-energy-accumulators", { "er-thermal-recovery", "electric-energy-distribution-1", "battery" })

set_prerequisites_safe("lubricant", { "er-cryogenics", "advanced-oil-processing" })
set_prerequisites_safe("robotics", { "er-cryogenics", "electric-engine", "battery" })
add_prerequisite_safe("production-science-pack", "er-cryogenics")

-- Stage 4 -> 5 bridge: `laser` sits cleanly after `er-cryogenics` and feeds `er-industrial-optics`
set_prerequisites_safe("laser", { "er-cryogenics", "battery", "chemical-science-pack" })

-- Stage 5: Precision Industry reparentings
add_prerequisite_safe("processing-unit", "er-industrial-optics")
add_prerequisite_safe("automation-3", "er-industrial-optics")
add_prerequisite_safe("utility-science-pack", "er-industrial-optics")
add_prerequisite_safe("utility-science-pack", "er-electromagnetism")

add_prerequisite_safe("electric-energy-distribution-2", "er-electromagnetism")
add_prerequisite_safe("nuclear-power", "er-electromagnetism")

-- Stage 6 & 7: High-Energy & Optional Rocket Silo
add_prerequisite_safe("effect-transmission", "er-particle-acceleration")
add_prerequisite_safe("spidertron", "er-particle-acceleration")

if mods and mods["space-age"] then
  -- In Space Age, rocket-silo precedes planetary science packs; link safely to Stage 4 Cryogenics
  add_prerequisite_safe("rocket-silo", "er-cryogenics")
else
  -- In ground overhaul (base / base + quality), rocket-silo remains an optional late-game project
  -- alongside ER's primary Ground Joint-Run Trial (`er-ground-joint-trial`).
  add_prerequisite_safe("rocket-silo", "er-particle-acceleration")
  local silo_tech = data.raw["technology"] and data.raw["technology"]["rocket-silo"]
  if silo_tech then
    silo_tech.essential = false
  end
end
