# 原生快捷栏与研究提示 · Native shortcuts and research tips

[科技树](PROGRESSION.md) · [原型接入](../../mod/prototypes/vanilla_overhaul.lua) · [对应关系](../../mod/prototypes/technology_links.lua) · [专项测试](../../mod/scenarios/er-tests/technology_links_test.lua)

合并原版科技后，旧 ID 仍用于读档，但新玩家无法研究它们。原生快捷栏和提示各自保存科技引用。修改研究前置和配方归属后，还要单独处理这两类引用。

After merging technologies, the old IDs remain in saves. Shortcuts and tips have their own research references. The mod updates those references at prototype load, leaving player key bindings, toolbar layout and force research state alone.

## 玩家什么时候能用 · Availability

| 操作 / Action | 解锁条件 / Research |
| --- | --- |
| 撤销、重做、复制、剪切、粘贴、导入字符串 / Undo, redo, copy, cut, paste, import string | 开局 / Start |
| 蓝图、蓝图簿、拆除与升级规划器 / Blueprint, book, deconstruction and upgrade planners | 开局 / Start |
| 个人机器人指令模块开关 / Toggle personal roboport | 开局已有个人指令模块和 10 台建设机器人 / Starter port and ten construction robots |
| 移动加成开关 / Toggle equipment movement bonus | `er-work-suit`，首次提供伺服靴 / Servo boots |
| 铜线 / Copper wire | `er-electrification` |
| 红线、绿线 / Red and green wires | `er-oni-automation` |
| 火炮瞄准遥控器 / Artillery targeting remote | `er-modular-artillery`，地面炮座和炮弹 / Ground mount and shells |

开局开放工具不授予机器人生产配方、物流请求或电路能力。太空时代保留 `artillery` 的火炮车厢和 `personal-roboport-mk2-equipment` 的个人机器人指令模块 MK2。只改地面火炮需要的瞄准快捷键，保留其原生 `unavailable_until_unlocked` 限制。

The starter tools grant no industrial recipes. Space Age keeps the planetary wagon and Mk2 roboport technologies. The targeting tool is a native capsule. It does not need a crafting recipe.

## 维护与验证 · Maintenance and verification

- `vanilla_overhaul.apply()` 在科技整合后传入该预设的实际合并表。只对名称和原科技均匹配的开局按钮取消门槛。其他引用被合并科技的入口沿用对应的新科技。复制和剪切工具本身是隐藏物品，检查 `defines.prototypes.item` 下的各类物品原型。若受影响的生成工具确实缺失，保留快捷栏 ID、隐藏入口并清除失效物品引用。引擎仍会校验隐藏入口的物品。
- 提示只替换 `trigger`、`skip_trigger` 和嵌套 `triggers` 中的研究引用。保留时间、数量、先后顺序、模拟内容与其他条件。原生长臂机械臂教程演示电动设备，跟随 `er-electric-distribution`。
- Run `engineering-revolution/er-tests` with `--test-arg tech_production --test-ticks 1400` on the source mod. The test imports its helpers at control parse time. It checks loaded shortcut prototypes, spawned items, actual research owners and nested trigger examples. Check the final test summary and successful completion.
- Factorio 2.1.28 exposes shortcut prototypes at runtime, but the tip trigger trees are available only during data loading. An isolated development mod depending on the source checkout can add the following check in its own `data-final-fixes.lua`. The player package excludes the test scenario.

```lua
local links = require("__engineering-revolution__/scenarios/er-tests/technology_links_test")
links.run_data(function(ok, message) assert(ok, message) end)
```

客户端验收使用独立的新玩家资料。落地后用蓝图或复制下达建设指令，观察随身机器人施工，再试撤销和重做。依次检查导线、伺服靴与地面火炮。太空时代在尚未解锁火炮车厢时检查地面瞄准。无界面引擎的原型断言无法替代这些操作。

For a client check, use a fresh profile. Place and undo a construction order with starter bots. Try the wires, servo boots and ground targeting at their respective gates. In Space Age, test ground targeting before researching the wagon.
