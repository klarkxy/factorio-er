<div align="center">

<img src="docs/images/banner.png" alt="Engineering Revolution Banner" width="100%" />

<br />

<img src="docs/images/logo.png" alt="Engineering Revolution Logo" width="128" />

# Engineering Revolution (工程革命)

**A Complete Ground-Industrial Overhaul Mod for Factorio 2.1**

[**简体中文**](README.md) · [**English**](README.en.md) · [**📖 Player Handbook (中文)**](docs/PLAYER_GUIDE.md) · [**Interactive 5-Zone Sandbox**](#try-everything-in-3-minutes-built-in-interactive-sandbox)

</div>

---

> *"To make your first stone furnace smelt faster, you aimed a mechanical blower at it. Hundreds of hours later, tracing that blower's drive shaft back to its power source takes you across half an industrial city you engineered yourself."*

## What Makes Engineering Revolution Different?

In many overhaul mods, "scaling up" means wading through dozens of tedious intermediate byproducts or tearing down yesterday's factory just to place "Assembler Mk2" and "Assembler Mk3" with bigger numbers.

**Engineering Revolution is built on a single promise: spatial engineering, energy coupling, and topology redesign—not recipe bloat—should be your primary path to order-of-magnitude productivity.**

You play on a single ground map with the classic Factorio iron, copper, gears, circuits, belts, trains, and bots you already know—but from minute one, how you generate, route, split, and recover energy transforms how your factory grows:

- **Zero Recipe Bloat**: Only **4** high-tier structural/scientific items and **5** continuous-temperature industrial fluids are added across the entire mod.
- **No Throwaway Tiers**: The **Shoreline Waterwheel** you build in your first five minutes remains your zero-fuel black-start insurance in the endgame; your early mechanical drive-shaft hub stays relevant all game long driving high-yield **Mechanical Hot Rolling Mills**.
- **Topology Creates Scale**: When you hit a bottleneck, you can always stamp down more machines—or you can isolate a protected blower branch with a **Mechanical Power Splitter**, chain side-by-side **Counter-Flow Heat Exchangers** for deep passive thermal crossover, or route a focused **High-Power Laser** backbone straight over your legacy workshops.

---

## Signature Structures Showcase

<div align="center">

| <img src="mod/graphics/entity/er-waterwheel.png" width="96" /><br />**Shoreline Waterwheel** | <img src="mod/graphics/entity/er-mechanical-assembler.png" width="96" /><br />**Mechanical Assembler** | <img src="mod/graphics/entity/er-combustion-chamber.png" width="96" /><br />**Combustion Chamber** | <img src="mod/graphics/entity/er-blast-furnace.png" width="96" /><br />**Continuous Blast Furnace** |
|:---:|:---:|:---:|:---:|
| Fuel-free 120 RPM shoreline drive<br />Reliable black-start backbone | Through-shaft W/E, logistics N/S<br />Active machines share RPM equally | 4 MW centralized coal heat core<br />Scales up to 12 MW under forced draft | 450°C heat-pipe molten tapping<br />+25% ore recovery into molten buses |
| <img src="mod/graphics/entity/er-heat-pump.png" width="96" /><br />**Industrial Heat Pump** | <img src="mod/graphics/entity/er-laser-emitter.png" width="96" /><br />**High-Power Laser Emitter** | <img src="mod/graphics/entity/er-accelerator-cavity.png" width="96" /><br />**RF Accelerator Cavity** | <img src="mod/graphics/entity/er-joint-trial-hub.png" width="96" /><br />**Ground Joint-Run Research Hub** |
| Chills coolant to -80°C while<br />co-generating 165°C steam on hot side | 48-tile wireless optical backbone<br />Doubles to 2.8 MW when cryo-cooled | Immediate linear target line or<br />multi-lap closed accelerator ring | Repeatable 3-phase load-switching<br />victory trial with deficit diagnostics |

</div>

---

## Your First 10 Minutes: How Your First Factory Grows

```text
Coal ──→ Combustion Chamber ━━ Heat Pipe ━━┳━━→ Central Thermal Smelter ←── Iron Ore
                ↑                          ┗━━→ Heat-Pipe Steam Boiler ←── Water
             Airflow                                    │ 165°C Steam
                ↑                                       ↓
       Mechanical Blower ════════════════════ Mechanical Steam Engine ══ Assembler ══ Assembler
                ║
      Shoreline Waterwheel (optional fuel-free black-start & backup drive)
```

1. **Forced-Draft Smelting**: Place a **Shoreline Waterwheel** (`120 RPM`) at the water's edge and run **Drive Shafts** to a **Mechanical Blower** aimed at your **Stone Furnaces**—smelting speed and coal burn climb together immediately.
2. **Shared-RPM Production Lines**: Line up **Mechanical Assemblers** side-by-side (`60 RPM = 1.0x` crafting speed). When one machine's output belt backs up, **it still conducts shaft power through its body** while automatically yielding 100% of its RPM share to its working neighbors!
3. **Centralized Heat & Steam Feedback**: Unlock **Centralized Thermal Engineering**, pivot your blower onto a **Combustion Chamber**, and feed **Industrial Heat Pipes** to both smelters and a **Heat-Pipe Steam Boiler**. The resulting steam drives a **Mechanical Steam Engine** (`306 RPM` at `165°C`), supercharging your entire shaft line!
4. **Instant Visual Feedback**: Hover or click any structure to open the compact top-left **Engineering Inspector** (live RPM share, heat, beam wattage, Tesla field, and primary bottleneck tips) along with crisp ground overlays for airflow cones, laser paths, magnetic zones, and shaft networks.

---

## The 10 Interconnected Engineering Domains

| Domain | What You Manipulate | Key Structures | How It Upgrades Existing Factories |
|---|---|---|---|
| **1. Thermal** | Heat conduction along native heat pipes & exhaust recovery | Combustion Chamber, Industrial Heat Pipe, Central Thermal Smelter, Heat-Pipe Steam Boiler, Thermal Accumulator, Waste Heat Recoverer | Retires per-furnace coal belts; captures up to 35% of high-temp furnace exhaust for medium-temp workshops |
| **2. Mechanical** | Pure shared RPM across connected active machines | Shoreline Waterwheel, Mechanical Assembler, Mechanical Mining Drill, Mechanical Steam Engine, Drive Shaft, Corner Gearbox Shaft, 4-Way Shaft Junction, Controllable Clutch, Mechanical Power Splitter, Inertial Flywheel | Direct-drive compact rows with zero belt spaghetti; protect critical blower branches with splitters and buffer surges with flywheels |
| **3. Pneumatic** | Directional airflow cones & routed air ducts | Mechanical Blower, Electric Industrial Fan, Airflow Duct, Thermal Cooling Fin | Snake one blower's draft around belts via Airflow Ducts to boost multiple furnaces or multiply heat-sink dissipation |
| **4. Power** | Demand-driven generation & remote motor restoration | Shaft-Driven Generator, Industrial Electric Motor, Electric Thermal Heater | **Idle electric grids draw 0 RPM from your main shaft!** Keep direct drive locally while wiring distant outposts to Industrial Electric Motors |
| **5. Continuous Metallurgy** | Centralized molten metal headers & direct part forming | Continuous Blast Furnace, Insulated Molten Pool, Continuous Casting Machine, Mechanical Hot Rolling Mill | Smelt ore at **+25% yield** into molten buses; direct-cast gears, pipes, and cables or hot-roll steel on mechanical shafts |
| **6. Reflux Chemistry** | Stacked distillation columns & overhead reflux ratios | Fractionating Distillation Stage, Overhead Reflux Condenser | Stack 2–4 stages with active Reflux Vapor for up to **+50% productivity** and toggle light/balanced/heavy product bias live |
| **7. Cryogenics** | Strictly conserved heat pumping & counter-flow exchange | Counter-Flow Heat Exchanger, Industrial Heat Pump, Induced-Draft Cooling Tower | Chain side-by-side counter-flow exchangers for zero-wattage `>midpoint` crossover; co-generate `-80°C` chilled Thermal Transfer Coolant and `165°C` steam |
| **8. Industrial Optics** | Factory-spanning laser beams, mirrors, splitters & lenses | High-Power Laser Emitter, Optical Reflector Mirror, Optical Beam Splitter, Optical Beam Combiner, Precision Focusing Lens, Optical Thermal Absorber, Optical Photovoltaic Receiver, Laser Optical Processor | Beam power and 1000°C heat right across legacy workshops without laying pipes; focused beams grant **+25% productivity** |
| **9. Electromagnetism** | Localized Tesla zones & cryo-superconducting coils | Electromagnetic Field Pole (3 T), Cryogenic Superconducting Coil (10 T), High-Gradient Magnetic Sorter, Electromagnetic Induction Furnace | Flameless high-speed induction smelting; chill Cryogenic Superconducting Coils below `0°C` for **10 T** fields (+30% ore enrichment & 500 MeV bends) |
| **10. High-Energy** | Immediate linear target lines & multi-lap accelerator rings | Particle Beam Injector, RF Accelerator Cavity, Beam Bending Magnet, Beamline Extractor, High-Energy Particle Target | Run a 1-cavity linear line (`35 MeV`) on day one for steel/uranium enrichment, then close a superconducting ring (`150–500 MeV`) shared across multiple extraction branches |

---

## Ground Endgame: The Full-Factory Joint-Run Trial

Instead of ending the game by passively waiting on a single rocket silo in a corner (the vanilla Rocket Silo remains available as an optional side project), Engineering Revolution culminates in a repeatable **Full-Factory Ground Joint-Run Trial**:

1. Construct the **5×5 Ground Joint-Run Research Hub** and connect bulk metals, **Precision Structural Frames**, Processing Units, **High-Energy Material Matrices**, **Engineering Experimental Data**, **Steam**, and **Thermal Transfer Coolant**.
2. Click **Start Trial Tier 1** in the Engineering Inspector to trigger a live 3-phase stress test (**Phase 1: Bulk Surge → Phase 2: Precision & Thermal Load Switch → Phase 3: Full Combined Peak**).
3. **Zero Destruction on Failure**: Buffer with **Thermal Accumulators** and **Inertial Flywheels**, shed secondary workshops with circuit **Clutches**, or overbuild dedicated trunk lines. If a supply line dips past the grace window, **nothing explodes or breaks**—the Hub logs the exact phase and missing resources so you can reinforce the bottleneck and retry anytime.
4. **Post-Victory Infinite Research**: Unlock **4 Infinite Engineering Technologies** powered directly in Research Labs by **Engineering Experimental Data**, plus Tier 2 (2×) and Tier 3 (4×) megastructure trials!

---

## Installation & Getting Started

### Compatibility
- **Factorio Version**: Requires **Factorio `2.1.28+`** (`base >= 2.1.0` only).
- **Optional Expansion Support**: **100% compatible** with or without `Space Age`, `Quality`, and `Elevated Rails`. No DLC is required to play the full overhaul.
- **Languages**: Complete **English (`en`)** and **Simplified Chinese (`zh-CN`)** localization.

### Install Steps (Windows / Linux / macOS)

1. Clone or download this repository:
   ```bash
   git clone https://github.com/klarkxy/factorio-er.git
   ```
2. Copy (or symlink) the **`mod`** subfolder into your Factorio `mods` directory as **`engineering-revolution`** (or `engineering-revolution_0.1.0`):
   - **Windows**: `%APPDATA%\Factorio\mods\engineering-revolution`
   - **Linux**: `~/.factorio/mods/engineering-revolution`
   - **macOS**: `~/Library/Application Support/factorio/mods/engineering-revolution`

   > **💡 Windows One-Command Local Deploy**: On Windows, you can run the opt-in helper script from the repo root to link `mod/` directly into `%APPDATA%\Factorio\mods`:
   > ```powershell
   > pwsh -File .\tools\deploy_local.ps1          # Create directory junction (recommended)
   > pwsh -File .\tools\deploy_local.ps1 -Copy    # Or install a standalone staged copy
   > pwsh -File .\tools\deploy_local.ps1 -Remove  # Cleanly remove tool-managed deployment
   > ```
3. Launch Factorio, ensure **Engineering Revolution** is enabled in the **Mods** menu, and start a new Freeplay world!

### Try Everything in 3 Minutes: Built-In Interactive Sandbox

Want to see all 10 engineering domains running live before starting a fresh campaign?

1. From the main menu, choose **Singleplayer → New game**.
2. Under **Mod scenarios**, select **`engineering-revolution / Engineering Revolution — Interactive Sandbox (er-sandbox)`**.
3. Walk across 5 live demonstration zones—toggle clutches, cycle power splitters, inspect true counter-flow crossover temperatures, watch a superconducting particle ring run, and trigger the Ground Joint-Run Trial Hub firsthand!

### Mod Settings

| Setting | Scope | Default | Description |
|---|---|---|---|
| **Machine RPM Cap** (`er-rpm-cap`) | Startup | `0` (Uncapped) | Caps maximum RPM per mechanical machine (`0` = uncapped pure sharing governed by belt, multi-product, and thermal limits; `60 RPM = 1.0x`) |
| **Replace Main Menu Simulations** (`er-replace-menu-simulations`) | Startup | `Enabled` | Showcases 3 live Engineering Revolution title-screen simulations (Shoreline Steam Workshop, Molten & Cryo Courtyard, Dusk Laser & Superconducting Ring) |
| **Mechanical Network Update Interval** (`er-mechanical-update-interval`) | Map Global | `15` ticks | Simulation cadence for shaft, airflow, and generator coupling (`15 ticks = 4 Hz`; keeps 1,000+ machine megabases well above 60 UPS) |
| **Show Entity Range & Path Overlays** (`er-show-selection-overlays`) | Per Player | `Enabled` | Draws live airflow cones, laser beam paths, magnetic field zones, and shaft network highlights on selection |
| **Selection Overlay Radius** (`er-overlay-range`) | Per Player | `32` tiles | Maximum rendering distance (`8–96` tiles) for live selection overlays |

---

## Guides & Developer Documentation

- 📘 **[Player Engineering Handbook (`docs/PLAYER_GUIDE.md`, 中文)](docs/PLAYER_GUIDE.md)** — Complete stage-by-stage progression walkthrough, layout patterns, and troubleshooting FAQ.
- 🔧 **Developer & Contributor Docs**: Internal design notes, architecture contracts, and headless benchmark reports live under [`docs/dev/`](docs/dev/) ([Design Draft](docs/dev/DESIGN_SPEC.md) · [Architecture & Contracts](docs/dev/ARCHITECTURE.md) · [Verification & 1,000-Machine UPS Report](docs/dev/VERIFICATION_REPORT.md)). Contributors with a headless Factorio 2.1.28 setup can run all 77 automated conservation and integration checks via `pwsh -File .\tools\run_tests.ps1`.
