"""Render original ground-route research subjects in Blender 5.2.

Example (from the repository root, use a new directory for --out):
    blender -b --factory-startup --python-exit-code 1 -P tools/art/research_render.py -- --out RAW
    python -B tools/art/research_check.py --pack RAW --sheets PREVIEWS

Optional --targets er-water-power,er-internal-combustion and --samples 8 for
study renders. As for the workshop atlas, Cycles device/driver can affect grain.
"""
import argparse
from math import radians
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
ART = Path(__file__).resolve().parent
sys.path[:0] = [str(ART), str(ART / "blender")]

from camera_rig import configure_render_pass, render_to_path
from works_kit import scene
from research_kit import SUBJECTS, finishes
import research_mechanics
import research_foundry
import research_process
import research_systems
import research_physics
import research_field
import research_ordnance
import research_upgrades
import research_yields
import research_equipment
import research_megacores


def fit_subject(camera, azimuth, elevation, roll):
    """Place the actual mesh bounds inside a square with a transparent gutter."""
    camera.rotation_euler = (Matrix.Rotation(radians(azimuth), 3, "Z")
                             @ Matrix.Rotation(radians(90-elevation), 3, "X")
                             @ Matrix.Rotation(radians(-roll), 3, "Z")).to_euler()
    rotation = camera.rotation_euler.to_matrix()
    camera_space = rotation.transposed().to_4x4()
    graph = bpy.context.evaluated_depsgraph_get()
    lo = Vector((100., 100., 100.))
    hi = -lo
    for obj in graph.objects:
        if obj.type not in {"MESH", "CURVE"} or obj.is_shadow_catcher:
            continue
        local = camera_space @ obj.matrix_world
        mesh = obj.to_mesh()
        for vert in mesh.vertices:
            v = local @ vert.co
            for i in range(3):
                lo[i], hi[i] = min(lo[i], v[i]), max(hi[i], v[i])
        obj.to_mesh_clear()
    span = max(hi.x-lo.x, hi.y-lo.y)
    if span < .1:
        raise ValueError("Empty subject")
    camera.data.ortho_scale = span * 1.08
    camera.location = rotation @ ((lo+hi)/2 + Vector((0,0,32)))


def render(key, cfg):
    build, azimuth, elevation, roll = SUBJECTS[key]
    root, _ = scene(4, cfg.samples)
    # Technology art has no ground plane, shadow tile or in-world Y stretch.
    root.scale = (1, 1, 1)
    world = bpy.context.scene
    world.render.resolution_x = world.render.resolution_y = cfg.resolution
    world.view_settings.exposure = -.065
    world.cycles.adaptive_threshold = .012
    world.cycles.sample_clamp_indirect = 6
    finishes()
    build(root)
    configure_render_pass("beauty")
    fit_subject(world.camera, azimuth, elevation, roll)
    print(f"Research {key} ({world.cycles.device})", flush=True)
    render_to_path(cfg.out / f"{key}.png")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--targets", default=",".join(SUBJECTS))
    parser.add_argument("--samples", default=64, type=int)
    parser.add_argument("--resolution", default=512, type=int)
    cfg = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    cfg.out.mkdir(exist_ok=True, parents=True)
    for name in cfg.targets.split(","):
        render(name, cfg)


if __name__ == "__main__":
    main()
