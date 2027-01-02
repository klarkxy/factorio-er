"""Render the original inventory miniatures and crafting group dioramas.

From the repository root, using an empty raw directory outside the checkout:
  blender -b --factory-startup --python-exit-code 1 -P tools/art/industry_render.py -- --out RAW
  python -B tools/art/industry_pack.py --raw RAW --preview PREVIEWS --install

Use --targets er-windmill,er-mechanical-drill for iteration. Use only in a new
background Blender process since the workshop rig resets the scene.
"""
import argparse
from math import sin, cos
from pathlib import Path
import sys

import bpy
from mathutils import Vector, Quaternion

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE / "blender")]

from camera_rig import configure_render_pass, render_to_path
from industry_kit import ICONS, workshop
import industry_drive  # registers original models
import industry_fixtures
import industry_logistics
import industry_works
import industry_field
import industry_controls
import industry_physics
import industry_tabs
import industry_plant
import industry_megacores


def frame(scene, az, el, roll):
    """Center the projection of the actual visible geometry, including pipes."""
    camera = scene.camera
    normal = Vector((sin(az)*cos(el), -cos(az)*cos(el), sin(el)))
    view = normal.to_track_quat("Z", "Y") @ Quaternion((0, 0, 1), roll)
    camera.rotation_mode = "QUATERNION"
    camera.rotation_quaternion = view
    bpy.context.view_layer.update()
    points = []
    inv = view.inverted().to_matrix().to_4x4()
    deps = bpy.context.evaluated_depsgraph_get()
    for obj in deps.objects:
        if obj.type not in {"MESH", "CURVE"} or obj.hide_render or obj.is_shadow_catcher:
            continue
        mesh = obj.to_mesh()
        transform = inv @ obj.matrix_world
        points.extend(transform @ v.co for v in mesh.vertices)
        obj.to_mesh_clear()
    lo = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    hi = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    camera.location = view @ ((lo+hi)*.5) + normal*18
    camera.data.ortho_scale = max((hi-lo).xy)*1.09


def render(name, out, samples):
    build, az, el, roll = ICONS[name]
    # Reuse the workshop shaders, light rig and Cycles device selection. The
    # miniature is free of the tile-space Y stretch and shows more of its face.
    static, _ = workshop.scene(4, samples)
    scene = bpy.context.scene
    scene.render.resolution_x = scene.render.resolution_y = 384 if name.startswith("tab-") else 256
    scene.view_settings.exposure = .33
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.32
    configure_render_pass("beauty")
    build(workshop.rigid(static))
    frame(scene, az, el, roll)
    print(f"[industry] {name} ({scene.cycles.device}, {samples} samples)", flush=True)
    render_to_path(out / (name + ".png"))


def main():
    if not bpy.app.background:
        raise RuntimeError("Run with --background --factory-startup")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--samples", type=int, help="Override the original 48 samples (84 for solar-panel)")
    parser.add_argument("--targets", help="Comma-separated exact names")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    selected = args.targets.split(",") if args.targets else list(ICONS)
    unknown = set(selected) - ICONS.keys()
    if unknown:
        parser.error(f"Unknown targets {sorted(unknown)}")
    for name in selected:
        samples = 84 if name == "solar-panel" else 48
        render(name, args.out.resolve(), samples if args.samples is None else args.samples)
    print(f"[industry] rendered {len(selected)} icons")


if __name__ == "__main__":
    main()
