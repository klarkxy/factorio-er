-- The hub recipes define inserter filters and fluid ports. Native five-second
-- crafting stays off during a trial. Only this meter draws power and consumes
-- the items and fluids for each successful one-second sample.
local M = {}
local JOULES_PER_TICK = 5e6 / 60
local PORT = { steam = 1, ["er-thermal-coolant"] = 2 }
local EPSILON = 1e-6

local function stage_items(rec, returned)
  for _, stack in ipairs(returned or {}) do
    local quality = stack.quality or "normal"
    local key = stack.name .. "\0" .. quality
    local entry = rec.staged_items[key]
    if entry then
      entry.count = entry.count + stack.count
    else
      rec.staged_items[key] = { name = stack.name, quality = quality, count = stack.count }
    end
  end
end

local function restore_items(rec)
  local inv = rec.entity.get_inventory(defines.inventory.crafter_input)
  if not inv then return end
  for key, stack in pairs(rec.staged_items) do
    stack.count = stack.count - inv.insert(stack)
    if stack.count <= 0 then rec.staged_items[key] = nil end
  end
end

-- Between trials keep unused stacks with the hub. They feed the next run
-- automatically. The engineer can also collect them, even with a partial fit.
function M.collect(rec, player)
  if not (player and player.valid and player.force == rec.entity.force) then return false end
  for key, stack in pairs(rec.staged_items or {}) do
    stack.count = stack.count - player.insert(stack)
    if stack.count <= 0 then rec.staged_items[key] = nil end
  end
  if next(rec.staged_items or {}) then player.print({ "er-advanced.trial-inventory-full" }) end
  return true
end

-- Only physical dismantling needs a ground fallback.
function M.return_items(rec)
  local e = rec.entity
  if not (e and e.valid) then return end
  for _, stack in pairs(rec.staged_items or {}) do
    e.surface.spill_item_stack{
      position = e.position, stack = stack, enable_looted = true, allow_belts = false
    }
  end
  rec.staged_items = {}
end

-- set_recipe removes the fluid boxes in phase 1 and truncates large buffers
-- on smaller recipes. Store exactly what was removed, including temperature.
local function stage_fluids(rec)
  local e = rec.entity
  rec.staged_fluids = rec.staged_fluids or {}
  for i = 1, e.fluids_count do
    local f = e.get_fluid(i)
    if f and PORT[f.name] and f.amount > 0 then
      local taken = e.remove_fluid(i, f.amount)
      if taken and taken.amount > 0 then
        local old = rec.staged_fluids[f.name]
        if old then
          local sum = old.amount + taken.amount
          old.temperature = (old.temperature * old.amount + taken.temperature * taken.amount) / sum
          old.amount = sum
        else
          rec.staged_fluids[f.name] = taken
        end
      end
    end
  end
end

local function restore_fluids(rec)
  local e = rec.entity
  for name, f in pairs(rec.staged_fluids or {}) do
    local port = PORT[name]
    if port <= e.fluids_count then
      f.amount = f.amount - (e.add_fluid(port, f) or 0)
      if f.amount <= EPSILON then rec.staged_fluids[name] = nil end
    end
  end
end

local function matches(rec)
  local recipe, quality = rec.entity.get_recipe()
  return recipe and recipe.name == rec.expected_recipe and (not quality or quality.name == "normal")
end

local function switch_recipe(rec, wanted)
  stage_fluids(rec)
  stage_items(rec, rec.entity.set_recipe(wanted))
  if wanted then restore_items(rec) end
  restore_fluids(rec)
end

function M.phase(rec)
  rec.expected_recipe = "er-joint-trial-t" .. rec.tier .. "-p" .. rec.phase
  if not matches(rec) then switch_recipe(rec, rec.expected_recipe) end
end

function M.begin(rec)
  local e = rec.entity
  rec.staged_items = rec.staged_items or {}
  rec.staged_fluids = rec.staged_fluids or {}
  rec.was_disabled = e.disabled_by_script
  rec.was_locked = e.recipe_locked
  rec.draw = math.max(0, JOULES_PER_TICK - (e.electric_drain or 0))
  e.disabled_by_script = true
  e.recipe_locked = true
  -- Cancel pre-existing native work before using its inputs. Factorio returns
  -- the reserved batch along with the inventory when the recipe is cleared.
  if e.is_crafting() or e.crafting_progress > 0 then switch_recipe(rec, nil) end
  M.phase(rec)
end

function M.finish(rec)
  local e = rec.entity
  if e and e.valid then
    switch_recipe(rec, nil)
    e.recipe_locked = rec.was_locked or false
    e.disabled_by_script = rec.was_disabled or false
  end
  rec.expected_recipe, rec.draw, rec.interruption = nil, nil, nil
  rec.was_disabled, rec.was_locked = nil, nil
end

-- A hub buffers only a little over one tick of electricity. Check and debit
-- it every tick, including native idle drain in the 5 MW rating. An outage
-- invalidates the whole second, even if power returns just before settlement.
function M.sample(rec)
  local e = rec.entity
  if not e.disabled_by_script or not e.recipe_locked or not matches(rec) then
    rec.interruption = "recipe"
    e.disabled_by_script = true
    e.recipe_locked = true
    if e.is_crafting() or e.crafting_progress > 0 then switch_recipe(rec, nil) end
    M.phase(rec)
  elseif e.disabled_by_control_behavior or e.disabled_by_recipe or e.frozen then
    rec.interruption = "disabled"
  end
  local available = e.energy or 0
  e.energy = math.max(0, available - rec.draw)
  -- Drain is charged by the engine after our debit. It must still fit in
  -- the buffer: checking only the scripted part lets 4.9 MW pass for 5 MW.
  if available + EPSILON < JOULES_PER_TICK then
    rec.interruption = rec.interruption or "power"
  end
end

local function refund(rec, inv, taken, fluids)
  for _, stack in ipairs(taken) do
    stack.count = stack.count - inv.insert(stack)
    if stack.count > 0 then stage_items(rec, { stack }) end
  end
  for i, fluid in pairs(fluids) do rec.entity.add_fluid(i, fluid) end
end

-- Check the entire bill before touching inventory. No native craft-progress
-- fallback: a bad sample spends no materials and cannot count towards a phase.
function M.settle(rec, phase, scale)
  local interruption = rec.interruption
  rec.interruption = nil
  if interruption then
    return false, { { kind = interruption, name = interruption, have = 0, need = interruption == "power" and 5e6 or 1 } }
  end
  local e = rec.entity
  if next(rec.staged_items) then restore_items(rec) end
  if #phase.fluids > 0 and next(rec.staged_fluids) then restore_fluids(rec) end
  local inv = e.get_inventory(defines.inventory.crafter_input)
  local missing = {}
  for _, it in ipairs(phase.items) do
    local need = it.per_sec * scale
    local have = inv and inv.get_item_count({ name = it.name, quality = "normal" }) or 0
    if have < need then
      missing[#missing + 1] = { kind = "item", name = it.name, have = have, need = need }
    end
  end
  for i, fl in ipairs(phase.fluids) do
    local f = i <= e.fluids_count and e.get_fluid(i)
    local have = f and f.name == fl.name and f.amount or 0
    local need = fl.per_sec * scale
    if have < need then
      missing[#missing + 1] = { kind = "fluid", name = fl.name, have = have, need = need }
    end
  end
  if #missing > 0 then return false, missing end

  local taken, fluids = {}, {}
  for _, it in ipairs(phase.items) do
    local need = it.per_sec * scale
    local removed = inv.remove({ name = it.name, quality = "normal", count = need })
    if removed > 0 then taken[#taken + 1] = { name = it.name, quality = "normal", count = removed } end
    if removed ~= need then
      refund(rec, inv, taken, fluids)
      return false, { { kind = "item", name = it.name, have = removed, need = need } }
    end
  end
  for i, fl in ipairs(phase.fluids) do
    local need = fl.per_sec * scale
    local removed = e.remove_fluid(i, need)
    fluids[i] = removed
    if not removed or removed.amount + EPSILON < need then
      refund(rec, inv, taken, fluids)
      return false, { { kind = "fluid", name = fl.name, have = removed and removed.amount or 0, need = need } }
    end
  end

  local items = e.force.get_item_production_statistics(e.surface)
  for _, stack in ipairs(taken) do items.on_flow(stack.name, -stack.count) end
  if #fluids > 0 then
    local stats = e.force.get_fluid_production_statistics(e.surface)
    for _, f in ipairs(fluids) do stats.on_flow(f.name, -f.amount) end
  end
  return true
end

return M
