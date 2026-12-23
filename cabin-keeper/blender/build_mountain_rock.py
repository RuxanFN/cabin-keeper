"""
The rock all the mountains share (Christian, 2026-12-22: "make the big waterfall mountain blend more with the others"): the falls' mountain's own clay
blocks (clay_rock.py's colours and joints) as a tile that repeats, for vista.gdshader to lay over every range.
    python blender/build_mountain_rock.py [out dir, default godot/assets/models]
Writes mountain_rock.png (colour; alpha: ledges that hold snow) and mountain_rock_Normal.png (normals), 1024 square.
"""
import os, sys
import numpy as np
from PIL import Image
N = 1024; OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/models')
v, u = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing='ij'); ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def h(i, j, s): q = np.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453; return q - np.floor(q)
def cells(u, v, nu, nv, seed):   # clay_rock.cells on a lattice that wraps: (0 at a joint .. 1 inside, the block's number, how far its tilted face stands out here)
    x, y = u * nu, v * nv; cx, cy = np.floor(x), np.floor(y); f1 = np.full(u.shape, 9.0); f2 = f1.copy(); r, t = np.zeros(u.shape), np.zeros(u.shape)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            i, j = cx + a, cy + b; wi, wj = i % nu, j % nv; d = (i + .15 + .7 * h(wi, wj, seed) - x) ** 2 + (j + .15 + .7 * h(wi, wj, seed + 1) - y) ** 2; m = d < f1
            t = np.where(m, (h(wi, wj, seed + 5) - .5) * (x - i - .5) + (h(wi, wj, seed + 6) - .35) * (y - j - .5), t)
            f2 = np.where(m, f1, np.minimum(f2, d)); r = np.where(m, h(wi, wj, seed + 3), r); f1 = np.where(m, d, f1)
    return np.clip((np.sqrt(f2) - np.sqrt(f1)) / .22, 0, 1), r, t
wu, wv = u + .012 * np.sin(2 * np.pi * (3 * v + .2)) + .006 * np.sin(2 * np.pi * 7 * v), v + .010 * np.sin(2 * np.pi * (2 * u)) + .006 * np.sin(2 * np.pi * 5 * u)
e1, r1, t1 = cells(wu, wv, 7, 5, 5); e2, r2, t2 = cells(wu, wv, 17, 13, 8)
H = .5 * r1 * ss(e1, 0, 1) + .45 * ss(e1, 0, 1) + 1.5 * t1 + .10 * r2 * ss(e2, 0, 1) + .05 * ss(e2, 0, 1) + .22 * t2
for _ in range(5): H = (H * 2 + np.roll(H, 1, 0) + np.roll(H, -1, 0) + np.roll(H, 1, 1) + np.roll(H, -1, 1)) / 6   # clay: no hard edge
c = lambda q: np.array([(q >> 16) & 255, (q >> 8) & 255, q & 255], float); L = lambda a, b, t: a + (b - a) * t[..., None]   # clay_rock.rocky, in sRGB
q = L(L(np.broadcast_to(c(0x747886), (N, N, 3)), c(0x474A58), .75 * ss(r1, .45, 1)), c(0x9196A2), .6 * ss(r1, .4, 0)); q = L(q, c(0x474A58), .55 * (1 - ss(e1, 0, .5))); q = L(q, c(0x474A58), .10 * (1 - ss(e2, 0, .6)))
gy, gx = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) / 2 * N, (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / 2 * N; k = .06
n = np.stack([-gx * k, gy * k, np.ones((N, N))], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)   # +y up the picture
ledge = ss(n[..., 1], .42, .62) * ss(np.sin(2 * np.pi * (2 * u + .3)) * np.sin(2 * np.pi * (3 * v + .1)) + np.sin(2 * np.pi * (5 * u + 2 * v)) * .6, -.5, .3)
os.makedirs(OUT, exist_ok=True)
Image.fromarray(np.dstack([q, ledge * 255]).clip(0, 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'mountain_rock.png')); Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(os.path.join(OUT, 'mountain_rock_Normal.png'))
