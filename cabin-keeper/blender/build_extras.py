"""
Props added in the gameplay overhaul: things travelers carry, the story gifts, the slow pot, and the pond (dock, brazier, rod, fish).

  blender.exe -b --factory-startup --python build_extras.py -- <out_dir> [--preview <preview_dir>]

Writes extras.glb (then run glb_to_json.js). Every prop is a top-level node, built around its own origin in metres.
Axes (Blender, Z up): glTF export turns +Z into the game's up, and -Y into the game's +Z (the front, toward the viewer / into the room).

Conventions the game relies on:
  Carry_*   grip at the origin, the bag hanging below it (-Z), its long side along X, its front facing -Y.
            Faces using the material "CarryTint" are recoloured per traveler.
  Prop_parcel / Keep_globe   Ada's parcel (origin at its bottom) and the snow globe from it (origin at its base).
  Prop_painting   Inge's painting; origin at the nail. The game paints the picture onto "PaintingCanvas" (faces -Y).
  Gift_bell has a child empty "BellSwing" at the bracket pivot; the bell swings around it.
  Item_rod  grip at the origin, the rod along +Z, a child empty "RodTip" at the tip, the reel on the +Y side.
  Item_slowpot has a child "SlowSoup" (material "SlowSoup") the game shows, tints and raises.
  Pond_brazier has a child "BrazierFlames" the game shows when it is lit.
  Fish_*    nose along +X, real size, origin at the middle of the body.
"""
import bpy, math, os, sys
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', 'assets')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
ONLY = ARGS[ARGS.index('--only') + 1].split(',') if '--only' in ARGS else None   # preview just these props (name prefixes)
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat2(name, hexcol, rough=.85, metal=0.0, emit=None, strength=1.0, alpha=1.0):
    m = mat(name, hexcol, rough)
    b = m.node_tree.nodes.get('Principled BSDF')
    if b:
        b.inputs['Metallic'].default_value = metal
        if emit is not None:
            for k in ('Emission Color', 'Emission'):
                if k in b.inputs: b.inputs[k].default_value = (*lin(emit), 1)
            if 'Emission Strength' in b.inputs: b.inputs['Emission Strength'].default_value = strength
        if alpha < 1:
            b.inputs['Alpha'].default_value = alpha
            try: m.blend_method = 'BLEND'
            except Exception: pass
    return m

M = {k: mat2(k, *v) if isinstance(v, tuple) else mat(k, v) for k, v in {
    'Leather': (0x8A5A34, .7), 'LeatherD': (0x5A3720, .7), 'Strap': (0x3A2416, .7), 'Brass': (0xD9A441, .35, .7), 'Iron': (0x2B2826, .5, .5),
    'Galv': (0x8C989E, .45, .6), 'GalvD': (0x6E7A80, .5, .55), 'Paper': (0xF4E8D4, .9), 'PaperY': (0xF2DFA0, .9), 'Wax': (0xB9483B, .5),
    'Wicker': (0xB88A55, .9), 'WickerD': (0x8E6236, .9), 'Cane': (0xA07445, .8), 'Bread': (0xC98A4B, .9), 'BreadD': (0x9C6232, .9),
    'Gingham': (0xC0523F, .95), 'GinghamW': (0xF4E8D4, .95), 'CarryTint': (0x7A4E31, .75), 'Cork': (0xB9946A, .9), 'RodBlank': (0x3A2E2A, .4),
    'Fur': (0xB07A4A, 1.0), 'Muzzle': (0xE2C28A, 1.0), 'Ribbon': (0xE0505A, .8), 'Button': (0x1A1412, .3),
    'Yarn1': (0x9FD9A0, 1.0), 'Yarn2': (0xE8A0A0, 1.0), 'Yarn3': (0xF4E8D4, 1.0), 'Needle': (0xC9B48A, .5),
    'PoleRed': (0xC0523F, .5), 'Rubber': (0x2A211C, .8), 'Stone': (0xD8CDB8, .7), 'Glaze': (0x5F7F8E, .5), 'Linen': (0xC0523F, 1.0),
    'Chart': (0x1C2540, .9), 'Star': (0xFFF6E8, .4, 0, 0xFFF0D0, .8), 'StarGold': (0xF2B45C, .4, 0, 0xF2B45C, .6), 'FrameWood': (0x3E2A1D, .8),
    'CastIron': (0x2A2725, .5, .5), 'SlowSoup': (0xC9792E, .35), 'Plank1': (0x8A6A4A, .95), 'Plank2': (0x7A5A3D, .95), 'Plank3': (0x96744F, .95),
    'PostWood': (0x5A3E2A, .95), 'Snow': (0xEEF2F8, .95), 'Ember': (0xFF8A2A, .5, 0, 0xFF7A1A, 3.0), 'Flame': (0xFFC060, .5, 0, 0xFFA030, 4.0),
    'Coal': (0x2A1A14, .9, 0, 0x5A1A05, .6), 'Log': (0x5A3A22, .9), 'Reed': (0xA0864E, .9), 'ReedD': (0x6E5A36, .9), 'Cattail': (0x5A3A22, 1.0),
    'Rock': (0x7C8088, .95), 'RockD': (0x5E626A, .95), 'Bobber': (0xC9473A, .4), 'BobberW': (0xF4E8D4, .4), 'Line': (0xEDE6D6, .5),
    'Eye': (0x14100E, .2), 'EyeRing': (0xE8D7A8, .5), 'Bell': (0xD9A441, .28, .8),
}.items()}

roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o

def obj_from(name, verts, faces, mats, face_mat=None, smooth=False):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    for m in mats: o.data.materials.append(m)
    if face_mat:
        for i, p in enumerate(o.data.polygons): p.material_index = face_mat(i)
    for p in o.data.polygons: p.use_smooth = smooth
    return o

def lathe(name, prof, mats, mat_of=lambda k: 0, seg=32, at=(0, 0, 0), bottom=None, top=None, smooth=True):
    """Revolve an (r, z) profile around Z, centred on `at`."""
    ax, ay, az = at; vs, fs, fm = [], [], []; n = len(prof)
    for (r, z) in prof:
        for k in range(seg):
            a = k / seg * 2 * math.pi; vs.append((ax + math.cos(a) * r, ay + math.sin(a) * r, az + z))
    for i in range(n - 1):
        for k in range(seg):
            fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k)); fm.append(mat_of(i))
    if bottom is not None:
        vs.append((ax, ay, az + bottom)); c = len(vs) - 1
        for k in range(seg): fs.append((c, (k + 1) % seg, k)); fm.append(mat_of(0))
    if top is not None:
        vs.append((ax, ay, az + top)); c = len(vs) - 1; base = (n - 1) * seg
        for k in range(seg): fs.append((c, base + k, base + (k + 1) % seg)); fm.append(mat_of(n - 2))
    return obj_from(name, vs, fs, mats, face_mat=lambda f: fm[f], smooth=smooth)

def tube(name, pts, r, m, seg=10, up=None, caps=True, r_of=None):
    vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = (t.cross(Vector(up)).normalized() if up else t.orthogonal().normalized()); b = t.cross(a)
        rr = r_of(i / (n - 1)) if r_of else r
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * rr))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    if caps:
        vs.append(tuple(pts[0])); c0 = len(vs) - 1
        for k in range(seg): fs.append((c0, (k + 1) % seg, k))
        vs.append(tuple(pts[-1])); c1 = len(vs) - 1; base = (n - 1) * seg
        for k in range(seg): fs.append((c1, base + k, base + (k + 1) % seg))
    return obj_from(name, vs, fs, [m], smooth=True)

def loft_x(name, secs, seg, mats, face_mat=None, smooth=True, square=1.0):
    """Loft sections along X: secs = [(x, y_centre, z_centre, half_width_y, half_height_z)], closed at both ends.
    square < 1 flattens the ellipse toward a rounded rectangle (a case with flat sides)."""
    vs, fs = [], []
    sp = lambda c: math.copysign(abs(c) ** square, c)
    for (x, cy, cz, ry, rz) in secs:
        for k in range(seg):
            a = k / seg * 2 * math.pi; vs.append((x, cy + sp(math.cos(a)) * ry, cz + sp(math.sin(a)) * rz))
    n = len(secs)
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, (i + 1) * seg + k, (i + 1) * seg + (k + 1) % seg, i * seg + (k + 1) % seg))
    vs.append((secs[0][0], secs[0][1], secs[0][2])); c0 = len(vs) - 1; fs += [(c0, k, (k + 1) % seg) for k in range(seg)]
    vs.append((secs[-1][0], secs[-1][1], secs[-1][2])); c1 = len(vs) - 1; b = (n - 1) * seg; fs += [(c1, b + (k + 1) % seg, b + k) for k in range(seg)]
    o = obj_from(name, vs, fs, mats, face_mat=face_mat, smooth=smooth)
    import bmesh   # make sure every face points outward, so shading and the by-normal colouring are right
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); o.data.update()
    return o

def handle_arc(name, w, h, r, m, z0=0.0, y=0.0, cx=0.0, seg=8):
    """An arched carry handle from (cx-w/2, z0-h) up through the grip at (cx, z0) and down to (cx+w/2, z0-h)."""
    pts = [(cx + math.cos(a) * w / 2, y, z0 - h + math.sin(a) * h) for a in [math.pi - i / 16 * math.pi for i in range(17)]]
    return tube(name, pts, r, m, seg=seg)

def plate(name, outline, depth, m, at=(0, 0, 0), bevel=0.0):
    """A flat shape in the XZ plane (outline of (x, z)), given thickness along Y."""
    ax, ay, az = at; n = len(outline); vs = []
    for y in (-depth / 2, depth / 2):
        for (x, z) in outline: vs.append((ax + x, ay + y, az + z))
    fs = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    o = obj_from(name, vs, fs, [m])
    if bevel:
        mod = o.modifiers.new('bev', 'BEVEL'); mod.width = bevel; mod.segments = 2; mod.limit_method = 'ANGLE'
        select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name)
    return o

def smoothed(o, levels=1):
    mod = o.modifiers.new('sub', 'SUBSURF'); mod.levels = levels; mod.render_levels = levels
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name); bpy.ops.object.shade_smooth(); return o

X = [0.0]
def nx(step=1.0):
    X[0] += step; return X[0]

# ================================================================ things travelers carry
# ---- Wren's mail satchel: a soft leather bag, a deep flap with a brass buckle, a looped handle, letters peeking out
x = nx(); r = item('Carry_satchel', x)
body = box('SatchelBody', (.3, .1, .22), (x, 0, -.175), M['Leather'], bevel=.022); put(body, r)
put(box('SatchelGusset', (.312, .084, .2), (x, 0, -.18), M['LeatherD'], bevel=.01), r)
fl = [(-.157, .0), (.157, .0), (.157, -.07), (.12, -.115), (.0, -.13), (-.12, -.115), (-.157, -.07)]
put(plate('SatchelFlap', fl, .012, M['LeatherD'], at=(x, -.056, -.062), bevel=.004), r)
put(box('SatchelStrapV', (.026, .008, .1), (x, -.064, -.13), M['Strap'], bevel=.002), r)
put(box('SatchelBuckle', (.044, .01, .034), (x, -.068, -.17), M['Brass'], bevel=.003), r)
put(box('SatchelBuckleHole', (.026, .012, .016), (x, -.07, -.17), M['Strap']), r)
for i, (dx, rz) in enumerate([(-.075, -.14), (0, .05), (.07, .18)]):
    put(box('Letter%d' % i, (.12, .004, .085), (x + dx, .01 + i * .012, -.05 + (i % 2) * .008), M['PaperY' if i == 1 else 'Paper'], rot=(0, rz, 0)), r)
put(box('LetterSeal', (.018, .006, .018), (x, .015, -.03), M['Wax'], rot=(0, .05, .8)), r)
put(handle_arc('SatchelHandle', .14, .06, .009, M['Strap'], z0=0.0, y=0, cx=x), r)
for s in (-1, 1): put(torus('SatchelRing', .014, .004, (x + s * .07, 0, -.066), M['Brass'], rot=(math.pi / 2, 0, 0), seg=10, ring=4), r)

# ---- Teodor's fiddle case: the violin silhouette (wide lower bout, narrow neck), stitched rim, brass latches, a handle on the long side
x = nx(); r = item('Carry_case', x)
def case_w(u):   # u = 0 (bottom end) .. 1 (scroll end): half height of the case side profile
    return .1 * (1 - .15 * math.sin(u * math.pi * 2.6) ** 2) * (1 - .55 * max(0, u - .55) / .45) + .012
us = [i / 28 for i in range(29)]
end = lambda u: math.sqrt(max(0, 1 - ((2 * u - 1) ** 2) ** 6))    # the ends round off in plan
secs = [(x - .34 + u * .68, 0, -.17, max(.006, .052 * end(u)), max(.006, case_w(u) * end(u))) for u in us]
cs = loft_x('CaseBody', secs, 24, [M['LeatherD']], square=.45); put(cs, r)
seam = [(x - .34 + u * .68, 0, -.17 + case_w(u) * end(u) + .001) for u in us[1:-1]]
put(tube('CaseSeam', seam, .004, M['Strap'], seg=5, caps=True), r)
put(tube('CaseSeamB', [(sx, 0, -.17 - (sz + .17) - .34 + .34) for (sx, _, sz) in seam], .004, M['Strap'], seg=5, caps=True), r)
for s in (-1, 1): put(tube('CaseLid', [(x - .34 + u * .68, s * (.052 * end(u) + .0005), -.17 + (case_w(u) * end(u)) * .3) for u in us[2:-2]], .003, M['Strap'], seg=4), r)
for dx in (-.2, .12):
    put(box('CaseLatch', (.03, .014, .022), (x + dx, -.048, -.17 + case_w((dx + .34) / .68) - .012), M['Brass'], bevel=.003), r)
put(handle_arc('CaseHandle', .11, .042, .008, M['Strap'], z0=0.0, y=0, cx=x - .03), r)
for s in (-1, 1): put(box('CaseHandleFoot', (.022, .03, .012), (x - .03 + s * .055, 0, -.044), M['Brass'], bevel=.003), r)

# ---- Opal's knitting basket: a round wicker basket, a cane handle, yarn balls with their wound strands, two needles poking out
x = nx(); r = item('Carry_knit', x)
put(cone('KnitBase', .1, .1, .012, (x, 0, -.255), M['WickerD'], verts=20), r)
for k in range(8):
    zz = -.245 + k * .0145; rr = .1 + (.128 - .1) * (k / 7)
    w = torus('KnitWeave', rr, .0065, (x, 0, zz), M['Wicker' if k % 2 else 'WickerD'], seg=26, ring=5); w.scale = (1, 1, .9); put(w, r)
for st in range(16):
    a = st / 16 * 2 * math.pi; p0 = Vector((x + math.cos(a) * .101, math.sin(a) * .101, -.25)); p1 = Vector((x + math.cos(a) * .129, math.sin(a) * .129, -.14))
    put(tube('KnitStake', [tuple(p0), tuple(p1)], .0035, M['WickerD'], seg=4), r)
put(torus('KnitRim', .13, .009, (x, 0, -.14), M['Cane'], seg=28, ring=6), r)
put(handle_arc('KnitHandle', .25, .11, .008, M['Cane'], z0=0.0, cx=x), r)
for i, (dx, dy, m) in enumerate([(-.04, .02, 'Yarn1'), (.045, -.015, 'Yarn2'), (.0, -.045, 'Yarn3')]):
    c = (x + dx, dy, -.15)
    put(ico('Yarn%d' % i, .047, c, M[m], sub=3), r)
    for j in range(4):   # wound strands wrapping the ball
        put(torus('YarnWind', .047, .0035, c, M[m], rot=(j * .8 + i, j * .5, j * 1.1), seg=20, ring=4), r)
for i, (dx, ang) in enumerate([(-.03, .5), (.02, .8)]):
    put(cone('KnitNeedle%d' % i, .004, .003, .26, (x + dx, .01, -.1), M['Needle'], verts=6, rot=(0, ang - .65, 0)), r)
    put(ico('KnitNeedleKnob%d' % i, .008, (x + dx + math.sin(ang - .65) * .13, .01, -.1 + math.cos(ang - .65) * .13), M['Needle'], sub=1), r)

# ---- Hollis's ice-fishing pail: galvanized, ribbed, a wire bail, a short jigging rod with its little red reel
x = nx(); r = item('Carry_bucket', x)
put(lathe('PailBody', [(.0005, -.31), (.082, -.31), (.086, -.305), (.1, -.11), (.104, -.105), (.104, -.1), (.098, -.1), (.08, -.3), (.0005, -.3)], [M['Galv']], seg=28, at=(x, 0, 0)), r)
for zz, rr in ((-.27, .089), (-.2, .095), (-.14, .1)): put(torus('PailRib', rr, .003, (x, 0, zz), M['GalvD'], seg=28, ring=4), r)
bail = [(x + math.cos(a) * .102, 0, -.12 + math.sin(a) * .11) for a in [math.pi - i / 16 * math.pi for i in range(17)]]
put(tube('PailBail', bail, .0028, M['Iron'], seg=6), r)
put(tube('PailGrip', [(x - .025, 0, -.01), (x + .025, 0, -.01)], .009, M['PostWood'], seg=8), r)
for s in (-1, 1): put(cone('PailEar', .012, .012, .008, (x + s * .102, 0, -.12), M['GalvD'], verts=8, rot=(0, math.pi / 2, 0)), r)
put(tube('JigRod', [(x + .02, .02, -.25), (x + .05, .025, -.05), (x + .1, .03, .12)], .005, M['RodBlank'], seg=6, r_of=lambda u: .006 - u * .003), r)
put(cone('JigReel', .022, .022, .028, (x + .043, .045, -.12), M['Wax'], verts=12, rot=(math.pi / 2, 0, 0)), r)
put(cone('JigHandle', .014, .014, .06, (x + .03, .02, -.2), M['Cork'], verts=8, rot=(0, -.15, 0)), r)

# ---- Pip's stuffed bear, held by one paw: soft blobby body, round ears, a stitched muzzle, a red ribbon bow
x = nx(); r = item('Carry_bear', x)
bear = blob('BearBody', [{'co': (x, 0, -.14), 'r': .07, 'size': (1, .85, 1.15)}, {'co': (x, 0, -.035), 'r': .058},
                         {'co': (x - .045, 0, -.21), 'r': .03}, {'co': (x + .045, 0, -.21), 'r': .03},
                         {'co': (x - .07, 0, -.1), 'r': .024}, {'co': (x + .065, 0, -.02), 'r': .022}, {'co': (x + .04, 0, -.005), 'r': .02},
                         {'co': (x - .04, 0, .01), 'r': .022}, {'co': (x + .04, 0, .01), 'r': .022}], M['Fur'], res=.006, ratio=.5)
put(smoothed(bear), r)
put(ico('BearMuzzle', .026, (x, -.05, -.04), M['Muzzle'], scale=(1.1, .8, .8), sub=2), r)
put(ico('BearNose', .009, (x, -.072, -.033), M['Button'], scale=(1.3, 1, .9), sub=1), r)
for s in (-1, 1):
    put(ico('BearEye', .0075, (x + s * .024, -.05, -.012), M['Button'], sub=1), r)
    put(ico('BearEarIn', .012, (x + s * .04, -.016, .014), M['Muzzle'], scale=(1, .5, 1), sub=1), r)
put(torus('BearRibbon', .036, .007, (x, 0, -.075), M['Ribbon'], seg=16, ring=5), r)
for s in (-1, 1): put(ico('BearBow', .016, (x + s * .016, -.04, -.072), M['Ribbon'], scale=(1.3, .5, .8), sub=1), r)

# ---- a traveler's suitcase: rounded leather-cornered case, two straps, a handle, brass catches. Body colour = CarryTint
x = nx(); r = item('Carry_suitcase', x)
put(box('SuitBody', (.42, .13, .29), (x, 0, -.19), M['CarryTint'], bevel=.025), r)
put(box('SuitSeam', (.425, .135, .012), (x, 0, -.105), M['LeatherD'], bevel=.004), r)
for s in (-1, 1):
    put(box('SuitStrap', (.03, .138, .296), (x + s * .12, 0, -.19), M['LeatherD'], bevel=.004), r)
    put(box('SuitCatch', (.03, .012, .022), (x + s * .17, -.07, -.105), M['Brass'], bevel=.003), r)
    for zz in (-.05, -.33):
        put(ico('SuitCorner', .022, (x + s * .195, 0, zz), M['LeatherD'], scale=(1, 3.3, 1), sub=1), r)
put(handle_arc('SuitHandle', .1, .04, .01, M['Strap'], z0=0.0, cx=x), r)

# ---- a duffel: a soft canvas roll, end panels, two carry straps meeting at the grip. Body = CarryTint
x = nx(); r = item('Carry_duffel', x)
secs = [(x - .22 + u * .44, 0, -.17, .105 * (1 - (2 * u - 1) ** 8 * .3), .1 * (1 - (2 * u - 1) ** 8 * .3) * (1 + .06 * math.sin(u * 9))) for u in [i / 16 for i in range(17)]]
put(loft_x('DuffelBody', secs, 16, [M['CarryTint']]), r)
for s in (-1, 1): put(cone('DuffelEnd', .078, .078, .01, (x + s * .218, 0, -.17), M['LeatherD'], verts=16, rot=(0, math.pi / 2, 0)), r)
for s in (-1, 1):
    put(tube('DuffelStrap', [(x + s * .1, -.106, -.24), (x + s * .1, -.108, -.1), (x + s * .06, -.04, -.03), (x + s * .02, 0, 0)], .007, M['Strap'], seg=6), r)
    put(tube('DuffelStrapB', [(x + s * .1, .106, -.24), (x + s * .1, .108, -.1), (x + s * .06, .04, -.03), (x + s * .02, 0, 0)], .007, M['Strap'], seg=6), r)
put(tube('DuffelGrip', [(x - .03, 0, .0), (x + .03, 0, .0)], .012, M['LeatherD'], seg=8), r)
put(tube('DuffelZip', [(x - .2, 0, -.07), (x + .2, 0, -.07)], .004, M['Iron'], seg=5), r)

# ---- a forager's basket: rectangular wicker, a gingham cloth, a round loaf poking out. Cloth = CarryTint
x = nx(); r = item('Carry_basket', x)
put(box('ForBase', (.25, .17, .012), (x, 0, -.25), M['WickerD'], bevel=.004), r)
for k in range(7):
    zz = -.24 + k * .015
    for s in (-1, 1):
        put(box('ForWeaveL', (.252 + k * .004, .009, .013), (x, s * (.085 + k * .002), zz), M['Wicker' if (k + (s > 0)) % 2 else 'WickerD'], bevel=.003), r)
        put(box('ForWeaveE', (.009, .17 + k * .004, .013), (x + s * (.126 + k * .002), 0, zz), M['Wicker' if (k + (s < 0)) % 2 else 'WickerD'], bevel=.003), r)
put(tube('ForRim', [(x - .14, -.1, -.14), (x + .14, -.1, -.14), (x + .14, .1, -.14), (x - .14, .1, -.14), (x - .14, -.1, -.14)], .008, M['Cane'], seg=6, caps=False), r)
put(handle_arc('ForHandle', .27, .13, .008, M['Cane'], z0=0.0, cx=x), r)
gx, gy = 10, 8; cv, cf, cmi = [], [], []
for j in range(gy + 1):
    for i in range(gx + 1):
        u, v = i / gx, j / gy; px, py = -.15 + u * .3, -.11 + v * .22
        pz = -.135 + .02 * math.sin(u * math.pi) * math.sin(v * math.pi) + .004 * math.sin(u * 13 + v * 7)
        if u < .25: pz -= (.25 - u) * .3   # one corner flops over the rim
        cv.append((x + px, py, pz))
for j in range(gy):
    for i in range(gx):
        a0 = j * (gx + 1) + i; q = (a0, a0 + 1, a0 + gx + 2, a0 + gx + 1)
        cf += [q, tuple(reversed(q))]; cmi += [((i // 2) + (j // 2)) % 2] * 2
put(obj_from('ForCloth', cv, cf, [M['CarryTint'], M['GinghamW']], face_mat=lambda f: cmi[f]), r)
put(smoothed(ico('ForLoaf', .055, (x + .05, .02, -.115), M['Bread'], scale=(1.4, 1, .75), sub=2)), r)
for k in range(3): put(box('ForScore', (.006, .05, .004), (x + .02 + k * .025, .02, -.074), M['BreadD'], rot=(0, .2, .5)), r)

# ---- a metal toolbox: a pressed-steel box with a hinged lid line, end clasps and a folding handle. Body = CarryTint
x = nx(); r = item('Carry_toolbox', x)
put(box('ToolBody', (.36, .15, .13), (x, 0, -.135), M['CarryTint'], bevel=.008), r)
put(box('ToolLid', (.365, .155, .03), (x, 0, -.06), M['CarryTint'], bevel=.006), r)
put(box('ToolLidLine', (.37, .158, .006), (x, 0, -.076), M['Iron'], bevel=.002), r)
for s in (-1, 1):
    put(box('ToolClasp', (.012, .03, .04), (x + s * .184, 0, -.08), M['Galv'], bevel=.003), r)
    put(box('ToolPivot', (.018, .02, .02), (x + s * .055, 0, -.042), M['Galv'], bevel=.003), r)
put(tube('ToolHandle', [(x - .055, 0, -.042), (x - .05, 0, -.005), (x - .02, 0, .0), (x + .02, 0, .0), (x + .05, 0, -.005), (x + .055, 0, -.042)], .006, M['Galv'], seg=6), r)

# ---- a leather map / telescope tube with brass end caps and a carry strap
x = nx(); r = item('Carry_tube', x)
put(cone('TubeBody', .045, .045, .56, (x, 0, -.08), M['CarryTint'], verts=16, rot=(0, math.pi / 2, 0)), r)
for s in (-1, 1):
    put(cone('TubeCap', .05, .05, .04, (x + s * .285, 0, -.08), M['Brass'], verts=16, rot=(0, math.pi / 2, 0)), r)
    put(torus('TubeBand', .047, .004, (x + s * .17, 0, -.08), M['LeatherD'], rot=(0, math.pi / 2, 0), seg=16, ring=4), r)
put(tube('TubeStrap', [(x - .17, 0, -.035), (x - .1, 0, -.008), (x, 0, .0), (x + .1, 0, -.008), (x + .17, 0, -.035)], .006, M['Strap'], seg=6), r)

# ---- ski poles: two bamboo-and-steel poles gripped together, leather straps, snow baskets near the tips
x = nx(); r = item('Carry_poles', x)
for s in (-1, 1):
    dx = s * .02
    put(cone('PoleShaft', .009, .006, .95, (x + dx, 0, -.47), M['PoleRed'], verts=8), r)
    put(cone('PoleGrip', .016, .013, .12, (x + dx, 0, -.03), M['Rubber'], verts=10), r)
    put(torus('PoleStrap', .03, .004, (x + dx, -.02, .0), M['Strap'], rot=(0, math.pi / 2, 0), seg=12, ring=4), r)
    put(torus('PoleBasket', .04, .005, (x + dx, 0, -.86), M['Rubber'], seg=14, ring=4), r)
    for k in range(4): put(cone('PoleSpoke', .002, .002, .08, (x + dx, 0, -.86), M['Rubber'], verts=4, rot=(math.pi / 2, 0, k * math.pi / 4)), r)
    put(cone('PoleTip', .005, .001, .04, (x + dx, 0, -.96), M['Galv'], verts=6, rot=(math.pi, 0, 0)), r)

# ================================================================ story gifts
# ---- Ada's supper bell: an iron wall plate and scrolled bracket, the brass bell hanging from a swing pivot, a red bow
x = nx(); r = item('Gift_bell', x)
put(box('BellPlate', (.06, .015, .13), (x, -.008, .03), M['Iron'], bevel=.004), r)
for zz in (-.015, .075): put(ico('BellNail', .006, (x, -.017, zz), M['Galv'], sub=1), r)
arm = [(x, -.01, .07), (x, -.06, .085), (x, -.11, .08), (x, -.14, .068)]
put(tube('BellArm', arm, .0065, M['Iron'], seg=6), r)
scroll = [(x, -.01 - .03 * (1 - math.cos(a)) , .02 + .025 * math.sin(a)) for a in [i / 10 * math.pi * 1.2 for i in range(11)]]
put(tube('BellScroll', scroll, .005, M['Iron'], seg=6), r)
sw = empty('BellSwing', (x, -.135, .062), r)
put(tube('BellHanger', [(x, -.135, .066), (x, -.135, .04)], .004, M['Iron'], seg=6), sw)
prof = [(.004, .04), (.012, .038), (.017, .03), (.022, .01), (.028, -.02), (.04, -.05), (.05, -.062), (.052, -.068), (.047, -.068), (.036, -.05), (.024, -.02), (.017, .005), (.008, .025)]
put(lathe('BellCup', prof, [M['Bell']], seg=28, at=(x, -.135, 0)), sw)
put(tube('BellClapperRod', [(x, -.135, .02), (x, -.135, -.05)], .0025, M['Iron'], seg=5), sw)
put(ico('BellClapper', .011, (x, -.135, -.055), M['Iron'], sub=2), sw)
put(torus('BellBowRing', .02, .006, (x, -.135, .035), M['Ribbon'], seg=12, ring=5), sw)
for s in (-1, 1):
    put(ico('BellBowLoop', .014, (x + s * .02, -.15, .04), M['Ribbon'], scale=(1.4, .45, .8), sub=1), sw)
    put(box('BellBowTail', (.008, .004, .05), (x + s * .01, -.152, .005), M['Ribbon'], rot=(0, s * .25, 0)), sw)

# ---- Linnea's star chart: a dark linen chart in a wooden frame, raised stars, constellation threads in gold, a compass circle
x = nx(); r = item('Gift_chart', x)
W, H = .5, .4
for (w, h, zz, xx) in ((W, .04, H / 2 - .02, 0), (W, .04, -H / 2 + .02, 0), (.04, H, 0, W / 2 - .02), (.04, H, 0, -W / 2 + .02)):
    put(box('ChartFrame', (w, .035, h), (x + xx, 0, zz), M['FrameWood'], bevel=.006), r)
put(box('ChartLinen', (W - .06, .006, H - .06), (x, -.006, 0), M['Chart']), r)
import random
rnd = random.Random(7)
for i in range(70):
    sx, sz = (rnd.random() - .5) * (W - .08), (rnd.random() - .5) * (H - .08); s = .0022 + rnd.random() ** 3 * .006
    put(ico('ChartStar', s, (x + sx, -.011, sz), M['Star'], scale=(1, .4, 1), sub=1), r)
for line in ([(-.17, .07), (-.11, .1), (-.05, .06), (.02, .08), (.07, .02)], [(.08, -.08), (.13, -.04), (.18, -.07), (.15, -.12), (.08, -.08)], [(-.15, -.1), (-.1, -.06), (-.06, -.12)]):
    pts = [(x + a, -.012, b) for (a, b) in line]
    put(tube('ChartThread', pts, .0014, M['StarGold'], seg=4, caps=False), r)
    for (a, b) in line: put(ico('ChartBright', .0055, (x + a, -.013, b), M['Star'], scale=(1, .4, 1), sub=1), r)
put(torus('ChartCircle', .13, .0012, (x, -.011, 0), M['StarGold'], rot=(math.pi / 2, 0, 0), seg=48, ring=3), r)
put(box('ChartTag', (.07, .004, .02), (x + .15, -.011, -.15), M['Paper']), r)

# ---- Mags's sourdough crock: glazed stoneware with a blue band, a linen cloth tied over the top with twine
x = nx(); r = item('Gift_crock', x)
crock = [(.0005, 0), (.07, 0), (.078, .006), (.085, .04), (.086, .1), (.08, .145), (.074, .158), (.076, .165), (.07, .168), (.0005, .168)]
put(lathe('CrockBody', crock, [M['Stone']], seg=28, at=(x, 0, 0)), r)
put(lathe('CrockBand', [(.0862, .095), (.0868, .11), (.0866, .125)], [M['Glaze']], seg=28, at=(x, 0, 0), smooth=True), r)
cloth = [(.0005, .19), (.05, .188), (.08, .178), (.088, .165), (.09, .145), (.093, .13)]
cl = lathe('CrockCloth', cloth, [M['Linen']], seg=24, at=(x, 0, 0))
for v in cl.data.vertices:   # a soft, uneven drape with a few folds
    a = math.atan2(v.co.y, v.co.x - x); v.co.z -= max(0, (.17 - v.co.z)) * .5 * (1 + math.sin(a * 5)) * .5
put(cl, r)
put(torus('CrockTwine', .082, .0035, (x, 0, .158), M['Cane'], seg=28, ring=4), r)
put(ico('CrockKnot', .008, (x + .08, -.02, .156), M['Cane'], sub=1), r)

# ================================================================ kitchen
# ---- the slow pot: a squat cast-iron pot with ear handles on a three-legged trivet; the soup surface rises as it cooks
x = nx(); r = item('Item_slowpot', x)
put(torus('TrivetRing', .13, .011, (x, 0, 0), M['CastIron'], seg=24, ring=5), r)
for i in range(3):
    a = i * 2 * math.pi / 3 + .3
    put(tube('TrivetLeg', [(x + math.cos(a) * .128, math.sin(a) * .128, 0), (x + math.cos(a) * .15, math.sin(a) * .15, -.16)], .009, M['CastIron'], seg=6), r)
    put(ico('TrivetFoot', .013, (x + math.cos(a) * .152, math.sin(a) * .152, -.162), M['CastIron'], scale=(1, 1, .5), sub=1), r)
pot = [(.0005, .005), (.09, .005), (.115, .02), (.135, .07), (.14, .13), (.138, .185), (.15, .2), (.15, .21), (.13, .21), (.127, .19), (.13, .13), (.124, .07), (.105, .028), (.0005, .025)]
put(lathe('SlowPotBody', pot, [M['CastIron']], seg=32, at=(x, 0, 0)), r)
for s in (-1, 1):
    put(torus('SlowPotEar', .03, .008, (x + s * .155, 0, .175), M['CastIron'], rot=(math.pi / 2, 0, 0), seg=12, ring=5), r)
soup = lathe('SlowSoup', [(.0005, .17), (.128, .17)], [M['SlowSoup']], seg=32, at=(x, 0, 0), top=None); put(soup, r)

# ---- the fish bucket by the pantry: an enamelled pail with a wooden-gripped bail
x = nx(); r = item('Item_fishbucket', x)
put(lathe('FishPail', [(.0005, .004), (.11, .004), (.115, .012), (.14, .25), (.146, .26), (.14, .265), (.133, .258), (.108, .018), (.0005, .016)], [M['Galv']], seg=28, at=(x, 0, 0)), r)
for zz, rr in ((.06, .118), (.15, .128), (.22, .136)): put(torus('FishPailRib', rr, .003, (x, 0, zz), M['GalvD'], seg=28, ring=4), r)
put(tube('FishPailBail', [(x + math.cos(a) * .148, 0, .24 + math.sin(a) * .13) for a in [math.pi - i / 16 * math.pi for i in range(17)]], .0028, M['Iron'], seg=6), r)
put(tube('FishPailGrip', [(x - .03, 0, .37), (x + .03, 0, .37)], .01, M['PostWood'], seg=8), r)

# ================================================================ the pond
# ---- the dock: weathered planks on two stringers, posts with snow caps, a mooring cleat; runs out along +Y (the game's -Z)
x = nx(3); r = item('Pond_dock', x)
L = 1.75
for i in range(int(L / .2) + 1):
    yy = .05 + i * .2; jit = math.sin(i * 2.1) * .015
    m = [M['Plank1'], M['Plank2'], M['Plank3']][i % 3]
    put(box('DockPlank', (.95 + (i % 2) * .03, .18, .045), (x + jit, yy, .17), m, rot=(0, math.sin(i * 1.7) * .02, math.sin(i * 1.3) * .03), bevel=.006), r)
    if i % 3 == 1: put(smoothed(box('DockSnow', (.5 + math.sin(i) * .15, .13, .02), (x + math.sin(i * 3) * .15, yy, .199), M['Snow'], bevel=.006)), r)
for s in (-1, 1): put(box('DockStringer', (.07, L + .1, .07), (x + s * .38, L / 2, .115), M['PostWood'], bevel=.008), r)
for yy in (.0, .85, L):
    for s in (-1, 1):
        put(cone('DockPost', .055, .06, .55, (x + s * .47, yy, -.05), M['PostWood'], verts=9), r)
        put(smoothed(ico('DockPostSnow', .06, (x + s * .47, yy, .225), M['Snow'], scale=(1, 1, .45), sub=1)), r)
put(box('DockCleat', (.12, .03, .025), (x + .3, L - .05, .21), M['Iron'], bevel=.005), r)
put(torus('DockRope', .06, .01, (x + .3, L - .05, .205), M['Cane'], seg=16, ring=5), r)

# ---- the brazier: a riveted iron bowl on three splayed legs, split logs and a coal bed; flames in their own node
x = nx(2); r = item('Pond_brazier', x)
for i in range(3):
    a = i * 2 * math.pi / 3
    put(tube('BrazierLeg', [(x + math.cos(a) * .13, math.sin(a) * .13, .52), (x + math.cos(a) * .19, math.sin(a) * .19, .2), (x + math.cos(a) * .25, math.sin(a) * .25, 0)], .016, M['Iron'], seg=6), r)
put(torus('BrazierBrace', .19, .007, (x, 0, .22), M['Iron'], seg=20, ring=4), r)
bowl = [(.0005, .5), (.14, .51), (.22, .56), (.28, .66), (.3, .72), (.31, .73), (.295, .735), (.275, .67), (.215, .575), (.135, .53), (.0005, .525)]
put(lathe('BrazierBowl', bowl, [M['Iron']], seg=28, at=(x, 0, 0)), r)
for k in range(10):
    a = k / 10 * 2 * math.pi; put(ico('BrazierRivet', .008, (x + math.cos(a) * .282, math.sin(a) * .282, .68), M['Galv'], sub=1), r)
put(lathe('BrazierCoals', [(.0005, .6), (.2, .6), (.24, .63), (.0005, .64)], [M['Coal']], seg=20, at=(x, 0, 0)), r)
for k, (a, t) in enumerate([(0, .25), (2.0, -.2), (3.9, .15), (5.2, -.1)]):
    c = (x + math.cos(a) * .05, math.sin(a) * .05, .66 + k * .025)
    put(cone('BrazierLog', .035, .038, .32, c, M['Log'], verts=8, rot=(math.pi / 2 + t, 0, a)), r)
fl = empty('BrazierFlames', (x, 0, .68), r)
for k, (dx, dy, rr, hh) in enumerate([(0, 0, .09, .34), (.07, .04, .06, .24), (-.06, -.04, .065, .26), (.02, -.07, .05, .2)]):
    put(lathe('Flame%d' % k, [(.0005, 0), (rr, .03), (rr * .85, hh * .45), (rr * .4, hh * .8), (.0005, hh)], [M['Flame' if k % 2 == 0 else 'Ember']], seg=10, at=(x + dx, dy, .68)), fl)

# ---- Ada's rod rack: two posts, a crossbar, her old rod resting on it, a little tackle box underneath
x = nx(); r = item('Pond_rack', x)
for s in (-1, 1):
    put(cone('RackPost', .03, .035, .95, (x + s * .22, 0, .475), M['PostWood'], verts=8), r)
    put(smoothed(ico('RackSnow', .04, (x + s * .22, 0, .965), M['Snow'], scale=(1, 1, .45), sub=1)), r)
put(box('RackBar', (.52, .05, .04), (x, 0, .78), M['PostWood'], bevel=.006), r)
put(tube('RackRod', [(x - .3, -.03, .1), (x - .05, -.035, .805), (x + .15, -.04, 1.33)], .007, M['RodBlank'], seg=6, r_of=lambda u: .009 - u * .006), r)
put(cone('RackRodGrip', .014, .012, .2, (x - .27, -.03, .19), M['Cork'], verts=8, rot=(0, .27, 0)), r)
put(box('TackleBox', (.24, .13, .1), (x + .08, -.02, .05), M['CarryTint'], bevel=.008), r)
put(box('TackleLid', (.245, .135, .025), (x + .08, -.02, .11), M['Iron'], bevel=.004), r)

# ---- the rod you hold: a rubber butt cap, a cork grip banded with dark rings, a walnut reel seat between brass hoods, a
#      little red reel full of line on the +Y side, a tapering blank with a hook keeper, thread-wrapped guides, a tip-top,
#      and the line itself running from the reel up through every guide. Grip at the origin, the rod along +Z.
x = nx(); r = item('Item_rod', x)
WRAP, WALNUT2 = mat2('RodWrap', 0xB8322A, .5), mat2('RodSeatWood', 0x5A3A22, .45)
put(lathe('RodButt', [(.0005, -.035), (.012, -.035), (.016, -.03), (.0175, -.02), (.0005, -.02)], [M['Rubber']], seg=14, at=(x, 0, 0)), r)
put(lathe('RodCork', [(.0005, -.02), (.014, -.02), (.017, .0), (.016, .12), (.014, .2), (.0005, .2)], [M['Cork']], seg=14, at=(x, 0, 0)), r)
for z in (.035, .09, .15):   # dark composite cork rings banding the grip
    put(lathe('RodGripBand', [(.0168, z - .004), (.0172, z), (.0168, z + .004)], [M['RodBlank']], seg=14, at=(x, 0, 0)), r)
put(lathe('RodHoodLow', [(.0105, .2), (.0125, .203), (.0125, .216), (.0105, .218)], [M['Bell']], seg=14, at=(x, 0, 0)), r)
put(lathe('RodSeat', [(.0005, .216), (.0108, .216), (.0108, .27), (.0005, .27)], [WALNUT2], seg=14, at=(x, 0, 0)), r)
put(lathe('RodHoodHigh', [(.0105, .268), (.0125, .27), (.0125, .284), (.0098, .288)], [M['Bell']], seg=14, at=(x, 0, 0)), r)
put(tube('RodBlank', [(x, 0, .28), (x, 0, 1.25)], .008, M['RodBlank'], seg=10, r_of=lambda u: .008 - u * .0055), r)
put(lathe('RodLabel', [(.0082, .3), (.0086, .302), (.0086, .33), (.0082, .332)], [M['Bell']], seg=12, at=(x, 0, 0)), r)
put(box('ReelFoot', (.012, .03, .04), (x, .02, .243), M['Galv'], bevel=.002), r)
put(cone('ReelBody', .032, .032, .026, (x, .045, .243), M['Wax'], verts=20, rot=(0, math.pi / 2, 0)), r)
put(cone('ReelSpool', .024, .024, .02, (x, .045, .243), M['Line'], verts=18, rot=(0, math.pi / 2, 0)), r)
for k in range(4):   # the spokes on the reel's face
    a2 = k / 4 * math.pi
    put(box('ReelSpoke', (.003, .05, .004), (x + .0135, .045, .243), M['Galv'], rot=(a2, 0, 0)), r)
put(torus('ReelRim', .032, .0025, (x + .013, .045, .243), M['Galv'], rot=(0, math.pi / 2, 0), seg=20, ring=4), r)
put(tube('ReelCrank', [(x + .016, .045, .243), (x + .02, .065, .263)], .003, M['Galv'], seg=5), r)
put(ico('ReelKnob', .007, (x + .02, .068, .266), M['PostWood'], sub=1), r)
put(torus('RodHookKeeper', .004, .0011, (x, .009, .31), M['Galv'], rot=(math.pi / 2, 0, 0), seg=10, ring=3), r)
guides = [(.45, .0072), (.65, .0064), (.85, .0056), (1.03, .0048), (1.18, .004)]
for zz, gr in guides:
    br = .008 - (zz - .28) / .97 * .0055
    put(torus('RodGuide', gr, .0012, (x, br + gr + .002, zz), M['Galv'], rot=(math.pi / 2, 0, 0), seg=10, ring=3), r)
    put(tube('RodGuideFoot', [(x, br, zz - .014), (x, br + .002, zz), (x, br, zz + .014)], .0013, M['Galv'], seg=4), r)
    put(lathe('RodGuideWrap', [(br + .0004, zz - .02), (br + .0012, zz - .018), (br + .0012, zz + .018), (br + .0004, zz + .02)], [WRAP], seg=10, at=(x, 0, 0)), r)
put(torus('RodTipTop', .003, .0012, (x, .0055, 1.248), M['Galv'], rot=(math.pi / 2, 0, 0), seg=10, ring=3), r)
line = [(x, .045 - .024, .243)] + [(x, (.008 - (zz - .28) / .97 * .0055) + gr + .002, zz) for zz, gr in guides] + [(x, .0055, 1.248)]
put(tube('RodLine', line, .0005, M['Line'], seg=3), r)
empty('RodTip', (x, 0, 1.25), r)

# ---- the bobber: red cap, cream belly, a little antenna
x = nx(); r = item('Item_bobber', x)
bb = smoothed(ico('BobberTop', .03, (x, 0, .0), M['Bobber'], scale=(1, 1, .9), sub=2))
for v in bb.data.vertices: v.co.z = max(v.co.z, 0)          # the red cap: the top half only
put(bb, r)
bl = smoothed(ico('BobberBelly', .03, (x, 0, 0), M['BobberW'], scale=(1, 1, .9), sub=2))
for v in bl.data.vertices: v.co.z = min(v.co.z, 0)          # the cream belly: the bottom half only
put(bl, r)
put(cone('BobberStem', .004, .002, .04, (x, 0, .045), M['BobberW'], verts=6), r)

# ---- cattails and reeds in a clump
x = nx(); r = item('Pond_reeds', x)
rnd = random.Random(3)
for k in range(9):
    a = rnd.random() * 2 * math.pi; d = rnd.random() * .12; bx, by = x + math.cos(a) * d, math.sin(a) * d
    h = .35 + rnd.random() * .4; lean = ((rnd.random() - .5) * .14, (rnd.random() - .5) * .14)
    pts = [(bx, by, 0), (bx + lean[0] * .4, by + lean[1] * .4, h * .5), (bx + lean[0], by + lean[1], h)]
    put(tube('ReedStem', pts, .006, M['Reed' if k % 2 else 'ReedD'], seg=5, r_of=lambda u: .007 - u * .003), r)
    if k % 3 == 0:
        put(cone('Cattail', .016, .016, .08, (bx + lean[0], by + lean[1], h - .02), M['Cattail'], verts=8, rot=(lean[1] * 2, -lean[0] * 2, 0)), r)
    if k % 2 == 1:   # a long flat leaf arching over
        leaf = [(bx, by, 0), (bx + lean[0] * 2, by + lean[1] * 2, h * .6), (bx + lean[0] * 4.5, by + lean[1] * 4.5, h * .7), (bx + lean[0] * 6, by + lean[1] * 6, h * .55)]
        put(tube('ReedLeaf', leaf, .004, M['Reed'], seg=4, r_of=lambda u: .006 * (1 - u * .8)), r)

# ---- two shore rocks, lumpy and faceted, with snow settled on top
for i, (sx, sy, sz) in enumerate(((1.0, .8, .55), (.8, .65, .5))):
    x = nx(); r = item('Pond_rock%d' % (i + 1), x)
    rk = blob('RockBody', [{'co': (x, 0, .06), 'r': .2, 'size': (sx, sy, sz)}, {'co': (x + .08, .05, .1), 'r': .12}, {'co': (x - .07, -.04, .05), 'r': .13}], M['Rock'], res=.03, ratio=.35)
    paint(rk, [(M['Snow'], lambda c, n: n.z > .75), (M['RockD'], lambda c, n: c.z < .04)]); put(rk, r)

# ================================================================ fish
def fish(name, length, back, side, belly, fin, spots=None, bars=None, gold=False):
    x = nx(); r = item(name, x)
    L = length
    secs = []
    for i in range(17):
        u = i / 16; xx = x - L / 2 + u * L
        hz = .5 * L * .26 * max(.06, math.sin(min(.999, .08 + u * .92) * math.pi) ** .8) * (1 - .35 * (1 - u) ** 3)
        hy = hz * .48
        secs.append((xx, 0, hz * .1, hy, hz))
    body = loft_x(name + 'Body', secs, 14, [M[side]] if isinstance(side, str) else [side])
    for m in (back, belly): body.data.materials.append(M[m] if isinstance(m, str) else m)
    def hz_at(px):   # the body's half height at this point along it
        u = min(1, max(0, (px - (x - L / 2)) / L)); return max(1e-4, .5 * L * .26 * max(.06, math.sin(min(.999, .08 + u * .92) * math.pi) ** .8) * (1 - .35 * (1 - u) ** 3))
    for p in body.data.polygons:   # dark back, coloured flanks, pale belly: by height on the body
        k = (p.center.z - hz_at(p.center.x) * .1) / hz_at(p.center.x)
        p.material_index = 1 if k > .5 else 2 if k < -.45 else 0
    if bars:
        for p in body.data.polygons:
            u = (p.center.x - (x - L / 2)) / L
            if p.material_index == 0 and int(u * 9) % 2 == 0 and .2 < u < .8: p.material_index = 1
    put(body, r)
    tail = [(0, 0), (-.18, .12), (-.22, .14), (-.15, 0), (-.22, -.14), (-.18, -.12)]
    put(plate(name + 'Tail', [(x - L / 2 + .02 * L + a * L, b * L) for (a, b) in tail], .012 * L * 4, M[fin], bevel=.0), r)
    dor = [(-.12, .1), (.08, .1), (.02, .2), (-.08, .17)]
    put(plate(name + 'Dorsal', [(x + a * L, b * L) for (a, b) in dor], .008 * L * 4, M[fin]), r)
    for s in (-1, 1):
        pec = plate(name + 'Pec', [(x + .18 * L, -.02 * L), (x + .08 * L, -.06 * L), (x + .14 * L, -.075 * L)], .005 * L * 4, M[fin], at=(0, s * .035 * L, 0)); pec.rotation_euler = (s * .5, 0, 0); put(pec, r)
        put(ico(name + 'EyeRing', .03 * L, (x + .38 * L, s * .044 * L, .025 * L), M['EyeRing'], scale=(1, .4, 1), sub=1), r)
        put(ico(name + 'Eye', .02 * L, (x + .385 * L, s * .049 * L, .025 * L), M['Eye'], scale=(1, .4, 1), sub=1), r)
    if spots:
        rs = random.Random(len(name))
        for k in range(14):
            u = .2 + rs.random() * .55; s = rs.choice((-1, 1)); zz = (rs.random() - .3) * .07 * L
            hz = .5 * L * .26 * math.sin((.08 + u * .92) * math.pi) ** .8
            put(ico(name + 'Spot', .011 * L, (x - L / 2 + u * L, s * hz * .48 * .92, zz), M[spots], scale=(1, .3, 1), sub=1), r)
    return r
M['PerchBack'] = mat2('PerchBack', 0x5A6A2E, .4); M['PerchSide'] = mat2('PerchSide', 0xC9B04A, .35, .1); M['PerchBelly'] = mat2('PerchBelly', 0xEDE0A8, .4); M['PerchFin'] = mat2('PerchFin', 0xD9662E, .5)
M['TroutBack'] = mat2('TroutBack', 0x3E4F3A, .35); M['TroutSide'] = mat2('TroutSide', 0x6E7F5A, .3, .15); M['TroutBelly'] = mat2('TroutBelly', 0xE09A6A, .4); M['TroutFin'] = mat2('TroutFin', 0xC9573A, .5); M['TroutSpot'] = mat2('TroutSpot', 0xE8D7A8, .5)
M['CharBack'] = mat2('CharBack', 0x2F4552, .35); M['CharSide'] = mat2('CharSide', 0x55707E, .3, .2); M['CharBelly'] = mat2('CharBelly', 0xD8604A, .4); M['CharFin'] = mat2('CharFin', 0xD8604A, .5); M['CharSpot'] = mat2('CharSpot', 0xF2C9A0, .5)
M['GoldBack'] = mat2('GoldBack', 0xC98A1F, .25, .6, 0x5A3A00, .4); M['GoldSide'] = mat2('GoldSide', 0xE8B23A, .22, .7, 0x6A4500, .5); M['GoldBelly'] = mat2('GoldBelly', 0xF7DC8A, .3, .5, 0x5A4000, .3); M['GoldFin'] = mat2('GoldFin', 0xE07B2C, .4, .3)
fish('Fish_perch', .22, 'PerchBack', 'PerchSide', 'PerchBelly', 'PerchFin', bars=True)
fish('Fish_trout', .3, 'TroutBack', 'TroutSide', 'TroutBelly', 'TroutFin', spots='TroutSpot')
fish('Fish_char', .36, 'CharBack', 'CharSide', 'CharBelly', 'CharFin', spots='CharSpot')
fish('Fish_golden', .32, 'GoldBack', 'GoldSide', 'GoldBelly', 'GoldFin', spots='GoldBelly')

# ---- the rest of the pond, each its own shape (not the trout recoloured): fish_x lofts a body from a height profile
# along it (u = 0 at the tail, 1 at the nose), colours it back/flank/belly by height (plus a stripe or mottling), and
# adds its own fins as flat plates in the XZ plane (outlines in fractions of the length, from the middle of the body).
def fish_x(name, L, back, side, belly, fin, prof, width=.48, fins=(), tail=None, eye_u=.38, eye_z=.025, stripe=None, mottle=None, belly_dots=None, extra=None):
    x = nx(); r = item(name, x)
    def hz_at(u): return max(1e-4, .5 * L * prof(min(1, max(0, u))))
    secs = []
    for i in range(25):
        u = i / 24; xx = x - L / 2 + u * L; hz = hz_at(u); secs.append((xx, 0, hz * .1, hz * width, hz))
    body = loft_x(name + 'Body', secs, 16, [M[side]]); [body.data.materials.append(M[m]) for m in (back, belly)]
    if stripe: body.data.materials.append(M[stripe])
    if mottle: body.data.materials.append(M[mottle])
    rs = random.Random(len(name) * 7)
    for p in body.data.polygons:
        u = (p.center.x - (x - L / 2)) / L; k = (p.center.z - hz_at(u) * .1) / hz_at(u)
        p.material_index = 1 if k > .45 else 2 if k < -.45 else 0
        if stripe and -.08 < k < .14 and .12 < u < .9: p.material_index = 3
        if mottle and p.material_index in (0, 1) and rs.random() < .34: p.material_index = 3 + (1 if stripe else 0)
    put(body, r)
    tl = tail or [(0, 0), (-.18, .12), (-.22, .14), (-.15, 0), (-.22, -.14), (-.18, -.12)]
    put(plate(name + 'Tail', [(x - L / 2 + .02 * L + a * L, b * L) for (a, b) in tl], .05 * L, M[fin]), r)
    for (outline, m, th) in fins:
        put(plate(name + 'Fin', [(x + a * L, b * L) for (a, b) in outline], th * L, M[m]), r)
    for sgn in (-1, 1):
        pec = plate(name + 'Pec', [(x + (eye_u - .2) * L, -.02 * L), (x + (eye_u - .3) * L, -.06 * L), (x + (eye_u - .24) * L, -.075 * L)], .02 * L, M[fin], at=(0, sgn * .035 * L, 0)); pec.rotation_euler = (sgn * .5, 0, 0); put(pec, r)
        uy = .5 + eye_u; hy = hz_at(uy) * width
        put(ico(name + 'EyeRing', .03 * L, (x + eye_u * L, sgn * hy * .92, eye_z * L), M['EyeRing'], scale=(1, .4, 1), sub=1), r)
        put(ico(name + 'Eye', .02 * L, (x + (eye_u + .005) * L, sgn * (hy * .92 + .005 * L), eye_z * L), M['Eye'], scale=(1, .4, 1), sub=1), r)
    if belly_dots:
        for k in range(belly_dots[1]):
            u = .15 + rs.random() * .7; sgn = rs.choice((-1, 1)); hz = hz_at(u); zz = (rs.random() - .25) * hz * 1.1
            put(ico(name + 'Spot', belly_dots[2] * L, (x - L / 2 + u * L, sgn * hz * width * math.sqrt(max(.05, 1 - (zz / hz) ** 2)) * .97, zz + hz * .1), M[belly_dots[0]], scale=(1.6 if belly_dots[3] else 1, .3, 1), sub=1), r)
    if extra: extra(r, x, L, hz_at, width)
    return r
def taper(depth, peak=.55, nose=.3, tail=.06):
    """A body height profile: 'depth' tall at 'peak' along it, easing to a 'tail' wrist and a 'nose' fraction at the snout."""
    def f(u):
        if u < peak: k = math.sin(u / peak * math.pi / 2); return depth * (tail + (1 - tail) * k ** 1.3)
        k = (u - peak) / (1 - peak); return depth * (1 - (1 - nose) * k ** 1.6)
    return f
for k, v in {'SmeltBack': (0x4E6E5A, .3, .3), 'SmeltSide': (0xC8D4D8, .2, .6), 'SmeltBelly': (0xEEF2F2, .3, .4), 'SmeltFin': (0xB8C4C0, .4), 'SmeltStripe': (0x9FC8C8, .15, .8, 0x2A5A5A, .3),
             'WhiteBack': (0x5E6A72, .3, .3), 'WhiteSide': (0xD8DEE2, .25, .5), 'WhiteBelly': (0xF4F4F0, .35), 'WhiteFin': (0x9AA4A8, .5),
             'GrayBack': (0x4A4A5E, .3, .2), 'GraySide': (0x8E8AA6, .25, .45), 'GrayBelly': (0xE2DCE8, .35), 'GrayFin': (0x6A5A8A, .45), 'GraySail': (0x7A4E9A, .4, .1, 0x3A1A5A, .25), 'GraySpot': (0x1E1A22, .4), 'GraySailDot': (0xD8505A, .4),
             'BurbotBack': (0x4A4026, .7), 'BurbotSide': (0x7A6A3A, .65), 'BurbotBelly': (0xD8CCA0, .6), 'BurbotFin': (0x5E5230, .7), 'BurbotMottle': (0x3A3020, .75),
             'PikeBack': (0x2F4A2A, .4), 'PikeSide': (0x5E7A3A, .35, .1), 'PikeBelly': (0xE8E2C0, .4), 'PikeFin': (0xB85A3A, .5), 'PikeSpot': (0xE2DCA0, .45),
             'SturBack': (0x4A4A40, .55), 'SturSide': (0x7A7A68, .5), 'SturBelly': (0xE0D8C8, .5), 'SturFin': (0x5A5A4E, .55), 'SturScute': (0xC8C0A8, .45)}.items():
    M[k] = mat2(k, *v)
# rainbow smelt: small and slender, olive back, silver flanks with a shining stripe, a little adipose fin
fish_x('Fish_smelt', .17, 'SmeltBack', 'SmeltSide', 'SmeltBelly', 'SmeltFin', taper(.19, .55, .35, .1), stripe='SmeltStripe',
       fins=[([(-.06, .07), (.06, .07), (.0, .15)], 'SmeltFin', .03), ([(-.3, .05), (-.24, .05), (-.28, .085)], 'SmeltFin', .03), ([(-.2, -.07), (-.06, -.07), (-.14, -.13)], 'SmeltFin', .03)],
       tail=[(0, 0), (-.16, .1), (-.2, .13), (-.13, 0), (-.2, -.13), (-.16, -.1)])
# lake whitefish: a humped back behind a small head, all silver, a deep forked tail
fish_x('Fish_whitefish', .32, 'WhiteBack', 'WhiteSide', 'WhiteBelly', 'WhiteFin', taper(.31, .62, .3, .08), width=.42,
       fins=[([(-.04, .13), (.1, .12), (.0, .27)], 'WhiteFin', .025), ([(-.3, .08), (-.25, .08), (-.28, .12)], 'WhiteFin', .025), ([(-.22, -.08), (-.1, -.09), (-.18, -.16)], 'WhiteFin', .025)],
       tail=[(0, 0), (-.14, .13), (-.24, .19), (-.13, 0), (-.24, -.19), (-.14, -.13)])
# arctic grayling: a tall purple sail of a dorsal fin with red dots, a lilac-grey body peppered with black spots up front
def grayling_extra(r, x, L, hz, w):
    for k in range(7):   # red dots on the sail
        a, b = -.15 + k * .05, .2 + (k % 2) * .05
        for sgn in (-1, 1): put(ico('Fish_graylingSailDot', .009 * L, (x + a * L, sgn * .014 * L, b * L), M['GraySailDot'], scale=(1, .3, 1), sub=1), r)
fish_x('Fish_grayling', .3, 'GrayBack', 'GraySide', 'GrayBelly', 'GrayFin', taper(.23, .6, .35, .08), width=.42, belly_dots=('GraySpot', 10, .009, False),
       fins=[([(-.2, .09), (.16, .11), (.1, .3), (-.06, .32), (-.2, .24)], 'GraySail', .028), ([(-.33, .06), (-.28, .06), (-.31, .1)], 'GrayFin', .025), ([(-.22, -.07), (-.1, -.08), (-.18, -.14)], 'GrayFin', .025)],
       extra=grayling_extra)
# burbot: long and round like an eel, mottled, a long low second dorsal and anal fin, a rounded tail and one chin barbel
def burbot_extra(r, x, L, hz, w):
    put(tube('Fish_burbotBarbel', [(x + .45 * L, 0, -hz(.95) * .7), (x + .47 * L, 0, -hz(.95) * 1.15), (x + .46 * L, .004, -hz(.95) * 1.45)], .006 * L, M['BurbotFin'], seg=5), r)
    for sgn in (-1, 1): put(tube('Fish_burbotNostril', [(x + .49 * L, sgn * .02 * L, hz(.98) * .3), (x + .51 * L, sgn * .022 * L, hz(.98) * .5)], .004 * L, M['BurbotFin'], seg=4), r)
fish_x('Fish_burbot', .44, 'BurbotBack', 'BurbotSide', 'BurbotBelly', 'BurbotFin', taper(.16, .7, .55, .3), width=.78, mottle='BurbotMottle', eye_u=.42, eye_z=.03,
       fins=[([(-.4, .05), (-.02, .07), (-.04, .1), (-.38, .09)], 'BurbotFin', .02), ([(.04, .07), (.12, .07), (.08, .11)], 'BurbotFin', .02), ([(-.4, -.05), (-.04, -.06), (-.06, -.09), (-.38, -.085)], 'BurbotFin', .02)],
       tail=[(0, .04), (-.06, .07), (-.11, .05), (-.13, 0), (-.11, -.05), (-.06, -.07), (0, -.04)], extra=burbot_extra)
# northern pike: long, a flat duck-bill snout, the dorsal and anal fins set far back by the tail, rows of pale bean spots, red fins
def pike_extra(r, x, L, hz, w):
    put(box('Fish_pikeJaw', (.16 * L, .07 * L, .014 * L), (x + .42 * L, 0, -.006 * L), M['PikeBelly'], bevel=.004), r)
    put(box('Fish_pikeSnout', (.15 * L, .065 * L, .012 * L), (x + .42 * L, 0, .012 * L), M['PikeBack'], bevel=.004), r)
fish_x('Fish_pike', .56, 'PikeBack', 'PikeSide', 'PikeBelly', 'PikeFin', taper(.17, .45, .32, .12), width=.5, belly_dots=('PikeSpot', 26, .011, True), eye_u=.33, eye_z=.03,
       fins=[([(-.38, .06), (-.24, .07), (-.27, .14), (-.35, .13)], 'PikeFin', .02), ([(-.38, -.06), (-.26, -.06), (-.3, -.12), (-.36, -.12)], 'PikeFin', .02), ([(-.04, -.07), (.04, -.07), (0, -.11)], 'PikeFin', .02)],
       tail=[(0, 0), (-.12, .09), (-.18, .12), (-.11, 0), (-.18, -.12), (-.12, -.09)], extra=pike_extra)
# lake sturgeon ("Old Whiskers"): an armoured old thing, rows of bony scutes, a pointed snout with four barbels, and a
# shark's tail with its top lobe swept long
def sturgeon_extra(r, x, L, hz, w):
    for k in range(11):   # the scutes: a ridge along the back and a row down each flank
        u = .2 + k * .065; z = hz(u)
        put(cone('Fish_sturgeonScute', .016 * L, .002 * L, .03 * L, (x - L / 2 + u * L, 0, z * 1.08 + .01 * L), M['SturScute'], verts=5), r)
        for sgn in (-1, 1): put(cone('Fish_sturgeonScute', .012 * L, .002 * L, .022 * L, (x - L / 2 + u * L, sgn * z * w * .95, z * .25), M['SturScute'], verts=5, rot=(sgn * -math.pi / 2, 0, 0)), r)
    put(cone('Fish_sturgeonSnout', .03 * L, .004 * L, .1 * L, (x + .53 * L, 0, -.005 * L), M['SturBack'], verts=8, rot=(0, math.pi / 2, 0)), r)
    for k in range(4):   # four whiskers in a row under the snout
        yy = (k - 1.5) * .014 * L
        put(tube('Fish_sturgeonBarbel', [(x + .5 * L, yy, -.02 * L), (x + .505 * L, yy * 1.2, -.05 * L), (x + .5 * L, yy * 1.3, -.07 * L)], .0035 * L, M['SturBelly'], seg=4), r)
fish_x('Fish_sturgeon', .72, 'SturBack', 'SturSide', 'SturBelly', 'SturFin', taper(.16, .5, .4, .1), width=.6, eye_u=.38, eye_z=.035,
       fins=[([(-.34, .07), (-.24, .08), (-.27, .13)], 'SturFin', .018), ([(-.32, -.06), (-.24, -.07), (-.28, -.11)], 'SturFin', .018), ([(.16, -.06), (.28, -.06), (.2, -.14)], 'SturFin', .018)],
       tail=[(0, .03), (-.1, .08), (-.24, .19), (-.2, .1), (-.1, -.02), (-.13, -.07), (-.06, -.05), (0, -.03)], extra=sturgeon_extra)

# ================================================================ upgrades you can see
for k, v in {'Moss': (0x6E7F3E, 1.0), 'MossD': (0x4E5E2C, 1.0), 'MossL': (0x95A35A, 1.0), 'Curtain': (0xA9503F, .95), 'CurtainD': (0x7E3A2E, .95),
             'Sash': (0xE8DCC7, .7), 'Pane': (0xCFE3EE, .1), 'Cork': (0xB98A5A, 1.0), 'Postcard': (0xF4E8D4, .9), 'Pin': (0xC0523F, .4),
             'Herb': (0x7E9A5A, 1.0), 'HerbD': (0x5A7040, 1.0), 'Lavender': (0x8E7AB0, 1.0), 'SignWood': (0x8A5A34, .9), 'SignWoodD': (0x5A3720, .9),
             'Chain': (0x2B2826, .5), 'Copper': (0xC27A4A, .35), 'Tin2': (0x7A8A94, .45)}.items():
    M[k] = mat2(k, *v)

# ---- moss insulation: a strip of moss tufts packed into an inside corner, floor to ceiling (stands at the origin, rises +Z)
x = nx(); r = item('Up_moss', x)
rs = random.Random(11)
els = []
for k in range(44):
    z = .03 + k * .06 + rs.random() * .02
    els.append({'co': (x + (rs.random() - .5) * .05, (rs.random() - .5) * .05, z), 'r': .04 + rs.random() * .035, 'size': (1 + rs.random() * .6, 1 + rs.random() * .4, .7)})
mo = blob('MossStrip', els, M['Moss'], res=.014, ratio=.45)
paint(mo, [(M['MossL'], lambda c, n: n.z > .4 or (c.x - x) < -.03), (M['MossD'], lambda c, n: n.z < -.4 or (c.y) > .03)])
put(mo, r)
for k in range(9):   # loose wisps hanging out of the gap
    z0 = .2 + k * .28 + rs.random() * .1
    put(tube('MossWisp', [(x + .03, -.02, z0), (x + .06 + rs.random() * .03, -.04, z0 - .05), (x + .05, -.05, z0 - .1)], .006, M['MossL'], seg=4), r)

# ---- the inner sash of a double window: a painted frame with a cross bar, a second pane, and curtains tied back (1.3 wide, 1.05 tall; scale for other windows)
x = nx(); r = item('Up_window', x)
W, Hh = 1.3, 1.05
for (w, h, xx, zz) in ((W, .06, 0, Hh / 2), (W, .06, 0, -Hh / 2), (.06, Hh, W / 2, 0), (.06, Hh, -W / 2, 0), (W, .04, 0, 0), (.04, Hh, 0, 0)):
    put(box('SashBar', (w, .04, h), (x + xx, 0, zz), M['Sash'], bevel=.008), r)
put(box('SashPane', (W - .06, .006, Hh - .06), (x, .01, 0), M['Pane']), r)
for s in (-1, 1):   # gathered curtains, tied back with a cord
    cx = x + s * (W / 2 + .08)
    secs = [(cx + math.sin(t * 9) * .012, -.06, Hh / 2 + .06 - t * (Hh + .1), .055 - .03 * math.exp(-((t - .55) / .12) ** 2), .06) for t in [i / 18 for i in range(19)]]
    vs, fs = [], []
    seg = 10
    for (sx, sy, sz, rx, ry) in secs:
        for k in range(seg):
            a = k / seg * 2 * math.pi; vs.append((sx + math.cos(a) * rx * (1 + .25 * math.sin(a * 4)), sy + math.sin(a) * ry * .45, sz))
    n = len(secs)
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    put(obj_from('Curtain', vs, fs, [M['Curtain']], smooth=True), r)
    put(torus('CurtainTie', .045, .008, (cx, -.06, Hh / 2 + .06 - .55 * (Hh + .1)), M['CurtainD'], rot=(0, 0, 0), seg=12, ring=4), r)
put(cone('CurtainRod', .012, .012, W + .45, (x, -.06, Hh / 2 + .09), M['Iron'], verts=8, rot=(0, math.pi / 2, 0)), r)

# ---- iron firedogs: a pair of andirons with ball finials that cradle the logs
x = nx(); r = item('Up_firedogs', x)
for s in (-1, 1):
    xx = x + s * .24
    put(box('DogBar', (.04, .42, .035), (xx, 0, .05), M['Iron'], bevel=.006), r)
    put(tube('DogPost', [(xx, -.19, .03), (xx, -.2, .2), (xx, -.18, .3)], .016, M['Iron'], seg=8), r)
    put(ico('DogBall', .03, (xx, -.18, .33), M['Brass'], sub=2), r)
    for yy in (-.17, .17): put(box('DogFoot', (.08, .03, .03), (xx, yy, .015), M['Iron'], bevel=.004), r)

# ---- extra quilts: three folded quilts stacked in a shallow basket
x = nx(); r = item('Up_quiltstack', x)
put(box('QStackBase', (.5, .36, .1), (x, 0, .05), M['Wicker'], bevel=.015), r)
for k, m in enumerate(['Curtain', 'Sash', 'Yarn1']):
    q = box('QuiltFold', (.46, .32, .07), (x + (k - 1) * .01, (k - 1) * .008, .135 + k * .072), M[m], bevel=.025)
    put(smoothed(q), r)
    for j in range(3): put(box('QuiltStitch', (.46, .003, .004), (x + (k - 1) * .01, -.161, .12 + k * .072 + j * .012), M['GlazeD'] if 'GlazeD' in M else M['Strap']), r)

# ---- a tin of bait for the rod rack
x = nx(); r = item('Up_bait', x)
put(cone('BaitTin', .06, .06, .05, (x, 0, .025), M['Tin2'], verts=16), r)
put(cone('BaitLid', .063, .063, .012, (x + .03, .02, .058), M['Copper'], verts=16, rot=(.35, 0, 0)), r)
for k in range(5): put(tube('Worm', [(x + (k - 2) * .015, -.01, .04), (x + (k - 2) * .015 + .01, .005, .052), (x + (k - 2) * .015, .02, .046)], .004, M['Ribbon'], seg=5), r)

# ================================================================ a lived-in inn
# ---- the inn sign: a carved board hanging from two chains, a bowl of soup with three curls of steam carved into it; front faces -Y
x = nx(); r = item('Deco_sign', x)
put(box('SignBoard', (.7, .05, .36), (x, 0, -.3), M['SignWood'], bevel=.02), r)
put(box('SignRim', (.74, .04, .4), (x, .012, -.3), M['SignWoodD'], bevel=.015), r)
bowl_prof = [(.0005, .0), (.1, .0), (.13, .03), (.15, .07), (.0005, .07)]
bw = lathe('SignBowl', bowl_prof, [M['Cream'] if 'Cream' in M else M['Paper']], seg=24, at=(x, -.03, -.39))
bw.scale = (1, .25, 1); put(bw, r)
for k in range(3):
    pts = [(x + (k - 1) * .07 + .015 * math.sin(t * 6 + k), -.03, -.31 + t * .17) for t in [i / 8 for i in range(9)]]
    put(tube('SignSteam', pts, .008, M['Paper'], seg=5), r)
for s in (-1, 1):
    for k in range(4): put(torus('SignChain', .018, .004, (x + s * .28, 0, -.1 + k * .03), M['Chain'], rot=(0, (k % 2) * math.pi / 2, 0), seg=8, ring=3), r)

# ---- the corkboard for guests' postcards (12 pin spots in a 4x3 grid), front faces -Y
x = nx(); r = item('Deco_corkboard', x)
put(box('CorkFrame', (.62, .03, .46), (x, 0, 0), M['SignWoodD'], bevel=.01), r)
put(box('CorkFace', (.56, .02, .4), (x, -.01, 0), M['Cork']), r)
# ---- a postcard with a pin: the card is "Postcard" (the game tints it), the picture area is a coloured square
x = nx(); r = item('Deco_postcard', x)
put(box('CardBody', (.1, .004, .07), (x, 0, 0), M['Postcard']), r)
put(box('CardPicture', (.045, .002, .05), (x - .02, -.003, 0), M['CarryTint']), r)
for k in range(3): put(box('CardLine', (.035, .002, .003), (x + .025, -.003, .015 - k * .012), M['Strap']), r)
put(ico('CardPin', .006, (x, -.006, .028), M['Pin'], sub=1), r)

# ---- dried herbs: bundles of thyme, sage and lavender hung upside down from a cord
x = nx(); r = item('Deco_herbs', x)
put(tube('HerbCord', [(x - .45, 0, 0), (x - .2, 0, -.04), (x, 0, -.05), (x + .2, 0, -.04), (x + .45, 0, 0)], .005, M['Twine'] if 'Twine' in M else M['Cane'], seg=5), r)
for k, (xx, m) in enumerate([(-.3, 'Herb'), (-.1, 'Lavender'), (.1, 'HerbD'), (.3, 'Herb')]):
    zt = -.045 - abs(xx) * -.03
    put(tube('HerbTie', [(x + xx, 0, zt), (x + xx, 0, zt - .05)], .007, M['Cane'], seg=5), r)
    for j in range(7):
        a = j / 7 * 2 * math.pi
        put(cone('HerbSprig', .012, .003, .16, (x + xx + math.cos(a) * .015, math.sin(a) * .015, zt - .13), M[m], verts=5, rot=(math.sin(a) * .25, -math.cos(a) * .25, 0)), r)

# ---- a brass plaque for the door: "famous on the mountain"
x = nx(); r = item('Deco_plaque', x)
put(box('PlaqueBack', (.3, .02, .16), (x, 0, 0), M['SignWoodD'], bevel=.008), r)
put(box('PlaquePlate', (.25, .012, .11), (x, -.012, 0), M['Brass'], bevel=.004), r)
for k in range(3): put(box('PlaqueLine', (.18 - k * .04, .004, .008), (x, -.019, .025 - k * .025), M['SignWoodD']), r)
for s in (-1, 1): put(ico('PlaqueScrew', .006, (x + s * .11, -.02, 0), M['Iron'], sub=1), r)

# ---- something fished up from the pond now and then
x = nx(); r = item('Find_boot', x)
bt = blob('Boot', [{'co': (x, 0, .06), 'r': .05, 'size': (1, .8, 1.6)}, {'co': (x + .06, 0, .02), 'r': .045, 'size': (1.6, .8, .6)}], M['LeatherD'], res=.012, ratio=.5); put(bt, r)
put(torus('BootLace', .03, .004, (x, 0, .1), M['Twine'] if 'Twine' in M else M['Cane'], seg=10, ring=3), r)
x = nx(); r = item('Find_watch', x)
# Emil's pocket watch: a domed brass case with a milled edge, crown and bow, an enamel dial with hour marks, a seconds
# dial, blued hands under a glass crystal, and a few links of its chain. Built face-up, then stood on edge facing -Y.
WGOLD, WGOLDD, WDIAL, WHAND = mat2('WatchGold', 0xD9A441, .3, .85), mat2('WatchGoldDark', 0x9C7330, .4, .8), mat2('WatchEnamel', 0xF4EEDF, .35), mat2('WatchHand', 0x1E2A44, .3, .6)
WGLASS = mat('WatchGlass', 0xEAF4FF, .05)
_wb = WGLASS.node_tree.nodes.get('Principled BSDF')
if _wb: _wb.inputs['Alpha'].default_value = .18
for _attr, _val in (('blend_method', 'BLEND'), ('surface_render_method', 'BLENDED')):
    if hasattr(WGLASS, _attr):
        try: setattr(WGLASS, _attr, _val)
        except Exception: pass
wparts = [
    lathe('WatchCase', [(.0005, -.0085), (.012, -.0088), (.022, -.0078), (.028, -.006), (.0312, -.0032), (.0318, 0), (.0312, .0028), (.0296, .0046), (.0276, .0052)],
          [WGOLD], seg=40, at=(x, 0, 0), bottom=-.0085),
    lathe('WatchBackRing', [(.0172, -.0084), (.0182, -.0089), (.0192, -.0084)], [WGOLDD], seg=32, at=(x, 0, 0)),
    lathe('WatchDial', [(.0005, .0042), (.0272, .0042)], [WDIAL], seg=40, at=(x, 0, 0)),
    lathe('WatchSubDial', [(.0045, .00435), (.0058, .00435)], [WGOLDD], seg=20, at=(x, -.0115, 0)),
    lathe('WatchCrystal', [(.0274, .0048), (.022, .0068), (.012, .0079), (.0005, .0082)], [WGLASS], seg=32, at=(x, 0, 0)),
    tube('WatchStem', [(x, .0315, 0), (x, .036, 0)], .0026, WGOLD, seg=10),
    lathe('WatchCrown', [(.0005, 0), (.0042, 0), (.0046, .0015), (.0046, .0045), (.0042, .006), (.0005, .006)], [WGOLDD], seg=14, at=(x, 0, 0)),
    torus('WatchBow', .0085, .0013, (x, .0505, 0), WGOLD, rot=(0, math.pi / 2, 0), seg=16, ring=6),
    cone('WatchCap', .0016, .0016, .0012, (x, 0, .0052), WHAND, verts=10),
    box('WatchHourHand', (.0024, .011, .0006), (x - .0024, .0044, .0049), WHAND, rot=(0, 0, math.radians(-30))),
    box('WatchMinuteHand', (.0016, .019, .0006), (x + .0045, .0075, .0051), WHAND, rot=(0, 0, math.radians(-38))),
]
# the crown: the lathe is made around Z at the origin height; stand it on the stem, pointing +Y (12 o'clock)
wparts[6].data.transform(Matrix.Translation((x, .036, 0)) @ Matrix.Rotation(-math.pi / 2, 4, 'X') @ Matrix.Translation((-x, 0, 0)))
for k in range(12):   # hour marks: long at 12, 3, 6 and 9
    a = k / 12 * 2 * math.pi; big = k % 3 == 0; rr = .0225 if big else .0235
    wparts.append(box('WatchTick', (.0014 if big else .0009, .0048 if big else .0028, .0004), (x + math.sin(a) * rr, math.cos(a) * rr, .00445), WHAND, rot=(0, 0, -a)))
for k in range(5):    # a short run of chain from the bow
    wparts.append(torus('WatchChain', .0032, .0007, (x + .004 + k * .0052, .058 + (k % 2) * .001, -.001 * k), WGOLD, rot=(math.pi / 2 * (k % 2), 0, .3), seg=10, ring=4))
_R = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'X') @ Matrix.Translation((-x, 0, 0))
for o in wparts: o.matrix_world = _R @ o.matrix_world; put(o, r)
x = nx(); r = item('Find_bottle', x)
put(lathe('Bottle', [(.0005, 0), (.03, 0), (.032, .08), (.014, .11), (.012, .14), (.0005, .14)], [M['Pane']], seg=16, at=(x, 0, 0)), r)
put(box('BottleNote', (.03, .004, .05), (x, 0, .045), M['Paper'], rot=(0, .2, 0)), r)
put(cone('BottleCork', .011, .012, .02, (x, 0, .148), M['Cork'], verts=8), r)

# ================================================================ preview renders (for checking, not shipped)
# ---- seasoning by the pot: a stoneware salt crock with a wooden lid and a little spoon, and a tied bunch of dried herbs,
#      on a small cutting board. Origin at the middle of the board's underside.
x = nx(); r = item('Prop_seasoning', x)
ware, glaze, wood, woodd = mat2('CrockWare', 0xD8CBB4, .6), mat2('CrockGlaze', 0x557A8C, .35), mat2('BoardWood', 0xB9895A, .8), mat2('LidWood', 0x8A5A36, .75)
salt, twine = mat2('Salt', 0xF7F4EE, .9), mat2('HerbTwine', 0xC8B08A, .9)
herbs = [mat2('Thyme', 0x6E8B5B, .9), mat2('Sage', 0x8FA88A, .9), mat2('Rosemary', 0x4F6B3A, .9)]
put(box('SeasonBoard', (.3, .16, .02), (x, 0, .01), wood, bevel=.006), r)
# the crock: a squat lathe with a blue glaze band
cx = x - .055
put(lathe('SaltCrock', [(.0, .02), (.045, .02), (.052, .03), (.055, .07), (.05, .1), (.044, .11), (.04, .112)], [ware, glaze], mat_of=lambda k: 1 if k in (2, 3) else 0, at=(cx, 0, 0), seg=24), r)
put(lathe('SaltInside', [(.0, .095), (.038, .095)], [salt], at=(cx, 0, 0), seg=20), r)
put(lathe('CrockLid', [(.0, .124), (.046, .118), (.047, .112)], [woodd], at=(cx + .012, .01, .0), seg=20, bottom=.112), r)
put(tube('LidKnob', [(cx + .012, .01, .124), (cx + .012, .01, .136)], .008, woodd, seg=8), r)
put(tube('SaltSpoon', [(cx + .02, -.02, .1), (cx + .05, -.04, .16)], .004, woodd, seg=6), r)
put(ico('SpoonBowl', .012, (cx + .018, -.018, .098), woodd, sub=1, scale=(1, 1.3, .5)), r)
# the herbs: three short bundles of stems tied together, lying on the board
hx = x + .06
for k in range(9):
    a = (k - 4) * .06; c = herbs[k % 3]
    put(tube('HerbStem%d' % k, [(hx - .07, (k - 4) * .004, .03), (hx + .02, (k - 4) * .007, .03 + (k % 3) * .004), (hx + .08, (k - 4) * .012 + a * .2, .028 + (k % 2) * .006)], .005, c, seg=5), r)
    put(ico('HerbLeaf%d' % k, .013, (hx + .07, (k - 4) * .011, .035 + (k % 2) * .006), c, sub=1, scale=(1.4, .8, .6)), r)
put(lathe('HerbTie', [(.018, -.006), (.02, 0), (.018, .006)], [twine], at=(hx - .03, 0, .03), seg=12), r)

# ---- the two multi-night story guests' things, and what they leave behind. Each is built around its own origin, in
#      game axes through GA() (x right, y up, z toward the viewer).
def GA(x0):
    return lambda gx, gy, gz: (x0 + gx, -gz, gy)
def glass(name, hexcol, alpha):
    m = mat(name, hexcol, .05); b = m.node_tree.nodes.get('Principled BSDF')
    if b: b.inputs['Alpha'].default_value = alpha
    for attr, val in (('blend_method', 'BLEND'), ('surface_render_method', 'BLENDED')):
        if hasattr(m, attr):
            try: setattr(m, attr, val)
            except Exception: pass
    return m
LEATHER, LEATHERD, BRASS, PAPER2, TWINE, NAVY = mat('BagLeather', 0x7A4A2A, .7), mat('BagLeatherDark', 0x5A341C, .75), mat('BagBrass', 0xC9A04F, .3), mat('BrownPaper', 0xB08A5C, .9), mat('Twine2', 0xE2D2A8, .9), mat('PostNavy', 0x22355E, .6)

# Carry_mailbag: Dot's parcel-post bag. Origin = the top of the carrying strap (her fist); the bag hangs below it.
A = GA(40.0); mb2 = item('Carry_mailbag', 40.0)
BW2, BH2, BD2, BY = .42, .3, .15, -.42
put(box('MailbagBody', (BW2, BD2, BH2), A(0, BY, 0), LEATHER, bevel=.025), mb2)
put(box('MailbagGusset', (BW2 - .06, BD2 + .012, .04), A(0, BY - BH2 / 2 + .03, 0), LEATHERD, bevel=.01), mb2)
put(box('MailbagFlap', (BW2 + .012, .02, BH2 * .62), A(0, BY + BH2 * .19, BD2 / 2 + .01), LEATHERD, rot=(math.radians(-4), 0, 0), bevel=.012), mb2)
for sx in (-1, 1):   # two buckled straps down the flap
    put(box('MailbagStrap', (.035, .008, BH2 * .55), A(sx * .1, BY + BH2 * .05, BD2 / 2 + .022), LEATHER), mb2)
    put(box('MailbagBuckle', (.05, .01, .04), A(sx * .1, BY - BH2 * .12, BD2 / 2 + .026), BRASS, bevel=.004), mb2)
put(cone('MailbagHorn', .035, .035, .008, A(0, BY + BH2 * .25, BD2 / 2 + .025), BRASS, verts=16, rot=(math.pi / 2, 0, 0)), mb2)   # the post horn badge
put(torus('MailbagHornRing', .022, .004, A(0, BY + BH2 * .25, BD2 / 2 + .031), NAVY, rot=(math.pi / 2, 0, 0), seg=16, ring=4), mb2)
for k, (ex, ez, tilt) in enumerate(((-.12, -.02, 8), (-.03, .01, -5), (.09, -.01, 12))):   # envelopes poking out of the top
    put(box('MailbagLetter', (.13, .006, .09), A(ex, BY + BH2 / 2 + .02, ez - .03), mat('Envelope2', 0xF1E8D8, .85), rot=(0, math.radians(tilt), 0)), mb2)
for sx in (-1, 1):   # the strap: up from both ends of the bag to the hand
    put(tube('MailbagSling', [A(sx * (BW2 / 2 - .02), BY + BH2 / 2 - .02, 0), A(sx * .12, -.12, 0), A(sx * .02, 0, 0)], .012, LEATHERD, seg=6), mb2)

# Carry_canvas: Inge's canvas, wrapped in cloth and tied with twine, with the folded legs of her easel strapped to it.
# Origin = the rope handle on top. The board faces +z.
A = GA(41.5); cvs = item('Carry_canvas', 41.5)
CW, CH, CT, CY = .52, .4, .04, -.26
put(box('CanvasWrap', (CW, CT, CH), A(0, CY, 0), mat('CanvasCloth', 0xD9CBB0, .95), bevel=.012), cvs)
for (w, h, dx, dy) in ((CW + .01, .012, 0, CH * .22), (CW + .01, .012, 0, -CH * .22), (.012, CH + .01, -CW * .2, 0)):
    put(box('CanvasTwine', (w, CT + .01, h), A(dx, CY + dy, 0), TWINE), cvs)
put(blob('CanvasDaub', [{'co': A(.14, CY - .1, CT / 2 + .004), 'r': .03, 'size': (1.2, .3, .8)}, {'co': A(.18, CY - .13, CT / 2 + .004), 'r': .02, 'size': (1, .3, 1)}], mat('PaintDaubRed', 0xB9483B, .5), res=.006, ratio=.5), cvs)   # paint that got through the cloth
put(blob('CanvasDaub2', [{'co': A(-.15, CY + .12, CT / 2 + .004), 'r': .022, 'size': (1.3, .3, .7)}], mat('PaintDaubBlue', 0x3F6E9C, .5), res=.006, ratio=.5), cvs)
for sx in (-.06, .0, .06):   # the easel's three legs, folded and strapped behind
    put(box('EaselLeg', (.03, .025, .74), A(sx, CY - .04, -CT / 2 - .03), mat('EaselWood', 0xA0703F, .75), bevel=.006), cvs)
put(box('EaselStrap', (.2, .06, .03), A(0, CY + .1, -CT / 2 - .03), LEATHERD), cvs)
put(tube('CanvasHandle', [A(-.08, CY + CH / 2, 0), A(-.05, -.02, 0), A(0, 0, 0), A(.05, -.02, 0), A(.08, CY + CH / 2, 0)], .008, TWINE, seg=6), cvs)

# Prop_parcel: the parcel Ada sent, brown paper and string, a label and a red wax seal. Origin at its bottom centre.
A = GA(43.0); pc = item('Prop_parcel', 43.0)
PW, PH, PD = .3, .13, .22
put(box('ParcelBox', (PW, PD, PH), A(0, PH / 2, 0), PAPER2, bevel=.008), pc)
put(box('ParcelString', (PW + .006, .01, PH + .006), A(0, PH / 2, 0), TWINE), pc)
put(box('ParcelString', (.01, PD + .006, PH + .006), A(0, PH / 2, 0), TWINE), pc)
put(box('ParcelLabel', (.11, .07, .004), A(-.075, PH + .002, .05), mat('ParcelLabel', 0xF4E8D4, .85), rot=(0, 0, math.radians(6))), pc)
put(cone('ParcelSeal', .02, .018, .008, A(0, PH + .006, 0), mat('WaxSeal', 0x9C2B2B, .4), verts=10), pc)
put(torus('ParcelBow', .025, .006, A(.012, PH + .012, -.01), TWINE, rot=(0, 0, .4), seg=12, ring=4), pc)

# Keep_globe: Ada's snow globe for the mantel: a turned wooden base, a little cabin, two pines and snow inside the glass
A = GA(44.5); gl = item('Keep_globe', 44.5)
put(cone('GlobeBase', .05, .042, .035, A(0, .0175, 0), mat('GlobeBase', 0x6A4128, .6), verts=16), gl)
put(cone('GlobeRim', .043, .043, .008, A(0, .039, 0), BRASS, verts=16), gl)
put(ico('GlobeSnowFloor', .036, A(0, .045, 0), mat('GlobeSnow', 0xF4F7FA, .8), scale=(1, 1, .25), sub=2), gl)
put(box('GlobeCabin', (.026, .02, .018), A(-.004, .057, 0), mat('GlobeCabin', 0x7A4A2A, .7)), gl)
put(cone('GlobeRoof', .022, 0, .014, A(-.004, .073, 0), mat('GlobeRoof', 0xEEF2F8, .8), verts=4, rot=(0, 0, math.pi / 4)), gl)
put(box('GlobeWindow', (.006, .002, .006), A(-.004, .058, .011), mat('GlobeWindow', 0xFFC864, .3)), gl)
for (tx, tz, s) in ((.02, -.008, 1), (-.025, .012, .8)):
    put(cone('GlobePine', .009 * s, 0, .03 * s, A(tx, .06 + .015 * s, tz), mat('GlobePine', 0x2F5A3C, .8), verts=6), gl)
gg = put(ico('GlobeGlass', .045, A(0, .078, 0), glass('GlobeGlass', 0xDDEFFF, .22), sub=3), gl); select_only(gg); bpy.ops.object.shade_smooth()

# Prop_painting: Inge's painting of the cabin, in a carved frame on a cord from a nail. The canvas is "PaintingCanvas"
# (the game paints its picture); it faces +z. Origin at the nail.
A = GA(46.0); pt = item('Prop_painting', 46.0)
FW, FH, FY = .74, .54, -.36
FRAME = mat('PaintingFrame', 0x8A5A36, .55)
for (w, h, dx, dy) in ((FW, .06, 0, FH / 2 - .03), (FW, .06, 0, -FH / 2 + .03), (.06, FH, FW / 2 - .03, 0), (.06, FH, -FW / 2 + .03, 0)):
    put(box('PaintingFrameBar', (w, .045, h), A(dx, FY + dy, 0), FRAME, bevel=.01), pt)
put(box('PaintingFrameLip', (FW - .1, .012, FH - .1), A(0, FY, -.012), mat('PaintingFrameDark', 0x5A3720, .7)), pt)
bpy.ops.mesh.primitive_plane_add(size=1, location=A(0, FY, .006), rotation=(math.pi / 2, 0, 0)); cnv = bpy.context.active_object
cnv.scale = (FW - .12, FH - .12, 1); finish(cnv, 'PaintingCanvas', mat('PaintingCanvas', 0xF2EAD8, .9)); put(cnv, pt)
put(tube('PaintingCord', [A(-FW / 2 + .12, FY + FH / 2 - .02, -.02), A(0, -.01, -.02), A(FW / 2 - .12, FY + FH / 2 - .02, -.02)], .003, TWINE, seg=4), pt)
put(cone('PaintingNail', .008, .008, .03, A(0, 0, -.01), BRASS, verts=6, rot=(math.pi / 2, 0, 0)), pt)
put(box('PaintingPlaque', (.12, .01, .03), A(0, FY - FH / 2 + .03, .026), BRASS, bevel=.003), pt)

# Keep_bird: a carved wooden robin on a turned stand, faceted from the knife, its breast painted. It faces +x (game);
# origin at the bottom of the stand. Built in game axes through GA().
A = GA(47.5); kb = item('Keep_bird', 47.5)
BIRCH, BIRCHD, ROBIN, WALNUT = mat2('CarvedBirch', 0xC9A06A, .7), mat2('CarvedBirchDark', 0x8A6238, .8), mat2('RobinPaint', 0xC8582E, .6), mat2('StandWalnut', 0x5A3A22, .55)
put(lathe('BirdStand', [(.0005, 0), (.036, 0), (.038, .004), (.036, .009), (.03, .011), (.0005, .011)], [WALNUT], seg=20, at=A(0, 0, 0)), kb)
for sz in (-1, 1):   # two wire legs
    put(tube('BirdLeg', [A(.004, .011, sz * .008), A(.006, .03, sz * .009), A(.002, .04, sz * .008)], .0017, mat2('BirdLegIron', 0x2B2826, .5, .5), seg=5), kb)
# the body, lofted tail to chest with only eight sides so the knife facets show
secs = [(-.05, .055, .004, .003), (-.034, .051, .011, .012), (-.016, .05, .019, .021), (.002, .052, .022, .025), (.018, .057, .02, .023), (.03, .065, .015, .017), (.036, .07, .009, .01)]
put(loft_x('BirdBody', [(47.5 + gx, 0, gy, hz, hy) for (gx, gy, hz, hy) in secs], 8, [BIRCH], smooth=False), kb)
put(ico('BirdBreast', .02, A(.02, .05, 0), ROBIN, scale=(.8, 1.0, 1.18), sub=1), kb)
put(ico('BirdHead', .0175, A(.036, .078, 0), BIRCH, scale=(1.1, .92, .95), sub=1), kb)
put(cone('BirdBeak', .0048, 0, .016, A(.058, .077, 0), BIRCHD, verts=6, rot=(0, math.pi / 2, 0)), kb)
for sz in (-1, 1):
    put(ico('BirdEye', .0028, A(.045, .082, sz * .0135), mat2('BirdEyeBead', 0x14100E, .2), sub=1), kb)
    # a wing: a flat carved leaf pressed to each side, with three feather cuts across its tip
    wing = plate('BirdWing', [(.022, .002), (.006, .012), (-.022, .01), (-.048, .0), (-.026, -.008), (.004, -.009)], .004, BIRCHD, at=(47.5, -sz * .0215, .06), bevel=.0012)
    put(wing, kb)
    for k in range(3):
        put(box('BirdFeatherCut', (.0012, .0008, .011), A(-.026 - k * .007, .058 + k * .0012, sz * (.0235 + k * .0004)), BIRCH, rot=(0, .5, 0)), kb)
put(plate('BirdTail', [(-.044, .002), (-.082, .022), (-.088, .012), (-.086, .001), (-.08, -.006), (-.044, -.004)], .006, BIRCHD, at=(47.5, 0, .052), bevel=.0012), kb)
for k in (-1, 0, 1):   # notches across the tail fan
    put(box('BirdTailCut', (.012, .0072, .0009), A(-.074, .062 + k * .006, 0), BIRCH, rot=(0, -.45, 0)), kb)

# Keep_mouse: a knitted cat toy: a plump striped body with rows of stitches, felt ears, bead eyes, a stitched pink
# nose, thread whiskers and a curled yarn tail. It faces +x (game); origin on the mantel under its belly.
A = GA(49.0); km = item('Keep_mouse', 49.0)
YG, YC, YP, FELT = mat2('YarnGrey', 0x8E9AA6, 1.0), mat2('YarnCream', 0xEDE3D0, 1.0), mat2('YarnPink', 0xE8A0A0, 1.0), mat2('FeltPink', 0xF2B8B8, .95)
ROWS, COLS, L0, L1 = 26, 20, -.046, .044
vs, fs, fm = [], [], []
for i in range(ROWS + 1):
    t = i / ROWS; gx = L0 + (L1 - L0) * t
    base = .03 * (math.sin(math.pi * min(1, t * 1.08)) ** .62) * (1 - .38 * t ** 1.6) + .0008
    rib = 1 + .07 * abs(math.sin(i * math.pi / 2))               # a ridge for every row of stitches
    for k in range(COLS):
        a = k / COLS * 2 * math.pi; vee = 1 + .035 * abs(math.sin(k * math.pi / 2 + i * .5))   # the little V of each knit stitch
        rr = base * rib * vee
        vs.append(A(gx, .026 + math.sin(a) * rr * .86, math.cos(a) * rr))
for i in range(ROWS):
    for k in range(COLS):
        fs.append((i * COLS + k, i * COLS + (k + 1) % COLS, (i + 1) * COLS + (k + 1) % COLS, (i + 1) * COLS + k)); fm.append(1 if 8 <= i <= 10 or 15 <= i <= 17 else 0)
vs.append(A(L0, .026, 0)); c0 = len(vs) - 1; fs += [(c0, (k + 1) % COLS, k) for k in range(COLS)]; fm += [0] * COLS
vs.append(A(L1, .026, 0)); c1 = len(vs) - 1; b0 = ROWS * COLS; fs += [(c1, b0 + k, b0 + (k + 1) % COLS) for k in range(COLS)]; fm += [0] * COLS
mb = obj_from('MouseBody', vs, fs, [YG, YC], face_mat=lambda f: fm[f], smooth=True)
import bmesh
_bm = bmesh.new(); _bm.from_mesh(mb.data); bmesh.ops.recalc_face_normals(_bm, faces=_bm.faces); _bm.to_mesh(mb.data); _bm.free(); mb.data.update(); put(mb, km)
for sz in (-1, 1):
    ear = cone('MouseEar', .0125, .0125, .003, A(.017, .05, sz * .0135), YG, verts=14); ear.rotation_euler = (math.pi / 2 + sz * .35, 0, -.25); put(ear, km)
    inner = cone('MouseEarIn', .0085, .0085, .0012, A(.0185, .0505, sz * .0125), FELT, verts=12); inner.rotation_euler = (math.pi / 2 + sz * .35, 0, -.25); put(inner, km)
    put(ico('MouseEye', .0026, A(.031, .036, sz * .0095), mat2('MouseBead', 0x14100E, .2), sub=1), km)
    for k in (-1, 0, 1):
        put(tube('MouseWhisker', [A(.04, .029, sz * .004), A(.05, .03 + k * .004, sz * .016), A(.056, .029 + k * .007, sz * .022)], .0006, mat2('WhiskerThread', 0x3A2E2A, .6), seg=3, caps=False), km)
put(ico('MouseNose', .0042, A(.0445, .0275, 0), YP, sub=1), km)
tail = [A(L0 + .002, .02, 0)] + [A(L0 - .012 - .02 * math.sin(a), .004 + .004 * math.sin(a * .5), .022 * (1 - math.cos(a))) for a in [k / 10 * math.pi * 1.2 for k in range(1, 11)]]
put(tube('MouseTail', tail, .0028, YP, seg=6, r_of=lambda t: .0028 * (1 - .45 * t)), km)

# Deco_sword: Sir Rowan's longsword, hung sideways over the fireplace on a walnut board with two iron hooks. It lies
# along game x (hilt on the left), faces the room (+z); origin at the middle of the board's back, flush on the stone.
A = GA(51.0); sw = item('Deco_sword', 51.0)
BLADE, BLADED, SGOLD, GRIPL, BOARD, HOOK = (mat2('SwordSteel', 0xDDE2E8, .28, .35), mat2('SwordFuller', 0x9AA2AA, .35, .3), mat2('SwordGold', 0xE2B04E, .35, .4),
                                           mat2('SwordGrip', 0x4A2E1C, .65), mat2('SwordBoard', 0x4A2E1C, .55), mat2('SwordHook', 0x2B2826, .5, .5))
SZ = .075   # how far the sword stands off the stone
put(box('SwordBoardPlank', (1.12, .028, .2), A(0, 0, .014), BOARD, bevel=.012), sw)
put(box('SwordBoardInlay', (1.04, .006, .15), A(0, 0, .03), mat2('SwordBoardLight', 0x6A4128, .6), bevel=.004), sw)
for bx in (-.5, .5): put(ico('SwordBoardPeg', .009, A(bx, 0, .032), SGOLD, sub=1), sw)
for hx in (-.3, .26):   # iron hooks: an arm out from the board and a lip turned up in front of the sword
    put(box('SwordHookArm', (.03, SZ + .02, .018), A(hx, -.035, (SZ + .02) / 2 + .02), HOOK, bevel=.004), sw)
    put(box('SwordHookLip', (.03, .014, .045), A(hx, -.018, SZ + .028), HOOK, bevel=.004), sw)
# the blade: a flattened diamond, tapering to a point, with a darker fuller down the middle of each face
X0, X1 = -.23, .52
secs = [(X0, .026), (X0 + .2, .024), (X0 + .5, .019), (X1 - .06, .012), (X1, .0008)]
put(loft_x('SwordBlade', [(51.0 + x, -SZ, 0, .0055, w) for (x, w) in secs], 4, [BLADE], smooth=False), sw)
for fz in (-1, 1):
    put(box('SwordFullerStrip', (.5, .0012, .007), A(X0 + .27, 0, SZ + fz * .0054), BLADED), sw)
# the hilt: a gold cross-guard with curled ends, a leather grip wound with wire, a wheel pommel
put(box('SwordGuard', (.028, .024, .2), A(X0 - .012, 0, SZ), SGOLD, bevel=.006), sw)
for gy in (-1, 1):
    put(ico('SwordGuardEnd', .017, A(X0 - .02, gy * .102, SZ), SGOLD, sub=1, scale=(1.3, .9, .9)), sw)
put(cone('SwordRicasso', .02, .02, .02, A(X0 + .006, 0, SZ), SGOLD, verts=6, rot=(0, math.pi / 2, 0)), sw)
put(tube('SwordGripBody', [A(X0 - .026, 0, SZ), A(X0 - .2, 0, SZ)], .016, GRIPL, seg=10, r_of=lambda t: .016 + .003 * math.sin(t * math.pi)), sw)
for k in range(9):
    put(torus('SwordGripWire', .018 + .002 * math.sin((k + .5) / 9 * math.pi), .0018, A(X0 - .04 - k * .018, 0, SZ), SGOLD, rot=(0, math.pi / 2, 0), seg=12, ring=4), sw)
put(cone('SwordPommel', .03, .03, .022, A(X0 - .222, 0, SZ), SGOLD, verts=16, rot=(math.pi / 2, 0, 0)), sw)
put(cone('SwordPommelBoss', .014, .01, .008, A(X0 - .222, 0, SZ + .014), mat2('SwordGarnet', 0x9C2B2B, .25), verts=8, rot=(math.pi / 2, 0, 0)), sw)
# a red tassel hanging from the pommel, a knight's touch
put(tube('SwordTasselCord', [A(X0 - .238, -.01, SZ), A(X0 - .25, -.06, SZ + .006), A(X0 - .248, -.1, SZ + .01)], .0028, mat2('TasselRed', 0xB8322A, .8), seg=5), sw)
put(cone('SwordTassel', .018, .006, .05, A(X0 - .248, -.125, SZ + .01), mat2('TasselRed', 0xB8322A, .8), verts=8), sw)

# The window cloth: a cream wool rag with red stripes and a fringed end. Deco_clothFolded lies folded on the front window's
# sill (origin at its bottom middle, the fringe toward +x). Item_clothBunch is the same cloth bunched in a fist to wipe
# the glass: its flat face (the one on the glass) is at z = 0 and it bulges toward +z, the viewer.
WOOL, STRIPE, FRINGE = mat2('ClothWool', 0xE8DCC7, .95), mat2('ClothStripe', 0xB8322A, .95), mat2('ClothFringe', 0xD9CBB0, .95)
A = GA(52.5); cf = item('Deco_clothFolded', 52.5)
# soft folded layers: rounded wool slabs, the top one lying a little askew, a rolled edge where the cloth folds over
for k, (ty, dx, w, rz) in enumerate(((.006, 0, .2, 0), (.018, .004, .196, 1.6), (.03, -.003, .192, -1.2))):
    lay = smoothed(box('ClothLayer', (w, .132, .011), A(dx, ty, 0), WOOL, rot=(0, 0, math.radians(rz)), bevel=.004), 2)
    paint(lay, [(STRIPE, lambda c, n: abs(abs(c.x - 52.5) - .05) < .007)])   # two red bands across each layer
    put(lay, cf)
put(tube('ClothFoldEdge', [A(-.1, .006, z) for z in (-.064, -.03, 0, .03, .064)], .0075, WOOL, seg=8), cf)
put(tube('ClothFoldEdge2', [A(-.098, .03, z) for z in (-.062, -.03, 0, .03, .062)], .0072, WOOL, seg=8), cf)
for k in range(9):   # the fringe, flopping off the top layer's end and down over the folds below
    fz = -.052 + k * .013
    put(tube('ClothFringe', [A(.098, .04, fz), A(.11, .036, fz + .002), A(.114, .02, fz - .001), A(.112, .006, fz)], .0019, FRINGE, seg=4), cf)

A = GA(53.2); cb = item('Item_clothBunch', 53.2)
# a wad of wool in a fist: soft lumps and creases on the outside, flattened where it's pressed to the glass (z = 0)
bunch = blob('ClothBunch', [{'co': A(0, 0, .02), 'r': .052, 'size': (1.3, 1.05, .45)},
                            {'co': A(.03, .022, .03), 'r': .026, 'size': (1.4, .8, 1)}, {'co': A(-.032, .02, .028), 'r': .024, 'size': (1, 1.3, 1)},
                            {'co': A(.008, -.024, .03), 'r': .026, 'size': (1.6, .7, 1)}, {'co': A(-.04, -.018, .024), 'r': .02},
                            {'co': A(.052, -.045, .014), 'r': .018, 'size': (.8, 1.8, .5)}, {'co': A(.06, -.07, .01), 'r': .014, 'size': (.9, 1.5, .5)}], WOOL, res=.0045, ratio=.6)
paint(bunch, [(STRIPE, lambda c, n: abs(((c.x - 53.2) + (c.z) * .6) % .06 - .03) < .006)])   # stripes wandering round the folds
put(bunch, cb)
for k in range(5):   # fringe on the corner that hangs out of the fist
    put(tube('ClothBunchFringe', [A(.054 + k * .005, -.08 - k * .002, .012), A(.056 + k * .005, -.096 - k * .002, .014)], .0016, FRINGE, seg=4), cb)

# ================================================================ the special visitors' gifts, their shelf, the mail sled
# Visit_<key>: what each of the nine special visitors leaves on their first visit. Every one stands on its own base
# with its origin at the middle of its bottom and its front toward game +z, sized to sit in one cubby of
# Deco_visitorShelf (about .26 wide, .24 tall, .17 deep).
# Deco_visitorShelf: a wall shelf of nine cubbies in three rows, origin at the middle of its back, bottom edge; it faces
# game +z. Cubby floors are at game y .03, .33, .63 and centres at x -.31, 0, .31, z .1 (CUBBY in the game).
# Prop_mailSled: the mail carrier's little sled: origin at the middle between the runners on the ground, the tow rope
# along game -z. A supply crate rides on it (the game sets an Item_shipcrate on top, at game y .17).
SHELFW, SHELFD = mat2('ShelfWood', 0x8E5E36, .8), mat2('ShelfWoodD', 0x5E3C22, .8)
x0 = 60.0; A = GA(x0); sh = item('Deco_visitorShelf', x0)
put(box('ShelfBack', (.96, .02, .92), A(0, .46, .01), SHELFD, bevel=.004), sh)
for y in (0, .3, .6, .9):
    put(box('ShelfBoard', (.98, .19, .03), A(0, y + .015, .1), SHELFW, bevel=.006), sh)
for gx in (-.475, -.155, .155, .475):
    put(box('ShelfSide', (.03, .19, .9), A(gx, .45, .1), SHELFW, bevel=.006), sh)
put(box('ShelfCrown', (1.04, .21, .05), A(0, .955, .1), SHELFD, bevel=.012), sh)
for gx in (-.4, -.2, 0, .2, .4):   # a carved scalloped apron under the bottom board
    put(cone('ShelfScallop', .05, .05, .02, A(gx, -.005, .185), SHELFD, verts=12, rot=(math.pi / 2, 0, 0)), sh)
put(box('ShelfPlaque', (.24, .012, .05), A(0, .955, .21), mat2('PlaqueBrass', 0xC9A04A, .3, .7), bevel=.006), sh)
for gx in (-.1, .1): put(ico('ShelfPlaqueNail', .006, A(gx, .955, .218), M['Iron'], sub=1), sh)

def gbox(name, size, loc, m, rot=(0, 0, 0), bevel=0.0):   # a box sized in game axes: (width x, height y, depth z)
    return box(name, (size[0], size[2], size[1]), loc, m, rot=rot, bevel=bevel)
# the Snowman's spare top hat: battered black felt, a red band, a sprig of holly with three berries
x0 = 61.0; A = GA(x0); v = item('Visit_snowman', x0)
FELT, BAND, HOL, BER = mat2('VFelt', 0x1C1A1E, .65), mat2('VBand', 0xA8282A, .7), mat2('VHolly', 0x2E6B3A, .6), mat2('VBerry', 0xC0282A, .35)
put(lathe('VHatCrown', [(.058, .16), (.062, .155), (.064, .1), (.066, .03), (.07, .018)], [FELT], seg=24, at=A(0, 0, 0), top=.16), v)
put(lathe('VHatBrim', [(.065, .022), (.1, .02), (.112, .028), (.112, .016), (.065, .006)], [FELT], seg=24, at=A(0, 0, 0)), v)
put(lathe('VHatBand', [(.0665, .024), (.0685, .03), (.0675, .05)], [BAND], seg=24, at=A(0, 0, 0)), v)
for k, a in enumerate((.6, -.3, 1.4)):
    put(ico('VHollyLeaf', .02, A(.045 + k * .008, .045, .045 - k * .01), HOL, sub=1, scale=(1.8, .35, .8), rot=(0, a, .3)), v)
for k in range(3): put(ico('VHollyBerry', .007, A(.055 + (k - 1) * .009, .05 + (k % 2) * .007, .058), BER, sub=1), v)

# the Nutcracker's toy drum: red rims laced with gold cord, a brass shell, two drumsticks across the top
x0 = 62.0; A = GA(x0); v = item('Visit_nutcracker', x0)
DSHELL, DRIM, DHEAD, DCORD, STK = mat2('VDrumShell', 0xC9A04A, .3, .6), mat2('VDrumRim', 0xB8282A, .5), mat2('VDrumHead', 0xF2E8D2, .7), mat2('VDrumCord', 0xF2DFA0, .6), mat2('VStick', 0xC08A55, .6)
put(lathe('VDrumBody', [(.07, .012), (.072, .02), (.072, .1), (.07, .108)], [DSHELL], seg=24, at=A(0, 0, 0)), v)
for y in (.012, .108): put(torus('VDrumHoop', .074, .009, A(0, y, 0), DRIM, seg=24, ring=6), v)
put(cone('VDrumSkin', .07, .07, .004, A(0, .114, 0), DHEAD, verts=24), v)
for k in range(8):   # the zigzag lacing
    a0, a1, a2 = k / 8 * 2 * math.pi, (k + .5) / 8 * 2 * math.pi, (k + 1) / 8 * 2 * math.pi
    p0, p1, p2 = A(math.cos(a0) * .075, .02, math.sin(a0) * .075), A(math.cos(a1) * .075, .1, math.sin(a1) * .075), A(math.cos(a2) * .075, .02, math.sin(a2) * .075)
    put(tube('VDrumLace', [p0, p1], .0018, DCORD, seg=4), v); put(tube('VDrumLace', [p1, p2], .0018, DCORD, seg=4), v)
for s in (1, -1):
    put(tube('VDrumStick', [A(-.06, .12, s * .025), A(.07, .125, s * .045 - .02)], .0045, STK, seg=6), v)
    put(ico('VDrumStickTip', .009, A(-.064, .12, s * .025), STK, sub=1), v)

# the Elf's jar of peppermints: a glass jar, a red cloth tied over the lid with twine, striped mints inside
x0 = 63.0; A = GA(x0); v = item('Visit_elf', x0)
JAR = glass('VJarGlass', 0xDCEFF5, .28); MINTW, MINTR = mat2('VMintW', 0xF8F4EE, .35), mat2('VMintR', 0xD02A2A, .35)
put(lathe('VJar', [(.052, .0), (.058, .01), (.06, .1), (.05, .12), (.045, .13), (.046, .145)], [JAR], seg=24, at=A(0, 0, 0), bottom=0), v)
put(lathe('VJarCloth', [(.052, .156), (.058, .145), (.064, .12)], [mat2('VGinghamR', 0xC0392B, .9)], seg=16, at=A(0, 0, 0), top=.16), v)
put(torus('VJarTwine', .049, .003, A(0, .143, 0), mat2('VTwine', 0xE2D2A8, .9), seg=20, ring=3), v)
import random as _vr
rnd2 = _vr.Random(8)
for k in range(16):
    a = rnd2.uniform(0, 2 * math.pi); r = rnd2.uniform(0, .038); y = .014 + (k // 5) * .022 + rnd2.random() * .008
    rot = (rnd2.uniform(0, 1.5), rnd2.uniform(0, 1.5), 0)
    put(cone('VMint', .014, .014, .008, A(math.cos(a) * r, y, math.sin(a) * r), MINTW, verts=12, rot=rot), v)
    put(gbox('VMintStripe', (.029, .009, .004), A(math.cos(a) * r, y, math.sin(a) * r), MINTR, rot=rot), v)

# Jack Frost's snowflake: a six-armed crystal of ice that never melts, on a little silver stand
x0 = 64.0; A = GA(x0); v = item('Visit_jackfrost', x0)
ICEV, SILV = glass('VIce', 0xBFE6FA, .7), mat2('VSilver', 0xC9CDD2, .25, .8)
put(lathe('VFlakeStand', [(.045, 0), (.045, .008), (.02, .014), (.008, .04), (.012, .05)], [SILV], seg=20, at=A(0, 0, 0), bottom=0), v)
C0 = Vector(A(0, .14, 0))
for k in range(6):
    a = k / 6 * 2 * math.pi; d = Vector((math.cos(a), 0, math.sin(a)))   # in the flake's plane, facing the room
    put(tube('VFlakeArm', [tuple(C0), tuple(C0 + d * .085)], .006, ICEV, seg=6), v)
    for t, L in ((.45, .035), (.7, .025)):
        p = C0 + d * .085 * t
        for s in (1, -1):
            d2 = Vector((math.cos(a + s * .8), 0, math.sin(a + s * .8)))
            put(tube('VFlakeBranch', [tuple(p), tuple(p + d2 * L)], .004, ICEV, seg=5), v)
put(ico('VFlakeHeart', .02, tuple(C0), ICEV, sub=1, scale=(1, .5, 1)), v)
put(tube('VFlakePin', [A(0, .05, 0), A(0, .056 + .0, 0), tuple(C0 + Vector((0, 0, -.085)))], .003, SILV, seg=6), v)

# the Toy Maker's wind-up train engine: a red boiler with gold bands, a black cab, a tall funnel, spoked wheels, a cow
# catcher, and a brass winding key in its side
x0 = 65.0; A = GA(x0); v = item('Visit_toymaker', x0)
TRED, TBLK, TGOLD = mat2('VTrainRed', 0xB8282A, .45, .2), mat2('VTrainBlack', 0x1C1A1E, .45, .2), mat2('VTrainGold', 0xD9A441, .3, .7)
put(gbox('VTrainBed', (.2, .012, .07), A(0, .035, 0), TBLK, bevel=.003), v)
put(cone('VTrainBoiler', .03, .03, .11, A(-.035, .07, 0), TRED, verts=18, rot=(0, math.pi / 2, 0)), v)
for gx in (-.07, -.035, 0): put(torus('VTrainBand', .031, .003, A(gx, .07, 0), TGOLD, rot=(0, math.pi / 2, 0), seg=18, ring=3), v)
put(cone('VTrainNose', .031, .031, .006, A(-.093, .07, 0), TGOLD, verts=18, rot=(0, math.pi / 2, 0)), v)
put(lathe('VTrainFunnel', [(.009, .1), (.011, .13), (.018, .15), (.016, .155)], [TBLK], seg=14, at=A(-.07, 0, 0)), v)
put(ico('VTrainDome', .013, A(-.025, .1, 0), TGOLD, sub=2), v)
put(gbox('VTrainCab', (.07, .08, .07), A(.06, .08, 0), TBLK, bevel=.004), v)
put(gbox('VTrainRoof', (.085, .01, .085), A(.06, .125, 0), TRED, bevel=.004), v)
for s in (1, -1): put(gbox('VTrainWindow', (.03, .025, .002), A(.06, .095, s * .036), TGOLD), v)
for gx in (-.07, -.02, .045, .075):
    for s in (1, -1):
        r = .022 if gx > 0 else .018
        put(cone('VTrainWheel', r, r, .008, A(gx, r, s * .04), TRED, verts=16, rot=(math.pi / 2, 0, 0)), v)
        put(torus('VTrainTyre', r, .003, A(gx, r, s * .044), TBLK, rot=(math.pi / 2, 0, 0), seg=16, ring=3), v)
for s in (1, -1): put(gbox('VTrainRod', (.12, .004, .004), A(.0, .022, s * .047), TGOLD), v)
put(cone('VTrainCatcher', .035, .002, .03, A(-.11, .022, 0), TBLK, verts=4, rot=(0, -math.pi / 2, math.pi / 4)), v)
put(tube('VTrainKeyStem', [A(.06, .08, .036), A(.06, .08, .055)], .003, TGOLD, seg=6), v)
put(torus('VTrainKeyBow', .01, .003, A(.06, .08, .062), TGOLD, seg=10, ring=3), v)
put(torus('VTrainKeyBow2', .01, .003, A(.06, .08, .062), TGOLD, rot=(0, math.pi / 2, 0), seg=10, ring=3), v)

# the Hiker's compass: an open brass case, a sighting lid with a mirror, a white dial with a red and silver needle, a
# lanyard ring, lying on a folded square of map
x0 = 66.0; A = GA(x0); v = item('Visit_hiker', x0)
CBR, DIAL, NEEDR, MIRR, MAPM = mat2('VCompassBrass', 0xC9A04A, .3, .75), mat2('VDial', 0xF4EEE2, .5), mat2('VNeedleR', 0xC0392B, .4), mat2('VMirror', 0xC8D8E0, .1, .9), mat2('VMap', 0xD9C9A0, .9)
put(gbox('VMapSheet', (.17, .006, .14), A(0, .003, 0), MAPM, rot=(0, 0, .15)), v)
for k in range(4): put(gbox('VMapLine', (.15 - k * .03, .003, .002), A(-.01, .007, -.05 + k * .03), mat2('VMapInk', 0x6E8B5B, .9), rot=(0, 0, .15 + k * .2)), v)
put(lathe('VCompassCase', [(.045, .006), (.05, .012), (.05, .024), (.046, .026)], [CBR], seg=28, at=A(0, 0, 0), bottom=.006), v)
put(cone('VCompassDial', .043, .043, .003, A(0, .022, 0), DIAL, verts=28), v)
for k in range(12):
    a = k / 12 * 2 * math.pi
    put(gbox('VCompassTick', (.002, .003 if k % 3 else .006, .002), A(math.cos(a) * .036, .025, math.sin(a) * .036), M['Iron'], rot=(0, 0, -a)), v)
put(cone('VNeedleN', .007, .001, .032, A(0, .027, -.016), NEEDR, verts=4, rot=(math.pi / 2, 0, 0)), v)
put(cone('VNeedleS', .007, .001, .032, A(0, .027, .016), mat2('VNeedleS', 0xC9CDD2, .3, .8), verts=4, rot=(-math.pi / 2, 0, 0)), v)
put(ico('VNeedlePin', .004, A(0, .03, 0), CBR, sub=1), v)
lid = lathe('VCompassLid', [(.048, 0), (.05, .006)], [CBR], seg=28, at=(0, 0, 0), bottom=0)
lid.location = A(0, .05, -.07); lid.rotation_euler = (1.25, 0, 0); put(lid, v)
mir = cone('VCompassMirror', .04, .04, .002, (0, 0, 0), MIRR, verts=24); mir.location = Vector(A(0, .05, -.07)) + Vector((0, .003, 0)); mir.rotation_euler = (1.25, 0, 0); put(mir, v)
put(torus('VCompassRing', .011, .003, A(0, .016, .057), CBR, rot=(math.pi / 2, 0, 0), seg=10, ring=3), v)

# the Mail carrier's toy post box: red, on a black post, a domed top, a slot, a door, a brass horn badge, a raised flag
x0 = 67.0; A = GA(x0); v = item('Visit_mailman', x0)
PRED, PBLK = mat2('VPostRed', 0xB8322A, .45), mat2('VPostBlack', 0x1C1A1E, .5)
put(gbox('VPostBase', (.08, .012, .08), A(0, .006, 0), PBLK, bevel=.003), v)
put(gbox('VPostLeg', (.02, .08, .02), A(0, .05, 0), PBLK), v)
put(gbox('VPostBox', (.1, .07, .09), A(0, .125, 0), PRED, bevel=.008), v)
put(cone('VPostDome', .045, .045, .1, A(0, .16, 0), PRED, verts=20, rot=(0, math.pi / 2, 0)), v)
put(gbox('VPostSlot', (.04, .004, .004), A(0, .143, .046), PBLK), v)
put(gbox('VPostDoor', (.07, .04, .003), A(0, .115, .046), mat2('VPostRedD', 0x8E2420, .5), bevel=.002), v)
put(torus('VPostBadge', .009, .0025, A(0, .115, .049), mat2('VPostGold', 0xD9A441, .3, .7), rot=(math.pi / 2, 0, 0), seg=10, ring=3), v)
put(gbox('VPostFlagArm', (.004, .07, .004), A(.053, .17, 0), PBLK), v)
put(gbox('VPostFlag', (.004, .022, .03), A(.053, .195, .014), mat2('VPostYellow', 0xE8B83A, .5)), v)

# the Yeti's gift: a plaster cast of its own enormous footprint, propped on a little wooden easel, with a paper label
x0 = 68.0; A = GA(x0); v = item('Visit_yeti', x0)
PLAS, PLASD, EAS = mat2('VPlaster', 0xEDE6D8, .9), mat2('VPlasterShade', 0xB8AE9A, .9), mat2('VEasel', 0x8E5E36, .8)
for s in (1, -1): put(tube('VEaselLeg', [A(s * .055, 0, .03), A(s * .03, .21, -.03)], .005, EAS, seg=6), v)
put(tube('VEaselBack', [A(0, 0, -.07), A(0, .2, -.03)], .005, EAS, seg=6), v)
put(gbox('VEaselLedge', (.15, .008, .03), A(0, .03, .03), EAS), v)
TILT = .25   # the cast leans back against the easel
slab = plate('VCastSlab', [(math.cos(a) * .062, math.sin(a) * .1) for a in [k / 20 * 2 * math.pi for k in range(20)]], .018, PLAS, bevel=.004)
slab.location = A(0, .135, .01); slab.rotation_euler = (-TILT, 0, 0); put(slab, v)
def on_cast(px, pz): return Vector(A(0, .135, .01)) + Vector((px, -.01 * math.cos(TILT) - pz * math.sin(TILT), pz * math.cos(TILT)))
for (px, pz, r) in ((0, .0, .036), (0, -.06, .026)) + tuple((-.036 + k * .024, .06, .012) for k in range(4)):
    put(ico('VCastPrint', r, tuple(on_cast(px, pz)), PLASD, sub=2, scale=(1, .3, 1.25), rot=(-TILT, 0, 0)), v)
for k in range(4): put(cone('VCastClaw', .005, .001, .016, tuple(on_cast(-.036 + k * .024, .08)), PLASD, verts=5, rot=(-TILT, 0, 0)), v)
put(gbox('VCastLabel', (.06, .003, .016), A(0, .045, .046), mat2('VLabel', 0xF4E8D4, .9)), v)

# the Fisherman's ship in a bottle: a green glass bottle with a cork, on a wooden cradle; inside, a little two-masted
# ship with a brown hull and white sails on a painted sea
x0 = 69.0; A = GA(x0); v = item('Visit_fisherman', x0)
BOT = glass('VBottleGlass', 0x9FD0B0, .3); CRAD, HULL, SAIL, SEA = mat2('VCradle', 0x6B4A2E, .8), mat2('VHull', 0x5A3A22, .7), mat2('VSail', 0xF4EEE2, .9), mat2('VSea', 0x3F6E8C, .6)
for gx in (-.05, .05): put(gbox('VCradle', (.02, .035, .07), A(gx, .0175, 0), CRAD, bevel=.004), v)
put(gbox('VCradleBase', (.14, .008, .05), A(0, .004, 0), CRAD, bevel=.003), v)
bottle = lathe('VBottle', [(.04, -.08), (.045, -.07), (.045, .05), (.035, .07), (.014, .085), (.013, .11), (.016, .115)], [BOT], seg=24, at=(0, 0, 0), bottom=-.08)
bottle.rotation_euler = (0, math.pi / 2, 0); bottle.location = A(0, .078, 0); put(bottle, v)
put(cone('VCork', .012, .011, .025, A(.125, .078, 0), mat2('VCork2', 0xB9946A, .9), verts=10, rot=(0, math.pi / 2, 0)), v)
put(gbox('VSeaBed', (.12, .01, .055), A(-.01, .046, 0), SEA, bevel=.003), v)
put(gbox('VShipHull', (.08, .014, .022), A(-.01, .058, 0), HULL, bevel=.006), v)
for gx, h in ((-.03, .05), (.01, .06)):
    put(tube('VShipMast', [A(gx, .062, 0), A(gx, .062 + h, 0)], .0015, HULL, seg=4), v)
    for k in range(2): put(gbox('VShipSail', (.026 - k * .006, .02, .002), A(gx, .077 + k * .022, 0), SAIL, bevel=.001), v)
put(gbox('VShipFlag', (.012, .007, .001), A(.016, .124, 0), mat2('VFlag', 0xC0392B, .7)), v)

# the mail carrier's sled: two curled steel runners, a slatted deck with side rails, a tied bundle of firewood at the
# back (the supply crate rides in front of it), and a tow rope
x0 = 70.5; A = GA(x0); v = item('Prop_mailSled', x0)
SLW, SLR, ROPE = mat2('SledWood', 0xA0703F, .8), mat2('SledRunner', 0x8C989E, .45, .6), mat2('SledRope', 0xC9B48A, .9)
for s in (1, -1):
    put(tube('SledRunner', [A(s * .2, .02, .42), A(s * .2, .0, .3), A(s * .2, .0, -.3), A(s * .2, .03, -.4), A(s * .2, .09, -.43), A(s * .2, .12, -.39)], .012, SLR, seg=6), v)
    for gz in (-.25, 0, .25): put(gbox('SledStrut', (.02, .14, .02), A(s * .2, .08, gz), SLW), v)
for k in range(6): put(gbox('SledSlat', (.48, .018, .11), A(0, .16, -.3 + k * .12), SLW, bevel=.004), v)
for s in (1, -1): put(gbox('SledRail', (.025, .03, .76), A(s * .23, .185, 0), SLW, bevel=.004), v)
for k in range(5):
    y, z = .195 + (k // 3) * .045, .29 + (k % 3) * .045 + (k // 3) * .022
    put(tube('SledLog', [A(-.2, y, z), A(.2, y, z)], .022, M['Log'], seg=7), v)
for gx in (-.1, .1): put(torus('SledLogTie', .07, .005, A(gx, .22, .33), ROPE, rot=(0, math.pi / 2, 0), seg=12, ring=3), v)
put(tube('SledRope', [A(-.15, .12, -.42), A(-.05, .05, -.6), A(0, .02, -.8), A(.05, .03, -1.0)], .008, ROPE, seg=5), v)
put(tube('SledRope2', [A(.15, .12, -.42), A(.05, .05, -.6)], .008, ROPE, seg=5), v)


# ================================================================ the doctor's bag, the porta-potty, and the animals who come to the porch
# blobs and pivots in game axes (x right, y up, z toward the viewer), like GA()
def gblob(name, A, elems, m, res=.02, ratio=.5):
    return blob(name, [{**e, 'co': A(*e['co']), **({'size': (e['size'][0], e['size'][2], e['size'][1])} if 'size' in e else {})} for e in elems], m, res=res, ratio=ratio)
def glimb(A, a, b, r0, r1, step=.03):
    a, b = Vector(a), Vector(b); n = max(2, int((b - a).length / step) + 1)
    return [{'co': tuple(a.lerp(b, i / (n - 1))), 'r': r0 + (r1 - r0) * i / (n - 1)} for i in range(n)]
def gpivot(name, A, at, parent): return empty(name, A(*at), parent)

# ---- the doctor's bag: a black leather Gladstone bag with a hinged brass frame along the top, a rolled handle, a
#      brass clasp and corner studs (Carry_ convention: grip at the origin, the bag below it, front -Y)
x = 72.0; r = item('Carry_doctorbag', x)
DBL, DBD, DBB = mat2('DocBagLeather', 0x2A2024, .55), mat2('DocBagSeam', 0x1A1416, .6), mat2('DocBagBrass', 0xD9A441, .3, .7)
prof = [(-.085, -.26), (.085, -.26), (.096, -.2), (.088, -.14), (.058, -.095), (.03, -.078), (-.03, -.078), (-.058, -.095), (-.088, -.14), (-.096, -.2)]
bag = plate('DocBagBody', prof, .34, DBL, bevel=.018); bag.rotation_euler = (0, 0, math.pi / 2); bag.location = (x, 0, 0); put(bag, r)
put(box('DocBagBase', (.35, .18, .022), (x, 0, -.258), DBD, bevel=.008), r)
for s in (-1, 1): put(tube('DocBagJaw', [(x - .165, s * .028, -.074), (x + .165, s * .028, -.074)], .008, DBB, seg=6), r)
put(handle_arc('DocBagHandle', .13, .06, .011, DBL, z0=-.06, y=0, cx=x), r)
for s in (-1, 1): put(box('DocBagHandleFoot', (.026, .03, .016), (x + s * .065, 0, -.064), DBB, bevel=.004), r)
put(box('DocBagClasp', (.036, .014, .03), (x, -.05, -.088), DBB, rot=(-.6, 0, 0), bevel=.004), r)
for s in (-1, 1): put(box('DocBagStrap', (.026, .008, .13), (x + s * .1, -.093, -.19), DBD, bevel=.002), r)
for s in (-1, 1): put(box('DocBagBuckle', (.032, .01, .026), (x + s * .1, -.099, -.16), DBB, bevel=.003), r)
for sx in (-1, 1): put(ico('DocBagStud', .008, (x + sx * .15, -.087, -.25), DBB, sub=1), r)

# ---- the porta-potty: a cosy wooden privy booth for inside the cabin. Origin on the floor at the middle of its
#      footprint, door on the front (+z in game axes). A child empty "PottyDoor" sits on the hinge (the door swings round
#      it); "PottySignFree" / "PottySignBusy" are the little vacant / engaged slider the game switches; inside there's a
#      bench with a seat and lid, a roll of paper and a pine air freshener.
x0 = 74.0; A = GA(x0); v = item('Prop_portapotty', x0)
PW1, PW2, PW3 = mat2('PottyPlank1', 0x8A6A4A, .9), mat2('PottyPlank2', 0x7A5A3D, .9), mat2('PottyPlank3', 0x96744F, .9)
PTR, PRF, PST = mat2('PottyTrim', 0x5A3E2A, .85), mat2('PottyRoof', 0x4A3A30, .85), mat2('PottySeat', 0xEDE6D6, .5)
PMOON, PBR = mat2('PottyMoon', 0x2A1D18, .9), mat2('PottyBrass', 0xD9A441, .3, .7)
W, D, H = .9, .86, 2.02
put(gbox('PottyFloor', (W, .05, D), A(0, .025, 0), PTR, bevel=.01), v)
for k in range(6):   # walls of vertical boards
    m = (PW1, PW2, PW3)[k % 3]; gx = -W / 2 + .075 + k * .15
    put(gbox('PottyBackBoard', (.148, H, .045), A(gx, .05 + H / 2, -D / 2 + .0225), m, bevel=.006), v)
for s in (-1, 1):
    for k in range(6):
        m = (PW2, PW3, PW1)[k % 3]; gz = -D / 2 + .072 + k * .143
        put(gbox('PottySideBoard', (.045, H, .141), A(s * (W / 2 - .0225), .05 + H / 2, gz), m, bevel=.006), v)
    for gy in (.4, 1.62): put(gbox('PottySideBatten', (.02, .07, D - .06), A(s * (W / 2 + .008), gy, 0), PTR, bevel=.004), v)
    put(gbox('PottyVent', (.022, .03, .3), A(s * (W / 2 + .005), 1.86, 0), PMOON, bevel=.004), v)
    put(gbox('PottyCornerPost', (.06, H + .02, .06), A(s * (W / 2 - .01), .06 + H / 2, D / 2 - .02), PTR, bevel=.008), v)
put(gbox('PottyHeader', (W, .1, .06), A(0, H + .01, D / 2 - .02), PTR, bevel=.008), v)
roof_y = H + .1
put(gbox('PottyRoof', (W + .16, .06, D + .16), A(0, roof_y, .0), PRF, bevel=.015), v)
put(gbox('PottyRoofCap', (W + .2, .03, .08), A(0, roof_y + .04, D / 2 + .06), PTR, bevel=.006), v)
put(tube('PottyFlue', [A(.24, roof_y, -.22), A(.24, roof_y + .3, -.22)], .035, PTR, seg=10), v)
put(cone('PottyFlueCap', .07, .02, .06, A(.24, roof_y + .33, -.22), PRF, verts=10), v)
# the door, on its hinge at the left front corner
hinge = gpivot('PottyDoor', A, (-W / 2 + .05, 0, D / 2 - .01), v)
DW = W - .12
for k in range(5):
    m = (PW1, PW3, PW2)[k % 3]
    put(gbox('PottyDoorBoard', (DW / 5 - .004, 1.84, .035), A(-W / 2 + .06 + DW / 10 + k * DW / 5, 1.0, D / 2 - .01), m, bevel=.005), hinge)
for gy in (.35, 1.0, 1.62): put(gbox('PottyDoorBrace', (DW - .02, .08, .02), A(-W / 2 + .06 + DW / 2, gy, D / 2 + .016), PTR, bevel=.005), hinge)
put(gbox('PottyDoorDiag', (.05, .82, .02), A(-W / 2 + .06 + DW / 2, .68, D / 2 + .018), PTR, rot=(0, .78, 0), bevel=.004), hinge)
moon = cone('PottyMoonHole', .085, .085, .012, A(-W / 2 + .06 + DW / 2, 1.78, D / 2 + .012), PMOON, verts=24, rot=(math.pi / 2, 0, 0)); put(moon, hinge)
put(cone('PottyMoonBite', .072, .072, .014, A(-W / 2 + .06 + DW / 2 + .05, 1.8, D / 2 + .016), PW1, verts=24, rot=(math.pi / 2, 0, 0)), hinge)
for gy in (.3, 1.7):
    put(gbox('PottyHinge', (.16, .03, .012), A(-W / 2 + .1, gy, D / 2 + .022), PMOON, bevel=.003), v)
put(ico('PottyKnob', .025, A(W / 2 - .13, 1.0, D / 2 + .04), PBR, sub=2), hinge)
put(gbox('PottySignPlate', (.12, .05, .012), A(W / 2 - .14, 1.22, D / 2 + .022), PBR, bevel=.004), hinge)
put(gbox('PottySignFree', (.05, .03, .006), A(W / 2 - .165, 1.22, D / 2 + .03), mat2('PottyGreen', 0x5FA35A, .5)), hinge)
put(gbox('PottySignBusy', (.05, .03, .006), A(W / 2 - .115, 1.22, D / 2 + .03), mat2('PottyRed', 0xC0392B, .5)), hinge)
# inside: the bench, the seat and lid, the paper, the little pine
put(gbox('PottyBench', (W - .1, .46, .42), A(0, .28, -D / 2 + .255), PW2, bevel=.012), v)
put(gbox('PottyBenchTop', (W - .08, .035, .46), A(0, .52, -D / 2 + .26), PW3, bevel=.008), v)
put(torus('PottySeatRing', .13, .03, A(0, .55, -D / 2 + .25), PST, seg=20, ring=6), v)
lid = gbox('PottyLid', (.3, .02, .34), A(0, .73, -D / 2 + .08), PST, rot=(1.35, 0, 0), bevel=.008); put(lid, v)
put(tube('PottyPaperRod', [A(W / 2 - .05, .85, -.05), A(W / 2 - .05, .85, .1)], .006, PBR, seg=6), v)
put(tube('PottyPaper', [A(W / 2 - .09, .85, -.04), A(W / 2 - .09, .85, .08)], .055, PST, seg=14), v)
put(tube('PottyPaperHole', [A(W / 2 - .09, .85, -.042), A(W / 2 - .09, .85, .082)], .02, PTR, seg=10), v)
for k in range(3): put(cone('PottyPine', .05 - k * .012, .004, .07, A(-W / 2 + .12, 1.42 + k * .04, -.1), mat2('PottyPineGreen', 0x2E6B3A, .7), verts=8), v)
put(tube('PottyPineString', [A(-W / 2 + .12, 1.55, -.1), A(-W / 2 + .06, 1.7, -.1)], .002, M['Line'], seg=4), v)
put(gbox('PottyHook', (.03, .03, .1), A(-W / 2 + .05, 1.5, .1), PBR, bevel=.004), v)

# ---- the polar bear: big, cream white, a long neck and a narrow head with a Roman nose, small round ears, hindquarters
#      higher than the shoulders, huge furry paws with black claws. Faces +z (game). Pivots: "Body" (the whole animal),
#      "Head" (at the base of the neck), "LegFL", "LegFR", "LegBL", "LegBR" (at the shoulder and hip joints).
x0 = 77.0; A = GA(x0); bear = item('Animal_polarbear', x0)
PBF, PBS, PBN, PBC, PBE = mat2('PolarFur', 0xF2EEE2, 1.0), mat2('PolarFurShade', 0xD2CAB6, 1.0), mat2('PolarNose', 0x1E1A1E, .35), mat2('PolarClaw', 0x2A2420, .45), mat2('PolarEye', 0x14100E, .2)
body = gpivot('Body', A, (0, 0, 0), bear)
tor = gblob('PolarTorso', A, [{'co': (0, .95, -.42), 'r': .36, 'size': (1, .95, 1.1)}, {'co': (0, .86, -.02), 'r': .38, 'size': (1, .94, 1.25)},
    {'co': (0, .9, .36), 'r': .34, 'size': (1, 1, 1)}, {'co': (0, 1.0, .28), 'r': .2}, {'co': (0, .93, .62), 'r': .22, 'size': (.95, 1, 1.15)},
    {'co': (0, .97, .76), 'r': .17}, {'co': (0, .98, -.8), 'r': .06}], PBF, res=.03)
paint(tor, [(PBS, lambda c, n: n.z < -.45)]); put(tor, body)
head = gpivot('Head', A, (0, .97, .74), body)
hd = gblob('PolarHead', A, [{'co': (0, 1.0, .96), 'r': .19, 'size': (.95, .9, 1.15)}, {'co': (0, .965, 1.16), 'r': .105, 'size': (.85, .78, 1.4)}, {'co': (0, 1.06, 1.04), 'r': .085}], PBF, res=.016)
paint(hd, [(PBS, lambda c, n: n.z < -.6)]); put(hd, head)
put(ico('PolarNose', .036, A(0, .985, 1.315), PBN, sub=2, scale=(1.25, 1, .8)), head)
put(gbox('PolarMouth', (.1, .008, .07), A(0, .915, 1.22), PBN, bevel=.003), head)
for s in (1, -1):
    put(ico('PolarEye', .017, A(s * .078, 1.075, 1.12), PBE, sub=2), head)
    put(gblob('PolarEar', A, [{'co': (s * .12, 1.15, .9), 'r': .045, 'size': (1, 1, .55)}], PBF, res=.01), head)
    put(ico('PolarEarIn', .022, A(s * .12, 1.15, .925), PBS, sub=1, scale=(1, 1, .4)), head)
def bear_leg(name, at, knee, foot, r0, r1, r2):
    pv = gpivot(name, A, at, body)
    put(gblob('PolarLeg', A, glimb(A, at, knee, r0, r1) + glimb(A, knee, foot, r1, r2) + [{'co': (foot[0], .065, foot[2] + .07), 'r': .12, 'size': (1, .5, 1.35)}], PBF, res=.02), pv)
    for k in range(4): put(cone('PolarClaw', .012, .002, .05, A(foot[0] - .06 + k * .04, .04, foot[2] + .22), PBC, verts=5, rot=(-math.pi / 2 - .3, 0, 0)), pv)
    return pv
for s, sd in ((1, 'L'), (-1, 'R')):
    bear_leg('LegF' + sd, (s * .2, .82, .4), (s * .2, .45, .44), (s * .2, .12, .44), .15, .12, .1)
    bear_leg('LegB' + sd, (s * .21, .88, -.45), (s * .21, .45, -.52), (s * .21, .12, -.44), .19, .13, .1)

# ---- the reindeer: a brown coat, a pale shaggy mane under the neck and a white rump, dark slender legs on black split
#      hooves, big branching antlers with a flat brow tine, a soft dark nose ("ReindeerNose", which Rudolph wears red).
#      Faces +z. Pivots: "Body", "Head" (at the base of the neck: the neck and head dip together), "LegFL/FR/BL/BR".
x0 = 80.0; A = GA(x0); deer = item('Animal_reindeer', x0)
RB, RL, RD, RH = mat2('DeerCoat', 0x7A5A40, .95), mat2('DeerMane', 0xE8E0CC, 1.0), mat2('DeerLeg', 0x3E2E22, .9), mat2('DeerHoof', 0x1E1A1A, .5)
RA, RN, RE = mat2('DeerAntler', 0xC8B08A, .75), mat2('ReindeerNose', 0x2A2420, .4), mat2('DeerEye', 0x14100E, .2)
body = gpivot('Body', A, (0, 0, 0), deer)
tor = gblob('DeerTorso', A, [{'co': (0, 1.0, -.02), 'r': .29, 'size': (.85, .86, 1.85)}, {'co': (0, 1.03, -.4), 'r': .24, 'size': (.9, .95, 1)}, {'co': (0, .99, .38), 'r': .26, 'size': (.85, 1, 1)}], RB, res=.022)
paint(tor, [(RL, lambda c, n: n.z < -.55)]); put(tor, body)
put(gblob('DeerRump', A, [{'co': (0, 1.04, -.62), 'r': .13, 'size': (1.3, 1, .6)}, {'co': (0, 1.1, -.64), 'r': .06, 'size': (1, 1.4, 1)}], RL, res=.014), body)
head = gpivot('Head', A, (0, 1.12, .55), body)
put(gblob('DeerNeck', A, glimb(A, (0, 1.1, .5), (0, 1.44, .88), .14, .095), RB, res=.02), head)
put(gblob('DeerMane', A, [{'co': (0, 1.07 + k * .062, .62 + k * .06), 'r': .085 - k * .008, 'size': (.9, 1.5, .8)} for k in range(5)], RL, res=.016), head)
hd = gblob('DeerHead', A, [{'co': (0, 1.53, .99), 'r': .11, 'size': (.85, .85, 1.35)}, {'co': (0, 1.48, 1.13), 'r': .075, 'size': (.95, .85, 1.2)}], RB, res=.014)
paint(hd, [(RL, lambda c, n: n.z < -.6)]); put(hd, head)
put(ico('ReindeerNose', .034, A(0, 1.485, 1.205), RN, sub=2, scale=(1.1, 1, .85)), head)
for s in (1, -1):
    put(ico('DeerEye', .015, A(s * .066, 1.57, 1.02), RE, sub=2), head)
    ear = cone('DeerEar', .035, .004, .1, A(s * .1, 1.61, .93), RB, verts=6, rot=(0, -s * 1.1, 0)); ear.scale = (1, .45, 1); put(ear, head)
    sx = lambda gx: s * gx   # one antler: the main beam sweeps back and up, tines off it, a flat brow tine over the face
    beam = [(sx(.05), 1.62, 0.95), (sx(.12), 1.77, 0.89), (sx(.2), 1.92, 0.81), (sx(.27), 2.04, 0.81), (sx(.31), 2.11, 0.89)]
    put(tube('DeerAntler', [A(*p) for p in beam], .02, RA, seg=8, r_of=lambda t: .03 - t * .016), head)
    for a, b in (((sx(.2), 1.92, 0.81), (sx(.23), 2.06, 0.71)), ((sx(.26), 2.03, 0.81), (sx(.35), 2.13, 0.75)), ((sx(.14), 1.8, 0.88), (sx(.2), 1.88, 0.99)), ((sx(.31), 2.11, 0.89), (sx(.33), 2.16, 0.99))):
        put(tube('DeerTine', [A(*a), A(*b)], .01, RA, seg=6, r_of=lambda t: .012 - t * .007), head)
    put(tube('DeerBrowTine', [A(sx(.08), 1.68, 0.93), A(sx(.07), 1.74, 1.05), A(sx(.04), 1.72, 1.11)], .01, RA, seg=6, r_of=lambda t: .012 - t * .005), head)
    put(gbox('DeerBrowShovel', (.05, .008, .06), A(sx(.045), 1.725, 1.09), RA, rot=(.4, 0, 0), bevel=.003), head)
def deer_leg(name, at, mid, foot, r0, r1):
    pv = gpivot(name, A, at, body)
    put(gblob('DeerUpperLeg', A, glimb(A, at, mid, r0, r1), RB, res=.016), pv)
    put(gblob('DeerLowerLeg', A, glimb(A, mid, foot, .036, .03), RD, res=.012), pv)
    for s in (1, -1): put(gblob('DeerHoof', A, [{'co': (foot[0] + s * .018, .035, foot[2] + .025), 'r': .03, 'size': (.8, 1, 1.4)}], RH, res=.008), pv)
    return pv
for s, sd in ((1, 'L'), (-1, 'R')):
    deer_leg('LegF' + sd, (s * .13, .95, .38), (s * .13, .55, .4), (s * .13, .06, .4), .08, .045)
    deer_leg('LegB' + sd, (s * .13, 1.0, -.4), (s * .13, .58, -.5), (s * .13, .06, -.42), .11, .05)

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = 520; sc.render.resolution_y = 520
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.18, 0.14, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam; cam.data.lens = 50
    bpy.context.view_layer.update()
    for rt in roots:
        objs = [o for o in rt.children_recursive if o.type == 'MESH']
        if not objs or (ONLY and not any(rt.name.startswith(k) for k in ONLY)): continue
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        c = (lo + hi) / 2; size = max((hi - lo).length, .05)
        cam.location = c + Vector((.55, -1.0, .55)).normalized() * size * 2.1
        cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
        for o in bpy.data.objects: o.hide_render = not (o == rt or o in rt.children_recursive or o == cam)
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)
    for o in bpy.data.objects: o.hide_render = False

for rt in roots: rt.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'extras.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('extras: %d props' % len(roots))
