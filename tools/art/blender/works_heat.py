"""Split heat supply and heat loads. Copper collectors match actual edge contacts."""
from math import cos, sin, pi, tau
from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, STONE,
    EMBER, HOT, BLUE, SIDES, ROTX, ROTY, Part, assembly, rigid, tube, foot,
    cog, angles, flywheel, gauge,
)


def stack(body, x,y, z, height, r, brick=False):
    with Part(rigid(body,(x,y,z)),.012) as p:
        p.drum(0,0,0,height,r,STONE if brick else IRON,r*.76,seg=12)
        for t in (.08,.58,.895):
            p.drum(0,0,t*height,t*height+.065,r*(1.15-t*.25),CU if t==.58 else STEEL)
        p.drum(0,0,height,height+.04,r*.765,INK)
        p.rim((0,0,height+.033),r*.98,r*.25,.123,STEEL)
        p.rim((0,0,height+.11),r*.9,.032,.035,CU)


def heater(body,motion,large=False):
    # Hot grate exposed in front of an insulated, banded iron combustion tank.
    if not large:
        body = assembly(body,scale=(.665,.665,.77))
        motion = assembly(motion,scale=(.665,.665,.77))
    foot(body,3)
    with Part(body,.024) as p:
        p.drum(0,-.07,.244,.55,1.12,IRON)
        p.drum(0,-.07,.49,1.49,1.036,STONE,.868,seg=16)
        for z,r in ((.49,1.067),(.91,1.019),(1.33,.986),(1.49,.948)):
            p.rim((0,-.07,z),r,.148,.106,TEAL if z==.91 else IRON,segments=16)
        p.drum(0,-.07,1.44,1.61,.865,STEEL,.712)
        p.drum(0,-.07,1.614,1.645,.68,INK)
        p.rim((0,-.07,1.68),.656,.12,.103,CU)
        p.block((0,-.93,.869),(1.53,.43,1.102),IRON)
        p.block((0,-1.17,.854),(1.29,.107,.822),STEEL)
        p.block((0,-1.238,.85),(1.13,.059,.638),INK)
        for s in SIDES:
            p.block((s*.691,-1.15,.91),(.141,.107,.69),SAFFRON)
            p.block((s*.76,-1.113,.691),(.178,.173,.211),IRON)
            p.drum(s*.953,-.63,.346,1.12,.135,CU)
            p.drum(s*.953,-.63,1.08,1.18,.158,STEEL)
    with Part(body,.007) as p:
        p.bolts(0,-.07,1.746,.589,14,.036)
        for i in range(7):
            x=(i-3)*.147
            p.rod((x,-1.321,.503),(x,-1.321,1.183),.034,IRON)
        for s in SIDES:
            p.rod((s*.615,-1.28,.477),(s*.615,-1.28,.57),.052,GOLD,seg=6)
        # Fan intake has a hub even with a cold burner.
        p.drum(0,-.07,1.65,1.764,.144,BRIGHT,seg=6)
        p.rod((-.676,-1.334,1.216),(.676,-1.334,1.216),.041,CU)
    for s in SIDES:
        tube(body,[(s*.953,-.63,1.167),(s*.98,-.64,1.481),(s*1.074,.392,1.32),
                   (s*1.151,.498,.43)],.077)
    stack(body,.754,.556,1.026,1.547,.326)
    if large:
        stack(body,-.754,.534,1.028,1.188,.272,True)
    else:
        gauge(body,-.647,.29,1.61,.199)
    # Native reactor working_light_picture, visible only while burning fuel.
    with Part(motion,0) as p:
        p.block((0,-1.281,.657),(1.094,.046,.243),EMBER)
    blades = rigid(motion,(0,-.071,1.738))
    with Part(blades,.01) as p:
        for i,a in enumerate(angles(6)):
            p.block((.34*cos(a),.34*sin(a),0),(.331,.15,.064),GOLD if i%2==0 else STEEL,(.21,0,a+.26))
        p.drum(0,0,-.034,.055,.165,SAFFRON)
        p.drum(0,0,.05,.117,.079,INK,seg=6)
    flames = []
    for i in range(7):
        x = (i-3)*.145
        root = assembly(motion,(x,-1.289,.58))
        with Part(root,0) as p:
            p.drum(0,0,.005,.537,.126,EMBER,.022,seg=7)
            p.drum(0,-.015,.0,.302,.129,HOT,.008,seg=8)
        flames.append(root)
    def move(f):
        blades.rotation_euler.z = tau*f/3
        for i,flame in enumerate(flames):
            flame.scale.z = .754 + .21*sin(tau*f*3+i*1.8) + .114*sin(tau*f+i)
    return move


def chamber(body,motion):
    return heater(body,motion,True)


def furnace(body,motion,large=False):
    # A separate heat consumer. Eccentric charging ramp tips towards the crucible.
    if not large:
        body = assembly(body,scale=(.665,.665,.76))
        motion = assembly(motion,scale=(.665,.665,.76))
    foot(body,3)
    with Part(body,.025) as p:
        p.block((0,.012,.581),(1.99,1.892,.662),TEAL)
        p.block((0,.164,.924),(1.908,1.473,.179),IRON)
        p.block((0,-.82,.594),(1.42,.67,.587),IRON)
        p.block((0,-.758,.933),(1.297,.868,.104),STEEL)
        p.block((0,-.888,1.016),(.964,.585,.102),INK)
        for s in SIDES:
            p.rod((s*.89,-.34,1.229),(s*1.12,-.34,1.229),.184,BRIGHT)
            p.block((s*.974,-.295,.91),(.318,.59,.754),IRON)
            p.block((s*.974,-.295,1.349),(.363,.595,.189),SAFFRON)
            p.block((s*.948,.791,1.247),(.31,.296,.966),TEAL)
            p.drum(s*.948,.791,1.74,1.835,.134,GOLD,seg=6)
            p.block((s*.582,-.873,1.11),(.108,.62,.22),STONE)
            p.block((s*.502,-1.179,.618),(.181,.078,.31),STEEL)
        p.block((0,.797,1.591),(1.817,.288,.226),STEEL)
    for s in SIDES:
        tube(body,[(s*1.09,-.811,.346),(s*1.186,-.78,.837),(s*1.18,.588,1.096),
                   (s*.81,.623,1.302)],.082)
        tube(body,[(s*.545,.814,1.53),(s*.573,.985,.852),(s*.536,1.06,.272)],.054,IRON)
    if large:
        stack(body,-.764,.702,1.71,1.017,.199)
        stack(body,.764,.702,1.71,1.017,.199)
    else:
        gauge(body,.015,.798,1.743,.21)
    with Part(body,.007) as p:
        for x in (-.842,.842):
            for y in (-.54,-.10):
                p.drum(x,y,1.432,1.498,.054,BRIGHT,seg=6)
        for y in (-.682,-.88,-1.084):
            p.rod((-.42,y,1.049),(.42,y,1.049),.068,STEEL)
        p.vents(.004,-1.14,.834,.734,3)
    vessel = rigid(motion,(0,-.108,1.468))
    with Part(vessel,.018) as p:
        p.drum(0,0,-.544,.224,.416,IRON,.763)
        p.rim((0,0,.206),.772,.13,.217,STONE)
        p.rim((0,0,.328),.773,.089,.082,STEEL)
        p.rim((0,0,.072),.758,.121,.079,CU)
        p.drum(0,0,.21,.244,.657,INK)
        p.block((0,-.766,.194),(.457,.412,.123),STONE)
        for s in SIDES:
            p.rod((s*.47,0,0),(s*.96,0,0),.132,BRIGHT)
        p.bolts(0,0,.375,.736,10,.031)
    metal = assembly(vessel,(0,0,.258))
    with Part(metal,0) as p:
        p.drum(0,0,-.008,.017,.606,EMBER)
        p.drum(0,0,.017,.024,.499,HOT)
        p.block((0,-.701,.019),(.258,.495,.043),HOT)
    pinion = rigid(motion,(-1.152,-.276,1.318), ROTY)
    cog(pinion,(0,0,0),.392,10,GOLD)
    def move(f):
        # At frame zero the ladle is empty and the cold steel rollers show.
        active = sin(pi*f)**2
        vessel.rotation_euler.x = .063+active*.67
        metal.scale = (min(1,.001+active*6),)*3
        pinion.rotation_euler = (tau*f,pi/2,0)
    return move


def foundry(body,motion):
    return furnace(body,motion,True)


def boiler(body,motion):
    foot(body,3,2)
    with Part(body,.018) as p:
        p.rod((-1.058,.096,.734),(1.058,.096,.734),.566,TEAL)
        for x in (-1.087,-.66,.66,1.087):
            p.rod((x-.061,.096,.734),(x+.061,.096,.734),.61,IRON)
            p.rod((x-.025,.096,.734),(x+.025,.096,.734),.62,STEEL)
        p.drum(0,.032,1.22,1.58,.294,CU)
        p.drum(0,.032,1.523,1.648,.318,IRON)
        p.drum(0,.032,1.652,1.75,.208,BRIGHT)
        for x in (-.825,.825):
            p.block((x,-.416,.327),(.321,.342,.327),INK)
        p.block((0,-.443,.425),(1.247,.312,.317),TEAL)
    for x in (-.89,-.561,.561,.89):
        tube(body,[(x,.46,.71),(x,.362,1.228),(x,-.188,1.317),
                   (x,-.54,.92),(x,-.551,.43)],.056)
    gauge(body,-.392,.027,1.299,.19)
    gauge(body,.392,.027,1.299,.142)
    pump = rigid(motion,(0,0,1.83))
    flywheel(pump,.348,6,SAFFRON)
    def move(f):
        pump.rotation_euler.z = tau*f
    return move
