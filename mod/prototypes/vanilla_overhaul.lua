-- Factorio: Megastructures — Vanilla Prototype, Recipe & Technology Tree Overhaul (#24, #40)
-- Hard Contract (`master_design_spec.md` §1.4):
--   1. NEVER set `data.raw[type][name] = nil` on any vanilla prototype (`? quality` & `? space-age` index them!).
--   2. Safely disable & hide superseded MK1/2/3 clone tiers, burner miner/furnaces, vanilla lab, and beacon
--      (`enabled = false`, `hidden = true`, `hidden_in_factoriopedia = true`, `uses_beacon_effects = false`).
--   3. Reconcile kept optional vanilla/DLC technologies cleanly into the 59-node cross-disciplinary DAG,
--      guaranteeing 100% cycle-free reachability and discipline-matched science card costs across
--      Base, Quality-only, and Space Age!

local catalog = require("prototypes.tech_catalog")

local M = {}

-- Superseded MK1/2/3 clones, burner starters, lab, and aura beacons (`master_design_spec.md` §1.4)
M.SUPERSEDED_VANILLA_ENTITIES = {
  "assembling-machine-1",
  "assembling-machine-2",
  "assembling-machine-3",
  "stone-furnace",
  "steel-furnace",
  "electric-furnace",
  "burner-mining-drill",
  "burner-inserter",
  "boiler",
  "steam-engine",
  "steam-turbine",
  "lab",
  "beacon",
  "nuclear-reactor",
  "heat-pipe"
}

M.VANILLA_BASE_SCIENCE_PACKS = {
  "automation-science-pack",
  "logistic-science-pack",
  "chemical-science-pack",
  "military-science-pack",
  "production-science-pack",
  "utility-science-pack",
  "space-science-pack"
}

M.SPACE_AGE_PLANETARY_PACKS = {
  "space-science-pack",
  "metallurgic-science-pack",
  "agricultural-science-pack",
  "electromagnetic-science-pack",
  "cryogenic-science-pack",
  "promethium-science-pack"
}

-- Vanilla technologies consolidated into FM's 59-node cross-disciplinary DAG
M.CONSOLIDATED_VANILLA_TECHS = {
  ["automation-science-pack"]      = "er-continuous-logistics",
  ["logistic-science-pack"]        = "er-continuous-logistics",
  ["chemical-science-pack"]        = "er-catalytic-chemistry",
  ["military-science-pack"]        = "er-early-defense",
  ["production-science-pack"]      = "er-continuous-metallurgy",
  ["utility-science-pack"]         = "er-industrial-electronics",
  ["steam-power"]                  = "er-steam-engineering",
  ["automation"]                   = "er-continuous-logistics",
  ["automation-2"]                 = "er-precision-machining",
  ["automation-3"]                 = "er-industrial-electronics",
  ["logistics"]                    = "er-continuous-logistics",
  ["logistics-2"]                  = "er-high-speed-belts",
  ["logistics-3"]                  = "er-high-speed-belts",
  ["steel-processing"]             = "er-alloy-smelting",
  ["advanced-material-processing"] = "er-alloy-smelting",
  ["advanced-material-processing-2"] = "er-continuous-metallurgy",
  ["electronics"]                  = "er-electrification",
  ["fast-inserter"]                = "er-electric-distribution",
  ["bulk-inserter"]                = "er-electric-distribution",
  ["electric-energy-distribution-1"] = "er-electric-distribution",
  ["electric-energy-distribution-2"] = "er-electric-distribution",
  ["electric-energy-accumulators"] = "er-electric-distribution",
  ["solar-energy"]                 = "er-electric-distribution",
  ["electric-mining-drill"]        = "er-electric-distribution",
  ["engine"]                       = "er-internal-combustion",
  ["electric-engine"]              = "er-field-robotics-grid",
  ["fluid-handling"]               = "er-fluid-handling",
  ["concrete"]                     = "er-fluid-handling",
  ["oil-gathering"]                = "er-steam-engineering",
  ["oil-processing"]               = "er-distillation-processing",
  ["advanced-oil-processing"]      = "er-distillation-processing",
  ["sulfur-processing"]            = "er-distillation-processing",
  ["plastics"]                     = "er-catalytic-chemistry",
  ["lubricant"]                    = "er-catalytic-chemistry",
  ["explosives"]                   = "er-catalytic-chemistry",
  ["cliff-explosives"]             = "er-catalytic-chemistry",
  ["landfill"]                     = "er-catalytic-chemistry",
  ["battery"]                      = "er-electrochemistry",
  ["advanced-circuit"]             = "er-industrial-electronics",
  ["processing-unit"]              = "er-industrial-electronics",
  ["circuit-network"]              = "er-oni-automation",
  ["lamp"]                         = "er-oni-automation",
  ["radar"]                        = "er-sequence-control",
  ["laser"]                        = "er-industrial-optics",
  ["night-vision-equipment"]       = "er-industrial-optics",
  ["railway"]                      = "er-railway-transport",
  ["automated-rail-transportation"] = "er-railway-transport",
  ["rail-signals"]                 = "er-railway-transport",
  ["fluid-wagon"]                  = "er-railway-transport",
  ["stone-wall"]                   = "er-early-defense",
  ["gate"]                         = "er-early-defense",
  ["gun-turret"]                   = "er-early-defense",
  ["flamethrower"]                 = "er-thermal-fluid-defense",
  ["laser-turret"]                 = "er-prism-beam-defense",
  ["artillery"]                    = "er-modular-artillery",
  ["modules"]                      = "er-industrial-modules",
  ["speed-module"]                 = "er-industrial-modules",
  ["productivity-module"]          = "er-industrial-modules",
  ["efficiency-module"]            = "er-industrial-modules",
  ["effect-transmission"]          = "er-industrial-modules",
  ["robotics"]                     = "er-field-robotics-grid",
  ["construction-robotics"]        = "er-field-robotics-grid",
  ["logistic-robotics"]            = "er-field-robotics-grid",
  ["modular-armor"]                = "er-field-robotics-grid",
  ["solar-panel-equipment"]        = "er-field-robotics-grid",
  ["battery-equipment"]            = "er-field-robotics-grid",
  ["personal-roboport-equipment"]  = "er-field-robotics-grid",
  ["exoskeleton-equipment"]        = "er-field-robotics-grid",
  ["energy-shield-equipment"]      = "er-field-robotics-grid",
  ["power-armor"]                  = "er-exosuit-engineering",
  ["power-armor-mk2"]              = "er-exosuit-engineering",
  ["battery-mk2-equipment"]        = "er-exosuit-engineering",
  ["personal-roboport-mk2-equipment"] = "er-exosuit-engineering",
  ["energy-shield-mk2-equipment"]  = "er-exosuit-engineering",
  ["fission-reactor-equipment"]    = "er-exosuit-engineering",
  ["personal-laser-defense-equipment"] = "er-prism-beam-defense",
  ["low-density-structure"]        = "er-aerospace-structures",
  ["rocket-fuel"]                  = "er-rocket-propulsion",
  ["rocket-silo"]                  = "er-launch-complex",
  ["uranium-processing"]           = "er-nuclear-fission",
  ["nuclear-power"]                = "er-nuclear-fission",
  ["kovarex-enrichment-process"]   = "er-nuclear-fission",
  ["nuclear-fuel-reprocessing"]    = "er-nuclear-fission"
}

local function find_item_like(name)
  for _, ptype in ipairs({ "item", "tool", "module", "armor", "ammo", "capsule", "gun", "item-with-entity-data", "rail-planner" }) do
    local bucket = data.raw[ptype]
    if bucket and bucket[name] then
      return bucket[name]
    end
  end
  return nil
end

local function hide_recipe_and_item(name, hide_item)
  local rec = data.raw.recipe and data.raw.recipe[name]
  if rec then
    rec.enabled = false
    rec.hidden = true
    rec.hidden_in_factoriopedia = true
    rec.auto_recycle = false
  end
  if hide_item then
    local it = find_item_like(name)
    if it then
      it.hidden = true
      it.hidden_in_factoriopedia = true
    end
  end
end

local function prereq_reaches(start_name, target_name)
  if start_name == target_name then return true end
  local techs = data.raw.technology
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
        if p == target_name then return true end
        if not visited[p] then
          visited[p] = true
          queue[#queue + 1] = p
        end
      end
    end
  end
  return false
end

local PRACTICE_CARD_BY_TECH = {
  ["er-practice-thermal"]    = "er-card-thermal",
  ["er-practice-material"]   = "er-card-material",
  ["er-practice-fluid"]      = "er-card-fluid",
  ["er-practice-chemical"]   = "er-card-chemical",
  ["er-practice-electrical"] = "er-card-electrical",
  ["er-practice-optical"]    = "er-card-optical",
  ["er-practice-control"]    = "er-card-control"
}

-- Compute which `er-card-*` discipline cards are unlocked by `tech_name`'s strict ancestors
local function ancestor_unlocked_cards(tech_name)
  local unlocked = { ["er-card-mechanical"] = true }
  local techs = data.raw.technology
  local start_t = techs and techs[tech_name]
  if not (start_t and start_t.prerequisites) then return unlocked end
  local visited = {}
  local queue = {}
  for i = 1, #start_t.prerequisites do
    local p = start_t.prerequisites[i]
    if not visited[p] then
      visited[p] = true
      queue[#queue + 1] = p
    end
  end
  local head = 1
  while head <= #queue do
    local cur = queue[head]
    head = head + 1
    local card = PRACTICE_CARD_BY_TECH[cur]
    if card then unlocked[card] = true end
    local ct = techs[cur]
    if ct and ct.prerequisites then
      for i = 1, #ct.prerequisites do
        local np = ct.prerequisites[i]
        if not visited[np] then
          visited[np] = true
          queue[#queue + 1] = np
        end
      end
    end
  end
  return unlocked
end

local VANILLA_PACK_DISCIPLINE_PREFS = {
  ["automation-science-pack"] = { "er-card-mechanical" },
  ["logistic-science-pack"]   = { "er-card-mechanical", "er-card-thermal" },
  ["military-science-pack"]   = { "er-card-mechanical", "er-card-material" },
  ["chemical-science-pack"]   = { "er-card-chemical", "er-card-fluid", "er-card-thermal" },
  ["production-science-pack"] = { "er-card-material", "er-card-mechanical" },
  ["utility-science-pack"]    = { "er-card-electrical", "er-card-material" },
  ["space-science-pack"]      = { "er-card-mechanical", "er-card-material", "er-card-electrical" }
}

function M.apply()
  local is_sa = mods and mods["space-age"] ~= nil

  -- 1. Enable native `local_effect` on legacy stone/steel furnaces (kept in data.raw for sandbox/tests)
  --    and disable beacon effects globally (`uses_beacon_effects = false`).
  local FURNACE_EFFECTS = { "speed", "consumption", "productivity", "pollution", "quality" }
  for _, fname in ipairs({ "stone-furnace", "steel-furnace" }) do
    local furnace = data.raw.furnace and data.raw.furnace[fname]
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

  for _, bucket_name in ipairs({ "assembling-machine", "furnace", "mining-drill", "lab", "rocket-silo" }) do
    local bucket = data.raw[bucket_name]
    if bucket then
      for _, proto in pairs(bucket) do
        if proto.effect_receiver then
          proto.effect_receiver.uses_beacon_effects = false
        else
          proto.effect_receiver = {
            uses_local_effects = true,
            uses_module_effects = true,
            uses_beacon_effects = false,
            uses_surface_effects = true
          }
        end
      end
    end
  end

  -- 2. Configure Unified Research Center & legacy labs (`er-research-center` accepts all 8 `er-card-*`)
  local eight_cards = {
    "er-card-mechanical",
    "er-card-thermal",
    "er-card-material",
    "er-card-fluid",
    "er-card-chemical",
    "er-card-electrical",
    "er-card-optical",
    "er-card-control"
  }
  local rc = data.raw.lab and data.raw.lab["er-research-center"]
  if rc then
    local inputs = table.deepcopy(eight_cards)
    if is_sa then
      for _, sp in ipairs(M.SPACE_AGE_PLANETARY_PACKS) do
        if (data.raw.tool and data.raw.tool[sp]) or (data.raw.item and data.raw.item[sp]) then
          inputs[#inputs + 1] = sp
        end
      end
    end
    rc.inputs = inputs
  end

  if data.raw.lab then
    for lab_name, lab in pairs(data.raw.lab) do
      if lab_name ~= "er-research-center" and type(lab.inputs) == "table" then
        local seen = {}
        for i = 1, #lab.inputs do seen[lab.inputs[i]] = true end
        for _, cid in ipairs(eight_cards) do
          if not seen[cid] then
            seen[cid] = true
            lab.inputs[#lab.inputs + 1] = cid
          end
        end
        if lab_name == "lab" then
          lab.energy_source = { type = "void" }
        end
      end
    end
  end

  -- 3. Safely hide superseded vanilla MK1/2/3 clones, burner starters, lab, and beacon (NEVER `= nil`!)
  local hidden_recipes = {}
  local hidden_entities = {}
  for _, ename in ipairs(M.SUPERSEDED_VANILLA_ENTITIES) do
    hide_recipe_and_item(ename, true)
    hidden_recipes[ename] = true
    hidden_entities[ename] = true
  end

  -- Clear `next_upgrade` links targeting hidden superseded entities (Factorio 2.1 C++ requirement)
  for _, bucket in pairs(data.raw) do
    if type(bucket) == "table" then
      for ename, proto in pairs(bucket) do
        if type(proto) == "table" and proto.next_upgrade then
          if hidden_entities[ename] or hidden_entities[proto.next_upgrade] then
            proto.next_upgrade = nil
          end
        end
      end
    end
  end

  for _, pname in ipairs(M.VANILLA_BASE_SCIENCE_PACKS) do
    if not (is_sa and pname == "space-science-pack") then
      hide_recipe_and_item(pname, true)
      hidden_recipes[pname] = true
    end
  end

  -- Space Age recipe ingredient swaps so SA entities don't demand hidden `lab` or `boiler`
  if is_sa and data.raw.recipe then
    local biolab_rec = data.raw.recipe["biolab"]
    if biolab_rec and biolab_rec.ingredients then
      for _, ing in ipairs(biolab_rec.ingredients) do
        if ing.name == "lab" then ing.name = "er-research-center" end
      end
    end
    local htower_rec = data.raw.recipe["heating-tower"]
    if htower_rec and htower_rec.ingredients then
      for _, ing in ipairs(htower_rec.ingredients) do
        if ing.name == "boiler" then ing.name = "er-heat-boiler" end
      end
    end
  end

  -- 4. Configure starting vs tech-gated vanilla recipes (`transport-belt` & `electronic-circuit` gated!)
  local STARTING_ENABLED = {
    "iron-plate", "copper-plate", "stone-brick",
    "iron-gear-wheel", "copper-cable", "pipe", "iron-stick",
    "wooden-chest", "iron-chest", "repair-pack",
    "pistol", "firearm-magazine", "light-armor"
  }
  for _, rname in ipairs(STARTING_ENABLED) do
    local rec = data.raw.recipe and data.raw.recipe[rname]
    if rec and not hidden_recipes[rname] then
      rec.enabled = true
    end
  end

  local TECH_GATED_RECIPES = {
    "transport-belt", "underground-belt", "splitter",
    "inserter", "long-handed-inserter", "fast-inserter", "bulk-inserter",
    "offshore-pump", "pipe-to-ground", "pumpjack",
    "small-electric-pole", "medium-electric-pole", "big-electric-pole", "substation",
    "electronic-circuit", "advanced-circuit", "processing-unit",
    "steel-plate"
  }
  for _, rname in ipairs(TECH_GATED_RECIPES) do
    local rec = data.raw.recipe and data.raw.recipe[rname]
    if rec then
      rec.enabled = false
    end
  end

  -- Make belts, underground belts, and splitters strictly unpowered (`0 W` even if SA sets heating/power)
  -- (Vanilla belts already have 0 electric draw; keep normal Nauvis operation clean.)

  -- 5. Refresh canonical 59-node `er-*` technology recipe unlocks (picks up recipes added after technologies.lua)
  for _, node in ipairs(catalog.NODES) do
    local tech = data.raw.technology and data.raw.technology[node.name]
    if tech then
      tech.effects = catalog.build_effects(node)
    end
  end

  -- 6. Reconcile remaining vanilla & optional DLC (`? quality`, `? elevated-rails`, `? space-age`) technologies
  local consolidated = table.deepcopy(M.CONSOLIDATED_VANILLA_TECHS)
  if not is_sa then
    consolidated["space-science-pack"] = "er-launch-complex"
  end

  local function resolve_target(p)
    local cur = p
    local guard = 0
    while consolidated[cur] and guard < 8 do
      cur = consolidated[cur]
      guard = guard + 1
    end
    return cur
  end

  local techs = data.raw.technology or {}

  -- Pass A: Rewrite prerequisites on all non-consolidated, non-ER-canonical technologies & strip hidden unlocks
  for tname, tech in pairs(techs) do
    if not consolidated[tname] and not catalog.BY_NAME[tname] and not tech.hidden then
      if tech.effects then
        local kept_eff = {}
        for i = 1, #tech.effects do
          local eff = tech.effects[i]
          if not (eff.type == "unlock-recipe" and hidden_recipes[eff.recipe]) then
            kept_eff[#kept_eff + 1] = eff
          end
        end
        tech.effects = kept_eff
      end

      if tech.prerequisites then
        local new_pre = {}
        local seen = {}
        for i = 1, #tech.prerequisites do
          local target = resolve_target(tech.prerequisites[i])
          if target ~= tname and techs[target] and not techs[target].hidden and not seen[target] then
            seen[target] = true
            new_pre[#new_pre + 1] = target
          end
        end
        tech.prerequisites = new_pre
      end
    end
  end

  -- Pass B: Break any potential cycle introduced by DLC `data-updates.lua` reparentings
  for tname, tech in pairs(techs) do
    if not consolidated[tname] and not catalog.BY_NAME[tname] and not tech.hidden and tech.prerequisites then
      local safe_pre = {}
      for i = 1, #tech.prerequisites do
        local p = tech.prerequisites[i]
        if p ~= tname and not prereq_reaches(p, tname) then
          safe_pre[#safe_pre + 1] = p
        end
      end
      tech.prerequisites = safe_pre
    end
  end

  -- Pass C: Convert remaining vanilla base science bottles on active non-ER technologies into
  --         ancestor-reachable `er-card-*` discipline cards (preserving SA planetary packs in SA!).
  local sa_pack_set = {}
  if is_sa then
    for _, sp in ipairs(M.SPACE_AGE_PLANETARY_PACKS) do sa_pack_set[sp] = true end
  end

  for tname, tech in pairs(techs) do
    if not consolidated[tname] and not catalog.BY_NAME[tname] and not tech.hidden and tech.unit and tech.unit.ingredients then
      local avail = ancestor_unlocked_cards(tname)
      local new_ings = {}
      local seen_card = {}
      for _, ing in ipairs(tech.unit.ingredients) do
        local pname = ing[1] or ing.name
        local pcount = ing[2] or ing.amount or 1
        if pname and pname:sub(1, 8) == "er-card-" then
          if not seen_card[pname] then
            seen_card[pname] = true
            new_ings[#new_ings + 1] = { pname, pcount }
          end
        elseif is_sa and sa_pack_set[pname] then
          if not seen_card[pname] then
            seen_card[pname] = true
            new_ings[#new_ings + 1] = { pname, pcount }
          end
        else
          local prefs = VANILLA_PACK_DISCIPLINE_PREFS[pname] or { "er-card-mechanical" }
          local chosen = "er-card-mechanical"
          for _, cand in ipairs(prefs) do
            if avail[cand] then
              chosen = cand
              break
            end
          end
          if not seen_card[chosen] then
            seen_card[chosen] = true
            new_ings[#new_ings + 1] = { chosen, pcount }
          end
        end
      end
      if #new_ings == 0 then
        new_ings[1] = { "er-card-mechanical", 1 }
      end
      tech.unit.ingredients = new_ings
    end
  end

  -- Pass D: Safely hide consolidated vanilla technologies (`hidden = true, enabled = false, prerequisites = {}`)
  for vname in pairs(consolidated) do
    local vt = techs[vname]
    if vt then
      vt.hidden = true
      vt.enabled = false
      vt.essential = false
      vt.prerequisites = {}
      vt.research_trigger = nil
      vt.effects = {}
      vt.unit = {
        count = 1,
        time = 1,
        ingredients = { { "er-card-mechanical", 1 } }
      }
    end
  end

  -- 5. Zero-metal starter fallback recipes (`master_design_spec.md` §3.2):
  --    Guarantees centralized heat smelting & shaft mining from `wood`, `stone`, and `coal` at tick 0
  --    even with `stone-furnace` & `burner-mining-drill` hidden (yields automatically to PR-1a/PR-1b recipes).
  local function ensure_starter_fallback(rname, product, energy, ings, subgroup, order)
    if not data.raw.recipe[rname] and data.raw.item[product] then
      data:extend({
        {
          type = "recipe",
          name = rname,
          categories = { "crafting" },
          enabled = true,
          energy_required = energy,
          allow_decomposition = false,
          auto_recycle = false,
          ingredients = ings,
          results = { { type = "item", name = product, amount = 1 } },
          subgroup = subgroup,
          order = order
        }
      })
    end
  end

  ensure_starter_fallback("er-shaft-fallback", "er-shaft", 1.0, {
    { type = "item", name = "wood", amount = 2 },
    { type = "item", name = "stone", amount = 1 }
  }, "er-mechanical", "a-bldg-05b[er-shaft-fallback]")

  ensure_starter_fallback("er-waterwheel-fallback", "er-waterwheel", 5.0, {
    { type = "item", name = "wood", amount = 12 },
    { type = "item", name = "stone", amount = 10 }
  }, "er-mechanical", "a-bldg-01b[er-waterwheel-fallback]")

  ensure_starter_fallback("er-mechanical-drill-fallback", "er-mechanical-drill", 5.0, {
    { type = "item", name = "wood", amount = 10 },
    { type = "item", name = "stone", amount = 15 }
  }, "er-mechanical", "a-bldg-03b[er-mechanical-drill-fallback]")

  ensure_starter_fallback("er-heat-pipe-fallback", "er-heat-pipe", 1.5, {
    { type = "item", name = "stone", amount = 4 },
    { type = "item", name = "coal", amount = 1 }
  }, "er-thermal", "a-bldg-02b[er-heat-pipe-fallback]")

  if not data.raw.item["er-basic-smelter"] then
    ensure_starter_fallback("er-combustion-chamber-fallback", "er-combustion-chamber", 3.5, {
      { type = "item", name = "stone", amount = 12 },
      { type = "item", name = "wood", amount = 4 }
    }, "er-thermal", "a-bldg-01b[er-combustion-chamber-fallback]")

    ensure_starter_fallback("er-central-smelter-fallback", "er-central-smelter", 4.0, {
      { type = "item", name = "stone", amount = 15 },
      { type = "item", name = "wood", amount = 4 }
    }, "er-thermal", "a-bldg-03b[er-central-smelter-fallback]")
  end
end

M.apply()

return M
