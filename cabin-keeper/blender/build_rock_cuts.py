"""
The rock cuts beside the mountain road, hewn like the fishing village's cliffs (Kevin, 2027-01-02: dark smooth walls with snow worms on them). Takes the walls
build_road.py made (Road_rockcut, which stays as what you bump into) and breaks their faces flat with hew.py; snow lies on whatever faces up.
    python blender/build_rock_cuts.py     (plain Python, half a minute; again after build_road.py)
Writes godot/assets/models/rock_cuts.glb: Cut_<n> (vertex colour: RGB the rock, A snow) and CutCap, the snow over their tops (Road_cutsnow without its strips).
"""
import json, os, struct
import numpy as np
from hew import hew, band, blur, look, ss
M = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/models/'); CUTS = [(46.0, 101.0), (170.0, 188.0), (318.0, 338.0), (462.0, 478.0)]; NZ, STEP = 27, .09   # build_road.py's
def mesh(name):
    d = open(M + 'mountain_road.glb', 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); B = d[28 + n:]; nd = next(x for x in j['nodes'] if x['name'] == name); p = j['meshes'][nd['mesh']]['primitives'][0]
    def acc(i): a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5126: '<f4', 5125: '<u4', 5123: '<u2'}[a['componentType']]; c = 3 if a['type'] == 'VEC3' else 1; return np.frombuffer(B, t, a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
    return acc(p['attributes']['POSITION']).astype(float) + nd.get('translation', [0, 0, 0]), acc(p['indices']).reshape(-1, 3).astype(int)
def normals(P):   # of a grid of points [along, up, 3]
    n = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); return n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
def soft(a, k):   # smooth a grid of vectors
    for _ in range(k): p = np.pad(a, ((1, 1), (1, 1), (0, 0)), 'edge'); a = (p[1:-1, 1:-1] * 2 + p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 6
    return a
def resample(P, axis, step):   # even steps along the grid's own lines
    P = np.moveaxis(P, axis, 0); L = np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1); s = np.concatenate([[0], np.cumsum(L)]); t = np.linspace(0, s[-1], int(s[-1] / step) + 2); i = np.clip(np.searchsorted(s, t, 'right') - 1, 0, len(s) - 2); f = ((t - s[i]) / np.maximum(s[i + 1] - s[i], 1e-9))[:, None, None]
    return np.moveaxis(P[i] * (1 - f) + P[i + 1] * f, 0, axis), t
def lin(h): c = np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255]) / 255; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
out = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'accessors': [], 'bufferViews': [], 'buffers': [{}]}; blob = b''
def add(name, P, N, T, C=None):
    global blob; at = {}
    for k, a, kind in (('POSITION', P.astype('<f4'), 'VEC3'), ('NORMAL', N.astype('<f4'), 'VEC3'), *((('COLOR_0', C.astype('<f4'), 'VEC4'),) if C is not None else ()), ('i', T.astype('<u4').ravel(), 'SCALAR')):
        out['bufferViews'].append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': a.nbytes}); blob += a.tobytes(); ac = {'bufferView': len(out['bufferViews']) - 1, 'componentType': 5125 if k == 'i' else 5126, 'count': len(a), 'type': kind}; at[k] = len(out['accessors'])
        if k == 'POSITION': ac['min'], ac['max'] = a.min(0).tolist(), a.max(0).tolist()
        out['accessors'].append(ac)
    i = at.pop('i'); out['meshes'].append({'name': name, 'primitives': [{'attributes': at, 'indices': i}]}); out['scenes'][0]['nodes'].append(len(out['nodes'])); out['nodes'].append({'name': name, 'mesh': len(out['meshes']) - 1})

V, F = mesh('Road_rockcut'); W, G = mesh('Road_cutsnow'); cols = [len(np.arange(a - 3.4, b + 3.41, .3)) for a, b in CUTS]
assert len(V) == sum(cols) * NZ, 'build_road.py makes other cuts now: its CUTS or NZ changed'
turn = np.sign((np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) * normals(V[:cols[0] * NZ].reshape(cols[0], NZ, 3))[cols[0] // 2, NZ // 2]).sum(1)[:cols[0] * 40].mean())   # which way their faces look
v0 = 0; piece = np.arange(len(W)); cap = np.zeros(len(W), bool)
while True:   # the snow's pieces: the ledges' strips are narrow, the cap over the top runs metres back
    was = piece.copy(); m = piece[G].min(1); [np.minimum.at(piece, G[:, i], m) for i in range(3)]; piece = piece[piece]
    if (piece == was).all(): break
for r in np.unique(piece): i = np.nonzero(piece == r)[0]; cap[i] = len(i) > 6 and np.linalg.norm(W[i[5]] - W[i[0]]) > 1.5
for k, c in enumerate(cols):
    P = V[v0:v0 + c * NZ].reshape(c, NZ, 3); v0 += c * NZ
    P, u = resample(P, 0, STEP); P, z = resample(P, 1, STEP); out_ = soft(normals(soft(P, 30)), 30); out_ /= np.linalg.norm(out_, axis=-1, keepdims=True); out_ *= turn; sh = (len(z), len(u)); rng = np.random.default_rng(40 + k); bd = lambda s, x=1, y=1: band(sh, STEP, s, rng, x, y)
    H = .30 * bd(3.4, 1.3, .8) + .22 * bd(1.7) + .06 * bd(.8); num = 0
    for r, per, tilt, deep, q in ((1.35, 4.0, .14, .14, .5), (.62, 1.6, .13, .035, .35), (.30, .6, .11, .012, .2)): H, n = hew(H, STEP, r, int(u[-1] * z[-1] / r ** 2 * per), tilt, deep, k * 10 + int(r * 10), steep=.9); num = num + q * n
    H = np.minimum(H - np.percentile(H, 88), .22)   # hardly ever past the wall you bump into
    low = ss(blur(H, .25, STEP) - H, .02, .18); Z, U = np.meshgrid(z, u, indexing='ij'); H = H * ss(U, .2, 1.6) * ss(u[-1] - U, .2, 1.6) * ss(z[-1] - Z, 0, .45)   # as it was at its ends and under the cap
    D = soft(P, 2) + out_ * H.T[..., None]; N = normals(D) * turn; up = soft(normals(soft(D, 2)) * turn, 2)[..., 1]
    tone = num.T[..., None]; col = lin(0x6E7079) * (1 - ss(tone, 0, 1) * .55) + lin(0x9A9CA6) * ss(-tone, 0, 1) * .45; col = col * (1 - .5 * low.T[..., None]); snow = ss(up + .05 * bd(.5).T, .26, .42)
    a, b = D.shape[:2]; i = np.arange(a * b).reshape(a, b); q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); T = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    fl = (np.cross(D.reshape(-1, 3)[T[:, 1]] - D.reshape(-1, 3)[T[:, 0]], D.reshape(-1, 3)[T[:, 2]] - D.reshape(-1, 3)[T[:, 0]]) * N.reshape(-1, 3)[T[:, 0]]).sum(1).mean(); T = T if fl > 0 else T[:, ::-1]
    add('Cut_%d' % k, D.reshape(-1, 3), N.reshape(-1, 3), T, np.concatenate([col, snow[..., None]], -1).reshape(-1, 4)); print('cut', k, '%.0f x %.1f m' % (u[-1], z[-1]), len(T), 'triangles, furthest out %.2f m' % H.max(), 'snow %.0f%%' % (100 * (snow > .5).mean()))
T = G[cap[G].all(1)]; used = np.unique(T); T = np.searchsorted(used, T); P = W[used]; n = np.zeros(P.shape); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); [np.add.at(n, T[:, i], f) for i in range(3)]; add('CutCap', P, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), T)
out['buffers'][0]['byteLength'] = len(blob); js = json.dumps(out).encode(); js += b' ' * (-len(js) % 4); open(M + 'rock_cuts.glb', 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(blob), 0x004E4942) + blob); print('ROCK_CUTS_OK')
