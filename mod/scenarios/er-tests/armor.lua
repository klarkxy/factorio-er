-- Run after the ER recipes are unlocked. No event handlers, live inventories or force changes.
local M = {}

local unlocks = {
  ["er-work-suit"] = { "er-work-suit", "er-thermal-pack", "er-flywheel-cell", "er-servo-boots" },
  ["er-mobility-armor"] = { "er-mobility-armor" },
  ["er-field-roboport"] = { "er-field-roboport" },
  ["er-flux-shield"] = { "er-flux-shield" },
  ["er-solar-concentrator"] = { "er-solar-concentrator" },
  ["er-engineering-exosuit"] = { "er-engineering-exosuit" },
  ["er-field-commissioning"] = {},
  ["er-field-engineering-1"] = {}
}

-- Check the guaranteed path, even if every recipe is already enabled on the test force.
local source_recipe = {
  ["er-superconducting-wire"] = "er-mag-superconducting-wire",
  ["er-high-energy-matrix"] = "er-beam-high-energy-matrix",
  ["er-engineering-data"] = "er-shaft-endurance-test"
}

local function prerequisites(technology)
  local ancestors, recipes = {}, {}
  local function visit(tech)
    for name, parent in pairs(tech.prerequisites) do
      if not ancestors[name] then
        ancestors[name] = true
        for _, effect in ipairs(parent.effects) do
          if effect.type == "unlock-recipe" then recipes[effect.recipe] = true end
        end
        visit(parent)
      end
    end
  end
  visit(technology)
  return ancestors, recipes
end

local function audit(check)
  local main = prerequisites(prototypes.technology["er-ground-joint-trial"])
  for name, recipes in pairs(unlocks) do
    local tech = prototypes.technology[name]
    check(tech and not main[name], name .. " is outside the ground trial path")
    if tech then
      local parents, available = prerequisites(tech)
      local function supplied(item)
        local source = source_recipe[item] or item
        local recipe = prototypes.recipe[source]
        if recipe and (recipe.enabled or available[source]) then
          for _, product in ipairs(recipe.products) do
            if product.name == item then return true end
          end
        end
        return false
      end
      local missing = {}
      for _, pack in ipairs(tech.research_unit_ingredients) do
        if not supplied(pack.name) then missing[#missing + 1] = pack.name end
      end
      local effects = {}
      for _, effect in ipairs(tech.effects) do
        if effect.type == "unlock-recipe" then effects[effect.recipe] = true end
      end
      for _, id in ipairs(recipes) do
        local recipe = prototypes.recipe[id]
        check(recipe and not recipe.enabled and effects[id] and game.forces.player.recipes[id].enabled,
          id .. " has a gated recipe unlocked by " .. name)
        if recipe then
          for _, part in ipairs(recipe.ingredients) do
            if not supplied(part.name) then missing[#missing + 1] = part.name end
          end
        end
      end
      if name == "er-field-roboport" and not supplied("construction-robot") then
        missing[#missing + 1] = "construction-robot"
      end
      local details = #missing > 0 and " (missing " .. table.concat(missing, ", ") .. ")" or ""
      check(#missing == 0, name .. " covers its inputs and research packs" .. details)
      check(not parents["rocket-silo"] and not parents["space-science-pack"] and not parents["military-science-pack"],
        name .. " requires only civilian ground research")
    end
  end
  local fitting = prototypes.technology["er-field-commissioning"].research_trigger
  check(fitting and fitting.type == "craft-item" and fitting.count == 1 and fitting.item.name == "er-engineering-exosuit",
    "Field fitting requires crafting an exosuit")
  check(prototypes.technology["er-field-engineering-1"].max_level == 3, "Extended reach stops after three levels")
end

local suits = {
  { "er-work-suit", 5, 5, 5 },
  { "er-mobility-armor", 6, 8, 20 },
  { "er-engineering-exosuit", 10, 10, 50 },
  { "modular-armor", 5, 5, 10 },
  { "power-armor", 6, 8, 20 },
  { "power-armor-mk2", 10, 10, 30 }
}
local layout = {
  { "er-thermal-pack", 0, 0 }, { "er-field-roboport", 2, 0 },
  { "er-flux-shield", 0, 2 }, { "er-solar-concentrator", 2, 2 },
  { "er-servo-boots", 4, 0 }, { "er-flywheel-cell", 4, 2 },
  { "solar-panel-equipment", 4, 3 }
}

local function fit(check, slot, spec)
  local name, width, height, bonus = table.unpack(spec)
  slot.set_stack({ name = name, count = 1 })
  local grid = slot.grid or slot.create_grid()
  check(grid and grid.width == width and grid.height == height and slot.prototype.get_inventory_size_bonus() == bonus,
    name .. " grid and inventory bonus")
  if not grid then return end
  local placed = {}
  for _, entry in ipairs(layout) do
    local id, x, y = table.unpack(entry)
    local result = prototypes.item[id].place_as_equipment_result
    local equipment = result and grid.put({ name = result.name, position = { x, y } })
    if equipment and equipment.name == id then
      placed[#placed + 1] = equipment
    else
      check(false, name .. " cannot install " .. id)
    end
  end
  check(#placed == #layout and grid.max_shield == 80 and grid.battery_capacity == 3000000,
    name .. " accepts the mixed 5x5 layout with an 80 HP shield and 3 MJ reserve")
  check(not grid.put({ name = "er-flywheel-cell", position = { 1, 1 } }), name .. " rejects overlapping equipment")
  for _, equipment in ipairs(placed) do
    local id = equipment.name
    local removed = grid.take({ equipment = equipment })
    if not removed or removed.name ~= id or removed.count ~= 1 then
      check(false, name .. " failed to return " .. id)
    end
  end
  check(grid.count() == 0, name .. " returns the complete loadout")
  slot.clear()
end

-- Two detached stacks also exercise quality-enabled games without touching the player's armor.
local function swap_loadouts(check, inv)
  local quality = prototypes.quality.rare and "rare" or "normal"
  inv[1].set_stack({ name = "er-mobility-armor", quality = quality })
  inv[2].set_stack({ name = "power-armor" })
  local grid = inv[1].grid or inv[1].create_grid()
  local pack = grid.put({ name = "er-thermal-pack", quality = quality, position = { 0, 0 } })
  local cell = grid.put({ name = "er-flywheel-cell", quality = quality, position = { 2, 0 } })
  pack.burner.inventory.insert({ name = "coal", count = 4 })
  cell.energy = 1000000
  inv[1].swap_stack(inv[2])
  local stored = inv[2].grid
  check(inv[1].name == "power-armor" and inv[2].name == "er-mobility-armor" and stored
    and stored.get({ 0, 0 }).burner.inventory.get_item_count("coal") == 4
    and stored.get({ 2, 0 }).quality.name == quality and stored.available_in_batteries == 1000000,
    "Swapping armor retains fuel, charge and " .. quality .. " equipment")
end

function M.run(check)
  local inv = game.create_inventory(2)
  local ok, err = pcall(function()
    audit(check)
    for _, suit in ipairs(suits) do fit(check, inv[1], suit) end
    swap_loadouts(check, inv)
  end)
  inv.destroy()
  if not ok then check(false, "Armor checks interrupted by " .. tostring(err)) end
end

return M
