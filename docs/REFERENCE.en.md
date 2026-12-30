# Troubleshooting

[Player guide](PLAYER_GUIDE.en.md) / Troubleshooting · [简体中文](REFERENCE.md)

These questions name later machines. Open just the symptom you need. Port directions assume north-facing machines.

## Power and heat

<details>
<summary>Four more assemblers made no difference to output</summary>

Check available RPM. One wheel gives two busy assemblers 60 RPM each, or six assemblers 20 RPM each. With identical recipes and enough ingredients the two rows have the same combined speed.

Add a source to raise total throughput. To prioritise one line temporarily, use `Disengage Clutch` on another branch. Use `Engage Clutch` to reconnect it and check any circuit conditions.

If both lines must run, try a Mechanical Power Splitter. The **forward** port feeds its protected branch. Click `Cycle Split Mode` to change the ratio. When both sides need power, the first number in 50/50, 25/75 or 75/25 is the branch percentage. `Priority Output` serves that branch first.

</details>

<details>
<summary>The blower runs but the stone furnace barely speeds up</summary>

Look for airflow over the furnace. A Mechanical Blower covers a 2×6 strip ahead of it. Airflow Ducts can bend the stream and extend it up to 16 tiles. Longer runs weaken the flow.

At airflow strength 1 the stone furnace gains 60% speed and burns fuel 60% faster. Clear the output belt and watch the coal supply. A Combustion Chamber also needs extra fuel to rise from its base 4 MW to its 12 MW maximum under forced draft.

</details>

<details>
<summary>Coal is back but the steam engines can’t carry the load</summary>

Work upstream. A Heat-Pipe Steam Boiler needs water and at least 165°C at its south heat port. Steam leaves to the north. At full output it can supply two Mechanical Steam Engines. Each takes 60 units of 165°C steam per second to deliver 306 RPM.

If the pipe starts to heat and then cools, check for a Central Thermal Smelter on the same network. It can start taking heat at 150°C. Reduce smelting demand briefly and watch the temperature. The chamber can burn without a blower. If the fuel or air supply depends on the stalled shaft, try driving that branch from the waterwheel.

An Inertial Flywheel (3,600 RPM·s) or Thermal Accumulator (5 MJ/°C) can smooth short interruptions. A Waste Heat Recoverer beside a working furnace recovers up to 35% of consumed heat, capped at 450°C.

</details>

<details>
<summary>Local production slows only when the remote mine starts</summary>

A Shaft-Driven Generator takes RPM on demand. An idle grid takes none. When the remote Industrial Electric Motor starts, the generator begins to draw power. Each conversion is 85% efficient, leaving 72.25% after both. Direct drives save those conversions nearby. A motor can deliver up to 360 RPM at a distant site.

</details>

## Fluids and cooling

<details>
<summary>Why is the casting machine waiting with metal still in the pipe?</summary>

Check the batch size. At 450°C or higher a Continuous Blast Furnace melts four iron ore into 50 units of Molten Iron. A Continuous Casting Machine needs 20 units for two plates. After four plates you have 10 units left. Two furnace batches make exactly ten plates.

Share an Insulated Molten Pool between lines or cast gears directly from Molten Iron. A Mechanical Hot Rolling Mill also needs a shaft. It turns 20 units of Molten Steel into three steel plates.

</details>

<details>
<summary>The column is running but the inspector shows no reflux</summary>

Check the Overhead Reflux Condenser first. A Fractionating Distillation Stage needs at least 250°C. Feed enters from the west. The middle south port takes Overhead Reflux Vapor or water, depending on the recipe. Boiler steam cannot replace reflux vapor.

Read the stage count and reflux state under `Series Column`. Each stage must feed a compatible input downstream. Up to four stages count, with a maximum productivity bonus of 50% under reflux. For crude oil, use `Cycle Reflux Bias` to favour heavy products (25%), balance the cut (50%) or favour light products (75%).

</details>

<details>
<summary>Which way do the four heat exchanger ports go?</summary>

Place two Counter-Flow Heat Exchangers facing north, touching side by side. Hot fluid travels left to right on the upper row. Cold fluid travels right to left on the lower row. Each end has one inlet and one outlet. Leave the recipe unset.

![Hot fluid enters at 300°C from the upper left. Cold fluid enters at 0°C from the lower right.](images/counterflow.svg)

Make sure both outlets can drain. Check the stage count under `Counter-Flow Series`. With these inlets, several stages can heat the cold flow above the 150°C midpoint. Up to four stages count towards the bonus.

</details>

<details>
<summary>The heat pump says output full but there is room on the cold side</summary>

Check the other outlet. Both recipes take Thermal Transfer Coolant at 15°C and deliver cold coolant at −80°C. The hot side depends on the recipe.

| Input per batch | Cold output | Hot output |
| --- | --- | --- |
| 40 coolant | 20 coolant | 20 coolant at 200°C |
| 20 coolant and 160 water | 20 coolant | 160 steam at 165°C |

Route hot coolant to an Induced-Draft Cooling Tower or steam to a consumer. Keep the pipes separate and check the temperature again at the inlet. A stalled pump also stops cooling nearby machines.

</details>

## Light, fields and beams

<details>
<summary>The laser reaches the processor but it won’t start</summary>

A Laser Optical Processor needs at least 500 kW. Two equal splits leave only 350 kW on a branch of a 1.4 MW beam. A Precision Focusing Lens can give 25% productivity but cannot restore the missing power.

Check the last span. Normal range is 48 tiles and focused range is 16. A mirror retains 98% of incident power and a combiner retains 96%. Cooling the emitter raises electrical demand from 2 MW to 4 MW and beam power to 2.8 MW. For heat or electricity, use an Optical Thermal Absorber (90%) or Optical Photovoltaic Receiver (65%).

</details>

<details>
<summary>The sorter stalls or the coil stays cold without producing a field</summary>

Check field strength at the machine. A High-Gradient Magnetic Sorter and an Electromagnetic Induction Furnace each need at least 2 T. An Electromagnetic Field Pole supplies 3 T across 11×11 tiles, enough to make the first superconducting wire.

Power the Cryogenic Superconducting Coil and keep its cooling recipe running with coolant below 0°C, or place it within reach of an actively chilling heat pump. Check for a blocked return. Cold fluid can remain in a stopped loop. An active coil supplies 10 T across 15×15 tiles. Sorters gain 30% productivity at 8 T or above.

</details>

<details>
<summary>The target has a beam but too little energy. How do I close a ring?</summary>

Test a straight line first. A Particle Beam Injector supplies 10 MeV. Each powered RF Accelerator Cavity adds 25 MeV. One cavity gives 35 MeV for 30 MeV recipes. Six in a line clear the 150 MeV requirement for High-Energy Material Matrices.

To reuse the cavities, close a loop. Arrows in the corners show bend exits. IN is the injector, RF marks each cavity and EXT is the north-facing Beamline Extractor. Put the target outside the loop. The two cavities add 50 MeV per lap. The game counts up to eight additional laps and applies the bending limit.

![Clockwise loop with injector, cavity and northward extraction along the top and a westbound cavity on the bottom](images/ring.svg)

Stuck at 100 MeV? Check the **superconducting** field at every corner. Stacking regular poles won’t help. All four bends need at least 8 T of superconducting field to raise the ring limit to 500 MeV. If energy is sufficient but processing slows, check how many targets share the current.

</details>

[Final trial requirements by phase (full spoilers)](TRIAL.en.md)
