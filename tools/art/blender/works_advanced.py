"""Advanced optional megastructure buildings: nuclear, cryogenics, bio-industry, metallurgy, EM, high-energy & optics."""
from math import cos, sin, pi, tau
from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, STONE,
    EMBER, HOT, BLUE, GLASS, SIDES, ROTX, ROTY, Part, assembly, rigid, tube, foot,
    angles, gauge, flywheel, cog,
)
from works_heat import stack
from works_launch import bottle
from works_power import vane


def fission_reactor(body, motion):
    foot(body, 5)
    with Part(body, .024) as p:
        # Heavy octagonal steel-and-concrete biological shield
        p.drum(0, 0, .24, 1.55, 1.88, STONE, seg=8)
        p.drum(0, 0, 1.52, 1.72, 1.94, IRON, seg=8)
        p.drum(0, 0, 1.72, 1.84, 1.66, TEAL, seg=8)
        p.rim((0, 0, 1.88), 1.62, .16, .18, STEEL, segments=32)
        p.bolts(0, 0, 1.97, 1.54, 16, .048)
        # Central reactor vessel head & glowing Cherenkov/core sight port
        p.drum(0, 0, 1.68, 2.02, 1.18, IRON)
        p.drum(0, 0, 2.02, 2.08, .92, INK)
        p.drum(0, 0, 2.06, 2.10, .80, BLUE)
        # Four heavy copper primary heat-transfer header manifolds
        for a in angles(4, pi / 4):
            cx, cy = 1.62 * cos(a), 1.62 * sin(a)
            p.drum(cx, cy, .30, 1.60, .30, CU, seg=12)
            p.drum(cx, cy, 1.58, 1.74, .34, STEEL, seg=12)
        # Perimeter catwalk & handrails
        for s in SIDES:
            p.rail((s * 1.95, -1.45, 1.85), (s * 1.95, 1.45, 1.85))
            p.rail((-1.45, s * 1.95, 1.85), (1.45, s * 1.95, 1.85))
    gauge(body, 0, -1.85, 1.55, .18)
    # Moving bank of 6 vertical control-rod actuators + central rotating indexing spider
    rods = []
    for i, a in enumerate(angles(6)):
        r_arm = assembly(motion, (.58 * cos(a), .58 * sin(a), 2.10))
        with Part(r_arm, .009) as p:
            p.drum(0, 0, 0, .72, .085, BRIGHT, seg=12)
            p.drum(0, 0, .68, .82, .125, SAFFRON if i % 2 == 0 else RED, seg=8)
            p.drum(0, 0, .82, .90, .06, GOLD, seg=6)
        rods.append(r_arm)
    spider = assembly(motion, (0, 0, 2.12))
    with Part(spider, .01) as p:
        p.rim((0, 0, 0), .84, .09, .08, SAFFRON, segments=24)
        for a in angles(3):
            p.block((.40 * cos(a), .40 * sin(a), .02), (.78, .09, .07), GOLD, (0, 0, a))
        p.drum(0, 0, -.04, .14, .18, STEEL)
    def move(f):
        spider.rotation_euler.z = tau * f / 3
        for i, r_arm in enumerate(rods):
            r_arm.location.z = 2.02 + .26 * (0.5 + 0.5 * sin(tau * f + i * pi / 3))
    return move


def fusion_reactor(body, motion):
    foot(body, 5)
    with Part(body, .022) as p:
        # Cryostat pedestal & dark vacuum chamber well
        p.drum(0, 0, .24, 1.15, 2.02, IRON, seg=16)
        p.drum(0, 0, 1.15, 1.28, 2.08, TEAL, seg=16)
        p.drum(0, 0, 1.22, 1.32, 1.56, INK, seg=32)
        p.drum(0, 0, .95, 1.75, .58, STEEL, seg=24)
        p.drum(0, 0, 1.75, 1.98, .44, CU, seg=16)
        p.drum(0, 0, 1.98, 2.12, .26, BRIGHT, seg=12)
        # 8 D-shaped superconducting toroidal field coils arranged radially
        for a in angles(8):
            rx, ry = 1.25 * cos(a), 1.25 * sin(a)
            p.block((rx, ry, 1.58), (1.12, .24, .76), CU, (0, 0, a))
            p.block((1.55 * cos(a), 1.55 * sin(a), 1.58), (.30, .30, .92), TEAL, (0, 0, a))
            p.block((1.25 * cos(a), 1.25 * sin(a), 2.00), (1.02, .16, .12), BRIGHT, (0, 0, a))
        # Equatorial cryogenic collector ring
        p.rim((0, 0, 1.28), 1.98, .12, .16, BONE, segments=32)
        p.bolts(0, 0, 1.36, 1.92, 16, .04)
    # Luminous plasma confinement torus + spinning magnetic-flux rotor bars
    plasma = assembly(motion, (0, 0, 1.55))
    with Part(plasma, 0) as p:
        p.rim((0, 0, 0), 1.22, .26, .28, BLUE, segments=36)
        for i, a in enumerate(angles(6)):
            p.block((1.12 * cos(a), 1.12 * sin(a), .18), (.42, .14, .10), HOT if i % 2 == 0 else BLUE, (0, 0, a))
    crown = assembly(motion, (0, 0, 2.12))
    vane(crown, .74, 6, SAFFRON)
    def move(f):
        plasma.rotation_euler.z = tau * f / 2
        crown.rotation_euler.z = -tau * f / 3
    return move


def heat_pump(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        # Cold-side frosted insulated receiver (North) & copper condenser fins (South)
        p.block((0, .58, .72), (2.05, .82, .86), TEAL)
        p.block((0, .58, 1.18), (1.88, .66, .12), BONE)
        p.block((0, -.62, .68), (2.05, .74, .78), IRON)
        for i in range(9):
            p.block((-.82 + i * .205, -.62, 1.16), (.07, .64, .32), CU)
        # Dual vertical compressor cylinder barrels
        for s in SIDES:
            p.drum(s * .52, 0, .42, 1.32, .36, STEEL, seg=20)
            p.rim((s * .52, 0, 1.34), .39, .08, .10, IRON, segments=20)
            p.bolts(s * .52, 0, 1.39, .34, 8, .026)
    tube(body, [(-.82, .58, 1.18), (-.82, .05, 1.32), (-.52, 0, 1.32)], .06, BLUE)
    tube(body, [(.52, 0, 1.32), (.82, -.25, 1.32), (.82, -.62, 1.18)], .06, CU)
    # Reciprocating dual pistons + spinning central compressor flywheel
    pistons = []
    for s in SIDES:
        pist = assembly(motion, (s * .52, 0, 1.48))
        with Part(pist, .008) as p:
            p.drum(0, 0, -.18, .24, .22, BRIGHT, seg=16)
            p.drum(0, 0, .24, .34, .28, SAFFRON if s > 0 else BLUE, seg=16)
        pistons.append(pist)
    wheel = rigid(motion, (0, -.98, .78), ROTX)
    flywheel(wheel, .42, 6, SAFFRON)
    def move(f):
        wheel.rotation_euler = (pi / 2, tau * f, 0)
        pistons[0].location.z = 1.40 + .22 * sin(tau * f)
        pistons[1].location.z = 1.40 - .22 * sin(tau * f)
    return move


def cooling_tower(body, motion):
    foot(body, 3)
    with Part(body, .020) as p:
        # Wet basin & tapered industrial riveted cooling stack
        p.drum(0, 0, .24, .68, 1.24, TEAL, 1.16, seg=24)
        p.drum(0, 0, .68, 1.48, 1.16, IRON, .92, seg=24)
        p.drum(0, 0, 1.48, 1.96, .92, STEEL, 1.04, seg=24)
        p.rim((0, 0, 1.98), 1.06, .10, .14, TEAL, segments=32)
        p.drum(0, 0, 1.72, 1.88, .90, INK, seg=24)
        # Side intake louver housings
        for a in angles(4):
            p.block((1.08 * cos(a), 1.08 * sin(a), .48), (.34, .72, .42), STEEL, (0, 0, a))
            p.vents(1.16 * cos(a), 1.16 * sin(a), .70, .42, 4)
        p.bolts(0, 0, 2.05, .98, 16, .032)
    # Large 6-blade top exhaust fan rotor
    fan = assembly(motion, (0, 0, 1.94))
    vane(fan, .86, 6, SAFFRON)
    def move(f):
        fan.rotation_euler.z = tau * f / 3
    return move


def bioreactor(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        p.block((0, 0, .38), (2.25, 2.15, .34), IRON)
        # Twin vertical glazed photobioreactor vats with brass collars & top rims
        for s in SIDES:
            p.drum(s * .56, -.05, .52, 1.56, .54, GLASS, seg=24)
            p.drum(s * .56, -.05, .52, .66, .58, TEAL, seg=24)
            p.drum(s * .56, -.05, 1.02, 1.12, .57, GOLD, seg=24)
            p.rim((s * .56, -.05, 1.58), .58, .09, .14, STEEL, segments=24)
            p.drum(s * .56, -.05, 1.46, 1.52, .48, TEAL, seg=24)
        # Rear nutrient header & warm-water jacket coil
        p.block((0, .84, .92), (1.78, .38, .92), TEAL)
        for i in range(4):
            p.rod((-.82, .62, .68 + i * .20), (.82, .62, .68 + i * .20), .045, CU)
    gauge(body, 0, -.92, .72)
    # Dual counter-rotating open-top paddle agitators clearly visible above vat rims
    stirrers = []
    for s in SIDES:
        st = assembly(motion, (s * .56, -.05, 1.62))
        with Part(st, .008) as p:
            p.block((0, 0, 0), (.88, .12, .10), SAFFRON)
            p.block((0, 0, 0), (.12, .88, .10), BONE)
            p.drum(0, 0, -.12, .16, .16, GOLD)
        stirrers.append(st)
    def move(f):
        stirrers[0].rotation_euler.z = tau * f / 2
        stirrers[1].rotation_euler.z = -tau * f / 2
    return move


def blast_furnace(body, motion):
    foot(body, 4)
    with Part(body, .022) as p:
        # Heavy masonry-and-iron blast furnace hearth & tapered stack
        p.drum(0, 0, .28, 1.15, 1.46, IRON, 1.38, seg=16)
        p.drum(0, 0, 1.15, 2.35, 1.34, STONE, .96, seg=16)
        for z, r in [(1.18, 1.42), (1.62, 1.24), (2.06, 1.08)]:
            p.rim((0, 0, z), r, .10, .14, IRON, segments=24)
        # Hot-blast bustle pipe ring around hearth
        p.rim((0, 0, .92), 1.56, .16, .20, CU, segments=24)
        # Glowing hearth tuyere ports
        for a in angles(8):
            p.block((1.38 * cos(a), 1.38 * sin(a), .62), (.18, .22, .22), EMBER, (0, 0, a))
        # Twin hot-blast stoves on rear corners
        for s in SIDES:
            bottle(body, s * 1.38, .92, .42, 1.95, TEAL, SAFFRON)
    # Oscillating top charging bell + pulsing glowing furnace mouth
    bell = assembly(motion, (0, 0, 2.38))
    with Part(bell, .012) as p:
        p.drum(0, 0, 0, .38, .76, STEEL, .26, seg=16)
        p.drum(0, 0, .38, .54, .22, SAFFRON, seg=12)
    glow = assembly(motion, (0, 0, 2.34))
    with Part(glow, 0) as p:
        p.drum(0, 0, 0, .12, .82, HOT, seg=20)
    def move(f):
        k = 0.5 + 0.5 * sin(tau * f)
        bell.location.z = 2.36 + .28 * k
        bell.rotation_euler.z = tau * f / 2
        glow.scale.x = glow.scale.y = .72 + .28 * k
    return move


def molten_pool(body, motion):
    foot(body, 3)
    with Part(body, .020) as p:
        p.drum(0, 0, .28, 1.10, 1.24, IRON, seg=16)
        p.rim((0, 0, 1.12), 1.28, .22, .18, STONE, segments=24)
        p.drum(0, 0, .96, 1.08, 1.02, EMBER, seg=24)
        p.drum(0, 0, 1.06, 1.10, .74, HOT, seg=20)
        # Overhead slag skimmer bridge
        p.block((0, 0, 1.34), (2.48, .28, .18), STEEL)
        for s in SIDES:
            p.block((s * 1.18, 0, .86), (.26, .52, 1.02), IRON)
        p.bolts(0, 0, 1.21, 1.18, 16, .035)
    return lambda f: None


def casting_machine(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        # Heavy billet casting bed & tundish pour ladle
        p.block((0, 0, .42), (2.32, 1.88, .36), IRON)
        p.block((0, .58, .92), (1.76, .56, .68), TEAL)
        p.block((0, .58, 1.26), (1.42, .36, .12), EMBER)
        for s in SIDES:
            p.block((s * 1.08, -.28, .72), (.20, 1.34, .46), STEEL)
    # Reciprocating ingot mold carriage + rotating billet rollers
    carriage = assembly(motion, (0, -.28, .78))
    with Part(carriage, .01) as p:
        p.block((0, 0, 0), (.86, .92, .26), SAFFRON)
        p.block((0, 0, .14), (.62, .68, .08), HOT)
        p.block((0, 0, -.04), (1.02, .18, .12), BRIGHT)
    rollers = []
    for y in (-.72, -.28, .16):
        r = rigid(motion, (0, y, .58))
        with Part(r, .008) as p:
            p.rod((-.92, 0, 0), (.92, 0, 0), .13, STEEL)
            p.block((0, 0, .12), (1.68, .07, .07), GOLD)
        rollers.append(r)
    def move(f):
        carriage.location.x = .52 * sin(tau * f)
        for r in rollers:
            r.rotation_euler.x = tau * f
    return move


def superconducting_coil(body, motion):
    foot(body, 2)
    with Part(body, .015) as p:
        # Cryogenic dewar core & copper-niobium windings
        p.drum(0, 0, .24, 1.32, .66, TEAL, seg=24)
        for i in range(6):
            p.drum(0, 0, .42 + i * .15, .50 + i * .15, .74, CU if i % 2 == 0 else BLUE, seg=24)
        p.rim((0, 0, 1.36), .72, .12, .12, BONE, segments=24)
        p.drum(0, 0, 1.24, 1.38, .54, INK, seg=20)
        p.bolts(0, 0, 1.42, .66, 12, .028)
    # Rotating superconducting flux ring & top cryocooler spinner
    ring = assembly(motion, (0, 0, 1.42))
    with Part(ring, .008) as p:
        p.rim((0, 0, 0), .46, .08, .10, BLUE, segments=24)
        for a in angles(3):
            p.block((.24 * cos(a), .24 * sin(a), .04), (.44, .09, .08), BRIGHT, (0, 0, a))
        p.drum(0, 0, -.04, .14, .14, SAFFRON)
    def move(f):
        ring.rotation_euler.z = tau * f / 3
    return move


def induction_heater(body, motion):
    foot(body, 3)
    with Part(body, .018) as p:
        p.block((0, 0, .40), (2.26, 2.26, .34), IRON)
        # Ceramic furnace crucible wrapped in heavy helical copper induction rings
        p.drum(0, 0, .54, 1.48, .88, STONE, seg=24)
        for i in range(5):
            p.rim((0, 0, .66 + i * .20), 1.02, .12, .11, CU, segments=28)
        for s in SIDES:
            p.block((s * 1.04, 0, .92), (.26, .68, 1.12), TEAL)
            p.drum(s * 1.04, 0, 1.48, 1.66, .14, BONE, seg=12)
        p.drum(0, 0, 1.36, 1.48, .72, INK, seg=24)
    # Rotating glowing eddy-current melt core & copper bus arms
    melt = assembly(motion, (0, 0, 1.50))
    with Part(melt, .006) as p:
        p.drum(0, 0, -.04, .04, .66, EMBER, seg=24)
        for i, a in enumerate(angles(4)):
            p.block((.34 * cos(a), .34 * sin(a), .05), (.56, .14, .08), HOT if i % 2 == 0 else SAFFRON, (0, 0, a))
        p.drum(0, 0, .02, .16, .20, GOLD)
    def move(f):
        melt.rotation_euler.z = tau * f / 2
    return move


def particle_injector(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        p.block((0, 0, .42), (2.24, 2.24, .34), IRON)
        # High-voltage accelerator dome + ceramic standoff stack
        p.drum(0, .28, .58, 1.52, .72, TEAL, .56, seg=24)
        for i in range(4):
            p.drum(0, .28, .72 + i * .20, .80 + i * .20, .76 - i * .04, BONE, seg=24)
        # Forward beam launch barrel
        p.rod((0, -.20, .96), (0, -1.24, .96), .30, STEEL)
        p.rim((0, -1.16, .96), .36, .08, .12, CU, segments=20, turn=ROTX)
    # Rotating HV ion-source rotor & pulsing plasma barrel ring
    rotor = assembly(motion, (0, .28, 1.56))
    with Part(rotor, .008) as p:
        p.rim((0, 0, 0), .52, .09, .10, BLUE, segments=24)
        for a in angles(4):
            p.block((.28 * cos(a), .28 * sin(a), .04), (.46, .10, .09), SAFFRON, (0, 0, a))
        p.drum(0, 0, -.04, .18, .18, BRIGHT)
    def move(f):
        rotor.rotation_euler.z = tau * f / 2
    return move


def accelerator_cavity(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        p.block((0, 0, .38), (2.28, 2.18, .32), IRON)
        # Three copper RF resonant cavity cells along central beam axis
        for x in (-.68, 0.0, .68):
            p.rod((x - .22, 0, .98), (x + .22, 0, .98), .58, CU)
            p.rod((x - .28, 0, .98), (x + .28, 0, .98), .34, STEEL)
        for s in SIDES:
            p.block((0, s * .86, .92), (1.92, .30, .78), TEAL)
            p.vents(0, s * .88, 1.32, 1.40, 4)
    # Rotating RF phase-tuner crown & glowing waveguide rings
    tuner = assembly(motion, (0, 0, 1.58))
    with Part(tuner, .008) as p:
        p.rim((0, 0, 0), .58, .10, .10, BLUE, segments=24)
        for a in angles(3):
            p.block((.30 * cos(a), .30 * sin(a), .04), (.52, .11, .08), GOLD, (0, 0, a))
        p.drum(0, 0, -.04, .16, .16, BRIGHT)
    def move(f):
        tuner.rotation_euler.z = -tau * f / 3
    return move


def bending_magnet(body, motion):
    foot(body, 3)
    with Part(body, .018) as p:
        p.block((0, 0, .40), (2.28, 2.28, .34), IRON)
        # Heavy C-yoke dipole iron core & copper excitation coils
        p.block((-.42, .42, 1.06), (1.28, 1.28, 1.08), TEAL)
        p.block((.48, -.48, .84), (1.06, 1.06, .62), IRON)
        for z in (.74, 1.08, 1.42):
            p.block((-.42, .42, z), (1.42, 1.42, .14), CU)
        p.bolts(-.42, .42, 1.62, .52, 8, .036)
        # Curved beam vacuum chamber
        p.rod((-.98, -.18, .96), (.18, -.18, .96), .22, BRIGHT)
        p.rod((.18, -.18, .96), (.18, -1.16, .96), .22, BRIGHT)
        p.drum(.18, -.18, .74, 1.18, .26, STEEL, seg=16)
    return lambda f: None


def beam_extractor(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        p.block((0, 0, .40), (2.24, 2.24, .34), IRON)
        # Straight vacuum beam tube + perpendicular septum branch
        p.rod((-1.18, 0, .96), (1.18, 0, .96), .24, BRIGHT)
        p.rod((0, 0, .96), (0, -1.18, .96), .22, STEEL)
        p.block((0, .28, 1.02), (1.16, 1.04, .96), TEAL)
        p.block((0, .28, 1.54), (.92, .82, .14), SAFFRON)
        for s in SIDES:
            p.drum(s * .42, .28, 1.58, 1.76, .16, CU, seg=12)
        p.bolts(0, .28, 1.62, .38, 6, .03)
    return lambda f: None


def particle_target(body, motion):
    foot(body, 3)
    with Part(body, .018) as p:
        p.block((0, 0, .40), (2.28, 2.28, .34), IRON)
        # Heavy shielded target bunker & cooling manifolds
        p.drum(0, 0, .54, 1.48, 1.04, IRON, seg=12)
        p.rim((0, 0, 1.50), 1.08, .16, .16, TEAL, segments=24)
        p.drum(0, 0, 1.38, 1.48, .82, INK, seg=24)
        for a in angles(4, pi / 4):
            p.block((.96 * cos(a), .96 * sin(a), .96), (.34, .34, .96), STEEL, (0, 0, a))
        p.bolts(0, 0, 1.58, .96, 12, .035)
    # Rotating target drum carousel + glowing beam impact ring
    drum = assembly(motion, (0, 0, 1.54))
    with Part(drum, .009) as p:
        p.rim((0, 0, 0), .70, .14, .12, SAFFRON, segments=24)
        for i, a in enumerate(angles(6)):
            p.drum(.52 * cos(a), .52 * sin(a), -.04, .14, .12, BLUE if i % 2 == 0 else BRIGHT, seg=10)
        p.drum(0, 0, -.04, .18, .22, CU)
    def move(f):
        drum.rotation_euler.z = tau * f / 3
    return move


def laser_emitter(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        p.block((0, 0, .40), (2.22, 2.22, .34), IRON)
        # Optical bench & solid-state gain tube
        p.block((0, .28, .88), (1.76, 1.36, .66), TEAL)
        p.rod((0, .58, 1.18), (0, -1.08, 1.18), .28, STEEL)
        p.rod((0, .18, 1.18), (0, -.76, 1.18), .34, GLASS)
        p.rim((0, -1.04, 1.18), .36, .09, .14, GOLD, segments=24, turn=ROTX)
        for s in SIDES:
            for i in range(4):
                p.block((s * .86, .48 - i * .32, .96), (.22, .16, .62), CU)
    # Rotating Q-switch shutter wheel & pulsing emitter core
    wheel = assembly(motion, (0, .28, 1.48))
    with Part(wheel, .008) as p:
        p.rim((0, 0, 0), .56, .10, .10, SAFFRON, segments=24)
        for a in angles(4):
            p.block((.28 * cos(a), .28 * sin(a), .03), (.50, .10, .08), BLUE, (0, 0, a))
        p.drum(0, 0, -.04, .16, .18, BRIGHT)
    def move(f):
        wheel.rotation_euler.z = tau * f / 2
    return move


def optical_processor(body, motion):
    foot(body, 3)
    with Part(body, .016) as p:
        p.block((0, 0, .38), (2.28, 2.28, .32), IRON)
        # Lithography clean-table bed & side gantry rails
        p.block((0, 0, .66), (1.88, 1.88, .26), STEEL)
        p.drum(0, 0, .78, .86, .68, INK, seg=24)
        for s in SIDES:
            p.block((s * 1.02, 0, 1.12), (.22, 2.04, .92), TEAL)
            p.rod((s * 1.02, -.92, 1.54), (s * 1.02, .92, 1.54), .07, BRIGHT)
    # Moving lithography gantry bridge + rotating wafer chuck
    gantry = assembly(motion, (0, 0, 1.58))
    with Part(gantry, .01) as p:
        p.block((0, 0, 0), (2.18, .34, .22), SAFFRON)
        p.drum(0, 0, -.28, .18, .22, GOLD, seg=16)
        p.drum(0, 0, -.34, -.26, .10, BLUE, seg=12)
    wafer = assembly(motion, (0, 0, .88))
    with Part(wafer, .006) as p:
        p.drum(0, 0, 0, .06, .56, BLUE, seg=24)
        p.block((0, 0, .07), (.96, .08, .04), BRIGHT)
        p.block((0, 0, .07), (.08, .96, .04), BRIGHT)
    def move(f):
        gantry.location.y = .62 * sin(tau * f)
        wafer.rotation_euler.z = tau * f / 2
    return move


def solar_heliostat(body, motion):
    foot(body, 2)
    with Part(body, .014) as p:
        p.drum(0, 0, .24, .88, .32, IRON, .24, seg=16)
        p.drum(0, 0, .88, 1.02, .36, TEAL, seg=16)
        p.bolts(0, 0, 1.02, .30, 8, .024)
    # Gently tracking gimbal mirror panel
    mirror = assembly(motion, (0, 0, 1.24))
    with Part(mirror, .009) as p:
        p.block((0, 0, 0), (1.42, 1.18, .10), STEEL)
        p.block((0, 0, .06), (1.28, 1.04, .04), BRIGHT)
        p.block((0, 0, .085), (1.22, .05, .02), GOLD)
        p.block((0, 0, .085), (.05, .98, .02), GOLD)
    def move(f):
        mirror.rotation_euler = (.38 + .14 * sin(tau * f), .18 * cos(tau * f), .28 * sin(tau * f))
    return move


def optical_absorber(body, motion):
    foot(body, 2)
    with Part(body, .015) as p:
        p.block((0, 0, .42), (1.46, 1.46, .40), IRON)
        p.drum(0, 0, .62, 1.18, .66, TEAL, .74, seg=24)
        p.rim((0, 0, 1.22), .76, .12, .14, CU, segments=24)
        p.drum(0, 0, 1.06, 1.18, .60, INK, seg=24)
        p.drum(0, 0, 1.16, 1.20, .38, EMBER, seg=20)
        p.bolts(0, 0, 1.29, .68, 12, .025)
    return lambda f: None


def optical_pv(body, motion):
    foot(body, 2)
    with Part(body, .014) as p:
        p.block((0, 0, .40), (1.48, 1.48, .34), IRON)
        # Tilted photovoltaic concentrator grid & copper busbar
        p.block((0, 0, .88), (1.44, 1.32, .12), STEEL, (.34, 0, 0))
        p.block((0, -.02, .94), (1.30, 1.18, .04), GLASS, (.34, 0, 0))
        for i in range(-2, 3):
            p.block((i * .26, -.02, .97), (.03, 1.16, .02), BLUE, (.34, 0, 0))
        for s in SIDES:
            p.drum(s * .54, .56, .58, 1.08, .10, BONE, seg=10)
    return lambda f: None
