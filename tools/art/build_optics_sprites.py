#!/usr/bin/env python3
"""
Deterministic 3D Orthographic Industrial Sprite & 3-Layer Beam Asset Generator
for PR-1e (Issue #28: 8-Way Optics, Energy Convergence & Hazard Preview).

Renders at 2x supersampling (128 px/tile) using a 45-degree Factorio orthographic
3D voxel/analytic heightfield PBR shader (sand-cast iron, aged brass, oxidized copper,
tungsten iris blades, coated optical glass/mirrors, 315-deg NW directional sun + sky fill,
and projected ground shadows), downsampled in premultiplied-alpha space to 64 px/tile.

Does NOT modify any existing manifested PNGs in mod/graphics/manifest.json.
"""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

REPO_ROOT = Path(__file__).resolve().parents[2]
ENTITY_DIR = REPO_ROOT / "mod" / "graphics" / "entity"
ICONS_DIR = REPO_ROOT / "mod" / "graphics" / "icons"

# Factorio 8-way directions: 0:N, 2:NE, 4:E, 6:SE, 8:S, 10:SW, 12:W, 14:NW
# Clockwise angle from North (0 = -Y in screen space, +90 = +X East):
DIR8_ANGLES_DEG = [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]


def premultiplied_resize(im: Image.Image, out_w: int, out_h: int, sharpen: float = 0.28) -> Image.Image:
    """Downsample RGBA image in premultiplied-alpha space with subtle unsharp mask."""
    arr = np.asarray(im, dtype=np.float32) / 255.0
    rgb = arr[:, :, :3]
    a = arr[:, :, 3:4]
    premul = np.concatenate([rgb * a, a], axis=2)
    premul_u8 = np.clip(premul * 255.0 + 0.5, 0, 255).astype(np.uint8)
    resized = Image.fromarray(premul_u8, mode="RGBA").resize((out_w, out_h), Image.Resampling.LANCZOS)

    r_arr = np.asarray(resized, dtype=np.float32) / 255.0
    ra = r_arr[:, :, 3:4]
    safe_a = np.where(ra > 1e-3, ra, 1.0)
    out_rgb = np.where(ra > 1e-3, r_arr[:, :, :3] / safe_a, 0.0)
    out_rgb = np.clip(out_rgb, 0.0, 1.0)

    rgb_im = Image.fromarray(np.clip(out_rgb * 255.0 + 0.5, 0, 255).astype(np.uint8), mode="RGB")
    if sharpen > 0:
        blur = rgb_im.filter(ImageFilter.GaussianBlur(radius=0.8))
        sharp = np.asarray(rgb_im, dtype=np.float32) + sharpen * (
            np.asarray(rgb_im, dtype=np.float32) - np.asarray(blur, dtype=np.float32)
        )
        out_rgb = np.clip(sharp / 255.0, 0.0, 1.0)

    final_a = np.where(ra[:, :, 0] < (10.0 / 255.0), 0.0, ra[:, :, 0])
    # Guarantee clean 1-px transparent border / corners
    final_a[0, :] = 0.0
    final_a[-1, :] = 0.0
    final_a[:, 0] = 0.0
    final_a[:, -1] = 0.0
    out_rgb[final_a == 0.0] = 0.0

    rgba = np.dstack([out_rgb, final_a])
    return Image.fromarray(np.clip(rgba * 255.0 + 0.5, 0, 255).astype(np.uint8), mode="RGBA")


def build_ground_shadow(im: Image.Image) -> Image.Image:
    """Generate Factorio-convention projected ground shadow (pure black RGB=0, feathered alpha)."""
    arr = np.asarray(im)
    h, w, _ = arr.shape
    alpha = arr[:, :, 3]
    ys, xs = np.nonzero(alpha > 32)
    proj = np.zeros((h, w), dtype=np.uint8)
    if len(xs) > 0:
        max_y = ys.max()
        height_above_base = (max_y - ys).astype(np.float32)
        # 315-deg NW sun projects shadow toward SE (+x, +0.35*y)
        px = np.round(xs + 0.42 * height_above_base + w * 0.05).astype(np.int32)
        py = np.round(ys + 0.14 * height_above_base + h * 0.03).astype(np.int32)
        # Keep inside 2-px margin
        shift_x = max(0, int(px.max()) - (w - 3))
        shift_y = max(0, int(py.max()) - (h - 3))
        px -= shift_x
        py -= shift_y
        valid = (px >= 2) & (px < w - 2) & (py >= 2) & (py < h - 2)
        proj[py[valid], px[valid]] = 200

    sh = Image.fromarray(proj, mode="L").filter(ImageFilter.MaxFilter(size=3))
    sh = sh.filter(ImageFilter.GaussianBlur(radius=1.3 if min(w, h) <= 64 else 1.9))
    sh_a = np.clip(np.asarray(sh, dtype=np.float32) * 1.15, 0.0, 210.0).astype(np.uint8)
    sh_a[sh_a < 12] = 0
    sh_a[0, :] = 0
    sh_a[-1, :] = 0
    sh_a[:, 0] = 0
    sh_a[:, -1] = 0
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, 3] = sh_a
    return Image.fromarray(rgba, mode="RGBA")


def make_icon_from_entity(entity_im: Image.Image) -> Image.Image:
    """Create a crisp 64x64 inventory icon with subtle Factorio icon drop-shadow."""
    arr = np.asarray(entity_im)
    ys, xs = np.nonzero(arr[:, :, 3] > 16)
    if len(xs) == 0:
        return entity_im.resize((64, 64), Image.Resampling.LANCZOS)
    pad = 2
    x0, x1 = max(0, int(xs.min()) - pad), min(arr.shape[1], int(xs.max()) + 1 + pad)
    y0, y1 = max(0, int(ys.min()) - pad), min(arr.shape[0], int(ys.max()) + 1 + pad)
    crop = entity_im.crop((x0, y0, x1, y1))
    cw, ch = crop.size
    scale = 54.0 / max(cw, ch)
    nw, nh = max(1, int(round(cw * scale))), max(1, int(round(ch * scale)))
    subj = premultiplied_resize(crop, nw, nh, sharpen=0.30)

    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    ox = (64 - nw) // 2
    oy = (64 - nh) // 2

    # Soft icon rim shadow
    s_alpha = Image.fromarray(np.asarray(subj)[:, :, 3], mode="L").filter(ImageFilter.GaussianBlur(radius=1.4))
    s_rgba = np.zeros((nh, nw, 4), dtype=np.uint8)
    s_rgba[:, :, 3] = np.clip(np.asarray(s_alpha, dtype=np.float32) * 0.65, 0, 200).astype(np.uint8)
    canvas.alpha_composite(Image.fromarray(s_rgba, mode="RGBA"), (min(63 - nw, ox + 1), min(63 - nh, oy + 2)))
    canvas.alpha_composite(subj, (ox, oy))

    c_arr = np.asarray(canvas).copy()
    c_arr[0, :] = 0
    c_arr[-1, :] = 0
    c_arr[:, 0] = 0
    c_arr[:, -1] = 0
    return Image.fromarray(c_arr, mode="RGBA")


# ---------------------------------------------------------------------------
# 3D Orthographic Heightfield PBR Renderer (128 px/tile supersampled)
# ---------------------------------------------------------------------------

MAT_CAST_IRON = 1
MAT_DARK_STEEL = 2
MAT_BRUSHED_STEEL = 3
MAT_AGED_BRASS = 4
MAT_COPPER = 5
MAT_OPTIC_GLASS = 6
MAT_SILVER_MIRROR = 7
MAT_TUNGSTEN = 8
MAT_EMISSIVE_AMBER = 9
MAT_EMISSIVE_CYAN = 10

PALETTE = {
    MAT_CAST_IRON:     (np.array([0.21, 0.22, 0.24]), 0.55, 0.25),  # (albedo, roughness, metallic_spec)
    MAT_DARK_STEEL:    (np.array([0.15, 0.16, 0.18]), 0.48, 0.32),
    MAT_BRUSHED_STEEL: (np.array([0.46, 0.49, 0.52]), 0.32, 0.65),
    MAT_AGED_BRASS:    (np.array([0.62, 0.48, 0.24]), 0.34, 0.72),
    MAT_COPPER:        (np.array([0.64, 0.35, 0.20]), 0.36, 0.68),
    MAT_OPTIC_GLASS:   (np.array([0.18, 0.46, 0.54]), 0.10, 1.25),
    MAT_SILVER_MIRROR: (np.array([0.52, 0.62, 0.68]), 0.08, 1.45),
    MAT_TUNGSTEN:      (np.array([0.30, 0.31, 0.33]), 0.38, 0.58),
    MAT_EMISSIVE_AMBER:(np.array([0.95, 0.62, 0.22]), 0.20, 0.40),
    MAT_EMISSIVE_CYAN: (np.array([0.32, 0.76, 0.88]), 0.18, 0.40),
}


class OrthoBuffer:
    """
    2x supersampled Factorio 45-deg orthographic Z-buffer in world space.
    World coordinates: x, y in [-tile_w/2, +tile_w/2], z >= 0 upwards.
    Screen projection (Factorio 45-deg camera):
      u = cx + x * S
      v = cy + (y - 0.72 * z) * S
      depth = y + z (larger = closer to camera)
    """

    def __init__(self, tile_w: int, tile_h: int, ss: int = 128):
        self.tile_w = tile_w
        self.tile_h = tile_h
        self.ss = ss
        self.w = tile_w * ss
        self.h = tile_h * ss
        self.depth = np.full((self.h, self.w), -1e9, dtype=np.float32)
        self.height = np.zeros((self.h, self.w), dtype=np.float32)
        self.mat = np.zeros((self.h, self.w), dtype=np.uint8)
        self.wx = np.zeros((self.h, self.w), dtype=np.float32)
        self.wy = np.zeros((self.h, self.w), dtype=np.float32)

    def add_cylinder(
        self,
        cx: float,
        cy: float,
        z0: float,
        z1: float,
        r: float,
        mat: int,
        r_inner: float = 0.0,
    ) -> None:
        """Rasterize upright vertical cylinder / ring [z0..z1] into Z-buffer."""
        S = self.ss
        u_mid = self.w * 0.5
        v_mid = self.h * 0.52
        steps_z = max(6, int(round((z1 - z0) * S * 1.1)))
        zs = np.linspace(z0, z1, steps_z, dtype=np.float32)

        u0 = max(2, int(math.floor(u_mid + (cx - r) * S)))
        u1 = min(self.w - 2, int(math.ceil(u_mid + (cx + r) * S)))
        if u1 <= u0:
            return
        us = np.arange(u0, u1, dtype=np.float32)
        xs = (us - u_mid) / S

        for z in zs:
            v0 = max(2, int(math.floor(v_mid + (cy - r - 0.72 * float(z)) * S)))
            v1 = min(self.h - 2, int(math.ceil(v_mid + (cy + r - 0.72 * float(z)) * S)))
            if v1 <= v0:
                continue
            vs = np.arange(v0, v1, dtype=np.float32)
            ys = (vs - v_mid) / S + 0.72 * float(z)
            gx, gy = np.meshgrid(xs - cx, ys - cy)
            d2 = gx * gx + gy * gy
            mask = (d2 <= r * r) & (d2 >= r_inner * r_inner)
            if not mask.any():
                continue
            dep = (gy + cy) + float(z)
            sub_d = self.depth[v0:v1, u0:u1]
            upd = mask & (dep >= sub_d)
            sub_d[upd] = dep[upd]
            self.height[v0:v1, u0:u1][upd] = float(z)
            self.mat[v0:v1, u0:u1][upd] = mat
            self.wx[v0:v1, u0:u1][upd] = (gx + cx)[upd]
            self.wy[v0:v1, u0:u1][upd] = (gy + cy)[upd]

    def add_oriented_box(
        self,
        cx: float,
        cy: float,
        z0: float,
        z1: float,
        hx: float,
        hy: float,
        angle_rad: float,
        mat: int,
        chamfer: float = 0.04,
    ) -> None:
        """Rasterize Z-extruded box rotated around (cx, cy) by angle_rad (0 = North)."""
        S = self.ss
        u_mid = self.w * 0.5
        v_mid = self.h * 0.52
        ca = math.cos(angle_rad)
        sa = math.sin(angle_rad)
        bound = math.hypot(hx, hy) + 0.02
        steps_z = max(6, int(round((z1 - z0) * S * 1.1)))
        zs = np.linspace(z0, z1, steps_z, dtype=np.float32)

        u0 = max(2, int(math.floor(u_mid + (cx - bound) * S)))
        u1 = min(self.w - 2, int(math.ceil(u_mid + (cx + bound) * S)))
        if u1 <= u0:
            return
        us = np.arange(u0, u1, dtype=np.float32)
        xs = (us - u_mid) / S

        for z in zs:
            v0 = max(2, int(math.floor(v_mid + (cy - bound - 0.72 * float(z)) * S)))
            v1 = min(self.h - 2, int(math.ceil(v_mid + (cy + bound - 0.72 * float(z)) * S)))
            if v1 <= v0:
                continue
            vs = np.arange(v0, v1, dtype=np.float32)
            ys = (vs - v_mid) / S + 0.72 * float(z)
            dx, dy = np.meshgrid(xs - cx, ys - cy)
            # Rotate world offset into local frame (angle 0 = North -Y, +CW)
            lx = dx * ca + dy * sa
            ly = -dx * sa + dy * ca
            mask = (np.abs(lx) <= hx) & (np.abs(ly) <= hy) & ((np.abs(lx) + np.abs(ly)) <= (hx + hy - chamfer))
            if not mask.any():
                continue
            dep = (dy + cy) + float(z)
            sub_d = self.depth[v0:v1, u0:u1]
            upd = mask & (dep >= sub_d)
            sub_d[upd] = dep[upd]
            self.height[v0:v1, u0:u1][upd] = float(z)
            self.mat[v0:v1, u0:u1][upd] = mat
            self.wx[v0:v1, u0:u1][upd] = (dx + cx)[upd]
            self.wy[v0:v1, u0:u1][upd] = (dy + cy)[upd]

    def add_tilted_slab(
        self,
        cx: float,
        cy: float,
        cz: float,
        width: float,
        height_span: float,
        thickness: float,
        azimuth_rad: float,
        pitch_rad: float,
        mat: int,
        round_disc: bool = False,
    ) -> None:
        """
        Rasterize a 3D tilted mirror / lens / heliostat panel centered at (cx, cy, cz),
        whose normal points toward azimuth_rad (0 = North -Y, +CW) pitched up by pitch_rad.
        """
        S = self.ss
        u_mid = self.w * 0.5
        v_mid = self.h * 0.52

        # Local axes in world space:
        # Forward (normal projected on XY): (sin(az), -cos(az), 0)
        fx, fy = math.sin(azimuth_rad), -math.cos(azimuth_rad)
        # Right vector: (cos(az), sin(az), 0)
        rx, ry = math.cos(azimuth_rad), math.sin(azimuth_rad)
        # Panel normal tilted up by pitch_rad:
        cp, sp = math.cos(pitch_rad), math.sin(pitch_rad)
        nx, ny, nz = fx * cp, fy * cp, sp
        # Panel up-tangent vector:
        ux, uy, uz = -fx * sp, -fy * sp, cp

        nu = max(16, int(round(width * S * 1.3)))
        nv = max(16, int(round(height_span * S * 1.3)))
        nt = max(5, int(round(thickness * S * 1.3)))

        su = np.linspace(-width * 0.5, width * 0.5, nu, dtype=np.float32)
        sv = np.linspace(-height_span * 0.5, height_span * 0.5, nv, dtype=np.float32)
        gu, gv = np.meshgrid(su, sv)
        if round_disc:
            keep = ((gu / (width * 0.5 + 1e-6)) ** 2 + (gv / (height_span * 0.5 + 1e-6)) ** 2) <= 1.0
            gu = gu[keep]
            gv = gv[keep]
        else:
            gu = gu.ravel()
            gv = gv.ravel()

        for t in np.linspace(-thickness * 0.5, thickness * 0.5, nt, dtype=np.float32):
            px = cx + gu * rx + gv * ux + float(t) * nx
            py = cy + gu * ry + gv * uy + float(t) * ny
            pz = cz + gv * uz + float(t) * nz

            iu = np.round(u_mid + px * S).astype(np.int32)
            iv = np.round(v_mid + (py - 0.72 * pz) * S).astype(np.int32)
            valid = (iu >= 2) & (iu < self.w - 2) & (iv >= 2) & (iv < self.h - 2) & (pz >= 0.0)
            iu = iu[valid]
            iv = iv[valid]
            px_v = px[valid]
            py_v = py[valid]
            pz_v = pz[valid]
            dep = py_v + pz_v

            # Deterministic depth-sorted scatter
            order = np.argsort(dep)
            iu = iu[order]
            iv = iv[order]
            self.depth[iv, iu] = np.maximum(self.depth[iv, iu], dep[order])
            upd = self.depth[iv, iu] <= dep[order] + 1e-5
            self.height[iv[upd], iu[upd]] = pz_v[order][upd]
            self.mat[iv[upd], iu[upd]] = mat
            self.wx[iv[upd], iu[upd]] = px_v[order][upd]
            self.wy[iv[upd], iu[upd]] = py_v[order][upd]

    def shade(self, seed: int = 42) -> Image.Image:
        """Compute normals, AO, procedural foundry micro-grain, worn bevel highlights & specular."""
        mask = self.mat > 0
        h, w = self.mat.shape
        out = np.zeros((h, w, 4), dtype=np.float32)
        if not mask.any():
            return Image.fromarray(np.zeros((h, w, 4), dtype=np.uint8), mode="RGBA")

        # Screen-space surface gradient from world depth & height for crisp 3D normals
        d_pad = np.where(mask, self.depth, np.nan)
        # Fill background neighbors with self to avoid harsh dark outline artifacts
        d_clean = np.where(mask, self.height * 1.35 - self.wy * 0.45, 0.0)
        gx = np.zeros_like(d_clean)
        gy = np.zeros_like(d_clean)
        gx[:, 1:-1] = (d_clean[:, 2:] - d_clean[:, :-2]) * 0.5
        gy[1:-1, :] = (d_clean[2:, :] - d_clean[:-2, :]) * 0.5

        nx = -gx * 26.0
        ny = -gy * 26.0
        nz = np.ones_like(nx)
        norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
        nx /= norm
        ny /= norm
        nz /= norm

        # Factorio canonical Sun from upper-left NW (-0.58, -0.58, 0.57)
        lx, ly, lz = -0.56, -0.58, 0.59
        ndotl = np.clip(nx * lx + ny * ly + nz * lz, 0.0, 1.0)

        # Halfway vector for Blinn-Phong metallic/glass specular (camera view ~ (0, 0.55, 0.83))
        hx_v, hy_v, hz_v = lx, ly + 0.50, lz + 0.86
        h_len = math.sqrt(hx_v * hx_v + hy_v * hy_v + hz_v * hz_v)
        hx_v, hy_v, hz_v = hx_v / h_len, hy_v / h_len, hz_v / h_len
        ndoth = np.clip(nx * hx_v + ny * hy_v + nz * hz_v, 0.0, 1.0)

        # Deterministic foundry micro-pitting noise (seeded)
        rng = np.random.default_rng(seed)
        noise_lo = np.asarray(
            Image.fromarray(rng.uniform(0, 255, (h // 2, w // 2)).astype(np.uint8), mode="L").resize(
                (w, h), Image.Resampling.BILINEAR
            ),
            dtype=np.float32,
        ) / 255.0
        grain = 0.88 + 0.24 * noise_lo

        # Cavity / Bevel edge detection (curvature of height)
        lap = (
            np.roll(self.height, 1, axis=0)
            + np.roll(self.height, -1, axis=0)
            + np.roll(self.height, 1, axis=1)
            + np.roll(self.height, -1, axis=1)
            - 4.0 * self.height
        )
        bevel_hi = np.clip(-lap * 14.0, 0.0, 0.35)
        cavity_ao = np.clip(1.0 - np.clip(lap * 18.0, 0.0, 0.45), 0.55, 1.0)
        height_ao = np.clip(0.68 + 0.55 * self.height, 0.65, 1.12)

        rgb = np.zeros((h, w, 3), dtype=np.float32)
        for mat_id, (albedo, rough, spec_str) in PALETTE.items():
            m = self.mat == mat_id
            if not m.any():
                continue
            if mat_id in (MAT_EMISSIVE_AMBER, MAT_EMISSIVE_CYAN):
                col = albedo[None, :] * (0.85 + 0.35 * ndotl[m][:, None])
                rgb[m] = np.clip(col, 0.0, 1.0)
                continue

            shininess = max(4.0, 2.0 / (rough * rough + 0.01))
            spec = (ndoth[m] ** shininess) * spec_str
            # Warm sun + cool slate sky ambient
            sun_col = np.array([1.06, 0.99, 0.90], dtype=np.float32)
            sky_col = np.array([0.30, 0.34, 0.40], dtype=np.float32)
            lit = (
                albedo[None, :]
                * grain[m][:, None]
                * cavity_ao[m][:, None]
                * height_ao[m][:, None]
                * (sky_col[None, :] * 0.65 + sun_col[None, :] * (0.92 * ndotl[m][:, None]))
            )
            # Worn metallic edge catchlight
            edge_col = (albedo[None, :] * 0.5 + 0.42) * bevel_hi[m][:, None] * (0.4 + 0.6 * ndotl[m][:, None])
            spec_col = np.array([1.0, 0.97, 0.90], dtype=np.float32)[None, :] * spec[:, None]
            if mat_id in (MAT_OPTIC_GLASS, MAT_SILVER_MIRROR):
                # Subtle sky/horizon gradient reflection across optical glass/mirror face
                fresnel = np.clip(0.25 + 0.55 * (1.0 - nz[m]), 0.0, 0.85)[:, None]
                glass_tint = np.array([0.58, 0.78, 0.84], dtype=np.float32)[None, :] * fresnel * 0.35
                lit = lit + glass_tint
            rgb[m] = np.clip(lit + edge_col + spec_col, 0.0, 1.0)

        out[:, :, :3] = rgb
        out[:, :, 3] = np.where(mask, 1.0, 0.0)
        return Image.fromarray(np.clip(out * 255.0 + 0.5, 0, 255).astype(np.uint8), mode="RGBA")


def add_base_bolts(buf: OrthoBuffer, r_ring: float, z_top: float, count: int = 8, mat: int = MAT_AGED_BRASS) -> None:
    for i in range(count):
        a = 2.0 * math.pi * i / count + math.pi / count
        buf.add_cylinder(r_ring * math.cos(a), r_ring * math.sin(a), z_top, z_top + 0.03, 0.032, mat)


# ---------------------------------------------------------------------------
# 7 Parametric 3D Heavy Industrial Optical Entities (All 8 Orientations!)
# ---------------------------------------------------------------------------

def render_mirror(dir_idx: int) -> Image.Image:
    """
    er-optical-mirror (1x1): Cast-iron octagonal pedestal + brass micrometer vernier yoke
    + thick AR-coated dielectric mirror slab oriented to exact 8-way normal:
    normal_dir = (dir*2 + 6) % 16 -> 0:SE/NW('/'), 1:S/N('-'), 2:SW/NE('\\'), 3:W/E('|'), ...
    """
    buf = OrthoBuffer(1, 1, ss=128)
    az = math.radians(DIR8_ANGLES_DEG[dir_idx])
    # Mirror normal is +135 deg CW from entity facing (matches v0.1.0 N='/' and E='\\')
    norm_az = az + math.radians(135.0)

    # Heavy cast-iron pedestal + bolted flange + brass vernier azimuth ring
    buf.add_oriented_box(0.0, 0.04, 0.0, 0.11, 0.37, 0.37, 0.0, MAT_CAST_IRON, chamfer=0.10)
    add_base_bolts(buf, 0.31, 0.11, count=4, mat=MAT_BRUSHED_STEEL)
    buf.add_cylinder(0.0, 0.04, 0.11, 0.17, 0.29, MAT_AGED_BRASS, r_inner=0.18)
    buf.add_cylinder(0.0, 0.04, 0.11, 0.20, 0.18, MAT_DARK_STEEL)

    # Yoke arms flanking the mirror plane (along mirror tangent = norm_az + 90 deg)
    tang_az = norm_az + math.pi * 0.5
    tx, ty = math.sin(tang_az), -math.cos(tang_az)
    for s in (-1.0, 1.0):
        buf.add_cylinder(s * 0.25 * tx, 0.04 + s * 0.25 * ty, 0.16, 0.48, 0.055, MAT_CAST_IRON)
        buf.add_cylinder(s * 0.29 * tx, 0.04 + s * 0.29 * ty, 0.39, 0.45, 0.042, MAT_AGED_BRASS)

    # Brass backing frame + coated dielectric mirror face (front side slightly brighter silver-cyan, back brass)
    nx, ny = math.sin(norm_az), -math.cos(norm_az)
    buf.add_tilted_slab(
        -0.025 * nx, 0.04 - 0.025 * ny, 0.40,
        width=0.46, height_span=0.38, thickness=0.045,
        azimuth_rad=norm_az, pitch_rad=math.radians(14.0),
        mat=MAT_AGED_BRASS,
    )
    buf.add_tilted_slab(
        0.015 * nx, 0.04 + 0.015 * ny, 0.40,
        width=0.40, height_span=0.32, thickness=0.035,
        azimuth_rad=norm_az, pitch_rad=math.radians(14.0),
        mat=MAT_SILVER_MIRROR,
    )
    # Micrometer vernier screw on rear normal side so all 8 orientations are visually distinct 0..315 deg
    buf.add_cylinder(-0.19 * nx, 0.04 - 0.19 * ny, 0.22, 0.32, 0.05, MAT_AGED_BRASS)
    return premultiplied_resize(buf.shade(seed=100 + dir_idx), 64, 64)


def render_splitter(dir_idx: int) -> Image.Image:
    """
    er-beam-splitter (1x1): Turret-mounted precision crown-glass prism cube on geared brass ring.
    """
    buf = OrthoBuffer(1, 1, ss=128)
    az = math.radians(DIR8_ANGLES_DEG[dir_idx])

    buf.add_oriented_box(0.0, 0.04, 0.0, 0.12, 0.38, 0.38, 0.0, MAT_CAST_IRON, chamfer=0.12)
    buf.add_cylinder(0.0, 0.04, 0.12, 0.19, 0.32, MAT_AGED_BRASS, r_inner=0.22)
    add_base_bolts(buf, 0.27, 0.19, count=8, mat=MAT_AGED_BRASS)

    # 4 aperture collars rotated with turret az (straight + 90-deg ports)
    for k in range(4):
        pa = az + k * math.pi * 0.5
        px, py = 0.26 * math.sin(pa), 0.04 - 0.26 * math.cos(pa)
        buf.add_oriented_box(px, py, 0.18, 0.34, 0.08, 0.09, pa, MAT_DARK_STEEL, chamfer=0.02)
        if k in (0, 1):
            buf.add_oriented_box(px * 1.12, 0.04 + (py - 0.04) * 1.12, 0.21, 0.31, 0.06, 0.04, pa, MAT_AGED_BRASS, chamfer=0.01)

    # Crown-glass beamsplitter cube + internal diagonal coating plane
    buf.add_oriented_box(0.0, 0.04, 0.19, 0.44, 0.19, 0.19, az, MAT_OPTIC_GLASS, chamfer=0.03)
    buf.add_oriented_box(0.0, 0.04, 0.20, 0.45, 0.21, 0.025, az + math.pi * 0.25, MAT_SILVER_MIRROR, chamfer=0.005)
    # Top brass clamp ring
    buf.add_cylinder(0.0, 0.04, 0.43, 0.47, 0.16, MAT_AGED_BRASS, r_inner=0.10)
    return premultiplied_resize(buf.shade(seed=200 + dir_idx), 64, 64)


def render_combiner(dir_idx: int) -> Image.Image:
    """
    er-beam-combiner (1x1): Water-cooled bronze/copper cage + multi-faceted flint convergence prism
    + unmistakable heavy collimating exit barrel pointing along dir_idx!
    """
    buf = OrthoBuffer(1, 1, ss=128)
    az = math.radians(DIR8_ANGLES_DEG[dir_idx])
    fx, fy = math.sin(az), -math.cos(az)

    buf.add_cylinder(0.0, 0.04, 0.0, 0.13, 0.39, MAT_CAST_IRON)
    buf.add_cylinder(0.0, 0.04, 0.13, 0.20, 0.33, MAT_COPPER, r_inner=0.22)

    # 7 intake facets around perimeter + 1 prominent forward exit collimator barrel!
    for k in range(1, 8):
        ia = az + k * (math.pi * 0.25)
        ix, iy = 0.25 * math.sin(ia), 0.04 - 0.25 * math.cos(ia)
        buf.add_cylinder(ix, iy, 0.18, 0.34, 0.065, MAT_DARK_STEEL)

    # Prominent forward exit barrel + brass muzzle flange along (fx, fy)
    for d, r, m in ((0.20, 0.12, MAT_AGED_BRASS), (0.29, 0.105, MAT_BRUSHED_STEEL), (0.37, 0.125, MAT_AGED_BRASS)):
        buf.add_cylinder(d * fx, 0.04 + d * fy, 0.20, 0.38, r, m)
    buf.add_cylinder(0.41 * fx, 0.04 + 0.41 * fy, 0.24, 0.34, 0.075, MAT_EMISSIVE_AMBER)

    # Central heavy flint-glass octagonal prism dome + bronze cooling cage
    buf.add_oriented_box(0.0, 0.04, 0.18, 0.45, 0.18, 0.18, az, MAT_OPTIC_GLASS, chamfer=0.06)
    buf.add_oriented_box(0.0, 0.04, 0.18, 0.45, 0.18, 0.18, az + math.pi * 0.25, MAT_OPTIC_GLASS, chamfer=0.06)
    buf.add_cylinder(0.0, 0.04, 0.44, 0.49, 0.15, MAT_COPPER, r_inner=0.07)
    return premultiplied_resize(buf.shade(seed=300 + dir_idx), 64, 64)


def render_focusing_lens_base() -> Image.Image:
    """Static octagonal cast-iron pedestal base (2x2 = 128x128) for er-focusing-lens."""
    buf = OrthoBuffer(2, 2, ss=128)
    buf.add_oriented_box(0.0, 0.05, 0.0, 0.12, 0.78, 0.78, 0.0, MAT_CAST_IRON, chamfer=0.22)
    add_base_bolts(buf, 0.72, 0.12, count=8, mat=MAT_BRUSHED_STEEL)
    buf.add_cylinder(0.0, 0.05, 0.12, 0.18, 0.62, MAT_DARK_STEEL, r_inner=0.46)
    return premultiplied_resize(buf.shade(seed=499), 128, 128)


def render_focusing_lens(dir_idx: int) -> Image.Image:
    """
    er-focusing-lens (2x2 = 128x128): Doublet glass condenser barrel mounted on a heavy
    cast-iron & brass rack-and-pinion optical bench aligned along 8-way axis dir_idx.
    """
    buf = OrthoBuffer(2, 2, ss=128)
    az = math.radians(DIR8_ANGLES_DEG[dir_idx])
    fx, fy = math.sin(az), -math.cos(az)
    rx, ry = math.cos(az), math.sin(az)

    # Heavy 2x2 cast-iron base frame with corner leveling feet
    buf.add_oriented_box(0.0, 0.05, 0.0, 0.12, 0.78, 0.78, 0.0, MAT_CAST_IRON, chamfer=0.22)
    add_base_bolts(buf, 0.72, 0.12, count=8, mat=MAT_BRUSHED_STEEL)
    buf.add_cylinder(0.0, 0.05, 0.12, 0.18, 0.62, MAT_DARK_STEEL, r_inner=0.46)

    # Precision brass rack-and-pinion optical rail aligned to az
    buf.add_oriented_box(0.0, 0.05, 0.15, 0.26, 0.26, 0.76, az, MAT_CAST_IRON, chamfer=0.05)
    buf.add_oriented_box(-0.14 * rx, 0.05 - 0.14 * ry, 0.25, 0.30, 0.04, 0.70, az, MAT_AGED_BRASS, chamfer=0.01)
    buf.add_oriented_box( 0.14 * rx, 0.05 + 0.14 * ry, 0.25, 0.30, 0.04, 0.70, az, MAT_AGED_BRASS, chamfer=0.01)

    # Front & rear doublet glass condenser lens rings along optical axis
    for offset, rad, mat_ring in ((-0.34, 0.34, MAT_AGED_BRASS), (0.0, 0.28, MAT_DARK_STEEL), (0.34, 0.38, MAT_AGED_BRASS)):
        cx_l = offset * fx
        cy_l = 0.05 + offset * fy
        # Yoke saddle
        buf.add_oriented_box(cx_l, cy_l, 0.26, 0.50, 0.30, 0.09, az, MAT_CAST_IRON, chamfer=0.03)
        # Upright circular brass lens ring + curved optical glass doublet
        buf.add_tilted_slab(
            cx_l, cy_l, 0.54,
            width=rad * 1.85, height_span=rad * 1.85, thickness=0.11,
            azimuth_rad=az, pitch_rad=0.0,
            mat=mat_ring, round_disc=True,
        )
        buf.add_tilted_slab(
            cx_l, cy_l, 0.54,
            width=rad * 1.42, height_span=rad * 1.42, thickness=0.14,
            azimuth_rad=az, pitch_rad=0.0,
            mat=MAT_OPTIC_GLASS, round_disc=True,
        )
    # Side focus drive handwheel & brass pinion gear
    buf.add_cylinder(0.36 * rx, 0.05 + 0.36 * ry, 0.26, 0.42, 0.11, MAT_AGED_BRASS)
    return premultiplied_resize(buf.shade(seed=400 + dir_idx), 128, 128)


def render_heliostat(dir_idx: int) -> Image.Image:
    """
    er-solar-heliostat (2x2 = 128x128): Cast-iron azimuth-elevation gimbal pedestal
    + 8-way directional faceted silvered-glass heliostat mirror array + warm sun-glint highlight.
    """
    buf = OrthoBuffer(2, 2, ss=128)
    az = math.radians(DIR8_ANGLES_DEG[dir_idx])
    fx, fy = math.sin(az), -math.cos(az)
    rx, ry = math.cos(az), math.sin(az)

    # Heavy masonry/cast-iron anchor base + azimuth bull-gear ring
    buf.add_oriented_box(0.0, 0.06, 0.0, 0.13, 0.76, 0.76, 0.0, MAT_CAST_IRON, chamfer=0.24)
    buf.add_cylinder(0.0, 0.06, 0.13, 0.22, 0.52, MAT_AGED_BRASS, r_inner=0.38)
    buf.add_cylinder(0.0, 0.06, 0.13, 0.44, 0.22, MAT_CAST_IRON)
    add_base_bolts(buf, 0.64, 0.13, count=8, mat=MAT_BRUSHED_STEEL)

    # Elevation trunnion yoke + copper drive actuator
    for s in (-1.0, 1.0):
        buf.add_cylinder(s * 0.34 * rx, 0.06 + s * 0.34 * ry, 0.22, 0.58, 0.08, MAT_DARK_STEEL)
    buf.add_cylinder(-0.24 * fx, 0.06 - 0.24 * fy, 0.22, 0.52, 0.07, MAT_COPPER)

    # Steel truss backing frame pitched at 32 deg toward az
    pitch = math.radians(32.0)
    buf.add_tilted_slab(
        -0.04 * fx, 0.06 - 0.04 * fy, 0.60,
        width=1.34, height_span=1.06, thickness=0.07,
        azimuth_rad=az, pitch_rad=pitch,
        mat=MAT_DARK_STEEL,
    )
    # 2x3 Faceted silvered-glass heliostat panels with subtle brass gaps
    cp, sp = math.cos(pitch), math.sin(pitch)
    ux, uy, uz = -fx * sp, -fy * sp, cp
    for col in (-1, 0, 1):
        for row in (-0.5, 0.5):
            ou = col * 0.42
            ov = row * 0.48
            px = 0.02 * fx + ou * rx + ov * ux
            py = 0.06 + 0.02 * fy + ou * ry + ov * uy
            pz = 0.61 + ov * uz
            buf.add_tilted_slab(
                px, py, pz,
                width=0.38, height_span=0.43, thickness=0.04,
                azimuth_rad=az, pitch_rad=pitch,
                mat=MAT_SILVER_MIRROR,
            )
    # Forward brass alignment sight / outgoing beam director collar along az
    buf.add_cylinder(0.62 * fx, 0.06 + 0.62 * fy, 0.14, 0.32, 0.11, MAT_AGED_BRASS)
    buf.add_cylinder(0.66 * fx, 0.06 + 0.66 * fy, 0.20, 0.28, 0.065, MAT_EMISSIVE_AMBER)
    return premultiplied_resize(buf.shade(seed=500 + dir_idx), 128, 128)


def render_shutter(is_open: bool) -> Image.Image:
    """
    er-optical-shutter (1x1 = 64x64): Solenoid-actuated heavy tungsten iris blades
    in cast-iron & copper heat-sink housing (open clear optical bore vs closed tungsten dump).
    """
    buf = OrthoBuffer(1, 1, ss=128)

    # Heavy cast-iron base + copper finned beam-dump radiator collar
    buf.add_oriented_box(0.0, 0.04, 0.0, 0.13, 0.39, 0.39, 0.0, MAT_CAST_IRON, chamfer=0.11)
    for z_fin in (0.15, 0.23, 0.31):
        buf.add_cylinder(0.0, 0.04, z_fin, z_fin + 0.04, 0.35, MAT_COPPER, r_inner=0.22)
    buf.add_cylinder(0.0, 0.04, 0.13, 0.39, 0.27, MAT_DARK_STEEL, r_inner=0.19 if is_open else 0.0)

    # Top solenoid actuator housing (upper-right brass/copper coil)
    buf.add_oriented_box(0.24, -0.18, 0.14, 0.42, 0.10, 0.12, 0.3, MAT_AGED_BRASS, chamfer=0.02)

    if is_open:
        # Retracted tungsten iris leaves around open glowing optical bore
        buf.add_cylinder(0.0, 0.04, 0.38, 0.44, 0.28, MAT_AGED_BRASS, r_inner=0.19)
        for k in range(6):
            a = k * math.pi / 3.0
            buf.add_oriented_box(
                0.21 * math.cos(a), 0.04 + 0.21 * math.sin(a),
                0.35, 0.41, 0.06, 0.03, a + 0.4, MAT_TUNGSTEN, chamfer=0.01
            )
        # Clear glass bore window + crisp status lens
        buf.add_cylinder(0.0, 0.04, 0.22, 0.28, 0.18, MAT_OPTIC_GLASS)
        buf.add_cylinder(-0.26, -0.20, 0.16, 0.36, 0.055, MAT_EMISSIVE_CYAN)
    else:
        # Closed interlocking heavy tungsten iris blades forming safe beam dump
        buf.add_cylinder(0.0, 0.04, 0.38, 0.44, 0.28, MAT_AGED_BRASS, r_inner=0.22)
        for k in range(6):
            a = k * math.pi / 3.0
            buf.add_oriented_box(
                0.10 * math.cos(a), 0.04 + 0.10 * math.sin(a),
                0.35, 0.43, 0.13, 0.065, a + 0.55, MAT_TUNGSTEN, chamfer=0.015
            )
        buf.add_cylinder(0.0, 0.04, 0.42, 0.46, 0.06, MAT_AGED_BRASS)
        buf.add_cylinder(-0.26, -0.20, 0.16, 0.36, 0.055, MAT_EMISSIVE_AMBER)

    return premultiplied_resize(buf.shade(seed=601 if is_open else 602), 64, 64)


def render_underground_optics(dir_idx: int) -> Image.Image:
    """
    er-underground-optics (1x1 = 64x64): Armored brass & cast-iron periscope turret
    plunging into a bolted subterranean evacuated waveguide manhole, facing dir_idx.
    """
    buf = OrthoBuffer(1, 1, ss=128)
    az = math.radians(DIR8_ANGLES_DEG[dir_idx])
    fx, fy = math.sin(az), -math.cos(az)

    # Bolted floor vacuum manhole flange + recessed pit collar
    buf.add_cylinder(0.0, 0.05, 0.0, 0.10, 0.41, MAT_CAST_IRON)
    buf.add_cylinder(0.0, 0.05, 0.10, 0.15, 0.36, MAT_DARK_STEEL, r_inner=0.24)
    add_base_bolts(buf, 0.33, 0.15, count=8, mat=MAT_AGED_BRASS)

    # Plunging evacuated vertical light-pipe barrel
    buf.add_cylinder(-0.04 * fx, 0.05 - 0.04 * fy, 0.10, 0.38, 0.21, MAT_BRUSHED_STEEL)
    buf.add_cylinder(-0.04 * fx, 0.05 - 0.04 * fy, 0.22, 0.27, 0.24, MAT_COPPER)

    # Armored 90-degree periscope head hooded toward (fx, fy)
    buf.add_oriented_box(0.02 * fx, 0.05 + 0.02 * fy, 0.30, 0.50, 0.18, 0.22, az, MAT_CAST_IRON, chamfer=0.05)
    # Sloped rear armor backplate
    buf.add_tilted_slab(
        -0.11 * fx, 0.05 - 0.11 * fy, 0.42,
        width=0.30, height_span=0.24, thickness=0.06,
        azimuth_rad=az + math.pi, pitch_rad=math.radians(42.0),
        mat=MAT_AGED_BRASS,
    )
    # Forward optical aperture lens ring aiming along (fx, fy)
    buf.add_cylinder(0.20 * fx, 0.05 + 0.20 * fy, 0.31, 0.47, 0.135, MAT_AGED_BRASS)
    buf.add_tilted_slab(
        0.24 * fx, 0.05 + 0.24 * fy, 0.39,
        width=0.21, height_span=0.21, thickness=0.05,
        azimuth_rad=az, pitch_rad=0.0,
        mat=MAT_OPTIC_GLASS, round_disc=True,
    )
    return premultiplied_resize(buf.shade(seed=700 + dir_idx), 64, 64)


# ---------------------------------------------------------------------------
# Non-Plastic 3-Layer Additive Beam Assets (Halo, 16f Shimmer Core, 16f Flare)
# ---------------------------------------------------------------------------

def build_beam_halo() -> Image.Image:
    """
    Layer 1: er-optic-beam-halo.png (64x64, horizontal propagation axis X, lateral profile Y).
    Smooth Gaussian + Lorentzian atmospheric scatter profile with zero hard border.
    Neutral warm-white luminance so runtime tint controls amber-gold vs steel-cyan cleanly.
    """
    w, h = 64, 64
    xs = np.linspace(0.0, 2.0 * math.pi, w, endpoint=False, dtype=np.float32)
    ys = np.linspace(-1.0, 1.0, h, dtype=np.float32)
    gx, gy = np.meshgrid(xs, ys)

    # Smooth lateral falloff decaying strictly to 0 before |y| >= 0.90
    r = np.abs(gy)
    window = np.clip(1.0 - (r / 0.90) ** 2, 0.0, 1.0) ** 2
    profile = (0.62 * np.exp(-(r * 3.1) ** 2) + 0.38 * np.exp(-(r * 1.65) ** 2)) * window

    # Subtle seamless atmospheric dust micro-variation along X
    dust = 0.94 + 0.06 * np.cos(gx) * np.cos(2.0 * gx + 0.7)
    lum = np.clip(profile * dust, 0.0, 1.0)

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    # Warm-neutral RGB (slightly softer blue at outer halo edge for natural Rayleigh/Mie scatter)
    rgba[:, :, 0] = np.clip(lum * 255.0, 0, 255).astype(np.uint8)
    rgba[:, :, 1] = np.clip((lum ** 1.05) * 246.0, 0, 255).astype(np.uint8)
    rgba[:, :, 2] = np.clip((lum ** 1.15) * 232.0, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(lum * 255.0, 0, 255).astype(np.uint8)
    rgba[0, :] = 0
    rgba[-1, :] = 0
    return Image.fromarray(rgba, mode="RGBA")


def build_beam_core_16f() -> Image.Image:
    """
    Layer 2: er-optic-beam-core.png (64 x 1024 = 16 frames of 64x64 stacked vertically, line_length = 1).
    Stacked vertically so horizontal UV stretching (x_scale = seg_len) never bleeds across frame columns!
    Features a razor-sharp incandescent central filament + collimated inner corona with travelling
    multi-harmonic longitudinal shimmer waves across the 16 frames.
    """
    fw, fh, frames = 64, 64, 16
    atlas = np.zeros((fh * frames, fw, 4), dtype=np.uint8)

    xs = np.linspace(0.0, 2.0 * math.pi, fw, endpoint=False, dtype=np.float32)
    ys = np.linspace(-1.0, 1.0, fh, dtype=np.float32)
    gx, gy = np.meshgrid(xs, ys)
    r = np.abs(gy)
    window = np.clip(1.0 - (r / 0.65) ** 2, 0.0, 1.0) ** 2

    core_filament = np.exp(-(r * 13.5) ** 2)
    inner_corona = np.exp(-(r * 5.2) ** 2)

    for f in range(frames):
        phase = 2.0 * math.pi * (f / frames)
        # Travelling forward energy wave + counter-harmonic caustic interference
        wave1 = 0.5 + 0.5 * np.sin(2.0 * gx - phase)
        wave2 = 0.5 + 0.5 * np.sin(3.0 * gx - 2.0 * phase + 1.1)
        shimmer = 0.76 + 0.16 * wave1 + 0.08 * wave2

        corona_mod = 0.68 + 0.32 * np.sin(gx - phase + r * 3.0)
        intensity = np.clip((0.78 * core_filament * shimmer + 0.42 * inner_corona * corona_mod) * window, 0.0, 1.0)
        hot_center = np.clip(core_filament * shimmer * window, 0.0, 1.0)

        frame = np.zeros((fh, fw, 4), dtype=np.uint8)
        # Incandescent white-hot center filament fading to warm tintable corona
        frame[:, :, 0] = np.clip((intensity * 0.85 + hot_center * 0.35) * 255.0, 0, 255).astype(np.uint8)
        frame[:, :, 1] = np.clip((intensity * 0.82 + hot_center * 0.38) * 255.0, 0, 255).astype(np.uint8)
        frame[:, :, 2] = np.clip((intensity * 0.76 + hot_center * 0.42) * 255.0, 0, 255).astype(np.uint8)
        frame[:, :, 3] = np.clip(intensity * 255.0, 0, 255).astype(np.uint8)
        frame[0, :] = 0
        frame[-1, :] = 0
        atlas[f * fh : (f + 1) * fh, :, :] = frame

    return Image.fromarray(atlas, mode="RGBA")


def build_beam_flare_16f() -> Image.Image:
    """
    Layer 3: er-optic-beam-flare.png (512 x 512 = 4x4 grid of 16 frames, each 128x128).
    Point-of-impact / optical-aperture hot-spot scintillation flare with subtle anamorphic
    diffraction cross & pulsing thermal corona.
    """
    fw, fh, cols, rows = 128, 128, 4, 4
    atlas = np.zeros((fh * rows, fw * cols, 4), dtype=np.uint8)

    lin = np.linspace(-1.0, 1.0, fw, dtype=np.float32)
    gx, gy = np.meshgrid(lin, lin)
    r = np.sqrt(gx * gx + gy * gy) + 1e-6
    theta = np.arctan2(gy, gx)
    window = np.clip(1.0 - (r / 0.92) ** 2, 0.0, 1.0) ** 2

    for f in range(cols * rows):
        phase = 2.0 * math.pi * (f / (cols * rows))
        pulse = 0.86 + 0.14 * math.sin(phase)
        pulse2 = 0.88 + 0.12 * math.cos(2.0 * phase)

        core = np.exp(-(r * 7.2 / pulse) ** 2)
        glow = 0.48 * np.exp(-(r * 2.5) ** 2)
        # Subtle industrial lens diffraction streaks (horizontal + 45-deg micro-rays, non-cartoon)
        anamorphic_h = np.exp(-(np.abs(gy) * 18.0) ** 2) * np.exp(-(np.abs(gx) * 2.3 / pulse2) ** 2) * 0.42
        anamorphic_v = np.exp(-(np.abs(gx) * 20.0) ** 2) * np.exp(-(np.abs(gy) * 3.1 * pulse) ** 2) * 0.26
        rays = (0.5 + 0.5 * np.cos(6.0 * theta + phase)) * np.exp(-(r * 3.8) ** 2) * 0.14

        lum = np.clip((core + glow + anamorphic_h + anamorphic_v + rays) * window, 0.0, 1.0)
        hot = np.clip(core * window, 0.0, 1.0)

        frame = np.zeros((fh, fw, 4), dtype=np.uint8)
        frame[:, :, 0] = np.clip((lum * 0.92 + hot * 0.25) * 255.0, 0, 255).astype(np.uint8)
        frame[:, :, 1] = np.clip((lum * 0.86 + hot * 0.30) * 255.0, 0, 255).astype(np.uint8)
        frame[:, :, 2] = np.clip((lum * 0.78 + hot * 0.38) * 255.0, 0, 255).astype(np.uint8)
        frame[:, :, 3] = np.clip(lum * 255.0, 0, 255).astype(np.uint8)
        frame[0, :] = 0
        frame[-1, :] = 0
        frame[:, 0] = 0
        frame[:, -1] = 0

        r_idx = f // cols
        c_idx = f % cols
        atlas[r_idx * fh : (r_idx + 1) * fh, c_idx * fw : (c_idx + 1) * fw, :] = frame

    return Image.fromarray(atlas, mode="RGBA")


def save_entity_with_shadow(stem: str, im: Image.Image) -> None:
    im.save(ENTITY_DIR / f"{stem}.png", optimize=True)
    build_ground_shadow(im).save(ENTITY_DIR / f"{stem}-shadow.png", optimize=True)


def build_preview_sheet(preview_path: Path) -> None:
    """Assemble a clean dark-ground inspection sheet showing all 8-way sprites + 3-layer beam."""
    sheet = Image.new("RGBA", (1120, 820), (34, 37, 40, 255))
    draw = ImageDraw.Draw(sheet)

    # Subtle Factorio 64px tile grid
    for gx in range(0, 1120, 64):
        draw.line([(gx, 0), (gx, 820)], fill=(46, 50, 54, 255), width=1)
    for gy in range(0, 820, 64):
        draw.line([(0, gy), (1120, gy)], fill=(46, 50, 54, 255), width=1)

    rows_1x1 = [
        ("er-optical-mirror", 32),
        ("er-beam-splitter", 112),
        ("er-beam-combiner", 192),
        ("er-underground-optics", 272),
    ]
    for name, y in rows_1x1:
        for d in range(8):
            x = 40 + d * 80
            sh = Image.open(ENTITY_DIR / f"{name}-v{d}-shadow.png")
            im = Image.open(ENTITY_DIR / f"{name}-v{d}.png")
            sheet.alpha_composite(sh, (x, y))
            sheet.alpha_composite(im, (x, y))

    # Shutter open vs closed + 3 icons
    for idx, stem in enumerate(["er-optical-shutter", "er-optical-shutter-closed"]):
        x = 720 + idx * 96
        y = 32
        sheet.alpha_composite(Image.open(ENTITY_DIR / f"{stem}-shadow.png"), (x, y))
        sheet.alpha_composite(Image.open(ENTITY_DIR / f"{stem}.png"), (x, y))

    for idx, ic_name in enumerate(["er-solar-heliostat", "er-optical-shutter", "er-underground-optics"]):
        sheet.alpha_composite(Image.open(ICONS_DIR / f"{ic_name}.png"), (720 + idx * 80, 130))

    # 2x2 entities (focusing lens & solar heliostat) across all 8 directions
    for d in range(8):
        x = 24 + d * 134
        for name, y in [("er-focusing-lens", 360), ("er-solar-heliostat", 510)]:
            sh = Image.open(ENTITY_DIR / f"{name}-v{d}-shadow.png")
            im = Image.open(ENTITY_DIR / f"{name}-v{d}.png")
            sheet.alpha_composite(sh, (x, y))
            sheet.alpha_composite(im, (x, y))

    # Live additive composite demo of 3-layer beam (Warm Amber Thermal & Deep Steel-Cyan Focused)
    halo = np.asarray(Image.open(ENTITY_DIR / "er-optic-beam-halo.png"), dtype=np.float32) / 255.0
    core_f0 = np.asarray(Image.open(ENTITY_DIR / "er-optic-beam-core.png").crop((0, 0, 64, 64)), dtype=np.float32) / 255.0
    flare_f0 = np.asarray(Image.open(ENTITY_DIR / "er-optic-beam-flare.png").crop((0, 0, 128, 128)), dtype=np.float32) / 255.0

    base_arr = np.asarray(sheet, dtype=np.float32) / 255.0

    def add_blend(dst: np.ndarray, x0: int, y0: int, src: np.ndarray, tint: tuple[float, float, float, float]) -> None:
        sh_h, sh_w, _ = src.shape
        sub = dst[y0 : y0 + sh_h, x0 : x0 + sh_w, :3]
        a = src[:, :, 3:4] * tint[3]
        t_rgb = np.array(tint[:3], dtype=np.float32)[None, None, :]
        dst[y0 : y0 + sh_h, x0 : x0 + sh_w, :3] = np.clip(sub + src[:, :, :3] * t_rgb * a, 0.0, 1.0)

    # Beam 1 (Warm Amber-Gold Collimated Solar/Thermal Beam)
    for tx in range(8):
        bx = 64 + tx * 64
        add_blend(base_arr, bx, 680, halo, (0.94, 0.58, 0.22, 0.34))
        add_blend(base_arr, bx, 680, core_f0, (1.00, 0.76, 0.36, 0.92))
    add_blend(base_arr, 64 + 8 * 64 - 64, 680 - 32, flare_f0, (1.00, 0.68, 0.28, 0.85))

    # Beam 2 (Industrial Coherent Steel-Cyan Focused Beam)
    for tx in range(6):
        bx = 620 + tx * 64
        add_blend(base_arr, bx, 680, halo, (0.32, 0.74, 0.90, 0.34))
        add_blend(base_arr, bx, 680, core_f0, (0.68, 0.92, 1.00, 0.95))
    add_blend(base_arr, 620 + 6 * 64 - 64, 680 - 32, flare_f0, (0.58, 0.88, 1.00, 0.88))

    out = Image.fromarray(np.clip(base_arr * 255.0 + 0.5, 0, 255).astype(np.uint8), mode="RGBA")
    preview_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(preview_path, optimize=True)


def main() -> None:
    ENTITY_DIR.mkdir(parents=True, exist_ok=True)
    ICONS_DIR.mkdir(parents=True, exist_ok=True)

    print("Rendering 8-way optical entities (2x supersampled 3D orthographic PBR)...")
    for d in range(8):
        save_entity_with_shadow(f"er-optical-mirror-v{d}", render_mirror(d))
        save_entity_with_shadow(f"er-beam-splitter-v{d}", render_splitter(d))
        save_entity_with_shadow(f"er-beam-combiner-v{d}", render_combiner(d))
        lens = render_focusing_lens(d)
        save_entity_with_shadow(f"er-focusing-lens-v{d}", lens)
        if d == 3:
            save_entity_with_shadow("er-focusing-lens", lens)

        helio = render_heliostat(d)
        save_entity_with_shadow(f"er-solar-heliostat-v{d}", helio)
        if d == 3:  # South-East 3/4 front view shows full 2x3 faceted mirror array cleanly in icon
            save_entity_with_shadow("er-solar-heliostat", helio)
            make_icon_from_entity(helio).save(ICONS_DIR / "er-solar-heliostat.png", optimize=True)

        ug = render_underground_optics(d)
        save_entity_with_shadow(f"er-underground-optics-v{d}", ug)
        if d == 3:  # South-East 3/4 front view shows armored periscope lens aperture cleanly in icon
            save_entity_with_shadow("er-underground-optics", ug)
            make_icon_from_entity(ug).save(ICONS_DIR / "er-underground-optics.png", optimize=True)

    print("Rendering controllable optical shutter (open & closed tungsten iris) & lens base...")
    save_entity_with_shadow("er-focusing-lens-base", render_focusing_lens_base())
    sh_open = render_shutter(True)
    sh_closed = render_shutter(False)
    save_entity_with_shadow("er-optical-shutter", sh_open)
    save_entity_with_shadow("er-optical-shutter-closed", sh_closed)
    make_icon_from_entity(sh_open).save(ICONS_DIR / "er-optical-shutter.png", optimize=True)

    print("Rendering 3-layer non-plastic additive beam assets (halo, 16f core, 16f flare)...")
    build_beam_halo().save(ENTITY_DIR / "er-optic-beam-halo.png", optimize=True)
    build_beam_core_16f().save(ENTITY_DIR / "er-optic-beam-core.png", optimize=True)
    build_beam_flare_16f().save(ENTITY_DIR / "er-optic-beam-flare.png", optimize=True)

    print("Done generating PR-1e optical sprites.")


if __name__ == "__main__":
    main()
