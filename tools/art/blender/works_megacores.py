"""Wave 1 Megastructure Cores: 5x5 / 7x7 / 5x7 heavy industrial 3D models.

Built in the shared works_kit 16-material linear-light pipeline. Large fixed
foundations and housings stay in `body` (Static holdout), while active high-
contrast mechanisms live in `motion` (Anim) with cropped width well under
512 px so 8-column sheets stay strictly <= 4096 px.
"""
from math import cos, sin, pi, tau

from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, STONE,
    EMBER, HOT, BLUE, GLASS, SIDES, ROTX, ROTY,
    Part, assembly, rigid, tube, foot, angles, gauge, flywheel, cog,
)
from works_launch import bottle, striped
from works_power import vane


def bucket_wheel_excavator(body, motion):
    """#1 7x7 Bucket-Wheel Excavator Hub (mining-drill, 4 rotated port views)."""
    # Heavy cruciform chassis connects central slewing ring solidly to all 4 cardinal
    # port boundaries (+/-3.5) while keeping corner crawler tracks visually distinct.
    with Part(body, .026) as p:
        # Cruciform cast-iron under-chassis bridging central pedestal to N/E/S/W ports
        p.block((0, 0, .20), (6.52, 1.08, .28), IRON)
        p.block((0, 0, .20), (1.08, 6.52, .28), IRON)
        for s in SIDES:
            p.block((s * 2.86, 0, .30), (.92, .88, .32), TEAL)
            p.block((0, s * 2.86, .30), (.88, .92, .32), TEAL)
            p.block((s * 2.48, 0, .42), (.46, .68, .16), STEEL)
            p.block((0, s * 2.48, .42), (.68, .46, .16), STEEL)
        # Four heavy armored crawler track pods on diagonal corners
        for sx in SIDES:
            for sy in SIDES:
                cx, cy = sx * 2.28, sy * 2.24
                p.block((cx, cy, .26), (1.38, 1.46, .44), INK)
                p.block((cx, cy, .44), (1.16, 1.24, .32), IRON)
                p.block((cx, cy, .62), (.92, .98, .16), TEAL)
                # Diagonal outrigger girder tying crawler to central slewing ring
                p.beam((cx, cy, .48), (sx * 1.15, sy * 1.12, .56), .36, .34, IRON)
                for dy in (-.48, 0.0, .48):
                    p.rod((cx - .74, cy + dy, .20), (cx + .74, cy + dy, .20), .13, STEEL, seg=14)
                p.block((cx, cy + sy * .74, .34), (1.28, .12, .18), SAFFRON)
        # Central octagonal slewing pedestal & open ore discharge hopper
        p.drum(0, 0, .24, .92, 2.08, IRON, 1.96, seg=8)
        p.drum(0, 0, .92, 1.06, 2.02, TEAL, seg=8)
        p.rim((0, 0, 1.08), 1.88, .22, .18, GOLD, segments=32)
        p.drum(0, 0, .82, 1.04, 1.48, INK, seg=16)
        p.bolts(0, 0, 1.17, 1.78, 16, .048)
        # Rear counterweight & drive machinery house (South)
        p.block((0, -1.62, 1.56), (2.36, 1.46, 1.06), TEAL)
        p.block((0, -1.62, 2.14), (2.46, 1.54, .14), IRON)
        p.block((0, -2.38, 1.48), (2.12, .26, .84), STONE)
        p.block((0, -2.52, 1.48), (1.96, .10, .24), SAFFRON)
        # A-frame suspension mast above machinery house
        for s in SIDES:
            p.beam((s * 1.02, -1.45, 2.12), (s * .56, -.95, 3.35), .22, .24, SAFFRON)
            p.beam((s * 1.02, -2.18, 2.12), (s * .56, -.95, 3.35), .18, .20, IRON)
            p.block((s * .56, -.95, 3.38), (.28, .36, .26), STEEL)
        p.block((0, -.95, 3.38), (1.42, .32, .24), SAFFRON)
        # Heavy inclined steel truss boom carrying conveyor & wheel axle
        for s in SIDES:
            x0, x1 = s * .76, s * .64
            p.beam((x0, -.95, 1.42), (x1, 1.42, 1.88), .18, .22, TEAL)
            p.beam((x0, -.95, 1.98), (x1, 1.42, 2.38), .15, .18, STEEL)
            # Suspension cables from A-frame peak to boom head
            p.rod((s * .56, -.95, 3.36), (x1, 1.38, 2.38), .055, BRIGHT, seg=10)
            # Truss cross struts
            for k in (0.2, 0.5, 0.8):
                y = -.95 + k * 2.37
                z0 = 1.42 + k * .46
                p.rod((x0 * (1 - k) + x1 * k, y, z0), (x0 * (1 - k) + x1 * k, y, z0 + .54), .052, IRON, seg=10)
        # Conveyor chute trough along boom centerline
        p.beam((0, -.55, 1.38), (0, 1.25, 1.78), .74, .18, IRON)
        p.beam((0, -.55, 1.46), (0, 1.25, 1.86), .54, .08, INK)
        # Boom head axle saddle
        p.block((0, 1.44, 1.96), (1.58, .54, .56), IRON)
        p.block((0, 1.44, 2.26), (1.42, .42, .12), SAFFRON)
        # Operator cab on East slewing deck
        p.block((1.54, .52, 1.48), (.76, .92, .76), TEAL)
        p.block((1.54, .98, 1.56), (.56, .08, .36), GLASS)
        p.block((1.54, .52, 1.90), (.84, .98, .10), IRON)
    with Part(body, .009) as p:
        for s in SIDES:
            p.vents(s * 1.19, -1.62, 1.66, .78, 6)
            p.rail((s * 1.22, -2.28, 2.46), (s * 1.22, -.92, 2.46), SAFFRON)
        p.rail((-1.18, -2.28, 2.46), (1.18, -2.28, 2.46), SAFFRON)
    gauge(body, 1.54, .02, 1.38, .16)
    for s in SIDES:
        tube(body, [(s * 1.15, -1.10, 1.35), (s * 1.42, -.35, 1.22),
                    (s * 1.24, .65, 1.05), (s * .85, 1.18, 1.55)], .062, CU)
    striped(body, 0, -2.42, 2.18, 2.10, .18)

    # --- Animated mechanisms (strictly inside x in [-2.3, +2.3]) ---
    # 1. Giant 16-bucket excavator wheel tilted slightly for maximum 3D read
    wheel_pivot = rigid(motion, (-.18, 1.48, 1.96), turn=(0, 0, -.32))
    wheel_spin = assembly(wheel_pivot, turn=(pi / 2, 0, 0))
    R = 1.42
    with Part(wheel_spin, .012) as p:
        p.rim((0, 0, 0), R, .22, .30, IRON, segments=48)
        p.rim((0, 0, .15), R * .96, .10, .06, SAFFRON, segments=48)
        p.rim((0, 0, -.15), R * .96, .10, .06, STEEL, segments=48)
        p.rim((0, 0, 0), R * .66, .10, .14, TEAL, segments=32)
        for i, a in enumerate(angles(8)):
            p.block((.52 * R * cos(a), .52 * R * sin(a), 0), (R * .86, .14, .12),
                    SAFFRON if i % 2 == 0 else STEEL, (0, 0, a))
        # 16 heavy digging scoop buckets with hardened steel teeth & 4 red markers
        for i, a in enumerate(angles(16)):
            bx, by = (R + .18) * cos(a), (R + .18) * sin(a)
            paint = RED if i % 4 == 0 else (SAFFRON if i % 2 == 0 else STEEL)
            p.block((bx, by, 0), (.36, .34, .42), paint, (0, 0, a + .18))
            p.block((bx + .14 * cos(a), by + .14 * sin(a), 0), (.12, .30, .44), BRIGHT, (0, 0, a + .18))
            p.block((bx - .08 * cos(a), by - .08 * sin(a), 0), (.18, .22, .32), INK, (0, 0, a + .18))
        p.drum(0, 0, -.26, .26, .38, IRON, seg=24)
        p.drum(0, 0, .24, .34, .28, GOLD, seg=12)
        p.drum(0, 0, .34, .42, .16, BRIGHT, seg=6)

    # 2. Exposed main-drive bull flywheel on the slewing deck (East-South)
    # Child spin assembly inside ROTY mount keeps axle strictly fixed along +X (zero gimbal lock).
    drive_mount = rigid(motion, (1.34, -.68, 1.48), ROTY)
    drive_wheel = assembly(drive_mount)
    flywheel(drive_wheel, .58, 6, SAFFRON)

    # 3. Counter-rotating exhaust cooling fan atop rear machinery house
    top_fan = assembly(motion, (0, -1.62, 2.24))
    vane(top_fan, .64, 6, SAFFRON)

    # 4. Conveyor ore lumps / flights travelling back along boom into hopper
    flights = []
    for i in range(4):
        fl = assembly(motion, (0, 0, 0))
        with Part(fl, .008) as p:
            p.block((0, 0, 0), (.46, .26, .18), STONE if i % 2 == 0 else CU)
            p.block((0, 0, .10), (.34, .18, .08), GOLD if i % 2 == 0 else BRIGHT)
        flights.append(fl)

    def move(f):
        # 4-fold exact symmetry on wheel (16 buckets, 8 spokes, 4 red bands)
        wheel_spin.rotation_euler = (pi / 2, -tau * f / 4, 0)
        drive_wheel.rotation_euler.z = tau * f / 3
        top_fan.rotation_euler.z = -tau * f / 3
        for i, fl in enumerate(flights):
            u = (f + i * .25) % 1.0
            fl.location = (0.0, 1.08 - 1.56 * u, 1.88 - .36 * u)
    return move


def deep_crust_borehole(body, motion):
    """#2 7x7 Deep-Crust Borehole Core (assembling-machine, 4 rotated port views)."""
    foot(body, 7)
    with Part(body, .025) as p:
        # Heavy masonry-and-iron borehole cellar curb with geothermal pit glow
        p.drum(0, 0, .24, .74, 2.15, IRON, 2.02, seg=12)
        p.drum(0, 0, .74, .88, 2.08, STONE, seg=12)
        p.drum(0, 0, .42, .82, 1.46, INK, seg=24)
        p.drum(0, 0, .34, .44, 1.12, EMBER, seg=20)
        p.bolts(0, 0, .90, 1.92, 16, .048)
        # Blowout Preventer (BOP) armored stack & cryogenic cooling collar
        p.drum(0, 0, .86, 1.24, 1.38, TEAL, seg=16)
        p.rim((0, 0, 1.26), 1.44, .18, .18, BONE, segments=24)
        for a in angles(4, pi / 4):
            rx, ry = 1.48 * cos(a), 1.48 * sin(a)
            p.block((rx, ry, 1.02), (.68, .44, .46), RED, (0, 0, a))
            p.block((1.78 * cos(a), 1.78 * sin(a), 1.02), (.16, .34, .34), BRIGHT, (0, 0, a))
        # Four-legged open steel lattice drilling derrick tower (leaves South front open!)
        legs = [(-2.15, -2.05), (2.15, -2.05), (2.15, 2.05), (-2.15, 2.05)]
        tops = [(-.82, -.76), (.82, -.76), (.82, .76), (-.82, .76)]
        for (bx, by), (tx, ty) in zip(legs, tops):
            p.block((bx, by, .36), (.64, .64, .42), IRON)
            p.block((bx, by, .60), (.52, .52, .14), SAFFRON)
            p.beam((bx, by, .56), (tx, ty, 3.88), .24, .24, TEAL)
        # Horizontal girts & cross-braces on W, N, E faces (South stays wide open for drill view)
        for frac in (.28, .58, .86):
            z = .56 + frac * 3.32
            pts = [((1 - frac) * bx + frac * tx, (1 - frac) * by + frac * ty)
                   for (bx, by), (tx, ty) in zip(legs, tops)]
            for idx in (1, 2, 3):  # East, North, West girts
                a0, a1 = pts[idx], pts[(idx + 1) % 4]
                p.beam((a0[0], a0[1], z), (a1[0], a1[1], z), .13, .14, IRON)
        # Upper South portal lintel only at top so drill string is unobstructed
        p.beam((-.88, -.82, 3.82), (.88, -.82, 3.82), .18, .20, SAFFRON)
        # Crown block & optical laser-spalling receiver ring pushed slightly North
        # so the spinning drill kelly & travelling block stay wide open below
        p.block((0, .18, 3.92), (1.76, 1.38, .22), IRON)
        p.rim((0, .18, 4.08), .74, .16, .18, GOLD, segments=24)
        p.drum(0, .18, 4.00, 4.16, .56, GLASS, seg=24)
        p.drum(0, .18, 4.14, 4.20, .38, BLUE, seg=20)
        p.bolts(0, .18, 4.19, .68, 12, .034)
        # Side copper cryogenic heat-exchanger radiators on West & East plinths
        for s in SIDES:
            for k in range(5):
                p.block((s * 2.52, -.72 + k * .36, .66), (.42, .12, .68), CU)
            p.block((s * 2.52, 0, 1.04), (.48, 1.84, .12), STEEL)
    # Twin process pressure vessels at NW & NE deck corners
    bottle(body, -2.35, 1.38, .44, 1.72, TEAL, BONE, z=.30)
    bottle(body, 2.35, 1.38, .44, 1.72, IRON, SAFFRON, z=.30)
    for s in SIDES:
        tube(body, [(s * 2.35, 1.38, 2.15), (s * 1.95, 1.05, 2.28),
                    (s * 1.55, .45, 1.48), (s * 1.25, .15, 1.15)], .068, CU if s > 0 else BLUE)
    gauge(body, 0, -2.28, .92, .18)

    # --- Animated mechanisms (strictly inside x in [-1.8, +1.8]) ---
    # 1. Massive toothed rotary table at wellhead (z = 1.34)
    table = assembly(motion, (0, 0, 1.36))
    with Part(table, .012) as p:
        p.rim((0, 0, 0), 1.18, .26, .20, SAFFRON, segments=32)
        p.rim((0, 0, .11), 1.04, .12, .06, GOLD, segments=32)
        for i, a in enumerate(angles(6)):
            p.block((.66 * cos(a), .66 * sin(a), .04), (.76, .18, .14),
                    STEEL if i % 2 == 0 else IRON, (0, 0, a))
            p.block((1.16 * cos(a), 1.16 * sin(a), .10), (.18, .18, .12),
                    BONE if i % 2 == 0 else INK, (0, 0, a))
        p.drum(0, 0, -.08, .16, .42, IRON, seg=12)

    # 2. Rotating & plunging dual-helix deep-crust kelly drill string
    kelly = rigid(motion, (0, 0, .24))
    with Part(kelly, .010) as p:
        p.drum(0, 0, .05, 3.25, .24, STEEL, seg=16)
        p.drum(0, 0, .05, 3.25, .27, BRIGHT, seg=4)
        for k in range(2):
            for i in range(44):
                a = tau * i / 16 + k * pi
                z = .36 + i * .062
                p.block((.40 * cos(a), .40 * sin(a), z), (.34, .14, .085),
                        SAFFRON if k == 0 else GOLD, (.24, 0, a))
        # Glowing laser-spalling thermal collar mid-string
        p.rim((0, 0, 1.85), .48, .10, .14, BLUE, segments=20)

    # 3. Heavy reciprocating hoisting travelling block & swivel
    traveller = assembly(motion, (0, 0, 2.75))
    with Part(traveller, .014) as p:
        p.block((0, 0, 0), (1.08, .72, .56), SAFFRON)
        p.block((0, -.37, 0), (.86, .06, .34), INK)
        p.block((0, -.39, 0), (.68, .05, .14), BRIGHT)
        for s in SIDES:
            p.drum(s * .44, 0, -.32, .36, .16, STEEL, seg=12)
        p.drum(0, 0, -.42, -.24, .34, TEAL, seg=16)
        p.drum(0, 0, .28, .44, .30, GOLD, seg=12)

    # 4. Twin draw-works hoist drums on South deck corners (child spin inside ROTY mount)
    drums = []
    for s in SIDES:
        dr_mount = rigid(motion, (s * 1.48, -1.68, .78), ROTY)
        dr = assembly(dr_mount)
        flywheel(dr, .48, 6, SAFFRON if s > 0 else GOLD)
        drums.append(dr)

    def move(f):
        table.rotation_euler.z = tau * f / 3
        kelly.rotation_euler.z = -tau * f
        kelly.parent.location.z = .24 + .26 * sin(tau * f)
        traveller.location.z = 2.72 + .36 * sin(tau * f)
        drums[0].rotation_euler.z = tau * f / 3
        drums[1].rotation_euler.z = -tau * f / 3
    return move


def forging_press(body, motion):
    """#8 5x5 Heavy Shaft-Driven T5 Isothermal Forging Press (assembling-machine)."""
    foot(body, 5)
    with Part(body, .022) as p:
        # Heavy cast-iron bolster bed & refractory T5 isothermal anvil hearth (shifted slightly South)
        p.block((0, 0, .42), (3.65, 3.25, .44), IRON)
        p.block((0, -.28, .74), (2.42, 1.92, .30), STONE)
        p.block((0, -.28, .92), (1.76, 1.44, .16), IRON)
        # Incandescent T5 (1100 C) isothermal die cavity open to the sky!
        p.block((0, -.28, 1.01), (1.32, .98, .08), EMBER)
        p.block((0, -.28, 1.05), (.92, .64, .05), HOT)
        # Four colossal turned-steel tie-columns at (+/-1.44, -1.12 / +1.28)
        for sx in SIDES:
            for cy in (-1.12, 1.28):
                cx = sx * 1.44
                p.drum(cx, cy, .42, .74, .30, IRON, seg=16)
                p.drum(cx, cy, .72, 2.76, .19, BRIGHT, seg=20)
                p.drum(cx, cy, 2.68, 2.88, .26, GOLD, seg=8)
                p.drum(cx, cy, 2.88, 3.06, .20, GOLD, seg=6)
            # Side bridge beams tying front and rear tie-columns while leaving center skylight open
            p.block((sx * 1.44, .08, 2.74), (.54, 2.78, .36), TEAL)
            p.block((sx * 1.44, .08, 2.96), (.58, 2.84, .10), IRON)
        # Rear entablature gearbox bridge (North half ONLY: y = +0.55..+1.55)
        # Leaves the entire front/center forging window completely open to the 45-deg camera!
        p.block((0, .96, 2.82), (3.44, 1.12, .46), TEAL)
        p.block((0, .96, 3.08), (3.52, 1.18, .12), IRON)
        p.block((0, .38, 2.82), (2.56, .12, .26), SAFFRON)
        # Twin side molten-metal tundish feed boxes & thermal bus pipes
        for s in SIDES:
            p.block((s * 1.88, -.08, .82), (.54, 2.24, .62), TEAL)
            p.block((s * 1.88, -.08, 1.15), (.42, 1.82, .08), EMBER)
            p.block((s * 1.88, .65, 1.72), (.46, .92, .96), IRON)
        # North & South copper T5 thermal manifold headers
        for sy in SIDES:
            for sx in SIDES:
                p.drum(sx * 1.0, sy * 1.82, .28, 1.12, .18, CU, seg=14)
                p.drum(sx * 1.0, sy * 1.82, 1.10, 1.22, .22, GOLD, seg=12)
    with Part(body, .009) as p:
        for s in SIDES:
            p.vents(s * 1.92, .65, 2.22, .54, 5)
            p.rail((s * 1.72, .42, 3.38), (s * 1.72, 1.48, 3.38), SAFFRON)
        p.bolts(0, .96, 3.16, .48, 8, .04)
    for sx in SIDES:
        tube(body, [(sx * 1.0, 1.82, 1.16), (sx * 1.20, 1.56, 2.52),
                    (sx * .82, 1.15, 2.75)], .068, CU)
    gauge(body, 0, -1.78, .72, .16)

    # --- Animated mechanisms (100% open to camera, strictly inside x in [-2.1, +2.1]) ---
    # 1. Colossal reciprocating forging hammer crosshead & upper hot die in full daylight!
    ram = assembly(motion, (0, -.28, 1.88))
    with Part(ram, .016) as p:
        p.block((0, 0, .24), (2.48, 1.26, .46), SAFFRON)
        p.block((0, -.64, .24), (2.16, .08, .24), INK)
        for i in range(-3, 4):
            p.block((i * .28, -.68, .24), (.12, .05, .24), SAFFRON, (0, .38, 0))
        p.block((0, 0, .49), (2.26, 1.04, .08), STEEL)
        p.block((0, 0, -.10), (1.76, 1.02, .24), STEEL)
        p.block((0, 0, -.26), (1.34, .82, .10), IRON)
        p.block((0, 0, -.32), (1.04, .64, .06), HOT)
        # Dual polished vertical drive piston rods rising cleanly above crosshead
        for s in SIDES:
            p.drum(s * .68, 0, .48, 1.24, .18, BRIGHT, seg=18)
            p.drum(s * .68, 0, .44, .58, .25, GOLD, seg=12)
            p.drum(s * .68, 0, 1.20, 1.32, .24, IRON, seg=12)

    # 2. Twin side heavy kinetic crank flywheels on East & West frames (child spin inside ROTY mount)
    wheels = []
    for s in SIDES:
        w_mount = rigid(motion, (s * 2.16, -.10, 1.82), ROTY)
        w = assembly(w_mount)
        flywheel(w, .64, 6, SAFFRON)
        wheels.append(w)

    # 3. Top rear twin counter-rotating bull gears atop the rear crown bridge
    gears = []
    for s in SIDES:
        g = rigid(motion, (s * .76, .96, 3.22))
        cog(g, (0, 0, 0), .66, 16, GOLD if s < 0 else CU, 6)
        gears.append(g)

    # 4. Incandescent forging flash ring right at anvil gap when ram impacts
    flash = assembly(motion, (0, -.28, 1.08))
    with Part(flash, 0) as p:
        p.rim((0, 0, 0), .86, .18, .08, HOT, segments=24)

    def move(f):
        a = tau * f
        wave = 0.5 + 0.42 * sin(a) + 0.14 * sin(2 * a - .4)
        ram.location.z = 1.44 + .76 * wave
        impact = max(0.0, 1.0 - wave * 1.35)
        sc = .52 + .78 * impact
        flash.scale = (sc, sc, 1.0)
        wheels[0].rotation_euler.z = a / 3
        wheels[1].rotation_euler.z = a / 3
        gears[0].rotation_euler.z = a / 2
        gears[1].rotation_euler.z = -a / 2 + pi / 16
    return move


def mass_driver_launcher(body, motion):
    """#13a 5x7 Electromagnetic Mass Driver Launcher (static container + runtime VFX)."""
    foot(body, 5, 7)
    with Part(body, .024) as p:
        # Armored longitudinal steel deck & recessed blast trench
        p.block((0, 0, .34), (4.16, 6.18, .32), IRON)
        p.block((0, .25, .52), (1.34, 4.95, .10), INK)
        # Rear pulse-capacitor banks flanking the breech magazine (South half)
        for s in SIDES:
            p.block((s * 1.62, -1.65, .78), (.98, 2.75, .64), TEAL)
            p.block((s * 1.62, -1.65, 1.14), (1.04, 2.82, .10), IRON)
            for k in range(3):
                cy = -2.48 + k * .82
                p.drum(s * 1.62, cy, 1.16, 1.72, .32, STEEL, seg=18)
                p.drum(s * 1.62, cy, 1.46, 1.58, .35, BONE, seg=18)
                p.drum(s * 1.62, cy, 1.72, 1.84, .18, CU, seg=12)
                p.block((s * 2.04, cy, .80), (.12, .22, .42), BLUE)
            # Forward superconducting cryo-cooling radiator pods (North half)
            p.block((s * 1.68, 1.45, .68), (.86, 2.25, .48), IRON)
            p.vents(s * 1.68, 1.45, .94, .68, 8)
        # Rear breech cargo-pod loader housing with visible strapped cargo canister
        p.block((0, -2.05, .88), (1.68, 1.74, .76), IRON)
        p.block((0, -2.05, 1.28), (1.42, 1.48, .12), SAFFRON)
        p.block((0, -2.05, 1.16), (1.04, 1.18, .36), INK)
        # Strapped ballistic cargo pod waiting in breech
        p.rod((0, -2.46, 1.28), (0, -1.56, 1.48), .34, BONE, seg=20)
        p.rod((0, -1.56, 1.48), (0, -1.24, 1.55), .34, SAFFRON, .14, seg=20)
        p.rod((0, -2.18, 1.34), (0, -1.96, 1.39), .37, TEAL, seg=20)
        # Heavy angled elevation trunnion A-frames bracing the inclined accelerator track
        for s in SIDES:
            p.beam((s * 1.32, -.65, .52), (s * .88, .15, 1.78), .24, .28, SAFFRON)
            p.beam((s * 1.32, 1.35, .52), (s * .88, .15, 1.78), .22, .26, TEAL)
            p.beam((s * 1.32, 2.38, .52), (s * .86, 1.68, 2.26), .22, .26, IRON)
            p.block((s * 1.32, 2.38, .64), (.46, .52, .38), TEAL)
    striped(body, 0, -3.14, .52, 3.45, .18)
    striped(body, 0, 3.14, .52, 3.45, .18)

    # Inclined twin electromagnetic rails + 6 superconducting accelerator coil gates
    # Tilted up ~24 deg toward North (+Y, +Z), muzzle stays safely inside v <= 4.35
    barrel = assembly(body, (0, -1.35, 1.18), turn=(.41, 0, 0))
    with Part(barrel, .016) as p:
        # Twin heavy parallel turned-steel rails + central glowing maglev track
        for s in SIDES:
            p.block((s * .56, 1.92, 0), (.18, 4.10, .34), STEEL)
            p.block((s * .44, 1.92, .02), (.08, 4.06, .18), BRIGHT)
            p.block((s * .68, 1.92, -.12), (.10, 3.92, .12), GOLD)
        p.block((0, 1.92, -.20), (.92, 3.96, .16), IRON)
        p.block((0, 1.92, -.09), (.36, 3.92, .06), BLUE)
        # 6 sequential toroidal superconducting accelerator coil gates
        for i in range(6):
            y = .22 + i * .68
            p.rim((0, y, .08), .96, .18, .28, IRON, segments=16, turn=ROTX)
            p.rim((0, y, .08), .84, .14, .32, CU, segments=20, turn=ROTX)
            p.rim((0, y, .08), .66, .08, .22, BLUE, segments=24, turn=ROTX)
            p.block((0, y, 1.06), (.34, .24, .14), SAFFRON if i in (0, 5) else TEAL)
        # Overhead twin copper HV busbars linking all 6 accelerator stages
        for s in SIDES:
            p.rod((s * .42, .10, 1.02), (s * .42, 3.74, 1.02), .062, CU, seg=12)
        # Flared muzzle flash-crown
        p.rim((0, 3.92, .08), 1.04, .16, .18, GOLD, segments=16, turn=ROTX)
    for s in SIDES:
        tube(body, [(s * 1.62, -1.65, 1.80), (s * 1.32, -.85, 1.92),
                    (s * .94, -.10, 1.62), (s * .76, .62, 1.95)], .066, CU)
    return lambda f: None


def mass_driver_catcher(body, motion):
    """#13b 5x5 Electromagnetic Mass Driver Catcher (static container + shaft ports)."""
    foot(body, 5)
    with Part(body, .024) as p:
        # Heavy armored plinth & dark pit floor
        p.block((0, 0, .34), (3.86, 3.86, .34), IRON)
        p.drum(0, 0, .46, .56, 1.66, INK, seg=24)
        # Hollow stepped octagonal arrestor funnel walls (OPEN TOP so glowing throat reads!)
        p.rim((0, 0, .74), 1.86, .34, .44, TEAL, segments=8)
        p.rim((0, 0, 1.12), 1.98, .32, .38, TEAL, segments=8)
        p.rim((0, 0, 1.44), 2.08, .32, .30, IRON, segments=8)
        p.rim((0, 0, 1.64), 2.12, .28, .18, SAFFRON, segments=8)
        # Glowing magnetic-braking induction coil rings lining the open funnel throat
        for z, r in ((.78, 1.24), (1.08, 1.40), (1.38, 1.56)):
            p.rim((0, 0, z), r, .11, .11, BLUE, segments=28)
            p.rim((0, 0, z + .09), r + .10, .09, .09, CU, segments=28)
        # Central hydraulic cushioned capture platen visible deep inside the open pit
        p.drum(0, 0, .54, .82, .84, STEEL, seg=16)
        p.rim((0, 0, .86), .82, .14, .09, GOLD, segments=24)
        p.drum(0, 0, .82, .94, .46, SAFFRON, seg=12)
        p.drum(0, 0, .94, 1.00, .26, BLUE, seg=12)
        for a in angles(4, pi / 4):
            p.block((.98 * cos(a), .98 * sin(a), .72), (.56, .16, .14), BRIGHT, (0, 0, a))
        # Four heavy diagonal hydraulic shock-absorber struts bracing funnel lip
        for sx in SIDES:
            for sy in SIDES:
                p.beam((sx * 1.96, sy * 1.96, .42), (sx * 1.44, sy * 1.44, 1.52), .22, .22, STEEL)
                p.rod((sx * 1.96, sy * 1.96, .42), (sx * 1.68, sy * 1.68, 1.02), .16, TEAL, seg=14)
                p.rod((sx * 1.68, sy * 1.68, 1.02), (sx * 1.44, sy * 1.44, 1.52), .10, BRIGHT, seg=14)
                p.drum(sx * 1.96, sy * 1.96, .34, .68, .22, IRON, seg=10)
        # Slotted steel guards & axle pedestals for West/East energy-recovery flywheels
        for s in SIDES:
            p.block((s * 1.92, 0, .74), (.54, 1.38, .86), IRON)
            p.block((s * 1.92, 0, 1.18), (.46, 1.24, .10), TEAL)
            p.rod((s * 1.56, 0, .72), (s * 2.28, 0, .72), .14, BRIGHT, seg=16)
    with Part(body, .009) as p:
        p.bolts(0, 0, 1.74, 1.96, 16, .044)
        for sy in SIDES:
            striped(body, 0, sy * 2.18, .52, 2.35, .16)
    # Dual exposed kinetic energy-recovery flywheels aligned with W/E shaft ports
    for s in SIDES:
        fw = rigid(body, (s * 1.96, 0, .78), ROTY)
        flywheel(fw, .62, 6, SAFFRON)
    for sx in SIDES:
        tube(body, [(sx * 1.96, .95, .72), (sx * 1.65, .72, 1.32),
                    (sx * 1.25, .42, 1.48)], .058, CU)
    gauge(body, 0, -1.96, 1.18, .17)
    return lambda f: None
