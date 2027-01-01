"""
The secret cellar (Kevin, 2026-12-31; docs/superpowers/specs/2026-12-31-secret-cellar-design.md): the bookcase with the book that opens the
floor, the trapdoor's underside, and Ada's cellar beneath the cabin. scripts/cellar.gd sets them down and moves them.

  blender.exe -b --factory-startup --python build_clay_cellar.py -- bookcase,cellar [--out <dir>] [--only Cellar_case] [--preview <png>]

The kit and the export are build_clay_props.py's. Cellar_room is drawn in the inn's own space (G: the game's x, y, z), the rest round its own origin.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_props import *
SETS.clear(); RES.update(bookcase=2048, cellar=4096, cider=1024)
G = lambda x, y, z: (x, -z, y)

DARK, DARK_D, OAK, OAK_D = 0x6E452D, 0x3E2517, 0xA8713F, 0x6C4324
BRASS_ = lumpy(0xC99A45, 0x8E6526, .5, 70); IRON_ = lumpy(0x3A3634, 0x24201F, .6, 60)
wood = lambda axis=0: grain(DARK, DARK_D, axis); oak = lambda axis=0: grain(OAK, OAK_D, axis)
X0, X1, Z0, Z1 = -1.30, .10, 1.28, 2.1333          # the hole in the floor: as cellar.gd HOLE
FLOOR, CEIL = -2.75, -.30                          # the cellar's
RX0, RX1, RZ0, RZ1 = -3.90, .45, -1.60, 2.35       # and its walls
AZ, AW, AH = 1.20, .95, 2.06                       # the way into the tunnel (build_clay_tunnel.py), in the wall at RX0: its middle, half its width, its height
def arch(y, z, g=0.0): u = np.abs(y + AZ); v = z - FLOOR; q = AH - AW; return np.where(v > q, np.hypot(u, v - q) - AW - g, u - AW - g)


# ================================================================ the bookcase
W, D, H = .86, .32, 2.10
SHELVES = (.10, .52, .92, 1.29, 1.67)              # tops of the boards the books stand on
SECRET = (.120, 1.29, .046, .262)                  # its x, its foot, how thick and how tall it is

def book(c, x, z, t, h, d, col, lean=0.0, bands=1, y=0.0, label=None):   # standing, its rounded spine to -Y; x its left side
    dk = '%06x' % col; dk = int(''.join('%02x' % int(int(dk[i:i + 2], 16) * .58) for i in (0, 2, 4)), 16); hide = lumpy(col, dk, .5, 55)
    with c.at((x + t / 2, -D / 2 + .052 + y, z), ay=lean):
        c.P(lambda a, b, e: smax(rbox(a, b, e, (0, d / 2, h / 2), (t / 2, d / 2, h / 2), .004), -(b + .012 - .45 * (a / t) ** 2 * t), .004) - .0006 * noise(a, b, e, 60), hide, (-t / 2, t / 2, -.012, d, 0, h), .0015)
        c.box((0, d / 2 + .004, .006), (t - .012, d + .002, h - .003), stripes(0xEBDDBE, 0xCDB98F, .0035, 0), .002)
        for k in range(bands):
            for q in (.16 + .10 * k, .84 - .10 * k): c.box((0, -.002, h * q), (t * .96, .014, .008), 0xC9A24E if bands > 1 or label else dk, .003)
        if label: c.box((0, -.005, h * .60), (t * .74, .012, h * .15), label, .003)

@prop('bookcase', 'Cellar_case', .0034)
def case(p):
    c = p.part('Case', 9000)
    for s in (-1, 1):
        c.box((s * (W / 2 - .022), 0, 0), (.044, D, H - .05), wood(2), .010, .002, .0015)
        c.box((s * (W / 2 - .030), -D / 2 - .004, .10), (.060, .022, H - .22), wood(2), .009)
        for k in range(3): c.rod((s * (W / 2 - .046 + .016 * k), -D / 2 - .016, .22), (s * (W / 2 - .046 + .016 * k), -D / 2 - .016, H - .22), .0040, grain(0x54331F, 0x301B10, 2))
        c.box((s * (W / 2 - .026), -.004, 0), (.070, D + .024, .075), wood(0), .012)
    c.box((0, D / 2 - .012, .05), (W - .06, .022, H - .10), grain(0x573421, 0x331D12, 2, 90), .004)
    for z in SHELVES: c.box((0, 0, z - .032), (W - .07, D - .02, .032), wood(0), .007, .002, .0012)
    c.box((0, -D / 2 + .012, .0), (W - .10, .030, .085), wood(0), .010)
    # the crown: a stepped cornice and a carved pine cone between two sprigs
    c.box((0, -.006, H - .085), (W + .02, D + .022, .040), wood(0), .012); c.box((0, -.012, H - .048), (W + .055, D + .040, .048), wood(0), .016)
    c.box((0, -D / 2 + .000, H - .185), (W - .10, .026, .105), wood(0), .012)
    y = -D / 2 - .018
    for i in range(5):
        r = .026 - .0035 * i
        for k in range(4 if i < 4 else 1): c.ball((r * (k - 1.5) * .62 if i < 4 else 0, y, H - .158 + i * .0125), (.0085, .008, .0095), oak(2), .002)
    for s in (-1, 1):
        for k in range(5): a = s * (.050 + .036 * k); c.line([(a, y, H - .130 + .004 * k), (a + s * .030, y - .003, H - .112 + .004 * k)], .0062, oak(0), .002); c.line([(a, y, H - .134 + .004 * k), (a + s * .030, y - .003, H - .152 + .004 * k)], .0062, oak(0), .002)
    b = p.part('Books', 15000)
    PAL = (0x8E3530, 0x3F6076, 0x6B7A4C, 0xB98336, 0x5A3F5E, 0x7A4A30, 0x2F5048, 0xA9573A, 0x4B5F86, 0xC0A06A, 0x702C33, 0x54624A)
    R = random_.Random(12)
    def row(z, x0, x1, tall, skip=(), lean_at=None):
        x, i = x0, 0
        while True:
            t = R.uniform(.024, .050); h = min(tall, R.uniform(.70, 1.0) * tall); d = R.uniform(.17, .215)
            for a, e in skip:
                if x + t > a and x < e: x = e
            if x + t > x1: break
            book(b, x, z, t - .0015, h, d, PAL[R.randrange(len(PAL))], bands=1 + (i % 3 == 0), y=R.uniform(-.004, .012), label=(0xE4D2A4 if i % 4 == 1 else None)); x += t; i += 1
    I = W / 2 - .050
    sx, sz, st, sh = SECRET
    row(1.29, -I, I - .020, .300, [(sx - st / 2 - .003, sx + st / 2 + .003)])
    row(1.67, -I + .20, I - .10, .235); row(.92, -I, I - .24, .300); row(.52, -I + .17, I, .315); row(.10, -I, I - .27, .345)
    for k, (w, h, col) in enumerate(((.20, .040, 0x3F6076), (.185, .034, 0x8E3530), (.17, .045, 0x6B7A4C))):   # three lying flat, a pear-shaped jar on them
        z = .52 + sum((.040, .034, .045)[:k]); b.box((-I + .085, -.02, z), (.150, w, h - .002), lumpy(col, 0x2A1C16, .35, 50), .006); b.box((-I + .087, -.018, z + .006), (.146, w + .004, h - .014), stripes(0xEBDDBE, 0xCDB98F, .0035, 2), .002)
    b.lathe([(0, 0)] + turned([(.030, .002), (.046, .030), (.040, .070), (.020, .098), (.022, .112)]) + [(0, .110)], lumpy(0x3E6E72, 0x23464A, .5, 40), (-I + .085, -.02, .640), .003)
    # a little globe on its stand, top left; a candle in brass, top right
    g = (-I + .095, -.02, 1.67); b.lathe([(0, 0), (.044, 0), (.040, .012), (.012, .022), (.009, .046), (0, .046)], oak(2), g, .003)
    b.ball((g[0], g[1], g[2] + .118), .062, lambda x, y, z: mix(lumpy(0x4F7C8C, 0x355C6C, .4, 30)(x, y, z), 0xB99A5C, 1.0 * (noise(x, y, z, 21) > .08))); b.torus((g[0], g[1], g[2] + .118), .071, .0042, BRASS_, 1, arc=lambda a, e: a - .030)
    q = (I - .045, -.03, 1.67); b.lathe([(0, 0), (.036, 0), (.038, .010), (.012, .014), (.012, .040), (.018, .046), (0, .046)], BRASS_, q, .002); b.rod((q[0], q[1], q[2] + .050), (q[0], q[1], q[2] + .125), .0125, lumpy(0xF0E4C8, 0xD6C39A, .4, 60)); b.rod((q[0], q[1], q[2] + .135), (q[0] + .002, q[1], q[2] + .150), .0016, 0x2A211C)
    # a carved bird beside the third row
    v = (I - .11, -.02, .92); b.box(v, (.12, .085, .018), oak(0), .006); b.rod((v[0], v[1], v[2] + .018), (v[0], v[1], v[2] + .070), .005, IRON_)
    b.P(lambda x, y, z: smin(ell(x, y, z, (v[0], v[1], v[2] + .105), (.058, .034, .038)), ell(x, y, z, (v[0] - .046, v[1], v[2] + .142), (.026, .024, .024)), .03), lambda x, y, z: mix(lumpy(0x9C5A3A, 0x6B3A26, .5, 40)(x, y, z), 0xE6CFA2, ss(-z, -v[2] - .100, -v[2] - .080)), (v[0] - .08, v[0] + .08, v[1] - .05, v[1] + .05, v[2] + .05, v[2] + .18), .002)
    b.rod((v[0] - .070, v[1], v[2] + .141), (v[0] - .088, v[1], v[2] + .137), .006, 0xC98A35, .001); b.rod((v[0] + .045, v[1], v[2] + .110), (v[0] + .105, v[1], v[2] + .128), .014, lumpy(0x7A4630, 0x54301F, .5, 40), .008)
    # the foot: a lidded box beside the tallest books
    b.box((I - .125, -.005, .10), (.235, .235, .150), grain(0x52664E, 0x35442F, 0), .012); b.box((I - .125, -.005, .250), (.250, .250, .034), grain(0x52664E, 0x35442F, 0), .012); b.box((I - .125, -.128, .205), (.040, .014, .050), BRASS_, .005)
    # the one with no title: moss-green leather, brass corners, standing a finger out of its row. Tips from its foot
    s = p.part('SecretBook', 900, .0020, pivot=('BookHinge', (sx, -D / 2 + .036, sz)))
    book(s, sx - st / 2, sz, st - .002, sh, .20, 0x3C6B4A, bands=2, y=-.018)
    for e in (.012, sh - .012): s.box((sx, -D / 2 + .031, sz + e - .010), (st * .98, .016, .020), BRASS_, .004)
    s.ball((sx, -D / 2 + .026, sz + sh * .52), (.011, .006, .011), BRASS_)


# ================================================================ the trapdoor's own underside: round its hinge, the leaf out along +Y; the boards on it are the floor's (cellar.gd)
@prop('bookcase', 'Cellar_leaf', .0040)
def leaf_(p):
    c = p.part('LeafUnder', 2600); L, B = X1 - X0, Z1 - Z0; h = L / 2
    c.box((0, B / 2, -.074), (L - .010, B - .010, .026), grain(0x5C3B28, 0x382216, 0, 90), .003)
    for s in (-1, 1): c.box((s * (h - .009), B / 2, -.070), (.012, B - .008, .064), wood(1), .002)
    for y in (.009, B - .009): c.box((0, y, -.070), (L - .008, .012, .064), wood(0), .002)
    for x in (-.50, 0, .50): c.box((x, B / 2, -.112), (.085, B - .10, .040), oak(1), .008, .002, .0012); [c.ball((x + u, v, -.113), (.009, .009, .005), IRON_) for u in (-.022, .022) for v in (.10, B / 2, B - .10)]
    for x in (-.36, .36): c.box((x, .19, -.088), (.050, .36, .012), IRON_, .004); c.rod((x - .035, .004, -.072), (x + .035, .004, -.072), .013, IRON_); [c.ball((x, v, -.090), (.010, .010, .006), IRON_) for v in (.08, .20, .32)]
    c.line([(.24, B - .16, -.085), (.23, B - .17, -.150), (.12, B - .17, -.175), (.01 + .12 - .11, B - .17, -.150), (.12 - .12, B - .16, -.085)], .013, lumpy(0xB89B68, 0x7F653C, .6, 160))   # a rope to pull it to


# ================================================================ the cellar
def cells(u, v, seed=0):   # round stones in a wall: nearest, second nearest, whose it is
    iu, iv = np.floor(u), np.floor(v); a = np.full(u.shape, 9.0); b = a.copy(); own = np.zeros(u.shape)
    h = lambda i, j, k: np.modf(np.abs(np.sin(i * 127.1 + j * 311.7 + k * 74.7 + seed) * 43758.5453))[0]
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            i, j = iu + di, iv + dj; d = np.hypot(u - i - .5 - .72 * (h(i, j, 1) - .5), v - j - .5 - .72 * (h(i, j, 2) - .5)); near = d < a
            b = np.where(near, a, np.minimum(b, d)); own = np.where(near, h(i, j, 3), own); a = np.where(near, d, a)
    return a, b, own
STONE = (0x9A8F82, 0x857A70, 0xAA9E8E, 0x786E66)
def stone_col(u, v, k, seed):
    def c(x, y, z):
        a, b, o = cells(u(x, y, z), v(x, y, z), seed); q = lumpy(0x958A7E, 0x6A615A, .6, 13)(x, y, z)
        for i, h in enumerate(STONE): q = np.where(((o * 4).astype(int) == i)[:, None], mix(q, h, .60), q)
        return mix(q, 0x3C322B, .92 * (1 - ss(b - a, .03, .17)))
    return of(c, 'stone')
def wall_(c, axis, at, s, a0, a1, seed, hole=None):   # its face at `at`, looking toward s along the axis (0 x, 1 y)
    U = (lambda x, y, z: (y if axis == 0 else x) / .40); V = lambda x, y, z: z / .27
    def d(x, y, z):
        a, b, _ = cells(U(x, y, z), V(x, y, z), seed); return (((x if axis == 0 else y) - at) * s - .050 * ss(b - a, .0, .42) - .006 * noise(x, y, z, 9)) * .72
    d_ = d if hole is None else lambda x, y, z: smax(d(x, y, z), -hole(y, z), .02)
    lo, hi = (at - .05, at + .075) if s > 0 else (at - .075, at + .05); r = (lo, hi, a0, a1) if axis == 0 else (a0, a1, lo, hi)
    c.P(d_, stone_col(U, V, 0, seed), (*r, FLOOR - .02, CEIL + .03), .002)

@prop('cellar', 'Cellar_room', .0125)
def room_(p):
    c = p.part('Walls', 22000)
    wall_(c, 0, RX0, 1, -RZ1, -RZ0, 3, arch); wall_(c, 0, RX1, -1, -RZ1, -RZ0, 5); wall_(c, 1, -RZ0, -1, RX0, RX1, 7); wall_(c, 1, -RZ1, 1, RX0, RX1, 9)
    a = p.part('Arch', 5200, .0085)   # a ring of cut stones round the way into the tunnel, and the wall's back as you ride home
    a.P(lambda x, y, z: smax(np.abs(x + 4.04) - .075 - .030 * ss(cells(y / .40, z / .27, 31)[1] - cells(y / .40, z / .27, 31)[0], 0, .42), -arch(y, z), .02) * .8, stone_col(lambda x, y, z: y / .40, lambda x, y, z: z / .27, 0, 31), (-4.16, -3.92, -AZ - 1.62, -AZ + 1.62, FLOOR - .04, FLOOR + 2.62), .002)
    q = AH - AW; cut_ = lambda i: of(lumpy((0xA89C8C, 0x968A7C, 0xB4A896)[i % 3], 0x6A6058, .6, 14), 'stone')
    for s in (-1, 1):
        for i in range(4): h = q / 4; a.box((-3.94, -AZ + s * (AW + .085), FLOOR + h * i + .004), (.34, .20 + .03 * (i % 2), h - .012), cut_(i + (s > 0)), .024, .003, .004)
    a.box((-4.03, -AZ, FLOOR - .115), (.36, 2 * AW + .10, .12), cut_(1), .020, .003, .004)   # the sill, between the two floors
    for i in range(11):
        t = pi * (i + .5) / 11
        with a.at((-3.94, -AZ + math.cos(t) * (AW + .10), FLOOR + q + math.sin(t) * (AW + .10)), ax=math.degrees(t) - 90): a.box((0, 0, -.115 - .02 * (i == 5)), (.34 + .05 * (i == 5), .262, .23 + .05 * (i == 5)), cut_(i), .024, .003, .004)
    f = p.part('Flags', 6500)   # worn flagstones
    U, V = (lambda x, y, z: x / .62), (lambda x, y, z: y / .54)
    f.P(lambda x, y, z: (z - FLOOR + .022 - .024 * ss(cells(U(x, y, z), V(x, y, z), 21)[1] - cells(U(x, y, z), V(x, y, z), 21)[0], .0, .13) - .003 * noise(x, y, z, 6)) * .8, stone_col(U, V, 0, 21), (RX0 - .02, RX1 + .02, -RZ1 - .02, -RZ0 + .02, FLOOR - .06, FLOOR + .03), .002)
    r = p.part('Ceiling', 9000, .0090)
    def plank(x0, x1, z0, z1, i): t = ((0x6B4731, 0x412A1C), (0x5F3E2A, 0x38241A), (0x75503A, 0x483020))[i % 3]; r.box(((x0 + x1) / 2, -(z0 + z1) / 2, CEIL), (x1 - x0, z1 - z0 - .008, .040), grain(*t, 0, 90), .006, .002, .0015)
    n = 13; w = (Z0 - .03 - RZ0) / n
    for i in range(n): plank(RX0, RX1, RZ0 + i * w, RZ0 + (i + 1) * w, i)
    for i in range(4): w4 = (Z1 - Z0 + .06) / 4; z = Z0 - .03 + i * w4; plank(RX0, X0 - .03, z, z + w4, i + 5); plank(X1 + .03, RX1, z, z + w4, i + 7)
    plank(RX0, RX1, Z1 + .03, RZ1, 4)
    for x in (-3.30, -2.35, -1.42): r.box((x, 0 - (RZ0 + RZ1) / 2, CEIL - .165), (.150, RZ1 - RZ0, .170), grain(0x7A5238, 0x482D1D, 1, 90, .6), .022, .004, .004)
    r.box((-.60, .5 * -(RZ0 + Z0 - .12), CEIL - .165), (.150, Z0 - .12 - RZ0, .170), grain(0x7A5238, 0x482D1D, 1, 90, .6), .022, .004, .004)   # stops short of the way down
    r.box(((X0 + RX1) / 2 - .06, -(Z0 - .10), CEIL - .150), (RX1 - X0 + .12, .130, .160), grain(0x7A5238, 0x482D1D, 0, 90, .6), .020, .004, .004)
    for x in (X0 - .012, X1 + .012): r.box((x, -(Z0 + Z1) / 2, CEIL - .02), (.018, Z1 - Z0 + .040, -CEIL + .012), wood(1), .003)   # the way down, boxed in; its top a hair under the floor's
    for z in (Z0 - .012, Z1 + .012): r.box(((X0 + X1) / 2, -z, CEIL - .02), (X1 - X0 + .040, .018, -CEIL + .012), wood(0), .003)
    for x, z in ((-1.42, Z0 - .10),): r.box((x, -z, FLOOR), (.140, .140, CEIL - .16 - FLOOR), grain(0x7A5238, 0x482D1D, 2, 90, .6), .024, .004, .004)
    # the stairs: down from X1 toward -x
    s = p.part('Stairs', 5200, .0070); N = 11; run = 1.83; ym = -(Z0 + Z1) / 2; a = math.degrees(math.atan2(-FLOOR, run)); LN = math.hypot(run, FLOOR)
    for i in range(1, N): s.box((X1 - run * i / N - .010, ym, FLOOR * i / N - .042), (.235, .740, .042), oak(1), .012, .003, .002)
    for g in (-1, 1):
        with s.at((X1 - run / 2, ym + g * .392, FLOOR / 2 - .03), ay=-a): s.box((-.02, 0, -.125), (LN - .16, .046, .250), grain(0x7A5238, 0x482D1D, 0, 90, .6), .012, .003, .002)
    ry = -(Z0 + .035)
    for t in (.52, .97): x = X1 - run * t; s.box((x, ry, FLOOR * t - .05), (.060, .060, .93), oak(2), .012)
    s.rod((X1 - run * .47, ry, FLOOR * .47 + .84), (X1 - run * 1.02, ry, FLOOR * 1.02 + .84), .027, oak(0))
    # the rack the casks lie on, against the back wall
    k = p.part('Rack', 2600, .0080)
    for z in (-1.32, -.86): k.box((-2.40, -z, FLOOR + .16), (2.50, .090, .110), oak(0), .014, .003, .003)
    for x in (-3.58, -2.80, -2.00, -1.22): k.box((x, 1.09, FLOOR), (.100, .62, .165), oak(1), .014, .003, .003)
    # shelves of jars, drawn against the left wall and stood against the back one, beside the desk
    j = p.part('Larder', 13000, .0055); JX = RX0 + .235
    with j.at((.36, 1.365 + JX, 0), az=-90):
        for z in (-.02, 1.38): j.box((JX, -z, FLOOR), (.300, .050, 1.78), wood(2), .010)
        for h in (.12, .58, 1.02, 1.44): j.box((JX, -.68, FLOOR + h - .034), (.300, 1.40, .034), wood(1), .008, .002, .0015)
        Q = random_.Random(4); JAM = ((0xA8323A, 0x6E1C28), (0xD98A2E, 0x9C571A), (0x7C8C3A, 0x4E5B22), (0x6A2F55, 0x401A36), (0xE0B84A, 0xA87C24))
        for h, z0, z1 in ((.58, .05, 1.28), (1.02, .05, .84), (1.44, .50, 1.28)):
            z = z0
            while z < z1:
                rr, hh = Q.uniform(.048, .062), Q.uniform(.125, .175); jx = JX + Q.uniform(-.02, .05); t = JAM[Q.randrange(5)]; y = -(z + rr)
                j.lathe([(0, 0)] + turned([(rr * .92, .004), (rr, .025), (rr, hh * .76), (rr * .74, hh * .92)]) + [(0, hh * .92)], lumpy(*t, .55, 28), (jx, y, FLOOR + h), .004)
                j.cyl((jx, y, FLOOR + h + hh * .92), rr * .90, .022, check(0xB8423A, 0xEFE3CB, .012, (0, 1)) if Q.random() < .5 else BRASS_, .006); j.box((jx + rr - .002, y, FLOOR + h + hh * .30), (.016, rr * .95, hh * .30), 0xEBDDBE, .003); z += rr * 2 + .022
        for i, z in enumerate((1.00, 1.235)): j.lathe([(0, 0), (.085, 0), (.120, .07), (.115, .150), (.085, .175), (.090, .195), (0, .19)], lumpy((0x8C6A4A, 0xB9A184)[i], 0x55402C, .5, 18), (JX, -z, FLOOR + 1.02), .006)
        for z0, h, w_ in ((.06, .12, .56), (.74, .12, .56)):   # apples and roots in low crates
            with j.at((JX + .01, -(z0 + w_ / 2), FLOOR + h), az=90): crate_(j, (0, 0, 0), w_, .27, .20)
            for i in range(22): j.ball((JX + .01 + Q.uniform(-.085, .085), -(z0 + Q.uniform(.07, w_ - .07)), FLOOR + h + Q.uniform(.11, .185)), Q.uniform(.034, .042), lumpy(*(((0xB4382E, 0xC98A35), (0xA62C2A, 0x7C1E20))[i % 2] if z0 < .5 else (0xB98F58, 0x7F5C34)), .55, 16), .004)
    # Ada's desk against the right wall, under the lantern's light
    d = p.part('Desk', 7000, .0055); X, Z = RX1 - .36, -.45
    d.box((X, -Z, FLOOR + .725), (.560, 1.12, .045), oak(1), .012, .002, .0015); d.box((X + .02, -Z, FLOOR + .615), (.470, 1.00, .110), wood(1), .008)
    for sx in (-1, 1):
        for sz in (-1, 1): d.box((X + sx * .225, -Z + sz * .49, FLOOR), (.062, .062, .72), wood(2), .012)
    for sz in (-1, 1): d.box((X - .222, -Z + sz * .245, FLOOR + .630), (.020, .44, .085), oak(1), .006); d.ball((X - .242, -Z + sz * .245, FLOOR + .672), .014, BRASS_)
    T = FLOOR + .770
    for i, (w_, col) in enumerate(((.25, 0x702C33), (.23, 0x2F5048), (.21, 0xB98336))):
        with d.at((X + .12, -Z + .36, T + .036 * i), az=8 - 11 * i): d.box((0, 0, 0), (.170, w_, .034), lumpy(col, 0x2A1C16, .35, 50), .006); d.box((.003, 0, .006), (.170, w_ - .008, .022), stripes(0xEBDDBE, 0xCDB98F, .0035, 2), .002)
    d.lathe([(0, 0), (.030, 0), (.034, .030), (.016, .044), (.018, .054), (0, .050)], lumpy(0x2C3E54, 0x18242F, .4, 40), (X + .14, -Z - .02, T), .003); d.line([(X + .14, -Z - .02, T + .035), (X + .16, -Z + .01, T + .13), (X + .20, -Z + .05, T + .23)], .0035, 0xEFE6D2, .010)
    with d.at((X - .08, -Z - .02, T), az=96):   # her letter, held down by a pebble
        d.box((0, 0, 0), (.150, .205, .005), lambda x, y, z: mix(lumpy(0xF0E4C6, 0xD8C49A, .4, 14)(x, y, z), 0x4A3A34, .80 * ((np.abs(np.modf(np.abs(y) / .021)[0] - .5) < .13) & (np.abs(x) < .056 - .02 * (np.sin(np.floor(y / .021) * 5) > .4)) & (np.abs(y) < .080) & (noise(x, y, z, 210) > -.35))), .002)
    d.ball((X - .02, -Z + .055, T + .014), (.026, .020, .014), lumpy(0x8A857E, 0x5E5A55, .5, 40))
    for k in range(3): d.rod((X - .52 + .13 * math.cos(k * tau / 3 + .4), -Z + .13 * math.sin(k * tau / 3 + .4), FLOOR + .01), (X - .52 + .07 * math.cos(k * tau / 3 + .4), -Z + .07 * math.sin(k * tau / 3 + .4), FLOOR + .44), .019, oak(2), .016)
    d.cyl((X - .52, -Z, FLOOR + .435), .165, .038, oak(0), .012)
    m = p.part('Rug', 2200, .0060); m.P(lambda x, y, z: smax(np.hypot((x + 1.55) / 1.0, (y - .30) / .72) - 1.0 * .78, np.abs(z - FLOOR - .012) - .013 - .004 * np.abs(np.sin(np.hypot((x + 1.55), (y - .30) / .72) * 62)), .006), lambda x, y, z: np.stack([rgb((0x8E3530, 0xE0CFAE, 0x5E6B45, 0xB98336)[int(i) % 4]) for i in np.hypot((x + 1.55), (y - .30) / .72) / .1013]), (-2.36, -.74, -.29, .89, FLOOR - .01, FLOOR + .035), .001)

@prop('cellar', 'Cellar_tin', .0022)
def tin(p):   # Ada's tin of savings; its lid lifts from the back (+Y)
    red = lumpy(0xA23A32, 0x6B221F, .5, 30); c = p.part('TinBox', 900); c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .045), (.095, .065, .045), .014), -rbox(x, y, z, (0, 0, .060), (.088, .058, .052), .010), .003), red, (-.10, .10, -.07, .07, 0, .092))
    c.box((0, -.0655, .020), (.070, .004, .040), 0xE8D3A0, .003)
    l = p.part('TinLid', 700, pivot=('TinHinge', (0, .064, .086))); l.box((0, 0, .082), (.200, .140, .026), red, .012); l.torus((0, 0, .108), .032, .003, BRASS_, 2)
    q = p.part('TinCoins', 1500); R = random_.Random(9)
    for i in range(34): a, e = R.uniform(0, tau), math.sqrt(R.random()); q.cyl((.072 * e * math.cos(a), .043 * e * math.sin(a), .050 + .0007 * i), .0135, .0042, lumpy(0xE2B04A, 0xA87426, .5, 120), .0014)

@prop('cellar', 'Cellar_cask', .0060)
def cask(p):   # lying along Y on its cradle, its head and tap to -Y; the origin under its middle, at the rack's top
    c = p.part('CaskBody', 5200); L, R0, R1, Zc = .74, .225, .290, .305
    rad = lambda y: R1 - (R1 - R0) * (y / (L / 2)) ** 2; ang = lambda x, z: np.arctan2(x, z - Zc) / tau * 20
    def d(x, y, z): q = np.hypot(x, z - Zc); return smax(smax(q - rad(y) + .004 * (1 - ss(.5 - np.abs(np.modf(np.abs(ang(x, z)) + 40)[0] - .5), 0, .09)), np.abs(y) - L / 2, .010), -smax(q - rad(y) + .030, L / 2 - .030 - np.abs(y), .004), .006) * .9
    def col(x, y, z): return grain(0xA8713F, 0x6C4324, 1, 90)(x, y, z) * (.86 + .22 * np.modf(np.abs(np.sin(np.floor(ang(x, z)) * 12.9)) * 437.5)[0])[:, None]
    c.P(d, col, (-R1 - .01, R1 + .01, -L / 2 - .01, L / 2 + .01, Zc - R1 - .01, Zc + R1 + .01), .002)
    for y, w in ((-.335, .042), (-.185, .034), (.185, .034), (.335, .042)): c.P(lambda x, a, z, y=y, w=w: smax(np.abs(np.hypot(x, z - Zc) - rad(a) - .001) - .0055, np.abs(a - y) - w / 2, .003), IRON_, (-R1 - .02, R1 + .02, y - w, y + w, Zc - R1 - .02, Zc + R1 + .02), .001)
    c.cyl((0, 0, Zc + R1 - .012), .030, .034, oak(2), .008)   # the bung
    y = -L / 2; c.rod((0, y + .04, Zc - .125), (0, y - .085, Zc - .125), .0175, BRASS_); c.rod((0, y - .070, Zc - .125), (0, y - .078, Zc - .180), .0145, BRASS_)
    k = p.part('CaskTap', 300, .0030, pivot=('TapPivot', (0, y - .045, Zc - .110))); k.rod((0, y - .045, Zc - .115), (0, y - .045, Zc - .070), .009, BRASS_); k.rod((-.034, y - .045, Zc - .066), (.034, y - .045, Zc - .066), .0095, oak(0))
    s = p.part('CaskSlate', 400, .0030); s.box((0, y + .010, Zc + .010), (.200, .016, .110), oak(0), .006); s.box((0, y + .003, Zc + .020), (.176, .010, .090), lumpy(0x2E3436, 0x1E2325, .5, 40), .003)   # what the game writes on
    t = p.part('CaskChock', 500); [t.box((g * .20, q, 0), (.150, .080, .115), oak(0), .012) for g in (-1, 1) for q in (-.23, .23)]


# ================================================================ two mugs of cider: the coffee's tray and mugs in moss and honey glaze, amber in them. Parts keep the coffee's names (CoffeeTop: liquids.gd, guest.gd)
@prop('cider', 'Treat_cider', .0010)
def cider_tray(p):
    def drink(x0, s_):
        def c(x, y, z):   # clear amber, darker toward the middle, a ring of small bubbles where it meets the wall
            u, v = x - x0, y; q = np.hypot(u, v); k = mix(lumpy(0xD9861F, 0xB96512, .5, 60)(x, y, z), 0x9A4A0C, .45 * (1 - ss(q, .004, .026)))
            k = mix(k, 0xF0C56A, .60 * ss(q, .0300, .0335))
            for j in range(26): a = j * 2.4 + s_; r_ = .0322 - .0016 * (j % 4) - .010 * (j % 7 == 0); k = mix(k, 0xFFE9B0, .85 * ss(.0012 + .0004 * (j % 3) - np.hypot(u - r_ * math.cos(a), v - r_ * math.sin(a)), 0, .0005))
            return k
        return c
    coffee_tray(p, 'Treat_cider', ((0x6E7F45, 0x475428), (0xC9923C, 0x8E5F20)), drink)


def one_sided(sculpt_):   # the backs of the walls, the floor and the ceiling are never seen: gone before the bake, so what is seen has the map to itself
    def f(c):
        o = sculpt_(c); low = o['low']; n = c.name.rpartition('|')[2]
        if n in ('Walls', 'Flags', 'Ceiling') and c.name.startswith('Cellar_room'):
            def back(q, nn):
                x, y, z = q[:, 0], q[:, 1], q[:, 2] + low
                if n == 'Walls': return (x < RX0 - .030) | (x > RX1 + .030) | (y > -RZ0 + .030) | (y < -RZ1 - .030) | (z < FLOOR - .015)
                if n == 'Flags': return z < FLOOR - .040
                hole = (x > X0 - .05) & (x < X1 + .05) & (y < -Z0 + .05) & (y > -Z1 - .05); return (z > CEIL + .025) & ~hole
            cull(o, back)
        return o
    return f


if __name__ == '__main__':
    import build_clay_props; from clay_front import cull; build_clay_props.sculpt = one_sided(build_clay_props.sculpt)
    bpy.ops.wm.read_factory_settings(use_empty=True); kinds = A[0].split(',')
    if '--preview' in A: preview(kinds, os.path.abspath(A[A.index('--preview') + 1]))
    else:
        for k in kinds: build(k)
