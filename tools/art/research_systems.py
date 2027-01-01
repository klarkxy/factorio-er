"""Electrical, control and workshop instrumentation research subjects."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, ARC, AZURE, BLUE, BONE, BRIGHT, BRONZE, CERULEAN, COBALT, CU, EMBER,
    EMERALD, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON, JADE, LEAF, LIME,
    OAK, PURPLE, RED, REFLEX, ROTX, ROTY, SAFFRON, SCARLET, SIDES, STEEL, STONE,
    SULFUR, TANGERINE, TEAL, TURQUOISE, UV, VIOLET, Cast, angles, assembly, axis,
    barrel, bolt, flange, pipe_end, subject, tube, wheel,
)
from research_foundry import gauge
from research_mechanics import bearing


def winding(root, r=.653, length=1.53, turns=9, paint=CU, core=IRON):
    with Cast(root,.021) as p:
        p.stack([(-length*.5,length*.5,r*.773,core),
                 (-length*.5-.216,-length*.5+.017,r*1.208,core),
                 (length*.5-.017,length*.5+.216,r*1.208,core)])
        for i in range(turns):
            z = length*((i+.5)/turns-.5)
            p.ring((0,0,z),r*.913,.482*length/turns,paint)
        for s in SIDES:
            p.rim((0,0,s*(length*.5+.15)),r*1.226,r*.116,.058,STEEL)
            p.drum(0,0,s*(length*.5+.186),s*(length*.5+.416),r*.479,BRIGHT)
            p.drum(0,0,s*(length*.5+.41),s*(length*.5+.451),r*.196,INK,seg=6)


def flash(root,color=SULFUR):
    with Cast(root,.026) as p:
        p.plate([(-.035,1.206),(.57,1.206),(.094,.226),(.658,.264),
                 (-.293,-1.193),(-.148,-.257),(-.641,-.271)],-.08,.083,color)


@subject("er-electrification", -29, 26, 15)
def electricity(root):
    winding(assembly(root,(-.297,.175,0),(0,-1.224,0)),.804,1.833,9)
    tube(root,[(-.499,-.473,.574),(-.719,-.54,.991),
               (-.956,-.398,1.406)],.086,CU)
    tube(root,[(.387,-.478,-.645),(.613,-.487,-1.013),
               (.931,-.394,-1.347)],.086,CU)
    flash(assembly(root,(.496,-.986,.095),(1.077,0,-.432)),SAFFRON)


@subject("er-practice-electrical", 39, 27, -4)
def alternator(root):
    housing = assembly(root, turn=ROTY)
    with Cast(housing,.023) as p:
        p.stack([(-.94,.736,.796,TEAL),(-1.136,-.932,.671,IRON,.816),
                 (-1.022,-.852,.829,STEEL),(.636,.839,.841,GOLD),
                 (.754,.991,.814,STEEL,.658),(.983,1.079,.537,IRON),
                 (1.072,1.288,.308,GOLD),(1.264,1.811,.219,BRIGHT)])
        for a in angles(16):
            p.block((.802*cos(a),.802*sin(a),-.112),(.207,.075,1.417),
                    TURQUOISE,(0,0,a))
        for a in angles(8,.11):
            p.block((.437*cos(a),.437*sin(a),1.078),(.118,.155,.074),CU,(0,0,a))
        p.bolts(0,0,.992,.595,8,.057)
        p.block((-.176,0,1.652),(.148,.082,.343),INK)
    with Cast(root,.026) as p:
        p.block((-.046,0,.883),(.842,.866,.384),GOLD)
        p.block((-.046,0,1.102),(.922,.964,.131),INK)
        p.block((-.046,0,1.184),(.839,.85,.068),SAFFRON)
        for s in SIDES:
            p.block((-.023,s*.596,-.714),(1.901,.438,.233),IRON)
            p.drum(.031,s*.247,1.176,1.345,.112,BRIGHT,seg=6)


def ceramic(parent, pos, height=.503, r=.147, paint=ICE):
    x,y,z = pos
    with Cast(parent,.014) as p:
        p.drum(x,y,z,z+height,.073,BRIGHT)
        for i in range(3):
            bottom=z+.046+i*height*.24
            p.drum(x,y,bottom,bottom+.16*height,r,paint,r*.66)
        p.drum(x,y,z+height-.087,z+height+.037,.093,GOLD)


@subject("er-electric-distribution", 17, 13, -5)
def pylon(root):
    with Cast(root,.019) as p:
        for s in SIDES:
            for t in SIDES:
                p.beam((s*.646,t*.369,0),(s*.121,t*.118,3.029),.175,.169,BRIGHT)
                p.block((s*.646,t*.369,.037),(.391,.414,.317),IRON)
            for a,b,z,k in [(.579,-.401,.262,.936),(.399,-.285,1.175,.813),
                            (.275,-.131,1.988,.691)]:
                p.beam((s*a,-.28,z),(-s*abs(b),-.196,z+k),.106,.109,STEEL)
        for z,width in [(1.608,1.164),(2.476,.936)]:
            p.block((0,0,z),(width*2,.468,.211),SAFFRON)
            for s in SIDES:
                p.beam((s*.327,0,z-.439),(s*width,0,z),.114,.118,TEAL)
                ceramic(root,(s*(width-.164),0,z+.067))
        p.block((0,0,3.022),(.531,.502,.178),IRON)
        ceramic(root,(0,0,3.094),.419,.132,TURQUOISE)
    for s in SIDES:
        tube(root,[(s*1.572,-.483,1.991),(s*1.014,0,2.154),
                   (s*.772,.08,2.188),(s*.772,.025,3.021),
                   (s*1.432,.243,2.832)],.057,CU)


def chip(root, paint=AZURE, wafer=GLASS):
    with Cast(root,.024) as p:
        p.block((0,0,0),(1.818,1.818,.341),INK)
        p.block((0,0,.133),(1.676,1.676,.227),paint)
        p.block((0,0,.206),(1.188,1.188,.173),GOLD)
        p.block((0,0,.278),(1.012,1.012,.136),wafer)
        for x in SIDES:
            for y in SIDES:
                p.block((x*.233,y*.221,.348),(.402,.391,.031),CERULEAN if x==y else COBALT)
        p.drum(-.704,-.704,.23,.272,.084,BRIGHT)
        for s in SIDES:
            for i in range(6):
                t = .265*i-.659
                p.block((t,s*.979,-.052),(.149,.454,.106),AMBER)
                p.block((s*.979,t,-.052),(.454,.149,.106),AMBER)
                p.block((t,s*1.183,-.159),(.159,.119,.253),BRIGHT)
                p.block((s*1.183,t,-.159),(.119,.159,.253),BRIGHT)


@subject("er-industrial-electronics", -34, 53, -5)
def integrated_processor(root):
    chip(root, CERULEAN)
    with Cast(root,.012) as p:
        for i in range(4):
            x = -.366+i*.226
            p.block((x,.111,.383),(.047,.606,.019),ARC)
        p.block((-.247,-.223,.382),(.292,.059,.027),BLUE)
        p.block((.112,-.136,.38),(.321,.071,.022),BLUE)


@subject("er-practice-control", 27, 54, -6)
def logic_board(root):
    with Cast(root,.025) as p:
        p.block((0,0,0),(2.734,1.914,.17),TEAL)
        p.block((0,0,.069),(2.683,1.874,.119),EMERALD)
        for i in range(9):
            p.block((-1.318,.182*i-.728,.057),(.228,.116,.157),GOLD)
        for i in range(5):
            y = i*.312-.61
            p.block((-.576,y,.149),(1.203,.059,.046),AMBER)
            p.drum(-1.081,y,.14,.204,.071,BONE)
        for y in (-.534,.448):
            p.block((.353,y,.213),(1.371,.479,.207),INK)
            for s in SIDES:
                for k in range(5):
                    p.block((-.133+k*.25,y+.249*s,.203),(.118,.169,.092),BRIGHT)
            p.block((.299,y,.317),(.86,.093,.034),STEEL)
        for x,y in [(.9,-.014),(-.81,.025)]:
            p.stack([(.141,.484,.176,CERULEAN),(.44,.519,.179,BRIGHT)],x,y)
        for x in SIDES:
            for y in SIDES:
                bolt(p,(1.236*x,.821*y,.133),.071)


@subject("er-oni-automation", -24, 18, -11)
def controller(root):
    gauge(assembly(root,(0,-.08,.119),(1.311,0,.015)),1.162,.649)
    with Cast(root,.03) as p:
        p.block((0,.277,-.906),(1.384,.621,.469),TEAL)
        p.block((0,.262,-1.201),(1.239,.791,.194),IRON)
        for s in SIDES:
            p.stack([(-1.47,-1.213,.181,GOLD),(-1.497,-1.409,.216,STEEL)],s*.393,.181)
    tube(root,[(-.387,.181,-1.426),(-.566,.083,-1.779),
               (-1.104,.034,-1.591),(-1.293,.153,-1.037),(-.943,.368,-.55)],.081,SCARLET)
    tube(root,[(.391,.181,-1.426),(.543,.083,-1.779),
               (1.134,.034,-1.591),(1.257,.153,-1.037),(.949,.368,-.55)],.081,TURQUOISE)


@subject("er-sequence-control", 27, 32, 9)
def camshaft(root):
    cam = assembly(root, turn=ROTY)
    with Cast(cam,.032) as p:
        p.drum(0,0,-1.671,1.661,.179,BRIGHT)
        for s in SIDES:
            p.drum(0,0,s*1.197,s*1.419,.393,IRON)
            p.drum(0,0,s*1.294,s*1.456,.329,GOLD)
        for i,color in enumerate([EMERALD,SAFFRON,SCARLET,TURQUOISE]):
            x = i*.586-.88
            a = pi*.555*i
            p.drum(.181*cos(a),.181*sin(a),x-.138,x+.135,.546,color)
            p.drum(.181*cos(a),.181*sin(a),x+.111,x+.173,.511,BRIGHT)
            p.drum(0,0,x-.226,x-.144,.223,IRON)
    with Cast(root,.023) as p:
        p.block((0,-.743,-.562),(2.57,.45,.511),IRON)
        for i,offset in enumerate([.134,.515,.035,.231]):
            x = i*.586-.88
            p.block((x,-.847,-.243),(.408,.355,.24),TEAL)
            p.drum(x,-.802,-.241,offset,.11,BRIGHT)
            p.rod((x-.147,-.706,offset),(x+.147,-.706,offset),.146,GOLD)
            p.block((x,-.98,-.435),(.195,.043,.103),JADE if i==1 else BONE)


@subject("er-industrial-modules", 26, 39, -4)
def tool_rack(root):
    with Cast(root,.031) as p:
        p.block((0,0,-.221),(2.734,1.47,.466),IRON)
        p.block((0,0,-.018),(2.802,1.523,.207),STEEL)
        for i,paint in enumerate((AZURE,RED,EMERALD)):
            x = -.826+i*.826
            p.block((x,-.043,.17),(.752,1.305,.189),INK)
            p.block((x,-.061,.26),(.699,1.181,.161),paint)
            for k in range(3):
                p.block((x+(k-1)*.182,-.762,-.168),(.086,.117,.352),GOLD)
            p.block((x,.392,.408),(.466,.263,.194),BRIGHT)
        p.drum(0,-.153,.289,.714,.176,BRIGHT)
        p.drum(0,-.153,.664,1.069,.28,CU,seg=6)
        for s in SIDES:
            p.block((.177*s,-.153,1.038),(.144,.364,.151),GOLD,(0,.131*s,.26))
        for i in range(4):
            p.block((.826,-.148,.409+i*.147),(.49,.555,.118),BONE)
        p.block((.821,-.148,.668),(.139,.58,.73),BRONZE)
    bearing(assembly(root,(-.826,-.163,.647),(.857,0,0)),.407)


def drone(root, paint=SAFFRON, rotor=True):
    with Cast(root,.024) as p:
        p.ball((0,0,.124),(.694,.648,.498),paint)
        p.block((0,-.524,.104),(1.034,.352,.441),IRON)
        p.block((0,-.716,.106),(.766,.103,.254),GLASS)
        p.block((0,-.781,.136),(.609,.053,.119),BLUE)
        p.stack([(.485,.716,.203,IRON),(.648,.821,.113,BRIGHT)])
        if rotor:
            for s in SIDES:
                p.block((.567*s,.0,.802),(1.107,.172,.079),INK,(0,0,.088))
                p.block((1.079*s,.0,.806),(.234,.196,.091),TANGERINE)
            p.drum(0,0,.747,.924,.161,GOLD,seg=6)
        for s in SIDES:
            x = .776*s
            p.block((x*.846,0,.104),(.518,.227,.203),STEEL)
            p.stack([(-.203,-.056,.235,IRON),(-.087,.229,.293,paint),
                     (.139,.257,.298,GOLD),(.25,.359,.207,STEEL)],x)
            p.drum(x,0,.358,.39,.137,GLASS)


@subject("er-field-robotics-grid", 29, 23, 7)
def construction(root):
    drone(root)
    with Cast(root,.027) as p:
        p.stack([(-.557,-.26,.213,STEEL),(-.681,-.478,.369,TEAL)])
        for s in SIDES:
            p.beam((s*.3,0,-.569),(s*.651,0,-.927),.181,.222,IRON)
            p.beam((s*.651,0,-.927),(s*.312,0,-1.248),.178,.22,GOLD)
            p.rod((s*.573,-.17,-.944),(s*.573,.167,-.944),.173,SAFFRON)
            p.rod((s*.573,-.196,-.944),(s*.573,-.15,-.944),.086,BRIGHT,seg=6)


@subject("er-exosuit-engineering", 19, 13, 0)
def powered_armour(root):
    with Cast(root,.071) as p:
        p.block((0,0,.188),(1.688,.868,1.117),IRON)
        p.block((0,0,-.617),(1.09,.785,.79),INK)
        for z in (-.851,-.638,-.425):
            p.block((0,-.372,z),(1.103,.229,.161),STEEL)
        for s in SIDES:
            p.block((s*.461,-.442,.222),(.889,.263,.681),TEAL,(0,.218*s,.162*s))
            p.block((s*1.139,-.091,.537),(.762,1.083,.693),SAFFRON,(0,.31*s,0))
            p.block((s*1.143,-.121,.383),(.813,1.084,.19),STEEL,(0,.31*s,0))
            p.rod((s*1.181,0,.266),(s*1.216,0,-.479),.274,IRON)
            p.rod((s*1.216,0,-.303),(s*1.239,0,-.859),.336,TEAL)
            p.rod((s*1.239,0,-.798),(s*1.239,0,-.923),.344,GOLD)
            p.block((s*1.239,-.062,-1.079),(.492,.632,.384),IRON)
            p.block((s*1.131,-.638,.653),(.311,.066,.098),BONE,(0,.31*s,0))
        p.ball((0,-.076,1.087),(.499,.482,.532),STEEL)
        p.block((0,-.437,1.071),(.828,.311,.445),INK)
        p.block((0,-.611,1.124),(.698,.121,.16),BLUE)
        p.block((0,-.596,.886),(.276,.215,.241),GOLD)
        p.ball((0,-.084,1.419),(.522,.499,.237),SAFFRON)
        p.block((0,-.293,1.418),(1.063,.761,.104),SAFFRON)
    with Cast(root,.023) as p:
        for s in SIDES:
            p.block((s*.474,-.604,.174),(.449,.109,.125),ICE,(0,.163*s,0))
            tube(root,[(s*.73,-.424,-.126),(s*.885,-.452,-.597),
                       (s*.725,-.444,-.921),(s*.446,-.464,-.906)],.082,CU)


@subject("er-infinite-research-coordination", -16, 47, 0)
def disciplines(root):
    with Cast(root,.018) as p:
        p.stack([(-.393,-.191,1.167,IRON),(-.243,-.036,1.073,TEAL),
                 (-.101,.071,.871,STEEL),(.066,.151,.831,GOLD)])
        p.rim((0,0,.149),.711,.093,.126,INK)
        p.ball((0,0,.166),(.639,.639,.738),CERULEAN)
        p.ball((-.282,-.395,.66),(.162,.117,.139),BLUE)
        for i in range(4):
            a = pi/4*i
            p.rim((0,0,.186),.696,.046,.057,BRIGHT,turn=(pi/2,0,a))
    # Each socket represents a different research discipline feeding the lab.
    for a,color in zip(angles(8,pi/8),[SAFFRON,TANGERINE,SCARLET,TURQUOISE,
                                     LEAF,CERULEAN,EMERALD,PURPLE]):
        bank = assembly(root,(1.124*cos(a),1.124*sin(a),.056),(0,0,a))
        with Cast(bank,.019) as p:
            p.block((.111,0,0),(.942,.677,.316),IRON,(0,-.41,0))
            p.block((.083,0,.156),(.837,.606,.183),color,(0,-.41,0))
            p.block((.088,0,.28),(.421,.403,.113),color,(0,-.41,0))
            p.block((.212,0,.388),(.082,.296,.045),GOLD,(0,-.41,0))
            for i in range(3):
                p.block((-.344,.147*(i-1),.085),(.119,.088,.092),GOLD)
