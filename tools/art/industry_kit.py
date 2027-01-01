"""Common castings for the inventory models. Blender 5.2, Z up and front at -Y.

Unlike the tile models there is no footprint base here. Mechanisms are sized
for recognition in the player's 32 pixel slots. The workshop's metal shaders,
light rig and machining primitives are shared with the full-size machines.
"""
from math import cos, sin, pi, radians
from mathutils import Euler, Vector

import works_kit as workshop
from works_kit import (Part, assembly, angles, tube, IRON, INK, STEEL, BRIGHT,
                       GOLD, CU, TEAL, SAFFRON, BONE, RED, STONE, OAK,
                       EMBER, HOT, BLUE, GLASS, SIDES, ROTX, ROTY)

# Enamel colors occupy substantial surfaces. A brass rim or a steel edge
# survives the downsampling better than a thin, color-only status stripe.
SKY, GREEN, PURPLE, ORANGE, ICE, RUBY, JADE, YELLOW, NAVY, LIME = range(16, 26)
workshop.PALETTE.extend([
    ("Azure", "3088DB", .25, .29), ("Jade", "3AD67C", .26, .33),
    ("Anodised", "9758ED", .27, .30), ("Tangerine", "FE6910", .26, .36),
    ("Cryo", "68CEF3", .28, .28), ("Carmine", "EB3133", .24, .33),
    ("Lagoon", "14BBAF", .24, .31), ("Lemon", "FFBF13", .30, .31),
    ("Oxidised", "294260", .32, .36), ("Gauge", "B9DF37", .24, .32)
])

ICONS = {}


def icon(key, az=22, el=28, roll=0):
    """Record a name and its best orthographic inspection angle, in degrees."""
    def register(build):
        if key in ICONS:
            raise ValueError(f"Duplicate inventory model: {key}")
        ICONS[key] = build, radians(az), radians(el), radians(roll)
        return build
    return register


def mount(parent, xyz, scale=1, turn=(0, 0, 0)):
    return assembly(parent, xyz, turn=turn, scale=(scale,)*3)


def axle(m, xyz, radius=.23, paint=GOLD):
    """A turned end-cap that faces the viewer (local -Y)."""
    x, y, z = xyz
    for front, r, metal, seg in ((.16, 1, INK, 32), (.38, .90, paint, 32),
                                 (.48, .57, IRON, 24), (.66, .41, BRIGHT, 6)):
        m.rod((x, y, z), (x, y-radius*front, z), radius*r, metal, seg=seg)


def flange(m, start, end, r, paint=GOLD, *, solid=False):
    """Annular pipe lip or bolted shaft coupling. Last point faces out."""
    start, end = Vector(start), Vector(end)
    normal = (end-start).normalized()
    q = normal.to_track_quat("Z", "Y")
    m.rod(start, end, r, paint, seg=36)
    out = end + normal*r*.074
    m.rod(end, out, r*.68, STEEL, seg=32)
    m.rod(out, out + normal*r*.064, r*.51, BRIGHT if solid else INK, seg=6 if solid else 32)
    for a in angles(6):
        bolt = end + q @ Vector((cos(a)*r*.84, sin(a)*r*.84, 0))
        m.rod(bolt, bolt+normal*r*.082, r*.087, BRIGHT, seg=6)


def wheel(parent, xyz, r=.7, paint=SAFFRON, *, n=6, turn=ROTX, teeth=0, offset=0):
    """Open spoked wheel, with optional separate teeth around the outer rim."""
    root = mount(parent, xyz, r, turn)
    with Part(root, .028) as m:
        m.rim((0, 0, 0), 1., .24, .30, paint)
        m.rim((0, 0, .15), .85, .085, .055, GOLD if paint != GOLD else BRIGHT)
        m.rim((0, 0, -.13), 1.01, .14, .065, IRON)
        for a in angles(n, offset):
            m.block((.54*cos(a), .54*sin(a), 0), (.64, .17, .19), paint, (0, 0, a))
        for a in angles(teeth, offset):
            m.block((1.05*cos(a), 1.05*sin(a), 0), (.22, 2.75/teeth, .31), paint, (0, 0, a))
        m.drum(0, 0, -.25, .21, .31, IRON)
        m.drum(0, 0, .21, .27, .255, GOLD, seg=8)
        m.drum(0, 0, .27, .32, .15, BRIGHT, seg=6)


def gauge(parent, xyz, r=.45, turn=ROTX, paint=GOLD, needle=.75):
    root = mount(parent, xyz, r, turn)
    with Part(root, .022) as m:
        m.drum(0, 0, -.44, 0, 1, IRON)
        m.rim((0, 0, 0), 1., .16, .26, paint)
        m.drum(0, 0, 0, .03, .84, BONE)
        for i in range(9):
            a = pi*(1.12-.155*i)
            m.block((.67*cos(a), .67*sin(a), .062), (.25, .076, .06),
                    RUBY if i >= 6 else INK, (0, 0, a))
        m.drum(0, -.14, .034, .17, .15, INK)
        m.beam((0, -.14, .13), (.75*cos(needle), .75*sin(needle), .13), .12, .10, RED)


def polygon(m, points, depth, paint, *, front=0):
    """Extrude a closed profile in the XZ plane towards positive Y."""
    rings = [[m.bm.verts.new((x, y, z)) for x, z in points] for y in (front, front+depth)]
    for vs in (rings[0], rings[1][::-1]):
        m.bm.faces.new(vs).material_index = paint
    for i in range(len(points)):
        a, b = rings
        m.bm.faces.new((a[i], a[i-1], b[i-1], b[i])).material_index = paint


def ball(m, xyz, radius, paint, scale=(1, 1, 1), segments=24):
    import bmesh
    from mathutils import Matrix
    matrix = Matrix.Translation(Vector(xyz)) @ Matrix.Diagonal(Vector((*scale, 1)))
    mesh = bmesh.ops.create_uvsphere(m.bm, u_segments=segments, v_segments=12,
                                     radius=radius, matrix=matrix)
    for v in mesh["verts"]:
        for f in v.link_faces:
            f.material_index = paint
            f.smooth = True


def vessel(parent, xyz, radius, height, paint, *, rims=GOLD, cap=BRIGHT):
    x, y, z = xyz
    with Part(parent, .023) as m:
        m.drum(x, y, z, z+height, radius, paint)
        for h in (z+.04, z+height-.04):
            m.drum(x, y, h-.055, h+.055, radius*1.09, rims)
        m.drum(x, y, z+height, z+height+.12, radius*.94, cap, radius*.73)
        m.drum(x, y, z+height+.12, z+height+.19, radius*.33, IRON)


def chimney(parent, x, y, z, h, r=.22, paint=IRON):
    with Part(parent, .019) as m:
        m.drum(x, y, z, z+h, r*1.18, paint, r*.82)
        for t, c, b in ((.10, STEEL, 1.26), (.66, CU, 1.06), (.94, GOLD, 1.05)):
            m.drum(x, y, z+(t-.044)*h, z+(t+.044)*h, r*b, c)
        m.drum(x, y, z+h, z+h+.018, r*.62, INK)


def panel(parent, xyz, size, paint=TEAL, *, rim=IRON):
    """A recessed service door with corner fasteners."""
    x, y, z = xyz
    w, d, h = size
    with Part(parent, .035) as m:
        m.block(xyz, size, rim)
        m.block((x, y-d/2, z), (w-.12, .085, h-.12), paint)
        for s in SIDES:
            for t in SIDES:
                a, c = x+s*(w/2-.14), z+t*(h/2-.14)
                m.rod((a, y-d/2, c), (a, y-d/2-.073, c), .049, BRIGHT, seg=6)


def iris(parent, xyz, r, paint, *, turn=ROTX, inner=BLUE):
    """Deep glass optic or flared nozzle facing the inspection side."""
    p = mount(parent, xyz, r, turn)
    with Part(p, .025) as m:
        m.drum(0, 0, -.34, .04, 1, IRON)
        m.rim((0, 0, .10), 1, .18, .22, paint)
        m.rim((0, 0, .14), .84, .11, .17, BRIGHT)
        m.drum(0, 0, .04, .10, .71, GLASS)
        ball(m, (0, 0, .09), .62, inner, (1, 1, .31))
        m.bolts(0, 0, .21, .91, 8, .056)
