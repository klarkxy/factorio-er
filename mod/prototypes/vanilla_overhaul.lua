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
  "lab"
}

for i = 1, #STARTING_VANILLA_RECIPES do
  local rec = data.raw["recipe"] and data.raw["recipe"][STARTING_VANILLA_RECIPES[i]]
  if rec then
    rec.enabled = true
  end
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

-- Trigger after the first gears, whether hand-crafted or made on a shaft.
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
  set_prerequisites_safe("logistic-science-pack", { "er-mechanical-transmission", "electronics" })
  set_research_unit("logistic-science-pack", 35, 5, PACKS_RED)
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
  set_prerequisites_safe("steam-power", { "er-electrification" })
end

set_prerequisites_safe("engine", { "er-electrification" })
set_prerequisites_safe("fluid-handling", { "engine" })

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
  -- Crafting the early lab already needs circuits. Reward that work with the
  -- inserter for green science, before the first electrical machines.
  vanilla_elec.unit = nil
  vanilla_elec.research_trigger = { type = "craft-item", item = "electronic-circuit", count = 5 }
  set_prerequisites_safe("electronics", {})
end

if data.raw["technology"] and data.raw["technology"]["electric-mining-drill"] then
  set_research_unit("electric-mining-drill", 50, 20, PACKS_RG)
  set_prerequisites_safe("electric-mining-drill", { "er-electrification" })
end

if data.raw["technology"] and data.raw["technology"]["fast-inserter"] then
  set_research_unit("fast-inserter", 40, 15, PACKS_RG)
  set_prerequisites_safe("fast-inserter", { "er-electrification" })
end

set_prerequisites_safe("electric-energy-distribution-1", { "er-electrification" })
set_prerequisites_safe("circuit-network", { "er-electrification" })
set_prerequisites_safe("solar-energy", { "er-electrification" })
set_prerequisites_safe("railway", { "logistics-2", "engine" })
add_prerequisite_safe("oil-gathering", "fluid-handling")
add_prerequisite_safe("oil-processing", "oil-gathering")

-- Stage 3: Continuous Production reparentings
set_prerequisites_safe("advanced-material-processing", { "steel-processing", "logistic-science-pack" })
set_prerequisites_safe("automation-2", { "automation", "steel-processing" })
-- The starting mechanical assembler already handles fluid recipes.
set_prerequisites_safe("concrete", { "fluid-handling" })

set_prerequisites_safe("plastics", { "oil-processing" })
set_prerequisites_safe("sulfur-processing", { "oil-processing" })
set_prerequisites_safe("chemical-science-pack", { "advanced-circuit", "sulfur-processing" })
set_prerequisites_safe("advanced-oil-processing", { "chemical-science-pack" })

-- Stage 4: Energy Recovery & Cryogenics reparentings
set_prerequisites_safe("advanced-material-processing-2", { "chemical-science-pack", "advanced-material-processing" })
set_prerequisites_safe("electric-energy-accumulators", { "electric-energy-distribution-1", "battery" })

set_prerequisites_safe("lubricant", { "advanced-oil-processing" })
set_prerequisites_safe("robotics", { "electric-engine", "battery" })


-- Weapon lasers and refrigeration are independent upgrades.
set_prerequisites_safe("laser", { "chemical-science-pack", "battery" })

-- Keep the original advanced logistics, military, nuclear and space routes
-- independently accessible. Finishing the ground trial needs no launches.
if not mods["space-age"] then
  local silo = data.raw.technology["rocket-silo"]
  if silo then silo.essential = false end
end
