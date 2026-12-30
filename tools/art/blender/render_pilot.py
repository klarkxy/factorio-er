"""
Blender 5.2 Headless Batch Renderer for PR-1f Mechanical Motion-Chain Pilot.

Usage:
  blender --background --factory-startup --python tools/art/blender/render_pilot.py -- --calibrate
  blender --background --factory-startup --python tools/art/blender/render_pilot.py -- --all
"""

from __future__ import annotations

import argparse
import os
import sys
import tempfile
import time
from pathlib import Path

BLENDER_DIR = Path(__file__).resolve().parent
if str(BLENDER_DIR) not in sys.path:
    sys.path.insert(0, str(BLENDER_DIR))

from camera_rig import configure_render_pass, render_to_path, setup_factorio_scene
from entities_pilot import (
    build_gearbox,
    build_mechanical_assembler,
    build_mechanical_drill,
    build_shaft_mask,
    build_waterwheel,
    build_windmill,
)

DIRS = ("n", "e", "s", "w")
KNOWN_ENTITIES = (
    "er-shaft",
    "er-gearbox",
    "er-waterwheel",
    "er-windmill",
    "er-mechanical-drill",
    "er-mechanical-assembler",
)


def default_raw_out_dir() -> Path:
    env_dir = os.environ.get("FM_PILOT_RAW_DIR")
    if env_dir:
        return Path(env_dir)
    return Path(tempfile.gettempdir()) / "factorio-er" / "blender-pilot-raw"


def render_entity_variant(
    out_dir: Path,
    stem: str,
    canvas_tiles: float,
    n_frames: int,
    builder_fn,
    render_anim_shadow: bool = True,
    samples: int = 36,
) -> None:
    cols = setup_factorio_scene(canvas_tiles, canvas_tiles, samples=samples)
    set_phase = builder_fn(cols["Static"], cols["Anim"])

    # 1. Static chassis base + static ground shadow (1 frame -> guaranteed 0.00 px drift!)
    configure_render_pass("beauty", include_static=True, include_anim=False, holdout_static=False)
    render_to_path(out_dir / f"{stem}-base.png")

    configure_render_pass("shadow", include_static=True, include_anim=False)
    render_to_path(out_dir / f"{stem}-base-shadow.png")

    # 2. Multi-frame moving mechanism with `holdout_static=True` so front static bars 3D-occlude moving rotors!
    for f in range(n_frames):
        set_phase(f / float(n_frames))
        configure_render_pass("beauty", include_static=False, include_anim=True, holdout_static=True)
        render_to_path(out_dir / f"{stem}-anim-{f:02d}.png")
        if render_anim_shadow:
            configure_render_pass("shadow", include_static=False, include_anim=True)
            render_to_path(out_dir / f"{stem}-anim-shadow-{f:02d}.png")


def run_calibrate(raw_out: Path) -> None:
    """Fast ~6-second calibration render of frame 0 & mid-frame for all 6 pilot entities."""
    t0 = time.time()
    cdir = raw_out / "calibrate"
    cdir.mkdir(parents=True, exist_ok=True)

    for mask in (5, 10, 3, 7):
        render_entity_variant(
            cdir, f"er-shaft-m{mask}", canvas_tiles=2.0, n_frames=2,
            builder_fn=lambda cs, ca, m=mask: build_shaft_mask(m, cs, ca),
            render_anim_shadow=False, samples=32,
        )

    render_entity_variant(
        cdir, "er-gearbox-n", canvas_tiles=2.0, n_frames=2,
        builder_fn=lambda cs, ca: build_gearbox(0, cs, ca),
        render_anim_shadow=False, samples=32,
    )

    for name, fn in (
        ("er-waterwheel-n", lambda cs, ca: build_waterwheel(0, cs, ca)),
        ("er-windmill-n", lambda cs, ca: build_windmill(0, cs, ca)),
        ("er-mechanical-drill-n", lambda cs, ca: build_mechanical_drill(0, cs, ca)),
        ("er-mechanical-assembler-n", lambda cs, ca: build_mechanical_assembler(0, cs, ca)),
    ):
        render_entity_variant(
            cdir, name, canvas_tiles=5.0, n_frames=2,
            builder_fn=fn, render_anim_shadow=True, samples=36,
        )

    print(f"[BLENDER CALIBRATE] Completed in {time.time() - t0:.1f}s -> {cdir}")


def render_all_shafts(adir: Path) -> None:
    print("[BLENDER PILOT] Rendering er-shaft (16 masks x 16 frames)...")
    for mask in range(16):
        render_entity_variant(
            adir,
            f"er-shaft-m{mask:02d}",
            canvas_tiles=2.0,
            n_frames=16,
            builder_fn=lambda cs, ca, m=mask: build_shaft_mask(m, cs, ca),
            render_anim_shadow=False,
            samples=20,
        )


def run_all(raw_out: Path, shafts_only: bool = False, targets: set[str] | None = None) -> None:
    """Full deterministic render of all 16 `er-shaft` masks + 5 multi-directional pilot machines."""
    if targets is not None:
        if not targets:
            raise ValueError("--targets must name at least one pilot entity ID")
        unknown = sorted(targets - set(KNOWN_ENTITIES))
        if unknown:
            raise ValueError(f"Unknown --targets entity IDs: {unknown}; valid IDs: {list(KNOWN_ENTITIES)}")

    t0 = time.time()
    adir = raw_out / "full"
    adir.mkdir(parents=True, exist_ok=True)

    if shafts_only or targets is None or "er-shaft" in targets:
        render_all_shafts(adir)
    if shafts_only:
        print(f"[BLENDER PILOT] SHAFTS COMPLETE in {time.time() - t0:.1f}s -> {adir}")
        return

    if targets is None or "er-gearbox" in targets:
        print("[BLENDER PILOT] Rendering er-gearbox (4 dirs x 16 frames)...")
        for turn, dch in enumerate(DIRS):
            render_entity_variant(
                adir,
                f"er-gearbox-{dch}",
                canvas_tiles=2.0,
                n_frames=16,
                builder_fn=lambda cs, ca, t=turn: build_gearbox(t, cs, ca),
                render_anim_shadow=False,
                samples=20,
            )

    specs_3x3 = [
        ("er-waterwheel", build_waterwheel, 24, True),
        ("er-windmill", build_windmill, 24, True),
        ("er-mechanical-drill", build_mechanical_drill, 24, True),
        ("er-mechanical-assembler", build_mechanical_assembler, 24, True),
    ]
    for ent_id, fn, n_frames, anim_sh in specs_3x3:
        if targets is not None and ent_id not in targets:
            continue
        print(f"[BLENDER PILOT] Rendering {ent_id} (4 dirs x {n_frames} frames)...")
        for turn, dch in enumerate(DIRS):
            render_entity_variant(
                adir,
                f"{ent_id}-{dch}",
                canvas_tiles=5.0,
                n_frames=n_frames,
                builder_fn=lambda cs, ca, f=fn, t=turn: f(t, cs, ca),
                render_anim_shadow=anim_sh,
                samples=22,
            )

    print(f"[BLENDER PILOT] ALL RENDERS COMPLETE in {time.time() - t0:.1f}s -> {adir}")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--raw-dir",
        type=Path,
        default=default_raw_out_dir(),
        help="Output directory for raw Blender renders (or set FM_PILOT_RAW_DIR).",
    )
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--calibrate", action="store_true")
    mode.add_argument("--shafts-only", action="store_true")
    mode.add_argument("--targets", type=str, help="Comma-separated subset of entity IDs to render.")
    mode.add_argument("--all", action="store_true")
    args = parser.parse_args(argv)

    if args.calibrate:
        run_calibrate(args.raw_dir)
    elif args.shafts_only:
        run_all(args.raw_dir, shafts_only=True)
    elif args.targets is not None:
        run_all(args.raw_dir, targets={x.strip() for x in args.targets.split(",") if x.strip()})
    else:
        run_all(args.raw_dir)


if __name__ == "__main__":
    main()
