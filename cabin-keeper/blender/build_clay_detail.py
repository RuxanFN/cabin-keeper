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
# Smooth clay (Christian, 2026-12-23: "All the upscaled textures look relaly grainy and weird, make sure theyre smooth"): broad soft presses only. The first
# one had grain, thumb prints and pinpricks in it, and read as sandpaper on every wall. Wood and stone have their own lines, baked (clay_kit.py wood_tone).
H = .00042 * band(.16, .35) + .00010 * band(.07, .35)   # metres
px = M / N; gy, gx = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) / 2 / px, (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / 2 / px
cave = blur(H, .02) - H; cave = cave / cave.std(); light = .5 - .018 * np.clip(cave, -2.5, 2.5) + .014 * band(.2, .4)
img = np.stack([.5 - gx * 1.6, .5 - gy * 1.6, light], -1); print('tilt', gx.std().round(4), 'clipped', float((np.abs(img[..., :2] - .5) > .5).mean()))
Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'clay_detail.png')); print('CLAY_DETAIL_OK')
