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

  -- Also verify Industrial Gearbox (er-gearbox) ratio tag persistence across blueprint, ghost revival, clone & settings paste
  local gb_src = create("er-gearbox", 2.5, 4.5)
  local gb_dst = create("er-gearbox", 5.5, 4.5)
  remote.call("engineering_revolution", "set_mechanical_control", gb_src.unit_number, { gear_ratio_mode = "speed_1_2" })
  local gb_map = bp.create_blueprint{surface=s, force=p.force, area={{2,4},{3,5}}}
  check(gb_map[1] == gb_src, "Blueprint source mapped to er-gearbox")
  local prev_gb = storage.er
  storage.er = {
    mechanical = { nodes = { [gb_src.unit_number] = { name = "er-gearbox", gear_ratio_mode = "speed_1_2" } } },
    chemistry = { stages = {} }, defense = { radars = {} }
  }
  controls.save{player_index=p.index, stack=bp, mapping={get=function() return gb_map end}}
  storage.er = prev_gb
  local gb_tag = bp.get_blueprint_entity_tag(1, "er-controls")
  check(gb_tag and gb_tag.name == "er-gearbox" and gb_tag.ratio == "speed_1_2", "Gearbox speed_1_2 ratio saved in er-controls tag")

  local gb_ghost = bp.build_blueprint{surface=s, force=p.force, position={-4.5, 4.5}, by_player=p}[1]
  assert(gb_ghost and gb_ghost.valid)
  local _, gb_revived = gb_ghost.revive{raise_revive=true}
  local rev_snap = gb_revived and remote.call("engineering_revolution", "get_mechanical_debug", gb_revived.unit_number)
  check(rev_snap and rev_snap.gear_ratio_mode == "speed_1_2",
    "Revived gearbox ghost preserves speed_1_2 ratio")

  local gb_clone = assert(gb_revived.clone{position={-8.5, 4.5}})
  local clone_snap = remote.call("engineering_revolution", "get_mechanical_debug", gb_clone.unit_number)
  check(clone_snap and clone_snap.gear_ratio_mode == "speed_1_2", "Cloned gearbox preserves speed_1_2 ratio")

  gb_dst.copy_settings(gb_revived, p)
  local dst_snap = remote.call("engineering_revolution", "get_mechanical_debug", gb_dst.unit_number)
  check(dst_snap and dst_snap.gear_ratio_mode == "speed_1_2", "Settings paste copies gearbox ratio")

  for _, ent in ipairs({gb_src, gb_dst, gb_revived, gb_clone}) do ent.destroy{raise_destroy=true} end
  inv.destroy()
end
return M
