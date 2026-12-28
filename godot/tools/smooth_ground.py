"""Smooths the light over the ground's snow: Blender split its normals at every crease over its smoothing angle, and the hillside showed its triangles.
Every corner gets the average of the faces round its place (by angle), across meshes too, so no seam shows. Positions stay: no collider changes.
Run after build_road.py or a town build: python godot/tools/smooth_ground.py (safe to run twice). Needs numpy."""
import json, os, re, struct
import numpy as np

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'models')
WHAT = {'mountain_road.glb': r'Road_(terrain|spurberm|berm|lane|laneberm)|Look_(lanesnow|drivejoin|gallerysnow|towertrail|runbanks)',
        'town_ground.glb': r'.*'}
SNOW = {'HillSnow', 'RoadSnow', 'Snow', 'TrailSnow', 'DriveSnow'}
TYPES = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}

def smooth(name, rx):
    path = os.path.join(HERE, name)
    if not os.path.exists(path): return print(name, 'not here')
    b = bytearray(open(path, 'rb').read()); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 28 + n
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; k = {'SCALAR': 1, 'VEC3': 3}[a['type']]; assert 'byteStride' not in v
        return np.frombuffer(b, TYPES[a['componentType']], a['count'] * k, base + v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    parts = []
    for nd in j['nodes']:
        if 'mesh' not in nd or 'rotation' in nd or 'scale' in nd: continue
        for p in j['meshes'][nd['mesh']]['primitives']:
            mat = j['materials'][p['material']]['name'] if 'material' in p else ''
            if re.match(rx, nd['name']) and mat in SNOW: parts.append((nd['name'], acc(p['attributes']['POSITION']) + np.array(nd.get('translation', (0, 0, 0))), acc(p['attributes']['NORMAL']), acc(p['indices']).reshape(-1, 3)))
    if not parts: return print(name, 'nothing to smooth')
    P = np.concatenate([q[1] for q in parts]); off = np.cumsum([0] + [len(q[1]) for q in parts]); F = np.concatenate([q[3].astype(np.int64) + o for q, o in zip(parts, off)])
    _, at = np.unique(np.round(P, 3), axis=0, return_inverse=True); at = at.ravel(); S = np.zeros((at.max() + 1, 3)); T = P[F]; fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    for k in range(3):
        u, v = T[:, (k + 1) % 3] - T[:, k], T[:, (k + 2) % 3] - T[:, k]; c = (u * v).sum(1) / np.maximum(np.linalg.norm(u, axis=1) * np.linalg.norm(v, axis=1), 1e-12); np.add.at(S, at[F[:, k]], fn * np.arccos(np.clip(c, -1, 1))[:, None])
    ln = np.linalg.norm(S, axis=1, keepdims=True); new = np.where(ln > 1e-6, S / np.maximum(ln, 1e-6), 0)[at]; moved = 0
    for q, o in zip(parts, off):
        m = new[o:o + len(q[1])]; ok = np.linalg.norm(m, axis=1) > .5; moved += (ok & ((m * q[2]).sum(1) < .999)).sum(); q[2][ok] = m[ok]
    open(path, 'wb').write(b); print(f'{name}: {len(parts)} meshes, {moved} of {len(P)} corners turned')

for k, rx in WHAT.items(): smooth(k, rx)
