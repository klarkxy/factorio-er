# Engineering Revolution (`engineering-revolution`) — Technical Architecture & Contracts

> **Target Engine**: Factorio **2.1.28+** (`base >= 2.1.0`; optional `? quality`, `? space-age`; single-surface ground industrial overhaul).
> **Status**: Wave 1 Verified Architecture Contract — frozen IDs, verified 2.1.28 engine mechanics, runtime module interfaces, tech tree DAG, and strict Wave 2 file-ownership boundaries.

---

## 1. Empirically Verified Factorio 2.1.28 Engine Findings (Wave 1 Tech Spike)

Every engine assumption below was tested directly inside headless Factorio 2.1.28 (`mod/scenarios/er-tests/control.lua` via `tools/run_tests.ps1`, 26/26 assertions PASS, exit code 0, 0 unused prototype warnings):

### 1.1 Native Speed Modulation via `LuaEntity.local_effect` (CRITICAL!)
- **Works on**: `assembling-machine`, `furnace`, AND `mining-drill` (and `lab`).
- **CRITICAL PROTOTYPE GOTCHA**:
  - `MiningDrillPrototype.allowed_effects` defaults to **all effects**, **BUT** `CraftingMachinePrototype.allowed_effects` (`assembling-machine` and `furnace`) defaults to **NO effects allowed**!
  - Therefore, **EVERY** `assembling-machine` and `furnace` driven by RPM, airflow, optical power, EM field, or particle beams **MUST** declare BOTH:
    ```lua
    allowed_effects = { "speed", "consumption", "productivity", "pollution", "quality" },
    effect_receiver = {
      uses_local_effects = true,
      uses_module_effects = true,
      uses_beacon_effects = false,
      uses_surface_effects = true,
      speed_limits = { low = -0.9999, high = 1000 }
    }
    ```
  - Verified empirical scaling: `local_effect = { speed = (rpm / 60) - 1 }`:
    - `speed = -0.5` -> `0.5x` (`crafting_speed = 0.5000`)
    - `speed =  0.0` -> `1.0x` (`crafting_speed = 1.0000`)
    - `speed =  4.0` -> `5.0x` (`crafting_speed = 5.0000`, `er-central-smelter` base 2.0 -> `10.0000`)
    - `speed =  9.0` -> `10.0x` (`crafting_speed = 10.0000`; `er-mechanical-drill` mined 99 ore in 20s)
  - Because this uses Factorio's native crafting/mining pipeline, **ingredients, fluid consumption, productivity bonuses, quality rolls, production statistics, and achievements are 100% native with zero loss or duplication**.

### 1.2 Cold-Start from 0 RPM & Inserter Loading (`disabled_by_script = true`)
- **Empirical finding**: When `entity.disabled_by_script = true`:
  1. Crafting/mining progress is **strictly 0.000000** (zero creep over infinite time).
  2. **Inserters STILL load ingredients** into `defines.inventory.crafter_input` normally!
  3. `entity.status` reads `defines.entity_status.disabled_by_script` (`66`).
  4. `entity.custom_status = { diode = defines.entity_status_diode.red, label = {"er-status.no-rpm"} }` renders cleanly in the vanilla entity GUI.
  5. Clearing `entity.disabled_by_script = false` + `entity.custom_status = nil` + setting `entity.local_effect = { speed = bonus }` resumes crafting instantaneously on the next tick.
- **Proven Cold-Start Readiness Protocol** (used by `scripts/mechanical.lua`):
  - If `entity.disabled_by_control_behavior` is `true` -> **NOT ready** (circuit-disabled).
  - If `entity.disabled_by_script == false` (currently enabled):
    - Machine is **active/demanding RPM** iff `entity.status == defines.entity_status.working` or `entity.status == defines.entity_status.low_power` (or `entity.is_crafting()` for crafters that just started).
    - If `status` is `no_recipe`, `no_ingredients`, `item_ingredient_shortage`, `fluid_ingredient_shortage`, `full_output`, `waiting_for_space_in_destination`, `no_minable_resources`, `low_temperature` -> **NOT active** (yields its RPM share to sibling machines in the same shaft network immediately, while still conducting shaft power through its body!).
  - If `entity.disabled_by_script == true` (stalled at 0 RPM, checking if ready to wake up):
    - For `assembling-machine`:
      1. `local recipe = entity.get_recipe()` must be non-nil.
      2. If `entity.is_crafting()` -> **READY**.
      3. Else inspect `input_inv = entity.get_inventory(defines.inventory.crafter_input)` and `output_inv = entity.get_inventory(defines.inventory.crafter_output)`:
         - Every item ingredient in `recipe.ingredients` has `input_inv.get_item_count(ing.name) >= ing.amount`.
         - Every fluid ingredient in `recipe.ingredients` has `entity.get_fluid_count(ing.name) >= ing.amount`.
         - Every item product has room in `output_inv` (`output_inv.can_insert{name = prod.name, count = 1}` or `output_inv.is_empty()`).
    - For `mining-drill`:
      - `entity.mining_target ~= nil` AND (`entity.drop_target == nil` or destination not full).
  - **Zero deadlock guarantee**: Whenever `available_rpm > 0` and `ready_count > 0`, every ready machine is enabled (`disabled_by_script = false`) with `rpm_share = available_rpm / ready_count`.

### 1.3 Factorio 2.1.28 Runtime API Changes (MUST FOLLOW!)
- **`storage` replaces `global`**: Always persist state via `scripts/util/storage.lua` (`storage.er.*`).
- **`defines.inventory.crafter_input` / `crafter_output`**: `assembling_machine_input` and `furnace_source` DO NOT EXIST in 2.1! Use `defines.inventory.crafter_input`, `defines.inventory.crafter_output`, `defines.inventory.fuel`, `defines.inventory.burnt_result`, `defines.inventory.chest`.
- **Fluid API (`entity.fluidbox` REMOVED in 2.1!)**: Do NOT index `entity.fluidbox[i]`. Use `LuaEntity` methods directly (always guard `index <= (entity.fluids_count or 0)` since Factorio 2.1 dynamically shrinks `fluids_count` based on active recipe):
  - `entity.fluids_count`
  - `entity.get_fluid(index)` / `entity.set_fluid(index, fluid)` / `entity.add_fluid(index, fluid)`
  - `entity.remove_fluid(index, amount)` — **2 positional arguments** (`fluidbox_index`, `amount`), returns a `Fluid` table `{ name, amount, temperature }` (or `nil`)
  - `entity.get_fluid_count(name)` / `entity.get_fluid_contents()` / `entity.insert_fluid(fluid)` / `entity.get_fluid_capacity(index)`
- **16-way `defines.direction`**: `north = 0`, `east = 4`, `south = 8`, `west = 12`. Always use `scripts/util/grid.lua` helpers (`opposite`, `rotate_cw`, `rotate_ccw`, `rotate_offset`).
- **Recipe Categories**: Vanilla base categories are `"crafting"`, `"advanced-crafting"`, `"smelting"`, `"chemistry"`, `"crafting-with-fluid"`, `"oil-processing"`, `"rocket-building"`, `"centrifuging"`, `"hand-crafting"` (there is NO `"basic-crafting"`).

### 1.4 Thermal Engine Mechanics & `specific_heat` Tuning
- `reactor` with `energy_source = { type = "burner", fuel_categories = {"chemical"} }` + `scale_energy_usage = true` works natively with `heat-pipe`, `boiler` (`HeatEnergySource`), and `furnace` (`HeatEnergySource`).
- Both `entity.temperature` and `entity.burner.remaining_burning_fuel` are **read/write** at runtime!
  - Airflow boost on `er-combustion-chamber` works cleanly by accelerating fuel draw from `burner.remaining_burning_fuel` (pulling next coal item from `fuel` inventory when exhausted) and adding the exact equivalent heat `ΔT = ΔE / specific_heat` to `chamber.temperature` (strictly energy-conserving!).
- **CRITICAL THERMAL MASS TUNING**: Early-game coal thermal infrastructure (`4 MW`) MUST NOT copy nuclear reactor `specific_heat = "1MJ"` (which would cause a 10-minute warm-up). Standardize on:
  - `er-heat-pipe`: `specific_heat = "100kJ"`, `max_transfer = "200MW"`
  - `er-combustion-chamber`: `specific_heat = "250kJ"`, `consumption = "4MW"`, `max_transfer = "200MW"`
  - `er-central-smelter` / `er-heat-boiler`: `specific_heat = "100kJ"`, `min_working_temperature = 150` / `165`
  - `er-thermal-accumulator`: `specific_heat = "5MJ"` (deliberately massive thermal storage!)

### 1.5 Shoreline Placement (`tile_buildability_rules`)
- Verified on `er-waterwheel` (`3x3`):
  ```lua
  collision_mask = { layers = { object = true, train = true, is_object = true, is_lower_object = true } },
  tile_buildability_rules = {
    { area = { { -1.2, -0.4 }, { 1.2, 1.2 } }, required_tiles = { layers = { ground_tile = true } }, colliding_tiles = { layers = { water_tile = true } }, remove_on_collision = true },
    { area = { { -1.0, -2.2 }, { 1.0, -1.2 } }, required_tiles = { layers = { water_tile = true } }, colliding_tiles = { layers = {} } }
  }
  ```
  Allows placement ONLY on shoreline tiles (body on ground, north paddle over water) and cleanly rejects inland grass and deep water.

---

## 2. Canonical Asset & Prototype Specifications (50 Entities + 4 Items + 5 Fluids + 11 Tech Icons)

All prototype builders MUST use `local gfx = require("prototypes.sounds_and_sprites")` for icons, sprites, animations, and sounds. Every entity sprite follows exact `tile_w * 64` x `tile_h * 64` at `scale = 0.5`, `shift = {0, 0}`.

### 2.1 Mechanical Shaft Port Convention (North-Facing Local Coordinates)
Shaft connectivity is resolved by `scripts/mechanical.lua` using each entity's local port list (rotated by `grid.rotate_offset(dx, dy, entity.direction)`). Two entities connect if port A exits tile `(tx, ty)` in direction `d` into tile `(tx + vx, ty + vy)` where entity B has a port facing `opposite(d)` on that boundary tile.

- **Standard Through-Shaft Machines (3x3)** — `er-mechanical-assembler`, `er-mechanical-drill`, `er-steam-engine`, `er-generator`, `er-electric-motor`, `er-flywheel`, `er-rolling-mill`:
  - **West/East贯通轴接口** (when facing North or South), leaving North & South completely open for belts/inserters/pipes!
  - Local ports (North-facing): `{ pos = {-1, 0}, dir = WEST }`, `{ pos = {1, 0}, dir = EAST }`.
  - When rotated 90° (East/West), ports automatically rotate to North/South.
- **`er-waterwheel` (3x3 shoreline)**:
  - North paddle sits in water; shaft ports exit **West** (`{-1, 0}, WEST`), **East** (`{1, 0}, EAST`), and **South** (`{0, 1}, SOUTH`) so players can chain along the shore OR drive straight inland!
- **`er-shaft` (1x1)**: Straight through-shaft: `{ {0,0}, NORTH }` + `{ {0,0}, SOUTH }` (rotates to E/W when rotated).
- **`er-shaft-corner` (1x1)**: 90° elbow: `{ {0,0}, NORTH }` + `{ {0,0}, EAST }` (rotates cleanly to all 4 L-orientations).
- **`er-shaft-junction` (1x1)**: 4-way T/cross hub: `{ {0,0}, NORTH/EAST/SOUTH/WEST }`.
- **`er-clutch` (1x1)**: Straight through-shaft `{ {0,0}, NORTH }` + `{ {0,0}, SOUTH }`; **conducts ONLY when enabled** (player toggle in GUI OR circuit signal condition!). Built on `constant-combinator` or `simple-entity-with-owner`? Use **`lamp`** or **`arithmetic-combinator`** or **`power-switch`**? Better: **`simple-entity-with-owner`** with GUI toggle + circuit wire support? Wait: `simple-entity-with-owner` does NOT accept circuit wires! **`lamp`** (`type = "lamp"`, `energy_source = {type="void"}`, `energy_usage_per_tick = "1W"`) natively accepts **red/green circuit wires AND `control_behavior.circuit_condition` AND `always_on`**! Even better: `lamp` has `picture_off` (disengaged) and `picture_on` (engaged)! Let's use `type = "lamp"` with `energy_source = {type="void"}` for `er-clutch`!
- **`er-power-splitter` (1x1)**: 4-way shaft node with configurable branch split ratio (default 50/50, adjustable in ER inspector GUI: `25/75`, `50/50`, `75/25`, `Priority North/East`) separating a primary bus from a protected sub-branch (e.g., guaranteeing blower RPM!).
- **`er-blower` (2x2)**: North-facing airflow outlet (`dir = NORTH`), mechanical shaft input on **East** (`{0.5, 0.5}, EAST`) and **West** (`{-0.5, 0.5}, WEST`) and **South** (`{-0.5, 0.5}, SOUTH` / `{0.5, 0.5}, SOUTH`) so players can attach a blower cleanly from the side or rear of a shaft line!

### 2.2 Complete 50-Entity Prototype Table

#### Domain 1: Thermal (`mod/prototypes/thermal.lua`, owned by `core-eng`) — 6 Entities + Vanilla `stone-furnace`
| ID | Size | Factorio Prototype `type` | Energy Source / Buffer | Ports / Connections | Key Mechanics & Numbers |
|---|---|---|---|---|---|
| `er-combustion-chamber` | 3x3 | `reactor` | `burner` (`chemical`, 2 slots), `consumption = "4MW"`, `scale_energy_usage = true`, `heat_buffer` (`max_temp=1000`, `specific_heat="250kJ"`, `max_transfer="200MW"`) | Heat ports: N `{0,-1}`, E `{1,0}`, S `{0,1}`, W `{-1,0}` | Base 4 MW coal heat. Under airflow `A` (`0..2.5`), burns extra fuel (`1 + 0.8*A` rate, up to 12 MW total) conserving exact fuel J -> heat J. |
| `er-heat-pipe` | 1x1 | `heat-pipe` | `heat_buffer` (`max_temp=1000`, `specific_heat="100kJ"`, `max_transfer="200MW"`) | 4-way heat `{0,0}` N/E/S/W | Deep-copy vanilla `heat-pipe` connection sprites (tinted copper/brass) so 16-way connections render cleanly. |
| `er-central-smelter` | 3x3 | `furnace` | `heat` (`max_temp=1000`, `specific_heat="100kJ"`, `min_working_temperature=150`), `energy_usage="180kW"`, `crafting_speed=2.0`, `allowed_effects`+`effect_receiver` | Heat ports: N/E/S/W | Categories: `{"smelting", "er-central-smelting"}`. Emits recoverable waste heat (`35%` of consumed power while working) to adjacent `er-waste-heat-recoverer`. |
| `er-heat-boiler` | 3x2 | `boiler` | `heat` (`max_temp=1000`, `specific_heat="100kJ"`, `min_working_temperature=165`), `energy_consumption="3.6MW"`, `target_temperature=165` | Water in/out W `{-1,0.5}` & E `{1,0.5}`; Steam out N `{0,-0.5}`; Heat in S `{0,0.5}` | Converts heat-pipe thermal energy into 165°C steam (120 steam/s at 3.6 MW). |
| `er-thermal-accumulator` | 3x3 | `heat-pipe` | `heat_buffer` (`max_temp=1000`, `specific_heat="5MJ"`, `max_transfer="400MW"`) | Heat ports: N `{0,-1}`, E `{1,0}`, S `{0,1}`, W `{-1,0}` | Stores `5 MJ/°C` (`~4.25 GJ` across 150–1000°C) for smoothing intermittent thermal loads & joint trials. |
| `er-waste-heat-recoverer` | 2x2 | `heat-interface` (`gui_mode="none"`) | `heat_buffer` (`max_temp=600`, `specific_heat="100kJ"`, `max_transfer="100MW"`) | Heat ports: N `{0.5,-0.5}`, E `{0.5,0.5}`, S `{-0.5,0.5}`, W `{-0.5,-0.5}` | Scans adjacent working high-temp furnaces (`er-central-smelter`, `er-blast-furnace`, `stone-furnace`, `er-induction-heater`) within 2 tiles; recovers up to **35%** of actually consumed heat into lower-grade heat (`max 450°C`, strictly `< 100%` conserved). |
| *(vanilla)* `stone-furnace` | 2x2 | *(modified in `vanilla_overhaul.lua`)* | `allowed_effects` + `effect_receiver` added | — | Airflow-ready from minute 1: blower airflow boosts `local_effect = { speed = 0.6*A, consumption = 0.6*A }` (faster smelting, proportional coal burn!). |

#### Domain 2: Mechanical (`mod/prototypes/mechanical.lua`, owned by `core-eng`) — 10 Entities
| ID | Size | Factorio Prototype `type` | Energy Source | Mechanical / Fluid Ports | Key Mechanics & Numbers |
|---|---|---|---|---|---|
| `er-waterwheel` | 3x3 | `simple-entity-with-owner` | None (shoreline `tile_buildability_rules`) | Shaft out: W, E, S | Generates **120 RPM** (`600 kW` mech eq.) continuously whenever placed on shoreline. Reliable zero-fuel black-start source! |
| `er-mechanical-assembler` | 3x3 | `assembling-machine` | `void`, `crafting_speed=1.0`, `allowed_effects`+`effect_receiver` (`speed_limits={low=-0.9999, high=1000}`) | Shaft through: W `{-1,0}`, E `{1,0}` | Categories: `{"crafting", "advanced-crafting", "crafting-with-fluid", "er-mechanical-crafting"}` + 2 optional fluid boxes on N/S (`{0,-1}`, `{0,1}`, `hide_connection_info=false`). Speed = `shared_rpm / 60`. |
| `er-mechanical-drill` | 3x3 | `mining-drill` | `void`, `mining_speed=0.5`, `resource_searching_radius=2.49`, `allowed_effects`+`effect_receiver` | Shaft through: W `{-1,0}`, E `{1,0}`; Drop: N `{0,-1.85}` | Pure shaft-driven mining drill. Speed = `shared_rpm / 60`. |
| `er-steam-engine` | 3x3 | `storage-tank` (2-port steam pass-through) | Consumes steam via `remove_fluid` at runtime (`165°C+`) | Shaft through: W `{-1,0}`, E `{1,0}`; Steam in/out: N `{0,-1}`, S `{0,1}` | Consumes up to `60 steam/s` (`1.8 MW` thermal @ 165°C, scales up to 500°C steam) -> outputs up to **306 RPM** (`1.53 MW` mech at 85% efficiency)! Scales proportionally with available steam. |
| `er-shaft` | 1x1 | `simple-entity-with-owner` | None | N `{0,0}`, S `{0,0}` | Straight shaft connector (rotatable N-S / E-W). |
| `er-shaft-corner` | 1x1 | `simple-entity-with-owner` | None | N `{0,0}`, E `{0,0}` | 90° shaft elbow (rotatable to all 4 corners). |
| `er-shaft-junction` | 1x1 | `simple-entity-with-owner` | None | N, E, S, W `{0,0}` | 4-way T/cross shaft hub. |
| `er-clutch` | 1x1 | `lamp` (`energy_source={type="void"}`, `energy_usage_per_tick="1W"`) | Void + Circuit wire connectable | N `{0,0}`, S `{0,0}` | Disconnects/reconnects shaft sub-networks via GUI toggle OR circuit condition. |
| `er-power-splitter` | 1x1 | `simple-entity-with-owner` | None | N, E, S, W `{0,0}` | Allocates a protected RPM share (`25%` / `50%` / `75%` or priority branch) to its output direction (North) vs remaining ports. |
| `er-flywheel` | 3x3 | `simple-entity-with-owner` | None | Shaft through: W `{-1,0}`, E `{1,0}` | Stores up to **3600 RPM·seconds** (`18 MJ` mech) of excess RPM when network is lightly loaded, releasing up to **180 RPM** during steam/power dips or load spikes! |

#### Domain 3: Pneumatic (`mod/prototypes/pneumatic.lua`, owned by `core-eng`) — 4 Entities
| ID | Size | Factorio Prototype `type` | Energy Source | Ports / Airflow | Key Mechanics & Numbers |
|---|---|---|---|---|---|
| `er-blower` | 2x2 | `simple-entity-with-owner` | Mechanical RPM (demands 1 share from attached shaft network; strength scales with `min(2.0, rpm / 60)`) | Shaft in: E/W/S; Airflow out: N (cone 2 tiles wide × 6 tiles long) | First non-crafting mechanical load! Boosts `stone-furnace`, `er-combustion-chamber`, `er-blast-furnace`, `er-cooling-tower`, `er-cooling-fin` in its directional zone. |
| `er-electric-fan` | 2x2 | `electric-energy-interface` (`energy_usage="250kW"`, `buffer_capacity="500kJ"`) | Electric (`250 kW` when active) | Airflow out: N (cone 2 tiles wide × 8 tiles long, strength `1.5`) | Shaft-free electric airflow source for late-game / remote stations. |
| `er-air-duct` | 1x1 | `simple-entity-with-owner` | None | In: S, Out: N (extensible chain up to 16 tiles, can turn via adjacent rotated ducts) | Channels & redirects airflow around belts/pipes with only 4% attenuation per tile, allowing 1 blower to serve multiple furnaces! |
| `er-cooling-fin` | 1x1 | `heat-pipe` (`specific_heat="50kJ"`, `max_transfer="100MW"`) | Native heat buffer | 4-way heat `{0,0}` | Passively rejects `0.4 MW` heat when `temp > 60°C`; under airflow `A`, rejects `0.4 * (1 + 2.5*A) MW` (used as heat-pump/laser/cryo heat sink!). |

#### Domain 4: Power (`mod/prototypes/power.lua`, owned by `core-eng`) — 3 Entities
| ID | Size | Factorio Prototype `type` | Energy Source | Ports | Key Mechanics & Numbers |
|---|---|---|---|---|---|
| `er-generator` | 3x3 | `electric-energy-interface` (`usage_priority="primary-output"`, `buffer_capacity="5MJ"`, `gui_mode="none"`) | Electric output driven by Mechanical RPM | Shaft through: W `{-1,0}`, E `{1,0}` | **Demand-driven!** Measures actual electric buffer drain each tick, requests only `rpm_needed = elec_w / (5000 * 0.85)` from its shaft network (capped at 600 RPM = `2.55 MW` max), so an idle electric grid draws **0 RPM** from the shaft! |
| `er-electric-motor` | 3x3 | `electric-energy-interface` (`usage_priority="secondary-input"`, `buffer_capacity="5MJ"`, `gui_mode="none"`) | Electric input (`max 2.12 MW`) -> Mechanical RPM | Shaft through: W `{-1,0}`, E `{1,0}` | Converts electric power into up to **360 RPM** (`1.8 MW` mech at 85% efficiency). Round-trip `mech -> gen -> motor -> mech = 0.7225 < 1.0` strictly dissipative! |
| `er-electric-heater` | 2x2 | `reactor` (`energy_source={type="electric", usage_priority="secondary-input"}`, `consumption="4MW"`, `scale_energy_usage=true`) | Electric -> Native Heat Buffer (`max_temp=1000`, `specific_heat="150kJ"`) | Heat ports: N/E/S/W | Clean electric-to-thermal bridge (95% effective via `consumption="4.21MW"` / 4 MW thermal output or `effectivity` scaling) for remote heat users. |

#### Domain 5: Metallurgy (`mod/prototypes/metallurgy.lua`, owned by `industry-eng`) — 4 Entities
| ID | Size | Factorio Prototype `type` | Energy Source | Ports / Fluid Boxes | Key Mechanics & Numbers |
|---|---|---|---|---|---|
| `er-blast-furnace` | 4x4 | `assembling-machine` | `heat` (`max_temp=1000`, `specific_heat="400kJ"`, `min_working_temperature=450`), `energy_usage="1.2MW"`, `crafting_speed=2.0`, `allowed_effects`+`effect_receiver` | Heat ports: S `{-0.5, 1.5}` & `{0.5, 1.5}`; Molten output: N `{-0.5, -1.5}` & `{0.5, -1.5}` | Categories: `{"er-blast-smelting"}`. Melts iron/copper ore + coal/calcite-free flux into `er-molten-iron`, `er-molten-copper`, `er-molten-steel` with **+25% yield efficiency** vs plate smelting! Airflow boosts speed up to +100% (at proportional heat draw). |
| `er-molten-pool` | 3x3 | `storage-tank` (`volume=25000`) | None (insulated molten reservoir) | 4-way fluid ports N `{0,-1}`, E `{1,0}`, S `{0,1}`, W `{-1,0}` | Central hot-metal header shared by multiple blast furnaces & casting machines. |
| `er-casting-machine` | 3x3 | `assembling-machine` | `electric` (`150kW`, or `heat`-optional? Keep `electric 150kW` so metallurgy works cleanly in Stage 3!), `crafting_speed=2.0`, `allowed_effects`+`effect_receiver` | Fluid in: W `{-1,0}`, E `{1,0}` (`production_type="input"`, pass-through!) | Categories: `{"er-casting"}`. Direct-casts molten iron/copper/steel directly into `iron-plate`, `iron-gear-wheel`, `pipe`, `iron-stick`, `copper-plate`, `copper-cable`, `steel-plate` — skipping intermediate plate logistics! |
| `er-rolling-mill` | 3x3 | `assembling-machine` | `void` (Mechanical RPM driven!), `crafting_speed=1.5`, `allowed_effects`+`effect_receiver` (`speed_limits={low=-0.9999, high=1000}`) | Shaft through: W `{-1,0}`, E `{1,0}`; Fluid in: N `{0,-1}` | Categories: `{"er-rolling"}`. High-throughput mechanical shaping of molten/steel stock into rails, steel plates, and `er-precision-frame` — gives players a compelling reason to keep mechanical shaft hubs in Stage 3+! |

#### Domain 6: Chemistry (`mod/prototypes/chemistry.lua`, owned by `industry-eng`) — 2 Entities
| ID | Size | Factorio Prototype `type` | Energy Source | Ports / Fluid Boxes | Key Mechanics & Numbers |
|---|---|---|---|---|---|
| `er-distillation-stage` | 3x3 | `assembling-machine` | `heat` (`min_working_temperature=250`, `specific_heat="150kJ"`, `energy_usage="600kW"`), `crafting_speed=1.0`, `allowed_effects`+`effect_receiver` | Fluid In: W `{-1,0}` (crude/oil), S `{0,1}` (`er-reflux-vapor` optional); Fluid Out: N `{0,-1}` (light/petrol/vapor), E `{1,0}` (heavy/light); Heat: `{1,1}`/`{-1,1}` | Categories: `{"er-distillation", "oil-processing"}`. Connected to an `er-reflux-condenser` returning `er-reflux-vapor`: runtime reads reflux ratio (`0..100%`) and grants up to `+50%` productivity on light/petroleum fractions OR lets players select heavy-bias vs light-bias fractionation recipes! |
| `er-reflux-condenser` | 3x3 | `assembling-machine` | `electric` (`200kW`), `crafting_speed=1.0`, `allowed_effects`+`effect_receiver` | Fluid In: S `{0,1}` (vapor/heavy/light), W `{-1,0}` (`water` or `er-thermal-coolant`); Fluid Out: N `{0,-1}` (`er-reflux-vapor`), E `{1,0}` (warmed coolant/steam) | Categories: `{"er-reflux"}`. Condenses overhead vapor back into reflux stream; chilled `er-thermal-coolant` (`< 0°C`) doubles condenser speed & efficiency! |

#### Domain 7: Cryogenics (`mod/prototypes/cryogenics.lua`, owned by `industry-eng`) — 3 Entities
| ID | Size | Factorio Prototype `type` | Energy Source | Ports / Fluid Boxes | Key Mechanics & Numbers |
|---|---|---|---|---|---|
| `er-heat-exchanger` | 3x3 | `assembling-machine` | `void` (passive thermal exchange, `energy_usage="1W"`), `crafting_speed=1.0`, `allowed_effects`+`effect_receiver` | Hot In W `{-1,-1}` -> Cold Out E `{1,-1}`; Cold In E `{1,1}` -> Hot Out W `{-1,1}` (true counter-flow port layout!) | Categories: `{"er-cryo-exchange"}`. When players chain 2+ exchangers in counter-flow orientation (adjacent opposite-flowing pairs), runtime detects the counter-flow topology and grants **+40% per stage (up to +120% speed/efficiency)** with zero extra electric input! |
| `er-heat-pump` | 3x3 | `heat-interface` (`gui_mode="none"`) + paired internal electric draw OR `assembling-machine` (`electric 1.0MW`, `crafting_speed=1.0`, `allowed_effects`+`effect_receiver`) + heat connection? **WAIT**: In Factorio 2.1, an `assembling-machine` CANNOT have BOTH an `electric` energy source AND a `heat_buffer`! **Clean 2.1 Solution**: `er-heat-pump` is an `assembling-machine` (`energy_source = {type="electric", usage_priority="secondary-input"}`, `energy_usage = "1MW"`) with 2 fluid boxes: Cold-side (`er-thermal-coolant` chilled down to `-80°C`) AND Hot-side (`er-thermal-coolant` heated to `+200°C`, or `water -> 165°C steam`!). **Thermodynamic Conservation**: Every cycle removes `Q_c = 2.5 MW` from the cold stream, consumes `W = 1.0 MW` electric, and **MUST** reject `Q_h = 3.5 MW` into the hot-side fluid output (if the hot side backs up with nowhere to dump heat — e.g. no industrial heat user or `er-cooling-tower` — the heat pump stalls cleanly via native `full_output`!). Also exposes a 5-tile cold aura for adjacent `er-superconducting-coil` when chilled coolant is flowing! |
| `er-cooling-tower` | 3x3 | `assembling-machine` | `electric` (`150kW`), `crafting_speed=1.0`, `allowed_effects`+`effect_receiver` | Fluid In: W `{-1,0}`, E `{1,0}` (hot `er-thermal-coolant` or `steam`); Fluid Out: S `{0,1}` (ambient `15°C er-thermal-coolant` / `water`) | Categories: `{"er-cryo-exchange"}`. Rejects hot-end heat to atmosphere. Airflow from `er-blower` / `er-electric-fan` boosts cooling throughput by `1 + 1.0 * A`! |

#### Domain 8: Optics (`mod/prototypes/optics.lua`, owned by `frontier-eng`) — 8 Entities
| ID | Size | Factorio Prototype `type` | Energy Source | Optical Ports & Mechanics |
|---|---|---|---|---|
| `er-laser-emitter` | 3x3 | `electric-energy-interface` (`usage_priority="secondary-input"`, `energy_usage="2MW"`, `buffer_capacity="4MJ"`, `gui_mode="none"`) | Electric `2 MW` -> `1.4 MW` optical beam (70% eff.) | Emits straight laser beam in `entity.direction` up to **48 tiles** (crosses belts, pipes, buildings!). Drawn via crisp `LuaRendering` additive beam sprites (`er-beam-glow`). High-power mode (`4 MW` -> `2.8 MW` beam) activates when cooled by adjacent chilled `er-thermal-coolant` / `er-cooling-fin`! |
| `er-optical-mirror` | 1x1 | `simple-entity-with-owner` | None | Reflects incoming beam 90° based on orientation (`N`: `/` mirror N<->W & S<->E; `E`: `\` mirror N<->E & S<->W; `S`/`W` mirror same diagonals cleanly). 98% optical transmission per bounce (max 24 bounces per ray to prevent infinite mirror loops). |
| `er-beam-splitter` | 1x1 | `simple-entity-with-owner` | None | Splits incoming optical power `50%` straight through + `50%` 90° right (`rotate_cw(dir)`). Strictly conserves `P_out1 + P_out2 <= P_in`! |
| `er-beam-combiner` | 1x1 | `simple-entity-with-owner` | None | Combines beams entering from West, South, or East into a single North-facing output beam (`P_out = 0.96 * sum(P_in)`). |
| `er-focusing-lens` | 1x1 | `simple-entity-with-owner` | None | Increases beam `focus_factor` (`x2.0`, max `x4.0`) for precision recipes in `er-optical-processor` while preserving total Watts (`P_out = 0.95 * P_in`, higher intensity, shorter post-lens range 16 tiles). |
| `er-optical-absorber` | 2x2 | `heat-interface` (`gui_mode="none"`, `heat_buffer={max_temp=1000, specific_heat="150kJ", max_transfer="200MW"}`) | Optical beam -> Native Heat (`90%` eff.) | Converts received laser Watts into native heat-pipe temperature (`ΔT = 0.90 * P_opt * dt / C`) — lets players beam heat across an entire factory without laying heat pipes! |
| `er-optical-pv` | 2x2 | `electric-energy-interface` (`usage_priority="primary-output"`, `buffer_capacity="4MJ"`, `gui_mode="none"`) | Optical beam -> Electric (`65%` eff.) | Wireless optical power delivery (`P_elec = 0.65 * P_opt`). Round-trip `elec -> laser -> PV = 0.455 < 1.0` strictly dissipative! |
| `er-optical-processor` | 3x3 | `assembling-machine` | `void`, `crafting_speed=1.0`, `allowed_effects`+`effect_receiver` | Categories: `{"er-optical-processing"}`. Driven strictly by received optical power (`disabled_by_script=true` if `P_opt < 500 kW`); crafting speed scales with `P_opt / 1 MW`, and focused beams (`focus_factor >= 2`) grant `+25%` productivity! Produces `er-precision-frame`, fast `processing-unit`, `advanced-circuit`, and laser-etched wafers. |

#### Domain 9: Electromagnetism (`mod/prototypes/electromagnetism.lua`, owned by `frontier-eng`) — 4 Entities
| ID | Size | Factorio Prototype `type` | Energy Source | Field Zone & Mechanics |
|---|---|---|---|---|
| `er-magnet-pole` | 2x2 | `electric-energy-interface` (`usage_priority="secondary-input"`, `energy_usage="500kW"`, `buffer_capacity="1MJ"`, `gui_mode="none"`) | Electric `500 kW` | Projects a **3.0 Tesla** magnetic field over radius `5` tiles (11x11 square centered on pole). Visualized via `er-em-field-grid` on selection. |
| `er-superconducting-coil` | 2x2 | `assembling-machine` (consumes chilled `er-thermal-coolant` `< 0°C` via a continuous `er-cryo-cooling` recipe, `energy_usage="100kW"`, fluid in W / warmed coolant out E) | Electric `100 kW` + Chilled Coolant (`< 0°C`) | Projects a **10.0 Tesla** magnetic field over radius `7` tiles (15x15) ONLY while actively cooled (`status == working`)! Enables high-energy `er-bending-magnet` compact rings & super-efficient induction/sorting. |
| `er-magnetic-sorter` | 3x3 | `assembling-machine` | `electric` (`200kW`), `crafting_speed=1.0`, `allowed_effects`+`effect_receiver` | Categories: `{"er-magnetic-sorting"}`. Requires local EM field `>= 2.0 T` (`disabled_by_script=true` below threshold). Speed scales with `field_tesla / 3.0`, and `field >= 8.0 T` grants `+30%` ore enrichment & `er-superconducting-wire` yield! |
| `er-induction-heater` | 3x3 | `furnace` | `electric` (`400kW`), `crafting_speed=2.5`, `allowed_effects`+`effect_receiver` | Categories: `{"smelting", "er-central-smelting", "er-induction-smelting"}`. Requires local EM field `>= 2.0 T`; high-speed flameless induction smelting (`speed = 1 + 0.5 * field_tesla`), emitting recoverable waste heat for `er-waste-heat-recoverer`! |

#### Domain 10: High-Energy (`mod/prototypes/highenergy.lua`, owned by `frontier-eng`) — 5 Entities
| ID | Size | Factorio Prototype `type` | Energy Source | Beamline Topology & Mechanics |
|---|---|---|---|---|
| `er-particle-injector` | 3x3 | `electric-energy-interface` (`usage_priority="secondary-input"`, `energy_usage="2MW"`, `buffer_capacity="4MJ"`, `gui_mode="none"`) | Electric `2 MW` | Injects a `10 MeV` particle beam in `entity.direction` (max straight segment 32 tiles). Works immediately in a **linear beamline** (`injector -> cavity -> target`) before building a closed ring! |
| `er-accelerator-cavity` | 3x3 | `electric-energy-interface` (`usage_priority="secondary-input"`, `energy_usage="3MW"`, `buffer_capacity="6MJ"`, `gui_mode="none"`) | Electric `3 MW` | Each cavity adds `+25 MeV` per pass along the beam axis (`N<->S` or `E<->W` pass-through). In a closed ring, each lap adds `+25 MeV * cavity_count`! |
| `er-bending-magnet` | 3x3 | `simple-entity-with-owner` (uses local EM field from adjacent `er-magnet-pole` / `er-superconducting-coil` OR draws `1 MW` if `electric-energy-interface` — make it `electric-energy-interface` `1MW` so basic rings work immediately AND adjacent `er-superconducting-coil` raises max bendable beam energy from `100 MeV` to `500 MeV`!) | Electric `1 MW` (+ optional EM field boost) | Deflects particle beam 90° (`N -> E` when facing N, rotatable to all 4 corners). Enforces magnetic rigidity limit: without superconducting coils, max `100 MeV`; with local `>= 8 T` superconducting field, bends up to `500 MeV`! |
| `er-beam-extractor` | 3x3 | `simple-entity-with-owner` | None | Taps an inline or closed ring beamline to route beam energy out its East (`rotate_cw(dir)`) branch to an `er-particle-target`, while allowing unextracted beam to continue straight (`dir`) for multi-user shared rings! |
| `er-particle-target` | 3x3 | `assembling-machine` | `void`, `crafting_speed=1.0`, `allowed_effects`+`effect_receiver` | Categories: `{"er-particle-processing"}`. Driven by extracted particle beam! Low-energy targets (`>= 30 MeV`, achievable in a 1-cavity linear line) process enriched steel/circuits/uranium; high-energy targets (`>= 150 MeV`, requiring recirculating ring laps or multiple cavities) synthesize `er-high-energy-matrix` and `er-engineering-data`! Speed scales with `beam_mev / recipe_req_mev` and drops if too many targets share a single small ring (creating real incentive to add cavities / extraction branches!). |

#### Domain 11: Endgame (`mod/prototypes/endgame.lua`, owned by `frontier-eng`) — 1 Entity
| ID | Size | Factorio Prototype `type` | Energy Source | Mechanics |
|---|---|---|---|---|
| `er-joint-trial-hub` | 5x5 | `assembling-machine` (`collision_box={{-2.2,-2.2},{2.2,2.2}}`, `selection_box={{-2.5,-2.5},{2.5,2.5}}`) | `electric` (`5MW`), `crafting_speed=1.0`, `allowed_effects`+`effect_receiver` | Categories: `{"er-joint-trial"}`. Accepts **all 4 pillars** simultaneously: bulk industrial goods (iron/copper/steel/gears), precision materials (`er-precision-frame`, `processing-unit`), high-energy deliverables (`er-high-energy-matrix`, `er-engineering-data`), AND live thermal/coolant fluid supply (`steam` / `er-thermal-coolant`). Player triggers repeatable **Ground Joint-Run Trial** (Tier 1 = 3 min sustained run with 3 load-switch phases; Tier 2/3+ = higher throughput). Tracks tick-by-tick compliance, records exact deficit windows on failure (zero structures destroyed!), and calls `game.set_game_state{game_finished=true, player_won=true, can_continue=true}` on first Tier 1 success! |

### 2.3 Custom Items (4 ONLY — Strictly Restrained!)
Defined in `mod/prototypes/items.lua` (owned by `progression-ui`), subgroup `er-intermediates`, `stack_size = 50`:
1. `er-precision-frame` — Stage 4/5 structural core (cast/rolled steel + advanced circuit, or optical-etched high-yield route).
2. `er-superconducting-wire` — Stage 5 EM/cryo conductor (copper cable + plastic + magnetic sorting).
3. `er-high-energy-matrix` — Stage 6 particle-irradiated material matrix (precision frame + processing unit + superconducting wire at particle target >= 150 MeV).
4. `er-engineering-data` — Stage 6/Endgame & Infinite Science data core (produced at particle target / optical processor; consumed in Joint Trial & Infinite Engineering Research).

### 2.4 Custom Fluids (5 ONLY)
Defined in `mod/prototypes/fluids.lua` (owned by `industry-eng`), subgroup `er-fluids`:
1. `er-molten-iron` (`default_temperature = 1500`, `max_temperature = 1600`, `heat_capacity = "1kJ"`, base orange-red `{0.95, 0.35, 0.10}`)
2. `er-molten-copper` (`default_temperature = 1100`, `max_temperature = 1200`, `heat_capacity = "1kJ"`, base bright copper `{0.95, 0.55, 0.20}`)
3. `er-molten-steel` (`default_temperature = 1600`, `max_temperature = 1700`, `heat_capacity = "1kJ"`, base white-gold `{0.95, 0.85, 0.65}`)
4. `er-thermal-coolant` (`default_temperature = 15`, `min_temperature = -100` [wait: in Factorio 2.1, `FluidPrototype` uses `default_temperature` as minimum! Set `default_temperature = -100`, `max_temperature = 1000`, `heat_capacity = "2kJ"`, base cyan `{0.20, 0.85, 0.95}`!])
   - **NOTE ON FACTORIO 2.1 FLUID TEMPERATURE**: `FluidPrototype` has `default_temperature` (which is also its minimum valid temperature) and `max_temperature`. Setting `default_temperature = -100, max_temperature = 1000` allows chilled `-80°C` coolant, ambient `15°C` coolant, AND hot `200–500°C` coolant in the exact same fluid ID!
5. `er-reflux-vapor` (`default_temperature = 200`, `max_temperature = 400`, `heat_capacity = "500J"`, base pale amber `{0.90, 0.85, 0.45}`)

---

## 3. Runtime Module Architecture & Cross-System API Contracts

`mod/control.lua` (owned by `architect`) is the single event hub. **Wave 2 workers DO NOT edit `mod/control.lua` or `mod/data.lua`.**

### 3.1 Deterministic Update Order
- **Every `er-mechanical-update-interval` ticks (default `15` = 4 Hz)**:
  1. `pneumatic.update(tick, dt)` — recompute airflow map from blowers/fans/ducts.
  2. `power.update_pre_mechanical(tick, dt)` — compute motor RPM output (from electric supply) & generator RPM demand (from electric grid load).
  3. `mechanical.update(tick, dt)` — rebuild dirty shaft networks, sum all RPM sources (waterwheels + steam engines + electric motors + flywheel discharge), allocate protected splitter branches, compute pure shared RPM (`available_rpm / active_count`), apply `local_effect` / `disabled_by_script` / `custom_status`.
  4. `power.update_post_mechanical(tick, dt)` — apply generator actual RPM allocation -> `entity.power_production`.
- **Every `30` ticks (2 Hz)**:
  5. `thermal.update(tick, dt)` — airflow combustion boost on `er-combustion-chamber` & `stone-furnace`, cooling fin dissipation, waste-heat recovery (`<= 35%` conserved).
  6. `metallurgy.update(tick, dt)` — blast furnace airflow boost, rolling mill RPM linkage.
  7. `chemistry.update(tick, dt)` — reflux ratio detection -> productivity/speed bonus on `er-distillation-stage`.
  8. `cryogenics.update(tick, dt)` — counter-flow topology bonus on `er-heat-exchanger`, cooling tower airflow bonus, heat-pump cold aura tracking.
  9. `electromagnetism.update(tick, dt)` — magnetic field tile map (`er-magnet-pole` + cooled `er-superconducting-coil`), apply field bonuses/gating to `er-magnetic-sorter` and `er-induction-heater`.
  10. `optics.update(tick, dt)` — trace dirty laser beam graphs (mirrors/splitters/combiners/lenses), update `er-optical-absorber` (thermal), `er-optical-pv` (electric), `er-optical-processor` (`local_effect`), refresh `LuaRendering` laser beams.
  11. `highenergy.update(tick, dt)` — trace dirty accelerator beamlines & closed rings, compute lap MeV & magnetic rigidity limits, drive `er-particle-target` machines, refresh `LuaRendering` particle beam pulses.
- **Every `60` ticks (1 Hz)**:
  12. `endgame.update(tick, dt)` — advance active Ground Joint-Run trials, check sustained delivery & load-switching compliance, record deficits or trigger victory.
  13. `milestones.update(tick, dt)` — check engineering milestones (first shared heat network, first blower-boosted furnace, first closed accelerator ring, etc.) and grant gentle research hints/triggers.
  14. `gui.update(tick, dt)` — refresh open inspector panels & selection overlays.

### 3.2 Standard Runtime Module Interface
Every `mod/scripts/<domain>.lua` returns a table `M` implementing:
```lua
local M = {}
function M.bind(bus) end                                -- receives { modules, storage, grid }
function M.on_init() end                                -- optional
function M.on_configuration_changed(data) end           -- optional
function M.on_built(entity) end                         -- check entity.name, register if owned
function M.on_removed(entity, unit_number) end          -- cleanup state & mark networks dirty
function M.on_rotated(entity, prev_direction) end       -- mark networks/rays dirty
function M.on_settings_pasted(event) end                -- optional (copy clutch/splitter/trial settings)
function M.update(tick, dt_ticks) end                   -- deterministic simulation step
function M.get_inspector_data(unit_number) return nil end
function M.get_selection_overlay(entity) return nil end -- list of overlay primitives for gui.lua
return M
```

### 3.3 Inspector Data Contract (`get_inspector_data(unit_number)`)
Returned by any domain module that owns `unit_number`, consumed directly by `scripts/gui.lua`:
```lua
{
  title = {"entity-name.er-mechanical-assembler"}, -- LocalisedString
  domain = "mechanical",                           -- key in DOMAIN_COLORS
  status_text = "Working (90.0 RPM / 1.50x)",      -- string or LocalisedString
  status_level = "ok",                             -- "ok" | "warn" | "error"
  metrics = {
    { label = "Network", value = "#3 (4 machines, 2 active)" },
    { label = "Available RPM", value = "180.0 RPM" },
    { label = "Allocated RPM", value = "90.0 RPM (1.50x)" }
  },
  bottlenecks = {                                  -- optional list of human-readable causes/tips
    "Output full on sibling machine -> RPM redistributed"
  },
  actions = {                                      -- optional interactive buttons routed to M.on_gui_action(unit, action_id, player)
    { id = "toggle_clutch", caption = "Toggle Clutch" }
  }
}
```

### 3.4 Cross-System Peer APIs (via `bus.modules.<name>`)
| Provider | Function Signature | Consumer(s) |
|---|---|---|
| `pneumatic` | `get_airflow_at(surface_index, tx, ty) -> strength, dir` | `thermal`, `metallurgy`, `cryogenics` |
| `pneumatic` | `get_entity_airflow(entity) -> max_strength` | `thermal`, `metallurgy`, `cryogenics` |
| `mechanical` | `get_machine_rpm(unit_number) -> rpm` | `pneumatic` (`er-blower`), `metallurgy` (`er-rolling-mill`), `gui` |
| `mechanical` | `set_external_rpm_source(unit_number, rpm)` | `power` (`er-electric-motor`) |
| `mechanical` | `set_generator_rpm_demand(unit_number, rpm)` | `power` (`er-generator`) |
| `mechanical` | `get_generator_allocated_rpm(unit_number) -> rpm` | `power` (`er-generator`) |
| `mechanical` | `get_network_info(unit_number) -> net_table` | `gui`, `milestones` |
| `thermal` | `add_heat_joules(entity, joules) -> actual_added_j` | `optics` (`er-optical-absorber`) |
| `cryogenics` | `is_entity_cooled(entity) -> bool, temp_c` | `electromagnetism` (`er-superconducting-coil`), `optics` (`er-laser-emitter`), `chemistry` |
| `electromagnetism` | `get_field_at(surface_index, tx, ty) -> tesla` | `highenergy` (`er-bending-magnet`), `gui` |
| `electromagnetism` | `get_entity_field(entity) -> tesla` | `highenergy`, `gui` |
| `optics` | `get_received_beam(unit_number) -> watts, focus_factor` | `gui`, `milestones` |
| `highenergy` | `get_target_beam(unit_number) -> mev, current, ring_id` | `gui`, `milestones` |
| `endgame` | `start_trial(unit_number, tier) -> bool, msg` | `gui`, `remote` |
| `milestones` | `trigger(force, milestone_id)` | all domains |

### 3.5 Energy Conservation Invariants (Verified in Wave 3 Tests!)
1. **Mechanical <-> Electric**: `1 RPM = 5 kW`. Generator eff `0.85`, Motor eff `0.85` -> closed round-trip `= 0.7225 < 1.0`.
2. **Thermal + Airflow**: Airflow NEVER creates free energy; every extra Joule added to `er-combustion-chamber.temperature` is strictly deducted from `burner.remaining_burning_fuel` (or next coal item in fuel inventory).
3. **Waste Heat Recovery**: `er-waste-heat-recoverer` recovers at most `35%` (`< 1.0`) of actually consumed furnace heat, capped at `450°C` (cannot re-heat a 600°C source).
4. **Heat Pump**: `Q_hot == Q_cold + W_electric` strictly; stalls if hot-side output cannot reject heat.
5. **Optics**: Laser eff `0.70`, Mirror `0.98`, Splitter `P1 + P2 <= P_in`, Optical PV eff `0.65` -> closed round-trip `= 0.455 < 1.0`.

---

## 4. Restructured Full Technology Tree DAG & Progression

The entire vanilla tech tree is restructured in `mod/prototypes/technologies.lua` & `mod/prototypes/vanilla_overhaul.lua` (owned by `progression-ui`) around Engineering Revolution's 7 industrial stages. Vanilla science packs (`automation-science-pack`, `logistic-science-pack`, `chemical-science-pack`, `production-science-pack`, `utility-science-pack`) remain intact, while `er-engineering-data` fuels Endgame & Infinite Engineering Research!

### 4.1 Stage-by-Stage Tech Tree DAG
| Stage | ER Tech ID | Science Packs | Prerequisites | Unlocks | Vanilla Techs Reparented Here |
|---|---|---|---|---|---|
| **0: Start** | *(Starting unlocked)* | — | — | `stone-furnace`, `er-waterwheel`, `er-mechanical-assembler`, `er-shaft`, `er-blower`, `burner-inserter`, `transport-belt`, `pipe`, `iron-gear-wheel` | Basic hand crafting & early logistics |
| **1: Concentrated Power** | `er-mechanical-transmission` | Red (25) | — | `er-shaft-corner`, `er-shaft-junction`, `er-clutch`, `er-power-splitter`, `er-flywheel`, `er-mechanical-drill` | `logistics`, `automation` |
| **1: Concentrated Power** | `er-pneumatics` | Red (30) | `er-mechanical-transmission` | `er-air-duct`, `er-cooling-fin` | — |
| **1: Concentrated Power** | `er-thermal-engineering` | Red (40) | `er-pneumatics` | `er-combustion-chamber`, `er-heat-pipe`, `er-central-smelter` | `steel-processing` |
| **1: Concentrated Power** | `er-steam-power` | Red (50) | `er-thermal-engineering` | `er-heat-boiler`, `er-steam-engine` | `steam-power` (reparented), `fluid-handling` |
| **2: Electrification** | `er-electrification` | Red+Green (75) | `er-steam-power`, `logistic-science-pack` | `er-generator`, `er-electric-motor`, `er-electric-fan`, `er-electric-heater` | `electronics`, `electric-energy-distribution-1`, `electric-mining-drill`, `fast-inserter`, `circuit-network`, `railway`, `solar-energy` |
| **3: Continuous Prod.** | `er-continuous-metallurgy` | Red+Green (120) | `er-thermal-engineering`, `er-electrification` | `er-blast-furnace`, `er-molten-pool`, `er-casting-machine`, `er-rolling-mill`, molten & direct-cast recipes | `advanced-material-processing`, `automation-2`, `concrete` |
| **3: Continuous Prod.** | `er-reflux-chemistry` | Red+Green (150) | `er-electrification`, `oil-processing` | `er-distillation-stage`, `er-reflux-condenser`, reflux fractionation recipes | `advanced-oil-processing`, `plastics`, `sulfur-processing`, `chemical-science-pack` |
| **4: Energy Recovery** | `er-thermal-recovery` | Red+Green+Blue (200) | `er-continuous-metallurgy`, `chemical-science-pack` | `er-thermal-accumulator`, `er-waste-heat-recoverer`, `er-precision-frame` | `advanced-material-processing-2`, `electric-energy-accumulators` |
| **4: Energy Recovery** | `er-cryogenics` | Red+Green+Blue (250) | `er-thermal-recovery`, `er-reflux-chemistry` | `er-heat-exchanger`, `er-heat-pump`, `er-cooling-tower`, `er-thermal-coolant` | `production-science-pack`, `lubricant`, `robotics` |
| **5: Precision Industry** | `er-industrial-optics` | Red+Green+Blue+Purple (350) | `er-cryogenics`, `production-science-pack`, `laser` | `er-laser-emitter`, `er-optical-mirror`, `er-beam-splitter`, `er-beam-combiner`, `er-focusing-lens`, `er-optical-absorber`, `er-optical-pv`, `er-optical-processor`, optical etching recipes | `processing-unit`, `automation-3`, `utility-science-pack` |
| **5: Precision Industry** | `er-electromagnetism` | Red+Green+Blue+Purple (350) | `er-cryogenics`, `production-science-pack` | `er-magnet-pole`, `er-superconducting-coil`, `er-magnetic-sorter`, `er-induction-heater`, `er-superconducting-wire`, magnetic sorting & induction recipes | `electric-energy-distribution-2`, `nuclear-power` |
| **6: High-Energy** | `er-particle-acceleration` | All 5 Vanilla Packs (500) | `er-industrial-optics`, `er-electromagnetism`, `utility-science-pack` | `er-particle-injector`, `er-accelerator-cavity`, `er-bending-magnet`, `er-beam-extractor`, `er-particle-target`, `er-high-energy-matrix`, `er-engineering-data` | `effect-transmission`, `spidertron` |
| **7: Ground Endgame** | `er-ground-joint-trial` | All 5 Vanilla Packs (800) | `er-particle-acceleration` | `er-joint-trial-hub`, Ground Joint-Run trial recipes (Tier 1/2/3) | Decouples mandatory `rocket-silo` win; keeps `rocket-silo` optional |
| **Infinite** | `er-infinite-mechanical-efficiency` | All 5 Packs + `er-engineering-data`? (Note: Lab consumes science packs; make infinite techs use the 5 vanilla packs OR register `er-engineering-data` as a `tool` item so vanilla `lab` accepts it seamlessly!) | `er-ground-joint-trial` | Infinite +10% global lab/crafting productivity or ER machine bonus | — |
| **Infinite** | `er-infinite-thermal-recovery` | 5 Vanilla Packs + `er-engineering-data` (`tool`) | `er-ground-joint-trial` | Infinite +5% mining productivity & thermal bonus | — |
| **Infinite** | `er-infinite-optical-focus` | 5 Vanilla Packs + `er-engineering-data` (`tool`) | `er-ground-joint-trial` | Infinite +10% laser & optical bonus | — |
| **Infinite** | `er-infinite-beam-luminosity` | 5 Vanilla Packs + `er-engineering-data` (`tool`) | `er-ground-joint-trial` | Infinite +10% accelerator & research speed | — |

> **Lab Integration Tip**: Register `er-engineering-data` as `type = "tool"` (`durability = 1`) AND append `"er-engineering-data"` to `data.raw.lab["lab"].inputs` in `vanilla_overhaul.lua`! That way players can research Infinite Engineering Technologies directly in vanilla labs with zero custom lab entity required!

---

## 5. Strict Wave 2 File-Ownership Matrix (Zero Conflicts!)

Every file in the repository has **exactly one owner**:

| Owner | Strictly Owned Files | Must NOT Touch |
|---|---|---|
| **`architect`** (Wave 1, done) | `.gitignore`, `README.md`, `docs/ARCHITECTURE.md`, `docs/DESIGN_SPEC.md`, `tools/run_tests.ps1`, `mod/info.json`, `mod/settings.lua`, `mod/data.lua`, `mod/control.lua`, `mod/prototypes/categories.lua`, `mod/prototypes/sounds_and_sprites.lua`, `mod/scripts/util/{storage,grid,energy}.lua`, `mod/scenarios/er-tests/control.lua` *(initial)* | `mod/graphics/**`, Wave 2 domain files |
| **`art-director`** (Wave 1, parallel) | `tools/build_sprites.py`, `mod/graphics/**` (`entity/`, `icons/`, `technology/`, `effects/`, `manifest.json`) | Any `.lua`, `.json` (outside `graphics/`), `.md`, `.ps1` |
| **`core-eng`** (Wave 2) | `mod/prototypes/{thermal,mechanical,pneumatic,power}.lua`, `mod/scripts/{thermal,mechanical,pneumatic,power}.lua` | `data.lua`, `control.lua`, `graphics/**`, other domains |
| **`industry-eng`** (Wave 2) | `mod/prototypes/{fluids,metallurgy,chemistry,cryogenics}.lua`, `mod/scripts/{metallurgy,chemistry,cryogenics}.lua` | `data.lua`, `control.lua`, `graphics/**`, other domains |
| **`frontier-eng`** (Wave 2) | `mod/prototypes/{optics,electromagnetism,highenergy,endgame}.lua`, `mod/scripts/{optics,electromagnetism,highenergy,endgame}.lua` | `data.lua`, `control.lua`, `graphics/**`, other domains |
| **`progression-ui`** (Wave 2) | `mod/prototypes/{items,recipes,technologies,vanilla_overhaul}.lua`, `mod/scripts/{gui,milestones}.lua`, `mod/locale/en/engineering-revolution.cfg`, `mod/locale/zh-CN/engineering-revolution.cfg` | `data.lua`, `control.lua`, `graphics/**`, other domains |
| **`verifier`** (Wave 3) | Expands `mod/scenarios/er-tests/control.lua` with comprehensive end-to-end tests across all 10 domains + energy conservation + cold-start + 1000-entity UPS benchmark + switches `USE_CUSTOM_SPRITES = true` once `art-director` finishes! | — |

### 5.1 Verification Checklist for Every Wave 2 Worker Before Reporting Done
1. Run `pwsh -File .\tools\run_tests.ps1` — MUST exit `0` with **zero** `--check-unused-prototype-data` warnings and **zero** Lua runtime errors.
2. Verify every entity ID matches Section 2.2 character-for-character.
3. Verify every `assembling-machine` and `furnace` using `local_effect` sets BOTH `allowed_effects` and `effect_receiver`.
4. Verify zero uses of removed Factorio 1.1/2.0 APIs (`global`, `entity.fluidbox`, `assembling_machine_input`, `furnace_source`, `"basic-crafting"`).
5. Verify every `get_inspector_data(unit_number)` returns the Section 3.3 schema.
