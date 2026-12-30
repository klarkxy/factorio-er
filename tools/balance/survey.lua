-- A separate, throwaway headless scenario. Never edits an existing surface.
-- Count ore units and oil wells, not clusters. Do not count oil yield as an ore stock.
local seeds = { 777, 5003, 12345, 424242, 20261230 }
local limits = { 128, 256, 512 }

local function survey(seed)
  local settings = game.surfaces[1].map_gen_settings
  settings.seed = seed
  local s = game.create_surface("er-economy-sample-" .. seed, settings)
  assert(not s.peaceful_mode and not s.no_enemies_mode)
  local outer = limits[#limits]
  s.request_to_generate_chunks({0, 0}, outer / 32)
  s.force_generate_chunk_requests()
  local rows = {}
  for i, size in ipairs(limits) do
    rows[i] = { radius = size, iron = 0, copper = 0, coal = 0, stone = 0, oil_wells = 0, nests = 0 }
  end
  local keys = { ["iron-ore"]="iron", ["copper-ore"]="copper", coal="coal", stone="stone", ["crude-oil"]="oil_wells" }
  for _, e in pairs(s.find_entities_filtered{area={{-outer,-outer},{outer,outer}}, type={"resource","unit-spawner"}}) do
    local key = e.type == "unit-spawner" and "nests" or keys[e.name]
    if key then
      local p = e.position
      local count = (key == "oil_wells" or key == "nests") and 1 or e.amount
      for _, row in ipairs(rows) do
        local r = row.radius
        if p.x >= -r and p.x < r and p.y >= -r and p.y < r then row[key] = row[key] + count end
      end
    end
  end
  log("[CHECK] seed=" .. seed .. " " .. helpers.table_to_json(rows))
  game.delete_surface(s)
  return {seed = seed, areas = rows}
end

script.on_event(defines.events.on_tick, function(e)
  if e.tick ~= 1 then return end
  local config = game.surfaces[1].map_gen_settings
  local out = { base = script.active_mods.base, mod = script.active_mods["engineering-revolution"],
    starting_area = config.starting_area, pollution = game.map_settings.pollution.enabled,
    expansion = game.map_settings.enemy_expansion.enabled, evolution = game.map_settings.enemy_evolution.enabled,
    controls = config.autoplace_controls, maps = {} }
  assert(not script.active_mods["space-age"] and not script.active_mods.quality)
  for _, seed in ipairs(seeds) do out.maps[#out.maps+1] = survey(seed) end
  helpers.write_file("er-map-samples.json", helpers.table_to_json(out), false)
  log("SUMMARY: " .. #seeds .. " default terrain samples")
  script.finish_test(true)
end)
