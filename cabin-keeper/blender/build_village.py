"""
The fishing village below the lookout in clay (Christian, 2026-12-22: "overhaul the entire fishing village area to clay style ... add models to fill
empty space and add life"): log cabins, the sauna, everything in the yards and on the shore, the two bridges, and a dozen new things. build_road.py says
where each stands (PropAt_v<kind>); mountain_road.gd plants V_<kind> there, in place of the old roadside.glb one of that name. Footprints and doors are the old ones'.
    blender -b --factory-startup --python blender/build_village.py -- [--out dir] [--preview prefix [--only a,b] [--views 0,1]]
Writes clay_village.glb: V_<kind> (an empty: V_<kind>Clay, V_<kind>Glow, Smoke marks), all on one baked map.
"""
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *
from clay_rock import boulders, carve, rocky, SNOWC
KIND = {}
def kind(name, S, tris, vox=.0044, smoke=None):
    def reg(f): KIND[name] = (S, tris, vox, smoke, f); return f
    return reg
WARM, EMB = 0xFFC56B, 0xFF7A30
LOGS = {'log': (0x8A6240, 0x5C3D26, 0xD3A873), 'honey': (0xB0854F, 0x7C5832, 0xE2BC84), 'stain': (0x6B4B38, 0x432D21, 0xC79A6B), 'falu': (0x9C3428, 0x6B211A, 0xD8A77A)}
oak, pale, iron, char = grain(0x7E5638, 0x523622, 0, 30, .5), grain(0xB4875A, 0x80582F, 0, 30, .5), wood(0x34373A, 0x1E2022, 9, .5), 0x2A2624
def tim(ax, h=0x7E5638, d=0x523622): return grain(h, d, ax, 30, .5)
def stone(x, y, z): return mix(mix(paint(len(x), 0x8D8C90), 0x5E5F68, .8 * ss(noise(x, y, z, 5), -.1, .8)), 0xAAA59C, .5 * ss(noise(x + 3, y, z, 3), .2, .9))
def snow(c, x, y, z, rx, ry, rz): c.P(lambda X, Y, Z: ell(X, Y, Z, (x, y, z), (rx, ry, rz)) - .12 * rz * noise(X, Y, Z, 2.2 / max(rx, ry)), SNOWC, (x - rx * 1.1, x + rx * 1.1, y - ry * 1.1, y + ry * 1.1, z - rz * 1.1, z + rz * 1.2), .05)
def rsnow(c, z, a, b, h):   # a quilt of snow on a roof board, its edges drooping in waves
    c.P(lambda X, Y, Z: smax(smax(np.abs(Z - z - .02 * noise(X, Y, Z * 0, 3)) - h * .75, np.abs(X) - a - .03 * np.sin(Y * 6), h * .8), np.abs(Y) - b - .03 * np.sin(X * 6.5), h * .8), SNOWC, (-a - .1, a + .1, -b - .1, b + .1, z - h, z + h * 1.2), .02)
def cap_(c, x, y, z, r): c.ball((x, y, z), (r, r, r * .55), SNOWC, .02)
def post(c, x, y, z0, z1, r, col=None, cap=True): c.rod((x, y, z0), (x, y, z1), r, col or tim(2)); cap and cap_(c, x, y, z1 + r * .7, r * 1.15)
def plank(c, x, y, z, a, b, h, col=None, r=.018): c.box((x, y, z), (a, b, h), col or tim(0 if a > b else 1), r)
def fish(c, x, y, z, L, col=0x8FA3A8, up=False, az=0):   # a plump fish, nose along +x (or hanging by its tail)
    with c.at((x, y, z), ay=90 if up else 0, az=az): c.ball((0, 0, 0), (L * .5, L * .13, L * .2), lambda X, Y, Z: mix(paint(len(X), col), 0xE8E6D8, ss(-Z, 0, L * .12)), .02); c.slab([(-L * .42, 0), (-L * .68, L * .17), (-L * .60, 0), (-L * .68, -L * .17)], L * .07, col, r=.01, k=.02); c.ball((L * .33, -L * .1, L * .05), L * .035, char); c.ball((L * .33, L * .1, L * .05), L * .035, char)
def lamp(c, g, x, y, z, s=1.0): c.cyl((x, y, z - .13 * s), .095 * s, .03 * s, iron); c.lathe([(0, 0), (.13 * s, 0), (.03 * s, .10 * s), (0, .10 * s)], iron, (x, y, z + .10 * s), .008); [c.rod((x + .075 * s * math.cos(a), y + .075 * s * math.sin(a), z - .11 * s), (x + .075 * s * math.cos(a), y + .075 * s * math.sin(a), z + .11 * s), .012 * s, iron) for a in (.8, 2.4, 3.9, 5.5)]; cap_(c, x, y, z + .20 * s, .09 * s); g.cyl((x, y, z - .10 * s), .062 * s, .19 * s, WARM)
def barrel(c, x, y, z, r, h, col=None, lid=True):
    c.lathe([(0, 0), (r * .84, 0), (r, h * .5), (r * .84, h), (0, h)], col or tim(2), (x, y, z), .015, ribs=14, rib=.012); [c.torus((x, y, z + h * t), r * q, .018, iron) for t, q in ((.16, .92), (.84, .92))]; lid and snow(c, x, y, z + h + .02, r * .88, r * .88, .10)
def crate(c, x, y, z, a, b, h, az=0, fill=None):
    with c.at((x, y, z), az=az):
        for t in (0, 1, 2): [plank(c, 0, s * b / 2, h * (.04 + t * .33), a, .035, h * .27, tim(0, 0xB4875A, 0x80582F)) for s in (-1, 1)]; [plank(c, s * a / 2, 0, h * (.04 + t * .33), .035, b, h * .27, tim(1, 0xA97C50, 0x80582F)) for s in (-1, 1)]
        c.box((0, 0, 0), (a * .96, b * .96, h * .55), 0x4A3524, .01); fill and fill(c, a, b, h * .6)
def logpile(c, x0, x1, y, z, rows, r=.085, L=.5, axis='y', snowy_=True):   # split logs, their ends showing
    for k in range(rows):
        t = x0 + (k % 2) * r
        while t < x1 - (k % 2) * r * .5:
            q = r * (.86 + .2 * h_(t, k)); p, e = ((t, y - L / 2, z + r + k * r * 1.72), (t, y + L / 2, z + r + k * r * 1.72)) if axis == 'y' else ((y - L / 2, t, z + r + k * r * 1.72), (y + L / 2, t, z + r + k * r * 1.72)); ax = 1 if axis == 'y' else 0; m = y
            c.rod(p, e, q, lambda X, Y, Z, ax=ax, m=m: mix(tim(ax, 0x86603F, 0x54391F)(X, Y, Z), 0xDDB685, ss(np.abs((X, Y)[ax] - m), L / 2 - .01, L / 2 + .03)), k=.012); t += r * 2.02
    if snowy_: (snow(c, (x0 + x1) / 2, y, z + rows * r * 1.75 + .03, (x1 - x0) / 2 + .05, L * .52, .12) if axis == 'y' else snow(c, y, (x0 + x1) / 2, z + rows * r * 1.75 + .03, L * .52, (x1 - x0) / 2 + .05, .12))
def h_(a, b): v = math.sin(a * 91.7 + b * 37.3) * 43758.5; return v - math.floor(v)

# ---------------------------------------------------------------- cabins
PIT = .25
def window(c, g, x, z, y, w, sh, side=0):   # in a wall whose outside faces -Y at y (side: turned about the cabin's middle by at())
    h = .66; g.box((x, y - .015, z - h / 2 + .04), (w - .10, .05, h - .08), WARM, .012)
    for a in (-1, 1): c.box((x + a * w / 2, y - .03, z - h / 2 - .02), (.075, .12, h + .04), 0xEADFC8, .018)
    for a in (-1, 1): c.box((x, y - .03, z + a * h / 2 - .035), (w + .10, .12, .075), 0xEADFC8, .018)
    c.box((x, y - .045, z - h / 2), (.035, .05, h), 0xEADFC8, .01); c.box((x, y - .045, z - .018), (w, .05, .035), 0xEADFC8, .01); snow(c, x, y - .09, z - h / 2 - .02, w / 2 + .06, .10, .07)
    if sh:
        for a in (-1, 1):
            X = x + a * (w / 2 + .20); c.box((X, y - .02, z - h / 2), (.27, .06, h), sh, .02)
            for t in (-.2, .2): c.box((X, y - .05, z + t - .03), (.24, .04, .06), sh, .012)
            with c.at((X, y - .05, z), ay=32 * a): c.box((0, 0, -.22), (.05, .04, .44), sh, .012)
        c.box((x, y - .16, z - h / 2 - .22), (w + .06, .20, .17), sh, .02); [c.lathe([(0, 0), (.055, 0), (0, .17)], 0x3F6B45, (x + t * w, y - .17, z - h / 2 - .06), .012) for t in (-.36, -.13, .12, .35)]; snow(c, x, y - .17, z - h / 2 - .045, w / 2, .10, .045)
def cabin(c, g, W, D, WH, pitch, tone='log', side_door=False, shed=False, porch=False, chs=1, sh=None, roof=(0x5E4634, 0x3C2C20), trim=0x5C3D26, extras=(), pipe=False, seed=1):
    a, b, e = LOGS[tone]; tn = math.tan(math.radians(pitch)); top = .2 + round(WH / PIT) * PIT; P2 = math.pi / PIT
    def logc(ax, off, half):
        G = tim(ax, a, b)
        def f(x, y, z): n = np.floor((z - off) / PIT); t = (x, y)[ax]; q = mix(G(x, y, z), b, .45 * (h3_(n, seed + ax) > .6)); q = mix(q, 0xE9EEF4, .0); return mix(q, e, ss(np.abs(t), half + .20, half + .26))
        return f
    from clay_rock import h3 as h33
    h3_ = lambda n, s: h33(n, s, 0, 1)
    def wall(ax, off, half, at):   # one pair of walls: round logs lying along ax, their ends poking past the corners
        def d(x, y, z): t, u = ((x, y) if ax == 0 else (y, x)); r = np.abs(((z - off) / PIT) % 1 - .5) * PIT; return np.maximum(np.hypot(np.abs(np.abs(u) - at), r) - .142, np.abs(t) - half - .27 - .03 * np.sin(np.floor((z - off) / PIT) * 2.3 + np.sign(u)))
        m = (half + .32, at + .16) if ax == 0 else (at + .16, half + .32); c.P(d, logc(ax, off, half), (-m[0], m[0], -m[1], m[1], .16, top + .02), .012)
    c.box((0, 0, .15), (W - .02, D - .02, top - .15), b, .02); wall(0, .2, W / 2, D / 2); wall(1, .2 + PIT / 2, D / 2, W / 2)
    st = lambda x, y, z: rbox(x, y, z, (0, 0, -.05), (W / 2 + .2, D / 2 + .2, .30), .06) + carve(x, y, z, (.42, .42, .3), .035, .05, 4); c.P(st, stone, (-W / 2 - .3, W / 2 + .3, -D / 2 - .3, D / 2 + .3, -.38, .30), .03)
    R = lambda x: top + (W / 2 - np.abs(x)) * tn; cs = math.cos(math.radians(pitch)); rz = top + W / 2 * tn; ex, ey = W / 2 + .45, D / 2 + .42
    c.P(lambda x, y, z: np.maximum(np.maximum((z - R(x)) * cs, np.abs(y) - D / 2 - .02 + .018 * (np.abs(((x + 50) / .22) % 1 - .5) > .46)), top - .05 - z), tim(2, a, b), (-W / 2 - .1, W / 2 + .1, -D / 2 - .05, D / 2 + .05, top - .06, rz), .01)   # gables
    c.P(lambda x, y, z: smax(smax(np.abs((z - R(x)) * cs - .06) - .055, np.abs(x) - ex, .02), np.abs(y) - ey, .02), wood(*roof, 7, .5), (-ex, ex, -ey, ey, top - .5, rz + .25), .01)
    sn = lambda x, y, z: smax(smax(np.abs((z - R(x)) * cs - .20 - .02 * noise(x, y, z * 0, 2.6)) - .105 - .03 * noise(x, y, z * 0, 1.4), np.sqrt(x * x + .02) - ex - .07 - .045 * np.sin(y * 4.3 + np.sign(x)) - .03 * np.sin(y * 9.1), .11), np.abs(y) - ey - .02 - .04 * np.sin(x * 5), .11)
    c.P(sn, SNOWC, (-ex - .2, ex + .2, -ey - .12, ey + .12, top - .55, rz + .55), .04)
    for s in (-1, 1):   # barge boards, icicles
        for t in (-1, 1): c.P(lambda x, y, z, s=s, t=t: np.maximum(np.maximum(np.abs((z - R(x)) * cs + .02) - .10, np.abs(y - s * (D / 2 + .43)) - .035), np.maximum(-x * t, np.abs(x) - ex - .02)), trim, (min(0, t * (ex + .05)), max(0, t * (ex + .05)), s * (D / 2 + .43) - .05, s * (D / 2 + .43) + .05, top - .62, rz + .15), .01)
        y = -ey + .15; k = 0
        while y < ey: L = .12 + .34 * h_(k, seed + s) ** 2; c.rod((s * (ex + .02), y, top - .45 * tn + .02), (s * (ex + .02), y, top - .45 * tn - L), .034, 0xD6EAF6, .010, k=.02); y += .22 + .16 * h_(k, 3); k += 1
    c.rod((0, -ey, rz + .16), (0, ey, rz + .16), .05, tim(1, b, 0x3C2C20))
    if pipe: x = chs * W / 4; c.rod((x, .3, top + W / 4 * tn - .1), (x, .3, rz + .72), .095, iron); c.lathe([(0, 0), (.21, 0), (.03, .13), (0, .13)], iron, (x, .3, rz + .78), .01); cap_(c, x, .3, rz + .92, .15)
    else:
        x = chs * (W / 2 + .24); ct = rz + .72; f = lambda X, Y, Z, x=x: rbox(X, Y, Z, (x, 0, ct / 2 - .15), (.24, .33, ct / 2 + .15), .05) + carve(X, Y, Z, (.34, .34, .25), .03, .05, 9); c.P(f, stone, (x - .32, x + .32, -.42, .42, -.35, ct + .05), .02); c.box((x, 0, ct), (.60, .80, .09), stone, .025); snow(c, x, 0, ct + .09, .28, .38, .10)
    z = .2 + WH * .53
    if side_door: window(c, g, -W / 4, z, -D / 2 - .13, .7, sh); window(c, g, W / 4, z, -D / 2 - .13, .7, sh); dr = ((-W / 2 - .13, 0, 0), -90)
    else: window(c, g, W / 4 + .12, z, -D / 2 - .13, .75, sh); dr = ((-W / 4 + .05, -D / 2 - .13, 0), 0)
    with c.at((0, 0, 0), az=180), g.at((0, 0, 0), az=180): window(c, g, 0, z, -D / 2 - .13, .7, None)
    if not side_door:
        with c.at((0, 0, 0), az=-90), g.at((0, 0, 0), az=-90): window(c, g, 0, z, -W / 2 - .13, .6, None)
    with c.at(dr[0], az=dr[1]), g.at(dr[0], az=dr[1]):   # the door, its lamp, what stands by it
        c.box((0, 0, .16), (.92, .10, 1.98), trim if tone != 'falu' else 0xEADFC8, .02); c.P(lambda x, y, z: rbox(x, y, z, (0, -.045, 1.12), (.39, .05, .90), .02) + .014 * (np.abs((x / .195) % 1 - .5) > .44), sh or 0x7A3B2A, (-.4, .4, -.1, .01, .2, 2.05), .008); c.ball((.29, -.11, 1.08), .04, 0xD8A544); [c.box((-.12, -.10, h), (.5, .03, .06), iron, .01) for h in (.5, 1.62)]
        c.box((0, -.38, -.12), (1.15, .58, .27), stone, .05); snow(c, .12, -.52, .15, .50, .16, .05); c.rod((-.66, .05, 1.86), (-.66, -.12, 1.86), .02, iron); lamp(c, g, -.66, -.14, 1.70)
        if 'wreath' in extras: c.torus((0, -.12, 1.56), .19, .062, wood(0x3F6B45, 0x274A30, 22, .6), 1); [c.ball((s * .06, -.18, 1.37), (.062, .035, .045), 0xC0392B) for s in (-1, 1)]; [c.ball((.19 * math.cos(q), -.175, 1.56 + .19 * math.sin(q)), .024, 0xC0392B) for q in (.4, 1.6, 2.7)]
        if 'skis' in extras:
            for k in (0, 1): X = .74 + k * .17; c.line([(X, -.30, .0), (X, -.08, 1.55), (X, -.10, 1.78)], .038, (0xC0392B, 0xC0392B)[k], .03); c.box((X, -.24, .78), (.10, .07, .12), char, .015)
            c.rod((1.10, -.28, 0), (1.06, -.05, 1.35), .018, iron); c.torus((1.095, -.26, .14), .07, .014, iron)
        if 'snowshoes' in extras: [(c.torus((X, -.10, 1.18), .15, .024, pale, 1, k=.01), c.torus((X, -.10, .92), .12, .024, pale, 1, k=.01), c.box((X, -.10, .80), (.17, .02, .5), 0xC9A878, .01), c.rod((X, -.09, .8), (X, -.09, .45), .024, pale)) for X in (.72, 1.03)]
        if 'shovel' in extras: c.rod((-1.0, -.35, .15), (-1.06, -.05, 1.25), .026, pale); c.box((-.99, -.40, -.06), (.36, .05, .38), 0xB4352C, .02); snow(c, -1.0, -.35, .0, .42, .30, .20)
        if 'bench' in extras: X = 1.55 if not side_door else 1.4; [c.box((X + s * .48, -.30, 0), (.10, .30, .40), tim(2), .02) for s in (-1, 1)]; c.box((X, -.30, .40), (1.30, .36, .075), pale, .025); snow(c, X + .1, -.30, .48, .52, .17, .07)
    if porch:
        y1 = -D / 2 - 1.5; ph = min(2.05, top - .3); c.P(lambda x, y, z: rbox(x, y, z, (0, (y1 - D / 2) / 2, .27), (W / 2 + .15, .80, .09), .02) + .016 * (np.abs((x / .26) % 1 - .5) > .45), tim(1, 0x9A7048, 0x6A482C), (-W / 2 - .2, W / 2 + .2, y1 - .1, -D / 2, .15, .38), .01)
        for s in (-1, 1):
            X = s * (W / 2 - .02); post(c, X, y1 + .1, -.3, ph, .095, tim(2, a, b), False); c.rod((X, y1 + .1, .95), (s * .78, y1 + .1, .95), .055, pale); snow(c, (X + s * .78) / 2, y1 + .1, 1.02, abs(X - s * .78) / 2, .07, .05); q = abs(X)
            while q > .9: c.rod((s * q, y1 + .1, .32), (s * q, y1 + .1, .95), .032, pale); q -= .28
        c.rod((-W / 2 - .2, y1 + .1, ph + .03), (W / 2 + .2, y1 + .1, ph + .03), .10, tim(0, a, b)); th = math.atan2(top - ph - .02, 1.5)
        rf = lambda y: ph + .16 + (y - y1) * math.tan(th); c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(z - rf(y)) - .05, np.abs(x) - W / 2 - .30), np.maximum(y1 - .22 - y, y + D / 2 + .02)), wood(*roof, 7, .5), (-W / 2 - .3, W / 2 + .3, y1 - .25, -D / 2, ph, top + .3), .01)
        c.P(lambda x, y, z: smax(smax(np.abs(z - rf(y) - .14 - .02 * noise(x, y, z * 0, 3)) - .09, np.abs(x) - W / 2 - .30, .08), np.maximum(y1 - .27 - .03 * np.sin(x * 5) - y, y + D / 2), .08), SNOWC, (-W / 2 - .4, W / 2 + .4, y1 - .4, -D / 2 + .05, ph, top + .5), .03); c.box((-W / 4 + .05, y1 - .28, -.12), (1.1, .5, .25), stone, .05)
        for t in np.arange(-W / 2, W / 2, .31): c.rod((t, y1 - .24, ph + .05), (t, y1 - .24, ph - .06 - .2 * h_(t, 2)), .03, 0xD6EAF6, .01, k=.02)
    if 'firewood' in extras: s = -chs if not side_door else chs; logpile(c, (-D / 2 + .3) if not side_door else .5, D / 2 - .25, s * (W / 2 + .46), 0, 6, axis='x')
    if shed:
        x0 = -W / 2 + .3; [post(c, x0 + k * 1.6, D / 2 + 1.0, -.3, 1.5, .07, None, False) for k in (0, 1)]
        with c.at((x0 + .8, D / 2 + .62, 1.72), ax=-14): c.box((0, 0, -.05), (2.1, 1.35, .09), wood(*roof, 7, .5), .02); snow(c, 0, 0, .09, 1.05, .68, .14)
        logpile(c, x0 + .05, x0 + 1.55, D / 2 + .55, 0, 5, snowy_=False)
    for k, (x, y, r) in enumerate(((-W / 2 + .2, -D / 2 - .25, .5), (W / 2 - .35, -D / 2 - .28, .62), (-W / 2 - .28, D / 4, .5), (W / 2 - .7, D / 2 + .28, .7), (-W / 4, D / 2 + .25, .6), (W / 2 + .30, -D / 3, .45))):
        if not (porch and y < 0): snow(c, x, y, .0, r * 1.35, r * .72, .26)
CAB = dict(tris=9000, S=5.6)
def cab(n, smoke, **k): KIND[n] = (5.6, 9000, .0046, smoke, lambda c, g: cabin(c, g, **k))
cab('cabinA', (2.44, 0, 4.86), W=4.4, D=3.6, WH=2.2, pitch=32, extras=('firewood', 'shovel', 'bench'), sh=0xC4973A, seed=1)
cab('cabinB', (2.14, 0, 4.95), W=3.8, D=4.4, WH=2.0, pitch=42, side_door=True, shed=True, extras=('snowshoes',), sh=0x3E6B4F, seed=2)
cab('cabinC', (2.84, 0, 4.95), W=5.2, D=4.0, WH=2.4, pitch=30, tone='honey', porch=True, sh=0x3E6B4F, extras=('wreath', 'snowshoes', 'firewood'), seed=3)
cab('cabinD', (-1.84, 0, 4.6), W=3.2, D=3.0, WH=1.9, pitch=46, chs=-1, roof=(0x7C3D33, 0x5A2A23), sh=0xC4973A, extras=('shovel', 'firewood'), seed=4)
cab('cabinE', (2.44, 0, 4.86), W=4.4, D=3.6, WH=2.2, pitch=32, tone='falu', sh=0x3E6B4F, trim=0xEADFC8, extras=('skis', 'wreath', 'firewood'), seed=5)
cab('cabinF', (2.14, 0, 4.95), W=3.8, D=4.4, WH=2.0, pitch=42, tone='stain', side_door=True, shed=True, sh=0x3D6A92, trim=0xEADFC8, extras=('snowshoes', 'shovel'), seed=6)
cab('sauna', (.65, .3, 3.8), W=2.6, D=2.4, WH=1.8, pitch=26, tone='stain', porch=True, pipe=True, extras=('firewood',), seed=7)

# ---------------------------------------------------------------- the yards
@kind('barrels', 2.2, 1400)
def _(c, g): barrel(c, -.35, .05, -.05, .33, .82); barrel(c, .36, .12, -.05, .28, .68); crate(c, -.1, -.62, -.04, .6, .45, .38, 12); snow(c, -.1, -.62, .30, .26, .19, .09); snow(c, 0, .1, -.02, .85, .5, .10)
@kind('snowman', 1.9, 2200)
def _(c, g):
    import build_yards as Y; Y.snowman(c, 1.0, Y.beanie, stripes(0xB4352C, 0xEFE8DA, .10, 2)); snow(c, 0, 0, 0, .55, .5, .12)
@kind('fence', 3.6, 1300)
def _(c, g):
    for x in (-1.9, 0, 1.9): post(c, x, 0, -.3, 1.05, .085)
    for z in (.42, .80): c.rod((-2.05, -.07, z), (2.05, -.07, z + .03), .062, pale); snow(c, -.9, -.07, z + .07, .8, .06, .05); snow(c, .95, -.07, z + .09, .75, .06, .05)
    snow(c, 0, .25, 0, 1.9, .4, .16)
@kind('shed', 3.0, 3000)
def _(c, g):   # an open woodshed, full
    for x in (-1.15, 1.15): post(c, x, -.5, -.2, 1.75, .085, None, False); post(c, x, .6, -.2, 1.5, .085, None, False)
    c.P(lambda x, y, z: rbox(x, y, z, (0, .62, .75), (1.2, .04, .75), .015) + .014 * (np.abs((x / .22) % 1 - .5) > .44), tim(2), (-1.22, 1.22, .55, .68, 0, 1.52), .008); logpile(c, -1.0, 1.05, .05, 0, 7, .095, .8, snowy_=False)
    with c.at((0, .05, 1.76), ax=-11): c.box((0, 0, 0), (2.7, 1.6, .09), oak, .02); rsnow(c, .12, 1.36, .82, .13)
    c.cyl((.75, -1.55, -.05), .27, .42, tim(2)); c.rod((.62, -1.5, .40), (.95, -1.75, .95), .028, pale); c.box((.62, -1.5, .36), (.10, .24, .09), iron, .015); [c.rod((-.2 + .3 * k, -1.6 + .12 * k, .06), (.02 + .3 * k, -1.9 + .1 * k, .08), .07, pale) for k in (-1, 0, 2)]
@kind('outhouse', 2.5, 1700)
def _(c, g):
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .95), (.55, .55, 1.05), .03) + .016 * (np.abs(((x + y) / .19) % 1 - .5) > .44), tim(2, 0x8E6544, 0x5C3D26), (-.58, .58, -.58, .58, -.15, 2.0), .01); c.box((0, -.56, .12), (.72, .05, 1.65), 0x4F7358, .02); c.torus((0, -.60, 1.45), .10, .06, 0xFFD88A, 1, arc=lambda a, b: (a - .05) * 1.0); c.ball((.26, -.61, .95), .03, 0xD8A544)
    with c.at((0, 0, 2.0), ax=9): c.box((0, 0, -.02), (1.45, 1.5, .08), oak, .02); rsnow(c, .10, .74, .76, .17)
    snow(c, .3, .55, 0, .6, .3, .3); snow(c, -.55, .1, 0, .25, .5, .2)
@kind('sawhorse', 2.2, 1200)
def _(c, g):
    for x in (-.55, .55): c.rod((x, -.34, -.05), (x, .20, 1.0), .05, tim(2)); c.rod((x, .34, -.05), (x, -.20, 1.0), .05, tim(2))
    c.rod((-.55, 0, .35), (.55, 0, .35), .04, tim(0)); c.rod((-1.05, 0, .80), (1.05, 0, .80), .135, lambda x, y, z: mix(tim(0)(x, y, z), 0xDDB685, ss(np.abs(x), 1.0, 1.06))); snow(c, -.35, 0, .93, .5, .12, .06); c.box((.25, -.0, .86), (.7, .022, .16), 0xB8BEC2, .008); c.torus((.68, 0, .98), .10, .03, 0xB4352C, 1); [c.rod((.2 + .28 * k, .55, .07), (.45 + .28 * k, .85, .08), .08, pale) for k in (-1, 0, 1)]
@kind('clothesline', 3.6, 1800)
def _(c, g):
    for x in (-1.95, 1.95): post(c, x, 0, -.3, 1.85, .08); c.rod((x, -.3, 1.72), (x, .3, 1.72), .045, tim(1))
    c.line([(-1.95, 0, 1.70), (0, 0, 1.56), (1.95, 0, 1.70)], .022, 0xD8CDB4)
    for x, w, h, col in ((-1.35, .52, .62, 0xC0392B), (-.68, .38, .46, 0xE0A83E), (.0, .58, .72, check(0xEFE8DA, 0x3E6FA8, .16, (0, 2))), (.74, .40, .5, 0x4F7F5A), (1.32, .46, .58, 0xEFE8DA)): z = 1.6 + .03 * x * x; c.P(lambda X, Y, Z, x=x, w=w, h=h, z=z: rbox(X, Y - .03 * np.sin(X * 11), Z, (x, 0, z - h / 2), (w / 2, .032, h / 2), .02), col, (x - w / 2, x + w / 2, -.08, .08, z - h, z), .008); [c.box((x + s * w * .36, 0, z - .05), (.04, .09, .10), 0xB4875A, .01) for s in (-1, 1)]
    c.lathe([(0, 0), (.24, 0), (.31, .28), (.27, .28), (.21, .05), (0, .05)], pale, (.5, -.75, -.02), .015, ribs=18, rib=.015); c.ball((.5, -.75, .24), (.23, .23, .12), 0xE9E1D0, .03, .02, 12)
@kind('lantern', 1.7, 900)
def _(c, g): post(c, 0, .05, -.2, 1.62, .078); c.rod((0, .05, 1.52), (0, -.32, 1.52), .035, tim(1)); c.rod((0, .02, 1.25), (0, -.18, 1.50), .025, tim(1)); lamp(c, g, 0, -.30, 1.27, 1.15); snow(c, 0, 0, 0, .33, .28, .14)
@kind('signpost', 2.0, 1500)
def _(c, g):
    post(c, 0, .05, -.2, 1.9, .085); snow(c, 0, .05, 0, .4, .35, .15)
    for z, s, t, col in ((1.62, 1, 'DOCK', 0x3D6A92), (1.27, -1, 'SAUNA', 0xA5402F), (.92, 1, 'FALLS', 0x3E6B4F)): c.slab([(-.55 * s, z - .14), (.42 * s, z - .14), (.62 * s, z), (.42 * s, z + .14), (-.55 * s, z + .14)], .06, col, (0, -.06, 0), .012); c.text(t, (-.04 * s, -.095, z), .125, 0xF3EAD6, .012); snow(c, -.05 * s, -.06, z + .15, .46, .045, .035)
@kind('driftlog', 3.6, 1400)
def _(c, g): b = grain(0xA79A8A, 0x74685B, 0, 22, .6); c.line([(-2.4, .05, .14), (-.8, -.08, .20), (.9, .05, .17), (2.0, .0, .12)], .24, b, .13, n=4); c.line([(-.3, 0, .25), (.05, .28, .48), (.15, .32, .60)], .08, b, .03); c.line([(-2.2, 0, .2), (-2.55, -.35, .42)], .11, b, .04); c.line([(1.0, 0, .2), (1.3, -.35, .33)], .07, b, .03); snow(c, -1.2, 0, .37, .75, .17, .09); snow(c, .7, .02, .33, .5, .15, .08)
@kind('rowboat', 2.8, 2600)
def _(c, g):   # drawn up on the snow, upturned on two logs
    hull = lambda x, y, z: smax(ell(x, y, z, (0, 0, .18), (.72, 1.62, .50)), .10 - z, .03) + .012 * (np.abs((z / .13) % 1 - .5) > .42); c.P(hull, wood(0x3F6E54, 0x284A38, 6, .5), (-.8, .8, -1.7, 1.7, .05, .75), .01); c.rod((0, -1.55, .30), (0, 1.55, .30), .04, 0xEADFC8); c.line([(0, -1.6, .25), (0, -.8, .64), (0, 0, .70), (0, .8, .64), (0, 1.6, .25)], .045, 0xEADFC8)
    c.P(lambda x, y, z: smax(ell(x, y, z, (.02, .1, .22), (.70, 1.45, .56)), .52 - z - .05 * np.sin(y * 4), .06), SNOWC, (-.8, .8, -1.5, 1.7, .4, .85), .03); [c.rod((-.95, y, .03), (.95, y, .03), .09, oak) for y in (-.85, .85)]; c.rod((.92, -1.2, .06), (.98, .9, .10), .035, pale); c.box((.98, 1.15, .06), (.17, .55, .05), pale, .02)
@kind('bench', 1.9, 1100)
def _(c, g): [c.cyl((x, .05, -.1), .14, .48, tim(2)) for x in (-.5, .5)]; c.rod((-.75, 0, .42), (.75, 0, .42), .13, pale); c.rod((-.75, .24, .80), (.75, .24, .80), .085, pale); [c.rod((x, .12, .4), (x, .26, .95), .05, tim(2)) for x in (-.55, .55)]; snow(c, .15, .0, .54, .5, .13, .07); snow(c, -.1, .25, .89, .55, .08, .05)
@kind('well', 2.9, 3200)
def _(c, g):
    f = lambda x, y, z: np.maximum(np.abs(np.hypot(x, y) - .72) - .15, np.abs(z - .33) - .47) + carve(x, y, z, (.34, .34, .24), .03, .05, 6); c.P(f, stone, (-1, 1, -1, 1, -.2, .85), .02); c.torus((0, 0, .82), .72, .12, stone, flat=.6); c.cyl((0, 0, .45), .6, .04, 0x1C2A38); snow(c, -.45, -.5, .88, .35, .2, .07); snow(c, .55, .42, .88, .25, .3, .07)
    for x in (-.86, .86): c.rod((x, 0, -.1), (x, 0, 2.0), .075, tim(2))
    c.rod((-1.0, 0, 1.45), (1.05, 0, 1.45), .085, tim(0)); c.line([(1.0, 0, 1.45), (1.22, 0, 1.45), (1.22, 0, 1.15), (1.34, 0, 1.15)], .03, iron); c.rod((.1, 0, 1.4), (.1, 0, .98), .02, 0xD8CDB4); c.lathe([(0, 0), (.13, 0), (.17, .24), (0, .24)], tim(2), (.1, 0, .74), .012, ribs=12, rib=.01)
    for s in (-1, 1):
        with c.at((0, s * .42, 2.12), ax=-s * 38): c.box((0, 0, -.03), (2.25, 1.10, .07), oak, .02); rsnow(c, .09, 1.14, .57, .13)
@kind('cache', 3.8, 3400)
def _(c, g):   # a food store on stilts, out of the bears' reach
    for x in (-.85, .85):
        for y in (-.6, .7): c.rod((x * 1.08, y * 1.08, -.3), (x, y, 2.05), .09, tim(2)); c.cyl((x * 1.02, y * 1.02, 1.45), .17, .20, 0x9AA2A6)
    c.box((0, .05, 2.0), (2.2, 1.9, .10), oak, .02); w = lambda x, y, z: rbox(x, y, z, (0, .1, 2.62), (.85, .70, .55), .04) - .035 * np.abs(np.sin(z * math.pi / .2)); c.P(w, tim(0), (-.92, .92, -.65, .85, 2.05, 3.2), .012); c.box((0, -.64, 2.14), (.55, .07, .80), 0xA5402F, .02); c.ball((.18, -.70, 2.5), .03, 0xD8A544)
    for s in (-1, 1):
        with c.at((s * .52, .1, 3.42), ay=s * 36): c.box((0, 0, -.03), (1.36, 1.9, .08), oak, .02); rsnow(c, .10, .70, .97, .15)
    c.P(lambda x, y, z: np.maximum(np.maximum(z - 3.78 + np.abs(x) * .72, np.abs(y - .1) - .68), 3.1 - z), tim(2), (-.95, .95, -.6, .8, 3.1, 3.8), .01)
    for s in (-1, 1): c.rod((s * .24, -1.65, -.1), (s * .24, -.85, 2.1), .042, pale)
    [c.rod((-.26, -1.62 + .105 * k * 1.13, .15 + .285 * k), (.26, -1.62 + .105 * k * 1.13, .15 + .285 * k), .032, pale) for k in range(7)]
@kind('smokehouse', 3.0, 2300, smoke=(0, 0, 2.95))
def _(c, g):
    c.P(lambda x, y, z: rbox(x, y, z, (0, .05, .95), (.82, .80, 1.05), .03) + .016 * (np.abs(((x + y) / .21) % 1 - .5) > .44), tim(2, 0x64483A, 0x3C2A20), (-.86, .86, -.8, .9, -.15, 2.05), .01); c.box((0, -.78, .10), (.72, .06, 1.6), 0xA5402F, .02); [c.box((-.05, -.82, z), (.55, .03, .06), iron, .01) for z in (.45, 1.35)]
    for s in (-1, 1):
        with c.at((s * .53, .05, 2.28), ay=s * 38): c.box((0, 0, -.03), (1.34, 2.0, .08), oak, .02); rsnow(c, .10, .68, 1.02, .15)
    c.P(lambda x, y, z: np.maximum(np.maximum(z - 2.68 + np.abs(x) * .78, np.abs(y - .05) - .78), 1.9 - z), tim(2, 0x64483A, 0x3C2A20), (-.95, .95, -.75, .85, 1.9, 2.7), .01); c.box((0, .05, 2.62), (.45, .55, .20), oak, .02); snow(c, 0, .05, 2.84, .26, .3, .08); [fish(c, -.45 + .3 * k, -.84, 1.98, .36, 0xB87333, True) for k in range(4)]; logpile(c, 1.0, 1.01, 0, 0, 1); snow(c, -.7, -.5, 0, .4, .5, .16)
@kind('fishrack', 3.6, 3200)
def _(c, g):
    for x in (-1.9, 1.9): c.rod((x, -.6, -.2), (x, .08, 1.95), .06, tim(2)); c.rod((x, .6, -.2), (x, -.08, 1.95), .06, tim(2))
    for y, z in ((0, 1.84), (-.24, 1.35), (.24, 1.35)): c.rod((-2.1, y, z), (2.1, y, z), .05, pale)
    for k in range(11): fish(c, -1.65 + .33 * k, 0, 1.55 - .02 * (k % 3), .44, (0x9DB0B4, 0xC08A5A, 0x8A9A8E)[k % 3], True, 90 * (k % 2))
    for k in range(9): fish(c, -1.45 + .36 * k, -.24, 1.08, .40, (0xC08A5A, 0x9DB0B4)[k % 2], True, 0); fish(c, -1.3 + .36 * k, .24, 1.08, .40, (0x8A9A8E, 0xC08A5A)[k % 2], True, 0)
    snow(c, 0, 0, 1.91, 1.6, .06, .05); [snow(c, x, 0, 0, .4, .7, .12) for x in (-1.9, 1.9)]
@kind('firepit', 2.8, 3400)
def _(c, g):
    c.P(lambda x, y, z: smax(np.hypot(x, y) - 2.35 - .08 * np.sin(np.arctan2(y, x) * 7), np.abs(z + .03) - .055, .03), 0xC2CBD8, (-2.5, 2.5, -2.5, 2.5, -.1, .04), .02); boulders(c, [(math.cos(k * tau / 10) * .72, math.sin(k * tau / 10) * .72, .07, .19) for k in range(10)], 5, .72, .05); c.P(lambda x, y, z: ell(x, y, z, (0, 0, .03), (.5, .5, .08)), char, (-.5, .5, -.5, .5, -.03, .12), .02)
    [c.rod((math.cos(a) * .42, math.sin(a) * .42, .06), (math.cos(a) * .05, math.sin(a) * .05, .60), .075, char, .05) for a in (.3, 1.55, 2.8, 4.05, 5.3)]; g.lathe([(0, 0), (.17, .04), (.20, .18), (.10, .42), (0, .62)], WARM, (0, 0, .12), .02, ribs=5, rib=.03); g.lathe([(0, 0), (.09, .04), (.10, .14), (0, .38)], WARM, (.17, .10, .10), .02)
    [c.rod((math.cos(a) * .85, math.sin(a) * .85, -.05), (math.cos(a) * .02, math.sin(a) * .02, 1.38), .035, tim(2)) for a in (.5, 2.594, 4.689)]; c.rod((0, 0, 1.33), (0, 0, 1.05), .016, iron); c.lathe([(0, 0), (.12, .01), (.18, .12), (.15, .25), (0, .25)], char, (0, 0, .78), .012); c.torus((0, 0, 1.0), .13, .015, iron, 1)
    for a in (math.radians(25), math.radians(155)):
        with c.at((math.cos(a) * 1.85, math.sin(a) * 1.85, 0), az=math.degrees(a) + 90): [c.cyl((s * .55, 0, -.05), .15, .36, tim(2)) for s in (-1, 1)]; c.rod((-.85, 0, .40), (.85, 0, .40), .15, pale); snow(c, .45, 0, .54, .33, .12, .06)
    c.cyl((0, -1.9, -.05), .21, .47, lambda x, y, z: mix(tim(2)(x, y, z), 0xDDB685, z > .40)); c.cyl((.02, -1.88, .42), .055, .10, 0xB4352C)
@kind('dock', 5.4, 5200, vox=.0050)
def _(c, g):
    for y in (-.3, -2.6, -4.9, -7.0):
        for s in (-1, 1): t = y == -7.0 or (y == -.3 and s > 0); post(c, s * .80, y, -1.1, 1.10 if t else .62, .12); c.torus((s * .80, y, .95 if t else .5), .125, .025, 0xC9B489)
    [c.rod((s * .62, .15, .40), (s * .62, -7.2, .40), .10, oak) for s in (-1, 1)]
    for k in range(24): a = h_(k, 2); c.box((.05 * (a - .5), -.05 - k * .30, .475), (1.78 + .10 * a, .262, .085), tim(0, *((0x9A7048, 0x6A482C) if k % 3 else (0x86603F, 0x54391F))), .02)
    for y, L in ((-.9, .5), (-2.7, .7), (-4.3, .55), (-5.9, .4)): snow(c, -.62, y, .57, .24, L, .10); snow(c, .66, y - .4, .57, .20, L * .9, .09)
    c.rod((.80, -7.0, 1.05), (.38, -7.05, 1.05), .035, iron); lamp(c, g, .37, -7.05, .82, 1.2); c.rod((.55, -6.6, .55), (.75, -7.0, 2.3), .025, 0xB08A55, .012); c.lathe([(0, 0), (.15, 0), (.19, .30), (.16, .30), (.13, .04), (0, .04)], 0x8A9198, (-.45, -6.3, .56), .01); fish(c, -.45, -6.3, .84, .36, 0x9DB0B4, False, 40); c.torus((-.42, -5.55, .60), .17, .045, 0xD9C59A); c.torus((-.42, -5.55, .66), .12, .045, 0xD9C59A)
    c.box((.40, -5.3, .56), (.42, .30, .26), 0x3D6A92, .03); snow(c, 0, .55, .05, 1.1, .6, .34)
@kind('icefish', 3.6, 3800)
def _(c, g):
    c.P(lambda x, y, z: smax(np.hypot(x, y + .4) - 2.25, np.abs(z + .02) - .035, .02), 0xBFDCEB, (-2.4, 2.4, -2.8, 2.0, -.08, .03), .01)
    [snow(c, 2.45 * math.cos(k * tau / 14), -.4 + 2.45 * math.sin(k * tau / 14), .0, .62, .52, .20 + .10 * h_(k, 1)) for k in range(14)]
    for x, y in ((0, -.95), (1.1, -.2)): c.torus((x, y, .02), .19, .06, 0xE6F2F9, k=.02); c.cyl((x, y, -.01), .14, .03, 0x16283A)
    c.lathe([(0, 0), (.14, 0), (.17, .40), (0, .40)], 0xE0762C, (0, 0, 0), .012); [c.rod((x, .75, -.2), (x * 1.04, .80, 1.38), .035, tim(2)) for x in (-1.3, 0, 1.3)]
    c.P(lambda x, y, z: rbox(x, y - .06 * np.sin(np.abs(x) * 2.42), z, (0, .78, .70), (1.32, .03, .58), .02), stripes(0xB4352C, 0xEFE8DA, .44, 0), (-1.35, 1.35, .70, .92, .1, 1.3), .01); snow(c, 0, 1.0, 0, 1.35, .35, .30)
    c.rod((1.1, -.2, 0), (1.1, -.2, .52), .022, tim(2)); c.slab([(1.1, .45), (1.32, .52), (1.1, .62)], .025, 0xE0762C, (0, -.2, 0), .005); c.rod((-1.2, -1.2, .05), (-.1, -1.7, .05), .035, iron); c.rod((-1.2, -1.42, .06), (-1.2, -.98, .06), .035, 0xB4352C)
    with c.at((-1.15, .1, 0), az=17): c.box((0, 0, .0), (.5, 1.2, .055), pale, .02); c.torus((0, -.6, .13), .12, .03, pale, 0, arc=lambda a, b: a); c.box((0, .15, .055), (.32, .22, .17), 0x4C6B4A, .02)
    c.cyl((-.4, .3, 0), .055, .28, 0x3F6A52); [fish(c, x, y, .04, .34, 0x9A9A5A, False, a) for x, y, a in ((.55, -1.35, 25), (.75, -1.12, -20), (.45, -1.6, 8))]
@kind('rink', 8.5, 5200, vox=.0050)
def _(c, g):
    e = lambda x, y: np.hypot(x / 6.0, y / 4.0)
    c.P(lambda x, y, z: smax((e(x, y) - 1.02) * 4, np.abs(z + .035) - .05, .03), lambda x, y, z: mix(mix(paint(len(x), 0xA9D3E8), 0x86BEDC, .6 * ss(noise(x, y, z * 0, .8), 0, .8)), 0xEAF6FC, .7 * ((np.abs(np.sin(x * 1.7 + 2.2 * np.sin(y * .9))) > .985) | (np.abs(np.sin(y * 2.1 + 1.8 * np.sin(x * .7))) > .985))), (-6.3, 6.3, -4.3, 4.3, -.1, .03), .02)
    [snow(c, math.cos(k * tau / 30) * 6.6, math.sin(k * tau / 30) * 4.55, .0, .95, .82, .30 + .14 * h_(k, 4)) for k in range(30)]
    c.rod((6.3, .6, -.1), (6.0, .7, 1.30), .035, pale); c.lathe([(0, 0), (.15, 0), (.05, .36), (0, .36)], 0xC9A85A, (6.0, .7, 1.22), .015); c.rod((6.1, -1.2, 0), (6.3, -1.3, 1.1), .035, pale); c.box((6.15, -1.22, -.05), (.34, .06, .40), 0xB0402E, .02)
    [c.cyl((s * .6, 5.1, -.05), .16, .40, tim(2)) for s in (-1, 1)]; c.rod((-1.0, 5.1, .44), (1.0, 5.1, .44), .16, pale); snow(c, .55, 5.1, .59, .36, .13, .06); [c.box((x, 4.82, 0), (.13, .28, .22), 0x5A3A26, .04) for x in (-.38, -.14)]
    for s in (-1, 1):   # goal nets, and a string of lamps on poles
        X = s * 5.2; c.rod((X, -.6, 0), (X, -.6, .75), .04, 0xB4352C); c.rod((X, .6, 0), (X, .6, .75), .04, 0xB4352C); c.rod((X, -.6, .75), (X, .6, .75), .04, 0xB4352C); c.line([(X, -.6, .75), (X + s * .45, -.55, .05)], .03, 0xEFE8DA); c.line([(X, .6, .75), (X + s * .45, .55, .05)], .03, 0xEFE8DA); c.rod((X + s * .45, -.55, .05), (X + s * .45, .55, .05), .03, 0xEFE8DA)
@kind('woodpile', 2.0, 1500)
def _(c, g): logpile(c, -.80, .82, 0, -.02, 4, .092, .75); [post(c, x, 0, -.15, .75, .05, None, False) for x in (-.92, .92)]
def sled(c):
    for s in (-1, 1): c.line([(s * .34, 1.0, .10), (s * .34, -.55, .06), (s * .34, -.85, .16), (s * .34, -.88, .36)], .04, pale); [c.rod((s * .34, y, .08), (s * .34, y, .30), .032, pale) for y in (-.4, .2, .8)]
    [c.box((0, -.5 + .24 * k, .29), (.86, .19, .045), pale, .015) for k in range(7)]; c.line([(-.34, -.88, .36), (0, -1.05, .32), (.34, -.88, .36)], .022, 0xD9C59A)
@kind('sledhay', 2.2, 1700)
def _(c, g): sled(c); [(c.box((0, y, .33), (.74, .56, .42), grain(0xD9B45E, 0xA9823A, 0, 40, .6), .05), [c.rod((x, y - .29, .55), (x, y + .29, .55), .018, 0x8E6A3C) for x in (-.2, .2)]) for y in (-.18, .42)]; snow(c, 0, .12, .76, .34, .5, .10)
@kind('sledwood', 2.2, 1800)
def _(c, g):
    sled(c)
    with c.at((0, .15, .33)): logpile(c, -.36, .38, 0, 0, 3, .085, .95)
    [c.rod((s * .42, y, .30), (s * .44, y, .75), .028, tim(2)) for s in (-1, 1) for y in (-.2, .5)]

# ---------------------------------------------------------------- the bridges
def arch(x, L, h): return h * np.cos(np.clip(x / L, -1, 1) * pi / 2)
def footbridge(c, L, w, h, z0, lamps=None, g=None):   # along x, its ends on the banks at z0
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(z - z0 - arch(x, L, h) - .02) - .05, np.abs(y) - w / 2 - .06 - .03 * np.sin(np.floor(x / .27) * 2.7)), np.abs(x) - L) + .022 * (np.abs((x / .27) % 1 - .5) > .45), lambda x, y, z: mix(tim(1, 0x9A7048, 0x6A482C)(x, y, z), 0x5E4029, .4 * (np.sin(np.floor(x / .27) * 5.1) > .3)), (-L, L, -w / 2 - .12, w / 2 + .12, z0 - .1, z0 + h + .1), .01)
    for s in (-1, 1):
        y = s * w / 2; q = np.linspace(-L, L, 9); c.line([(x, y, z0 - .14 + arch(x, L, h)) for x in q], .12, oak, n=3); c.line([(x, y, z0 + .92 + arch(x, L, h)) for x in q], .065, pale, n=3); c.line([(x, y, z0 + .50 + arch(x, L, h)) for x in q], .042, pale, n=3)
        for i, x in enumerate(q): post(c, x, y, z0 - .3 + arch(x, L, h), z0 + 1.05 + arch(x, L, h), .085)
        for i in range(8): x = (q[i] + q[i + 1]) / 2; snow(c, x, y, z0 + 1.0 + arch(x, L, h), (q[1] - q[0]) * .38, .075, .055)
        if lamps: [lamp(c, g, x, y, z0 + 1.32 + arch(x, L, h), 1.2) for x in ((-L, L) if s > 0 else ())]
@kind('bridge', 5.0, 5200, vox=.0046)
def _(c, g):
    footbridge(c, 3.7, 2.1, .55, .28, True, g); f = lambda x, y, z: smax(np.abs(np.abs(x) - 3.25) - .55, np.maximum(np.abs(y) - 1.25, np.abs(z + .45) - .62), .06) + carve(x, y, z, (.5, .5, .32), .05, .07, 3); c.P(f, stone, (-3.9, 3.9, -1.4, 1.4, -1.15, .22), .03)
@kind('fallsbridge', 8.5, 8000, vox=.0046)
def _(c, g):   # over the pool, behind the water: long, braced from the rock, wet planks with ice under them
    footbridge(c, 8.0, 1.7, 1.15, .62, True, g)
    for x in (-4.6, 0, 4.6): z = .62 + float(arch(x, 8, 1.15)); [c.rod((x, s * .75, -1.0), (x, s * .75, z - .1), .15, tim(2)) for s in (-1, 1)]; c.rod((x, -.8, z - .45), (x, .8, z - .45), .09, oak); c.rod((x, -.75, .1), (x, .75, z - .5), .06, oak)
    for k in range(26): x = -7.2 + k * .57; z = .62 + float(arch(x, 8, 1.15)); c.rod((x, -.86, z - .12), (x, -.86, z - .30 - .5 * h_(k, 7)), .045, 0xD6EAF6, .012, k=.03)
    f = lambda x, y, z: smax(np.abs(np.abs(x) - 7.8) - .75, np.maximum(np.abs(y) - 1.15, np.abs(z + .3) - .85), .08) + carve(x, y, z, (.6, .6, .4), .06, .08, 3); c.P(f, stone, (-8.7, 8.7, -1.4, 1.4, -1.3, .62), .03)

for _i, _r in enumerate((.55, .8, 1.15)):   # rocks for the wild rivers' banks: mountain_road.gd scatters them
    KIND['rock%d' % (_i + 1)] = (_r * 3.2, 700, .010, None, lambda c, g, r=_r, i=_i: boulders(c, [(0, 0, r * .15, r), (r * 1.05, r * .3, 0, r * .5)], 20 + i, .60, .05))

# ---------------------------------------------------------------- new life
@kind('boatshed', 5.6, 6500, vox=.0046)
def _(c, g):   # open to the lake, a boat inside, oars and floats on its wall
    c.P(lambda x, y, z: np.maximum(rbox(x, y, z, (0, .3, 1.1), (1.8, 2.3, 1.45), .04), -rbox(x, y, z, (0, -.2, .9), (1.55, 2.6, 1.45), .04)) + .018 * (np.abs(((x + y) / .24) % 1 - .5) > .44), tim(2, 0x5D7F8C, 0x3C5661), (-1.9, 1.9, -2.1, 2.7, -.35, 2.6), .01)
    for s in (-1, 1):
        with c.at((s * 1.03, .3, 3.02), ay=s * 33): c.box((0, 0, -.04), (2.62, 5.2, .10), oak, .02); rsnow(c, .13, 1.34, 2.62, .20)
    c.P(lambda x, y, z: np.maximum(np.maximum(z - 3.70 + np.abs(x) * .65, np.minimum(np.abs(y - 2.5), np.abs(y + 1.95)) - .06), 2.45 - z), tim(2, 0x5D7F8C, 0x3C5661), (-1.9, 1.9, -2.1, 2.6, 2.45, 3.75), .01)
    with c.at((0, .1, .15)): hull = lambda x, y, z: np.maximum(np.abs(ell(x, y, z, (0, 0, .62), (.78, 1.95, .62)) + .035) - .035, z - .62); c.P(hull, wood(0xB4352C, 0x7E241D, 6, .4), (-.8, .8, -2, 2, 0, .66), .01); [c.box((0, y, .42), (1.3, .26, .05), pale, .015) for y in (-.7, .4)]
    [c.box((0, y, -.12), (1.7, .16, .26), oak, .03) for y in (-1.0, 1.1)]
    with c.at((1.86, -.4, 1.45), az=0): c.rod((0, -1.0, .15), (0, .9, .32), .035, pale); c.box((0, 1.1, .27), (.06, .5, .16), pale, .02); [c.ball((.04, -.9 + .32 * k, -.42), (.10, .12, .15), (0xE0762C, 0xEFE8DA, 0xC0392B, 0xE0A83E)[k % 4]) for k in range(6)]
    c.torus((0, -2.04, 2.95), .24, .07, stripes(0xEFE8DA, 0xC0392B, .24, 0), 1); snow(c, -2.05, .5, 0, .35, 1.9, .30); snow(c, 2.05, 1.0, 0, .32, 1.4, .26)
    g.box((0, 2.40, 1.55), (.7, .05, .5), WARM, .02)
@kind('netrack', 3.4, 3000)
def _(c, g):   # nets hung to dry, floats along them
    for x in (-1.5, 0, 1.5): post(c, x, 0, -.3, 1.75, .07)
    c.rod((-1.65, 0, 1.62), (1.65, 0, 1.62), .05, pale); zt = lambda x: 1.56 - .10 * np.abs(np.sin(x * 2.09))
    for k in range(16): x = -1.5 + .2 * k; c.line([(x, -.08, 1.6), (x + .10, -.16, 1.0), (x, -.14, .30)], .017, 0x5E8C86, n=3); c.line([(x, -.08, 1.6), (x - .10, -.16, 1.0), (x, -.14, .30)], .017, 0x5E8C86, n=3)
    for z in (1.32, 1.0, .66, .32): c.line([(-1.5, -.13, z), (-.75, -.15, z - .06), (0, -.13, z), (.75, -.15, z - .06), (1.5, -.13, z)], .02, 0x4E7A75, n=3)
    [c.ball((-1.5 + .3 * k, -.15, .26), (.085, .075, .075), (0xE0762C, 0xE0A83E)[k % 2]) for k in range(11)]; [snow(c, x, 0, 0, .4, .4, .13) for x in (-1.5, 0, 1.5)]; crate(c, .75, .55, -.03, .7, .5, .36, 14, lambda c, a, b, h: [c.ball((-.2 + .13 * i, .08 * (-1) ** i, h), (.09, .08, .08), (0xE0762C, 0xE0A83E, 0xC0392B)[i % 3]) for i in range(4)])
@kind('fishstall', 3.6, 4600)
def _(c, g):   # the catch, laid out on ice under a striped awning
    for x in (-1.3, 1.3): post(c, x, -.55, -.2, 2.0, .06, None, False); post(c, x, .65, -.2, 2.35, .06, None, False)
    c.P(lambda x, y, z: rbox(x, y, z, (0, -.35, .42), (1.35, .40, .44), .03) + .016 * (np.abs((x / .24) % 1 - .5) > .44), tim(2, 0x4F7B8C, 0x34545F), (-1.4, 1.4, -.8, .1, -.05, .88), .01); c.text('FRESH FISH', (0, -.77, .52), .20, 0xF3EAD6, .016)
    with c.at((0, -.42, .90), ax=14): c.box((0, 0, 0), (2.55, .78, .10), 0xDDEBF3, .03, sag=.02); [fish(c, -1.05 + .30 * k, -.16 + .34 * (k % 2), .14, .42, (0x9DB0B4, 0xD98B6A, 0x8A9A8E, 0xC7A94F)[k % 4], False, 70 + 8 * (k % 3)) for k in range(8)]
    with c.at((0, .02, 2.27), ax=16): c.P(lambda x, y, z: rbox(x, y, z, (0, 0, 0), (1.55, .95, .04), .02) + 0 * x, stripes(0xEFE8DA, 0xC0392B, .5, 0), (-1.55, 1.55, -.95, .95, -.05, .05), .01); [c.ball((-1.36 + .31 * k, -.95, -.05), (.155, .035, .13), (0xC0392B, 0xEFE8DA)[k % 2]) for k in range(10)]; snow(c, .1, .25, .06, 1.35, .62, .13)
    c.box((.85, .3, 1.0), (.1, .1, .1), iron, .02); c.rod((.0, .1, 2.2), (.0, .1, 1.75), .015, iron); lamp(c, g, 0, .1, 1.60, 1.2); barrel(c, 1.75, .15, -.05, .28, .68); crate(c, -1.75, -.1, -.04, .55, .45, .36, -8, lambda c, a, b, h: [fish(c, -.12 + .12 * i, 0, h, .34, 0x9DB0B4, False, 80) for i in range(3)])
@kind('fishboat', 5.0, 5600)
def _(c, g):   # a little fishing smack hauled out for the winter, on trestles
    H = lambda x, y, z: smax(ell(x, y, z, (0, 0, 1.55), (1.0, 2.5, 1.25)), z - 1.55 - .10 * (y / 2.2) ** 2, .04); c.P(lambda x, y, z: H(x, y, z) + .014 * (np.abs((z / .17) % 1 - .5) > .43), lambda x, y, z: mix(mix(wood(0x2F6F73, 0x1F4A4D, 5, .4)(x, y, z), 0xA5402F, ss(-z, -.78, -.72)), 0xEFE8DA, ss(z, 1.40, 1.44)), (-1.05, 1.05, -2.6, 2.6, .28, 1.75), .01)
    c.rod((0, -1.9, .42), (0, 2.0, .42), .07, oak); [(c.rod((s * .95, y, -.1), (s * .30, y, .62), .075, tim(2)), c.rod((-.9, y, .25), (.9, y, .25), .06, oak)) for y in (-1.1, 1.1) for s in (-1, 1)]
    c.box((0, .55, 1.55), (1.05, 1.15, .95), wood(0xEFE8DA, 0xD3C8B2, 6, .4), .05); c.box((0, .55, 2.48), (1.3, 1.4, .08), 0xA5402F, .03); snow(c, 0, .55, 2.58, .62, .68, .14); [g.box((s * .53, .55, 1.95), (.04, .5, .30), WARM, .02) for s in (-1, 1)]; g.box((0, -.03, 1.95), (.6, .04, .30), WARM, .02)
    c.rod((0, -.75, 1.6), (0, -.75, 4.1), .065, pale); c.rod((0, -.75, 2.4), (0, -2.0, 2.9), .045, pale); c.line([(0, -.75, 4.0), (0, -2.35, 1.75)], .015, 0xD8CDB4); c.line([(0, -.75, 4.0), (0, 2.2, 1.8)], .015, 0xD8CDB4); c.slab([(0, 3.72), (.42, 3.84), (0, 3.98)], .03, 0xE0A83E, (0, -.75, 0), .006); snow(c, 0, -1.5, 1.62, .55, .55, .10)
    snow(c, -.7, .2, 0, .5, 1.6, .22); snow(c, .75, -.4, 0, .45, 1.4, .18)
@kind('crates', 2.0, 1900)
def _(c, g): F = lambda c, a, b, h: [fish(c, -.18 + .12 * i, .03 * (-1) ** i, h + .02, .36, (0x9DB0B4, 0xC08A5A)[i % 2], False, 78) for i in range(4)]; crate(c, -.28, 0, -.03, .66, .48, .34, 6, F); crate(c, .38, .12, -.03, .60, .46, .34, -12); crate(c, .34, .12, .31, .56, .44, .32, 8, F); snow(c, -.3, .4, 0, .6, .25, .14); c.torus((-.25, -.45, .03), .20, .045, 0xD9C59A); c.torus((-.25, -.45, .09), .15, .045, 0xD9C59A)
@kind('lobster', 2.0, 1900)
def _(c, g):   # crayfish pots: half-round slatted cages, floats
    for x, y, z, a in ((-.32, 0, 0, 5), (.42, .08, 0, -8), (.05, .05, .40, 12)):
        with c.at((x, y, z), az=a):
            c.box((0, 0, -.02), (.66, .46, .045), pale, .012); [c.torus((X, 0, .02), .21, .024, pale, 0, arc=lambda p, q: -q) for X in (-.31, 0, .31)]; [c.rod((-.32, .21 * math.cos(t), .02 + .21 * math.sin(t)), (.32, .21 * math.cos(t), .02 + .21 * math.sin(t)), .019, pale) for t in (.25, .75, 1.25, 1.9, 2.4, 2.9)]; c.ball((0, 0, .08), (.22, .12, .07), 0x35505A)
    [c.ball((-.65 + .1 * k, -.42, .07 + .0 * k), (.085, .085, .12), (0xE0762C, 0xEFE8DA, 0xC0392B)[k % 3]) for k in range(3)]; snow(c, .05, .05, .66, .26, .16, .06)
@kind('fishcart', 2.4, 2200)
def _(c, g):   # a handcart
    c.P(lambda x, y, z: np.maximum(rbox(x, y, z, (0, 0, .62), (.75, .45, .22), .03), -rbox(x, y, z, (0, 0, .75), (.68, .38, .25), .02)), tim(0, 0xA5402F, 0x73291E), (-.8, .8, -.5, .5, .35, .9), .01); [fish(c, -.45 + .18 * k, .05 * (-1) ** k, .66, .42, (0x9DB0B4, 0xC08A5A, 0x8A9A8E)[k % 3], False, 75) for k in range(6)]
    for s in (-1, 1): c.torus((.1, s * .55, .36), .32, .045, oak, 1); c.ball((.1, s * .55, .36), .08, iron); [c.rod((.1 - .3 * math.cos(q), s * .55, .36 - .3 * math.sin(q)), (.1 + .3 * math.cos(q), s * .55, .36 + .3 * math.sin(q)), .024, oak) for q in (0, .785, 1.571, 2.356)]; c.rod((-.7, s * .36, .5), (-1.45, s * .32, .72), .035, pale)
    c.rod((-.6, 0, .45), (-.62, 0, -.02), .035, oak)
@kind('icehouse', 4.0, 4200)
def _(c, g):   # lake ice cut in blocks, under a turf-and-snow roof
    f = lambda x, y, z: rbox(x, y, z, (0, .2, .75), (1.5, 1.35, .95), .08) + carve(x, y, z, (.5, .5, .34), .05, .07, 5); c.P(f, stone, (-1.65, 1.65, -1.3, 1.7, -.25, 1.78), .03); c.box((0, -1.16, .02), (.9, .10, 1.45), 0x4F7358, .025); [c.box((-.05, -1.22, z), (.7, .03, .07), iron, .01) for z in (.35, 1.1)]; c.ball((.3, -1.23, .75), .035, 0xD8A544)
    c.P(lambda x, y, z: smax(z - 2.55 + np.abs(x) * .55 + .03 * noise(x, y, z, 5), np.maximum(np.abs(y - .2) - 1.55, 1.6 - z + .1 * np.abs(x)), .12), SNOWC, (-1.9, 1.9, -1.45, 1.9, 1.45, 2.65), .05); c.box((0, -1.2, 1.55), (3.1, .12, .14), oak, .03); c.text('ICE', (0, -1.28, 1.95), .30, 0x3D6A92, .02)
    for x, y, z, a in ((1.05, -1.75, 0, 8), (1.55, -1.7, 0, -12), (1.28, -1.72, .36, 20), (-1.35, -1.7, 0, 15)):
        with c.at((x, y, z), az=a): c.box((0, 0, -.02), (.46, .40, .37), lambda X, Y, Z: mix(paint(len(X), 0xBFE0F0), 0x8FC4E0, .7 * ss(noise(X, Y, Z, 6), 0, .8)), .05)
    c.rod((-1.0, -1.35, .1), (-1.1, -1.24, 1.3), .03, pale)
@kind('noticeboard', 2.0, 1500)
def _(c, g):
    [post(c, x, 0, -.2, 1.55, .07, None, False) for x in (-.55, .55)]; c.box((0, 0, .72), (1.15, .07, .75), 0xC49A66, .02)
    for x, z, a, col in ((-.32, 1.12, 4, 0xF3EAD6), (.05, 1.2, -5, 0xF0D27A), (.36, 1.10, 6, 0xCFE3EE), (-.2, .84, -3, 0xEFB7A0), (.24, .82, 4, 0xF3EAD6)):
        with c.at((x, -.045, z), ay=a): c.box((0, 0, -.10), (.25, .02, .22), col, .005); c.ball((0, -.02, .08), .02, 0xB4352C)
    with c.at((0, .0, 1.62), ax=0):
        for s in (-1, 1):
            with c.at((0, s * .15, 0), ax=-s * 32): c.box((0, 0, -.02), (1.45, .44, .06), oak, .015); rsnow(c, .07, .74, .22, .09)
@kind('fishwife', 1.75, 3600)
def _(c, g):   # the harpooner: a carved wooden fisherman, the village's old statue
    W1 = grain(0xA9794C, 0x6F4A2C, 2, 26, .5); c.cyl((0, 0, -.1), .42, .42, stone, .05); c.lathe([(0, 0), (.27, 0), (.24, .55), (.19, .92), (0, .98)], W1, (0, 0, .30), .02, sq=.8); c.ball((0, 0, 1.42), (.16, .16, .19), W1); c.P(lambda x, y, z: ell(x, y, z, (0, -.10, 1.32), (.13, .12, .19)), W1, (-.15, .15, -.25, .05, 1.1, 1.5), .03); c.lathe([(0, 0), (.27, 0), (.17, .07), (.13, .2), (0, .22)], 0xD9A53A, (0, .02, 1.50), .012)
    c.line([(-.2, 0, 1.16), (-.38, -.12, .95), (-.36, -.26, 1.05)], .07, W1); c.line([(.2, 0, 1.16), (.36, -.1, .92), (.22, -.27, .86)], .07, W1); c.rod((-.37, -.28, .3), (-.37, -.28, 2.0), .024, pale); c.slab([(-.45, 1.96), (-.37, 2.2), (-.29, 1.96)], .03, 0x9AA2A6, (0, -.28, 0), .005); fish(c, .20, -.33, .84, .46, 0x9DB0B4, False, 10); c.ball((0, -.29, 1.44), (.03, .035, .03), W1); snow(c, 0, .0, 1.72, .15, .15, .06); snow(c, .1, -.3, .33, .3, .14, .06); snow(c, 0, 0, -.02, .7, .6, .14)
@kind('snowfish', 2.6, 2200)
def _(c, g):   # children built a snow fish
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, .42), (1.0, .36, .52)) - .03 * noise(x, y, z, 4) - .018 * np.abs(np.sin(x * 9) * np.sin(z * 9)), SNOWC, (-1.1, 1.1, -.45, .45, -.1, 1.0), .05); c.slab([(-.8, .35), (-1.3, .85), (-1.12, .42), (-1.32, .02)], .22, SNOWC, r=.06, k=.10); c.slab([(-.2, .8), (.05, 1.18), (.35, .82)], .16, SNOWC, r=.05, k=.08); [c.ball((.62, s * .27, .58), .06, char) for s in (-1, 1)]; c.torus((.93, 0, .38), .09, .025, 0xC0392B, 0); snow(c, 0, 0, 0, 1.2, .6, .12); c.torus((.38, 0, .42), .47, .07, stripes(0xC0392B, 0xEFE8DA, .16, 2), 0)
@kind('doghouse', 2.3, 2600)
def _(c, g):   # a sled dog asleep in his doorway
    c.P(lambda x, y, z: np.maximum(rbox(x, y, z, (0, .25, .36), (.5, .55, .42), .03), -np.maximum(np.hypot(x, (z - .30) * .85) - .27, y - .3)) + .014 * (np.abs(((x + y) / .2) % 1 - .5) > .44), tim(2, 0xA5402F, 0x73291E), (-.55, .55, -.35, .85, -.08, .82), .01); c.P(lambda x, y, z: np.maximum(np.maximum(z - 1.12 + np.abs(x) * .75, np.abs(y - .25) - .52), .72 - z), tim(2, 0xA5402F, 0x73291E), (-.6, .6, -.3, .8, .7, 1.15), .01)
    for s in (-1, 1):
        with c.at((s * .31, .22, .98), ay=s * 37): c.box((0, 0, -.02), (.86, 1.35, .06), oak, .015); rsnow(c, .07, .43, .67, .10)
    fur = lambda x, y, z: mix(paint(len(x), 0x8A8F98), 0xF1EEE8, ss(-z, -.18, -.10)); c.ball((.02, .05, .16), (.24, .36, .17), fur, .04); c.ball((.0, -.38, .17), (.14, .16, .13), fur, .04); c.ball((.0, -.54, .13), (.065, .09, .06), 0xF1EEE8, .03); c.ball((0, -.63, .15), .025, char); [c.slab([(s * .05, .25), (s * .10, .38), (s * .13, .24)], .05, 0x6B7078, (0, -.34, 0), .01) for s in (-1, 1)]; [c.rod((s * .13, -.2, .05), (s * .12, -.55, .04), .045, 0xF1EEE8) for s in (-1, 1)]; [c.box((s * .055, -.50, .185), (.045, .015, .012), char, .004) for s in (-1, 1)]
    c.lathe([(0, 0), (.15, 0), (.18, .10), (.14, .10), (.12, .03), (0, .03)], 0x3D6A92, (.62, -.55, -.01), .01)
@kind('lampstring', 7.5, 2600, vox=.0040)
def _(c, g):   # poles by the fire, bulbs strung between them (along x)
    P = (-5.2, 0, 5.2); [post(c, x, 0, -1.3, 3.35, .11) for x in P]   # deep: the ground falls away under the outer two
    for a, b in ((-5.2, 0), (0, 5.2)):
        L = [(a + (b - a) * t, 0, 3.22 - 1.9 * t * (1 - t)) for t in np.linspace(0, 1, 9)]; c.line(L, .032, 0x3A3A36, n=2)
        for k in range(1, 9): t = k / 9; g.ball((a + (b - a) * t, 0, 3.22 - 1.9 * t * (1 - t) - .13), (.085, .085, .11), WARM)
@kind('totem', 2.4, 3000)
def _(c, g):   # the welcome post at the end of the lane: a fish, an owl, a bear
    c.cyl((0, 0, -.2), .30, 2.35, grain(0x8E6544, 0x5C3D26, 2, 26, .5), .05)
    c.ball((0, -.06, .42), (.36, .32, .34), 0x6B4B38, .04); [c.ball((s * .24, -.05, .72), .10, 0x6B4B38, .03) for s in (-1, 1)]; c.ball((0, -.33, .36), (.15, .12, .11), 0xC9A06E, .02); c.ball((0, -.45, .40), .045, char); [c.ball((s * .13, -.34, .52), .035, char) for s in (-1, 1)]
    c.ball((0, -.05, 1.15), (.33, .30, .34), 0xB8875A, .04); [(c.ball((s * .13, -.30, 1.24), (.11, .05, .11), 0xF3EAD6), c.ball((s * .13, -.35, 1.24), .045, char), c.slab([(s * .18, 1.42), (s * .32, 1.62), (s * .34, 1.36)], .10, 0xB8875A, (0, -.08, 0), .02)) for s in (-1, 1)]; c.slab([(-.05, 1.16), (.05, 1.16), (0, 1.04)], .09, 0xE0A83E, (0, -.33, 0), .01)
    with c.at((0, -.05, 1.86)): fish(c, 0, 0, 0, 1.15, 0x3D7A92)
    snow(c, 0, 0, 2.20, .27, .27, .11); snow(c, 0, 0, 0, .55, .5, .16)

if __name__ == '__main__':
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); clay_words.clear(); want = (opt('--only') or '').split(',') if opt('--only') else list(KIND); prev = opt('--preview'); his, tr, info, glows = [], [], {}, {}
    for n in want:
        S, tris, vox, smoke, f = KIND[n]; c, g = Big('V_' + n, S, vox * (1.35 if prev else 1), tris), Big('G_' + n, S, .0044, 500); f(c, g); o = sculpt(c); low = o['low'] * S; cull(o, lambda q, nn: (nn[:, 2] < -.8) & (q[:, 2] * S + low < .02)); his.append(o); tr.append(tris); info[n] = (S, low); print('%-12s %7d faces %.0fs' % (n, len(o.data.polygons), time.time() - t0), flush=True)
        if g.parts:
            q = sculpt(g); only(q); m = q.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, 350 / len(q.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d'); glows[n] = (q, q['low'] * S)
    if prev:
        obs, gl, x, V = [], [], 0, {}
        for i, (n, o) in enumerate(zip(want, his)):
            S, low = info[n]; w = o.dimensions.x * S; x += w / 2 + .6; o.scale = (S,) * 3; o.location = (x, 0, low); obs.append(o)
            if n in glows: q, gz = glows[n]; q.scale = (S,) * 3; q.location = (x, 0, gz); q.data.color_attributes['Col'].data.foreach_set('color', [1, .75, .4, 1] * len(q.data.vertices)); gl.append(q)
            x += w / 2 + .6
        N = int(opt('--n', '2'))
        for k in range(N): X = x * (k + .5) / N; d = x / N; V[str(k)] = ((X + d * .12, -d * .82 - 2, 1.7 + d * .16), (X, 0, 1.0 + d * .05))
        preview(obs, gl, prev, V); sys.exit()
    los = bake(his, tr, 8192, 'Village'); print('baked %.0fs' % (time.time() - t0), flush=True); outs = []
    gm = glowmat('WindowGlow', WARM, 2.2)
    for n in want:
        S, low = info[n]; e = bpy.data.objects.new('V_' + n, None); bpy.context.collection.objects.link(e); o = los['V_' + n]; o.data = o.data.copy(); o.data.transform(Matrix.Translation((0, 0, low)) @ Matrix.Scale(S, 4)); o.location = (0, 0, 0); o.name = o.data.name = 'V_%sClay' % n; o.parent = e; outs += [e, o]
        if n in glows: q, gz = glows[n]; q.data.transform(Matrix.Translation((0, 0, gz)) @ Matrix.Scale(S, 4)); q.data.color_attributes.remove(q.data.color_attributes['Col']); q.data.materials.clear(); q.data.materials.append(gm); q.name = q.data.name = 'V_%sGlow' % n; q.parent = e; outs.append(q)
        if KIND[n][3]: m = bpy.data.objects.new('Smoke', None); bpy.context.collection.objects.link(m); m.location = KIND[n][3]; m.parent = e; outs.append(m)
    only(*outs); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_village.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('VILLAGE_OK %d kinds %.0fs' % (len(want), time.time() - t0))
