#!/usr/bin/env python3
"""
Deterministic 3D Orthographic Industrial Sprite & Icon Generator for PR-3c
(Issue #34: Powered Mechanical Defense, Prism Beam Tower, Cryo Turret,
Modular Heavy Artillery & Fire-Control Center).

Renders at 2x supersampling (128 px/tile) using the Factorio 45-deg orthographic
3D heightfield PBR shader (sand-cast iron, dark steel, aged brass, oxidized copper,
coated optical glass/silver mirror, frosted cryo steel, 315-deg NW directional sun
+ sky fill, and projected ground shadows), downsampled in premultiplied-alpha space
to 64 px/tile and registered in mod/graphics/manifest.json.
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
ART_DIR = Path(__file__).resolve().parent
if str(ART_DIR) not in sys.path:
    sys.path.insert(0, str(ART_DIR))

from build_optics_sprites import (  # noqa: E402
    DIR8_ANGLES_DEG,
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
MANIFEST_PATH = REPO_ROOT / "mod" / "graphics" / "manifest.json"

MAT_CRIMSON_ACCENT = 12
MAT_EMISSIVE_GREEN = 13
MAT_SLATE_INSULATOR = 14
MAT_FROST_STEEL = 15

PALETTE[MAT_CRIMSON_ACCENT] = (np.array([0.74, 0.18, 0.14]), 0.32, 0.35)
PALETTE[MAT_EMISSIVE_GREEN] = (np.array([0.24, 0.78, 0.36]), 0.22, 0.38)
PALETTE[MAT_SLATE_INSULATOR] = (np.array([0.12, 0.14, 0.16]), 0.62, 0.18)
PALETTE[MAT_FROST_STEEL] = (np.array([0.54, 0.76, 0.86]), 0.24, 0.78)


def _rot(x: float, y: float, deg: float) -> tuple[float, float]:
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return (x * ca - y * sa, x * sa + y * ca)


def save_entity_and_shadow(stem: str, im: Image.Image) -> None:
    im.save(ENTITY_DIR / f"{stem}.png", optimize=True)
    sh = build_ground_shadow(im)
    sh.save(ENTITY_DIR / f"{stem}-shadow.png", optimize=True)


def _add_horizontal_rod(
    buf: OrthoBuffer,
    x0: float,
    y0: float,
    z0: float,
    x1: float,
    y1: float,
    z1: float,
    radius: float,
    mat: int,
    steps: int = 18,
) -> None:
    """Rasterize a 3D strut/barrel between two endpoints using dense short cylinders."""
    for i in range(steps):
        t = i / max(1, steps - 1)
        px = x0 + (x1 - x0) * t
        py = y0 + (y1 - y0) * t
        pz = z0 + (z1 - z0) * t
        buf.add_cylinder(px, py, max(0.0, pz - radius * 0.85), pz + radius * 0.85, radius, mat)


# ---------------------------------------------------------------------------
# 1. er-prism-tower (2x2 Optical Receiver/Chainer + 8-Way Crystal Crown v0..v7)
# ---------------------------------------------------------------------------
def render_prism_tower_base() -> Image.Image:
    """2x2 Riveted dark-steel lattice pylon, cast-iron footing & brass optical waveguide column."""
    buf = OrthoBuffer(2, 2, ss=128)
    # Octagonal cast-iron foundation pad
    buf.add_oriented_box(0.0, 0.04, 0.0, 0.13, 0.82, 0.82, 0.0, MAT_CAST_IRON, chamfer=0.22)
    add_base_bolts(buf, 0.72, 0.13, count=8, mat=MAT_BRUSHED_STEEL)

    # 8-way intake stepped brass collector plinth
    buf.add_cylinder(0.0, 0.04, 0.13, 0.25, 0.62, MAT_DARK_STEEL)
    buf.add_cylinder(0.0, 0.04, 0.25, 0.34, 0.48, MAT_AGED_BRASS)

    # 4 inclined lattice steel pylon legs rising toward upper gimbal ring
    corners = [(-0.56, -0.52), (0.56, -0.52), (0.56, 0.60), (-0.56, 0.60)]
    top_corners = [(-0.30, -0.26), (0.30, -0.26), (0.30, 0.34), (-0.30, 0.34)]
    for (x0, y0), (x1, y1) in zip(corners, top_corners):
        buf.add_oriented_box(x0, y0, 0.12, 0.24, 0.12, 0.12, 0.0, MAT_CAST_IRON, chamfer=0.03)
        _add_horizontal_rod(buf, x0, y0, 0.20, x1, y1, 0.94, 0.070, MAT_DARK_STEEL, steps=22)

    # Cross-bracing rings at mid-pylon & upper gimbal collar
    for z_ring, r_ring, mat_r in ((0.54, 0.44, MAT_DARK_STEEL), (0.88, 0.34, MAT_AGED_BRASS)):
        buf.add_cylinder(0.0, 0.04, z_ring, z_ring + 0.07, r_ring, mat_r, r_inner=r_ring - 0.09)

    # Central evacuated copper/glass vertical beam riser column
    buf.add_cylinder(0.0, 0.04, 0.32, 0.96, 0.16, MAT_COPPER)
    buf.add_cylinder(0.0, 0.04, 0.40, 0.86, 0.175, MAT_OPTIC_GLASS, r_inner=0.13)

    # 8 perimeter intake collector lenses around the lower ring
    for k in range(8):
        ang = math.radians(k * 45.0)
        lx = 0.47 * math.sin(ang)
        ly = 0.04 - 0.47 * math.cos(ang)
        buf.add_cylinder(lx, ly, 0.24, 0.38, 0.075, MAT_AGED_BRASS)
        buf.add_cylinder(lx, ly, 0.28, 0.40, 0.052, MAT_OPTIC_GLASS)

    hi = buf.shade(seed=3401)
    return premultiplied_resize(hi, 128, 128)


def render_prism_tower_crown(deg: float, var_idx: int) -> Image.Image:
    """8-way gimbaled faceted crystal crown & relay exit projector mounted atop er-prism-tower."""
    buf = OrthoBuffer(2, 2, ss=128)
    ar = math.radians(deg)

    # Rotating brass azimuth gimbal yoke at z = 0.94..1.08
    buf.add_cylinder(0.0, 0.04, 0.93, 1.03, 0.28, MAT_AGED_BRASS)
    for side in (-0.23, 0.23):
        yx, yy = _rot(side, 0.0, deg)
        buf.add_oriented_box(yx, 0.04 + yy, 1.00, 1.24, 0.055, 0.075, ar, MAT_AGED_BRASS, chamfer=0.02)

    # Multi-faceted flint-glass convergence crown & silvered reflector facets
    buf.add_cylinder(0.0, 0.04, 1.02, 1.28, 0.19, MAT_OPTIC_GLASS)
    buf.add_cylinder(0.0, 0.04, 1.26, 1.36, 0.13, MAT_EMISSIVE_CYAN)
    for f_idx in range(6):
        fang = ar + math.radians(f_idx * 60.0)
        fx = 0.15 * math.sin(fang)
        fy = 0.04 - 0.15 * math.cos(fang)
        buf.add_tilted_slab(fx, fy, 1.16, 0.14, 0.20, 0.035, fang, math.radians(22.0), MAT_SILVER_MIRROR)

    # Directional relay projector barrel aiming toward `deg` (North = 0 deg)
    for dist, rad, mat_b in (
        (0.20, 0.105, MAT_AGED_BRASS),
        (0.32, 0.088, MAT_BRUSHED_STEEL),
        (0.42, 0.095, MAT_AGED_BRASS),
        (0.47, 0.068, MAT_EMISSIVE_AMBER),
    ):
        bx, by = _rot(0.0, -dist, deg)
        buf.add_cylinder(bx, 0.04 + by, 1.07, 1.23, rad, mat_b)

    hi = buf.shade(seed=3410 + var_idx)
    return premultiplied_resize(hi, 128, 128)


# ---------------------------------------------------------------------------
# 2. er-fire-control-center (3x3 Armored Ballistic Bunker + 16f Director)
# ---------------------------------------------------------------------------
def render_fire_control_bunker(powered: bool) -> Image.Image:
    """3x3 Armored bunker with analog ballistic computer drum ports & R/G circuit lugs."""
    buf = OrthoBuffer(3, 3, ss=128)
    # Stepped reinforced concrete/cast-iron foundation
    buf.add_oriented_box(0.0, 0.06, 0.0, 0.16, 1.32, 1.32, 0.0, MAT_CAST_IRON, chamfer=0.26)
    add_base_bolts(buf, 1.18, 0.16, count=12, mat=MAT_BRUSHED_STEEL)

    # Sloped armored casemate blockhouse walls
    buf.add_oriented_box(0.0, 0.05, 0.16, 0.56, 1.12, 1.06, 0.0, MAT_DARK_STEEL, chamfer=0.24)
    buf.add_oriented_box(0.0, 0.05, 0.56, 0.78, 0.90, 0.86, 0.0, MAT_CAST_IRON, chamfer=0.22)

    # Corner armor buttresses
    for sx in (-0.96, 0.96):
        for sy in (-0.88, 0.96):
            buf.add_oriented_box(sx, sy, 0.14, 0.54, 0.18, 0.18, 0.0, MAT_CAST_IRON, chamfer=0.05)

    # Mechanical analog ballistic computer drums visible in recessed front casemate alcoves
    drum_glow = MAT_EMISSIVE_AMBER if powered else MAT_TUNGSTEN
    status_glow = MAT_EMISSIVE_GREEN if powered else MAT_CRIMSON_ACCENT
    for dx in (-0.44, 0.44):
        buf.add_oriented_box(dx, 0.90, 0.24, 0.50, 0.26, 0.12, 0.0, MAT_SLATE_INSULATOR, chamfer=0.03)
        buf.add_cylinder(dx - 0.08, 0.88, 0.27, 0.46, 0.075, MAT_AGED_BRASS)
        buf.add_cylinder(dx + 0.08, 0.88, 0.27, 0.46, 0.075, drum_glow)

    # Red / Green circuit wire terminal block on South-East casemate apron
    for lx, mat_lug in ((0.82, MAT_CRIMSON_ACCENT), (1.02, MAT_EMISSIVE_GREEN)):
        buf.add_cylinder(lx, 1.08, 0.16, 0.34, 0.065, MAT_SLATE_INSULATOR)
        buf.add_cylinder(lx, 1.08, 0.33, 0.41, 0.048, mat_lug)

    # Telemetry mast & armored rangefinder barbette pedestal at center roof
    buf.add_cylinder(-0.74, -0.58, 0.56, 1.28, 0.065, MAT_BRUSHED_STEEL)
    buf.add_cylinder(-0.74, -0.58, 1.26, 1.36, 0.095, status_glow)
    buf.add_cylinder(0.0, 0.04, 0.78, 0.98, 0.52, MAT_AGED_BRASS)
    buf.add_cylinder(0.0, 0.04, 0.96, 1.06, 0.44, MAT_DARK_STEEL)

    hi = buf.shade(seed=3430 if powered else 3431)
    return premultiplied_resize(hi, 192, 192)


def render_fire_control_director_frame(frame_idx: int, total_frames: int = 16) -> Image.Image:
    """Single 192x192 frame of counter-rotating twin optical coincidence rangefinder director."""
    buf = OrthoBuffer(3, 3, ss=128)
    deg = (frame_idx / total_frames) * 360.0
    ar = math.radians(deg)
    counter_deg = (-2.0 * frame_idx / total_frames) * 360.0

    # Armored director turret cupola
    buf.add_cylinder(0.0, 0.04, 1.04, 1.28, 0.34, MAT_CAST_IRON)
    buf.add_cylinder(0.0, 0.04, 1.26, 1.34, 0.24, MAT_AGED_BRASS)

    # Wide horizontal stereo coincidence optical rangefinder boom (rotates smoothly 360 deg)
    buf.add_oriented_box(0.0, 0.04, 1.14, 1.27, 0.86, 0.11, ar, MAT_BRUSHED_STEEL, chamfer=0.04)
    for end_s in (-0.82, 0.82):
        ex, ey = _rot(end_s, 0.0, deg)
        buf.add_cylinder(ex, 0.04 + ey, 1.11, 1.30, 0.135, MAT_AGED_BRASS)
        ox, oy = _rot(end_s, -0.10, deg)
        buf.add_cylinder(ox, 0.04 + oy, 1.14, 1.27, 0.085, MAT_OPTIC_GLASS)

    # Counter-rotating upper azimuth vernier radar/optical vernier vane
    car = math.radians(counter_deg)
    buf.add_oriented_box(0.0, 0.04, 1.34, 1.44, 0.38, 0.065, car, MAT_COPPER, chamfer=0.02)
    vx, vy = _rot(0.0, -0.26, counter_deg)
    buf.add_cylinder(vx, 0.04 + vy, 1.35, 1.47, 0.065, MAT_EMISSIVE_CYAN)

    hi = buf.shade(seed=3450 + frame_idx)
    return premultiplied_resize(hi, 192, 192)


def render_fire_control_director_sheet() -> Image.Image:
    """Pack 16 frames (4x4 of 192x192 = 768x768) for er-fire-control-center-director.png."""
    sheet = Image.new("RGBA", (192 * 4, 192 * 4), (0, 0, 0, 0))
    for f in range(16):
        fim = render_fire_control_director_frame(f, 16)
        col = f % 4
        row = f // 4
        sheet.paste(fim, (col * 192, row * 192))
    return sheet


# ---------------------------------------------------------------------------
# 3. er-mechanical-turret W/E Shaft-Flange Base (2x2) + 3 Turret Icons
# ---------------------------------------------------------------------------
def render_mechanical_turret_base() -> Image.Image:
    """2x2 Cast-steel turret pintle mount with W/E pass-through 6-bolt shaft flanges."""
    buf = OrthoBuffer(2, 2, ss=128)
    buf.add_oriented_box(0.0, 0.04, 0.0, 0.14, 0.84, 0.84, 0.0, MAT_CAST_IRON, chamfer=0.20)
    add_base_bolts(buf, 0.72, 0.14, count=8, mat=MAT_BRUSHED_STEEL)

    # W/E pass-through drive shaft housings at both N and S halves of the 2x2 footprint
    for sy in (-0.46, 0.50):
        buf.add_oriented_box(0.0, sy, 0.10, 0.28, 0.92, 0.14, 0.0, MAT_DARK_STEEL, chamfer=0.03)
        for sx in (-0.88, 0.88):
            buf.add_oriented_box(sx, sy, 0.08, 0.34, 0.075, 0.21, 0.0, MAT_CAST_IRON, chamfer=0.02)
            buf.add_oriented_box(sx * 0.92, sy, 0.13, 0.30, 0.05, 0.15, 0.0, MAT_BRUSHED_STEEL, chamfer=0.01)

    # Central bevel-gear drive collar feeding rotary autocannon pintle
    buf.add_cylinder(0.0, 0.04, 0.14, 0.34, 0.54, MAT_DARK_STEEL)
    buf.add_cylinder(0.0, 0.04, 0.32, 0.44, 0.42, MAT_AGED_BRASS)
    hi = buf.shade(seed=3470)
    return premultiplied_resize(hi, 128, 128)


def render_mechanical_turret_icon() -> Image.Image:
    """64x64 Icon for er-mechanical-turret (shaft-flange pedestal + twin rotary autocannon)."""
    buf = OrthoBuffer(2, 2, ss=128)
    buf.add_oriented_box(0.0, 0.06, 0.0, 0.16, 0.82, 0.80, 0.0, MAT_CAST_IRON, chamfer=0.18)
    # Visible W/E shaft flanges
    buf.add_oriented_box(0.0, 0.06, 0.14, 0.34, 0.94, 0.18, 0.0, MAT_AGED_BRASS, chamfer=0.03)
    for sx in (-0.90, 0.90):
        buf.add_oriented_box(sx, 0.06, 0.10, 0.38, 0.08, 0.25, 0.0, MAT_BRUSHED_STEEL, chamfer=0.02)
    # Armored gun shield & twin rotary autocannon barrels aiming NE/NW isometric
    buf.add_cylinder(0.0, 0.06, 0.18, 0.52, 0.50, MAT_DARK_STEEL)
    buf.add_oriented_box(0.0, 0.04, 0.48, 0.82, 0.36, 0.38, math.radians(28.0), MAT_CAST_IRON, chamfer=0.10)
    for off in (-0.13, 0.13):
        bx0, by0 = _rot(off, -0.20, 28.0)
        bx1, by1 = _rot(off, -0.92, 28.0)
        _add_horizontal_rod(buf, bx0, 0.04 + by0, 0.66, bx1, 0.04 + by1, 0.78, 0.075, MAT_BRUSHED_STEEL, steps=16)
    return make_icon_from_entity(premultiplied_resize(buf.shade(seed=3471), 128, 128))


def render_cryo_turret_icon() -> Image.Image:
    """64x64 Icon for er-cryo-turret (frosted insulated twin-nozzle cryogenic shock turret)."""
    buf = OrthoBuffer(2, 2, ss=128)
    buf.add_oriented_box(0.0, 0.06, 0.0, 0.16, 0.80, 0.80, 0.0, MAT_CAST_IRON, chamfer=0.20)
    buf.add_cylinder(0.0, 0.06, 0.16, 0.48, 0.54, MAT_FROST_STEEL)
    # Twin insulated cryo Dewar flasks on flanks
    for sx in (-0.42, 0.42):
        buf.add_cylinder(sx, 0.14, 0.22, 0.74, 0.20, MAT_FROST_STEEL)
        buf.add_cylinder(sx, 0.14, 0.72, 0.82, 0.14, MAT_EMISSIVE_CYAN)
    # Twin sub-zero expansion nozzles
    buf.add_oriented_box(0.0, 0.02, 0.44, 0.76, 0.30, 0.34, math.radians(-24.0), MAT_DARK_STEEL, chamfer=0.08)
    for off in (-0.12, 0.12):
        nx0, ny0 = _rot(off, -0.22, -24.0)
        nx1, ny1 = _rot(off, -0.84, -24.0)
        _add_horizontal_rod(buf, nx0, 0.04 + ny0, 0.62, nx1, 0.04 + ny1, 0.72, 0.085, MAT_FROST_STEEL, steps=14)
        buf.add_cylinder(nx1, 0.04 + ny1, 0.64, 0.78, 0.105, MAT_EMISSIVE_CYAN)
    return make_icon_from_entity(premultiplied_resize(buf.shade(seed=3472), 128, 128))


def render_heavy_artillery_icon() -> Image.Image:
    """64x64 Icon for er-heavy-artillery (4x4 modular heavy siege howitzer mount)."""
    buf = OrthoBuffer(3, 3, ss=128)
    buf.add_oriented_box(0.0, 0.10, 0.0, 0.20, 1.24, 1.20, 0.0, MAT_CAST_IRON, chamfer=0.28)
    buf.add_cylinder(0.0, 0.10, 0.20, 0.44, 0.92, MAT_DARK_STEEL)
    buf.add_cylinder(0.0, 0.10, 0.42, 0.54, 0.76, MAT_AGED_BRASS)
    # Armored recoil cradle & breech house
    deg = 32.0
    ar = math.radians(deg)
    buf.add_oriented_box(0.0, 0.10, 0.52, 0.98, 0.56, 0.64, ar, MAT_CAST_IRON, chamfer=0.14)
    # Hydro-pneumatic brass recoil cylinders + massive elevated siege barrel
    for side in (-0.24, 0.24):
        rx0, ry0 = _rot(side, 0.10, deg)
        rx1, ry1 = _rot(side, -0.68, deg)
        _add_horizontal_rod(buf, rx0, 0.10 + ry0, 0.92, rx1, 0.10 + ry1, 1.16, 0.095, MAT_AGED_BRASS, steps=16)
    bx0, by0 = _rot(0.0, 0.16, deg)
    bx1, by1 = _rot(0.0, -1.32, deg)
    _add_horizontal_rod(buf, bx0, 0.10 + by0, 0.80, bx1, 0.10 + by1, 1.46, 0.165, MAT_BRUSHED_STEEL, steps=26)
    buf.add_cylinder(bx1, 0.10 + by1, 1.34, 1.56, 0.20, MAT_DARK_STEEL)
    return make_icon_from_entity(premultiplied_resize(buf.shade(seed=3473), 192, 192))


# ---------------------------------------------------------------------------
# Manifest Registration
# ---------------------------------------------------------------------------
def update_manifest() -> None:
    if not MANIFEST_PATH.is_file():
        return
    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    entities = manifest.setdefault("entities", {})
    icons = manifest.setdefault("icons", {})
    sprites = manifest.setdefault("sprites", {})

    for ent_id, domain, tw, th in (
        ("er-prism-tower", "optics", 2, 2),
        ("er-fire-control-center", "control", 3, 3),
    ):
        pw, ph = tw * 64, th * 64
        entities[ent_id] = {
            "domain": domain,
            "tile_w": tw,
            "tile_h": th,
            "width": pw,
            "height": ph,
            "scale": 0.5,
            "shift": [0.0, 0.0],
            "filename": f"__engineering-revolution__/graphics/entity/{ent_id}.png",
            "shadow": {
                "filename": f"__engineering-revolution__/graphics/entity/{ent_id}-shadow.png",
                "width": pw,
                "height": ph,
                "scale": 0.5,
                "shift": [0.2, 0.1],
                "draw_as_shadow": True,
            },
            "icon": f"__engineering-revolution__/graphics/icons/{ent_id}.png",
            "icon_size": 64,
            "directions": None,
        }
        icons[ent_id] = {
            "kind": "entity",
            "filename": f"__engineering-revolution__/graphics/icons/{ent_id}.png",
            "icon_size": 64,
            "width": 64,
            "height": 64,
        }

    for icon_id in ("er-mechanical-turret", "er-cryo-turret", "er-heavy-artillery"):
        icons[icon_id] = {
            "kind": "entity",
            "filename": f"__engineering-revolution__/graphics/icons/{icon_id}.png",
            "icon_size": 64,
            "width": 64,
            "height": 64,
        }

    for v in range(8):
        stem = f"er-prism-tower-v{v}"
        sprites[stem] = {
            "filename": f"__engineering-revolution__/graphics/entity/{stem}.png",
            "rel_path": f"graphics/entity/{stem}.png",
            "width": 128,
            "height": 128,
            "is_shadow": False,
        }
        sh_stem = f"{stem}-shadow"
        sprites[sh_stem] = {
            "filename": f"__engineering-revolution__/graphics/entity/{sh_stem}.png",
            "rel_path": f"graphics/entity/{sh_stem}.png",
            "width": 128,
            "height": 128,
            "is_shadow": True,
        }

    for stem, w, h in (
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

    sprites["er-fire-control-center-director"] = {
        "filename": "__engineering-revolution__/graphics/entity/er-fire-control-center-director.png",
        "rel_path": "graphics/entity/er-fire-control-center-director.png",
        "width": 768,
        "height": 768,
        "is_shadow": False,
    }

    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")


def main() -> int:
    ENTITY_DIR.mkdir(parents=True, exist_ok=True)
    ICONS_DIR.mkdir(parents=True, exist_ok=True)

    # 1. er-prism-tower (2x2 base + 8-way full tower variations v0..v7 + icon)
    prism_base = render_prism_tower_base()
    save_entity_and_shadow("er-prism-tower", prism_base)
    prism_ne = None
    for v, deg in enumerate(DIR8_ANGLES_DEG):
        cim = render_prism_tower_crown(deg, v)
        full_v = prism_base.copy()
        full_v.alpha_composite(cim, (0, 0))
        save_entity_and_shadow(f"er-prism-tower-v{v}", full_v)
        if v == 1:  # NE 45-deg crown makes a super readable isometric icon!
            prism_ne = full_v
    assert prism_ne is not None
    make_icon_from_entity(prism_ne).save(ICONS_DIR / "er-prism-tower.png", optimize=True)

    # 2. er-fire-control-center (3x3 ON/OFF bunker + 16f 768x768 director sheet + icon)
    fcc_on = render_fire_control_bunker(powered=True)
    fcc_off = render_fire_control_bunker(powered=False)
    save_entity_and_shadow("er-fire-control-center", fcc_on)
    save_entity_and_shadow("er-fire-control-center-off", fcc_off)
    director_sheet = render_fire_control_director_sheet()
    director_sheet.save(ENTITY_DIR / "er-fire-control-center-director.png", optimize=True)
    fcc_preview = fcc_on.copy()
    fcc_preview.alpha_composite(director_sheet.crop((192, 0, 384, 192)), (0, 0))
    make_icon_from_entity(fcc_preview).save(ICONS_DIR / "er-fire-control-center.png", optimize=True)

    # 3. er-mechanical-turret W/E shaft-flange base + 3 turret 64x64 icons
    mt_base = render_mechanical_turret_base()
    save_entity_and_shadow("er-mechanical-turret-base", mt_base)
    render_mechanical_turret_icon().save(ICONS_DIR / "er-mechanical-turret.png", optimize=True)
    render_cryo_turret_icon().save(ICONS_DIR / "er-cryo-turret.png", optimize=True)
    render_heavy_artillery_icon().save(ICONS_DIR / "er-heavy-artillery.png", optimize=True)

    update_manifest()
    print("[build_defense_sprites] Built prism-tower (8-way), fire-control-center (16f), turret base & 5 defense icons.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
