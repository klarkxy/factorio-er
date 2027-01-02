-- Keep the native toolbar and Tips & Tricks connected to the playable tree.
-- Apply after tech_progression has chosen the actual merges for this preset.
local M = {}

-- Starter builders can already carry out these orders. Match the original
-- gate as well as the shortcut name so other mods keep their own restrictions.
local starter_gates = {
  undo = "construction-robotics", redo = "construction-robotics",
  copy = "construction-robotics", cut = "construction-robotics", paste = "construction-robotics",
  ["import-string"] = "construction-robotics",
  ["give-blueprint"] = "construction-robotics", ["give-blueprint-book"] = "construction-robotics",
  ["give-deconstruction-planner"] = "construction-robotics",
  ["give-upgrade-planner"] = "construction-robotics",
  ["toggle-personal-roboport"] = "personal-roboport-equipment"
}

local function item_exists(raw, name)
  -- The native copy and cut tools are hidden copy-paste-tool prototypes.
  -- Remotes can be capsules, with no corresponding recipe or ordinary item.
  for kind in pairs(defines.prototypes.item) do
    if raw[kind] and raw[kind][name] then return true end
  end
  return false
end

local function relink_shortcut(raw, merged, id, shortcut)
  local old = shortcut.technology_to_unlock
  if not old then return end
  local starter = starter_gates[id] == old
  local target = merged[old]
  if id == "toggle-equipment-movement-bonus" and old == "exoskeleton-equipment" then
    -- Servo boots are available before vanilla exoskeletons.
    target = "er-work-suit"
  elseif id == "give-artillery-targeting-remote" and old == "artillery" then
    -- Space Age keeps its own artillery research for the wagon. The ground
    -- mount already fires the same shell and needs the same targeting tool.
    target = "er-modular-artillery"
  end
  if not starter and not target then return end

  if shortcut.action == "spawn-item" and not item_exists(raw, shortcut.item_to_spawn) then
    -- Factorio resolves item_to_spawn even on hidden shortcuts. Retain the ID
    -- for other references but leave no visible action or dangling item link.
    shortcut.hidden = true
    shortcut.action = "lua"
    shortcut.item_to_spawn = nil
    shortcut.associated_control_input = nil
    shortcut.technology_to_unlock = nil
    shortcut.unavailable_until_unlocked = nil
  elseif starter then
    shortcut.technology_to_unlock = nil
    shortcut.unavailable_until_unlocked = nil
  else
    shortcut.technology_to_unlock = target
  end
end

local function relink_trigger(trigger, merged, tip)
  if not trigger then return end
  if trigger.type == "research" then
    local old = trigger.technology
    if tip == "long-handed-inserters" and old == "automation" then
      -- This native lesson demonstrates the electric long-handed inserter.
      trigger.technology = "er-electric-distribution"
    elseif merged[old] then
      trigger.technology = merged[old]
    end
  end
  for _, child in ipairs(trigger.triggers or {}) do
    relink_trigger(child, merged, tip)
  end
end

function M.apply(merged, raw)
  raw = raw or data.raw
  for id, shortcut in pairs(raw.shortcut or {}) do
    relink_shortcut(raw, merged, id, shortcut)
  end
  for id, tip in pairs(raw["tips-and-tricks-item"] or {}) do
    relink_trigger(tip.trigger, merged, id)
    relink_trigger(tip.skip_trigger, merged, id)
  end
end

return M
