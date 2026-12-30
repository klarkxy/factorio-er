# Architecture

[Developer docs](README.md) / Architecture · [Prototype index](PROTOTYPES.md) · [Verification](VERIFICATION_REPORT.md)

Engineering Revolution has two entry points. [data.lua](../../mod/data.lua) defines what Factorio can build. [control.lua](../../mod/control.lua) tracks what was built, connects it to neighbouring machines and schedules the simulation. Start with the [prototype index](PROTOTYPES.md) to find both halves of a machine by ID.

## Where to make a change

| Change | Files to check |
| --- | --- |
| Introduce a machine | [Categories](../../mod/prototypes/categories.lua), [items](../../mod/prototypes/items.lua), domain prototype, [graphics registry](../../mod/prototypes/sounds_and_sprites.lua), [recipes](../../mod/prototypes/recipes.lua), [technologies](../../mod/prototypes/technologies.lua) |
| Change vanilla progression or labs | [Vanilla overrides](../../mod/prototypes/vanilla_overhaul.lua), [Freeplay kit and milestones](../../mod/scripts/milestones.lua) |
| Change an interface or unit | [Energy accounting](../../mod/scripts/util/energy.lua), [grid](../../mod/scripts/util/grid.lua), domain script and [inspector](../../mod/scripts/gui.lua) |
| Persist new state | [Storage schema and migrations](../../mod/scripts/util/storage.lua), entity lifecycle hooks, save/load checks |
| Change a setting or caption | [Settings](../../mod/settings.lua), [English](../../mod/locale/en/engineering-revolution.cfg), [Chinese](../../mod/locale/zh-CN/engineering-revolution.cfg). Some action captions live in domain scripts. |
| Change a demonstration | [Menu registry](../../mod/prototypes/menu_simulations.lua), [menu scenes](../../mod/menu-simulations/), [interactive sandbox](../../mod/scenarios/er-sandbox/control.lua) |

The data stage loads categories and graphics helpers first, then items, fluids and domain prototypes. Recipes and technologies precede vanilla overrides. The fallback definitions at the bottom of `data.lua` run only if the mechanical assembler is missing. Edit the domain prototype for a normal build.

The checked-in [graphics](../../mod/graphics/) are ready to load. The sprite helper uses 64 pixels per tile at scale 0.5. Use `python tools/build_sprites.py --validate-only` to check the manifest with Pillow and NumPy. A full rebuild also needs the raw sheets referenced by [build_sprites.py](../../tools/build_sprites.py).

## Runtime lifecycle

The dispatcher loads modules in `MODULE_NAMES` order. A module can implement `bind(bus)` to receive `bus.modules`, `bus.storage` and `bus.grid`. Keep persisted state under `storage.er`. The module registry is rebuilt when control code loads.

1. Initialisation creates storage before module `on_init()` hooks run. Configuration changes migrate the schema before `on_configuration_changed(data)`.
2. Build, revive and clone events register the entity by unit number, surface and occupied tiles before `on_built(entity)`. A scenario that creates entities should raise the build event.
3. Rotation and flipping refresh the spatial index before `on_rotated(entity, previous_direction)`. A settings paste reaches `on_settings_pasted(event)` separately.
4. Removal calls `on_removed(entity, unit)` while the record still exists. The dispatcher then removes the grid entry and entity record.

## Update order

All matching rows run in order on the same tick. At the default settings tick 60 runs every row. Scheduled updates receive `tick` and the interval in ticks.

| When | Call order |
| --- | --- |
| Every tick | Optional `on_tick(tick)` hooks in module order |
| Every 15 ticks by default | Pneumatic → power pre-pass → mechanical → power post-pass |
| Every 30 ticks | Thermal → metallurgy → chemistry → cryogenics → electromagnetism → optics → high energy |
| Every 60 ticks | Endgame → milestones → GUI |

The first scheduled row uses `er-mechanical-update-interval`. The pre-pass publishes motor supply and generator demand. Mechanical allocation runs once, then the post-pass applies what the generator actually received. Airflow reads the previous shaft allocation. A new RPM value may take another sample to reach a furnace.

## Shaft ports

[mechanical.lua](../../mod/scripts/mechanical.lua) rotates the local offsets and directions in `ENTITY_SPECS` with [grid.lua](../../mod/scripts/util/grid.lua). A port connects when the next tile has an opposing port facing back across the same boundary. The cardinal directions use 0, 4, 8 and 12 for north, east, south and west.

![Wheel and two assemblers with their shaft sockets highlighted](../images/shaft.svg)

| North-facing entity | Local shaft ports |
| --- | --- |
| Waterwheel | West, east and south midpoints. The paddle overhang needs water and the body needs land. |
| Assembler, drill, steam engine, motor, generator, flywheel, rolling mill | West and east midpoints at offsets (−1, 0) and (1, 0) |
| Straight shaft and corner | North/south and north/east respectively |
| Junction and clutch | All four sides. An open clutch exposes no ports. Check manual state and circuit conditions. |
| Splitter | All four sides. The forward one is protected. The stored mode `priority_north` appears as `Priority Output` and rotates with the device. |
| Blower | Both tiles on each of the west, east and south edges. Air exits north. |

### Starting from rest

Connectivity and readiness are separate. A stalled assembler can conduct power while its neighbours work. The mechanical module rebuilds dirty networks, checks demand, allocates protected branches and divides available RPM among ready loads. A positive `er-rpm-cap` limits individual allocations.

- Check the circuit state first. A machine with a blocked output or missing ingredients yields its share.
- At zero RPM, `disabled_by_script` stops progress while inserters can still load the input. A working-status check alone would keep the machine stalled. Inspect the recipe, an existing craft, input stock and output space. For drills check the mining target or local resources and the drop destination.
- For a powered shaft machine, 60 RPM is base speed. Apply the additive speed effect `rpm / 60 - 1`. The prototype needs `allowed_effects` and an `effect_receiver` accepting local effects. Let the engine handle batches, productivity and statistics.

See the [recorded cold-start checks](VERIFICATION_REPORT.md#mechanical-and-thermal-checks) for the blocked middle assembler and the circuit-controlled clutch.

## Internal interfaces

Call these through `bus.modules`. They are Lua methods within the mod. The external interface is smaller.

| Provider | Calls and units |
| --- | --- |
| [Mechanical](../../mod/scripts/mechanical.lua) | `get_machine_rpm(unit)`, `get_network_info(unit)`, `set_external_rpm_source(unit, rpm)`, `set_generator_rpm_demand(unit, rpm)`, `get_generator_allocated_rpm(unit)` |
| [Pneumatic](../../mod/scripts/pneumatic.lua) | `get_airflow_at(surface_index, tx, ty)` samples a tile. `get_entity_airflow(entity)` returns the strongest overlap. |
| [Thermal](../../mod/scripts/thermal.lua) | `add_heat_joules(entity, joules, max_temp_override)` returns accepted joules after clamping to thermal headroom. |
| [Cryogenics](../../mod/scripts/cryogenics.lua) | `is_entity_cooled(entity)` returns a boolean and °C. Coils additionally check active cooling. |
| [Electromagnetism](../../mod/scripts/electromagnetism.lua) | `get_entity_field(entity)` and `get_entity_superconducting_field(entity)` return tesla. Use the latter for bending limits. |
| [Optics](../../mod/scripts/optics.lua) | `get_received_beam(unit)` returns watts and focus factor. |
| [High energy](../../mod/scripts/highenergy.lua) | `get_target_beam(unit)` returns MeV, current and ring ID. |
| [Endgame](../../mod/scripts/endgame.lua) and [milestones](../../mod/scripts/milestones.lua) | `start_trial(unit, tier_or_opts, duration_override)`, `abort_trial(unit)`, `trigger(force_or_name, milestone_id)` |

### Energy checks

The [conversion constants](../../mod/scripts/util/energy.lua) use 5 kW per RPM. Generating electricity and driving a motor each retain 85%, yielding 72.25% round trip. An emitter and photovoltaic receiver retain 70% and 65% respectively, yielding 45.5% before path losses. Test closed loops with a finite initial charge and disconnect outside sources.

Extra combustion heat consumes fuel. Recovered heat is limited to 35% of consumption and 450°C. A heat pump must discharge both the extracted heat and electrical work. In a regression test, block the hot outlet and check that cooling stops.

For fluids, query the active `entity.fluids_count` before indexing. A recipe switch can reduce the number of ports. Use `get_fluid(i)` and `remove_fluid(i, amount)`. Use `defines.inventory.crafter_input` and `crafter_output` for crafting inventories.

## Inspector and remote calls

A domain returns `nil` for units it does not handle. For other units, `get_inspector_data(unit)` supplies the [GUI](../../mod/scripts/gui.lua) with a table shaped like this illustrative clutch record.

```lua
return {
  title = { "entity-name.er-clutch" },
  domain = "mechanical",
  status_level = "ok",
  status_text = "Engaged",
  metrics = { { label = "Manual State", value = "Engaged" } },
  bottlenecks = {},
  actions = { { id = "toggle_clutch", caption = "Disengage Clutch" } }
}
```

Status levels are `ok`, `warn` and `error`. A nonempty action list pins the panel. Buttons route to `on_gui_action(unit, action_id, player)`. An opened entity takes precedence over hover. Selection drawings come from `get_selection_overlay(entity)`.

Use `remote.call("engineering_revolution", "get_entity_info", unit)` in scenarios. [control.lua](../../mod/control.lua) registers these methods.

| Method | Result or effect |
| --- | --- |
| `get_loaded_modules()` | Loaded names in dispatch order |
| `get_entity_info(unit)` | First matching inspector record or nil |
| `get_storage_summary()` | Schema version, entity count, mechanical network count and completed trials |
| `force_sync()` | Runs the simulation through endgame with fixed 15/30/60 tick intervals. This can change state. |
| `start_joint_trial(unit, tier)` | Starts a trial, defaulting to tier one |

[Scenario tests](../../mod/scenarios/er-tests/control.lua) · [Test setup and results](VERIFICATION_REPORT.md)
