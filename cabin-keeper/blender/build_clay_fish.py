"""
The ten fish in clay (Christian, 2026-12-25): plump and hand-pressed like the townsfolk, bead eyes, thumbed fins, the markings painted on.

  blender.exe -b --factory-startup --python build_clay_fish.py [-- --out <dir>] [--only perch,pike] [--preview <png>]

Writes clay_fish.glb (default godot/assets/models): `Fish_<kind>` as in 1.0's extras: nose along +X, real size, the origin mid-body. In each:
  Fish_<kind>Body   the whole fish, one mesh. Shape key `Flop`: the body curled to its left side, more toward the tail (-1: to the right).
  Fish_<kind>Mouth  where the line holds it (line_catch.gd).
All lengths below are parts of the fish's own length. u runs along the body, 0 where the tail starts, 1 at the nose.
"""
import bpy, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_kit import *
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
def arg(k, d): return A[A.index(k) + 1] if k in A else d
OUT = arg('--out', os.path.join(HERE, '..', '..', 'godot', 'assets', 'models'))
BACK = -.30   # where the tail starts, and the body is .8 long
def big(L): return .9 * math.sqrt(L / .3) / L   # sculpted and baked at this many times its size: at its own, the side fins lie nearer the body than the bake can tell apart
INK, SHINE = 0x1C1720, 0xFFFFFF


class Fish:
    """`prof`: (u, top, bottom, half width) down the body. `nose`: from where it rounds off. `skin(u, k, side, x, z)`: its colour, k -1 (belly) to 1 (back)."""
    def __init__(s, c, L, prof, skin, nose=.86, scales=.05):
        s.c, s.L = c, L; P = curve(np.array(prof, float), 8); s.P = P; s.nose = nose
        def body(x, y, z):
            u, t, b, w = s.at(x); m, h = (t + b) / 2, np.maximum((t - b) / 2, 1e-5); w = np.maximum(w, 1e-5)
            q = np.sqrt((y / w) ** 2 + ((z - m) / h) ** 2); e = 2e-3 * L; h2 = np.maximum((s.at(x + e)[1] - s.at(x + e)[2]) / 2, 1e-5)
            d = (q - 1) * np.minimum(h, w) / np.sqrt(1 + np.minimum(((h2 - h) / e) ** 2, 9))
            d = np.maximum(d, np.maximum((BACK - .055) * L - x, x - .5 * L))
            return d + s.pressed(x, y, z, u, (z - m) / h) * L
        def col(x, y, z):
            u, t, b, w = s.at(x); k = (z - (t + b) / 2) / np.maximum((t - b) / 2, 1e-5)
            c_ = skin(u, np.clip(k, -1.2, 1.2), np.sign(y), x / L, z / L); g = s.scale(x, z, u, k)
            return c_ * (1 - .20 * g)[:, None]
        s.scales, s.grooves = scales, []; s.body, s.col = body, col
        s.box = ((BACK - .06) * L, .5 * L, -P[:, 3].max() * L - .002, P[:, 3].max() * L + .002, P[:, 2].min() * L - .002, P[:, 1].max() * L + .002)
    def at(s, x):   # u, top, bottom and half width there, metres
        v = (x / s.L - BACK) / .8; u = np.clip(v, 0, 1); r = np.sqrt(np.maximum(1 - (np.maximum(u - s.nose, 0) / (1 - s.nose)) ** 2, 0)) * np.sqrt(np.clip((v + .07) / .14, 0, 1))   # round at the nose, melting into the tail
        t, b, w = (np.interp(u, s.P[:, 0], s.P[:, i]) * s.L for i in (1, 2, 3)); m = (t + b) / 2
        return u, m + (t - m) * r, m + (b - m) * r, w * r
    def scale(s, x, z, u, k):   # overlapping scales, a soft groove round the back edge of each
        if not s.scales: return np.zeros(x.shape)
        X = x / s.L / s.scales; i = np.floor(X); v = z / s.L / s.scales + .5 * (i % 2); a, b = X - i, v - np.floor(v) - .5
        return (1 - ss(np.abs(a - (.5 - np.sqrt(np.maximum(.25 - b * b, 0)))), .02, .20)) * ss(u, .02, .1) * (1 - ss(u, .66, .72)) * (1 - ss(np.abs(k), .62, .85))
    def pressed(s, x, y, z, u, k):
        d = .0013 * s.scale(x, z, u, k)
        for n, (pts, r) in enumerate(s.grooves):   # the gill cover, the mouth: a tool's line on both sides
            e = np.full(x.shape, 1e9)
            for p, q in zip(pts, pts[1:]): e = np.minimum(e, cap(x / s.L, z / s.L, 0 * x, (*p, 0), (*q, 0), 0, 0))
            d = d + .010 * np.exp(-(e / r) ** 2) * (1 if n else 1 - ss(np.abs(k), .72, .95))
        return d
    def X(s, u): return (BACK + .8 * u) * s.L
    def groove(s, pts, r=.007): s.grooves.append((curve(np.array([((BACK + .8 * u), z) for u, z in pts]), 5), r))
    def finish(s): s.c.P(s.body, s.col, s.box, .012 * s.L)
    def eye(s, u, z, r, white=0xF3E7C6):
        x = s.X(u); L = s.L; _, t, b, w = (float(v) for v in s.at(np.array(x))); y = w * math.sqrt(max(.05, 1 - ((z * L - (t + b) / 2) / ((t - b) / 2)) ** 2)); r *= L
        for q in (-1, 1):
            s.c.ball((x, q * (y - r * .22), z * L), (r, r * .62, r), white, k=.003 * L)
            s.c.ball((x + r * .06, q * (y + r * .08), z * L), (r * .72, r * .50, r * .72), INK, k=.001 * L)
            s.c.ball((x + r * .30, q * (y + r * .50), z * L + r * .30), (r * .20, r * .14, r * .20), SHINE, k=.0004 * L)
    def fin(s, pts, col, edge=None, th=.020, root=None, rays=16, tone=None, smooth=3, up=True):
        """A fin in the fish's own plane, pts (x, z). root: where its rays start. edge: (colour, its width) along the outside. tone(x, z, c): more paint."""
        L = s.L; Q = curve(np.array(list(pts) + [pts[0]], float), smooth)[:-1] if smooth > 1 else np.array(pts, float); rx, rz = root or tuple(np.mean(pts, 0)); s.c.P(*s.sheet(Q * L, th * L, col, edge, (rx * L, rz * L), rays, tone), .012 * L)
    def sheet(s, P, th, col, edge, root, rays, tone):
        L = s.L
        def ray(x, z): return .5 + .5 * np.cos(np.arctan2(z - root[1], x - root[0]) * rays)
        def d(x, y, z):
            e = poly2(x, z, P); thin = th / 2 * (.55 + .45 * ss(-e, 0, .05 * L)); return smax(e - .004 * L, np.abs(y) - thin + .0030 * L * ray(x, z), .008 * L)
        def c(x, y, z):
            q = mix(paint(len(x), col), 0x2A1C18, .22 * ray(x, z) ** 2)
            if tone: q = tone(x / L, z / L, q)
            if edge: q = mix(q, edge[0], ss(poly2(x, z, P), -edge[1] * L * 1.2, -edge[1] * L * .8))
            return q
        m = .006 * L; return d, c, (P[:, 0].min() - m, P[:, 0].max() + m, -th / 2, th / 2, P[:, 1].min() - m, P[:, 1].max() + m)
    def side_fin(s, u, z, l, h, col, edge=None, out=46, droop=-24):   # a pair of paddles, the pectorals or the ones under the belly
        L = s.L; x = s.X(u); _, t, b, w = (float(v) for v in s.at(np.array(x))); k = min(.95, abs((z * L - (t + b) / 2) / ((t - b) / 2))); y = w * math.sqrt(1 - k * k)
        P = curve(np.array([(.02, .30 * h), (-.45 * l, .55 * h), (-l, .28 * h), (-.96 * l, -.25 * h), (-.5 * l, -.45 * h), (.02, -.30 * h), (.02, .30 * h)]), 3)[:-1] * L
        for q in (-1, 1):
            with s.c.fins.at((x, q * (y - .008 * L), z * L), ay=droop, az=-q * out): s.c.fins.P(*s.sheet(P, .032 * L, col, edge, (.03 * L, 0), 22, None), .010 * L)
    def tail(s, fork, h, col, edge=None, tone=None, low=None, l=.20):   # fork: how deep it is cut in; h: half its spread; low: the bottom lobe's, if it is another
        lo = h if low is None else low; n = .030; b = BACK
        s.fin([(b + .035, n), (b - .06, h * .52), (b - l * .80, h * .96), (b - l, h * .88), (b - l + fork * .6, h * .40), (b - l + fork, 0), (b - l + fork * .6, -lo * .40), (b - l, -lo * .88), (b - l * .80, -lo * .96), (b - .06, -lo * .52), (b + .035, -n)], col, edge, .026, (b + .06, 0), 20, tone)


def shade(back, side, belly, lo=-.55, hi=.55):   # dark above, pale below, softly
    return lambda u, k: mix(mix(paint(len(u), side), back, ss(k, hi - .35, hi + .15)), belly, 1 - ss(k, lo - .15, lo + .35))
def spots(x, z, side, s, r, seed=0, wild=.6):   # hand-dabbed dots, one to a cell, none in line; 1 inside
    X, Z = x / s, z / s; out = np.zeros(x.shape)
    i0, j0 = np.floor(X), np.floor(Z)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            i, j = i0 + di, j0 + dj; h = lambda a: np.abs(np.sin(i * 12.99 + j * 78.23 + a * 37.7 + side * 5.1 + seed) * 43758.55) % 1
            q = r * (.65 + .6 * h(3)); out = np.maximum(out, 1 - ss(np.hypot(X - i - .5 - (h(1) - .5) * wild, Z - j - .5 - (h(2) - .5) * wild), q * .8, q * 1.15))
    return out


def perch(c, G):
    base = shade(0x55682E, 0xD9B544, 0xF3E3A6)
    def skin(u, k, side, x, z):
        bars = sum(bump(u + .012 * np.sin(k * 5 + i), .10 + i * .115, .021) for i in range(6)) * ss(k, -.45, .05) * (1 - ss(u, .70, .76))
        return mix(base(u, k), 0x3C4E24, .9 * bars)
    f = Fish(c, .22 * G, [(0, .036, -.034, .022), (.18, .062, -.058, .038), (.45, .135, -.108, .074), (.66, .152, -.112, .082), (.82, .116, -.094, .080), (1, .066, -.064, .066)], skin, .84)
    f.groove([(.735, .10), (.700, .03), (.715, -.04), (.765, -.085)]); f.groove([(1.0, -.014), (.955, -.020), (.915, -.036)], .006); f.finish()
    f.eye(.865, .034, .034, 0xF2C84E)
    f.fin([(.205, .13), (.175, .215), (.135, .200), (.105, .232), (.065, .208), (.03, .215), (-.01, .170), (-.04, .150), (-.05, .10), (.08, .09)], 0x6B7434, th=.024, root=(.08, .0), rays=34, smooth=2)   # the spiny one
    f.fin([(-.055, .10), (-.075, .165), (-.125, .150), (-.185, .085), (-.17, .045), (-.08, .06)], 0xB08A34, root=(-.08, .02))
    f.fin([(-.09, -.05), (-.10, -.135), (-.15, -.120), (-.185, -.055), (-.15, -.03)], 0xE0662A, root=(-.10, -.01)); f.side_fin(.52, -.092, .105, .075, 0xE0662A, out=22, droop=-52); f.side_fin(.66, -.030, .125, .080, 0xE79A3E)
    f.tail(.055, .125, 0xE0662A)
def smelt(c, G):
    base = shade(0x55766A, 0xC9D8DA, 0xF1F3EE)
    def skin(u, k, side, x, z): return mix(mix(base(u, k), 0x7FC4C2, .85 * bump(k, .20, .15) * ss(u, .02, .1)), 0xE6B7C6, .6 * bump(k, -.06, .12) * ss(u, .1, .3))
    f = Fish(c, .17 * G, [(0, .028, -.026, .018), (.25, .056, -.050, .036), (.55, .082, -.078, .056), (.78, .080, -.074, .060), (1, .056, -.056, .052)], skin, .84, .042)
    f.groove([(.765, .062), (.735, .01), (.755, -.055)]); f.groove([(1.0, .004), (.95, -.010), (.90, -.036)], .006); f.finish(); f.eye(.875, .016, .036)
    f.fin([(.09, .065), (.05, .150), (.01, .140), (-.03, .060), (.03, .05)], 0xA9BDB6, root=(.05, .02)); f.fin([(-.17, .035), (-.20, .072), (-.225, .065), (-.21, .025)], 0xA9BDB6)
    f.fin([(-.10, -.045), (-.13, -.110), (-.17, -.095), (-.20, -.030), (-.14, -.02)], 0xC3D0CB, root=(-.12, -.01)); f.side_fin(.50, -.070, .085, .055, 0xC3D0CB, out=20, droop=-50); f.side_fin(.68, -.024, .110, .058, 0xC3D0CB)
    f.tail(.095, .120, 0x9DB4AC)
def whitefish(c, G):
    base = shade(0x66788A, 0xD5DDE2, 0xF7F4EC)
    def skin(u, k, side, x, z): return mix(base(u, k), 0xAFC3D6, .55 * bump(k, .28, .16))
    f = Fish(c, .32 * G, [(0, .032, -.030, .020), (.18, .062, -.056, .038), (.45, .130, -.105, .070), (.68, .150, -.108, .076), (.84, .098, -.082, .068), (1, .052, -.056, .054)], skin, .87, .046)
    f.groove([(.785, .085), (.755, .02), (.768, -.03), (.81, -.068)]); f.groove([(1.0, -.016), (.965, -.024), (.945, -.038)], .0055); f.finish(); f.eye(.895, .020, .030)
    f.fin([(.115, .125), (.075, .235), (.035, .225), (-.02, .125), (.04, .10)], 0x8496A4, root=(.06, .06)); f.fin([(-.16, .045), (-.195, .090), (-.225, .080), (-.205, .030)], 0x8496A4)
    f.fin([(-.10, -.055), (-.13, -.135), (-.17, -.115), (-.20, -.040), (-.14, -.03)], 0x9AAAB6, root=(-.12, -.01)); f.side_fin(.50, -.098, .100, .066, 0x9AAAB6, out=20, droop=-50); f.side_fin(.72, -.042, .115, .062, 0x9AAAB6)
    f.tail(.110, .165, 0x7F919F)
SALMON = [(0, .042, -.040, .026), (.18, .066, -.062, .042), (.48, .112, -.104, .070), (.70, .118, -.104, .076), (.86, .098, -.088, .074), (1, .064, -.066, .064)]
def salmon(c, L, skin, fins, edge, dorsal, tone=None, white=0xF3E7C6, tail=None):   # the trouts' and the char's build
    f = Fish(c, L, SALMON, skin, .84, 0)
    f.groove([(.765, .085), (.730, .02), (.745, -.04), (.79, -.078)]); f.groove([(1.0, -.012), (.94, -.018), (.875, -.040)], .006); f.finish(); f.eye(.875, .030, .032, white)
    f.fin([(.095, .10), (.060, .190), (.010, .185), (-.045, .095), (.03, .075)], dorsal, None, root=(.03, .02), tone=tone); f.fin([(-.165, .045), (-.195, .098), (-.228, .088), (-.212, .032)], dorsal)
    f.fin([(-.095, -.06), (-.125, -.145), (-.165, -.130), (-.195, -.045), (-.14, -.03)], fins, None, root=(-.12, -.01), tone=edge); f.side_fin(.48, -.095, .100, .068, fins, (0xF6EFE0, .012) if edge else None, 20, -50); f.side_fin(.70, -.045, .125, .070, fins, (0xF6EFE0, .012) if edge else None)
    f.tail(.045, .130, tail or fins, tone=tone)
def white_front(x, z, q): return mix(q, 0xF6EFE0, 1 - ss((-.085 * (x + .095) + .030 * (z + .06)) / .09, .012, .017))   # brook trout and char: the fins under them have a white leading edge
def trout(c, G):
    base = shade(0x46562F, 0x7F8B4C, 0xEE9550)
    def skin(u, k, side, x, z):
        q = mix(base(u, k), 0xE3D79A, .85 * spots(x, z, side, .036, .30, 1) * ss(k, -.25, .1) * (1 - ss(u, .72, .78)))
        r = spots(x, z, side, .075, .20, 4, .5) * bump(k, .05, .40) * (1 - ss(u, .66, .72)); halo = spots(x, z, side, .075, .30, 4, .5) * bump(k, .05, .40) * (1 - ss(u, .66, .72))
        return mix(mix(q, 0x7FA6BE, .9 * halo), 0xCF3B2E, r)
    salmon(c, .30 * G, skin, 0xDE6636, white_front, 0x6E7A40, lambda x, z, q: mix(q, 0x34401F, .8 * spots(x, z, 0, .030, .28, 2)), tail=0xA8693C)
def char(c, G):
    base = shade(0x2F4C62, 0x57798C, 0xDC5A42, -.45)
    def skin(u, k, side, x, z): return mix(base(u, k), 0xF4D2AE, .95 * spots(x, z, side, .048, .24, 7) * ss(k, -.35, -.05) * (1 - ss(k, .6, .8)) * (1 - ss(u, .72, .78)))
    salmon(c, .36 * G, skin, 0xD9543C, white_front, 0x3F6075, tail=0x4A6478)
def golden(c, G):
    base = shade(0xC98A22, 0xF0B730, 0xFBE08A)
    def skin(u, k, side, x, z):
        q = mix(base(u, k), 0xD8492C, .80 * bump(k, -.02, .20) * ss(u, .03, .15)); q = mix(q, 0xA8641C, .55 * sum(bump(u, .16 + i * .085, .022) for i in range(8)) * bump(k, -.02, .30) * (1 - ss(u, .72, .76)))
        return mix(q, 0x4A2A14, .9 * spots(x, z, side, .034, .24, 3) * ss(k, .15, .4) * (1 - ss(u, .30, .52)))
    salmon(c, .32 * G, skin, 0xEE8A2C, white_front, 0xE8A42E, lambda x, z, q: mix(q, 0x4A2A14, .8 * spots(x, z, 0, .032, .24, 2)), 0xFFE9A0, 0xF0A62E)
def grayling(c, G):
    base = shade(0x565A78, 0x9C97B6, 0xEAE2E6)
    def skin(u, k, side, x, z): return mix(mix(base(u, k), 0xC9A9C6, .5 * bump(k, .0, .2)), 0x2A2434, .95 * spots(x, z, side, .040, .20, 5) * ss(u, .42, .56) * (1 - ss(u, .74, .78)) * ss(k, -.3, 0))
    f = Fish(c, .30 * G, [(0, .034, -.032, .022), (.18, .062, -.056, .038), (.48, .112, -.096, .066), (.70, .122, -.098, .072), (.86, .094, -.082, .068), (1, .054, -.058, .056)], skin, .85, .044)
    f.groove([(.775, .082), (.742, .02), (.756, -.035), (.80, -.070)]); f.groove([(1.0, -.012), (.96, -.020), (.93, -.036)], .0055); f.finish(); f.eye(.88, .024, .033)
    def sail(x, z, q):   # rows of red dots, a rosy rim
        return mix(mix(q, 0xE3607A, .95 * spots(x, z, 0, .040, .26, 9, .25)), 0xE88AA0, ss(z, .272, .292))
    f.fin([(.150, .095), (.150, .200), (.105, .285), (.02, .305), (-.075, .285), (-.125, .215), (-.110, .070), (.03, .07)], 0x74509A, th=.022, root=(.03, -.06), rays=26, tone=sail)
    f.fin([(-.175, .040), (-.205, .085), (-.232, .076), (-.215, .028)], 0x7A6498); f.fin([(-.095, -.05), (-.125, -.125), (-.165, -.110), (-.195, -.038), (-.14, -.03)], 0x7A6498, root=(-.12, -.01))
    f.side_fin(.50, -.088, .115, .070, 0x9A6E9E, out=20, droop=-50); f.side_fin(.70, -.040, .115, .060, 0x8F82AC); f.tail(.090, .140, 0x7A6498)
def burbot(c, G):
    base = shade(0x5B4C2A, 0x8E7A44, 0xE7D9AC, -.6)
    def skin(u, k, side, x, z): m = soft_noise(x * 26, z * 34, side * 3.0) + .5 * soft_noise(x * 60, z * 60, side * 7.0); return mix(base(u, k), 0x3E3420, .85 * ss(m, .15, .55) * ss(k, -.55, -.2))
    f = Fish(c, .44 * G, [(0, .034, -.032, .022), (.25, .052, -.050, .038), (.55, .072, -.072, .060), (.76, .074, -.072, .074), (.90, .062, -.060, .080), (1, .044, -.048, .066)], skin, .88, 0)
    f.groove([(.80, .066), (.77, .015), (.785, -.055)], .0055); f.groove([(1.0, -.012), (.95, -.018), (.90, -.026)], .0055); f.finish(); f.eye(.905, .024, .024)
    f.fin([(.00, .050), (-.02, .102), (-.15, .098), (-.28, .080), (-.31, .045), (-.28, .02), (-.10, .035)], 0x6E5C32, root=(-.12, -.9), rays=60, tone=lambda x, z, q: mix(q, 0x3E3420, .7 * ss(soft_noise(x * 40, z * 40, 1.0 + 0 * x), .1, .5)))
    f.fin([(.105, .055), (.085, .105), (.045, .102), (.02, .05)], 0x6E5C32); f.fin([(-.04, -.045), (-.07, -.090), (-.18, -.085), (-.28, -.070), (-.31, -.040), (-.26, -.02), (-.10, -.03)], 0x8A7644, root=(-.14, .9), rays=60)
    f.side_fin(.72, -.022, .095, .062, 0x7C693A, out=40); f.side_fin(.80, -.062, .070, .030, 0xD8C690, out=16, droop=-40)
    b = BACK; f.fin([(b + .04, .032), (b - .05, .058), (b - .13, .050), (b - .175, 0), (b - .13, -.050), (b - .05, -.058), (b + .04, -.032)], 0x6E5C32, th=.024, root=(b + .05, 0))
    L = f.L; c.line([(f.X(.965), 0, -.034 * L), (f.X(.960), 0, -.062 * L), (f.X(.925), 0, -.088 * L)], .0072 * L, 0xC8B47C, .0045 * L)   # his one whisker
def pike(c, G):
    base = shade(0x35502C, 0x6C8A3C, 0xF0E6BE)
    def skin(u, k, side, x, z): return mix(base(u, k), 0xEDE3A0, .9 * spots(x * .62, z, side, .026, .30, 2, .5) * ss(k, -.45, -.15) * (1 - ss(k, .55, .75)) * (1 - ss(u, .70, .76)))
    f = Fish(c, .56 * G, [(0, .034, -.032, .020), (.15, .046, -.042, .030), (.40, .074, -.070, .048), (.62, .076, -.072, .052), (.76, .060, -.056, .048), (.88, .030, -.036, .042), (1, .016, -.026, .040)], skin, .95, 0)
    f.groove([(.735, .058), (.710, .01), (.725, -.052)], .0055); f.groove([(1.0, -.006), (.93, -.005), (.845, -.014)], .005); f.finish(); f.eye(.800, .025, .022, 0xF0C84A)
    def bars(x, z, q): return mix(q, 0x4A2418, .75 * ss(np.sin(np.hypot(x + .2, z) * 170), .3, .9))
    f.fin([(-.135, .050), (-.155, .122), (-.205, .125), (-.262, .075), (-.265, .03), (-.18, .03)], 0xC4602F, root=(-.19, -.02), tone=bars); f.fin([(-.145, -.045), (-.175, -.115), (-.220, -.112), (-.262, -.062), (-.255, -.025), (-.18, -.03)], 0xC4602F, root=(-.19, .02), tone=bars)
    f.side_fin(.42, -.062, .070, .050, 0xC4602F, out=20, droop=-50); f.side_fin(.68, -.036, .075, .048, 0xC97A40); f.tail(.080, .110, 0xC4602F, tone=lambda x, z, q: mix(q, 0x4A2418, .6 * ss(np.sin(x * 190), .3, .9)), l=.18)
def sturgeon(c, G):
    base = shade(0x4E5148, 0x868873, 0xEDE2CE, -.35)
    def skin(u, k, side, x, z): return mix(base(u, k), 0x5E6054, .35 * ss(soft_noise(x * 40, z * 40, side * 3.0), .1, .7))
    f = Fish(c, .72 * G, [(0, .026, -.024, .018), (.20, .044, -.036, .032), (.50, .078, -.056, .058), (.72, .080, -.056, .064), (.86, .052, -.044, .050), (.94, .024, -.026, .030), (1, .014, -.010, .017)], skin, .97, 0)
    f.groove([(.775, .066), (.745, .02), (.760, -.040)], .0045); f.finish(); f.eye(.865, .020, .0165)
    L = f.L; bone, tip = 0xD6CBAE, 0xF1E9D2
    for i in range(10):   # the plates: a ridge down the back, a row along each flank
        u = .10 + i * .068; x = f.X(u); _, t, b, w = (float(v) for v in f.at(np.array(x))); s_ = (.55 + .45 * math.sin(pi * (i + 1) / 11)) * L
        c.ball((x, 0, t + .001 * L), (.021 * s_, .009 * s_, .017 * s_), bone, k=.005 * L); c.ball((x - .007 * s_, 0, t + .012 * s_), (.008 * s_, .005 * s_, .007 * s_), tip, k=.004 * L)
        for q in (-1, 1): c.ball((x + .012 * L, q * w * .99, (t + b) / 2 + .004 * L), (.015 * s_, .006 * s_, .012 * s_), bone, k=.004 * L)
    for i in range(4): y = (i - 1.5) * .0105 * L; c.line([(f.X(.945), y, -.022 * L), (f.X(.940), y * 1.25, -.046 * L), (f.X(.915), y * 1.4, -.064 * L)], .0046 * L, 0xE3D3B4, .0030 * L)   # four whiskers
    c.ball((f.X(.895), 0, -.040 * L), (.017 * L, .016 * L, .010 * L), 0xD9A892, k=.004 * L)   # his soft mouth, underneath
    f.fin([(-.155, .036), (-.185, .088), (-.215, .080), (-.245, .030), (-.19, .02)], 0x64675A, root=(-.18, -.01)); f.fin([(-.145, -.025), (-.180, -.075), (-.210, -.066), (-.235, -.022), (-.18, -.01)], 0x7C7D6B, root=(-.17, .01))
    f.side_fin(.36, -.040, .062, .042, 0x7C7D6B, out=22, droop=-40); f.side_fin(.72, -.032, .100, .056, 0x7C7D6B, out=48, droop=-12)
    b = BACK; f.fin([(b + .035, .022), (b - .07, .062), (b - .20, .150), (b - .185, .100), (b - .095, .005), (b - .110, -.060), (b - .075, -.062), (b - .01, -.024), (b + .035, -.018)], 0x64675A, th=.020, root=(b + .03, -.02), smooth=4)   # a shark's tail, the top lobe swept long


KINDS = {'perch': (perch, .22), 'smelt': (smelt, .17), 'whitefish': (whitefish, .32), 'trout': (trout, .30), 'grayling': (grayling, .30), 'burbot': (burbot, .44), 'char': (char, .36), 'pike': (pike, .56), 'golden': (golden, .32), 'sturgeon': (sturgeon, .72)}
if '--only' in A: KINDS = {k: KINDS[k] for k in arg('--only', '').split(',')}
bpy.ops.wm.read_factory_settings(use_empty=True)
his, tris = [], []
for kind, (f, L) in KINDS.items():
    G = big(L); c = Clay('Fish_' + kind, L * G * .0026, 0); c.fins = Clay('Fins_' + kind, c.vox, 0); f(c, G)   # the side fins are a piece of their own: unwrapped with the flank they lie over, both got the same spot on the map
    for part, n in ((c, 6000), (c.fins, 1600)): o = sculpt(part); his.append(o); tris.append(n)
    print('sculpted', kind, len(o.data.polygons), [round(v, 3) for v in o.dimensions], flush=True)
low = {o.name: o['low'] for o in his}
los = bake(his, tris, 1024, 'Fish')
def empty(name, at, parent):
    e = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(e); e.location = at; e.parent = parent; return e
for kind, (f, L) in KINDS.items():
    n = 'Fish_' + kind; o = los[n]
    for part in (o, los['Fins_' + kind]):
        for v in part.data.vertices: v.co.z += low[part.name[:-3]]; v.co /= big(L)   # sculpt() stands a prop on the ground: back to its own origin, and to its own size
    only(o, los['Fins_' + kind]); bpy.ops.object.join()
    o.data.validate()
    o.name = o.data.name = n + 'Body'; root = empty(n, (0, 0, 0), None); o.parent = root; empty(n + 'Mouth', (.492 * L, 0, -.006 * L), root)
    o.shape_key_add(name='Basis'); key = o.shape_key_add(name='Flop'); key.value = 0
    for v in o.data.vertices:   # straight to half way along the head, then further over the nearer the tail
        s = max(0, .22 * L - v.co.x); a = .95 / L; key.data[v.index].co = (v.co.x + v.co.y * 2 * a * s * .8, v.co.y + a * s * s, v.co.z)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_fish.glb'), export_format='GLB', use_selection=True, export_yup=True, export_morph=True, export_morph_normal=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
if '--preview' in A:
    for i, kind in enumerate(KINDS): bpy.data.objects['Fish_' + kind].location = ((i % 2) * .62, 0, -(i // 2) * .19); bpy.data.objects['Fish_' + kind].scale = (.5 / KINDS[kind][1],) * 3
    sc = bpy.context.scene; cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); n = (len(KINDS) + 1) // 2; cam.data.type = 'ORTHO'; cam.data.ortho_scale = 1.3; cam.location = (.31 if len(KINDS) > 1 else 0, -3, -(n - 1) * .095 + .5); cam.rotation_euler = (math.radians(81), 0, 0); sc.camera = cam
    for e, r in ((3.2, (50, 0, -35)), (.9, (70, 0, 60))): l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = e; l.data.angle = .3; l.rotation_euler = [math.radians(v) for v in r]; sc.collection.objects.link(l)
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.35, .42, .5, 1); sc.view_settings.view_transform = 'Standard'
    sc.cycles.samples = 24; sc.render.resolution_x = 1600; sc.render.resolution_y = int(1600 / 1.3 * (n * .19 + .1)); sc.render.filepath = os.path.abspath(arg('--preview', '')); bpy.ops.render.render(write_still=True)
print('FISH OK')
