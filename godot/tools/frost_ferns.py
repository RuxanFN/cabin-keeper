"""
The three frost patterns the window panes share (godot/assets/frost_ferns.png, side by side, 512 px each): feathery fronds that curl in
from the frame, small ones between them, and a thin haze. Grey is how thick the ice is; shaders/frost.gdshader lets the thickest show first.
  python godot/tools/frost_ferns.py
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops
N, S = 512, 3   # a pane's pixels, and how much bigger it is drawn


def frond(d, rnd, x, y, a, length, curl, width, depth=0):
    """A stem of short strokes that bends as it goes, with feathers off both sides that get shorter to the tip."""
    n = max(6, int(length / ((9, 7, 5)[depth] * S))); step = length / n
    for i in range(n):
        t = i / n; nx, ny = x + math.cos(a) * step, y + math.sin(a) * step
        d.line([(x, y), (nx, ny)], fill=int(255 - 70 * t - 35 * depth), width=max(1, round(width * (1 - .75 * t))))
        x, y = nx, ny; a += curl * (.4 + 1.2 * t) / n + rnd.uniform(-.02, .02)
        if depth < 2 and i > 0:
            side = length * (.34 if depth == 0 else .26) * (1 - t) ** .7 * min(1, .30 + 2.5 * t) * rnd.uniform(.55, 1.15)
            for g in (-1, 1):
                if side > 4 * S: frond(d, rnd, x, y, a + g * rnd.uniform(.85, 1.1), side, -g * .8, width * .62, depth + 1)


def pane(seed):
    rnd = random.Random(seed); M = N * S; im = Image.new('L', (M, M), 0); d = ImageDraw.Draw(im)
    def edge(u):   # a spot on the frame and the way in from it
        k, f = int(u) % 4, u % 1 * M
        return ((f, 0, math.pi / 2), (M, f, math.pi), (M - f, M, -math.pi / 2), (0, M - f, 0))[k]
    spots = [i / 24 * 4 + rnd.uniform(-.06, .06) for i in range(24)]; rnd.shuffle(spots)
    for i, u in enumerate(spots):
        x, y, a = edge(u % 4); big = i < 6
        frond(d, rnd, x, y, a + rnd.uniform(-.55, .55), M * (rnd.uniform(.40, .56) if big else rnd.uniform(.14, .28)), rnd.choice((-1, 1)) * rnd.uniform(.5, 1.5), (3.4 if big else 2.4) * S)
    for i in range(26):   # little stars of ice between them
        x, y = rnd.uniform(0, M), rnd.uniform(0, M); r = rnd.uniform(.010, .026) * M; a = rnd.uniform(0, 1)
        for k in range(6): q = a + k * math.pi / 3; d.line([(x, y), (x + math.cos(q) * r, y + math.sin(q) * r)], fill=150, width=round(1.3 * S))
    im = im.resize((N, N), Image.LANCZOS)
    glow = im.filter(ImageFilter.GaussianBlur(3.5)).point(lambda v: min(120, int(v * .95)))   # the thin ice round every feather
    rim = Image.new('L', (N, N), 150); ImageDraw.Draw(rim).rounded_rectangle((26, 26, N - 26, N - 26), 90, fill=26); rim = rim.filter(ImageFilter.GaussianBlur(26))   # milky at the frame, most in the corners
    return ImageChops.lighter(ImageChops.lighter(im, glow), rim)


if __name__ == '__main__':
    out = Image.new('L', (N * 3, N))
    for i in range(3): out.paste(pane(40 + i), (i * N, 0))
    out.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'frost_ferns.png'), optimize=True)
