"""Heat, materials, fluids and cryogenics. Working media are exposed."""
from math import sin, cos, pi
from industry_kit import (
    icon, Part, mount, angles, axle, flange, wheel, gauge, chimney, tube, iris,
    polygon, vessel, ball, SIDES, ROTX, ROTY, IRON, INK, STEEL, BRIGHT, BONE,
    GOLD, CU, SAFFRON, RED, STONE, TEAL, RUBY, SKY, GREEN, JADE, YELLOW,
    ORANGE, NAVY, BLUE, HOT, GLASS, ICE, EMBER, LIME, PURPLE
)


def flame(p, xyz, scale=1):
    root = mount(p, xyz, scale)
    with Part(root, .026) as m:
        polygon(m, [(-.37, .20), (-.24, 0), (.24, 0), (.4, .28),
                    (.33, .67), (.165, .49), (-.047, 1.15), (-.16, .55),
                    (-.29, .75)], .22, EMBER, front=-.135)
        polygon(m, [(-.21, .06), (.04, .002), (.22, .144),
                    (-.013, .678), (-.077, .27)], .091, HOT, front=-.202)


def grate(p, xyz, scale=1):
    grating = mount(p, xyz, scale)
    with Part(grating, .035) as m:
        m.block((0, 0, 0), (1.51, .234, 1.085), CU)
        m.block((0, -.121, 0), (1.28, .133, .85), INK)
        m.block((0, -.20, -.19), (1.16, .046, .37), EMBER)
    flame(grating, (0, -.21, -.358), .73)
    with Part(grating, .014) as m:
        for i in (-2, -1, 1, 2):
            m.block((i*.245, -.333, 0), (.093, .129, .916), IRON)


@icon("er-firebox", az=26, el=21)
def firebox(p):
    chimney(p, .389, .25, 1.23, 1.205, .295)
    with Part(p, .048) as m:
        m.block((0, 0, .744), (1.756, 1.27, 1.38), IRON)
        m.block((0, 0, 1.407), (1.83, 1.364, .187), STEEL)
        m.block((0, 0, .12), (1.906, 1.39, .24), STEEL)
        m.block((0, 0, 1.25), (1.843, 1.331, .117), ORANGE)
        for s in SIDES:
            flange(m, (.75*s, .028, .673), (1.202*s, .028, .673), .414, CU)
        m.vents(-.343, -.094, 1.522, .641, 6)
    grate(p, (0, -.645, .756))


@icon("er-heat-pipe", az=32, el=50)
def heat_pipe(p):
    # A copper, finned four-way conductor. Unlike the shaft it has no splines.
    with Part(p, .026) as m:
        for x, y in ((1, 0), (0, 1), (-1, 0), (0, -1)):
            m.rod((0, 0, 0), (x*1.30, y*1.30, 0), .315, CU)
            m.rod((x*.589, y*.589, 0), (x*.852, y*.852, 0), .318, ORANGE)
            m.rod((x*.852, y*.852, 0), (x*.991, y*.991, 0), .439, IRON)
            flange(m, (x*1.07, y*1.07, 0), (x*1.26, y*1.26, 0), .408, GOLD)
        m.drum(0, 0, -.448, .41, .618, CU, seg=8)
        m.rim((0, 0, .416), .597, .152, .162, STEEL, segments=8)
        m.drum(0, 0, .42, .458, .446, EMBER, seg=8)
        m.drum(0, 0, .46, .511, .263, GOLD, seg=6)


@icon("er-underground-heat-pipe", az=33, el=29)
def underground_heat(p):
    with Part(p, .03) as m:
        m.block((0, .235, .115), (1.656, 1.689, .23), STEEL)
        m.block((0, .235, .241), (1.38, 1.41, .074), INK)
        m.drum(0, .23, .219, .409, .703, ORANGE)
        m.drum(0, .23, .402, .526, .663, IRON)
        m.drum(0, .23, .526, 1.104, .487, CU)
        m.rod((0, .23, .933), (0, -.79, .933), .485, CU)
        flange(m, (0, -.655, .933), (0, -.97, .933), .61, GOLD)
        for s in SIDES:
            m.drum(s*.684, -.466, .216, .331, .10, GOLD, seg=6)
        ball(m, (0, .23, .933), .477, CU)
    tube(p, [(.465, .304, .467), (.489, .322, 1.367),
             (.463, -.381, 1.37), (.383, -.575, 1.203)], .065, STEEL)


def crucible(p, xyz, scale=1, tilt=0, paint=IRON):
    pot = mount(p, xyz, scale, (0, tilt, 0))
    with Part(pot, .025) as m:
        m.drum(0, 0, .04, 1.302, .568, paint, .871, seg=16)
        for h, r, mat in ((.212, .681, CU), (.85, .822, STEEL), (1.29, .926, GOLD)):
            m.rim((0, 0, h), r, .131, .155, mat, segments=16)
        m.drum(0, 0, 1.305, 1.315, .777, EMBER)
        m.drum(-.112, .058, 1.315, 1.331, .54, HOT)
        for s in SIDES:
            m.rod((0, s*.613, .71), (0, s*.964, .71), .184, GOLD)
        axle(m, (0, -.883, .71), .231)
        m.block((.794, 0, 1.298), (.477, .448, .157), STEEL)
        m.block((.799, 0, 1.389), (.455, .278, .039), EMBER)


@icon("er-basic-smelter", az=-29, el=35)
def smelter(p):
    crucible(p, (-.14, 0, .146), paint=STONE)
    with Part(p, .036) as m:
        m.drum(-.14, 0, .039, .31, .801, IRON, .716, seg=12)
        for s in SIDES:
            m.block((-.14, s*.92, .428), (.422, .317, .845), IRON)
            m.block((-.14, s*.92, .428), (.456, .346, .18), ORANGE)
            m.block((-.14, s*.92, .117), (.657, .482, .232), STEEL)
        m.block((.971, 0, .194), (.713, .807, .237), INK)
        m.block((.971, 0, .34), (.57, .642, .087), EMBER)
    tube(p, [(.839, 0, 1.53), (.938, 0, 1.36), (.959, 0, .394)], .086, HOT)


@icon("er-combustion-chamber", az=-23, el=27)
def chamber(p):
    for s in SIDES:
        x = s*.644
        vessel(p, (x, .045, .074), .567, 1.876, RED, rims=STEEL, cap=IRON)
        chimney(p, x, .045, 1.965, .737, .242)
        grate(p, (x, -.52, .734), .689)
    tube(p, [(-.73, -.44, 1.56), (-.6, -.686, 1.669),
             (.599, -.686, 1.669), (.726, -.424, 1.56)], .122, GOLD)
    gauge(p, (0, -.728, 1.63), .385)


@icon("er-central-smelter", az=24, el=29)
def central_smelter(p):
    crucible(p, (-1.077, .071, .81), .949, tilt=.66, paint=TEAL)
    with Part(p, .038) as m:
        m.block((0, .365, .188), (2.881, 1.44, .37), IRON)
        m.block((.637, 0, .607), (1.311, 1.563, .727), STONE)
        m.block((.637, 0, .955), (1.421, 1.67, .145), CU)
        m.block((.637, 0, 1.04), (1.146, 1.403, .076), EMBER)
        m.block((.637, -.507, 1.089), (.375, 1.074, .056), HOT)
        for s in SIDES:
            m.block((-.768, s*.811, .79), (.296, .253, 1.462), SAFFRON)
            axle(m, (-.768, s*.847, 1.207), .238)
    tube(p, [(.473, 0, 1.264), (.52, 0, 1.214), (.539, 0, 1.058)], .122, HOT)
    chimney(p, 1.129, .831, .749, 1.257, .245)


@icon("er-heat-boiler", az=-28, el=26)
def boiler(p):
    with Part(p, .034) as m:
        m.rod((-1.212, 0, .775), (1.212, 0, .775), .701, CU)
        for x in (-1.113, -.276, .799):
            m.rod((x-.083, 0, .775), (x+.084, 0, .775), .763, IRON)
        flange(m, (-1.14, 0, .775), (-1.334, 0, .775), .722, GOLD)
        m.drum(.571, 0, 1.253, 1.844, .247, BRIGHT)
        m.drum(.571, 0, 1.79, 1.968, .315, SKY)
        m.drum(-.641, 0, 1.273, 1.97, .103, STEEL)
        for s in SIDES:
            m.block((s*.791, 0, .151), (.36, 1.494, .291), IRON)
    gauge(p, (-.589, -.119, 1.751), .425)
    tube(p, [(.13, -.62, .823), (.237, -.865, .571),
             (1.39, -.809, .571), (1.32, -.04, .636)], .125, SKY)


@icon("er-thermal-accumulator", az=32, el=28)
def heat_bank(p):
    with Part(p, .027) as m:
        for j in range(4):
            m.block((0, 0, j*.473+.219), (1.589, 1.372, .399), RED if j % 2 else ORANGE)
            m.block((0, 0, j*.473+.443), (1.456, 1.322, .081), EMBER)
        for s in SIDES:
            m.block((0, 0, .918+s*.913), (1.762, 1.562, .195), IRON)
            m.block((s*.533, 0, .918), (.16, 1.612, 2.087), STEEL)
            m.drum(s*.536, -.493, 1.923, 2.048, .124, GOLD, seg=6)
        m.drum(0, 0, 1.925, 2.069, .323, CU)
        m.drum(0, 0, 2.065, 2.1, .201, INK)


@icon("er-waste-heat-recoverer", az=-27, el=25)
def recovery(p):
    with Part(p, .027) as m:
        m.drum(0, .273, .061, 1.874, .619, IRON)
        m.drum(0, .273, 1.86, 2.304, .61, STEEL, .863)
        m.drum(0, .273, 2.295, 2.313, .726, INK)
        m.rim((0, .273, 2.286), .92, .119, .106, GOLD)
        m.drum(0, .273, .065, .244, .806, STEEL)
    tube(p, [(.69*cos(a), .273+.69*sin(a), .28+.068*a)
             for a in [i*.299 for i in range(78)]], .122, ORANGE)
    with Part(p, .021) as m:
        flange(m, (-.678, .295, .37), (-1.204, .295, .37), .325, CU)


@icon("er-fission-reactor", az=-28, el=33)
def reactor(p):
    with Part(p, .025) as m:
        m.drum(0, 0, 0, 1.49, 1.023, BONE, .873, seg=12)
        for z, r in ((.142, 1.089), (.576, 1.066), (1.413, .989)):
            m.drum(0, 0, z-.096, z+.096, r, IRON, seg=12)
        m.drum(0, 0, 1.494, 1.571, .893, INK)
        for a in angles(6):
            x, y = .516*cos(a), .516*sin(a)
            m.drum(x, y, 1.536, 2.13, .16, LIME)
            m.drum(x, y, 2.025, 2.167, .195, STEEL, seg=8)
            m.drum(x, y, 2.163, 2.2, .117, GREEN)
        m.drum(0, 0, 1.56, 2.342, .244, GOLD, seg=8)
        m.drum(0, 0, 2.34, 2.476, .194, LIME)
        for s in SIDES:
            flange(m, (.935*s, 0, .664), (1.304*s, 0, .664), .296, CU)
    tube(p, [(-.701, -.64, 1.19), (-.642, -.925, .874),
             (.642, -.925, .874), (.701, -.64, 1.19)], .108, GREEN)


@icon("er-geothermal-well", az=-28, el=28)
def geothermal(p):
    with Part(p, .035) as m:
        m.drum(0, 0, 0, .298, 1.106, STONE, .97, seg=8)
        m.drum(0, 0, .281, .392, .826, EMBER)
        m.drum(0, 0, .383, .62, .654, IRON)
        m.drum(0, 0, .59, 1.917, .352, RED)
        for h in (.767, 1.511, 1.944):
            m.drum(0, 0, h-.083, h+.098, .473, GOLD)
        flange(m, (-.185, 0, 1.152), (-1.026, 0, 1.152), .316, BRIGHT)
        m.rod((.176, 0, 1.18), (.821, 0, 1.18), .202, CU)
        m.drum(0, 0, 2.024, 2.303, .109, BRIGHT)
    wheel(p, (0, 0, 2.301), .642, RUBY, turn=(0, 0, 0))
    gauge(p, (.779, -.314, 1.2), .326)


@icon("er-solid-incinerator", az=-25, el=29)
def incinerator(p):
    with Part(p, .048) as m:
        m.block((0, 0, .641), (1.539, 1.237, 1.251), STEEL)
        m.block((0, -.233, 1.243), (1.652, 1.862, .224), SAFFRON)
        m.block((0, -.236, 1.356), (1.368, 1.54, .051), INK)
        m.block((0, .48, 1.78), (1.67, .227, 1.22), IRON, (-.21, 0, 0))
    flame(p, (0, -.37, 1.373), 1.221)
    grate(p, (0, -.61, .617), .749)
    chimney(p, -.899, .443, .381, 1.809, .223)


@icon("er-blast-furnace", az=-27, el=20)
def blast_furnace(p):
    # Refractory taper, ring of tuyeres and over-the-top hot blast manifold.
    with Part(p, .027) as m:
        m.drum(0, 0, .048, .82, .687, IRON, .931)
        m.drum(0, 0, .808, 2.546, .931, RED, .498, seg=16)
        m.drum(0, 0, 2.539, 2.946, .494, STEEL, .454)
        for h, r in ((.29, .85), (.84, 1.), (1.834, .789), (2.487, .601), (2.954, .574)):
            m.drum(0, 0, h-.084, h+.074, r, IRON)
            m.drum(0, 0, h+.073, h+.123, r-.017, GOLD)
        m.rim((0, 0, 1.111), 1.068, .162, .178, ORANGE)
        for a in angles(9):
            m.rod((.824*cos(a), .824*sin(a), .498),
                  (.979*cos(a), .979*sin(a), 1.09), .092, BRIGHT)
        m.block((0, -.958, .263), (.632, 1.003, .264), CU)
        m.block((0, -.958, .399), (.374, 1.034, .055), HOT)
    tube(p, [(-.88, 0, .469), (-1.213, 0, .753), (-1.211, 0, 2.513),
             (-.937, 0, 2.764), (-.349, 0, 2.764)], .161, CU)


@icon("er-molten-pool", az=24, el=42)
def bath(p):
    with Part(p, .037) as m:
        m.drum(0, 0, 0, .942, .981, STONE, 1.139, seg=8)
        m.rim((0, 0, .94), 1.28, .237, .202, IRON, segments=8)
        m.drum(0, 0, .939, .971, 1.079, EMBER, seg=8)
        m.drum(.059, -.062, .97, .983, .777, HOT, seg=8)
        for a in angles(8):
            m.block((1.044*cos(a), 1.044*sin(a), .52), (.186, .258, .891), CU, (0, 0, a))
        m.block((.211, -1.097, .682), (.554, .938, .328), STEEL)
        m.block((.211, -1.238, .896), (.271, .698, .097), EMBER)
        for x, y, r in ((-.46, .118, .139), (.07, .283, .092), (.312, .02, .162)):
            ball(m, (x, y, .978), r, EMBER, (1, 1, .48))


@icon("er-casting-machine", az=17, el=29)
def casting(p):
    with Part(p, .033) as m:
        m.block((-.822, .257, 1.13), (.349, .444, 2.216), TEAL)
        m.block((-.018, .257, 2.118), (2.083, .654, .312), SAFFRON)
        m.block((.198, .254, 1.793), (.764, .77, .403), IRON)
        m.drum(.198, .232, 1.347, 1.653, .129, CU, .35)
        m.drum(.198, .232, .441, 1.357, .078, HOT)
        m.block((.198, -.151, .237), (1.75, 1.33, .431), IRON)
        for s in SIDES:
            m.block((.198+s*.553, -.151, .508), (.513, 1.28, .423), STEEL)
            m.block((.198+s*.553, -.151, .723), (.181, 1.26, .109), TEAL)
        m.block((.198, -.216, .475), (.475, 1.09, .088), EMBER)
        m.block((.198, -.79, .544), (.477, .602, .22), ORANGE)
        axle(m, (-.825, -.073, 2.13), .193)


@icon("er-rolling-mill", az=31, el=27)
def rolling(p):
    with Part(p, .039) as m:
        for s in SIDES:
            m.block((s*1.025, .04, .902), (.383, .937, 1.805), TEAL)
            m.block((s*1.026, .04, 1.864), (.55, 1.007, .226), SAFFRON)
            m.drum(s*1.021, 0, 1.944, 2.133, .166, BRIGHT, seg=6)
        for h in (.501, 1.344):
            m.rod((-1.289, 0, h), (1.286, 0, h), .217, IRON)
            m.rod((-.831, 0, h), (.831, 0, h), .381, BRIGHT)
            axle(m, (1.054, -.434, h), .158)
        m.block((0, -.537, .924), (1.119, 1.628, .104), ORANGE)
        m.block((0, -1.453, .886), (1.119, .34, .108), EMBER, (.219, 0, 0))


@icon("er-scrap-recycler", az=-18, el=34)
def recycler(p):
    with Part(p, .032) as m:
        m.drum(0, 0, 0, .916, .78, TEAL, .982, seg=10)
        m.drum(0, 0, .886, 1.197, .971, GREEN, 1.189, seg=10)
        m.drum(0, 0, 1.189, 1.208, 1.036, INK, seg=10)
        m.rim((0, 0, 1.176), 1.21, .147, .183, GREEN, segments=10)
        for a in angles(8):
            m.block((.887*cos(a), .887*sin(a), .449), (.201, .261, .681), IRON, (0, 0, a))
        for s in SIDES:
            m.block((s*.262, -.497, 1.378), (.43, .34, .682), STEEL, (.46, -.52*s, .196))
    wheel(p, (.216, .176, 1.553), .56, CU, teeth=9, turn=(.824, -.357, 0))


@icon("er-distillation-stage", az=25, el=23)
def column(p):
    vessel(p, (0, 0, .063), .58, 2.964, TEAL, rims=GOLD)
    with Part(p, .025) as m:
        for i in range(4):
            z = .51+.638*i
            m.drum(0, 0, z, z+.174, .721, BRIGHT)
            m.rod((0, -.512, z+.348), (0, -.629, z+.348), .155, IRON)
            m.rod((0, -.627, z+.348), (0, -.664, z+.348), .109, BLUE)
        m.drum(0, 0, 0, .32, .85, IRON, .64)
    for s in SIDES:
        tube(p, [(.483*s, 0, .36), (.934*s, 0, .574), (.934*s, 0, 2.41+s*.371),
                 (.47*s, 0, 2.766+s*.371)], .124, CU)


@icon("er-reflux-condenser", az=-28, el=23, roll=-23)
def condenser(p):
    with Part(p, .023) as m:
        m.rod((-1.002, 0, 0), (1.007, 0, 0), .497, ICE)
        for s in SIDES:
            m.rod((s*.823, 0, 0), (s*1.079, 0, 0), .614, NAVY)
            flange(m, (s*1.03, 0, 0), (s*1.348, 0, 0), .304, GOLD)
            m.drum(s*.922, 0, .426*s, 1.12*s, .148, STEEL)
            m.drum(s*.922, 0, .964*s, 1.12*s, .235, SKY)
    tube(p, [(-.782+.046*a, .534*cos(a), .534*sin(a))
             for a in [i*.339 for i in range(101)]], .079, CU)


@icon("er-flare-stack", az=26, el=13)
def flare(p):
    with Part(p, .028) as m:
        m.drum(0, 0, .08, 1.83, .247, IRON)
        m.drum(0, 0, 1.716, 2.191, .289, CU, .486)
        m.drum(0, 0, 2.158, 2.302, .514, IRON)
        for s in SIDES:
            m.beam((s*.68, 0, 0), (s*.144, .036, 1.703), .159, .174, RED)
            m.block((s*.68, 0, .069), (.391, .713, .159), STEEL)
        for i in range(3):
            m.drum(0, 0, .363+i*.512, .594+i*.512, .276, BONE)
    flame(p, (0, 0, 2.238), 1.414)


@icon("er-bioreactor", az=28, el=25)
def bio(p):
    vessel(p, (0, 0, .083), .837, 1.726, GREEN, rims=STEEL, cap=BONE)
    with Part(p, .025) as m:
        for a in angles(4, .787):
            x, y = .896*cos(a), .896*sin(a)
            m.drum(x, y, .055, 1.925, .101, IRON)
            m.drum(x, y, 1.767, 2.027, .132, GOLD, seg=6)
        for x, z, r in ((-.321, .785, .168), (-.09, .556, .099),
                        (.071, 1.014, .216), (.292, 1.326, .133)):
            ball(m, (x, -.779, z), r, LIME)
        m.drum(0, 0, 1.994, 2.44, .232, TEAL)
        m.drum(0, 0, 2.392, 2.523, .298, GOLD)
    tube(p, [(.568, 0, 1.834), (1.142, 0, 1.775), (1.142, 0, .603), (.78, 0, .42)], .152, CU)


@icon("er-heat-exchanger", az=26, el=30)
def exchanger(p):
    with Part(p, .027) as m:
        for i in range(6):
            m.block((0, 0, .163+i*.264), (1.875, 1.171, .188), STEEL)
        for s in SIDES:
            y, c = .412*s, ORANGE if s == -1 else SKY
            m.rod((-1.257, y, 1.682), (1.263, y, 1.682), .216, c)
            m.rod((-1.257, y, .50), (1.263, y, .50), .216, c)
            flange(m, (.718*s, -.313, .366), (.718*s, -.936, .366), .242, GOLD)
    for s in SIDES:
        y, c = .412*s, ORANGE if s == -1 else SKY
        tube(p, [(1.162*s, y, 1.682), (1.43*s, y, 1.471),
                 (1.43*s, y, .7), (1.162*s, y, .5)], .223, c)


@icon("er-heat-pump", az=-26, el=27)
def heat_pump(p):
    with Part(p, .03) as m:
        m.block((0, 0, .132), (2.46, 1.211, .26), IRON)
        m.rod((-.479, .58, .874), (-.479, -.452, .874), .731, SKY)
        m.rim((-.479, -.475, .874), .674, .186, .203, BONE, turn=ROTX)
        axle(m, (-.479, -.501, .874), .392)
    vessel(p, (.703, 0, .234), .431, 1.454, ICE)
    tube(p, [(-.495, .137, 1.408), (-.467, .107, 1.95),
             (.715, 0, 1.984), (.713, 0, 1.693)], .125, CU)
    tube(p, [(-.019, -.306, .611), (.365, -.663, .621), (.728, -.411, .784)], .121, ORANGE)


@icon("er-cooling-tower", az=25, el=26)
def tower(p):
    with Part(p, .025) as m:
        profile = [(0, 1.24), (.381, 1.136), (.78, .974), (1.42, .768),
                   (1.73, .726), (2.047, .721), (2.518, .837)]
        for i, ((z, r), (h, u)) in enumerate(zip(profile, profile[1:])):
            m.drum(0, 0, z, h, r, (IRON, ICE, BONE, SKY, BONE, ICE)[i], u, seg=32)
        m.drum(0, 0, 2.517, 2.544, .819, INK)
        m.rim((0, 0, 2.579), .904, .174, .162, BRIGHT)
        for a in angles(12):
            m.rod((1.17*cos(a), 1.17*sin(a), .154), (1.079*cos(a), 1.079*sin(a), .611),
                  .124, STEEL, seg=8)
        m.drum(0, 0, 0, .124, 1.294, SKY)


@icon("er-effluent-evaporator", az=-28, el=37)
def evaporator(p):
    with Part(p, .027) as m:
        m.block((0, 0, .316), (2.532, 1.923, .625), STEEL)
        m.block((0, 0, .638), (2.319, 1.683, .142), TEAL)
        for x in (-.733, -.381, -.017, .338, .691):
            m.block((x, -.169, .776), (.218, 1.289, .153), LIME)
        m.block((0, .533, .937), (2.028, .306, .312), CU)
        m.block((0, -.937, .325), (1.624, .087, .236), YELLOW)
    for s in SIDES:
        chimney(p, s*.923, .598, .72, 1.296, .228, BONE)


@icon("er-fusion-reactor", az=26, el=42)
def fusion(p):
    with Part(p, .024) as m:
        m.rim((0, 0, .36), 1.498, .762, .523, NAVY)
        m.rim((0, 0, .624), 1.437, .649, .119, PURPLE)
        m.rim((0, 0, .696), 1.213, .249, .107, BLUE)
        for a in angles(10):
            m.rim((1.11*cos(a), 1.11*sin(a), .472), .527, .147, .231,
                  CU, segments=10, turn=(pi/2, 0, a))
            m.block((1.477*cos(a), 1.477*sin(a), .225), (.389, .32, .36), STEEL, (0, 0, a))
        m.drum(0, 0, .125, 1.278, .356, IRON)
        m.drum(0, 0, 1.267, 1.414, .461, GOLD)
        m.drum(0, 0, 1.409, 1.452, .318, BLUE)
