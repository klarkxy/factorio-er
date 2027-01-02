# 《异星工厂：巨构》终极「巨构核心」体系架构规格与 Wave 1 实施蓝图

> **关联追踪**：规划总 Issue [#59](https://github.com/klarkxy/factorio-er/issues/59) · 系统总纲 [#18](https://github.com/klarkxy/factorio-er/issues/18) · Space Age 衔接 [#40](https://github.com/klarkxy/factorio-er/issues/40)  
> **设计基线**：`origin/main`（`e25db8c`）· [系统设计总纲](MEGASTRUCTURES.md) · [运行时架构](ARCHITECTURE.md)  
> **适用范围**：共享运行框架 `mod/scripts/megastructure_cores.lua` 完整规格、Wave 1 旗舰 5 座核心（`#1`、`#2`、`#5`、`#8`、`#13`）精确原型与物理规格、Blender 5.2 统一美术管线与 Wave 1 六路零冲突并行施工分工。

---

## 1. 体系原则与不变量

所有 20 座后期「巨构核心」（含 Wave 1 旗舰 5 座）均须严格遵守以下 5 条工程硬约束：

1. **零单配方专机、零冗余中间件**：每座核心解决一个基础结构痛点（大矿区巨采、无限深地钻探、高场核聚变、T5 等温一锤锻压、跨图电磁直投），全部输入/输出复用现有矿产、熔融金属、成品零件与副产物。
2. **严格上下游解耦**：核心仅读取端口或空间的**实时物理量**（轴 RPM × 扭矩、热管 °C、开放气流强度 A、光功率 W & 聚焦度 F、载冷剂 °C、超导磁场 T、粒子束 MeV），绝不识别上游机器型号。
3. **零固定形状 / 零套装加成**：不扫描周围建筑排列图形，不发放隐形套装 Buff。
4. **连续物理协同 + `#35` 非破坏保护**：
   - 基础物理接入即可在 **15%–25% 兜底倍率**运转（`#5` 聚变堆保留现有 `1.0×` 基准兼容 `#36` 存档与 `nuclear_cryo_test`）；
   - 推升至满载极限需同时维持 **3–5 维重型物理子系统协同**；
   - 任意包络越界严格接入 `mod/scripts/util/protection.lua` 6 状态确定性保护（`NOMINAL → WARNING → DERATED → TRIPPED → RECOVERING → AUTO-RESUME`），**0 随机故障、0 HP 损耗、0 炸厂、绝不切断恢复途径**。
5. **100% 不阻塞 22 节点 `[CORE]` 主线**：全部新增科技均为 Rank 10–11 可选分支（`is_core = false`），确保 `progression.lua`（标准 & 无油煤气化双路线）与 `tech_progression_test.lua` 100% 零改动通过，全部副产物满足 `tech_rank(disposal) <= tech_rank(producer)`。

---

## 2. 共享运行框架：`mod/scripts/megastructure_cores.lua`

### 2.1 插件化分层结构（零文件冲突基石）

`megastructure_cores.lua` 作为单一主调度引擎，通过固定声明契约加载 `mod/scripts/megacores/*.lua` 各核心处理器，彻底隔离 5 座核心的业务逻辑：

```text
mod/scripts/megastructure_cores.lua       # 共享引擎：存储、生命周期、连续评分、#35 集成、UI、远程 API
mod/scripts/megacores/
  ├── bucket_wheel.lua                    # #1 er-bucket-wheel-excavator
  ├── deep_borehole.lua                   # #2 er-deep-crust-borehole
  ├── fusion_tokamak.lua                  # #5 er-fusion-reactor（升维重构）
  ├── forging_press.lua                   # #8 er-forging-press
  └── mass_driver.lua                     # #13 er-mass-driver-launcher & er-mass-driver-catcher
```

数据阶段原型同样按此镜像切分，由唯一入口 `mod/prototypes/megacores/init.lua`（被 `mod/data.lua` 引入）聚合：

```text
mod/prototypes/megacores/
  ├── init.lua                            # 统一入口（pcall/显式按序 require 各子核心原型）
  ├── bucket_wheel.lua
  ├── deep_borehole.lua
  ├── fusion_tokamak.lua
  ├── forging_press.lua
  └── mass_driver.lua
```

### 2.2 持久化数据结构（`storage.er.megacores`）

在 `mod/scripts/util/storage.lua` 的 `M.ensure()` 中初始化：

```lua
local mc = ensure_table(er, "megacores")
ensure_table(mc, "units")           -- [unit_number] = CoreRecord
ensure_table(mc, "by_name")         -- [entity_name][unit_number] = true
ensure_table(mc, "in_flight_pods")  -- [pod_id] = BallisticPodRecord (#13 专用)
if mc.next_pod_id == nil then mc.next_pod_id = 1 end
```

`CoreRecord` 精确字段定义：

```lua
{
  unit_number         = uint,
  entity              = LuaEntity,
  name                = string,     -- 原型 ID
  handler_id          = string,     -- 处理器键
  surface_index       = uint,
  force_index         = uint,
  -- 实时评分结果（每 30 tick 刷新）
  score               = number,     -- S ∈ [0.0, 1.0]
  floor_mult          = number,     -- 兜底倍率
  max_mult            = number,     -- 满载上限倍率
  raw_mult            = number,     -- 未降载倍率
  effective_mult      = number,     -- 乘以 protection derate_mult 后的生效倍率
  applied_speed       = number|nil, -- 上次写入 local_effect.speed（仅差值 >0.005 时重写 C++）
  applied_prod        = number|nil, -- 上次写入 local_effect.productivity
  has_local_effect    = boolean,
  -- 各物理维度明细（供悬停/诊断面板/远程测试直接读取）
  dims                = {
    -- array of { id, label_key, weight, norm, raw_value, value_text, status = "ok"|"warn"|"low" }
  },
  -- 处理器私有持久状态（如通道号、冲压周期相位、伴生 Capacitor 句柄、保留渲染对象 ID）
  custom              = {},
  visual_ids          = {},         -- LuaRenderObject 数组，实体销毁/重配置时统一清理
  last_tick           = uint
}
```

### 2.3 多物理连续评分函数（`base_floor + weighted_physics_curve`）

框架提供统一确定性求值函数 `M.evaluate_synergy(spec, dims_result)`：

$$
S = \operatorname{clamp}\!\left(\sum_{i=1}^{k} w_i \cdot d_i,\ 0.0,\ 1.0\right), \qquad \sum_{i=1}^{k} w_i = 1.0,\quad d_i \in [0.0, 1.0]
$$

$$
M_{\text{raw}} = M_{\text{floor}} + \left(M_{\text{max}} - M_{\text{floor}}\right) \cdot S^{\gamma}
$$

$$
M_{\text{eff}} = M_{\text{raw}} \cdot \text{derate\_mult}
$$

- **凸度指数 $\gamma \in [1.15, 1.50]$**：单靠 1 维满配难以逼近满载上限，必须同时拉高 3–5 维物理协同才能进入爆发区间。
- **零 `-99.99%` / `1e-04` 泄漏红线**：
  - 当 `protection` 返回 `tripped == true` 时，由 `protection.step_unit` 设置 `disabled_by_script = true`，引擎立即清空 `entity.local_effect = nil`；
  - 当 `not tripped` 时，写回 `speed_bonus = clamp(M_eff - 1.0, -0.95, 99.0)`（严格高于 `-0.98` 引擎下限，绝不触发 `1e-04` 显示泄漏）；
  - 仅在 `|speed_bonus - rec.applied_speed| > 0.005` 或 `|prod_bonus - rec.applied_prod| > 0.005` 时更新 `entity.local_effect`，减少 C++ 脏标记开销。

### 2.4 处理器插件契约（`mod/scripts/megacores/<id>.lua`）

每个处理器文件返回一个表：

```lua
return {
  entity_names = { "er-forging-press" }, -- 声明归属的原型 ID 列表
  floor_mult   = 0.25,
  max_mult     = 2.50,
  curve_gamma  = 1.25,
  -- 可选生命周期钩子
  on_built     = function(rec, entity, bus) end,
  on_removed   = function(rec, unit, surface_index, bounds, event, bus) end,
  on_rotated   = function(rec, entity, prev_dir, bus) end,
  on_controls_changed = function(rec, entity, bus) end,
  -- 必须实现：每 30 tick (0.5 s) 采样多物理并返回评分维度、可选产能加成与 #35 保护输入
  -- 返回值：
  --   dims       = { { id, label_key, weight, norm, raw_value, value_text, status }, ... }
  --   prod_bonus = number (默认 0.0)
  --   prot_opts  = { deficit, k_up, k_down, reason_key, recovery_key, reason_arg, manage_disable } | nil
  --   extra      = { skip_local_effect = bool, custom_status_text = ..., bottlenecks = { ... } }
  evaluate     = function(rec, tick, dt_ticks, bus) end,
  -- 可选：每 tick 钩子（框架每 tick 调用声明 needs_tick = true 的处理器；处理器无活跃异步状态如在途弹舱/回收脉冲时须 O(1) 早退）
  on_tick      = function(tick, mc, bus) end,
  -- 可选：左侧面板操作按钮、点击回调与选中叠加层
  get_actions  = function(rec, localised, bus) return nil end,
  on_gui_action = function(rec, action_id, player, value, bus) end,
  get_selection_overlay = function(rec, entity, bus) return nil end
}
```

### 2.5 与核心系统与 `control.lua` 的精确调度集成

#### (1) `control.lua` 调度顺序（Slot `22`）
1. `MODULE_NAMES`：将 `"megastructure_cores"` 插入 `"highenergy"` 之后、`"control_elements"` 之前。
2. `processes` 表：新增 `{22, modules.megastructure_cores}`：
   - Tick `% 30 == 0`：`defense`；`tick % interval == 0`：`pneumatic → power_pre → mechanical → power_post`；
   - `2 thermal → 3 metallurgy → 6 chemistry → 9 cryogenics → 12 electromagnetism → 15 control_elements → 18 optics → 21 highenergy`；
   - **`22 megastructure_cores`** ← 此时全 7 个物理域已完成本轮结算，核心读取到的 RPM/扭矩、温度、气流、深冷、超导磁场、激光辐照与粒子束 MeV **全部为同周期新鲜值**；
   - `23 endgame → 25 motion → 27 transport → 29 control_elements` ← 仅 7 tick 后 `er-sensor-bridge` 即把更新后的 `#35` 应力 `signal-S` 推给电路网络！
3. `on_tick(tick)`：`megastructure_cores.on_tick(tick)` 调用所有 `needs_tick = true` 处理器；各处理器在无活跃在途弹舱与无活跃飞轮回收脉冲时 O(1) 立即返回，稳态零额外 tick 开销。
4. 远程测试接口（`control.lua` `remote.add_interface("engineering_revolution", ...)`）：
   - 新增 `get_megacore_state(unit_number)`：返回纯数据快照 `{ name, score, floor_mult, max_mult, raw_mult, effective_mult, dims, custom, protection = protection.get_snapshot(unit_number) }`；
   - `force_sync()` 自动沿 `processes` 顺序同步执行 `megastructure_cores.update(tick, 30)` 一次。

#### (2) 跨物理域最小侵入挂钩（单一写入者原则）
- **`mechanical.lua`**：
  - 在 `ENTITY_SPECS` 注册 Wave 1 轴驱核心：`er-bucket-wheel-excavator`、`er-deep-crust-borehole`、`er-forging-press`（`role = "consumer", kind = "megacore"`），以及 `er-mass-driver-catcher`（`role = "source", kind = "megacore_source"`）；
  - `kind = "megacore"` 参与刚性同轴 RPM×扭矩求解、过载减速 `alpha` 与飞轮充放电，支持 `mechanical.set_dynamic_load(unit, tau_nm)` 实时注入冲压/硬岩扭矩尖峰；但 **绝不调用 `apply_consumer_speed()`**，确保 `disabled_by_script` 与 `local_effect` 由 `megastructure_cores.lua` + `protection.lua` 唯一掌控；
  - `kind = "megacore_source"` 接收 `mechanical.set_external_source(unit, rpm0, tau_nm)` 注入的守恒动能回收扭矩脉冲。
- **`pneumatic.lua`**：将 `er-bucket-wheel-excavator`、`er-forging-press`、`er-mass-driver-launcher` 加入 `POROUS_NAMES`（`tau_occ = 0.55`），使开放鼓风/风扇羽流自然穿透并读取真实气流强度；排除隐藏实体 `er-mass-driver-power`。
- **`optics.lua`**：将 `er-deep-crust-borehole` 与 `er-fusion-reactor` 加入 `RECEIVERS` 并标记 `EXTERNAL_MANAGED_RECEIVERS`——光学追迹器照常渲染光束终止并累计 `watts / focus / irradiance` 供 `get_received_beam(unit)` 读取，但**不覆写其 `local_effect` 且不将其视为光学毁伤障碍**；排除 `er-mass-driver-power`。
- **`highenergy.lua`**：将 `er-fusion-reactor` 加入 `ACCEL_NAMES` 作为 `"target"` 并标记 `EXTERNAL_MANAGED_TARGETS`——500 MeV 粒子环引出束流自然命中聚变堆并通过 `get_target_beam(unit)` 暴露 `(mev, current, ring_id)`，不干扰聚变堆自身配方与 `local_effect`。
- **`cryogenics.lua`**：移除 `cryogenics.lua` 中对 `er-fusion-reactor` 的旧版 5 管开关循环、保护与 `get_inspector_data` 分支（保留旧档 `was_running` 迁移与 `cryo.fusion_reactors` 容错清理），将 `er-fusion-reactor` 及其 `fusion-quench` 保护完整交由 `megacores/fusion_tokamak.lua` 统一接管。
- **`protection.lua`**：新增 `M.register_messages(reasons, recoveries)` 或直接注册 Wave 1 原因/恢复键：
  - `excavator-dust-clog` / `excavator-restore-air-lube`
  - `borehole-blowout-preventer` / `borehole-clear-return-cool`
  - `fusion-quench` / `fusion-restore-cryo`（**完全沿用 `#36` 既有键名，保证 `nuclear_cryo_test.lua` 100% 零改动通过！**）
  - `forging-die-overheat` / `forging-restore-airflow`
  - `mass-driver-rail-overheat` / `mass-driver-cool-rails`
- **`ui/inspector_tooltip.lua` & `gui.lua` & `ui/panel.lua`**：
  - `gui.lua`：`INSPECTOR_MODULE_ORDER` 将 `"megastructure_cores"` 置于 `"research", "defense"` 之后，高于常规物理域；
  - `inspector_tooltip.lua`：`METRICS.megacore = { "er-megacore.metric-synergy", "er-megacore.metric-limiter" }`（悬停最多显示 2 行核心工程读数 + `Alt+I` 详情提示 + 保护预警原因）；
  - `sounds_and_sprites.lua`：`DOMAIN_COLORS.megacore = { r = 0.96, g = 0.72, b = 0.24, a = 1.0 }`；
  - `panel.lua`：无需结构性大改，自动通过 `protection.augment_inspector_data` 渲染 6 块完整诊断、各物理维度实时百分比、瓶颈恢复提示与操作按钮（如质量弹射炮 Channel 1..16 切换）。

---

## 3. Wave 1 旗舰五座核心详细工程规格

### 3.1 总览对照表

| # | 原型 ID | 中英文名 | 实体类型 | 占地 | 挂载科技（均 `is_core=false`） | 兜底→满载倍率 | `#35` 保护键 |
|---:|---|---|---|---|---|---|---|
| #1 | `er-bucket-wheel-excavator` | 斗轮巨型露天采掘枢纽 / Bucket-Wheel Excavator Hub | `mining-drill` | `7×7` | `er-megacore-excavation` (Rank 10, `MATF`) | `0.15× → 2.50×` (`3→50/s`) | `excavator-dust-clog` |
| #2 | `er-deep-crust-borehole` | 超深地壳热-机钻探核心 / Deep-Crust Borehole Core | `assembling-machine` | `7×7` | `er-megacore-deep-drilling` (Rank 11, `MATFEO`) | `0.15× → 2.20×` | `borehole-blowout-preventer` |
| #5 | `er-fusion-reactor` | 磁约束托卡马克聚变堆 / Tokamak Fusion Reactor | `assembling-machine` | `5×5` | `er-nuclear-fusion` (既有 Rank 11, `ATFE`) | `0.65×/1.0× → 5.50×` (`58→320 MW`) | `fusion-quench` |
| #8 | `er-forging-press` | 重型轴驱 T5 等温锻压枢纽 / T5 Isothermal Forging Press | `assembling-machine` | `5×5` | `er-megacore-isothermal-forging` (Rank 10, `MATEO`) | `0.25× → 2.50×` (+`40%` T5 产能) | `forging-die-overheat` |
| #13 | `er-mass-driver-launcher` & `er-mass-driver-catcher` | 电磁质量弹射炮 / Electromagnetic Mass Driver (发射塔 & 接收井) | `container` (+隐藏 `EEI`) & `container` | `5×7` & `5×5` | `er-megacore-mass-driver` (Rank 11, `MAFHE`) | 射程 `350→3200` 格 · 载荷 `4→24` 组 · 间隔 `25s→4s` | `mass-driver-rail-overheat` |

> **科技树 DAG 与 `[CORE]` 守恒验证**：
> - 4 个新增科技全部位于 Rank 10–11，且 `is_core = false`（科技目录总计 63 节点），绝不被 `er-launch-complex` 依赖（22 节点 `[CORE]` 零改动）；
> - 每个新增科技消耗的卡片代码及建造原料均严格存在于其 `prerequisites` 祖先中：
>   - `er-megacore-excavation`（`MATF`）前置 `{ "er-industrial-electronics", "er-continuous-metallurgy" }` → 祖先含 `M,A,T,F,H,E`；
>   - `er-megacore-deep-drilling`（`MATFEO`）前置 `{ "er-cryogenic-engineering", "er-industrial-optics", "er-vacuum-metallurgy", "er-industrial-electronics" }` → 祖先含 `M,A,T,F,E,O` 及 `processing-unit`；
>   - `er-megacore-isothermal-forging`（`MATEO`）前置 `{ "er-vacuum-metallurgy", "er-industrial-optics" }` → 祖先含 `M,A,T,E,O`；
>   - `er-megacore-mass-driver`（`MAFHE`）前置 `{ "er-superconductivity", "er-aviation-logistics", "er-vacuum-metallurgy", "er-flywheel-storage" }` → 祖先含 `M,A,T,F,H,E` 及 `er-titanium-alloy`/`er-flywheel`。
> - 副产物处置 Rank 约束：`#2` 产出 `er-slag`（处置 Rank 1）与 `er-acid-effluent`（处置 Rank 5），科技 Rank 11 ≥ 5，100% 满足 `audit.lua` 硬不变量。

---

### 3.2 `#1` 斗轮巨型露天采掘枢纽（`er-bucket-wheel-excavator` · 7×7）

- **原型参数**：
  - `type = "mining-drill"`，`collision_box = {{-3.2, -3.2}, {3.2, 3.2}}`，`selection_box = {{-3.5, -3.5}, {3.5, 3.5}}`；
  - `resource_searching_radius = 17.5`（覆盖 **35×35** 整片巨型矿区！）；
  - `mining_speed = 20.0`（`0.15×` 兜底 = `3.0/s` ≈ 6 台基础矿机；`2.50×` 满载 = `50.0/s` ≈ 50–60 台矿机）；
  - `vector_to_place_result = {0, -3.85}`（北向主卸料溜槽，天然支持直卸钢箱/多机械臂缓冲/货车车厢）；
  - `energy_source = { type = "electric", usage_priority = "secondary-input", emissions_per_minute = { pollution = 36 } }`，`energy_usage = "2.5MW"`；
  - `input_fluid_box`（南口 `{0, 3}`，可选接入 `water` 或 `lubricant` 冷却润滑；支持需要流体的矿脉如铀矿，也可在常规矿脉上额外采样流体盒作为轴承润滑冷媒！注意：为避免影响 Factorio 原生 `mining-drill` 对硫酸采铀的流体过滤，使用 `input_fluid_box` 且在运行时对常规矿脉无流体需求时通过南侧相邻管道/储罐或本体流体盒探测水/润滑油——更清晰方案：**本体声明 `input_fluid_box` 供常规采矿液，同时 `bucket_wheel.lua` 扫描紧邻南缘 `{-1..1, +4}` 的管道/储罐内的 `lubricant` 或 `water`（消耗 6/s 或 20/s），确保采铀（硫酸）与润滑冷却互不冲突！**）；
  - `module_slots = 4`，`allowed_module_categories` 含 `er-mod-cat-bearing`、`er-mod-cat-tooling`。
- **机械与物理接口（北向基准）**：
  - **主轴（刚性贯通）**：西 `{-3, 0}` & 东 `{3, 0}`（`mechanical.lua`: `role = "consumer", kind = "megacore"`, 基础 `tau = 160 N·m`；每 360 tick（6 s）进入 120 tick（2 s）硬岩层扭矩冲击 `tau = 260 N·m`，通过 `set_dynamic_load` 写入，倒逼玩家配置 `er-gearbox` 2:1 + `er-flywheel` 吸收负载尖峰！）；
  - **开放气流**：注册于 `pneumatic.lua` `POROUS_NAMES`，需四向无遮挡鼓风降尘幕（`A >= 1.2` 满分）。
- **连续协同评分（`floor = 0.15`, `max = 2.50`, `gamma = 1.25`）**：
  - `mech_torque`（权重 `0.45`）：`clamp((rpm / 90.0) * alpha, 0, 1)`（无轴时为 `0`，靠电网以 15% 兜底低速运转）；
  - `airflow_dust`（权重 `0.30`）：`clamp(airflow / 1.2, 0, 1)`；
  - `bearing_lube`（权重 `0.25`）：无冷媒/润滑 `0.0`，相邻水源 `<= 30°C`（消耗 `20/s`）`0.65`，相邻 `lubricant`（消耗 `6/s`）`1.0`。
- **`#35` 保护触发与恢复**：
  - 触发：当核心正在采掘且 `score >= 0.45` 时，若 `airflow < 0.35`（降尘幕失效导致粉尘堵转），`deficit = clamp((0.35 - airflow) / 0.35, 0.5, 1.0)`，`k_up = 1/20`（20 s 跳闸），`reason_key = "excavator-dust-clog"`；
  - 恢复：通入鼓风使 `airflow >= 0.50`（或降回低速兜底工况）后 `deficit = -1.0`，`k_down = 0.75/12`（12 s 自动恢复）。
- **建造配方**（`er-megacore-excavation`，600× `MATF`）：`steel-plate (300)` + `er-precision-frame (120)` + `er-bearing (120)` + `processing-unit (60)` + `electric-engine-unit (40)`。
- **动态视觉规格（无 Alt-Mode 可读）**：7×7 厚重深灰/军青履带回转基座 + 伸出北侧的钢桁架悬臂与 16 齿黄色/精钢巨型斗轮（24 帧转动 + 移动地面阴影），轴速变化时斗轮与传动齿轮直观加减速，跳闸时悬臂停转并由 `protection` 亮起红/黄工况灯。

---

### 3.3 `#2` 超深地壳热-机钻探核心（`er-deep-crust-borehole` · 7×7）

- **原型参数**：
  - `type = "assembling-machine"`，`collision_box = {{-3.2, -3.2}, {3.2, 3.2}}`，`selection_box = {{-3.5, -3.5}, {3.5, 3.5}}`；可建造在任意常规陆地（含枯竭矿区）；
  - `crafting_categories = { "er-deep-drilling" }`，`crafting_speed = 1.0`，`energy_usage = "6MW"`（电网），`module_slots = 2`，`allowed_module_categories` 含 `er-mod-cat-bearing`、`er-mod-cat-tooling`、`er-mod-cat-thermal`。
- **5 个流体接口（北向基准，零混液）**：
  1. Input #1（西中 `{-3, 0}`）：低温载冷剂 `er-thermal-coolant` IN（配方 `maximum_temperature = 15`）
  2. Input #2（南中 `{0, 3}`）：注水 `water` IN
  3. Output #1（东中 `{3, 0}`）：高温回流 `er-thermal-coolant` OUT（`260–280°C`）
  4. Output #2（北西 `{-1, -3}`）：伴生高压 `steam` OUT（`350°C`）
  5. Output #3（北东 `{1, -3}`）：酸性钻井泥浆 `er-acid-effluent` OUT（强制出口！）
- **双路重型主轴与光学井口**：
  - **机械双入轴**：西 `{-3, -1}`、`{-3, 1}` 与东 `{3, -1}`、`{3, 1}`（`role = "consumer", kind = "megacore"`，基础 `tau = 280 N·m`；当光学破岩辐照达到 `4 MW` 时，热应力破岩将需求扭矩线性降低至 `160 N·m`！）；
  - **光学井口**：注册于 `optics.lua` `RECEIVERS`（`EXTERNAL_MANAGED_RECEIVERS`），接受聚焦激光或合束定日镜直照井口执行热应力激光破岩。
- **3 条深层钻探配方（零新增冗余中间品，全部复用既有矿产与副产物）**：
  1. `er-deep-drill-ferrous-core`（`6 s`）：`er-thermal-coolant (40, <=15°C)` + `water (200)` → `iron-ore (30)` + `er-titanomagnetite-ore (8)` + `er-slag (18)` + `er-acid-effluent (25)` + `er-thermal-coolant (40 @ 260°C)` + `steam (200 @ 350°C)`
  2. `er-deep-drill-cupro-polymetal`（`6 s`）：`er-thermal-coolant (40, <=15°C)` + `water (200)` → `copper-ore (28)` + `er-polymetal-sulfide (10)` + `er-slag (18)` + `er-acid-effluent (25)` + `er-thermal-coolant (40 @ 260°C)` + `steam (200 @ 350°C)`
  3. `er-deep-drill-rare-crust`（`8 s`）：`er-thermal-coolant (60, <=0°C)` + `water (200)` → `er-rare-earth-bastnasite (6)` + `er-tungsten-ore (6)` + `er-titanium-ore (8)` + `er-slag (24)` + `er-acid-effluent (40)` + `er-thermal-coolant (60 @ 280°C)` + `steam (200 @ 350°C)`
- **连续协同评分（`floor = 0.15`, `max = 2.20`, `gamma = 1.30`）**：
  - `mech_torque`（权重 `0.40`）：`clamp((rpm / 90.0) * alpha, 0, 1)`；
  - `cryo_cooling`（权重 `0.30`）：载冷剂入温 `T_in` 映射：`+15°C → 0.25`，`0°C → 0.65`，`<= -40°C → 1.0`；
  - `optical_spalling`（权重 `0.30`）：`clamp(irradiance_w / 4.0e6, 0, 1)`（无激光时为 `0`，依然可运转）。
- **`#35` 保护触发与恢复**：
  - 触发：运行时回流热载冷剂盒或酸性泥浆盒相对有效憋停上限（`min(fluidbox_cap, max(2 × batch, 40))`）填充 `>= 90%`（憋压），或开启强激光破岩（`irradiance_w >= 1.5e6`）但载冷剂入温 `> 5°C`（井口热失控），`k_up = 1/15`，`reason_key = "borehole-blowout-preventer"`；
  - 恢复：疏通 `er-acid-effluent` / 热载冷剂出口（相对有效上限 `< 70%`）与 `er-slag` 排渣，或恢复低温载冷剂，`k_down = 0.75/12` 自动解封重启。
- **建造配方**（`er-megacore-deep-drilling`，900× `MATFEO`）：`er-titanium-alloy (120)` + `er-tungsten-carbide (80)` + `er-precision-frame (150)` + `er-optical-glass (40)` + `processing-unit (80)`。
- **动态视觉规格**：7×7 高耸四脚钢构深井钻塔，中心巨型转盘与螺旋钻杆高速旋转下探（24 帧），侧壁铜冷管与防喷器结构分明；激光入射时由运行时轻量光晕标示破岩井口。

---

### 3.4 `#5` 磁约束托卡马克聚变堆（`er-fusion-reactor` · 5×5 · 升维重构）

- **100% 向后兼容约束（存档 & `nuclear_cryo_test.lua` 红线）**：
  - **保持**原型 ID `er-fusion-reactor`、`type = "assembling-machine"`、`5×5` 占地、既有 5 个流体盒索引与坐标、既有配方 `er-fusion-confinement-cycle`（`energy_required = 2.0`，产出 `1200 steam @ 500°C` = `58.2 MW @ 1.0×`）及既有科技 `er-nuclear-fusion`；
  - **保持**基准工况兼容：当仅接入 10 MW 电力 + 卤水 + 水 + `-80°C` 载冷剂、**零外部超导线圈、零外部光/粒子束**时，生效倍率落在 `1.0×`（约 `58.2 MW`，2 s 完成首个循环 → `nuclear_cryo_test.lua` Tick 240 稳过！）；
  - **保持** `#35` 键名：`reason_key = "fusion-quench"`，`recovery_key = "fusion-restore-cryo"`，失冷/热回流堵管/欠压（`< 85%`）在 15 s 触发安全熄弧、恢复后 12 s 自动恢复，确保 `nuclear_cryo_test.lua` 全部断言 100% 通过！
- **升维后的 4 维真实多物理协同（`floor = 0.65`, `max = 5.50`, `gamma = 1.25`）**：
  - `cryo_margin`（权重 `0.25`）：入口载冷剂温度 `T_in`：`-20°C → 0.25`，`-50°C → 0.65`，`-80°C → 1.00`（注：在 `-80°C` 单维下，`S = 0.25`, 若按 `M_base = 0.65 + 4.85 * S^1.25` 则为 `1.50×`，或采用基准锚点 `M = 0.65 + 0.35 * d_cryo + 4.50 * (0.55 * d_sc + 0.45 * d_aux)^1.25`，精确保证：**纯 `-80°C` 无磁无光 = 精确 `1.00×` (`58.2 MW`)；`-20°C` 最低门槛 = `0.74×` (`43 MW`)；满配 `20 T` 超导场 + `8 MW` 聚焦光束或 `500 MeV` 粒子束 + `-80°C` 深冷 = 精确 `5.50×` (`320 MW` 超高压 `500°C` 蒸汽！)** — 强烈采用该精确锚点公式！）；
  - `sc_field`（权重 `0.55` 叠加层）：读取 `electromagnetism.get_entity_superconducting_field(entity)`（单位 Tesla）：`< 4 T → 0.0`；`4..20 T` 连续线性爬升至 `1.0`（2 台相邻深冷超导线圈即达 `20 T` 满场！）；
  - `aux_heating`（权重 `0.45` 叠加层，**严格双路线解耦**）：取 `max(d_optical, d_particle)`：
    - 光学点火路线：`optics.get_received_beam(unit)` → `clamp(irradiance_w / 8.0e6, 0, 1)`；
    - 粒子束点火路线：`highenergy.get_target_beam(unit)` → 当 `mev >= 150` 时 `clamp((mev - 100) / 400, 0, 1)`（500 MeV 满值 `1.0`）；
    - 两条路线完全等价，玩家可自由二选一或混用！
- **T5（`1100°C`）直连伴生热导出（零隐藏实体、能量守恒）**：
  - 当聚变堆处于 `working` 且高场增益激活（`sc_field >= 0.35`，即 `>= 9.6 T`）时，每 30 tick 扫描紧邻 5×5 外缘 1 格内的 `er-heat-pipe` / `er-thermal-accumulator`；
  - 若存在温度 `< 1150°C` 的相邻热管，将额外托卡马克包层热通量（最高 `40 MW × sc_field`，以总聚变功率内分配计入，绝不凭空生能）经 `thermal.add_heat_joules(pipe, joules, 1150.0)` 注入热管网，直供 `#8` T5 等温锻压枢纽！
- **视觉升级**：复用 `works_advanced.py` 现有 5×5 托卡马克 3D 模型（保持存档/碰撞体零破坏），并由 `fusion_tokamak.lua` 在 `sc_field > 0` 或 `aux_heating > 0` 时叠加轻量 `rendering.draw_light` 紫蓝等离子体辉光（随 `effective_mult` 亮度渐变，熄弧时熄灭）。

---

### 3.5 `#8` 重型轴驱 T5 等温锻压枢纽（`er-forging-press` · 5×5）

- **全游戏首座真正消费 T5（`>= 1100°C`）超高温的工业枢纽！**
- **原型参数**：
  - `type = "assembling-machine"`，`collision_box = {{-2.2, -2.2}, {2.2, 2.2}}`，`selection_box = {{-2.5, -2.5}, {2.5, 2.5}}`；
  - `crafting_categories = { "er-isothermal-forging" }`，`crafting_speed = 1.0`，`energy_usage = "12MW"`；
  - `energy_source = { type = "heat", max_temperature = 1200, specific_heat = "6MJ", max_transfer = "60MW", min_working_temperature = 750, default_temperature = 15, minimum_glow_temperature = 500, connections = { {-1,-2,N}, {1,-2,N}, {-1,2,S}, {1,2,S} } }`；
  - `fluid_boxes`（2 个熔融金属输入口，支持双液直锻）：
    1. Input #1（西偏北 `{-2, -1}` & 东偏北 `{2, -1}` `input-output` 贯通熔融干线）：`er-molten-steel`
    2. Input #2（西偏南 `{-2, 1}` & 东偏南 `{2, 1}` `input-output` 贯通副液线）：`er-molten-copper`
  - `module_slots = 4`，`allowed_module_categories` 含 `er-mod-cat-bearing`、`er-mod-cat-tooling`、`er-mod-cat-thermal`、`er-mod-cat-metrology`。
- **机械冲击轴与开放气流**：
  - **刚性机械轴**：西 `{-2, 0}` & 东 `{2, 0}`（`role = "consumer", kind = "megacore"`）；
  - **周期性重锤冲压负载**：每 180 tick（3 s）含 60 tick（1 s）下行重锻脉冲（`2.0×` 峰值扭矩）+ 120 tick 回程（`1.0×` 常规扭矩）。基础载荷 `180 / 360 N·m`；随炉温从 `750°C → 1100°C` 升高，高温金属流变抗力下降，需求扭矩**连续降低 35%**（T5 达标后降至 `117 / 234 N·m`）——强迫玩家权衡 T5 供热与 `er-gearbox` 2:1 + `er-flywheel` 抗冲压布局！
  - **开放气流**：注册 `pneumatic.lua` `POROUS_NAMES`，吹除氧化皮并冷却模具基座（`A >= 1.0` 满分）。
- **5 条一锤成型等温锻压配方（直接取代冗长铸板+组装海，零垃圾中间品）**：
  1. `er-forge-lds-isothermal`（`4 s`）：`er-molten-steel (60)` + `er-molten-copper (120)` + `plastic-bar (15)` → `low-density-structure (10)`
  2. `er-forge-precision-frame-bulk`（`4 s`）：`er-molten-steel (100)` + `er-bearing (10)` → `er-precision-frame (10)`
  3. `er-forge-rail-bulk`（`3 s`）：`er-molten-steel (80)` + `stone (20)` → `rail (40)`
  4. `er-forge-rocket-stage-isothermal`（`8 s`）：`er-molten-steel (160)` + `er-titanium-alloy (8)` + `low-density-structure (6)` → `er-rocket-stage (2)`
  5. `er-forge-heavy-drivetrain`（`5 s`）：`er-superalloy-plate (8)` + `er-molten-steel (80)` + `er-bearing (12)` → `er-precision-frame (16)` + `engine-unit (8)`
- **连续协同评分（`floor = 0.25`, `max = 2.50`, `gamma = 1.25`）+ T5 模具产能奖励**：
  - `t5_temp`（权重 `0.35`）：`clamp((temp - 750) / 350, 0, 1)`；且当 `temp >= 1100°C`（真实 T5 温区！）时，额外解锁 `prod_bonus = +0.40`（`+40%` 模具省料成型产能！）；
  - `mech_stroke`（权重 `0.40`）：`clamp((rpm / 90.0) * alpha, 0, 1)`；
  - `airflow_descale`（权重 `0.25`）：`clamp(airflow / 1.0, 0, 1)`。
- **`#35` 保护触发与恢复**：
  - 触发：持续高负荷锻压（正在制造且 `score >= 0.40`）时，若模具冷却鼓风 `airflow < 0.30`，积累模具热疲劳，`k_up = 1/18`，`reason_key = "forging-die-overheat"`；
  - 恢复：通入鼓风使 `airflow >= 0.40`，`k_down = 0.75/12` 自动退火冷却并恢复锻压。
- **建造配方**（`er-megacore-isothermal-forging`，750× `MATEO`）：`er-superalloy-plate (80)` + `er-titanium-alloy (100)` + `er-precision-frame (100)` + `er-heat-pipe (60)` + `er-bearing (80)`。
- **动态视觉规格**：5×5 宏伟四立柱深铸铁龙门液压-曲轴锻压机，中央巨型精钢压锤带炽橙/熔金等温模腔，24 帧真实重锤升起-蓄力-轰击往复运动（`moving_shadow = false`，强帧差保证 32 px/tile 正常缩放一眼可读！）。

---

### 3.6 `#13` 电磁质量弹射物流炮（`er-mass-driver-launcher` 5×7 & `er-mass-driver-catcher` 5×5）

- **原型组合（100% 物料解耦、蓝图友好、沿用既有 `er-heavy-artillery-power` 隐藏电容模式）**：
  1. **`er-mass-driver-launcher`**（`type = "container"`，`5×7`，`collision_box = {{-2.2, -3.2}, {2.2, 3.2}}`，`selection_box = {{-2.5, -3.5}, {2.5, 3.5}}`，`inventory_size = 48`，`circuit_wire_max_distance = 12`）：任意机械臂/装卸机可自由装入任何物品，零配方绑定！
  2. **`er-mass-driver-power`**（隐藏伴生 `electric-energy-interface`，`selectable_in_game = false`，`collision_mask = { layers = {} }`，`buffer_capacity = "80MJ"`，`input_flow_limit = "20MW"`，`usage_priority = "secondary-input"`；在 `registry.lua` / `pneumatic.lua` / `optics.lua` 中同 `er-heavy-artillery-power` 一样被排除；随发射塔创建/销毁/克隆严格 1:1 生命周期同步）。
  3. **`er-mass-driver-catcher`**（`type = "container"`，`5×5`，`collision_box = {{-2.2, -2.2}, {2.2, 2.2}}`，`selection_box = {{-2.5, -2.5}, {2.5, 2.5}}`，`inventory_size = 64`，`circuit_wire_max_distance = 12`；在 `mechanical.lua` 注册为 `role = "source", kind = "megacore_source"`，西 `{-2, 0}` & 东 `{2, 0}` 飞轮动能回收轴口）。
- **频道配对与零丢货握手（支持 360° 跨图任意方位投送！）**：
  - 发射塔与接收井均在 `rec.custom.channel` 保存整数频道 `1..16`（通过左侧面板按钮切换，并持久化到 `er-controls` 蓝图标签！），避免强迫玩家在 2000 格外像素对齐正交坐标；
  - 发射前执行**严格无损握手**：搜索同星球、同阵营、同频道、距离 `<= max_range`、且当前空闲格位 `>= pod_stacks` 且未处于冷却/停机态的最近 `er-mass-driver-catcher`；若接收端满仓或超距，发射塔保持待机并在面板明确标示原因（**0 炸舱、0 丢物品**）；
  - 发射瞬间扣除脉冲电能与对应物品栈，生成确定性弹道记录 `in_flight_pods[pod_id]`（纯整数 `depart_tick` / `arrive_tick`，多人联机 100% 确定性！），飞行速度 `160 tiles/s`（`on_tick` 推进拖尾视觉特效，落地瞬间无损入箱）。
- **发射端多物理协同（`floor = 0.20`, `max = 2.50`, `gamma = 1.25`）**：
  - `em_field`（权重 `0.45`）：读取 `electromagnetism.get_entity_superconducting_field(launcher)`（`0..20 T`）→ 决定**射程** `R_max = 350 + 142.5 * B_sc`（`0 T → 350 格`，`8 T → 1,490 格`，`20 T → 3,200 格`）与**单发载荷上限** `stacks = floor(4 + B_sc)`（`4 → 24` 满组！）；
  - `pulse_power`（权重 `0.30`）：伴生电容 `er-mass-driver-power` 蓄能比与充能速率（单发消耗 `E_shot = 10 MJ + 1.0 MJ * stacks`，低电量自动拉长蓄能间隔）；
  - `rail_airflow`（权重 `0.25`）：开放气流冷却导轨（`A >= 1.0` 满分），连续把最小齐射间隔从 `25 s`（1500 ticks）压缩至 `4 s`（240 ticks）！
- **接收端飞轮阻尼回收（严格能量守恒 `< 1.0`）**：
  - 弹舱落地时，若接收井接入了含飞轮的机械轴网（`net.flywheel_capacity_j > 0`），将本次发射脉冲电能的 **至多 45%**（`E_rec <= 0.45 * E_shot < 1.0`，绝不产生永动机！）作为 4 秒平滑机械扭矩脉冲经 `mechanical.set_external_source(unit, 120, tau_pulse)` 注入当地轴网，同时接收井复位冷却减半（`6 s → 3 s`）；
  - 若接收井未接轴网，仍可凭内置液压缓冲兜底接货（复位冷却 `6 s`），绝不卡死。
- **`#35` 保护触发与恢复**：
  - 触发：发射塔在高频连射（近 30 s 发射 `>= 3` 发且导轨冷却气流 `airflow < 0.35`）时积累导轨焦耳过热，`k_up = 1/16`，`reason_key = "mass-driver-rail-overheat"`；
  - 恢复：通入鼓风冷却导轨（`airflow >= 0.45`）或停止高频连射自然退温，`k_down = 0.75/12` 自动恢复发射许可。
- **建造配方**（`er-megacore-mass-driver`，950× `MAFHE`）：
  - `er-mass-driver-launcher`：`er-superconducting-wire (160)` + `er-titanium-alloy (100)` + `er-precision-frame (120)` + `processing-unit (80)` + `accumulator (20)`；
  - `er-mass-driver-catcher`：`steel-plate (200)` + `er-precision-frame (80)` + `er-bearing (80)` + `er-flywheel (2)` + `processing-unit (40)`。
- **动态视觉规格**：
  - `er-mass-driver-launcher`（5×7）：修长斜倾电磁加速双导轨配 6 组铜/蓝超导加速环与底部脉冲电容库，蓄能与齐射时运行时叠加逐级点亮的青白加速环与升空尾迹；
  - `er-mass-driver-catcher`（5×5）：八角液压缓冲接收漏斗配双侧外露粗壮飞轮传动轴口，弹舱落锁瞬间爆发白色缓冲蒸汽圈与飞轮加速旋转光效。

---

## 4. 本机 Blender 5.2 统一美术与动态精灵管线核查结论

> **实测核查状态**：✅ 全部工具链就绪并验证通过！

### 4.1 已核实的本机工具链环境
- **Blender 可执行文件**：`C:\Program Files\Blender Foundation\Blender 5.2\blender.exe` → 实测版本 **Blender 5.2.1 LTS**（2026-08-25 Release，Windows x64）。
- **Python + Pillow + NumPy 离线校验**：在工作树实测全绿通过：
  - `python -B tools/art/industry_pack.py --check` → PASS（164 items, 12 groups）；
  - `python -B tools/art/research_check.py` → PASS（111 research subjects）；
  - `python -B tools/build_sprites.py --validate-only` → PASS（1,735 shipping PNGs：1,030 manifest + 130 pilot + 575 workshop）。

### 4.2 新增 5×5 / 7×7 / 5×7 巨构核心的三段式统一生成流程

#### 阶段 A：工坊 3D CAD 精灵与真实运动动画图集（`mod/graphics/works/`）
- **画风统一铁律**：全部新建模型统一写入 `tools/art/blender/works_megacores.py`，严格复用 `works_kit.py` 的 16 种线性光工业材质（`IRON/INK/STEEL/BRIGHT/GOLD/CU/TEAL/SAFFRON/BONE/RED/STONE/OAK/EMBER/HOT/BLUE/GLASS`）、`camera_rig.py` 45° 正交透视（`ScaleRoot = (1, √2, 1)`，128 px/tile 2× 超采样 → 64 px/tile `scale = 0.5`）及 `Static` Holdout + `Anim` 分层遮挡。
- **单张图集 `<= 4096 px` 硬尺寸预算（`pack_works.py` 强校验！）**：
  - `pack_works.py` 将动画帧以 **8 列**拼表并强校验 `max(im.size) <= 4096`、`unique == frames`、`activity["changed"] >= 15`、`median_step >= 3`（保证 32 px/tile 正常缩放无 Alt-Mode 清晰可读！）；
  - 对于 `5×5`（`span = 8`, `512×512`）、`7×7`（`span = 10`, `640×640`）和 `5×7`（`span = 10`, `640×640`）巨构模型：**裁剪后的 `motion` 动画层宽度必须 `<= 512 px`**（`512 × 8 = 4096 px`），即大型固定基座放入 `body`（`Static`），核心运动机构（斗轮悬臂、钻杆转盘、重锤压头、加速环/缓冲机构）集中在 `motion` 层且水平包络 `<= 512 px`！
- **模型注册（`tools/art/blender/works_models.py`）**：
  - `"bucket-wheel-excavator"`: `Model("megacores", "bucket_wheel_excavator", width=7, variants=4, ports=((1,0,"shaft"),(3,0,"shaft"),(2,0,"water"),(0,0,"chute")), frames=24, moving_shadow=True)`
  - `"deep-crust-borehole"`: `Model("megacores", "deep_crust_borehole", width=7, variants=4, ports=((3,-1,"shaft"),(3,1,"shaft"),(1,-1,"shaft"),(1,1,"shaft"),(3,0,"water"),(2,0,"water"),(1,0,"out"),(0,-1,"out"),(0,1,"out")), frames=24)`
  - `"forging-press"`: `Model("megacores", "forging_press", width=5, variants=2, ports=((3,0,"shaft"),(1,0,"shaft"),(0,-1,"heat"),(0,1,"heat"),(2,-1,"heat"),(2,1,"heat"),(3,-1,"in"),(1,-1,"in"),(3,1,"in"),(1,1,"in")), frames=24)`
  - `"mass-driver-launcher"`: `Model("megacores", "mass_driver_launcher", width=5, height=7, variants=1, frames=0)`（`container` 静态底座 + 脉冲蓄能/齐射由 `rendering` 动态光环与弹道驱动）
  - `"mass-driver-catcher"`: `Model("megacores", "mass_driver_catcher", width=5, variants=1, ports=((3,0,"shaft"),(1,0,"shaft")), frames=0)`（`container` 静态接收井 + 落锁缓冲蒸汽与飞轮旋转由 `rendering` 动态特效驱动）
  - 注：`fusion-reactor` 已在 `works_advanced.py` / `works_models.py` 存在，Wave 1 直接复用其 5×5 模型。
- **执行命令（原始渲染临时目录严格放 `H:\Temp\factorio-er\mega-raw`，用完清理）**：
  ```powershell
  $BLENDER = "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"
  $RAW = "H:\Temp\factorio-er\mega-raw"
  & $BLENDER --background --factory-startup --python-exit-code 1 --python tools/art/blender/render_works.py -- --out $RAW --targets bucket-wheel-excavator,deep-crust-borehole,forging-press,mass-driver-launcher,mass-driver-catcher --samples 24
  python -B tools/art/blender/pack_works.py --raw $RAW --targets bucket-wheel-excavator,deep-crust-borehole,forging-press,mass-driver-launcher,mass-driver-catcher
  ```

#### 阶段 B：64×64 物品图标（`mod/graphics/industry-art/`）
- 在 `tools/art/industry_megacores.py` 编写 5 个 `@icon("<entity-id>")` 模型，并在 `tools/art/industry_render.py` 顶部导入 `import industry_megacores`；
- 渲染并打包安装（全量 `--install` 需完整 raw 目录；增量新增时先单独渲染新增目标并对单张调用 `industry_pack` 处理后写入 `mod/graphics/industry-art/` 再跑 `--check`），然后在 `mod/prototypes/industry_art.lua` 的 `buildings` 表绑定 5 个实体类型：
  ```powershell
  & $BLENDER -b --factory-startup --python-exit-code 1 -P tools/art/industry_render.py -- --out H:\Temp\factorio-er\mega-icons-raw --targets er-bucket-wheel-excavator,er-deep-crust-borehole,er-forging-press,er-mass-driver-launcher,er-mass-driver-catcher
  # 全量打包（需完整 raw 目录）：python -B tools/art/industry_pack.py --raw H:\Temp\factorio-er\mega-icons-raw --install
  python -B tools/art/industry_pack.py --check
  ```

#### 阶段 C：256×256 科技插画（`mod/graphics/research-art/`）与清单刷新
- 在 `tools/art/research_megacores.py` 编写 4 个 `@subject("<tech-id>")` 模型（`er-megacore-excavation`、`er-megacore-deep-drilling`、`er-megacore-isothermal-forging`、`er-megacore-mass-driver`），并在 `tools/art/research_render.py` 顶部导入 `import research_megacores`；
- 渲染、打包（全量 `--pack` 需完整 raw 目录；增量新增时对单张调用 `research_check.prepare()` 写入 `mod/graphics/research-art/`）并刷新图标清单与全量一致性门禁：
  ```powershell
  & $BLENDER -b --factory-startup --python-exit-code 1 -P tools/art/research_render.py -- --out H:\Temp\factorio-er\mega-tech-raw --targets er-megacore-excavation,er-megacore-deep-drilling,er-megacore-isothermal-forging,er-megacore-mass-driver
  # 全量打包（需完整 raw 目录）：python -B tools/art/research_check.py --pack H:\Temp\factorio-er\mega-tech-raw
  python -B tools/build_sprites.py --refresh-icon-manifest
  python -B tools/art/industry_pack.py --check
  python -B tools/art/research_check.py
  python -B tools/build_sprites.py --validate-only
  python -B tools/test_visuals.py -v
  ```

---

## 5. Wave 1 无界面自动化验收标准（`megacores_wave1_test.lua`）

在 `mod/scenarios/er-tests/megacores_wave1_test.lua` 编写独立专题测试并并入默认集成套件，验收覆盖：

1. **科技树与原型审计（零回归）**：
   - `progression.run`（标准 & 无油煤气化）与 `tech_progression_test.run` 100% 通过（`[CORE]` 精确保持 22 节点）；
   - `nuclear_cryo_test` 100% 原样通过（验证 `#5` 聚变堆向后兼容）。
2. **`#1` 斗轮采掘枢纽对照验收**：
   - 同矿区对比「仅电兜底（`~0.15×`）」vs「高扭主轴+2:1变速箱+飞轮+强鼓风+润滑（`>= 2.0×`）」采矿速率显著跃升；
   - 切掉降尘鼓风 → `#35` `excavator-dust-clog` 经 `WARNING → DERATED → TRIPPED`（0 HP 损耗）→ 恢复鼓风自动回到 `NOMINAL`。
3. **`#2` 超深地壳钻探核心对照验收**：
   - 在无矿草地上建造仍能稳定提取 `iron-ore` + `er-titanomagnetite-ore` + 伴生 `350°C` 蒸汽；
   - 对比「无光兜底」vs「双轴高扭+`-40°C`深冷+聚焦激光破岩」产能翻倍且扭矩需求下降；
   - 堵塞 `er-acid-effluent` 出口 → `#35` `borehole-blowout-preventer` 安全关井（0 HP 损耗）→ 疏通后自动重启。
4. **`#5` 重构托卡马克聚变堆双路线解耦验收**：
   - 对比 3 组配置：① 纯 `-80°C` 基准（`~1.0×`）；② 加 `20 T` 超导线圈 + 聚焦激光束（`>= 4.0×`）；③ 替换光学为 `500 MeV` 粒子束（同样达 `>= 4.0×`，证明上下游完全解耦！）；
   - 相邻 `er-heat-pipe` 实测收到 T5 伴生热导出并可突破 `1100°C`；
   - 切断深冷 → 仍触发 `fusion-quench` → 恢复后自动续产。
5. **`#8` T5 等温锻压枢纽热力学与冲压验收**：
   - `780°C`（T4）可兜底运行且无 `+40%` 产能；升温至 `>= 1100°C`（T5）后实测 `productivity_bonus >= 0.39` 且需求扭矩下降 35%，并一步锻出 `low-density-structure` / `er-rocket-stage`；
   - 切断鼓风 → `#35` `forging-die-overheat` 安全退火停机 → 恢复鼓风自动复产。
6. **`#13` 电磁质量弹射炮跨图无损与飞轮回收验收**：
   - 同频道配对：无超导场射程 `<= 350` 格；叠加 `>= 10 T` 超导场后跨越 `1200` 格成功投射物品至接收井且物品总数 **100% 守恒无丢失**；
   - 接收井满仓时发射塔安全保持待机不发弹；接收井连接飞轮时，弹舱落地实测向当地机械轴注入正转速/储能（且能量严格 `< 0.50 * E_shot` 守恒）；
   - 高频连射缺冷却风 → `#35` `mass-driver-rail-overheat` 保护停射 → 通风后自动恢复。
7. **全量回归门禁**：
   - `pwsh -File .\tools\run_tests.ps1 -TestTicks 2400`（Base 模式）与 `-EnableOptionalMods`（Quality + Elevated Rails + Space Age 模式）均 0 失败完成；
   - `python -B tools/test_visuals.py -v`、`python -B tools/build_sprites.py --validate-only` 全绿。

---

## 6. Wave 1 六路零文件冲突并行施工分工表

> **并发原则**：6 个 Worker 严格独占各自文件集合，**任意两路之间重叠文件数为 `0`**；全部可在同一目标分支 `feat/megastructure-cores-wave1`（或各自 share worktree 后合并）零冲突并发推进。

| Worker 角色 | 职责切片 | 独占文件清单（严禁越界修改其他 Worker 文件） | 前置依赖与交接契约 |
|---|---|---|---|
| **`mc-framework`** | 共享运行框架 + 跨物理域挂钩 + `control.lua` Slot 22 调度 + UI 接入 | `mod/scripts/megastructure_cores.lua`（新）<br>`mod/prototypes/megacores/init.lua`（新）<br>`mod/control.lua`、`mod/data.lua`、`mod/data-updates.lua`<br>`mod/prototypes/categories.lua`、`mod/prototypes/sounds_and_sprites.lua`<br>`mod/scripts/util/{storage,protection,controls,registry}.lua`<br>`mod/scripts/{mechanical,pneumatic,optics,highenergy,cryogenics,gui}.lua`<br>`mod/scripts/ui/inspector_tooltip.lua` | 无前置，**立即可启动**。按 §2.4 契约加载 5 个 `megacores/*.lua` 插件；`init.lua` 与 `megastructure_cores.lua` 按固定文件名 require 5 个处理器。 |
| **`mc-extract`** | `#1` 斗轮巨型露天采掘枢纽 + `#2` 超深地壳热-机钻探核心 | `mod/prototypes/megacores/bucket_wheel.lua`（新）<br>`mod/prototypes/megacores/deep_borehole.lua`（新）<br>`mod/scripts/megacores/bucket_wheel.lua`（新）<br>`mod/scripts/megacores/deep_borehole.lua`（新） | 无前置，**与 `mc-framework` 并发启动**。严格遵循 §2.4 处理器契约与 §3.2/§3.3 ID、接口坐标、配方名与 `#35` 保护键。 |
| **`mc-energy-forge`** | `#5` 重构托卡马克聚变堆 + `#8` 重型轴驱 T5 等温锻压枢纽 | `mod/prototypes/megacores/fusion_tokamak.lua`（新）<br>`mod/prototypes/megacores/forging_press.lua`（新）<br>`mod/scripts/megacores/fusion_tokamak.lua`（新）<br>`mod/scripts/megacores/forging_press.lua`（新） | 无前置，**与 `mc-framework` 并发启动**。`#5` 必须 100% 兼容 `nuclear_cryo_test.lua`；`#8` 严格实现 T5 `>= 1100°C` `+40%` 产能与 `-35%` 扭矩曲线。 |
| **`mc-mass-driver`** | `#13` 电磁质量弹射炮（发射塔 5×7 + 伴生电容 + 接收井 5×5） | `mod/prototypes/megacores/mass_driver.lua`（新）<br>`mod/scripts/megacores/mass_driver.lua`（新） | 无前置，**与 `mc-framework` 并发启动**。严格实现频道 `1..16` 配对、整数 tick 确定性弹道、零丢货握手与 `< 50%` 守恒飞轮动能回收。 |
| **`mc-art`** | Blender 5.2 3D CAD 精灵、运动图集、64px 物品图标与 256px 科技插画 | `tools/art/blender/works_megacores.py`（新）<br>`tools/art/blender/works_models.py`<br>`tools/art/industry_megacores.py`（新）<br>`tools/art/industry_render.py`<br>`tools/art/research_megacores.py`（新）<br>`tools/art/research_render.py`<br>`mod/prototypes/works_data.lua`、`mod/prototypes/industry_art.lua`<br>`mod/graphics/{works,industry-art,research-art,manifest.json}` | 建模与 Blender 渲染**立即可启动**；待 `mc-catalog-locale-qa` 写入 `tech_catalog.lua` 后执行最终 `research_check.py` + `build_sprites.py --refresh-icon-manifest` + `test_visuals.py -v`（临时渲染目录统一放 `H:\Temp\factorio-er\mega-*` 并在完工后清理）。 |
| **`mc-catalog-locale-qa`** | 科技树挂载、合成栏排版、双语本地化、审计清单与无界面验收回归 | `mod/prototypes/tech_catalog.lua`<br>`mod/prototypes/industry_layout.lua`<br>`mod/locale/en/er-megacores.cfg`（新）<br>`mod/locale/zh-CN/er-megacores.cfg`（新）<br>`mod/scenarios/er-tests/audit.lua`<br>`mod/scenarios/er-tests/control.lua`<br>`mod/scenarios/er-tests/megacores_wave1_test.lua`（新） | 编码与双语文案**立即可启动**；待其余 5 路合入/落盘后，作为最终集成验证门禁运行 `run_tests.ps1`（Base + `-EnableOptionalMods`）与 `test_visuals.py -v` 交付全绿实测报告。 |

### 关键同步点（防集成返工）
1. **图标/精灵占位与合流顺序**：`mc-extract` / `mc-energy-forge` / `mc-mass-driver` 原型均通过 `works.machine("<id>", ...)` / `works.still("<id>")` / `gfx.icons("<id>", "megacore")` 引用图形；待 `mc-art` 运行完 `pack_works.py`（生成 `works_data.lua`）与 `industry_pack.py`（更新 `industry_art.lua`）后，Factorio 无界面引擎即可零缺图启动。
2. **双语零冲突**：所有 Wave 1 新增实体、配方、科技、面板读数及 `#35` 保护原因/恢复文本统一集中于新文件 `mod/locale/en/er-megacores.cfg` 与 `mod/locale/zh-CN/er-megacores.cfg`（Factorio 2.1 自动合并同节 `[entity-name]` / `[recipe-name]` / `[technology-name]` / `[er-protection]` / `[er-gui]`），彻底避免修改既有 `.cfg` 文件导致冲突！
