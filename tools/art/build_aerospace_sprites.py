#!/usr/bin/env python3
"""
Deterministic 3D Orthographic Industrial Sprite & Icon Generator
for PR-4e (Issue #38: Modular 4-Building Ground Launch Complex & Rocket Victory).

Renders at 2x supersampling (128 px/tile) using the 45-degree Factorio orthographic
3D heightfield PBR shader (sand-cast iron, structural steel gantries, aged brass fittings,
frosted cryogenic propellant manifolds, white aerospace stage hulls, reinforced concrete
aprons, 315-deg NW directional sun + sky fill, and projected ground shadows), downsampled
in premultiplied-alpha space to 64 px/tile and registered in mod/graphics/manifest.json.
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
    MAT_AGED_BRASS,
    MAT_BRUSHED_STEEL,
    MAT_CAST_IRON,
    MAT_COPPER,
    MAT_DARK_STEEL,
    MAT_EMISSIVE_AMBER,
    MAT_EMISSIVE_CYAN,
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

# Aerospace industrial palette extensions
MAT_AEROSPACE_WHITE = 15
MAT_CONCRETE_APRON = 16
MAT_CRIMSON_GANTRY = 17
MAT_FROST_PIPE = 18
MAT_EMISSIVE_GREEN = 19

PALETTE[MAT_AEROSPACE_WHITE] = (np.array([0.82, 0.83, 0.85]), 0.30, 0.38)
PALETTE[MAT_CONCRETE_APRON] = (np.array([0.33, 0.33, 0.31]), 0.72, 0.12)
PALETTE[MAT_CRIMSON_GANTRY] = (np.array([0.70, 0.22, 0.16]), 0.36, 0.34)
PALETTE[MAT_FROST_PIPE] = (np.array([0.62, 0.82, 0.92]), 0.24, 0.55)
PALETTE[MAT_EMISSIVE_GREEN] = (np.array([0.24, 0.80, 0.38]), 0.20, 0.40)

DIR4_KEYS = [("n", 0.0), ("e", 90.0), ("s", 180.0), ("w", 270.0)]

AEROSPACE_ENTITY_SPECS: list[tuple[str, int, int, bool]] = [
    ("er-rocket-assembly-bay", 5, 5, False),
    ("er-propellant-umbilical", 3, 3, True),
    ("er-launch-control-station", 3, 3, False),
]

AEROSPACE_EXTRA_ICONS: list[tuple[str, str]] = [
    ("er-launch-pad", "entity"),
    ("er-rocket-stage", "item"),
    ("er-orbital-payload", "item"),
    ("er-orbital-telemetry", "item"),
    ("er-conditioned-propellant", "fluid"),
]


def _rot(x: float, y: float, deg: float) -> tuple[float, float]:
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return (x * ca - y * sa, x * sa + y * ca)


def render_rocket_assembly_bay() -> Image.Image:
    """5x5 High-bay structural steel gantry with overhead bridge crane & cylindrical rocket stage."""
    buf = OrthoBuffer(5, 5, ss=128)

    # Reinforced concrete assembly floor & steel rail foundation
    buf.add_oriented_box(0.0, 0.06, 0.0, 0.16, 2.34, 2.34, 0.0, MAT_CONCRETE_APRON, chamfer=0.18)
    buf.add_oriented_box(0.0, 0.06, 0.16, 0.26, 2.16, 2.12, 0.0, MAT_CAST_IRON, chamfer=0.14)
    add_base_bolts(buf, 2.12, 0.18, count=12, mat=MAT_BRUSHED_STEEL)

    # W/E Hydraulic & lubricant pipe flanges at (-2.3, 0) and (+2.3, 0)
    for sx in (-1.0, 1.0):
        buf.add_oriented_box(sx * 2.18, 0.04, 0.16, 0.56, 0.24, 0.34, 0.0, MAT_CAST_IRON, chamfer=0.05)
        buf.add_cylinder(sx * 2.28, 0.04, 0.24, 0.58, 0.22, MAT_AGED_BRASS)
        buf.add_cylinder(sx * 2.36, 0.04, 0.28, 0.54, 0.16, MAT_COPPER)

    # Twin heavy V-cradle stage jigs holding a horizontal multi-ring cylindrical rocket stage
    for cy in (-1.05, 0.0, 1.05):
        buf.add_oriented_box(0.0, 0.06 + cy, 0.26, 0.56, 0.92, 0.18, 0.0, MAT_DARK_STEEL, chamfer=0.04)
        buf.add_oriented_box(0.0, 0.06 + cy, 0.52, 0.68, 0.72, 0.14, 0.0, MAT_AGED_BRASS, chamfer=0.03)

    # Cylindrical aerospace stage body laid N-S along assembly bay centerline (approximated via dense stacked cylinders/ribs)
    for step in range(-18, 19):
        sy = 0.06 + step * 0.085
        is_ring = (step % 6 == 0)
        mat = MAT_AGED_BRASS if is_ring else (MAT_CRIMSON_GANTRY if abs(step) >= 15 else MAT_AEROSPACE_WHITE)
        rad = 0.58 if is_ring else 0.54
        buf.add_oriented_box(0.0, sy, 0.54, 0.54 + rad * 1.45, rad, 0.06, 0.0, mat, chamfer=0.14)

    # Aft engine bell nozzle at South end of stage
    buf.add_cylinder(0.0, 1.78, 0.58, 1.16, 0.42, MAT_TUNGSTEN, r_inner=0.22)
    buf.add_cylinder(0.0, 1.62, 0.66, 1.14, 0.30, MAT_COPPER)

    # 6 Heavy High-Bay Structural Gantry Columns (3 West, 3 East) + Longitudinal Runway Beams
    for sx in (-1.78, 1.78):
        for sy in (-1.72, 0.04, 1.80):
            buf.add_oriented_box(sx, sy, 0.26, 2.05, 0.22, 0.22, 0.0, MAT_CAST_IRON, chamfer=0.04)
            buf.add_oriented_box(sx, sy, 0.95, 1.12, 0.25, 0.25, 0.0, MAT_CRIMSON_GANTRY, chamfer=0.04)
            buf.add_oriented_box(sx, sy, 1.92, 2.10, 0.26, 0.26, 0.0, MAT_AGED_BRASS, chamfer=0.04)
        # Overhead crane runway girder along N-S
        buf.add_oriented_box(sx, 0.04, 1.96, 2.18, 0.18, 1.96, 0.0, MAT_BRUSHED_STEEL, chamfer=0.04)

    # Overhead Travelling Bridge Crane Girder + Hoist Trolley + Welding Arc Ports
    for gy in (-0.38, 0.18):
        buf.add_oriented_box(0.0, gy, 2.08, 2.30, 1.94, 0.16, 0.0, MAT_CRIMSON_GANTRY, chamfer=0.04)
    buf.add_oriented_box(-0.18, -0.10, 2.16, 2.46, 0.44, 0.42, 0.0, MAT_CAST_IRON, chamfer=0.06)
    buf.add_cylinder(-0.18, -0.10, 1.38, 2.20, 0.11, MAT_AGED_BRASS)
    buf.add_cylinder(0.62, 0.18, 1.20, 1.36, 0.12, MAT_EMISSIVE_AMBER)
    buf.add_cylinder(-0.62, -0.52, 1.20, 1.36, 0.10, MAT_EMISSIVE_CYAN)

    return premultiplied_resize(buf.shade(seed=3801), 5 * 64, 5 * 64)


def render_propellant_umbilical(deg: float, seed_off: int) -> Image.Image:
    """3x3 Rotatable Propellant Umbilical Tower: Wx2 fuel/oxidizer intakes, cryo pumps, N conditioned boom."""
    buf = OrthoBuffer(3, 3, ss=128)
    ar = math.radians(deg)

    # Base concrete & cast-iron skid
    buf.add_oriented_box(0.0, 0.05, 0.0, 0.16, 1.36, 1.36, ar, MAT_CONCRETE_APRON, chamfer=0.14)
    buf.add_oriented_box(0.0, 0.05, 0.16, 0.28, 1.22, 1.22, ar, MAT_CAST_IRON, chamfer=0.10)
    add_base_bolts(buf, 1.18, 0.18, count=8, mat=MAT_BRUSHED_STEEL)

    # Wx2 Intake Flanges at (-1.28, -0.95) and (-1.28, +0.95) in North-facing local space
    for ly, mat_pipe in ((-0.88, MAT_COPPER), (0.88, MAT_FROST_PIPE)):
        px, py = _rot(-1.18, ly, deg)
        buf.add_oriented_box(px, 0.05 + py, 0.20, 0.56, 0.24, 0.22, ar, MAT_CAST_IRON, chamfer=0.04)
        nx, ny = _rot(-1.32, ly, deg)
        buf.add_cylinder(nx, 0.05 + ny, 0.26, 0.58, 0.19, mat_pipe)

    # East Coolant Return Flange at (+1.28, 0.0)
    ex, ey = _rot(1.24, 0.0, deg)
    buf.add_oriented_box(ex, 0.05 + ey, 0.20, 0.52, 0.22, 0.22, ar, MAT_AGED_BRASS, chamfer=0.04)

    # North Conditioned Propellant Output Manifold & Umbilical Swing-Arm Boom toward (0, -1.34)
    ox, oy = _rot(0.0, -1.24, deg)
    buf.add_oriented_box(ox, 0.05 + oy, 0.20, 0.64, 0.30, 0.24, ar, MAT_CRIMSON_GANTRY, chamfer=0.05)
    fx, fy = _rot(0.0, -1.35, deg)
    buf.add_cylinder(fx, 0.05 + fy, 0.28, 0.66, 0.22, MAT_FROST_PIPE)

    # Twin Pressurized Cryo-Conditioning Accumulator Tanks & Reciprocating Pump Cylinders
    for lx, mat_tank in ((-0.56, MAT_FROST_PIPE), (0.56, MAT_AEROSPACE_WHITE)):
        tx, ty = _rot(lx, 0.32, deg)
        buf.add_cylinder(tx, 0.05 + ty, 0.28, 1.38, 0.36, mat_tank)
        buf.add_cylinder(tx, 0.05 + ty, 0.76, 0.88, 0.39, MAT_AGED_BRASS)
        buf.add_cylinder(tx, 0.05 + ty, 1.34, 1.50, 0.24, MAT_BRUSHED_STEEL)

    # Central Lattice Umbilical Tower Pylon & Extending North Swing Arm
    tx0, ty0 = _rot(0.0, -0.18, deg)
    buf.add_oriented_box(tx0, 0.05 + ty0, 0.28, 1.92, 0.34, 0.34, ar, MAT_CRIMSON_GANTRY, chamfer=0.06)
    buf.add_oriented_box(tx0, 0.05 + ty0, 1.05, 1.20, 0.40, 0.40, ar, MAT_BRUSHED_STEEL, chamfer=0.05)
    bx, by = _rot(0.0, -0.72, deg)
    buf.add_oriented_box(bx, 0.05 + by, 1.56, 1.76, 0.18, 0.62, ar, MAT_AGED_BRASS, chamfer=0.04)
    buf.add_cylinder(tx0, 0.05 + ty0, 1.90, 2.04, 0.14, MAT_EMISSIVE_CYAN)

    return premultiplied_resize(buf.shade(seed=3810 + seed_off), 3 * 64, 3 * 64)


def render_launch_control_station() -> Image.Image:
    """3x3 Reinforced Launch Control Blockhouse with Roof Telemetry Tracking Dish & R/G Terminals."""
    buf = OrthoBuffer(3, 3, ss=128)

    # Blast-resistant sloped concrete & cast-iron blockhouse bunker
    buf.add_oriented_box(0.0, 0.06, 0.0, 0.18, 1.38, 1.38, 0.0, MAT_CONCRETE_APRON, chamfer=0.16)
    buf.add_oriented_box(0.0, 0.08, 0.18, 0.88, 1.18, 1.10, 0.0, MAT_CAST_IRON, chamfer=0.18)
    buf.add_oriented_box(0.0, 0.06, 0.84, 1.02, 1.06, 0.98, 0.0, MAT_DARK_STEEL, chamfer=0.14)
    add_base_bolts(buf, 1.22, 0.18, count=8, mat=MAT_BRUSHED_STEEL)

    # Armored observation & telemetry console windows along South face
    for wx, mat_win in ((-0.52, MAT_EMISSIVE_GREEN), (0.0, MAT_EMISSIVE_CYAN), (0.52, MAT_EMISSIVE_AMBER)):
        buf.add_oriented_box(wx, 1.06, 0.46, 0.72, 0.20, 0.14, 0.0, mat_win, chamfer=0.03)

    # South Red & Green circuit telemetry terminal lugs
    for sx, mat_lug in ((-0.88, MAT_CRIMSON_GANTRY), (0.88, MAT_EMISSIVE_GREEN)):
        buf.add_cylinder(sx, 1.18, 0.18, 0.48, 0.11, MAT_AGED_BRASS)
        buf.add_cylinder(sx, 1.18, 0.46, 0.58, 0.08, mat_lug)

    # Roof Azimuth Pedestal + Tilted Parabolic S-Band Telemetry Dish + Brass Feed Horn
    buf.add_cylinder(-0.18, -0.06, 1.00, 1.44, 0.34, MAT_AGED_BRASS)
    buf.add_cylinder(-0.18, -0.06, 1.40, 1.66, 0.20, MAT_BRUSHED_STEEL)
    buf.add_tilted_slab(
        -0.18,
        -0.14,
        1.78,
        1.16,
        1.06,
        0.10,
        math.radians(28.0),
        math.radians(40.0),
        MAT_AGED_BRASS,
        round_disc=True,
    )
    buf.add_tilted_slab(
        -0.16,
        -0.16,
        1.82,
        1.02,
        0.94,
        0.07,
        math.radians(28.0),
        math.radians(40.0),
        MAT_AEROSPACE_WHITE,
        round_disc=True,
    )
    buf.add_cylinder(0.06, -0.34, 1.98, 2.24, 0.10, MAT_COPPER)
    buf.add_cylinder(0.06, -0.34, 2.22, 2.34, 0.07, MAT_EMISSIVE_CYAN)

    # Secondary auxiliary whip antenna mast on NE roof corner
    buf.add_cylinder(0.74, -0.56, 1.00, 2.08, 0.08, MAT_BRUSHED_STEEL)
    buf.add_cylinder(0.74, -0.56, 2.04, 2.18, 0.11, MAT_EMISSIVE_AMBER)

    return premultiplied_resize(buf.shade(seed=3820), 3 * 64, 3 * 64)


def render_launch_pad_icon() -> Image.Image:
    """64x64 Icon for 9x9 Modular Heavy Launch Pad: flame trench, strongback tower & multi-stage rocket."""
    buf = OrthoBuffer(3, 3, ss=128)
    buf.add_oriented_box(0.0, 0.10, 0.0, 0.24, 1.32, 1.26, 0.0, MAT_CONCRETE_APRON, chamfer=0.16)
    buf.add_oriented_box(0.0, 0.12, 0.22, 0.36, 0.92, 0.88, 0.0, MAT_DARK_STEEL, chamfer=0.10)
    # Strongback service erector tower on West side
    buf.add_oriented_box(-0.74, -0.10, 0.24, 2.26, 0.24, 0.26, 0.0, MAT_CRIMSON_GANTRY, chamfer=0.05)
    buf.add_oriented_box(-0.36, -0.10, 1.62, 1.78, 0.38, 0.14, 0.0, MAT_AGED_BRASS, chamfer=0.03)
    # Upright multi-stage orbital vehicle centered on pad
    buf.add_cylinder(0.16, 0.08, 0.32, 1.48, 0.38, MAT_AEROSPACE_WHITE)
    buf.add_cylinder(0.16, 0.08, 0.92, 1.06, 0.40, MAT_AGED_BRASS)
    buf.add_cylinder(0.16, 0.08, 1.48, 1.98, 0.30, MAT_AEROSPACE_WHITE)
    buf.add_cylinder(0.16, 0.08, 1.98, 2.34, 0.18, MAT_CRIMSON_GANTRY)
    buf.add_cylinder(0.16, 0.16, 0.24, 0.44, 0.44, MAT_EMISSIVE_AMBER)
    return make_icon_from_entity(premultiplied_resize(buf.shade(seed=3830), 192, 192))


def render_rocket_stage_icon() -> Image.Image:
    """64x64 Icon for Modular Rocket Stage: white aerospace hull cylinder, brass interstage & engine bell."""
    buf = OrthoBuffer(2, 2, ss=128)
    buf.add_cylinder(0.0, 0.10, 0.10, 0.38, 0.46, MAT_TUNGSTEN, r_inner=0.20)
    buf.add_cylinder(0.0, 0.06, 0.36, 1.36, 0.52, MAT_AEROSPACE_WHITE)
    buf.add_cylinder(0.0, 0.06, 0.78, 0.92, 0.55, MAT_AGED_BRASS)
    buf.add_cylinder(0.0, 0.06, 1.32, 1.50, 0.54, MAT_CRIMSON_GANTRY)
    buf.add_cylinder(0.0, 0.06, 1.46, 1.58, 0.36, MAT_BRUSHED_STEEL)
    return make_icon_from_entity(premultiplied_resize(buf.shade(seed=3831), 128, 128))


def render_orbital_payload_icon() -> Image.Image:
    """64x64 Icon for Orbital Telemetry Payload: brass/silver bus, solar wings & high-gain dish."""
    buf = OrthoBuffer(2, 2, ss=128)
    # Solar panel wings W-E
    buf.add_oriented_box(0.0, 0.04, 0.58, 0.70, 0.92, 0.28, math.radians(14.0), MAT_EMISSIVE_CYAN, chamfer=0.04)
    buf.add_oriented_box(0.0, 0.04, 0.56, 0.72, 0.94, 0.06, math.radians(14.0), MAT_AGED_BRASS, chamfer=0.02)
    # Octagonal gold/brass spacecraft bus
    buf.add_oriented_box(0.0, 0.06, 0.24, 1.06, 0.40, 0.40, 0.0, MAT_AGED_BRASS, chamfer=0.14)
    buf.add_cylinder(0.0, 0.06, 1.04, 1.32, 0.34, MAT_SILVER_MIRROR)
    buf.add_cylinder(0.0, 0.06, 1.30, 1.56, 0.10, MAT_COPPER)
    return make_icon_from_entity(premultiplied_resize(buf.shade(seed=3832), 128, 128))


def render_orbital_telemetry_icon() -> Image.Image:
    """64x64 Icon for Orbital Telemetry Package: armored flight-data reel canister with cyan optical core."""
    buf = OrthoBuffer(2, 2, ss=128)
    buf.add_oriented_box(0.0, 0.06, 0.12, 0.96, 0.58, 0.48, math.radians(-12.0), MAT_CAST_IRON, chamfer=0.12)
    buf.add_oriented_box(0.0, 0.06, 0.30, 0.86, 0.62, 0.34, math.radians(-12.0), MAT_AGED_BRASS, chamfer=0.08)
    buf.add_cylinder(-0.18, 0.04, 0.92, 1.14, 0.22, MAT_EMISSIVE_CYAN)
    buf.add_cylinder(0.22, 0.08, 0.92, 1.14, 0.18, MAT_EMISSIVE_AMBER)
    return make_icon_from_entity(premultiplied_resize(buf.shade(seed=3833), 128, 128))


def render_conditioned_propellant_icon() -> Image.Image:
    """64x64 Icon for Conditioned Rocket Propellant fluid: frosted cryo bipropellant vessel & gauge."""
    buf = OrthoBuffer(2, 2, ss=128)
    buf.add_cylinder(-0.24, 0.08, 0.14, 1.28, 0.38, MAT_FROST_PIPE)
    buf.add_cylinder(0.28, 0.04, 0.14, 1.16, 0.32, MAT_COPPER)
    buf.add_oriented_box(0.02, 0.06, 0.64, 0.80, 0.52, 0.16, 0.0, MAT_AGED_BRASS, chamfer=0.04)
    buf.add_cylinder(-0.24, 0.08, 1.26, 1.44, 0.20, MAT_EMISSIVE_CYAN)
    return make_icon_from_entity(premultiplied_resize(buf.shade(seed=3834), 128, 128))


def save_entity_and_shadow(stem: str, im: Image.Image) -> None:
    im.save(ENTITY_DIR / f"{stem}.png", optimize=True)
    build_ground_shadow(im).save(ENTITY_DIR / f"{stem}-shadow.png", optimize=True)


def update_manifest() -> None:
    if not MANIFEST_PATH.is_file():
        return
    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    entities = manifest.setdefault("entities", {})
    icons = manifest.setdefault("icons", {})

    for ent_id, tw, th, directional in AEROSPACE_ENTITY_SPECS:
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
            "domain": "endgame",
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

    for icon_id, kind in AEROSPACE_EXTRA_ICONS:
        icons[icon_id] = {
            "kind": kind,
            "filename": f"__engineering-revolution__/graphics/icons/{icon_id}.png",
            "icon_size": 64,
            "width": 64,
            "height": 64,
        }

    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")


def main() -> int:
    for d in (ENTITY_DIR, ICONS_DIR):
        d.mkdir(parents=True, exist_ok=True)

    # 1. er-rocket-assembly-bay (5x5)
    bay_im = render_rocket_assembly_bay()
    save_entity_and_shadow("er-rocket-assembly-bay", bay_im)
    make_icon_from_entity(bay_im).save(ICONS_DIR / "er-rocket-assembly-bay.png", optimize=True)

    # 2. er-propellant-umbilical (3x3 directional N/E/S/W)
    north_umb = None
    for idx, (d_key, deg) in enumerate(DIR4_KEYS):
        umb_im = render_propellant_umbilical(deg, idx)
        save_entity_and_shadow(f"er-propellant-umbilical-{d_key}", umb_im)
        if d_key == "n":
            north_umb = umb_im
    assert north_umb is not None
    save_entity_and_shadow("er-propellant-umbilical", north_umb)
    make_icon_from_entity(north_umb).save(ICONS_DIR / "er-propellant-umbilical.png", optimize=True)

    # 3. er-launch-control-station (3x3)
    ctrl_im = render_launch_control_station()
    save_entity_and_shadow("er-launch-control-station", ctrl_im)
    make_icon_from_entity(ctrl_im).save(ICONS_DIR / "er-launch-control-station.png", optimize=True)

    # 4. Launch Pad, Rocket Stage, Orbital Payload, Telemetry & Conditioned Propellant 64x64 Icons
    render_launch_pad_icon().save(ICONS_DIR / "er-launch-pad.png", optimize=True)
    render_rocket_stage_icon().save(ICONS_DIR / "er-rocket-stage.png", optimize=True)
    render_orbital_payload_icon().save(ICONS_DIR / "er-orbital-payload.png", optimize=True)
    render_orbital_telemetry_icon().save(ICONS_DIR / "er-orbital-telemetry.png", optimize=True)
    render_conditioned_propellant_icon().save(ICONS_DIR / "er-conditioned-propellant.png", optimize=True)

    update_manifest()
    print("[build_aerospace_sprites] Built aerospace launch complex entities, shadows, 4-way umbilical & 8 icons.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
