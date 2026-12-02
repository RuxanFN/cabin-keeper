"""
Props for Cabin Keeper: things you hold (axe, log, firewood, bowl, mug, basket) and pantry ingredients.

  blender.exe -b --factory-startup --python build_items.py -- <out_dir> [--preview]

Writes items.glb. Every prop is a top-level node named Item_* or Ing_*, built around its own origin in metres.
The bowl's soup uses a material named "Soup" so the game can tint it per recipe.
"""
import bpy, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib.util
spec = importlib.util.spec_from_file_location('bm', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build_models.py'))
# Reuse the helpers from build_models.py without running its build: read the helper section only.
src = open(spec.origin, encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': spec.origin}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), spec.origin, 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.dirname(os.path.abspath(__file__))
PREVIEW = '--preview' in ARGS
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
M = {
    'Bark': mat('Bark', 0x5E3F28), 'WoodEnd': mat('WoodEnd', 0xD9B27C), 'Ring': mat('Ring', 0xB48A58), 'Wood': mat('Wood', 0xC9965E),
    'Handle': mat('Handle', 0x8A6340, .6), 'Steel': mat('Steel', 0x8F969C, .35), 'Edge': mat('Edge', 0xD5DADF, .25), 'Iron': mat('Iron', 0x2E2A28, .5),
    'Bowl': mat('Bowl', 0xC98582, .45), 'Glaze': mat('Glaze', 0xF1E3CF, .4), 'Soup': mat('Soup', 0xC9792E, .35),
    'Mug': mat('Mug', 0xE9D8C0, .45), 'Cocoa': mat('Cocoa', 0x5C3320, .3), 'Mallow': mat('Mallow', 0xFFF8F0, .8),
    'Wicker': mat('Wicker', 0xB4895A), 'WickerD': mat('WickerDark', 0x8E6A42), 'Cloth': mat('Cloth', 0xC0392B), 'ClothW': mat('ClothLight', 0xF4E8D4),
    'Potato': mat('Potato', 0xB98A55), 'Eye': mat('PotatoEye', 0x7A5A35), 'Carrot': mat('Carrot', 0xE07B2C), 'Leaf': mat('Leaf', 0x5E8C4A), 'LeafD': mat('LeafDark', 0x3F6B35),
    'Onion': mat('Onion', 0xD9A55A), 'OnionD': mat('OnionDark', 0xA8743A), 'TurnipW': mat('TurnipWhite', 0xEFE6E0), 'TurnipP': mat('TurnipPurple', 0x8E5A8A),
    'Stem': mat('MushStem', 0xEDE1CC), 'Cap': mat('MushCap', 0xA8754F), 'Corn': mat('Corn', 0xEFC94A), 'Husk': mat('Husk', 0xA9C47E),
    'Honey': mat('Honey', 0xD9921E, .2), 'Glass': mat('Glass', 0xE8D7A8, .15), 'Twine': mat('Twine', 0xC8B08A),
    'Milk': mat('Milk', 0xF4F0E8, .4), 'Blue': mat('JugBlue', 0x557A8C, .4), 'Cream': mat('CreamJug', 0xF3E2B8, .4),
    'Burlap': mat('Burlap', 0xB99B6B), 'BurlapD': mat('BurlapDark', 0x9C8156), 'Rope': mat('Rope', 0x8A6A44), 'Tin': mat('Tin', 0x9C3B2E, .4), 'Label': mat('Label', 0xF1E3CF),
}
roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o

# ----- axe: handle along +Z, blade facing +X at the top
M['Hickory'] = mat('Hickory', 0xB98A57, .55); M['HickoryD'] = mat('HickoryDark', 0x8F6238, .6)
M['Leather'] = mat('Leather', 0x5A3826, .7); M['Forged'] = mat('Forged', 0x3A3B40, .45); M['Wedge'] = mat('Wedge', 0x4A3322, .7)
def obj_from(name, verts, faces, mats, face_mat=None, smooth=False):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    for m in mats: o.data.materials.append(m)
    if face_mat:
        for i, p in enumerate(o.data.polygons): p.material_index = face_mat(i)
    for p in o.data.polygons: p.use_smooth = smooth
    return o
x = 0
axe = item('Item_axe', x)
L = .76
# handle: lofted elliptical rings along a gentle S-curve, swelling into a flared knob at the bottom
def spine(z): return .009 * math.sin(math.pi * z / L) - .004 * math.sin(2 * math.pi * z / L)
def rad(z):
    t = z / L
    r = .0165 + .0035 * (1 - t) - .002 * math.sin(math.pi * t)      # thicker at the grip, slimmer mid, filling out under the head
    if z < .05: r += .011 * (1 - z / .05) ** 1.6                     # knob
    if z > .62: r += .0025 * (z - .62) / .14                         # shoulder into the eye
    return r
NS, NZ = 14, 48
hv, hf = [], []
for k in range(NZ + 1):
    z = k / NZ * L; r = rad(z); cx = spine(z)
    for s_ in range(NS):
        a = s_ / NS * 2 * math.pi
        hv.append((x + cx + math.cos(a) * r * 1.18, math.sin(a) * r * .82, z))
for k in range(NZ):
    for s_ in range(NS):
        a0, a1 = k * NS + s_, k * NS + (s_ + 1) % NS
        hf.append((a0, a1, a1 + NS, a0 + NS))
hv.append((x + spine(0), 0, -.003)); hf += [(len(hv) - 1, (s_ + 1) % NS, s_) for s_ in range(NS)]
hv.append((x + spine(L), 0, L + .002)); top = len(hv) - 1; hf += [(top, NZ * NS + s_, NZ * NS + (s_ + 1) % NS) for s_ in range(NS)]
M['AxeRed'] = mat('AxePaint', 0xB8322A, .5)
def handle_mat(i):   # the knob darker, a band of red paint under the head, long streaks of grain down the hickory
    k, a = i // NS, i % NS
    if k < 3: return 1
    if 33 <= k <= 37: return 2
    return 1 if (a * 7 + k // 8) % 6 == 0 else 0
handle = obj_from('AxeHandle', hv, hf, [M['Hickory'], M['HickoryD'], M['AxeRed']], face_mat=handle_mat, smooth=True)
put(handle, axe)
# leather grip wrap: a spiral of slightly tilted bands
for i in range(14):
    z = .075 + i * .0105
    t = torus('Wrap', rad(z) * 1.02, .0058, (x + spine(z), 0, z), M['Leather'], seg=18, ring=5)
    t.scale = (1.18, .82, 1); t.rotation_euler = (.22, 0, 0); put(t, axe)
# a leather lanyard through a hole in the knob, and the grip wrap's tied-off end
lan = torus('AxeLanyard', .022, .0035, (x + spine(.02) - .006, 0, -.012), M['Leather'], rot=(math.pi / 2, .35, 0), seg=14, ring=4); put(lan, axe)
put(box('AxeWrapTie', (.007, .005, .045), (x + spine(.2) + rad(.2) * 1.2 + .002, 0, .2), M['Leather'], rot=(0, .25, 0), bevel=.0015), axe)
# head: side profile swept across a tapering thickness - poll, eye, cheeks, flared bearded bit, convex edge
ZC = .675
NX, NK = 30, 11
hv, hf, cols = [], [], []
def prof(xx):
    if xx <= .022: return .036, -.036, .044
    s_ = min(1.0, max(0.0, (xx - .022) / .148))
    return .036 + .052 * s_ ** 1.55, -.036 - .07 * s_ ** 1.3, .044 * (1 - s_) ** 1.15 + .0028
xs = [-.046 + i / (NX - 1) * (.17 + .046) for i in range(NX)]
for i, xx in enumerate(xs):
    tz, bz, th = prof(xx)
    if i == 0: th *= .9
    for j in range(NK):
        v = j / (NK - 1); zz = bz + (tz - bz) * v; vn = 2 * v - 1
        bulge = .012 * (1 - vn * vn) * max(0, (xx - .12) / .05)              # convex cutting edge
        round_ = 1 - .3 * vn ** 4                                            # rounded top/bottom of the cheeks
        for side in (1, -1):
            hv.append((x + xx + bulge, side * th / 2 * round_, ZC + zz))
idx = lambda i, j, side: (i * NK + j) * 2 + (0 if side > 0 else 1)
for i in range(NX - 1):
    for j in range(NK - 1):
        hf.append((idx(i, j, 1), idx(i + 1, j, 1), idx(i + 1, j + 1, 1), idx(i, j + 1, 1))); cols.append(i)
        hf.append((idx(i, j, -1), idx(i, j + 1, -1), idx(i + 1, j + 1, -1), idx(i + 1, j, -1))); cols.append(i)
    hf.append((idx(i, NK - 1, 1), idx(i + 1, NK - 1, 1), idx(i + 1, NK - 1, -1), idx(i, NK - 1, -1))); cols.append(i)
    hf.append((idx(i, 0, 1), idx(i, 0, -1), idx(i + 1, 0, -1), idx(i + 1, 0, 1))); cols.append(i)
for j in range(NK - 1):
    hf.append((idx(0, j, 1), idx(0, j + 1, 1), idx(0, j + 1, -1), idx(0, j, -1))); cols.append(0)
    hf.append((idx(NX - 1, j, 1), idx(NX - 1, j, -1), idx(NX - 1, j + 1, -1), idx(NX - 1, j + 1, 1))); cols.append(NX - 1)
edge_from = next(i for i, xx in enumerate(xs) if xx > .138)
head = obj_from('AxeHead', hv, hf, [M['Forged'], M['Steel'], M['Edge']],
                face_mat=lambda f: 2 if cols[f] >= edge_from else (0 if xs[cols[f]] < .03 else 1))
put(head, axe)
# an iron collar where the handle meets the head, hammer dimples on the cheeks, a maker's stamp, a honed bright edge
put(torus('AxeCollar', rad(.62) * 1.12, .0045, (x + spine(.62), 0, .622), M['Forged'], seg=16, ring=5), axe)
put(torus('AxeCollarRivet', .004, .0025, (x + spine(.62) + rad(.62) * 1.2, 0, .622), M['Forged'], seg=8, ring=3), axe)
import random as _ar
M['Dimple'] = mat('AxeDimple', 0x6E757D, .45)
_rr = _ar.Random(5)
for side in (1, -1):
    for k in range(7):   # shallow hammer marks, a shade darker than the cheek
        dx, dz = .035 + _rr.random() * .06, -.028 + _rr.random() * .056
        th = prof(dx)[2] / 2 * side
        put(ico('AxeDimple', .007 + _rr.random() * .003, (x + dx, th, ZC + dz), M['Dimple'], scale=(1, .08, 1), sub=1), axe)
    put(torus('AxeStamp', .011, .0018, (x + .075, side * (prof(.075)[2] / 2 + .0008), ZC + .005), M['Forged'], rot=(math.pi / 2, 0, 0), seg=14, ring=3), axe)
    put(ico('AxeStampStar', .006, (x + .075, side * (prof(.075)[2] / 2 + .0008), ZC + .005), M['Forged'], scale=(1, .25, 1), sub=0), axe)
# the wooden wedge and iron pin showing at the top of the eye
put(box('AxeWedge', (.034, .006, .008), (x + spine(L) , 0, ZC + .038), M['Wedge'], bevel=.002), axe)
put(cone('AxePin', .0045, .0045, .006, (x + spine(L), 0, ZC + .041), M['Iron'], verts=8), axe)

# ----- log: bark cylinder with end grain
x = .5
log = item('Item_log', x)
put(cone('LogBark', .11, .105, .45, (x, 0, 0), M['Bark'], verts=9, rot=(0, math.pi / 2, 0)), log)
for s in (1, -1):
    put(cone('LogEnd%d' % s, .1, .1, .012, (x + s * .226, 0, 0), M['WoodEnd'], verts=9, rot=(0, math.pi / 2, 0)), log)
    put(torus('LogRing%d' % s, .055, .007, (x + s * .233, 0, 0), M['Ring'], rot=(0, math.pi / 2, 0), seg=9, ring=3), log)

# ----- firewood bundle: three split quarter-logs, tied in a loose stack
# Each piece is a wedge split from a round: bark on the curved back, two rough split faces meeting at the pith, and end
# grain on both ends (the bark rim, then growth rings round the pith). Built around its own centre, along X, so the
# game can lift a single piece out (Split0..2) for the basket and the chopping block.
from mathutils import noise as _fwn
M['SplitFace'] = mat('SplitFace', 0xD3A46C, .9); M['BarkD'] = mat('BarkDark', 0x4A3020, .95); M['RingD'] = mat('RingDark', 0xA97C4C, .9)
def split_piece(name, L, R, th, seed):
    K = 7                                                  # bark arc points
    def section(t):                                        # one cross-section (y, z) at t in 0..1 along the length
        pts, kinds = [(0.0, 0.0)], ['pith']
        for side in (-1, 1):
            face = []
            for j in (1, 2, 3):                            # the split face from the pith out to the bark: a little jagged
                u = j / 4; a = side * th
                n = _fwn.noise(Vector((seed + u * 3.1, t * 2.3 + side, seed * .7))) * .012
                face.append(((R * u) * math.sin(a) + n * math.cos(a), (R * u) * math.cos(a) - n * math.sin(a)))
            if side < 0: pts += face; kinds += ['face'] * 3
            else: face_b = face[::-1]
        for k in range(K + 1):                             # the bark: bumpy, a little lumpier lengthways
            a = -th + 2 * th * k / K
            r = R * (1 + _fwn.noise(Vector((math.cos(a) * 2 + seed, math.sin(a) * 2, t * 3.7))) * .05)
            pts.append((r * math.sin(a), r * math.cos(a))); kinds.append('bark')
        pts += face_b; kinds += ['face'] * 3
        return pts, kinds
    NS = 7
    secs = [section(i / (NS - 1)) for i in range(NS)]
    kinds = secs[0][1]; n = len(kinds)
    # centre the piece on its middle (the pith sits at one edge of a wedge)
    cy = sum(p[0] for p in secs[0][0]) / n; cz = sum(p[1] for p in secs[0][0]) / n
    vs, fs, fm = [], [], []
    for i, (pts, _) in enumerate(secs):
        xx = -L / 2 + L * i / (NS - 1)
        tw = (i / (NS - 1) - .5) * .06                     # a slight twist in the grain
        for (y, z) in pts:
            y2, z2 = y * math.cos(tw) - z * math.sin(tw), y * math.sin(tw) + z * math.cos(tw)
            vs.append((xx, y2 - cy, z2 - cz))
    for i in range(NS - 1):
        for k in range(n):
            a0, a1 = i * n + k, i * n + (k + 1) % n
            fs.append((a0, a1, a1 + n, a0 + n))
            fm.append(0 if kinds[k] == 'bark' and kinds[(k + 1) % n] == 'bark' else 1)
    # end grain: bands round the pith, the outermost dark bark, then light and darker rings
    for end, i in ((0, 0), (1, NS - 1)):
        ring0 = [vs[i * n + k] for k in range(n)]
        pith = ring0[0]
        prev = list(range(i * n, i * n + n))
        scales = [.9, .68, .46, .24]
        for b, sc in enumerate(scales):
            cur = []
            for k in range(n):
                v = ring0[k]; nx = v[0] + (.004 if end == 0 else -.004) * (b + 1) / len(scales)   # end grain dishes in a hair
                vs.append((nx, pith[1] + (v[1] - pith[1]) * sc, pith[2] + (v[2] - pith[2]) * sc)); cur.append(len(vs) - 1)
            for k in range(n):                             # (the bands next to the pith collapse to triangles; merged below)
                k1 = (k + 1) % n
                q = (prev[k], prev[k1], cur[k1], cur[k]) if end == 1 else (prev[k], cur[k], cur[k1], prev[k1])
                fs.append(q); fm.append(4 if b == 0 and kinds[k] == 'bark' and kinds[k1] == 'bark' else (2 if b % 2 else 3))
            prev = cur
        c = vs[prev[0]]; vs.append(c); ci = len(vs) - 1
        for k in range(n):
            k1 = (k + 1) % n
            fs.append((ci, prev[k1], prev[k]) if end == 1 else (ci, prev[k], prev[k1])); fm.append(3)
    o = obj_from(name, vs, fs, [M['Bark'], M['SplitFace'], M['WoodEnd'], M['RingD'], M['BarkD']], face_mat=lambda f: fm[f])
    o.data.name = 'SplitWood' + name[-1]
    import bmesh
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data); bm.free()
    return o
x = 1.0
fw = item('Item_firewood', x)
# a little stack: two pieces bark-down with their pith edges up, the third bark-up, nested in the valley between them.
# Each is nudged until it just touches its neighbours (BVH overlap test), so nothing cuts through anything.
from mathutils.bvhtree import BVHTree
def _bvh(o):   # in world space, so pieces can be tested against each other
    bpy.context.view_layer.update(); mw = o.matrix_world
    return BVHTree.FromPolygons([mw @ v.co for v in o.data.vertices], [tuple(pg.vertices) for pg in o.data.polygons])
pieces = []
for i, (dy, dz, rx, L, R, th, dx) in enumerate([(-.06, 0, 2.78, .42, .118, .74, .012), (.06, 0, -2.74, .40, .112, .7, -.014), (0, .2, .06, .44, .12, .72, 0)]):
    w = split_piece('Split%d' % i, L, R, th, 3.7 + i * 5.3)
    w.location = (x + dx, dy, dz); w.rotation_euler = (rx, 0, 0); pieces.append(w)
for _ in range(60):
    if not _bvh(pieces[0]).overlap(_bvh(pieces[1])): break            # the bottom two: side by side, just touching
    pieces[0].location.y -= .002; pieces[1].location.y += .002
for _ in range(150):   # the top one settles down onto them
    if _bvh(pieces[2]).overlap(_bvh(pieces[0])) or _bvh(pieces[2]).overlap(_bvh(pieces[1])): break
    pieces[2].location.z -= .002
pieces[2].location.z += .003
for w in pieces: put(w, fw)

# ----- lathe + tube helpers for smooth round crockery
def lathe(name, prof, mats, mat_of=lambda k: 0, seg=48, x0=0.0, bottom=None, top=None):
    """Revolve a (r, z) profile around Z. bottom/top: z of a centre vertex closing the first/last ring."""
    vs, fs, fm = [], [], []
    n = len(prof)
    for (r, z) in prof:
        for k in range(seg):
            a = k / seg * 2 * math.pi
            vs.append((x0 + math.cos(a) * r, math.sin(a) * r, z))
    for i in range(n - 1):
        for k in range(seg):
            fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k)); fm.append(mat_of(i))
    if bottom is not None:
        vs.append((x0, 0, bottom)); c = len(vs) - 1
        for k in range(seg): fs.append((c, (k + 1) % seg, k)); fm.append(mat_of(0))
    if top is not None:
        vs.append((x0, 0, top)); c = len(vs) - 1; base = (n - 1) * seg
        for k in range(seg): fs.append((c, base + k, base + (k + 1) % seg)); fm.append(mat_of(n - 2))
    o = obj_from(name, vs, fs, mats, face_mat=lambda f: fm[f], smooth=True)
    return o

def disc(name, r, z, m, x0=0.0, rings=6, seg=48):
    """A flat round surface with concentric rings (so the game can ripple it)."""
    vs, fs = [(x0, 0, z)], []
    for j in range(1, rings + 1):
        rr = r * j / rings
        for k in range(seg):
            a = k / seg * 2 * math.pi; vs.append((x0 + math.cos(a) * rr, math.sin(a) * rr, z))
    for k in range(seg): fs.append((0, 1 + k, 1 + (k + 1) % seg))
    for j in range(rings - 1):
        b0, b1 = 1 + j * seg, 1 + (j + 1) * seg
        for k in range(seg): fs.append((b0 + k, b1 + k, b1 + (k + 1) % seg, b0 + (k + 1) % seg))
    return obj_from(name, vs, fs, [m], smooth=True)

def tube_c(name, pts, r, m, seg=12, up=None):
    vs, fs = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = (t.cross(Vector(up)).normalized() if up else t.orthogonal().normalized()); b = t.cross(a)
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    vs.append(tuple(pts[0])); c0 = len(vs) - 1
    for k in range(seg): fs.append((c0, (k + 1) % seg, k))
    vs.append(tuple(pts[-1])); c1 = len(vs) - 1; base = (n - 1) * seg
    for k in range(seg): fs.append((c1, base + k, base + (k + 1) % seg))
    return obj_from(name, vs, fs, [m], smooth=True)

def smooth_obj(o, levels=1):
    mod = o.modifiers.new('sub', 'SUBSURF'); mod.levels = levels; mod.render_levels = levels
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name); bpy.ops.object.shade_smooth()
    return o

# ----- bowl of soup: glazed stoneware with a foot ring and a rolled rim
x = 1.5
bowl = item('Item_bowl', x)
M['Bowl'] = mat('BowlClay', 0xB86A4E, .5)
BOWL_PROF = [(.040, .0), (.046, .0), (.050, .004), (.048, .009), (.056, .013), (.070, .023), (.085, .038), (.097, .055), (.104, .068),
             (.108, .074), (.106, .080), (.100, .082), (.096, .077),
             (.094, .068), (.087, .052), (.074, .035), (.057, .022), (.035, .015), (.012, .013)]
RIM_AT = 9
put(lathe('BowlBody', BOWL_PROF, [M['Bowl'], M['Glaze']], mat_of=lambda i: 0 if i < RIM_AT else 1, x0=x, bottom=0.0, top=.013), bowl)
soup = disc('SoupTop', .088, .058, M['Soup'], x0=x, rings=7)
put(soup, bowl)
# what's floating in it: carrot coins, potato cubes, a few herbs
for i, (dx, dy, kind) in enumerate([(.03, .02, 'c'), (-.035, .015, 'c'), (.005, -.04, 'c'), (-.012, .035, 'p'), (.04, -.02, 'p'), (-.04, -.025, 'p')]):
    if kind == 'c':
        o = cone('Chunk%d' % i, .012, .012, .005, (x + dx, dy, .061), M['Carrot'], verts=16)
    else:
        o = box('Chunk%d' % i, (.014, .014, .012), (x + dx, dy, .061), M['Potato'], rot=(0, 0, i * .7), bevel=.003)
    put(o, soup)
for i in range(7):
    a = i * 2.4; rr = .02 + (i % 3) * .018
    put(ico('Herb%d' % i, .0045, (x + math.cos(a) * rr, math.sin(a) * rr, .0595), M['Leaf'], scale=(1.4, 1, .35), sub=1), soup)
# a spoon resting in the bowl: its bowl dipped under the soup, the handle rising out and lying over the rim
spoon = empty('Spoon', (x + .02, .0, .05), bowl)
ctrl = [(x - .006, -.004, .044), (x + .02, .002, .05), (x + .05, .009, .062), (x + .08, .016, .077), (x + .101, .021, .0855), (x + .12, .026, .089), (x + .145, .032, .091)]
def catmull(pts, n):
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = [Vector(pts[max(0, min(len(pts) - 1, j))]) for j in (i - 1, i, i + 1, i + 2)]
        for k in range(n):
            t = k / n; t2, t3 = t * t, t * t * t
            out.append(tuple(.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)))
    out.append(pts[-1]); return out
put(tube_c('SpoonHandle', catmull(ctrl, 6), .0042, M['Steel'], seg=12, up=(0, 0, 1)), spoon)
sb = ico('SpoonBowl', .021, (x - .018, -.008, .041), M['Steel'], scale=(1.3, .9, .35), sub=3); sb.rotation_euler = (0, .25, .25)
select_only(sb); bpy.ops.object.shade_smooth(); put(sb, spoon)
put(ico('SpoonTip', .0075, (x + .147, .0325, .0915), M['Steel'], scale=(1.6, 1.1, .45), sub=2), spoon)

# ----- mug of cocoa: a bellied glazed mug, cream inside, a curved handle, marshmallows afloat
x = 2.0
mug = item('Item_mug', x)
M['Mug'] = mat('MugRed', 0xA94438, .4)
MUG_PROF = [(.036, .0), (.041, .001), (.043, .004), (.044, .010), (.047, .030), (.048, .055), (.047, .080), (.046, .095), (.047, .100),
            (.046, .104), (.043, .105), (.041, .102),
            (.041, .090), (.042, .060), (.041, .030), (.036, .012), (.020, .009), (.005, .009)]
put(lathe('MugBody', MUG_PROF, [M['Mug'], M['Glaze']], mat_of=lambda i: 0 if i < 10 else 1, x0=x, bottom=0.0, top=.009), mug)
hp = []
for i in range(21):
    t = i / 20; a = math.pi / 2 - t * math.pi
    hp.append((x + .044 + math.cos(a) * .03, 0, .058 + math.sin(a) * .028))
put(tube_c('MugHandle', hp, .0075, M['Mug'], seg=14, up=(0, 1, 0)), mug)
cocoa = disc('CocoaTop', .0405, .092, M['Cocoa'], x0=x, rings=6)
put(cocoa, mug)
for i, (dx, dy, rz) in enumerate([(-.013, .009, 0), (.014, -.004, .7), (.0, -.018, 1.3)]):
    mm = box('Mallow%d' % i, (.017, .017, .013), (x + dx, dy, .096), M['Mallow'], rot=(.2, .1 * i, rz), bevel=.0045)
    select_only(mm); bpy.ops.object.shade_smooth(); put(mm, cocoa)

# ----- wicker basket
x = 2.5
bk = item('Item_basket', x)
# a woven basket: upright stakes, weavers stacked in alternating tones, a braided rim, a wrapped arched handle
put(cone('BasketBase', .118, .118, .014, (x, 0, .007), M['WickerD'], verts=20), bk)
rows = 10
for k in range(rows):
    z = .016 + k * .0122; r = .12 + (.158 - .12) * (z / .135)
    w = torus('Weave', r, .0068, (x, 0, z), M['Wicker' if k % 2 else 'WickerD'], seg=28, ring=5)
    w.scale = (1, 1, .9); put(w, bk)
for s_ in range(18):
    a = s_ / 18 * 2 * math.pi
    p0 = Vector((x + math.cos(a) * .121, math.sin(a) * .121, .008)); p1 = Vector((x + math.cos(a) * .161, math.sin(a) * .161, .14))
    d = p1 - p0; st = cone('Stake', .0042, .0036, d.length, tuple((p0 + p1) / 2), M['WickerD'], verts=5)
    st.rotation_mode = 'QUATERNION'; st.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized()); put(st, bk)
def tube(name, pts, r, m, seg=8):
    """A smooth round tube along a polyline of 3D points."""
    vs, fs = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.orthogonal().normalized(); b = t.cross(a)
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    return obj_from(name, vs, fs, [m], smooth=True)
# rim: two strands twisted around each other like a rope
for strand in (0, 1):
    pts = []
    for i in range(241):
        a = i / 240 * 2 * math.pi; tw = a * 22 + strand * math.pi
        rr = .162 + math.cos(tw) * .0055
        pts.append((x + math.cos(a) * rr, math.sin(a) * rr, .143 + math.sin(tw) * .0055))
    put(tube('RimStrand', pts, .0062, M['Wicker' if strand else 'WickerD'], seg=7), bk)
# handle: a bent cane with a cane strip spiralled tightly around it
core = [(x + math.cos(i / 40 * math.pi) * .152, 0, .145 + math.sin(i / 40 * math.pi) * .16) for i in range(41)]
put(tube('HandleCore', core, .0085, M['WickerD'], seg=10), bk)
wrap = []
for i in range(401):
    u = i / 400; a = u * math.pi; c = Vector((x + math.cos(a) * .152, 0, .145 + math.sin(a) * .16))
    tng = Vector((-math.sin(a) * .152, 0, math.cos(a) * .16)).normalized(); side = Vector((0, 1, 0)); up = tng.cross(side)
    tw = u * 2 * math.pi * 30
    wrap.append(tuple(c + (side * math.cos(tw) + up * math.sin(tw)) * .0105))
put(tube('HandleWrap', wrap, .0032, M['Wicker'], seg=5), bk)
# a soft gingham cloth tucked in, sagging in the middle with one corner flopped over the rim
gx, gy = 14, 12
cv, cf, cm = [], [], []
for j in range(gy + 1):
    for i in range(gx + 1):
        u, v = i / gx, j / gy
        px, py = -.12 + u * .27, -.1 + v * .2
        pz = .126 - .02 * math.sin(u * math.pi) * math.sin(v * math.pi) + .004 * math.sin(u * 17 + v * 11)
        over = math.hypot(px, py) - .155
        if over > 0: d = over; px, py = px - d * .7 * px / (math.hypot(px, py)), py - d * .7 * py / (math.hypot(px, py)); pz = .146 - d * 1.4
        cv.append((x + px, py, pz))
for j in range(gy):
    for i in range(gx):
        a0 = j * (gx + 1) + i
        quad = (a0, a0 + 1, a0 + gx + 2, a0 + gx + 1)
        cf.append(quad); cm.append(((i // 2) + (j // 2)) % 2)
        cf.append(tuple(reversed(quad))); cm.append(((i // 2) + (j // 2)) % 2)
put(obj_from('BasketCloth', cv, cf, [M['Cloth'], M['ClothW']], face_mat=lambda f: cm[f]), bk)

# ----- slatted wooden crate for the pantry (open top), 0.3 wide (z), 0.26 deep (x), 0.12 tall
cr = item('Item_crate', 4.6)
M['CrateWood'] = mat('CrateWood', 0xB88B5A, .8); M['CrateDark'] = mat('CrateDark', 0x8A6038, .8)
X0 = 4.6
put(box('CrateFloor', (.24, .28, .012), (X0, 0, .006), M['CrateDark'], bevel=.003), cr)
for k in range(2):
    z = .03 + k * .055
    for sy in (-1, 1): put(box('SlatLong', (.26, .012, .04), (X0, sy * .144, z), M['CrateWood'], bevel=.004), cr)
    for sx in (-1, 1): put(box('SlatEnd', (.012, .3, .04), (X0 + sx * .124, 0, z), M['CrateWood'], bevel=.004), cr)
for sx in (-1, 1):
    for sy in (-1, 1): put(box('Post', (.02, .02, .118), (X0 + sx * .122, sy * .142, .059), M['CrateDark'], bevel=.004), cr)

# ----- ingredients: each one modelled properly, same footprint as before so the pantry shelves still fit
from mathutils import noise as _noise
for k, c, r in [('PotatoSpeck', 0x9A6E40, .9), ('PotatoLight', 0xCFA06A, .85), ('CarrotRing', 0xC9661F, .7), ('CarrotTip', 0xB85A1C, .7),
                ('OnionSkin', 0xE6B66A, .75), ('OnionRoot', 0xE8D8B8, .9), ('OnionNeck', 0x8C5A2C, .9), ('TurnipBlush', 0xB07AA8, .6),
                ('Gill', 0xD9C29A, .9), ('GillD', 0xB89A70, .9), ('CapRim', 0xC89566, .5), ('Kernel', 0xF2CD52, .35), ('KernelD', 0xDDB13C, .4),
                ('HuskD', 0x8FA866, .8), ('HuskL', 0xC9D69A, .8), ('HoneyD', 0xB8740F, .15), ('Crock', 0xE9E1D2, .35), ('CrockD', 0xC9BFAE, .4),
                ('MilkTop', 0xFBF8F2, .3), ('OatFlake', 0xE6D3A6, .9), ('BarleyGrain', 0xD2AD5E, .7), ('TinGold', 0xC9A04A, .3), ('TinRed', 0x9C3B2E, .35)]:
    M[k] = mat(k, c, r)
def jitter(o, amp, freq, seed=0.0):
    """Nudge every vertex along its normal by smooth noise: lumps, wrinkles, the not-quite-round of real food."""
    me = o.data
    for v in me.vertices:
        n = _noise.noise(v.co * freq + Vector((seed, seed * 1.7, seed * .3)))
        v.co += v.normal * n * amp
    me.update(); return o
def joined(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = bpy.context.active_object; o.name = name; return o
def thick(o, t):
    mod = o.modifiers.new('sol', 'SOLIDIFY'); mod.thickness = t; mod.offset = 0
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name); return o
def ing(name, x, build):
    r = item(name, x); build(r, x); return r
def potato(r, x):
    o = blob('PotatoBody', [{'co': (x, 0, .035), 'r': .04, 'size': (1.35, 1, .85)}, {'co': (x + .024, .008, .04), 'r': .026}, {'co': (x - .026, -.006, .033), 'r': .024}], M['Potato'], res=.0055, ratio=.7)
    jitter(o, .0035, 38, 1.3); select_only(o); bpy.ops.object.shade_smooth()
    paint(o, [(M['PotatoSpeck'], lambda c, n: _noise.noise(c * 160) > .42), (M['PotatoLight'], lambda c, n: n.z > .75 and _noise.noise(c * 90 + Vector((3, 3, 3))) > .1)]); put(o, r)
    for i, (dx, dy) in enumerate([(.032, .018), (-.018, -.026), (.004, .03), (-.04, .01), (.02, -.02)]):   # eyes: little dark dimples sat on the skin
        p = surf(o, (x + dx, dy, .2), (0, 0, -1)); e = ico('PEye%d' % i, .0042, tuple(p), M['Eye'], scale=(1.3, 1, .35), sub=1); e.location.z -= .001; put(e, r)
def carrot(r, x):
    L_ = .17
    prof = [(.0005, 0), (.012, .001), (.021, .006), (.024, .016)]
    for k in range(1, 23):
        z = .016 + k / 22 * (L_ - .016); t = (z - .016) / (L_ - .016)
        prof.append((max(.0012, .024 * (1 - t) ** .85 + .0011 * math.sin(z * 260)), z))   # tapering, with the little growth ridges
    prof.append((.0005, L_ + .002))
    o = lathe('CarrotRoot', prof, [M['Carrot'], M['CarrotRing']], mat_of=lambda i: 1 if i % 5 == 3 else 0, seg=14)
    o.data.transform(__import__('mathutils').Matrix.Rotation(math.pi / 2, 4, 'Y')); o.location = (x - .085, 0, .024)
    for v in o.data.vertices: v.co.y += .006 * math.sin(v.co.x / L_ * math.pi); v.co.z -= .004 * math.sin(v.co.x / L_ * math.pi)   # a gentle bend
    jitter(o, .0012, 70, 2.1); put(o, r)
    for i, (yy, up) in enumerate([(-.014, .05), (0, .07), (.014, .055), (.006, .035)]):   # fronds: stems with feathery leaflets
        pts = [(x - .088, yy * .3, .03), (x - .11, yy * .8, .03 + up * .4), (x - .135, yy * 1.3, .03 + up * .75), (x - .155, yy * 1.6, .03 + up)]
        put(tube_c('CarrotStem%d' % i, catmull(pts, 4), .0022, M['LeafD'], seg=6), r)
        for j in range(5):
            t = .35 + j * .15; a, b = Vector(pts[1]), Vector(pts[3]); p = a.lerp(b, t)
            for s in (-1, 1):
                lf = ico('CarrotLeaf', .007, (p.x - .002, p.y + s * .006, p.z), M['Leaf' if (i + j) % 2 else 'LeafD'], scale=(1.4, .55, .25), sub=1, rot=(s * .6, .3, s * .5)); put(lf, r)
def onion(r, x):
    prof = [(.0005, .0), (.01, .002), (.026, .009), (.039, .022), (.046, .038), (.045, .052), (.039, .066), (.028, .079), (.017, .089), (.009, .098), (.006, .108), (.0005, .112)]
    o = lathe('OnionBody', prof, [M['Onion']], seg=28, x0=x); jitter(o, .0012, 55, 4.2)
    paint(o, [(M['OnionNeck'], lambda c, n: c.z > .094), (M['OnionD'], lambda c, n: int((math.atan2(c.y, c.x - x) + 7) * 28 / (2 * math.pi)) % 4 == 0),
              (M['OnionSkin'], lambda c, n: n.z > .55 and _noise.noise(c * 120) > 0)]); put(o, r)
    tip = [(x + .002 * math.cos(i * .9), .002 * math.sin(i * .9), .108 + i * .005) for i in range(7)]   # the dry papery neck, twisted
    put(tube_c('OnionTip', tip, .0035, M['OnionNeck'], seg=6), r)
    for i in range(9):   # a tuft of roots
        a = i / 9 * 2 * math.pi; pts = [(x + math.cos(a) * .003, math.sin(a) * .003, .003), (x + math.cos(a) * .01, math.sin(a) * .01, .0), (x + math.cos(a + .4) * .016, math.sin(a + .4) * .016, .001)]
        put(tube_c('OnionRoot%d' % i, pts, .0011, M['OnionRoot'], seg=4), r)
def turnip(r, x):
    prof = [(.0005, .004), (.007, .007), (.021, .016), (.038, .03), (.046, .045), (.044, .062), (.035, .077), (.02, .088), (.008, .093), (.0005, .094)]
    o = lathe('TurnipBody', prof, [M['TurnipW']], seg=26, x0=x); jitter(o, .001, 50, 5.5)
    paint(o, [(M['TurnipP'], lambda c, n: c.z > .062 + .004 * math.sin(math.atan2(c.y, c.x - x) * 5))]); put(o, r)
    put(tube_c('TurnipTail', catmull([(x, 0, .006), (x + .012, .003, .002), (x + .03, .008, .0015), (x + .05, .006, .002)], 4), .0016, M['TurnipW'], seg=5), r)
    for i in range(4):   # leaf stalks with broad ruffled leaves
        a = i / 4 * 2 * math.pi + .4; dx, dy = math.cos(a), math.sin(a)
        pts = [(x + dx * .004, dy * .004, .092), (x + dx * .012, dy * .012, .115), (x + dx * .022, dy * .022, .135)]
        put(tube_c('TurnipStalk%d' % i, catmull(pts, 4), .0028, M['TurnipP'] if i % 2 else M['LeafD'], seg=6), r)
        lf = ico('TurnipLeaf%d' % i, .03, (x + dx * .045, dy * .045, .16), M['LeafD' if i % 2 else 'Leaf'], scale=(1.5, .55, .12), sub=2)
        lf.rotation_euler = (0, -.55, a); jitter(lf, .003, 120, i); put(lf, r)
def mushroom(r, x):
    put(lathe('MushStem', [(.0005, 0), (.015, 0), (.018, .004), (.016, .014), (.0135, .03), (.0125, .044), (.0005, .046)], [M['Stem']], seg=16, x0=x), r)
    put(torus('MushSkirt', .0135, .002, (x, 0, .036), M['Stem'], seg=16, ring=4), r)
    cap = [(.0005, .042), (.012, .0425), (.026, .044), (.036, .046), (.0395, .049), (.0395, .054), (.036, .063), (.028, .072), (.017, .078), (.006, .0805), (.0005, .081)]
    o = lathe('MushCap', cap, [M['Gill'], M['CapRim'], M['Cap']], mat_of=lambda i: 0 if i < 3 else 1 if i < 5 else 2, seg=30, x0=x); jitter(o, .0012, 60, 6.1); put(o, r)
    for i in range(22):   # gills under the cap
        a = i / 22 * 2 * math.pi; put(box('MushGill', (.022, .0012, .003), (x + math.cos(a) * .025, math.sin(a) * .025, .0432), M['GillD'], rot=(0, 0, a)), r)
def corn(r, x):
    core = lathe('CobCore', [(.0005, 0), (.016, .004), (.021, .03), (.022, .1), (.019, .15), (.012, .17), (.0005, .175)], [M['KernelD']], seg=14)
    ks = [core]
    for j in range(14):
        z = .012 + j * .0115; rr = .021 if j < 11 else .021 - (j - 10) * .0025
        for k in range(12):
            a = (k + (j % 2) * .5) / 12 * 2 * math.pi
            kn = ico('Kernel', .0062, (math.cos(a) * rr, math.sin(a) * rr, z), M['Kernel' if (j + k) % 3 else 'KernelD'], scale=(.75, 1.05, 1.0), sub=1, rot=(0, 0, a))
            ks.append(kn)
    cob = joined(ks, 'Cob'); cob.data.transform(__import__('mathutils').Matrix.Rotation(math.pi / 2, 4, 'Y')); cob.location = (x - .07, 0, .028); put(cob, r)
    for s, (ang, tone) in enumerate([(-1.0, 'Husk'), (.15, 'HuskL'), (1.1, 'HuskD')]):   # three husk leaves peeled back from the stem end
        vs, fs = [], []
        nu, nv = 10, 5
        for i in range(nu + 1):
            u = i / nu
            for j in range(nv + 1):
                v = (j / nv - .5) * 2; w = .022 * (1 - u * .85) * (1 - .3 * u)
                ca, sa = math.cos(ang + v * .5), math.sin(ang + v * .5)
                px = x - .07 - u * .07; rad_ = .022 + u * .016 + .004 * math.sin(u * 3)
                vs.append((px, ca * rad_ + 0 * w, .028 + sa * rad_ + u * u * .02))
        for i in range(nu):
            for j in range(nv):
                a0 = i * (nv + 1) + j; q = (a0, a0 + nv + 1, a0 + nv + 2, a0 + 1); fs.append(q)
        hk = obj_from('Husk%d' % s, vs, fs, [M[tone]], smooth=True); jitter(hk, .0015, 90, s); thick(hk, .0016); put(hk, r)
    put(cone('CornStem', .009, .007, .02, (x - .08, 0, .028), M['HuskD'], verts=8, rot=(0, math.pi / 2, 0)), r)
def jar(r, x, fill, name):
    prof = [(.0005, 0), (.031, 0), (.0365, .003), (.0385, .012), (.0392, .055), (.037, .066), (.032, .073), (.029, .078), (.0295, .084), (.031, .086), (.031, .09), (.0005, .09)]
    put(lathe(name + 'Jar', prof, [fill, M['Glass']], mat_of=lambda i: 0 if i < 6 else 1, seg=28, x0=x), r)
    for i, (a, h) in enumerate([(-.6, .018), (1.9, .012), (3.6, .022)]):   # a few honey drips down the shoulder
        put(ico(name + 'Drip%d' % i, .0045, (x + math.cos(a) * .0385, math.sin(a) * .0385, .064 - h), fill, scale=(.8, .8, 1.8), sub=2), r)
    # the gingham cover, draped over the lid and tied with twine
    gx = 18; cv, cf, cm = [], [], []
    for j in range(gx + 1):
        for i in range(gx + 1):
            u, v = (i / gx - .5) * 2, (j / gx - .5) * 2; rr = math.hypot(u, v) * .058
            a = math.atan2(v, u); z = .093 if rr < .031 else max(.07 + .004 * math.sin(a * 6), .093 - (rr - .031) * 1.4 - .004 * math.sin(a * 6) ** 2)   # a short skirt, honey showing beneath
            k = min(1, .031 / max(rr, 1e-6)) if rr > .031 else 1
            px, py = math.cos(a) * rr, math.sin(a) * rr
            if rr > .031: px, py = math.cos(a) * (.031 + (rr - .031) * .35 + .004), math.sin(a) * (.031 + (rr - .031) * .35 + .004)
            cv.append((x + px, py, z))
    for j in range(gx):
        for i in range(gx):
            a0 = j * (gx + 1) + i; q = (a0, a0 + 1, a0 + gx + 2, a0 + gx + 1); cf.append(q); cm.append(((i // 3) + (j // 3)) % 2)
    put(thick(obj_from(name + 'Cloth', cv, cf, [M['Cloth'], M['ClothW']], face_mat=lambda f: cm[f], smooth=True), .0018), r)
    put(torus(name + 'Twine', .0335, .0022, (x, 0, .083), M['Twine'], seg=24, ring=4), r)
    for s in (-1, 1): put(torus(name + 'Bow', .006, .0016, (x + s * .007, -.034, .085), M['Twine'], rot=(math.pi / 2, s * .5, 0), seg=10, ring=3), r)
    # a curved paper label on the front
    vs, fs = [], []
    for i in range(9):
        a = -math.pi / 2 - .42 + i / 8 * .84
        for zz in (.028, .05): vs.append((x + math.cos(a) * .0398, math.sin(a) * .0398, zz))
    for i in range(8): fs.append((i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1))
    put(obj_from(name + 'Label', vs, fs, [M['Label']], smooth=True), r)
def jug(r, x, body_m, scale, name):
    s_ = scale
    prof = [(.0005, 0), (.04, 0), (.045, .004), (.05, .02), (.054, .05), (.053, .08), (.046, .104), (.036, .12), (.029, .132), (.029, .145), (.033, .152), (.031, .156), (.027, .152), (.0005, .15)]
    prof = [(a * s_, b * s_) for a, b in prof]
    o = lathe(name + 'Body', prof, [M['Crock'], M['Blue'], M['CrockD']], mat_of=lambda i: 1 if i in (4, 5) else 2 if i < 2 else 0, seg=30, x0=x)
    for v in o.data.vertices:   # pinch a pouring lip on the front
        dx = v.co.x - x
        if v.co.z > .138 * s_ and dx < 0: v.co.x -= .012 * s_ * max(0, -dx / (.033 * s_)) ** 3
    o.data.update(); put(o, r)
    put(disc(name + 'Top', .027 * s_, .149 * s_, body_m if name == 'Cream' else M['MilkTop'], x0=x, rings=3, seg=24), r)
    hp = [(x + .03 * s_, 0, .132 * s_), (x + .062 * s_, 0, .128 * s_), (x + .072 * s_, 0, .095 * s_), (x + .062 * s_, 0, .06 * s_), (x + .05 * s_, 0, .05 * s_)]
    put(tube_c(name + 'Handle', catmull(hp, 5), .0065 * s_, M['Crock'], seg=10), r)
def sack(r, x, m, name):
    o = blob(name + 'Body', [{'co': (x, 0, .07), 'r': .075, 'size': (1, .85, 1.0)}, {'co': (x, 0, .03), 'r': .08, 'size': (1.05, .9, .6)}, {'co': (x, 0, .135), 'r': .03}], m, res=.009, ratio=.75)
    jitter(o, .004, 45, 7.7); select_only(o); bpy.ops.object.shade_smooth(); put(o, r)
    rope = [(x + math.cos(i / 24 * 2 * math.pi) * (.029 + .002 * math.sin(i * 1.7)), math.sin(i / 24 * 2 * math.pi) * .029, .135 + .003 * math.sin(i * 2.3)) for i in range(25)]
    put(tube_c(name + 'Tie', rope, .0045, M['Rope'], seg=6), r)
    for s in (-1, 1): put(tube_c(name + 'Tail', catmull([(x + s * .012, -.028, .134), (x + s * .02, -.04, .115), (x + s * .016, -.044, .09)], 4), .0035, M['Rope'], seg=5), r)
    top = cone(name + 'Top', .03, .05, .042, (x, 0, .16), m, verts=24)
    for v in top.data.vertices:
        if v.co.z > 0: a = math.atan2(v.co.y, v.co.x); k = 1 + .22 * math.sin(a * 7); v.co.x *= k; v.co.y *= k; v.co.z += .006 * math.cos(a * 7)
    top.data.update(); jitter(top, .003, 70, 3.3); select_only(top); bpy.ops.object.shade_smooth(); put(top, r)
    put(box(name + 'Patch', (.06, .008, .045), (x, -.066, .07), M['Label'], rot=(.08, 0, 0), bevel=.002), r)
    grain = M['OatFlake'] if name == 'Oats' else M['BarleyGrain']
    for i in range(11):   # a few grains spilled at the foot
        a = -1.9 + i * .33; d = .072 + (i % 3) * .009
        put(ico(name + 'Grain', .0045, (x + math.cos(a) * d, math.sin(a) * d * .9, .003), grain, scale=(1.4, .9, .45) if name == 'Oats' else (1.7, .7, .7), sub=1, rot=(0, 0, a * 2.3)), r)
def tin(r, x):
    put(lathe('TinBody', [(.0005, 0), (.04, 0), (.042, .003), (.042, .011), (.0438, .0135), (.042, .016), (.042, .084), (.0438, .0865), (.042, .089), (.042, .096), (.0005, .096)],
              [M['TinRed'], M['TinGold'], M['Label']], mat_of=lambda i: 1 if i in (3, 4, 7, 8) else 2 if i == 5 else 0, seg=30, x0=x), r)
    put(lathe('TinLid', [(.0005, .094), (.0442, .094), (.0452, .097), (.0452, .106), (.043, .109), (.0005, .109)], [M['TinGold']], seg=30, x0=x), r)
    put(ico('TinKnob', .008, (x, 0, .11), M['TinGold'], scale=(1, 1, .5), sub=2), r)
builders = [('Ing_potato', potato), ('Ing_carrot', carrot), ('Ing_onion', onion), ('Ing_turnip', turnip), ('Ing_mushroom', mushroom), ('Ing_corn', corn),
            ('Ing_honey', lambda r, x: jar(r, x, M['Honey'], 'Honey')), ('Ing_milk', lambda r, x: jug(r, x, M['Milk'], 1.0, 'Milk')),
            ('Ing_cream', lambda r, x: jug(r, x, M['Cream'], .75, 'Cream')), ('Ing_oats', lambda r, x: sack(r, x, M['Burlap'], 'Oats')),
            ('Ing_barley', lambda r, x: sack(r, x, M['BurlapD'], 'Barley')), ('Ing_cocoa', tin)]
for i, (name, fn) in enumerate(builders):
    rt = ing(name, 3.0 + i * .3, fn)
    bpy.context.view_layer.update()   # sit every ingredient exactly on its base, so nothing sinks into a shelf or hovers over it
    lo = min((c.matrix_world @ v.co).z for c in rt.children_recursive if c.type == 'MESH' for v in c.data.vertices)
    for c in rt.children: c.location.z -= lo

# ----- hurricane lantern: enamelled tank, glass globe inside wire guards, vented cap, bail handle, a wick flame
for k, c, r in [('LanternTin', 0x9C2F26, .45), ('LanternBlack', 0x1F1A18, .5), ('Brass', 0xC9A04A, .3), ('LanternGlass', 0xFFE9B8, .1), ('LanternFlame', 0xFFC060, .2), ('Wax', 0xF2E2C0, .6)]:
    M[k] = mat(k, c, r)
x = 9.0
ln = item('Item_lantern', x)
tank = [(.0005, 0), (.05, 0), (.058, .006), (.062, .02), (.06, .038), (.052, .05), (.04, .056), (.032, .058), (.0005, .058)]
put(lathe('LanternTank', tank, [M['LanternTin']], x0=x, seg=40), ln)
put(lathe('LanternBurner', [(.0005, .058), (.03, .058), (.031, .07), (.024, .076), (.0005, .076)], [M['Brass']], x0=x, seg=32), ln)
glob = [(.024, .074), (.034, .085), (.048, .105), (.056, .13), (.055, .155), (.046, .18), (.034, .198), (.026, .21)]
put(lathe('LanternGlobe', glob, [M['LanternGlass']], x0=x, seg=40), ln)
put(cone('LanternWick', .0035, .0035, .012, (x, 0, .08), M['LanternBlack'], verts=8), ln)
fl = lathe('LanternFlameMesh', [(.0005, .085), (.007, .092), (.009, .102), (.006, .114), (.0005, .126)], [M['LanternFlame']], x0=x, seg=16)
put(fl, ln)
# wire guards: four bowed uprights and two rings
for k in range(4):
    a = k / 4 * 2 * math.pi + math.pi / 4
    pts = [(x + math.cos(a) * (.04 + .025 * math.sin(t / 10 * math.pi)), math.sin(a) * (.04 + .025 * math.sin(t / 10 * math.pi)), .072 + t * .0138) for t in range(11)]
    put(tube_c('LanternGuard%d' % k, pts, .0018, M['LanternBlack'], seg=6), ln)
for z, r in ((.105, .055), (.16, .06)):
    put(torus('LanternRing', r, .0018, (x, 0, z), M['LanternBlack'], seg=40, ring=6), ln)
cap = [(.0005, .205), (.03, .205), (.048, .212), (.05, .218), (.036, .232), (.02, .24), (.018, .252), (.0005, .252)]
put(lathe('LanternCap', cap, [M['LanternTin']], x0=x, seg=40), ln)
for k in range(8):   # little vent holes in the cap
    a = k / 8 * 2 * math.pi
    put(ico('LanternVent', .0035, (x + math.cos(a) * .043, math.sin(a) * .043, .217), M['LanternBlack'], scale=(1, 1, .5), sub=1), ln)
# side tubes from tank to cap (classic hurricane frame)
for s in (1, -1):
    pts = [(x + s * .062, 0, .03), (x + s * .07, 0, .06), (x + s * .074, 0, .15), (x + s * .06, 0, .2), (x + s * .045, 0, .214)]
    put(tube_c('LanternTube', pts, .004, M['LanternTin'], seg=8), ln)
# bail handle
hp = [(x + math.cos(a) * .07, 0, .2 + math.sin(a) * .09) for a in [k / 20 * math.pi for k in range(21)]]
put(tube_c('LanternBail', hp, .0028, M['LanternBlack'], seg=8, up=(0, 1, 0)), ln)

# ----- brass candlestick with a dripping beeswax candle
x = 9.5
cs = item('Item_candle', x)
dish = [(.0005, 0), (.06, 0), (.066, .004), (.068, .012), (.062, .013), (.054, .007), (.02, .008), (.018, .02), (.024, .028), (.022, .042), (.016, .046), (.0005, .046)]
put(lathe('CandleDish', dish, [M['Brass']], x0=x, seg=40), cs)
put(tube_c('CandleRing', [(x + .06 + math.cos(a) * .018, 0, .01 + math.sin(a) * .018) for a in [k / 16 * 2 * math.pi - math.pi / 2 for k in range(17)]], .0035, M['Brass'], seg=8, up=(0, 1, 0)), cs)
wax = [(.0005, .044), (.017, .044), (.017, .16), (.015, .166), (.012, .163), (.008, .162), (.0005, .162)]
put(lathe('CandleWax', wax, [M['Wax']], x0=x, seg=32), cs)
for k, (a, L) in enumerate([(.3, .03), (2.1, .05), (3.9, .022), (5.0, .04)]):   # wax drips down the side
    d = ico('CandleDrip%d' % k, .0045, (x + math.cos(a) * .0175, math.sin(a) * .0175, .162 - L / 2), M['Wax'], scale=(1, 1, L / .009), sub=2)
    select_only(d); bpy.ops.object.shade_smooth(); put(d, cs)
put(cone('CandleWick', .0012, .001, .012, (x, 0, .168), M['LanternBlack'], verts=6), cs)

# ----- snow shovel: an old, well-loved steel pusher shovel. A scooped blade painted barn red, with two pressed stiffening
#       ribs, folded side walls, a rolled top edge and a bare-steel wear band along the front where the paint has scraped
#       off. A riveted strap plate on the back carries a tapered socket; the ash shaft has a twine-wrapped grip where the
#       low hand goes, a steel yoke splitting it into a proper D-grip, and a leather hanging loop. A little snow is still
#       packed into the corners of the scoop. Origin at the blade's front edge, scoop face toward -Y, handle up +Z.
x = 10.0
sv = item('Item_shovel', x)
M['ShovelPaint'] = mat('ShovelPaint', 0xB2473B, .45); M['ShovelDark'] = mat('ShovelDark', 0x7E2E27, .5)
M['ShovelWorn'] = mat('ShovelWorn', 0xA9AFB4, .3); M['Ash'] = mat('Ash', 0xC79A64, .6); M['AshDark'] = mat('AshDark', 0x9A6E43, .65)
M['ShovelTwine'] = mat('ShovelTwine', 0xCDB389, .9); M['ShovelSnow'] = mat('ShovelSnow', 0xEEF3FA, .95)
W, HB, NXs, NZs = .3, .34, 18, 14
def scoop_y(u, z):   # u in [-1, 1] across the blade; the middle is pushed back so the face is a shallow scoop
    return .035 * (1 - u * u) + .045 * (z / HB) ** 2
def half_w(z):       # the blade narrows a touch and its top corners round off
    t = z / HB; c = max(0.0, (t - .82) / .18)
    return W / 2 * (1 - .04 * t) - .028 * (1 - math.sqrt(max(0.0, 1 - c * c)))
RIB_U = (-.42, .42)
def rib(u, z):       # two pressed ribs, raised toward the face, fading out at both ends
    t = z / HB; along = max(0.0, min(1.0, (t - .12) / .1, (.86 - t) / .1))
    return sum(.011 * math.exp(-((u - r) / .05) ** 2) for r in RIB_U) * along
FACE = .0068   # the blade's solidify grows toward the face (-Y): anything on the face sits this far forward
vs, fs = [], []
for j in range(NZs + 1):
    z = j / NZs * HB; hw = half_w(z); wall = .062 * (1 - .7 * z / HB)
    row = [(x - hw - .004, -wall + scoop_y(-1, z), z)]                        # left wall, folded forward
    for i in range(NXs + 1):
        u = -1 + 2 * i / NXs; row.append((x + u * hw, scoop_y(u, z) - rib(u, z), z))
    row.append((x + hw + .004, -wall + scoop_y(1, z), z))                     # right wall
    vs += row
RW = NXs + 3
for j in range(NZs):
    for i in range(RW - 1):
        a = j * RW + i; fs.append((a, a + 1, a + 1 + RW, a + RW))
blade = obj_from('ShovelBlade', vs, fs, [M['ShovelPaint']], smooth=True)
sm = blade.modifiers.new('solid', 'SOLIDIFY'); sm.thickness = .006; sm.offset = 1
select_only(blade); bpy.ops.object.modifier_apply(modifier=sm.name); put(blade, sv)
# the wear band: bare steel showing through along the front of the face, its top edge ragged where the paint chipped
wb_v, wb_f, NW = [], [], 40
for i in range(NW + 1):
    u = -1 + 2 * i / NW; hw = half_w(0)
    top = .022 + .005 * math.sin(i * .9) + .003 * math.sin(i * 2.3 + 1) + .01 * max(0.0, abs(u) - .7) / .3   # scraped higher at the corners
    for z in (.0, top):
        wb_v.append((x + u * hw * .985, scoop_y(u, z) - rib(u, z) - FACE - .0006, z))
for i in range(NW):
    a = i * 2; wb_f.append((a, a + 2, a + 3, a + 1))
put(obj_from('ShovelWear', wb_v, wb_f, [M['ShovelWorn']], smooth=True), sv)
# rolled top edge, following the rounded corners, and a steel wear strip under the front edge
lip = []
for i in range(17):
    u = -1 + 2 * i / 16; z = HB - .004 - .02 * abs(u) ** 6
    lip.append((x + u * half_w(z) * .99, scoop_y(u, z) + .004, z + .004))
put(tube_c('ShovelLip', lip, .0075, M['ShovelDark'], seg=8), sv)
edge = [(x + (-1 + 2 * i / 12) * half_w(0) * .99, scoop_y(-1 + 2 * i / 12, 0) + .002, .004) for i in range(13)]
put(tube_c('ShovelEdge', edge, .0055, M['Edge'], seg=6), sv)
# the strap plate: a tapered steel tongue riveted down the back of the blade, carrying the socket
back = lambda u, z: scoop_y(u, z) + .0075
sp_v, sp_f, NSP = [], [], 10
for j in range(NSP + 1):
    z = HB * (.18 + .82 * j / NSP); hw = .045 - .022 * (j / NSP)
    for u in (-hw, -hw * .5, 0, hw * .5, hw):
        uu = u / (W / 2); sp_v.append((x + u, back(uu, z) + .0035 * (1 - (2 * u / max(hw, 1e-6)) ** 2 * .3), z))
for j in range(NSP):
    for i in range(4):
        a = j * 5 + i; sp_f.append((a, a + 5, a + 6, a + 1))
strap = obj_from('ShovelStrap', sp_v, sp_f, [M['Iron']], smooth=True)
sm = strap.modifiers.new('solid', 'SOLIDIFY'); sm.thickness = .003; sm.offset = 1
select_only(strap); bpy.ops.object.modifier_apply(modifier=sm.name); put(strap, sv)
for k, zz in enumerate((HB * .3, HB * .55, HB * .8)):   # rivets right through: domed heads on the face, peened ends on the strap
    put(ico('ShovelRivet%d' % k, .0062, (x, scoop_y(0, zz) - FACE - .0005, zz), M['Edge'], scale=(1, .55, 1), sub=1), sv)
    put(ico('ShovelRivetB%d' % k, .0055, (x, back(0, zz) + .0072, zz), M['Edge'], scale=(1, .5, 1), sub=1), sv)
# socket: a tapered steel collar rising off the strap, with a rolled seam and a ferrule ring where the shaft goes in
y0 = scoop_y(0, HB) + .026
sk = lathe('ShovelSocket', [(.017, 0), (.021, .02), (.0235, .09), (.0215, .15), (.0225, .158), (.019, .162)], [M['Iron']], seg=14, x0=0)
sk.location = (x, y0 - .012, HB * .62); sk.rotation_euler = (math.radians(-6), 0, 0); put(sk, sv)
seam_z = HB * .62 + .155
put(torus('ShovelFerrule', .0215, .0045, (x, y0 + .004, seam_z + .004), M['Edge'], rot=(math.radians(-6), 0, 0), seg=16, ring=6), sv)
# ash shaft: tapers toward the top and leans back a touch
hb0 = (x, y0 + .005, seam_z + .006)
top = (x, hb0[1] + .07, 1.02)
shaft_pts = [tuple(hb0[c] + (top[c] - hb0[c]) * t for c in range(3)) for t in (0, .5, 1)]
shaft = lathe('ShovelHandle', [(.0175, 0), (.0172, .25), (.0165, .5), (.016, .72), (.0168, .74)], [M['Ash']], seg=12, x0=0)
Lsh = (Vector(top) - Vector(hb0)).length
for v in shaft.data.vertices: v.co.z *= Lsh / .74
shaft.location = hb0; shaft.rotation_euler = (math.atan2(-(top[1] - hb0[1]), top[2] - hb0[2]), 0, 0); put(shaft, sv)
# twine wrapped tight round the shaft where the low hand grips, with a knotted tail
def on_shaft(t): return Vector(hb0) + (Vector(top) - Vector(hb0)) * t
for k in range(11):
    p = on_shaft(.52 + k * .0115)
    put(torus('ShovelWrap%d' % k, .0172, .0028, tuple(p), M['ShovelTwine'], rot=(math.radians(-6), 0, 0), seg=14, ring=5), sv)
knot = on_shaft(.52 + 10 * .0115)
put(ico('ShovelKnot', .006, tuple(knot + Vector((.016, -.004, 0))), M['ShovelTwine'], sub=1), sv)
put(tube_c('ShovelTail', [tuple(knot + Vector((.018, -.004, 0))), tuple(knot + Vector((.026, -.008, -.03))), tuple(knot + Vector((.024, -.004, -.055)))], .0018, M['ShovelTwine'], seg=5), sv)
# the D-grip: a steel yoke where the shaft splits, two arms bowing out, a barrel-shaped crossbar
yoke = lathe('ShovelYoke', [(.0168, 0), (.0182, .006), (.019, .05), (.0215, .062), (.022, .07)], [M['Iron']], seg=14, x0=0)
yoke.location = top; yoke.rotation_euler = (math.radians(-4), 0, 0); put(yoke, sv)
for sz in (.02, .05):
    put(ico('ShovelYokeRivet%d' % int(sz * 100), .0045, (x - .019, top[1] + .001, top[2] + sz), M['Edge'], scale=(.5, 1, 1), sub=1), sv)
y_top = top[2] + .07
for sx in (-1, 1):   # each arm leaves the yoke, bows out and comes back into the end of the crossbar (a smooth quadratic curve)
    a0, c0, a1 = Vector((x + sx * .004, top[1] + .002, y_top - .018)), Vector((x + sx * .082, top[1] + .008, y_top + .06)), Vector((x + sx * .056, top[1] + .01, y_top + .138))
    arm = [tuple(a0 * (1 - t) ** 2 + c0 * 2 * t * (1 - t) + a1 * t * t) for t in [k / 10 for k in range(11)]]
    put(tube_c('ShovelGripArm%d' % (sx + 1), arm, .0118, M['Ash'], seg=12), sv)
bar = lathe('ShovelGripBar', [(.0125, -.07), (.0155, -.055), (.0168, 0), (.0155, .055), (.0125, .07)], [M['AshDark']], seg=12, x0=0, bottom=-.07, top=.07)
bar.location = (x, top[1] + .01, y_top + .14); bar.rotation_euler = (0, math.radians(90), 0); put(bar, sv)
# a leather hanging loop through the yoke, hanging down the back
loop = torus('ShovelLoop', .022, .0032, (x, top[1] + .03, top[2] + .005), M['Leather'], rot=(0, math.radians(90), 0), seg=16, ring=5)
loop.scale = (1, .55, 1.5); put(loop, sv)
# packed snow left in the scoop's bottom corners and along the ribs
import random as _r
sr = _r.Random(7)
for k, (u, z, s) in enumerate([(-.88, .02, 1.0), (-.72, .03, .75), (.86, .022, .9), (.7, .028, .6), (.05, .012, .55)]):
    p = (x + u * half_w(z), scoop_y(u, z) - FACE - .006 * s, z + .006 * s)
    put(ico('ShovelSnow%d' % k, .024 * s, p, M['ShovelSnow'], scale=(1.5, .55, .75), sub=2, rot=(sr.random() * .4, sr.random() * .4, sr.random() * .4)), sv)

# ----- a shovelful of snow: a lumpy faceted heap that sits in the shovel's scoop. Same frame as Item_shovel (origin at the
#       blade's front edge, scoop face toward -Y), so the game drops it straight onto the blade.
x = 12.4
sl = item('Item_snowload', x)
M['SnowLoad'] = mat('SnowLoad', 0xEEF3FA, .95); M['SnowLoadShade'] = mat('SnowLoadShade', 0xD5DFEE, .95)
import random
rnd = random.Random(31)
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=(0, 0, 0))
heap = bpy.context.active_object; heap.name = 'SnowLoadHeap'
for v in heap.data.vertices:
    vx, vy, vz = v.co
    u = max(-1, min(1, vx * 1.02))
    t = vz * .5 + .5                                    # 0 at the blade's edge, 1 up near the lip
    z = .02 + t * .2
    face = scoop_y(u, z) - .004                         # the blade face this vertex rests on
    bulge = .15 * (1 - u * u) ** .5 * math.sin(math.pi * min(1, t * 1.15)) ** .8   # heaped in the middle, thin at the rims
    out = max(0, -vy)                                   # only the front half bulges out; the back lies on the blade
    j = lambda a: (rnd.random() - .5) * a
    v.co = Vector((x + u * (W / 2 - .008) * (1 - .12 * t) + j(.012), face - bulge * out + j(.012) * out, z + j(.01)))
heap.data.update()
finish(heap, 'SnowLoadHeap', M['SnowLoad'])
for p in heap.data.polygons: p.use_smooth = False
put(heap, sl)
# a few clumps tumbling on top, so it reads as scooped snow, not a cushion
for k, (cx, cz, r) in enumerate(((-.05, .11, .034), (.045, .15, .03), (.0, .07, .038), (.08, .09, .026), (-.09, .07, .024))):
    c = ico('SnowLoadClump%d' % k, r, (x + cx, scoop_y(cx / (W / 2), cz) - .12 * (1 - (cx / .14) ** 2) - r * .2, cz), M['SnowLoad'] if k % 2 == 0 else M['SnowLoadShade'], scale=(1.2, .8, .9), sub=1)
    for p in c.data.polygons: p.use_smooth = False
    put(c, sl)

# ----- cookies, three kinds, each baked and as raw dough, plus the baking sheet and a serving plate.
#       A cookie is a domed disc with a slightly wobbly rim; origin at the centre of its base. Radius ~4.5 cm.
CK = {
    'choc':  {'base': mat('CookieChoc', 0xD49A55, .8), 'dough': mat('DoughChoc', 0xE9C690, .7)},
    'sugar': {'base': mat('CookieSugar', 0xF0D9A8, .75), 'dough': mat('DoughSugar', 0xF6E5C2, .7)},
    'snick': {'base': mat('CookieSnick', 0xDDB074, .8), 'dough': mat('DoughSnick', 0xE7C089, .7)},
}
M['ChocChunk'] = mat('ChocChunk', 0x3E2416, .45); M['Cinnamon'] = mat('Cinnamon', 0x8E5228, .9); M['Crack'] = mat('CookieCrack', 0xB07A44, .9)
M['SprPink'] = mat('SprinklePink', 0xF2A0B6, .5); M['SprBlue'] = mat('SprinkleBlue', 0x95C4E8, .5); M['SprYellow'] = mat('SprinkleYellow', 0xF5D677, .5); M['SprWhite'] = mat('SprinkleWhite', 0xFFF8EE, .5)
M['TraySteel'] = mat('TraySteel', 0xBCC3C9, .35); M['PlateGlaze'] = mat('PlateGlaze', 0xF3E7D3, .4); M['PlateBand'] = mat('PlateBand', 0x557A8C, .4)
crnd = random.Random(77)

def dome_disc(name, cx, r, h, m, wob=.06, rings=4, seg=18, edge_h=.35):
    """a cookie or dough body: flat base, domed top, the rim a little uneven"""
    jit = [1 + (crnd.random() - .5) * 2 * wob for _ in range(seg)]
    vs, fs = [(cx, 0, h)], []
    for k in range(1, rings + 1):
        t = k / rings
        for a in range(seg):
            ang = a / seg * 2 * math.pi; rr = r * t * jit[a]
            z = h * (1 - t ** 2.4 * (1 - edge_h)) + (crnd.random() - .5) * h * .08
            vs.append((cx + math.cos(ang) * rr, math.sin(ang) * rr, z))
    for a in range(seg): fs.append((0, 1 + a, 1 + (a + 1) % seg))
    for k in range(rings - 1):
        b0, b1 = 1 + k * seg, 1 + (k + 1) * seg
        for a in range(seg): fs.append((b0 + a, b1 + a, b1 + (a + 1) % seg, b0 + (a + 1) % seg))
    outer = 1 + (rings - 1) * seg; bot = len(vs)
    for a in range(seg):
        ang = a / seg * 2 * math.pi; rr = r * jit[a] * .96
        vs.append((cx + math.cos(ang) * rr, math.sin(ang) * rr, 0))
    for a in range(seg): fs.append((outer + a, bot + a, bot + (a + 1) % seg, outer + (a + 1) % seg))
    vs.append((cx, 0, 0)); c = len(vs) - 1
    for a in range(seg): fs.append((c, bot + (a + 1) % seg, bot + a))
    o = obj_from(name, vs, fs, [m]); return o

def top_at(r, h, rr, edge_h=.35):   # height of a dome_disc's top at radius rr
    t = min(1, rr / r); return h * (1 - t ** 2.4 * (1 - edge_h))

def scatter(n, r_max):
    out = []
    while len(out) < n:
        a = crnd.random() * 2 * math.pi; rr = math.sqrt(crnd.random()) * r_max
        if all(math.hypot(math.cos(a) * rr - px, math.sin(a) * rr - py) > r_max * .28 for px, py in out): out.append((math.cos(a) * rr, math.sin(a) * rr))
    return out

def cookie(kind, x, raw=False):
    root = item(('Item_dough_' if raw else 'Item_cookie_') + kind, x)
    r, h = (.03, .022) if raw else (.045, .013)
    m = CK[kind]['dough' if raw else 'base']
    body = dome_disc(('Dough' if raw else 'Cookie') + kind.title(), x, r, h, m, wob=.04 if raw else (.09 if kind == 'snick' else .06), edge_h=.15 if raw else .35)
    put(body, root)
    if kind == 'choc':
        for k, (px, py) in enumerate(scatter(3 if raw else 6, r * .72)):
            cr = (.0065 if raw else .0085) * (.8 + crnd.random() * .5)
            c = ico('ChocChunk%d' % k, cr, (x + px, py, top_at(r, h, math.hypot(px, py), .15 if raw else .35) - cr * .25), M['ChocChunk'], scale=(1.15, .9, .7), sub=1,
                    rot=(crnd.random(), crnd.random(), crnd.random()))
            put(c, root)
    elif kind == 'sugar' and not raw:
        cols = [M['SprPink'], M['SprBlue'], M['SprYellow'], M['SprWhite']]
        for k, (px, py) in enumerate(scatter(16, r * .78)):
            b = box('Sprinkle%d' % k, (.0075, .0022, .0022), (x + px, py, top_at(r, h, math.hypot(px, py)) + .0008), cols[k % 4], rot=(0, 0, crnd.random() * math.pi))
            put(b, root)
    elif kind == 'snick':
        n = 26 if raw else 20
        for k, (px, py) in enumerate(scatter(n, r * .82)):
            put(ico('CinnamonSpeck%d' % k, .0022 if raw else .0018, (x + px, py, top_at(r, h, math.hypot(px, py), .15 if raw else .35)), M['Cinnamon'], sub=1), root)
        if not raw:   # the crinkle: a few shallow cracks running out from the middle
            for k in range(6):
                a = k / 6 * 2 * math.pi + crnd.random() * .5; r0, r1 = r * (.15 + crnd.random() * .15), r * (.6 + crnd.random() * .25)
                pts = [(x + math.cos(a + (crnd.random() - .5) * .25) * q, math.sin(a + (crnd.random() - .5) * .25) * q, top_at(r, h, q) + .0006) for q in (r0, (r0 + r1) / 2, r1)]
                put(tube_c('Crack%d' % k, pts, .0012, M['Crack'], seg=4), root)
    return root

for i, kind in enumerate(('choc', 'sugar', 'snick')):
    cookie(kind, 12.9 + i * .14)
    cookie(kind, 12.9 + i * .14 + .42, raw=True)

# gingerbread men: a puffy flat gingerbread figure (head, body, arms, legs), lying on its back. Baked ones get white
# icing cuffs at the wrists and ankles, icing eyes and a smile, and three candy buttons. Up is +Y; origin under the
# middle of the body. About 10 cm head to toe, so it sits among the round cookies.
CK['ginger'] = {'base': mat('CookieGinger', 0xA8642E, .75), 'dough': mat('DoughGinger', 0xC98A52, .7)}
M['Icing'] = mat('Icing', 0xFFF8EE, .45); M['CandyRed'] = mat('CandyRed', 0xD23A3A, .3); M['CandyGreen'] = mat('CandyGreen', 0x4E9A4E, .3)
def gingerman(x, raw=False):
    root = item(('Item_dough_' if raw else 'Item_cookie_') + 'ginger', x)
    t = .55 if raw else .42; zc = .0068 if raw else .0062; m = CK['ginger']['dough' if raw else 'base']
    parts = [{'co': (x, .03, zc), 'r': .0165, 'size': (1, 1, t)},                       # head
             {'co': (x, -.002, zc), 'r': .021, 'size': (1, 1.2, t)},                    # body
             {'co': (x + .027, .007, zc), 'r': .0115, 'size': (1.55, .85, t)},          # arms, held out
             {'co': (x - .027, .007, zc), 'r': .0115, 'size': (1.55, .85, t)},
             {'co': (x + .013, -.031, zc), 'r': .0125, 'size': (.85, 1.5, t)},          # legs, a little apart
             {'co': (x - .013, -.031, zc), 'r': .0125, 'size': (.85, 1.5, t)}]
    put(blob('Gingerbread' + ('Dough' if raw else ''), parts, m, res=.0028, ratio=.6), root)
    if raw: return root
    tH, tB, tA, tL = (zc + rr * t + .0011 for rr in (.0165, .021, .0115, .0125))   # the top of the head, body, arms and legs
    for sx in (-1, 1):
        put(tube_c('IcingCuff', [(x + sx * .0355 + (k % 2) * sx * .003, .0135 - k * .0034, tA) for k in range(5)], .0012, M['Icing'], seg=5), root)   # a zigzag at each wrist
        put(tube_c('IcingAnkle', [(x + sx * .013 - .0065 + k * .0033, -.041 + (k % 2) * .003, tL) for k in range(5)], .0012, M['Icing'], seg=5), root)
        put(ico('IcingEye', .0024, (x + sx * .0058, .034, tH), M['Icing'], sub=1, scale=(1, 1, .5)), root)
    put(tube_c('IcingSmile', [(x + math.cos(a) * .0065, .0275 - math.sin(a) * .0045, tH - .0003) for a in [math.pi * (.15 + .7 * k / 6) for k in range(7)]], .0010, M['Icing'], seg=5), root)
    for k, c in enumerate((M['CandyRed'], M['CandyGreen'], M['CandyRed'])):
        put(ico('CandyButton%d' % k, .0034, (x, .006 - k * .0095, tB), c, sub=1, scale=(1, 1, .55)), root)
    return root
gingerman(25.0)
gingerman(25.2, raw=True)

# the baking sheet: a thin steel pan with a rolled rim. Origin at the middle of its base, long side along X
x = 13.8
tr = item('Item_bakingtray', x)
put(box('TrayPan', (.4, .28, .006), (x, 0, .003), M['TraySteel'], bevel=.002), tr)
rim = [(x - .2, -.14, .008), (x + .2, -.14, .008), (x + .2, .14, .008), (x - .2, .14, .008), (x - .2, -.14, .008)]
for k in range(4):
    a, b = rim[k], rim[k + 1]
    put(tube_c('TrayRim%d' % k, [a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, .009), b], .0055, M['TraySteel'], seg=8), tr)

# a serving plate: glazed stoneware with a blue band. Origin at the middle of its base
x = 14.3
pl = item('Item_cookieplate', x)
prof = [(.0, .0), (.09, .0), (.1, .006), (.13, .012), (.155, .02), (.158, .024)]
vs, fs, seg = [], [], 28
for (rr, zz) in prof:
    for a in range(seg): ang = a / seg * 2 * math.pi; vs.append((x + math.cos(ang) * rr, math.sin(ang) * rr, zz))
for k in range(len(prof) - 1):
    for a in range(seg): fs.append((k * seg + a, k * seg + (a + 1) % seg, (k + 1) * seg + (a + 1) % seg, (k + 1) * seg + a))
plate = obj_from('Plate', vs, fs, [M['PlateGlaze']], smooth=True)
sm = plate.modifiers.new('solid', 'SOLIDIFY'); sm.thickness = .005; sm.offset = -1
select_only(plate); bpy.ops.object.modifier_apply(modifier=sm.name); put(plate, pl)
put(torus('PlateBand', .142, .0028, (x, 0, .0175), M['PlateBand'], seg=32, ring=4), pl)

# ----- a supply crate from the valley: pine slats with gaps, corner battens, a nailed lid, rope handles, straw poking
#       out, and a paper shipping tag tied on with twine. Origin at the middle of its base; long side along X.
x = 14.9
sc = item('Item_shipcrate', x)
M['Pine'] = mat('CratePine', 0xC9A06A, .85); M['PineD'] = mat('CratePineDark', 0xA27E50, .85); M['Straw'] = mat('Straw', 0xE3C36E, .9)
M['NailHead'] = mat('NailHead', 0x55504C, .4); M['Tag'] = mat('ShipTag', 0xEFE3C6, .9); M['TagInk'] = mat('TagInk', 0x5A3826, .9)
CW, CD, CH, TH = .56, .4, .36, .018
srnd = random.Random(5)
# side slats: three per long side, two per short side, with gaps between
for side in (-1, 1):
    for k in range(3):
        z0 = .03 + k * (CH - .04) / 3
        put(box('CrateSlatL%d%d' % (side + 1, k), (CW - .02, TH, (CH - .04) / 3 - .012), (x, side * (CD / 2 - TH / 2), z0 + (CH - .04) / 6), M['Pine'] if k % 2 else M['PineD'], bevel=.003), sc)
    for k in range(2):
        z0 = .03 + k * (CH - .04) / 2
        put(box('CrateSlatS%d%d' % (side + 1, k), (TH, CD - .05, (CH - .04) / 2 - .012), (x + side * (CW / 2 - TH / 2), 0, z0 + (CH - .04) / 4), M['PineD'] if k % 2 else M['Pine'], bevel=.003), sc)
# corner battens, the base and the lid boards
for sx in (-1, 1):
    for sy in (-1, 1):
        put(box('CrateBatten', (.034, .034, CH), (x + sx * (CW / 2 - .005), sy * (CD / 2 - .005), CH / 2), M['PineD'], bevel=.004), sc)
put(box('CrateBase', (CW - .01, CD - .01, .03), (x, 0, .015), M['PineD'], bevel=.003), sc)
for k in range(4):
    yy = -CD / 2 + .055 + k * (CD - .11) / 3
    lid = box('CrateLid%d' % k, (CW + .01, (CD - .04) / 4 - .01, TH), (x, yy, CH + TH / 2), M['Pine'] if k % 2 else M['PineD'], bevel=.003)
    lid.rotation_euler = (0, srnd.uniform(-.015, .015), 0); put(lid, sc)
    for sx in (-1, 1): put(ico('CrateNail', .0045, (x + sx * (CW / 2 - .03), yy, CH + TH + .001), M['NailHead'], sub=1, scale=(1, 1, .4)), sc)
# rope handles on the short ends
for sx in (-1, 1):
    ex = x + sx * (CW / 2 + .012)
    put(tube_c('CrateRope%d' % (sx + 1), [(ex, -.07, CH * .62), (ex + sx * .025, -.04, CH * .5), (ex + sx * .03, 0, CH * .46), (ex + sx * .025, .04, CH * .5), (ex, .07, CH * .62)], .007, M['Rope'], seg=8), sc)
# straw poking out of the gaps under the lid
for k in range(14):
    a = srnd.random() * 2 * math.pi; side = srnd.choice((-1, 1))
    bx = x + srnd.uniform(-CW / 2 + .05, CW / 2 - .05); by = side * (CD / 2 + .002)
    tip = (bx + srnd.uniform(-.03, .03), by + side * srnd.uniform(.02, .045), CH + srnd.uniform(-.02, .015))
    put(tube_c('Straw%d' % k, [(bx, by - side * .02, CH - .01), tip], .0022, M['Straw'], seg=4), sc)
# a paper shipping tag on a loop of twine, hanging off one corner
put(tube_c('TagTwine', [(x + CW / 2 - .02, -CD / 2 - .002, CH + .01), (x + CW / 2 - .04, -CD / 2 - .012, CH - .04), (x + CW / 2 - .06, -CD / 2 - .014, CH - .08)], .0018, M['Twine'], seg=4), sc)
tag = box('ShipTag', (.06, .003, .036), (x + CW / 2 - .075, -CD / 2 - .016, CH - .1), M['Tag'], rot=(0, .25, 0)); put(tag, sc)
for k in range(3): put(box('TagLine%d' % k, (.036 - k * .008, .001, .003), (x + CW / 2 - .078, -CD / 2 - .018, CH - .09 - k * .009), M['TagInk'], rot=(0, .25, 0)), sc)

# ----- a folded quilt to carry: three soft folded layers, a patchwork top in Ada's colours with stitched seams,
#       a ribbon tie, and a knitted scarf folded on top with fringed ends. Origin at the middle of its base.
x = 15.6
qb = item('Item_quiltbundle', x)
QC = [mat('QuiltRed', 0xB9483B, .95), mat('QuiltGold', 0xE2C28A, .95), mat('QuiltBlue', 0x557A8C, .95), mat('QuiltCream', 0xE8DCC7, .95),
      mat('QuiltPlum', 0x8E5A7A, .95), mat('QuiltRust', 0xD07A3E, .95), mat('QuiltSage', 0x6E8B5B, .95)]
M['Stitch'] = mat('QuiltStitch', 0xF6EEDD, .9); M['Ribbon'] = mat('QuiltRibbon', 0xC9473A, .7)
M['ScarfG'] = mat('ScarfGreen', 0x3F6B55, .95); M['ScarfC'] = mat('ScarfCream', 0xE8DCC7, .95)
qr = random.Random(9)
QW, QD, LH = .3, .22, .028
# the folded layers, each a soft pillowy slab with rounded edges, edges peeking out a little unevenly
for k in range(3):
    sl = box('QuiltFold%d' % k, (QW - k * .004 + qr.uniform(-.004, .004), QD - k * .003, LH), (x + qr.uniform(-.004, .004), qr.uniform(-.003, .003), LH / 2 + k * (LH - .002)), QC[(k * 3) % 7], bevel=.011)
    sm = sl.modifiers.new('sub', 'SUBSURF'); sm.levels = 1; select_only(sl); bpy.ops.object.modifier_apply(modifier=sm.name); bpy.ops.object.shade_flat()
    put(sl, qb)
top = 3 * (LH - .002)
# patchwork on top: a 4 x 3 grid of squares, each its own colour, with cream stitched seams between
nx, ny = 4, 3; pw, pd = (QW - .03) / nx, (QD - .03) / ny
for i in range(nx):
    for j in range(ny):
        cx = x - (QW - .03) / 2 + pw * (i + .5); cy = -(QD - .03) / 2 + pd * (j + .5)
        put(box('Patch%d%d' % (i, j), (pw - .005, pd - .005, .003), (cx, cy, top + .0015), QC[(i * 2 + j * 3 + 1) % 7], bevel=.0012), qb)
for i in range(nx + 1):
    put(box('SeamX%d' % i, (.0016, QD - .028, .0012), (x - (QW - .03) / 2 + pw * i, 0, top + .0028), M['Stitch']), qb)
for j in range(ny + 1):
    put(box('SeamY%d' % j, (QW - .028, .0016, .0012), (x, -(QD - .03) / 2 + pd * j, top + .0028), M['Stitch']), qb)
# a ribbon round the bundle, tied in a little bow on top
rib_x = x + QW * .18
put(tube_c('RibbonLoop', [(rib_x, -QD / 2 - .006, -.001), (rib_x, -QD / 2 - .008, top * .5), (rib_x, -QD / 2 - .004, top + .006), (rib_x, 0, top + .009),
                          (rib_x, QD / 2 + .004, top + .006), (rib_x, QD / 2 + .008, top * .5), (rib_x, QD / 2 + .006, -.001)], .0045, M['Ribbon'], seg=6), qb)
for sgn in (-1, 1):
    put(tube_c('Bow%d' % (sgn + 1), [(rib_x, .0, top + .01), (rib_x + sgn * .018, sgn * .012, top + .02), (rib_x + sgn * .03, sgn * .004, top + .014), (rib_x + sgn * .012, -sgn * .006, top + .011), (rib_x, 0, top + .01)], .004, M['Ribbon'], seg=6), qb)
put(ico('BowKnot', .007, (rib_x, 0, top + .012), M['Ribbon'], sub=1), qb)
# the scarf: a striped knitted strip folded in three on top, one fringed end hanging over the side
sx0 = x - QW * .2; stripes = 8
for k in range(stripes):
    yy = -QD * .42 + k * (QD * .84) / stripes
    put(box('ScarfStripe%d' % k, (.075, QD * .84 / stripes + .0005, .012), (sx0, yy + QD * .42 / stripes, top + .012), M['ScarfG'] if k % 2 == 0 else M['ScarfC'], bevel=.004), qb)
put(box('ScarfFold', (.07, .022, .024), (sx0, QD * .43, top + .006), M['ScarfG'], bevel=.008), qb)
for k in range(6):
    fx = sx0 - .03 + k * .012
    put(tube_c('Fringe%d' % k, [(fx, -QD * .44, top + .012), (fx + qr.uniform(-.003, .003), -QD * .5 - .01, top - .005), (fx + qr.uniform(-.004, .004), -QD * .5 - .012, top - .03)], .0016, M['ScarfC'], seg=4), qb)

# ----- the keeper's own arms, for the first-person view: lofted sleeves, ribbed cuffs and fused mittens with a thumb
#       (never fingers), knit-textured. Built in keeper_arms.py; see the notes at the top of that file.
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'keeper_arms.py'), encoding='utf8').read(), 'keeper_arms.py', 'exec'))
for i, (fem, pose) in enumerate(((True, 'grip'), (True, 'flat'), (False, 'grip'), (False, 'flat'))):
    make_arm('Item_arm_%s_%s' % ('f' if fem else 'm', pose), 16.2 + i * .25, fem, pose)

# ----- carried by the odd visitors: Santa's sack of presents (hangs from its gathered neck) and a wizard's staff.
#       Both hang from their origin like the other carried things.
x = 17.4
sk = item('Item_carry_sack', x)
M['Sack'] = mat('SackCloth', 0x8E3B35, .9); M['SackTie'] = mat('SackTie', 0xD9A441, .6)
put(blob('SackBody', [{'co': (x, 0, -.3), 'r': .2, 'size': (1, .9, 1.15)}, {'co': (x + .05, .02, -.2), 'r': .14}, {'co': (x - .06, -.03, -.36), 'r': .15}], M['Sack'], res=.02, ratio=.5), sk)
put(cone('SackNeck', .05, .07, .1, (x, 0, -.06), M['Sack'], verts=10), sk)
put(torus('SackTieRing', .06, .012, (x, 0, -.1), M['SackTie'], seg=12, ring=4), sk)
for k, (px, py, c) in enumerate(((.03, .0, 0x557A8C), (-.04, .02, 0xD9A441))):
    put(box('SackGift%d' % k, (.07, .07, .06), (x + px, py, -.0), mat('Gift%d' % k, c, .6), rot=(0, .3 * k, .4), bevel=.006), sk)
x = 17.9
st = item('Item_carry_staff', x)
put(tube_c('StaffShaft', [(x, 0, .25), (x + .01, 0, -.3), (x - .01, 0, -.9)], .016, M['Hickory'], seg=8), st)
put(tube_c('StaffKnot', [(x, 0, .25), (x + .04, 0, .32), (x + .02, 0, .38), (x - .02, 0, .35)], .022, M['Hickory'], seg=8), st)
put(ico('StaffGem', .035, (x + .005, 0, .33), mat('StaffGem', 0x9FD9F0, .1), sub=2), st)

# ----- the OPEN / CLOSED sign that hangs inside the front door: a cream board with a painted border, raised letters on
#       both faces (OPEN on the -Y face, CLOSED on the +Y face), on a loop of twine from a brass nail.
#       Origin at the nail; the board hangs below it.
x = 18.5
sg = item('Item_opensign', x)
M['SignBoard'] = mat('SignBoard', 0xEFE3C6, .8); M['SignEdge'] = mat('SignEdge', 0x8A5A36, .7)
M['SignOpen'] = mat('SignOpen', 0x3F6B55, .6); M['SignClosed'] = mat('SignClosed', 0x9C3B2E, .6); M['Nail'] = mat('SignNail', 0xC9A04F, .3)
BW, BH, BT, top = .34, .14, .016, -.075
put(box('SignBoardBody', (BW, BT, BH), (x, 0, top - BH / 2), M['SignBoard'], bevel=.006), sg)
for sy in (-1, 1):   # a painted border on both faces
    for (w, h, dx, dz) in ((BW - .02, .007, 0, BH / 2 - .012), (BW - .02, .007, 0, -BH / 2 + .012), (.007, BH - .024, BW / 2 - .012, 0), (.007, BH - .024, -BW / 2 + .012, 0)):
        put(box('SignBorder', (w, .002, h), (x + dx, sy * (BT / 2 + .001), top - BH / 2 + dz), M['SignEdge']), sg)
def letters(word, face, m, size):
    bpy.ops.object.text_add(location=(0, 0, 0)); t = bpy.context.active_object
    t.data.body = word; t.data.size = size; t.data.extrude = .0025; t.data.align_x = 'CENTER'; t.data.align_y = 'CENTER'
    bpy.ops.object.convert(target='MESH'); t.name = 'SignText' + word.title()
    t.rotation_euler = (math.pi / 2, 0, 0 if face < 0 else math.pi)        # stand it up, reading the right way from its side
    t.location = (x, face * (BT / 2 + .0035), top - BH / 2)
    t.data.materials.clear(); t.data.materials.append(m)
    select_only(t); bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return t
put(letters('OPEN', -1, M['SignOpen'], .085), sg)
put(letters('CLOSED', 1, M['SignClosed'], .066), sg)
# twine loop up to a brass nail
for sx in (-1, 1):
    put(tube_c('SignTwine%d' % (sx + 1), [(x + sx * (BW / 2 - .03), 0, top - .002), (x + sx * .05, 0, top * .45), (x, 0, -.004)], .0018, M['Twine'], seg=4), sg)
    put(ico('SignEyelet%d' % (sx + 1), .006, (x + sx * (BW / 2 - .03), 0, top - .004), M['Nail'], sub=1), sg)
put(cone('SignNail', .007, .007, .03, (x, -.006, 0), M['Nail'], verts=6, rot=(math.pi / 2, 0, 0)), sg)
put(cone('SignNailHead', .011, .011, .004, (x, -.021, 0), M['Nail'], verts=8, rot=(math.pi / 2, 0, 0)), sg)

# ----- a wool coat hanging from a hook: lofted body, hanging sleeves, collar, buttons and pockets. Origin = the hook point; front faces +Y
x = 10.6
ct = item('Item_coat', x)
M['CoatWool'] = mat('CoatWool', 0x8E3B2F, .9); M['CoatDark'] = mat('CoatDark', 0x6B2A21, .9); M['CoatTrim'] = mat('CoatTrim', 0xE8DCC7, .95); M['CoatBtn'] = mat('CoatButton', 0x3A2A20, .5)
def loft(name, rings, seg, m, capb=True, capt=True):
    vs, fs = [], []
    for (cx, cy, cz, rx, ry) in rings:
        for k in range(seg):
            a = k / seg * 2 * math.pi; vs.append((cx + math.cos(a) * rx, cy + math.sin(a) * ry, cz))
    n = len(rings)
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    if capt: vs.append((rings[0][0], rings[0][1], rings[0][2] + .004)); c = len(vs) - 1; fs += [(c, (k + 1) % seg, k) for k in range(seg)]
    if capb: vs.append((rings[-1][0], rings[-1][1], rings[-1][2] - .004)); c = len(vs) - 1; b = (n - 1) * seg; fs += [(c, b + k, b + (k + 1) % seg) for k in range(seg)]
    return obj_from(name, vs, fs, [m], smooth=True)
# body: narrow at the hanger, broad soft shoulders, gentle drape, a slight flare at the hem; the back sits flat against the wall
prof = [(-.035, .045, .035), (-.06, .13, .06), (-.1, .2, .085), (-.16, .205, .095), (-.3, .2, .1), (-.45, .19, .098), (-.6, .195, .1), (-.75, .21, .105), (-.88, .225, .11), (-.95, .23, .112)]
rings = []
for j, (zz, rx, ry) in enumerate(prof):
    sway = .006 * math.sin(j * 1.7)
    rings.append((x + sway, ry * .35, zz, rx, ry))
put(loft('CoatBody', rings, 28, M['CoatWool']), ct)
# hem band and front placket in a darker wool; buttons down the front; two patch pockets
put(loft('CoatHem', [(x, .23 * .35 * .4 + .0, -.93, .232, .114), (x, .0, -.955, .235, .116)], 28, M['CoatDark'], capb=False, capt=False), ct)
put(box('CoatPlacket', (.03, .006, .78), (x, .112 * 1.35 - .002, -.55), M['CoatDark']), ct)
for k in range(5):
    zz = -.22 - k * .15; ry = .1 * 1.35
    b = ico('CoatButton%d' % k, .012, (x + .022, ry + .004, zz), M['CoatBtn'], scale=(1, .5, 1), sub=2); select_only(b); bpy.ops.object.shade_smooth(); put(b, ct)
for sx in (-1, 1):
    put(box('CoatPocket', (.11, .008, .1), (x + sx * .11, .1 * 1.33, -.66), M['CoatDark'], bevel=.004), ct)
    put(box('CoatPocketFlap', (.115, .01, .025), (x + sx * .11, .1 * 1.36, -.605), M['CoatWool'], bevel=.004), ct)
# sleeves hang from the shoulders, falling forward a touch, with cream cuffs
for sx in (-1, 1):
    pts = [(x + sx * .15, .03, -.15), (x + sx * .19, .035, -.2), (x + sx * .212, .05, -.32), (x + sx * .212, .068, -.5), (x + sx * .203, .085, -.66)]   # starts inside the shoulder, so there's no stump
    s = tube_c('CoatSleeve', pts, .05, M['CoatWool'], seg=16); put(s, ct)
    cu = torus('CoatCuff', .05, .014, (x + sx * .2, .085, -.66), M['CoatTrim'], seg=16, ring=8); put(cu, ct)
# a soft cream collar folded down over the shoulders
col = torus('CoatCollar', .075, .025, (x, .04, -.065), M['CoatTrim'], seg=24, ring=10); col.scale = (1.15, .75, .7); put(col, ct)
# hanging loop
put(torus('CoatLoop', .016, .004, (x, .0, -.015), M['CoatDark'], rot=(math.pi / 2, 0, 0), seg=12, ring=6), ct)

# ----- the supply chest at the bed: planked pine, iron bands, the lid propped a little open with a quilt and a scarf spilling out
x = 11.4
ch = item('Item_chest', x)
M['ChestWood'] = mat('ChestWood', 0x8A5A36, .8); M['ChestWood2'] = mat('ChestWood2', 0x7A4E2E, .8); M['ChestIron'] = mat('ChestIron', 0x2E2A28, .45)
M['Quilt1'] = mat('Quilt1', 0xB9483B, .95); M['Quilt2'] = mat('Quilt2', 0xE2C28A, .95); M['Quilt3'] = mat('Quilt3', 0x557A8C, .95); M['ScarfW'] = mat('ScarfWool', 0x3F6B55, .95); M['ScarfS'] = mat('ScarfStripe', 0xE8DCC7, .95)
W, D, H = .74, .42, .38
for i in range(4):     # body planks, alternating tones
    zz = .03 + i * (H - .03) / 4
    p = box('ChestPlank', (W, D, (H - .03) / 4 - .006), (x, 0, zz + (H - .03) / 8), M['ChestWood'] if i % 2 else M['ChestWood2'], bevel=.008); put(p, ch)
put(box('ChestBase', (W + .03, D + .03, .035), (x, 0, .018), M['ChestWood2'], bevel=.006), ch)
for sx in (-1, 1):
    put(box('ChestBand', (.03, D + .012, H - .01), (x + sx * (W / 2 - .08), 0, H / 2 + .01), M['ChestIron'], bevel=.004), ch)
    for sy in (-1, 1): put(box('ChestCorner', (.05, .05, .05), (x + sx * (W / 2 - .02), sy * (D / 2 - .02), H - .02), M['ChestIron'], bevel=.006), ch)
    h = torus('ChestHandle', .04, .007, (x + sx * (W / 2 + .012), 0, H * .62), M['ChestIron'], rot=(0, math.pi / 2, 0), seg=14, ring=6); put(h, ch)
put(box('ChestLock', (.07, .012, .08), (x, -D / 2 - .005, H - .05), M['ChestIron'], bevel=.004), ch)
# domed lid, hinged at the back, propped open ~14 degrees
lid_pts = []
for k in range(13):
    a = k / 12 * math.pi
    lid_pts.append((math.cos(a) * D / 2, math.sin(a) * .09))
vs, fs = [], []
for sx in (-W / 2, W / 2):
    for (yy, zz) in lid_pts: vs.append((x + sx, yy, zz))
n = len(lid_pts)
for k in range(n - 1): fs.append((k, k + 1, n + k + 1, n + k))
fs.append(tuple(range(n))[::-1]); fs.append(tuple(range(n, 2 * n)))
lid = obj_from('ChestLid', vs, fs, [M['ChestWood']], smooth=True)
lid.location = (0, D / 2, H); lid.data.transform(__import__('mathutils').Matrix.Translation((0, -D / 2, 0)))
lid.rotation_euler = (-math.radians(14), 0, 0); put(lid, ch)
# quilt bulging out under the lid, and a striped scarf hanging over the front
for k, (dx, m) in enumerate([(-.2, M['Quilt1']), (0, M['Quilt2']), (.2, M['Quilt3'])]):
    q = ico('ChestQuilt', .14, (x + dx, -.02, H + .02), m, scale=(1.05, 1.2, .35), sub=2); select_only(q); bpy.ops.object.shade_smooth(); put(q, ch)
sc = [(x + .1 + .01 * math.sin(t * 3), -D / 2 + .05 - t * .1 if t < .5 else -D / 2 - .012, H + .05 - t * .33) for t in [i / 10 for i in range(11)]]
put(tube_c('ChestScarf', sc, .03, M['ScarfW'], seg=10), ch)
for k in range(3):     # knitted stripes wrap round the scarf
    t = (k + 5) / 10; p = sc[int(round(t * 10))]
    put(torus('ChestScarfStripe', .03, .007, p, M['ScarfS'], seg=12, ring=6), ch)

# ----- the "over here" marker for the tutorial: a little faceted ember, a crystal of firelight that hangs point-down
#       over the thing to use. Six facets above the girdle in a pale gold, a long six-sided point below in ember orange,
#       and a narrow bevelled girdle between them. Origin at the bottom tip, so it points exactly at its spot.
x = 15.0
mk = item('Item_marker', x)
M['MarkerHi'] = mat('MarkerHi', 0xFFD48A, .35); M['MarkerMid'] = mat('MarkerMid', 0xF5A04E, .35); M['MarkerLo'] = mat('MarkerLo', 0xE0702A, .35)
SEG, R0, ZG, ZT, ZB = 6, .034, .072, .102, 0.0
mv = [(x, 0, ZB)]                                                                     # 0: the bottom point
for z, r in ((ZG - .006, R0), (ZG + .004, R0)):                                       # 1..12: the two girdle rings
    for k in range(SEG):
        a = (k + .5) / SEG * 2 * math.pi; mv.append((x + math.cos(a) * r, math.sin(a) * r, z))
for k in range(SEG):                                                                   # 13..18: the crown, a smaller ring turned half a facet
    a = k / SEG * 2 * math.pi; mv.append((x + math.cos(a) * R0 * .62, math.sin(a) * R0 * .62, ZT - .012))
mv.append((x, 0, ZT))                                                                  # 19: the table's centre, barely raised
mf, mm = [], []
for k in range(SEG):
    k1 = (k + 1) % SEG
    mf.append((0, 1 + k1, 1 + k)); mm.append(2)                                        # the long point
    mf.append((1 + k, 1 + k1, 7 + k1, 7 + k)); mm.append(1)                            # the girdle band
    mf.append((7 + k, 7 + k1, 13 + k1)); mm.append(0)                                  # crown facets, alternating
    mf.append((7 + k, 13 + k1, 13 + k)); mm.append(0)
    mf.append((13 + k, 13 + k1, 19)); mm.append(0)                                     # the table
gem = obj_from('MarkerGem', mv, mf, [M['MarkerHi'], M['MarkerMid'], M['MarkerLo']], face_mat=lambda i: mm[i], smooth=False)
put(gem, mk)

# ----- the chopping stump in the yard: an old pine round, years of splitting on it. Ridged bark that flares out into
#       roots going down into the ground, a sawn top with growth rings and a darker heart, radial drying cracks, a few
#       old axe bites in the top, and snow banked against the foot. Origin on the ground at the centre; the top is flat at
#       z = .555 (logs stand on it and the axe bites into it). Footprint about .38 across, like the block it replaces.
x = 18.6
st = item('Item_stump', x)
M['StumpBark'] = mat('StumpBark', 0x5A3B27, .95); M['StumpBarkD'] = mat('StumpBarkDark', 0x3F2A1C, .95)
M['StumpRing'] = mat('StumpRing', 0xC99A62, .8); M['StumpRingD'] = mat('StumpRingDark', 0xAE7E4C, .8); M['StumpHeart'] = mat('StumpHeart', 0x8E5E36, .8)
M['StumpCrack'] = mat('StumpCrack', 0x2A1A10, 1.0); M['StumpCut'] = mat('StumpCut', 0xE0B983, .75); M['StumpSnow'] = mat('StumpSnow', 0xEEF3FA, .95)
import random as _rs
srnd = _rs.Random(11)
TOP, SEG, NZ = .555, 28, 12
ridge = [srnd.uniform(-.012, .012) for _ in range(SEG)]                        # bark ridges, the same up the trunk
def stump_r(z, k):
    r = .335 + ridge[k] + .006 * math.sin(k * 2.3 + z * 9)                     # ridged, a little uneven
    if z < .16: r += .07 * (1 - z / .16) ** 2                                  # flares out at the foot
    if z > TOP - .03: r -= .008 * (z - (TOP - .03)) / .03                      # the sawn edge is a touch rounded
    return r
bv, bf, bm = [], [], []
for j in range(NZ + 1):
    z = TOP * j / NZ
    for k in range(SEG):
        a = k / SEG * 2 * math.pi; r = stump_r(z, k); bv.append((x + math.cos(a) * r, math.sin(a) * r, z))
for j in range(NZ):
    for k in range(SEG):
        k1 = (k + 1) % SEG; bf.append((j * SEG + k, j * SEG + k1, (j + 1) * SEG + k1, (j + 1) * SEG + k)); bm.append(1 if ridge[k] < -.004 else 0)   # dark bark in the furrows
put(obj_from('StumpTrunk', bv, bf, [M['StumpBark'], M['StumpBarkD']], face_mat=lambda i: bm[i], smooth=False), st)
# the sawn top: concentric growth rings out to a thin bark rim, pale sapwood outside, a darker heart in the middle
RINGS = 9; tv, tf, tm = [(x + .012, -.008, TOP)], [], []
for ri in range(1, RINGS + 1):
    f = ri / RINGS
    for k in range(SEG):
        a = k / SEG * 2 * math.pi; r = stump_r(TOP, k) * f * (1 + .03 * math.sin(a * 3 + ri)) * (1 if ri < RINGS else .985)
        tv.append((x + math.cos(a) * r + .012 * (1 - f), math.sin(a) * r - .008 * (1 - f), TOP + .0008 * (ri % 2)))
for k in range(SEG): tf.append((0, 1 + k, 1 + (k + 1) % SEG)); tm.append(2)
for ri in range(RINGS - 1):
    b0, b1 = 1 + ri * SEG, 1 + (ri + 1) * SEG
    for k in range(SEG): tf.append((b0 + k, b1 + k, b1 + (k + 1) % SEG, b0 + (k + 1) % SEG)); tm.append(2 if ri < 2 else (ri % 2))
put(obj_from('StumpTop', tv, tf, [M['StumpRing'], M['StumpRingD'], M['StumpHeart']], face_mat=lambda i: tm[i], smooth=False), st)
# drying cracks running out from the heart, and old axe bites: shallow wedges of fresh pale wood across the grain
for k, (a, L0, L1) in enumerate(((.4, .05, .3), (2.5, .08, .24), (4.4, .03, .2))):
    cv = []
    for t, wd in ((0, .001), (.5, .006), (1, .002)):
        r = L0 + (L1 - L0) * t; ca, sa = math.cos(a + t * .12), math.sin(a + t * .12)
        cv += [(x + ca * r - sa * wd, sa * r + ca * wd, TOP + .0025), (x + ca * r + sa * wd, sa * r - ca * wd, TOP + .0025)]
    put(obj_from('StumpCrack%d' % k, cv, [(0, 1, 3, 2), (2, 3, 5, 4)], [M['StumpCrack']]), st)
    put(obj_from('StumpCrackDown%d' % k, [(x + math.cos(a) * .33, math.sin(a) * .33, TOP - .002), (x + math.cos(a) * .345, math.sin(a) * .345, TOP - .002),
        (x + math.cos(a) * .345, math.sin(a) * .345, TOP - .12), (x + math.cos(a) * .33, math.sin(a) * .33, TOP - .09)], [(0, 1, 2, 3)], [M['StumpCrack']]), st) if L1 > .25 else None
for k, (cx, cy, rot, L) in enumerate(((-.08, .1, .5, .16), (.1, -.06, -.9, .13), (-.02, -.15, 1.4, .1))):   # flush, pale, lens-shaped scars
    ca, sa = math.cos(rot), math.sin(rot); pts = []
    for t in (-1, -.5, 0, .5, 1):
        wd = .011 * (1 - t * t); px, py = cx + ca * t * L / 2, cy + sa * t * L / 2
        pts += [(x + px - sa * wd, py + ca * wd, TOP + .0018), (x + px + sa * wd, py - ca * wd, TOP + .0018)]
    put(obj_from('StumpBite%d' % k, pts, [(i, i + 1, i + 3, i + 2) for i in range(0, 8, 2)], [M['StumpCut']]), st)
# roots: tapered blobs leaving the foot and going down into the ground
for k, a in enumerate((.3, 1.6, 2.7, 3.9, 5.1)):
    a += srnd.uniform(-.2, .2); ca, sa = math.cos(a), math.sin(a)
    els = [{'co': (x + ca * r, sa * r, z), 'r': rr, 'size': (1, 1, .75)} for r, z, rr in ((.27, .13, .085), (.33, .08, .075), (.39, .04, .058), (.45, .005, .042), (.5, -.02, .03))]
    put(blob('StumpRoot%d' % k, els, M['StumpBarkD'] if k % 2 else M['StumpBark'], res=.011, ratio=.55), st)   # buttress roots, melting into the flare
# snow banked against the foot on the weather side
for k, (a, s) in enumerate(((2.2, 1.0), (2.9, .8), (1.6, .6), (3.6, .55))):
    put(blob('StumpSnow%d' % k, [{'co': (x + math.cos(a) * .4, math.sin(a) * .4, .0), 'r': .09 * s, 'size': (1.5, 1.0, .55)}], M['StumpSnow'], res=.014, ratio=.6), st)


if PREVIEW:
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x = 1600; sc.render.resolution_y = 560
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.18, 0.14, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam)
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 6.9
    cam.location = (3.2, -6, 2.2); cam.rotation_euler = (math.radians(70), 0, 0)
    sc.camera = cam
    sc.render.filepath = os.path.join(OUT, 'preview_items.png')
    bpy.ops.render.render(write_still=True)
    # the pantry ingredients, close up, in two halves
    sc.render.resolution_x = 1600; sc.render.resolution_y = 520
    for k, (x0, x1) in enumerate([(2.85, 4.65), (4.65, 6.45)]):
        cam.data.type = 'ORTHO'; cam.data.ortho_scale = (x1 - x0)
        cam.location = ((x0 + x1) / 2, -3, 1.2); cam.rotation_euler = (math.radians(68), 0, 0)
        sc.render.filepath = os.path.join(OUT, 'preview_ing%d.png' % k)
        bpy.ops.render.render(write_still=True)
    # close-up of the axe
    sc.render.resolution_x = 900; sc.render.resolution_y = 900
    cam.data.type = 'PERSP'; cam.data.lens = 50
    cam.location = (.55, -.75, .72); d = Vector((.05, 0, .52)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, 'preview_axe.png')
    bpy.ops.render.render(write_still=True)
    cam.location = (2.5 + .35, -.5, .45); d = Vector((2.5, 0, .09)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, 'preview_basket.png')
    bpy.ops.render.render(write_still=True)
    others = [o for r in roots if r.name != 'Item_firewood' for o in r.children_recursive]   # the firewood on its own
    for o in others: o.hide_render = True
    for nm, loc, tgt in (('firewood', (1.0 + .3, -.62, .4), (1.0, 0, .03)), ('firewood_end', (1.0 + .55, -.32, .16), (1.0 + .2, 0, .03))):
        cam.location = loc; d = Vector(tgt) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(OUT, 'preview_' + nm + '.png')
        bpy.ops.render.render(write_still=True)
    for o in others: o.hide_render = False
    for nm, cx, cz in (('bowl', 1.5, .05), ('mug', 2.0, .06), ('lantern', 9.0, .13), ('candle', 9.5, .09)):
        cam.location = (cx + .2, -.24, cz + .2); d = Vector((cx, 0, cz)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(OUT, 'preview_' + nm + '.png')
        bpy.ops.render.render(write_still=True)
    for nm, loc, tgt in (('shovel', (10.55, -.9, .75), (10.0, .05, .55)), ('shovel_blade', (10.25, -.45, .3), (10.0, .03, .16)), ('shovel_back', (10.45, .75, .6), (10.0, .06, .45)), ('shovel_grip', (10.3, -.35, 1.35), (10.0, .12, 1.12)), ('coat', (10.6 + .55, 1.3, -.35), (10.6, 0, -.5)), ('chest', (11.4 + .7, -.9, .75), (11.4, 0, .2))):
        cam.location = loc; d = Vector(tgt) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(OUT, 'preview_' + nm + '.png')
        bpy.ops.render.render(write_still=True)

for r in roots: r.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for r in roots:
    r.select_set(True)
    for c in r.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'items.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True,
                          export_vertex_color='NAME', export_vertex_color_name='Color', export_active_vertex_color_when_no_material=False)
print('ITEMS_OK', len(roots))
