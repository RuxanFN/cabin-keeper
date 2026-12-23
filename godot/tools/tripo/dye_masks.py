# What the wardrobe (scripts/wardrobe.gd) can dye on each keeper, from the built model: <key>_dye_<coat|hat|mitts>.png in the body
# texture's own space. Alpha 0: not this garment. Otherwise how the cloth is shaded there against its plain colour: black that
# strong over the new dye, or white where it is lighter. Run after conv.sh: python dye_masks.py [key ...]
import json, os, struct, sys
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/models/tripo/')
GREEN, RED, WOOL, INK, HIDE, DYE = 0x3E6B4A, 0xC0392B, 0x9E3A2E, 0x4B4A4C, 0x7A4A2A, 0x3A5276   # keeper_kit.py and the two sculpts
OWN = {'granddaughter': (GREEN, RED, RED), 'grandson': (WOOL, INK, HIDE)}   # coat, own hat, mittens
RES = 1024
LUM = np.array((.299, .587, .114))
col = lambda h: np.array([h >> 16, h >> 8 & 255, h & 255], float)

def places(key):   # where every texel is on the model at rest (x across, y up, metres), nan off it
    b = open(D + key + '.glb', 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); raw = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; w = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
        t = {5126: '<f4', 5125: '<u4', 5123: '<u2'}[a['componentType']]
        return np.frombuffer(raw, t, a['count'] * w, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, w)
    out = np.full((RES, RES, 3), np.nan)
    for p in (p for m in j['meshes'] for p in m['primitives']):
        P, U, I = acc(p['attributes']['POSITION']), acc(p['attributes']['TEXCOORD_0']) * RES - .5, acc(p['indices']).reshape(-1, 3)
        for t in I:
            a, b_, c = U[t]; lo = np.maximum(np.floor(U[t].min(0)) - 1, 0).astype(int); hi = np.minimum(np.ceil(U[t].max(0)) + 2, RES).astype(int)
            d = (b_[0] - a[0]) * (c[1] - a[1]) - (b_[1] - a[1]) * (c[0] - a[0])
            if abs(d) < 1e-9 or (hi <= lo).any(): continue
            x, y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
            u = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / d; v = ((b_[0] - a[0]) * (y - a[1]) - (b_[1] - a[1]) * (x - a[0])) / d
            m = 1.2 / max(np.sqrt(abs(d)), 1.2)   # a texel over the edge as well: the island's own bleed
            ok = (u > -m) & (v > -m) & (u + v < 1 + m)
            q = P[t[0]] + u[..., None] * (P[t[1]] - P[t[0]]) + v[..., None] * (P[t[2]] - P[t[0]])
            s = out[lo[1]:hi[1], lo[0]:hi[0]]; new = ok & np.isnan(s[..., 0]); s[new] = q[new]
    return out

REST = [0xF3E8D0, 0xF0E4CC, 0xD2C09C, 0x4F6480, 0x33445C, 0x7E92AC, 0xBE8A4E, 0x8F6232, 0x6E4722, 0xF0C6A6, 0xE46E5A, 0xE7B690, 0xDE745C, 0xA4522A, 0x6E3016, 0xCE8048, 0x50341F, 0x7E5838, 0x4E8A5C, 0xB8804A]   # what stays as it is: fleece, jeans, boots, skin, hair, pin
def nearest(tex, pal):   # the palette's index each texel is a shade of: by its hue, then by how far from that brightness
    unit = lambda c: c / np.maximum(np.linalg.norm(c, axis=-1, keepdims=True), 1)
    p = np.array([col(c) for c in pal]); L, Lp = tex @ LUM, p @ LUM
    d = [np.degrees(np.arccos(np.clip(unit(tex) @ unit(q), -1, 1))) + 14 * np.maximum(np.abs(np.log(np.maximum(L, 1) / l)) - .35, 0) for q, l in zip(p, Lp)]
    return np.argmin(d, 0)

for key in sys.argv[1:] or [f[:-4] for f in sorted(os.listdir(D)) if f.startswith('grand') and f.endswith('.glb')]:
    who, _, hat = key.partition('_'); coat, own, mitt = OWN[who]
    tex = np.asarray(Image.open(D + key + '_BodyTex.webp').convert('RGB').resize((RES, RES)), float); at = places(key)
    for _ in range(16):   # and past each island's edge, where its colours run on
        for ax, by in ((0, 1), (0, -1), (1, 1), (1, -1)):
            off = np.isnan(at[..., 0]); at[off] = np.roll(at, by, ax)[off]
    x, y, L = np.abs(at[..., 0]), at[..., 1], tex @ LUM
    pal = [coat, own, mitt, DYE, INK] + REST
    near = np.array([pal[n] for n in range(len(pal))])[nearest(tex, pal)]
    pin = (np.abs(x - .128) < .040) & (y > 1.01) & (y < 1.13)   # her green cloth's darker lumps are near the pine pin's own green
    masks = {'coat': ((near == coat) | (coat == GREEN) & (near == 0x4E8A5C) & ~pin) & (L > 3) & (y > .66) & (y < 1.42),
             'hat': (near == ({'': own, 'trapper': INK}.get(hat, DYE))) & ((y > 1.60) | (x > .20) & (y > 1.34)),
             'mitts': (near == mitt) & (x > .27) & (y > .5) & (y < 1.15)}
    for g, m in masks.items():
        r = L / np.median(L[m]); im = np.zeros((RES, RES, 4), np.uint8)   # 1: the plain colour
        dark = r <= 1; im[..., :3][~dark] = 255
        a = np.where(dark, 1 - r, np.minimum((r - 1) * .45, .5)); im[..., 3] = np.where(m, np.clip(a * 255, 1, 235), 0)
        im[~m] = 0
        Image.fromarray(im).save(D + key + '_dye_' + g + '.png', optimize=True)
        print(key, g, int(m.sum()), 'texels')
