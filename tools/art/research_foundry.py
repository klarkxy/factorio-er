"""Heat, steel and steam subjects for the research view."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, ARC, AZURE, BLUE, BONE, BRIGHT, BRONZE, CARMINE, CERULEAN, COBALT,
    CU, EMBER, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON, OAK, RED,
    REFLEX, ROTX, ROTY, SAFFRON, SCARLET, SIDES, STEEL, STONE, SULFUR, TEAL,
    TURQUOISE, Cast, angles, assembly, axis, barrel, bolt, flange, pipe_end,
    subject, tube,
)


def handwheel(root, r=.546, paint=SCARLET, spokes=5):
    with Cast(root,.02) as p:
        p.ring((0,0,0), r, r*.139, paint)
        for a in angles(spokes):
            p.block((.5*r*cos(a),.5*r*sin(a),0),(r,.14*r,.14*r),paint,(0,0,a))
        p.drum(0,0,-.11,.111,r*.245,IRON,seg=8)
        p.drum(0,0,.10,.155,r*.18,GOLD,seg=6)


def gauge(root, r=.59, sweep=.74, paint=GOLD, needle=SCARLET):
    dial = assembly(root,scale=(r,r,r))
    with Cast(dial,.024) as p:
        p.stack([(-.457,-.02,1,IRON),(-.13,.071,.99,paint),(.067,.094,.874,INK),
                 (.091,.1,.812,BONE)])
        p.ring((0,0,.06),.936,.076,paint)
        for i in range(13):
            a = pi*(1.24-i*.124)
            p.block((.684*cos(a),.684*sin(a),.129),
                    (.231 if i%3 == 0 else .138,.066,.044),
                    RED if i>=10 else IRON, (0,0,a))
        p.block((.25*cos(sweep),.25*sin(sweep),.168),(.88,.115,.055),needle,(0,0,sweep))
        bolt(p,(0,0,.18),.134,IRON)


@subject("er-alloy-smelting", 6, 23, -5)
def alloy(root):
    pour = assembly(root,(-.497,.268,1.31),(0,.87,0))
    with Cast(pour,.026) as p:
        p.stack([(-1.24,-.134,.646,IRON,.763),(-1.293,-1.127,.688,BRONZE),
                 (-1.139,-1.047,.673,STEEL),(-.692,-.51,.739,CU,.772),
                 (-.448,-.291,.763,TEAL),(-.19,-.134,.763,CARMINE),
                 (-.142,-.081,.696,HOT)])
        p.rim((0,0,-.164),.811,.117,.236,BRIGHT)
        p.ring((0,0,-.017),.758,.047,IRON)
        p.rod((0,-.867,-.577),(0,.859,-.577),.241,GOLD)
        p.rod((0,-.944,-.577),(0,-.802,-.577),.143,BRIGHT,seg=6)
    tube(pour,[(0,-.845,-.572),(-.866,-.72,.017),(-1.123,.017,.066),
               (-.866,.741,.017),(0,.845,-.572)],.077,STEEL)
    with Cast(root,.044) as p:
        p.block((.617,-.25,-.367),(1.722,1.022,.388),INK)
        p.block((.617,-.25,-.152),(1.818,1.099,.17),STEEL)
        p.block((.617,-.25,-.081),(1.582,.873,.115),CARMINE)
        p.block((.617,-.25,-.041),(1.437,.744,.082),HOT)
        for s in SIDES:
            p.block((.617+s*.756,-.25,-.386),(.148,1.05,.341),GOLD)
    tube(root,[(-.16,.225,.94),(.075,.152,.711),(.281,.04,.542),
               (.371,-.06,.278),(.416,-.178,.002)],.16,EMBER)
    tube(root,[(-.128,.11,.964),(.061,.006,.76),(.217,-.104,.544),
               (.286,-.186,.287),(.352,-.291,.006)],.082,FLARE)
    with Cast(root,0) as p:
        for x,y,z,r in [(.603,-.17,.354,.096),(.735,-.212,.222,.067),
                        (.261,-.453,.186,.071),(.954,-.014,.159,.052)]:
            p.ball((x,y,z),(r,r,r*1.3),HOT)


def girder(root, length, paint, edge):
    with Cast(root,.022) as p:
        p.block((0,0,0),(.163,length,.776),paint)
        for s in SIDES:
            p.block((0,0,s*.405),(.81,length,.13),edge)


@subject("er-practice-material", 44, 23, 1)
def structural_steel(root):
    for x,z in [(-.425,.02),(.425,.02),(0,.981)]:
        girder(assembly(root,(x,0,z)),2.859,IRON if x else COBALT,BRIGHT)
    with Cast(root,.017) as p:
        for y in (-.69,.79):
            p.block((0,y,1.49),(.915,.166,.069),SAFFRON)
            p.block((0,y,-.484),(1.81,.166,.069),SAFFRON)
            for s in SIDES:
                p.block((s*.884,y,.0),(.069,.166,.968),SAFFRON)
                p.beam((s*.883,y,.446),(s*.419,y,1.494),.086,.166,SAFFRON)
            p.block((.049,y,1.534),(.292,.247,.077),INK)
            p.block((.049,y,1.568),(.18,.25,.054),GOLD)


@subject("er-steam-engineering", 26, 24, 1)
def boiler(root):
    with Cast(root,.026) as p:
        p.rod((-1.178,0,.64),(1.089,0,.64),.656,TEAL)
        for x in (-1.109,-.64,.685,1.096):
            p.rod((x-.068,0,.64),(x+.068,0,.64),.708,CU)
            p.block((x,0,-.039),(.179,1.348,.139),IRON)
        p.stack([(1.06,1.796,.228,IRON),(1.28,1.41,.304,BRONZE),
                 (1.73,1.947,.229,BRIGHT,.337),(1.859,1.994,.339,BRONZE),
                 (1.98,2.012,.245,INK)],-.694,0)
        p.stack([(1.103,1.668,.247,GOLD),(1.615,1.724,.307,STEEL)],.29,0)
        p.rod((-.763,-.63,.464),(.754,-.63,.464),.157,GOLD)
        for x in (-.676,.664):
            p.rod((x-.062,-.63,.464),(x+.062,-.63,.464),.204,BRIGHT)
    end = assembly(root,(1.226,0,.64),ROTY)
    flange(end,.681,.188,IRON,10)
    gauge(assembly(root,(.332,-.312,1.681),(1.16,0,.043)),.417)
    tube(root,[(1.42,0,.638),(1.563,-.06,.584),(1.494,-.635,.436),
               (.682,-.63,.464)],.09,STEEL)
    tube(root,[(-.084,-.45,.928),(-.084,-.684,1.023),(-.859,-.624,1.017),
               (-.884,-.339,1.183)],.057,GOLD)


@subject("er-practice-fluid", 26, 28, 0)
def steam(root):
    with Cast(root,.023) as p:
        p.rod((-1.156,0,.106),(.959,0,.106),.386,CERULEAN)
        p.stack([(-.244,.257,.513,IRON),(.164,.567,.495,TURQUOISE,.343),
                 (.473,.632,.419,STEEL),(.612,.751,.298,GOLD)])
        p.rim((0,0,.761),.359,.087,.152,BRIGHT)
        p.drum(0,0,.739,.776,.28,INK)
        p.rod((0,-.355,.111),(0,-.573,.111),.209,GOLD)
    for s in SIDES:
        pipe_end(root,(1.116*s,0,.106),(s,0,0),.511,STEEL)
    gauge(assembly(root,(0,-.643,.14),(1.243,0,.14)),.451)
    # A narrow jet expands to a cluster of separate steam billows.
    with Cast(root,0) as p:
        p.drum(0,0,.769,1.302,.092,ICE,.203)
        for x,y,z,r in [(.052,.016,1.168,.217),(-.121,.039,1.386,.288),
                        (.235,.017,1.546,.338),(-.318,.015,1.701,.347),
                        (.018,.014,1.902,.413),(.466,.086,2.028,.326),
                        (-.449,.074,2.171,.191),(.147,.052,2.324,.141)]:
            p.ball((x,y,z),(r,r*.893,r*.935),ENAMEL,seg=24)
    tube(root,[(-.002,-.122,.773),(.014,-.164,1.063),(-.174,-.155,1.355)],.052,REFLEX)


@subject("er-fluid-handling", 31, 32, -13)
def water_valve(root):
    with Cast(root,.026) as p:
        p.rod((-1.223,0,0),(1.27,0,0),.386,CERULEAN)
        p.ball((0,0,0),(.656,.631,.595),TURQUOISE)
        p.stack([(.268,.457,.576,STEEL),(.45,.584,.552,IRON),
                 (.546,.763,.411,TEAL,.266),(.733,.859,.346,GOLD),
                 (.821,1.207,.116,BRIGHT)])
        p.bolts(0,0,.579,.473,9,.049)
        for s in SIDES:
            p.rod((s*.944,0,0),(s*1.029,0,0),.417,GOLD)
        p.rod((0,-.313,0),(0,-1.022,0),.376,TEAL)
    handwheel(assembly(root,(0,0,1.222)),.79)
    for s in SIDES:
        pipe_end(root,(1.34*s,0,0),(s,0,0),.566)
    pipe_end(root,(0,-1.079,0),(0,-1,0),.516,CERULEAN)


@subject("er-thermal-recovery", -27, 28, 9)
def heat_sink(root):
    with Cast(root,.026) as p:
        for i in range(8):
            z = i*.256
            p.block((0,0,z),(1.947,1.023,.102),STEEL if i < 5 else CU)
        for x in (-.881,.881):
            p.drum(x,.39,-.127,1.929,.104,IRON)
            p.drum(x,.39,1.928,2.007,.132,GOLD,seg=6)
    for i,finish in enumerate((TURQUOISE,CU,EMBER)):
        z = .162+i*.651
        tube(root,[(-1.231,.056,z),(-1.286,-.334,z),(-1.08,-.654,z),
                   (1.034,-.653,z),(1.243,-.496,z+.14),(1.079,-.656,z+.323),
                   (-1.031,-.646,z+.324),(-1.274,-.396,z+.324),
                   (-1.258,.073,z+.324)],.107,finish)
    for x,finish in [(-.454,CERULEAN),(.452,SCARLET)]:
        with Cast(root,.02) as p:
            p.stack([(1.756,2.18,.192,finish),(2.03,2.128,.23,GOLD)],x,0)
        flange(assembly(root,(x,0,2.213)),.309,.113,IRON,6)


def roller(root, z):
    with Cast(root,.023) as p:
        p.rod((-1.386,0,z),(1.386,0,z),.167,BRIGHT)
        p.rod((-.94,0,z),(.94,0,z),.371,STEEL)
        for s in SIDES:
            p.rod((.79*s,0,z),(.939*s,0,z),.379,GOLD)
            p.rod((.933*s,0,z),(1.224*s,0,z),.29,INK)
            p.rod((1.12*s,0,z),(1.271*s,0,z),.267,CU)
            p.rod((1.225*s,0,z),(1.409*s,0,z),.139,BRIGHT,seg=6)


@subject("er-continuous-metallurgy", 41, 29, 1)
def hot_rolling(root):
    with Cast(root,.028) as p:
        p.block((0,-.119,0),(1.438,3.116,.157),CARMINE)
        p.block((0,-.137,.047),(1.312,3.006,.089),EMBER)
        p.block((0,-.137,.065),(1.07,2.987,.073),HOT)
        for s in SIDES:
            for t in SIDES:
                p.block((s*1.106,t*.428,0),(.219,.216,1.968),IRON)
                p.drum(s*1.106,t*.428,.891,1.247,.118,BRIGHT)
                p.drum(s*1.106,t*.428,1.07,1.208,.177,GOLD,seg=6)
            for z in (-.874,.874):
                p.block((1.081*s,0,z),(.434,1.237,.236),TEAL)
    for z in (-.468,.468):
        roller(root,z)


@subject("er-infinite-thermal-metallurgy", 32, 32, -9)
def rolled_coil(root):
    coil = assembly(root,(0,0,.795),ROTY)
    with Cast(coil,.019) as p:
        p.rim((0,0,0),.984,.563,1.626,STEEL,segments=72)
        for i in range(6):
            r = .985-i*.0914
            p.rim((0,0,.816),r,.075,.042,BRIGHT if i%2 else STEEL,segments=72)
        p.rim((0,0,0),.432,.139,1.606,CARMINE,segments=72)
        p.rim((0,0,.839),.445,.126,.052,EMBER,segments=72)
        p.rim((0,0,.849),.409,.048,.052,HOT,segments=72)
        for z in (-.574,.567):
            p.rim((0,0,z),1.014,.065,.104,GOLD,segments=72)
    with Cast(root,.017) as p:
        p.block((0,-.844,-.179),(1.614,1.758,.075),SCARLET)
        p.block((0,-1.543,-.143),(1.594,.432,.081),EMBER)
        for s in SIDES:
            p.block((s*.571,-.881,-.127),(.104,1.77,.046),GOLD)


@subject("er-vacuum-metallurgy", 23, 26, 0)
def induction(root):
    with Cast(root,.024) as p:
        p.stack([(-1.162,-1.006,.921,INK),(-1.069,-.9,.931,STEEL),
                 (-.902,-.765,.796,BRONZE),(-.79,-.651,.777,IRON)])
        p.bolts(0,0,-.904,.862,10,.057)
        p.rim((0,0,-.637),.761,.093,.136,SAFFRON)
        p.drum(0,0,-.675,-.607,.631,EMBER)
        p.block((0,0,1.075),(1.019,.777,.726),CARMINE,(.148,.21,.343))
        p.block((0,0,1.139),(.947,.734,.675),HOT,(.148,.21,.343))
    for i in range(4):
        z = -.479+i*.271
        with Cast(root,.01) as p:
            p.ring((0,0,z),.697,.118,CU)
            p.ring((0,0,z+.099),.675,.045,EMBER if i>1 else SCARLET)
    for s in SIDES:
        tube(root,[(.73*s,.206,.34),(.939*s,.189,.341),(1.088*s,.183,.202),
                   (1.088*s,.224,-.619),(.748*s,.449,-.876)],.086,GOLD)
    with Cast(root,0) as p:
        for a in angles(6):
            p.ball((.671*cos(a),.61*sin(a),.778+.232*cos(3*a)),.064,FLARE)


def frost(root, r=1):
    flake = assembly(root,scale=(r,r,r))
    with Cast(flake,.022) as p:
        for a in angles(6,pi/2):
            x,y = cos(a),sin(a)
            p.block((x*.466,y*.466,0),(.95,.121,.114),ICE,(0,0,a))
            for s in SIDES:
                b = a+s*.814
                p.block((x*.511+.187*cos(b),y*.511+.187*sin(b),.007),
                        (.414,.123,.132),ENAMEL,(0,0,b))
        p.drum(0,0,-.07,.071,.277,TURQUOISE,seg=6)
        p.drum(0,0,.068,.11,.178,REFLEX,seg=6)


@subject("er-cryogenic-engineering", 24, 22, -11)
def cryostat(root):
    barrel(assembly(root,(-.34,0,-1.08)),2.231,.703,CERULEAN,STEEL)
    with Cast(root,.027) as p:
        p.stack([(1.226,1.507,.233,STEEL),(1.45,1.585,.29,INK),
                 (1.579,1.746,.166,GOLD)],-.34)
        p.rod((-.828,0,1.669),(.234,0,1.669),.106,BRIGHT)
        p.rod((-.937,0,1.669),(-.701,0,1.669),.139,SCARLET)
        p.rod((.164,0,1.669),(.354,0,1.669),.136,AZURE)
        for i in range(5):
            p.block((.656,.164,-.663+i*.354),(.902,.737,.117),BRIGHT)
    for y in (-.047,.391):
        tube(root,[(.051,y,1.008),(.654,y,1.043),(.844,y,.712),
                   (.836,y,-.696),(.742,y,-.918),(.173,y,-.892)],.098,TURQUOISE)
    frost(assembly(root,(.288,-.804,-.009),(1.102,0,.285)),1.096)
