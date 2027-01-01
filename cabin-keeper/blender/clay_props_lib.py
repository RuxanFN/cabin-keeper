"""
What build_clay_props.py's sets share: the Prop (a named root, its parts, their pivots), the colours, and the shapes several props use.
Blender's axes, metres: Z up, a prop's front faces -Y (the game's +Z); a carried thing hangs from its origin.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_kit import *
from build_shop_props import mug, basket, plate, wood, oak, WOOD, WOOD_D, OAK, OAK_D, CREAM, INK, BRASS, STEEL, STEEL_D, LEAF, LEAF_D, STRAW, STRAW_D

WALNUT, WALNUT_D, IRON, SNOW, SNOW_D, RED, RED_D = 0x5E3B24, 0x3A2215, 0x38343A, 0xF2F6FB, 0xC9D8E8, 0xA8412F, 0x74281E
PINE, PINE_D, NAVY, NAVY_D, HIDE, HIDE_D, GOLD = 0x3E6B48, 0x264A31, 0x2B3A5A, 0x1A2338, 0x8A5733, 0x5A351D, 0xD8A441
def walnut(axis=0): return grain(WALNUT, WALNUT_D, axis)
def leather(h=HIDE, d=HIDE_D): return lumpy(h, d, .45, 38)
def snow(): return lumpy(SNOW, SNOW_D, .35, 16)


class Prop:
    """parts: {node name: Clay}. pivot: {part: (empty's name, where it stands)}. mat: {part: a material of its own over the same maps}."""
    def __init__(s, name, vox=.003):
        s.name, s.vox, s.parts, s.pivot, s.mat, s.plain, s.empty, s.under = name, vox, {}, {}, {}, [], {}, {}
    def part(s, name, tris=1200, vox=None, mat=None, pivot=None, under=None):
        c = Clay(s.name + '|' + name, vox or s.vox, tris); s.parts[name] = c
        if mat: s.mat[name] = mat
        if pivot: s.pivot[name] = pivot; s.empty.setdefault(*pivot)
        if under: s.under[name] = under   # a child of another part (hidden with it)
        return c
    def node(s, name, at): s.empty[name] = at   # an empty the game hangs something on
    def glass(s, name, make, col, alpha=.28, mat=None): s.plain.append((name, make, col, alpha, mat))   # a clear thing: a plain smooth mesh; mat: its material's name, if the game looks for one


# ---------------------------------------------------------------- shapes several props use
def turned(prof, n=5):   # a potter's curve through a profile's points, not a straight cone between each two
    return [(max(q[0], 0.0), q[1]) for q in curve([(a, b, 0) for a, b in prof], n)]
def wrap_text(c, txt, r, z, size, col, th=.0016, at=(0, 0), font='round', turn=0.0):
    """Words painted round an upright thing of radius r, facing -Y, flat on what is there already (Kevin, 2026-12-28)."""
    f = word(txt, size, os.path.join(HERE, 'fonts', FONTS[font])); h = f.h / 2 + .004; hue = col if callable(col) else lambda x, y, z: paint(len(x), col)
    def ink(x, y, z_):
        X, Y = x - at[0], y - at[1]; q = np.hypot(X, Y); a = np.arctan2(X, -Y) - turn
        return np.column_stack((hue(x, y, z_), (np.abs(a) < 2.4) * (np.abs(q - r) < th + .003) * (1 - ss(f(a * r, z_ - z), -.0003, .0004))))
    m = r + th + .003; c.ink(ink, (at[0] - m, at[0] + m, at[1] - m, at[1] + m, z - h, z + h))
def wrap_label(c, r, z, w, h, col, th=.0012, at=(0, 0), turn=0.0, k=.0008):
    """A paper label stuck round it."""
    def d(x, y, zz):
        x, y = x - at[0], y - at[1]; q = np.hypot(x, y); a = np.arctan2(x, -y) - turn; a = (a + pi) % tau - pi
        u, v = np.abs(a * r) - w / 2, np.abs(zz - z) - h / 2
        return smax(np.hypot(np.maximum(u + .003, 0), np.maximum(v + .003, 0)) + np.minimum(np.maximum(u, v) + .003, 0) - .003, np.abs(q - r) - th, .001)
    m = r + th; c.P(d, col, (at[0] - m, at[0] + m, at[1] - m, at[1] + m, z - h / 2, z + h / 2), k)
def leaf(c, base, yaw, pitch, L, W, col, dark, bend=.35, th=.0035, heart=0.0, roll=0.0, rib=True):
    """A leaf growing from `base`: yaw round Z (degrees), pitch up from level, bending down along its length, a pressed midrib."""
    with c.at(base, az=yaw):
        with c.at((0, 0, 0), ay=-pitch):
            with c.at((0, 0, 0), ax=roll):
                def d(x, y, z):
                    t = np.clip(x / L, 0, 1); drop = -bend * L * t * t; w = W * np.sin(pi * np.clip(t, 0, 1) ** (.62 if not heart else .42)) ** .8 + .0008
                    s = 1 / np.sqrt(1 + (2 * bend * t) ** 2); h = (z - drop - .30 * np.abs(y) * (1 - .4 * t)) * s   # a shallow keel
                    e = smax(np.abs(h) - th, np.abs(y) - w, .003); e = np.maximum(e, np.maximum(-x, x - L))
                    return e + (.0012 * np.exp(-(y / .0022) ** 2) if rib else 0)
                def tone(x, y, z):
                    t = np.clip(x / L, 0, 1); q = mix(paint(len(x), col), dark, .55 * ss(np.abs(y) / W, .35, 1) + .25 * (1 - t))
                    return mix(q, 0xDCE6A6, .55 * np.exp(-(y / .0020) ** 2)) if rib else q
                c.P(d, tone, (-.002, L + .002, -W - .004, W + .004, -bend * L - .012, .32 * W + .010), .0015)
def patchwork(s, pal, seed=0, seam=0xF4E8D2, top=0.0):
    """Squares of cloth, each its own print, a row of cream stitches along every seam; it runs on down the sides from a top at `top`."""
    def c(x, y, z):
        u, v = x / s + 40, (y - (z - top)) / s + 40; i, j = np.floor(u), np.floor(v); fu, fv = u - i - .5, v - j - .5
        k = (np.abs(np.sin(i * 12.9898 + j * 78.233 + seed) * 43758.5453) % 1 * len(pal)).astype(int) % len(pal); out = np.empty((len(x), 3))
        for n in range(len(pal)):
            m = k == n; a, b = pal[n]; q = paint(int(m.sum()), a); a_, b_ = fu[m], fv[m]
            if n % 4 == 0: t = ss(.13 - np.hypot((a_ * 4) % 1 - .5, (b_ * 4) % 1 - .5) * .6, 0, .05)                # dots
            elif n % 4 == 1: t = ss(np.abs((a_ * 5) % 1 - .5), .26, .32)                                              # stripes
            elif n % 4 == 2: t = ss(.30 - (np.abs(a_) + np.abs(b_)), -.02, .02)                                      # a diamond
            else: t = .5 * ss(np.abs((a_ * 4) % 1 - .5), .23, .29) + .5 * ss(np.abs((b_ * 4) % 1 - .5), .23, .29)    # gingham
            out[m] = mix(q, b, t)
        e = np.minimum(.5 - np.abs(fu), .5 - np.abs(fv)); along = np.where(np.abs(fu) > np.abs(fv), fv, fu)
        out = mix(out, INK, .30 * (1 - ss(e * s, .0006, .0030)))
        return mix(out, seam, .95 * (np.abs(e * s - .0065) < .0013) * (np.sin(along * s * 720) > -.1))
    return c
def quilt(c, at, w, d, h, n, col, edge, s=.06, seed=0):
    """A quilt folded in n: soft thick layers, one long fold rolling round at the front (-Y), pillowy between its seams."""
    t = h / n
    with c.at(at):
        for i in range(n):
            z0 = i * t; dx, dy = .006 * math.sin(i * 2.3 + seed), .005 * math.cos(i * 1.7 + seed); W, D = w / 2 - .003 - .004 * (i % 2), d / 2 - .003
            def f(x, y, z, z0=z0, dx=dx, dy=dy, W=W, D=D):
                p = rbox(x, y, z, (dx, dy, z0 + t / 2), (W, D, t / 2 + .0012), t * .5); u, v = ((x / s) % 1) - .5, ((y / s) % 1) - .5
                top = ss(z, z0 + t * .55, z0 + t * .95) if i == n - 1 else 0
                return p + .0042 * top * np.exp(-(np.minimum(.5 - np.abs(u), .5 - np.abs(v)) * s / .0060) ** 2) - .0014 * noise(x, y, z, 34)
            c.P(f, col if i % 2 == n % 2 or i == n - 1 else edge, (dx - W - .006, dx + W + .006, dy - D - .006, dy + D + .006, z0 - .006, z0 + t + .006), .0015)
        for i in range(0, n - 1, 2):   # the folds, joining a layer to the next
            z0 = (i + 1) * t; c.P(lambda x, y, z, z0=z0: smax(np.hypot((y + d / 2 - .010) / 1.15, z - z0) - t * .93, np.abs(x) - w / 2 + .004, .008) - .0012 * noise(x, y, z, 34), col, (-w / 2, w / 2, -d / 2 - t * 1.2 + .008, -d / 2 + t * 1.2 + .012, z0 - t, z0 + t), .002)
def boards(c, x0, x1, y0, y1, z0, z1, n, tones, along='x', gap=.004, r=.007):
    """An upright wall of n planks side by side along x or y, each a little its own height, depth and colour."""
    a0, a1 = (x0, x1) if along == 'x' else (y0, y1); w = (a1 - a0) / n
    for i in range(n):
        a = a0 + (i + .5) * w; t = tones[(i * 5 + 2) % len(tones)]; off = .0035 * math.sin(i * 2.7 + a0 * 9)
        if along == 'x': c.box((a, (y0 + y1) / 2 + off, z0), (w - gap, y1 - y0, z1 - z0), grain(t[0], t[1], 2), r, .0015)
        else: c.box(((x0 + x1) / 2 + off, a, z0), (x1 - x0, w - gap, z1 - z0), grain(t[0], t[1], 2), r, .0015)
def strap(c, pts, w, col, th=.0028, k=.001, n=6, buckle=None):
    """A flat belt lying along points in the x = const plane: pts are (y, z), `w` wide along x, set at x."""
    x0, P = pts[0], curve([(0, a, b) for a, b in pts[1]], n)
    def d(x, y, z):
        e = np.full(x.shape, 1e9)
        for a, b in zip(P[:-1], P[1:]): e = np.minimum(e, cap(0 * x, y, z, a, b, th, th))
        return smax(e, np.abs(x - x0) - w / 2, .0015)
    c.P(d, col, (x0 - w / 2, x0 + w / 2, P[:, 1].min() - th, P[:, 1].max() + th, P[:, 2].min() - th, P[:, 2].max() + th), k)
def frame_buckle(c, at, w, h, col=GOLD, r=.0024):
    """A buckle's square ring with its pin, facing -Y."""
    x, y, z = at; q = [(x - w, y, z - h), (x + w, y, z - h), (x + w, y, z + h), (x - w, y, z + h), (x - w, y, z - h)]
    for a, b in zip(q[:-1], q[1:]): c.rod(a, b, r, col, k=.001)
    c.rod((x, y - .001, z - h), (x, y - .001, z + h * .9), r * .7, col, k=.0008)
def grip(c, w, z0, z1, r, col, y=0.0, x=0.0):   # an arched handle over the hand's spot
    c.line([(x - w, y, z0), (x - w * .86, y, z0 + (z1 - z0) * .75), (x - w * .4, y, z1), (x + w * .4, y, z1), (x + w * .86, y, z0 + (z1 - z0) * .75), (x + w, y, z0)], r, col)
