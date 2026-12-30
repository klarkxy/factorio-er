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
  local sp_src = create("er-beam-splitter", 2.5, 8.5)
  local sp_dst = create("er-beam-splitter", 5.5, 8.5)
  local sp_map = bp.create_blueprint{surface=s, force=p.force, area={{2,8},{3,9}}}
  check(sp_map[1] == sp_src, "Blueprint source mapped to beam splitter")
  bp.set_blueprint_entity_tag(1, "er-controls", { name = "er-beam-splitter", mode = "refract_45_cw" })
  stamp(sp_src.position, nil)
  check(accepts(sp_src, "Optical Mode", "Refract +45° CW (96%)"), "Blueprint paste applies refract_45_cw to beam splitter")
  sp_dst.copy_settings(sp_src, p)
  check(accepts(sp_dst, "Optical Mode", "Refract +45° CW (96%)"), "Settings copy-paste preserves refract_45_cw on beam splitter")
  bp.set_blueprint_entity_tag(1, "er-controls", { name = "er-beam-splitter", mode = "refract_45_ccw" })
  bp.build_blueprint{surface=s, force=p.force, position=sp_dst.position, by_player=p}
  local sp_ghost = bp.build_blueprint{surface=s, force=p.force, position={-4.5, 8.5}, direction=defines.direction.east, by_player=p}[1]
  local _, sp_revived = sp_ghost.revive{raise_revive=true}
  check(accepts(sp_dst, "Optical Mode", "Refract -45° CCW (96%)")
    and sp_revived and sp_revived.direction == defines.direction.east
    and accepts(sp_revived, "Optical Mode", "Refract -45° CCW (96%)"),
    "Blueprint paste and rotated ghost revival apply refract_45_ccw on beam splitter")
  sp_revived.destroy{raise_destroy=true}

  local sh_src = create("er-optical-shutter", 2.5, 10.5)
  local sh_dst = create("er-optical-shutter", 5.5, 10.5)
  local sh_map = bp.create_blueprint{surface=s, force=p.force, area={{2,10},{3,11}}}
  check(sh_map[1] == sh_src, "Blueprint source mapped to optical shutter")
  bp.set_blueprint_entity_tag(1, "er-controls", { name = "er-optical-shutter", open = false, circuit_mode = false })
  stamp(sh_src.position, nil)
  check(accepts(sh_src, "Shutter State", "Closed (0 W Safe Dump)"), "Blueprint paste applies closed manual state to optical shutter")
  sh_dst.copy_settings(sh_src, p)
  check(accepts(sh_dst, "Shutter State", "Closed (0 W Safe Dump)"), "Settings copy-paste preserves manual/circuit state on optical shutter")

  for _, ent in ipairs({sp_src, sp_dst, sh_src, sh_dst}) do ent.destroy{raise_destroy=true} end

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

  -- Verify `er-controls` blueprint tag persistence on Generic Airport (`er-airport`)
  local ap_src = create("er-airport", 14, 14)
  local ap_dst = create("er-airport", 24, 14)
  remote.call("engineering_revolution", "set_airport_config", ap_src.unit_number, {
    station_name = "BP-AirHub",
    enabled = false,
    circuit_enable = true,
    aircraft_limit = 3,
    priority = 88
  })
  local ap_map = bp.create_blueprint{surface=s, force=p.force, area={{11, 11}, {17, 17}}}
  check(ap_map[1] == ap_src, "Blueprint source mapped to er-airport")
  -- Run controls.save against real mod storage via blueprint tag check:
  -- Note: scenarios have separate `storage` from mods, so populate a matching mock `storage.er`
  -- with `get_airport_config` and verify `controls.save` + live mod `build_blueprint` round-trip!
  local ap_cfg = remote.call("engineering_revolution", "get_airport_config", ap_src.unit_number)
  local prev2 = storage.er
  storage.er = {
    mechanical={nodes={}}, chemistry={stages={}}, defense={radars={}},
    transport={airports={ [ap_src.unit_number] = ap_cfg }}
  }
  controls.save{player_index=p.index, stack=bp, mapping={get=function() return ap_map end}}
  storage.er = prev2
  local ap_tag = bp.get_blueprint_entity_tag(1, "er-controls")
  check(ap_tag and ap_tag.station_name == "BP-AirHub" and ap_tag.aircraft_limit == 3 and ap_tag.priority == 88,
    "Airport er-controls blueprint tag serialized station_name, limit & priority")
  bp.build_blueprint{surface=s, force=p.force, position=ap_dst.position, by_player=p}
  local dst_cfg = remote.call("engineering_revolution", "get_airport_config", ap_dst.unit_number)
  check(dst_cfg and dst_cfg.station_name == "BP-AirHub" and dst_cfg.enabled == false
    and dst_cfg.circuit_enable == true and dst_cfg.aircraft_limit == 3 and dst_cfg.priority == 88,
    "Airport blueprint paste over existing pad restores station_name, enable, circuit & limit")
  local ap_ghost = bp.build_blueprint{surface=s, force=p.force, position={34, 14}, by_player=p}[1]
  local _, ap_revived = ap_ghost.revive{raise_revive=true}
  local rev_cfg = remote.call("engineering_revolution", "get_airport_config", ap_revived.unit_number)
  check(rev_cfg and rev_cfg.station_name == "BP-AirHub" and rev_cfg.aircraft_limit == 3,
    "Airport ghost revival preserves er-controls tags")
  local ap_clone = assert(ap_revived.clone{position={44, 14}})
  local cl_cfg = remote.call("engineering_revolution", "get_airport_config", ap_clone.unit_number)
  check(cl_cfg and cl_cfg.station_name == "BP-AirHub" and cl_cfg.priority == 88,
    "Airport clone copies station settings")
  -- Verify pasting an airport with default `aircraft_limit == nil` clears a destination's explicit limit
  remote.call("engineering_revolution", "set_airport_config", ap_src.unit_number, { clear_limit = true })
  local ap_unlim_cfg = remote.call("engineering_revolution", "get_airport_config", ap_src.unit_number)
  local prev3 = storage.er
  storage.er = {
    mechanical={nodes={}}, chemistry={stages={}}, defense={radars={}},
    transport={airports={ [ap_src.unit_number] = ap_unlim_cfg }}
  }
  controls.save{player_index=p.index, stack=bp, mapping={get=function() return ap_map end}}
  storage.er = prev3
  bp.build_blueprint{surface=s, force=p.force, position=ap_dst.position, by_player=p}
  local cleared_cfg = remote.call("engineering_revolution", "get_airport_config", ap_dst.unit_number)
  check(cleared_cfg and cleared_cfg.aircraft_limit == nil,
    "Airport blueprint paste without aircraft_limit clears destination limit")
  for _, ent in ipairs({ap_src, ap_dst, ap_revived, ap_clone}) do ent.destroy{raise_destroy=true} end
  inv.destroy()
end
return M
