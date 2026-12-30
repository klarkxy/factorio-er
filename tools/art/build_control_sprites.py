#!/usr/bin/env python3
"""
Deterministic 3D Orthographic Industrial Sprite, 16-Angle Analog Gauge & Cam-Drum Generator
for PR-2b (Issue #30: Consolidated Diagnostic UI & 10 ONI-Style Zero-Code Control Entities).

Renders at 2x supersampling (128 px/tile) using the 45-degree Factorio orthographic
3D heightfield PBR shader (sand-cast iron, aged brass, oxidized copper, slate insulator,
enamel dial face, high-contrast crimson/iron pointer needle, notched brass cam drum,
315-deg NW directional sun + sky fill, and projected ground shadows), downsampled in
premultiplied-alpha space to 64 px/tile and registered in mod/graphics/manifest.json.
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
ART_DIR = Path(__file__).resolve().parent
if str(ART_DIR) not in sys.path:
    sys.path.insert(0, str(ART_DIR))

from build_optics_sprites import (  # noqa: E402
    MAT_AGED_BRASS,
    MAT_BRUSHED_STEEL,
    MAT_CAST_IRON,
    MAT_COPPER,
    MAT_DARK_STEEL,
    MAT_EMISSIVE_AMBER,
    MAT_EMISSIVE_CYAN,
    MAT_OPTIC_GLASS,
    MAT_SILVER_MIRROR,
    MAT_TUNGSTEN,
    PALETTE,
    OrthoBuffer,
    add_base_bolts,
    build_ground_shadow,
    make_icon_from_entity,
    premultiplied_resize,
)

ENTITY_DIR = REPO_ROOT / "mod" / "graphics" / "entity"
ICONS_DIR = REPO_ROOT / "mod" / "graphics" / "icons"
TECH_DIR = REPO_ROOT / "mod" / "graphics" / "technology"
MANIFEST_PATH = REPO_ROOT / "mod" / "graphics" / "manifest.json"

# Extend palette for crisp enamel instrument dials & green/crimson indicators
MAT_ENAMEL_DIAL = 11
MAT_CRIMSON_ACCENT = 12
MAT_EMISSIVE_GREEN = 13
MAT_SLATE_INSULATOR = 14

PALETTE[MAT_ENAMEL_DIAL] = (np.array([0.84, 0.82, 0.75]), 0.35, 0.25)
PALETTE[MAT_CRIMSON_ACCENT] = (np.array([0.74, 0.18, 0.14]), 0.32, 0.35)
PALETTE[MAT_EMISSIVE_GREEN] = (np.array([0.24, 0.78, 0.36]), 0.22, 0.38)
PALETTE[MAT_SLATE_INSULATOR] = (np.array([0.12, 0.14, 0.16]), 0.62, 0.18)

DIR4_KEYS = [("n", 0.0), ("e", 90.0), ("s", 180.0), ("w", 270.0)]

CONTROL_ENTITY_SPECS: list[tuple[str, int, int, bool]] = [
    ("er-sensor-bridge", 1, 1, True),
    ("er-analog-gauge", 1, 1, False),
    ("er-signal-filter", 1, 1, True),
    ("er-signal-delay", 1, 1, True),
    ("er-signal-timer", 1, 1, False),
    ("er-pulse-counter", 1, 1, True),
    ("er-memory-latch", 1, 1, True),
    ("er-hysteresis-switch", 1, 1, True),
    ("er-signal-selector", 1, 2, True),
    ("er-step-sequencer", 2, 2, False),
]


def _rot(x: float, y: float, deg: float) -> tuple[float, float]:
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return (x * ca - y * sa, x * sa + y * ca)


def _add_terminal_lugs(buf: OrthoBuffer, deg: float, half_len: float = 0.38) -> None:
    """Add South input (copper/red+green) and North output (brass) wire terminal lugs."""
    ar = math.radians(deg)
    for sx, mat_lug in ((-0.14, MAT_CRIMSON_ACCENT), (0.14, MAT_EMISSIVE_GREEN)):
        # South input terminals
        ix, iy = _rot(sx, half_len, deg)
        buf.add_cylinder(ix, 0.03 + iy, 0.06, 0.21, 0.055, MAT_SLATE_INSULATOR)
        buf.add_cylinder(ix, 0.03 + iy, 0.20, 0.26, 0.042, mat_lug)
        # North output terminals
        ox, oy = _rot(sx, -half_len, deg)
        buf.add_cylinder(ox, 0.03 + oy, 0.06, 0.22, 0.055, MAT_AGED_BRASS)
        buf.add_cylinder(ox, 0.03 + oy, 0.21, 0.27, 0.038, MAT_BRUSHED_STEEL)
    # Center ground/chassis rib
    gx, gy = _rot(0.0, 0.0, deg)
    buf.add_oriented_box(gx, 0.03 + gy, 0.0, 0.11, 0.37, half_len, ar, MAT_CAST_IRON, chamfer=0.07)


def render_sensor_bridge(deg: float, seed_off: int) -> Image.Image:
    """1x1 Brass instrument manifold with thermocouple probe & coiled Bourdon capillary."""
    buf = OrthoBuffer(1, 1, ss=128)
    ar = math.radians(deg)
    buf.add_oriented_box(0.0, 0.03, 0.0, 0.11, 0.36, 0.36, ar, MAT_CAST_IRON, chamfer=0.09)
    add_base_bolts(buf, 0.30, 0.11, count=4, mat=MAT_BRUSHED_STEEL)

    # Central brass manifold block
    buf.add_oriented_box(0.0, 0.03, 0.11, 0.30, 0.23, 0.22, ar, MAT_AGED_BRASS, chamfer=0.05)
    # Forward-extending thermocouple probe & copper capillary toward sensed direction (North at 0 deg)
    for dist, r, mat in ((0.24, 0.085, MAT_AGED_BRASS), (0.33, 0.060, MAT_COPPER), (0.41, 0.045, MAT_BRUSHED_STEEL)):
        px, py = _rot(0.0, -dist, deg)
        buf.add_cylinder(px, 0.03 + py, 0.16, 0.27, r, mat)

    # Coiled copper Bourdon tube & top sight glass
    for k in range(6):
        ang = math.radians(deg + k * 60.0)
        cx, cy = 0.16 * math.cos(ang), 0.03 + 0.16 * math.sin(ang)
        buf.add_cylinder(cx, cy, 0.28, 0.36, 0.042, MAT_COPPER)
    buf.add_cylinder(0.0, 0.03, 0.30, 0.42, 0.14, MAT_AGED_BRASS)
    buf.add_cylinder(0.0, 0.03, 0.41, 0.45, 0.10, MAT_OPTIC_GLASS)

    # Rear R/G wire terminal posts
    for sx, mat_lug in ((-0.15, MAT_CRIMSON_ACCENT), (0.15, MAT_EMISSIVE_GREEN)):
        tx, ty = _rot(sx, 0.31, deg)
        buf.add_cylinder(tx, 0.03 + ty, 0.11, 0.27, 0.048, mat_lug)

    return premultiplied_resize(buf.shade(seed=1100 + seed_off), 64, 64)


def render_analog_gauge_variation(var_idx: int) -> Image.Image:
    """
    1x1 High-contrast industrial brass/enamel dial gauge with 16 unmistakable needle angles!
    var_idx in 0..15 sweeps needle across 270 deg (-135 deg at 0% -> 0 deg top at 50% -> +135 deg at 100%).
    """
    buf = OrthoBuffer(1, 1, ss=128)
    # Heavy cast-iron pedestal + angled cradle
    buf.add_oriented_box(0.0, 0.05, 0.0, 0.12, 0.39, 0.37, 0.0, MAT_CAST_IRON, chamfer=0.10)
    add_base_bolts(buf, 0.32, 0.12, count=4, mat=MAT_BRUSHED_STEEL)
    buf.add_cylinder(0.0, 0.02, 0.10, 0.24, 0.35, MAT_CAST_IRON)

    # Riveted brass bezel ring & cream enamel dial face tilted toward camera
    pitch = math.radians(36.0)
    az_south = math.radians(180.0)
    buf.add_tilted_slab(0.0, 0.03, 0.25, 0.70, 0.70, 0.08, az_south, pitch, MAT_AGED_BRASS, round_disc=True)
    buf.add_tilted_slab(0.0, 0.045, 0.27, 0.58, 0.58, 0.05, az_south, pitch, MAT_ENAMEL_DIAL, round_disc=True)

    im_hi = buf.shade(seed=1200)
    # Crisp 2x supersampled dial scale markings, colored sector arc & bold needle directly on dial plane!
    draw = ImageDraw.Draw(im_hi)
    cx, cy = 64.0, 61.5
    rx, ry = 31.0, 27.5

    # Outer dark inner rim
    draw.ellipse([cx - rx - 2, cy - ry - 2, cx + rx + 2, cy + ry + 2], outline=(46, 38, 24, 255), width=3)

    # Colored zone arc ticks (-135 deg .. +135 deg, 0 deg = straight UP -Y)
    for step in range(16):
        frac = step / 15.0
        ang_deg = -135.0 + frac * 270.0
        rad = math.radians(ang_deg)
        sx_dir = math.sin(rad)
        sy_dir = -math.cos(rad)
        if frac < 0.65:
            tcol = (38, 128, 56, 255)
        elif frac < 0.85:
            tcol = (196, 134, 28, 255)
        else:
            tcol = (198, 42, 32, 255)
        r_in = 0.72 if (step % 3 == 0) else 0.80
        x0, y0 = cx + rx * r_in * sx_dir, cy + ry * r_in * sy_dir
        x1, y1 = cx + rx * 0.94 * sx_dir, cy + ry * 0.94 * sy_dir
        draw.line([(x0, y0), (x1, y1)], fill=tcol, width=3 if (step % 5 == 0) else 2)

    # Bold high-contrast industrial pointer needle for variation var_idx (0..15)
    n_frac = var_idx / 15.0
    n_ang = math.radians(-135.0 + n_frac * 270.0)
    nx_dir, ny_dir = math.sin(n_ang), -math.cos(n_ang)
    px_dir, py_dir = -ny_dir, nx_dir

    tip_x, tip_y = cx + rx * 0.88 * nx_dir, cy + ry * 0.88 * ny_dir
    tail_x, tail_y = cx - rx * 0.24 * nx_dir, cy - ry * 0.24 * ny_dir
    w_base = 4.2
    poly = [
        (tip_x, tip_y),
        (cx + w_base * px_dir, cy + w_base * py_dir),
        (tail_x + 2.2 * px_dir, tail_y + 2.2 * py_dir),
        (tail_x - 2.2 * px_dir, tail_y - 2.2 * py_dir),
        (cx - w_base * px_dir, cy - w_base * py_dir),
    ]
    # Subtle needle drop shadow on enamel face
    sh_poly = [(x + 1.5, y + 2.0) for (x, y) in poly]
    draw.polygon(sh_poly, fill=(30, 28, 24, 110))
    # Vermilion-tipped dark-steel pointer needle
    draw.polygon(poly, fill=(24, 26, 30, 255))
    mid_x, mid_y = cx + rx * 0.36 * nx_dir, cy + ry * 0.36 * ny_dir
    tip_poly = [
        (tip_x, tip_y),
        (mid_x + 2.6 * px_dir, mid_y + 2.6 * py_dir),
        (mid_x - 2.6 * px_dir, mid_y - 2.6 * py_dir),
    ]
    draw.polygon(tip_poly, fill=(214, 46, 32, 255))
    # Central brass pivot cap
    draw.ellipse([cx - 6, cy - 5.5, cx + 6, cy + 5.5], fill=(168, 130, 66, 255), outline=(42, 34, 20, 255), width=2)

    return premultiplied_resize(im_hi, 64, 64, sharpen=0.32)


def render_signal_filter(deg: float, seed_off: int) -> Image.Image:
    """1x1 Cast-iron pneumatic dashpot relay box with brass escapement wheel."""
    buf = OrthoBuffer(1, 1, ss=128)
    ar = math.radians(deg)
    _add_terminal_lugs(buf, deg)
    # Pneumatic dashpot cylinder + piston rod
    dx, dy = _rot(-0.12, 0.0, deg)
    buf.add_cylinder(dx, 0.03 + dy, 0.11, 0.43, 0.14, MAT_CAST_IRON)
    buf.add_cylinder(dx, 0.03 + dy, 0.42, 0.48, 0.10, MAT_AGED_BRASS)
    # Brass escapement gear wheel & emerald sustain lamp
    ex, ey = _rot(0.13, -0.02, deg)
    buf.add_cylinder(ex, 0.03 + ey, 0.14, 0.36, 0.14, MAT_AGED_BRASS, r_inner=0.05)
    buf.add_cylinder(ex, 0.03 + ey, 0.36, 0.42, 0.06, MAT_EMISSIVE_GREEN)
    return premultiplied_resize(buf.shade(seed=1300 + seed_off), 64, 64)


def render_signal_delay(deg: float, seed_off: int) -> Image.Image:
    """1x1 Spring-clockwork & glass mercury-tilt buffer/delay relay housing."""
    buf = OrthoBuffer(1, 1, ss=128)
    ar = math.radians(deg)
    _add_terminal_lugs(buf, deg)
    buf.add_oriented_box(0.0, 0.03, 0.11, 0.28, 0.26, 0.23, ar, MAT_DARK_STEEL, chamfer=0.05)
    # Coiled copper delay helix + angled glass mercury ampoule
    for z_step, r in ((0.18, 0.21), (0.25, 0.20), (0.32, 0.18)):
        buf.add_cylinder(0.0, 0.03, z_step, z_step + 0.04, r, MAT_COPPER, r_inner=r - 0.055)
    buf.add_tilted_slab(0.0, 0.03, 0.38, 0.20, 0.32, 0.09, ar, math.radians(22.0), MAT_OPTIC_GLASS, round_disc=True)
    buf.add_cylinder(0.0, 0.03, 0.42, 0.47, 0.065, MAT_EMISSIVE_AMBER)
    return premultiplied_resize(buf.shade(seed=1400 + seed_off), 64, 64)


def render_signal_timer() -> Image.Image:
    """1x1 Rotating synchronous brass timing dial with green/red cam sectors."""
    buf = OrthoBuffer(1, 1, ss=128)
    buf.add_oriented_box(0.0, 0.04, 0.0, 0.12, 0.38, 0.38, 0.0, MAT_CAST_IRON, chamfer=0.09)
    add_base_bolts(buf, 0.31, 0.12, count=4, mat=MAT_AGED_BRASS)
    buf.add_cylinder(0.0, 0.04, 0.12, 0.30, 0.30, MAT_DARK_STEEL)
    buf.add_cylinder(0.0, 0.04, 0.30, 0.37, 0.27, MAT_AGED_BRASS)

    im_hi = buf.shade(seed=1500)
    draw = ImageDraw.Draw(im_hi)
    # Draw crisp green ON & crimson OFF cam sectors on top timing rotor
    bbox = [40, 26, 88, 68]
    draw.pieslice(bbox, start=-90, end=110, fill=(52, 168, 74, 255), outline=(32, 34, 38, 255))
    draw.pieslice(bbox, start=110, end=270, fill=(184, 52, 40, 255), outline=(32, 34, 38, 255))
    draw.ellipse([57, 41, 71, 53], fill=(196, 156, 84, 255), outline=(38, 32, 20, 255), width=2)
    return premultiplied_resize(im_hi, 64, 64, sharpen=0.30)


def render_pulse_counter(deg: float, seed_off: int) -> Image.Image:
    """1x1 Mechanical Veeder-Root rotating digit counter drum & brass solenoid striker."""
    buf = OrthoBuffer(1, 1, ss=128)
    ar = math.radians(deg)
    _add_terminal_lugs(buf, deg)
    buf.add_oriented_box(0.0, 0.03, 0.11, 0.34, 0.27, 0.22, ar, MAT_CAST_IRON, chamfer=0.04)
    # 3 white/cream Veeder-Root digit wheels side-by-side + brass striker bell
    for k in (-0.11, 0.0, 0.11):
        wx, wy = _rot(k, -0.03, deg)
        buf.add_oriented_box(wx, 0.03 + wy, 0.28, 0.43, 0.038, 0.11, ar, MAT_ENAMEL_DIAL, chamfer=0.01)
    bx, by = _rot(0.0, 0.14, deg)
    buf.add_cylinder(bx, 0.03 + by, 0.32, 0.46, 0.10, MAT_AGED_BRASS)
    return premultiplied_resize(buf.shade(seed=1600 + seed_off), 64, 64)


def render_memory_latch(deg: float, seed_off: int) -> Image.Image:
    """1x1 Heavy bistable copper knife-switch throw latch on slate insulator base."""
    buf = OrthoBuffer(1, 1, ss=128)
    ar = math.radians(deg)
    _add_terminal_lugs(buf, deg)
    buf.add_oriented_box(0.0, 0.03, 0.11, 0.20, 0.28, 0.26, ar, MAT_SLATE_INSULATOR, chamfer=0.04)
    # Dual copper jaw contacts + heavy thrown copper knife-blade bridge
    for sx in (-0.11, 0.11):
        jx, jy = _rot(sx, -0.10, deg)
        buf.add_oriented_box(jx, 0.03 + jy, 0.20, 0.36, 0.035, 0.06, ar, MAT_COPPER, chamfer=0.005)
        buf.add_oriented_box(jx, 0.03 + jy, 0.20, 0.42, 0.025, 0.16, ar, MAT_AGED_BRASS, chamfer=0.005)
    hx, hy = _rot(0.0, -0.20, deg)
    buf.add_oriented_box(hx, 0.03 + hy, 0.37, 0.46, 0.16, 0.045, ar, MAT_CRIMSON_ACCENT, chamfer=0.01)
    return premultiplied_resize(buf.shade(seed=1700 + seed_off), 64, 64)


def render_hysteresis_switch(deg: float, seed_off: int) -> Image.Image:
    """1x1 Dual-pointer bimetallic thermostat/pressostat relay housing with twin set-screws."""
    buf = OrthoBuffer(1, 1, ss=128)
    ar = math.radians(deg)
    _add_terminal_lugs(buf, deg)
    buf.add_oriented_box(0.0, 0.03, 0.11, 0.33, 0.26, 0.23, ar, MAT_CAST_IRON, chamfer=0.05)
    # Enamel deadband scale window + twin Low (cyan) & High (crimson) brass set-point thumbs
    wx, wy = _rot(0.0, -0.02, deg)
    buf.add_oriented_box(wx, 0.03 + wy, 0.31, 0.39, 0.20, 0.11, ar, MAT_ENAMEL_DIAL, chamfer=0.02)
    lx, ly = _rot(-0.11, 0.02, deg)
    hx, hy = _rot(0.11, 0.02, deg)
    buf.add_cylinder(lx, 0.03 + ly, 0.34, 0.47, 0.06, MAT_EMISSIVE_CYAN)
    buf.add_cylinder(hx, 0.03 + hy, 0.34, 0.47, 0.06, MAT_CRIMSON_ACCENT)
    return premultiplied_resize(buf.shade(seed=1800 + seed_off), 64, 64)


def render_signal_selector(deg: float, seed_off: int) -> Image.Image:
    """1x2 Motorized rotary stepping switch bank (64x128 N/S, 128x64 E/W)."""
    sideways = deg in (90.0, 270.0)
    tw, th = (2, 1) if sideways else (1, 2)
    buf = OrthoBuffer(tw, th, ss=128)
    ar = math.radians(deg)

    # Elongated 1x2 cast-iron frame
    buf.add_oriented_box(0.0, 0.03, 0.0, 0.13, 0.38, 0.84, ar, MAT_CAST_IRON, chamfer=0.08)
    # Channel-A (Red) & Channel-B (Green) terminal blocks at rear half
    for sx, mat_ch in ((-0.19, MAT_CRIMSON_ACCENT), (0.19, MAT_EMISSIVE_GREEN)):
        for sy in (0.35, 0.62):
            px, py = _rot(sx, sy, deg)
            buf.add_cylinder(px, 0.03 + py, 0.13, 0.30, 0.065, mat_ch)
    # Forward selected output header
    for sx in (-0.15, 0.15):
        ox, oy = _rot(sx, -0.68, deg)
        buf.add_cylinder(ox, 0.03 + oy, 0.13, 0.31, 0.065, MAT_AGED_BRASS)

    # Central motorized stepping drum & semicircular brass contact bank
    cx, cy = _rot(0.0, -0.12, deg)
    buf.add_cylinder(cx, 0.03 + cy, 0.13, 0.38, 0.29, MAT_DARK_STEEL)
    buf.add_cylinder(cx, 0.03 + cy, 0.36, 0.46, 0.23, MAT_AGED_BRASS, r_inner=0.11)
    for k in range(6):
        ang = ar + math.radians(-75.0 + k * 30.0)
        bx = cx + 0.24 * math.sin(ang)
        by = 0.03 + cy - 0.24 * math.cos(ang)
        buf.add_cylinder(bx, by, 0.38, 0.49, 0.038, MAT_COPPER)
    # Wiper arm pointing forward
    wx, wy = _rot(0.0, -0.24, deg)
    buf.add_oriented_box(wx, 0.03 + wy, 0.45, 0.51, 0.045, 0.16, ar, MAT_BRUSHED_STEEL, chamfer=0.01)

    return premultiplied_resize(buf.shade(seed=1900 + seed_off), tw * 64, th * 64)


def render_step_sequencer_base() -> Image.Image:
    """2x2 Open-glass industrial cam-timer console (static frame; brass cam drum animates on top)."""
    buf = OrthoBuffer(2, 2, ss=128)
    buf.add_oriented_box(0.0, 0.05, 0.0, 0.16, 0.84, 0.82, 0.0, MAT_CAST_IRON, chamfer=0.14)
    add_base_bolts(buf, 0.74, 0.16, count=8, mat=MAT_BRUSHED_STEEL)

    # Left & right bearing pedestals supporting the horizontal brass cam cylinder
    for sx in (-0.54, 0.54):
        buf.add_oriented_box(sx, 0.02, 0.16, 0.56, 0.13, 0.34, 0.0, MAT_DARK_STEEL, chamfer=0.04)
        buf.add_cylinder(sx, 0.02, 0.46, 0.58, 0.11, MAT_AGED_BRASS)

    # 8 copper contact fingers arrayed along the front rail + 8 stage terminal posts along North edge
    for i in range(8):
        fx = -0.38 + i * (0.76 / 7.0)
        buf.add_oriented_box(fx, 0.36, 0.16, 0.36, 0.032, 0.18, 0.0, MAT_COPPER, chamfer=0.005)
        buf.add_cylinder(fx, -0.66, 0.16, 0.34, 0.045, MAT_AGED_BRASS)

    # South handshake / reset input terminals + synchronous drive motor housing on right
    buf.add_cylinder(-0.28, 0.66, 0.16, 0.34, 0.058, MAT_CRIMSON_ACCENT)
    buf.add_cylinder(0.28, 0.66, 0.16, 0.34, 0.058, MAT_EMISSIVE_GREEN)
    buf.add_cylinder(0.64, -0.26, 0.16, 0.46, 0.18, MAT_COPPER)

    return premultiplied_resize(buf.shade(seed=2000), 128, 128)


def render_step_sequencer_cam_sheet() -> Image.Image:
    """
    4x4 atlas (512x512 = 16 frames of 128x128, line_length = 4) of the rotating notched
    brass cam cylinder & active stage indicator riding across the 8 contact fingers.
    """
    atlas = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    for frame in range(16):
        cell = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        d = ImageDraw.Draw(cell)
        theta = (2.0 * math.pi * frame) / 16.0
        # Horizontal brass cam barrel spanning x in [38..90], y in [46..72]
        for i in range(8):
            x0 = 38 + int(round(i * 6.5))
            x1 = x0 + 5
            # Helical cam lobe phase per stage finger
            lobe = math.sin(theta - i * (2.0 * math.pi / 8.0))
            y_top = 47 - int(round(3.0 * max(0.0, lobe)))
            y_bot = 71 + int(round(2.0 * max(0.0, -lobe)))
            hi = int(170 + 65 * max(0.0, lobe))
            d.rectangle([x0, y_top, x1, y_bot], fill=(hi, int(hi * 0.78), 58, 255), outline=(72, 52, 24, 255))
            # Active stage cam notch highlight + lifted contact spark/LED
            if lobe > 0.68:
                d.rectangle([x0 + 1, y_top + 1, x1 - 1, y_top + 5], fill=(248, 214, 120, 255))
                d.ellipse([x0, 27, x1 + 1, 33], fill=(80, 235, 110, 255))
        # Central steel cam axle ends
        d.rectangle([31, 55, 38, 63], fill=(156, 164, 172, 255), outline=(44, 48, 52, 255))
        d.rectangle([90, 55, 97, 63], fill=(156, 164, 172, 255), outline=(44, 48, 52, 255))

        col = frame % 4
        row = frame // 4
        atlas.paste(cell, (col * 128, row * 128))
    return atlas


def render_tech_control_icon() -> Image.Image:
    """256x256 Technology icon: industrial analog dial gauge + brass cam relay + R/G signal terminals."""
    gauge_hi = render_analog_gauge_variation(11).resize((176, 176), Image.Resampling.LANCZOS)
    timer_hi = render_signal_timer().resize((120, 120), Image.Resampling.LANCZOS)
    latch_hi = render_memory_latch(0.0, 0).resize((116, 116), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    canvas.alpha_composite(timer_hi, (18, 116))
    canvas.alpha_composite(latch_hi, (124, 120))
    canvas.alpha_composite(gauge_hi, (40, 18))

    arr = np.asarray(canvas).copy()
    arr[0, :] = 0
    arr[-1, :] = 0
    arr[:, 0] = 0
    arr[:, -1] = 0
    return Image.fromarray(arr, mode="RGBA")


def save_entity_and_shadow(stem: str, im: Image.Image) -> None:
    im.save(ENTITY_DIR / f"{stem}.png", optimize=True)
    build_ground_shadow(im).save(ENTITY_DIR / f"{stem}-shadow.png", optimize=True)


def update_manifest() -> None:
    if not MANIFEST_PATH.is_file():
        return
    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    entities = manifest.setdefault("entities", {})
    icons = manifest.setdefault("icons", {})
    techs = manifest.setdefault("technologies", {})
    sprites = manifest.setdefault("sprites", {})

    for ent_id, tw, th, directional in CONTROL_ENTITY_SPECS:
        w, h = tw * 64, th * 64
        directions = None
        if directional:
            directions = {}
            for d_key, _ in DIR4_KEYS:
                dw, dh = (h, w) if (tw != th and d_key in ("e", "w")) else (w, h)
                directions[d_key] = {
                    "filename": f"__engineering-revolution__/graphics/entity/{ent_id}-{d_key}.png",
                    "shadow_filename": f"__engineering-revolution__/graphics/entity/{ent_id}-{d_key}-shadow.png",
                    "width": dw,
                    "height": dh,
                    "scale": 0.5,
                    "shift": [0.0, 0.0],
                }
        entities[ent_id] = {
            "domain": "control",
            "tile_w": tw,
            "tile_h": th,
            "width": w,
            "height": h,
            "scale": 0.5,
            "shift": [0.0, 0.0],
            "filename": f"__engineering-revolution__/graphics/entity/{ent_id}.png",
            "shadow": {
                "filename": f"__engineering-revolution__/graphics/entity/{ent_id}-shadow.png",
                "width": w,
                "height": h,
                "scale": 0.5,
                "shift": [0.2, 0.1],
                "draw_as_shadow": True,
            },
            "icon": f"__engineering-revolution__/graphics/icons/{ent_id}.png",
            "icon_size": 64,
            "directions": directions,
        }
        icons[ent_id] = {
            "kind": "entity",
            "filename": f"__engineering-revolution__/graphics/icons/{ent_id}.png",
            "icon_size": 64,
            "width": 64,
            "height": 64,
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

    sprites["er-step-sequencer-cam"] = {
        "filename": "__engineering-revolution__/graphics/entity/er-step-sequencer-cam.png",
        "rel_path": "graphics/entity/er-step-sequencer-cam.png",
        "width": 512,
        "height": 512,
        "is_shadow": False,
    }

    techs["er-tech-control"] = {
        "filename": "__engineering-revolution__/graphics/technology/er-tech-control.png",
        "icon_size": 256,
        "width": 256,
        "height": 256,
    }

    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")


def main() -> int:
    for d in (ENTITY_DIR, ICONS_DIR, TECH_DIR):
        d.mkdir(parents=True, exist_ok=True)

    # 1. Directional 4-way control instruments & gates
    dir_builders = {
        "er-sensor-bridge": render_sensor_bridge,
        "er-signal-filter": render_signal_filter,
        "er-signal-delay": render_signal_delay,
        "er-pulse-counter": render_pulse_counter,
        "er-memory-latch": render_memory_latch,
        "er-hysteresis-switch": render_hysteresis_switch,
        "er-signal-selector": render_signal_selector,
    }
    for ent_id, fn in dir_builders.items():
        north_im = None
        for idx, (d_key, deg) in enumerate(DIR4_KEYS):
            im = fn(deg, idx)
            save_entity_and_shadow(f"{ent_id}-{d_key}", im)
            if d_key == "n":
                north_im = im
        assert north_im is not None
        save_entity_and_shadow(ent_id, north_im)
        make_icon_from_entity(north_im).save(ICONS_DIR / f"{ent_id}.png", optimize=True)

    # 2. 16-angle er-analog-gauge (v0..v15 + base = v5 + icon = v10)
    gauge_imgs: list[Image.Image] = []
    for v in range(16):
        gim = render_analog_gauge_variation(v)
        gauge_imgs.append(gim)
        save_entity_and_shadow(f"er-analog-gauge-v{v}", gim)
    save_entity_and_shadow("er-analog-gauge", gauge_imgs[5])
    make_icon_from_entity(gauge_imgs[10]).save(ICONS_DIR / "er-analog-gauge.png", optimize=True)

    # 3. er-signal-timer (1x1)
    timer_im = render_signal_timer()
    save_entity_and_shadow("er-signal-timer", timer_im)
    make_icon_from_entity(timer_im).save(ICONS_DIR / "er-signal-timer.png", optimize=True)

    # 4. er-step-sequencer (2x2 base + 16-frame 512x512 cam sheet)
    seq_base = render_step_sequencer_base()
    cam_sheet = render_step_sequencer_cam_sheet()
    cam_sheet.save(ENTITY_DIR / "er-step-sequencer-cam.png", optimize=True)

    # Composite frame 0 onto base for icon & static fallback preview
    seq_preview = seq_base.copy()
    seq_preview.alpha_composite(cam_sheet.crop((0, 0, 128, 128)), (0, 0))
    save_entity_and_shadow("er-step-sequencer", seq_base)
    make_icon_from_entity(seq_preview).save(ICONS_DIR / "er-step-sequencer.png", optimize=True)

    # 5. 256x256 Technology Icon
    render_tech_control_icon().save(TECH_DIR / "er-tech-control.png", optimize=True)

    update_manifest()
    print("[build_control_sprites] Built 10 control entities, 16 analog-gauge needle variations, cam sheet & tech icon.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
