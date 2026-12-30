# Player guide

[Engineering Revolution](../README.en.md) / Player guide · [简体中文](PLAYER_GUIDE.md)

Choose **Freeplay** for a first run. Your starting kit adds a Shoreline Waterwheel, two Mechanical Assemblers, eight Drive Shafts and a Mechanical Blower. Look for a straight stretch of shoreline.

## Getting a machine running

Hover over a machine. Check its RPM in the inspector at the top left, then look at the shaft ports highlighted on the ground. Two machines can touch without their ports lining up.

<details>
<summary>The wheel won’t fit or the shaft won’t connect</summary>

Press R to turn the wheel so the paddles reach over water and the body rests on land. In the diagram, water is to the north. Orange squares mark the shaft ports. The wheel has ports on the west, east and south. A north-facing assembler has one in the middle of each side facing east and west.

![The east port of the wheel meets the west port of the first assembler. Both assemblers sit flush in the same row.](images/shaft.svg)

Where the bank allows, place all three machines edge to edge. Fill any gaps with Drive Shafts rotated parallel to the row. Set a recipe, supply ingredients and leave room for the output.

</details>

<details>
<summary>Adding a second assembler slows the first one down</summary>

Connect just the wheel and the two assemblers. Make gears in one and pipes in the other. Stop feeding the pipe assembler and watch the RPM on the gear assembler.

At default settings the wheel supplies 120 RPM. Two busy machines get 60 RPM each, enough for base speed. A machine with no ingredients or a full output still transmits power, leaving all 120 RPM for its neighbour. A blower on the same shaft also takes a share.

</details>

<details>
<summary>How do I research anything without electricity?</summary>

Build a standard lab, insert automation science packs and select Mechanical Transmission & Power Splitting. The basic lab runs off grid.

</details>

<details>
<summary>The inspector is stuck on another machine</summary>

Machines with buttons pin the panel so you can move the pointer over to the controls. Close it with the button at the top right or open another machine’s interface.

</details>

## Installation paths

Copy only the repository’s `mod` directory. After renaming it, you should see `info.json` directly inside the following folder. If you see another `mod` folder, move its contents up one level.

| System | Default destination |
| --- | --- |
| Windows | `%APPDATA%\Factorio\mods\engineering-revolution` |
| Linux | `~/.factorio/mods/engineering-revolution` |
| macOS | `~/Library/Application Support/factorio/mods/engineering-revolution` |

The [manifest](../mod/info.json) requires `base >= 2.1.0`. The recorded tests used 2.1.28. Quality and Space Age are optional. The overhaul changes vanilla research prerequisites, so keep a separate copy if you experiment with an existing save.

## Mod settings

| Setting | Default | Effect |
| --- | --- | --- |
| Machine RPM Cap | 0 | Startup. Zero leaves RPM uncapped. Positive values limit each machine. |
| Replace Main Menu Simulations | On | Startup. Turning this off mixes mod scenes with existing ones. |
| Mechanical Network Update Interval | 15 ticks | Map-wide. Lower values respond faster. Range 1–60 ticks. |
| Show Entity Range & Path Overlays | On | Per player. Show ground markings on selection. |
| Selection Overlay Radius | 32 tiles | Per player. Drawing radius from 8 to 96 tiles. |

## Further help

[Troubleshooting by symptom](REFERENCE.en.md) (later equipment and solutions) · [Final trial figures](TRIAL.en.md) (full spoilers)

<details>
<summary>Explore a working factory in the sandbox (includes late-game builds)</summary>

Go to Singleplayer → New game → Mod scenarios and choose Engineering Revolution — Interactive Sandbox (`er-sandbox`). It runs separately from your Freeplay save.

Try disengaging the clutch in the northwest row. The north has steam and heat, the northeast has a generator and a remote mine. Find metallurgy, distillation and heat exchange in the southwest, and optics, magnets, an accelerator ring and the trial hub in the southeast.

</details>
