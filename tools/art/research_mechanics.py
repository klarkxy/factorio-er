"""Motion, metalworking, bulk transport and early defence."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, AZURE, BLUE, BONE, BRIGHT, BRONZE, CARMINE, CERULEAN, COBALT, CU,
    EMBER, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON, OAK, RED, ROTX,
    ROTY, SAFFRON, SCARLET, SIDES, STEEL, STONE, SULFUR, TANGERINE, TEAL,
    TURQUOISE, Cast, angles, assembly, axis, bolt, flange, subject, tube, wheel,
)


def box_cargo(root, x, y, z, paint=TEAL):
    with Cast(root, .035) as p:
        p.block((x,y,z), (.89,.80,.76), paint)
        for s in SIDES:
            p.block((x+s*.29,y,z), (.114,.84,.8), GOLD)
            p.block((x,y,z+s*.327), (.92,.845,.095), BRIGHT)
        p.block((x,y-.428,z), (.315,.026,.15), INK)
        p.block((x,y-.45,z), (.16,.035,.115), SAFFRON)


@subject("er-continuous-logistics", 46, 45)
def conveyor(root):
    with Cast(root, .032) as p:
        p.block((0,0,0), (1.75,2.63,.59), IRON)
        for y in (-1.32, 1.32):
            p.rod((-1.03,y,0),(1.03,y,0), .37, INK)
        for i in range(8):
            y = i*.37-1.295
            p.block((0,y,.302), (1.71,.343,.187), INK)
            for s in SIDES:
                p.block((s*.705,y,.382),(.22,.285,.055),STEEL)
        for s in SIDES:
            p.block((s*.91,0,.012), (.176,2.77,.49), SAFFRON)
            for y in (-1.32, 1.32):
                p.rod((s*.82,y,0),(s*1.034,y,0), .296, GOLD)
                p.rod((s*1.032,y,0),(s*1.092,y,0), .213, IRON)
                p.rod((s*1.081,y,0),(s*1.13,y,0), .124, BRIGHT, seg=6)
        for y in (-.924,-.162):
            p.plate([(-.57,y+.08), (0,y-.29), (.57,y+.08),
                     (.57,y+.34),(0,y-.024),(-.57,y+.34)],.39,.46,SULFUR)
    box_cargo(root,0,1.00,.80,TURQUOISE)


@subject("er-mechanical-transmission", -23, 58, -7)
def gear_train(root):
    large = assembly(root,(-.59,-.2,0))
    small = assembly(root,(.99,.52,0),(0,0,.18))
    wheel(large, 1.095, 14, CU, GOLD, width=.44, spokes=6)
    wheel(small, .704, 9, STEEL, CERULEAN, width=.41, spokes=4)
    with Cast(large,.016) as p:
        p.rim((0,0,.234),.986,.067,.05,GOLD)
        p.rim((0,0,.231),.824,.069,.05,BRONZE)
        p.bolts(0,0,.228,.9,7,.046,BRIGHT)
    with Cast(root,.026) as p:
        p.rod((-.59,-.2,-.44),(.99,.52,-.44),.14,IRON)
        for x,y,r in [(-.59,-.2,.47),(.99,.52,.34)]:
            p.stack([(-.86,-.26,.19,STEEL),(-.69,-.46,r,IRON),
                     (-.5,-.40,r*.95,SCARLET), (-.41,-.30,r*.77,GOLD)],x,y)


@subject("er-water-power", 34, 25, 6)
def water_power(root):
    wheel_axle = assembly(root,(0,0,.18), ROTX)
    with Cast(wheel_axle,.024) as p:
        for s in SIDES:
            p.rim((0,0,s*.43),1.23,.14,.105,BRONZE)
            p.rim((0,0,s*.476),1.25,.077,.07,AMBER)
            for a in angles(8):
                p.block((.64*cos(a),.64*sin(a),s*.425),
                        (1.085,.145,.151), OAK, (0,0,a))
            p.bolts(0,0,s*.52,1.14,8,.049)
        for a in angles(16):
            p.block((1.29*cos(a),1.29*sin(a),0),(.441,.129,1.04),TEAL,(0,0,a))
            p.block((1.486*cos(a),1.486*sin(a),0),(.075,.161,1.08),TURQUOISE,(0,0,a))
        p.stack([(-.83,.92,.18,BRIGHT),(-.595,.572,.325,IRON),
                 (.568,.67,.31,GOLD),(.66,.78,.243,STEEL)])
        p.drum(0,0,.917,.98,.133,BRONZE,seg=6)
    with Cast(root,0) as p:
        for i in range(8):
            x = -.99+i*.28
            p.ball((x,-.38,-1.10+.12*sin(i)),(.36,.39,.18),CERULEAN)
            p.ball((x,-.62,-1.04+.11*sin(i)),(.24,.23,.12),TURQUOISE)
        for x,y,z,r in [(-1.45,-.46,-.47,.089),(-1.23,-.61,-.735,.071),
                        (1.03,-.75,-.73,.089),(1.27,-.66,-.40,.068)]:
            p.ball((x,y,z),(r,r,1.5*r),BLUE)
    tube(root,[(-1.42,-.54,-.82),(-.5,-.74,-1.02),(.41,-.68,-.87),
               (1.22,-.34,-.94),(1.59,-.08,-.61)],.077,ICE)


@subject("er-practice-thermal", 32, 36, 9)
def hot_plates(root):
    with Cast(root,.052) as p:
        for i,mat in enumerate((COBALT,STEEL,IRON,BRIGHT)):
            p.block((0,0,.19*i), (2.42,1.71,.18), mat,(0,0,.086*i-.13))
        p.block((-.26,.145,.84),(2.36,1.65,.26),CARMINE,(0,0,-.086))
        p.block((-.26,.145,.89),(2.225,1.54,.22),EMBER,(0,0,-.086))
        p.block((-.26,.145,.94),(1.73,1.09,.152),HOT,(0,0,-.086))
    # Long flat jaws grasp the stack at its right edge.
    tongs = assembly(root,(.78,-.43,.89),(0,-.09,-.58))
    with Cast(tongs,.021) as p:
        for s in SIDES:
            p.block((-.076,0,.165*s),(.53,.23,.094),IRON)
            p.beam((.15,0,.165*s),(.56,0,-.016*s),.125,.176,STEEL)
            p.beam((.548,0,0),(1.47,0,-s*.191),.119,.144,IRON)
            p.beam((1.16,0,-.129*s),(1.77,0,-s*.281),.15,.163,GOLD)
        p.rod((.564,-.18,0),(.564,.16,0),.135,INK)
        p.rod((.564,-.206,0),(.564,-.164,0),.092,BRIGHT,seg=6)
    for i in range(3):
        x = i*.44-.95
        tube(root,[(x,.58,1.09),(x+.103,.58,1.30),(x-.06,.58,1.59),(x+.055,.58,1.80)],
             .045,HOT if i == 1 else EMBER)


@subject("er-internal-combustion", 23, 25, -5)
def piston_pair(root):
    for s in SIDES:
        arm = assembly(root,(0,-s*.228,0),(0,.612*s,0))
        with Cast(arm,.034) as p:
            p.block((0,0,.66),(.28,.20,1.42),IRON)
            p.block((0,-.09,.67),(.11,.1,1.17),GOLD)
            p.stack([(1.16,1.88,.49,BRIGHT),(1.16,1.29,.512,CU),
                     (1.75,1.89,.512,GOLD),(1.85,1.94,.468,STEEL)])
            for z in (1.57,1.68,1.8):
                p.drum(0,0,z,z+.044,.512,INK)
            p.rod((0,-.54,1.39),(0,.54,1.39),.16,IRON)
            p.rod((0,-.552,1.39),(0,-.48,1.39),.095,BRIGHT,seg=6)
            p.rod((0,-.16,0),(0,.16,0),.36,STEEL)
    crank = assembly(root,(0,0,0),ROTX)
    with Cast(crank,.026) as p:
        p.stack([(-.98,.94,.18,STEEL),(-.63,-.39,.54,IRON),
                 (.38,.57,.54,IRON),(.555,.617,.50,SCARLET),
                 (.616,.73,.32,GOLD),(.722,.81,.225,BRIGHT)])
        p.bolts(0,0,.61,.427,8,.05)
        p.drum(0,0,.94,.956,.125,INK,seg=6)


@subject("er-flywheel-storage", -33, 17, -8)
def inertia(root):
    wheel_axle = assembly(root, (0,0,0), ROTX)
    with Cast(wheel_axle,.026) as p:
        p.rim((0,0,0),1.50,.39,.69,BRIGHT,segments=76)
        p.rim((0,0,0),1.534,.072,.34,IRON,segments=76)
        for z in (-.345,.345):
            p.rim((0,0,z),1.461,.298,.13,SCARLET,segments=76)
        p.rim((0,0,.39),1.21,.062,.059,GOLD)
        for a in angles(5,.19):
            p.block((.66*cos(a),.66*sin(a),0), (1.01,.235,.28),RED,(0,0,a))
            p.block((.68*cos(a),.68*sin(a),.14), (.79,.126,.11),SCARLET,(0,0,a))
            p.block((1.33*cos(a),1.33*sin(a),.418), (.289,.154,.036),BONE,(0,0,a))
        p.stack([(-1.08,.99,.18,BRIGHT),(-.41,.34,.445,IRON),(.30,.454,.408,AMBER),
                 (.445,.573,.298,STEEL),(.56,.74,.272,INK),(.724,.824,.243,GOLD)])
        p.bolts(0,0,.456,.36,7,.039)
        p.drum(0,0,.987,1.037,.126,IRON,seg=6)


def rock(parent, pos, r, paint=STONE):
    x,y,z = pos
    node = assembly(parent, (x,y,z),(.23+.65*y,.4*x,.3+x))
    with Cast(node,.025) as p:
        p.drum(0,0,-.49*r,.31*r,r,paint,.776*r,seg=6)
        p.drum(0,0,.308*r,.633*r,.776*r,paint,.401*r,seg=6)


@subject("er-mineral-beneficiation", 31, 38, -4)
def crushing(root):
    for s in SIDES:
        roll = assembly(root,(s*.63,0,.05),ROTX)
        with Cast(roll,.026) as p:
            p.stack([(-.97,.97,.48,IRON),(-1.02,-.85,.555,GOLD),
                     (.85,1.02,.555,SAFFRON),(1.016,1.062,.392,INK)])
            for a in angles(8, .18*s):
                for j in range(3):
                    b = a + j*.18
                    x,y = .54*cos(b),.54*sin(b)
                    p.block((x,y,(j-1)*.56),(.234,.195,.388), STEEL,(0,0,b+.23*s))
            p.drum(0,0,1.04,1.22,.206,BRIGHT,seg=6)
            p.bolts(0,0,1.054,.327,6,.04,GOLD)
    with Cast(root,.032) as p:
        for x in SIDES:
            p.block((x*1.25,0,.59),(.168,2.26,.89),TANGERINE,(0,.37*x,0))
            p.block((x*1.399,0,.981),(.205,2.38,.145),IRON)
        p.block((0,-1.1,-.62),(1.22,1.27,.116),STEEL,(.37,0,0))
    for x,y,z,r,finish in [(-.25,.04,.83,.55,STONE),(.49,.11,1.21,.396,BRIGHT),
                           (.02,-.02,1.765,.292,IRON),(-.29,-1.36,-.49,.21,BONE),
                           (.19,-1.18,-.47,.217,GOLD),(.07,-1.65,-.636,.145,STONE)]:
        rock(root,(x,y,z),r,finish)


def bearing(root, r=1.25):
    node = assembly(root,scale=(r,r,r))
    with Cast(node,.021) as p:
        for size,width in [(1.,.15),(.53,.148)]:
            p.rim((0,0,0),size,width,.389,IRON,segments=72)
            p.rim((0,0,.161),size+.005,width,.125,BRIGHT,segments=72)
            p.rim((0,0,-.163),size+.005,width,.125,STEEL,segments=72)
            p.rim((0,0,.226),size-.038,.024,.009,STEEL,segments=72)
        p.rim((0,0,.015),.85,.321,.057,BRONZE)
        for a in angles(12):
            p.ball((.695*cos(a),.695*sin(a),.08),.164,BRIGHT)
            b = a+pi/12
            p.block((.691*cos(b),.691*sin(b),.109),(.316,.091,.143),GOLD,(0,0,b))


@subject("er-precision-machining", 22, 57, -21)
def precision(root):
    bearing(root)
    # The micrometer screw bears on the outside of the machined ring.
    gauge = assembly(root, (0,.06,.45), (0,0,.25))
    with Cast(gauge,.028) as p:
        p.block((-.49,-1.45,-.23),(1.89,.224,.41),TEAL)
        p.block((-1.39,-.77,-.23),(.25,1.563,.396),TURQUOISE)
        p.block((-1.34,-.02,-.23),(.282,.265,.372),BRIGHT)
        p.block((.293,-1.46,-.23),(.396,.33,.49),STEEL)
        p.rod((-.057,-1.45,-.23),(1.376,-1.45,-.23),.133,GOLD)
        p.rod((.816,-1.45,-.23),(1.51,-1.45,-.23),.217,BRIGHT)
        for i in range(6):
            x = .96+i*.095
            p.rod((x,-1.45,-.23),(x+.042,-1.45,-.23),.232,IRON)


def muzzle(parent, a, b, radius=.13, color=STEEL):
    arm = axis(parent,a,b)
    length = sum((x-y)**2 for x,y in zip(a,b))**.5
    with Cast(arm,.019) as p:
        p.stack([(0,length,radius,color),
                 (.05,length*.38,radius*1.44,IRON),
                 (length*.34,length*.47,radius*1.54,GOLD),
                 (.82*length,.985*length,radius*1.39,IRON),
                 (.967*length,1.006*length,radius*1.44,BRIGHT)])
        p.drum(0,0,length*1.005,length*1.012,radius*.887,INK)


@subject("er-early-defense", 29, 24, 2)
def turret(root):
    with Cast(root,.037) as p:
        for row in range(2):
            for k in range(3):
                p.block(((k-1)*.848-.23+row*.344,0,row*.425), (.84,1.29,.414),
                        STONE if (k+row)%2 else BONE)
        p.stack([(.613,.788,.72,INK),(.74,.91,.657,GOLD),(.861,1.071,.58,IRON)])
        p.block((-.14,0,1.309),(1.26,1.12,.658),TEAL)
        p.block((-.34,0,1.649),(.965,1.18,.105),SAFFRON)
        for x in (-.681,-.041):
            for y in (-.403,.402):
                bolt(p,(x,y,1.699),.061)
        for i in range(3):
            p.block((.011+i*.151,-.562,1.316),(.085,.042,.246),INK,(.08,.18,0))
        for s in SIDES:
            p.rod((-.28,s*.463,1.307),(-.28,s*.636,1.307),.283,IRON)
            p.rod((-.28,s*.603,1.307),(-.28,s*.695,1.307),.162,BRIGHT,seg=6)
            muzzle(root,(.32,.26*s,1.285),(1.695,.26*s,1.672))


@subject("er-forced-airflow", -24, 14, 10)
def blower(root):
    face = assembly(root, turn=ROTX)
    with Cast(face,.023) as p:
        p.rim((0,0,-.13),1.39,.127,.556,IRON)
        p.rim((0,0,.146),1.411,.125,.125,TURQUOISE)
        p.rim((0,0,-.38),1.408,.125,.13,STEEL)
        for a in angles(8):
            p.block((1.363*cos(a),1.363*sin(a),-.16),(.145,.114,.413),BRIGHT,(0,0,a))
        p.stack([(-.485,.191,.384,STEEL),(.152,.275,.318,GOLD),(.269,.341,.208,INK)])
        p.drum(0,0,.335,.39,.139,BRIGHT,seg=6)
    for a in angles(6,.16):
        vane = assembly(face,(0,0,-.05),(0,0,a))
        with Cast(vane,.03) as p:
            p.plate([(.22,-.08),(.76,-.47),(1.09,-.47),(1.214,-.17),
                     (1.13,.168),(.62,.22),(.29,.115)],-.068,.044,TURQUOISE)
            p.plate([(.587,.158),(1.181,-.073),(1.141,.159),
                     (.62,.226)],.044,.084,ICE)
            p.block((.533,-.082,.055),(.46,.081,.045),CERULEAN,(0,0,-.31))


@subject("er-wind-megastructures", 23, 12, -5)
def wind(root):
    with Cast(root,.028) as p:
        p.stack([(-1.77,.02,.245,ENAMEL,.156),(-1.83,-1.662,.316,STEEL),
                 (-1.65,-1.436,.267,TANGERINE),(-1.45,-1.279,.249,TEAL)])
        p.rod((0,-.468,0),(0,.83,0),.252,STEEL,.185)
        p.rod((0,-.51,0),(0,-.21,0),.275,TEAL)
        p.ball((0,-.522,0),(.237,.246,.237),GOLD)
    for a in angles(3,.18):
        tip = assembly(root,(0,-.413,0),(pi/2,-a,0))
        with Cast(tip,.014) as p:
            p.plate([(.077,-.144),(.52,-.317),(2.00,-.105),
                     (2.00,.127),(.54,.265),(.09,.131)],-.059,.063,ENAMEL)
            p.plate([(1.53,-.176),(2.008,-.113),(2.007,.133),(1.53,.181)],
                    -.068,.074,SCARLET)
            p.block((.485,.014,.056),(.342,.343,.059),TURQUOISE)
            p.block((1.449,0,.062),(.106,.332,.026),TEAL)


@subject("er-high-speed-belts", 14, 49, -11)
def express_turn(root):
    with Cast(root,.022) as p:
        for i in range(10):
            a = i*pi/18
            for j,r in enumerate((.83,1.418,2.0)):
                x,y = r*cos(a),r*sin(a)
                p.block((x,y,0), (.58,r*.165,.41),INK,(0,0,a))
                if j == 1:
                    p.rod((x-.686*cos(a),y-.686*sin(a),-.013),
                          (x+.686*cos(a),y+.686*sin(a),-.013),.093,BRIGHT)
                else:
                    p.block((x,y,.21),(.15,.141*r,.08),TURQUOISE,(0,0,a))
        for r in (.55,2.263):
            for i in range(10):
                a = i*pi/18
                p.block((r*cos(a),r*sin(a),0), (.12,r*.18,.477),CERULEAN,(0,0,a))
    for a in (.163,.594,1.019,1.429):
        arrow = assembly(root,(1.42*cos(a),1.42*sin(a),.216),(0,0,a))
        with Cast(arrow,.025) as p:
            p.plate([(-.58,-.245),(0,.012),(.58,-.245),(.58,.017),(0,.277),
                     (-.58,.017)],0,.074,ENAMEL)
    for a in (0,pi/2):
        with Cast(root,.018) as p:
            p.rod((.57*cos(a),.57*sin(a),0),(2.276*cos(a),2.276*sin(a),0),.168,STEEL)
            p.rod((2.26*cos(a),2.26*sin(a),0),(2.378*cos(a),2.378*sin(a),0),.185,GOLD)


@subject("er-railway-transport", 34, 23, 0)
def locomotive(root):
    with Cast(root,.035) as p:
        p.block((0,0,.18),(1.41,3.33,.32),INK)
        p.block((0,0,.34),(1.57,3.35,.137),GOLD)
        p.block((0,-.16,.808),(1.208,2.873,.869),SCARLET)
        p.block((0,-.79,1.23),(1.19,1.552,.196),RED)
        p.block((0,.745,1.355),(1.32,1.233,1.02),TANGERINE)
        p.block((0,.736,1.80),(1.575,1.421,.187),IRON)
        p.block((0,.736,1.876),(1.462,1.318,.077),STEEL)
        for s in SIDES:
            p.block((s*.311,.117,1.474),(.53,.059,.425),GLASS)
            p.block((s*.67,.77,1.452),(.068,.773,.436),AZURE)
            p.block((s*.672,.77,1.598),(.09,.746,.067),TURQUOISE)
            p.block((s*.31,-1.617,.86),(.544,.097,.184),BONE)
            p.block((s*.374,-1.713,.221),(.206,.189,.216),BRIGHT)
            p.rod((s*.36,-1.6,1.056),(s*.36,-1.674,1.056),.10,FLARE)
        for y in (-1.16,-.68,.677,1.155):
            p.rod((-.761,y,-.035),(.761,y,-.035),.227,IRON)
            p.rod((-.821,y,-.035),(.821,y,-.035),.134,STEEL)
        for i in range(5):
            p.block((.616,-1.228+i*.202,.851),(.05,.139,.515),INK)
        p.stack([(1.276,1.515,.124,IRON),(1.49,1.614,.186,STEEL)],0,-.33)
        p.block((0,-1.69,.013),(1.47,.206,.16),RED)
        for s in SIDES:
            p.block((s*.493,-.06,-.317),(.146,3.797,.116),STEEL)


@subject("er-maritime-shipping", 38, 21, -4)
def freighter(root):
    with Cast(root,.055) as p:
        hull = [(-.774,1.87),(-.875,1.49),(-.879,-.98),(-.612,-1.665),
                (0,-2.18),(.612,-1.665),(.879,-.98),(.875,1.49),(.774,1.87)]
        p.plate([(x*.904,y*.948) for x,y in hull],-.478,.015,SCARLET)
        p.plate(hull,-.163,.469,AZURE)
        p.plate([(x*1.017,y*1.016) for x,y in hull],.388,.528,BRIGHT)
        p.plate([(x*.92,y*.94) for x,y in hull],.513,.576,TEAL)
        p.block((0,1.123,.932),(1.361,.846,.78),BONE)
        p.block((0,1.104,1.297),(1.553,.906,.225),GLASS)
        p.block((0,1.104,1.46),(1.54,.922,.118),ENAMEL)
        for s in SIDES:
            p.stack([(1.483,1.854,.151,TANGERINE),(1.823,1.973,.164,INK)],.371*s,1.278)
            p.block((s*.428,.658,1.338),(.049,.104,.267),BONE)
        p.drum(0,-1.484,.566,.781,.12,GOLD)
        for i,finish in enumerate((TANGERINE,TURQUOISE,RED)):
            y = i*.58-.98
            p.block((0,y,.824),(1.27,.533,.543),finish)
            for j in range(6):
                p.block((j*.207-.52,y,1.09),(.062,.503,.037),BRIGHT if j in (0,5) else finish)
        for s in SIDES:
            p.ball((s*.618,-1.501,-.219),(.289,.89,.133),BLUE)


@subject("er-aviation-logistics", -32, 44, -11)
def freighter_plane(root):
    fuselage = assembly(root,turn=ROTX)
    with Cast(fuselage,.022) as p:
        p.stack([(-1.94,-.484,.149,ENAMEL,.412),(-.484,1.023,.412,ENAMEL),
                 (1.016,1.39,.412,TURQUOISE,.359),(1.36,1.619,.363,AZURE,.276),
                 (1.56,1.796,.295,ENAMEL,.189)])
        p.ball((0,0,1.752),(.201,.196,.177),GOLD)
    with Cast(root,.037) as p:
        for s in SIDES:
            p.plate([(s*.16,-.745),(s*1.969,-.105),(s*1.966,.305),
                     (s*.16,.398)],-.079,.082,BRIGHT)
            p.plate([(s*1.536,-.285),(s*1.984,-.121),(s*1.979,.323),
                     (s*1.536,.333)],-.095,.099,SCARLET)
            p.plate([(s*.075,1.119),(s*.82,1.521),(s*.82,1.791),
                     (s*.076,1.761)],.017,.152,TEAL)
            x = .938*s
            p.rod((x,-.895,-.103),(x,.21,-.103),.22,TEAL,.133)
            p.rod((x,-.912,-.103),(x,-.754,-.103),.232,SAFFRON)
            p.rod((x,-.987,-.103),(x,-.902,-.103),.168,INK)
            p.ball((x,-.976,-.102),(.092,.12,.092),STEEL)
            for a in angles(3,.19):
                p.block((x+.212*cos(a),-.962,-.103+.212*sin(a)),
                        (.482,.048,.092),IRON,(0,-a,0))
        p.block((0,1.531,.411),(.139,.448,.861),SCARLET,(.391,0,0))


@subject("er-infinite-mechanical-drive", 18, 19, -36)
def auger(root):
    with Cast(root,.024) as p:
        p.stack([(-1.33,-.87,.059,STEEL,.314),(-.892,.811,.301,STEEL),
                 (.71,.991,.696,GOLD),(.967,1.207,.629,IRON),
                 (1.174,1.294,.606,STEEL),(1.27,1.639,.392,BRIGHT)])
        for a in angles(10):
            p.block((.633*cos(a),.633*sin(a),1.092),
                    (.072,.137,.196),SAFFRON,(0,0,a))
    # A broad, double-sided helical cutting flute.
    with Cast(root,0) as p:
        verts = []
        for i in range(99):
            t = i/98
            a = 5.64*pi*t
            z = .733-1.91*t
            r = .623-.405*t**4
            ring = [p.bm.verts.new((k*cos(a),k*sin(a),z+dz))
                    for k,dz in ((.133,-.116),(r,-.039),(r,.006),(.133,.042))]
            if verts:
                for j in range(4):
                    face = p.bm.faces.new([verts[j-1],verts[j],ring[j],ring[j-1]])
                    face.material_index = (STEEL,BRIGHT,AMBER,BRIGHT)[j]
            verts = ring
    for xyz,r,color in [((-.71,.19,-1.22),.461,COBALT),((.562,.16,-1.258),.488,STEEL),
                        ((-.014,-.412,-1.406),.402,IRON),((-.816,-.438,-.875),.188,GOLD)]:
        rock(root,xyz,r,color)
