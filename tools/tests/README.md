# 专题回归测试

## 原生 GUI

从仓库根目录运行，需要 Python 3.9 或更高版本和 Factorio 2.1（已验证 2.1.28）。脚本只用 Python 标准库。Python 和 Factorio 在同一系统中运行，Linux 下可用 `python3` 和 Linux headless 版。

当 `factorio` 在 PATH 中时，以下命令分别测试基础版、仅启用品质（`quality`）和完整太空时代 DLC 组合（`quality` + `elevated-rails` + `space-age`）。

```sh
python tools/tests/gui.py
python tools/tests/gui.py --quality-only --locale zh-CN
python tools/tests/gui.py --dlc --locale en
```

也可以用 `--factorio` 指定可执行文件。下面的 PowerShell 示例使用指向它的环境变量。

```powershell
python tools/tests/gui.py --factorio "$env:FACTORIO_BIN" --locale zh-CN
```

每次运行都会创建独立临时目录，复制当前检出的 `mod/`，将 [gui.lua](gui.lua) 作为测试场景，用独立配置启动 `--test-scenario`。可用 `--temp-root` 指向已有的临时目录。运行结束后自动清理，无需部署模组或准备存档。

**通过条件**为进程正常退出且日志含 `[ER-GUI] PASS`。提前结束、超出 tick 上限或断言失败都会返回非零退出码。失败时先看终端末尾的事件、tick 和场景行号。

- **检查器**通过真实测试玩家的 `selected` 和 `opened` 检查离合器双动作、悬停防抢焦、刷新复用、主动切换、叠加层清理、实体销毁和跨地表行为。
- **手册**检查入口、分支页、扩展主题、翻译、刷新后导航控件的有效性及关闭后的按钮状态。
- **操作与生命周期**检查独立切换离合器和联锁、固定与解除、关闭后不回弹，以及联试开始后旧按钮不能触发中止。

Factorio 禁止脚本直接抛出 `on_gui_click`。场景把真实 GUI 控件传给原有点击处理函数，设备操作使用场景独立的状态。测试不向模组增加接口。实际鼠标命中、画面排版和多人联机仍需客户端核对。

## 存档副本迁移与无头性能基线

[migration_check.ps1](migration_check.ps1) 仅在 `H:\Temp\factorio-er\save-copies\` 下的临时副本上测试旧存档升级（默认生成 `v0.1.0` `SCHEMA_VERSION = 1` 的 Freeplay 与运行中工厂存档并在副本上校验 `v1 -> v2` 迁移及 `v2` 幂等二次加载；传入 `-SourceSave <path>` 时前后校验源存档 SHA-256 零改动）。[perf_baseline.ps1](perf_baseline.ps1) 生成确定性存档并运行 C++ `--benchmark`，输出空闲、满载、集中建拆、断线重连与长时运行趋势的 JSON 与终端汇总。

```powershell
pwsh -File .\tools\tests\migration_check.ps1 -Preset Base -WorkTag local
pwsh -File .\tools\tests\perf_baseline.ps1 -Preset Base -WorkTag local
```
