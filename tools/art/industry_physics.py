"""Optical paths, magnets and particle machinery seen in cutaway."""
from math import cos, sin, pi
from industry_kit import (
    icon, Part, mount, angles, wheel, axle, flange, iris, tube, polygon, ball,
    SIDES, ROTX, ROTY, STEEL, IRON, BRIGHT, INK, GLASS, CU, GOLD, BONE, TEAL,
    ORANGE, BLUE, SKY, ICE, RED, RUBY, PURPLE, HOT, EMBER, SAFFRON, NAVY, JADE
)


def prism(parent, xyz, size, paint=ICE, turn=0):
    tip = mount(parent, xyz, size, turn=(0, turn, 0))
    with Part(tip, .036) as m:
        polygon(m, [(-.716, -.62), (.716, -.62), (.001, .785)], .683, paint, front=-.356)
        polygon(m, [(-.503, -.467), (.254, -.467), (-.024, .523)], .071, SKY, front=-.404)
        polygon(m, [(.169, -.467), (.493, -.467), (-.024, .522)], .071, BLUE, front=-.405)
        m.block((0, .04, -.68), (1.533, .911, .18), GOLD)


@icon("er-laser-emitter", az=-38, el=26, roll=-12)
def emitter(p):
    with Part(p, .03) as m:
        m.rod((-.601, 0, .527), (1.384, 0, .527), .46, RUBY)
        m.block((.478, 0, -.039), (1.336, 1.057, .38), IRON)
        for x in (-.368, .817, 1.204):
            m.rod((x-.084, 0, .527), (x+.084, 0, .527), .558, STEEL)
        m.rod((-.612, 0, .527), (-1.694, 0, .527), .091, EMBER)
        m.block((.164, 0, 1.056), (.683, .482, .242), INK)
        m.block((.164, 0, 1.165), (.459, .313, .088), RUBY)
    iris(p, (-.58, 0, .527), .594, GOLD, turn=(0, -pi/2, 0), inner=EMBER)
    tube(p, [(.028, -.373, .599), (.151, -.689, .792), (1.096, -.626, .754),
             (1.217, -.374, .616)], .067, GOLD)


@icon("er-solar-heliostat", az=32, el=23)
def heliostat(p):
    with Part(p, .032) as m:
        m.drum(0, 0, 0, .252, .873, IRON, .741)
        m.drum(0, 0, .228, 1.124, .223, GOLD)
        for s in SIDES:
            m.beam((0, 0, .411), (s*.977, .126, 1.241), .139, .168, TEAL)
    array = mount(p, (0, 0, 1.383), turn=(-.593, 0, 0))
    with Part(array, .021) as m:
        m.block((0, 0, 0), (2.393, .202, 1.829), GOLD)
        for i in (-1, 0, 1):
            for s in SIDES:
                x, z = i*.772, s*.447
                m.block((x, -.13, z), (.716, .11, .826), ICE if i != 0 else SKY)
                m.block((x, -.21, z), (.093, .052, .672), BLUE, (0, .46, 0))
        m.rod((0, -.192, 0), (0, -1.231, 0), .057, STEEL)
        axle(m, (0, -1.187, 0), .249)


@icon("er-optical-mirror", az=32, el=23)
def mirror(p):
    with Part(p, .032) as m:
        m.drum(0, 0, 0, .241, .716, IRON, .584)
        m.drum(0, 0, .212, 1.201, .186, CU)
        m.rod((-.937, 0, 1.332), (.939, 0, 1.332), .117, GOLD)
    plate = mount(p, (0, 0, 1.287), turn=(-.326, 0, -.196))
    with Part(plate, .029) as m:
        m.block((0, 0, 0), (1.51, .197, 1.988), IRON)
        m.block((0, -.104, 0), (1.431, .136, 1.913), GOLD)
        m.block((0, -.18, 0), (1.213, .092, 1.723), ICE)
        for x, w in ((-.091, .248), (.23, .094)):
            m.block((x, -.244, 0), (w, .044, 1.423), BONE, (0, .393, 0))


@icon("er-beam-splitter", az=-18, el=16)
def splitter(p):
    prism(p, (-.258, 0, 0), .959)
    with Part(p, .024) as m:
        m.rod((-1.614, -.032, -.123), (-.274, -.032, -.123), .113, BLUE)
        for s in SIDES:
            a, b = (.049, 0, -.044), (1.493, 0, s*.919)
            m.rod(a, b, .099, EMBER if s < 0 else BLUE)
            m.rod((1.232, 0, s*.741), b, .224, GOLD)
            m.rod(b, (1.689, 0, s*1.056), .116, EMBER if s < 0 else BLUE)


@icon("er-beam-combiner", az=23, el=24)
def combiner(p):
    # The input mirrors are intentionally separated. Their two folds feed
    # one wide output barrel above the common yoke.
    with Part(p, .032) as m:
        m.block((0, .256, -.459), (1.792, .299, .284), IRON)
        m.drum(0, 0, .219, 1.176, .324, PURPLE)
        m.drum(0, 0, 1.024, 1.283, .419, GOLD)
        m.drum(0, 0, 1.285, 1.78, .159, BLUE)
        for s in SIDES:
            m.rod((s*1.097, 0, -1.022), (0, 0, .469), .128, BLUE if s == 1 else EMBER)
            m.block((s*.773, .006, -.589), (.627, .678, .573), PURPLE, (0, -.659*s, 0))
            m.block((s*.773, -.341, -.589), (.439, .118, .39), ICE, (0, -.659*s, 0))
    prism(p, (0, 0, .279), .802, ICE, pi)


@icon("er-focusing-lens", az=28, el=14)
def lens(p):
    with Part(p, .028) as m:
        m.rim((0, 0, 1.276), 1.119, .195, .262, GOLD, turn=ROTX)
        m.rim((0, -.153, 1.276), 1.006, .138, .122, INK, turn=ROTX)
        ball(m, (0, -.034, 1.276), .951, SKY, (1, .363, 1))
        ball(m, (-.438, -.359, 1.729), .27, BLUE, (.71, .18, .483))
        m.rod((-1.259, 0, 1.264), (-1.001, 0, 1.264), .148, CU)
        for s in SIDES:
            m.beam((s*1.189, 0, 1.262), (s*.656, 0, .079), .146, .277, IRON)
            axle(m, (s*1.144, -.136, 1.277), .18)
        m.block((0, 0, .087), (1.87, .581, .179), TEAL)


@icon("er-optical-shutter", az=-22, el=24)
def shutter(p):
    with Part(p, .028) as m:
        m.rim((0, 0, 0), 1.116, .173, .538, IRON, turn=ROTX)
        m.rim((0, -.278, 0), 1.121, .134, .088, RUBY, turn=ROTX)
        for a in angles(8):
            m.block((.664*cos(a), 0, .664*sin(a)), (.711, .228, .471), STEEL, (0, .605-a, 0))
        m.rod((0, .324, 0), (0, .107, 0), .52, GLASS)
        m.rod((0, .116, 0), (0, .089, 0), .257, EMBER)
        m.block((.987, 0, .543), (.776, .613, .336), RED, (0, -.663, 0))
        m.block((1.28, 0, .83), (.418, .787, .516), RUBY, (0, -.663, 0))
        m.block((0, .01, -.987), (1.479, .831, .332), INK)


@icon("er-underground-optics", az=29, el=27)
def periscope(p):
    for s in SIDES:
        x = s*.816
        with Part(p, .027) as m:
            m.block((x, 0, .084), (1.031, 1.317, .182), STEEL)
            m.block((x, 0, .484), (.725, .848, .782), NAVY)
            m.block((x, 0, .878), (.883, .929, .286), PURPLE)
            m.rod((x, -.126, 1.127), (x, .504, 1.127), .487, IRON)
        iris(p, (x, -.269, 1.127), .524, GOLD, inner=BLUE)
    with Part(p, .015) as m:
        m.rod((-.821, -.334, .121), (.821, -.334, .121), .089, BLUE)


@icon("er-optical-absorber", az=-28, el=25)
def absorber(p):
    with Part(p, .026) as m:
        m.block((0, 0, .092), (2.013, .884, .199), IRON)
        m.rod((0, .573, .91), (0, -.343, .91), .831, CU)
        m.rim((0, -.498, .91), 1.092, .199, .388, INK, turn=ROTX)
        m.rim((0, -.683, .91), 1.127, .119, .119, GOLD, turn=ROTX)
        for i, c in enumerate((ORANGE, RED, HOT)):
            m.rim((0, -.571+i*.159, .91), .871-i*.238, .142, .13, c, turn=ROTX)
        m.rod((0, -.319, .91), (0, -.464, .91), .27, EMBER)
        for s in SIDES:
            flange(m, (.722*s, .228, .692), (1.209*s, .228, .692), .278, CU)


@icon("er-optical-pv", az=24, el=34)
def receptor(p):
    with Part(p, .026) as m:
        m.drum(0, 0, .03, .337, .877, IRON, .971)
        m.drum(0, 0, .316, .485, 1.126, STEEL)
        m.drum(0, 0, .475, .547, 1.029, NAVY)
        m.rim((0, 0, .589), 1.149, .119, .234, GOLD)
        for a in angles(8):
            m.block((.679*cos(a), .679*sin(a), .592), (.607, .397, .106), SKY, (0, 0, a))
        m.drum(0, 0, .544, .663, .31, BLUE)
        m.drum(0, 0, .67, 1.94, .096, BLUE)
        m.drum(0, 0, 1.806, 2.043, .489, PURPLE, .186)
        for s in SIDES:
            m.beam((s*.951, 0, .647), (s*.39, 0, 1.889), .092, .106, STEEL)


@icon("er-optical-processor", az=23, el=27)
def laser_table(p):
    with Part(p, .029) as m:
        m.block((0, 0, .135), (2.262, 1.978, .277), IRON)
        m.block((0, -.251, .298), (1.751, 1.243, .094), JADE)
        for i in range(6):
            m.block(((i-2.5)*.269, -.271, .359), (.083, 1.121, .023), GOLD)
        m.block((-.008, .698, 1.19), (1.007, .429, 1.84), NAVY)
        m.block((0, .23, 2.029), (1.011, 1.362, .374), PURPLE)
        m.drum(0, -.204, 1.604, 1.917, .461, GOLD)
        m.drum(0, -.204, 1.18, 1.611, .193, STEEL, .382)
        m.drum(0, -.204, .39, 1.21, .073, EMBER)
        m.drum(0, -.204, .347, .401, .237, HOT)
    tube(p, [(-.431, .683, .733), (-.862, .389, 1.027), (-.857, -.017, 2.024),
             (-.444, -.143, 2.071)], .079, CU)


def horseshoe(p, at, scale=1., turn=0, paint=RUBY):
    magnet = mount(p, at, scale, turn=(0, turn, 0))
    with Part(magnet, .029) as m:
        m.block((0, 0, .76), (1.134, .627, .513), paint)
        for s in SIDES:
            m.block((s*.594, 0, .268), (.561, .633, 1.433), paint)
            m.block((s*.594, 0, -.581), (.577, .649, .366), BRIGHT)
            m.block((s*.594, 0, -.398), (.59, .659, .093), GOLD)
            axle(m, (s*.578, -.306, .641), .144, IRON)


@icon("er-magnet-pole", az=-23, el=27, roll=-27)
def electromagnet(p):
    horseshoe(p, (0, 0, 0))
    with Part(p, .021) as m:
        for i in range(4):
            m.block(((i-1.5)*.158, 0, .762), (.127, .802, .697), CU)


@icon("er-superconducting-coil", az=33, el=27, roll=-12)
def superconducting_coil(p):
    with Part(p, .021) as m:
        for i in range(4):
            y = (i-1.5)*.26
            m.rim((0, y, 0), 1.007, .317, .234, ICE if i % 2 == 0 else SKY, turn=ROTX)
        for a in angles(6, .262):
            m.block((.873*cos(a), 0, .873*sin(a)), (.439, 1.207, .228), IRON, (0, -a, 0))
            m.block((.873*cos(a), -.621, .873*sin(a)), (.343, .087, .219), GOLD, (0, -a, 0))
        for s in SIDES:
            m.drum(s*.218, 0, .919, 1.354, .144, BRIGHT)
            m.drum(s*.218, 0, 1.301, 1.439, .162, BLUE)


@icon("er-magnetic-sorter", az=27, el=23)
def sorting(p):
    horseshoe(p, (0, -.037, 1.862), .846)
    with Part(p, .033) as m:
        m.block((0, .486, 1.306), (.667, .254, 2.249), NAVY)
        m.block((0, -.09, .273), (2.616, 1.302, .481), IRON)
        for i in range(6):
            x = (i-2.5)*.392
            m.rod((x, .472, .48), (x, -.789, .48), .159, STEEL)
            m.rod((x, -.775, .48), (x, -.832, .48), .084, GOLD)
        m.block((-.511, -.203, 1.039), (.513, .468, .343), BRIGHT, (.42, .326, -.2))
        m.block((.892, -.118, .766), (.579, .497, .295), CU, (.12, -.19, .316))


@icon("er-induction-heater", az=-22, el=22)
def induction(p):
    with Part(p, .029) as m:
        m.block((0, 0, .168), (1.782, 1.326, .336), NAVY)
        m.drum(0, 0, .309, 2.364, .391, EMBER, seg=8)
        m.drum(0, 0, 2.34, 2.43, .396, HOT, seg=8)
        m.drum(0, 0, .266, .551, .475, GOLD)
        for s in SIDES:
            m.drum(s*.657, .364, .31, .902, .144, BONE)
    tube(p, [(.687*cos(i*.298), .687*sin(i*.298), .481+.023*i)
             for i in range(67)], .151, CU)


@icon("er-particle-injector", az=31, el=21, roll=-14)
def injector(p):
    with Part(p, .021) as m:
        m.rod((-1.376, 0, 0), (-.596, 0, 0), .721, PURPLE, .74)
        for x in (-1.366, -.78):
            m.rod((x, 0, 0), (x+.135, 0, 0), .802, STEEL)
        m.rod((-.593, 0, 0), (.368, 0, 0), .625, GOLD, .263)
        m.rod((.367, 0, 0), (1.409, 0, 0), .237, BRIGHT)
        for i in range(3):
            x = .482+i*.327
            m.rod((x, 0, 0), (x+.123, 0, 0), .413, RUBY)
        m.rod((1.319, 0, 0), (1.918, 0, 0), .109, BLUE)
        m.block((-.923, 0, -.653), (.942, 1.411, .294), IRON)
    tube(p, [(-1.256, -.557, .312), (-1.27, -.636, .9),
             (-.212, -.59, .709), (.011, -.333, .082)], .104, CU)


@icon("er-accelerator-cavity", az=-32, el=21, roll=-18)
def cavity(p):
    with Part(p, .019) as m:
        m.rod((-1.689, 0, 0), (1.689, 0, 0), .337, BRIGHT)
        for x in (-.985, -.328, .328, .985):
            m.rod((x-.311, 0, 0), (x, 0, 0), .33, PURPLE, .767)
            m.rod((x, 0, 0), (x+.311, 0, 0), .767, PURPLE, .33)
            m.rod((x-.057, 0, 0), (x+.057, 0, 0), .775, ICE)
        for s in SIDES:
            flange(m, (1.494*s, 0, 0), (1.694*s, 0, 0), .544, CU)


@icon("er-bending-magnet", az=-28, el=44)
def bend(p):
    tube(p, [(-1.391, .779, 0), (-.125, .779, 0), (.687, .367, 0),
             (.897, -.184, 0), (.897, -1.227, 0)], .266, SKY)
    with Part(p, .024) as m:
        flange(m, (-1.041, .779, 0), (-1.323, .779, 0), .413, GOLD)
        flange(m, (.897, -.929, 0), (.897, -1.231, 0), .413, GOLD)
        for i in range(5):
            a = pi*.125*i
            x, y = 1.099*cos(a)-.205, 1.099*sin(a)-.292
            m.rim((x, y, 0), .641, .321, .369, RUBY if i % 2 == 0 else IRON,
                  segments=8, turn=(pi/2, 0, a))
            m.block((x, y, .587), (.484, .272, .15), CU, (0, 0, a))


@icon("er-beam-extractor", az=-27, el=36)
def extraction(p):
    with Part(p, .026) as m:
        m.rod((-1.43, 0, 0), (1.335, 0, 0), .357, NAVY)
        m.rod((0, 0, 0), (0, -1.383, 0), .391, PURPLE)
        for s in SIDES:
            flange(m, (s*1.073, 0, 0), (s*1.386, 0, 0), .514, STEEL)
        flange(m, (0, -1.098, 0), (0, -1.401, 0), .487, GOLD)
        m.drum(0, 0, -.483, .464, .679, PURPLE, seg=8)
        m.drum(0, 0, .462, .536, .546, GLASS, seg=8)
        m.block((0, 0, .598), (.888, .188, .153), BLUE)
        m.block((0, -.231, .598), (.188, .417, .153), BLUE)
        m.block((.044, .016, .661), (.551, .093, .139), GOLD, (0, 0, -.731))


@icon("er-particle-target", az=26, el=19)
def target(p):
    with Part(p, .023) as m:
        m.block((0, 0, .116), (1.981, 1.087, .229), NAVY)
        m.rod((0, .486, 1.118), (0, -.331, 1.118), 1.079, STEEL, seg=12)
        for i, paint in enumerate((IRON, GOLD, RUBY, BONE, RUBY, HOT)):
            y = -.328-i*.066
            m.rod((0, y, 1.118), (0, y-.071, 1.118), 1.024-i*.172, paint)
        for s in SIDES:
            m.block((s*1.047, .004, 1.119), (.228, .916, 1.095), PURPLE)
            axle(m, (s*1.038, -.457, 1.128), .142)
