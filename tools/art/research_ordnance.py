"""Distinct illustrations for the military unlocks and weapon research families."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, ARC, AZURE, BEAM, BLUE, BONE, BRIGHT, BRONZE, CARMINE, CERULEAN,
    COBALT, CU, EMBER, EMERALD, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON,
    JADE, LIME, OAK, PLASMA, PURPLE, RED, REFLEX, ROTX, ROTY, RUBY, SAFFRON,
    SCARLET, SIDES, STEEL, STONE, SULFUR, TANGERINE, TEAL, TURQUOISE, UV,
    VIOLET, Cast, angles, assembly, axis, barrel, bolt, flange, pipe_end,
    subject, tube,
)
from research_field import flame
from research_physics import lens
from research_process import atom
from research_systems import ceramic


def cartridge(root, color=CU, case=AMBER):
    with Cast(root,.012) as p:
        p.stack([(-.705,-.609,.226,case),(-.622,-.529,.183,BRONZE),
                 (-.562,.207,.223,case,.214),(.186,.312,.213,case,.141),
                 (.301,.37,.148,case),(.346,.535,.137,color),
                 (.523,.827,.14,color,.018)])
        p.drum(0,0,-.712,-.704,.104,STEEL)


@subject("military", 33, 24, 34)
def infantry(root):
    with Cast(root,.03) as p:
        p.block((-.249,0,.042),(1.632,.534,.626),TURQUOISE)
        p.block((-.191,0,.355),(1.712,.59,.144),STEEL)
        p.block((-.714,0,-.487),(.388,.432,.971),BRONZE,(0,.266,0))
        p.block((-.353,0,-.309),(.438,.123,.084),IRON)
        p.block((-.151,0,-.188),(.093,.126,.362),IRON)
        p.block((.246,0,-.643),(.443,.421,1.149),IRON,(0,-.141,0))
        p.block((.292,0,-.854),(.453,.373,.157),AMBER,(0,-.141,0))
        p.block((.832,0,.077),(.729,.351,.306),BRONZE)
        p.rod((.931,0,.159),(1.81,0,.159),.109,IRON)
        for i in range(4):
            x = 1.083+i*.131
            p.rod((x,0,.159),(x+.063,0,.159),.164,STEEL)
        p.rod((1.646,0,.159),(1.863,0,.159),.154,INK)
        p.block((-1.38,0,-.013),(.812,.304,.251),IRON)
        p.block((-1.781,0,-.157),(.331,.481,.727),CU)
        p.block((-.268,-.272,.068),(.679,.078,.156),AMBER)
        for x in (-.665,.267):
            p.rod((x,-.308,.119),(x,-.246,.119),.084,BRIGHT,seg=6)


def grenade(root, paint=TEAL):
    with Cast(root,.018) as p:
        p.ball((0,0,.041),(.755,.755,.915),INK)
        for i,r in enumerate((.564,.745,.793,.731,.568)):
            z = -.576+i*.315
            for a in angles(9,.15):
                p.block((r*cos(a),r*sin(a),z),(.149,.612*r,.264),paint,(0,.204*(2-i),a))
        p.stack([(.755,.945,.384,IRON),(.884,1.098,.277,GOLD)])
        p.block((.221,0,1.173),(1.01,.309,.167),BRIGHT)
        p.block((.879,0,.717),(.154,.312,1.057),STEEL,(0,-.379,0))
        p.rim((-.511,.014,1.294),.354,.066,.084,GOLD,turn=ROTX)


@subject("military-2", 27, 24, -13)
def grenades(root):
    grenade(root)
    cartridge(assembly(root,(-.853,-.444,-.192),(0,-.439,0)),SCARLET,BRIGHT)


@subject("military-3", 28, 31, 5)
def capsules(root):
    for s,color,glow in [(-1,EMERALD,LIME),(1,PURPLE,PLASMA)]:
        node = assembly(root,(.527*s,s*.192,0),(0,.374*s,.08*s))
        with Cast(node,.02) as p:
            p.stack([(-.934,-.722,.513,IRON),(-.792,-.641,.529,STEEL),
                     (-.637,.524,.448,color),(.505,.655,.504,GOLD),
                     (.623,.83,.48,IRON,.366)])
            p.ball((0,0,.799),(.369,.369,.288),glow)
            p.ring((0,0,.794),.382,.048,BRIGHT)
            for a in angles(5):
                p.block((.444*cos(a),.444*sin(a),-.046),(.09,.104,1.19),
                        IRON,(0,0,a))
            for z in (-.379,.279):
                p.ring((0,0,z),.452,.053,glow)
        for i in range(2):
            with Cast(node,0) as p:
                atom(p,(-.153+i*.377,.032,1.246+i*.273),.112+i*.038,glow)


@subject("military-4", 33, 24, 3)
def cluster(root):
    # A cluster casing split open around its smaller charges.
    with Cast(root,.029) as p:
        p.drum(0,0,-1.013,-.548,.681,RED,.91,seg=10)
        p.rim((0,0,-.451),.919,.091,.261,STEEL,segments=10)
        for a in angles(5):
            x,y = cos(a),sin(a)
            p.beam((.832*x,.832*y,-.492),(1.291*x,1.291*y,.068),
                   .447,.275,SCARLET)
        p.drum(0,0,-.547,-.346,.753,INK)
    for i,a in enumerate(angles(5)):
        child = assembly(root,(.717*cos(a),.738*sin(a),.441+.221*(i%2)),
                         (-.44*sin(a),.44*cos(a),a),(.363,)*3)
        grenade(child,SAFFRON)
    grenade(assembly(root,(0,0,1.119),(0,.103,0),(.463,)*3),RED)


@subject("physical-projectile-damage", 24, 22, -53)
def armour_piercing(root):
    cartridge(assembly(root,(0,0,-.289),scale=(1.7,)*3),BRIGHT,AMBER)
    with Cast(root,.024) as p:
        p.rim((0,0,.707),.997,.69,.159,IRON,segments=8)
        p.rim((0,0,.804),1.004,.066,.057,STEEL,segments=8)
        for a in angles(7):
            p.rod((.256*cos(a),.256*sin(a),.781),
                  (.683*cos(a),.683*sin(a),.837),.051,EMBER,.007)
            p.rod((.294*cos(a),.294*sin(a),.79),
                  (.606*cos(a),.606*sin(a),1.184),.058,HOT,.01)
        for a in angles(4,pi/4):
            bolt(p,(.757*cos(a),.757*sin(a),.795),.069)


@subject("weapon-shooting-speed", -21, 32, -19)
def ammunition_belt(root):
    for i in range(6):
        a = i*.37-.925
        case = assembly(root,(1.492*sin(a),-1.492*cos(a),.176*sin(i)),
                        (0,.052*i,a))
        cartridge(case,SCARLET if i%3 == 0 else CU)
        with Cast(case,.017) as p:
            p.block((0,0,-.184),(.564,.364,.253),IRON)
            p.rim((0,0,-.184),.267,.076,.261,STEEL)


@subject("stronger-explosives", 24, 26, -33)
def bundle(root):
    with Cast(root,.021) as p:
        for a in angles(5):
            x,y = .468*cos(a),.468*sin(a)
            p.drum(x,y,-.93,.951,.26,SCARLET)
            p.drum(x,y,.942,.967,.208,BONE)
            p.drum(x,y,.962,.996,.068,INK)
        for z in (-.586,.53):
            p.rim((0,0,z),.762,.114,.228,IRON)
            p.block((0,-.717,z),(.299,.118,.289),GOLD)
        p.drum(0,0,.426,1.01,.22,BRONZE)
        p.ball((.794,-.173,1.39),.148,HOT)
        for a in angles(7):
            p.rod((.794,-.173,1.39),(.794+.411*cos(a),-.183,1.39+.411*sin(a)),
                  .055,FLARE,.011)
    tube(root,[(0,0,.911),(.087,0,1.321),(.55,-.134,1.635),
               (.794,-.173,1.39)],.059,INK)


@subject("refined-flammables", -24, 14, -6)
def fuel(root):
    with Cast(root,.068) as p:
        p.block((0,.123,-.146),(1.717,.711,1.686),TANGERINE)
        for z in (-.917,.528):
            p.block((0,.124,z),(1.843,.799,.18),IRON)
        p.block((-.209,.091,.936),(1.023,.313,.236),STEEL)
        for x in (-.653,.223):
            p.block((x,.091,.788),(.233,.314,.44),STEEL)
        p.stack([(.592,.799,.19,BRONZE),(.783,.933,.234,INK),
                 (.911,.997,.16,GOLD)],.602,.08)
        for s in SIDES:
            p.block((0,-.265,-.174),(1.454,.139,.147),BRONZE,(0,s*.749,0))
    flame(assembly(root,(.611,-.393,.268),(0,.128,0),(.914,)*3))


@subject("laser-weapons-damage", 29, 22, 26)
def ablation(root):
    target = assembly(root, (.642,0,0), (1.215,0,-.166))
    with Cast(target,.026) as p:
        p.drum(0,0,-.246,0,1.041,IRON)
        for i in range(4):
            p.rim((0,0,.035),.986-.221*i,.163,.093,
                  SCARLET if i%2 else ENAMEL)
        p.drum(0,0,.015,.114,.193,BEAM)
        p.ball((0,0,.143),.144,HOT)
        for a in angles(6):
            p.rod((0,0,.151),(.543*cos(a),.543*sin(a),.154),.044,FLARE,.011)
    emitter = axis(root,(-1.28,-1.411,.517),(.642,0,0))
    with Cast(emitter,.022) as p:
        p.stack([(-.263,.326,.41,RUBY),(.092,.437,.326,GOLD),
                 (.367,.524,.307,INK),(.483,2.294,.138,BEAM,.061)])


@subject("laser-shooting-speed", 17, 27, 31)
def pulsed_beam(root):
    beam = assembly(root,turn=ROTY)
    with Cast(beam,.023) as p:
        p.stack([(-1.677,-1.521,.697,IRON),(-1.547,-.84,.573,STEEL),
                 (-.838,-.729,.489,GOLD),(-.748,-.436,.339,INK)])
        for i in range(4):
            p.ring((0,0,-1.411+i*.163),.59,.077,RUBY)
        for i in range(3):
            z = -.407+i*.747
            p.drum(0,0,z,z+.458,.168,BEAM)
            p.ball((0,0,z+.439),.167,HOT)
            p.rod((.366,0,z),(.364,0,z+.369),.061,BEAM)
            p.rod((-.366,0,z),(-.364,0,z+.369),.061,BEAM)


@subject("artillery-shell-range", -28, 22, 8)
def trajectory(root):
    sight = assembly(root,(0,0,.19),(0,.852,0))
    with Cast(sight,.021) as p:
        p.stack([(-1.311,-1.113,.266,INK),(-1.113,-.51,.231,STEEL),
                 (-.521,.392,.342,TEAL),(.297,.846,.36,BRONZE,.526),
                 (.713,.991,.523,IRON)])
        for z in (-.431,.256):
            p.ring((0,0,z),.361,.067,GOLD)
    lens(assembly(sight,(0,0,1.018)),.524,CERULEAN,AMBER)
    with Cast(root,.023) as p:
        p.rod((0,-.631,0),(0,.611,0),.379,IRON)
        p.rod((0,-.672,0),(0,-.584,0),.231,AMBER,seg=6)
        for s in SIDES:
            p.beam((0,-.466,0),(s*.644,-.466,-1.091),.139,.141,STEEL)
        for i in range(9):
            x = -1.578+.383*i
            z = 1.656-.392*x*x
            p.ball((x,.162,z),.078,FLARE)
        p.rod((1.336,.162,.989),(1.718,.162,.503),.139,TANGERINE,.035)


@subject("artillery-shell-speed", -15, 25, -48)
def fast_shell(root):
    with Cast(root,.028) as p:
        p.stack([(-.591,.592,.413,TEAL),(.446,.912,.419,STEEL,.364),
                 (.893,1.393,.369,BRIGHT,.108),(1.372,1.571,.119,SCARLET,.022)])
        for z in (-.508,-.289,.36):
            p.ring((0,0,z),.386,.079,AMBER)
        for i in range(5):
            x = (i-2)*.157
            p.rod((x,.015,-.574),(x,.012,-1.789+.337*abs(i-2)),
                  .093,HOT if i%2 else EMBER,.017)
        for s in SIDES:
            p.drum(s*.607,0,-1.086,.123,.054,STEEL)


@subject("artillery-shell-damage", 21, 36, -28)
def impact(root):
    with Cast(root,.025) as p:
        for i,a in enumerate(angles(7)):
            x,y = cos(a),sin(a)
            p.block((.859*x,.857*y,-.528),(.797,.66,.583),STONE,
                    (0,.26+.181*(i%2),a))
            p.rod((0,0,-.417),(.755*x,.755*y,-.093),.127,EMBER,.013)
        p.stack([(-.631,.46,.406,TEAL),(.41,.547,.449,SCARLET),
                 (.511,.717,.451,GOLD),(.668,1.279,.436,IRON,.087)])
        p.ring((0,0,.062),.408,.061,BRIGHT)
        p.ring((0,0,-.291),.511,.135,HOT)


@subject("electric-weapons-damage", 22, 22, -9)
def discharge(root):
    with Cast(root,.025) as p:
        p.block((0,0,-.751),(2.619,1.028,.32),IRON)
        p.block((0,0,-.626),(2.659,.949,.137),GOLD)
    for s in SIDES:
        x = .879*s
        ceramic(root,(x,0,-.581),1.384,.316,AZURE)
        with Cast(root,.016) as p:
            p.drum(x,0,-.556,.734,.157,CU)
            p.ball((x,0,.827),.357,BRIGHT)
            p.ring((x,0,.809),.341,.055,ARC)
    tube(root,[(-.716,-.176,.827),(-.289,-.288,1.197),(-.093,-.316,.792),
               (.392,-.108,1.075),(.786,-.133,.838)],.071,BLUE)
    with Cast(root,0) as p:
        pts = [(-.873,-.279,.744),(-.464,-.442,.295),(.001,-.643,.721),
               (.063,-.624,.196),(.872,-.291,.829)]
        for a,b in zip(pts,pts[1:]):
            p.rod(a,b,.057,REFLEX)


def rail(root, length, y, z, paint=CU):
    with Cast(root,.012) as p:
        p.block((0,y,z),(length,.26,.289),IRON)
        p.block((0,y,z+.167),(length+.014,.217,.116),paint)
        p.block((0,y,z-.147),(length+.042,.207,.061),BRIGHT)
        for s in SIDES:
            p.block((s*(length*.5-.144),y,z),(.212,.333,.415),STEEL)


@subject("railgun-shooting-speed", 38, 33, 27)
def rail_capacitors(root):
    for s in SIDES:
        rail(root,2.476,.453*s,-.046,BRIGHT)
        with Cast(root,.018) as p:
            p.block((-.216,.696*s,-.202),(1.871,.451,.377),IRON)
            for i in range(3):
                x = -.883+i*.643
                p.stack([(-.169,.483,.254,CERULEAN),(.435,.546,.262,GOLD),
                         (.536,.672,.154,INK)],x,s*.814)
                p.drum(x,s*.814,.657,.74,.09,ARC)
    with Cast(root,.018) as p:
        for i in range(3):
            x = -.793+i*.957
            p.rod((x,0,.079),(x+.58,0,.079),.112,ARC,.031)


@subject("railgun-damage", -38, 32, -38)
def penetrator(root):
    for s in SIDES:
        rail(root,2.324,.326*s,0)
    with Cast(root,.022) as p:
        p.block((.855,0,-.114),(.884,1.183,.367),AZURE)
        p.block((.597,0,-.106),(.143,1.234,.391),GOLD)
        p.rod((-1.977,0,.087),(.786,0,.087),.061,REFLEX,.137)
        p.rod((-2.244,0,.087),(-1.144,0,.087),.011,STEEL,.217)
        p.rod((-1.486,0,.087),(-1.174,0,.087),.176,ARC,.214)
        for i in range(6):
            x = .389-i*.263
            p.rim((x,0,.135),.39,.093,.085,BLUE if i%2 else IRON,turn=ROTY)
