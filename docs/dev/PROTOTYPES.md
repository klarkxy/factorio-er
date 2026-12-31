# Prototype index

[Developer docs](README.md) · [Architecture](ARCHITECTURE.md) · [Entity IDs](#entities) · [Items and fluids](#items-and-fluids) · [Science cards](#science-cards) · [Recipes](#recipes) · [Research](#research)

The [prototype audit](../../mod/scenarios/er-tests/audit.lua) defines the inventory below. Count each ID once **within its prototype class**. A building, its item and its construction recipe usually share an ID.

| Class | Count | Scope |
| --- | ---: | --- |
| Placeable ER entities | 98 | 76 active industrial, shared-process, nuclear/fusion (`er-fission-reactor`, `er-fusion-reactor`), bio-industry (`er-bioreactor`), 4-building modular aerospace launch complex (`er-rocket-assembly-bay`, `er-propellant-umbilical`, `er-launch-control-station`, `er-launch-pad`), 8-way optics, unconditional byproduct-disposal (`er-solid-incinerator`, `er-flare-stack`, `er-effluent-evaporator`), scrap-shredding (`er-scrap-recycler`), shaft-driven defense (`er-mechanical-turret`) & research buildings (retired `er-air-duct`, `er-shaft-corner`, `er-shaft-junction`, `er-power-splitter`, `er-joint-trial-hub` hidden for migration safety), 10 ONI-style zero-code control and instrumentation entities, 6 macro-transport stations and vehicles, 5 modular defense installations (`er-steam-turret`, `er-prism-tower`, `er-cryo-turret`, `er-fire-control-center`, `er-heavy-artillery`), plus the engineered rock embankment |
| ER inventory items | 187 | 98 active placement items (+5 hidden retired migration items), 3 modular aerospace & orbital items (`er-rocket-stage`, `er-orbital-payload`, `er-orbital-telemetry`, +1 hidden internal `er-launch-pad-part`), 8 flat discipline science cards (+1 hidden legacy `er-engineering-data`), 10 non-mineral universal intermediates, 5 industrial engineering modules (`er-mod-*`), 11 fixed-recipe optional specialty alloys & materials, 4 solid byproducts (`er-slag`, `er-mineral-tailings`, `er-ash`, `er-bio-waste`), 24 solid raw and composite resource items (including `er-quartz-sand`), 1 terrain excavation capsule, 1 water-rail planner (`er-shipping-lane`), 1 aviation fuel, 2 ammunition items, 4 suits and 14 equipment items |
| Fluids | 12 | Three melts, coolant, conditioned rocket propellant (`er-conditioned-propellant`), reflux vapor, coal gas (`er-coal-gas`), natural gas, mineral brine, industrial wastewater (`er-wastewater`), acid leach effluent (`er-acid-effluent`), plus hidden virtual `er-mech-drive` |
| Authored recipes | 325 | Active multi-route industrial, nuclear/fusion, bio-industry, catalytic fine chemistry, aerospace launch complex, modular defense, composite-mineral, byproduct-disposal, closed-loop recycling, specialty-alloy, industrial-module, card, control, terrain, transport & equipment recipes (+ hidden deprecated migration stubs), excluding generated `-recycling` and `-barrel` suffixes |
| Active ER technologies | 73 | 59 canonical cross-disciplinary DAG nodes in [tech_catalog.lua](../../mod/prototypes/tech_catalog.lua) & [technologies.lua](../../mod/prototypes/technologies.lua) (including `er-oni-automation`, `er-sequence-control`, `er-maritime-shipping` & `er-aviation-logistics`), 3 ordnance nodes in [defense.lua](../../mod/prototypes/defense.lua), 11 field & vehicle gear nodes in [armor.lua](../../mod/prototypes/armor.lua) (+16 hidden zero-edge v0.1.0 migration stubs) |

## Entities

The first 50 footprints come from [`ENTITY_SPECS`](../../mod/prototypes/sounds_and_sprites.lua). Check the linked prototype for collision boxes and native fluid and heat ports. The separate [shaft port table](ARCHITECTURE.md#shaft-ports) describes mechanical connections. [Working indicators](ARCHITECTURE.md#working-indicators) attach to existing entities.

### Thermal

[Prototypes](../../mod/prototypes/thermal.lua) · [Runtime](../../mod/scripts/thermal.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-firebox` | 基础燃烧室 | 2×2 | `reactor` |
| `er-combustion-chamber` | 集中强制燃烧室 | 3×3 | `reactor` |
| `er-heat-pipe` | 工业导热管 | 1×1 | `heat-pipe` |
| `er-underground-heat-pipe` | 地下隔热导热管 | 1×1 | `assembling-machine` |
| `er-basic-smelter` | 基础导热冶炼炉 | 2×2 | `furnace` |
| `er-central-smelter` | 工业合金冶炼炉 | 3×3 | `furnace` |
| `er-heat-boiler` | 热管蒸汽锅炉 | 3×2 | `boiler` |
| `er-thermal-accumulator` | 工业蓄热体 | 3×3 | `heat-pipe` |
| `er-waste-heat-recoverer` | 余热回收器 | 2×2 | `heat-interface` |
| `er-geothermal-well` | 地热取热井 | 3×3 | `mining-drill` |
| `er-fission-reactor` | 工业核裂变反应堆 | 5×5 | `reactor` *(40 MW +100% neighbor bonus, non-destructive SCRAM at ≥ 940 °C)* |
| `er-solid-incinerator` | 固体废料焚烧窑 | 2×2 | `assembling-machine` |

### Mechanical

[Prototypes](../../mod/prototypes/mechanical.lua) · [Runtime](../../mod/scripts/mechanical.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-hand-crank` | 手摇曲柄台 | 2×2 | `simple-entity-with-owner` |
| `er-windmill` | 小型风车 | 3×3 | `simple-entity-with-owner` |
| `er-large-windmill` | 大型风力涡轮 | 5×5 | `assembling-machine` *(passive, 2 mod slots)* |
| `er-waterwheel` | 岸边水轮机 | 3×3 | `simple-entity-with-owner` |
| `er-combustion-engine` | 内燃原动机 | 3×3 | `assembling-machine` |
| `er-steam-engine` | 机械蒸汽机 | 3×3 | `storage-tank` |
| `er-high-pressure-turbine` | 高压蒸汽轮机 | 3×5 | `storage-tank` |
| `er-shaft` | 传动轴（16 掩码自动连接） | 1×1 | `simple-entity-with-owner` |
| `er-underground-shaft` | 地下传动轴 | 1×1 | `pipe-to-ground` |
| `er-gearbox` | 工业变速箱 | 1×1 | `simple-entity-with-owner` |
| `er-clutch` | 可控离合器 | 1×1 | `lamp` |
| `er-flywheel` | 储能飞轮 | 3×3 | `assembling-machine` *(passive, 2 mod slots)* |
| `er-mechanical-inserter` | 贯通轴驱机械臂 | 1×1 | `inserter` |
| `er-long-mechanical-inserter` | 贯通轴驱长臂机械臂 | 1×1 | `inserter` |
| `er-mechanical-drill` | 机械采矿机 | 3×3 | `mining-drill` |
| `er-mechanical-assembler` | 机械通用制造机 | 3×3 | `assembling-machine` |
| `er-crusher-screener` | 破碎筛分机 | 3×3 | `assembling-machine` |
| `er-precision-lathe` | 精密车铣床 | 3×3 | `assembling-machine` |
| `er-research-center` | 综合研究中心 | 3×3 | `lab` |
| `er-mechanical-turret` | 轴驱机炮塔 | 2×2 | `ammo-turret` |
| `er-shaft-corner` *(retired / hidden)* | 转角传动轴（已合并隐藏） | 1×1 | `simple-entity-with-owner` |
| `er-shaft-junction` *(retired / hidden)* | 四通传动轴节（已合并隐藏） | 1×1 | `simple-entity-with-owner` |
| `er-power-splitter` *(retired / hidden)* | 动力分配器（已退役隐藏） | 1×1 | `simple-entity-with-owner` |

### Pneumatic

[Prototypes](../../mod/prototypes/pneumatic.lua) · [Runtime](../../mod/scripts/pneumatic.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-blower` | 机械鼓风机 | 2×2 | `assembling-machine` *(passive, 2 mod slots)* |
| `er-electric-fan` | 电动鼓风机 | 2×2 | `assembling-machine` *(250 kW, 2 mod slots)* |
| `er-cooling-fin` | 散热鳍片 | 1×1 | `heat-pipe` |
| `er-air-duct` *(retired / hidden)* | 旧版导风管（已退役隐藏） | 1×1 | `simple-entity-with-owner` |

### Metallurgy

[Prototypes](../../mod/prototypes/metallurgy.lua) · [Runtime](../../mod/scripts/metallurgy.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-blast-furnace` | 连续冶金高炉 | 4×4 | `assembling-machine` |
| `er-molten-pool` | 保温熔池 | 3×3 | `storage-tank` |
| `er-casting-machine` | 连续铸造机 | 3×3 | `assembling-machine` |
| `er-rolling-mill` | 机械热轧机 | 3×3 | `assembling-machine` |
| `er-scrap-recycler` | 轴驱废件破碎回收机 | 3×3 | `assembling-machine` |

### Power

[Prototypes](../../mod/prototypes/power.lua) · [Runtime](../../mod/scripts/power.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-generator` | 轴驱发电机 | 3×3 | `electric-energy-interface` |
| `er-electric-motor` | 工业电动机 | 3×3 | `electric-energy-interface` |
| `er-electric-heater` | 电热转换炉 | 2×2 | `reactor` |

### Chemistry

[Prototypes](../../mod/prototypes/chemistry.lua) · [Runtime](../../mod/scripts/chemistry.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-distillation-stage` | 精馏分离级 | 3×3 | `assembling-machine` |
| `er-reflux-condenser` | 塔顶回流冷凝器 | 3×3 | `assembling-machine` |
| `er-flare-stack` | 工业火炬放空塔 | 2×2 | `assembling-machine` |
| `er-bioreactor` | 工业生物反应器 | 3×3 | `assembling-machine` *(120 kW, −6 pollution/min, 25–75 °C warm boost 2×/+25%, > 80 °C safe trip)* |

### Cryogenics

[Prototypes](../../mod/prototypes/cryogenics.lua) · [Runtime](../../mod/scripts/cryogenics.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-heat-exchanger` | 逆流换热器 | 3×3 | `assembling-machine` |
| `er-heat-pump` | 工业热泵 | 3×3 | `assembling-machine` |
| `er-cooling-tower` | 鼓风冷却塔 | 3×3 | `assembling-machine` |
| `er-effluent-evaporator` | 余热废液蒸发池 | 3×3 | `assembling-machine` |
| `er-fusion-reactor` | 磁约束低温聚变反应堆 | 5×5 | `assembling-machine` *(10 MW + brine + water + ≤ −20 °C cryo → 500 °C steam + 320 °C return, safe quench)* |

### Optics

[Prototypes](../../mod/prototypes/optics.lua) · [Runtime](../../mod/scripts/optics.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-laser-emitter` | 高功率激光源 | 3×3 | `electric-energy-interface` |
| `er-solar-heliostat` | 聚光定日镜 | 2×2 | `simple-entity-with-owner` |
| `er-optical-mirror` | 光学反射镜 | 1×1 | `simple-entity-with-owner` |
| `er-beam-splitter` | 分光/折射棱镜 | 1×1 | `simple-entity-with-owner` |
| `er-beam-combiner` | 合束棱镜 | 1×1 | `simple-entity-with-owner` |
| `er-focusing-lens` | 聚焦聚光镜 | 2×2 | `assembling-machine` *(passive, 2 mod slots)* |
| `er-optical-shutter` | 可控光闸 | 1×1 | `lamp` |
| `er-underground-optics` | 地下光路耦合口 | 1×1 | `simple-entity-with-owner` |
| `er-optical-absorber` | 光热吸收器 | 2×2 | `heat-interface` |
| `er-optical-pv` | 光伏受能电池 | 2×2 | `electric-energy-interface` |
| `er-optical-processor` | 激光精密加工台 | 3×3 | `assembling-machine` |

### Electromagnetism

[Prototypes](../../mod/prototypes/electromagnetism.lua) · [Runtime](../../mod/scripts/electromagnetism.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-magnet-pole` | 工业电磁极 | 2×2 | `electric-energy-interface` |
| `er-superconducting-coil` | 低温超导磁体 | 2×2 | `assembling-machine` |
| `er-magnetic-sorter` | 强磁分选机 | 3×3 | `assembling-machine` |
| `er-induction-heater` | 电磁感应熔炉 | 3×3 | `furnace` |

### High energy

[Prototypes](../../mod/prototypes/highenergy.lua) · [Runtime](../../mod/scripts/highenergy.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-particle-injector` | 粒子注入器 | 3×3 | `electric-energy-interface` |
| `er-accelerator-cavity` | 射频加速腔 | 3×3 | `electric-energy-interface` |
| `er-bending-magnet` | 束流偏转磁体 | 3×3 | `electric-energy-interface` |
| `er-beam-extractor` | 束流提取器 | 3×3 | `simple-entity-with-owner` |
| `er-particle-target` | 高能材料靶站 | 3×3 | `assembling-machine` |

### Control and instrumentation

[Prototypes](../../mod/prototypes/control.lua) · [Runtime](../../mod/scripts/control_elements.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-sensor-bridge` | 工业传感器接口 | 1×1 | `constant-combinator` |
| `er-analog-gauge` | 工业指针仪表盘（16 档指针） | 1×1 | `simple-entity-with-owner` |
| `er-signal-filter` | 信号持续滤波器 | 1×1 | `decider-combinator` |
| `er-signal-delay` | 信号延时保持器 | 1×1 | `decider-combinator` |
| `er-signal-timer` | 周期定时器 | 1×1 | `constant-combinator` |
| `er-pulse-counter` | 脉冲发生与计数器 | 1×1 | `arithmetic-combinator` |
| `er-memory-latch` | 双稳态记忆锁存器 | 1×1 | `decider-combinator` |
| `er-hysteresis-switch` | 迟滞阈值控制器 | 1×1 | `decider-combinator` |
| `er-signal-selector` | 多路信号切换器 | 1×2 | `decider-combinator` |
| `er-step-sequencer` | 步进时序控制器 | 2×2 | `constant-combinator` |

### Aerospace and endgame

[Prototypes](../../mod/prototypes/endgame.lua) · [Runtime](../../mod/scripts/endgame.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-rocket-assembly-bay` | 火箭分段总装车间 | 5×5 | `assembling-machine` |
| `er-propellant-umbilical` | 推进剂加注脐带塔 | 3×3 | `assembling-machine` |
| `er-launch-control-station` | 发射测控与遥测中心 | 3×3 | `assembling-machine` |
| `er-launch-pad` | 模块化重型发射台 | 9×9 | `rocket-silo` |
| `er-joint-trial-hub` *(retired / hidden)* | 地面联合运行科研中心（已退役隐藏） | 5×5 | `assembling-machine` |

### Defense

[Prototypes](../../mod/prototypes/defense.lua) · [Runtime](../../mod/scripts/defense.lua) · [Range](../../mod/scripts/defense_lab.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-steam-turret` | 蒸汽喷射塔 | 2×3 facing north | `fluid-turret` |
| `er-prism-tower` | 棱镜光束防御塔 | 2×2 (`8-way`) | `electric-energy-interface` |
| `er-cryo-turret` | 低温急冻支援塔 | 2×2 (`<= -40 °C` coolant) | `fluid-turret` |
| `er-fire-control-center` | 火控指挥中心 | 3×3 (`600 kW` + R/G wire) | `lamp` |
| `er-heavy-artillery` | 模块化重型火炮座 | 4×4 (`500 kW` + fire-control) | `artillery-turret` |

`er-mechanical-turret` (`2×2` `ammo-turret` with W/E pass-through drive-shaft power and `er-flywheel` outage backup) is counted once under Mechanical above. `er-steam-turret` fires `er-steam-jet` (`4–19` tiles, extended `+35%` to `25.6` tiles via `er-steam-jet-boosted` when open rear airflow `A >= 0.4` blows from an aligned `er-blower` or `er-electric-fan`). `er-cryo-turret` fires `er-cryo-jet` applying `er-brittle-frost` (`-50%` movement speed, `-8` flat physical armor, `-40%` physical resistance for `4 s`). Four lightweight native `UnitPrototype` biter archetypes (`er-amphibious-biter`, `er-cliff-skirmisher`, `er-flying-spitter` at evolution `>= 0.65`, `er-siege-behemoth` at evolution `>= 0.85`) use pure C++ collision masks and resistances (`er-deep-ocean-layer`, `er-canal-water-layer`, `er-fortification-layer`) with zero per-unit Lua pathfinding AI and zero recipe/research dependency on enemies.

### Macro-transport

[Prototypes](../../mod/prototypes/transport.lua) · [Runtime](../../mod/scripts/transport.lua) · [Schedule GUI](../../mod/scripts/ui/aircraft_schedule.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-port` | 货运港口泊位 | 2×2 | `train-stop` |
| `er-cargo-ship` | 远洋货运拖轮 | 2×6 | `locomotive` |
| `er-cargo-barge` | 重载货运驳船 | 2×6 | `cargo-wagon` |
| `er-tanker-barge` | 重载液货驳船 | 2×6 | `fluid-wagon` |
| `er-airport` | 货运机场停机坪 | 6×6 | `constant-combinator` |
| `er-cargo-aircraft` | 重型货运飞机 | 5×5 (`5.2×5.2` hull) | `car` |

`er-shipping-lane` (`rail-planner`) places four buoy-marked water-rail prototypes (`er-water-straight-rail`, `er-water-half-diagonal-rail`, `er-water-curved-rail-a`, `er-water-curved-rail-b`) isolated from land rails by `er-waterway-layer` and `er-land-rail-layer`. Those four rail segments are outside the building placement count.

### Terrain and natural resources

[Resource roster](../../mod/prototypes/resource_defs.lua) · [Resource prototypes](../../mod/prototypes/resources.lua) · [Nauvis worldgen](../../mod/prototypes/worldgen.lua) · [Terrain tools](../../mod/prototypes/terrain_tools.lua) · [Runtime](../../mod/scripts/terrain.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-rock-embankment` | 人工筑山岩体 | 2×2 | `simple-entity-with-owner` |

All **34 natural resources** on Nauvis are finite and depletable (`infinite = false`), partitioned into **26 Independent deposits** (the 6 vanilla resources plus 16 new solid minerals, `er-groundwater-well` on `basic-fluid` yielding `water`, `er-natural-gas`, `er-subterranean-brine` and `er-geothermal-vent` on `er-geothermal`) and **8 Composite multi-mineral deposits** (`er-polymetal-sulfide`, `er-ferro-manganese-nodule`, `er-cupro-nickel-matte-ore`, `er-titanomagnetite-ore`, `er-rare-earth-bastnasite`, `er-pegmatite-lithium-crystal`, `er-phosphorite-evaporite` and `er-oil-sand`). Each of the 28 `er-*` deposits registers a matching `resource` entity and `autoplace-control` outside the placeable-building count, coupled to 10 regional Nauvis biome noise expressions and `WORLDGEN_PROFILES`.

### Existing buildings with ER behavior

| Existing ID | Changes |
| --- | --- |
| `stone-furnace`, `steel-furnace` | [Local speed and fuel effects](../../mod/prototypes/vanilla_overhaul.lua) respond to [airflow](../../mod/scripts/thermal.lua). |
| `lab`, `biolab` when present | The [research inspector](../../mod/scripts/research.lua) shows card flow by force and surface. Only the base `lab` receives a void energy source. |
| `radar` | [Defense](../../mod/scripts/defense.lua) supplies contact detection, optional alerts and the clutch raid interlock. |

## Items and fluids

[Industrial placement items and intermediates](../../mod/prototypes/items.lua) · [Fluids](../../mod/prototypes/fluids.lua) · [Turret and ammo](../../mod/prototypes/defense.lua) · [Terrain tools](../../mod/prototypes/terrain_tools.lua)

| ID | 中文 | Type |
| --- | --- | --- |
| `er-quartz-sand` | 高纯石英砂 | `item` |
| `er-iron-rod` | 金属连杆 | `item` |
| `er-steel-ball` | 精密钢珠 | `item` |
| `er-bearing` | 工业轴承 | `item` |
| `er-electromagnetic-coil` | 电磁线圈 | `item` |
| `er-small-motor` | 小型驱动电机 | `item` |
| `er-precision-frame` | 精密结构框架 | `item` |
| `er-glass-sheet` | 工业玻璃板 | `item` |
| `er-optical-glass` | 光学玻璃坯 | `item` |
| `er-superconducting-wire` | 低温超导线材 | `item` |
| `er-high-energy-matrix` | 高能材料基质 | `item` |
| `er-mod-high-speed-bearing` | 高速陶瓷轴承总成 | `module` |
| `er-mod-carbide-tooling` | 硬化合金刀具组件 | `module` |
| `er-mod-thermal-insulation` | 耐火陶瓷隔热内衬 | `module` |
| `er-mod-catalyst-bed` | 结构化催化床层组件 | `module` |
| `er-mod-precision-metrology` | 精密在线测控组件 | `module` |
| `er-card-mechanical` .. `er-card-control` | 八大学科科研卡（M/A/T/F/H/E/O/C） | `tool` |
| `er-engineering-data` | 工程数据卡（隐藏兼容项） | `tool` |
| `er-induction-magazine` | 电磁脉冲弹匣 | `ammo` |
| `er-pulse-rocket` | 电弧脉冲火箭弹 | `ammo` |
| `er-canal-excavator-charge` | 运河开凿装药 | `capsule` |
| `er-shipping-lane` | 水上航道浮标 | `rail-planner` |
| `er-aviation-fuel` | 高能航空燃油 | `item` |
| `er-rocket-stage` | 模块化火箭箭体分段 | `item` |
| `er-orbital-payload` | 轨道科研载荷舱 | `item` |
| `er-orbital-telemetry` | 轨道遥测数据包 | `item` |
| `er-conditioned-propellant` | 调温火箭推进剂 | `fluid` |
| `er-molten-iron` | 熔融铁水 | `fluid` |
| `er-molten-copper` | 熔融铜水 | `fluid` |
| `er-molten-steel` | 熔融钢水 | `fluid` |
| `er-thermal-coolant` | 宽温区热媒载冷剂 | `fluid` |
| `er-reflux-vapor` | 塔顶回流蒸汽 | `fluid` |
| `er-coal-gas` | 工业煤气 | `fluid` |
| `er-natural-gas` | 天然气 | `fluid` |
| `er-subterranean-brine` | 地下矿物卤水 | `fluid` |
| `er-wastewater` | 工业废水 | `fluid` |
| `er-acid-effluent` | 酸性浸出废液 | `fluid` |
| `er-mech-drive` *(hidden virtual)* | 机械耦合介质（内部隐藏） | `fluid` |

In addition to the universal intermediates above, [items.lua](../../mod/prototypes/items.lua) registers **4 solid industrial byproducts** in `er-byproducts` (`er-slag`, `er-mineral-tailings`, `er-ash`, `er-bio-waste`) — every byproduct is paired with an unconditional disposal recipe unlocked at `tech_rank(disposal) <= tech_rank(producer)` plus optional closed-loop recycling — and **11 fixed-recipe optional specialty alloys & materials** in `er-specialty-materials` (`er-bronze-plate`, `er-brass-plate`, `er-invar-stainless-plate`, `er-aluminum-plate`, `er-titanium-alloy`, `er-tungsten-carbide`, `er-superalloy-plate`, `er-monocrystal-wafer`, `er-rare-earth-oxide`, `er-raw-crystal`, `er-catalyst-pellet`) that provide `2×`–`3×` yield routes into identical universal items while remaining 100% optional outside `[CORE]`.

In addition to the table above, [items.lua](../../mod/prototypes/items.lua) generates **24 solid resource items** from [`resource_defs.lua`](../../mod/prototypes/resource_defs.lua): 16 independent ores in subgroup `er-raw-resources` (`er-tin-ore`, `er-lead-ore`, `er-zinc-ore`, `er-bauxite-ore`, `er-nickel-ore`, `er-titanium-ore`, `er-tungsten-ore`, `er-chromium-ore`, `er-gold-ore`, `er-thorium-ore`, `er-quartz-sand`, `er-limestone`, `er-graphite-ore`, `er-sulfur-deposit`, `er-fluorite-ore`, `er-peat-lignite`) and 8 composite ores in subgroup `er-composite-resources` (`er-polymetal-sulfide`, `er-ferro-manganese-nodule`, `er-cupro-nickel-matte-ore`, `er-titanomagnetite-ore`, `er-rare-earth-bastnasite`, `er-pegmatite-lithium-crystal`, `er-phosphorite-evaporite`, `er-oil-sand`).

### Armor and grid equipment

[Definitions](../../mod/prototypes/armor.lua) · [Grid tests](../../mod/scenarios/er-tests/armor.lua) · [Loadouts](../ARMOR.en.md)

Suits have independent recipes. Personal armors (`armor` + `er-engineering-grid`) and mobile engineering vehicles (`car` `6×6`, `tank` `8×6`, `locomotive` `8×6`, `er-cargo-ship` `8×6`, `er-cargo-aircraft` `8×6` with `er-engineering-grid` + `er-vehicle-grid`) share the 12 `"er-engineering-grid"` modules, while leg boots stay armor-only (`"armor"`) and drivetrain overdrives stay vehicle-only (`"er-vehicle-grid"`). The figures below use normal quality.

| ID | 中文 | Prototype | Grid and effect |
| --- | --- | --- | --- |
| `er-starter-suit` | 应急施工背心 | `armor` | 6×4, +10 inventory slots (tick-0 enabled; Freeplay auto-loadout) |
| `er-work-suit` | 传动工装 | `armor` | 6×6, +10 inventory slots |
| `er-mobility-armor` | 机动工程装甲 | `armor` | 8×8, +20 slots |
| `er-engineering-exosuit` | 重载工程外骨骼 | `armor` | 10×12, +50 slots |
| `er-thermal-pack` | 背负式热机 | `generator-equipment` | 2×2, 120 kW, chemical fuel (`er-engineering-grid`) |
| `er-solar-concentrator` | 聚光发电阵列 | `solar-panel-equipment` | 2×2, 200 kW peak (`er-engineering-grid`) |
| `er-portable-fusion-core` | 便携式聚变核心 | `generator-equipment` | 4×4, 1.2 MW continuous (`er-engineering-grid`) |
| `er-flywheel-cell` | 微型储能飞轮 | `battery-equipment` | 1×1, 3 MJ, 600 kW in and out (`er-engineering-grid`) |
| `er-supercapacitor-bank` | 超级电容模组 | `battery-equipment` | 2×2, 40 MJ, 4 MW burst (`er-engineering-grid`) |
| `er-starter-roboport` | 便携应急机器人指令器 | `roboport-equipment` | 2×2, radius 18, 10 robots and 2 × 250 kW chargers (`er-engineering-grid`, tick-0 enabled) |
| `er-field-roboport` | 野外施工机库 | `roboport-equipment` | 2×2, radius 24, 6 robots and 2 chargers (`er-engineering-grid`) |
| `er-robo-fast-charger` | 工程无人机快充列 | `roboport-equipment` | 2×1, +4 × 800 kW high-current charging pads (`er-engineering-grid`) |
| `er-servo-boots` | 伺服助力靴 | `movement-bonus-equipment` | 1×2, +7% personal movement, 50 kW (`armor` only) |
| `er-vehicle-overdrive` | 载具传动超速器 | `movement-bonus-equipment` | 2×2, +25% vehicle speed/accel, 180 kW (`er-vehicle-grid` only) |
| `er-flux-shield` | 脉冲磁盾 | `energy-shield-equipment` | 2×2, 80 shield points, 25 kJ per point (`er-engineering-grid`) |
| `er-point-defense-turret` | 点防御激光拦截塔 | `active-defense-equipment` | 2×2, automatic 4 shots/s 18-tile optical interceptor (`er-engineering-grid`) |
| `er-portable-radar-scanner` | 便携勘探雷达 | `active-defense-equipment` | 2×2, 120 kW chunk reveal and mineral survey (`er-engineering-grid`) |
| `er-auto-repair-monitor` | 自动抢修与工况监控仪 | `active-defense-equipment` | 2×2, conserved repair-pack maintenance and fault alerts (`er-engineering-grid`) |

## Science cards

[Cards](../../mod/prototypes/cards.lua) styles the **8 flat, tierless discipline science cards** (`ToolPrototype`, `durability = 1`, `stack_size = 200`, `subgroup = "er-science-cards"`). Each card has `>= 2` multi-route recipes crafted inside shared industrial process machines (`er-mechanical-assembler`, `er-precision-lathe`, `er-crusher-screener`, `er-central-smelter`, `er-blast-furnace`, `er-rolling-mill`, `er-induction-heater`, `er-heat-exchanger`, `chemical-plant`, `er-magnetic-sorter`, `er-optical-processor`), with **zero** single-purpose card-only factories. `er-card-mechanical` is unlocked and hand-craftable at tick 0; the remaining 7 discipline cards unlock via native `research_trigger` engineering-practice milestones (`er-practice-*`). Legacy `er-engineering-data` and vanilla sequential science packs remain safely registered (`hidden = true`) so old saves, `? quality`, and `? space-age` load without prototype deletion errors.

| Code · Discipline | Prototype ID | Practice Unlock | Shared Production Routes |
| --- | --- | --- | --- |
| `M` · Mechanical | `er-card-mechanical` | Tick 0 (`enabled = true`, hand + workshop) | `er-card-mechanical`, `er-card-mechanical-precision` |
| `T` · Thermal | `er-card-thermal` | `er-practice-thermal` (craft `10 × iron-plate`) | `er-card-thermal`, `er-card-thermal-sinter`, `er-card-thermal-high` |
| `A` · Material | `er-card-material` | `er-practice-material` (craft `5 × steel-plate`) | `er-card-material`, `er-card-material-rolling`, `er-card-material-induction` |
| `F` · Fluid | `er-card-fluid` | `er-practice-fluid` (produce `500 × steam`) | `er-card-fluid`, `er-card-fluid-coolant` |
| `H` · Chemical | `er-card-chemical` | `er-practice-chemical` (craft `5 × sulfur`) | `er-card-chemical` (oil), `er-card-chemical-coal-gas` (coal gas), `er-card-chemical-catalytic` |
| `E` · Electrical | `er-card-electrical` | `er-practice-electrical` (build `er-generator`) | `er-card-electrical`, `er-card-electrical-supercond` |
| `O` · Optical | `er-card-optical` | `er-practice-optical` (craft `5 × er-optical-glass`) | `er-card-optical`, `er-card-optical-focused` |
| `C` · Control | `er-card-control` | `er-practice-control` (craft `10 × electronic-circuit`) | `er-card-control`, `er-card-control-integrated` |

The Unified Research Center (`er-research-center`, `3×3` `lab`) accepts all 8 `er-card-*` discipline cards (plus the 6 Space Age planetary packs when `? space-age` is enabled) and requires external mechanical shaft power (`60 RPM = 1.0x`, `3` module slots, `uses_beacon_effects = false`). Superseded MK1/2/3 clone buildings (`assembling-machine-1/2/3`, `stone/steel/electric-furnace`, `burner-mining-drill`, `burner-inserter`, `boiler`, `steam-engine`, `steam-turbine`, `lab`, `beacon`, `nuclear-reactor`, `heat-pipe`) keep their prototypes intact with recipes safely hidden (`enabled = false`, `hidden = true`).

## Recipes

[Recipe definitions](../../mod/prototypes/recipes.lua) include wood and stone fallbacks for inland startup. Continuous logistics opens belts and through-shaft inserters. Hydraulic engineering opens waterwheels. Forced airflow opens blowers. The two `er-crush-*-ore` recovery recipes accept four mineral tailings and four ordinary ore, returning five ore. The fifth unit requires an external tailings stream. Plain ore can go directly to the furnace.

### Three ways to make engineering data

Each icon carries a machine badge. Times are base recipe seconds, before machine speed and productivity.

| Recipe | Machine | Inputs | Cards / seconds |
| --- | --- | --- | --- |
| `er-shaft-endurance-test` | `er-mechanical-assembler` | 1 precision frame, 6 gears, 3 advanced circuits | 1 / 18 |
| `er-optical-engineering-data` | `er-optical-processor` | 1 precision frame, 3 advanced circuits, 6 copper cables | 1 / 10 |
| `er-beam-engineering-data` | `er-particle-target` | 1 high-energy matrix, 1 processing unit, 2 advanced circuits | 4 / 8 |

The shaft recipe starts the data supply before particle research. The word `endurance` in its ID refers to card production. Joint trials have three tiers and no endurance mode.

### Process recipe lookup

Construction, suits, grid items and ammo use their item IDs. The following groups cover the remaining processes alongside the three card recipes above.

| Process | IDs |
| --- | --- |
| Standard frame and coolant | `er-precision-frame`, `er-make-thermal-coolant`. A chemical plant accepts the coolant recipe, so the ground route can skip cryogenics. |
| Melting | `er-melt-iron-ore`, `er-melt-copper-ore`, `er-melt-steel` |
| Casting | `er-cast-iron-plate`, `er-cast-iron-gear`, `er-cast-pipe`, `er-cast-iron-stick`, `er-cast-copper-plate`, `er-cast-copper-cable`, `er-cast-steel-plate` |
| Rolling | `er-roll-steel-plate`, `er-roll-rail`, `er-roll-precision-frame`, `er-roll-piercing-rounds`. The last produces vanilla `piercing-rounds-magazine`. |
| Distillation | `er-distill-crude-balanced`, `er-distill-crude-light-bias`, `er-distill-crude-heavy-bias`, `er-distill-heavy-cut`, `er-distill-light-cut` |
| Reflux | `er-condense-reflux-vapor`, `er-condense-reflux-cryo` |
| Cooling, nuclear and scrubbing | `er-heat-pump-chill`, `er-heat-pump-steam`, `er-counterflow-cool`, `er-cooling-tower-reject`, `er-cooling-tower-condense-steam`, `er-cryo-coil-cooling`, `er-fusion-confinement-cycle`, `er-wet-scrubbing` |
| Bio-industry & catalytic fine chemistry | `er-bio-algae-biomass`, `er-bio-remediate-wastewater`, `er-bio-methane-fermentation`, `er-bio-lubricant-synthesis`, `er-catalytic-lubricant-high`, `er-catalytic-sulfur-high`, `er-catalytic-plastic-high` |
| Optics | `er-optical-precision-frame`, `er-optical-advanced-circuit`, `er-optical-processing-unit` *(+15% thermal-stability speed bonus when focused ≥ 2.0× and actively cooled via cryogenics or airflow)* |
| Electromagnetism | `er-mag-sort-iron`, `er-mag-sort-copper`, `er-mag-superconducting-wire`, `er-induct-steel` |
| Particle processing | `er-beam-enrich-steel`, `er-beam-enrich-uranium`, `er-beam-high-energy-matrix` |
| Terrain engineering | `er-rock-embankment`, `er-canal-excavator-charge`, `er-canal-excavator-charge-explosive` |
| Aerospace launch complex | `er-rocket-stage`, `er-rocket-stage-aluminum` (`2×`), `er-rocket-stage-titanium` (`3×`), `er-condition-propellant`, `er-condition-propellant-cryo` (`2×`), `er-orbital-payload`, `er-decode-orbital-telemetry`, `er-telemetry-hardware-recovery`, plus hidden fixed `er-launch-pad-integration` |
| Joint trial *(legacy hidden)* | Nine hidden `er-joint-trial-t{tier}-p{phase}` recipes and three combined `er-joint-trial-tier-{tier}` recipes kept solely for v0.1.0 save-copy migration safety. |

## Research

[tech_catalog.lua](../../mod/prototypes/tech_catalog.lua) and [technologies.lua](../../mod/prototypes/technologies.lua) define the **59-node cycle-free cross-disciplinary technology DAG** (`Rank 1..12`), while [vanilla_overhaul.lua](../../mod/prototypes/vanilla_overhaul.lua) and [data-updates.lua](../../mod/data-updates.lua) reconcile kept vanilla and DLC (`? quality`, `? elevated-rails`, `? space-age`) technologies after DLC `data-updates.lua` runs. Every technology consumes **strictly** the science cards matching its engineering disciplines (`M, T, A, F, H, E, O, C`).

### Core Rocket-Victory Subgraph (`[CORE]`, 22 Nodes)

Following direct prerequisites back from `er-launch-complex` yields **exact 22 `[CORE]` technologies** (including 5 native `research_trigger` practice unlocks: `er-practice-thermal`, `er-practice-material`, `er-practice-fluid`, `er-practice-chemical`, `er-practice-electrical`). The `[CORE]` subgraph consumes **zero** `er-card-optical` (`O`) or `er-card-control` (`C`), requires **zero** circuit/ONI control technologies, **zero** deep specialty alloys, and **zero** optional advanced megastructure tracks (`er-continuous-metallurgy`, `er-cryogenic-engineering`, `er-superconductivity`, `er-vacuum-metallurgy`, `er-semiconductor-lithography`, `er-fine-polymer-chemistry`, `er-industrial-biotech`, `er-particle-acceleration`, `er-nuclear-fusion`). Both crude-oil and oil-free coal-gasification (`er-distill-coal-tar` -> `er-coal-gas`) routes satisfy full rocket self-sufficiency in [progression.lua](../../mod/scenarios/er-tests/progression.lua) and [tech_production_test.lua](../../mod/scenarios/er-tests/tech_production_test.lua).

### Arsenal and field equipment

| Technology | Cost or trigger | Direct prerequisites | Unlock or effect |
| --- | --- | --- | --- |
| `er-ammunition-rolling` | 80 × 20 s · MAT | `er-continuous-metallurgy`, `er-early-defense` | `er-roll-piercing-rounds` |
| `er-induction-ammunition` | 220 × 25 s · MAE | `er-superconductivity`, `er-early-defense` | `er-induction-magazine` |
| `er-pulse-rocketry` | 320 × 30 s · MAHE | `er-particle-acceleration`, `rocketry`, `er-early-defense` | `er-pulse-rocket` |
| `er-work-suit` | 60 × 15 s · MT | `er-electrification`, `er-practice-material`, `er-flywheel-storage` | Suit (`6×6`), thermal pack, flywheel cell and servo boots |
| `er-mobility-armor` | 160 × 25 s · MAE | `er-work-suit`, `er-field-robotics-grid`, `er-industrial-electronics` | Mobility armor (`8×8`) |
| `er-field-roboport` | 150 × 20 s · MAE | `er-mobility-armor` | Field roboport, drone fast charger and auto-repair monitor |
| `er-vehicle-engineering` | 160 × 25 s · MAE | `er-mobility-armor`, `er-railway-transport` | Vehicle drivetrain overdrive and portable radar scanner |
| `er-flux-shield` | 240 × 30 s · MAFE | `er-mobility-armor`, `er-superconductivity` | Flux shield and 40 MJ supercapacitor bank |
| `er-solar-concentrator` | 200 × 25 s · MEO | `er-mobility-armor`, `er-industrial-optics` | Solar concentrator |
| `er-point-defense-turret` | 220 × 30 s · MEO | `er-solar-concentrator` | Point-defense optical interceptor |
| `er-engineering-exosuit` | 450 × 40 s · MAHE | `er-mobility-armor`, `er-exosuit-engineering`, `er-particle-acceleration`, `er-aerospace-structures` | Engineering exosuit (`10×12`) |
| `er-portable-fusion-core` | 400 × 40 s · MAHE | `er-engineering-exosuit` | 1.2 MW portable fusion core |
| `er-field-commissioning` | Craft 1 `er-engineering-exosuit` | `er-engineering-exosuit` | Force gains +2 build and reach distance |
| `er-field-engineering-1` | `500 × 2^(L−1)` units, 45 s · MAFEO | `er-field-commissioning`, `er-field-roboport`, `er-vehicle-engineering`, `er-flux-shield`, `er-point-defense-turret`, `er-portable-fusion-core`, `er-launch-complex` | Levels 1–3, each +1 build and reach distance and +20% handcrafting speed |

### Infinite Multi-Discipline SPM Sinks (Rank 12)

Five post-launch infinite technologies provide sustained multi-discipline science consumption:
- `er-infinite-mechanical-drive` (`500 * 1.5^(L-1) · MAF`)
- `er-infinite-thermal-metallurgy` (`500 * 1.5^(L-1) · MAT`)
- `er-infinite-chemical-synthesis` (`500 * 1.5^(L-1) · TFH`)
- `er-infinite-optical-energy` (`500 * 1.5^(L-1) · ETO`)
- `er-infinite-research-coordination` (`600 * 1.6^(L-1) · MATFHEOC`, all 8 discipline cards)
