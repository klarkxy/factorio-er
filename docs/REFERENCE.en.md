# Troubleshooting

[Player guide](PLAYER_GUIDE.en.md) / Troubleshooting · [简体中文](REFERENCE.md)

Hover over a machine and read its status and **Next-Step Troubleshooting** on the left. Expand the symptom below. Directions assume a north-facing machine and figures use default settings unless noted.

## First machines and research

<details>
<summary>The turbine is turning but no ore comes out</summary>

Check that the drill covers ore and has a clear output. A north-facing drill accepts a shaft at the center of either side and drops ore to the north. Put a chest or belt there. [See the starting layout](PLAYER_GUIDE.en.md#first-automatic-line).

At 0 RPM, follow the shaft back to a gap or open clutch. A north-facing turbine has ports on the east, west and south. Shafts branch and turn automatically. Recheck machine ports after rotating.

</details>

<details>
<summary>Labs have cards but research stalls, or consumption exceeds production</summary>

Select research and connect a side shaft to the Unified Research Center. It runs without grid power. At default cost, belt logistics takes 10 mechanical cards and transmission another 15. Smelt 10 iron plates to unlock thermal cards in a Mechanical Assembler.

**Made / used** covers your whole team on **this surface over the last minute**. High consumption can draw down stock or use imports. If production is sufficient, check splitters and inserters on the way to this lab.

Practice technologies require production or construction, with no lab order. Legacy engineering data cards cannot replace discipline cards. [Check card unlocks](PLAYER_GUIDE.en.md#research-and-expansion).

</details>

<details>
<summary>How do I check settings after placing a blueprint?</summary>

Check the pinned target first. Click **Switch**, then hover over the new machine.

Blueprints and settings pasted between matching machines can carry clutch switches and interlocks, gearbox ratios, reflux bias and radar alerts. Local circuits and pollution can still change behavior. Blueprints leave fuel, flywheel energy and trial progress behind.

</details>

## Power and heat

<details>
<summary>Why does adding assemblers slow the whole line?</summary>

Compare shaft speed with torque supply and load. A small turbine is rated at 90 RPM and 15 N·m. One active assembler already takes 15 N·m, plus shaft friction. Simultaneous loads slow the whole rigid shaft. Stop feeding one machine and compare speeds.

**Try this at the start.** Connect a research center directly to the left of a small turbine and a north-facing drill to its right through one shaft. Limit the chest to one open slot. While research is running, empty the full chest. In the 0.1.1 base-game test on Factorio 2.1.28 the center fell from **89.52 to 49.73 RPM** as the drill resumed. Shaft length, nearby turbines and other loads change the readings.

Put a clutch at the entrance to a secondary line to protect the main one. To run both, add a drive or use a 2∶1 reduction for more torque at lower speed. Gearing costs power and a flywheel only buffers short peaks. If parallel gear paths lock up, disconnect one and check the overall ratios.

</details>

<details>
<summary>The blower runs but the chamber stays cold</summary>

Drive the blower from behind or either side. Aim the outlet at the chamber and clear a 2×6 lane. Low pipes, belts and shafts can cross it. Solid buildings and walls block air. Draft weakens with distance. Old ducts are retired.

Check fuel supply and heat demand. Draft burns fuel faster. The starter firebox still tops out at 450 °C. For steel, connect a source that can deliver 750 °C at the smelter.

</details>

<details>
<summary>Coal is back but the steam engines can’t carry the load</summary>

Trace the pipe upstream. Water enters from either side. The south heat port needs 165 °C and steam leaves to the north. At full load the boiler produces 120 steam per second. An engine is rated at 120 RPM and 80 N·m and draws up to 60 steam per second. Check any defense branches.

If the boiler cools again, reduce the smelting load on the same heat network. If fuel delivery or draft depends on the stalled shaft, use a separate turbine or feed coal by hand.

A flywheel or thermal storage block can bridge short gaps. Put a heat recoverer within 2 tiles of a working furnace. It captures up to 35% of actual heat use and tops out at 350 °C. Each furnace supplies only one recoverer.

</details>

<details>
<summary>Local production slows only when the remote mine starts</summary>

The generator draws shaft power on demand. When the remote motor takes a load the generator adds torque demand upstream. Without modules each conversion is 85% efficient, leaving 72.25% after both. Drive nearby machines directly and run poles to distant sites.

</details>

## Pollution, interlocks and defense

<details>
<summary>The clutch is set to engaged but the branch stays offline</summary>

First check the circuit condition, then the interlock. **Air quality** disconnects at 15 pollution in the clutch’s chunk and reconnects at 5 or below. **Raid reserve** listens to powered friendly radars within 64 tiles and holds for 12 seconds after the last contact. Muting chat alerts leaves the interlock active.

Keep radar power, fuel delivery and air cleaning upstream. Working mechanical drills and other machines produce dust. Power a cooling tower, supply water and stone, and select **Wet scrubbing**. It cleans only its own chunk and pauses below 2 pollution.

</details>

<details>
<summary>Steam jets miss enemies close to the wall</summary>

Aim the nozzle outward and supply steam at either rear port. Gun turrets can cover the four-tile blind spot. If the same pipe supplies engines, add a tank near the wall. Existing gun turrets accept induction magazines. Use a rocket launcher for arc pulse rockets. [See steam, ammunition and interlock layouts](DEFENSE.en.md).

</details>

<details>
<summary>The suit feels slow, especially when robots return</summary>

Open the armor grid and check power to the servo boots and coal in the backpack heat engine’s fuel slot. Robot charging and shield recovery draw from the same supply. A flywheel cell smooths short peaks. If charge keeps falling, add generation or reduce the load. [See armor loadouts](ARMOR.en.md).

</details>

## Fluids and cooling

<details>
<summary>Why is the caster waiting with metal still in the pipe?</summary>

At 750 °C a blast furnace melts four iron ore into 50 units of molten iron. A caster needs 20 units for two plates. After four plates, the remaining 10 units fall short of another batch. Two furnace batches make exactly ten plates.

Share an insulated pool between casting lines or cast gears directly from molten iron. A hot rolling mill also needs a shaft. It turns 20 units of molten steel into three steel plates.

</details>

<details>
<summary>The column runs but the inspector shows no reflux</summary>

Check that the overhead condenser is working. The distillation stage needs 165 °C heat and feed from the west. The fluid at the middle south port depends on the recipe. Light bias calls for reflux vapor. Ordinary boiler steam cannot replace it. Drain byproduct steam from the condenser too.

Read reflux status under **Stages**. Feed a compatible fraction into each downstream stage. Up to four stages count. Use **Cycle reflux** on crude distillation to favor heavy products (25%), balance the cut (50%) or favor light products (75%). Active reflux can raise productivity by up to 50%.

</details>

<details>
<summary>Which way do the four heat exchanger ports go?</summary>

Place two north-facing exchangers side by side, touching. Run the hot stream left to right along the top, and the cold stream right to left below. Leave the recipe empty for passive exchange.

![Hot fluid enters at 300°C from the upper left. Cold fluid enters at 0°C from the lower right.](images/counterflow.svg)

Keep both outlets clear and check the stage count under **Counterflow**. Up to four stages count. With the inlets shown, the cold outlet can exceed the 150°C midpoint.

</details>

<details>
<summary>The heat pump reports a full output with room on the cold side</summary>

Check the hot outlet. Both recipes use 15°C coolant and produce 20 units of −80°C coolant on the cold side.

| Input per batch | Hot output to drain |
| --- | --- |
| 40 coolant | 20 coolant at 200°C |
| 20 coolant and 160 water | 160 steam at 165°C |

Send hot coolant to a cooling tower or steam to a consumer. Separate the streams and check the return temperature. A stalled pump also stops cooling nearby machines.

</details>

## Protective trips and auto-recovery

<details>
<summary>What trips the machine and how do I restart it?</summary>

Sustained overload raises stress. A warning starts at 50%, derating at 80% and a protective trip at 100%. Remove the cause and keep support equipment running. The machine resets at 25% stress. Protective trips do not damage buildings. Beams and enemies can still do damage.

Reduce draft and draw heat from an overheated chamber. Drain a blocked heat pump outlet. Check reflux and heat input on a hot distillation stage. A fission reactor trips non-destructive SCRAM at 940 °C and auto-resumes below 910 °C once heat draw is restored; a fusion reactor quenches safely if power or ≤ −20 °C cryo coolant drops or the 320 °C return backs up; a bioreactor trips sterilization protection above 80 °C and resumes automatically below 75 °C. Check power at induction furnaces, cavities and targets, plus cooling in high fields or under high beam current. Watch recovery in the inspector or read stress on `signal-S` through a sensor bridge.

</details>

## Light, fields and beams

<details>
<summary>The laser reaches the processor but it won’t start</summary>

Check received power. The processor needs at least 500 kW. Split a 1.4 MW beam evenly twice and a branch gets less than 350 kW. Remove splitters first. A focus of 2× grants 25% productivity but cannot replace missing power; combining ≥ 2× focus with active cryogenic or airflow cooling adds a further +15% thermal-stability lithography speed bonus.

Range is 48 tiles or 16 after focusing. Each tile retains 99.5% of power, mirrors retain 98% and combiners 96%. Cooling raises output to 2.8 MW and power draw from 2 MW to 4 MW. Shut off the beam before moving mirrors to avoid burning obstructions.

</details>

<details>
<summary>The sorter stalls or the coil stays cold without producing a field</summary>

Check field strength at the sorter. Sorters and induction furnaces need at least 2 T. A standard pole supplies 3 T across 11×11 tiles. Superconducting wire also requires superconductivity research.

Power the coil and circulate subzero coolant, or cool the powered coil with a nearby working heat pump. Check the return outlet for stagnant fluid. An active coil supplies 10 T across 15×15 tiles. Sorters gain 30% productivity at 8 T or above.

</details>

<details>
<summary>The target is short of energy. When do I need a ring?</summary>

Try a straight line first. An injector supplies 10 MeV and each powered RF cavity adds 25 MeV. One cavity reaches 35 MeV for 30 MeV recipes. Six reach 160 MeV, enough for the 150 MeV high-energy matrix recipe.

Close a ring to reuse cavities. The corner arrows show bend exit directions. IN is the injector, RF marks the cavities and EXT is the north-facing extractor. The target sits outside the ring.

![Clockwise ring with injector, cavity and northward extraction along the top and a westbound cavity on the bottom](images/ring.svg)

Stuck at 100 MeV? Check the **superconducting field** at every bend. Each corner needs 8 T to raise the ring limit to 500 MeV. Stacking ordinary poles won’t help. If energy is sufficient but processing slows, check how many targets share the beam.

</details>

## Launch complex and tenders

<details>
<summary>Stages are arriving at the launch pad, so why is integration held or paused?</summary>

Check these in order. Pausing preserves completed sections.
1. **Control link.** Keep the center within 24 tiles of the pad, measured center to center, on the same team and surface. Check power and both enable conditions. The nearest available center takes priority.
2. **Stages and propellant.** Insert stages. Each takes 100 conditioned propellant through the middle port on the south, west or east side. Feed rocket fuel to the tower. Both standard and cryogenic conditioning need water.
3. **Cargo.** At 20/20, load an Orbital Telemetry Payload in the base game and check launch settings. In Space Age, check platform deliveries.

</details>

<details>
<summary>How do I collect telemetry and repeat the launch?</summary>

Before launch, select decoding or recovery at the linked control center. Make room for up to 2 incoming packages. Decoding needs clear outputs for six kinds of cards. Recovery also needs steel.

The base game’s orbital payload returns another 10 packages by cargo pod. Check the landing pad and incoming pods. Keep the next stages, propellant and payload ready. If one supply is short, check lubricant at the bay and both the water inlet and outlet at the tower.

</details>

<details>
<summary>How do mixed ingredients and modules work?</summary>

With Quality enabled, mixed hoppers support machines such as mechanical assemblers, heat and alloy smelters, lathes, crushers and stage assembly bays. Standard chemical plants, refineries, fuel slots and launch pads keep their own input rules.
- The hopper uses lower quality ingredients first. The lowest quality consumed sets the batch baseline. Quality modules can improve the result. Sort outputs as needed because hopper and output space is finite.
- Check inventory and the ground for returned hopper contents when changing recipes or mining the machine.
- Install modules in compatible machines. For a shaft generator or thermal storage block, use the inspector to insert or eject compatible modules. Fans, flywheels, lenses and pumps benefit connected equipment.

</details>

<details>
<summary>Both quotas are full. Why hasn’t the next batch started?</summary>

Read the outstanding equipment check. Each batch needs a fresh reading from your team on the signing surface. Moving old stock adds no production. Precision bids also cap overproduction, including goods made by other workshops. Use the wrench to reopen [Engineering tenders](PROJECTS.en.md) and check the targets.

</details>

<details>
<summary>Does the old trial hub still trigger victory?</summary>

No. The trial only records a result. Launch from the [Modular Heavy Launch Pad](PLAYER_GUIDE.en.md#launch-complex). In Space Age, first launch is a milestone on the way to the solar system edge. See [legacy trial supplies](TRIAL.en.md) for older saves or custom challenges with an existing hub.

</details>
