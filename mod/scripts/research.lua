-- Native production statistics give per-minute flow without ticking every lab.
local text = require("scripts.util.inspector")
local M = {}
local bus

function M.bind(runtime_bus)
  bus = runtime_bus
end

local function rate(stats, name, category)
  local n = 0
  for quality in pairs(prototypes.quality) do
    n = n + stats.get_flow_count{
      name = { name = name, quality = quality }, category = category,
      precision_index = defines.flow_precision_index.one_minute
    }
  end
  return n
end

function M.get_inspector_data(unit, localised)
  local rec = bus.storage.get().entities[unit]
  if not (rec and rec.entity.valid and rec.entity.type == "lab") then return end
  local lab = rec.entity
  local T = text.translator(localised, "er-card")
  local force, tech = lab.force, lab.force.current_research
  local stats = force.get_item_production_statistics(lab.surface)
  local demand = {}
  for _, ing in pairs(tech and tech.research_unit_ingredients or {}) do demand[ing.name] = true end
  local metrics = { { label = T("heading", "Surface · last minute"), value = T("columns", "Made / used") } }
  local missing
  for _, name in ipairs(lab.prototype.lab_inputs) do
    if prototypes.item[name] then
      local produced, consumed = rate(stats, name, "input"), rate(stats, name, "output")
      if demand[name] or produced + consumed > 0 or lab.get_item_count(name) > 0 then
        local label = localised and {"", "[img=item/" .. name .. "] ", prototypes.item[name].localised_name} or name
        metrics[#metrics+1] = { label = label, value = string.format("%.1f / %.1f", produced, consumed) }
        if not missing and demand[name] and consumed > produced + 0.05 then missing = label end
      end
    end
  end
  local tip
  if missing then
    tip = T("short", "Consumption of %s exceeds local output. Check stocks and imports.", missing)
  elseif #metrics == 1 then
    tip = force.technologies["automation-science-pack"].researched
      and T("ready", "Choose a technology and supply cards. Basic labs need no power.")
      or T("empty", "Craft 5 gears to unlock automation cards.")
  end
  local status = tech and T("studying", "%s  %s%%", localised and tech.localised_name or tech.name,
      string.format("%.1f", force.research_progress * 100)) or T("idle", "Select a technology")
  return { title = lab.localised_name, domain = "research", metrics = metrics,
           status_level = (not tech or missing) and "warn" or "ok",
           status_text = status, bottlenecks = tip and {tip} or nil }
end

return M
