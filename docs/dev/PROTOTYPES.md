# Prototype index

[Developer docs](README.md) / [Architecture](ARCHITECTURE.md) / Prototypes

[Entity registry](#entities) · [Items and fluids](#items-and-fluids) · [Research](#research)

## Entities

Look up an in-game name or Lua ID below. Each section links to both the prototype and the simulation. Dimensions come from the [sprite registry](../../mod/prototypes/sounds_and_sprites.lua) in tiles. Use the prototype for collision boxes and native ports. For shaft sockets see the [mechanical port rules](ARCHITECTURE.md#shaft-ports).

### Thermal

[Prototypes](../../mod/prototypes/thermal.lua) · [Runtime](../../mod/scripts/thermal.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-combustion-chamber` | 集中燃烧室 | 3×3 | `reactor` |
| `er-heat-pipe` | 工业导热管 | 1×1 | `heat-pipe` |
| `er-central-smelter` | 集中供热冶炼炉 | 3×3 | `furnace` |
| `er-heat-boiler` | 热管蒸汽锅炉 | 3×2 | `boiler` |
| `er-thermal-accumulator` | 蓄热体 | 3×3 | `heat-pipe` |
| `er-waste-heat-recoverer` | 余热回收器 | 2×2 | `heat-interface` |

### Mechanical

[Prototypes](../../mod/prototypes/mechanical.lua) · [Runtime](../../mod/scripts/mechanical.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-waterwheel` | 岸边水轮机 | 3×3 | `simple-entity-with-owner` |
| `er-mechanical-assembler` | 机械通用制造机 | 3×3 | `assembling-machine` |
| `er-mechanical-drill` | 机械采矿机 | 3×3 | `mining-drill` |
| `er-steam-engine` | 机械蒸汽机 | 3×3 | `storage-tank` |
| `er-shaft` | 直通传动轴 | 1×1 | `simple-entity-with-owner` |
| `er-shaft-corner` | 转角传动轴 | 1×1 | `simple-entity-with-owner` |
| `er-shaft-junction` | 四通传动轴节 | 1×1 | `simple-entity-with-owner` |
| `er-clutch` | 可控离合器 | 1×1 | `lamp` |
| `er-power-splitter` | 动力分配器 | 1×1 | `simple-entity-with-owner` |
| `er-flywheel` | 储能飞轮 | 3×3 | `simple-entity-with-owner` |

### Pneumatic

[Prototypes](../../mod/prototypes/pneumatic.lua) · [Runtime](../../mod/scripts/pneumatic.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-blower` | 机械鼓风机 | 2×2 | `simple-entity-with-owner` |
| `er-electric-fan` | 电动鼓风机 | 2×2 | `electric-energy-interface` |
| `er-air-duct` | 导风管 | 1×1 | `simple-entity-with-owner` |
| `er-cooling-fin` | 散热鳍片 | 1×1 | `heat-pipe` |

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
| `er-optical-pv` | 光优受能电池 | 2×2 | `electric-energy-interface` |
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

### Endgame

[Prototypes](../../mod/prototypes/endgame.lua) · [Runtime](../../mod/scripts/endgame.lua)

| ID | 中文 | Tiles | Type |
| --- | --- | --- | --- |
| `er-joint-trial-hub` | 地面联合运行科研中心 | 5×5 | `assembling-machine` |

## Items and fluids

[Items](../../mod/prototypes/items.lua) include placeable buildings. These are the additional products and [fluids](../../mod/prototypes/fluids.lua) to look for in [recipes](../../mod/prototypes/recipes.lua).

| ID | 中文 | Type |
| --- | --- | --- |
| `er-precision-frame` | 精密结构框架 | `item` |
| `er-superconducting-wire` | 低温超导线材 | `item` |
| `er-high-energy-matrix` | 高能材料基质 | `item` |
| `er-engineering-data` | 工程实验数据 | `tool` |
| `er-molten-iron` | 熔融铁水 | `fluid` |
| `er-molten-copper` | 熔融铜水 | `fluid` |
| `er-molten-steel` | 熔融钢水 | `fluid` |
| `er-thermal-coolant` | 宽温区热媒载冷剂 | `fluid` |
| `er-reflux-vapor` | 塔顶回流蒸汽 | `fluid` |

## Research

These are the direct prerequisites declared in [technologies.lua](../../mod/prototypes/technologies.lua). Check [vanilla_overhaul.lua](../../mod/prototypes/vanilla_overhaul.lua) for changes to vanilla research. Each pack tier includes the previous tiers. The order is automation, logistic, chemical, production and utility.

| Technology | Units · pack tier | Direct prerequisites |
| --- | --- | --- |
| `er-mechanical-transmission` | 25 · 1 | — |
| `er-pneumatics` | 30 · 1 | `er-mechanical-transmission` |
| `er-thermal-engineering` | 40 · 1 | `er-pneumatics` |
| `er-steam-power` | 50 · 1 | `er-thermal-engineering` |
| `er-electrification` | 75 · 2 | `er-steam-power`, `logistic-science-pack` |
| `er-continuous-metallurgy` | 120 · 2 | `er-thermal-engineering`, `er-electrification`, `steel-processing` |
| `er-reflux-chemistry` | 150 · 2 | `er-electrification`, `oil-processing` |
| `er-thermal-recovery` | 200 · 3 | `er-continuous-metallurgy`, `chemical-science-pack` |
| `er-cryogenics` | 250 · 3 | `er-thermal-recovery`, `er-reflux-chemistry` |
| `er-industrial-optics` | 350 · 4 | `er-cryogenics`, `production-science-pack`, `laser` |
| `er-electromagnetism` | 350 · 4 | `er-cryogenics`, `production-science-pack` |
| `er-particle-acceleration` | 500 · 5 | `er-industrial-optics`, `er-electromagnetism`, `utility-science-pack` |
| `er-ground-joint-trial` | 800 · 5 | `er-particle-acceleration` |

All four repeatable technologies require `er-ground-joint-trial`. They consume all five packs plus `er-engineering-data`. Each level costs `500 × 1.5^(L − 1)` units and adds 10 percentage points of productivity to the listed recipes.

| Technology | Recipes |
| --- | --- |
| `er-infinite-mechanical-efficiency` | `er-precision-frame`, `er-roll-precision-frame` |
| `er-infinite-thermal-recovery` | `er-melt-iron-ore`, `er-melt-copper-ore`, `er-melt-steel` |
| `er-infinite-optical-focus` | `er-optical-precision-frame`, `er-optical-advanced-circuit`, `er-optical-processing-unit` |
| `er-infinite-beam-luminosity` | `er-beam-high-energy-matrix`, `er-beam-engineering-data` |
