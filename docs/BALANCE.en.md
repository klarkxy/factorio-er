# Launch research costs and historical estimates

[Player guide](PLAYER_GUIDE.en.md) · [Legacy trials](TRIAL.en.md) · [简体中文](BALANCE.md)

## 0.1.1 · Cards for the first launch

Tracing the prerequisites of Modular Rocket Launch Complex once each gives **22 technologies, including 5 practice triggers**. The table assumes default research cost and no research productivity. The total already includes the last technology.

| Scope | Mechanical M | Material A | Thermal T | Fluid F | Chemical H | Electrical E |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Launch complex technology alone | 250 | 250 | 250 | 250 | 250 | 250 |
| Total from the start through launch complex research | 945 | 735 | 675 | 595 | 845 | 500 |

Optical and control cards both cost zero on this route. Only [required research](../mod/prototypes/tech_catalog.lua) is included. Budget separately for buildings, launches and optional research. Demand changes by technology, so follow the cards listed at the [research center](PLAYER_GUIDE.en.md#research-and-expansion). **No full player run has been timed for 0.1.1.**

## Historical data · 0.1.0 joint trials

This snapshot uses the old technology tree, drive rules and tier 1 trial objective. Both versions happen to list 22 technologies, but their contents and costs differ. The colored cards, engineering data cards, four infinite technologies and time budgets below do not apply to the [current launch complex](PLAYER_GUIDE.en.md#launch-complex).

<details>
<summary>View the old budgets, production measurements and timing assumptions</summary>

[Historical calculator and data](../tools/balance/README.md)

The old examples budgeted 4 of each red, green, blue and engineering data card per minute, or 14 for the fast route. During particle research, peak demand reached 6 or 20 sets per minute respectively.

The local runs used Factorio 2.1.28, ER 0.1.0, base game, standard terrain and enemies, normal research cost and a first tier 1 pass as the old objective. The model did not include rockets. **100, 20 and 500 hours are design targets. No full player run was timed.** Production rates, trial withdrawals and five seeded maps were measured. Costs and schedules are projections. The measured technology table lists 20 red cards at 15 seconds each for steam power.

### 0.1.0 · Research requirements

The ground path contains 22 distinct technologies including three triggers. The calculator checks each node against its own prerequisites, available ingredients, machine categories and lab inputs. Mechanical card production on a Mechanical Assembler works before acceleration. Optics, cryogenics, purple and yellow cards, military research and armor are optional. Layout, heat, logistics and reliable power still need engineering.

| Research through | Red cards | Green cards | Blue cards | Engineering data cards | Lab-hours |
| --- | ---: | ---: | ---: | ---: | ---: |
| Electrification | 185 | 50 | 0 | 0 | 0.59 |
| Blue cards | 1,060 | 925 | 0 | 0 | 6.01 |
| Precision engineering | 1,310 | 1,175 | 250 | 0 | 8.09 |
| Electromagnetism | 1,910 | 1,775 | 850 | 0 | 13.09 |
| Particle acceleration | 4,010 | 3,875 | 2,950 | 1,800 | 30.59 |
| Ground trial | **10,260** | **10,125** | **8,950** | **7,800** | **99.34** |

Lab-hours sum count times duration at base speed. Multiple labs operate in parallel. Particle acceleration consumes 1,800 four-card sets at 30 seconds each. The trial technology consumes 6,000 at 40 seconds each. Set aside 60 more engineering data cards for the event itself, for **7,860 total**.

### 0.1.0 · Working backward from the clock

| Planning input or result | Standard | Fast |
| --- | ---: | ---: |
| Total target | 100 h | 20 h |
| Before starting particle research, including concrete | 35 h | 7 h |
| Reserved for subsequent construction, stocking, debugging and trials | 5 h | 1 h |
| Remaining window × productive fraction | 60 h × 60% | 12 h × 80% |
| Productive minutes | 2,160 | 576 |
| Data cards per minute averaged across the entire run | 1.31 | 6.55 |
| Data cards per productive minute | **3.64** | **13.65** |
| Dedicated waterwheels for cards / base labs | 1 / 3 | 3 / 10 |
| Minimum productive fraction with that equipment | 45.4% | 68.1% |
| Conditional finish with other supplies keeping up | **85.37 h** | **18.21 h** |

These are adjustable planning assumptions. Productive fraction applies only to the middle window. The initial research alone takes 17.67 lab-hours. Two labs running for all seven opening hours would fall short.

With zero initial data stock, D cards per minute and L labs, the two stages take `max(1800/D, 1800×30/(60L))` and `max(6060/D, 6000×40/(60L))` minutes. Stock the 60 trial cards during research. Divide the sum by the productive fraction, convert to hours and add the initial and reserved time. Using two wheels in the fast example gives **20.28 h**. Keeping three but lowering the productive fraction to 65% gives **20.56 h**.

### 0.1.0 · Materials and work

The reference route uses conventional smelting, basic refining and mechanical card production. It includes main research, one hub, tier 1 withdrawals and the [listed hardware](../tools/balance/economy.py), including one six-cavity line and magnetic sorting. Continuous batches permit fractional material equivalents. Additional production copies, the power plant, mines, logistics, defenses and rework are excluded. Process water and delivered steam are separate.

| Input | Total | Per hour over 100 h | Per hour over 20 h |
| --- | ---: | ---: | ---: |
| Iron ore | 532,437 | 5,324 | 26,622 |
| Copper ore | 339,823 | 3,398 | 16,991 |
| Ingredient coal | 54,162 | 542 | 2,708 |
| Stone | 150 | 1.5 | 7.5 |
| Crude oil | 2,562,017 | 25,620 | 128,101 |
| Process water | 76,458 | 765 | 3,823 |
| Steam delivered to the hub | 3,600 | 36 | 180 |
| Extra coal for an all-stone-furnace line | 77,952 | 780 | 3,898 |

At speed 1, smelting takes about 962.36 machine-hours, assembly 265.06, mechanical cards 39.30, oil processing 35.58 and chemistry 15.72. Processes can overlap. The stone-furnace estimate uses 90 kW and 4 MJ per coal. Generation fuel is excluded.

One four-card set costs 61.5 iron ore, 39 copper ore, 6.5 coal and 305.56 crude. During productive hours the standard target needs roughly **13,428 iron, 8,515 copper and 66,713 crude per hour** for those cards alone. The fast target needs **50,353, 31,931 and 250,174** respectively. At the examples’ 6 or 20 sets per minute peak, iron demand reaches **22,140 or 73,800 per hour**. Size transport for the active load.

### 0.1.0 · Alternative routes

Each route pays for its extra research and one example conversion setup. Earlier costs use conventional recipes. Coal below is recipe feedstock. Heat, lasers and beams require additional energy.

| Route | Iron ore | Copper ore | Coal | Crude | Lab-hours |
| --- | ---: | ---: | ---: | ---: | ---: |
| Mechanical cards | 532,437 | 339,823 | 54,162 | 2,562,017 | 99.34 |
| Advanced refining and cracking | 533,990 | 340,588 | 54,275 | 1,199,539 | 99.97 |
| Continuous metallurgy, casting and rolling | 318,836 | 195,828 | 81,875 | 2,562,017 | 100.34 |
| Focused optics for cards, frames and both advanced chip types | 262,004 | 146,569 | 16,714 | 909,710 | 106.47 |
| Beam cards after particle research | 402,238 | 327,495 | 36,834 | 1,842,800 | 99.34 |
| Advanced refining plus focused optics | 263,557 | 147,334 | 16,827 | 475,622 | 107.09 |

- **Distant oil.** Spend 75 extra red, green and blue cards each. Full cracking raises gas per 100 crude from 45 to 97.5. Crude falls by about 53%, while process water rises to 1.63 million.
- **Scarce metals.** Metallurgy costs 120 extra red and green cards each. Iron and copper fall by about 40% and 42%. Ingredient coal rises by 51%.
- **Limited space with surplus power.** Optics adds 865 red, 850 green and 450 blue cards. The measured 25% productivity gain compounds across intermediate recipes. A data card falls from 42 to 8.83 iron and from 29 to 9.76 copper. Reserve about 8 MW for the four sample emitters and expand bottlenecks as needed.

### 0.1.0 · Headless measurements and stockpiles

Default uncapped RPM, 15-tick mechanical update interval, 10 seconds of warm-up and three consecutive 180-second windows. Synthetic supply, automatic unloading and surplus electricity isolate each operation. No modules, beacons or research bonuses. Each target was fed independently.

| Line | Actual output in each window | Mean per minute |
| --- | --- | ---: |
| One wheel with 1 / 2 / 3 card assemblers, entire row | 20,20,20 / 20,20,20 / 21,18,21 | 6.67 each row |
| Dedicated wheel making blue cards | 30,30,30 | 10 |
| Single emitter and focusing lens making data cards | 30,30,30 | 10 |
| Focused frames or advanced circuits | 150,148,150 each | 49.78 each |
| Wire with 1 / 3 ordinary poles | 90,90,90 / 350,352,350 | 30 / 116.89 |
| Matrices on straight lines with 5 / 6 / 12 cavities | 0,0,0 / 24,24,24 / 46,47,46 | 0 / 8 / 15.44 |
| Six-cavity beam cards | 96,96,96 | 32 |

**Tier 1 withdrawals** were 360 each of iron and copper plates, 120 each of steel plates, iron gear wheels, frames and processing units, 60 each of matrices and engineering data cards, 3,600 steam and 2,400 coolant. The hub costs another 20 matrices. A 20 MW six-cavity line makes the 80 matrices in 10 minutes. The last phase needs 60 matrices and 60 data cards per minute, so stockpile both.

The legacy [three trial tiers](TRIAL.en.md) use 1×, 2× and 4× the Tier 1 rates and totals, respectively. The hub draws 5 MW at every tier. The hub charges for supplies once per successful second. Each phase needs 60 such seconds, so all three take at least 180 seconds. A shortage delays the run and costs no materials for that second. The old model ended at the first Tier 1 pass.

> The [snapshot](../tools/balance/baseline.json) records 180 successful seconds for each tier. Completion was observed at tick 10,801, including one tick of sampling delay.

**Two comparisons merit playtesting.** One extractor on a straight six-cavity line sustained both 8 matrices and 32 cards per minute. The remaining 6,060 cards require 1,515 matrices in addition to the initial 80. Alternating a single target takes 388.75 minutes of processing. Parallel targets have an ideal floor of 199.38 minutes. Three ordinary magnetic poles also activate the 30% productivity bonus. Compare power and footprint for straight versus ring layouts and stacked poles versus cooled coils while holding research prices fixed.

### 0.1.0 · Map and enemy pressure

Five fixed seeds, starting area and resource and enemy controls at 1, pollution, evolution and expansion enabled. Counts cover origin-centered squares. Oil points indicate presence only. Solid coverage checks iron, copper, ingredient coal and stone before defenses or fuel.

| Seed | Iron within ±256 | Copper | Oil points | Spawner entities |
| --- | ---: | ---: | ---: | ---: |
| 777 | 468,298 | 1,433,291 | 7 | 8 |
| 5003 | 6,663,904 | 297,713 | 0 | 7 |
| 12345 | 226,559 | 357,564 | 1 | 2 |
| 424242 | 395,275 | 227,437 | 0 | 8 |
| 20261230 | 986,935 | 2,940,793 | 4 | 7 |

No sample had oil within ±128. Within ±256, one covered the reference solids and had oil, two did so with optics. All five passed the coarse test within ±512, alongside 38–68 spawners. These five maps do not establish probabilities or account for terrain, declining oil yield, fighting or pollution-driven attacks.

For every 100 regular magazines consumed per hour, add 400 iron ore. Piercing rounds cost 650 iron and 100 copper per 100 magazines. Twenty gun turrets and 200 walls add 800 iron, 200 copper and 2,000 stone. These are sensitivities, not observed attack frequencies.

### 0.1.0 · Beyond the first victory

Allocate 100 hours to first victory, 40 to expansion and 360 to sustained research. The prerequisites for all four infinite lines plus all three [Extended reach](ARMOR.en.md) upgrades add 18,385 red, 18,350 green, 17,230 blue, 13,000 purple, 13,900 yellow and 14,450 engineering data cards, or 211.38 lab-hours. The suit must also be crafted. The 40-hour expansion allowance needs validation.

Each round raises mechanical, thermal, optical and beam research by one level in that order. Prices come from 30 levels sampled in the game. Each card type is supplied equally for 360 hours at 70% uptime.

| Cards per minute per type | Each type supplied | Complete rounds without productivity | Estimated rounds with lab productivity |
| ---: | ---: | ---: | ---: |
| 30 | 453,600 | 11 | 13 |
| 60 | 907,200 | 13 | 15 |
| 120 | 1,814,400 | 15 | 17 |
| 240 | 3,628,800 | 16 | 19 |

Apply each 10% mechanical lab productivity gain from the next technology and round up per technology. Lab speed helps consume cards. At 60 sets per minute, mechanical cards, conventional smelting and advanced oil need 530,400 iron, 388,800 copper, 49,200 ingredient coal, 42,000 stone and 1,138,462 crude per productive hour before subsequent recipe improvements. This measures demand for sustained expansion. It cannot establish 500 hours of player engagement.

For full runs, record first steady four-card output, supply outages, first powered six-cavity line and first trial success. Slow runs warrant checking oil access, smelting uptime and defense costs. Fast runs warrant checking compounded optical productivity and straight-line extraction.

</details>
