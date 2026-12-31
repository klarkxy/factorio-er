# Engineering tenders

[Factorio: Megastructures](../README.en.md) / [Player guide](PLAYER_GUIDE.en.md) · [中文](PROJECTS.md)

After electrification, open the wrench button at the top of the screen. Each team can sign one bid at a time. The board measures new production and operating equipment. You keep all the goods. Bids are optional and do not affect research or victory. Labs consume science cards as usual. Size your card lines by comparing production and consumption per minute.

## Try Twin drive first

Connect two Mechanical Assemblers to the same shaft. A waterwheel works if you have one. Set one to gears and one to pipes. Feed both iron plates and leave room for the outputs. Choose **Twin drive**, grade 1, and take a steady bid.

| Batch | Iron gears | Pipes | A possible adjustment |
| --- | ---: | ---: | --- |
| 1 | 48 | 12 | Favor gears while keeping both machines working together for part of the batch |
| 2 | 24 | 24 | Keep the pipe assembler supplied for longer |
| 3 | 48 | 24 | Speed up both lines and check plate supply and output space |

Each batch needs a reading of two mechanical assemblers working simultaneously on the same shaft network. It advances as soon as both quotas and the equipment check pass. Press Esc to close the board. The number on the top button shows the batch. Hover for time, output and any outstanding check. **View layout** opens the corresponding handbook page while the timer continues.

## Choose a bid

| Bid | Time per batch | On a miss | Score |
| --- | ---: | --- | ---: |
| Steady | 60 s | Retry the current batch on timeout | Grade |
| Rush | 30 s | Restart from batch 1 on timeout | Grade + 1 |
| Precision | 60 s | Retry this batch on timeout or if either output exceeds 125% of target | Grade + 2 |

Precision opens at team mastery 4. Keep both products within the displayed ranges. Upper limits round down. Precision has no carryover. For example, the first batch of Twin drive at grade 1 requires 48–60 gears and 12–15 pipes. Running both machines continuously can produce too many pipes. Try a clutch or circuit-controlled feed. Other workshops producing the same goods count toward the limit too.

**Each topic keeps its highest score as its mastery level.** Winning a grade 1 rush bid gives level 2 and opens grade 3. Replaying a lower score cannot add levels. Ties keep the faster delivery, including time spent retrying. The plus value on a bid shows the potential gain in mastery.

## Available projects

Topics appear with the relevant research. The table gives one share at grade 1. Batch 1 needs two shares of A and one of B. Batch 2 reverses that split. Batch 3 needs two of each. At higher grades, multiply each share by `1 + 0.22 × n + 0.01 × n²` and round up, where `n` is the grade minus one. The board previews the exact amounts for all three batches.

| Topic | One share of A | One share of B | Equipment check per batch |
| --- | --- | --- | --- |
| Twin drive | 24 iron gears | 12 pipes | Two mechanical assemblers working on one shaft network |
| Grid load | 40 electronic circuits | 120 copper cables | One shaft-driven generator delivering at least 50 kW |
| Kiln air | 24 stone bricks | 6 steel plates | A cooling tower completes a wash that removes pollution |
| Cast iron | 250 molten iron | 12 iron gears | A casting machine working |
| Oil reflux | 100 light oil | 150 petroleum gas | A working distillation stage with active reflux |
| Card line | 2 precision frames | 2 mechanical cards | A Mechanical Assembler or Precision Lathe producing mechanical cards |
| Waste heat | 60 iron plates | 10 steel plates | A recoverer capturing heat |
| Heat & cold | 240 steam | 12 plastic bars | A heat pump actively chilling |
| Optics | 12 advanced circuits | 2 optical cards | An optical processor working with at least 500 kW of incoming light |
| Magnetics | 6 superconducting wires | 24 copper plates | A working magnetic sorter in at least 2 T |
| Beamline | 2 high-energy matrices | 4 electrical cards | A working target at 150 MeV or more, straight or ring |
| Orbit | 4 high-energy matrices | 12 superconducting wires | A working target fed by a closed ring at 150 MeV or more |
| Plant relay | 12 precision frames | 8 electrical cards | Batch 1 needs 50 kW generation, batch 2 a 2 T sorter and batch 3 a 150 MeV target |

Check your recipes before signing. Card line needs alloy smelting for the frames. Optics also needs advanced circuits, Magnetics needs superconducting wire and Heat & cold needs plastic. Kiln air needs pollution enabled on a suitable surface. Orbit needs superconductivity and particle acceleration.

**Plant relay** appears after launch complex research and your team’s first rocket launch. Older saves also retain access through a recorded joint trial milestone. The final batch needs a particle target, so research particle acceleration before signing. A straight beam works. An order never renews automatically.

## Mastery rewards

- Completing a topic unlocks its personal gauge. Pin it to watch that surface’s two products in the top button tooltip, even between contracts. Samples arrive every five seconds and cover up to the last minute.
- Team mastery is the sum of the best levels across topics. Each player starts with one gauge slot. Team mastery 6 and 16 unlock the second and third. Your pins are private.
- At team mastery 4 and 24, surplus on steady and rush bids can cover up to 25% and 50% of each corresponding target in the next batch. Amounts round down. Each batch needs a fresh equipment check. Retries and withdrawals discard surplus.

## Multiplayer and accounting

- The board samples your team’s production on the signing surface once per second across item qualities. Moving old stock between chests or belts adds nothing. Products still count when consumed. Other surfaces and teams have separate totals.
- A qualifying machine must be observed during each batch. A different workshop on the same team and surface can supply the goods. If both quotas are full, check the outstanding condition. A tower must actually remove pollution. It pauses in clean air.
- The signer and admins can withdraw with a second confirmation. Teammates can also withdraw if the signer disconnects, leaves the team or is removed. Withdrawal clears only the current bid.
- When the last teammate disconnects, time and accounting pause. On return, the board takes a fresh baseline. Saves retain the grade and batch. A lost surface or missing required technology withdraws the bid.
- Merging teams keeps the best level per topic and the faster time on ties. If both teams have a bid, the destination team keeps its own. Merged statistics get a fresh baseline.
