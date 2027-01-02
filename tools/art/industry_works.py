"""Retained base machinery. Match the workshop subjects, with the working
parts enlarged, cut away or shown in profile for inventory use.
"""
from math import cos, sin, pi
from industry_kit import (
    icon, Part, mount, angles, axle, flange, wheel, gauge, tube, vessel, ball,
    chimney, SIDES, ROTX, ROTY, RED, TEAL, GOLD, BRIGHT, ICE, IRON, CU, STEEL,
    NAVY, INK, GREEN, JADE, BONE, LIME, BLUE, SKY, RUBY, SAFFRON, YELLOW,
    ORANGE, PURPLE, GLASS
)
from industry_controls import lattice, dish
from industry_plant import flame


@icon("electric-mining-drill", az=31, el=24)
def electric_drill(p):
    with Part(p, .033) as m:
        for s in SIDES:
            x = s*.962
            m.block((x, 0, .182), (.327, 1.134, .351), IRON)
            m.beam((x, -.262, .357), (s*.479, 0, 2.063), .213, .354, SKY)
            m.beam((x, .471, .297), (s*.479, 0, 2.063), .136, .249, STEEL)
        m.block((0, 0, 1.967), (1.481, .876, .484), SKY)
        m.drum(0, 0, 1.143, 2.364, .273, BRIGHT)
        m.drum(0, 0, 2.177, 2.348, .439, YELLOW, seg=8)
        m.drum(0, 0, .914, 1.397, .421, NAVY)
        m.drum(0, 0, .648, .984, .6, GOLD, .386)
        for a in angles(5):
            x, y = .379*cos(a), .379*sin(a)
            m.drum(x, y, .149, .716, .073, BRIGHT, .234, seg=8)
            m.drum(x, y, .51, .667, .209, IRON)
    tube(p, [(-.491, -.286, 2.139), (-.899, -.347, 1.646),
             (-1.003, -.416, .909), (-.894, -.416, .297)], .088, CU)


@icon("solar-panel", az=-27, el=31)
def solar(p):
    with Part(p, .024) as m:
        for s in SIDES:
            m.block((s*.776, 0, .09), (.166, 1.462, .181), STEEL)
            m.beam((s*.776, .544, .127), (s*.776, .048, .943), .144, .168, IRON)
    board = mount(p, (0, 0, .937), turn=(-.428, 0, 0))
    with Part(board, .02) as m:
        m.block((0, 0, 0), (2.737, .186, 1.946), BRIGHT)
        for i in range(4):
            for j in range(3):
                x, z = (i-1.5)*.653, (j-1)*.614
                m.block((x, -.133, z), (.617, .114, .576), NAVY if i != j else SKY)
                m.block((x, -.197, z), (.026, .036, .543), ICE)
        m.block((0, .059, -.903), (2.683, .457, .164), GOLD)


@icon("accumulator", az=-24, el=24)
def battery(p):
    with Part(p, .023) as m:
        m.block((0, 0, .206), (2.082, 1.348, .412), IRON)
        m.block((0, 0, 1.369), (2.057, 1.313, .203), TEAL)
        for s in SIDES:
            m.drum(s*.494, 0, .145, 1.513, .463, SKY)
            m.drum(s*.494, 0, 1.476, 1.643, .448, BRIGHT)
            for z in (1.654, 1.793, 1.932):
                m.drum(s*.494, 0, z, z+.073, .264, BONE)
            m.drum(s*.494, 0, 1.61, 2.14, .151, CU if s < 0 else IRON)
            m.drum(s*.494, 0, 2.097, 2.22, .212, RUBY if s < 0 else STEEL)
        m.block((0, -.637, .851), (1.94, .178, .761), NAVY)
        for i, c in enumerate((GREEN, GREEN, LIME, YELLOW, INK)):
            m.block(((i-2)*.327, -.747, .851), (.239, .074, .529), c)


@icon("substation", az=23, el=24)
def substation(p):
    with Part(p, .024) as m:
        m.block((0, 0, .656), (1.968, 1.395, 1.166), TEAL)
        m.block((0, 0, .117), (2.21, 1.527, .231), IRON)
        m.block((0, 0, 1.264), (2.143, 1.511, .224), STEEL)
        for x in (-.658, 0, .658):
            m.drum(x, -.014, 1.358, 2.316, .141, IRON)
            for i in range(3):
                m.drum(x, -.014, 1.461+i*.246, 1.569+i*.246, .261, BONE)
            m.drum(x, -.014, 2.179, 2.371, .211, CU)
        for i in range(6):
            m.block(((i-2.5)*.286, -.732, .704), (.146, .393, .879), STEEL)
    tube(p, [(-.681, 0, 2.261), (-.379, -.038, 2.393), (.361, -.038, 2.393),
             (.672, 0, 2.261)], .073, CU)


@icon("roboport", az=24, el=33)
def drone_station(p):
    with Part(p, .038) as m:
        m.block((0, 0, .418), (2.41, 2.231, .837), IRON)
        m.block((0, 0, .863), (2.431, 2.25, .178), TEAL)
        m.drum(0, 0, .914, 1.002, .946, INK)
        m.rim((0, 0, 1.017), .967, .162, .133, YELLOW)
        for x in SIDES:
            for y in SIDES:
                m.drum(x*.987, y*.855, .87, 1.305, .223, STEEL)
                m.drum(x*.987, y*.855, 1.302, 1.388, .188, BLUE)
        m.block((0, -1.137, .437), (1.479, .064, .39), GLASS)
        for i in range(3):
            m.block(((i-1)*.389, -1.184, .455), (.279, .049, .207), BLUE)
        m.block((0, 0, 1.459), (.787, .691, .391), SAFFRON)
        for s in SIDES:
            m.block((s*.499, 0, 1.54), (.213, .893, .184), BRIGHT)
            m.rod((s*.526, .405, 1.537), (s*.526, -.404, 1.537), .139, NAVY)


@icon("radar", az=21, el=23)
def radar(p):
    with Part(p, .026) as m:
        m.drum(0, 0, .062, .348, 1.02, IRON, .849, seg=8)
        m.drum(0, 0, .285, .741, .678, TEAL, .451)
        m.drum(0, 0, .611, .824, .516, SAFFRON)
        m.rod((0, 0, .81), (0, 0, 1.513), .271, STEEL)
    dish(p, (0, .198, 1.771), 1.286)


@icon("chemical-plant", az=-27, el=24)
def chemistry(p):
    vessel(p, (-.444, .059, .039), .67, 1.539, GREEN, rims=STEEL)
    vessel(p, (.742, .227, .081), .428, 1.883, JADE, rims=IRON)
    tube(p, [(-.426, .061, 1.689), (-.411, .019, 2.291), (.76, .011, 2.291),
             (.734, .122, 1.977)], .149, CU)
    tube(p, [(-.356, -.558, .471), (-.121, -.944, .317), (.783, -.551, .338),
             (.711, -.157, .937)], .132, YELLOW)
    gauge(p, (-.327, -.628, 1.111), .374)
    wheel(p, (.676, -.246, 1.161), .282, RUBY, n=4)


@icon("oil-refinery", az=-19, el=23)
def refinery(p):
    with Part(p, .027) as m:
        m.block((0, 0, .189), (2.894, 1.51, .394), IRON)
    for i, x in enumerate((-.916, 0, .856)):
        h = (1.472, 2.521, 1.906)[i]
        vessel(p, (x, .177, .33), .348, h, (CU, STEEL, TEAL)[i], rims=GOLD)
        with Part(p, .023) as m:
            for j in range(2):
                m.drum(x, .177, .32+h*(j+1)/3, .458+h*(j+1)/3, .402, IRON)
    tube(p, [(-.924, -.136, 1.463), (-.854, -.63, 1.211),
             (.824, -.614, 1.21), (.859, -.064, 1.643)], .096, CU)
    chimney(p, 1.238, .478, .217, 2.241, .156)
    flame(p, (1.223, .476, 2.442), .737)


@icon("centrifuge", az=26, el=27)
def centrifuge(p):
    with Part(p, .023) as m:
        m.drum(0, 0, .11, .737, 1.221, TEAL, 1.117)
        m.drum(0, 0, .701, .842, 1.178, STEEL)
        m.drum(0, 0, .786, 1.642, .332, IRON)
        m.drum(0, 0, 1.531, 1.783, .371, GOLD)
        for a in angles(3, .19):
            x, y = .732*cos(a), .732*sin(a)
            m.rod((x*.63, y*.63, .621), (x*1.169, y*1.169, 1.839), .272, GREEN)
            m.rod((x, y, 1.548), (x*1.191, y*1.191, 1.876), .333, LIME)
            m.drum(x*1.17, y*1.17, 1.813, 2.028, .323, STEEL)
            m.drum(x*1.17, y*1.17, 2.023, 2.083, .213, GLASS)


@icon("storage-tank", az=-23, el=32)
def tank(p):
    with Part(p, .028) as m:
        m.drum(0, 0, .087, 1.556, 1.081, STEEL)
        for z in (.147, 1.378):
            m.drum(0, 0, z-.104, z+.126, 1.142, TEAL)
        m.drum(0, 0, 1.539, 1.819, 1.141, BRIGHT, .39)
        m.drum(0, 0, 1.816, 1.931, .431, GOLD)
        for s in SIDES:
            flange(m, (.945*s, -.077, .434), (1.365*s, -.077, .434), .334, CU)
            m.rod((s*.229, -1.132, .014), (s*.229, -1.132, 1.62), .059, IRON)
        for k in range(5):
            m.rod((-.249, -1.132, .274+k*.295), (.249, -1.132, .274+k*.295), .046, YELLOW)


@icon("steam-turbine", az=-31, el=23)
def steam_turbine(p):
    with Part(p, .033) as m:
        m.rod((-1.136, 0, .793), (1.139, 0, .793), .472, TEAL, .899)
        m.block((0, 0, .169), (2.631, 1.647, .315), IRON)
        for i in range(6):
            x = -1.089+i*.421
            m.rod((x-.063, 0, .793), (x+.067, 0, .793), .565+i*.079, STEEL)
        flange(m, (-1.117, 0, .793), (-1.473, 0, .793), .349, GOLD)
        m.drum(.704, 0, 1.534, 2.016, .319, BONE)
        m.drum(.704, 0, 1.964, 2.084, .379, TEAL)


@icon("heat-exchanger", az=-27, el=24)
def steam_exchanger(p):
    with Part(p, .029) as m:
        m.block((0, 0, .168), (2.373, 1.428, .329), IRON)
        m.block((0, 0, .712), (1.853, 1.189, .792), STEEL)
        m.rod((-1.129, 0, 1.152), (1.193, 0, 1.152), .506, TEAL)
        for x in (-1.073, -.491, .036, .572, 1.11):
            m.rod((x-.063, 0, 1.152), (x+.071, 0, 1.152), .541, GOLD)
        flange(m, (-1.137, 0, 1.152), (-1.366, 0, 1.152), .326, STEEL)
        m.drum(.377, 0, 1.596, 1.974, .214, BONE)
        m.drum(.377, 0, 1.874, 2.065, .289, STEEL)
        for i in range(3):
            m.rod((-.846, -.645, .439+i*.224), (.836, -.645, .439+i*.224), .094, ORANGE)
