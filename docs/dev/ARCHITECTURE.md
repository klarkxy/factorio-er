# Architecture

[Developer docs](README.md) · [Prototype index](PROTOTYPES.md) · [Test commands](README.md#testing) · [Remote calls](#inspector-and-remote-calls)

Start with the ID in the [prototype index](PROTOTYPES.md). [data.lua](../../mod/data.lua) defines what Factorio can build. [control.lua](../../mod/control.lua) registers entities, orders simulation updates and exposes the scenario interface. [settings.lua](../../mod/settings.lua) separates startup, shared simulation and per-player display settings.

## Where to make a change

| Change | Source of truth | Follow-up |
| --- | --- | --- |
| Add a building | [Categories](../../mod/prototypes/categories.lua), [items](../../mod/prototypes/items.lua), domain prototype, [graphics registry](../../mod/prototypes/sounds_and_sprites.lua), [recipes](../../mod/prototypes/recipes.lua), [research](../../mod/prototypes/technologies.lua) | Check [tracking](../../mod/scripts/util/registry.lua), translations, [audit lists](../../mod/scenarios/er-tests/audit.lua) and [progression](../../mod/scenarios/er-tests/progression.lua). |
| Change the opening or victory | [Base overrides](../../mod/prototypes/vanilla_overhaul.lua), [equipment](../../mod/scripts/equipment.lua), [campaign](../../mod/scripts/campaign.lua), [launch](../../mod/scripts/endgame.lua) | Exercise [freeplay](../../tools/tests/line_check.py), the [automatic line](../../tools/tests/line/orbit.lua) and [legacy trials](../../mod/scenarios/er-tests/trial.lua). |
| Add a persistent operator choice | Domain state, [control tags](../../mod/scripts/util/controls.lua), [event routing](../../mod/scripts/util/registry.lua) | Cover new builds, blueprint overlays, ghosts, clones and settings paste. |
| Change a reading or action | Domain inspector, [translation helper](../../mod/scripts/util/inspector.lua), [panel](../../mod/scripts/ui/panel.lua) and [overlays](../../mod/scripts/ui/panel_overlays.lua) | Keep remote metric names stable. Check both [Chinese](../../mod/locale/zh-CN/) and [English](../../mod/locale/en/) including the domain-specific CFG files. |
| Change a demonstration | [Menu registry](../../mod/prototypes/menu_simulations.lua), [menu scenes](../../mod/menu-simulations/), [live Tips & Tricks](../../mod/prototypes/tips_and_tricks.lua), [sandbox](../../mod/scenarios/er-sandbox/control.lua) and [range](../../mod/scripts/defense_lab.lua) | Keep scenario-only supplies, targets and navigation in the scenario; keep bilingual [tip locales](../../mod/locale/en/er-tips.cfg) in sync. |
| Add or tune resources, worldgen or terrain tools | [Resource roster](../../mod/prototypes/resource_defs.lua), [resources](../../mod/prototypes/resources.lua), [worldgen](../../mod/prototypes/worldgen.lua), [terrain tools](../../mod/prototypes/terrain_tools.lua), [DLC guards](../../mod/data-updates.lua), [terrain runtime](../../mod/scripts/terrain.lua) | Check [worldgen locale](../../mod/locale/en/er-worldgen.cfg), [Chinese locale](../../mod/locale/zh-CN/er-worldgen.cfg), [audit lists](../../mod/scenarios/er-tests/audit.lua) and [multi-seed worldgen tests](../../mod/scenarios/er-tests/worldgen_test.lua). |
| Add or change shipping, ports, airports or flight schedules | [Transport prototypes](../../mod/prototypes/transport.lua), [transport runtime](../../mod/scripts/transport.lua), [schedule GUI](../../mod/scripts/ui/aircraft_schedule.lua), [control tags](../../mod/scripts/util/controls.lua) | Check [transport locale](../../mod/locale/en/er-transport.cfg), [Chinese locale](../../mod/locale/zh-CN/er-transport.cfg), [audit lists](../../mod/scenarios/er-tests/audit.lua) and [transport tests](../../mod/scenarios/er-tests/transport_test.lua). |
| Add or change ONI-style control elements, gauges or diagnostic UI | [Control prototypes](../../mod/prototypes/control.lua), [control runtime](../../mod/scripts/control_elements.lua), [GUI manager](../../mod/scripts/gui.lua), [6-block panel](../../mod/scripts/ui/panel.lua), [overlays](../../mod/scripts/ui/panel_overlays.lua), [control tags](../../mod/scripts/util/controls.lua) | Check [panel locale](../../mod/locale/en/er-panel.cfg), [control locale](../../mod/locale/en/er-control.cfg), [Chinese locales](../../mod/locale/zh-CN/), [standalone GUI test](../../tools/tests/gui.lua) and [control/UI tests](../../mod/scenarios/er-tests/control_ui_test.lua). |

The data stage requires every domain. It loads categories and graphics, then items, fluids, [finite resources](../../mod/prototypes/resources.lua), [Nauvis worldgen](../../mod/prototypes/worldgen.lua), [reversible terrain tools](../../mod/prototypes/terrain_tools.lua) and industrial prototypes, then recipes. [Defense](../../mod/prototypes/defense.lua), [armor](../../mod/prototypes/armor.lua) and [transport](../../mod/prototypes/transport.lua) add their own prototypes, recipes and equipment technologies, followed by [canonical cross-disciplinary technologies](../../mod/prototypes/tech_catalog.lua) ([technologies.lua](../../mod/prototypes/technologies.lua)) and [vanilla overrides](../../mod/prototypes/vanilla_overhaul.lua). [Cards](../../mod/prototypes/cards.lua) styles the 8 flat `er-card-*` discipline cards and shared-machine route badges. [Motion](../../mod/prototypes/motion.lua), [menu simulations](../../mod/prototypes/menu_simulations.lua) and [live Tips & Tricks](../../mod/prototypes/tips_and_tricks.lua) load last in `data.lua`, followed by [data-updates.lua](../../mod/data-updates.lua) to keep `cliff-explosives` locally craftable on Nauvis under Space Age, reconcile optional DLC (`? quality`, `? elevated-rails`, `? space-age`) tech/recipe overrides, and apply [vanilla_style.lua](../../mod/prototypes/vanilla_style.lua) (12 Blender 5.2 works remodels for active vanilla industrial buildings + palette harmonization for remaining small fixtures). A missing required module stops loading.

## Runtime lifecycle

The **22 modules** below follow `MODULE_NAMES` order. The dispatcher requires all of them before it calls `bind(bus)`. The bus contains `modules` by name, `module_list`, [`storage`](../../mod/scripts/util/storage.lua) and [`grid`](../../mod/scripts/util/grid.lua). Module references are rebuilt when the code loads. Persistent world state lives in `storage.er`.

| # | Module | Responsibility |
| ---: | --- | --- |
| 0 | [quality_hopper](../../mod/scripts/quality_hopper.lua) | Mixed-quality input hoppers (`? quality` only; 0-cost no-op in Base) and proxy public-facility module cleanup |
| 1 | [defense](../../mod/scripts/defense.lua) | Pollution, wet scrubbing, radar, clutch interlocks, steam turret readings and pulse effects |
| 2 | [pneumatic](../../mod/scripts/pneumatic.lua) | 4-way open blower and electric fan plumes, solid occlusion and conserved windwheel coupling |
| 3 | [thermal](../../mod/scripts/thermal.lua) | 5-tier native `HeatBuffer` cores, underground heat spans, geothermal extraction, `er-fission-reactor` neighbor bonus & `#35` non-destructive SCRAM (`≥ 940 °C` / `≤ 910 °C`), waste-heat recovery and dissipation |
| 4 | [power](../../mod/scripts/power.lua) | Motor draw, generator demand and delivered power |
| 5 | [mechanical](../../mod/scripts/mechanical.lua) | 2-stage dirty-flag BFS rigid-shaft RPM × torque solver, 16-mask auto-connecting `er-shaft`, underground spans, gearboxes, flywheels and pass-through inserter segments |
| 6 | [metallurgy](../../mod/scripts/metallurgy.lua) | Blast furnace boost, melt handling and rolling |
| 7 | [chemistry](../../mod/scripts/chemistry.lua) | Directed distillation links, reflux bias, chilled condensation, and `er-bioreactor` `25–75 °C` warm window (`2.0×` / `+25%`), cooling moderation & `> 80 °C` `#35` sterilization protection |
| 8 | [cryogenics](../../mod/scripts/cryogenics.lua) | Counterflow exchange, heat pumps, cooling towers, cooling coverage, and `er-fusion-reactor` cryogenic confinement (`≤ −20 °C`, `10 MW`) & `#35` quench protection |
| 9 | [electromagnetism](../../mod/scripts/electromagnetism.lua) | Magnetic fields and superconducting contributions |
| 10 | [optics](../../mod/scripts/optics.lua) | 8-way beam paths, focus, processing, `#37` cooled lithography (`+15%` speed when focused + cooled), heat and photovoltaic conversion |
| 11 | [highenergy](../../mod/scripts/highenergy.lua) | Beamlines, ring detection, extraction and targets |
| 12 | [control_elements](../../mod/scripts/control_elements.lua) | Physics sensor taps (`signal-R/T/C/A/W/S`), 16-angle analog dial gauges and 8 ONI-style zero-code signal relays/sequencers |
| 13 | [endgame](../../mod/scripts/endgame.lua) | Launch links, per-force flights and separate legacy [trial accounting](../../mod/scripts/util/trial_supply.lua) |
| 14 | [terrain](../../mod/scripts/terrain.lua) | Engineered rock embankments, cliff-explosives blasting and canal excavation with safety refunds |
| 15 | [transport](../../mod/scripts/transport.lua) | Waterway shipping shoreline guards, generic ports and landing-pad airports, free-flight aircraft state machine and unified schedule/interrupt controller |
| 16 | [milestones](../../mod/scripts/milestones.lua) | First occurrences by force and the handbook |
| 17 | [commissions](../../mod/scripts/commissions.lua) | Optional force jobs, production checks, records and player gauges |
| 18 | [equipment](../../mod/scripts/equipment.lua) | Freeplay starter suit + personal bot loadout, 1 Hz portable radar survey and conserved field auto-repair/fault alerts across personal armors and mobile vehicles |
| 19 | [research](../../mod/scripts/research.lua) | Unified `er-research-center` shaft-RPM inspector telemetry & on-demand 8-card laboratory flow statistics |
| 20 | [motion](../../mod/scripts/motion.lua) | Working indicators driven by sampled machine state |
| 21 | [gui](../../mod/scripts/gui.lua) | Consolidated 6-block left diagnostic panel, dynamic native right-tooltip suppression, pinning, action dispatch and selection/cursor overlays |

[Campaign setup](../../mod/scripts/campaign.lua), the registry, UI helpers and scenario scripts are outside this list. Most field equipment runs directly inside Factorio's native C++ equipment grid (`er-engineering-grid` / `er-vehicle-grid`), while `equipment.lua` executes once per 60 ticks only over active carriers equipped with `er-portable-radar-scanner` or `er-auto-repair-monitor`.

1. **New game.** Create storage, run module `on_init` hooks, run campaign setup, then rescan existing entities.
2. **Configuration change.** Migrate storage, configure the campaign, run module hooks and rescan. Rebuild launch candidates from entity positions. Recreate retained render objects where necessary. The campaign repairs the Space Age finish flag on upgrade from 0.1.0.
3. **Freeplay.** The [campaign](../../mod/scripts/campaign.lua) sets weapons, optional salvage and respawn items. The [equipment module](../../mod/scripts/equipment.lua) equips the starting suit. Wood and stone fallback recipes allow inland wind mining and separate heat generation without dismantling the crash site.
4. **Victory.** Base and Quality freeplay delegate victory to the first successful `er-launch-pad` flight. The player can continue. Space Age keeps the native ending and records the ground milestone. Sandbox and title simulations count flights without showing the victory dialog.

## Entity lifecycle and blueprints

[registry.lua](../../mod/scripts/util/registry.lua) indexes the graphics registry plus `er-steam-turret`, `er-rock-embankment`, `stone-furnace`, `steel-furnace`, `radar`, `lab` and `biolab` when available. The rescan prunes invalid or untracked records, repairs missing destruction registrations and visits all surfaces. An existing unit record suppresses duplicate registration.

- Building, robot placement, scripted build or revival and cloning register the entity, bounds and destruction token by unit number. The registry dispatches `on_built(entity)` before restoring controls. Scenario equipment needs `raise_built = true` or an equivalent raised event.
- Rotation, flipping and `script_raised_teleported` replace the old grid entry before dispatching `on_rotated`. Deleting a surface removes its grid.
- Mining, death and scripted destruction remove the grid entry and `er.entities[unit]` **before** `on_removed(entity, unit)`. Use the unit to clean up domain state. The entity may already be invalid. The object-destruction fallback checks the registration number before removing a record.

[controls.lua](../../mod/scripts/util/controls.lua) saves the `er-controls` blueprint entity tag. The payload includes the source prototype `name` and only the choices below. Restoration checks the name and accepts known values. Other blueprint tags remain intact.

| Entity | Fields |
| --- | --- |
| `er-clutch` | Boolean `enabled` and `mode` in `manual`, `air`, `alarm` |
| `er-gearbox` | `ratio` in `torque_2_1`, `speed_1_2` |
| `er-power-splitter` *(legacy)* | `ratio` in `50/50`, `25/75`, `75/25`, `priority_north` |
| `er-beam-splitter` | `mode` in `split_50_50`, `refract_45_cw`, `refract_45_ccw` |
| `er-optical-shutter` | Booleans `open` and `circuit_mode` |
| `er-distillation-stage` | `bias` in `low`, `balanced`, `high` |
| `radar` | Boolean `watch` for alerts |
| `er-airport` | `station_name`, `enabled`, `circuit_enable`, `circuit_condition`, `aircraft_limit`, `use_circuit_limit`, `limit_signal`, `priority`, `output_signals` |
| `er-sensor-bridge` | Boolean `enabled` |
| `er-analog-gauge` | `channel` (`auto`/`rpm`/`torque`/`temp`/`airflow`/`beam`/`stress`/`wire`), `min_val`, `max_val`, `custom_scale`, `signal` |
| `er-signal-filter` | `duration_ticks`, `watch_signal`, `threshold`, `output_signal`, `pass_through` |
| `er-signal-delay` | `mode` (`buffer` or `delay`), `duration_ticks`, `watch_signal`, `threshold`, `output_signal` |
| `er-signal-timer` | `on_ticks`, `off_ticks`, `output_signal`, `paused` |
| `er-pulse-counter` | `mode` (`rising_pulse`/`falling_pulse`/`dual_pulse`/`counter`), `modulo_n`, `pulse_ticks`, `watch_signal`, `count_signal`, `output_signal` |
| `er-memory-latch` | `mode` (`signal` or `wire_color`), `set_signal`, `reset_signal`, `output_signal` |
| `er-hysteresis-switch` | `polarity` (`low_on` or `high_on`), `watch_signal`, `low`, `high`, `output_signal` |
| `er-signal-selector` | `mode` (`control`/`ch_a`/`ch_b`/`priority_a`/`priority_b`), `control_signal` *(uses `1×2` `decider-combinator` so Red Channel A and Green Channel B stay isolated even on identical signal IDs)* |
| `er-step-sequencer` | `stages` (`2..8`), `stage_ticks`, `require_handshake`, `handshake_signal`, `paused` |

`on_player_setup_blueprint` maps entity indices to a writable blueprint record or stack. A new build or revived ghost restores tags after registration. A clone can read its source. **Overlaying an existing building** runs `on_blueprint_settings_pasted` without a build event. The registry checks the player's force when supplied, skips ghosts until revival, dispatches `on_flipped` when `event.mirrored` is set, refreshes position and ports on a direction change or mirror, and dispatches `on_controls_changed` whenever `entity` remains valid. Ordinary same-force settings paste uses `on_entity_settings_pasted`, then the domain paste and control-change hooks. The tag excludes inventories, fuel, flywheel energy, sensor readings, trial progress, pins and entity references.

## Update order

[control.lua](../../mod/control.lua) dispatches the following steps in order. A step with a condition runs only when that condition holds.

1. **Every tick** call module `on_tick(tick)` hooks in registration order. Defense animates pulse rings. **Endgame samples running hubs every tick** and settles each 60 distinct samples. The GUI checks pending selections every six ticks.
2. When `tick % 30 == 0`, run `defense.update(tick)` for scrub batches. Every 60 ticks the same call also handles shaft emissions, radar sweeps and interlocks.
3. When `tick % interval == 0`, run pneumatic → power pre-pass → mechanical → power post-pass. The runtime-global `er-mechanical-update-interval` defaults to 15 ticks and accepts 1–60. Airflow reads the preceding shaft allocation. Motor supply and generator demand enter the new allocation before the generator receives its share.
4. Look up `scheduled[tick % 30]` and call the matching process with `(tick, 30)`. Control elements have two slots. Other scheduled modules have one slot each.
5. When `tick % 60 == 0`, run milestones and handbook → commissions → equipment → GUI. Research statistics are read on demand.

| `tick % 30` | Scheduled module | What to observe |
| ---: | --- | --- |
| 2 | `thermal` | Furnace boost, heat generation and recovery |
| 3 | `metallurgy` | Melt production and rolling |
| 6 | `chemistry` | Reflux links and separation effects |
| 9 | `cryogenics` | Counterflow and cooling coverage |
| 12 | `electromagnetism` | Magnetic fields after cooling |
| 15, 29 | `control_elements` | Physics sensor taps and 16-angle analog dial gauges (plus 5-tick gate & cam-sequencer evaluation when active gates exist) |
| 18 | `optics` | Optical receivers and beam paths |
| 21 | `highenergy` | Accelerator rings and targets |
| 23 | `endgame` | Update local launch links and pad diagnostics |
| 25 | `motion` | Alt-mode lamps, standalone fans and tracking dishes |
| 27 | `transport` | Parked aircraft wait/interrupt evaluation and airport circuit telemetry (`active_flights` steps every tick only while >= 1 aircraft is airborne) |

A change just after a process sample can take up to 30 ticks to appear. Allow downstream offsets to pass before checking a chain. See [remote calls](#inspector-native-tooltip-boundary-and-remote-calls) for the separate `force_sync()` path.

## Shaft ports

[Mechanical ports](../../mod/scripts/mechanical.lua) rotate with the entity via [grid.lua](../../mod/scripts/util/grid.lua). Coordinates use north, east, south and west at 0, 4, 8 and 12. Adjacent tiles connect across a shared boundary only when the sockets face each other.

![Wheel and two assemblers with their shaft sockets highlighted](../images/shaft.svg)

| North-facing entity | Local shaft ports |
| --- | --- |
| Waterwheel, windmill, large windmill | West, east and south midpoints. Waterwheel needs north water overhang; windmills apply wake spacing and conserved blower wind coupling. |
| Hand crank | West and east edges across both 2×2 rows |
| Assembler, drill, combustion engine, steam engine, high-pressure turbine, motor, generator, flywheel, rolling mill, crusher-screener, precision lathe, unified research center | West and east midpoints at offsets (−1, 0) and (1, 0) |
| Auto-connecting `er-shaft` and `er-clutch` | All four sides. `er-shaft` auto-selects its 16-mask housing & phase-locked rotor; an open clutch exposes no ports. |
| `er-underground-shaft` | Surface port on north side; underground span pairs up to 6 tiles southward with facing exit. |
| `er-gearbox` | Input on north side, stepped output (`torque_2_1` or `speed_1_2`, 96% efficiency) on south side. |
| `er-mechanical-inserter`, `er-long-mechanical-inserter` | West and east pass-through `er-shaft` couplings merged into one C++ `fluid_segment_id` per contiguous row. |
| Blower | Both tiles on each of the west, east and south edges. The jet exits north. |

### Starting from rest

Through-shaft machines conduct regardless of recipe state. The mechanical module runs a 2-stage dirty-flag BFS into rigid sub-shafts and gearbox-linked components, evaluates prime-mover drive torque minus shaft/underground drag and flywheel inertia ($E = \frac{1}{2}I\omega^2$), and solves a shared rigid sub-shaft RPM with proportional overload slowdown $\alpha = \min(1, \tau_{\text{drive}}/\tau_{\text{demand}})$. A blocked output, absent recipe, ingredient shortage or circuit stop sheds that machine's torque demand without breaking conduction. A positive startup `er-rpm-cap` limits individual speeds. Zero means unlimited.

At zero RPM, `disabled_by_script` pauses a consumer with `local_effect = nil` and inserters can still deliver inputs. At very low nonzero speeds the controller accumulates work and runs short bursts at the native 2% minimum. This preserves throughput but may appear intermittent.

## Internal interfaces

Use `bus.modules` for calls within the mod. A module supplies a record only for entities it owns. Modules may share an entity, for example the cooling tower during wet scrubbing.

| Provider | Calls and units |
| --- | --- |
| Mechanical | `get_machine_rpm(unit)`, `get_shaft_state(unit)`, `get_network_info(unit)`, `set_external_source(unit, rpm0, tau)`, `set_external_rpm_source(unit, rpm)`, `set_generator_rpm_demand(unit, rpm)`, `set_dynamic_load(unit, tau)`, `get_generator_allocated_rpm(unit)` |
| Pneumatic | `get_airflow_at(surface_index, tx, ty)` samples a tile. `get_entity_airflow(entity)` / `get_airflow_at_entity(entity)` returns `(strength, blocker)`. `get_wind_coupling_boost(windmill)` returns `(torque_nm, gain_w, air)` bounded by `<= 0.525 * P_in`. |
| Thermal and defense | `thermal.add_heat_joules(entity, joules, max_temp_override)` returns accepted joules; `thermal.get_temp_tier(temp_c)` classifies `90/165/350/750/1100 °C`. `defense.on_extra_fuel(entity, joules)` meters extra combustion emissions. |
| Cryogenics | `is_entity_cooled(entity)` returns a boolean and °C. Coils also check active cooling. |
| Electromagnetism | `get_entity_field(entity)` and `get_entity_superconducting_field(entity)` return tesla. Bending uses the superconducting contribution. |
| Optics and high energy | `optics.get_received_beam(unit)` returns watts and focus. `highenergy.get_target_beam(unit)` returns MeV, current and ring ID. |
| Protection (`#35`) | `protection.step(unit, deficit, k_up, k_down, reason_key, recovery_key)` and `protection.step_unit(entity, opts)` advance the deterministic 6-state envelope (`NOMINAL` / `WARNING` / `DERATED` / `TRIPPED` / `RECOVERING` -> auto-resume at `u <= 0.25`); `protection.get_state(unit)` / `protection.get_snapshot(unit)` and `protection.format_inspector_block(unit, localised)` expose cause, recovery condition and ETA. |
| Endgame | `get_aerospace_state(unit_or_force)` for flight and control records. `start_trial`, `abort_trial` and `on_gui_action` remain available on legacy hubs. |
| Milestones | `trigger(force_or_name, id)` records the first occurrence, `is_unlocked(force_or_name, id)` reads it. `register_guide_page(page)` extends the handbook at load time. |

### Energy checks

[Conversion constants](../../mod/scripts/util/energy.lua) use 5 kW per RPM (`KAPPA = 100` W/(RPM·N·m)). Generating electricity and driving a motor each retain 85%, yielding 72.25% round trip; `er-electric-heater` converts electricity to heat at 92% (`3.68 MW / 4.00 MW`, `850 °C` max); `er-underground-heat-pipe` transfers across `<= 4` gap tiles at 92% (`8%` loss). The laser and photovoltaic receiver retain 70% and 65%, yielding 45.5% before path losses. Check loops with a finite initial charge and external sources disconnected.

Combustion boost consumes fuel. Heat recovery is limited to 35% of consumption and 350 °C. Open airflow carries zero temperature, stops at opaque solid buildings, and couples to windwheels at `<= 52.5%` (`0.75 * 0.70 < 1.0`). The heat pump rejects extracted heat plus electrical work. Block its hot outlet when checking stalls. A recipe change can alter `entity.fluids_count`. Query it before `get_fluid(i)` or `remove_fluid(i, amount)`. For crafting inventories use `defines.inventory.crafter_input` and `crafter_output`.

## Mixed-quality input hoppers and public-facility modules

### Mixed-quality input hopper (`? quality` only)

When the optional official `quality` mod is **not** active, [`modules.lua`](../../mod/prototypes/modules.lua), [`data-updates.lua`](../../mod/data-updates.lua) and [`quality_hopper.lua`](../../mod/scripts/quality_hopper.lua) spawn **zero** hopper prototypes, bind **zero** craft events and add **zero** runtime overhead.

When `quality` **is** active:

1. **Co-located filtered container.** Each non-burner solid-ingredient ER crafting machine (`er-basic-smelter`, `er-central-smelter`, `er-mechanical-assembler`, `er-precision-lathe`, `er-crusher-screener`, `er-blast-furnace`, `er-casting-machine`, `er-rolling-mill`, `er-distillation-stage`, `er-optical-processor`, `er-magnetic-sorter`, `er-induction-heater`, `er-particle-target`, etc.) receives `"no-automated-item-insertion"` (burner machines such as `er-combustion-engine`, `er-firebox`, `er-combustion-chamber` and `stone/steel-furnace` remain untouched so fuel inserters work natively) and pairs with an unselectable co-located `er-quality-hopper*` (`ContainerPrototype`, `inventory_type = "with_filters_and_bar"`, `collision_mask = { layers = {} }`, excluded from `registry.lua` `tracked`, `pneumatic.lua` occlusion and `optics.lua` obstacles).
2. **Quality-agnostic C++ insertion.** `quality_hopper.lua` allocates `3` slots per solid recipe ingredient via `hopper_inv.set_filter(slot, { name = item_name })` (`quality = nil`) and caps unused slots via `set_bar(3 * n_solid + 1)`. Auto-selecting furnaces open `5` unfiltered slots when empty and lock `3` slots to the active smeltable item while buffered. Hopper-exclusive recipe categories set `can_set_quality = false` in `data-updates.lua`, while shared categories (`crafting`, `smelting`, `chemistry`, etc.) retain `can_set_quality` for non-hopper machines and normalize to `"normal"` at runtime on hopper-managed ER machines so automated inserters and loaders feed `normal..legendary` inputs seamlessly without mixed-belt stalls.
3. **Event-driven batch deduction & quality uplift.** Recipes craftable in hopper machines set `raise_on_crafted = true` in `data-updates.lua`, exposing dynamic numeric event IDs on `LuaRecipePrototype.on_crafted_event`. On main craft completion (`event.bonus == false`) — or on the 15-tick `update_starved` wakeup scan over starved machines only (`0` steady-state `on_tick` polling!) — `quality_hopper.lua` deducts 1 craft batch **lowest quality first**, computes `base_q = min(consumed_input_qualities)`, stages a normal-equivalent batch into `crafter_input`, and rolls probabilistic uplift from `base_q` across `LuaQualityPrototype.next` / `next_probability` / `chain_probability` using `entity.effects.quality` (reusing `last_batch_base_q` on `event.bonus == true` productivity completions).
4. **Exact Factorio 2.1.28 engine boundaries.**
   - **`entity.result_quality` active-craft write boundary:** In Factorio 2.1.28 C++, writing `entity.result_quality` while `entity.is_crafting() == false` is silently ignored (reads back `nil`), and forcing `crafting_progress > 0` before C++ consumes `crafter_input` would bypass ingredient consumption. `quality_hopper.lua` therefore queues `pending_quality[unit]` on batch feed and writes `ent.result_quality` on the next tick once C++ transitions `ent.is_crafting()` to `true` (`O(1)` `next(pending_quality) == nil` fast return otherwise), cleanly overriding C++'s default `"normal"` roll without double-rolling.
   - **Manual `Ctrl+Click` fast-transfer boundary:** Because `er-quality-hopper*` has `selectable_in_game = false` so player selection and GUI clicks target the real crafting machine (`recipe_quality = "normal"`), manual `Ctrl+Click` fast-transfer directly onto the machine body follows Factorio C++'s native `"normal"` `crafter_input` slot rule, whereas all automated inserters and loaders target the footprint-matched `er-quality-hopper*` and accept mixed `normal..legendary` inputs seamlessly.
   - **Zero-loss lifecycle hygiene:** Player mining and robot deconstruction transfer 100% of hopper items (and proxy facility modules) directly into `event.buffer`; recipe changes/clears and entity destruction return or spill 100% of hopper items with zero loss and zero duplication.

### Five engineering modules and public-facility connection propagation

[`modules.lua`](../../mod/prototypes/modules.lua) defines five non-consumable industrial module assemblies unlocked by `er-industrial-modules`: `er-mod-high-speed-bearing`, `er-mod-carbide-tooling`, `er-mod-thermal-insulation`, `er-mod-catalyst-bed` and `er-mod-precision-metrology` (`+3.5%` quality / `-10%` speed when `quality` is active; `+15%` speed / `-10%` consumption fallback in pure Base). Vanilla `beacon` remains hidden with `distribution_effectivity = 0` and `uses_beacon_effects = false` across all crafting prototypes.

Public and upstream engineering facilities read installed modules via [`facility_modules.lua`](../../mod/scripts/util/facility_modules.lua) (`2` native module slots on `er-flywheel`, `er-large-windmill`, `er-blower`, `er-electric-fan`, `er-focusing-lens` and `er-heat-pump`; `2` persistent Left-Inspector proxy slots on `er-generator` and `er-thermal-accumulator`) and propagate gains **strictly along real physical connections** with 1st-Law energy conservation:

- `er-flywheel`: scales rotational kinetic capacity $E_{\max}$ and charge/discharge torque ceilings $\tau_{\max}$ along its connected shaft network (`95%` charge/discharge efficiency `< 1.0`).
- `er-large-windmill`: scales aerodynamic torque ceiling along its connected shaft network (`0` effect when shaft disconnected).
- `er-blower` / `er-electric-fan`: scales open-plume initial strength $A_0$ and plume range at matching shaft torque / electric power draw (`<= 0.525 * P_in` windwheel coupling cap preserved; occluded to `0` by solid walls).
- `er-generator`: scales $\tau_{\text{gen},\max}$ and alternator efficiency $\eta_{\text{gen}} \le 0.92 < 1.0$ (Motor $\leftrightarrow$ Generator closed-loop round-trip $\le 0.782 < 1.0$, decaying strictly to `0`).
- `er-thermal-accumulator`: `er-mod-thermal-insulation` increases effective thermal storage (`+25%` per liner, `5.0 -> 7.5 MJ/°C`) via a strict Joule-conserving auxiliary reserve charged and discharged only through connected heat pipes (`0.000 J` free heat).
- `er-focusing-lens`: `er-mod-precision-metrology` scales inline beam `focus_factor` up to `8.0×`, raising connected `er-optical-absorber` $T_{\max}(I)$ ceilings; breaking the beam drops downstream boost to `0`.
- `er-heat-pump`: scales piped `-80 °C` coolant throughput (`er-mod-high-speed-bearing` / `er-mod-thermal-insulation`) while stalling cleanly when the hot rejection pipe blocks.

## Defense and field equipment

[Defense](../../mod/scripts/defense.lua) uses the map's pollution and enemy settings. It accounts for working mechanical drills, assemblers and rolling mills in proportion to RPM. The chamber's extra burn is metered separately from its native emissions. A completed `er-wet-scrubbing` batch costs one stone and 100 water and removes up to two pollution from the tower's chunk. The tower pauses below two or when ordinary pollution is unavailable. Changing recipes releases the scrubber's pause.

A clutch's manual stop and circuit disable take precedence. Air mode opens at 15 local pollution and resets at 5 or below. Alarm mode listens to active same-force radars within 64 tiles on the same surface. A radar detects hostile units within 64 tiles and holds contact for 12 seconds. The `watch` preference enables GPS alerts with a 45-second cooldown per surface and force. The interlock works with alerts muted.

[Arsenal and equipment IDs](PROTOTYPES.md#arsenal-and-field-equipment) lead to the native ammo and equipment prototypes. Factorio handles aiming, projectiles, ammunition, charge and equipment swaps. The defense script renders the pulse impact. Only the [sandbox range](../../mod/scripts/defense_lab.lua) provides a player-operated target release.

## Launch control

[Launch links](../../mod/scripts/util/launch_links.lua) use a native 24-tile search when an endpoint is built, moved or rebuilt. The two ends keep each other's unit numbers and squared distances. Removing or moving a station detaches its edges and refreshes the affected pads. A periodic update samples nearby candidates on the same force. A powered, enabled station takes precedence over circuit-held and unpowered stations. Equal distances resolve by unit number. The inspector distinguishes coverage from assignment.

[Endgame](../../mod/scripts/endgame.lua) records the first tick and flight count per force. Launch preparation and liftoff take precedence over shortages for the following vehicle. The station accepts two downlink items per flight if there is room. Payload products use native capsule return. The [inspector](../../mod/scripts/util/launch_inspector.lua) reports the actual working state of the bay and tower.

## Joint trials

The [hub](../../mod/prototypes/endgame.lua) is a 5×5 assembling machine. [Endgame](../../mod/scripts/endgame.lua) owns the timer and results. [Trial supply](../../mod/scripts/util/trial_supply.lua) owns debits, staging and recipe switches. Tiers **1, 2 and 3** multiply item and fluid demand by **1, 2 and 4** respectively. Each tier has the same three phases, each requiring 60 successful seconds at 5 MW. There is no endurance mode.

| Phase | Tier 1 items per second | Fluids per second |
| --- | --- | --- |
| 1 · Bulk | 4 iron plates, 4 copper plates, 1 steel plate, 2 gears | None |
| 2 · Precision and heat | 1 precision frame, 1 processing unit | 30 steam, 20 coolant |
| 3 · Combined peak | 2 iron plates, 2 copper plates, 1 steel plate, 1 precision frame, 1 processing unit, 1 high-energy matrix, 1 engineering data card | 30 steam, 20 coolant |

1. Start validates the hub, tier and phase recipes. The controller stops native crafting and locks the expected normal-quality recipe. The five-second recipes provide input filters and fluid ports. The meter controls consumption.
2. Every distinct tick samples electricity including native drain. A power dip, invalid recipe or disabled state invalidates that second. Every 60 samples the meter checks the entire bill, then debits normal-quality items and the matching fluids. A partial debit is refunded. A failed second spends no materials and earns no progress. A successful one updates production statistics.
3. A success resets the consecutive shortage counter. At default duration, 15 consecutive or 30 cumulative failed seconds within one phase end the attempt. Advancing resets the phase budget. The log keeps up to 30 shortage entries.
4. Recipe changes stage returned items by quality and preserve fluid amounts and temperature. Abort, failure and completion clear the recipe and restore the previous lock and script-disable flags. Surplus remains at the hub for another run. A same-force player can collect staged items while idle. Dismantling a valid hub releases staged items to the ground.
5. Tier 1 records completion for the force. It cannot end the game or unlock the first flight. Force merges combine counts and reassign running trials. Old records preserve access to previously earned commissions.

## Inspector, native tooltip boundary and remote calls

[GUI selection](../../mod/scripts/gui.lua) uses a private player state and the [6-block consolidated left panel](../../mod/scripts/ui/panel.lua): (1) identity header with icon, name, discipline badge, `< 100%` health bar and labeled `[Pin]` / `[Switch]` / `[Configure]` / `[Close]` controls, (2) single unified non-duplicate status & root-cause badge, (3) live physics readings (`EffectReceiver.speed_limits.low = -0.98` eliminates `1e-04 (-99.99%)` across both Factoriopedia and runtime UI), (4) production, recipe, craft progress, fuel, fluid and inventory summary, (5) `er-controls` operator buttons, and (6) actionable next-step troubleshooting hints. `er-inspector-mode` supports `hover`, `open` and `off`. In hover mode a device with actions pins on acquisition. Opening a device or explicitly picking a replacement can change focus. Closing suppresses immediate reopening. The inspector revalidates the current unit, owner and action before invoking `on_gui_action(unit, action_id, player, value)`. [Selection and held-cursor drawings](../../mod/scripts/ui/panel_overlays.lua) respect `er-show-selection-overlays` and `er-overlay-range`, highlighting nearby shaft, heat, open-airflow or sensor targets only while inspecting or holding a matching item/ghost in cursor.

**Engine boundary (`GameViewSettings.show_entity_tooltip`)**: Factorio `2.1.28` exposes `player.game_view_settings.show_entity_tooltip` as an **all-or-nothing per-player boolean** (individual lines of the native right-hand hover tooltip cannot be hidden selectively). To prevent split left/right clutter (`#004`) without losing vanilla hover information:
1. In `on_selected_entity_changed`, when `er-inspector-mode ~= "off"` and `player.selected` is a tracked entity handled by the left panel, `gui.lua` saves the player's baseline `show_entity_tooltip` once in `storage.er.ui.players[index].saved_native_tooltip` and sets `player.game_view_settings.show_entity_tooltip = false`.
2. Because suppression hides the entire native tooltip for that entity, Block 1 (`< 100%` health bar) and Block 4 (active recipe, effective speed, craft progress, `products_finished`, burner fuel, fluid levels and input/output buffers) surface all displaced vanilla fields inside the left panel.
3. The instant `player.selected` becomes `nil` or moves onto an uninspected vanilla entity (ores, trees, enemies, belts, chests), or on `er-inspector-mode == "off"`, surface change, player leave/removal, entity destruction or `on_configuration_changed`, `gui.lua` immediately restores `saved_native_tooltip` (default `true`).

The GUI asks `get_inspector_data(unit, true)` for localized text, checking research and defense first. Remote inspection calls `get_inspector_data(unit)` in module order. Preserve the English labels and machine-readable values used by scenarios. A record includes `title`, `domain`, `status_level` (`ok`, `warn` or `error`), `status_text`, `metrics` with label/value pairs and optional `bottlenecks` and `actions`. A title may be a LocalisedString. A domain returns `nil` for unhandled units.

[control.lua](../../mod/control.lua) registers thirty-eight methods on `engineering_revolution`.

| Method | Contract |
| --- | --- |
| `get_loaded_modules()` | Returns names in dispatch order. |
| `get_entity_info(unit)` | Returns the first matching inspector record or `nil`. |
| `get_storage_summary()` | Returns schema, tracked counts, mechanical networks, total completed trials, total rockets launched, the player force’s ground milestone and migration history. |
| `get_aerospace_state(unit_or_force)` | Inspect an individual pad or station by unit number, or a launch record by force name. |
| `focus_inspector(player_index, unit)` | Focuses a tracked unit for a connected player on the same force and surface, subject to inspector mode. Returns a boolean. Pass `nil` to clear the old target. |
| `open_guide(player_index, page_id)` | Opens the handbook for a valid player. A missing or unknown page resolves to `home`. Returns a boolean. |
| `force_sync()` | Samples the mechanical step, unique scheduled modules, defense and endgame at the current tick. It can change state. Repeated calls at the same tick cannot create more mechanical work. |
| `sync_optics()` | Synchronously updates and rebuilds the event-driven 8-way optical beam graph at the current game tick. |
| `optics_action(unit, action_id)` | Invokes an optical GUI action (`cycle_splitter_mode`, `toggle_shutter_open`, `toggle_shutter_circuit`) on unit `unit`. |
| `get_received_beam(unit)` | Returns `(watts, focus, irradiance, max_temp_c)` received by optical receiver `unit`. |
| `trace_optics_preview(surface_index, pos, dir, kind)` | Traces projected 8-way beam segments and endangered buildings (`I >= 500 kW`) for a candidate placement. |
| `set_optics_cursor_state(player_index, pos, dir)` | Updates cursor position/direction for a player's live pre-placement optical danger preview and returns hazard count. |
| `get_optics_diagnostics()` | Returns optical dirty flag, rebuild count, active segment count, render count, hazard count and watched tile count. |
| `start_joint_trial(unit, tier_or_opts)` | Defaults to tier 1 and returns success plus a message. A table may specify `tier` and the test override `duration_override` or `phase_duration` in seconds per phase. Invalid tiers and a second start on a running hub are rejected. |
| `equip_starter_loadout(target)` | Equips `er-starter-suit` (`6×4` grid with `4×` solar panels, pre-charged `20 MJ` battery and `er-starter-roboport`) plus `10` construction robots and `10` repair packs on a player or character when the armor slot is empty. |
| `get_equipment_carrier_state(target)` | Returns `scanner` (charted radius and surveyed resource totals) and `monitor` (repaired HP and fault count) state for a player or grid-equipped vehicle carrier. |
| `set_mechanical_control(unit, opts)` | Updates `manual_engaged`, `gear_ratio_mode` (`torque_2_1` / `speed_1_2`) or `crank_until_tick` on tracked mechanical node `unit` and marks topology dirty. |
| `get_mechanical_debug(unit)` | Returns a plain snapshot table of node, sub-shaft, network and pass-through inserter-segment telemetry for tracked mechanical node `unit`. |
| `get_airflow_at(surface_index, tx, ty)` | Returns `(strength, direction)` of open-space airflow on tile `(tx, ty)`. |
| `get_airflow_at_entity(entity)` | Returns `(strength, blocking_entity)` across `entity`'s tile bounds. |
| `get_wind_coupling_boost(entity)` | Returns `(torque_boost_nm, gain_w, airflow)` for a windwheel in open airflow (`<= 0.525 * P_in`). |
| `simulate_wind_coupling(emitter, receivers)` | Evaluates live plume wind-coupling watts and emitter input watts against candidate receiver entities. |
| `get_temp_tier(temp_c)` | Returns `(tier_name, tier_index)` across the 5 canonical `90 / 165 / 350 / 750 / 1100 °C` tiers. |
| `excavate_canal(surface, position, opts)` | Excavates an unoccupied ground tile into `water-shallow` (inland millrace) or navigable `water` (adjacent to open water or on a second charge), enforcing occupied-tile and anti-self-trap flood-fill safety checks. |
| `blast_terrain(surface, position, opts)` | Destroys `er-rock-embankment` (and natural `cliff` entities unless `also_cliffs == false`) within `opts.radius` of `position`, refreshing spatial solver grids. |
| `get_aircraft_schedule(unit)` | Returns a deep copy of the unified `ScheduleRecord` + `ScheduleInterrupt` table for `er-cargo-aircraft` `unit`, or `nil`. |
| `set_aircraft_schedule(unit, schedule)` | Validates and applies a unified schedule + interrupt table to `er-cargo-aircraft` `unit`. |
| `get_aircraft_state(unit)` | Returns current flight state (`PARKED`, `TAKING_OFF`, `CRUISING`, `LANDING`), altitude, parked/target station and record index. |
| `get_airport_config(unit)` | Returns station name, manual/circuit enable state, aircraft limit, priority, reservation count and parked unit for `er-airport` `unit`. |
| `set_airport_config(unit, cfg)` | Updates `er-airport` configuration fields and refreshes circuit telemetry signals. |
| `sync_control_elements()` | Synchronously updates all tracked physics sensor bridges, 16-angle analog dial gauges, ONI logic gates and rotary cam sequencers at the current tick. |
| `get_control_element_state(unit)` | Returns a plain snapshot of sensor readings, analog gauge variation (`1..16`), gate timing/latch/deadband state or cam sequencer stage (`1..8`). |
| `set_control_element_config(unit, cfg)` | Applies `er-controls`-compatible configuration fields to a tracked control/instrumentation entity and refreshes its output immediately. |
| `control_element_action(unit, action_id)` | Invokes a zero-code left-panel operator action on a tracked control/instrumentation entity. |
| `get_player_ui_state(player_index)` | Returns inspector focus/pin state, `saved_native_tooltip`, `tooltip_suppressed`, live `show_entity_tooltip` and active selection/cursor overlay counts. |
| `set_player_inspector_mode(player_index, mode)` | Updates `er-inspector-mode` (`hover`, `open` or `off`) for a valid player from inside the owning mod context. |
| `get_protection_state(unit)` | Returns a plain snapshot of `u`, `stability_pct`, `stress_pct`, `state` (`nominal`/`warning`/`derated`/`tripped`/`recovering`), `tripped`, `derate_mult`, `trip_count`, `recovery_pct`, `eta_sec`, `reason_key` and `recovery_key`. |
| `step_protection_unit(unit, opts)` | Steps the shared deterministic protection state machine on tracked entity `unit` and returns its updated snapshot. |
| `rescan()` | Re-runs registry entity pruning and surface discovery across all active surfaces. |
| `get_hopper_state(unit)` | Returns live mixed-quality hopper inventory contents, active slot count, bar, starved flag and `last_batch_base_q` (`nil` in Base mode). |
| `get_hopper_count()` | Returns active paired mixed-quality hopper count (`0` in Base mode). |
| `install_facility_module(unit, mod_name, count, quality?)` | Installs up to `count` eligible modules into a public facility's native or 2-slot proxy module holder and returns inserted count. |
| `eject_facility_modules(unit)` | Ejects all modules from a facility's native or proxy holder (spilling safely if no player buffer is given) and returns ejected count. |
| `get_facility_modules(unit)` | Returns aggregated module effects, slot counts and per-module breakdown for facility `unit`. |

For example, a scenario can pin a newly selected device and explicitly clear the previous panel if the device has no inspector.

```lua
local api = "engineering_revolution"
local unit = target and target.valid and target.unit_number or nil
if not remote.call(api, "focus_inspector", player.index, unit) then
  remote.call(api, "focus_inspector", player.index, nil)
end
```

### Research center and handbook

[Research](../../mod/scripts/research.lua) reads the selected lab's input list and aggregates native item production statistics across qualities for **that force and surface over the last minute**. Rows appear for demanded, stocked or recently active cards. A shortage hint means the current research consumes a card faster than local production. Check stock and imports before changing the line. [Card art](../../mod/prototypes/cards.lua) preserves the underlying item IDs.

[Milestones](../../mod/scripts/milestones.lua) record first ticks by force and keep the earliest tick on merge. [The handbook](../../mod/scripts/ui/guide.lua) uses those records and researched technology to suggest the next step. Its guidance follows the [22-node prerequisite graph](PROTOTYPES.md#ground-route) with card counts from the live technology. The five reserved page IDs are `home`, `route`, `branches`, `records` and `archive`. During `bind`, pass `{id, sprite, title, diagram, build, check, technology?}` to `bus.modules.milestones.register_guide_page`. Use a unique ID. Defense and motion provide examples.

### Commissions

[Commissions](../../mod/scripts/commissions.lua) unlock after `er-electrification`. Each force can sign one optional job on a designated surface. Each of the three batches requires two production deltas and a matching operating condition. The module reads cumulative item or fluid statistics plus the pending sample. It counts item qualities and never withdraws the resulting goods. Completing commissions grants records, monitoring and planning options. Progression and victory are independent.

Normal batches allow 60 seconds. Rush allows 30 and restarts from the first batch on timeout. Strict orders allow 60 seconds, cap each output at 125% rounded down and disable carry. With no connected force members the clock pauses and the next sample resets its baseline. Mergers retain the better record per topic, prefer the destination job and reset baselines. Personal gauges retain up to 13 samples at five-second intervals. See [commission rules](../PROJECTS.en.md) and the [standalone scenario](../../tools/tests/commissions.lua).

## Working indicators

[Workshop models](../../mod/prototypes/works.lua) separate fixed frames and moving assemblies. Native crafting, mining, lab and burner animations follow actual operation. The [shaft controller](../../mod/scripts/util/shaft_motion.lua) updates the rotor phase when the shaft speed changes. A new network synchronizes all units on the first sample. At steady speed it checks independent drives and a rotating subset of handles. The engine advances frames between updates.

[Motion](../../mod/scripts/motion.lua) samples Alt-mode lamps, the separate electric fan and antenna, and the 3 powered EEI rotors (`er-particle-injector`, `er-accelerator-cavity`, `er-laser-emitter`). Speed zero retains the previous angle. Legacy glint handles are removed on configuration changes. All **93** Blender 5.2 works models (81 ER + 12 active vanilla industrial remodels) share one lighting/material pipeline. See the [art workflow](../../tools/art/README.md) for build commands.

## Scenario boundary

[Sandbox](../../mod/scenarios/er-sandbox/control.lua) uses six industrial demonstrations plus a separate defense range. The first is a wind-powered production line. The sixth launches rockets from a cold pad using two stage bays. [Menu simulations](../../mod/prototypes/menu_simulations.lua) rotate **four** live scenes: wind power, early steam, optical/metallurgy/nuclear-cryo megastructure (`sim_optics_megastructure`), and orbital launch. [Tips & Tricks](../../mod/prototypes/tips_and_tricks.lua) provides **six** minimal runnable live simulations inside Factorio's native Tips UI. Only the title launch starts with 17 parts. The cinematic test fixture has a separate 19-part start. [Full flight checks](../../tools/tests/line/orbit.lua) start with zero parts.

[Current test entry points](README.md#testing) · [Historical verification report](VERIFICATION_REPORT.md)
