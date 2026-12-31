"""python blink.py: her blink for the splash's idle (godot/shaders/splash_idle.gdshader): her shut lids out of the film's own blink
(frame 70), moved and turned onto frame 1, in a small see-through picture at (690, 240) of the frame."""
import io, os, struct
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__)); A = HERE + '/../../../godot/assets/splash/'
d = open(A + 'globe.bin', 'rb').read(); n = struct.unpack_from('<I', d, 4)[0]; sz = struct.unpack_from('<%dI' % n, d, 8)
def frame(i): at = 8 + 4 * n + sum(sz[:i]); return Image.open(io.BytesIO(d[at:at + sz[i]])).convert('RGB')
AT, SIZE = (690, 240), (220, 130)
EYES = [(773, 295, 42, 52), (866, 298, 24, 46)]      # centre and half sizes of each eye in frame 1
open_, shut = frame(0), frame(69)
def cut(img, x, y): return np.asarray(img.crop((x, y, x + SIZE[0], y + SIZE[1])), 'f4')
# where her face is in the blink: matched on the fur round the eyes, not the eyes
ring = Image.new('L', SIZE, 0); g = ImageDraw.Draw(ring)
for x, y, a, b in EYES: g.ellipse((x - AT[0] - a * 1.7, y - AT[1] - b * 1.5, x - AT[0] + a * 1.7, y - AT[1] + b * 1.5), fill=255)
for x, y, a, b in EYES: g.ellipse((x - AT[0] - a * 1.1, y - AT[1] - b * 1.1, x - AT[0] + a * 1.1, y - AT[1] + b * 1.1), fill=0)
w = np.asarray(ring)[..., None] / 255.; o = cut(open_, *AT)
M = 80; big = shut.crop((AT[0] - M, AT[1] - M, AT[0] + SIZE[0] + M, AT[1] + SIZE[1] + M))      # turned alone: the whole frame is slow
def moved(t, dx, dy): q = big.rotate(t, resample=Image.BICUBIC, center=(800 - AT[0] + M, 300 - AT[1] + M), translate=(-dx, -dy)); return cut(q, M, M)
def score(t, dx, dy): c = moved(t, dx, dy); c = c + ((o - c) * w).reshape(-1, 3).sum(0) / w.sum(); return (np.abs(c - o) * w).sum(), t, dx, dy
best = min(score(t, dx, dy) for t in range(-6, 7, 2) for dx in range(-30, 31, 3) for dy in range(-40, 41, 3))
best = min(score(best[1] + t, best[2] + dx, best[3] + dy) for t in (-1, 0, 1) for dx in range(-2, 3) for dy in range(-2, 3))
_, t, dx, dy = best; print('turn', t, 'move', dx, dy)
c = moved(t, dx, dy); c = np.clip(c + ((o - c) * w).reshape(-1, 3).sum(0) / w.sum(), 0, 255)
mask = Image.new('L', SIZE, 0); g = ImageDraw.Draw(mask)
for x, y, a, b in EYES: g.ellipse((x - AT[0] - a, y - AT[1] - b, x - AT[0] + a, y - AT[1] + b), fill=255)
out = Image.fromarray(c.astype('u1')); out.putalpha(mask.filter(ImageFilter.GaussianBlur(6))); out.save(A + 'blink.png')
if __name__ == '__main__' and os.environ.get('PREVIEW'):
    a = open_.crop((AT[0], AT[1], AT[0] + SIZE[0], AT[1] + SIZE[1])); b = a.copy(); b.paste(out, (0, 0), out)
    s = Image.new('RGB', (SIZE[0] * 2, SIZE[1])); s.paste(a, (0, 0)); s.paste(b, (SIZE[0], 0)); s.resize((SIZE[0] * 6, SIZE[1] * 3), Image.LANCZOS).save(os.environ['PREVIEW'])
