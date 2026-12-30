"""
Parametric 3D Industrial CAD Builders for the 6 PR-1f Mechanical Motion-Chain Pilot Entities:
  1. `er-shaft` (1x1, 16 topology masks 0..15: static bearing/flange/bevel cradles + 16f rotors)
  2. `er-gearbox` (1x1, 4 dirs: open cast-iron sump + 16f meshing 16T:8T 2:1 brass/steel gears)
  3. `er-waterwheel` (3x3, 4 dirs: masonry flume & A-frame piers + 24f 12-paddle oak/iron wheel & splash)
  4. `er-windmill` (3x3, 4 dirs: lattice pylon + 24f 6-blade canvas/iron rotor, vertical drive shaft & shadow)
  5. `er-mechanical-drill` (3x3, 4 dirs: 4-leg derrick & ore chute + 24f helical auger & reciprocating carriage)
  6. `er-mechanical-assembler` (3x3, 4 dirs: open-pit riveted verdigris frame + 24f gear train & crank-slider press)
"""

from __future__ import annotations

import math
from typing import Callable

import bmesh
import bpy
from mathutils import Matrix, Vector

from camera_rig import create_entity_root
from materials import (
    mat_aged_brass,
    mat_cast_iron,
    mat_ember_glow,
    mat_keyway_dark,
    mat_masonry_stone,
    mat_oxidized_copper,
    mat_sail_canvas,
    mat_turned_steel,
    mat_verdigris_plate,
    mat_water_foam,
    mat_water_stream,
    mat_weathered_timber,
)
from ports import (
    FLANGE_R,
    SHAFT_R,
    SHAFT_Z,
    add_boundary_flange_port,
    add_box,
    add_cylinder,
    add_pillow_block_bearing,
    build_keyed_shaft_object,
    build_spur_or_bevel_gear_object,
    make_obj,
)

# Mask bit flags for `er-shaft`: N=1 (+Y), E=2 (+X), S=4 (-Y), W=8 (-X) in local TurnRoot space
BIT_N = 1
BIT_E = 2
BIT_S = 4
BIT_W = 8


# ============================================================================
# 1. `er-shaft` (1x1, 16 connection masks 0..15, 16 frames)
# ============================================================================

def build_shaft_mask(
    mask: int,
    col_static: bpy.types.Collection,
    col_anim: bpy.types.Collection,
) -> Callable[[float], None]:
    """
    Build `er-shaft` for 4-bit connection mask `0..15`.
    Returns `set_phase(u)` where `u in [0, 1)` advances 1 seamless 4-fold symmetry cycle (90 degrees).
    """
    s_root = create_entity_root(f"ShaftStatic_{mask}", col_static, direction_turn=0)
    a_root = create_entity_root(f"ShaftAnim_{mask}", col_anim, direction_turn=0)

    has_n = bool(mask & BIT_N)
    has_e = bool(mask & BIT_E)
    has_s = bool(mask & BIT_S)
    has_w = bool(mask & BIT_W)
    deg_count = int(has_n) + int(has_e) + int(has_s) + int(has_w)
    is_straight_ns = (mask == (BIT_N | BIT_S))
    is_straight_ew = (mask == (BIT_E | BIT_W))
    is_bevel_box = (not is_straight_ns) and (not is_straight_ew) and (
        (has_n or has_s) and (has_e or has_w)
    )

    bm = bmesh.new()
    # Material slots: 0=dark iron, 1=aged brass, 2=dark groove, 3=turned steel, 4=mid iron
    mats = [
        mat_cast_iron("dark"),
        mat_aged_brass(),
        mat_keyway_dark(),
        mat_turned_steel(),
        mat_cast_iron("mid"),
    ]

    # Boundary 6-bolt flanges on every connected edge (sits flush at ±0.5!)
    if has_n:
        add_boundary_flange_port(bm, 0, tile_half_span=0.5, neck_depth=0.06)
    if has_e:
        add_boundary_flange_port(bm, 1, tile_half_span=0.5, neck_depth=0.06)
    if has_s:
        add_boundary_flange_port(bm, 2, tile_half_span=0.5, neck_depth=0.06)
    if has_w:
        add_boundary_flange_port(bm, 3, tile_half_span=0.5, neck_depth=0.06)

    if is_straight_ns:
        add_pillow_block_bearing(bm, (0.0, 0.0), shaft_along_y=True)
    elif is_straight_ew:
        add_pillow_block_bearing(bm, (0.0, 0.0), shaft_along_y=False)
    elif is_bevel_box:
        # Open-top cast-iron bevel-gear junction cradle so meshing bevel gears are 100% exposed!
        add_box(bm, (0.0, 0.0, 0.045), (0.62, 0.62, 0.09), mat_idx=0)
        add_box(bm, (0.0, 0.0, 0.11), (0.48, 0.48, 0.08), mat_idx=2)  # Dark recessed oil sump
        # 4 corner cast-iron bearing posts with brass bolts
        for sx in (-0.25, 0.25):
            for sy in (-0.25, 0.25):
                add_box(bm, (sx, sy, 0.15), (0.11, 0.11, 0.22), mat_idx=4)
                add_cylinder(bm, (sx, sy, 0.26), (sx, sy, 0.295), 0.026, segments=6, mat_idx=1)
    else:
        # Isolated (mask 0) or single dead-end stub (masks 1, 2, 4, 8): heavy terminal end-cap bearing
        along_y = has_n or has_s or (deg_count == 0)
        add_pillow_block_bearing(bm, (0.0, 0.0), shaft_along_y=along_y)
        # Heavy bronze thrust end-cap on the dead-end side
        cap_off = 0.15
        if has_n:
            add_cylinder(bm, (0, -0.05, SHAFT_Z), (0, -cap_off, SHAFT_Z), SHAFT_R * 1.45, segments=16, mat_idx=1)
        elif has_s:
            add_cylinder(bm, (0, 0.05, SHAFT_Z), (0, cap_off, SHAFT_Z), SHAFT_R * 1.45, segments=16, mat_idx=1)
        elif has_e:
            add_cylinder(bm, (-0.05, 0, SHAFT_Z), (-cap_off, 0, SHAFT_Z), SHAFT_R * 1.45, segments=16, mat_idx=1)
        elif has_w:
            add_cylinder(bm, (0.05, 0, SHAFT_Z), (cap_off, 0, SHAFT_Z), SHAFT_R * 1.45, segments=16, mat_idx=1)

    make_obj(f"ShaftHousing_{mask}", bm, mats, parent=s_root, collection=col_static)

    # Animated Rotor Pieces (4-fold symmetry -> 90 deg rotation per 16-frame cycle!)
    rotors: list[tuple[bpy.types.Object, str, float, float]] = []

    if is_straight_ns:
        sh = build_keyed_shaft_object(
            f"RotorNS_{mask}",
            length=0.98,
            parent=a_root,
            collection=col_anim,
            n_flutes=4,
            location=(0.0, 0.0, SHAFT_Z),
            rotation_euler=(math.pi * 0.5, 0.0, 0.0),
        )
        rotors.append((sh, "Y", 1.0, 0.0))
    elif is_straight_ew:
        sh = build_keyed_shaft_object(
            f"RotorEW_{mask}",
            length=0.98,
            parent=a_root,
            collection=col_anim,
            n_flutes=4,
            location=(0.0, 0.0, SHAFT_Z),
            rotation_euler=(0.0, math.pi * 0.5, 0.0),
        )
        rotors.append((sh, "X", 1.0, 0.0))
    else:
        # Individual half-shafts + 12-tooth bevel gears (12 teeth / 4 spokes -> 90 deg = 3 teeth exact period!)
        half_arms = [
            (has_n, "N", (0.0, 0.33, SHAFT_Z), (math.pi * 0.5, 0.0, 0.0), "Y", 1.0, (0.0, 0.165, SHAFT_Z), (-math.pi * 0.5, 0.0, 0.0), True, 0.0),
            (has_s, "S", (0.0, -0.33, SHAFT_Z), (math.pi * 0.5, 0.0, 0.0), "Y", 1.0, (0.0, -0.165, SHAFT_Z), (math.pi * 0.5, 0.0, 0.0), True, 0.0),
            (has_e, "E", (0.33, 0.0, SHAFT_Z), (0.0, math.pi * 0.5, 0.0), "X", -1.0, (0.165, 0.0, SHAFT_Z), (0.0, -math.pi * 0.5, 0.0), False, math.pi / 12.0),
            (has_w, "W", (-0.33, 0.0, SHAFT_Z), (0.0, math.pi * 0.5, 0.0), "X", -1.0, (-0.165, 0.0, SHAFT_Z), (0.0, math.pi * 0.5, 0.0), False, math.pi / 12.0),
        ]
        if deg_count == 0:
            sh = build_keyed_shaft_object(
                "RotorIdle_0",
                length=0.52,
                parent=a_root,
                collection=col_anim,
                n_flutes=4,
                location=(0.0, 0.0, SHAFT_Z),
                rotation_euler=(math.pi * 0.5, 0.0, 0.0),
            )
            rotors.append((sh, "Y", 1.0, 0.0))

        for active, tag, s_loc, s_rot, axis_kind, sign, g_loc, g_rot, is_brass, phase0 in half_arms:
            if not active:
                continue
            arm_len = 0.32 if is_bevel_box else 0.48
            arm_center = s_loc if is_bevel_box else (s_loc[0] * 0.72, s_loc[1] * 0.72, SHAFT_Z)
            sh = build_keyed_shaft_object(
                f"RotorArm_{tag}_{mask}",
                length=arm_len,
                parent=a_root,
                collection=col_anim,
                n_flutes=4,
                add_collars=not is_bevel_box,
                location=arm_center,
                rotation_euler=s_rot,
            )
            rotors.append((sh, axis_kind, sign, 0.0))
            if is_bevel_box:
                bg = build_spur_or_bevel_gear_object(
                    f"Bevel_{tag}_{mask}",
                    n_teeth=12,
                    pitch_radius=0.165,
                    thickness=0.085,
                    bevel_cone_ratio=0.34,
                    n_spokes=4,
                    primary_brass=is_brass,
                    parent=a_root,
                    collection=col_anim,
                    location=g_loc,
                    rotation_euler=g_rot,
                )
                rotors.append((bg, "LOCAL_Z", sign, phase0))

    base_quats = {obj.name: obj.rotation_euler.to_quaternion() for obj, _, _, _ in rotors}

    def set_phase(u: float) -> None:
        # 1/4 turn (90 deg) around each shaft/gear's LOCAL +Z centerline loops 4-flute shafts & 12T 4-spoke bevels seamlessly!
        delta = u * (math.pi * 0.5)
        for obj, _kind, sign, ph0 in rotors:
            ang = sign * delta + ph0
            q0 = base_quats[obj.name]
            dq = Matrix.Rotation(ang, 4, "Z").to_quaternion()
            obj.rotation_euler = (q0 @ dq).to_euler()

    set_phase(0.0)
    return set_phase


# ============================================================================
# 2. `er-gearbox` (1x1, 4 dirs, 16 frames: 16T brass bull <-> 8T steel pinion 2:1)
# ============================================================================

def build_gearbox(
    direction_turn: int,
    col_static: bpy.types.Collection,
    col_anim: bpy.types.Collection,
) -> Callable[[float], None]:
    s_root = create_entity_root(f"GearboxStatic_{direction_turn}", col_static, direction_turn=direction_turn)
    a_root = create_entity_root(f"GearboxAnim_{direction_turn}", col_anim, direction_turn=direction_turn)

    bm = bmesh.new()
    mats = [
        mat_cast_iron("dark"),
        mat_aged_brass(),
        mat_keyway_dark(),
        mat_turned_steel(),
        mat_verdigris_plate(),
    ]

    # Heavy open-top cast-iron gearbox casing with N & S inline shaft ports + W/E bolted side ribs
    add_box(bm, (0.0, 0.0, 0.055), (0.86, 0.86, 0.11), mat_idx=0)
    # Side armor walls leaving top open to view meshing 2:1 gear stage
    add_box(bm, (-0.36, 0.0, 0.21), (0.11, 0.78, 0.24), mat_idx=4)
    add_box(bm, (0.36, 0.0, 0.21), (0.11, 0.78, 0.24), mat_idx=4)
    add_box(bm, (0.0, 0.0, 0.11), (0.60, 0.68, 0.06), mat_idx=2)  # Dark oil sump
    # Central transverse bearing bridge supporting countershafts
    add_box(bm, (0.0, 0.0, 0.19), (0.68, 0.10, 0.14), mat_idx=0)

    # Canonical N (high-speed output) & S (high-torque input) boundary flanges
    add_boundary_flange_port(bm, 0, tile_half_span=0.5, neck_depth=0.10)
    add_boundary_flange_port(bm, 2, tile_half_span=0.5, neck_depth=0.10)

    # 4 heavy brass corner bolts
    for sx in (-0.36, 0.36):
        for sy in (-0.32, 0.32):
            add_cylinder(bm, (sx, sy, 0.33), (sx, sy, 0.37), 0.030, segments=6, mat_idx=1)

    make_obj("GearboxHousing", bm, mats, parent=s_root, collection=col_static)

    # Parallel meshing gear stage visible from 45° overhead:
    # Pitch radii: Bull R1 = 0.20 (16T, 4 spokes) at x = -0.10, Pinion R2 = 0.10 (8T, 2 spokes) at x = +0.20 (sum = 0.30!)
    bull = build_spur_or_bevel_gear_object(
        "GearboxBull16T",
        n_teeth=16,
        pitch_radius=0.195,
        thickness=0.13,
        n_spokes=4,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(-0.095, -0.08, SHAFT_Z + 0.06),
        rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    pinion = build_spur_or_bevel_gear_object(
        "GearboxPinion8T",
        n_teeth=8,
        pitch_radius=0.100,
        thickness=0.14,
        n_spokes=2,
        primary_brass=False,
        parent=a_root,
        collection=col_anim,
        location=(0.195, 0.08, SHAFT_Z + 0.06),
        rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    in_shaft = build_keyed_shaft_object(
        "GearboxInShaft",
        length=0.44,
        parent=a_root,
        collection=col_anim,
        n_flutes=4,
        add_collars=False,
        location=(0.0, -0.27, SHAFT_Z),
        rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    out_shaft = build_keyed_shaft_object(
        "GearboxOutShaft",
        length=0.44,
        parent=a_root,
        collection=col_anim,
        n_flutes=2,
        add_collars=False,
        location=(0.0, 0.27, SHAFT_Z),
        rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )

    q_gear = Matrix.Rotation(math.pi * 0.5, 4, "X").to_quaternion()

    def set_phase(u: float) -> None:
        # Bull (16T, 4 spokes): 90 deg (pi/2) per cycle; Pinion (8T, 2 spokes): -180 deg (-pi) per cycle!
        th1 = u * (math.pi * 0.5)
        th2 = -2.0 * th1 + (math.pi / 8.0)
        bull.rotation_euler = (q_gear @ Matrix.Rotation(th1, 4, "Z").to_quaternion()).to_euler()
        pinion.rotation_euler = (q_gear @ Matrix.Rotation(th2, 4, "Z").to_quaternion()).to_euler()
        in_shaft.rotation_euler = (q_gear @ Matrix.Rotation(th1, 4, "Z").to_quaternion()).to_euler()
        out_shaft.rotation_euler = (q_gear @ Matrix.Rotation(th2, 4, "Z").to_quaternion()).to_euler()

    set_phase(0.0)
    return set_phase


# ============================================================================
# 3. `er-waterwheel` (3x3, 4 dirs, 24 frames: 12-paddle oak/iron wheel + flume splash)
# ============================================================================

def build_waterwheel(
    direction_turn: int,
    col_static: bpy.types.Collection,
    col_anim: bpy.types.Collection,
) -> Callable[[float], None]:
    s_root = create_entity_root(f"WaterwheelStatic_{direction_turn}", col_static, direction_turn=direction_turn)
    a_root = create_entity_root(f"WaterwheelAnim_{direction_turn}", col_anim, direction_turn=direction_turn)

    # Static masonry flume, flowing river raceway, dual cast-iron A-frames, W/E/S shaft ports
    bm = bmesh.new()
    mats = [
        mat_cast_iron("dark"),
        mat_aged_brass(),
        mat_masonry_stone(),
        mat_turned_steel(),
        mat_weathered_timber(),
        mat_water_stream(),
    ]

    # Southern & central stone/iron foundation plinth (3x3 footprint -> [-1.5, 1.5])
    add_box(bm, (0.0, -0.20, 0.08), (2.72, 2.20, 0.16), mat_idx=2)
    # Northern masonry water raceway / flume channel (water rushes East-West under northern paddle overhang!)
    add_box(bm, (0.0, 1.05, 0.18), (2.86, 0.78, 0.36), mat_idx=2)
    add_box(bm, (0.0, 1.05, 0.29), (2.82, 0.56, 0.16), mat_idx=5)  # River stream inside flume
    add_box(bm, (0.0, 1.40, 0.42), (2.86, 0.14, 0.48), mat_idx=2)  # Outer flume retaining wall

    # Heavy cast-iron A-frame piers on West & East sides of the wheel (`x = ±0.78`)
    wheel_z = 0.92
    for sx in (-0.82, 0.82):
        add_box(bm, (sx, -0.05, 0.20), (0.28, 1.65, 0.12), mat_idx=0)
        # Angled front & rear A-frame legs meeting at top journal bearing (`z = wheel_z`)
        add_cylinder(bm, (sx, -0.68, 0.22), (sx, 0.05, wheel_z), 0.095, 0.080, segments=10, mat_idx=0)
        add_cylinder(bm, (sx, 0.76, 0.22), (sx, 0.05, wheel_z), 0.095, 0.080, segments=10, mat_idx=0)
        add_box(bm, (sx, 0.04, 0.54), (0.14, 0.88, 0.10), mat_idx=4)  # Timber cross-tie
        # Top bronze journal saddle
        add_cylinder(bm, (sx - 0.13, 0.05, wheel_z), (sx + 0.13, 0.05, wheel_z), 0.16, segments=18, mat_idx=1)

    # Vertical transfer gear column stepping `wheel_z = 0.92` down to canonical `SHAFT_Z = 0.24`!
    for sx in (-1.12, 1.12):
        add_box(bm, (sx, 0.0, 0.48), (0.22, 0.34, 0.88), mat_idx=0)
    add_box(bm, (0.0, -1.05, 0.18), (0.42, 0.75, 0.22), mat_idx=0)  # Southern output bearing housing

    # Canonical W (-1.5, 0), E (+1.5, 0), and S (0, -1.5) boundary 6-bolt shaft ports!
    add_boundary_flange_port(bm, 3, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.35)
    add_boundary_flange_port(bm, 1, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.35)
    add_boundary_flange_port(bm, 2, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.45)

    make_obj("WaterwheelStaticFrame", bm, mats, parent=s_root, collection=col_static)

    # Animated 12-paddle oak & riveted-iron waterwheel (6 spokes -> 60 deg = 2 paddles per 24-frame cycle!)
    wbm = bmesh.new()
    wmats = [
        mat_weathered_timber(),
        mat_cast_iron("mid"),
        mat_aged_brass(),
        mat_turned_steel(),
    ]
    r_outer = 1.06
    r_inner = 0.76
    w_half = 0.56

    # Central steel axle + brass hubs
    add_cylinder(wbm, (-1.05, 0, 0), (1.05, 0, 0), 0.11, segments=20, mat_idx=3)
    for sx in (-w_half, w_half):
        add_cylinder(wbm, (sx - 0.06, 0, 0), (sx + 0.06, 0, 0), 0.24, segments=18, mat_idx=2)

    # Dual riveted cast-iron shroud rims at `x = ±w_half`
    rim_segs = 36
    for sx in (-w_half, w_half):
        for i in range(rim_segs):
            a0 = 2.0 * math.pi * i / rim_segs
            a1 = 2.0 * math.pi * (i + 1) / rim_segs
            am = 0.5 * (a0 + a1)
            rm = 0.5 * (r_inner + r_outer)
            seg_len = rm * (2.0 * math.pi / rim_segs) * 1.06
            add_box(
                wbm,
                (sx, rm * math.cos(am), rm * math.sin(am)),
                (0.07, seg_len, 0.14),
                mat_idx=1,
                rot_euler=(am + math.pi * 0.5, 0.0, 0.0),
            )
            if i % 3 == 0:
                add_cylinder(
                    wbm,
                    (sx - 0.05, rm * math.cos(am), rm * math.sin(am)),
                    (sx + 0.05, rm * math.cos(am), rm * math.sin(am)),
                    0.025,
                    segments=6,
                    mat_idx=2,
                )

    # 6 pairs of heavy oak radial spokes (60 deg symmetry!)
    for s in range(6):
        ang = 2.0 * math.pi * s / 6.0
        for sx in (-w_half + 0.04, w_half - 0.04):
            add_box(
                wbm,
                (sx, 0.48 * math.cos(ang), 0.48 * math.sin(ang)),
                (0.07, 0.11, 0.72),
                mat_idx=0,
                rot_euler=(ang - math.pi * 0.5, 0.0, 0.0),
            )

    # 12 wide oak bucket paddles spanning across `[-w_half, +w_half]` (30 deg pitch -> 60 deg = 2 paddles!)
    for p in range(12):
        ang = 2.0 * math.pi * p / 12.0
        rp = 0.93
        add_box(
            wbm,
            (0.0, rp * math.cos(ang), rp * math.sin(ang)),
            (w_half * 2.08, 0.055, 0.30),
            mat_idx=0,
            rot_euler=(ang - math.pi * 0.36, 0.0, 0.0),
        )

    wheel_obj = make_obj(
        "WaterwheelRotor",
        wbm,
        wmats,
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.05, wheel_z),
    )

    # Visible exposed transfer spur gear on East side + W/E/S output shafts spinning in lockstep
    side_gear = build_spur_or_bevel_gear_object(
        "WaterwheelDriveGear",
        n_teeth=12,
        pitch_radius=0.30,
        thickness=0.10,
        n_spokes=6,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(0.98, 0.05, wheel_z),
        rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )
    lower_gear = build_spur_or_bevel_gear_object(
        "WaterwheelLowerGear",
        n_teeth=12,
        pitch_radius=0.28,
        thickness=0.10,
        n_spokes=6,
        primary_brass=False,
        parent=a_root,
        collection=col_anim,
        location=(0.98, 0.05, SHAFT_Z + 0.12),
        rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )
    thru_we = build_keyed_shaft_object(
        "WaterwheelShaftWE",
        length=2.92,
        parent=a_root,
        collection=col_anim,
        n_flutes=4,
        location=(0.0, 0.0, SHAFT_Z),
        rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )
    stub_s = build_keyed_shaft_object(
        "WaterwheelShaftS",
        length=0.85,
        parent=a_root,
        collection=col_anim,
        n_flutes=4,
        location=(0.0, -1.04, SHAFT_Z),
        rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )

    # Animated waterline foam & multi-droplet splash clusters along northern flume lip!
    splash_objs: list[tuple[bpy.types.Object, int]] = []
    for k in range(7):
        sbm = bmesh.new()
        kx = -0.54 + 0.18 * k
        bmesh.ops.create_icosphere(sbm, subdivisions=2, radius=0.085, matrix=Matrix.Translation(Vector((kx, 0.0, 0.0))))
        bmesh.ops.create_icosphere(sbm, subdivisions=1, radius=0.055, matrix=Matrix.Translation(Vector((kx + 0.05, 0.08, 0.09))))
        bmesh.ops.create_icosphere(sbm, subdivisions=1, radius=0.045, matrix=Matrix.Translation(Vector((kx - 0.04, -0.06, 0.13))))
        for f in sbm.faces:
            f.material_index = 0
        sobj = make_obj(
            f"WaterSplash_{k}",
            sbm,
            [mat_water_foam(0.86)],
            parent=a_root,
            collection=col_anim,
            location=(0.0, 1.06, 0.39),
            smooth_angle_deg=60.0,
        )
        splash_objs.append((sobj, k))

    q_side = Matrix.Rotation(math.pi * 0.5, 4, "Y").to_quaternion()
    q_ns = Matrix.Rotation(math.pi * 0.5, 4, "X").to_quaternion()

    def set_phase(u: float) -> None:
        # 60 deg (pi/3) advances 2 of 12 paddles & 1 of 6 spokes seamlessly!
        wheel_ang = u * (math.pi / 3.0)
        shaft_ang = u * (math.pi * 0.5)
        wheel_obj.rotation_euler = (wheel_ang, 0.0, 0.0)
        side_gear.rotation_euler = (q_side @ Matrix.Rotation(wheel_ang, 4, "Z").to_quaternion()).to_euler()
        lower_gear.rotation_euler = (q_side @ Matrix.Rotation(-wheel_ang, 4, "Z").to_quaternion()).to_euler()
        thru_we.rotation_euler = (q_side @ Matrix.Rotation(shaft_ang, 4, "Z").to_quaternion()).to_euler()
        stub_s.rotation_euler = (q_ns @ Matrix.Rotation(shaft_ang, 4, "Z").to_quaternion()).to_euler()

        # 2 paddle splash pulses per 60-deg cycle (each 30-deg paddle lifts foam crest!)
        for sobj, idx in splash_objs:
            pulse = 0.5 + 0.5 * math.sin(2.0 * math.pi * (2.0 * u - idx * 0.15))
            sobj.location = (0.0, 1.04 + 0.10 * pulse, 0.36 + 0.18 * pulse)
            sc = 0.70 + 0.55 * pulse
            sobj.scale = (1.0, sc, sc)

    set_phase(0.0)
    return set_phase


# ============================================================================
# 4. `er-windmill` (3x3, starter wind turbine, 24 frames: 6-blade rotor + bevel shaft)
# ============================================================================

def build_windmill(
    direction_turn: int,
    col_static: bpy.types.Collection,
    col_anim: bpy.types.Collection,
) -> Callable[[float], None]:
    s_root = create_entity_root(f"WindmillStatic_{direction_turn}", col_static, direction_turn=direction_turn)
    a_root = create_entity_root(f"WindmillAnim_{direction_turn}", col_anim, direction_turn=direction_turn)

    bm = bmesh.new()
    mats = [
        mat_cast_iron("dark"),
        mat_aged_brass(),
        mat_masonry_stone(),
        mat_turned_steel(),
        mat_weathered_timber(),
        mat_verdigris_plate(),
    ]

    hub_z = 1.34
    # 4 corner stone & iron footings + central takeoff gearbox plinth
    add_box(bm, (0.0, 0.0, 0.06), (2.40, 2.40, 0.12), mat_idx=2)
    for sx in (-0.92, 0.92):
        for sy in (-0.92, 0.92):
            add_box(bm, (sx, sy, 0.16), (0.42, 0.42, 0.20), mat_idx=2)
            # Tapered heavy timber/iron pylon legs rising to upper turret cap (`z = 1.16`)
            add_cylinder(bm, (sx, sy, 0.22), (sx * 0.34, sy * 0.34, 1.16), 0.095, 0.072, segments=8, mat_idx=0)

    # Mid-level & upper riveted iron X-bracing collars
    for ring_z, span in ((0.64, 1.32), (1.08, 0.80)):
        add_box(bm, (0.0, span * 0.5, ring_z), (span, 0.09, 0.09), mat_idx=5)
        add_box(bm, (0.0, -span * 0.5, ring_z), (span, 0.09, 0.09), mat_idx=5)
        add_box(bm, (span * 0.5, 0.0, ring_z), (0.09, span, 0.09), mat_idx=5)
        add_box(bm, (-span * 0.5, 0.0, ring_z), (0.09, span, 0.09), mat_idx=5)

    # Top cast-iron nacelle & brass yaw ring + rear wooden tail vane
    add_cylinder(bm, (0.0, 0.0, 1.12), (0.0, 0.0, 1.22), 0.44, segments=24, mat_idx=1)
    add_box(bm, (0.0, 0.05, hub_z), (0.42, 0.72, 0.26), mat_idx=0)
    # Tail rudder vane pointing North
    add_box(bm, (0.0, 0.64, hub_z + 0.04), (0.06, 0.56, 0.08), mat_idx=4)
    add_box(bm, (0.0, 0.92, hub_z + 0.10), (0.05, 0.34, 0.30), mat_idx=5)

    # Bottom open bevel-gear takeoff cradle + W & E canonical boundary shaft flanges
    add_box(bm, (0.0, 0.0, 0.16), (0.76, 0.66, 0.16), mat_idx=0)
    add_boundary_flange_port(bm, 3, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.45)
    add_boundary_flange_port(bm, 1, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.45)
    # Connecting stationary bearing pedestals along W-E base
    add_pillow_block_bearing(bm, (-0.82, 0.0), shaft_along_y=False)
    add_pillow_block_bearing(bm, (0.82, 0.0), shaft_along_y=False)

    make_obj("WindmillPylon", bm, mats, parent=s_root, collection=col_static)

    # Animated 6-blade industrial canvas-and-timber wind rotor (large prominent sails!)
    rbm = bmesh.new()
    rmats = [
        mat_weathered_timber(),
        mat_sail_canvas(),
        mat_aged_brass(),
        mat_cast_iron("mid"),
    ]
    add_cylinder(rbm, (0, 0, -0.20), (0, 0, 0.20), 0.19, 0.15, segments=18, mat_idx=2)
    add_cylinder(rbm, (0, 0, -0.04), (0, 0, 0.04), 0.42, 0.42, segments=24, mat_idx=3)  # Iron spider ring
    blade_r = 1.12
    for b in range(6):
        ang = 2.0 * math.pi * b / 6.0
        rmid = 0.5 * (0.15 + blade_r)
        add_box(
            rbm,
            (rmid * math.cos(ang), rmid * math.sin(ang), 0.0),
            (blade_r - 0.12, 0.072, 0.072),
            mat_idx=0,
            rot_euler=(0.0, 0.0, ang),
        )
        # Wide slatted canvas sail pitched 28 deg so sails fill silhouette dramatically!
        v_mid = 0.68
        q_blade = Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(math.radians(28.0), 4, "X")
        add_box(
            rbm,
            (v_mid * math.cos(ang) - 0.13 * math.sin(ang), v_mid * math.sin(ang) + 0.13 * math.cos(ang), 0.01),
            (0.78, 0.30, 0.030),
            mat_idx=1,
            rot_euler=q_blade.to_euler(),
        )
        for rrib in (0.44, 0.68, 0.92):
            add_box(
                rbm,
                (rrib * math.cos(ang) - 0.13 * math.sin(ang), rrib * math.sin(ang) + 0.13 * math.cos(ang), 0.024),
                (0.038, 0.31, 0.036),
                mat_idx=0,
                rot_euler=q_blade.to_euler(),
            )

    # Pitch rotor slightly upward (-18 deg) so 45-deg overhead camera sees full circular sweep!
    rotor_obj = make_obj(
        "WindmillRotor6B",
        rbm,
        rmats,
        parent=a_root,
        collection=col_anim,
        location=(0.0, -0.44, hub_z),
        rotation_euler=(math.radians(72.0), 0.0, 0.0),
    )

    # Vertical central steel drive shaft + bottom brass crown bevel gear + W-E horizontal output shaft!
    v_shaft = build_keyed_shaft_object(
        "WindmillVertShaft",
        length=1.06,
        parent=a_root,
        collection=col_anim,
        n_flutes=4,
        location=(0.0, 0.0, 0.74),
        rotation_euler=(0.0, 0.0, 0.0),
    )
    bot_bevel = build_spur_or_bevel_gear_object(
        "WindmillBotBevel",
        n_teeth=12,
        pitch_radius=0.20,
        thickness=0.09,
        bevel_cone_ratio=0.32,
        n_spokes=4,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.0, SHAFT_Z + 0.14),
        rotation_euler=(math.pi, 0.0, 0.0),
    )
    we_shaft = build_keyed_shaft_object(
        "WindmillOutShaftWE",
        length=2.92,
        parent=a_root,
        collection=col_anim,
        n_flutes=4,
        location=(0.0, 0.0, SHAFT_Z),
        rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )

    q_rotor = Matrix.Rotation(math.radians(72.0), 4, "X").to_quaternion()
    q_we = Matrix.Rotation(math.pi * 0.5, 4, "Y").to_quaternion()

    def set_phase(u: float) -> None:
        # 6 blades -> 60 deg (pi/3) per 24 frames; 4-flute shafts & 12T 4-spoke bevel -> 90 deg (pi/2) per 24 frames!
        b_ang = u * (math.pi / 3.0)
        s_ang = u * (math.pi * 0.5)
        rotor_obj.rotation_euler = (q_rotor @ Matrix.Rotation(b_ang, 4, "Z").to_quaternion()).to_euler()
        v_shaft.rotation_euler = (0.0, 0.0, s_ang)
        bot_bevel.rotation_euler = (math.pi, 0.0, -s_ang)
        we_shaft.rotation_euler = (q_we @ Matrix.Rotation(s_ang, 4, "Z").to_quaternion()).to_euler()

    set_phase(0.0)
    return set_phase


# ============================================================================
# 5. `er-mechanical-drill` (3x3, 4 dirs, 24 frames: 2-start helical auger + reciprocating carriage)
# ============================================================================

def build_mechanical_drill(
    direction_turn: int,
    col_static: bpy.types.Collection,
    col_anim: bpy.types.Collection,
) -> Callable[[float], None]:
    s_root = create_entity_root(f"DrillStatic_{direction_turn}", col_static, direction_turn=direction_turn)
    a_root = create_entity_root(f"DrillAnim_{direction_turn}", col_anim, direction_turn=direction_turn)

    bm = bmesh.new()
    mats = [
        mat_cast_iron("dark"),
        mat_aged_brass(),
        mat_verdigris_plate(),
        mat_turned_steel(),
        mat_masonry_stone(),
    ]

    # Open-center octagonal/square cast-iron ground collar + 4 corner riveted verdigris footings
    for sx in (-1.02, 1.02):
        for sy in (-1.02, 1.02):
            add_box(bm, (sx, sy, 0.12), (0.56, 0.56, 0.24), mat_idx=2)
            add_cylinder(bm, (sx, sy, 0.20), (sx * 0.42, sy * 0.42, 1.52), 0.10, 0.078, segments=8, mat_idx=0)

    # Ground bore guide ring (`r = 0.46`)
    add_cylinder(bm, (0.0, 0.0, 0.02), (0.0, 0.0, 0.16), 0.52, 0.48, segments=24, mat_idx=0)
    add_cylinder(bm, (0.0, 0.0, 0.16), (0.0, 0.0, 0.20), 0.42, segments=20, mat_idx=1)

    # Twin vertical polished steel guide columns (`x = ±0.46`) + upper crown head (`z = 1.56`)
    for sx in (-0.48, 0.48):
        add_cylinder(bm, (sx, 0.0, 0.12), (sx, 0.0, 1.54), 0.055, segments=14, mat_idx=3)
    add_box(bm, (0.0, 0.0, 1.56), (1.16, 0.72, 0.22), mat_idx=2)
    add_cylinder(bm, (0.0, 0.0, 1.67), (0.0, 0.0, 1.78), 0.24, segments=18, mat_idx=1)

    # Northern ore discharge chute (`+Y` edge)
    add_box(bm, (0.0, 1.02, 0.24), (0.76, 0.88, 0.22), mat_idx=2, rot_euler=(-0.18, 0.0, 0.0))
    add_box(bm, (-0.34, 1.02, 0.36), (0.08, 0.86, 0.18), mat_idx=0, rot_euler=(-0.18, 0.0, 0.0))
    add_box(bm, (0.34, 1.02, 0.36), (0.08, 0.86, 0.18), mat_idx=0, rot_euler=(-0.18, 0.0, 0.0))

    # Canonical W & E through-shaft ports (`±1.5, 0`) + bearing stands
    add_boundary_flange_port(bm, 3, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.35)
    add_boundary_flange_port(bm, 1, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.35)
    add_pillow_block_bearing(bm, (-0.95, 0.0), shaft_along_y=False)
    add_pillow_block_bearing(bm, (0.95, 0.0), shaft_along_y=False)

    make_obj("DrillDerrickStatic", bm, mats, parent=s_root, collection=col_static)

    # Animated 2-start Helical Steel Auger Bit (rotates 180 deg per 24 frames = exact 2-start loop!)
    abm = bmesh.new()
    amats = [mat_turned_steel(), mat_keyway_dark(), mat_aged_brass()]
    # Central auger core shaft (`z = 0.02 .. 1.50`)
    add_cylinder(abm, (0, 0, 0.02), (0, 0, 1.48), 0.12, segments=18, mat_idx=1)
    # 2-start bold helical auger blades (`0 deg` and `180 deg`) so 180-deg rotation screw-feeds visibly downward!
    helix_steps = 44
    z_lo, z_hi = 0.05, 1.15
    turns = 2.5
    for start_idx in (0, 1):
        base_phi = start_idx * math.pi
        for i in range(helix_steps):
            t = i / helix_steps
            z = z_lo + (z_hi - z_lo) * t
            ang = base_phi + turns * 2.0 * math.pi * t
            r_blade = 0.31 * (0.65 + 0.35 * min(1.0, t * 4.0))
            rmid = 0.5 * (0.11 + r_blade)
            add_box(
                abm,
                (rmid * math.cos(ang), rmid * math.sin(ang), z),
                (r_blade - 0.08, 0.11, 0.042),
                mat_idx=0,
                rot_euler=(0.35, 0.0, ang),
            )

    auger_obj = make_obj("DrillHelicalAuger", abm, amats, parent=a_root, collection=col_anim)

    # Reciprocating vertical drill carriage & upper bevel crown gear
    cbm = bmesh.new()
    add_box(cbm, (0.0, 0.0, 0.0), (1.12, 0.44, 0.20), mat_idx=0)
    for sx in (-0.48, 0.48):
        add_cylinder(cbm, (sx, 0.0, -0.15), (sx, 0.0, 0.15), 0.10, segments=14, mat_idx=1)
    carriage_obj = make_obj(
        "DrillFeedCarriage",
        cbm,
        [mat_cast_iron("mid"), mat_aged_brass()],
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.0, 1.12),
    )

    crown_gear = build_spur_or_bevel_gear_object(
        "DrillCrownGear",
        n_teeth=14,
        pitch_radius=0.34,
        thickness=0.10,
        n_spokes=2,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.0, 0.96),
    )
    thru_we = build_keyed_shaft_object(
        "DrillThruShaftWE",
        length=2.92,
        parent=a_root,
        collection=col_anim,
        n_flutes=4,
        location=(0.0, 0.0, SHAFT_Z),
        rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )

    # Animated rock/ore chip chunks bouncing at bore collar
    chips: list[tuple[bpy.types.Object, int]] = []
    for k in range(6):
        kbm = bmesh.new()
        add_box(kbm, (0, 0, 0), (0.11, 0.09, 0.08), mat_idx=0, rot_euler=(0.4 * k, 0.3 * k, 0.7 * k))
        kobj = make_obj(f"DrillOreChip_{k}", kbm, [mat_masonry_stone()], parent=a_root, collection=col_anim)
        chips.append((kobj, k))

    q_we = Matrix.Rotation(math.pi * 0.5, 4, "Y").to_quaternion()

    def set_phase(u: float) -> None:
        # 2-start auger & 14T 2-spoke crown gear rotate 180 deg (pi) per 24-frame cycle!
        # Sign chosen so helical flights visibly screw DOWNWARD into the ore bed!
        auger_ang = -u * math.pi
        shaft_ang = u * (math.pi * 0.5)
        feed_z = 0.13 * math.sin(2.0 * math.pi * u)

        auger_obj.rotation_euler = (0.0, 0.0, auger_ang)
        auger_obj.location = (0.0, 0.0, feed_z * 0.5)
        carriage_obj.location = (0.0, 0.0, 1.12 + feed_z)
        crown_gear.location = (0.0, 0.0, 0.96 + feed_z)
        crown_gear.rotation_euler = (0.0, 0.0, auger_ang)
        thru_we.rotation_euler = (q_we @ Matrix.Rotation(shaft_ang, 4, "Z").to_quaternion()).to_euler()

        for kobj, idx in chips:
            ang = 2.0 * math.pi * (idx / 6.0) + 0.35 * math.sin(2.0 * math.pi * u + idx)
            hop = max(0.0, math.sin(2.0 * math.pi * (u + idx / 6.0)))
            rad = 0.38 + 0.14 * hop
            kobj.location = (rad * math.cos(ang), rad * math.sin(ang), 0.16 + 0.14 * hop)

    set_phase(0.0)
    return set_phase


# ============================================================================
# 6. `er-mechanical-assembler` (3x3, 4 dirs, 24 frames: gear train + crank-slider press)
# ============================================================================

def build_mechanical_assembler(
    direction_turn: int,
    col_static: bpy.types.Collection,
    col_anim: bpy.types.Collection,
) -> Callable[[float], None]:
    s_root = create_entity_root(f"AssemblerStatic_{direction_turn}", col_static, direction_turn=direction_turn)
    a_root = create_entity_root(f"AssemblerAnim_{direction_turn}", col_anim, direction_turn=direction_turn)

    bm = bmesh.new()
    mats = [
        mat_cast_iron("dark"),
        mat_aged_brass(),
        mat_verdigris_plate(),
        mat_turned_steel(),
        mat_keyway_dark(),
        mat_ember_glow(),
        mat_oxidized_copper(),
        mat_cast_iron("mid"),
    ]

    # Open-top 45-deg industrial pit chassis with Factorio's signature sloped riveted verdigris armor skirts!
    add_box(bm, (0.0, 0.0, 0.10), (2.58, 2.58, 0.20), mat_idx=0)
    add_box(bm, (0.0, 0.0, 0.19), (2.10, 2.10, 0.08), mat_idx=4)  # Dark recessed oil pit

    # Rich internal mechanical bed rails, copper lubrication pipes, pressure manifold & tool racks!
    for ry in (-0.64, -0.26, 0.34):
        add_box(bm, (0.0, ry, 0.24), (1.96, 0.11, 0.07), mat_idx=7)
    # Copper hydraulic/lubrication pipes + brass accumulator cylinder on NW corner
    add_cylinder(bm, (-0.96, 0.72, 0.22), (-0.96, 0.88, 0.82), 0.18, segments=18, mat_idx=1)
    add_cylinder(bm, (-0.96, 0.78, 0.78), (-0.42, 0.78, 0.78), 0.048, segments=12, mat_idx=6)
    add_cylinder(bm, (-0.42, 0.78, 0.78), (-0.42, 0.78, 0.30), 0.048, segments=12, mat_idx=6)
    add_cylinder(bm, (0.76, -0.78, 0.28), (0.76, 0.62, 0.28), 0.045, segments=12, mat_idx=6)
    add_box(bm, (0.72, -0.56, 0.34), (0.38, 0.44, 0.22), mat_idx=7)  # Auxiliary feed gearbox

    # Sloped segmented armor skirts around S, N, W, E perimeters with brass rivets!
    for i in range(-2, 3):
        off = i * 0.48
        add_box(bm, (off, -1.22, 0.28), (0.43, 0.12, 0.44), mat_idx=2, rot_euler=(0.36, 0.0, 0.0))
        add_cylinder(bm, (off - 0.14, -1.27, 0.38), (off - 0.14, -1.31, 0.40), 0.022, segments=6, mat_idx=1)
        add_cylinder(bm, (off + 0.14, -1.27, 0.38), (off + 0.14, -1.31, 0.40), 0.022, segments=6, mat_idx=1)
        add_box(bm, (off, 1.22, 0.34), (0.43, 0.12, 0.56), mat_idx=2, rot_euler=(-0.28, 0.0, 0.0))
    for i in (-1, 1):
        off = i * 0.82
        add_box(bm, (-1.22, off, 0.30), (0.12, 0.56, 0.46), mat_idx=2, rot_euler=(0.0, -0.32, 0.0))
        add_box(bm, (1.22, off, 0.30), (0.12, 0.56, 0.46), mat_idx=2, rot_euler=(0.0, 0.32, 0.0))

    # Corner heavy cast-iron stanchions + overhead press gantry bridge (`y = 0.16, z = 1.18`)
    for sx in (-1.12, 1.12):
        for sy in (-1.12, 1.12):
            add_box(bm, (sx, sy, 0.34), (0.28, 0.28, 0.52), mat_idx=0)
            add_cylinder(bm, (sx, sy, 0.60), (sx, sy, 0.65), 0.045, segments=6, mat_idx=1)

    for sx in (-0.88, 0.88):
        add_box(bm, (sx, 0.16, 0.72), (0.24, 0.34, 1.08), mat_idx=0)
    # Lowered & sculpted rear gantry beam so full brass gear train stands proudly visible above/in front!
    add_box(bm, (0.0, 0.22, 1.18), (1.96, 0.26, 0.18), mat_idx=7)
    add_box(bm, (0.0, -0.10, 0.86), (0.42, 0.36, 0.30), mat_idx=2)

    # Central heavy forging anvil bolster + glowing hot steel billet workpiece (`(0, -0.10, 0.34)`)
    add_box(bm, (0.0, -0.10, 0.28), (0.82, 0.72, 0.20), mat_idx=0)
    add_box(bm, (0.0, -0.10, 0.40), (0.56, 0.46, 0.06), mat_idx=3)
    add_box(bm, (0.0, -0.10, 0.45), (0.30, 0.24, 0.055), mat_idx=5)

    # Canonical W & E pass-through shaft flanges (`±1.5, 0`)
    add_boundary_flange_port(bm, 3, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.35)
    add_boundary_flange_port(bm, 1, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.35)

    make_obj("AssemblerChassisStatic", bm, mats, parent=s_root, collection=col_static)

    # Animated Mechanisms:
    # 1. W-E pass-through line shaft
    thru_we = build_keyed_shaft_object(
        "AssemblerThruShaftWE",
        length=2.92,
        parent=a_root,
        collection=col_anim,
        n_flutes=4,
        location=(0.0, 0.0, SHAFT_Z),
        rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )

    # 2. Unbroken 3-gear overhead meshing train (`16T Brass (-0.58)` <-> `16T Steel Crank (0.0)` <-> `8T Brass Pinion (+0.44)`)!
    gear_bull = build_spur_or_bevel_gear_object(
        "AssemblerBull16T",
        n_teeth=16,
        pitch_radius=0.29,
        thickness=0.11,
        n_spokes=4,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(-0.58, 0.04, 1.02),
        rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    gear_center = build_spur_or_bevel_gear_object(
        "AssemblerCenter16T",
        n_teeth=16,
        pitch_radius=0.29,
        thickness=0.11,
        n_spokes=4,
        primary_brass=False,
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.04, 1.02),
        rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    gear_pinion = build_spur_or_bevel_gear_object(
        "AssemblerPinion8T",
        n_teeth=8,
        pitch_radius=0.15,
        thickness=0.12,
        n_spokes=2,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(0.44, 0.04, 1.02),
        rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )

    # 3. Full-revolution eccentric crank disc (`1 full turn = 2*pi` over 24 frames!) driving vertical forging ram!
    cbm = bmesh.new()
    add_cylinder(cbm, (0, -0.06, 0), (0, 0.06, 0), 0.24, segments=24, mat_idx=0)
    # Off-center brass crankpin at `r_crank = 0.14` along local +X
    r_crank = 0.14
    add_cylinder(cbm, (r_crank, -0.14, 0), (r_crank, 0.08, 0), 0.055, segments=12, mat_idx=1)
    add_box(cbm, (-0.09, 0.0, 0.0), (0.14, 0.14, 0.28), mat_idx=2)  # Counterweight crescent
    crank_disc = make_obj(
        "AssemblerCrankDisc",
        cbm,
        [mat_turned_steel(), mat_aged_brass(), mat_cast_iron("mid")],
        parent=a_root,
        collection=col_anim,
        location=(0.0, -0.10, 1.24),
    )

    # Heavy vertical forging ram + die head
    rbm = bmesh.new()
    add_box(rbm, (0.0, 0.0, 0.22), (0.20, 0.20, 0.48), mat_idx=0)
    add_box(rbm, (0.0, 0.0, -0.02), (0.42, 0.34, 0.14), mat_idx=1)  # Forging die head
    ram_obj = make_obj(
        "AssemblerPressRam",
        rbm,
        [mat_turned_steel(), mat_aged_brass()],
        parent=a_root,
        collection=col_anim,
        location=(0.0, -0.10, 0.64),
    )

    # Connecting rod linking crankpin `(r_crank*cos, -0.22, 1.24 + r_crank*sin)` to ram wrist pin
    l_rod = 0.46
    conbm = bmesh.new()
    add_box(conbm, (0.0, 0.0, 0.0), (0.09, 0.07, l_rod), mat_idx=0)
    add_cylinder(conbm, (0, -0.05, l_rod * 0.5), (0, 0.05, l_rod * 0.5), 0.075, segments=12, mat_idx=1)
    add_cylinder(conbm, (0, -0.05, -l_rod * 0.5), (0, 0.05, -l_rod * 0.5), 0.075, segments=12, mat_idx=1)
    conrod_obj = make_obj(
        "AssemblerConRod",
        conbm,
        [mat_aged_brass(), mat_turned_steel()],
        parent=a_root,
        collection=col_anim,
    )

    # Reciprocating horizontal workpiece feeder slide on left bed (`x = -0.62 .. -0.36`)
    fbm = bmesh.new()
    add_box(fbm, (0.0, 0.0, 0.0), (0.38, 0.32, 0.14), mat_idx=0)
    add_box(fbm, (0.14, 0.0, 0.08), (0.18, 0.18, 0.08), mat_idx=1)
    feeder_obj = make_obj(
        "AssemblerFeederSlide",
        fbm,
        [mat_cast_iron("mid"), mat_aged_brass()],
        parent=a_root,
        collection=col_anim,
        location=(-0.56, -0.52, 0.34),
    )

    q_we = Matrix.Rotation(math.pi * 0.5, 4, "Y").to_quaternion()
    q_face = Matrix.Rotation(math.pi * 0.5, 4, "X").to_quaternion()

    def set_phase(u: float) -> None:
        # Exact crank-slider kinematics over 1 full crank revolution (2*pi) per 24 frames!
        theta = 2.0 * math.pi * u
        bull_ang = u * (math.pi * 0.5)       # 16T 4-spoke bull: 90 deg
        pin_ang = -2.0 * bull_ang + (math.pi / 8.0)  # 8T 2-spoke pinion: -180 deg
        shaft_ang = u * (math.pi * 0.5)

        thru_we.rotation_euler = (q_we @ Matrix.Rotation(shaft_ang, 4, "Z").to_quaternion()).to_euler()
        gear_bull.rotation_euler = (q_face @ Matrix.Rotation(bull_ang, 4, "Z").to_quaternion()).to_euler()
        gear_center.rotation_euler = (q_face @ Matrix.Rotation(-bull_ang + (math.pi / 16.0), 4, "Z").to_quaternion()).to_euler()
        gear_pinion.rotation_euler = (q_face @ Matrix.Rotation(2.0 * bull_ang, 4, "Z").to_quaternion()).to_euler()
        crank_disc.rotation_euler = (0.0, -theta, 0.0)

        # Crankpin position in XZ plane (around `(0, -0.18, 1.24)`)
        px = r_crank * math.cos(theta)
        pz = 1.24 + r_crank * math.sin(theta)
        dz = math.sqrt(max(0.05, l_rod * l_rod - px * px))
        wrist_z = pz - dz

        ram_obj.location = (0.0, -0.10, wrist_z - 0.14)
        mid_x = 0.5 * px
        mid_z = 0.5 * (pz + wrist_z)
        rod_tilt = math.atan2(px, pz - wrist_z)
        conrod_obj.location = (mid_x, -0.22, mid_z)
        conrod_obj.rotation_euler = (0.0, rod_tilt, 0.0)

        # Horizontal feeder pushes billet right when ram is raised (`sin(theta) > 0`)!
        feeder_obj.location = (-0.60 + 0.16 * math.sin(theta), -0.46, 0.34)

    set_phase(0.0)
    return set_phase
