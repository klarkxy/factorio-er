"""Field defences, aerospace structures and launch series."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, ARC, AZURE, BEAM, BLUE, BONE, BRIGHT, BRONZE, CARMINE, CERULEAN,
    COBALT, CU, EMBER, EMERALD, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON,
    JADE, LIME, OAK, PLASMA, PURPLE, RED, REFLEX, ROTX, ROTY, RUBY, SAFFRON,
    SCARLET, SIDES, STEEL, STONE, SULFUR, TANGERINE, TEAL, TURQUOISE, UV,
    VIOLET, Cast, angles, assembly, axis, barrel, bolt, flange, pipe_end,
    subject, tube,
)
from research_mechanics import muzzle
from research_physics import lens


def plume(root, control, paint):
    """A tapered, curved plume along positive Z, widening and cooling at its tip."""
    with Cast(root,0) as p:
        previous = None
        for x,y,z,r in control:
            ring = [p.bm.verts.new((x+r*cos(a),y+r*sin(a),z)) for a in angles(16)]
            if previous:
                for i in range(16):
                    f = p.bm.faces.new((previous[i-1],previous[i],ring[i],ring[i-1]))
                    f.material_index = paint
                    f.smooth = True
            previous = ring


def flame(root):
    plume(root,[(0,0,.014,.14),(.096,0,.33,.306),(-.041,0,.697,.452),
                (-.119,0,1.102,.319),(.131,0,1.61,.009)],CARMINE)
    plume(root,[(0,-.127,.03,.107),(.145,-.201,.396,.273),(.009,-.309,.626,.276),
                (-.098,-.277,.839,.218),(.031,-.144,1.428,.011)],EMBER)
    plume(root,[(.085,-.288,.161,.068),(.038,-.39,.373,.194),
                (-.095,-.474,.571,.151),(.086,-.42,.999,.011)],HOT)
    for x,s in [(-.103,-1),(.14,1)]:
        plume(root,[(x,0,.128,.057),(.259*s,0,.386,.164),(.489*s,0,.645,.153),
                    (.471*s,0,.773,.131),(.638*s,0,1.063,.009)],EMBER)


@subject("er-thermal-fluid-defense", 25, 21, 4)
def flame_tower(root):
    barrel(assembly(root,(-.818,.083,-.782)),1.392,.411,RED,GOLD)
    cannon = assembly(root,(-.386,0,-.019),(0,.968,0))
    with Cast(cannon,.018) as p:
        p.stack([(-.477,-.297,.362,STEEL),(-.321,.347,.274,IRON),
                 (.278,.464,.302,GOLD),(.373,.831,.199,STEEL),
                 (.764,1.093,.241,INK,.366),(1.029,1.153,.39,CU)])
        for i in range(4):
            p.ring((0,0,-.261+i*.127),.284,.044,SCARLET)
        p.rim((0,0,1.152),.399,.127,.139,BRIGHT)
    flame(assembly(cannon,(0,0,1.144)))
    with Cast(root,.025) as p:
        p.stack([(-.887,-.702,.767,INK),(-.773,-.584,.665,TEAL),
                 (-.554,-.227,.288,BRIGHT)])
        p.rod((-.215,-.367,.033),(-.215,.317,.033),.323,IRON)
        p.rod((-.215,-.433,.033),(-.215,-.354,.033),.214,GOLD,seg=6)
    tube(root,[(-.774,-.073,.67),(-1.12,-.292,.776),(-1.194,-.389,.344),
               (-.649,-.461,-.215)],.068,CU)


@subject("er-prism-beam-defense", 16, 29, -7)
def beam_tower(root):
    with Cast(root,.024) as p:
        p.stack([(-.836,-.59,.819,IRON),(-.617,-.491,.732,STEEL),
                 (-.515,-.382,.64,PURPLE),(-.388,.051,.435,IRON,.269),
                 (.031,.2,.611,GOLD)])
        p.bolts(0,0,-.591,.763,8,.046)
        p.ring((0,0,-.416),.599,.042,PLASMA)
        for s in SIDES:
            p.block((0,.424*s,.426),(.579,.186,.84),STEEL,(0,-.31,0))
            p.rod((-.124,s*.401,.692),(-.124,s*.618,.692),.18,BRONZE)
            p.rod((-.124,s*.61,.692),(-.124,s*.71,.692),.119,VIOLET,seg=6)
    barrel_root = assembly(root,(-.134,0,.671),(0,-.99,0))
    with Cast(barrel_root,.022) as p:
        p.stack([(-.794,-.558,.287,INK),(-.616,.347,.372,PURPLE),
                 (.263,.507,.406,BRIGHT)])
        for i in range(4):
            p.ring((0,0,-.489+.19*i),.362,.054,CU)
        p.drum(0,0,.603,1.972,.146,BEAM,.062)
        p.drum(0,0,1.937,2.053,.083,REFLEX)
        for s in SIDES:
            p.rod((s*.219,0,.578),(0,0,1.354),.036,PLASMA)
        for a in angles(6):
            p.rod((0,0,2.017),(.266*cos(a),0,2.017+.266*sin(a)),.046,REFLEX,.008)
    lens(assembly(barrel_root,(0,0,.494)),.416,RUBY)


@subject("er-modular-artillery", 23, 25, 9)
def artillery(root):
    with Cast(root,.035) as p:
        p.stack([(-.691,-.459,.869,IRON),(-.542,-.431,.874,STEEL),
                 (-.424,-.236,.656,GOLD)])
        p.block((-.439,0,.115),(1.098,1.304,.728),TEAL)
        for s in SIDES:
            p.block((-.266,s*.661,.066),(1.198,.239,.613),STEEL,(0,-.153,0))
            p.rod((-.141,s*.627,.132),(-.141,s*.846,.132),.31,INK)
            p.rod((-.141,s*.799,.132),(-.141,s*.925,.132),.196,SAFFRON,seg=6)
            p.block((-.776,s*.877,-.569),(.483,.521,.341),IRON)
        p.block((-.633,0,.534),(.732,1.05,.136),BRIGHT)
        p.block((-.464,0,.589),(.352,.556,.069),RED)
    muzzle(root,(-.431,0,.189),(1.867,0,1.141),.199,STEEL)
    for s in SIDES:
        with Cast(root,.019) as p:
            p.rod((-.303,.279*s,.13),(.803,.279*s,.618),.095,BRONZE)
            p.rod((.612,.279*s,.536),(1.033,.279*s,.718),.076,BRIGHT)
    tube(root,[(-.956,-.022,.28),(-1.113,-.379,.229),
               (-1.019,-.712,-.077),(-.824,-.776,-.431)],.077,CU)


@subject("er-aerospace-structures", 19, 24, -34)
def structure(root):
    with Cast(root,.016) as p:
        for z in (-1.088,.219,1.052):
            p.rim((0,0,z),.946,.17,.165,BRIGHT,segments=32)
            p.rim((0,0,z),.979,.071,.087,GOLD,segments=32)
            p.bolts(0,0,z+.086,.849,12,.044)
        for a in angles(10):
            x,y = .866*cos(a),.866*sin(a)
            p.block((x,y,.013),(.116,.126,2.159),STEEL,(0,0,a))
            p.rod((x,y,-1.069),(.866*cos(a+.628),.866*sin(a+.628),.255),.052,AMBER)
            p.rod((x,y,.235),(.866*cos(a-.628),.866*sin(a-.628),1.051),.038,BRIGHT)
        p.rim((0,0,-.803),.981,.136,.338,ENAMEL,segments=40)
        p.rim((0,0,-.717),.996,.083,.091,SCARLET)
        for a in (0,-.628,pi,2.513):
            p.block((.91*cos(a),.91*sin(a),.629),(.113,.622,.661),
                    BONE if a==0 else ENAMEL,(0,0,a))


@subject("er-rocket-propulsion", 27, 12, -33)
def engine(root):
    with Cast(root,.015) as p:
        p.stack([(-.843,-.189,.771,IRON,.336),(-.288,.025,.362,CU,.337),
                 (.026,.756,.442,TEAL),(.621,.881,.581,IRON),
                 (.837,.947,.621,BRIGHT)])
        p.rim((0,0,-.816),.79,.109,.126,STEEL)
        p.drum(0,0,-.882,-.824,.679,ARC)
        for i in range(6):
            p.ring((0,0,-.74+i*.101),.735-i*.068,.033,STEEL)
        for i in range(4):
            p.ring((0,0,.057+i*.148),.469,.063,CU)
        for a in angles(6):
            x,y = cos(a),sin(a)
            p.rod((x*.435,y*.435,.351),(x*.632,y*.632,-.594),.034,BRIGHT)
        p.bolts(0,0,.949,.524,9,.058)
        p.drum(0,0,.931,1.161,.271,GOLD)
    for s in SIDES:
        tube(root,[(.306*s,.053,.904),(.704*s,-.094,.91),
                   (.785*s,-.172,.481),(.468*s,-.193,.164)],.098,GOLD)
    for i in range(3):
        flame_ray = assembly(root,(.335*(i-1),0,-.859),(pi,0,0))
        plume(flame_ray,[(0,0,.009,.207),(0,0,.307,.226),(0,0,.681,.159),
                         (0,0,1.516 if i==1 else .959,.004)],REFLEX if i==1 else ARC)


@subject("er-launch-complex", 18, 16, -4)
def launch(root):
    # Central core and two smaller boosters, beside a lattice service tower.
    with Cast(root,.019) as p:
        p.block((0,0,-.168),(2.844,1.687,.318),IRON)
        p.block((0,0,-.019),(2.906,1.712,.115),GOLD)
        p.stack([(0,.362,.454,INK,.276),(.296,.486,.439,STEEL),
                 (.467,2.382,.414,ENAMEL),(.698,1.181,.429,TANGERINE),
                 (1.791,1.951,.425,INK),(2.359,2.557,.425,GOLD,.516),
                 (2.526,2.975,.524,ENAMEL,.486),
                 (2.968,3.481,.489,ENAMEL,.209),
                 (3.463,3.784,.219,SCARLET,.018)],.168,-.284)
        for s in SIDES:
            x = .168+s*.599
            p.stack([(.047,.304,.263,INK,.16),(.271,.473,.231,STEEL),
                     (.467,1.767,.225,SCARLET),(.524,.872,.229,BONE),
                     (1.708,1.957,.23,ENAMEL,.167),
                     (1.916,2.288,.173,GOLD,.015)],x,-.263)
        for i in range(6):
            z = .039+i*.484
            p.block((-1.021,.419,z),(.756,.711,.119),RED)
            p.rod((-1.32,.087,z),(-.75,.087,z+.486),.051,BRIGHT)
            p.rod((-1.32,.087,z+.486),(-.75,.087,z),.046,STEEL)
        for x in (-1.331,-.747):
            p.drum(x,.087,0,2.975,.079,IRON)
        p.block((-.88,.403,2.962),(1.119,.702,.168),SCARLET)
        for z in (.946,2.221,2.717):
            p.block((-.537,.427,z),(1.336,.246,.176),SAFFRON)
        p.drum(-1.153,.47,2.974,3.586,.055,STEEL)
        p.ball((-1.153,.47,3.593),.087,BEAM)
