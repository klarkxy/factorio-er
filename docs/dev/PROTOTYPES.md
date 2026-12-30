# Prototype index

[Developer docs](README.md) · [Architecture](ARCHITECTURE.md) · [Entity IDs](#entities) · [Items and fluids](#items-and-fluids) · [Science cards](#science-cards) · [Recipes](#recipes) · [Research](#research)

The [prototype audit](../../mod/scenarios/er-tests/audit.lua) defines the inventory below. Count each ID once **within its prototype class**. A building, its item and its construction recipe usually share an ID.

| Class | Count | Scope |
| --- | ---: | --- |
| Placeable ER entities | 54 | 53 industrial & research buildings (`ENTITY_SPECS` + `TECH_PROD_SPECS`), plus `er-steam-turret` |
| ER inventory items | 85 | 54 placement items, 8 flat discipline science cards (+1 hidden legacy `er-engineering-data`), 11 universal intermediates, 2 ammunition items, 3 suits and 6 equipment items |
| Fluids | 6 | Three melts, coolant, reflux vapor and coal gas (`er-coal-gas`) |
| Authored recipes | 170+ | Active multi-route industrial & card recipes (+ hidden deprecated migration stubs), excluding generated `-recycling` and `-barrel` suffixes |
| Active ER technologies | 70 | 59 canonical cross-disciplinary DAG nodes in [tech_catalog.lua](../../mod/prototypes/tech_catalog.lua) & [technologies.lua](../../mod/prototypes/technologies.lua), 3 ordnance nodes in [defense.lua](../../mod/prototypes/defense.lua), 8 field gear nodes in [armor.lua](../../mod/prototypes/armor.lua) (+16 hidden zero-edge v0.1.0 migration stubs) |

## Entities

The first 50 footprints come from [`ENTITY_SPECS`](../../mod/prototypes/sounds_and_sprites.lua). Check the linked prototype for collision boxes and native fluid and heat ports. The separate [shaft port table](ARCHITECTURE.md#shaft-ports) describes mechanical connections. [Working indicators](ARCHITECTURE.md#working-indicators) attach to existing entities.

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
| `er-crusher-screener` | 破碎筛分机 | 3×3 | `assembling-machine` |
| `er-precision-lathe` | 精密车铣床 | 3×3 | `assembling-machine` |
| `er-research-center` | 综合研究中心 | 3×3 | `lab` |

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

### Existing buildings with ER behavior

| Existing ID | Changes |
| --- | --- |
| `stone-furnace`, `steel-furnace` | [Local speed and fuel effects](../../mod/prototypes/vanilla_overhaul.lua) respond to [airflow](../../mod/scripts/thermal.lua). |
| `lab`, `biolab` when present | The [research inspector](../../mod/scripts/research.lua) shows card flow by force and surface. Only the base `lab` receives a void energy source. |
| `radar` | [Defense](../../mod/scripts/defense.lua) supplies contact detection, optional alerts and the clutch raid interlock. |

## Items and fluids

[Industrial placement items and intermediates](../../mod/prototypes/items.lua) · [Fluids](../../mod/prototypes/fluids.lua) · [Turret and ammo](../../mod/prototypes/defense.lua)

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
| `er-card-mechanical` .. `er-card-control` | 八大学科科研卡（M/A/T/F/H/E/O/C） | `tool` |
| `er-engineering-data` | 工程数据卡（隐藏兼容项） | `tool` |
| `er-induction-magazine` | 电磁脉冲弹匣 | `ammo` |
| `er-pulse-rocket` | 电弧脉冲火箭弹 | `ammo` |
| `er-molten-iron` | 熔融铁水 | `fluid` |
| `er-molten-copper` | 熔融铜水 | `fluid` |
| `er-molten-steel` | 熔融钢水 | `fluid` |
| `er-thermal-coolant` | 宽温区热媒载冷剂 | `fluid` |
| `er-reflux-vapor` | 塔顶回流蒸汽 | `fluid` |
| `er-coal-gas` | 工业煤气 | `fluid` |

### Armor and grid equipment

[Definitions](../../mod/prototypes/armor.lua) · [Grid tests](../../mod/scenarios/er-tests/armor.lua) · [Loadouts](../ARMOR.en.md)

Suits have independent recipes. The six equipment items each point to an equipment prototype with the same ID and return that item on removal. Factorio owns the grid, fuel, charge and robots. The figures below use normal quality.

| ID | 中文 | Prototype | Grid and effect |
| --- | --- | --- | --- |
| `er-work-suit` | 传动工装 | `armor` | 5×5, +5 inventory slots |
| `er-mobility-armor` | 机动工程装甲 | `armor` | 6×8, +20 slots |
| `er-engineering-exosuit` | 重载工程外骨骼 | `armor` | 10×10, +50 slots |
| `er-thermal-pack` | 背负式热机 | `generator-equipment` | 2×2, 120 kW, chemical fuel |
| `er-flywheel-cell` | 微型储能飞轮 | `battery-equipment` | 1×1, 3 MJ, 600 kW in and out |
| `er-servo-boots` | 伺服助力靴 | `movement-bonus-equipment` | 1×2, +7% movement, 50 kW |
| `er-field-roboport` | 野外施工机库 | `roboport-equipment` | 2×2, radius 24, six robots and two chargers |
| `er-flux-shield` | 脉冲磁盾 | `energy-shield-equipment` | 2×2, 80 shield points, 25 kJ per point |
| `er-solar-concentrator` | 聚光发电阵列 | `solar-panel-equipment` | 2×2, 200 kW peak |

## Science cards

[Cards](../../mod/prototypes/cards.lua) styles the **8 flat, tierless discipline science cards** (`ToolPrototype`, `durability = 1`, `stack_size = 200`, `subgroup = "er-science-cards"`). Each card has `>= 2` multi-route recipes crafted inside shared industrial process machines (`er-mechanical-assembler`, `er-precision-lathe`, `er-crusher-screener`, `er-central-smelter`, `er-blast-furnace`, `er-rolling-mill`, `er-heat-exchanger`, `chemical-plant`, `er-magnetic-sorter`, `er-optical-processor`), with **zero** single-purpose card-only factories. `er-card-mechanical` is unlocked and hand-craftable at tick 0; the remaining 7 discipline cards unlock via native `research_trigger` engineering-practice milestones (`er-practice-*`). Legacy `er-engineering-data` and vanilla sequential science packs remain safely registered (`hidden = true`) so old saves, `? quality`, and `? space-age` load without prototype deletion errors.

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

[recipes.lua](../../mod/prototypes/recipes.lua) supplies 103 recipes, including the 50 industrial buildings. [Defense](../../mod/prototypes/defense.lua) adds five and [armor](../../mod/prototypes/armor.lua) adds nine. The four initially enabled ER recipes are `er-waterwheel`, `er-mechanical-assembler`, `er-shaft` and `er-blower`.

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
| Joint trial | Nine `er-joint-trial-t{tier}-p{phase}` recipes and three combined `er-joint-trial-tier-{tier}` recipes. Both indices run from 1 to 3. Only the matching phase recipe is valid during [active settlement](ARCHITECTURE.md#joint-trials). |

## Research

[tech_catalog.lua](../../mod/prototypes/tech_catalog.lua) and [technologies.lua](../../mod/prototypes/technologies.lua) define the **59-node cycle-free cross-disciplinary technology DAG** (`Rank 1..12`), while [vanilla_overhaul.lua](../../mod/prototypes/vanilla_overhaul.lua) and [data-updates.lua](../../mod/data-updates.lua) reconcile kept vanilla and DLC (`? quality`, `? elevated-rails`, `? space-age`) technologies after DLC `data-updates.lua` runs. Every technology consumes **strictly** the science cards matching its engineering disciplines (`M, T, A, F, H, E, O, C`).

### Core Rocket-Victory Subgraph (`[CORE]`, 22 Nodes)

Following direct prerequisites back from `er-launch-complex` yields **exact 22 `[CORE]` technologies** (including 5 native `research_trigger` practice unlocks: `er-practice-thermal`, `er-practice-material`, `er-practice-fluid`, `er-practice-chemical`, `er-practice-electrical`). The `[CORE]` subgraph consumes **zero** `er-card-optical` (`O`) or `er-card-control` (`C`), requires **zero** circuit/ONI control technologies, **zero** deep specialty alloys, and **zero** optional advanced megastructure tracks (`er-continuous-metallurgy`, `er-cryogenic-engineering`, `er-superconductivity`, `er-vacuum-metallurgy`, `er-semiconductor-lithography`, `er-fine-polymer-chemistry`, `er-industrial-biotech`, `er-particle-acceleration`, `er-nuclear-fusion`). Both crude-oil and oil-free coal-gasification (`er-distill-coal-tar` -> `er-coal-gas`) routes satisfy full rocket self-sufficiency in [progression.lua](../../mod/scenarios/er-tests/progression.lua) and [tech_production_test.lua](../../mod/scenarios/er-tests/tech_production_test.lua).

### Infinite Multi-Discipline SPM Sinks (Rank 12)

Five post-launch infinite technologies provide sustained multi-discipline science consumption:
- `er-infinite-mechanical-drive` (`500 * 1.5^(L-1) · MAF`)
- `er-infinite-thermal-metallurgy` (`500 * 1.5^(L-1) · MAT`)
- `er-infinite-chemical-synthesis` (`500 * 1.5^(L-1) · TFH`)
- `er-infinite-optical-energy` (`500 * 1.5^(L-1) · ETO`)
- `er-infinite-research-coordination` (`600 * 1.6^(L-1) · MATFHEOC`, all 8 discipline cards)
