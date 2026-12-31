"""Common model space for the ground route. One unit across = one Factorio tile.

X points east, Y north and Z up. Only ground positions are foreshortened back
to a square. Assemblies can opt back into true circular sections with rigid().
"""
import math
from math import cos, sin, pi, tau

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

from camera_rig import create_entity_root, setup_factorio_scene
from materials import srgb
from ports import add_boundary_flange_port, add_box, add_cylinder, make_obj

# Cast housings, blackened recesses, bare steel, polished metal, brass, copper,
# aged enamel, lifting gear, ceramic insulators, red stop bands, masonry.
IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, STONE, OAK, EMBER, HOT, BLUE, GLASS = range(16)
PALETTE = [
    ("Cast", "46505A", .67, .43), ("Recess", "191F24", .34, .62),
    ("Forged", "828F91", .76, .33), ("Turned", "CED1C9", .86, .245),
    ("Brass", "D49B48", .74, .31), ("Copper", "B25A33", .68, .33),
    ("Marine", "327377", .37, .38), ("Ochre", "EC9A22", .35, .40),
    ("Ceramic", "E2D6B7", .19, .38), ("Oxide", "AA3723", .26, .42),
    ("Lining", "857967", .08, .73), ("Oak", "865531", .06, .62),
    ("Fuel", "F74E0E", .02, .61), ("Crucible", "FFAE38", .02, .57),
    ("Signal", "70ECF5", .18, .23), ("Glazing", "183043", .46, .17),
]
HALF = math.sqrt(.5)
ROTX = (pi/2, 0, 0)
ROTY = (0, pi/2, 0)
SIDES = (-1, 1)


def material(i):
    name, color, metallic, roughness = PALETTE[i]
    key = "Works." + name
    if key in bpy.data.materials:
        return bpy.data.materials[key]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    tree = m.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    base = srgb(color)
    m.diffuse_color = base
    if i in (EMBER, HOT, BLUE):
        bsdf.inputs["Emission Color"].default_value = base
        bsdf.inputs["Emission Strength"].default_value = {EMBER: 1.7, HOT: 4.0, BLUE: 1.6}[i]
    # A coarse mottled patina and smaller pitting in object coordinates, so the
    # metal surface follows the moving part without changing grain every frame.
    tex = tree.nodes.new("ShaderNodeTexCoord")
    def noise(scale, detail):
        n = tree.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = .68
        tree.links.new(tex.outputs["Object"], n.inputs["Vector"])
        return n.outputs["Fac"]
    patina = noise(7.5, 5)
    pit = noise(48.0, 2)
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    elements = ramp.color_ramp.elements
    elements[0].position = .28
    elements[0].color = srgb("482D1F") if i in (TEAL, SAFFRON, CU, IRON, RED) else tuple(x*.24 for x in base[:3]) + (1,)
    elements[1].position = .68
    elements[1].color = tuple(min(1, x*1.38+.015) for x in base[:3]) + (1,)
    elements.new(.39).color = tuple(x*.54 for x in base[:3]) + (1,)
    tree.links.new(patina, ramp.inputs["Fac"])
    tree.links.new(ramp.outputs[0], bsdf.inputs["Base Color"])
    if i not in (BLUE, HOT, EMBER, GLASS):
        bump = tree.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = .18 if i not in (BRIGHT, BONE) else .055
        bump.inputs["Distance"].default_value = .012
        tree.links.new(pit, bump.inputs["Height"])
        tree.links.new(bump.outputs[0], bsdf.inputs["Normal"])
    return m


def assembly(parent, location=(0, 0, 0), turn=(0, 0, 0), scale=(1, 1, 1), name="assembly"):
    obj = bpy.data.objects.new(name, None)
    obj.parent = parent
    obj.location = location
    obj.rotation_euler = turn
    obj.scale = scale
    parent.users_collection[0].objects.link(obj)
    return obj


def rigid(parent, location=(0, 0, 0), turn=(0, 0, 0)):
    obj = assembly(parent, location, scale=(1, HALF, 1))
    return assembly(obj, turn=turn)


def scene(span, samples=32):
    cols = setup_factorio_scene(span, span, samples=samples)
    s = bpy.context.scene
    s.view_settings.exposure = -.38
    s.cycles.use_denoising = False
    s.cycles.adaptive_threshold = .022
    s.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (.12,.15,.185,1)
    s.world.node_tree.nodes.get("Background").inputs["Strength"].default_value = .85
    # Large rectangular reflections make rounded iron, rings and piston rods
    # separable even when an entire three-tile machine is only 96 screen pixels.
    for loc, watts, dim, color in [
        ((-4,-5,6), 340, 4.5, (1,.89,.73)),
        ((5,4,4), 480, 3.0, (.58,.77,1)),
        ((0,3,7), 223, 3.8, (1,.76,.48)),
    ]:
        light = bpy.data.lights.new("Workshop", type="AREA")
        light.shape = "RECTANGLE"
        light.size, light.size_y = dim, dim*.42
        light.color, light.energy = color, watts
        light.use_shadow = True
        obj = bpy.data.objects.new("Workshop", light)
        obj.location = loc
        obj.rotation_euler = Vector(loc).to_track_quat("Z", "Y").to_euler()
        cols["Lighting"].objects.link(obj)
    return tuple(create_entity_root(key, cols[key]) for key in ("Static", "Anim"))


class Part:
    """One mesh for the rigid pieces sharing a pivot and a bevel width."""
    def __init__(self, parent, edge=.013, name="casting"):
        self.parent = parent
        self.bm = bmesh.new()
        self.edge = edge
        self.name = name

    def __enter__(self):
        return self

    def __exit__(self, typ, val, trace):
        if typ:
            return
        bm = self.bm
        used = sorted({f.material_index for f in bm.faces})
        if not used:
            bm.free()
            return
        if self.edge and STEEL not in used:
            used.append(STEEL)
        indices = {k:i for i,k in enumerate(used)}
        for f in bm.faces:
            f.material_index = indices[f.material_index]
        self.obj = make_obj(self.name, bm, [material(i) for i in used], self.parent,
                            self.parent.users_collection[0])
        if self.edge:
            bevel = self.obj.modifiers.new("Machined edges", "BEVEL")
            bevel.width = self.edge
            bevel.segments = 2
            bevel.limit_method = "ANGLE"
            bevel.angle_limit = .59
            bevel.harden_normals = True
            bevel.material = indices[STEEL]
            normal = self.obj.modifiers.new("Normals", "WEIGHTED_NORMAL")
            normal.keep_sharp = True

    def block(self, center, size, paint=IRON, turn=None):
        add_box(self.bm, center, size, paint, turn)

    def rod(self, a, b, radius, paint=STEEL, end=None, seg=24):
        add_cylinder(self.bm, a, b, radius, end, segments=seg, mat_idx=paint)

    def drum(self, x, y, z0, z1, r, paint, end=None, seg=32):
        self.rod((x,y,z0), (x,y,z1), r, paint, end, seg)

    def beam(self, a, b, w, d, paint=IRON):
        a,b = Vector(a),Vector(b)
        axis = b-a
        self.block(tuple((a+b)/2), (w,d,axis.length), paint, axis.to_track_quat("Z","Y").to_euler())

    def rim(self, p, r, width, h, paint, segments=48, turn=(0,0,0)):
        """Hollow rolled hoop, centered on p. Axle along Z before rotation."""
        rot = Euler(turn).to_matrix()
        rings = []
        for r0,z in [(r,-h/2),(r,h/2),(r-width,h/2),(r-width,-h/2)]:
            rings.append([self.bm.verts.new(Vector(p)+rot@Vector((r0*cos(a),r0*sin(a),z)))
                          for a in angles(segments)])
        for i in range(4):
            a, b = rings[i], rings[(i+1)%4]
            for j in range(segments):
                f = self.bm.faces.new((a[j-1],a[j],b[j],b[j-1]))
                f.material_index = paint

    def bolts(self, x, y, z, r, n, size=.035, paint=BRIGHT):
        for a in angles(n):
            self.drum(x+cos(a)*r,y+sin(a)*r,z,z+.025,size,paint,seg=6)

    def rail(self, a, b, paint=SAFFRON):
        self.rod(a,b,.022,paint,seg=10)
        for k in (0,.5,1):
            x,y,z = Vector(a).lerp(Vector(b),k)
            self.rod((x,y,z-.26),(x,y,z),.024,paint,seg=10)

    def vents(self,x,y,z,span=.45,count=5):
        self.block((x,y,z), (span,.075*count,.035),INK)
        for i in range(count):
            self.block((x,y+.075*(i-(count-1)/2),z+.025), (span*.87,.041,.035),STEEL, (.24,0,0))


def angles(n, offset=0):
    return (offset+i*tau/n for i in range(n))


def tube(parent, points, r=.051, paint=CU):
    """Rigid rounded pipe; elastomer hoses use INK."""
    data = bpy.data.curves.new("Pipe", type="CURVE")
    data.dimensions = "3D"
    data.bevel_depth, data.bevel_resolution, data.resolution_u = r, 2, 6
    data.use_fill_caps = True
    spl = data.splines.new("BEZIER")
    spl.bezier_points.add(len(points)-1)
    for point, pos in zip(spl.bezier_points, points):
        point.co = pos
        point.handle_left_type = point.handle_right_type = "AUTO"
    data.materials.append(material(paint))
    obj = bpy.data.objects.new("Pipe", data)
    obj.parent = parent
    parent.users_collection[0].objects.link(obj)
    return obj


def foot(parent, w, d=None, *, narrow=False):
    """Open frame with chamfered outriggers, so ground remains visible."""
    d = d or w
    x,y = w*.5-.32,d*.5-.32
    with Part(parent, .028) as m:
        for s in SIDES:
            m.block((s*x,0,.115), (.24,2*y+.11,.18),IRON)
            m.block((0,s*y,.15), (2*x,.17,.19),IRON)
            for t in SIDES:
                m.block((s*x,t*y,.11),(.39,.38,.19),INK)
                m.block((s*x,t*y,.2),(.34,.32,.14),STEEL)
        if not narrow:
            m.block((0,0,.19),(2*x-.09,2*y-.13,.17),INK)
    with Part(parent,.009) as m:
        for s in SIDES:
            for t in SIDES:
                m.drum(s*x,t*y,.264,.31,.082,IRON,seg=6)
                m.drum(s*x,t*y,.31,.338,.04,BRIGHT,seg=6)
            if w >= 2.9:
                for t in SIDES:
                    m.block((s*(x-.41),t*y,.26),(.37,.18,.06),TEAL)
                    m.block((s*(x-.43),t*y,.294),(.105,.185,.012),BONE)


def socket(parent, side, offset=0, span=3, kind="shaft"):
    """Positive offset runs clockwise along an edge in the north-facing plan."""
    pivot = assembly(parent, turn=(0,0,-side*pi/2))
    y = span*.5
    with Part(pivot,.006) as m:
        if kind == "shaft":
            add_boundary_flange_port(m.bm,0,y,offset,mat_iron=IRON,mat_brass=GOLD,mat_steel=BRIGHT)
            reach = min(y,1.14)
            m.rod((offset,y-reach,.24),(offset,y-.12,.24),.104,BRIGHT)
            for dy, r, p in [(.15,.157,GOLD),(.22,.16,IRON),(.30,.139,STEEL)]:
                m.rod((offset,y-dy-.06,.24),(offset,y-dy,.24),r,p)
        else:
            p = {"heat": CU, "water": TEAL, "out": SAFFRON, "in": STEEL}[kind]
            m.rod((offset,y-.56,.244),(offset,y,.244),.139,CU if kind=="heat" else STEEL)
            for dy,r1,r2,mat in [(.34,.156,.18,IRON),(.21,.18,.18,p),(.14,.193,.193,INK),
                                  (.08,.19,.19,p),(.046,.181,.184,BRIGHT)]:
                m.rod((offset,y-dy-.06,.244),(offset,y-dy,.244),r1,mat,r2)


def cog(parent, center, r, n=12, paint=GOLD, spokes=5):
    with Part(parent,.008) as m:
        x,y,z = center
        m.rim(center,r*.91,r*.18,.11,paint,segments=36)
        for a in angles(n):
            m.block((x+cos(a)*r*.943,y+sin(a)*r*.943,z),(r*.116*2,r*2.6/n,.10),paint,(0,0,a))
        for a in angles(spokes):
            m.block((x+cos(a)*r*.45,y+sin(a)*r*.45,z),(r*.72,r*.16,.086),paint,(0,0,a))
        m.drum(x,y,z-.07,z+.065,r*.28,IRON)
        m.drum(x,y,z+.06,z+.11,r*.17,BRIGHT,seg=6)


def gauge(parent, x,y,z, r=.132):
    with Part(parent,.005) as m:
        m.drum(x,y,z,z+.11,r,IRON)
        m.drum(x,y,z+.11,z+.13,r*.86,BONE)
        m.block((x+.014,y-.011,z+.14),(r*.9,.02,.012),RED,(0,0,-.82))


def flywheel(parent, r, n=6, paint=SAFFRON):
    with Part(parent,.011) as m:
        m.rim((0,0,0),r,r*.17,.18,STEEL)
        m.rim((0,0,.092),r*.975,r*.083,.026,paint)
        m.rim((0,0,.062),r*.84,.035,.047,INK)
        for i, a in enumerate(angles(n)):
            m.block((cos(a)*r*.445,sin(a)*r*.445,0),(r*.81,r*.126,.095),paint,(0,0,a))
            m.block((cos(a)*r*.9,sin(a)*r*.9,.116),(.14*r,.128*r,.027),
                    BONE if i%2 else INK,(0,0,a))
        m.drum(0,0,-.11,.102,r*.27,IRON)
        m.drum(0,0,.10,.154,r*.183,GOLD)
        m.drum(0,0,.15,.19,r*.106,BRIGHT,seg=6)
