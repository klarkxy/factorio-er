# Blender 5.2 Deterministic 3D Industrial Art & Real-Motion Pipeline (`#29`)

This directory contains the deterministic **Blender 5.2+ Cycles (OptiX/CUDA/CPU) + Python 3.13 (Pillow/NumPy)** sprite-sheet pipeline for *Factorio: Megastructures*.

## Why 3D CAD + Dual-Pass Holdout

1. **Exact Factorio 45° Orthographic Seam Alignment (`0.00 px` gap)**:
   `camera_rig.py` pitches an orthographic camera at `45°` from horizontal and applies `ScaleRoot = (1.0, √2, 1.0)` so Factorio tile coordinates `(X_f, Y_f, Z_m)` project to `(64·X_f, 64·Y_f - 45.255·Z_m)` HR pixels (`scale = 0.5`). Every canonical shaft socket in `ports.py` sits at `SHAFT_Z = 0.24 m` with a 6-bolt cast-iron coupling flange flush at `±0.5 * tile_span`, joining adjacent shafts, gearboxes, and machines across N/E/S/W boundaries with zero pixel gap.
2. **Zero Stationary-Chassis Drift (`0.00 px`) + Exact 3D Depth Occlusion**:
   Each entity renders into two independent layers:
   - **`Static` (`1` frame + static shadow)**: Stationary chassis, bolted flanges, piers, and armor skirts. Because it is a single immutable frame, fixed parts never drift or shimmer.
   - **`Anim` (`16` or `24` frames + moving shadow)**: Rotating wheels, wind rotors, meshing spur/bevel gears, helical augers, and crank-slider press rams rendered with `Static` set to Cycles **`holdout = True`**, cutting out exact 3D occlusion where front stationary struts pass in front of internal moving mechanisms while reducing sprite-sheet VRAM by ~65–75%.
3. **Linear-Light Factorio Industrial Materials (`materials.py`)**:
   Procedural `Object`-space shaders (zero external texture files, fixed seed `427520`) calibrated in linear sRGB: weathered gunmetal cast iron with 3D bevel catchlights and rust mottling, olive-verdigris riveted skirt plates, turned carbon-steel shafts with high-contrast milled black keyways, aged bronze/brass gears & oil cups, dark oiled oak timber, rippled river water, and forge ember glow.

## Pilot Motion-Chain Entities (`mod/graphics/pilot/`)

| Entity | Footprint | Padded Frame (`scale=0.5`) | Ports (`North` facing) | Variants | Frames | Primary Moving Mechanism |
|---|---:|---:|---|---|---:|---|
| `er-shaft` | `1×1` | `128×128` | 4-way mask (`N/E/S/W`) | 16 masks (`0..15`) | `16` | 4-flute keyed steel shaft + bolted brass collars + meshing 12T 90° bevel gears |
| `er-gearbox` | `1×1` | `128×128` | `S` in → `N` out | `N / E / S / W` | `16` | Exposed meshing 16T brass bull gear ↔ 8T steel pinion (`2:1` speed step) |
| `er-waterwheel` | `3×3` | `320×320` | `W / E / S` (`N` water) | `N / E / S / W` | `24` | 12-paddle oak & riveted-iron wheel + recessed sluice + waterline foam + 3-port bevel takeoff |
| `er-windmill` | `3×3` | `320×320` | `W / E / S` (3-port) | `N / E / S / W` | `24` | Cantilevered 6-blade canvas/oak rotor clear of pylon + vertical bevel train + sweeping shadow |
| `er-mechanical-drill` | `3×3` | `320×320` | `W / E` (`N` ore out) | `N / E / S / W` | `24` | Split W/E bevel shafts → rotary kelly ring + 2-start helical auger + open crosshead carriage |
| `er-mechanical-assembler` | `3×3` | `320×320` | `N / E / S / W` (4-port) | `N / E / S / W` | `24` | 3-gear overhead meshing train + eccentric crank & connecting-rod forging press ram |

## Reproducing & Validating

From the repository root (requires Python 3.10+ with `Pillow` & `numpy`, Blender 5.2+, and `ffmpeg` for optional video showcase):

```powershell
# Full deterministic rebuild of all pilot sheets + pilot_manifest.json:
python tools/build_sprites.py --pilot

# Selective Blender re-render of specific pilot entities during CAD iteration:
& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python tools/art/blender/render_pilot.py -- --targets er-windmill,er-mechanical-drill

# Validate all legacy + pilot sprite sheets and QA invariants (0 seam gap, 0 drift, 0 clipping):
python tools/build_sprites.py --validate-only

# Optional: also regenerate composite preview poster + 60 FPS load-response MP4:
python tools/art/blender/build_pilot_assets.py --preview-out H:\Temp\factorio-er\art_pilot_preview.png --video-out H:\Temp\factorio-er\art_pilot_motion.mp4
```
