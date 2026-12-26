"""
Coachwork kit for the other people's cars (build_npc_cars.py). A panel is a signed distance f(x, y, z) in metres (Blender axes: Y
forward, Z up), meshed once and thinned; its shading normals and creases are read back from f itself, so a thin mesh still shines
like a pressed panel. Side views, plans and sections are 2D outlines looked up from a grid (Out). Trim is swept along the panels.
"""
import bpy, bmesh, math, os
import numpy as np
import openvdb
from concurrent.futures import ThreadPoolExecutor
from mathutils import Vector, Matrix
import clay_kit as ck
from clay_kit import ss, noise, rgb, poly2
CPU = max(2, (os.cpu_count() or 4) // 2)

# ---------------------------------------------------------------- distances
def rmax(r, *ds):   # where solids overlap, the edge between them rounded to radius r
    m = ds[0]
    for d in ds[1:]: m = np.maximum(m, d)
    return np.minimum(m + r, 0) + np.sqrt(sum(np.maximum(d + r, 0) ** 2 for d in ds)) - r
def rmin(r, a, b): return np.maximum(np.minimum(a, b), r) - np.sqrt(np.maximum(r - a, 0) ** 2 + np.maximum(r - b, 0) ** 2)
def box(x, y, z, c, h, r): return ck.rbox(x, y, z, c, h, r)
def soft(pts, r, n=5):   # a closed outline with every corner rounded
    P = [np.array(p, float) for p in pts]; out = []
    for i, p in enumerate(P):
        u, w = P[i - 1] - p, P[(i + 1) % len(P)] - p; lu, lw = np.linalg.norm(u), np.linalg.norm(w); q = min(r, lu * .48, lw * .48)
        a, b = p + u / lu * q, p + w / lw * q
        out += [tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * p + t * t * b) for t in np.linspace(0, 1, n)]
    return out
class Out:
    """d(u, v) of a closed outline, from a grid; beyond the grid it only grows."""
    def __init__(s, pts, st=.004, pad=.10):
        P = s.pts = np.asarray(pts, float); s.lo, hi = P.min(0) - pad, P.max(0) + pad; s.st = st; s.n = np.ceil((hi - s.lo) / st).astype(int) + 2
        s.G = poly2(*np.meshgrid(*(s.lo[i] + np.arange(s.n[i]) * st for i in (0, 1)), indexing='ij'), P).astype(np.float32)
    def __call__(s, u, v):
        a, b = (u - s.lo[0]) / s.st, (v - s.lo[1]) / s.st; i, j = np.clip(a, 0, s.n[0] - 1.01), np.clip(b, 0, s.n[1] - 1.01)
        out = np.hypot(a - i, b - j) * s.st; I, J = i.astype(np.int32), j.astype(np.int32); i, j = i - I, j - J; G = s.G
        return G[I, J] * (1 - i) * (1 - j) + G[I + 1, J] * i * (1 - j) + G[I, J + 1] * (1 - i) * j + G[I + 1, J + 1] * i * j + out
def mirror(pts): return list(pts) + [(u, -v) for u, v in reversed(pts) if abs(v) > 1e-6]   # a plan: half widths by y, both sides
def grad(f, p, h=.002):
    g = np.stack([f(*(p + e).T) - f(*(p - e).T) for e in np.eye(3) * h], 1); return g / np.maximum(np.linalg.norm(g, axis=1), 1e-9)[:, None]

# ---------------------------------------------------------------- materials: few, so a car is few draws
def material(name, col, rough, metal=0, coat=0, alpha=1):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*rgb(col), 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if coat: b.inputs['Coat Weight'].default_value = coat; b.inputs['Coat Roughness'].default_value = .1
    if alpha < 1: b.inputs['Alpha'].default_value = alpha; m.surface_render_method = 'BLENDED'
    m.use_backface_culling = True   # single sided in the game
    if name not in ('NpcGlass',):   # the vertex colours carry the creases, the dirt and, on Trim, the colour
        c = m.node_tree.nodes.new('ShaderNodeVertexColor'); c.layer_name = 'Col'; x = m.node_tree.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1
        i = [s for s in x.inputs if s.type == 'RGBA']; i[0].default_value = (*rgb(col), 1); m.node_tree.links.new(c.outputs[0], i[1]); m.node_tree.links.new([s for s in x.outputs if s.type == 'RGBA'][0], b.inputs['Base Color'])
    return m
PAINT = material('CarPaint', 0x9B3A2E, .34, coat=.5)       # the game repaints it per car
ROOF = material('NpcRoof', 0xEFE4C8, .4, coat=.3)
CHROME = material('NpcChrome', 0xD2D5D8, .2, metal=.85)
GLASS = material('NpcGlass', 0x1E2C36, .05, metal=.1, alpha=.45)
TRIM = material('NpcTrim', 0xFFFFFF, .72)                  # rubber, wood, cloth, snow: its vertex colours
HEAD = material('Headlight', 0xFFF3D0, .12)
TAIL = material('Taillight', 0xB0221E, .25)

# ---------------------------------------------------------------- meshes
def obj(name, v, f, m, col=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in v], [], [tuple(int(i) for i in q) for q in f]); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); me.materials.append(m); return tint(o, col)
def tint(o, col=None):   # one flat colour (or white) on every corner
    me = o.data
    for a in list(me.color_attributes): me.color_attributes.remove(a)
    c = np.ones((len(me.loops), 4), np.float32); c[:, :3] = 1 if col is None else rgb(col)
    me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER').data.foreach_set('color', c.ravel()); return o
def outward(o):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); return o
def angle_smooth(o, deg=38):
    ck.only(o); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(deg)); return o
def join(name, obs):
    obs = [o for o in obs if o and len(o.data.polygons)]
    for o in obs:   # colours the same way on all, or the join blackens some
        if o.data.color_attributes.get('Col') and o.data.color_attributes['Col'].domain == 'POINT':
            a = o.data.color_attributes['Col']; v = np.empty(len(a.data) * 4, np.float32); a.data.foreach_get('color', v); li = np.empty(len(o.data.loops), np.int32); o.data.loops.foreach_get('vertex_index', li)
            o.data.color_attributes.remove(a); o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER').data.foreach_set('color', v.reshape(-1, 4)[li].ravel())
    ck.only(*obs); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = o.data.name = name
    o.data.color_attributes.active_color = o.data.color_attributes['Col']; return o

def panel(name, f, bounds, vox, tris, look, mats, cut=None):
    """f meshed inside bounds (x0, x1, y0, y1, z0, z1) and thinned to `tris`. look(p, n) gives each corner's material index and
    colour. A corner's normal is f's own a little way into its face, so a flat face beside a tight edge stays flat.
    cut: a height to slice the faces at, where look() changes colour, for a straight edge."""
    B, V = 24, vox; LO = np.array(bounds[0::2], float) - 3 * V; N = np.ceil((np.array(bounds[1::2]) + 3 * V - LO) / V / B).astype(int) * B; G = np.empty(tuple(N), np.float32)
    def block(ijk):
        m = LO + (np.array(ijk) + B / 2) * V; r = B * V * .87; g = np.linspace(-.5, .5, 5) * B * V; s = tuple(slice(v, v + B) for v in ijk)
        e = f(*np.meshgrid(*(m[i] + g for i in range(3)), indexing='ij'))
        if e.min() > r * .5 or e.max() < -r * .5: G[s] = np.clip(e.flat[62], -.05, .05); return
        G[s] = np.clip(f(*np.meshgrid(*(LO[i] + (ijk[i] + np.arange(B)) * V for i in range(3)), indexing='ij')), -.05, .05)
    with ThreadPoolExecutor(CPU) as ex: list(ex.map(block, [(i, j, k) for i in range(0, N[0], B) for j in range(0, N[1], B) for k in range(0, N[2], B)]))
    grid = openvdb.FloatGrid(.05); grid.copyFromArray(G); pts, quads = grid.convertToQuads(isovalue=0.0); pts = pts * V + LO
    me = bpy.data.meshes.new(name); me.from_pydata(pts, [], quads); me.update(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); ck.only(o)
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tris / 2 / max(1, len(quads))); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d'); me = o.data
    if cut is not None:
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4, plane_co=(0, 0, cut), plane_no=(0, 0, 1)); bmesh.ops.triangulate(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
    nv, nf = len(me.vertices), len(me.polygons); P = np.empty(nv * 3); me.vertices.foreach_get('co', P); P = P.reshape(-1, 3); T = np.empty(nf * 3, np.int32); me.loops.foreach_get('vertex_index', T); T = T.reshape(-1, 3)
    for _ in range(2): P -= grad(f, P) * np.clip(f(*P.T), -.003, .003)[:, None]   # back onto the surface
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); c = P[T].mean(1)
    if (fn * grad(f, c)).sum() < 0: T = T[:, ::-1]; fn = -fn
    fn /= np.maximum(np.linalg.norm(fn, axis=1), 1e-12)[:, None]
    q = P[T].reshape(-1, 3); to = np.repeat(c, 3, 0) - q; q2 = q + to * np.minimum(.5, .012 / np.maximum(np.linalg.norm(to, axis=1), 1e-6))[:, None]
    n = grad(f, q2); F = np.repeat(fn, 3, 0); bad = (n * F).sum(1) < .35; n[bad] = F[bad]
    vi = T.ravel(); s = np.zeros_like(P); np.add.at(s, vi, n); s /= np.maximum(np.linalg.norm(s, axis=1), 1e-9)[:, None]
    near = (n * s[vi]).sum(1) > .95; n[near] = s[vi][near]   # one shared normal where the panel is smooth
    idx, col = look(np.repeat(c, 3, 0), F, q); ao = np.ones(len(q))
    for h, w in ((.012, .35), (.05, .30)): ao *= 1 - w * (1 - ss(f(*(q2 + n * h).T) / h, .1, .95))
    new = bpy.data.meshes.new(name); new.from_pydata(P, [], T.tolist()); new.update()
    for mt in mats: new.materials.append(mt)
    new.polygons.foreach_set('material_index', idx[::3].astype(np.int32)); new.polygons.foreach_set('use_smooth', np.ones(nf, bool))
    new.normals_split_custom_set(n.tolist())
    a = np.ones((len(q), 4), np.float32); a[:, :3] = col * ao[:, None]; new.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER').data.foreach_set('color', a.ravel())
    o.data = new; bpy.data.meshes.remove(me); print('  panel', name, len(quads) * 2, '->', nf, flush=True); return o

def clay(c, tris, name=None):   # a clay_kit prop as trim, its colours on its vertices
    low = min(p[2][4] for p in c.parts); o = ck.sculpt(c); o.location.z += o['low']; ck.only(o); bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tris / 2 / len(o.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
    a = o.data.attributes.get('Dark'); o.data.attributes.remove(a); o.data.materials.clear(); o.data.materials.append(TRIM); return o

# ---------------------------------------------------------------- trim laid along a surface
def sweep(name, pts, nrm, sec, m, col=None, closed=False, cap=True, deg=50):
    """sec: a closed section (across, out) swept along pts; nrm: which way `out` is at each point."""
    P = np.asarray(pts, float); Nn = np.asarray(nrm, float); n = len(P); S = np.asarray(sec, float); k = len(S); v = []
    for i in range(n):
        a, b = (P[i - 1], P[(i + 1) % n]) if closed else (P[max(i - 1, 0)], P[min(i + 1, n - 1)]); t = (b - a) / max(np.linalg.norm(b - a), 1e-9)
        u = Nn[i] - t * (Nn[i] @ t); u /= max(np.linalg.norm(u), 1e-9); w = np.cross(t, u)
        q = 1.0
        if not closed and cap and i in (0, n - 1): q = .55   # the ends drawn in
        v += [P[i] + w * s[0] * q + u * s[1] * q for s in S]
    f = [(i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j) for i in range(n if closed else n - 1) for j in range(k)]
    if not closed: f += [tuple(range(k)), tuple(range((n - 1) * k, n * k))]
    return angle_smooth(outward(obj(name, v, f, m, col)), deg)
def half_round(w, h, n=5, sink=.004): return [(-w / 2, -sink)] + [(-w / 2 * math.cos(math.pi * t), h * math.sin(math.pi * t)) for t in np.linspace(0, 1, n)] + [(w / 2, -sink)]
def oval(w, h, n=10): return [(w / 2 * math.cos(a), h / 2 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)]
def turn(name, c, axis, prof, m, col=None, seg=20, deg=40):
    """prof [(along, radius)] turned round axis through c."""
    c, ax = Vector(c), Vector(axis).normalized(); u = ax.orthogonal().normalized(); w = ax.cross(u); v, rows, f = [], [], []
    for a, r in prof:
        if r < 1e-6: rows.append([len(v)]); v.append(c + ax * a); continue
        rows.append(list(range(len(v), len(v) + seg))); v += [c + ax * a + (u * math.cos(k / seg * math.tau) + w * math.sin(k / seg * math.tau)) * r for k in range(seg)]
    for A, B in zip(rows, rows[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            if len(A) == 1 and len(B) == 1: continue
            f.append((A[0], B[k], B[j]) if len(A) == 1 else (A[k], A[j], B[0]) if len(B) == 1 else (A[k], A[j], B[j], B[k]))
    return angle_smooth(outward(obj(name, v, f, m, col)), deg)
def bar(name, size, c, m, col=None, r=.004, R=None):   # a small rounded block
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=size, verts=bm.verts); r = min(r, min(size) * .45)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=r, segments=2, affect='EDGES', profile=.5)
    me = bpy.data.meshes.new(name); bmesh.ops.transform(bm, matrix=Matrix.Translation(c) @ (R.to_4x4() if R else Matrix()), verts=bm.verts); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); me.materials.append(m); return angle_smooth(tint(o, col), 50)
def lettering(name, txt, size, M, col, m=None, th=.003, font='round'):   # raised letters, standing on M's XY plane
    cu = bpy.data.curves.new(name, 'FONT'); cu.body = txt; cu.font = bpy.data.fonts.load(os.path.join(ck.HERE, 'fonts', ck.FONTS[font]), check_existing=True); cu.align_x = 'CENTER'; cu.align_y = 'CENTER'
    cu.size = size; cu.extrude = th; cu.resolution_u = 2; t = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(t); bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(t); bpy.data.objects.remove(t); me.transform(M); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); me.materials.clear(); me.materials.append(m or TRIM); return tint(o, col)
def dense(pts, step=.05, closed=True):
    P = [np.array(p, float) for p in pts]; out = []
    for a, b in zip(P, P[1:] + P[:1] if closed else P[1:]):
        k = max(1, int(np.ceil(np.linalg.norm(b - a) / step))); out += [a + (b - a) * i / k for i in range(k)]
    return out if closed else out + [P[-1]]
def onto(f, p, axis, sgn, lo, hi):   # slide points along an axis till they meet f's outside
    p = np.array(p, float); a, b = np.full(len(p), float(lo)), np.full(len(p), float(hi)); t = np.linspace(hi, lo, 60)
    for k in range(59):   # march in from outside: the first crossing
        q = p.copy(); q[:, axis] = sgn * t[k + 1]; hit = (f(*q.T) < 0) & (a == lo); a[hit] = t[k + 1]; b[hit] = t[k]
    for _ in range(14):
        m = (a + b) / 2; q = p.copy(); q[:, axis] = sgn * m; ins = f(*q.T) < 0; a = np.where(ins, m, a); b = np.where(ins, b, m)
    p[:, axis] = sgn * (a + b) / 2; return p
def pane(name, outline, axis, sgn, f, lo, hi, sink, grow=.008, step=.08):
    """Glass in an opening: the outline (on the two other axes) cut into a net and laid `sink` inside f's outside, so it curves with the body."""
    o2 = [a for a in range(3) if a != axis]; O = np.asarray(outline, float); C = O.mean(0); O = C + (O - C) * (1 + grow / np.maximum(np.linalg.norm(O - C, axis=1), .05))[:, None]
    bm = bmesh.new(); vs = []
    for q in O: p = [0, 0, 0]; p[o2[0]], p[o2[1]] = q; vs.append(bm.verts.new(p))
    bm.faces.new(vs)
    for a, i in ((o2[0], 0), (o2[1], 1)):
        for t in np.arange(O[:, i].min() + step, O[:, i].max(), step):
            co = [0, 0, 0]; co[a] = t; no = [0, 0, 0]; no[a] = 1; bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
    bmesh.ops.triangulate(bm, faces=bm.faces[:]); bm.verts.ensure_lookup_table(); p = np.array([v.co[:] for v in bm.verts]); g = lambda x, y, z: f(x, y, z) + sink; p = onto(g, p, axis, sgn, lo, hi)
    fs = [[v.index for v in q.verts] for q in bm.faces]; bm.free(); n = grad(f, p); a = p[[q[0] for q in fs]]; k = np.cross(p[[q[1] for q in fs]] - a, p[[q[2] for q in fs]] - a)
    if (k * n[[q[0] for q in fs]]).sum() < 0: fs = [q[::-1] for q in fs]
    o = obj(name, p, fs, GLASS); o.data.polygons.foreach_set('use_smooth', np.ones(len(fs), bool)); o.data.normals_split_custom_set_from_vertices(n.tolist()); return o
