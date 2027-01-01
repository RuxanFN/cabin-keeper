# Ada's photograph (cellar_tunnel.gd): the picture tools/tunnel_shots.gd takes of her ("ada"), toned like an old print.
# python godot/tools/tone_photo.py <dir>/ada_raw.png
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

im = Image.open(sys.argv[1]).convert('RGB')
w, h = im.size
k = min(w / 4, h / 3) * .74   # close on her
x, y = w * .52, h * .385
im = im.crop((int(x - 2 * k), int(y - 1.5 * k), int(x + 2 * k), int(y + 1.5 * k))).resize((1024, 768), Image.LANCZOS)
g = np.asarray(im, np.float32) @ [.34, .52, .14] / 255
lo, hi = np.percentile(g, (1, 99.3))
g = np.clip((g - lo) / (hi - lo), 0, 1) ** .82
g = .75 * g + .25 * np.asarray(Image.fromarray((g * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7)), np.float32) / 255   # an old lens
v, u = np.mgrid[-1:1:768j, -1:1:1024j]
g = g * (1 - .38 * np.clip(np.hypot(u, v) - .55, 0, 1) ** 1.4) + np.random.default_rng(3).normal(0, .018, g.shape)
g = np.clip(g, 0, 1)[..., None]
dark, mid, light = (np.array(c, np.float32) for c in ((40, 26, 18), (148, 112, 78), (240, 224, 190)))
c = np.where(g < .5, dark + (mid - dark) * g * 2, mid + (light - mid) * (g * 2 - 1))
edge = np.minimum(np.minimum(np.arange(1024), 1023 - np.arange(1024))[None], np.minimum(np.arange(768), 767 - np.arange(768))[:, None])
c[edge < 26] = (233, 219, 190)   # its white border
Image.fromarray(c.clip(0, 255).astype(np.uint8)).save(Path(__file__).parents[1] / 'assets' / 'models' / 'ada_photo.png')
