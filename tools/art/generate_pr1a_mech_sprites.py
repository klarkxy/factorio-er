#!/usr/bin/env python3
"""
Deterministic procedural industrial sprite & animation strip generator for PR-1a (#20, #21).
Generates:
  - 16-mask auto-connecting er-shaft static housings + shadows + 16-frame keyway/bevel rotor strips
  - er-underground-shaft, er-gearbox (+ 16f meshing 2:1 spur-gear rotor), er-hand-crank (+ 16f crank),
    er-windmill (+ 16f multi-blade rotor), er-large-windmill (+ 16f heavy 3-blade rotor),
    er-combustion-engine (+ 16f crank/flywheel), er-high-pressure-turbine (4-dir 3x5 casings + shadows),
    er-mechanical-inserter, er-long-mechanical-inserter, er-mech-drive icons & sprites.
Does NOT touch mod/graphics/manifest.json or any existing v0.1.0 validated PNGs.
"""

from __future__ import annotations

import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
ENTITY_DIR = ROOT / "mod" / "graphics" / "entity"
ICONS_DIR = ROOT / "mod" / "graphics" / "icons"

# Heavy Factorio weathered industrial palette
IRON_DARK = (38, 41, 45, 255)
IRON_MID = (58, 63, 68, 255)
IRON_LIGHT = (96, 103, 110, 255)
IRON_EDGE = (128, 136, 144, 255)
STEEL_DARK = (74, 80, 86, 255)
STEEL_MID = (138, 146, 154, 255)
STEEL_HI = (196, 204, 212, 255)
KEYWAY_DARK = (26, 29, 32, 255)
BRASS_DARK = (104, 78, 38, 255)
BRASS_MID = (154, 120, 66, 255)
BRASS_HI = (204, 168, 102, 255)
TIMBER_DARK = (58, 42, 28, 255)
TIMBER_MID = (88, 64, 42, 255)
COPPER_MID = (168, 96, 62, 255)
OCHRE_ACCENT = (164, 108, 42, 255)
RED_ACCENT = (148, 54, 44, 255)


def make_shadow(img: Image.Image, dx: int = 5, dy: int = 4) -> Image.Image:
    """Create Factorio-style feathered ground shadow RGBA=(0,0,0,alpha) with transparent 1px border."""
    w, h = img.size
    alpha = np.array(img)[:, :, 3]
    sh = Image.new("L", (w, h), 0)
    src_mask = Image.fromarray((alpha > 24).astype(np.uint8) * 170, mode="L")
    sh.paste(src_mask, (dx, dy))
    sh = sh.filter(ImageFilter.GaussianBlur(radius=1.6))
    arr = np.array(sh, dtype=np.uint8)
    arr[0, :] = 0
    arr[-1, :] = 0
    arr[:, 0] = 0
    arr[:, -1] = 0
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[:, :, 3] = arr
    return Image.fromarray(out, mode="RGBA")


def make_strip_shadow(strip: Image.Image, frames: int, dx: int = 5, dy: int = 4) -> Image.Image:
    fw = strip.width // frames
    fh = strip.height
    out = Image.new("RGBA", (strip.width, fh), (0, 0, 0, 0))
    for i in range(frames):
        cell = strip.crop((i * fw, 0, (i + 1) * fw, fh))
        out.paste(make_shadow(cell, dx=dx, dy=dy), (i * fw, 0))
    return out


def add_rivets(draw: ImageDraw.ImageDraw, pts: list[tuple[int, int]], color=BRASS_HI) -> None:
    for x, y in pts:
        draw.rectangle([x - 1, y - 1, x + 1, y + 1], fill=IRON_DARK)
        draw.point((x, y), fill=color)


def draw_flange_edge(draw: ImageDraw.ImageDraw, cx: int, cy: int, side: str) -> None:
    """Draw 6-bolt cast-iron mechanical port flange flush to exact tile boundary (0 px seam gap)."""
    if side == "N":
        draw.rectangle([cx - 11, 0, cx + 11, 5], fill=IRON_MID, outline=IRON_DARK)
        draw.line([cx - 10, 1, cx + 10, 1], fill=IRON_EDGE)
        add_rivets(draw, [(cx - 8, 3), (cx + 8, 3)])
    elif side == "S":
        draw.rectangle([cx - 11, cy * 2 - 6, cx + 11, cy * 2 - 1], fill=IRON_MID, outline=IRON_DARK)
        draw.line([cx - 10, cy * 2 - 5, cx + 10, cy * 2 - 5], fill=IRON_EDGE)
        add_rivets(draw, [(cx - 8, cy * 2 - 3), (cx + 8, cy * 2 - 3)])
    elif side == "W":
        draw.rectangle([0, cy - 11, 5, cy + 11], fill=IRON_MID, outline=IRON_DARK)
        draw.line([1, cy - 10, 1, cy + 10], fill=IRON_EDGE)
        add_rivets(draw, [(3, cy - 8), (3, cy + 8)])
    elif side == "E":
        draw.rectangle([cx * 2 - 6, cy - 11, cx * 2 - 1, cy + 11], fill=IRON_MID, outline=IRON_DARK)
        draw.line([cx * 2 - 5, cy - 10, cx * 2 - 5, cy + 10], fill=IRON_EDGE)
        add_rivets(draw, [(cx * 2 - 3, cy - 8), (cx * 2 - 3, cy + 8)])


def build_shaft_16_masks() -> None:
    """Generate er-shaft-mask-{0..15}.png, shadows, and 16-frame er-shaft-rotor-{0..15}.png."""
    frames = 16
    for mask in range(16):
        has_n = bool(mask & 1)
        has_e = bool(mask & 2)
        has_s = bool(mask & 4)
        has_w = bool(mask & 8)
        has_vert = has_n or has_s
        has_horz = has_e or has_w
        is_turn = (has_vert and has_horz) or (mask == 0)

        # 1. Static Housing (64x64)
        im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)

        # Cast-iron floor pedestal cradle
        d.rounded_rectangle([18, 20, 46, 46], radius=4, fill=IRON_DARK, outline=IRON_MID)
        d.rounded_rectangle([20, 22, 44, 44], radius=3, fill=IRON_MID)
        add_rivets(d, [(22, 24), (42, 24), (22, 42), (42, 42)])

        if is_turn:
            # Open-top bevel-gear oil-bath cradle
            d.rounded_rectangle([16, 16, 48, 48], radius=5, fill=IRON_DARK, outline=IRON_LIGHT)
            d.ellipse([20, 20, 44, 44], fill=(28, 30, 33, 255), outline=BRASS_DARK)
        else:
            # Pillow-block journal bearing saddle
            if has_vert:
                d.rectangle([21, 26, 43, 38], fill=IRON_LIGHT, outline=IRON_DARK)
                d.rectangle([24, 28, 40, 36], fill=BRASS_MID, outline=BRASS_DARK)
            else:
                d.rectangle([26, 21, 38, 43], fill=IRON_LIGHT, outline=IRON_DARK)
                d.rectangle([28, 24, 36, 40], fill=BRASS_MID, outline=BRASS_DARK)

        # Edge bolted flanges on connected sides (flush to pixel 0 / 63!)
        if has_n:
            draw_flange_edge(d, 32, 32, "N")
        if has_s:
            draw_flange_edge(d, 32, 32, "S")
        if has_w:
            draw_flange_edge(d, 32, 32, "W")
        if has_e:
            draw_flange_edge(d, 32, 32, "E")

        # Distinct capped bronze bearing stub on unconnected dead-ends
        if mask == 0:
            d.ellipse([25, 25, 39, 39], fill=BRASS_MID, outline=BRASS_HI)
        elif mask in (1, 2, 4, 8):
            if not has_s and has_n:
                d.rounded_rectangle([24, 34, 40, 43], radius=2, fill=BRASS_MID, outline=IRON_DARK)
            elif not has_n and has_s:
                d.rounded_rectangle([24, 21, 40, 30], radius=2, fill=BRASS_MID, outline=IRON_DARK)
            elif not has_e and has_w:
                d.rounded_rectangle([34, 24, 43, 40], radius=2, fill=BRASS_MID, outline=IRON_DARK)
            elif not has_w and has_e:
                d.rounded_rectangle([21, 24, 30, 40], radius=2, fill=BRASS_MID, outline=IRON_DARK)

        # Keep 4 corner pixels strictly transparent for validator safety
        for cx, cy in ((0, 0), (63, 0), (0, 63), (63, 63)):
            im.putpixel((cx, cy), (0, 0, 0, 0))

        im.save(ENTITY_DIR / f"er-shaft-mask-{mask}.png", optimize=True)
        make_shadow(im, dx=4, dy=3).save(ENTITY_DIR / f"er-shaft-mask-{mask}-shadow.png", optimize=True)

        # 2. 16-Frame Rotor Strip (1024x64) with unmistakable machined keyways & bevel teeth
        strip = Image.new("RGBA", (64 * frames, 64), (0, 0, 0, 0))
        sd = ImageDraw.Draw(strip)
        for f in range(frames):
            ox = f * 64
            theta = (2.0 * math.pi * f) / frames

            # Draw vertical steel rod segments (flush to y=0 if has_n, y=63 if has_s)
            if has_n or has_s or mask == 0:
                y0 = 0 if has_n else (26 if mask == 0 else 28)
                y1 = 63 if has_s else (38 if mask == 0 else 36)
                for dx in range(-6, 7):
                    norm = dx / 6.0
                    shade = 0.55 + 0.45 * math.cos(norm * 1.3 - 0.35)
                    col = (
                        int(STEEL_DARK[0] + (STEEL_HI[0] - STEEL_DARK[0]) * shade),
                        int(STEEL_DARK[1] + (STEEL_HI[1] - STEEL_DARK[1]) * shade),
                        int(STEEL_DARK[2] + (STEEL_HI[2] - STEEL_DARK[2]) * shade),
                        255,
                    )
                    sd.line([ox + 32 + dx, y0, ox + 32 + dx, y1], fill=col)
                # Rotating longitudinal keyway slots (2 opposing machined grooves)
                for k_off in (0.0, math.pi):
                    ang = theta + k_off
                    if math.cos(ang) > -0.15:
                        kx = int(round(5.0 * math.sin(ang)))
                        sd.line([ox + 32 + kx, y0, ox + 32 + kx, y1], fill=KEYWAY_DARK, width=2)
                # Moving helical collar band markers every 16 px
                band_shift = int(round((f / frames) * 16)) % 16
                for by in range((y0 // 16) * 16 + band_shift, y1 + 1, 16):
                    if y0 <= by <= y1:
                        sd.line([ox + 27, by, ox + 37, by], fill=IRON_DARK)

            # Draw horizontal steel rod segments (flush to x=0 if has_w, x=63 if has_e)
            if has_w or has_e:
                x0 = 0 if has_w else 28
                x1 = 63 if has_e else 36
                for dy in range(-6, 7):
                    norm = dy / 6.0
                    shade = 0.55 + 0.45 * math.cos(norm * 1.3 + 0.35)
                    col = (
                        int(STEEL_DARK[0] + (STEEL_HI[0] - STEEL_DARK[0]) * shade),
                        int(STEEL_DARK[1] + (STEEL_HI[1] - STEEL_DARK[1]) * shade),
                        int(STEEL_DARK[2] + (STEEL_HI[2] - STEEL_DARK[2]) * shade),
                        255,
                    )
                    sd.line([ox + x0, 32 + dy, ox + x1, 32 + dy], fill=col)
                for k_off in (0.0, math.pi):
                    ang = theta + k_off
                    if math.cos(ang) > -0.15:
                        ky = int(round(5.0 * math.sin(ang)))
                        sd.line([ox + x0, 32 + ky, ox + x1, 32 + ky], fill=KEYWAY_DARK, width=2)
                band_shift = int(round((f / frames) * 16)) % 16
                for bx in range((x0 // 16) * 16 + band_shift, x1 + 1, 16):
                    if x0 <= bx <= x1:
                        sd.line([ox + bx, 27, ox + bx, 37], fill=IRON_DARK)

            # Meshing bevel-gear crown teeth at turns / T / cross
            if is_turn:
                sd.ellipse([ox + 22, 22, ox + 42, 42], fill=BRASS_DARK, outline=IRON_DARK)
                num_teeth = 8
                for ti in range(num_teeth):
                    tang = theta + (2.0 * math.pi * ti) / num_teeth
                    tx1 = ox + 32 + int(round(6.0 * math.cos(tang)))
                    ty1 = 32 + int(round(6.0 * math.sin(tang)))
                    tx2 = ox + 32 + int(round(10.0 * math.cos(tang)))
                    ty2 = 32 + int(round(10.0 * math.sin(tang)))
                    sd.line([tx1, ty1, tx2, ty2], fill=BRASS_HI, width=2)
                sd.ellipse([ox + 28, 28, ox + 36, 36], fill=STEEL_MID, outline=IRON_DARK)

        strip.save(ENTITY_DIR / f"er-shaft-rotor-{mask}.png", optimize=True)


def save_icon_from_entity(ent_im: Image.Image, icon_name: str) -> None:
    ic = ent_im.resize((56, 56), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    sh = make_shadow(ic, dx=2, dy=2)
    canvas.alpha_composite(sh, (4, 4))
    canvas.alpha_composite(ic, (4, 4))
    canvas.save(ICONS_DIR / f"{icon_name}.png", optimize=True)


def save_4way(base_north: Image.Image, stem: str) -> None:
    base_north.save(ENTITY_DIR / f"{stem}.png", optimize=True)
    make_shadow(base_north).save(ENTITY_DIR / f"{stem}-shadow.png", optimize=True)
    rot_map = {"n": 0, "e": -90, "s": 180, "w": 90}
    for suf, deg in rot_map.items():
        rim = base_north.rotate(deg, expand=True, resample=Image.Resampling.BICUBIC)
        rim.save(ENTITY_DIR / f"{stem}-{suf}.png", optimize=True)
        make_shadow(rim).save(ENTITY_DIR / f"{stem}-{suf}-shadow.png", optimize=True)


def draw_gear_wheel(
    draw: ImageDraw.ImageDraw, cx: int, cy: int, r_outer: int, r_inner: int, teeth: int, angle: float, fill_col, tooth_col
) -> None:
    for i in range(teeth):
        a = angle + 2.0 * math.pi * i / teeth
        x1 = cx + int(round((r_outer - 4) * math.cos(a)))
        y1 = cy + int(round((r_outer - 4) * math.sin(a)))
        x2 = cx + int(round(r_outer * math.cos(a)))
        y2 = cy + int(round(r_outer * math.sin(a)))
        draw.line([x1, y1, x2, y2], fill=tooth_col, width=3)
    draw.ellipse([cx - (r_outer - 3), cy - (r_outer - 3), cx + (r_outer - 3), cy + (r_outer - 3)], fill=fill_col, outline=IRON_DARK)
    for sp in range(4):
        sa = angle + math.pi * 0.5 * sp
        draw.line(
            [cx, cy, cx + int(round((r_outer - 4) * math.cos(sa))), cy + int(round((r_outer - 4) * math.sin(sa)))],
            fill=tooth_col,
            width=2,
        )
    draw.ellipse([cx - r_inner, cy - r_inner, cx + r_inner, cy + r_inner], fill=STEEL_HI, outline=IRON_DARK)


def build_new_mechanical_entities() -> None:
    frames = 16

    # 1. er-underground-shaft (1x1, North surface shaft -> South drop pit)
    ug = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(ug)
    d.rounded_rectangle([10, 12, 54, 56], radius=6, fill=IRON_DARK, outline=IRON_EDGE)
    d.rectangle([16, 26, 48, 50], fill=(18, 20, 22, 255), outline=BRASS_DARK)
    for gy in range(30, 49, 5):
        d.line([18, gy, 46, gy], fill=IRON_MID, width=1)
    draw_flange_edge(d, 32, 32, "N")
    d.rectangle([26, 4, 38, 30], fill=STEEL_MID, outline=IRON_DARK)
    d.rectangle([23, 22, 41, 34], fill=BRASS_MID, outline=IRON_DARK)
    add_rivets(d, [(15, 17), (49, 17), (15, 51), (49, 51)])
    save_4way(ug, "er-underground-shaft")
    save_icon_from_entity(ug, "er-underground-shaft")

    # 2. er-gearbox (1x1 inline N->S open-top housing + 16f meshing 2:1 spur gears)
    gb = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(gb)
    d.rounded_rectangle([8, 8, 56, 56], radius=6, fill=IRON_DARK, outline=IRON_EDGE)
    d.rounded_rectangle([12, 12, 52, 52], radius=4, fill=(26, 28, 31, 255), outline=BRASS_DARK)
    draw_flange_edge(d, 32, 32, "N")
    draw_flange_edge(d, 32, 32, "S")
    add_rivets(d, [(12, 12), (52, 12), (12, 52), (52, 52)])
    # Also bake static preview gears into icon/base so blueprints & icons look great
    gb_icon_im = gb.copy()
    di = ImageDraw.Draw(gb_icon_im)
    draw_gear_wheel(di, 26, 36, 13, 4, 10, 0.2, BRASS_MID, BRASS_HI)
    draw_gear_wheel(di, 41, 24, 8, 3, 6, -0.4, STEEL_MID, STEEL_HI)
    save_4way(gb, "er-gearbox")
    save_icon_from_entity(gb_icon_im, "er-gearbox")

    for suf, deg in {"n": 0, "e": -90, "s": 180, "w": 90}.items():
        gstrip = Image.new("RGBA", (64 * frames, 64), (0, 0, 0, 0))
        for f in range(frames):
            cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            cd = ImageDraw.Draw(cell)
            th_fast = 2.0 * math.pi * (2 * f) / frames
            th_slow = -2.0 * math.pi * f / frames
            cd.rectangle([27, 0, 37, 22], fill=STEEL_MID, outline=IRON_DARK)
            cd.rectangle([27, 42, 37, 63], fill=STEEL_MID, outline=IRON_DARK)
            draw_gear_wheel(cd, 26, 37, 13, 4, 10, th_slow, BRASS_MID, BRASS_HI)
            draw_gear_wheel(cd, 40, 23, 8, 3, 6, th_fast, STEEL_MID, STEEL_HI)
            rcell = cell.rotate(deg, resample=Image.Resampling.BICUBIC)
            gstrip.paste(rcell, (f * 64, 0))
        gstrip.save(ENTITY_DIR / f"er-gearbox-rotor-{suf}.png", optimize=True)

    # 3. er-hand-crank (2x2 = 128x128 + 16f crank wheel)
    hc = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(hc)
    d.rounded_rectangle([18, 36, 110, 106], radius=8, fill=IRON_DARK, outline=IRON_EDGE)
    d.rounded_rectangle([26, 44, 102, 98], radius=6, fill=IRON_MID, outline=IRON_DARK)
    # W/E shaft flanges on both tiles of 2x2
    for cy in (32, 96):
        draw_flange_edge(d, 64, cy, "W")
        draw_flange_edge(d, 64, cy, "E")
    d.rectangle([50, 28, 78, 92], fill=IRON_LIGHT, outline=IRON_DARK)
    hc_icon = hc.copy()
    draw_gear_wheel(ImageDraw.Draw(hc_icon), 64, 52, 26, 7, 12, 0.0, BRASS_MID, BRASS_HI)
    save_4way(hc, "er-hand-crank")
    save_icon_from_entity(hc_icon, "er-hand-crank")

    hc_strip = Image.new("RGBA", (128 * frames, 128), (0, 0, 0, 0))
    for f in range(frames):
        cell = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        cd = ImageDraw.Draw(cell)
        ang = 2.0 * math.pi * f / frames
        draw_gear_wheel(cd, 64, 54, 28, 7, 12, ang, BRASS_MID, BRASS_HI)
        hx = 64 + int(round(22 * math.cos(ang)))
        hy = 54 + int(round(22 * math.sin(ang)))
        cd.line([64, 54, hx, hy], fill=STEEL_HI, width=4)
        cd.ellipse([hx - 5, hy - 5, hx + 5, hy + 5], fill=TIMBER_MID, outline=IRON_DARK)
        hc_strip.paste(cell, (f * 128, 0))
    hc_strip.save(ENTITY_DIR / "er-hand-crank-rotor.png", optimize=True)

    # 4. er-windmill (3x3 = 192x192 + 16f multi-blade wind rotor + shadow)
    wm = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    d = ImageDraw.Draw(wm)
    d.rounded_rectangle([36, 56, 156, 168], radius=10, fill=TIMBER_DARK, outline=IRON_DARK)
    d.polygon([(54, 162), (84, 56), (108, 56), (138, 162)], fill=IRON_MID, outline=IRON_EDGE)
    d.line([62, 140, 130, 140], fill=IRON_LIGHT, width=5)
    d.line([70, 108, 122, 108], fill=IRON_LIGHT, width=4)
    # W, E, S central shaft sockets (tile center = 96)
    draw_flange_edge(d, 96, 96, "W")
    draw_flange_edge(d, 96, 96, "E")
    draw_flange_edge(d, 96, 96, "S")
    d.rectangle([90, 58, 102, 186], fill=STEEL_MID, outline=IRON_DARK)
    d.rectangle([6, 90, 186, 102], fill=STEEL_MID, outline=IRON_DARK)
    d.ellipse([80, 80, 112, 112], fill=BRASS_MID, outline=IRON_DARK)
    save_4way(wm, "er-windmill")

    wm_strip = Image.new("RGBA", (192 * frames, 192), (0, 0, 0, 0))
    for f in range(frames):
        cell = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        cd = ImageDraw.Draw(cell)
        ang0 = 2.0 * math.pi * f / frames
        n_blades = 8
        for bi in range(n_blades):
            a = ang0 + 2.0 * math.pi * bi / n_blades
            x1 = 96 + int(round(14 * math.cos(a)))
            y1 = 62 + int(round(11 * math.sin(a)))
            x2 = 96 + int(round(72 * math.cos(a)))
            y2 = 62 + int(round(56 * math.sin(a)))
            px = int(round(-9 * math.sin(a)))
            py = int(round(7 * math.cos(a)))
            cd.polygon([(x1, y1), (x2, y2), (x2 + px, y2 + py), (x1 + px // 2, y1 + py // 2)], fill=TIMBER_MID, outline=IRON_EDGE)
        cd.ellipse([82, 48, 110, 76], fill=BRASS_HI, outline=IRON_DARK)
        wm_strip.paste(cell, (f * 192, 0))
    wm_strip.save(ENTITY_DIR / "er-windmill-rotor.png", optimize=True)
    make_strip_shadow(wm_strip, frames, dx=10, dy=12).save(ENTITY_DIR / "er-windmill-rotor-shadow.png", optimize=True)
    wm_icon = wm.copy()
    wm_icon.alpha_composite(wm_strip.crop((0, 0, 192, 192)))
    save_icon_from_entity(wm_icon, "er-windmill")

    # 5. er-large-windmill (5x5 = 320x320 + 16f heavy 3-blade rotor + shadow)
    lwm = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
    d = ImageDraw.Draw(lwm)
    d.rounded_rectangle([64, 96, 256, 286], radius=14, fill=IRON_DARK, outline=IRON_EDGE)
    d.polygon([(92, 276), (140, 86), (180, 86), (228, 276)], fill=IRON_MID, outline=IRON_LIGHT)
    draw_flange_edge(d, 160, 160, "W")
    draw_flange_edge(d, 160, 160, "E")
    draw_flange_edge(d, 160, 160, "S")
    d.rectangle([6, 152, 314, 168], fill=STEEL_MID, outline=IRON_DARK)
    d.rectangle([152, 92, 168, 314], fill=STEEL_MID, outline=IRON_DARK)
    d.rounded_rectangle([132, 72, 188, 116], radius=8, fill=OCHRE_ACCENT, outline=IRON_DARK)
    save_4way(lwm, "er-large-windmill")

    lwm_strip = Image.new("RGBA", (320 * frames, 320), (0, 0, 0, 0))
    for f in range(frames):
        cell = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
        cd = ImageDraw.Draw(cell)
        ang0 = 2.0 * math.pi * f / frames
        for bi in range(3):
            a = ang0 + 2.0 * math.pi * bi / 3
            x1 = 160 + int(round(18 * math.cos(a)))
            y1 = 94 + int(round(14 * math.sin(a)))
            x2 = 160 + int(round(138 * math.cos(a)))
            y2 = 94 + int(round(90 * math.sin(a)))
            px = int(round(-14 * math.sin(a)))
            py = int(round(10 * math.cos(a)))
            cd.polygon([(x1, y1), (x2, y2), (x2 + px // 2, y2 + py // 2), (x1 + px, y1 + py)], fill=STEEL_HI, outline=IRON_DARK)
        cd.ellipse([142, 76, 178, 112], fill=BRASS_MID, outline=IRON_DARK)
        lwm_strip.paste(cell, (f * 320, 0))
    lwm_strip.save(ENTITY_DIR / "er-large-windmill-rotor.png", optimize=True)
    make_strip_shadow(lwm_strip, frames, dx=14, dy=16).save(ENTITY_DIR / "er-large-windmill-rotor-shadow.png", optimize=True)
    lwm_icon = lwm.copy()
    lwm_icon.alpha_composite(lwm_strip.crop((0, 0, 320, 320)))
    save_icon_from_entity(lwm_icon, "er-large-windmill")

    # 6. er-combustion-engine (3x3 = 192x192 + 16f reciprocating pistons & flywheel)
    ce = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    d = ImageDraw.Draw(ce)
    d.rounded_rectangle([20, 28, 172, 168], radius=12, fill=IRON_DARK, outline=IRON_EDGE)
    d.rounded_rectangle([32, 42, 160, 154], radius=8, fill=IRON_MID, outline=IRON_DARK)
    draw_flange_edge(d, 96, 96, "W")
    draw_flange_edge(d, 96, 96, "E")
    d.rectangle([6, 90, 186, 102], fill=STEEL_MID, outline=IRON_DARK)
    # V-twin finned cylinders + copper fuel manifold on N
    d.rectangle([82, 4, 110, 28], fill=COPPER_MID, outline=IRON_DARK)
    for cx_off in (58, 114):
        d.rounded_rectangle([cx_off - 18, 40, cx_off + 18, 86], radius=4, fill=IRON_LIGHT, outline=IRON_DARK)
        for fy in range(46, 82, 6):
            d.line([cx_off - 20, fy, cx_off + 20, fy], fill=IRON_DARK, width=2)
    save_4way(ce, "er-combustion-engine")

    ce_strip = Image.new("RGBA", (192 * frames, 192), (0, 0, 0, 0))
    for f in range(frames):
        cell = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        cd = ImageDraw.Draw(cell)
        ang = 2.0 * math.pi * f / frames
        draw_gear_wheel(cd, 142, 96, 30, 8, 14, ang, RED_ACCENT, BRASS_HI)
        p1_y = 92 + int(round(14 * math.sin(ang)))
        p2_y = 92 + int(round(14 * math.sin(ang + math.pi)))
        cd.rectangle([50, p1_y - 12, 66, p1_y + 12], fill=STEEL_HI, outline=IRON_DARK)
        cd.rectangle([106, p2_y - 12, 122, p2_y + 12], fill=STEEL_HI, outline=IRON_DARK)
        ce_strip.paste(cell, (f * 192, 0))
    ce_strip.save(ENTITY_DIR / "er-combustion-engine-rotor.png", optimize=True)
    ce_icon = ce.copy()
    ce_icon.alpha_composite(ce_strip.crop((0, 0, 192, 192)))
    save_icon_from_entity(ce_icon, "er-combustion-engine")

    # 7. er-high-pressure-turbine (3x5 = 192x320 N/S & 320x192 E/W 4-directional casings + shadows)
    hpt_ns = Image.new("RGBA", (192, 320), (0, 0, 0, 0))
    d = ImageDraw.Draw(hpt_ns)
    d.rounded_rectangle([22, 20, 170, 300], radius=16, fill=IRON_DARK, outline=IRON_EDGE)
    d.rounded_rectangle([34, 40, 158, 280], radius=12, fill=IRON_MID, outline=IRON_LIGHT)
    # N/S high-pressure steam flanges
    d.rectangle([76, 0, 116, 18], fill=COPPER_MID, outline=IRON_DARK)
    d.rectangle([76, 302, 116, 319], fill=COPPER_MID, outline=IRON_DARK)
    # W/E center shaft ports at y=160
    draw_flange_edge(d, 96, 160, "W")
    draw_flange_edge(d, 96, 160, "E")
    d.rectangle([6, 152, 186, 168], fill=STEEL_MID, outline=IRON_DARK)
    for ry in range(60, 265, 28):
        if abs(ry - 160) > 22:
            d.rectangle([42, ry - 6, 150, ry + 6], fill=IRON_LIGHT, outline=IRON_DARK)
    d.rounded_rectangle([54, 112, 138, 208], radius=8, fill=(24, 26, 30, 255), outline=BRASS_MID)
    for st_i in range(4):
        sy = 124 + st_i * 22
        d.rectangle([62, sy, 130, sy + 12], fill=STEEL_HI, outline=IRON_DARK)

    hpt_ns.save(ENTITY_DIR / "er-high-pressure-turbine-n.png", optimize=True)
    make_shadow(hpt_ns).save(ENTITY_DIR / "er-high-pressure-turbine-n-shadow.png", optimize=True)
    hpt_s = hpt_ns.rotate(180)
    hpt_s.save(ENTITY_DIR / "er-high-pressure-turbine-s.png", optimize=True)
    make_shadow(hpt_s).save(ENTITY_DIR / "er-high-pressure-turbine-s-shadow.png", optimize=True)

    hpt_e = hpt_ns.rotate(-90, expand=True)
    hpt_e.save(ENTITY_DIR / "er-high-pressure-turbine-e.png", optimize=True)
    make_shadow(hpt_e).save(ENTITY_DIR / "er-high-pressure-turbine-e-shadow.png", optimize=True)
    hpt_w = hpt_ns.rotate(90, expand=True)
    hpt_w.save(ENTITY_DIR / "er-high-pressure-turbine-w.png", optimize=True)
    make_shadow(hpt_w).save(ENTITY_DIR / "er-high-pressure-turbine-w-shadow.png", optimize=True)

    hpt_sq = hpt_ns.resize((192, 192), Image.Resampling.LANCZOS)
    save_icon_from_entity(hpt_sq, "er-high-pressure-turbine")

    # 8. Icons for er-mechanical-inserter, er-long-mechanical-inserter, er-mech-drive
    for ins_id, arm_col in (("er-mechanical-inserter", BRASS_HI), ("er-long-mechanical-inserter", RED_ACCENT)):
        ic = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(ic)
        d.rectangle([2, 38, 62, 48], fill=STEEL_MID, outline=IRON_DARK)
        d.rounded_rectangle([16, 34, 48, 56], radius=4, fill=IRON_MID, outline=IRON_EDGE)
        draw_gear_wheel(d, 32, 44, 10, 3, 8, 0.2, BRASS_MID, BRASS_HI)
        d.line([32, 40, 20, 18], fill=arm_col, width=6)
        d.line([20, 18, 44, 12], fill=arm_col, width=5)
        d.line([44, 12, 52, 8], fill=STEEL_HI, width=3)
        d.line([44, 12, 52, 18], fill=STEEL_HI, width=3)
        ic.save(ICONS_DIR / f"{ins_id}.png", optimize=True)

    md_ic = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    draw_gear_wheel(ImageDraw.Draw(md_ic), 32, 32, 24, 8, 12, 0.0, STEEL_MID, STEEL_HI)
    md_ic.save(ICONS_DIR / "er-mech-drive.png", optimize=True)


def main() -> None:
    ENTITY_DIR.mkdir(parents=True, exist_ok=True)
    ICONS_DIR.mkdir(parents=True, exist_ok=True)
    build_shaft_16_masks()
    build_new_mechanical_entities()
    print("[PASS] Generated PR-1a 16-mask shaft sprites, rotors, and new mechanical entity assets.")


if __name__ == "__main__":
    main()
