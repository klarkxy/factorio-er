# 0.1.1 地面主线验收 · Ground route checks

2026-12-31 · Factorio 2.1.28 build 88205 · 本体、仅品质、Space Age 三种组合。本文记录一次本地验证和复现方法。设计目标见[总纲](MEGASTRUCTURES.md)，玩家操作见[手册](../PLAYER_GUIDE.md)。

## 从开局走到发射场

| 玩家能做的事 | 如何验证 | 实测 |
|---|---|---|
| 不拆飞船、远离水岸起步 | 自由模式清空原料，角色采集木石，走八种保底工艺。实际风力采矿、手搬和燃烧供热 | 第 10 张铁板触发热力实践。45 张铁板手作 10 张机械卡。断轴暂停研究，接回继续。第一张自动冶炼的铁板在第 38,113 刻入箱 |
| 改变供热距离 | 两套设备从 15°C 点火，对比紧贴和中间接两根热管 | 首板分别用 4,892 和 7,655 刻。后续九张都用 1,728 刻。热管增加预热负担，稳定供热后的产量一致 |
| 换源、堵料后继续生产 | 原采矿机、带、臂、炉、箱保持不变，木材直供换成煤炭加热管。限箱堵料后放开 | 连续 216,000 刻，净入箱 1,121 张。堵料 900 刻，解除后 45 刻内恢复。箱内 1,203 张加已用 57 张与生产统计 1,260 张相符 |
| 改变传动结构 | 两台风机、四台制造机、四段轴。对照共轴和分轴，每段 10 秒 | 一侧停工，另一侧共轴产 58 个齿轮、分轴产 30 个。拆左侧动力后，共轴两侧分别产 14、16 个，分轴两侧分别产 0、30 个 |
| 仅换动力源 | 保留两台工作端的实体编号和配方，分别换风力、内燃、蒸汽、电动 | 每 8 秒产出 24、48、62、64 个齿轮。电动机和发电机往返 72.25%，闭环初始 3 MJ 最终耗尽 |
| 供热增益可见 | 风路受阻、没有燃料或已经达到上限都不计入里程碑 | 燃烧室实际增加耗料和供热时才解锁「炉火借风」 |
| 回收尾矿 | 每种原矿分别先只送 4 块，再加 4 份尾矿，回送其中 4 块 | 净增 1 块。没有第二批尾矿时停机。旧布局可补尾矿或让原矿直接进炉 |
| 自动发射与复飞 | 普通品质，无控制线。太阳能及蓄电池供电，真实总装、加注、机械臂装载。换测控、断供、读回两份存档 | 单座箭段总装厂的间隔为 160 秒，两座并联为 80 秒。本体和仅品质各连续 12 次，分别耗用 240 个分段、24,000 单位推进剂和 12 个载荷 |
| 演示和通关分开 | 沙盒从零分段启动，等待两次升空。自由模式在首发时检查引擎胜利状态 | 三组沙盒均在 6,450 刻内完成两发，回传四份数据，未触发游戏结束。旧试车保留自己的记录，不再记作首次发射 |

角色操作由脚本驱动，移动使用定位。开局数据不包含真实玩家走路、设计和决策时间。航天测试从已开放 22 项主线科技、供应标准工业原料的工厂起步。两段测试之间的完整科研与工业扩建仍需连续游玩。材料路线审计覆盖原油和煤气替代路径。

The opening uses a real character and world resources with scripted movement. The separate flight fixture starts at researched ground technology and supplies industrial ingredients. It produces stages, propellant and payloads, counts native automatic launches and reloads a save during assembly and a second one after the first flight. The fast scenario, menu and camera use shortcuts for presentation or regression speed and do not establish end-to-end play time.

## 重现与定位 · Reproduction

以下命令从仓库根目录运行。设定 `FACTORIO_BIN` 为已安装的游戏可执行文件，`ER_TEST_OUT` 为工作树外的临时父目录。每次创建独立子目录。可加 `--mod <zip>` 测试 [prepare_play.ps1](../../tools/prepare_play.ps1) 生成的玩家包。命令默认使用本体，`--preset quality` 或 `--preset space` 选择可选依赖。

```powershell
$common = @('--factorio', $env:FACTORIO_BIN, '--out', $env:ER_TEST_OUT)
python -B tools/tests/line_check.py @common --mode industrial
python -B tools/tests/line_check.py @common --mode industrial --industrial-soak --preset quality
python -B tools/tests/line_check.py @common --mode orbit --orbit-endurance
python -B tools/tests/line_check.py @common --mode orbit --orbit-endurance --preset quality
python -B tools/tests/line_check.py @common --mode tour --preset space
python -B tools/tests/line_check.py @common --preset space --old-mod "$env:ER_PREVIOUS_MOD"
python -B tools/tests/shaft_check.py @common --layout balance
python -B tools/tests/shaft_check.py @common --layout rows --cells 128 --cycles 900 --runs 2
python -B tools/tests/shaft_check.py @common --layout grid --cells 720 --runs 2 --compare-mod "$env:ER_REFERENCE_MOD"
```

- [测试入口](../../tools/tests/line_check.py)用单独的验证模组加载原生自由模式。旧档参数指向受影响的 0.1.0 源码目录，如提交 `d7f8ce8` 中的 `mod/`。Space Age 的 `space_finish_script.get_no_victory()` 在升级前为真，升级后和新档均为假。本体仍由模组接管首次发射。
- [航天](../../tools/tests/line/orbit.lua)在本体和仅品质上运行。2.1.28 的 `--test-save` 不会写出所请求的自动存档，测试只在本机回环地址启动临时存档进程，关闭公开与局域网可见性，用新进程逐次重载。不要在正常玩家目录运行存档探针。
- [开局](../../tools/tests/line/industrial.lua)和[沙盒](../../tools/tests/line/tour.lua)分别检查手采过渡、供热恢复和演示航天。核心回归用 [run_tests.ps1](../../tools/run_tests.ps1)，默认用例本体 1,231、仅品质 1,247、Space Age 1,251 项通过。开局专项 135，旧试车 1,516，热力气流 56，控制与面板 86，品质插件 73，防御 65。
- 桌面图形客户端运行 `python -B tools/tests/line_check.py @common --mode capture --movie`。另加 `--shot orbit` 录制末段总装与升空。使用 `profile/script-output/ground/clip/%04d.png`，每两刻一帧，按每秒 30 帧合成。正常 1 倍缩放取 `overview-*.png`。截图中关闭 GUI 和实体信息。飞行镜头从第 19 段开始，菜单从 17 段开始，自动供料检查从 0 开始。
- 旧版测试快照见 [0.1.0](VERIFICATION_REPORT.md)。客户端实测包括可见运动、按负载变速和停机，尚未覆盖真人多人、所有方向的鼠标操作、完整深空胜利及自然整局通关。当前数据不能用于承诺 20 或 100 小时的通关时长。

## 迁移与诊断回归 · Regression cases

- 在受影响的 0.1.0 副本预先放好两台破碎筛分机（`er-crusher-screener`），分别选铁矿和铜矿尾矿再选配方并各放入一块非常见品质矿石。升级前料斗只有 3 个矿槽，不能接收尾矿。回归用例在未修复的升级包上报错，修复后两者均为 6 槽，原矿保留，能收入 4 份尾矿。该检查随 `--old-mod` 和品质或太空时代组合运行。
- 加注塔的低温配方只计算输入端冷却剂。实测 15°C 回流不能消除入口的 0 / 30 缺口。若从入口送入 15°C，面板给出实测温度和 ≤ −20°C 的上限。输入 −20°C 后机器恢复。
- 开局专项要求入队前有 0 个预制齿轮、至少 3 根手作传动轴。本次两轮实测均有 8 根，见下方引擎日志。先手作并点验 9 个齿轮，再制作物流设备，合计扣除 27 张铁板、3 根轴。最终背包里有 12 条传送带和 3 台机械臂。
- 鼓风机的南边和东西边各有两个传动轴口。图集校验按实际朝向检查全部 24 个接座的中心像素。

### 引擎原始输出 · Native hand-crafting evidence

0.1.1 的开局专项先手作九个齿轮，等它们出现在背包后再分别制作传送带、机械臂。单独的自由模式测试 [industrial.lua](../../tools/tests/line/industrial.lua) 仍使用原生队列从铁板递归合成中间材料。两条路径都不直接补发齿轮。以下为本体下默认和冷启动的真实引擎输出节选。

```powershell
pwsh -File tools/run_tests.ps1 -WorkTag gears-proof-base
pwsh -File tools/run_tests.ps1 -WorkTag gears-proof-start -TestArg startup
```

Default, base only

```text
   0.000 2026-12-31 20:09:23; Factorio 2.1.28 (build 88205, linux64, headless, space-age)
   0.895 Checksum of engineering-revolution: 2408171119
   1.968 Checksum for script __level__/control.lua: 641538263
   9.006 Script @__level__/control.lua:16: [ER-TEST] PASS: Logistics inputs: 0 ready gears, 27 plates and 8 hand-crafted shafts
   9.006 Script @__level__/control.lua:16: [ER-TEST] PASS: Craft nine gears for logistics from eighteen plates
   9.091 Script @__level__/control.lua:16: [ER-TEST] PASS: Logistics hand-crafted intermediate stock: 9 gears
   9.092 Script @__level__/control.lua:16: [ER-TEST] PASS: Logistics consumes six gears for belts and three for inserters
   9.092 Script @__level__/control.lua:16: [ER-TEST] PASS: Hand crafting reserved 27 plates and 3 shafts in total
  10.539 Script @__level__/control.lua:16: [ER-TEST] PASS: PR-3a Unlocked recipe queue produced twelve belts and three inserters
  10.566 Script @__level__/control.lua:16: [ER-TEST] SUMMARY: 1231 PASSED, 0 FAILED
  10.573 Info RunTest.cpp:105: Test passed at tick 2161
```

Cold startup, base only

```text
   0.000 2026-12-31 20:09:35; Factorio 2.1.28 (build 88205, linux64, headless, space-age)
   0.856 Checksum of engineering-revolution: 2408171119
   1.904 Checksum for script __level__/control.lua: 641538263
  42.420 Script @__level__/control.lua:16: [ER-TEST] PASS: Logistics inputs: 0 ready gears, 45 plates and 8 hand-crafted shafts
  42.420 Script @__level__/control.lua:16: [ER-TEST] PASS: Craft nine gears for logistics from eighteen plates
  42.733 Script @__level__/control.lua:16: [ER-TEST] PASS: Logistics hand-crafted intermediate stock: 9 gears
  42.733 Script @__level__/control.lua:16: [ER-TEST] PASS: Logistics consumes six gears for belts and three for inserters
  42.733 Script @__level__/control.lua:16: [ER-TEST] PASS: Hand crafting reserved 27 plates and 3 shafts in total
  49.742 Script @__level__/control.lua:16: [ER-TEST] PASS: PR-3a Unlocked recipe queue produced twelve belts and three inserters
  51.914 Script @__level__/control.lua:16: [ER-TEST] SUMMARY: 135 PASSED, 0 FAILED
  51.917 Info RunTest.cpp:105: Test passed at tick 42001
```

## 稳定网络性能 · Performance

Windows 版无头运行，固定同一份工厂存档，按旧、新、新、旧的顺序交替跑，每轮 1,800 刻，校验读数与引擎 checksum。对照组为本轮相同的机械求解器和美术资源，尚未启用稳定转速下的动画复用。每刻平均耗时包含整个游戏，括号内是每 30 刻的第 15 刻上所有脚本耗时中位数。并行工作负荷和硬件影响绝对值。

| Layout | Before, ms | After, ms |
|---|---:|---:|
| 10,303 个实体，连通且满载 | 3.763 (41.784) | 2.122 (17.122) |
| 2,048 个实体，空闲 | 0.962 (8.681) | 0.518 (4.804) |
| 3,709 个实体，反复拆接 | 2.063 (14.405) | 1.515 (5.444) |

重连当刻的脚本耗时中位数仍约 101 毫秒。大范围重建仍会出现尖峰。稳定转速下，原生帧随游戏推进，脚本只处理可能脱开的动力端、鼓风机和分批检查的失效绘制对象。传动比或连接关系改变时重建网络后立即整网同步。不要用平均值替代最重单刻或客户端帧率的验收。

## 正常缩放和负载录像

![同一镜头下的设备轮廓](../images/ground-lineup.png)

[客户端传动录像](../images/ground-drive.mp4) · [末段总装与发射录像](../images/ground-launch.mp4)

前两排按用途排成对。发电机采用外露电枢和三根瓷柱，电动机采用带散热肋的圆筒。破碎机为对滚齿，回收机为往复剪切。蒸汽机有水平连杆，内燃机为 V 型双缸。机械鼓风机的偏心叶轮和侧齿轮区别于立式电扇。点击放大观察机械臂以外的主体部件。代表性画面用于对照，不代替真人盲认测试。

在地面录像的同一取景框运行 `python -B tools/tests/verify_motion.py <profile/script-output/ground/clip>`。首台压机的窗口平均每帧变化像素数约为 1,604、360、0、431、1,602。对应阶段为单台、四台过载、断轴、重连和卸载。风轮在断轴阶段继续旋转，另一路钻机和研究中心保持活动。该录像采用 1.294 倍缩放，静态对照采用 1 倍。发射录像剪取最后总装和升空，测控不用控制线路。
