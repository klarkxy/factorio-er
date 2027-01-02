-- Factorio: Megastructures — Unified Shaft-Powered Research Center & Science Flow Inspector (#24)
-- `er-research-center`, `er-crusher-screener`, and `er-precision-lathe` are driven natively by
-- `scripts/mechanical.lua`'s rigid-shaft RPM × torque solver (`60 RPM = 1.0x`, `disabled_by_script = true`
-- with `local_effect = nil` at `0 RPM`). This module reports live shaft RPM and per-minute
-- 8-discipline science card production/consumption for the shaft-driven center and native labs.

local text = require("scripts.util.inspector")

local M = {}
local bus

function M.bind(runtime_bus)
  bus = runtime_bus
end

function M.get_machine_rpm(unit)
  local mech = bus and bus.modules and bus.modules.mechanical
  -- Allocation falls to zero when a lab waits for cards or a research order.
  -- Report the actual shaft speed even while this lab draws no torque.
  local shaft = mech and mech.get_shaft_state(unit)
  return shaft and shaft.rpm or 0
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
  if not (rec and rec.entity.valid) then return end
  local ent = rec.entity
  if ent.type ~= "lab" then return end

  local lab = ent
  local T = text.translator(localised, "er-card")
  local force, tech = lab.force, lab.force.current_research
  local stats = force.get_item_production_statistics(lab.surface)
  local demand = {}
  for _, ing in pairs(tech and tech.research_unit_ingredients or {}) do demand[ing.name] = true end

  local metrics = {}
  local is_shaft_lab = (lab.name == "er-research-center")
  local rpm = is_shaft_lab and M.get_machine_rpm(unit) or 60.0
  metrics[#metrics + 1] = { label = T("heading", "Surface · last minute"), value = T("columns", "Made / used") }

  local waiting = tech and lab.status == defines.entity_status.missing_science_packs
  local missing, deficit
  for _, name in ipairs(lab.prototype.lab_inputs) do
    if prototypes.item[name] and not prototypes.item[name].hidden then
      local produced, consumed = rate(stats, name, "input"), rate(stats, name, "output")
      if demand[name] or produced + consumed > 0 or lab.get_item_count(name) > 0 then
        local label = localised and { "", "[img=item/" .. name .. "] ", prototypes.item[name].localised_name } or name
        metrics[#metrics + 1] = { label = label, value = string.format("%.1f / %.1f", produced, consumed) }
        if demand[name] then
          if waiting and not missing and lab.get_item_count(name) == 0 then missing = label end
          if not deficit and consumed > produced + 0.05 then deficit = label end
        end
      end
    end
  end
  if is_shaft_lab then
    metrics[#metrics + 1] = {
      label = T("shaft-rpm", "Shaft drive"),
      value = string.format("%.1f RPM (%.2fx)", rpm, rpm / 60.0)
    }
  end

  local tip
  local status_level = "ok"
  if is_shaft_lab and rpm <= 0.05 then
    status_level = "error"
    tip = T("no-shaft-power", "Connect West or East shaft flange to a wind, water, steam, or electric motor drive.")
  elseif missing then
    status_level = "warn"
    tip = localised and { "", { "er-drive.missing-items" }, " · ", missing } or "Missing " .. missing
  elseif deficit then
    status_level = "warn"
    tip = T("short", "Consumption of %s exceeds local output. Check stocks and imports.", deficit)
  elseif not tech then
    status_level = "warn"
    tip = T("ready", "Select a technology and supply matching discipline cards.")
  end

  local status
  if is_shaft_lab and rpm <= 0.05 then
    status = localised and { "er-status.no-rpm" } or "No Mechanical RPM (0 RPM)"
  elseif tech then
    status = T("studying", "%s  %s%%", localised and tech.localised_name or tech.name,
      string.format("%.1f", force.research_progress * 100))
  else
    status = T("idle", "Select a technology")
  end

  return {
    title = lab.localised_name,
    domain = "research",
    metrics = metrics,
    status_level = status_level,
    status_text = status,
    bottlenecks = tip and { tip } or nil
  }
end

return M
