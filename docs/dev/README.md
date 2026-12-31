# 开发文档 · Developer documentation

[《异星工厂：巨构》系统设计总纲](MEGASTRUCTURES.md)描述目标体验与验收边界。[施工索引 #18](https://github.com/klarkxy/factorio-er/issues/18)跟踪进度和依赖。下文记录现有版本，施工前请区分两者。

[中文首页](../../README.md) · [English home](../../README.en.md) · [玩家手册](../PLAYER_GUIDE.md) · [Player guide](../PLAYER_GUIDE.en.md)

这里会涉及完整科技树和胜利条件。These pages include the full research tree and victory conditions.

| 需要查什么 / Task | 入口 / Start here |
| --- | --- |
| 实体、配方、科技卡和前置 / IDs, recipes, cards and prerequisites | [Prototype index](PROTOTYPES.md) · [22-node ground route](PROTOTYPES.md#ground-route) · [0.1.1 主线验收 / Ground route checks](GROUND_ROUTE.md) |
| 模块调度、存档和蓝图覆盖 / Scheduling, saves and blueprint overlays | [Architecture](ARCHITECTURE.md) · [Update order](ARCHITECTURE.md#update-order) · [Controls](ARCHITECTURE.md#entity-lifecycle-and-blueprints) |
| 航天、旧试车、检查器 / Launch, legacy trials and inspector | [Flight and telemetry](ARCHITECTURE.md#launch-control) · [Legacy trials](ARCHITECTURE.md#joint-trials) · [Remote calls](ARCHITECTURE.md#inspector-native-tooltip-boundary-and-remote-calls) |
| 复现检查 / Reproduce a check | [Testing](#testing) · [GUI](../../tools/tests/README.md) · [Art](../../tools/art/README.md) · [Economy](../../tools/balance/README.md) |
| 设计沿革 / Design history | [玩法设计草案](DESIGN_SPEC.md)保留原始提案。[Verification report](VERIFICATION_REPORT.md) records earlier runs. Use the source and current commands below for new work. |

## 本地开发 · Local development

目标游戏为 Factorio 2.1。模组名、版本和可选依赖见 [info.json](../../mod/info.json)。从仓库根目录运行下列命令。玩家包只包含游戏所需内容，开发场景需要源码副本。

Target Factorio 2.1. Read the mod name, version and optional dependencies from [info.json](../../mod/info.json). Run commands from the repository root. Use the source tree for developer scenarios.

### 独立试玩目录 · Isolated Windows profile

[prepare_play.ps1](../../tools/prepare_play.ps1) 需要 PowerShell 7.2 以上和已有的 `factorio.exe`。示例中 `FACTORIO_BIN` 指向该可执行文件，`ER_PLAY_DIR` 是尚不存在的新目录。每次生成使用新路径，已有目录会被拒绝。

Use PowerShell 7.2 or later. Set `FACTORIO_BIN` to the installed Windows executable and `ER_PLAY_DIR` to a fresh destination outside the source tree. The script prepares a separate profile using the installed game.

```powershell
pwsh -File .\tools\prepare_play.ps1 -FactorioExe "$env:FACTORIO_BIN" -Destination "$env:ER_PLAY_DIR"
```

| 选项 / Option | 行为 / Behavior |
| --- | --- |
| 默认 / Default | 从元数据生成版本化 ZIP，创建独立配置、开局存档和三个快捷方式。Build a versioned ZIP, create `start/Riverside.zip`, check a 240-tick save load and a 720-tick sandbox launch, then write menu, new-game and sandbox shortcuts. |
| `-SpaceAge` | 启用太空时代、品质和高架铁路。Enable Space Age, Quality and Elevated Rails together. |
| `-Seed` | 指定开局种子，默认 `427520`。Choose the starter map seed. |
| `-PackageOnly` | 仍需提供游戏路径。Only build and inspect the archive under `mods/`. Skip the profile, save, engine checks and shortcuts. |

ZIP 保留互动沙盒、四段标题演示与 6 个原生“提示与技巧”实时模拟，排除 `scenarios/er-tests/` 和已被替换的 `graphics/pilot/`。开局存档与玩家存档分开。The player archive contains the sandbox, four menu simulations, six live Tips & Tricks simulations, and active artwork. Developer scenarios and the retired pilot sheets stay in the source tree.

### 源码联接 · Developer installation

[deploy_local.ps1](../../tools/deploy_local.ps1) 单独管理 Windows 模组目录中的 `engineering-revolution`，默认位置为 `%APPDATA%\Factorio\mods`。需要直接从源码试玩时再选择此方式。修改代码后重启游戏。

The deployment helper writes to the selected mods directory. A junction follows edits in [mod/](../../mod/). A copy must be refreshed after edits. Restart Factorio to load changes. Choose the relevant command.

同名旧版源码目录和新版 ZIP 并存时，先核对 `factorio-current.log` 的 `Loading mod engineering-revolution`。2.1.28 会选用更高的版本。Check which version actually loaded before debugging a source edit.

| 操作 / Action | PowerShell |
| --- | --- |
| 创建源码联接 / Link source | `pwsh -File .\tools\deploy_local.ps1` |
| 复制独立副本 / Stage a copy | `pwsh -File .\tools\deploy_local.ps1 -Copy` |
| 移除脚本管理的部署 / Remove the managed deployment | `pwsh -File .\tools\deploy_local.ps1 -Remove` |

## Testing

以下是复现命令和判断标准。用例覆盖范围以仓库脚本为准。These are procedures and completion criteria. Record the actual game build, enabled mods, scenario, tick limit and log when reporting a run.

### 主场景 · Headless scenarios

[run_tests.ps1](../../tools/run_tests.ps1) 是 Windows + WSL2 的本地入口。默认发行版为 Ubuntu，可用 `-WslDistro` 指定其他发行版。先用 `-VersionOnly` 核对脚本配置的 Linux 无界面程序。脚本复用工作目录和日志，请按顺序运行。

The helper links the checkout's `mod/` into a shared WSL run directory. It expects the headless executable at the path configured in the script and the Windows H drive mounted at `/mnt/h`. Run one invocation at a time. The shared log is `H:\Temp\factorio-er\logs\test-run.log`. For other layouts use a separate Factorio write-data directory and mod directory containing the source mod, then pass `--test-scenario engineering-revolution/er-tests`, `--test-ticks` and, for a targeted suite, `--test-arg`.

```powershell
pwsh -File .\tools\run_tests.ps1 -VersionOnly
pwsh -File .\tools\run_tests.ps1 -TestTicks 2400
pwsh -File .\tools\run_tests.ps1 -TestTicks 2400 -EnableOptionalMods
pwsh -File .\tools\run_tests.ps1 -TestArg startup -TestTicks 45000
pwsh -File .\tools\run_tests.ps1 -TestArg defense -TestTicks 1500
pwsh -File .\tools\run_tests.ps1 -TestArg trial -TestTicks 24000
pwsh -File .\tools\run_tests.ps1 -Scenario engineering-revolution/er-sandbox -TestTicks 720
```

`-EnableOptionalMods` adds the three DLC dependencies to any of these runs. The wrapper defaults to the base set and enables `--check-unused-prototype-data` unless `-SkipUnusedCheck` is supplied.

| 入口 / Entry | 范围 / What the source checks | 完成点 / Completion |
| --- | --- | --- |
| [默认 / Default](../../mod/scenarios/er-tests/control.lua) | [Prototype audit](../../mod/scenarios/er-tests/audit.lua), [22-node progression](../../mod/scenarios/er-tests/progression.lua), [blueprint overlays and revival](../../mod/scenarios/er-tests/blueprints.lua), [armor and mixed grids](../../mod/scenarios/er-tests/armor.lua), industrial rigs, cold starts and shortened trial cases | Tick 2,160 |
| [`startup`](../../mod/scenarios/er-tests/startup.lua) | 冷启动、轴驱科研与风助炉。M and T cards are manufactured and consumed in the steam research rig. The separate [industrial test](../../tools/tests/line/industrial.lua) starts in freeplay with a character. | Tick 42,000 |
| [`defense`](../../mod/scenarios/er-tests/defense.lua) | 洗涤、雷达、联锁、蒸汽和脉冲攻击。Checks pollution hysteresis, radar hold and reset, projectile areas and friendly protection. | Tick 1,170 |
| [`trial`](../../mod/scenarios/er-tests/trial.lua) | 三档完整试车、断供与恢复。Checks inserter-fed tiers 1–3, power dips, exact debits, recipe tampering, retained surplus, replay, per-force trial records and force merges. | Tick 22,610 |
| [`worldgen`](../../mod/scenarios/er-tests/worldgen_test.lua) / [`protection`](../../mod/scenarios/er-tests/protection_test.lua) / [`nuclear_cryo`](../../mod/scenarios/er-tests/nuclear_cryo_test.lua) / [`advanced_industry`](../../mod/scenarios/er-tests/advanced_industry_test.lua) / [`handbook_menu`](../../mod/scenarios/er-tests/handbook_menu_test.lua) / [`perf_baseline`](../../mod/scenarios/er-tests/perf.lua) | 专题独立回归（34 资源地貌、非破坏保护、核裂变/聚变与深冷、生物/催化/光刻、主菜单 #4 长循环、性能基线烟测），亦已并入默认集成套件。 | Tick 900–2,400 |
| [`er-sandbox`](../../mod/scenarios/er-sandbox/control.lua) | 六个展区和防御靶场。Run `line_check.py --mode tour` to check two flights without a victory interruption. | A short smoke run only checks loading. |

对断言场景，确认进程正常退出、汇总失败数为零且日志显示测试完成。只跑到 tick 上限不能判为通过。For assertion suites require a clean exit, zero failures in the suite summary and a completed test. The sandbox has no automatic finish. Exercise travel, the range and a full tier 1 run separately.

Use the [shaft comparison](../../tools/tests/shaft_check.py) for actual factory saves. The default `-Benchmark` creates a fresh map. A test that merely requests an autosave cannot establish that a usable checkpoint was written. See the [reproduction commands](GROUND_ROUTE.md).

### 专题检查 · Focused checks

**原生界面 / Native GUI.** [gui.py](../../tools/tests/gui.py) uses Python 3.9+ and a temporary mod copy. Run Python and Factorio on the same system. Use `--factorio` for an explicit executable or put `factorio` on PATH.

```sh
python tools/tests/gui.py --locale zh-CN
python tools/tests/gui.py --dlc --locale en
```

The runner requires exit code zero and `[ER-GUI] PASS`. [The scenario](../../tools/tests/gui.lua) uses real GUI elements and calls handlers directly for button actions. Check pointer targeting, scaled layout, visible animation and multiplayer behavior in a client. See [GUI test details](../../tools/tests/README.md).

**委托 / Commissions.** [commissions.lua](../../tools/tests/commissions.lua) is a standalone scenario. In an isolated test profile with the source mod enabled, copy it to `<write-data>/scenarios/er-commissions/control.lua`. Run Factorio with that profile and `--test-scenario er-commissions --test-ticks 2200`. Check the `[CHECK]` lines and successful test completion. The scenario exercises production deltas, deadlines, order modes, gauges and force merges in its own state.

**美术与经济 / Art and economy.** Follow the [art tool prerequisites](../../tools/art/README.md) and [balance snapshot instructions](../../tools/balance/README.md). These repository checks cover the graphics manifest, port definitions and offline calculations. Engine loading and play duration require separate evidence.

```sh
python -B tools/build_sprites.py --validate-only
python -B tools/test_visuals.py
python -B tools/balance/analyze.py
python -B tools/balance/test_balance.py -v
```

## 维护文档 · Editing documentation

- 首页保留安装和玩法概览。Keep the home pages concise and update paired player guides together.
- 玩家专题包括 [防务](../DEFENSE.md)、[装备](../ARMOR.md)、[委托](../PROJECTS.md)、[试车](../TRIAL.md)与[供给估算](../BALANCE.md)。English references cover [defense](../DEFENSE.en.md), [equipment](../ARMOR.en.md), [commissions](../PROJECTS.en.md), [trials](../TRIAL.en.md) and [balance](../BALANCE.en.md).
- [文档插图](../images/)与[游戏贴图](../../mod/graphics/)分开维护。Use the [sprite registry](../../mod/prototypes/sounds_and_sprites.lua) for in-game assets and the diagrams for connections.
