"""Launch range. The native pad handles doors, clamps and liftoff."""
from math import sin, cos, pi, tau
from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, BLUE, GLASS,
    SIDES, ROTX, ROTY, Part, assembly, rigid, tube, foot, angles, gauge, flywheel,
)


def bottle(body, x, y, r, h, paint=TEAL, top=BONE, z=.22):
    """Welded pressure vessel with collars, lifting cap and a side sight glass."""
    parent = rigid(body,(x,y,z))
    with Part(parent,.014) as p:
        p.drum(0,0,0,.14*h,r*.88,IRON,r)
        p.drum(0,0,.12*h,.86*h,r,paint)
        p.drum(0,0,.86*h,.956*h,r,paint,r*.67)
        p.drum(0,0,.956*h,.991*h,r*.67,top,r*.41)
        p.drum(0,0,.99*h,1.06*h,r*.40,IRON)
        p.drum(0,0,1.06*h,1.10*h,r*.31,CU,seg=8)
        for t in (.153,.713,.839):
            p.drum(0,0,t*h,t*h+.056,r*1.06,STEEL if t!=.713 else top)
        p.block((0,-r,.449*h),(.13,.068,.39*h),IRON)
        p.block((0,-r-.036,.476*h),(.059,.029,.236*h),BLUE)


def striped(parent, x,y,z,length,wide=.155):
    with Part(parent,.005) as p:
        p.block((x,y,z),(length,wide,.067),SAFFRON)
        for j in range(int(length/.205)):
            p.block((x-length/2+.117+.2*j,y,z+.035),(.083,.99*wide,.014),INK,(0,0,-.466))


def bay(body,motion):
    foot(body,5)
    # A captive rocket segment in cradles, built from separately collared
    # propulsion, skin and guidance sections. The gantry travels above it.
    with Part(body,.023) as p:
        p.block((0,0,.292),(3.63,4.103,.168),IRON)
        for s in SIDES:
            p.block((s*1.617,0,.49),(.336,4.20,.34),TEAL)
            p.block((s*1.617,0,.687),(.215,4.38,.096),STEEL)
            p.block((s*1.617,0,.761),(.092,4.33,.062),BRIGHT)
            p.block((s*2.059,0,.37),(.457,3.684,.158),IRON)
            for t in SIDES:
                p.block((s*1.621,t*2.09,.828),(.426,.211,.365),SAFFRON)
                p.block((s*1.621,t*2.09,1.037),(.29,.131,.076),INK)
                p.block((0,t*.974,.475),(2.361,.451,.256),TEAL)
                p.block((s*.864,t*.974,.777),(.371,.467,.527),STEEL,(0,s*.422,0))
                p.block((s*.921,t*.974,.989),(.105,.506,.153),CU)
        p.rod((0,-1.41,1.05),(0,1.302,1.05),.761,BONE,seg=48)
        p.rod((0,1.304,1.05),(0,1.821,1.05),.76,STEEL,.508,seg=48)
        p.rod((0,1.824,1.05),(0,2.019,1.05),.512,TEAL,.394)
        for t,paint,h in [(-1.511,IRON,.185),(-1.364,CU,.075),(-1.195,TEAL,.206),
                          (-.891,INK,.04),(.476,STEEL,.071),(.819,RED,.268),(1.266,IRON,.111)]:
            p.rod((0,t,1.05),(0,t+h,1.05),.782,paint,seg=48)
        for x,z in [(-.386,1.06),(.386,1.06),(0,1.428)]:
            p.rod((x,-1.545,z),(x,-1.971,z),.18,IRON,.324)
            p.rim((x,-1.995,z),.341,.042,.131,CU,turn=ROTX)
            p.rod((x,-1.979,z),(x,-2.014,z),.277,INK)
    with Part(body,.007) as p:
        for i in range(7):
            a = .38+i*.40
            p.rod((.764*cos(a),-1.321,1.05+.764*sin(a)),(.764*cos(a),1.224,1.05+.764*sin(a)),
                  .017,STEEL,seg=8)
        for s in SIDES:
            for y in (-1.54,-.915,-.273,.37,.992,1.581):
                p.vents(s*2.076,y,.48,.361,6)
            for t in SIDES:
                p.rail((s*2.292,t*.363,.74),(s*2.292,t*1.86,.74))
                p.drum(s*1.249,t*1.669,.32,.75,.112,CU)
                p.drum(s*1.249,t*1.669,.74,.822,.078,BRIGHT,seg=6)
    for s in SIDES:
        tube(body, [(s*2.291,.0,.26),(s*2.18,.24,.54),(s*1.875,.425,.527),
                    (s*1.201,.416,.519),(s*1.175,1.564,.586)],.066)
    striped(body,0,-2.209,.348,2.75)
    gantry = assembly(motion)
    with Part(gantry,.019) as p:
        for s in SIDES:
            p.block((s*1.611,0,.888),(.54,.929,.216),IRON)
            p.block((s*1.604,0,1.12),(.442,.728,.35),TEAL)
            p.beam((s*1.609,0,1.194),(s*1.304,0,2.37),.273,.469,SAFFRON)
            p.block((s*1.34,0,2.311),(.451,.837,.299),IRON)
            p.block((s*1.32,0,2.53),(.559,.752,.179),SAFFRON)
            for t in SIDES:
                p.rod((s*1.631,t*.291,1.19),(s*1.383,t*.291,2.39),.066,BRIGHT)
                p.drum(s*1.34,t*.235,2.61,2.68,.083,BRIGHT,seg=6)
        for y in (-.229,.229):
            p.block((0,y,2.357),(2.77,.193,.207),SAFFRON)
            p.block((0,y,2.484),(2.771,.147,.063),BRIGHT)
        p.rod((-1.301,0,2.293),(1.301,0,2.293),.055,STEEL)
    head = assembly(gantry)
    with Part(head,.026) as p:
        p.block((0,0,2.548),(.586,.789,.188),IRON)
        p.block((0,0,2.717),(.474,.594,.185),TEAL)
        p.vents(0,.021,2.809,.388)
        p.block((0,-.368,2.19),(.249,.196,.534),STEEL)
        p.drum(0,-.392,1.909,2.19,.132,CU,.198)
        p.drum(0,-.392,1.849,1.938,.096,BLUE)
    tube(head,[(.177,.178,2.76),(.369,.193,2.901),(.411,-.419,2.683),(.128,-.412,2.153)],.047,INK)
    def move(f):
        gantry.location.y = 1.27*cos(tau*f)
        head.location.x = .39*sin(tau*f) + .164*sin(2*tau*f)
    return move


def umbilical(body,motion):
    foot(body,3)
    bottle(body,-.728,.135,.424,1.833,TEAL)
    bottle(body,.728,.135,.424,1.833,BONE,RED)
    with Part(body,.016) as p:
        p.block((0,.503,.852),(.442,.418,1.177),IRON)
        p.block((0,-.778,.538),(1.858,.48,.44),TEAL)
        p.block((0,-.739,.791),(1.952,.423,.112),IRON)
        p.block((0,-.444,.588),(.262,.623,.638),STEEL)
        for s in SIDES:
            p.drum(.746*s,-.793,.742,1.251,.169,CU)
            p.drum(.746*s,-.793,1.174,1.279,.205,IRON)
            p.drum(.746*s,-.793,1.271,1.342,.112,GOLD,seg=6)
            p.rod((s*.786,.642,.265),(s*.786,.642,1.26),.082,BRIGHT)
            p.rod((s*.692,-.808,.869),(s*1.069,-.808,.869),.124,STEEL)
    gauge(body,0,.472,1.452,.176)
    for s in SIDES:
        tube(body,[(s*.731,.144,2.202),(s*.519,.187,2.387),
                   (s*.262,.313,2.17),(s*.176,.381,1.247)],.054,CU)
        tube(body,[(s*.859,-.738,.977),(s*1.157,-.743,1.014),(s*1.181,.532,.53),
                   (s*1.046,.822,.243)],.061,STEEL)
    # Two reciprocating pump rods driven in opposition by the front crank.
    wheel = rigid(motion,(0,-.895,.895),ROTX)
    flywheel(wheel,.517,6,SAFFRON)
    rods = []
    for s in SIDES:
        piston = assembly(motion,(s*.73,-.793,.922))
        with Part(piston,.009) as p:
            p.drum(0,0,0,.636,.086,BRIGHT)
            p.drum(0,0,.576,.723,.174,SAFFRON)
            p.drum(0,0,.712,.794,.121,INK,seg=6)
        rods.append(piston)
    def move(f):
        wheel.rotation_euler = (pi/2,tau*f,0)
        for s,p in zip(SIDES,rods):
            p.location.z = .998 + s*.238*cos(tau*f)
    return move


def control(body,motion):
    foot(body,3)
    with Part(body,.025) as p:
        p.block((0,-.277,.635),(2.16,1.65,.839),TEAL)
        p.block((0,-.277,1.103),(2.297,1.757,.118),STEEL)
        p.block((0,-1.118,.685),(2.037,.126,.449),IRON)
        p.drum(-.09,.062,1.16,1.275,.797,IRON)
        p.drum(-.09,.062,1.265,1.376,.631,TEAL)
        p.drum(-.09,.062,1.379,1.494,.464,GOLD)
        for s in SIDES:
            p.drum(s*.874,.829,.251,.938,.173,STEEL)
            p.drum(s*.874,.829,.906,1.056,.21,SAFFRON)
            p.drum(s*.874,.829,1.04,1.486,.059,BRIGHT)
            p.drum(s*.874,.829,1.491,1.588,.069,RED)
            p.block((s*1.138,-.295,.452),(.23,1.13,.347),INK)
    with Part(body,.007) as p:
        p.bolts(-.09,.062,1.30,.707,18,.035)
        p.vents(.836,-.727,1.192,.457)
        p.vents(-.847,-.727,1.192,.451)
        for i in range(-2,3):
            p.block((i*.359,-1.203,.742),(.282,.036,.239),GLASS)
            p.block((i*.359,-1.225,.797),(.204,.021,.042),BLUE)
        p.rail((-.92,-1.124,1.437),(.92,-1.124,1.437),SAFFRON)
    for s in SIDES:
        tube(body,[(s*.876,.835,.865),(s*1.042,.637,1.067),
                    (s*1.211,-.374,.854),(s*1.132,-.683,.565)],.047,CU)
    # A segmented parabolic dish pans on a yaw ring. Three real struts carry
    # the receiver through the sweep; edge-on it reads as a narrow crescent.
    pan = rigid(motion,(-.09,.062,1.46))
    with Part(pan,.014) as p:
        p.drum(0,0,0,.346,.291,IRON)
        p.block((0,0,.261),(1.075,.294,.22),TEAL)
        for s in SIDES:
            p.rod((s*.464,0,.226),(s*.35,.02,.78),.096,SAFFRON)
    dish = assembly(pan,(0,0,.788),turn=(.993,0,0))
    with Part(dish,.007) as p:
        p.drum(0,0,-.13,.018,.289,TEAL,.415)
        for i in range(7):
            r0,r1 = .152*i,.152*(i+1)
            z0,z1 = .296*r0*r0,.296*r1*r1
            p.drum(0,0,z0,z1,r0+.001,BONE,r1,seg=40)
        p.rim((0,0,.342),1.076,.06,.09,STEEL)
        for a in angles(10):
            x,y = cos(a),sin(a)
            p.rod((.14*x,.14*y,-.114),(x,y,.334),.052,TEAL)
            p.rod((.639*x,.639*y,.125),(x,y,.339),.018,STEEL,seg=10)
        for a in angles(3):
            p.rod((.9*cos(a),.9*sin(a),.249),(0,0,1.051),.029,IRON)
        p.drum(0,0,.965,1.187,.124,SAFFRON)
        p.drum(0,0,1.18,1.298,.092,BLUE)
    def move(f):
        pan.rotation_euler.z = tau*f
    return move


def apron(body, motion):
    # The launch well is deliberately open. The engine owns the shutter,
    # rising rocket, hold-down clamps, steam, engine plume and their timing.
    # Three paired pipes converge exactly on E/W/S fluid-box centers.
    for j in (1,2,3):
        rail = assembly(body, turn=(0,0,-j*pi/2))
        with Part(rail,.018) as p:
            p.block((0,3.942,.14),(2.84,.729,.204),IRON)
            p.block((0,4.137,.255),(1.048,.512,.185),TEAL)
            p.rod((0,3.387,.266),(0,4.486,.266),.224,STEEL)
            for y in (3.663,4.023,4.278):
                p.rod((0,y,.266),(0,y+.098,.266),.269,SAFFRON)
            for s in SIDES:
                p.block((s*1.274,3.947,.379),(.636,.831,.384),TEAL)
                p.vents(1.278*s,3.928,.577,.433,7)
                p.block((s*.826,4.213,.317),(.142,.24,.29),STEEL)
                p.rod((s*.341,4.082,.403),(s*1.137,4.082,.403),.077,CU)
                p.rod((s*.341,3.901,.403),(s*1.137,3.901,.403),.077,BRIGHT)
        for s in SIDES:
            tube(rail,[(s*1.353,3.81,.49),(s*1.77,3.792,.36),
                       (s*2.295,3.606,.378),(s*2.644,3.201,.291)],.087)
    for s in SIDES:
        corner = assembly(body,(s*3.337,-3.331,0))
        with Part(corner,.028) as p:
            p.block((0,0,.22),(1.774,1.738,.312),IRON)
            p.block((0,0,.421),(1.624,1.589,.187),TEAL)
            p.block((0,.12,.89),(1.46,1.161,.842),INK)
            p.block((0,.141,1.293),(1.456,1.176,.167),TEAL)
            p.block((0,-.518,.874),(1.31,.241,.42),IRON)
            for n in (-1,0,1):
                p.block((n*.369,-.67,.952),(.307,.073,.211),GLASS)
                p.block((n*.369,-.716,.969),(.222,.029,.053),BLUE)
            p.vents(.324*s,.077,1.399,.492,9)
            p.drum(-s*.353,.129,1.38,1.553,.29,SAFFRON)
            p.drum(-s*.353,.129,1.554,1.601,.211,STEEL)
            p.drum(-s*.353,.129,1.603,1.746,.118,RED)
        striped(corner,0,-.757,.514,1.436)
        tower = assembly(body,(s*3.491,3.037,.018))
        with Part(tower,.018) as p:
            p.block((0,0,.166),(1.447,1.934,.279),IRON)
            p.block((0,0,.324),(1.364,1.751,.166),TEAL)
            p.rail((s*.691,-.844,.656),(s*.691,.844,.656))
        bottle(tower,-s*.301,.169,.337,2.165,TEAL,SAFFRON,z=.442)
        bottle(tower,s*.35,-.061,.249,1.74,BONE,RED,z=.442)
        tube(tower,[(-s*.301,.169,2.811),(-s*.291,-.29,2.888),
                    (s*.315,-.331,2.615),(s*.351,-.06,2.367)],.059,CU)
        for j in SIDES:
            tube(body,[(s*3.341,2.57,.514),(s*3.577,2.004,.379),(s*3.891,.943,.368),
                       (s*3.937,.431,.31)],.068,CU if j==1 else STEEL).location.x = j*.104
    # The preview icon includes a raised vehicle. In game the native launch
    # sequence moves the rocket, and only the fixed perimeter goes in the base.
    with Part(motion,.035) as p:
        p.drum(0,0,.11,.289,3.24,IRON)
        p.rim((0,0,.312),3.13,.31,.16,SAFFRON)
        p.drum(0,0,.271,.315,2.761,INK)
        p.drum(0,-1.11,.933,5.77,1.057,BONE)
        p.drum(0,-1.11,5.77,6.317,1.059,TEAL)
        p.drum(0,-1.11,6.312,8.595,1.056,RED,.066)
        for s in SIDES:
            p.drum(s*1.27,-1.094,.716,3.59,.436,TEAL)
            p.drum(s*1.27,-1.094,3.59,4.621,.44,SAFFRON,.044)
    return lambda f: None
