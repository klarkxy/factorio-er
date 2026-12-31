-- PR-4e (Issue #38 & #40 Guard): 4-Building Modular Ground Launch Complex,
-- [CORE] Common-Material Reachability, 24-Tile Launch Control Arming Gate,
-- Accelerated launch-event fixtures and 5 infinite research sinks. For actual
-- automatic production, loading, launches and reloads use line_check.py --mode orbit.
-- Runs inside default `er-tests` AND standalone via `-TestArg aerospace -TestTicks 2400`.

local catalog = require("__engineering-revolution__/prototypes/tech_catalog")
local progression = require("__engineering-revolution__/scenarios/er-tests/progression")

local M = {}

local API = "engineering_revolution"
local N = defines.direction.north
local E = defines.direction.east
local S = defines.direction.south
local W = defines.direction.west

local SPECIALTY_ALLOY_IDS = {
  "er-bronze-plate", "er-brass-plate", "er-invar-stainless-plate", "er-aluminum-plate",
  "er-titanium-alloy", "er-tungsten-carbide", "er-superalloy-plate", "er-monocrystal-wafer",
  "er-rare-earth-oxide", "er-raw-crystal", "er-catalyst-pellet"
}

local INFINITE_SINKS = {
  { name = "er-infinite-mechanical-drive",      cards = { "er-card-mechanical", "er-card-material", "er-card-fluid" } },
  { name = "er-infinite-thermal-metallurgy",    cards = { "er-card-mechanical", "er-card-material", "er-card-thermal" } },
  { name = "er-infinite-chemical-synthesis",    cards = { "er-card-thermal", "er-card-fluid", "er-card-chemical" } },
  { name = "er-infinite-optical-energy",        cards = { "er-card-electrical", "er-card-thermal", "er-card-optical" } },
  { name = "er-infinite-research-coordination", cards = {
    "er-card-mechanical", "er-card-material", "er-card-thermal", "er-card-fluid",
    "er-card-chemical", "er-card-electrical", "er-card-optical", "er-card-control"
  } }
}

local function collect_ancestors(tech_name, out)
  local tech = prototypes.technology[tech_name]
  if not tech then return end
  for pname in pairs(tech.prerequisites or {}) do
    if not out[pname] then
      out[pname] = prototypes.technology[pname]
      collect_ancestors(pname, out)
    end
  end
end

-- ============================================================================
-- 1. Static [CORE] Reachability, Prototype & Infinite SPM Audit
-- ============================================================================
-- In addition to progression's two reachability simulations, test actual
-- unlocks for the conventional (non-alloy) recipes and handling equipment.
-- An alternative that produces the same item must not hide a locked recipe.
local function check_common_route(check, forbidden)
  local techs = { ["er-launch-complex"] = prototypes.technology["er-launch-complex"] }
  collect_ancestors("er-launch-complex", techs)
  local unlocked, missing = {}, {}
  for name, tech in pairs(techs) do
    if not (catalog.BY_NAME[name] and catalog.BY_NAME[name].is_core) or tech.hidden then
      missing[#missing + 1] = "tech:" .. name
    end
    for _, card in pairs(tech.research_unit_ingredients or {}) do
      if card.name == "er-card-control" or card.name == "er-card-optical" then
        missing[#missing + 1] = name .. ":" .. card.name
      end
    end
    for _, effect in ipairs(tech.effects or {}) do
      if effect.type == "unlock-recipe" then unlocked[effect.recipe] = true end
    end
  end
  for _, name in ipairs({
    "er-precision-frame", "er-iron-rod", "er-electric-motor", "steel-plate", "pipe", "pump", "concrete",
    "low-density-structure", "rocket-fuel", "processing-unit", "accumulator", "solar-panel", "radar",
    "offshore-pump", "storage-tank", "fast-inserter", "iron-chest", "substation", "cargo-landing-pad",
    "lubricant", "chemical-plant", "advanced-oil-processing", "er-distill-coal-tar", "er-coal-coking-gas",
    "er-propellant-umbilical", "er-launch-control-station", "er-launch-pad", "er-rocket-assembly-bay",
    "er-rocket-stage", "er-orbital-payload", "er-condition-propellant", "er-decode-orbital-telemetry"
  }) do
    local recipe = prototypes.recipe[name]
    if not recipe or recipe.hidden or not (recipe.enabled or unlocked[name]) then
      missing[#missing + 1] = "recipe:" .. name
    else
      for _, ing in pairs(recipe.ingredients) do
        if forbidden[ing.name] then missing[#missing + 1] = name .. ":" .. ing.name end
      end
    end
  end
  check(#missing == 0, "Ordinary ground route unlocks both oil sources, handling and flight recipes. Gaps: "
    .. table.concat(missing, ", "))
end

function M.run_static_audit(assert_true, tlog)
  tlog("=== PR-4e (#38 / #40): Modular Launch Complex, [CORE] Common-Material Reachability & Infinite SPM Audit ===")
  local is_sa = script.active_mods and script.active_mods["space-age"] ~= nil

  -- 1A. 4 Modular Launch Complex Buildings + Footprints, Module Slots & Beacon Isolation
  local bay = prototypes.entity["er-rocket-assembly-bay"]
  local umb = prototypes.entity["er-propellant-umbilical"]
  local ctrl = prototypes.entity["er-launch-control-station"]
  local pad = prototypes.entity["er-launch-pad"]

  assert_true(bay ~= nil and bay.type == "assembling-machine"
    and bay.module_inventory_size == 4 and bay.effect_receiver.uses_beacon_effects == false,
    "PR-4e Prototype: er-rocket-assembly-bay (5x5 assembling-machine, 4 mod slots, beacon_effects=false)")
  assert_true(umb ~= nil and umb.type == "assembling-machine"
    and umb.module_inventory_size == 2 and umb.effect_receiver.uses_beacon_effects == false,
    "PR-4e Prototype: er-propellant-umbilical (3x3 assembling-machine, 2 mod slots, beacon_effects=false)")
  assert_true(ctrl ~= nil and ctrl.type == "assembling-machine"
    and ctrl.module_inventory_size == 2 and (ctrl.get_max_circuit_wire_distance() or 0) >= 8,
    "PR-4e Prototype: er-launch-control-station (3x3 assembling-machine + R/G circuit wire telemetry)")
  assert_true(pad ~= nil and pad.type == "rocket-silo"
    and pad.rocket_parts_required == 20 and pad.module_inventory_size == 4
    and pad.effect_receiver.uses_beacon_effects == false,
    "PR-4e Prototype: er-launch-pad (9x9 rocket-silo, 20 modular stage integrations, 4 mod slots)")

  -- A hopper flag accidentally shared by these prototypes prevents inserters
  -- from delivering rocket fuel and payload ingredients in quality-only games.
  local reject = "no-automated-item-insertion"
  assert_true(bay and (bay.flags[reject] == true) == (script.active_mods.quality ~= nil)
    and umb and not umb.flags[reject] and ctrl and not ctrl.flags[reject] and pad and not pad.flags[reject],
    "Only the mixed-quality bay redirects insertion. Tower, station and pad accept native inserters")

  if is_sa then
    assert_true(pad ~= nil and pad.launch_to_space_platforms == true,
      "PR-4e Space Age (#40 Guard): er-launch-pad inherits launch_to_space_platforms == true")
  else
    assert_true(pad ~= nil and not pad.launch_to_space_platforms,
      "PR-4e Base/Quality: er-launch-pad launches orbital payloads directly without requiring Space Age platforms")
  end

  -- 1B. Legacy er-joint-trial-hub & monolithic vanilla rocket-silo safely hidden without prototype nil deletion
  local hub_e = prototypes.entity["er-joint-trial-hub"]
  local hub_i = prototypes.item["er-joint-trial-hub"]
  local hub_r = prototypes.recipe["er-joint-trial-hub"]
  local silo_e = prototypes.entity["rocket-silo"]
  local silo_r = prototypes.recipe["rocket-silo"]
  local rpart_r = prototypes.recipe["rocket-part"]
  assert_true(hub_e ~= nil and hub_i ~= nil and hub_r ~= nil
    and hub_e.hidden and hub_i.hidden and hub_r.hidden and not hub_r.enabled,
    "PR-4e Retirement: er-joint-trial-hub hidden from active recipes/Factoriopedia while preserved for v0.1.0 save migration")
  assert_true(silo_e ~= nil and silo_r ~= nil and rpart_r ~= nil
    and silo_r.hidden and not silo_r.enabled and rpart_r.hidden and not rpart_r.enabled,
    "PR-4e Overhaul: monolithic vanilla rocket-silo & rocket-part recipes hidden while keeping prototypes non-nil")

  -- 1C. Verify [CORE] Common-Material-Only Launch Complex Ingredients (0 specialty alloys, 0 O/C cards, 0 ONI/circuits)
  local specialty_set = {
    ["er-high-energy-matrix"] = true, ["er-superconducting-wire"] = true, ["er-thermal-coolant"] = true
  }
  for _, sid in ipairs(SPECIALTY_ALLOY_IDS) do specialty_set[sid] = true end

  if not is_sa then check_common_route(assert_true, specialty_set) end
  local core_aerospace_recipes = {
    "er-rocket-assembly-bay",
    "er-propellant-umbilical",
    "er-launch-control-station",
    "er-launch-pad",
    "er-rocket-stage",
    "er-condition-propellant",
    "er-orbital-payload",
    "er-launch-pad-integration"
  }
  local specialty_leaks = {}
  for _, rname in ipairs(core_aerospace_recipes) do
    local rp = prototypes.recipe[rname]
    if not rp then
      specialty_leaks[#specialty_leaks + 1] = rname .. ":missing"
    else
      for _, ing in pairs(rp.ingredients or {}) do
        if specialty_set[ing.name] then
          specialty_leaks[#specialty_leaks + 1] = rname .. ":" .. ing.name
        end
      end
    end
  end
  assert_true(#specialty_leaks == 0,
    "PR-4e [CORE] Common Materials: all 8 core launch complex & rocket recipes require ZERO specialty alloys or #36/#37 materials ("
    .. table.concat(specialty_leaks, ",") .. ")")

  -- Optional high-yield specialty-alloy & cryogenic routes exist alongside common [CORE] routes
  local stage_al = prototypes.recipe["er-rocket-stage-aluminum"]
  local stage_ti = prototypes.recipe["er-rocket-stage-titanium"]
  local prop_cryo = prototypes.recipe["er-condition-propellant-cryo"]
  local function yields(recipe, name, count)
    for _, item in pairs(recipe and recipe.products or {}) do
      if item.name == name and item.amount == count and (item.probability or 1) == 1 then return true end
    end
    return false
  end
  assert_true(yields(stage_al, "er-rocket-stage", 2) and yields(stage_ti, "er-rocket-stage", 3)
    and yields(prop_cryo, "er-conditioned-propellant", 200),
    "PR-4e Optional Payoff Routes: aluminum (2x) & titanium (3x) stage routes and cryo (2x) propellant route registered")

  -- Both crude-oil and oil-free coal-gasification [CORE] progression simulations reach all 4 launch complex buildings & launch inputs
  progression.run(assert_true)
  progression.run_oil_free(assert_true)

  -- 1D. Verify all 5 Multi-Discipline Infinite SPM Sinks post-launch
  for _, sink in ipairs(INFINITE_SINKS) do
    local tp = prototypes.technology[sink.name]
    local has_launch_prereq = tp and tp.prerequisites and tp.prerequisites["er-launch-complex"] ~= nil
    local actual_cards = {}
    for _, ing in ipairs((tp and tp.research_unit_ingredients) or {}) do
      actual_cards[ing.name] = true
    end
    local cards_ok = table_size(actual_cards) == #sink.cards
    for _, cid in ipairs(sink.cards) do
      if not actual_cards[cid] then cards_ok = false end
    end
    assert_true(tp ~= nil and tp.max_level >= 4000000000 and has_launch_prereq and cards_ok,
      string.format("PR-4e Infinite SPM Sink %s: gated behind er-launch-complex with exact multi-discipline cards", sink.name))
  end
end

-- ============================================================================
-- 2. Live Modular Launch Complex Integration, Arming/Fault Gates & Repeat Launches
--    Virgin Arena Zone: x in [304..358], y in [124..186] (OX = 460, OY = 150)
-- ============================================================================
local OX, OY = 460, 150
local function pt(x, y)
  return { x + OX, y + OY }
end

local function place(surface, spec)
  spec.force = spec.force or "player"
  spec.raise_built = true
  if spec.position and not spec._raw_pos then
    spec.position = pt(spec.position[1], spec.position[2])
  end
  return assert(surface.create_entity(spec), "PR-4e failed to place " .. tostring(spec.name))
end

function M.setup(surface, assert_true)
  surface.request_to_generate_chunks(pt(-128, 4), 4)
  surface.force_generate_chunk_requests()

  local tiles = {}
  for x = -156 + OX, -102 + OX do
    for y = -26 + OY, 36 + OY do
      tiles[#tiles + 1] = { name = "refined-concrete", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities({ pt(-156, -26), pt(-102, 36) })) do
    if e.valid and e.type ~= "character" then e.destroy() end
  end

  local pf = game.forces.player
  local is_sa = script.active_mods and script.active_mods["space-age"] ~= nil

  -- Dedicated isolated power grid A for Main Complex (Pad + Assembly Bays + Umbilical + Landing Pad)
  -- and switchable power grid B for Launch Control Station so we can test unpowered control station fault!
  local main_eei = surface.create_entity({ name = "electric-energy-interface", position = pt(-146.5, -18.5), force = pf })
  main_eei.electric_buffer_size = 1e9
  main_eei.power_production = 8e7 / 60
  main_eei.energy = 1e9
  for _, sp in ipairs({ { -140.0, -14.0 }, { -126.0, -14.0 }, { -140.0, 2.0 }, { -126.0, 2.0 }, { -126.0, 16.0 }, { -144.0, 14.0 } }) do
    surface.create_entity({ name = "substation", position = pt(sp[1], sp[2]), force = pf })
  end

  -- 1. Modular Heavy Launch Pad (9x9 centered at (-126.5, 0.5) -> occupies [-131..-122, -4..+5]):
  --    South propellant flange at (-126.5, +4.5) connects to pipe at (-126.5, +5.5)!
  local function fill_speed_modules(entity)
    local inv = entity and entity.get_module_inventory()
    if not inv then return end
    local mname = prototypes.item["speed-module-3"] and "speed-module-3"
      or (prototypes.item["speed-module"] and "speed-module")
    if mname then inv.insert({ name = mname, count = #inv }) end
  end

  local pad = place(surface, { name = "er-launch-pad", position = { -126.5, 0.5 } })
  pcall(function() pad.send_to_orbit_automatically = true end)
  fill_speed_modules(pad)

  -- 2. Propellant Umbilical Tower (3x3 centered at (-126.5, 8.5), facing NORTH):
  --    North output at (-126.5, 7.5) -> 2 pipes at (-126.5, 6.5) & (-126.5, 5.5) into Launch Pad South flange!
  --    West water inlet at (-127.5, 7.5) <- infinity-pipe at (-128.5, 7.5) (initially OFF at tick 1..85 to test propellant starvation!)
  local umb = place(surface, { name = "er-propellant-umbilical", position = { -126.5, 8.5 }, direction = N })
  umb.set_recipe("er-condition-propellant")
  fill_speed_modules(umb)
  umb.insert({ name = "rocket-fuel", count = 100 })
  local prop_p1 = place(surface, { name = "pipe", position = { -126.5, 6.5 } })
  local prop_p2 = place(surface, { name = "pipe", position = { -126.5, 5.5 } })
  local water_src = place(surface, { name = "infinity-pipe", position = { -128.5, 7.5 } })
  water_src.set_infinity_pipe_filter({ name = "water", percentage = 0.0, mode = "at-most" })

  -- 3. Rocket Stage Assembly Bay #1 (stages, centered at (-138.5, 0.5)) + Bay #2 (orbital payloads, centered at (-138.5, -8.5))
  local bay_stage = place(surface, { name = "er-rocket-assembly-bay", position = { -138.5, 0.5 } })
  bay_stage.set_recipe("er-rocket-stage")
  fill_speed_modules(bay_stage)
  bay_stage.insert({ name = "low-density-structure", count = 100 })
  bay_stage.insert({ name = "er-precision-frame", count = 50 })
  bay_stage.insert({ name = "steel-plate", count = 50 })
  local lube_src = place(surface, { name = "infinity-pipe", position = { -141.5, 0.5 } })
  lube_src.set_infinity_pipe_filter({ name = "lubricant", percentage = 1.0, temperature = 25, mode = "at-least" })

  -- Fast inserter + belt feeding live assembled stages from bay_stage East (-135.5, 0.5) -> Launch Pad West (-131.5, 0.5)
  place(surface, { name = "bulk-inserter", position = { -135.5, 0.5 }, direction = W })
  place(surface, { name = "transport-belt", position = { -134.5, 0.5 }, direction = E })
  place(surface, { name = "transport-belt", position = { -133.5, 0.5 }, direction = E })
  place(surface, { name = "transport-belt", position = { -132.5, 0.5 }, direction = E })
  place(surface, { name = "bulk-inserter", position = { -131.5, 0.5 }, direction = W })

  -- Also an automated Stage Buffer Chest + Bulk Inserter on North side (-126.5, -5.5 -> -126.5, -4.5)
  -- and Payload Loader on East side (-120.5, 0.5 -> -121.5, 0.5) so 2 consecutive automated launches complete briskly!
  local stage_chest = place(surface, { name = "steel-chest", position = { -126.5, -5.5 } })
  stage_chest.insert({ name = "er-rocket-stage", count = 60 })
  place(surface, { name = "bulk-inserter", position = { -126.5, -4.5 }, direction = N })

  local bay_payload = place(surface, { name = "er-rocket-assembly-bay", position = { -138.5, -8.5 } })
  bay_payload.set_recipe("er-orbital-payload")
  fill_speed_modules(bay_payload)
  bay_payload.insert({ name = "low-density-structure", count = 40 })
  bay_payload.insert({ name = "er-precision-frame", count = 30 })
  bay_payload.insert({ name = "processing-unit", count = 40 })
  bay_payload.insert({ name = "solar-panel", count = 20 })
  bay_payload.insert({ name = "accumulator", count = 20 })
  bay_payload.insert({ name = "radar", count = 4 })

  local payload_chest = place(surface, { name = "steel-chest", position = { -120.5, 0.5 } })
  payload_chest.insert({ name = "er-orbital-payload", count = 4 })
  place(surface, { name = "fast-inserter", position = { -121.5, 0.5 }, direction = E })

  -- Cargo Landing Pad on Nauvis to receive orbital cargo pods (`10x er-orbital-telemetry` per launch)
  local landing_pad = place(surface, { name = "cargo-landing-pad", position = { -114.0, -10.0 } })

  -- Space Age orbital platform target when `? space-age` is enabled (#40 Guard)
  local sa_platform = nil
  if is_sa then
    sa_platform = pf.create_space_platform({
      name = "er-aerospace-test-platform",
      planet = "nauvis",
      starter_pack = "space-platform-starter-pack"
    })
    if sa_platform then
      sa_platform.apply_starter_pack()
    end
  end

  -- 4. Place an OUT-OF-RANGE Launch Control Station first (distance = 30 tiles > 24 tiles at (-126.5, 30.5) + offset)
  --    so tick 30 proves `arm_state == "no_station"` and `pad.disabled_by_script == true`!
  local far_eei = surface.create_entity({ name = "electric-energy-interface", position = pt(-130.5, 30.5), force = pf })
  far_eei.electric_buffer_size = 1e8
  far_eei.power_production = 1e7 / 60
  far_eei.energy = 1e8
  surface.create_entity({ name = "small-electric-pole", position = pt(-128.5, 30.5), force = pf })
  local far_ctrl = place(surface, { name = "er-launch-control-station", position = { -126.5, 30.5 } })
  far_ctrl.set_recipe("er-decode-orbital-telemetry")

  -- Dedicated isolated power pole + EEI at (-110.5, 12.5) for our IN-RANGE Launch Control Station (distance = 19.2 tiles <= 24 tiles at (-111.5, 12.5))
  local ctrl_eei = surface.create_entity({ name = "electric-energy-interface", position = pt(-107.5, 12.5), force = pf })
  ctrl_eei.electric_buffer_size = 1e8
  ctrl_eei.power_production = 0
  ctrl_eei.energy = 0
  local ctrl_pole = surface.create_entity({ name = "small-electric-pole", position = pt(-109.5, 12.5), force = pf })

  -- Shaft-driven Research Center rig at (-146.5, 22.5) to verify decoded telemetry cards feed Infinite SPM Sinks!
  local spm_motor = place(surface, { name = "er-electric-motor", position = { -146.5, 14.5 }, direction = N })
  local spm_lab = place(surface, { name = "er-research-center", position = { -143.5, 14.5 }, direction = N })

  local cold = place(surface, {name="er-propellant-umbilical", position={-135.5,14.5}})
  pf.recipes["er-condition-propellant-cryo"].enabled = true
  cold.set_recipe("er-condition-propellant-cryo")
  cold.insert{name="rocket-fuel",count=2}
  cold.set_fluid(1,{name="water",amount=40,temperature=15})
  cold.set_fluid(4,{name="er-thermal-coolant",amount=30,temperature=15})

  remote.call(API, "get_aerospace_state", pad.unit_number)
  assert_true(pad.disabled_by_script == true,
    "PR-4e Initial Gate: er-launch-pad starts disarmed (disabled_by_script=true) when nearest control station is 30 > 24 tiles away")

  storage.er_aerospace_test = {
    surface = surface,
    is_sa = is_sa,
    pad = pad,
    umb = umb,
    cold = cold,
    prop_p1 = prop_p1,
    prop_p2 = prop_p2,
    water_src = water_src,
    bay_stage = bay_stage,
    bay_payload = bay_payload,
    payload_chest = payload_chest,
    landing_pad = landing_pad,
    sa_platform = sa_platform,
    far_ctrl = far_ctrl,
    ctrl_eei = ctrl_eei,
    ctrl_pole = ctrl_pole,
    ctrl = nil,
    spm_motor = spm_motor,
    spm_lab = spm_lab
  }
end

function M.step(tick, assert_true, tlog)
  local st = storage.er_aerospace_test
  if not st then return false end
  local s = st.surface
  local pad = st.pad

  -- --------------------------------------------------------------------------
  -- Tick 30: Verify >24-tile control station leaves pad disarmed (`no_station`),
  --          then place IN-RANGE (19.2 tiles <= 24) UNPOWERED control station!
  -- --------------------------------------------------------------------------
  if tick == 30 or tick == 55 then
    local info = remote.call(API,"get_entity_info",st.cold.unit_number)
    local gaps = table.concat(info.bottlenecks, " ")
    if tick == 30 then
      assert_true(gaps:find("er-thermal-coolant 0 / 30",1,true) ~= nil,
        "Warm coolant in the return pipe does not satisfy the inlet: "..gaps)
      st.cold.set_fluid(2,{name="er-thermal-coolant",amount=30,temperature=15})
    else
      assert_true(info.status_text == "Check inlet temperature" and gaps:find("15 °C",1,true) ~= nil
        and gaps:find("≤ -20 °C",1,true) ~= nil,
        "Warm inlet explains current and required temperature: "..gaps)
      st.cold.set_fluid(2,{name="er-thermal-coolant",amount=30,temperature=-20})
    end
  elseif tick == 100 then
    assert_true(st.cold.crafting_progress > 0, "A -20 C inlet resumes cryogenic propellant production")
  end

  if tick == 30 then
    local astate = remote.call(API, "get_aerospace_state", pad.unit_number)
    local info = remote.call(API, "get_entity_info", pad.unit_number)
    assert_true(astate ~= nil and astate.arm_state == "no_station" and pad.disabled_by_script == true
      and info ~= nil and info.status_level == "error" and (pad.rocket_parts or 0) == 0,
      "PR-4e 24-Tile Range Gate: control station at 30 tiles does NOT arm er-launch-pad (status=no_station)")

    -- Place in-range (distance = hypot(15, 12) = 19.21 <= 24 tiles) control station with 0 W power!
    local ctrl = place(s, { name = "er-launch-control-station", position = { -111.5, 12.5 } })
    ctrl.set_recipe("er-decode-orbital-telemetry")
    ctrl.energy = 0
    st.ctrl = ctrl
    remote.call(API, "get_aerospace_state", pad.unit_number)
    return false
  end

  -- --------------------------------------------------------------------------
  -- Tick 55: Verify UNPOWERED in-range control station reports `station_unpowered`
  --          and keeps pad paused, then power control station WITHOUT propellant!
  -- --------------------------------------------------------------------------
  if tick == 55 then
    st.ctrl.energy = 0
    remote.call(API, "get_aerospace_state", pad.unit_number)
    local astate = remote.call(API, "get_aerospace_state", pad.unit_number)
    local info = remote.call(API, "get_entity_info", pad.unit_number)
    assert_true(astate ~= nil and astate.arm_state == "station_unpowered" and pad.disabled_by_script == true
      and info ~= nil and info.status_level == "error" and (pad.rocket_parts or 0) == 0,
      "PR-4e Control Power Gate: unpowered Launch Control Center within 24 tiles pauses er-launch-pad with clear diagnostic")

    -- Power the in-range Launch Control Station, keeping Umbilical water OFF so propellant == 0!
    st.ctrl_eei.power_production = 2e7 / 60
    st.ctrl_eei.energy = 1e8
    remote.call(API, "get_aerospace_state", pad.unit_number)
    return false
  end

  -- --------------------------------------------------------------------------
  -- Tick 85: Verify Armed Pad with 0 Conditioned Propellant pauses at 0 parts
  --          with clear propellant-starvation diagnostic -> Turn ON Umbilical!
  -- --------------------------------------------------------------------------
  if tick == 85 then
    remote.call(API, "get_aerospace_state", pad.unit_number)
    local astate = remote.call(API, "get_aerospace_state", pad.unit_number)
    local info = remote.call(API, "get_entity_info", pad.unit_number)
    assert_true(astate ~= nil and astate.arm_state == "armed" and pad.disabled_by_script == false
      and (pad.rocket_parts or 0) == 0 and info ~= nil and info.status_level == "warn",
      "PR-4e Propellant Starvation Diagnostic: armed pad without er-conditioned-propellant waits at 0/20 stages with warn diagnostic")

    -- Turn ON water feed to Propellant Umbilical Tower so it pumps er-conditioned-propellant into Launch Pad!
    st.water_src.set_infinity_pipe_filter({ name = "water", percentage = 1.0, temperature = 15, mode = "at-least" })
    -- Also seed initial conditioned propellant batch in umbilical output pipe once umbilical crafts batch #1,
    -- while letting umbilical actively pump real batches!
    return false
  end

  -- --------------------------------------------------------------------------
  -- Tick 340: Verify Assembly Bay + Propellant Umbilical + Armed Pad Integrating Live,
  --           then Temporarily Remove Control Station Mid-Integration to Prove Non-Destructive Hold & Resume!
  -- --------------------------------------------------------------------------
  if tick == 340 then
    assert_true((st.bay_stage.products_finished or 0) >= 1 and (st.bay_payload.products_finished or 0) >= 1,
      string.format("PR-4e Assembly Bay Live: crafted %d er-rocket-stage & %d er-orbital-payload from common [CORE] materials",
        st.bay_stage.products_finished or 0, st.bay_payload.products_finished or 0))
    assert_true((st.umb.products_finished or 0) >= 1 and (pad.rocket_parts or 0) >= 1,
      string.format("PR-4e Umbilical -> Pad Live Integration: umbilical conditioned %d batches & pad integrated %d/20 stages",
        st.umb.products_finished or 0, pad.rocket_parts or 0))

    -- Destroy in-range control station (and far_ctrl is 30 tiles away) to prove mid-integration pause preserves rocket_parts!
    st.saved_parts_at_cut = pad.rocket_parts
    st.ctrl.destroy({ raise_destroy = true })
    st.ctrl = nil
    remote.call(API, "get_aerospace_state", pad.unit_number)
    assert_true(pad.disabled_by_script == true and pad.rocket_parts == st.saved_parts_at_cut,
      string.format("PR-4e Mid-Integration Control Loss: removing control station safely holds pad at %d/20 stages (0 loss)",
        st.saved_parts_at_cut))
    return false
  end

  -- --------------------------------------------------------------------------
  -- Tick 370: Rebuild Powered Control Station within 24 Tiles & Supply Continuous Propellant
  --           before priming the two accelerated dispatch events.
  -- --------------------------------------------------------------------------
  if tick == 370 then
    assert_true(pad.disabled_by_script == true,
      "PR-4e Hold Stability: pad remained safely paused while Launch Control Station was absent")

    local ctrl = place(s, { name = "er-launch-control-station", position = { -111.5, 12.5 } })
    ctrl.set_recipe("er-decode-orbital-telemetry")
    local cinv = ctrl.get_module_inventory()
    local mname = prototypes.item["speed-module-3"] and "speed-module-3"
      or (prototypes.item["speed-module"] and "speed-module")
    if cinv and mname then cinv.insert({ name = mname, count = #cinv }) end
    st.ctrl = ctrl

    local south_tee = place(s, { name = "infinity-pipe", position = { -125.5, 5.5 } })
    south_tee.set_infinity_pipe_filter({ name = "er-conditioned-propellant", percentage = 1.0, temperature = 5, mode = "at-least" })

    if (pad.rocket_parts or 0) < 19 then
      pad.rocket_parts = 19
    end
    return false
  end

  if tick == 380 then
    remote.call(API, "get_aerospace_state", pad.unit_number)
    assert_true(pad.disabled_by_script == false,
      "PR-4e Auto-Resume: restoring powered Launch Control Station within 24 tiles immediately resumed er-launch-pad")
    return false
  end

  -- In Space Age (`launch_to_space_platforms == true`), dispatch ready rockets to our Nauvis orbital platform automatically
  -- and prefill stage counts for this short event-only test in all presets.
  if tick > 385 and tick < 2050 and tick % 15 == 0 then
    local fstate = remote.call(API, "get_aerospace_state", "player")
    if fstate and fstate.launches == 1 and not st.relaunch_primed and (pad.rocket_parts or 0) >= 1 and (pad.rocket_parts or 0) < 19 then
      st.relaunch_primed = true
      pad.rocket_parts = 19
    end
    if st.is_sa and st.sa_platform and st.sa_platform.valid
      and pad.valid and not pad.disabled_by_script
      and pad.rocket_silo_status == defines.rocket_silo_status.rocket_ready then
      pcall(function() pad.use_transitional_requests = false end)
      local r_ent = pad.rocket
      local rinv = pad.get_inventory(defines.inventory.rocket_silo_rocket)
        or (r_ent and r_ent.valid and r_ent.get_inventory(defines.inventory.rocket))
      if rinv and rinv.is_empty() then
        rinv.insert({ name = "er-orbital-payload", count = 1 })
      elseif r_ent and r_ent.valid and r_ent.get_item_count() == 0 then
        r_ent.insert({ name = "er-orbital-payload", count = 1 })
      end
      pad.launch_rocket({
        type = defines.cargo_destination.space_platform,
        space_platform = st.sa_platform
      })
    end
  end

  -- Tick 1950: Queue post-launch Infinite SPM Sink `er-infinite-mechanical-drive`!
  if tick == 1950 then
    local pf = game.forces.player
    local inf_tech = pf.technologies["er-infinite-mechanical-drive"]
    if inf_tech and inf_tech.researched then
      inf_tech.researched = false
    end
    st.queued_inf = pf.add_research("er-infinite-mechanical-drive")
    st.spm_lab.insert({ name = "er-card-mechanical", count = 10 })
    st.spm_lab.insert({ name = "er-card-material", count = 10 })
    st.spm_lab.insert({ name = "er-card-fluid", count = 10 })
    return false
  end

  -- --------------------------------------------------------------------------
  -- Tick 2070: Final Assertions — First-Launch Ground Victory, Repeat Launch #2,
  --            Orbital Telemetry Decoding & Sustained Infinite SPM Research!
  -- --------------------------------------------------------------------------
  if tick == 2070 then
    local pf = game.forces.player
    local fstate = remote.call(API, "get_aerospace_state", "player")
    local summary = remote.call(API, "get_storage_summary")
    local ctrl_state = st.ctrl and st.ctrl.valid and remote.call(API, "get_aerospace_state", st.ctrl.unit_number) or nil

    assert_true(fstate ~= nil and fstate.victory == true and summary.ground_victory == true,
      "PR-4e First-Launch Ground Victory: first rocket launch from er-launch-pad achieved ground victory milestone")
    assert_true(fstate ~= nil and (fstate.launches or 0) >= 2 and (summary.rockets_launched or 0) >= 2,
      string.format("Accelerated launch event test: %d launches with prefilled stages (>= 2)",
        fstate and fstate.launches or 0))
    assert_true(ctrl_state ~= nil and (ctrl_state.telemetry_received or 0) >= 4
      and ((st.ctrl.products_finished or 0) >= 2
        or st.ctrl.get_output_inventory().get_item_count("er-card-mechanical") >= 2),
      string.format("PR-4e Orbital Downlink & Decoding: Launch Control Center received %d orbital telemetry packages & decoded multi-discipline cards (batches=%d)",
        ctrl_state and ctrl_state.telemetry_received or 0, st.ctrl and st.ctrl.products_finished or 0))

    if st.is_sa then
      assert_true(st.sa_platform ~= nil and st.sa_platform.valid and st.sa_platform.hub ~= nil,
        "Space Age dispatch fixture: orbital destination and hub are still valid")
    else
      local returned_telemetry = (st.landing_pad and st.landing_pad.valid
        and st.landing_pad.get_item_count("er-orbital-telemetry") or 0)
      for _, pod in ipairs(s.find_entities_filtered({ type = "cargo-pod" })) do
        if pod.valid then
          returned_telemetry = returned_telemetry + (pod.get_item_count("er-orbital-telemetry") or 0)
        end
      end
      assert_true(returned_telemetry >= 10,
        string.format("PR-4e Orbital Pod Return: %d er-orbital-telemetry packages returned via Nauvis Cargo Pod / Landing Pad",
          returned_telemetry))
    end

    assert_true(st.queued_inf == true
      and pf.current_research ~= nil and pf.current_research.name == "er-infinite-mechanical-drive"
      and not st.spm_lab.disabled_by_script and (pf.research_progress or 0) > 0,
      string.format("PR-4e Infinite SPM Sink Active: shaft-powered Research Center actively advancing er-infinite-mechanical-drive (progress=%.4f)",
        pf.research_progress or 0))

    tlog("=== End of accelerated aerospace event checks. See scenario summary for failures. ===")
    return true
  end

  return false
end

return M
