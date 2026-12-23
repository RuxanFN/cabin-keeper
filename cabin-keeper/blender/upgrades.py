"""
The remodelled bed, kettle, stove, wall clock, gramophone, armchair, rocking chair, fishing rod and Christmas tree, and three
new pieces the game does not place yet: the fireside loveseat, the guest washstand and the check-in bell with its key rack.

A module, not a script: build_cabin.py, build_decor.py, build_furniture.py and build_extras.py call bed(root), kettle(root)...
with the item's root empty, and everything is built in that root's own frame. It only uses bpy.data and bmesh (no bpy.ops, no
reset), so it can also run inside an open Blender: upgrades_scene.py lays them all out in a scene of their own.

Points are written in the game's axes through G(x, y, z) (x right, y up, z toward the viewer), except the chairs, the tree and the rod,
which are in Blender's (front -Y, up Z), as their builders are.

What the game relies on: ClockHour / ClockMin / ClockPendulum / Record / RodTip empties, RodCork and RodBlank (the grip), and
the materials Bulb1..3, Star, Garland and Orn* (the tree's lights, inn_dress.gd _tree_glow), StoveGlow, Fabric, Enamel, Q1..Q7, Pillow, Wood*. Names starting with NoCol get no collider
(static_collision.gd): stitching and piping.
"""
import bpy, bmesh, math, random
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

pi, sin, cos = math.pi, math.sin, math.cos
def G(x, y, z): return Vector((x, -z, y))

# ---------------------------------------------------------------- materials
def _lin(h): return [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in (((h >> s) & 255) / 255 for s in (16, 8, 0))]

def _image(name, px):
    im = bpy.data.images.get(name)
    if im is None:
        h, w, _ = px.shape
        im = bpy.data.images.new(name, w, h, alpha=True)
        im.pixels.foreach_set(px.astype(np.float32).ravel()); im.update(); im.pack()
    return im
def _rgba(v, a=None): return np.stack([v, v, v, np.ones_like(v) if a is None else a], -1)
def weave():
    """Plain-woven cloth, near white: it multiplies the material's colour, so recolouring still works. One tile is 9 cm."""
    n, t = 512, 40; y, x = np.mgrid[0:n, 0:n] / n * t; rnd = np.random.default_rng(3)
    over = ((np.floor(x) + np.floor(y)) % 2) == 0; warp, weft = rnd.uniform(-.03, .03, t), rnd.uniform(-.03, .03, t)
    fx, fy = np.abs(x % 1 - .5) * 2, np.abs(y % 1 - .5) * 2
    v = np.where(over, 1 - .16 * fx ** 2 - .05 * fy ** 2 + warp[np.floor(x).astype(int)], .97 - .16 * fy ** 2 - .05 * fx ** 2 + weft[np.floor(y).astype(int)])
    return _image('UpWeave', _rgba(np.clip(v, 0, 1)))
def cork():
    n = 256; rnd = np.random.default_rng(5); y, x = np.mgrid[0:n, 0:n]; v = np.full((n, n), .97)
    for _ in range(420):
        cx, cy, a, b, d = rnd.uniform(0, n), rnd.uniform(0, n), rnd.uniform(1, 5), rnd.uniform(.8, 2.4), rnd.uniform(.03, .16)
        dx, dy = (x - cx + n / 2) % n - n / 2, (y - cy + n / 2) % n - n / 2
        v -= d * np.exp(-((dx / a) ** 2 + (dy / b) ** 2))
    return _image('UpCork', _rgba(np.clip(v, .45, 1)))
def dash():
    """One sewn stitch and its gap, cut out by alpha; it runs along u."""
    w, h = 64, 16; y, x = np.mgrid[0:h, 0:w]; u, v = (x + .5) / w, (y + .5) / h * 2 - 1
    d = np.hypot(np.maximum(np.abs(u - .5) - .27, 0) / .07, v / .95)
    return _image('UpDash', _rgba(.86 + .14 * np.sqrt(np.clip(1 - v * v, 0, 1)), (d < 1).astype(float)))

def mat(name, hexcol, rough=.85, metal=0.0, tex=None, cut=False):
    """The material by name, made if the builder has not; `tex` multiplies its colour (glTF factor x texture)."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    if m.node_tree is None: m.use_nodes = True
    nt = m.node_tree; b = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if b is None:
        b = nt.nodes.new('ShaderNodeBsdfPrincipled'); o = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(b.outputs[0], o.inputs[0])
    col = (*_lin(hexcol), 1); m.diffuse_color = col; m.roughness = rough
    b.inputs['Base Color'].default_value = col; b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if tex and not any(n.type == 'TEX_IMAGE' for n in nt.nodes):
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = tex(); mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'
        ins = [i for i in mx.inputs if i.type == 'RGBA']; mx.inputs[0].default_value = 1; ins[1].default_value = col
        nt.links.new(t.outputs['Color'], ins[0]); nt.links.new(next(o for o in mx.outputs if o.type == 'RGBA'), b.inputs['Base Color'])
        if cut:   # alpha > .5: the exporter writes this as alphaMode MASK
            c = nt.nodes.new('ShaderNodeMath'); c.operation = 'ROUND'; nt.links.new(t.outputs['Alpha'], c.inputs[0]); nt.links.new(c.outputs[0], b.inputs['Alpha'])
    return m
def old(name, hexcol, rough=.85, metal=0.0):
    """A material the item shares with others: used as its builder made it."""
    return bpy.data.materials.get(name) or mat(name, hexcol, rough, metal)
def stitching(): return mat('Stitch', 0xD9B377, .8, tex=dash, cut=True)

# ---------------------------------------------------------------- mesh helpers
def add(name, vs, fs, mats, root, fm=None, shade=35, recalc=True, uv=None):
    """A mesh under `root`. shade: 0 flat, else smooth with edges sharper than that many degrees kept crisp.
    uv: metres per texture tile (box projection), or a list of (u, v) per face corner."""
    mats = mats if isinstance(mats, (list, tuple)) else [mats]
    bm = bmesh.new(); bv = [bm.verts.new(v) for v in vs]; lay = bm.loops.layers.uv.new('UVMap') if uv else None; c = 0
    for i, f in enumerate(fs):
        if isinstance(uv, list): corner = uv[c:c + len(f)]; c += len(f)
        try: bf = bm.faces.new([bv[k] for k in f])
        except ValueError: continue
        bf.material_index = fm[i] if fm else 0; bf.smooth = shade > 0
        if isinstance(uv, list):
            for l, q in zip(bf.loops, corner): l[lay].uv = q
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6); bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges)
    if recalc: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if uv and not isinstance(uv, list):
        bm.normal_update()
        for f in bm.faces:
            ax = max(range(3), key=lambda k: abs(f.normal[k])); p, q = [(1, 2), (0, 2), (0, 1)][ax]
            for l in f.loops: l[lay].uv = (l.vert.co[p] / uv, l.vert.co[q] / uv)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    if shade > 0: me.set_sharp_from_angle(angle=math.radians(shade))
    o = bpy.data.objects.new(name, me); (root.users_collection[0] if root.users_collection else bpy.context.scene.collection).objects.link(o); o.parent = root
    return o
def empty(name, at, root):
    e = bpy.data.objects.new(name, None); e.empty_display_size = .04; e.location = at; root.users_collection[0].objects.link(e); e.parent = root
    return e
def at_empty(objs, e):
    """Hang finished parts on a pivot without moving them."""
    for o in objs: o.data.transform(Matrix.Translation(-e.location)); o.parent = e
def merge(parts):
    """[(verts, faces)] -> one (verts, faces)."""
    vs, fs = [], []
    for v, f in parts: n = len(vs); vs += list(v); fs += [tuple(n + k for k in q) for q in f]
    return vs, fs

def cube(size, at=(0, 0, 0), bevel=0.0, segs=1, rot=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.transform(bm, matrix=Matrix.Diagonal((*size, 1)), verts=bm.verts)
    if bevel: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(size) * .48), segments=segs, profile=.5, affect='EDGES')
    M = Matrix.Translation(at) @ (rot.to_4x4() if rot else Matrix()); bm.verts.index_update()
    out = [M @ v.co for v in bm.verts], [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free(); return out
def box(name, size, at, m, root, bevel=.006, segs=1, rot=None, shade=0, **k): return add(name, *cube(size, at, bevel, segs, rot), m, root, shade=shade, **k)
def gbox(name, x0, x1, y0, y1, z0, z1, m, root, bevel=.006, **k):
    return box(name, (x1 - x0, z1 - z0, y1 - y0), G((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), m, root, bevel, **k)

def aim(a, b=None, d=None):
    """Frame at `a` with its z toward b (or along d)."""
    a = Vector(a); d = Vector(d) if d is not None else Vector(b) - a
    return Matrix.Translation(a) @ Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
def revolve(prof, M=Matrix(), seg=24, phase=0.0, wob=None, cap=True):
    """An (r, h) profile round M's z axis; open ends are capped unless cap is off."""
    vs, fs = [], []
    for i, (r, h) in enumerate(prof):
        for k in range(seg):
            a = phase + k / seg * 2 * pi; rr = r * (wob(a, i) if wob else 1); vs.append(M @ Vector((cos(a) * rr, sin(a) * rr, h)))
    for i in range(len(prof) - 1): fs += [(i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k) for k in range(seg)]
    if cap and prof[0][0] > 1e-6: fs.append(tuple(range(seg))[::-1])
    if cap and prof[-1][0] > 1e-6: fs.append(tuple((len(prof) - 1) * seg + k for k in range(seg)))
    return vs, fs
def lathe(name, prof, m, root, M=Matrix(), seg=24, shade=35, phase=0.0, wob=None, cap=True, **k): return add(name, *revolve(prof, M, seg, phase, wob, cap), m, root, shade=shade, **k)
def turned(name, a, b, prof, m, root, seg=10, shade=35, **k):
    """A turned part from a to b; prof is [(t 0..1, r)]."""
    L = (Vector(b) - Vector(a)).length; return lathe(name, [(r, t * L) for t, r in prof], m, root, aim(a, b), seg, shade, **k)

def spline(pts, n=6, closed=False):
    """Catmull-Rom through pts, n steps a span."""
    P = [Vector(p) for p in pts]; N = len(P); out = []
    for i in range(N if closed else N - 1):
        g = (lambda k: P[k % N]) if closed else (lambda k: P[max(0, min(N - 1, k))])
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for j in range(n):
            t = j / n; out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out if closed else out + [P[-1]]
def swept(pts, section, up=None, closed=False):
    """A section(t) -> [(side, up)] carried along pts. `up` fixes the frame; without it the frame is carried along."""
    P = [Vector(p) for p in pts]; n = len(P); vs, fs = [], []; prev = None
    for i, p in enumerate(P):
        t = (P[(i + 1) % n] - P[i - 1]) if closed else P[min(n - 1, i + 1)] - P[max(0, i - 1)]; t.normalize()
        if up is not None: s = t.cross(Vector(up)).normalized()
        elif prev is None: s = t.orthogonal().normalized()
        else: s = (prev - t * prev.dot(t)).normalized()
        prev = s; w = s.cross(t); sec = section(i / (n - 1)); k = len(sec); vs += [p + s * a + w * b for a, b in sec]
    # a carried frame does not close on itself: pair the last ring with the nearest corners of the first
    off = min(range(k), key=lambda o: (vs[(n - 1) * k] - vs[o]).length) if closed else 0
    for i in range(n if closed else n - 1):
        j = (i + 1) % n; o = off if closed and j == 0 else 0
        fs += [(i * k + q, i * k + (q + 1) % k, j * k + (q + 1 + o) % k, j * k + (q + o) % k) for q in range(k)]
    if not closed: fs += [tuple(range(k))[::-1], tuple((n - 1) * k + q for q in range(k))]
    return vs, fs
def ring(r, seg=8, sy=1.0): return [(cos(q / seg * 2 * pi) * r, sin(q / seg * 2 * pi) * r * sy) for q in range(seg)]
def plank(w, h, c): return [(-w / 2 + c, -h / 2), (w / 2 - c, -h / 2), (w / 2, -h / 2 + c), (w / 2, h / 2 - c), (w / 2 - c, h / 2), (-w / 2 + c, h / 2), (-w / 2, h / 2 - c), (-w / 2, -h / 2 + c)]
def tube(name, pts, r, m, root, seg=8, shade=60, closed=False, up=None, **k):
    rr = r if callable(r) else (lambda t: r); return add(name, *swept(pts, lambda t: ring(rr(t), seg), up, closed), m, root, shade=shade, **k)

def pad(size, r, at=(0, 0, 0), rot=None, n=12, fn=None):
    """Upholstery: a box with edges rounded to r, dense enough to shape. fn(p, u, v, w) -> p, with u, v, w in -1..1."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2); bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=n - 1, use_grid_fill=True)
    H = Vector(size) / 2; M = Matrix.Translation(at) @ (rot.to_4x4() if rot else Matrix()); vs = []
    for v in bm.verts:
        q = [math.copysign(1 - (1 - min(1, abs(c))) ** 1.6, c) for c in v.co]; p = Vector([q[i] * H[i] for i in range(3)])
        inn = Vector([max(-H[i] + r, min(H[i] - r, p[i])) for i in range(3)]); d = p - inn
        if d.length > 1e-9: p = inn + d.normalized() * r
        vs.append(M @ (fn(p, *q) if fn else p))
    bm.verts.index_update(); fs = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free(); return vs, fs

def slab(outline, depth, to3, bevel=.0, segs=3, back=True):
    """A flat shape with rounded edges: outline [(u, v)] anticlockwise, thickness along w, placed by to3(u, v, w)."""
    P = [Vector(p) for p in outline]; n = len(P); nor = []
    for i in range(n):
        t = (P[(i + 1) % n] - P[i - 1]).normalized(); nor.append(Vector((t.y, -t.x)))
    front = [(bevel * (1 - cos(q / segs * pi / 2)), depth / 2 - bevel * (1 - sin(q / segs * pi / 2))) for q in range(segs + 1)] if bevel else [(0, depth / 2)]
    rings = ([(i, -w) for i, w in front[::-1]] if back else [(0, -depth / 2)]) + front
    vs, fs = [], []
    for ins, w in rings: vs += [Vector(to3(*(p - q * ins), w)) for p, q in zip(P, nor)]
    for i in range(len(rings) - 1): fs += [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for k in range(n)]
    return vs, fs + [tuple(range(n))[::-1], tuple((len(rings) - 1) * n + k for k in range(n))]
def holed(outer, inner, depth, to3, chamfer=0.0):
    """A frame: two outlines with the same number of points, the hole cut through; the front edges chamfered."""
    n = len(outer); vs = []; O = [Vector(p) for p in outer]; I = [Vector(p) for p in inner]
    c = lambda a, b: a + (b - a).normalized() * chamfer
    for loop, w in ((O, 0), (O, depth - chamfer), ([c(a, b) for a, b in zip(O, I)], depth), ([c(b, a) for a, b in zip(O, I)], depth), (I, depth - chamfer), (I, 0)): vs += [Vector(to3(*p, w)) for p in loop]
    return vs, [(i * n + k, i * n + (k + 1) % n, (i + 1) % 6 * n + (k + 1) % n, (i + 1) % 6 * n + k) for i in range(6) for k in range(n)]
def rays(poly, angles):
    """Resample an outline by casting rays from the origin, so an outer and an inner loop pair up."""
    out = []
    for a in angles:
        d = Vector((cos(a), sin(a))); best = None
        for i in range(len(poly)):
            a, b = Vector(poly[i]), Vector(poly[(i + 1) % len(poly)]); e = b - a; det = d.x * -e.y + d.y * e.x
            if abs(det) < 1e-12: continue
            t = (a.x * -e.y + a.y * e.x) / det; s = (d.x * a.y - d.y * a.x) / det
            if t > 0 and -1e-6 <= s <= 1 + 1e-6 and (best is None or t > best): best = t
        out.append(d * best)
    return out

def grid(P, nu, nv, wrap=False):
    vs = [Vector(P(i, j)) for j in range(nv + 1) for i in range(nu + (0 if wrap else 1))]; w = nu + (0 if wrap else 1)
    return vs, [(j * w + i, j * w + (i + 1) % w, (j + 1) * w + (i + 1) % w, (j + 1) * w + i) for j in range(nv) for i in range(nu)]
def cloth(P, nu, nv, thick):
    """A folded cloth: the sheet P(i, j) thickened both ways along its own normals, with a rounded hem. Faces come row by row."""
    p = [[Vector(P(i, j)) for i in range(nu + 1)] for j in range(nv + 1)]; vs, fs = [], []; w = nu + 1
    for s in (1, -1):
        for j in range(nv + 1):
            for i in range(nu + 1):
                du = p[j][min(nu, i + 1)] - p[j][max(0, i - 1)]; dv = p[min(nv, j + 1)][i] - p[max(0, j - 1)][i]
                edge = i in (0, nu) or j in (0, nv); vs.append(p[j][i] + du.cross(dv).normalized() * s * thick / 2 * (.55 if edge else 1))
    n = w * (nv + 1); rows = []
    for j in range(nv):
        for i in range(nu): a = j * w + i; fs += [(a, a + 1, a + 1 + w, a + w), (n + a, n + a + w, n + a + w + 1, n + a + 1)]; rows += [j, j]
        for i in (0, nu): a = j * w + i; fs.append((a, a + w, n + a + w, n + a)); rows.append(j)
    for j in (0, nv):
        for i in range(nu): a = j * w + i; fs.append((a, n + a, n + a + 1, a + 1)); rows.append(min(j, nv - 1))
    return vs, fs, rows

class Skin:
    """Rays against finished parts, to lay stitches and buttons on them."""
    def __init__(self, *objs):
        vs, fs = merge([([v.co for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons]) for o in objs]); self.t = BVHTree.FromPolygons(vs, fs)
    def hit(self, o, d):
        d = Vector(d).normalized(); p, n, _, _ = self.t.ray_cast(Vector(o), d)
        return None if p is None else (p, n if n.dot(d) < 0 else -n)
    def path(self, pts, d): return [h for h in (self.hit(p, d) for p in pts) if h]
def stitches(name, paths, root, width=.0045, pitch=.021, lift=.0012):
    """Ribbons of dashed thread along [(point, normal)] paths."""
    vs, fs, uv = [], [], []
    for path in paths:
        L = 0; b = len(vs)
        if len(path) < 2: continue
        for i, (p, n) in enumerate(path):
            t = path[min(len(path) - 1, i + 1)][0] - path[max(0, i - 1)][0]; s = t.cross(n).normalized() * width / 2; vs += [p + n * lift - s, p + n * lift + s]
        for i in range(len(path) - 1):
            l = (path[i + 1][0] - path[i][0]).length; a = b + i * 2; fs.append((a, a + 1, a + 3, a + 2)); uv += [(L / pitch, 0), (L / pitch, 1), ((L + l) / pitch, 1), ((L + l) / pitch, 0)]; L += l
    return add(name, vs, fs, stitching(), root, recalc=False, uv=uv)
def line(a, b, n=16): a, b = Vector(a), Vector(b); return [a.lerp(b, k / n) for k in range(n + 1)]
def balls(name, pts, r, m, root, d=(0, 0, 1), flat=.6, seg=8):
    """Nail heads and rivets, all in one mesh."""
    prof = [(r, -r * .4), (r * .97, 0), (r * .7, r * .7 * flat), (0, r * flat)]
    return add(name, *merge([revolve(prof, aim(p[0] if isinstance(p, tuple) else p, d=p[1] if isinstance(p, tuple) else d), seg) for p in pts]), m, root, shade=60)

WV = .09
# ================================================================ the keeper's bed (game axes)
QUILT = [[6, 1, 4, 7, 3, 5], [4, 6, 2, 5, 1, 7], [5, 4, 7, 3, 6, 2], [3, 2, 5, 1, 4, 7], [0, 7, 3, 6, 2, 0]]   # from the head to the foot; the outer columns hang
FALL = [(0, 0), (.06, .003), (.11, .02), (.15, .055), (.172, .11), (.18, .18), (.186, .26), (.19, .36)]          # how the cloth rolls over the mattress edge: out, down
def _fall(s):
    if s <= 0: return s, 0.0
    for (a, b), (c, d) in zip(FALL, FALL[1:]):
        L = math.hypot(c - a, d - b)
        if s <= L: return a + (c - a) * s / L, b + (d - b) * s / L
        s -= L
    return c, d + s
def bed(root):
    W, LIN, PIL = old('Wood', 0x6A4128, .7), old('Linen', 0xF1E8D8, .9), old('Pillow', 0xF7F1E6, .9)
    Q = [mat('Q%d' % (i + 1), c, .95, tex=weave) for i, c in enumerate((0xB5433A, 0xDDAF5C, 0x4C7899, 0xE6D5B8, 0x7D4A78, 0xD4822F, 0x6F8B43))]
    TRIM = mat('QuiltTrim', 0xEAD9B8, .95, tex=weave)
    def post(sx, z, h):
        p = [(.056, 0), (.06, .006), (.06, .05), (.047, .062), (.045, h - .15), (.058, h - .142), (.06, h - .128), (.058, h - .114), (.048, h - .108), (.048, h - .1),
             (.059, h - .092), (.061, h - .078), (.059, h - .064), (.036, h - .052), (.036, h - .036)]
        lathe('Post', p, W, root, Matrix.Translation(G(sx * .6, 0, z)), 8, 0, pi / 8)
        lathe('Finial', [(.034, -.05), (.05, -.034), (.06, .0), (.056, .03), (.03, .056), (0, .06)], W, root, Matrix.Translation(G(sx * .6, h + .03, z)), 8, 0, pi / 8)
    for sx in (-1, 1):
        post(sx, -1.05, 1.05); post(sx, 1.05, .72)
        gbox('SideRail', sx * .6 - .036, sx * .6 + .036, .16, .34, -1.02, 1.02, W, root, .01)
    for z in (-1.05, 1.05): gbox('EndRail', -.58, .58, .16, .34, z - .036, z + .036, W, root, .01)
    gbox('HeadRail', -.58, .58, .87, .98, -1.087, -1.013, W, root, .014)
    for i in range(6): turned('Slat', G(-.42 + i * .168, .34, -1.05), G(-.42 + i * .168, .88, -1.05), [(0, .021), (1, .021)], W, root, 8, 0)
    gbox('FootRail', -.58, .58, .58, .665, 1.015, 1.085, W, root, .012)
    add('Mattress', *pad((1.12, 1.93, .2), .06, G(0, .4, -.035), n=10), LIN, root)
    # the quilt: one sheet of 28 patches, puffed between sewn-down seams, cut out round the foot posts so it can hang on three sides
    C, R = .515, .965
    top = lambda u: .533 + .012 * (1 - min(1, abs(u) / .5) ** 2)
    def lay(u, v, up=0.0):
        a, d = _fall(abs(u) - .48); b, e = _fall(v - .93); fall = min(1, max(0, d - .06) * 5); fe = min(1, max(0, e - .06) * 5)
        x = math.copysign(.48 + a + up + fall * .016 * (.5 + .5 * sin(v * 17 + u)), u) if abs(u) > .48 else u
        z = .93 + b + fe * .012 * (.5 + .5 * sin(u * 19)) if v > .93 else v
        return Vector((x, top(u) - d - e, z))
    def nor(u, v):
        h = .004; n = (lay(u, v + h) - lay(u, v - h)).cross(lay(u + h, v) - lay(u - h, v)); return n.normalized()
    ease = lambda t: max(0, 1 - t) ** 2
    hs = lambda v: .335 + .014 * sin(v * 11 + .8) - .07 * ease((R - v) / .1)
    hf = lambda u: .325 + .012 * sin(u * 14 + 2) - .06 * ease((C - abs(u)) / .1)
    def flat(c, r, a, b):
        """Patch (column, row) and the place in it -> cloth coordinates."""
        v = -.315 + (r + b) * .32 if r < 4 else None
        u = -C + (c - 1 + a) * C / 2 if 0 < c < 5 else math.copysign(C + (a if c == 5 else 1 - a) * hs(v), c - 1)
        return u, (v if r < 4 else R + b * hf(u))
    T = [0, .035, .1, .2, .33, .5, .67, .8, .9, .965, 1]; n = len(T) - 1; vs, fs, fm = [], [], []
    for r in range(5):
        for c in range(6):
            if not QUILT[r][c]: continue
            k = len(vs)
            for b in T:
                for a in T:
                    u, v = flat(c, r, a, b); puff = .037 * max(0, 16 * a * (1 - a) * b * (1 - b)) ** .62 * (1 + .1 * sin(a * 9 + c * 2 + r) * sin(b * 8 + r * 3))
                    vs.append(lay(u, v) + nor(u, v) * puff)
            for j in range(n):
                for i in range(n): q = k + j * (n + 1) + i; fs.append((q, q + n + 1, q + n + 2, q + 1)); fm.append(QUILT[r][c] - 1)
    add('Patch', [G(*p) for p in vs], fs, Q, root, fm, shade=75, recalc=False, uv=WV)
    S = lambda c, r, a, b: (lambda u, v: (G(*lay(u, v)), G(*nor(u, v))))(*flat(c, r, a, b))
    hem = [(0, r, 0, b / 6) for r in range(4) for b in range(6)] + [(0, 3, a / 6, 1) for a in range(6)] + [(1, 4, 0, b / 6) for b in range(6)] + [(c, 4, a / 6, 1) for c in range(1, 5) for a in range(6)]
    half = [S(*q)[0] for q in hem]; other = [Vector((-p.x, p.y, p.z)) for p in half[:30 + 6]]
    bind = half + [S(4, 4, 1, 1)[0]] + other[::-1]
    for _ in range(2): bind = [bind[0]] + [q for a, b in zip(bind, bind[1:]) for q in (a.lerp(b, .25), a.lerp(b, .75))] + [bind[-1]]
    tube('NoColQuiltBinding', bind, .0125, TRIM, root, 8, uv=WV)
    seams = [[S(c, r, 1, b / 8) for r in range(5 if 1 <= c < 4 else 4) for b in range(8 + (r == (4 if 1 <= c < 4 else 3)))] for c in range(5)]
    seams += [[S(c, r, a / 8, 1) for c in (range(6) if r < 3 else range(1, 5)) for a in range(8 + (c == (5 if r < 3 else 4)))] for r in range(4)]
    stitches('NoColQuiltStitch', seams, root, .006, .03, .0042)
    # the top turned down in a fat cream cuff, reaching over both sides
    pts, ups = [], []
    for k in range(41):
        u = -.862 + 1.724 * k / 40; pts.append(lay(u, -.39) + nor(u, -.39) * .026)
    def cuff(t): e = min(1, min(t, 1 - t) / .035) ** .5; return [(math.copysign(abs(cos(q / 14 * 2 * pi)) ** .55, cos(q / 14 * 2 * pi)) * (.05 + .055 * e), math.copysign(abs(sin(q / 14 * 2 * pi)) ** .8, sin(q / 14 * 2 * pi)) * .021 * (.5 + .5 * e)) for q in range(14)]
    v_, f_ = [], []
    for k, p in enumerate(pts):
        nn = nor(-.862 + 1.724 * k / 40, -.39); sec = cuff(k / 40); v_ += [G(*(p + Vector((0, 0, a + .004 * sin(k * .5))) + nn * b)) for a, b in sec]
    for k in range(40): f_ += [(k * 14 + q, k * 14 + (q + 1) % 14, (k + 1) * 14 + (q + 1) % 14, (k + 1) * 14 + q) for q in range(14)]
    add('NoColQuiltCuff', v_, f_ + [tuple(range(14)), tuple(40 * 14 + q for q in range(14))], TRIM, root, shade=60, uv=WV)
    # two pillows, fullest in the middle, piped round the seam, leaning a little on the headboard
    for sx in (-1, 1):
        w, h, d = .5, .21, .38; M = Matrix.Translation(G(sx * .255, .6, -.8)) @ Matrix.Rotation(sx * -.05, 4, 'Z') @ Matrix.Rotation(.22, 4, 'X')
        def P(u, v, s):
            x = u * w / 2 * (1 - .07 * (1 - v * v)); y = v * d / 2 * (1 - .09 * (1 - u * u)); f = (max(0, 1 - abs(u) ** 3) * max(0, 1 - abs(v) ** 3)) ** .9
            pull = sum(.006 * math.exp(-(math.hypot(u - a, v - b) / .5) ** 2) * sin(math.atan2(v - b, u - a) * 9) for a in (-1, 1) for b in (-1, 1)) * min(1, f * 3)
            return M @ Vector((x, y, s * (h / 2 * f + pull)))
        N = 20; t = [math.copysign(1 - (1 - abs(k / N * 2 - 1)) ** 1.5, k / N * 2 - 1) for k in range(N + 1)]
        add('PillowBlob', *merge([grid(lambda i, j: P(t[i], t[j], s), N, N) for s in (1, -1)]), PIL, root, shade=80)
        e = [(t[i], -1) for i in range(N)] + [(1, t[i]) for i in range(N)] + [(t[N - i], 1) for i in range(N)] + [(-1, t[N - i]) for i in range(N)]
        tube('NoColPillowPiping', [P(u, v, 0) for u, v in e], .0065, TRIM, root, 6, closed=True, uv=WV)

# ================================================================ the kettle (game axes): foot at the origin, spout toward +x
def kettle(root):
    E, C, I, H = mat('Enamel', 0xB5402F, .36), old('EnamelCream', 0xF3E6C8, .45), old('CastIron', 0x1F1C1B, .45), old('IronHi', 0x3A3431, .35)
    WD = old('WoodDark', 0x4A2E1B, .75)   # profiles are (r, height): Blender's z is the game's y
    lathe('KettleBody', [(.106, .005), (.119, .012), (.127, .028), (.1305, .05), (.1295, .075), (.124, .1), (.113, .126), (.098, .15), (.082, .169), (.072, .177), (.066, .179), (0, .179)], E, root, seg=36, shade=50)
    lathe('Foot', [(.1, 0), (.117, 0), (.12, .004), (.12, .009), (.115, .013), (.1, .013)], I, root, seg=36)
    dome = [(.0705, .178), (.0725, .182), (.071, .188), (.064, .2), (.052, .211), (.037, .2185), (.02, .2225), (0, .224)]
    lathe('KettleLid', dome, E, root, seg=36, shade=60)
    # the cream trim: a band on the lid's edge whose top is scalloped, lying on the dome
    def on(s, out):   # s metres up the dome from its rim
        for (r0, h0), (r1, h1) in zip(dome[1:], dome[2:]):
            L = math.hypot(r1 - r0, h1 - h0)
            if s <= L: t = s / L; n = Vector((h1 - h0, r0 - r1)).normalized(); return r0 + (r1 - r0) * t + n.x * out, h0 + (h1 - h0) * t + n.y * out
            s -= L
    N, LOBES = 180, 20; vs, fs = [], []
    for k in range(N):
        a = k / N * 2 * pi; hi = .0055 + .0062 * (1 - abs(sin(a * LOBES / 2)) ** .8)
        for r, h in ((.0725, .1795), (.0745, .182), on(.002, .0016), on(hi * .6, .0013), on(hi, .0012), on(hi, -.0008)): vs.append(Vector((cos(a) * r, sin(a) * r, h)))
    for k in range(N): fs += [(k * 6 + q, (k + 1) % N * 6 + q, (k + 1) % N * 6 + q + 1, k * 6 + q + 1) for q in range(5)]
    add('LidRim', vs, fs, C, root, shade=50, recalc=False)
    lathe('Knob', [(.009, .221), (.01, .2255), (.016, .2275), (.0215, .233), (.0225, .2385), (.019, .2445), (.011, .248), (0, .249)], C, root, seg=20, shade=60)
    # the spout grows out of the belly and ends in a cream lip with the hole sunk under it
    tip, base = G(.224, .211, 0), G(.092, .058, 0); d = (tip - base).normalized(); L = (tip - base).length; M = aim(base, tip)
    lathe('Spout', [(.022, 0), (.038, .018), (.0435, .035), (.0405, .058), (.033, .085), (.0275, .115), (.0235, .15), (.0205, L - .008)], E, root, M, 20, 60, cap=False)
    lathe('SpoutLip', [(.0195, L - .013), (.0228, L - .0125), (.0245, L - .009), (.0245, L - .003), (.022, L), (.0175, L), (.0155, L - .003), (.0155, L - .012)], C, root, M, 20, 60, cap=False)
    lathe('SpoutHole', [(.0185, L - .011), (.0165, L - .03), (0, L - .032)], I, root, M, 16, 60, cap=False)
    for s in (1, -1):   # the bail turns on a rivet through a black iron lug on each shoulder
        rot = Matrix.Rotation(s * .12, 3, 'Y')
        add('Ear', *slab([(-.013, -.018), (.013, -.018), (.013, .004), (.009, .013), (0, .017), (-.009, .013), (-.013, .004)], .011, lambda u, v, w, s=s, rot=rot: G(s * .0965, .166, 0) + rot @ Vector((w, u, v)), .002, 1), I, root, shade=0)
    balls('KettleRivet', [(G(s * .1075, .172, 0), Vector((s, 0, 0))) for s in (1, -1)], .0065, H, root, flat=.8, seg=10)
    arc = [(-.102, .168, 0), (-.1025, .185, 0), (-.1025, .205, 0), (-.099, .235, 0), (-.087, .265, 0), (-.067, .291, 0), (-.045, .306, 0), (-.025, .311, 0), (0, .312, 0)]
    tube('KettleBail', spline([G(*p) for p in arc] + [G(-x, y, z) for x, y, z in arc[-2::-1]], 3), .0048, I, root, 8)
    turned('Grip', G(-.047, .312, 0), G(.047, .312, 0), [(0, .0095), (.03, .0135), (.13, .0135), (.15, .0118), (.17, .0118), (.32, .0152), (.5, .0165), (.68, .0152), (.83, .0118), (.85, .0118), (.87, .0135), (.97, .0135), (1, .0095)], WD, root, 12, 28)

# ================================================================ the stove (game axes)
def stove(root):
    I, H, BR = old('StoveIron', 0x2B2826, .5), mat('StoveIronHi', 0x45403C, .42), old('Brass', 0xC9A04F, .35); GL = old('StoveGlow', 0xFF8A3D, .3)
    ph = pi / 14 - pi / 2; R = lambda y: .25 - .03 * (y - .14) / .52
    lathe('Belly', [(.25, .14), (.22, .66)], I, root, seg=14, shade=0, phase=ph)
    lathe('Top', [(.235, .642), (.262, .656), (.27, .664), (.27, .692), (.262, .7), (.2, .702)], I, root, seg=14, shade=0, phase=ph)
    lathe('Base', [(.235, .108), (.259, .112), (.264, .12), (.264, .148), (.252, .162)], I, root, seg=14, shade=0, phase=ph)
    for k in range(4):
        a = pi / 4 + k * pi / 2; c, s = cos(a), sin(a); turned('SLeg', G(c * .205, 0, s * .205), G(c * .18, .125, s * .18), [(0, .026), (.08, .028), (1, .044)], I, root, 4, 0, phase=pi / 4)
    # the door wraps the belly: (x along it, y, out from it)
    at = lambda x, y, o: G(sin(x / .25) * (R(y) + o), y, cos(x / .25) * (R(y) + o))
    X, Y0, YS = .118, .185, .435; arch = lambda x, e=0.0: YS + math.sqrt(max(0, (X + e) ** 2 - x * x)) * .92
    def leaf(e, o, y0): return grid(lambda i, j: at(-(X + e) + 2 * (X + e) * i / 24, y0 + (arch(-(X + e) + 2 * (X + e) * i / 24, e) - y0) * j / 6, o), 24, 6)
    add('DoorPanel', *leaf(-.004, .008, Y0), I, root, shade=40)
    add('DoorField', *cloth(lambda i, j: at(-.082 + .164 * i / 16, .212 + (YS - .02 + math.sqrt(max(0, .082 ** 2 - (-.082 + .164 * i / 16) ** 2)) * .92 - .212) * j / 6, .011), 16, 6, .006)[:2], I, root, shade=25)
    path = [(-X, Y0), (0, Y0), (X, Y0), (X, Y0 + .1), (X, YS)] + [(X * cos(a), YS + X * .92 * sin(a)) for a in [k / 14 * pi for k in range(1, 14)]] + [(-X, YS), (-X, Y0 + .1)]
    P = [Vector(p) for p in path]; P = [q for a, b in zip(P, P[1:] + P[:1]) for q in ([a, a.lerp(b, 1 / 3), a.lerp(b, 2 / 3)] if (b - a).length > .06 else [a])]
    sec = [(-.012, -.012), (-.012, .018), (-.007, .023), (.007, .023), (.012, .018), (.012, -.012)]; vs, fs = [], []; n = len(P)
    for i, p in enumerate(P):   # mitred at the two bottom corners
        a, b = (p - P[i - 1]).normalized(), (P[(i + 1) % n] - p).normalized(); t = (a + b).normalized(); q = Vector((t.y, -t.x)) / max(.5, t.dot(a)); vs += [at(*(p + q * s), o) for s, o in sec]
    for i in range(n): fs += [(i * 6 + k, i * 6 + (k + 1) % 6, (i + 1) % n * 6 + (k + 1) % 6, (i + 1) % n * 6 + k) for k in range(6)]
    add('DoorFrame', vs, fs, H, root, shade=25)
    for y in (.262, .452):   # hinge barrels, two to a hinge, on a strap
        for dy in (-.0165, .0165): lathe('Hinge', [(.009, -.0155), (.0125, -.013), (.0125, .013), (.009, .0155)], H, root, Matrix.Translation(at(-X - .012, y + dy, .021)), 10, 30)
        add('HingeStrap', *cube((.036, .008, .026), bevel=.002, rot=None), H, root, shade=0).data.transform(Matrix.Translation(at(-X + .006, y, .026)) @ Matrix.Rotation(-(X - .006) / .25, 4, 'Z'))
    # the draft dial: four slots cut through a disc, the fire showing behind them
    dy_, zf = .262, R(.262) + .0165; A = 64; RR = [.0, .011, .015, .036, .0445]
    slot = lambda k: abs(((k + .5) / A * 4 + .5) % 1 - .5) < .24
    lathe('Window', [(.039, 0), (.039, .002), (0, .002)], GL, root, Matrix.Translation(G(0, dy_, zf - .001)) @ Matrix.Rotation(pi / 2, 4, 'X'), 24, 0)
    vs, fs = [], []; pt = lambda r, k, z: G(sin(k / A * 2 * pi) * r, dy_ + cos(k / A * 2 * pi) * r, zf + z)
    def quad(*q): b = len(vs); vs.extend(q); fs.append((b, b + 1, b + 2, b + 3))
    for k in range(A):
        for i in range(4):
            if i == 2 and slot(k):
                quad(pt(RR[2], k, 0), pt(RR[2], k + 1, 0), pt(RR[2], k + 1, .009), pt(RR[2], k, .009)); quad(pt(RR[3], k, .009), pt(RR[3], k + 1, .009), pt(RR[3], k + 1, 0), pt(RR[3], k, 0)); continue
            quad(pt(RR[i], k, .009), pt(RR[i], k + 1, .009), pt(RR[i + 1], k + 1, .009), pt(RR[i + 1], k, .009))
            if i == 2:
                for kk, on_ in ((k, slot(k - 1)), (k + 1, slot(k + 1))):
                    if on_: quad(pt(RR[2], kk, 0), pt(RR[3], kk, 0), pt(RR[3], kk, .009), pt(RR[2], kk, .009))
        quad(pt(RR[4], k, .009), pt(RR[4], k + 1, .009), pt(RR[4] + .0015, k + 1, -.004), pt(RR[4] + .0015, k, -.004))
    add('Grate', vs, fs, H, root, shade=30, recalc=False)
    balls('DialScrew', [(G(0, dy_, zf + .009), Vector((0, -1, 0)))], .0075, H, root, seg=10)
    # the brass latch across the door's edge
    M = Matrix.Translation(at(X - .006, .392, .029)) @ Matrix.Rotation((X - .006) / .25, 4, 'Z')
    add('Knob', *merge([cube((.052, .011, .02), (-.014, 0, 0), .003), revolve([(.0165, 0), (.0165, .009), (.013, .013), (.009, .013), (.0085, .017), (.005, .02), (0, .0205)], Matrix.Translation((.012, .006, 0)) @ Matrix.Rotation(pi / 2, 4, 'X'), 14)]), BR, root, shade=30).data.transform(M)
    lathe('Pipe', [(.07, .69), (.07, 2.59)], I, root, Matrix.Translation(G(0, 0, -.05)), 10, 0)
    lathe('PipeFoot', [(.088, .7), (.088, .712), (.079, .722), (.068, .722)], I, root, Matrix.Translation(G(0, 0, -.05)), 10, 0)
    lathe('Collar', [(.071, 2.545), (.1, 2.555), (.108, 2.563), (.108, 2.592), (.1, 2.6), (.06, 2.6), (.056, 2.56), (0, 2.56)], I, root, Matrix.Translation(G(0, 0, -.05)), 10, 0)

# ================================================================ the wall clock (game axes): the dial's centre at the wall
def clock(root):
    W, WD, BR = old('DecWood', 0x6A4128, .7), old('DecWoodDark', 0x4A2E1B, .75), old('DecBrass', 0xC9A04F, .35)
    FACE, INK, BACK = old('ClockFace', 0xF4E8D4, .8), old('ClockInk', 0x2B1D14, .5), old('ClockDropBack', 0x2A1A12, .8)
    out = Matrix.Rotation(pi / 2, 4, 'X'); CR, FZ = .2, .057   # revolved round the game's z, toward the room
    lathe('ClockCase', [(.2, 0), (.232, 0), (.243, .012), (.246, .032), (.241, .05), (.229, .0625), (.216, .066), (.208, .062), (.206, .052)], W, root, out, 24, 0)
    lathe('ClockBezel', [(.209, .05), (.209, .064), (.2065, .068), (.2, .068), (.1965, .064), (.1965, .054)], BR, root, out, 48, 40)
    lathe('ClockFace', [(.2, .05), (.2, FZ), (0, FZ)], FACE, root, out, 48, 30)
    def bars(name, ks, r0, r1, w):
        parts = []
        for k in ks: a = k / 60 * 2 * pi; r = (r0 + r1) / 2; parts.append(cube((w, .002, r1 - r0), G(sin(a) * r, cos(a) * r, FZ + .0008), rot=Matrix.Rotation(a, 3, 'Y')))
        add(name, *merge(parts), INK, root, shade=0)
    bars('ClockTick', [k for k in range(60) if k % 5], .18, .19, .0038); bars('ClockHourMark', [k for k in range(0, 60, 5) if k % 15], .17, .19, .0075); bars('ClockHourMark', [0, 15, 30, 45], .166, .19, .0105)
    def stroke(x0, x1, w, h, cx, cy): return [G(cx + x + d, cy + y, FZ + z) for z in (0, .0018) for x, y, d in ((x0, -h, 0), (x0, -h, w), (x1, h, w), (x1, h, 0))], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    for k, word in ((0, 'XII'), (3, 'III'), (6, 'VI'), (9, 'IX')):
        a = k / 12 * 2 * pi; cx, cy = sin(a) * .131, cos(a) * .131; wd = {'I': .0062, 'X': .0245, 'V': .0245}; t = .0062; x = cx - (sum(wd[c] for c in word) + .0055 * (len(word) - 1)) / 2; parts = []
        for c in word:
            if c == 'I': parts.append(stroke(0, 0, t, .019, x, cy))
            if c == 'X': parts += [stroke(0, wd[c] - t, t, .019, x, cy), stroke(wd[c] - t, 0, t, .019, x, cy)]
            if c == 'V': parts += [stroke((wd[c] - t) / 2, 0, t, .019, x, cy), stroke((wd[c] - t) / 2, wd[c] - t, t, .019, x, cy)]
            x += wd[c] + .0055
        add('ClockNumeral', *merge(parts), INK, root, shade=0)
    def hand(name, L, w, tail, z):
        h = empty(name, G(0, 0, z), root); pts = [(-w * .55, -tail), (w * .55, -tail), (w * .75, L * .1), (w * 1.55, L * .66), (0, L), (-w * 1.55, L * .66), (-w * .75, L * .1)]
        at_empty([add(name + 'Blade', *slab(pts, .003, lambda u, v, d: G(u, v, z + .0015 + d), .0008, 1), INK, root, shade=0)], h)
    hand('ClockHour', .1, .0068, .016, FZ + .004); hand('ClockMin', .155, .005, .02, FZ + .009)
    lathe('ClockPin', [(.011, 0), (.011, .004), (.009, .008), (.005, .0105), (0, .011)], BR, root, Matrix.Translation(G(0, 0, FZ + .012)) @ out, 14, 60)
    # the pendulum's case: a hollow box, its front a frame with scooped corners, the works in the dark behind it
    X, T, B = .089, -.205, -.46; cy = -.345
    gbox('ClockDrop', -X + .004, X - .004, B + .004, T, 0, .03, W, root, .004)
    ix, it, ib, q = .053, -.253, -.43, .013
    inner = []
    for sx, sy, a0 in ((1, 1, pi), (-1, 1, -pi / 2), (-1, -1, 0), (1, -1, pi / 2)):   # each corner is a quarter circle bitten out
        inner += [(sx * ix + q * cos(a0 + pi / 2 * k / 5), (it if sy > 0 else ib) - cy + q * sin(a0 + pi / 2 * k / 5)) for k in range(6)]
    inner.sort(key=lambda p: math.atan2(p[1], p[0]))   # anticlockwise
    outer = [(X, T - .005 - cy), (-X, T - .005 - cy), (-X, B - cy + .012), (-X + .012, B - cy), (X - .012, B - cy), (X, B - cy + .012)]
    A = sorted({round(math.atan2(y, x), 5) for x, y in outer + inner}); add('ClockDropFrame', *holed(rays(outer, A), rays(inner, A), .032, lambda u, v, w: G(u, v + cy, .026 + w), .0035), W, root, shade=30)
    gbox('ClockDropWindow', -ix - .006, ix + .006, ib - .006, it + .006, .0295, .0315, BACK, root, 0)
    add('ClockDropFinial', *merge([cube((.05, .042, .022), G(0, B - .009, .027), .005), cube((.036, .032, .014), G(0, B - .024, .027), .005)]), WD, root, shade=0)
    pd = empty('ClockPendulum', G(0, -CR - .05, .058), root)
    rod_ = gbox('ClockRod', -.0032, .0032, -.402, -.25, .0445, .0475, BR, root, .0008)
    bob = lathe('ClockBob', [(.026, 0), (.029, .0015), (.029, .005), (.026, .0068), (.012, .0088), (0, .0095)], BR, root, Matrix.Translation(G(0, -CR - .19, .0425)) @ out, 24, 20); at_empty([rod_, bob], pd)

# ================================================================ the gramophone (game axes)
def gramophone(root):
    W, WD, BR, IR = old('DecWood', 0x6A4128, .7), old('DecWoodDark', 0x4A2E1B, .75), old('DecBrass', 0xC9A04F, .35), old('DecIron', 0x2A2725, .5)
    CASE, DARK, FELT, VINYL, LABEL = old('GramCase', 0x6A3A22, .5), old('GramCaseDark', 0x3E2214, .55), old('GramFelt', 0x2E5A3C, 1), old('GramVinyl', 0x141414, .25), old('GramLabel', 0xB8322A, .7)
    HORN, BELL = old('GramHorn', 0xC9A04F, .3, .75), mat('GramHornInside', 0x7E4630, .5)
    TT = .6; V = lambda x, y, z: Matrix.Translation(G(x, y, z)); deck = TT + .155
    def cut(name, w, d, y0, y1, c, m, bev=.004): h = [(-w / 2 + c, -d / 2), (w / 2 - c, -d / 2), (w / 2, -d / 2 + c), (w / 2, d / 2 - c), (w / 2 - c, d / 2), (-w / 2 + c, d / 2), (-w / 2, d / 2 - c), (-w / 2, -d / 2 + c)]; return add(name, *slab(h, y1 - y0, lambda u, v, q: Vector((u, v, (y0 + y1) / 2 + q)), bev, 2), m, root, shade=0)
    cut('GramTableTop', .52, .44, TT - .04, TT, .014, W, .008); gbox('GramTableApron', -.225, .225, TT - .105, TT - .038, -.185, .185, WD, root, .005)
    leg = [(.012, 0), (.018, .006), (.021, .03), (.018, .055), (.0135, .07), (.0135, .08), (.022, .092), (.0245, .105), (.0245, .165), (.022, .178), (.0145, .19), (.0145, .2), (.018, .215), (.0265, .4), (.0265, .425), (.02, .452), (.0145, .462),
           (.0145, .468), (.0225, .48), (.0225, .49), (.015, .5), (.015, .506), (.026, .516), (.026, .562)]
    for sx in (-1, 1):
        for sz in (-1, 1): lathe('GramTableLeg', leg, W, root, V(sx * .2, 0, sz * .16), 8, 0, pi / 8)
    cut('GramShelf', .43, .35, .125, .147, .012, WD)
    for k, (n, c) in enumerate((('BookRed', 0x8E3B32), ('BookBlue', 0x3E5A6E), ('BookRust', 0xA05A34))):   # records in their sleeves, leaning on the back legs
        box('GramSleeve', (.31, .008, .31), G(-.012 + k * .012, .302, -.125 + k * .024), old(n, c, .8), root, .0015, rot=Matrix.Rotation(-.1, 3, 'X'))
    cut('GramBoxBase', .38, .34, TT, TT + .025, .012, DARK); gbox('GramBox', -.17, .17, TT + .022, TT + .142, -.15, .15, CASE, root, .004); cut('GramBoxLid', .36, .32, TT + .138, deck, .02, DARK)
    for sx in (-1, 1):
        for sz in (-1, 1): gbox('GramCorner', sx * .1625 - .0135, sx * .1625 + .0135, TT + .026, TT + .139, sz * .1425 - .0135, sz * .1425 + .0135, BR, root, .005)
    gbox('GramPlate', -.047, .047, TT + .062, TT + .097, .149, .155, BR, root, .002)
    lathe('GramPlatter', [(.122, 0), (.13, .002), (.13, .0065), (.127, .008), (0, .008)], FELT, root, V(-.02, deck, .02), 40, 40)
    rec = empty('Record', G(-.02, TT + .163, .02), root); prof = [(.006, 0), (.119, 0), (.12, .0015), (.119, .003)]
    for k in range(9): r = .112 - k * .0075; prof += [(r + .001, .003), (r, .0025), (r - .001, .003)]   # a few grooves to catch the light
    disc = lathe('GramDisc', prof + [(.006, .003)], VINYL, root, V(-.02, TT + .163, .02), 40, 20); lab = lathe('GramDiscLabel', [(.041, .003), (.0405, .0036), (.006, .0036)], LABEL, root, V(-.02, TT + .163, .02), 28, 30)
    mark = box('GramDiscMark', (.02, .006, .0012), G(.01, TT + .1668, .02), old('GramLabelInk', 0xF2E6CC, .7), root, 0); at_empty([disc, lab, mark], rec)
    lathe('GramSpindle', [(.0065, 0), (.0065, .012), (.0045, .018), (0, .02)], BR, root, V(-.02, TT + .163, .02), 10, 40)
    # the neck: a bolted flange at the back right corner, up and round to the horn's throat, which looks out over the record
    nx, nz = .115, -.105; throat = Vector((.05, TT + .435, -.05)); ax = Vector((-.2, .42, .88)).normalized()
    lathe('GramArmBase', [(.042, 0), (.043, .004), (.04, .009), (.028, .011), (.0265, .018), (.022, .022)], HORN, root, V(nx, deck, nz), 16, 30)
    balls('GramBolt', [G(nx + cos(a) * .034, deck + .0095, nz + sin(a) * .034) for a in [k / 6 * 2 * pi + .3 for k in range(6)]], .0048, HORN, root, seg=6)
    neck = [(nx, deck + .012, nz), (nx + .001, deck + .07, nz - .006), (nx + .003, deck + .14, nz - .012), (nx - .003, deck + .2, nz - .012), (nx - .022, deck + .247, nz + .008), tuple(throat - ax * .02), tuple(throat + ax * .012)]
    tube('GramNeck', spline([G(*p) for p in neck], 5), lambda t: .0195 + .0045 * t, HORN, root, 10, 0)
    Mx = aim(G(*throat), d=G(*ax)); lathe('GramThroat', [(.024, .0), (.031, .003), (.032, .012), (.031, .021), (.026, .024)], HORN, root, Mx, 18, 30)
    # the bell: nine petals, creased where they meet, brown inside and out with a brass rim
    PET, SG, L = 9, 9 * 8, .27; bell = [(t, .023 + .035 * t + .112 * t ** 2.1) for t in [i / 12 for i in range(13)]]
    lobe = lambda a, t: 1 + t ** 1.3 * (.13 * abs(sin(a * PET / 2)) ** .75 - .03); lift = lambda a, t: L * t + .016 * t ** 3 * abs(sin(a * PET / 2))
    def ringp(i, off, k): t, r = bell[i]; a = k / SG * 2 * pi; r = r * lobe(a, t) + off; return Mx @ Vector((cos(a) * r, sin(a) * r, .02 + lift(a, t)))
    for nm, off in (('GramBell', 0), ('GramBellIn', -.0035)): add(nm, *grid(lambda k, i: ringp(i if off == 0 else 12 - i, off, k), SG, 12, True), BELL, root, shade=22, recalc=False)
    tube('GramBellRim', [ringp(12, -.001, k) for k in range(SG)], .0068, HORN, root, 8, 50, closed=True)
    tube('GramThroatRing', [Mx @ Vector((cos(k / 16 * 2 * pi) * .021, sin(k / 16 * 2 * pi) * .021, .03)) for k in range(16)], .003, HORN, root, 6, closed=True)
    # the tonearm: pivoted beside the flange, its sound box resting on the record
    pv, hd = G(.098, deck + .031, -.052), G(.017, deck + .0275, .062)
    lathe('GramTonePost', [(.013, 0), (.013, .004), (.008, .008), (.008, .026)], HORN, root, V(.098, deck, -.052), 10, 30)
    add('GramTonearm', *merge([swept([pv, pv.lerp(hd, .5), hd], lambda t: plank(.013 - .002 * t, .011, .003), up=(0, 0, 1)), revolve([(.014, -.009), (.015, -.007), (.015, .008), (.012, .011), (.006, .012), (.005, .015), (0, .016)], Matrix.Translation(pv), 12), revolve([(.011, -.008), (.012, -.006), (.012, .007), (.009, .01), (0, .011)], Matrix.Translation(hd), 12)]), HORN, root, shade=30)
    d = (hd - pv).normalized(); rz = Matrix.Rotation(math.atan2(d.y, d.x), 3, 'Z'); c = hd + d * .02
    add('GramSoundbox', *merge([cube((.04, .03, .018), c, .004, 1, rz), cube((.022, .02, .008), c + Vector((0, 0, -.0105)), .002, 1, rz), revolve([(.0008, -.0172), (.002, -.012)], Matrix.Translation(c + d * .008), 6)]), HORN, root, shade=0)
    # the crank on the right
    lathe('GramCrankHub', [(.021, 0), (.021, .005), (.016, .009), (.011, .009), (.011, .016)], BR, root, V(.17, TT + .092, .02) @ Matrix.Rotation(pi / 2, 4, 'Y'), 12, 30)
    tube('GramCrank', spline([G(.18, TT + .092, .02), G(.197, TT + .092, .02), G(.204, TT + .084, .024), G(.205, TT + .066, .033), G(.207, TT + .055, .038), G(.222, TT + .052, .04)], 4), .0058, BR, root, 8)
    turned('GramCrankKnob', G(.216, TT + .052, .04), G(.268, TT + .052, .04), [(0, .007), (.06, .0095), (.3, .0095), (.7, .0135), (.9, .0135), (1, .009)], WD, root, 8, 0)

# ================================================================ the armchair (Blender axes: front -Y, up Z)
def _tilt(a): return Matrix.Rotation(a, 3, 'X')
def _keyhole(cx, cz, r, hw, z0, n=22, neck=.62):
    """The rolled arm's end: a round scroll running down into a straight panel."""
    a0 = -neck; pts = [(cx + r * cos(a), cz + r * sin(a)) for a in [a0 + (pi - 2 * a0) * k / n for k in range(n + 1)]]
    side = [(hw + (abs(pts[-1][0] - cx) - hw) * f, cz - r * sin(neck) - g * r) for f, g in ((.45, .16), (.12, .38), (0, .7))]
    return pts + [(cx - x, z) for x, z in side] + [(cx - hw, (cz + z0) / 2 - .04), (cx - hw, z0), (cx + hw, z0), (cx + hw, (cz + z0) / 2 - .04)] + [(cx + x, z) for x, z in side[::-1]]
def armchair(root):
    F = mat('Fabric', 0x8E3B35, .9, tex=weave); CU = mat('Cushion', 0xD9C3A0, .9, tex=weave); W = old('Wood', 0x6A4128, .7); BT = old('Button', 0x3A2418, .6); NL = old('Nail', 0xC9A04A, .3)
    for sx in (-1, 1):
        for sy in (-1, 1): lathe('ACFoot', [(.017, 0), (.023, .006), (.025, .016), (.022, .026), (.029, .034), (.035, .05), (.036, .062), (.03, .076), (.034, .084), (.036, .112)], W, root, Matrix.Translation((sx * .33, sy * .29, 0)), 12, 28)
    base = add('ACBase', *pad((.8, .74, .27), .035, (0, 0, .235), n=10), F, root, uv=WV)
    # arms: the padded side and the roll in one, a flat panel on the front with nails round the scroll
    arms, fronts, nails, seams = [], [], [], []
    for s in (-1, 1):
        c = s * .372; arm = add('ACArm', *slab(_keyhole(c, .606, .086, .066, .19), .74, lambda u, v, w: (u, -w - .012, v), .022, 3), F, root, shade=50, uv=WV); arms.append(arm)
        o = _keyhole(c, .604, .076, .057, .215); fr = add('ACArmFront', *slab(o, .026, lambda u, v, w: (u, -.385 - w, v), .006, 2), F, root, shade=50, uv=WV); fronts.append(fr)
        o2 = _keyhole(c, .604, .066, .047, .226); o2 = o2[-5:] + o2[:-5]   # from the foot of one side, over the scroll, to the foot of the other
        seams.append(Skin(fr).path([(p.x, -1, p.y) for q, e in zip(o2, o2[1:-1]) for p in line((*q, 0), (*e, 0), 4)[:4]] + [(o2[-2][0], -1, o2[-2][1])], (0, 1, 0)))
        nails += [(Vector((c + .052 * cos(a), -.398, .604 + .052 * sin(a))), Vector((0, -1, 0))) for a in [-.75 + (pi + 1.5) * k / 12 for k in range(13)]] + [(Vector((c, -.398, z)), Vector((0, -1, 0))) for z in (.47, .39, .31)]
        side = Skin(arm, base); seams.append(side.path([(s * 2, y, .5) for y in np.linspace(-.35, .34, 16)], (-s, 0, 0))); seams.append(side.path([(s * 2, y, .378) for y in np.linspace(-.35, .34, 16)], (-s, 0, 0)))
    balls('ACNail', nails, .0092, NL, root, flat=.75)
    # the seat cushion: crowned, its front bowed over the rail, piped along both edges
    def plumpen(p, u, v, w): f = (1 - u * u) * (1 - v * v); p.z += .024 * f if w > 0 else 0; p.y -= .022 * (1 - u * u) * (v < 0) * v * v; p.x *= 1 + .012 * (1 - w * w); return p
    seat = add('ACCushion', *pad((.575, .62, .145), .034, (0, -.068, .437), n=14, fn=plumpen), CU, root, uv=WV); seat_skin, pipes = Skin(seat), []
    for z in (.496, .381):
        q = []
        for k in range(72):
            a = k / 72 * 2 * pi; h = seat_skin.hit((cos(a) * 2 * .46, -.068 + sin(a) * 2 * .5, z), (-cos(a) * .46, -sin(a) * .5, 0)); q.append(h[0] + h[1] * .001)
        pipes.append(swept(q, lambda t: ring(.0062, 6), closed=True))
    add('ACPipe', *merge(pipes), CU, root, shade=60, uv=WV)
    # the back, leaning, with a roll along its top between the wings
    back = add('ACBack', *pad((.68, .17, .7), .05, (0, .305, .71), _tilt(-.12), n=10), F, root, uv=WV)
    roll = add('ACBackRoll', *pad((.68, .2, .15), .062, (0, .325, 1.04), _tilt(-.12), n=12), F, root, shade=70, uv=WV)
    band = add('ACBackBand', *pad((.6, .1, .13), .045, (0, .235, .935), _tilt(-.14), n=10), F, root, shade=70, uv=WV)
    tuft = [(-.155, .085), (0, .085), (.155, .085), (-.08, -.085), (.08, -.085)]
    def quilted(p, u, v, w):
        if w < 0: return p
        p.z += .034 * (1 - u * u) * (1 - v * v)
        for a, b in tuft:
            d = math.hypot(p.x - a, p.y - b); th = math.atan2(p.y - b, p.x - a); p.z -= .034 * math.exp(-(d / .03) ** 2) + .016 * math.exp(-(d / .062) ** 2) * (1 + .75 * cos(th * 8)) * min(1, d / .02)
        return p
    v_, f_ = pad((.545, .47, .13), .038, n=34, fn=quilted); M = Matrix.Translation((0, .16, .715)) @ Matrix.Rotation(pi / 2 - .2, 4, 'X')
    bk = add('ACBackPillow', [M @ p for p in v_], f_, F, root, shade=80, uv=WV); sk = Skin(bk)
    for a, b in tuft: p = M @ Vector((a, b, 0)); h = sk.hit((p.x, -1, p.z + .012), (0, 1, 0)); lathe('ACButton', [(.0165, -.004), (.0165, .003), (.011, .0085), (0, .0105)], BT, root, aim(h[0], d=h[1]), 8, 0)
    edge = [(.2475 * x, .21 * y) for x, y in [(-1, -.9), (-1, 0), (-1, .8), (-.9, 1), (0, 1), (.9, 1), (1, .8), (1, 0), (1, -.9)]]; seams.append(sk.path([(M @ Vector((q.x, q.y, 0))) - Vector((0, 1, 0)) for q in spline([Vector((*e, 0)) for e in edge], 6)], (0, 1, 0)))
    # wings: tall padded sides that curve forward from the back and run down into the arms
    side = [(.31, .6), (.36, .72), (.4, .88), (.432, 1.02), (.42, 1.085), (.36, 1.112), (.28, 1.108), (.19, 1.085), (.115, 1.02), (.09, .93), (.1, .83), (.118, .74), (.115, .66), (.12, .6)]
    outl = [(q.x, q.y) for q in spline([Vector((y, z, 0)) for y, z in side], 4)]
    for s in (-1, 1):
        to = lambda u, v, w, s=s: (s * (.355 + max(0, .24 - u) * .16) + w * s, u, v)
        wg = add('ACWing', *slab(outl, .125, to, .045, 4), F, root, shade=60, uv=WV); sk = Skin(wg)
        ins = [(q.x + (.24 - q.x) * .17, q.y + (.86 - q.y) * .09) for q in spline([Vector((y, z, 0)) for y, z in side[1:-2]], 5)]
        seams.append(sk.path([(s * 2, y, z) for y, z in ins if z > .72], (-s, 0, 0)))
        seams.append(sk.path([(s * (.35 + .02), -1, z) for z in np.linspace(.72, 1.07, 14)], (0, 1, 0)))
    sk = Skin(base); f = [(-.37, z) for z in (.33, .27, .2)] + [(-.36, .155), (-.34, .138)] + [(x, .135) for x in np.linspace(-.3, .3, 14)] + [(.34, .138), (.36, .155)] + [(.37, z) for z in (.2, .27, .33)]
    seams.append(sk.path([(x, -1, z) for x, z in f], (0, 1, 0))); seams.append(sk.path([(x, -1, .345) for x in np.linspace(-.3, .3, 16)], (0, 1, 0)))
    for s in (-1, 1): seams.append(sk.path([(s, y, .135) for y in np.linspace(-.33, .33, 16)], (-s, 0, 0)))
    seams.append(Skin(roll, band).path([(x, -1, .99) for x in np.linspace(-.27, .27, 16)], (0, 1, 0)))
    stitches('NoColACStitch', seams, root)
    # the striped throw over the left arm (as you face the chair), long side out, a soft fold or two in it
    TH, ST = mat('Throw', 0xDEC79E, .95, tex=weave), mat('ThrowStripe', 0xB9483B, .95, tex=weave); c = -.372
    path = [(c + .102, .575), (c + .102, .61)] + [(c + .096 * cos(a), .606 + .096 * sin(a)) for a in [pi * k / 8 for k in range(1, 8)]] + [(c - .097, .6), (c - .099, .54), (c - .101, .47), (c - .104, .4), (c - .108, .33)]
    P = spline([Vector((x, z, 0)) for x, z in path], 3); NV, NU = len(P) - 1, 18
    def lie(i, j):
        t, u = j / NV, i / NU; p = P[j]; hang = max(0, t - .55) / .45; fold = sin(u * 13 + .6) * (.002 + .009 * hang) + .003 * sin(u * 5 + t * 6)
        nn = (P[min(NV, j + 1)] - P[max(0, j - 1)]).normalized(); nn = Vector((nn.y, -nn.x)); nn = -nn if nn.dot(Vector((p.x - c, p.y - .606))) < 0 else nn
        q = Vector((p.x, p.y)) + nn * (max(-.002, fold) + .004); return q.x, -.3 + u * (.32 + .05 * hang) - .025 * hang + .012 * sin(t * 5), q.y + .012 * hang * sin(u * 4)
    v_, f_, rows = cloth(lie, NU, NV, .014); L = [0]
    for a, b in zip(P, P[1:]): L.append(L[-1] + (b - a).length)
    add('ACThrow', v_, f_, [TH, ST], root, [int(L[r] / .058 + .35) % 2 ^ 1 for r in rows], shade=70, uv=WV)

# ================================================================ the rocking chair (Blender axes)
def rocker(root):
    W = old('Wood', 0x6A4128, .7); F = mat('Fabric', 0x8E3B35, .9, tex=weave); TH, ST = mat('Throw', 0xDEC79E, .95, tex=weave), mat('ThrowStripe', 0xB9483B, .95, tex=weave)
    R0 = .98; low = lambda y: R0 - math.sqrt(R0 * R0 - y * y)
    LEG = [(0, .019), (.1, .0225), (.12, .0225), (.135, .031), (.165, .034), (.195, .031), (.21, .024), (.225, .024), (.235, .029), (.255, .029), (.265, .023), (.4, .0285), (.52, .0285), (.68, .022), (.7, .022), (.715, .028), (.735, .028), (.745, .024), (.755, .024), (.77, .032), (.805, .036), (.84, .032), (.86, .025), (1, .027)]
    for s in (1, -1):
        # the runner: one sawn arc touching the floor under the seat, a touch thicker at the nose
        pts = [(s * .28, y, low(y) + .026) for y in np.linspace(-.575, .53, 30)]
        add('Runner', *swept(pts, lambda t: plank(.046, .05 + .01 * max(0, 1 - t / .1) ** 2, .01), up=(0, 0, 1)), W, root, shade=22)
        for y, y1 in ((-.235, -.212), (.235, .212)): turned('RLeg', (s * .28, y, low(y) + .03), (s * .268, y1, .425), LEG, W, root, 12, 28)
        turned('RStretch', (s * .275, -.225, .235), (s * .275, .225, .235), [(0, .0115), (.5, .0135), (1, .0115)], W, root, 8, 0)
        turned('RPost', (s * .262, .215, .43), (s * .272, .362, 1.125), [(0, .026), (.42, .029), (.6, .027), (.62, .033), (.645, .034), (.67, .033), (.68, .027), (.7, .027), (.71, .031), (.73, .031), (.74, .025), (.9, .029), (.935, .029), (.945, .034), (.965, .034), (.975, .022), (1, .022)], W, root, 12, 28)
        lathe('RFinial', [(.022, -.03), (.033, -.02), (.037, 0), (.033, .02), (.018, .036), (0, .04)], W, root, aim((s * .273, .369, 1.15), d=(s * .014, .2, 1)), 8, 0)
        # the arm: narrow where it meets the post, sweeping out to a broad paw that rolls over its support
        A = [(s * .288, .278, .70), (s * .298, .18, .703), (s * .312, .05, .705), (s * .325, -.08, .698), (s * .333, -.19, .688), (s * .337, -.262, .684), (s * .338, -.318, .676)]
        add('RArm', *swept(spline(A, 4), lambda t: plank(.043 + .012 * t + .034 * max(0, (t - .45) / .55) ** 1.5 - .05 * max(0, (t - .9) / .1) ** 2, .034 - .012 * max(0, (t - .9) / .1), .008), up=(0, 0, 1)), W, root, shade=22)
        turned('RArmPost', (s * .292, -.222, .455), (s * .328, -.235, .68), [(0, .021), (.1, .021), (.2, .018), (.38, .0265), (.5, .0265), (.72, .016), (.8, .016), (.93, .027), (1, .029)], W, root, 12, 28)
    add('RSeat', *slab([(-.305, -.26), (.305, -.26), (.305, .25), (-.305, .25)], .046, lambda u, v, w: (u, v, .441 + w), .009, 1), W, root, shade=0)
    for y in (-.205, .205): box('RSeatRail', (.48, .035, .035), (0, y, .405), W, root, .006)
    def dome(p, u, v, w): p.z += .02 * (1 - u * u) * (1 - v * v) if w > 0 else 0; return p
    cu = add('RCushion', *pad((.49, .44, .07), .026, (0, -.025, .497), n=14, fn=dome), F, root, shade=70, uv=WV); sk = Skin(cu); pp = []
    for z in (.513, .479):
        q = [sk.hit((cos(a), -.025 + sin(a) * .92, z), (-cos(a), -sin(a) * .92, 0)) for a in [k / 64 * 2 * pi for k in range(64)]]; pp.append(swept([h[0] + h[1] * .0008 for h in q], lambda t: ring(.005, 6), closed=True))
    add('NoColRPiping', *merge(pp), F, root, shade=60, uv=WV)
    for s in (-1, 1): tube('RTie', spline([(s * .225, .17, .497), (s * .246, .188, .5), (s * .29, .198, .492), (s * .297, .232, .487), (s * .268, .252, .483), (s * .232, .236, .478)], 4), .0055, F, root, 6, uv=WV)
    cv = lambda x: .1 * x * x   # the rails bow back a touch
    arc = lambda y, z, k: [(x, y + cv(x), z + k * (1 - (x / .26) ** 2)) for x in np.linspace(-.262, .262, 13)]
    add('RTopRail', *swept(arc(.36, 1.085, .022), lambda t: plank(.036, .09, .01), up=(0, -.15, 1)), W, root, shade=22); add('RMidRail', *swept(arc(.262, .64, .004), lambda t: plank(.03, .05, .008), up=(0, -.2, 1)), W, root, shade=22)
    for i in range(7):
        x = -.2 + i * .2 / 3; turned('RSpindle', (x, .222 + cv(x), .455), (x, .35 + cv(x), 1.05), [(0, .0095), (.12, .0125), (.17, .0085), (.19, .0085), (.21, .012), (.235, .012), (.25, .008), (.4, .0085), (.52, .0125), (.62, .0085), (.64, .0085), (.66, .0125), (.69, .0125), (.71, .008), (1, .0095)], W, root, 8, 28)
    # the throw: doubled over the crest rail, short in front, long behind with one red band and knotted tassels
    path = [(.308, .985), (.322, 1.04), (.33, 1.09), (.34, 1.127), (.366, 1.15), (.398, 1.142), (.413, 1.11), (.416, 1.05), (.417, .97), (.417, .89), (.415, .81), (.412, .745)]
    P = spline([Vector((y, z, 0)) for y, z in path], 3); NV, NU = len(P) - 1, 20
    def lie(i, j):
        u = i / NU * 2 - 1; t = j / NV; x = u * (.228 - .006 * sin(t * 9)); p = P[j]; hang = max(0, t - .5) * 2; arch_ = .02 * (1 - (x / .26) ** 2) * max(0, 1 - abs(t - .3) * 2.2)
        return x, p.x + cv(x) + (.005 * sin(u * 8 + 1) + .003 * sin(u * 15)) * (.35 + hang) * (1 if t > .4 else -.6), p.y + arch_ + .005 * sin(u * 5) * hang
    v_, f_, rows = cloth(lie, NU, NV, .017); add('Throw', v_, f_, [TH, ST], root, [1 if .83 < P[r].y < .905 and r > NV / 2 else 0 for r in rows], shade=70, uv=WV)
    tas = []
    for k in range(11):
        i = round(k / 10 * NU); e = Vector(lie(i, NV)); e.x *= .97; tas.append(revolve([(0, .006), (.0035, 0), (.0035, -.008), (.008, -.014), (.008, -.02), (.0045, -.025), (.0085, -.05), (.0075, -.062), (0, -.064)], Matrix.Translation(e + Vector((0, 0, .004))), 6))
    add('ThrowFringe', *merge(tas), TH, root, shade=50, uv=WV)

# ================================================================ the fishing rod (Blender axes: grip at the origin, shaft +Z, reel +Y)
# Grandma Ada's split-cane rod: six strips of honey cane, burgundy silk, brass and walnut. A little stouter than a real one, so it
# reads in the hand; one mesh per material, so it stays cheap to draw.
GUIDES = [(.46, .0125), (.64, .0105), (.82, .0088), (.985, .0074), (1.13, .0062)]   # height, ring radius
ROD_Z0, ROD_JOINT, ROD_Z1 = .286, .735, 1.25   # the cane's foot, the ferrule between its two pieces, the tip
def blank_r(z): return .0104 - (z - ROD_Z0) / (ROD_Z1 - ROD_Z0) * .0066
def rod_y(z): return .06 * max(0, (z - .5) / .75) ** 2.2   # it bows a little under its own weight, toward the reel's side
def cane():
    """Six strips of split cane side by side: fine grain, a dark seam between them, and staggered nodes. One tile is 36 cm long."""
    w, h = 192, 512; y, x = np.mgrid[0:h, 0:w]; rnd = np.random.default_rng(9); s = x // 32; u = (x % 32 + .5) / 32
    v = .93 + rnd.uniform(-.07, .05, 6)[s] + np.repeat(rnd.uniform(-.055, .045, w)[None], h, 0)
    v -= .30 * np.clip((np.abs(u - .5) - .43) / .07, 0, 1)
    d = np.abs((y / h - np.array([.10, .43, .77, .27, .60, .93])[s] + .5) % 1 - .5) * h   # each strip's node, pixels away
    v -= .42 * np.exp(-(d / 3.2) ** 2) + .13 * np.exp(-(d / 13) ** 2)
    return _image('UpCane', np.stack([np.clip(v, 0, 1), np.clip(v, 0, 1) ** 1.18, np.clip(v, 0, 1) ** 1.45, np.ones_like(v)], -1))

def fishing_rod(root):
    CK, CKD, CN = mat('RodCorkGrip', 0xDDB07A, .9, tex=cork), mat('RodCorkDark', 0x7A4E30, .9), mat('RodCane', 0xD6A964, .4, tex=cane)
    SILK, TRIM, BR = mat('RodWrap', 0x8E2A2A, .5), mat('RodWrapTrim', 0xEBCB86, .5), mat('RodBrass', 0xDDA648, .34, .45)
    WAL, EN, RUB, LN = mat('RodWalnut', 0x7C4A2A, .42), mat('ReelEnamel', 0x2C5560, .35, .1), old('Rubber', 0x2A211C, .8), old('Line', 0xEDE6D6, .5)
    brass, silk, trim, dark, wood = [], [], [], [], []

    # the grip: ten cork rings, full in the palm and flared at the front, a dark ring near each end
    def g_r(z): t = (z + .02) / .22; return .0178 + .0042 * sin(pi * min(1, t * 1.15)) ** 1.2 + .0026 * max(0, (t - .8) / .2) ** 2
    lathe('RodButt', [(0, -.043), (.010, -.0425), (.0165, -.039), (.0192, -.033), (.0195, -.026), (.0185, -.0205), (.0165, -.0195)], RUB, root, seg=20)
    brass.append(revolve([(.0165, -.0215), (.0194, -.021), (.0197, -.0185), (.0194, -.016), (.0165, -.0155)], seg=20))
    n, pale, uv = 20, [], []
    for i in range(10):
        a, b = -.017 + i * .0217, -.017 + (i + 1) * .0217
        p = [(g_r(a) - .0009, a), (g_r(a + .0016), a + .0016), (g_r((a + b) / 2) + .0002, (a + b) / 2), (g_r(b - .0016), b - .0016), (g_r(b) - .0009, b)]
        if i in (1, 8): dark.append(revolve(p, seg=n, cap=False)); continue
        pale.append(revolve(p, seg=n, cap=False))
        uv += [(k_ / n * 2, z / .07) for q in range(4) for k in range(n) for k_, z in ((k, p[q][1]), (k + 1, p[q][1]), (k + 1, p[q + 1][1]), (k, p[q + 1][1]))]
    add('RodCork', *merge(pale), CK, root, shade=50, uv=uv)

    # the reel seat: walnut between two brass hoods, with the winding check where the cane begins
    def hood(a, b, lip): return revolve([(.012, a), (.0168, a), (.0182, a + .0018), (.0182, a + .0048), (.0170, a + .0062), (.0170, b - .0062), (.0182, b - .0048), (.0182, b - .0018), (lip, b), (.0095, b)], seg=20)
    brass += [hood(.199, .221, .0168), hood(.266, .287, .0150)]
    wood.append(revolve([(.0140, .219), (.0148, .226), (.0143, .243), (.0148, .260), (.0140, .268)], seg=20))
    brass.append(revolve([(.0148, .286), (.0142, .2895), (.0126, .2905), (.0126, .2945), (.0104, .297), (.0090, .297)], seg=16))

    # the cane: a six-sided shaft in two pieces, its corners just eased; the lower piece is straight, so the hand lines up on it
    def shaft(name, z0, z1, steps):
        zs = [z0 + (z1 - z0) * i / steps for i in range(steps + 1)]; m = 12
        ang = [(i // 2 * 60 + (-23 if i % 2 == 0 else 23)) * pi / 180 for i in range(m)]
        vs, fs = swept([(0, rod_y(z), z) for z in zs], lambda t: [(cos(a) * blank_r(z0 + (z1 - z0) * t), sin(a) * blank_r(z0 + (z1 - z0) * t)) for a in ang], up=(0, 1, 0))
        U = [i // 2 / 6 + (.012 if i % 2 == 0 else 1 / 6 - .012) for i in range(m)]; uv = []
        for i in range(steps):
            for q in range(m): a, b = U[q], U[(q + 1) % m] + (1 if q == m - 1 else 0); uv += [(a, zs[i] / .36), (b, zs[i] / .36), (b, zs[i + 1] / .36), (a, zs[i + 1] / .36)]
        add(name, vs, fs, CN, root, shade=20, uv=uv + [(.08, .5)] * (2 * m))
    shaft('RodBlank', ROD_Z0, ROD_JOINT, 6); shaft('RodCaneTop', ROD_JOINT, ROD_Z1 - .004, 14)

    def frame(z): t = Vector((0, rod_y(z + .002) - rod_y(z - .002), .004)); return aim((0, rod_y(z), z), d=t)
    def wrap(z, half, turns=None):
        """Silk thread wound round the cane, with a gold edge at each end."""
        b = blank_r(z); M = frame(z); k = turns or max(3, round(half / .0032)); step = 2 * half / k; p = [(b - .001, -half)]
        for i in range(k): h = -half + i * step; p += [(b + .0010, h + step * .06), (b + .0018, h + step * .3), (b + .0018, h + step * .7), (b + .0010, h + step * .94)]
        silk.append(revolve(p + [(b - .001, half)], M, 14, cap=False))
        for s in (-1, 1): h = s * (half + .0015); trim.append(revolve([(b - .001, h - .0015), (b + .0013, h - .0012), (b + .0013, h + .0012), (b - .001, h + .0015)], M, 14, cap=False))
    wrap(.310, .010); wrap(.352, .0045); wrap(.366, .0045)   # over the check, and two for show

    # the brass ferrule that joins the two pieces, silk above and below it
    b = blank_r(ROD_JOINT); brass.append(revolve([(b - .001, -.026), (b + .0016, -.025), (b + .0016, -.004), (b + .0030, -.003), (b + .0030, .003), (b + .0016, .004), (b + .0012, .021), (b - .001, .022)], frame(ROD_JOINT), 18, cap=False))
    wrap(ROD_JOINT - .034, .006); wrap(ROD_JOINT + .030, .006)

    # guides: a brass ring standing on two feet, each foot bound down with silk; the line runs through the middle
    pts = []
    for z, r in GUIDES:
        b, M = blank_r(z), frame(z); q = Vector((0, b + r + .0035, 0)); pts.append(M @ q); w = .0011 + r * .06
        brass.append(swept([M @ (q + Vector((cos(a) * r, sin(a) * r, 0))) for a in [k / 20 * 2 * pi for k in range(20)]], lambda t: ring(w, 7), closed=True))
        for s in (-1, 1):
            brass.append(swept([M @ Vector(p) for p in ((0, b - .0012, s * .026), (0, b - .0004, s * .013), (0, b + .0016, s * .0095), (s * r * .45, q.y - r * .89, 0))], lambda t: ring(w * .95, 6)))
            wrap(z + s * .0195, .006)
    M = frame(ROD_Z1 - .003); tip = M @ Vector((0, .0072, .004))
    brass += [revolve([(.0036, -.020), (.0050, -.019), (.0050, .001), (.0036, .004), (0, .0046)], M, 12), swept([tip + M.to_3x3() @ Vector((cos(a) * .0042, sin(a) * .0042, 0)) for a in [k / 16 * 2 * pi for k in range(16)]], lambda t: ring(.0014, 7), closed=True)]
    wrap(ROD_Z1 - .034, .008)
    brass.append(swept([(0, b_, z) for b_, z in ((.0095, .322), (.0125, .3245), (.0165, .328), (.0165, .333), (.0125, .3365), (.0095, .339))], lambda t: ring(.0011, 6)))   # the hook keeper

    # the reel: two pierced enamel plates in brass rims, joined by pillars round a full spool of line
    c = Vector((0, .064, .243)); R = .0425; X = Matrix.Translation(c) @ Matrix.Rotation(pi / 2, 4, 'Y'); X2 = Matrix.Translation(c) @ Matrix.Rotation(-pi / 2, 4, 'Y')
    def plate(M):
        bm = bmesh.new(); circles = [((0, 0), R - .002, 36)] + [((cos(a) * .0262, sin(a) * .0262), .0062, 14) for a in [k / 8 * 2 * pi for k in range(8)]]
        for (x, y), r, k in circles:
            v = [bm.verts.new((x + cos(i / k * 2 * pi) * r, y + sin(i / k * 2 * pi) * r, .0145)) for i in range(k)]
            for i in range(k): bm.edges.new((v[i], v[(i + 1) % k]))
        bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=list(bm.edges))
        top = list(bm.faces); e = bmesh.ops.extrude_face_region(bm, geom=top, use_keep_orig=True); bmesh.ops.translate(bm, vec=(0, 0, .0022), verts=[g for g in e['geom'] if isinstance(g, bmesh.types.BMVert)])
        bm.verts.index_update(); out = [M @ v.co for v in bm.verts], [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free(); return out
    add('ReelPlates', *merge([plate(X), plate(X2)]), EN, root, shade=30)
    rim = [(R - .0035, .0135), (R - .0035, .0172), (R - .0025, .0184), (R, .0186), (R + .0012, .0175), (R + .0012, .0135), (R, .0125), (R - .0025, .0125), (R - .0035, .0135)]
    for m in (X, X2):
        brass += [revolve(rim, m, 36, cap=False), revolve([(.0125, .0160), (.0125, .0178), (.0110, .0188), (.0070, .0190), (.0060, .0215), (.0040, .0228), (0, .0230)], m, 20)]
        brass += [revolve([(.0024, .0160), (.0022, .0180), (0, .0188)], m @ Matrix.Translation((cos(a) * .0355, sin(a) * .0355, 0)), 8) for a in [(k + .5) / 4 * 2 * pi for k in range(4)]]
    for k in range(6): a = k / 6 * 2 * pi; p = Vector((0, cos(a) * (R - .0012), sin(a) * (R - .0012))); brass.append(swept([c + p + Vector((-.014, 0, 0)), c + p + Vector((.014, 0, 0))], lambda t: ring(.0017, 8)))
    coil = [(.004, -.0140)]
    for k in range(10): x = -.0140 + k * .0028; coil += [(.0340, x + .0002), (.0353, x + .0009), (.0353, x + .0019), (.0340, x + .0026)]
    lathe('ReelSpool', coil + [(.004, .0140)], LN, root, X, 28, 60)
    # the crank: a curved brass arm with a walnut knob at one end and a counterweight at the other
    kn = c + Vector((.0225, .0255, .0120)); u = (kn - c - Vector((.0225, 0, 0))); mid = c + Vector((.0225, 0, 0))
    brass.append(swept(spline([mid - u * .52, mid - u * .2 + Vector((.0006, 0, .002)), mid + Vector((.001, 0, 0)), mid + u * .5 + Vector((.0006, 0, -.003)), kn], 4), lambda t: ring(.0030, 8, .6), up=(1, 0, 0)))
    brass += [revolve([(.0052, -.002), (.0060, -.0005), (.0060, .002), (.0048, .0035), (0, .004)], Matrix.Translation(mid - u * .52) @ Matrix.Rotation(pi / 2, 4, 'Y'), 14), revolve([(.0050, -.002), (.0050, .0022), (.0040, .003), (0, .003)], Matrix.Translation(kn) @ Matrix.Rotation(pi / 2, 4, 'Y'), 14)]
    K = Matrix.Translation(kn) @ Matrix.Rotation(pi / 2, 4, 'Y')
    wood.append(revolve([(.0040, .0025), (.0056, .0040), (.0044, .0080), (.0050, .0130), (.0074, .0175), (.0078, .0205), (.0064, .0232), (.0030, .0242)], K, 14)); brass.append(revolve([(.0026, .0235), (.0024, .0250), (0, .0256)], K, 8))
    # the foot: a saddle under the hoods, and a stem to the cage
    brass += [slab([(.0125, -.031), (.0160, -.031), (.0186, -.020), (.0205, -.008), (.0205, .008), (.0186, .020), (.0160, .031), (.0125, .031)], .013, lambda u, v, w: (w, u, .243 + v), .0014, 2), cube((.022, .0060, .017), (0, .0215, .243), .0016, 2)]

    lay = lambda name, parts, m, shade=35: add(name, *merge(parts), m, root, shade=shade)
    lay('RodBrass', brass, BR, 40); lay('RodWrap', silk, SILK, 60); lay('RodWrapTrim', trim, TRIM, 40); lay('RodCorkRing', dark, CKD, 50); lay('RodSeat', wood, WAL, 40)
    # the line leaves the winding at the tangent toward the first guide
    v = Vector((pts[0].y - c.y, pts[0].z - c.z)); D = v.length; a = math.atan2(v.y, v.x) + math.acos(.0353 / D); off = Vector((0, c.y + .0353 * cos(a), c.z + .0353 * sin(a)))
    tube('RodLine', [off] + pts + [tip], .0007, LN, root, 5)
    empty('RodTip', tip, root)

# ================================================================ the Christmas tree (Blender axes: pot at the origin)
GIFTS = [(-.42, .28, .26, .22, .2, 'GiftRed', 'Ribbon'), (-.1, .5, .22, .22, .16, 'GiftGreen', 'RibbonRed'), (-.55, -.12, .2, .24, .24, 'GiftBlue', 'Ribbon'),
         (.18, .44, .18, .18, .13, 'GiftCream', 'RibbonRed'), (-.32, -.42, .16, .16, .12, 'GiftGreen', 'Ribbon'), (-.62, .5, .14, .14, .1, 'GiftCream', 'RibbonRed')]
BOUGH = [(0, .14), (.2, .4), (.36, .62), (.53, .88), (.56, .84), (.5, .6), (.62, .78), (.755, 1), (.785, .95), (.64, .5), (.78, .58), (.925, .62), (.945, .55), (.8, .25), (.92, .17), (.985, .07)]   # half a forked bough: along it, across it
def _bough():
    """The bough's flat pattern, both halves: [(s, w, on the edge?)] and its triangles. The edge is a bevel all round."""
    bm = bmesh.new(); k = .3   # as wide as it will be on the tree, so the bevel comes out even
    bm.faces.new([bm.verts.new((s, w * k, 0)) for s, w in BOUGH] + [bm.verts.new((1.01, 0, 0))] + [bm.verts.new((s, -w * k, 0)) for s, w in BOUGH[::-1]])
    for co, no in [((0, 0, 0), (0, 1, 0))] + [((s, 0, 0), (1, 0, 0)) for s in (.2, .4, .6, .8)]: bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
    bmesh.ops.inset_region(bm, faces=bm.faces[:], thickness=.022, use_even_offset=False, use_boundary=True); bmesh.ops.triangulate(bm, faces=bm.faces[:]); bm.verts.index_update()
    out = [(v.co.x, v.co.y / k, any(len(e.link_faces) == 1 for e in v.link_edges)) for v in bm.verts], [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free(); return out
def multi(name, parts, root, **k):
    """[(verts, faces, material)] in one mesh."""
    ms = list(dict.fromkeys(p[2] for p in parts)); return add(name, *merge([p[:2] for p in parts]), ms, root, [ms.index(p[2]) for p in parts for _ in p[1]], **k)
def xmas_tree(root):
    rnd = random.Random(12); T = Matrix.Translation
    PINE, DARK, STAR, CAP, GOLD = old('Pine', 0x2F5D3A, .95), old('PineDark', 0x234A2E, .95), old('Star', 0xFFD36B, .3), mat('OrnCap', 0xC9A04A, .3), old('OrnGold', 0xE2B13C, .25)
    WK, WKD, TRK, THR, WIRE, GAR = mat('Wicker', 0x6B4226, .8), mat('WickerD', 0x4E2F1C, .85), old('Trunk', 0x4A3222, .9), mat('Thread', 0xE8D8B8, .8), mat('Wire', 0x1E2A1E, .6), old('Garland', 0xD9B04A, .3)
    # a staved bucket standing in five fat coils
    lathe('TreePot', [(.17, .01), (.185, .3), (.165, .3), (.16, .27), (0, .27)], WKD, root, seg=56, shade=20, wob=lambda a, i: 1 - .035 * (round(a / (2 * pi) * 56) % 4 == 0 and i < 2))
    for k in range(5): lathe('PotWeave%d' % k, [(cos(a) * .0185 + .226 - .0075 * k, sin(a) * .0185) for a in [q / 10 * 2 * pi for q in range(11)]], WK if k % 2 else WKD, root, T((0, 0, .03 + .034 * k)), 36, 60, cap=False)
    turned('TreeTrunk', (0, 0, .2), (0, 0, .75), [(0, .06), (1, .045)], TRK, root, 12)
    # the quilted skirt: a twelve-pointed red star on cream, every patch a little puffed
    S1, S2 = mat('Skirt', 0xA93A32, .95), mat('SkirtCream', 0xF4E8D4, .95); P = lambda r, a, z: Vector((cos(a) * r, sin(a) * r, z)); vs, fs, fm = [], [], []
    def fan(loop, top, m):
        b = len(vs); vs.extend(loop + [top]); n = len(loop)
        for k in range(n): fs.append((b + k, b + (k + 1) % n, b + n)); fm.append(m)
    for k in range(12):
        a, h = k / 6 * pi, pi / 12; R = .64
        fan([P(0, 0, .012), P(.35, a - h, .009), P(.575, a, .009), P(.35, a + h, .009)], P(.36, a, .018), 0)
        fan([P(.35, a + h, .009), P(.575, a, .009), P(R * cos(h), a, .009), P(R, a + h, .009), P(R * cos(h), a + 2 * h, .009), P(.575, a + 2 * h, .009)], P(.52, a + h, .018), 1)
        for q, w in ((a, a + h), (a + h, a + 2 * h)): r0, r1 = (R * cos(h), R) if w == a + h else (R, R * cos(h)); b = len(vs); vs += [P(r0, q, .009), P(r1, w, .009), P(r1 + .006, w, 0), P(r0 + .006, q, 0)]; fs.append((b, b + 3, b + 2, b + 1)); fm.append(1)
    add('TreeSkirt', vs, fs, [S1, S2], root, fm, shade=12)
    # nine tiers of forked, folded boughs, each hanging from the trunk and lifting at the tip, shingled over the tier below
    pat, tri = _bough(); inner = [i for i, p in enumerate(pat) if not p[2]]; low = {i: len(pat) + k for k, i in enumerate(inner)}
    # the game's TreeLight (sky.gd) hangs at (-.25, .25, 1.3), just off the needles: the boughs stay back from it, or it burns a white spot
    dent = lambda a, z: 1 - .3 * math.exp(-(((a - .75 * pi + pi) % (2 * pi) - pi) / .6) ** 2 - ((z - 1.3) / .24) ** 2)
    faces = tri + [tuple(low.get(i, i) for i in f[::-1]) for f in tri]; tips, tiers = [], []
    for i, n in enumerate((10, 10, 9, 9, 8, 7, 7, 6, 5)):
        f = i / 8; R0 = .15 + .5 * (1 - f) ** 1.08; zt = .89 + 1.105 * f; H = .5 - .2 * f; hw = pi * R0 / n * 1.52; parts = []; turn = rnd.uniform(0, 1)
        for k in range(n):
            a = (k + turn + rnd.uniform(-.13, .13)) / n * 2 * pi; R = R0 * (1 - .05 * (k % 2)) * rnd.uniform(.95, 1.02) * dent(a, zt - H + .1); dz = -.028 * (k % 2) * (1 - f) + rnd.uniform(-.012, .012); w_ = hw * rnd.uniform(.94, 1.1); bend = rnd.uniform(-.05, .05); r0 = .015 + .045 * (1 - f)
            d, e = Vector((cos(a), sin(a), 0)), Vector((-sin(a), cos(a), 0)); th = .021 - .007 * f
            def at(s, w, h):
                sl = 1.4 * H * max(0, 1 - s) ** .4; nn = (d * sl + Vector((0, 0, R - r0))).normalized(); x = w * w_
                return d * (r0 + (R - r0) * s) + Vector((0, 0, zt + dz - H * (1 - max(0, 1 - s) ** 1.4))) + e * (x + bend * s * s) + nn * (h - .26 * abs(x) * (.35 + .65 * s))
            parts.append(([at(s, w, 0 if ed else th * .6) for s, w, ed in pat] + [at(*pat[i_][:2], -th * .4) for i_ in inner], faces, PINE if rnd.random() < .56 else DARK))
            tips += [(at(1, 0, 0), a, i)] + [(at(.755, s * .98, 0), a, i) for s in (-1, 1)]
        tiers.append(multi('TreeTier%d' % i, parts, root, shade=24, recalc=False))
    lathe('TreeFill', [(.0, .5), (.27, .52), (.015, 1.94), (0, 1.96)], DARK, root, seg=14, shade=0)
    sk = Skin(*tiers)
    # the star
    c = Vector((0, 0, 2.096)); q = [c + Vector((cos(a) * r, 0, sin(a) * r)) for a, r in [(i / 5 * pi + pi / 2, .12 if i % 2 == 0 else .052) for i in range(10)]]; o = Vector((0, .012, 0)); vs = [p - o for p in q] + [p + o for p in q] + [c - Vector((0, .042, 0)), c + Vector((0, .042, 0))]
    add('TreeStar', vs, [t for i in range(10) for t in ((20, i, (i + 1) % 10), (21, 10 + (i + 1) % 10, 10 + i), (i, 10 + i, 10 + (i + 1) % 10, (i + 1) % 10))], STAR, root, shade=0)
    turned('StarStem', (0, 0, 1.95), (0, 0, 2.06), [(0, .012), (1, .012)], CAP, root, 10)
    def string(turns, a0, z0, z1, sag, swags, off, N=900):
        """A thread wound up the tree: it spans from tip to tip, as a real one does, instead of dipping into every gap."""
        w = N // int(abs(turns) * 26); A = [a0 + turns * 2 * pi * k / N for k in range(N)]; Z = [z0 + (z1 - z0) * k / N - sag * abs(sin(pi * swags * k / N)) for k in range(N)]; r = []
        for a, z in zip(A, Z): h = sk.hit((cos(a) * 1.2, sin(a) * 1.2, z), (-cos(a), -sin(a), 0)); r.append(math.hypot(h[0].x, h[0].y) if h else 0)
        m = [max(r[max(0, k - w):k + w + 1]) for k in range(N)]; m = [sum(m[max(0, k - w):k + w + 1]) / len(m[max(0, k - w):k + w + 1]) + off for k in range(N)]
        return [Vector((cos(a) * q, sin(a) * q, z)) for a, q, z in zip(A, [q * (.35 + .65 * dent(a, z)) for a, q, z in zip(A, m, Z)], Z)]
    def every(pts, step):
        out, L = [], step
        for a, b in zip(pts, pts[1:]):
            L += (b - a).length
            if L >= step: out.append((a, (b - a).normalized())); L = 0
        return out
    # string lights, then the cranberry and popcorn garland, wound the other way
    wire = string(4.6, .3, .47, 1.8, .035, 23, .004); tube('NoColLightWire', wire[::3], .0025, WIRE, root, 5)
    for k, (p, t) in enumerate(every(wire, .165)):
        o = Vector((p.x, p.y, 0)).normalized(); d = (o + Vector((0, 0, rnd.uniform(-.3, .5)))).normalized(); F_ = aim(p, d=d)
        multi('Bulb%d' % k, [(*revolve([(.0075, .01), (.0125, .02), (.0125, .026), (.007, .038), (0, .042)], F_, 10), old('Bulb%d' % (k % 3 + 1), (0xFFE7A3, 0xFFB86B, 0xFFF3D1)[k % 3], .3)), (*revolve([(.0062, -.003), (.0075, 0), (.0075, .011), (0, .011)], F_, 8), WIRE)], root, shade=60)
    gar = string(-2.8, 1.2, .6, 1.72, .085, 12, .011); tube('NoColGarlandThread', gar[::3], .0018, GAR, root, 4); beads = []
    ball = lambda p, r, s=7: revolve([(0, -r), (r * .75, -r * .66), (r, 0), (r * .75, r * .66), (0, r)], T(p), s); CR, PO = mat('Cranberry', 0xA8282E, .35), mat('Popcorn', 0xF6EBD0, .9)
    for k, (p, t) in enumerate(every(gar, .0205)):
        if k % 5 < 3: beads.append((*ball(p, .0105), CR))
        else: beads += [(*ball(p + Vector([rnd.uniform(-.006, .006) for _ in range(3)]), rnd.uniform(.0085, .011), 6), PO) for _ in range(2)]
    multi('NoColBead', beads, root, shade=70)
    # ornaments hang on threads from real bough tips, clear of the needles and of each other
    col = {k: mat(k, c, r) for k, c, r in [('GlassRed', 0xC0242B, .12), ('GlassGold', 0xE2B13C, .14), ('GlassBlue', 0x3E6FB0, .12), ('GlassGreen', 0x3E8A5A, .12), ('GlassSilver', 0xD9DEE4, .1), ('GlassPink', 0xC45A8A, .12),
                                           ('CaneWhite', 0xF8F2EA, .4), ('CaneRed', 0xC8202A, .4), ('Ginger', 0xB07038, .8), ('Icing', 0xFFF8F0, .6), ('Cone', 0x7A5230, .85)]}
    def trinket(i, kind, M):   # in M's frame: it hangs from the origin, its face toward -y
        g = col[('GlassRed', 'GlassGold', 'GlassBlue', 'GlassGreen', 'GlassSilver', 'GlassPink')[i % 6]]; out = []; r = .033 + (i % 3) * .004
        if kind in ('ball', 'stripe'):
            a = [k / 16 * pi for k in range(17)]; pr = [(sin(q) * r, -.008 - r + cos(q) * r) for q in a]
            if kind == 'ball': out.append((*revolve(pr, M, 20), g))
            else: out += [(*revolve(pr[p:q + 1], M, 20, cap=False), m) for p, q, m in ((0, 5, col['CaneRed']), (5, 7, col['CaneWhite']), (7, 9, col['CaneRed']), (9, 11, col['CaneWhite']), (11, 16, col['CaneRed']))]
        elif kind == 'drop': out.append((*revolve([(0, -.004), (.011, -.01), (.023, -.02), (.029, -.036), (.026, -.054), (.016, -.076), (.006, -.1), (0, -.112)], M, 16), g))
        elif kind == 'finial': out += [(*revolve([(0, -.004), (.011, -.012), (.017, -.024), (.011, -.036), (.019, -.048), (.026, -.064), (.019, -.08), (.007, -.1), (.004, -.12), (0, -.138)], M, 16), g), (*revolve([(.0, -.0325), (.0135, -.034), (.0135, -.038), (0, -.0395)], M, 16), GOLD)]
        elif kind == 'bell': out += [(*revolve([(0, -.004), (.011, -.008), (.0155, -.018), (.018, -.036), (.024, -.052), (.034, -.062), (.034, -.066), (.028, -.066), (.014, -.03), (0, -.02)], M, 18), GOLD), (*ball(M @ Vector((0, 0, -.066)), .009, 8), GOLD)]
        elif kind == 'cane':
            pts = [Vector((.032, 0, -.03))] + [Vector((.016 + cos(a) * .016, 0, -.018 + sin(a) * .016)) for a in [k / 8 * pi for k in range(9)]] + [Vector((0, 0, -.018 - .0105 * k)) for k in range(1, 10)]
            v, fc = swept([M @ p for p in pts], lambda t: ring(.0068, 8)); s = len(fc) - 2; out += [(v, [q for k, q in enumerate(fc) if k < s and k // 8 % 2 == c_], col[m]) for c_, m in ((0, 'CaneRed'), (1, 'CaneWhite'))] + [(v, fc[s:], col['CaneRed'])]
        elif kind == 'heart':
            hz = lambda a, k: ((16 * sin(a) ** 3) * k, (13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)) * k - .043); o = [hz(-a, .0026) for a in [(k + .5) / 28 * 2 * pi for k in range(28)]]
            out += [(*slab(o, .013, lambda u, v, w: M @ Vector((u, -w, v)), .003, 2), col['Ginger']), (*swept([M @ Vector((p[0], -.0068, p[1])) for p in [hz(k / 32 * 2 * pi, .00195) for k in range(32)]], lambda t: ring(.0016, 5), closed=True), col['Icing'])]
        else: out += [(*revolve([(.007 + .015 * sin((k + 1) / 8 * pi), -.018 - k * .0088), (.004 + .007 * sin((k + 1) / 8 * pi), -.006 - k * .0088)], M, 9), col['Cone']) for k in range(7)]
        if kind != 'cane': out.append((*revolve([(.0075, -.0095), (.0075, 0), (.003, .002), (0, .002)], M, 9), CAP))
        return out
    SIZE = {'ball': (.042, .084), 'stripe': (.042, .084), 'drop': (.03, .112), 'finial': (.027, .138), 'bell': (.035, .075), 'cane': (.034, .115), 'heart': (.043, .078), 'cone': (.023, .08)}
    KINDS = ['ball', 'stripe', 'drop', 'ball', 'finial', 'bell', 'cane', 'heart', 'ball', 'stripe', 'cone']; near = [p for p in wire[::4] + gar[::4]]; placed = []; rnd.shuffle(tips)
    for gap in (.17, .12):
        for tip, a, tier in tips:
            if len(placed) == 46: break
            kind = KINDS[len(placed) % 11]; r, L = SIZE[kind]; o = Vector((tip.x, tip.y, 0)).normalized()
            for push in (.004, .02, .035):
                top = tip + o * push - Vector((0, 0, .016)); mid = [top - Vector((0, 0, L * t)) for t in (.15, .5, .9)]
                if max(abs(top.x), abs(top.y)) + r > .69 or top.z - L < .3 or (mid[1] - Vector((-.25, .25, 1.3))).length < .2 or any((q - mid[1]).length < gap for q in placed): continue
                if any(sk.t.find_nearest(m)[3] < r * k for m, k in zip(mid, (.45, 1, .7))) or any((q - mid[1]).length < max(r, L * .5) + .012 for q in near): continue
                M = T(top) @ Matrix.Rotation(math.atan2(o.y, o.x) + pi / 2, 4, 'Z'); i = len(placed)
                multi('Orn%d' % i, trinket(i, kind, M) + [(*swept([tip - o * .006, tip + o * .002 + Vector((0, 0, .003)), top], lambda t: ring(.0013, 4)), THR)], root, shade=50); placed.append(mid[1]); break
    # the presents
    for i, (px, py, sx, sy, sz, gm, rm) in enumerate(GIFTS):
        G_, RB = old(gm, {'GiftRed': 0xB9483B, 'GiftGreen': 0x6E8B5B, 'GiftBlue': 0x557A8C, 'GiftCream': 0xE2C28A}[gm], .7), old(rm, 0xF4E8D4 if rm == 'Ribbon' else 0xC0392B, .5); M = T((px, py, .012)) @ Matrix.Rotation(i * .5, 4, 'Z'); put = lambda q: ([M @ v for v in q[0]], q[1])
        add('Gift%d' % i, *put(cube((sx, sy, sz), (0, 0, sz / 2), .009, 2)), G_, root, shade=30)
        k = min(1.15, min(sx, sy) / .17); b = .026 * k; bow = [cube((sx + .007, b, sz + .007), (0, 0, sz / 2), .002), cube((b, sy + .007, sz + .007), (0, 0, sz / 2), .002), cube((.024 * k, .024 * k, .018 * k), (0, 0, sz + .013 * k), .005 * k)]
        for s in (-1, 1):
            loop = spline([Vector((s * x * k, 0, sz + .006 + z * k)) for x, z in ((.004, .008), (.022, .03), (.05, .042), (.064, .028), (.05, .01), (.022, .004))], 3, True); bow.append(_ribbon(loop, .024 * k, .0045))
            bow.append(_ribbon([Vector((s * x * k, -y * k, sz + .0055 + z * k)) for x, y, z in ((.004, .004, .008), (.018, .018, .008), (.032, .034, .0015), (.044, .05, .0015))], .02 * k, .004, False, Vector((s * .7, .7, 0))))
        add('GiftBow%d' % i, *put(merge(bow)), RB, root, shade=40)
def _ribbon(pts, w, th, closed=True, side=Vector((0, 1, 0))):
    """A flat band along pts, its width along `side`."""
    n = len(pts); vs, fs = [], []
    for i, p in enumerate(pts):
        t = pts[(i + 1) % n] - pts[i - 1] if closed else pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]; u = t.cross(side).normalized() * th / 2; s = side * w / 2; vs += [p - s - u, p + s - u, p + s + u, p - s + u]
    for i in range(n if closed else n - 1): j = (i + 1) % n; fs += [(i * 4 + q, i * 4 + (q + 1) % 4, j * 4 + (q + 1) % 4, j * 4 + q) for q in range(4)]
    return vs, fs if closed else fs + [(0, 1, 2, 3), tuple((n - 1) * 4 + q for q in range(4))]

# ================================================================ the fireside loveseat (Blender axes): the armchair's seat height and arms, two seats wide
def loveseat(root):
    F = mat('Fabric', 0x8E3B35, .9, tex=weave); CU = mat('Cushion', 0xD9C3A0, .9, tex=weave); W = old('Wood', 0x6A4128, .7); BT = old('Button', 0x3A2418, .6); NL = old('Nail', 0xC9A04A, .3)
    for sx in (-1, 1):
        for sy in (-1, 1): lathe('LSFoot', [(.018, 0), (.024, .005), (.026, .016), (.023, .026), (.03, .034), (.036, .05), (.037, .062), (.031, .074), (.036, .082), (.038, .11)], W, root, Matrix.Translation((sx * .65, sy * .3, 0)), 12, 28)
    add('LSBase', *cube((1.475, .77, .14), (0, 0, .17), .022), F, root, shade=0, uv=WV); add('LSBody', *cube((1.43, .73, .19), (0, .005, .285), .018), F, root, shade=0, uv=WV)
    y_ = lambda z: .345 + .055 * (z - .2) / .76   # the back's rear face, leaning
    X, IN, TOP = .7, .585, .96
    add('LSBack', *slab([(X, .2), (X, TOP - .07), (X - .07, TOP), (.07 - X, TOP), (-X, TOP - .07), (-X, .2)], .17, lambda u, v, w: (u, y_(v) - .085 + w, v), .028, 1, back=False), F, root, shade=0, uv=WV)
    add('LSBackFrame', *slab([(X, .33), (X, TOP - .07), (X - .07, TOP), (.07 - X, TOP), (-X, TOP - .07), (-X, .33), (-IN, .33), (-IN, TOP - .11), (.05 - IN, TOP - .06), (IN - .05, TOP - .06), (IN, TOP - .11), (IN, .33)], .075, lambda u, v, w: (u, y_(v) - .2075 - w, v), .024, 1, back=False), F, root, shade=0, uv=WV)
    nails = []
    for s in (-1, 1):
        c = s * .689; add('LSArm', *slab(_keyhole(c, .606, .086, .066, .16, n=11), .75, lambda u, v, w: (u, -w, v), .02, 1), F, root, shade=0, uv=WV)
        # the arm's front: a plate with a half-moon tuck under the scroll
        hz = .562; o = [(x - c, z - hz) for x, z in _keyhole(c, .604, .079, .06, .2, n=18)]; r = .056; lo = [(r * cos(a), .604 - hz + r * sin(a)) for a in [pi + .56 + (pi - 1.12) * k / 10 for k in range(11)]]
        A = sorted({round(math.atan2(y, x), 5) for x, y in o + lo}); add('LSArmFront', *holed(rays(o, A), rays(lo, A), .024, lambda u, v, w, c=c: (c + u, -.372 - w, hz + v), .005), F, root, shade=30, uv=WV)
        nails += [(Vector((c + .064 * cos(a), -.396, .604 + .064 * sin(a))), Vector((0, -1, 0))) for a in [-.5 + (pi + 1) * k / 16 for k in range(17)]] + [(Vector((c, -.396, z)), Vector((0, -1, 0))) for z in (.51, .43, .35, .27)]
    balls('LSNail', nails, .0085, NL, root, flat=.75)
    def plumpen(p, u, v, w): p.z += .02 * (1 - u * u) * (1 - v * v) if w > 0 else 0; return p
    pipes = []; tuft = [(-.1, .075), (.1, .075), (-.1, -.075), (.1, -.075)]
    def quilted(p, u, v, w):
        if w < 0: return p
        p.z += .028 * (1 - u * u) * (1 - v * v)
        for a, b in tuft: d = math.hypot(p.x - a, p.y - b); p.z -= .02 * math.exp(-(d / .032) ** 2)
        return p
    for s in (-1, 1):
        cx = s * .3055; seat = add('LSCushion', *pad((.607, .63, .15), .028, (cx, -.06, .44), n=12, fn=plumpen), CU, root, shade=40, uv=WV); sk = Skin(seat)
        for z in (.496, .398):
            q = []
            for x, y in [(x, y) for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))) for x, y in [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for t in [k / 14 for k in range(14)]]]:
                h = sk.hit((cx + x * .6, -.06 + y * .6, z), (-x * .6 * .97, -y * .6, 0)); q.append(h[0] + h[1] * .001)
            pipes.append(swept(q, lambda t: ring(.0078, 6), closed=True))
        v_, f_ = pad((.575, .39, .13), .034, n=22, fn=quilted); M = Matrix.Translation((s * .2895, .14, .705)) @ Matrix.Rotation(pi / 2 - .15, 4, 'X')
        pl = add('LSBackPillow', [M @ p for p in v_], f_, F, root, shade=50, uv=WV); sk = Skin(pl)
        for a, b in tuft: p = M @ Vector((a, b, 0)); h = sk.hit((p.x, -1, p.z + .009), (0, 1, 0)); lathe('LSButton', [(.0155, -.004), (.0155, .004), (.0105, .009), (0, .011)], BT, root, aim(h[0], d=h[1]), 8, 0)
    add('NoColLSPiping', *merge(pipes), BT, root, shade=60)
    # the throw over the viewer's left arm: cream, a red line along each side and two across its end, a cut fringe
    TH, ST = mat('Throw', 0xDEC79E, .95, tex=weave), mat('ThrowStripe', 0xB9483B, .95, tex=weave); c = -.689
    path = spline([Vector((x, z, 0)) for x, z in [(c + .1, .565), (c + .1, .61)] + [(c + .094 * cos(a), .606 + .094 * sin(a)) for a in [pi * k / 8 for k in range(1, 8)]] + [(c - .095, .6), (c - .096, .54), (c - .097, .47), (c - .099, .4), (c - .102, .355)]], 6)
    D = [0]
    for a, b in zip(path, path[1:]): D.append(D[-1] + (b - a).length)
    def along(l): k = max(1, next((i for i, d in enumerate(D) if d >= l - 1e-9), len(D) - 1)); return path[k - 1].lerp(path[k], (l - D[k - 1]) / (D[k] - D[k - 1]))
    E = D[-1]; band = (E - .115, E - .1, E - .065, E - .05); L = sorted([E * k / 24 for k in range(25) if all(abs(E * k / 24 - b) > .009 for b in band)] + list(band)); U = [0, .05, .11, .16, .25, .35, .45, .55, .65, .75, .84, .89, .95, 1]
    def lie(i, j): p = along(L[j]); g = max(0, L[j] / E - .5) * 2; return p.x - (.0035 + .0035 * sin(U[i] * 11)) * g, -.25 + U[i] * .3, p.y
    v_, f_, rows = cloth(lie, 13, len(L) - 1, .012); w = 14; n = w * len(L)
    red = lambda f, r: min(k % n % w for k in f) in (2, 10) and max(k % n % w for k in f) in (3, 11) or L[r] in (band[0], band[2])
    add('LSThrow', v_, f_, [TH, ST], root, [int(red(f, r)) for f, r in zip(f_, rows)], shade=60, uv=WV)
    add('LSThrowFringe', *merge([cube((.009, .024, .05), Vector(lie(min(13, round(t * 13)), len(L) - 1)) * 1.0 + Vector((-.001 - .001 * (k % 2), -.25 + .3 * t - lie(min(13, round(t * 13)), 0)[1], -.021 - .003 * (k % 3 == 1))), .003) for k, t in enumerate([(k + .5) / 9 for k in range(9)])]), TH, root, shade=0, uv=WV)

# ================================================================ the guest washstand (game axes): floor centre
def washstand(root):
    W, BR = old('DecWood', 0x6A4128, .7), old('DecBrass', 0xC9A04F, .35); EN, RIM = mat('WashEnamel', 0xEFE0C2, .45), mat('WashRim', 0x2C4A33, .45); TW, TS = mat('WashTowel', 0xE8D8B8, .95, tex=weave), mat('WashTowelStripe', 0xA8382F, .95, tex=weave)
    V = lambda x, y, z: Matrix.Translation(G(x, y, z)); X, Z = .37, .172; T = .76
    gbox('WashTop', -.43, .43, T - .036, T, -.22, .22, W, root, .008)
    leg = [(.017, 0), (.019, .008), (.0215, .05), (.0265, .056), (.0265, .068), (.021, .076), (.021, .09), (.0235, .13), (.0235, .19), (.0275, .2), (.031, .211), (.0275, .222), (.022, .23), (.0275, .25), (.0275, .262), (.021, .272), (.0245, .46), (.021, .478), (.0275, .488), (.0275, .5), (.022, .508), (.029, .522), (.031, .534), (.026, .546)]
    for sx in (-1, 1):
        for sz in (-1, 1): lathe('WashLeg', leg, W, root, V(sx * X, 0, sz * Z), 12, 28); gbox('WashPost', sx * X - .029, sx * X + .029, .54, T - .03, sz * Z - .029, sz * Z + .029, W, root, .005)
    for sx in (-1, 1): gbox('WashSide', sx * X - .011, sx * X + .011, .555, T - .03, -.15, .15, W, root, .003)
    gbox('WashBack', -.345, .345, .555, T - .03, -Z - .012, -Z + .01, W, root, .003)
    for y0, y1 in ((.555, .572), (.7, T - .03)): gbox('WashRail', -.345, .345, y0, y1, Z - .012, Z + .015, W, root, .003)
    gbox('WashShelf', -.385, .385, .15, .178, -.186, .186, W, root, .006)
    # the backsplash, a double wave with a dip in the middle and square shoulders
    half = [(.43, T - .036), (.43, .838), (.418, .85), (.39, .856), (.34, .862), (.3, .876), (.265, .897), (.225, .91), (.19, .913), (.165, .92), (.13, .94), (.095, .95), (.06, .944), (.028, .925)]
    add('WashSplash', *slab(half + [(0, .915)] + [(-x, y) for x, y in half[::-1]], .026, lambda u, v, w: G(u, v, -.207 + w), .004, 1), W, root, shade=0)
    # the drawer is a real box on its own pivot: slide it toward +z
    dr = empty('WashDrawer', G(0, .636, Z), root); X1 = .336
    at_empty([gbox('WashDrawerFront', -X1, X1, .576, .696, Z - .006, Z + .019, W, root, .006), gbox('WashDrawerPanel', -X1 + .022, X1 - .022, .592, .68, Z + .016, Z + .0235, W, root, .003), gbox('WashDrawerFloor', -X1 + .006, X1 - .006, .58, .588, -.14, Z, W, root, 0), gbox('WashDrawerBack', -X1 + .006, X1 - .006, .58, .67, -.15, -.14, W, root, 0)]
             + [gbox('WashDrawerSide', s * (X1 - .011) - .005, s * (X1 - .011) + .005, .58, .67, -.14, Z, W, root, 0) for s in (-1, 1)]
             + [lathe('WashKnob', [(.013, 0), (.013, .003), (.0075, .006), (.0075, .013), (.014, .018), (.0195, .025), (.0195, .031), (.014, .037), (0, .039)], BR, root, V(s * .213, .636, Z + .023) @ Matrix.Rotation(pi / 2, 4, 'X'), 12, 30) for s in (-1, 1)], dr)
    # basin and pitcher: enamel, hollow, a raised green lip on each
    b = V(-.115, T, .018); lathe('WashBasin', [(.09, 0), (.128, 0), (.137, .008), (.147, .03), (.165, .07), (.183, .104), (.19, .11), (.188, .113), (.179, .108), (.16, .074), (.141, .034), (.13, .016), (0, .013)], EN, root, b, 16, 25)
    tube('WashBasinRim', [b @ Vector((cos(a) * .189, sin(a) * .189, .1115)) for a in [k / 32 * 2 * pi for k in range(32)]], .0052, RIM, root, 8, closed=True)
    pv = empty('WashPitcher', G(.235, T, -.01), root); SG = 16; prof = [(.07, 0), (.084, 0), (.092, .012), (.094, .04), (.087, .09), (.076, .145), (.065, .195), (.06, .222), (.061, .245), (.066, .262)]
    def lip(r, y, k):
        a = k / SG * 2 * pi; t = max(0, (y - .2) / .062); q = math.exp(-((abs(a - pi)) / .5) ** 2); p = cos(a) * r - .058 * t ** 1.6 * q; return G(p, y + t * t * (.03 * q - .006 * cos(a)), sin(a) * r * (1 - .12 * t))
    rows = [(r, y) for r, y in prof] + [(r - .0055, max(.01, y)) for r, y in prof[::-1][:-1]] + [(.0, .01)]
    v_, f_ = grid(lambda k, i: lip(*rows[i], k), SG, len(rows) - 1, True); parts = [add('WashPitcherBody', v_, f_ + [tuple(range(SG))], EN, root, shade=20)]
    parts.append(tube('WashPitcherRim', [(lip(.066, .262, k) + lip(.0605, .262, k)) / 2 + Vector((0, 0, .001)) for k in range(SG)], .005, RIM, root, 8, closed=True))
    hd = spline([G(*p) for p in ((.056, .232, 0), (.082, .245, 0), (.112, .24, 0), (.13, .21, 0), (.13, .17, 0), (.116, .125, 0), (.098, .088, 0), (.083, .07, 0))], 4); parts.append(add('WashPitcherHandle', *swept(hd, lambda t: ring(.0125 - .002 * t, 8, .8)), EN, root, shade=30))
    for o in parts: o.parent = pv
    # two folded towels: each three layers round a soft fold that faces the room
    for i, y in enumerate((.178, .2535)):
        ro, d, sec = .0375, .118, []; tl = empty('WashTowels%d' % (i + 1), G(0, y, 0), root); xs = [-.195, -.19, -.17, .06, .066, .087, .108, .129, .17, .19, .195]; got = []
        for r, th, bk in ((ro, .0115, 0), (ro - .0125, .0115, .006), (ro - .025, .0125, .002)):
            arc = lambda q: [(d - ro + q * cos(a), ro + q * sin(a)) for a in [pi / 2 - pi * k / 8 for k in range(9)]]; line_ = [(bk - d, ro + r)] + arc(r) + [(bk - d, ro - r)] + ([(bk - d, ro - r + th)] + arc(r - th)[::-1] + [(bk - d, ro + r - th)] if r - th > .001 else [])
            fr, pt = [], len(line_)
            v_, f_ = swept([Vector((x + (.002 if i else 0), 0, 0)) for x in xs], lambda t: [(p, q) for p, q in line_], up=(0, 0, 1)); rows = [k // pt for k in range(len(f_) - 2)] + [0, 0]
            for k, x in enumerate(xs):   # the ends are rounded over
                e = .0025 if k in (0, len(xs) - 1) else 0
                for q in range(pt): c = v_[k * pt + q]; m = Vector((c.x, 0, ro)); v_[k * pt + q] = c.lerp(m, e / max(.004, (c - m).length)) if e else c
            got.append(add('WashTowel', v_, f_, [TW, TS], root, [1 if xs[r_] in (.066, .108) else 0 for r_ in rows], shade=40, uv=WV))
        for o in got: o.parent = tl

# ================================================================ the check-in bell and key rack (game axes): stands on a tabletop, contact centre
def check_in(root):
    W, BR, IR = old('DecWood', 0x6A4128, .7), old('DecBrass', 0xC9A04F, .35), old('DecIron', 0x2A2725, .5); TAG = mat('CheckInTag', 0xB23A2C, .7)
    V = lambda x, y, z: Matrix.Translation(G(x, y, z)); out = Matrix.Rotation(pi / 2, 4, 'X')
    for sx in (-1, 1):
        for sz in (-1, 1): gbox('CheckInFoot', sx * .206 - .0265, sx * .206 + .0265, 0, .022, sz * .066 - .02, sz * .066 + .02, W, root, .004)
    gbox('CheckInBase', -.25, .25, .018, .058, -.095, .095, W, root, .012)
    # the board: a panel let in between two posts, under a gabled roof
    CX, ZB = .0975, -.0585; pk = lambda x: .298 - abs(x) * .4
    add('CheckInPanel', *slab([(-.105, .05), (.105, .05), (.105, pk(.105)), (0, pk(0)), (-.105, pk(.105))], .016, lambda u, v, w: G(CX + u, v, ZB + w), 0), W, root, shade=0)
    for s in (-1, 1): add('CheckInPost', *slab([(s * .113 - .011, .05), (s * .113 + .011, .05), (s * .113 + .011, pk(.113 + s * .011)), (s * .113 - .011, pk(.113 - s * .011))], .034, lambda u, v, w: G(CX + u, v, ZB + w), .003, 1), W, root, shade=0)
    add('CheckInRoof', *slab([(-.139, .2375), (0, .2935), (.139, .2375), (.139, .264), (0, .32), (-.139, .264)], .048, lambda u, v, w: G(CX + u, v, ZB + w), .005, 1), W, root, shade=0)
    pegs = [CX - .07, CX, CX + .07]; PY, PF = .226, ZB + .008
    for x in pegs: lathe('CheckInPeg', [(.0085, 0), (.0085, .0025), (.005, .004), (.005, .012), (.0085, .015), (.0115, .0205), (.0115, .024), (.0075, .029), (0, .0305)], BR, root, V(x, PY, PF) @ out, 10, 28)
    # the bell on the viewer's left; its plunger travels straight down
    bx, bz = -.156, .012; lathe('CheckInBellBase', [(.066, 0), (.068, .002), (.068, .012), (.063, .0155), (.061, .0225), (.057, .026), (0, .026)], IR, root, V(bx, .058, bz), 20, 25)
    lathe('CheckInBell', [(.053, .0275), (.0565, .029), (.0565, .035), (.053, .048), (.044, .06), (.031, .0685), (.014, .073), (0, .074)], BR, root, V(bx, .058, bz), 14, 0)
    pl = empty('CheckInPlunger', G(bx, .131, bz), root); at_empty([lathe('CheckInPlungerKnob', [(.0125, -.004), (.0125, .001), (.0065, .003), (.0055, .011), (.0085, .016), (.017, .018), (.0185, .02), (.0185, .025), (.016, .028), (0, .0285)], BR, root, V(bx, .131, bz), 12, 25)], pl)
    # a key hangs by its ring from each outer peg, on a pivot at the peg
    for k, x in ((1, pegs[0]), (2, pegs[2])):
        zk = PF + .0092; kp = empty('CheckInKey%d' % k, G(x, PY, zk), root); by = PY - .0415
        rg = [G(x + cos(a) * .0085, PY - .0125 + sin(a) * .0178, zk) for a in [q / 20 * 2 * pi for q in range(20)]]; parts = [tube('CheckInKeyRing', rg, .0014, BR, root, 6, closed=True)]
        A = [q / 36 * 2 * pi for q in range(36)]; lobe = lambda a: math.exp(-((abs((a - .45 + pi) % (2 * pi) - pi)) / .6) ** 2) + math.exp(-((abs((a - pi + .45 + pi) % (2 * pi) - pi)) / .6) ** 2)
        ou = [((.0135 + .0065 * lobe(a)) * cos(a), (.0135 + .004 * lobe(a)) * sin(a)) for a in A]; inn = [((.0048 + .0062 * lobe(a)) * cos(a), (.0052 + .003 * lobe(a)) * sin(a)) for a in A]
        parts.append(add('CheckInKeyBow', *holed(ou, inn, .0062, lambda u, v, w: G(x + u, by + v, zk - .0031 + w), .0012), BR, root, shade=30))
        sh = [(0, .0046), (.03, .0046), (.04, .0072), (.075, .0072), (.085, .006), (.97, .006), (1, .0045)]; bot = by - .088
        parts.append(turned('CheckInKeyShaft', G(x, by - .0115, zk), G(x, bot, zk), sh, BR, root, 10, 28))
        bit = [(.003, 0), (.0185, 0), (.0185, .0095), (.011, .0095), (.011, .0155), (.0185, .0155), (.0185, .025), (.003, .025)]; parts.append(add('CheckInKeyBit', *slab(bit, .0058, lambda u, v, w: G(x + u, bot + .006 + v, zk + w), .0008, 1), BR, root, shade=0))
        tx, ty = x + .0205, by - .0075; parts.append(tube('CheckInTagLoop', [G(tx - .0035 + cos(a) * .0062, ty + sin(a) * .0075 + .001, zk + sin(a * 1.0) * .0055 + .0005) for a in [q / 14 * 2 * pi for q in range(14)]], .0009, TAG, root, 5, closed=True))
        parts.append(add('CheckInTag', *slab([(0, -.0385), (.0135, -.0175), (.0035, .0015), (-.0035, .0015), (-.0135, -.0175)], .0026, lambda u, v, w: G(tx + u, ty + v - .004, zk + .0058 + w), .0006, 1), TAG, root, shade=0))
        at_empty(parts, kp)

ITEMS = {'Item_bed': bed, 'Item_kettle': kettle, 'Item_stove': stove, 'Decor_clock': clock, 'Decor_gramophone': gramophone, 'Item_armchair': armchair, 'Item_rocker': rocker, 'Item_rod': fishing_rod,
         'Item_xmastree': xmas_tree, 'Item_loveseat': loveseat, 'Decor_washstand': washstand, 'Decor_checkIn': check_in}
