# Building equipment sprites

## Ground route models · 主线设备

The active atlas lives in [graphics/works](../../mod/graphics/works). A single model defines the stationary frame, actual edge sockets and pivots. [works_models.py](blender/works_models.py) lists footprints and views. X points east and Y north. Connections use tile edges at the shared axle height of 0.24. [works.lua](../../mod/prototypes/works.lua) places each trimmed sheet using the original pivot offset. The engine advances native crafting frames and persistent rotor handles.

Use Blender 5.2 with Cycles, Python 3.10 or newer with Pillow and NumPy. Pick an empty render directory outside the repository. Example in PowerShell with the Blender executable and render directory set in the environment.

```powershell
$raw = $env:ER_RENDER_DIR
& $env:BLENDER_BIN --background --factory-startup --python-exit-code 1 --python tools/art/blender/render_works.py -- --out $raw --samples 36
python -B tools/art/blender/pack_works.py --raw $raw
python -B tools/build_sprites.py --validate-only
python -B tools/test_visuals.py
```

For a subset pass the same `--targets generator,electric-motor` to both scripts. Render previews with `--preview` or refresh shadows with `--shadows-only`. A full pack reads the rendered PNGs, preserves 64 source pixels per tile and writes the PNGs, pixel manifest and Lua offsets together. Individual rebuilds retain other entries. Device, Blender version and sampling can change grain. Do not treat pixel digests across different renders as a determinism test.

- 共 78 种设备模型（66 种巨构本体模型 + 12 种在用原版工业建筑重绘，含一套 16 掩码自动拼接传动轴），共 **93 条记录 / 575 张工坊图集 / 1,488 张全量校验 PNG**（参见 `works_models.py`、`works_advanced.py` 与 `works_vanilla.py`）。其余小型原版设施通过 `vanilla_style.lua` 统一材质色调。长短机械臂使用同一轴承平台，摆臂使用游戏原生运动。发射台增加三向管汇和勤务设施，保留原生舱门、夹臂和运载火箭。冷却片、蓄热器等静态部件按工况显示，不凭空旋转。
- 同一视角的无标签对照用 `line_check.py --mode capture --shot lineup`。第一排依次是发电机、电动机、破碎筛分机、回收机、蒸汽机和内燃机。第二排中间是机械鼓风机和电风扇。即使停机也应可凭外形区分。用同一张底座和固定主光来校准接缝与阴影。
- 用 [verify_motion.py](../tests/verify_motion.py) 检查地面镜头。单张静止图和图集帧差都无法证明动画随工况正确变化。对照与局限见[主线验收](../../docs/dev/GROUND_ROUTE.md)。
- The old pilot sources and sheets remain for reference. The player ZIP omits the pilot directory. The legacy compositor below still serves other optional domains.

## Earlier artwork and optional equipment

Put each upright, transparent machine body in `tools/art/bodies/<entity-id>.png`.
Keep the light at the upper left. Leave projecting shafts, pipe stubs, direction
markers and cast shadows off the body. Use a square canvas except for the 3×2
boiler. For machines without a replacement body the compositor reads the
unsuffixed PNG in `mod/graphics/entity`.

From the repository root, with Python 3.10+, Pillow, NumPy, Node 18+ and
ImageMagick 7 on PATH, run

```sh
python -B tools/build_sprites.py --ports-only
python -B tools/build_sprites.py --validate-only
python -B tools/test_visuals.py
```

The first command updates the four views, shadows, matching equipment icons and
manifest from checked-in assets. It leaves fluid icons and the thumbnail alone.
Use the default full build only to reimport the original external art sheets.

The Lua sprite registry selects which entities need four views. In
`tools/compose_ports.mjs`, describe the north-facing layout in tile units.
Edges 0–3 run clockwise from north. On the north edge positive offsets point
east, on the east edge they point south. A boiler facing east or west swaps
canvas dimensions. Its chimney stays upright.

Check placement previews at normal zoom and compare the selected machine with
the shaft network, fluid connections or active beam. The offline tests stub
the engine and cannot check in-game rendering or prototype loading.

## Blender 5.2 3D CAD & Real-Motion Pipeline (`#29` Pilot)

Multi-frame 45° orthographic mechanical animations, moving ground shadows for `3×3`
machines, and auto-connecting 16-mask `er-shaft` sheets are built deterministically
with Blender 5.2+ Cycles and Python (`Pillow` + `NumPy`) — no ImageMagick required:

```sh
python tools/build_sprites.py --pilot
python tools/build_sprites.py --validate-only
```

See [blender/README.md](blender/README.md) for camera projection math,
`Static` holdout + `Anim` layer separation, and automated seam/drift QA.
