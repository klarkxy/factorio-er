"""Render original industrial machines in Blender. See README for the build command."""
import argparse
import importlib
from math import pi
from pathlib import Path
import bpy
from mathutils import Vector
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from camera_rig import configure_render_pass, render_to_path
from works_kit import assembly, scene, socket, Part, TEAL, SAFFRON, STEEL, INK
from works_models import MODELS


def install_ports(model, parent, turn):
    linked = assembly(parent, turn=(0,0,-turn*pi/2), name="ports")
    for side,x,kind in model.ports:
        span = (model.height or model.width) if side%2 == 0 else model.width
        if kind == "chute":
            chute = assembly(linked, location=(0,(span-3)/2,0))
            with Part(chute,.012) as p:
                p.block((0,1.178,.294),(.82,.634,.143),INK)
                for s in (-1,1):
                    p.block((s*.405,1.22,.367),(.091,.543,.194),SAFFRON)
                    p.block((s*.087,1.32,.392),(.212,.074,.042),STEEL,(0,0,-s*.643))
        else:
            socket(linked, side, x, span, kind)
    return linked


def shadow(path, **flags):
    # Area panels are for specular separation only. A single upper-left key
    # gives all bases and moving blades the same projected contact shadow.
    configure_render_pass("shadow", **flags)
    lights = [o for o in bpy.context.scene.objects if o.type == "LIGHT"]
    key = next(o for o in lights if o.name.startswith("FactorioKeySun"))
    rotation, angle = key.rotation_euler.copy(), key.data.angle
    try:
        for light in lights:
            light.hide_render = light != key
        key.rotation_euler = Vector((.34,-.19,-1)).to_track_quat("-Z","Y").to_euler()
        key.data.angle = .075
        render_to_path(path)
    finally:
        for light in lights:
            light.hide_render = False
        key.rotation_euler, key.data.angle = rotation, angle


def render(name, output, samples, preview, shadows_only):
    spec = MODELS[name]
    model = getattr(importlib.import_module("works_"+spec.module), spec.builder)
    out = output / name
    body, motion = scene(spec.span, samples)
    move = model(body, motion, spec.mask) if spec.mask is not None else model(body, motion)
    move(0)
    ports = install_ports(spec,body,0)
    if not shadows_only:
        configure_render_pass("beauty")
        render_to_path(out / "preview.png")
    if preview:
        return
    # A single invariant mechanism atlas is shared by all orientations. The
    # sockets live below the moving envelopes. Keep the shaft line at z=.24.
    for i, suffix in enumerate("nesw"[:spec.variants]):
        ports.rotation_euler.z = -i*pi/2
        if spec.height and spec.height != spec.width:
            body.rotation_euler.z = -i*pi/2
            ports.rotation_euler.z = 0
        if not shadows_only:
            configure_render_pass("beauty", include_anim=False)
            render_to_path(out / f"base-{suffix}.png")
        shadow(out / f"shadow-{suffix}.png", include_anim=not spec.moving_shadow)
    ports.rotation_euler.z = 0
    body.rotation_euler.z = 0
    for frame in range(spec.frames):
        move(frame/spec.frames)
        if not shadows_only:
            configure_render_pass("beauty", include_static=False, holdout_static=True)
            render_to_path(out / f"frame-{frame:02d}.png")
        if spec.moving_shadow:
            shadow(out / f"shade-{frame:02d}.png", include_static=False)


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--out", type=Path, required=True)
    args.add_argument("--targets", default=",".join(MODELS))
    args.add_argument("--samples", type=int, default=24)
    args.add_argument("--preview", action="store_true")
    args.add_argument("--shadows-only", action="store_true")
    cfg = args.parse_args(sys.argv[sys.argv.index("--")+1:])
    for name in cfg.targets.split(","):
        render(name, cfg.out, cfg.samples, cfg.preview, cfg.shadows_only)
        print("Rendered", name, flush=True)


if __name__ == "__main__":
    main()
