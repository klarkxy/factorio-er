-- Reachability with no ship salvage, no starter devices and no unrelated
-- technology. This checks the existence of compatible, supplied production
-- paths, not throughput, placement, or the quantity delivered by a live line.
local M = {}

local function count_fluids(parts)
  local count = 0
  for _, part in pairs(parts) do if part.type == "fluid" then count = count + 1 end end
  return count
end

local function category_name(key, value)
  if type(key) == "string" then return key end
  return type(value) == "string" and value or value.name
end

function M.handcraftable(recipe)
  local hand = prototypes.entity.character.crafting_categories
  for key, value in pairs(recipe.categories) do
    if hand[category_name(key, value)] then return true end
  end
  return false
end

local function index()
  local machines = {}
  local function add(item, proto)
    if not proto or not proto.crafting_categories then return end
    local input, output = 0, 0
    for _, box in pairs(proto.fluidbox_prototypes or {}) do
      if box.production_type ~= "output" then input = input + 1 end
      if box.production_type ~= "input" then output = output + 1 end
    end
    local machine = {
      item = item, input = input, output = output,
      electric = proto.electric_energy_source_prototype ~= nil,
      thermal = proto.heat_energy_source_prototype ~= nil
    }
    for key, value in pairs(proto.crafting_categories) do
      local category = category_name(key, value)
      machines[category] = machines[category] or {}
      table.insert(machines[category], machine)
    end
  end
  add("character", prototypes.entity.character)
  for id, item in pairs(prototypes.item) do add(id, item.place_result) end

  local recipes, initial, rewards = {}, {}, {}
  for id, recipe in pairs(prototypes.recipe) do
    if not recipe.hidden and not id:match("%-recycling$") then
      local input, output = count_fluids(recipe.ingredients), count_fluids(recipe.products)
      local tools = {}
      for key, value in pairs(recipe.categories) do
        local category = category_name(key, value)
        for _, machine in ipairs(machines[category] or {}) do
          if machine.input >= input and machine.output >= output then tools[#tools + 1] = machine end
        end
      end
      recipes[id] = { ingredients = recipe.ingredients, products = recipe.products, tools = tools }
      if recipe.enabled then initial[id] = true end
    end
  end
  for id, tech in pairs(prototypes.technology) do
    rewards[id] = {}
    for _, effect in ipairs(tech.effects or {}) do
      if effect.type == "unlock-recipe" and recipes[effect.recipe] then
        table.insert(rewards[id], effect.recipe)
      end
    end
  end
  return recipes, initial, rewards
end

local function present(list, stock)
  for _, part in pairs(list or {}) do if not stock[part.name] then return false end end
  return true
end

local function can_work(recipe, stock)
  for _, tool in ipairs(recipe.tools) do
    if stock[tool.item] and (not tool.electric or stock["er-generator"] and stock["small-electric-pole"])
      and (not tool.thermal or stock["er-firebox"])
      and (tool.item ~= "er-optical-processor" or stock["er-solar-heliostat"]) then return true end
  end
  return false
end

local function ready(tech, stock, done)
  if not present(tech.prerequisites, done) then return false end
  local trigger = tech.research_trigger
  if not trigger then
    return stock["er-research-center"] and stock["er-windmill"] and present(tech.research_unit_ingredients, stock)
  end
  local target = trigger.item or trigger.fluid or trigger.entity
  if not target then return false end
  return stock[type(target) == "string" and target or target.name]
end

function M.run(check, parents)
  local recipes, initial, rewards = index()
  local function route(goal, products, dry)
    local stock = {
      character = true, stone = true, wood = true, coal = true,
      ["iron-ore"] = true, ["copper-ore"] = true
    }
    local pending, done, enabled = { [goal] = true }, {}, table.deepcopy(initial)
    for name in pairs(parents[goal]) do pending[name] = true end

    -- Only ordinary dry resources are seeded. Oil is deliberately unavailable.
    local changed = true
    while changed do
      changed = false
      if not dry and stock["offshore-pump"] then stock.water = true end
      if stock.water and stock["er-heat-boiler"] and stock["er-heat-pipe"] and stock["er-firebox"] then
        stock.steam = true
      end
      for name in pairs(enabled) do
        local r = recipes[name]
        if (name ~= "steel-plate" or stock["er-combustion-chamber"])
          and present(r.ingredients, stock) and can_work(r, stock) then
          for _, product in pairs(r.products) do stock[product.name] = true end
          enabled[name], changed = nil, true
        end
      end
      for name in pairs(pending) do
        if ready(prototypes.technology[name], stock, done) then
          for _, recipe in ipairs(rewards[name]) do enabled[recipe] = true end
          pending[name], done[name], changed = nil, true, true
        end
      end
    end

    local missing = {}
    for name in pairs(pending) do missing[#missing + 1] = name end
    for _, name in ipairs(products) do if not stock[name] then missing[#missing + 1] = name end end
    check(#missing == 0, goal .. " from raw materials and its own prerequisites (missing: "
      .. table.concat(missing, ", ") .. ")")
  end

  route("er-continuous-logistics", { "transport-belt", "underground-belt", "splitter", "er-mechanical-inserter" }, true)
  route("er-early-defense", { "er-mechanical-turret", "gun-turret", "stone-wall" }, true)
  route("er-electrification", { "er-generator", "small-electric-pole", "electronic-circuit" }, true)
  route("er-continuous-metallurgy", { "er-generator", "er-casting-machine", "er-molten-iron" }, true)
  route("er-railway-transport", { "locomotive", "train-stop", "cargo-wagon" }, true)
  route("er-maritime-shipping", { "er-port", "er-cargo-ship", "er-tanker-barge" })
  route("er-industrial-optics", { "er-card-optical", "er-laser-emitter" }, true)
  route("er-sequence-control", { "er-card-control", "er-step-sequencer" }, true)
  route("er-industrial-modules", { "er-mod-high-speed-bearing", "er-mod-thermal-insulation" }, true)
  route("er-field-robotics-grid", { "roboport", "construction-robot", "passive-provider-chest", "storage-chest" })
  route("rocketry", { "rocket", "rocket-launcher" })
  route("er-modular-artillery", { "er-heavy-artillery", "artillery-shell" })
  route("er-launch-complex", { "er-launch-pad", "er-launch-control-station", "er-rocket-stage",
    "er-orbital-payload", "er-conditioned-propellant" })

  for _, name in ipairs({ "speed-module", "productivity-module", "efficiency-module" }) do
    route(name, { name })
    if not script.active_mods["space-age"] then route(name .. "-3", { name .. "-3" }) end
  end
  if script.active_mods.quality then
    route("quality-module", { "quality-module", "er-mod-precision-metrology" })
    if not script.active_mods["space-age"] then route("quality-module-3", { "quality-module-3" }) end
  end
end

return M
