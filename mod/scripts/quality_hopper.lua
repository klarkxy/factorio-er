-- Factorio: Megastructures — Issue #27 (PR-2d): Mixed-Quality Input Hopper Runtime
-- Active ONLY when `script.active_mods["quality"]` is loaded!
-- Pure Base mode (`not script.active_mods["quality"]`): zero hoppers spawned, zero events bound, zero runtime cost.
--
-- Design & Engine Boundaries (`master_design_spec.md` §5.4 & `engine_and_art_feasibility.md` §5.1):
--   1. Co-located hidden `er-quality-hopper*` (`ContainerPrototype`, `with_filters_and_bar`) sits over each
--      eligible non-burner ER crafting machine (`"no-automated-item-insertion"`).
--   2. Allocates `3` slots per solid recipe ingredient via `hopper_inv.set_filter(slot, { name = item_name })`
--      (`quality = nil` so C++ inserters & loaders seamlessly insert ALL qualities `normal..legendary`!)
--      and caps unused slots via `hopper_inv.set_bar(3 * n_solid + 1)`.
--   3. Event-driven batch feeding on `LuaRecipePrototype.on_crafted_event` (`raise_on_crafted = true`)
--      + 15-tick wakeup scan ONLY over starved hoppers / recipe changes (`0` `on_tick` polling while running!).
--   4. Deducts ingredients **lowest quality first** (`normal -> uncommon -> rare -> epic -> legendary`),
--      records `base_q = min(consumed_qualities)`, feeds a normal-equivalent craft batch into `crafter_input`,
--      rolls probabilistic uplift from `base_q` using `entity.effects.quality` across `LuaQualityPrototype.next`
--      / `next_probability` / `chain_probability`, and sets `entity.result_quality = rolled_q` as soon as C++
--      starts the craft (`entity.is_crafting() == true`), reusing `last_batch_base_q` on `event.bonus == true`
--      productivity completions!
--   5. Zero-loss, zero-duplication lifecycle hygiene: player/robot mining transfers 100% of hopper items into
--      `event.buffer`; recipe changes and destruction return/spill 100% of hopper items cleanly.

local inspect = require("scripts.util.inspector")
local fmods = require("scripts.util.facility_modules")

local M = {}

local bus = nil

local HAS_QUALITY_MOD = (script and script.active_mods and script.active_mods["quality"] ~= nil) or false
local SLOTS_PER_INGREDIENT = 3
local FURNACE_OPEN_SLOTS = 5
local CAP_SENTINEL_ITEM = "er-hopper-cap"

local HOPPER_PROTO_BY_MACHINE = {
  -- 2x2 non-burner crafting machines
  ["er-basic-smelter"]        = "er-quality-hopper-2",
  -- 3x3 non-burner crafting machines
  ["er-central-smelter"]      = "er-quality-hopper",
  ["er-mechanical-assembler"] = "er-quality-hopper",
  ["er-precision-lathe"]      = "er-quality-hopper",
  ["er-crusher-screener"]     = "er-quality-hopper",
  ["er-casting-machine"]      = "er-quality-hopper",
  ["er-rolling-mill"]         = "er-quality-hopper",
  ["er-distillation-stage"]   = "er-quality-hopper",
  ["er-optical-processor"]    = "er-quality-hopper",
  ["er-magnetic-sorter"]      = "er-quality-hopper",
  ["er-induction-heater"]     = "er-quality-hopper",
  ["er-particle-target"]      = "er-quality-hopper",
  ["er-chemical-reactor"]     = "er-quality-hopper",
  ["er-polymerizer"]          = "er-quality-hopper",
  ["er-electrolyzer"]         = "er-quality-hopper",
  ["er-bioreactor"]           = "er-quality-hopper",
  ["er-scrap-recycler"]       = "er-quality-hopper",
  -- 4x4 non-burner crafting machines
  ["er-blast-furnace"]        = "er-quality-hopper-4",
  ["er-rocket-assembly-bay"]  = "er-quality-hopper-4"
}

local ORDERED_QUALITIES = nil
local QUALITY_LEVEL = nil
local FURNACE_RECIPES_BY_CAT = nil

local function ensure_caches()
  if ORDERED_QUALITIES then return end
  ORDERED_QUALITIES = {}
  QUALITY_LEVEL = {}

  if prototypes and prototypes.quality then
    local seen = {}
    local cur = prototypes.quality["normal"]
    while cur do
      if not seen[cur.name] then
        seen[cur.name] = true
        ORDERED_QUALITIES[#ORDERED_QUALITIES + 1] = cur.name
        QUALITY_LEVEL[cur.name] = cur.level or (#ORDERED_QUALITIES - 1)
      end
      cur = cur.next
    end
    local extras = {}
    for qname, qproto in pairs(prototypes.quality) do
      if not seen[qname] and not qproto.hidden then
        extras[#extras + 1] = qproto
      end
    end
    table.sort(extras, function(a, b) return (a.level or 0) < (b.level or 0) end)
    for i = 1, #extras do
      local qp = extras[i]
      ORDERED_QUALITIES[#ORDERED_QUALITIES + 1] = qp.name
      QUALITY_LEVEL[qp.name] = qp.level or 0
    end
  end
  if #ORDERED_QUALITIES == 0 then
    ORDERED_QUALITIES[1] = "normal"
    QUALITY_LEVEL["normal"] = 0
  end

  -- Pre-index 1-item-ingredient furnace recipes by category for auto-selecting smelters
  FURNACE_RECIPES_BY_CAT = {}
  if prototypes and prototypes.recipe then
    for rname, rproto in pairs(prototypes.recipe) do
      if not rproto.hidden and not rname:match("%-recycling$") then
        local item_ings = {}
        local has_fluid_ing = false
        for _, ing in ipairs(rproto.ingredients or {}) do
          if ing.type == "item" then
            item_ings[#item_ings + 1] = { name = ing.name, amount = ing.amount }
          elseif ing.type == "fluid" then
            has_fluid_ing = true
          end
        end
        if #item_ings == 1 and not has_fluid_ing then
          local ing = item_ings[1]
          local cats = rproto.categories or (rproto.category and { [rproto.category] = true }) or {}
          for k, v in pairs(cats) do
            local cname = (type(k) == "string") and k or (type(v) == "string" and v or v.name)
            if cname then
              local cmap = FURNACE_RECIPES_BY_CAT[cname]
              if not cmap then
                cmap = {}
                FURNACE_RECIPES_BY_CAT[cname] = cmap
              end
              if not cmap[ing.name] then
                cmap[ing.name] = { recipe_name = rname, item_name = ing.name, amount = ing.amount }
              end
            end
          end
        end
      end
    end
  end
end

local function get_qh()
  local er = bus.storage.get()
  local qh = er.quality_hoppers
  if type(qh) ~= "table" then
    qh = {}
    er.quality_hoppers = qh
  end
  if type(qh.by_machine) ~= "table" then qh.by_machine = {} end
  if type(qh.starved) ~= "table" then qh.starved = {} end
  if type(qh.pending_quality) ~= "table" then qh.pending_quality = {} end
  return qh
end

local function min_quality_name(q_a, q_b)
  if not q_a then return q_b end
  if not q_b then return q_a end
  local la = QUALITY_LEVEL[q_a] or 0
  local lb = QUALITY_LEVEL[q_b] or 0
  return (la <= lb) and q_a or q_b
end

-- Roll Factorio 2.1 probabilistic quality uplift chain starting from `base_q_name`
local function roll_quality_chain(base_q_name, q_effect, force)
  ensure_caches()
  local base_name = (base_q_name and prototypes.quality[base_q_name]) and base_q_name or "normal"
  local q_bonus = tonumber(q_effect) or 0.0
  if q_bonus <= 0.0 then
    return base_name
  end

  local cur = prototypes.quality[base_name]
  if not (cur and cur.next) then
    return base_name
  end
  if force and force.valid and force.is_quality_unlocked and not force.is_quality_unlocked(cur.next) then
    return base_name
  end

  local p_first = math.min(1.0, q_bonus * (cur.next_probability or 1.0))
  if math.random() >= p_first then
    return base_name
  end

  cur = cur.next
  local guard = 0
  while cur and cur.next and guard < 8 do
    guard = guard + 1
    if force and force.valid and force.is_quality_unlocked and not force.is_quality_unlocked(cur.next) then
      break
    end
    local p_chain = (cur.chain_probability or 0.1) * (cur.next_probability or 1.0)
    if p_chain <= 0 or math.random() >= p_chain then
      break
    end
    cur = cur.next
  end

  return cur.name
end

local function evacuate_stack(spec, target_inv, surface, position, force)
  local rem = spec.count or 0
  if rem <= 0 or spec.name == CAP_SENTINEL_ITEM then return end
  if target_inv and target_inv.valid then
    local ins = target_inv.insert({
      name = spec.name,
      count = rem,
      quality = spec.quality or "normal"
    })
    rem = rem - (ins or 0)
  end
  if rem > 0 and surface and surface.valid and position then
    surface.spill_item_stack({
      position = position,
      stack = {
        name = spec.name,
        count = rem,
        quality = spec.quality or "normal"
      },
      enable_looted = true,
      force = force,
      allow_belts = false
    })
  end
end

local function count_item_any_quality(inv, item_name)
  local total = 0
  for slot = 1, #inv do
    local st = inv[slot]
    if st and st.valid_for_read and st.name == item_name then
      total = total + st.count
    end
  end
  return total
end

-- Defragment identical (name, quality) partial stacks inside `inv` so distinct qualities always keep free slots
local function compact_hopper_stacks(inv, max_slot)
  local limit = math.min(#inv, max_slot or #inv)
  for i = 1, limit do
    local a = inv[i]
    if a and a.valid_for_read then
      local max_sz = (a.prototype and a.prototype.stack_size) or 50
      if a.count < max_sz then
        local aq = (a.quality and a.quality.name) or "normal"
        for j = i + 1, limit do
          local b = inv[j]
          if b and b.valid_for_read and b.name == a.name and ((b.quality and b.quality.name) or "normal") == aq then
            local room = max_sz - a.count
            if room > 0 then
              local move = math.min(room, b.count)
              a.count = a.count + move
              if b.count <= move then
                b.clear()
              else
                b.count = b.count - move
              end
            end
            if a.count >= max_sz then break end
          end
        end
      end
    end
  end
end

-- Resolve furnace recipe for a given candidate input item on `ent`
local function resolve_furnace_recipe(ent, item_name)
  ensure_caches()
  local eproto = ent.prototype
  local cats = eproto and eproto.crafting_categories or {}
  local f_recipes = ent.force and ent.force.valid and ent.force.recipes or nil

  -- Check specialized categories before base `smelting`
  for _, cat in ipairs({ "er-induction-smelting", "er-central-smelting", "smelting" }) do
    if cats[cat] then
      local cmap = FURNACE_RECIPES_BY_CAT[cat]
      local entry = cmap and cmap[item_name]
      if entry then
        if (not f_recipes) or (f_recipes[entry.recipe_name] and f_recipes[entry.recipe_name].enabled) then
          return entry
        end
      end
    end
  end
  for cat in pairs(cats) do
    local cmap = FURNACE_RECIPES_BY_CAT[cat]
    local entry = cmap and cmap[item_name]
    if entry then
      if (not f_recipes) or (f_recipes[entry.recipe_name] and f_recipes[entry.recipe_name].enabled) then
        return entry
      end
    end
  end
  return nil
end

-- Throttle per-ingredient hopper slots once `hopper_inv` already holds `>= max(4 * ing.amount, 6)` items
-- of that ingredient across all qualities, preventing a single inserter pulling from a shared multi-item
-- chest/wagon from stuffing 300 of ingredient #1 and starving ingredient #2/#3 (mirrors native assembler
-- overload multiplier with zero sentinel items ever inserted into the inventory!).
local function sync_hopper_backpressure(rec)
  local hopper = rec and rec.hopper
  if not (hopper and hopper.valid) then return end
  local hinv = hopper.get_inventory(defines.inventory.chest)
  if not hinv then return end
  local solid_ings = rec.solid_ings
  if not solid_ings or #solid_ings == 0 then return end

  local max_ings = math.floor(#hinv / SLOTS_PER_INGREDIENT)
  local n_ings = math.min(#solid_ings, max_ings)
  for k = 1, n_ings do
    local ing = solid_ings[k]
    local cap_limit = math.max(2 * ing.amount, 3)
    local have = count_item_any_quality(hinv, ing.name)
    local want_filter = (have >= cap_limit) and CAP_SENTINEL_ITEM or ing.name
    local base_slot = (k - 1) * SLOTS_PER_INGREDIENT
    for s = 1, SLOTS_PER_INGREDIENT do
      local cur_f = hinv.get_filter(base_slot + s)
      local cur_fname = cur_f and cur_f.name or nil
      if cur_fname ~= want_filter then
        hinv.set_filter(base_slot + s, { name = want_filter })
      end
    end
  end
end

-- Configure `3` unfiltered-quality slots per solid ingredient (`set_bar(3 * n + 1)`) and evacuate any
-- incompatible items when an assembling machine's recipe changes or clears (0 item loss / 0 duplication!).
local function sync_assembler_filters(rec, target_inv)
  local ent = rec.entity
  local hopper = rec.hopper
  if not (ent and ent.valid and hopper and hopper.valid) then return end
  local hinv = hopper.get_inventory(defines.inventory.chest)
  if not hinv then return end

  local recipe, recipe_quality = ent.get_recipe()
  local refunded_stacks = nil
  -- Shared crafting categories keep `can_set_quality = true` for non-hopper vanilla machines;
  -- on hopper-managed ER machines, normalize any non-normal recipe selection back to `"normal"`
  -- so normal-equivalent batch feeding works seamlessly while refunding any held items cleanly!
  if recipe and recipe_quality and recipe_quality.name ~= "normal" then
    local refunded = ent.set_recipe(recipe.name, "normal")
    recipe = ent.get_recipe()
    if type(refunded) == "table" then
      refunded_stacks = {}
      for k, v in pairs(refunded) do
        if type(v) == "table" and v.name and (v.count or 0) > 0 then
          refunded_stacks[#refunded_stacks + 1] = {
            name = v.name,
            count = v.count,
            quality = (type(v.quality) == "table" and v.quality.name) or v.quality or "normal"
          }
        elseif type(k) == "string" and type(v) == "number" and v > 0 then
          refunded_stacks[#refunded_stacks + 1] = { name = k, count = v, quality = "normal" }
        end
      end
    end
  end
  local rname = recipe and recipe.name or nil

  if rec.recipe_name == rname and rec.filters_ready and not refunded_stacks then
    compact_hopper_stacks(hinv, (rec.active_slots or 0))
    sync_hopper_backpressure(rec)
    return
  end

  if ent.unit_number then
    get_qh().pending_quality[ent.unit_number] = nil
  end

  -- Extract all existing items from hopper before re-filtering slots
  local saved = {}
  if refunded_stacks then
    for i = 1, #refunded_stacks do
      saved[#saved + 1] = refunded_stacks[i]
    end
  end
  for slot = 1, #hinv do
    local st = hinv[slot]
    if st and st.valid_for_read then
      if st.name ~= CAP_SENTINEL_ITEM then
        saved[#saved + 1] = {
          name = st.name,
          count = st.count,
          quality = (st.quality and st.quality.name) or "normal"
        }
      end
      st.clear()
    end
  end

  -- Clear all filters and open full bar temporarily while re-configuring
  hinv.set_bar()
  for slot = 1, #hinv do
    hinv.set_filter(slot, nil)
  end

  local solid_ings = {}
  local needed_set = {}
  if recipe then
    for _, ing in ipairs(recipe.ingredients or {}) do
      if ing.type == "item" then
        solid_ings[#solid_ings + 1] = { name = ing.name, amount = ing.amount }
        needed_set[ing.name] = true
      end
    end
  end

  local max_ings = math.floor(#hinv / SLOTS_PER_INGREDIENT)
  local n_ings = math.min(#solid_ings, max_ings)
  local active_slots = n_ings * SLOTS_PER_INGREDIENT

  for k = 1, n_ings do
    local iname = solid_ings[k].name
    local base_slot = (k - 1) * SLOTS_PER_INGREDIENT
    for s = 1, SLOTS_PER_INGREDIENT do
      -- Leave `quality = nil` so C++ natively accepts normal..legendary into these 3 slots!
      hinv.set_filter(base_slot + s, { name = iname })
    end
  end
  hinv.set_bar(active_slots + 1)

  -- Re-insert still-needed ingredients; return/spill incompatible or overflow stacks cleanly!
  for i = 1, #saved do
    local sp = saved[i]
    if needed_set[sp.name] and active_slots > 0 then
      local ins = hinv.insert({ name = sp.name, count = sp.count, quality = sp.quality })
      if (ins or 0) < sp.count then
        evacuate_stack(
          { name = sp.name, count = sp.count - (ins or 0), quality = sp.quality },
          target_inv, ent.surface, ent.position, ent.force
        )
      end
    else
      evacuate_stack(sp, target_inv, ent.surface, ent.position, ent.force)
    end
  end

  rec.recipe_name = rname
  rec.solid_ings = solid_ings
  rec.active_slots = active_slots
  rec.filters_ready = true
  sync_hopper_backpressure(rec)
end

local function sync_furnace_filters(rec, locked_item_name)
  local hopper = rec.hopper
  if not (hopper and hopper.valid) then return end
  local hinv = hopper.get_inventory(defines.inventory.chest)
  if not hinv then return end

  if locked_item_name then
    if rec.locked_furnace_item ~= locked_item_name or not rec.filters_ready then
      hinv.set_bar()
      for slot = 1, #hinv do
        if slot <= SLOTS_PER_INGREDIENT then
          hinv.set_filter(slot, { name = locked_item_name })
        else
          hinv.set_filter(slot, nil)
        end
      end
      hinv.set_bar(SLOTS_PER_INGREDIENT + 1)
      rec.locked_furnace_item = locked_item_name
      rec.active_slots = SLOTS_PER_INGREDIENT
      rec.filters_ready = true
    end
    compact_hopper_stacks(hinv, SLOTS_PER_INGREDIENT)
  else
    if rec.locked_furnace_item ~= nil or not rec.filters_ready then
      hinv.set_bar()
      for slot = 1, #hinv do
        hinv.set_filter(slot, nil)
      end
      hinv.set_bar(FURNACE_OPEN_SLOTS + 1)
      rec.locked_furnace_item = nil
      rec.active_slots = FURNACE_OPEN_SLOTS
      rec.filters_ready = true
    end
    compact_hopper_stacks(hinv, FURNACE_OPEN_SLOTS)
  end
end

-- Deduct `need_count` of `item_name` from `hinv` LOWEST QUALITY FIRST (`normal..legendary`)
-- Returns `min_consumed_quality_name`
local function deduct_lowest_quality_first(hinv, item_name, need_count)
  ensure_caches()
  local rem = need_count
  local min_q = nil

  for i = 1, #ORDERED_QUALITIES do
    if rem <= 0 then break end
    local qname = ORDERED_QUALITIES[i]
    local avail = hinv.get_item_count({ name = item_name, quality = qname })
    if avail > 0 then
      local take = math.min(rem, avail)
      local removed = hinv.remove({ name = item_name, count = take, quality = qname })
      if removed > 0 then
        rem = rem - removed
        min_q = min_quality_name(min_q, qname)
      end
    end
  end

  return min_q or "normal", (rem <= 0)
end

-- Attempt to stage 1 craft batch from `hopper_inv` into `crafter_input` when machine is ready for its next batch.
-- `from_crafted_event == true` when called inside `on_crafted_event` (`event.bonus == false`) on tick `cur_tick`.
local function try_feed_next_batch(unit, rec, from_crafted_event, cur_tick, target_inv)
  local qh = get_qh()
  local ent = rec and rec.entity
  local hopper = rec and rec.hopper
  if not (ent and ent.valid and hopper and hopper.valid) then
    qh.by_machine[unit] = nil
    qh.starved[unit] = nil
    qh.pending_quality[unit] = nil
    return false
  end

  local hinv = hopper.get_inventory(defines.inventory.chest)
  local cinv = ent.get_inventory(defines.inventory.crafter_input)
  if not (hinv and cinv) then return false end

  local solid_ings = nil

  if ent.type == "furnace" then
    -- Determine active smeltable item from `cinv` or `hinv`
    local chosen_entry = nil
    if not cinv.is_empty() then
      for slot = 1, #cinv do
        local st = cinv[slot]
        if st and st.valid_for_read then
          chosen_entry = resolve_furnace_recipe(ent, st.name)
          if chosen_entry then break end
        end
      end
    end

    if (not from_crafted_event) and ent.is_crafting() then
      qh.starved[unit] = nil
      return false
    end

    if not chosen_entry then
      local partial_item = nil
      -- Count the contents across qualities once. Empty furnaces are common
      -- after loading a save, before any prototype cache has been populated.
      for slot = 1, math.min(#hinv, FURNACE_OPEN_SLOTS) do
        local st = hinv[slot]
        if st and st.valid_for_read then
          local entry = resolve_furnace_recipe(ent, st.name)
          if entry then
            partial_item = partial_item or st.name
            local have_cinv = cinv.get_item_count(st.name)
            local have_hinv = count_item_any_quality(hinv, st.name)
            if have_cinv + have_hinv >= entry.amount then
              chosen_entry = entry
              break
            end
          else
            -- Non-smeltable junk accidentally dropped into an open furnace slot: spill out so furnace never clogs!
            local junk = {
              name = st.name,
              count = st.count,
              quality = (st.quality and st.quality.name) or "normal"
            }
            st.clear()
            evacuate_stack(junk, target_inv, ent.surface, ent.position, ent.force)
          end
        end
      end

      if not chosen_entry then
        if hinv.is_empty() then
          sync_furnace_filters(rec, nil)
        elseif partial_item then
          sync_furnace_filters(rec, partial_item)
        end
        qh.starved[unit] = true
        return false
      end
    end

    sync_furnace_filters(rec, chosen_entry.item_name)
    solid_ings = { { name = chosen_entry.item_name, amount = chosen_entry.amount } }
  else
    sync_assembler_filters(rec, target_inv)
    solid_ings = rec.solid_ings
    if not solid_ings or #solid_ings == 0 then
      qh.starved[unit] = nil
      return false
    end
    if (not from_crafted_event) and ent.is_crafting() then
      qh.starved[unit] = nil
      return false
    end
  end

  -- Check how many items `cinv` still needs to reach 1 full craft batch
  local needs = {}
  local total_need_from_hopper = 0
  local used_existing_normal_in_cinv = false

  for k = 1, #solid_ings do
    local ing = solid_ings[k]
    local in_cinv = cinv.get_item_count(ing.name)
    if in_cinv > 0 then
      used_existing_normal_in_cinv = true
    end
    local need = math.max(0, ing.amount - in_cinv)
    needs[k] = need
    total_need_from_hopper = total_need_from_hopper + need
    if need > 0 then
      local avail_hinv = count_item_any_quality(hinv, ing.name)
      if avail_hinv < need then
        qh.starved[unit] = true
        return false
      end
    end
  end

  -- If `crafter_input` already holds a full craft batch (e.g. direct `entity.insert(...)` or pre-staged batch),
  -- mark unstarved without touching `hopper_inv` and clear any stale `pending_quality` from an earlier hopper feed.
  if total_need_from_hopper <= 0 then
    qh.starved[unit] = nil
    qh.pending_quality[unit] = nil
    return false
  end

  -- Verify `crafter_input` can accept the normal-equivalent items before deducting from `hopper_inv`
  for k = 1, #solid_ings do
    local need = needs[k]
    if need > 0 then
      if not cinv.can_insert({ name = solid_ings[k].name, count = need, quality = "normal" }) then
        qh.starved[unit] = true
        return false
      end
    end
  end

  -- Deduct exact batch from `hopper_inv` (lowest quality first!) and insert normal-equivalent batch into `cinv`
  local base_q = used_existing_normal_in_cinv and "normal" or nil
  for k = 1, #solid_ings do
    local need = needs[k]
    if need > 0 then
      local ing_name = solid_ings[k].name
      local ing_min_q = deduct_lowest_quality_first(hinv, ing_name, need)
      base_q = min_quality_name(base_q, ing_min_q)
      local inserted = cinv.insert({ name = ing_name, count = need, quality = "normal" })
      if (inserted or 0) < need then
        -- Safety fallback: never lose items even if `crafter_input` unexpectedly accepted fewer items
        evacuate_stack(
          { name = ing_name, count = need - (inserted or 0), quality = ing_min_q },
          nil, ent.surface, ent.position, ent.force
        )
      end
    end
  end

  base_q = base_q or "normal"
  rec.last_batch_base_q = base_q
  rec.batches_fed = (rec.batches_fed or 0) + 1

  -- Roll probabilistic quality uplift from `base_q` using `entity.effects.quality`
  local q_effect = (ent.effects and ent.effects.quality) or 0.0
  local rolled_q = roll_quality_chain(base_q, q_effect, ent.force)
  rec.last_rolled_q = rolled_q

  local tick_now = cur_tick or (game and game.tick) or 0
  qh.pending_quality[unit] = {
    quality = rolled_q,
    base_q = base_q,
    after_tick = from_crafted_event and tick_now or (tick_now - 1)
  }
  qh.starved[unit] = nil

  if ent.type == "furnace" and hinv.is_empty() then
    sync_furnace_filters(rec, nil)
  elseif ent.type ~= "furnace" then
    sync_hopper_backpressure(rec)
  end

  return true
end

local function spawn_or_ensure_hopper(entity)
  if not HAS_QUALITY_MOD then return nil end
  if not (entity and entity.valid and entity.unit_number) then return nil end
  local hproto_name = HOPPER_PROTO_BY_MACHINE[entity.name]
  if not hproto_name then return nil end
  if not (prototypes and prototypes.entity and prototypes.entity[hproto_name]) then return nil end

  local qh = get_qh()
  local unit = entity.unit_number
  local existing = qh.by_machine[unit]
  if existing and existing.hopper and existing.hopper.valid then
    existing.entity = entity
    if math.abs(existing.hopper.position.x - entity.position.x) > 1e-3
      or math.abs(existing.hopper.position.y - entity.position.y) > 1e-3 then
      existing.hopper.teleport(entity.position)
    end
    try_feed_next_batch(unit, existing, false, (game and game.tick) or 0, nil)
    return existing
  end

  local hopper = entity.surface.create_entity({
    name = hproto_name,
    position = entity.position,
    force = entity.force,
    create_build_effect_smoke = false,
    raise_built = false
  })
  if not (hopper and hopper.valid) then return nil end
  hopper.destructible = false
  hopper.operable = false

  local rec = {
    entity = entity,
    hopper = hopper,
    hopper_unit = hopper.unit_number,
    machine_name = entity.name,
    recipe_name = nil,
    solid_ings = {},
    active_slots = 0,
    filters_ready = false,
    last_batch_base_q = "normal",
    last_rolled_q = "normal",
    batches_fed = 0
  }
  qh.by_machine[unit] = rec
  qh.starved[unit] = true

  if entity.type == "furnace" then
    sync_furnace_filters(rec, nil)
  else
    sync_assembler_filters(rec, nil)
  end
  try_feed_next_batch(unit, rec, false, (game and game.tick) or 0, nil)
  return rec
end

-- ============================================================================
-- Dynamic `on_crafted_event` Registration (Factorio 2.1.28 `raise_on_crafted = true`)
-- ============================================================================

local function on_recipe_crafted(event)
  if not HAS_QUALITY_MOD then return end
  local ent = event and event.entity
  if not (ent and ent.valid and ent.unit_number) then return end
  local qh = get_qh()
  local unit = ent.unit_number
  local rec = qh.by_machine[unit]
  if not rec then return end

  if event.bonus then
    -- Productivity bonus craft completed mid-cycle: preserve / re-roll quality from `last_batch_base_q`!
    if ent.is_crafting() then
      local base_q = rec.last_batch_base_q or "normal"
      local q_effect = (ent.effects and ent.effects.quality) or 0.0
      local rolled_q = roll_quality_chain(base_q, q_effect, ent.force)
      ent.result_quality = rolled_q
    end
  else
    -- Main craft completed: immediately feed the next batch from `hopper_inv` with 0 tick gap!
    try_feed_next_batch(unit, rec, true, event.tick, nil)
  end
end

if HAS_QUALITY_MOD and prototypes and prototypes.recipe then
  local crafted_event_ids = {}
  local seen_ev = {}
  for _, rproto in pairs(prototypes.recipe) do
    local ev_id = rproto.on_crafted_event
    if ev_id and not seen_ev[ev_id] then
      seen_ev[ev_id] = true
      crafted_event_ids[#crafted_event_ids + 1] = ev_id
    end
  end
  if #crafted_event_ids > 0 then
    table.sort(crafted_event_ids)
    script.on_event(crafted_event_ids, on_recipe_crafted)
  end
end

-- ============================================================================
-- Lifecycle & Event-Driven Runtime Hooks
-- ============================================================================

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.on_init()
  if not HAS_QUALITY_MOD then return end
  ensure_caches()
  get_qh()
end

local function bounds_center(b)
  if b and b.x1 and b.x2 and b.y1 and b.y2 then
    return { x = (b.x1 + b.x2 + 1) * 0.5, y = (b.y1 + b.y2 + 1) * 0.5 }
  end
  return nil
end

local function destroy_and_evacuate_hopper(rec, target_buf, surf_fallback, pos_fallback, force_fallback)
  local hopper = rec and rec.hopper
  if not (hopper and hopper.valid) then return end
  local hsurf = surf_fallback or hopper.surface
  local hpos = pos_fallback or hopper.position
  local hforce = force_fallback or hopper.force
  local hinv = hopper.get_inventory(defines.inventory.chest)
  if hinv and not hinv.is_empty() then
    for slot = 1, #hinv do
      local st = hinv[slot]
      if st and st.valid_for_read then
        local spec = {
          name = st.name,
          count = st.count,
          quality = (st.quality and st.quality.name) or "normal"
        }
        st.clear()
        evacuate_stack(spec, target_buf, hsurf, hpos, hforce)
      end
    end
    hinv.clear()
  end
  hopper.destroy()
end

-- Recipe names are stable save identifiers. Their solid ingredients can
-- change independently. Only compare on migration, not on each feeding tick.
local function same_inputs(rec)
  local recipe = rec.entity.get_recipe()
  if not recipe then return rec.recipe_name == nil end
  if recipe.name ~= rec.recipe_name then return false end
  local inputs, count = rec.solid_ings or {}, 0
  for _, ing in ipairs(recipe.ingredients) do
    if ing.type == "item" then
      count = count + 1
      local old = inputs[count]
      if not old or old.name ~= ing.name or old.amount ~= ing.amount then return false end
    end
  end
  return count == #inputs
end

function M.on_configuration_changed()
  local er = bus.storage.get()
  if not HAS_QUALITY_MOD then
    -- If `quality` mod was disabled on an existing save, evacuate & destroy any lingering hoppers first
    local old_qh = er.quality_hoppers
    if type(old_qh) == "table" and type(old_qh.by_machine) == "table" then
      for _, rec in pairs(old_qh.by_machine) do
        local ent = rec and rec.entity
        local surf = (ent and ent.valid and ent.surface) or nil
        local pos = (ent and ent.valid and ent.position) or nil
        local force = (ent and ent.valid and ent.force) or nil
        destroy_and_evacuate_hopper(rec, nil, surf, pos, force)
      end
    end
    er.quality_hoppers = { by_machine = {}, starved = {}, pending_quality = {} }
    return
  end

  ensure_caches()
  local qh = get_qh()

  -- Prune stale records whose parent machine no longer exists
  for unit, rec in pairs(qh.by_machine) do
    if not (rec and rec.entity and rec.entity.valid) then
      destroy_and_evacuate_hopper(rec, nil, nil, nil, nil)
      qh.by_machine[unit] = nil
      qh.starved[unit] = nil
      qh.pending_quality[unit] = nil
    elseif rec.entity.type == "assembling-machine" and not same_inputs(rec) then
      -- Force the normal inventory-preserving refilter on the pass below.
      -- Do not clear pending quality on unrelated in-progress crafts.
      rec.filters_ready = false
    end
  end

  -- Ensure every tracked eligible ER crafting machine has its paired hopper
  for _, erec in pairs(er.entities or {}) do
    if erec and erec.entity and erec.entity.valid and HOPPER_PROTO_BY_MACHINE[erec.entity.name] then
      spawn_or_ensure_hopper(erec.entity)
    end
  end
end

function M.on_built(entity)
  if not HAS_QUALITY_MOD then return end
  if entity and entity.valid and HOPPER_PROTO_BY_MACHINE[entity.name] then
    spawn_or_ensure_hopper(entity)
  end
end

function M.on_removed(entity, unit_number, surface_index, bounds, event)
  local target_buf = (event and event.buffer and event.buffer.valid) and event.buffer or nil
  local surf = (entity and entity.valid and entity.surface)
    or (surface_index and game and game.surfaces[surface_index]) or nil
  local pos = (entity and entity.valid and entity.position)
    or bounds_center(bounds) or nil
  local force = (entity and entity.valid and entity.force) or nil

  -- 1. Return/spill any 2-slot proxy modules on `er-generator` or `er-thermal-accumulator`
  if unit_number then
    local er = bus.storage.get()
    if er.facility_modules and er.facility_modules[unit_number] then
      fmods.eject_modules(entity, unit_number, target_buf, surf, pos)
    end
  end

  if not unit_number then return end
  local er = bus.storage.get()
  local qh = er.quality_hoppers
  local rec = qh and qh.by_machine and qh.by_machine[unit_number]
  if not rec then return end

  -- Clear registry state FIRST so duplicate removal events can never duplicate items
  qh.by_machine[unit_number] = nil
  if qh.starved then qh.starved[unit_number] = nil end
  if qh.pending_quality then qh.pending_quality[unit_number] = nil end

  destroy_and_evacuate_hopper(rec, target_buf, surf, pos, force)
end

function M.on_rotated(entity)
  if not HAS_QUALITY_MOD then return end
  if not (entity and entity.valid and entity.unit_number) then return end
  local rec = get_qh().by_machine[entity.unit_number]
  if rec and rec.hopper and rec.hopper.valid then
    rec.hopper.teleport(entity.position)
  end
end

function M.on_settings_pasted(event)
  if not HAS_QUALITY_MOD then return end
  local dst = event and event.destination
  if not (dst and dst.valid and dst.unit_number) then return end
  local rec = get_qh().by_machine[dst.unit_number]
  if not rec then return end
  local player = event.player_index and game.get_player(event.player_index) or nil
  local pinv = (player and player.valid) and player.get_main_inventory() or nil
  try_feed_next_batch(dst.unit_number, rec, false, (game and game.tick) or 0, pinv)
end

function M.on_controls_changed(entity)
  if not HAS_QUALITY_MOD then return end
  if not (entity and entity.valid and entity.unit_number) then return end
  local rec = get_qh().by_machine[entity.unit_number]
  if rec then
    try_feed_next_batch(entity.unit_number, rec, false, (game and game.tick) or 0, nil)
  end
end

function M.on_gui_closed(event)
  if not HAS_QUALITY_MOD then return end
  local ent = event and event.entity
  if not (ent and ent.valid and ent.unit_number) then return end
  local rec = get_qh().by_machine[ent.unit_number]
  if not rec then return end
  local player = event.player_index and game.get_player(event.player_index) or nil
  local pinv = (player and player.valid) and player.get_main_inventory() or nil
  try_feed_next_batch(ent.unit_number, rec, false, (game and game.tick) or 0, pinv)
end

-- O(1) empty-table check while running: applies `entity.result_quality` on the exact tick C++ starts the craft!
function M.on_tick(tick)
  if not HAS_QUALITY_MOD then return end
  local pq_map = storage.er and storage.er.quality_hoppers and storage.er.quality_hoppers.pending_quality
  if not pq_map or next(pq_map) == nil then
    return
  end

  local by_machine = storage.er.quality_hoppers.by_machine
  for unit, pq in pairs(pq_map) do
    local rec = by_machine and by_machine[unit]
    local ent = rec and rec.entity
    if not (ent and ent.valid) then
      pq_map[unit] = nil
    elseif tick > (pq.after_tick or -1) and ent.is_crafting() then
      ent.result_quality = pq.quality
      pq_map[unit] = nil
    end
  end
end

-- Runs ONLY every 15 ticks right BEFORE `mechanical_step` so newly arrived items wake starved machines
-- and sync with rigid-shaft readiness on the exact same mechanical step (0 steady-state `on_tick` polling!).
function M.update_starved(tick)
  if not HAS_QUALITY_MOD then return end
  local qh = get_qh()

  -- 1. Check recipe changes & manually emptied `crafter_input` buffers across all tracked hopper machines
  for unit, rec in pairs(qh.by_machine) do
    local ent = rec.entity
    if ent and ent.valid then
      if ent.type == "assembling-machine" then
        local cur_r, cur_rq = ent.get_recipe()
        local cur_rname = cur_r and cur_r.name or nil
        if cur_rname ~= rec.recipe_name or (cur_r and cur_rq and cur_rq.name ~= "normal") then
          sync_assembler_filters(rec, nil)
          qh.starved[unit] = true
        end
      end
      if not ent.is_crafting() then
        local cinv = ent.get_inventory(defines.inventory.crafter_input)
        if cinv and cinv.is_empty() then
          qh.pending_quality[unit] = nil
          if not qh.starved[unit] then
            qh.starved[unit] = true
          end
        end
      end
    else
      local hpos = (rec.hopper and rec.hopper.valid and rec.hopper.position) or nil
      local hsurf = (rec.hopper and rec.hopper.valid and rec.hopper.surface.index) or nil
      M.on_removed(nil, unit, hsurf, hpos and { x1 = math.floor(hpos.x), x2 = math.floor(hpos.x), y1 = math.floor(hpos.y), y2 = math.floor(hpos.y) } or nil, nil)
    end
  end

  -- 2. Scan ONLY starved machines waiting for enough mixed-quality ingredients
  if next(qh.starved) == nil then
    return
  end
  local starved_units = {}
  for unit in pairs(qh.starved) do
    starved_units[#starved_units + 1] = unit
  end
  table.sort(starved_units)

  for i = 1, #starved_units do
    local unit = starved_units[i]
    local rec = qh.by_machine[unit]
    if rec then
      try_feed_next_batch(unit, rec, false, tick, nil)
    else
      qh.starved[unit] = nil
    end
  end
end

-- ============================================================================
-- Inspector Enrichment & Scenario / Test Introspection APIs
-- ============================================================================

function M.enrich_inspector_info(unit_number, info, localised)
  if not HAS_QUALITY_MOD or not (unit_number and info) then
    return info
  end
  local qh = get_qh()
  local rec = qh.by_machine[unit_number]
  if not (rec and rec.hopper and rec.hopper.valid) then
    return info
  end

  local T = inspect.translator(localised, "er-drive")
  if rec.entity and rec.entity.valid and rec.entity.type == "assembling-machine" then
    local cur_r, cur_rq = rec.entity.get_recipe()
    if (cur_r and cur_r.name or nil) ~= rec.recipe_name or (cur_r and cur_rq and cur_rq.name ~= "normal") then
      sync_assembler_filters(rec, nil)
    end
  end
  local hinv = rec.hopper.get_inventory(defines.inventory.chest)
  local contents_str = T("none", "None")
  if hinv and not hinv.is_empty() then
    local parts = {}
    for slot = 1, #hinv do
      local st = hinv[slot]
      if st and st.valid_for_read and st.name ~= CAP_SENTINEL_ITEM then
        local qn = (st.quality and st.quality.name) or "normal"
        parts[#parts + 1] = string.format("[item=%s,quality=%s] ×%d", st.name, qn, st.count)
      end
    end
    if #parts > 0 then
      contents_str = table.concat(parts, " ")
    end
  end

  info.metrics = info.metrics or {}
  info.metrics[#info.metrics + 1] = {
    label = T("quality-hopper", "Mixed-Quality Hopper"),
    value = contents_str
  }
  info.metrics[#info.metrics + 1] = {
    label = T("batch-base-quality", "Batch Base Quality"),
    value = string.format("[quality=%s] %s", rec.last_batch_base_q or "normal", rec.last_batch_base_q or "normal")
  }
  return info
end

function M.get_hopper_state(unit_number)
  if not HAS_QUALITY_MOD or not unit_number then return nil end
  local qh = get_qh()
  local rec = qh.by_machine[unit_number]
  if not rec then return nil end
  if rec.entity and rec.entity.valid and rec.entity.type == "assembling-machine" then
    local cur_r, cur_rq = rec.entity.get_recipe()
    if (cur_r and cur_r.name or nil) ~= rec.recipe_name or (cur_r and cur_rq and cur_rq.name ~= "normal") then
      sync_assembler_filters(rec, nil)
    end
  end
  local items = {}
  local total_count = 0
  local bar = nil
  if rec.hopper and rec.hopper.valid then
    local hinv = rec.hopper.get_inventory(defines.inventory.chest)
    if hinv then
      bar = hinv.get_bar()
      for slot = 1, #hinv do
        local st = hinv[slot]
        if st and st.valid_for_read and st.name ~= CAP_SENTINEL_ITEM then
          local qn = (st.quality and st.quality.name) or "normal"
          items[#items + 1] = { slot = slot, name = st.name, quality = qn, count = st.count }
          total_count = total_count + st.count
        end
      end
    end
  end
  return {
    hopper_valid = (rec.hopper and rec.hopper.valid) or false,
    hopper_name = (rec.hopper and rec.hopper.valid and rec.hopper.name) or nil,
    hopper_unit = rec.hopper_unit,
    recipe_name = rec.recipe_name,
    active_slots = rec.active_slots,
    bar = bar,
    starved = qh.starved[unit_number] == true,
    pending_quality = qh.pending_quality[unit_number] and qh.pending_quality[unit_number].quality or nil,
    last_batch_base_q = rec.last_batch_base_q,
    last_rolled_q = rec.last_rolled_q,
    batches_fed = rec.batches_fed or 0,
    total_count = total_count,
    items = items
  }
end

function M.get_hopper_count()
  if not HAS_QUALITY_MOD then return 0 end
  return table_size(get_qh().by_machine)
end

return M
