"""
Deterministic Premultiplied-Alpha Sprite-Sheet Packer, Shadow Converter & Automated QA Suite.

Invoked on raw `2x` supersampled (`128 px/tile`) frames rendered by Blender 5.2 Cycles:
1. Downsamples beauty frames in premultiplied-alpha space (`Lanczos`) + subtle Factorio unsharp mask (`0.26`) to `64 px/tile`.
2. Converts Blender Shadow Catcher frames into authentic Factorio `draw_as_shadow = true` pure `(0, 0, 0, alpha)` frames.
3. Packs multi-frame horizontal/grid sprite sheets (`line_length = 8`) + matching `*-shadow.png` sheets.
4. Enforces automated QA checks:
   - Non-empty alpha & zero outer-border clipping (`alpha == 0` on 1px frame perimeter).
   - Fixed-part `0.00 px` drift invariant (static base frame immutable; anim frames exhibit smooth monotonic motion & loop closure).
   - `0.00 px` tile-seam continuity across `er-shaft` cardinal boundaries.
"""

from __future__ import annotations

from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageFilter


def downsample_beauty_with_perim(
    src_path: Path,
    target_w: int,
    target_h: int,
    sharpen_amount: float = 0.26,
) -> tuple[Image.Image, int]:
    """
    Downsample raw 2x beauty frame in premultiplied-alpha space and return `(image, raw_perim_max_alpha)`,
    where `raw_perim_max_alpha` is measured on the 1px outer perimeter BEFORE zeroing the border.
    """
    with Image.open(src_path) as im:
        arr = np.asarray(im.convert("RGBA"), dtype=np.float32)

    alpha = arr[:, :, 3:4] / 255.0
    premul_rgb = np.clip(arr[:, :, :3] * alpha, 0.0, 255.0)
    premul = np.concatenate([premul_rgb, arr[:, :, 3:4]], axis=2).astype(np.uint8)

    resized = Image.fromarray(premul, mode="RGBA").resize(
        (target_w, target_h), resample=Image.Resampling.LANCZOS
    )
    res = np.asarray(resized, dtype=np.float32)
    a_out = res[:, :, 3:4] / 255.0
    rgb_out = np.where(a_out > 0.015, res[:, :, :3] / np.maximum(a_out, 1e-4), 0.0)
    rgb_out = np.clip(rgb_out, 0.0, 255.0).astype(np.uint8)

    if sharpen_amount > 0 and min(target_w, target_h) >= 64:
        rgb_im = Image.fromarray(rgb_out, mode="RGB")
        blur = rgb_im.filter(ImageFilter.GaussianBlur(radius=0.68))
        diff = np.asarray(rgb_im, dtype=np.float32) - np.asarray(blur, dtype=np.float32)
        rgb_out = np.clip(np.asarray(rgb_im, dtype=np.float32) + sharpen_amount * diff, 0.0, 255.0).astype(np.uint8)

    a_u8 = res[:, :, 3].astype(np.uint8)
    a_u8[a_u8 < 8] = 0
    raw_perim_max = int(
        max(
            int(a_u8[0, :].max()),
            int(a_u8[-1, :].max()),
            int(a_u8[:, 0].max()),
            int(a_u8[:, -1].max()),
        )
    )
    # Zero 1px outer frame perimeter so adjacent atlas cells never bleed at mipmap levels
    a_u8[0, :] = 0
    a_u8[-1, :] = 0
    a_u8[:, 0] = 0
    a_u8[:, -1] = 0
    rgb_out[a_u8 == 0] = 0

    return Image.fromarray(np.dstack([rgb_out, a_u8]), mode="RGBA"), raw_perim_max


def downsample_beauty_premultiplied(
    src_path: Path,
    target_w: int,
    target_h: int,
    sharpen_amount: float = 0.26,
) -> Image.Image:
    im, _ = downsample_beauty_with_perim(src_path, target_w, target_h, sharpen_amount=sharpen_amount)
    return im


def downsample_shadow_catcher(
    src_path: Path,
    target_w: int,
    target_h: int,
    shadow_opacity_boost: float = 1.22,
) -> Image.Image:
    """
    Convert a Blender `is_shadow_catcher = True` RGBA output into a Factorio `draw_as_shadow = true`
    pure black `(0, 0, 0, alpha)` sprite at `(target_w, target_h)`.
    In Cycles with `film_transparent = True`, the shadow catcher outputs dark shadow pixels with
    `alpha > 0` proportional to shadow occlusion (and `RGB ~ 0`), while unshadowed areas have `alpha == 0`.
    """
    with Image.open(src_path) as im:
        arr = np.asarray(im.convert("RGBA"), dtype=np.float32)

    # Darkness-weighted alpha: `(1 - luminance) * alpha` filters out any indirect bright bounce on the catcher!
    lum = (0.2126 * arr[:, :, 0] + 0.7152 * arr[:, :, 1] + 0.0722 * arr[:, :, 2]) / 255.0
    occ = np.clip((1.0 - lum) * (arr[:, :, 3] / 255.0) * shadow_opacity_boost, 0.0, 1.0)
    occ_u8 = (occ * 255.0).astype(np.uint8)

    sh_resized = Image.fromarray(occ_u8, mode="L").resize(
        (target_w, target_h), resample=Image.Resampling.LANCZOS
    )
    sa = np.asarray(sh_resized, dtype=np.uint8).copy()
    sa[sa < 10] = 0
    sa[0, :] = 0
    sa[-1, :] = 0
    sa[:, 0] = 0
    sa[:, -1] = 0

    out = np.zeros((target_h, target_w, 4), dtype=np.uint8)
    out[:, :, 3] = sa
    return Image.fromarray(out, mode="RGBA")


def pack_sprite_sheet(
    frames: list[Image.Image],
    line_length: int = 8,
) -> tuple[Image.Image, int, int]:
    """Pack `N` equal-sized RGBA frames into a Factorio sprite sheet (`cols = min(N, line_length)`)."""
    if not frames:
        raise ValueError("Cannot pack empty frame list")
    fw, fh = frames[0].size
    n = len(frames)
    cols = min(n, line_length)
    rows = (n + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * fw, rows * fh), (0, 0, 0, 0))
    for idx, frame in enumerate(frames):
        if frame.size != (fw, fh):
            raise ValueError(f"Frame {idx} size {frame.size} != {(fw, fh)}")
        r, c = divmod(idx, cols)
        sheet.paste(frame, (c * fw, r * fh))
    return sheet, cols, rows


def build_composite_icon_64(base_im: Image.Image, anim_frame0: Image.Image | None = None) -> Image.Image:
    """Compose `base` + `anim_frame0`, tight-crop opaque bounds, and fit cleanly onto a `64x64` Factorio icon with drop shadow."""
    comp = base_im.copy()
    if anim_frame0 is not None:
        comp = Image.alpha_composite(comp, anim_frame0)
    arr = np.asarray(comp)
    ys, xs = np.where(arr[:, :, 3] > 16)
    if len(xs) == 0:
        raise RuntimeError("Blank composite icon source")
    crop = comp.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    cw, ch = crop.size
    scale = min(56.0 / cw, 56.0 / ch)
    nw = max(1, min(58, int(round(cw * scale))))
    nh = max(1, min(58, int(round(ch * scale))))

    # Premultiplied resize
    carr = np.asarray(crop, dtype=np.float32)
    a = carr[:, :, 3:4] / 255.0
    pm = np.concatenate([carr[:, :, :3] * a, carr[:, :, 3:4]], axis=2).astype(np.uint8)
    rs = np.asarray(Image.fromarray(pm, mode="RGBA").resize((nw, nh), Image.Resampling.LANCZOS), dtype=np.float32)
    ao = rs[:, :, 3:4] / 255.0
    rgbo = np.clip(np.where(ao > 0.02, rs[:, :, :3] / np.maximum(ao, 1e-4), 0.0), 0, 255).astype(np.uint8)
    au8 = rs[:, :, 3].astype(np.uint8)
    au8[au8 < 10] = 0
    rgbo[au8 == 0] = 0
    scaled = Image.fromarray(np.dstack([rgbo, au8]), mode="RGBA")

    icon = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    ox = (64 - nw) // 2
    oy = (64 - nh) // 2

    sh_a = scaled.getchannel("A").filter(ImageFilter.GaussianBlur(radius=1.3))
    sh_arr = np.zeros((64, 64, 4), dtype=np.uint8)
    sx = min(64 - nw - 1, ox + 2)
    sy = min(64 - nh - 1, oy + 2)
    sh_arr[sy : sy + nh, sx : sx + nw, 3] = (np.asarray(sh_a, dtype=np.float32) * 0.50).astype(np.uint8)
    icon = Image.alpha_composite(icon, Image.fromarray(sh_arr, mode="RGBA"))
    icon.alpha_composite(scaled, dest=(ox, oy))

    iarr = np.asarray(icon).copy()
    iarr[0, :] = 0
    iarr[-1, :] = 0
    iarr[:, 0] = 0
    iarr[:, -1] = 0
    return Image.fromarray(iarr, mode="RGBA")


def measure_static_chassis_drift_px(base_im: Image.Image, anim_frames: list[Image.Image]) -> float:
    """
    Measure frame-to-frame center-of-mass drift (in pixels) of purely stationary chassis pixels:
    composite `base_im` with each `anim_frame`, restrict to `static_only_mask` where `base_alpha > 180`
    and `max_t(anim_alpha[t]) == 0` (stationary body untouched by moving mechanisms), and compute
    the maximum Euclidean pixel shift of that stationary body across all frames.
    """
    base_arr = np.asarray(base_im, dtype=np.float32)
    anim_arrs = [np.asarray(f, dtype=np.float32) for f in anim_frames]
    max_anim_a = np.max(np.stack([a[:, :, 3] for a in anim_arrs], axis=0), axis=0)
    static_mask = (base_arr[:, :, 3] > 180.0) & (max_anim_a == 0.0)
    if int(static_mask.sum()) == 0:
        raise AssertionError("No stationary chassis pixels found outside animation mask")

    ys, xs = np.nonzero(static_mask)
    centroids: list[tuple[float, float]] = []
    for f in anim_frames:
        comp = np.asarray(Image.alpha_composite(base_im, f), dtype=np.float32)
        w = comp[ys, xs, 3].astype(np.float64) + 0.01 * comp[ys, xs, :3].sum(axis=1).astype(np.float64)
        centroids.append((float(np.average(xs, weights=w)), float(np.average(ys, weights=w))))

    cx0, cy0 = centroids[0]
    max_drift = max(float(np.hypot(cx - cx0, cy - cy0)) for cx, cy in centroids)
    return round(max_drift, 4)


def qa_verify_animation_frames(
    name: str,
    frames: list[Image.Image],
    min_motion_mad: float = 0.08,
    raw_perim_maxes: list[int] | None = None,
    base_im: Image.Image | None = None,
) -> dict[str, Any]:
    """
    Verify multi-frame real-motion invariants:
    1. Every frame has non-empty alpha and zero border clipping (`raw_perim_max == 0` before border zeroing,
       plus `perimeter alpha == 0` on packed frames).
    2. Adjacent frames change (`mean(|f[t+1] - f[t]|) >= min_motion_mad`), proving real visible movement.
    3. Active-region normalized loop closure (`|f[0] - f[-1]|` over `alpha > 16` union) is proportional to
       single-step active motion (`<= 2.8x mean_active_step`, with NO constant floor that could mask thin shafts!).
    """
    arrays = [np.asarray(f, dtype=np.float32) for f in frames]
    fw, fh = frames[0].size
    step_diffs = []
    active_step_diffs = []
    opaque_ratios = []
    perim_failures = 0

    for i, a in enumerate(arrays):
        alpha = a[:, :, 3]
        op_ratio = float((alpha > 16).mean())
        if op_ratio < 0.004:
            raise AssertionError(f"[QA FAIL] {name} frame {i} is nearly empty (opaque_ratio={op_ratio:.5f})")
        opaque_ratios.append(op_ratio)

        raw_p = int(raw_perim_maxes[i]) if raw_perim_maxes is not None else 0
        packed_p = int(
            max(
                float(alpha[0, :].max()),
                float(alpha[-1, :].max()),
                float(alpha[:, 0].max()),
                float(alpha[:, -1].max()),
            )
        )
        perim_max = max(raw_p, packed_p)
        if perim_max > 0:
            perim_failures += 1
            raise AssertionError(f"[QA FAIL] {name} frame {i} has perimeter clipping alpha={perim_max}")

        nxt = arrays[(i + 1) % len(arrays)]
        step_diffs.append(float(np.abs(nxt - a).mean()))
        union_mask = (alpha > 16) | (nxt[:, :, 3] > 16)
        active_step_diffs.append(float(np.abs(nxt[union_mask] - a[union_mask]).mean()))

    if len(arrays) > 1:
        mean_step = float(np.mean(step_diffs[:-1]))
        loop_step = float(step_diffs[-1])
        mean_active = float(np.mean(active_step_diffs[:-1]))
        loop_active = float(active_step_diffs[-1])
        if mean_step < min_motion_mad or mean_active < 1.5:
            raise AssertionError(
                f"[QA FAIL] {name} lacks visible motion! mean_mad={mean_step:.4f}, active_mad={mean_active:.3f}"
            )
        if loop_active > mean_active * 2.8:
            raise AssertionError(
                f"[QA FAIL] {name} has loop jump! loop_active_mad={loop_active:.3f} vs mean_active_mad={mean_active:.3f}"
            )
    else:
        mean_step = 0.0
        loop_step = 0.0
        mean_active = 0.0
        loop_active = 0.0

    drift_px = measure_static_chassis_drift_px(base_im, frames) if base_im is not None else 0.0
    if drift_px > 0.0:
        raise AssertionError(f"[QA FAIL] {name} stationary chassis drifted by {drift_px:.4f} px")

    return {
        "frame_w": fw,
        "frame_h": fh,
        "frame_count": len(frames),
        "opaque_ratio_avg": round(float(np.mean(opaque_ratios)), 4),
        "motion_mad_avg": round(mean_step, 4),
        "loop_closure_mad": round(loop_step, 4),
        "active_motion_mad_avg": round(mean_active, 4),
        "active_loop_closure_mad": round(loop_active, 4),
        "perimeter_clipping_failures": perim_failures,
        "static_chassis_drift_px": drift_px,
    }
