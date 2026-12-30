# Engineering armor and portable equipment

[Player guide](PLAYER_GUIDE.en.md) · [简体中文](ARMOR.md)

**For your first trip, make one backpack heat engine, two pairs of servo boots and one flywheel cell.** After electrification, research the Millwright's suit for 60 red cards and 60 green cards. All three devices unlock with it. Equip the suit, open its grid, fit the devices and load coal into the engine's fuel slot. The boots give you 14% more speed with 20 kW left to charge the flywheel while you run.

The entire branch is optional. The ground trial has no armor prerequisites. The equipment route needs no rocket launch, military science or enemy kills.

## Choose a suit

Values below are for normal quality. Make each suit separately and keep the old one as a ready-to-wear loadout. The grids accept standard equipment, and you can put the new devices in vanilla modular and power armor.

| Suit | Grid | Inventory | Best use |
| --- | --- | --- | --- |
| ![Millwright's suit](../mod/graphics/icons/er-work-suit.png) **Millwright's suit** | 5×5 | +5 slots | Scout ore patches and inspect furnace lines. Light physical protection and 50% fire resistance. |
| ![Mobile engineering armor](../mod/graphics/icons/er-mobility-armor.png) **Mobile engineering armor** | 6×8 | +20 slots | Once you have precision frames and batteries, carry a roboport, power supplies and building materials. |
| ![Heavy engineering exosuit](../mod/graphics/icons/er-engineering-exosuit.png) **Heavy engineering exosuit** | 10×10 | +50 slots | Move whole production lines. It resists 80% of fire damage and 45% of acid damage. Save room for shields near acid pools. |

Free up the extra inventory slots before switching to a smaller suit. Stored charge, fuel and equipment stay with the old armor. The speed bonus comes from powered boots.

## Three jobs on a small grid

Here's a way to refit your first suit with later equipment. Each letter is one tile. The four 2×2 blocks on the left each hold one device. The right column holds two pairs of boots. The bottom row contains five separate flywheels.

```text
H H R R B
H H R R B
S S P P B
S S P P B
F F F F F
```

| Device | Size | Normal-quality performance |
| --- | --- | --- |
| H · Backpack heat engine | 2×2 | Burns chemical fuels such as coal or solid fuel. Delivers 120 kW at 80% efficiency. |
| F · Flywheel cell | 1×1 | Stores 3 MJ and charges or discharges at up to 600 kW. Fits small gaps and covers short bursts. |
| B · Servo boots | 1×2 | Each pair draws 50 kW and adds 7% movement speed. Multiple pairs stack. |
| R · Field roboport | 2×2 | Directs up to 6 construction robots in a 24-tile radius. Two 500 kW charging stations and a 12 MJ buffer. |
| S · Pulse shield | 2×2 | Holds 80 shield points. Each point costs 25 kJ, with up to 600 kW input. A full recharge takes 2 MJ. |
| P · Solar concentrator | 2×2 | Peaks at 200 kW at noon on Nauvis and shuts down at night. No connection to the factory's optical network is needed. |

- **Scouting.** Before you have the roboport and shield, use those spaces for another engine and two more pairs of boots. Four pairs give you 28% extra speed, leaving 40 kW to spare while running. Fuel both engines.
- **Line work.** Carry six construction robots and a stack of power poles. Wait for the port to store at least 1 MJ, then place a pole ghost 20 tiles away. Flywheels help when the robots return to charge. For a dense build, replace the shield with a standard personal roboport to send more robots at once.
- **Defense.** Replace the port with a second shield for 160 points of protection. Both shields together can draw 1.2 MW while recovering. The engine and concentrator peak at 320 kW combined. Charge the flywheels first, and bring larger batteries and more generation for sustained damage.

## Research route

After mobile engineering armor, you can pursue the port, concentrator, shield and heavy exosuit independently. Costs are per card at the default multiplier. After researching Precision engineering, select **Mechanical card production** in a Mechanical Assembler. Each batch turns one precision frame, 6 iron gear wheels and 3 advanced circuits into one engineering data card.

| Technology | Prerequisites | Cost per card |
| --- | --- | --- |
| Millwright's suit | Electrification | 60 red and green cards |
| Mobile engineering armor | Millwright's suit, precision engineering and batteries | 180 red, green and blue cards |
| Field roboport | Mobile engineering armor and construction robotics | 150 red, green and blue cards |
| Portable solar concentration | Mobile engineering armor and industrial optics | 250 red, green and blue cards plus engineering data cards |
| Pulse shield | Mobile engineering armor and Superconducting magnets (cryogenics and electromagnetism) | 300 red, green and blue cards plus engineering data cards |
| Heavy engineering exosuit | Mobile engineering armor, particle acceleration and yellow cards | 900 red, green, blue and yellow cards plus engineering data cards |

## Build a mobile workshop

For the first exosuit, set aside **40 high-energy material matrices, 75 precision structural frames, 100 superconducting wires, 60 processing units, 80 low density structures and 8 industrial electric motors**. Craft one by hand or in an assembler to complete Exosuit field fitting. Everyone on the team gains 2 tiles of building and interaction range, even after changing suits.

Extended reach requires the fitting, all three equipment branches, the ground trial technology and purple cards. Its three levels use red, green, blue, purple and yellow cards plus engineering data cards, costing **1,000, 3,000 and 9,000** of each in turn. Every level adds one tile of building and interaction range and 20% handcrafting speed. Including the fitting, the total is **+5 tiles to building and interaction range and +60% handcrafting speed**. Robot coverage still depends on the equipment in your grid.
