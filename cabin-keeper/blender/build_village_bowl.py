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
from clay_rock import *
from falls_course import *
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
def ground():   # grids by [x, y] in local space (x = Godot x - the lake's, y = -(Godot z - the lake's)): height, and how much rock (0..1)
    H = np.full((N, N), np.nan); keep = set(); ax = (np.arange(N) - N // 2) * GR; X, Y = np.meshgrid(ax, ax, indexing='ij'); r = np.hypot(X, Y); a = np.degrees(np.arctan2(X, -Y)) % 360
    for n, P, mesh in nodes(os.path.join(HERE_, '../../godot/assets/models/mountain_road.glb')):
        x, y = P[:, 0] - BASIN[0], -(P[:, 2] - BASIN[1]); k = np.hypot(x, y) < 145; x, y, h = x[k], y[k], P[k, 1]
        if n.startswith('Road_terrain') and 'upland' not in n:
            i, j = np.rint(x / GR).astype(int) + N // 2, np.rint(y / GR).astype(int) + N // 2; m = (i >= 0) & (i < N) & (j >= 0) & (j < N); H[i[m], j[m]] = np.fmax(H[i[m], j[m]], h[m])
        elif n.startswith(('Look_runbanks', 'Look_wires', 'Look_tarms', 'TreeAt', 'Road_terrain')) or 'outcrop' in n or 'Col' in n: pass
        else: keep |= set(zip(np.rint(x).astype(int), np.rint(y).astype(int)))
    assert np.isfinite(H).all(), 'no ground under part of the bowl'
    K = np.array(sorted(keep), float); D = np.array([np.sqrt(((K - (x, y)) ** 2).sum(1).min()) for x, y in zip(X.ravel(), Y.ravel())]).reshape(N, N)
    sa = np.linspace(0, tau, 720, endpoint=False); S = np.stack([np.sin(sa), -np.cos(sa)], 1) * lake_r(sa)[:, None]; ld = np.sqrt(((np.stack([X, Y], -1)[:, :, None] - S) ** 2).sum(-1)).min(-1); ld = np.where(r < lake_r(np.arctan2(X, -Y)), -ld, ld)
    G = blur(H, 2); gx, gy = np.gradient(G, GR); wall = ss(a, 138, 147) + ss(a, 41, 32)   # the falls' own wall stands from 20 to 158, drawing back at its ends: this runs in behind them
    M = ss(np.hypot(gx, gy), .34, .60) * ss(D, 1.8, 4.6) * ss(ld, 3, 6.5) * ss(r, 97, 90) * np.clip(wall, 0, 1)
    return G, H, blur(np.minimum(M, 1), 1) * ss(D, 1.6, 3.2)
G, H, M = ground()
def at(A, x, y):
    u, v = np.clip(x / GR + N // 2, 0, N - 1.001), np.clip(y / GR + N // 2, 0, N - 1.001); i, j = u.astype(int), v.astype(int); u, v = u - i, v - j
    return (A[i, j] * (1 - u) + A[i + 1, j] * u) * (1 - v) + (A[i, j + 1] * (1 - u) + A[i + 1, j + 1] * u) * v
P_ = 4.4   # a ledge every so many metres, as on the falls' wall
def top(x, y):   # the rock's own height: the slope cut into steps, sunk out of sight where there is none
    h, m = at(G, x, y), at(M, x, y); ph = 1.3 * np.sin(x * .061 + 1) + 1.1 * np.sin(y * .073) + .8 * noise(x, y, x * 0, .13); s = (h + ph) / P_; f = np.floor(s)
    return (at(H, x, y) - 1.6) * (1 - m) + (P_ * (f + ss(s - f, 0, .42)) - ph + .30) * m, m
def rock(x, y, z):
    t, m = top(x, y); return np.maximum((z - t) * .55 + m * (carve(x, y, z, (4.4, 4.4, 6.0), .75, .5, 7) + .35 * carve(x, y, z, (1.8, 1.8, 1.5), .45, .45, 16)), (at(H, x, y) - 3 - z) * .6)

if __name__ == '__main__':
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); prev = opt('--preview'); Sb = 92.0
    ax = (np.arange(N) - N // 2) * GR; X, Y = np.meshgrid(ax, ax, indexing='ij'); t, m = top(X.ravel(), Y.ravel()); t = np.where(m > .06, t, H.ravel()).reshape(N, N); print('rock on', int((M > .5).sum() * GR * GR), 'm2', flush=True)
    c = Big('VBowl', Sb, .0055 if prev else .0036, 60000); T = 20.0
    for i in range(-5, 5):
        for j in range(-5, 5):   # by tiles, so each one's box is low and small
            x0, y0 = i * T, j * T; k = (X >= x0 - 2) & (X <= x0 + T + 2) & (Y >= y0 - 2) & (Y <= y0 + T + 2)
            if M[k].max() < .1: continue
            c.P(lambda x, y, z, x0=x0, y0=y0: np.maximum(rock(x, y, z), np.maximum(np.abs(x - x0 - T / 2), np.abs(y - y0 - T / 2)) - T / 2 - .5), rocky(rock, .42, .52, warm=.35, seed=3, size=(3.6, 3.6, 5.5)),
                (x0 - .8, x0 + T + .8, y0 - .8, y0 + T + .8, H[k].min() - 3.2, H[k].max() + 5), .15)
    hi = sculpt(c); low = hi['low'] * Sb; print('bowl', len(hi.data.polygons), '%.0fs' % (time.time() - t0), flush=True)
    cull(hi, lambda q, nn: (q[:, 2] * Sb + low < at(H, q[:, 0] * Sb, q[:, 1] * Sb) - .7))
    if prev:
        hi.scale = (Sb,) * 3; hi.location.z = low; preview([hi], [], prev, {'west': ((30, 0, 6), (-60, -5, -4)), 'south': ((10, 40, 8), (0, -60, -4)), 'top': ((0, -60, 150), (0, 0, -10))}); sys.exit()
    lo = bake([hi], [90000], 8192, 'VBowl')['VBowl']; lo.data = lo.data.copy(); lo.data.transform(Matrix.Translation((BASIN[0], -BASIN[1], 0)) @ Matrix.Translation((0, 0, low)) @ Matrix.Scale(Sb, 4)); lo.location = (0, 0, 0); lo.name = lo.data.name = 'VBowl'; crumbs(lo)
    col = lo.copy(); col.data = lo.data.copy(); bpy.context.collection.objects.link(col); cut(col, 6000); col.data.materials.clear(); col.name = col.data.name = 'VBowlCol'
    json.dump([[round(float(v), 1) if q > .06 else None for v, q in zip(a, b)] for a, b in zip(t, M)], open(os.path.join(HERE_, 'bowl_rock.json'), 'w'), separators=(',', ':'))
    only(lo, col); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'village_bowl.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('BOWL_OK %.0fs' % (time.time() - t0))
