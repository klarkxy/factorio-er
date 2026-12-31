-- Use real 0.1.0 hoppers so cached filters survive the actual serialization boundary.
local M = {}
local function hopper(mill)
  local info = assert(remote.call("engineering_revolution", "get_hopper_state", mill.unit_number))
  local e = assert(mill.surface.find_entity(info.hopper_name, mill.position))
  assert(e.unit_number == info.hopper_unit)
  return e.get_inventory(defines.inventory.chest), info
end

function M.prepare()
  if script.active_mods["engineering-revolution"] ~= "0.1.0" or not script.active_mods.quality then return end
  local s = game.surfaces[1]
  s.request_to_generate_chunks({120,120}, 1)
  s.force_generate_chunk_requests()
  storage.old_crushers = {}
  for i,ore in ipairs({"iron-ore", "copper-ore"}) do
    local recipe = "er-crush-"..ore
    game.forces.player.recipes[recipe].enabled = true
    local mill = assert(s.create_entity{name="er-crusher-screener",position={120.5+i*5,120.5},
      force="player",raise_built=true})
    mill.set_recipe(recipe)
    local inv,info = hopper(mill)
    assert(info.recipe_name == recipe and info.active_slots == 3 and inv.get_bar() == 4)
    assert(inv.insert{name=ore,quality="uncommon",count=1} == 1)
    storage.old_crushers[ore]=mill
  end
end

function M.check(mode)
  if not script.active_mods.quality or mode=="freeplay" then return end
  assert(storage.old_crushers and table_size(storage.old_crushers)==2)
  for ore,mill in pairs(storage.old_crushers) do
    local inv,info = hopper(mill)
    local slots = mode=="before" and 3 or 6
    assert(info.recipe_name=="er-crush-"..ore)
    assert(info.active_slots==slots and inv.get_bar()==slots+1, "Unexpected filter layout for "..ore)
    assert(inv.get_item_count{name=ore,quality="uncommon"}==1, "Did not preserve stored ore")
    local accepted = inv.insert{name="er-mineral-tailings",count=4}
    assert(accepted == (mode=="before" and 0 or 4))
    log("[LINE] "..mode.." "..ore.." slots="..slots.." accepted="..accepted.." uncommon ore preserved")
  end
end
return M
