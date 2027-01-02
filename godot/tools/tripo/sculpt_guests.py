# The guests, visitors and costumes that Tripo made until 2026-12-25, one function each, sculpted here to look the same
# (Christian: "same thing, just make it yourself, so it's easier for you to edit them"). conv.sh comes here for their keys;
# the key is read off the output file. A new one: write its function, then README "Sculpted here, not in Tripo".
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

WHITE, CREAM, INK, GOLD = 0xF2EFEA, 0xEFE3CA, 0x241C1A, 0xB98A34
def dk(h, f=.62): return sum(int((h >> s & 255) * f) << s for s in (16, 8, 0))
def lt(h, f=.28): return sum(int((h >> s & 255) + (255 - (h >> s & 255)) * f) << s for s in (16, 8, 0))
def cl(h, a=.38, f=50): return lumpy(h, dk(h), a, f)
def fur(h=WHITE): return lumpy(h, dk(h, .80), .5, 170)
_hands = hands
def hands(col, **kw):   # with a wrist, so a wide sleeve's end is not a gap
    _hands(col, **kw)
    for s in (1, -1): rod((s * .300, .002, AZ), (s * .392, .002, AZ), .0330, col, k=.002)
def fit(z):   # how far everything so far reaches at that height: half its width, half its depth, for a band round it
    f = lambda x, y, z: np.min([p[0](x, y, z) for p in PARTS], 0); x = np.linspace(.16, .05, 400); return float(x[np.argmax(f(x, np.full(400, .004), np.full(400, z)) < 0)]) + .002, .004 - front(f, .03, z) + .003
def cyl(x, y, rx, ry): return (np.hypot(x / rx, y / ry) - 1) * np.minimum(rx, ry)
def bx(c, r): return tuple(v for i in range(3) for v in (c[i] - r, c[i] + r))
out_ = lambda p: (p[0], p[1], .1)

# ---------------------------------------------------------------- heads
def who(skin, hair, her=0, seed=4, **kw):
    deep = skin < 0xB00000
    o = dict(jaw=(.0940, .0880, .0765) if her else (.0990, .0900, .0790), nose=(.0125, .0150, .0115) if her else (.0170, .0195, .0145), mouth=(.7780, .0230, 13), bw=.0056 if her else .0080, lip=(0x6A241C if deep else 0x8A3430) if her else 0x4A201A,
             brows=((.0190, .8795), (.0370, .8850), (.0550, .8775)) if her else ((.0180, .8755), (.0370, .8800), (.0570, .8715))); o.update(kw)
    H = Head(skin, 0xA8452F if deep else 0xDE6C58, o.pop('brow', dk(hair, .72)), **o); return H, Hair(hair, dk(hair), lt(hair), seed=seed)
def short(H, G, thick=.0125, sweep=1, hat=0):   # a boy's or a man's cut; sweep: its fringe, to that side
    combed(H, G, thick=thick)
    if not hat:
        for a0, a1, a2, r in ((-44, -24, 2, .0190), (-28, -4, 24, .0205), (-8, 18, 46, .0195), (22, 44, 66, .0160)): G.lock([H.on(sweep * a0, 46, .000), H.on(sweep * a1, 42, .013), H.on(sweep * a2, 31, .006)], [.0140, r, .0080], .62, groove=.14, n=3)
    burns(H, G)
def burns(H, G, low=-6):
    for s in (1, -1): G.lock([H.on(s * 68, 26, .001), H.on(s * 72, 10, .004), H.on(s * 74, low, .001)], [.0110, .0125, .0060], .5)
def fringe(H, G, low=0, side=1):   # what shows of it under a hat's brim
    for a0, a1, a2, z2 in ((8, 28, 50, 19), (6, -14, -36, 21), (24, 46, 66, 12), (-10, -34, -60, 13)): G.lock([H.on(side * a0, 46, .000), H.on(side * a1, 34 - low, .007), H.on(side * a2, z2 - low * .4, .003)], [.0130, .0175, .0060], .55, groove=.14)
def parted(H, G):
    for a, b, c, d in ((10, 30, 50, 70), (4, -18, -42, -66)): G.lock([H.on(a, 46, .000), H.on(b, 36, .006), H.on(c, 23, .009), H.on(d, 9, .003)], [.0120, .0205, .0195, .0085], .56, groove=.14, n=3)
def long_(H, G, zb=.700, wide=1.0):   # loose to the shoulders
    combed(H, G, thick=.0120); col, dark, light = G.c
    flow = lambda x, y, z: np.arctan2(x, y - .012) * 13 + 1.2 * np.sin(z * 34 + 2 * np.arctan2(x, y - .012))
    def mane(x, y, z):
        e = np.hypot(x / 1.05 / wide, (y - .012) / .97) - np.interp(z, [.690, .715, .760, .820, .860, .885, .910, .930], [.0980, .1130, .1170, .1150, .1090, .1010, .0880, .0700]) + .0042 * np.sin(flow(x, y, z) * .5) ** 6
        return smax(smax(e, zb + .0070 * np.cos(flow(x, y, z)) + .0140 * bump(np.abs(x), .115, .03) - z, .010), -.0060 - y, .012)
    P(mane, lambda x, y, z: mix(mix(paint(len(x), col), dark, .35 * np.sin(flow(x, y, z) * .5) ** 6), light, .25 * ss(noise(x, y, z, 40), 0, 1)), (-.15 * wide, .15 * wide, -.05, .15, zb - .02, .94), .008)
    for s in (1, -1): G.lock([H.on(s * 72, 26, .002), H.on(s * 80, 8, .010), H.on(s * 86, -10, .016), (s * .1110, -.0080, .7700), (s * .1010, -.0120, zb + .026)], [.0130, .0180, .0190, .0170, .0060], .60, groove=.14, n=3)
def plait(G, pts, tie, r0=.0205):   # a braid along pts, its end tied
    L = curve(pts, 4)
    for i, p in enumerate(L[:-1]):
        t = L[min(i + 1, len(L) - 1)] - L[max(i - 1, 0)]; t /= np.linalg.norm(t); n = np.cross(t, (0, 0, 1)); n /= np.linalg.norm(n) + 1e-6; r = r0 * (1 - .22 * i / len(L)); sd = 1 if i % 2 else -1
        G.lock([p + n * sd * r * .75 - t * r * .7, p + n * sd * r * .25, p - n * sd * r * .45 + t * r * .9], [r * .55, r * .80, r * .45], .8, out=lambda q: (q[0] * .3, -1, .3), groove=.10, n=2)
    e = L[-1]; P(lambda x, y, z: np.hypot(np.hypot(x - e[0], y - e[1]) - .0115, (z - e[2]) / 1.3) - .0056, tie, bx(e, .022), .001); G.lock([e, e + (.002, -.004, -.018), e + (.005, -.002, -.040)], [.0100, .0150, .0040], .75, out=fwd)
def tache(G, w=1.0, h=1.0, curl=0):   # a moustache; curl: its tips turned up
    col, dark, _ = G.c
    P(lambda x, y, z: smin(ell(np.abs(x), y, z, (.0145 * w, -.1035, .7990), (.0185 * w, .0130, .0090 * h)), ell(np.abs(x), y, z, (.0340 * w, -.0965, .7925 + curl * .004), (.0150 * w, .0110, .0072 * h)), .008) + .0018 * np.cos(np.arctan2(x, .826 - z) * 11) ** 8, lambda x, y, z: mix(paint(len(x), col), dark, .4 * ss(noise(x, y, z, 80), 0, 1)), (-.075 * w, .075 * w, -.13, -.06, .77, .825), .003)
    if curl:
        for s in (1, -1): G.lock([(s * .0400 * w, -.0960, .7930), (s * .0580 * w, -.0890, .7960), (s * .0670 * w, -.0800, .8080), (s * .0580 * w, -.0850, .8180)], [.0085, .0080, .0062, .0035], .8, out=fwd)
def fall(G, zb, wide, y=-.118, n=9, r=.0200, top=.765):   # a long beard, lock over lock down to zb
    for row, (k, dy) in enumerate(((1.0, 0), (.72, -.008))):
        m = n if not row else n - 3
        for i in range(m):
            t = (i / (m - 1)) * 2 - 1; q = 1 - .55 * t * t; z1 = top + (zb - top) * q * k; x0 = t * .070; yb = y + .038 * t * t + dy
            G.lock([(x0 * .90, -.070 + .030 * t * t, top), (x0 * wide * 1.05, yb - .004, top + (z1 - top) * .40), (x0 * wide, yb, top + (z1 - top) * .75), (x0 * wide * .72, yb + .008, z1)], [r * .9, r * 1.1, r * .95, .0050], .75, out=fwd, groove=.16, n=3)

# ---------------------------------------------------------------- hats
def crown(col, z0, prof, dent=lambda x, y: 0, top_r=.016, k=.003):   # a hat's crown: prof (height over z0, half width, half depth)
    p = np.array(prof); h = p[-1, 0]
    def d(x, y, z): t = z - z0; return smax(smax(cyl(x, y - .004, np.interp(t, p[:, 0], p[:, 1]), np.interp(t, p[:, 0], p[:, 2])), t - h + dent(x, y), top_r), -t, .003)
    m = p[:, 1:].max() + .02; P(d, col, (-m, m, -m, m, z0 - .01, z0 + h + .02), k); return d
def band(col, z0, r, h=.0110, ry=None, out=.0040): P(lambda x, y, z: smax(np.abs(cyl(x, y - .004, r, ry or r)) - out, np.abs(z - z0) - h, .003), col, (-r - .02, r + .02, -r - .02, r + .02, z0 - h - .01, z0 + h + .01), .001)
def brim(col, z0, rx, ry, lift_=lambda x, y: 0, thick=.0052, k=.004):
    P(lambda x, y, z: smax(cyl(x, y - .004, rx, ry), np.abs(z - z0 - lift_(x / rx, y / ry)) - thick, .007), col, (-rx - .01, rx + .01, -ry - .01, ry + .02, z0 - .06, z0 + .07), k)
def fedora(col, ribbon, rx=.158, ry=.150, h=.105, z0=.902, edge=None):
    dent = lambda x, y: .020 * bump(x, 0, .018) * ss(np.abs(y + .01), .12, .02) + .010 * np.maximum(-y / .1, 0) ** 2
    crown(col, z0, ((0, .1130, .1090), (h * .5, .1010, .0980), (h, .0820, .0860)), dent); brim(edge or col, z0, rx, ry, lambda u, v: .012 * u * u - .006 * np.maximum(-v, 0) ** 2); band(ribbon, z0 + .017, .1125, ry=.1085)
def dome(col, z0, r, h, k=.003, rib=0):   # half an egg, open below
    P(lambda x, y, z: smax(ell(x, y - .004, z, (0, 0, z0), (r, r * .98, h)) - rib * np.sqrt(np.abs(np.sin(np.arctan2(x, y - .004) * 13))), z0 - .02 - z, .006), col, (-r - .02, r + .02, -r - .02, r + .02, z0 - .03, z0 + h + .02), k)
def furband(z0=.8980, h=.0200, tilt=.10): P(lambda x, y, z: np.hypot(np.maximum(np.abs(cyl(x, y - .004, .1120, .1090)) - .004, 0), np.maximum(np.abs(z - z0 + tilt * y) - h * .55, 0)) - h * .62 - fuzz(x, y, z, .0040), fur(), (-.15, .15, -.15, .15, z0 - .05, z0 + .05), .002)
def nightcap(col, tail, r=.040, h=.105):   # a soft cap whose tail falls to one side
    dome(col, .900, .1140, h); strip(tail, [r * 1.7, r * 1.35, r, r * .72, r * .45][:len(tail)], .85, col, away, k=.030)
def round_(c, n, r, t, col, k=.001):   # a disc facing n: a lens, a mirror, a medal
    c = np.array(c, float); n = np.array(n, float); n /= np.linalg.norm(n)
    def d(x, y, z): v = (x - c[0], y - c[1], z - c[2]); h = v[0] * n[0] + v[1] * n[1] + v[2] * n[2]; return smax(np.sqrt(np.maximum(v[0] ** 2 + v[1] ** 2 + v[2] ** 2 - h * h, 0)) - r, np.abs(h) - t, min(t, .003))
    P(d, col, bx(c, r + t + .01), k)
def hoop(c, n, r, t, col, k=.001):
    c = np.array(c, float); n = np.array(n, float); n /= np.linalg.norm(n)
    def d(x, y, z): v = (x - c[0], y - c[1], z - c[2]); h = v[0] * n[0] + v[1] * n[1] + v[2] * n[2]; return np.hypot(np.sqrt(np.maximum(v[0] ** 2 + v[1] ** 2 + v[2] ** 2 - h * h, 0)) - r, h) - t
    P(d, col, bx(c, r + t + .01), k)

# ---------------------------------------------------------------- clothes
def body(w=1.0, hem=.270, flare=1.0): return [(hem - .05, .1560 * w * flare, .1300 * w * flare, .003), (.330, .1500 * w * (1 + (flare - 1) * .7), .1240 * w * (1 + (flare - 1) * .7), .002), (.430, .1440 * w, .1130 * w, 0), (.500, .1330 * w, .1060 * w, 0), (.580, .1290 * w, .1010 * w, 0), (.635, .1210 * w, .0940 * w, .001), (.685, .0980, .0780, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
def torso(w=1.0): return body(w)[2:]
def shirt(col, w=1.0, z0=.36):   # what shows in an open coat
    P(lambda x, y, z: smax(loft(x, y, z, body(w * .93)), np.maximum(z0 - z, z - .735), .008), col, (-.17, .17, -.15, .15, z0 - .02, .76), .002)
def open_coat(prof, col, gap, z1=.735, **kw):   # a coat hanging open: half its gap at each height, [(z, x), ...]
    C0 = coat(prof, col, **kw); d0, c0, b0, k0 = PARTS.pop(); g = np.array(gap)
    def C(x, y, z): return smax(d0(x, y, z), np.where(y < .0, np.interp(z, g[:, 0], g[:, 1]) - np.abs(x), -.05), .010)
    def hollow(x, y, z): return smax(C(x, y, z), -(loft(x, y, z, prof) + .0150), .004)   # a thickness of cloth, not a solid
    P(hollow, c0, b0, k0); return d0
def belt(prof, z, col, buckle=None, h=.0135, out=.0090, bw=.0230):
    P(lambda x, y, z_: smax(loft(x, y, z_, prof) - out, np.abs(z_ - z) - h, .005), col, (-.30, .30, -.26, .26, z - h - .01, z + h + .01), .001)
    if buckle:
        y0 = front(lambda x, y, z_: loft(x, y, z_, prof) - out, 0, z); n = len(PARTS)
        P(lambda x, y, z_: smax(np.abs(np.maximum(np.abs(x) - bw, np.abs(z_ - z) - h * 1.35)) - .0042, np.abs(y - y0) - .0060, .003), buckle, (-bw - .02, bw + .02, y0 - .02, y0 + .02, z - h * 2.2, z + h * 2.2), .001); rod((0, y0 - .004, z), (bw, y0 - .004, z), .0032, buckle, k=.001); metal(n, .35)
def cuffs(col, u=.3400, r=.0520, w=.0150, furry=0): ring(u, r, w, fur(col) if furry else cl(col), long=1.5, rib=0, amp=0)
def mitts(h, knitted=0, cuff=None):
    col = cl(h, .38, 60); hands(col, bumps=(lambda u, y, z: .45 * knit(z + .3 * y, u, .0130, .0105, .0024)) if knitted else (lambda u, y, z: 0)); ring(.3700, .0390, .0085, cuff or col, long=1.3, rib=13 if knitted else 0)
def tall(h, top=.300, r0=.0560, r1=.0600, sole=None, roll=None):   # a high boot
    c = cl(h, .45, 40); boots(c, cl(sole or dk(h, .5), .3, 60), dk(h, .45))
    P(lambda x, y, z: smax(np.hypot(np.abs(x) - LX - .004, (y - .012) / 1.12) - np.interp(z, [.12, top], [r0, r1]) - .0024 * bump(z + .01 * np.sin(leg_a(x, y)), .175, .007), np.maximum(.110 - z, z - top), .006), c, (-.17, .17, -.10, .11, .09, top + .01), .012)
    P(lambda x, y, z: np.hypot(np.hypot(np.abs(x) - LX - .004, (y - .012) / 1.12) - r1, (z - top + .008) / (2.2 if roll else 1)) - (.0095 if roll else .0050), cl(roll) if roll else c, (-.17, .17, -.11, .12, top - .05, top + .03), .002)
def shoes(h, lace=None, sole=0xC9B48E): boots(cl(h, .45, 40), cl(sole, .4, 60), dk(h, .5), lace=lace)
def toggles(C, zs, wood=0xB8804A):
    for z in zs: y0 = front(C, 0, z) - .0030; rod((-.0230, y0 + .001, z), (.0230, y0 + .001, z), .0030, CREAM, k=.001); rod((-.0140, y0 - .0045, z - .001), (.0140, y0 - .0045, z + .001), .0064, wood, k=.001)
def strap(C, s, z1, col, w=.0110, x1=.120):   # over one shoulder and across to the other hip
    f = lambda x, z: (x, front(C, x, z) - .0040, z); b = lambda x, z: (x, behind(C, x, z) + .0040, z)
    run = [(s * (.052 + (-x1 - .052) * t), .688 + (z1 - .688) * t) for t in np.linspace(0, 1, 7)]   # on the cloth all the way down
    strip([f(*q) for q in run[::-1]] + [(s * .0700, -.0250, .7360), (s * .0680, .0300, .7440)] + [b(*q) for q in run], [w] * 16, .36, col, lambda p: (p[0] * .4, p[1], .5 * (p[2] > .715)), k=.001)
def bitmap(rows, x, z, cx, cz, px):   # 1 where a little picture is, seen from the front ('#' on)
    a = np.array([[c == '#' for c in r.ljust(max(map(len, rows)))] for r in rows]); i = np.floor((x - cx) / px + a.shape[1] / 2).astype(int); j = np.floor((cz - z) / px + a.shape[0] / 2).astype(int)
    ok = (i >= 0) & (i < a.shape[1]) & (j >= 0) & (j < a.shape[0]); return ok & a[np.clip(j, 0, a.shape[0] - 1), np.clip(i, 0, a.shape[1] - 1)]
DEER = ('#.#...#.#', '#.##.##.#', '.###.###.', '...###...', '...#####.', '...###...', '..####....', '#########.', '.########.', '.########.', '.#.#..#.#.', '.#.#..#.#.', '.#.#..#.#.')

# ================================================================ the people
def antlers():   # the boy in the reindeer headband and the Christmas jumper
    H, G = who(0xF0BE98, 0xD97328, brow=0xC4621E, seed=3); on = H.on; combed(H, G, thick=.0125)
    for a0, a1, a2, r in ((40, 18, -14, .0210), (52, 34, 8, .0215), (30, 0, -36, .0200), (12, -26, -58, .0180)): G.lock([on(a0, 52, .004), on(a1, 42, .015), on(a2, 26, .007)], [.0150, r, .0080], .62, groove=.14, n=3)
    burns(H, G); felt = cl(0x8A5C3C, .4, 60)
    strip([on(92, 6, .012), on(90, 34, .015), on(88, 62, .016), on(0, 90, .016), on(-88, 62, .016), on(-90, 34, .015), on(-92, 6, .012)], [.0135] * 7, .45, felt, away, k=.002)
    for s in (1, -1):
        a, b = np.array(on(s * 90, 44, .016)), np.array([s * .1650, -.0060, .9430]); strip([a, (a + b) / 2 + (0, 0, .006), b], [.0120, .0220, .0070], .45, felt, fwd, k=.003); strip([a * .6 + b * .4 + (0, -.009, .002), b * .8 + a * .2 + (0, -.008, 0)], [.0085, .0060], .5, 0xD9A98C, fwd, k=.002)
        L = [(s * .0500, .0060, .9500), (s * .0780, .0060, 1.0050), (s * .1080, .0020, 1.0500), (s * .1060, 0, 1.1100)]; horn = cl(0x4E3222, .5, 60); c = curve(L, 6)
        for i in range(len(c) - 1): rod(c[i], c[i + 1], .0150 - .0052 * i / len(c), horn, .0150 - .0052 * (i + 1) / len(c), k=.004)
        for p, q in (((s * .0780, .0060, 1.0050), (s * .0500, -.004, 1.0420)), ((s * .1020, .0020, 1.0400), (s * .1480, .002, 1.0600)), ((s * .1480, .002, 1.0600), (s * .1520, .002, 1.0980))): rod(p, q, .0110, horn, .0075, k=.006)
    n = len(PARTS); blob((-.1500, -.004, 1.0200), (.0135, .0135, .0135), 0xB01E22, .001); metal(n, .3); rod((-.1500, -.004, 1.030), (-.1480, .002, 1.056), .0020, GOLD, k=.001); lift(0, .96)
    knit_ = cl(0xEFE3C6, .25, 60); RED, GREEN = 0xA8292A, 0x2C6E3C
    def pattern(x, y, z):
        o = knit_(x, y, z); sl = (np.abs(x) > .125) & (z > .585); u = np.where(sl, ang(y, z) * .054, np.arctan2(x, -y) * .115); v = np.where(sl, .640 - (np.abs(x) - .125) * 1.0, z)
        zig = np.abs((u / .0130) % 1 - .5) * 2
        for q in (.6660, .5900, .4960, .4330): o = mix(o, RED, 1.0 * (np.abs(v - q - .0050 * (zig - .5)) < .0024))
        for q, off in ((.6280, 0), (.5450, .5), (.4640, 0)):
            t = ((u / .0460 + off + .5) % 1 - .5) * .0460; h = (v - q + .0200) / .0400; edge = .0150 * (1 - h) * (.65 + .35 * ((h * 3) % 1 < .5)); keep = (q != .5450) | (np.abs(u) > .062) | (y > 0)
            o = mix(o, GREEN, 1.0 * (h > 0) * (h < 1) * (np.abs(t) < edge) * keep); t2 = ((u / .0460 + off) % 1 - .5) * .0460; o = mix(o, RED, 1.0 * (np.hypot(t2, v - q) < .0032) * keep)
        return mix(o, RED, 1.0 * (bitmap(DEER, x, z, -.0300, .5450, .0044) | bitmap([r[::-1] for r in DEER], x, z, .0320, .5450, .0044)) * (y < -.05))
    C = jumper(torso(), pattern, knit_, rs=(.0640, .0600, .0575, .0560, .0590, .0575)); g = cl(0x2C7A3A, .4, 60); scarf(g, fold=.0230); scarf_tail(C, .0400, g, z1=.5300, w=.0270, sway=.006)
    mitts(0xBE2430, 1); cord = lambda x, y, z: .0014 * np.sin(leg_a(x, y) * 26); trousers(cl(0x6E452C, .4, 42), nap=cord); shoes(0x5C3826, lace=0x3E261A); build(room=True)

def chef():   # white jacket, neckerchief, striped apron, a tall toque
    H, G = who(0xEDB590, 0x6E3F28, seed=5); short(H, G, thick=.0100, hat=1); tache(G, .95, .85, curl=.4)
    pl = lambda x, y: np.sqrt(np.abs(np.sin(np.arctan2(x, y - .004) * 7)))
    P(lambda x, y, z: smax(cyl(x, y - .004, np.interp(z, [.92, .96, 1.03, 1.10, 1.14], [.1040, .1100, .1230, .1330, .1240]), np.interp(z, [.92, .96, 1.03, 1.10, 1.14], [.1010, .1070, .1190, .1290, .1200])) + .0085 * (1 - pl(x, y)) * ss(z, .935, .99), z - 1.130 + .010 * np.hypot(x, y) / .1 + .008 * noise(x, y, z, 30), .030), cl(WHITE, .22, 40), (-.16, .16, -.16, .16, .92, 1.17), .004)
    P(lambda x, y, z: smax(np.abs(cyl(x, y - .004, .1090, .1060)) - .0080, np.abs(z - .9200 + .10 * y) - .0310, .008), cl(WHITE, .2, 40), (-.14, .14, -.14, .14, .86, .97), .003); lift(0, .93)
    white = cl(0xF0EEEA, .2, 40); B = body(1.03); C = coat(B, white, hem=.45, rs=(.0680, .0640, .0610, .0600, .0620, .0600)); cuffs(0xF0EEEA, .340, .0540, .0200)
    for z in (.6350, .5850, .5350):
        for s in (1, -1): blob((s * .0300, front(C, s * .03, z) - .002, z), (.0085, .0060, .0085), 0xDAD6D0, .001)
    red = cl(0xC2202E, .35, 60); P(lambda x, y, z: np.hypot(np.hypot(x / 1.08, y - .002) - .0610, (z - .7180 + np.where(y < 0, .20, .02) * (y + .02)) / 1.5) - .0135, red, (-.10, .10, -.11, .10, .67, .77), .002); yk = front(C, 0, .672) - .012
    blob((0, yk - .004, .6800), (.0130, .0110, .0120), red, .002)
    for s in (1, -1): strip([(0, yk - .002, .6780), (s * .0230, yk - .002, .6560), (s * .0300, front(C, s * .03, .628) - .005, .6260)], [.0090, .0190, .0050], .40, red, fwd, k=.001)
    AP = drape(B, .012); stripe = lambda x, y, z: mix(paint(len(x), 0x2B3C78), WHITE, 1.0 * (np.abs((np.arctan2(x, -y) * .150 / .0290) % 1 - .5) < .17))
    P(lambda x, y, z: smax(np.abs(loft(x, y, z, AP)) - .0052, np.maximum(.235 - z, z - .492), .004), stripe, (-.20, .20, -.18, .18, .22, .51), .001); P(lambda x, y, z: np.hypot(np.abs(loft(x, y, z, AP)), z - .4900) - .0095, lambda x, y, z: mix(paint(len(x), 0x2B3C78), WHITE, 1.0 * (np.abs((np.arctan2(x, -y) * .150 / .0145) % 1 - .5) < .17)), (-.21, .21, -.19, .19, .47, .51), .001)
    ya = front(lambda x, y, z: loft(x, y, z, AP), -.05, .49); rod((-.0640, ya, .470), (-.0720, ya - .004, .5330), .0050, 0xB4713C, k=.001); blob((-.0745, ya - .004, .5450), (.0130, .0070, .0170), 0xB4713C, .002)   # a spoon and a whisk
    rod((-.0400, ya - .002, .470), (-.0390, ya - .004, .5220), .0050, 0x8A5A34, k=.001); n = len(PARTS)
    for a_ in (0, 60, 120): c, q = math.cos(math.radians(a_)), math.sin(math.radians(a_)); strip([(-.0390 + s_ * c * .0125, ya - .004 + s_ * q * .0125, z) for s_, z in ((.3, .522), (1, .545), (.7, .563), (0, .570), (-.7, .563), (-1, .545), (-.3, .522))], [.0020] * 7, 1.0, 0xC8CACC, fwd, k=.0005)
    metal(n, .3); ty = front(lambda x, y, z: loft(x, y, z, AP), .118, .46) - .006
    strip([(.1180, ty + .010, .4980), (.1230, ty - .002, .4500), (.1240, ty - .001, .3850)], [.0250, .0270, .0280], .28, lambda x, y, z: mix(paint(len(x), WHITE), 0x8A8A8E, 1.0 * (np.abs(z - .3880) < .0070)), lambda p: (.75, -1, 0), k=.001)
    mitts(0xF0EEEA); check = lambda x, y, z: mix(paint(len(x), 0x7C8FBC), 0x26315C, 1.0 * ((np.floor(leg_a(x, y) * 7) + np.floor(z / .0085)) % 2)); trousers(check); shoes(0x2A282A, sole=0x3A3638); build(room=True)

def countrygirl():   # a cowgirl: brown hat, denim jacket lined with sheepskin, a side ponytail
    H, G = who(0xEFBE9C, 0x5A2418, her=1, seed=7, brow=0x3A1812); combed(H, G, thick=.0125); fringe(H, G)
    for s in (1, -1): G.lock([H.on(s * 70, 24, .002), H.on(s * 76, 4, .005), H.on(s * 78, -14, .004), H.on(s * 74, -26, .001)], [.0120, .0150, .0130, .0050], .55)
    G.lock([H.on(-150, -20, .010), H.on(-112, -26, .022), (-.1080, -.0200, .7300)], [.0260, .0300, .0190], .8, groove=.16, n=3); G.lock([(-.1080, -.0200, .7300), (-.1080, -.0620, .7060), (-.0960, -.1040, .6600), (-.0820, -.1200, .6000), (-.0860, -.1160, .5600)], [.0150, .0290, .0300, .0210, .0050], .8, out=fwd, groove=.18, n=3)
    P(lambda x, y, z: np.hypot(np.hypot(z - .7240 + .4 * (y + .03), x + .1080) - .0170, y + .0300) - .0070, 0x9A6440, bx((-.108, -.03, .724), .034), .001)
    hat = cl(0x6B422C, .4, 45); dent = lambda x, y: .030 * bump(x, 0, .020) * ss(np.abs(y), .11, .03) + .012 * bump(np.abs(x), .062, .02) * ss(-y, 0, .06)
    crown(hat, .905, ((0, .1140, .1100), (.060, .1050, .1020), (.138, .0880, .0940)), dent, .022); brim(hat, .905, .2250, .1720, lambda u, v: .044 * np.abs(u) ** 2.4 - .010 * v * v); band(0xA02430, .926, .1130, ry=.1090, h=.013); lift(0, .95)
    den = cl(0x3A618E, .45, 42); B = body(1.0, .36); C = coat(B, den, hem=.385, flap=.0140); wool = lumpy(0xEFDDB4, 0xC8AE7C, .5, 150); cuffs(0x3A618E, .340, .0540, .0170)
    chk = plaid(0xA8202C, 0x6E121C, 0xC8464A, .030); P(lambda x, y, z: smax(loft(x, y, z, B) - .0060, np.maximum(np.abs(x) - .60 * (z - .600), .600 - z), .004), lambda x, y, z: chk(x, z), (-.09, .09, -.14, -.02, .59, .74), .001); P(lambda x, y, z: np.hypot(np.hypot(x / 1.05, y - .003) - .0580, (z - .7220 + np.where(y < 0, .18, .02) * (y + .03)) / 1.5) - .0130, lambda x, y, z: chk(x, z), (-.10, .10, -.10, .10, .67, .77), .002)
    for s in (1, -1): strip([(s * .0060, front(C, 0, .598) - .004, .5980), (s * .0400, front(C, s * .04, .640) - .006, .6400), (s * .0800, -.0650, .6980), (s * .0840, .0000, .7340), (s * .0540, .0580, .7540), (0, .0760, .7580)], [.0140, .0250, .0290, .0270, .0250, .0250], .48, wool, lambda p: (p[0], p[1], .45 * np.hypot(p[0], p[1])), k=.001)
    P(lambda x, y, z: smax(loft(x, y, z, B) - .0100, np.abs(z - .3980) - .0140, .006), den, (-.18, .18, -.16, .16, .37, .43), .002); buttons(C, (.5700, .5150, .4600, .4000), 0xC29A54, x=.004, r=.0070)
    for s in (1, -1): strip([(s * .0900, front(C, s * .09, .500) - .002, .5000), (s * .0720, front(C, s * .072, .455) - .002, .4550)], [.0060] * 2, .5, cl(dk(0x3A618E)), fwd, k=.001)
    mitts(0xCF9132); trousers(cl(0x2B3F66, .45, 42), bottom=.255); tan = 0x9A5632; tall(tan, .270, .0570, .0640)
    P(lambda x, y, z: smax(np.abs(np.hypot(np.abs(x) - LX - .004, (y - .012) / 1.12) - .0640) - .0060, np.abs(z - .2660 - .018 * bump(leg_a(x, y) + pi / 2, 0, .8) - .018 * bump(np.abs(leg_a(x, y)) - pi / 2, 0, .5)) - .012, .004), cl(tan, .3), (-.17, .17, -.11, .12, .24, .32), .003); build(room=True)

def detective():   # trench coat, fedora, moustache, a pipe and a magnifying glass
    H, G = who(0xEDB692, 0x3A241C, seed=9); short(H, G, thick=.0110, hat=1); tache(G, 1.05, 1.15)
    pip = cl(0x5E3422, .4, 60); rod((.0180, -.1010, .7790), (.0440, -.1330, .7720), .0048, 0x2A1C18, k=.001); P(lambda x, y, z: smax(np.hypot(x - .0510, y + .1420) - .0165 - .10 * (z - .77), np.maximum(np.abs(z - .7760) - .0190, -np.maximum(np.hypot(x - .0510, y + .1420) - .0110, .7860 - z)), .004), pip, bx((.051, -.142, .776), .036), .002)
    fedora(cl(0x7A4C32, .4, 45), 0x2A201E, .1700, .1580, .108); lift(0, .95)
    tan = 0xB48450; c = cl(tan, .38, 42); B = body(1.02, .235, 1.12); P(lambda x, y, z: smax(loft(x, y, z, B) - .0010, np.maximum(np.abs(x) - .55 * (z - .612), .612 - z), .004), lambda x, y, z: mix(paint(len(x), WHITE), 0x4A2A20, 1.0 * (np.abs(x) < .010 + .05 * np.abs(z - .66))), (-.09, .09, -.14, -.02, .60, .74), .001)
    C = coat(B, c, hem=.2450, flap=.0360, folds=.0030); lapels(C, c, z0=.5950, w=.0300, flat=.42); belt(B, .4750, c, None, .0140, .0120); y0 = front(C, 0, .475) - .012
    P(lambda x, y, z: smax(np.abs(np.maximum(np.abs(x) - .0190, np.abs(z - .475) - .0190)) - .0045, np.abs(y - y0) - .0055, .003), cl(0x8A6238), (-.04, .04, y0 - .02, y0 + .02, .44, .51), .001)
    for z in (.5500, .5120, .4200, .3560): buttons(C, (z,), 0x8A6238, x=.0330); buttons(C, (z,), 0x8A6238, x=-.0330)
    strip([(.0260, y0, .4680), (.0420, y0 - .001, .4300), (.0560, y0 + .002, .3850)], [.0120, .0125, .0120], .36, c, fwd, k=.001)
    for s in (1, -1): strip([(s * .0980, -.0560, .4350), (s * .0820, front(C, s * .082, .385) - .002, .3850)], [.0110] * 2, .4, c, lambda p: (p[0], p[1], 0), k=.001); strip([(s * .0600, -.0100, .7280), (s * .1080, -.0060, .7200), (s * .1420, -.0040, .7060)], [.0190, .0190, .0150], .30, c, lambda p: (0, -.2, 1), k=.001); blob((s * .1350, -.006, .7140), (.0065, .0065, .0045), 0x8A6238, .001)
    cuffs(tan, .3400, .0540, .0190)
    n = len(PARTS); hoop((.1360, -.1080, .4900), (.35, -1, 0), .0290, .0048, 0xB9A24E); metal(n, .35); round_((.1360, -.1080, .4900), (.35, -1, 0), .0270, .0016, 0xBFD0D0); rod((.1300, -.1060, .4600), (.1220, -.1060, .4300), .0060, 0x5A3020, k=.001)
    mitts(0x4A2A22); trousers(cl(0x2C2824, .4, 42)); shoes(0x6A3A26, sole=0x3A261E); build(room=True)

def doctor():   # white coat over teal, a head mirror, a stethoscope
    H, G = who(0xEDB48E, 0x3E241E, her=1, seed=11, brow=0x2E1A16); KN = np.array([-.88, .45, -.12]); KN /= np.linalg.norm(KN); KNOT = HC + KN * .1080; combed(H, G, line=(.905, .895, .872, .868, .768), n=26, thick=.0135, knot=HC + np.array([0, .92, .12]) * .11); parted(H, G)
    P(lambda x, y, z: ell(x, y, z, KNOT + KN * .030, (.0420, .0420, .0400)) - .0020 * np.sin(np.arctan2(z - KNOT[2], x - KNOT[0]) * 5 + 60 * (y - .1)), cl(0x3E241E, .4, 60), bx(KNOT + KN * .03, .055), .004)
    rx, ry = fit(.910); P(lambda x, y, z: smax(np.abs(cyl(x, y - .004, rx, ry)) - .0050, np.abs(z - .9080 + .06 * y) - .0110, .004), 0x1E1C20, (-.14, .14, -.14, .14, .88, .94), .001); n = len(PARTS); c = (0, -ry - .008, .9240)
    round_(c, (0, -1, .15), .0330, .0050, 0xB8BABF); hoop((0, -ry - .013, .9250), (0, -1, .15), .0315, .0040, 0x9A9CA2); round_((0, -ry - .015, .9255), (0, -1, .15), .0085, .0040, 0x5A5C62); metal(n, .28); lift(0, .98)
    B = body(1.0, .260, 1.10); shirt(cl(0x2C8C80, .35, 50)); white = cl(0xEFEDEA, .2, 40); C = open_coat(B, white, [(.20, .0360), (.40, .0290), (.60, .0270), (.68, .0330), (.74, .0400)], hem=.2650); cuffs(0xEFEDEA, .3400, .0540, .0170); lapels(C, white, z0=.600, w=.0220, x0=.0330)
    P(lambda x, y, z: smax(loft(x, y, z, [(.68, .0640, .0610, .006), (.735, .0520, .0510, .006)]), np.maximum(.66 - z, z - .728), .004), cl(0x2C8C80), (-.09, .09, -.08, .09, .65, .74), .002)
    blk = 0x1C1C20; tube = [(-.0620, front(C, -.062, .555) - .010, .5550), (-.0680, front(C, -.068, .600) - .009, .6000), (-.0620, front(C, -.062, .650) - .009, .6500), (-.0660, -.0560, .7080), (-.0600, .0100, .7450), (0, .0600, .7620), (.0600, .0100, .7450), (.0660, -.0560, .7080), (.0600, front(C, .060, .650) - .010, .6480)]
    strip(tube, [.0065] * 9, 1.0, blk, lambda p: (p[0], p[1], .5), k=.001); n = len(PARTS); round_((.0600, front(C, .06, .63) - .012, .6320), (0, -1, .1), .0165, .0060, 0xB4B8BE)
    for s in (1, -1): strip([(-.0620, front(C, -.062, .555) - .010, .5580), (-.0620 + s * .0190, front(C, -.062, .53) - .010, .5350), (-.0620 + s * .0160, front(C, -.062, .50) - .010, .5050)], [.0036] * 3, 1.0, 0xB4B8BE, fwd, k=.001); 
    metal(n, .3)
    for s in (1, -1): blob((-.0620 + s * .0150, front(C, -.062, .50) - .010, .5000), (.0055, .0055, .0055), blk, .001)
    pouch(C, .0660, .5560, .0270, .0230, white); yb = front(C, .066, .55) - .0140; P(lambda x, y, z: smax(np.maximum(np.abs(x - .0660) - .0210, np.abs(z - .5530) - .0120), np.abs(y - yb - .25 * (x - .066)) - .0030, .002), lambda x, y, z: mix(mix(paint(len(x), 0xE2E0DA), 0xC02A2A, 1.0 * (np.minimum(np.maximum(np.abs(x - .056) - .0060, np.abs(z - .553) - .0020), np.maximum(np.abs(x - .056) - .0020, np.abs(z - .553) - .0060)) < 0)), 0x4A4A4E, 1.0 * (x > .067) * (x < .082) * ((np.abs(z - .557) < .0016) | (np.abs(z - .550) < .0016))), (.03, .10, yb - .03, yb + .03, .53, .58), .0005)
    for x in (.0580, .0720): rod((x, yb + .003, .5700), (x, yb + .002, .5960), .0038, 0x55585E, k=.001)
    mitts(0xEFEDEA); trousers(cl(0x5E5E64, .4, 42), bottom=.190); tall(0x8A4E30, .200, .0570, .0590); build()

def elf():   # Santa's elf
    H, G = who(0xF0BE98, 0x3E241E, seed=13, brow=0x2E1814, nose=(.0130, .0230, .0130), mouth=(.7760, .0260, 16)); short(H, G, thick=.0105, hat=1); fringe(H, G, 4, -1); skin = cl(0xF0BE98, .0)
    for s in (1, -1): strip([(s * .1050, .0040, .8300), (s * .1450, .0100, .8480), (s * .1850, .0180, .8740)], [.0260, .0230, .0050], .42, lambda x, y, z: mix(paint(len(x), 0xF0BE98), 0xDE8868, .5 * bump(np.abs(x), .142, .02) * (y < .008)), fwd, k=.010)
    gr = 0x2C7A34; nightcap(cl(gr, .38, 45), [(.0300, .0100, .9600), (.0850, .0120, .9950), (.1400, .0060, .9700), (.1620, -.0020, .8900), (.1580, -.0060, .8250)]); furband(.9000, .0230); n = len(PARTS); blob((.1580, -.0060, .8000), (.0150, .0150, .0180), GOLD, .002); metal(n, .35); lift(0, .97)
    B = body(1.0, .30, 1.16); c = cl(gr, .38, 45); zig = lambda x, y, m, q: q * np.abs(((np.arctan2(x, -y) / (2 * pi) * m) % 1) - .5) * 2
    P(lambda x, y, z: smax(np.abs(loft(x, y, z, B) + .012) - .0050, np.maximum(.2780 + zig(x, y, 11, .046) - z, z - .44), .004), cl(0xB02430), (-.21, .21, -.18, .18, .26, .46), .001)
    C = coat(B, c, hem=.300, out=.004, end=.215); d0, c0, b0, k0 = PARTS.pop(); P(lambda x, y, z: smax(np.where(z < .44, np.abs(d0(x, y, z) + .006) - .0060, d0(x, y, z)), .3080 + zig(-x, -y, 11, .046) - z, .004), c0, (-.40, .40, -.20, .20, .29, .76), k0)
    P(lambda x, y, z: np.maximum(arm(x, y, z, [.20, .29, .345], [.0530, .0510, .0500], .345), .19 - np.abs(x)), c, (-.36, .36, -.08, .08, .58, .74), .002)
    P(lambda x, y, z: smax(np.abs(np.hypot(y - .002, z - AZ) - .0600 - .10 * (np.abs(x) - .20)) - .0050, np.maximum(.185 - np.abs(x), np.abs(x) - .2180 - .018 * np.abs(np.sin(ang(y, z) * 3.5))), .004), c, (-.25, .25, -.09, .09, .57, .75), .002)
    belt(B, .4800, cl(0x5A3826), GOLD, .0170, .0110, .0230)
    for i in range(13): t = (i + .5) / 13 * 2 * pi; q, w_ = math.sin(t), -math.cos(t); strip([(q * .062, w_ * .058 + .004, .7360), (q * .098, w_ * .092 + .002, .7120), (q * .112, w_ * .108, .6720)], [.0190, .0270, .0070], .40, fur(), lambda p: (p[0], p[1], .8), groove=.2, n=3, k=.002)
    mitts(0xC02430); P(lambda x, y, z: smax(np.abs(np.hypot(y - .002, z - AZ) - .0480 - .16 * (.3500 - np.abs(x))) - .0050, np.maximum(.3080 + .020 * np.abs(np.sin(ang(y, z) * 3)) - np.abs(x), np.abs(x) - .372), .004), cl(0xC02430), (-.39, .39, -.09, .09, .57, .76), .003)
    st = lambda x, y, z: mix(paint(len(x), WHITE), 0xB8242E, 1.0 * ((z / .0360) % 1 < .5)); tights(st, 1.06); g2 = cl(gr, .4, 45); boots(g2, g2, dk(gr))
    for s in (1, -1): strip([(s * .0950, -.1080, .0380), (s * .1050, -.1560, .0450), (s * .1080, -.1720, .0780), (s * .1060, -.1500, .0980)], [.0380, .0260, .0170, .0080], .9, g2, lambda p: (1, 0, 0), k=.014); n = len(PARTS); blob((s * .1060, -.1480, .1000), (.0120, .0120, .0120), GOLD, .001); metal(n, .35)
    P(lambda x, y, z: smax(np.abs(np.hypot(np.abs(x) - LX - .006, (y - .013) / 1.12) - .0560 - .25 * (z - .150)) - .0050, np.maximum(.118 - z, z - .1700 - .014 * np.abs(np.sin(leg_a(x, y) * 3))), .004), g2, (-.17, .17, -.11, .12, .10, .20), .003); build(room=True)

def farmer():   # dungarees over a checked shirt, a cream hat, a side plait
    H, G = who(0xEFBF9C, 0x8A5232, her=1, seed=15, mouth=(.7770, .0250, 15)); combed(H, G, thick=.0125); fringe(H, G); burns(H, G, -14)
    plait(G, [(.0880, .0300, .7560), (.1020, -.0250, .7340), (.0960, -.0820, .6960), (.0860, -.1180, .6420), (.0800, -.1260, .5900)], 0x3E7A44); beanie(cl(0xEBDDB2, .3, 60), cl(0xEBDDB2, .45, 60), top=.0980, h=.0250)
    w0 = H.on(-84, 14, .012); L = [w0, w0 + (-.030, -.004, -.006), w0 + (-.050, -.004, -.050)]; strip(L, [.0028] * 3, 1.0, 0xC79A48, fwd, k=.001)   # an ear of wheat behind hers
    for i in range(6):
        p = curve(L, 6)[3 + i] if 3 + i < 13 else L[-1]
        for s in (1, -1): rod(p, p + (s * .0100, -.003, .0060 - .012), .0052, 0xD9AE58, .0020, k=.001)
    lift(0, .95); chk = on_cloth(plaid(0xAC2A34, 0x701A24, 0xC45058)); B = torso(.98); C = coat(B, chk, hem=.40, rs=(.0660, .0620, .0590, .0580, .0600, .0580)); cuffs(0x8E2430, .3400, .0530, .0170); lapels(C, cl(0xAC2A34), z0=.672, w=.0190)
    yk = front(C, 0, .665) - .008; blob((0, yk - .003, .6680), (.0110, .0090, .0100), cl(0x9A1E2A), .001)
    for s in (1, -1): strip([(0, yk, .6660), (s * .0170, yk, .6420), (s * .0150, yk + .002, .6180)], [.0070, .0130, .0050], .4, cl(0x9A1E2A), fwd, k=.001)
    den = cl(0x3A5680, .45, 42); D = [(z, a + .008, b + .008, c) for z, a, b, c in B]
    P(lambda x, y, z: smax(smax(loft(x, y, z, D), np.where(z > .500, np.abs(x) - np.interp(z, [.50, .54, .63], [.150, .080, .066]), -.05), .006), np.maximum(.385 - z, z - np.where(y < 0, .628, .655)), .006), den, (-.17, .17, -.15, .15, .37, .67), .001)
    pouch(lambda x, y, z: loft(x, y, z, D), 0, .5750, .0340, .0280, den)
    for s in (1, -1): strip([(s * .0560, front(C, s * .056, .625) - .012, .6200), (s * .0600, -.0700, .6980), (s * .0620, -.0200, .7400), (s * .0580, .0350, .7480), (s * .0480, behind(C, s * .048, .650) + .008, .6480)], [.0110] * 5, .38, den, lambda p: (p[0] * .4, p[1], .5 * (p[2] > .7)), k=.001); n = len(PARTS); blob((s * .0560, front(C, s * .056, .62) - .0190, .6200), (.0095, .0050, .0095), GOLD, .001); metal(n, .35)
    mitts(0x6E4530); trousers(den, w=1.04, rs=(.0600, .0590, .0570, .0580, .0600), bottom=.215); P(lambda x, y, z: np.hypot(np.hypot(np.abs(x) - LX, (y - .010) / 1.17) - .0590, (z - .2280) / 1.9) - .0105, cl(0x7F97BC), (-.17, .17, -.11, .12, .19, .27), .002); tall(0x35603C, .215, .0540, .0560); build(room=True)

def fisherman():   # yellow oilskins and a sou'wester, a pipe, a wicker creel
    H, G = who(0xE8AE8C, 0x9A9DA4, seed=17, nose=(.0200, .0230, .0170), brow=0x7E828A); combed(H, G, thick=.0100); beard(H, G, chin=(.0620, .0480, .0420), cz=.7440, full=.0030, tache=1.25, gap=1.15); tache(G, 1.15, 1.15); burns(H, G, -20)
    rod((.0180, -.1040, .7790), (.0460, -.1380, .7700), .0050, 0x2A1C18, k=.001); P(lambda x, y, z: smax(np.hypot(x - .0520, y + .1470) - .0170, np.maximum(np.abs(z - .7740) - .0190, -np.maximum(np.hypot(x - .0520, y + .1470) - .0115, .7840 - z)), .004), cl(0x6A3A24), bx((.052, -.147, .774), .036), .002)
    Y = 0xE0A81E; c = cl(Y, .32, 45); P(lambda x, y, z: smax(ell(x, y - .008, z, (0, 0, .900), (.1200, .1200, .1020)) + .0030 * bump(x, 0, .0024), .890 - z, .006), c, (-.14, .14, -.14, .15, .88, 1.02), .004)
    P(lambda x, y, z: smax(np.abs(np.hypot(x / 1.02, (y - .008) / 1.02) - .1160 - (.9080 - z) * np.interp(y, [-.1, .1], [.95, .60])) - .0055, np.maximum(z - .9100, np.interp(y, [-.12, 0, .12], [.8720, .8420, .7900]) - z), .005), c, (-.22, .22, -.20, .24, .77, .92), .004)
    for s in (1, -1): strip([(s * .1080, -.0100, .8300), (s * .1000, -.0350, .7800), (s * .0560, -.0850, .7260), (0, -.1080, .7080)], [.0065] * 4, .5, c, lambda p: (p[0], p[1], -.2), k=.001)
    lift(0, .95); B = body(1.06, .30, 1.06); shirt(cl(CREAM, .3, 60), 1.06); C = coat(B, c, hem=.3250, flap=.0150, rs=(.0690, .0650, .0620, .0610, .0640, .0620)); cuffs(Y, .3400, .0560, .0180); lapels(C, c, z0=.6350, w=.0260)
    P(lambda x, y, z: smax(loft(x, y, z, B) - .0030, np.maximum(np.abs(x) - .55 * (z - .640), .640 - z), .004), lambda x, y, z: mix(paint(len(x), CREAM), dk(CREAM), .5 * (np.sin(x * 700) > .3)), (-.08, .08, -.14, -.02, .63, .74), .001); toggles(C, (.5650, .4900, .4150))
    for s in (1, -1): strip([(s * .0600, front(C, s * .06, .435) - .002, .4350), (s * .1050, front(C, s * .105, .425) - .002, .4250)], [.0110] * 2, .4, c, fwd, k=.001)
    lea = cl(0x8A5236); n0 = len(PARTS); strap(C, -1, .500, lea, .0085, .1150); cx, cy, cz = .1300, front(C, .115, .46) - .0330, .4350
    weave = lambda x, y, z: .0028 * np.sin(z * 520) * np.sign(np.sin(np.arctan2(x - cx, y - cy) * 14))
    P(lambda x, y, z: smax(cyl(x - cx, y - cy, .0560 + .12 * (z - cz), .0360 + .10 * (z - cz)) - weave(x, y, z), np.abs(z - cz) - .0370, .012), cl(0xB47848, .55, 90), (cx - .08, cx + .08, cy - .06, cy + .06, cz - .05, cz + .05), .002)
    P(lambda x, y, z: smax(cyl(x - cx, y - cy, .0640, .0440) - .5 * weave(x, y, z), np.abs(z - cz - .0420) - .0075, .006), cl(0xA06A3E, .55, 90), (cx - .08, cx + .08, cy - .06, cy + .06, cz + .02, cz + .06), .001)
    strip([(cx - .012, cy + .004, cz + .046), (cx + .020, cy, cz + .068), (cx + .040, cy - .002, cz + .098)], [.0130, .0110, .0130], .4, 0x9AAEB4, fwd, k=.002)   # a tail sticking out
    w_ = PARTS[n0:]; del PARTS[n0:]
    mitts(Y); trousers(cl(0x23301F, .4, 42), bottom=.270); tall(0x274430, .285, .0600, .0660, roll=0x274430); PARTS.extend(w_); build(worn=len(PARTS) - len(w_), room=True)

def gentleman():   # a long camel coat hanging open, a tartan scarf, grey hair to the collar and a moustache curled at the tips
    H, G = who(0xEDB996, 0x9A9CA2, seed=19, nose=(.0185, .0210, .0155), brow=0x74767E); long_(H, G, .728, 1.03); tache(G, 1.25, 1.25, curl=1); burns(H, G)
    fedora(cl(0x34363C, .4, 45), 0x1C1C20, .1930, .1780, .108); lift(0, .95); tan = 0xAC7440; c = cl(tan, .40, 42); B = body(1.03, .235, 1.10); shirt(cl(0x4A3A34), 1.03)
    C = open_coat(B, c, [(.20, .0460), (.40, .0300), (.55, .0240), (.68, .0360), (.74, .0400)], hem=.2500); cuffs(tan, .3400, .0540, .0190); lapels(C, c, z0=.590, w=.0300, x0=.0300)
    tart = plaid(0xA02A32, 0x4A2024, 0x3E8A4C, .026); tc = lambda x, y, z: tart(np.where(np.hypot(x, y) < .095, np.arctan2(x, -y) * .08, x), z); scarf(tc, fold=.0225)
    for x0, z1 in ((-.0180, .5000), (.0230, .4750)): scarf_tail(C, x0, tc, z1=z1, w=.0230, sway=.002, rib=0, fringe=0xA02A32)
    mitts(0x7A4228, 1); trousers(cl(0x62605E, .4, 42), bottom=.200); tall(0x74382A, .215, .0560, .0580); build(room=True)

def girl():   # a green duffle coat with its hood up, long black hair, a cream scarf
    H, G = who(0xF0C4A2, 0x26222A, her=1, seed=21, ears=False); combed(H, G, thick=.0110); parted(H, G); gr = 0x2A5636; c = cl(gr, .40, 45)
    for s in (1, -1): G.lock([H.on(s * 62, 30, .004), H.on(s * 74, 6, .008), H.on(s * 74, -18, .008), (s * .0960, -.0700, .7000), (s * .1000, -.1080, .6300), (s * .0900, -.1130, .5700)], [.0150, .0210, .0210, .0220, .0200, .0050], .55, out=lambda p, s=s: (s * .7, -1, .1), groove=.16, n=3)
    def hood_(x, y, z):
        e = smin(ell(x, y, z, (0, .0220, .8600), (.1420, .1330, .1330)), ell(x, y, z, (0, .0450, .7650), (.1330, .1080, .1080)), .06)
        face = np.maximum(np.hypot(x / .1080, (z - .8300) / .1290) - 1, 0) * .1
        return smax(np.maximum(e, -(e + .0110)), -(np.where(y < .030, np.hypot(np.maximum(np.abs(x) - .02, 0) / 1.0, np.maximum(np.abs(z - .815) - .035, 0)) * 1.0 - .0920, .05)), .012)
    P(hood_, c, (-.17, .17, -.15, .18, .66, 1.02), .003); lift(0, .95)
    B = body(.98, .30, 1.06); C = coat(B, c, hem=.3300, flap=.0170, rs=(.0660, .0620, .0590, .0580, .0610, .0590)); cuffs(gr, .3400, .0540, .0165); toggles(C, (.6150, .5300, .4450), 0x6A3E28)
    for s in (1, -1): pouch(C, s * .0880, .4150, .0330, .0330, c)
    cream = cl(0xEFE2BE, .35, 60); scarf(cream, fold=.0240); scarf_tail(C, .0420, lambda x, y, z: cream(x, y, z), z1=.5300, w=.0270, sway=.010)
    mitts(0x9A6236, 1); trousers(cl(0x3C2A24, .4, 42), rs=(.0500, .0500, .0500, .0530, .0560), w=.9, bottom=.250); tall(0xB07A38, .265, .0560, .0590); build(room=True)

def hardhat():   # high-visibility puffer, yellow helmet, knee pads
    H, G = who(0xF0BE98, 0x3E2A22, her=1, seed=23, bw=.0068); long_(H, G, .745, 1.02); fringe(H, G); yel = cl(0xE6CB22, .22, 45)
    for i, a_ in enumerate((100, 128, 156, 180, 204, 232, 260)): G.lock([H.on(a_, -10, .012), H.on(a_, -30, .022), H.on(a_, -42, .052 + .010 * (i % 2))], [.0290, .0260, .0070], .6, groove=.16, n=3)
    dome(yel, .9020, .1220, .0980); P(lambda x, y, z: smax(ell(x, y - .004, z, (0, 0, .902), (.1290, .1270, .1060)), smax(np.abs(np.abs(x) - .0) - .0170, .915 - z, .006), .006), yel, (-.04, .04, -.14, .14, .90, 1.02), .006)
    brim(yel, .9000, .1310, .1310, lambda u, v: -.004 * v * v, .0050); P(lambda x, y, z: smax(cyl(x, y + .030, .1000, .1230), np.abs(z - .8960 - .15 * (y + .1)) - .0050, .006), yel, (-.12, .12, -.17, -.05, .86, .92), .006); lift(0, .95)
    O = 0xE0661E; c = cl(O, .34, 45); B = body(1.03, .37); C0 = coat(B, c, hem=.390); PARTS.pop(); q = lambda x, y, z: ss(np.abs(x), .115, .145)
    C = lambda x, y, z: C0(x, y, z) - .0100 * (np.sqrt(np.abs(np.sin((z - .390) / .0620 * pi))) * (1 - q(x, y, z)) + np.sqrt(np.abs(np.sin((np.abs(x) - .130) / .0560 * pi))) * q(x, y, z)) * ss(.735 - z, 0, .03) + .0050
    P(C, c, (-.36, .36, -.20, .20, .36, .77), .002); lapels(C, c, z0=.690, w=.0200); strip([(0, front(C, 0, z) - .002, z) for z in (.400, .48, .56, .64, .685)], [.0140] * 5, .35, c, fwd, k=.001); cuffs(O, .3400, .0530, .0180)
    n = len(PARTS); sil = 0xB4B8BC; edge = 0x3A3C40; tone = lambda x, y, z: mix(paint(len(x), sil), edge, .8 * ss(noise(x, y, z, 22), .1, .5))
    P(lambda x, y, z: smax(loft(x, y, z, B) - .0125, np.abs(z - .5250) - .0150, .004), tone, (-.18, .18, -.16, .16, .50, .55), .001)
    for s in (1, -1): strip([(s * .0640, front(C, s * .064, .530) - .001, .5300), (s * .0660, front(C, s * .066, .600) - .001, .6000), (s * .0760, -.0620, .7060), (s * .0780, .0050, .7340), (s * .0720, .0640, .7060), (s * .0640, behind(C, s * .064, .6) + .001, .6000), (s * .0600, behind(C, s * .06, .53) + .001, .5300)], [.0150] * 7, .30, tone, out_, k=.001)
    ring(.2200, .0590, .0080, tone, long=2.0, rib=0, amp=0); metal(n, .42)
    mitts(0x7A4E34); T = trousers(cl(0x2B2F58, .42, 42), w=1.02)
    for s in (1, -1): P(lambda x, y, z, s=s: ell(x, y, z, (s * LX, -.0560, .2500), (.0360, .0200, .0420)), cl(0x343A6C), (s * LX - .05, s * LX + .05, -.09, -.02, .19, .31), .006)
    shoes(0x8A5432, lace=0x5E3822); build(room=True)

def lamphat(col):   # a miner's hard hat, its brass lamp on the front
    c = cl(col, .30, 45); dome(c, .9020, .1220, .0980); P(lambda x, y, z: smax(ell(x, y - .004, z, (0, 0, .902), (.1290, .1270, .1060)), smax(np.abs(x) - .0170, .915 - z, .006), .006), c, (-.04, .04, -.14, .14, .90, 1.02), .006)
    brim(c, .9000, .1370, .1420, lambda u, v: -.004 * v * v, .0060); n = len(PARTS); q = np.array([0, -.1230, .9450]); f = np.array([0, -1., .10]); f /= np.linalg.norm(f)
    round_(q, f, .0290, .0170, GOLD); hoop(q + f * .0180, f, .0270, .0056, GOLD); metal(n, .35); round_(q + f * .0170, f, .0220, .0030, 0xFFF0B8); lift(0, .95)

def minerold():   # white-bearded, a red shirt under worn dungarees, a kerchief
    H, G = who(0xE8AC8A, 0xE2E0DA, seed=61, nose=(.0200, .0225, .0170), brow=0xE8E6E0, bw=.0095); short(H, G, thick=.0105, hat=1); beard(H, G, chin=(.0660, .0500, .0480), cz=.7400, full=.0050, tache=1.3, gap=1.2); burns(H, G, -20); lamphat(0x9A5A32)
    red = cl(0xA8322E, .42, 60); B = torso(1.06); C = coat(B, red, hem=.40, rs=(.0680, .0640, .0610, .0600, .0620, .0600)); cuffs(0xA8322E, .3400, .0540, .0160); P(lambda x, y, z: np.hypot(np.hypot(x / 1.05, y - .003) - .0600, (z - .7000 + np.where(y < 0, .18, .02) * (y + .03)) / 1.4) - .0145, cl(0x3C5A84, .4, 60), (-.10, .10, -.10, .10, .65, .74), .002)
    den = cl(0x4A4438, .5, 42); D = [(z, a + .008, b + .008, c) for z, a, b, c in B]
    P(lambda x, y, z: smax(smax(loft(x, y, z, D), np.where(z > .500, np.abs(x) - np.interp(z, [.50, .54, .63], [.150, .080, .066]), -.05), .006), np.maximum(.385 - z, z - np.where(y < 0, .628, .655)), .006), den, (-.18, .18, -.16, .16, .37, .67), .001); pouch(lambda x, y, z: loft(x, y, z, D), 0, .5650, .0360, .0290, den)
    for s in (1, -1): strip([(s * .0560, front(C, s * .056, .625) - .012, .6200), (s * .0600, -.0720, .6980), (s * .0620, -.0200, .7400), (s * .0580, .0350, .7480), (s * .0480, behind(C, s * .048, .650) + .008, .6480)], [.0120] * 5, .38, den, lambda p: (p[0] * .4, p[1], .5 * (p[2] > .7)), k=.001); n = len(PARTS); blob((s * .0560, front(C, s * .056, .62) - .0190, .6200), (.0100, .0050, .0100), GOLD, .001); metal(n, .35)
    mitts(0x8A6238); trousers(den, w=1.06, rs=(.0610, .0600, .0580, .0580, .0600)); shoes(0x5E3E2C, lace=0x2E1E18); build(room=True)

def minergirl():   # a teal canvas jacket, a yellow helmet and a black plait
    H, G = who(0xB87C54, 0x241A1C, her=1, seed=67); combed(H, G, thick=.0120); fringe(H, G); burns(H, G, -14); plait(G, [(-.0900, .0280, .7560), (-.1040, -.0270, .7340), (-.0980, -.0840, .6960), (-.0880, -.1200, .6350), (-.0800, -.1270, .5750)], 0xE0A030, .0215); lamphat(0xDFA828)
    T_ = 0x2F6E70; c = cl(T_, .42, 42); B = body(1.02, .37); C = coat(B, c, hem=.390, flap=.0130, rs=(.0670, .0630, .0600, .0590, .0610, .0590)); lapels(C, cl(0xE8D4A4, .5, 140), z0=.655, w=.0230); buttons(C, (.5900, .5250, .4600), GOLD, x=.004, r=.0080); cuffs(0xE8D4A4, .3400, .0540, .0150, furry=1)
    P(lambda x, y, z: smax(loft(x, y, z, B) - .0060, np.maximum(np.abs(x) - .60 * (z - .650), .650 - z), .004), cl(0xC8563A), (-.09, .09, -.14, -.02, .64, .74), .001)
    for s in (1, -1): pouch(C, s * .0820, .4650, .0300, .0280, c)
    mitts(0x8E5A34); trousers(cl(0x4C4038, .45, 42)); boots(cl(0x6A4230, .45, 40), cl(0x3A281E), 0x3A2018, lace=0xE0A030); build(room=True)

def mineryard():   # the yard hand: a tweed cap, a leather waistcoat over rolled cream sleeves, a dark moustache
    H, G = who(0x8A5636, 0x1E1614, seed=71, nose=(.0190, .0205, .0165)); short(H, G, thick=.0100, hat=1); tache(G, 1.1, 1.25)
    tw = lambda x, y, z: mix(cl(0x59606A, .5, 90)(x, y, z), 0x7E8894, .4 * (np.sin(x * 420 + z * 300) > .5)); P(lambda x, y, z: smax(ell(x, y + .010, z, (0, 0, .9080), (.1240, .1330, .0600)) - .0016 * np.sin(np.arctan2(x, y) * 34), .8950 - z, .010), tw, (-.15, .15, -.17, .15, .88, .99), .004)
    P(lambda x, y, z: smax(cyl(x, y + .040, .0900, .1180), np.abs(z - .8980 - .28 * (y + .10)) - .0070, .006), tw, (-.12, .12, -.18, -.06, .85, .92), .006); lift(0, .95)
    cr = cl(0xDCCBA2, .4, 55); B = torso(1.05); C = coat(B, cr, hem=.40, rs=(.0680, .0650, .0630, .0620, .0650, .0620)); cuffs(0xDCCBA2, .3400, .0550, .0170); lea = cl(0x74452C, .5, 45); D = [(z, a + .009, b + .009, c_) for z, a, b, c_ in B]
    P(lambda x, y, z: smax(smax(loft(x, y, z, D), np.abs(x) - np.interp(z, [.40, .56, .62, .72], [.200, .128, .108, .100]), .006), np.maximum(np.maximum(.400 - z, z - .738), np.where(y < 0, np.interp(z, [.40, .56, .74], [-.050, .004, .062]) - np.abs(x), -.05)), .006), lea, (-.18, .18, -.16, .16, .38, .76), .001); furcollar(cl(0xC9A878, .5, 150), r=.0660, w=.0190, z0=.7050)
    belt(B, .4150, cl(0x3A2820), GOLD); mitts(0xB88444); trousers(cl(0x39424E, .45, 42), bottom=.235); tall(0x4A3226, .260, .0580, .0640); build(room=True)

def liftkeeper():   # Sverre Lund, who ran the ski lift and does again: the hill's old blue jacket with its cream band, a rust-brown cap, a grizzled beard (never red with white: he is no Santa)
    H, G = who(0xE3A988, 0x7E746B, seed=83, nose=(.0190, .0215, .0160), brow=0x5E554E); short(H, G, thick=.0100, hat=1); burns(H, G, -16); beard(H, G, mz=.7780, chin=(.0600, .0460, .0400), cz=.7470, full=.0020, tache=1.3, n=14, gap=1.10)
    CR = 0xE6D8B8; beanie(cl(0x9A5630, .42, 60), cl(0x7E4426, .45, 60), top=.0950, h=.0240)
    blue = cl(0x2F5870, .42, 45); cream = cl(CR, .35, 45); wool = lambda x, y, z: (lambda t, u: blue(x, y, z) * (1 - t - u) + cream(x, y, z) * t + paint(len(x), 0xC08A34) * u)(*[v[:, None] for v in ((np.abs(z - .5950) < .0170) * (np.abs(x) < .118) * 1.0, (np.abs(np.abs(z - .5950) - .0205) < .0035) * (np.abs(x) < .118) * 1.0)])
    B = body(1.06, .24, 1.06); C = coat(B, wool, hem=.3450, flap=.0150, rs=(.0690, .0660, .0630, .0620, .0650, .0630)); cuffs(0x264A60, .3400, .0580, .0150); buttons(C, (.5450, .4750, .4050), 0x5A3A1E, x=.006, r=.0095)
    for s in (1, -1): pouch(C, s * .0880, .4300, .0330, .0330, blue)
    mus = cl(0xA8683A, .40, 60); scarf(mus, tail=False, fold=.0220); scarf_tail(C, -.0420, mus, z1=.5050, w=.0230, sway=.004)
    mitts(0x8A5A34); trousers(cl(0x3A3F48, .45, 42), bottom=.235); tall(0x4A3226, .260, .0580, .0640); build(room=True)

def petkeeper():   # Poppy Marsh, who feeds and brushes the pet shop's animals (scripts/pet_shop.gd): a teal jumper, a mustard apron with a paw on its bib, copper hair in a bun
    H, G = who(0xF0BE9C, 0xA8502A, her=1, seed=91, brow=0x7E3A20); KN = np.array([0, .42, .91]); K = HC + KN * .1060; updo(H, G, K); parted(H, G); bun(G, K, KN, 1.10, tie=cl(0x2F7A78))
    T_ = 0x2F7A78; c = cl(T_, .40, 55); B = body(1.0, .37); C = jumper(B, c, cl(dk(T_, .8), .4, 60), rs=(.0650, .0620, .0590, .0570, .0570, .0550))
    M, CR = 0xD79A36, 0xF6EBD2; paw = lambda x, z: np.min([np.hypot(x / 1.15, z - .5600) - .0165] + [np.hypot((x - a) / .82, z - b) - .0078 for a, b in ((-.0230, .5780), (-.0085, .5895), (.0085, .5895), (.0230, .5780))], 0)
    m = cl(M, .38, 45); AP = apron(drape(B), lambda x, y, z: mix(m(x, y, z), CR, ss(-paw(x, z), -.0008, .0008) * (y < 0)), cl(0x8E5A24, .4, 60), hem=.2700, half=.1080, bib=.0680, top=.6350)
    pouch(AP, .0560, .3950, .0330, .0300, m); blob((.0480, front(AP, .048, .44) - .010, .4420), (.0100, .0070, .0200), 0xE8813A, .003); blob((.0640, front(AP, .064, .44) - .010, .4400), (.0090, .0065, .0160), 0xE8E0CC, .003)
    mitts(0xF0BE9C); trousers(cl(0x44566E, .45, 42)); boots(cl(0x7A4A30, .45, 40), cl(0x3A281E), 0x3A2018, lace=0xF6EBD2); build(room=True)

def musher():   # Solveig Dahl, who runs the husky kennel (scripts/kennel.gd): a red anorak with a pale fur ruff, a blue wool hat, two silver-blonde plaits
    H, G = who(0xE8AE8C, 0xDCC9A0, her=1, seed=97, brow=0xB09A70); updo(H, G, HC + np.array([0, .62, .30]) * .1060); parted(H, G); burns(H, G, -14)
    for s in (1, -1): plait(G, [(s * .0940, .0100, .7700), (s * .1080, -.0420, .7420), (s * .0980, -.0900, .6960), (s * .0860, -.1200, .6350), (s * .0780, -.1290, .5700)], 0x3F78B5, .0205)
    beanie(cl(0x2F5E8C, .42, 60), cl(0xF1E6CE, .45, 60), top=.0980, h=.0250); pompom((0, .0080, 1.0020), .0290, fur()); lift(0, .97)
    R_ = 0xB5382E; c = cl(R_, .42, 42); B = body(1.03, .33); C = coat(B, c, hem=.3500, flap=.0130, rs=(.0690, .0660, .0630, .0620, .0640, .0620)); cuffs(0xEADFC8, .3400, .0560, .0170, furry=1)
    furcollar(cl(0xEADFC8, .5, 150), r=.0760, w=.0290, z0=.7230, lean=.12); toggles(C, (.6050, .5350, .4650), 0xC99A5C)
    for s in (1, -1): pouch(C, s * .0820, .4450, .0310, .0300, c)
    mitts(0x8A5E36); trousers(cl(0x38424E, .45, 42), bottom=.235); tall(0x7A5434, .260, .0590, .0650); build(room=True)

def gemtrader():   # a plum velvet coat and a cream scarf, silver hair swept into a bun, a jeweller's loupe on its cord, a great green brooch
    H, G = who(0xF0C4A4, 0xD4D2D6, her=1, seed=73, brow=0x9A989E); KN = np.array([0, .60, .80]); K = HC + KN * .1060; updo(H, G, K); parted(H, G); bun(G, K, KN, 1.15, tie=cl(0x2E9A78)); glasses(H, 0xB98A34)
    V = 0x5C2F62; c = cl(V, .42, 45); B = body(1.0, .24, 1.08); C = coat(B, c, hem=.2700, flap=.0140, rs=(.0660, .0630, .0620, .0640, .0690, .0690)); cuffs(0xD8B45A, .3400, .0590, .0100); lapels(C, cl(dk(V, .75)), z0=.6000, w=.0270); buttons(C, (.5450, .4750, .4050), GOLD, x=.006, r=.0095)
    scarf(cl(0xEADFC4, .35, 60), tail=False, fold=.0190); n = len(PARTS); y = front(C, .060, .610) - .014; blob((.0600, y, .6100), (.0200, .0080, .0240), GOLD, .001); blob((.0600, y - .006, .6100), (.0140, .0080, .0180), 0x2FA878, .001); metal(n, .28)
    lx, lz = -.0330, .5250; y = front(C, lx, lz) - .012; strip([(-.0560, front(C, -.056, .67) - .010, .6700), (-.0480, front(C, -.048, .60) - .008, .6000), (lx, y, lz + .020)], [.0035] * 3, 1.0, 0x2E2220, fwd, k=.001); n = len(PARTS); round_((lx, y, lz), (0, -1, 0), .0170, .0120, 0x2A2628); hoop((lx, y - .010, lz), (0, -1, 0), .0165, .0045, GOLD); metal(n, .35)
    mitts(0x2E7A66); tights(cl(0x3A3044, .3, 60), 1.06); tall(0x3E2A2A, .235, .0550, .0580); build(room=True)

def hiker():   # an old man of the hills: tweed cap, mustard coat, and a house of a pack on his back
    H, G = who(0xE9A98A, 0x54382C, seed=25, nose=(.0190, .0215, .0155), brow=0x3A241C); short(H, G, thick=.0105, hat=1); tache(G, 1.0, 1.2)
    tw = lambda x, y, z: mix(cl(0x6E4E38, .5, 90)(x, y, z), 0x8E6C50, .4 * (np.sin(x * 420 + z * 300) > .5)); P(lambda x, y, z: smax(ell(x, y + .010, z, (0, 0, .9080), (.1240, .1330, .0600)) - .0016 * np.sin(np.arctan2(x, y) * 34), .8950 - z, .010), tw, (-.15, .15, -.17, .15, .88, .99), .004)
    P(lambda x, y, z: smax(cyl(x, y + .040, .0900, .1180), np.abs(z - .8980 - .28 * (y + .10)) - .0070, .006), tw, (-.12, .12, -.18, -.06, .85, .92), .006); blob((0, .002, .9680), (.0100, .0100, .0060), 0x54382C, .002); lift(0, .95)
    M = 0xBE8A34; c = cl(M, .42, 40); B = body(1.06, .30, 1.06); C = coat(B, c, hem=.3250, flap=.0160, rs=(.0700, .0660, .0630, .0620, .0650, .0630)); cuffs(M, .3400, .0570, .0190); lapels(C, c, z0=.5950, w=.0300); buttons(C, (.3950,), 0x5A3826, x=.016, r=.0100)
    for s in (1, -1): pouch(C, s * .0880, .4200, .0330, .0330, c)
    br = lambda x, y, z: mix(cl(0x7E5C44, .45, 60)(x, y, z), 0x6A4632, 1.0 * (np.abs(x - .036) < .0140) * (np.abs(z - .5600) < .0160)); scarf(br, fold=.0230)
    for x0, z1 in ((.0000, .5250), (.0360, .4850)): scarf_tail(C, x0, br, z1=z1, w=.0230, sway=.002)
    lea = cl(0x6A3828)
    for s in (1, -1): strip([(s * .0980, -.0640, .6900), (s * .0980, front(C, s * .098, .60) - .002, .6000), (s * .1120, -.0700, .5200), (s * .1300, .0100, .4700)], [.0150] * 4, .38, lea, out_, k=.001)
    mitts(0x4A2E28, 1); trousers(cl(0x5E4430, .42, 42), nap=lambda x, y, z: .0012 * np.sin(leg_a(x, y) * 28)); shoes(0x7A3A28, lace=0x3E2018); n0 = len(PARTS)
    wood = lambda x, y, z: mix(cl(0x7A4A34, .45, 40)(x, y, z), 0x4E2C20, .5 * (np.sin(x * 260 + 3 * np.sin(z * 30)) > .8)); W = lambda c_, h_, col=wood, r=.004: box(c_, h_, 0, col, r=r)
    yb = behind(C, 0, .60) + .012
    for s in (1, -1): W((s * .1180, yb + .0500, .7180), (.0130, .0580, .2500))
    W((0, yb + .1000, .6300), (.1080, .0070, .1600))
    for z in (.4750, .7950): W((0, yb + .1060, z), (.1080, .0060, .0120))
    W((0, yb + .0500, .4750), (.1080, .0540, .0080)); red, blu, plum, sage, rope = cl(0x9E3428), cl(0x35587E), cl(0x5E3040), cl(0x8A8468), cl(0xC2A070, .5, 120)
    for c_, r_, q in (((0, yb + .050, .540), (.1000, .0480, .0580), plum), ((-.0450, yb + .050, .640), (.0560, .0460, .0500), red), ((.0520, yb + .050, .650), (.0520, .0460, .0560), blu), ((0, yb + .050, .745), (.1000, .0470, .0480), sage), ((.0400, yb + .050, .830), (.0600, .0460, .0420), blu), ((-.0520, yb + .050, .840), (.0500, .0460, .0440), plum)): blob(c_, r_, q, .003)
    for x, z, w_, q in ((-.0560, .925, .0460, plum), (.0450, .925, .0560, red)): rod((x - w_, yb + .050, z), (x + w_, yb + .050, z), .0340, q, k=.002)
    for x in (-.0500, .0500): hoop((x, yb + .050, .9250), (1, 0, 0), .0370, .0042, rope)
    for z in (.8950,): strip([(-.1350, yb - .004, z), (-.1350, yb + .108, z), (0, yb + .116, z), (.1350, yb + .108, z), (.1350, yb - .004, z)], [.0050] * 5, 1.0, rope, out_, k=.001)
    blob((.0350, yb + .050, .9800), (.0230, .0230, .0190), 0xB4603C, .001); blob((.0350, yb + .050, 1.0000), (.0170, .0170, .0060), 0xB4603C, .001)
    rod((-.1500, yb + .040, .700), (-.1500, yb + .040, .620), .0230, cl(0xB4603C), k=.003); blob((-.1500, yb + .040, .5400), (.0240, .0380, .0360), plum, .002)   # a bedroll and a bag on his right, a lantern on his left
    lx, ly = .1560, yb + .020; rod((lx, ly, .760), (lx, ly, .690), .0170, lambda x, y, z: mix(paint(len(x), 0xF0E2B8), 0x4A3228, 1.0 * (np.abs(np.sin(np.arctan2(x - lx, y - ly) * 2)) < .25)), k=.001)
    for z in (.7760, .6760): blob((lx, ly, z), (.0230, .0230, .0110), 0x6A3E2C, .001)
    hoop((lx, ly, .7960), (0, 1, 0), .0150, .0026, 0x3A2A24); blob((.1500, yb + .040, .5400), (.0240, .0380, .0360), red, .002)
    build(worn=n0, room=True, tris=22000)

def hockey():   # a boy in the blue jersey, helmet and cage, his stick across his back
    H, G = who(0xF0BE98, 0xD9A04C, seed=27, brow=0xC4883A, mouth=(.7780, .0230, 14)); combed(H, G, thick=.0100); fringe(H, G, 6); blue = cl(0x2C3E8E, .32, 45); on = H.on
    def shell(x, y, z):
        e = ell(x, y - .006, z, (0, 0, .8700), (.1330, .1290, .1180)) - .0030 * bump(np.abs(x), .046, .004) * (z > .9); q = np.where(z > .885, 1, 0)
        face = np.where(y < .012, np.maximum(np.abs(x) - .0980, np.maximum(z - .8930, .60 - z)), .05); ear = np.hypot(y - .002, z - EAR) - .0330
        return smax(smax(smax(e, -(e + .0140), .003), -face, .008), -np.where(np.abs(x) > .08, ear, .05), .006)
    def shell_(x, y, z): return smax(shell(x, y, z), .7600 - z, .008)
    P(shell_, blue, (-.16, .16, -.15, .16, .74, 1.01), .003); P(lambda x, y, z: smax(np.abs(ell(x, y - .006, z, (0, 0, .8700), (.1330, .1290, .1180)) - .004) - .005, np.maximum(np.abs(z - .9100) - .0100, y + .01), .005), blue, (-.16, .16, -.16, .0, .89, .93), .003)
    wire = lambda pts: strip(pts, [.0036] * len(pts), 1.0, 0x9AA0A6, out_, k=.001); f = lambda a_, z, r=.1340: (r * math.sin(math.radians(a_)), -r * math.cos(math.radians(a_)) + .002, z)
    for z, r in ((.8020, .1370), (.7720, .1320), (.7450, .1180)): wire([f(a_, z, r) for a_ in (-62, -40, -20, 0, 20, 40, 62)])
    for a_ in (-62, 62): wire([f(a_, .8900, .1310), f(a_, .8450, .1330), f(a_, .8020, .1370), f(a_, .7450, .1180)])
    for a_ in (-24, 24): wire([f(a_, .8020, .1370), f(a_, .7720, .1320), f(a_, .7450, .1180)])
    for s in (1, -1): strip([(s * .1130, .0100, .7900), (s * .0900, -.0300, .7420), (s * .0500, -.0620, .7180), (0, -.0700, .7120)], [.0075] * 4, .4, 0x22285C, out_, k=.001)
    lift(0, .95); B = torso(1.02)
    def jersey(x, y, z):
        o = blue(x, y, z); sl = (np.abs(x) > .125) & (z > .585); v = np.where(sl, np.abs(np.abs(x) - .2450), np.abs(z - .4500)); o = mix(o, WHITE, 1.0 * (v < .0240)); return mix(o, 0xBE2430, 1.0 * (v < .0100))
    C = coat(B, jersey, hem=.395, neck=.0, rs=(.0690, .0660, .0640, .0630, .0640, .0620)); P(lambda x, y, z: np.hypot(np.hypot(x / 1.05, y - .003) - .0560, (z - .7260 + .22 * (y + .03)) / 1.3) - .0095, cl(0xBE2430), (-.09, .09, -.10, .09, .68, .77), .002)
    for i in range(2):
        for s in (1, -1): z = .6500 + i * .0170; rod((-s * .0120, front(C, 0, z) - .002, z - .007), (s * .0120, front(C, 0, z) - .002, z + .007), .0024, 0xD8D4CC, k=.001)
    LION = ('.##..#.', '####.#.', '.###..#', '..####.', '#.###..', '.####..', '..#.##.', '.##..#.'); P(lambda x, y, z: smax(C(x, y, z) - .0030, np.hypot(x - .0560, z - .6250) - .0230, .002), lambda x, y, z: mix(jersey(x, y, z), 0xE2B45C, 1.0 * bitmap(LION, x, z, .0560, .6250, .0046)), (.02, .09, -.15, 0, .59, .66), .001)
    red = cl(0xC02430, .3, 45); hands(red); ring(.3550, .0480, .0230, red, long=1.5, rib=0, amp=0); ring(.3250, .0520, .0140, red, long=1.4, rib=0, amp=0)
    dkb = cl(0x24283C, .4, 42); trousers(dkb, rs=(.0640, .0660, .0680, .0660, .0640), w=1.08, bottom=.235)
    for s in (1, -1): P(lambda x, y, z, s=s: ell(x, y, z, (s * .1300, .008, .3000), (.0180, .0420, .0480)), dkb, (min(s * .10, s * .16), max(s * .10, s * .16), -.05, .07, .24, .36), .006)
    st = lambda x, y, z: mix(blue(x, y, z), WHITE, 1.0 * ((np.abs(z - .2100) < .0085) | (np.abs(z - .1800) < .0085))); P(lambda x, y, z: np.maximum(np.hypot(np.abs(x) - LX, (y - .010) / 1.12) - .0520, np.maximum(.120 - z, z - .26)), st, (-.15, .15, -.08, .10, .11, .27), .002)
    shoes(0x2A2A2E, lace=0x14141A, sole=0x8E9298); n0 = len(PARTS); yb = behind(C, 0, .60) + .016; a, b = np.array([.1450, yb + .004, .8600]), np.array([-.1250, yb + .010, .3300]); tape = cl(0xC4B89C, .4, 90)
    wood = lambda x, y, z: mix(cl(0x8A5A38)(x, y, z), 0xC4B89C, 1.0 * (z > .770)); rod(a, b, .0105, wood, k=.001); blob(a, (.0150, .0150, .0150), tape, .003); strip([b, b + (-.0230, 0, -.0280), b + (-.0650, 0, -.0330), b + (-.0980, 0, -.0230)], [.0110, .0170, .0190, .0150], .42, lambda x, y, z: mix(cl(0x8A5A38)(x, y, z), 0xC4B89C, 1.0 * (x < b[0] - .030) * (x > b[0] - .080)), (lambda p: (0, 1, 0)), k=.002)
    build(worn=n0, room=True)

def star6(u, v, r):   # a snowflake of six barbed arms, r out: below 0 on it
    t = np.arctan2(v, u); q = np.hypot(u, v); a = (t + pi / 6) % (pi / 3) - pi / 6; al, ac = q * np.cos(a), np.abs(q * np.sin(a)); w = r * .075
    arm_ = np.maximum(ac - w, al - r)
    for k in (.42, .72): arm_ = np.minimum(arm_, np.maximum(np.abs((al - r * k) - ac * .8) - w, ac - r * .32 * (1.15 - k * .5)))
    return arm_
def jackfrost():   # a boy of ice: a crest of icicle hair, a frosted smock, a frozen collar
    ice, deep, pale = 0x9CD0E2, 0x5AA6C4, 0xCDE8F0; H, G = who(0xA6D4E4, 0x62B0CC, seed=29, brow=0xC4E6F0, lip=0x2E5A72, tint=lambda c, x, y, z: mix(c, 0x7ABCD4, .35 * ss(noise(x, y, z, 30), 0, 1))); combed(H, G, thick=.0120)
    for i, (a_, up, L_) in enumerate(((-60, 40, .085), (-35, 52, .110), (-10, 58, .130), (18, 60, .145), (45, 54, .125), (70, 42, .090), (-80, 62, .100), (100, 60, .115), (0, 84, .150), (150, 70, .120), (-150, 66, .115), (125, 38, .085), (-120, 36, .085), (180, 40, .095), (150, 14, .065), (-150, 14, .065), (180, 8, .060), (88, 24, .060), (-88, 24, .060))):
        a0 = np.array(H.on(a_, up, -.004)); o = away(a0) / np.linalg.norm(away(a0)); o = o * .7 + np.array([.30, .10, .55]) * (up > 30) + np.array([0, .3, -.1]) * (up <= 30); o /= np.linalg.norm(o); r = .0270 if up > 30 else .0220
        strip([a0, a0 + o * L_ * .5, a0 + o * L_], [r, r * .85, .0030], .62, lambda x, y, z, i=i: mix(mix(paint(len(x), deep), pale, .7 * ss(z, .93, 1.07)), 0x3E8CB0, .4 * ss(noise(x, y, z, 60), 0, 1)), fwd if up > 30 else away, k=.003)
    lift(0, .98); B = body(1.06, .30, 1.10); base = cl(0x86C4DA, .25, 40); u_ = lambda x, y: np.arctan2(x, -y) * .130
    F = [(-.0900, .5400, .0420), (.0780, .5300, .0400), (.0000, .4550, .0330), (-.0900, .3950, .0380), (.0850, .3900, .0360), (.0050, .3600, .0230), (.2300, .5300, .0400), (-.2300, .5000, .0400), (.3300, .4200, .0420), (-.3200, .4100, .0400), (.4000, .5600, .0360), (-.1700, .4400, .0260), (.1650, .4500, .0260), (-.3900, .5500, .0360)]
    def flakes(x, y, z):
        e = np.full(np.shape(x), 9.); u = u_(x, y)
        for a_, b_, r in F: e = np.minimum(e, star6(u - a_, z - b_, r))
        sl = star6(ang(y, z) * .056 - .040, np.abs(x) - .2450, .0400); return np.where((np.abs(x) > .150) & (z > .57), sl, np.where(np.abs(x) < .18, e, 9.))
    C0 = coat(B, base, hem=.3250, rs=(.0680, .0650, .0640, .0650, .0700, .0720)); PARTS.pop(); C = lambda x, y, z: C0(x, y, z) - .0026 * (1 - ss(flakes(x, y, z), -.0010, .0014))
    P(C, lambda x, y, z: mix(base(x, y, z), 0xE6F5FA, .9 * (1 - ss(flakes(x, y, z), -.0010, .0016))), (-.36, .36, -.20, .20, .30, .77), .003)
    P(lambda x, y, z: smax(np.abs(np.hypot(x / 1.10, y - .004) - .0850 - .28 * (z - .700)) - .0070, np.maximum(.690 - z, z - .7380 - .018 * np.abs(np.sin(np.arctan2(x, -y) * 5)) ** 3), .005), base, (-.16, .16, -.15, .15, .67, .80), .006)
    for i in range(16):
        t = (i + .5) / 16 * 2 * pi; q, w_ = math.sin(t), -math.cos(t); L_ = .075 + .035 * (i % 3) - .02 * (w_ > 0); strip([(q * .098, w_ * .090 + .004, .7200), (q * .112, w_ * .104 + .002, .7200 - L_ * .5), (q * .110, w_ * .110, .7200 - L_)], [.0170, .0130, .0025], .75, cl(0x8CCADF, .3, 60), out_, k=.004)
    hands(cl(pale, .2, 50)); ice2 = cl(0x64AECC, .3, 42); trousers(ice2, rs=(.0560, .0560, .0560, .0580, .0600)); boots(cl(0x8CCADE, .25, 40), cl(0xBFE2EE), 0x5AA0C0); P(lambda x, y, z: smax(np.hypot(np.abs(x) - LX - .004, (y - .012) / 1.12) - .0590, np.maximum(.12 - z, z - .225), .008), cl(0x8CCADE, .25, 40), (-.17, .17, -.10, .11, .1, .24), .010); build(room=True)

def knight():   # black plate, a visor up, red tabard and cape
    H, G = who(0xEDB48E, 0x3A221C, seed=31, brow=0x2A1614, ears=False); combed(H, G, thick=.0090); fringe(H, G, 6); n = len(PARTS); st = lumpy(0x3A3C42, 0x202226, .4, 30); rim = 0x74777E
    E = lambda x, y, z: smin(ell(x, y - .006, z, (0, 0, .8650), (.1400, .1370, .1320)), ell(x, y - .004, z, (0, 0, .7650), (.1050, .1000, .0620)), .05); hole = lambda x, y, z: np.where(y < .0, (np.hypot(x / .0880, (z - .8250) / .0800) - 1) * .08, .05)
    P(lambda x, y, z: smax(smax(smax(E(x, y, z), -(E(x, y, z) + .0150), .003), -hole(x, y, z), .006), .7200 - z, .006), st, (-.17, .17, -.16, .17, .70, 1.02), .001); P(lambda x, y, z: np.hypot(E(x, y, z), hole(x, y, z)) - .0065, rim, (-.12, .12, -.17, .0, .73, .92), .001)
    V = lambda x, y, z: E(x, y, z) - .0120   # the visor, pushed up over the brow, its slits cut through
    P(lambda x, y, z: smax(smax(smax(V(x, y, z) - .0070, -(E(x, y, z) + .008), .003), np.maximum(np.maximum(y - .055, .9030 + .28 * (y + .10) - z), z - 1.0100), .006), -np.maximum(np.abs(z - .9550 - .2 * (y + .10)) - .0090, np.abs(np.abs(np.mod(np.arctan2(x, -y) + .0, .42) - .21)) - .135 + .0 * x), .003), st, (-.18, .18, -.18, .08, .88, 1.03), .001)
    for s in (1, -1): rod((s * .1380, .0100, .8650), (s * .1600, .0100, .8650), .0180, st, .0140, k=.002)
    metal(n, .30); lift(0, .96); red = cl(0x9E3226, .4, 45); B = body(1.04, .31, 1.12); C = coat(B, red, hem=.3350, folds=.0040); cuffs(0x9E3226, .3300, .0530, .0140)
    PL = [(z, a + .012, b + .014, c) for z, a, b, c in B[2:]]; n = len(PARTS); P(lambda x, y, z: smax(loft(x, y, z, PL) - .0060 * bump(x, 0, .05) * (y < 0), np.maximum(np.maximum(.4250 - z, z - .7050 + 1.6 * np.maximum(np.abs(x) - .070, 0)), -.05), .010), st, (-.19, .19, -.16, .16, .41, .73), .002)
    P(lambda x, y, z: smax(np.abs(loft(x, y, z, PL) - .006) - .0070, np.abs(z - .4320) - .0160, .006), rim, (-.20, .20, -.17, .17, .40, .46), .001); P(lambda x, y, z: np.hypot(np.hypot(x / 1.05, y - .003) - .0780, (z - .7000 + .30 * (y + .03)) / 1.5) - .0090, rim, (-.12, .12, -.12, .11, .65, .75), .001)
    for s in (1, -1):
        blob((s * .1450, .002, .7060), (.0480, .0560, .0420), st, .002); P(lambda x, y, z, s=s: np.hypot(np.hypot(y - .002, z - AZ - .006) - .0660, (np.abs(x) - .1720) / 1.4) - .0070, rim, (min(s * .14, s * .20), max(s * .14, s * .20), -.10, .10, .57, .76), .001)
        P(lambda x, y, z: smax(np.hypot(y - .002, z - AZ) - .0640 + .5 * np.abs(np.abs(x) - .2350), np.abs(np.abs(x) - .2350) - .030, .004), st, (min(s * .19, s * .28), max(s * .19, s * .28), -.09, .09, .57, .75), .001)
    metal(n, .30)
    for s in (1, -1): round_((s * .0700, front(C, s * .07, .690) - .016, .6900), (s * .3, -1, .3), .0150, .0060, red); blob((s * .0720, front(C, s * .07, .690) - .023, .6920), (.0070, .0040, .0070), rim, .001)
    cape = lambda x, y, z: np.interp(z, [.200, .45, .66, .73], [.1700, .1420, .1130, .0850]) + .0060 * np.sin(np.arctan2(x, y + .02) * 16) * ss(z, .70, .35)
    P(lambda x, y, z: smax(smax(np.abs(np.hypot(x / 1.20, y - .010) - cape(x, y, z)) - .0060, .0250 + .10 * (.73 - z) - y, .006), np.maximum(.2050 - z, z - .7330), .005), cl(0x8E1E18, .4, 45), (-.24, .24, .0, .21, .19, .75), .002)
    mitts(0x7A4428); ring(.3500, .0490, .0190, cl(0x7A4428), long=1.7, rib=0, amp=0); trousers(cl(0x222226, .4, 42), bottom=.183); n = len(PARTS)
    for s in (1, -1): blob((s * LX, -.0420, .2450), (.0420, .0330, .0400), st, .002)
    metal(n, .30); tall(0x7A4428, .195, .0580, .0620); build(room=True)

def librarian():   # a mustard cardigan to the knee, round glasses, a bun
    H, G = who(0xF0C2A0, 0x4A3028, her=1, seed=33); KN = np.array([0, .62, .78]); KN /= np.linalg.norm(KN); KNOT = HC + KN * .1060; updo(H, G, KNOT); parted(H, G); bun(G, KNOT, KN, 1.15); glasses(H, 0x5E3422); lift(0, .95)
    Y = 0xC98E2C; B = body(1.0, .235, 1.06); plum = cl(0x7E3650, .35, 50); shirt(plum); P(lambda x, y, z: np.hypot(np.hypot(x / 1.02, y - .004) - .0500, (z - .7220) / 1.9) - .0120 - .0010 * np.sin(np.arctan2(x, -y) * 40), plum, (-.08, .08, -.08, .08, .68, .77), .002)
    SK = [(.24, .1420, .1160, .003), (.33, .1380, .1120, .002), (.43, .1300, .1020, 0), (.50, .1220, .0960, 0)]; P(lambda x, y, z: smax(loft(x, y, z, SK), np.maximum(.2750 - z, z - .488), .008), cl(0x6E6C70, .4, 45), (-.17, .17, -.14, .14, .26, .50), .002)
    ribs = lambda x, y, z: .0018 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 32))); c = cl(Y, .38, 60); C = open_coat(B, c, [(.20, .0420), (.40, .0380), (.60, .0330), (.68, .0380), (.74, .0420)], hem=.2450); d0, c0, b0, k0 = PARTS.pop()
    rb = lambda x, y, z: np.where(np.abs(x) < .125, ribs(x, y, z), .0018 * np.sqrt(np.abs(np.sin(ang(y, z) * 16)))); P(lambda x, y, z: d0(x, y, z) - rb(x, y, z), c0, b0, k0)
    for s in (1, -1): strip([(s * np.interp(z, [.20, .40, .60, .68], [.052, .048, .043, .048]), front(C, s * .05, z) - .002, z) for z in (.260, .35, .45, .55, .64)] + [(s * .0700, -.0560, .7060), (s * .0640, .0100, .7420), (s * .0380, .0520, .7560), (0, .0640, .7600)], [.0130] * 9, .45, c, lambda p: (p[0], p[1], .5 * (p[2] > .7)), k=.001)
    ring(.3400, .0530, .0180, c, long=1.6, rib=17); mitts(0x35603C, 1); tights(cl(0x2E2624, .3, 60), 1.06); shoes(0x7E4A30, lace=0x4A2A1C); socks(cl(0x2E2624), .046); build()

def lumberjack():   # red buffalo check, a grey knitted hat, a full brown beard
    H, G = who(0xEDB48E, 0x6A3422, seed=35, nose=(.0185, .0205, .0155), brow=0x4A2418); short(H, G, thick=.0105, hat=1); fringe(H, G, 2, -1); beard(H, G, chin=(.0680, .0520, .0500), cz=.7400, full=.0060, tache=1.35, gap=1.15); burns(H, G, -20)
    gy = 0x74787E; cable = lambda x, y, z: .0040 * (np.abs(np.sin(np.arctan2(x, y - .004) * 9)) ** .6) - .0016 * np.sin(z * 380 + 6 * np.abs(((np.arctan2(x, y - .004) * 9 / pi) % 1) - .5)); y_ = cl(gy, .5, 90)
    zc = lambda y: .8950 - .13 * y; P(lambda x, y, z: smax(ell(x, y, z, (0, .006, .893), (.1120, .1080, .0960)) - cable(x, y, z), zc(y) - z, .006), y_, (-.14, .14, -.14, .14, .86, 1.0), .002); P(lambda x, y, z: smax(np.abs((np.hypot(x / .1125, (y - .004) / .1085) - 1) * .111) - .0095, np.abs(z - zc(y)) - .0250, .010) - cable(x, y, z), y_, (-.14, .14, -.14, .14, .85, .94), .002); lift(0, .97)
    chk = on_cloth(lambda u, v: mix(mix(paint(len(u), 0xB8262C), 0x6A1A1C, 1.0 * ((np.floor(u / .0260) % 2) != (np.floor(v / .0260) % 2))), 0x26201E, 1.0 * (np.floor(u / .0260) % 2 == 0) * (np.floor(v / .0260) % 2 == 0))); B = torso(1.05); shirt(cl(CREAM, .25, 60), 1.05, .385)
    C = open_coat(B, chk, [(.38, .0300), (.55, .0240), (.68, .0260), (.74, .0400)], hem=.3950, rs=(.0680, .0640, .0610, .0600, .0620, .0600)); lapels(C, chk, z0=.6500, w=.0200, x0=.0280); cuffs(0xB8262C, .3400, .0530, .0140)
    mitts(0xBC7A2C); trousers(cl(0x35486A, .45, 42)); shoes(0x7E4630, lace=0x4A2A20); build(room=True)

HORN = ('..####...##', '.##..##.##.', '##....###..', '##....##...', '.##..###...', '..####..##.')
def mailman():   # a blue uniform piped in red, a peaked cap, letters in a leather satchel
    H, G = who(0xEDB48E, 0x5E3A2A, seed=37, brow=0x3E241C, mouth=(.7770, .0250, 14)); short(H, G, thick=.0110, hat=1); fringe(H, G, 2); N_ = 0x2B2F6C; c = cl(N_, .34, 45)
    P(lambda x, y, z: smax(np.abs(cyl(x, y - .004, .1130, .1090)) - .0070, np.abs(z - .9120 + .06 * y) - .0220, .005), c, (-.14, .14, -.14, .14, .87, .96), .002); P(lambda x, y, z: smax(ell(x, y + .004, z - .10 * -(y) , (0, 0, .9640), (.1480, .1420, .0360)), .930 - z - .1 * y, .010), c, (-.17, .17, -.17, .17, .91, 1.03), .010)
    band(0x1C1C2A, .9040, .1200, ry=.1160, h=.0060); vis = lambda x, y, z: smax(cyl(x, y + .040, .0960, .1180), np.abs(z - .8900 - .42 * (y + .10)) - .0055, .005); P(vis, cl(0x20244E), (-.12, .12, -.17, -.06, .84, .92), .004)
    def emblem(d0, cx, cz, r, k=.0032):   # the post horn, in brass
        y0 = front(d0, cx, cz) - .003; n = len(PARTS); hoop((cx, y0, cz), (0, -1, .1), r * .62, k, GOLD); rod((cx - r * .3, y0 - .001, cz + r * .72), (cx - r * 1.35, y0 + .001, cz + r * .5), k, GOLD, k=.001); rod((cx + r * .3, y0 - .001, cz + r * .72), (cx + r * 1.35, y0, cz + r * .75), k, GOLD, k * 2.3, k=.001); metal(n, .35)
    emblem(lambda x, y, z: cyl(x, y - .004, .1200, .1160), 0, .9180, .0170); n = len(PARTS)
    for s in (1, -1): blob((s * .1190, -.0200, .9040), (.0070, .0080, .0080), GOLD, .001)
    metal(n, .35); lift(0, .97); B = body(1.03, .36); C = coat(B, c, hem=.3850, flap=None); lapels(C, c, z0=.6900, w=.0190); cuffs(N_, .3400, .0530, .0140); strip([(-.0100, front(C, -.01, z) - .0010, z) for z in (.392, .46, .53, .60, .685)], [.0042] * 5, .8, 0xB82A30, fwd, k=.001); n = len(PARTS); buttons(C, (.6500, .5900, .5200, .4500), GOLD, x=.0080, r=.0080); metal(n, .35); emblem(C, .0550, .6350, .0170)
    for s in (1,):   # the badge on his sleeve
        P(lambda x, y, z: smax(arm(x, y, z, [.12, .18, .235], [.0590, .0560, .0550], .30) - .0050, np.hypot(x - .2050, (y + .030) * 1.0) - .0300, .003), lambda x, y, z: mix(mix(paint(len(x), 0x22264E), 0xB82A30, 1.0 * (np.hypot(x - .2050, y + .030) > .0240)), 0xE2B45C, 1.0 * bitmap(HORN, x, y, .2050, -.0300, .0032)), (.16, .25, -.08, .02, .66, .74), .001)
    strip([(-.0980, front(C, -.098, .46) - .003, .4650), (-.0680, front(C, -.068, .46) - .003, .4650)], [.0100] * 2, .4, c, fwd, k=.001)
    mitts(N_); trousers(c, bottom=.215); tall(0x242428, .230, .0580, .0620); lea = cl(0x7E4428, .45, 50); n0 = len(PARTS); strap(C, -1, .500, lea, .0125, .1150); cx = .1250; cy = front(C, .110, .43) - .0330; cz = .4050
    box((cx, cy, cz), (.0620, .0280, .0520), .25, lea, r=.018, puff=.010); box((cx + .003, cy - .024, cz + .0200), (.0620, .0110, .0360), .25, cl(0x8A4C2C, .45, 50), r=.010, puff=.008)
    P(lambda x, y, z: smax(np.abs(np.maximum(np.abs(x - cx - .012) - .0140, np.abs(z - cz + .0080) - .0170)) - .0036, np.abs(y - cy + .0420) - .0050, .002), GOLD, (cx - .02, cx + .05, cy - .06, cy - .02, cz - .05, cz + .03), .001)
    for i, (dx, h_, t_, q) in enumerate(((-.036, .030, -.10, WHITE), (-.018, .040, .08, 0xE6E2D8), (.004, .034, -.04, WHITE), (.026, .050, .06, 0xC49A62))): box((cx + dx, cy + .004 - .003 * i, cz + .045 + h_ * .5), (.0190, .0035, .0300), .2, q, r=.002, tilt=t_)
    build(worn=n0, room=True)

def musician():   # a brown coat over a mustard scarf, a green hat with a feather, his accordion
    H, G = who(0xEBB084, 0x4E2A22, seed=39, mouth=(.7770, .0235, 14)); combed(H, G, thick=.0110); rs = np.random.default_rng(39); tone = lambda x, y, z: mix(paint(len(x), 0x4E2A22), 0x7A4636, .45 * ss(noise(x, y, z, 70), 0, .9)); pts = [H.on(a_ + rs.uniform(-3, 3), e, .006) for a_ in range(-76, 80, 14) for e in ((30, 22) if abs(a_) < 60 else (24, 10, -4))] + [H.on(a_, e, .008) for a_ in range(96, 270, 20) for e in (10, -8, -26)]; curls(pts, [.0165] * len(pts), tone, (-.15, .15, -.15, .15, .74, .95), .0030)
    gr = cl(0x2F6A38, .4, 45); fedora(gr, 0x1F4A28, .1600, .1500, .100, edge=gr); strip([(.0980, .0300, .9200), (.1120, .0320, .9750), (.1160, .0360, 1.0250)], [.0070, .0150, .0040], .30, 0x7A3A28, lambda p: (1, -.3, 0), groove=.3, n=4, k=.001); lift(0, .96)
    br = 0x684630; c = cl(br, .40, 42); B = body(1.05, .27, 1.08); Y = cl(0xCB902C, .38, 55); shirt(Y, 1.05, .40); C = open_coat(B, c, [(.25, .0300), (.45, .0250), (.62, .0280), (.70, .0400), (.74, .0440)], hem=.2950, rs=(.0690, .0650, .0620, .0610, .0640, .0620)); cuffs(br, .3400, .0550, .0170); lapels(C, c, z0=.640, w=.0310, x0=.0360); hood(c, c, w=.0150)
    scarf(Y, fold=.0215); scarf_tail(C, .0000, Y, z1=.4500, w=.0240, sway=0, fringe=0xCB902C)
    for s in (1, -1): pouch(C, s * .0980, .3850, .0360, .0340, c)
    P(lambda x, y, z: smax(np.maximum(np.abs(x + .1000) - .0170, np.abs(z - .4350) - .0200), np.abs(y - front(C, -.098, .42) + .0080) - .0040, .002), 0xDAD4C8, (-.13, -.07, -.17, -.05, .40, .47), .001)
    mitts(0x7E4A30); trousers(cl(0x2E2C26, .42, 42)); shoes(0x74402E, lace=0x4A281C); n0 = len(PARTS); y0 = min(front(C, 0, .55), -.115) - .0420; z0 = .5650; RED = cl(0xA8202A, .3, 50)
    box((0, y0, z0), (.0560, .0340, .0700), 0, lambda u, v, w: mix(paint(len(u), 0x26262A), 0xC4C6C8, 1.0 * ((np.abs(w) > .0600) & (np.sin(u * 420) > .2))), r=.004)
    P(lambda x, y, z: np.maximum(np.abs(x) - .0560, np.maximum(np.abs(y - y0) - .0370 - .0050 * np.sin(x * 420), np.abs(z - z0) - .0720 - .0050 * np.sin(x * 420))) * .6, lambda x, y, z: mix(paint(len(x), 0x2A2A2E), 0xC4C6C8, 1.0 * (np.abs(z - z0) > .0650) * (np.sin(x * 420) > .1)), (-.06, .06, y0 - .05, y0 + .05, z0 - .09, z0 + .09), .001)
    for s in (1, -1): box((s * .0790, y0 - .002, z0), (.0270, .0400, .0840), s * .10, RED, r=.012)
    def keys(u, v, w): k_ = (w / .0145) % 1; return mix(mix(paint(len(u), 0xF0ECE2), 0x3A3634, 1.0 * (np.abs(k_ - .5) > .42)), 0x1C1A1C, 1.0 * (u > .001) * (np.abs((w / .0145 + .5) % 1 - .5) < .26))
    box((-.1150, y0 - .010, z0), (.0150, .0240, .0820), -.12, keys, r=.003); P(lambda x, y, z: smax(np.abs(x - .0850) - .0140, np.maximum(np.abs(y - y0 + .0430) - .0030, np.abs(z - z0) - .0560), .002) , lambda x, y, z: mix(paint(len(x), 0x8A1A22), 0x1C1A1C, 1.0 * (np.hypot((x / .0105) % 1 - .5, (z / .0105) % 1 - .5) < .33)), (.06, .11, y0 - .06, y0 - .03, z0 - .07, z0 + .07), .001)
    for s in (1, -1): strip([(s * .0800, y0 + .030, z0 + .0700), (s * .0800, -.0700, .7000), (s * .0780, .0000, .7420), (s * .0760, .0600, .7100), (s * .0700, behind(C, s * .07, .62) + .003, .6200)], [.0095] * 5, .38, 0x2A2020, lambda p: (p[0] * .4, p[1], .6 * (p[2] > .7)), k=.001)
    build(worn=n0, room=True, tris=16000)

def nutcracker():   # the toy soldier: shako and plumes, red coat frogged in gold, a square white beard
    H, G = who(0xF0C4A4, 0xE6E4E0, seed=41, brow=0xF2F0EC, tint=lambda c, x, y, z: mix(c, 0xD0483C, .9 * (1 - ss(np.hypot(np.abs(x) - .0600, z - .8080), .0150, .0185)) * (y < 0))); long_(H, G, .742, .98); tache(G, 1.15, 1.2, curl=.5); W = cl(0xEDEBE6, .18, 50)
    P(lambda x, y, z: smax(smax(np.abs(x) - .0440 + .10 * (z - .70), np.abs(y + .0960) - .0230, .010), np.maximum(z - .7585, .6600 - z), .010) + .0014 * np.sin(x * 300), W, (-.07, .07, -.14, -.06, .64, .79), .003)
    blk = cl(0x26262A, .3, 40); P(lambda x, y, z: smax(smax(cyl(x, y - .004, np.interp(z, [.89, 1.10], [.1130, .1360]), np.interp(z, [.89, 1.10], [.1100, .1320])), z - 1.0950, .010), .8950 - z, .004), blk, (-.16, .16, -.16, .16, .88, 1.12), .003); vis = lambda x, y, z: smax(cyl(x, y + .040, .0940, .1150), np.abs(z - .8980 - .30 * (y + .10)) - .0055, .005); P(vis, blk, (-.12, .12, -.17, -.06, .85, .92), .004)
    n = len(PARTS); P(lambda x, y, z: smax(np.abs(cyl(x, y - .004, .1160, .1130)) - .0060, np.abs(z - .9080) - .0110, .004), GOLD, (-.14, .14, -.14, .14, .88, .94), .001); P(lambda x, y, z: smax(np.maximum(np.abs(x) - .0230 * np.clip((1.000 - z) / .035, 0, 1) ** .7, np.maximum(.9100 - z, z - 1.000)), np.abs(y + .1240) - .0070, .003), GOLD, (-.04, .04, -.15, -.10, .90, 1.02), .002); metal(n, .35)
    for s, q in ((-1, 0xC02430), (1, WHITE)): strip([(s * .0100, -.1300, .9900), (s * .0160, -.1340, 1.0500), (s * .0280, -.1300, 1.1050), (s * .0420, -.1240, 1.1400)], [.0090, .0280, .0270, .0080], .6, cl(q, .3, 90), fwd, groove=.3, n=4, k=.002)
    lift(0, .95); R = 0x9A2028; c = cl(R, .38, 45); B = body(1.0, .33, 1.08); C = coat(B, c, hem=.3700); cuffs(R, .3400, .0530, .0140); n = len(PARTS)
    for z in (.6200, .5800, .5400):
        for s in (1, -1): strip([(s * .0080, front(C, 0, z) - .002, z), (s * .0420, front(C, s * .042, z) - .002, z)], [.0038] * 2, .9, GOLD, fwd, k=.001); hoop((s * .0500, front(C, s * .05, z) - .002, z), (s * .3, -1, 0), .0075, .0032, GOLD); strip([(s * .0080, behind(C, 0, z) + .002, z), (s * .0420, behind(C, s * .042, z) + .002, z)], [.0038] * 2, .9, GOLD, lambda p: (0, 1, 0), k=.001)
    ring(.3150, .0560, .0050, GOLD, long=1.5, rib=0, amp=0)
    for s in (1, -1):
        blob((s * .1420, .002, .7180), (.0480, .0500, .0200), GOLD, .003)
        for t in np.linspace(-1.9, 1.9, 13): q, w_ = math.cos(t), math.sin(t); rod((s * (.1400 + .040 * q), .002 + .046 * w_, .7120), (s * (.1450 + .050 * q), .002 + .056 * w_, .6740), .0070, GOLD, .0055, k=.002)
        strip([(s * .0060, front(C, .006, .455) - .002, .4500), (s * .0200, front(C, .02, .41) - .003, .4100), (s * .0420, front(C, .042, .375) - .003, .3740)], [.0042] * 3, .9, GOLD, fwd, k=.001)
    metal(n, .38)
    for s in (1, -1): strip([(s * .0780, .0050, .7340), (s * .0740, -.0560, .7000), (s * .0300, front(C, .03, .600) - .006, .6000), (-s * .0300, front(C, .03, .520) - .006, .5200), (-s * .0480, front(C, .048, .488) - .005, .4880)], [.0120] * 5, .32, W, lambda p: (p[0] * .4, p[1], .5 * (p[2] > .72)), k=.001); strip([(s * .0780, .0050, .7340), (s * .0700, .0660, .6900), (0, behind(C, 0, .580) + .006, .5800), (-s * .0560, behind(C, .056, .488) + .005, .4880)], [.0120] * 4, .32, W, lambda p: (p[0] * .4, p[1], .5 * (p[2] > .72)), k=.001)
    belt(B, .4720, blk, None, .0150, .0100); mitts(0xEDEBE6); trousers(W, bottom=.250); tall(0x2A2A2E, .270, .0580, .0600); n = len(PARTS); P(lambda x, y, z: np.hypot(np.hypot(np.abs(x) - LX - .004, (y - .012) / 1.12) - .0600, (z - .2650) / 1.7) - .0095, GOLD, (-.17, .17, -.11, .12, .24, .29), .001); metal(n, .38); build(room=True)

def queen():   # the winter queen: a blue gown, a red capelet with an ermine collar, copper hair to the elbows
    H, G = who(0xF0BC9C, 0xA84A22, her=1, seed=43, brow=0x8A3418, mouth=(.7770, .0245, 14)); long_(H, G, .690, 1.10); parted(H, G); n = len(PARTS)
    P(lambda x, y, z: smax(np.abs(cyl(x, y - .004, .0480 + .10 * (z - .95), .0460 + .10 * (z - .95))) - .0050, np.maximum(.9350 - z, z - .9820 - .030 * np.abs(np.sin(np.arctan2(x, y - .004) * 2.5 + pi / 2)) ** 1.5), .003), 0xC49A32, (-.07, .07, -.07, .07, .93, 1.03), .001); metal(n, .35)
    for s in (1, -1):
        for i, (a_, dx, zb, yy) in enumerate(((78, .165, .600, -.030), (90, .215, .590, .000), (104, .235, .565, .035), (118, .190, .555, .060), (136, .140, .555, .095), (158, .070, .560, .118))):   # swept out wide, in waves
            w_ = .014 * (-1) ** i; G.lock([H.on(s * a_, 34, .006), H.on(s * a_, 6, .022), (s * (dx * .62 + w_), yy, .7750), (s * (dx * .80 - w_), yy + .008, .7050), (s * (dx + w_), yy + .010, .6400), (s * (dx + .010 - w_), yy + .004, zb)], [.0180, .0290, .0320, .0310, .0240, .0050], .62, groove=.20, n=4)
    G.lock([H.on(180, 40, .006), H.on(180, 0, .018), (0, .1280, .7200), (.010, .1360, .6300), (0, .1300, .5500)], [.0200, .0320, .0360, .0280, .0060], .6, groove=.2, n=4); lift(0, .95)
    BL = 0x28347E; c = cl(BL, .38, 45); GOWN = [(.140, .1950, .1650, .004), (.250, .1720, .1450, .003), (.360, .1420, .1180, .002), (.470, .1130, .0920, 0), (.540, .1120, .0920, 0), (.600, .1200, .0980, 0), (.640, .1160, .0920, .001), (.685, .0960, .0770, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
    C = coat(GOWN, c, rs=(.0620, .0580, .0550, .0540, .0560, .0550), hem=.1650, folds=.0050); P(lambda x, y, z: np.hypot(np.abs(loft(x, y, z, GOWN) + .002) , np.maximum(np.abs(z - .1720) - .0100, 0)) - .0150 - fuzz(x, y, z, .0040), fur(), (-.23, .23, -.21, .21, .13, .21), .002); cuffs(WHITE, .3380, .0500, .0190, furry=1)
    CP = [(.560, .1660, .1330, .010), (.620, .1560, .1230, .008), (.680, .1190, .0980, .006), (.730, .0700, .0680, .006)]; P(lambda x, y, z: smax(np.abs(loft(x, y, z, CP) - .006) - .0060, np.maximum(np.where(y < 0, .6350 - .25 * np.minimum(np.abs(x), .10), .5750) - z, z - .7300), .005), cl(0xA8202C, .38, 45), (-.20, .20, -.17, .17, .55, .75), .002)
    for s in (1, -1): strip([(s * .0100, -.0980, .6780), (s * .0460, -.0920, .6950), (s * .0800, -.0500, .7180), (s * .0800, .0120, .7360), (s * .0480, .0620, .7480), (0, .0760, .7500)], [.0200, .0300, .0290, .0270, .0260, .0260], .55, fur(), lambda p: (p[0], p[1], .6), k=.002)
    tights(cl(0x3A2A30, .3, 60), 1.06); mitts(0xEDEBE6, 1); shoes(0x54301F, sole=0x3A2218); build(room=True)

def ranger():   # a cream cabled jumper, olive trousers, a pack, a copper plait
    H, G = who(0xEFBE98, 0x9A4424, her=1, seed=45); combed(H, G, thick=.0125); fringe(H, G); burns(H, G, -14); plait(G, [(-.0920, .0250, .7560), (-.1050, -.0300, .7340), (-.0980, -.0850, .6960), (-.0860, -.1200, .6300), (-.0780, -.1240, .5650)], 0xB4623A, .0225)
    red = 0xA82430; beanie(cl(red, .4, 60), cl(red, .55, 60), top=.0980, h=.0240); lift(0, .95); cr = 0xE4D6B4; B = torso(1.02); c = cl(cr, .32, 60)
    C0 = jumper(B, c, c, rs=(.0660, .0630, .0610, .0600, .0620, .0600), amp=.0012, roll=.0150); i = next(k for k in range(len(PARTS) - 1, -1, -1) if PARTS[k][0] is C0); d0, col0, b0, k0 = PARTS[i]
    def C(x, y, z):   # cables down the front and back: two strands crossing
        u = np.arctan2(x, np.abs(y)) * .125; e = 0
        for c_ in (-.0560, 0, .0560):
            for f in (0, pi): e = np.maximum(e, np.clip(1 - ((u - c_ - .0085 * np.sin(z * 95 + f)) / .0085) ** 2, 0, 1) * (.75 + .25 * np.cos(z * 95 + f)))
        a_ = np.clip(1 - ((ang(y, z) * .056 - .055 - .0080 * np.sin(np.abs(x) * 95)) / .0090) ** 2, 0, 1); return d0(x, y, z) - .0070 * np.where(np.abs(x) < .125, e, a_)
    PARTS[i] = (C, col0, b0, k0); P(lambda x, y, z: np.hypot(np.hypot(x / 1.06, y - .003) - .0620, (z - .7160 + .16 * (y + .03)) / 1.7) - .0185 - .0022 * np.sqrt(np.abs(np.sin(np.arctan2(x, -y) * 18))), c, (-.11, .11, -.11, .11, .66, .78), .002)
    mitts(0x5E5E62); trousers(cl(0x55592E, .45, 42)); boots(cl(0x6E3E2C, .45, 40), cl(0x3E281E), 0x3A2018, lace=0xC02A3A); n0 = len(PARTS); pk = 0x75522C; q = cl(pk, .42, 45); yb = behind(C, 0, .56)
    box((0, yb + .0430, .5650), (.0920, .0480, .1050), 0, q, r=.032, puff=.008, k=.002); box((0, yb + .0480, .6420), (.0940, .0540, .0380), 0, cl(dk(pk, .85), .42, 45), r=.028, puff=.006); box((0, yb + .0920, .5250), (.0560, .0180, .0450), 0, q, r=.014, puff=.006)
    for s in (1, -1): box((s * .1000, yb + .0450, .5150), (.0200, .0340, .0420), 0, q, r=.014); strip([(s * .0660, yb + .006, .6600), (s * .0800, .0250, .7400), (s * .0860, -.0400, .7280), (s * .0900, front(C, s * .09, .640) - .003, .6400), (s * .1000, front(C, s * .10, .540) - .003, .5400), (s * .1250, -.0100, .4800), (s * .0900, yb + .010, .4800)], [.0130] * 7, .38, cl(dk(pk, .8)), lambda p: (p[0] * .5, p[1], .4 * (p[2] > .7)), k=.001)
    build(worn=n0, room=True, tris=10000)

def santa():
    H, G = who(0xF0BE9E, 0xEDEBE8, seed=47, nose=(.0240, .0270, .0205), brow=0xF4F2EF, bw=.0120, brows=((.0160, .8790), (.0370, .8860), (.0600, .8740))); long_(H, G, .715, 1.02); beard(H, G, chin=(.0740, .0560, .0520), cz=.7350, full=.0100, tache=1.4, gap=1.15); fall(G, .570, 1.42, n=10, r=.0230); tache(G, 1.55, 1.6, curl=0); RED = 0xB8202A
    nightcap(cl(RED, .35, 45), [(-.0100, .0100, .9700), (.0500, .0120, 1.0100), (.1050, .0080, .9800), (.1380, .0000, .9250)], h=.115); furband(.9000, .0260); pompom((.1500, -.0040, .9050), .0290, fur()); lift(0, 1.14)
    c = cl(RED, .36, 45); w = 1.52; B = [(.255, .2060, .1850, .000), (.330, .2080, .1870, -.002), (.430, .2060, .1850, -.004), (.520, .1950, .1700, -.003), (.600, .1720, .1420, 0), (.660, .1350, .1080, .003), (.700, .1000, .0850, .006), (.750, .0600, .0600, .008)]
    C = coat(B, c, hem=.2850, rs=(.0820, .0780, .0740, .0720, .0720, .0690)); P(lambda x, y, z: np.hypot(np.abs(loft(x, y, z, B) + .001), np.maximum(np.abs(z - .2900) - .0120, 0)) - .0180 - fuzz(x, y, z, .0045), fur(), (-.26, .26, -.23, .23, .25, .34), .002); strip([(0, front(C, 0, z) - .002, z) for z in (.300, .38, .46, .54, .62, .68)], [.0250] * 6, .36, fur(), fwd, k=.002); cuffs(WHITE, .3380, .0580, .0230, furry=1)
    belt(B, .4450, cl(0x2A2422, .3, 50), GOLD, .0230, .0100, .0480); mitts(0xEDEBE8); trousers(c, rs=(.0680, .0700, .0720, .0740, .0760), w=1.25, bottom=.205); tall(0x2A2626, .220, .0670, .0740); build(room=True)

def skier():   # a teal quilted jacket with a white chevron, orange goggles, a high blond ponytail
    H, G = who(0xF0C098, 0xCDA23C, her=1, seed=49, brow=0xB98A2A); KN = np.array([0, .60, .80]); KN /= np.linalg.norm(KN); KNOT = HC + KN * .1080; updo(H, G, KNOT); parted(H, G)
    for dx, r, zb, fl in ((-.020, .0230, .660, .010), (.020, .0230, .630, .020), (0, .0280, .600, .004), (.034, .0200, .640, .034), (-.034, .0190, .690, .024)): G.lock([KNOT + (dx * .3, .004, .004), (dx * .8, .1250, 1.0000), (dx * 1.3, .1720 + fl * .5, .9300), (dx * 1.4, .1660 + fl, .8000), (dx * .9, .1500 + fl, zb)], [.0160, r * 1.05, r * 1.1, r * .95, .0050], .85, out=lambda p: (p[0] * .6, 1, .3), groove=.18, n=4)
    P(lambda x, y, z: np.hypot(np.hypot(x, z - KNOT[2] - .010) - .0200, y - KNOT[1] - .008) - .0080, 0x4A2A48, bx(KNOT + (0, .008, .01), .04), .001)
    rx, ry = fit(.918); band(0x3E2440, .9180, rx, ry=ry, h=.0150); G_ = lambda x, y: cyl(x, y - .004, rx + .004, ry + .005)
    P(lambda x, y, z: smax(np.abs(G_(x, y)) - .0120, np.maximum(np.maximum(np.abs(z - .9180) - .0370 + .016 * bump(x, 0, .012) * (z < .918), np.abs(np.arctan2(x, -y)) * .12 - .1080), y), .010), 0x3E2440, (-.12, .12, -.15, -.02, .87, .97), .002); P(lambda x, y, z: smax(np.abs(G_(x, y) - .0070) - .0080, np.maximum(np.maximum(np.abs(z - .9190) - .0270 + .014 * bump(x, 0, .012) * (z < .918), np.abs(np.arctan2(x, -y)) * .12 - .0970), y), .008), lambda x, y, z: mix(paint(len(x), 0xE0661E), 0xF6A64A, .8 * ss(z + x * .3, .920, .945)), (-.12, .12, -.16, -.02, .87, .97), .001); lift(0, .95)
    T = 0x22806E; c = cl(T, .36, 45); B = body(1.02, .37); C0 = coat(B, c, hem=.3950); PARTS.pop(); q = lambda x: ss(np.abs(x), .115, .145)
    C = lambda x, y, z: C0(x, y, z) - .0110 * (np.sqrt(np.abs(np.sin((z - .395) / .0600 * pi))) * (1 - q(x)) + np.sqrt(np.abs(np.sin((np.abs(x) - .130) / .0530 * pi))) * q(x)) * ss(.735 - z, 0, .03) + .0060
    chev = lambda x, y, z: mix(c(x, y, z), WHITE, 1.0 * (y < 0) * (np.abs(z - .5850 - .55 * np.abs(x)) < .0180) * (np.abs(x) < .0880 - .4 * (z - .62)) * (np.abs(x) > .006))
    P(C, chev, (-.36, .36, -.20, .20, .37, .77), .002); strip([(0, front(C, 0, z) - .001, z) for z in np.linspace(.402, .690, 8)], [.0050] * 8, .6, 0x1A4A44, fwd, rib=.0050, k=.001)
    cr = cl(0xE8DCB8, .4, 70)
    for z in (.7340, .7000): P(lambda x, y, z_, z=z: np.hypot(np.hypot(x / 1.08, y - .002) - .0660, (z_ - z + .18 * (y + .02)) / 1.1) - .0185 - .0035 * np.abs(np.sin(np.arctan2(x, -y) * 17 + 2 * np.sin(z_ * 300))), cr, (-.12, .12, -.13, .12, .64, .80), .002)
    cuffs(T, .3400, .0510, .0140); mitts(0x5E3278); trousers(cl(0x46284A, .42, 42), bottom=.190); W = cl(0xE2E0DC, .3, 50); boots(W, cl(0xB4B4B6), 0x8A8A90); P(lambda x, y, z: smax(np.hypot(np.abs(x) - LX - .004, (y - .012) / 1.12) - .0600, np.maximum(.12 - z, z - .200), .008), W, (-.17, .17, -.10, .11, .1, .22), .010)
    for z in (.110, .140, .170): P(lambda x, y, z_, z=z: smax(smax(np.hypot(np.abs(x) - LX - .006, (y - .010) / 1.12) - .0650, np.abs(z_ - z) - .0075, .004), y + .015, .004), 0x8E9096, (-.17, .17, -.11, .0, z - .02, z + .02), .001)
    build(room=True)

def toymaker():   # a leather apron full of tools, a loupe on his brow, white hair and beard
    H, G = who(0xF0BE9C, 0xE4E2DE, seed=51, nose=(.0185, .0210, .0160), brow=0xEDEBE6, bw=.0100); short(H, G, thick=.0140, sweep=-1); beard(H, G, chin=(.0620, .0470, .0420), cz=.7440, full=.0030, tache=1.25, gap=1.15); burns(H, G, -20)
    for a0, a1, a2, r in ((60, 20, -30, .0230), (50, 0, -50, .0220), (80, 40, 0, .0210)): G.lock([H.on(a0, 56, .008), H.on(a1, 62, .022), H.on(a2, 44, .010)], [.0170, r, .0090], .7, groove=.16, n=3)
    rx, ry = fit(.906); band(0x3E2824, .9060, rx, ry=ry, h=.0075); n = len(PARTS); c0 = np.array([-.0420, .004 - ry * .93, .9080]); nn = np.array([-.34, -.94, .05]); round_(c0 + nn * .008, nn, .0230, .0110, 0x6A5630); hoop(c0 + nn * .0190, nn, .0200, .0050, GOLD); round_(c0 + nn * .0180, nn, .0165, .0020, 0x1E1C1A); metal(n, .35); lift(0, .97)
    Y = 0xBE8E2C; c = cl(Y, .38, 45); B = body(1.02, .27, 1.04); C = coat(B[2:], c, hem=.40, end=.250, rs=(.0660, .0640, .0640, .0650), us=(.06, .12, .18, .25)); ring(.2400, .0580, .0150, c, long=1.6, rib=0, amp=0); lapels(C, c, z0=.6700, w=.0200); buttons(C, (.6450,), 0x7A5426); skin = cl(0xF0BE9C, .12); P(lambda x, y, z: np.maximum(np.hypot(y - .002, z - AZ) - .0430, np.maximum(.23 - np.abs(x), np.abs(x) - .37)), skin, (-.38, .38, -.07, .07, .60, .72), .002)
    lea = 0x7A4830; L = cl(lea, .45, 45); D = drape(B, .012); d = lambda x, y, z: smax(np.abs(loft(x, y, z, D) + .001) - .0055, np.maximum(np.maximum(.2450 - z, np.where(y < 0, z - .6250, z - .5000)), np.where((y < 0) & (z > .47), np.abs(x) - np.interp(z, [.47, .53, .63], [.170, .092, .070]), -.05)), .005); P(d, L, (-.20, .20, -.18, .18, .23, .64), .001)
    for s in (1, -1): strip([(s * .0620, front(C, s * .062, .618) - .014, .6180), (s * .0700, -.0640, .7020), (s * .0700, -.0100, .7420), (s * .0600, .0450, .7440), (s * .0440, behind(C, s * .044, .62) + .006, .6200), (s * .0560, behind(C, s * .056, .50) + .010, .5000)], [.0120] * 6, .36, L, lambda p: (p[0] * .4, p[1], .5 * (p[2] > .7)), k=.001)
    F = lambda x, y, z: loft(x, y, z, D) - .003; seam = lambda px, pz, w_, h_: (lambda x, y, z: mix(L(x, y, z), 0xC49A70, 1.0 * (np.abs(np.maximum(np.abs(x - px) - w_, np.abs(z - pz) - h_) + .0060) < .0013) * (np.sin((x + z) * 520) > -.2)))
    n0 = len(PARTS); pouch(F, 0, .5750, .0400, .0300, seam(0, .575, .040, .030))
    for px in (-.0720, .0, .0720): pouch(F, px, .3850, .0355, .0350, seam(px, .385, .0355, .035))
    yp = front(F, .022, .60) - .009; rod((.0220, yp, .5850), (.0250, yp, .6350), .0052, lambda x, y, z: mix(mix(paint(len(x), 0xB84038), 0xC4C4C4, 1.0 * (z > .620)), 0xE07A84, 1.0 * (z > .627)), k=.001)
    yq = front(F, -.03, .43) - .010; rod((-.0800, yq + .012, .4000), (-.0850, yq + .010, .4650), .0060, 0x8A5A34, k=.001); n = len(PARTS); box((-.0900, yq + .008, .4680), (.0250, .0085, .0110), .3, 0x8E9196, r=.004); metal(n, .4); rod((-.0420, yq, .4000), (-.0420, yq, .4450), .0058, 0xE0B040, k=.001); rod((-.0420, yq, .4450), (-.0420, yq, .4600), .0056, 0xE6C8A0, .0010, k=.001)
    tx = .0740; ty = front(F, tx, .43) - .010; rod((tx, ty, .4050), (tx, ty, .4350), .0140, lambda x, y, z: mix(paint(len(x), 0xB02830), WHITE, 1.0 * (np.abs(np.abs(x - tx) - .5 * np.abs(z - .426)) < .0024)), k=.001); blob((tx, ty, .4600), (.0125, .0115, .0120), 0xF0C8A4, .001); rod((tx, ty, .4680), (tx, ty, .4860), .0120, 0x1E1C20, .0130, k=.001)   # a little tin soldier
    for s in (1, -1): blob((tx + s * .0045, ty - .0112, .4610), (.0017, .0014, .0020), INK, .0003)
    mitts(0x6E4028); ring(.3550, .0480, .0150, cl(0x6E4028), long=1.8, rib=5, amp=.003); trousers(cl(0x3A2A26, .42, 42), bottom=.205); tall(0x8A5230, .225, .0570, .0600); build(room=True)

def traveler():   # a green field coat, a campaign hat, a red scarf
    H, G = who(0xEFBA96, 0x5A3828, seed=53, brow=0x3A221A); short(H, G, thick=.0110, hat=1); beard(H, G, chin=(.0560, .0430, .0330), cz=.7510, full=-.0010, tache=1.05, gap=1.15); burns(H, G, -20)
    ol = 0x8A6E3E; hat = cl(ol, .38, 45); crown(hat, .902, ((0, .1130, .1090), (.050, .1030, .1000), (.112, .0620, .0660)), lambda x, y: .016 * np.maximum(bump(x, 0, .010), bump(y, .004, .010)), .030); brim(hat, .902, .1880, .1760, lambda u, v: -.004 * (u * u + v * v), .0055); band(dk(ol), .918, .1125, ry=.1085, h=.0090); lift(0, .96)
    gr = 0x2C5A34; c = cl(gr, .40, 42); B = body(1.03, .30, 1.04); C = coat(B, c, hem=.3350, flap=.0180); lapels(C, c, z0=.640, w=.0270); buttons(C, (.5850, .5250, .4650, .4000), 0xB48A4C, x=.004, r=.0085); cuffs(gr, .3400, .0540, .0190)
    for s in (1, -1): pouch(C, s * .0860, .4200, .0330, .0330, c); pouch(C, s * .0700, .5750, .0260, .0230, c); blob((s * .3420, -.0720, .6700), (.0065, .0050, .0065), 0xB48A4C, .001)
    FOX = ('#.....#', '##...##', '#.###.#', '#.....#', '.#...#.', '..#.#..', '...#...'); yb = behind(C, 0, .650); P(lambda x, y, z: smax(C(x, y, z) - .0022, np.maximum(np.maximum(np.abs(x) - .0260, np.abs(z - .6350) - .0260), .02 - y), .002), lambda x, y, z: mix(c(x, y, z), 0xC48A4C, 1.0 * bitmap(FOX, x, z, 0, .6350, .0068)), (-.04, .04, .0, .16, .60, .67), .001)
    red = cl(0xB4242C, .38, 60); scarf(red, fold=.0230); scarf_tail(C, .0420, red, z1=.5300, w=.0270, sway=.006, rib=0); mitts(0x6E4630); trousers(cl(0x44484E, .42, 42), bottom=.215); tall(0x7E5230, .230, .0570, .0620); build(room=True)

def wizard():   # a starry hat, a blue robe under a violet cape, a long white beard
    H, G = who(0xA86244, 0xE4E2DE, seed=55, nose=(.0190, .0215, .0160), brow=0xEDEBE6, bw=.0100, lip=0x5A2A20); long_(H, G, .728, 1.0); beard(H, G, chin=(.0640, .0490, .0450), cz=.7400, full=.0040, tache=1.3, gap=1.15); fall(G, .560, 1.0, n=8, r=.0210); tache(G, 1.30, 1.4)
    B_ = 0x2B3A78; c = cl(B_, .38, 45); st = 0xE2B878; tip = curve([(0, .0040, .9000), (.0040, .0060, .9900), (.0080, .0100, 1.0700), (.0200, .0080, 1.1400), (.0560, .0040, 1.1750), (.0900, .0000, 1.1550)], 5); rr = np.interp(np.linspace(0, 1, len(tip)), [0, .2, .45, .7, .88, 1], [.1130, .0860, .0600, .0360, .0200, .0060])
    def cone(x, y, z):
        e = np.full(np.shape(x), 9., np.float32)
        for i in range(len(tip) - 1): e = smin(e, cap(x, y, z, tip[i], tip[i + 1], rr[i], rr[i + 1]), .010)
        return smax(e, .9000 - z, .004)
    P(cone, c, (-.14, .14, -.14, .14, .89, 1.22), .004); brim(c, .9000, .1850, .1750, lambda u, v: .010 * np.sin(np.arctan2(u, v) * 2 + .6) * (u * u + v * v) - .010 * (u * u + v * v), .0060)
    def star(px, pz, r, back=0):
        y0 = (behind if back else front)(cone, px, pz) + (.0010 if back else -.0010)
        def d(x, y, z): t = np.arctan2(x - px, z - pz); q = np.hypot(x - px, z - pz); a_ = np.abs((t + pi / 5) % (2 * pi / 5) - pi / 5); return smax(q * (np.cos(a_) + .9 * np.sin(a_)) - r * .80, np.abs(y - y0) - .0060, .002)
        P(d, st, bx((px, y0, pz), r + .01), .001)
    for px, pz, r in ((-.0560, .9650, .0110), (.0500, .9600, .0110), (.0080, 1.0150, .0130), (-.0180, 1.0650, .0090), (.0260, 1.1000, .0095)): star(px, pz, r); star(-px, pz, r, 1)
    lift(0, .95); R = [(.150, .1800, .1520, .004), (.270, .1640, .1380, .003), (.380, .1460, .1180, .001), (.480, .1290, .1030, 0), (.580, .1280, .1010, 0), (.635, .1210, .0940, .001), (.685, .0980, .0780, .004), (.720, .0640, .0600, .006), (.750, .0440, .0460, .008)]
    C = coat(R, c, hem=.1650, folds=.0060, rs=(.0660, .0640, .0650, .0690, .0740, .0780)); belt(R, .4900, cl(0x6A4028), 0xD8C49A, .0150, .0100, .0230); strip([(.0420, front(C, .042, .485) - .014, .4850), (.0480, front(C, .048, .43) - .010, .4350)], [.0110] * 2, .4, cl(0x6A4028), fwd, k=.001)
    V = 0x54307A; v = cl(V, .40, 45); cape = lambda z: np.interp(z, [.400, .55, .66, .73], [.1650, .1400, .1130, .0830]); P(lambda x, y, z: smax(smax(np.abs(np.hypot(x / 1.18, y - .010) - cape(z) - .0060 * np.sin(np.arctan2(x, y) * 14) * ss(z, .70, .45)) - .0060, .0100 + .06 * (.73 - z) - y, .006), np.maximum(.4050 - z, z - .7330), .005), v, (-.23, .23, -.02, .20, .39, .75), .002)
    for s in (1, -1): strip([(s * .0200, -.0980, .6650), (s * .0700, -.0800, .6900), (s * .1000, -.0300, .7120), (s * .0920, .0300, .7220), (s * .0480, .0740, .7360), (0, .0860, .7400)], [.0180, .0290, .0310, .0300, .0270, .0260], .32, v, lambda p: (p[0], p[1], .8), k=.002); strip([(0, front(C, 0, .56) - .012, .5650), (s * .0230, front(C, .023, .53) - .010, .5250)], [.0110, .0150], .5, v, fwd, k=.002)
    tights(cl(0x3A3440, .3, 60), 1.06); mitts(0x7A8088, 1); shoes(0x4E3024, sole=0x34201A); build(room=True)

def snowman():   # three snowballs, coal, a carrot, twigs in red mittens; the scarf and the hat
    snow = lambda x, y, z: mix(paint(len(x), 0xF2F3F6), 0xC6D2E4, .5 * ss(noise(x, y, z, 26), .1, 1)); lump = lambda x, y, z: .0050 * noise(x, y, z, 34) + .0028 * noise(x, y, z, 75)
    P(lambda x, y, z: smax(ell(x, y, z, (0, .004, .2250), (.2650, .2550, .2400)) - lump(x, y, z), -z, .010), snow, (-.29, .29, -.29, .29, -.01, .49), .010); P(lambda x, y, z: ell(x, y, z, (0, .002, .5700), (.2080, .1980, .1800)) - lump(x, y, z), snow, (-.23, .23, -.22, .22, .37, .77), .012)
    hd = lambda x, y, z: ell(x, y, z, (0, 0, .8650), (.1520, .1480, .1420)) - lump(x, y, z); P(hd, snow, (-.17, .17, -.17, .17, .70, 1.03), .012); coal = lumpy(0x242428, 0x0E0E12, .5, 90)
    at = lambda x, z, d0=hd: (x, front(d0, x, z) - .002, z)
    for s in (1, -1): blob(at(s * .0620, .9050), (.0220, .0150, .0220), coal, .001)
    for x in (-.0720, -.0480, -.0170, .0170, .0480, .0720): blob(at(x, .8050 + 4.5 * x * x), (.0095, .0080, .0095), coal, .001)
    a, b = np.array([0, -.1300, .8650]), np.array([.0060, -.2300, .8600]); P(lambda x, y, z: cap(x, y, z, a, b, .0260, .0050) + .0012 * np.sin(y * 420), cl(0xE07A22, .4, 90), (-.04, .04, -.25, -.10, .82, .91), .002)
    mid = lambda x, y, z: ell(x, y, z, (0, .002, .5700), (.2080, .1980, .1800))
    for z in (.6550, .5750, .4950): blob(at(0, z, mid), (.0230, .0150, .0230), coal, .001)
    RED = cl(0xB4222E, .36, 60); kn = lambda x, y, z: knit(np.arctan2(x, -y) * .17, z, .0180, .0140, .0030); P(lambda x, y, z: smax(np.abs(np.hypot(x / 1.03, y - .002) - .1530 + .12 * (z - .725)) - .0190, np.abs(z - .7250 + .12 * (y + .05)) - .0340, .014) - kn(x, y, z), RED, (-.20, .20, -.20, .20, .66, .79), .003)
    strip([(.0850, -.1580, .7500), (.0880, -.1920, .7000), (.0960, -.2060, .6300), (.1020, -.2090, .5400), (.1050, -.2040, .4650)], [.0360] * 5, .36, RED, lambda p: (.45, -1, .1), rib=.0110, k=.002)
    tw = cl(0x5E4230, .5, 90)
    for s in (1, -1): strip([(s * .1700, .0, .6500), (s * .2500, -.002, .6700), (s * .3200, 0, .6600), (s * .3850, 0, .6620)], [.0140, .0120, .0110, .0110], 1.0, tw, lambda p: (0, -1, 0), k=.002); rod((s * .2500, -.002, .6680), (s * .2850, -.004, .7000), .0080, tw, .0050, k=.004)
    hands(cl(0xB4222E, .38, 60), bumps=lambda u, y, z: .5 * knit(z + .3 * y, u, .0130, .0105, .0026)); ring(.3700, .0340, .0110, RED, long=1.3, rib=13)
    blk = cl(0x222226, .3, 45); brim(blk, .9750, .1900, .1850, lambda u, v: .006 * u * u, .0090); crown(blk, .9750, ((0, .1230, .1200), (.15, .1300, .1270)), lambda x, y: 0, .012); P(lambda x, y, z: smax(np.abs(cyl(x, y - .004, .1255, .1225)) - .0070, np.abs(z - 1.0080) - .0220, .004), RED, (-.15, .15, -.15, .15, .97, 1.05), .001)
    for a_, dz in ((.0, 0), (1.0, .012)): p = np.array([.0750, -.1120, 1.0120]); q = p + np.array([.050 * math.cos(a_), -.012, .044 * math.sin(a_) + dz]); strip([p, (p + q) / 2, q], [.0050, .0170, .0030], .30, cl(0x2E6E38, .3, 60), fwd, k=.001)
    for dx, dz in ((0, 0), (-.012, .008), (-.004, -.012)): blob((.0720 + dx, -.1200, 1.0120 + dz), (.0085, .0085, .0085), 0xC02430, .001)
    build(room=True)

if __name__ == '__main__': globals()[os.path.splitext(os.path.basename(OUT))[0]]()
