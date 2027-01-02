"""
The rest of the fishing village's bowl in the falls cliff's rock (Christian, 2026-12-22: "make the rest of the sides of the fishing village blend and match
more with the waterfall cliff"): where the ground round the lake is steep and nothing is built on it, it breaks out in the same blocks and snowy ledges as
build_village_cliffs.py's wall. It follows the real ground, read from the installed mountain_road.glb, and keeps off the road, its fences and every prop.
    blender -b --factory-startup --python blender/build_village_bowl.py -- [--out dir] [--preview prefix]
Writes village_bowl.glb in the road's own space (VBowl, VBowlCol) and bowl_rock.json here: the rock's height on a 2 m grid, which build_road.py reads to
stand its pines on the ledges and take away those on a face. After the ground changes: build_road.py, this, build_road.py again.
"""
import os, sys, json, struct
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clay_rock
from clay_rock import *
from falls_course import *
from mathutils.kdtree import KDTree
from hew import hew, band, look, blur as soften
HERE_ = os.path.dirname(os.path.abspath(__file__)); N, GR = 101, 2.0   # the grid: 2 m, +-100 m round the lake
def nodes(path):   # (name, points in Godot's metres) of every node of a glb; an empty is one point
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = memoryview(b)[28 + n:]
    for nd in j['nodes']:
        t = np.array(nd.get('translation', [0, 0, 0]), float)
        if 'mesh' not in nd: yield nd['name'], t[None], False; continue
        for pr in j['meshes'][nd['mesh']]['primitives']:
            a = j['accessors'][pr['attributes']['POSITION']]; v = j['bufferViews'][a['bufferView']]; yield nd['name'], np.frombuffer(B, np.float32, a['count'] * 3, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 3) + t, True
def blur(a, k):
    for _ in range(k): p = np.pad(a, 1, 'edge'); a = (p[1:-1, 1:-1] * 4 + 2 * (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) + p[:-2, :-2] + p[2:, 2:] + p[:-2, 2:] + p[2:, :-2]) / 16
    return a
def lake_r(a): d = (np.degrees(a) - 172 + 180) % 360 - 180; return 23 + 2.5 * np.sin(a * 3 + 1) + 1.5 * np.sin(a * 5) + 46 * np.exp(-(d / 19) ** 2) * (1 + .07 * np.sin(a * 23))   # build_road.py's
def ground():   # every snow slope of the bowl is rock now (Christian, 2026-12-23: "REPLACE ALL THE SNOW SLOPES WITH THE NEW CLIFFS"). Grids by [x, y] in local space (x = Godot x - the lake's, y = -(Godot z - the lake's)): height, and how much rock (0..1)
    n = (N - 1) * 4 + 1; ax = (np.arange(n) - n // 2) * GR / 4; X, Y = np.meshgrid(ax, ax, indexing='ij'); r = np.hypot(X, Y); a = np.degrees(np.arctan2(X, -Y)) % 360   # where the rock is, to half a metre: the strips between the lane's bends are a few metres wide
    road, fence, prop = [], [], []   # how near each lets the rock come; the ploughed banks do not hold it off, they lie on its foot
    for name, P, mesh in nodes(os.path.join(HERE_, '../../godot/assets/models/mountain_road.glb')):
        q = np.stack([P[:, 0] - BASIN[0], -(P[:, 2] - BASIN[1])], 1); q = q[np.hypot(q[:, 0], q[:, 1]) < 145]
        if name.startswith(('Look_runbanks', 'Look_wires', 'Look_tarms', 'TreeAt', 'Road_terrain', 'Road_laneberm', 'Road_berm', 'Look_lanesnow', 'Look_icicles', 'PropAt_vlitter', 'PropAt_coverbranch', 'Look_chunks')) or 'outcrop' in name or 'Col' in name: continue
        (road if name.startswith(('Road_lane', 'Road_surface')) and 'fence' not in name and 'track' not in name else fence if 'fence' in name or 'pondreeds' in name else prop).append(q)
    def far(L):
        K = np.unique((np.concatenate(L) * 4).round(), axis=0) / 4; t = KDTree(len(K)); [t.insert((x, y, 0), k) for k, (x, y) in enumerate(K)]; t.balance(); return np.array([t.find((x, y, 0))[2] for x, y in zip(X.ravel(), Y.ravel())]).reshape(n, n)
    Dr, Df, Dp = far(road), far(fence), far(prop)
    sa = np.linspace(0, tau, 720, endpoint=False); t = KDTree(720); [t.insert((*(np.array([math.sin(q), -math.cos(q)]) * lake_r(q)), 0), k) for k, q in enumerate(sa)]; t.balance()
    ld = np.array([t.find((x, y, 0))[2] for x, y in zip(X.ravel(), Y.ravel())]).reshape(n, n); ld = np.where(r < lake_r(np.arctan2(X, -Y)), -ld, ld)
    H = np.array(json.load(open(os.path.join(HERE_, 'bowl_ground.json'))), float)   # the ground before build_road.py sank it under this rock
    G = blur(H, 2); gx, gy = np.gradient(G, GR); wall = ss(a, 138, 147) + ss(a, 41, 32)   # the falls' own wall stands from 20 to 158, drawing back at its ends: this runs in behind them
    M = ss(at(np.hypot(gx, gy), X, Y), .20, .36) * ss(ld, 2.5, 5.5) * ss(r, 97, 90) * np.clip(wall, 0, 1); off = ss(Dr, 1.3, 2.2) * ss(Df, .25, .8) * ss(Dp, 1.2, 2.6)
    return G, H, blur(M, 6) * off, ss(np.minimum(Dr, Df + 1), 3, 8)
def at(A, x, y):   # a grid's value between its points; A is any grid over the same 200 m
    n = len(A); g = GR * (N - 1) / (n - 1); u, v = np.clip(x / g + n // 2, 0, n - 1.001), np.clip(y / g + n // 2, 0, n - 1.001); i, j = u.astype(int), v.astype(int); u, v = u - i, v - j
    return (A[i, j] * (1 - u) + A[i + 1, j] * u) * (1 - v) + (A[i, j + 1] * (1 - u) + A[i + 1, j + 1] * u) * v
G, H, MF, WILD = ground(); M = MF[::4, ::4]   # WILD: 0 beside a road or a fence, 1 well clear of it. Beside a road the snow under the rock is not sunk, so the rock is low there and its joints too shallow to show it
P_ = 4.4   # a ledge every so many metres, as on the falls' wall
def top(x, y):   # the rock's own height: the slope cut into steps, sunk out of sight where there is none
    h, m, w = np.maximum(at(G, x, y), at(H, x, y)), at(MF, x, y), at(WILD, x, y); ph = 1.3 * np.sin(x * .061 + 1) + 1.1 * np.sin(y * .073) + .8 * noise(x, y, x * 0, .13); s = (h + ph) / P_; f = np.floor(s)
    return (at(H, x, y) - 1.6) * (1 - m) + (h + .60 - .30 * w + (P_ * (f + ss(s - f, 0, .42)) - ph - h) * (.4 + .6 * w)) * m, m, w
CELL, TILE = .08, 38.4
def stone():   # a wall of hewn stone as on the falls' cliff (hew.py), repeating every TILE metres: how far it stands out, its hollows, its faces' numbers
    n = int(TILE / CELL); rng = np.random.default_rng(6); bd = lambda size, sx=1, sy=1: band((n, n), CELL, size, rng, sx, sy); D = .80 * bd(6.5, 1.3, .8) + .55 * bd(3.6) + .14 * bd(1.7); num = 0
    for r, per, tilt, deep, q in ((2.9, 4.0, .13, .28, .5), (1.4, 1.3, .12, .07, .35), (.6, .5, .11, .02, .2)): D, k = hew(D, CELL, r, int(TILE ** 2 / r ** 2 * per), tilt, deep, int(r * 100), wrap=True, steep=.9); num = num + q * k
    return D - D.mean(), ss(soften(D, .5, CELL, True) - D, .05, .40), num
STONE = stone(); _g = np.arange(401) * .5 - 100; _X, _Y = np.meshgrid(_g, _g, indexing='ij'); _t = soften(top(_X.ravel(), _Y.ravel())[0].reshape(401, 401), .8, .5); SX, SY = np.gradient(_t, .5)
def sides(x, y):   # how much of the stone is laid on from the east, the north and above, by the way the steps face
    a, b = np.abs(at(SX, x, y)) ** 4, np.abs(at(SY, x, y)) ** 4; c = .7 ** 4; s = a + b + c; return a / s, b / s, c / s
def laid(k, x, y, z):
    f = lambda u, v: look(STONE[k], CELL, (u % TILE) * .9975, (v % TILE) * .9975); a, b, c = sides(x, y); return a * f(y, z) + b * f(x, z) + c * f(x, y)
def rock(x, y, z):
    t, m, w = top(x, y); h = at(H, x, y); k = np.minimum(np.sqrt(1 + at(SX, x, y) ** 2 + at(SY, x, y) ** 2), 3)
    d = (z - t) * .55 - m * (.3 + .7 * w) * .85 * k * laid(0, x, y, z); d = np.minimum(d, (z - h - .2 + 3 * (1 - ss(m, .35, .65))) * .6)   # never under the ground it covers, or the snow sheet shows in the hollow
    return np.maximum(d, (h - 4.6 - z) * .6)
def cut(x, y, z): return laid(1, x, y, z), laid(2, x, y, z)

if __name__ == '__main__':
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); prev = opt('--preview'); Sb = 92.0
    ax = (np.arange(N) - N // 2) * GR; X, Y = np.meshgrid(ax, ax, indexing='ij'); t, m, _ = top(X.ravel(), Y.ravel()); t = np.where(m > .06, t, H.ravel()).reshape(N, N); print('rock on', int((M > .5).sum() * GR * GR), 'm2', flush=True)
    c = Big('VBowl', Sb, .0036 if prev else .0015, 150000); T = 20.0
    for i in range(-5, 5):
        for j in range(-5, 5):   # by tiles, so each one's box is low and small
            x0, y0 = i * T, j * T; k = (X >= x0 - 2) & (X <= x0 + T + 2) & (Y >= y0 - 2) & (Y <= y0 + T + 2)
            if MF[int(max(x0 + 100, 0) * 2):int(x0 + 100 + T) * 2 + 1, int(max(y0 + 100, 0) * 2):int(y0 + 100 + T) * 2 + 1].max() < .1: continue
            c.P(lambda x, y, z, x0=x0, y0=y0: np.maximum(rock(x, y, z), np.maximum(np.abs(x - x0 - T / 2), np.abs(y - y0 - T / 2)) - T / 2 - .5), stone_look(rock, cut, .32, .60),
                (x0 - .8, x0 + T + .8, y0 - .8, y0 + T + .8, H[k].min() - 4.8, H[k].max() + 5), .15)
    hi = sculpt(c); low = hi['low'] * Sb; print('bowl', len(hi.data.polygons), '%.0fs' % (time.time() - t0), flush=True)
    cull(hi, lambda q, nn: (q[:, 2] * Sb + low < at(H, q[:, 0] * Sb, q[:, 1] * Sb) - .7))
    if prev:
        hi.scale = (Sb,) * 3; hi.location.z = low; preview([hi], [], prev, {'west': ((30, 0, 6), (-60, -5, -4)), 'lane': ((-10, 0, 14), (-45, -38, -2)), 'south': ((10, 40, 8), (0, -60, -4)), 'top': ((0, -60, 150), (0, 0, -10))}); sys.exit()
    lo = bake([hi], [150000], 8192, 'VBowl')['VBowl']; lo.data = lo.data.copy(); lo.data.transform(Matrix.Translation((BASIN[0], -BASIN[1], 0)) @ Matrix.Translation((0, 0, low)) @ Matrix.Scale(Sb, 4)); lo.location = (0, 0, 0); lo.name = lo.data.name = 'VBowl'; crumbs(lo)
    col = lo.copy(); col.data = lo.data.copy(); bpy.context.collection.objects.link(col); clay_rock.cut(col, 14000); col.data.materials.clear(); col.name = col.data.name = 'VBowlCol'
    json.dump([[round(float(v), 1) if q > .06 else None for v, q in zip(a, b)] for a, b in zip(t, M)], open(os.path.join(HERE_, 'bowl_rock.json'), 'w'), separators=(',', ':'))
    full = (M > .72) & (WILD[::4, ::4] > .9); full = full & np.all([np.roll(M, (i, j), (0, 1)) > .45 for i in (-1, 0, 1) for j in (-1, 0, 1)], 0); json.dump(np.argwhere(full).tolist(), open(os.path.join(HERE_, 'bowl_cover.json'), 'w'), separators=(',', ':'))   # where build_road.py sinks the snow out of the way
    only(lo, col); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'village_bowl.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('BOWL_OK %.0fs' % (time.time() - t0))
