"""
The prints of every animal that walks in the snow, sculpted as height fields (pads, toes, claws, the hollow the foot sinks in, the rim it
pushes up and the crumbs on it), and laid out on two sheets for scripts/animal_tracks.gd:

  python godot/tools/bake_tracks.py [--preview <png>]

assets/tracks/tracks_a.png (the snow's colour in the print's shade, alpha: how much of it there is) and tracks_n.png (its slopes).
One column a foot, in FEET's order, a right foot with its toes up; the lower row is the same as a left foot.
"""
import os, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', 'assets', 'tracks')
N = 192          # pixels a cell
SPAN = 1.7       # a cell is this many of the print's own lengths across (animal_tracks.gd SPAN)
SNOW = np.array([.745, .785, .850]); SHADE = np.array([.60, .69, .85])   # the yard's snow as the game shades it: any lighter and each print wore a white ring
g = ((np.arange(N) + .5) / N - .5) * SPAN
X, Y = np.meshgrid(g, -g)   # in lengths, y to the toes


def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def noise(f, seed):
    r = np.random.RandomState(seed).rand(64, 64); x, y = (X + 9) * f, (Y + 9) * f; i, j = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x - i, y - j; u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    q = lambda a, b: r[b % 64, a % 64]
    return (q(i, j) * (1 - u) + q(i + 1, j) * u) * (1 - v) + (q(i, j + 1) * (1 - u) + q(i + 1, j + 1) * u) * v
def blur(h, r):
    k = np.exp(-.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2); k /= k.sum()
    for ax in (0, 1): h = np.apply_along_axis(lambda m: np.convolve(np.pad(m, 3 * r, 'edge'), k, 'valid'), ax, h)
    return h
def oval(x, y, a, b, turn=0, point=0):
    """How far out of an oval each pixel is (1 on its edge); `turn` degrees, toes outward; `point` narrows its front end."""
    t = np.radians(turn); dx, dy = X - x, Y - y; u, v = dx * np.cos(t) - dy * np.sin(t), dx * np.sin(t) + dy * np.cos(t)
    return np.hypot(u / (a * (1 - point * np.clip(v / b, -1, 1))), v / b)
def bowl(q, d): return d * (1 - ss(q, .70, 1.06))
def crescent(x, side, w, l, curve, turn):
    """One half of a cloven hoof: its outer wall bowed, its inner one nearly straight, both running into the tip."""
    t = np.radians(turn * side); dx, dy = X - x * side, Y; u, v = (dx * np.cos(t) - dy * np.sin(t)) * side, dx * np.sin(t) + dy * np.cos(t); k = v / l
    wide = w * np.sqrt(np.clip(1 - np.clip(np.abs(k), 0, 1) ** 2.6, 0, 1)) * (1 - .38 * np.clip(k, 0, 1)); mid = -curve * np.clip(k, 0, 1) ** 2 * w
    return np.maximum(np.abs(u - mid) / np.maximum(wide, 1e-3), np.abs(k))


def dog(w, toes, pad, claw, fur=0):   # a soft foot: `toes` [x, y, a, b, turn], the big pad, claws in front of each
    px, py, pa, pb = pad
    h = np.maximum.reduce([bowl(oval(px, py, pa * .72, pb), .95), bowl(oval(px - pa * .52, py - pb * .48, pa * .50, pb * .66), .9), bowl(oval(px + pa * .52, py - pb * .48, pa * .50, pb * .66), .9)] + [bowl(oval(x, y, a, b, t, .18), 1) for x, y, a, b, t in toes])
    if claw: h = np.maximum(h, np.maximum.reduce([bowl(oval(x + np.sin(np.radians(t)) * (b + claw), y + np.cos(np.radians(t)) * (b + claw), claw * .42, claw, t, .5), .7) for x, y, a, b, t in toes]))
    return h * (1 - fur * noise(30, 4)), oval(0, 0, w, .54)
CAT = [(-.315, .055, .100, .140, -20), (-.125, .285, .105, .150, -6), (.120, .320, .105, .150, 5), (.330, .125, .100, .140, 20)]
CATH = [(-.265, .070, .092, .140, -14), (-.105, .300, .098, .150, -4), (.110, .330, .098, .150, 4), (.285, .130, .092, .140, 15)]
FOX = [(-.235, .030, .092, .145, -10), (-.105, .275, .092, .150, -3), (.105, .295, .092, .150, 3), (.235, .060, .092, .145, 10)]
FOXH = [(-.205, .030, .084, .140, -8), (-.092, .270, .084, .145, -2), (.092, .290, .084, .145, 2), (.205, .060, .084, .140, 8)]
HARE = [(-.19, .02, .080, .15, -8), (-.085, .24, .080, .15, -3), (.075, .29, .080, .15, 3), (.19, .08, .080, .15, 8)]
def hare_h():   # the long hind foot: furry, narrow at the heel, the four toes spread at its front
    h = np.maximum(bowl(np.hypot(X / (.125 + .075 * ss(Y, -.3, .25)), (Y + .09) / .40), .8), np.maximum.reduce([bowl(oval(x, y, .062, .125, t, .25), 1) for x, y, t in ((-.190, .20, -14), (-.070, .35, -4), (.065, .375, 4), (.190, .26, 14))]))
    return h * (1 - .35 * noise(26, 7)), oval(0, 0, .30, .54)
def bear_f():
    toes = [(-.355, .150, .078, .088, -26), (-.190, .285, .082, .094, -12), (0, .335, .084, .096, 0), (.190, .300, .082, .094, 12), (.360, .175, .078, .088, 26)]
    h = np.maximum(bowl(np.hypot(X / .42, (Y + .07 + .25 * X ** 2) / .215), 1), bowl(oval(.22, -.36, .085, .070), .6))
    return np.maximum.reduce([h] + [bowl(oval(*q), 1) for q in toes] + [bowl(oval(x + np.sin(np.radians(t)) * .155, y + np.cos(np.radians(t)) * .155, .020, .052, t, .5), .75) for x, y, a, b, t in toes]), oval(0, 0, .50, .56)
def bear_h():
    toes = [(-.235, .290, .056, .068, -18), (-.125, .360, .058, .072, -8), (0, .385, .060, .074, 0), (.125, .365, .058, .072, 8), (.240, .300, .056, .068, 18)]
    sole = np.hypot(X / (.175 + .115 * ss(Y, -.35, .2)), (Y + .10) / .385); h = np.maximum(bowl(sole, .95), bowl(oval(0, .09, .285, .155), 1))
    return np.maximum.reduce([h] + [bowl(oval(*q), 1) for q in toes] + [bowl(oval(x + np.sin(np.radians(t)) * .11, y + np.cos(np.radians(t)) * .11, .015, .040, t, .5), .7) for x, y, a, b, t in toes]), oval(0, 0, .36, .56)
def hoof(x, w, l, curve, turn, dew):
    h = np.maximum(bowl(crescent(x, 1, w, l, curve, turn), 1), bowl(crescent(x, -1, w, l * .96, curve, turn), 1))
    if dew: h = np.maximum.reduce([h] + [bowl(oval(s * dew[0], dew[1], dew[2], dew[3], s * 12), .65) for s in (-1, 1)])
    return h, np.hypot(X / (x + w * 1.1), (Y if not dew else (Y + .06) / 1.06) / .54)
FEET = {'cat_f': lambda: dog(.50, CAT, (.01, -.215, .255, .185), 0), 'cat_h': lambda: dog(.45, CATH, (.0, -.215, .220, .175), 0),
    'fox_f': lambda: dog(.38, FOX, (0, -.245, .165, .130), .055, .25), 'fox_h': lambda: dog(.35, FOXH, (0, -.240, .135, .115), .050, .25),
    'hare_f': lambda: dog(.34, HARE, (0, -.235, .150, .170), .040, .35), 'hare_h': hare_h,
    'deer_f': lambda: hoof(.150, .125, .46, .55, 7, (.20, -.53, .045, .055)), 'deer_h': lambda: hoof(.128, .112, .47, .55, 2, None),
    'reindeer_f': lambda: hoof(.250, .170, .40, 1.15, 4, (.29, -.50, .070, .085)), 'reindeer_h': lambda: hoof(.225, .160, .42, 1.1, 1, (.27, -.53, .060, .075)),
    'bear_f': bear_f, 'bear_h': bear_h}


def cell(name, i):
    h, whole = FEET[name]()
    wob = (noise(7, 40 + i) - .5) * .16
    sunk = 1 - ss(whole + wob, .86, 1.16)                       # the whole foot is down in the snow, the pads deeper still
    rim = np.exp(-((whole + wob - 1.24) / .12) ** 2) * (.45 + .9 * noise(6, 60 + i))   # and it has shoved some up round it, more here than there
    crumb = np.maximum(noise(24, 80 + i) - .66, 0) * 2.4 * np.exp(-((whole - 1.28) / .17) ** 2)
    z = blur(-.55 * sunk - .60 * h * sunk + .30 * rim + .45 * crumb, 1) + .012 * (noise(40, 3) - .5)
    gy, gx = np.gradient(z); k = 9.0; nx, ny = -gx * k, gy * k; l = np.sqrt(nx ** 2 + ny ** 2 + 1)
    deep = np.clip(-z / 1.15, 0, 1); lit = np.clip(blur(z, 7) - z, -.2, .4)   # the corners of it are the darkest
    col = SNOW * (1 - deep[..., None] ** .8 * (1 - SHADE)) * (1 - .55 * lit[..., None])
    a = (1 - ss(whole, 1.20, 1.52)) * (1 - .45 * ss(whole + wob, .95, 1.2)); a *= 1 - ss(np.maximum(np.abs(X), np.abs(Y)), .76, .84)
    return np.dstack([np.clip(col, 0, 1), a]), np.dstack([nx / l * .5 + .5, ny / l * .5 + .5, 1 / l * .5 + .5])


A, B = np.zeros((2 * N, len(FEET) * N, 4)), np.zeros((2 * N, len(FEET) * N, 3))
for i, name in enumerate(FEET):
    a, n = cell(name, i); s = np.s_[:N, i * N:(i + 1) * N]; A[s] = a; B[s] = n
    m = n[:, ::-1].copy(); m[..., 0] = 1 - m[..., 0]; s = np.s_[N:, i * N:(i + 1) * N]; A[s] = a[:, ::-1]; B[s] = m
os.makedirs(OUT, exist_ok=True)
Image.fromarray((A * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'tracks_a.png')); Image.fromarray((B * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'tracks_n.png'))
if '--preview' in sys.argv:   # under a low lamp, as in the yard
    L = np.array([-.55, .45, .70]); L /= np.linalg.norm(L); lit = np.clip(((B * 2 - 1) * L).sum(-1), 0, 1)[..., None]
    c = (A[..., :3] * A[..., 3:] + SNOW * (1 - A[..., 3:])) * (.25 + .75 * (lit * A[..., 3:] + L[2] * (1 - A[..., 3:])) / L[2]); im = Image.fromarray((np.clip(c * .8, 0, 1) * 255).astype(np.uint8)[:N])
    w = im.width // 2; sheet = Image.new('RGB', (w, 2 * N)); sheet.paste(im.crop((0, 0, w, N)), (0, 0)); sheet.paste(im.crop((w, 0, 2 * w, N)), (0, N)); sheet.save(sys.argv[sys.argv.index('--preview') + 1])
print('TRACKS', list(FEET))
