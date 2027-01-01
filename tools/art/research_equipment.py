"""The independently registered armour, field engineering and defence nodes."""
from math import cos, pi, sin, tau

from research_kit import (
    AMBER, ARC, AZURE, BEAM, BLUE, BONE, BRIGHT, BRONZE, CARMINE, CERULEAN,
    COBALT, CU, EMBER, EMERALD, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON,
    JADE, LEAF, LIME, OAK, PLASMA, PURPLE, RED, REFLEX, ROTX, ROTY, RUBY,
    SAFFRON, SCARLET, SIDES, STEEL, STONE, SULFUR, TANGERINE, TEAL, TURQUOISE,
    UV, VIOLET, Cast, angles, assembly, axis, barrel, bolt, flange, pipe_end,
    subject, tube, wheel,
)
from research_systems import drone
from research_ordnance import cartridge


@subject("er-work-suit", 27, 16, -4)
def helmet(root):
    with Cast(root,.034) as p:
        p.ball((0,.017,.456),(1.006,.886,.843),SAFFRON,seg=36)
        p.ball((0,-.147,.453),(1.173,1.201,.134),TANGERINE,seg=38)
        p.block((0,.032,.917),(.273,1.341,.184),TANGERINE)
        p.rod((0,-.621,.919),(0,-.991,.919),.293,IRON)
        p.rod((0,-.991,.919),(0,-1.066,.919),.232,GOLD)
        p.rod((0,-1.046,.919),(0,-1.104,.919),.169,FLARE)
        p.drum(0,.086,-.327,.378,.906,INK)
        p.block((0,-.775,.045),(1.208,.26,.151),BRONZE)
        for s in SIDES:
            p.rod((s*.376,-.613,.053),(s*.376,-.949,.053),.344,CU)
            p.rod((s*.376,-.918,.053),(s*.376,-1.017,.053),.305,STEEL)
            p.rod((s*.376,-1.011,.053),(s*.376,-1.068,.053),.229,GLASS)
            p.rod((s*.376,-1.071,.053),(s*.376,-1.084,.053),.147,TURQUOISE)
            p.rod((s*.793,.081,-.017),(s*.979,.081,-.017),.4,IRON)
            p.rod((s*.958,.081,-.017),(s*1.097,.081,-.017),.293,STEEL)
            p.rod((s*1.081,.081,-.017),(s*1.142,.081,-.017),.176,GOLD,seg=6)
        p.block((0,-.487,-.349),(1.281,.715,.225),TEAL)


@subject("er-mobility-armor", 39, 23, -11)
def servo_boot(root):
    with Cast(root,.055) as p:
        p.block((0,-.296,-1.016),(1.231,1.994,.234),INK)
        p.block((0,-.296,-.873),(1.223,1.954,.176),STEEL)
        p.block((0,-.331,-.595),(1.101,1.743,.497),TEAL)
        p.block((0,-.989,-.652),(1.166,.635,.49),AMBER,(.167,0,0))
        p.block((0,.169,-.232),(.953,.916,1.167),IRON)
        p.block((0,.108,.663),(1.042,1.011,1.076),CERULEAN,(-.076,0,0))
        p.block((0,.157,1.161),(1.206,1.178,.278),STEEL)
        p.block((0,.152,1.296),(.943,.879,.136),INK)
        for s in SIDES:
            p.rod((s*.439,.102,-.076),(s*.705,.102,-.076),.321,BRONZE)
            p.rod((s*.683,.102,-.076),(s*.772,.102,-.076),.23,STEEL,seg=8)
            p.rod((s*.583,-.623,-.681),(s*.638,-.113,.056),.079,BRIGHT)
            p.rod((s*.633,-.082,.027),(s*.637,.097,.997),.081,GOLD)
        for z in (.423,.813):
            p.block((0,-.418,z),(.915,.121,.136),BONE)
        for y in (-.792,-.506):
            p.block((0,y,-.354),(.88,.137,.097),STEEL)


@subject("er-field-roboport", 31, 33, -6)
def charge_station(root):
    with Cast(root,.026) as p:
        p.block((0,0,-.513),(2.356,1.826,.388),IRON)
        p.block((0,0,-.288),(2.227,1.692,.148),TEAL)
        p.drum(0,0,-.264,-.107,.717,INK)
        p.ring((0,0,-.101),.603,.053,LIME)
        for s in SIDES:
            p.block((.962*s,-.043,-.099),(.271,1.779,.276),SAFFRON)
            p.block((.962*s,-.043,.056),(.127,1.486,.087),GOLD)
            p.block((.936*s,.619,.299),(.329,.442,1.139),STEEL)
            p.block((.936*s,.613,.814),(.468,.517,.347),IRON)
            p.block((.936*s,.341,.837),(.287,.047,.109),JADE)
            p.block((.936*s,-.741,.047),(.249,.281,.136),BRIGHT)
        for i in range(4):
            p.block((i*.247-.369,-.921,-.444),(.163,.081,.129),JADE if i<3 else INK)
    drone(assembly(root,(0,-.082,.57),scale=(.727,)*3),TEAL)


def survey_dish(root):
    with Cast(root,.016) as p:
        p.stack([(-.292,.046,.106,STEEL),(.033,.217,.154,IRON,.553),
                 (.207,.29,.564,BONE,.618),(.286,.306,.546,BRIGHT)])
        for a in angles(3):
            p.rod((.479*cos(a),.479*sin(a),.309),(0,0,.656),.031,STEEL)
        p.ball((0,0,.669),.103,GOLD)


@subject("er-vehicle-engineering", 44, 19, -2)
def survey_rover(root):
    with Cast(root,.047) as p:
        p.block((0,-.041,-.108),(1.752,2.642,.422),IRON)
        p.block((0,-.083,.207),(1.773,2.392,.489),TANGERINE)
        p.block((0,-.186,.683),(1.562,1.187,.761),TEAL)
        p.block((0,-.693,.743),(1.354,.262,.451),GLASS,(.171,0,0))
        p.block((0,-.159,1.042),(1.716,1.26,.151),SAFFRON)
        p.block((0,-1.273,.181),(.685,.129,.315),INK)
        p.block((0,-1.454,-.11),(1.693,.196,.176),STEEL)
        for s in SIDES:
            p.block((s*.598,-1.286,.207),(.296,.116,.251),FLARE)
            p.block((s*.763,-.181,.731),(.129,.773,.437),AZURE)
            p.block((s*.782,.838,.521),(.119,.93,.305),BRIGHT)
            for y in (-.873,.793):
                p.rod((s*.679,y,-.151),(s*1.067,y,-.151),.454,INK)
                p.rod((s*1.061,y,-.151),(s*1.122,y,-.151),.281,BRIGHT)
                p.rod((s*1.103,y,-.151),(s*1.17,y,-.151),.164,GOLD,seg=6)
    survey_dish(assembly(root,(.186,.617,1.297),(.584,.469,.112)))


@subject("er-flux-shield", 22, 17, -7)
def shield(root):
    front = assembly(root,turn=(1.282,0,.127))
    border = [(-1.051,.732),(0,1.147),(1.051,.732),(.898,-.317),
              (.612,-.799),(0,-1.268),(-.612,-.799),(-.898,-.317)]
    with Cast(front,.033) as p:
        p.plate(border,-.242,.033,IRON)
        for k,z,finish in [(.947,.093,BRIGHT),(.861,.163,AZURE),(.762,.243,CERULEAN)]:
            p.plate([(k*x,k*y) for x,y in border],z-.086,z,finish)
        for a in angles(6):
            p.rim((.49*cos(a),.49*sin(a),.262),.281,.043,.057,BLUE,segments=6)
        p.drum(0,0,.223,.342,.337,TEAL,seg=6)
        p.drum(0,0,.323,.404,.238,ICE,seg=6)
    for s in SIDES:
        with Cast(root,.011) as p:
            for i in range(5):
                p.ring((s*.909,.081,-.316+i*.213),.292,.087,CU)


@subject("er-solar-concentrator", 19, 41, -15)
def solar_pack(root):
    with Cast(root,.033) as p:
        p.block((0,0,0),(.816,1.651,.401),IRON)
        p.block((0,0,.211),(.673,1.51,.139),SAFFRON)
        for s in SIDES:
            p.drum(0,s*.511,.255,.467,.241,BRIGHT)
    for s in SIDES:
        wing = assembly(root,(s*.927,0,.183),(0,-.398*s,0))
        with Cast(wing,.015) as p:
            p.block((0,0,0),(1.186,2.151,.129),BRIGHT)
            for i in range(4):
                for x in SIDES:
                    p.block((.271*x,.515*i-.769,.079),(.476,.468,.071),
                            AZURE if i%2 else CERULEAN)
            p.block((s*.571,0,.07),(.136,2.113,.154),GOLD)
    survey_dish(assembly(root,(0,-.018,.514),(.214,0,0)))


@subject("er-point-defense-turret", 22, 24, -16)
def point_defence(root):
    with Cast(root,.032) as p:
        p.stack([(-.744,-.462,.816,IRON),(-.564,-.371,.747,GOLD),
                 (-.387,-.219,.637,TEAL)])
        p.ball((0,0,.026),(.742,.758,.706),BRIGHT)
        p.rod((0,-.351,.251),(0,-.781,.251),.361,INK)
        p.rod((0,-.776,.251),(0,-.883,.251),.291,RED)
        p.ball((0,-.881,.25),(.209,.141,.209),BEAM)
        for s in SIDES:
            x = .698*s
            p.block((x,-.15,.047),(.373,1.064,.656),IRON)
            p.block((x,-.148,.354),(.412,.89,.16),RUBY)
            for z in (-.081,.192):
                p.rod((x,-.516,z),(x,-1.068,z),.123,AMBER)
                p.rod((x,-1.036,z),(x,-1.184,z),.136,INK)
                p.rod((x,-1.177,z),(x,-1.254,z),.093,PLASMA)
        p.drum(0,0,.642,.829,.136,TEAL)
        p.rim((0,0,1.071),.344,.071,.116,STEEL,turn=ROTX)
        p.rod((-.363,0,1.067),(.364,0,1.067),.038,BRIGHT)
        p.drum(0,0,.804,1.386,.039,GOLD)


@subject("er-engineering-exosuit", 23, 18, -28)
def gauntlet(root):
    with Cast(root,.039) as p:
        p.stack([(-1.637,-1.423,.792,STEEL),(-1.541,-.633,.706,TEAL,.592),
                 (-.821,-.632,.637,GOLD),(-.658,-.437,.476,IRON)])
        p.block((0,0,-.118),(1.355,.743,.933),IRON)
        p.block((0,-.354,-.039),(1.237,.227,.599),SAFFRON)
        p.block((0,-.469,-.065),(.776,.154,.279),STEEL)
        p.block((0,-.553,-.042),(.521,.066,.102),BLUE)
        for i in range(4):
            x = (i-1.5)*.338
            dz = .164-abs(x)*.455
            p.block((x,-.006,.544+dz),(.305,.554,.77),TEAL)
            p.block((x,-.266,.644+dz),(.241,.121,.46),BRIGHT)
            p.block((x,.078,1.063+dz),(.29,.438,.503),STEEL,(-.343,0,0))
            p.rod((x,-.336,.287),(x,-.415,.287),.124,GOLD,seg=6)
            p.block((x,.166,1.274+dz),(.254,.398,.158),INK)
        for s in SIDES:
            p.drum(.566*s,-.258,-1.432,-.457,.097,BRIGHT)
            p.drum(.566*s,-.258,-1.382,-1.082,.162,CU)
        p.beam((-.539,.083,-.342),(-.971,.24,.236),.446,.443,TEAL)
        p.beam((-.971,.24,.236),(-.826,.48,.644),.348,.371,BRIGHT)
        p.rod((-.942,.06,.214),(-.942,-.141,.214),.164,AMBER,seg=6)


@subject("er-portable-fusion-core", 23, 25, -29)
def compact_fusion(root):
    with Cast(root,.026) as p:
        p.stack([(-1.091,-.796,.747,IRON),(-.878,-.679,.779,GOLD),
                 (-.753,.737,.488,UV),(.647,.858,.784,GOLD),
                 (.806,1.087,.754,IRON),(1.071,1.213,.613,STEEL),
                 (1.196,1.294,.416,PLASMA)])
        p.bolts(0,0,1.098,.687,8,.05)
        for a in angles(4):
            p.block((.594*cos(a),.594*sin(a),0),(.232,.138,1.583),BRIGHT,(0,0,a))
        for z in (-.447,.0,.447):
            p.ring((0,0,z),.47,.092,PLASMA)
            p.ring((0,0,z+.146),.472,.048,REFLEX)
    for s in SIDES:
        tube(root,[(.522*s,.108,.964),(.957*s,.138,.764),(.959*s,.154,-.488),
                   (.518*s,.156,-.846)],.116,CU)


@subject("er-field-commissioning", -23, 23, 1)
def test_stand(root):
    # The fitting rack carries the articulated torso by its shoulder lugs.
    with Cast(root,.036) as p:
        p.block((0,0,-.982),(2.644,1.435,.182),STEEL)
        p.block((0,0,-.864),(2.454,1.316,.114),IRON)
        p.block((0,.403,1.611),(2.654,.373,.231),SAFFRON)
        p.block((0,.463,.021),(.317,.267,1.635),STEEL)
        p.block((0,-.117,.428),(1.051,.654,.992),TEAL)
        p.block((0,-.47,.384),(.866,.108,.427),BRIGHT)
        p.block((0,-.547,.422),(.396,.107,.172),JADE)
        for s in SIDES:
            p.block((s*1.069,.403,.356),(.219,.336,2.287),IRON)
            p.block((s*1.081,.358,.624),(.256,.359,.451),TANGERINE)
            p.block((s*.36,-.113,-.248),(.351,.487,.531),STEEL)
            p.block((s*.646,-.116,.768),(.436,.57,.341),TANGERINE)
            p.rod((s*.637,.006,.928),(s*.637,.406,1.612),.068,GOLD)
            p.rod((s*.629,.003,.657),(s*.741,-.036,-.102),.126,BRIGHT)
            p.block((s*.729,-.098,.164),(.239,.341,.389),IRON)
        p.drum(0,.438,1.716,1.906,.227,INK)
        p.ball((0,.442,1.921),(.181,.184,.211),JADE)


@subject("er-field-engineering-1", 17, 49, 5)
def toolkit(root):
    spanner = assembly(root,(0,0,.278),(0,0,-.844))
    with Cast(spanner,.027) as p:
        p.block((0,-.084,.03),(.346,2.431,.201),STEEL)
        p.block((0,-.038,.139),(.153,1.767,.079),TEAL)
        p.rim((0,-1.297,0),.362,.164,.237,BRIGHT,segments=12)
        p.plate([(-.22,.939),(-.475,1.134),(-.477,1.604),(-.307,1.781),
                 (-.236,1.391),(0,1.249),(.251,1.417),(.31,1.783),
                 (.477,1.584),(.47,1.142),(.221,.939)],-.11,.136,BRIGHT)
    ruler=assembly(root,(0,0,-.137),(0,0,.555))
    with Cast(ruler,.021) as p:
        p.block((0,0,.025),(.549,3.414,.202),SAFFRON)
        p.block((-.259,0,.151),(.127,3.357,.087),IRON)
        for i in range(13):
            p.block((.146 if i%3 else .08,.239*i-1.412,.147),
                    (.229 if i%3 else .338,.063,.052),INK)
        for s in SIDES:
            p.block((0,1.639*s,.05),(.617,.149,.222),GOLD)


@subject("er-ammunition-rolling", 34, 35, 6)
def hot_ammo(root):
    with Cast(root,.022) as p:
        for z in (-.19,.557):
            p.rod((-1.267,.484,z),(1.267,.484,z),.314,STEEL)
            for s in SIDES:
                p.rod((.896*s,.484,z),(1.051*s,.484,z),.361,CU)
                p.rod((1.243*s,.484,z),(1.348*s,.484,z),.211,GOLD,seg=6)
        for s in SIDES:
            p.block((1.119*s,.484,.224),(.184,.899,1.286),TEAL)
        p.block((0,.706,.164),(1.644,1.348,.112),EMBER)
        p.block((0,-.596,-.488),(1.791,1.121,.30),IRON)
    for i in range(4):
        x = -.617+i*.414
        cartridge(assembly(root,(x,-.716,-.134),(pi/2,0,0),(.854,)*3),CU,AMBER)
    with Cast(root,.024) as p:
        p.block((0,-.587,.025),(1.817,.33,.143),STEEL)


@subject("er-induction-ammunition", 25, 27, -15)
def magnetic_ammo(root):
    with Cast(root,.036) as p:
        p.block((0,0,-.226),(1.68,.789,1.526),AZURE)
        p.block((0,0,-.942),(1.848,.893,.23),STEEL)
        p.block((0,0,.451),(1.812,.848,.199),IRON)
        for i in range(4):
            z = -.613+i*.233
            p.block((0,-.416,z),(1.237,.156,.136),CU)
            p.block((0,-.499,z),(.791,.078,.066),ARC)
        for s in SIDES:
            p.block((.746*s,-.438,-.22),(.167,.129,1.083),BRIGHT)
    for i in range(3):
        cartridge(assembly(root,((i-1)*.532,0,.675),scale=(1.107,)*3),ICE,STEEL)


@subject("er-pulse-rocketry", 26, 26, -46)
def pulse_rocket(root):
    with Cast(root,.021) as p:
        p.stack([(-1.457,-1.279,.368,INK,.246),(-1.312,-1.067,.268,GOLD),
                 (-1.082,.327,.334,ENAMEL),(-.146,.238,.341,CERULEAN),
                 (.251,.734,.377,IRON),(.641,.79,.382,AMBER),
                 (.77,1.227,.361,TURQUOISE,.253),(1.203,1.661,.259,ARC,.019)])
        for a in angles(4):
            x,y = cos(a),sin(a)
            p.block((.447*x,.447*y,-.909),(.48,.083,.693),CERULEAN,(0,-.44,a))
        for z in (.328,.563):
            p.ring((0,0,z),.38,.048,BLUE)
        for i,r in enumerate((.797,1.209)):
            p.ring((0,0,.178+i*.425),r,.044,ARC if i else BLUE)
            for a in angles(4):
                p.ball((r*cos(a),r*sin(a),.178+i*.425),.077,REFLEX)
