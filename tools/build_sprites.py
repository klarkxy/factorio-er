#!/usr/bin/env python3
"""
Engineering Revolution (Factorio 2.1.28) — Deterministic Art & Sprite Build Pipeline.

Reads high-resolution transparent Magpie raw sheets from H:\\Temp\\factorio-er\\art-raw\\,
slices quadrants along dynamic zero-alpha gutters, removes stray disconnected specks,
normalizes/downsamples in premultiplied-alpha space with Lanczos + crisp Factorio unsharp mask,
generates Factorio ground drop-shadows (<id>-shadow.png),
generates 4-way directional variants (<id>-n/-e/-s/-w.png + shadows),
builds item and technology icons plus the port overlays,
writes mod/graphics/manifest.json, and runs strict automated RGBA validation on every asset.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageFilter

if __package__:
    from .art import icon_manifest
else:
    from art import icon_manifest

REPO_ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = Path(r"H:\Temp\factorio-er\art-raw")
GRAPHICS_DIR = REPO_ROOT / "mod" / "graphics"
ENTITY_DIR = GRAPHICS_DIR / "entity"
ICONS_DIR = GRAPHICS_DIR / "icons"
TECH_DIR = GRAPHICS_DIR / "technology"
MANIFEST_PATH = GRAPHICS_DIR / "manifest.json"

PX_PER_TILE = 64
HR_SCALE = 0.5

# ---------------------------------------------------------------------------
# Source sheet registry (45 entities, 3 items, 5 fluids, 11 technologies)
# ---------------------------------------------------------------------------

# (entity_id, domain, tile_w, tile_h, source_file, quadrant_or_full, fill_ratio)
ENTITIES: list[tuple[str, str, int, int, str, str, float]] = [
    # Thermal (6)
    ("er-combustion-chamber", "thermal", 3, 3, "sheet_e01_thermal.png", "TL", 0.93),
    ("er-heat-pipe", "thermal", 1, 1, "sheet_e02_thermal_pneumatic.png", "TL", 0.96),
    ("er-central-smelter", "thermal", 3, 3, "sheet_e01_thermal.png", "TR", 0.93),
    ("er-heat-boiler", "thermal", 3, 2, "sheet_e01_thermal.png", "BL", 0.94),
    ("er-thermal-accumulator", "thermal", 3, 3, "sheet_e01_thermal.png", "BR", 0.93),
    ("er-waste-heat-recoverer", "thermal", 2, 2, "sheet_e02_thermal_pneumatic.png", "TR", 0.93),
    # Mechanical (7)
    ("er-waterwheel", "mechanical", 3, 3, "sheet_e03_mech_machines.png", "TL", 0.94),
    ("er-mechanical-assembler", "mechanical", 3, 3, "sheet_e03_mech_machines.png", "BL", 0.95),
    ("er-mechanical-drill", "mechanical", 3, 3, "sheet_e03_mech_machines.png", "BR", 0.95),
    ("er-steam-engine", "mechanical", 3, 3, "sheet_e03_mech_machines.png", "TR", 0.95),
    ("er-shaft", "mechanical", 1, 1, "sheet_e04_mech_shafts1.png", "TR", 0.97),
    ("er-clutch", "mechanical", 1, 1, "sheet_e05_mech_pneu_small.png", "TL", 0.97),
    ("er-flywheel", "mechanical", 3, 3, "sheet_e04_mech_shafts1.png", "TL", 0.95),
    # Pneumatic (3)
    ("er-blower", "pneumatic", 2, 2, "sheet_e02_thermal_pneumatic.png", "BL", 0.94),
    ("er-electric-fan", "pneumatic", 2, 2, "sheet_e02_thermal_pneumatic.png", "BR", 0.94),
    ("er-cooling-fin", "pneumatic", 1, 1, "sheet_e05_mech_pneu_small.png", "BR", 0.93),
    # Metallurgy (4)
    ("er-blast-furnace", "metallurgy", 4, 4, "hero_blast_furnace.png", "FULL", 0.94),
    ("er-molten-pool", "metallurgy", 3, 3, "sheet_e06_metallurgy_power.png", "TL", 0.93),
    ("er-casting-machine", "metallurgy", 3, 3, "sheet_e06_metallurgy_power.png", "TR", 0.93),
    ("er-rolling-mill", "metallurgy", 3, 3, "sheet_e06_metallurgy_power.png", "BL", 0.94),
    # Power (3)
    ("er-generator", "power", 3, 3, "sheet_e06_metallurgy_power.png", "BR", 0.94),
    ("er-electric-motor", "power", 3, 3, "sheet_e07_power_chemistry.png", "TL", 0.94),
    ("er-electric-heater", "power", 2, 2, "sheet_e07_power_chemistry.png", "TR", 0.93),
    # Chemistry (2)
    ("er-distillation-stage", "chemistry", 3, 3, "sheet_e07_power_chemistry.png", "BL", 0.93),
    ("er-reflux-condenser", "chemistry", 3, 3, "sheet_e07_power_chemistry.png", "BR", 0.93),
    # Cryogenics (3)
    ("er-heat-exchanger", "cryogenics", 3, 3, "sheet_e08_cryo_laser.png", "TL", 0.93),
    ("er-heat-pump", "cryogenics", 3, 3, "sheet_e08_cryo_laser.png", "TR", 0.93),
    ("er-cooling-tower", "cryogenics", 3, 3, "sheet_e08_cryo_laser.png", "BL", 0.93),
    # Optics (8)
    ("er-laser-emitter", "optics", 3, 3, "sheet_e08_cryo_laser.png", "BR", 0.93),
    ("er-optical-mirror", "optics", 1, 1, "sheet_e09_optics_1x1.png", "TL", 0.92),
    ("er-beam-splitter", "optics", 1, 1, "sheet_e09_optics_1x1.png", "TR", 0.92),
    ("er-beam-combiner", "optics", 1, 1, "sheet_e09_optics_1x1.png", "BL", 0.92),
    ("er-focusing-lens", "optics", 2, 2, "sheet_e09_optics_1x1.png", "BR", 0.92),
    ("er-optical-absorber", "optics", 2, 2, "sheet_e10_optics_em.png", "TL", 0.93),
    ("er-optical-pv", "optics", 2, 2, "sheet_e10_optics_em.png", "TR", 0.93),
    ("er-optical-processor", "optics", 3, 3, "sheet_e10_optics_em.png", "BL", 0.93),
    # Electromagnetism (4)
    ("er-magnet-pole", "electromagnetism", 2, 2, "sheet_e10_optics_em.png", "BR", 0.93),
    ("er-superconducting-coil", "electromagnetism", 2, 2, "sheet_e11_em_highenergy1.png", "TL", 0.93),
    ("er-magnetic-sorter", "electromagnetism", 3, 3, "sheet_e11_em_highenergy1.png", "TR", 0.93),
    ("er-induction-heater", "electromagnetism", 3, 3, "sheet_e11_em_highenergy1.png", "BL", 0.93),
    # High-Energy (5)
    ("er-particle-injector", "highenergy", 3, 3, "sheet_e11_em_highenergy1.png", "BR", 0.93),
    ("er-accelerator-cavity", "highenergy", 3, 3, "sheet_e12_highenergy2.png", "TL", 0.94),
    ("er-bending-magnet", "highenergy", 3, 3, "sheet_e12_highenergy2.png", "TR", 0.94),
    ("er-beam-extractor", "highenergy", 3, 3, "sheet_e12_highenergy2.png", "BL", 0.94),
    ("er-particle-target", "highenergy", 3, 3, "sheet_e12_highenergy2.png", "BR", 0.93),
]

ITEMS_AND_FLUIDS: list[tuple[str, str, str, str]] = [
    # Items (3)
    ("er-precision-frame", "item", "sheet_if1_items.png", "TL"),
    ("er-superconducting-wire", "item", "sheet_if1_items.png", "TR"),
    ("er-high-energy-matrix", "item", "sheet_if1_items.png", "BL"),
    # Fluids (5)
    ("er-molten-iron", "fluid", "sheet_if2_fluids1.png", "TL"),
    ("er-molten-copper", "fluid", "sheet_if2_fluids1.png", "TR"),
    ("er-molten-steel", "fluid", "sheet_if2_fluids1.png", "BL"),
    ("er-thermal-coolant", "fluid", "sheet_if2_fluids1.png", "BR"),
    ("er-reflux-vapor", "fluid", "sheet_if3_fluid_vfx.png", "TL"),
]

TECH_ICONS: list[tuple[str, str, str]] = [
    ("er-tech-thermal", "sheet_t01_tech.png", "TL"),
    ("er-tech-mechanical", "sheet_t01_tech.png", "TR"),
    ("er-tech-pneumatic", "sheet_t01_tech.png", "BL"),
    ("er-tech-metallurgy", "sheet_t01_tech.png", "BR"),
    ("er-tech-power", "sheet_t02_tech.png", "TL"),
    ("er-tech-chemistry", "sheet_t02_tech.png", "TR"),
    ("er-tech-cryogenics", "sheet_t02_tech.png", "BL"),
    ("er-tech-optics", "sheet_t02_tech.png", "BR"),
    ("er-tech-em", "sheet_t03_tech.png", "TL"),
    ("er-tech-highenergy", "sheet_t03_tech.png", "TR"),
    ("er-tech-endgame", "sheet_t03_tech.png", "BL"),
]

# Hand-authored / tracked icons, technology icons, and full-bleed UI assets shipped in mod/.
STATIC_ICONS: list[tuple[str, str]] = [
    ("er-steam-turret", "entity"),
    ("er-mechanical-turret", "entity"),
    ("er-cryo-turret", "entity"),
    ("er-heavy-artillery", "entity"),
    ("er-induction-magazine", "ammo"),
    ("er-pulse-rocket", "ammo"),
    ("er-starter-suit", "armor"),
    ("er-work-suit", "armor"),
    ("er-mobility-armor", "armor"),
    ("er-engineering-exosuit", "armor"),
    ("er-research-card", "tool"),
]

STATIC_TECH_ICONS: list[str] = [
    "er-steam-turret",
    "er-induction-magazine",
    "er-pulse-rocket",
    "er-work-suit",
    "er-mobility-armor",
    "er-engineering-exosuit",
    "er-research-card",
    "er-tech-control",
]

STATIC_MISC_ASSETS: dict[str, dict[str, Any]] = {
    "ground-victory": {
        "filename": "__engineering-revolution__/graphics/ground-victory.png",
        "rel_path": "graphics/ground-victory.png",
        "width": 400,
        "height": 600,
        "mode": "RGBA",
    },
    "thumbnail": {
        "filename": "__engineering-revolution__/thumbnail.png",
        "rel_path": "thumbnail.png",
        "width": 144,
        "height": 144,
        "mode": "RGB",
    },
}

# Procedurally rendered 3D orthographic 8-way optical entities & 3-layer beam sprites
# generated by tools/art/build_optics_sprites.py.
STATIC_ENTITIES: list[tuple[str, str, int, int]] = [
    ("er-solar-heliostat", "optics", 2, 2),
    ("er-optical-shutter", "optics", 1, 1),
    ("er-underground-optics", "optics", 1, 1),
    ("er-sensor-bridge", "control", 1, 1),
    ("er-analog-gauge", "control", 1, 1),
    ("er-signal-filter", "control", 1, 1),
    ("er-signal-delay", "control", 1, 1),
    ("er-signal-timer", "control", 1, 1),
    ("er-pulse-counter", "control", 1, 1),
    ("er-memory-latch", "control", 1, 1),
    ("er-hysteresis-switch", "control", 1, 1),
    ("er-signal-selector", "control", 1, 2),
    ("er-step-sequencer", "control", 2, 2),
    ("er-prism-tower", "optics", 2, 2),
    ("er-fire-control-center", "control", 3, 3),
    ("er-rocket-assembly-bay", "endgame", 5, 5),
    ("er-propellant-umbilical", "endgame", 3, 3),
    ("er-launch-control-station", "endgame", 3, 3),
]

OPTICS_8WAY_VARIATION_ENTITIES: list[tuple[str, int, int]] = [
    ("er-optical-mirror", 64, 64),
    ("er-beam-splitter", 64, 64),
    ("er-beam-combiner", 64, 64),
    ("er-focusing-lens", 128, 128),
    ("er-solar-heliostat", 128, 128),
    ("er-underground-optics", 64, 64),
    ("er-prism-tower", 128, 128),
]


def build_static_sprites_manifest() -> dict[str, dict[str, Any]]:
    sprites: dict[str, dict[str, Any]] = {}
    for ent_id, w, h in OPTICS_8WAY_VARIATION_ENTITIES:
        for v in range(8):
            stem = f"{ent_id}-v{v}"
            sprites[stem] = {
                "filename": f"__engineering-revolution__/graphics/entity/{stem}.png",
                "rel_path": f"graphics/entity/{stem}.png",
                "width": w,
                "height": h,
                "is_shadow": False,
            }
            sh_stem = f"{stem}-shadow"
            sprites[sh_stem] = {
                "filename": f"__engineering-revolution__/graphics/entity/{sh_stem}.png",
                "rel_path": f"graphics/entity/{sh_stem}.png",
                "width": w,
                "height": h,
                "is_shadow": True,
            }

    for stem, w, h in (
        ("er-focusing-lens-base", 128, 128),
        ("er-optical-shutter-closed", 64, 64),
        ("er-fire-control-center-off", 192, 192),
        ("er-mechanical-turret-base", 128, 128),
    ):
        sprites[stem] = {
            "filename": f"__engineering-revolution__/graphics/entity/{stem}.png",
            "rel_path": f"graphics/entity/{stem}.png",
            "width": w,
            "height": h,
            "is_shadow": False,
        }
        sh_stem = f"{stem}-shadow"
        sprites[sh_stem] = {
            "filename": f"__engineering-revolution__/graphics/entity/{sh_stem}.png",
            "rel_path": f"graphics/entity/{sh_stem}.png",
            "width": w,
            "height": h,
            "is_shadow": True,
        }

    for stem, w, h in (
        ("er-optic-beam-halo", 64, 64),
        ("er-optic-beam-core", 64, 1024),
        ("er-optic-beam-flare", 512, 512),
        ("er-step-sequencer-cam", 512, 512),
        ("er-fire-control-center-director", 768, 768),
    ):
        sprites[stem] = {
            "filename": f"__engineering-revolution__/graphics/entity/{stem}.png",
            "rel_path": f"graphics/entity/{stem}.png",
            "width": w,
            "height": h,
            "is_shadow": False,
        }

    for v in range(16):
        stem = f"er-analog-gauge-v{v}"
        sprites[stem] = {
            "filename": f"__engineering-revolution__/graphics/entity/{stem}.png",
            "rel_path": f"graphics/entity/{stem}.png",
            "width": 64,
            "height": 64,
            "is_shadow": False,
        }
        sh_stem = f"{stem}-shadow"
        sprites[sh_stem] = {
            "filename": f"__engineering-revolution__/graphics/entity/{sh_stem}.png",
            "rel_path": f"graphics/entity/{sh_stem}.png",
            "width": 64,
            "height": 64,
            "is_shadow": True,
        }
    sprites.update(icon_manifest.generated())
    return sprites


# ---------------------------------------------------------------------------
# Image Extraction, Background Removal Fallback & Quadrant Slicing
# ---------------------------------------------------------------------------

_SHEET_CACHE: dict[str, tuple[np.ndarray, int, int]] = {}


def _ensure_transparent_background(arr: np.ndarray) -> np.ndarray:
    """
    Clean alpha dust (< 14 -> 0). If an image ever came back without genuine transparency
    (corners opaque), flood-fill remove uniform background from borders as a safety net.
    """
    out = arr.copy()
    alpha = out[:, :, 3]

    # Check 4 corners
    h, w = alpha.shape
    corner_alphas = [int(alpha[0, 0]), int(alpha[0, w - 1]), int(alpha[h - 1, 0]), int(alpha[h - 1, w - 1])]
    if min(corner_alphas) > 240 and (alpha == 0).mean() < 0.02:
        # Safety net: border flood-fill color keying
        bg_rgb = np.median(
            np.vstack([out[0, :, :3], out[h - 1, :, :3], out[:, 0, :3], out[:, w - 1, :3]]),
            axis=0,
        )
        diff = np.linalg.norm(out[:, :, :3].astype(np.float32) - bg_rgb.astype(np.float32), axis=2)
        visited = np.zeros((h, w), dtype=bool)
        q: deque[tuple[int, int]] = deque()
        for x in range(w):
            if diff[0, x] < 28:
                visited[0, x] = True
                q.append((0, x))
            if diff[h - 1, x] < 28:
                visited[h - 1, x] = True
                q.append((h - 1, x))
        for y in range(h):
            if diff[y, 0] < 28 and not visited[y, 0]:
                visited[y, 0] = True
                q.append((y, 0))
            if diff[y, w - 1] < 28 and not visited[y, w - 1]:
                visited[y, w - 1] = True
                q.append((y, w - 1))
        while q:
            cy, cx = q.popleft()
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and diff[ny, nx] < 28:
                    visited[ny, nx] = True
                    q.append((ny, nx))
        out[:, :, 3] = np.where(visited, 0, out[:, :, 3])
        alpha = out[:, :, 3]

    # Zero very faint alpha haze and zero RGB on fully transparent pixels
    low_mask = alpha < 14
    out[low_mask] = 0
    return out


def _find_gutter_split(profile_1d: np.ndarray) -> int:
    """Find optimal split coordinate near midpoint [0.35*N .. 0.65*N] minimizing opaque density."""
    n = len(profile_1d)
    lo = int(n * 0.35)
    hi = int(n * 0.65)
    # Smooth with a 9-px box window so we pick the center of wide zero-alpha valleys
    kernel = np.ones(9, dtype=np.float32) / 9.0
    smoothed = np.convolve(profile_1d.astype(np.float32), kernel, mode="same")
    mid = n * 0.5
    best_idx = int(mid)
    best_score = float("inf")
    for idx in range(lo, hi):
        # Primary: alpha density; secondary tiny tie-breaker: closeness to exact center
        score = float(smoothed[idx]) + 0.002 * abs(idx - mid)
        if score < best_score:
            best_score = score
            best_idx = idx
    return best_idx


def load_sheet(filename: str) -> tuple[np.ndarray, int, int]:
    if filename in _SHEET_CACHE:
        return _SHEET_CACHE[filename]
    path = RAW_DIR / filename
    if not path.exists():
        raise FileNotFoundError(f"Missing raw Magpie art sheet: {path}")
    im = Image.open(path).convert("RGBA")
    arr = _ensure_transparent_background(np.array(im))
    mask = (arr[:, :, 3] > 16).astype(np.int32)
    split_x = _find_gutter_split(mask.sum(axis=0))
    split_y = _find_gutter_split(mask.sum(axis=1))
    _SHEET_CACHE[filename] = (arr, split_x, split_y)
    return arr, split_x, split_y


def _clean_disconnected_specks(quad: np.ndarray) -> np.ndarray:
    """
    Remove small disconnected alpha fragments (e.g. stray dust or 2px neighbor bleed at quadrant edge)
    while preserving any legitimate nearby details belonging to the subject.
    Uses a 4x downsampled dilated mask for instant connected-component grouping.
    """
    h, w, _ = quad.shape
    # Dilate slightly via max-pooling into 4x4 blocks so close parts (within ~8px) stay bridged
    bh = (h + 3) // 4
    bw = (w + 3) // 4
    padded = np.zeros((bh * 4, bw * 4), dtype=bool)
    padded[:h, :w] = quad[:, :, 3] > 18
    coarse = padded.reshape(bh, 4, bw, 4).any(axis=(1, 3))

    # Dilate coarse by 1 block (4px radius -> 8px bridge)
    dil = coarse.copy()
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dy == 0 and dx == 0:
                continue
            y_src = slice(max(0, -dy), bh - max(0, dy))
            x_src = slice(max(0, -dx), bw - max(0, dx))
            y_dst = slice(max(0, dy), bh - max(0, -dy))
            x_dst = slice(max(0, dx), bw - max(0, -dx))
            dil[y_dst, x_dst] |= coarse[y_src, x_src]

    labels = np.zeros((bh, bw), dtype=np.int32)
    comp_areas: dict[int, int] = {}
    comp_touches_cut: dict[int, bool] = {}
    cur_label = 0
    for y in range(bh):
        for x in range(bw):
            if dil[y, x] and labels[y, x] == 0:
                cur_label += 1
                area = 0
                q: deque[tuple[int, int]] = deque([(y, x)])
                labels[y, x] = cur_label
                while q:
                    cy, cx = q.popleft()
                    if coarse[cy, cx]:
                        area += 1
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < bh and 0 <= nx < bw and dil[ny, nx] and labels[ny, nx] == 0:
                            labels[ny, nx] = cur_label
                            q.append((ny, nx))
                comp_areas[cur_label] = area
                comp_touches_cut[cur_label] = False

    if not comp_areas:
        return quad

    max_area = max(comp_areas.values())
    # Keep any component >= 3% of the main body
    keep_labels = {lbl for lbl, area in comp_areas.items() if area >= max(3, int(max_area * 0.03))}
    keep_coarse = np.isin(labels, list(keep_labels))
    keep_full = np.repeat(np.repeat(keep_coarse, 4, axis=0), 4, axis=1)[:h, :w]

    cleaned = quad.copy()
    cleaned[~keep_full] = 0
    return cleaned


def extract_subject_rgba(filename: str, region: str) -> Image.Image:
    """Extract tight-cropped RGBA subject from FULL or TL/TR/BL/BR quadrant."""
    arr, split_x, split_y = load_sheet(filename)
    h, w, _ = arr.shape
    if region == "FULL":
        sub = arr
    elif region == "TL":
        sub = arr[:split_y, :split_x]
    elif region == "TR":
        sub = arr[:split_y, split_x:]
    elif region == "BL":
        sub = arr[split_y:, :split_x]
    elif region == "BR":
        sub = arr[split_y:, split_x:]
    else:
        raise ValueError(f"Unknown region: {region}")

    sub = _clean_disconnected_specks(sub)
    ys, xs = np.where(sub[:, :, 3] > 16)
    if len(xs) == 0 or len(ys) == 0:
        raise RuntimeError(f"Extracted blank region {region} from {filename}!")

    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = sub[y0:y1, x0:x1]
    return Image.fromarray(cropped, mode="RGBA")


# ---------------------------------------------------------------------------
# Premultiplied-Alpha Downsampling, Sharpening, Shadow & Directional Builders
# ---------------------------------------------------------------------------


def resize_premultiplied_rgba(
    src: Image.Image,
    target_w: int,
    target_h: int,
    sharpen_amount: float = 0.35,
) -> Image.Image:
    """Resize RGBA image without dark/white edge halos using premultiplied-alpha Lanczos."""
    arr = np.array(src, dtype=np.float32)
    alpha = arr[:, :, 3:4] / 255.0
    premul_rgb = np.clip(arr[:, :, :3] * alpha, 0.0, 255.0)
    premul_rgba = np.concatenate([premul_rgb, arr[:, :, 3:4]], axis=2).astype(np.uint8)

    im_premul = Image.fromarray(premul_rgba, mode="RGBA")
    im_resized = im_premul.resize((max(1, target_w), max(1, target_h)), resample=Image.Resampling.LANCZOS)

    res = np.array(im_resized, dtype=np.float32)
    a_out = res[:, :, 3:4] / 255.0
    rgb_out = np.where(a_out > 0.02, res[:, :, :3] / np.maximum(a_out, 1e-4), 0.0)
    rgb_out = np.clip(rgb_out, 0.0, 255.0).astype(np.uint8)

    if sharpen_amount > 0 and min(target_w, target_h) >= 32:
        rgb_img = Image.fromarray(rgb_out, mode="RGB")
        blurred = rgb_img.filter(ImageFilter.GaussianBlur(radius=0.75))
        diff = np.array(rgb_img, dtype=np.float32) - np.array(blurred, dtype=np.float32)
        rgb_out = np.clip(np.array(rgb_img, dtype=np.float32) + sharpen_amount * diff, 0.0, 255.0).astype(np.uint8)

    a_u8 = res[:, :, 3].astype(np.uint8)
    a_u8[a_u8 < 10] = 0
    rgb_out[a_u8 == 0] = 0

    out_rgba = np.dstack([rgb_out, a_u8])
    return Image.fromarray(out_rgba, mode="RGBA")


def compose_on_canvas(
    subject: Image.Image,
    canvas_w: int,
    canvas_h: int,
    fill_ratio: float = 0.93,
    sharpen_amount: float = 0.35,
    add_icon_drop_shadow: bool = False,
) -> Image.Image:
    """Fit subject proportionally inside (canvas_w, canvas_h) with guaranteed transparent border."""
    # Guarantee at least 2px transparent border on every edge so corners always have alpha == 0
    usable_w = min(canvas_w - 4, max(8, int(round(canvas_w * fill_ratio))))
    usable_h = min(canvas_h - 4, max(8, int(round(canvas_h * fill_ratio))))

    sw, sh = subject.size
    scale = min(usable_w / sw, usable_h / sh)
    nw = max(1, min(canvas_w - 4, int(round(sw * scale))))
    nh = max(1, min(canvas_h - 4, int(round(sh * scale))))

    scaled = resize_premultiplied_rgba(subject, nw, nh, sharpen_amount=sharpen_amount)
    canvas = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    # For multi-tile entity sprites (not icons), leave slightly more room on right/bottom for {0,0} ground shadow
    bias_x = -max(1, canvas_w // 48) if (not add_icon_drop_shadow and canvas_w >= 128 and fill_ratio <= 0.94) else 0
    ox = max(2, (canvas_w - nw) // 2 + bias_x)
    oy = (canvas_h - nh) // 2

    if add_icon_drop_shadow:
        alpha_band = scaled.getchannel("A")
        sh_alpha = alpha_band.filter(ImageFilter.GaussianBlur(radius=1.4))
        sh_arr = np.zeros((canvas_h, canvas_w, 4), dtype=np.uint8)
        sa = (np.array(sh_alpha, dtype=np.float32) * 0.48).astype(np.uint8)
        sx = min(canvas_w - nw - 1, ox + 2)
        sy = min(canvas_h - nh - 1, oy + 2)
        sh_arr[sy : sy + nh, sx : sx + nw, 3] = sa
        sh_img = Image.fromarray(sh_arr, mode="RGBA")
        canvas = Image.alpha_composite(canvas, sh_img)

    canvas.alpha_composite(scaled, dest=(ox, oy))

    # Enforce strict alpha == 0 on the 4 corner pixels
    arr = np.array(canvas)
    arr[0, 0] = 0
    arr[0, canvas_w - 1] = 0
    arr[canvas_h - 1, 0] = 0
    arr[canvas_h - 1, canvas_w - 1] = 0
    return Image.fromarray(arr, mode="RGBA")


def build_factorio_shadow(entity_img: Image.Image) -> Image.Image:
    """
    Generate authentic Factorio 2.1 `draw_as_shadow = true` sprite at identical (W, H) dimensions.
    Pure black RGB (0,0,0) with solid interior alpha projected right-and-down from top-left sun,
    fitted cleanly inside (W, H) with soft anti-aliased edge feather and alpha==0 corners.
    """
    w, h = entity_img.size
    alpha = np.array(entity_img.getchannel("A"), dtype=np.float32)
    ys, xs = np.where(alpha > 32)
    if len(xs) == 0:
        raise RuntimeError("Cannot generate shadow from empty entity image")

    y_bottom = float(ys.max())
    # Oblique sunlight projection: higher points (y < y_bottom) project further East (+x) and foreshortened vertically
    src_mask = (alpha > 48).astype(np.uint8)
    proj = np.zeros((h, w), dtype=np.uint8)

    yy, xx = np.nonzero(src_mask)
    height_above_base = np.maximum(0.0, y_bottom - yy.astype(np.float32))
    px = np.round(xx.astype(np.float32) + 0.34 * height_above_base + max(2.0, w * 0.055)).astype(np.int32)
    py = np.round(y_bottom - 0.60 * height_above_base + max(1.0, h * 0.025)).astype(np.int32)

    # Keep inside [2 .. w-3] x [2 .. h-3] without hard border clipping by smoothly rescaling if overhang occurs
    max_px = int(px.max()) if len(px) else 0
    max_py = int(py.max()) if len(py) else 0
    min_px = int(px.min()) if len(px) else 0
    min_py = int(py.min()) if len(py) else 0

    avail_w = w - 6
    avail_h = h - 6
    span_w = max(1, max_px - min_px + 1)
    span_h = max(1, max_py - min_py + 1)
    fit_s = min(1.0, avail_w / span_w, avail_h / span_h)
    if fit_s < 1.0:
        cx_mid = 0.5 * (min_px + max_px)
        cy_mid = 0.5 * (min_py + max_py)
        px = np.round((px - cx_mid) * fit_s + w * 0.52).astype(np.int32)
        py = np.round((py - cy_mid) * fit_s + h * 0.54).astype(np.int32)
    else:
        if max_px > w - 3:
            px -= max_px - (w - 3)
        if min_px < 3:
            px += 3 - min_px
        if max_py > h - 3:
            py -= max_py - (h - 3)
        if min_py < 3:
            py += 3 - min_py

    valid = (px >= 2) & (px < w - 2) & (py >= 2) & (py < h - 2)
    proj[py[valid], px[valid]] = 255

    # Morphological dilation/closing + Gaussian feather matching Factorio reactor-shadow.png
    sh_pil = Image.fromarray(proj, mode="L")
    sh_pil = sh_pil.filter(ImageFilter.MaxFilter(size=3))
    blur_r = 1.2 if min(w, h) <= 64 else 1.8
    sh_pil = sh_pil.filter(ImageFilter.GaussianBlur(radius=blur_r))

    sh_a = np.array(sh_pil, dtype=np.float32)
    # Boost interior solidity to 255 while keeping smooth feathered perimeter (Factorio draw_as_shadow convention)
    sh_a = np.clip(sh_a * 1.45, 0.0, 255.0).astype(np.uint8)
    sh_a[sh_a < 12] = 0
    sh_a[0, :] = 0
    sh_a[-1, :] = 0
    sh_a[:, 0] = 0
    sh_a[:, -1] = 0

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, 3] = sh_a
    return Image.fromarray(rgba, mode="RGBA")


def directional_ids() -> set[str]:
    # Match the same registry that selects Sprite4Way during Factorio's data stage.
    lua = (REPO_ROOT / "mod/prototypes/sounds_and_sprites.lua").read_text(encoding="utf-8")
    ids = set(re.findall(r'\["(er-[\w-]+)"\]\s*=\s*\{[^}]*directional\s*=\s*true', lua))
    known_entities = {row[0] for row in ENTITIES} | {row[0] for row in STATIC_ENTITIES}
    if not ids or not ids <= known_entities:
        raise ValueError("Check M.ENTITY_SPECS directional flags")
    return ids


def compose_ports(manifest: dict[str, Any]) -> None:
    directional = directional_ids()
    for name, rec in manifest["entities"].items():
        rec["directions"] = None
        if name not in directional:
            continue
        rec["directions"] = {}
        for direction in "nesw":
            w, h = rec["width"], rec["height"]
            if direction in "ew":
                w, h = h, w
            stem = f"__engineering-revolution__/graphics/entity/{name}-{direction}"
            rec["directions"][direction] = {
                "filename": stem + ".png", "shadow_filename": stem + "-shadow.png",
                "width": w, "height": h, "scale": HR_SCALE, "shift": [0.0, 0.0],
            }
    subprocess.run(["node", "tools/compose_ports.mjs"], cwd=REPO_ROOT,
                   input=json.dumps(manifest["entities"]), text=True, check=True)
    manifest.pop("effects", None)
    validate_all(manifest)
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")


def validate_png(
    path: Path,
    expected_w: int,
    expected_h: int,
    min_opaque_ratio: float = 0.08,
    min_transparent_ratio: float = 0.05,
    max_center_offset_ratio: float = 0.25,
) -> dict[str, Any]:
    if not path.exists():
        raise AssertionError(f"Missing output file: {path}")
    with Image.open(path) as verify_im:
        verify_im.verify()
    with Image.open(path) as im:
        if im.mode != "RGBA":
            raise AssertionError(f"{path.name}: expected mode RGBA, got {im.mode}")
        w, h = im.size
        if (w, h) != (expected_w, expected_h):
            raise AssertionError(f"{path.name}: expected size {(expected_w, expected_h)}, got {(w, h)}")
        arr = np.array(im)

    alpha = arr[:, :, 3]
    opaque_mask = alpha > 16
    opaque_ratio = float(opaque_mask.mean())
    transparent_ratio = float((alpha == 0).mean())

    if opaque_ratio < min_opaque_ratio:
        raise AssertionError(f"{path.name}: too empty! opaque_ratio={opaque_ratio:.3f} < {min_opaque_ratio}")
    if transparent_ratio < min_transparent_ratio:
        raise AssertionError(f"{path.name}: opaque box detected! transparent_ratio={transparent_ratio:.3f} < {min_transparent_ratio}")

    # Corner transparency check
    corners = [int(alpha[0, 0]), int(alpha[0, w - 1]), int(alpha[h - 1, 0]), int(alpha[h - 1, w - 1])]
    if any(c != 0 for c in corners):
        raise AssertionError(f"{path.name}: non-transparent corner pixels {corners}")

    # Alpha center-of-mass check
    ys, xs = np.nonzero(opaque_mask)
    weights = alpha[ys, xs].astype(np.float64)
    cx = float(np.average(xs, weights=weights))
    cy = float(np.average(ys, weights=weights))
    dx_ratio = abs(cx - (w - 1) * 0.5) / w
    dy_ratio = abs(cy - (h - 1) * 0.5) / h
    if dx_ratio > max_center_offset_ratio or dy_ratio > max_center_offset_ratio:
        raise AssertionError(
            f"{path.name}: off-center! CoM=({cx:.1f},{cy:.1f}) in ({w},{h}), offset=({dx_ratio:.2f},{dy_ratio:.2f})"
        )

    return {
        "width": w,
        "height": h,
        "opaque_ratio": round(opaque_ratio, 4),
        "transparent_ratio": round(transparent_ratio, 4),
    }


def build_all() -> dict[str, Any]:
    for d in (ENTITY_DIR, ICONS_DIR, TECH_DIR):
        d.mkdir(parents=True, exist_ok=True)

    manifest: dict[str, Any] = {
        "mod": "engineering-revolution",
        "factorio_version": "2.1.28",
        "px_per_tile": PX_PER_TILE,
        "default_scale": HR_SCALE,
        "default_shift": [0.0, 0.0],
        "entities": {},
        "icons": {},
        "technologies": {},
    }

    # 1. Entity bodies, shadows, directional variants and inventory icons
    print(f"Building {len(ENTITIES)} canonical entities, shadows, directional variants, and entity icons...")
    for entity_id, domain, tile_w, tile_h, src_file, region, fill_ratio in ENTITIES:
        raw_subj = extract_subject_rgba(src_file, region)
        eff_fill = min(fill_ratio, 0.90) if min(tile_w, tile_h) >= 2 else fill_ratio
        out_w = tile_w * PX_PER_TILE
        out_h = tile_h * PX_PER_TILE

        entity_img = compose_on_canvas(raw_subj, out_w, out_h, fill_ratio=eff_fill, sharpen_amount=0.35)
        entity_path = ENTITY_DIR / f"{entity_id}.png"
        entity_img.save(entity_path, optimize=True)

        shadow_img = build_factorio_shadow(entity_img)
        shadow_path = ENTITY_DIR / f"{entity_id}-shadow.png"
        shadow_img.save(shadow_path, optimize=True)

        # Matching 64x64 inventory/entity icon
        icon_img = compose_on_canvas(
            raw_subj, 64, 64, fill_ratio=0.88, sharpen_amount=0.40, add_icon_drop_shadow=True
        )
        icon_path = ICONS_DIR / f"{entity_id}.png"
        icon_img.save(icon_path, optimize=True)

        manifest["entities"][entity_id] = {
            "domain": domain,
            "tile_w": tile_w,
            "tile_h": tile_h,
            "width": out_w,
            "height": out_h,
            "scale": HR_SCALE,
            "shift": [0.0, 0.0],
            "filename": f"__engineering-revolution__/graphics/entity/{entity_id}.png",
            "shadow": {
                "filename": f"__engineering-revolution__/graphics/entity/{entity_id}-shadow.png",
                "width": out_w,
                "height": out_h,
                "scale": HR_SCALE,
                "shift": [0.2, 0.1],
                "draw_as_shadow": True,
            },
            "icon": f"__engineering-revolution__/graphics/icons/{entity_id}.png",
            "icon_size": 64,
            "directions": None,
        }
        manifest["icons"][entity_id] = {
            "kind": "entity",
            "filename": f"__engineering-revolution__/graphics/icons/{entity_id}.png",
            "icon_size": 64,
            "width": 64,
            "height": 64,
        }

    # 2. Item and fluid icons (64x64)
    print(f"Building {len(ITEMS_AND_FLUIDS)} custom item & fluid 64x64 icons...")
    for icon_id, kind, src_file, region in ITEMS_AND_FLUIDS:
        icon_path = ICONS_DIR / f"{icon_id}.png"
        # These hand-authored icons supersede the original fluid sheet.
        if icon_id not in {"er-molten-iron", "er-molten-copper", "er-molten-steel"}:
            raw_subj = extract_subject_rgba(src_file, region)
            icon_img = compose_on_canvas(
                raw_subj, 64, 64, fill_ratio=0.90, sharpen_amount=0.40, add_icon_drop_shadow=True
            )
            icon_img.save(icon_path, optimize=True)
        manifest["icons"][icon_id] = {
            "kind": kind,
            "filename": f"__engineering-revolution__/graphics/icons/{icon_id}.png",
            "icon_size": 64,
            "width": 64,
            "height": 64,
        }

    # 3. Build 11 Domain Technology 256x256 Icons
    print(f"Building {len(TECH_ICONS)} domain technology 256x256 icons...")
    for tech_id, src_file, region in TECH_ICONS:
        raw_subj = extract_subject_rgba(src_file, region)
        tech_img = compose_on_canvas(
            raw_subj, 256, 256, fill_ratio=0.92, sharpen_amount=0.30, add_icon_drop_shadow=False
        )
        tech_path = TECH_DIR / f"{tech_id}.png"
        tech_img.save(tech_path, optimize=True)
        manifest["technologies"][tech_id] = {
            "filename": f"__engineering-revolution__/graphics/technology/{tech_id}.png",
            "icon_size": 256,
            "width": 256,
            "height": 256,
        }

    # 4. Register tracked hand-authored defense, armor, and research-card icons/technologies + misc PNGs
    for icon_id, kind in STATIC_ICONS:
        manifest["icons"][icon_id] = {
            "kind": kind,
            "filename": f"__engineering-revolution__/graphics/icons/{icon_id}.png",
            "icon_size": 64,
            "width": 64,
            "height": 64,
        }
    for tech_id in STATIC_TECH_ICONS:
        manifest["technologies"][tech_id] = {
            "filename": f"__engineering-revolution__/graphics/technology/{tech_id}.png",
            "icon_size": 256,
            "width": 256,
            "height": 256,
        }

    # 5. Register procedural 3D orthographic 8-way optical, 10 control & aerospace launch complex entities
    subprocess.run([sys.executable, "tools/art/build_optics_sprites.py"], cwd=REPO_ROOT, check=True)
    subprocess.run([sys.executable, "tools/art/build_control_sprites.py"], cwd=REPO_ROOT, check=True)
    subprocess.run([sys.executable, "tools/art/build_defense_sprites.py"], cwd=REPO_ROOT, check=True)
    subprocess.run([sys.executable, "tools/art/build_aerospace_sprites.py"], cwd=REPO_ROOT, check=True)
    for entity_id, domain, tile_w, tile_h in STATIC_ENTITIES:
        out_w = tile_w * PX_PER_TILE
        out_h = tile_h * PX_PER_TILE
        manifest["entities"][entity_id] = {
            "domain": domain,
            "tile_w": tile_w,
            "tile_h": tile_h,
            "width": out_w,
            "height": out_h,
            "scale": HR_SCALE,
            "shift": [0.0, 0.0],
            "filename": f"__engineering-revolution__/graphics/entity/{entity_id}.png",
            "shadow": {
                "filename": f"__engineering-revolution__/graphics/entity/{entity_id}-shadow.png",
                "width": out_w,
                "height": out_h,
                "scale": HR_SCALE,
                "shift": [0.2, 0.1],
                "draw_as_shadow": True,
            },
            "icon": f"__engineering-revolution__/graphics/icons/{entity_id}.png",
            "icon_size": 64,
            "directions": None,
        }
        manifest["icons"][entity_id] = {
            "kind": "entity",
            "filename": f"__engineering-revolution__/graphics/icons/{entity_id}.png",
            "icon_size": 64,
            "width": 64,
            "height": 64,
        }
    manifest["sprites"] = build_static_sprites_manifest()
    manifest["misc"] = dict(STATIC_MISC_ASSETS)
    if MANIFEST_PATH.is_file():
        prev = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        for section in ("icons", "technologies", "misc"):
            for k, v in (prev.get(section) or {}).items():
                manifest[section].setdefault(k, v)
    # Re-apply directional/icon manifest metadata for control & aerospace entities
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    subprocess.run([sys.executable, "tools/art/build_control_sprites.py"], cwd=REPO_ROOT, check=True)
    subprocess.run([sys.executable, "tools/art/build_aerospace_sprites.py"], cwd=REPO_ROOT, check=True)
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))

    return manifest


# Edge tiles containing a visible connector or heading mark. Each tuple starts
# at the north side and walks clockwise around a north-facing machine.
EDGE_TILES = {
    "clutch": (1, 1, 1, 1),
    "beam-combiner": (1, 1, 1, 1),
    "beam-splitter": (1, 1, 1, 1),
    "blower": (3, 3, 3, 3),
    "electric-fan": (3, 0, 0, 0),
    "rolling-mill": (2, 2, 0, 2),
    "heat-boiler": (2, 2, 2, 1),
    "heat-exchanger": (0, 5, 0, 5),
    "particle-injector": (2, 0, 0, 0),
    "laser-emitter": (2, 0, 0, 0),
    **dict.fromkeys(("mechanical-assembler", "mechanical-drill", "generator",
                     "electric-motor", "flywheel"), (0, 2, 0, 2)),
    **dict.fromkeys(("waterwheel", "steam-engine", "bending-magnet",
                     "beam-extractor"), (2, 2, 2, 2)),
}


def validate_edges(entity_id: str, direction: str = "") -> None:
    expected = EDGE_TILES.get(entity_id.removeprefix("er-"))
    if not expected:
        return
    path = ENTITY_DIR / (entity_id + (f"-{direction}" if direction else "") + ".png")
    with Image.open(path) as im:
        alpha = np.asarray(im)[:, :, 3]
    # Read each edge in clockwise order. Bit 0 represents the first tile.
    turn = "nesw".index(direction) if direction else 0
    for edge, mask in enumerate(expected):
        strip = np.rot90(alpha, (edge + turn) % 4)[:6]
        tiles = np.split(strip, strip.shape[1] // PX_PER_TILE, axis=1)
        observed = sum(1 << i for i, tile in enumerate(tiles) if (tile > 80).sum() >= 4)
        if observed != mask:
            raise AssertionError(f"{path.name}: edge {edge} expected mask {mask}, got {observed}")


def validate_full_bleed_png(
    path: Path,
    expected_w: int,
    expected_h: int,
    expected_mode: str,
    min_opaque: float = 0.50,
) -> None:
    if not path.exists():
        raise AssertionError(f"Missing shipping PNG: {path}")
    with Image.open(path) as verify_im:
        verify_im.verify()
    with Image.open(path) as im:
        if im.mode != expected_mode:
            raise AssertionError(f"{path.name}: expected mode {expected_mode}, got {im.mode}")
        if im.size != (expected_w, expected_h):
            raise AssertionError(f"{path.name}: expected size {(expected_w, expected_h)}, got {im.size}")
        arr = np.array(im.convert("RGBA"))
    if float((arr[:, :, 3] > 16).mean()) < min_opaque:
        raise AssertionError(f"{path.name}: unexpected blank asset (opaque ratio below {min_opaque})")


def validate_all(manifest: dict[str, Any]) -> int:
    icon_manifest.verify(manifest["sprites"])
    checked = 0
    validated_paths: set[Path] = set()
    directional = directional_ids()

    for entity_id, rec in manifest["entities"].items():
        w, h = rec["width"], rec["height"]
        # Thin 1x1 linear shafts can naturally occupy ~12-18% of 64x64
        min_op = 0.08 if (rec["tile_w"] == 1 and rec["tile_h"] == 1) else 0.15
        ent_path = (ENTITY_DIR / f"{entity_id}.png").resolve()
        validate_png(ent_path, w, h, min_opaque_ratio=min_op)
        validated_paths.add(ent_path)
        checked += 1

        sh_path = (ENTITY_DIR / f"{entity_id}-shadow.png").resolve()
        validate_png(
            sh_path,
            w,
            h,
            min_opaque_ratio=min_op * 0.6,
            max_center_offset_ratio=0.32,
        )
        validated_paths.add(sh_path)
        checked += 1

        expected = set("nesw") if entity_id in directional else set()
        if set(rec.get("directions") or {}) != expected:
            raise AssertionError(f"{entity_id}: directional sprites disagree with Lua registry")
        if not expected:
            validate_edges(entity_id)
        else:
            for d_key, d_rec in rec["directions"].items():
                validate_edges(entity_id, d_key)
                dw, dh = d_rec["width"], d_rec["height"]
                d_path = (ENTITY_DIR / f"{entity_id}-{d_key}.png").resolve()
                ds_path = (ENTITY_DIR / f"{entity_id}-{d_key}-shadow.png").resolve()
                validate_png(d_path, dw, dh, min_opaque_ratio=min_op)
                validate_png(
                    ds_path,
                    dw,
                    dh,
                    min_opaque_ratio=min_op * 0.6,
                    max_center_offset_ratio=0.32,
                )
                validated_paths.add(d_path)
                validated_paths.add(ds_path)
                checked += 2

    for icon_id, rec in manifest["icons"].items():
        icon_path = (ICONS_DIR / f"{icon_id}.png").resolve()
        validate_png(icon_path, rec["width"], rec["height"], min_opaque_ratio=0.08)
        validated_paths.add(icon_path)
        checked += 1

    for tech_id, rec in manifest["technologies"].items():
        tech_path = (TECH_DIR / f"{tech_id}.png").resolve()
        validate_png(tech_path, rec["width"], rec["height"], min_opaque_ratio=0.15)
        validated_paths.add(tech_path)
        checked += 1

    mod_dir = (REPO_ROOT / "mod").resolve()
    for sprite_id, rec in (manifest.get("sprites") or {}).items():
        sprite_path = (mod_dir / rec["rel_path"]).resolve()
        is_sh = bool(rec.get("is_shadow"))
        validate_png(
            sprite_path,
            rec["width"],
            rec["height"],
            min_opaque_ratio=0.05 if is_sh else 0.08,
            max_center_offset_ratio=0.32 if is_sh else 0.25,
        )
        validated_paths.add(sprite_path)
        checked += 1

    for misc_id, rec in (manifest.get("misc") or {}).items():
        misc_path = (mod_dir / rec["rel_path"]).resolve()
        validate_full_bleed_png(
            misc_path,
            rec["width"],
            rec["height"],
            rec.get("mode", "RGBA"),
            min_opaque=float(rec.get("min_opaque_ratio", 0.50)),
        )
        validated_paths.add(misc_path)
        checked += 1

    pilot_checked, pilot_paths = validate_pilot_manifest()
    # The workshop atlas is authoritative for the new animated machines.
    # The old pilot remains a separate reference for the offline art tools.
    sys.path.insert(0, str(REPO_ROOT / "tools" / "art" / "blender"))
    from pack_works import validate as validate_works
    workshop = validate_works()
    all_validated = validated_paths | pilot_paths | workshop

    shipping_pngs = {p.resolve() for p in mod_dir.rglob("*.png")}
    untracked = sorted(p.relative_to(mod_dir).as_posix() for p in (shipping_pngs - all_validated))
    if untracked:
        raise AssertionError(
            f"Un-manifested shipping PNGs found under mod/ ({len(untracked)}): {', '.join(untracked)}"
        )

    print(
        f"[PASS] Validated {checked} manifest PNGs + {pilot_checked} pilot PNGs + {len(workshop)} workshop PNGs "
        f"(100% of {len(shipping_pngs)} shipping PNGs)"
    )
    return checked + pilot_checked + len(workshop)


PILOT_DIR = GRAPHICS_DIR / "pilot"
PILOT_MANIFEST_PATH = PILOT_DIR / "pilot_manifest.json"


def _find_blender_executable() -> str:
    env_bin = os.environ.get("BLENDER_BIN")
    if env_bin:
        return env_bin
    which_bin = shutil.which("blender")
    if which_bin:
        return which_bin
    prog_files = os.environ.get("ProgramFiles")
    if prog_files:
        candidate = Path(prog_files) / "Blender Foundation" / "Blender 5.2" / "blender.exe"
        if candidate.is_file():
            return str(candidate)
    raise FileNotFoundError("Blender 5.2+ not found on PATH (set BLENDER_BIN)")


def resolve_mod_path(mod_uri: str) -> Path:
    prefix = "__engineering-revolution__/"
    if not mod_uri.startswith(prefix):
        raise AssertionError(f"Unexpected mod asset URI: {mod_uri}")
    return REPO_ROOT / "mod" / mod_uri[len(prefix) :]


def validate_pilot_manifest() -> tuple[int, set[Path]]:
    """
    Re-verify all shipped Blender 5.2 real-motion pilot sheets, shadows, icons, and QA invariants
    directly from disk PNGs (sheet layout math, per-frame active loop closure, stationary chassis drift,
    and 80-port `SHAFT_Z`-band seam continuity across all 6 entities and rotations).
    """
    if not PILOT_MANIFEST_PATH.exists():
        return 0, set()

    blender_tools_dir = REPO_ROOT / "tools" / "art" / "blender"
    if str(blender_tools_dir) not in sys.path:
        sys.path.insert(0, str(blender_tools_dir))
    from build_pilot_assets import load_shipped_pilot_cache, qa_verify_shaft_seams
    from pack_atlas import qa_verify_animation_frames

    pilot = json.loads(PILOT_MANIFEST_PATH.read_text(encoding="utf-8"))
    top_line_len = int(pilot.get("line_length", 8))

    checked = 0
    pilot_paths: set[Path] = set()

    def _check_pilot_png(uri: str, w: int, h: int, min_op: float, max_off: float = 0.25) -> Path:
        nonlocal checked
        p = resolve_mod_path(uri).resolve()
        validate_png(p, w, h, min_opaque_ratio=min_op, max_center_offset_ratio=max_off)
        pilot_paths.add(p)
        checked += 1
        return p

    cache = load_shipped_pilot_cache(PILOT_MANIFEST_PATH)

    for ent_id, rec in pilot["entities"].items():
        fw, fh = rec["frame_size"]
        if ent_id == "er-shaft":
            masks = rec.get("masks") or {}
            if len(masks) != 16:
                raise AssertionError(f"er-shaft expected 16 masks, got {len(masks)}")
            for m_key, m_rec in masks.items():
                fc = int(m_rec["frame_count"])
                ll = int(m_rec["line_length"])
                cols = min(fc, top_line_len)
                rows = (fc + cols - 1) // cols
                if ll != cols or fc != cols * rows or m_rec["sheet_size"] != [cols * fw, rows * fh]:
                    raise AssertionError(f"er-shaft mask {m_key}: inconsistent sheet layout {m_rec}")
                rec_op = float((m_rec.get("qa") or {}).get("opaque_ratio_avg", 0.015))
                _check_pilot_png(m_rec["base"], fw, fh, 0.015, 0.36)
                _check_pilot_png(m_rec["base_shadow"], fw, fh, 0.008, 0.44)
                _check_pilot_png(m_rec["rotor_sheet"], cols * fw, rows * fh, max(0.01, rec_op * 0.78), 0.45)
                m_idx = int(m_key)
                qa_verify_animation_frames(
                    f"er-shaft-m{m_idx:02d}",
                    cache["shaft_anim"][m_idx],
                    min_motion_mad=0.04,
                    base_im=cache["shaft_base"][m_idx],
                )
        else:
            fc = int(rec["frame_count"])
            ll = int(rec["line_length"])
            cols = min(fc, top_line_len)
            rows = (fc + cols - 1) // cols
            if ll != cols or fc != cols * rows:
                raise AssertionError(f"{ent_id}: inconsistent frame_count={fc} / line_length={ll}")
            dirs = rec.get("directions") or {}
            if set(dirs.keys()) != set("nesw"):
                raise AssertionError(f"{ent_id}: expected nesw directions, got {list(dirs.keys())}")
            min_mad = 0.06 if ent_id == "er-gearbox" else 0.08
            for d_key, d_rec in dirs.items():
                if d_rec["sheet_size"] != [cols * fw, rows * fh]:
                    raise AssertionError(f"{ent_id}-{d_key}: expected sheet_size {[cols * fw, rows * fh]}, got {d_rec['sheet_size']}")
                rec_op = float((d_rec.get("qa") or {}).get("opaque_ratio_avg", 0.025))
                _check_pilot_png(d_rec["base"], fw, fh, 0.06, 0.35)
                _check_pilot_png(d_rec["base_shadow"], fw, fh, 0.04, 0.44)
                _check_pilot_png(d_rec["anim_sheet"], cols * fw, rows * fh, max(0.015, rec_op * 0.78), 0.45)
                if d_rec.get("anim_shadow_sheet"):
                    _check_pilot_png(d_rec["anim_shadow_sheet"], cols * fw, rows * fh, 0.008, 0.48)
                qa_verify_animation_frames(
                    f"{ent_id}-{d_key}",
                    cache[ent_id][d_key]["anim"],
                    min_motion_mad=min_mad,
                    base_im=cache[ent_id][d_key]["base"],
                )

    for icon_id, icon_uri in (pilot.get("icons") or {}).items():
        _check_pilot_png(icon_uri, 64, 64, 0.08)

    live_seams = qa_verify_shaft_seams(cache)
    qa_sum = pilot.get("qa_summary") or {}
    if live_seams["seam_gap_px"] != 0 or qa_sum.get("seam_gap_px") != 0:
        raise AssertionError(f"Pilot seam QA failed: live={live_seams}, manifest={qa_sum}")
    if qa_sum.get("static_chassis_drift_px") != 0.0 or qa_sum.get("perimeter_clipping_failures") != 0:
        raise AssertionError(f"Pilot drift/clipping QA failed: {qa_sum}")

    print(
        f"[PASS] Validated {checked} Blender 5.2 real-motion pilot PNGs & "
        f"{live_seams['ports_verified']} SHAFT_Z port seams via live disk re-verification"
    )
    return checked, pilot_paths


def build_blender_pilot() -> None:
    blender_bin = _find_blender_executable()
    subprocess.run(
        [
            blender_bin,
            "--background",
            "--factory-startup",
            "--python",
            str(REPO_ROOT / "tools/art/blender/render_pilot.py"),
            "--",
            "--all",
        ],
        cwd=REPO_ROOT,
        check=True,
    )
    subprocess.run(
        [
            sys.executable,
            str(REPO_ROOT / "tools/art/blender/build_pilot_assets.py"),
            "--skip-showcase",
        ],
        cwd=REPO_ROOT,
        check=True,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Build and validate all Engineering Revolution / Megastructures sprites.")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--ports-only", action="store_true", help="Rebuild from tracked sprites and tools/art/bodies (Node 18+, ImageMagick 7).")
    mode.add_argument("--pilot", action="store_true", help="Rebuild deterministic Blender 5.2 3D real-motion pilot sprite sheets.")
    mode.add_argument("--validate-only", action="store_true", help="Only validate existing generated PNGs (including pilot sheets).")
    mode.add_argument("--refresh-icon-manifest", action="store_true",
                      help="Regenerate inventory and research registrations after checking all PNGs.")
    args = parser.parse_args()

    if args.pilot:
        build_blender_pilot()
        validate_pilot_manifest()
        return 0

    if args.validate_only or args.ports_only or args.refresh_icon_manifest:
        with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
            manifest = json.load(f)
        if args.refresh_icon_manifest:
            icon_manifest.refresh(manifest["sprites"])
        if args.validate_only or args.refresh_icon_manifest:
            validate_all(manifest)
            if args.refresh_icon_manifest:
                contents = json.dumps(manifest, indent=2, ensure_ascii=False) + "\n"
                if contents != MANIFEST_PATH.read_text(encoding="utf-8"):
                    MANIFEST_PATH.write_text(contents, encoding="utf-8")
            return 0
    else:
        manifest = build_all()
    compose_ports(manifest)
    return 0


if __name__ == "__main__":
    sys.exit(main())
