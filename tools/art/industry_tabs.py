"""Crafting tabs: compact connected systems, enlarged for a 64 px tab.

The belt takes a crate, a gantry services a rocket and the optical bench
fires into its receiver. These arrangements exist
only in the icons and are not layout requirements for the machines.
"""
from math import cos, sin, pi

from industry_kit import (
    icon, Part, mount, wheel, tube, axle, gauge, flange, iris, vessel, chimney,
    polygon, SIDES, ROTX, ROTY, GOLD, CU, BONE, STEEL, BRIGHT, IRON, INK, RED,
    SKY, NAVY, BLUE, ICE, RUBY, YELLOW, TEAL, JADE, SAFFRON, GREEN, PURPLE,
    HOT, EMBER, GLASS, ORANGE
)
from industry_drive import windmill, picker
from industry_plant import crucible, grate


def crate(p, xyz, w=.72, paint=SAFFRON):
    unit = mount(p, xyz, w)
    with Part(unit, .036) as m:
        m.block((0, 0, .493), (1, 1, .986), paint)
        for s in SIDES:
            m.block((s*.338, 0, .502), (.132, 1.081, 1.078), IRON)
            m.block((s*.338, -.55, .546), (.171, .067, .187), GOLD)
        m.block((0, -.517, .681), (.354, .047, .259), BONE)


def conveyor(p, xyz, length, width, paint=SAFFRON):
    track = mount(p, xyz)
    with Part(track, .024) as m:
        m.block((0, 0, .169), (length, width, .278), INK)
        n = round(length/.363)
        for i in range(n):
            x = (i-(n-1)/2)*length/n
            m.rod((x, -.486*width, .264), (x, .486*width, .264), .147, STEEL)
            axle(m, (x, -.461*width, .222), .14, IRON)
        for s in SIDES:
            m.block((0, s*width*.505, .37), (length, .138, .178), paint)


@icon("tab-logistics", az=27, el=28)
def logistics(p):
    conveyor(p, (.242, -.19, 0), 3.26, 1.05)
    picker(p, (-1.02, .16, .93), (-.86, 0, 2.729), (.995, 0, 2.038), YELLOW)
    crate(p, (.993, -.015, .532), .831, CU)
    gauge(p, (-.924, -.346, 1.089), .512, paint=TEAL)
    tube(p, [(-1.13, .12, .551), (-1.476, .133, 1.041),
             (-1.423, .069, 2.478), (-.847, 0, 2.731)], .092, TEAL)


@icon("tab-production", az=21, el=24)
def production(p):
    # Launch vehicle in a working assembly gantry, with an exposed
    # accelerator train in front for the other advanced industries.
    rocket(p, (.528, .224, .168), .876)
    with Part(p, .034) as m:
        m.block((0, 0, .159), (3.172, 1.731, .298), IRON)
        for x in (-1.039, -.519):
            m.block((x, .33, 1.675), (.157, .387, 2.999), STEEL)
        for i in range(5):
            m.beam((-1.034, .287, .392+i*.539), (-.51, .287, .845+i*.539),
                   .132, .178, SAFFRON)
        for h in (1.519, 2.963):
            m.block((-.494, .232, h), (1.729, .604, .239), YELLOW)
        m.block((-.899, -.207, 1.636), (.483, .571, .364), NAVY)
        m.rod((-1.365, -.867, .815), (.965, -.867, .815), .337, STEEL)
        for i in range(4):
            x = -1.12+i*.476
            m.rod((x-.15, -.867, .815), (x+.15, -.867, .815), .575, PURPLE)
            m.rim((x+.134, -.867, .815), .591, .154, .073, ICE, turn=ROTY)
        flange(m, (.763, -.867, .815), (1.031, -.867, .815), .464, CU)


@icon("tab-intermediate-products", az=31, el=28)
def materials(p):
    # Stock, coil and the color-coded cards made from the materials.
    cards = mount(p, (-.382, .369, .119), .817)
    science_card(cards, (-1.053, .274, 1.62), SKY, -.52)
    science_card(cards, (-.621, -.072, 1.414), GREEN, .124)
    with Part(p, .028) as m:
        for k in range(3):
            y = -.83+k*.351
            m.block((-.185, y, .163), (2.806, .316, .28), BRIGHT if k != 1 else STEEL)
            m.block((-.64, y, .466), (1.936, .316, .288), STEEL if k != 1 else BRIGHT)
        for x in (-1.258, -.085):
            m.block((x, -.471, .321), (.146, 1.156, .685), NAVY)
        m.rod((.562, 1.184, 1.197), (.562, -.42, 1.197), .292, IRON)
        for i in range(6):
            m.rim((.562, .979-.236*i, 1.197), .902, .372, .217,
                  ORANGE if i % 2 else CU, turn=ROTX)
        for y in (-.364, 1.119):
            m.rim((.562, y, 1.197), .961, .175, .087, GOLD, turn=ROTX)
        flange(m, (.562, -.313, 1.197), (.562, -.541, 1.197), .427, IRON)
    wheel(p, (-.779, -.427, .909), .463, STEEL, teeth=9)
    tube(p, [(.611, -.269, .357), (1.386, -.708, .596),
             (1.383, -1.064, .591), (.177, -1.133, .576)], .082, CU)


@icon("tab-engineering-revolution", az=20, el=18)
def shaft_power(p):
    windmill(mount(p, (-.551, .41, .369), 1.189))
    with Part(p, .024) as m:
        m.rod((-1.268, -.624, .472), (1.826, -.624, .472), .196, BRIGHT)
        for x in (-1.14, -.461, .627, 1.493):
            m.rod((x-.131, -.624, .472), (x+.128, -.624, .472), .315, CU)
        m.block((-.577, -.102, .455), (.506, 1.283, .692), TEAL)
        m.block((1.17, -.546, .895), (1.014, .812, 1.261), TEAL)
    wheel(p, (1.204, -1.046, .958), .801, GOLD, teeth=12, n=6)


@icon("tab-er-thermal-process", az=-23, el=28)
def thermal(p):
    crucible(mount(p, (-1.283, -.218, .767), 1.234, (0, .698, 0)), (0, 0, 0), paint=RED)
    with Part(p, .037) as m:
        m.block((.571, -.644, .254), (1.959, 1.334, .481), STEEL)
        m.block((.571, -.644, .537), (1.741, 1.095, .105), EMBER)
        m.block((.249, -.586, .587), (1.046, .796, .123), HOT)
        m.block((1.14, .665, 1.048), (1.56, 1.289, 2.067), IRON)
        m.block((1.14, .665, 2.034), (1.663, 1.397, .257), CU)
    grate(p, (1.141, -.031, 1.285), .951)
    chimney(p, 1.032, .665, 2.066, 1.553, .329, RED)
    tube(p, [(.534, -.218, 1.291), (.688, -.363, 1.151),
             (.694, -.477, .655)], .134, HOT)
    tube(p, [(-1.346, .154, 1.362), (-1.381, .853, 1.146),
             (-1.036, .919, .992), (.642, .956, 1.032)], .164, CU)


@icon("tab-er-advanced-tech", az=-34, el=28, roll=-12)
def high_energy(p):
    with Part(p, .023) as m:
        # Split the beam line to show the interaction instead of a closed shell.
        m.block((0, .108, .163), (3.98, .74, .297), IRON)
        m.rod((.467, 0, 1.228), (2.081, 0, 1.228), .79, NAVY)
        m.block((1.269, .172, .446), (1.482, .829, .367), GOLD)
        for i in range(3):
            x = .746+i*.507
            m.rim((x, 0, 1.228), 1., .282, .24, PURPLE, turn=ROTY)
            m.rim((x-.117, 0, 1.228), .973, .095, .058, BRIGHT, turn=ROTY)
        m.rod((.549, 0, 1.228), (-.219, 0, 1.228), .651, IRON, .414)
        m.rod((-.211, 0, 1.228), (-1.556, 0, 1.228), .104, BLUE)
        m.drum(-1.529, 0, .221, .736, .387, GOLD, .26)
        m.drum(-1.529, 0, .668, 1.331, .058, ICE, .447, seg=5)
        m.drum(-1.529, 0, 1.331, 1.918, .447, SKY, .014, seg=5)
        for i in range(2):
            m.rim((-.528-i*.415, 0, 1.228), .566, .107, .117, CU, turn=ROTY)
            m.drum(-.528-i*.415, 0, .309, .751, .083, STEEL)
    iris(p, (.465, 0, 1.228), .917, GOLD, turn=(0, -pi/2, 0))


@icon("tab-er-control-logistics", az=23, el=22)
def console(p):
    with Part(p, .033) as m:
        m.block((.156, .08, .807), (2.471, 1.227, 1.62), TEAL)
        m.block((.158, -.631, .543), (2.684, .496, .956), IRON)
        m.block((-.319, -.895, .502), (1.33, .099, .697), GLASS)
        for i in range(5):
            x = -.817+i*.251
            height = (.25, .47, .30, .553, .357)[i]
            m.block((x, -.976, .253+height*.5), (.148, .094, height), BLUE)
        for i, c in enumerate((RUBY, GREEN)):
            m.rod((.63+i*.42, -.799, .518), (.63+i*.42, -1.048, .518), .17, c)
        m.drum(.952, -.042, 1.509, 2.317, .104, GOLD)
        m.drum(.952, -.042, 1.673, 2.164, .267, GREEN)
        m.drum(.952, -.042, 2.152, 2.265, .284, BRIGHT)
    gauge(p, (-.309, -.689, 1.951), .985, needle=.64)
    tube(p, [(1.1, -.396, 1.393), (1.573, -.569, 1.321), (1.646, -.365, .744),
             (1.133, -.218, .686)], .105, CU)


def science_card(p, xyz, paint, turn):
    root = mount(p, xyz, turn=(0, turn, 0))
    with Part(root, .035) as m:
        m.block((0, 0, 0), (1.236, .156, 1.782), IRON)
        m.block((0, -.072, 0), (1.128, .104, 1.679), paint)
        m.block((0, -.149, .293), (.767, .102, .62), INK)
        m.block((0, -.221, .293), (.512, .096, .411), GOLD)
        for i in range(5):
            m.block(((i-2)*.208, -.144, -.615), (.122, .054, .367), BRIGHT)


@icon("tab-er-materials-cards", az=-19, el=24)
def research(p):
    science_card(p, (-.576, .246, 1.726), ORANGE, -.477)
    science_card(p, (.072, .035, 1.836), SKY, -.086)
    science_card(p, (.781, -.231, 1.499), GREEN, .369)
    with Part(p, .034) as m:
        m.block((0, -.161, .511), (2.713, 1.39, .903), NAVY)
        m.block((0, -.881, .517), (2.293, .272, .574), IRON)
        m.rod((-1.115, -.924, .731), (1.112, -.924, .731), .149, BRIGHT)
        for s in SIDES:
            m.block((1.202*s, -.78, .658), (.361, .592, .943), GOLD)
            axle(m, (1.201*s, -1.042, .767), .151)
        for i in range(5):
            m.block(((i-2)*.342, -1.038, .432), (.216, .085, .178), BLUE if i < 3 else TEAL)


def barrel(p, xyz, length, radius, paint=IRON):
    root = mount(p, xyz, turn=(-.241, 0, 0))
    with Part(root, .02) as m:
        m.rod((0, 0, 0), (0, -length, 0), radius, STEEL)
        m.rod((0, 0, 0), (0, -length*.462, 0), radius*1.39, paint)
        m.rod((0, -length*.359, 0), (0, -length*.425, 0), radius*1.453, GOLD)
        m.rod((0, -length*.746, 0), (0, -length*1.035, 0), radius*1.139, IRON)
        m.rod((0, -length*1.035, 0), (0, -length*1.049, 0), radius*.763, INK)
        m.rim((0, -length, 0), radius*1.194, radius*.324, radius*.288, BRIGHT, turn=ROTX)


@icon("tab-combat", az=-39, el=24)
def battery(p):
    with Part(p, .04) as m:
        m.drum(0, 0, .04, .51, 1.39, IRON, 1.159, seg=8)
        m.drum(0, 0, .499, .746, 1.061, CU, seg=12)
        m.block((0, .054, 1.142), (2.101, 1.43, .844), RED)
        m.block((0, .231, 1.642), (1.984, 1.072, .258), STEEL)
        m.block((0, .196, 1.891), (.971, .776, .288), IRON)
        m.block((0, -.193, 1.933), (.649, .064, .143), RUBY)
        for s in SIDES:
            m.block((1.041*s, .146, 1.21), (.334, 1.402, 1.004), RUBY, (.154, 0, 0))
            m.block((1.21*s, -.089, 1.176), (.122, .779, .62), IRON)
        m.drum(.709, .519, 1.722, 2.644, .064, BRIGHT)
        m.drum(.709, .519, 2.521, 2.728, .125, ORANGE)
    for s in SIDES:
        barrel(p, (.442*s, -.518, 1.254), 1.894, .249, NAVY)
    for i in range(4):
        x, y = -.873, -.329+i*.327
        with Part(p, .021) as m:
            m.drum(x-.438, y, .852, 1.584, .137, GOLD)
            m.drum(x-.438, y, 1.574, 1.841, .121, CU, .024)


def rocket(p, xyz, scale=1., tilt=0):
    r = mount(p, xyz, scale, turn=(0, tilt, 0))
    with Part(r, .027) as m:
        m.drum(0, 0, .287, .615, .387, IRON, .223)
        m.drum(0, 0, .596, 2.846, .417, BONE)
        m.drum(0, 0, 2.842, 3.826, .421, RUBY, .033)
        m.drum(0, 0, 2.632, 2.817, .433, NAVY)
        m.drum(0, 0, .594, .891, .438, GOLD)
        m.drum(0, 0, 1.654, 1.814, .427, RUBY)
        for s in SIDES:
            x = s*.498
            m.drum(x, 0, .135, 1.592, .217, SKY)
            m.drum(x, 0, 1.585, 1.982, .217, STEEL, .026)
            m.drum(x, 0, .094, .273, .229, IRON)
            polygon(m, [(.412*s, .421), (.984*s, .091), (.906*s, .697),
                        (.433*s, 1.193)], .268, RED, front=-.12)
    iris(r, (0, -.379, 2.233), .243, STEEL, inner=SKY)


@icon("tab-space", az=-26, el=16, roll=17)
def space(p):
    rocket(p, (.284, .097, .062), .891, tilt=.38)
    with Part(p, .026) as m:
        m.block((-.539, .217, -.193), (2.499, 1.379, .48), NAVY)
        for x in (-1.264, -.679):
            m.block((x, .451, 1.123), (.112, .303, 2.891), STEEL)
        for i in range(5):
            m.beam((-1.26, .43, .49*i), (-.679, .43, .49*i+.389), .133, .144, SAFFRON)
        m.block((-.901, .421, 2.514), (.989, .73, .198), RUBY)
        m.drum(-.979, .421, 2.479, 3.004, .073, BRIGHT)
        m.drum(.389, .09, -.461, .423, .116, EMBER, .349)
    tube(p, [(-.896, .433, 2.436), (-.084, .366, 2.248), (.505, .247, 1.16)], .104, CU)


@icon("tab-fluids", az=29, el=26)
def fluids(p):
    vessel(p, (-.544, .154, .085), .747, 2.121, SKY, rims=STEEL)
    with Part(p, .034) as m:
        m.block((-.515, -.577, 1.089), (.529, .193, 1.711), GLASS)
        m.block((-.515, -.706, .862), (.343, .137, 1.044), BLUE)
        for i in range(4):
            m.block((-.419, -.81, .507+i*.326), (.241, .059, .056), BONE)
        m.drum(.929, .096, .254, 1.98, .349, CU)
        m.drum(.929, .096, 1.951, 2.429, .117, GOLD)
        flange(m, (.919, .036, 1.346), (.919, -.731, 1.346), .453, BRIGHT)
        m.drum(.919, -.93, .257, .713, .207, ICE, .049)
    wheel(p, (.923, .096, 2.419), .632, RUBY, turn=(0, 0, 0))
    tube(p, [(.027, .071, .517), (.371, .083, .331), (.93, .096, .349)], .202, CU)


@icon("tab-signals", az=-21, el=21)
def signals(p):
    with Part(p, .037) as m:
        m.block((-.379, 0, 1.564), (1.397, .784, 2.993), IRON)
        m.block((.554, .077, .86), (1.318, .83, 1.696), STEEL)
        m.block((.771, -.364, .835), (1.138, .178, 1.313), GLASS)
        m.block((0, .031, .105), (2.841, 1.379, .272), NAVY)
        for i in range(3):
            m.block((-.379, -.594, 1.193+i*.879), (1.254, .886, .127), INK)
        pts = [(x, -.526, z) for x, z in ((.294, .559), (.594, .559), (.594, 1.229),
                                             (1.085, 1.229), (1.085, .559), (1.299, .559))]
        for a, b in zip(pts, pts[1:]):
            m.beam(a, b, .143, .123, BLUE)
    for i, c in enumerate((GREEN, YELLOW, RUBY)):
        iris(p, (-.382, -.476, .719+i*.887), .453, STEEL, inner=c)
        tube(p, [(-.921, .014, .379+i*.891), (-1.352, 0, .525+i*.887),
                 (-1.367, .013, .926+i*.884), (-.923, .007, .923+i*.884)], .071, CU)
