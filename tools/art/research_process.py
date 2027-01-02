"""Chemistry, power storage, and open process illustrations."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, ARC, AZURE, BLUE, BONE, BRIGHT, CERULEAN, CU, EMERALD, ENAMEL, GLASS,
    GOLD, HOT, ICE, INK, IRON, JADE, LEAF, LIME, OAK, PURPLE, RED, REFLEX, ROTX,
    ROTY, SAFFRON, SCARLET, SIDES, STEEL, STONE, SULFUR, TANGERINE, TEAL,
    TURQUOISE, VIOLET, Cast, angles, assembly, barrel, bolt, flange, pipe_end,
    subject, tube,
)
from research_foundry import gauge
from research_mechanics import rock


def column(root, r, h, paint, bands):
    barrel(root,h,r,paint,STEEL)
    with Cast(root,.019) as p:
        p.stack([(h,h+.35,.124,CU),(h+.291,h+.393,.18,GOLD)])
        for z in bands:
            p.rim((0,0,z),r+.038,.068,.088,IRON)
            p.rim((0,0,z+.08),r+.044,.072,.086,AMBER)
            p.rim((0,0,z+.136),r+.144,.194,.073,STEEL)
        for x in (-.125,.125):
            p.drum(x,-r,0,h,.036,IRON)
        for i in range(int(h/.183)):
            p.rod((-.143,-r-.039,.118+i*.185),(.143,-r-.039,.118+i*.185),.025,BRIGHT)


@subject("er-distillation-processing", 25, 23)
def distillation(root):
    column(assembly(root,(-.422,0,0)),.488,2.829,EMERALD,[.779,1.882])
    column(assembly(root,(.813,-.041,0)),.39,1.752,BONE,[.826])
    tube(root,[(-.419,0,3.14),(-.384,.03,3.445),(.313,.03,3.441),
               (.417,.022,2.289),(.814,-.042,2.136)],.101,CU)
    tube(root,[(.875,-.312,1.1),(1.39,-.336,.927),(1.414,-.346,.193),
               (.758,-.446,.172)],.114,GOLD)
    tube(root,[(-.681,-.321,2.526),(-1.125,-.35,2.186),(-1.086,-.409,.543),
               (-.664,-.316,.273)],.093,STEEL)
    with Cast(root,.037) as p:
        p.block((.132,0,-.136),(2.566,1.27,.235),IRON)
        for x,y,z in [(-.419,0,3.14),(.814,-.042,2.133),(.435,.023,2.868)]:
            p.drum(x,y,z,z+.09,.171,IRON)


def crystal(root, pos, slope, length, radius, paint):
    stone = assembly(root,pos,slope)
    with Cast(stone,.014) as p:
        p.drum(0,0,-.144,length*.61,radius,paint,radius*.844,seg=5)
        p.drum(0,0,length*.603,length,radius*.84,paint,.026,seg=5)


@subject("er-practice-chemical", 14, 26, -4)
def sulphur(root):
    for x,y,z,r,color in [(.657,.112,-.139,.762,INK),(-.519,.114,-.132,.879,IRON),
                          (.032,-.586,-.216,.578,STONE),(-.858,-.619,-.113,.37,OAK),
                          (1.083,-.442,-.319,.412,STONE)]:
        rock(root,(x,y,z),r,color)
    for x,y,z,a,b,length,r,paint in [
        (-.396,.049,.02,.02,-.62,1.51,.442,SAFFRON),
        (.042,.257,.06,-.11,.17,2.06,.512,SULFUR),
        (.437,.042,.025,-.28,.824,1.291,.436,SULFUR),
        (-.367,-.32,.05,.31,-.236,1.127,.47,SULFUR),
        (.442,-.285,.11,.30,.414,.962,.392,SAFFRON),
        (-.85,-.259,.015,.28,-1.077,.841,.299,SULFUR),
        (.13,-.64,.02,.31,.28,.608,.249,SULFUR),
    ]:
        crystal(root,(x,y,z),(a,b,x),length,r,paint)


def atom(p, center, r, paint):
    x,y,z = center
    p.ball(center,r,paint,seg=32)
    p.ball((x-.341*r,y-.673*r,z+.635*r),r*.136,ENAMEL)


def molecule(root, points, r=.307, paint=EMERALD):
    with Cast(root,0) as p:
        for a,b in zip(points,points[1:]):
            p.rod(a,b,r*.328,BRIGHT)
        for i,point in enumerate(points):
            atom(p,point,r,paint if i%2 == 0 else BONE)


@subject("er-catalytic-chemistry", 19, 19, -7)
def catalyst(root):
    with Cast(root,.023) as p:
        p.stack([(-.928,-.746,.89,IRON,1.007),(-.762,-.627,1.018,BRIGHT),
                 (-.649,.069,.949,EMERALD,.641),
                 (.046,.169,.658,JADE,.59),(.142,.781,.614,ICE,.271),
                 (.756,1.286,.279,ICE),(1.087,1.264,.352,GOLD)])
        p.ring((0,0,-.687),.975,.048,STEEL)
        p.rim((0,0,1.31),.362,.094,.139,BRIGHT)
        p.drum(0,0,1.287,1.31,.264,TEAL)
        for i in range(4):
            y = i*.121-.914
            p.block((.084,y,-.478+i*.263),(.313 if i%2 == 0 else .213,.033,.06),ENAMEL)
        for x,y,z,r in [(.039,0,1.556,.12),(-.281,.098,1.822,.183),
                        (.271,.083,2.062,.103),(.496,-.611,-.337,.091),
                        (.526,-.514,-.138,.053)]:
            atom(p,(x,y,z),r,LIME)
    tube(root,[(-.561,-.607,-.533),(-.486,-.512,-.202),
               (-.406,-.363,.223)],.061,REFLEX)
    molecule(root,[(.696,-.235,-.498),(1.36,-.397,-.173),(1.141,-.27,.551)],
             r=.322,paint=LEAF)


@subject("er-industrial-biotech", -13, 21, -19)
def biotechnology(root):
    for s,color in [(-1,EMERALD),(1,TURQUOISE)]:
        tube(root,[(s*.641*cos(i*.328),s*.47*sin(i*.328),.152*i)
                   for i in range(23)],.134,color)
    with Cast(root,.018) as p:
        for i in range(1,22,2):
            x,y,z = .641*cos(i*.328),.47*sin(i*.328),.152*i
            p.rod((-x,-y,z),(0,0,z),.075,BONE)
            p.rod((0,0,z),(x,y,z),.075,LEAF)
            for s in SIDES:
                p.ball((s*x,s*y,z),.158,GOLD if i in (1,21) else LEAF)
    for point,angle,size in [((.602,-.105,1.025),.903,1.192),
                             ((-.233,-.388,.337),2.58,.93)]:
        leaf = assembly(root,point,(pi/2,-angle,0),scale=(size,size,size))
        with Cast(leaf,.019) as p:
            p.plate([(-.045,0),(.15,-.237),(.423,-.32),(.89,-.243),
                     (1.1,.023),(.72,.243),(.234,.197)],-.032,.027,LEAF)
            p.rod((0,0,.028),(1.02,0,.028),.043,EMERALD,.013)
            for s in SIDES:
                p.rod((.363,0,.043),(.639,.185*s,.043),.027,EMERALD,.013)


@subject("er-fine-polymer-chemistry", 26, 24, -3)
def polymer(root):
    barrel(assembly(root,(-.366,.165,0)),1.612,.879,TEAL)
    with Cast(root,.024) as p:
        p.stack([(1.724,1.949,.391,INK),(1.917,2.285,.309,STEEL),
                 (2.127,2.316,.348,GOLD)],-.366,.165)
        p.rim((-.366,.165,1.596),1.014,.264,.193,IRON)
        p.bolts(-.366,.165,1.714,.944,12,.071)
        for i in range(3):
            p.ring((-.366,.165,.353+i*.395),.877,.069,CU)
    tube(root,[(-.376,.083,2.294),(-.174,.08,2.62),(.692,.081,2.611),
               (.811,.092,2.313),(.831,.109,.558),(.222,.111,.495)],.097,BRIGHT)
    molecule(root,[(1.219,-.245,2.008),(.825,-.666,1.412),
                   (1.287,-.819,.831),(.856,-.956,.213),
                   (.234,-1.057,.581),(-.308,-1.118,.067)],r=.276,paint=PURPLE)


@subject("er-electrochemistry", 25, 29, 0)
def electrodes(root):
    with Cast(root,.041) as p:
        p.block((0,0,.306),(2.288,1.384,.597),IRON)
        p.block((0,0,.303),(2.334,1.406,.17),GOLD)
        p.block((0,0,.81),(2.103,1.229,.508),TEAL)
        p.block((0,0,1.027),(2.193,1.316,.116),TURQUOISE)
        p.block((0,0,1.021),(2.344,1.43,.089),STEEL)
        for i in range(6):
            x = -.869+i*.346
            p.block((x,0,1.391),(.197,1.05,.69),BRIGHT if i%2 else CU)
        for s in SIDES:
            x = .692*s
            paint = SCARLET if s>0 else CERULEAN
            p.block((x,0,1.806),(.79,1.16,.187),paint)
            p.stack([(1.86,2.127,.25,IRON),(2.09,2.219,.222,BRIGHT)],x)
            p.block((x,-.711,.226),(.367,.073,.099),ENAMEL)
            if s>0:
                p.block((x,-.711,.226),(.104,.075,.361),ENAMEL)
    for i in range(4):
        x = .304+i*.123
        with Cast(root,0) as p:
            p.ball((x,-.638,.52+i*.14),.066,BLUE)


@subject("er-infinite-chemical-synthesis", 14, 27, -16)
def synthesizer(root):
    # A pair of supply cylinders with a common blending head and product drop.
    for s,finish in [(-1,EMERALD),(1,SAFFRON)]:
        x = .517*s
        tank = assembly(root,(x,.05,0))
        barrel(tank,1.899,.466,finish,INK)
        with Cast(tank,.025) as p:
            p.stack([(1.967,2.187,.153,BRIGHT),(2.154,2.304,.214,GOLD)])
            for z in (.739,1.451):
                p.rim((0,0,z),.478,.074,.092,STEEL)
        tube(root,[(x,.05,2.23),(x,.061,2.623),(s*.368,-.37,2.59),
                   (.05,-.443,2.411)],.107,BRIGHT)
    with Cast(root,.024) as p:
        p.block((0,-.48,2.359),(.574,.494,.349),IRON)
        p.stack([(1.971,2.212,.183,GOLD,.256),(1.929,2.018,.207,CU)],0,-.491)
        p.drum(0,-.79,.792,1.739,.427,JADE,.024)
        p.ball((0,-.789,.829),(.427,.427,.408),EMERALD)
        p.ball((-.139,-1.097,.923),(.074,.044,.133),REFLEX)
        p.block((0,.036,.116),(2.09,1.116,.245),STEEL)
