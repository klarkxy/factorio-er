# Troubleshooting

[Player guide](PLAYER_GUIDE.en.md) / Troubleshooting · [简体中文](REFERENCE.md)

Hover over the machine and read its status and **What to check** in the inspector. Expand the symptom you need below. Some entries cover late-game equipment. Port directions assume north-facing machines unless noted. Figures use default settings.

## First machines and research

<details>
<summary>The waterwheel turns but the assembler beside it won’t run</summary>

Check the assembler’s allocated RPM and the shaft ports on the ground. With water to the west, face both the wheel and assemblers west. Place them in a north–south column with three tiles between centers. Selecting a solid recipe preserves orientation. Across gaps, point straight shafts north–south too. [See both shoreline layouts](PLAYER_GUIDE.en.md#quick-start-with-water-to-the-west).

Press Alt. A red bar on an assembler points to the drive or clutch. An amber dash means you should check the recipe, input, output space and circuit conditions. A starved assembler can still pass power along.

</details>

<details>
<summary>Labs have cards but research stalls, or consumption exceeds production</summary>

Select a technology and check that this lab receives every required card. Basic labs run without electricity. Make 5 iron gears to unlock red cards. Mechanical transmission costs 10 red cards. After central heating, spend 20 red cards on steam power.

**Made / used** covers your whole team on **this surface over the last minute**. High consumption can draw down stock or use imports. If production is sufficient, check splitters and inserters on the way to this lab.

For engineering data cards, research Precision engineering and select **Mechanical card production** in a Mechanical Assembler. Each batch takes one precision frame, six gears and three advanced circuits. Optical processors and particle targets can also make cards. [Plan delivery rates per minute](BALANCE.en.md).

</details>

<details>
<summary>How do I check settings after placing a blueprint?</summary>

Check which machine the inspector has pinned. To change targets, click the target button and hover briefly over the new machine.

Blueprints and settings pasted between matching machines carry the manual clutch switch and interlock mode, splitter ratio, reflux bias and radar alert switch. Circuit conditions and pollution at the new site can change the result. Blueprints leave fuel, flywheel energy and trial progress behind.

</details>

## Power and heat

<details>
<summary>Four more assemblers made no difference to output</summary>

A waterwheel gives two busy assemblers 60 RPM each or six assemblers 20 RPM each. With identical recipes and enough ingredients, the combined speed is the same. Connect another source to raise total throughput.

To free up RPM for the main line, choose **Disengage clutch** on a branch. If both lines have to run, use the power splitter’s forward **green port** for the protected branch. Use **Change split** to cycle ratios. When both sides need power, the first number in 50/50, 25/75 or 75/25 is the branch share. **Branch priority** serves it first.

</details>

<details>
<summary>The blower runs but the stone furnace barely speeds up</summary>

Check that airflow crosses the furnace. A mechanical blower covers a 2×6 strip ahead of it. Ducts can turn the flow. Each path takes up to 16 duct sections and loses 4% of the flow per section.

At airflow strength 1 the furnace gains 60% speed and burns fuel 60% faster. Clear the output and check the coal belt. A chamber boosted from its base 4 MW to its 12 MW maximum also burns more fuel and produces more pollution.

</details>

<details>
<summary>Coal is back but the steam engines can’t carry the load</summary>

Follow the steam pipe upstream. Water enters either side of the boiler. Its south heat port needs 165°C. Steam leaves to the north. At full output it supplies 120 steam per second, enough for two mechanical steam engines drawing 60 each and delivering 306 RPM apiece. Check any branches to the perimeter too.

If the boiler warms up then cools, a smelter on the same network may be taking heat as early as 150°C. Reduce that load. If coal delivery or draft depends on the stalled shaft, try a separate waterwheel for that branch.

A flywheel (3,600 RPM·s) or thermal accumulator (5 MJ/°C) can bridge short interruptions. Place a waste heat recoverer within two tiles of a working furnace. It recovers up to 35% of actual heat use, capped at 450°C. Each furnace feeds only one recoverer.

</details>

<details>
<summary>Local production slows only when the remote mine starts</summary>

A shaft-driven generator draws RPM on demand. An idle grid takes none. When the remote motor starts work, the generator takes a share. Each conversion is 85% efficient, leaving 72.25% after both. Drive nearby machines directly and run power lines to distant sites. A motor can deliver up to 360 RPM.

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

At 450°C a blast furnace melts four iron ore into 50 units of molten iron. A caster needs 20 units for two plates. After four plates, the remaining 10 units fall short of another batch. Two furnace batches make exactly ten plates.

Share an insulated pool between casting lines or cast gears directly from molten iron. A hot rolling mill also needs a shaft. It turns 20 units of molten steel into three steel plates.

</details>

<details>
<summary>The column runs but the inspector shows no reflux</summary>

Check that the overhead condenser is working. The distillation stage needs 250°C heat and feed from the west. The fluid at the middle south port depends on the recipe. Light bias calls for reflux vapor. Ordinary boiler steam cannot replace it. Drain byproduct steam from the condenser too.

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
<summary>A machine shows Protected Trip or Derated — will it take damage or explode?</summary>

Internal operating-envelope breaches **never lose HP, never explode, and never involve random wear or routine maintenance**. Dead-headed forced-draft combustion chambers, hot-blocked heat pumps, superheated unrefluxed distillation stages, uncooled high-field induction furnaces, browned-out RF accelerator cavities, and uncooled high-current 500 MeV particle targets follow a deterministic stress accumulator through **Envelope Warning** (50%–79%), **Derated** throttling (80%–99%), and **Protected Trip** (100% safe pause with zero fuel waste).

Read the exact cause and recovery remedy in the left-side inspector; adjacent Sensor Bridges emit `signal-S` (`0–100`) and Analog Gauges deflect smoothly across their 16 needle positions. Protective trips pause only the faulted core while keeping cooling towers, heat pipes, cooling fins, fans, and reflux condensers active — once heat rejection, reflux, cooling airflow, or grid power is restored, stress decays across the hysteresis band and production **resumes automatically**.

</details>

## Light, fields and beams

<details>
<summary>The laser reaches the processor but it won’t start</summary>

Check received power. The processor needs at least 500 kW. Two equal splits leave just 350 kW on one branch of a 1.4 MW beam. Remove splitters first. A focus of 2× grants 25% productivity, but a lens cannot replace lost power.

Normal range is 48 tiles. The focused beam reaches only 16. A mirror retains 98% of incident power and a combiner retains 96%. Cooling the emitter raises beam power to 2.8 MW and electrical demand from 2 MW to 4 MW.

</details>

<details>
<summary>The sorter stalls or the coil stays cold without producing a field</summary>

Check field strength at the sorter. Both sorters and induction furnaces need at least 2 T. An ordinary magnetic pole supplies 3 T across 11×11 tiles, enough to make your first superconducting wire.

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

Check **Launch Control Link** and propellant supply in the Engineering Inspector:
1. **24-tile control interlock**: A powered **Launch Control & Telemetry Center** (not held by a circuit condition) must stand within 24 tiles of the **Modular Heavy Launch Pad**. Losing control power safely holds integration with zero loss of already-assembled stages.
2. **Piped conditioned propellant**: The launch pad does not burn solid rocket fuel directly. Condition rocket fuel with water (or sub-zero coolant) in a **Propellant Umbilical Tower** and pipe **Conditioned Rocket Propellant** into the pad’s South, West, or East flange (100 propellant per stage across 20 stages).

</details>

<details>
<summary>Will mixed-quality ingredients clog machines when Quality is enabled? Where are beacons?</summary>

Mixed qualities will not clog your lines. When the official Quality mod is active, solid-ingredient non-burner Megastructures crafting, machining, and smelting machines (such as Mechanical Assemblers, Precision Lathes, Crusher-Screeners, Heat Smelters, Blast Furnaces, Rolling Mills, Distillation Stages, Laser Processors, and Magnetic/Particle stations; vanilla chemical plants, refineries, centrifuges, and burner fuel chambers keep standard Factorio input rules) accept all item qualities (`normal` through `legendary`) together without locking recipes to a single quality tier:
- Each craft consumes available ingredients **lowest quality first**. Base output quality equals the **lowest quality** consumed in that batch; installing **In-Line Precision Metrology Rigs** rolls probabilistic quality uplift starting from that batch baseline, so you can actively sort upgraded products onto high-quality branches with filtered inserters or splitters.
- Changing recipes or mining/deconstructing a machine returns 100% of buffered mixed-quality ingredients with zero loss.
- Aura beacons are completely removed. Instead of broadcasting invisible spatial bonuses, install High-Speed Ceramic Bearings, Refractory Ceramic Thermal Liners, and Precision Metrology Rigs directly into production machines or into upstream public facilities (**Inertia Flywheels, Large Wind Turbines, Blowers, Electric Fans, Shaft-Driven Generators, Thermal Storage Blocks, Optical Condenser Lenses, and Industrial Heat Pumps**) — their gains travel strictly along real shafts, open airflow plumes, heat pipes, fluid pipes, and optical beams.

</details>

<details>
<summary>Both quotas are full. Why hasn’t the next batch started?</summary>

Read the outstanding equipment check. Each batch needs a fresh reading from your team on the signing surface. Moving old stock adds no production. Precision bids also cap overproduction, including goods made by other workshops. Use the wrench to reopen [Engineering tenders](PROJECTS.en.md) and check the targets.

</details>

<details>
<summary>Does the legacy Joint Trial Hub from older saves still trigger victory?</summary>

Ground victory is now earned by launching your first rocket from the **Modular Heavy Launch Pad**. Any legacy Joint Trial Hub preserved from older saves remains available as an optional stress-test facility without gating victory; if running it, verify power, item quality, and separate steam and ambient coolant lines. [Check legacy trial supplies](TRIAL.en.md).

</details>
