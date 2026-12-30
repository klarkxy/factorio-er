"""
Factorio 2.1 Exact 45-Degree Orthographic Camera, Lighting & Multi-Pass Rig (Blender 5.2+).

Mathematical Projection Contract:
- Camera pitch: 45 degrees from horizontal (`rotation_euler = (pi/4, 0, 0)`).
- Factorio tile coordinates `(xf, yf, z)`:
    * `+xf` = East  (+1.0 tile -> +64 px right on screen at HR scale 0.5)
    * `+yf` = South (+1.0 tile -> +64 px down  on screen at HR scale 0.5)
    * `+z`  = Height above ground in meters (+1.0 m -> -45.255 px up on screen)
- Mapping to Blender world space `(xb, yb, zb)`:
    `xb = xf`
    `yb = -sqrt(2) * yf`
    `zb = z`
  Under `rotation_euler = (45°, 0, 0)`, any ground point `(xf, yf, 0)` projects to
  camera coordinates `(u, v_up) = (xf, -yf)`, i.e. exact `(64*xf, 64*yf)` screen pixels!
  Any elevated connector at `(±0.5, 0, h)` or `(0, ±0.5, h)` joins its neighbor across
  E/W and N/S tile boundaries with 0.000 px seam error.
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Iterable

import bpy

PX_PER_TILE = 64
SUPERSAMPLE = 2  # Render at 128 px/tile, premultiplied-Lanczos downsample to 64 px/tile
RENDER_PX_PER_TILE = PX_PER_TILE * SUPERSAMPLE
SQRT2 = math.sqrt(2.0)
FIXED_SEED = 427520


def f_pos(xf: float, yf: float, z: float = 0.0) -> tuple[float, float, float]:
    """Convert Factorio tile coordinates (xf=East, yf=South, z=Up_m) to Blender 3D world coords."""
    return (float(xf), float(-SQRT2 * yf), float(z))


def clear_scene() -> bpy.types.Scene:
    """Reset Blender to a clean deterministic empty scene."""
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    return scene


def get_or_create_collection(name: str, parent: bpy.types.Collection | None = None) -> bpy.types.Collection:
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        target = parent or bpy.context.scene.collection
        target.children.link(col)
    return col


def _configure_cycles_gpu(scene: bpy.types.Scene, samples: int) -> None:
    scene.render.engine = "CYCLES"
    cycles = scene.cycles
    cycles.samples = samples
    cycles.use_adaptive_sampling = True
    cycles.adaptive_threshold = 0.025
    cycles.use_denoising = False  # Keep crisp micro-rivet/foundry grain without AI smudge
    cycles.seed = FIXED_SEED
    if hasattr(cycles, "use_animated_seed"):
        cycles.use_animated_seed = False
    cycles.max_bounces = 4
    cycles.diffuse_bounces = 2
    cycles.glossy_bounces = 3
    cycles.transmission_bounces = 2
    cycles.transparent_max_bounces = 6
    cycles.filter_width = 1.15

    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        avail_types = [d[0] for d in prefs.get_device_types(bpy.context)]
        chosen = "NONE"
        for candidate in ("OPTIX", "CUDA", "HIP", "ONEAPI"):
            if candidate in avail_types:
                prefs.compute_device_type = candidate
                prefs.get_devices()
                gpu_devs = [d for d in prefs.devices if d.type != "CPU"]
                if gpu_devs:
                    for d in prefs.devices:
                        d.use = (d.type != "CPU")
                    chosen = candidate
                    break
        cycles.device = "GPU" if chosen != "NONE" else "CPU"
    except Exception:
        cycles.device = "CPU"


def setup_factorio_scene(
    canvas_tiles_w: float,
    canvas_tiles_h: float,
    samples: int = 40,
) -> dict[str, bpy.types.Object | bpy.types.Collection]:
    """
    Initialize camera, Factorio NW sun + industrial sky/bounce lighting, ground shadow catcher,
    and canonical collections (`Static`, `Anim`, `Glow`, `Lighting`).
    """
    scene = clear_scene()
    _configure_cycles_gpu(scene, samples=samples)

    scene.render.resolution_x = int(round(canvas_tiles_w * RENDER_PX_PER_TILE))
    scene.render.resolution_y = int(round(canvas_tiles_h * RENDER_PX_PER_TILE))
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"

    # Punchy Factorio industrial tonal response (warm metal highlights, deep readable recesses)
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0.42
    scene.view_settings.gamma = 1.0

    # World ambient environment: subtle dark industrial sky so shadows stay deep & grounded
    world = bpy.data.worlds.get("FactorioWorld") or bpy.data.worlds.new("FactorioWorld")
    scene.world = world
    world.use_nodes = True
    wnodes = world.node_tree.nodes
    wlinks = world.node_tree.links
    wnodes.clear()
    bg = wnodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.045, 0.052, 0.062, 1.0)
    bg.inputs["Strength"].default_value = 0.75
    wout = wnodes.new("ShaderNodeOutputWorld")
    wlinks.new(bg.outputs["Background"], wout.inputs["Surface"])

    col_light = get_or_create_collection("Lighting")
    col_static = get_or_create_collection("Static")
    col_anim = get_or_create_collection("Anim")
    col_glow = get_or_create_collection("Glow")
    col_shadow = get_or_create_collection("ShadowCatcher")

    # 1. Exact 45-degree Orthographic Camera
    cam_data = bpy.data.cameras.new("FactorioOrthoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = float(canvas_tiles_w)
    cam_data.clip_start = 0.1
    cam_data.clip_end = 120.0
    cam_obj = bpy.data.objects.new("FactorioOrthoCam", cam_data)
    dist = 28.0
    cam_obj.location = (0.0, -dist, dist)
    cam_obj.rotation_euler = (math.radians(45.0), 0.0, 0.0)
    col_light.objects.link(cam_obj)
    scene.camera = cam_obj

    # 2. Canonical Upper-Left (North-West) Sun Lamp — casts shadow South-East (+X, -Y_blender)
    sun_data = bpy.data.lights.new("FactorioKeySun", type="SUN")
    sun_data.energy = 4.60
    sun_data.color = (1.0, 0.89, 0.75)
    sun_data.angle = math.radians(7.0)
    sun_obj = bpy.data.objects.new("FactorioKeySun", sun_data)
    sun_obj.rotation_euler = (math.radians(42.0), math.radians(-30.0), math.radians(-24.0))
    col_light.objects.link(sun_obj)

    # 3. Cool East/North-East Rim & Fill Sun (no shadow!) to separate dark iron silhouettes
    fill_data = bpy.data.lights.new("FactorioCoolFill", type="SUN")
    fill_data.energy = 0.85
    fill_data.color = (0.55, 0.70, 0.92)
    if hasattr(fill_data, "use_shadow"):
        fill_data.use_shadow = False
    fill_obj = bpy.data.objects.new("FactorioCoolFill", fill_data)
    fill_obj.rotation_euler = (math.radians(55.0), math.radians(38.0), math.radians(15.0))
    if hasattr(fill_obj, "visible_shadow"):
        fill_obj.visible_shadow = False
    col_light.objects.link(fill_obj)

    # 4. Warm Southern Ground Bounce Sun (no shadow!) so front armor skirts & gear teeth read clearly
    bounce_data = bpy.data.lights.new("FactorioWarmBounce", type="SUN")
    bounce_data.energy = 0.55
    bounce_data.color = (0.95, 0.68, 0.44)
    if hasattr(bounce_data, "use_shadow"):
        bounce_data.use_shadow = False
    bounce_obj = bpy.data.objects.new("FactorioWarmBounce", bounce_data)
    bounce_obj.rotation_euler = (math.radians(76.0), math.radians(6.0), math.radians(0.0))
    if hasattr(bounce_obj, "visible_shadow"):
        bounce_obj.visible_shadow = False
    col_light.objects.link(bounce_obj)

    # 5. Ground Shadow Catcher Plane at Z = 0
    plane_mesh = bpy.data.meshes.new("ShadowCatcherMesh")
    s = max(canvas_tiles_w, canvas_tiles_h) * 2.5
    plane_mesh.from_pydata([(-s, -s, 0.0), (s, -s, 0.0), (s, s, 0.0), (-s, s, 0.0)], [], [(0, 1, 2, 3)])
    plane_mesh.update()
    plane_obj = bpy.data.objects.new("ShadowCatcherPlane", plane_mesh)
    plane_obj.is_shadow_catcher = True
    col_shadow.objects.link(plane_obj)

    return {
        "camera": cam_obj,
        "Static": col_static,
        "Anim": col_anim,
        "Glow": col_glow,
        "ShadowCatcher": col_shadow,
        "Lighting": col_light,
    }


def _find_layer_collection(layer_col: bpy.types.LayerCollection, name: str) -> bpy.types.LayerCollection | None:
    if layer_col.name == name:
        return layer_col
    for child in layer_col.children:
        found = _find_layer_collection(child, name)
        if found is not None:
            return found
    return None


def configure_render_pass(
    pass_kind: str,
    include_static: bool = True,
    include_anim: bool = True,
    holdout_static: bool = False,
) -> None:
    """
    Configure ViewLayer collection flags for deterministic multi-layer rendering:
    - `pass_kind == "beauty"`:
        Renders direct RGBA beauty without ground shadow catcher.
        When `holdout_static=True` and `include_anim=True`, `Static` acts as an exact 3D
        depth holdout so front stationary frames occlude moving internal wheels/gears
        with 0.00 px frame-to-frame chassis drift!
    - `pass_kind == "shadow"`:
        Enables `ShadowCatcher` plane and sets active machine collections to `indirect_only = True`
        so ONLY the cast ground shadow is output!
    """
    vl = bpy.context.view_layer
    lc_static = _find_layer_collection(vl.layer_collection, "Static")
    lc_anim = _find_layer_collection(vl.layer_collection, "Anim")
    lc_glow = _find_layer_collection(vl.layer_collection, "Glow")
    lc_shadow = _find_layer_collection(vl.layer_collection, "ShadowCatcher")

    if pass_kind == "beauty":
        if lc_shadow:
            lc_shadow.exclude = True
        if lc_glow:
            lc_glow.exclude = False
            lc_glow.holdout = False
            lc_glow.indirect_only = False
        if lc_static:
            lc_static.exclude = not (include_static or holdout_static)
            lc_static.holdout = bool(holdout_static)
            lc_static.indirect_only = False
        if lc_anim:
            lc_anim.exclude = not include_anim
            lc_anim.holdout = False
            lc_anim.indirect_only = False

    elif pass_kind == "shadow":
        if lc_shadow:
            lc_shadow.exclude = False
            lc_shadow.holdout = False
            lc_shadow.indirect_only = False
        if lc_glow:
            lc_glow.exclude = True
        if lc_static:
            lc_static.exclude = not include_static
            lc_static.holdout = False
            lc_static.indirect_only = True
        if lc_anim:
            lc_anim.exclude = not include_anim
            lc_anim.holdout = False
            lc_anim.indirect_only = True
    else:
        raise ValueError(f"Unknown pass_kind: {pass_kind}")


def render_to_path(out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)


def rotate_objects_z(objects: Iterable[bpy.types.Object], angle_rad: float, pivot: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> None:
    """Rotate a list of objects around vertical Z axis in Factorio tile space (accounting for Y_STRETCH!)."""
    # Note: Because Factorio ground space is stretched by SQRT2 along Blender Y,
    # entities should be constructed in unstretched local coordinates under a root Empty
    # whose parent has scale `(1.0, SQRT2, 1.0)`! Rotating the child Empty by `90° * dir`
    # rotates cleanly in circular Factorio tile space and automatically stretches along screen Y!
    raise NotImplementedError("Use create_entity_root() so 90-degree cardinal turns preserve exact Y_STRETCH.")


def create_entity_root(name: str, collection: bpy.types.Collection, direction_turn: int = 0) -> bpy.types.Object:
    """
    Create a two-level root transform in `collection`:
      - Outer Empty `ScaleRoot`: scale = `(1.0, SQRT2, 1.0)` (projects Factorio ground squares to screen squares!)
      - Inner Empty `TurnRoot`: rotation_euler.z = `-direction_turn * pi/2` (`0=N, 1=E, 2=S, 3=W` clockwise!)
    Wait: Note that scaling Y by `SQRT2` stretches horizontal circles into `1 : SQRT2` in Blender Y,
    which under the 45° camera foreshortens by `cos(45°) = 1/SQRT2` back into an EXACT `1 : 1` screen circle
    for ground footprints, while vertical wheels/gears stay crisp!
    """
    scale_root = bpy.data.objects.new(f"{name}_ScaleRoot", None)
    scale_root.scale = (1.0, SQRT2, 1.0)
    collection.objects.link(scale_root)

    turn_root = bpy.data.objects.new(f"{name}_TurnRoot", None)
    # In Blender (+X East, -Y South): North is +Y, East is +X, South is -Y, West is -X.
    # Clockwise turn from North (0=N, 1=E, 2=S, 3=W) is `-turn * 90°` around +Z!
    turn_root.rotation_euler = (0.0, 0.0, -direction_turn * (math.pi * 0.5))
    turn_root.parent = scale_root
    collection.objects.link(turn_root)
    return turn_root
