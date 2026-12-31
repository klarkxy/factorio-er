# Player guide · 0.1.1

[Factorio: Megastructures](../README.en.md) · [简体中文](PLAYER_GUIDE.md) · [Troubleshooting](REFERENCE.en.md)

Start a Freeplay map to build from scratch. To experiment with a working line first, try the [Interactive Sandbox](#interactive-sandbox). On Windows a [separate play profile](#separate-play-profile) can launch either mode.

## First automatic line

You land in an Emergency engineering suit with solar panels, a charged battery and a Starter construction harness. Your inventory includes 10 construction robots and 10 repair packs. The wreck is optional salvage. You start without a drill or a furnace.

1. **Mine with wind.** Short on metal? Look for recipes marked with wood or stone. One Small Wind Turbine, one Drive Shaft, one Mechanical Mining Drill, one Starter Firebox and one Basic Heat Smelter take **28 wood and 54 stone** together. Include a wooden chest and a wood-and-stone research center for **44 wood and 68 stone in total**. Fuel is extra. Face the drill north over iron ore. Place the north-facing turbine to its left with a one-tile gap. Connect the middle side ports with the shaft and put a chest above the drill.
2. **Separate fuel and ore.** Place the firebox and smelter edge to edge or connect them with an Industrial Heat Pipe. Feed wood or coal to the firebox. Carry ore to the smelter. At **350 °C in the smelter**, you can make iron plates, copper plates or stone bricks. Smelt 10 iron plates to unlock thermal cards. Salvaged plates do not count.
3. **Drive research.** Keep smelting. At default cost **the first 10 mechanical cards take 45 iron plates** if you make all 20 gears and 10 metal rods yourself. Handcraft the cards. Connect the Unified Research Center to the turbine’s other side, select **Continuous Belt & Shaft-Driven Logistics** and insert the cards. Research needs an active project and a turning shaft.
4. **Automate handling.** Belts need no power. Line up pass-through inserters facing the same way and drive the row from either end. Feed ore from a belt, clear the plate output and arrange fuel delivery to the firebox.

Try running the drill and research center on one shaft. Limit the ore chest to one open slot. Once it fills and the drill stops, begin research and take the ore out. Compare **shaft speed, torque and research progress**. If both machines slow down, try a shorter shaft, a separate drive or a second turbine. In a straight row keep small turbine centers at least 5 tiles apart to avoid wake loss.

## Research and expansion

Open the book at the top left. **Next step** skips research your team has completed. **First rocket** previews one possible order. Independent projects can run in parallel. **Milestones** record discoveries. Press **Esc** to close the book. Factorio’s native **Tips and Tricks** panel also includes 6 live interactive real-rule simulations (mechanical drive, thermal tiers, optical routing, cryogenic loop, fission SCRAM and bioreactor warmth).

The Unified Research Center accepts eight discipline cards. Supply only those listed for the selected technology. Base speed is 60 RPM. Mechanical cards are available immediately. For other disciplines, complete any prerequisite listed below and perform the indicated action.

| Card | Unlock | One production route |
| --- | --- | --- |
| Mechanical M | From the start | Gears and rods, by hand or in a Mechanical Assembler |
| Thermal T | Smelt 10 iron plates | In a Mechanical Assembler, use 2 copper plates, 1 heat pipe and 1 coal for 2 cards |
| Material A | Produce 5 steel plates after alloy smelting | Steel, copper and stone bricks in an assembler or crusher |
| Fluid F | Produce 500 steam after steam research | Pipes, gears and steam. Feed steam from the north into a north-facing Mechanical Assembler |
| Electrical E | Build 1 shaft-driven generator after electrification | Electronic circuits, coils and copper plates in an assembler or lathe |
| Chemical H | Produce 5 sulfur after distillation | Sulfur, glass sheets and petroleum gas or coal gas. Match the recipe to the gas |
| Optical O · optional | Make 5 optical glass blanks after optical glassmaking | Glass blanks, steel and copper plates in a beam-driven processor |
| Control C · optional | Make 10 electronic circuits after electrification | Electronic circuits, bearings and copper cable in an assembler or lathe |

- **First steam branch.** Mechanical transmission costs 15 M cards. Steam research requires that technology and thermal practice, then 25 each of M and T by default. Face the boiler north. Water enters from either side, heat from the south and steam leaves north. The heat inlet needs 165 °C.
- **First steel.** Research crushing and forced draft, then alloy smelting. Connect a Forced-Draft Combustion Chamber to an Industrial Alloy Smelter and feed iron plates. Steel requires 750 °C. A starter firebox tops out at 450 °C. Crush stone on a separate line and smelt the sand into glass.
- **First long-distance drive.** Steam and precision machining lead to electrification. Drive a generator, run poles to a motor and reconnect the existing workshop shaft. Waterwheels, combustion engines and flywheels are optional.

- **Optional late-game specialties.** Industrial Fission Reactors (40 MW base, +100% neighbor bonus, non-destructive SCRAM at ≥ 940 °C) and Cryogenic Magnetic-Confinement Fusion Reactors (10 MW + brine + water + ≤ −20 °C coolant → 500 °C steam, non-destructive quench protection) supply high-density energy; Regulated Bioreactors run at 2× speed and +25% yield in the 25–75 °C warm window while scrubbing local pollution (> 80 °C safe sterilization trip); Catalytic Fine Chemistry and cooled focused lithography (+15% speed) feed back into core production. None are required for first launch.

**Recovering ore.** A crusher takes four mineral tailings and four iron or copper ore and returns five ore of the selected kind. Send four back and one to the furnace. Without tailings, send ore straight to smelting. Older layouts with only an ore input can add a tailings feed or bypass this machine.

## When a machine stops

Hover over it. Read **Live Engineering Readings** and **Next-Step Troubleshooting** on the left. Machines with controls pin automatically. Click **Switch** and hover over another target, including a shaft or heat pipe without a separate window.

| Symptom | What to check first |
| --- | --- |
| Whole row slows down | Compare shaft speed and torque. Disconnect a secondary line. If two gearbox paths form a loop, check their overall ratios |
| Only one machine stops | Check recipe, inputs, output space and enable conditions. For a smelter check its own temperature |
| Cards present, research idle | Verify every required card and the shaft speed. Statistics from the last minute cover your team on this surface across all qualities |
| Protective trip | Restore power, cooling or reflux as indicated and watch the recovery reading. Keep heat and byproduct outlets working |

After electrification the wrench opens [Engineering tenders](PROJECTS.en.md). One contract can run per team. Closing the panel leaves its clock running. You keep the goods and can skip tenders entirely.

## Launch complex

Research Aerospace Structural Frames & Stage Assembly and Rocket Propellants & Umbilical Conditioning alongside Industrial Electronics. The two paths meet at **Modular Rocket Launch Complex**, which costs 250 each of M, A, T, F, H and E by default. Ordinary materials and normal quality work. You can skip circuit wiring, optics, cryogenics, specialty alloys, nuclear power and particle acceleration.

| Facility | First launch setup |
| --- | --- |
| Rocket Stage Assembly Bay · 5×5 | Pipe lubricant into a side port. Each standard stage takes 5 low density structures, 2 precision frames, 2 steel plates and 20 lubricant. Prepare a separate telemetry payload |
| Propellant Umbilical Tower · 3×3 | Condition 2 rocket fuel and 50 water into 100 propellant. Connect the outlet to the center of the pad’s south, west or east side |
| Launch Control & Telemetry Center · 3×3 | Same team and surface, within 24 tiles of the pad, center to center. Maintain power and satisfy any enable conditions. For telemetry, select decoding or recovery in advance and leave room in the input |
| Modular Heavy Launch Pad · 9×9 | Connect power and insert stages. Each integration takes 100 propellant. Without productivity bonuses, plan for 20 stages and 2,000 propellant. At 20/20 check cargo and launch settings |

**In the base game or with Quality alone**, load an Orbital Telemetry Payload. The first successful launch wins and you can continue playing. **With Space Age**, deliver cargo to platforms. The launch counts as a ground milestone. The final objective remains reaching the solar system edge.

Keep supplying the pad for repeat launches. Decode each telemetry package for 2 of each of the six core cards. Launch complex research leads to five infinite technologies, some with additional specialty prerequisites. Joint trials have no effect on victory.

## Interactive Sandbox

Go to **Singleplayer → New game → Mod scenarios** and select **Factorio: Megastructures — Interactive Sandbox**. It has a separate save, unlocked research and automatic supply and collection. You’ll need to rebuild any equipment you remove.

Exit vehicles and remote view, then pick a stop in the **Workshop guide** at the top left. Select the same stop again to return.

- **Wind-powered opening.** Follow the shaft from the turbine to the drill. Trace fuel to the firebox and ore to the smelter. Compare the readings at the source and the machine.
- **Stop 6 · Launch complex.** Follow stages out of the assembly bay and propellant out of the tower. Watch launch control authorize the pad, then compare the launch count before and after liftoff. Stay for the next rocket. If assembly stalls, check [control, stage and propellant supply](REFERENCE.en.md#launch-complex-and-tenders).
- **Other workshops.** Open and close the clutch at the shaft demonstration. In the defense area, add exhaust to test scrubbing. Targets appear only on request.

## Installation paths

The [manifest](../mod/info.json) lists the current version and dependencies. Factorio 2.1 is required. Quality and Space Age are optional. Research prerequisites change, so start a fresh Freeplay map or make a separate copy of an existing save before trying it.

When installing from source, copy just the repository’s `mod` folder and rename it. You should see `info.json` directly inside the destination below.

| System | Default destination |
| --- | --- |
| Windows | `%APPDATA%\Factorio\mods\engineering-revolution` |
| Linux | `~/.factorio/mods/engineering-revolution` |
| macOS | `~/Library/Application Support/factorio/mods/engineering-revolution` |

## Separate play profile

On Windows with the Steam edition of Factorio installed, [prepare_play.ps1](../tools/prepare_play.ps1) can create an isolated profile. Run the following in PowerShell 7.2 or later from the repository root. Enter the full path to the executable and choose a new destination directory that **does not yet exist**.

```powershell
$game = Read-Host 'Full path to factorio.exe'
$dest = Read-Host 'Full path for a new play profile'
.\tools\prepare_play.ps1 -FactorioExe $game -Destination $dest
```

The script packages the mod using the manifest, creates and test-loads a starting save, then checks the sandbox. It uses your existing game executable. The new folder holds mods in `mods`, configuration and the starting map in `start`, and personal saves under `profile/saves`. Your regular mods, settings and saves stay separate.

The profile starts in Simplified Chinese. Its shortcuts have Chinese labels.

| Shortcut | What it opens |
| --- | --- |
| 异星工厂：巨构 · 标准开局 | A fresh start from `Riverside.zip` with standard terrain and enemies. Save your progress under a new name. |
| 异星工厂：巨构 · 继续游戏 | The profile’s main menu, where you can continue your own save. |
| 异星工厂：巨构 · 互动沙盒 | The demonstration factory. |

By default only the base game and Factorio: Megastructures are enabled. Append `-SpaceAge` for Quality, Elevated Rails and Space Age, or `-Seed` followed by a different map seed. Use `-PackageOnly` to build just the mod archive. Choose a new directory for each profile.

## Mod settings

| Scope | Settings and defaults |
| --- | --- |
| Per player | Engineering inspector defaults to **Hover or open**. Choose **Open only** or **Off**. In Open only mode, the Switch button can select a machine without a window. |
| Per player | Range and path overlays are on. The default overlay radius is 32 tiles, adjustable from 8 to 96. |
| Map | Mechanical networks update every 15 ticks by default. Values from 1 to 60 are allowed. Lower values respond faster. |
| Startup | Machine RPM Cap defaults to 0 (uncapped). Replace Main Menu Simulations is on. Disabling it mixes mod scenes with the regular rotation. |

## Further help

[Troubleshooting](REFERENCE.en.md) · [Defense and pollution](DEFENSE.en.md) · [Armor and equipment](ARMOR.en.md) · [Optional tenders](PROJECTS.en.md) · [Legacy joint trials](TRIAL.en.md) · [Research costs and historical estimates](BALANCE.en.md)
