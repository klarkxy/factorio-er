#!/usr/bin/env python3
"""
Engineering Revolution (Factorio 2.1.28) — Deterministic Art & Sprite Build Pipeline.

Reads high-resolution transparent Magpie raw sheets from H:\\Temp\\factorio-er\\art-raw\\,
slices quadrants along dynamic zero-alpha gutters, removes stray disconnected specks,
normalizes/downsamples in premultiplied-alpha space with Lanczos + crisp Factorio unsharp mask,
generates oblique top-left-sunlight Factorio ground drop-shadows (<id>-shadow.png),
generates 4-way directional variants (<id>-n/-e/-s/-w.png + shadows),
builds all 59 64x64 icons, 11 256x256 technology icons, and 4 LuaRendering effect sprites,
writes mod/graphics/manifest.json, and runs strict automated RGBA validation on every asset.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import sys
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

REPO_ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = Path(r"H:\Temp\factorio-er\art-raw")
GRAPHICS_DIR = REPO_ROOT / "mod" / "graphics"
ENTITY_DIR = GRAPHICS_DIR / "entity"
ICONS_DIR = GRAPHICS_DIR / "icons"
TECH_DIR = GRAPHICS_DIR / "technology"
EFFECTS_DIR = GRAPHICS_DIR / "effects"
MANIFEST_PATH = GRAPHICS_DIR / "manifest.json"

PX_PER_TILE = 64
HR_SCALE = 0.5

# ---------------------------------------------------------------------------
# Canonical Frozen Asset Registry (50 Entities, 4 Items, 5 Fluids, 11 Techs, 4 Effects)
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
    # Mechanical (10)
    ("er-waterwheel", "mechanical", 3, 3, "sheet_e03_mech_machines.png", "TL", 0.94),
    ("er-mechanical-assembler", "mechanical", 3, 3, "sheet_e03_mech_machines.png", "BL", 0.95),
    ("er-mechanical-drill", "mechanical", 3, 3, "sheet_e03_mech_machines.png", "BR", 0.95),
    ("er-steam-engine", "mechanical", 3, 3, "sheet_e03_mech_machines.png", "TR", 0.95),
    ("er-shaft", "mechanical", 1, 1, "sheet_e04_mech_shafts1.png", "TR", 0.97),
    ("er-shaft-corner", "mechanical", 1, 1, "sheet_e04_mech_shafts1.png", "BL", 0.97),
    ("er-shaft-junction", "mechanical", 1, 1, "sheet_e04_mech_shafts1.png", "BR", 0.97),
    ("er-clutch", "mechanical", 1, 1, "sheet_e05_mech_pneu_small.png", "TL", 0.97),
    ("er-power-splitter", "mechanical", 1, 1, "sheet_e05_mech_pneu_small.png", "TR", 0.97),
    ("er-flywheel", "mechanical", 3, 3, "sheet_e04_mech_shafts1.png", "TL", 0.95),
    # Pneumatic (4)
    ("er-blower", "pneumatic", 2, 2, "sheet_e02_thermal_pneumatic.png", "BL", 0.94),
    ("er-electric-fan", "pneumatic", 2, 2, "sheet_e02_thermal_pneumatic.png", "BR", 0.94),
    ("er-air-duct", "pneumatic", 1, 1, "sheet_e05_mech_pneu_small.png", "BL", 0.97),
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
    ("er-focusing-lens", "optics", 1, 1, "sheet_e09_optics_1x1.png", "BR", 0.92),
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
    # Endgame (1)
    ("er-joint-trial-hub", "endgame", 5, 5, "hero_joint_trial_hub.png", "FULL", 0.94),
]

# Optional pre-rotation on raw subject so default/North orientation matches ARCHITECTURE.md port directions
RAW_PRE_ROTATE_CCW_DEG: dict[str, int] = {
    "er-particle-injector": 90,  # Raw nozzle points East -> rotate 90 CCW so North sprite emits North
    "er-focusing-lens": 90,      # Raw lens faces E-W -> rotate 90 CCW so North/South sprite passes N-S beam
}

# Required directional 4-way variants (+ bonus rotatable machines)
DIRECTIONAL_ENTITIES: dict[str, str] = {
    # Required 11 directional parts
    "er-shaft": "axial_ns",
    "er-shaft-corner": "corner_4way",
    "er-air-duct": "axial_ns",
    "er-blower": "rotate_4way",
    "er-electric-fan": "rotate_4way",
    "er-optical-mirror": "mirror_4way",
    "er-beam-splitter": "rotate_4way",
    "er-beam-combiner": "rotate_4way",
    "er-focusing-lens": "axial_ns",
    "er-bending-magnet": "rotate_4way",
    "er-waterwheel": "axial_ew",
    # Bonus rotatable entities for Wave 2 flexibility
    "er-clutch": "axial_ns",
    "er-power-splitter": "rotate_4way",
    "er-heat-boiler": "boiler_rect",
    "er-laser-emitter": "rotate_4way",
    "er-accelerator-cavity": "axial_ns",
    "er-particle-injector": "rotate_4way",
    "er-beam-extractor": "rotate_4way",
}

ITEMS_AND_FLUIDS: list[tuple[str, str, str, str]] = [
    # Items (4)
    ("er-precision-frame", "item", "sheet_if1_items.png", "TL"),
    ("er-superconducting-wire", "item", "sheet_if1_items.png", "TR"),
    ("er-high-energy-matrix", "item", "sheet_if1_items.png", "BL"),
    ("er-engineering-data", "item", "sheet_if1_items.png", "BR"),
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


def build_directional_variants(
    raw_subject: Image.Image,
    base_entity_img: Image.Image,
    tile_w: int,
    tile_h: int,
    fill_ratio: float,
    mode: str,
) -> dict[str, Image.Image]:
    """
    Produce N, E, S, W sprite variants at exact expected Factorio orientation dimensions.
    - axial_ns: base is N/S; rotated 90 CW is E/W
    - axial_ew: base is N/S (horizontal axle); rotated 90 CW is E/W (vertical axle)
    - corner_4way: N (N+E), E (E+S), S (S+W), W (W+N via horizontal mirror keeping 3D oblique upright!)
    - mirror_4way / rotate_4way: N=0, E=90 CW, S=180, W=270 CW
    - boiler_rect: N/S are (tile_w*64 x tile_h*64 = 192x128); E/W are (tile_h*64 x tile_w*64 = 128x192)
    """
    w = tile_w * PX_PER_TILE
    h = tile_h * PX_PER_TILE

    if mode == "axial_ns":
        img_n = base_entity_img
        img_s = compose_on_canvas(raw_subject.transpose(Image.Transpose.FLIP_TOP_BOTTOM), w, h, fill_ratio)
        rot_90 = raw_subject.transpose(Image.Transpose.ROTATE_270)
        img_e = compose_on_canvas(rot_90, w, h, fill_ratio)
        img_w = compose_on_canvas(rot_90.transpose(Image.Transpose.FLIP_LEFT_RIGHT), w, h, fill_ratio)
        return {"n": img_n, "e": img_e, "s": img_s, "w": img_w}

    if mode == "axial_ew":
        img_n = base_entity_img
        img_s = compose_on_canvas(raw_subject.transpose(Image.Transpose.FLIP_LEFT_RIGHT), w, h, fill_ratio)
        rot_90 = raw_subject.transpose(Image.Transpose.ROTATE_270)
        img_e = compose_on_canvas(rot_90, w, h, fill_ratio)
        img_w = compose_on_canvas(rot_90.transpose(Image.Transpose.FLIP_TOP_BOTTOM), w, h, fill_ratio)
        return {"n": img_n, "e": img_e, "s": img_s, "w": img_w}

    if mode == "corner_4way":
        img_n = base_entity_img  # N + E
        img_w = compose_on_canvas(raw_subject.transpose(Image.Transpose.FLIP_LEFT_RIGHT), w, h, fill_ratio)  # W + N
        img_e = compose_on_canvas(raw_subject.transpose(Image.Transpose.ROTATE_270), w, h, fill_ratio)  # E + S
        img_s = compose_on_canvas(raw_subject.transpose(Image.Transpose.ROTATE_180), w, h, fill_ratio)  # S + W
        return {"n": img_n, "e": img_e, "s": img_s, "w": img_w}

    if mode == "boiler_rect":
        img_n = base_entity_img  # 192x128
        img_s = compose_on_canvas(raw_subject.transpose(Image.Transpose.FLIP_LEFT_RIGHT), w, h, fill_ratio)  # 192x128
        rot_cw = raw_subject.transpose(Image.Transpose.ROTATE_270)
        img_e = compose_on_canvas(rot_cw, h, w, fill_ratio)  # 128x192
        rot_ccw = raw_subject.transpose(Image.Transpose.ROTATE_90)
        img_w = compose_on_canvas(rot_ccw, h, w, fill_ratio)  # 128x192
        return {"n": img_n, "e": img_e, "s": img_s, "w": img_w}

    # Default rotate_4way / mirror_4way (0, 90 CW, 180, 270 CW)
    img_n = base_entity_img
    img_e = compose_on_canvas(raw_subject.transpose(Image.Transpose.ROTATE_270), w, h, fill_ratio)
    img_s = compose_on_canvas(raw_subject.transpose(Image.Transpose.ROTATE_180), w, h, fill_ratio)
    img_w = compose_on_canvas(raw_subject.transpose(Image.Transpose.ROTATE_90), w, h, fill_ratio)
    return {"n": img_n, "e": img_e, "s": img_s, "w": img_w}


# ---------------------------------------------------------------------------
# Crisp LuaRendering Visual Effects Builders (mod/graphics/effects/*.png)
# ---------------------------------------------------------------------------


def build_effects() -> dict[str, dict[str, Any]]:
    """
    Build all 4 LuaRendering visual feedback overlays in mod/graphics/effects/:
    - er-beam-glow.png (128x64): Coherent laser beam segment (tintable emerald-cyan-white core + soft bloom, alpha==0 corners)
    - er-airflow-chevron.png (64x64): Pneumatic directional wind-stream chevron (sliced from Magpie VFX + crisp symmetry polish)
    - er-particle-pulse.png (64x64): High-energy relativistic particle packet (sliced from Magpie VFX + smooth zero-edge falloff)
    - er-em-field-grid.png (128x128): Electromagnetic field area overlay (Magpie EM grid + crisp holographic boundary)
    """
    EFFECTS_DIR.mkdir(parents=True, exist_ok=True)
    meta: dict[str, dict[str, Any]] = {}

    # 1. er-beam-glow.png (128 x 64)
    bw, bh = 128, 64
    yy, xx = np.mgrid[0:bh, 0:bw].astype(np.float32)
    dy = np.abs(yy - (bh - 1) * 0.5)
    # Taper very slightly at top/bottom edges so top/bottom borders & 4 corners are strictly alpha == 0
    core = np.exp(-(dy**2) / (2.0 * 2.1**2))
    inner = np.exp(-(dy**2) / (2.0 * 6.5**2))
    outer = np.exp(-(dy**2) / (2.0 * 13.0**2))
    shimmer = 0.94 + 0.06 * np.cos(2.0 * math.pi * xx / 32.0)

    r = np.clip((core * 245 + inner * 60) * shimmer, 0, 255)
    g = np.clip((core * 255 + inner * 225 + outer * 90) * shimmer, 0, 255)
    b = np.clip((core * 255 + inner * 240 + outer * 140) * shimmer, 0, 255)
    a = np.clip((core * 250 + inner * 140 + outer * 55) * shimmer, 0, 255)
    # Force top 3 rows and bottom 3 rows to smoothly hit 0 so corners are 100% transparent
    edge_fade_y = np.clip((bh * 0.5 - 2.0 - dy) / 6.0, 0.0, 1.0)
    a = (a * edge_fade_y).astype(np.uint8)
    a[a < 8] = 0
    beam_arr = np.dstack([r.astype(np.uint8), g.astype(np.uint8), b.astype(np.uint8), a])
    beam_arr[a == 0] = 0
    beam_path = EFFECTS_DIR / "er-beam-glow.png"
    Image.fromarray(beam_arr, mode="RGBA").save(beam_path, optimize=True)
    meta["er-beam-glow"] = {"filename": "__engineering-revolution__/graphics/effects/er-beam-glow.png", "width": bw, "height": bh}

    # 2. er-particle-pulse.png (64 x 64) — hybrid Magpie VFX + smooth radial vignette
    vfx_pulse_raw = extract_subject_rgba("sheet_if3_fluid_vfx.png", "TR")
    pulse_img = compose_on_canvas(vfx_pulse_raw, 64, 64, fill_ratio=0.88, sharpen_amount=0.25)
    p_arr = np.array(pulse_img, dtype=np.float32)
    py, px = np.mgrid[0:64, 0:64].astype(np.float32)
    pr = np.hypot(px - 31.5, py - 31.5)
    vignette = np.clip((30.5 - pr) / 5.5, 0.0, 1.0)
    p_arr[:, :, 3] *= vignette
    p_u8 = np.clip(p_arr, 0, 255).astype(np.uint8)
    p_u8[p_u8[:, :, 3] < 8] = 0
    pulse_path = EFFECTS_DIR / "er-particle-pulse.png"
    Image.fromarray(p_u8, mode="RGBA").save(pulse_path, optimize=True)
    meta["er-particle-pulse"] = {"filename": "__engineering-revolution__/graphics/effects/er-particle-pulse.png", "width": 64, "height": 64}

    # 3. er-airflow-chevron.png (64 x 64) — sliced from Magpie sheet_if3_fluid_vfx BL
    vfx_chev_raw = extract_subject_rgba("sheet_if3_fluid_vfx.png", "BL")
    chev_img = compose_on_canvas(vfx_chev_raw, 64, 64, fill_ratio=0.88, sharpen_amount=0.3)
    chev_path = EFFECTS_DIR / "er-airflow-chevron.png"
    chev_img.save(chev_path, optimize=True)
    meta["er-airflow-chevron"] = {"filename": "__engineering-revolution__/graphics/effects/er-airflow-chevron.png", "width": 64, "height": 64}

    # 4. er-em-field-grid.png (128 x 128) — sliced from Magpie sheet_if3_fluid_vfx BR
    vfx_grid_raw = extract_subject_rgba("sheet_if3_fluid_vfx.png", "BR")
    grid_img = compose_on_canvas(vfx_grid_raw, 128, 128, fill_ratio=0.92, sharpen_amount=0.25)
    g_arr = np.array(grid_img, dtype=np.float32)
    # Keep field overlay semi-translucent (max alpha ~190) so entities beneath remain clearly visible
    g_arr[:, :, 3] = np.clip(g_arr[:, :, 3] * 0.78, 0, 200)
    g_u8 = g_arr.astype(np.uint8)
    g_u8[g_u8[:, :, 3] < 8] = 0
    g_u8[0, 0] = g_u8[0, 127] = g_u8[127, 0] = g_u8[127, 127] = 0
    grid_path = EFFECTS_DIR / "er-em-field-grid.png"
    Image.fromarray(g_u8, mode="RGBA").save(grid_path, optimize=True)
    meta["er-em-field-grid"] = {"filename": "__engineering-revolution__/graphics/effects/er-em-field-grid.png", "width": 128, "height": 128}

    return meta


# ---------------------------------------------------------------------------
# Main Build & Strict Automated Validator
# ---------------------------------------------------------------------------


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
    for d in (ENTITY_DIR, ICONS_DIR, TECH_DIR, EFFECTS_DIR):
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
        "effects": {},
    }

    # 1. Build all 50 Entities + Shadows + Directional Variants + 50 Entity Icons
    print(f"Building {len(ENTITIES)} canonical entities, shadows, directional variants, and entity icons...")
    for entity_id, domain, tile_w, tile_h, src_file, region, fill_ratio in ENTITIES:
        raw_subj = extract_subject_rgba(src_file, region)
        if entity_id in RAW_PRE_ROTATE_CCW_DEG:
            deg = RAW_PRE_ROTATE_CCW_DEG[entity_id]
            if deg == 90:
                raw_subj = raw_subj.transpose(Image.Transpose.ROTATE_90)
            elif deg == 180:
                raw_subj = raw_subj.transpose(Image.Transpose.ROTATE_180)
            elif deg == 270:
                raw_subj = raw_subj.transpose(Image.Transpose.ROTATE_270)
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

        dir_records: dict[str, Any] = {}
        if entity_id in DIRECTIONAL_ENTITIES:
            mode = DIRECTIONAL_ENTITIES[entity_id]
            variants = build_directional_variants(raw_subj, entity_img, tile_w, tile_h, eff_fill, mode)
            for d_key, d_img in variants.items():
                d_path = ENTITY_DIR / f"{entity_id}-{d_key}.png"
                d_img.save(d_path, optimize=True)
                d_sh_img = build_factorio_shadow(d_img)
                d_sh_path = ENTITY_DIR / f"{entity_id}-{d_key}-shadow.png"
                d_sh_img.save(d_sh_path, optimize=True)
                dw, dh = d_img.size
                dir_records[d_key] = {
                    "filename": f"__engineering-revolution__/graphics/entity/{entity_id}-{d_key}.png",
                    "shadow_filename": f"__engineering-revolution__/graphics/entity/{entity_id}-{d_key}-shadow.png",
                    "width": dw,
                    "height": dh,
                    "scale": HR_SCALE,
                    "shift": [0.0, 0.0],
                }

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
            "directions": dir_records if dir_records else None,
        }
        manifest["icons"][entity_id] = {
            "kind": "entity",
            "filename": f"__engineering-revolution__/graphics/icons/{entity_id}.png",
            "icon_size": 64,
            "width": 64,
            "height": 64,
        }

    # 2. Build Custom Item (4) & Fluid (5) 64x64 Icons
    print(f"Building {len(ITEMS_AND_FLUIDS)} custom item & fluid 64x64 icons...")
    for icon_id, kind, src_file, region in ITEMS_AND_FLUIDS:
        raw_subj = extract_subject_rgba(src_file, region)
        icon_img = compose_on_canvas(
            raw_subj, 64, 64, fill_ratio=0.90, sharpen_amount=0.40, add_icon_drop_shadow=True
        )
        icon_path = ICONS_DIR / f"{icon_id}.png"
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

    # 4. Build 4 LuaRendering Effects
    print("Building 4 LuaRendering effects sprites...")
    manifest["effects"] = build_effects()

    # Write manifest.json
    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)

    return manifest


def validate_all(manifest: dict[str, Any]) -> int:
    checked = 0

    for entity_id, rec in manifest["entities"].items():
        w, h = rec["width"], rec["height"]
        # Thin 1x1 linear shafts can naturally occupy ~12-18% of 64x64
        min_op = 0.08 if (rec["tile_w"] == 1 and rec["tile_h"] == 1) else 0.15
        validate_png(ENTITY_DIR / f"{entity_id}.png", w, h, min_opaque_ratio=min_op)
        checked += 1

        validate_png(
            ENTITY_DIR / f"{entity_id}-shadow.png",
            w,
            h,
            min_opaque_ratio=min_op * 0.6,
            max_center_offset_ratio=0.32,
        )
        checked += 1

        if rec.get("directions"):
            for d_key, d_rec in rec["directions"].items():
                dw, dh = d_rec["width"], d_rec["height"]
                validate_png(ENTITY_DIR / f"{entity_id}-{d_key}.png", dw, dh, min_opaque_ratio=min_op)
                validate_png(
                    ENTITY_DIR / f"{entity_id}-{d_key}-shadow.png",
                    dw,
                    dh,
                    min_opaque_ratio=min_op * 0.6,
                    max_center_offset_ratio=0.32,
                )
                checked += 2

    for icon_id, rec in manifest["icons"].items():
        validate_png(ICONS_DIR / f"{icon_id}.png", 64, 64, min_opaque_ratio=0.08)
        checked += 1

    for tech_id, rec in manifest["technologies"].items():
        validate_png(TECH_DIR / f"{tech_id}.png", 256, 256, min_opaque_ratio=0.15)
        checked += 1

    for eff_id, rec in manifest["effects"].items():
        validate_png(
            EFFECTS_DIR / f"{eff_id}.png",
            rec["width"],
            rec["height"],
            min_opaque_ratio=0.04,
            min_transparent_ratio=0.04,
            max_center_offset_ratio=0.28,
        )
        checked += 1

    print(f"[PASS] Validated {checked} PNG files across entity/, icons/, technology/, and effects/ with zero errors!")
    return checked


def main() -> int:
    parser = argparse.ArgumentParser(description="Build and validate all Engineering Revolution sprites.")
    parser.add_argument("--validate-only", action="store_true", help="Only validate existing generated PNGs.")
    args = parser.parse_args()

    if args.validate_only:
        with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
            manifest = json.load(f)
        validate_all(manifest)
        return 0

    manifest = build_all()
    validate_all(manifest)
    return 0


if __name__ == "__main__":
    sys.exit(main())
