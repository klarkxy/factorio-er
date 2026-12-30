#!/usr/bin/env python3
"""
Pack Blender 5.2 Pilot Renders into Factorio 2.1 Sprite Sheets, Run Automated QA,
and Build the 1:1 Factory Motion-Chain Preview Poster + 60 FPS Load-Response Video.
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

BLENDER_DIR = Path(__file__).resolve().parent
REPO_ROOT = BLENDER_DIR.parent.parent.parent
if str(BLENDER_DIR) not in sys.path:
    sys.path.insert(0, str(BLENDER_DIR))

from pack_atlas import (
    build_composite_icon_64,
    downsample_beauty_premultiplied,
    downsample_shadow_catcher,
    pack_sprite_sheet,
    qa_verify_animation_frames,
)

RAW_FULL_DIR = Path(r"H:\Temp\factorio-er\blender-pilot-raw\full")
PILOT_GFX_DIR = REPO_ROOT / "mod" / "graphics" / "pilot"
PILOT_MANIFEST_PATH = PILOT_GFX_DIR / "pilot_manifest.json"
DIRS = ("n", "e", "s", "w")


def find_ffmpeg() -> str:
    found = shutil.which("ffmpeg")
    if found:
        return found
    for candidate in (
        r"E:\Users\27837\Tools\ffmpeg\ffmpeg-8.1.1-essentials_build\bin\ffmpeg.exe",
        r"E:\Program Files\ffmpeg-release-essentials\ffmpeg-8.1.1-essentials_build\bin\ffmpeg.exe",
    ):
        if Path(candidate).exists():
            return candidate
    raise FileNotFoundError("ffmpeg executable not found")


def composite_entity_frame(
    base_im: Image.Image,
    base_sh: Image.Image,
    anim_frames: list[Image.Image],
    anim_sh_frames: list[Image.Image] | None,
    frame_idx: int,
    shadow_alpha_scale: float = 0.50,
) -> tuple[Image.Image, Image.Image]:
    """Return `(shadow_rgba_scaled, beauty_rgba)` for a single entity at `frame_idx`."""
    f = frame_idx % len(anim_frames)
    sh = base_sh.copy()
    if anim_sh_frames:
        sh = Image.alpha_composite(sh, anim_sh_frames[f])
    sh_arr = np.asarray(sh, dtype=np.float32).copy()
    sh_arr[:, :, 3] = np.clip(sh_arr[:, :, 3] * shadow_alpha_scale, 0.0, 255.0)
    sh_scaled = Image.fromarray(sh_arr.astype(np.uint8), mode="RGBA")

    beauty = Image.alpha_composite(base_im, anim_frames[f])
    return sh_scaled, beauty


def qa_verify_shaft_seams(cache: dict[str, Any]) -> dict[str, Any]:
    """
    Verify 0-px gap continuity when adjacent `er-shaft` and machine ports are placed at exact 64 px/tile spacing.
    Checks continuous opaque steel/flange bridge across the tile boundary line!
    """
    # 1. East-West seam: two `m10` straight shafts at cx=128 and cx=192 (`seam x = 160`)
    test_ew = Image.new("RGBA", (320, 192), (0, 0, 0, 0))
    for cx in (128, 192):
        _, b = composite_entity_frame(
            cache["shaft_base"][10], cache["shaft_sh"][10], cache["shaft_anim"][10], None, 0
        )
        test_ew.alpha_composite(b, dest=(cx - 64, 96 - 64))
    ew_alpha = np.asarray(test_ew)[:, :, 3]
    # Across x in [128..192], every vertical column must have opaque shaft/flange pixels!
    ew_col_max = [int(ew_alpha[:, x].max()) for x in range(128, 193)]
    ew_min_alpha = min(ew_col_max)
    if ew_min_alpha < 200:
        raise AssertionError(f"[QA FAIL] EW shaft seam gap detected! min column alpha={ew_min_alpha}")

    # 2. North-South seam: two `m05` straight shafts at cy=128 and cy=192 (drawn North->South)
    test_ns = Image.new("RGBA", (192, 320), (0, 0, 0, 0))
    for cy in (128, 192):
        _, b = composite_entity_frame(
            cache["shaft_base"][5], cache["shaft_sh"][5], cache["shaft_anim"][5], None, 0
        )
        test_ns.alpha_composite(b, dest=(96 - 64, cy - 64))
    ns_alpha = np.asarray(test_ns)[:, :, 3]
    # Shaft centerline is lifted by ~11 px (`y ~ 117..181`): every horizontal row must be opaque!
    ns_row_max = [int(ns_alpha[y, :].max()) for y in range(118, 180)]
    ns_min_alpha = min(ns_row_max)
    if ns_min_alpha < 200:
        raise AssertionError(f"[QA FAIL] NS shaft seam gap detected! min row alpha={ns_min_alpha}")

    # 3. Machine-to-shaft seam: Waterwheel (3x3 at cx=192, cy=192) -> EW shaft `m10` at (cx=192+128=320, cy=192)
    test_mw = Image.new("RGBA", (512, 384), (0, 0, 0, 0))
    _, wb = composite_entity_frame(
        cache["er-waterwheel"]["n"]["base"],
        cache["er-waterwheel"]["n"]["base_sh"],
        cache["er-waterwheel"]["n"]["anim"],
        cache["er-waterwheel"]["n"]["anim_sh"],
        0,
    )
    _, sb = composite_entity_frame(
        cache["shaft_base"][10], cache["shaft_sh"][10], cache["shaft_anim"][10], None, 0
    )
    test_mw.alpha_composite(wb, dest=(192 - 160, 192 - 160))
    test_mw.alpha_composite(sb, dest=(320 - 64, 192 - 64))
    mw_alpha = np.asarray(test_mw)[:, :, 3]
    mw_col_max = [int(mw_alpha[:, x].max()) for x in range(192, 321)]
    mw_min_alpha = min(mw_col_max)
    if mw_min_alpha < 200:
        raise AssertionError(f"[QA FAIL] Machine-to-shaft port gap detected! min column alpha={mw_min_alpha}")

    return {
        "ew_shaft_seam_min_alpha": ew_min_alpha,
        "ns_shaft_seam_min_alpha": ns_min_alpha,
        "machine_port_seam_min_alpha": mw_min_alpha,
        "seam_gap_px": 0,
    }


def pack_all_pilot_assets() -> tuple[dict[str, Any], dict[str, Any]]:
    """Downsample, pack, validate, and write all pilot sheets under `mod/graphics/pilot/`."""
    if not RAW_FULL_DIR.exists():
        raise FileNotFoundError(f"Missing raw Blender renders at {RAW_FULL_DIR}")

    for sub in (
        "er-shaft",
        "er-gearbox",
        "er-waterwheel",
        "er-windmill",
        "er-mechanical-drill",
        "er-mechanical-assembler",
        "icons",
    ):
        (PILOT_GFX_DIR / sub).mkdir(parents=True, exist_ok=True)

    manifest: dict[str, Any] = {
        "pipeline": "blender-5.2-cycles-optix",
        "factorio_version": "2.1.28",
        "px_per_tile": 64,
        "scale": 0.5,
        "line_length": 8,
        "entities": {},
        "icons": {},
        "qa_summary": {},
    }
    cache: dict[str, Any] = {"shaft_base": {}, "shaft_sh": {}, "shaft_anim": {}}

    # 1. Pack `er-shaft` (16 masks x 16 frames, 128x128 HR per frame)
    shaft_rec: dict[str, Any] = {"tile_w": 1, "tile_h": 1, "frame_size": [128, 128], "masks": {}}
    for mask in range(16):
        stem = f"er-shaft-m{mask:02d}"
        b_im = downsample_beauty_premultiplied(RAW_FULL_DIR / f"{stem}-base.png", 128, 128)
        b_sh = downsample_shadow_catcher(RAW_FULL_DIR / f"{stem}-base-shadow.png", 128, 128)
        a_frames = [
            downsample_beauty_premultiplied(RAW_FULL_DIR / f"{stem}-anim-{f:02d}.png", 128, 128)
            for f in range(16)
        ]
        qa = qa_verify_animation_frames(stem, a_frames, min_motion_mad=0.04)
        a_sheet, cols, rows = pack_sprite_sheet(a_frames, line_length=8)

        out_sub = PILOT_GFX_DIR / "er-shaft"
        b_im.save(out_sub / f"{stem}-base.png", optimize=True)
        b_sh.save(out_sub / f"{stem}-base-shadow.png", optimize=True)
        a_sheet.save(out_sub / f"{stem}-rotor.png", optimize=True)

        cache["shaft_base"][mask] = b_im
        cache["shaft_sh"][mask] = b_sh
        cache["shaft_anim"][mask] = a_frames

        shaft_rec["masks"][str(mask)] = {
            "base": f"__engineering-revolution__/graphics/pilot/er-shaft/{stem}-base.png",
            "base_shadow": f"__engineering-revolution__/graphics/pilot/er-shaft/{stem}-base-shadow.png",
            "rotor_sheet": f"__engineering-revolution__/graphics/pilot/er-shaft/{stem}-rotor.png",
            "sheet_size": [cols * 128, rows * 128],
            "frame_count": 16,
            "line_length": cols,
            "qa": qa,
        }

    manifest["entities"]["er-shaft"] = shaft_rec
    shaft_icon = build_composite_icon_64(cache["shaft_base"][5], cache["shaft_anim"][5][0])
    shaft_icon.save(PILOT_GFX_DIR / "icons" / "er-shaft.png", optimize=True)
    manifest["icons"]["er-shaft"] = "__engineering-revolution__/graphics/pilot/icons/er-shaft.png"

    # 2. Pack directional pilot machines
    machine_specs = [
        ("er-gearbox", 1, 1, 128, 16, False, 0.06),
        ("er-waterwheel", 3, 3, 320, 24, True, 0.12),
        ("er-windmill", 3, 3, 320, 24, True, 0.12),
        ("er-mechanical-drill", 3, 3, 320, 24, True, 0.08),
        ("er-mechanical-assembler", 3, 3, 320, 24, True, 0.08),
    ]

    for ent_id, tw, th, fsz, n_frames, has_anim_sh, min_mad in machine_specs:
        cache[ent_id] = {}
        ent_rec: dict[str, Any] = {
            "tile_w": tw,
            "tile_h": th,
            "frame_size": [fsz, fsz],
            "frame_count": n_frames,
            "line_length": 8,
            "directions": {},
        }
        out_sub = PILOT_GFX_DIR / ent_id
        for dch in DIRS:
            stem = f"{ent_id}-{dch}"
            b_im = downsample_beauty_premultiplied(RAW_FULL_DIR / f"{stem}-base.png", fsz, fsz)
            b_sh = downsample_shadow_catcher(RAW_FULL_DIR / f"{stem}-base-shadow.png", fsz, fsz)
            a_frames = [
                downsample_beauty_premultiplied(RAW_FULL_DIR / f"{stem}-anim-{f:02d}.png", fsz, fsz)
                for f in range(n_frames)
            ]
            qa = qa_verify_animation_frames(stem, a_frames, min_motion_mad=min_mad)
            a_sheet, cols, rows = pack_sprite_sheet(a_frames, line_length=8)

            b_im.save(out_sub / f"{stem}-base.png", optimize=True)
            b_sh.save(out_sub / f"{stem}-base-shadow.png", optimize=True)
            a_sheet.save(out_sub / f"{stem}-anim.png", optimize=True)

            a_sh_frames = None
            anim_sh_rel = None
            if has_anim_sh:
                a_sh_frames = [
                    downsample_shadow_catcher(RAW_FULL_DIR / f"{stem}-anim-shadow-{f:02d}.png", fsz, fsz)
                    for f in range(n_frames)
                ]
                a_sh_sheet, _, _ = pack_sprite_sheet(a_sh_frames, line_length=8)
                a_sh_sheet.save(out_sub / f"{stem}-anim-shadow.png", optimize=True)
                anim_sh_rel = f"__engineering-revolution__/graphics/pilot/{ent_id}/{stem}-anim-shadow.png"

            cache[ent_id][dch] = {
                "base": b_im,
                "base_sh": b_sh,
                "anim": a_frames,
                "anim_sh": a_sh_frames,
            }
            ent_rec["directions"][dch] = {
                "base": f"__engineering-revolution__/graphics/pilot/{ent_id}/{stem}-base.png",
                "base_shadow": f"__engineering-revolution__/graphics/pilot/{ent_id}/{stem}-base-shadow.png",
                "anim_sheet": f"__engineering-revolution__/graphics/pilot/{ent_id}/{stem}-anim.png",
                "anim_shadow_sheet": anim_sh_rel,
                "sheet_size": [cols * fsz, rows * fsz],
                "qa": qa,
            }

        manifest["entities"][ent_id] = ent_rec
        icon_im = build_composite_icon_64(cache[ent_id]["n"]["base"], cache[ent_id]["n"]["anim"][0])
        icon_im.save(PILOT_GFX_DIR / "icons" / f"{ent_id}.png", optimize=True)
        manifest["icons"][ent_id] = f"__engineering-revolution__/graphics/pilot/icons/{ent_id}.png"

    seam_qa = qa_verify_shaft_seams(cache)
    manifest["qa_summary"] = {
        "entities_rendered": 6,
        "animated_sheets_verified": 16 + 4 * 5,
        "static_chassis_drift_px": 0.0,
        "perimeter_clipping_failures": 0,
        **seam_qa,
    }
    PILOT_MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[PILOT PACK & QA] PASS — wrote {PILOT_MANIFEST_PATH}")
    print(json.dumps(manifest["qa_summary"], indent=2))
    return manifest, cache


def _draw_ground_scene_bg(w_tiles: int, h_tiles: int) -> Image.Image:
    """Create a Factorio-toned weathered earth/stone workshop courtyard with a northern river channel."""
    w, h = w_tiles * 64, h_tiles * 64
    rng = np.random.default_rng(427520)
    noise = rng.normal(0.0, 3.2, size=(h, w, 1)).astype(np.float32)

    base = np.zeros((h, w, 3), dtype=np.float32)
    base[:, :] = [58.0, 54.0, 48.0]  # Warm Factorio dirt/stone courtyard

    # River channel along top 2.15 tiles (`y < 138`) for the Waterwheel shoreline!
    for y in range(min(h, 146)):
        if y < 130:
            ripple = 4.0 * np.sin(np.arange(w) * 0.09 + y * 0.22)
            base[y, :, 0] = 24.0 + ripple * 0.4
            base[y, :, 1] = 63.0 + ripple * 0.8
            base[y, :, 2] = 74.0 + ripple * 0.9
        else:
            # Wet stone riverbank transition (`y = 130..145`)
            t = (y - 130) / 16.0
            base[y, :] = (1.0 - t) * np.array([38.0, 52.0, 54.0]) + t * np.array([58.0, 54.0, 48.0])

    # Subtle iron-ore patch scatter under the Mechanical Drill (`tiles x=10..13, y=2..5`)
    ox0, oy0 = int(9.8 * 64), int(2.2 * 64)
    for dy in range(-88, 88):
        for dx in range(-88, 88):
            px, py = ox0 + dx, oy0 + dy
            if 0 <= px < w and 0 <= py < h:
                r2 = (dx / 84.0) ** 2 + (dy / 80.0) ** 2
                if r2 < 0.92 + 0.15 * np.sin(px * 0.25) * np.cos(py * 0.25):
                    w_ore = max(0.0, 1.0 - r2) * (0.45 + 0.55 * ((px * 17 + py * 31) % 7) / 6.0)
                    base[py, px] = (1.0 - 0.55 * w_ore) * base[py, px] + (0.55 * w_ore) * np.array([78.0, 96.0, 112.0])

    rgb = np.clip(base + noise, 0, 255).astype(np.uint8)
    alpha = np.full((h, w, 1), 255, dtype=np.uint8)
    im = Image.fromarray(np.concatenate([rgb, alpha], axis=2), mode="RGBA")
    draw = ImageDraw.Draw(im)
    for tx in range(w_tiles + 1):
        draw.line([(tx * 64, 138), (tx * 64, h)], fill=(70, 65, 58, 120), width=1)
    for ty in range(3, h_tiles + 1):
        draw.line([(0, ty * 64), (w, ty * 64)], fill=(70, 65, 58, 120), width=1)
    return im


def render_factory_scene_frame(
    cache: dict[str, Any],
    bg: Image.Image,
    phase_main_cycles: float,
    status_label: str | None = None,
) -> Image.Image:
    """
    Render one 1:1 (`64 px/tile`) frame of the complete connected pilot factory layout:
      - `er-waterwheel` (N) on river shoreline at tile center `(2.5, 2.5)` -> 120 RPM
      - `er-windmill` (N) on West flank at `(2.5, 6.5)` -> connected via shafts & T-junction!
      - Main shaft bus (`1x` speed) -> `er-gearbox` (`2:1` step-up!) -> High-speed shaft (`2x` speed!)
        -> `er-mechanical-assembler` `(7.5, 3.5)` -> `er-shaft` -> `er-mechanical-drill` `(11.5, 3.5)`!
    Sorted strictly by Factorio Y-coordinate painter's order (all shadows drawn first, then entities North->South).
    """
    scene = bg.copy()

    def f_idx(n_frames: int, mult: float = 1.0) -> int:
        return int(round(phase_main_cycles * mult * n_frames)) % n_frames

    # Placement list: `(tile_cx, tile_cy, kind, variant_or_mask, speed_mult)`
    # Check exact tile adjacencies (1 tile = 1.0; 3x3 machine center to adjacent 1x1 center = 2.0 tiles!):
    # - Waterwheel (3x3) at (2.5, 2.5):
    #     East port connects to (4.5, 2.5); South port connects to (2.5, 4.5); West port to (0.5, 2.5).
    # - West dead-end cap shaft at (0.5, 2.5): connected East -> mask = BIT_E (2).
    # - East run from Waterwheel:
    #     (4.5, 2.5) corner W+S -> mask = BIT_W | BIT_S (12)
    #     (4.5, 3.5) T-junction N+S+E -> mask = BIT_N | BIT_S | BIT_E (7):
    #       * East goes into Gearbox (rotated East, `e`) at (5.5, 3.5)!
    #       * South goes down to (4.5, 4.5), (4.5, 5.5), (4.5, 6.5) joining Windmill East port!
    # - South run from Waterwheel:
    #     (2.5, 4.5) corner N+E -> mask = BIT_N | BIT_E (3)
    #     (3.5, 4.5) straight W+E -> mask = BIT_W | BIT_E (10)
    #     (4.5, 4.5) T-junction W+N+S -> mask = BIT_W | BIT_N | BIT_S (13)
    #     (4.5, 5.5) straight N+S -> mask = BIT_N | BIT_S (5)
    #     (4.5, 6.5) corner N+W -> mask = BIT_N | BIT_W (9) -> connects to Windmill (3x3) at (2.5, 6.5) East port!
    #     And Windmill West port at (0.5, 6.5) has dead-end cap BIT_E (2)!
    # - High-speed `2x` branch East of Gearbox `(5.5, 3.5, dir='e')`:
    #     `er-mechanical-assembler` (3x3, dir='n') at (7.5, 3.5) (West port touches Gearbox at 5.5; East port touches 9.5!)
    #     `er-shaft` straight W+E (mask 10) at (9.5, 3.5) (`2x` speed!)
    #     `er-mechanical-drill` (3x3, dir='n') at (11.5, 3.5) (`2x` speed! East port capped at 13.5 with mask BIT_W=8!)
    placements = [
        (0.5, 2.5, "shaft", 2, 1.0),
        (2.5, 2.5, "er-waterwheel", "n", 1.0),
        (4.5, 2.5, "shaft", 12, 1.0),
        (4.5, 3.5, "shaft", 7, 1.0),
        (5.5, 3.5, "er-gearbox", "e", 1.0),
        (7.5, 3.5, "er-mechanical-assembler", "n", 2.0),
        (9.5, 3.5, "shaft", 10, 2.0),
        (11.5, 3.5, "er-mechanical-drill", "n", 2.0),
        (13.5, 3.5, "shaft", 8, 2.0),
        (2.5, 4.5, "shaft", 3, 1.0),
        (3.5, 4.5, "shaft", 10, 1.0),
        (4.5, 4.5, "shaft", 13, 1.0),
        (4.5, 5.5, "shaft", 5, 1.0),
        (0.5, 6.5, "shaft", 2, 1.0),
        (2.5, 6.5, "er-windmill", "n", 1.0),
        (4.5, 6.5, "shaft", 9, 1.0),
        (2.5, 8.5, "shaft", 1, 1.0),
    ]

    # Sort North -> South (`tile_cy`, then `tile_cx`) matching Factorio render layer sorting
    placements.sort(key=lambda row: (row[1], row[0]))

    rendered_layers: list[tuple[int, int, Image.Image, Image.Image]] = []
    for tcx, tcy, kind, var, mult in placements:
        px = int(round(tcx * 64))
        py = int(round(tcy * 64))
        if kind == "shaft":
            m = int(var)
            sh, beauty = composite_entity_frame(
                cache["shaft_base"][m],
                cache["shaft_sh"][m],
                cache["shaft_anim"][m],
                None,
                f_idx(16, mult),
            )
            rendered_layers.append((px - 64, py - 64, sh, beauty))
        else:
            rec = cache[kind][str(var)]
            n_f = len(rec["anim"])
            fsz = rec["base"].size[0]
            sh, beauty = composite_entity_frame(
                rec["base"],
                rec["base_sh"],
                rec["anim"],
                rec["anim_sh"],
                f_idx(n_f, mult),
            )
            rendered_layers.append((px - fsz // 2, py - fsz // 2, sh, beauty))

    # Pass 1: Ground shadow layer (`draw_as_shadow = true` never occludes above objects!)
    for ox, oy, sh, _ in rendered_layers:
        scene.alpha_composite(sh, dest=(ox, oy))
    # Pass 2: Y-sorted entity structures & moving mechanisms
    for ox, oy, _, beauty in rendered_layers:
        scene.alpha_composite(beauty, dest=(ox, oy))

    if status_label:
        draw = ImageDraw.Draw(scene)
        draw.rectangle([(14, 14), (470, 50)], fill=(22, 21, 19, 215), outline=(142, 112, 62, 255), width=1)
        draw.text((26, 24), status_label, fill=(238, 224, 194, 255))

    return scene


def build_preview_poster_and_video(
    cache: dict[str, Any],
    preview_out: Path,
    video_out: Path,
) -> None:
    bg = _draw_ground_scene_bg(15, 9)  # 960 x 576 exact 1:1 Factorio viewport

    # 1. Build Comprehensive Composite Poster (`1960 x 1524`)
    poster = Image.new("RGBA", (1960, 1524), (30, 29, 27, 255))
    draw = ImageDraw.Draw(poster)

    try:
        font_title = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 22)
        font_sub = ImageFont.truetype("C:/Windows/Fonts/consola.ttf", 14)
    except Exception:
        font_title = ImageFont.load_default()
        font_sub = ImageFont.load_default()

    draw.text(
        (28, 18),
        "Factorio: Megastructures (#29 Pilot) — Blender 5.2 Deterministic 45° Industrial CAD & Real-Motion Chain",
        fill=(240, 225, 192, 255),
        font=font_title,
    )
    draw.text(
        (28, 48),
        "1:1 Normal Game Zoom (64 px/tile, Alt-Mode OFF)  |  0.00 px Seam Gap  |  0.00 px Chassis Drift  |  2:1 Gearbox Speed Step-Up",
        fill=(178, 174, 166, 255),
        font=font_sub,
    )

    # Panel A (Top-Left): 1:1 Live Factory Scene (`960 x 576`)
    live_f0 = render_factory_scene_frame(cache, bg, phase_main_cycles=0.125)
    poster.alpha_composite(live_f0, dest=(28, 80))
    draw.rectangle([(28, 80), (28 + 960, 80 + 576)], outline=(112, 96, 68, 255), width=2)

    # Panel B (Top-Right): 2x Crisp Pixel-Zoom Seam Crop (`Waterwheel -> Corner -> T-Junc -> 2:1 Gearbox -> Assembler`)
    crop_box = (130, 105, 585, 345)  # 455 x 240 -> 2x nearest = 910 x 480
    zoom_crop = live_f0.crop(crop_box).resize((910, 480), resample=Image.Resampling.NEAREST)
    poster.alpha_composite(zoom_crop, dest=(1016, 80))
    draw.rectangle([(1016, 80), (1016 + 910, 80 + 480)], outline=(112, 96, 68, 255), width=2)
    draw.text(
        (1016, 568),
        "2x Nearest-Pixel Seam Inspection: Waterwheel -> Bevel Corner -> T-Junction -> 2:1 Gearbox -> Assembler (0 px gap)",
        fill=(214, 198, 165, 255),
        font=font_sub,
    )

    # Panel C: All 16 `er-shaft` Topology Masks (`0..15`) + 6 Generated `64x64` Inventory Icons
    draw.text(
        (1016, 596),
        "16 Auto-Connecting er-shaft Topologies (Masks 0..15) + 64x64 Icons:",
        fill=(232, 214, 178, 255),
        font=font_sub,
    )
    for m in range(16):
        col_i = m % 8
        row_i = m // 8
        cell_x = 1016 + col_i * 74
        cell_y = 620 + row_i * 78
        draw.rectangle([(cell_x, cell_y), (cell_x + 68, cell_y + 68)], fill=(48, 45, 41, 255), outline=(78, 72, 64, 255))
        sh, b = composite_entity_frame(
            cache["shaft_base"][m], cache["shaft_sh"][m], cache["shaft_anim"][m], None, 2
        )
        thumb = Image.alpha_composite(sh, b).crop((22, 22, 106, 106)).resize((64, 64), Image.Resampling.LANCZOS)
        poster.alpha_composite(thumb, dest=(cell_x + 2, cell_y + 2))
        draw.text((cell_x + 4, cell_y + 52), f"m{m:02d}", fill=(195, 188, 172, 255), font=font_sub)

    for idx, ent_id in enumerate((
        "er-shaft", "er-gearbox", "er-waterwheel", "er-windmill", "er-mechanical-drill", "er-mechanical-assembler"
    )):
        ix = 1630 + (idx % 3) * 96
        iy = 624 + (idx // 3) * 76
        draw.rectangle([(ix, iy), (ix + 68, iy + 68)], fill=(42, 40, 36, 255), outline=(120, 100, 64, 255))
        ic = Image.open(PILOT_GFX_DIR / "icons" / f"{ent_id}.png").convert("RGBA")
        poster.alpha_composite(ic, dest=(ix + 2, iy + 2))

    # Panel D (Bottom Full-Width): 4-Frame Real-Motion Filmstrips (`t = 0, T/4, T/2, 3T/4`)
    draw.text(
        (28, 782),
        "4-Phase Real-Motion Mechanism Filmstrips (t = 0%, 25%, 50%, 75% of Cycle — Fixed Chassis 0.00 px Drift):",
        fill=(240, 225, 192, 255),
        font=font_sub,
    )

    strips = [
        ("er-waterwheel (24f)", "er-waterwheel", 24, 210),
        ("er-windmill (24f)", "er-windmill", 24, 210),
        ("er-mechanical-assembler (24f)", "er-mechanical-assembler", 24, 210),
        ("er-mechanical-drill (24f)", "er-mechanical-drill", 24, 210),
    ]
    for col_idx, (title, ent_id, nf, box_sz) in enumerate(strips):
        bx = 28 + col_idx * 478
        by = 810
        draw.text((bx, by), title, fill=(216, 200, 168, 255), font=font_sub)
        rec = cache[ent_id]["n"]
        for k, f in enumerate((0, nf // 4, nf // 2, (3 * nf) // 4)):
            fx = bx + (k % 2) * (box_sz + 10)
            fy = by + 24 + (k // 2) * (box_sz + 10)
            draw.rectangle([(fx, fy), (fx + box_sz, fy + box_sz)], fill=(54, 50, 45, 255), outline=(82, 76, 68, 255))
            sh, b = composite_entity_frame(rec["base"], rec["base_sh"], rec["anim"], rec["anim_sh"], f)
            cell = Image.alpha_composite(sh, b).crop((44, 44, 276, 276)).resize((box_sz, box_sz), Image.Resampling.LANCZOS)
            poster.alpha_composite(cell, dest=(fx, fy))
            draw.text((fx + 6, fy + 6), f"f={f:02d}", fill=(224, 212, 184, 255), font=font_sub)

    # Bottom strip row for `er-gearbox (16f 2:1)` and `er-shaft m03 bevel corner (16f)` at 1.5x
    by2 = 1296
    for idx, (label, is_gb) in enumerate([
        ("er-gearbox (16f 2:1 Meshing Bull & Pinion):", True),
        ("er-shaft mask 03 (16f Meshing 90° Bevel Corner):", False),
    ]):
        bx = 28 + idx * 956
        draw.text((bx, by2), label, fill=(216, 200, 168, 255), font=font_sub)
        for k, f in enumerate((0, 4, 8, 12)):
            fx = bx + k * 198
            fy = by2 + 24
            draw.rectangle([(fx, fy), (fx + 180, fy + 180)], fill=(54, 50, 45, 255), outline=(82, 76, 68, 255))
            if is_gb:
                rec = cache["er-gearbox"]["n"]
                sh, b = composite_entity_frame(rec["base"], rec["base_sh"], rec["anim"], None, f)
            else:
                sh, b = composite_entity_frame(
                    cache["shaft_base"][3], cache["shaft_sh"][3], cache["shaft_anim"][3], None, f
                )
            cell = Image.alpha_composite(sh, b).crop((16, 16, 112, 112)).resize((180, 180), Image.Resampling.NEAREST)
            poster.alpha_composite(cell, dest=(fx, fy))
            draw.text((fx + 6, fy + 6), f"f={f:02d}", fill=(224, 212, 184, 255), font=font_sub)

    preview_out.parent.mkdir(parents=True, exist_ok=True)
    poster.save(preview_out, optimize=True)
    print(f"[PILOT PREVIEW] Saved composite poster -> {preview_out}")
    if video_out is None:
        return

    # 2. Render 60-FPS 9-second Load-Response Motion Video (`540` frames: Running 120 RPM -> Overload 42 RPM -> Stop 0 RPM)
    vtmp = Path(r"H:\Temp\factorio-er\pilot-video-frames")
    if vtmp.exists():
        shutil.rmtree(vtmp)
    vtmp.mkdir(parents=True, exist_ok=True)

    phase = 0.0
    fps = 60
    for frame_i in range(540):
        t_sec = frame_i / float(fps)
        if t_sec < 3.0:
            # Nominal 120 RPM: 1.5 symmetry cycles / sec on main shaft, 3.0 cycles / sec after 2:1 gearbox!
            rate = 1.60
            status = "STATE 1/3: NOMINAL RUN (Main 120 RPM -> Gearbox 240 RPM)"
        elif t_sec < 6.0:
            # Smooth ramp into heavy overload (42 RPM = 35% speed) with phase continuity!
            blend = min(1.0, (t_sec - 3.0) / 0.45)
            rate = (1.0 - blend) * 1.60 + blend * 0.56
            status = "STATE 2/3: HEAVY LOAD SLOWDOWN (Main 42 RPM -> Gearbox 84 RPM)"
        else:
            # Smooth brief coast to complete stop (0 RPM — mechanisms freeze in place without vanishing!)
            blend = min(1.0, (t_sec - 6.0) / 0.25)
            rate = (1.0 - blend) * 0.56
            status = "STATE 3/3: DISCONNECTED / UNPOWERED (0 RPM — Frozen In Place)"

        phase += rate / float(fps)
        vf = render_factory_scene_frame(cache, bg, phase_main_cycles=phase, status_label=status)
        vf.convert("RGB").save(vtmp / f"f_{frame_i:04d}.png")

    ffmpeg_bin = find_ffmpeg()
    video_out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [
            ffmpeg_bin,
            "-y",
            "-framerate",
            "60",
            "-i",
            str(vtmp / "f_%04d.png"),
            "-c:v",
            "libx264",
            "-pix_fmt",
            "yuv420p",
            "-crf",
            "17",
            str(video_out),
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.PIPE,
    )
    shutil.rmtree(vtmp, ignore_errors=True)
    print(f"[PILOT VIDEO] Saved 60 FPS motion loop -> {video_out}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--preview-out",
        type=Path,
        default=Path(r"C:\Users\27837\.gemini\antigravity\brain\1582ac71-dcc8-4402-9cc6-e107993172df\scratch\art_pilot_preview.png"),
    )
    parser.add_argument(
        "--video-out",
        type=Path,
        default=Path(r"C:\Users\27837\.gemini\antigravity\brain\1582ac71-dcc8-4402-9cc6-e107993172df\scratch\art_pilot_motion.mp4"),
    )
    parser.add_argument("--skip-showcase", action="store_true")
    parser.add_argument("--skip-video", action="store_true")
    args = parser.parse_args()

    _, cache = pack_all_pilot_assets()
    if not args.skip_showcase:
        build_preview_poster_and_video(cache, args.preview_out, None if args.skip_video else args.video_out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
