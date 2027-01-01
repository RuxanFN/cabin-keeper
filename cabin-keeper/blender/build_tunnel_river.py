"""The little frozen river below the falls the cellar's tunnel comes out behind (Kevin, 2026-12-31: "make the waterfall make sense"): a pool at their foot, a
stream winding down through the woods, and a tarn in the hollow where it ends. It is laid into the yard's own ground (inn_yard.glb), so build it again when that changes.
  blender.exe -b --factory-startup --python build_tunnel_river.py
Writes godot/assets/models/tunnel_river.glb (`RiverIce`, drawn with the pond's ice; `RiverBanks`, the yard's snow) and godot/data/tunnel_river.json: where the yard's
snow is cut open under it, its middle line for the trees to keep off, and what stands along it."""
import bpy, json, math, os, random, struct
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); G = os.path.join(HERE, '..', '..', 'godot')
# the middle line (x, z), and half its width
LINE = ((-51.5, 4.7, 2.5), (-51.7, 6.4, 2.6), (-51.8, 7.6, 2.5), (-52.0, 9.0, 2.0), (-52.7, 11.0, 1.25), (-51.9, 13.2, 1.10), (-51.3, 15.0, 1.25), (-52.3, 17.0, 1.35), (-53.9, 18.9, 2.3), (-54.9, 21.0, 3.3), (-55.3, 23.0, 3.1), (-55.5, 24.9, 1.9), (-55.55, 25.9, .05))
STEP, BANK = .25, 1.75
ss = lambda v, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(v, float) - a) / (b - a), 0, 1))

def ground():   # the yard's terrain, its triangles
    b = open(os.path.join(G, 'assets', 'models', 'inn_yard.glb'), 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); t = {5126: 'f4', 5123: 'u2', 5125: 'u4'}[a['componentType']]; k = {'SCALAR': 1, 'VEC3': 3}[a['type']]
        return np.frombuffer(B, t, a['count'] * k, o).reshape(-1, k)
    T = next(x for x in j['nodes'] if x['name'] == 'Yard_terrain'); return np.concatenate([acc(p['attributes']['POSITION'])[acc(p['indices']).ravel()].reshape(-1, 3, 3) for p in j['meshes'][T['mesh']]['primitives']])
TRI = ground(); c = TRI.mean(1); TRI = TRI[(np.abs(c[:, 0] + 52) < 16) & (np.abs(c[:, 2] - 16) < 20)].astype(float)
def height(x, z):
    a, b, c = TRI[:, 0], TRI[:, 1], TRI[:, 2]; d = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2]); d = np.where(np.abs(d) < 1e-9, 1e-9, d)
    u = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / d; v = ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / d; w = 1 - u - v
    k = np.argmax(np.minimum(np.minimum(u, v), w)); return float(u[k] * a[k, 1] + v[k] * b[k, 1] + w[k] * c[k, 1])
def spline(P):   # Catmull-Rom, then even steps
    P = np.array(P, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(1, len(Q) - 2):
        for t in np.arange(0, 1, .02): out.append(.5 * (2 * Q[i] + (Q[i + 1] - Q[i - 1]) * t + (2 * Q[i - 1] - 5 * Q[i] + 4 * Q[i + 1] - Q[i + 2]) * t * t + (3 * Q[i] - Q[i - 1] - 3 * Q[i + 1] + Q[i + 2]) * t ** 3))
    return np.array(out + [P[-1]])
def even(P, step):
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P[:, :2], axis=0).T))]); S = np.linspace(0, s[-1], int(s[-1] / step) + 1); return np.stack([np.interp(S, s, P[:, i]) for i in range(P.shape[1])], 1)
M = even(spline(LINE), STEP); N = len(M); T = np.gradient(M[:, :2], axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; R = np.stack([-T[:, 1], T[:, 0]], 1)
# the shore wanders a little; the ice lies just under the snow beside it, level across, and never runs uphill
S = np.arange(N) * STEP; wob = lambda s, o: .16 * np.sin(s * 1.3 + o) + .09 * np.sin(s * 3.1 + 2 * o); wl, wr = (np.maximum(M[:, 2] + wob(S, o) * ss(M[:, 2], .1, 1), .04) for o in (0, 2))
lie = np.array([np.mean([height(m[0] + r[0] * u * m[2], m[1] + r[1] * u * m[2]) for u in (-.9, -.4, 0, .4, .9)]) for m, r in zip(M, R)]); k = np.exp(-(np.arange(-16, 17) * STEP / 1.8) ** 2); lie = np.convolve(np.pad(lie, 16, 'edge'), k / k.sum(), 'valid') - .07
lie = np.minimum(lie, 1.99); lie = np.minimum.accumulate(lie); lie = np.minimum(lie, np.convolve(np.pad(lie, 8, 'edge'), np.ones(17) / 17, 'valid') + .02)

def mesh(name, V, F, mat, smooth=True):
    me = bpy.data.meshes.new(name); me.from_pydata([(x, -z, y) for x, y, z in V], [], F); m = bpy.data.materials.get(mat) or bpy.data.materials.new(mat); me.materials.append(m); me.polygons.foreach_set('use_smooth', [smooth] * len(me.polygons)); me.update()
    import bmesh; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); up = sum(f.normal.z * f.calc_area() for f in bm.faces)
    if up < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o
bpy.ops.wm.read_factory_settings(use_empty=True)
# ---- the ice, under the banks' edge on both sides
A = np.linspace(-1, 1, 9); V, F = [], []
for i in range(N):
    for u in A: w = (wl[i] if u < 0 else wr[i]) + .30; V.append((M[i, 0] + R[i, 0] * u * w, lie[i], M[i, 1] + R[i, 1] * u * w))
for i in range(N - 1):
    for j in range(8): q = i * 9 + j; F.append((q, q + 1, q + 10, q + 9))
mesh('RiverIce', V, F, 'CreekIce')
# ---- its shore, all the way round from one side of the falls to the other, and the banks along it: a soft lip of snow over the ice, a back that runs out into the yard's
left = np.stack([M[:, 0] - R[:, 0] * wl, M[:, 1] - R[:, 1] * wl, lie], 1); right = np.stack([M[:, 0] + R[:, 0] * wr, M[:, 1] + R[:, 1] * wr, lie], 1); E = even(np.vstack([left, right[::-1]]), .22)
for _ in range(6): E[1:-1] = .25 * E[:-2] + .5 * E[1:-1] + .25 * E[2:]
n = len(E); t = np.gradient(E[:, :2], axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; out = np.stack([t[:, 1], -t[:, 0]], 1)
mid = M[np.argmin([(M[:, 0] - E[n // 3, 0]) ** 2 + (M[:, 1] - E[n // 3, 1]) ** 2], axis=1)[0], :2]
if (out[n // 3] @ (E[n // 3, :2] - mid)) < 0: out = -out
L = np.arange(n) * .22; fat = .24 + .10 * np.sin(L * .9) + .07 * np.sin(L * 2.3 + 1) + .04 * np.sin(L * 5.1)
# where you come out from behind the falls the snow lies trodden low: the shore on the yard's side, up to z 9
low = (E[:, 0] > -51.0) * (1 - ss(E[:, 1], 8.2, 10.2)); fat = fat * (1 - low) + .02 * low
U = np.array([-.30, -.14, -.03, .08, .22, .42, .68, 1.0, 1.35, BANK]); V, F = [], []
for i in range(n):
    for u in U:
        x, z = E[i, 0] + out[i, 0] * u, E[i, 1] + out[i, 1] * u; g = height(x, z); k = float(ss(u, .1, 1.3)); base = (E[i, 2] + .03) * (1 - k) + g * k
        V.append((x, base + fat[i] * float(ss(u, -.16, .32) * (1 - ss(u, .45, BANK))) - .07 * float(1 - ss(u, -.30, -.10)) - .05 * float(ss(u, 1.35, BANK)), z))
m = len(U)
for i in range(n - 1):
    for j in range(m - 1): q = i * m + j; F.append((q, q + 1, q + m + 1, q + m))
mesh('RiverBanks', V, F, 'OutSnow')
bpy.ops.export_scene.gltf(filepath=os.path.join(G, 'assets', 'models', 'tunnel_river.glb'), export_format='GLB', export_yup=True, export_apply=True)
# ---- the yard's snow goes wherever the ice would lie under it: rows of it, a little wider than the shore and never past the banks
off = lambda x, z: np.min(np.hypot(M[:, 0] - x, M[:, 1] - z) - M[:, 2]); cuts = []; Z = .7
for z in np.arange(5.9, M[:, 1].max() + 1, Z):
    X = np.arange(-61, -46, .1); hit = X[[min(off(x, z), off(x, z + Z)) < .22 for x in X]]
    if len(hit): cuts.append([round(float(v), 2) for v in (hit[0], z, hit[-1] - hit[0], Z)])
# ---- stones frozen in, and reeds along the slow water
Q = random.Random(4); things = []
def stand(kind, x, z, y, k): things.append([kind, round(x, 2), round(y, 3), round(z, 2), round(Q.uniform(0, 6.28), 2), round(k, 2)])
HEAPS = ((3.3, -.9, 4), (5.6, .9, 3), (6.9, -.55, 2), (8.6, .95, 4), (9.8, -.9, 3), (11.4, .45, 1), (12.3, -1.0, 4), (16.9, -.97, 3), (18.6, 1.0, 4))   # a few together, never two alike
for s, u, kind, k in [(s + Q.uniform(-.5, .5) * (q > 0), u * Q.uniform(.86, 1.12), 'Pond_stone%d' % (1 + (q + int(s)) % 3), (1.55, 1.0, .75, .55)[q] * Q.uniform(.85, 1.1)) for s, u, n_ in HEAPS for q in range(n_)]:
    i = int(s / STEP); w = wl[i] if u < 0 else wr[i]; stand(kind, M[i, 0] + R[i, 0] * u * w, M[i, 1] + R[i, 1] * u * w, lie[i] + .03, k)
for i in range(0, n, 1):
    if E[i, 1] > 15.5 and Q.random() < .34 and math.sin(L[i] * .55) > -.1: o = Q.uniform(-.10, .25); stand('Pond_reeds' + Q.choice('AAB'), E[i, 0] + out[i, 0] * o, E[i, 1] + out[i, 1] * o, E[i, 2] + .03 + max(o, 0) * .5, Q.uniform(.85, 1.35))
json.dump({'about': 'The frozen river below the falls. Written by cabin-keeper/blender/build_tunnel_river.py.', 'cuts': cuts, 'line': [[round(float(v), 2) for v in M[i]] for i in range(0, N, 4)], 'things': things}, open(os.path.join(G, 'data', 'tunnel_river.json'), 'w'), separators=(',', ':'))
print('RIVER %.1f m, from %.2f down to %.2f m, %d cuts, %d things' % (S[-1], lie[0], lie[-1], len(cuts), len(things)))
