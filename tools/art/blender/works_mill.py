"""Material handling and machine tools."""
from math import cos, sin, tau, pi
from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, EMBER, HOT,
    SIDES, ROTX, ROTY, Part, assembly, rigid, tube, foot, cog, gauge, angles, flywheel,
)


def mill(body,motion):
    foot(body,3)
    # Geared counter-rotating toothed rolls. The sloping feed jaws define a
    # visible slot, with alternating teeth so the two drums can pass through it.
    with Part(body,.02) as p:
        p.block((0,.012,.409),(1.876,2.018,.316),IRON)
        for s in SIDES:
            p.block((0,s*.758,.776),(2.087,.309,.819),TEAL)
            p.block((s*.966,.077,.881),(.344,1.71,.976),IRON)
            p.block((s*1.026,.075,1.384),(.411,1.82,.141),TEAL)
            p.block((s*1.064,.068,1.511),(.242,1.642,.142),SAFFRON)
            p.block((s*.546,-.824,.811),(.617,.34,.595),INK)
            p.rod((s*.44,-.938,.971),(s*.44,-1.116,.971),.215,BRIGHT)
            p.block((s*.744,.285,1.341),(.104,1.237,.647),STEEL,(0,s*.518,0))
            p.block((s*.887,.314,1.644),(.148,1.439,.083),GOLD)
        p.block((0,.796,1.146),(1.857,.437,.789),TEAL,(-.487,0,0))
        p.block((0,.975,1.578),(2.094,.146,.178),STEEL)
        p.block((0,-1.097,.352),(1.818,.232,.129),TEAL)
    with Part(body,.008) as p:
        for s in SIDES:
            for t in SIDES:
                p.drum(1.054*s,.676*t,1.568,1.644,.061,BRIGHT,seg=6)
        for j in range(-3,4):
            p.rod((j*.225,.954,1.47),(j*.225,.437,1.004),.04,STEEL)
    groups = []
    for s in SIDES:
        drum = rigid(motion,(s*.409,-.046,.997))
        with Part(drum,.007) as p:
            p.rod((0,-.878,0),(0,.887,0),.295,IRON)
            for i in range(7):
                y = (i-3)*.195+s*.048
                p.rod((0,y-.062,0),(0,y+.062,0),.379,STEEL if i%2 else CU)
                for a in angles(6,i*.38):
                    p.block((.393*cos(a),y,.393*sin(a)),(.131,.113,.122),
                            GOLD,(0,-a,0))
        pinion = rigid(motion,(s*.408,-1.021,.932),ROTX)
        cog(pinion,(0,0,0),.418,12,STEEL if s<0 else SAFFRON,6)
        groups.append((s,drum,pinion))
    def move(f):
        for s, drum, pinion in groups:
            turn = s*tau*f/3
            drum.rotation_euler.y = -turn
            pinion.rotation_euler = (pi/2,-turn+(pi/12 if s>0 else 0),0)
    return move


def lathe(body,motion):
    foot(body,3)
    with Part(body,.025) as p:
        p.block((0,-.038,.436),(2.209,1.856,.36),TEAL)
        p.block((0,-.863,.728),(2.179,.281,.28),IRON)
        p.block((-.854,.041,.981),(.528,1.489,.927),TEAL)
        p.block((-.851,.041,1.482),(.602,1.548,.122),STEEL)
        p.block((.913,.141,.793),(.371,.934,.764),TEAL)
        p.rod((.826,.162,1.027),(1.164,.162,1.027),.289,IRON)
        p.rod((.826,.162,1.027),(.597,.162,1.027),.211,BRIGHT,.022)
        for y in (-.725,-.36,.571):
            p.rod((-.956,y,.77),(.996,y,.77),.079,BRIGHT)
        p.block((0,.841,1.06),(2.144,.178,.854),IRON)
        p.block((0,.841,1.478),(2.198,.217,.091),SAFFRON)
    with Part(body,.008) as p:
        p.vents(-.861,.244,1.562)
        for i in range(5):
            p.block((-.553+i*.208,.724,1.207),(.066,.065,.406),STEEL)
        for i in range(-4,5):
            p.block((.187*i,-.986,.917),(.089,.024,.106),GOLD if i%3==0 else INK)
    gauge(body,-.848,-.324,1.579,.171)
    tube(body,[(.997,.77,1.353),(.346,.767,1.598),(.381,.319,1.79),(.279,.071,1.427)],.043,CU)
    chuck = rigid(motion,(0,.162,1.027))
    with Part(chuck,.012) as p:
        p.rod((-.643,0,0),(-.366,0,0),.425,IRON)
        p.rod((-.408,0,0),(-.277,0,0),.406,BRIGHT)
        p.rod((-.269,0,0),(.638,0,0),.191,GOLD,.154)
        for i in range(5):
            p.rod((.103+i*.084,0,0),(.138+i*.084,0,0),.197,BRIGHT)
        for a in angles(3):
            p.block((-.237,.313*cos(a),.313*sin(a)),(.242,.177,.135),SAFFRON,(a,0,0))
            p.rod((-.143,.163*cos(a),.163*sin(a)),(.092,.163*cos(a),.163*sin(a)),.031,INK)
    tool = assembly(motion)
    with Part(tool,.013) as p:
        p.block((0,-.526,.841),(.453,.441,.227),IRON)
        p.block((0,-.45,1.047),(.362,.459,.232),SAFFRON)
        p.block((0,-.223,1.047),(.119,.425,.095),BRIGHT)
        p.block((0,-.028,1.058),(.13,.101,.084),EMBER)
        p.drum(0,-.436,1.16,1.248,.115,STEEL,seg=6)
    def move(f):
        chuck.rotation_euler.x = -tau*f
        tool.location.x = .188+.375*cos(tau*f)
    return move


def roller(body,motion):
    foot(body,3)
    with Part(body,.024) as p:
        p.block((0,0,.483),(2.191,1.853,.411),IRON)
        for s in SIDES:
            p.block((s*.918,0,.949),(.369,1.293,1.248),TEAL)
            p.block((s*.918,0,1.631),(.455,1.347,.167),STEEL)
            p.block((s*.924,-.694,1.239),(.468,.201,.32),SAFFRON)
            p.drum(.927*s,0,1.719,1.914,.188,CU)
            p.drum(.927*s,0,1.906,2.02,.121,BRIGHT,seg=6)
            for t in SIDES:
                p.drum(s*.921,t*.468,1.684,1.78,.076,IRON,seg=6)
            p.rod((s*.647,-1.083,.604),(s*.647,1.058,.604),.058,STEEL)
        for y in (-1.124,-.906,.906,1.124):
            p.rod((-.596,y,.557),(.596,y,.557),.103,STEEL)
    for s in SIDES:
        tube(body,[(s*.976,.495,1.638),(s*1.208,.574,1.206),(s*1.228,-.688,.915),
                   (s*.731,-.878,.425)],.057)
    rolls=[]
    for s in SIDES:
        drum = rigid(motion,(0,s*.339,1.149))
        with Part(drum,.009) as p:
            p.rod((-.721,0,0),(.721,0,0),.387,STEEL)
            for t in SIDES:
                p.rod((t*.568,0,0),(t*.676,0,0),.399,GOLD)
            for i,a in enumerate(angles(6)):
                p.block((0,.379*cos(a),.379*sin(a)),(1.133,.035,.076),
                        INK if i%2 else BRIGHT,(a,0,0))
        rolls.append(drum)
    strip=assembly(motion)
    with Part(strip,.008) as p:
        p.block((0,-.611,.872),(.893,.961,.084),EMBER)
        p.block((0,-.693,.927),(.754,.634,.011),HOT)
    def move(f):
        for s, drum in zip(SIDES,rolls):
            drum.rotation_euler.x=s*tau*f/3
        strip.location.y=.167*cos(tau*f)
    return move


def crank(body,motion):
    foot(body,2)
    with Part(body,.017) as p:
        p.drum(0,-.074,.25,.563,.674,TEAL,.574)
        p.rim((0,-.074,.565),.564,.105,.085,STEEL)
        p.bolts(0,-.074,.601,.509,9,.037)
        p.drum(0,-.074,.583,.817,.144,BRIGHT)
    handle=rigid(motion,(0,-.074,.878))
    flywheel(handle,.604,6,SAFFRON)
    with Part(handle,.007) as p:
        p.drum(.506,0,.071,.265,.066,BRIGHT)
        p.drum(.506,0,.241,.566,.079,RED)
        p.drum(.506,0,.561,.62,.094,GOLD)
    def move(f):
        handle.rotation_euler.z=tau*f
    return move


def gearbox(body,motion):
    with Part(body,.011) as p:
        p.block((0,0,.213),(.825,.767,.245),TEAL)
        p.block((0,0,.346),(.687,.691,.076),INK)
        for x in SIDES:
            for y in SIDES:
                p.drum(x*.317,y*.292,.377,.432,.042,BRIGHT,seg=6)
    first = rigid(motion,(-.123,-.067,.422))
    second = rigid(motion,(.217,.094,.422))
    cog(first,(0,0,0),.249,16,SAFFRON,4)
    cog(second,(0,0,0),.131,8,BRIGHT,4)
    def move(f):
        first.rotation_euler.z = tau*f/4
        second.rotation_euler.z = -tau*f/2+pi/8
    return move


def tunnel(body,motion):
    with Part(body,.012) as p:
        p.drum(0,0,.041,.174,.447,IRON,seg=10)
        p.drum(0,0,.177,.22,.413,INK,seg=10)
        p.rim((0,0,.273),.407,.096,.117,SAFFRON,segments=12)
        p.bolts(0,0,.326,.359,8,.037)
    return lambda f: None


def clutch(body,motion):
    with Part(body,.012) as p:
        p.block((0,0,.156),(.736,.729,.226),TEAL)
        p.drum(0,0,.264,.433,.297,IRON)
        p.drum(0,0,.431,.496,.234,STEEL)
        p.drum(0,0,.492,.54,.164,SAFFRON,seg=8)
        p.block((0,0,.594),(.448,.093,.061),INK,(0,0,.784))
    return lambda f: None



def turbine(body,motion):
    # Tall, low-speed wind rotor with three tapered tips. A ladder and paired
    # braced access platforms differentiate it from the starter mast.
    foot(body,5,narrow=True)
    with Part(body,.029) as p:
        for s in SIDES:
            for t in SIDES:
                p.beam((s*2.08,t*2.042,.231),(s*.288,t*.19,3.46),.316,.276,TEAL)
                p.beam((s*2.0,t*2.021,.245),(-s*.986,t*.96,1.99),.119,.143,STEEL)
                p.block((s*2.051,t*2.037,.353),(.484,.5,.414),IRON)
                p.drum(s*2.051,t*2.037,.562,.683,.152,GOLD,seg=6)
            p.block((s*1.089,0,1.977),(.423,2.359,.193),IRON)
            p.rail((s*1.274,-1.141,2.326),(s*1.274,1.141,2.326))
            p.block((0,s*1.051,1.977),(2.203,.261,.193),STEEL)
        p.drum(0,0,.204,3.36,.465,STEEL,.273)
        p.drum(0,0,.134,.698,.889,TEAL,.714)
        for s in SIDES:
            p.rod((s*2.081,0,.24),(0,0,.24),.167,STEEL)
        p.rod((0,-2.064,.24),(0,0,.24),.167,STEEL)
        p.rod((0,-.72,3.434),(0,.864,3.434),.489,TEAL,.412)
        p.rod((0,.841,3.434),(0,1.275,3.434),.421,SAFFRON,.241)
        p.drum(0,0,2.429,2.636,.367,SAFFRON)
    with Part(body,.007) as p:
        for s in SIDES:
            p.rod((s*.182,-2,.163),(s*.182,-.329,3.015),.046,IRON)
        for i in range(12):
            y,z = -2+.143*i,.167+.246*i
            p.rod((-.19,y,z),(.19,y,z),.026,SAFFRON)
    rotor=rigid(motion,(0,-.827,3.434),ROTX)
    with Part(rotor,.017) as p:
        p.drum(0,0,-.24,.211,.405,IRON)
        p.drum(0,0,.217,.618,.359,BONE,.183)
        p.drum(0,0,.615,.732,.18,RED,.069)
        for a in angles(3):
            blade = assembly(rotor,turn=(0,0,a))
            with Part(blade,.012) as b:
                b.rod((.117,0,0),(.821,0,0),.118,BRIGHT)
                b.block((1.515,.051,0),(1.713,.351,.121),BONE,(.286,.031,-.099))
                b.block((1.091,.163,.031),(.825,.35,.135),TEAL,(.326,.031,-.099))
                b.block((2.18,-.04,-.014),(.248,.38,.127),RED,(.277,.031,-.099))
                b.block((.823,.09,.074),(.119,.447,.178),GOLD)
    def move(f):
        rotor.rotation_euler = (pi/2,-tau*f/3,0)
    return move
