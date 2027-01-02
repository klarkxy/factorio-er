# Player guide · 0.2.0

[Factorio: Megastructures](../README.en.md) · [简体中文](PLAYER_GUIDE.md) · [Troubleshooting](REFERENCE.en.md)

Start a Freeplay map to build from scratch. To experiment with a working line first, try the [Interactive Sandbox](#interactive-sandbox). On Windows a [separate play profile](#separate-play-profile) can launch either mode.

## First automatic line

Your kit contains a Small Wind Turbine, six Drive Shafts, a Mechanical Mining Drill, a Starter Firebox, two Industrial Heat Pipes and a Basic Heat Smelter. Your suit has solar panels, a charged battery and a construction harness. You also have ten construction robots and ten repair packs. Salvaging the wreck is optional.

1. **Start on iron.** The mechanical tab groups drives, loads and connections in separate rows. Hold the drill to check coverage and place it facing north on iron ore. Place a north-facing turbine on its left, leaving one tile for a shaft. Put a chest at the north output.
2. **Light the fire.** Place the firebox against the smelter or connect them with the two pipes. Put one coal into the firebox and iron ore into the furnace. Smelting begins at 350 °C. Smelt ten iron plates to unlock heat pipes and thermal cards. Lost the kit? Mine ten stone by hand, rebuild the firebox and furnace, and place them side by side.
3. **Research belt logistics.** At default cost, set aside **27 iron plates, two copper plates and two shafts**. Spend 14 iron plates, both copper plates and the shafts on the Unified Research Center. Turn the remaining 13 iron plates into five gears and six rods. Make five mechanical cards, keeping one spare rod. Drive the center from a shaft, select belt logistics and insert the cards.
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

- **First steam branch.** Transmission costs eight M cards. After transmission and thermal practice, spend 35 M and 35 T on steam engineering. A north-facing boiler takes water from either side, heat from the south and sends steam north. Bring its heat inlet to 165 °C.
- **First steel.** Research crushing and forced draft, then alloy smelting. Connect a Forced-Draft Combustion Chamber to an Industrial Alloy Smelter and feed iron plates. Steel requires 750 °C. A starter firebox tops out at 450 °C. Crush stone on a separate line and smelt the sand into glass.
- **First long-distance drive.** Thermal practice and precision machining lead to electrification. Connect a shaft to a generator, run poles to a motor and keep a short shaft in the workshop. Wind or steam can drive that same generator.

- **Endgame quality.** With Quality enabled, quality modules require both industrial modules and the launch complex. Normal quality is sufficient for launch. Sorting and higher yields can wait until you want to optimize a working factory.
- **Optional late-game specialties.** Industrial Fission Reactors (40 MW base, +100% neighbor bonus, non-destructive SCRAM at ≥ 940 °C) and Cryogenic Magnetic-Confinement Fusion Reactors (10 MW + brine + water + ≤ −20 °C coolant → 500 °C steam, non-destructive quench protection) supply high-density energy; Regulated Bioreactors run at 2× speed and +25% yield in the 25–75 °C warm window while scrubbing local pollution (> 80 °C safe sterilization trip); Catalytic Fine Chemistry and cooled focused lithography (+15% speed) feed back into core production. None are required for first launch.

**Recovering ore.** A crusher takes four mineral tailings and four iron or copper ore and returns five ore of the selected kind. Send four back and one to the furnace. Without tailings, send ore straight to smelting. Older layouts with only an ore input can add a tailings feed or bypass this machine.

## When a machine stops

Hover to read the native right-hand status, production and engineering values. Point at a machine and press **Alt + I** to pin details, troubleshooting and controls. Press again to close. You can also click a component that has no configuration window of its own.

| Symptom | What to check first |
| --- | --- |
| Whole row slows down | Compare shaft speed and torque. Disconnect a secondary line. If two gearbox paths form a loop, check their overall ratios |
| Only one machine stops | Check recipe, inputs, output space and enable conditions. For a smelter check its own temperature |
| Cards present, research idle | Verify every required card and the shaft speed. Statistics from the last minute cover your team on this surface across all qualities |
| Protective trip | Restore power, cooling or reflux as indicated and watch the recovery reading. Keep heat and byproduct outlets working |

After electrification the wrench opens [Engineering Commissions](PROJECTS.en.md). One commission can run per team. Closing the panel leaves its clock running. You keep the goods and can skip commissions entirely.

## Launch complex

After catalytic chemistry, pursue aerospace structures and rocket propulsion in either order. Industrial electronics is the third prerequisite for the Modular Rocket Launch Complex. At default cost the complex requires **850 each of M, A, T, F, H and E**, or 5,100 cards. Normal quality and ordinary materials suffice. Wiring, optics, cryogenics, specialty alloys, nuclear power and particle acceleration remain optional. See the [card and fuel budget](BALANCE.en.md).

| Facility | First launch setup |
| --- | --- |
| Rocket Stage Assembly Bay · 5×5 | Pipe lubricant into a side port. Each standard stage takes 5 low density structures, 2 precision frames, 2 steel plates and 20 lubricant. Prepare a separate telemetry payload |
| Propellant Umbilical Tower · 3×3 | Condition 2 rocket fuel and 50 water into 100 propellant. Connect the outlet to the center of the pad’s south, west or east side |
| Launch Control & Telemetry Center · 3×3 | Same team and surface, within 24 tiles of the pad, center to center. Maintain power and satisfy any enable conditions. For telemetry, select decoding or recovery in advance and leave room in the input |
| Modular Heavy Launch Pad · 9×9 | Connect power and insert stages. Each integration takes 100 propellant. Without productivity bonuses, plan for 20 stages and 2,000 propellant. At 20/20 check cargo and launch settings |

**In the base game or with Quality alone**, load an Orbital Telemetry Payload. The first successful launch wins and you can continue playing. **With Space Age**, deliver cargo to platforms. The launch counts as a ground milestone. The final objective remains reaching the solar system edge.

Keep supplying the pad for repeat launches. Decode each telemetry package for 2 of each of the six core cards. Launch complex research leads to five infinite technologies, some with additional specialty prerequisites.

## Interactive Sandbox

Go to **Singleplayer → New game → Mod scenarios** and select **Factorio: Megastructures — Interactive Sandbox**. It has a separate save, unlocked research and automatic supply and collection. You’ll need to rebuild any equipment you remove.

Exit vehicles and remote view, then pick a stop in the **Workshop guide** at the top left. Select the same stop again to return.

- **Wind-powered opening.** Follow the shaft from the turbine to the drill. Trace fuel to the firebox and ore to the smelter. Compare the readings at the source and the machine.
- **Stop 6 · Launch complex.** Follow stages out of the assembly bay and propellant out of the tower. Watch launch control authorize the pad, then compare the launch count before and after liftoff. Stay for the next rocket. If assembly stalls, check [control, stage and propellant supply](REFERENCE.en.md#launch-complex-and-commissions).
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
| Per player | The inspector defaults to the native tooltip with manual details. Alternatives open details on interaction, on hover or interaction, or turn off the inspector. |
| Per player | Range and path overlays are on. The default overlay radius is 32 tiles, adjustable from 8 to 96. |
| Map | Mechanical networks update every 15 ticks by default. Values from 1 to 60 are allowed. Lower values respond faster. |
| Startup | Machine RPM Cap defaults to 0 (uncapped). Replace Main Menu Simulations is on. Disabling it mixes mod scenes with the regular rotation. |

## Further help

[Troubleshooting](REFERENCE.en.md) · [Defense and pollution](DEFENSE.en.md) · [Armor and equipment](ARMOR.en.md) · [Optional commissions](PROJECTS.en.md) · [Launch research and industrial costs](BALANCE.en.md)
