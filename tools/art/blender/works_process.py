"""Fluid processing, heat storage and terminal byproduct handling."""
from math import cos, sin, pi, tau
from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, STONE,
    EMBER, HOT, BLUE, GLASS, SIDES, ROTX, ROTY, Part, assembly, rigid, tube, foot,
    angles, gauge, flywheel,
)
from works_heat import stack
from works_launch import bottle
from works_power import vane


def column(body,motion):
    foot(body,3)
    bottle(body,-.269,-.01,.691,2.591,TEAL)
    bottle(body,.718,-.151,.332,1.706,STEEL,SAFFRON)
    with Part(body,.012) as p:
        for i in range(6):
            z = .739 + i*.278
            p.drum(-.269,-.01,z,z+.066,.704,CU if i%2 else STEEL)
        p.block((-.061,-.78,.446),(1.59,.459,.386),IRON)
        for s in SIDES:
            p.rod((-1.16+s*.092,.076,.197),(-1.16+s*.092,.076,2.325),.033,SAFFRON)
        for i in range(10):
            z=.275+i*.211
            p.rod((-1.261,.076,z),(-1.058,.076,z),.026,BRIGHT,seg=10)
        p.block((-.304,.661,1.778),(1.797,.234,.123),STEEL)
        p.rail((-1.177,.731,2.119),(.521,.731,2.119))
    tube(body,[(-.269,-.01,3.06),(-.147,-.019,3.249),(.621,.021,3.165),
               (.737,-.141,2.051)],.081)
    tube(body,[(.897,-.329,1.239),(1.081,-.391,.895),(1.085,-.865,.377),(.361,-.933,.338)],.07)
    gauge(body,.574,-.653,.943)
    pump = rigid(motion,(-.117,-1.012,.811),ROTX)
    flywheel(pump,.436,6,SAFFRON)
    def move(f):
        pump.rotation_euler = (pi/2,-tau*f,0)
    return move


def condenser(body,motion):
    foot(body,3)
    with Part(body,.021) as p:
        p.block((0,0,.379),(2.305,1.943,.217),TEAL)
        p.block((0,.452,.826),(2.133,.863,.84),IRON)
        for s in SIDES:
            p.block((s*.55,-.443,.545),(.941,1.171,.28),STEEL)
            p.rim((s*.551,-.429,.79),.524,.073,.254,TEAL)
            p.drum(s*.551,-.429,.692,.72,.449,INK)
            p.bolts(s*.551,-.429,.913,.485,9,.023)
        for i in range(8):
            y=.112+i*.093
            p.rod((-.972,y,1.269),(.972,y,1.269),.04,CU)
    fans = []
    for s in SIDES:
        tube(body,[(s*.961,.744,1.28),(s*1.16,.744,1.152),
                   (s*1.079,-.229,.734),(s*.923,-.879,.441)],.062,BRIGHT)
        rotor=assembly(motion,(s*.551,-.429,.824))
        vane(rotor,.431,6,SAFFRON if s==1 else BONE)
        fans.append(rotor)
    def move(f):
        for s,fan in zip(SIDES,fans):
            fan.rotation_euler.z = s*tau*f/3
    return move


def exchanger(body,motion):
    # Four ports carry two counterflows; the two inline impellers turn in
    # opposite directions while the native recipe advances.
    foot(body,3)
    with Part(body,.013) as p:
        p.block((0,0,.477),(2.126,2.124,.37),TEAL)
        for i in range(12):
            p.block((-.759+i*.139,0,.925),(.091,1.652,.683),STEEL if i%3 else CU)
        for s in SIDES:
            p.block((0,s*.865,.936),(1.89,.18,.827),IRON)
            p.block((0,s*.866,1.396),(1.936,.153,.079),TEAL)
            p.rod((-.886,s*.802,1.277),(.886,s*.802,1.277),.04,BRIGHT)
            p.drum(s*.456,0,1.255,1.396,.381,INK)
            p.rim((s*.456,0,1.446),.395,.044,.152,STEEL)
    gauges=[]
    for s in SIDES:
        side = CU if s==1 else TEAL
        tube(body,[(s*1.1,-.891,.287),(s*.953,-.719,1.178),
                   (s*.951,.715,1.178),(s*1.113,.911,.281)],.091,side)
        imp=rigid(motion,(s*.456,0,1.418))
        vane(imp,.343,6,SAFFRON if s==1 else BONE)
        gauges.append(imp)
    def move(f):
        for s,p in zip(SIDES,gauges):
            p.rotation_euler.z = s*f*tau/3
    return move


def evaporator(body,motion):
    foot(body,3)
    with Part(body,.024) as p:
        p.drum(0,-.16,.314,1.169,.895,TEAL,1.108)
        p.drum(0,-.16,1.168,1.20,1.053,GLASS)
        p.rim((0,-.16,1.243),1.13,.179,.187,BRIGHT)
        p.rim((0,-.16,1.294),1,.059,.08,CU)
        p.bolts(0,-.16,1.338,1.042,20,.039)
        for s in SIDES:
            p.block((s*1.082,-.16,.81),(.245,.42,.884),IRON)
    for s in SIDES:
        stack(body,.812*s,.819,.247,1.438,.224)
        tube(body,[(s*.84,.716,1.231),(s*1.182,.572,1.159),
                   (s*1.231,-.336,.757),(s*1.221,-.489,.306)],.073)
    stir=assembly(motion,(0,-.16,1.335))
    with Part(stir,.01) as p:
        p.block((0,0,0),(1.771,.127,.126),SAFFRON)
        p.block((0,0,0),(.127,1.771,.122),STEEL)
        for a in angles(4):
            p.block((.716*cos(a),.716*sin(a),-.021),(.219,.296,.114),GOLD,(0,0,a+.36))
        p.drum(0,0,-.19,.137,.244,TEAL)
        p.drum(0,0,.124,.187,.128,BRIGHT,seg=6)
    def move(f):
        stir.rotation_euler.z = tau*f/2
    return move


def stack_flare(body,motion):
    foot(body,2)
    with Part(body,.016) as p:
        p.drum(0,-.188,.214,.71,.612,TEAL,.444)
        p.drum(0,-.188,.68,.756,.487,STEEL)
        p.drum(0,-.188,.74,1.94,.277,IRON,.205)
        p.drum(0,-.188,1.799,1.943,.307,SAFFRON)
        p.drum(0,-.188,1.942,2.08,.242,INK)
        p.rim((0,-.188,2.047),.298,.068,.101,CU)
        for s in SIDES:
            p.beam((s*.729,.614,.201),(s*.222,-.103,1.651),.097,.098,STEEL)
    tube(body, [(-.699,-.535,.221),(-.331,-.524,.835),(-.279,-.359,1.524),
                (-.171,-.367,1.898)],.052)
    # Pilot ring and gas flame. The parked layer is empty in the cold state.
    flames=[]
    for i in range(5):
        a=i*tau/5
        flare=assembly(motion,(.095*cos(a),-.188+.064*sin(a),2.073))
        with Part(flare,0) as p:
            p.drum(0,0,0,.783,.152,EMBER,.001,seg=11)
            p.drum(0,-.028,0,.446,.16,HOT,.008,seg=9)
        flames.append(flare)
    def move(f):
        for i,v in enumerate(flames):
            v.scale.z=.777+.204*cos(tau*3*f+i*1.7)+.193*sin(tau*2*f)
            v.rotation_euler.y=.142+.124*sin(tau*f*3+i*.48)+.115*cos(tau*f+i*.49)
    return move


def incinerator(body,motion):
    foot(body,2)
    with Part(body,.011) as p:
        p.block((0,0,.607),(1.237,1.239,.899),TEAL)
        p.block((0,-.197,1.04),(1.312,1.053,.124),IRON)
        p.block((0,-.276,1.116),(.905,.684,.061),INK)
        for s in SIDES:
            p.block((s*.552,-.227,1.199),(.192,.962,.22),SAFFRON)
            p.block((s*.311,-.635,.686),(.519,.136,.228),STEEL)
            p.block((s*.311,-.71,.69),(.374,.027,.097),INK)
    stack(body,.293,.406,1.012,1.037,.267)
    gauge(body,-.339,.42,1.089)
    panel=assembly(motion,(0,-.124,1.162))
    with Part(panel,.009) as p:
        p.block((0,0,0),(.883,.51,.129),STEEL)
        p.vents(0,0,.073,.707,4)
        p.block((0,-.259,.114),(.872,.081,.118),CU)
    wheel=rigid(motion,(.012,-.719,.648),ROTX)
    flywheel(wheel,.267,6,SAFFRON)
    fire=assembly(motion,(0,-.38,1.152))
    with Part(fire,0) as p:
        p.block((0,0,0),(.806,.39,.008),EMBER)
        for i in range(-2,3):
            p.block((i*.151,0,.014),(.077,.359,.01),HOT)
    def move(f):
        k = sin(pi*f)**2
        panel.location.y = -.286 + .513*k
        wheel.rotation_euler = (pi/2,tau*f/3,0)
        fire.scale.x = fire.scale.y = min(1,.001+4*k)
    return move


def radiator(body,motion):
    with Part(body,.007) as p:
        p.block((0,0,.213),(.743,.711,.246),TEAL)
        for i in range(-2,3):
            p.block((i*.146,0,.509),(.059,.627,.421),BRIGHT)
        for y in (-.321,.321):
            p.rod((-.365,y,.54),(.365,y,.54),.057,CU)
    return lambda f: None


def recovery(body,motion):
    foot(body,2)
    with Part(body,.023) as p:
        p.block((0,0,.449),(1.345,1.284,.491),TEAL)
        for i in range(8):
            x=.137*(i-3.5)
            p.block((x,0,.865),(.083,1.014,.397),STEEL if i%2 else CU)
        for s in SIDES:
            p.block((0,s*.521,.841),(1.19,.153,.511),IRON)
            p.rod((s*.577,-.62,1.124),(s*.577,.621,1.124),.076,CU)
    return lambda f: None


def accumulator(body,motion):
    foot(body,3)
    with Part(body,.019) as p:
        p.block((0,0,.641),(2.073,2.074,.828),IRON)
        for i in (-1,0,1):
            for j in (-1,0,1):
                x,y=i*.639,j*.639
                p.drum(x,y,1.042,1.267,.304,TEAL,seg=8)
                p.drum(x,y,1.266,1.332,.268,CU)
                p.drum(x,y,1.335,1.448,.219,STONE,seg=8)
                p.drum(x,y,1.446,1.521,.121,IRON,seg=6)
        for s in SIDES:
            p.rod((s*1.042,-.944,.874),(s*1.042,.941,.874),.121,CU)
            p.rod((-.946,s*1.042,.874),(.935,s*1.042,.874),.121,CU)
    return lambda f: None


def resistance(body,motion):
    foot(body,2)
    with Part(body,.023) as p:
        p.block((0,0,.517),(1.435,1.363,.724),TEAL)
        p.drum(0,-.04,.863,.983,.589,INK)
        p.rim((0,-.04,1.018),.639,.096,.137,STEEL)
        p.bolts(0,-.04,1.096,.584,14,.035)
        for s in SIDES:
            p.drum(.519*s,.54,.859,1.333,.127,BONE)
            p.drum(.519*s,.54,1.306,1.41,.105,CU)
            for i in range(3):
                p.drum(.519*s,.54,.96+.125*i,1.019+.125*i,.159,BONE)
    tube(body,[(-.514,.541,1.372),(-.408,.634,1.512),(.413,.634,1.512),(.513,.535,1.374)],.039)
    spinner=assembly(motion,(0,-.04,1.058))
    vane(spinner,.482,6,CU)
    with Part(motion,.004) as p:
        for r in (.132,.269,.437):
            p.rim((0,-.04,.991),r,.04,.042,EMBER)
    def move(f):
        spinner.rotation_euler.z=tau*f/3
    return move


def pole(body,motion):
    foot(body,2)
    with Part(body,.017) as p:
        p.drum(0,0,.263,1.328,.513,INK)
        for i in range(7):
            p.drum(0,0,.573+i*.105,.645+i*.105,.617,CU)
        p.drum(0,0,1.311,1.444,.643,TEAL)
        p.drum(0,0,1.45,1.561,.466,BRIGHT,seg=8)
        p.drum(0,0,1.566,1.616,.293,RED)
        p.bolts(0,0,1.444,.548,12,.042)
        for s in SIDES:
            p.block((s*.679,0,.676),(.187,.421,1.016),IRON)
    return lambda f: None


def sorter(body,motion):
    foot(body,3)
    with Part(body,.016) as p:
        p.block((0,.084,.461),(2.103,2.064,.412),TEAL)
        for s in SIDES:
            p.drum(.724*s,.538,.626,1.518,.434,IRON)
            for i in range(5):
                p.drum(.724*s,.538,.771+.126*i,.853+.126*i,.441,CU)
            p.drum(.724*s,.538,1.516,1.617,.362,RED if s>0 else BONE)
            p.drum(.724*s,.538,1.614,1.67,.189,STEEL,seg=6)
            p.block((s*.901,-.597,.884),(.338,.707,.538),IRON)
            p.vents(s*.917,-.612,1.157,.303,6)
            p.rod((s*.727,.094,1.121),(s*.727,-.469,1.121),.117,CU)
    group=rigid(motion,(0,-.385,1.067))
    with Part(group,.01) as p:
        p.rod((-.816,0,0),(.816,0,0),.423,STEEL)
        for i,a in enumerate(angles(12)):
            p.block((0,.405*cos(a),.405*sin(a)),(1.366,.104,.119),SAFFRON if i%3==0 else IRON,(a,0,0))
    def move(f):
        group.rotation_euler.x = tau*f/2
    return move



def turbine(body,motion):
    foot(body,3,5)
    with Part(body,.023) as p:
        p.rod((0,-1.899,.794),(0,1.899,.794),.656,TEAL)
        for s in SIDES:
            for k in range(5):
                y=s*(.726+.247*k)
                p.rod((0,y,.794),(0,y+.108*s,.794),.719,STEEL if k%2 else CU)
            p.rod((0,1.872*s,.794),(0,2.093*s,.794),.705,IRON,.405)
            p.block((0,s*1.817,.483),(1.946,.542,.571),IRON)
            p.block((s*.909,.0,.564),(.417,3.326,.491),TEAL)
            for t in SIDES:
                p.vents(s*.93,t*1.27,.842,.392,9)
            p.rail((s*1.115,-1.572,1.147),(s*1.115,1.572,1.154))
        p.drum(0,0,.698,1.45,.926,IRON)
        p.rim((0,0,1.639),.977,.133,.451,STEEL)
        p.rim((0,0,1.863),.972,.084,.033,TEAL)
        p.bolts(0,0,1.887,.913,18,.032)
    rotor=assembly(motion,(0,0,1.713))
    vane(rotor,.799,12,SAFFRON)
    def move(f):
        rotor.rotation_euler.z=tau*f/6
    return move
