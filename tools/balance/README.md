# 首发科研和生产预算 · Ground economy

Run these tools with Python 3.10+ and Factorio 2.1. They use only the standard library and an isolated game profile. The headless and Windows executables both support the scenario runner. Put all outputs in a new test directory outside the checkout.

```sh
python -B tools/balance/run_ground.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR"
python -B tools/balance/run_ground.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --preset quality --skip-iron
python -B tools/balance/run_ground.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --preset space --skip-iron
```

`--mod` accepts a source directory or a packaged ZIP. Each run prints its new directory. It contains `budget.json`, logs and a prototype snapshot at `<preset>/profile/script-output/industry.json`. To price a different launch cadence without loading the game again, pass the snapshot to the offline calculator.

```sh
python -B tools/balance/ground.py "$SNAPSHOT" --flights 2
python -B tools/balance/ground.py "$SNAPSHOT" --flights 12 --json
```

## Boundaries

- [Loaded prototypes](industry/control.lua) include native and optional research after data updates. The snapshot reads the current research prices and records finite formulas level by level on a scratch force. Probabilistic recipes are excluded. Any selected production route missing a recipe, machine or unlock stops the analysis.
- [Iron](measure/control.lua) starts with ambient machines. Only ore and fuel are supplied directly. It observes output at 1, 10, 100 and 1,000 plates, a one-coal run, an interrupted feed and a real wind-driven drill dropping into a furnace. Check the native burner's remaining fuel and internal heat, not just the number of items missing from the input slot. The mod and unmodified stone furnace use separate profiles.
- [Required research](ground.py) starts at `er-launch-complex` and visits each dependency once. Practice events cost no cards. The two science-only plans use fractional batches, ordinary recipes without productivity, and exclude buildings, fuel, power generation, launches and optional research. `science` uses basic oil processing. `science_cracking` cracks both cuts to gas, with the additional water required for both conversions. Each unit of steam consumes one water.
- [First-flight budget](ground.py) uses integer batches and carries stock forward. `INVESTMENT` lists the explicit sample equipment purchases. The plan pays for sites and flights separately. The ordinary route uses basic oil for gas and advanced oil for heavy and light cuts, keeping surplus oil products. The precision plan buys a lathe before turning gears, balls, frames and mechanical cards. No other branch is assumed. Coal in `raw` is an ingredient. Additional `coal_equivalent` covers operating heat for smelting and science steam, excluding cold starts, power generation and transport.
- Research queue times model dedicated one-speed card lines and lab slots. Inputs, construction, power and practice triggers are treated as immediately available. Cards are reserved in whole sets, one set per research unit. A line only starts after its recipe unlocks. Before belts, use one hand line and one lab. Compare stockpiling and on-demand operation. This is an isolated scheduling study, not elapsed playtime.

## 实机复核

按[地面主线验收](../../docs/dev/GROUND_ROUTE.md)检查自由模式。用 `--mode research` 在一张新地图里依次完成五项实践、六类实机制卡、付费研究和连续发射。这个测试加快研究中心，并补足各批次之外的科技卡和航天物料。不要用加速日志推断玩家游戏时长。

[中文分析](../../docs/BALANCE.md) · [English report](../../docs/BALANCE.en.md)
