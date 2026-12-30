# Building equipment sprites

Put each upright, transparent machine body in `tools/art/bodies/<entity-id>.png`.
Keep the light at the upper left. Leave projecting shafts, pipe stubs, direction
markers and cast shadows off the body. Use a square canvas except for the 3×2
boiler. For machines without a replacement body the compositor reads the
unsuffixed PNG in `mod/graphics/entity`.

From the repository root, with Python 3.10+, Pillow, NumPy, Node 18+ and
ImageMagick 7 on PATH, run

```sh
python tools/build_sprites.py --ports-only
python tools/build_sprites.py --validate-only
lua tools/test_visuals.lua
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
