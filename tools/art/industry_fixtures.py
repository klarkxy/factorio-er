"""Retained pipes, power and trackside facilities."""
from math import cos, sin, pi
from industry_kit import (
    icon, Part, mount, angles, axle, flange, iris, ball, tube, wheel, gauge,
    SIDES, ROTX, ROTY, IRON, INK, STEEL, BRIGHT, NAVY, GOLD, BONE, CU, OAK,
    TEAL, JADE, SKY, ICE, GREEN, YELLOW, RUBY, PURPLE, LIME, ORANGE, SAFFRON,
    GLASS, BLUE, HOT, RED
)
from industry_controls import lattice
from industry_tabs import barrel, crate
from industry_field import turret
from industry_plant import flame


@icon("pipe", az=-44, el=34, roll=-14)
def pipe(p):
    with Part(p, .026) as m:
        m.rod((-1.126, 0, 0), (1.141, 0, 0), .46, STEEL)
        for s in SIDES:
            m.rod((.953*s, 0, 0), (1.265*s, 0, 0), .557, IRON)
            m.rim((s*1.244, 0, 0), .569, .122, .136, BRIGHT, turn=ROTY)
            m.rod((s*1.263, 0, 0), (s*1.276, 0, 0), .422, INK)


@icon("pipe-to-ground", az=-29, el=29)
def underground_pipe(p):
    with Part(p, .027) as m:
        m.block((0, .083, .137), (1.713, 1.366, .274), IRON)
        m.drum(0, .083, .213, .417, .648, BRIGHT, seg=8)
        for s in SIDES:
            m.drum(s*.672, -.39, .22, .352, .094, GOLD, seg=6)
        m.drum(0, .078, .373, 1.107, .418, STEEL)
        m.rod((0, .081, 1.098), (0, -.703, 1.098), .418, STEEL)
        ball(m, (0, .081, 1.098), .412, STEEL)
        flange(m, (0, -.554, 1.098), (0, -.799, 1.098), .548, IRON)
        m.rim((0, -.813, 1.098), .548, .097, .098, BRIGHT, turn=ROTX)


@icon("offshore-pump", az=-27, el=29)
def water_pump(p):
    with Part(p, .028) as m:
        m.drum(-.312, .154, .043, .814, .582, NAVY)
        m.drum(-.312, .154, .771, .966, .627, SKY)
        m.drum(-.312, .154, .948, 1.143, .382, GOLD)
        for i in range(6):
            x = -.296+(i-2.5)*.198
            m.rod((x, -.18, .423), (x, -1.183, .194), .076, BRIGHT)
        m.block((-.296, -1.173, .18), (1.308, .181, .159), ICE)
        flange(m, (-.583, .154, .492), (-1.216, .154, .492), .376, STEEL)
    tube(p, [(-.318, .147, 1.052), (-.294, .167, 1.726), (.671, .151, 1.718),
             (.856, .154, .304)], .21, SKY)
    for i in range(2):
        tube(p, [(.424, -.824+i*.412, .101), (.753, -.743+i*.412, .211),
                 (1.226, -.729+i*.412, .089)], .082, ICE)


@icon("pump", az=26, el=28)
def pump(p):
    with Part(p, .031) as m:
        m.block((0, 0, .126), (2.269, .923, .251), IRON)
        m.rod((-1.37, 0, .619), (1.37, 0, .619), .366, STEEL)
        for s in SIDES:
            flange(m, (s*1.077, 0, .62), (s*1.349, 0, .62), .472, IRON)
        m.rod((-.573, 0, .621), (.43, 0, .621), .556, JADE)
        m.drum(-.094, 0, .796, 1.313, .286, GOLD)
        m.drum(-.094, 0, 1.302, 1.941, .458, TEAL)
        for i in range(3):
            m.drum(-.094, 0, 1.408+i*.241, 1.499+i*.241, .499, BRIGHT)
    tube(p, [(-.161, -.479, .71), (.135, -.774, .604),
             (.682, -.468, .712), (.659, -.137, .923)], .089, CU)


@icon("pumpjack", az=-23, el=24)
def oil_well(p):
    with Part(p, .031) as m:
        m.block((0, 0, .132), (2.937, .946, .246), IRON)
        for s in SIDES:
            m.beam((s*.638, 0, .134), (0, 0, 1.753), .281, .356, TEAL)
        m.beam((-1.281, 0, 1.365), (1.277, 0, 2.222), .297, .443, SAFFRON)
        m.block((1.241, 0, 2.054), (.433, .621, .82), STEEL, (0, -.282, 0))
        m.drum(1.248, 0, .227, 1.974, .085, BRIGHT)
        m.drum(1.248, 0, .016, .554, .197, CU)
        axle(m, (0, -.217, 1.766), .244)
        m.rod((-1.209, -.134, 1.283), (-.931, -.126, .511), .086, BRIGHT)
    wheel(p, (-.841, -.264, .591), .519, CU, n=5)


def insulator(m, x, z, n=2):
    m.drum(x, 0, z, z+.347, .069, IRON)
    for i in range(n):
        m.drum(x, 0, z+.078+i*.122, z+.168+i*.122, .143, BONE)
    m.drum(x, 0, z+.137*n+.067, z+.137*n+.175, .083, CU)


@icon("small-electric-pole", az=-21, el=18, roll=16)
def pole(p):
    with Part(p, .022) as m:
        m.drum(0, 0, .042, 2.32, .175, OAK, .131, seg=8)
        m.block((0, 0, 1.942), (1.921, .266, .233), OAK)
        m.block((0, 0, 1.942), (.449, .318, .396), STEEL)
        for s in SIDES:
            insulator(m, .764*s, 2.037)
            m.beam((0, .022, 1.363), (.58*s, 0, 1.939), .093, .167, IRON)
    tube(p, [(-.797, -.055, 2.304), (-.793, -.235, 1.32),
             (.096, -.129, .706), (.136, .1, .477)], .067, CU)


@icon("medium-electric-pole", az=22, el=18)
def medium(p):
    lattice(p, (0, 0, 0), 2.442, w=.438, paint=STEEL)
    with Part(p, .032) as m:
        m.block((0, 0, 2.473), (2.188, .382, .184), TEAL)
        for x in (-.859, -.323, .323, .859):
            insulator(m, x, 2.518)
        for s in SIDES:
            m.beam((.206*s, 0, 1.697), (.971*s, 0, 2.484), .123, .189, IRON)
        m.block((0, -.217, .901), (.571, .223, .564), YELLOW)


@icon("big-electric-pole", az=23, el=16)
def high_voltage(p):
    with Part(p, .024) as m:
        for s in SIDES:
            m.beam((s*.809, 0, .048), (s*.187, 0, 3.178), .216, .304, STEEL)
            m.block((s*.801, 0, .131), (.527, .784, .256), IRON)
            for z, r in ((2.039, 1.37), (3.068, .951)):
                m.block((0, 0, z), (2*r+.289, .294, .196), RUBY)
                insulator(m, r*s, z+.09, 3)
                m.beam((s*.346, 0, z-.713), (s*r, 0, z), .117, .194, IRON)
            for i in range(3):
                m.beam((s*(.705-i*.158), 0, .223+i*.814),
                       (-s*(.548-i*.158), 0, 1.058+i*.814), .108, .122, STEEL)


@icon("rail", az=-32, el=38)
def rail(p):
    with Part(p, .026) as m:
        for i in range(4):
            m.block((0, (i-1.5)*.679, .11), (2.018, .374, .219), OAK)
        for s in SIDES:
            m.block((s*.61, 0, .264), (.326, 2.786, .117), IRON)
            m.block((s*.61, 0, .391), (.143, 2.798, .223), STEEL)
            m.block((s*.61, 0, .534), (.272, 2.819, .131), BRIGHT)
            for i in range(4):
                m.drum(s*.838, (i-1.5)*.679, .217, .293, .079, GOLD, seg=6)


def stop_lamp(p, chained=False):
    with Part(p, .027) as m:
        m.block((0, 0, .163), (1.21, .79, .325), IRON)
        m.drum(0, 0, .312, 1.957, .14, BRIGHT)
        m.block((0, .01, 1.709), (.996, .533, 1.964), SKY if chained else INK)
        m.block((0, .011, 2.643), (1.192, .738, .173), IRON)
        for i in range(2):
            m.block((0, -.292, 1.619+i*.779), (.934, .951, .121), STEEL)
    iris(p, (0, -.311, 1.295), .377, STEEL, inner=BLUE if chained else GREEN)
    iris(p, (0, -.311, 2.067), .377, STEEL, inner=RUBY)
    if chained:
        with Part(p, .025) as m:
            for i in range(2):
                m.rim((.638+i*.289, -.131, 1.126+i*.317), .338, .147, .211, GOLD, turn=ROTX)


@icon("rail-signal", az=27, el=24)
def signal(p):
    stop_lamp(p)


@icon("rail-chain-signal", az=-26, el=19)
def chain(p):
    stop_lamp(p, True)


@icon("train-stop", az=23, el=25)
def station(p):
    lattice(p, (-.642, .065, 0), 2.362, w=.479, paint=RED)
    with Part(p, .031) as m:
        m.block((.147, 0, 2.318), (2.707, .713, .384), RUBY)
        m.block((-.654, -.149, .792), (.863, .624, .699), STEEL)
        m.rod((.752, 0, 1.744), (.752, 0, 2.444), .143, INK)
        m.block((.783, 0, 1.579), (1.207, .49, .78), IRON)
        for i, c in enumerate((RUBY, GREEN)):
            x = .49+.592*i
            m.rod((x, -.225, 1.589), (x, -.379, 1.589), .218, c)


@icon("small-lamp", az=26, el=24)
def lamp(p):
    with Part(p, .033) as m:
        m.drum(0, 0, 0, .312, .884, IRON, .726, seg=8)
        m.drum(0, 0, .289, .471, .664, GOLD)
        ball(m, (0, 0, .916), .704, HOT, (1, 1, 1.164))
        for a in angles(5):
            m.rod((.622*cos(a), .622*sin(a), .391), (.534*cos(a), .534*sin(a), 1.592),
                  .046, STEEL)
        m.drum(0, 0, 1.526, 1.768, .689, TEAL, .412)
        m.drum(0, 0, 1.759, 1.866, .169, STEEL)


def relay(p, paint, width, pins):
    with Part(p, .031) as m:
        m.block((0, 0, .208), (width+.22, 1.421, .401), IRON)
        m.block((0, 0, .912), (width, 1.049, 1.213), paint)
        m.block((0, -.527, .896), (width-.276, .138, .956), GLASS)
        for i in range(pins):
            x = (i-(pins-1)/2)*.425
            m.drum(x, .074, 1.439, 1.749, .152, GOLD if i % 2 == 0 else BRIGHT)
        for s in SIDES:
            m.drum(s*(width-.281)*.5, -.618, .379, .567, .117, RUBY if s > 0 else GREEN)


@icon("arithmetic-combinator", az=-26, el=27)
def arithmetic(p):
    relay(p, SKY, 1.974, 4)
    with Part(p, .019) as m:
        for a in (0, pi/2):
            m.block((-.367, -.639, .943), (.572, .127, .153), BONE, (0, a, 0))
        m.block((.379, -.639, .94), (.522, .135, .166), BLUE)
        m.rod((-.734, -.049, .883), (-1.215, -.049, .883), .276, IRON)


@icon("decider-combinator", az=23, el=23)
def decider(p):
    relay(p, ORANGE, 1.757, 3)
    with Part(p, .017) as m:
        for s in SIDES:
            m.beam((-.307, -.653, .932+s*.323), (.367, -.653, .932), .168, .141, YELLOW)
        m.block((.861, 0, 1.009), (.279, .792, .556), STEEL)


@icon("constant-combinator", az=-22, el=29)
def constant(p):
    relay(p, RUBY, 1.56, 2)
    with Part(p, .021) as m:
        for s in SIDES:
            m.block((0, -.664, .972+.158*s), (.865, .114, .159), BONE)
        m.block((0, .18, 1.74), (.891, .265, .209), GOLD)


@icon("selector-combinator", az=23, el=31)
def mux(p):
    relay(p, JADE, 2.248, 5)
    with Part(p, .022) as m:
        for i, c in enumerate((RUBY, YELLOW, GREEN)):
            m.rod((-.701, -.574, .627+.314*i), (-.701, -.729, .627+.314*i), .131, c)
        m.beam((.481, -.671, .932), (-.415, -.671, 1.252), .103, .122, BRIGHT)
        axle(m, (.523, -.677, .931), .247)


@icon("power-switch", az=28, el=28)
def breaker(p):
    with Part(p, .036) as m:
        m.block((0, 0, .17), (2.328, 1.492, .347), TEAL)
        for s in SIDES:
            m.block((.803*s, 0, .574), (.418, .969, .536), CU)
            for t in SIDES:
                m.block((.803*s, .396*t, .964), (.268, .176, .608), GOLD)
            m.rod((-.804, .293*s, .973), (.616, .293*s, 2.018), .112, BRIGHT)
        m.rod((.608, -.687, 2.033), (.608, .697, 2.033), .191, RUBY)
        axle(m, (-.797, -.417, .972), .193, IRON)


@icon("programmable-speaker", az=-36, el=22)
def speaker(p):
    with Part(p, .028) as m:
        m.block((0, .227, .214), (1.227, .988, .419), IRON)
        m.drum(0, .229, .36, 1.398, .173, STEEL)
        m.rod((0, 1.264, 1.322), (0, .157, 1.322), .397, TEAL)
        m.rod((0, .157, 1.322), (0, -1.119, 1.561), .327, GOLD, 1.05)
        m.rod((0, -1.067, 1.547), (0, -1.167, 1.566), 1.075, IRON)
        m.rod((0, -1.163, 1.566), (0, -1.206, 1.573), .891, INK)
        m.rod((0, -1.21, 1.573), (0, -1.392, 1.61), .336, STEEL, .19)


@icon("display-panel", az=22, el=24)
def display(p):
    with Part(p, .031) as m:
        m.block((0, 0, .873), (2.371, .48, 1.529), IRON)
        m.block((0, -.264, .873), (2.168, .133, 1.318), GLASS)
        m.block((0, 0, .121), (1.883, .899, .244), STEEL)
        for i, h in enumerate((.424, .633, .526, .968, .821)):
            m.block((.353*(i-2), -.363, .338+h/2), (.235, .092, h), GREEN if i < 3 else BLUE)


@icon("stone-wall", az=28, el=27)
def wall(p):
    with Part(p, .045) as m:
        m.block((0, 0, .124), (2.416, .949, .248), IRON)
        for j in range(3):
            for i in range(3):
                x = (i-1)*.745+.099*(j%2)
                m.block((x, 0, .447+j*.441), (.704, .821, .413),
                        STEEL if (i+j) % 2 == 1 else BRIGHT)
        for s in SIDES:
            m.block((s*.946, 0, 1.768), (.512, .997, .271), BONE)


@icon("gate", az=23, el=27)
def gate(p):
    with Part(p, .034) as m:
        for s in SIDES:
            x = s*1.027
            m.block((x, 0, .986), (.523, .822, 1.869), STEEL)
            m.block((x, 0, 1.891), (.568, .852, .196), IRON)
            m.drum(x, 0, 1.965, 2.193, .178, RUBY)
            m.block((x, -.427, 1.047), (.278, .089, .776), INK)
        for i in range(3):
            m.block((0, 0, .162+i*.257), (1.657, .482, .229), STEEL)
        m.block((0, 0, .949), (1.777, .524, .318), YELLOW)
        for x in (-.623, -.22, .22, .623):
            m.block((x, -.281, .945), (.189, .063, .318), INK, (0, .476, 0))


@icon("gun-turret", az=-34, el=25)
def gun(p):
    turret(p, IRON)
    with Part(p, .029) as m:
        m.block((0, .134, 1.012), (1.298, 1.235, .664), STEEL)
        m.block((0, .301, 1.341), (.964, .781, .247), RUBY)
        m.block((-.713, .211, 1.041), (.342, .799, .682), IRON)
    for s in SIDES:
        barrel(p, (.281*s, -.421, 1.051), 1.372, .173, RED)


@icon("laser-turret", az=29, el=22)
def laser(p):
    turret(p, RUBY)
    with Part(p, .025) as m:
        m.drum(0, .133, .683, 1.517, .331, STEEL)
        m.rod((0, .832, 1.341), (0, -.726, 1.341), .566, IRON)
        for s in SIDES:
            m.rod((s*.524, .53, 1.286), (s*.524, -.555, 1.286), .202, RUBY)
    iris(p, (0, -.767, 1.341), .622, RUBY, inner=HOT)


@icon("flamethrower-turret", az=39, el=21)
def flamer(p):
    turret(p, ORANGE)
    with Part(p, .025) as m:
        m.rod((0, .634, 1.228), (0, -1.779, 1.311), .193, IRON)
        m.rod((0, -.889, 1.274), (0, -1.345, 1.301), .238, GOLD)
        m.block((0, 0, 1.056), (.832, .713, .573), SAFFRON)
        for s in SIDES:
            m.drum(s*.524, .233, .546, 1.462, .249, RED)
    tube(p, [(.671, 0, .332), (.714, -.735, .706), (.154, -1.461, 1.205)], .098, CU)
    flame(p, (0, -1.791, 1.324), .637)


@icon("land-mine", az=-23, el=39)
def mine(p):
    with Part(p, .027) as m:
        m.drum(0, 0, .03, .469, 1.141, IRON, .918, seg=8)
        m.drum(0, 0, .431, .669, .811, STEEL)
        m.drum(0, 0, .632, .757, .592, RED)
        m.drum(0, 0, .75, .832, .257, YELLOW, seg=6)
        for a in angles(8):
            m.drum(.901*cos(a), .901*sin(a), .336, .573, .133, GOLD, seg=6)


@icon("cargo-landing-pad", az=27, el=37)
def landing_pad(p):
    with Part(p, .034) as m:
        m.block((0, 0, .269), (2.762, 2.727, .542), IRON)
        m.drum(0, 0, .531, .617, 1.236, STEEL, seg=8)
        m.rim((0, 0, .632), 1.208, .181, .144, YELLOW, segments=8)
        for x in SIDES:
            for y in SIDES:
                m.drum(x*1.095, y*1.095, .504, .901, .159, BONE)
                m.drum(x*1.095, y*1.095, .876, 1.046, .173, SKY)
    crate(p, (0, 0, .739), 1.183, ORANGE)


@icon("recycler", az=28, el=29)
def salvage(p):
    with Part(p, .029) as m:
        m.block((0, 0, .461), (1.982, 1.299, .898), TEAL)
        m.block((0, -.649, .409), (1.517, .218, .364), INK)
        for s in SIDES:
            m.block((s*.924, .03, 1.292), (.181, 1.359, 1.246), GREEN, (0, s*.316, 0))
            m.rod((s*.466, .648, .988), (s*.466, -.79, .988), .366, STEEL)
            axle(m, (s*.466, -.812, .988), .267)
            m.block((s*.221, -.037, 1.608), (.239, .991, .683), BRIGHT, (.153, .626*s, .108))
        m.block((0, .697, 1.285), (1.926, .14, .773), IRON)
