"""
The clay kit for props: things modelled the way the Tripo townsfolk look (matte, soft-edged, hand-pressed). A prop is a list
of parts, each a signed distance with a colour. They are melted together with a small fillet and meshed once; every vertex
takes the colour of the part it lies on, darkened in the creases. bake() then thins the props and bakes colour and surface
onto one map per shop, so a whole shop's props are one material.

Metres, Blender's axes: Z up, a prop's front faces -Y, its base sits on z 0. Used by build_shop_props.py.
"""
import bpy, math, os
import numpy as np
import openvdb
import clay_cache
from concurrent.futures import ThreadPoolExecutor
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__))
pi, tau = math.pi, math.tau
BIG = .05
CPU = max(2, (os.cpu_count() or 4) // 3)   # three shops build side by side


# ---------------------------------------------------------------- distances (x, y, z are arrays)
def ss(v, lo, hi): t = np.clip((v - lo) / (hi - lo), 0, 1); return t * t * (3 - 2 * t)
def smin(p, q, k): h = np.maximum(k - np.abs(p - q), 0) / k; return np.minimum(p, q) - h * h * k * .25
def smax(p, q, k): return -smin(-p, -q, k)
def bump(v, c, w): return np.exp(-((v - c) / w) ** 2)
def ell(x, y, z, c, r):
    u, v, w = (x - c[0]) / r[0], (y - c[1]) / r[1], (z - c[2]) / r[2]
    k0 = np.sqrt(u * u + v * v + w * w); k1 = np.sqrt((u / r[0]) ** 2 + (v / r[1]) ** 2 + (w / r[2]) ** 2)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
def cap(x, y, z, p, q, r0, r1):
    d = [q[i] - p[i] for i in range(3)]; L = max(sum(v * v for v in d), 1e-12)
    t = np.clip(((x - p[0]) * d[0] + (y - p[1]) * d[1] + (z - p[2]) * d[2]) / L, 0, 1)
    return np.sqrt((x - p[0] - d[0] * t) ** 2 + (y - p[1] - d[1] * t) ** 2 + (z - p[2] - d[2] * t) ** 2) - (r0 + (r1 - r0) * t)
def rbox(x, y, z, c, h, r):   # half sizes h, corners rounded r
    q = [np.abs(v - c[i]) - (h[i] - r) for i, v in enumerate((x, y, z))]
    return np.sqrt(sum(np.maximum(v, 0) ** 2 for v in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - r
def poly2(u, v, P):   # signed distance to a closed polygon in 2D (negative inside)
    P = np.asarray(P, float); d = np.full(u.shape, 1e9); ins = np.zeros(u.shape, bool)
    for (ax, ay), (bx, by) in zip(P, np.roll(P, -1, 0)):
        ex, ey = bx - ax, by - ay; wx, wy = u - ax, v - ay
        t = np.clip((wx * ex + wy * ey) / max(ex * ex + ey * ey, 1e-14), 0, 1)
        d = np.minimum(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
        if ay != by: ins ^= ((ay > v) != (by > v)) & (u < (bx - ax) * (v - ay) / (by - ay) + ax)
    return np.where(ins, -1, 1) * np.sqrt(d)
def noise(x, y, z, f):   # soft lumps, about -1 to 1
    return (np.sin(f * (x + .7 * y) + 1.3) * np.sin(f * 1.13 * (z - .4 * x) + .4) + np.sin(f * .87 * (y + .6 * z) + 2.1) * np.sin(f * 1.31 * (x - .5 * z))) * .5
def curve(pts, n=5):   # a smooth line through a few points (Catmull-Rom), n steps between each two
    p = np.array([pts[0]] + list(pts) + [pts[-1]], float); out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, n + 1)[:-1]:
            out.append(.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return np.array(out + [p[-1]])


# ---------------------------------------------------------------- colours
def rgb(h):
    c = np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255]) / 255
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def paint(n, h): return np.tile(rgb(h), (n, 1))
def mix(c, h, t): t = np.clip(t, 0, 1).reshape(-1, 1); return c * (1 - t) + rgb(h) * t
# ---------------------------------------------------------------- what a thing is made of, drawn smooth and soft (Christian, 2026-12-23: "make sure theyre
# smooth and add textures to wood, stone, and other materials needing it"). Each gives a tone to multiply a colour by, about 1; _paint() presses the
# same lines into the normal map, so grain and joints catch the light. A colour says what it is by its `stuff`: ('wood', axis or None) or ('stone',).
_N = np.random.default_rng(23).standard_normal((32, 32, 32)).astype(np.float32); _N = (_N - _N.mean()) / (_N.std() * 1.3)
def soft_noise(x, y, z):   # smooth and without a pattern, one lump a unit, about -1 to 1
    p = [np.floor(v).astype(np.int64) for v in (x, y, z)]; f = [(v - q).astype(np.float32) for v, q in zip((x, y, z), p)]; f = [t * t * t * (t * (t * 6 - 15) + 10) for t in f]; i, j, k = (q & 31 for q in p); I, J, K = (i + 1) & 31, (j + 1) & 31, (k + 1) & 31; u, v, w = f
    return ((_N[i, j, k] * (1 - u) + _N[I, j, k] * u) * (1 - v) + (_N[i, J, k] * (1 - u) + _N[I, J, k] * u) * v) * (1 - w) + ((_N[i, j, K] * (1 - u) + _N[I, j, K] * u) * (1 - v) + (_N[i, J, K] * (1 - u) + _N[I, J, K] * u) * v) * w
def wood_tone(l, a, b, k=1.0, ring=.034):   # l along the grain, a and b across it, metres: year rings running long and wavy, parting round a knot here and there
    q = a + .62 * b + .020 * soft_noise(l * .9, a * 3, b * 3) + .006 * soft_noise(l * 3.1, a * 9 + 5, b * 9)
    U, V = l / .85, (a + .62 * b) / .24; i, j = np.floor(U), np.floor(V); h = np.abs(np.sin(i * 12.9898 + j * 78.233) * 43758.5453) % 1; dl, da = (U - i - .3 - .4 * h) * .85, (V - j - .5) * .24; kn = np.where(h < .22, np.exp(-(dl / .075) ** 2 - (da / .036) ** 2), 0)
    t = np.sin((q / ring + 1.5 * kn * np.sign(da)) * tau + 1.4 * soft_noise(l * .5, a * 6 + 9, b * 6)); line = ss(t, .25, 1.0)
    return 1 + k * (.05 - .20 * line + .09 * soft_noise(l * .7, a * 11, b * 11) - .34 * kn ** 1.5)
def stone_tone_(x, y, z, k=1.0):   # broad cloudy patches, soft pits
    m = soft_noise(x * 3.1, y * 3.1, z * 3.1) + .5 * soft_noise(x * 7.3 + 4, y * 7.3, z * 7.3); p = soft_noise(x * 17, y * 17, z * 17)
    return 1 + k * (.09 * m - .15 * ss(p, .55, 1.25) + .04 * ss(-p, .5, 1.2))
def brown(c):   # how much a colour (linear, n x 3) is bare wood's: warm, not too strong, not too light
    r, g, b = c[:, 0], c[:, 1], c[:, 2]; hi, lo = c.max(1), c.min(1); s = (hi - lo) / np.maximum(hi, 1e-4); hue = (g - b) / np.maximum(r - b, 1e-4)   # (brass and gold are yellower and purer)
    return ss(s, .35, .55) * (1 - ss(s, .90, .97)) * (1 - ss(hue, .40, .48) * ss(s, .80, .86)) * ss(hue, .10, .20) * (1 - ss(hue, .55, .68)) * (r >= g) * (g >= b) * ss(hi, .02, .05)
def woody(c, l, a, b, paint_=.4):   # a board's colour with its grain: full on bare wood, faint through paint
    w = brown(c); hi = c.max(1); s = (hi - c.min(1)) / np.maximum(hi, 1e-4); metal = np.maximum((1 - ss(s, .12, .25)) * (1 - ss(hi, .45, .60)), 1 - ss(hi, .03, .06))   # (iron and steel have none)
    return c * wood_tone(l, a, b, w + (1 - w) * (1 - metal) * paint_)[:, None]
def of(col, *stuff): col.stuff = stuff; return col
def dress(col, box):   # a part's colour with its material's texture on it; box: the part's, in metres. Small things stay plain clay
    if not callable(col): h = col; col = of(lambda x, y, z: paint(len(x), h), *(('wood', None) if brown(rgb(h)[None])[0] > .5 else ()))
    stuff = getattr(col, 'stuff', ()); d = [box[2 * i + 1] - box[2 * i] for i in range(3)]
    if not stuff or max(d) < .28: return col
    if stuff[0] == 'stone': return lambda x, y, z: col(x, y, z) * stone_tone_(x, y, z)[:, None]
    ax = stuff[1] if stuff[1] is not None else int(np.argmax(d)); k = min(1, max(d) / .6)
    def c(x, y, z): p = [x, y, z]; l = p.pop(ax); return woody(col(x, y, z), l, p[0], p[1], .4 * k)
    return c
def lumpy(h, dark, amt=.35, f=50): return lambda x, y, z: mix(paint(len(x), h), dark, amt * ss(noise(x, y, z, f), -.1, 1))
def grain(h, dark, axis=0, f=130, amt=.45):   # wood: long streaks along an axis
    def c(x, y, z):
        a = [x, y, z]; l = a.pop(axis); w = .012 * np.sin(l * 9) + .006 * np.sin(l * 23 + 1)
        return mix(paint(len(x), h), dark, .6 * amt * ss(np.sin((a[0] + w) * f + 1.7 * np.sin((a[1] + w) * f * .8)), -.6, 1))
    return of(c, 'wood', axis)
def stripes(a, b, width, axis=0, duty=.5):
    return lambda x, y, z: mix(paint(len(x), a), b, ss(np.abs((((x, y, z)[axis] / width) % 1) - .5) * 2, duty - .06, duty + .06))
def check(a, b, s, ax=(0, 1)):   # gingham: the two stripes crossing make the dark squares
    def c(x, y, z):
        p = (x, y, z); u, v = (ss(np.abs(((p[i] / s) % 1) - .5) * 2, .44, .56) for i in ax)
        return mix(paint(len(x), a), b, .5 * u + .5 * v)
    return c
def dots(a, b, s, r=.3, ax=(0, 2)):
    def c(x, y, z):
        p = (x, y, z); u, v = p[ax[0]] / s, p[ax[1]] / s; u = u + .5 * (np.floor(v) % 2)
        return mix(paint(len(x), a), b, 1 - ss(np.hypot(u % 1 - .5, v % 1 - .5), r * .85, r * 1.15))
    return c


# ---------------------------------------------------------------- lettering: a word's outline as a 2D distance
FONTS = {'round': 'Bungee-Regular.ttf', 'slab': 'Ultra-Regular.ttf'}   # the town's own sign fonts
_words = {}
def word(txt, size, font):
    """d(u, v) of a word centred on 0, `size` its capital height."""
    key = (txt, round(size, 4), font)
    if key in _words: return _words[key]
    cu = bpy.data.curves.new('w', 'FONT'); cu.body = txt; cu.font = bpy.data.fonts.load(font, check_existing=True)
    cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.resolution_u = 3; cu.size = 1; cu.space_line = .85
    ob = bpy.data.objects.new('w', cu); bpy.context.collection.objects.link(ob); bpy.context.view_layer.update()
    me = ob.to_mesh(); co = np.array([v.co[:2] for v in me.vertices])
    cnt = {}
    for p in me.polygons:
        for e in p.edge_keys: cnt[e] = cnt.get(e, 0) + 1
    seg = np.array([co[list(e)] for e, n in cnt.items() if n == 1])   # the outline: the edges one face uses
    ob.to_mesh_clear(); bpy.data.objects.remove(ob)
    seg = seg * size / np.ptp(seg.reshape(-1, 2)[:, 1]); mid = (seg.reshape(-1, 2).min(0) + seg.reshape(-1, 2).max(0)) / 2; seg = seg - mid
    lo, hi = seg.reshape(-1, 2).min(0) - .02, seg.reshape(-1, 2).max(0) + .02; st = size / 40
    U, V = np.arange(lo[0], hi[0], st), np.arange(lo[1], hi[1], st); u, v = np.meshgrid(U, V, indexing='ij')
    d = np.full(u.shape, 1e9); ins = np.zeros(u.shape, bool)
    for (ax, ay), (bx, by) in seg:
        ex, ey = bx - ax, by - ay; wx, wy = u - ax, v - ay; t = np.clip((wx * ex + wy * ey) / max(ex * ex + ey * ey, 1e-14), 0, 1)
        d = np.minimum(d, np.hypot(wx - ex * t, wy - ey * t))
        if ay != by: ins ^= ((ay > v) != (by > v)) & (u < (bx - ax) * (v - ay) / (by - ay) + ax)
    G = np.where(ins, -d, d)
    def f(a, b):
        i, j = np.clip((a - lo[0]) / st, 0, len(U) - 1.001), np.clip((b - lo[1]) / st, 0, len(V) - 1.001); I, J = i.astype(int), j.astype(int); i, j = i - I, j - J
        out = np.maximum(np.maximum(lo[0] - a, a - hi[0]), np.maximum(np.maximum(lo[1] - b, b - hi[1]), 0))
        return G[I, J] * (1 - i) * (1 - j) + G[I + 1, J] * i * (1 - j) + G[I, J + 1] * (1 - i) * j + G[I + 1, J + 1] * i * j + out
    f.w, f.h = hi[0] - lo[0] - .04, hi[1] - lo[1] - .04
    _words[key] = f
    return f


# ---------------------------------------------------------------- a prop
def rot(ax=0, ay=0, az=0):   # degrees, turned round X, then Y, then Z
    return np.array((Matrix.Rotation(math.radians(az), 3, 'Z') @ Matrix.Rotation(math.radians(ay), 3, 'Y') @ Matrix.Rotation(math.radians(ax), 3, 'X')))
class Clay:
    """Parts in their own space, set down by at(): `with c.at((x, y, z), az=30):` moves and turns what is added inside."""
    seen = False   # True inside clay_pictures.painted: only looked at, and laid down flat with the rest of the picture
    def __init__(s, name, vox=.0028, tris=1200):
        s.name, s.vox, s.tris, s.parts, s.R, s.t = name, vox, tris, [], np.eye(3), np.zeros(3)
    def at(s, t=(0, 0, 0), ax=0, ay=0, az=0): return _At(s, np.array(t, float), rot(ax, ay, az))
    def P(s, d, col, box, k=.003):
        R, t = s.R.copy(), s.t.copy(); col = dress(col, box)
        loc = lambda x, y, z: tuple(R[0, i] * (x - t[0]) + R[1, i] * (y - t[1]) + R[2, i] * (z - t[2]) for i in range(3))
        q = np.array([[box[0 + i], box[2 + j], box[4 + l]] for i in (0, 1) for j in (0, 1) for l in (0, 1)]) @ R.T + t
        s.parts.append((lambda x, y, z: d(*loc(x, y, z)), lambda x, y, z: col(*loc(x, y, z)), tuple(np.stack([q.min(0) - .006, q.max(0) + .006], 1).ravel()), k))
    # shapes
    def ball(s, c, r, col, k=.003, lump=0.0, f=60):
        r = (r,) * 3 if np.isscalar(r) else r; q = (lambda x, y, z: paint(len(x), col)) if isinstance(col, int) else (lambda x, y, z: col(x, y, z)) if callable(col) else col   # (a ball is a cushion, a bun, a bush: never a board; build_cabin_clay.py's slots go through as they are)
        s.P(lambda x, y, z: ell(x, y, z, c, r) - lump * noise(x, y, z, f), q, sum(((c[i] - r[i], c[i] + r[i]) for i in range(3)), ()), k)
    def rod(s, p, q, r, col, r1=None, k=.002):
        r1 = r if r1 is None else r1; m = max(r, r1)
        s.P(lambda x, y, z: cap(x, y, z, p, q, r, r1), col, sum(((min(p[i], q[i]) - m, max(p[i], q[i]) + m) for i in range(3)), ()), k)
    def line(s, pts, r, col, r1=None, k=.0015, n=5):   # a rolled string of clay through points
        L = curve(pts, n); r1 = r if r1 is None else r1; rs = np.linspace(r, r1, len(L)); m = max(r, r1)
        def d(x, y, z):
            e = np.full(x.shape, 1e9)
            for i in range(len(L) - 1): e = np.minimum(e, cap(x, y, z, L[i], L[i + 1], rs[i], rs[i + 1]))
            return e
        s.P(d, col, tuple(np.stack([L.min(0) - m, L.max(0) + m], 1).ravel()), k)
    def box(s, c, size, col, r=.006, k=.002, sag=0.0):   # c: the middle of its bottom
        h = [v / 2 for v in size]; c = (c[0], c[1], c[2] + h[2]); r = min(r, *[v * .98 for v in h])
        s.P(lambda x, y, z: rbox(x, y, z, c, h, r) - sag * noise(x, y, z, 24), col, sum(((c[i] - h[i] - sag, c[i] + h[i] + sag) for i in range(3)), ()), k)
    def lathe(s, prof, col, c=(0, 0, 0), r=.002, k=.002, ribs=0, rib=0.0, sq=1.0):
        """Turned: prof is the closed outline (radius, height) of half its section. ribs: pressed flutes round it."""
        P = np.asarray(prof, float); m = P[:, 0].max() + r + rib
        def d(x, y, z):
            q = np.hypot(x - c[0], (y - c[1]) / sq); e = poly2(q, z - c[2], P) - r
            return e - rib * np.abs(np.sin(np.arctan2(y - c[1], x - c[0]) * ribs / 2)) * ss(q, .3 * m, .6 * m) if ribs else e
        s.P(d, col, (c[0] - m, c[0] + m, c[1] - m * max(sq, 1), c[1] + m * max(sq, 1), c[2] + P[:, 1].min() - r, c[2] + P[:, 1].max() + r), k)
    def cyl(s, c, r, h, col, edge=.004, k=.002, r1=None):   # c: the middle of its bottom
        r1 = r if r1 is None else r1; e = min(edge, h * .45, min(r, r1) * .9)
        s.lathe([(0, e), (r - e, e), (r1 - e, h - e), (0, h - e)], col, c, e, k)
    def cup(s, c, r, h, col, wall=.005, r0=None, inside=None, fill=None, level=.8, k=.002):
        """An open vessel; `inside` colours what it holds up to `level` of its height."""
        r0 = r if r0 is None else r0; w = wall / 2
        s.lathe([(0, w), (r0 - w, w), (r - w, h - w), (r - wall - w * .2, h - w), (r0 - wall, wall * 1.4), (0, wall * 1.4)], col, c, w * .9, k)
        if fill is not None:
            z = h * level; q = r0 + (r - r0) * level - wall; s.lathe([(0, wall), (max(r0 - wall - .001, .001), wall), (max(q - .001, .001), z), (0, z)], fill, c, .001, k=.0008)
    def torus(s, c, R, r, col, axis=2, flat=1.0, k=.002, arc=None):
        def d(x, y, z):
            p = [x - c[0], y - c[1], z - c[2]]; h = p.pop(axis); e = np.hypot(np.hypot(p[0], p[1]) - R, h / flat) - r
            return e if arc is None else np.maximum(e, arc(p[0], p[1]))
        m = [R + r] * 3; m[axis] = r * max(flat, 1); s.P(d, col, sum(((c[i] - m[i], c[i] + m[i]) for i in range(3)), ()), k)
    def slab(s, outline, th, col, c=(0, 0, 0), r=.003, k=.002):   # a flat cut-out standing up: outline in (x, z), th thick along y
        P = np.asarray(outline, float)
        s.P(lambda x, y, z: smax(poly2(x - c[0], z - c[2], P) - r, np.abs(y - c[1]) - th / 2, r), col, (c[0] + P[:, 0].min() - r, c[0] + P[:, 0].max() + r, c[1] - th / 2, c[1] + th / 2, c[2] + P[:, 1].min() - r, c[2] + P[:, 1].max() + r), k)
    def flat(s, outline, th, col, c=(0, 0, 0), r=.002, k=.0015):   # the same lying down: outline in (x, y), its underside on c
        P = np.asarray(outline, float)
        s.P(lambda x, y, z: smax(poly2(x - c[0], y - c[1], P) - r, np.abs(z - c[2] - th / 2) - th / 2, r), col, (c[0] + P[:, 0].min() - r, c[0] + P[:, 0].max() + r, c[1] + P[:, 1].min() - r, c[1] + P[:, 1].max() + r, c[2], c[2] + th), k)
    def text(s, txt, c, size, col, th=.004, font='round', k=.0012, up=False, wall=None):
        """Words painted flat on what this piece already has there, facing -Y (or lying, facing up), never raised (Kevin, 2026-12-28). c: their middle, within
        `th` of the surface. wall: for words that are a piece of their own, the y of the surface behind them: they are sunk in it, their face a hair
        proud. Colour 0 without a wall is a neon tube hanging free: the only letters with a depth."""
        f = word(txt, size, os.path.join(HERE, 'fonts', FONTS.get(font, font))); w, h = f.w / 2 + .003, f.h / 2 + .003; S = getattr(s, 'S', 1)
        if s.seen or wall is not None or isinstance(col, int) and col == 0:
            y = c[1] if wall is None else wall + th - .001 - .0007 * S
            return s.P(lambda x, y_, z: smax(f(x - c[0], z - c[2]), np.abs(y_ - y) - th, .0015), col, (c[0] - w, c[0] + w, y - th, y + th, c[2] - h, c[2] + h), k)
        hue = col if callable(col) else lambda x, y, z: paint(len(x), col)
        at = lambda x, y, z: (f(x - c[0], y - c[1]), z - c[2]) if up else (f(x - c[0], z - c[2]), c[1] - y)   # the letters, and how far out of the surface
        n = s.R[:, 2] if up else -s.R[:, 1]; s._lands(txt, f, c, th, up, n, S)
        def ink(x, y, z): d, o = at(x, y, z); return np.column_stack((hue(x, y, z), (o > -th - .02) * (1 - ss(d, -.0003, .0005))))
        s.ink(ink, (c[0] - w, c[0] + w, c[1] - h, c[1] + h, c[2] - th - .02, c[2] + th) if up else (c[0] - w, c[0] + w, c[1] - th, c[1] + th + .02, c[2] - h, c[2] + h), n)
    def ink(s, ink, box, out=None):
        """Paint on what this piece already has inside `box`. ink(x, y, z): its colour and how much of it, n x 4. out: the way the painted face looks."""
        s.P(lambda x, y, z: x, ink, box); _, m, b, _ = s.parts.pop()
        def inked(d, q):
            def col_(x, y, z):
                got, i = m(x, y, z), q(x, y, z); a = got[:, 3].copy(); on = np.nonzero(a > 0)[0]
                if out is not None and len(on): p = [v[on] for v in (x, y, z)]; a[on] *= d(*(v + .001 * g for v, g in zip(p, out))) > d(*(v - .001 * g for v, g in zip(p, out)))   # not the back of a thin board
                return i * (1 - a[:, None]) + got[:, :3] * a[:, None]
            return col_
        s.parts = [(d, inked(d, q), b2, k2) if all(b[i] < b2[i + 1] and b2[i] < b[i + 1] for i in (0, 2, 4)) else (d, q, b2, k2) for d, q, b2, k2 in s.parts]
    def _lands(s, txt, f, c, th, up, n, S):   # says so when there is nothing behind the words to paint them on
        u, v = (g.ravel() for g in np.meshgrid(np.linspace(-f.w / 2, f.w / 2, 90), np.linspace(-f.h / 2, f.h / 2, 24))); i = f(u, v) < 0; u, v = u[i], v[i]; o = np.zeros(len(u))
        p = np.column_stack((c[0] + u, c[1] + v, c[2] + o) if up else (c[0] + u, c[1] + o, c[2] + v)) / S @ s.R.T + s.t; ins = [scene(s.parts, *(p + n * e / S).T) < 0 for e in np.linspace(th + .001, -th - .019, 14)]
        on = np.mean(np.any(ins, 0) & ~ins[0]) if s.parts and len(u) else 0
        if on < .9: print('WORDS OFF: %s %r: %d%% of it on a surface%s' % (s.name, txt, on * 100, ', %d%% buried' % (100 * np.mean(ins[0])) if s.parts else ', it needs a wall='), flush=True)
class _At:
    def __init__(s, c, t, R): s.c, s.t, s.R = c, t, R
    def __enter__(s): c = s.c; s.old = c.R, c.t; c.t = c.R @ s.t + c.t; c.R = c.R @ s.R; return c
    def __exit__(s, *_): s.c.R, s.c.t = s.old


# ---------------------------------------------------------------- mesh it (the recipe of the townsfolk)
def scene(parts, x, y, z, own=False):
    d = np.full(x.shape, BIG, np.float32); near = d.copy(); nxt = d.copy(); idx = np.zeros(x.shape, np.int16)
    lo = (x.min(), y.min(), z.min()); hi = (x.max(), y.max(), z.max())
    for i, (f, _, b, k) in enumerate(parts):
        if any(hi[j] < b[2 * j] - .01 or lo[j] > b[2 * j + 1] + .01 for j in range(3)): continue
        out = np.maximum(np.maximum(np.maximum(b[0] - x, x - b[1]), np.maximum(b[2] - y, y - b[3])), np.maximum(b[4] - z, z - b[5]))
        e = np.maximum(f(x, y, z), out).astype(np.float32); d = smin(d, e, k)
        if own:
            m = e < near; nxt = np.where(m, near, np.minimum(nxt, e)); idx = np.where(m, i, idx); near = np.where(m, e, near)
    return (d, idx, nxt - near) if own else d + .0005 * noise(x, y, z, 42)   # hand-pressed, never quite true
SCULPTED = []   # each sculpted piece's parts, for bake() to colour from
def sculpt(c):
    """The prop as one dense mesh with a colour per vertex, its lowest point on z 0. `foot`: how high its own z 0 is (ivy hangs below its pot)."""
    B, V, parts = 24, c.vox, c.parts; k = clay_cache.key('sculpt', V, parts, scene, noise, ss, _sculpted); z = clay_cache.load(k)
    if z is None: z = dict(zip(('pts', 'quads', 'cols', 'dark'), _sculpted(B, V, parts))); clay_cache.save(k, **z)
    pts, quads, cols, dark = z['pts'].copy(), z['quads'], z['cols'], z['dark']
    low = float(pts[:, 2].min()); foot = max(0, -low); pts[:, 2] -= pts[:, 2].min()
    me = bpy.data.meshes.new(c.name); me.from_pydata(pts, [], quads); me.update()
    me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', cols.ravel()); me.attributes.new('Dark', 'FLOAT', 'POINT').data.foreach_set('value', dark)
    ob = bpy.data.objects.new(c.name, me); ob['foot'] = float(foot); ob['low'] = low; ob['clay'] = len(SCULPTED); SCULPTED.append(parts); bpy.context.collection.objects.link(ob); only(ob); bpy.ops.object.shade_smooth()
    return ob
def _sculpted(B, V, parts):   # its points, faces, colours and creases
    b = np.array([p[2] for p in parts]); LO = b[:, 0::2].min(0) - 3 * V; N = np.ceil((b[:, 1::2].max(0) + 3 * V - LO) / V / B).astype(int) * B
    G = np.empty(tuple(N), np.float32)
    def block(ijk):
        m = LO + (np.array(ijk) + B / 2) * V; r = B * V * .87; g = np.linspace(-.5, .5, 5) * B * V
        e = scene(parts, *np.meshgrid(*(m[i] + g for i in range(3)), indexing='ij')); s = tuple(slice(v, v + B) for v in ijk)
        if e.min() > r * .45 or e.max() < -r * .45: G[s] = e.flat[62]; return
        G[s] = scene(parts, *np.meshgrid(*((LO[i] + (ijk[i] + np.arange(B)) * V).astype(np.float32) for i in range(3)), indexing='ij'))
    with ThreadPoolExecutor(CPU) as ex:
        list(ex.map(block, [(i, j, k) for i in range(0, N[0], B) for j in range(0, N[1], B) for k in range(0, N[2], B)]))
        grid = openvdb.FloatGrid(BIG); grid.copyFromArray(G)
        pts, quads = grid.convertToQuads(isovalue=0.0); pts = pts * V + LO; quads = quads[:, ::-1]
        fn = np.cross(pts[quads[:, 2]] - pts[quads[:, 0]], pts[quads[:, 3]] - pts[quads[:, 1]]); vn = np.zeros_like(pts)
        for j in range(4): np.add.at(vn, quads[:, j], fn)
        vn /= np.maximum(np.linalg.norm(vn, axis=1), 1e-12)[:, None]; q = max(1, len(pts) // 400)
        if np.mean(scene(parts, *(pts[::q] + vn[::q] * .003).T)) < 0: vn = -vn; quads = quads[:, ::-1]
        o = np.argsort((pts[:, 2] // .04) * 1e4 + (pts[:, 0] // .04) * 100 + pts[:, 1] // .04); cols = np.empty((len(pts), 4), np.float32); cols[:, 3] = 1; dark = np.empty(len(pts), np.float32)
        def tint(ii):
            x, y, z = pts[ii].T; _, idx, near = scene(parts, x, y, z, True); col = np.empty((len(ii), 3))
            for i in np.unique(idx): m = idx == i; col[m] = parts[i][1](x[m], y[m], z[m])
            shade = 1 - .22 * (1 - ss(near, 0, .0045))              # a soft dark line where two parts meet
            for h, w in ((.004, .30), (.016, .26)): shade = shade * (1 - w * (1 - ss(scene(parts, *(pts[ii] + vn[ii] * h).T) / h, .15, .95)))   # and in every crease
            dark[ii] = shade * (1 + .035 * noise(x, y, z, 26)); cols[ii, :3] = col * dark[ii][:, None]
        list(ex.map(tint, np.array_split(o, max(1, min(200, len(o) // 500)))))
    return pts, quads, cols, dark
def only(*obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def bake(his, tris, res, name, cage=.008):   # cage: how far out its rays start; less for small things close together, or they hit a neighbour
    """Thin each dense prop to its share of triangles, lay them all on one map and bake colour and surface onto it. Returns
    {name: object}, each at its own origin, all with one material. The colour map is twice `res` a side (8192 at most), each pixel painted from
    the parts' own colours where it lies on the dense prop: the vertices' colours are 1 to 3 cm apart on a big piece, a blur up close
    (Christian, 2026-12-22: "everything is so low resolution"). Creases and the normal map, both soft, are half its size."""
    los = []; x = 0.0; res = min(res * 2, 8192); half = res // 2; at = []
    for hi, n in zip(his, tris):   # spread out, so no prop bakes onto its neighbour
        lo = hi.copy(); lo.data = hi.data.copy(); lo.name = hi.name + '_lo'; bpy.context.collection.objects.link(lo); only(lo); _thin(lo, n)
        lo.data.color_attributes.remove(lo.data.color_attributes['Col']); lo.data.materials.clear()
        if 'clay' in hi: lo.data.attributes.remove(lo.data.attributes['Dark'])
        else: hi.data.attributes.new('Dark', 'FLOAT', 'POINT').data.foreach_set('value', np.ones(len(hi.data.vertices), np.float32))   # 1.0's furniture (clay_furniture.py): its colour, creases and all, is on its own close-set vertices
        v = np.empty(len(hi.data.vertices) * 3, np.float32); hi.data.vertices.foreach_get('co', v); x0 = float(v[::3].min()); w = float(v[::3].max()) - x0 + .3; hi.location.x = lo.location.x = x + .15 - x0; x += w;   # (by its own edges: not every piece is centred, and _paint tells them apart by x)
        los.append(lo); at.append((x, lo.location.x, hi['low'], SCULPTED[hi['clay']]) if 'clay' in hi else (x, 0, 0, None))
    def got(coll, what, size, kind): a = np.empty(len(coll) * size, kind); coll.foreach_get(what, a); return a
    k = clay_cache.key('bake', res, cage, at, _paint, bake, [[got(o.data.vertices, 'co', 3, np.float32), got(o.data.loops, 'vertex_index', 1, np.int32), [got(q.data, 'color' if q.data_type == 'FLOAT_COLOR' else 'value', 4 if q.data_type == 'FLOAT_COLOR' else 1, np.float32) for q in o.data.attributes if q.name in ('Col', 'Dark')]] for o in (*his, *los)]); z = clay_cache.load(k)
    if z:   # nothing on the map has changed: last time's
        tex = bpy.data.images.new(name + 'Clay', res, res); nrm = bpy.data.images.new(name + 'ClayNormal', half, half); nrm.colorspace_settings.name = 'Non-Color'
        mt = bpy.data.materials.new(name + 'Clay'); mt.use_nodes = True; nt = mt.node_tree; bs = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); T, Nn = (nt.nodes.new('ShaderNodeTexImage') for _ in range(2)); T.image, Nn.image = tex, nrm; bs.inputs['Roughness'].default_value = .78
        for img, q in ((tex, 'tex'), (nrm, 'nrm')): img.pixels.foreach_set(z[q].astype(np.float32) / 255)
        for i, lo in enumerate(los): lo.data.materials.append(mt); lo.data.uv_layers.new(name='UVMap').data.foreach_set('uv', z[f'uv{i}'])
        return _baked(his, los, tex, nrm, T, Nn, bs, nt)
    gap = 6 / res; only(*los); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=gap); bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True, margin_method='FRACTION', margin=gap)
    bpy.ops.object.mode_set(mode='OBJECT')
    tex = bpy.data.images.new(name + 'Clay', res, res); nrm = bpy.data.images.new(name + 'ClayNormal', half, half); nrm.colorspace_settings.name = 'Non-Color'
    where = bpy.data.images.new('where', res, res, float_buffer=True); drk = bpy.data.images.new('dark', half, half); where.colorspace_settings.name = drk.colorspace_settings.name = 'Non-Color'
    mt = bpy.data.materials.new(name + 'Clay'); mt.use_nodes = True; nt = mt.node_tree; bs = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    T, Nn, W, D = (nt.nodes.new('ShaderNodeTexImage') for _ in range(4)); T.image, Nn.image, W.image, D.image = tex, nrm, where, drk; bs.inputs['Roughness'].default_value = .78
    for lo in los: lo.data.materials.append(mt)
    hm = bpy.data.materials.new('hi'); hm.use_nodes = True; hn = hm.node_tree; hb = next(n for n in hn.nodes if n.type == 'BSDF_PRINCIPLED'); hb.inputs['Emission Strength'].default_value = 1
    v = hn.nodes.new('ShaderNodeAttribute'); v.attribute_name = 'Dark'; g = hn.nodes.new('ShaderNodeNewGeometry'); off = hn.nodes.new('ShaderNodeVectorMath'); off.inputs[1].default_value = (100,) * 3; hn.links.new(g.outputs['Position'], off.inputs[0])   # (light is never negative)
    for hi in his: hi.data.materials.clear(); hi.data.materials.append(hm)
    only(*his); bpy.ops.object.join(); his = [bpy.context.view_layer.objects.active]   # one mesh: a bake looks through every object for every pixel
    v_ = np.empty(len(his[0].data.vertices) * 3, np.float32); his[0].data.vertices.foreach_get('co', v_); low = (v_.reshape(-1, 3) @ np.array(his[0].matrix_world)[:3, :3].T + np.array(his[0].matrix_world)[:3, 3]).min(0)   # (a fixed -1.6 threw away the river's last bends and the pond: their snow took a log's colour)
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 1; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = CPU
    bk = sc.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = cage; bk.max_ray_distance = .025
    one = []   # a copy of them all as one mesh: one bake for the shop (a bake costs about 10 s to start, however small)
    for lo in los: o = lo.copy(); o.data = lo.data.copy(); bpy.context.collection.objects.link(o); one.append(o)
    only(*one); bpy.ops.object.join(); one = bpy.context.view_layer.objects.active
    for node, kind, out, edge in ((W, 'EMIT', off.outputs[0], 6), (D, 'EMIT', v.outputs['Fac'], 4), (Nn, 'NORMAL', None, 4)):
        if out: hn.links.new(out, hb.inputs['Emission Color'])
        nt.nodes.active = node; bk.margin = edge; only(one, *his); bpy.ops.object.bake(type=kind)
    if any(a[3] is None for a in at):
        c = hn.nodes.new('ShaderNodeVertexColor'); c.layer_name = 'Col'; hn.links.new(c.outputs['Color'], hb.inputs['Emission Color']); nt.nodes.active = T; bk.margin = 6; only(one, *his); bpy.ops.object.bake(type='EMIT')
    bpy.data.objects.remove(one); nt.nodes.remove(W); nt.nodes.remove(D)
    tex.pixels.foreach_set(_paint(where, drk, res, at, tex, nrm, low))
    for img in (where, drk): bpy.data.images.remove(img)
    clay_cache.save(k, tex=np.rint(_px(tex) * 255).astype(np.uint8), nrm=np.rint(_px(nrm) * 255).astype(np.uint8), **{f'uv{i}': got(lo.data.uv_layers.active.data, 'uv', 2, np.float32) for i, lo in enumerate(los)})
    return _baked(his, los, tex, nrm, T, Nn, bs, nt)
def _px(img): a = np.empty(len(img.pixels), np.float32); img.pixels.foreach_get(a); return a
def _baked(his, los, tex, nrm, T, Nn, bs, nt):   # the maps packed and wired up, the dense props gone
    for img in (tex, nrm): img.update(); img.file_format = 'PNG'; img.pack()
    nt.links.new(T.outputs['Color'], bs.inputs['Base Color'])
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(Nn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bs.inputs['Normal'])
    for lo in los: lo.location.x = 0
    for hi in his: bpy.data.objects.remove(hi)
    return {lo.name[:-3]: lo for lo in los}
def _thin(o, n):   # to n triangles, or last time's if the mesh is the same
    def got(coll, what, size, kind): a = np.empty(len(coll) * size, kind); coll.foreach_get(what, a); return a
    me = o.data; k = clay_cache.key('thin', n, got(me.vertices, 'co', 3, np.float32), got(me.loops, 'vertex_index', 1, np.int32), got(me.polygons, 'loop_total', 1, np.int32), got(me.polygons, 'use_smooth', 1, bool)); z = clay_cache.load(k)
    if z:
        thin = bpy.data.meshes.new(o.name); thin.from_pydata(z['co'].reshape(-1, 3), [], z['tri'].reshape(-1, 3)); thin.update(); thin.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); [thin.attributes.new('Dark', 'FLOAT', 'POINT') for _ in range('Dark' in me.attributes)]
        thin.polygons.foreach_set('use_smooth', z['smooth']); o.data = thin; bpy.data.meshes.remove(me); return
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, n / 2 / len(me.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
    if all(p == 3 for p in got(o.data.polygons, 'loop_total', 1, np.int32)): clay_cache.save(k, co=got(o.data.vertices, 'co', 3, np.float32), tri=got(o.data.loops, 'vertex_index', 1, np.int32), smooth=got(o.data.polygons, 'use_smooth', 1, bool))
def _paint(where, drk, res, at, tex, nrm, low):
    """The colour map's pixels (sRGB): each takes the colour of the part it lies on, there. at: (where it ends along x, its middle, its lowest point, its parts or None: `tex` has its colour already) of each prop. low: the lowest x, y, z of them all."""
    q = np.empty(res * res * 4, np.float32); where.pixels.foreach_get(q); q = q.reshape(-1, 4)[:, :3]; on = np.nonzero((q > 100 + low - .05).all(1))[0]; q = q[on] - 100   # (the bake's margin is part black: a point half way to nowhere took any part's colour, flecks along every seam)
    half = res // 2; k = np.empty(half * half * 4, np.float32); drk.pixels.foreach_get(k); k = k.reshape(half, half, 4)[:, :, 0]; k = np.where(k < .02, 1, k)   # (black: the bake missed the prop there)
    k = np.repeat(np.repeat(k, 2, 0), 2, 1); k[:, 1:-1] = (k[:, :-2] + 2 * k[:, 1:-1] + k[:, 2:]) / 4; k[1:-1] = (k[:-2] + 2 * k[1:-1] + k[2:]) / 4; k = k.ravel()[on]
    out = np.empty(res * res * 4, np.float32); tex.pixels.foreach_get(out); out = out.reshape(-1, 4); out[:, 3] = 1; whose = np.searchsorted([a[0] for a in at], q[:, 0]).clip(0, len(at) - 1)
    def some(job):
        ii, X, low, parts = job; x, y, z = (q[ii] - (X, 0, -low)).astype(float).T; _, idx, _n = scene(parts, x, y, z, True); c = np.empty((len(ii), 3))
        for i in np.unique(idx): m = idx == i; c[m] = parts[i][1](x[m], y[m], z[m])
        c = np.clip(c * k[ii][:, None], 0, 1); out[on[ii], :3] = np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
    jobs = []
    for i, (_e, X, low, parts) in enumerate(at):
        ii = np.nonzero(whose == i)[0]
        if len(ii) and parts: ii = ii[np.lexsort((q[ii, 1] // .06, q[ii, 0] // .06, q[ii, 2] // .06))]; jobs += [(j, X, low, parts) for j in np.array_split(ii, max(1, len(ii) // 20000))]   # near one another, so few parts reach each lot
    with ThreadPoolExecutor(CPU) as ex: list(ex.map(some, jobs))
    # the grain and the stone's pits, pressed into the surface: dark lines lie low. Where the tone jumps (a letter, another part) nothing is cut
    l = np.zeros(res * res, np.float32); l[on] = np.log(np.maximum(out[on, :3] @ np.float32([.3, .59, .11]), .02)) - np.log(np.maximum(k, .02)) / 2.4; l = l.reshape(half, 2, half, 2).mean((1, 3)); f_ = np.zeros(res * res, np.float32); f_[on] = 1; f_ = f_.reshape(half, 2, half, 2).mean((1, 3)) > .99
    m = np.empty(half * half * 4, np.float32); nrm.pixels.foreach_get(m); m = m.reshape(half, half, 4)
    for ax, ch in ((1, 0), (0, 1)):
        a, b = np.roll(l, 1, ax), np.roll(l, -1, ax); g = np.where(np.roll(f_, 1, ax) & np.roll(f_, -1, ax) & f_, b - a, 0); g = g * (1 - ss(np.abs(g), .10, .22)); m[:, :, ch] = np.clip(m[:, :, ch] - .45 * g, 0, 1)
    nrm.pixels.foreach_set(m.ravel())
    hole = np.ones(res * res, bool); hole[on] = False; c = out[:, :3].reshape(res, res, 3); w = (~hole).astype(np.float32).reshape(res, res, 1); lots = []   # the empty map takes its neighbours' colour: its black showed along every seam from afar
    while len(c) > 4:
        lots.append((c, w)); a = c * w; n = len(c) // 2; f = lambda v: v.reshape(n, 2, n, 2, -1).sum((1, 3)); q_ = f(w); c = f(a) / np.maximum(q_, 1e-6); w = np.minimum(q_, 1)
    for a, b in reversed(lots): c = np.where(b > 0, a, np.repeat(np.repeat(c, 2, 0), 2, 1))
    out[:, :3] = c.reshape(-1, 3); return out.ravel()
