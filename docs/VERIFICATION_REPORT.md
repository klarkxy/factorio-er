# Engineering Revolution (`engineering-revolution`) — Wave 3 Verification & Performance Report

> **Engine**: Factorio `2.1.28 (build 88205, linux64, headless)` executed strictly via silent WSL2 Ubuntu headless (`tools/run_tests.ps1`, zero Windows `factorio.exe` launches).
> **Host CPU**: AMD Ryzen 7 5800X 8-Core (16 threads, 32 GB RAM, WSL2 ext4).
> **Status**: **ALL 77/77 AUTOMATED ASSERTIONS PASS** in both pure `base` and `space-age + quality + elevated-rails` modes with **ALL 318 custom Magpie sprites enabled (`USE_CUSTOM_SPRITES = true`)** and all PR #1–#5 `margo` review fixes applied — **0 unused prototype warnings**, **0 sprite/dimension errors**, **0 Lua errors**, **332/332 bilingual locale parity**, **102/102 ER recipes craftable (`0` orphans)**, and **1,005-entity steady-state `~1.26 ms/tick` (`~793 UPS`)** with zero `--benchmark-consistency` desyncs.
> **Sprite Mode**: **`M.USE_CUSTOM_SPRITES = true`** (all 318 RGBA PNGs — 244 entity/shadow/4-way directional sprites, 59 64×64 icons, 11 256×256 tech icons, 4 effects — loaded and verified cleanly in Factorio 2.1.28).

---

## 1. Executive Summary Matrix

| Verification Category | Mode / Scope | Result | Measured Key Metrics |
|---|---|---|---|
| **Prototype & Unused Data Audit (Pure Base)** | `base + recycler + engineering-revolution` (`USE_CUSTOM_SPRITES = true`) | **PASS** | `374,864` properties checked, **0 warnings**, exit `0` |
| **Prototype & Unused Data Audit (Space Age)** | `base + elevated-rails + quality + space-age + recycler + engineering-revolution` | **PASS** | `723,817` properties checked, **0 warnings**, exit `0` |
| **Automated End-to-End Suite (Pure Base)** | `er-tests` (2,200 ticks, Suites 1–6) | **PASS** | **77 / 77 PASS, 0 FAIL**, `0` errors |
| **Automated End-to-End Suite (Space Age)** | `er-tests -EnableOptionalMods` (2,200 ticks) | **PASS** | **77 / 77 PASS, 0 FAIL**, `6.87s` wall-clock |
| **Tech Tree DAG & Recipe Reachability** | Kahn topological sort + unlock check | **PASS** | `214/214` (base) & `294/294` (SA) cycle-free; `17/17` ER techs reachable; `102/102` ER recipes craftable (`0` orphans) |
| **Bilingual Localization Parity (`en` / `zh-CN`)** | Static parser across all 18 CFG sections | **PASS** | **332 / 332 keys** identical, **0 missing**, **0 empty** |
| **GUI Inspector Smoke Test** | `remote.call("engineering_revolution", "get_entity_info", unit)` | **PASS** | **50 / 50 ER entities** return valid §3.3 inspector schema |
| **Playable Interactive Sandbox** | `engineering-revolution/er-sandbox` (all 5 zones / 10 domains) | **PASS** | `0` Lua errors, `0` warnings; `1.19–1.62 ms/tick` (`--benchmark-consistency` PASS) |
| **105-Entity Multi-Domain Benchmark** | `er-bench-100` (4 mech nets + thermal + optics/EM/HE) | **PASS** | `1.144 ms/tick` (2,000 ticks), **`~0.90 ms/tick` steady-state** (`~1,115 UPS`), consistency PASS |
| **1,005-Entity Multi-Domain Benchmark** | `er-bench-1000` (28 mech nets + 41 thermal/pneumatic + 29 frontier optics/EM/HE groups) | **PASS** | `1.556 ms/tick` (2,000 ticks), **`~1.26 ms/tick` steady-state** (`~793 UPS`), consistency PASS |

---

## 2. Real Factorio 2.1.28 Bugs Caught & Fixed During Wave 3 QA

Running the full cross-domain automated test suite against the real Factorio 2.1.28 headless engine uncovered **3 real runtime bugs** (all fixed cleanly by their owning Wave 2 domain engineers and re-verified to 100% PASS):

1. **`mod/scripts/cryogenics.lua:558-559` (fixed by `@industry-eng`, #33 -> #34)**:
   - *Symptom*: `Fluid index 4 is out of bounds. Valid indexes are from 1 up to 3` on tick 30 when `er-heat-pump` runs `er-heat-pump-chill`.
   - *Root Cause*: In Factorio 2.1, setting a 1-input / 2-output recipe dynamically shrinks `entity.fluids_count` from 4 to 3.
   - *Fix*: Scanned `1..(entity.fluids_count or 0)` dynamically and added strict `index <= fluids_count` bounds guards across `cryogenics.lua`, `chemistry.lua`, and `metallurgy.lua`.
2. **`mod/scripts/endgame.lua:168` (fixed by `@frontier-eng`, #35 -> #37)**:
   - *Symptom*: Fallback direct-delivery path called `ent.remove_fluid({ name = fc.name, amount = fc.amount })`, which throws `Arguments count error for 'remove_fluid': Expected 2 arguments but 1 were given` in Factorio 2.1.28.
   - *Fix*: Added `consume_entity_fluid(ent, fluid_name, amount)` scanning `1..(ent.fluids_count or 0)` and invoking 2-arg `ent.remove_fluid(i, take)` (also audited `electromagnetism.lua`).
3. **`mod/scripts/mechanical.lua:129` (fixed by `@core-eng`, #36 -> #38)**:
   - *Symptom*: `er-clutch` (`type = "lamp"`) ignored red/green circuit disable conditions because Factorio 2.1 sets `entity.status = 61` (`disabled_by_control_behavior`) and `cb.circuit_condition.fulfilled = false` while leaving `entity.disabled_by_control_behavior == false`.
   - *Fix*: Added `is_clutch_circuit_blocked(entity)` checking `entity.disabled_by_control_behavior`, `entity.status`, `cb.circuit_enable_disable` + `circuit_condition.fulfilled`, and logistic condition in both `is_clutch_engaged` and the clutch inspector.

---

## 3. Playtests 1–3 & Energy Conservation Results (Measured In-Engine)

### 3.1 Playtest 1 — Same Row, 3 Products (Mechanical RPM Sharing, Cold-Start & Splitter)
| Scenario | Expected | Measured in Factorio 2.1.28 | Verdict |
|---|---|---|---|
| Waterwheel (`120 RPM`) -> 3 assemblers (gears, pipes, belts) | `40 RPM` (`0.6667x`) each | `0.6667x`, `0.6667x`, `0.6667x` | **PASS** |
| Jam middle assembler (`full_output`) | Middle still conducts; outer 2 jump to `60 RPM` (`1.0000x`) | `asm1 = 1.0000x`, `asm3 = 1.0000x` | **PASS** |
| Starve middle assembler (empty input) | Middle still conducts; outer 2 stay `60 RPM` (`1.0000x`) | `asm1 = 1.0000x`, `asm3 = 1.0000x` | **PASS** |
| Refill middle assembler | Automatic re-entry to `40 RPM` (`0.6667x`) | `asm1 = 0.6667x`, `asm2 = 0.6667x` | **PASS** |
| Cold-start from `0 RPM` via circuit-disengaged `er-clutch` | Stalled (`0` crafts), burner-inserter still loads `>= 2` iron plates; engaging clutch immediately resumes crafting | Stalled `0` crafts, inserter loaded plates, `+2` gears immediately after clutch engaged | **PASS** |
| `er-power-splitter` (`50/50`) protecting `er-blower` vs 4 bus assemblers | Blower gets `60 RPM` (`A = 1.00`); 4 assemblers get `15 RPM` (`0.2500x`) each | Blower `Blowing (A = 1.00)`, `asm1 = 0.2500x`, `asm4 = 0.2500x` | **PASS** |

### 3.2 Playtest 2 — Finite Coal + 1 Waterwheel (Thermal + Airflow + Steam Loop)
| Scenario | Expected | Measured in Factorio 2.1.28 | Verdict |
|---|---|---|---|
| Rig B (Waterwheel -> Blower -> Combustion Chamber -> Boiler -> Steam Engine -> Flywheel + 3 assemblers) vs Rig A (Waterwheel -> 3 assemblers) | Steam loop assemblers strictly faster than direct `0.667x`; shared `er-central-smelter` smelts ore | `1.00x > 0.67x` (while charging flywheel); `er-central-smelter` smelted `3` plates on shared heat pipe | **PASS** |
| Combustion Chamber airflow conservation (identical 20 coal + thermal accumulator) | Blown chamber heats hotter AND strictly burns MORE coal (zero free energy!) | Blown burned **`63.14 MJ`** vs unblown **`35.94 MJ`**; accumulator `26.5°C` vs `21.4°C` | **PASS** |
| `stone-furnace` airflow boost | Increases BOTH crafting speed AND coal consumption proportionally | Speed **`1.60x`** vs `1.00x`; consumption bonus **`+60%`** | **PASS** |
| `er-waste-heat-recoverer` conservation & decay | Recovers `<= 35%`, `<= 450°C` while smelter works; decays passively with zero pinned heat when smelter stops | Heated `15.0°C -> 17.1°C` while active; decayed `200.0°C -> 83.2°C` passively via cooling fin when idle | **PASS** |
| Coal & water cutoff -> spin-down -> refill -> autonomous recovery | Smooth spin-down to `disabled_by_script = true`, then autonomous restart on refill | Spun down cleanly (`disabled = true`), recovered autonomously (`+13` gears after refill) | **PASS** |

### 3.3 Playtest 3 — Electrification, Persistence & Loop Conservation
| Scenario | Expected | Measured in Factorio 2.1.28 | Verdict |
|---|---|---|---|
| `er-generator` with idle electric grid | Draws **0 RPM**; sibling assembler keeps full `120 RPM` (`2.00x`) | Sibling assembler **`2.0000x`** | **PASS** |
| Bridged electric grid -> remote `er-electric-motor` + `er-mechanical-drill` + assembler | Generator draws proportional RPM; remote drill mines ore & assembler crafts | Remote drill mined ore (`>= 1`), remote assembler crafted `9` gears | **PASS** |
| Closed `er-generator <-> er-electric-motor` conservation loop (seeded `1 MJ`, no external source) | Strict decay toward `0` (`round-trip eff = 0.7225 < 1.0`) | Decayed to **`0.000x`** (`0` perpetual motion) | **PASS** |

---

## 4. Industrial & Frontier Domain Verification (Domains 5–11)

| Domain | Verified Behaviors & Measured Values | Verdict |
|---|---|---|
| **5. Metallurgy** | `er-blast-furnace` airflow boosted (`3.50x > 2.0x`) -> `er-molten-pool` -> `er-casting-machine` direct-cast `5` iron gears; shaft-driven `er-rolling-mill` rolled `13` steel plates | **PASS** |
| **6. Chemistry** | Chilled (`-40°C`) `er-reflux-condenser` ran at **`2.0000x`** vs ambient water **`1.0000x`**; connected `er-distillation-stage` gained **`+25%`** reflux productivity | **PASS** |
| **7. Cryogenics** | **True 2-stage passive counterflow crossover** (`300°C` / `0°C` inlets, `150°C` midpoint): **`hot_out = 117.6°C < 150°C`** AND **`cold_out = 188.0°C > 150°C`**! `er-heat-pump` 5-tile cryo aura cooled adjacent `er-superconducting-coil` to **`10.0 T`**; blocking hot output cleanly stalled heat pump (zero free cooling); `er-cooling-tower` airflow boosted **`2.50x`** vs `1.00x` | **PASS** |
| **8. Optics** | `er-laser-emitter` (`2 MW`) -> `er-optical-mirror` -> `er-beam-splitter` (`P1 + P2 <= P_in`) -> `er-focusing-lens` -> `er-optical-processor` (**`+25.0%`** productivity) & `er-optical-absorber` (heated `er-heat-pipe` to `18.1°C` in 2s). Direct `emitter -> er-optical-pv`: **`910,000 W <= 912 kW`** (`0.455 < 1.0` round-trip conserved) | **PASS** |
| **9. Electromagnetism** | `er-magnetic-sorter` stalled at `0 T`; `er-magnet-pole` (`3 T`) enabled sorter at `1.0000x` (`0%` prod) & `er-induction-heater` at **`6.25x`**; cooled `er-superconducting-coil` (`10 T`) boosted sorter to **`3.33x`** and **`+30.0%`** productivity | **PASS** |
| **10. High-Energy** | Linear beamline (`10 + 25 = 35 MeV >= 30 MeV`) worked immediately (`er-beam-enrich-steel` crafted); Uncooled Ring capped at `100 MeV < 150 MeV` stalled `er-beam-high-energy-matrix`; Superconducting Ring (`>= 150 MeV`) unlocked target (`3.067x`, crafted `6` matrices); adding 2nd extractor + 2nd target reduced per-target speed to **`1.533x`** (multi-target current sharing!) | **PASS** |
| **11. Ground Endgame** | Empty `er-joint-trial-hub` trial failed cleanly with **0 structures damaged** and structured `deficit_log` (`Failed in Phase 1 (Bulk Surge)`); supplied Tier 1 sustained 3-phase run completed cleanly (`trials_completed = 1`) | **PASS** |

---

## 5. Scale, UPS & Determinism Benchmarks (`--benchmark` + `--benchmark-consistency`)

All benchmarks were executed silently in WSL2 Factorio 2.1.28 headless on real `.zip` saves with `--benchmark-consistency` enabled (verifying deterministic state consistency with zero desyncs):

| Benchmark Save | Active Tracked ER Entities | Mechanical Networks | Ticks × Runs | Total Update Time | Raw Avg ms/tick | Steady-State ms/tick* | Estimated Steady UPS | 60 UPS Headroom | Consistency |
|---|---:|---:|---|---:|---:|---:|---:|---:|---|
| **Baseline Freeplay** (`--create`) | 0 | 0 | `1,000 × 1` | `1,055.4 ms` | `1.055 ms` | `~1.05 ms` | `~948 UPS` | `15.8×` | **PASS** |
| **`er-sandbox` (All 10 Domains)** | Live 5-zone showcase | 4 | `1,000 × 3` | `1,192–1,624 ms` | `1.338 ms` | `~1.28 ms` | `~780 UPS` | `13.0×` | **PASS** |
| **`er-bench-100` (105 Active ER)** | **105** | 4 | `1,000 × 3` | `2,139–2,758 ms` | `2.369 ms` | — | — | — | **PASS** |
| **`er-bench-100` (2,000 ticks, final)** | **105** | 4 | `2,000 × 1` | `2,288.8 ms` | `1.144 ms` | **`~0.90 ms`** | **`~1,115 UPS`** | **`18.6×`** | **PASS** |
| **`er-bench-1000` (1,005 Active ER)** | **1,005** | 28 | `1,000 × 3` | `2,194–3,339 ms` | `2.845 ms` | — | — | — | **PASS** |
| **`er-bench-1000` (2,000 ticks, final)** | **1,005** | 28 | `2,000 × 1` | `3,111.5 ms` | `1.556 ms` | **`~1.26 ms`** | **`~793 UPS`** | **`13.2×`** | **PASS** |

> *Note on Steady-State ms/tick*: In `er-bench-100` and `er-bench-1000`, tick 1 performs one-time 10-chunk terrain generation & entity placement (`max` spike = `495.8 ms` and `590.2 ms` respectively in the final custom-sprite + post-review build). Subtracting that single setup tick over 2,000 ticks yields steady-state simulation costs of **`~0.90 ms/tick`** (105 ER entities) and **`~1.26 ms/tick`** (1,005 ER entities — an incremental delta of only **`+0.36 ms/tick` for +900 active multi-domain machines**, or ~400 ns per entity per tick, maintaining **13.2× headroom** below the 16.67 ms 60 UPS budget!).

---

## 6. Reproducible Commands (WSL2 Headless Only)

```powershell
# 1. Pure base full 77-assertion integration + conservation + audit suite:
pwsh -File .\tools\run_tests.ps1 -TestTicks 2200

# 2. Space Age + Quality + Elevated Rails compatibility suite:
pwsh -File .\tools\run_tests.ps1 -EnableOptionalMods -TestTicks 2200

# 3. Playable 10-domain interactive sandbox smoke test:
pwsh -File .\tools\run_tests.ps1 -Scenario engineering-revolution/er-sandbox -TestTicks 300

# 4. Baseline headless benchmark + consistency check:
pwsh -File .\tools\run_tests.ps1 -Benchmark -BenchmarkTicks 1000 -Heavy

# 5. Optional manual desktop deployment (ONLY run manually when you want to play locally):
pwsh -File .\tools\deploy_local.ps1
```
