"""Unified Blender 5.2 Cycles remodels for active vanilla industrial buildings.
Matches the Factorio: Megastructures weathered cast-iron, oxidized verdigris-teal,
copper and brass industrial aesthetic so zero style clash remains alongside ER structures.
"""
from math import cos, sin, pi, tau
from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, STONE,
    EMBER, HOT, BLUE, GLASS, SIDES, ROTX, ROTY, Part, assembly, rigid, tube, foot,
    angles, gauge, flywheel, cog,
)
from works_heat import stack
from works_launch import bottle


def chemical_plant(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        # Cast-iron bench & verdigris containment wall
        p.block((0, .55, .64), (2.45, 1.25, .86), IRON)
        p.block((0, .62, 1.12), (2.30, 1.05, .14), TEAL)
        # Twin vertical synthesis retorts on rear deck
        for sx in (-0.68, 0.68):
            p.drum(sx, .48, .28, 1.62, .44, IRON, seg=16)
            p.drum(sx, .48, 1.48, 1.72, .48, TEAL, seg=16)
            p.drum(sx, .48, 1.72, 1.86, .34, GLASS, seg=16)
            p.rim((sx, .48, 1.86), .34, .05, .06, GOLD, segments=16)
        # Overhead copper reflux bridge linking the two retorts
        p.drum(0, .48, 1.98, 2.08, .12, CU, seg=12)
        p.block((0, .48, 2.02), (1.36, .14, .14), CU)
        # Front open catalyst vat
        p.drum(0, -.58, .26, .96, .56, IRON, seg=20)
        p.drum(0, -.58, .92, 1.00, .46, BLUE, seg=20)
        p.rim((0, -.58, 1.00), .52, .07, .08, STEEL, segments=24)
        # Side copper reagent pipes
        for sx in SIDES:
            p.block((sx * 1.08, -.15, .58), (.16, 1.18, .16), CU)
    gauge(body, -1.05, -.82, .72, .13)
    # Moving twin brass retort agitators + front vat mixer paddle
    mixers = []
    for sx, sy, z0, r0 in ((-0.68, .48, 1.92, .26), (0.68, .48, 1.92, .26), (0, -.58, 1.04, .40)):
        m = assembly(motion, (sx, sy, z0))
        with Part(m, .008) as p:
            p.drum(0, 0, -.06, .10, .09, GOLD, seg=12)
            for a in angles(3):
                p.block((r0 * .52 * cos(a), r0 * .52 * sin(a), .02), (r0, .085, .06), SAFFRON, (0, 0, a))
            p.rim((0, 0, .03), r0 * .92, .04, .04, BRIGHT, segments=18)
        mixers.append(m)
    def move(f):
        mixers[0].rotation_euler.z = tau * f
        mixers[1].rotation_euler.z = -tau * f
        mixers[2].rotation_euler.z = tau * f / 3 * 2
    return move


def oil_refinery(body, motion):
    foot(body, 5)
    with Part(body, .022) as p:
        # Heavy concrete & iron deck with verdigris pipe rack
        p.block((0, -.45, .42), (4.25, 3.35, .40), IRON)
        p.block((0, -1.55, .86), (4.10, .72, .52), TEAL)
        # Main fractional distillation column (rear-left)
        p.drum(-1.12, .72, .28, 2.75, .74, IRON, seg=20)
        for z in (.82, 1.42, 2.02, 2.58):
            p.rim((-1.12, .72, z), .78, .08, .09, STEEL, segments=20)
        p.drum(-1.12, .72, 2.72, 2.98, .54, TEAL, seg=16)
        p.drum(-1.12, .72, 2.96, 3.16, .24, CU, seg=12)
        # Secondary catalytic cracking tower (rear-right)
        p.drum(1.12, .68, .28, 2.25, .62, IRON, seg=18)
        p.drum(1.12, .68, 1.95, 2.38, .66, TEAL, seg=18)
        p.drum(1.12, .68, 2.38, 2.68, .36, CU, seg=14)
        # Horizontal overhead vapor condenser drum
        p.drum(0, .72, 2.15, 2.28, .20, CU, seg=12)
        p.block((0, .72, 2.18), (2.20, .24, .24), CU)
        # Front twin pressure drums & copper manifold pipes
        for sx in (-1.25, 0.0, 1.25):
            p.block((sx, -.65, .96), (.56, 1.45, .56), STEEL)
            p.block((sx, -.65, 1.28), (.46, 1.20, .12), CU)
        # Flare stack base on front-right corner
        p.drum(1.75, -1.45, .28, 2.08, .24, IRON, seg=12)
        p.drum(1.75, -1.45, 2.06, 2.18, .20, EMBER, seg=12)
    gauge(body, -1.75, -1.75, .95, .18)
    # Moving centrifugal vapor separator wheel + glowing pulsing flare crown
    wheel = assembly(motion, (0, -.65, 1.52))
    with Part(wheel, .01) as p:
        p.rim((0, 0, 0), .68, .10, .10, SAFFRON, segments=24)
        for a in angles(6):
            p.block((.32 * cos(a), .32 * sin(a), 0), (.62, .085, .07), GOLD, (0, 0, a))
        p.drum(0, 0, -.06, .14, .16, BRIGHT, seg=12)
    flare = assembly(motion, (1.75, -1.45, 2.24))
    with Part(flare, .008) as p:
        p.drum(0, 0, 0, .24, .18, HOT, seg=12)
        p.drum(0, 0, .18, .40, .11, SAFFRON, seg=10)
    def move(f):
        wheel.rotation_euler.z = tau * f
        s = 0.78 + 0.35 * (0.5 + 0.5 * sin(tau * f * 2))
        flare.scale = (s, s, 0.85 + 0.45 * (0.5 + 0.5 * cos(tau * f * 2)))
    return move


def centrifuge(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        # Heavy armored cast-iron housing with circular twin containment wells
        p.block((0, 0, .62), (2.52, 2.38, .82), IRON)
        p.block((0, 0, 1.06), (2.40, 2.26, .12), TEAL)
        for sx in (-0.64, 0.64):
            p.drum(sx, 0, .96, 1.18, .58, INK, seg=24)
            p.rim((sx, 0, 1.16), .60, .08, .10, STEEL, segments=24)
        # Copper bus and balance rail across center
        p.block((0, -.95, 1.16), (1.85, .16, .14), CU)
        p.block((0, .95, 1.16), (1.85, .16, .14), CU)
    gauge(body, 0, -1.16, .74, .14)
    # Twin high-speed counter-rotating uranium drums with glowing green/cyan balance rings
    drums = []
    for sx in (-0.64, 0.64):
        d = assembly(motion, (sx, 0, 1.20))
        with Part(d, .009) as p:
            p.drum(0, 0, 0, .38, .46, STEEL, seg=20)
            p.rim((0, 0, .34), .42, .07, .08, BLUE, segments=20)
            for a in angles(3):
                p.block((.20 * cos(a), .20 * sin(a), .40), (.38, .09, .06), SAFFRON, (0, 0, a))
            p.drum(0, 0, .36, .48, .13, GOLD, seg=12)
        drums.append(d)
    def move(f):
        drums[0].rotation_euler.z = tau * f
        drums[1].rotation_euler.z = -tau * f
    return move


def heat_exchanger(body, motion):
    foot(body, 3, 2)
    with Part(body, .016) as p:
        # Horizontal cylindrical steam pressure vessel (3x2 matching er-heat-boiler)
        p.block((0, 0, .54), (2.42, 1.48, .64), IRON)
        p.drum(0, -.12, .72, 1.18, .58, TEAL, seg=16)
        p.block((0, -.08, .92), (2.15, .98, .68), TEAL)
        # Ribbed copper thermal transfer fins along the south heat face
        for x in (-0.82, -0.48, -0.14, 0.20, 0.54, 0.88):
            p.block((x, .42, .78), (.11, .42, .72), CU)
        # Top steam dome & safety relief pipe
        p.drum(0, -.12, 1.24, 1.54, .34, IRON, seg=16)
        p.rim((0, -.12, 1.52), .36, .06, .07, GOLD, segments=16)
        p.drum(-.88, -.12, 1.24, 1.46, .16, CU, seg=12)
        p.drum(.88, -.12, 1.24, 1.46, .16, CU, seg=12)
        # Glowing heat core viewport
        p.block((0, .58, .58), (1.30, .12, .22), EMBER)
    gauge(body, -1.05, -.68, .72, .12)
    # Spinning brass steam-circulation governor rotor on top of dome
    gov = assembly(motion, (0, -.12, 1.60))
    with Part(gov, .008) as p:
        p.drum(0, 0, -.05, .14, .09, BRIGHT, seg=12)
        p.rim((0, 0, .06), .42, .06, .06, SAFFRON, segments=20)
        for a in angles(4):
            p.block((.20 * cos(a), .20 * sin(a), .05), (.38, .075, .055), GOLD, (0, 0, a))
    def move(f):
        gov.rotation_euler.z = tau * f
    return move


def steam_turbine(body, motion):
    foot(body, 3, 5)
    with Part(body, .02) as p:
        # Heavy multi-stage axial cast-iron turbine bed (3x5, N-S axis)
        p.block((0, 0, .48), (2.36, 4.46, .52), IRON)
        # High-pressure & low-pressure ribbed conical-stepped turbine casings
        for sy, r0, l0, mat in ((-1.35, .74, 1.25, TEAL), (0.12, .92, 1.45, IRON), (1.42, .68, 1.15, TEAL)):
            p.block((0, sy, .92), (r0 * 1.95, l0, .86), mat)
            for dy in (-l0 * .35, 0.0, l0 * .35):
                p.block((0, sy + dy, 1.02), (r0 * 2.08, .12, .96), STEEL)
        # Side copper cross-over steam transfer manifolds
        for sx in (-1.02, 1.02):
            p.block((sx, -.45, 1.12), (.18, 2.55, .20), CU)
            for sy in (-1.45, 0.12, 1.25):
                p.block((sx * .82, sy, 1.12), (.42, .18, .18), CU)
        # Rear copper-wound electrical exciter barrel
        p.block((0, 1.55, 1.18), (1.28, .82, .62), CU)
        p.rim((0, 0.12, 1.44), .76, .10, .10, STEEL, segments=24)
    gauge(body, -1.08, -1.85, .82, .15)
    # Visible spinning central turbine flywheel + rear exciter rotor
    rot1 = assembly(motion, (0, 0.12, 1.50))
    with Part(rot1, .01) as p:
        p.rim((0, 0, 0), .68, .10, .09, SAFFRON, segments=24)
        for a in angles(6):
            p.block((.32 * cos(a), .32 * sin(a), .01), (.62, .085, .07), GOLD, (0, 0, a))
        p.drum(0, 0, -.06, .14, .16, BRIGHT, seg=12)
    rot2 = assembly(motion, (0, -1.35, 1.42))
    with Part(rot2, .009) as p:
        p.rim((0, 0, 0), .52, .08, .08, BRIGHT, segments=20)
        for a in angles(4):
            p.block((.24 * cos(a), .24 * sin(a), .01), (.46, .075, .06), SAFFRON, (0, 0, a))
    def move(f):
        rot1.rotation_euler.z = tau * f
        rot2.rotation_euler.z = -tau * f
    return move


def storage_tank(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        # Riveted cylindrical industrial pressure vessel
        p.drum(0, 0, .24, 1.56, 1.18, IRON, seg=24)
        p.drum(0, 0, .38, 1.44, 1.21, TEAL, seg=24)
        for z in (.42, .92, 1.42):
            p.rim((0, 0, z), 1.22, .06, .07, STEEL, segments=24)
        p.bolts(0, 0, 1.58, 1.04, 12, .042)
        # Top dome & central inspection hatch
        p.drum(0, 0, 1.56, 1.72, .88, IRON, seg=20)
        p.drum(0, 0, 1.72, 1.82, .42, GOLD, seg=12)
        # Diagonal pipe elbows matching storage-tank corner connections
        for sx, sy in ((-1, -1), (1, 1)):
            p.block((sx * 1.02, sy * 1.02, .46), (.42, .42, .38), CU)
        # Glass level gauge window on front face
        p.block((0, -1.18, .92), (.34, .12, .72), GLASS)
        p.block((0, -1.21, .92), (.42, .08, .78), STEEL)
    gauge(body, .62, -1.12, .88, .14)
    return lambda f: None


def solar_panel(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        # Heavy steel truss support matching er-optical-pv aesthetic
        p.block((0, .55, .48), (2.48, .92, .48), IRON)
        p.block((0, -.55, .36), (2.48, .92, .26), IRON)
        # Tilted dark-silicon industrial photovoltaic frame
        tilt = (0.34, 0, 0)
        p.block((0, 0, .74), (2.48, 2.26, .14), STEEL, tilt)
        p.block((0, 0, .82), (2.28, 2.06, .06), INK, tilt)
        # Copper collector busbars & metallic cell grid dividers
        for sx in (-0.76, 0.0, 0.76):
            p.block((sx, 0, .86), (.06, 2.04, .04), CU, tilt)
        for sy in (-0.68, 0.0, 0.68):
            p.block((0, sy, .86), (2.26, .05, .04), BRIGHT, tilt)
        # Verdigris junction inverter box at rear
        p.block((0, 1.02, .62), (.92, .36, .52), TEAL)
        p.block((0, 1.02, .90), (.78, .28, .08), GOLD)
    return lambda f: None


def accumulator(body, motion):
    foot(body, 2)
    with Part(body, .014) as p:
        # Heavy cast-iron insulated deck with twin copper capacitor columns
        p.block((0, 0, .42), (1.62, 1.56, .42), IRON)
        for sx in (-0.42, 0.42):
            p.drum(sx, 0, .42, 1.38, .32, TEAL, seg=16)
            for z in (.58, .82, 1.06, 1.28):
                p.rim((sx, 0, z), .35, .05, .06, CU, segments=16)
            p.drum(sx, 0, 1.38, 1.52, .20, GOLD, seg=12)
        p.block((0, 0, 1.44), (.88, .12, .12), CU)
    gauge(body, 0, -.76, .52, .11)
    # Glowing cyan capacitive charge ring + rotating polarity indicator
    arc = assembly(motion, (0, 0, 1.54))
    with Part(arc, .008) as p:
        p.rim((0, 0, 0), .46, .07, .07, BLUE, segments=20)
        for a in angles(2):
            p.block((.24 * cos(a), .24 * sin(a), .04), (.44, .08, .06), BRIGHT, (0, 0, a))
    def move(f):
        arc.rotation_euler.z = tau * f
        arc.location.z = 1.48 + .12 * (0.5 + 0.5 * sin(tau * f * 2))
    return move


def substation(body, motion):
    foot(body, 2)
    with Part(body, .014) as p:
        # Heavy cast-iron transformer oil tank & verdigris cooling radiator fins
        p.block((0, 0, .58), (1.56, 1.48, .72), IRON)
        p.block((0, 0, .98), (1.42, 1.34, .12), TEAL)
        for sx in (-0.82, 0.82):
            for sy in (-0.42, -0.14, 0.14, 0.42):
                p.block((sx, sy, .58), (.14, .09, .58), TEAL)
        # Riveted steel HV gantry legs & crossarm
        for sx in (-0.54, 0.54):
            for sy in (-0.46, 0.46):
                p.drum(sx, sy, .96, 2.28, .075, STEEL, seg=8)
        p.block((0, 0, 2.18), (1.32, 1.06, .12), IRON)
        p.block((0, 0, 2.30), (1.22, .96, .08), TEAL)
        # Three ribbed ceramic & copper HV insulator bushings on top
        for sx in (-0.44, 0.0, 0.44):
            p.drum(sx, 0, 2.32, 2.86, .13, BONE, seg=12)
            for z in (2.46, 2.62, 2.78):
                p.rim((sx, 0, z), .16, .04, .04, CU, segments=12)
            p.drum(sx, 0, 2.86, 2.98, .09, GOLD, seg=10)
    gauge(body, 0, -.74, .64, .11)
    return lambda f: None


def roboport(body, motion):
    foot(body, 4)
    with Part(body, .02) as p:
        # Heavy industrial logistics hangar & recessed steel landing deck
        p.block((0, .82, .88), (3.45, 1.65, 1.28), IRON)
        p.block((0, .82, 1.56), (3.32, 1.52, .16), TEAL)
        # Recessed front landing apron with hazard copper borders
        p.block((0, -.78, .34), (3.18, 1.65, .22), STEEL)
        p.block((0, -.78, .46), (2.72, 1.26, .06), INK)
        p.rim((0, -.78, .49), .56, .07, .05, SAFFRON, segments=24)
        # Four corner copper induction charging pylons
        for sx in (-1.38, 1.38):
            for sy in (-1.38, -.16):
                p.drum(sx, sy, .36, 1.35, .14, IRON, seg=10)
                p.drum(sx, sy, 1.22, 1.48, .17, CU, seg=10)
                p.drum(sx, sy, 1.46, 1.56, .11, BLUE, seg=10)
        # Hangar roof vent ribs
        for sx in (-1.05, -0.35, 0.35, 1.05):
            p.block((sx, .82, 1.68), (.36, 1.18, .14), STEEL)
    gauge(body, -1.55, .12, .95, .15)
    # Rotating top logistics transponder radar mast
    mast = assembly(motion, (0, .82, 1.82))
    with Part(mast, .01) as p:
        p.drum(0, 0, -.06, .34, .22, IRON, seg=14)
        p.block((0, 0, .34), (1.38, .16, .24), TEAL)
        p.block((0, 0, .34), (1.46, .08, .12), SAFFRON)
        for sx in (-0.68, 0.68):
            p.drum(sx, 0, .26, .52, .09, GOLD, seg=10)
    def move(f):
        mast.rotation_euler.z = tau * f
    return move


def radar(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        # Heavy octagonal cast-iron pedestal & verdigris azimuth ring
        p.drum(0, 0, .24, 1.12, .96, IRON, seg=8)
        p.drum(0, 0, 1.08, 1.26, 1.04, TEAL, seg=8)
        p.rim((0, 0, 1.28), .92, .10, .10, STEEL, segments=24)
        p.bolts(0, 0, 1.34, .86, 12, .038)
        for a in angles(4, pi / 4):
            p.block((.88 * cos(a), .88 * sin(a), .56), (.26, .26, .62), CU)
    gauge(body, 0, -1.04, .68, .13)
    # Rotating heavy industrial parabolic lattice dish + brass feed horn
    dish = assembly(motion, (0, 0, 1.40))
    with Part(dish, .01) as p:
        p.drum(0, 0, -.06, .26, .36, IRON, seg=12)
        p.block((0, .18, .58), (1.58, .18, .72), TEAL, (0.38, 0, 0))
        p.block((0, .14, .58), (1.64, .08, .12), SAFFRON, (0.38, 0, 0))
        for sx in (-0.52, 0.0, 0.52):
            p.block((sx, .15, .58), (.08, .12, .74), STEEL, (0.38, 0, 0))
        p.block((0, -.42, .68), (.12, .76, .12), CU)
        p.drum(0, -.76, .62, .80, .14, GOLD, seg=12)
    def move(f):
        dish.rotation_euler.z = tau * f
    return move


def electric_mining_drill(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        # Heavy cast-iron portal gantry + verdigris electric drive hood
        p.block((0, 0, .42), (2.52, 2.52, .38), IRON)
        for sx in (-1.02, 1.02):
            p.block((sx, 0, .96), (.34, 2.18, .88), IRON)
            p.block((sx, 0, 1.44), (.38, 2.12, .12), TEAL)
        # Rear copper-wound electric drive motor block
        p.block((0, .86, 1.02), (1.82, .68, .82), TEAL)
        p.block((0, .86, 1.46), (1.42, .48, .16), CU)
        # Front ore discharge chute
        p.block((0, -1.12, .56), (.86, .58, .44), STEEL)
        p.block((0, -1.26, .68), (.68, .32, .12), SAFFRON)
        # Central drill collar ring
        p.rim((0, -.12, 1.24), .76, .10, .12, STEEL, segments=24)
    gauge(body, 1.06, -.82, .76, .12)
    # Spinning heavy rock auger bit + top spur drive wheel
    auger = assembly(motion, (0, -.12, 1.28))
    with Part(auger, .009) as p:
        p.drum(0, 0, -.52, .22, .38, STEEL, seg=16)
        p.rim((0, 0, .12), .62, .09, .08, SAFFRON, segments=20)
        for a in angles(4):
            p.block((.28 * cos(a), .28 * sin(a), .12), (.56, .10, .07), GOLD, (0, 0, a))
        p.drum(0, 0, .10, .28, .16, BRIGHT, seg=12)
    def move(f):
        auger.rotation_euler.z = tau * f
        auger.location.z = 1.24 + .09 * sin(tau * f * 2)
    return move
