"""
The cabin's furniture in clay, for build_cabin_clay.py: every part of the 1.0 models (assets/*.glb) is turned into a distance
field, fattened and rounded, given lumps, and meshed again. Each part keeps its name, its place and its material slots, so the
scripts that look parts up (candle marker, curtain panels, table top) and the finishes in decor.gd work on it as before.
Thin open cloth (the quilt's patches, curtains, throws, stitches) can't be a solid: it keeps its shape and its number of triangles, and takes only the clay's surface.
"""
import bmesh, re
from clay_front import *
from build_cabin_clay import woodtone, mottle, tone, WOODS, ASSETS
ROOTS = {'cabin': ('Item_bed', 'Item_table', 'Item_chair', 'Item_shelf', 'Item_cot', 'Item_bench', 'Item_stove', 'Item_rug', 'Item_woodrack', 'Item_dutchoven', 'Item_cauldron', 'Item_kettle', 'Item_bakeset', 'Item_tray_raw', 'Item_cookies'),
         'furniture': ('Item_armchair', 'Item_rocker', 'Item_coattree'),
         'decor': ('Decor_curtains', 'Decor_washstand', 'Decor_clock', 'Decor_checkIn', 'Decor_lamp')}
PIVOTS = {}                                   # node path -> its matrix in its parent
FLUSH = ('Top', 'Seat', 'Shelf', 'RackFloor', 'Mattress', 'BenchTop', 'RSeat', 'TrayBase', 'Tray', 'Clock', 'Window', 'Canvas', 'AC')   # things stand on these, or they lie on another, or (AC) are stitched: no fatter than they were
METAL = re.compile('Iron|Brass|Enamel|Rim|Tray|Glow|Nail|Flame|Glass|Dial')
CELLS = 4e7

def level(P, T, v, half):   # signed distance (metres) of a closed mesh on a dense grid
    lo = np.floor(P.min(0) / v).astype(int) - half - 1; N = np.ceil(P.max(0) / v).astype(int) + half + 2 - lo
    g = openvdb.FloatGrid.createLevelSetFromPolygons((P / v - lo).astype(np.float32), triangles=T.astype(np.uint32), halfWidth=float(half)); A = np.empty(tuple(N), np.float32); g.copyToArray(A); return A * v, lo * v
def blur(A, s):   # s in cells
    r = max(1, int(math.ceil(2.5 * s))); k = np.exp(-.5 * (np.arange(-r, r + 1) / s) ** 2); k /= k.sum()
    for ax in range(3):
        B = np.moveaxis(np.pad(A, [(r, r) if i == ax else (0, 0) for i in range(3)], mode='edge'), ax, 0); n = A.shape[ax]; A = np.moveaxis(sum(w * B[i:i + n] for i, w in enumerate(k)), 0, ax).astype(np.float32)
    return A
def sample(A, lo, v, p):
    q = np.clip((p - lo) / v, 0, np.array(A.shape) - 1.001); i = q.astype(int); f = q - i; out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): out = out + A[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c] * np.abs(1 - a - f[:, 0]) * np.abs(1 - b - f[:, 1]) * np.abs(1 - c - f[:, 2])
    return out
def dents(x, y, z):   # thumb marks: the kit's lumps, bent so a broad board never shows them in rows
    u, v, w = x + .05 * np.sin(y * 7.3 + z * 4.1) + .02 * np.sin(z * 19), y + .05 * np.sin(z * 6.1 + x * 8.7), z + .05 * np.sin(x * 5.7 - y * 9.1) + .02 * np.sin(y * 17)
    return .6 * noise(u, v, w, 11) + .4 * noise(w, u, v, 27)
def thickness(bm):   # how thick it is, mostly: from its faces straight through to the other side
    from mathutils.bvhtree import BVHTree
    t = BVHTree.FromBMesh(bm); fs = list(bm.faces); fs = fs[::max(1, len(fs) // 150)]; d = []
    for f in fs: h = t.ray_cast(f.calc_center_median() - f.normal * 2e-4, -f.normal); d += [h[3]] if h[0] else []
    return float(np.percentile(d, 25)) if d else .01

def colour(P, N, slot, room, axis, seed):
    n = slot.split(':')[-1]; x, y, z = P.T; wood = n in WOODS or 'Wood' in n
    c = woodtone(axis, 62, .42, seed)(x, y, z) if wood else mottle(24, .10)(x, y, z) if METAL.search(n) else mottle(30, .22)(x, y, z)
    A, lo, v = room; s = np.ones(len(P))
    for h, w in ((.010, .34), (.030, .30)): s *= 1 - w * (1 - ss(sample(A, lo, v, P + N * h) / h, .1, .9))
    return c * (s * (1 + .03 * noise(x, y, z, 26)))[:, None]
def dense(name, P, Q, col):
    me = bpy.data.meshes.new(name); me.from_pydata(P, [], Q); me.update(); a = np.ones((len(P), 4), np.float32); a[:, :3] = np.clip(col, 0, 1)
    me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', a.ravel()); me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool)); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o
def normals(P, Q):
    fn = np.cross(P[Q[:, 2]] - P[Q[:, 0]], P[Q[:, 3]] - P[Q[:, 1]]); N = np.zeros_like(P)
    for j in range(4): np.add.at(N, Q[:, j], fn)
    return N / np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None], float((P[Q[:, 0]] * fn).sum())

def rounded(bm):
    """The part with its facets smoothed out (1.0's ten-sided rods and pots) and its real corners kept."""
    me = bpy.data.meshes.new('r'); lay = bm.edges.layers.float.get('crease_edge') or bm.edges.layers.float.new('crease_edge')
    for e in bm.edges: e[lay] = 1.0 if len(e.link_faces) != 2 or e.calc_face_angle(0) > .87 else 0.0
    bm.to_mesh(me); o = bpy.data.objects.new('r', me); bpy.context.collection.objects.link(o); only(o); m = o.modifiers.new('s', 'SUBSURF'); m.levels = 2; bpy.ops.object.modifier_apply(modifier='s')
    out = bmesh.new(); out.from_mesh(o.data); bpy.data.objects.remove(o); out.normal_update(); return out
def solid(name, bm, slot, room, seed):
    """The part as clay, or None when it is too fine to be."""
    P = np.array([v.co[:] for v in bm.verts]); bmesh.ops.triangulate(bm, faces=bm.faces); T = np.array([[v.index for v in f.verts] for f in bm.faces]); t = thickness(bm); size = np.ptp(P, 0)
    v = float(np.clip(t / 5, .0016, .007)); half = 5
    if np.prod(size / v + 12) > CELLS: v = float((np.prod(size + 12 * v) / CELLS) ** (1 / 3))
    if t / v < 2.2: return None
    A, lo = level(P, T, v, half); flush = name.startswith(FLUSH); sg = min(.20 * t, .008, 2 * v); A = blur(A, sg / v); grow = .0008 if flush else min(.09 * t + .0014, .0055); amp = min(.045 * t, .0020) * (.4 if flush else 1)
    X, Y, Z = np.meshgrid(*(lo[i] + np.arange(A.shape[i]) * v for i in range(3)), indexing='ij', sparse=True)
    A = A - grow - amp * dents(X + seed, Y, Z - seed)
    if name.startswith('Braid'):   # a plait of wool, three strands going round
        a = np.arctan2(Y, X); R = float(np.hypot(P[:, 0], P[:, 1]).mean()); n = max(10, round(R * tau / .085)); A = A - .0042 * np.abs(np.sin(a * n / 2 + (np.hypot(X, Y) - R) * 24)) + .002
    g = openvdb.FloatGrid(float(half * v)); g.copyFromArray(A.astype(np.float32)); p, q = g.convertToQuads(isovalue=0.0); p = p * v + lo; q = q[:, ::-1].astype(np.int64); N, vol = normals(p, q)
    if vol < 0: q = q[:, ::-1]; N = -N
    return dense(name, p, q, colour(p, N, slot, room, int(np.argmax(size)), seed))
def cloth(name, bm, slot, room, seed):   # its own mesh, finer and a little rumpled; the bake thins it to 1.0's count again
    if sum(len(e.link_faces) == 1 for e in bm.edges) < 8 and bm.calc_volume(signed=True) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)   # 1.0's pillows are inside out
    me = bpy.data.meshes.new(name); bm.to_mesh(me); hi = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(hi); only(hi)
    if len(me.polygons) < 9000 and 'titch' not in name: m = hi.modifiers.new('s', 'SUBSURF'); m.levels = 2; bpy.ops.object.modifier_apply(modifier='s')
    h = hi.data; n = len(h.vertices); p, q = np.empty(n * 3, np.float32), np.empty(n * 3, np.float32); h.vertices.foreach_get('co', p); h.vertices.foreach_get('normal', q); p, q = p.reshape(-1, 3), q.reshape(-1, 3)
    c = colour(p, q, slot, room, 0, seed); p = p + q * (.0014 * noise(p[:, 0] + seed, p[:, 1], p[:, 2], 26) + .0006 * noise(p[:, 0], p[:, 1], p[:, 2], 70))[:, None]; h.vertices.foreach_set('co', p.ravel()); h.update()
    a = np.ones((n, 4), np.float32); a[:, :3] = np.clip(c, 0, 1); [h.color_attributes.remove(k) for k in list(h.color_attributes)]; h.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', a.ravel()); h.polygons.foreach_set('use_smooth', np.ones(len(h.polygons), bool)); return hi

def furniture(want, nodes):
    """[(dense mesh, triangles, [(node path, matrix, slot)])]"""
    out = []; kept = lambda n: not want or n in want
    for f, names in ROOTS.items():
        names = [n for n in names if kept(n)]
        if not names: continue
        before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS, f + '.glb')); new = [o for o in bpy.data.objects if o not in before]; bpy.context.view_layer.update()
        for rn in names:
            root = bpy.data.objects[rn]; inv = root.matrix_world.inverted(); parts = [o for o in root.children_recursive]; path = {root: rn}; t0 = time.time(); V, Fc = [], []; count = [0, 0]
            for o in parts:
                path[o] = path[o.parent] + '/' + o.name; PIVOTS[path[o]] = (o.parent.matrix_world.inverted() @ o.matrix_world).copy()
                if o.type == 'MESH': M = inv @ o.matrix_world; b = len(V); V += [(M @ v.co)[:] for v in o.data.vertices]; Fc += [[b + i for i in t.vertices] for t in (o.data.calc_loop_triangles() or o.data.loop_triangles)]
            V = np.array(V); rv = max(.004, float((np.prod(np.ptp(V, 0) + .1) / CELLS) ** (1 / 3))); room = (*level(V, np.array(Fc), rv, int(.045 / rv) + 1), rv)
            for k, o in enumerate(parts):
                if o.type != 'MESH': nodes.setdefault(path[o], []); continue
                M = inv @ o.matrix_world; mats = [re.sub(r'\.\d{3}$', '', m.name) for m in o.data.materials]
                for i, m in enumerate(mats):
                    bm = bmesh.new(); bm.from_mesh(o.data); bm.transform(M); bmesh.ops.delete(bm, geom=[q for q in bm.faces if q.material_index != i], context='FACES'); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
                    if not bm.faces: continue
                    slot = m if f == 'cabin' else f + ':' + m; area = sum(q.calc_area() for q in bm.faces); faces = len(bm.faces); hi = None; seed = (k * 1.37) % 7
                    c2 = bm.copy(); bmesh.ops.holes_fill(c2, edges=[e for e in c2.edges if len(e.link_faces) == 1], sides=0) if len(mats) == 1 and 'loth' not in o.name and 'titch' not in o.name else None; c2.verts.index_update()
                    if len(mats) == 1 and all(len(e.link_faces) == 2 for e in c2.edges): bmesh.ops.recalc_face_normals(c2, faces=c2.faces); c2.normal_update(); c2 = rounded(c2) if len(c2.faces) < 2500 else c2; c2.verts.ensure_lookup_table(); c2.verts.index_update(); hi = solid(o.name, c2, slot, room, seed)
                    tris = float(np.clip(1800 * area + 100, 90, 1500))
                    if hi is None: hi = cloth(o.name, bm, slot, room, seed); count[1] += 1; tris = 9e9 if 'titch' in o.name else 1.2 * faces
                    else: count[0] += 1
                    c2.free(); bm.free(); out.append((hi, tris, [(path[o], Matrix.Identity(4), slot)]))
            print('  %-16s %d parts in clay, %d cloth, %.0fs' % (rn, *count, time.time() - t0), flush=True)
        for o in new: bpy.data.objects.remove(o)
    return out
