-- Exercise engine overlay, ghost revival, scripted paste and cloning.
-- The scenario receives real blueprint events even without a mouse.
local controls = require("__engineering-revolution__/scripts/util/controls")
local M = {}

local function inspect(ent)
  return remote.call("engineering_revolution", "get_entity_info", ent.unit_number)
end

local function accepts(ent, label, expected)
  for _, metric in ipairs(inspect(ent).metrics or {}) do
    if metric.label == label then return metric.value == expected end
  end
  return false
end

function M.run(check)
  local p = game.get_player(1)
  local s = p.surface
  local function create(name, x, y)
    return assert(s.create_entity{name=name, position={x,y}, force=p.force, raise_built=true})
  end
  local src = create("er-clutch", 2.5, 2.5)
  local dest = create("er-clutch", 5.5, 2.5)
  local inv = game.create_inventory(1)
  local bp = inv[1]
  bp.set_stack{name="blueprint",count=1}
  local mapping = bp.create_blueprint{surface=s,force=p.force,area={{2,2},{3,3}}}
  check(mapping[1] == src, "Blueprint source mapped to the clutch")
  -- Scripted creation doesn't raise on_player_setup_blueprint. Feed the native
  -- mapping into the same serializer in the scenario's own storage context.
  local previous = storage.er
  storage.er = {
    mechanical={nodes={ [src.unit_number]={ name=src.name, manual_engaged=false, interlock="alarm" } }},
    chemistry={stages={}}, defense={radars={}}
  }
  bp.set_blueprint_entity_tag(1, "test-note", "leave")
  controls.save{player_index=p.index,stack=bp,mapping={get=function() return mapping end}}
  storage.er = previous
  check(bp.get_blueprint_entity_tag(1, "test-note") == "leave", "Foreign tags preserved")
  local tag = bp.get_blueprint_entity_tag(1, "er-controls")
  check(tag and tag.mode=="alarm" and tag.enabled==false, "Manual state and interlock saved")
  local function stamp(pos, player)
    return bp.build_blueprint{surface=s,force=p.force,position=pos,by_player=player,raise_built=not player}
  end
  local placed = stamp(dest.position, p)
  check(#placed==0 and accepts(dest, "Interlock", "Raid reserve") and
        accepts(dest,"Manual State","Disengaged"), "Overlay updates existing building")
  local ghost = stamp({-4.5,2.5}, p)[1]
  assert(ghost and ghost.valid)
  stamp(ghost.position,p)
  local _, revived = ghost.revive{raise_revive=true}
  check(revived and accepts(revived, "Interlock", "Raid reserve"), "Ghost overlay and construction retain tags")
  local clone = assert(revived.clone{position={-8.5,2.5}})
  check(accepts(clone,"Manual State","Disengaged") and accepts(clone,"Interlock","Raid reserve"),
        "Cloning copies settings")
  bp.set_blueprint_entity_tag(1, "er-controls", {name=src.name,enabled=true,mode="manual"})
  stamp(dest.position,nil)
  check(accepts(dest,"Manual State","Engaged") and accepts(dest, "Interlock", "Off"),
        "Script overlay without a player restores both controls")
  dest.copy_settings(revived,p)
  check(accepts(dest, "Interlock", "Raid reserve"), "Ordinary settings paste also works")
  bp.set_blueprint_entity_tag(1, "er-controls", {name=src.name,enabled=2,mode=91})
  stamp(dest.position,nil)
  check(accepts(dest,"Manual State","Disengaged") and accepts(dest,"Interlock","Raid reserve"),
        "Malformed tag does not override existing controls")
  for _, ent in ipairs({src, dest, revived, clone}) do ent.destroy{raise_destroy=true} end

  -- Verify real engine blueprint paste, ghost revival & copy_settings on 8-way er-beam-splitter and er-optical-shutter
  local sp_src = create("er-beam-splitter", 2.5, 4.5)
  local sp_dst = create("er-beam-splitter", 5.5, 4.5)
  local sp_map = bp.create_blueprint{surface=s, force=p.force, area={{2,4},{3,5}}}
  check(sp_map[1] == sp_src, "Blueprint source mapped to beam splitter")
  bp.set_blueprint_entity_tag(1, "er-controls", { name = "er-beam-splitter", mode = "refract_45_cw" })
  stamp(sp_src.position, nil)
  check(accepts(sp_src, "Optical Mode", "Refract +45° CW (96%)"), "Blueprint paste applies refract_45_cw to beam splitter")
  sp_dst.copy_settings(sp_src, p)
  check(accepts(sp_dst, "Optical Mode", "Refract +45° CW (96%)"), "Settings copy-paste preserves refract_45_cw on beam splitter")

  local sh_src = create("er-optical-shutter", 2.5, 6.5)
  local sh_dst = create("er-optical-shutter", 5.5, 6.5)
  local sh_map = bp.create_blueprint{surface=s, force=p.force, area={{2,6},{3,7}}}
  check(sh_map[1] == sh_src, "Blueprint source mapped to optical shutter")
  bp.set_blueprint_entity_tag(1, "er-controls", { name = "er-optical-shutter", open = false, circuit_mode = false })
  stamp(sh_src.position, nil)
  check(accepts(sh_src, "Shutter State", "Closed (0 W Safe Dump)"), "Blueprint paste applies closed manual state to optical shutter")
  sh_dst.copy_settings(sh_src, p)
  check(accepts(sh_dst, "Shutter State", "Closed (0 W Safe Dump)"), "Settings copy-paste preserves manual/circuit state on optical shutter")

  for _, ent in ipairs({sp_src, sp_dst, sh_src, sh_dst}) do ent.destroy{raise_destroy=true} end
  inv.destroy()
end
return M
