# Ground Joint-Run Trial

[Player guide](PLAYER_GUIDE.en.md) / [Troubleshooting](REFERENCE.en.md) / Final trial · [简体中文](TRIAL.md)

After researching the ground trial, build the 5×5 Ground Joint-Run Research Hub. Supply 5 MW and reserve separate pipes on the two sides for steam and Thermal Transfer Coolant. Follow the port icons for the active phase. Deliver solids with inserters.

Select `Start Trial Tier 1` in the inspector. The hub switches recipes automatically. Use `Abort Trial` to stop. The next run starts at phase one.

## Tier 1 supply rates

Each phase needs 60 seconds of successful operation. Figures are **per second**. A dash means no demand. Double all rates for Tier 2 and quadruple them for Tier 3. Durations stay the same.

| Supply | Phase 1 | Phase 2 | Phase 3 |
| --- | ---: | ---: | ---: |
| Iron plate | 4 | — | 2 |
| Copper plate | 4 | — | 2 |
| Steel plate | 1 | — | 1 |
| Iron gear wheel | 2 | — | — |
| Precision Structural Frame | — | 1 | 1 |
| Processing unit | — | 1 | 1 |
| High-Energy Material Matrix | — | — | 1 |
| Engineering Experimental Data | — | — | 1 |
| Steam | — | 30 | 30 |
| Thermal Transfer Coolant | — | 20 | 20 |

## Shortfalls despite sufficient production

A recipe batch lasts five seconds. In phases two and three the hub checks for a further second of fluid reserves even at a batch boundary. A Tier 1 batch takes 150 steam and 100 coolant. Deliver exactly that much and the next check may find empty pipes. Check reserves inside the hub and how quickly they refill.

Progress pauses during a shortfall. **15 consecutive seconds or 30 cumulative seconds in one phase** ends the run. Restoring supply resets only the consecutive count. The cumulative count resets on a phase change. Check the inspector for the failed phase and missing supplies. Buildings remain intact. Consumed supplies are spent.

The first Tier 1 completion triggers victory. You can continue playing. Tiers 2 and 3 are optional challenges. The four infinite research lines require the ground trial technology and use Engineering Experimental Data in labs.

[Phase checks](../mod/scripts/endgame.lua) · [Batch recipes](../mod/prototypes/recipes.lua)
