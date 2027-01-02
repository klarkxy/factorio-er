"""Specialised productivity and character research, when available."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, ARC, AZURE, BEAM, BLUE, BONE, BRIGHT, BRONZE, CARMINE, CERULEAN,
    COBALT, CU, EMBER, EMERALD, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON,
    JADE, LEAF, LIME, OAK, PLASMA, PURPLE, RED, REFLEX, ROTX, ROTY, RUBY,
    SAFFRON, SCARLET, SIDES, STEEL, STONE, SULFUR, TANGERINE, TEAL, TURQUOISE,
    UV, VIOLET, Cast, angles, assembly, axis, barrel, bolt, flange, pipe_end,
    subject, tube, wheel,
)
from research_mechanics import rock
from research_systems import chip


@subject("health", 16, 19, -13)
def recovery(root):
    with Cast(root,.08) as p:
        p.block((0,0,0),(2.18,1.038,1.603),TEAL)
        p.block((0,0,.658),(2.206,1.081,.281),IRON)
        for x in SIDES:
            p.block((x*.911,0,0),(.157,1.136,1.653),BRIGHT)
            p.block((x*.559,-.539,.631),(.262,.194,.365),GOLD)
        p.block((0,-.529,-.051),(1.224,.178,1.172),BONE)
        p.block((0,-.631,-.041),(.372,.131,.953),EMERALD)
        p.block((0,-.631,-.041),(.951,.129,.369),EMERALD)
    tube(root,[(-.469,0,.784),(-.438,0,1.115),(.437,0,1.115),(.47,0,.784)],
         .113,STEEL)


@subject("asteroid-productivity", -25, 30, 18)
def asteroid(root):
    for x,y,z,r,paint in [(.147,.064,.09,.869,STONE),(-.426,-.271,.178,.513,IRON),
                          (.686,-.315,.099,.442,CU),(.119,.391,.602,.519,STEEL),
                          (-.915,-.099,.999,.197,BRIGHT),(.766,.131,1.157,.227,STONE),
                          (1.023,-.202,.766,.129,CU)]:
        rock(root,(x,y,z),r,paint)
    with Cast(root,.024) as p:
        p.stack([(-1.246,-.858,.391,IRON),(-1.133,-.967,.507,GOLD)])
        for s in SIDES:
            p.beam((0,0,-1.019),(s*1.002,0,-.471),.242,.29,STEEL)
            p.beam((s*1.002,0,-.471),(s*.985,0,.268),.217,.314,TANGERINE)
            p.rod((s*1.011,-.219,-.459),(s*1.011,.232,-.459),.233,INK)
            p.rod((s*1.011,-.236,-.459),(s*1.011,-.192,-.459),.153,GOLD,seg=6)
        for i in range(3):
            z = .718+i*.197
            p.rod((-.506,-.575,z),(-.797,-1.202,z+.627),.074,ARC,.023)


@subject("research-productivity", 24, 22, 0)
def samples(root):
    with Cast(root,.027) as p:
        for i,paint in enumerate([SCARLET,EMERALD,CERULEAN]):
            x = (i-1)*.898
            p.stack([(-.638,.416,.324,paint),(.404,.55,.352,GOLD),
                     (.554,.797,.339,ICE),(.761,.847,.374,BRIGHT),
                     (.836,.99,.277,OAK)],x)
            p.ball((x,0,-.616),(.324,.324,.303),paint)
            p.block((x-.071,-.316,.201),(.12,.077,.327),ENAMEL)
        for s in SIDES:
            p.block((1.394*s,0,-.383),(.158,.84,1.311),TEAL)
        p.block((0,0,-1.031),(3.143,1,.268),IRON)
        p.block((0,-.413,-.18),(2.988,.129,.207),GOLD)
        p.block((0,.413,-.18),(2.988,.129,.207),GOLD)
        for i in range(4):
            p.block(((i-1.5)*.908,0,-.18),(.104,.844,.218),BRIGHT)


@subject("processing-unit-productivity", 27, 39, 11)
def processors(root):
    for i,paint in enumerate([COBALT,AZURE,CERULEAN]):
        chip(assembly(root,((i-1)*.515,(i-1)*.209,i*.507),(0,0,-i*.039)),paint)


@subject("scrap-recycling-productivity", 23, 47, -11)
def scrap(root):
    for a in angles(3,.342):
        turn = assembly(root,turn=(0,0,a))
        with Cast(turn,.02) as p:
            p.plate([(1.023,-.923),(1.387,-.541),(1.353,.359),
                     (1.676,.359),(1.112,1.043),(.582,.389),
                     (.882,.381),(.923,-.429),(.682,-.824)],-.08,.131,EMERALD)
            p.block((1.136,-.02,.169),(.416,.106,.066),LEAF)
    with Cast(root,.022) as p:
        p.rim((0,0,.101),.639,.232,.337,IRON,segments=10)
        p.rim((0,0,.249),.601,.121,.129,STEEL,segments=10)
        p.block((.134,0,.294),(.879,.187,.17),BRONZE,(.26,.48,-.701))
        p.block((-.207,.026,.381),(.793,.139,.094),BRIGHT,(.13,-.563,.806))


@subject("steel-plate-productivity", 38, 23, 8)
def steel_load(root):
    with Cast(root,.031) as p:
        for i in range(5):
            p.block((0,0,-.778+i*.205),(2.539,1.456,.184),BRIGHT if i%2 else STEEL)
        for s in SIDES:
            x=.779*s
            p.block((x,0,-.854),(.227,1.613,.117),IRON)
            for side in SIDES:
                p.block((x,side*.749,-.396),(.149,.088,.92),SAFFRON)
                p.rod((x,side*.771,.047),(x,0,.429),.074,IRON)
            p.rod((x,0,.421),(0,0,1.036),.059,GOLD)
        p.rim((0,0,1.183),.312,.112,.192,SAFFRON,turn=ROTX)
        p.drum(0,0,1.422,1.65,.139,STEEL)


@subject("low-density-structure-productivity", 23, 35, 0)
def sandwich(root):
    with Cast(root,.012) as p:
        p.block((0,0,-.571),(2.451,1.731,.134),COBALT)
        p.block((0,0,-.462),(2.493,1.786,.108),BRIGHT)
        for i in range(5):
            for j in range(3):
                x,y = (i-2)*.452,(j-1)*.497+(i%2)*.235-.113
                p.rim((x,y,-.092),.277,.041,.631,AMBER,segments=6)
        p.block((0,.11,.689),(2.412,1.416,.073),IRON,(-.322,0,0))
        p.block((0,.114,.752),(2.433,1.408,.109),BRIGHT,(-.322,0,0))
        for x in SIDES:
            p.block((.931*x,.122,.866),(.177,1.407,.094),TEAL,(-.322,0,0))


@subject("plastic-bar-productivity", -38, 27, 12)
def plastic(root):
    with Cast(root,.031) as p:
        p.rod((0,.087,0),(0,1.113,0),.797,TEAL,.657)
        p.rod((0,.499,0),(0,.744,0),.796,IRON)
        p.rod((0,.908,0),(0,1.038,0),.776,GOLD)
        p.rod((0,-.066,0),(0,.27,0),.917,STEEL,seg=12)
        p.rod((0,-.097,0),(0,.07,0),.752,INK)
        for i in range(3):
            for s in SIDES:
                z,x = s*.183,(i-1)*.376
                length = 1.089+.259*((i+int(s>0))%3)
                p.block((x,-.5*length,z),(.339,length,.309),ENAMEL)
                p.block((x,-length+.056,z),(.336,.071,.306),ICE)
        for a in angles(8):
            x,z = .819*cos(a),.819*sin(a)
            p.rod((x,-.139,z),(x,-.045,z),.068,GOLD,seg=6)


@subject("rocket-fuel-productivity", 31, 30, -17)
def high_density_fuel(root):
    for i,(x,y) in enumerate([(-.536,.314),(.542,.314),(.015,-.612)]):
        tank = assembly(root,(x,y,.526 if i<2 else 0))
        barrel(tank,1.609,.478,TANGERINE,STEEL)
        with Cast(tank,.021) as p:
            p.stack([(1.672,1.846,.206,BRONZE),(1.781,1.938,.254,GOLD),
                     (1.913,1.984,.168,IRON)])
            p.rim((0,0,.676),.49,.043,.423,INK)
            for a in angles(8):
                p.block((.481*cos(a),.481*sin(a),.674),(.047,.196,.39),
                        SAFFRON,(.39,0,a))
            p.rim((0,0,1.182),.486,.037,.099,BONE)


@subject("rocket-part-productivity", 22, -28, -39)
def engine_cluster(root):
    with Cast(root,.026) as p:
        p.stack([(-.426,-.172,1.161,IRON),(-.215,.12,1.152,SCARLET),
                 (.111,.864,1.109,BONE),(.784,.981,1.17,STEEL)])
        for a in angles(10):
            p.block((1.039*cos(a),1.039*sin(a),.467),(.191,.133,.65),BRIGHT,(0,0,a))
        for a in angles(3,.293):
            x,y = .593*cos(a),.593*sin(a)
            p.drum(x,y,-1.179,-.363,.419,STEEL,.198)
            p.drum(x,y,-1.279,-1.109,.444,CU)
            p.drum(x,y,-1.303,-1.224,.378,INK)
            p.rim((x,y,-1.31),.274,.059,.057,ARC)
