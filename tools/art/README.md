# Building equipment sprites

## Inventory and research icons · 物品、分类与科技图标

The game uses [164 inventory images and 12 tabs](../../mod/graphics/industry-art) alongside [111 research illustrations](../../mod/graphics/research-art). The 64 px items and 128 px tabs are reviewed at 32 and 64 px. The 256 px research art is reviewed at 64 and 128 px. These sources are separate from the animated workshop sheets.

[物品图标接线](../../mod/prototypes/industry_art.lua)在制作分行后替换物品、实体和配方图层，也处理插件角标、弹药类别和飞轮装备格。[科技接线](../../mod/prototypes/research_art.lua)为 73 项巨构科技分别指定插画，同一系列的原版升级共用主题图，由游戏绘制等级。制作菜单只显示六个主分类，另六个图标用于专用标签或保留组。

### Check a checkout · 从工作树核验

Use Python 3.10+ with Pillow and NumPy from the repository root. These checks need no raw renders, Blender, network or running game.

```sh
python -B tools/art/industry_pack.py --check
python -B tools/art/research_check.py
python -B tools/build_sprites.py --validate-only
python -B tools/test_visuals.py -v
```

[icon_manifest.py](icon_manifest.py) reads literal `@icon` and `@subject` declarations from the Blender model modules and checks that the corresponding render script imports them. Both the full build and the targeted refresh produce the same 287 entries under `sprites` in [manifest.json](../../mod/graphics/manifest.json). The registry does not infer models from installed PNG filenames. After adding a model, register the Lua binding and install the matching PNG before refreshing the manifest.

```sh
python -B tools/build_sprites.py --refresh-icon-manifest
```

此命令仅刷新两组图标登记。先在内存中核验全部 PNG，通过后才写清单，内容不变时不写入。旧图集、阴影、游戏内动画和其他登记保留。当前主清单 1,030 张，加上 130 张试验图和 575 张工坊图，合计 1,735 张。

### Repack archived renders · 使用已有渲染

Set `ER_INDUSTRY_RAW` and `ER_RESEARCH_RAW` to separate raw directories, and `ER_ART_REVIEW` to a review folder outside the checkout. Use the V2 research renders for this version. The commands below compare every installed RGBA pixel to the packers' in-memory output and write contact sheets only to the review folder. Preview and installed research sheets use the same ID order.

```powershell
python -B tools/art/industry_pack.py --check --verify-raw $env:ER_INDUSTRY_RAW --preview "$env:ER_ART_REVIEW/industry"
python -B tools/art/research_check.py --verify-raw $env:ER_RESEARCH_RAW --sheets "$env:ER_ART_REVIEW/research"
```

Append one or more `--dump PATH` arguments to either check for a final data-stage audit. Each path points to a Factorio 2.1 `script-output/data-raw-dump.json` from an isolated `--dump-data` profile. Check base, Quality and Space Age separately. The industry audit includes the two module badges, both turret ammo categories, flywheel equipment sprite and alternate production routes. The research audit checks visible technology IDs, upgrade levels, sizes and final paths. Headless exports cannot establish pointer behavior or actual GUI sharpness.

仅在需要更新模组图标时执行下面的写入命令。物品图需要完整的 256 px 原始图和 384 px 分类图。V2 科技图使用 512 px 原始图。换用不同设备、驱动或采样重新渲染可能改变噪点。复核已存图片时，直接使用原始渲染和相同 Pillow 版本。

```powershell
python -B tools/art/industry_pack.py --raw $env:ER_INDUSTRY_RAW --install
python -B tools/art/research_check.py --pack $env:ER_RESEARCH_RAW
python -B tools/build_sprites.py --refresh-icon-manifest
```

For future model changes, [industry_render.py](industry_render.py) uses 48 Cycles samples and 84 for the solar panel unless `--samples` overrides the defaults. [research_render.py](research_render.py) defaults to 64 samples. Both use Blender 5.2 background mode and accept `--targets` for a subset. Use a new render directory for studies. Neither renderer is needed for the archive checks above.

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

- 共 78 种设备模型（66 种巨构本体模型 + 12 种在用原版工业建筑重绘，含一套 16 掩码自动拼接传动轴），共 **93 条记录 / 575 张工坊图集 / 1,735 张全量校验 PNG**（参见 `works_models.py`、`works_advanced.py` 与 `works_vanilla.py`）。其余小型原版设施通过 `vanilla_style.lua` 统一材质色调。长短机械臂使用同一轴承平台，摆臂使用游戏原生运动。发射台增加三向管汇和勤务设施，保留原生舱门、夹臂和运载火箭。冷却片、蓄热器等静态部件按工况显示，不凭空旋转。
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
