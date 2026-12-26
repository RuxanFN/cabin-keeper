"""
The balloon field past the carnival (godot/scripts/balloon_field.gd), in clay: four hot air balloons, their baskets and burners,
and what stands on the field. See fair_kit.py for how to run it.
A balloon is Envelope_<n> (its mouth's middle on the origin, 10.4 m across, 13 m tall), Basket (its floor's underside on the origin; the
mouth hangs at MOUTH over it) and Flame (at the burner). 
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fair_kit import *
K = Kit('Balloons'); part, bulbs = K.part, K.bulbs
MOUTH = 3.45

G = 16   # gores
PROF = [(.95, 0), (1.55, 1.1), (2.75, 3.0), (4.05, 5.2), (4.95, 7.4), (5.20, 9.2), (4.80, 10.9), (3.75, 12.2), (2.2, 13.0), (.0, 13.35)]
PZ = np.linspace(0, 13.35, 260); _c = curve([(r, z) for r, z in PROF], 24); PR = np.interp(PZ, _c[:, 1], _c[:, 0])
def cloth(col):
    def f(c):
        def d(x, y, z):
            r = np.hypot(x, y); R = np.interp(z, PZ, PR); s = np.interp(z, PZ, np.gradient(PR, PZ)); a = np.arctan2(y, x) * G / tau
            puff = .16 * np.sqrt(np.maximum(1 - (2 * (a % 1) - 1) ** 2, 0)) * ss(R, .6, 3.5)   # each gore swells between its tapes
            return np.maximum((np.abs(r - R - puff + .06) - .075) / np.sqrt(1 + np.minimum(s * s, 30)), -z)
        c.P(d, col, (-5.45, 5.45, -5.45, 5.45, 0, 13.6), .01)
        c.torus((0, 0, .05), .95, .09, 0x6A4A34, k=.02); c.lathe([(0, 13.22), (.9, 13.12), (.9, 13.24), (0, 13.42)], 0x7A5238, r=.03)
    return f
gore = lambda x, y: np.arctan2(y, x) * G / tau
def ch(q, cond, h): return np.where(cond[:, None], rgb(h), q)
def seam(q, x, y, z): return mix(q, 0x3A2A24, .35 * (np.abs(gore(x, y) % 1 - .5) > .485))
def sunrise(x, y, z):   # red, gold and cream gores, a gold band
    i = np.floor(gore(x, y)) % 4; q = paint(len(x), RED); q = ch(q, i == 1, GOLD); q = ch(q, i == 2, WHITE); q = ch(q, i == 3, GOLD); q = ch(q, np.abs(z - 7.2) < .75, WHITE); q = ch(q, np.abs(z - 7.2) < .55, RED); return seam(ch(q, z < 1.3, RED2), x, y, z)
def pines(x, y, z):   # deep green and cream, a ring of pines on snow
    q = paint(len(x), GREENF); q = ch(q, z > 9.8, 0x3E6E4A); u = (np.arctan2(y, x) * 8 / tau) % 1 - .5; b = (z > 4.4) & (z < 8.8); q = ch(q, b, WHITE); h = (z - 5.3) / 2.9; t = (h > 0) & (h < 1) & (np.abs(u) * 3.9 < (1 - h) * .92 * (.62 + .38 * (1 - (h * 3) % 1))); q = ch(q, t, 0x2E5A3C); q = ch(q, (z > 4.4) & (z < 5.3) & (np.abs(u) < .035), 0x7A5238); q = ch(q, (np.abs(z - 4.4) < .16) | (np.abs(z - 8.8) < .16), RED); return seam(ch(q, z < 1.3, 0x2E5A3C), x, y, z)
def quilt(x, y, z):   # a patchwork of diamonds in blue, teal, pink and cream
    a = gore(x, y); v = z / 1.35; i, j = np.floor(a + v), np.floor(a - v); h = (i * 3 + j * 5) % 5; q = paint(len(x), NAVY)
    for k, col in ((1, 0x6FA6BE), (2, WHITE), (3, PINK), (4, TEAL)): q = ch(q, h == k, col)
    return ch(q, z < 1.3, NAVY)
def stars(x, y, z):   # night blue to violet, gold stars and a moon
    q = mix(paint(len(x), 0x5B3F74), 0x24365E, ss(z, 2, 10)); a = np.arctan2(y, x)
    for n in range(40):
        g = random_(n); A_, Z_ = n * 2.39996, 2.2 + 9.2 * g; R = np.interp(z, PZ, PR); u, w = ((a - A_ + pi) % tau - pi) * R, z - Z_; r = np.hypot(u, w); t = np.arctan2(u, w); s = (.30 + .22 * random_(n + 90)); q = ch(q, r < s * (.42 + .58 * np.abs(((t * 5 / tau) % 1) - .5) * 2) , 0xF6D272)
    R = np.interp(z, PZ, PR)
    for A_ in (-pi / 2, pi / 2): u, w = ((a - A_ + pi) % tau - pi) * R, z - 7.6; q = ch(q, np.hypot(u, w) < 1.75, 0x34507A); q = ch(q, (np.hypot(u, w) < 1.45) & (np.hypot(u - .62, w - .30) > 1.25), 0xFBE9B4)
    q = ch(q, np.abs(z - 2.0) < .18, GOLD); return seam(ch(q, z < 1.3, 0x3C2A54), x, y, z)
def random_(n): return abs(math.sin(n * 12.9898 + 4.1) * 43758.5453) % 1
for nm, col in (('Sunrise', sunrise), ('Pines', pines), ('Quilt', quilt), ('Stars', stars)): part('Envelope_' + nm, 9, 7000, .0040)(cloth(col))

@part('Basket', 2.2, 5200, .0036)
def _(c):   # 1.7 by 1.4, waist high; the burner over the middle on four canes, ropes up to the mouth's ring
    X, Y, H = .85, .70, 1.12
    def weave(x, y, z): u = np.where(np.abs(x) / X > np.abs(y) / Y, y, x); return np.sin(u * 62) * np.sin(z * 62 + pi * (np.floor(u * 62 / pi) % 2))
    ring = lambda x, y, z: soft([np.abs(x) - X + .16, np.abs(y) - Y + .16], .16)
    c.P(lambda x, y, z: smax(np.abs(ring(x, y, z) + .035) - .035 - .010 * weave(x, y, z), np.maximum(.06 - z, z - H), .01), lambda x, y, z: mix(paint(len(x), 0xC08A4E), 0x7E5228, .55 * ss(-weave(x, y, z), -.2, .8)), (-X - .05, X + .05, -Y - .05, Y + .05, .05, H), .004)
    c.P(lambda x, y, z: np.hypot(ring(x, y, z) + .035, z - H) - .062, wood(0x7A4630, 0x5A3020, 9, .4), (-X - .08, X + .08, -Y - .08, Y + .08, H - .08, H + .08), .006)
    c.P(lambda x, y, z: smax(ring(x, y, z) + .02, np.abs(z - .07) - .05, .02), oak(0), (-X, X, -Y, Y, 0, .13), .004); [c.rod((-X + .1, g * .45, .02), (X - .1, g * .45, .02), .045, oak(0)) for g in (-1, 1)]
    for i, j in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
        c.rod((i * .74, j * .59, .2), (i * .50, j * .40, 2.20), .030, wood(0x7A4630, 0x5A3020, 9, .4), .026); c.rod((i * .50, j * .40, 2.20), (i * .66, j * .66, MOUTH + .06), .012, 0xC9A66A)
        c.line([(i * (X + .02), j * .30, H - .02), (i * (X + .06), j * .33, H - .35), (i * (X + .03), j * .30, H - .60)], .022, 0xC9A66A)
        c.ball((i * (X + .11), j * .52, .52), (.10, .15, .20), lumpy(0xCDB98C, 0xA08A5E, .4, 20), .02, .004); c.line([(i * (X + .03), j * .52, H), (i * (X + .10), j * .52, .74)], .014, 0xC9A66A)
    for a, b in (((-.50, -.40), (.50, -.40)), ((.50, -.40), (.50, .40)), ((.50, .40), (-.50, .40)), ((-.50, .40), (-.50, -.40))): c.rod((*a, 2.20), (*b, 2.20), .028, IRON)
    c.rod((-.50, 0, 2.20), (.50, 0, 2.20), .024, IRON); [(c.lathe([(0, 2.14), (.10, 2.14), (.13, 2.34), (.10, 2.46), (.075, 2.46), (.075, 2.36), (0, 2.36)], BRASS, (g * .17, 0, 0), r=.010), c.torus((g * .17, 0, 2.40), .115, .014, 0xA05A34)) for g in (-1, 1)]
    c.rod((.0, .0, 2.18), (.0, .0, 1.98), .012, IRON); c.ball((0, 0, 1.96), .032, RED); c.cyl((-.58, .42, .12), .13, .66, 0xB8BCBE, .04); c.cyl((.58, .42, .12), .13, .66, 0xB8BCBE, .04)   # the gas bottles in the back corners
def flames():   # two tongues, painted as light
    V, F, C = [], [], []; n = 14; P = [(.030, 0), (.075, .12), (.095, .30), (.075, .56), (.040, .84), (.0, 1.12)]; H_ = (0x6FA8FF, 0xFFE9A8, 0xFFC860, 0xFF9A3C, 0xFF7A2A, 0xFF5A1E)
    for g in (-1, 1):
        b = len(V)
        for k, (r, z) in enumerate(P):
            for i in range(n): a = i * tau / n; w = 1 + .10 * math.sin(3 * a + z * 7); V.append((g * .17 + r * w * math.cos(a), r * w * math.sin(a), z)); C.append((*rgb(H_[k]), 0))
        F += [(b + k * n + i, b + k * n + (i + 1) % n, b + (k + 1) * n + (i + 1) % n, b + (k + 1) * n + i) for k in range(len(P) - 1) for i in range(n)]
    o = mesh_of('flame', V, F); o.data.shade_smooth(); a = o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', np.array(C, np.float32).ravel()); o.data.materials.append(lampmat()); return o

def tone_(c, t): return sum(int(max(0, min(255, ((c >> s) & 255) * t))) << s for s in (16, 8, 0))
@part('Mat', 3.2, 1500, .0034)
def _(c):   # the round boards a basket stands on, trodden clear; its target painted on; top at .10
    def col(x, y, z): r = np.hypot(x, y); q = woody(paint(len(x), 0xA87A4C), x, y, z); q = np.where((np.abs(r - 1.85) < .13)[:, None], rgb(RED), q); return np.where((np.abs((y / .26) % 1 - .5) > .47)[:, None], q * .55, q)
    c.P(lambda x, y, z: smax(np.hypot(x, y) - 2.25, np.abs(z + .10) - .20, .03), col, (-2.3, 2.3, -2.3, 2.3, -.3, .1), .01)
    for i in range(18): a = i * tau / 18; c.ball((2.56 * math.cos(a), 2.56 * math.sin(a), .0), (.46, .46, .06 + .02 * math.sin(i * 7)), snowy, .10)
@part('Stake', 1.4, 380, .0034)
def _(c): c.rod((0, 0, -.2), (0, 0, .42), .045, oak(2), .040); c.torus((0, 0, .32), .052, .016, 0xC9A66A); c.torus((0, 0, .35), .052, .016, 0xC9A66A); c.ball((0, 0, .0), (.16, .14, .06), snowy, .03)
@part('Guy', 2.6, 260, .0034)
def _(c): c.rod((0, 0, 0), (0, 2.3, 0), .017, 0xC9A66A)   # a line from a stake to the basket, 2.3 long along +Y (Godot -Z)
@part('WindPole', 4.2, 700, .0034)
def _(c): c.rod((0, 0, -.3), (0, 0, 5.6), .070, cream(), .045); c.ball((0, 0, 5.68), .10, RED); c.cyl((0, 0, -.2), .24, .30, stony(0x8E8880, 0x6C6862), .05); c.ball((0, 0, .06), (.32, .30, .08), snowy, .05)
@part('Sock', 2, 500, .0034)
def _(c): c.torus((.02, 0, 0), .20, .016, IRON, axis=0); c.P(lambda x, y, z: smax(np.abs(np.hypot(y, z + .05 * x * x) - (.20 - .055 * x)) - .016, np.maximum(-x, x - 1.7), .01), lambda x, y, z: np.where((np.floor(x / .34) % 2 == 0)[:, None], rgb(0xD8602C), rgb(WHITE)), (0, 1.72, -.36, .22, -.36, .22), .004)
@part('Hut', 4.6, 7600, .0034)
def _(c):   # where you ask for a ride: a small shuttered office, its counter to -Y
    W, D, Z = 1.75, 1.35, 2.35; b = lambda col, ax: lambda x, y, z: mix(wood(col, tone_(col, .82), 3, .35)(x, y, z), tone_(col, .55), .75 * (np.abs(((x, y)[ax] / .22) % 1 - .5) > .455))
    c.box((0, 0, -.4), (2 * W + .2, 2 * D + .2, .56), stony(0x8E8880, 0x6C6862), .05); col = 0x3C6A8E
    c.box((0, D - .05, .1), (2 * W, .10, Z), b(col, 0), .02); [c.box((g * (W - .05), 0, .1), (.10, 2 * D, Z), b(col, 1), .02) for g in (-1, 1)]; c.box((0, -D + .05, .1), (2 * W, .10, .92), b(col, 0), .02); c.box((0, -D + .05, 2.12), (2 * W, .10, .34), b(col, 0), .02)
    [c.box((g * (W - .20), -D + .05, 1.0), (.40, .10, 1.15), b(col, 0), .02) for g in (-1, 1)]; [c.box((g * (W - .40), -D + .02, 1.0), (.10, .16, 1.16), cream(), .02) for g in (-1, 1)]; c.box((0, -D - .08, 1.0), (2.8, .52, .07), oak(0), .025); c.box((0, -D + .0, 2.10), (2.9, .16, .11), cream(), .02)
    [c.box((g * (W - .03), s * (D - .03), .1), (.16, .16, Z), cream(), .03) for g in (-1, 1) for s in (-1, 1)]
    T = .55; top = lambda x: Z + .10 + (W - np.abs(x)) * T
    [c.slab([(-W + .02, Z), (W - .02, Z), (0, Z + .06 + W * T)], .10, b(col, 0), (0, s * (D - .05), .04), .01) for s in (-1, 1)]
    c.P(lambda x, y, z: smax(np.abs(z - top(x) - .02) * .876 - .05, np.maximum(np.abs(x) - W - .34, np.abs(y) - D - .36), .02), lambda x, y, z: mix(wood(0x7A3A30, 0x5A2822, 4, .4)(x, y, z), 0x3E1C18, .6 * (np.abs((x / .30) % 1 - .5) > .45)), (-W - .36, W + .36, -D - .38, D + .38, Z - .20, Z + 1.2), .01)
    c.P(lambda x, y, z: smax(np.abs(z - top(x) - .14) * .876 - .075 - .025 * noise(x, y, z * 0, 3), np.maximum(np.abs(x) - W - .24, np.abs(y) - D - .30), .07), snowy, (-W - .3, W + .3, -D - .36, D + .36, Z - .10, Z + 1.4), .03)
    c.box((0, -D - .42, 2.62), (2.45, .08, .62), gold(), .04); c.box((0, -D - .455, 2.68), (2.33, .05, .50), red(), .03); c.text('BALLOON RIDES', (0, -D - .48, 3.005), .165, WHITE, .02); c.text('5 COINS', (0, -D - .48, 2.775), .115, GOLD, .02)
    c.box((-.85, D - .22, 1.2), (1.2, .26, .05), oak(0), .012); [c.box((-1.25 + i * .15, D - .22, 1.25), (.10, .20, .26 + .03 * (i % 3)), (RED, NAVY, GOLD, GREENF)[i % 4], .01) for i in range(5)]
    c.box((.62, D - .115, 1.18), (1.15, .03, .80), 0xE8D8B0, .01); c.line([(.15, D - .14, 1.32), (.45, D - .14, 1.70), (.80, D - .14, 1.50), (1.05, D - .14, 1.85)], .014, RED); c.box((-1.0, -D - .02, 1.07), (.22, .16, .10), BRASS, .02)
bulbs('Hut', [(x, -1.35 - .47, 2.56, .035, WARM, i % 4 / 4) for i, x in enumerate(np.linspace(-1.15, 1.15, 9))] + [(0, 0, 2.30, .09, WARM, 0)])
@part('Crate', 1.6, 900, .0036)
def _(c):   # two gas bottles in a crate
    for z in (.04, .30): [c.box((0, g * .30, z), (.90, .04, .20), oak(0), .012) for g in (-1, 1)]; [c.box((g * .43, 0, z), (.04, .60, .20), oak(1), .012) for g in (-1, 1)]
    c.box((0, 0, 0), (.86, .58, .05), oak(0), .01); [(c.cyl((g * .21, 0, .05), .17, .74, 0xB8BCBE, .06), c.cyl((g * .21, 0, .78), .07, .09, BRASS, .015), c.torus((g * .21, 0, .60), .172, .012, RED)) for g in (-1, 1)]; c.ball((.30, .02, .50), (.10, .24, .05), snowy, .02)
@part('Folded', 2.4, 1100, .0036)
def _(c):   # a spare bag rolled up in its canvas, straps round it
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .30), (.75, .42, .30), .24) - .018 * noise(x, y, z, 9), lambda x, y, z: np.where((np.abs(x) > .62)[:, None], np.where((np.sin(np.arctan2(z - .3, y) * 5) > 0)[:, None], rgb(RED), rgb(GOLD)), lumpy(0xCDB98C, 0xA08A5E, .5, 9)(x, y, z)), (-.80, .80, -.48, .48, -.02, .64), .01); [c.P(lambda x, y, z, g=g: np.maximum(np.abs(rbox(x, y, z, (0, 0, .30), (.75, .42, .30), .24) - .012) - .018, np.abs(x - g * .36) - .035), 0x6A4526, (g * .36 - .05, g * .36 + .05, -.48, .48, -.04, .66), .004) for g in (-1, 1)]; c.ball((-.1, .04, .60), (.46, .28, .07), snowy, .05)
@part('Step', 1.4, 500, .0036)
def _(c): c.box((0, 0, 0), (.80, .62, .24), oak(0), .02); c.box((0, .15, .24), (.80, .32, .24), oak(0), .02)
AT.update({'Envelope_Sunrise': (0, 0, MOUTH + .1), 'Basket': (0, 0, .1), 'Envelope_Pines': (13, 0, 2), 'Envelope_Quilt': (26, 0, 2), 'Envelope_Stars': (39, 0, 2), 'Mat': (0, 0, 0), 'Stake': (3, -3, 0), 'Guy': (3, -3.5, 0), 'WindPole': (6, -14, 0), 'Sock': (6.05, -14, 5.2), 'Hut': (10, -14, 0), 'Crate': (13.5, -14, 0), 'Folded': (15.5, -14, 0), 'Step': (0, -1.0, .1), 'Flame': (0, 0, 2.6)})
K.extra = {'Flame': flames}
K.build('carnival_balloons', 2048, {'all': ((14, -46, 12), (18, 0, 7)), 'basket': ((-2.8, -3.8, 2.5), (0, 0, 1.4)), 'in': ((0, .5, 1.75), (0, -1, 3.2)), 'hut': ((8, -20, 2), (10, -14, 1.6)), 'props': ((14, -18, 1.6), (13, -14, .6)), 'stars': ((39, -18, 5), (39, 0, 8.5))})
