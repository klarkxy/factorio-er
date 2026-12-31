# Factorio: Megastructures 0.1.1 — Final Acceptance & Verification Report (Issue #39)

[Developer index](README.md) · [Megastructures Charter](MEGASTRUCTURES.md) · [Ground Route Evidence](GROUND_ROUTE.md) · [Test Scenarios](../../mod/scenarios/er-tests/) · [Balance Model](../../tools/balance/README.md)

Verified on **Factorio 2.1.28 (build 88205)** across WSL2 Linux x64 headless (Ubuntu) and Windows x64 GPU client (`H:\SteamLibrary\steamapps\common\Factorio\bin\x64\factorio.exe`) with `--check-unused-prototype-data` (**0 unused prototype warnings**, **98** placeable ER entities, **187** ER items, **325** active authored recipes, **73** active ER technologies, **22** runtime modules, **93** Blender 5.2 Cycles works models [81 ER + 12 unified active vanilla industrial remodels] / **575** workshop sprites / **1,488** validated PNGs).

## 1. Real Gameplay, Headless Integration & Desktop GPU Client Evidence

| Suite / Check | Base | Quality-Only | Space Age (DLC) | Notes |
| --- | ---: | ---: | ---: | --- |
| Full integrated scenario (`er-tests` default, 2,400t) | **1,382 PASSED, 0 FAILED** | **1,398 PASSED, 0 FAILED** | **1,402 PASSED, 0 FAILED** | Covers all 10 domains, opening anti-deadlock, blueprints, quality hoppers, `#35` protection, `#36` nuclear/cryo, `#37` biotech/catalysis/lithography, `#31` menu sim #4, aerospace launch |
| Opening anti-deadlock & shaft research (`startup`, 42,001t) | **135 PASSED, 0 FAILED** | — | — | Real wood/stone inland start, 0 starting metal, personal bots, M + T card research |
| Full-length commissioning (`trial`, 22,611t) | **1,516 PASSED, 0 FAILED** | — | — | Tiers 1–3 inserter-fed, power dips, retry, force merge |
| Worldgen & reversible terrain (`worldgen`, 2,400t) | **102 PASSED, 0 FAILED** | — | — | 34 finite Nauvis resources, 6 seeds (incl. zero-water), canal/embankment/cliff-blast |
| Modular defense & biter pathing (`defense`, 2,400t) | **65 PASSED, 0 FAILED** | — | — | 4 native biter archetypes, prism/steam/cryo/kinetic/artillery, no-enemies invariant |
| Handbook & 4th menu scene (`handbook_menu`, 1,400t) | **25 PASSED, 0 FAILED** | — | — | Sustained optical/metallurgy/fission/fusion/cryo/bioreactor production across 1,080 ticks |
| Interactive sandbox (`er-sandbox`, 600t smoke) | **0 Lua errors** | — | — | 6 navigable zones + defense range |
| Native GUI & handbook (`tools/tests/gui.py`, Windows 2.1.28) | **92/92 PASS (zh-CN)** | **92/92 PASS (en)** | **92/92 PASS (en)** | 6-block left inspector, clutch/gearbox controls, handbook tabs & links |
| Desktop GPU motion capture (`line_check.py --mode capture --movie` + `verify_motion.py`) | **452 PNGs PASS** | — | — | Pixel-delta proof across running / loaded / cut / restored / unloaded: `shaft [351.3, 106.5, 0, 104.5, 349.8]`, `press [1603.7, 359.9, 0, 431.3, 1602.4]` |
| Desktop GPU menu & unified art capture (`--benchmark-graphics`, Windows 2.1.28) | **PASS (16:9 & 21:9)** | — | — | Verified 1280×720 & 1680×720 framing, 3-layer optical beams, 0 atlas errors, unified Blender 5.2 works + remodeled vanilla buildings (`substation`, `heat-exchanger`, `steam-turbine`, etc.) |
| Offline sprite, manifest & bilingual locale parity (`build_sprites.py --validate-only`, `test_visuals.py`) | **100% PASS** | — | — | 93 works models, 575 workshop sprites, 130 pilot PNGs, 783 manifest PNGs (1,488 total); 100% EN/zh-CN key parity |

## 2. Offline Economy & Progression Model (Explicitly Separated from Live Play)

- `python -B tools/balance/test_balance.py`: **18/18 tests OK**.
- `python -B tools/balance/analyze.py`: Models 20 h fast-track (`18.21 h` scheduled, 3 wheels + 10 labs) and 100 h broad-expansion (`85.37 h` scheduled, 1 wheel + 3 labs) resource ledgers across 6 industrial routes (`shaft`, `oil`, `melt`, `optics`, `beam`, `oil_optics`) and 30–240 SPM post-launch infinite research. These figures are **offline mathematical estimates**, not wall-clock human playthrough measurements.

## 3. Long-Run Performance, Save Migration & Multiplayer Determinism

### Native C++ `--benchmark` Comparison (`tools/tests/perf_baseline.ps1`, Base, 1,000+ Active ER Entities)

| Case | Ticks | Mean Avg (ms/tick) | Best Avg (ms/tick) | Effective UPS |
| --- | ---: | ---: | ---: | ---: |
| `a0_empty_world` | 1,000 | 0.924 | 0.905 | 1,082.3 |
| `a1_idle_1000` | 1,000 | 1.371 | 1.266 | 729.1 |
| `b1_steady_100` | 1,000 | 0.938 | 0.899 | 1,066.1 |
| `b2_steady_1000` | 1,000 | 1.683 | 1.597 | 594.2 |
| `c_burst_build_delete` (+210 / −210) | 1,000 | 2.125 | 2.027 | 470.6 |
| `d_disconnect_reconn` (39 trunk links) | 1,000 | 2.139 | 1.938 | 467.5 |
| `e1_sustained_1000t` | 1,000 | 2.757 | 2.674 | 362.7 |
| `e2_sustained_3000t` | 3,000 | 2.561 | 2.357 | 390.5 |
| `e3_sustained_6000t` | 6,000 | 2.041 | 1.914 | 490.1 |

- **Sustained marginal trend (ms/tick)**: `1..1000 = 2.757`, `1001..3000 = 2.462`, `3001..6000 = 1.521` (converging downward with zero drift/leak).
- **Save Migration (`tools/tests/migration_check.ps1`)**: **ALL 3 PRESETS PASSED** (`Base`, `QualityOnly`, `SpaceAge`) — v0.1.0 -> v2 schema upgrade + `0.1.1_thermal_tier_remap.lua`, live post-migration output (`gears=11, clutch_gears=8, smelted=3, optical=1`), idempotent v2 reload (`migration_count=0`), source save SHA-256 hashes 100% unchanged.
- **Multiplayer Determinism (`--benchmark-consistency`, 2× 600t runs)**: Bit-for-bit identical checksum (`149806986 == 149806986`, 0 consistency mismatches), alongside twin-rig 1e-9 determinism assertions in `protection_test.lua`.

## 4. Playtest Feedback `#001`–`#009` Closure Audit

| ID | Feedback Summary | Implemented Resolution | Evidence |
| --- | --- | --- | --- |
| `#001` | Plastic menu beams, sparse concrete, obstructed center | 4 live wide-flank menu scenes (`sim_wind`, `sim_early_steam`, `sim_optics_megastructure`, `sim_launch`); 3-layer additive optical beams | `handbook_menu_test.lua` (25/25) + GPU 16:9 & 21:9 screenshots |
| `#002` | Only 6 vanilla map resources | 34 finite Nauvis resources (26 independent + 8 composite), 10 biomes, reversible terrain tools, 11 optional specialty alloys, 4 byproducts with unconditional disposal | `worldgen_test.lua` (102/102), `materials_byproducts_test.lua` |
| `#003` | Static waterwheel glint & abstract gray shaft stubs | Blender 5.2 real-motion rotors + phase-locked `shaft_motion.lua` + rigid RPM×torque solver | `verify_motion.py` pixel-delta proof (`1603.7 -> 359.9 -> 0 -> 431.3 -> 1602.4`) |
| `#004` | Split left/right UI, duplicated text, `-99.99%` speed | Consolidated 6-block left panel, dynamic right-tooltip suppression, `speed_limits.low = -0.98`, labeled buttons | `control_ui_test.lua` (86 checks), `gui.py` (92/92 × 3 presets) |
| `#005` | Disconnected shaft blocks with visible port gaps | 16-mask auto-connecting `er-shaft`, unified axle height, pass-through `er-mechanical-inserter` | `build_sprites.py --validate-only` (80 `SHAFT_Z` seams), `mechanical_v2.lua` |
| `#006` | Abstract blue debug diagrams clashing with Factorio | 6 native Factorio 2.1 `tips-and-tricks-item` live simulations + 43-topic in-game handbook + bounded selection overlays | `handbook_menu_test.lua`, `gui.py` |
| `#007` | Art style clash between mod and vanilla buildings | Unified Blender 5.2 Cycles palette across **93** works models (81 ER + 12 active vanilla industrial remodels) + palette harmonization on remaining small vanilla fixtures | `build_sprites.py --validate-only` (1,488 PNGs), GPU 16:9/21:9 & close-up screenshots |
| `#008` | Opening reused vanilla burner drill & stone furnace | Wind-powered inland start, `er-starter-suit` + 10 rechargeable bots, wood/stone fallback recipes (0 starting metal), separated heat loop, 8 flat science cards, 22-node `[CORE]` route | `startup.lua` (135/135 @ 42,001t), `opening_deadlock_test.lua`, `GROUND_ROUTE.md` |
| `#009` | Missing mechanism-driven working animations | Full mechanism-driven animations across all 93 Blender 5.2 works models + 3 EEI animated rotors (`motion.lua`) | `pack_works.py --check` (24/24 unique frames per animated model), `verify_motion.py` |

## 5. Explicitly Unverified Items & Scope Boundaries

- **Human wall-clock pacing**: Real human 20 h / 100 h full campaign completion has not been timed; only automated full-route scenarios (`startup`, `trial`, `industrial`, `orbit`) and offline balance projections exist.
- **Physical multi-client network multiplayer**: Determinism was verified via `--benchmark-consistency` and twin-rig tick checks on a single host; a live two-PC LAN/WAN multiplayer session was not run.
- **Ultrawide 32:9 physical monitor & manual cursor hit-testing**: Verified 16:9 (`1280×720`) and 21:9 (`1680×720`) GPU captures plus automated GUI handler checks (`gui.py`), not physical mouse pointer clicks across every 32:9 DPI scale.
- **Space Age multi-planet expansion (`#40`)**: Intentionally deferred out of base scope; full 3-preset load, regression (`1,402/0`), GUI (`92/92`), and save migration compatibility with Space Age are verified and preserved.

---

# Engineering Revolution 0.1.0 verification (Historical Snapshot)

Historical snapshot. See [the current ground route evidence](GROUND_ROUTE.md) for the wind-powered opening, real flight tests and the new animation pipeline.

[Developer index](README.md) · [Test scenarios](../../mod/scenarios/er-tests/) · [Balance calculations](../../tools/balance/README.md)

The December 30, 2026 local build uses Factorio 2.1.28. All tests use disposable worlds, isolated write paths and separate mod directories. The play profile contains the base game, its built-in content and Engineering Revolution. The test scenarios are excluded from the player zip.

| Check | Base | Quality alone | All official expansions |
| --- | ---: | ---: | ---: |
| Integrated systems, geometry, blueprints, equipment, recipe reachability | 183 passed | 183 passed | 183 passed |
| Vertical starter row, live card production and red research | 26 passed | — | 26 passed |
| Pollution, radar, interlocks, steam and pulse fire | 19 passed | — | 19 passed |
| Full-length commissioning, consumption, retry and force ownership | 1,516 passed | — | 1,516 passed |

The 22-node victory route needs no military, purple or yellow cards. The reachability check includes prerequisites, producers and ingredients. The separate startup scenario actually manufactures gears and circuits and researches with unpowered labs. The trial suite runs all three tiers using automatic delivery. The economy capture checks the item and fluid debits every second. Five default terrain samples and 21 production lines inform the [planning model](../BALANCE.en.md).

The Windows client rendered the handbook, cards, live inspector, optical plant, firing range and trial hub at 1366×768 or 1600×900. The three Windows shortcut modes were exercised in a separate profile. The scenario tests also exercised a real player controller and native widgets. Some clicks were invoked through their handlers. The tests do not establish physical mouse targeting for every control, a two-client multiplayer session or a complete timed campaign.

The benchmark world had 1,005 registered machines and 28 shaft networks. Before spreading updates, 21 of 1,800 measured updates exceeded 16.67 ms. In two intermediate staggered samples, 6 and 5 exceeded that time. The final scheduling and rendering revision was also measured three times on the same save with detailed timing enabled. The average update costs were 0.880, 1.044 and 0.981 ms. Individual peaks were 26.7, 35.6 and 31.6 ms. The three checksums agreed. These are simulation costs for a synthetic early snapshot, not promised frame rates. Other active jobs affect the measurement.

## Historical reference

The original record below predates the current changes. Its old timing, machine counts and API notes are kept for comparison. Use the [current commands](README.md) to reproduce the integrated and focused checks.


# Verification

[Developer docs](README.md) / Verification · [Architecture](ARCHITECTURE.md) · [Scenario source](../../mod/scenarios/er-tests/control.lua)

This page preserves the original 2.1.28 test results. It records an earlier build and does not certify the current branch. The measurements came from Factorio 2.1.28, build 88205, Linux x64 headless under Ubuntu on WSL2 with an eight-core desktop CPU and custom sprites enabled.

## Running the checks

From the repository root, use PowerShell 7 on Windows with WSL2. The [runner](../../tools/run_tests.ps1) defaults to the Ubuntu distribution. It expects these paths.

| Resource | Path |
| --- | --- |
| Linux headless executable | `$HOME/.cache/factorio-headless-2.1.28/factorio/bin/x64/factorio` |
| Generated script and logs | `H:\Temp\factorio-er`, mounted at `/mnt/h/Temp/factorio-er` |
| WSL working directory | `/tmp/factorio-er-run` |

Adjust the Windows and Linux paths together if your installation differs. Runs share the same log and scratch directory. Run each command separately and keep a copy of `logs/test-run.log` before starting the next one.

```powershell
pwsh -File .\tools\run_tests.ps1 -VersionOnly
pwsh -File .\tools\run_tests.ps1 -TestTicks 2200
pwsh -File .\tools\run_tests.ps1 -EnableOptionalMods -TestTicks 2200
pwsh -File .\tools\run_tests.ps1 -Scenario engineering-revolution/er-sandbox -TestTicks 300
```

The second run uses base settings. The third enables Space Age, Quality and Elevated Rails together. Check the exit code, the `[ER-TEST]` summary and any prototype warnings. The sandbox command checks scenario startup. It does not exercise desktop rendering, button placement or menu camera movement.

For an asset-only check, use `python tools/build_sprites.py --validate-only` with NumPy and Pillow. This reads the checked-in manifest and PNGs.

## Recorded results

| Check | Original observation |
| --- | --- |
| Base and expansion integration runs | 77 of 77 assertions passed in each configuration over 2,200 ticks |
| Prototype audit | 374,864 properties in base and 723,817 with expansions. No unused-data warnings recorded. |
| Progression | 214 and 294 technologies respectively, with no cycles. All 17 ER technologies reachable and 102 ER recipes craftable. |
| Localization | 332 matching keys across 18 sections, no empty values in the recorded comparison |
| Inspector | All 50 ER entities returned inspector data through the remote interface |
| Custom graphics | 244 entity and shadow images, 59 icons, 11 technology icons and 4 effects |
| Sandbox | All five zones loaded without reported Lua errors |

### Mechanical and thermal checks

| Change to the test rig | Observed result |
| --- | --- |
| Couple three assemblers to one 120 RPM wheel | Each ran at 0.667×. Blocking or starving the middle one raised both neighbours to 1×. Refilling it restored the three-way split. |
| Disable a clutch through the circuit network | No crafts while disconnected. The inserter still loaded at least two plates. The first two gears followed reconnection. |
| Split the wheel evenly between one blower and four assemblers | Blower strength 1.00. Each assembler ran at 0.25×. |
| Compare direct drive with the steam loop | The steam rig reached 1× while charging a flywheel, against 0.67× on direct drive. The shared smelter made three plates. |
| Add draft to one of two chambers with 20 coal each | Fuel use reached 63.14 MJ against 35.94 MJ. Accumulators reached 26.5°C and 21.4°C. |
| Blow air over a stone furnace | Speed reached 1.60× with a 60% fuel consumption bonus. |
| Run a waste heat recoverer, then test idle dissipation | Active temperature rose from 15.0°C to 17.1°C. In the cooling check a fin reduced 200.0°C to 83.2°C. |
| Cut coal and water, then restore both | The shaft stopped and resumed. The line produced 13 more gears. |
| Compare idle and loaded grids | The idle generator left its neighbour at 2×. With load, the remote drill mined ore and the assembler made nine gears. |
| Seed a generator and motor loop with 1 MJ, then isolate it | Speed decayed to zero. |

### Process and trial checks

| Rig | Observed result |
| --- | --- |
| Metallurgy | Forced draft raised furnace speed from 2× to 3.5×. Casting produced five gears and rolling produced 13 steel plates. |
| Distillation | The condenser ran at 2× with −40°C coolant and 1× with water. The connected stage gained 25% productivity. |
| [Counterflow](../images/counterflow.svg) | Two stages with 300°C and 0°C inlets gave 117.6°C and 188.0°C outlets. Both crossed the 150°C midpoint. |
| Cooling | A nearby coil reached 10 T. Blocking the hot outlet stopped the heat pump. Draft raised tower speed from 1× to 2.5×. |
| Optics | A focused processor gained 25% productivity. The absorber reached 18.1°C in two seconds. A direct photovoltaic receiver returned 910 kW from 2 MW electrical input. |
| Electromagnetism | At 0 T the sorter stalled. At 3 T it ran at 1× and the induction furnace at 6.25×. At 10 T the sorter reached 3.33× and gained 30% productivity. |
| [Beamline](../images/ring.svg) | A 35 MeV line processed steel. An uncooled ring stopped at 100 MeV. The superconducting ring produced six matrices. Adding a second target reduced individual speed from 3.067× to 1.533×. |
| [Joint run](../TRIAL.en.md) | An empty hub reported a phase-one failure without structural damage. A supplied tier-one run finished all three phases. |

### Regression cases worth retaining

- [Cooling](../../mod/scripts/cryogenics.lua) — switching to a one-input, two-output recipe reduced the active port count from four to three. Bound fluid access by `fluids_count`.
- [Trial](../../mod/scripts/endgame.lua) — the fallback delivery path needs `remove_fluid(index, amount)`. Passing one table caused an argument-count failure.
- [Clutch](../../mod/scripts/mechanical.lua) — the circuit-disabled status could be present while `disabled_by_control_behavior` was false. Check status and control conditions as well as the flag.

## Benchmarks

The runner’s benchmark mode creates a **fresh baseline save**. The stress scenarios use a separate test argument.

```powershell
pwsh -File .\tools\run_tests.ps1 -Benchmark -BenchmarkTicks 1000 -Heavy
pwsh -File .\tools\run_tests.ps1 -TestArg stress100 -TestTicks 180
pwsh -File .\tools\run_tests.ps1 -TestArg stress1000 -TestTicks 180
```

The stress scenario requests an autosave at tick 60 and prints `STRESS SAVE READY` at tick 120. Check the WSL write-data directory for the resulting save. To time it, use the headless binary with the runner’s config and mod directory, passing the selected save to `--benchmark` with `--benchmark-ticks 2000 --benchmark-consistency`. The PowerShell benchmark switch always creates its own save.

| Historical workload | Networks | Ticks × runs | Total per run (ms) | Mean ms/tick |
| --- | ---: | ---: | ---: | ---: |
| Freeplay baseline | 0 | 1,000 × 1 | 1,055.4 | 1.055 |
| Sandbox | 4 | 1,000 × 3 | 1,192–1,624 | 1.338 |
| 105 tracked entities | 4 | 1,000 × 3 | 2,139–2,758 | 2.369 |
| 105 tracked entities | 4 | 2,000 × 1 | 2,288.8 | 1.144 |
| 1,005 tracked entities | 28 | 1,000 × 3 | 2,194–3,339 | 2.845 |
| 1,005 tracked entities | 28 | 2,000 × 1 | 3,111.5 | 1.556 |

The original report recorded successful consistency checks. Removing one reported spike of 495.8 ms or 590.2 ms from each 2,000-tick run gives approximately 0.90 or 1.26 ms/tick across the remaining 1,999 ticks. Those are adjusted estimates. Save contents, startup work and hardware affect the result. The repository does not include the historical benchmark saves.
