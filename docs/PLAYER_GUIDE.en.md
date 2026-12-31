# Player guide

[Engineering Revolution](../README.en.md) / Player guide · [简体中文](PLAYER_GUIDE.md)

Choose **Freeplay** to build from scratch. To take apart a working production line, try the [Interactive Sandbox](#interactive-sandbox). On Windows you can start either mode from a [separate play profile](#separate-play-profile).

## From hand-gathering to your first automated line

Freeplay **does not gift pre-built prime movers, mining drills, or furnaces** (vanilla burner drills and stone furnaces are retired). Instead, you land wearing an **Emergency Engineering Suit** pre-fitted with solar panels, a fully charged 20 MJ battery, and a starter personal roboport, plus 10 wear-free construction robots and 10 repair packs so personal blueprint layout and trial-and-error work from tick 0. The crashed spaceship and debris wrecks are passive salvage containers with zero power, crafting, or charging functions — loot them or preserve the ship untouched as a monument.

### Zero-metal anti-deadlock opening (even inland with zero metal)

Every core starter machine has an alternate wood/stone fallback recipe (marked with a wood or stone corner badge) that outputs the **exact same entity**:

1. **Wind-powered mining**: Harvest wood and stone by hand to craft a **Small Wind Turbine** (90 RPM, 15 N·m), **Drive Shafts**, and a **Mechanical Mining Drill** (12 N·m). Connect the turbine's West/East/South shaft flange to drills placed on iron, copper, and coal deposits for continuous fuel-free mining.
2. **Separated heat & smelting**: Craft a **Starter Firebox** (max 450°C), **Industrial Heat Pipes**, and a **Basic Heat Smelter** (min 350°C). Place the smelter directly against the firebox or link them via heat pipes, burn wood or coal to cross 350°C, and manually transfer your first mined ore batches to smelt iron and copper plates (smelting 10 iron plates naturally triggers Thermal Practice and unlocks Thermal Science Cards `T`).
3. **Hand-crafted Mechanical Science & continuous logistics**: Turn your first iron plates into gears and metal rods to hand-craft **10 Mechanical Science Cards (`M`)**. Connect a **Unified Research Center** to your wind shaft and research **Continuous Belt & Shaft-Driven Logistics** (`er-continuous-logistics`) to unlock **unpowered** transport belts, underground belts, and splitters alongside W/E pass-through shaft-powered **Mechanical Pass-Through Inserters** (powering one end drives the entire row, drawing torque only while swinging).

## Eight flat discipline cards & electrification

- Research uses **8 flat, tierless discipline science cards** (Mechanical `M`, Thermal `T`, Material `A`, Fluid `F`, Chemical `H`, Electrical `E`, Optical `O`, Control `C`). `M` is hand-craftable from tick 0; the other seven unlock automatically via engineering-practice milestones once their prerequisite discipline tech is reached (`T`: smelt 10 iron plates from tick 0; `A`: smelt 5 steel plates after Alloy Smelting; `F`: produce 500 steam after Steam Engineering; `H`: craft 5 sulfur after Distillation Processing; `E`: build 1 shaft generator after Electrification; `O`: craft 5 optical glass blanks after Optical Glassmaking; `C`: craft 10 electronic circuits after Electrification).
- The **Unified Research Center** accepts all 8 cards and requires external mechanical shaft rotation (60 RPM = 1.0x researching speed; pauses cleanly at 0 RPM). Technologies consume only the cards matching their disciplines, leaving Optics and Control completely optional on the path to orbital rocket launch.
- Scale up with 2:1 gearboxes, shoreline waterwheels and excavated millraces, heat-pipe steam engines, or internal combustion engines, then unlock electrification to transmit power long-distance via shaft alternators and industrial electric motors (with deliberate conversion losses and zero downstream rebuilds).

**To check supply**, hover over a Unified Research Center and read **Made / used** under **Surface · last minute**. The figures cover your team’s production and consumption across all qualities on that surface. A reading of `4 / 6` means you used two more cards than you made in the last minute. Stocks or imports can cover the difference.

## Reading the machines

| What you see | What to check |
| --- | --- |
| Green square in Alt mode | The machine is running. Flywheels also light up while charging or discharging. |
| Amber dash | Standby. Check the recipe, input and output space. A power source may be waiting for demand. |
| Red vertical bar | Power shortage. Check the shaft and clutch, steam supply or electric grid as appropriate. |
| Inspector stays on the last machine | Devices with controls pin automatically. Unpin the panel or click its target button and hover briefly over a new machine. |

The **book** button at the top left opens the Engineering Handbook. **Next step** follows your research and working equipment. You can also browse the main route, side routes and milestones. Press **Esc** to close it. Milestones record team discoveries. Research progresses independently.

After electrification, the **wrench** opens [Engineering tenders](PROJECTS.en.md). The 13 topics unlock progressively. Bids are optional, with one active bid per team. You keep the goods. Closing the board leaves the timer running. Hover over the wrench to track progress.

## Interactive Sandbox

Go to **Singleplayer → New game → Mod scenarios** and select **Engineering Revolution — Interactive Sandbox**. It has a separate save, unlocked research and automatic supply and collection. You’ll need to rebuild any equipment you remove.

Exit vehicles and remote view before picking a stop in the **Workshop guide** at the top left. A yellow ring marks the control. Select the same stop to locate it again. At **Shafts**, disengage and re-engage the clutch below the wheel and watch the upper gear assembler. At **Defense**, click **Add exhaust** and watch the tower reduce local pollution. Targets appear only on request.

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
| 工程革命 · 标准开局 | A fresh start from `Riverside.zip` with standard terrain and enemies. Save your progress under a new name. |
| 工程革命 · 继续游戏 | The profile’s main menu, where you can continue your own save. |
| 工程革命 · 互动沙盒 | The demonstration factory. |

By default only the base game and Engineering Revolution are enabled. Append `-SpaceAge` for Quality, Elevated Rails and Space Age, or `-Seed` followed by a different map seed. Use `-PackageOnly` to build just the mod archive. Choose a new directory for each profile.

## Mod settings

| Scope | Settings and defaults |
| --- | --- |
| Per player | Engineering inspector defaults to **Hover or open**. Choose **Open only** or **Off**. In Open only mode, the target button can select a machine without a window. |
| Per player | Range and path overlays are on. The default overlay radius is 32 tiles, adjustable from 8 to 96. |
| Map | Mechanical networks update every 15 ticks by default. Values from 1 to 60 are allowed. Lower values respond faster. |
| Startup | Machine RPM Cap defaults to 0 (uncapped). Replace Main Menu Simulations is on. Disabling it mixes mod scenes with the regular rotation. |

## Further help

[Troubleshooting](REFERENCE.en.md) · [Defense, pollution and interlocks](DEFENSE.en.md) · [Armor and portable equipment](ARMOR.en.md) · [Engineering tenders](PROJECTS.en.md)

<details>
<summary>Content list and late-game guides (spoilers)</summary>

The ground endgame centers on a **four-building modular launch complex**: the **Rocket Stage Assembly Bay** (`5×5`, manufacturing modular rocket stages and orbital science payloads from common `[CORE]` materials, with optional aluminum and titanium-superalloy high-yield routes), **Propellant Umbilical Tower** (`3×3`, conditioning rocket fuel into piped conditioned propellant, with an optional sub-zero coolant route), **Launch Control & Telemetry Center** (`3×3`, standing powered within 24 tiles to arm the pad while receiving and decoding orbital telemetry packages into multi-discipline science cards), and **Modular Heavy Launch Pad** (`9×9`, integrating 20 rocket stages and 2,000 conditioned propellant).

Your **first successful rocket launch** from the Modular Heavy Launch Pad wins the ground campaign (optics, circuit/ONI control, cryogenics, specialty alloys, and particle acceleration remain completely optional; when Space Age is enabled, the launch pad dispatches directly to orbital platforms without overriding Space Age’s end-of-game victory). After winning, sustain automated repeatable launches and feed the five multi-discipline infinite technologies to benchmark long-term megastructure throughput. [Resource and time estimates](BALANCE.en.md) explain the planning assumptions.

</details>
