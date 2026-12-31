"""Wind-powered equipment. The machine bodies stay upright as the sockets rotate."""
from math import cos, sin, pi, tau, sqrt, atan2

from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, STONE, OAK,
    EMBER, HOT, BLUE, GLASS, SIDES, HALF, ROTX, ROTY,
    Part, assembly, rigid, tube, foot, cog, angles, flywheel, gauge,
)


def press(body, motion):
    foot(body, 3)
    # Tool bed, feed table, two uprights and polished ram guides.
    with Part(body,.027) as p:
        p.block((0,-.60,.4),(1.56,.96,.25),IRON)
        p.block((0,-.64,.56),(1.12,.69,.12),STEEL)
        p.block((0,-.61,.65),(.72,.44,.075),INK)
        p.block((0,-.58,.705),(.53,.36,.055),EMBER)
        p.block((0,.65,.56),(1.99,.74,.6),TEAL)
        p.block((0,.64,.895),(2.06,.8,.105),IRON)
        for s in SIDES:
            x = s*.92
            p.block((x,-.18,.91),(.35,1.11,1.27),TEAL)
            p.block((x,-.69,.88),(.38,.18,.56),IRON)
            p.block((x,-.72,.65),(.45,.32,.12),SAFFRON)
            p.block((x,-.72,1.13),(.45,.32,.1),SAFFRON)
            p.block((x,-.54,1.58),(.42,.58,.19),STEEL)
            p.rod((x,-.61,.45),(x,-.61,1.89),.127,BRIGHT)
            p.drum(x,-.61,1.85,1.98,.166,TEAL,seg=8)
            p.drum(x,-.61,1.97,2.07,.095,GOLD,seg=6)
        p.block((0,.03,1.77),(2.18,.42,.34),TEAL)
        p.block((0,.03,1.985),(2.23,.47,.10),IRON)
    with Part(body,.009) as p:
        for s in SIDES:
            p.vents(1.105*s,.69,1.053,.39)
            p.rod((s*.55,.70,.83),(s*.55,.70,1.735),.094,BRIGHT)
            for z in (.40,.505):
                p.block((0,-1.095,z),(1.25,.044,.032),BRIGHT)
            for x in (.34,.92):
                p.drum(s*x,.03,2.035,2.084,.065,BRIGHT,seg=6)
        p.block((0,.04,2.045),(.42,.27,.03),SAFFRON)
        for i in (-1,0,1):
            p.block((i*.105,.04,2.069),(.057,.234,.019),INK,(0,0,-.39))
        p.rod((0,-.025,1.74),(0,-.543,1.74),.193,BRIGHT)
    for s in SIDES:
        tube(body, [(s*.85,.31,1.87),(s*1.19,.27,1.71),(s*1.24,-.62,1.42),
                    (s*1.21,-.87,.45),(s*.65,-.93,.35)])
    # Two counterrotating bull gears and the crank visible above the sliding die.
    gears = []
    for s in SIDES:
        wheel = rigid(motion,(s*.548,.764,1.61))
        cog(wheel,(0,0,0),.55,16,GOLD if s<0 else CU,6)
        gears.append(wheel)
    eccentric = rigid(motion,(0,-.344,1.73), ROTX)
    flywheel(eccentric,.485,6,SAFFRON)
    with Part(eccentric) as p:
        p.drum(.29,0,.18,.36,.087,BRIGHT)
    slide = assembly(motion)
    with Part(slide,.018) as p:
        p.block((0,-.58,0),(1.51,.50,.215),SAFFRON)
        p.block((0,-.58,-.145),(.68,.43,.109),STEEL)
        p.block((0,-.58,-.237),(.63,.4,.10),IRON)
        for s in SIDES:
            p.drum(s*.72,-.58,-.16,.127,.106,BRIGHT)
            p.drum(s*.72,-.58,.127,.164,.082,INK,seg=6)
            p.block((s*.48,-.59,.117),(.15,.48,.03),INK,(0,0,.29))
    arm = rigid(motion,(0,-.67,1.73))
    with Part(arm) as p:
        p.rod((0,0,0),(0,0,-1),.073,BRIGHT)
        for z in (0,-1):
            p.rod((0,-.085,z),(0,.085,z),.106,IRON)
            p.rod((0,-.13,z),(0,-.081,z),.067,GOLD,seg=6)
    def move(f):
        a = tau*f
        gears[0].rotation_euler.z = -a/2
        gears[1].rotation_euler.z = a/2 + pi/16
        # Turn in the plane of the wheel around its own axle.
        eccentric.rotation_euler = (pi/2,-a,0)
        dx, dz = .29*cos(a), .29*sin(a)
        # 0.42 m connecting rod, constrained vertical displacement at the lower pin.
        h = sqrt(.42**2-dx*dx)
        slide.location.z = 1.73+dz-h
        arm.parent.location.x, arm.parent.location.z = dx, 1.73+dz
        arm.rotation_euler.y = atan2(dx,h)
        arm.scale.z = .42
    return move


def miner(body, motion):
    foot(body,3,narrow=True)
    # Slatted hopper and rack drive inside a riveted, triangulated derrick.
    with Part(body,.023) as p:
        p.block((0,.74,.39),(1.35,.76,.23),IRON)
        p.block((0,.77,.535),(1.14,.66,.08),INK)
        p.rim((0,-.17,.25),.79,.158,.233,IRON)
        p.block((0,-.97,.364),(1.35,.24,.24),TEAL)
        p.block((0,-.97,.489),(1.15,.15,.058),STEEL)
        p.rim((0,-.17,.365),.777,.082,.051,TEAL)
        for s in SIDES:
            p.beam((s*1.06,.87,.22),(s*.82,-.14,2.16),.24,.25,TEAL)
            p.beam((s*1.075,-1.07,.24),(s*.82,-.14,2.16),.18,.23,SAFFRON)
            p.block((s*1.08,-1.0,.32),(.41,.42,.32),IRON)
            p.block((s*.83,-.14,2.04),(.41,.49,.29),TEAL)
            p.block((s*.83,-.14,2.216),(.325,.36,.074),BRIGHT)
            p.block((s*.84,-.14,2.31),(.26,.22,.13),IRON)
            p.rod((s*.71,-.22,.41),(s*.71,-.22,2.11),.069,BRIGHT)
            p.drum(s*1.08,-.98,.49,.56,.102,GOLD,seg=6)
        p.block((0,-.14,1.98),(1.74,.39,.24),STEEL)
    with Part(body,.008) as p:
        p.bolts(0,-.17,.388,.731,14,.044)
        for i in range(7):
            p.rod((-.48,.45+i*.095,.593),(.48,.45+i*.095,.593),.038,STEEL)
        p.drum(0,-.14,2.12,2.32,.31,IRON)
    for s in SIDES:
        tube(body,[(s*1.06,.71,.3),(s*1.24,.35,1.45),(s*1.01,.18,2.1),
                   (s*.89,-.12,2.24)],.056,CU)
    auger = rigid(motion,(0,-.22,.045))
    with Part(auger,.009) as p:
        p.drum(0,0,.02,2.14,.185,STEEL)
        # Two helical flights. Continuous sections share end faces.
        for k in range(2):
            for i in range(60):
                a = tau*i/24 + k*pi
                z = .045+i*.024
                p.block((.323*cos(a),.323*sin(a),z),(.315,.137,.061),
                        SAFFRON if k==0 else GOLD,(.215,0,a))
        p.drum(0,0,1.425,1.71,.38,TEAL)
        p.drum(0,0,1.73,1.81,.44,BRIGHT)
        p.drum(0,0,1.805,1.88,.364,INK)
        for a in angles(4):
            p.block((.377*cos(a),.377*sin(a),1.58),(.08,.174,.202),SAFFRON,(0,0,a))
    cap = rigid(motion,(0,-.14,2.265))
    cog(cap,(0,0,0),.48,14,GOLD,5)
    sledge = assembly(motion)
    with Part(sledge) as p:
        for s in SIDES:
            p.drum(s*.71,-.22,0,.43,.15,TEAL)
            p.drum(s*.71,-.22,.025,.1,.16,SAFFRON)
            p.block((s*.57,-.22,.25),(.25,.19,.18),STEEL)
    def move(f):
        auger.rotation_euler.z = -tau*f
        auger.parent.location.z = .045 + .105*cos(tau*f)
        cap.rotation_euler.z = -tau*f
        sledge.location.z = 1.33 + .105*cos(tau*f)
    return move


def wind(body, motion):
    foot(body,3,narrow=True)
    # A three-legged mast, open reduction case and forward-cantilevered sail rotor.
    with Part(body,.026) as p:
        for s in SIDES:
            p.beam((s*1.04,.91,.21),(s*.205,-.02,2.20),.215,.24,TEAL)
            p.beam((s*1.06,-.87,.18),(s*.205,-.02,2.20),.17,.19,IRON)
            p.block((s*1.06,-.92,.27),(.32,.37,.31),TEAL)
            p.rod((s*.24,.54,.37),(s*.36,.22,1.78),.049,CU)
            p.rod((s*.995,.95,.19),(-s*.32,.20,1.74),.046,STEEL)
        p.block((0,.04,.34),(1.05,.99,.38),IRON)
        p.block((0,-.68,.32),(.46,.51,.217),TEAL)
        p.block((0,-.68,.465),(.37,.333,.127),SAFFRON)
        for s in SIDES:
            p.beam((s*1.,-.91,.23),(s*.33,-.21,.24),.117,.142,STEEL)
            p.rod((s*.84,-.72,.31),(s*.85,.67,.31),.082,IRON)
        p.drum(0,0,.5,1.9,.21,BRIGHT)
        p.drum(0,0,1.44,1.63,.32,SAFFRON)
        p.drum(0,0,1.81,2.34,.39,TEAL)
        p.rod((0,.35,2.14),(0,-.62,2.14),.269,IRON)
        p.rod((0,.58,2.14),(0,.21,2.14),.233,SAFFRON,.30)
        p.block((0,.59,2.04),(.092,.43,.065),STEEL)
        p.block((0,.797,2.04),(.132,.291,.47),TEAL)
    with Part(body,.009) as p:
        for s in SIDES:
            p.drum(s*1.06,-.92,.415,.471,.082,GOLD,seg=6)
        p.bolts(0,0,.54,.41,8)
        p.vents(0,-.68,.54,.33,4)
    tube(body,[(.18,-.02,2.02),(.42,.02,1.44),(.45,-.21,.53),(.79,-.37,.25)],.068)
    hub = rigid(motion,(0,-.63,2.14), ROTX)
    with Part(hub,.009) as p:
        p.rim((0,0,0),.725,.042,.05,CU)
        p.rim((0,0,0),.314,.056,.127,BRIGHT)
        p.drum(0,0,-.08,.161,.223,TEAL)
        p.drum(0,0,.16,.207,.181,SAFFRON)
        p.drum(0,0,.20,.291,.11,BRIGHT,seg=8)
        p.bolts(0,0,.204,.144,6,.025)
    for i,a in enumerate(angles(6)):
        blade = assembly(hub,turn=(0,0,a))
        with Part(blade,.009) as p:
            p.block((.8,0,0),(1.18,.065,.075),STEEL)
            p.block((.936,.128,0),(.89,.229,.052),BONE if i%2==0 else OAK,(.245,0,0))
            p.block((1.267,.136,.026),(.174,.244,.053),RED if i%2==0 else SAFFRON,(.245,0,0))
            p.block((1.027,.27,.027),(.68,.049,.046),GOLD,(.245,0,0))
            for x in (.535,.923,1.36):
                p.block((x,.114,.036),(.035,.302,.033),IRON,(.245,0,0))
    def move(f):
        hub.rotation_euler = (pi/2, -tau*f/3, 0)
    return move


def lab(body, motion):
    foot(body,3)
    # Sample carousel with eight coloured slide racks and a moving microscope arm.
    with Part(body,.02) as p:
        p.drum(0,-.225,.24,.57,1.04,TEAL,.98)
        p.rim((0,-.225,.59),.997,.132,.132,STEEL)
        p.drum(0,-.225,.576,.61,.88,INK)
        for s in SIDES:
            p.block((s*.86,.756,.59),(.53,.52,.74),TEAL)
            p.drum(s*.86,.756,.96,1.02,.25,IRON)
            p.drum(s*.86,.756,1.02,1.13,.19,CU)
            p.drum(s*.86,.756,1.13,1.17,.105,BONE)
            p.rod((s*.66,.68,.54),(s*.66,.68,1.515),.067,BRIGHT)
        p.block((0,.66,1.50),(1.65,.32,.24),IRON)
        p.block((0,.66,1.66),(1.7,.354,.094),STEEL)
    with Part(body,.009) as p:
        p.bolts(0,-.225,.665,.927,18,.032)
        for x in (-1.11,1.11):
            p.vents(x,-.72,.37,.314,6)
            p.rod((x,-.41,.33),(x,.443,.42),.057,CU)
    for s in SIDES:
        tube(body,[(s*.86,.756,1.164),(s*.944,.43,1.33),(s*.59,.28,1.47),(s*.27,.55,1.52)],.045,GOLD)
    carousel = assembly(motion,(0,-.225,.69))
    with Part(carousel,.009) as p:
        p.rim((0,0,0),.82,.52,.134,IRON)
        p.rim((0,0,.08),.813,.039,.045,GOLD)
        p.drum(0,0,-.08,.18,.246,STEEL)
        for a, color in zip(angles(8),[BONE,RED,GOLD,BLUE,TEAL,SAFFRON,CU,BRIGHT]):
            x,y = .578*cos(a),.578*sin(a)
            p.block((x,y,.105),(.32,.263,.09),color,(0,0,a))
            p.block((x,y,.16),(.223,.161,.048),GLASS,(0,0,a))
            p.block((x,y,.193),(.132,.059,.018),color,(0,0,a))
        p.bolts(0,0,.186,.169,5,.05,GOLD)
    scope = assembly(motion,(0,.628,1.58))
    with Part(scope,.014) as p:
        p.block((0,-.52,0),(.275,1.08,.19),SAFFRON)
        p.block((0,-.52,.106),(.13,.71,.052),STEEL)
        p.drum(0,-1.04,-.37,.094,.18,IRON)
        p.drum(0,-1.04,-.383,-.286,.192,BLUE)
        p.drum(0,-1.04,.098,.223,.205,BONE)
        p.drum(0,-1.04,.22,.262,.147,GLASS)
        p.drum(0,-1.04,.264,.29,.073,BLUE)
        p.drum(0,0,.12,.205,.11,GOLD,seg=6)
    def move(f):
        carousel.rotation_euler.z = tau*f
        scope.rotation_euler.z = .63*cos(2*tau*f)
    return move
