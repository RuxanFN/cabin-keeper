"""
The fishing village's rock (Christian, 2026-12-22: "make sure the cliffs are actually detailed and not just snowy slopes ... another waterfall in the
fishing village that makes a river that makes the pond ... a bridge going over the river and under the waterfall"): the cliff ring round its east side,
the falls leaping off it clear over the footbridge, their pool, and the river's ice shelves and rocks down to the lake. Courses are falls_course.py's.
    blender -b --factory-startup --python blender/build_village_cliffs.py -- [--out dir] [--preview prefix]
Writes village_cliffs.glb in the road's own space: VCliff, VRiver (its banks), VLake (the bay's ice, the shore), VFallsWater, VPool, VRiverWater, VFoam, VCliffCol.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_rock import *
from falls_course import *
HERE_ = os.path.dirname(os.path.abspath(__file__))
# local space: the lake's middle at 0, x = Godot x, y = -Godot z, z the world's height
A0, A1, TOP, FOOT = 20.0, 158.0, 14.7, -17.5
def pol(a, r): a = math.radians(a); return math.sin(a) * r, -math.cos(a) * r
def bearing(x, y): return np.degrees(np.arctan2(x, -y))
def uv_(x, y): a = bearing(x, y); return np.radians(a - V_ANG) * 67.0, np.hypot(x, y), a   # u: metres along the wall from the falls
def rock(x, y, z):
    u, r, a = uv_(x, y); ends = 24 * (ss(a, A0 + 17, A0) + ss(a, A1 - 17, A1)); bay = 2.6 * np.exp(-(u / 9.5) ** 2)
    calm = np.exp(-(u / 13) ** 2); v = r - 66.6 - ends - bay - (1 - calm) * (2.4 * np.sin(u * .062 + .6) + 1.5 * np.sin(u * .17 + 2)); top = TOP + 1.2 + (1 - calm) * (2.0 * np.sin(u * .083 + 1) + 1.3 * np.sin(u * .21)) + .7 * noise(u, r, z * 0, .16) - 3.5 * ss(r, 79, 93)
    d = cliff(u, v, z, top, FOOT, .27 - .15 * calm, 4, .95, 7)   # wide ledges for the snow to lie on, buttresses between them
    lip = smax(smax(np.abs(u) - 5.8 - .25 * (z - 8), 68.3 - r + .55 * np.maximum(9.6 - z, 0), .8), np.maximum(z - 14.2, 6.5 - z), .8) + carve(u, r, z, (2.6, 2.6, 2.2), .45, .4, 2)   # the overhang the water leaves from
    d = smin(d, smax(lip, r - 82, 1), .8)
    return smax(d, -np.maximum(np.maximum(np.hypot(u / 3.9, (z - 15.0) / 2.5) - 1, r - 92) * 1.6, 66 - r), .5)   # the stream's bed through the top
def ice(c):   # the blue curtains frozen to the wall beside the falls, and icicles under every ledge near them
    for i, (u, w, z0, z1, ro) in enumerate(((-7.2, 2.6, 11.5, -13, .9), (7.4, 3.0, 12.0, -14, 1.0), (-11.5, 1.7, 7, -9, .6), (12.4, 1.9, 8, -11, .7), (-27, 1.6, 9, -4, .6), (31, 1.8, 9, -6, .6), (-46, 1.4, 6, -7, .5), (52, 1.5, 6, -6, .5))):
        a = V_ANG + math.degrees(u / 67); n = 5
        for k in range(n):
            q = u + (k / (n - 1) - .5) * w * 1.6; aa = V_ANG + math.degrees(q / 67); zt = z0 - .8 * abs(k - 2) - .6 * math.sin(k * 3 + i); zb = z1 + (z0 - z1) * .45 * h3(i, k, 1, 5)
            def face(z, aa=aa):   # find the wall at this bearing and height
                R = np.arange(63, 90, .15); P = np.array([pol(aa, r) for r in R]); D = rock(P[:, 0], P[:, 1], np.full(len(R), z)); i_ = np.argmax(D < 0); return R[i_] if (D < 0).any() else 80
            pts = [(*pol(aa, face(z) - .15 * ro), z) for z in np.linspace(zt, zb, 6)]
            c.line(pts, ro * .55, lambda X, Y, Z: mix(mix(paint(len(X), 0xBFE0F0), 0x86BBDC, .8 * ss(noise(X, Y, Z * .3, 1.3), -.1, .7)), 0xEEF7FC, .5 * ss(noise(X + 9, Y, Z * .3, 2), .2, .7)), .12, k=.25, n=3)
def bankrocks():
    out = []; P = VILLAGE_RIVER; rng = np.random.default_rng(4)
    T = np.gradient(P[:, :2], axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    for i in range(0, len(P) - 1):
        for s in (-1, 1):
            if rng.random() < .62: d = 2.0 + rng.uniform(.0, .9); r = rng.uniform(.28, .85) * (1 if rng.random() < .8 else 1.35); x, z = P[i, 0] - T[i, 1] * s * d, P[i, 1] + T[i, 0] * s * d; rr = math.hypot(x - BASIN[0], z - BASIN[1]); (abs(rr - 39) > 2.6 and rr > 24) and out.append((x - BASIN[0], -(z - BASIN[1]), P[i, 2] + .12, r))
    for k in range(3): i = (9, 17, 28)[k]; out.append((P[min(i, len(P) - 1), 0] - BASIN[0] + .3, -(P[min(i, len(P) - 1), 1] - BASIN[1]), P[min(i, len(P) - 1), 2] - .15, .55))
    cx, cy = pol(V_ANG, V_POOL[0])
    for k in range(30):
        a = k * tau / 30 + rng.uniform(-.08, .08); d = V_POOL[1] + rng.uniform(-.1, .8); x, y = cx + math.cos(a) * d, cy + math.sin(a) * d; u = math.radians(float(bearing(x, y)) - V_ANG) * 63; rr = math.hypot(x, y)
        if (abs(rr - 63.2) < 1.9 and abs(u) > 5) or (rr < 56 and abs(u) < 2.6): continue   # the bridge's ends, the river's way out
        out.append((x, y, V_POOL_Y + .1, rng.uniform(.5, 1.25)))
    return out
def banks(c):
    P = VILLAGE_RIVER; X, Z, H = P[:, 0] - BASIN[0], -(P[:, 1] - BASIN[1]), P[:, 2]; cx, cy = pol(V_ANG, V_POOL[0])
    def near(x, y):   # distance from the river's middle and its height there (in slices: few points, many voxels)
        b = np.full(np.shape(x), 1e9); h = np.zeros(np.shape(x))
        for i in range(len(X)): d = (x - X[i]) ** 2 + (y - Z[i]) ** 2; m = d < b; b = np.where(m, d, b); h = np.where(m, H[i], h)
        b = np.sqrt(b); q = np.hypot(x - cx, y - cy) - V_POOL[1] + 2.0; h = np.where(q < b, V_POOL_Y, h); return smin(b, q, .8), h
    for lift, inn, out, col in ((.05, 1.45, 2.7, 0xB9DCEC), (.17, 1.85, 3.1, 0xDDEDF5), (.34, 2.3, 3.9, SNOWC)):   # two shelves of ice, then snow, each a step up and back
        def f(x, y, z, lift=lift, inn=inn, out=out):
            d, h = near(x, y); w = .28 * noise(x, y, z * 0, 1.1) + .12 * noise(x, y, z * 0, 2.9); keep = np.minimum(np.abs(np.hypot(x, y) - 63.2) - 1.0, 99) * 0
            return smax(smax(inn + w - d, d - out - w, .1), np.abs(z - h - lift + .12) - .13, .10) + keep
        g = (lambda x, y, z, col=col: mix(paint(len(x), col), 0x9CC9E0, .5 * ss(noise(x, y, z, 1.5), .1, .8))) if col != SNOWC else SNOWC
        b = (min(X.min(), cx - 8) - 5, max(X.max(), cx + 8) + 5, min(Z.min(), cy - 8) - 5, max(Z.max(), cy + 8) + 5, -19.4, -15.4)
        h2 = lambda x, y, z, f=f: np.maximum(f(x, y, z), 23.5 - np.hypot(x, y)); c.P(h2, g, b, .05)
    boulders(c, bankrocks(), 8, .58)
    for i, (x, y, z, r) in enumerate(bankrocks()):
        if i % 5 == 2: [c.rod((x + .1 * j, y + r + .1, z - .1), (x + .1 * j + .12 * math.sin(i + j), y + r + .15, z + .8 + .3 * h3(i, j, 0, 1)), .035, 0xC2A566, .02) for j in range(-2, 3)]
def lake_r(a): return 23 + 2.5 * np.sin(a * 3 + 1) + 1.5 * np.sin(a * 5)   # build_road.py's
def bay():   # the frozen bay's outline: build_road.py draws it round the rink and the fishing holes
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(HERE_, '../../godot/assets/models/road_vista.glb')); new = [o for o in bpy.data.objects if o not in old]
    o = next(o for o in new if o.name.startswith('Vista_bayice')); P = np.array([o.matrix_world @ v.co for v in o.data.vertices])[:, :2] - [BASIN[0], -BASIN[1]]; [bpy.data.objects.remove(q) for q in new]
    mid = P.mean(0); a = np.arctan2(P[:, 1] - mid[1], P[:, 0] - mid[0]); rr = np.hypot(*(P - mid).T); k = rr > 6; o_ = np.argsort(a[k]); return mid, a[k][o_], rr[k][o_]
def lake(c):
    F = BASIN_FLOOR; mid, A, R = bay(); wrap = lambda b: np.interp(b, np.concatenate([A - tau, A, A + tau]), np.tile(R, 3))
    edge = lambda x, y: np.maximum(np.hypot(x - mid[0], y - mid[1]) - wrap(np.arctan2(y - mid[1], x - mid[0])), np.hypot(x, y) - lake_r(np.arctan2(x, -y)) - .6)   # <0 on the ice
    def ice_(x, y, z):
        e = edge(x, y) + .25 * noise(x, y, z * 0, .9); j, n = cells(x, y, z * 0, (6.5, 6.5, 9), 12); lip = .10 * ss(e, -1.3, -.4); return smax(e, np.abs(z - F + .04 - lip * .5 + .015 * (1 - ss(j, 0, .35))) - .145 - lip * .5, .07)
    def col(x, y, z):
        j, n = cells(x, y, z * 0, (6.5, 6.5, 9), 12); q = mix(mix(paint(len(x), 0xA9D3E6), 0x86BDD8, .7 * ss(noise(x, y, z * 0, .22), -.2, .7)), 0xC9E6F2, .5 * ss(n, .5, 1)); q = mix(q, 0xEDF7FB, .85 * (1 - ss(j, .02, .16))); w = ss(noise(x + 40, y * 1.6, z * 0, .16) + .3 * noise(x, y, z * 0, .6), .12, .40); return mix(q, SNOWC, np.maximum(w, .9 * ss(edge(x, y), -1.0, -.3)))
    c.P(ice_, col, (-28, 28, -28, 28, F - .25, F + .22), .02)
    rng = np.random.default_rng(9)
    for k in range(46):   # floes broken off its edge, and brash
        i = rng.integers(len(A)); q = R[i] + rng.uniform(.7, 3.4); x, y = mid[0] + math.cos(A[i]) * q, mid[1] + math.sin(A[i]) * q; r = rng.uniform(.25, .95); a = rng.uniform(0, 3)
        if math.hypot(x, y) > lake_r(math.atan2(x, -y)) - 1.4 - r: continue
        if abs(float(bearing(x, y)) - 83.4) < 9 and math.hypot(x, y) > 13: continue   # clear of the dock
        with c.at((x, y, F + .04), az=math.degrees(a)): c.P(lambda X, Y, Z, r=r, k=k: smax(np.hypot(X, Y * 1.3) - r * (1 + .08 * np.cos(3 * np.arctan2(Y, X) + k) + .05 * np.cos(4 * np.arctan2(Y, X) + 2 * k)), np.abs(Z) - .10, .05), lambda X, Y, Z, r=r: mix(paint(len(X), 0xBFE0EE), SNOWC, ss(np.hypot(X, Y * 1.3), r * .9, r * .3)), (-r * 1.3, r * 1.3, -r * 1.3, r * 1.3, -.12, .12), .01)
    for lift, inn, out, h in ((.03, -2.1, .3, 0xB4D9EA), (.13, -1.15, .8, 0xDCEDF5), (.27, -.25, 3.0, SNOWC)):   # shelf ice round the shore in steps, then snow; open where the river comes in
        def f(x, y, z, lift=lift, inn=inn, out=out):
            a = np.arctan2(x, -y); q = np.hypot(x, y) - lake_r(a); w = .3 * noise(x, y, z * 0, .8) + .14 * noise(x, y, z * 0, 2.3); g = 2.5 - np.abs(np.hypot(x, y) * np.sin(a - math.radians(V_ANG - 1))) - 99 * (np.cos(a - math.radians(V_ANG)) < 0)
            return smax(smax(smax(inn + w - q, q - out - w, .1), np.abs(z - F - lift + .13 + .10 * ss(q, 1.2, 3)) - .14, .10), g, .2)
        c.P(f, h, (-31, 31, -31, 31, F - .3, F + .45), .04)
    boulders(c, [((lake_r(t) + d) * math.sin(t), -(lake_r(t) + d) * math.cos(t), F + .12, q) for t, d, q in ((math.radians(rng.uniform(150, 420)), rng.uniform(-.9, 1.3), rng.uniform(.25, .9)) for _ in range(34))], 60, .55)
def foam(c):
    cx, cy = pol(V_ANG, 59.6); s = math.radians(V_ANG)
    for k in range(9): t = (k - 4) * .95; x, y = cx + math.cos(s) * t, cy + math.sin(s) * t; r = .75 + .25 * math.sin(k * 2.3); z = V_POOL_Y + .05; c.P(lambda X, Y, Z, x=x, y=y, z=z, r=r: ell(X, Y, Z, (x, y, z), (r, r, r * .55)) - .08 * r * noise(X, Y, Z, 4), 0xF4F8FC, (x - r * 1.2, x + r * 1.2, y - r * 1.2, y + r * 1.2, z - r * .7, z + r * .7), .2)
def water():
    e = lambda r, z: (*pol(V_ANG, r), z)
    P = [e(74, 13.3), e(70, 13.2), e(68.0, 12.9), e(66.6, 11.9), e(65.0, 9.0), e(63.4, 4.4), e(61.8, -1.8), e(60.6, -8.0), e(59.6, V_POOL_Y - .1)]
    o = curtain('VFallsWater', [(0, -math.hypot(q[0], q[1]), q[2]) for q in P], 6.2, 8.0, 9, 40, 3); o.data.transform(Matrix.Rotation(math.radians(V_ANG), 4, 'Z'))
    cx, cy = pol(V_ANG, V_POOL[0]); return [o, disc('VPool', (cx, cy, V_POOL_Y), (V_POOL[1] - .1,) * 2), ribbon('VRiverWater', [(p[0] - BASIN[0], -(p[1] - BASIN[1]), p[2]) for p in VILLAGE_RIVER], 4.0)]

if __name__ == '__main__':
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); prev = opt('--preview'); Sc, Sb = 92.0, 50.0
    c = Big('VCliff', Sc, .0055 if prev else .0036, 60000); f = lambda x, y, z: rock(x, y, z)
    n = 6
    for i in range(n):   # by sectors, so each one's box is small
        a, b = A0 + (A1 - A0) * i / n, A0 + (A1 - A0) * (i + 1) / n; q = [pol(t, r) for t in np.linspace(a, b, 7) for r in (62, 97)]; xs, ys = [p[0] for p in q], [p[1] for p in q]
        c.P(lambda x, y, z, a=a, b=b: np.maximum(f(x, y, z), np.radians(np.maximum(a - bearing(x, y), bearing(x, y) - b) - .6) * 70), rocky(f, .42, .52, lambda x, y, z: .12 * ss(z, 11, 14), warm=.35, seed=3, size=(3.6, 3.6, 5.5)), (min(xs) - 1, max(xs) + 1, min(ys) - 1, max(ys) + 1, -20, 17.5), .15)
    ice(c); boulders(c, [(*pol(V_ANG + s * d, r), FOOT + 1.0, q) for s, d, r, q in ((-1, 9, 65, 1.7), (1, 10, 65, 2.0), (-1, 17, 65.5, 1.3), (1, 21, 66, 1.5), (-1, 29, 66, 1.9), (1, 33, 67, 1.6), (-1, 41, 66, 1.4), (-1, 53, 66.5, 1.8), (-1, 62, 67, 1.3), (1, 27, 65, .9), (-1, 23, 64.6, .9))], 31, .55)
    hi = sculpt(c); low = hi['low'] * Sc; print('cliff', len(hi.data.polygons), '%.0fs' % (time.time() - t0), flush=True)
    def hidden(q, nn): X = q * [Sc, Sc, Sc]; r = np.hypot(X[:, 0], X[:, 1]); return (r > 92) | (nn[:, 2] < -.75) & (X[:, 2] + low < -18)
    cull(hi, hidden)
    k = Big('VRiver', Sb, .0030 if prev else .0019, 16000); banks(k); bk = sculpt(k); bl = bk['low'] * Sb; print('banks', len(bk.data.polygons), '%.0fs' % (time.time() - t0), flush=True)
    l_ = Big('VLake', 40.0, .0034 if prev else .0021, 22000); lake(l_); lk = sculpt(l_); ll = lk['low'] * 40; print('lake', len(lk.data.polygons), '%.0fs' % (time.time() - t0), flush=True)
    g = Big('VFoam', 10, .012, 1500); foam(g); fo = sculpt(g); fl = fo['low'] * 10; wat = water()
    if prev:
        for o in wat: looks(o, 'w', 0xBFE0EE)
        for o in wat + [fo]: q = o.data.color_attributes.get('Col') or o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); q.data.foreach_set('color', [.62, .84, .93, 1] * len(o.data.vertices))
        for o, s, l in ((hi, Sc, low), (bk, Sb, bl), (lk, 40, ll), (fo, 10, fl)): o.scale = (s,) * 3; o.location.z = l
        bpy.ops.import_scene.gltf(filepath=opt('--road')) if opt('--road') else None
        fx, fy = pol(V_ANG, 62); ax, ay = pol(V_ANG + 8, 34); preview([hi, bk, lk, fo, *wat], [], prev, {'lake': ((ax, ay, -11), (fx, fy, -4)), 'wide': ((-30, 0, 6), (55, 10, -3)), 'near': ((*pol(V_ANG + 9, 52), -13.5), (*pol(V_ANG, 65), -7)), 'lakeice': ((-26, 16, 0), (2, -2, -19)), 'river': ((*pol(V_ANG - 9, 30), -10), (*pol(V_ANG, 45), -18))}); sys.exit()
    los = bake([hi, bk, lk], [60000, 16000, 22000], 4096, 'VCliff'); T = Matrix.Translation((BASIN[0], -BASIN[1], 0)); res = []
    for nm, s, l in (('VCliff', Sc, low), ('VRiver', Sb, bl), ('VLake', 40, ll)): o = los[nm]; o.data = o.data.copy(); o.data.transform(T @ Matrix.Translation((0, 0, l)) @ Matrix.Scale(s, 4)); o.location = (0, 0, 0); o.name = o.data.name = nm; res.append(o)
    cut(fo, 1500); fo.data.transform(T @ Matrix.Translation((0, 0, fl)) @ Matrix.Scale(10, 4)); fo.data.color_attributes.remove(fo.data.color_attributes['Col']); looks(fo, 'Foam', 0xF4F8FC); fo.name = fo.data.name = 'VFoam'
    for o in wat: o.data.transform(T); looks(o, 'FallsWater', 0x9FC8DA)
    crumbs(res[0]); col = res[0].copy(); col.data = res[0].data.copy(); bpy.context.collection.objects.link(col); cut(col, 6000); col.data.materials.clear(); col.name = col.data.name = 'VCliffCol'
    only(*res, fo, col, *wat); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'village_cliffs.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('CLIFFS_OK %.0fs' % (time.time() - t0))
