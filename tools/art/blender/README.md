# Blender 5.2 Deterministic 3D Industrial Art & Real-Motion Pipeline (`#29`)

This directory contains the deterministic **Blender 5.2+ Cycles (OptiX/CUDA/CPU) + Python 3.13 (Pillow/NumPy)** sprite-sheet pipeline for *Factorio: Megastructures*.

## Why 3D CAD + Dual-Pass Holdout

1. **Exact Factorio 45° Orthographic Seam Alignment (`0.00 px` gap)**:
   `camera_rig.py` pitches an orthographic camera at `45°` from horizontal and applies `ScaleRoot = (1.0, √2, 1.0)`. Blender renders at `2×` supersampling (`128 px/tile`, projecting Factorio tile coordinates `(X_f, Y_f, Z_m)` to `(128·X_f, 128·Y_f - 90.51·Z_m)` raw pixels) and premultiplied-alpha Lanczos downsamples to shipped `scale = 0.5` (`64 px/tile`) sprites where `(X_f, Y_f, Z_m)` maps to `(64·X_f, 64·Y_f - 45.255·Z_m)` output pixels. Every canonical shaft socket in `ports.py` sits at `SHAFT_Z = 0.24 m` with a 6-bolt cast-iron coupling flange flush at `±0.5 * tile_span`, joining adjacent shafts, gearboxes, and machines across N/E/S/W boundaries with zero pixel gap.
2. **Zero Stationary-Chassis Drift (`0.00 px`) + Exact 3D Depth Occlusion**:
   Each entity renders into two independent layers:
   - **`Static` (`1` frame + static shadow)**: Stationary chassis, bolted flanges, piers, and armor skirts. Because it is a single immutable frame, fixed parts never drift or shimmer.
   - **`Anim` (`16` or `24` frames; plus moving ground shadow sheets for `3×3` tall machines)**: Rotating wheels, wind rotors, meshing spur/bevel gears, helical augers, and crank-slider press rams rendered with `Static` set to Cycles **`holdout = True`**, cutting out exact 3D occlusion where front stationary struts pass in front of internal moving mechanisms (`1×1` low-profile `er-shaft` and `er-gearbox` use static ground shadows only).
3. **Linear-Light Factorio Industrial Materials (`materials.py`)**:
   Procedural `Object`-space shaders (zero external texture files, fixed seed `427520`) calibrated in linear sRGB: weathered gunmetal cast iron with 3D bevel catchlights and rust mottling, olive-verdigris riveted skirt plates, turned carbon-steel shafts with high-contrast milled black keyways, aged bronze/brass gears & oil cups, dark oiled oak timber, rippled river water, and forge ember glow.

## Pilot Motion-Chain Entities (`mod/graphics/pilot/`)

| Entity | Footprint | Padded Frame (`scale=0.5`) | Ports (`North` facing) | Variants | Frames | Primary Moving Mechanism |
|---|---:|---:|---|---|---:|---|
| `er-shaft` | `1×1` | `128×128` | 4-way mask (`N/E/S/W`) | 16 masks (`0..15`) | `16` | 4-flute keyed steel shaft + bolted brass collars + meshing 12T 90° bevel gears |
| `er-gearbox` | `1×1` | `128×128` | `S` in → `N` out | `N / E / S / W` | `16` | Exposed meshing 16T brass bull gear ↔ 8T steel pinion (`2:1` speed step) |
| `er-waterwheel` | `3×3` | `320×320` | `W / E / S` (`N` water) | `N / E / S / W` | `24` | 12-paddle oak & riveted-iron wheel + recessed sluice + waterline foam + spur-gear & 3-port shaft takeoff |
| `er-windmill` | `3×3` | `320×320` | `W / E / S` (3-port) | `N / E / S / W` | `24` | Cantilevered 6-blade canvas/oak rotor clear of pylon + vertical bevel train + sweeping shadow |
| `er-mechanical-drill` | `3×3` | `320×320` | `W / E` (`N` ore out) | `N / E / S / W` | `24` | Split W/E bevel shafts → rotary kelly ring + 2-start helical auger + open crosshead carriage |
| `er-mechanical-assembler` | `3×3` | `320×320` | `W / E` (pass-through) | `N / E / S / W` | `24` | 3-gear overhead meshing train + eccentric crank & connecting-rod forging press ram |

## Reproducing & Validating

From the repository root (requires Python 3.10+ with `Pillow` & `numpy`, Blender 5.2+ on `PATH` or `BLENDER_BIN`, and `ffmpeg` on `PATH` or `FFMPEG_BIN` for optional video showcase; set `FM_PILOT_RAW_DIR` or `--raw-dir` to choose the raw render cache directory):

```powershell
# Full deterministic rebuild of all pilot sheets + pilot_manifest.json:
python tools/build_sprites.py --pilot

# Selective Blender re-render + repack of specific pilot entities (reuses packed sheets for untouched entities):
blender --background --factory-startup --python tools/art/blender/render_pilot.py -- --targets er-windmill,er-mechanical-drill
python tools/art/blender/build_pilot_assets.py --skip-showcase

# Live disk re-verification of all legacy + pilot sprite sheets and 80 SHAFT_Z port seams:
python tools/build_sprites.py --validate-only

# Optional: regenerate composite preview poster + 60 FPS load-response MP4:
python tools/art/blender/build_pilot_assets.py --preview-out ./art_pilot_preview.png --video-out ./art_pilot_motion.mp4
```
