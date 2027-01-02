# 地面主线验收 · Ground route checks

使用原生自由模式、默认科研价格和普通品质测试。版本 0.2.0 从新地图起步。下列命令会创建独立配置，使用专门的验证模组。请把存档、日志和截图放在仓库外的测试目录。

```sh
python -B tools/tests/line_check.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --mode industrial
python -B tools/tests/line_check.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --mode industrial --industrial-recovery
python -B tools/tests/line_check.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --mode industrial --industrial-soak
python -B tools/tests/line_check.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --mode research
python -B tools/tests/line_check.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --mode orbit --orbit-endurance
```

| 测试 | 观察点 | 证据边界 |
| --- | --- | --- |
| [正常开局](../../tools/tests/line/industrial.lua) | 实际背包保留 6 根轴与 2 根热管。手采和风力采矿，冷启动，手作 5 张机械卡，研究断轴与恢复，首条自动线 | 脚本控制走位和搭建。使用原生库存、采矿、制作和研究，保留坠机现场 |
| 重建与持续生产 | `--industrial-recovery` 先把轴和热管封存，手采重建。长测观察缺料、堵塞、换热源和恢复后 216,000 刻的交付 | 对照 37.5 铁板/分的额定速度，保留停机时间 |
| [研究到发射](../../tools/tests/line/research.lua) | 不授予科技。实际触发 10 铁板、建发电机、5 钢材、500 蒸汽和 5 硫磺。研究中心消耗 21,953 张卡，实机完成两次发射 | 研究速度加快，六种卡各制第一批，余卡、设备与原材料预置。科研表面独立于航天表面，分开核对统计 |
| [发射长测](../../tools/tests/line/orbit.lua) | 阶段组装、火箭燃料断供和恢复、切断测控站电源、自动升空、遥测回流。中途保存并从副本再次启动 | 授予发射所需前置并提供有限中间材料。启用长测时另跑 12 次连续发射 |
| [经济与配比](../../tools/balance/README.md) | 原生热力网络与石炉对照，主线科研卡和工时，连续水油平衡、整批车间及火箭预算 | 数量核算与研究队列模型不能代替真人通关计时 |

`--preset quality` 在本体上启用品质。完整扩展使用 `--preset space`。其首发是地面里程碑，原生深空胜利保持不变。要求本体胜利的 research 和 orbit 模式仅用于本体或品质组合。沙盒使用 `--mode tour`。

The industrial run exercises the physical starter chain, including missing fuel, blocked output and recovery. The research run pays the complete ground bill in native labs using supplied stock and accelerated research. The separate orbit endurance fixture grants the flight prerequisites. No result here measures a human playthrough or interplanetary victory. Use the [technology checks](PROGRESSION.md) for prerequisite reachability and the [engine scenarios](README.md#testing) for individual systems.
