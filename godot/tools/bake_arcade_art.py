"""Draws the arcade games' pixel art (scripts/arcade_games.gd): assets/arcade/<game>_<thing>.png, for a 320x240 screen, one pixel per
art pixel. A strip holds its frames side by side. Shapes are placed by hand; `tone` shades them with a short ramp of colours and a
4x4 dither, light from the top left (the moon side), and `ink` puts the dark outline round a sprite.
Run from godot/: python tools/bake_arcade_art.py [cocoa sled pancake star shared]   (needs Pillow and numpy; the PNGs are committed)"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

W, H = 320, 240
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'arcade')
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + .5) / 16
INK = '#1b1230'


def rgb(h, a=255):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (a,)


class Art:
    """A picture: `a` is height x width x RGBA."""
    def __init__(s, w, h, fill=None):
        s.w, s.h = w, h
        s.a = np.zeros((h, w, 4), np.uint8)
        if fill:
            s.a[:] = rgb(fill)
        s.y, s.x = np.mgrid[0:h, 0:w].astype(float)

    def put(s, mask, c):
        s.a[mask] = rgb(c)
        return s

    def tone(s, mask, value, ramp, dither=.8):
        """`value` 0..1 (dark to light) picks from the ramp (dark to light); the dither mixes neighbours."""
        d = np.tile(BAYER, (s.h // 4 + 1, s.w // 4 + 1))[:s.h, :s.w]
        i = np.clip(np.floor(value * (len(ramp) - 1) + .5 + (d - .5) * dither), 0, len(ramp) - 1).astype(int)
        s.a[mask] = np.array([rgb(c) for c in ramp], np.uint8)[i][mask]
        return s

    def ell(s, cx, cy, rx, ry):
        return ((s.x - cx) / rx) ** 2 + ((s.y - cy) / ry) ** 2 <= 1

    def rect(s, x, y, w, h):
        return (s.x >= x) & (s.x < x + w) & (s.y >= y) & (s.y < y + h)

    def poly(s, pts):
        im = Image.new('1', (s.w, s.h))
        ImageDraw.Draw(im).polygon([tuple(p) for p in pts], fill=1)
        return np.array(im)

    def ball(s, cx, cy, rx, ry, ramp, dither=.8):
        """A round thing lit from the top left."""
        m = s.ell(cx, cy, rx, ry)
        nx, ny = (s.x - cx) / rx, (s.y - cy) / ry
        nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1))
        return s.tone(m, np.clip(.12 + .88 * (-.5 * nx - .62 * ny + .6 * nz), 0, 1), ramp, dither)

    def paste(s, o, x, y):
        im = Image.fromarray(s.a)
        im.alpha_composite(o if isinstance(o, Image.Image) else Image.fromarray(o.a), (max(int(x), 0), max(int(y), 0)),
                           (max(-int(x), 0), max(-int(y), 0)))
        s.a = np.array(im)
        return s

    def glow(s, cx, cy, r, c, k=.5):
        """Light on what is already there, in three stepped rings."""
        d = np.hypot(s.x - cx, (s.y - cy))
        b = np.tile(BAYER, (s.h // 4 + 1, s.w // 4 + 1))[:s.h, :s.w]
        f = np.clip(np.floor((1 - d / r) * 4 + b), 0, 4) / 4 * k
        on = s.a[..., 3] > 0
        f = (f * on)[..., None]
        s.a[..., :3] = np.clip(s.a[..., :3] * (1 - f * .35) + np.array(rgb(c)[:3]) * f, 0, 255).astype(np.uint8)
        return s

    def ink(s, c=INK):
        on = s.a[..., 3] > 0
        p = np.pad(on, 1)
        near = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
        s.a[near & ~on] = rgb(c)
        return s

    def save(s, name):
        Image.fromarray(s.a).save(os.path.join(OUT, name + '.png'), optimize=True)


def strip(frames, name):
    a = Art(sum(f.w for f in frames), frames[0].h)
    a.a = np.concatenate([f.a for f in frames], axis=1)
    a.save(name)


def wave(x, seed, sizes):
    """A smooth uneven line: sines of these (length, height)s."""
    r = np.random.default_rng(seed)
    return sum(h * np.sin(x * 2 * np.pi / l + r.random() * 6.3) for l, h in sizes)


# ---- lettering: 5x7 letters, doubled twice with their corners rounded (Scale2x), then lit, set on a thick base and outlined
GLYPHS = {'A': '01110 11011 11011 11111 11011 11011 11011', 'C': '01111 11011 11000 11000 11000 11011 01111', 'D': '11110 11011 11011 11011 11011 11011 11110',
          'E': '11111 11000 11000 11110 11000 11000 11111', 'G': '01111 11000 11000 11011 11011 11011 01111', 'H': '11011 11011 11011 11111 11011 11011 11011',
          'K': '11011 11011 11110 11100 11110 11011 11011', 'L': '11000 11000 11000 11000 11000 11000 11111', 'M': '10001 11011 11111 11111 10101 10001 10001',
          'N': '10011 11011 11011 11111 11111 11011 11001', 'O': '01110 11011 11011 11011 11011 11011 01110', 'P': '11110 11011 11011 11110 11000 11000 11000',
          'R': '11110 11011 11011 11110 11110 11011 11011', 'S': '01111 11000 11000 01110 00011 00011 11110', 'T': '11111 01110 01110 01110 01110 01110 01110',
          'V': '11011 11011 11011 11011 11011 01110 00100', 'W': '10001 10001 10101 11111 11111 11011 10001', ' ': '00000 ' * 7}


def scale2x(m):
    p = np.pad(m, 1)
    e, b, h, d, f = p[1:-1, 1:-1], p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    o = np.zeros((m.shape[0] * 2, m.shape[1] * 2), bool)
    ok = (b != h) & (d != f)
    o[::2, ::2] = np.where(ok & (d == b), d, e)
    o[::2, 1::2] = np.where(ok & (b == f), f, e)
    o[1::2, ::2] = np.where(ok & (d == h), d, e)
    o[1::2, 1::2] = np.where(ok & (h == f), f, e)
    return o


def lettering(lines, ramps, base, snow=False, k=2):
    """`lines` one under the other, each with its own ramp (dark to light)."""
    rows = []
    for t in lines:
        m = np.zeros((7, 0), bool)
        for ch in t:
            g = np.array([[c == '1' for c in r] for r in GLYPHS[ch].split()])
            m = np.hstack([m, np.pad(g[:, :2 if ch == ' ' else 5], ((0, 0), (0, 1)))])
        m = m[:, :-1]
        for _ in range(k):
            m = scale2x(m)
        rows.append(m)
    step = rows[0].shape[0] + 6
    wide = max(m.shape[1] for m in rows)
    a = Art(wide + 10, step * len(rows) + 8)
    full = np.zeros((a.h, a.w), bool)
    for i, m in enumerate(rows):
        x, y = 5 + (wide - m.shape[1]) // 2, 4 + i * step
        full[y:y + m.shape[0], x:x + m.shape[1]] |= m
    for d in range(4, 0, -1):   # the thickness under the letters
        a.put(np.roll(full, d, 0), base)
    for i, m in enumerate(rows):
        y = 4 + i * step
        band = (a.y >= y) & (a.y < y + m.shape[0])
        a.tone(full & band, 1 - (a.y - y) / m.shape[0], ramps[i], .6)
        a.put(full & band & ~np.roll(full, 1, 0), ramps[i][-1])                      # the lit top edge
        a.put(full & band & ~np.roll(full, -1, 0), ramps[i][0])
        if snow:   # snow lying on top of each letter, thicker in places
            top = full & band & ~np.roll(full, 1, 0) & (a.y < y + 3)
            deep = 3 + (np.sin(np.arange(a.w) * .9 + i) > .2) + (np.sin(np.arange(a.w) * .37 + i * 2) > .5)
            for d in range(-2, 5):
                on = np.roll(top, d, 0) & (d < deep - 1)[None, :]
                a.put(on, '#ffffff' if d < 1 else '#dbe8ff' if d < 3 else '#a9bdf0')
    a.ink().ink()
    return a


def shared():
    lettering(['GAME OVER'], [['#c22a5c', '#ff4f7d', '#ff8d8d', '#ffd0a8']], '#5a1440').save('over')
    # the card behind the score: a big paper ticket with bitten corners and a row of punched holes
    c = Art(188, 112)
    body = c.rect(1, 1, 186, 110)
    for x in (1, 186):
        for y in (1, 110):
            body &= ~c.ell(x, y, 8, 8)
    c.tone(body, .9 - .5 * c.y / 112, ['#241a4a', '#2c2258', '#382c6c'], 1)
    inner = c.rect(6, 6, 176, 100)
    for x in (6, 181):
        for y in (6, 105):
            inner &= ~c.ell(x, y, 8, 8)
    e = inner & ~(np.roll(inner, 1, 0) & np.roll(inner, -1, 0) & np.roll(inner, 1, 1) & np.roll(inner, -1, 1))
    c.put(e & ~c.rect(8, 0, 172, 12), '#ffc65c')   # open at the top: GAME OVER hangs there
    c.put(body & c.rect(14, 74, 160, 1) & (c.x % 6 < 3), '#6f5fb0')
    c.ink('#0d0820').save('card')
    t = Art(22, 14)   # one prize ticket
    m = t.rect(1, 1, 20, 12) & ~t.ell(1, 6.5, 2, 2) & ~t.ell(20, 6.5, 2, 2)
    t.tone(m, 1 - t.y / 14, ['#e08a2a', '#ffb83c', '#ffdc7a'], .5).put(t.rect(5, 2, 1, 10) & (t.y % 2 == 0), '#b8621c').put(t.rect(16, 2, 1, 10) & (t.y % 2 == 0), '#b8621c')
    star(t, 10.5, 6.5, 4, '#b8431c')
    t.ink().save('ticket')
    p = Art(104, 24)   # the plate behind PRESS E
    m = p.rect(1, 3, 102, 18) | p.rect(3, 1, 98, 22) | p.rect(2, 2, 100, 20)
    p.tone(m, 1 - p.y / 24, ['#241a4a', '#2c2258', '#43357e'], .6)
    q = p.rect(4, 4, 96, 16)
    p.put(q & ~p.rect(5, 5, 94, 14), '#ffc65c').ink('#0d0820').save('press')


def star(a, cx, cy, r, c):
    an = -np.pi / 2 + np.arange(10) * np.pi / 5
    rr = np.where(np.arange(10) % 2 == 0, r, r * .45)
    a.put(a.poly(np.stack([cx + np.cos(an) * rr, cy + np.sin(an) * rr], 1).round(1).tolist()), c)


# ---- scenery the winter games share
def sky(a, ramp, bottom):
    a.tone(np.ones((a.h, a.w), bool), a.y / bottom, ramp, 1)


def ridge(a, base, seed, sizes, lit, shade, snow=None, snow_deep=0, lean=.55):
    """A mountain range: slopes facing the moon are lit, the far sides in shade, snow on the tops."""
    x = np.arange(-300, a.w + 300)
    top = base + wave(x, seed, sizes) + 3 * np.abs(wave(x, seed + 1, [(640 / 28, 1), (640 / 58, .6)]))
    d = a.y - top[(a.x + 300).astype(int)]
    zig = 5 * np.sin(d * .33 + a.x * np.pi / 160) + 3 * np.sin(d * .9)
    at = np.clip(a.x + 300 + zig + d * lean, 0, len(x) - 9).astype(int)
    face = (top[at + 8] - top[at]) < 0
    m = d >= 0
    a.put(m & face, lit).put(m & ~face, shade)
    if snow:
        cap = m & (d < snow_deep + 6 * np.sin(a.x * np.pi / 6.4) + 5 * np.sin(a.x * np.pi / 16 + 1) + (base - top[(a.x + 300).astype(int)]) * .5)
        a.put(cap & face, snow[0]).put(cap & ~face, snow[1])
    return top[300:300 + a.w]


GREEN = ['#0d2230', '#123039', '#194540', '#25594a']
SNOW = ['#5a62a8', '#7f8ccb', '#aebce8', '#d6e1fa', '#f4f8ff']


def pine(h, seed, snow=True, ramp=GREEN):
    """A spruce: drooping tiers, uneven, snow along the top of each."""
    r = np.random.default_rng(seed)
    w = int(h * .62) | 1
    a = Art(w + 4, h + 3)
    c = (w + 4) // 2
    a.put(a.rect(c - 1, h - 4, 3, 5), '#2c1c2a')
    tiers = max(3, h // 8)
    y0 = 1.
    for k in range(tiers):
        y1 = 1 + (h - 5) * (k + 1) / tiers + 1
        ww = 2 + (w / 2 - 1) * ((k + 1) / tiers) ** .9 + r.uniform(-1, 1)
        top = max(1., y0 - 3 - k * .4)
        f = np.clip((a.y - top) / (y1 - top), 0, 1)
        edge = ww * f ** .8 + np.where((a.x + k) % 3 == 0, -1, 0) * (f > .6)
        dx = a.x - c
        m = (np.abs(dx) <= edge) & (a.y >= top) & (a.y <= y1 + np.where(a.x % 4 < 2, 0, -1))
        a.tone(m, .62 - .38 * dx / (ww + 1) - .45 * f + .1, ramp, .7)
        if snow:
            s = m & (np.abs(dx) > edge - 1 - 2.2 * (dx < 0) - r.uniform(0, 1)) & (f > .25) & (f < .92)
            a.put(s, SNOW[3]).put(s & (dx > 0), SNOW[1])
        y0 = y1
    if snow:
        a.put((np.abs(a.x - c) <= 1) & (a.y >= 1) & (a.y <= 3) & (a.a[..., 3] > 0), SNOW[4])
    return a.ink('#0a1526')


def house(w, h, roof, wall, seed, chimney=True, lights='ww'):
    """A timber house under thick snow, its windows lit. `lights`: one letter a window, w lit, d dark, o the door."""
    a = Art(w + 12, h + roof + 14)
    x0, y0 = 6, 10 + roof
    dark, mid, light = wall
    if chimney:
        cx = x0 + int(w * .72)
        a.put(a.rect(cx, 5, 7, roof), '#5d3340').put(a.rect(cx, 5, 2, roof), '#8a4c50').put(a.rect(cx, 8, 7, 1), '#40222e').put(a.rect(cx, 12, 7, 1), '#40222e')
        a.put(a.rect(cx - 1, 3, 9, 3), SNOW[4]).put(a.rect(cx - 1, 5, 9, 1), SNOW[2])
    a.put(a.rect(x0, y0, w, h), mid).put(a.rect(x0, y0, w, h) & (a.y % 4 == 0), dark).put(a.rect(x0, y0, 2, h), light).put(a.rect(x0 + w - 3, y0, 3, h), dark)
    a.put(a.rect(x0, y0, w, 3), dark)
    n = len(lights)
    for i, l in enumerate(lights):
        wx = x0 + int((i + .5) * w / n)
        if l == 'o':
            a.put(a.rect(wx - 4, y0 + h - 13, 8, 13), '#3a1c26').put(a.rect(wx - 3, y0 + h - 12, 6, 12), '#a33a34').put(a.rect(wx - 3, y0 + h - 12, 1, 12), '#d65a44').put(a.rect(wx - 1, y0 + h - 10, 3, 3), '#ffd98a').put(a.rect(wx + 1, y0 + h - 6, 1, 1), '#ffd98a')
            continue
        a.put(a.rect(wx - 5, y0 + 4, 10, 10), '#3a1c26')
        p = a.rect(wx - 4, y0 + 5, 8, 8)
        if l == 'w':
            a.tone(p, 1.1 - np.hypot(a.x - wx + .5, a.y - y0 - 9) / 9, ['#e8862e', '#ffb648', '#ffdd80', '#fff3bd'], .5)
        else:
            a.put(p, '#2b3266').put(p & (a.x + a.y - wx - y0 < 6), '#46539a')
        a.put(a.rect(wx - 1, y0 + 5, 1, 8), '#6b3a30').put(a.rect(wx - 4, y0 + 8, 8, 1), '#6b3a30')
        a.put(a.rect(wx - 6, y0 + 13, 12, 2), SNOW[4]).put(a.rect(wx - 6, y0 + 14, 12, 1), SNOW[2])
    # the roof: snow with a soft uneven lower edge, blue in the shade of the far side
    c = x0 + w / 2
    f = (a.y - 9) / roof
    half = np.clip(f, 0, 1) * (w / 2 + 5) + 1
    m = (np.abs(a.x - c + .5) <= half) & (a.y >= 9) & (a.y < 9 + roof + 3 + 1.5 * np.sin(a.x * .8 + seed))
    a.put(m & (a.y > 6 + roof), '#4a2a3a')
    s = m & (a.y < 9 + roof + 1.4 * np.sin(a.x * .8 + seed))
    a.tone(s, .98 - .5 * (a.x - c) / (w / 2 + 5) * (a.x > c) - .22 * f, SNOW, .8)
    a.put(m & ~s & (a.x % 5 == seed % 5), SNOW[3])   # icicles off the eaves
    return a.ink('#160f2c')


def church():
    a = Art(48, 92)
    w3 = ('#4b3654', '#6d5170', '#8f7088')
    a.put(a.rect(16, 40, 16, 50), w3[1]).put(a.rect(16, 40, 3, 50), w3[2]).put(a.rect(28, 40, 4, 50), w3[0]).put(a.rect(16, 40, 16, 50) & (a.y % 5 == 0), w3[0])
    a.put(a.ell(24, 53, 4, 5) & (a.y < 60) | a.rect(20, 53, 8, 6), '#2a1838').put(a.ell(24, 53, 3, 4) | a.rect(21, 53, 6, 5), '#ffc860').put(a.rect(24, 50, 1, 8), '#8a4a30')
    a.put(a.rect(20, 76, 8, 14), '#3a1c26').put(a.rect(21, 77, 6, 13), '#8a3a34')
    f = (a.y - 8) / 34
    m = (np.abs(a.x - 23.5) <= f * 11) & (a.y >= 8) & (a.y < 42)
    a.tone(m, .95 - .06 * (a.x - 20) - .1 * f, SNOW, .7)
    a.put(a.rect(23, 1, 2, 9), '#ffd98a').put(a.rect(21, 3, 6, 2), '#ffd98a')
    return a.ink('#160f2c')


# ---- Cocoa Catch
RED = ['#5e1230', '#8c1c34', '#bd2c36', '#e0483e', '#ff7a5a']


def mug(full, crack=False):
    """The mug from the front, a little from above; `full` 0..6 marshmallows heaped in it."""
    a = Art(64, 52)
    cx, top, bot = 28., 24., 46.
    h = a.ell(48, 34, 9, 9) & ~a.ell(48, 34, 4.6, 5)    # handle
    a.tone(h, .9 - (a.y - 25) / 22, RED, .6)
    half = 20 - 2.2 * ((a.y - top) / (bot - top)) ** 2
    body = (np.abs(a.x - cx) <= half) & (a.y >= top) & (a.y <= bot) | (a.ell(cx, bot - 1, 17.6, 4) & (a.y > bot - 2))
    nx = (a.x - cx) / 20
    v = np.clip(.95 - .75 * np.abs(nx + .42) ** 1.4 - .12 * (a.y - top) / 22, 0, 1)
    a.tone(body, v, RED, .7)
    curve = a.y - 3.4 * np.sqrt(np.clip(1 - nx ** 2, 0, 1))   # bands follow the round of the mug
    knit = body & (curve > 29) & (curve < 39)
    a.tone(knit, v, ['#8c7f9c', '#c3b3bd', '#eadfd6', '#fff8ea', '#ffffff'], .5)
    u = np.round(np.arcsin(np.clip(nx, -1, 1)) * 12.5)
    for k in range(-3, 4):   # a row of little trees knitted round it
        for i, wd in enumerate((0, 1, 2, 1, 2, 3)):
            a.put(knit & (np.abs(u - k * 9) <= wd) & (np.floor(curve) == 31 + i), '#2f6a52')
    a.put(knit & ((np.floor(curve) == 29) | (np.floor(curve) == 38)), '#bd2c36')
    a.put(a.ell(cx, top, 20.6, 5.4), RED[4]).put(a.ell(cx, top + .8, 20.6, 5) & (a.x > cx + 4), RED[2])
    a.put(a.ell(cx, top, 18, 3.8), '#3a1a24')
    a.tone(a.ell(cx, top + .7, 17, 3), .5 + (cx - a.x) / 34, ['#5a2c24', '#7d4230', '#a8623e'], .7)
    a.put(a.rect(cx - 13, 28, 2, 15) & body & ~knit, '#ffd0a8')
    for i, (x, y) in enumerate([(20, 23), (36, 23), (28, 24.5), (24, 18.5), (33, 18), (28, 13)][:full]):
        marsh(a, x, y, 7, 5.4, i * .5)
    if crack:
        z = [(20, 24), (24, 29), (21, 33), (27, 38), (24, 43), (28, 48)]
        im = Image.fromarray(a.a)
        d = ImageDraw.Draw(im)
        d.line(z, fill=rgb('#2a0c1e'), width=2)
        d.line([(27, 38), (34, 35), (37, 39)], fill=rgb('#2a0c1e'), width=1)
        a.a = np.array(im)
    return a.ink()


def marsh(a, cx, cy, rx, ry, lean=0.):
    """A fat marshmallow: a soft barrel with a paler top."""
    c, s = np.cos(lean), np.sin(lean)
    u, v = (a.x - cx) * c + (a.y - cy) * s, -(a.x - cx) * s + (a.y - cy) * c
    m = (np.abs(u / rx) ** 3 + np.abs(v / ry) ** 3) <= 1
    e = (np.abs(u / (rx + 1)) ** 3 + np.abs(v / (ry + 1)) ** 3) <= 1
    a.put(e & ~m & (a.a[..., 3] > 0), '#a07890')
    a.tone(m, np.clip(.72 - .3 * (a.x - cx) / rx - .4 * (a.y - cy) / ry, 0, 1), ['#c79bb0', '#e8c3c4', '#fbe4d8', '#fff6ec', '#ffffff'], .6)
    a.put(m & ((u / (rx * .62)) ** 2 + ((v + ry * .5) / (ry * .26)) ** 2 <= 1), '#ffffff')


def cane(turn):
    n = 26
    a = Art(n, n)
    c, s = np.cos(turn), np.sin(turn)
    X, Y = a.x - n / 2 + .5, a.y - n / 2 + .5
    u, v = X * c + Y * s, -X * s + Y * c
    stick = (np.abs(u + 3) <= 2.1) & (v >= -4) & (v <= 10)
    r = np.hypot(u - 1, v + 4)
    hook = (np.abs(r - 4) <= 2.1) & (v < -4)
    tip = (np.abs(u - 5) <= 2.1) & (v >= -4) & (v <= -1)
    along = np.where(hook, np.arctan2(v + 4, u - 1) * 4 - 9, np.where(tip, 9 + v, v - 1 + u))
    m = stick | hook | tip
    a.put(m, '#fff6ec').put(m & (np.floor(along / 3) % 2 == 0), '#e0483e')
    edge = m & ~np.roll(np.roll(m, -1, 0), -1, 1)
    a.put(edge & (np.floor(along / 3) % 2 == 0), '#8c1c34').put(edge & (np.floor(along / 3) % 2 != 0), '#c9a9bd')
    return a.ink()


def icicle(glint):
    a = Art(18, 34)
    f = np.clip((a.y - 3) / 28, 0, 1)
    half = 6.2 * (1 - f) ** .8 + .8 * np.sin(a.y * .9) * (1 - f)
    m = (np.abs(a.x - 8.5) <= half) & (a.y >= 3) & (a.y <= 31)
    a.tone(m, .8 - .5 * (a.x - 8.5) / 6 - .15 * f, ['#3d5fb0', '#5f93dc', '#93cdf6', '#cdf0ff', '#ffffff'], .6)
    a.put(m & (np.abs(a.x - 6) < 1) & (a.y > 6) & (a.y < 20), '#ffffff')
    a.put(m & (np.abs(a.y - 6 - glint * 7 - (a.x - 8) * .6) < 1.4), '#ffffff')
    return a.ink('#1b2358')


def cocoa():
    b = Art(W, H)
    sky(b, ['#0e1033', '#141742', '#1d2055', '#2b2a69', '#40387e', '#5e4a90', '#87609c', '#b87d9f', '#e3a49c'], 196)
    r = np.random.default_rng(3)
    for _ in range(70):
        x, y = r.integers(0, W), int(r.random() ** 1.6 * 110)
        b.a[y, x] = rgb(['#5a62a8', '#aebce8', '#f4f8ff'][r.integers(0, 3)])
    b.glow(252, 42, 58, '#8f86d8', .34)
    b.ball(252, 42, 17, 17, ['#cbb6c8', '#e9d8cf', '#fbf0d8', '#fffbe9'], .7)
    for x, y, q in ((246, 38, 4), (257, 47, 3), (258, 34, 2), (247, 50, 2)):
        b.put(b.ell(x, y, q, q * .8), '#e2cfc9').put(b.ell(x + .6, y + .6, q - 1, q * .8 - 1), '#efe0d2')
    ridge(b, 128, 5, [(170, 16), (83, 11), (41, 5)], '#5a4f94', '#3e3a7c', ('#c2b4e0', '#7f78bb'), 12)
    ridge(b, 152, 12, [(120, 9), (57, 6)], '#393a77', '#2b2d64', ('#8a8ccc', '#565a9f'), 3)
    for k in range(46):   # the wood behind the village
        x, h = k * 7.3 - 6 + r.uniform(-3, 3), r.integers(17, 36)
        b.paste(pine(int(h), k, k % 2 == 0, ['#12193f', '#182449', '#1f3152', '#29405c']), x, 176 - h + r.integers(-3, 4))
    hill = 170 + wave(b.x, 21, [(260, 5), (110, 3)])
    b.tone(b.y >= hill, 1 - (b.y - hill) / 60 + .1 * wave(b.x + b.y, 4, [(90, 1)]), SNOW[:4], 1)
    for a, x, y in ((church(), 138, 93), (house(38, 20, 17, ('#4b2a35', '#6e3e40', '#96584c'), 1, True, 'wd'), 92, 130),
                    (house(34, 19, 16, ('#2f3560', '#454d80', '#6470a4'), 3, True, 'dw'), 184, 131), (house(52, 24, 21, ('#5b2f30', '#85483c', '#b06a4c'), 2, True, 'wow'), 24, 136),
                    (house(56, 25, 22, ('#3b2c48', '#5a4460', '#80647c'), 4, True, 'wow'), 230, 129)):
        b.paste(a, x, y)
    near = 188 + wave(b.x, 30, [(210, 5), (77, 2.5)])
    b.tone(b.y >= near, .97 - (b.y - near) / 70 + .06 * wave(b.x * .7 + b.y * 2, 8, [(70, 1)]), SNOW, 1)
    for x, y in ((52, 196), (77, 198), (262, 197), (237, 200)):   # window light lying on the snow
        lit = b.ell(x, y, 13, 4) & (b.y >= near)
        b.tone(lit, 1 - np.hypot((b.x - x) / 13, (b.y - y) / 4), ['#d8b7c4', '#ffd9a6', '#ffe9b8'], 1)
    for a, x, y in ((pine(58, 90), -10, 146), (pine(44, 91), 13, 163), (pine(62, 92), 292, 142), (pine(40, 93), 278, 168)):
        b.paste(a, x, y)
    for x in (144, 228):   # two lamps on the lane
        b.put(b.rect(x, 172, 2, 30), '#1d1534').put(b.rect(x - 1, 200, 4, 2), '#1d1534').put(b.rect(x - 3, 163, 8, 9), '#1d1534').put(b.rect(x - 2, 164, 6, 7), '#ffe08a').put(b.rect(x - 4, 161, 10, 2), SNOW[4])
        b.glow(x + 1, 168, 26, '#ff9a4a', .55)
    for x, y in ((52, 170), (77, 170), (110, 160), (255, 163), (292, 163), (212, 160), (162, 149)):
        b.glow(x, y, 16, '#ff8a3a', .3)
    # the porch rail the mug slides along: a thick log plank under snow
    b.put(b.rect(0, 226, W, 14), '#4a2632')
    b.tone(b.rect(0, 228, W, 12), .8 - (b.y - 228) / 14 + .3 * np.sin(b.y * 1.9 + wave(b.x, 6, [(130, 2.2), (47, 1)])), ['#4a2632', '#6b3a36', '#8e523e', '#b1714c'], .5)
    b.put(b.rect(0, 239, W, 1), '#2a1428')
    lip = 229 + 1.6 * np.sin(b.x * .21) + 1.2 * np.sin(b.x * .083 + 2)
    b.put((b.y >= 224) & (b.y <= lip), SNOW[4]).put((b.y > lip - 2) & (b.y <= lip), SNOW[2]).put((b.y > lip) & (b.y <= lip + 1), '#341a2c')
    b.save('cocoa_bg')
    strip([mug(k) for k in range(7)] + [mug(3, True)], 'cocoa_mug')
    fr = []
    for k in range(4):
        a = Art(22, 22)
        marsh(a, 10.5, 10.5, 7.4, 6.2, k * np.pi / 4)
        fr.append(a.ink())
    strip(fr, 'cocoa_marsh')
    strip([cane(k * np.pi / 4) for k in range(8)], 'cocoa_cane')
    strip([icicle(k) for k in range(4)], 'cocoa_ice')
    a = Art(22, 20)   # a life: a tiny mug, a marshmallow poking out
    a.put(a.ell(14.5, 11.5, 5, 4.6), RED[2]).put(a.ell(15, 11.5, 2.4, 2.2), INK).put(a.rect(7, 2, 5, 5), '#ffffff').put(a.rect(10, 3, 2, 4), '#e8c3c4')
    a.put(a.rect(2, 6, 12, 12) & ~(a.rect(2, 17, 1, 1) | a.rect(13, 17, 1, 1)), RED[3]).put(a.rect(2, 6, 2, 11), RED[4]).put(a.rect(11, 6, 3, 11), RED[1]).put(a.rect(2, 6, 12, 1), RED[4]).put(a.rect(3, 7, 10, 1), '#5a2c24')
    a.put(a.rect(2, 10, 12, 4), '#fff8ea').put(a.rect(11, 10, 3, 4), '#c3b3bd').put(a.rect(5, 11, 1, 2) | a.rect(9, 11, 1, 2) | a.rect(4, 12, 3, 1) | a.rect(8, 12, 3, 1), '#2f6a52')
    a.ink().save('cocoa_life')
    lettering(['COCOA', 'CATCH'], [['#c4552e', '#f08a3c', '#ffc45c', '#fff0b0'], ['#a8243c', '#de4442', '#ff8462', '#ffd0a0']], '#4a1838', True).save('cocoa_logo')


# ---- Sled Hop: the slopes at sunset. The layers repeat every 640 pixels
DUSK = ['#3c2a68', '#6a4390', '#a869ac', '#eba6b6', '#ffe4cf']
PINK = ['#8a6cb4', '#b994cc', '#e2bcdc', '#fbdfe4', '#fff6ee']


def around(a, o, x, y):
    for k in (-a.w, 0, a.w):
        if -o.w < x + k < a.w:
            a.paste(o, x + k, y)


def rider(scarf, lift=0, sled=True, man=True):
    """The keeper-to-be on a red sled, going right. `lift`: arms up in the air."""
    a = Art(60, 52)
    if sled:
        a.put(a.rect(10, 46, 38, 2) | (np.abs(np.hypot(a.x - 47, a.y - 41) - 6) < 1.3) & (a.x > 46), '#c08a52').put(a.rect(10, 47, 38, 1), '#7c4a34')
        for x in (17, 29, 41):
            a.put(a.rect(x, 41, 2, 5), '#7c4a34')
        d = a.rect(9, 37, 38, 5) | a.poly([(44, 37), (52, 32), (54, 34), (47, 41)])
        a.tone(d, 1 - (a.y - 34) / 9, RED[1:], .5)
    if man:
        blue = ['#1f2f6c', '#2c4a9c', '#3f6cc8', '#74a0ea']
        a.tone(a.poly([(21, 36), (22, 31), (36, 31), (43, 34), (43, 37), (21, 37)]), 1 - (a.y - 30) / 9, ['#2a2348', '#40376a', '#5b5090'], .5)   # legs
        a.put(a.rect(41, 31, 5, 6), '#5a3428').put(a.rect(41, 31, 2, 6), '#8a5a3c')                              # boots
        coat = a.poly([(20, 35), (19, 25), (23, 18), (32, 18), (34, 25), (33, 35)])
        a.tone(coat, .95 - (a.x - 18) / 26 - (a.y - 18) / 40, blue, .6).put(a.rect(19, 33, 15, 2) & coat, '#fff0dc')
        arm = a.poly([(27, 21), (38, 13), (40, 16), (30, 26)] if lift else [(26, 22), (30, 21), (40, 28), (38, 31), (28, 27)])
        a.put(arm, blue[1]).put(arm & ~np.roll(arm, 1, 0), blue[3])
        hx, hy = (40, 13) if lift else (40, 30)
        a.ball(hx, hy, 3, 3, RED[1:], .4)
        a.ball(29, 12.5, 6.6, 6.4, ['#b46a5c', '#e09a7c', '#f8c6a2', '#ffe2c4'], .5)                              # face
        a.put(a.rect(32, 12, 2, 3), '#2a1838').put(a.rect(35, 14, 2, 2), '#f0a088').put(a.rect(31, 16, 3, 1), '#9a4a4c').put(a.rect(28, 15, 2, 1), '#f08a80')
        hat = a.ell(28, 9, 7.6, 7) & (a.y < 9)
        a.tone(hat, 1 - (a.x - 20) / 18, RED[1:], .6).put(a.rect(20, 8, 16, 3), '#fff0dc').put(a.rect(20, 10, 16, 1), '#d8b8b4')
        a.ball(25 - scarf % 2, 2.5, 2.8, 2.5, PINK[2:], .4)
        a.put(a.rect(23, 17, 11, 3), '#ffc84c').put(a.rect(23, 19, 11, 1), '#d8862e')
        n = {0: 0, 1: 2, 2: 7, 3: -7}[scarf]
        for x in range(3, 24):
            f = (24 - x) / 20
            y = 18 + n * f * f + 1.6 * np.sin(x * .6 + scarf * 2) * f
            a.put(a.rect(x, round(y), 1, 4), '#ffc84c').put(a.rect(x, round(y) + 3, 1, 1), '#d8862e')
            if x % 6 < 2:
                a.put(a.rect(x, round(y), 1, 4), '#e0483e')
    return a.ink()


def sled():
    lettering(['SLED', 'HOP'], [['#2b56b4', '#3f8ee0', '#74c8f8', '#d8f6ff'], ['#a8243c', '#de4442', '#ff8462', '#ffd0a0']], '#1c2460', True).save('sled_logo')
    b = Art(W, H)
    sky(b, ['#2c2060', '#472b7c', '#6e3b90', '#a04f98', '#d46c90', '#f59682', '#ffc47e', '#ffe8a4'], 172)
    b.glow(228, 118, 90, '#ffd070', .5).ball(228, 118, 21, 21, ['#ffd070', '#ffe9a0', '#fffbe0'], .6)
    r = np.random.default_rng(8)
    for _ in range(26):
        b.a[int(r.random() * 56), r.integers(0, W)] = rgb(['#a07cc4', '#ffe4cf'][r.integers(0, 2)])
    for x, y, w in ((50, 62, 46), (150, 40, 34), (272, 74, 40), (10, 98, 30), (120, 92, 26)):   # long evening clouds
        for i, (dx, dy, s) in enumerate(((0, 0, 1), (-w * .3, 3, .7), (w * .35, 4, .6))):
            m = b.ell(x + dx, y + dy, w * s, 3.6 * s + 1)
            b.tone(m, 1 - (b.y - y + 4) / 11, ['#8c4a98', '#c8689c', '#f59a98', '#ffd0a8'], .8)
    b.save('sled_bg')
    f = Art(640, H)
    ridge(f, 150, 6, [(320, 20), (160, 14), (80, 8), (640 / 14, 4)], '#a45a9c', '#6c3f88', ('#ffc6b0', '#a86aa8'), 16)
    f.save('sled_far')
    n = Art(640, H)
    ridge(n, 168, 15, [(640 / 3, 9), (640 / 7, 5)], '#5c3a80', '#482e70', ('#d890b4', '#7a4c92'), 2)
    n.tone(n.y >= 182 + wave(n.x, 5, [(320, 4), (128, 2)]), 1 - (n.y - 180) / 26, DUSK[1:4], 1)
    r = np.random.default_rng(2)
    for k in range(64):
        h = int(r.integers(22, 46))
        around(n, pine(h, k + 40, True, ['#1c1c40', '#1e2c48', '#234050', '#2f5654']), int(k * 10 + r.integers(-4, 5)), 190 - h + int(r.integers(-4, 4)))
    for a, x, y in ((house(44, 20, 19, ('#4b2a35', '#6e3e40', '#96584c'), 1, True, 'wow'), 120, 150), (house(34, 18, 16, ('#2f3560', '#454d80', '#6470a4'), 3, True, 'ww'), 380, 153)):
        around(n, a, x, y)
        n.glow(x + 24, y + 38, 22, '#ff9a4a', .35)
    for k, (x, h) in enumerate(((30, 60), (92, 48), (186, 66), (262, 52), (338, 58), (438, 68), (505, 50), (586, 62))):
        around(n, pine(h, k + 7), x, 194 - h)
    on = n.a[..., 3] > 0   # the low sun warms it all, and haze sets it back behind the rocks
    n.a[on, :3] = np.clip(n.a[on, :3] * np.array([.8, .74, .62]) + np.array([34, 24, 34]), 0, 255).astype(np.uint8)
    n.save('sled_near')
    g = Art(640, 48)
    top = 3 + .8 * wave(g.x, 3, [(128, 1), (640 / 11, .8)])
    m = g.y >= top
    g.tone(m, .98 - (g.y - 3) / 58 + .05 * wave(g.x + g.y * 3, 9, [(160, 1), (64, 1)]), PINK, .9).put(m & (g.y < top + 1.5), '#fff6ee')
    r = np.random.default_rng(5)
    for _ in range(34):   # ripples in the snow
        x, y, w = r.integers(0, 640), r.integers(12, 46), r.integers(8, 26)
        g.put((((g.x - x) % 640) < w) & (g.y == y), PINK[1]).put((((g.x - x - 2) % 640) < w - 3) & (g.y == y - 1), PINK[4])
    for _ in range(12):   # grass poking out
        x, y = r.integers(4, 634), r.integers(14, 42)
        for dx, h in ((-2, 3), (0, 6), (2, 4)):
            g.put(g.rect(x + dx, y - h, 1, h), '#7c4a5c')
    g.save('sled_ground')
    strip([rider(0), rider(1), rider(2, 1), rider(3, 1)], 'sled_rider')
    strip([rider(0, man=False), rider(1, 1, sled=False)], 'sled_apart')
    a = Art(28, 24)
    m = a.poly([(3, 22), (4, 12), (9, 5), (17, 3), (23, 9), (25, 22)])
    a.tone(m, .95 - (a.x - 4) / 34 - (a.y - 4) / 36, ['#3a2c50', '#5a4a70', '#857494', '#b8a2b4'], .7).put(m & (np.abs(a.x - 15 + (a.y - 10) * .5) < 1) & (a.y > 12), '#3a2c50')
    s = m & (a.y < 9 + 1.6 * np.sin(a.x * .9))
    a.tone(s, .9 - (a.x - 12) / 40, PINK[1:], .5).ink().save('sled_rock')
    a = Art(36, 22)
    m = a.rect(4, 7, 24, 12)
    a.tone(m, 1 - (a.y - 6) / 14 + .15 * np.sin(a.y * 2.2 + np.sin(a.x * .4)), ['#3e2230', '#643640', '#8c5046', '#b0704e'], .5)
    a.put(a.ell(28, 13, 5, 6.5), '#643640').put(a.ell(28, 13, 4, 5.4), '#f0bc7c').put(a.ell(28, 13, 2.8, 3.8) & ~a.ell(28, 13, 2, 2.8), '#b87848').put(a.ell(28, 13, 1, 1.4), '#b87848')
    s = (a.x >= 3) & (a.x < 29) & (a.y >= 4) & (a.y < 8 + 1.4 * np.sin(a.x * .8))
    a.tone(s, 1 - (a.y - 4) / 8, PINK[2:], .4).put(a.rect(10, 1, 3, 5), '#643640').put(a.rect(10, 1, 3, 2), PINK[4]).ink().save('sled_log')
    strip([spin(k) for k in range(6)], 'sled_star')


def spin(k):
    """A gold star turning round: narrower, then its darker back edge."""
    a = Art(24, 24)
    f = abs(np.cos(k * np.pi / 6))
    f = max(f, .22)
    an = -np.pi / 2 + np.arange(10) * np.pi / 5
    rr = np.where(np.arange(10) % 2 == 0, 9.6, 4.9)
    pts = lambda dx, q: [(12 + dx + np.cos(t) * r * f * q, 12.6 + np.sin(t) * r * q) for t, r in zip(an, rr)]
    a.put(a.poly(pts(2 * (1 - f), 1)), '#c4642a')
    m = a.poly(pts(0, 1))
    a.tone(m, .95 - (a.x - 6) / 34 - (a.y - 4) / 34, ['#e08a2a', '#ffb83c', '#ffdc5a', '#fff6b8'], .5)
    a.put(a.poly(pts(-1, .5)) & m, '#fff6b8')
    return a.ink('#5a2440')


# ---- Pancake Tower: a log kitchen, taller than the screen (the view climbs with the stack)
BAKE = ['#7a3a24', '#a8562c', '#d2843c', '#eeb25c', '#ffd98c', '#fff0bc']


def cake(w):
    """A fluffy pancake `w` wide: browned top with a pale rim, a soft side."""
    a = Art(128, 24)
    c, rx = 64., w / 2 + .5
    ry = min(4.6, 1.2 + rx * .3)
    q = min(rx, 7)
    dx = np.abs(a.x - c + .5)
    edge = np.clip((dx - (rx - q)) / q, 0, 1)
    side = (dx <= rx) & (a.y >= 7 + ry * edge * .3) & (a.y <= 19.5 - 5 * edge ** 2.4)
    a.tone(side, .92 - (a.y - 8) / 15 - .18 * (a.x > c) * dx / rx + .06 * np.sin(a.x * .9), ['#c47a40', '#eeb25c', '#ffdf9c', '#fff2c8'], .7)
    a.put(side & (a.y > 17.4 - 5 * edge ** 2.4), BAKE[1])
    d = ((a.x - c + .5) / rx) ** 2 + ((a.y - 7) / ry) ** 2
    a.put(d <= 1, BAKE[4]).tone(d <= .78, .75 - .3 * (a.x - c) / rx + .12 * np.sin(a.x * .7 + a.y * 2), BAKE[1:5], .8).put((d <= 1) & (d > .8) & (a.y < 6), BAKE[5])
    return a.ink('#40182a')


def syrup(w):
    a = Art(128, 24)
    c, rx = 64., w * .4
    if w < 14:
        return a
    ry = min(3.4, 1 + rx * .3)
    m = a.ell(c, 7, rx, ry)
    for i, f in enumerate((-.8, -.35, .15, .55, .85)):   # drips over the front edge
        x, l = round(c + rx * f), (6, 9, 5, 10, 4)[i]
        y = 7 + ry * np.sqrt(max(0, 1 - f * f)) - 1
        if abs(f) < .5 or w > 40:
            m |= a.rect(x - 1, y, 3, l) | a.ell(x, y + l, 2, 2)
    a.tone(m, .8 - .4 * (a.x - c) / rx - (a.y - 6) / 26, ['#5a1e1a', '#8a3418', '#bf5a1c', '#ee9430'], .6)
    a.put(m & ~np.roll(m, 1, 0) & (a.x < c), '#ffd08a')
    return a


def pancake():
    lettering(['PANCAKE', 'TOWER'], [['#a8552a', '#d98a3c', '#f6bd62', '#fff0b8'], ['#8a3a2a', '#c4603a', '#ee9450', '#ffd890']], '#4a2020').save('pancake_logo')
    T = 440
    b = Art(W, T)
    logs = ['#2c1626', '#43212e', '#5e3036', '#7a433e', '#945a48']
    row = (b.y + 4) % 22
    b.tone(b.y >= 0, .86 - np.abs(row - 8) / 15 + .12 * np.sin(b.y * 1.7 + 2.5 * np.sin(b.x * .02 + np.floor((b.y + 4) / 22) * 2)), logs, .8)
    b.put(row >= 20, '#1f0f1e')
    r = np.random.default_rng(6)
    for _ in range(40):
        x, y = r.integers(4, W - 4), r.integers(0, T // 22) * 22 + 4
        b.put(b.ell(x, y, 3, 2), logs[1]).put(b.ell(x, y, 1.4, 1), logs[0])
    # the window: night, snow drawn by the game behind nothing, so its panes stay plain
    b.put(b.rect(106, 218, 108, 82), INK).put(b.rect(108, 220, 104, 78), '#8e523e').put(b.rect(108, 220, 104, 2), '#c98a5c')
    p = b.rect(114, 226, 92, 66)
    b.tone(p, (b.y - 226) / 66, ['#121640', '#1d2055', '#2b2a69', '#46407f', '#6a5a9a'], 1)
    b.put(p & b.ell(184, 242, 8, 8), '#fbf0d8').put(p & b.ell(181, 240, 7, 7), '#1d2055')
    hill = 276 + wave(b.x, 8, [(90, 4), (40, 2)])
    b.put(p & (b.y >= hill), '#8f9ad8').put(p & (b.y >= hill) & (b.y < hill + 2), '#d6e1fa')
    for x, h in ((118, 34), (134, 24), (172, 22), (190, 30)):
        t = pine(h, x)
        b.paste(t, x - 4, 284 - h)
    b.put(b.rect(158, 226, 4, 66), '#8e523e').put(b.rect(158, 226, 1, 66), '#c98a5c').put(b.rect(114, 257, 92, 4), '#8e523e').put(b.rect(114, 257, 92, 1), '#c98a5c')
    for x0, s in ((98, 1), (222, -1)):   # red check curtains
        u = (b.x - x0) * s
        m = (u >= 0) & (u < 26 - 12 * np.sin(np.clip((b.y - 214) / 80, 0, 1) * np.pi) ** .8) & (b.y >= 214) & (b.y < 296)
        b.tone(m, .6 + .4 * np.sin(u * .9), RED[1:4], .5).put(m & ((b.x % 8 < 2) | (b.y % 8 < 2)), '#f0c0a0').put(m & (b.y > 292), '#fff0dc')
    b.put(b.rect(92, 209, 136, 5), INK).put(b.rect(93, 210, 134, 3), '#e0a44c').ball(92, 211, 4, 4, BAKE).ball(228, 211, 4, 4, BAKE)
    # the stove, left, its fire behind bars
    b.put(b.rect(6, 330, 72, 84), INK)
    iron = ['#1e1a30', '#2f2a46', '#454062', '#655f86']
    b.tone(b.rect(8, 332, 68, 82), .9 - (b.x - 8) / 90 - (b.y - 332) / 200, iron, .8)
    b.put(b.rect(2, 324, 80, 9), INK).tone(b.rect(3, 325, 78, 7), 1 - (b.y - 325) / 7, iron, .5)
    b.put(b.rect(30, 0, 18, 325), INK).tone(b.rect(31, 0, 16, 325), 1 - np.abs(b.x - 35) / 13, iron, .7)
    for y in (90, 190, 300):
        b.put(b.rect(29, y, 20, 5), INK).tone(b.rect(29, y + 1, 20, 3), 1 - np.abs(b.x - 35) / 15, iron, .4)
    b.put(b.rect(16, 344, 52, 34), INK).put(b.rect(18, 346, 48, 30), '#3a1420')
    b.tone(b.rect(18, 346, 48, 30), 1.1 - np.hypot((b.x - 42) / 26, (b.y - 378) / 28), ['#4a1424', '#a8301e', '#ee7a28', '#ffc850', '#fff2b0'], 1)
    for x in range(24, 66, 7):
        b.put(b.rect(x, 346, 2, 30), '#1e1a30')
    b.put(b.rect(28, 388, 28, 3), '#c98a5c')
    k = Art(46, 40)   # the kettle on it
    k.put(k.ell(20, 12, 11, 10) & ~k.ell(20, 12, 8.6, 7.6), '#3a2440').ball(20, 25, 15, 11, ['#5a2430', '#8c3a34', '#c8603c', '#f09a58', '#ffd8a0'])
    k.put(k.poly([(32, 26), (41, 15), (44, 16), (36, 31)]), '#c8603c').put(k.rect(5, 33, 30, 3), '#5a2430').put(k.rect(16, 13, 9, 3), '#f09a58').ball(20, 11, 2.5, 2.5, BAKE)
    b.paste(k.ink(), 18, 289)
    b.glow(42, 362, 66, '#ff8030', .38)
    # shelves, right: plates, jars, mugs
    for y in (268, 316):
        b.put(b.rect(240, y, 76, 7), INK).put(b.rect(241, y + 1, 75, 4), '#a8683f').put(b.rect(241, y + 1, 75, 1), '#dca064')
        for x in (250, 304):
            b.put(b.poly([(x, y + 7), (x + 5, y + 7), (x, y + 14)]), '#5e3036')
    for x, c in ((254, '#8fb8dc'), (276, '#f0d8b8'), (298, '#d87a68')):
        b.put(b.ell(x, 258, 10, 10.5), INK).put(b.ell(x, 258, 9, 9.5), '#f4e8dc').put(b.ell(x, 258, 7.4, 7.9), c).put(b.ell(x, 258, 5.6, 6.1), '#fffaf0').put(b.ell(x + .8, 258.8, 4.6, 5), '#e2d2cc')
    for x, c, d in ((250, '#c8402e', '#ff9a6a'), (268, '#d8902c', '#ffd878'), (286, '#6a3c8c', '#b48ad0')):
        b.put(b.rect(x - 7, 300, 15, 16), INK).tone(b.rect(x - 6, 302, 13, 14), 1 - (b.x - x + 6) / 14, [c, c, d], .4).put(b.rect(x - 5, 297, 11, 4), '#f0d8b8').put(b.rect(x - 4, 306, 8, 5), '#fff6ec').put(b.rect(x - 5, 303, 1, 10), '#fff6ec')
    b.put(b.ell(312, 309, 5, 5) & ~b.ell(312, 309, 2, 2), RED[1]).put(b.rect(297, 301, 14, 15), INK).tone(b.rect(298, 302, 12, 14), 1 - (b.x - 298) / 14, RED[1:], .4).put(b.rect(298, 307, 12, 4), '#fff8ea').put(b.rect(299, 302, 10, 1), '#5a2c24')
    # copper pans on hooks under a beam, then bunches of herbs and garlic up in the rafters
    for y in (176, 60):
        b.put(b.rect(0, y, W, 16), INK).tone(b.rect(0, y + 1, W, 14), 1 - (b.y - y) / 15 + .12 * np.sin(b.y * 2 + np.sin(b.x * .05) * 2), ['#4a2632', '#6b3a36', '#8e523e', '#b87850'], .7)
    b.put(b.rect(30, 0, 18, 200), INK).tone(b.rect(31, 0, 16, 200), 1 - np.abs(b.x - 35) / 13, iron, .7)
    for x, q in ((250, 10), (276, 13), (304, 9)):
        b.put(b.rect(x - 1, 190, 3, 22), INK).put(b.rect(x, 190, 1, 22), '#d8a060')
        b.put(b.ell(x, 212 + q, q + 1, q + 1), INK).ball(x, 212 + q, q, q, ['#6a2a28', '#a04a30', '#d87c44', '#ffb878', '#fff0c8'])
    for i, x in enumerate((70, 110, 150, 200, 240, 285)):
        b.put(b.rect(x, 74, 1, 12), '#d8a060')
        if i % 2:
            for j, (dx, dy) in enumerate(((0, 16), (-5, 20), (5, 21), (0, 26), (-4, 31), (4, 32), (0, 37))):
                b.put(b.ell(x + dx, 72 + dy, 5, 4.6), INK).ball(x + dx, 72 + dy, 4, 3.7, PINK[1:])
        else:
            for dx in range(-8, 9, 2):
                l = 22 - abs(dx) + (dx % 3) * 2
                b.tone((np.abs(b.x - x - dx * np.clip((b.y - 86) / 14, .2, 1)) < 1.6) & (b.y >= 84) & (b.y < 86 + l), 1 - (b.y - 84) / 30, ['#1f4038', '#336048', '#5c8a54'], .8)
            b.put(b.rect(x - 3, 86, 7, 3), '#e0483e')
    for x in (20, 100, 180, 260):   # rafters leaning up into the dark
        b.put(b.poly([(x, 60), (x + 14, 60), (x + 54, 0), (x + 40, 0)]), '#3a1e2c').put(b.poly([(x, 60), (x + 3, 60), (x + 43, 0), (x + 40, 0)]), '#6b3a36')
    v = np.clip((np.hypot((b.x - 160) / 210, (b.y - 330) / 330) - .55) * 1.1, 0, .6)[..., None]   # warm in the middle, dim at the edges
    b.a[..., :3] = (b.a[..., :3] * (1 - v) + np.array([24, 12, 34]) * v).astype(np.uint8)
    b.save('pancake_bg')
    c = Art(W, 60)   # the counter: a check cloth over planks, the plate on it
    c.tone(c.rect(0, 14, W, 46), 1 - (c.y - 14) / 50 + .1 * np.sin(c.y * 1.4 + np.sin(c.x * .04) * 2), ['#5a2e34', '#834a3c', '#b0704c', '#d89a64'], .7).put(c.rect(0, 13, W, 1), INK).put(c.rect(0, 14, W, 1), '#ffd098')
    m = (c.x >= 60) & (c.x < 260) & (c.y >= 14) & (c.y < 34 + (np.abs((c.x % 12) - 6)) * .6)
    k = (c.x // 8 % 2) + (c.y // 6 % 2)
    c.put(m & (k == 0), '#fff0dc').put(m & (k == 1), '#ee8a78').put(m & (k == 2), '#c83c3a').put(m & (c.y > 32), '#a8283a')
    c.put(c.ell(160, 13, 78, 9) & (c.y >= 6), '#5a4468')
    c.tone(c.ell(160, 10, 77, 8), .95 - (c.x - 90) / 190, ['#8c7f9c', '#c3b3bd', '#eadfd6', '#fffaf0'], .7).put(c.ell(160, 9, 62, 5), '#c3b3bd').put(c.ell(160, 9.6, 61, 5), '#eadfd6')
    c.put(c.ell(160, 10, 74, 7.2) & ~c.ell(160, 10, 71, 6.6), '#4a78b8')
    c.save('pancake_counter')
    s = Art(128 * 2, 24 * 61)   # pancake (left) and syrup (right) of every width: row n is 2n pixels wide
    for n in range(1, 61):
        s.a[n * 24:n * 24 + 24, :128], s.a[n * 24:n * 24 + 24, 128:] = cake(n * 2).a, syrup(n * 2).a
    s.save('pancake_cakes')
    a = Art(22, 16)
    a.put(a.poly([(2, 7), (12, 3), (20, 6), (10, 11)]), '#fff6b8').put(a.poly([(2, 7), (10, 11), (10, 15), (2, 11)]), '#ffdc6a').put(a.poly([(10, 11), (20, 6), (20, 10), (10, 15)]), '#eeb03c').put(a.poly([(5, 7), (11, 5), (13, 6), (7, 8)]), '#ffffff')
    a.ink('#40182a').save('pancake_butter')


# ---- Star Sweep
def saucer(k):
    a = Art(44, 32)
    a.ball(22, 12, 9, 9, ['#1f5c8c', '#3a9cc8', '#7ee0f4', '#d8fbff'], .6)
    a.ball(22, 13, 3.6, 4, ['#2a6a4a', '#5cc46c', '#b4f48a'], .3).put(a.rect(20, 12, 1, 2) | a.rect(23, 12, 1, 2), INK)   # its pilot
    a.put(a.ell(18, 7, 2.4, 1.6), '#ffffff')
    hull = a.ell(22, 18, 19, 6) & (a.y > 13)
    a.tone(hull, .95 - (a.x - 4) / 50 - (a.y - 13) / 22, ['#3c3a6c', '#6a6aa4', '#a6aad4', '#dfe4fa', '#ffffff'], .7)
    a.put(a.ell(22, 14.5, 11, 2.2) & (a.y > 13), '#4c4a80')
    a.tone(a.ell(22, 23, 9, 3) & (a.y > 21), 1 - np.abs(a.x - 22) / 10, ['#5a2ca0', '#a44ce0', '#ff9af0'], .5)
    for i, x in enumerate((7, 14, 22, 30, 37)):
        y = (18, 20, 21, 20, 18)[i]
        on = (i + k) % 3 == 0
        a.put(a.ell(x, y, 1.8, 1.6), ['#ff5cb0', '#ffd84c', '#4cf0dc'][i % 3] if on else '#54307c')
        if on:
            a.put(a.rect(x - 1, y - 1, 1, 1), '#ffffff')
    return a.ink('#120a2c')


def star_game():
    lettering(['STAR', 'SWEEP'], [['#b8581e', '#f0a02c', '#ffdc58', '#fffbd0'], ['#6a2cb8', '#c044d8', '#ff7ac8', '#ffd6ec']], '#2a1260').save('star_logo')
    b = Art(W, H)
    x, y = b.x, b.y
    warp = 26 * np.sin(x / 47 + 1.3 * np.sin(y / 39)) + 18 * np.sin(y / 31 + x / 83)
    cloud = .5 + .5 * np.sin((x * .8 + y * 1.3 + warp) / 52) * np.cos((y - x * .35 + warp) / 61)
    cloud = cloud * .75 + .25 * (.5 + .5 * np.sin((x + warp * 2) / 17) * np.sin((y - warp) / 14))
    b.tone(b.y >= 0, np.clip(cloud * 1.25 - .22, 0, 1), ['#080720', '#0d0b2e', '#17113f', '#251853', '#3a2068', '#582c80', '#7e3c92'], 1.1)
    teal = np.clip(.5 + .5 * np.sin((x * .6 - y + warp * 1.4) / 58 + 2), 0, 1) * cloud
    b.tone((teal > .62) & (np.tile(BAYER, (60, 80)) < (teal - .6) * 3), teal, ['#1d3a78', '#256a98', '#48a8b8'], .5)
    r = np.random.default_rng(4)
    for i in range(170):
        px, py = r.integers(0, W), r.integers(0, H)
        b.a[py, px] = rgb(['#6a5cb0', '#a8a4e8', '#ffffff', '#ffd8a8'][r.integers(0, 4)])
    for px, py in ((40, 60), (120, 200), (214, 66), (296, 150), (20, 170), (180, 120)):
        b.glow(px, py, 7, '#a8a4ff', .6).put((np.abs(x - px) + np.abs(y - py) * 9 < 4) | (np.abs(y - py) + np.abs(x - px) * 9 < 4), '#ffffff')
    # a ringed planet and a small moon
    back = (np.abs(((x - 252) * .94 + (y - 182) * .34) / 52) ** 2 + np.abs((-(x - 252) * .34 + (y - 182) * .94) / 11) ** 2)
    ring = (back <= 1) & (back > .52)
    front = -(x - 252) * .34 + (y - 182) * .94 > 0
    cols = ['#6a3a78', '#b0607c', '#eaa07c', '#ffdca4']
    b.tone(ring & ~front, np.clip(.5 + .5 * np.sin(back * 26), 0, 1), cols[:3], .5)
    d = np.hypot(x - 252, y - 182)
    band = np.sin(((y - 182) * .94 - (x - 252) * .34) * .42 + .6 * np.sin(x * .12)) * .13
    nx, ny = (x - 252) / 30, (y - 182) / 30
    lit = -.5 * nx - .62 * ny + .6 * np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1))
    b.tone(d <= 30, np.clip(.1 + .85 * lit + band, 0, 1), ['#1c1244', '#3c1f66', '#7a3480', '#c25a80', '#f0946c', '#ffd094'], .8)
    b.tone(ring & front, np.clip(.5 + .5 * np.sin(back * 26), 0, 1), cols, .5)
    b.ball(58, 92, 13, 13, ['#14204c', '#24487c', '#3f86a8', '#84d0cc', '#dcfff0'], .8)
    for px, py, q in ((54, 88, 3), (63, 95, 2), (56, 99, 2)):
        b.put(b.ell(px, py, q, q), '#3f86a8').put(b.ell(px + .8, py + .8, q - 1, q - 1), '#84d0cc')
    b.a[30:, :, :3] = (b.a[30:, :, :3] * .72).astype(np.uint8)   # dimmer than what flies in front
    # the arena's edge: a neon tube on dark brackets, the score strip above it
    b.a[:28, :, :3] = (b.a[:28, :, :3] * .45).astype(np.uint8)
    box = lambda i: b.rect(6 + i, 30 + i, 308 - 2 * i, 204 - 2 * i) & ~(np.abs(x - 159.5) + np.abs(y - 131.5) > 250 - 2 * i)
    for i, c in ((-3, '#142c5c'), (-2, '#1f6a98'), (-1, '#36d8e0'), (0, '#e4ffff'), (1, '#36d8e0'), (2, '#1f6a98'), (3, '#142c5c')):
        b.put(box(i) & ~box(i + 1), c)
    b.save('star_bg')
    strip([saucer(k) for k in range(3)], 'star_ship')
    strip([spin(k) for k in range(6)], 'star_star')
    fr = []
    for k in range(4):
        a = Art(22, 22)
        an = np.arctan2(a.y - 10.5, a.x - 10.5)
        m = np.hypot(a.x - 10.5, a.y - 10.5) <= 7.8 + .7 * np.sin(an * 3 + k * 1.57)
        a.put(m, '#ffb648')
        a.ball(10.5, 10.5, 6.6, 6.6, ['#c04a2c', '#ff9a3c', '#ffe08a', '#fffbe0', '#ffffff'], .7)
        for q in range(3):
            t = q * 2.1 + k * 1.57
            a.put(a.ell(10.5 + 3.6 * np.cos(t), 10.5 + 3.6 * np.sin(t), 1.4, 1.2), '#e8743a')
        fr.append(a.ink('#4a1430'))
    strip(fr, 'star_comet')
    a = Art(24, 16)
    a.ball(12, 6, 4.6, 4.6, ['#3a9cc8', '#7ee0f4', '#d8fbff'], .4)
    a.tone(a.ell(12, 10, 10, 3.6) & (a.y > 6), .95 - (a.x - 2) / 26, ['#6a6aa4', '#a6aad4', '#ffffff'], .6).put(a.rect(6, 10, 2, 1), '#ff5cb0').put(a.rect(11, 11, 2, 1), '#ffd84c').put(a.rect(16, 10, 2, 1), '#4cf0dc')
    a.ink('#120a2c').save('star_life')


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or ['shared', 'cocoa', 'sled', 'pancake', 'star']:
        {'shared': shared, 'cocoa': cocoa, 'sled': sled, 'pancake': pancake, 'star': star_game}[name]()
