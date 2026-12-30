-- Factorio: Megastructures — Legacy v0.1.0 -> 5-Tier Thermal Remap Migration
-- In v0.1.0, er-central-smelter operated at min_working_temperature = 150 °C.
-- Issue #22 aligns base metallurgy to T3 (350 °C). Remap active legacy v0.1.0
-- smelting networks (>= 150 °C) monotonically into the T3 operating band once on upgrade.

local er = storage and storage.er
local thermal = er and er.thermal
if not (thermal and (thermal.tier_remapped_at_schema or 0) >= 2) then
  local LEGACY_THERMAL_NAMES = {
    "er-combustion-chamber",
    "er-heat-pipe",
    "er-central-smelter"
  }

  for _, surface in pairs(game.surfaces) do
    local ents = surface.find_entities_filtered({ name = LEGACY_THERMAL_NAMES })
    for i = 1, #ents do
      local e = ents[i]
      if e and e.valid and e.temperature then
        local t = e.temperature
        if t >= 150.0 and t < 455.0 then
          e.temperature = math.min(455.0, 355.0 + (t - 150.0) * (100.0 / 305.0))
        end
      end
    end
  end

  if er then
    if type(er.thermal) ~= "table" then er.thermal = {} end
    er.thermal.tier_remapped_at_schema = 2
  end
end
