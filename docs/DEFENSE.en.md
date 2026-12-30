# Perimeter defense

[Player guide](PLAYER_GUIDE.en.md) · [Field equipment](ARMOR.en.md) · [Supply planning](BALANCE.en.md) · [简体中文](DEFENSE.md)

Freeplay respects your map settings. Industry contributes to the local pollution cloud. The game handles diffusion, nest absorption, evolution and attacks. You can finish the ground route on a peaceful map.

## Share boiler steam

Start with guns behind a wall. After researching Steam defense, branch the boiler line into either rear connection on a steam jet turret. Point the nozzle outwards. You can pipe adjacent turrets together. Continuous fire uses roughly 18 steam per second per turret.

| Building | Role | Constraint |
| --- | --- | --- |
| Steam jet turret | Slows enemies by 40% for 1.25 seconds in a 120° arc from 4 to 19 tiles | A blind spot near the wall. Prolonged fire competes with engines on the same line. |
| Gun turret | Covers the blind spot and concentrates fire on slowed enemies | Keep ammunition flowing. Hot rolling supplies standard piercing rounds. |
| Radar | Reports local pollution and evolution. Detects hostile mobile units within 64 tiles. | Requires power. Enable raid alerts to receive coordinates in chat. |

Two jets firing continuously and one fully loaded shaft engine use about 96 steam per second together. Check heat and water before adding a steam buffer. A waterwheel can keep the blower running through a blackout.

## Shed loads automatically

Place a clutch on a secondary branch and cycle its interlock. Manual and circuit stops always take priority. Chat alerts are independent.

- **Off** leaves control to the manual switch and circuits.
- **Air quality** watches the clutch's own 32×32 chunk. It opens at 15 pollution and reconnects at 5 or below. The gap prevents chatter.
- **Raid reserve** listens to powered friendly radars within 64 tiles of the clutch. It opens on radar contact and holds for 12 seconds after the last detection. Without an available radar, the interlock lets the branch run.

Keep boilers, backup generators, radar and scrubbers upstream. Cutting power to the radar itself will also remove the alarm signal.

## Manage the cloud

| Source | Reference emissions per minute |
| --- | ---: |
| Mechanical assembler, active at 60 RPM | 0.35 |
| Mechanical drill, active at 60 RPM | 3.5 |
| Rolling mill, active at 60 RPM | 1.5 |
| Combustion chamber at base burn | 15 |

Dust scales with working shaft speed. Additional fuel consumed under forced draft contributes to pollution. Higher output can increase pressure on the perimeter.

Industrial ventilation unlocks the cooling tower. Select Wet scrubbing and supply water, stone and electricity. Each batch uses one stone and 100 water to remove 2 pollution from the tower's own chunk. At base speed a tower handles six batches per minute. Below 2 pollution it pauses. Direct a blower at the tower to increase throughput. The recipe pauses on maps without pollution and surfaces with a different pollutant. Scrubbing does not reverse accumulated evolution.

## Retain the original weapons

- Roll four regular magazines, three copper plates and 12 molten steel into four piercing magazines.
- In a field of at least 2 T, feed a magnetic sorter four piercing magazines, two superconducting wires and one advanced circuit for four induction magazines. Load them in existing gun turrets or a gun that takes regular magazines.
- Fire arc pulse rockets from a standard rocket launcher. After producing the high-energy matrix, the assembly pass at the particle target requires just 30 MeV. The outer ring reaches 9 tiles, with a stronger inner pulse reaching 3 tiles. Both affect enemies only. The original atomic bomb remains an optional military technology.

## Try it in the sandbox

Visit the sixth stop. The firing range is north of the wall. A steel chest to the south holds armor and ammunition. Set the clutch in front of the gear machine to Raid reserve, release targets and observe the line stopping and recovering. Switch to Air quality, add exhaust and check the capture total on the tower to the left. Targets only appear when you request them and disappear after 18 seconds.
