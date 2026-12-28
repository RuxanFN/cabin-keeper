"""
The valley train's modelling kit (build_train.py): faceted low-poly solids like Kevin's reference picture (2026-12-24), flat faces with
small chamfers that catch the light. Metres, Blender's axes: Z up, rail top at z 0, the train's front toward +Y (Godot -Z), X across.

The engine is laid out from the reference's side view: Y(px) and Z(px) turn its pixels into metres.
"""
import bpy, bmesh, math, random
from mathutils import Matrix, Vector

S = .0121            # metres a pixel: the driving wheels come out 1.53 m
def Y(px): return (420 - px) * S
def Z(px): return (975 - px) * S

PAL = {   # name: (sRGB, roughness, metallic, emission)
    'Iron': ('413B44', .62, 0, 0), 'IronDark': ('2E2A31', .7, 0, 0), 'IronEdge': ('575159', .55, 0, 0), 'Steel': ('A89D9C', .42, .3, 0),
    'Brass': ('CB9C48', .38, .45, 0), 'Red': ('84282A', .6, 0, 0), 'Snow': ('E4DEEC', .85, 0, 0),
    'Leaf': ('55682F', .8, 0, 0), 'LeafDark': ('3C4E2A', .8, 0, 0), 'Bow': ('B02A28', .65, 0, 0), 'Berry': ('C8662E', .6, 0, 0),
    'TrainWindow': ('E8932F', .5, 0, .85), 'TrainLamp': ('FFCF70', .4, 0, 1.6), 'TrainTail': ('E8301E', .4, 0, 4.0),
    'Coach': ('474149', .62, 0, 0), 'CoachDark': ('322D34', .66, 0, 0), 'Wood': ('6B4630', .8, 0, 0),
    'Shade': ('8A4A20', .7, 0, .5),
}
def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c) + (1,)
def mat(n):
    m = bpy.data.materials.get(n)
    if m: return m
    h, r, me, e = PAL[n]; m = bpy.data.materials.new(n); m.use_nodes = True
    b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = lin(h); b.inputs['Roughness'].default_value = r; b.inputs['Metallic'].default_value = me; m.diffuse_color = lin(h)
    if e: b.inputs['Emission Color'].default_value = lin(h); b.inputs['Emission Strength'].default_value = e
    return m

def rounder(n): return n if n <= 6 else min(n * 3, 48)   # how many sides a round thing gets: the scripts' own counts showed as flat faces close by (Kevin, 2026-12-28); bolts and thin rods keep theirs

def swatch(me, f, uv, i, n):
    """Face f takes colour i of an n-colour palette strip: a tiny patch of it, not one point. With one point it has no tangent, and the game's shader burned white."""
    c = f.center; z = f.normal; x = (Vector((0, 0, 1)) if abs(z.z) < .9 else Vector((1, 0, 0))).cross(z).normalized(); y = z.cross(x); P = [me.vertices[v].co - c for v in f.vertices]; k = .06 / max(max(p.length for p in P), 1e-6)
    for l, p in zip(f.loop_indices, P): uv.data[l].uv = ((i + .5 + p.dot(x) * k) / n, .5 + p.dot(y) * k)


class Part:
    """One mesh in the making: solids are added to it, each with its material. done() makes the object, its origin at `at`."""
    def __init__(s, name, at=(0, 0, 0), parent=None): s.name, s.at, s.parent, s.bm, s.mats = name, Vector(at), parent, bmesh.new(), []
    def _m(s, m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def solid(s, V, F, m, bevel=0.0, M=None, seg=1):
        t = bmesh.new(); vs = [t.verts.new(M @ Vector(v) if M else Vector(v)) for v in V]
        for f in F: t.faces.new([vs[i] for i in f])
        bmesh.ops.recalc_face_normals(t, faces=t.faces)
        if bevel:
            es = [e for e in t.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .5]
            bmesh.ops.bevel(t, geom=es, offset=bevel, segments=seg, affect='EDGES', profile=.5, clamp_overlap=True)
        k = s._m(m); t.verts.index_update(); nv = [s.bm.verts.new(v.co) for v in t.verts]
        for f in t.faces:
            try: g = s.bm.faces.new([nv[v.index] for v in f.verts])
            except ValueError: continue
            g.material_index = k
        t.free(); return s
    def box(s, lo, hi, m, bevel=.012, M=None):
        (a, b, c), (d, e, f) = [min(p, q) for p, q in zip(lo, hi)], [max(p, q) for p, q in zip(lo, hi)]
        V = [(x, y, z) for x in (a, d) for y in (b, e) for z in (c, f)]
        return s.solid(V, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], m, bevel, M)
    def prism(s, pts, lo, hi, m, axis='X', bevel=.012, M=None, seg=1):   # an outline pushed along an axis: (y, z) for X, (x, z) for Y, (x, y) for Z
        put = {'X': lambda u, v, w: (w, u, v), 'Y': lambda u, v, w: (u, w, v), 'Z': lambda u, v, w: (u, v, w)}[axis]; n = len(pts)
        V = [put(u, v, w) for w in (lo, hi) for u, v in pts]
        return s.solid(V, [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], m, bevel, M, seg)
    def lathe(s, prof, m, axis='Z', c=(0, 0, 0), n=10, bevel=0.0, turn=.5, M=None):   # prof: (radius, along) from one end to the other
        put = {'X': lambda a, r, t: (t, r * math.cos(a), r * math.sin(a)), 'Y': lambda a, r, t: (r * math.cos(a), t, r * math.sin(a)), 'Z': lambda a, r, t: (r * math.cos(a), r * math.sin(a), t)}[axis]
        n = rounder(n); V, R, F = [], [], []; c = Vector(c)
        for r, t in prof:
            if r < 1e-5: R.append([len(V)]); V.append(c + Vector(put(0, 0, t)))
            else: R.append(list(range(len(V), len(V) + n))); V += [c + Vector(put((i + turn) / n * math.tau, r, t)) for i in range(n)]
        for a, b in zip(R, R[1:]):
            for i in range(n):
                j = (i + 1) % n; q = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]; q = list(dict.fromkeys(q))
                if len(q) > 2: F.append(q)
        for e in (R[0], R[-1]):
            if len(e) > 1: F.append(e)
        return s.solid(V, F, m, bevel, M)
    def ring(s, r0, r1, t0, t1, m, axis='X', c=(0, 0, 0), n=20, turn=.5, bevel=0.0):   # a flat hoop
        n = rounder(n); V, F = [], []; c = Vector(c); put = {'X': lambda a, r, t: (t, r * math.cos(a), r * math.sin(a)), 'Y': lambda a, r, t: (r * math.cos(a), t, r * math.sin(a)), 'Z': lambda a, r, t: (r * math.cos(a), r * math.sin(a), t)}[axis]
        for i in range(n):
            a = (i + turn) / n * math.tau; V += [c + Vector(put(a, r, t)) for r, t in ((r0, t0), (r1, t0), (r1, t1), (r0, t1))]
        for i in range(n):
            j = (i + 1) % n
            for k in range(4): F.append((4 * i + k, 4 * j + k, 4 * j + (k + 1) % 4, 4 * i + (k + 1) % 4))
        return s.solid(V, F, m, bevel)
    def rod(s, a, b, r, m, n=6, r2=None):   # a bar between two points
        a, b = Vector(a), Vector(b); M = Matrix.Translation(a) @ (b - a).to_track_quat('Z', 'Y').to_matrix().to_4x4()
        return s.lathe([(r, 0), (r if r2 is None else r2, (b - a).length)], m, n=n, M=M)
    def pipe(s, pts, r, m, n=6):
        for a, b in zip(pts, pts[1:]): s.rod(a, b, r, m, n)
        for p in pts[1:-1]: s.lump(p, r * 1.08, m, 0)
        return s
    def lump(s, c, r, m, jitter=.25, rng=random, flat=1.0, sub=1):   # a berry, a knob, a joint
        t = bmesh.new(); bmesh.ops.create_icosphere(t, subdivisions=sub, radius=1); R = Matrix.Rotation(rng.uniform(0, 6.28) if jitter else 0, 3, Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 1)).normalized() if jitter else Vector((0, 0, 1)))
        r = Vector((r, r, r * flat)) if not hasattr(r, '__len__') else Vector(r); V = []
        for v in t.verts: p = R @ (v.co * (1 + rng.uniform(-jitter, jitter))); V.append(Vector(c) + Vector((p.x * r.x, p.y * r.y, p.z * r.z)))
        t.verts.index_update(); F = [[v.index for v in f.verts] for f in t.faces]; t.free(); return s.solid(V, F, m)
    def snow(s, top, us, vs, thick, seed=0, droop=.10, m='Snow'):
        """A cap of snow. top(u, v) -> the point it lies on. Thick in the middle, lumpy, rounded off and hanging over at the edge."""
        rng = random.Random(seed); nu, nv = len(us), len(vs); V, F = [], []
        for i, u in enumerate(us):
            for j, v in enumerate(vs):
                p = Vector(top(u, v)); e = min(i, nu - 1 - i, 1) * min(j, nv - 1 - j, 1); k = 1.0 if e else .34
                h = thick * k * rng.uniform(.68, 1.18); q = p + Vector((rng.uniform(-.05, .05), rng.uniform(-.06, .06), h))
                if not e: q.z -= droop * rng.uniform(.2, 1.0) * .5
                V.append(q)
        n = len(V)
        for i, u in enumerate(us):
            for j, v in enumerate(vs):
                p = Vector(top(u, v)); e = min(i, nu - 1 - i, j, nv - 1 - j) == 0; p.z -= droop * rng.uniform(.3, 1.0) if e else .02; V.append(p)
        for i in range(nu - 1):
            for j in range(nv - 1):
                a, b, c, d = i * nv + j, (i + 1) * nv + j, (i + 1) * nv + j + 1, i * nv + j + 1
                F += [(a, b, c), (a, c, d)] if (i + j) % 2 else [(a, b, d), (b, c, d)]; F.append((n + a, n + d, n + c, n + b))
        E = [i * nv for i in range(nu)] + [(nu - 1) * nv + j for j in range(1, nv)] + [i * nv + nv - 1 for i in range(nu - 2, -1, -1)] + [j for j in range(nv - 2, 0, -1)]
        for a, b in zip(E, E[1:] + E[:1]): F.append((a, b, n + b, n + a))
        return s.solid(V, F, m)
    def done(s):
        me = bpy.data.meshes.new(s.name); s.bm.normal_update(); bmesh.ops.translate(s.bm, verts=s.bm.verts, vec=-s.at); s.bm.to_mesh(me); s.bm.free()
        for m in s.mats: me.materials.append(mat(m))
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(32))   # round things round, corners crisp
        soft = {i for i, m in enumerate(s.mats) if m == 'Snow'}; hard = {}   # snow has no corners but its rim
        for f in me.polygons:
            for l in f.loop_indices: hard.setdefault(me.loops[l].edge_index, []).append(f)
        for e, fs in hard.items():
            if len(fs) == 2 and all(f.material_index in soft for f in fs) and fs[0].normal.angle(fs[1].normal, 0) < 1.2: me.edges[e].use_edge_sharp = False
        o = bpy.data.objects.new(s.name, me); bpy.context.scene.collection.objects.link(o); o.location = s.at
        if s.parent: o.parent = s.parent; o.matrix_parent_inverse = Matrix.Identity(4); o.location = s.at - s.parent.matrix_world.translation
        return o


def empty(name, at=(0, 0, 0), parent=None):
    o = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(o); o.empty_display_size = .2; o.location = at
    if parent: o.parent = parent; o.location = Vector(at) - parent.matrix_world.translation
    bpy.context.view_layer.update(); return o


LEAF = [(0, 1), (.16, .66), (.33, .75), (.25, .34), (.47, .58), (.54, .44), (.82, .48), (.71, .25), (.86, .15), (.45, -.18), (.51, -.36), (.07, -.29), (.06, -.78)]
def maple(p, c, r, m='Brass', th=.03):   # the gold leaf, standing off a face that looks along +Y
    pts = LEAF + [(-x, z) for x, z in reversed(LEAF[1:])]
    p.prism([(c[0] + x * r, c[2] + z * r) for x, z in pts], c[1], c[1] + th, m, 'Y', bevel=.008)

def spoked(p, x, sd, r, m='Iron', spokes=12, wide=.13, weight=True, n=24):
    """One wheel round the X axis at the part's origin: tyre, flange (on the inside), spokes, hub. sd: +1 right, -1 left (outside)."""
    a, b = x - wide / 2, x + wide / 2; c = p.at; o = (0, c.y, c.z)
    p.ring(r * .85, r, a, b, 'IronEdge', 'X', o, n, bevel=.008); p.ring(r * .77, r * .86, a + .02, b - .02, m, 'X', o, n)
    ins = a if sd > 0 else b; p.ring(r * .9, r * 1.055, ins - sd * .035, ins, 'IronDark', 'X', o, n)
    p.lathe([(r * .15, a - .01), (r * .2, a + .02), (r * .2, b), (r * .13, b + sd * .0 + .02)] if sd > 0 else [(r * .13, a - .02), (r * .2, a), (r * .2, b - .02), (r * .15, b + .01)], m, 'X', o, 10)
    for i in range(spokes):
        t = (i + .5) / spokes * math.tau; u = Vector((0, math.cos(t), math.sin(t))); w = Vector((0, -math.sin(t), math.cos(t))); k0, k1 = r * .15, r * .83; V = []
        for k, h in ((k0, r * .058), (k1, r * .042)):
            for e, f in ((-1, -1), (1, -1), (1, 1), (-1, 1)): V.append(Vector((x + f * wide * .28, c.y, c.z)) + u * k + w * e * h)
        p.solid(V, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], m)
    if weight:   # the counterweight, across from the crank
        pts = [(r * .81 * math.cos(t), r * .81 * math.sin(t)) for t in [math.radians(d) for d in range(50, 131, 16)]]
        p.prism([(c.y + u, c.z + v) for u, v in pts], x - wide * .33, x + wide * .33, m, 'X', bevel=.006)

def garland(p, x, sd, pts, sag, seed=0, w=.17, step=.055):
    """Evergreen swag hung between points (y, z) on a side wall at x, full in the middle of each run, thin at its ends."""
    rng = random.Random(seed)
    for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
        n = max(4, int(abs(y1 - y0) / step))
        for i in range(n + 1):
            t = i / n; y = y0 + (y1 - y0) * t; z = z0 + (z1 - z0) * t - sag * 4 * t * (1 - t); k = .5 + .5 * math.sin(math.pi * min(1, max(0, t * .9 + .05)))
            for side in (-1, 1):
                a = rng.uniform(.35, 1.0) * side + (0 if rng.random() < .8 else 1.5); d = Vector((0, math.cos(a) * (1 if y1 > y0 else -1), math.sin(a))); u = Vector((0, -d.z, d.y)); L = w * k * rng.uniform(.75, 1.15); q = Vector((x, y, z + rng.uniform(-.02, .02)))
                V = [q, q + d * L * .5 + u * L * .27, q + d * L, q + d * L * .5 - u * L * .27, q + d * L * .48 + Vector((sd * (.045 + rng.uniform(0, .03)), 0, 0))]
                p.solid(V, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 3, 2, 1)], 'Leaf' if rng.random() < .6 else 'LeafDark')
            if rng.random() < .3: p.lump((x + sd * .06, y, z + rng.uniform(-.04, .04)), .02, 'Berry', 0)

def bow(p, x, sd, y, z, r=.2):   # two folded loops, a knot, two tails
    for s in (-1, 1):
        V = [(x, y, z + .03 * r), (x + sd * r * .42, y + s * r * .55, z + r * .5), (x + sd * r * .1, y + s * r * 1.05, z + r * .52), (x + sd * r * .1, y + s * r * 1.0, z - r * .32), (x + sd * r * .42, y + s * r * .5, z - r * .26), (x, y + s * r * .5, z + r * .1)]
        p.solid(V, [(0, 1, 4), (1, 2, 3, 4), (0, 5, 1), (1, 5, 2), (2, 5, 3), (3, 5, 4), (4, 5, 0)], 'Bow')
        t = [(y + s * r * .04, z - r * .1), (y + s * r * .34, z - r * .15), (y + s * r * .72, z - r * 1.3), (y + s * r * .47, z - r * 1.16), (y + s * r * .24, z - r * 1.4)]
        p.prism(t, x + sd * .005, x + sd * r * .24, 'Bow', 'X', bevel=.008)
    p.box((x, y - r * .17, z - r * .2), (x + sd * r * .5, y + r * .17, z + r * .22), 'Bow', .02)
