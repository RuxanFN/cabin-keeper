"""Finds the snow painted into the clay models (cabin-keeper/blender/clay_kit.py bakes a whole building onto one map) and saves its
ground drifts (not the roofs) as assets/models/clay_snow.glb, one mesh per clay model (named after its file), so SnowTrails can lay them
into the ground map and they dent like the rest. The snow is told by its colour, with the same numbers as `clay_snow` in shaders/snow_core.gdshaderinc.
Run from godot/ after a clay model changes:  python tools/bake_clay_snow.py [--report]"""
import glob, io, json, os, struct, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def is_snow(rgb, cliff):   # clay_snow() and cliff_snow() in shaders/snow_core.gdshaderinc: keep them alike
    b = np.maximum(rgb[..., 2], 1e-4)
    r, g = rgb[..., 0] / b, rgb[..., 1] / b
    if cliff: return step(.62, .67, r) * step(.74, .78, g) * step(.26, .4, b)
    return step(.74, .78, r) * (1 - step(.945, .98, r)) * step(.85, .87, g) * step(.54, .66, b)


def load(path):
    raw = open(path, 'rb').read()
    n = struct.unpack_from('<I', raw, 12)[0]
    return json.loads(raw[20:20 + n]), raw[28 + n:]


def accessor(j, blob, i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
    w = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; t = np.dtype(TYPES[a['componentType']])
    at = v.get('byteOffset', 0) + a.get('byteOffset', 0); stride = v.get('byteStride', t.itemsize * w)
    b = np.frombuffer(blob, np.uint8, count=stride * (a['count'] - 1) + t.itemsize * w, offset=at)
    return np.lib.stride_tricks.as_strided(b, (a['count'], t.itemsize * w), (stride, 1)).copy().view(t).reshape(-1, w)


def matrix(n):
    if 'matrix' in n: return np.array(n['matrix']).reshape(4, 4).T
    x, y, z, w = n.get('rotation', (0, 0, 0, 1)); m = np.eye(4)
    m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(n.get('scale', (1, 1, 1)))
    m[:3, 3] = n.get('translation', (0, 0, 0)); return m


def snow_of(path, cliff, only=None):
    """(vertices, triangles) of the snow of one clay model, in its own space, and its area facing up and sideways."""
    j, blob = load(path); maps = {}; V, T, count = [], [], 0; up = side = 0.0
    world = {}
    def walk(i, m):
        world[i] = m @ matrix(j['nodes'][i])
        for c in j['nodes'][i].get('children', []): walk(c, world[i])
    for r in j['scenes'][j.get('scene', 0)]['nodes']: walk(r, np.eye(4))
    for i, m in world.items():
        n = j['nodes'][i]
        if 'mesh' not in n or 'col' in n['name'].rsplit('-', 1)[-1] or (n['name'] != only if only else n['name'] == 'VRiver'): continue   # (the rivers' banks: bake_river_snow.py)
        for p in j['meshes'][n['mesh']]['primitives']:
            mat = j['materials'][p['material']] if 'material' in p else {'name': ''}
            tex = mat.get('pbrMetallicRoughness', {}).get('baseColorTexture')
            if not mat['name'].endswith('Clay') or tex is None: continue
            t = j['textures'][tex['index']]; src = t.get('source', t.get('extensions', {}).get('EXT_texture_webp', {}).get('source'))
            if src not in maps:
                v = j['bufferViews'][j['images'][src]['bufferView']]
                im = Image.open(io.BytesIO(blob[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])).convert('RGB').resize((2048, 2048), Image.BOX)
                c = np.asarray(im, np.float32) / 255; maps[src] = is_snow(np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4), cliff) > .5
            pos = accessor(j, blob, p['attributes']['POSITION']); uv = accessor(j, blob, p['attributes']['TEXCOORD_0']); tri = accessor(j, blob, p['indices']).reshape(-1, 3).astype(np.int64)
            pos = pos @ m[:3, :3].T + m[:3, 3]
            hits = np.zeros(len(tri))
            for w in ((1 / 3,) * 3, (.7, .15, .15), (.15, .7, .15), (.15, .15, .7)):
                q = sum(uv[tri[:, k]] * w[k] for k in range(3)) % 1
                hits += maps[src][(q[:, 1] * 2047).astype(int), (q[:, 0] * 2047).astype(int)]
            keep = tri[hits >= 2]
            fn = np.cross(pos[keep[:, 1]] - pos[keep[:, 0]], pos[keep[:, 2]] - pos[keep[:, 0]]) / 2; area = np.linalg.norm(fn, axis=1); ny = fn[:, 1] / np.maximum(area, 1e-9)
            up += area[ny > .5].sum(); side += area[np.abs(ny) <= .5].sum()
            used, inv = np.unique(keep, return_inverse=True); V.append(pos[used]); T.append(inv.reshape(-1, 3) + count); count += len(used)
    return (np.concatenate(V).astype(np.float32), np.concatenate(T).astype(np.uint32), up, side) if count else (None, None, up, side)


def on_ground(v, t):
    """The triangles of the pieces of snow that start at the ground and stay low: a drift, a bank, a skirt round a post, not a roof, a sill or a snowman."""
    same = np.unique(np.round(v, 3), axis=0, return_inverse=True)[1].reshape(-1)[t]; root = np.arange(same.max() + 1)
    while True:
        low = root[same].min(axis=1); new = root.copy()
        for k in range(3): np.minimum.at(new, same[:, k], low)
        new = new[new]
        if (new == root).all(): break
        root = new
    piece = root[same[:, 0]]; y = v[t][:, :, 1]; lo = np.full(len(root), np.inf); hi = -lo
    np.minimum.at(lo, piece, y.min(axis=1)); np.maximum.at(hi, piece, y.max(axis=1))
    used, inv = np.unique(t[(lo[piece] < .15) & (hi[piece] < .65)], return_inverse=True)
    return v[used], inv.reshape(-1, 3).astype(np.uint32)


def on_cliff(path, v, t):
    """The snow you can walk on of a cliff model. What you stand on is its coarser <name>Col mesh, up to half a metre off what you see, so the
    snow's top is lifted to that: a foot over it would be on no snow."""
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); t = t[fn[:, 1] > .6 * np.linalg.norm(fn, axis=1)]
    used, inv = np.unique(t, return_inverse=True); v, t = v[used].copy(), inv.reshape(-1, 3).astype(np.uint32)
    j, blob = load(path)
    for n in j['nodes']:
        if not n.get('name', '').endswith('Col'): continue
        p = j['meshes'][n['mesh']]['primitives'][0]; m = matrix(n)
        c = accessor(j, blob, p['attributes']['POSITION']) @ m[:3, :3].T + m[:3, 3]; seen = v[:, 1].copy()
        for a, b, d in c[accessor(j, blob, p['indices']).reshape(-1, 3).astype(np.int64)]:
            den = (b[2] - d[2]) * (a[0] - d[0]) + (d[0] - b[0]) * (a[2] - d[2])
            if abs(den) < 1e-9: continue
            i = np.nonzero((v[:, 0] >= min(a[0], b[0], d[0])) & (v[:, 0] <= max(a[0], b[0], d[0])) & (v[:, 2] >= min(a[2], b[2], d[2])) & (v[:, 2] <= max(a[2], b[2], d[2])))[0]
            x, z = v[i, 0] - d[0], v[i, 2] - d[2]
            w1 = ((b[2] - d[2]) * x + (d[0] - b[0]) * z) / den; w2 = ((d[2] - a[2]) * x + (a[0] - d[0]) * z) / den
            h = w1 * a[1] + w2 * b[1] + (1 - w1 - w2) * d[1]; ok = (w1 >= 0) & (w2 >= 0) & (w1 + w2 <= 1) & (h - seen[i] < .6)
            v[i[ok], 1] = np.maximum(v[i[ok], 1], h[ok])
    return v, t


def main():
    out = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'accessors': [], 'bufferViews': [], 'buffers': [{}]}; blob = b''
    cliffs = [os.path.join(HERE, 'assets/models', n) for n in ('village_bowl.glb', 'village_cliffs.glb')]
    for path in sorted(glob.glob(os.path.join(HERE, 'assets/models/clay_*.glb'))) + cliffs:
        name = os.path.basename(path)[:-4]
        if name.endswith('_in') or name in ('clay_furniture', 'clay_cabin', 'clay_village', 'clay_snow'): continue
        v, t, up, side = snow_of(path, path in cliffs)
        if '--report' in sys.argv: print(f'{name:20s} up {up:7.1f} m2  side {side:7.1f} m2  tris {0 if t is None else len(t)}')
        if v is None: continue
        v, t = on_cliff(path, v, t) if path in cliffs or name == 'clay_river' else on_ground(v, t)   # (the river's: on its ice, its rocks and the pond; the banks' is under river_snow.glb)
        if not len(t): continue
        k = len(out['nodes']); out['scenes'][0]['nodes'].append(k); out['nodes'].append({'name': name, 'mesh': k})
        for a, kind, comp in ((v, 'VEC3', 5126), (t.ravel(), 'SCALAR', 5125)):
            out['bufferViews'].append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': a.nbytes}); blob += a.tobytes()
            acc = {'bufferView': len(out['bufferViews']) - 1, 'componentType': comp, 'count': len(a), 'type': kind}
            if kind == 'VEC3': acc['min'], acc['max'] = v.min(0).tolist(), v.max(0).tolist()
            out['accessors'].append(acc)
        out['meshes'].append({'name': name, 'primitives': [{'attributes': {'POSITION': 2 * k}, 'indices': 2 * k + 1}]})
    out['buffers'][0]['byteLength'] = len(blob); js = json.dumps(out).encode(); js += b' ' * (-len(js) % 4)
    with open(os.path.join(HERE, 'assets/models/clay_snow.glb'), 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(blob), 0x004E4942) + blob)
    print('clay_snow.glb: %d models, %.1f MB' % (len(out['nodes']), len(blob) / 1e6))


if __name__ == '__main__': main()
