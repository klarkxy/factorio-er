# Engineering Revolution 0.1.0 verification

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
