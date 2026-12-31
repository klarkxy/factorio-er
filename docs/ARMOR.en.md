# Engineering armor, vehicle grids and portable equipment

[Player guide](PLAYER_GUIDE.en.md) · [简体中文](ARMOR.md)

You start Freeplay in an Emergency engineering suit with four solar panels, a charged 20 MJ battery and a Starter construction harness. Carry building supplies for your 10 construction robots. Your inventory also includes 10 repair packs.

**The whole equipment branch is optional for launch.** For more room, research the Millwright’s suit and load its backpack heat engine with coal. Two pairs of servo boots draw 100 kW and add 14% walking speed, leaving 20 kW from the engine for other equipment.

## Choose a suit — or fit a vehicle grid

Values below are for normal quality. Make each suit separately and keep old ones as ready-to-wear loadouts. Except for personal **Servo boots** (`armor` only) and wheeled/tracked **Vehicle drivetrain overdrives** (`er-vehicle-grid` only), all 12 engineering modules — plus standard generators, batteries, shields and roboports — transfer directly between **personal armors** and **mobile vehicles** (`car` `6×6`, `tank` `8×6`, `locomotive` `8×6` with automatic-mode robot dispatch, `er-cargo-ship` `8×6` and `er-cargo-aircraft` `8×6`).

| Suit | Grid | Inventory | Best use |
| --- | --- | --- | --- |
| ![Emergency engineering suit](../mod/graphics/icons/er-starter-suit.png) **Emergency engineering suit** | 6×4 | +10 slots | Craftable from the start and auto-equipped in Freeplay for immediate personal bot construction. |
| ![Millwright's suit](../mod/graphics/icons/er-work-suit.png) **Millwright's suit** | 6×6 | +10 slots | Scout ore patches and inspect furnace lines. Solid early physical protection and 50% fire resistance. |
| ![Mobile engineering armor](../mod/graphics/icons/er-mobility-armor.png) **Mobile engineering armor** | 8×8 | +20 slots | Carry field roboports, fast chargers, a portable radar scanner and full stacks of building materials. |
| ![Heavy engineering exosuit](../mod/graphics/icons/er-engineering-exosuit.png) **Heavy engineering exosuit** | 10×12 | +50 slots | Mount a 1.2 MW portable fusion core and supercapacitors to relocate entire production lines. Resists 80% fire and 45% acid damage. |

Free up extra inventory slots before switching to a smaller suit. Stored charge, fuel and item quality stay intact when swapping suits or moving equipment into vehicles.

## Shared modules across personal & vehicle grids

This 6×6 layout fits a Millwright’s suit. Each B column is one pair of boots. Each F cell is a separate flywheel. For a car, replace the boots with a vehicle overdrive. Stock the vehicle with building materials, construction robots and repair packs.

```text
H H R R B B
H H R R B B
S S P P C C
S S P P F F
M M A A F F
M M A A F F
```

| Device | Size | Grid scope & normal-quality performance |
| --- | --- | --- |
| Starter construction harness | 2×2 | **Shared** · Craftable from tick 0. 18-tile radius, 10 robots, two 250 kW charging pads and a 6 MJ buffer. |
| H · Backpack heat engine | 2×2 | **Shared** · Burns chemical fuels such as coal or solid fuel. Delivers 120 kW at 80% efficiency. |
| P · Solar concentrator | 2×2 | **Shared** · Peaks at 200 kW at noon on Nauvis and shuts down at night. Independent of factory optical networks. |
| Portable fusion core | 4×4 | **Shared** · Fuel-less 1.2 MW continuous generator for heavy drone fleets, shields and point defense. |
| F · Flywheel cell | 1×1 | **Shared** · Stores 3 MJ and charges or discharges at up to 600 kW. Fits small gaps and covers short bursts. |
| Supercapacitor bank | 2×2 | **Shared** · Stores 40 MJ with 4 MW charge and discharge limits for burst drone charging and shield recovery. |
| R · Field roboport | 2×2 | **Shared** · Directs up to 6 construction robots in a 24-tile radius. Two 500 kW pads and a 12 MJ buffer. |
| C · Drone fast-charging bank | 2×1 | **Shared** · Adds four 800 kW high-current charging stations (16 MJ buffer) without consuming robot slots. |
| B · Servo boots | 1×2 | **Personal armor only** · Draws 50 kW and adds 7% personal movement speed. Multiple pairs stack. |
| Vehicle drivetrain overdrive | 2×2 | **Vehicle grids only** · Draws 180 kW and boosts wheeled/tracked vehicle top speed and acceleration by +25%. |
| S · Pulse shield | 2×2 | **Shared** · Holds 80 shield points at 25 kJ per point, up to 600 kW input (2 MJ per full recharge). |
| Point-defense micro-turret | 2×2 | **Shared** · Automatic 18-tile optical interceptor firing 4 shots/s (35 kJ per shot). |
| A · Portable radar & resource scanner | 2×2 | **Shared** · Draws 120 kW while revealing surrounding chunks and surveying local mineral deposit totals. |
| M · Field auto-repair & engineering monitor | 2×2 | **Shared** · 20 kW standby, 80 kJ per repair step; consumes real repair-pack durability from inventory/trunk/cargo wagons to repair damaged friendly structures and raises alerts on faulted ER machines. |

- **Early blueprint building.** Use the starting robots to place turbines, shafts and heat pipes. Let the solar panels recharge the battery during daylight. After suit research you can add a backpack heat engine.
- **Mobile construction vehicles & work trains.** Fit a power source, field roboport, drone fast-charger and auto-repair monitor into a `car`, `tank` or `locomotive` carrying building materials, construction robots and repair packs. Locomotives dispatch construction robots even while running automatic train schedules.
- **Expedition scouting.** Pair a vehicle drivetrain overdrive with a portable survey radar, pulse shield and point-defense laser turret to chart distant basins, tally ore reserves and intercept stray biters automatically.

## Research route

[Card codes](PLAYER_GUIDE.en.md#research-and-expansion) identify disciplines. Each quantity is per listed card at default cost. These are the direct prerequisites.

| Technology | Also needed | Cards | Unlocks |
| --- | --- | --- | --- |
| Millwright’s suit | Electrification, material practice, flywheel storage | M T × 60 | Suit, backpack heat engine, flywheel cell, servo boots |
| Mobile engineering armor | Millwright’s suit, field robotics, industrial electronics | M A E × 160 | Mobile armor |
| Field roboport & rapid charging | Mobile armor | M A E × 150 | Field roboport, fast-charging bank, repair monitor |
| Mobile vehicle engineering grids | Mobile armor, railway transport | M A E × 160 | Overdrive and portable radar |
| Portable solar concentration | Mobile armor, industrial optics | M E O × 200 | Solar concentrator |
| Point-defense micro-turret | Portable solar concentration | M E O × 220 | Interceptor |
| Pulse shield & supercapacitors | Mobile armor, superconductivity | M A F E × 240 | Shield and supercapacitor bank |
| Heavy engineering exosuit | Mobile armor, exosuit engineering, particle acceleration, aerospace structures | M A H E × 450 | Heavy engineering exosuit |
| Portable fusion core | Heavy engineering exosuit | M A H E × 400 | Portable fusion core |

## Build a mobile workshop

For the first exosuit, set aside **40 high-energy material matrices, 75 precision structural frames, 100 superconducting wires, 60 processing units, 80 low density structures and 8 industrial electric motors**. Craft one by hand or in an assembler to complete Exosuit field fitting. Everyone on the team gains 2 tiles of building and interaction range, even after changing suits.

**Extended reach** requires field fitting, the field roboport, vehicle grids, pulse shields, point defense, portable fusion and launch complex research. No launch is required. Each level uses M, A, F, E and O cards, **500, 1,000 and 2,000 of each** respectively. Every level adds one tile of building and interaction range and 20% handcrafting speed. Including the fitting, the total is **+5 tiles and +60% handcrafting speed**. Robot coverage still depends on your roboports.
