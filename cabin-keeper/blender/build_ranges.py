"""
The mountains round the valley (Kevin's sheets, 2026-12-28). trace_peaks.py turns each drawn mountain into depth and maps; this makes them solid,
stands them round the drive (LAYOUT), and lays the snowy ground they rise from. Modelled live through the Blender MCP; this script is that model:

  blender.exe -b --factory-startup --python build_ranges.py -- <out_dir>

Writes <out_dir>/ranges.glb in the road's own space (Godot metres; Blender x, -z, y): Vista_peak_<kind>_<n> (one mesh a kind, shared), Vista_ridge0 (the
near hills; the apron's collider climbs them), Vista_ridgeQ and Vista_ridgeM (the ground under the high pass's and the mine's peaks) and Vista_ridgeG
(the snowfields between the rows), Vista_pine_low (the pine far off; where they stand: peaks/pines.json). Within KEEP metres of the highway and the train's line the old slopes stand to the centimetre (peaks/kept.npz):
their arches and tunnel mouths are built onto them.
"""
import bpy, json, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.join(HERE, '..', '..'); PINES = os.path.join(REPO, 'godot/assets/models/peaks/pines.json')
RW = (50.0, 330.0)      # the valley's middle: between the inn, the road and the town
KEEP, EASE = 30.0, 130.0
SITES = json.load(open(os.path.join(REPO, 'godot/data/map_sites.json')))['sites']
SADDLE, MINE = (-215.0, 310.0), (SITES['mine']['x'], SITES['mine']['z'])
FRONT, BACK = 15000, 5000   # triangles

# kind, bearing round the valley (0 = +z, 90 = +x), metres out, height, turned round (-1), degrees off facing the middle
NEAR = [   # the first row: what each view is composed on
    ('crag', 91, 800, 440, 1, 0), ('cirque', 127, 880, 330, 1, 0), ('tower', 50, 830, 500, 1, 6), ('slab', 68, 1010, 400, 1, 0),
    ('steps', 158, 850, 330, 1, 0), ('horn', 188, 860, 380, -1, 0), ('twin', 219, 850, 340, 1, 0), ('bowl', 249, 880, 320, -1, 0),
    ('tower', 279, 860, 400, -1, 0), ('towers', 309, 870, 340, 1, 0), ('slab', 338, 880, 360, -1, 0), ('cirque', 6, 900, 330, -1, 0), ('horn', 28, 900, 380, 1, 0)]
FAR = [   # and the one behind it, seen through the gaps
    ('towers', 78, 1420, 560, 1, 0), ('horn', 108, 1450, 640, 1, 0), ('steps', 143, 1450, 620, -1, 0), ('slab', 174, 1420, 560, 1, 0), ('bowl', 204, 1450, 560, 1, 0),
    ('crag', 234, 1480, 640, -1, 0), ('cirque', 264, 1450, 560, 1, 0), ('twin', 294, 1450, 640, -1, 0), ('horn', 324, 1450, 620, -1, 0), ('steps', 353, 1470, 620, 1, 0), ('bowl', 17, 1480, 600, 1, 0), ('twin', 38, 1500, 640, 1, 0)]
LOW = [   # broken ground at the first row's feet
    ('whale', 108, 660, 95, 1, 0), ('whale', 143, 670, 105, -1, 0), ('whale', 173, 680, 110, 1, 0), ('whale', 204, 670, 100, -1, 0), ('whale', 234, 690, 110, 1, 0), ('whale', 264, 690, 105, -1, 0), ('whale', 294, 680, 110, 1, 0), ('whale', 324, 700, 105, -1, 0)]
# the high pass's peaks round its saddle and the mine's round its lot: you stand among these, so they have backs. (kind, bearing, metres out, height, flip)
PASS = [('twin', 186, 132, 82, 1), ('steps', 228, 136, 84, 1), ('slab', 272, 138, 80, 1), ('crag', 318, 136, 76, -1), ('horn', 356, 132, 84, 1)]
MINES = [('bowl', 248, 112, 62, 1), ('tower', 290, 112, 74, 1), ('horn', 328, 112, 70, -1), ('towers', 370, 114, 62, 1)]

sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def _h(i, j, s): q = np.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453; return q - np.floor(q)
def noise(x, y, s):
    i, j = np.floor(x), np.floor(y); fx, fy = x - i, y - j; fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy); a, b, c, d = _h(i, j, s), _h(i + 1, j, s), _h(i, j + 1, s), _h(i + 1, j + 1, s)
    return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy
def bil(A, r, c):   # A at rows r, columns c, between the pixels
    r, c = np.clip(r, 0, A.shape[0] - 1.001), np.clip(c, 0, A.shape[1] - 1.001); i, j = r.astype(int), c.astype(int); y, x = r - i, c - j
    return (A[i, j] * (1 - x) + A[i, j + 1] * x) * (1 - y) + (A[i + 1, j] * (1 - x) + A[i + 1, j + 1] * x) * y

def mat(name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); return m

def mesh(name, co, faces, uv=None, col=None):
    me = bpy.data.meshes.new(name); me.vertices.add(len(co)); me.vertices.foreach_set('co', np.asarray(co, np.float32).ravel()); n = len(faces); k = faces.shape[1]
    me.loops.add(n * k); me.loops.foreach_set('vertex_index', faces.astype(np.int32).ravel()); me.polygons.add(n); me.polygons.foreach_set('loop_start', np.arange(0, n * k, k, dtype=np.int32)); me.update(calc_edges=True)
    if uv is not None: me.uv_layers.new(name='UVMap').data.foreach_set('uv', uv[faces.ravel()].astype(np.float32).ravel())
    if col is not None: a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', col.astype(np.float32).ravel()); me.color_attributes.active_color = a
    me.polygons.foreach_set('use_smooth', np.ones(n, bool)); return me

def thin(me, tris):   # decimated into clean facets
    o = bpy.data.objects.new('_t', me); bpy.context.scene.collection.objects.link(o); now = sum(len(p.vertices) - 2 for p in me.polygons)
    if now > tris: d = o.modifiers.new('D', 'DECIMATE'); d.ratio = tris / now; d.use_collapse_triangulate = True
    out = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); nm = me.name; bpy.data.objects.remove(o); bpy.data.meshes.remove(me); out.name = nm; return out

def grid(n, m, wrap=False):
    i, j = np.meshgrid(np.arange(n if wrap else n - 1), np.arange(m - 1), indexing='ij'); k = (i + 1) % n; return np.stack([i * m + j, k * m + j, k * m + j + 1, i * m + j + 1], -1).reshape(-1, 4)

_kit = {}
def peak(kind, back=False):
    """One mountain, 1 high, its drawn foot at 0, facing Blender -y, right to the right. With a back it is the front again, mirrored behind the skyline."""
    if (kind, back) in _kit: return _kit[kind, back]
    d = np.load(os.path.join(HERE, 'peaks', kind + '.npz')); v, top, foot, H = d['v'].astype(float), d['top'].astype(float), d['foot'].astype(float), float(d['H']); h, w = v.shape
    cols = np.flatnonzero(top >= 0); cols = np.arange(cols.min(), cols.max() + 1); t = np.interp(cols, np.flatnonzero(top >= 0), top[top >= 0])
    q = np.pad(t, 3, mode='edge'); t = sum(q[3 + o:len(q) - 3 + o] * g for o, g in ((-1, .22), (0, .56), (1, .22)))   # the skyline without its pixels' steps
    M = 330; f = np.linspace(0, 1, M)[None, :]; rows = t[:, None] + (h - 1.01 - t[:, None]) * f; cc = np.repeat(cols[:, None], M, 1).astype(float); dv = bil(v, rows, cc); base = np.median(foot[cols]) - .02 * H
    # where the drawing stops its slope runs on down into the ground: it ended in a straight cut edge
    u = np.linspace(0, 1, len(cols)); sink = 0
    for e, k in ((0, u), (-1, 1 - u)): tall = max((base - t[e]) / H, 0); sink = sink + (tall + .06) * np.clip(1 - k / min(.1 + .8 * tall, .45), 0, 1) ** 1.7   # the taller it stood there, the longer the slope
    sink = sink[:, None] * H
    def side(back):
        y = dv if not back else 2 * dv[:, :1] - dv; z = base - rows - .12 * dv - sink   # the drawings look a little down on them
        co = np.stack([(cc - w / 2) / H, y / H, z / H], -1).reshape(-1, 3); uv = np.stack([(cc + .5) / w, 1 - (rows + .5) / h], -1).reshape(-1, 2); F = grid(len(cols), M); F = F if back else F[:, ::-1]
        return thin(mesh(kind, co, F, uv, np.tile([1. if back else 0., 0, 0, 1], (len(co), 1))), BACK if back else FRONT)
    me = side(False)
    if back:
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); b = side(True); bm.from_mesh(b); bm.to_mesh(me); bm.free(); bpy.data.meshes.remove(b); me.name = kind + '_round'
    me.materials.clear(); me.materials.append(mat('Peak_' + kind)); _kit[kind, back] = me; return me

_n = {}
def stand(kind, x, z, y, H, flip, face, back=False, tag=''):   # face: the bearing it looks toward
    me = peak(kind, back); k = '%s%s' % (tag, kind); _n[k] = _n.get(k, 0) + 1; o = bpy.data.objects.new('Vista_peak%s_%s_%d' % (tag, kind, _n[k]), me); bpy.context.scene.collection.objects.link(o)
    o.location = (x, -z, y); o.scale = (H * flip, H, H); a = math.radians(face); o.rotation_euler = (0, 0, math.atan2(math.sin(a), math.cos(a)))   # Blender -y is Godot +z, bearing 0
    return o

kept = np.load(os.path.join(HERE, 'peaks/kept.npz'))   # x0, z0, step and the old heights on that lattice (nan where there were none): r0, Q, M; g: the road's own ground
def old(which, X, Z):
    A = kept[which]; x0, z0, s = kept['at']; r, c = (X - x0) / s, (Z - z0) / s; ok = (r >= 0) & (c >= 0) & (r < A.shape[0] - 1) & (c < A.shape[1] - 1); return np.where(ok, bil(A.astype(float), r, c), np.nan)
LINES = [np.array(json.load(open(os.path.join(REPO, 'godot/data', f + '.json')))['pts'])[::2, ::2] for f in ('highway_line', 'valley_track')]
def off_lines(X, Z):
    d = np.full(X.shape, 1e9)
    for L in LINES:
        for x, z in L: d = np.minimum(d, (X - x) ** 2 + (Z - z) ** 2)
    return np.sqrt(d)

def plain(X, Z):   # the snowfields: rolling, rising away from the valley
    r = np.hypot(X - RW[0], Z - RW[1]); return 6 + 34 * sm(450, 660, r) + .055 * np.clip(r - 660, 0, None) + 46 * (noise(X / 210, Z / 210, 3) - .3) * sm(450, 620, r) * sm(1500, 700, r) + 11 * (noise(X / 70, Z / 70, 5) - .5)

def ground(name, X, Z, Y, wrap, tris):
    """A sheet of land: snow where it lies, bare broken rock where it is too steep."""
    n, m = X.shape; e = np.hypot(np.gradient(X, axis=0), np.gradient(Z, axis=0)) + 1e-6; g = np.hypot(np.gradient(X, axis=1), np.gradient(Z, axis=1)) + 1e-6
    S = Y.copy()
    for _ in range(3): P = np.pad(S, 1, mode='edge'); S = (P[1:-1, 1:-1] * 2 + P[:-2, 1:-1] + P[2:, 1:-1] + P[1:-1, :-2] + P[1:-1, 2:]) / 6
    sl = np.hypot(np.gradient(S, axis=0) / e, np.gradient(S, axis=1) / g); f = np.clip(.5 + (1.32 - sl) * .8 + (noise(X / 26, Z / 26, 9) - .5) * .35 + (S - Y) * .12, 0, 1)
    co = np.stack([X, -Z, Y], -1).reshape(-1, 3); col = np.stack([f, np.clip(1 - np.clip(S - Y, 0, None) * .25, .4, 1), .4 + .2 * noise(X / 9, Z / 9, 4), np.ones_like(f)], -1).reshape(-1, 4)
    me = thin(mesh(name, co, grid(n, m, wrap)[:, ::-1], None, col), tris); me.materials.clear(); me.materials.append(mat('PeakGround')); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o

def polar(ctr, a0, a1, r0, r1, cell, wrap=False):
    n = int(math.radians(a1 - a0) * (r0 + r1) / 2 / cell); a = np.radians(np.linspace(a0, a1, n, endpoint=not wrap))[:, None]; r = np.linspace(r0, r1, int((r1 - r0) / cell))[None, :]; return ctr[0] + np.sin(a) * r, ctr[1] + np.cos(a) * r, r, a

TRACK = json.load(open(os.path.join(REPO, 'godot/data/valley_track.json')))
FACES = [(112.0, -1, 0., 1.02), (793.0, 1, .05, 1.6)]   # the tunnel mouths' faces along the line (build_viaduct.py FACE_N, FACE_E), which way is in, how the hill over the line climbs a metre further in, and how steep it falls in front (the east one is under the snow before this sheet ends)
def tunnel_hills(X, Z, Y):
    """The hillside each tunnel goes into: the new ranges left the north mouth a bare 30 m wall and the east one alone on flat snow, its roof in the air (Kevin, 2026-12-29).
    Up over the masonry just behind its face, down in front of it under the first arch, and never into the bore."""
    P = np.array(TRACK['pts']); A = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; Y = Y.copy()
    for face, t, climb, fall in FACES:
        S = np.arange(max(face - 130, 0), min(face + 130, A[-1]), 1.0); L = np.stack([np.interp(S, A, P[:, i]) for i in range(3)], -1); D = np.gradient(L[:, ::2], axis=0); D /= np.linalg.norm(D, axis=1)[:, None]
        for i, j in np.argwhere(np.hypot(X - L[:, 0].mean(), Z - L[:, 2].mean()) < 200):
            v = np.array([X[i, j], Z[i, j]]) - L[:, ::2]; k = int(np.argmin((v ** 2).sum(1))); u = t * (S[k] - face) + t * float(v[k] @ D[k]); x = abs(float(v[k][0] * -D[k][1] + v[k][1] * D[k][0]))
            if x > 60 or u < -60: continue
            n = noise(X[i, j] / 13, Z[i, j] / 13, 31) - .5; m = noise(X[i, j] / 5.5, Z[i, j] / 5.5, 32) - .5; out = max(x - 6.5, 0)
            up = np.interp(u, (-2, 8), (-3.2, 10.8)) if x > 5.2 else np.interp(u, (5.4, 9.5), (-3.2, 10.8))   # beside the masonry it climbs with it; behind the arch only past where the bore goes black
            h = up + climb * max(u - 10, 0) - fall * max(-u - 2, 0) - 1.12 * out + (9 * n + 4 * m) * sm(0, 14, max(out, -u - 2, u - 12)) + 2.5 * sm(14, 26, u) * (1 - sm(0, 12, out))
            h += L[k, 1]; y = Y[i, j]; Y[i, j] = max(h, y) + max(0, 3 - abs(h - y)) ** 2 / 12 * (x > 8 or u > 12)   # the two run into each other
    return Y

def near_hills():
    X, Z, r, a = polar(RW, 0, 360, 447, 800, 3.2, True); Y = plain(X, Z) - 45 * sm(545, 447, r) - 30 * sm(760, 800, r); o = old('r0', X, Z); d = off_lines(X, Z); w = sm(EASE, KEEP, d) * ~np.isnan(o)
    Y = Y * (1 - w) + np.nan_to_num(o) * w; T = tunnel_hills(X, Z, Y); forest(X, Z, Y, r, d, T); return ground('Vista_ridge0', X, Z, T, True, 90000)

def forest(X, Z, Y, r, d, T):   # T: Y with the tunnels' hills, which the trees stand on
    """Where the pines on the near hills stand: groves, thinning uphill, off the steep ground and clear of the highway, the train and the falls' mountain.
    -> peaks/pines.json, rows of x, y, z, height, turn; the trees are Kevin's own (mountain_road.gd `_hill_pines`)."""
    import random, json
    rr = random.Random(7); sl = np.hypot(np.gradient(Y, axis=0) / 3.2, np.gradient(Y, axis=1) / 3.2); grove = .62 * noise(X / 95, Z / 95, 21) + .38 * noise(X / 32, Z / 32, 22)
    ok = (sl < .5) & (d > 26) & (r > 492) & (r < 742) & (grove > .40 + .16 * sm(560, 742, r)) & ~(np.hypot(X - 470, Z - 643) < 150); at = np.argwhere(ok); idx = list(range(len(at))); rr.shuffle(idx); taken, spots = {}, []
    for k in idx:
        i, j = at[k]; x, z = X[i, j] + rr.uniform(-1.5, 1.5), Z[i, j] + rr.uniform(-1.5, 1.5); gap = 6.5 if grove[i, j] > .5 else 13.0; c = (int(x // 13), int(z // 13))
        if any((x - p) ** 2 + (z - q) ** 2 < gap * gap for a in (-1, 0, 1) for b in (-1, 0, 1) for p, q in taken.get((c[0] + a, c[1] + b), ())): continue
        taken.setdefault(c, []).append((x, z)); spots.append([round(float(v), 2) for v in (x, T[i, j] - .5, z, rr.uniform(7, 14), rr.uniform(0, 6.28))])
    json.dump(spots, open(PINES, 'w'), separators=(',', ':')); print('pines', len(spots))

def low_pine():
    """Kevin's far pine at a quarter of its triangles, for the hills half a kilometre off."""
    was = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(PINES), '..', 'pines_tripo.glb')); new = [o for o in bpy.data.objects if o not in was]
    o = next(o for o in new if o.name.startswith('Tree_farMesh')); bpy.context.view_layer.objects.active = o; m = o.modifiers.new('low', 'DECIMATE'); m.ratio = 330 / len(o.data.polygons); dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world); me.materials.clear(); me.materials.append(mat('PinePaint')); me.name = 'Vista_pine_low'; low = bpy.data.objects.new('Vista_pine_low', me); bpy.context.scene.collection.objects.link(low)
    for q in new: bpy.data.objects.remove(q)
    print('low pine', len(me.polygons))
def far_fields():
    X, Z, r, a = polar(RW, 0, 360, 740, 1900, 15, True); return ground('Vista_ridgeG', X, Z, plain(X, Z) - 14 * sm(790, 740, r) - 120 * sm(1700, 1900, r), True, 14000)
def rows():
    for k, (kind, a, R, H, fl, off) in enumerate(NEAR + FAR + LOW):
        t = math.radians(a); x, z = RW[0] + math.sin(t) * R, RW[1] + math.cos(t) * R; g = float(plain(np.array([[x]]), np.array([[z]]))[0, 0]); stand(kind, x, z, g - .04 * H, H, fl, a + 180 + off)
def horseshoe(ctr, L, which, tag, a0, a1):
    """The pass's and the mine's: a low skirt of snow where the old range stood, and the peaks on it."""
    R = L[0][2]; X, Z, r, a = polar(ctr, a0, a1, 62 if tag == 'M' else 78, R + 95, 2.2); o = old(which, X, Z); g = old('g', X, Z); g = np.where(np.isnan(g), np.nanmedian(g), g)
    lot = float(old('g', np.array([[ctr[0]]]), np.array([[ctr[1]]]))[0, 0]); b = np.fmax(g, lot - 6) if tag == 'M' else g; lo = sm(-1, 1.5, r - (R - 42)) * sm(R + 95, R + 55, r) * sm(a.min(), a.min() + .22, a) * sm(a.max(), a.max() - .22, a)
    if tag == 'Q': lo = lo * sm(SITES['mine']['r'] + 4, SITES['mine']['r'] + 40, np.hypot(X - MINE[0], Z - MINE[1]))   # its north end reaches the mine's lot: stay under that, or it is a snow dome over the yard
    Y = b + (9 + 5 * noise(X / 30, Z / 30, 8)) * lo * sm(R - 22, R + 8, r) - 6 * (1 - sm(R - 26, R - 16, r) * lo); ground('Vista_ridge' + tag, X, Z, Y, False, 9000)
    for kind, an, R_, H, fl in L:
        t = math.radians(an); x, z = ctr[0] + math.sin(t) * R_, ctr[1] + math.cos(t) * R_; s = np.array([[x + dx for dx in (-15, 0, 15)] for dz in (-15, 0, 15)]); y = np.nanmin(old('g', s, np.array([[z + dz] * 3 for dz in (-15, 0, 15)]))); y = lot - 6 if np.isnan(y) else max(y, lot - 8) if tag == 'M' else y
        stand(kind, x, z, y + 3, H, fl, an + 180, True, tag)

def build():
    for o in [o for o in bpy.data.objects if o.name.startswith('Vista_')]: bpy.data.objects.remove(o)
    _kit.clear(); _n.clear(); near_hills(); low_pine(); far_fields(); rows(); horseshoe(SADDLE, PASS, 'Q', 'Q', 165, 375); horseshoe(MINE, MINES, 'M', 'M', 232, 392)
    print({o.name: len(o.data.polygons) for o in bpy.data.objects if o.name.startswith('Vista_')})

def export(out):
    bpy.ops.object.select_all(action='DESELECT')
    for o in bpy.data.objects:
        if o.name.startswith('Vista_'): o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'ranges.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_vertex_color='ACTIVE')

if __name__ == '__main__' and '--' in sys.argv:
    bpy.ops.wm.read_factory_settings(use_empty=True); build(); export(sys.argv[sys.argv.index('--') + 1])
