"""Purpose-built silhouettes for the pairs that shared a housing in the first pass."""
from math import cos, sin, pi, tau, atan2, sqrt
from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, OAK, BLUE, GLASS,
    SIDES, ROTX, ROTY, Part, assembly, rigid, tube, foot, angles, gauge, flywheel, cog,
)
from works_power import vane


def generator(body,motion):
    # High voltage gantry behind three ceramic bushings. The exposed horizontal
    # armature turns inside a split stator. No external cooling fan on this side.
    foot(body,3,narrow=True)
    with Part(body,.023) as p:
        p.block((0,.738,.451),(2.22,.692,.502),IRON)
        p.block((0,.703,.846),(2.203,.611,.322),TEAL)
        p.block((0,-.977,.282),(2.171,.229,.227),SAFFRON)
        for s in SIDES:
            p.block((s*1.002,-.351,.633),(.325,.885,.95),TEAL)
            p.rod((s*.823,-.338,.862),(s*1.209,-.338,.862),.322,IRON)
            p.rod((s*.857,-.338,.862),(s*.972,-.338,.862),.507,STEEL)
        for s in (-1,0,1):
            x=s*.676
            p.drum(x,.716,.982,1.228,.281,IRON)
            p.drum(x,.716,1.222,1.9,.118,BONE)
            for i in range(4):
                p.drum(x,.716,1.248+i*.159,1.348+i*.159,.229,BONE,.152)
            p.drum(x,.716,1.851,2.044,.13,CU,seg=8)
            p.drum(x,.716,2.034,2.114,.085,GOLD,seg=6)
    for s in SIDES:
        tube(body,[(s*.676,.716,1.999),(s*1.103,.793,2.019),
                   (s*1.264,.318,1.121),(s*1.144,-.218,.722)],.065,CU)
        tube(body,[(s*.362,-.893,.353),(s*.35,-1.046,.558),(s*1.117,-1.027,.597),
                   (s*1.158,-.667,.703)],.065,CU)
    with Part(body,.007) as p:
        p.rod((-.96,.974,1.336),(.96,.974,1.336),.044,CU)
        for s in SIDES:
            p.vents(s*1.001,-.353,1.132,.326,6)
            p.rod((s*.627,-.336,.862),(s*.735,-.336,.862),.656,TEAL)
            p.rod((s*.697,-.336,.862),(s*.764,-.336,.862),.677,BRIGHT)
    armature=rigid(motion,(0,-.335,.869))
    with Part(armature,.009) as p:
        p.rod((-.936,0,0),(.936,0,0),.283,STEEL)
        p.rod((-.657,0,0),(.657,0,0),.504,INK)
        for i,a in enumerate(angles(12)):
            p.block((0,.524*cos(a),.524*sin(a)),(1.362,.09,.186),
                    GOLD if i%4==0 else CU,(a,0,0))
            for s in SIDES:
                p.block((s*.431,.577*cos(a),.577*sin(a)),(.098,.063,.198),
                        BONE if i%4==0 else STEEL,(a,0,0))
    def move(f):
        armature.rotation_euler.x=tau*f/3
    return move


def motor(body,motion):
    # Low, wide finned case and square terminal box. A large shrouded fan
    # rotates on the front. The working shaft exits the side bearings.
    foot(body,3,narrow=True)
    with Part(body,.021) as p:
        p.rod((0,-.675,.891),(0,.787,.891),.783,TEAL)
        for y in (-.53,-.341,-.166,.026,.219,.423,.623):
            p.rod((0,y,.891),(0,y+.064,.891),.883,TEAL)
        p.rod((0,.751,.891),(0,.914,.891),.813,IRON,.652)
        for s in SIDES:
            p.rod((0,0,.33),(s*1.029,0,.33),.213,STEEL)
            p.block((s*.896,0,.284),(.362,1.652,.272),TEAL)
            p.block((s*.887,-.511,.486),(.332,.421,.136),SAFFRON)
            p.drum(s*.887,-.511,.551,.63,.092,BRIGHT,seg=6)
        p.block((.437,.171,1.689),(.762,.761,.407),INK)
        p.block((.437,.171,1.932),(.782,.772,.108),SAFFRON)
        p.block((.437,.171,2.006),(.442,.359,.044),IRON)
        for x in (.242,.628):
            p.drum(x,.193,2.021,2.108,.091,BONE)
            p.drum(x,.193,2.108,2.164,.054,BRIGHT)
    for i in range(2):
        tube(body,[(.779,.246-.191*i,1.717),(1.157,.315-.23*i,1.554),
                   (1.17,.23-.227*i,.598),(.877,-.067,.34)],.057,INK if i else CU)
    casing=rigid(body,(0,-.755,1.008),(.985,0,0))
    with Part(casing,.014) as p:
        p.drum(0,0,-.272,.02,.885,INK)
        p.rim((0,0,.161),.924,.155,.343,TEAL)
        p.rim((0,0,.358),.894,.101,.092,STEEL)
        p.bolts(0,0,.41,.844,12,.043,GOLD)
    blades=assembly(rigid(motion,(0,-.755,1.008),(.985,0,0)),(0,0,.189))
    vane(blades,.741,6,SAFFRON)
    def move(f):
        blades.rotation_euler.z=f*tau/3
    return move


def combustion(body,motion):
    # Red twin-cylinder engine. The tall soot-dark exhausts and V are
    # visible even when it has no fuel and both pistons are parked.
    foot(body,3)
    with Part(body,.022) as p:
        p.block((0,-.36,.475),(1.837,1.146,.356),IRON)
        p.block((0,-.316,.711),(1.69,.803,.374),RED)
        p.block((0,.598,.516),(1.421,.776,.583),TEAL)
        p.rod((-.947,-.633,.79),(.947,-.633,.79),.127,STEEL)
        for s in SIDES:
            p.drum(s*.926,.619,.354,2.317,.121,IRON)
            p.drum(s*.926,.619,.958,1.781,.198,STEEL)
            for z in (.967,1.698,2.156):
                p.drum(s*.926,.619,z,z+.077,.213 if z<2 else .156,CU)
            p.rim((s*.926,.619,2.334),.189,.072,.12,STEEL)
            p.drum(s*.926,.619,2.301,2.328,.121,INK)
            p.block((s*.961,-.697,.499),(.373,.477,.433),TEAL)
    for s in SIDES:
        tube(body,[(s*.993,.638,.801),(s*1.183,.477,.841),(s*1.143,-.113,1.172),
                   (s*.771,-.146,1.311)],.074,CU)
    gauge(body,0,.581,.867,.175)
    groups=[]
    for s in SIDES:
        origin = (.533*s,-.186,.907)
        tilt=(.103,s*.401,0)
        block=rigid(body,origin,tilt)
        with Part(block,.012) as p:
            p.drum(0,0,-.247,.755,.317,IRON)
            for i in range(6):
                z=.071+i*.125
                p.drum(0,0,z,z+.076,.401,RED)
            p.drum(0,0,.741,.876,.351,STEEL,seg=8)
            p.drum(0,0,.875,1.049,.28,RED,seg=8)
            p.drum(0,0,1.047,1.177,.128,BONE,seg=6)
            p.rod((0,-.363,-.334),(0,-.363,.851),.076,BRIGHT)
            p.block((0,-.374,.694),(.291,.163,.228),GOLD)
        piston=assembly(rigid(motion,origin,tilt))
        with Part(piston,.009) as p:
            p.block((0,-.392,.162),(.231,.156,.367),SAFFRON)
            p.block((0,-.395,.368),(.237,.18,.094),BRIGHT)
            p.rod((0,-.475,-.418),(0,-.475,.133),.074,STEEL)
        groups.append(piston)
    rotor=rigid(motion,(0,-.981,.656),ROTX)
    flywheel(rotor,.577,6,RED)
    with Part(rotor,.01) as p:
        p.block((.205,0,.167),(.552,.167,.089),BRIGHT)
        p.drum(.367,0,.203,.295,.108,GOLD,seg=6)
    def move(f):
        rotor.rotation_euler=(pi/2,tau*f,0)
        for s,piston in zip(SIDES,groups):
            piston.location.z=.031+s*.209*sin(tau*f)
    return move


def shredder(body,motion):
    # A reciprocating shear and open slat feed instead of a second pair of
    # crusher rolls. The off-center hoist makes the outline recognizable.
    foot(body,3)
    with Part(body,.022) as p:
        p.block((0,.024,.487),(1.977,2.021,.508),IRON)
        p.block((0,.546,.834),(1.662,1.011,.222),INK)
        for s in SIDES:
            p.block((s*.991,-.114,1.067),(.353,.471,1.675),RED)
            p.block((s*.997,-.12,1.929),(.458,.559,.25),STEEL)
            p.block((s*.892,-.776,.738),(.21,.941,.284),TEAL)
            p.block((s*.873,.675,.927),(.224,.887,.343),TEAL)
            p.rod((s*.776,-.232,.709),(s*.776,-.232,1.908),.065,BRIGHT)
            p.drum(s*.997,-.12,2.061,2.148,.113,IRON,seg=6)
        p.block((0,-.116,1.955),(1.824,.471,.343),RED)
        p.block((0,-.128,2.143),(1.336,.321,.073),INK)
        p.drum(-.319,-.145,1.738,2.346,.261,TEAL)
        p.drum(-.319,-.145,2.329,2.437,.221,CU)
        p.drum(.261,-.145,1.738,2.346,.261,TEAL)
        p.drum(.261,-.145,2.329,2.437,.221,CU)
        for i in range(-2,3):
            p.block((i*.234,-.793,.812),(.128,.73,.067),STEEL)
        for i in range(6):
            p.rod((-.683,.317+i*.127,.999),(.683,.317+i*.127,.999),.057,STEEL)
    tube(body,[(.26,-.153,2.415),(.257,.22,2.583),(.849,.506,2.239),(1.061,.586,.782)],.069,INK)
    tube(body,[(-.319,-.153,2.415),(-.314,.187,2.611),(-1.127,.636,1.241),(-1.071,.66,.773)],.062,CU)
    jaw=assembly(motion)
    with Part(jaw,.01) as p:
        p.block((0,-.389,0),(1.472,.394,.264),SAFFRON)
        for i in range(-3,4):
            p.block((i*.192,-.589,0),(.091,.027,.262),INK,(0,-.39,0))
        p.block((0,-.412,-.186),(1.272,.214,.175),BRIGHT,(0,.152,0))
        for s in SIDES:
            p.drum(s*.312,-.347,.087,.891,.098,BRIGHT)
            p.drum(s*.312,-.347,.12,.271,.164,IRON)
    def move(f):
        jaw.location.z=1.309+.308*cos(tau*f)
        jaw.location.y=.067*sin(tau*f)
    return move



def blower(body,motion):
    # Offset scroll, narrow shaft-side drive and a tangential duct. The two
    # exposed pulleys are linked by the actual visual belt plane.
    foot(body,2,narrow=True)
    with Part(body,.016) as p:
        p.drum(-.211,-.179,.194,.651,.645,TEAL)
        p.drum(-.211,-.179,.654,.683,.559,INK)
        p.rim((-.211,-.179,.757),.618,.127,.243,SAFFRON)
        p.rim((-.211,-.179,.887),.612,.044,.053,STEEL)
        p.bolts(-.211,-.179,.878,.534,12,.024)
        p.block((.579,-.314,.428),(.397,.736,.484),IRON)
        p.block((.514,.493,.441),(.381,.507,.347),TEAL)
        for x in (-.68,.631):
            p.block((x,.624,.364),(.211,.354,.226),STEEL)
        p.block((-.066,.413,.666),(.569,.473,.291),TEAL)
    pump=assembly(motion,(-.211,-.179,.787))
    vane(pump,.466,8,SAFFRON)
    aux=assembly(motion,(.586,-.437,.754))
    cog(aux,(0,0,0),.211,12,GOLD,4)
    def move(f):
        pump.rotation_euler.z=tau*f/4
        aux.rotation_euler.z=-tau*f/2
    return move


def electric(body,motion):
    # Four ivory blades in a tall canted cage and an exposed junction box.
    foot(body,2,narrow=True)
    with Part(body,.016) as p:
        p.block((0,-.164,.26),(1.579,.879,.238),TEAL)
        for s in SIDES:
            p.beam((s*.674,-.421,.333),(s*.676,.069,1.186),.094,.122,STEEL)
            p.beam((s*.686,.636,.216),(s*.686,.078,1.125),.104,.124,TEAL)
        p.block((0,-.479,.458),(.813,.43,.32),TEAL)
        p.block((0,-.703,.464),(.466,.052,.176),INK)
        for x in (-.097,.097):
            p.rod((x,-.697,.483),(x,-.743,.483),.043,BRIGHT)
    frame=rigid(body,(0,.033,1.231),(.916,0,0))
    with Part(frame,.009) as p:
        p.drum(0,0,-.232,-.196,.803,INK)
        p.rim((0,0,-.054),.828,.098,.423,STEEL)
        p.rim((0,0,.138),.864,.069,.174,TEAL)
        p.rim((0,0,.232),.845,.044,.071,BRIGHT)
        for a in angles(4,pi/4):
            p.rod((0,0,.297),(.829*cos(a),.829*sin(a),.243),.029,IRON)
        p.drum(0,0,.214,.364,.147,CU)
        p.drum(0,0,.364,.392,.097,STEEL,seg=6)
    blades=assembly(rigid(motion,(0,.033,1.231),(.916,0,0)))
    with Part(blades,.009) as p:
        for i,a in enumerate(angles(4)):
            p.block((.404*cos(a),.404*sin(a),0),(.574,.277,.072),
                    BONE if i%2 else TEAL,(.377,0,a+.312))
            p.block((.645*cos(a),.645*sin(a),.035),(.104,.268,.065),RED,(.35,0,a+.312))
    def move(f):
        blades.rotation_euler.z=tau*f/2
    return move
