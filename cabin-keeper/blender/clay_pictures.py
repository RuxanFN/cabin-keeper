"""
Pictures for the walls of the east side's shops: flat paintings in carved frames. People come from the townsfolk's own kit (godot/tools/tripo/clay.py),
so a portrait looks like somebody from the town; they and the animals are sculpted, looked at from the front and laid down as paint (`painted`), never
pressed into relief. Landscapes and posters are painted straight on (`canvas`). Metres; a picture hangs on a wall at y 0 facing -Y, its middle on the
origin. Give a picture its own small piece (S about its height): it then gets its share of the room's map, and stays sharp up close.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from clay_pictures import *
from clay_kit import soft_noise, scene, CPU, ThreadPoolExecutor
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'tools', 'tripo'))
_argv, sys.argv = sys.argv, ['', '--', '']; import clay as folk; sys.argv = _argv   # the townsfolk's own kit (it reads argv): a portrait's face, hair and beard are made with it
GILT, GILT2 = 0xD2A048, 0x7E5420
SKINS = {'fair': (0xF3CFB4, 0xE07A6C), 'tan': (0xE4B28D, 0xD9705A), 'brown': (0x9F6E4D, 0xA84A34), 'dark': (0x7E5038, 0xA8452F)}   # the townsfolk's: skin, blush

class painted:
    """`with painted(c, w, h):` a flat picture w x h on the wall, its middle on the origin (Christian: no 3D pictures or portraits). Whatever is sculpted
    inside, in the picture's own space, is only what the painter saw: it is looked at from the front, shaded, and laid down as paint on one flat canvas."""
    def __init__(s, c, w, h, y=-.010, stroke=1.0, cut=None): s.c, s.w, s.h, s.y, s.k, s.cut = c, w, h, y, stroke, cut   # cut(x, z) > 0: not there (an oval, a hole)
    def __enter__(s): c = s.c; s.old = c.parts, c.R, c.t; c.parts, c.R, c.t, c.seen = [], np.eye(3), np.zeros(3), True; return c
    def __exit__(s, *e):
        c, (w, h) = s.c, (s.w, s.h); seen = c.parts; c.parts, c.R, c.t = s.old; c.seen = False
        if e[0]: return
        im = look(seen, w / c.S, h / c.S); H, W = im.shape[:2]
        def col(x, y, z):
            u, v = np.clip((x / w + .5) * W - .5, 0, W - 1.001), np.clip((.5 - z / h) * H - .5, 0, H - 1.001); i, j = u.astype(int), v.astype(int); a, b = (u - i)[:, None], (v - j)[:, None]
            return ((im[j, i] * (1 - a) + im[j, i + 1] * a) * (1 - b) + (im[j + 1, i] * (1 - a) + im[j + 1, i + 1] * a) * b) * (1 + s.k * (.035 * strokes(x, z, 35, 9 / max(w, .3)) + .025 * strokes(x, z, -30, 14 / max(w, .3))))[:, None]
        c.P(lambda x, y, z: np.maximum(np.maximum(s.y - y, y), np.maximum(np.maximum(np.abs(x) - w / 2, np.abs(z) - h / 2), s.cut(x, z) if s.cut else -9)), col, (-w / 2, w / 2, s.y, 0, -h / 2, h / 2), .001)
def look(parts, w, h, px=620):
    """What stands in parts, seen straight on from -Y, as a picture (rows, columns, colour)."""
    n = px / max(w, h); W, H = int(w * n), int(h * n); im = np.ones((H, W, 3)); y0 = min(b[2] for _, _, b, _ in parts); y1 = max(b[3] for _, _, b, _ in parts); L = np.array([-.42, -.62, .66])
    def tile(at):
        j, i = at; J, I = np.meshgrid(np.arange(j, min(j + 40, H)), np.arange(i, min(i + 40, W)), indexing='ij'); shp = J.shape; x, z = (((I + .5) / n - w / 2).ravel(), (h / 2 - (J + .5) / n).ravel()); y = np.full(x.shape, y0); on = np.ones(x.shape, bool)
        near = [q for q in parts if q[2][0] < x.max() + .06 and q[2][1] > x.min() - .06 and q[2][4] < z.max() + .06 and q[2][5] > z.min() - .06]
        for _ in range(300):
            d = scene(near, x[on], y[on], z[on]) if on.any() else 0
            if not on.any(): break
            y[on] += np.maximum(np.minimum(d, .012) * .75, .0002); k = np.flatnonzero(on); on[k[(d < .0005) | (y[k] > y1)]] = False
        _, idx, gap = scene(near, x, y, z, True); col = np.ones((len(x), 3))
        for q in np.unique(idx): m = idx == q; col[m] = near[q][1](x[m], y[m], z[m])
        e = .0012; N = np.stack([scene(near, x + e, y, z) - scene(near, x - e, y, z), scene(near, x, y + e, z) - scene(near, x, y - e, z), scene(near, x, y, z + e) - scene(near, x, y, z - e)], 1); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
        s = 1 + .42 * np.clip(N @ L - L @ (0, -1, 0), -1, .6)
        for a, b in ((.004, .22), (.016, .24), (.05, .16)): s = s * (1 - b * (1 - ss(scene(near, x + N[:, 0] * a, y + N[:, 1] * a, z + N[:, 2] * a) / a, .1, .95)))
        im[j:j + shp[0], i:i + shp[1]] = (col * (s * (1 - .18 * (1 - ss(gap, 0, .004))))[:, None]).reshape(*shp, 3)
    with ThreadPoolExecutor(CPU) as ex: list(ex.map(tile, [(j, i) for j in range(0, H, 40) for i in range(0, W, 40)]))
    return im

# ---------------------------------------------------------------- frames, plates, paint
def strokes(x, z, a=35, f=16): r = math.radians(a); u, v = x * math.cos(r) + z * math.sin(r), z * math.cos(r) - x * math.sin(r); return soft_noise(u * f * .5, u * 0 + 3.3, v * f * 3)
def moulded(c, w, h, a=GILT, a2=GILT2, t=.07, oval=False, carved=True, deep=1.0):
    """A carved frame round a w x h opening (the canvas shows w x h)."""
    W, H = w / 2 + t, h / 2 + t
    def u(x, z): return (1 - np.hypot(x / W, z / H)) * min(W, H) / t if oval else np.minimum(W - np.abs(x), H - np.abs(z)) / t   # 0 its outer edge, 1 its inner
    def along(x, z): return np.arctan2(z / H, x / W) * (W + H) / 2 if oval else np.where(W - np.abs(x) < H - np.abs(z), z, x)
    def out(x, z): e = u(x, z); return deep * (.016 + .026 * bump(e, .30, .22) + .014 * bump(e, .88, .09) + ((.0045 * np.cos(along(x, z) * tau / .034) * bump(e, .30, .20) + .003 * np.cos(along(x, z) * tau / .017) * bump(e, .88, .08)) if carved else 0))
    c.P(lambda x, y, z: smax(np.maximum(-y - out(x, z), y - .004) * .7, np.maximum(-u(x, z), u(x, z) - 1) * t, .006), lambda x, y, z: mix(paint(len(x), a), a2, np.clip(1.15 - 1.2 * bump(u(x, z), .30, .26) - bump(u(x, z), .88, .12) + .25 * noise(x, y, z, 30), 0, .85)), (-W, W, -.07 * deep, .004, -H, H), .003)
    if carved and not oval:
        for g in (-1, 1):
            for k in (-1, 1): x, z = g * (W - t * .46), k * (H - t * .46); c.ball((x, -.036 * deep, z), (t * .42, .014, t * .42), wood(a, a2), .006); [c.ball((x + t * .30 * math.cos(q), -.044 * deep, z + t * .30 * math.sin(q)), (t * .15, .010, t * .15), a, .003) for q in np.arange(6) * tau / 6]; c.ball((x, -.050 * deep, z), t * .13, a)
def plate(c, w, z, words, size=.030, y=-.036, col=BRASS): c.box((0, y, z - .026), (w, .014, .052), wood(col, 0x86622A), .006); c.text(words, (0, y - .008, z), size, 0x3A2A1E, .003); [c.ball((g * (w / 2 - .012), y - .008, z), .004, 0x6A4A1E) for g in (-1, 1)]
def backing(c, w, h, a, b, glow=None, oval=False):   # a portrait's painted ground, lighter behind the head
    def col(x, y, z): q = mix(mix(paint(len(x), a), glow if glow is not None else mixhex(a, 1.0), .75 * np.exp(-(x / (w * .36)) ** 2 - ((z - h * .10) / (h * .34)) ** 2)), b, ss(np.hypot(x / w * 1.5, z / h * 1.5), .45, 1.05) * .8); return q * (1 + .055 * strokes(x, z, 35, 22) + .04 * strokes(x, z, -30, 34))[:, None]
    c.P(lambda x, y, z: np.maximum(-y - .010, np.maximum(y, (np.hypot(x / w, z / h) - .52) * min(w, h) if oval else np.maximum(np.abs(x) - w / 2 - .012, np.abs(z) - h / 2 - .012))), col, (-w / 2 - .02, w / 2 + .02, -.016, 0, -h / 2 - .02, h / 2 + .02), .001)

class Paint:
    """A canvas being painted: x, z the points on it, `col` their colour."""
    def __init__(s, x, z, base): s.x, s.z, s.col = x, z, base if isinstance(base, np.ndarray) else paint(len(x), base)
    def lay(s, d, col, soft_=.0012, a=1.0):   # where d < 0
        m = (1 - ss(d, -soft_, soft_)) * a; q = col if isinstance(col, np.ndarray) else rgb(col); s.col = s.col * (1 - m[:, None]) + q * m[:, None]; return s
    def tone(s, *h):   # a smooth run of colours by height: (z, colour) from the bottom up
        s.col = np.stack([np.interp(s.z, [q[0] for q in h], [rgb(q[1])[i] for q in h]) for i in range(3)], 1); return s
def blob(x, z, cx, cz, rx, rz=None): rz = rx if rz is None else rz; return (np.hypot((x - cx) / rx, (z - cz) / rz) - 1) * min(rx, rz)
def seg(x, z, a, b, r, r1=None): r1 = r if r1 is None else r1; dx, dz = b[0] - a[0], b[1] - a[1]; t = np.clip(((x - a[0]) * dx + (z - a[1]) * dz) / max(dx * dx + dz * dz, 1e-9), 0, 1); return np.hypot(x - a[0] - dx * t, z - a[1] - dz * t) - r - (r1 - r) * t
def ridge(x, base, amp, f, seed): return base + amp * (.62 * np.abs(((x * f + seed) % 2) - 1) + .28 * np.abs(((x * f * 2.3 + seed * 1.7) % 2) - 1) + .10 * np.sin(x * f * 19 + seed) - .45)
def firs(p, at, col):   # little painted firs: (x, foot, height)
    for X, Z, H in at:
        dz = p.z - Z; k = np.clip(dz / H, 0, 1); p.lay(np.maximum(np.abs(p.x - X) - H * .30 * (1 - k) * (.72 + .28 * (1 - (k * 5) % 1)), np.maximum(-dz, dz - H)), col); p.lay(np.maximum(np.abs(p.x - X + H * .05) - H * .16 * (1 - k) * (1 - (k * 5) % 1), np.maximum(-dz + .1 * H, dz - H)), 0xF2F5F6, a=.8)
def canvas(c, w, h, fn, y=0):
    """A painted picture, flat: fn(Paint) paints it."""
    def col(x, y, z): p = Paint(x, z, CREAM); fn(p); return p.col * (1 + .06 * strokes(x, z) + .03 * strokes(x, z, -40, 30))[:, None]
    c.P(lambda x, Y, z: np.maximum(np.maximum(y - .010 - Y, Y - y), np.maximum(np.abs(x) - w / 2, np.abs(z) - h / 2)), col, (-w / 2, w / 2, y - .010, y, -h / 2, h / 2), .001)

# ---------------------------------------------------------------- a head and shoulders. The head's middle is (0, 0, 0), it looks along -Y; s its scale
def lighter(h, k=.22): return sum(int((h >> i & 255) + (255 - (h >> i & 255)) * k) << i for i in (0, 8, 16))
HZ = .8350   # the height of a townsperson's eyes and ears, a sitter's middle
class Sitter:
    """Sculpts one sitter at (x, z) of a picture. chin to crown about .24 m at s 1; the shoulders end about .30 below the head's middle."""
    def __init__(s, c, x=0, z=.045, k=1.2, turn=0, tilt=0, nod=0, up=.048): s.up, s.c, s.x, s.z, s.k, s.r = up, c, x, z, k, dict(ax=nod, ay=tilt, az=turn)
    def head(s): return s.c.at((s.x, -.055 * s.k, s.z), **s.r)
    def body(s): return s.c.at((s.x, -.030 * s.k, s.z + s.up * s.k), az=s.r['az'] * .45)
    def B(s, p, r, q, k=.003, **o): r = (r,) * 3 if np.isscalar(r) else r; s.c.ball(tuple(v * s.k for v in p), tuple(v * s.k for v in r), q, k * s.k, **o)
    def L(s, pts, r, q, r1=None, k=.002, n=5): s.c.line([tuple(v * s.k for v in p) for p in pts], r * s.k, q, None if r1 is None else r1 * s.k, k * s.k, n)
    def T(s, p, R, r, q, axis=2, flat=1.0): s.c.torus(tuple(v * s.k for v in p), R * s.k, r * s.k, q, axis, flat)
    def P(s, d, q, b, k=.003): K = s.k; col = q if callable(q) else (lambda x, y, z: paint(len(x), q)); s.c.P(lambda x, y, z: d(x / K, y / K, z / K) * K, lambda x, y, z: col(x / K, y / K, z / K), tuple(v * K for v in b), k * K)
    def lock(s, h, f=230):   # hair: fine strands
        h2 = mixhex(h, .58); K = s.k; return lambda x, y, z: mix(paint(len(x), h), h2, .7 * ss(np.sin(x / K * f + 3 * np.sin(z / K * 26) + 2 * noise(x / K, y / K, z / K, 20)), -.3, 1))
    # ---- the parts of a face, from the townsfolk's kit
    def folk(s, fn, *a, **o):   # what fn adds to the townsfolk's parts, moved onto this sitter
        n = len(folk.PARTS); r = fn(*a, **o); new = folk.PARTS[n:]; del folk.PARTS[n:]
        for f, col, b, k in new:
            s.P(lambda x, y, z, f=f, b=b: np.maximum(f(x, y, z + HZ), np.maximum(np.maximum(np.maximum(b[0] - x, x - b[1]), np.maximum(b[2] - y, y - b[3])), np.maximum(b[4] - z - HZ, z + HZ - b[5]))), lambda x, y, z, col=col: col(x, y, z + HZ), (*b[:4], b[4] - HZ, b[5] - HZ), k)
        return r
    def face(s, skin='fair', jaw=1.0, brow=0x6A4A30, nose=1.0, old=False, lip=0x5E2A20, bw=.0070, smile=12):
        a, b = SKINS[skin]
        def lines(c, x, y, z): u = np.abs(x); return folk.mix(c, b, .40 * (y < 0) * (bump(z, .8990 - 1.5 * x * x, .0016) * (u < .035) + bump(np.hypot(u - .058, z - .834), .0290, .0016) * (u > .070) * (z < .845)))
        s.H = s.folk(folk.Head, a, b, brow, jaw=(.099 * jaw, .090, .079), nose=(.0165 * nose, .0180 * nose, .0135 * nose), mouth=(.7760, .0230, smile), bw=bw, lip=lip, brows=((.0190, .8800), (.0370, .8835), (.0555, .8765)), tint=lines if old else None)
        y = folk.front(s.H.skull, .0365, .842)
        for g in (-1, 1): s.B((g * .0365 + .0040, y + .0004, .0128), (.0044, .0022, .0050), 0xFFFFFF, .0003); s.B((g * .0365 - .0042, y - .0002, .0015), (.0022, .0018, .0025), 0xFFFFFF, .0003)   # the glints the game gives a townsperson's eyes
    def G(s, h, seed=4): return folk.Hair(h, mixhex(h, .60), lighter(h), seed=seed)
    def hair(s, h, style='short'): s.folk(s._hair, s.G(h), style)
    def _hair(s, G, style):
        on, H = s.H.on, s.H
        if style in ('short', 'back', 'part', 'bob', 'waves'): folk.combed(H, G, thick=.0115 if style == 'back' else .0130, line=(.908, .898, .880, .872, .772) if style in ('short', 'back', 'part') else (.905, .890, .858, .790, .745))
        if style in ('short', 'part'):   # swept over from a side parting
            for a, b, c, d in ((10, 30, 52, 72), (2, -18, -38, -62)): G.lock([on(a, 44, .000), on(b, 38, .008), on(c, 27, .010), on(d, 13, .003)], [.0130, .0225, .0200, .0085], .56, groove=.16, n=3)
        if style == 'bald':
            folk.combed(H, G, line=(1.02, 1.02, .872, .862, .768), n=17, thick=.0155, top=([-.03, .0, .05, .10], [.892, .915, .930, .930]))
            for g in (1, -1): [G.lock([on(g * 71, z0, .000), on(g * 90, z1, .012), on(g * 108, z2, .012), on(g * 128, z2 - 4, .003)], [.0100, .0165, .0165, .0080]) for z0, z1, z2 in ((25, 27, 24), (12, 15, 11))]
        if style == 'bun':
            K = folk.HC + np.array([0, .62, .785]) * .1080; folk.updo(H, G, K); folk.bun(G, K, [0, .62, .785], 1.08)
            for g in (1, -1): G.lock([on(g * 2, 50), on(g * 20, 41, .008), on(g * 42, 26, .010), on(g * 62, 12, .007), on(g * 76, 5, .001)], [.0120, .0215, .0225, .0185, .0090], .60, groove=.16, n=3)
        if style in ('bob', 'waves'):
            for g in (1, -1):
                G.lock([on(8, 52), on(8 + g * 24, 40, .008), on(g * 50, 26, .012), on(g * 72, 8, .012), on(g * 80, -14, .014)] + ([on(g * 74, -34, .012)] if style == 'bob' else []), [.0120, .0230, .0250, .0230, .0210, .0120], .60, groove=.16, n=3)
                if style == 'waves': [G.lock([(g * .118, .000 + q, .860), (g * .134, -.012 + q, .815), (g * .116, -.030 + q, .775), (g * .138, -.040 + q, .735), (g * .120, -.055 + q, .690), (g * .134, -.055 + q, .655)], [.0180, .0260, .0260, .0270, .0240, .0100], .70, groove=.18, n=3) for q in (0, .030)]
        if style == 'curly':
            rng = np.random.default_rng(3); p = [on(a + rng.uniform(-6, 6), e, .006) for e, n in ((18, 14), (36, 12), (54, 9), (72, 6), (90, 1)) for a in np.linspace(-180, 180, n, endpoint=False) if e > 30 or abs(a) > 62]
            folk.combed(H, G); folk.curls(p, rng.uniform(.021, .028, len(p)), lambda x, y, z: folk.mix(folk.paint(len(x), G.c[0]), G.c[1], .5 * ss(noise(x, y, z, 60), -.2, .8)), (-.17, .17, -.17, .17, .80, 1.02))
    def beard(s, h, long=1.0, wide=1.0, side=0):   # side: singed short on that side
        def one():
            folk.beard(s.H, s.G(h), full=.010 * wide, chin=(.0640, .0500, .0380 + .022 * long), cz=.7480 - .018 * long)
            if side:
                for i in range(len(folk.PARTS) - 2, len(folk.PARTS)): f, col, b, k = folk.PARTS[i]; folk.PARTS[i] = (lambda x, y, z, f=f: np.maximum(f(x, y, z), np.minimum((.742 + .010 * np.sin(x * 420) + .006 * np.sin(x * 910) - z), side * x + .004) * .7), lambda x, y, z, col=col: folk.mix(col(x, y, z), 0x2A1E18, .85 * (1 - ss(z, .744, .764)) * ss(side * x, -.012, .004)), b, k)
        s.folk(one)
    def tache(s, h, long=1.0, up=0.0):
        l = lighter(h); s.folk(lambda: [folk.strip([(g * .0030, -.1090, .8000), (g * .0200, -.1090, .7935), (g * .0390 * long, -.0990, .7850), (g * .0530 * long, -.0890, .7900 + .014 * up)], [.0100, .0150, .0125, .0045], .72, lambda x, y, z: folk.mix(folk.paint(len(x), l), h, .6 * ss(noise(x, y, z, 80), -.2, .8)), folk.fwd, groove=.22, n=3, k=.003) for g in (1, -1)])
    def glasses(s, col=0x6B4526, r=.0345): s.folk(folk.glasses, s.H, col, r=r)
    def beanie(s, col, cuff=None, pom=None): s.folk(folk.beanie, folk.lumpy(col, mixhex(col, .65)), folk.lumpy(cuff or col, mixhex(cuff or col, .65))); (pom and s.folk(folk.pompom, (0, .006, .990), .030, pom))
    # ---- hats, over the hair
    def brimmed(s, h, band, kind='campaign'):   # campaign (the police's), cowboy, bowler
        q = wood(h, mixhex(h, .7), 14, .4); cur = {'campaign': 0.0, 'cowboy': 1.2, 'bowler': .5}[kind]; R = {'campaign': .185, 'cowboy': .205, 'bowler': .148}[kind]; ht = {'campaign': .110, 'cowboy': .110, 'bowler': .085}[kind]
        with s.c.at((0, .004 * s.k, .062 * s.k), ax=-9):
            s.P(lambda x, y, z: np.maximum(np.hypot(x, y * 1.06) - R, np.abs(z - cur * np.maximum(np.abs(x) - .09, 0) ** 1.35) - .0065), q, (-R, R, -R, R, -.01, .10), .006)
            s.P(lambda x, y, z: smax(np.hypot(x, y * .96) - .116 + (.20 if kind != 'bowler' else 0) * np.maximum(z - .02, 0) + (.35 * np.maximum(z - .05, 0) * bump(np.abs(np.arctan2(y, x)) % 1.57, .78, .35) if kind == 'campaign' else 0), np.maximum(-z, z - ht + (.045 * bump(x, 0, .030) if kind == 'cowboy' else 0)), .030 if kind != 'bowler' else .060), q, (-.125, .125, -.13, .13, 0, ht + .01), .008); s.T((0, 0, .013), .117, .0100, band, flat=1.5)
    def cap(s, h, badge=YEL):   # a peaked cap, like the postmistress's
        q, d = wood(h, mixhex(h, .7), 12, .4), wood(mixhex(h, .62), mixhex(h, .45), 12, .4)
        with s.c.at((0, 0, .072 * s.k), ax=-4):
            s.P(lambda x, y, z: smax(ell(x, y, z, (0, .004, .040), (.128, .124, .036)), .034 - z, .008) + .0018 * bump(np.hypot(x, y - .004), .086, .003) * (z > .05), q, (-.14, .14, -.14, .14, .02, .08), .003); s.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .112) - .008, np.abs(z - .018) - .022, .004), d, (-.13, .13, -.13, .13, -.01, .05), .002)
            s.P(lambda x, y, z: smax(smax(np.abs(z + .002 - .40 * (y + .100) + 2.4 * x * x) - .0055, np.hypot(x / .088, (y + .085) / .078) * .078 - .078, .003), y + .085, .004), BLACK, (-.10, .10, -.18, -.07, -.06, .03), .002); s.star((0, -.126, .024), .022, badge)
    def star(s, p, r, col, n=5): s.c.slab([(r * s.k * (1 if i % 2 == 0 else .46) * math.sin(i * pi / n), r * s.k * (1 if i % 2 == 0 else .46) * math.cos(i * pi / n)) for i in range(2 * n)], .008 * s.k, col, tuple(v * s.k for v in p), .002 * s.k)
    def helmet(s, h=0xB9372F, n='1'):   # an old leather fire helmet
        q = wood(h, mixhex(h, .6), 10, .4)
        with s.c.at((0, .006 * s.k, .062 * s.k), ax=-8): s.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, -.004), (.122, .126, .104)) - .005 * bump(np.abs(np.sin(np.arctan2(y, x) * 4)), 0, .16), -z, .006), q, (-.13, .13, -.135, .135, 0, .115), .004); s.B((0, .030, .004), (.156, .178, .013), q, .006); s.c.slab([(v[0] * s.k, v[1] * s.k) for v in ((-.030, 0), (.030, 0), (.036, .055), (0, .080), (-.036, .055))], .012 * s.k, YEL, (0, -.138 * s.k, .014 * s.k), .004 * s.k); s.c.text(n, (0, -.146 * s.k, .048 * s.k), .034 * s.k, 0x7E231F, .004 * s.k)
    def toque(s, h=0xF6F2E8): q = lambda x, y, z: mix(paint(len(x), h), 0xCFC6B4, .4 * ss(np.sin(np.arctan2(y, x) * 18), 0, 1)); s.c.lathe([(v[0] * s.k, v[1] * s.k) for v in ((0, .062), (.113, .062), (.114, .115), (0, .115))], q, r=.004); s.B((0, 0, .150), (.138, .128, .058), q, .012, lump=.007 * s.k, f=26 / s.k)
    # ---- clothes, laid on the chest
    chest = staticmethod(lambda x, y, z: smin(ell(x, y, z, (0, .045, -.300), (.180, .100, .165)), ell(np.abs(x), y, z, (.135, .050, -.300), (.098, .085, .135)), .06))
    def on(s, P, t, q): P = np.asarray(P, float); s.P(lambda x, y, z: smax(poly2(x, z, P) - .002, np.maximum(np.abs(s.chest(x, y, z)) - t, y - .03), .003), q, (P[:, 0].min() - .004, P[:, 0].max() + .004, -.10, .04, P[:, 1].min() - .004, P[:, 1].max() + .004), .001)
    def dressed(s, coat, coat2=None, shirt=0xF4EEDF, tie=None, bowtie=None, lapels=True, neck='fair', buttons=None, open_=True):   # neck: a skin's name, or an animal's colour
        q = wood(coat, coat2 or mixhex(coat, .68), 9, .5); s.L([(0, .012, -.070), (0, .020, -.165)], .046 if neck in SKINS else .062, SKINS[neck][0] if neck in SKINS else neck, .040, .010); s.P(lambda x, y, z: s.chest(x, y, z) - .0015 * noise(x, y, z, 40), q, (-.24, .24, -.07, .15, -.47, -.13), .006)
        if open_: s.T((0, .010, -.140), .050, .015, shirt, flat=1.2); s.on([(-.050, -.125), (.050, -.125), (.004, -.310), (-.004, -.310)], .004, shirt); [s.on([(g * .010, -.158), (g * .046, -.130), (g * .056, -.158), (g * .026, -.186)][::g], .009, shirt) for g in (-1, 1)]
        if tie is not None: s.on([(-.008, -.166), (.008, -.166), (.016, -.300), (-.016, -.300)], .011, tie); s.B((0, -.058, -.156), (.014, .012, .012), tie, .001)
        if bowtie is not None: [s.B((g * .025, -.050, -.160), (.022, .012, .017), bowtie, .003) for g in (-1, 1)]; s.B((0, -.056, -.160), (.009, .010, .010), mixhex(bowtie, .7))
        if lapels: [s.on([(g * .048, -.130), (g * .078, -.142), (g * .098, -.190), (g * .074, -.200), (g * .080, -.212), (g * .010, -.330), (g * .002, -.310)][::g], .010, wood(mixhex(coat, .86), mixhex(coat, .55), 9, .5)) for g in (-1, 1)]
        if buttons is not None: [s.B((g * .040, -.054, z), (.008, .006, .008), buttons, .001) for g in (-1, 1) for z in (-.235, -.275)]
    def scarf(s, a, b=None): q = stripes(a, b, .034 * s.k, 0) if b is not None else wood(a, mixhex(a, .7), 30, .5); s.T((0, .004, -.124), .076, .028, q, flat=1.1); s.L([(.035, -.065, -.140), (.060, -.085, -.200), (.055, -.080, -.290)], .026, q, .030)
    def ruff(s, q=0xF8F5EC): s.P(lambda x, y, z: np.maximum(np.hypot(x, (y - .01) * 1.1) - .168, np.abs(z + .116 + .012 * np.sin(np.arctan2(y - .01, x) * 22) + .10 * np.hypot(x, y) - .010) - .010) * .6, lambda x, y, z: mix(paint(len(x), q), 0xBFB6A2, .6 * ss(np.sin(np.arctan2(y - .01, x) * 22), 0, 1)), (-.18, .18, -.17, .19, -.165, -.08), .003)
    def medals(s, x=.095, n=3): [(s.on([(x + (k - 1) * .030 - .010, -.205), (x + (k - 1) * .030 + .010, -.205), (x + (k - 1) * .030 + .008, -.232), (x + (k - 1) * .030 - .008, -.232)], .010, (RED, 0x2F5C8A, 0x3F6B4A)[k % 3]), s.B((x + (k - 1) * .030, -.045, -.243), (.011, .008, .011), GILT)) for k in range(n)]
    # ---- animals: only ever as animals, never in clothes (Christian: "why is there animal people")
    def furry(s, q, collar=RED, tag=BRASS):   # its own chest, sitting, in a collar
        s.P(lambda x, y, z: smin(ell(x, y, z, (0, .02, -.300), (.125, .10, .200)), ell(np.abs(x), y, z, (.080, .02, -.400), (.075, .10, .130)), .05), q, (-.17, .17, -.10, .13, -.52, -.08), .02)
        if collar is not None: s.T((0, -.004, -.135), .080, .015, collar); s.B((0, -.095, -.160), (.017, .008, .019), tag, .001)
    def eyes(s, x, y, z, r=.0125):   # the townsfolk's: dark, a big glint and a small one
        for g in (-1, 1): s.B((g * x, y, z), (r, r * .75, r * 1.30), 0x2A1812, .001); s.B((g * x + r * .30, y - r * .70, z + r * .50), (r * .32, r * .24, r * .36), 0xFFFFFF, .0004); s.B((g * x - r * .30, y - r * .72, z - r * .45), (r * .17, r * .14, r * .18), 0xFFFFFF, .0004)
    def coat_of(s, a, b=None, spots=None): K = s.k; return (lambda x, y, z: mix(paint(len(x), a), spots, ss(noise(x, y, z, 16 / K) + .5 * noise(x, y, z, 31 / K), .35, .45))) if spots is not None else (lambda x, y, z: mix(paint(len(x), a), b or mixhex(a, .66), .65 * ss(np.sin(z / K * 150 + 4 * noise(x / K, y / K, z / K, 12)) + noise(x / K, y / K, z / K, 60), -.2, 1.5)))
    def dog(s, a, b=None, face=0xF4EBDA, spots=None, tongue=True):
        f = s.coat_of(a, b, spots); s.B((0, .010, .025), (.090, .088, .086), f, .02); s.B((0, -.030, -.030), (.066, .062, .056), f, .03); s.B((0, -.088, -.032), (.044, .058, .037), face, .015); s.B((0, -.062, .040), (.016, .030, .046), face, .012); s.B((0, -.144, -.012), (.019, .014, .013), 0x241C1C, .002); s.B((.006, -.156, -.006), (.004, .002, .003), 0x9A9290)
        s.eyes(.036, -.078, .022); s.L([(0, -.146, -.026), (0, -.143, -.044)], .0028, 0x3A2826); [s.L([(0, -.143, -.044), (g * .018, -.132, -.053), (g * .036, -.108, -.046)], .0030, 0x3A2826) for g in (-1, 1)]
        if tongue: s.B((.004, -.130, -.066), (.014, .010, .022), 0xE0787C, .003)
        for g in (-1, 1): s.L([(g * .066, .012, .082), (g * .108, .000, .060), (g * .122, -.012, -.005), (g * .112, -.020, -.060)], .024, f if spots is None else mixhex(spots, 1), .027, .008, 6); s.B((g * .036, -.072, .050), (.012, .010, .006), mixhex(a, .8), .004)
    def kitty(s, a, b=None, face=0xF8F2E6, spots=None):
        f = s.coat_of(a, b, spots); s.B((0, .005, .010), (.096, .085, .082), f, .02); [s.B((g * .042, -.040, -.028), (.042, .042, .034), f, .02) for g in (-1, 1)]; [s.B((g * .017, -.082, -.034), (.022, .018, .017), face, .006) for g in (-1, 1)]; s.B((0, -.076, -.052), (.018, .016, .013), face, .006); s.B((0, -.098, -.018), (.0085, .006, .0062), 0xD8868A, .001)
        s.eyes(.040, -.076, .014, .0135); s.L([(-.020, -.096, -.034), (-.010, -.099, -.040), (0, -.099, -.032), (.010, -.099, -.040), (.020, -.096, -.034)], .0018, 0x6A4438)
        for g in (-1, 1):
            s.P(lambda x, y, z, g=g: smax(poly2(x, z, np.array([(g * .022, .070), (g * .098, .035), (g * .084, .128)][::-g])) - .008, np.abs(y - .004) - .016 - .25 * np.clip(.13 - z, 0, .1), .010), f, (min(g * .02, g * .105), max(g * .02, g * .105), -.05, .06, .03, .16), .010); s.B((g * .072, -.022, .080), (.014, .010, .022), 0xE4A8A0, .004); [s.L([(g * .032, -.092, -.032 - .006 * j), (g * .112, -.082, -.018 - .018 * j)], .0011, 0xFFFFFF) for j in range(3)]
    def nibbler(s, a, face=0xFBF3E4):   # a hamster
        f = s.coat_of(a, mixhex(a, .8)); s.B((0, .005, .010), (.098, .085, .080), f, .02); [s.B((g * .058, -.028, -.035), (.050, .050, .044), face, .015) for g in (-1, 1)]; s.B((0, -.070, -.020), (.034, .030, .026), face, .012); s.B((0, -.101, -.008), (.009, .007, .007), 0xD8868A, .001); s.eyes(.042, -.070, .022, .0135); [s.B((g * .013, -.098, -.036), (.0055, .004, .009), 0xFFFFFF) for g in (0,)]
        for g in (-1, 1): s.B((g * .070, .010, .080), (.028, .012, .028), f, .008); s.B((g * .070, -.002, .080), (.018, .006, .018), 0xE4A8A0, .003); [s.L([(g * .022, -.092, -.022 - .008 * j), (g * .090, -.090, -.012 - .018 * j)], .0011, 0xFFFFFF) for j in range(2)]
    def moose(s, a=0x7A5238, b=0x563622, horn=0xE6D2A2):
        f = s.coat_of(a, b); s.B((0, .015, .040), (.070, .078, .078), f, .02); s.L([(0, -.020, .030), (0, -.075, -.045), (0, -.098, -.085)], .050, f, .048, .03); s.B((0, -.104, -.098), (.060, .058, .050), wood(0xA98060, a, 20, .5), .03); s.B((0, -.120, -.128), (.042, .036, .020), wood(0xA98060, a, 20, .5), .012)
        s.eyes(.050, -.052, .040, .0125); [s.B((g * .024, -.158, -.086), (.0085, .006, .011), 0x3A2418, .002) for g in (-1, 1)]; s.L([(-.036, -.140, -.124), (0, -.158, -.128), (.036, -.140, -.124)], .0028, 0x3A2418); [s.L([(g * .064, -.056, .056), (g * .046, -.064, .062)], .005, f, k=.003) for g in (-1, 1)]
        for g in (-1, 1):
            s.L([(g * .060, .010, .075), (g * .105, .004, .070), (g * .128, .000, .052)], .021, f, .010, .008); ANT = np.array([(.022, .092), (.085, .116), (.130, .108), (.205, .104), (.258, .130), (.224, .140), (.270, .172), (.228, .172), (.260, .216), (.212, .200), (.224, .250), (.180, .214), (.170, .254), (.146, .206), (.122, .208), (.112, .162), (.060, .146), (.020, .124)]) * (g, 1); s.P(lambda x, y, z, A=ANT[::-g]: smax(poly2(x, z, A) - .004, np.abs(y - .004 - .6 * np.maximum(np.abs(x) - .10, 0) ** 1.5) - .012, .010), wood(horn, 0xB89A62, 20, .5), (min(g * .01, g * .28), max(g * .01, g * .28), -.02, .08, .08, .27), .010)

def portrait(c, w, h, sit, ground=(0x5E6A52, 0x2E342A, 0x9AA27C), frame_=(GILT, GILT2), name=None, t=.07, oval=False, plate_w=None, carved=True):
    """A framed sitter: sit(c) adds the Sitter's parts. The canvas is w x h."""
    with painted(c, w, h, cut=(lambda x, z: (np.hypot(x / w, z / h) - .52) * min(w, h)) if oval else None):
        with c.at((0, .16, 0)): backing(c, w, h, *ground)
        sit(c)
    moulded(c, w, h, *frame_, t=t, oval=oval, carved=carved)
    if name: plate(c, plate_w or min(w + .04, .030 + .026 * len(name)), -h / 2 - t * .45, name, .026, -.046)

# ---------------------------------------------------------------- small things more than one of the seven has
def snap(c, x, z, sit, ground=0x9CC4D8, a=0, w=.25, y=0, pin=RED):   # a snapshot pinned up at (x, z): sit(c) stands in front of its ground, a flat photo w * .86 across
    with c.at((x, y, z), ay=a):
        c.box((0, 0, -w * .58), (w, .008, w * 1.16), 0xF7F3E8, .003)
        with c.at((0, -.003, w * .06)):
            with painted(c, w * .86, w * .86, -.004, .5): c.box((0, .16, -w * .5), (w, .01, w), ground, .001); sit(c)
        if pin is not None: c.ball((0, -.014, w * .52), .010, pin)
def mitten(c, x, z, q, cuff=CREAM, a=0, k=1.0, y=-.03):   # a left one, hanging by its cuff from (x, z)
    with c.at((x, y, z), ay=a): c.box((0, 0, -.045 * k), (.060 * k, .030 * k, .045 * k), cuff, .012 * k); c.ball((0, 0, -.092 * k), (.040 * k, .019 * k, .060 * k), wood(q, mixhex(q, .75), 60, .4), .008); c.ball((.038 * k, 0, -.080 * k), (.017 * k, .015 * k, .032 * k), wood(q, mixhex(q, .75), 60, .4), .012)
def sleeper(c, fur, fur2=None, belly=CREAM):   # a cat curled up asleep, about .34 across
    f = wood(fur, fur2 or mixhex(fur, .72), 26, .55); c.torus((0, 0, .062), .098, .066, f, flat=1.0, k=.02); c.ball((.02, 0, .060), (.085, .075, .055), f, .03); c.ball((-.105, -.075, .092), (.062, .058, .050), f, .015); c.ball((-.125, -.122, .078), (.026, .018, .016), belly, .006); c.ball((-.130, -.139, .084), (.006, .004, .004), 0xD8868A)
    for g in (-1, 1): c.rod((-.105 + g * .034, -.062, .128), (-.105 + g * .042, -.056, .160), .021, f, .006, .006); c.line([(-.120 + g * .026 - .011, -.127, .100), (-.120 + g * .026, -.131, .095), (-.120 + g * .026 + .011, -.127, .100)], .0028, 0x2A2220)
    c.line([(.125, .05, .06), (.150, -.05, .05), (.09, -.135, .045), (-.02, -.165, .045)], .024, f, .016, .012)
def easel(c, h, col=OAK): g = wood(col, mixhex(col, .68)); [c.rod((s * .30, -.02, 0), (s * .10, .02, h), .020, g) for s in (-1, 1)]; c.rod((0, .42, 0), (0, .04, h), .018, g)
def film(c, w, h, fn, sit, title, sub, ink=CREAM, size=.13, top=None, band=None):   # a film poster: fn(Paint) paints what is behind, sit(c) stands before it, band the colour of a strip under the title
    with painted(c, w, h, -.006, .6):
        canvas(c, w, h, fn, .45); sit(c); band is None or c.box((0, -.34, -h * .55), (w * 1.1, .02, h * .27), band, .001); c.text(title, (0, -.40, -h * .345), size, ink, .008, font='round'); c.text(sub, (0, -.40, -h * .435), .040, ink, .004)
        if top: c.text(top, (0, -.40, h * .455), .045, ink, .004)
def cardbacks(shop, cards, w, h, y):   # the inside of the cards in a shop's front window: (x, z, words, colour)
    for k, (x, z, words, q) in enumerate(cards): shop.piece('cardback%d' % k, 1.1, 500, (x, y, z, 180))(lambda c, words=words, q=q: label(c, w, h, q, [(words, 0, 0, min(.11, .95 * w / len(words)), CREAM)], CREAM, .012, .008))
