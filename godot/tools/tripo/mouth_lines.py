"""Where each painted smile's upper edge runs on the face, read off the texture: data/tripo_mouths.gd, which TripoSkin._mouth_cut cuts along.
Run after find_faces.py or a rebuilt body, in godot/: python tools/tripo/mouth_lines.py"""
import json, re, struct
import numpy as np
from PIL import Image

R = 'assets/models/tripo/'
FACES = {m[1]: tuple(map(float, m.groups()[1:])) for m in re.finditer(r'"(\w+)": \{"eyes": .*?"mouth": \[([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+)\]', open('data/tripo_faces.gd', encoding='utf8').read())}


def load(key):   # positions, uvs and triangles of each skinned surface
    b = open(R + key + '.glb', 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    J, B = json.loads(b[20:20 + n]), b[28 + n:]

    def acc(i):
        a = J['accessors'][i]
        v = J['bufferViews'][a['bufferView']]
        c, t = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']], {5126: 'f4', 5123: 'u2', 5125: 'u4'}[a['componentType']]
        at, step = v.get('byteOffset', 0) + a.get('byteOffset', 0), v.get('byteStride', 0) or np.dtype(t).itemsize * c
        return np.ndarray((a['count'], c), t, B, at, (step, np.dtype(t).itemsize))
    return [(acc(p['attributes']['POSITION']), acc(p['attributes']['TEXCOORD_0']), acc(p['indices']).reshape(-1, 3))
            for m in J['meshes'] for p in m['primitives'] if 'JOINTS_0' in p['attributes']]


def line(key):   # [height at the middle, how much more at the corners], or None
    mx, my, mw, mh = FACES[key]
    hw, y0, rows = mw / 2, my - mh / 2 - .02, int((mh + .03) / .001)
    im = np.asarray(Image.open(R + key + '_BodyTex.webp').convert('L')).astype(float) / 255
    S = []
    for P, U, T in load(key):
        q = P[T].mean(1)
        for t in T[(abs(q[:, 0] - mx) < hw + .012) & (abs(q[:, 1] - my) < mh / 2 + .03) & (q[:, 2] > 0)]:
            p, u = P[t], U[t]
            n = int(np.clip(np.ceil(np.linalg.norm(p - np.roll(p, 1, 0), axis=1).max() / .0008), 1, 24))
            w = np.array([(1 - (i + j) / n, i / n, j / n) for i in range(n + 1) for j in range(n + 1 - i)])
            uv = (w @ u * im.shape[::-1]).astype(int)
            S.append(np.c_[w @ p, im[uv[:, 1].clip(0, im.shape[0] - 1), uv[:, 0].clip(0, im.shape[1] - 1)]])
    if not S:
        return None
    S = np.concatenate(S)
    near = (abs(S[:, 0] - mx) < hw) & (abs(S[:, 1] - my) < mh / 2 + .004)
    S = S[S[:, 2] > np.median(S[near, 2]) - .04]
    col, row = np.round((S[:, 0] - mx) / hw * 8).astype(int), np.floor((S[:, 1] - y0) / .001).astype(int)
    G = np.full((rows, 15), np.nan)
    for c in range(15):
        for r in range(rows):
            m = (col == c - 7) & (row == r)
            if m.any():
                G[r, c] = S[m, 3].mean()
    dark = (np.nanmedian(G) + np.nanpercentile(G, 4)) / 2
    us, ys = [], []
    for c in range(15):   # up from the chin: into the paint, and out of it again
        r = next((r for r in range(16, rows) if G[r, c] < dark), None)
        if r is not None:
            while r + 1 < rows and not G[r + 1, c] >= dark:
                r += 1
            us.append(((c - 7) / 8) ** 2), ys.append(y0 + (r + 1) * .001)
    if len(us) < 6:
        return None
    us, ys = np.array(us), np.array(ys)
    for _ in range(3):   # a pipe or a moustache at one end of it is no smile
        A = np.c_[np.ones(len(us)), us]
        a, b = np.linalg.lstsq(A, ys, rcond=None)[0]
        off = abs(A @ (a, b) - ys)
        keep = off <= max(.0015, np.sort(off)[int(len(off) * .7)])
        us, ys = us[keep], ys[keep]
    return (a + .0005, b) if abs(a - my) < mh * .6 and -.1 * mh < b < 1.1 * mh else None


if __name__ == '__main__':
    out = []
    for k in FACES:
        got = line(k)
        if got is None:
            print(k, 'not found: the cut goes by the smile\'s box')
        else:
            out.append('\t"%s": [%.4f, %.4f],\n' % (k, *got))
    with open('data/tripo_mouths.gd', 'w', encoding='utf8', newline='\n') as f:
        f.write('## The upper edge of each painted smile, person space: [y at the middle, how much higher at the corners]. Made by tools/tripo/mouth_lines.py.\nconst TOP := {\n' + ''.join(out) + '}\n')
    print(len(out), 'of', len(FACES))
