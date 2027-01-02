-- Native shortcuts are exposed by LuaPrototypes. The tip trigger trees and
-- unavailable_until_unlocked are data-stage only in Factorio 2.1.28.
local links = require("__engineering-revolution__/prototypes/technology_links")
local M = {}

local function runtime_shortcuts(check)
  local function expect(id, action, gate, tool)
    local s = prototypes.shortcut[id]
    local tech = s and s.technology_to_unlock
    local item = s and s.item_to_spawn
    check(s and not s.hidden and s.action == action
      and (tech and tech.name or nil) == gate
      and (not tech or (tech.enabled and not tech.hidden))
      and (item and item.name or nil) == tool,
      "[TECH-LINKS] " .. id .. " uses " .. (gate or "the starter kit") .. (tool and " / " .. tool or ""))
  end

  for _, name in ipairs({ "undo", "redo", "paste", "import-string", "toggle-personal-roboport" }) do
    expect(name, name)
  end
  expect("copy", "spawn-item", nil, "copy-paste-tool")
  expect("cut", "spawn-item", nil, "cut-paste-tool")
  for _, item in ipairs({ "blueprint", "blueprint-book", "deconstruction-planner", "upgrade-planner" }) do
    expect("give-" .. item, "spawn-item", nil, item)
  end
  expect("toggle-equipment-movement-bonus", "toggle-equipment-movement-bonus", "er-work-suit")
  expect("give-copper-wire", "spawn-item", "er-electrification", "copper-wire")
  expect("give-red-wire", "spawn-item", "er-oni-automation", "red-wire")
  expect("give-green-wire", "spawn-item", "er-oni-automation", "green-wire")
  expect("give-artillery-targeting-remote", "spawn-item", "er-modular-artillery", "artillery-targeting-remote")

  local function grants(tech, recipe)
    local t = prototypes.technology[tech]
    if not (t and t.enabled and not t.hidden) then return false end
    for _, effect in pairs(t.effects or {}) do
      if effect.type == "unlock-recipe" and effect.recipe == recipe then return true end
    end
    return false
  end
  check(prototypes.item["er-starter-roboport"] ~= nil and grants("er-work-suit", "er-servo-boots")
    and grants("er-modular-artillery", "er-heavy-artillery") and grants("er-modular-artillery", "artillery-shell"),
    "[TECH-LINKS] The port, first movement equipment, gun and ammunition exist at their toolbar gates")
  if script.active_mods["space-age"] then
    check(grants("artillery", "artillery-wagon")
      and grants("personal-roboport-mk2-equipment", "personal-roboport-mk2-equipment")
      and not grants("artillery", "artillery-shell"),
      "[TECH-LINKS] Native planetary technologies retain the wagon and Mk2 port independently of ground targeting")
  end

  expect("toggle-alt-mode", "toggle-alt-mode")
  expect("give-spidertron-remote", "spawn-item", "spidertron", "spidertron-remote")
  expect("give-discharge-defense-remote", "spawn-item", "discharge-defense-equipment", "discharge-defense-remote")
  if script.active_mods["elevated-rails"] then
    expect("toggle-tall-entity-visibility", "toggle-tall-entity-visibility", "elevated-rail")
  end
end

local function trigger_and_item_cases(check)
  local merged = {
    ["construction-robotics"] = "er-field-robotics-grid",
    ["circuit-network"] = "er-oni-automation",
    ["automated-rail-transportation"] = "er-railway-transport",
    automation = "er-continuous-logistics"
  }
  local function research(name) return { type = "research", technology = name } end
  local branch = { type = "and", triggers = {
    research("automated-rail-transportation"), { type = "build-entity", entity = "straight-rail", count = 20 }
  } }
  local tip = {
    trigger = { type = "or", triggers = { research("gate"), branch } },
    skip_trigger = { type = "sequence", triggers = { research("circuit-network"), research("space-science-pack") } },
    simulation = { init = "construction-robotics" }
  }
  local shortcuts = {
    copy = { action = "spawn-item", item_to_spawn = "copy-paste-tool", technology_to_unlock = "construction-robotics" },
    ["give-blueprint"] = { action = "spawn-item", item_to_spawn = "missing", technology_to_unlock = "construction-robotics" },
    ["give-artillery-targeting-remote"] = { action = "spawn-item", item_to_spawn = "artillery-targeting-remote",
      technology_to_unlock = "artillery", unavailable_until_unlocked = true },
    custom = { action = "lua", technology_to_unlock = "construction-robotics" },
    paste = { action = "paste", technology_to_unlock = "another-mod" }
  }
  local raw = {
    shortcut = shortcuts,
    ["copy-paste-tool"] = { ["copy-paste-tool"] = { hidden = true } },
    capsule = { ["artillery-targeting-remote"] = {} },
    ["tips-and-tricks-item"] = {
      nested = tip,
      ["long-handed-inserters"] = { trigger = research("automation") },
      empty = {}
    }
  }
  links.apply(merged, raw)
  links.apply(merged, raw)
  check(branch.triggers[1].technology == "er-railway-transport" and branch.triggers[2].count == 20
    and tip.trigger.triggers[1].technology == "gate" and tip.skip_trigger.triggers[1].technology == "er-oni-automation"
    and tip.skip_trigger.triggers[2].technology == "space-science-pack"
    and tip.simulation.init == "construction-robotics"
    and raw["tips-and-tricks-item"]["long-handed-inserters"].trigger.technology == "er-electric-distribution",
    "[TECH-LINKS] Deep research and skip triggers follow their equipment, preserving other conditions")
  local remote = shortcuts["give-artillery-targeting-remote"]
  check(remote.technology_to_unlock == "er-modular-artillery" and remote.unavailable_until_unlocked
    and remote.item_to_spawn == "artillery-targeting-remote"
    and shortcuts.copy.action == "spawn-item" and not shortcuts.copy.technology_to_unlock
    and shortcuts.custom.technology_to_unlock == "er-field-robotics-grid" and shortcuts.paste.technology_to_unlock == "another-mod",
    "[TECH-LINKS] Hidden native copy tools, ground targeting and external gates survive two passes")
  local missing = shortcuts["give-blueprint"]
  check(missing.hidden and not missing.item_to_spawn and missing.action ~= "spawn-item",
    "[TECH-LINKS] Absent tool cannot expose a broken shortcut or leave an invalid item reference")
end

-- A local data-final-fixes probe can call this against the real trigger trees.
-- The shipped mod never imports its development scenario at data load.
function M.run_data(check)
  local function has_research(node, tech)
    if not node then return false end
    if node.type == "research" and node.technology == tech then return true end
    for _, child in ipairs(node.triggers or {}) do
      if has_research(child, tech) then return true end
    end
    return false
  end
  local tips = data.raw["tips-and-tricks-item"]
  local function expect(id, tech, field)
    check(tips[id] and has_research(tips[id][field or "trigger"], tech),
      "[TECH-LINKS] " .. id .. " " .. (field or "trigger") .. " depends on " .. tech)
  end
  expect("circuit-network", "er-oni-automation")
  expect("splitters", "er-continuous-logistics")
  expect("long-handed-inserters", "er-electric-distribution")
  for _, tip in ipairs({ "trains", "train-stops", "rail-signals-basic" }) do
    expect(tip, "er-railway-transport")
  end
  for _, tip in ipairs({ "logistic-network", "personal-logistics", "construction-robots", "ghost-building" }) do
    expect(tip, "er-field-robotics-grid")
  end
  expect("ghost-building", "er-field-robotics-grid", "skip_trigger")
  expect("gate-over-rail", "gate")
  expect("requester-chest", "logistic-system")
  if mods["space-age"] then
    expect("space-platform", "space-science-pack", "skip_trigger")
    expect("space-science", "space-science-pack")
  end
  if mods["elevated-rails"] then expect("elevated-rails", "elevated-rail") end
  check(data.raw.shortcut["give-artillery-targeting-remote"].unavailable_until_unlocked == true,
    "[TECH-LINKS] Ground targeting still requires research in the current game")
end

function M.run(check)
  runtime_shortcuts(check)
  trigger_and_item_cases(check)
end

return M
