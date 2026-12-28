"""
The three frost patterns the window panes share (godot/assets/frost_ferns.png, side by side, 1024 px each), after Christian's photo
(2026-12-28): hundreds of small crystals, feathery fans and six-armed flakes, over one another, with bare glass between them.
Red and green are the ice's slope (0.5 flat), blue how thick it is, alpha how soon that crystal grows (shaders/frost.gdshader).
  python godot/tools/frost_ferns.py [--preview <png>]
"""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
N, S = 1024, 3   # a pane's pixels, and how much bigger it is drawn
M = N * S
SHEET, RIDGE = 105, 235   # the thin ice between the barbs, and the barbs


class Pane:
    def __init__(s, seed):
        s.rnd = random.Random(seed)
        s.ice, s.soon = Image.new('L', (M, M), 0), Image.new('L', (M, M), 0)
        s.di, s.do = ImageDraw.Draw(s.ice), ImageDraw.Draw(s.soon)

    def crystal(s, strokes, gap, order):
        """Strokes [(points, width)] as one piece of ice: a thin sheet between their inner halves, then each a ridge, its tip free."""
        for pts, w in strokes:
            s.do.line(pts, fill=order, width=round(gap * 1.25)); s.di.line(pts[:2] if len(pts) == 3 else pts, fill=SHEET, width=round(gap * 1.15))
        for pts, w in strokes: s.di.line(pts, fill=s.rnd.randint(RIDGE - 45, RIDGE), width=max(2, round(w)))

    def feather(s, x, y, a, length, bend, gap):
        """A curved quill with close barbs swept toward its tip, longest a third of the way along; often fuller on one side."""
        r = s.rnd; quill, out, n = [(x, y)], [], max(8, int(length / gap)); wide = length * r.uniform(.24, .46); lean = r.uniform(.38, .70)
        full = (r.uniform(.35, 1), 1) if r.random() < .5 else (1, r.uniform(.35, 1))
        for i in range(n):
            t = (i + 1) / n; x += math.cos(a) * gap; y += math.sin(a) * gap; a += bend / n; quill.append((x, y))
            reach = wide * min(1, t / .30) ** .8 * (1 - t) ** .75 * 1.35
            for side, k in zip((-1, 1), full):
                q = reach * k * r.uniform(.60, 1.20)
                if q > gap * .6:
                    b = a + side * lean; mid = (x + math.cos(b) * q * .42, y + math.sin(b) * q * .42); b -= side * .22
                    out.append(([(x, y), mid, (mid[0] + math.cos(b) * q * .58, mid[1] + math.sin(b) * q * .58)], gap * .42))
        return out + [(quill, gap * .75)]

    def fan(s, x, y, size, order):
        r = s.rnd; k = r.choice((3, 4, 5, 5, 6, 7)); a = r.uniform(0, math.tau); spread = r.uniform(.30, .62); gap = r.uniform(5.4, 7.2) * S
        blades = list(range(k)); r.shuffle(blades)
        for i in blades:
            c = i - (k - 1) / 2
            s.crystal(s.feather(x, y, a + c * spread + r.uniform(-.12, .12), size * r.uniform(.6, 1.1), c * r.uniform(.05, .3) + r.uniform(-.35, .35), gap), gap, order)

    def flake(s, x, y, size, order):
        """Six arms with short side arms at 60 degrees, plump at their ends, so the rim is lobed."""
        r = s.rnd; a0 = r.uniform(0, 1.05); gap = r.uniform(4.2, 5.2) * S; out = []
        for k in range(6):
            a = a0 + k * math.pi / 3 + r.uniform(-.06, .06); L = size * r.uniform(.8, 1.1); n = max(4, int(L / gap)); at = lambda q: (x + math.cos(a) * q, y + math.sin(a) * q)
            for i in range(1, n):
                p = at(L * i / n); q = L * (.10 + .34 * math.sin(math.pi * min(1, i / n * .80))) * r.uniform(.75, 1.1)
                out += [([p, (p[0] + math.cos(a + g * 1.0) * q, p[1] + math.sin(a + g * 1.0) * q)], gap * .5) for g in (-1, 1)]
            out.append(([(x, y), at(L)], gap * .7))
        s.crystal(out, gap, order)

    def grains(s, x, y, size, order):
        r = s.rnd
        for _ in range(int(size * size / (S * S) * .035)):
            q, a = size * abs(r.gauss(0, .5)), r.uniform(0, math.tau); cx, cy, b = x + math.cos(a) * q, y + math.sin(a) * q, r.uniform(1.2, 3.0) * S
            s.di.ellipse((cx - b, cy - b, cx + b, cy + b), fill=r.randint(120, 215)); s.do.ellipse((cx - b, cy - b, cx + b, cy + b), fill=order)

    def done(s):
        ice = s.ice.filter(ImageFilter.GaussianBlur(.55 * S)).resize((N, N), Image.LANCZOS); h = np.asarray(ice, np.float32) / 255
        gy, gx = np.gradient(h); slope = lambda g: np.clip(g * 1.7 + .5, 0, 1)
        soon = np.asarray(s.soon.filter(ImageFilter.MaxFilter(5)).resize((N, N), Image.BILINEAR), np.float32) / 255
        return np.dstack([slope(gx), slope(gy), h, soon])


def pane(seed):
    p = Pane(seed); r = p.rnd; order = lambda: r.randint(70, 255)
    for _ in range(9):   # the powder, thickest at the frame
        u = r.uniform(0, M); e = r.choice((0, M)); p.grains(*((u, e) if r.random() < .5 else (e, u)), M * r.uniform(.07, .15), order())
    spots, tries = [], 0
    while len(spots) < 430 and tries < 16000:   # even, but never in rows
        tries += 1; x, y = r.uniform(0, M), r.uniform(0, M); gap = M * (.034 if tries < 5000 else .025)
        if all((x - a) ** 2 + (y - b) ** 2 > gap * gap for a, b in spots): spots.append((x, y))
    for x, y in spots:
        k = r.random()
        if k < .60: p.fan(x, y, M * r.uniform(.045, .100), order())
        elif k < .90: p.flake(x, y, M * r.uniform(.018, .034), order())
    return p.done()


def look(px, back, cover=1.0):
    """shaders/frost.gdshader's sum, over a picture: to judge the pattern without the game."""
    ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
    grow = ss(1 - cover * 1.05, 1 - cover * 1.05 + .06, px[..., 3]) if cover < 1 else ss(0, .1, px[..., 3]); lit = ((px[..., 0] - .5) * .55 + (px[..., 1] - .5) * .84) * 2
    body = ss(.12, .40, px[..., 2]) * grow; up, down = np.clip(lit * 2.2, 0, 1), np.clip(-lit * 2.2, 0, 1); tint = np.array([.62, .75, 1.0])
    c = tint * .80 + (np.array([.93, .97, 1.0]) - tint * .80) * up[..., None]; c = c + (np.array([.10, .17, .27]) - c) * (down * .85)[..., None]
    a = (body * (.18 + .74 * up + .46 * down))[..., None]; return back * (1 - a) + c * a


if __name__ == '__main__':
    panes = [pane(40 + i) for i in range(3)]; out = np.concatenate(panes, 1)
    Image.fromarray((out * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'frost_ferns.png'), optimize=True)
    print('covered', [round(float((p[..., 2] > .2).mean()), 2) for p in panes])
    if '--preview' in sys.argv:
        y, x = np.mgrid[0:N, 0:N] / N; day = np.dstack([.55 + .3 * (y < .45), .68 + .2 * (y < .45), .78 + .15 * (y < .45)]) * np.where(np.abs(x - .7) < .05, .25, 1)[..., None]; night = np.ones((N, N, 3)) * [.05, .07, .13]
        sheet = np.concatenate([look(panes[0], day), look(panes[1], night), look(panes[2], night, .45)], 1)
        Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8)).save(sys.argv[sys.argv.index('--preview') + 1])
