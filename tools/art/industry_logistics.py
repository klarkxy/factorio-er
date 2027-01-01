"""Retained logistics fixtures. Keep native tier colors and material cues.
Conveyors have 1-4 cast chevrons. The housing and openings separate the
surface, underground and dual-track mechanisms even without their colors.
"""
from industry_kit import (
    icon, Part, mount, axle, flange, ball, tube, wheel, gauge, SIDES, IRON,
    INK, STEEL, BRIGHT, NAVY, GOLD, BONE, CU, OAK, TEAL, JADE, SKY, ICE,
    GREEN, YELLOW, RUBY, PURPLE, LIME, ORANGE, SAFFRON, GLASS, BLUE
)

TIERS = (YELLOW, RUBY, SKY, GREEN)


def lane(p, x, y, length, width, tier):
    c = TIERS[tier-1]
    with Part(p, .024) as m:
        m.block((x, y, .226), (length, width, .451), IRON)
        for i in range(6):
            dx = x+length*(i-2.5)/6
            m.block((dx, y, .476), (length*.141, width, .109), IRON)
            m.rod((dx, y-width*.46, .23), (dx, y-width*.52, .23), .171, INK)
            m.rod((dx, y-width*.51, .23), (dx, y-width*.54, .23), .081, GOLD)
        for s in SIDES:
            m.block((x, y+s*width*.474, .489), (length+.067, .127, .179), c)


def chevrons(p, x, y, z, tier, span, width):
    spacing = min(span/tier, .743)
    with Part(p, .021) as m:
        for i in range(tier):
            dx = x+(i-(tier-1)*.5)*spacing
            for s in SIDES:
                m.beam((dx-spacing*.289, y+s*.415*width, z),
                       (dx+spacing*.316, y, z), .184, .127, TIERS[tier-1])


def belt(p, tier):
    lane(p, 0, 0, 2.348, 1.527, tier)
    chevrons(p, 0, 0, .604, tier, 2.05, 1.387)


def underground(p, tier):
    lane(p, .11, -.364, 2.136, 1.321, tier)
    with Part(p, .03) as m:
        m.block((.071, .494, 1.026), (2.392, 1.161, 1.177), TIERS[tier-1])
        m.block((.071, -.096, .878), (1.731, .153, .769), INK)
        m.block((.071, -.12, 1.254), (1.826, .213, .158), STEEL)
        m.block((.067, .507, 1.642), (2.061, 1.073, .135), IRON)
        for s in SIDES:
            m.block((s*1.004+.075, .226, .767), (.313, 1.468, 1.102), TIERS[tier-1])
            axle(m, (s*1.007+.075, -.492, .894), .154)
    chevrons(p, .071, .514, 1.776, tier, 1.972, 1.093)


def splitter(p, tier):
    for s in SIDES:
        lane(p, 0, s*.541, 2.518, 1.038, tier)
    with Part(p, .033) as m:
        for i in (-1, 0, 1):
            m.block((0, 1.063*i, .681), (1.073, .198, 1.197), TIERS[tier-1])
        m.block((0, 0, 1.196), (1.127, 2.369, .298), TIERS[tier-1])
        m.block((0, 0, 1.394), (.958, 2.123, .149), IRON)
        for s in SIDES:
            m.block((.194, s*.418, 1.502), (.701, .173, .161), BONE, (0, 0, .59*s))
        m.block((-.263, 0, 1.502), (.389, .159, .18), TIERS[tier-1])
        for i in range(tier):
            m.block(((i-(tier-1)*.5)*.213, -.789, 1.524), (.151, .438, .127), TIERS[tier-1])


@icon("transport-belt", az=-27, el=41)
def slow_belt(p):
    belt(p, 1)


@icon("fast-transport-belt", az=-27, el=41)
def fast_belt(p):
    belt(p, 2)


@icon("express-transport-belt", az=-27, el=41)
def express_belt(p):
    belt(p, 3)


@icon("turbo-transport-belt", az=-27, el=41)
def turbo_belt(p):
    belt(p, 4)


@icon("underground-belt", az=25, el=36)
def slow_tunnel(p):
    underground(p, 1)


@icon("fast-underground-belt", az=25, el=36)
def fast_tunnel(p):
    underground(p, 2)


@icon("express-underground-belt", az=25, el=36)
def express_tunnel(p):
    underground(p, 3)


@icon("turbo-underground-belt", az=25, el=36)
def turbo_tunnel(p):
    underground(p, 4)


@icon("splitter", az=43, el=32)
def slow_split(p):
    splitter(p, 1)


@icon("fast-splitter", az=43, el=32)
def fast_split(p):
    splitter(p, 2)


@icon("express-splitter", az=43, el=32)
def express_split(p):
    splitter(p, 3)


@icon("turbo-splitter", az=43, el=32)
def turbo_split(p):
    splitter(p, 4)


def electric_arm(p, elbow, grab, paint, fingers=1):
    # Square geared turntable and double-arm linkage distinguish the electric
    # family from the hand-driven cast arms, even for the two shared colors.
    with Part(p, .029) as m:
        m.block((.843, 0, .107), (1.221, 1.042, .205), IRON)
        m.drum(.843, 0, .172, .566, .421, paint)
        m.drum(.843, 0, .468, .633, .379, STEEL)
        a = (.843, 0, .746)
        m.beam(a, elbow, .326, .458, paint)
        m.beam(elbow, grab, .244, .411, paint)
        for t in (0, 1):
            y = -.265+t*.544
            m.rod((.843, y, .698), (elbow[0], y, elbow[2]), .083, BRIGHT)
        for pt, radius in ((a, .247), (elbow, .295), (grab, .194)):
            axle(m, (pt[0], -.244, pt[2]), radius, IRON)
        x, _, z = grab
        for i in range(fingers):
            y = (i-(fingers-1)/2)*.342
            for s in SIDES:
                m.beam((x, y, z), (x+s*.281, y, z-.227), .118, .179, STEEL)
                m.beam((x+s*.281, y, z-.22), (x+s*.241, y, z-.516), .116, .159, GOLD)
        if fingers > 1:
            m.block((x, 0, z-.054), (.454, .419*fingers, .213), paint)
    tube(p, [(.808, .246, .354), (elbow[0]+.274, .285, elbow[2]+.184),
             (grab[0], .224, grab[2]+.082)], .076, NAVY)


@icon("inserter", az=-24, el=26)
def arm(p):
    electric_arm(p, (.353, 0, 1.89), (-.803, 0, 1.043), YELLOW)


@icon("long-handed-inserter", az=-26, el=24)
def reach(p):
    electric_arm(p, (-.551, 0, 2.221), (-2.117, 0, 1.201), RUBY)


@icon("fast-inserter", az=-26, el=23)
def fast(p):
    electric_arm(p, (.141, 0, 1.697), (-1.171, 0, 1.454), SKY)


@icon("bulk-inserter", az=-29, el=26)
def bulk(p):
    electric_arm(p, (.632, 0, 1.927), (-.973, 0, 1.271), LIME, 2)


@icon("stack-inserter", az=-29, el=26)
def stack(p):
    electric_arm(p, (.102, 0, 2.087), (-1.163, 0, 1.608), BONE, 3)


@icon("wooden-chest", az=29, el=29)
def wood_box(p):
    with Part(p, .034) as m:
        for i in range(4):
            m.block((0, 0, .216+i*.356), (2.064, 1.461, .329), OAK if i%2 else CU)
        for s in SIDES:
            m.block((s*.701, 0, .78), (.172, 1.552, 1.548), IRON)
            for z in (.213, 1.296):
                axle(m, (s*.701, -.771, z), .081, BRIGHT)
        m.block((0, -.751, .945), (.413, .181, .497), GOLD)
        m.block((0, -.844, .96), (.076, .047, .163), INK)


@icon("iron-chest", az=29, el=28)
def iron_box(p):
    with Part(p, .044) as m:
        m.block((0, 0, .647), (2.049, 1.456, 1.208), IRON)
        m.block((0, 0, 1.296), (2.147, 1.598, .336), IRON)
        m.block((0, 0, 1.493), (1.366, .863, .105), STEEL)
        m.block((0, -.774, .699), (1.457, .161, .679), STEEL)
        m.block((0, -.836, 1.081), (.351, .196, .591), GOLD)
        for s in SIDES:
            m.block((.899*s, -.734, .554), (.189, .17, 1.084), BRIGHT)


@icon("steel-chest", az=29, el=29)
def steel_box(p):
    with Part(p, .044) as m:
        m.block((0, 0, .717), (2.094, 1.481, 1.361), BRIGHT)
        m.block((0, 0, .125), (2.192, 1.61, .247), NAVY)
        m.block((0, 0, 1.42), (2.221, 1.65, .309), STEEL)
        m.block((0, 0, 1.598), (2.112, 1.471, .115), BRIGHT)
        for s in SIDES:
            m.block((s*.623, -.781, 1.122), (.239, .143, .663), IRON)
            m.block((s*.623, -.883, 1.294), (.247, .124, .237), GOLD)
        m.block((0, -.818, .717), (.664, .219, .221), NAVY)
        for x in (-.636, 0, .636):
            m.block((x, 0, 1.678), (.185, 1.262, .142), NAVY)


def network_box(p, paint, ports, crown):
    with Part(p, .038) as m:
        m.block((0, 0, .623), (2.019, 1.447, 1.167), paint)
        m.block((0, 0, .087), (2.174, 1.601, .172), IRON)
        m.block((0, 0, 1.193), (2.162, 1.56, .248), STEEL)
        m.block((0, 0, 1.386), (2.12, 1.522, .201), paint)
        m.block((0, -.756, .713), (1.027, .174, .58), INK)
        for i in range(ports):
            m.block(((i-(ports-1)/2)*.316, -.883, .722), (.182, .102, .293), BLUE)
        for s in SIDES:
            m.block((.827*s, -.727, .732), (.166, .114, 1.161), IRON)
        if crown == "socket":
            m.drum(0, 0, 1.457, 1.611, .612, NAVY)
            m.drum(0, 0, 1.602, 1.636, .413, BLUE)
        elif crown == "cross":
            for angle in (-.601, .601):
                m.block((0, 0, 1.523), (2., .171, .138), STEEL, (0, 0, angle))
        elif crown == "vents":
            m.vents(0, 0, 1.533, 1.533, 8)
        else:
            for s in SIDES:
                x = s*(.611 if crown == "emit" else .341)
                m.block((x, 0, 1.522), (.242, 1.584, .138), BONE)
                if crown == "emit":
                    m.drum(x, .283, 1.531, 1.776, .195, GOLD)


@icon("active-provider-chest", az=27, el=32)
def purple_box(p):
    network_box(p, PURPLE, 3, "emit")


@icon("passive-provider-chest", az=27, el=32)
def red_box(p):
    network_box(p, RUBY, 1, "bands")


@icon("storage-chest", az=27, el=32)
def yellow_box(p):
    network_box(p, YELLOW, 2, "cross")


@icon("buffer-chest", az=27, el=32)
def green_box(p):
    network_box(p, GREEN, 3, "vents")


@icon("requester-chest", az=27, el=32)
def blue_box(p):
    network_box(p, SKY, 1, "socket")
