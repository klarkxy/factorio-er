-- Technology art is assigned after ER/DLC reconciliation. The same research
-- keeps its identity when its position, card mix or unlock recipes change.
local M = {}

-- The catalog covers ER research, including practical and infinite nodes.
-- Numbered non-ER upgrades keep one illustration per *family*. Factorio draws
-- the current level. Ranges are explicit so a third party's similarly named
-- research (or a level added by another mod) doesn't inherit these graphics.
-- Level zero denotes the unsuffixed module-unlock prototype.
local series = {
  ["physical-projectile-damage"] = {1, 7},
  ["weapon-shooting-speed"] = {1, 6},
  ["stronger-explosives"] = {1, 7},
  ["refined-flammables"] = {1, 7},
  ["laser-weapons-damage"] = {1, 7},
  ["laser-shooting-speed"] = {1, 7},
  ["artillery-shell-range"] = {1, 1},
  ["artillery-shell-speed"] = {1, 1},
  ["follower-robot-count"] = {1, 5},
  ["inserter-capacity-bonus"] = {1, 7},
  ["research-speed"] = {1, 6},
  ["braking-force"] = {1, 7},
  ["worker-robots-speed"] = {1, 7},
  ["worker-robots-storage"] = {1, 3},
  ["mining-productivity"] = {1, 4},
  ["speed-module"] = {0, 3},
  ["efficiency-module"] = {0, 3},
  ["productivity-module"] = {0, 3},
  ["quality-module"] = {0, 3},
  ["electric-weapons-damage"] = {1, 4},
  ["artillery-shell-damage"] = {1, 1},
  ["railgun-shooting-speed"] = {1, 1},
  ["railgun-damage"] = {1, 1},
  ["transport-belt-capacity"] = {1, 2}
}

-- Armour and defence declare research outside tech_catalog.NODES. These
-- include the three-level field engineering family (one native prototype).
local individual = {
  "er-work-suit",
  "er-mobility-armor",
  "er-field-roboport",
  "er-vehicle-engineering",
  "er-flux-shield",
  "er-solar-concentrator",
  "er-point-defense-turret",
  "er-engineering-exosuit",
  "er-portable-fusion-core",
  "er-field-commissioning",
  "er-field-engineering-1",
  "er-ammunition-rolling",
  "er-induction-ammunition",
  "er-pulse-rocketry",

  -- Military unlocks can appear together. Expansion productivity upgrades
  -- without a numeric suffix are also single native prototypes.
  "military",
  "military-2",
  "military-3",
  "military-4",
  "health",
  "asteroid-productivity",
  "research-productivity",
  "processing-unit-productivity",
  "scrap-recycling-productivity",
  "steel-plate-productivity",
  "low-density-structure-productivity",
  "plastic-bar-productivity",
  "rocket-fuel-productivity",
  "rocket-part-productivity"
}

local function illustrate(name, subject)
  local technology = data.raw.technology[name]
  if not technology or technology.hidden then return end
  technology.icons = nil
  technology.icon = "__engineering-revolution__/graphics/research-art/" .. (subject or name) .. ".png"
  technology.icon_size = 256
end

function M.apply()
  if not require("prototypes.sounds_and_sprites").USE_CUSTOM_SPRITES then return end
  for _, node in ipairs(require("prototypes.tech_catalog").NODES) do
    illustrate(node.name)
  end
  for _, name in ipairs(individual) do
    illustrate(name)
  end
  for family, levels in pairs(series) do
    local first = levels[1]
    if first == 0 then
      illustrate(family)
      first = 2
    end
    for level = first, levels[2] do
      illustrate(family .. "-" .. level, family)
    end
  end
end

return M
