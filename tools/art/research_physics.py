"""Optical surfaces, beam instruments and high-energy machines."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, ARC, AZURE, BEAM, BLUE, BONE, BRIGHT, BRONZE, CERULEAN, COBALT, CU,
    EMBER, EMERALD, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON, JADE,
    LEAF, LIME, OAK, PLASMA, PURPLE, RED, REFLEX, ROTX, ROTY, RUBY, SAFFRON,
    SCARLET, SIDES, STEEL, STONE, SULFUR, TANGERINE, TEAL, TURQUOISE, UV,
    VIOLET, Cast, angles, assembly, axis, barrel, bolt, flange, pipe_end,
    subject, tube,
)
from research_foundry import frost


def lens(root, radius, color=CERULEAN, frame=GOLD):
    with Cast(root,.018) as p:
        p.rim((0,0,0),radius,radius*.145,.264,frame,segments=64)
        p.rim((0,0,.131),radius*.912,radius*.055,.045,INK,segments=64)
        p.ball((0,0,0),(.891*radius,.891*radius,.281*radius),color,seg=48)
        p.ring((0,0,.148),.947*radius,.028,BRIGHT)
    r = radius
    tube(root,[(r*.66*cos(a),r*.66*sin(a),r*.21) for a in (1.168,1.51,1.834,2.251)],
         .029*radius,REFLEX)


@subject("er-optical-glassmaking", 22, 33, -1)
def heliostat(root):
    plate = assembly(root,(0,0,.87),(.692,0,-.177))
    with Cast(plate,.034) as p:
        p.block((0,0,0),(2.381,1.963,.23),IRON)
        for s in SIDES:
            for t in SIDES:
                p.block((s*.565,t*.446,.118),(1.062,.827,.139),ICE if s==t else CERULEAN)
        for i in range(3):
            p.block((i*.161-.312,-.198,.224),(.083,1.479,.038),REFLEX,(0,0,-.425))
        for x in SIDES:
            p.block((1.134*x,0,.128),(.116,1.976,.127),GOLD)
    with Cast(root,.034) as p:
        p.stack([(-.561,-.388,.749,IRON),(-.397,-.288,.643,GOLD),
                 (-.293,.725,.194,STEEL),(-.26,.049,.264,TEAL)])
        p.ball((-.456,.153,2.154),.289,HOT)
        for a in angles(8):
            p.rod((-.456+.36*cos(a),.153,2.154+.36*sin(a)),
                  (-.456+.526*cos(a),.153,2.154+.526*sin(a)),.044,FLARE)
        p.rod((-.332,.008,1.993),(.167,-.246,1.053),.041,HOT)
        p.rod((.167,-.246,1.053),(1.249,-.098,2.102),.049,FLARE)


@subject("er-practice-optical", 22, 29, 9)
def glass_blank(root):
    with Cast(root,.028) as p:
        for i,finish in enumerate((AZURE,TEAL,BRIGHT)):
            z = -.931+i*.247
            p.drum(.322,.147,z,z+.221,.989,finish)
            p.ring((.322,.147,z+.176),.972,.044,ICE)
        for s in SIDES:
            p.block((s*.889,.244,-.588),(.176,.387,.817),BRONZE)
            p.drum(s*.879,.238,-.239,-.071,.124,GOLD,seg=6)
    blank = assembly(root,(-.284,-.11,.674),(.744,0,-.085))
    lens(blank,1.103,CERULEAN,STEEL)
    with Cast(blank,.018) as p:
        p.rim((0,0,-.11),1.112,.205,.267,ICE,segments=64)
        for i in range(2):
            p.block((-.269+.173*i,-.091,.299),(.071,1.173,.027),REFLEX,(0,0,.43))


@subject("er-industrial-optics", 17, 19, 4)
def prism(root):
    face = assembly(root,(-.174,0,0),ROTX)
    with Cast(face,.026) as p:
        outline = [(-.996,-.687),(.989,-.687),(.021,1.126)]
        p.plate(outline,-.538,.454,CERULEAN)
        p.plate([(x*.937,y*.942) for x,y in outline],.445,.473,ICE)
        p.plate([(-.89,-.619),(-.271,-.618),(.02,.953)],.466,.498,TURQUOISE)
        p.plate([(-.112,-.609),(.893,-.609),(.425,.259)],.467,.503,AZURE)
        for i,(x,y) in enumerate(outline):
            p.rod((x,y,.465),(*outline[i-1],.465),.044,BRIGHT)
            p.rod((x,y,.469),(x,y,-.548),.068,GOLD)
        p.rod((-1.83,.603,.171),(-.319,.119,.171),.079,REFLEX)
        for i,light in enumerate([BEAM,HOT,LIME,BLUE,UV,PLASMA]):
            p.rod((.171,.076,.059),(1.717,.936-i*.334,-.108),.059,light,.089)
        p.block((0,-.812,-.013),(2.19,.218,1.181),IRON)
        p.block((0,-.774,.532),(2.079,.116,.151),GOLD)


def wafer(root,r=1.159):
    with Cast(root,.015) as p:
        p.stack([(-.151,-.035,r,IRON),(-.038,.001,r*.991,STEEL),
                 (-.009,.037,r*.958,AZURE)])
        for i in range(-4,5):
            for j in range(-4,5):
                if i*i+j*j > 16:
                    continue
                paint = [PURPLE,CERULEAN,AZURE,TURQUOISE][(i-j//2)%4]
                p.block((.21*r*i,.21*r*j,.049),(.188*r,.188*r,.023),paint)
        p.ring((0,0,.052),r*.951,.027,GOLD)


@subject("er-semiconductor-lithography", 27, 41, -6)
def lithography(root):
    wafer(root,1.293)
    with Cast(root,.015) as p:
        p.stack([(.574,.739,.12,INK,.222),(.726,.851,.265,GOLD),(.836,1.198,.294,STEEL),
                 (1.082,1.223,.365,IRON),(1.221,1.558,.393,PURPLE,.456),
                 (1.546,1.71,.497,IRON),(1.695,1.808,.453,BRIGHT)])
        p.drum(0,0,.071,.591,.033,PLASMA,.117)
        p.ring((0,0,1.024),.301,.044,VIOLET)
        p.ring((0,0,1.293),.404,.053,GOLD)
        for x in (0,.26,-.26):
            p.block((x,-.454,.101),(.104,.991,.046),BLUE if x else REFLEX)
        p.ball((0,0,.092),.131,REFLEX)


@subject("er-infinite-optical-energy", 27, 23, 23)
def resonator(root):
    for i,pos in enumerate((-1.27,-.426,.371)):
        frame = assembly(root,(pos,0,0),ROTY)
        r = .834-i*.121
        lens(frame,r, PURPLE if i==0 else AZURE,STEEL if i==1 else GOLD)
        with Cast(frame,.022) as p:
            p.rim((0,0,-.095),r*1.069,.126,.166,INK)
            for a in angles(4, pi/4):
                p.block((r*cos(a),r*sin(a),0),(.184,.173,.425),CU,(0,0,a))
    with Cast(root,.016) as p:
        p.rod((-1.409,0,0),(.317,0,0),.295,UV,.149)
        p.rod((.475,0,0),(1.593,0,0),.257,PLASMA,.035)
        p.ball((1.593,0,0),.128,REFLEX)
        for a in angles(6):
            p.rod((1.593,0,0),(1.593+.284*cos(a),0,.284*sin(a)),.054,BLUE,.006)
        for s in SIDES:
            p.rod((-1.317,-.402,s*.514),(.516,-.372,s*.368),.052,GOLD)
            p.rod((.392,0,s*.352),(1.593,0,0),.042,REFLEX,.009)


@subject("er-nuclear-fission", 27, 35, 0)
def fission(root):
    with Cast(root,.033) as p:
        p.drum(0,0,-.406,.526,.947,IRON,seg=8)
        p.drum(0,0,-.496,-.313,1.011,STEEL,seg=8)
        p.drum(0,0,-.291,.373,.964,SAFFRON,seg=8)
        p.rim((0,0,.521),1.043,.237,.231,BRIGHT,segments=8)
        p.bolts(0,0,.635,.879,8,.056,INK)
        for a in angles(8,pi/8):
            p.block((.91*cos(a),.91*sin(a),.042),(.113,.254,.636),INK,(.324,0,a))
        rods = [(0,0,1.974)] + [(.507*cos(a),.507*sin(a),1.23+.336*sin(a))
                                 for a in angles(6)]
        for x,y,h in rods:
            p.stack([(.423,h,.201,EMERALD),(h-.462,h-.105,.219,LIME),
                     (h-.122,h+.037,.226,IRON),(h+.026,h+.124,.171,BRIGHT)],x,y)
        for x in SIDES:
            p.block((x*.91,0,-.033),(.374,.456,.91),STEEL)
            p.block((x*.996,0,.013),(.244,.493,.43),CU)


@subject("er-superconductivity", -24, 25, -9)
def superconductor(root):
    with Cast(root,.028) as p:
        p.block((0,0,-.693),(1.972,1.108,.566),AZURE)
        for s in SIDES:
            p.stack([(-.797,-.393,.486,IRON),(-.431,.468,.414,STEEL),
                     (.448,.592,.476,ICE),(.578,.842,.425,CERULEAN if s>0 else SCARLET)],
                    .694*s,0)
            for i in range(5):
                p.ring((.694*s,0,-.362+.159*i),.423,.081,CU)
        p.stack([(1.154,1.221,.784,ARC),(1.187,1.364,.821,IRON),
                 (1.339,1.461,.754,BRIGHT)])
        p.ring((0,0,1.393),.783,.042,BLUE)
    for s in SIDES:
        tube(root,[(s*.763,-.093,.806),(s*.602,-.038,1.075),(s*.249,0,1.188)],.043,BLUE)
    frost(assembly(root,(0,-.692,-.303),(1.151,0,-.035)),.533)


@subject("er-particle-acceleration", 25, 43, -11)
def accelerator(root):
    with Cast(root,.021) as p:
        p.ring((0,0,0),1.265,.13,BRIGHT,segments=80)
        p.ring((0,0,.112),1.241,.065,PLASMA,segments=80)
        p.rod((-1.293,-1.253,.024),(1.632,-1.253,.024),.122,IRON)
        p.rod((-.756,-1.253,.146),(1.666,-1.253,.146),.053,PLASMA)
        for a in angles(8,pi/8):
            x,y=1.245*cos(a),1.245*sin(a)
            p.block((x,y,0),(.673,.573,.443),IRON,(0,0,a))
            p.block((x,y,.183),(.732,.451,.266),PURPLE,(0,0,a))
            p.block((x,y,.286),(.667,.136,.119),GOLD,(0,0,a))
        for x in (.625,1.021,1.393):
            p.rod((x,-1.253,.024),(x+.185,-1.253,.024),.232,CU)
        p.ball((1.711,-1.253,.109),.139,REFLEX)


@subject("er-nuclear-fusion", 15, 28, -3)
def fusion(root):
    with Cast(root,.028) as p:
        p.stack([(-.661,-.413,1.212,IRON),(-.531,-.405,1.228,GOLD),
                 (-.342,.788,.281,STEEL),(.724,1.016,.419,BRONZE,.555),
                 (.968,1.146,.586,BRIGHT),(1.138,1.214,.443,AZURE)])
        p.ring((0,0,.241),.856,.283,UV,segments=64)
        p.ring((0,0,.119),1.098,.057,REFLEX,segments=64)
        p.ring((0,0,.321),1.136,.091,PLASMA,segments=64)
        for i,a in enumerate(angles(10)):
            x,y = .858*cos(a),.858*sin(a)
            p.rim((x,y,.248),.647,.217,.159,CU,turn=(pi/2,0,a))
            p.rim((x,y,.248),.681,.133,.083,AMBER,turn=(pi/2,0,a))
            p.block((x*1.714,y*1.714,.204),(.189,.245,.558),
                    TEAL if i%2 else BRIGHT,(0,0,a))
        p.ring((0,0,.744),.336,.069,BLUE)
        p.bolts(0,0,1.145,.503,8,.054)
