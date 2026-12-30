# Player guide

[Engineering Revolution](../README.en.md) / Player guide · [简体中文](PLAYER_GUIDE.md)

Choose **Freeplay** to build from scratch. To take apart a working production line, try the [Interactive Sandbox](#interactive-sandbox). On Windows you can start either mode from a [separate play profile](#separate-play-profile).

## Make your first five gears

Freeplay gives you **one Shoreline Waterwheel, two Mechanical Assemblers, eight Drive Shafts and one Mechanical Blower**. In a standard single-player start, the first 12 iron plates are split between your inventory and the crash debris. Search the wreckage and set aside 10 plates for gears.

### Quick start with water to the west

On the default play profile map, look about 32 tiles west and 20 tiles south of spawn. On a different seed, find a straight bank with water to the west and land to the east.

1. Use **R** to face the wheel west. Keep the body on land with the paddles over water.
2. **Face both assemblers west too.** Place them one after the other north of the wheel. Keep all three centers in the same column, **three tiles from center to center**. The edges touch. Choosing a gear or pipe recipe preserves the orientation.
3. Give the first assembler 10 iron plates for gears and the second 2 for pipes. Leave the blower off the shaft. To see power sharing, feed both machines steadily, then stop feeding the pipe maker. At default settings the gear maker rises from 60 to 120 RPM.

If the shoreline forces a gap, fill it with straight shafts aligned with the row. Press **Alt** for indicator lights. Hover to see shaft ports on the ground and readings in the inspector on the left. If a loaded machine stalls, check whether the adjacent ports face each other.

<details>
<summary>What if the water is to the north?</summary>

Face all three machines north and line them up east to west. The wheel has ports on the east, west and rear edges. Each assembler has ports in the middle of the east and west sides. Orange squares mark the ports in the diagram.

![Water is at the top. The wheel and two assemblers touch in one horizontal row with their shaft ports aligned.](images/shaft.svg)

</details>

## From red cards to electricity

- Make **5 iron gears** by hand or machine to unlock automation tech cards (red). Craft them from gears and copper plates. Use a burner mining drill and a stone furnace to replenish iron and copper.
- Switch the second assembler to electronic circuits. Supply iron plates and copper cable. Making **5 electronic circuits** unlocks electronics, including inserters and small electric poles.
- Basic labs need no electricity. At default research cost, spend **10 red cards** on Mechanical Transmission & Power Splitting. Follow the main route through central heating, then spend **20 red cards** on steam power. Pneumatics is a separate branch.
- Steam power, steel processing and logistic tech cards (green) open up electrification. Later, use chemical tech cards (blue) to research precision engineering. Select **Mechanical card production** in your original assemblers to make engineering data cards.

**To check supply**, hover over a lab and read **Made / used** under **Surface · last minute**. The figures cover your team’s production and consumption across all qualities on that surface. A reading of `4 / 6` means you used two more cards than you made in the last minute. Stocks or imports can cover the difference.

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

The 51 placeable installations include 50 industrial machines and components plus the steam jet turret. The four core production items are the precision structural frame, superconducting wire, high-energy material matrix and engineering data card. There are also five fluids, two ammunition types, three suits and six types of grid equipment.

Pass the tier 1 joint trial to win. A rocket launch, purple and yellow cards, and military research are optional. [Resource and time estimates](BALANCE.en.md) explain the planning assumptions. See [Joint trial supplies](TRIAL.en.md) for each phase’s requirements.

</details>
