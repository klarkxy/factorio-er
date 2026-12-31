# Legacy joint trials · Optional stress test

[Player guide](PLAYER_GUIDE.en.md) · [Troubleshooting](REFERENCE.en.md) · [简体中文](TRIAL.md)

**New games in 0.1.1 do not require trials.** For base victory, see [first launch](PLAYER_GUIDE.en.md#launch-complex). With Space Age the launch is a ground milestone. Passing a trial neither triggers victory nor counts as a launch.

## Older saves and custom challenges

The Joint Trial Hub has been removed from normal construction and research. Use the supply table in older saves and custom challenges that provide a hub. Back up the save first. Current research cannot unlock a replacement hub recipe.

Phase 3 still takes legacy engineering data cards. None of the eight discipline cards can replace them. Check that the save or challenge provides enough of the old cards before starting. For repeat launches, visit [sandbox stop 6](PLAYER_GUIDE.en.md#interactive-sandbox).

Reserve **5 MW** continuously for the hub, plus power for inserters and upstream machines. Feed solids with inserters. Use normal-quality items if quality is enabled. In the default orientation, connect steam on the west side and coolant on the east. Phase 1 uses no fluids. Have both lines ready before phase 2, following the port icons if you rotate the hub.

Open the hub and hover over a start button in the Engineering inspector to preview that tier’s requirements. To try the smallest load, select **Start tier 1 · 1×**. The hub locks the recipe and changes it automatically at each phase boundary. The inspector shows the rates for the current and next phases.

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

Completion counts are tracked per team and added when teams merge. Tier 1 records stay separate from launches. The five current infinite technologies branch from launch complex research. None requires a trial.

[Historical estimates](BALANCE.en.md) · [Phase rules](../mod/scripts/endgame.lua) · [Power, supplies and leftovers](../mod/scripts/util/trial_supply.lua)
