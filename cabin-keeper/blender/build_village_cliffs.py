"""
The fishing village's rock (Christian, 2026-12-22: "make sure the cliffs are actually detailed and not just snowy slopes ... another waterfall in the
fishing village that makes a river that makes the pond ... a bridge going over the river and under the waterfall"): the cliff ring round its east side,
the falls leaping off it clear over the footbridge, their pool, and the river's ice shelves and rocks down to the lake (build_road.py's). Courses are falls_course.py's.
    blender -b --factory-startup --python blender/build_village_cliffs.py -- [--out dir] [--preview prefix]
Writes village_cliffs.glb in the road's own space: VCliff, VRiver (its banks), VFallsWater, VPool, VRiverWater, VCliffCol.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clay_rock
from clay_rock import *
from falls_course import *
from hew import hew, band, blur, look, gentle
HERE_ = os.path.dirname(os.path.abspath(__file__))
# local space: the lake's middle at 0, x = Godot x, y = -Godot z, z the world's height
A0, A1, TOP, FOOT = 20.0, 158.0, 14.7, -17.5
def pol(a, r): a = math.radians(a); return math.sin(a) * r, -math.cos(a) * r
def bearing(x, y): return np.degrees(np.arctan2(x, -y))
def uv_(x, y): a = bearing(x, y); return np.radians(a - V_ANG) * 67.0, np.hypot(x, y), a   # u: metres along the wall from the falls
CELL, Z0 = .06, -20.0; U0, U1 = math.radians(A0 - V_ANG) * 67 - 1, math.radians(A1 - V_ANG) * 67 + 1
def wall():
    """The wall's face as a map: how far out from the lake it stands (metres), by u along it and height. Lumps, buttresses, four benches for the snow to lie on and the
    lip the water leaves from; then hewn flat, big cuts first. Also: the scale that makes it a distance, its hollows, its faces' numbers."""
    U, Z = np.arange(U0, U1, CELL)[None, :], np.arange(Z0, 18, CELL)[:, None]; sh = (Z.size, U.size); rng = np.random.default_rng(5); bd = lambda size, sx=1, sy=1: band(sh, CELL, size, rng, sx, sy); calm = np.exp(-(U / 13) ** 2)
    t = (Z - FOOT) / (TOP + 1 - FOOT); s = t * 4 + .30 * np.sin(U * .09 + 7) + .2 * np.sin(U * .23) + .30 * bd(9, 1, 4); st = np.floor(s) + ss(s - np.floor(s), .84, 1.0); a = np.degrees(U / 67) + V_ANG
    R = 66.6 + 24 * (ss(a, A0 + 17, A0) + ss(a, A1 - 17, A1)) + 2.6 * np.exp(-(U / 9.5) ** 2) + (1 - calm) * (2.4 * np.sin(U * .062 + .6) + 1.5 * np.sin(U * .17 + 2)) + (.27 - .15 * calm) * (TOP + 1 - FOOT) * (st / 4 + .25 * t)
    R = R - 1.5 * bd(9, 1.5, .6) - .75 * bd(4.2, 1.3, .8) - .16 * bd(1.8)
    w = 6.2 + .22 * (Z - 8) + .5 * bd(3); lip = 62.9 + .85 * np.maximum(10.4 - Z, 0) + 1.6 * np.maximum(np.abs(U) - w, 0) + 60 * ss(Z, 6.5, 3.5); R = smin(R, lip, 1.6)   # the overhang: it stands out past the footbridge below, so the water drops straight off it (leaping there from the wall it was a ribbon across the sky)
    H = -R; area = sh[0] * sh[1] * CELL ** 2; num = 0
    for r, per, tilt, deep, k in ((3.3, 4.0, .13, .30, .5), (1.5, 1.3, .12, .07, .35), (.6, .5, .11, .02, .2)): H, n = hew(H, CELL, r, int(area / r ** 2 * per), tilt, deep, int(r * 100), follow=.8, steep=.9); num = num + k * n
    low = blur(H, .5, CELL) - H; return -H, gentle(H, CELL), ss(low, .05, .40), num
FACE, TRUE, HOLLOW, NUM = wall()
def on(A, x, y, z): u, r, a = uv_(x, y); return look(A, CELL, u - U0, z - Z0)
def rock(x, y, z):
    u, r, a = uv_(x, y); k = look(TRUE, CELL, u - U0, z - Z0); calm = np.exp(-(u / 13) ** 2)
    top = TOP + 1.2 + (1 - calm) * (2.0 * np.sin(u * .083 + 1) + 1.3 * np.sin(u * .21)) + .7 * noise(u, r, z * 0, .16) - 3.5 * ss(r, 79, 93) + .5 * look(NUM, CELL, u - U0, (r - 62) * .9)
    d = smax((look(FACE, CELL, u - U0, z - Z0) - r) * k, (z - top) * .8, .4); return smax(d, -np.maximum(np.maximum(np.hypot(u / 4.0, (z - 15.0) / 2.95) - 1, r - 92) * 1.6, 60 - r), .5)   # the stream's bed through the top
def cut(x, y, z): return on(HOLLOW, x, y, z), on(NUM, x, y, z)
def spray(x, y, z): u, r, a = uv_(x, y); return np.exp(-(u / (8.5 + 1.5 * np.sin(z * .7))) ** 2) * ss(z, 15, 9)   # the rock by the falls is wet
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
            d, h = near(x, y); w = .28 * noise(x, y, z * 0, 1.1) + .12 * noise(x, y, z * 0, 2.9); h = h - .8 * (lift > .3) * ss(np.minimum(np.abs(np.hypot(x, y) - 39), np.abs(np.hypot(x, y) - 63.2)), 2.6, 1.7)   # the snow sinks away under both footbridges
            return smax(smax(inn + w - d, d - out - w, .1), np.abs(z - h - lift + .12) - .13, .10)
        g = (lambda x, y, z, col=col: mix(paint(len(x), col), 0x9CC9E0, .5 * ss(noise(x, y, z, 1.5), .1, .8))) if col != SNOWC else SNOWC
        b = (min(X.min(), cx - 8) - 5, max(X.max(), cx + 8) + 5, min(Z.min(), cy - 8) - 5, max(Z.max(), cy + 8) + 5, -19.4, -15.4)
        h2 = lambda x, y, z, f=f: np.maximum(f(x, y, z), 23.5 - np.hypot(x, y)); c.P(h2, g, b, .05)
    boulders(c, bankrocks(), 8, .58)
def water():
    e = lambda r, z: (*pol(V_ANG, r), z)
    P = [e(74, 13.22), e(70, 13.15), e(66, 13.0), e(63.4, 12.75), e(62.2, 11.9), e(61.4, 9.4), e(60.8, 4.4), e(60.3, -1.8), e(59.9, -8.0), e(59.5, V_POOL_Y - .2)]
    o = waterfall('VFallsWater', [(0, -math.hypot(q[0], q[1]), q[2]) for q in P], 5.4, 6.6, .75, 7, 60, 3); o.data.transform(Matrix.Rotation(math.radians(V_ANG), 4, 'Z'))
    cx, cy = pol(V_ANG, V_POOL[0]); return [o, disc('VPool', (cx, cy, V_POOL_Y), (V_POOL[1] - .1,) * 2), ribbon('VRiverWater', [(p[0] - BASIN[0], -(p[1] - BASIN[1]), p[2]) for p in VILLAGE_RIVER], 4.0)]

if __name__ == '__main__':
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); prev = opt('--preview'); Sc, Sb = 92.0, 50.0
    c = Big('VCliff', Sc, float(opt('--vox', .0040)) if prev else .0014, 150000); f = lambda x, y, z: rock(x, y, z)
    n = 6
    for i in range(n):   # by sectors, so each one's box is small
        a, b = A0 + (A1 - A0) * i / n, A0 + (A1 - A0) * (i + 1) / n; q = [pol(t, r) for t in np.linspace(a, b, 7) for r in (62, 97)]; xs, ys = [p[0] for p in q], [p[1] for p in q]
        c.P(lambda x, y, z, a=a, b=b: np.maximum(f(x, y, z), np.radians(np.maximum(a - bearing(x, y), bearing(x, y) - b) - .6) * 70), stone_look(f, cut, .32, .60, lambda x, y, z: .12 * ss(z, 11, 14), spray), (min(xs) - 1, max(xs) + 1, min(ys) - 1, max(ys) + 1, -20, 17.5), .15)
    boulders(c, [(*pol(V_ANG + s * d, r), FOOT + 1.0, q) for s, d, r, q in ((-1, 9, 65, 1.7), (1, 10, 65, 2.0), (-1, 17, 65.5, 1.3), (1, 21, 66, 1.5), (-1, 29, 66, 1.9), (1, 33, 67, 1.6), (-1, 41, 66, 1.4), (-1, 53, 66.5, 1.8), (-1, 62, 67, 1.3), (1, 27, 65, .9), (-1, 23, 64.6, .9))], 31, .55, .05, 16)
    hi = sculpt(c); low = hi['low'] * Sc; print('cliff', len(hi.data.polygons), '%.0fs' % (time.time() - t0), flush=True)
    def hidden(q, nn): X = q * [Sc, Sc, Sc]; r = np.hypot(X[:, 0], X[:, 1]); return (r > 92) | (nn[:, 2] < -.75) & (X[:, 2] + low < -18)
    cull(hi, hidden)
    k = Big('VRiver', Sb, .0030 if prev else .0019, 16000); banks(k); bk = sculpt(k); bl = bk['low'] * Sb; print('banks', len(bk.data.polygons), '%.0fs' % (time.time() - t0), flush=True)
    wat = water()
    if prev:
        for o in wat: looks(o, 'w', 0xBFE0EE)
        for o in wat: q = o.data.color_attributes.get('Col') or o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); q.data.foreach_set('color', [.62, .84, .93, 1] * len(o.data.vertices))
        for o, s, l in ((hi, Sc, low), (bk, Sb, bl)): o.scale = (s,) * 3; o.location.z = l
        bpy.ops.import_scene.gltf(filepath=opt('--road')) if opt('--road') else None
        fx, fy = pol(V_ANG, 62); ax, ay = pol(V_ANG + 8, 34); preview([hi, bk, *wat], [], prev, {'lake': ((ax, ay, -11), (fx, fy, -4)), 'wide': ((-30, 0, 6), (55, 10, -3)), 'near': ((*pol(V_ANG + 9, 52), -13.5), (*pol(V_ANG, 65), -7)), 'river': ((*pol(V_ANG - 9, 30), -10), (*pol(V_ANG, 45), -18))}); sys.exit()
    los = {**bake([hi], [150000], 8192, 'VCliff'), **bake([bk], [26000], 4096, 'VRiver')}; T = Matrix.Translation((BASIN[0], -BASIN[1], 0)); res = []
    for nm, s, l in (('VCliff', Sc, low), ('VRiver', Sb, bl)): o = los[nm]; o.data = o.data.copy(); o.data.transform(T @ Matrix.Translation((0, 0, l)) @ Matrix.Scale(s, 4)); o.location = (0, 0, 0); o.name = o.data.name = nm; res.append(o)
    for o in wat: o.data.transform(T); looks(o, 'FallsWater', 0x9FC8DA)
    crumbs(res[0]); col = res[0].copy(); col.data = res[0].data.copy(); bpy.context.collection.objects.link(col); clay_rock.cut(col, 6000); col.data.materials.clear(); col.name = col.data.name = 'VCliffCol'
    only(*res, col, *wat); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'village_cliffs.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('CLIFFS_OK %.0fs' % (time.time() - t0))
