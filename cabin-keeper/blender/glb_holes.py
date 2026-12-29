"""
Takes things out of a merged model and moves others along: the triangles of <node> that lie wholly inside a box go, everything else in the .glb stays as it is.
The grocery's shelves are one mesh; the flour sack and the oats box you buy (godot/scripts/shop_basket.gd) stand in the gaps this leaves.
Run it again after build_grocery_inside.py (that build fills the shelves). Running it twice does nothing more.

  python glb_holes.py            (writes godot/assets/models/clay_grocery_in.glb)
"""
import json, os, struct
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
FILE = os.path.join(HERE, '..', '..', 'godot', 'assets', 'models', 'clay_grocery_in.glb')
# the middle of each one's foot in the model's own space (build_grocery_inside.PLACED, y and z swapped for the game) and half its size
HOLES = {'flour': ((-1.132, 1.51, -2.411), (.062, .24, .078)), 'oats': ((-1.135, 1.51, -3.229), (.062, .22, .069))}
# the till and the roll of brown paper change places and the scale goes to the left, so Walt rings you up where he bags and you see him do it (ring_up.gd): the box each stands in, and how far along it goes
MOVES = {'register': ((2.10, 1.335, -5.48), (2.72, 1.96, -4.95), -1.15), 'paper': ((.84, 1.335, -5.40), (1.60, 1.70, -5.06), 1.19), 'scale': ((.10, 1.335, -5.42), (.50, 1.80, -5.02), -.69)}
def pieces(J, n):   # which connected piece each of n points is in, from the triangles J
    lab = np.arange(n)
    while True:
        new = lab.copy(); np.minimum.at(new, J.ravel(), np.repeat(lab[J].min(1), 3)); new = new[new]
        if (new == lab).all(): return lab
        lab = new
def cut(path, node):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); o = 20 + n + 8; blob = bytearray(b[o:]); gone = {}
    def view(i, kinds={5126: '<f4', 5125: '<u4', 5123: '<u2'}):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; at = v.get('byteOffset', 0) + a.get('byteOffset', 0); w = {'SCALAR': 1, 'VEC3': 3}[a['type']]; assert 'byteStride' not in v
        return np.frombuffer(blob, kinds[a['componentType']], a['count'] * w, at).reshape(a['count'], w)
    mesh = j['meshes'][next(q for q in j['nodes'] if q['name'] == node)['mesh']]
    for p in mesh['primitives']:
        P, I = view(p['attributes']['POSITION']), view(p['indices']).reshape(-1, 3); keep = np.ones(len(I), bool)
        for k, (c, h) in HOLES.items():
            q = P - np.array(c); inside = (np.abs(q[:, 0]) < h[0]) & (np.abs(q[:, 2]) < h[2]) & (q[:, 1] > -.004) & (q[:, 1] < h[1]); t = inside[I].all(1); keep &= ~t; gone[k] = gone.get(k, 0) + int(t.sum())
        a = j['accessors'][p['indices']]; new = I[keep].astype(I.dtype).tobytes(); at = j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0); blob[at:at + len(new)] = new; a['count'] = int(keep.sum()) * 3
    if not j['asset'].get('extras', {}).get('moved'):
        for p in mesh['primitives']:
            P, I = view(p['attributes']['POSITION']), view(p['indices']).reshape(-1, 3); to = np.zeros(len(P)); u, same = np.unique(P.round(4), axis=0, return_inverse=True); J = same.ravel()[I]
            part = pieces(J, len(u))[same.ravel()]   # whole pieces only: the bell beside the paper stays
            for k, (lo, hi, dx) in MOVES.items():
                near = np.unique(part[((P > lo) & (P < hi)).all(1)])
                for c in near:
                    m = part == c
                    if ((P[m] > lo) & (P[m] < hi)).all(): to[m] = dx; gone[k] = gone.get(k, 0) + int(m[I[:, 0]].sum())
            P[:, 0] += to
        j['asset'].setdefault('extras', {})['moved'] = True
    js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
    if any(gone.values()): open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(blob)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(blob), b'BIN\0') + bytes(blob))
    return gone
if __name__ == '__main__': print('HOLES', cut(FILE, 'NoColGroceryIn'))
