"""
Builds Cabin Keeper's character models in Blender and exports them as GLB.

  blender.exe -b --factory-startup --python build_models.py -- <out_dir> [--preview]

Outputs:
  cat.glb     Biscuit. Nodes: Cat > Body > (CatTorso, Head > (EyesOpen, EyesShut, ...), LegFL/FR/BL/BR, Tail0..Tail6)
  people.glb  One modular guest. Nodes: Person > Torso > (Head > Hair_* / Hat_* / Beard / Glasses, ArmL > ElbowL, ArmR > ElbowR),
              LegL > KneeL, LegR > KneeR. Materials are named by role (Skin, Coat, Hair, Hat...) so the game can recolour them.
Blender is Z-up; the glTF exporter converts to Y-up. The cat faces +X; people face -Y (the game's +Z).
Everything is organic metaball blobs decimated to a faceted low-poly look, with flat shading.
"""
import bpy, math, os, sys
from mathutils import Vector

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.dirname(os.path.abspath(__file__))
PREVIEW = '--preview' in ARGS
os.makedirs(OUT, exist_ok=True)

# ---------------------------------------------------------------- helpers
def lin(hexcol):
    c = [((hexcol >> s) & 255) / 255 for s in (16, 8, 0)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]

def mat(name, hexcol, rough=0.85):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name)
    try: m.use_nodes = True
    except Exception: pass
    col = lin(hexcol)
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    if bsdf:
        bsdf.inputs['Base Color'].default_value = (*col, 1)
        bsdf.inputs['Roughness'].default_value = rough
    m.diffuse_color = (*col, 1)
    m.roughness = rough
    return m

def coll(): return bpy.context.scene.collection

def select_only(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o

def finish(o, name, m, smooth=False):
    o.name = name
    if m:
        o.data.materials.clear()
        o.data.materials.append(m)
    select_only(o)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if smooth: bpy.ops.object.shade_smooth()
    else: bpy.ops.object.shade_flat()
    return o

def empty(name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    coll().objects.link(e)
    e.location = loc
    e.empty_display_size = 0.04
    if parent: parent_keep(e, parent)
    return e

def parent_keep(child, parent):
    bpy.context.view_layer.update()
    mw = child.matrix_world.copy()
    child.parent = parent
    child.matrix_world = mw

def ico(name, r, loc, m, scale=(1, 1, 1), sub=2, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc, rotation=rot)
    o = bpy.context.active_object; o.scale = scale
    return finish(o, name, m)

def cone(name, r1, r2, depth, loc, m, verts=8, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    return finish(bpy.context.active_object, name, m)

def box(name, size, loc, m, rot=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object; o.scale = size
    finish(o, name, m)
    if bevel:
        mod = o.modifiers.new('bevel', 'BEVEL'); mod.width = bevel; mod.segments = 2
        select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name); bpy.ops.object.shade_flat()
    return o

def torus(name, major, minor, loc, m, rot=(0, 0, 0), seg=14, ring=6):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=seg, minor_segments=ring, location=loc, rotation=rot)
    return finish(bpy.context.active_object, name, m)

def hem(name, body, minor, m, z=None, sink=.45, seg=20, ring=6):
    """A band that hugs an oval body: measured from the body's own mesh, so it sits on the cloth instead of hovering
    off the front and back like a hoop. z defaults to just above the body's lowest edge."""
    vs = [body.matrix_world @ v.co for v in body.data.vertices]
    if z is None: z = min(v.z for v in vs) + minor * .9
    band = [v for v in vs if abs(v.z - z) < .03]
    rx, ry = max(abs(v.x) for v in band), max(abs(v.y) for v in band)
    o = torus(name, rx - minor * sink, minor, (0, 0, z), m, seg=seg, ring=ring)
    o.scale = (1, (ry - minor * sink) / (rx - minor * sink), 1)
    select_only(o); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return o

def arc(name, major, minor, loc, m):
    import bmesh
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=16, minor_segments=5, location=(0, 0, 0), rotation=(0, math.pi / 2, 0))
    o = bpy.context.active_object
    select_only(o); bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > major * .25], context='VERTS')
    bm.to_mesh(o.data); bm.free()
    o.location = loc
    return finish(o, name, m)

_blob_n = [0]
def blob(name, elems, m, res=0.02, ratio=0.5, threshold=0.6):
    """Organic shape from metaball elements, converted to a faceted low-poly mesh."""
    _blob_n[0] += 1
    mb = bpy.data.metaballs.new('mbdata%d' % _blob_n[0])
    mb.resolution = res; mb.render_resolution = res; mb.threshold = threshold
    ob = bpy.data.objects.new('mbfamily%d' % _blob_n[0], mb)   # unique family name: blobs never merge
    coll().objects.link(ob)
    for e in elems:
        el = mb.elements.new(type=e.get('type', 'ELLIPSOID' if 'size' in e else 'BALL'))
        el.co = e['co']; el.radius = e['r'] * 1.74; el.stiffness = e.get('stiff', 2.0)  # a ball's surface sits at ~0.575x its radius
        if 'size' in e: el.size_x, el.size_y, el.size_z = e['size']
        if e.get('neg'): el.use_negative = True
    select_only(ob)
    bpy.ops.object.convert(target='MESH')
    o = bpy.context.active_object
    if ratio < 1:
        mod = o.modifiers.new('dec', 'DECIMATE'); mod.ratio = ratio
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return finish(o, name, m)

def limb(a, b, r0, r1, step=.035):
    """Ball chain from a to b (radius r0 to r1): a smooth, continuous tube once blended."""
    a, b = Vector(a), Vector(b); n = max(2, int((b - a).length / step) + 1)
    return [{'co': tuple(a.lerp(b, i / (n - 1))), 'r': r0 + (r1 - r0) * i / (n - 1)} for i in range(n)]

def paint(o, rules):
    """Give faces a different material by where they sit. rules: [(material, test(center, normal))]."""
    for m, _ in rules:
        if m.name not in [s.name for s in o.data.materials if s]: o.data.materials.append(m)
    names = [s.name for s in o.data.materials]
    for p in o.data.polygons:
        c = o.matrix_world @ p.center; n = p.normal
        for m, test in rules:
            if test(c, n): p.material_index = names.index(m.name); break

def surf(obj, origin, direction):
    """First point on obj's surface along a ray, in world space (used to sit eyes and noses on faces)."""
    bpy.context.view_layer.update()
    inv = obj.matrix_world.inverted()
    o = inv @ Vector(origin); d = (inv.to_3x3() @ Vector(direction)).normalized()
    hit, loc, nrm, idx = obj.ray_cast(o, d)
    if not hit: raise RuntimeError('ray missed %s from %s' % (obj.name, origin))
    return obj.matrix_world @ loc

def turned(name, a, b, prof, m, seg=10, smooth=True):
    """A lathe-turned part (chair leg, spindle, finial) from point a to point b, in Blender coords.
    prof: [(t, r)] with t running 0 at a to 1 at b; both ends are capped."""
    a, b = Vector(a), Vector(b); d = b - a; L = d.length; ax = d.normalized()
    u = ax.orthogonal().normalized(); w = ax.cross(u)
    vs, fs = [], []
    for (t, r) in prof:
        c = a + ax * (t * L)
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(c + (u * math.cos(ang) + w * math.sin(ang)) * r))
    n = len(prof)
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    fs.append(tuple(range(seg))[::-1]); fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = smooth and len(p.vertices) == 4
    return o

def plump(name, size, loc, m, crown=.02, bevel=.04, rot=(0, 0, 0), cuts=6):
    """A soft cushion: a bevelled box, subdivided, its top pushed up into a gentle dome and its sides bowed out a touch."""
    o = box(name, size, (0, 0, 0), m)
    select_only(o); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.subdivide(number_cuts=cuts); bpy.ops.object.mode_set(mode='OBJECT')
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
    for v in o.data.vertices:
        u, w = v.co.x / sx, v.co.y / sy
        f = max(0.0, 1 - u * u) * max(0.0, 1 - w * w)
        if v.co.z > 0: v.co.z += crown * f
        else: v.co.z -= crown * .3 * f
        side = max(0.0, 1 - (v.co.z / sz) ** 2)
        v.co.x *= 1 + .05 * side * (1 - w * w); v.co.y *= 1 + .05 * side * (1 - u * u)
    mod = o.modifiers.new('bev', 'BEVEL'); mod.width = bevel; mod.segments = 3; mod.limit_method = 'ANGLE'
    bpy.ops.object.modifier_apply(modifier=mod.name)
    o.rotation_euler = rot; o.location = loc; select_only(o); bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    bpy.ops.object.shade_smooth()
    return o

def bend(o, fn):
    """Move every vertex by fn(co) -> new co (world space; apply transforms first). For curving rails and slats."""
    for v in o.data.vertices: v.co = fn(v.co.copy())
    o.data.update(); return o

def origin_to(o, point):
    bpy.context.scene.cursor.location = point
    select_only(o)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')

def export(root, path):
    bpy.ops.object.select_all(action='DESELECT')
    for o in [root] + list(root.children_recursive): o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True,
                              export_apply=True, export_cameras=False, export_lights=False)

# ---------------------------------------------------------------- Biscuit
def build_cat():
    FUR, DARK, CREAM = mat('Fur', 0xE8964B), mat('FurDark', 0xC0682A), mat('Cream', 0xF7E6CF)
    PINK, INK, AMBER, WHITE = mat('Pink', 0xF2A7A2), mat('Ink', 0x1E1512, .3), mat('Amber', 0xE6A93A, .3), mat('White', 0xFFFFFF, .2)
    root = empty('Cat', (0, 0, 0))
    body = empty('Body', (0, 0, .27), root)

    torso = blob('CatTorso', [
        {'co': (.13, 0, .275), 'r': .12, 'size': (1.1, 1.0, 1.05)},      # chest
        {'co': (0, 0, .265), 'r': .14, 'size': (1.3, .95, .9)},          # belly
        {'co': (-.15, 0, .28), 'r': .13},                                 # hips
        {'co': (.22, 0, .33), 'r': .07},                                  # neck
    ], FUR, ratio=.45)
    paint(torso, [
        (CREAM, lambda c, n: n.z < -.4 or (c.x > .15 and c.z < .29 and n.x > .3)),
        (DARK, lambda c, n: n.z > .45 and -.24 < c.x < .2 and int((c.x + .3) / .055) % 2 == 0),
    ])
    origin_to(torso, (0, 0, .27)); parent_keep(torso, body)

    head = empty('Head', (.27, 0, .38), body)
    skull = blob('CatHead', [
        {'co': (.27, 0, .395), 'r': .105, 'size': (.95, 1.12, .95)},
        {'co': (.31, .062, .35), 'r': .052}, {'co': (.31, -.062, .35), 'r': .052},    # cheeks
        {'co': (.355, 0, .357), 'r': .04}, {'co': (.345, 0, .33), 'r': .026},         # muzzle, chin
        {'co': (.3, 0, .43), 'r': .058},                                               # forehead
    ], FUR, res=.01, ratio=.5)
    front = lambda y, z: surf(skull, (1, y, z), (-1, 0, 0))   # where the face actually is
    muzzle_z = .35
    mfx = front(0, muzzle_z).x
    paint(skull, [
        (CREAM, lambda c, n: (c.x > mfx - .045 and c.z < .368 and n.x > .1) or n.z < -.55),
        (DARK, lambda c, n: n.z > .5 and c.x > .25 and (abs(c.y) < .013 or .03 < abs(c.y) < .045)),
    ])
    parent_keep(skull, head)
    for s in (1, -1):
        sfx = 'L' if s > 0 else 'R'
        ear_piv = empty('Ear' + sfx, (.255, s * .056, .44), head)
        ear = cone('EarMesh' + sfx, .05, .004, .1, (.255, s * .07, .485), FUR, verts=4, rot=(-s * .32, 0, .78))
        inner = cone('EarIn' + sfx, .029, .002, .062, (.266, s * .068, .481), PINK, verts=4, rot=(-s * .32, 0, .78))
        for o in (ear, inner): parent_keep(o, ear_piv)
        b = front(s * .075, .36)
        parent_keep(ico('Blush' + sfx, .019, (b.x - .004, b.y, b.z), PINK, scale=(.45, 1, .6), sub=1), head)
        w0 = front(s * .03, .345)
        for k in range(3):
            wh = cone('Whisker%d%s' % (k, sfx), .0028, .0016, .14, (w0.x - .01, s * .095, .343 + (k - 1) * .012), CREAM, verts=4,
                      rot=(math.pi / 2, 0, -s * (.25 + (k - 1) * .12)))
            parent_keep(wh, head)
    eyes_open = empty('EyesOpen', (.27, 0, .38), head)
    eyes_shut = empty('EyesShut', (.27, 0, .38), head)
    for s in (1, -1):
        sfx = 'L' if s > 0 else 'R'
        e = front(s * .045, .403)
        parent_keep(ico('Iris' + sfx, .029, (e.x - .004, e.y, e.z), AMBER, scale=(.32, 1, 1.06)), eyes_open)
        parent_keep(ico('Pupil' + sfx, .0205, (e.x - .0005, e.y, e.z - .001), INK, scale=(.32, 1, 1.08)), eyes_open)
        parent_keep(ico('Shine' + sfx, .0085, (e.x + .006, e.y + s * .008, e.z + .011), WHITE, sub=2), eyes_open)
        parent_keep(ico('Shine2' + sfx, .004, (e.x + .006, e.y - s * .007, e.z - .009), WHITE, sub=1), eyes_open)
        parent_keep(arc('Lid' + sfx, .021, .0035, (e.x + .001, e.y, e.z + .004), INK), eyes_shut)
    # open mouth (hidden unless she meows or yawns)
    mo = front(0, .332)
    parent_keep(ico('MouthOpen', .02, (mo.x - .003, 0, mo.z), mat('MouthIn', 0x8E3A3A, .5), scale=(.35, .85, 1), sub=2), head)
    n = front(0, .372)
    parent_keep(cone('Nose', .019, .002, .018, (n.x + .006, 0, n.z), PINK, verts=3, rot=(math.pi, 0, math.pi / 2)), head)
    for s in (1, -1):
        m = front(s * .011, .337)
        parent_keep(box('Mouth' + ('L' if s > 0 else 'R'), (.006, .022, .006), (m.x + .002, m.y, m.z), INK, rot=(s * .6, 0, 0)), head)

    # legs: pivot at the hip, organic thigh/shin/paw, cream socks
    for name, x, y, back in (('LegFL', .15, .075, False), ('LegFR', .15, -.075, False), ('LegBL', -.15, .08, True), ('LegBR', -.15, -.08, True)):
        piv = empty(name, (x, y, .205), body)
        els = ([{'co': (x, y, .19), 'r': .07, 'size': (1.25, .85, 1.3)}, {'co': (x + .02, y, .08), 'r': .036, 'size': (1, 1, 1.6)}] if back
               else [{'co': (x, y, .17), 'r': .046, 'size': (1, 1, 1.5)}, {'co': (x + .005, y, .08), 'r': .035, 'size': (1, 1, 1.6)}])
        els.append({'co': (x + .02, y, .022), 'r': .038, 'size': (1.35, 1.05, .6)})
        leg = blob(name + 'Mesh', els, FUR, res=.012, ratio=.5)
        paint(leg, [(CREAM, lambda c, n: c.z < .055)])
        parent_keep(leg, piv)

    # tail: a chain of pivots, each with a short tapered segment
    parent = body
    for i in range(7):
        piv = empty('Tail%d' % i, (-.24 - i * .072, 0, .31), parent)
        r = .036 - i * .0027
        m = CREAM if i == 6 else (DARK if i % 2 else FUR)
        seg = cone('TailSeg%d' % i, r, r * .85, .082, (-.24 - i * .072 - .036, 0, .31), m, verts=7, rot=(0, math.pi / 2, 0))
        parent_keep(seg, piv)
        parent = piv
    parent_keep(ico('TailTip', .022, (-.24 - 7 * .072 + .01, 0, .31), CREAM, sub=1), parent)
    return root

# ---------------------------------------------------------------- people
def tube_strap(name, pts, r, m, seg=6):
    vs, fs = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.cross(Vector((0, 0, 1))); a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a).normalized()
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m); return o

def build_person():
    SKIN, COAT, COATD, TRIM = mat('Skin', 0xE0AC85), mat('Coat', 0x3F5E4A), mat('CoatDark', 0x2F4638), mat('Trim', 0xE2C28A)
    SCARF, HAIR, HAT, HATT = mat('Scarf', 0xC0392B), mat('Hair', 0x5A3720), mat('Hat', 0x8E3B35), mat('HatTrim', 0xF4E8D4)
    MITT, PANTS, BOOTS, SOLE = mat('Mitt', 0x6B4A35), mat('Pants', 0x3B3A4A), mat('Boots', 0x5A3A26), mat('Sole', 0x2A211C)
    EW, EYE, INK, BLUSH = mat('EyeWhite', 0xFFFFFF, .3), mat('Eye', 0x3A2A20, .3), mat('Ink', 0x1E1512, .4), mat('Blush', 0xEE9A8E)

    root = empty('Person', (0, 0, 0))
    torso = empty('Torso', (0, 0, 0), root)
    coat = blob('CoatBody', [
        {'co': (0, 0, 1.08), 'r': .175, 'size': (1.05, .75, 1.1)},
        {'co': (0, 0, .9), 'r': .18, 'size': (1.05, .8, 1.0)},
        {'co': (0, 0, .75), 'r': .2, 'size': (1.06, .86, .62)},
        {'co': (.17, 0, 1.19), 'r': .08}, {'co': (-.17, 0, 1.19), 'r': .08},
    ], COAT, res=.025, ratio=.45)
    paint(coat, [(COATD, lambda c, n: c.z < .72)])
    parent_keep(coat, torso)
    for i in range(3): parent_keep(ico('Button%d' % i, .018, (0, -.158, 1.12 - i * .12), TRIM, sub=1), torso)
    parent_keep(cone('Neck', .055, .05, .12, (0, 0, 1.36), SKIN, verts=8), torso)
    parent_keep(torus('Scarf', .12, .046, (0, 0, 1.31), SCARF), torso)
    parent_keep(box('ScarfTail', (.075, .03, .22), (.075, -.13, 1.2), SCARF, rot=(-.1, 0, .12), bevel=.008), torso)

    head = empty('Head', (0, 0, 1.47), torso)
    skull = blob('Face', [
        {'co': (0, 0, 1.52), 'r': .15, 'size': (1, 1, 1.08)},
        {'co': (0, -.03, 1.44), 'r': .1, 'size': (1, .9, .9)},
        {'co': (.06, -.08, 1.46), 'r': .05}, {'co': (-.06, -.08, 1.46), 'r': .05},
    ], SKIN, res=.016, ratio=.5)
    parent_keep(skull, head)
    face = lambda x, z: surf(skull, (x, -1, z), (0, 1, 0))
    nz = face(0, 1.49)
    parent_keep(ico('Nose', .028, (0, nz.y - .008, 1.49), SKIN, scale=(1, 1, 1.25), sub=1), head)
    for s in (1, -1):
        sfx = 'L' if s > 0 else 'R'
        side = surf(skull, (s * 1, 0, 1.5), (-s, 0, 0))
        parent_keep(ico('Ear' + sfx, .036, (side.x + s * .005, -.005, 1.5), SKIN, scale=(.5, 1, 1.25), sub=1), head)
        e = face(s * .055, 1.53)
        parent_keep(ico('EyeW' + sfx, .024, (e.x, e.y + .004, e.z), EW, scale=(1, .55, 1.12)), head)
        parent_keep(ico('Iris' + sfx, .015, (e.x, e.y - .01, e.z - .002), EYE), head)
        parent_keep(ico('Glint' + sfx, .005, (e.x - s * .005, e.y - .021, e.z + .007), EW, sub=1), head)
        b = face(s * .057, 1.578)
        parent_keep(box('Brow' + sfx, (.05, .012, .012), (b.x, b.y - .004, b.z), HAIR, rot=(0, -s * .15, 0)), head)
        c = face(s * .085, 1.465)
        parent_keep(ico('Cheek' + sfx, .022, (c.x, c.y + .002, c.z), BLUSH, scale=(1, .4, .7), sub=1), head)
    m = face(0, 1.443)
    parent_keep(box('SmileMid', (.022, .008, .007), (0, m.y - .002, 1.443), INK), head)
    for s in (1, -1):
        me = face(s * .017, 1.449)
        parent_keep(box('SmileEnd' + ('L' if s > 0 else 'R'), (.016, .008, .007), (s * .017, me.y - .002, 1.449), INK, rot=(0, -s * .55, 0)), head)

    def hair(name, extra):
        o = blob(name, [{'co': (0, .03, 1.6), 'r': .155, 'size': (1.02, 1.05, .72)}, {'co': (0, .07, 1.52), 'r': .135}] + extra, HAIR, res=.016, ratio=.5)
        parent_keep(o, head)
    hair('Hair_short', [])
    hair('Hair_long', [{'co': (0, .105, 1.42), 'r': .14, 'size': (1.08, .76, 1.32)}])   # falls over the back of the scarf, not through it
    hair('Hair_bun', [{'co': (0, .09, 1.72), 'r': .07}])
    hair('Hair_pony', [{'co': (0, .17, 1.46), 'r': .045, 'size': (1, 1, 2.3)}])
    beard = blob('Beard', [{'co': (0, -.075, 1.42), 'r': .1, 'size': (1.1, .8, .9)}, {'co': (.03, -.148, 1.466), 'r': .026}, {'co': (-.03, -.148, 1.466), 'r': .026}], HAIR, res=.014, ratio=.5)
    parent_keep(beard, head)

    def hat_dome(name, size, z, y=.01):
        return blob(name, [{'co': (0, y, z), 'r': .165, 'size': size}], HAT, res=.016, ratio=.5)
    beanie = hat_dome('Hat_beanie', (1.04, 1.04, .74), 1.625)
    for o in (torus('BeanieCuff', .155, .03, (0, .005, 1.585), HATT), ico('BeaniePom', .055, (0, .01, 1.79), HATT)): parent_keep(o, beanie)
    parent_keep(beanie, head)
    earflap = hat_dome('Hat_earflap', (1.05, 1.05, .7), 1.615)
    for s in (1, -1): parent_keep(box('Flap' + ('L' if s > 0 else 'R'), (.04, .085, .13), (s * .158, 0, 1.5), HAT, bevel=.012), earflap)
    parent_keep(ico('FlapPom', .04, (0, .01, 1.74), HATT, sub=1), earflap)
    parent_keep(earflap, head)
    cap = hat_dome('Hat_cap', (1.02, 1.02, .6), 1.62)
    parent_keep(box('Visor', (.2, .12, .016), (0, -.175, 1.6), HAT, rot=(-.18, 0, 0), bevel=.006), cap)
    parent_keep(ico('CapButton', .02, (0, .01, 1.72), HATT, sub=1), cap)
    parent_keep(cap, head)
    brim = cone('Hat_brim', .166, .15, .17, (0, .02, 1.715), HAT, verts=12)   # crown wide enough to cover the hair beneath
    for o in (cone('BrimDisc', .29, .29, .02, (0, .02, 1.635), HAT, verts=16), cone('BrimBand', .17, .168, .04, (0, .02, 1.66), HATT, verts=12)): parent_keep(o, brim)
    parent_keep(brim, head)
    hood = blob('Hat_hood', [{'co': (0, .04, 1.54), 'r': .2, 'size': (1.06, 1.02, 1.08)},
                             {'co': (0, -.14, 1.5), 'r': .16, 'size': (.9, 1, 1.0), 'neg': True}], HAT, res=.018, ratio=.5)
    parent_keep(torus('HoodRim', .135, .035, (0, -.09, 1.5), HATT, rot=(math.pi / 2, 0, 0)), hood)
    parent_keep(hood, head)
    kerchief = hat_dome('Hat_kerchief', (1.04, 1.06, .8), 1.585, y=.03)
    parent_keep(ico('KerchiefKnot', .035, (0, .14, 1.47), HAT, sub=1), kerchief)
    parent_keep(kerchief, head)
    # more hair: a curly crop, a braid down the back (clear of the scarf), and a moustache
    curly = blob('Hair_curly', [{'co': (0, .03, 1.6), 'r': .15, 'size': (1.02, 1.04, .7)}] +
                 [{'co': (math.cos(a) * .14, .03 + math.sin(a) * .14, 1.6 + (.03 if k % 2 else -.01)), 'r': .045} for k, a in enumerate([i * math.pi / 5 for i in range(10)])] +
                 [{'co': (math.cos(a) * .07, .03 + math.sin(a) * .07, 1.69), 'r': .045} for a in [i * math.pi / 3 for i in range(6)]], HAIR, res=.014, ratio=.5)
    parent_keep(curly, head)
    braid = blob('Hair_braid', [{'co': (0, .03, 1.6), 'r': .155, 'size': (1.02, 1.05, .72)}, {'co': (0, .07, 1.52), 'r': .135}] +
                 [{'co': (0, .175 + k * .006, 1.47 - k * .052), 'r': .036 - k * .002} for k in range(4)], HAIR, res=.014, ratio=.5)
    parent_keep(ico('BraidTie', .019, (0, .196, 1.29), HATT, sub=1), braid)
    parent_keep(braid, head)
    stache = blob('Mustache', [{'co': (s * .028, -.152, 1.462), 'r': .022, 'size': (1.4, .7, .7)} for s in (1, -1)], HAIR, res=.01, ratio=.5)
    parent_keep(stache, head)
    # earmuffs: a band over the top and two fluffy muffs
    muffs = empty('Earmuffs', (0, 0, 1.47), head)
    band = [(math.cos(a) * .172, 0, 1.5 + math.sin(a) * .245) for a in [i * math.pi / 10 for i in range(11)]]
    for i in range(len(band) - 1):
        parent_keep(cone('MuffBand%d' % i, .012, .012, ((band[i + 1][0] - band[i][0]) ** 2 + (band[i + 1][2] - band[i][2]) ** 2) ** .5 + .004,
                         ((band[i][0] + band[i + 1][0]) / 2, 0, (band[i][2] + band[i + 1][2]) / 2), HAT, verts=6, rot=(0, math.atan2(band[i + 1][0] - band[i][0], band[i + 1][2] - band[i][2]), 0)), muffs)
    for s in (1, -1): parent_keep(ico('Muff' + ('L' if s > 0 else 'R'), .052, (s * .17, -.005, 1.5), HATT, scale=(.7, 1, 1), sub=2), muffs)
    # ---- headwear and extras for the odd visitors and the regulars' signature looks
    STEEL = mat('Steel', 0xA9B0B8, .3); ICE = mat('IceCrown', 0xCFE7FB, .1); LENS = mat('GogLens', 0x5FA8C9, .15); GOLD = mat('Gold', 0xD9A441, .3)
    # Santa's hat: a soft red cone flopping to one side, a fur band and a pom
    santa = blob('Hat_santa', [{'co': (0, .01, 1.62), 'r': .165, 'size': (1.05, 1.05, .6)}, {'co': (.03, .03, 1.72), 'r': .11}, {'co': (.09, .06, 1.79), 'r': .07},
                               {'co': (.16, .08, 1.78), 'r': .05}, {'co': (.21, .09, 1.72), 'r': .038}], HAT, res=.016, ratio=.5)
    parent_keep(torus('SantaBand', .158, .035, (0, .005, 1.58), HATT, seg=16, ring=6), santa)
    parent_keep(ico('SantaPom', .045, (.235, .09, 1.68), HATT, sub=2), santa)
    parent_keep(santa, head)
    # a big full beard (Santa, the wizard, the not-a-yeti)
    bigb = blob('Beard_big', [{'co': (0, -.08, 1.4), 'r': .13, 'size': (1.15, .85, 1.1)}, {'co': (0, -.1, 1.29), 'r': .1, 'size': (1, .8, 1.2)},
                              {'co': (.07, -.13, 1.46), 'r': .045}, {'co': (-.07, -.13, 1.46), 'r': .045}, {'co': (0, -.157, 1.455), 'r': .03, 'size': (1.6, .7, .6)}], HAIR, res=.014, ratio=.5)
    parent_keep(bigb, head)
    # the wizard's hat: a tall bent cone with a wide brim and little stars
    wiz = empty('Hat_wizard', (0, 0, 1.62), head)
    parent_keep(cone('WizBrim', .26, .25, .02, (0, .01, 1.63), HAT, verts=16), wiz)
    pts = [(0, .01, 1.64), (.0, .02, 1.75), (.02, .04, 1.86), (.06, .07, 1.95), (.12, .1, 1.99)]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]; r0 = .15 * (1 - i / 4.2); r1 = .15 * (1 - (i + 1) / 4.2)
        d = Vector(b) - Vector(a); c = cone('WizCone%d' % i, r0, max(r1, .01), d.length + .01, tuple((Vector(a) + Vector(b)) / 2), HAT, verts=12)
        c.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); parent_keep(c, wiz)
    for k, (sx, sz) in enumerate(((.1, 1.7), (-.09, 1.76), (.05, 1.84), (-.03, 1.68))):
        parent_keep(ico('WizStar%d' % k, .014, (sx, -.11 + abs(sx) * .3, sz), GOLD, sub=1, scale=(1, .4, 1)), wiz)
    # reindeer antlers on a headband
    ant = empty('Antlers', (0, 0, 1.6), head)
    parent_keep(torus('AntBand', .158, .012, (0, .01, 1.62), HAT, rot=(math.pi / 2, 0, math.pi / 2), seg=16, ring=4), ant)
    for s in (1, -1):
        base = (s * .12, .01, 1.72)
        ANT = mat('Antler', 0xB98A57, .8)
        parent_keep(tube_strap('Antler' + ('L' if s > 0 else 'R'), [base, (s * .16, .0, 1.8), (s * .2, -.01, 1.88), (s * .22, .0, 1.95)], .022, ANT, seg=7), ant)
        parent_keep(tube_strap('Tine' + ('L' if s > 0 else 'R'), [(s * .17, .0, 1.82), (s * .12, -.03, 1.9)], .017, ANT, seg=7), ant)
        parent_keep(tube_strap('Tine2' + ('L' if s > 0 else 'R'), [(s * .205, -.005, 1.9), (s * .25, -.02, 1.96)], .014, ANT, seg=6), ant)
    # a knight's great helm: a steel barrel with a domed top, a riveted brow band, a reinforcing strip down the face
    # with the eye slits either side, breathing holes on the cheek, and a red plume streaming back from a crest
    STEELD = mat('SteelDark', 0x6E757D, .35)
    helm = empty('Hat_helmet', (0, 0, 1.53), head)
    def oval(o, sy=1.08):
        o.scale = (1, sy, 1); select_only(o); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); return o
    parent_keep(oval(cone('HelmBarrel', .18, .174, .27, (0, 0, 1.485), STEEL, verts=24)), helm)
    parent_keep(ico('HelmDome', .179, (0, 0, 1.62), STEEL, scale=(1, 1.08, .52), sub=3), helm)
    parent_keep(oval(torus('HelmBrow', .181, .011, (0, 0, 1.585), STEELD, seg=28, ring=5)), helm)
    parent_keep(oval(torus('HelmRim', .176, .01, (0, 0, 1.355), STEELD, seg=28, ring=5)), helm)
    for sx in (-1, 1):
        parent_keep(box('HelmSlit', (.075, .03, .024), (sx * .055, -.186, 1.55), INK, rot=(0, 0, -sx * .18)), helm)
    parent_keep(box('HelmStrip', (.032, .022, .255), (0, -.19, 1.49), STEELD, bevel=.006), helm)
    parent_keep(box('HelmBrowCross', (.15, .018, .022), (0, -.19, 1.585), STEELD, bevel=.005), helm)
    for k in range(6):   # breathing holes on the right cheek
        hx, hz = -.06 - (k % 3) * .028, 1.445 - (k // 3) * .03
        hy = -math.sqrt(max(0, .174 ** 2 - hx ** 2)) * 1.08 - .002
        parent_keep(cone('HelmBreath', .0065, .0065, .01, (hx, hy, hz), INK, verts=8, rot=(math.pi / 2, 0, math.atan2(hx, -hy))), helm)
    for k in range(14):  # rivets round the brow band
        an = k / 14 * 2 * math.pi
        parent_keep(ico('HelmRivet', .0065, (math.sin(an) * .19, -math.cos(an) * .19 * 1.08, 1.585), GOLD, sub=1), helm)
    parent_keep(box('Crest', (.022, .26, .045), (0, .01, 1.715), STEELD, bevel=.008), helm)
    parent_keep(blob('Plume', [{'co': (0, -.03 + k * .05, 1.76 + k * .012 - k * k * .009), 'r': .045 - k * .004} for k in range(6)], HAT, res=.012, ratio=.5), helm)
    # a crown of ice for the Winter Queen
    crown = empty('Hat_crown', (0, 0, 1.63), head)
    parent_keep(torus('CrownBand', .15, .016, (0, .01, 1.64), ICE, seg=18, ring=4), crown)
    for k in range(9):
        a = k / 9 * 2 * math.pi; h = .07 + (.05 if k % 2 == 0 else 0)
        parent_keep(cone('Spike%d' % k, .022, .002, h, (math.cos(a) * .15, .01 + math.sin(a) * .15, 1.65 + h / 2), ICE, verts=5), crown)
    # a ranger's campaign hat (pinched crown, flat brim) and a snowplow driver's hard hat
    rang = empty('Hat_ranger', (0, 0, 1.62), head)
    parent_keep(cone('RangerBrim', .25, .25, .016, (0, .01, 1.635), HAT, verts=16), rang)
    rc = cone('RangerCrown', .15, .11, .14, (0, .01, 1.71), HAT, verts=4); rc.rotation_euler = (0, 0, math.pi / 4); parent_keep(rc, rang)
    parent_keep(cone('RangerBand', .152, .15, .025, (0, .01, 1.655), HATT, verts=4, rot=(0, 0, math.pi / 4)), rang)
    hard = blob('Hat_hardhat', [{'co': (0, .01, 1.62), 'r': .17, 'size': (1.05, 1.08, .72)}], HAT, res=.016, ratio=.5)
    parent_keep(cone('HardBrim', .21, .2, .014, (0, -.01, 1.6), HAT, verts=16), hard)
    parent_keep(box('HardRidge', (.03, .3, .03), (0, .01, 1.74), HAT, bevel=.01), hard)
    parent_keep(hard, head)
    # sled goggles pushed up on the forehead
    gog = empty('Goggles', (0, 0, 1.6), head)
    parent_keep(torus('GogStrap', .158, .011, (0, .01, 1.6), mat('Ink', 0x1E1512, .4), seg=16, ring=4), gog)
    for s in (1, -1): parent_keep(ico('GogLens' + ('L' if s > 0 else 'R'), .036, (s * .045, -.155, 1.61), LENS, scale=(1.2, .5, .85), sub=1), gog)
    glasses = empty('Glasses', (0, 0, 1.47), head)
    for s in (1, -1): parent_keep(torus('Lens' + ('L' if s > 0 else 'R'), .03, .005, (s * .056, -.162, 1.53), INK, rot=(math.pi / 2, 0, 0), seg=12, ring=4), glasses)
    parent_keep(box('Bridge', (.03, .006, .006), (0, -.165, 1.54), INK), glasses)

    # other outfits: a puffy parka with a fur hem, and a knit roll-neck sweater (its hips show where the long coat would be)
    parka = blob('Coat_parka', [{'co': (0, 0, z), 'r': .19, 'size': (1.06, .8, .5)} for z in (1.16, 1.03, .9, .77)] +
                 [{'co': (.17, 0, 1.2), 'r': .085}, {'co': (-.17, 0, 1.2), 'r': .085}], COAT, res=.025, ratio=.45)
    parent_keep(hem('ParkaHem', parka, .032, HATT), parka)
    parent_keep(box('ParkaZip', (.012, .01, .5), (0, -.168, .97), TRIM), parka)
    parent_keep(parka, torso)
    sweater = blob('Coat_sweater', [{'co': (0, 0, 1.08), 'r': .175, 'size': (1.04, .74, 1.1)}, {'co': (0, 0, .92), 'r': .175, 'size': (1.03, .76, .75)},
                                    {'co': (.17, 0, 1.19), 'r': .08}, {'co': (-.17, 0, 1.19), 'r': .08}], COAT, res=.025, ratio=.45)
    parent_keep(hem('SweaterHem', sweater, .024, COATD, z=.83), sweater)
    parent_keep(torus('RollNeck', .085, .04, (0, 0, 1.32), COAT, seg=14, ring=6), sweater)
    parent_keep(blob('Hips', [{'co': (0, 0, .73), 'r': .17, 'size': (1.05, .78, .62)}], PANTS, res=.02, ratio=.5), sweater)
    parent_keep(sweater, torso)
    # a long cape from the shoulders (the wizard, the knight, the Winter Queen)
    CAPE = mat('Cape', 0x3A2E5A, .9)
    # a drape: a half-cylinder of cloth behind the body, narrow at the shoulders and flaring to the calves, with soft folds
    vs, fs, NA, NZ = [], [], 16, 10
    for j in range(NZ + 1):
        t = j / NZ; z = 1.3 - t * 1.0; r = .21 + t * .16
        for i in range(NA + 1):
            a = math.radians(-105 + 210 * i / NA); fold = .012 * math.sin(i * 1.6) * t
            vs.append((math.sin(a) * (r + fold) * 1.08, math.cos(a) * (r + fold) * .62 + .02, z))
    for j in range(NZ):
        for i in range(NA): a0 = j * (NA + 1) + i; fs.append((a0, a0 + 1, a0 + NA + 2, a0 + NA + 1))
    me = bpy.data.meshes.new('Coat_cape'); me.from_pydata(vs, [], fs); me.update()
    cape = bpy.data.objects.new('Coat_cape', me); coll().objects.link(cape); cape.data.materials.append(CAPE)
    sm = cape.modifiers.new('solid', 'SOLIDIFY'); sm.thickness = .012; select_only(cape); bpy.ops.object.modifier_apply(modifier=sm.name); bpy.ops.object.shade_flat()
    parent_keep(torus('CapeCollar', .14, .022, (0, .0, 1.31), CAPE, seg=16, ring=5), cape)
    parent_keep(ico('CapeClasp', .025, (0, -.15, 1.25), mat('Gold', 0xD9A441, .3), sub=1), cape)
    parent_keep(cape, torso)
    # the peddler's enormous pack, pots and a kettle hanging off it
    ped = empty('Pack_peddler', (0, 0, 1.0), torso)
    PK = mat('Pack', 0x6B5A3A, .85); POT = mat('Steel', 0xA9B0B8, .3)
    parent_keep(box('PedBody', (.36, .22, .52), (0, .26, 1.08), PK, bevel=.05), ped)
    parent_keep(box('PedRoll', (.4, .14, .12), (0, .26, 1.4), mat('Blanket', 0x8E3B35, .9), bevel=.05), ped)
    for k, (px, pz) in enumerate(((.2, 1.0), (-.21, .95), (.0, .78))):
        parent_keep(cone('PedPot%d' % k, .06, .05, .07, (px, .3, pz), POT, verts=10), ped)
        parent_keep(torus('PedPotHandle%d' % k, .03, .005, (px, .3, pz + .06), POT, rot=(math.pi / 2, 0, 0), seg=8, ring=3), ped)
    for s in (1, -1):
        parent_keep(tube_strap('PedStrap' + ('L' if s > 0 else 'R'), [(s * .12, .16, 1.24), (s * .13, .02, 1.31), (s * .15, -.14, 1.18), (s * .14, -.15, 1.0), (s * .13, .15, .9)], .016, PK), ped)
    # a small canvas backpack with straps over the shoulders
    pack = empty('Backpack', (0, 0, 1.0), torso)
    PACK = mat('Pack', 0x6B5A3A, .85)
    parent_keep(box('PackBody', (.26, .12, .3), (0, .2, 1.03), PACK, bevel=.03), pack)
    parent_keep(box('PackFlap', (.25, .04, .1), (0, .25, 1.15), PACK, rot=(.15, 0, 0), bevel=.015), pack)
    for s in (1, -1):
        parent_keep(tube_strap('PackStrap' + ('L' if s > 0 else 'R'), [(s * .1, .17, 1.18), (s * .12, .02, 1.3), (s * .14, -.14, 1.18), (s * .13, -.15, 1.02), (s * .12, .14, .92)], .012, PACK), pack)

    for s, side in ((1, 'L'), (-1, 'R')):
        arm = empty('Arm' + side, (s * .27, 0, 1.2), torso)
        upper = blob('Sleeve' + side, limb((s * .26, 0, 1.19), (s * .275, 0, .93), .05, .045), COAT, res=.016, ratio=.5)
        parent_keep(upper, arm)
        elbow = empty('Elbow' + side, (s * .275, 0, .94), arm)
        fore = blob('Forearm' + side, limb((s * .275, 0, .95), (s * .275, 0, .75), .045, .04), COAT, res=.016, ratio=.5)
        parent_keep(fore, elbow)
        parent_keep(torus('Cuff' + side, .05, .018, (s * .275, 0, .745), TRIM, seg=10, ring=4), elbow)
        mitt = blob('Mitt' + side, [{'co': (s * .275, -.01, .68), 'r': .05, 'size': (.8, 1.1, 1.15)}, {'co': (s * .245, -.045, .7), 'r': .022}], MITT, res=.012, ratio=.5)
        parent_keep(mitt, elbow)
    for s, side in ((1, 'L'), (-1, 'R')):
        leg = empty('Leg' + side, (s * .1, 0, .64), root)
        parent_keep(blob('Thigh' + side, limb((s * .1, 0, .68), (s * .1, 0, .33), .075, .064), PANTS, res=.016, ratio=.5), leg)
        knee = empty('Knee' + side, (s * .1, 0, .34), leg)
        parent_keep(blob('Shin' + side, limb((s * .1, 0, .36), (s * .1, 0, .1), .062, .055), PANTS, res=.016, ratio=.5), knee)
        boot = blob('Boot' + side, [{'co': (s * .1, -.035, .065), 'r': .075, 'size': (1.0, 1.6, .78)}, {'co': (s * .1, 0, .12), 'r': .066}], BOOTS, res=.014, ratio=.5)
        parent_keep(boot, knee)
        # rounded rubber sole that follows the boot's footprint instead of a flat plate
        parent_keep(blob('Sole' + side, [{'co': (s * .1, -.04, .03), 'r': .07, 'size': (.95, 1.62, .34)}], SOLE, res=.012, ratio=.5), knee)
    # ---- outfit detail, brought up to the knight's: seams, collars, pockets, belts, knit texture, trims. Every piece uses the
    #      role materials (Coat, CoatDark, Trim, HatTrim, Scarf, Boots), so each guest's colours carry through.
    coat = bpy.data.objects['CoatBody']; parka = bpy.data.objects['Coat_parka']; sweater = bpy.data.objects['Coat_sweater']
    front = lambda body, x, z: surf(body, (x, -1, z), (0, 1, 0))
    back = lambda body, x, z: surf(body, (x, 1, z), (0, -1, 0))
    # the long coat: a raised placket down the front, wide lapels, a belt and buckle, flapped pockets, a hem band, a back vent
    cd = empty('CoatDetail', (0, 0, 1.0), coat)
    parent_keep(tube_strap('CoatPlacket', [tuple(front(coat, .0, z) + Vector((0, .004, 0))) for z in (1.24, 1.1, .96, .82, .7)], .011, COATD, seg=6), cd)
    for sx in (1, -1):
        sd = 'L' if sx > 0 else 'R'; f = front(coat, sx * .085, 1.15)
        parent_keep(box('CoatLapel' + sd, (.06, .016, .15), (sx * .082, f.y + .003, 1.15), COATD, rot=(-.12, sx * .1, sx * .32), bevel=.006), cd)
        pk = front(coat, sx * .1, .84)
        parent_keep(box('CoatPocket' + sd, (.1, .016, .034), (sx * .1, pk.y + .002, .845), COATD, rot=(0, 0, sx * .06), bevel=.006), cd)
        parent_keep(ico('CoatPocketBtn' + sd, .009, (sx * .1, pk.y - .008, .84), TRIM, sub=1), cd)
    parent_keep(hem('CoatBelt', coat, .019, COATD, z=.95), cd)
    bf = front(coat, 0, .95); parent_keep(box('CoatBuckle', (.05, .014, .038), (0, bf.y - .014, .95), TRIM, bevel=.005), cd)
    parent_keep(box('CoatBucklePin', (.012, .006, .03), (0, bf.y - .022, .95), COATD), cd)
    parent_keep(hem('CoatHemBand', coat, .016, COATD), cd)
    bk = back(coat, 0, .74); parent_keep(box('CoatVent', (.012, .012, .14), (0, bk.y + .002, .73), COATD), cd)
    for sx in (1, -1):   # a seam over each shoulder
        parent_keep(tube_strap('CoatShoulderSeam', [(sx * .1, -.08, 1.27), (sx * .16, -.01, 1.28), (sx * .1, .07, 1.27)], .006, COATD, seg=5), cd)
    # the parka: quilted channels, a fur-ruffed hood bunched behind the neck, a zip pull, flapped hand-warmer pockets
    for k, z in enumerate((1.1, .97, .84)):
        parent_keep(hem('ParkaQuilt%d' % k, parka, .013, COATD, z=z, sink=.7), parka)
    parent_keep(blob('ParkaHood', [{'co': (0, .13, 1.3), 'r': .11, 'size': (1.3, .7, .6)}], COAT, res=.014, ratio=.5), parka)
    parent_keep(blob('ParkaRuff', [{'co': (math.cos(a) * .15, .02 + math.sin(a) * .1, 1.34 + math.sin(a) * .015), 'r': .036} for a in [math.radians(d) for d in range(-10, 200, 21)]], HATT, res=.01, ratio=.5), parka)
    zf = front(parka, 0, 1.2); parent_keep(box('ParkaZipPull', (.016, .01, .032), (0, zf.y - .012, 1.19), TRIM, bevel=.003), parka)
    for sx in (1, -1):
        pf = front(parka, sx * .1, .9)
        parent_keep(box('ParkaPocket' + ('L' if sx > 0 else 'R'), (.09, .018, .03), (sx * .1, pf.y - .002, .9), COATD, rot=(0, 0, -sx * .25), bevel=.007), parka)
    # the sweater: three cable-knit columns down the front, and a band of Nordic pattern across the chest
    for cx in (-.075, 0, .075):
        for ph in (0, math.pi):
            pts = [front(sweater, cx + .012 * math.sin(z * 55 + ph), z) for z in [.88 + i * .02 for i in range(14)]]
            parent_keep(tube_strap('SweaterCable', [tuple(q + Vector((0, .003, 0))) for q in pts], .0075, COAT, seg=5), sweater)
    for i in range(11):
        x = -.15 + i * .03; f = front(sweater, x, 1.17)
        parent_keep(ico('SweaterYoke', .016, (x, f.y + .003, 1.17), TRIM if i % 2 else HATT, sub=1, scale=(1, .45, 1.1), rot=(0, math.pi / 4, 0)), sweater)
        if i % 2 == 0:
            g = front(sweater, x, 1.22); parent_keep(ico('SweaterYokeDot', .009, (x, g.y + .003, 1.22), TRIM, sub=1, scale=(1, .45, 1)), sweater)
            g2 = front(sweater, x, 1.125); parent_keep(ico('SweaterYokeDot', .009, (x, g2.y + .003, 1.125), TRIM, sub=1, scale=(1, .45, 1)), sweater)
    # the scarf: stripes across the hanging tail and a fringe at its end
    tail = bpy.data.objects['ScarfTail']
    for z in (1.24, 1.16):
        parent_keep(box('ScarfStripe', (.079, .034, .018), (.075 + (1.2 - z) * .12, -.132 + (z - 1.2) * .1, z), TRIM, rot=(-.1, 0, .12)), tail)
    for k in range(6):
        fx = .05 + k * .011
        parent_keep(tube_strap('ScarfFringe', [(fx, -.141, 1.095), (fx + .002, -.145, 1.055)], .0045, SCARF, seg=4), tail)
    # elbow patches on every sleeve, and boots with a fur cuff and criss-cross laces
    for s2, side in ((1, 'L'), (-1, 'R')):
        arm = bpy.data.objects['Arm' + side]; sl = bpy.data.objects['Sleeve' + side]
        bp = surf(sl, (s2 * .27, 1, .98), (0, -1, 0))
        parent_keep(ico('ElbowPatch' + side, .03, (bp.x, bp.y + .004, .985), COATD, scale=(1, .35, 1.25), sub=2), arm)
        knee = bpy.data.objects['Knee' + side]; boot = bpy.data.objects['Boot' + side]
        parent_keep(torus('BootCuff' + side, .07, .02, (s2 * .1, 0, .16), HATT, seg=14, ring=5), knee)
        for k in range(3):
            bf = surf(boot, (s2 * .1, -1, .085 + k * .022), (0, 1, 0))
            for d in (1, -1):
                parent_keep(box('BootLace' + side, (.04, .006, .006), (s2 * .1, bf.y - .002, .085 + k * .022), TRIM, rot=(0, d * .45, 0)), knee)
    # the cape: a trimmed edge all down its hem
    cape = bpy.data.objects['Coat_cape']
    parent_keep(tube_strap('CapeHemTrim', [(math.sin(a) * .37 * 1.08, math.cos(a) * .37 * .62 + .02, .305) for a in [math.radians(-105 + 210 * i / 16) for i in range(17)]], .012, TRIM, seg=5), cape)
    # ---- the knight's armour, in groups that ride on the torso and on each limb
    coat = bpy.data.objects['CoatBody']
    GOLDK = mat('KnightGold', 0xD9A441, .3); STRAP = mat('KnightStrap', 0x5A3720, .7)
    kt = empty('Armor_knight', (0, 0, 1.0), torso)
    parent_keep(blob('Breastplate', [{'co': (0, -.012, 1.1), 'r': .19, 'size': (1.08, .88, .95)}, {'co': (0, -.02, .98), 'r': .175, 'size': (1.02, .9, .7)}], STEEL, res=.018, ratio=.55), kt)
    parent_keep(box('BreastRidge', (.014, .012, .27), (0, -.178, 1.06), STEELD, bevel=.004), kt)
    for sx in (-1, 1): parent_keep(box('BreastEdge', (.012, .01, .2), (sx * .13, -.15, 1.06), STEELD, rot=(0, 0, sx * .5)), kt)
    parent_keep(blob('Backplate', [{'co': (0, .03, 1.08), 'r': .18, 'size': (1.06, .84, .95)}], STEEL, res=.02, ratio=.5), kt)
    # a gold lion-ish boss on the chest: a round badge with a cross on it
    parent_keep(cone('ChestBadge', .042, .042, .01, (0, -.182, 1.12), GOLDK, verts=16, rot=(math.pi / 2, 0, 0)), kt)
    parent_keep(box('ChestCrossV', (.012, .006, .06), (0, -.189, 1.12), mat('KnightRed', 0xB8322A, .6)), kt)
    parent_keep(box('ChestCrossH', (.05, .006, .012), (0, -.189, 1.125), mat('KnightRed', 0xB8322A, .6)), kt)
    parent_keep(torus('Gorget', .125, .045, (0, 0, 1.32), STEEL, seg=20, ring=6), kt)
    parent_keep(torus('GorgetTop', .1, .03, (0, 0, 1.36), STEELD, seg=18, ring=5), kt)
    parent_keep(hem('Fauld1', coat, .02, STEEL, z=.86), kt)
    parent_keep(hem('Fauld2', coat, .02, STEELD, z=.8), kt)
    parent_keep(hem('KnightBelt', coat, .017, STRAP, z=.92), kt)
    parent_keep(box('BeltBuckle', (.05, .016, .04), (0, -.2, .92), GOLDK, bevel=.005), kt)
    # a baldric from the right shoulder to the left hip, carrying the scabbard behind the left hip
    parent_keep(tube_strap('Baldric', [(-.16, -.15, 1.28), (-.06, -.178, 1.17), (.06, -.18, 1.03), (.17, -.15, .92), (.215, -.02, .88)], .016, CAPE, seg=6), kt)
    parent_keep(tube_strap('BaldricBack', [(-.16, .12, 1.28), (.0, .16, 1.1), (.19, .12, .9)], .016, CAPE, seg=6), kt)
    top, end = Vector((.2, .07, .88)), Vector((.25, .25, .36)); d = (end - top).normalized()
    parent_keep(tube_strap('Scabbard', [tuple(top), tuple(top.lerp(end, .5)), tuple(end)], .022, STRAP, seg=8), kt)
    parent_keep(ico('ScabbardChape', .026, tuple(end + d * .01), GOLDK, sub=1, scale=(1, 1, 1.3)), kt)
    parent_keep(tube_strap('ScabbardLocket', [tuple(top - d * .005), tuple(top + d * .03)], .026, GOLDK, seg=8), kt)
    hilt0 = top - d * .03; hilt1 = top - d * .2
    parent_keep(tube_strap('SwordGrip', [tuple(hilt0), tuple(hilt1)], .013, STRAP, seg=6), kt)
    cg = box('SwordGuard', (.022, .16, .022), tuple(hilt0), GOLDK, bevel=.005); parent_keep(cg, kt)
    parent_keep(ico('SwordPommel', .022, tuple(hilt1 - d * .015), GOLDK, sub=1), kt)
    arms = [bpy.data.objects['ArmL'], bpy.data.objects['ArmR']]; elbows = [bpy.data.objects['ElbowL'], bpy.data.objects['ElbowR']]
    legs = [bpy.data.objects['LegL'], bpy.data.objects['LegR']]; knees = [bpy.data.objects['KneeL'], bpy.data.objects['KneeR']]
    for i, (sx, side) in enumerate(((1, 'L'), (-1, 'R'))):
        ga = empty('Armor_arm' + side, (sx * .27, 0, 1.2), arms[i])
        parent_keep(blob('Pauldron' + side, [{'co': (sx * .265, 0, 1.235), 'r': .092, 'size': (1.15, 1.12, .72)}], STEEL, res=.014, ratio=.55), ga)
        parent_keep(ico('PauldronLame' + side, .086, (sx * .275, 0, 1.165), STEELD, scale=(1.08, 1.06, .42), sub=2), ga)
        parent_keep(ico('PauldronLame2' + side, .08, (sx * .278, 0, 1.12), STEEL, scale=(1.02, 1.0, .36), sub=2), ga)
        parent_keep(ico('PauldronRivet' + side, .008, (sx * .3, -.07, 1.24), GOLDK, sub=1), ga)
        gf = empty('Armor_fore' + side, (sx * .275, 0, .94), elbows[i])
        parent_keep(ico('Couter' + side, .052, (sx * .275, .012, .94), STEEL, scale=(1, 1, .9), sub=2), gf)
        parent_keep(cone('Vambrace' + side, .055, .049, .16, (sx * .275, 0, .845), STEEL, verts=14), gf)
        parent_keep(torus('VambraceRim' + side, .05, .008, (sx * .275, 0, .77), STEELD, seg=14, ring=4), gf)
        gt = empty('Armor_thigh' + side, (sx * .1, 0, .64), legs[i])
        parent_keep(cone('Cuisse' + side, .098, .086, .24, (sx * .1, 0, .5), STEEL, verts=14), gt)
        gs = empty('Armor_shin' + side, (sx * .1, 0, .34), knees[i])
        parent_keep(ico('Poleyn' + side, .062, (sx * .1, -.025, .345), STEEL, scale=(1, .9, 1), sub=2), gs)
        parent_keep(ico('PoleynWing' + side, .03, (sx * .155, -.04, .345), STEELD, scale=(.6, 1, 1.2), sub=1), gs)
        parent_keep(cone('Greave' + side, .082, .07, .2, (sx * .1, 0, .22), STEEL, verts=14), gs)
    # ---- the nine special visitors' costumes (blender/costumes.py)
    exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'costumes.py'), encoding='utf8').read(), 'costumes.py', 'exec'), {**globals(), **locals()})
    return root

# ---------------------------------------------------------------- preview renders
def preview(root, path, cam_loc, target, size=640, hide=(), show=()):
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading
    sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = size; sc.render.resolution_y = size
    sc.render.image_settings.file_format = 'PNG'
    sc.render.film_transparent = False
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.18, 0.14, 0.12)
    cam = bpy.data.objects.get('PreviewCam')
    if not cam:
        cam = bpy.data.objects.new('PreviewCam', bpy.data.cameras.new('PreviewCam')); coll().objects.link(cam)
    cam.location = cam_loc
    d = Vector(target) - Vector(cam_loc)
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    cam.data.lens = 50
    sc.camera = cam
    for o in root.children_recursive:
        if o.name in hide: o.hide_render = True; [setattr(c, 'hide_render', True) for c in o.children_recursive]
        if o.name in show: o.hide_render = False; [setattr(c, 'hide_render', False) for c in o.children_recursive]
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
cat = build_cat()
export(cat, os.path.join(OUT, 'cat.glb'))
if PREVIEW:
    preview(cat, os.path.join(OUT, 'preview_cat_front.png'), (.95, -.75, .55), (.08, 0, .27), hide=['EyesShut', 'MouthOpen'])
    preview(cat, os.path.join(OUT, 'preview_cat_face.png'), (.75, -.22, .43), (.3, 0, .38), hide=['EyesShut', 'MouthOpen'])
    preview(cat, os.path.join(OUT, 'preview_cat_side.png'), (.05, -1.25, .4), (0, 0, .25), hide=['EyesShut', 'MouthOpen'])

bpy.ops.wm.read_factory_settings(use_empty=True)
person = build_person()
export(person, os.path.join(OUT, 'people.glb'))
if PREVIEW:
    HATS = ['Hat_beanie', 'Hat_earflap', 'Hat_cap', 'Hat_brim', 'Hat_hood', 'Hat_kerchief']
    HAIRS = ['Hair_short', 'Hair_long', 'Hair_bun', 'Hair_pony', 'Beard', 'Glasses']
    HAIRS += ['Hair_curly', 'Hair_braid', 'Mustache', 'Earmuffs', 'Coat_parka', 'Coat_sweater', 'Backpack', 'Hat_santa', 'Beard_big', 'Hat_wizard', 'Antlers', 'Hat_helmet', 'Hat_crown',
              'Hat_ranger', 'Hat_hardhat', 'Goggles', 'Coat_cape', 'Pack_peddler', 'Armor_knight', 'Armor_armL', 'Armor_armR', 'Armor_foreL', 'Armor_foreR', 'Armor_thighL', 'Armor_thighR', 'Armor_shinL', 'Armor_shinR']
    looks = [('A', ['Hat_beanie', 'Hair_short', 'Beard']), ('B', ['Hair_bun', 'Glasses']), ('C', ['Hat_hood', 'Hair_long']), ('D', ['Hat_brim', 'Hair_pony']),
             ('E', ['Hair_curly', 'Coat_parka', 'Earmuffs']), ('F', ['Hair_braid', 'Coat_sweater', 'Backpack']), ('G', ['Hair_long', 'Mustache', 'Hat_brim']),
             ('Santa', ['Hat_santa', 'Beard_big']), ('Wizard', ['Hat_wizard', 'Beard_big', 'Coat_cape']), ('Knight', ['Hat_helmet', 'Coat_cape', 'Armor_knight', 'Armor_armL', 'Armor_armR', 'Armor_foreL', 'Armor_foreR', 'Armor_thighL', 'Armor_thighR', 'Armor_shinL', 'Armor_shinR']), ('Queen', ['Hat_crown', 'Hair_long', 'Coat_cape']),
             ('Antlers', ['Antlers', 'Hair_short']), ('Ranger', ['Hat_ranger', 'Hair_short', 'Beard']), ('Hardhat', ['Hat_hardhat', 'Hair_short']), ('Goggles', ['Goggles', 'Hair_pony']), ('Peddler', ['Pack_peddler', 'Hat_cap'])]
    COATS = ['CoatBody', 'Button0', 'Button1', 'Button2']
    for tag, on in looks:
        alt = 'Coat_parka' in on or 'Coat_sweater' in on
        hide = HATS + HAIRS + (COATS if alt else []) + (['Scarf', 'ScarfTail'] if 'Coat_sweater' in on else [])
        preview(person, os.path.join(OUT, 'preview_person_%s.png' % tag), (.9, -2.6, 1.35), (0, 0, .95), hide=hide, show=on + ([] if alt else COATS + ['Scarf', 'ScarfTail']))
    preview(person, os.path.join(OUT, 'preview_person_F_back.png'), (-.9, 2.6, 1.35), (0, 0, .95), hide=HATS + HAIRS + COATS + ['Scarf', 'ScarfTail'], show=['Hair_braid', 'Coat_sweater', 'Backpack'])
if PREVIEW or '--costumes' in ARGS:
    # each special visitor on its own: every base part the costume replaces hidden, as the game does (COSTUMES there)
    BASE_HIDE = {
        'snowman': None, 'yeti': None,   # None: only the costume (and the scarf, for the snowman)
        'nutcracker': ['Hair_short', 'Beard', 'Scarf', 'ScarfTail', 'Button0', 'Button1', 'Button2', 'CoatDetail', 'BootCuffL', 'BootCuffR'],
        'elf': ['EarL', 'EarR', 'CoatHemBand', 'CoatBelt', 'CoatBuckle', 'CoatBucklePin', 'Scarf', 'ScarfTail', 'Button0', 'Button1', 'Button2', 'BootL', 'BootR', 'SoleL', 'SoleR', 'BootCuffL', 'BootCuffR'] + ['BootLace%s%s' % (sd, k) for sd in 'LR' for k in ('', '.001', '.002', '.003', '.004', '.005')],
        'jackfrost': ['Hair_short', 'Scarf', 'ScarfTail', 'Button0', 'Button1', 'Button2', 'CoatDetail', 'BootCuffL', 'BootCuffR'],
        'toymaker': ['Scarf', 'ScarfTail', 'Button0', 'Button1', 'Button2', 'CoatDetail'],
        'hiker': ['Scarf', 'ScarfTail'], 'mailman': ['Button0', 'Button1', 'Button2', 'CoatPlacket'],
        'fisherman': ['Scarf', 'ScarfTail', 'Hair_short', 'Button0', 'Button1', 'Button2', 'BootCuffL', 'BootCuffR'],
        'musician': ['Hair_short'], 'doctor': ['Scarf', 'ScarfTail', 'Button0', 'Button1', 'Button2'],
        'chef': ['Hair_short', 'Scarf', 'ScarfTail', 'Button0', 'Button1', 'Button2', 'CoatDetail'],
        'detective': ['Hair_short', 'Scarf', 'ScarfTail', 'Button0', 'Button1', 'Button2', 'CoatDetail'],
        'hockey': ['Hair_short', 'Scarf', 'ScarfTail', 'Button0', 'Button1', 'Button2', 'CoatDetail'],
        'farmer': ['Scarf', 'ScarfTail', 'Button0', 'Button1', 'Button2', 'CoatDetail', 'BootCuffL', 'BootCuffR'] + ['BootLace%s%s' % (sd, k) for sd in 'LR' for k in ('', '.001', '.002', '.003', '.004', '.005')],
    }
    ONLY = [a.split('=', 1)[1] for a in ARGS if a.startswith('--only=')]
    if ONLY: BASE_HIDE = {k: v for k, v in BASE_HIDE.items() if k in ONLY[0].split(',')}
    pdir = os.path.join(OUT, 'previews') if not PREVIEW else OUT
    os.makedirs(pdir, exist_ok=True)
    allc = [o for o in person.children_recursive if o.name.startswith('Costume_')]
    variants = [o for o in person.children_recursive if o.name.split('.')[0] in VARIANTS_ALL] if 'VARIANTS_ALL' in dir() else []
    for key, hide in BASE_HIDE.items():
        for o in person.children_recursive: o.hide_render = False
        for o in allc:
            if not o.name.startswith('Costume_' + key):
                o.hide_render = True; [setattr(c, 'hide_render', True) for c in o.children_recursive]
        for o in person.children_recursive:   # the optional parts stay off, as in the game
            if o.name.split('.')[0] in ('Hair_long', 'Hair_bun', 'Hair_pony', 'Hair_curly', 'Hair_braid', 'Beard', 'Beard_big', 'Mustache', 'Glasses', 'Earmuffs', 'Antlers', 'Goggles', 'Coat_parka', 'Coat_sweater', 'Coat_cape', 'Backpack', 'Pack_peddler') or o.name.startswith('Hat_') or o.name.startswith('Armor_'):
                o.hide_render = True; [setattr(c, 'hide_render', True) for c in o.children_recursive]
        if hide is None:
            keep = set()
            for o in allc:
                if o.name.startswith('Costume_' + key): keep |= {o, *o.children_recursive}
            if key == 'snowman':
                for n in ('Scarf', 'ScarfTail'): keep |= {bpy.data.objects[n], *bpy.data.objects[n].children_recursive}
            for o in person.children_recursive:
                if o.type == 'MESH' and o not in keep: o.hide_render = True
        else:
            for n in hide:
                o = bpy.data.objects.get(n)
                if o: o.hide_render = True; [setattr(c, 'hide_render', True) for c in o.children_recursive]
        sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
        preview(person, os.path.join(pdir, 'costume_%s.png' % key), (1.0, -2.9, 1.45), (0, 0, 1.0), hide=(), show=())
        preview(person, os.path.join(pdir, 'costume_%s_back.png' % key), (-1.0, 2.9, 1.45), (0, 0, 1.0), hide=(), show=())
print('BUILD_OK', OUT)
