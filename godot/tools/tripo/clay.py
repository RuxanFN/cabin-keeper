# The clay kit: what every sculpt_<key>.py builds a townsperson with, here instead of in Tripo, to the proportions measured off
# the Tripo exports: one clay surface in Tripo's T-pose (facing -Y, 1 unit tall), saved like stage1's output for stage2 and stage3.
#   blender -b --factory-startup --python sculpt_<key>.py -- <out.blend> [voxel]      (the whole build: bash conv.sh <key> --sculpt)
# A person is a list of parts, each a signed distance with a colour. They are melted together with a small fillet and meshed
# once; every vertex takes the colour of the part it lies on, darkened in the creases the way Tripo paints them.
import bpy, sys, math, time
import numpy as np
import openvdb
from concurrent.futures import ThreadPoolExecutor
a = sys.argv[sys.argv.index('--') + 1:]
OUT, VOX = a[0], float(a[1]) if len(a) > 1 else .0016
pi = math.pi

# ---------------------------------------------------------------- distances (x, y, z are arrays)
def ss(v, lo, hi): t = np.clip((v - lo) / (hi - lo), 0, 1); return t * t * (3 - 2 * t)
def smin(p, q, k): h = np.maximum(k - np.abs(p - q), 0) / k; return np.minimum(p, q) - h * h * k * .25
def smax(p, q, k): return -smin(-p, -q, k)
def bump(v, c, w): return np.exp(-((v - c) / w) ** 2)
def ell(x, y, z, c, r):
    u, v, w = (x - c[0]) / r[0], (y - c[1]) / r[1], (z - c[2]) / r[2]
    k0 = np.sqrt(u * u + v * v + w * w); k1 = np.sqrt((u / r[0]) ** 2 + (v / r[1]) ** 2 + (w / r[2]) ** 2)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
def cap(x, y, z, p, q, r0, r1=None):
    r1 = r0 if r1 is None else r1
    d = [q[i] - p[i] for i in range(3)]; L = sum(v * v for v in d)
    t = np.clip(((x - p[0]) * d[0] + (y - p[1]) * d[1] + (z - p[2]) * d[2]) / L, 0, 1)
    return np.sqrt((x - p[0] - d[0] * t) ** 2 + (y - p[1] - d[1] * t) ** 2 + (z - p[2] - d[2] * t) ** 2) - (r0 + (r1 - r0) * t)
def curve(pts, n=5):   # a smooth line through a few points (Catmull-Rom), n steps between each two
    p = np.array([pts[0]] + list(pts) + [pts[-1]], float); out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, n + 1)[:-1]:
            out.append(.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return np.array(out + [p[-1]])
def loft(x, y, z, prof):   # a body: half width, half depth and centre by height, a little squarer than an ellipse
    p = np.array(prof); zz = np.linspace(p[0, 0], p[-1, 0], 160); ker = np.ones(13) / 13
    rx, ry, cy = (np.interp(z, zz, np.convolve(np.pad(np.interp(zz, p[:, 0], p[:, i]), 6, 'edge'), ker, 'valid')).astype(np.float32) for i in (1, 2, 3))
    u, v = x / rx, (y - cy) / ry
    return (np.sqrt(np.sqrt(u ** 4 + v ** 4 + 1.5 * (u * v) ** 2)) - 1) * np.minimum(rx, ry)
def noise(x, y, z, f):   # soft lumps, about -1 to 1
    return (np.sin(f * (x + .7 * y) + 1.3) * np.sin(f * 1.13 * (z - .4 * x) + .4) + np.sin(f * .87 * (y + .6 * z) + 2.1) * np.sin(f * 1.31 * (x - .5 * z))) * .5
def knit(u, v, w, h, amp):   # rows of V stitches
    c = np.abs((u / w) % 1 - .5) * 2
    return amp * (np.sqrt(np.abs(np.sin(pi * (v / h + .5 * c)))) * (1 - c ** 6) - .6)

def rgb(h):
    c = np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255]) / 255
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def paint(n, h): return np.tile(rgb(h), (n, 1))
def mix(c, h, t): t = np.clip(t, 0, 1).reshape(-1, 1); return c * (1 - t) + rgb(h) * t
def lumpy(h, dark, amt=.35, f=50): return lambda x, y, z: mix(paint(len(x), h), dark, amt * ss(noise(x, y, z, f), -.1, 1))

# ---------------------------------------------------------------- parts: P(distance, colour, box, fillet)
PARTS = []
def P(d, col, box, k=.003): PARTS.append((d, col if callable(col) else (lambda x, y, z, h=col: paint(len(x), h)), box, k))
METAL = {}   # part -> how rough: polished metal, not clay (stage2 bakes it from the RM colours); .6 metal, as pure metal is black indoors
def metal(n0, rough=.35):   # every part from PARTS[n0] on
    for i in range(n0, len(PARTS)): METAL[i] = rough
def lift(n0, s=1.0, dz=0.0, z0=.728):   # every part from PARTS[n0] on, made s times the size about the chin and moved up by dz
    for i in range(n0, len(PARTS)):
        d, col, b, k = PARTS[i]; back = lambda x, y, z: (x / s, y / s, (z - z0 - dz) / s + z0)
        PARTS[i] = (lambda x, y, z, d=d, back=back: s * d(*back(x, y, z)), lambda x, y, z, col=col, back=back: col(*back(x, y, z)), tuple(v * s for v in b[:4]) + tuple((v - z0) * s + z0 + dz for v in b[4:]), k * s)
def front(f, x, z):   # where a surface is, seen from the front: to set things on it
    y = np.linspace(-.25, 0, 1000); return float(y[np.argmax(f(np.full(1000, x), y, np.full(1000, z)) < 0)])
def behind(f, x, z): return -front(lambda u, y, w: f(u, -y, w), x, z)   # the same from the back
def strip(pts, w, flat, col, out, groove=0.0, n=2.2, rib=0.0, k=.003):
    """A flattened roll along a curve (a lock of hair, a knitted band): half width w by length, thickness w * flat along
    out(point), the way it faces. `groove`: strands along it, n across. `rib`: ribs across it, that far apart."""
    L = curve(pts); r = np.interp(np.linspace(0, 1, len(L)), np.linspace(0, 1, len(w)), w)
    T = np.diff(L, axis=0); ln = np.linalg.norm(T, axis=1); T /= ln[:, None]; S = np.concatenate([[0], np.cumsum(ln)])
    N = np.array([out(p) for p in (L[1:] + L[:-1]) / 2], float); N -= (N * T).sum(1)[:, None] * T; N /= np.linalg.norm(N, axis=1)[:, None]
    M = np.cross(T, N)
    def d(x, y, z):
        best = np.full(x.shape, 1e9, np.float32); s = np.zeros(x.shape, np.float32); u = s.copy(); rr = s.copy()
        for i in range(len(T)):
            v = (x - L[i, 0], y - L[i, 1], z - L[i, 2]); dot = lambda e: v[0] * e[0] + v[1] * e[1] + v[2] * e[2]
            t = dot(T[i]); tc = np.clip(t, 0, ln[i]); b, h = dot(M[i]), dot(N[i]); ri = r[i] + (r[i + 1] - r[i]) * tc / ln[i]
            e = np.sqrt(b * b + (h / flat) ** 2 + (t - tc) ** 2) - ri; m = e < best
            best = np.where(m, e, best); s = np.where(m, S[i] + tc, s); u = np.where(m, b / ri, u); rr = np.where(m, ri, rr)
        e = best * flat
        if groove: e = e + groove * rr * np.sin(u * pi * n * .5 + .6 * np.sin(s * 40)) ** 4   # rounded: a sharp crease breaks up into dots in the mesh
        if rib: e = e - .0018 * np.sqrt(np.abs(np.sin(s * pi / rib)))
        return e
    m = r.max() + .008
    P(d, col, tuple(np.stack([L.min(0) - m, L.max(0) + m], 1).ravel()), k)
def rod(p, q, r, col, r1=None, k=.002): P(lambda x, y, z: cap(x, y, z, p, q, r, r1), col, tuple(v for i in range(3) for v in (min(p[i], q[i]) - r - .01, max(p[i], q[i]) + r + .01)), k)
def blob(c, r, col, k=.002): P(lambda x, y, z: ell(x, y, z, c, r), col, tuple(v for i in range(3) for v in (c[i] - r[i] - .008, c[i] + r[i] + .008)), k)

# ---------------------------------------------------------------- the body everyone shares
HC, EAR = np.array([0, .004, .846]), .834
fwd = lambda p: (p[0] * .5, -1, .1)
away = lambda p: p - HC
class Head:
    """Skull, ears, nose, cheeks, painted eyes and smile, brows and neck. jaw: its half width, depth and height;
    tint(colours, x, y, z): anything more on the skin (stubble, freckles, grease)."""
    def __init__(h, skin, warm, brow, jaw=(.101, .090, .078), nose=(.0165, .0180, .0135), mouth=(.7800, .0215, 11), ex=.0365, ez=.8420, brows=((.0190, .8735), (.0360, .8765), (.0550, .8680)), bw=.0070, lip=0x3A1A14, tint=None, ears=True):
        h.jaw = jaw; mz, mw, mk = mouth; sk = h.skull
        smile = lambda x, z: np.abs(z - (mz - .0035 + mk * x * x)) + 40 * np.maximum(np.abs(x) - mw, 0)
        def face(x, y, z):
            d = smin(sk(x, y, z), ell(x, y, z, (0, -.108 + (.0180 - nose[1]), .8175), nose), .010); u = np.abs(x)
            d = d - .0035 * np.where(y < 0, bump(u, .058, .020) * bump(z, .812, .014), 0)
            e = smax(ell(u, y, z, (.1160, .004, EAR), (.0270, .0190, .0330)), -ell(u, y, z, (.1270, -.0150, EAR + .002), (.0150, .0130, .0210)), .007) if ears else np.full(np.shape(x), 9.)   # none under a hood or a helmet
            return smin(d, e, .008) + np.where(y < -.04, .0035 * np.exp(-(smile(x, z) / .0030) ** 2), 0)
        def col(x, y, z):
            c = paint(len(x), skin); f = y < -.03; u = np.abs(x)
            c = mix(c, warm, .55 * np.exp(-(((u - .064) / .020) ** 2 + ((z - .811) / .015) ** 2)) * f)
            c = mix(c, warm, .45 * np.exp(-((u - .126) ** 2 + (z - EAR) ** 2) / .016 ** 2) * (y < .005))
            c = mix(c, warm, .40 * np.exp(-(x ** 2 + (z - .8165) ** 2) / .013 ** 2) * f)
            if tint: c = tint(c, x, y, z)
            c = mix(c, 0x2A1812, (1 - ss(np.hypot((u - ex) / .0125, (z - ez) / .0165), .94, 1.05)) * f)
            return mix(c, lip, (1 - ss(smile(x, z), .0021, .0036)) * f)
        P(face, col, (-.155, .155, -.14, .12, .70, .96))
        P(lambda x, y, z: cap(x, y, z, (0, .010, .68), (0, .008, .77), .046), skin, (-.06, .06, -.05, .07, .66, .79))
        for s in (1, -1): strip([(s * x, front(sk, s * x, z) - .001, z) for x, z in brows], [bw * .82, bw, bw * .7], .62, brow, fwd, groove=.12, n=3, k=.002)
    def skull(h, x, y, z): return smin(ell(x, y, z, HC, (.106, .101, .100)), ell(x, y, z, (0, -.010, .803), h.jaw), .035)
    def on(h, ax, az, r=.0):   # a point on the head: ax round from the front (degrees, + the left), az up from level
        A, Z = math.radians(ax), math.radians(az); v = np.array([math.sin(A) * math.cos(Z), -math.cos(A) * math.cos(Z), math.sin(Z)])
        t = np.linspace(.06, .16, 400); q = HC[:, None] + v[:, None] * t; return HC + v * (t[np.argmax(h.skull(*q) > 0)] + .010 + r)
class Hair:
    def __init__(h, col, dark, light, seed=4): h.c = (col, dark, light); h.rs = np.random.default_rng(seed)
    def lock(h, pts, w, flat=.50, k=.002, out=away, groove=.20, n=2.6):
        t = h.rs.uniform(-1, 1); col, dark, light = h.c
        strip(pts, w, flat, lambda x, y, z: mix(mix(paint(len(x), col), light if t > 0 else dark, .28 * abs(t)), light, .25 * ss(z, .86, .96)), out, groove=groove, n=n, k=k)
AZ, LX, FX = .662, .0760, .0860   # the arms' height, and how far out a leg and a foot are
def ang(y, z): return np.arctan2(z - AZ, y - .002)
def arm(x, y, z, us, rs, end, folds=.0034):   # a sleeve from the shoulder out to `end`, its radius rs at us, pushed up in soft folds
    u = np.abs(x); t = ang(y, z)
    f = sum(folds * bump(u + .010 * np.sin(t + p), c, .0075) * (.25 + .75 * ss(np.sin(t + 2.1 * p), -.5, .6)) for c, p in ((.165, .5), (.215, 2.0), (.240, 4.4), (.287, 1.0), (.312, 3.2)) if c < end - .015)
    return np.maximum(np.hypot(y - .002, (z - AZ) / 1.04) - np.interp(u, us, rs) - f, np.maximum(.03 - u, u - end))
def ring(u0, r, w, col, long=1.4, rib=13, amp=.0018, k=.002):   # a cuff round each arm
    P(lambda x, y, z: np.hypot(np.hypot(y - .002, z - AZ) - r, (np.abs(x) - u0) / long) - w - amp * np.sqrt(np.abs(np.sin(ang(y, z) * rib))), col, (-u0 - .04, u0 + .04, -.10, .10, .56, .77), k)
def hands(col, bumps=lambda x, y, z: 0, k=.003):   # stubby mittens, thumbs up: stage3 turns the palm to the leg
    def d(x, y, z):
        u = np.abs(x)
        e = smin(ell(u, y, z, (.4270, .001, .6600), (.0560, .0345, .0480)), ell(u, y, z, (.3880, .001, .6620), (.0380, .0360, .0440)), .025)
        e = smin(e, cap(u, y, z, (.3880, -.004, .6920), (.4070, -.010, .7320), .0205, .0175), .014)
        return e + .0040 * bump(np.hypot(u - .386, z - .690), .0360, .0045) * (z < .702) * ss(-y, -.01, .015) + .0022 * bump(u - .10 * (z - .66), .4330, .0050) * (y < 0) - bumps(u, y, z)
    P(d, col, (-.50, .50, -.06, .06, .59, .77), k)
def foot(x, y, z):
    u = np.abs(x) - FX - .06 * np.maximum(-y, 0)
    e = smin(cap(u, y, z, (0, .022, .050), (-.006, .016, .150), .0530, .0520), ell(u, y, z, (0, -.070, .040), (.0590, .0640, .0500)), .035)
    return smin(e, ell(u, y, z, (0, -.010, .030), (.0540, .0900, .0450)), .02)
def boots(col, sole, welt, lace=None, eye=0xC99A45, top=.158):
    def boot(x, y, z):
        u = np.abs(x) - FX - .06 * np.maximum(-y, 0)
        e = smax(smax(foot(x, y, z), .018 - z, .004), z - top, .010)
        e = e + .0026 * bump(y + .030 + .9 * (z - .060) + 4.5 * u * u, -.024, .0030) * (z > .035) * (y < .0)   # the toe seam
        if lace: e = e + .0022 * bump(np.abs(u), .0300 + .10 * np.maximum(.10 - z, 0), .0028) * (y < -.005) * (z > .082)   # the tongue
        return e - .0020 * bump(z + .012 * np.sin(u * 30), .078, .006) * (y < .02) - .0022 * bump(z, .104, .007) * ss(y, -.01, .04)
    P(boot, col, (-.17, .17, -.16, .10, .0, .17))
    P(lambda x, y, z: smax(foot(x, y, z * .6 + .014) - .0045 - .0010 * np.sign(np.sin(y * 300)) * (z < .012), np.abs(z - .0125) - .0125, .005), sole, (-.18, .18, -.17, .11, -.01, .035), .002)
    P(lambda x, y, z: smax(np.abs(foot(x, y, .030)) - .0050, np.abs(z - .0270) - .0030, .003), welt, (-.18, .18, -.17, .11, .015, .04), .001)
    for i in range(3 if lace else 0):
        z0 = .0900 + i * .0190; y0 = [front(lambda x, y, z: boot(x + FX, y, z), dx, z0) for dx in (0, .026)]
        for s in (1, -1):
            for t in (1, -1):
                strip([(s * (FX + .003 + t * .0270), y0[1] - .0010, z0 - .0050), (s * (FX + .003), y0[0] - .0045, z0 + .0010), (s * (FX + .003 - t * .0270), y0[1] - .0010, z0 + .0070)], [.0036] * 3, 1.0, lace, fwd, k=.001)
                blob((s * (FX + .003 + t * .0280), y0[1] - .0005, z0 - .0052), (.0050, .0035, .0050), eye, .001)
TORSO = [(.38, .1400, .1070, 0), (.43, .1410, .1080, 0), (.50, .1340, .1040, 0), (.58, .1290, .1020, 0), (.635, .1220, .0940, .002), (.685, .0980, .0770, .004), (.72, .0640, .0600, .006), (.75, .0440, .0460, .008)]
def leg_a(x, y): return np.arctan2(y - .010, np.abs(x) - LX)
def trousers(col, cuff=None, rs=(.0560, .0555, .0535, .0560, .0580), nap=lambda x, y, z: 0, bottom=.135, k=.003, w=1):
    def d(x, y, z):
        u = np.abs(x); t = leg_a(x, y)
        f = sum(h * bump(z + .016 * np.sin(t + p), c, w) * ss(np.sin(t + 2.3 * p), -.5, .7) for c, w, h, p in ((.186, .008, .0046, .4), (.205, .008, .0040, 2.6), (.262, .010, .0034, 1.3), (.284, .009, .0030, 4.0)))
        e = np.maximum(np.hypot(u - LX, (y - .010) / 1.20) - np.interp(z, [.13, .18, .26, .34, .42], rs) - f, bottom - z)
        hips = smax(loft(x, y, z, [(.30, .120 * w, .068, .010), (.37, .131 * w, .080, .008), (.44, .134 * w, .094 * w, .002)]), np.maximum(.336 + .55 * np.maximum(.03 - u, 0) - z, z - .432), .020)
        return smin(e, hips, .028) + .0026 * bump(x, .0, .0026) * (y < 0) * (z > .33) + .0016 * bump(u, LX + .045 + .1 * (z - .3), .0020) * (np.abs(y) < .03) - nap(x, y, z)
    P(d, col, (-.16, .16, -.13, .13, .12, .45), k)
    if cuff: P(lambda x, y, z: np.hypot(np.hypot(np.abs(x) - LX, (y - .010) / 1.17) - .0560, (z - .1600) / 2.1) - .0085 - .0012 * np.sin(leg_a(x, y) * 3 + 1), cuff, (-.16, .16, -.10, .11, .12, .20), .002)
    return d
def beanie(col, cuff, top=.092, slouch=0, h=.0220, ribs=26):   # knitted, its cuff a little higher over the brow; h: half the cuff's height
    zc = lambda y: .8950 - .13 * y
    rib = lambda x, y: np.sqrt(np.abs(np.sin(np.arctan2(x, y - .004) * ribs * .5)))
    P(lambda x, y, z: smax(ell(x, y - slouch * np.maximum(z - .93, 0), z, (0, .006, .893), (.1120, .1080, top)) - .0030 * rib(x, y) * (1 - ss(z, .893 + top * .80, .893 + top)), zc(y) - z, .006), col, (-.14, .14, -.14, .18, .86, .90 + top + .02), .002)
    P(lambda x, y, z: smax(np.abs((np.hypot(x / .1125, (y - .004) / .1085) - 1) * .111) - .0095, np.abs(z - zc(y)) - h, .010) - .0032 * rib(x, y), cuff, (-.14, .14, -.14, .14, .85, .94), .002)
def plaid(base, dark, line, s=.034):   # u, v: distances over the cloth
    def c(u, v):
        a, b = (np.abs((w / s) % 1 - .5) * 2 for w in (u, v)); o = mix(paint(len(u), base), dark, .55 * (a > .52)); o = mix(o, dark, .55 * (b > .52)); return mix(o, line, .75 * ((np.abs(a - .20) < .07) | (np.abs(b - .20) < .07)))
    return c
def on_cloth(c): return lambda x, y, z: np.where((np.abs(x) > .125)[:, None], c(np.abs(x), ang(y, z) * .054), c(x + .017, z))   # round the arms, across the chest
def patch(on_, word, cx, cz, col, ink, w=.0290, h=.0150, px=.0032, tilt=.34, thick=.0035, lift=0):   # an oval name patch
    Y0 = front(on_, cx, cz) - lift
    P(lambda x, y, z: smax((np.hypot((x - cx) / w, (z - cz) / h) - 1) * h, np.abs(y - Y0 - tilt * (x - cx)) - thick, .002),
      lambda x, y, z: mix(mix(paint(len(x), col), ink, 1.0 * (np.hypot((x - cx) / w, (z - cz) / h) > .86)), ink, 1.0 * letters(word, x, z, cx, cz, px)), (cx - w - .01, cx + w + .01, Y0 - .03, Y0 + .03, cz - h - .01, cz + h + .01), .0005)
FONT = {'D': (6, 5, 5, 5, 6), 'O': (7, 5, 5, 5, 7), 'T': (7, 2, 2, 2, 2), 'R': (6, 5, 6, 5, 5), 'A': (2, 5, 7, 5, 5), 'Y': (5, 5, 2, 2, 2), 'E': (7, 4, 6, 4, 7), 'L': (4, 4, 4, 4, 7), 'U': (5, 5, 5, 5, 7)}
def letters(word, x, z, cx, cz, px):   # 1 where a small block letter is, seen from the front
    i = np.floor((x - cx) / px + len(word) * 2 - .5).astype(int); j = np.floor((cz - z) / px + 2.5).astype(int); on = np.zeros(np.shape(x), bool)
    for n, ch in enumerate(word):
        for r, bits in enumerate(FONT[ch]):
            for c in range(3): on |= (i == n * 4 + c) & (j == r) & bool(bits >> (2 - c) & 1)
    return on

def bow(c, w, h, col, ty, drop):   # loops either side of a knot, two tails; ty: which way it faces
    for s in (1, -1):
        strip([(c[0], c[1], c[2]), (c[0] + s * w * .55, c[1] + ty * .004, c[2] + h * .32), (c[0] + s * w, c[1] + ty * .001, c[2] + h * .12)], [h * .28, h * .52, h * .50], .56, col, lambda p: (0, ty, .1), groove=.14, n=2, k=.001)
        if drop: strip([(c[0], c[1], c[2]), (c[0] + s * w * .35, c[1] + ty * .003, c[2] - drop * .5), (c[0] + s * w * .55, c[1] + ty * .002, c[2] - drop)], [h * .20, h * .30, h * .36], .36, col, lambda p: (0, ty, .1), k=.001)
    blob((c[0], c[1] + ty * .003, c[2]), (h * .30, h * .26, h * .32), col, .001)
def updo(H, G, KNOT, curl=True):   # swept off the face and up from the neck into KNOT
    combed(H, G, line=(.905, .895, .872, .868, .768), n=26, thick=.0135, knot=KNOT)
    if curl:
        for s in (1, -1): G.lock([H.on(s * 66, 16, -.002), H.on(s * 70, 2, .003), H.on(s * 74, -10, .002), H.on(s * 68, -18, .002)], [.0050, .0075, .0060, .0030], .6)   # a loose curl by the ear
def bun(G, KNOT, KN, size=1.0, tie=None):   # a twisted bun standing on KNOT along KN
    KN = np.array(KN, float); KN /= np.linalg.norm(KN); col, dark, light = G.c; q = size
    def axis(x, y, z, t):
        v = (x - KNOT[0], y - KNOT[1], z - KNOT[2]); h = v[1] * KN[1] + v[2] * KN[2] - t; w = v[1] * KN[2] - v[2] * KN[1]
        return h, np.hypot(x - KNOT[0], w), np.arctan2(x - KNOT[0], w)
    def twist(x, y, z): h, _, t = axis(x, y, z, .034 * q); return np.abs(np.sin(t * 2 + h * 75 / q))
    m = KNOT + KN * .034 * q
    P(lambda x, y, z: smin(ell(x, y, z, m, (.0400 * q, .0375 * q, .0360 * q)), ell(x, y, z, KNOT + KN * .056 * q, (.0220 * q, .0220 * q, .0200 * q)), .018) + .0050 * (1 - twist(x, y, z)) ** 2,
      lambda x, y, z: mix(mix(paint(len(x), col), dark, .45 * (1 - ss(twist(x, y, z), 0, .45))), light, .3 * ss(noise(x, y, z, 40), 0, 1)), tuple(v for i in range(3) for v in (m[i] - .06 * q, m[i] + .06 * q)))
    if tie: P(lambda x, y, z: np.hypot(axis(x, y, z, .004)[1] - .0265 * q, axis(x, y, z, .004)[0] / 1.2) - .0070, tie, tuple(v for i in range(3) for v in (KNOT[i] - .05, KNOT[i] + .05)))
def dots(base, dot, s, r):   # a spotted cloth
    def c(x, y, z):
        u, v = np.arctan2(x, -y) * .105 / s, z / s; row = np.floor(v); q = np.hypot((u + .5 * (row % 2)) % 1 - .5, v % 1 - .5)
        return mix(base(x, y, z), dot, 1 - ss(q, r, r + .08))
    return c
def stitches(x, y, z, amp=.0026, w=.0165, h=.0130):   # knitted rows round the body, turning to run round the arms
    u = np.abs(x); q = ss(u, .115, .145)
    return knit(np.arctan2(x, -y) * .125, z, w, h, amp) * (1 - q) + knit(ang(y, z) * .056, u, w, h, amp) * q
def jumper(prof, col, trim, rs=(.0620, .0580, .0550, .0530, .0560, .0545), us=(.06, .12, .18, .235, .29, .335), end=.338, hem=.398, neck=.0, amp=.0026, roll=.0135, k=.002):
    """A knitted jumper with a ribbed hem, cuffs and round neck; neck: how far its front is cut down."""
    def d(x, y, z):
        f = .0030 * bump(z + .10 * np.sin(x * 14 + 1), .425, .012) + .0032 * bump(z - .55 * (np.abs(x) - .09), .560, .011) * ss(np.abs(x), .05, .10)
        return smax(smax(smin(loft(x, y, z, prof) - f, arm(x, y, z, us, rs, end), .045) - .0040 - stitches(x, y, z, amp), hem - z, .012), z - .738 + neck * ss(-y, .0, .05), .010)
    P(d, col, (-end - .01, end + .01, -.18, .18, hem - .02, .76), k)
    P(lambda x, y, z: smax(loft(x, y, z, prof) - .0085 - .0024 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 34))), np.abs(z - hem - .004) - .0150, .010), trim, (-.20, .20, -.18, .18, hem - .03, hem + .03), .002)
    ring(end + .009, rs[-1] - .0065, roll, trim, long=1.55, rib=17)
    if not neck: P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0530, (z - .7230 + .16 * (y + .05)) / 1.35) - .0105 - .0016 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 24))), trim, (-.08, .08, -.08, .08, .69, .77), .003)
    return d
def drape(prof, out=.010): return ([(.20, .1480 + out, .1180 + out * .6, 0), (.30, .1460 + out, .1150 + out * .8, 0)] if prof[0][0] > .30 else []) + [(z, a + out, b + out, c) for z, a, b, c in prof]
def apron(prof, col, trim, hem=.270, half=.1080, bib=.0640, top=.6350, waist=.4600, tail=.090, edge=.0012, back=True):
    """A cook's apron over `prof`: a sheet hanging clear of the legs, its strap round the neck, tied behind."""
    D = drape(prof); on_ = lambda x, y, z: loft(x, y, z, D)
    wide = lambda z: np.interp(z, [hem, waist - .01, waist + .035, top], [half * 1.04, half, bib * 1.12, bib])
    def d(x, y, z):
        l = on_(x, y, z) - .0030 * np.sin(x * 60 + 1) * ss(z, .43, .30); s = smax(smax(np.abs(x) - wide(z), hem - z, .014), smax(z - top, y + .02, .004), .008)
        return smax(np.maximum(l - .0045, -l - .0060), s, .004) - edge * (s > -.0100)
    P(d, col, (-half - .02, half + .02, -.19, 0, hem - .02, top + .02), .001)
    band = lambda x, y, z: smax(on_(x, y, z) - .0070, np.abs(z - waist) - .0115, .005)
    P(band, trim, (-.20, .20, -.18, .18, waist - .03, waist + .03), .001)
    for s in (1, -1): strip([(s * bib * .86, front(d, s * bib * .86, top - .012), top - .010), (s * .0600, -.0800, .6950), (s * .0610, -.0300, .7370), (s * .0480, .0320, .7570), (0, .0610, .7630)], [.0085] * 5, .5, trim, lambda p: (p[0], p[1], .45 * np.hypot(p[0], p[1])), k=.001)
    if back: bow((0, .0100 + max(b for z, a, b, c in D if .38 < z < .52), waist), .0500, .0380, trim, 1, tail)
    return d
def pouch(d0, px, pz, w, h, col, lip=.0022):   # a pocket on `d0`
    P(lambda x, y, z: smax(d0(x, y, z) - .0050 - .0050 * np.clip(1 - ((x - px) / w) ** 2, 0, 1) - lip * bump(z, pz + h - .007, .0045), smax(smax(np.abs(x - px) - w, np.abs(z - pz) - h, .008), y + .01, .003), .005), col, (px - w - .01, px + w + .01, -.21, 0, pz - h - .01, pz + h + .01), .001)
def glasses(H, col, r=.0345, ex=.0365, ez=.8420, t=.0038):
    y0 = front(H.skull, ex, ez) - .0095
    for s in (1, -1):
        c = np.array([s * ex * 1.03, y0, ez]); n = np.array([s * .24, -.97, 0])
        def rim(x, y, z, c=c, n=n):
            v = (x - c[0], y - c[1], z - c[2]); h = v[0] * n[0] + v[1] * n[1]; return np.hypot(np.sqrt(np.maximum(v[0] ** 2 + v[1] ** 2 + v[2] ** 2 - h * h, 0)) - r, h) - t
        P(rim, col, tuple(v for i in range(3) for v in (c[i] - r - .012, c[i] + r + .012)), .001)
        a = c + (s * r * .97, .0085, .004); rod(a, (s * .1130, -.0050, ez + .0170), t * .85, col, k=.001)
    strip([(-(ex - r + .0035), y0 - .003, ez + .004), (0, y0 - .0100, ez + .008), (ex - r + .0035, y0 - .003, ez + .004)], [t * .9] * 3, 1.0, col, fwd, k=.001)
def curls(pts, r, col, box, amp=.0030):   # a mass of round curls
    pts = np.array(pts, np.float32); rr = np.array(r, np.float32) * np.ones(len(pts), np.float32)
    def d(x, y, z):
        c = np.array([x.mean(), y.mean(), z.mean()]); far = max(np.ptp(x), np.ptp(y), np.ptp(z)) + .05; best = np.full(x.shape, .05, np.float32)
        for i in np.flatnonzero(np.linalg.norm(pts - c, axis=1) < far) if x.ndim == 3 else range(len(pts)):
            v = (x - pts[i, 0], y - pts[i, 1], z - pts[i, 2]); q = np.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2); t = np.arctan2(v[2], v[0] + v[1] * .6)
            best = smin(best, q - rr[i] + amp * np.abs(np.sin(t * 1.5 + q * 130 + i)), .004)
        return best
    P(d, col, box, .003)

def box(c, half, yaw, col, r=.006, k=.001, tilt=0, puff=0):   # a rounded box turned about the upright by yaw (0: facing front), leaning by tilt
    ca, sa, ct, st = math.cos(yaw), math.sin(yaw), math.cos(tilt), math.sin(tilt); m = max(half) * 1.5 + .01
    def loc(x, y, z):
        u, v, w = x - c[0], y - c[1], z - c[2]; u, v = u * ca + v * sa, -u * sa + v * ca; return u * ct + w * st, v, w * ct - u * st
    def d(x, y, z):
        u, v, w = loc(x, y, z); q = [np.abs(t) - h + r for t, h in zip((u, v, w), half)]
        q[1] = q[1] - puff * np.clip(1 - (u / half[0]) ** 2, 0, 1) * np.clip(1 - (w / half[2]) ** 2, 0, 1)
        return np.sqrt(sum(np.maximum(t, 0) ** 2 for t in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - r
    P(d, (lambda x, y, z: col(*loc(x, y, z))) if callable(col) else col, tuple(v for i in range(3) for v in (c[i] - m, c[i] + m)), k)
def beard(H, G, mz=.7800, chin=(.0580, .0460, .0380), cz=.7480, full=0, tache=1.0, n=13, gap=1):   # a shell over the jaw from the sideburns to a moustache, open round the mouth
    col, dark, light = G.c
    comb = lambda x, z: np.arctan2(x, .900 - z) * n + 1.1 * np.sin(z * 70 + 9 * np.abs(x)) + .5 * np.sin(x * 210)
    def d(x, y, z):
        u = np.abs(x); top = np.interp(u, [0, .012, .030, .044, .056, .068, .080, .090, .097, .103], [.8010, .8030, .7975, .7885, .7860, .7895, .7990, .8140, .8330, .8620])
        f = .0060 + full * (1 - ss(z, .770, .830)) + .0075 * (1 - ss(z, .785, .835)) + .006 * bump(z, .745, .035)
        e = smin(H.skull(x, y, z) - f, ell(x, y, z, (0, -.062, cz), chin), .03)
        e = e + .0052 * np.cos(comb(x, z)) ** 8 - .0022 * np.sin(comb(x, z) * .37 + 2)
        win = (np.hypot(x / (.0335 * gap), (z - mz + .001 - 7 * x * x) / (.0150 * gap)) - 1) * .015
        return smax(smax(smax(e, z - top, .010), -np.where(y < 0, win, .05), .007), y - .010, .012)
    tone = lambda x, y, z: mix(mix(paint(len(x), col), dark, .45 * (1 - ss(np.abs(np.sin(comb(x, z))), .0, .45))), light, .30 * ss(noise(x, y, z, 55), 0, 1))
    P(d, tone, (-.14, .14, -.16, .03, cz - chin[2] - .02, .86))
    P(lambda x, y, z: smin(ell(np.abs(x), y, z, (.0145, -.1035, .7985), (.0170, .0120 * tache, .0085 * tache)), ell(np.abs(x), y, z, (.0315, -.0985, .7905), (.0130 * tache, .0110, .0085 * tache)), .008) + .0022 * np.cos(np.arctan2(x, .826 - z) * 11) ** 8, tone, (-.06, .06, -.13, -.06, .77, .82), .006)
def combed(H, G, line=(.908, .898, .880, .872, .772), n=15, yc=.030, thick=.0120, top=None, knot=None):   # a full head of hair, combed down all round from the crown at y = yc, or back into `knot`; top: (ys, zs) where a bald head starts
    q = None if knot is None else (np.array(knot) - HC) / np.linalg.norm(np.array(knot) - HC)
    def polar(x, y, z):   # round the crown or the knot: which way, how far out, how far along
        if q is None: return x, y - yc, z
        v, w = y - HC[1], z - HC[2]; return x, v * q[2] - w * q[1], v * q[1] + w * q[2]
    def flow(x, y, z): u, v, w = polar(x, y, z); a = np.arctan2(u, v); return a * n + 1.1 * np.sin(w * 42 + 2 * a) + .5 * np.sin(a * 5), a
    def d(x, y, z):
        f, a = flow(x, y, z); rho = np.hypot(*polar(x, y, z)[:2]); on_ = ss(rho, .012, .055)
        e = H.skull(x, y, z) - thick - on_ * (.0026 * np.sin(f * .31 + 1.3) + .0012 * np.sin(f * .5)) + .0044 * on_ * np.sin(f * .5) ** 6
        if top: e = smax(e, z - np.interp(y, *top), .014)
        return smax(e, np.interp(y, [-.10, -.055, -.02, .01, .035], line) - .0045 * np.cos(f) * ss(y, .0, .04) - z, .008)
    def tone(x, y, z): f, a = flow(x, y, z); return mix(mix(paint(len(x), G.c[0]), G.c[1], .35 * np.sin(f * .5) ** 6), G.c[2], .22 * ss(np.sin(f * .31 + 1.3), .2, 1) + .15 * ss(z, .87, .96))
    P(d, tone, (-.14, .14, -.13, .14, .74, .98), .003)
def socks(col, r=.0505): P(lambda x, y, z: np.hypot(np.hypot(np.abs(x) - FX + .006, (y - .013) / 1.16) - r, (z - .1500) / 1.5) - .0122 - .0022 * np.sqrt(np.abs(np.sin(np.arctan2(y - .016, np.abs(x) - FX + .006) * 14))), col, (-.17, .17, -.08, .11, .11, .19), .001)
def tights(col, r=1.0): P(lambda x, y, z: np.maximum(np.hypot(np.abs(x) - LX, (y - .010) / 1.12) - np.interp(z, [.13, .20, .33], [.0470, .0465, .0560]) * r - .0011 * np.sqrt(np.abs(np.sin(np.arctan2(y - .010, np.abs(x) - LX) * 14))), np.maximum(.120 - z, z - .330)), col, (-.15, .15, -.08, .10, .11, .34))
def coat(prof, col, rs=(.0630, .0590, .0560, .0550, .0580, .0565), us=(.06, .12, .18, .235, .29, .335), end=.338, hem=.398, neck=.0, folds=0, flap=None, out=0, k=.002):
    """A plain cloth top. folds: how deep its skirt falls in folds; flap: draws the edge of its front there (x)."""
    def d(x, y, z):
        u = np.abs(x); t = np.arctan2(x, -y)
        f = .0030 * bump(z - .55 * (u - .09), .560, .011) * ss(u, .05, .10) + .0024 * bump(z + .08 * np.sin(x * 16), .500, .010) + folds * ss(z, .46, hem + .02) * np.sin(t * 10 + .5)
        e = smin(loft(x, y, z, prof) - f - out, arm(x, y, z, us, rs, end), .045)
        if flap is not None: e = e + .0028 * bump(x, flap, .0020) * (y < 0) * (z < .70)
        e = e - .0030 * bump(z, hem + .014, .006) + .0020 * bump(z, hem + .024, .0020)
        return smax(smax(e, hem - z, .010), z - .738 + neck * ss(-y, .0, .05), .010)
    P(d, col, (-end - .01, end + .01, -.20, .20, hem - .02, .76), k); return d
def lapels(d0, col, z0=.640, w=.0220, flat=.45, x0=.012):   # a turned collar, meeting at (0, z0)
    for s in (1, -1):
        strip([(s * x0, front(d0, s * x0, z0) - .002, z0), (s * .0420, front(d0, s * .042, z0 + .026) - .002, z0 + .026), (s * .0740, -.0540, .7040), (s * .0730, .0060, .7360), (s * .0450, .0520, .7560), (0, .0680, .7600)], [w * .55, w, w * 1.05, w, w * .96, w * .96], flat, col, lambda p: (p[0], p[1], .45 * np.hypot(p[0], p[1])), k=.001)
def buttons(d0, zs, col, x=0, r=.0080):
    for z in zs: blob((x, front(d0, x, z) - .0010, z), (r, .0045, r), col, .001)
def scarf(col, tail=True, side=1, fold=.0215, y=0, stripes=None):   # wound round the neck, one end hanging down the front
    c = col if stripes is None else stripes
    P(lambda x, y_, z: np.hypot(np.hypot(x / 1.10, y_ - .002) - .0660, (z - .7230 + .20 * (y_ + .02) + .006 * np.sin(np.arctan2(x, -y_) * 2 + .6)) / 1.25) - fold - .0022 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y_) * 26))) + .0030 * bump(z + .20 * y_ - .010 * np.sin(np.arctan2(x, -y_) * 2), .7250, .0030), col, (-.12, .12, -.13, .12, .66, .79), .003)

def fuzz(x, y, z, a=.0030): return a * noise(x, y, z, 190) + .5 * a * noise(x, y, z, 330)
def clumps(t, v, a):   # shaggy fur: soft locks a deep, t round the body (radians) and v down it, no two rows alike
    w = 1.6 * np.sin(v * 31 + 2 * np.sin(t * 2.3)) + .9 * np.sin(v * 53 + t * 3)
    return a * ((1 - np.sqrt(np.sin(t * 5.5 + w) ** 2 + .02)) * (.55 + .45 * np.sin(v * 62 + 2.6 * np.sin(t * 3.7 + 1))) + .25 * np.sin(t * 17 + v * 90) - .15)
def furcollar(col, r=.0660, w=.0270, z0=.7220, lean=.20):   # a thick ruff round the neck
    P(lambda x, y, z: np.hypot(np.hypot(x / 1.12, y - .002) - r, (z - z0 + lean * (-y - .02) * -1) / 1.15) - w - fuzz(x, y, z, .0045), col, (-.13, .13, -.13, .13, .65, .80), .003)
def hood(col, rim, w=.0190):   # a hood, down: a soft pouch between the shoulders and its thick edge round the neck
    P(lambda x, y, z: smax(ell(x, y, z, (0, .0720, .6880), (.0980, .0520, .0780)) + .0030 * bump(x, 0, .0024), .0300 - y, .014), col, (-.12, .12, .02, .15, .60, .78), .008)
    strip([(-.0860, -.0100, .7250), (-.0820, .0420, .7420), (-.0480, .0930, .7440), (0, .1090, .7400), (.0480, .0930, .7440), (.0820, .0420, .7420), (.0860, -.0100, .7250)], [w * .8, w, w * 1.1, w * 1.1, w * 1.1, w, w * .8], .70, rim, lambda p: (p[0], p[1], .8), k=.004)
def pompom(c, r, col): P(lambda x, y, z: ell(x, y, z, c, (r, r, r * .94)) - fuzz(x, y, z, .0050), col, tuple(v for i in range(3) for v in (c[i] - r - .01, c[i] + r + .01)), .002)
def muffs(H, col, band, out=0):   # earmuffs: a band over the head, a fluffy pad on each ear, `out` further over long hair
    on = H.on; strip([on(92, 8, .014 + out), on(90, 34, .013 + out), on(88, 62, .012), on(0, 90, .012), on(-88, 62, .012), on(-90, 34, .013 + out), on(-92, 8, .014 + out)], [.0085] * 7, .5, band, away, k=.001)
    for s in (1, -1): P(lambda x, y, z, s=s: smax(np.hypot(y - .004, z - EAR - .002) - .0400 - out * .3, np.abs(x - s * (.1300 + out)) - .0190, .022) - fuzz(x, y, z, .0045), col, (min(s * .10, s * (.165 + out)), max(s * .10, s * (.165 + out)), -.065, .07, .77, .90), .002)
def scarf_tail(d0, x0, col, z1=.520, w=.0260, sway=.012, rib=.0100, fringe=None):   # a scarf's end down the front of `d0`
    zs = np.linspace(.690, z1, 6); xs = x0 + sway * np.linspace(0, 1, 6)
    strip([(x, min(front(d0, x, z) - .006, -.080), z) for x, z in zip(xs, zs)], [w * .8] + [w] * 5, .36, col, fwd, rib=rib, k=.002)
    for i in range(-2, 3): rod((xs[-1] + i * w * .36, front(d0, xs[-1], z1) - .007, z1 - w * .8), (xs[-1] + i * w * .42, front(d0, xs[-1], z1) - .007, z1 - w * .8 - .020), .0040, fringe or col, .0030, k=.001)
def fairisle(base, motif, z0, rows, s=.0190):   # a knitted yoke pattern in bands down from z0
    def c(x, y, z):
        o = base(x, y, z); sl = (np.abs(x) > .125) & (z > .585); u = np.where(sl, ang(y, z) * .054, np.arctan2(x, -y) * .115); v = np.where(sl, z0 - (np.abs(x) - .125) * 1.0 - .045, z)
        for i, (dz, col, kind) in enumerate(rows):
            q = v - z0 + dz; t = np.abs((u / s + .5 * (i % 2)) % 1 - .5) * 2
            on = np.abs(q) < .0026 if kind == 'line' else np.abs(q) + t * .0095 < .0085 if kind == 'diamond' else (np.abs(q - .0045 * (2 * t - 1)) < .0030)
            o = mix(o, col, 1.0 * on)
        return o
    return c

# ---------------------------------------------------------------- mesh it
BIG = .05
def scene(parts, x, y, z, own=False):
    d = np.full(x.shape, BIG, np.float32); near = d.copy(); nxt = d.copy(); idx = np.zeros(x.shape, np.int16)
    lo = (x.min(), y.min(), z.min()); hi = (x.max(), y.max(), z.max())
    for i, (f, _, b, k) in enumerate(parts):
        if any(hi[j] < b[2 * j] - .01 or lo[j] > b[2 * j + 1] + .01 for j in range(3)): continue
        out = np.maximum(np.maximum(np.maximum(b[0] - x, x - b[1]), np.maximum(b[2] - y, y - b[3])), np.maximum(b[4] - z, z - b[5]))
        e = np.maximum(f(x, y, z), out).astype(np.float32)
        d = smin(d, e, k)
        if own:
            m = e < near; nxt = np.where(m, near, np.minimum(nxt, e)); idx = np.where(m, i, idx); near = np.where(m, e, near)
    return (d, idx, nxt - near) if own else d + .0005 * noise(x, y, z, 42)   # hand-pressed, never quite true
B = 24
LO = np.array([-.51, -.19, -.012]); N = np.ceil(np.array([1.02, .39, 1.04]) / VOX / B).astype(int) * B
def roomy():   # the grid grown to hold every part: a tall hat, a wide brim, a pack
    global LO, N
    lo = np.minimum(LO, np.min([[p[2][0], p[2][2], -9] for p in PARTS], 0).clip([-.51, -9, -.012])) if PARTS else LO
    lo[2] = -.012; hi = np.maximum(LO + N * VOX, np.max([[p[2][1], p[2][3], p[2][5]] for p in PARTS], 0) + .01); LO, N = lo, np.ceil((hi - lo) / VOX / B).astype(int) * B
def mesh(name, parts, tris=0, first=0):
    G = np.empty(tuple(N), np.float32)
    def block(ijk):
        c = LO + (np.array(ijk) + B / 2) * VOX; r = B * VOX * .87
        g = np.linspace(-.5, .5, 5) * B * VOX   # a coarse look first: only blocks the surface passes near are worth filling in
        e = scene(parts, *np.meshgrid(*(c[i] + g for i in range(3)), indexing='ij')); s = tuple(slice(v, v + B) for v in ijk)
        if e.min() > r * .45 or e.max() < -r * .45: G[s] = e.flat[62]; return
        G[s] = scene(parts, *np.meshgrid(*((LO[i] + (ijk[i] + np.arange(B)) * VOX).astype(np.float32) for i in range(3)), indexing='ij'))
    with ThreadPoolExecutor(12) as ex:
        list(ex.map(block, [(i, j, k) for i in range(0, N[0], B) for j in range(0, N[1], B) for k in range(0, N[2], B)]))
        grid = openvdb.FloatGrid(BIG); grid.copyFromArray(G)
        pts, quads = grid.convertToQuads(isovalue=0.0); pts = pts * VOX + LO; quads = quads[:, ::-1]
        fn = np.cross(pts[quads[:, 2]] - pts[quads[:, 0]], pts[quads[:, 3]] - pts[quads[:, 1]]); vn = np.zeros_like(pts)
        for j in range(4): np.add.at(vn, quads[:, j], fn)
        vn /= np.maximum(np.linalg.norm(vn, axis=1), 1e-12)[:, None]
        if np.mean(scene(parts, *(pts[::997] + vn[::997] * .003).T)) < 0: vn = -vn; quads = quads[:, ::-1]
        o = np.argsort((pts[:, 2] // .04) * 1e4 + (pts[:, 0] // .04) * 100 + pts[:, 1] // .04); cols = np.empty((len(pts), 4), np.float32); cols[:, 3] = 1; rm = np.tile(np.float32([1, .75, 0, 1]), (len(pts), 1))
        def tint(ii):
            x, y, z = pts[ii].T; _, idx, near = scene(parts, x, y, z, True); c = np.empty((len(ii), 3))
            for i in np.unique(idx): m = idx == i; c[m] = parts[i][1](x[m], y[m], z[m]); rm[ii[m], 1:3] = (METAL[i + first], .6) if i + first in METAL else (.75, 0)
            shade = 1 - .22 * (1 - ss(near, 0, .0045))              # a soft dark line where two parts meet
            for h, w in ((.004, .30), (.016, .26)): shade = shade * (1 - w * (1 - ss(scene(parts, *(pts[ii] + vn[ii] * h).T) / h, .15, .95)))   # and in every crease
            cols[ii, :3] = c * (shade * (1 + .035 * noise(x, y, z, 26)))[:, None]
        list(ex.map(tint, np.array_split(o, min(400, len(o)))))
    me = bpy.data.meshes.new(name); me.from_pydata(pts, [], quads); me.update()
    me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', cols.ravel())
    if METAL: me.color_attributes.new('RM', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', rm.ravel())
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    bpy.ops.object.shade_smooth()
    if tris: ob.modifiers.new('d', 'DECIMATE').ratio = tris / 2 / len(quads); bpy.ops.object.modifier_apply(modifier='d')
    mt = bpy.data.materials.new(name); mt.use_nodes = True; nt = mt.node_tree
    v = nt.nodes.new('ShaderNodeVertexColor'); v.layer_name = 'Col'; bs = nt.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value = .75
    nt.links.new(v.outputs['Color'], bs.inputs['Base Color']); me.materials.append(mt)
    print('sculpted', name, len(me.polygons), 'faces', round(time.time() - t0), 's; height', round(float(pts[:, 2].max()), 3), flush=True)
t0 = time.time()
def build(worn=None, room=False, tris=9000):   # everything from PARTS[worn] on is a loose piece of its own (Theo's headphones); room: see roomy
    if room: roomy()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if worn: mesh('Worn', PARTS[worn:], tris, worn)
    mesh('Body', PARTS[:worn])
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
