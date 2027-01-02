"""
The fishing village's rock seen close (Kevin, 2027-01-01: "the rocks have a really low resolution"): stone hewn in flat facets, chips and cracks, as one
tile that repeats every 6.5 m (3 mm a pixel). godot/shaders/vista.gdshader (`rocky`) lays it over the cliffs, the bowl and their boulders from three sides;
their own maps, 3 cm a pixel, only say which block is light or dark and where the snow lies.
    python blender/build_cliff_rock.py [out dir, default godot/assets/models]
Writes cliff_rock.png, 2048 square: red and green the surface's tilt, blue how light it is (0.5: as it was).
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hew as h_
from hew import hew, ss
N, M = (1024 if '--look' in sys.argv else 2048), 6.5; OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/models')
g = np.arange(N) * M / N; V, U = np.meshgrid(g, g, indexing='ij')   # metres: U along the wall, V down it
rng = np.random.default_rng(11)
def band(size, wide=.45, sx=1, sy=1): return h_.band((N, N), M / N, size, rng, sx, sy, wide)
def blur(a, size): return h_.blur(a, size, M / N, True)
worn = ss(band(1.5, .5), -.35, .45)
H = .34 * band(2.1, .35, 1, 1.5) + .17 * band(.95, .35, 1, 1.5) + .045 * band(.42, .4, 1, 1.3)   # the rough lump, wider than high
H, n1 = hew(H, M / N, .72, 260, .12, .08, 3, wrap=True); H = H + .016 * band(.30, .4) * worn
H, n2 = hew(H, M / N, .34, 700, .12, .013, 4, wrap=True); H = H + .0035 * band(.12, .4) * worn
H, n3 = hew(H, M / N, .13, 1500, .11, .003, 5, worn, wrap=True)
def split(seed, n, wide):   # cracks: crooked lines that run out, mostly upright, each with a darker lip
    q = np.random.default_rng(seed); out = np.zeros(H.shape); bend = .05 * band(.5) + .018 * band(.14)
    for _ in range(n):
        c = q.uniform(0, M, 2); t = q.normal(0, .5) + (np.pi / 2 if q.random() < .65 else 0); L = q.uniform(.5, 1.5); x = (U - c[0] + M / 2) % M - M / 2; y = (V - c[1] + M / 2) % M - M / 2
        l, e = x * np.cos(t) + y * np.sin(t), -x * np.sin(t) + y * np.cos(t) + bend; out = np.maximum(out, (1 - ss(np.abs(e), wide * .25, wide)) * (1 - ss(np.abs(l), L * .3, L)))
    return out
crack, hair = split(6, 9, .020), split(7, 16, .009)
H = H - .045 * crack - .014 * hair + .0005 * band(.05, .4)
H = blur(H, .0035)
px = M / N; gy, gx = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) / 2 / px, (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / 2 / px
edge = H - blur(H, .035); cave = H - blur(H, .22); edge /= edge.std(); cave /= cave.std()
light = .5 + .035 * n1 + .026 * n2 + .020 * n3 * worn + .034 * np.clip(edge, -3, 2.5) + .034 * np.clip(cave, -3, 2) - .16 * crack - .09 * hair + .030 * band(1.1, .6) + .014 * band(.25, .5, .5, 1)   # worn pale edges, dark hollows
s = np.hypot(gx, gy); gx, gy = gx / (1 + .35 * s), gy / (1 + .35 * s); K = .42; light = np.clip(light - light.mean() + .5, .06, .94)
img = np.stack([.5 - gx * K, .5 + gy * K, light], -1); print('tilt', gx.std().round(3), 'clipped', float((np.abs(img[..., :2] - .5) > .5).mean()), 'light', light.std().round(3))
Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'cliff_rock.png')); print('CLIFF_ROCK_OK')
if '--look' in sys.argv:   # the tile lit from the upper left, twice over each way
    n = np.stack([(img[..., 0] - .5) / K, (img[..., 1] - .5) / K, np.ones((N, N))], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); l = np.array([-.55, .6, .58]); q = (.25 + .85 * np.clip(n @ l, 0, 1)) * (light * 2) ** 1.6 * .42
    Image.fromarray((np.tile(np.clip(q, 0, 1) ** (1 / 2.2), (2, 2)) * 255).astype(np.uint8)).resize((1100, 1100), 3).save(os.path.join(OUT, 'look.png'))
