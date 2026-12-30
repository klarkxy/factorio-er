# Prototype index

[Developer docs](README.md) · [Architecture](ARCHITECTURE.md) · [Entity IDs](#entities) · [Items and fluids](#items-and-fluids) · [Science cards](#science-cards) · [Recipes](#recipes) · [Research](#research)

The [prototype audit](../../mod/scenarios/er-tests/audit.lua) defines the inventory below. Count each ID once **within its prototype class**. A building, its item and its construction recipe usually share an ID.

| Class | Count | Scope |
| --- | ---: | --- |
| Placeable ER entities | 80 | 62 active industrial buildings including 3 new 8-way optical nodes and the trial hub (retired `er-air-duct`, `er-shaft-corner`, `er-shaft-junction`, `er-power-splitter` hidden for migration safety), 10 ONI-style zero-code control and instrumentation entities, 6 macro-transport stations and vehicles, plus the steam turret and engineered rock embankment |
| ER inventory items | 131 | 80 active placement items, 1 water-rail planner (`er-shipping-lane`), 1 aviation fuel, 24 solid raw and composite resource items, 1 terrain excavation capsule, 3 intermediates, 1 research tool, 2 ammunition items, 4 suits and 14 equipment items |
| Fluids | 8 | Three melts, coolant, reflux vapor, natural gas, mineral brine, plus hidden virtual `er-mech-drive` |
| Authored recipes | 162 | Active ER IDs excluding hidden retired/internal recipes and generated `-recycling` / `-barrel` suffixes |
| ER technologies | 41 | 23 in [technologies.lua](../../mod/prototypes/technologies.lua) (including optional `er-oni-automation` and `er-sequence-control`), 5 in [defense.lua](../../mod/prototypes/defense.lua), 11 in [armor.lua](../../mod/prototypes/armor.lua), 2 in [transport.lua](../../mod/prototypes/transport.lua) |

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

### Mechanical

[Prototypes](../../mod/prototypes/mechanical.lua) · [Runtime](../../mod/scripts/mechanical.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-hand-crank` | 手摇曲柄台 | 2×2 | `simple-entity-with-owner` |
| `er-windmill` | 小型风车 | 3×3 | `simple-entity-with-owner` |
| `er-large-windmill` | 大型风力涡轮 | 5×5 | `simple-entity-with-owner` |
| `er-waterwheel` | 岸边水轮机 | 3×3 | `simple-entity-with-owner` |
| `er-combustion-engine` | 内燃原动机 | 3×3 | `assembling-machine` |
| `er-steam-engine` | 机械蒸汽机 | 3×3 | `storage-tank` |
| `er-high-pressure-turbine` | 高压蒸汽轮机 | 3×5 | `storage-tank` |
| `er-shaft` | 传动轴（16 掩码自动连接） | 1×1 | `simple-entity-with-owner` |
| `er-underground-shaft` | 地下传动轴 | 1×1 | `pipe-to-ground` |
| `er-gearbox` | 工业变速箱 | 1×1 | `simple-entity-with-owner` |
| `er-clutch` | 可控离合器 | 1×1 | `lamp` |
| `er-flywheel` | 储能飞轮 | 3×3 | `simple-entity-with-owner` |
| `er-mechanical-inserter` | 贯通轴驱机械臂 | 1×1 | `inserter` |
| `er-long-mechanical-inserter` | 贯通轴驱长臂机械臂 | 1×1 | `inserter` |
| `er-mechanical-drill` | 机械采矿机 | 3×3 | `mining-drill` |
| `er-mechanical-assembler` | 机械通用制造机 | 3×3 | `assembling-machine` |
| `er-shaft-corner` *(retired / hidden)* | 转角传动轴（已合并隐藏） | 1×1 | `simple-entity-with-owner` |
| `er-shaft-junction` *(retired / hidden)* | 四通传动轴节（已合并隐藏） | 1×1 | `simple-entity-with-owner` |
| `er-power-splitter` *(retired / hidden)* | 动力分配器（已退役隐藏） | 1×1 | `simple-entity-with-owner` |

### Pneumatic

[Prototypes](../../mod/prototypes/pneumatic.lua) · [Runtime](../../mod/scripts/pneumatic.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-blower` | 机械鼓风机 | 2×2 | `simple-entity-with-owner` |
| `er-electric-fan` | 电动鼓风机 | 2×2 | `electric-energy-interface` |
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

### Cryogenics

[Prototypes](../../mod/prototypes/cryogenics.lua) · [Runtime](../../mod/scripts/cryogenics.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-heat-exchanger` | 逆流换热器 | 3×3 | `assembling-machine` |
| `er-heat-pump` | 工业热泵 | 3×3 | `assembling-machine` |
| `er-cooling-tower` | 鼓风冷却塔 | 3×3 | `assembling-machine` |

### Optics

[Prototypes](../../mod/prototypes/optics.lua) · [Runtime](../../mod/scripts/optics.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-laser-emitter` | 高功率激光源 | 3×3 | `electric-energy-interface` |
| `er-optical-mirror` | 光学反射镜 | 1×1 | `simple-entity-with-owner` |
| `er-beam-splitter` | 分光镜 | 1×1 | `simple-entity-with-owner` |
| `er-beam-combiner` | 合束镜 | 1×1 | `simple-entity-with-owner` |
| `er-focusing-lens` | 聚焦透镜 | 1×1 | `simple-entity-with-owner` |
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

### Endgame

[Prototypes](../../mod/prototypes/endgame.lua) · [Runtime](../../mod/scripts/endgame.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-joint-trial-hub` | 地面联合运行科研中心 | 5×5 | `assembling-machine` |

### Defense

[Prototypes](../../mod/prototypes/defense.lua) · [Runtime](../../mod/scripts/defense.lua) · [Range](../../mod/scripts/defense_lab.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-steam-turret` | 蒸汽喷射塔 | 2×3 facing north, inherited from `flamethrower-turret` | `fluid-turret` |

The turret fires `er-steam-jet` using the `er-steam` ammo category. Its 4–19 tile attack consumes 1.8 steam per shot at a six-tick cooldown. The `er-condensation` sticker applies a 0.6 movement multiplier for 75 ticks. The pulse rocket uses `er-pulse-projectile` and `er-pulse-drag`. The `er-pulse-ring` script effect draws the impact. These helpers are outside the placement count.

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
| `er-precision-frame` | 精密结构框架 | `item` |
| `er-superconducting-wire` | 低温超导线材 | `item` |
| `er-high-energy-matrix` | 高能材料基质 | `item` |
| `er-engineering-data` | 工程数据卡 | `tool` |
| `er-induction-magazine` | 电磁脉冲弹匣 | `ammo` |
| `er-pulse-rocket` | 电弧脉冲火箭弹 | `ammo` |
| `er-canal-excavator-charge` | 运河开凿装药 | `capsule` |
| `er-shipping-lane` | 水上航道浮标 | `rail-planner` |
| `er-aviation-fuel` | 高能航空燃油 | `item` |
| `er-molten-iron` | 熔融铁水 | `fluid` |
| `er-molten-copper` | 熔融铜水 | `fluid` |
| `er-molten-steel` | 熔融钢水 | `fluid` |
| `er-thermal-coolant` | 宽温区热媒载冷剂 | `fluid` |
| `er-reflux-vapor` | 塔顶回流蒸汽 | `fluid` |
| `er-natural-gas` | 天然气 | `fluid` |
| `er-subterranean-brine` | 地下矿物卤水 | `fluid` |
| `er-mech-drive` *(hidden virtual)* | 机械耦合介质（内部隐藏） | `fluid` |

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

[Cards](../../mod/prototypes/cards.lua) changes the icons and localized names of existing packs and their matching recipe and technology prototypes when present. It preserves their IDs, recipe costs, durability, quality, spoilage and production statistics. Use the original IDs in scripts and blueprints. The engineering card is the `tool` named `er-engineering-data`, with durability 1 and the inventory hint `E`.

| Key used in the tables | Prototype ID |
| --- | --- |
| R · automation | `automation-science-pack` |
| G · logistic | `logistic-science-pack` |
| B · chemical | `chemical-science-pack` |
| E · engineering data | `er-engineering-data` |
| M · military | `military-science-pack` |
| P · production | `production-science-pack` |
| Y · utility | `utility-science-pack` |

The card art also covers `space-science-pack` and, where installed, `metallurgic-science-pack`, `agricultural-science-pack`, `electromagnetic-science-pack`, `cryogenic-science-pack` and `promethium-science-pack`. [Lab overrides](../../mod/prototypes/vanilla_overhaul.lua) append E once to each existing lab input list. The research center (`lab`) studies technologies. The joint trial hub (`er-joint-trial-hub`) consumes cards during the final phase of a trial.

## Recipes

[recipes.lua](../../mod/prototypes/recipes.lua) supplies 115 active recipes (plus hidden internal `er-internal-combustion-cycle` and retired `er-air-duct`), [Defense](../../mod/prototypes/defense.lua) adds five, [armor](../../mod/prototypes/armor.lua) adds eighteen, [terrain_tools.lua](../../mod/prototypes/terrain_tools.lua) adds three and [transport.lua](../../mod/prototypes/transport.lua) adds eight (`149` active non-hidden ER recipes total across all domains). Initially enabled starter ER building recipes include `er-hand-crank`, `er-windmill`, `er-waterwheel`, `er-mechanical-assembler`, `er-shaft`, `er-blower`, `er-firebox`, `er-heat-pipe` and `er-basic-smelter` (plus `er-starter-suit`, `er-starter-roboport` and early wood/stone fallbacks).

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
| Cooling and scrubbing | `er-heat-pump-chill`, `er-heat-pump-steam`, `er-counterflow-cool`, `er-cooling-tower-reject`, `er-cooling-tower-condense-steam`, `er-cryo-coil-cooling`, `er-wet-scrubbing` |
| Optics | `er-optical-precision-frame`, `er-optical-advanced-circuit`, `er-optical-processing-unit` |
| Electromagnetism | `er-mag-sort-iron`, `er-mag-sort-copper`, `er-mag-superconducting-wire`, `er-induct-steel` |
| Particle processing | `er-beam-enrich-steel`, `er-beam-enrich-uranium`, `er-beam-high-energy-matrix` |
| Terrain engineering | `er-rock-embankment`, `er-canal-excavator-charge`, `er-canal-excavator-charge-explosive` |
| Joint trial | Nine `er-joint-trial-t{tier}-p{phase}` recipes and three combined `er-joint-trial-tier-{tier}` recipes. Both indices run from 1 to 3. Only the matching phase recipe is valid during [active settlement](ARCHITECTURE.md#joint-trials). |

## Research

Use [technologies.lua](../../mod/prototypes/technologies.lua) for ER industry, [vanilla_overhaul.lua](../../mod/prototypes/vanilla_overhaul.lua) for changed base edges, and the separate [defense](../../mod/prototypes/defense.lua) and [armor](../../mod/prototypes/armor.lua) definitions for their branches. Read `50 × 20 s · RG` as 50 units, each taking 20 base seconds and one red plus one green card. Letters list **all** required cards. Counts assume the standard research multiplier.

### Ground route

Following direct prerequisites back from `er-ground-joint-trial` gives **22 nodes** including the destination, 8 ER technologies and 14 base technologies. Three nodes use triggers. The [progression check](../../mod/scenarios/er-tests/progression.lua) also follows recipes, ingredients and compatible machines. The table is one valid order for the stock route. Independent branches can run in parallel.

| Technology | Cost or trigger | Direct prerequisites |
| --- | --- | --- |
| `automation-science-pack` | Craft 5 `iron-gear-wheel` | — |
| `electronics` | Craft 5 `electronic-circuit` | — |
| `er-mechanical-transmission` | 10 × 10 s · R | `automation-science-pack` |
| `er-thermal-engineering` | 20 × 15 s · R | `er-mechanical-transmission` |
| `er-steam-power` | 20 × 15 s · R | `er-thermal-engineering` |
| `logistic-science-pack` | 35 × 5 s · R | `er-mechanical-transmission`, `electronics` |
| `steel-processing` | 50 × 5 s · R | `er-thermal-engineering` |
| `er-electrification` | 50 × 20 s · RG | `er-steam-power`, `logistic-science-pack`, `steel-processing` |
| `engine` | 100 × 15 s · RG | `er-electrification` |
| `fluid-handling` | 50 × 15 s · RG | `engine` |
| `concrete` | 250 × 30 s · RG | `fluid-handling` |
| `oil-gathering` | 100 × 30 s · RG | `fluid-handling` |
| `oil-processing` | Extract `crude-oil` | `oil-gathering` |
| `plastics` | 200 × 30 s · RG | `oil-processing` |
| `advanced-circuit` | 200 × 15 s · RG | `plastics` |
| `sulfur-processing` | 150 × 30 s · RG | `oil-processing` |
| `chemical-science-pack` | 75 × 10 s · RG | `advanced-circuit`, `sulfur-processing` |
| `er-precision-engineering` | 250 × 30 s · RGB | `chemical-science-pack` |
| `er-electromagnetism` | 600 × 30 s · RGB | `er-precision-engineering` |
| `processing-unit` | 300 × 30 s · RGB | `chemical-science-pack` |
| `er-particle-acceleration` | 1,800 × 30 s · RGBE | `er-electromagnetism`, `processing-unit` |
| `er-ground-joint-trial` | 6,000 × 40 s · RGBE | `er-particle-acceleration`, `concrete` |

The [base recipe and research snapshot](../../tools/balance/baseline.json) gives 10,260 R, 10,125 G, 8,950 B and 7,800 E before research productivity. Reserve another 60 E for a tier 1 trial. The ER steam technology costs **20 red cards**. The separate vanilla `steam-power` costs 45 RG units at 20 seconds after electrification.

### Optional industry

| Technology | Cost | Direct prerequisites |
| --- | --- | --- |
| `er-pneumatics` | 15 × 10 s · R | `er-mechanical-transmission` |
| `er-industrial-ventilation` | 40 × 15 s · RG | `er-electrification`, `er-pneumatics` |
| `er-continuous-metallurgy` | 120 × 30 s · RG | `er-electrification` |
| `er-reflux-chemistry` | 150 × 30 s · RG | `oil-processing` |
| `er-thermal-recovery` | 200 × 30 s · RGB | `er-continuous-metallurgy`, `er-precision-engineering` |
| `er-cryogenics` | 250 × 30 s · RGB | `er-precision-engineering`, `er-industrial-ventilation` |
| `er-industrial-optics` | 350 × 30 s · RGB | `er-precision-engineering`, `laser`, `solar-energy`, `er-pneumatics` |
| `er-superconductivity` | 450 × 30 s · RGB | `er-cryogenics`, `er-electromagnetism` |
| `er-cryo-reflux` | 100 × 20 s · RGB | `er-cryogenics`, `er-reflux-chemistry` |
| `er-beam-isotopes` | 600 × 30 s · RGBE | `er-particle-acceleration`, `uranium-processing`, `electric-mining-drill` |
| `er-maritime-shipping` | 90 × 20 s · RG | `railway`, `fluid-handling` |
| `er-aviation-logistics` | 180 × 25 s · RGB | `er-maritime-shipping`, `er-precision-engineering`, `electric-engine`, `concrete` |
| `er-oni-automation` | 50 × 15 s · RG | `er-electrification`, `circuit-network` |
| `er-sequence-control` | 90 × 20 s · RG | `er-oni-automation` |

`er-industrial-ventilation` unlocks the tower and wet scrubbing. Cryogenics adds heat rejection and condensation. Electromagnetism already unlocks wire production. The coil and its cooling recipe need superconductivity. A straight beamline can supply the trial without a ring.

### Arsenal and field equipment

| Technology | Cost or trigger | Direct prerequisites | Unlock or effect |
| --- | --- | --- | --- |
| `er-steam-defense` | 25 × 15 s · R | `er-steam-power`, `gun-turret` | `er-steam-turret` |
| `er-ammunition-rolling` | 80 × 20 s · RG | `er-continuous-metallurgy`, `military-2` | `er-roll-piercing-rounds` |
| `er-induction-ammunition` | 300 × 25 s · RGBM | `er-electromagnetism`, `military-3` | `er-induction-magazine` |
| `er-pulse-rocketry` | 600 × 30 s · RGBME | `er-particle-acceleration`, `rocketry` | `er-pulse-rocket` |
| `er-work-suit` | 60 × 15 s · RG | `er-electrification` | Suit (`6×6`), thermal pack, flywheel cell and servo boots |
| `er-mobility-armor` | 180 × 30 s · RGB | `er-work-suit`, `er-precision-engineering`, `battery` | Mobility armor (`8×8`) |
| `er-field-roboport` | 150 × 20 s · RGB | `er-mobility-armor`, `construction-robotics` | Field roboport, drone fast charger and auto-repair monitor |
| `er-vehicle-engineering` | 160 × 25 s · RGB | `er-mobility-armor`, `automobilism`, `radar` | Vehicle drivetrain overdrive and portable radar scanner |
| `er-flux-shield` | 300 × 30 s · RGBE | `er-mobility-armor`, `er-superconductivity` | Flux shield and 40 MJ supercapacitor bank |
| `er-solar-concentrator` | 250 × 30 s · RGBE | `er-mobility-armor`, `er-industrial-optics` | Solar concentrator |
| `er-point-defense-turret` | 220 × 30 s · RGBE | `er-solar-concentrator` | Point-defense optical interceptor |
| `er-engineering-exosuit` | 900 × 45 s · RGBYE | `er-mobility-armor`, `er-particle-acceleration`, `utility-science-pack` | Engineering exosuit (`10×12`) |
| `er-portable-fusion-core` | 600 × 45 s · RGBYE | `er-engineering-exosuit` | 1.2 MW portable fusion core |
| `er-field-commissioning` | Craft 1 `er-engineering-exosuit` | `er-engineering-exosuit` | Force gains +2 build and reach distance |
| `er-field-engineering-1` | `1000 × 3^(L−1)` units, 45 s · RGBPYE | `er-field-commissioning`, `er-field-roboport`, `er-flux-shield`, `er-solar-concentrator`, `er-ground-joint-trial`, `production-science-pack` | Levels 1–3, each +1 build and reach distance and +20% handcrafting speed |

### Infinite research

All four technologies require `er-ground-joint-trial`, `production-science-pack` and `utility-science-pack` plus the direct prerequisite in the table. Researching the hub technology satisfies the trial prerequisite. Each level costs `500 × 1.5^(L−1)` units of RGBPYE, 60 seconds per unit. Each listed recipe gains 10 percentage points of productivity per level.

| Technology | Additional prerequisite | Force effect per level | Recipes |
| --- | --- | --- | --- |
| `er-infinite-mechanical-efficiency` | `er-thermal-recovery` | +10% laboratory productivity | `er-precision-frame`, `er-roll-precision-frame` |
| `er-infinite-thermal-recovery` | `er-continuous-metallurgy` | +5% mining drill productivity | `er-melt-iron-ore`, `er-melt-copper-ore`, `er-melt-steel` |
| `er-infinite-optical-focus` | `er-industrial-optics` | +10% laser ammo damage | `er-optical-precision-frame`, `er-optical-advanced-circuit`, `er-optical-processing-unit` |
| `er-infinite-beam-luminosity` | — | +10% laboratory speed | `er-beam-high-energy-matrix`, `er-beam-engineering-data` |
