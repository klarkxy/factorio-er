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
    # Recessed dark wet-stone/timber sluice trough on northern shoreline (no bright cyan block!)
    add_box(bm, (0.0, 1.04, 0.10), (2.80, 0.72, 0.16), mat_idx=2)
    add_box(bm, (0.0, 0.72, 0.24), (2.80, 0.12, 0.28), mat_idx=4)  # Inner timber sluice sill
    add_box(bm, (0.0, 1.38, 0.28), (2.80, 0.14, 0.36), mat_idx=2)  # Outer stone sluice wall
    add_box(bm, (-1.34, 1.05, 0.26), (0.12, 0.62, 0.32), mat_idx=0)  # Iron sluice gate W
    add_box(bm, (1.34, 1.05, 0.26), (0.12, 0.62, 0.32), mat_idx=0)   # Iron sluice gate E
    add_box(bm, (0.0, 1.05, 0.185), (2.56, 0.52, 0.05), mat_idx=5)   # Low recessed dark wet raceway water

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
# 4. `er-windmill` (3x3, starter wind turbine, 24 frames: W/E/S 3-port + clear front rotor)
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

    hub_z = 1.24
    # Stone/iron foundation plinth keeping central (0,0) bevel junction clear & grounded
    add_box(bm, (0.0, 0.08, 0.06), (2.36, 2.24, 0.12), mat_idx=2)

    # Set pylon legs behind the front rotor plane (`sy in {-0.24, +0.86}`) so the cantilevered
    # front rotor at `y = -0.70` spins 100% CLEAR in front of all tower legs and braces,
    # while staying safely inside the 320x320 canvas across all 4 rotations (N/E/S/W)!
    leg_bases = [(-0.82, -0.24), (0.82, -0.24), (-0.86, 0.86), (0.86, 0.86)]
    leg_tops = [(-0.26, -0.10), (0.26, -0.10), (-0.28, 0.28), (0.28, 0.28)]
    for (bx, by), (tx, ty) in zip(leg_bases, leg_tops):
        add_box(bm, (bx, by, 0.15), (0.38, 0.38, 0.18), mat_idx=2)
        add_cylinder(bm, (bx, by, 0.20), (tx, ty, 1.08), 0.092, 0.072, segments=8, mat_idx=0)

    # Mid-level & upper riveted iron bracing collars (strictly behind `y = -0.16`!)
    add_box(bm, (0.0, -0.16, 0.62), (1.14, 0.085, 0.085), mat_idx=5)
    add_box(bm, (0.0, 0.58, 0.62), (1.18, 0.085, 0.085), mat_idx=5)
    add_box(bm, (-0.56, 0.21, 0.62), (0.085, 0.82, 0.085), mat_idx=5)
    add_box(bm, (0.56, 0.21, 0.62), (0.085, 0.82, 0.085), mat_idx=5)

    add_box(bm, (0.0, -0.11, 0.98), (0.66, 0.08, 0.08), mat_idx=5)
    add_box(bm, (0.0, 0.27, 0.98), (0.68, 0.08, 0.08), mat_idx=5)
    add_box(bm, (-0.30, 0.08, 0.98), (0.08, 0.46, 0.08), mat_idx=5)
    add_box(bm, (0.30, 0.08, 0.98), (0.08, 0.46, 0.08), mat_idx=5)

    # Top brass yaw ring centered over vertical drive shaft `(0, 0, 1.08)` + cantilevered front nacelle boom (`y = -0.64..+0.24`)
    add_cylinder(bm, (0.0, 0.0, 1.04), (0.0, 0.0, 1.14), 0.38, segments=24, mat_idx=1)
    # Open-top cantilevered nacelle cradle so upper bevel gear & rotor axle are exposed
    add_box(bm, (0.0, -0.20, hub_z - 0.10), (0.38, 0.86, 0.10), mat_idx=0)
    add_cylinder(bm, (0.0, -0.56, hub_z), (0.0, -0.42, hub_z), 0.145, segments=16, mat_idx=1)  # Front rotor journal
    # Tail rudder vane pointing North (`+Y`)
    add_box(bm, (0.0, 0.50, hub_z), (0.06, 0.58, 0.08), mat_idx=4)
    add_box(bm, (0.0, 0.84, hub_z + 0.06), (0.05, 0.34, 0.28), mat_idx=5)

    # Bottom open bevel-gear 3-way takeoff cradle at `(0, 0)` + canonical W, E, AND S boundary shaft ports!
    add_box(bm, (0.0, 0.0, 0.10), (0.68, 0.68, 0.10), mat_idx=0)
    add_boundary_flange_port(bm, 3, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.35)  # West
    add_boundary_flange_port(bm, 1, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.35)  # East
    add_boundary_flange_port(bm, 2, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.35)  # South (master_design_spec §1.2A!)
    add_pillow_block_bearing(bm, (-0.88, 0.0), shaft_along_y=False)
    add_pillow_block_bearing(bm, (0.88, 0.0), shaft_along_y=False)
    add_pillow_block_bearing(bm, (0.0, -0.88), shaft_along_y=True)

    make_obj("WindmillPylon", bm, mats, parent=s_root, collection=col_static)

    # Animated 6-blade industrial canvas-and-timber wind rotor cantilevered at `y = -0.70` (0 tower collision, 0 canvas clipping!)
    rbm = bmesh.new()
    rmats = [
        mat_weathered_timber(),
        mat_sail_canvas(),
        mat_aged_brass(),
        mat_cast_iron("mid"),
    ]
    add_cylinder(rbm, (0, 0, -0.15), (0, 0, 0.15), 0.17, 0.135, segments=18, mat_idx=2)
    add_cylinder(rbm, (0, 0, -0.035), (0, 0, 0.035), 0.35, 0.35, segments=24, mat_idx=3)
    blade_r = 0.92
    for b in range(6):
        ang = 2.0 * math.pi * b / 6.0
        rmid = 0.5 * (0.14 + blade_r)
        add_box(
            rbm,
            (rmid * math.cos(ang), rmid * math.sin(ang), 0.0),
            (blade_r - 0.12, 0.064, 0.064),
            mat_idx=0,
            rot_euler=(0.0, 0.0, ang),
        )
        v_mid = 0.56
        q_blade = Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(math.radians(26.0), 4, "X")
        add_box(
            rbm,
            (v_mid * math.cos(ang) - 0.11 * math.sin(ang), v_mid * math.sin(ang) + 0.11 * math.cos(ang), 0.01),
            (0.62, 0.25, 0.026),
            mat_idx=1,
            rot_euler=q_blade.to_euler(),
        )
        for rrib in (0.37, 0.56, 0.75):
            add_box(
                rbm,
                (rrib * math.cos(ang) - 0.11 * math.sin(ang), rrib * math.sin(ang) + 0.11 * math.cos(ang), 0.022),
                (0.034, 0.26, 0.032),
                mat_idx=0,
                rot_euler=q_blade.to_euler(),
            )

    # 84-deg pitch (`6 deg` windward tilt): keeps top tip inside [-152 px] when rotated South and clear of legs!
    rotor_pitch = math.radians(84.0)
    rotor_obj = make_obj(
        "WindmillRotor6B",
        rbm,
        rmats,
        parent=a_root,
        collection=col_anim,
        location=(0.0, -0.70, hub_z),
        rotation_euler=(rotor_pitch, 0.0, 0.0),
    )

    # Horizontal nacelle shaft + upper bevel pair -> vertical central drive shaft -> bottom 3-way T-bevel takeoff (W-E + S)!
    nacelle_shaft = build_keyed_shaft_object(
        "WindmillNacelleShaft",
        length=0.56,
        parent=a_root,
        collection=col_anim,
        n_flutes=4,
        add_collars=False,
        location=(0.0, -0.38, hub_z),
        rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    top_bevel = build_spur_or_bevel_gear_object(
        "WindmillTopBevel",
        n_teeth=12,
        pitch_radius=0.18,
        thickness=0.08,
        bevel_cone_ratio=0.32,
        n_spokes=4,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.0, hub_z - 0.04),
        rotation_euler=(0.0, 0.0, 0.0),
    )
    v_shaft = build_keyed_shaft_object(
        "WindmillVertShaft",
        length=0.88,
        parent=a_root,
        collection=col_anim,
        n_flutes=4,
        location=(0.0, 0.0, 0.72),
        rotation_euler=(0.0, 0.0, 0.0),
    )
    bot_bevel = build_spur_or_bevel_gear_object(
        "WindmillBotBevel",
        n_teeth=12,
        pitch_radius=0.21,
        thickness=0.09,
        bevel_cone_ratio=0.34,
        n_spokes=4,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.0, SHAFT_Z + 0.14),
        rotation_euler=(math.pi, 0.0, 0.0),
    )

    # Continuous W-E pass-through shaft driven by `w_pinion` + South takeoff half-shaft driven by `s_pinion` (true 3-way T-bevel!)
    we_shaft = build_keyed_shaft_object(
        "WindmillOutWE", length=2.92, parent=a_root, collection=col_anim, n_flutes=4,
        location=(0.0, 0.0, SHAFT_Z), rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )
    s_shaft = build_keyed_shaft_object(
        "WindmillOutS", length=1.18, parent=a_root, collection=col_anim, n_flutes=4,
        location=(0.0, -0.86, SHAFT_Z), rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    w_pinion = build_spur_or_bevel_gear_object(
        "WindmillPinW", n_teeth=12, pitch_radius=0.16, thickness=0.08, bevel_cone_ratio=0.34, n_spokes=4,
        primary_brass=False, parent=a_root, collection=col_anim,
        location=(-0.21, 0.0, SHAFT_Z), rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )
    s_pinion = build_spur_or_bevel_gear_object(
        "WindmillPinS", n_teeth=12, pitch_radius=0.16, thickness=0.08, bevel_cone_ratio=0.34, n_spokes=4,
        primary_brass=False, parent=a_root, collection=col_anim,
        location=(0.0, -0.21, SHAFT_Z), rotation_euler=(math.pi * 0.5, 0.0, 0.0),
    )

    q_rotor = Matrix.Rotation(rotor_pitch, 4, "X").to_quaternion()
    q_ns = Matrix.Rotation(math.pi * 0.5, 4, "X").to_quaternion()
    q_we_p = Matrix.Rotation(math.pi * 0.5, 4, "Y").to_quaternion()

    def set_phase(u: float) -> None:
        b_ang = u * (math.pi / 3.0)   # 6-blade rotor: 60 deg
        s_ang = u * (math.pi * 0.5)   # 4-flute shafts & 12T 4-spoke bevels: 90 deg
        dz_pos = Matrix.Rotation(s_ang, 4, "Z").to_quaternion()
        dz_pos_mesh = Matrix.Rotation(s_ang + math.pi / 12.0, 4, "Z").to_quaternion()
        dz_neg = Matrix.Rotation(-s_ang, 4, "Z").to_quaternion()
        dz_neg_mesh = Matrix.Rotation(-s_ang + math.pi / 12.0, 4, "Z").to_quaternion()

        rotor_obj.rotation_euler = (q_rotor @ Matrix.Rotation(b_ang, 4, "Z").to_quaternion()).to_euler()
        nacelle_shaft.rotation_euler = (q_ns @ dz_pos).to_euler()
        top_bevel.rotation_euler = (0.0, 0.0, s_ang)
        v_shaft.rotation_euler = (0.0, 0.0, s_ang)
        bot_bevel.rotation_euler = (math.pi, 0.0, -s_ang)

        # W-E shaft and its keyed West bevel pinion spin together at `+s_ang`;
        # South shaft and its keyed South bevel pinion spin together at `-s_ang` (true bevel mesh!)
        we_shaft.rotation_euler = (q_we_p @ dz_pos).to_euler()
        w_pinion.rotation_euler = (q_we_p @ dz_pos_mesh).to_euler()
        s_shaft.rotation_euler = (q_ns @ dz_neg).to_euler()
        s_pinion.rotation_euler = (q_ns @ dz_neg_mesh).to_euler()

    set_phase(0.0)
    return set_phase


# ============================================================================
# 5. `er-mechanical-drill` (3x3, 4 dirs, 24 frames: split W/E kelly-bevel drive + open crown!)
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

    # 4 corner riveted verdigris footings + derrick legs angled cleanly to a slim REAR crown bridge
    # so the front/center reciprocating crosshead carriage & crown gear are 100% unobstructed at 45°!
    leg_bases = [(-1.06, -1.04), (1.06, -1.04), (-1.06, 1.04), (1.06, 1.04)]
    leg_tops = [(-0.56, 0.14), (0.56, 0.14), (-0.56, 0.42), (0.56, 0.42)]
    for (bx, by), (tx, ty) in zip(leg_bases, leg_tops):
        add_box(bm, (bx, by, 0.12), (0.54, 0.54, 0.24), mat_idx=2)
        add_cylinder(bm, (bx, by, 0.20), (tx, ty, 1.56), 0.095, 0.074, segments=8, mat_idx=0)

    # Ground bore guide ring (`r = 0.44`) + rotary-table cradle collar
    add_cylinder(bm, (0.0, 0.0, 0.02), (0.0, 0.0, 0.16), 0.52, 0.48, segments=24, mat_idx=0)
    add_cylinder(bm, (0.0, 0.0, 0.16), (0.0, 0.0, 0.20), 0.42, segments=20, mat_idx=1)

    # Twin vertical polished steel guide columns (`x = ±0.52, y = 0.0`) + slim open-front rear crown arch (`y = 0.28`)!
    for sx in (-0.52, 0.52):
        add_cylinder(bm, (sx, 0.0, 0.12), (sx, 0.0, 1.58), 0.056, segments=14, mat_idx=3)
        add_box(bm, (sx, 0.14, 1.58), (0.18, 0.44, 0.16), mat_idx=2)
    # Rear cross-arch beam at `y = +0.30, z = 1.60` (behind `y = 0.0` spindle -> ZERO occlusion of carriage/crown gear!)
    add_box(bm, (0.0, 0.30, 1.60), (1.24, 0.22, 0.18), mat_idx=2)
    add_cylinder(bm, (0.0, 0.0, 1.58), (0.0, 0.30, 1.58), 0.085, segments=12, mat_idx=0)  # Top spindle gooseneck bearing
    add_cylinder(bm, (0.0, 0.0, 1.52), (0.0, 0.0, 1.66), 0.15, segments=16, mat_idx=1)

    # Northern ore discharge chute (`+Y` edge)
    add_box(bm, (0.0, 1.02, 0.24), (0.76, 0.88, 0.22), mat_idx=2, rot_euler=(-0.18, 0.0, 0.0))
    add_box(bm, (-0.34, 1.02, 0.36), (0.08, 0.86, 0.18), mat_idx=0, rot_euler=(-0.18, 0.0, 0.0))
    add_box(bm, (0.34, 1.02, 0.36), (0.08, 0.86, 0.18), mat_idx=0, rot_euler=(-0.18, 0.0, 0.0))

    # Canonical W & E shaft flanges (`±1.5, 0`) + outer & inner bearing pedestals supporting the split W/E bevel shafts!
    add_boundary_flange_port(bm, 3, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.25)
    add_boundary_flange_port(bm, 1, tile_half_span=1.5, lateral_offset=0.0, neck_depth=0.25)
    add_pillow_block_bearing(bm, (-0.98, 0.0), shaft_along_y=False)
    add_pillow_block_bearing(bm, (0.98, 0.0), shaft_along_y=False)
    add_pillow_block_bearing(bm, (-0.54, 0.0), shaft_along_y=False)
    add_pillow_block_bearing(bm, (0.54, 0.0), shaft_along_y=False)

    make_obj("DrillDerrickStatic", bm, mats, parent=s_root, collection=col_static)

    # Animated 2-start Helical Steel Auger Bit (`z = 0.02 .. 1.58`) — top journal stays embedded inside static top bearing (`1.52..1.66`)!
    abm = bmesh.new()
    amats = [mat_turned_steel(), mat_keyway_dark(), mat_aged_brass()]
    add_cylinder(abm, (0, 0, 0.02), (0, 0, 1.58), 0.115, segments=18, mat_idx=1)
    helix_steps = 44
    z_lo, z_hi = 0.05, 1.06
    turns = 2.5
    for start_idx in (0, 1):
        base_phi = start_idx * math.pi
        for i in range(helix_steps):
            t = i / helix_steps
            z = z_lo + (z_hi - z_lo) * t
            ang = base_phi + turns * 2.0 * math.pi * t
            r_blade = 0.29 * (0.65 + 0.35 * min(1.0, t * 4.0))
            rmid = 0.5 * (0.11 + r_blade)
            add_box(
                abm,
                (rmid * math.cos(ang), rmid * math.sin(ang), z),
                (r_blade - 0.08, 0.105, 0.042),
                mat_idx=0,
                rot_euler=(0.35, 0.0, ang),
            )
    auger_obj = make_obj("DrillHelicalAuger", abm, amats, parent=a_root, collection=col_anim)

    # Split W & E drive half-shafts + W & E steel bevel pinions meshing into a stationary-Z brass Kelly Rotary Ring Gear!
    w_shaft = build_keyed_shaft_object(
        "DrillShaftW", length=1.02, parent=a_root, collection=col_anim, n_flutes=4,
        location=(-0.96, 0.0, SHAFT_Z), rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )
    e_shaft = build_keyed_shaft_object(
        "DrillShaftE", length=1.02, parent=a_root, collection=col_anim, n_flutes=4,
        location=(0.96, 0.0, SHAFT_Z), rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )
    w_bevel = build_spur_or_bevel_gear_object(
        "DrillPinionW", n_teeth=12, pitch_radius=0.16, thickness=0.08, bevel_cone_ratio=0.32, n_spokes=4,
        primary_brass=False, parent=a_root, collection=col_anim,
        location=(-0.41, 0.0, SHAFT_Z), rotation_euler=(0.0, math.pi * 0.5, 0.0),
    )
    e_bevel = build_spur_or_bevel_gear_object(
        "DrillPinionE", n_teeth=12, pitch_radius=0.16, thickness=0.08, bevel_cone_ratio=0.32, n_spokes=4,
        primary_brass=False, parent=a_root, collection=col_anim,
        location=(0.41, 0.0, SHAFT_Z), rotation_euler=(0.0, -math.pi * 0.5, 0.0),
    )
    # Central brass rotary-table bevel ring gear (`z = 0.37`) driving the auger kelly!
    kelly_ring = build_spur_or_bevel_gear_object(
        "DrillKellyRingGear",
        n_teeth=16,
        pitch_radius=0.38,
        thickness=0.095,
        bevel_cone_ratio=0.28,
        n_spokes=4,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.0, SHAFT_Z + 0.14),
        rotation_euler=(math.pi, 0.0, 0.0),
    )

    # Unobstructed reciprocating vertical drill crosshead carriage & upper rotating brass drive wheel!
    cbm = bmesh.new()
    add_box(cbm, (0.0, 0.0, 0.0), (1.16, 0.34, 0.18), mat_idx=0)
    for sx in (-0.52, 0.52):
        add_cylinder(cbm, (sx, 0.0, -0.16), (sx, 0.0, 0.16), 0.105, segments=14, mat_idx=1)
    add_cylinder(cbm, (0.0, 0.0, -0.12), (0.0, 0.0, 0.14), 0.19, segments=16, mat_idx=1)  # Brass thrust collar
    carriage_obj = make_obj(
        "DrillFeedCarriage",
        cbm,
        [mat_verdigris_plate(), mat_aged_brass()],
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.0, 1.22),
    )

    crown_gear = build_spur_or_bevel_gear_object(
        "DrillCrownGear",
        n_teeth=14,
        pitch_radius=0.36,
        thickness=0.10,
        n_spokes=2,
        primary_brass=True,
        parent=a_root,
        collection=col_anim,
        location=(0.0, 0.0, 1.04),
    )

    # Animated rock/ore chip chunks bouncing at bore collar
    chips: list[tuple[bpy.types.Object, int]] = []
    for k in range(6):
        kbm = bmesh.new()
        add_box(kbm, (0, 0, 0), (0.11, 0.09, 0.08), mat_idx=0, rot_euler=(0.4 * k, 0.3 * k, 0.7 * k))
        kobj = make_obj(f"DrillOreChip_{k}", kbm, [mat_masonry_stone()], parent=a_root, collection=col_anim)
        chips.append((kobj, k))

    q_we_p = Matrix.Rotation(math.pi * 0.5, 4, "Y").to_quaternion()
    q_we_n = Matrix.Rotation(-math.pi * 0.5, 4, "Y").to_quaternion()

    def set_phase(u: float) -> None:
        # 2-start auger & 14T 2-spoke upper crown wheel rotate 180 deg (-pi) per 24 frames (screwing downward!)
        # 4-flute W/E shafts, 12T 4-spoke pinions & 16T 4-spoke kelly ring rotate 90 deg (pi/2) per 24 frames!
        auger_ang = -u * math.pi
        shaft_ang = u * (math.pi * 0.5)
        feed_z = 0.18 * math.sin(2.0 * math.pi * u)

        auger_obj.rotation_euler = (0.0, 0.0, auger_ang)
        auger_obj.location = (0.0, 0.0, feed_z * 0.25)
        carriage_obj.location = (0.0, 0.0, 1.16 + feed_z)
        crown_gear.location = (0.0, 0.0, 0.98 + feed_z)
        crown_gear.rotation_euler = (0.0, 0.0, auger_ang)

        # W pinion (+X local Z -> +shaft_ang -> top moves -Y) & E pinion (-X local Z -> +shaft_ang -> top moves +Y)
        # mesh co-directionally with kelly_ring (`(pi, 0, +shaft_ang)` -> world +Z `+shaft_ang` -> West -Y, East +Y)!
        dz_pos = Matrix.Rotation(shaft_ang, 4, "Z").to_quaternion()
        dz_neg = Matrix.Rotation(-shaft_ang, 4, "Z").to_quaternion()
        dz_pe = Matrix.Rotation(shaft_ang + math.pi / 12.0, 4, "Z").to_quaternion()
        w_shaft.rotation_euler = (q_we_p @ dz_pos).to_euler()
        w_bevel.rotation_euler = (q_we_p @ dz_pos).to_euler()
        e_shaft.rotation_euler = (q_we_p @ dz_neg).to_euler()
        e_bevel.rotation_euler = (q_we_n @ dz_pe).to_euler()
        kelly_ring.rotation_euler = (math.pi, 0.0, shaft_ang)

        for kobj, idx in chips:
            ang = 2.0 * math.pi * (idx / 6.0) + 0.35 * math.sin(2.0 * math.pi * u + idx)
            hop = max(0.0, math.sin(2.0 * math.pi * (u + idx / 6.0)))
            rad = 0.40 + 0.14 * hop
            kobj.location = (rad * math.cos(ang), rad * math.sin(ang), 0.18 + 0.14 * hop)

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

    # Heavy vertical forging ram + die head centered at wrist pin (`local z = 0`, top `+0.06` -> TDC `0.98 < 1.00` CrankDisc bottom!)
    rbm = bmesh.new()
    add_box(rbm, (0.0, 0.0, -0.01), (0.20, 0.20, 0.14), mat_idx=0)
    add_cylinder(rbm, (0.0, -0.15, 0.0), (0.0, 0.08, 0.0), 0.055, segments=12, mat_idx=1)  # Wrist pin journal
    add_box(rbm, (0.0, 0.0, -0.10), (0.42, 0.34, 0.12), mat_idx=1)  # Forging die head (BDC bottom = `0.64 - 0.16 = 0.48` on billet!)
    ram_obj = make_obj(
        "AssemblerPressRam",
        rbm,
        [mat_turned_steel(), mat_aged_brass()],
        parent=a_root,
        collection=col_anim,
        location=(0.0, -0.10, 0.78),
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
        bull_ang = u * (math.pi * 0.5)       # 16T 4-spoke bull & center gears: 90 deg; 8T 2-spoke pinion: 180 deg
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

        ram_obj.location = (0.0, -0.10, wrist_z)
        mid_x = 0.5 * px
        mid_z = 0.5 * (pz + wrist_z)
        rod_tilt = math.atan2(px, pz - wrist_z)
        conrod_obj.location = (mid_x, -0.22, mid_z)
        conrod_obj.rotation_euler = (0.0, rod_tilt, 0.0)

        # Horizontal feeder pushes billet right when ram is raised (`sin(theta) > 0`)!
        feeder_obj.location = (-0.60 + 0.16 * math.sin(theta), -0.46, 0.34)

    set_phase(0.0)
    return set_phase
