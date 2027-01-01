"""Field installations, shipping, air freight and defensive machinery."""
from math import cos, pi, sin
from industry_kit import (
    icon, Part, mount, angles, axle, flange, wheel, tube, iris, gauge, ball,
    panel, polygon, vessel, SIDES, ROTX, ROTY, INK, STEEL, BRIGHT, IRON, BONE,
    NAVY, SKY, BLUE, ICE, ORANGE, CU, GOLD, SAFFRON, RUBY, GREEN, GLASS, RED,
    TEAL, JADE, STONE, YELLOW, PURPLE
)
from industry_tabs import barrel, crate
from industry_physics import prism
from industry_controls import lattice, dish


def turret(p, paint, *, base=IRON):
    with Part(p, .033) as m:
        m.drum(0, 0, .007, .338, 1.016, base, .786, seg=8)
        m.drum(0, 0, .311, .487, .741, GOLD, seg=12)
        m.drum(0, 0, .477, .82, .681, paint, .566, seg=8)
        m.bolts(0, 0, .278, .842, 8, .063)


@icon("er-mechanical-turret", az=37, el=24)
def shaft_turret(p):
    turret(p, TEAL)
    with Part(p, .036) as m:
        m.block((0, .131, .963), (1.31, 1.287, .573), TEAL)
        m.block((.369, .209, 1.337), (.382, .592, .194), GOLD)
        m.rod((-1.201, 0, .316), (1.304, 0, .316), .126, BRIGHT)
        flange(m, (1.069, 0, .316), (1.309, 0, .316), .238, CU)
    barrel(p, (0, -.498, .942), 1.614, .192, TEAL)
    wheel(p, (.722, .158, .98), .569, GOLD, teeth=9, turn=ROTY)


@icon("er-steam-turret", az=-34, el=26)
def steam_nozzle(p):
    turret(p, CU)
    with Part(p, .027) as m:
        m.rod((0, .797, .975), (0, -.406, .975), .563, RED)
        m.rod((0, -.37, .975), (0, -1.119, 1.314), .393, BRIGHT, .268)
        flange(m, (0, -1.027, 1.25), (0, -1.414, 1.407), .424, GOLD)
        m.drum(0, .264, 1.413, 1.936, .103, STEEL)
    gauge(p, (0, .096, 1.79), .453)
    tube(p, [(-.254, -.246, .97), (-.823, -.01, .872),
             (-.787, .173, .452), (-.479, .282, .316)], .113, CU)


@icon("er-prism-tower", az=24, el=19)
def light_tower(p):
    turret(p, PURPLE)
    with Part(p, .028) as m:
        m.drum(0, 0, .746, 1.532, .533, NAVY, .335, seg=6)
        m.drum(0, 0, 1.498, 1.664, .687, PURPLE, seg=8)
        for a in angles(4, .71):
            m.beam((.609*cos(a), .609*sin(a), .718),
                   (.393*cos(a), .393*sin(a), 1.52), .096, .114, BLUE)
    prism(p, (0, 0, 2.241), .872)


@icon("er-cryo-turret", az=33, el=26)
def cryo_nozzle(p):
    turret(p, SKY)
    for s in SIDES:
        vessel(p, (.536*s, .338, .438), .31, 1.095, ICE, rims=STEEL)
    with Part(p, .025) as m:
        m.rod((0, .159, .976), (0, -1.426, 1.496), .547, SKY, .302)
        for i in range(4):
            y = -.456-i*.286
            z = 1.023-.321*y
            m.rod((0, y, z), (0, y-.127, z+.044), .521-i*.037, BRIGHT if i%2 else NAVY)
    iris(p, (0, -1.415, 1.498), .399, ICE, turn=(1.269, 0, 0))


@icon("er-fire-control-center", az=-29, el=26)
def director(p):
    with Part(p, .034) as m:
        m.drum(0, 0, .031, .469, 1.019, IRON, .831, seg=8)
        m.drum(0, 0, .446, .76, .744, RED)
        m.drum(0, 0, .708, 1.166, .291, STEEL)
        m.block((0, .009, 1.427), (1.729, .816, .676), RUBY)
        m.block((0, .009, 1.793), (2.036, .96, .174), INK)
        for x in (-.557, .557):
            m.drum(x, .148, 1.875, 2.053, .115, GOLD)
        m.drum(-.693, .227, 1.857, 2.468, .059, STEEL)
        m.drum(-.693, .227, 2.403, 2.591, .113, RUBY)
    for s in SIDES:
        iris(p, (s*.424, -.499, 1.427), .391, STEEL, inner=SKY)


@icon("er-heavy-artillery", az=-52, el=23)
def howitzer(p):
    turret(p, RED)
    with Part(p, .041) as m:
        m.block((0, .066, 1.024), (1.36, 1.403, 1.007), RED, (-.249, 0, 0))
        m.block((0, .841, .79), (1.12, .363, .685), IRON, (-.27, 0, 0))
        m.rod((-.807, 0, 1.049), (.806, 0, 1.049), .318, GOLD, seg=8)
        for s in SIDES:
            m.rod((s*.272, -.179, .761), (s*.27, -1.716, 1.626), .118, BRIGHT)
    barrel(mount(p, (0, 0, 1.257), turn=(-.292, 0, 0)), (0, 0, 0), 3.004, .265, RED)


@icon("er-rock-embankment", az=26, el=31)
def ridge(p):
    with Part(p, .037) as m:
        for x, y, z, r, c in ((-.73, .18, .128, .679, STONE), (.591, .43, .043, .913, STEEL),
                              (0, .047, .535, .676, STONE), (.681, -.528, -.09, .561, IRON),
                              (-.598, -.712, -.241, .449, BRIGHT)):
            b = mount(p, (x, y, z), turn=(y*.673, x*.415, x))
            with Part(b, .047) as stone:
                stone.drum(0, 0, -.528, .435, r*1.083, c, r*.751, seg=6)
                stone.drum(0, 0, .432, .859, r*.751, c, r*.233, seg=6)
        m.block((0, -1.103, -.139), (2.453, .158, .288), GOLD)
        for i in range(5):
            m.block(((i-2)*.506, -1.195, -.139), (.224, .045, .276), IRON, (0, -.414, 0))
        for s in SIDES:
            m.block((s*1.165, -1.099, -.094), (.126, .212, .776), IRON)


def pontoon(p, xyz, paint):
    x, y, z = xyz
    with Part(p, .027) as m:
        m.drum(x, y, z, z+.269, .444, paint, .361, seg=12)
        m.drum(x, y, z+.241, z+.792, .203, BRIGHT, .143)
        m.drum(x, y, z+.489, z+.631, .216, paint)
        m.drum(x, y, z+.728, z+.891, .272, IRON)
        m.drum(x, y, z+.882, z+1.16, .184, paint)
        m.drum(x, y, z+1.13, z+1.247, .212, STEEL)


@icon("er-shipping-lane", az=-24, el=32)
def waterway(p):
    pontoon(p, (-.777, .116, .141), RUBY)
    pontoon(p, (.771, .116, .141), GREEN)
    for s in SIDES:
        for i in range(2):
            x = (.513+i*.31)*s
            tube(p, [(x, -1.388, .003), (x-.093*s, -.79, .081),
                     (x+.121*s, .131, .079), (x+.397*s, 1.28, .036)],
                 .111 if i == 0 else .067, SKY if i == 0 else ICE)
    with Part(p, .024) as m:
        for i in range(4):
            m.block((0, i*.648-.917, .113), (.157, .345, .098), BLUE)


@icon("er-port", az=-29, el=27)
def port(p):
    lattice(p, (.571, .186, .34), 1.996)
    with Part(p, .033) as m:
        m.block((.284, 0, .131), (2.269, 1.439, .323), NAVY)
        m.block((.284, 0, .356), (2.269, 1.439, .128), STEEL)
        m.block((.56, .051, 1.867), (.703, .802, .57), YELLOW)
        m.block((.562, -.382, 1.908), (.547, .121, .289), GLASS)
        m.beam((1.306, .13, 2.156), (-1.047, .131, 2.841), .243, .299, SAFFRON)
        m.rod((-1.011, .131, 2.817), (-1.011, .131, 1.471), .051, IRON)
        m.block((1.123, .126, 2.085), (.658, .596, .592), RED)
        m.block((.444, -.735, .211), (1.761, .166, .152), ICE)
    crate(p, (-1.011, .131, .781), .765, SKY)


def hull(p, paint, length=3.416):
    side = length*.5
    with Part(p, .038) as m:
        polygon(m, [(-side, .51), (-side+.448, .046), (side-.357, .046),
                    (side, .514)], 1.237, paint, front=-.631)
        m.block((0, 0, .527), (length, 1.246, .159), IRON)
        m.block((0, 0, .622), (length-.167, 1.127, .101), STEEL)
        for s in SIDES:
            m.block((0, s*.631, .39), (length-.262, .06, .083), BONE)


@icon("er-cargo-ship", az=28, el=21)
def ship(p):
    hull(p, RUBY, 3.694)
    with Part(p, .027) as m:
        m.block((-1.069, 0, 1.034), (1.01, .973, .764), BONE)
        m.block((-1.019, 0, 1.504), (1.17, 1.059, .228), GLASS)
        m.block((-1.019, 0, 1.668), (1.253, 1.106, .129), BONE)
        m.drum(-1.232, 0, 1.689, 2.213, .232, RUBY)
        m.drum(-1.232, 0, 2.051, 2.261, .243, IRON)
        m.drum(1.401, 0, .627, 1.281, .166, IRON)
        m.drum(1.401, 0, 1.238, 1.357, .197, BRIGHT)
    crate(p, (-.054, 0, .682), .786, SKY)
    crate(p, (.802, 0, .682), .761, SAFFRON)


@icon("er-cargo-barge", az=-31, el=36)
def barge(p):
    hull(p, SKY)
    for i, tint in enumerate((ORANGE, TEAL, GREEN)):
        crate(p, ((i-1)*1.026, 0, .691), .922, tint)


@icon("er-tanker-barge", az=26, el=28)
def tanker(p):
    hull(p, NAVY)
    with Part(p, .026) as m:
        m.rod((-1.388, 0, 1.014), (1.397, 0, 1.014), .476, BONE)
        for x in (-1.189, -.577, .577, 1.189):
            m.rod((x-.084, 0, 1.014), (x+.084, 0, 1.014), .506, RUBY)
        m.drum(0, 0, 1.438, 1.703, .316, IRON)
        m.drum(0, 0, 1.665, 1.79, .379, GOLD)


@icon("er-airport", az=-23, el=29)
def airport(p):
    with Part(p, .024) as m:
        m.block((-.414, 0, .116), (1.466, 3.178, .231), IRON)
        for i in range(5):
            m.block((-.414, (i-2)*.564, .251), (.158, .331, .061), BONE)
        for s in SIDES:
            m.block((-.414+.619*s, 0, .257), (.071, 3.163, .055), YELLOW)
        m.drum(.732, .152, .035, 1.636, .376, BONE, .313, seg=8)
        m.drum(.732, .152, 1.318, 1.546, .491, RED, .609, seg=8)
        m.drum(.732, .152, 1.54, 1.923, .609, SKY, .741, seg=8)
        m.drum(.732, .152, 1.91, 2.054, .771, IRON, seg=8)
        m.drum(.732, .152, 2.043, 2.589, .062, BRIGHT)
        m.drum(.732, .152, 2.411, 2.673, .123, RUBY)


@icon("er-cargo-aircraft", az=36, el=48)
def aircraft(p):
    with Part(p, .036) as m:
        m.rod((0, -.99, 0), (0, 1.831, .078), .436, BONE, .181)
        ball(m, (0, -.996, 0), .44, BONE, (1, 1.45, 1))
        ball(m, (0, -1.219, .23), .297, GLASS, (1, .746, .576))
        m.block((0, 1.417, .317), (.177, .733, .771), RUBY, (.349, 0, 0))
        m.block((0, 1.526, .111), (1.506, .466, .122), BONE)
        for s in SIDES:
            m.block((s*.929, -.068, .087), (1.865, .653, .144), SKY, (0, 0, .212*s))
            m.block((s*1.799, .131, .131), (.192, .618, .166), RUBY, (0, 0, .212*s))
            m.rod((s*.863, .177, -.049), (s*.863, -.744, -.049), .203, IRON)
            flange(m, (s*.863, -.635, -.049), (s*.863, -.756, -.049), .224, GOLD)
