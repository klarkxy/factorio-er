"""Workshop materials and mesh tools for research still lifes.

All dimensions are object-space. Icons have no game-world footprint. Each
subject is framed from evaluated geometry, so thin parts stay in the crop.
"""
from math import cos, pi, sin, tau

import bmesh
import bpy
from mathutils import Matrix, Vector
from materials import srgb
from works_kit import (
    BLUE, BONE, BRIGHT, CU, EMBER, GLASS, GOLD, HOT, INK, IRON, OAK, PALETTE,
    RED, ROTX, ROTY, SAFFRON, SIDES, STEEL, STONE, TEAL, Part, angles, assembly,
    material, tube,
)


SUBJECTS = {}


def subject(name, azimuth=24, elevation=32, roll=0):
    """Register one named subject and its orthographic view (degrees)."""
    def register(build):
        if name in SUBJECTS:
            raise ValueError(f"Duplicate research subject {name}")
        SUBJECTS[name] = (build, azimuth, elevation, roll)
        return build
    return register


def enamel(name, color, metal=.30, roughness=.3):
    PALETTE.append(("Study." + name, color, metal, roughness))
    return len(PALETTE) - 1


TURQUOISE = enamel("Turquoise", "10B7BE")
CERULEAN = enamel("Cerulean", "147EC7")
AZURE = enamel("Azure", "12407C")
SCARLET = enamel("Scarlet", "E64221")
TANGERINE = enamel("Tangerine", "FF790A")
EMERALD = enamel("Emerald", "10B26E")
LEAF = enamel("Leaf", "91D026")
SULFUR = enamel("Sulphur", "FFC80D", .05, .40)
PURPLE = enamel("Iris", "784BBF")
VIOLET = enamel("Violet", "C27DFF")
ICE = enamel("Ice", "A6EEFF", .28, .15)
RUBY = enamel("Ruby", "AF154B")
ENAMEL = enamel("Porcelain", "F2F5F6", .15)
BRONZE = enamel("Bronze", "994512", .82)
AMBER = enamel("Amber", "FFBA36", .67)
COBALT = enamel("BlueSteel", "415885", .68)
FLARE = enamel("WhiteHeat", "FFEDAB")
LIME = enamel("Phosphor", "96FF31")
ARC = enamel("Arc", "27BCFF")
BEAM = enamel("Beam", "FF113A")
PLASMA = enamel("Plasma", "C435FF")
JADE = enamel("Jade", "04FCAB")
UV = enamel("UV", "612AFF")
CARMINE = enamel("HotIron", "EC2105")
REFLEX = enamel("Reflection", "E4F9FF")


def finishes():
    """Keep workshop patina on cast metal and polish glass and enamels."""
    for index in (TURQUOISE, CERULEAN, AZURE, EMERALD, SCARLET, ICE, ENAMEL,
                  LEAF, PURPLE, SULFUR, VIOLET, COBALT):
        ramp = next(node.color_ramp for node in material(index).node_tree.nodes
                    if node.type == "VALTORGB")
        base = srgb(PALETTE[index][1])
        # Derive the colour stops from the original values once per session.
        # Otherwise the degree of polish would depend on the rendering order.
        for step, tone in zip(ramp.elements, (.58, .802, 1.236)):
            step.color = tuple(min(1., x*tone+.003) for x in base[:3]) + (1,)
    for index, power in [
        (FLARE, 4.5), (LIME, 1.6), (ARC, 1.6), (BEAM, 2.6), (PLASMA, 2.8),
        (JADE, 1.1), (UV, 1.5), (CARMINE, 1.3), (REFLEX, 2.7),
    ]:
        node = material(index).node_tree.nodes.get("Principled BSDF")
        node.inputs["Emission Color"].default_value = srgb(PALETTE[index][1])
        node.inputs["Emission Strength"].default_value = power


class Cast(Part):
    """A single bevel group with optional wear on its metal edges."""
    def __init__(self, parent, edge=.018, wear=False):
        super().__init__(parent, edge, "Research casting")
        self.wear = wear

    def __exit__(self, typ, val, trace):
        super().__exit__(typ, val, trace)
        if not typ and self.edge and hasattr(self, "obj"):
            bevel = self.obj.modifiers.get("Machined edges")
            bevel.segments = 3
            if not self.wear:
                bevel.material = -1

    def ball(self, center, radius, paint=BRIGHT, seg=24):
        scale = radius if isinstance(radius, tuple) else (radius,) * 3
        transform = Matrix.Translation(center) @ Matrix.Diagonal((*scale, 1))
        result = bmesh.ops.create_uvsphere(
            self.bm, u_segments=seg, v_segments=max(6, seg//2), radius=1,
            matrix=transform,
        )
        for vert in result["verts"]:
            for face in vert.link_faces:
                face.material_index = paint
                face.smooth = True

    def plate(self, outline, z0, z1, paint=IRON):
        """Extrude a flat outline in the XY plane and fix the winding."""
        low, high = [
            [self.bm.verts.new((x, y, z)) for x, y in outline] for z in (z0, z1)
        ]
        faces = [self.bm.faces.new(low[::-1]), self.bm.faces.new(high)]
        for i in range(len(low)):
            faces.append(self.bm.faces.new([low[i-1], low[i], high[i], high[i-1]]))
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)
        for face in faces:
            face.material_index = paint

    def ring(self, center, r, section, paint=CU, segments=48):
        """Rounded cable, O-ring, or rolled edge."""
        x, y, z = center
        circles = [[self.bm.verts.new((x+(r+section*cos(b))*cos(a),
                                      y+(r+section*cos(b))*sin(a), z+section*sin(b)))
                    for b in angles(10)] for a in angles(segments)]
        for i, right in enumerate(circles):
            left = circles[i-1]
            for j in range(10):
                face = self.bm.faces.new([left[j-1], right[j-1], right[j], left[j]])
                face.material_index = paint
                face.smooth = True

    def stack(self, spans, x=0, y=0, seg=40):
        """Stepped lathe profile of (bottom, top, radius, finish[, top radius])."""
        for a, b, r, paint, *end in spans:
            self.drum(x, y, a, b, r, paint, end[0] if end else None, seg=seg)


def axis(parent, a, b):
    offset = Vector(b) - Vector(a)
    return assembly(parent, a, offset.to_track_quat("Z", "Y").to_euler())


def flange(parent, r, depth=.14, paint=STEEL, count=8):
    with Cast(parent, .012) as p:
        p.drum(0, 0, -depth, 0, r, paint)
        p.rim((0, 0, .002), r*.98, r*.055, .034, BRIGHT)
        p.drum(0, 0, 0, .012, r*.57, INK)
        p.rim((0, 0, .03), r*.67, r*.10, .092, GOLD)
        p.bolts(0, 0, .012, r*.82, count, r*.078, BRIGHT)


def bolt(p, xyz, r=.10, finish=BRIGHT):
    x, y, z = xyz
    p.drum(x, y, z, z+.024, r*1.24, INK)
    p.drum(x, y, z+.019, z+.07, r, finish, seg=6)


def wheel(parent, r, teeth, paint, hub, *, width=.32, spokes=5):
    """Gear blank, relieved web, crowned teeth and keyed steel shaft."""
    with Cast(parent, .025) as p:
        p.rim((0,0,0), r*.92, r*.19, width, paint, segments=64)
        p.rim((0,0,width*.38), r*.85, r*.045, .13, paint)
        for a in angles(teeth):
            # Overlap the rim so the crown of each tooth reads at list size.
            p.block((r*.96*cos(a), r*.96*sin(a), 0),
                    (.21*r, 2.9*r/teeth, width*.985), paint, (0,0,a))
        for a in angles(spokes):
            p.block((r*.52*cos(a), r*.52*sin(a), 0),
                    (.54*r,.19*r,.72*width), paint, (0,0,a))
        p.stack([(-width*.65,width*.62,.35*r,paint),
                 (width*.62,width*.77,.28*r,hub),
                 (width*.77,width*.88,.235*r,INK),
                 (width*.88,width*.88+.28,.18*r,BRIGHT)])
        p.block((0, -.16*r, width*.88+.14), (.085*r,.09*r,.285), IRON)
        p.drum(0, 0, width*.88+.277, width*.88+.287, .063*r, INK, seg=6)


def pipe_end(parent, pos, direction, r=.32, paint=STEEL):
    tip = axis(parent, pos, Vector(pos)+Vector(direction))
    flange(tip, r, r*.38, paint, 6)


def barrel(parent, height=2.2, r=.67, paint=TEAL, band=GOLD):
    with Cast(parent, .023) as p:
        p.stack([(0,height,r,paint), (-.085,.13,r*1.04,INK),
                 (.08,.19,r*1.06,band), (height-.18,height-.05,r*1.06,band),
                 (height-.07,height+.02,r*1.04,IRON)])
        p.ball((0,0,height),(r,r,.28*r),BRIGHT)
        p.bolts(0,0,height+.014,.94*r,10,.042)
