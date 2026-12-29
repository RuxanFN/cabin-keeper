"""
What is drawn on the tourist map, standing up out of its clay: python tools/bake_map_relief.py, from godot/ (Pillow, numpy). Run it after
bake_tourist_map.py. Reads assets/ui/map/tourist_map.png, writes tourist_map_relief.png beside it: red and green the slope (0.5 is flat), blue the
shade gathered round what stands up. Everything but the mint ground is a pat of clay, rounded at its edge; lakes and rivers are pressed in.
"""
import numpy as np
from PIL import Image, ImageFilter

DIR, SIZE, ROUND = "assets/ui/map/", (1800, 1125), 4.0   # ROUND: how softly a pat's edge is turned, px


def blur(a, r):
    x = np.arange(-int(r * 3) - 1, int(r * 3) + 2); k = np.exp(-x * x / (2 * r * r)); k /= k.sum()
    for ax in (0, 1):
        pad = [(0, 0)] * a.ndim; pad[ax] = (len(x) // 2,) * 2
        q = np.pad(a, pad, mode="edge"); a = sum(w * np.take(q, range(i, i + a.shape[ax]), ax) for i, w in enumerate(k))
    return a


def grow(m, px):   # negative: shrink
    im_ = Image.fromarray(m.astype(np.uint8) * 255)
    return np.asarray(im_.filter((ImageFilter.MaxFilter if px > 0 else ImageFilter.MinFilter)(abs(px) * 2 + 1))) > 127


im = np.asarray(Image.open(DIR + "tourist_map.png").convert("RGB").resize(SIZE, Image.LANCZOS), float)
soft = blur(im, 1.0)
near = lambda *h: np.sqrt(np.stack([((soft - [int(x[i:i + 2], 16) for i in (0, 2, 4)]) ** 2).sum(-1) for x in h])).min(0) < 34
mint, blue = near("B4DDD0", "C6E8DC", "9ACFC3"), near("8C9BE2", "6272C6", "A6B4EE", "BCC8F4")
water = grow(grow(blue, -7), 9) & grow(blue, 2)   # the big blue shapes, not the shadows by the houses...
rows = np.arange(SIZE[1])[:, None] / SIZE[1]
water &= (rows > .24) & (rows < .75)              # ...nor the mountains'
pat = grow(grow(~mint & ~blue, -1), 1) & ~water
dome = lambda m, r: np.sqrt(np.clip(blur(m.astype(float), r) * 2 - 1, 0, 1))
noise = blur(np.random.default_rng(4).standard_normal(im.shape[:2]), 14); noise /= np.abs(noise).max()
tone = blur(im.mean(-1), 1.2) / 255   # and within a pat the light parts stand a little higher: snow on a pine, a roof
h = 2.6 * dome(pat, ROUND) + 1.0 * tone * pat - 2.6 * dome(water, 6.0) + 1.6 * noise
h = blur(h, 1.1)
gy, gx = np.gradient(h); k = .9
shade = np.clip(1 - .55 * np.clip(blur(h, 7) - h, 0, None), 0, 1)
out = np.stack([.5 - gx * k * .5, .5 + gy * k * .5, shade], -1)
Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8)).save(DIR + "tourist_map_relief.png", optimize=True)
