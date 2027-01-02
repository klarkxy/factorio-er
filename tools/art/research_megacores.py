"""Wave 1 Megastructure Cores research illustrations (256x256 studio still lifes)."""
from math import cos, pi, sin

from research_kit import (
    AMBER, ARC, AZURE, BEAM, BLUE, BONE, BRIGHT, BRONZE, CERULEAN, COBALT, CU,
    EMBER, EMERALD, ENAMEL, FLARE, GLASS, GOLD, HOT, ICE, INK, IRON, JADE,
    LEAF, LIME, OAK, PLASMA, PURPLE, RED, REFLEX, ROTX, ROTY, RUBY, SAFFRON,
    SCARLET, SIDES, STEEL, STONE, SULFUR, TANGERINE, TEAL, TURQUOISE, UV,
    VIOLET, Cast, angles, assembly, axis, bolt, flange, subject, tube, wheel,
)


@subject("er-megacore-excavation", 26, 26, -6)
def megacore_excavation(root):
    # Giant toothed bucket-wheel arc biting into a rich metallic ore seam + heavy bull gear
    with Cast(root, .026, wear=True) as p:
        # Rugged jagged ore-vein bedrock block in lower-right foreground
        p.block((.72, -.24, -.72), (1.38, 1.18, .92), STONE, (.08, -.12, .22))
        p.block((.96, -.46, -.36), (.74, .68, .58), COBALT, (-.14, .18, -.15))
        p.block((.48, -.58, -.48), (.58, .54, .48), BRONZE, (.18, .12, .34))
        p.block((.88, -.68, -.18), (.34, .32, .28), AMBER, (.25, -.20, .18))
        # Structural steel boom truss backing the giant wheel
        p.beam((-.95, .42, -.68), (-.18, .18, .38), .28, .32, TEAL)
        p.beam((-1.28, .12, .12), (-.18, .18, .38), .22, .24, IRON)
    # Heroic diagonal giant bucket wheel (12 large scoops + bright carbide teeth)
    bwheel = assembly(root, (-.24, .08, .36), (pi / 2 - .18, 0, -.42))
    with Cast(bwheel, .022, wear=True) as p:
        p.rim((0, 0, 0), 1.06, .20, .30, IRON, segments=48)
        p.rim((0, 0, .15), 1.02, .11, .08, SAFFRON, segments=48)
        p.rim((0, 0, 0), .68, .10, .16, TEAL, segments=32)
        for i, a in enumerate(angles(6)):
            p.block((.52 * cos(a), .52 * sin(a), 0), (.92, .16, .14),
                    SAFFRON if i % 2 == 0 else STEEL, (0, 0, a))
        for i, a in enumerate(angles(12)):
            bx, by = 1.24 * cos(a), 1.24 * sin(a)
            paint = SCARLET if i % 4 == 0 else (SULFUR if i % 2 == 0 else STEEL)
            p.block((bx, by, 0), (.34, .30, .42), paint, (0, 0, a + .22))
            p.block((bx + .14 * cos(a), by + .14 * sin(a), 0), (.12, .28, .44), BRIGHT, (0, 0, a + .22))
            p.block((bx - .06 * cos(a), by - .06 * sin(a), 0), (.16, .20, .30), INK, (0, 0, a + .22))
        p.drum(0, 0, -.26, .26, .34, IRON)
        p.drum(0, 0, .24, .36, .24, GOLD, seg=8)
        p.drum(0, 0, .36, .44, .14, BRIGHT, seg=6)
    # Meshing brass planetary drive gear behind the hub
    gear = assembly(root, (-.92, .48, -.52), (pi / 2 - .18, 0, -.42))
    wheel(gear, .58, 12, GOLD, BRIGHT, width=.26, spokes=5)


@subject("er-megacore-deep-drilling", -22, 24, 4)
def megacore_deep_drilling(root):
    # Cutaway deep-crust helical drill bit + cryo-frosted BOP collar + laser spalling beam
    with Cast(root, .024, wear=True) as p:
        # Cutaway crust bedrock strata at base
        p.drum(0, 0, -1.18, -.58, 1.22, STONE, 1.18, seg=12)
        p.drum(0, 0, -.58, -.32, 1.26, COBALT, 1.20, seg=12)
        p.drum(0, 0, -.92, -.28, .72, INK, seg=24)
        p.drum(0, 0, -1.04, -.86, .66, EMBER, seg=20)
        # Cryogenic cooled collar & red BOP actuator rams
        p.rim((0, 0, .06), 1.08, .22, .28, ICE, segments=32)
        p.rim((0, 0, -.16), 1.14, .18, .18, CERULEAN, segments=32)
        for s in SIDES:
            p.block((s * 1.18, 0, -.04), (.46, .44, .44), SCARLET)
            p.drum(s * 1.44, 0, -.04, -.04, .14, BRIGHT)
            p.rod((s * 1.38, 0, -.04), (s * 1.56, 0, -.04), .14, BRIGHT)
        # Heavy forged helical tungsten-carbide drill column plunging straight down
        p.drum(0, 0, -.84, 1.42, .32, STEEL, seg=20)
        p.drum(0, 0, -.96, -.74, .46, IRON, .16, seg=12)
        for a in angles(3):
            p.drum(.24 * cos(a), .24 * sin(a), -.88, -.58, .18, BRIGHT, .10, seg=10)
        for k in range(2):
            for i in range(22):
                a = i * pi / 5 + k * pi
                z = -.52 + i * .085
                p.block((.44 * cos(a), .44 * sin(a), z), (.36, .16, .10),
                        AMBER if k == 0 else GOLD, (.28, 0, a))
        # Optical focusing lens ring + laser spalling beam striking rock face
        p.rim((0, 0, 1.24), .88, .18, .20, GOLD, segments=28)
        p.rim((0, 0, 1.32), .72, .08, .10, ARC, segments=28)
        p.rod((.62, -.32, 1.22), (.26, -.28, -.78), .075, BEAM, .035)
        p.ball((.26, -.28, -.78), .20, FLARE)
    for s in SIDES:
        tube(root, [(s * .96, .48, .16), (s * 1.26, .28, .66),
                    (s * .92, .12, 1.18)], .082, CU)


@subject("er-megacore-isothermal-forging", 22, 26, -4)
def megacore_isothermal_forging(root):
    # White-hot T5 (1100 C) isothermal anvil + descending massive press ram + T5 copper heat headers
    with Cast(root, .026, wear=True) as p:
        # Massive forged anvil bolster & refractory hearth
        p.block((0, 0, -.92), (2.28, 1.56, .46), IRON)
        p.block((0, 0, -.58), (1.72, 1.24, .26), STONE)
        # Incandescent T5 isothermal die & glowing forged aerospace billet
        p.block((0, 0, -.38), (1.28, .92, .18), TANGERINE)
        p.block((0, 0, -.26), (.98, .66, .12), HOT)
        p.block((0, 0, -.18), (.68, .44, .08), FLARE)
        # Twin massive chrome guide columns flanking the open die window
        for s in SIDES:
            p.drum(s * 1.06, 0, -.76, 1.48, .22, BRIGHT, seg=20)
            p.drum(s * 1.06, 0, 1.32, 1.56, .30, GOLD, seg=8)
            p.drum(s * 1.06, 0, -.74, -.52, .29, TEAL, seg=12)
        # Upper press entablature bridge
        p.block((0, 0, 1.36), (2.46, 1.22, .34), TEAL)
        # Massive descending chamfered steel-and-saffron hammer platen
        p.block((0, 0, .62), (1.68, 1.08, .48), SAFFRON)
        p.block((0, -.55, .62), (1.42, .08, .22), INK)
        p.block((0, 0, .28), (1.26, .84, .24), STEEL)
        p.block((0, 0, .12), (.98, .64, .10), EMBER)
        p.drum(0, 0, .86, 1.32, .26, BRIGHT, seg=20)
        # Side copper T5 thermal heat-pipe flanges
        for s in SIDES:
            p.rod((s * .84, -.48, -.64), (s * 1.38, -.48, -.64), .16, CU)
            p.rod((s * 1.32, -.48, -.64), (s * 1.46, -.48, -.64), .22, GOLD)
    for s in SIDES:
        tube(root, [(s * 1.34, -.48, -.54), (s * 1.44, .32, .12),
                    (s * 1.24, .58, 1.18)], .092, CU)


@subject("er-megacore-mass-driver", -30, 22, 10)
def megacore_mass_driver(root):
    # Sleek inclined electromagnetic railgun rings accelerating a glowing ballistic cargo pod
    barrel = assembly(root, (-.24, 0, -.12), (0, -.44, 0))
    with Cast(barrel, .022, wear=True) as p:
        # Twin heavy parallel steel accelerator rails + glowing arc channel
        for s in SIDES:
            p.block((0, s * .42, 0), (2.78, .16, .24), BRIGHT)
            p.block((0, s * .56, -.08), (2.68, .12, .14), GOLD)
        p.block((0, 0, -.18), (2.72, .68, .14), IRON)
        p.block((0, 0, -.08), (2.64, .28, .06), ARC)
        # 4 sequential heavy superconducting copper/cerulean accelerator rings
        for i in range(4):
            x = -1.08 + i * .68
            p.rim((x, 0, .02), .86, .16, .24, AZURE, segments=24, turn=ROTY)
            p.rim((x, 0, .02), .74, .12, .28, CU, segments=28, turn=ROTY)
            p.rim((x, 0, .02), .58, .08, .18, ARC, segments=32, turn=ROTY)
            p.block((x, 0, .92), (.24, .32, .16), SAFFRON if i in (0, 3) else TEAL)
        # Gleaming ballistic cargo pod blasting out of muzzle with bright plasma trail
        p.rod((1.16, 0, .02), (1.76, 0, .02), .26, ENAMEL, seg=24)
        p.rod((1.76, 0, .02), (2.18, 0, .02), .26, TANGERINE, .05, seg=24)
        p.rod((1.34, 0, .02), (1.54, 0, .02), .28, CERULEAN, seg=24)
        p.rod((-.62, 0, .02), (1.16, 0, .02), .10, REFLEX, .20, seg=18)
        p.rod((-1.28, 0, .02), (.92, 0, .02), .05, PLASMA, .12, seg=14)
        # Base mounting cradle under first two coils
        p.block((-.74, 0, -.68), (1.42, 1.38, .38), IRON)
        p.block((-.74, 0, -.46), (1.28, 1.24, .12), TEAL)
    for s in SIDES:
        tube(barrel, [(-1.08, s * .72, .48), (-.24, s * .76, .56),
                      (.96, s * .72, .48)], .068, CU)
