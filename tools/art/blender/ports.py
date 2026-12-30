"""
Pure-bmesh 3D CAD Mechanical Primitives & Canonical Tile-Boundary Port Assemblies (Blender 5.2+).

Canonical Mechanical Shaft Socket Standard:
- Every shaft centerline sits at exact height `SHAFT_Z = 0.24` m above ground (`Z = 0`).
- Shaft radius: `SHAFT_R = 0.095` m (with high-contrast recessed dark keyways + bronze collar rings).
- Boundary bolted coupling flange sits flush at `±0.5 * tile_span` (`FLANGE_R = 0.185` m, 6 bolts),
  guaranteeing 0.00 px seam alignment between adjacent shafts, gearboxes, and machines!
"""

from __future__ import annotations

import math
import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

from materials import (
    mat_aged_brass,
    mat_cast_iron,
    mat_keyway_dark,
    mat_turned_steel,
)

SHAFT_Z = 0.24
SHAFT_R = 0.095
FLANGE_R = 0.185


def make_obj(
    name: str,
    bm: bmesh.types.BMesh,
    materials: list[bpy.types.Material],
    parent: bpy.types.Object,
    collection: bpy.types.Collection,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rotation_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    smooth_angle_deg: float | None = None,
) -> bpy.types.Object:
    bm.normal_update()
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    if smooth_angle_deg is not None:
        for poly in mesh.polygons:
            poly.use_smooth = True
    for mat in materials:
        mesh.materials.append(mat)

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    obj.rotation_euler = rotation_euler
    obj.parent = parent
    collection.objects.link(obj)
    return obj


def add_box(
    bm: bmesh.types.BMesh,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    mat_idx: int = 0,
    rot_euler: tuple[float, float, float] | None = None,
) -> None:
    sx, sy, sz = size
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        mat = mat @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    mat = mat @ Matrix.Diagonal(Vector((sx, sy, sz, 1.0)))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts_set = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts_set for v in f.verts):
            f.material_index = mat_idx


def add_cylinder(
    bm: bmesh.types.BMesh,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    r0: float,
    r1: float | None = None,
    segments: int = 24,
    mat_idx: int = 0,
    cap_ends: bool = True,
) -> None:
    if r1 is None:
        r1 = r0
    v0 = Vector(p0)
    v1 = Vector(p1)
    axis = v1 - v0
    depth = axis.length
    if depth < 1e-6:
        return
    mid = (v0 + v1) * 0.5
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(axis.normalized())
    mat = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=r0,
        radius2=r1,
        depth=depth,
        matrix=mat,
    )
    verts_set = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts_set for v in f.verts):
            f.material_index = mat_idx


def build_keyed_shaft_object(
    name: str,
    length: float,
    parent: bpy.types.Object,
    collection: bpy.types.Collection,
    radius: float = SHAFT_R,
    n_flutes: int = 4,
    add_collars: bool = True,
    location: tuple[float, float, float] = (0.0, 0.0, SHAFT_Z),
    rotation_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> bpy.types.Object:
    """
    Build a cylindrical steel shaft aligned along local +Z (from `-length/2` to `+length/2`)
    with `n_flutes` bold dark machined longitudinal keyway grooves and bolted brass lug collars
    so every 1/16th revolution step is unmistakably readable at 64 px/tile!
    """
    bm = bmesh.new()
    # Core turned steel cylinder (mat 0)
    segs = max(16, n_flutes * 6)
    rings = []
    z_vals = [-length * 0.5, length * 0.5]
    for z in z_vals:
        ring = []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            # Carve recessed keyway channels every `segs // n_flutes` steps
            in_groove = (i % (segs // n_flutes)) in (0, 1)
            r = radius * (0.76 if in_groove else 1.0)
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)

    for i in range(segs):
        ni = (i + 1) % segs
        f = bm.faces.new((rings[0][i], rings[0][ni], rings[1][ni], rings[1][i]))
        in_groove = (i % (segs // n_flutes)) == 0
        f.material_index = 1 if in_groove else 0

    # End caps
    f0 = bm.faces.new(list(reversed(rings[0])))
    f0.material_index = 0
    f1 = bm.faces.new(rings[1])
    f1.material_index = 0

    # Rotating brass clamp collar with 4 symmetric radial bolt lugs (exact 90-deg 4-fold loop symmetry!)
    if add_collars and length >= 0.28:
        collar_zs = [0.0] if length < 0.65 else [-length * 0.26, length * 0.26]
        for cz in collar_zs:
            add_cylinder(bm, (0, 0, cz - 0.035), (0, 0, cz + 0.035), radius * 1.18, segments=16, mat_idx=2)
            for k in range(4):
                lug_ang = k * (math.pi * 0.5)
                lx = math.cos(lug_ang) * radius * 1.18
                ly = math.sin(lug_ang) * radius * 1.18
                add_box(bm, (lx, ly, cz), (0.048, 0.048, 0.062), mat_idx=1, rot_euler=(0, 0, lug_ang))

    return make_obj(
        name,
        bm,
        [mat_turned_steel(), mat_keyway_dark(), mat_aged_brass()],
        parent=parent,
        collection=collection,
        location=location,
        rotation_euler=rotation_euler,
    )


def build_spur_or_bevel_gear_object(
    name: str,
    n_teeth: int,
    pitch_radius: float,
    thickness: float,
    parent: bpy.types.Object,
    collection: bpy.types.Collection,
    bevel_cone_ratio: float = 0.0,
    n_spokes: int = 4,
    primary_brass: bool = True,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rotation_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> bpy.types.Object:
    """
    Build a real 3D toothed spur gear (`bevel_cone_ratio=0`) or 45-degree bevel gear (`bevel_cone_ratio > 0`)
    aligned with gear axis along local +Z!
    Includes recessed web, spokes, central hub, and keyway lug so both spoke rotation and tooth meshing read clearly.
    """
    bm = bmesh.new()
    tooth_h = max(0.038, pitch_radius * 0.22)
    r_root = max(0.06, pitch_radius - tooth_h * 0.55)
    r_tip = pitch_radius + tooth_h * 0.52
    r_rim_inner = max(0.05, r_root * 0.72)
    r_hub = max(0.055, r_rim_inner * 0.58)

    # Outer toothed ring (4 angular samples per tooth: root -> flank_up -> tip -> flank_dn)
    pts_per_tooth = 4
    total_pts = n_teeth * pts_per_tooth
    z_back = -thickness * 0.5
    z_front = thickness * 0.5
    taper = 1.0 - bevel_cone_ratio  # < 1.0 tapers front face for bevel gears

    ring_back = []
    ring_front = []
    for t in range(n_teeth):
        base_a = 2.0 * math.pi * t / n_teeth
        da = 2.0 * math.pi / n_teeth
        profile = [
            (base_a + 0.00 * da, r_root),
            (base_a + 0.18 * da, r_tip),
            (base_a + 0.50 * da, r_tip),
            (base_a + 0.68 * da, r_root),
        ]
        for ang, rad in profile:
            ring_back.append(bm.verts.new((rad * math.cos(ang), rad * math.sin(ang), z_back)))
            rf = rad * taper if rad > r_rim_inner else rad
            ring_front.append(bm.verts.new((rf * math.cos(ang), rf * math.sin(ang), z_front)))

    inner_back = []
    inner_front = []
    for i in range(total_pts):
        ang = 2.0 * math.pi * i / total_pts
        inner_back.append(bm.verts.new((r_rim_inner * math.cos(ang), r_rim_inner * math.sin(ang), z_back)))
        inner_front.append(bm.verts.new((r_rim_inner * math.cos(ang), r_rim_inner * math.sin(ang), z_front)))

    for i in range(total_pts):
        ni = (i + 1) % total_pts
        is_valley = (i % 4) in (3, 0)
        # Outer tooth face
        fo = bm.faces.new((ring_back[i], ring_back[ni], ring_front[ni], ring_front[i]))
        fo.material_index = 2 if (i % 4 == 3) else 0
        # Inner rim wall
        fi = bm.faces.new((inner_front[i], inner_front[ni], inner_back[ni], inner_back[i]))
        fi.material_index = 1
        # Front & back rim faces
        ff = bm.faces.new((inner_front[i], ring_front[i], ring_front[ni], inner_front[ni]))
        ff.material_index = 0
        fb = bm.faces.new((ring_back[i], inner_back[i], inner_back[ni], ring_back[ni]))
        fb.material_index = 0

    # Recessed dark web + bold contrasting spokes + central hub
    add_cylinder(bm, (0, 0, z_back * 0.45), (0, 0, z_front * 0.45), r_rim_inner * 1.02, segments=20, mat_idx=2)
    for s in range(n_spokes):
        sang = 2.0 * math.pi * s / n_spokes
        mid_r = 0.5 * (r_hub + r_rim_inner)
        spoke_len = max(0.04, r_rim_inner - r_hub + 0.03)
        add_box(
            bm,
            (mid_r * math.cos(sang), mid_r * math.sin(sang), 0.0),
            (spoke_len, max(0.036, pitch_radius * 0.20), thickness * 0.86),
            mat_idx=0,
            rot_euler=(0.0, 0.0, sang),
        )
    add_cylinder(bm, (0, 0, z_back * 1.25), (0, 0, z_front * 1.25), r_hub, segments=16, mat_idx=1)

    mats = (
        [mat_aged_brass(), mat_turned_steel(), mat_keyway_dark()]
        if primary_brass
        else [mat_turned_steel(), mat_aged_brass(), mat_keyway_dark()]
    )
    return make_obj(
        name,
        bm,
        mats,
        parent=parent,
        collection=collection,
        location=location,
        rotation_euler=rotation_euler,
    )


def add_pillow_block_bearing(
    bm: bmesh.types.BMesh,
    center_xy: tuple[float, float],
    shaft_along_y: bool,
    z_axis: float = SHAFT_Z,
    mat_iron: int = 0,
    mat_brass: int = 1,
    mat_dark: int = 2,
) -> None:
    """
    Add a heavy cast-iron split pillow-block journal bearing with baseplate, anchor bolts,
    bronze journal bushing, and top brass grease cup into `bm`.
    """
    cx, cy = center_xy
    rot = (0.0, 0.0, 0.0) if shaft_along_y else (0.0, 0.0, math.pi * 0.5)

    # Base plinth & bolt ears (wide across shaft, narrow along shaft)
    add_box(bm, (cx, cy, 0.035), (0.44, 0.20, 0.07), mat_idx=mat_iron, rot_euler=rot)
    add_box(bm, (cx, cy, z_axis * 0.52), (0.30, 0.17, z_axis * 0.90), mat_idx=mat_iron, rot_euler=rot)

    # Cylindrical outer cast-iron bearing saddle + split bronze bushing
    dx, dy = (0.0, 0.095) if shaft_along_y else (0.095, 0.0)
    add_cylinder(
        bm,
        (cx - dx, cy - dy, z_axis),
        (cx + dx, cy + dy, z_axis),
        SHAFT_R * 1.62,
        segments=20,
        mat_idx=mat_iron,
    )
    dx2, dy2 = (0.0, 0.112) if shaft_along_y else (0.112, 0.0)
    add_cylinder(
        bm,
        (cx - dx2, cy - dy2, z_axis),
        (cx + dx2, cy + dy2, z_axis),
        SHAFT_R * 1.24,
        segments=18,
        mat_idx=mat_brass,
    )

    # 2 anchor bolts + top brass oil lubricator cup
    for sign in (-1.0, 1.0):
        bx = cx + (sign * 0.165 if shaft_along_y else 0.0)
        by = cy + (0.0 if shaft_along_y else sign * 0.165)
        add_cylinder(bm, (bx, by, 0.07), (bx, by, 0.115), 0.026, segments=6, mat_idx=mat_brass)

    cup_top = z_axis + SHAFT_R * 1.62 + 0.055
    add_cylinder(bm, (cx, cy, z_axis + SHAFT_R * 1.4), (cx, cy, cup_top), 0.032, segments=10, mat_idx=mat_brass)


def add_boundary_flange_port(
    bm: bmesh.types.BMesh,
    edge_dir: int,
    tile_half_span: float = 0.5,
    lateral_offset: float = 0.0,
    z_axis: float = SHAFT_Z,
    neck_depth: float = 0.18,
    mat_iron: int = 0,
    mat_brass: int = 1,
    mat_steel: int = 3,
) -> None:
    """
    Add a canonical 6-bolt cast-iron mechanical shaft port collar flush with the exact
    Factorio tile boundary (`edge_dir`: 0=North(+Y), 1=East(+X), 2=South(-Y), 3=West(-X)
    in unstretched `TurnRoot` local coordinates!).
    """
    # In TurnRoot local coords: +X = East, +Y = North, -Y = South, -X = West
    if edge_dir == 0:  # North (+Y)
        p_edge = Vector((lateral_offset, tile_half_span, z_axis))
        inward = Vector((0.0, -1.0, 0.0))
        u_perp, v_perp = Vector((1.0, 0.0, 0.0)), Vector((0.0, 0.0, 1.0))
    elif edge_dir == 1:  # East (+X)
        p_edge = Vector((tile_half_span, -lateral_offset, z_axis))
        inward = Vector((-1.0, 0.0, 0.0))
        u_perp, v_perp = Vector((0.0, 1.0, 0.0)), Vector((0.0, 0.0, 1.0))
    elif edge_dir == 2:  # South (-Y)
        p_edge = Vector((-lateral_offset, -tile_half_span, z_axis))
        inward = Vector((0.0, 1.0, 0.0))
        u_perp, v_perp = Vector((1.0, 0.0, 0.0)), Vector((0.0, 0.0, 1.0))
    else:  # West (-X)
        p_edge = Vector((-tile_half_span, lateral_offset, z_axis))
        inward = Vector((1.0, 0.0, 0.0))
        u_perp, v_perp = Vector((0.0, 1.0, 0.0)), Vector((0.0, 0.0, 1.0))

    # Outer flange ring flush right at `p_edge` (thickness 0.055 inward)
    p_flange_in = p_edge + inward * 0.055
    add_cylinder(bm, tuple(p_edge), tuple(p_flange_in), FLANGE_R, segments=20, mat_idx=mat_iron)
    # Bronze journal ring + bright steel shaft journal face flush at boundary
    add_cylinder(bm, tuple(p_edge + inward * 0.002), tuple(p_flange_in + inward * 0.03), SHAFT_R * 1.24, segments=18, mat_idx=mat_brass)
    add_cylinder(bm, tuple(p_edge), tuple(p_edge + inward * neck_depth), SHAFT_R, segments=18, mat_idx=mat_steel)

    # Support gusset pedestal under port collar down to Z = 0
    mid_support = p_edge + inward * 0.08
    add_box(bm, (mid_support.x, mid_support.y, z_axis * 0.45), (0.14, 0.14, z_axis * 0.90), mat_idx=mat_iron)

    # 6 hex bolts around flange perimeter
    bolt_r = FLANGE_R * 0.78
    for b in range(6):
        ang = 2.0 * math.pi * b / 6.0
        bpos = p_edge + inward * 0.01 + u_perp * (bolt_r * math.cos(ang)) + v_perp * (bolt_r * math.sin(ang))
        add_cylinder(bm, tuple(bpos), tuple(bpos + inward * 0.055), 0.019, segments=6, mat_idx=mat_brass)
