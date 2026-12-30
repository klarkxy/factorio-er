# Ground Joint-Run Trial

[Player guide](PLAYER_GUIDE.en.md) / [Troubleshooting](REFERENCE.en.md) / Final trial · [简体中文](TRIAL.md)

**Choose Tier 1 for ground victory.** Each force earns its own victory the first time it passes Tier 1. You can keep playing afterward. All three tiers unlock together and can be replayed. Tiers 2 and 3 are optional challenges. Ground victory still requires Tier 1.

## Research and setup

1. Research **Precision engineering**. Select **Mechanical card production** on a Mechanical Assembler to make Engineering data cards. A chemical plant can supply Thermal Transfer Coolant at room temperature.
2. Research **Industrial electromagnetism** and **Processing unit**, then **Recirculating Particle Acceleration**. High-Energy Material Matrices require at least 150 MeV. A Particle Beam Injector followed by six powered RF Accelerator Cavities delivers 160 MeV to a High-Energy Particle Target on a straight line.
3. **Ground Endgame: Full-Factory Joint-Run Trial** has two direct prerequisites, **Recirculating Particle Acceleration** and **Concrete**. At the default research multiplier, the final technology itself costs 6,000 each of the Automation, Logistic and Chemical tech cards and the Engineering data card. Completing it unlocks the hub. You can finish the ground route without optics, cryogenics or a rocket launch.

Building one **5×5 Ground Joint-Run Research Hub** takes 40 Precision Structural Frames, 40 units of Superconducting Wire, 40 processing units, 20 High-Energy Material Matrices and 100 concrete. The supply table below covers the trial only.

Reserve **5 MW** continuously for the hub, plus power for inserters and upstream machines. Feed solids with inserters. Use normal-quality items if quality is enabled. In the default orientation, connect steam on the west side and coolant on the east. Phase 1 uses no fluids. Have both lines ready before phase 2, following the port icons if you rotate the hub.

Open the hub and hover over a start button in the Engineering inspector to preview that tier’s requirements. For your first victory, select **Start tier 1 · 1×**. The hub locks the recipe and changes it automatically at each phase boundary. The inspector shows the rates for the current and next phases.

## Supply rates and totals

The three phases are **Bulk surge**, **Precision and cooling** and **Full load**, in that order. Each phase needs 60 successful seconds. An uninterrupted run takes 180 seconds.

The first three numeric columns show Tier 1 demand **per second**. A dash means no demand in that phase. Multiply every rate by 2 for Tier 2 or by 4 for Tier 3. The last three columns give the totals for one successful run at each tier. Phase lengths, power demand and shortage limits stay the same.

| Supply | Phase 1 /s | Phase 2 /s | Phase 3 /s | Tier 1 total | Tier 2 total | Tier 3 total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Iron plate | 4 | — | 2 | 360 | 720 | 1,440 |
| Copper plate | 4 | — | 2 | 360 | 720 | 1,440 |
| Steel plate | 1 | — | 1 | 120 | 240 | 480 |
| Iron gear wheel | 2 | — | — | 120 | 240 | 480 |
| Precision Structural Frame | — | 1 | 1 | 120 | 240 | 480 |
| Processing unit | — | 1 | 1 | 120 | 240 | 480 |
| High-Energy Material Matrix | — | — | 1 | 60 | 120 | 240 |
| Engineering data card | — | — | 1 | 60 | 120 | 240 |
| Steam | — | 30 | 30 | 3,600 | 7,200 | 14,400 |
| Thermal Transfer Coolant | — | 20 | 20 | 2,400 | 4,800 | 9,600 |

**Size deliveries for peak demand.** Tier 3 needs 16 iron plates and 16 copper plates per second in phase 1. From phase 2 onward, it needs 120 steam and 80 coolant per second. Stockpile matrices and Engineering data cards near the hub before phase 3, when you need four of each per second.

## How shortages work

The hub monitors power every tick and checks the current phase’s inputs every 60 ticks. Each successful check **consumes exactly one second’s supplies and advances the clock by one second**. A failed check records one second of shortage and consumes no items or fluids. During the trial, native crafting pauses. The selected recipe sets the input filters and fluid ports. Follow the phase timer in the inspector.

For example, in Tier 1 phase 2, suppose the frame and processing unit are ready and the hub holds 30 steam and 19 coolant. One unit of coolant is missing, so the hub keeps the entire delivery and records a shortage. Top up the coolant to 20 before the next check and the hub can advance the clock, even if that leaves both fluid buffers empty.

- **If progress stops**, check the available and required amounts in the inspector. Any missing input pauses the clock. A brief power loss, a recipe change, a circuit shutdown or a freeze also invalidates that second. The hub restores the correct recipe automatically. It still draws power while waiting for supplies.
- **The run fails at 15 consecutive seconds of shortage or 30 seconds total in one phase.** A successful second resets the streak. The phase total resets only when the phase changes. Three separate 10-second shortages in the same phase therefore end the run.

## Retrying and collecting leftovers

Select **Stop trial** to change your layout. Failure and manual stops leave the buildings intact. Every retry starts in phase 1. Supplies spent on successful seconds stay spent.

After a pass, failure or manual stop, the hub keeps unused items and **automatically reuses them** in the matching phase of its next run. Select **Collect leftovers** to move them into your inventory. Anything that does not fit stays in the hub. The hub holds steam and coolant separately and refills the ports when available. Collect items before dismantling the hub to avoid spilling the remaining stacks on the ground.

The inspector shows your force’s completion count. Each successful run at any tier also counts toward the global total. When forces merge, their counts add up and the merged force keeps any ground victory already earned.

## Prerequisites for infinite research

All four lines require the **Ground Endgame: Full-Factory Joint-Run Trial**, **Production tech card** and **Utility tech card** technologies. You can start these lines before passing a trial. Labs consume Automation, Logistic, Chemical, Production and Utility tech cards plus Engineering data cards.

| Infinite research | Additional direct prerequisite |
| --- | --- |
| Precision Transmission & Fabrication Efficiency | Thermal Accumulation & Waste-Heat Recovery |
| Deep Extraction & Metallurgical Recovery | Continuous Molten Metallurgy & Hot Rolling |
| Coherent Optical Focusing Mastery | High-Power Industrial Optics & Lithography |
| High-Luminosity Beamline Synergy | None |

[Resource and time budgets](BALANCE.en.md) · [Technology tree](../mod/prototypes/technologies.lua) · [Phases and victory](../mod/scripts/endgame.lua) · [Power, supplies and leftovers](../mod/scripts/util/trial_supply.lua)
