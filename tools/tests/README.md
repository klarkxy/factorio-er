# 巨构专项验收

[地面主线](../../docs/dev/GROUND_ROUTE.md)说明各个场景的适用范围。使用独立的新目录作为输出目录。所有测试均可直接从源码运行。

## 自由模式与产线

```sh
python -B tools/tests/line_check.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --mode industrial
python -B tools/tests/line_check.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --mode research
python -B tools/tests/line_check.py --factorio "$FACTORIO_BIN" --out "$ER_TEST_DIR" --mode orbit --orbit-endurance
```

- `industrial` 使用实际开局背包，保留飞船。加 `--industrial-soak` 测一小时吞吐，或用 `--industrial-recovery` 测手采重建。
- `research` 实际消耗主线全额科技卡并完成两次自动发射。设备、原料和补充卡为测试预置，实验室加速。
- `orbit` 直接给发射所需研究，检查装配、断供、测控切换、存读档和发射间隔。长测另跑 12 次连续发射。
- `tour` 检查沙盒发射不触发胜利。`capture` 使用图形客户端，支持 `--shot ground|orbit|lineup` 及 `--movie`。
- [生产预算](../balance/README.md)单列制卡、全厂订单和熔炼、科研队列实测与估算。传动专项见 [shaft_check.py](shaft_check.py)。

## 原生界面

```sh
python -B tools/tests/gui.py --factorio "$FACTORIO_BIN" --locale zh-CN
python -B tools/tests/gui.py --factorio "$FACTORIO_BIN" --dlc --locale en
python -B tools/tests/industry_layout_check.py --factorio "$FACTORIO_BIN" --temp-root "$ER_TEST_DIR" --preset all
```

[交互场景](gui.lua)检查右侧原生字段、主动固定和关闭详情、离合器操作、悬停切换、设备销毁、跨地表与中英文手册。游戏禁止脚本模拟原生点击事件，场景会把实际控件交给同一个处理函数。实际鼠标命中和缩放仍需图形客户端复核。[分类与覆盖场景](industry_layout.lua)检查制作标签、功能子行和矿机作用范围。

## 规模

[perf_baseline.ps1](perf_baseline.ps1)创建确定性地图，用游戏基准工具记录空闲、满载、建拆、重接和持续运行趋势。

```powershell
pwsh -File .\tools\tests\perf_baseline.ps1 -Preset Base -WorkTag local
```
