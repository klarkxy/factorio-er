"""Readouts, hardwired controls and ground launch instruments."""
from math import sin, cos, pi
from industry_kit import (
    icon, Part, mount, angles, axle, flange, gauge, panel, tube, ball, vessel,
    SIDES, ROTX, BRIGHT, STEEL, INK, IRON, CU, GOLD, TEAL, JADE, BONE,
    SAFFRON, GREEN, RUBY, SKY, ICE, NAVY, BLUE, GLASS, ORANGE, YELLOW
)
from industry_tabs import rocket


def contact(m, x, y, z, paint):
    m.drum(x, y, z, z+.333, .177, INK)
    m.drum(x, y, z+.09, z+.39, .19, paint)
    m.drum(x, y, z+.384, z+.457, .104, BRIGHT, seg=6)


@icon("er-sensor-bridge", az=-29, el=28)
def reader(p):
    with Part(p, .024) as m:
        m.rod((-1.285, 0, .318), (1.285, 0, .318), .304, BRIGHT)
        for s in SIDES:
            flange(m, (s*.929, 0, .318), (s*1.217, 0, .318), .508, CU)
            m.block((s*.551, 0, .353), (.212, .669, .799), IRON)
            contact(m, s*.337, 0, 1.704, GREEN if s == 1 else RUBY)
        m.drum(0, 0, .471, .925, .241, GOLD)
        m.block((0, 0, 1.30), (1.253, .746, .842), JADE)
        m.block((0, -.382, 1.314), (.967, .126, .527), GLASS)
        for i in range(3):
            m.block(((i-1)*.269, -.476, 1.306), (.139, .079, .113+.121*i), BLUE)
    tube(p, [(-.54, -.223, .559), (-.865, -.315, .833),
             (-.882, 0, 1.294), (-.554, 0, 1.338)], .088, CU)


@icon("er-analog-gauge", az=19, el=23)
def meter(p):
    gauge(p, (0, 0, 1.357), 1.109, turn=(1.273, 0, 0))
    with Part(p, .026) as m:
        m.drum(0, .073, 0, .467, .193, CU)
        m.drum(0, .073, .073, .284, .325, STEEL, seg=6)
        m.drum(0, .073, -.092, .065, .239, GOLD)


@icon("er-signal-filter", az=26, el=27)
def filter_gate(p):
    # A physical filter stack: three incoming channels, one retained contact.
    with Part(p, .027) as m:
        m.drum(0, 0, -.164, .516, .281, GOLD)
        m.drum(0, 0, .378, 1.314, .291, JADE, .998, seg=8)
        m.drum(0, 0, 1.309, 1.541, 1.087, IRON, seg=8)
        m.drum(0, 0, 1.535, 1.601, .904, BRIGHT, seg=8)
        for i, color in enumerate((RUBY, YELLOW, GREEN)):
            contact(m, (i-1)*.56, 0, 1.583, color)
        m.drum(0, 0, -.286, .104, .189, GREEN)
        for z, r in ((.615, .497), (.918, .736)):
            m.drum(0, 0, z, z+.107, r+.071, STEEL, seg=8)


@icon("er-signal-delay", az=-26, el=19)
def delay(p):
    with Part(p, .023) as m:
        for s in SIDES:
            z = 1.096*s
            m.drum(0, 0, z-.132, z+.124, .93, TEAL, seg=8)
            m.drum(0, 0, z-.082, z+.081, .968, GOLD, seg=8)
            m.drum(0, 0, .13*s, .966*s, .126, ICE, .686)
            m.drum(0, 0, .161*s, .858*s, .098, SAFFRON, .515)
            m.drum(s*.798, .027, -1.234, 1.234, .101, BRIGHT)
            m.drum(s*.798, .027, 1.214, 1.331, .141, IRON, seg=6)
        m.drum(0, 0, -.161, .161, .122, GOLD)
        m.drum(0, 0, -.949, -.634, .693, SAFFRON, .51)


@icon("er-signal-timer", az=-23, el=19, roll=-19)
def timer(p):
    with Part(p, .029) as m:
        m.rod((0, .476, 0), (0, -.13, 0), 1.026, SKY)
        m.rod((0, -.131, 0), (0, -.189, 0), .929, GLASS)
        m.rim((0, -.162, 0), 1.048, .166, .185, BRIGHT, turn=ROTX)
        for a in angles(12):
            m.block((.737*cos(a), -.243, .737*sin(a)), (.134, .061, .057), BONE, (0, -a, 0))
        for a, length, color in ((1.566, .645, BLUE), (3.732, .507, YELLOW)):
            m.beam((0, -.285, 0), (length*cos(a), -.285, length*sin(a)), .112, .104, color)
        m.rod((0, -.254, 0), (0, -.348, 0), .137, GOLD)
        m.drum(0, .108, .973, 1.396, .136, STEEL)
        m.drum(0, .108, 1.219, 1.526, .273, RUBY, seg=10)
        m.rod((.638, .089, .638), (.914, .089, .914), .166, GOLD)


@icon("er-pulse-counter", az=17, el=24)
def counter(p):
    # Split-flap drums rather than a second round dial.
    panel(p, (0, 0, .787), (2.84, 1.157, 1.479), NAVY)
    with Part(p, .017) as m:
        for i in (-1, 0, 1):
            x = .751*i
            m.rod((x-.322, -.349, .821), (x+.322, -.349, .821), .543,
                  BONE if i != 1 else RUBY, seg=10)
            if i == 0:
                m.block((x, -.902, .821), (.123, .083, .66), INK)
            else:
                for s in SIDES:
                    m.block((x+.154*s, -.909, .821), (.094, .057, .586), INK)
                    m.block((x, -.852, .821+.287*s), (.382, .081, .089), INK)
                if i == 1:
                    m.block((x, -.931, .82), (.342, .051, .072), INK)
        for s in SIDES:
            contact(m, s*.944, 0, 1.494, GREEN if s > 0 else RUBY)


@icon("er-memory-latch", az=21, el=27)
def latch(p):
    # A dual-coil latching relay with an arched retaining bail.
    with Part(p, .034) as m:
        m.block((0, 0, .204), (2.086, 1.106, .397), IRON)
        for s in SIDES:
            x = s*.508
            m.drum(x, 0, .343, 1.222, .383, GREEN if s == 1 else RUBY)
            for z in (.399, 1.213):
                m.drum(x, 0, z-.104, z+.101, .445, STEEL)
            m.drum(x, 0, 1.309, 1.684, .157, GOLD)
        m.block((0, -.428, .819), (.546, .317, .934), NAVY)
        axle(m, (0, -.625, .792), .257)
    tube(p, [(-.503, 0, 1.495), (-.503, 0, 2.022), (0, 0, 2.298),
             (.509, 0, 2.022), (.509, 0, 1.495)], .179, BRIGHT)


@icon("er-hysteresis-switch", az=-24, el=25)
def thermostat(p):
    with Part(p, .027) as m:
        m.block((0, .16, 1.181), (1.264, .591, 2.269), BONE)
        m.drum(.212, -.193, .438, 2.306, .136, IRON)
        m.drum(.212, -.214, .439, 1.549, .139, RUBY)
        ball(m, (.211, -.245, .431), .295, RUBY)
        for i in range(8):
            m.block((-.302, -.173, .498+i*.205), (.358 if i % 2 else .229, .093, .059), INK)
        for i, paint in enumerate((SKY, ORANGE)):
            z = .738+i*1.025
            m.block((.607, -.225, z), (.866, .304, .228), paint)
            m.block((.933, -.002, z), (.372, .688, .463), IRON)
            axle(m, (.974, -.356, z), .211, paint)
        m.block((0, 0, .112), (1.673, 1.086, .236), STEEL)


@icon("er-signal-selector", az=23, el=34)
def selector(p):
    with Part(p, .035) as m:
        m.block((0, 0, .21), (1.928, 1.838, .401), TEAL)
        for s in SIDES:
            x = s*.599
            m.block((x, .417, .779), (.446, .442, .842), IRON)
            m.block((x, .417, 1.203), (.479, .508, .352), RUBY if s < 0 else GREEN)
        m.beam((0, -.661, .424), (.516, .303, 1.191), .231, .249, GOLD)
        m.drum(0, -.641, .394, .714, .246, IRON)
        m.drum(0, -.641, .684, .76, .181, BRIGHT, seg=6)
        m.beam((.45, .138, 1.037), (.274, -.377, 1.729), .163, .164, BRIGHT)
        ball(m, (.268, -.41, 1.841), .338, YELLOW)


@icon("er-step-sequencer", az=31, el=32)
def sequencer(p):
    with Part(p, .026) as m:
        m.block((0, .01, .155), (2.713, 1.352, .294), NAVY)
        m.rod((-1.489, 0, .989), (1.563, 0, .989), .192, BRIGHT)
        for s in SIDES:
            m.block((s*1.216, 0, .706), (.225, 1.028, 1.117), IRON)
        for i in range(5):
            x, a = (i-2)*.436, .981*i
            m.rod((x-.146, .193*cos(a), .989+.193*sin(a)),
                  (x+.146, .193*cos(a), .989+.193*sin(a)), .581, GOLD if i % 2 else CU)
            m.block((x, -.588, .349), (.291, .315, .235), GREEN if i < 3 else INK)
        flange(m, (1.203, 0, .983), (1.414, 0, .983), .444, JADE, solid=True)


def lattice(parent, at, height, *, w=.684, paint=SAFFRON):
    x, y, z = at
    with Part(parent, .019) as m:
        for s in SIDES:
            m.block((x+s*w*.5, y, z+height*.5), (.122, .322, height), paint)
        for k in range(4):
            t = (-1)**k
            m.beam((x+w*.481*t, y, z+k*height*.243),
                   (x-w*.481*t, y, z+(k+1)*height*.243), .103, .179, STEEL)
        m.block((x, y, z+.089), (w+.294, .632, .182), IRON)
        m.block((x, y, z+height), (w+.319, .621, .181), paint)


def dish(parent, at, size=.912):
    unit = mount(parent, at, size, turn=(.768, 0, .339))
    with Part(unit, .018) as m:
        # Concentric stepped reflectors leave the actual focus visible.
        m.drum(0, 0, -.304, .009, .298, STEEL, .573)
        for k in range(4):
            r = .479+k*.177
            m.rim((0, 0, .063*k+.019*k*k), r, .205, .192, BONE, segments=24)
        m.rim((0, 0, .424), 1.054, .113, .111, NAVY)
        for a in angles(3):
            m.rod((.778*cos(a), .778*sin(a), .307), (0, 0, 1.034), .048, STEEL)
        m.drum(0, 0, .967, 1.17, .178, GOLD)
        m.drum(0, 0, 1.144, 1.269, .104, RUBY)


@icon("er-rocket-assembly-bay", az=26, el=23)
def assembly_bay(p):
    with Part(p, .032) as m:
        m.block((0, 0, .166), (2.87, 1.839, .333), NAVY)
        for s in SIDES:
            m.block((1.06*s, .378, 1.407), (.443, 1.112, 2.534), TEAL)
            m.block((1.06*s, -.239, 1.706), (.135, .259, 1.803), BRIGHT)
            m.block((.953*s, -.324, 1.046), (.761, .682, .327), GOLD)
        m.block((0, .246, 2.658), (2.815, 1.426, .316), YELLOW)
        m.block((.014, -.358, 2.637), (.788, .613, .472), IRON)
        m.drum(0, -.345, 2.049, 2.451, .093, BRIGHT)
        m.drum(0, -.345, 1.866, 2.136, .328, CU)
        m.drum(0, -.343, .513, 1.889, .491, BONE)
        m.drum(0, -.343, .673, .989, .511, RUBY)
        m.drum(0, -.343, 1.513, 1.621, .513, NAVY)
        m.drum(0, -.343, .291, .576, .416, IRON, .294)


@icon("er-propellant-umbilical", az=-26, el=23)
def umbilical(p):
    lattice(p, (.563, 0, 0), 2.871, paint=RUBY)
    vessel(p, (-.679, 0, .016), .566, 1.562, ICE, cap=BONE)
    with Part(p, .023) as m:
        m.rod((.513, -.141, 2.592), (-.93, -.141, 2.592), .174, STEEL)
        flange(m, (-.817, -.141, 2.592), (-1.148, -.141, 2.592), .322, GOLD)
        m.block((.548, -.174, 2.572), (.899, .587, .495), SAFFRON)
        axle(m, (.513, -.454, 2.573), .217)
    tube(p, [(-.573, -.353, .762), (-.17, -.673, .66), (.266, -.664, .903),
             (.259, -.602, 2.169), (-.409, -.131, 2.558)], .134, SKY)


@icon("er-launch-control-station", az=-22, el=23)
def launch_desk(p):
    with Part(p, .031) as m:
        m.block((0, 0, .306), (2.319, 1.339, .613), NAVY)
        m.block((0, .138, .871), (2.148, .716, .814), STEEL)
        m.block((-.229, -.261, .862), (1.38, .125, .635), GLASS)
        for i in range(5):
            m.block((-.771+i*.271, -.346, .784+.04*i), (.148, .086, .141+.086*i), BLUE)
        m.block((.734, -.251, .882), (.429, .142, .511), TEAL)
        contact(m, .716, -.424, .437, GREEN)
        m.drum(-.434, .089, 1.238, 1.868, .148, GOLD)
        m.drum(.744, .087, 1.249, 2.197, .057, BRIGHT)
        m.drum(.744, .087, 2.084, 2.31, .129, RUBY)
    dish(p, (-.364, .168, 1.894), .857)


@icon("er-launch-pad", az=32, el=33)
def pad(p):
    with Part(p, .032) as m:
        m.drum(0, 0, .038, .551, 1.504, IRON, 1.386, seg=8)
        m.drum(0, 0, .542, .662, 1.387, STEEL, seg=8)
        m.drum(0, 0, .651, .677, 1.031, INK)
        m.rim((0, 0, .709), 1.217, .239, .119, YELLOW)
        for a in angles(12):
            m.block((1.104*cos(a), 1.104*sin(a), .774), (.233, .162, .058), INK, (0, 0, a+.217))
        for s in SIDES:
            m.block((s*1.292, 0, .66), (.373, 1.633, .213), NAVY)
    rocket(p, (.038, 0, .516), .691)
    lattice(p, (-1.011, .548, .671), 1.69, w=.33, paint=SAFFRON)
