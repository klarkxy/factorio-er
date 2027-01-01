"""Mechanical icons. Expose the working end rather than the tile mounting."""
from math import pi, tau, sin, cos
from industry_kit import (
    icon, Part, mount, angles, axle, flange, wheel, tube, polygon,
    SIDES, ROTX, ROTY, IRON, INK, STEEL, BRIGHT, BONE, GOLD, CU, OAK, SAFFRON, ICE, EMBER,
    TEAL, RUBY, SKY, JADE, YELLOW, ORANGE, NAVY, BLUE, HOT, GLASS
)


@icon("er-hand-crank", az=-27, el=36)
def crank(p):
    with Part(p, .038) as m:
        m.drum(0, 0, 0, .21, 1.00, IRON, .86)
        m.drum(0, 0, .2, .49, .85, TEAL, .72)
        m.drum(0, 0, .49, .55, .75, STEEL)
        m.drum(0, 0, .54, .82, .32, IRON)
        m.bolts(0, 0, .54, .61, 6, .064)
    wheel(p, (0, 0, .79), .80, GOLD, turn=(0, 0, 0), n=5)
    with Part(p, .025) as m:
        m.drum(0, 0, 1, 1.25, .23, BRIGHT, seg=8)
        m.beam((0, 0, 1.12), (.97, .06, 1.12), .17, .32, SAFFRON)
        m.drum(.97, .06, .99, 1.37, .205, IRON)
        m.drum(.97, .06, 1.28, 2.03, .185, RUBY, .235)
        m.drum(.97, .06, 2.03, 2.12, .24, GOLD)
        m.drum(.97, .06, 2.12, 2.18, .125, BRIGHT, seg=6)


@icon("er-windmill", az=17, el=17)
def windmill(p):
    with Part(p, .02) as m:
        for s in SIDES:
            m.beam((0, .17, 1.58), (.67*s, .22, -.08), .21, .24, TEAL)
            m.block((.67*s, .22, -.08), (.42, .44, .20), IRON)
        m.drum(0, .16, .09, 1.45, .13, BRIGHT)
        m.block((0, .2, .16), (.97, .43, .19), GOLD)
        m.rod((0, .72, 1.53), (0, -.31, 1.53), .28, TEAL)
    rotor = mount(p, (0, -.32, 1.53), turn=ROTX)
    with Part(rotor, .019) as m:
        m.rim((0, 0, 0), .76, .069, .08, CU)
        m.drum(0, 0, -.06, .12, .35, IRON)
        m.drum(0, 0, .12, .21, .28, SAFFRON)
        m.drum(0, 0, .21, .32, .18, BRIGHT, seg=6)
    for i, a in enumerate(angles(6, -.13)):
        blade = mount(rotor, (0, 0, 0), turn=(0, 0, a))
        with Part(blade, .015) as m:
            m.block((.86, -.08, .02), (1.29, .095, .11), IRON)
            m.block((1., .095, .05), (.98, .398, .085), BONE if i % 2 == 0 else YELLOW, (.28, 0, 0))
            m.block((1.35, .095, .107), (.165, .415, .032), ORANGE if i % 2 == 0 else CU, (.28, 0, 0))
            m.block((1., .293, .132), (1., .044, .072), GOLD)


@icon("er-shaft", az=-32, el=32, roll=-18)
def shaft(p):
    with Part(p, .02) as m:
        m.rod((-1.41, 0, 0), (1.41, 0, 0), .285, BRIGHT, seg=36)
        m.block((0, -.245, .127), (2.14, .07, .085), INK)
        for s in SIDES:
            m.rod((s*.83, 0, 0), (s*1.13, 0, 0), .383, TEAL)
            m.rod((s*.78, 0, 0), (s*.875, 0, 0), .401, GOLD)
            flange(m, (s*1.09, 0, 0), (s*1.31, 0, 0), .54, CU, solid=True)
            m.rod((s*1.39, 0, 0), (s*1.52, 0, 0), .215, IRON, seg=8)


def auger(m, z0, height, r, paint):
    """Tapered continuous screw flight with a turned steel cutting edge."""
    last = None
    for i in range(121):
        t = i/120
        a = -tau*2.42*t
        u = r*(.34+.66*t)
        z = z0+height*t
        section = [(u*.36, z-.035), (u, z-.05), (u, z+.042), (u*.36, z+.113)]
        row = [m.bm.verts.new((x*cos(a), x*sin(a), h)) for x, h in section]
        if last:
            for k in range(4):
                face = m.bm.faces.new((row[k-1], row[k], last[k], last[k-1]))
                face.material_index = (CU, paint, BRIGHT, paint)[k]
        else:
            m.bm.faces.new(row).material_index = STEEL
        last = row
    m.bm.faces.new(last[::-1]).material_index = BRIGHT


@icon("er-mechanical-drill", az=-19, el=19, roll=28)
def drill(p):
    with Part(p, .022) as m:
        m.drum(0, 0, -.09, 1.65, .032, STEEL, .445)
        m.drum(0, 0, .14, 1.73, .127, SAFFRON, .44)
        m.drum(0, 0, 1.68, 1.87, .61, IRON)
        m.drum(0, 0, 1.84, 2.37, .73, TEAL, .655, seg=12)
        m.drum(0, 0, 2.35, 2.46, .68, GOLD, seg=12)
        m.drum(0, 0, 2.45, 2.61, .47, IRON, seg=12)
        m.drum(0, 0, 2.6, 2.69, .30, BRIGHT, seg=6)
        for s in SIDES:
            m.block((s*.69, 0, 2.01), (.24, .77, .53), STEEL)
            axle(m, (s*.63, -.37, 2.01), .191)
    with Part(p, .007) as m:
        auger(m, .22, 1.44, .69, YELLOW)


@icon("er-mechanical-assembler", az=23, el=21)
def press(p):
    with Part(p, .047) as m:
        m.block((0, 0, .14), (2.29, 1.05, .28), IRON)
        m.block((0, -.23, .36), (1.33, 1.1, .22), STEEL)
        m.block((0, -.29, .525), (.86, .73, .13), HOT)
        for s in SIDES:
            x = .90*s
            m.block((x, .16, 1), (.41, .62, 1.78), JADE)
            m.block((x, -.15, .91), (.23, .09, 1.09), IRON)
            m.drum(x, -.21, .49, 1.68, .081, BRIGHT)
            m.block((x, -.05, .33), (.48, .86, .21), TEAL)
        m.block((0, 0, 1.88), (2.45, 1., .56), JADE)
        m.drum(0, -.12, 2.16, 2.42, .42, GOLD)
        m.drum(0, -.12, 2.42, 2.54, .29, IRON)
        m.drum(0, -.18, 1.16, 1.63, .28, BRIGHT)
        m.block((0, -.18, 1.03), (1.12, .89, .29), IRON)
        m.block((0, -.628, 1.03), (1.10, .085, .20), YELLOW)
        for x in (-.96, .96):
            axle(m, (x, -.5, 1.9), .151)
    with Part(p, .009) as m:
        for i in range(-1, 2):
            m.block((.30*i, -.682, 1.03), (.13, .026, .206), INK, (0, .43, 0))


@icon("er-research-center", az=32, el=19)
def microscope(p):
    # Preserve the sample carousel and enlarge the microscope on its curved arm.
    with Part(p, .036) as m:
        m.drum(0, 0, 0, .26, .92, NAVY, 1.)
        m.drum(0, 0, .26, .39, 1., GOLD)
        m.drum(0, 0, .39, .54, .88, SKY, .78)
        m.drum(0, 0, .54, .63, .55, GLASS)
        m.block((0, -.14, .675), (.62, .59, .09), BLUE)
        for a in angles(8):
            m.block((.76*cos(a), .76*sin(a), .405), (.30, .20, .089), BONE, (0, 0, a))
        m.beam((.47, .46, .44), (.88, .45, 1.07), .38, .41, SKY)
        m.beam((.88, .45, 1.05), (.68, .13, 1.84), .39, .4, SKY)
        m.beam((.68, .13, 1.82), (-.31, .03, 1.82), .36, .44, SKY)
        axle(m, (.78, .05, 1.15), .33)
    scope = mount(p, (0, -.09, 1.17), turn=(0, -.44, 0))
    with Part(scope, .029) as m:
        m.drum(0, 0, -.19, .29, .129, GOLD, .252)
        m.drum(0, 0, .21, .39, .387, IRON)
        m.drum(0, 0, .39, 1.29, .322, BONE)
        m.drum(0, 0, 1.23, 1.34, .345, CU)
        m.drum(0, 0, 1.33, 1.56, .232, IRON)
        m.drum(0, 0, 1.56, 1.69, .283, SKY)
        m.drum(0, 0, 1.68, 1.73, .18, GLASS)


@icon("er-large-windmill", az=-19, el=13)
def wind_turbine(p):
    with Part(p, .025) as m:
        m.drum(0, .24, -.23, 1.58, .215, BONE, .15)
        m.drum(0, .24, -.23, .14, .38, SKY, .25)
        m.drum(0, .24, .12, .23, .29, GOLD)
        m.rod((0, .78, 1.59), (0, -.19, 1.59), .266, SKY, .31)
        for s in SIDES:
            m.beam((0, .24, .84), (s*.53, .24, -.22), .114, .14, IRON)
    rotor = mount(p, (0, -.22, 1.59), turn=ROTX)
    with Part(rotor, .02) as m:
        m.drum(0, 0, -.11, .18, .285, GOLD, .212)
        m.drum(0, 0, .17, .37, .23, SKY, .116)
    for a in angles(3, .48):
        blade = mount(rotor, (0, 0, 0), turn=(pi/2, 0, a))
        with Part(blade, .017) as m:
            polygon(m, [(.15, -.08), (.53, -.27), (1.59, .025),
                        (1.63, .17), (.49, .135), (.15, .09)], .12, BONE)
            m.block((1.361, .06, .069), (.19, .15, .209), ORANGE, (0, -.096, 0))


@icon("er-waterwheel", az=36, el=25)
def waterwheel(p):
    with Part(p, .025) as m:
        for a in angles(10):
            m.block((1.04*cos(a), 0, 1.04*sin(a)), (.33, 1.01, .16),
                    OAK, (0, -a, 0))
            m.block((1.14*cos(a), 0, 1.14*sin(a)), (.13, 1.05, .18),
                    SAFFRON, (0, -a, 0))
        m.rod((0, .79, 0), (0, -.89, 0), .18, STEEL)
        axle(m, (0, -.83, 0), .26)
    for s in SIDES:
        wheel(p, (0, s*.41, 0), .993, TEAL, n=8)
    for i in range(3):
        a = -1.05+i*.25
        tube(p, [(a, -.52, -.53), (a-.12, -.79, -.85), (a+.10, -.9, -1.03)], .063, SKY)


@icon("er-combustion-engine", az=19, el=26)
def combustion(p):
    with Part(p, .045) as m:
        m.block((0, .15, .21), (1.62, 1.05, .36), IRON)
        m.block((0, .04, .55), (1.29, 1.12, .77), RUBY)
        axle(m, (0, -.49, .54), .515)
    for s in SIDES:
        bank = mount(p, (.24*s, .02, .63), turn=(0, .473*s, 0))
        with Part(bank, .02) as m:
            m.drum(0, 0, 0, 1.07, .362, INK)
            for i in range(4):
                m.drum(0, 0, .27+i*.19, .38+i*.19, .452, STEEL)
            m.block((0, 0, 1.04), (.946, .9, .29), ORANGE)
            m.drum(0, 0, 1.19, 1.36, .194, BONE, seg=6)
            m.drum(0, 0, 1.36, 1.46, .104, GOLD)
        tube(p, [(s*.67, -.37, 1.38), (s*.91, -.61, 1.07),
                 (s*.74, -.61, .47), (s*1.04, -.24, .24)], .105, CU)


@icon("er-steam-engine", az=24, el=23)
def steam_engine(p):
    with Part(p, .034) as m:
        m.block((-.13, 0, .1), (2.99, .66, .25), IRON)
        m.rod((-.52, 0, .79), (-1.55, 0, .79), .48, JADE)
        for x in (-1.53, -.61):
            m.rod((x, 0, .79), (x+.096, 0, .79), .517, GOLD)
        m.rod((-.55, 0, .79), (.62, 0, .79), .137, BRIGHT)
        m.drum(-1.05, 0, 1.14, 1.66, .185, CU)
        m.drum(-1.05, 0, 1.58, 1.71, .278, IRON)
        m.drum(.56, .18, .19, .86, .277, TEAL)
        m.rod((.56, .26, .79), (.56, -.49, .79), .218, BRIGHT)
    wheel(p, (.56, -.41, .79), .87, SAFFRON)
    with Part(p, .021) as m:
        m.rod((.97, -.41, 1.11), (.97, -.7, 1.11), .134, IRON)
        m.beam((.97, -.68, 1.11), (-1.04, -.68, .68), .154, .124, BRIGHT)
        axle(m, (.97, -.71, 1.11), .17, CU)
        axle(m, (-1.03, -.64, .68), .177)


@icon("er-high-pressure-turbine", az=39, el=26, roll=-14)
def turbine(p):
    with Part(p, .019) as m:
        m.rod((-1.13, 0, 0), (1.09, 0, 0), .236, BRIGHT)
        for i in range(4):
            x, r = -.92+i*.51, .42+i*.19
            m.rod((x-.16, 0, 0), (x+.15, 0, 0), r*.74, GOLD)
            m.rim((x, 0, 0), r, .088, .17, TEAL if i < 3 else SKY, turn=ROTY)
            for a in angles(13):
                m.block((x, r*.756*cos(a), r*.756*sin(a)), (.12, .43*r, .155*r),
                        BRIGHT, (a, -.58, 0))
        flange(m, (.7, 0, 0), (.89, 0, 0), .385, IRON, solid=True)


@icon("er-underground-shaft", az=-31, el=34)
def underground_shaft(p):
    with Part(p, .026) as m:
        for s in SIDES:
            x = s*.821
            m.block((x, 0, .10), (.974, 1.18, .205), STEEL)
            m.block((x, 0, .214), (.826, 1.03, .113), INK)
            m.drum(x, 0, .24, .97, .357, TEAL)
            m.drum(x, 0, .34, .47, .42, SAFFRON)
            m.rod((x-s*.23, 0, .93), (s*1.32, 0, .93), .356, BRIGHT)
            flange(m, (s*1.21, 0, .93), (s*1.43, 0, .93), .434, CU, solid=True)
        m.rod((-.83, 0, .015), (.83, 0, .015), .19, STEEL)
        m.block((0, -.11, .15), (.57, .215, .12), SAFFRON)


@icon("er-gearbox", az=-18, el=19)
def gearbox(p):
    with Part(p, .048) as m:
        m.block((0, .33, .13), (2.58, .97, .26), IRON)
        m.block((-.45, .35, .62), (1.46, .69, 1.21), TEAL)
        m.block((.76, .35, .91), (.89, .63, 1.45), JADE)
        m.rod((-1.589, .32, .81), (1.437, .32, .81), .19, BRIGHT)
    wheel(p, (-.533, -.085, .845), .75, GOLD, n=5, teeth=12)
    wheel(p, (.625, -.11, 1.38), .447, BRIGHT, n=4, teeth=8, offset=.26)


@icon("er-clutch", az=28, el=23, roll=-10)
def clutch(p):
    with Part(p, .026) as m:
        for s in SIDES:
            m.rod((s*.27, 0, 0), (s*1.44, 0, 0), .239, BRIGHT)
            m.rod((s*.57, 0, 0), (s*1.01, 0, 0), .425, TEAL)
            m.rod((s*.94, 0, 0), (s*1.083, 0, 0), .464, CU)
            m.rod((s*.24, 0, 0), (s*.68, 0, 0), .69, IRON)
            m.rod((s*.46, 0, 0), (s*.61, 0, 0), .72, GOLD)
            for a in angles(6):
                m.block((s*.211, .5*sin(a), .5*cos(a)), (.216, .26, .27), BRIGHT, (-a, 0, 0))
        m.beam((.83, -.28, .12), (1.21, -.28, 1.22), .151, .16, STEEL)
        m.rod((1.13, -.28, .99), (1.26, -.28, 1.43), .167, RUBY)


@icon("er-flywheel", az=29, el=21)
def flywheel(p):
    wheel(p, (0, 0, 0), 1.1, CU, n=5, offset=.2)
    with Part(p, .029) as m:
        m.rim((0, 0, 0), 1.23, .188, .62, IRON, turn=ROTX)
        m.rim((0, -.32, 0), 1.224, .154, .079, SAFFRON, turn=ROTX)
        m.rim((0, .21, 0), 1.25, .089, .104, BRIGHT, turn=ROTX)
        m.rod((0, .67, 0), (0, -.58, 0), .227, STEEL)
        axle(m, (0, -.521, 0), .267)


def picker(p, a, b, c, paint):
    with Part(p, .028) as m:
        m.drum(a[0], 0, .02, .206, .542, IRON)
        m.drum(a[0], 0, .19, .39, .455, TEAL, .317)
        m.drum(a[0], 0, .39, a[2], .26, GOLD)
        for f, t, width in ((a, b, .35), (b, c, .248)):
            m.beam(f, t, width, .37, paint)
            m.rod((f[0], -.207, f[2]), (t[0], -.207, t[2]), .064, BRIGHT)
        for i, pt in enumerate((a, b, c)):
            x, _, z = pt
            axle(m, (x, -.184, z), (.32, .269, .21)[i])
        for s in SIDES:
            x, _, z = c
            m.beam(c, (x+.28*s, 0, z-.31), .133, .26, INK)
            m.beam((x+.28*s, 0, z-.31), (x+.17*s, 0, z-.61), .101, .26, BRIGHT)


@icon("er-mechanical-inserter", az=-26, el=20)
def inserter(p):
    picker(p, (-.6, 0, .55), (-.27, 0, 1.99), (1.04, 0, 1.19), YELLOW)


@icon("er-long-mechanical-inserter", az=23, el=19)
def long_arm(p):
    picker(p, (-1.24, 0, .55), (.03, 0, 1.68), (1.83, 0, 2.21), RUBY)
    tube(p, [(-1.2, .25, .58), (-.12, .27, 2.), (1.78, .23, 2.38)], .086, CU)


@icon("er-crusher-screener", az=27, el=33)
def crusher(p):
    with Part(p, .025) as m:
        m.block((0, .03, .38), (2.07, 1.31, .69), IRON)
        m.block((0, -.61, .4), (1.56, .15, .36), INK)
        for i in range(8):
            m.block(((i-3.5)*.19, -.701, .4), (.086, .08, .42), BRIGHT)
        m.block((0, .04, 1), (2.06, 1.08, .8), TEAL)
        for s in SIDES:
            m.block((s*1.012, .05, 1.72), (.162, 1.44, .89), YELLOW, (0, s*.41, 0))
            m.block((0, .06+s*.689, 1.72), (2.2, .144, .86), SAFFRON, (-s*.35, 0, 0))
        m.block((0, .05, 1.42), (1.83, 1.11, .19), INK)
        for x, z, sz in ((-.53, 1.74, .36), (.38, 1.64, .31), (-.05, 1.87, .42)):
            m.block((x, .13, z), (.69, sz*1.5, sz*1.38), STEEL, (.29, x, .39))
    for s in SIDES:
        wheel(p, (s*.456, -.61, 1.09), .424, BRIGHT if s == -1 else CU, teeth=7, n=4)


@icon("er-precision-lathe", az=29, el=28)
def lathe(p):
    with Part(p, .032) as m:
        m.block((0, 0, .146), (2.93, 1.09, .292), TEAL)
        m.block((-1.053, 0, .862), (.741, 1.03, 1.364), SKY)
        m.rod((-1.45, 0, 1.058), (-.696, 0, 1.058), .526, SKY)
        m.rod((-.696, 0, 1.058), (-.448, 0, 1.058), .582, IRON)
        for a in angles(3):
            m.block((-.398, .33*cos(a), 1.058+.33*sin(a)), (.23, .42, .213), BRIGHT, (a, 0, 0))
        m.rod((-.52, 0, 1.058), (.61, 0, 1.058), .24, GOLD, .13)
        m.rod((1.21, 0, 1.058), (.585, 0, 1.058), .267, STEEL, .081)
        m.block((1.21, 0, .795), (.36, .66, 1.013), SKY)
        for s in SIDES:
            m.rod((-1.46, s*.467, .333), (1.46, s*.467, .333), .074, BRIGHT)
        m.block((.28, -.47, .644), (.573, .33, .63), STEEL)
        m.block((.28, -.427, .966), (.233, .543, .239), ORANGE)
    wheel(p, (.282, -.738, .616), .317, CU, n=4)


@icon("er-blower", az=-24, el=23)
def blower(p):
    with Part(p, .035) as m:
        m.rod((.25, .5, 0), (.25, -.41, 0), 1., TEAL, .937)
        m.rod((.25, -.416, 0), (.25, -.532, 0), .69, STEEL)
        m.rod((.25, -.536, 0), (.25, -.55, 0), .57, INK)
        m.block((-.52, 0, .598), (1.69, .96, .794), TEAL)
        m.block((-1.292, 0, .601), (.187, 1.084, .907), SAFFRON)
        m.block((-1.391, 0, .601), (.044, .779, .615), INK)
        for a in angles(7):
            m.block((.25+.383*cos(a), -.553, .383*sin(a)), (.387, .13, .12),
                    BRIGHT, (0, -a+.42, 0))
        axle(m, (.25, -.582, 0), .212)


@icon("er-electric-fan", az=22, el=19)
def fan(p):
    with Part(p, .029) as m:
        m.rim((0, 0, 0), 1.156, .131, .348, IRON, turn=ROTX)
        m.rim((0, -.18, 0), 1.15, .096, .113, ICE, turn=ROTX)
        m.rod((0, .651, 0), (0, -.08, 0), .468, SKY)
        axle(m, (0, -.13, 0), .294)
        for s in SIDES:
            m.beam((s*1.01, .173, .33), (-s*1.01, .173, -.33), .119, .133, STEEL)
    for a in angles(5):
        blade = mount(p, (0, 0, 0), turn=(0, -a, 0))
        with Part(blade, .032) as m:
            polygon(m, [(.155, -.121), (.586, -.153), (.922, .014), (.924, .286),
                        (.719, .479), (.422, .259), (.22, .084)], .164, SKY, front=-.141)


@icon("er-cooling-fin", az=-34, el=29)
def fins(p):
    with Part(p, .019) as m:
        m.block((0, 0, .127), (2.36, .98, .254), IRON)
        for i in range(6):
            m.block(((i-2.5)*.365, 0, 1.075), (.171, .925, 1.886), BRIGHT if i % 2 else ICE)
        for h in (.58, 1.433):
            m.rod((-1.11, -.201, h), (1.13, -.201, h), .108, CU)
    tube(p, [(-1., -.201, .58), (-1.326, -.20, .70), (-1.326, -.20, 1.291), (-.99, -.2, 1.434)], .125)


@icon("er-generator", az=27, el=28)
def dynamo(p):
    # Exposed armature winding and a pair of takeoff terminals.
    with Part(p, .021) as m:
        m.rod((-1.325, 0, 0), (1.24, 0, 0), .243, BRIGHT)
        for x in (-.806, .623):
            m.rod((x-.11, 0, 0), (x+.12, 0, 0), .789, NAVY)
            m.block((x, 0, -.744), (.415, 1.62, .235), IRON)
        for i in range(6):
            x = -.612+i*.201
            m.rod((x, 0, 0), (x+.169, 0, 0), .716, ORANGE if i % 2 else CU)
        m.block((-.114, 0, .739), (1.188, .799, .225), SKY)
        for s in SIDES:
            m.drum(.312*s-.099, 0, .842, 1.193, .166, BONE, seg=8)
            m.drum(.312*s-.099, 0, 1.182, 1.321, .139, GOLD)
        flange(m, (.731, 0, 0), (.902, 0, 0), .472, STEEL, solid=True)


@icon("er-electric-motor", az=-34, el=19, roll=-12)
def motor(p):
    with Part(p, .024) as m:
        m.rod((-1.471, 0, 0), (1.135, 0, 0), .217, BRIGHT)
        m.rod((-.727, 0, 0), (.943, 0, 0), .675, SKY)
        for a in angles(12):
            m.block((.112, .667*cos(a), .667*sin(a)), (1.255, .227, .131),
                    SKY, (a, 0, 0))
        flange(m, (-.688, 0, 0), (-.905, 0, 0), .791, NAVY, solid=True)
        m.rod((-.906, 0, 0), (-1.037, 0, 0), .35, GOLD)
        m.rod((.807, 0, 0), (1.208, 0, 0), .734, STEEL, .54)
        m.block((.061, 0, .778), (.74, .723, .247), YELLOW)
        m.block((.061, 0, -.746), (1.597, 1.39, .205), IRON)


@icon("er-electric-heater", az=27, el=32, roll=16)
def resistor(p):
    with Part(p, .038) as m:
        m.block((0, 0, 0), (2.08, .673, .54), NAVY)
        for s in SIDES:
            m.drum(.747*s, 0, .22, .52, .265, BONE)
            m.drum(.747*s, 0, -.63, -.246, .156, GOLD)
    tube(p, [(-.747, 0, .43), (-.747, 0, 1.61), (-.43, 0, 1.871), (-.145, 0, 1.62),
             (0, 0, .891), (.229, 0, 1.62), (.47, 0, 1.871), (.747, 0, 1.61),
             (.747, 0, .43)], .137, EMBER)
