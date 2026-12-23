"""
The town's river in clay (Christian, 2026-12-22: "remodel that entire river and the pond it leads to along with the ice ... add some detail to the sides
of the river too such as rocks"): snow banks, stepped shelf ice, rocks, logs and reeds from the falls to the pond, the pond's own ice, and the rock
face of the ridge the falls come over. The water and the bed are town_map.py's.
    blender -b --factory-startup --python blender/build_river.py -- [--out dir] [--preview prefix --only a,b --views a,b]
Writes clay_river.glb (town.tscn ClayRiver).
"""
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_rock import *
from town_map_ridge import RIVER, crest
RW, WY, IY, GY = 3.0, -.55, -.22, .12     # town_map.py: the river's half width, the water, the pond's ice, the ground
LC, LR = (55.0, -30.5), (12.0, 8.0)       # the pond (Blender y)
R2 = np.stack([RIVER[:, 0], -RIVER[:, 1]], 1); RS = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(R2, axis=0), axis=1))]); LEN = RS[-1]
SHOP = Shop('River')
def along(x, y, i0, i1):   # (signed lateral distance, + left of the flow; how far down the river) from the stretch i0..i1
    best = np.full(np.shape(x), 1e9); lat = best.copy(); s = np.zeros(np.shape(x))
    for i in range(i0, i1):
        a, b = R2[i], R2[i + 1]; e = b - a; L = math.hypot(*e); t = np.clip(((x - a[0]) * e[0] + (y - a[1]) * e[1]) / L ** 2, 0, 1); dx, dy = x - a[0] - e[0] * t, y - a[1] - e[1] * t; d = np.hypot(dx, dy); m = d < best
        best = np.where(m, d, best); lat = np.where(m, np.where(e[0] * dy - e[1] * dx > 0, d, -d), lat); s = np.where(m, RS[i] + L * t, s)
    return lat, s
def at(s, lat): i = min(int(np.searchsorted(RS, s, 'right')) - 1, len(R2) - 2); e = (R2[i + 1] - R2[i]) / (RS[i + 1] - RS[i]); p = R2[i] + e * (s - RS[i]); return p[0] - e[1] * lat, p[1] + e[0] * lat, math.degrees(math.atan2(e[1], e[0]))
def wob(s, sd): return .42 * np.sin(s * .61 + 1.7 * sd) + .26 * np.sin(s * 1.37 + sd) + .16 * np.sin(s * 2.9 + 2 * sd)
ICEC, ICED, ICEL = 0xCDE4F1, 0x8FBCD6, 0xEDF6FB
def bank(s0, s1):
    i0, i1 = max(0, np.searchsorted(RS, s0 - 3) - 1), min(len(R2) - 1, np.searchsorted(RS, s1 + 3) + 1); q = R2[i0:i1 + 1]
    box = (q[:, 0].min() - 6, q[:, 0].max() + 6, q[:, 1].min() - 6, q[:, 1].max() + 6)
    clip = lambda s: np.maximum(s0 - s, s - s1)
    def parts(x, y, z):
        lat, s = along(x, y, i0, i1); sd = np.sign(lat); w = np.abs(lat); g = 1 - ss(s, LEN - 9, LEN - 3) * 1.0   # the banks open out into the pond
        return w, s, sd, g
    def ice(x, y, z):   # two shelves, the lower one thin and reaching further, their edges swollen
        w, s, sd, g = parts(x, y, z); e1 = RW - .55 + wob(s, sd); e2 = RW - 1.25 + 1.2 * wob(s + 3, sd)
        a = smax(e1 - w, np.abs(z - (WY + .17)) - .085 - .03 * np.exp(-((w - e1 - .16) / .16) ** 2), .09); b = smax(e2 - w, np.abs(z - (WY + .045)) - .05, .05)
        return smax(smin(a, b, .05), np.maximum(clip(s), w - RW - 2.5), .01) + (1 - g) * .5
    def snow(x, y, z):   # the bank: heaped over the ice's back edge, up to the yards
        w, s, sd, g = parts(x, y, z); e = RW + .55 + .8 * wob(s + 9, sd); t = ss(w, e, e + 1.9)
        top = WY + .22 + (GY + .10 - WY - .22) * t ** .7 + .10 * np.sin(s * .9 + 2 * sd) * t * (1 - t) * 4 + .05 * noise(x, y, z * 0, 1.9); return smax(smax((z - top) * .8, (e - w) * .8, .22), np.maximum(w - RW - 2.95, clip(s)), .06) + (1 - g) * .5
    def cice(x, y, z): w, s, sd, g = parts(x, y, z); return mix(mix(mix(paint(len(x), ICEC), ICED, .75 * (1 - ss(z, WY, WY + .16))), ICEL, .8 * ss(noise(x, y, z * 0, 1.6), .1, .7) * ss(z, WY + .15, WY + .24)), ICED, .35 * ss(noise(x + 9, y, z * 0, 2.6), .35, .8))
    def csnow(x, y, z): return mix(mix(paint(len(x), SNOWB), SNOWC, ss(z, WY + .1, WY + .55)), 0xDCE6F2, .5 * ss(noise(x, y, z * 0, 1.1), .1, .8))
    return ice, snow, cice, csnow, (*box, WY - .25, GY + .5)
rng = random.Random(1222); ROCKS, TWIGS, REEDS, LOGS = [], [], [], []
CROSS = [(33.0, 2.0), (36.6, 41.3)]   # the two bridges' middles: only small stones under them
s = 2.0
while s < LEN - 5:
    for sd in (-1, 1):
        if rng.random() < .80:
            r = rng.choice((.16, .2, .26, .34, .45, .6, .78)); lat = sd * rng.uniform(RW - .8, RW + 1.2); x, y, _a = at(s + rng.uniform(-.4, .4), lat)
            if min(math.hypot(x - a, y - b) for a, b in CROSS) < 6.5: r = min(r, .24)
            ROCKS.append((x, y, WY + .10 + .30 * max(abs(lat) - RW, 0) + r * .12, r, s))
            for k in range(rng.randint(0, 3)): a = rng.uniform(0, tau); q = r * rng.uniform(.25, .5); ROCKS.append((x + math.cos(a) * (r + q * .8), y + math.sin(a) * (r + q * .8), WY + .10 + q * .2, q, s))
        if rng.random() < .24: x, y, _a = at(s, sd * (RW + rng.uniform(.1, .6))); REEDS.append((x, y, s))
    if rng.random() < .13 and min(math.hypot(at(s, 0)[0] - a, at(s, 0)[1] - b) for a, b in CROSS) > 7:   # a rock out in the stream, snow on its head
        x, y, _a = at(s, rng.uniform(-1.0, 1.0)); ROCKS.append((x, y, WY + .02, rng.uniform(.3, .5), s))
    s += 1.15
LOGS = [(17.0, 1, 38), (38.5, -1, -24), (66.0, 1, 21), (88.0, -1, 30)]   # (how far down, side, turned)
N = 4; CUTS = [LEN * i / N for i in range(N + 1)]
for i in range(N):
    def f(c, i=i):
        s0, s1 = CUTS[i] - .06, CUTS[i + 1] + .06; ice, snow, ci, cs, box = bank(s0, s1); c.P(ice, ci, box, .02); c.P(snow, cs, box, .05)
        mine = [(j, q) for j, q in enumerate(ROCKS) if CUTS[i] <= q[4] < CUTS[i + 1]]
        for j, q in mine: boulders(c, [q[:4]], j * 3, .5, .05)
        for x, y, s in REEDS:
            if CUTS[i] <= s < CUTS[i + 1]:
                for k in range(6):
                    a = k * 1.05 + x; h = .55 + .3 * h3(k, x, 0, 1); p = (x + .13 * math.cos(a), y + .13 * math.sin(a)); t = (p[0] + .16 * math.cos(a), p[1] + .16 * math.sin(a)); c.line([(*p, WY), (p[0], p[1], WY + h * .7), (*t, WY + h * 1.35)], .046, 0xB99A5A, .036)
                    if k % 2 == 0: c.rod((*t, WY + h * 1.32), (t[0] + .01, t[1], WY + h * 1.32 + .19), .07, 0x6B4227)
        for s, sd, turn in LOGS:
            if CUTS[i] <= s < CUTS[i + 1]:
                x, y, a = at(s, sd * (RW - .1))
                with c.at((x, y, WY + .30), ay=6 * sd, az=a + turn):
                    c.rod((-1.7, 0, 0), (1.5, 0, .05), .21, grain(0x75543A, 0x4C3524, 0, 26, .6), .16); c.rod((.5, 0, .05), (.95, .42, .38), .075, 0x65472F, .05); c.rod((-.6, 0, 0), (-.85, -.35, .3), .065, 0x65472F, .04); c.cyl((-1.72, 0, -.0), .01, .01, 0xC59A68)
                    c.P(lambda x, y, z: smax(np.hypot(y, (z - .13) * 1.3) - .19, np.abs(x) - 1.35 - .1 * np.sin(y * 9), .06) - .02 * noise(x, y, z, 7), SNOWC, (-1.5, 1.5, -.25, .25, 0, .34), .05)
    SHOP.piece('bank%d' % i, 12.0, 15000, (0, 0, 0, 0), vox=.0046, hide=lambda x, y, z, n: (z < WY - .16) & (n[:, 2] < -.5))(f)

# ---------------------------------------------------------------- the ridge's rock face, and the falls' own rocks
FX = 50.0
def foot(x): return 79.3 - (2.2 * np.sin(x * .07) + 1.3 * np.sin(x * .19 + 2)) * ss(np.abs(x - FX), 6, 12)
def face(x, y, z):
    near = 1 - ss(np.abs(x - FX), 5, 11); top = GY + crest(x) + .30 + .5 * near; v = y - foot(x) - 1.0 * near
    d = cliff(x, v, z, top, -.5, .15, 3, .42, 2); d = smax(d, v - 6.2, .3)
    d = smax(d, -np.maximum(np.maximum(np.abs(x - FX) - 1.9 - .2 * np.sin(y * 1.1), 4.42 - z), 0 * x - 9), .3)            # the stream's notch
    t = np.clip((4.77 - z) / 5.37, 0, 1); d = smax(d, -np.maximum(np.abs(x - FX) - 2.45 - .12 * np.sin(z * 2.1), y - (82.4 - 1.6 * np.sqrt(t) - 1.5 * t) - .8), .12)   # well behind town_map.py's curtain of water, all the way down (its middle hangs .37 back): the rock hid its top half
    return smax(d, -ell(x, y, z, (FX, 77.8, -.2), (4.9, 4.3, 3.4)), .5)                                                     # hollowed out behind the pool
for i, (a, b) in enumerate(((-19, 24), (24, 66), (66, 109))):
    def f(c, a=a, b=b, i=i):
        g = lambda x, y, z: np.maximum(face(x, y, z), np.maximum(a - x, x - b)); c.P(g, rocky(face, .10, .60, seed=2, size=(1.9, 1.7, 3.1), warm=.25), (a, b, 72, 90, -.7, 10.2), .05)
        sp = random.Random(50 + i); R = [(x := sp.uniform(a + 1, b - 1), float(foot(np.array(x))) - sp.uniform(.1, .9), sp.uniform(-.05, .25), sp.choice((.3, .45, .6, .9, 1.2))) for _ in range(26)]
        boulders(c, [q for q in R if abs(q[0] - FX) > 6.2], 70 + i * 30, .5, .06)
        if i == 1: boulders(c, [(FX - 5.0, 78.6, -.2, 1.25), (FX + 5.1, 78.9, -.2, 1.35), (FX - 3.6, 80.3, -.4, .8), (FX + 3.7, 80.5, -.4, .75), (FX - 5.6, 76.2, -.2, .7), (FX + 5.4, 76.1, -.1, .8), (FX + 4.2, 74.2, -.3, .5), (FX - 4.4, 74.0, -.3, .55), (FX - 2.5, 84.2, 4.6, .75), (FX + 2.6, 84.8, 4.7, .85), (FX - 2.7, 87.6, 4.6, .6), (FX + 2.5, 88.4, 4.6, .7)], 11, .5, .06); foam(c)
    SHOP.piece('face%d' % i, 24.0, 17000, (0, 0, 0, 0), vox=.0058, hide=lambda x, y, z, n: ((z < -.4) & (n[:, 2] < -.3)) | (n[:, 1] > .8))(f)
def foam(c):   # where the water lands, and the ice hung from the lip each side of it
    for k in range(9): x = -2.0 + k * .5; r = .34 + .14 * math.sin(k * 2.3); c.ball((FX + x, 79.15 - .25 * abs(math.sin(k * 1.7)), WY + .06), (r, r * .9, r * .72), 0xF5F9FC, .06, .02, 9)
    for k in range(6): x = -1.8 + k * .7; r = .2 + .07 * math.sin(k * 3.1); c.ball((FX + x, 78.3 - .3 * math.sin(k * 2.0), WY + .02), (r, r, r * .55), 0xF5F9FC, .05)
    for k in range(18):
        sd = -1 if k % 2 else 1; x = FX + sd * (2.25 + .24 * (k // 2) + .06 * math.sin(k * 5)); h = 1.1 + 2.6 * abs(math.sin(k * 1.9 + .6)); y = 80.6 + .10 * (k // 2) - .1 * math.sin(k)
        c.rod((x, y, 4.9), (x + .04, y - .1, 4.9 - h), .17, lambda x, y, z: mix(paint(len(x), 0xDCEDF6), ICED, .5 * ss(noise(x, y, z, 3), 0, 1)), .025, k=.06)

# ---------------------------------------------------------------- the pond
MOUTH, HOLE = (53.0, -25.8), (61.5, -33.5)
def q_(x, y): return np.hypot((x - LC[0]) / LR[0], (y - LC[1]) / LR[1])
def pond(c):
    edge = lambda x, y: q_(x, y) - 1.13 - .035 * np.sin(np.arctan2(y - LC[1], x - LC[0]) * 7) - .02 * np.sin(np.arctan2(y - LC[1], x - LC[0]) * 13 + 1)
    open_ = lambda x, y: np.hypot(x - MOUTH[0], (y - MOUTH[1]) * 1.1) - 3.7 - .35 * np.sin(np.arctan2(y - MOUTH[1], x - MOUTH[0]) * 5) - .2 * np.sin(np.arctan2(y - MOUTH[1], x - MOUTH[0]) * 11)
    def ice(x, y, z):
        o = np.minimum(open_(x, y), np.hypot(x - HOLE[0], y - HOLE[1]) - .42); d = smax(smax(edge(x, y) * 8, -o, .08), np.abs(z - (IY - .09)) - .10 - .045 * np.exp(-((o - .2) / .2) ** 2), .07); j, _ = cells(x + .5 * noise(x, y, z * 0, .7), y, z * 0 + 3.3, (3.4, 3.4, 9), 4)
        return d + .022 * (1 - ss(j, 0, .16))
    def cice(x, y, z):
        j, r = cells(x + .5 * noise(x, y, z * 0, .7), y, z * 0 + 3.3, (3.4, 3.4, 9), 4); q = mix(mix(paint(len(x), 0xB9D9EA), 0xA3CBE1, .8 * ss(r, .5, 1)), 0xE4F1F8, .85 * (1 - ss(j, .02, .2))); return mix(mix(q, ICEL, .7 * ss(noise(x, y, z * 0, .8), .25, .8)), ICED, 1 - ss(z, IY - .16, IY - .05))
    c.P(ice, cice, (40, 70, -41, -20, -.5, .05), .02)
    for a, b, r in ((-5, -2, 1.5), (3, 2.4, 1.2), (6, -3, 1.6), (-1, -5, 1.2), (-8, 1, 1.1), (8.6, 3.0, 1.1), (1.5, -1.8, .8), (-9.5, -2.6, 1.2), (10.2, -.5, 1.0)): c.P(lambda x, y, z, a=a, b=b, r=r: ell(x, y, z, (LC[0] + a, LC[1] + b, IY - .02), (r * 1.5, r * .95, .13)) - .02 * noise(x, y, z * 0, 2.6), SNOWC, (LC[0] + a - r * 1.7, LC[0] + a + r * 1.7, LC[1] + b - r * 1.2, LC[1] + b + r * 1.2, IY - .05, IY + .2), .06)
    c.torus((HOLE[0], HOLE[1], IY + .02), .52, .10, SNOWC, k=.05)
    sp = random.Random(9)
    for k in range(64):   # the shore: rocks, snow heaped behind them, reeds
        a = k / 64 * tau + sp.uniform(-.03, .03); q = sp.uniform(1.12, 1.24); x, y = LC[0] + LR[0] * q * math.cos(a), LC[1] + LR[1] * q * math.sin(a)
        if math.hypot(x - MOUTH[0], y - MOUTH[1]) < 4.6 or (abs(x - 62) < 3.6 and y > -26): continue   # the river's mouth, the dock's foot
        r = sp.choice((.2, .28, .38, .55, .75))
        c.P(lambda X, Y, Z, x=x, y=y: ell(X, Y, Z, (x, y, IY + .02), (1.1, 1.0, .30)) - .03 * noise(X, Y, Z * 0, 2.2), SNOWC, (x - 1.3, x + 1.3, y - 1.2, y + 1.2, IY - .1, IY + .45), .12)
        if sp.random() < .72: boulders(c, [(x, y, IY + .14, r)], 300 + k * 2, .5, .05)
        elif sp.random() < .7:
            for m in range(7): b = m * .9 + k; h = .6 + .3 * h3(m, k, 0, 1); p = (x + .2 * math.cos(b), y + .2 * math.sin(b)); t = (p[0] + .15 * math.cos(b), p[1] + .15 * math.sin(b)); c.line([(*p, IY), (p[0], p[1], IY + h * .8), (*t, IY + h * 1.4)], .046, 0xB99A5A, .036); (m % 2 == 0) and c.rod((*t, IY + h * 1.37), (*t, IY + h * 1.37 + .2), .072, 0x6B4227)
SHOP.piece('pond', 12.0, 18000, (0, 0, 0, 0), vox=.0050, hide=lambda x, y, z, n: (z < IY - .12) & (n[:, 2] < -.5))(pond)

VIEWS = {'falls': ((56, 66, 2.4), (50, 81, 1.8)), 'up': ((42, 60, 3.2), (36, 40, -.5)), 'main': ((35, 7, 3.4), (34, 30, -.5)), 'mouth': ((36, -6, 3.2), (42, -20, -.5)), 'pond': ((66, -18, 4), (53, -34, -.5)), 'ridge': ((20, 60, 4), (10, 82, 3)), 'close': ((38.5, 26, 1.0), (34, 31, -.5))}
if __name__ == '__main__': SHOP.build('clay_river', views=VIEWS)
