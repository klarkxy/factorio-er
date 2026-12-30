# Engineering armor, vehicle grids and portable equipment

[Player guide](PLAYER_GUIDE.en.md) · [简体中文](ARMOR.md)

**In Freeplay you land wearing an Emergency Construction Vest fitted with four solar panels, a pre-charged 20 MJ battery, an Emergency Personal Roboport, 10 construction robots and 10 repair packs so blueprint construction works from tick zero.** After electrification, research the Millwright's suit for 60 red cards and 60 green cards to unlock the 6×6 suit alongside the backpack heat engine, flywheel cell and servo boots.

The entire branch is optional. The ground trial has no armor prerequisites, and the equipment route needs no rocket launch, military science or enemy kills.

## Choose a suit — or fit a vehicle grid

Values below are for normal quality. Make each suit separately and keep old ones as ready-to-wear loadouts. Except for personal **Servo boots** (`armor` only) and wheeled/tracked **Vehicle drivetrain overdrives** (`er-vehicle-grid` only), all 12 engineering modules — plus standard generators, batteries, shields and roboports — transfer directly between **personal armors** and **mobile vehicles** (`car` `6×6`, `tank` `8×6`, `locomotive` `8×6` with automatic-mode robot dispatch, `er-cargo-ship` `8×6` and `er-cargo-aircraft` `8×6`).

| Suit | Grid | Inventory | Best use |
| --- | --- | --- | --- |
| ![Emergency Construction Vest](../mod/graphics/icons/er-starter-suit.png) **Emergency Construction Vest** | 6×4 | +10 slots | Craftable from the start and auto-equipped in Freeplay for immediate personal bot construction. |
| ![Millwright's suit](../mod/graphics/icons/er-work-suit.png) **Millwright's suit** | 6×6 | +10 slots | Scout ore patches and inspect furnace lines. Solid early physical protection and 50% fire resistance. |
| ![Mobile engineering armor](../mod/graphics/icons/er-mobility-armor.png) **Mobile engineering armor** | 8×8 | +20 slots | Carry field roboports, fast chargers, a portable radar scanner and full stacks of building materials. |
| ![Heavy engineering exosuit](../mod/graphics/icons/er-engineering-exosuit.png) **Heavy engineering exosuit** | 10×12 | +50 slots | Mount a 1.2 MW portable fusion core and supercapacitors to relocate entire production lines. Resists 80% fire and 45% acid damage. |

Free up extra inventory slots before switching to a smaller suit. Stored charge, fuel and item quality stay intact when swapping suits or moving equipment into vehicles.

## Shared modules across personal & vehicle grids

On a `6×6` Millwright's suit or `car` grid, combine power, storage, drone pads and field maintenance freely. Move the same roboport, fast charger and auto-repair monitor into a `car`, `tank` or `locomotive` loaded with materials, construction robots and repair packs to turn it into an autonomous mobile construction and maintenance unit.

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
| Emergency personal roboport | 2×2 | **Shared** · Craftable from tick 0. 18-tile radius, 10 robots, two 250 kW charging pads and a 6 MJ buffer. |
| H · Backpack heat engine | 2×2 | **Shared** · Burns chemical fuels such as coal or solid fuel. Delivers 120 kW at 80% efficiency. |
| P · Solar concentrator | 2×2 | **Shared** · Peaks at 200 kW at noon on Nauvis and shuts down at night. Independent of factory optical networks. |
| Portable fusion core | 4×4 | **Shared** · Fuel-less 1.2 MW continuous generator for heavy drone fleets, shields and point defense. |
| F · Flywheel cell | 1×1 | **Shared** · Stores 3 MJ and charges or discharges at up to 600 kW. Fits small gaps and covers short bursts. |
| Supercapacitor bank | 2×2 | **Shared** · Stores 40 MJ with 4 MW charge and discharge limits for burst drone charging and shield recovery. |
| R · Field roboport | 2×2 | **Shared** · Directs up to 6 construction robots in a 24-tile radius. Two 500 kW pads and a 12 MJ buffer. |
| C · Engineering drone fast-charger | 2×1 | **Shared** · Adds four 800 kW high-current charging stations (16 MJ buffer) without consuming robot slots. |
| B · Servo boots | 1×2 | **Personal armor only** · Draws 50 kW and adds 7% personal movement speed. Multiple pairs stack. |
| Vehicle drivetrain overdrive | 2×2 | **Vehicle grids only** · Draws 180 kW and boosts wheeled/tracked vehicle top speed and acceleration by +25%. |
| S · Pulse shield | 2×2 | **Shared** · Holds 80 shield points at 25 kJ per point, up to 600 kW input (2 MJ per full recharge). |
| Point-defense laser turret | 2×2 | **Shared** · Automatic 18-tile optical interceptor firing 4 shots/s (35 kJ per shot). |
| A · Portable survey radar | 2×2 | **Shared** · Draws 120 kW while revealing surrounding chunks and surveying local mineral deposit totals. |
| M · Auto-repair & fault monitor | 2×2 | **Shared** · 20 kW standby, 80 kJ per repair step; consumes real repair-pack durability from inventory/trunk/cargo wagons to repair damaged friendly structures and raises alerts on faulted ER machines. |

- **Early blueprint building.** Use the starter vest's 10 construction robots to stamp waterwheel, shaft and heat-pipe rows immediately; let solar panels recharge the 20 MJ battery between placements or add a backpack heat engine.
- **Mobile construction vehicles & work trains.** Fit a power source, field roboport, drone fast-charger and auto-repair monitor into a `car`, `tank` or `locomotive` carrying building materials, construction robots and repair packs. Locomotives dispatch construction robots even while running automatic train schedules.
- **Expedition scouting.** Pair a vehicle drivetrain overdrive with a portable survey radar, pulse shield and point-defense laser turret to chart distant basins, tally ore reserves and intercept stray biters automatically.

## Research route

After mobile engineering armor, pursue the roboport, vehicle engineering, solar concentrator, point-defense, shield and exosuit branches in any order. Costs are per card at the default multiplier.

| Technology | Prerequisites | Cost per card | Unlocks |
| --- | --- | --- | --- |
| Millwright's suit | Electrification | 60 red and green | Millwright's suit, backpack heat engine, flywheel cell, servo boots |
| Mobile engineering armor | Millwright's suit, precision engineering, battery | 180 red, green, blue | Mobile engineering armor |
| Field roboport | Mobile engineering armor, construction robotics | 150 red, green, blue | Field roboport, drone fast-charger, auto-repair & fault monitor |
| Vehicle engineering & survey | Mobile engineering armor, automobilism, radar | 160 red, green, blue | Vehicle drivetrain overdrive, portable survey radar |
| Portable solar concentration | Mobile engineering armor, industrial optics | 250 red, green, blue + E | Solar concentrator |
| Point-defense laser turret | Portable solar concentration | 220 red, green, blue + E | Point-defense laser turret |
| Pulse shield | Mobile engineering armor, superconducting magnets | 300 red, green, blue + E | Pulse shield, supercapacitor bank |
| Heavy engineering exosuit | Mobile engineering armor, particle acceleration, yellow | 900 red, green, blue, yellow + E | Heavy engineering exosuit |
| Portable fusion core | Heavy engineering exosuit | 600 red, green, blue, yellow + E | Portable fusion core |

## Build a mobile workshop

For the first exosuit, set aside **40 high-energy material matrices, 75 precision structural frames, 100 superconducting wires, 60 processing units, 80 low density structures and 8 industrial electric motors**. Craft one by hand or in an assembler to complete Exosuit field fitting. Everyone on the team gains 2 tiles of building and interaction range, even after changing suits.

Extended reach requires the fitting, the roboport, concentrator and shield branches, the ground trial technology and purple cards. Its three levels use red, green, blue, purple and yellow cards plus engineering data cards, costing **1,000, 3,000 and 9,000** of each in turn. Every level adds one tile of building and interaction range and 20% handcrafting speed. Including the fitting, the total is **+5 tiles to building and interaction range and +60% handcrafting speed**. Robot coverage still depends on the equipment in each personal or vehicle grid.
