"""Wave 1 Megastructure Cores inventory miniatures (64x64 icons)."""
from math import cos, sin, pi

from industry_kit import (
    icon, Part, mount, angles, axle, flange, wheel, tube,
    SIDES, ROTX, ROTY,
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, STONE,
    EMBER, HOT, BLUE, GLASS, SKY, ICE, ORANGE, YELLOW, NAVY, RUBY,
)


@icon("er-bucket-wheel-excavator", az=-28, el=22)
def bucket_wheel_excavator_icon(p):
    # Heavy crawler undercarriage + teal truss boom + giant saffron 12-bucket wheel
    with Part(p, .028) as m:
        for s in SIDES:
            m.block((s * .68, -.16, .18), (.46, 1.38, .34), INK)
            m.block((s * .68, -.16, .34), (.38, 1.18, .18), IRON)
        m.block((0, -.12, .54), (1.42, 1.18, .38), TEAL)
        m.block((.52, -.42, .96), (.84, .68, .54), TEAL)
        m.block((.52, -.76, 1.02), (.62, .08, .26), GLASS)
        # Inclined boom arm extending left-upward
        m.beam((.35, -.12, .78), (-.78, .08, 1.56), .26, .28, SAFFRON)
        m.beam((.52, -.42, 1.24), (-.78, .08, 1.56), .12, .12, BRIGHT)
    # Heroic foreground bucket wheel
    hub = mount(p, (-.82, .08, 1.54), 1.02, turn=(pi / 2, 0, .28))
    with Part(hub, .024) as m:
        m.rim((0, 0, 0), .88, .18, .24, IRON, segments=32)
        m.rim((0, 0, .12), .84, .09, .06, YELLOW, segments=32)
        for a in angles(6):
            m.block((.44 * cos(a), .44 * sin(a), 0), (.72, .12, .12), SAFFRON, (0, 0, a))
        for i, a in enumerate(angles(12)):
            bx, by = 1.02 * cos(a), 1.02 * sin(a)
            m.block((bx, by, 0), (.28, .24, .34),
                    RUBY if i % 4 == 0 else (SAFFRON if i % 2 == 0 else STEEL), (0, 0, a + .22))
            m.block((bx + .10 * cos(a), by + .10 * sin(a), 0), (.10, .22, .36), BRIGHT, (0, 0, a + .22))
        m.drum(0, 0, -.18, .20, .28, GOLD, seg=12)
        m.drum(0, 0, .20, .28, .16, BRIGHT, seg=6)


@icon("er-deep-crust-borehole", az=24, el=24)
def deep_crust_borehole_icon(p):
    # Tall 4-leg derrick, ruby BOP collar, cryo-ice ring, helical gold/steel auger & top laser crown
    with Part(p, .026) as m:
        m.drum(0, 0, .06, .34, 1.08, STONE, .98, seg=10)
        m.drum(0, 0, .34, .64, .82, RUBY, seg=12)
        m.rim((0, 0, .68), .88, .16, .16, ICE, segments=24)
        for sx in SIDES:
            for sy in SIDES:
                m.beam((sx * .92, sy * .86, .14), (sx * .42, sy * .38, 2.38), .15, .15, TEAL)
        m.block((0, 0, 2.40), (1.06, .98, .22), IRON)
        m.rim((0, 0, 2.54), .48, .12, .14, GOLD, segments=20)
        m.drum(0, 0, 2.50, 2.60, .34, BLUE, seg=16)
        # Central plunging helical drill string
        m.drum(0, 0, .18, 2.36, .18, BRIGHT, seg=16)
        for i in range(18):
            a = i * pi / 4
            z = .42 + i * .10
            m.block((.28 * cos(a), .28 * sin(a), z), (.32, .12, .08),
                    YELLOW if i % 2 == 0 else GOLD, (.28, 0, a))
        # Travelling block near top
        m.block((0, 0, 1.88), (.66, .52, .34), SAFFRON)
        m.block((0, -.28, 1.88), (.46, .06, .18), INK)
    tube(p, [(-.82, -.22, .68), (-1.12, -.12, 1.18), (-.62, .08, 1.56)], .082, CU)


@icon("er-forging-press", az=20, el=22)
def forging_press_icon(p):
    # Monumental 4-column press arch + saffron drop ram + incandescent T5 die hearth
    with Part(p, .028) as m:
        m.block((0, 0, .20), (2.28, 1.64, .38), IRON)
        m.block((0, -.04, .48), (1.42, 1.06, .22), STONE)
        # Glowing T5 isothermal die billet
        m.block((0, -.04, .64), (1.08, .76, .14), EMBER)
        m.block((0, -.04, .72), (.74, .50, .08), HOT)
        # Four heavy chrome tie-columns
        for sx in SIDES:
            for sy in SIDES:
                m.drum(sx * .88, sy * .58, .36, 2.18, .15, BRIGHT, seg=16)
                m.drum(sx * .88, sy * .58, 2.14, 2.34, .21, GOLD, seg=6)
        # Upper press crown entablature
        m.block((0, 0, 2.02), (2.26, 1.54, .42), TEAL)
        m.block((0, -.78, 2.02), (1.76, .08, .22), SAFFRON)
        # Heavy suspended drop-hammer ram + twin piston rods
        m.block((0, -.04, 1.24), (1.58, .92, .36), SAFFRON)
        m.block((0, -.52, 1.24), (1.32, .06, .16), INK)
        m.block((0, -.04, .98), (1.04, .74, .20), STEEL)
        for s in SIDES:
            m.drum(s * .44, -.04, 1.40, 1.88, .12, BRIGHT, seg=14)
            flange(m, (s * 1.12, 0, .42), (s * 1.38, 0, .42), .26, CU)
    wheel(p, (1.28, -.04, 1.48), .44, YELLOW, n=6, turn=ROTY)


@icon("er-mass-driver-launcher", az=-34, el=24, roll=-6)
def mass_driver_launcher_icon(p):
    # Dynamic inclined electromagnetic railgun with 4 glowing cryo-blue/copper coil rings
    with Part(p, .026) as m:
        m.block((-.54, 0, .18), (1.42, 1.24, .34), IRON)
        m.block((-.88, 0, .62), (.76, 1.12, .56), TEAL)
        for sy in SIDES:
            m.drum(-.92, sy * .34, .88, 1.26, .20, BONE, seg=14)
            m.drum(-.92, sy * .34, 1.24, 1.36, .14, CU, seg=10)
            m.beam((-.32, sy * .48, .32), (.34, sy * .38, 1.06), .15, .15, SAFFRON)
    barrel = mount(p, (-.42, 0, .74), 1.0, turn=(0, -.46, 0))
    with Part(barrel, .022) as m:
        for sy in SIDES:
            m.block((.96, sy * .34, 0), (2.28, .14, .22), BRIGHT)
        m.block((.96, 0, -.12), (2.24, .56, .12), NAVY)
        m.block((.96, 0, -.04), (2.20, .24, .06), BLUE)
        for i in range(4):
            x = .12 + i * .56
            m.rim((x, 0, .02), .62, .14, .20, IRON, segments=16, turn=ROTY)
            m.rim((x, 0, .02), .52, .11, .24, CU, segments=20, turn=ROTY)
            m.rim((x, 0, .02), .40, .07, .16, BLUE, segments=24, turn=ROTY)
        # Launching ballistic cargo pod emerging from muzzle
        m.rod((1.88, 0, .02), (2.44, 0, .02), .20, BONE, seg=18)
        m.rod((2.44, 0, .02), (2.74, 0, .02), .20, ORANGE, .06, seg=18)


@icon("er-mass-driver-catcher", az=24, el=38)
def mass_driver_catcher_icon(p):
    # Open hollow octagonal arrestor funnel + glowing cryo-blue braking coils + dual flanking flywheels
    with Part(p, .026) as m:
        m.block((0, 0, .18), (2.16, 1.72, .34), IRON)
        m.drum(0, 0, .30, .42, 1.02, INK, seg=24)
        # Hollow stepped octagonal shroud (OPEN TOP!)
        m.rim((0, 0, .56), 1.08, .22, .32, TEAL, segments=8)
        m.rim((0, 0, .88), 1.22, .22, .32, TEAL, segments=8)
        m.rim((0, 0, 1.12), 1.28, .22, .20, SAFFRON, segments=8)
        for z, r in ((.62, .76), (.90, .92)):
            m.rim((0, 0, z), r, .10, .10, BLUE, segments=24)
            m.rim((0, 0, z + .07), r + .08, .08, .08, CU, segments=24)
        m.drum(0, 0, .40, .64, .50, BRIGHT, seg=16)
        m.drum(0, 0, .64, .74, .28, ORANGE, seg=12)
        for sx in SIDES:
            for sy in SIDES:
                m.beam((sx * 1.16, sy * .86, .26), (sx * .86, sy * .64, 1.04), .14, .14, BRIGHT)
    for s in SIDES:
        wheel(p, (s * 1.24, 0, .64), .48, YELLOW, n=6, turn=ROTY)
