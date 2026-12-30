# Ground economy calculator

[中文分析](../../docs/BALANCE.md) · [English report](../../docs/BALANCE.en.md)

Use Python 3.10 or later. Everything runs offline using the standard library. From the repository root run

```sh
python -B tools/balance/analyze.py
python -B tools/balance/analyze.py --plan 20 7 1 0.8 3 10 --ammo 100 --late 60 360 0.7
python -B tools/balance/analyze.py --json
python -B tools/balance/test_balance.py -v
```

The six plan arguments are total hours, pre-data hours, reserved hours, productive fraction, dedicated waterwheels and labs. Ammo adds regular magazines per calendar hour as an explicit sensitivity. Late arguments are sustained cards per minute **of each type**, scheduled hours and productive fraction. The JSON report includes per-stage costs, alternate recipes, trial withdrawals, machine-hours, conditional schedules and the level-by-level long-run budget. A trial-price sensitivity in JSON is for comparison only. No script writes to game prototypes or player saves.

## Reading the measurements

The bundled [schema 2 snapshot](baseline.json) was captured from Engineering Revolution 0.1.0 on Factorio 2.1.28 with the base preset. The game supplied the steam power price directly in this run, at 20 red cards and 15 seconds each. The ground path uses 10,260 red cards, 10,125 green cards, 8,950 blue cards and 7,800 engineering data cards. Tier 1 consumes another 60 engineering data cards.

| Standard trial | Settlements | Engineering data cards | Matrices | Steam | Coolant |
| --- | ---: | ---: | ---: | ---: | ---: |
| Tier 1 | 180 | 60 | 60 | 3,600 | 2,400 |
| Tier 2 | 180 | 120 | 120 | 7,200 | 4,800 |
| Tier 3 | 180 | 240 | 240 | 14,400 | 9,600 |

Each hub has its own force. The observer reads that force’s item and fluid consumption counters every tick. It records each outgoing phase’s last debit before switching to the next recipe. Each successful second is checked against the recipe rate. The archive retains the draw counts, first and last observation ticks, and subtotals of all nine phases. The three trial totals must match the cumulative counters.

In this run the first debit became visible at tick 61 and the last at tick 10,801 relative to starting each trial. This gives 180 one-second settlements with one tick of observation lag. The JSON report exposes these separately under `trials[].active_seconds`, `observed_seconds`, `observation_lag_ticks` and `trace`. The production lines use separate counters. Their official item totals are in `trace.official_production`, grouped by product over three windows. For example, all six card-producing lines together produced 283, 280 and 283 engineering data cards.

### Reference run

The final local base-game capture used Factorio 2.1.28 on Windows and finished at tick 33,001. The production and map snapshots were both re-exported from the same 0.1.0 build.

## Rebuild the evidence

Use a clean Factorio 2.1.28 Linux headless installation, an isolated writable scratch folder and the checked-out mod. Set BIN to the absolute binary path and SCRATCH to an existing writable scratch root. From the repository root, in Bash, run

```bash
set -eu
work=$(mktemp -d "$SCRATCH/erec-XXXXXXXX")
mkdir -p "$work/mods" "$work/data/scenarios/er-economy" "$work/data/scenarios/er-map"
ln -s "$PWD/mod" "$work/mods/engineering-revolution"
cp tools/balance/capture.lua "$work/data/scenarios/er-economy/control.lua"
cp tools/balance/survey.lua "$work/data/scenarios/er-map/control.lua"
printf '[path]\nread-data=__PATH__executable__/../../data\nwrite-data=%s/data\n' "$work" > "$work/config.ini"
printf '%s\n' '{"mods":[{"name":"base","enabled":true},{"name":"engineering-revolution","enabled":true},{"name":"quality","enabled":false},{"name":"space-age","enabled":false},{"name":"elevated-rails","enabled":false}]}' > "$work/mods/mod-list.json"
for scenario in er-economy er-map; do
  "$BIN" -c "$work/config.ini" --mod-directory "$work/mods" --check-unused-prototype-data --test-scenario "$scenario" --test-ticks 33400
done
python3 -B tools/balance/normalize.py "$work/data/script-output/er-balance.json" "$work/new.json"
python3 -B tools/balance/analyze.py --snapshot "$work/new.json" --maps "$work/data/script-output/er-map-samples.json" --json
python3 -B tools/balance/normalize.py "$work/data/script-output/er-balance.json" --check --maps "$work/data/script-output/er-map-samples.json"
echo "$work"
```

Run both scenarios only in temporary headless worlds. The first command normalizes the raw game export into a new file. The second computes a report with the new measurements and map sample. The final check compares those measurements with [baseline.json](baseline.json) and [maps.json](maps.json) and reports changed sections without writing either file. A price change is reported as a difference in the technology table. Review differences before refreshing the archive or its regression anchors.

## Boundaries

- [capture.lua](capture.lua) reads prices before granting recipe access. A separate force samples level prices. All three tiers use default durations, with no forced progress.
- Each output line is automatically fed, unloaded every 15 ticks and supplied with surplus power. After 600 warm-up ticks, measure three 10,800-tick windows. Collected inventory counts from all 21 rigs are summed by product and cross-checked against the game's production counters for each window. Divide total output by nine minutes. The single-target rate and split-beam rates measure independent feeds. They do not include logistics losses.
- [survey.lua](survey.lua) uses five fixed seeds and the default scenario map controls. Count entities at coordinates in the half-open square from minus radius to plus radius on both axes. Each resource amount counts once within each square. Oil is counted in wells and excluded from the solids budget.
- [economy.py](economy.py) follows actual prerequisite edges and verifies pre-research access. Ordinary recipes are expanded recursively with deterministic outputs. Each alternate route pays for its own prerequisite research and conversion machines before crediting savings. The reference bill and additions are named CORE and ROUTES. Steam is a delivered utility. Conventional furnace coal assumes 90 kW and 4 MJ per coal. Smelter heat, plant electricity, mine and belt construction, player travel and losses are separate.
- Refining reserves heavy oil before converting the excess to light oil, then to gas. Cracking water is charged once. Furnace, assembly and chemical work use speed-one equivalents. For a redeployed machine multiply uptime by actual speed. Neither summed equipment hours nor the scripted test duration measures campaign length.
