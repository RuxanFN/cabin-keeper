"""
The clay's own surface, seen close (Christian, 2026-12-22: "everything is so low resolution so up the resolutions of everything ... in that clay style"): thumb
dents with their prints, tool strokes, grain and pinpricks, as one tile that repeats every 0.8 m. godot/shaders/clay_detail.gdshaderinc lays it over every
clay model near the camera, where the models' own maps (up to 8192 for a whole building) run out.
    python blender/build_clay_detail.py [out dir, default godot/assets/models]
Writes clay_detail.png, 2048 square: red and green the surface's tilt, blue how light it is (0.5: as it was).
"""
import os, sys
import numpy as np
from PIL import Image
N, M = 2048, .8; OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/assets/models')
rng = np.random.default_rng(7); f = np.fft.fftfreq(N, M / N); FY, FX = np.meshgrid(f, f, indexing='ij'); FR = np.hypot(FX, FY)   # waves a metre
def band(size, wide=.45, sx=1, sy=1):   # noise about `size` metres big, wrapping; about -1 to 1
    r = np.hypot(FX * sx, FY * sy); w = np.exp(-(np.log(np.maximum(r, 1e-6) * size) / wide) ** 2); w[0, 0] = 0; a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * w).real; return a / (a.std() * 2)
def blur(a, size): return np.fft.ifft2(np.fft.fft2(a) * np.exp(-(FR * size * 2) ** 2)).real
ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); g = np.arange(N) * M / N
H = .00050 * band(.10) + .00022 * band(.030) + .00003 * band(.008) + .000008 * band(.0032) + .00005 * band(.012, .5, 1, 7)   # metres: soft presses, lumps, grain, faint strokes
wrap = lambda d: (d + M / 2) % M - M / 2
def stamp(cx, cy, r, fn):   # adds fn(x, y) round (cx, cy), over the edges too
    i = np.arange(int((cy - r) / M * N), int((cy + r) / M * N) + 1); j = np.arange(int((cx - r) / M * N), int((cx + r) / M * N) + 1); y, x = np.meshgrid(i * M / N - cy, j * M / N - cx, indexing='ij'); H[np.ix_(i % N, j % N)] += fn(x, y)
for k in range(70):   # thumbs: a dent, its print's ridges, the clay pushed up at one side
    a = rng.uniform(0, 6.28); w, l = rng.uniform(.0075, .0105), rng.uniform(.010, .0145); d = rng.uniform(.0002, .00055); p = rng.uniform(.4, 1) * (rng.random() < .6); s = rng.uniform(.00105, .0014); o = rng.uniform(-.004, .004)
    def print_(x, y):
        u, v = x * np.cos(a) + y * np.sin(a), -x * np.sin(a) + y * np.cos(a); r = np.hypot(u / w, v / l); m = ss(r, 1, .55); q = np.hypot(u - o, (v + .004) * .75) + .0006 * np.sin(v * 420 + k)
        return -d * m + d * .35 * np.exp(-((r - 1.08) / .16) ** 2) * (v > 0) + .00006 * p * m * np.sin(q / s * 6.283)
    stamp(rng.uniform(0, M), rng.uniform(0, M), .021, print_)
for k in range(46):   # a modelling tool drawn through it
    a = rng.uniform(-.35, .35) + (1.57 if rng.random() < .3 else 0); L = rng.uniform(.03, .09); w = rng.uniform(.0012, .003); d = rng.uniform(.00008, .00022); b = rng.uniform(-4, 4)
    def stroke(x, y): u, v = x * np.cos(a) + y * np.sin(a), -x * np.sin(a) + y * np.cos(a); v = v + b * u * u; return (-d * np.exp(-(v / w) ** 2) + d * .4 * np.exp(-((np.abs(v) - w * 1.7) / (w * .6)) ** 2)) * ss(np.abs(u), L, L * .7)
    stamp(rng.uniform(0, M), rng.uniform(0, M), L * 1.1, stroke)
for k in range(420): r = rng.uniform(.0005, .0013); d = rng.uniform(.00008, .00025); stamp(rng.uniform(0, M), rng.uniform(0, M), r * 3, lambda x, y: -d * np.exp(-(x * x + y * y) / r ** 2))
px = M / N; gy, gx = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) / 2 / px, (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / 2 / px
cave = blur(H, .003) - H; cave = cave / cave.std(); low = blur(H, .02) - H; low = low / low.std()
light = .5 - .045 * np.clip(cave, -2.5, 2.5) - .03 * np.clip(low, -2.5, 2.5) + .03 * band(.05) + .008 * band(.0025)
img = np.stack([.5 - gx * 1.6, .5 - gy * 1.6, light], -1); print('tilt', gx.std().round(4), 'clipped', float((np.abs(img[..., :2] - .5) > .5).mean()))
Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'clay_detail.png')); print('CLAY_DETAIL_OK')
