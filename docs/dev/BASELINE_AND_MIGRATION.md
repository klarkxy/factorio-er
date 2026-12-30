# 基线、可选依赖与存档迁移边界（Issue #19）

> 关联总纲：[MEGASTRUCTURES.md](MEGASTRUCTURES.md) · 架构现状：[ARCHITECTURE.md](ARCHITECTURE.md) · 原型清单：[PROTOTYPES.md](PROTOTYPES.md) · 专题测试：[tools/tests/README.md](../../tools/tests/README.md)

本文记录《异星工厂：巨构》（*Factorio: Megastructures*）在启动 `#20`–`#39` 结构重构前的实测基线（基于 `v0.1.0` 代码库与 Factorio `2.1.28`）、内部标识与显示名称分离约定、三种依赖组合的独立验证结果、仅基于副本的旧存档迁移核查，以及同条件无头性能基线。

> [!IMPORTANT]
> 源码检查、无头自动测试、存档副本迁移测试、C++ `--benchmark` 基准测试与尚未执行的客户端实机项目在本文中**严格分列**，不以无头测试替代实机画面、键鼠交互或多人联机证据。

---

## 1. 验证环境与工具链基线

| 项目 | 实测版本 / 路径 | 状态与说明 |
| --- | --- | --- |
| Factorio Headless（WSL2 Ubuntu） | `2.1.28 (build 88205, linux64, headless)` · Map output `2.1.28-4` | 所有无头回归、迁移与 `--benchmark` 的统一执行引擎 |
| Factorio Windows 客户端 | `H:\SteamLibrary\steamapps\common\Factorio\bin\x64\factorio.exe` (`2.1.28.88205`) | 含官方数据包 `core`、`base`、`quality`、`elevated-rails`、`space-age` 及内置 `recycler` |
| 硬件环境 | AMD Ryzen 7 5800X (8C/16T), 32 GB RAM, RTX 5070 Ti | WSL2 挂载隔离运行目录 `/tmp/factorio-er-*` 与日志目录 `H:\Temp\factorio-er\` |
| Python / Node | Python `3.13.13` (`Pillow 13.0.0`, `NumPy 2.3.5`), Node `v26.10.0` | 运行贴图校验、离线视觉/原型契约测试与数值平衡回归 |
| 本机缺失的旧命令行工具 | 独立 `lua` CLI、ImageMagick `magick` CLI | Windows 与 WSL 均未安装；已新增纯 Python 替代套件 [tools/test_visuals.py](../../tools/test_visuals.py) 并将全部随包 PNG 纳入 [manifest.json](../../mod/graphics/manifest.json) |

### 1.1 `v0.1.0` 代码与资产盘点基线

- **可放置实体**：`51` 种（`ENTITY_SPECS` 中的 `50` 种工业建筑 + `er-steam-turret`）。
- **物品与流体**：`66` 种物品（`51` 种建筑放置物品 + `15` 种中间体/科研卡/弹药/护甲/装备模块）、`5` 种自定义流体。
- **配方与科技**：`117` 条手写 `er-*` 配方（自动排除引擎生成的 `68` 条 `-recycling` / `-barrel` 派生配方）、`34` 项 `er-*` 科技。
- **运行时模块**：`17` 个确定性调度模块（`defense`、`pneumatic`、`thermal`、`power`、`mechanical`、`metallurgy`、`chemistry`、`cryogenics`、`electromagnetism`、`optics`、`highenergy`、`endgame`、`milestones`、`commissions`、`research`、`motion`、`gui`）。
- **本地化键值**：`mod/locale/{en,zh-CN}/` 共 `12 × 2 = 24` 个 `.cfg` 文件（双语各 **`1,202` 个键，差异为 `0`**），外加沙盒场景 `er-sandbox.cfg` 双语各 **`40` 个键，差异为 `0`**。
- **随包图像资产**：`mod/` 下共 **`362` 张 PNG**（`entity/` `276` 张 + `icons/` `66` 张 + `technology/` `18` 张 = `360` 张透明通道精灵/图标，以及 `graphics/ground-victory.png` 与 `thumbnail.png` `2` 张全画幅图像），现已 **100% 纳入 `mod/graphics/manifest.json`** 并由 `build_sprites.py --validate-only` 强制校验无遗漏文件。

---

## 2. 显示名称与内部标识分离约定

为避免在 `#20`–`#38` 多线并行重构期间无谓破坏既有蓝图标签、测试脚本、远程调试接口、资源路径与存档迁移钩子，PR-0 确立**“展示层全面切换为《异星工厂：巨构》 / *Factorio: Megastructures*，底层内部标识保持冻结”**的边界契约：

| 维度 | 当前约定值 | 策略 | 说明 |
| --- | --- | --- | --- |
| 模组显示标题（`info.json` `title`） | `Factorio: Megastructures (异星工厂：巨构)` | **已更新** | 主菜单模组列表与日志迁移横幅展示新名称 |
| 双语显示名（`[mod-name]` / `[item-group-name]`） | EN: `Factorio: Megastructures`<br>ZH-CN: `异星工厂：巨构 (Factorio: Megastructures)` / `异星工厂：巨构` | **已更新** | 制作栏分组悬停名、设置说明、试车提示前缀与沙盒场景标题同步更新 |
| 沙盒与试玩启动器快捷方式 | `Factorio: Megastructures — Interactive Sandbox` / `异星工厂：巨构 · 交互式综合沙盒` | **已更新** | [prepare_play.ps1](../../tools/prepare_play.ps1) 生成的桌面/目录 `.lnk` 同步为 `异星工厂：巨构 · *` |
| 模组内部包名（`info.json` `name`） | `engineering-revolution` | **冻结保留** | 决定虚拟资源根路径 `__engineering-revolution__/`、存档模组绑定与场景引用路径 |
| 原型与设置前缀 | `er-*`、分组 ID `engineering-revolution` | **冻结保留** | 实体、物品、流体、配方、科技、配方分类与 `settings.lua` 键名统一沿用 `er-*` |
| 持久化存储根键 | `storage.er`（当前 `SCHEMA_VERSION = 2`） | **冻结保留** | 所有领域表与 `migration_history` 统一挂在 `storage.er` 下 |
| 远程调用接口与蓝图标签 | `remote.interfaces["engineering_revolution"]`、标签 `"er-controls"` | **冻结保留** | 保持外部场景、测试套件与既有蓝图控制数据完全兼容 |

> [!NOTE]
> **未来何时才允许更改内部包名 `name`？** 仅当正式公开发布需要全新 Mod Portal 包名时，才在独立发版迁移 PR 中配合跨包迁移或新档声明一次性切换；在 `#20`–`#39` 施工周期内严禁重命名内部包名或 `er-*` 前缀。

---

## 3. 可选依赖与三预设独立验证矩阵

[mod/info.json](../../mod/info.json) 现已显式声明全部三项官方可选扩展依赖：

```json
"dependencies": [
  "base >= 2.1.0",
  "? quality",
  "? elevated-rails",
  "? space-age"
]
```

[tools/run_tests.ps1](../../tools/run_tests.ps1)、[tools/prepare_play.ps1](../../tools/prepare_play.ps1)、[tools/tests/gui.py](../../tools/tests/gui.py)、[tools/tests/migration_check.ps1](../../tools/tests/migration_check.ps1) 与 [tools/tests/perf_baseline.ps1](../../tools/tests/perf_baseline.ps1) 均已支持**三种独立预设**与 `-WorkTag <tag>` 隔离运行目录（互不覆盖 `/tmp/factorio-er-run-<WorkTag>` 与 `H:\Temp\factorio-er\logs\test-run-<WorkTag>.log`）：

1. **Base（纯净本体）**：仅启用 `base` + `engineering-revolution`（引擎数据阶段自动加载内置 `recycler 2.1.28`）。
2. **Quality-only（仅启用「品质」）**：启用 `base` + `quality` + `engineering-revolution`（命令行参数 `-QualityOnly` / `--quality-only`）。
3. **Space Age（完整官方扩展）**：启用 `base` + `quality` + `elevated-rails` + `space-age` + `engineering-revolution`（命令行参数 `-EnableOptionalMods` / `--dlc`）。

### 3.1 实测结果总表（Factorio `2.1.28` build `88205`）

| 验证套件 / 检查项 | 复现入口 | Base（本体） | Quality-only（仅品质） | Space Age（含品质+高架铁路） |
| --- | --- | --- | --- | --- |
| 原型未用字段检查 (`--check-unused-prototype-data`) | `run_tests.ps1` 默认开启 | **PASS**（`391,790` 属性，0 警告） | **PASS**（`392,415` 属性，0 警告） | **PASS**（`740,770` 属性，0 警告） |
| 科技树 DAG 拓扑无环与可达性 | `er-tests/audit.lua` | **PASS**（`231/231` 无环，`34/34` ER 科技可达） | **PASS**（`236/236` 无环，`34/34` ER 科技可达） | **PASS**（`311/311` 无环，`34/34` ER 科技可达） |
| 配方可达性与派生排除 | `er-tests/audit.lua` | **PASS**（`117/117` 可解锁，排除 `68` 派生） | **PASS**（`117/117` 可解锁，排除 `68` 派生） | **PASS**（`117/117` 可解锁，排除 `68` 派生） |
| 综合回归（全领域 + 蓝图 + 护甲 + 51 实体检查器） | `run_tests.ps1 -TestTicks 2400` | **PASS**（`183/183`，tick 1980） | **PASS**（`183/183`，tick 1980） | **PASS**（`183/183`，tick 1980） |
| 开局与红卡无电科研实跑 (`startup`) | `run_tests.ps1 -TestArg startup` | **PASS**（`26/26`，tick 43000） | **PASS**（`26/26`，tick 43000） | **PASS**（`26/26`，tick 43000） |
| 污染洗涤、雷达联锁、蒸汽炮与脉冲弹 (`defense`) | `run_tests.ps1 -TestArg defense` | **PASS**（`19/19`，tick 1170） | **PASS**（`19/19`，tick 1170） | **PASS**（`19/19`，tick 1170） |
| 三阶联合试车、欠供恢复与阵营合并 (`trial`) | `run_tests.ps1 -TestArg trial` | **PASS**（`1,516/1,516`，0 失败） | **PASS**（`1,516/1,516`，0 失败） | **PASS**（`1,516/1,516`，0 失败） |
| 互动沙盒加载与 900-tick 持续运行 (`er-sandbox`) | `run_tests.ps1 -Scenario engineering-revolution/er-sandbox -TestTicks 900` | **PASS**（exit 0，0 错误） | **PASS**（exit 0，0 错误） | **PASS**（exit 0，0 错误） |
| 原生 GUI 检查器、手册与翻译回调 (`gui.py`) | `tools/tests/gui.py`（`zh-CN` / `en`） | **PASS**（`92` 项 × 中英双语） | **PASS**（`92` 项 × 中英双语） | **PASS**（`92` 项 × 中英双语） |
| 生产委托与品质流量统计隔离 (`commissions.lua`) | `tools/tests/commissions.lua` | **PASS**（`10/10` 组，tick 1263） | **PASS**（`10/10` 组，含 `rare` 品质计数） | **PASS**（`10/10` 组，含 `rare` 品质计数） |
| 旧版 `v1 -> v2` 存档副本迁移与幂等重载 | `tools/tests/migration_check.ps1` | **PASS**（`360` ticks + 哈希零改动） | **PASS**（`360` ticks + 哈希零改动） | **PASS**（`360` ticks + 哈希零改动） |
| 性能基准工况构建与动态拓扑校验 (`perf_baseline`) | `run_tests.ps1 -TestArg perf_baseline -TestTicks 1200` | **PASS**（`9/9`） | **PASS**（`9/9`） | **PASS**（`9/9`） |

### 3.2 离线资产、视觉契约与经济平衡校验

| 检查项 | 命令 | 实测结果 |
| --- | --- | --- |
| 100% 随包 PNG 尺寸、透明通道、重心与端口边缘校验 | `python tools/build_sprites.py --validate-only` | **PASS**（`362/362` 张 PNG 全部通过，`mod/` 下未登记 PNG 数为 `0`） |
| 原型精灵规则、铸造双层图标、双语键值对齐与视觉覆盖层契约 | `python tools/test_visuals.py` | **PASS**（`5/5` 用例，`0.38s`） |
| 经济账本、产线采样与科研耗时回归 | `python -B tools/balance/test_balance.py -v` | **PASS**（`18/18` 用例，`0.06s`） |

### 3.3 标准复现命令（支持多工作树并发隔离）

```powershell
# 1. 三种依赖预设的综合无头验证（使用独立 -WorkTag 避免并行冲突）
pwsh -File .\tools\run_tests.ps1 -TestTicks 2400 -WorkTag verify-base
pwsh -File .\tools\run_tests.ps1 -TestTicks 2400 -QualityOnly -WorkTag verify-qual
pwsh -File .\tools\run_tests.ps1 -TestTicks 2400 -EnableOptionalMods -WorkTag verify-sa

# 2. 专项无头测试（startup / defense / trial / er-sandbox / perf_baseline）
pwsh -File .\tools\run_tests.ps1 -TestArg startup -WorkTag verify-startup
pwsh -File .\tools\run_tests.ps1 -TestArg defense -WorkTag verify-defense
pwsh -File .\tools\run_tests.ps1 -TestArg trial -WorkTag verify-trial
pwsh -File .\tools\run_tests.ps1 -Scenario engineering-revolution/er-sandbox -TestTicks 900 -WorkTag verify-sbx

# 3. 存档副本迁移校验（严禁修改源存档）与同条件 C++ --benchmark 基准
pwsh -File .\tools\tests\migration_check.ps1 -Preset Base -WorkTag verify
pwsh -File .\tools\tests\perf_baseline.ps1 -Preset Base -WorkTag verify

# 4. 离线贴图全覆盖、视觉契约与平衡回归
python tools/build_sprites.py --validate-only
python tools/test_visuals.py
python -B tools/balance/test_balance.py -v
```

---

## 4. 存档副本迁移机制与 `#20`–`#38` 重构兼容边界

### 4.1 严格基于副本的迁移测试机制

1. **本机存档核查**：只读巡检 `%APPDATA%\Factorio\saves` 确认当前本机玩家存档目录中无既有 `engineering-revolution` 个人战役存档（现有存档均为原版 Space Age 或 K2/SE/BZ 历史存档，未触碰任何文件）。
2. **版本化 Schema 升级（`SCHEMA_VERSION = 2`）**：
   - [mod/scripts/util/storage.lua](../../mod/scripts/util/storage.lua) 引入按目标版本号索引的顺序幂等钩子表 `M.MIGRATIONS` 与 `storage.er.migration_history` 审计记录。
   - `v1 -> v2` 钩子自动清理任何失效的 `LuaEntity` 引用，保留全部既有玩家/阵营状态，并将 `mechanical`、`pneumatic`、`optics`、`em`、`highenergy` 派生缓存标记为 `dirty = true` 以在读档后确定性重建网络。
   - [mod/migrations/0.1.0_baseline_guard.lua](../../mod/migrations/0.1.0_baseline_guard.lua) 作为 Factorio 原生迁移入口，对所有未执行过该脚本的 `v0.1.0` 旧档自动执行一次 `er_storage.migrate({ source = "0.1.0_baseline_guard" })`；随后的 `on_configuration_changed` 再次调用时保持严格幂等（`migration_count` 恒为 `1`）。
3. **副本隔离保护（[tools/tests/migration_check.ps1](../../tools/tests/migration_check.ps1)）**：
   - 所有被测存档一律先复制到 `H:\Temp\factorio-er\save-copies\<WorkTag>-<preset>\` 下运行，**绝不将源存档路径传给 Factorio**。
   - 指定 `-SourceSave <path>` 时，脚本在测试前后比对源文件的 **SHA-256 校验和与 UTC 修改时间**；默认自检模式下则动态构建真实的 `SCHEMA_VERSION = 1` Freeplay 存档与含 `14` 台运行中设备（水轮机、制造机、电路受控离合器、集中燃烧室、热管、冶炼炉、激光发射器、反射镜、光学加工台、联合试车中心）的工厂存档，在副本上完成 `v1 -> v2` 迁移、`360` ticks 持续生产验证与 `v2` 幂等二次加载验证。

### 4.2 `#20`–`#38` 重构变更的可迁移性分级清单

针对即将推进的《异星工厂：巨构》各阶段重构，旧存档（均须先备份并在副本上测试）兼容边界划分如下：

#### A. 可平滑自动迁移（旧档副本直接加载并继续运作）

| 变更类别（对应任务） | 迁移手段 | 旧档加载后表现 |
| --- | --- | --- |
| 显示名称、双语文本、主菜单模拟与美术重绘（`#19`, `#29`, `#31`） | 保持 `er-*` ID 与碰撞体积不变，仅替换贴图/动画层与 `.cfg` | 原地无缝生效，不影响既有产线与蓝图 |
| `storage.er` 新增运行时表字段或缓存结构（`#20`–`#38`） | 递增 `storage.lua` `SCHEMA_VERSION` 并在 `M.MIGRATIONS[v]` 补齐默认值 | 读档自动升级并记录 `migration_history` |
| 传动轴三合一合并：`er-shaft-corner`、`er-shaft-junction`、`er-power-splitter` -> `er-shaft`（`#21`） | `mod/migrations/*.json` 原型映射为 `"er-shaft"` + 读档重算 16 掩码连接 | 原位置自动替换为自连接 `er-shaft`，轴线保持连通 |
| 旧单一科研卡 `er-engineering-data` -> `er-card-mechanical`（`#24`） | `mod/migrations/*.json` 物品与配方映射 | 箱体、传送带与背包中的旧卡自动转为机械科研卡 |
| 蓝图控制标签 `er-controls` 扩展（`#20` 变速箱、`#28` 分光折射、`#30` 控制元件） | `controls.lua` 对缺失新字段采用安全默认值 | 旧蓝图与旧离合器/精馏塔设置完整保留 |
| 新增可选建筑、载具、装备模块与可选深加工支线（`#27`, `#32`, `#33`, `#36`, `#37`） | `on_configuration_changed` 同步科技解锁效果 | 已研发前置科技的旧档可直接解锁或继续研究新支线 |

#### B. 可加载但需玩家局部改造厂房（不崩溃、不死档，物理规则变化导致工况改变）

| 变更类别（对应任务） | 原因与迁移策略 | 玩家在旧档副本中需做的调整 |
| --- | --- | --- |
| 退役管道式导风与独立磁场光环：`er-air-duct`、`er-magnet-pole`、`er-superconducting-coil` 建筑（`#22`, `#27`） | 总纲明确废弃管道导风与二维磁场光环；迁移时安全移除退役实体（保留 `er-superconducting-wire` 物品）并清理 `storage.er` | 存档正常加载不崩溃；需将鼓风机改为开放四向对准炉体，并将低温冷媒管直接接入偏转磁体/聚变堆 |
| 刚性共轴转速 × 扭矩 + 距离损耗取代旧均分转速（`#20`） | 轴网求解器切换为同轴同速、过载同轴按比例减速与长距离摩擦损耗 | 既有轴网不断裂，但超长跨度轴线或重负载支路会直观减速，需补充动力源、变速箱或中远距离改用电力转换 |
| 原生 `HeatBuffer` 温阶调整与开放气流遮挡（`#22`） | 区分 `90 / 165 / 350 / 750 / 1100 °C` 温阶并启用实体遮挡 | 被实体挡住风道的炉体与串联末端低温炉需调整风口视线或改为并联供热 |
| 八学科扁平科研卡与外部轴驱综合研究中心取代无电原版 `lab`（`#24`） | 移除红绿蓝紫黄顺序门槛与无电 `lab` 特权 | 已完成科技保留，后续研究需建立接入传动轴的 `er-research-center` 并供应对应学科科研卡 |
| 终局胜利由 `er-joint-trial-hub` 切换为模块化地面火箭发射综合体（`#38`） | 总纲 §2 明确不再以旧联合试车阻断胜利，改以首次成功发射火箭通关 | 旧试车中心退役移除，通关目标切换为建造模块化发射场并完成首次发射 |

#### C. 必须新开存档方可获得完整目标体验的变更

| 变更类别（对应任务） | 为何旧存档无法等效迁移 |
| --- | --- |
| **坠毁现场开局、初始工程装甲与零金属木石保底起步（`#23`）** | 仅拆解残骸（无产能/供电功能）、预充能电池与个人建设机器人、从零手采手作过渡到首次机械科研与连续物流，属于 `on_init` / `on_player_created` 开局一次性闭环，已有中后期存档无法回溯验证开局防死锁体验 |
| **约 30～40 种自然资源（独立/复合矿床）与出生区连续平原+成片山脉地貌生成（`#25`）** | Factorio 已生成的地图区块（chunks）不会重写地形与矿脉；旧存档出生区仍只有原版 6 种矿，仅远端未探索新区块能刷出新矿种，且无法获得出生区地貌与基础资源保底 |
| **未来 Space Age 多星球环境与资源重分布（`#40`，当前仅做兼容护栏）** | 跨星球生物群系与资源分配属于世界生成层变更，未来启动 `#40` 时须以新档验收 |

---

## 5. 同条件无头性能基线（Factorio `2.1.28` `--benchmark`）

由 [tools/tests/perf_baseline.ps1](../../tools/tests/perf_baseline.ps1) 调用 [mod/scenarios/er-tests/perf.lua](../../mod/scenarios/er-tests/perf.lua) 通过 `--scenario2map` 生成确定性 `.zip` 基准存档，并使用引擎原生 C++ `--benchmark <save.zip> --benchmark-runs 2` 实测（结构化原始数据保存在 `H:\Temp\factorio-er\perf\perf-baseline-<preset>-pr0.json`）。

> [!NOTE]
> **测量条件说明**：以下数据采集于 WSL2 Ubuntu 无头模式（AMD Ryzen 7 5800X）。采集期间宿主机存在并行任务负载波动，因此表中同时列出 2 次独立重载运行的 **`BestAvgMs`（最佳单轮均值，更接近宿主机安静态仿真开销）** 与 **`MeanAvgMs`（双轮算术均值）**。后续 PR 做同条件性能回归对比时，应在安静宿主机上使用 `pwsh -File .\tools\tests\perf_baseline.ps1 -Preset Base -BenchmarkRuns 3` 对照 `BestAvgMs` 与持续运行窗口趋势。

### 5.1 五类标准工况实测结果（`MeanAvgMs` / `BestAvgMs`，单位：`ms/tick`）

| 工况代号 | 类别 | 规模与负载说明 | Ticks × Runs | Base (`Mean` / `Best` ms) | Quality-only (`Mean` / `Best` ms) | Space Age (`Mean` / `Best` ms) | Base 折算 UPS (`Best`) |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| `a0_empty_world` | (a) 空图底噪 | 平坦测试场，`0` 台 ER 实体 | `1000 × 2` | `1.165` / **`1.152`** | `0.959` / **`0.909`** | `1.008` / **`1.008`** | `868.1` |
| `a1_idle_1000` | (a) 千机空闲 | `1,002` 台已注册 ER 实体，0 燃料 / 0 原料 / 0 RPM | `1000 × 2` | `3.195` / **`2.464`** | `1.308` / **`1.294`** | `1.760` / **`1.724`** | `405.8` |
| `b1_steady_100` | (b) 百机满载 | `105` 台跨全领域运行中 ER 实体（`4` 轴网） | `1000 × 2` | `1.507` / **`1.507`** | `1.020` / **`1.009`** | `1.187` / **`1.156`** | `663.6` |
| `b2_steady_1000` | (b) 千机满载 | `1,005` 台跨全领域运行中 ER 实体（`28` 轴网） | `1000 × 2` | `2.213` / **`1.978`** | `1.500` / **`1.480`** | `1.861` / **`1.642`** | `505.6` |
| `c_burst_build_delete` | (c) 集中建拆 | `1,005` 台满载基底 + 每 100t 循环批量新建/拆除 `210` 台连通实体 | `1000 × 2` | `2.050` / **`1.845`** | `1.994` / **`1.878`** | `2.052` / **`1.940`** | `542.0` |
| `d_disconnect_reconn` | (d) 断线重连 | `1,005` 台满载基底 + 每 100t 循环切断/恢复 `39` 处轴网/热管/光路干线 | `1000 × 2` | `1.897` / **`1.839`** | `1.833` / **`1.793`** | `1.977` / **`1.977`** | `543.8` |
| `e1_sustained_1000t` | (e) 持续运行 | `1,005` 台自动补料满载工厂连续运行 `1,000` ticks（`0–16.7s`） | `1000 × 2` | `2.249` / **`2.011`** | `1.950` / **`1.774`** | `2.006` / **`1.964`** | `497.3` |
| `e2_sustained_3000t` | (e) 持续运行 | 同一满载存档连续运行 `3,000` ticks（`0–50.0s`） | `3000 × 2` | `2.039` / **`1.942`** | `2.074` / **`1.969`** | `1.966` / **`1.792`** | `514.9` |
| `e3_sustained_6000t` | (e) 持续运行 | 同一满载存档连续运行 `6,000` ticks（`0–100.0s`） | `6000 × 2` | `1.768` / **`1.746`** | `1.704` / **`1.689`** | `2.579` / **`1.651`** | `572.7` |

### 5.2 持续运行分段趋势与现有性能瓶颈观察

- **长时运行无累积泄漏**：在 `Base` 与 `Quality-only` 连续 `6,000` ticks（`100` 秒游戏时间）满载测试中，边际单 tick 耗时从前 `1,000` ticks 的 `~1.95–2.25 ms/tick` 平稳收敛至 `3,001..6,000` ticks 窗口的 **`1.333–1.496 ms/tick`**（`Space Age` 最佳单轮均值亦稳定在 **`1.651 ms/tick`**，另一轮在 `3,001..6,000` 窗口捕获到一次宿主机并发进程抢占尖峰 `205.56 ms`），未见随运行时间增长的表膨胀或脚本泄漏。
- **集中建拆与断线重连峰值（后续 PR 重点关注）**：在 `c_burst_build_delete`（单帧新建/销毁 `210` 台设备）中，`MaxMs` 峰值达 `49.2–82.7 ms`；在 `d_disconnect_reconn`（单帧切断/重连 `39` 条跨系统干线）中，`MaxMs` 峰值达 `26.0–37.0 ms`。`#20`（机械轴网）、`#21`（16 掩码自连接轴）、`#22`（开放气流遮挡）与 `#28`（八向光路）必须坚持**仅在拓扑变更时增量/脏标记重算、稳态 O(1) 或原生驱动**。
- **空闲实体扫描开销提示**：`a1_idle_1000`（`1,002` 台空闲设备）目前仍与满载同量级（`BestAvgMs` `1.29–2.46 ms/tick`），原因是当前 `v0.1.0` 各领域调度每 15/30 ticks 仍遍历注册表检查就绪状态并施加 `local_effect`；在 `#20` / `#30` 移除空闲 `-99.99%` `local_effect` 并收紧休眠快路径后应复测该指标。

---

## 6. 明确标记的未测项与客户端待验边界

以下项目**未在本次无头基线（PR-0）中执行或不由无头引擎覆盖**，须在对应功能施工及 `#39` 整体验收时通过 Windows 客户端实机补齐证据：

1. **Windows 图形客户端正常缩放动态视觉验收**：关闭辅助显示（Alt-mode off）、移开鼠标后，从主体机构运动区分运行、减速与停机（当前 `v0.1.0` 仍为静态贴图叠加 `motion.lua` 移动高光，待 `#21` / `#29` 重绘后实机录屏验收）。
2. **原生右侧实体悬浮框与左侧面板协同、超宽屏排版及物理鼠标命中**：`gui.py` 验证了真实 `LuaGuiElement` 构建、控件可见性与事件处理逻辑，但物理鼠标点击命中区域、超宽屏（如 `21:9` / `32:9`）主菜单留白与遮挡仍需客户端画面实测（`#30`, `#31`）。
3. **外部玩家真实长档副本测试**：因本机 `%APPDATA%\Factorio\saves` 中不存在历史 `engineering-revolution` 玩家手打存档，本次迁移测试使用的是由 `v0.1.0` Schema（`SCHEMA_VERSION = 1`）真实生成的 Freeplay 存档与 14 设备运行中工厂存档副本；后续若有外部测试者提供的实玩旧档，须继续使用 `pwsh -File .\tools\tests\migration_check.ps1 -SourceSave <path>` 仅在副本上核验。
4. **完整人工通关时长与双客户端多人联机**：`~20 小时`主线快通 / `~100 小时`丰富体验节奏目标，以及双客户端实时联机加入、蓝图同步与断线重连一致性（CRC），不在无头微基准覆盖范围内，留待 `#39` 整体验收独立报告。
