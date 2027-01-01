"""Mechanical, logistics, equipment and laboratory upgrade families."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, ARC, AZURE, BEAM, BLUE, BONE, BRIGHT, BRONZE, CARMINE, CERULEAN,
    COBALT, CU, EMBER, EMERALD, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON,
    JADE, LEAF, LIME, OAK, PLASMA, PURPLE, RED, REFLEX, ROTX, ROTY, RUBY,
    SAFFRON, SCARLET, SIDES, STEEL, STONE, SULFUR, TANGERINE, TEAL, TURQUOISE,
    UV, VIOLET, Cast, angles, assembly, axis, barrel, bolt, flange, pipe_end,
    subject, tube, wheel,
)
from research_mechanics import bearing, box_cargo, rock
from research_foundry import gauge
from research_systems import drone


@subject("follower-robot-count", 13, 19, -9)
def companions(root):
    for x,y,z,k,angle in [(-.943,.291,.52,.738,.218),(.792,.608,.769,.711,-.176),
                          (.175,-.736,-.384,.939,-.031)]:
        unit = assembly(root,(x,y,z),(0,.018,angle),(k,k,k))
        drone(unit,RED,rotor=False)
        with Cast(unit,.024) as p:
            p.rod((0,0,.469),(0,0,.85),.051,STEEL)
            p.ball((0,0,.857),.122,BEAM)
            for s in SIDES:
                p.rod((s*.385,0,-.222),(s*.385,-.88,-.246),.147,IRON)
                p.rod((s*.385,-.812,-.246),(s*.385,-.953,-.246),.128,GOLD)


@subject("worker-robots-speed", -37, 20, -23)
def flying(root):
    drone(root,TURQUOISE,rotor=False)
    with Cast(root,.021) as p:
        for s in SIDES:
            p.rod((s*.729,.183,0),(s*.932,.699,0),.237,STEEL,.166)
            p.rod((s*.898,.609,0),(s*.941,.755,0),.188,AMBER)
            p.rod((s*.941,.708,0),(s*1.133,1.668,0),.148,ARC,.037)
            p.rod((s*.743,.738,.134),(s*.753,1.437,.171),.044,BLUE,.021)
            p.block((s*.842,-.071,.136),(.873,.192,.084),BRIGHT,(0,0,.526*s))
        for i in range(3):
            x = (i-1)*.427
            p.rod((x,.658,0),(x,1.874-.251*abs(i-1),0),.083,REFLEX,.019)


@subject("worker-robots-storage", 25, 23, 0)
def carriers(root):
    drone(assembly(root,(0,0,1.107)),SAFFRON,rotor=False)
    for s in SIDES:
        box_cargo(root,.469*s,0,.008,TEAL if s>0 else AZURE)
    with Cast(root,.021) as p:
        p.block((0,0,-.427),(2.056,.961,.122),IRON)
        for s in SIDES:
            p.beam((.973*s,-.089,-.387),(.812*s,.014,.976),.104,.097,BRIGHT)
            p.block((.964*s,-.064,-.388),(.178,.731,.183),SAFFRON)


@subject("inserter-capacity-bonus", 22, 23, 0)
def heavy_gripper(root):
    with Cast(root,.029) as p:
        p.stack([(-.816,-.574,.626,IRON),(-.632,-.471,.53,TEAL)],-.567,.27)
        for s in SIDES:
            p.beam((-.59,.254+s*.172,-.427),(-.993,.131+s*.172,.867),.261,.194,STEEL)
            p.beam((-.993,.131+s*.172,.867),(.911,-.08+s*.172,.747),.207,.19,SAFFRON)
        for x,y,z,r in [(-.589,.261,-.371,.268),(-.983,.129,.828,.314),
                        (.879,-.105,.713,.253)]:
            p.rod((x,y-.349,z),(x,y+.359,z),r,IRON)
            p.rod((x,y-.382,z),(x,y-.343,z),r*.673,AMBER,seg=6)
        for s in SIDES:
            p.beam((.937,-.082,.652),(.927+.624*s,-.079,.258),.141,.157,STEEL)
            p.beam((.939+.617*s,-.079,.285),(.939+.625*s,-.079,-.473),.109,.154,IRON)
            p.block((.943+.513*s,-.078,-.496),(.37,.306,.17),AMBER)
        for i in range(3):
            p.block((.944,-.113,-.322+i*.204),(1.046,1.157,.188),CU if i==1 else BRIGHT)


@subject("braking-force", 32, 28, -19)
def disc_brake(root):
    rotor = assembly(root,turn=ROTX)
    with Cast(rotor,.018) as p:
        p.stack([(-.49,-.172,1.121,IRON),(-.189,-.108,1.211,BRIGHT),
                 (-.101,.129,1.112,INK),(.081,.25,1.209,BRIGHT),
                 (.227,.406,.592,IRON),(.394,.539,.354,STEEL)])
        p.ring((0,0,.255),.693,.029,BRIGHT)
        p.rim((0,0,.536),.302,.154,.067,GOLD)
        p.bolts(0,0,.417,.479,6,.067)
        for a in angles(14):
            p.drum(.993*cos(a),.993*sin(a),.236,.266,.071,INK)
            p.drum(.822*cos(a+.103),.822*sin(a+.103),.231,.263,.05,INK)
        p.block((-.916,.25,.228),(.731,1.308,.607),SCARLET,(0,0,-.24))
        p.block((-.996,.258,.528),(.416,.733,.111),RED,(0,0,-.24))
        for s in SIDES:
            p.drum(-.89-.114*s,.25-.467*s,.522,.581,.093,BRIGHT,seg=6)


@subject("mining-productivity", 32, 33, -14)
def pick_and_ore(root):
    for x,y,z,r,color in [(-.596,-.337,-.295,.677,COBALT),
                           (.062,-.711,-.226,.629,STEEL),(.411,.09,.022,.797,CU),
                           (-.729,.42,-.315,.559,IRON),(.828,-.619,-.382,.489,BRONZE)]:
        rock(root,(x,y,z),r,color)
    pick = assembly(root,(-.203,-.394,.675),(0,.655,-.231))
    with Cast(pick,.022) as p:
        p.drum(0,0,-1.724,.775,.139,OAK)
        p.drum(0,0,-1.657,-1.056,.153,TEAL)
        p.block((0,0,.561),(.491,.426,.467),GOLD)
        for s in SIDES:
            p.rod((s*.103,0,.556),(s*.677,0,.439),.209,STEEL,.151,seg=6)
            p.rod((s*.618,0,.441),(s*1.153,0,.108),.17,BRIGHT,.027,seg=6)


@subject("transport-belt-capacity", 35, 35, -16)
def stacking(root):
    with Cast(root,.031) as p:
        p.block((0,0,-.017),(2.522,1.626,.234),TEAL)
        for s in SIDES:
            p.rod((s*1.233,-.819,.024),(s*1.233,.819,.024),.296,INK)
            p.rod((s*1.233,-.92,.024),(s*1.233,-.81,.024),.211,GOLD)
            p.block((0,.801*s,.014),(2.538,.104,.282),CERULEAN)
        for i in range(7):
            p.block((-1.011+i*.339,0,.193),(.302,1.517,.206),IRON)
        for i in range(3):
            for s in SIDES:
                p.block((s*.571,0,.416+i*.241),(.973,1.16,.216),
                        CU if s<0 else BRIGHT)


@subject("research-speed", 21, 27, -16)
def laboratory_timer(root):
    with Cast(root,.023) as p:
        for s in SIDES:
            p.drum(0,0,s*1.054,s*1.216,.914,TEAL)
            p.drum(0,0,s*1.182,s*1.313,.943,AMBER)
            p.drum(0,0,s*1.313,s*1.371,.714,STEEL)
            p.drum(0,0,s*.058,s*1.068,.104,ICE,.692)
        p.drum(0,0,-1.063,-.717,.701,TURQUOISE,.529)
        p.drum(0,0,-.722,-.398,.539,JADE,.021)
        p.drum(0,0,.131,.769,.169,TURQUOISE,.579)
        p.drum(0,0,.771,.819,.592,JADE,.583)
        p.drum(0,0,-.136,.136,.177,GOLD)
        p.rod((.051,-.168,.156),(.083,-.482,.668),.036,REFLEX)
        for a in angles(3,.337):
            x,y = .818*cos(a),.818*sin(a)
            p.drum(x,y,-1.071,1.063,.064,BRIGHT)
            for s in SIDES:
                p.drum(x,y,s*.873,s*1.072,.101,BRONZE)
                p.drum(x,y,s*1.251,s*1.364,.089,GOLD,seg=6)


def connector(root, color):
    with Cast(root,.023) as p:
        p.block((0,0,0),(1.944,1.524,.231),INK)
        p.block((0,0,.128),(1.893,1.456,.205),color)
        for i in range(7):
            x = -.719+i*.238
            p.block((x,-.803,0),(.143,.499,.175),GOLD)
            p.block((x,-.964,.069),(.147,.176,.072),AMBER)


@subject("speed-module", -27, 43, 11)
def speed(root):
    connector(root,CERULEAN)
    bearing(assembly(root,(0,.06,.363)),.675)
    with Cast(root,.023) as p:
        for i in range(3):
            x = -.602+i*.58
            p.plate([(x-.186,-.354),(x+.068,0),(x-.186,.422),
                     (x+.083,.422),(x+.34,0),(x+.076,-.354)],
                    .543,.624,ICE)


@subject("productivity-module", 31, 36, -9)
def productivity(root):
    connector(root,RED)
    with Cast(root,.021) as p:
        for i in range(3):
            x = -.516+i*.506
            p.block((x,0,.398+i*.162),(.382,.954,.356+i*.342),SCARLET)
            p.block((x,0,.587+i*.338),(.409,1.012,.148),BRIGHT)
            p.block((x,-.504,.454+i*.149),(.129,.067,.224+i*.275),AMBER)


@subject("efficiency-module", -27, 32, 6)
def efficiency(root):
    connector(root,EMERALD)
    for s in SIDES:
        block = assembly(root,(s*.367,.051,.628),(.736,-.279*s,-.728*s))
        with Cast(block,.026) as p:
            p.plate([(-.183,-.207),(-.348,.061),(-.227,.511),(0,.676),
                     (.273,.284),(.217,-.152),(0,-.374)],-.086,.101,LEAF)
            p.rod((0,-.412,.104),(0,.53,.104),.049,EMERALD,.019)
    with Cast(root,.02) as p:
        for x in (-.733,.733):
            for i in range(4):
                p.block((x,i*.246-.361,.331),(.393,.134,.196),BRIGHT)
        p.drum(0,0,.194,.496,.322,STEEL)
        p.ring((0,0,.423),.321,.056,GOLD)


@subject("quality-module", 21, 28, -7)
def metrology(root):
    connector(root,TURQUOISE)
    with Cast(root,.013) as p:
        p.stack([(.197,.317,.647,IRON),(.294,.424,.612,GOLD)])
        p.drum(0,0,.409,.94,.127,CERULEAN,.676,seg=8)
        p.drum(0,0,.921,1.293,.696,TURQUOISE,.369,seg=8)
        p.drum(0,0,1.287,1.308,.366,ICE,seg=8)
        p.ring((0,0,.942),.678,.035,ICE,segments=8)
        for a in angles(8):
            p.rod((.637*cos(a),.637*sin(a),.95),
                  (.361*cos(a),.361*sin(a),1.294),.018,BRIGHT)
        for s in SIDES:
            p.block((.719*s,0,.579),(.175,.302,.747),STEEL)
            p.block((.717*s,0,.916),(.232,.375,.197),GOLD)
        for a in angles(4):
            p.rod((-.178,-.194,1.313),(-.175+.269*cos(a),-.217,1.313+.326*sin(a)),
                  .089,REFLEX,.008)
