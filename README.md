# Engineering Revolution (《工程革命》)

A complete ground-industrial overhaul mod for **Factorio 2.1.28+** (`engineering-revolution`).

> 玩家为了让第一座石炉烧得更快，装上了鼓风机。几百小时后，顺着这台鼓风机的动力来源往回走，能看到自己亲手建起来的半座工业城。

## Overview

Engineering Revolution restructures Factorio around **10 interconnected engineering domains** on a single ground surface—making engineering topology, energy coupling, and process redesign the primary source of industrial scaling:

1. **Thermal (热力)** — Combustion chambers, native heat-pipe grids, central smelters, heat boilers, thermal accumulators, waste-heat recovery.
2. **Mechanical (机械)** — Shoreline waterwheels, shaft networks, pure shared-RPM power lines (`60 RPM = 1x` crafting speed), clutches, splitters, flywheels, mechanical assemblers & drills, steam engines.
3. **Pneumatic (气动)** — Directional airflow from shaft-driven blowers & electric fans, air ducts, cooling fins, blast-assisted combustion & active thermal dissipation.
4. **Metallurgy (冶金)** — Blast furnaces, molten metal pools, direct casting machines, rolling mills—skipping intermediate plate handling with continuous hot-metal networks.
5. **Power (电力)** — Demand-driven shaft-to-electric generators, electric motors, electric heaters with strict energy conservation.
6. **Chemistry (化工)** — Multi-stage distillation & reflux condensers where reflux ratio dynamically shifts light/heavy product yields.
7. **Cryogenics (低温)** — Counter-flow heat exchangers, active heat pumps (cold-end chilling + conserved hot-end rejection), cooling towers.
8. **Optics (光学)** — Directed laser beams across factories via mirrors, splitters, combiners, focusing lenses, thermal absorbers, photovoltaics, and optical processors.
9. **Electromagnetism (电磁)** — Local magnetic field zones from magnet poles & superconducting coils powering magnetic ore sorters, induction heaters, and beam deflection.
10. **High-Energy (高能)** — Linear & recirculating particle accelerator rings (injectors, cavities, bending magnets, extractors, targets) shared across industrial consumers.
11. **Ground Joint-Run Endgame (地面联合试运行)** — Repeatable full-factory sustained delivery & load-switching trial at the Joint Trial Hub, followed by infinite engineering research.

## Requirements

- **Factorio**: `>= 2.1.28` (`base >= 2.1.0`)
- **Optional**: `quality`, `space-age` (no Space Age dependency required)

## Development & Automated Testing

All automated tests run against real headless Factorio 2.1.28 in an isolated directory under `H:\Temp\factorio-er\`:

```powershell
pwsh -File .\tools\run_tests.ps1
```

## Documentation

- [Design Specification](docs/DESIGN_SPEC.md)
- [Technical Architecture & Contracts](docs/ARCHITECTURE.md)
