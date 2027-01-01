"""
What the town's food places sell, in clay, and the menus on their counters (Christian, 2026-12-25). The look is the shops':
clay_kit.py makes it. scripts/town_food.gd puts it in the keeper's hands; data/menus.gd says who sells what.

  blender.exe -b --factory-startup --python build_food.py -- food|menus|fair [--only pie,burger] [--preview <file.png>] [--out <dir>]

Writes <out>/food.glb, menus.glb or carnival_food.glb (default godot/assets/models), then import and tools/tripo/vram.sh.
food.glb: a node a thing, its base on its origin, its front -Y (Godot +Z). `<id>_0`, `_1`, `_2` are a thing whole and after each
bite. A drink is `<id>_0` with `<id>_fill`, which town_food.gd lowers a sip at a time.
menus.glb: `Menu_<shop>`, lying face up, its top edge toward +Y. The list itself is drawn by menu_page.gd on PAGE.
"""
import bpy, math, os, random, sys, time
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_kit import *
A = sys.argv[sys.argv.index('--') + 1:]
def opt(k, d=None): return A[A.index(k) + 1] if k in A else d
OUT = opt('--out', os.path.join(HERE, '..', '..', 'godot', 'assets', 'models'))
CREAM, INK, BRASS, STEEL, RED, RED2, WHITE = 0xEFE3C8, 0x2E2620, 0xC99A45, 0x9AA0A2, 0xB8322A, 0x8A2019, 0xF6F0E2
CRUST, CRUST2, CRUMB, CHERRY, CHERRY2, LEAF, KRAFT, KRAFT2, GLASS = 0xDDA85A, 0xA8682A, 0xF3DFAE, 0xA3161C, 0x6A0A10, 0x5C8A3E, 0xC99F6B, 0xA67E4C, 0xC6DADC
CHOC, CHOC2, CHEESE, TOMATO, PINK, MINT, VAN, VAN2 = 0x5A3018, 0x3E2010, 0xF0B93C, 0xC8402E, 0xF0A8B4, 0xA8DCC0, 0xF8EED6, 0xE6D2A6
def crust(f=70, t=.6): return lumpy(CRUST, CRUST2, t, f)
MAKE = {}
def piece(name, tris=2200, vox=.0016, stages=1):
    def reg(f):
        for i in range(stages): MAKE['%s_%d' % (name, i)] = (f if stages == 1 else (lambda c, i=i: f(c, i)), vox, tris)
        return f
    return reg
def fill(name, tris=700, vox=.0016):
    def reg(f): MAKE[name + '_fill'] = (f, vox, tris); return f
    return reg
def bite(c, balls, crumb=CRUMB):
    """Takes mouthfuls (centre, radius) out of all that is there, tooth marks round the edge, and shows the crumb."""
    def g(x, y, z):
        d = np.full(np.shape(x), 1.0)
        for (a, b, e), r in balls: t = np.arctan2(y - b, x - a); d = smin(d, np.sqrt((x - a) ** 2 + (y - b) ** 2 + ((z - e) * .25) ** 2) - r - .0014 * np.abs(np.sin(t * r * 260)), .010)
        return d
    c.bitten = True
    for i, (d, col, box, k) in enumerate(c.parts):
        c.parts[i] = (lambda x, y, z, d=d: smax(d(x, y, z), -g(x, y, z), .0015), lambda x, y, z, col=col: mix(col(x, y, z), crumb, .8 * ss(g(x, y, z), .0032, .0008)) if crumb else col(x, y, z), box, k)
def wedge(x, y, tip, r, half):   # a slice, its point at y = tip and its crust at y = tip + r
    v = y - tip; return np.maximum(np.abs(x) * math.cos(half) - v * math.sin(half), np.hypot(x, v) - r)
def plate(c, r=.085, col=WHITE, rim=RED):
    c.lathe([(0, 0), (r * .60, 0), (r, .013), (r - .005, .016), (r * .58, .006), (0, .006)], col, r=.0022); c.torus((0, 0, .0165), r - .004, .0026, rim)
def liner(c, r0, r1, h, col, n=22): c.lathe([(0, 0), (r0, 0), (r1, h), (r1 - .004, h), (r0 - .003, .005), (0, .005)], col, r=.0014, ribs=n, rib=.0024)
def sprinkles(c, pts, r=.0021, seed=3):
    rng = random.Random(seed)
    for p in pts: a = rng.uniform(0, pi); o = np.array([math.cos(a), math.sin(a), 0]) * .0036; c.rod(tuple(np.array(p) - o), tuple(np.array(p) + o), r, rng.choice((0xE2B53A, 0x5AA0C8, 0x7AB05A, 0xE87A94, 0xFFFFFF)), k=.0004)
def scoop(c, at, r, col, dark): c.P(lambda x, y, z: smin(ell(x, y, z, at, (r, r, r * .94)), np.hypot(np.hypot(x - at[0], y - at[1]) - r * .86, z - at[2] + r * .42) - r * .20 - r * .06 * np.sin(np.arctan2(y - at[1], x - at[0]) * 9), r * .18) - r * .028 * noise(x, y, z, 5.5 / r), lumpy(col, dark, .45, 3.2 / r), sum(((v - r * 1.2, v + r * 1.2) for v in at), ()), r * .05)
def cream(c, at, r, k=1.0): c.P(lambda x, y, z: np.minimum(ell(x, y, z, (at[0], at[1], at[2]), (r, r, r * .5 * k)), ell(x, y, z, (at[0], at[1], at[2] + r * .42 * k), (r * .62, r * .62, r * .55 * k))) - r * .06 * np.sin(np.arctan2(y - at[1], x - at[0]) * 5 + z * 260), 0xFFF9F0, (at[0] - r * 1.2, at[0] + r * 1.2, at[1] - r * 1.2, at[1] + r * 1.2, at[2] - r * .6, at[2] + r * 1.2 * k), .002)
def cherry(c, at, r=.0095): c.ball(at, r, 0xB3181E, k=.001); c.line([(at[0], at[1], at[2] + r * .8), (at[0] + .004, at[1], at[2] + r * 2), (at[0] + .011, at[1], at[2] + r * 2.7)], .0014, 0x5A7A34)
def straw(c, p, q, col=RED): c.rod(p, q, .0042, stripes(WHITE, col, .016, 2), k=.0008)


# ---------------------------------------------------------------- cups. A handle is on +X, the right hand's side
def mug(c, col, r=.042, h=.088, band=None, band2=None):
    c.cup((0, 0, 0), r, h, col, wall=.0065, r0=r * .9)
    c.torus((r + .006, 0, h * .5), h * .29, .0066, col, axis=1, arc=lambda x, z: -x - .010)
    if band: c.torus((0, 0, h * .80), r * .985, .0032, band, flat=1.6)
    if band2: c.torus((0, 0, h * .20), r * .93, .0032, band2, flat=1.6)
def pool(c, r, z, col, th=.005): c.cyl((0, 0, z), r, th, col, .0014)
@piece('dinercoffee', 1800)
def _(c): mug(c, WHITE, band=RED)
@piece('cafecoffee', 1800)
def _(c): mug(c, 0x3F6A70, band=CREAM, band2=0x2C4C52)
for n in ('dinercoffee', 'cafecoffee'): fill(n, 260)(lambda c: pool(c, .0350, .070, lumpy(0x3E2212, 0x6A4022, .4, 90)))
@piece('cappuccino', 1900)
def _(c): c.cup((0, 0, 0), .050, .066, 0xC9685A, wall=.0065, r0=.030); c.torus((.053, 0, .036), .019, .0062, 0xC9685A, axis=1, arc=lambda x, z: -x - .010); c.torus((0, 0, .061), .0490, .0026, CREAM)
@fill('cappuccino', 500)
def _(c):   # a heart poured in the foam
    def art(x, y, z): X, Y = x / .020, (y + .002) / .020; q = (X * X + Y * Y - 1) ** 3 - X * X * Y ** 3; return mix(mix(paint(len(x), 0xB07A48), 0x8A5630, .6 * ss(np.hypot(x, y), .030, .041)), 0xFFF6E4, ss(-q, -.05, .10))
    c.lathe([(0, .050), (.0405, .050), (.0415, .055), (.030, .058), (0, .059)], art, r=.001)
@piece('cocoa', 2000)
def _(c):
    mug(c, 0xE2B53A, .044, .090, WHITE)
    for a in (-120, -90, -60): t = math.radians(a); c.ball((.0425 * math.cos(t), .0425 * math.sin(t), .040), (.0070, .0040, .0070), WHITE, k=.001)
@fill('cocoa', 900)
def _(c):
    pool(c, .0368, .070, 0x7A4A2A)
    for x, y, a in ((-.012, .010, 20), (.012, .012, 60), (.002, -.014, -15), (-.020, -.010, 40), (.021, -.008, 5)):
        with c.at((x, y, .072), az=a): c.box((0, 0, 0), (.014, .014, .011), 0xFFF9F0, .0045)
@piece('papercoffee', 1900, .0011)
def _(c):   # Hollis Oil & Gas's, lid on
    c.lathe([(0, 0), (.029, 0), (.040, .104), (0, .104)], WHITE, r=.0018); c.lathe([(0, .030), (.0338, .030), (.0384, .072), (0, .072)], KRAFT, r=.0016); c.lathe([(0, .102), (.0425, .102), (.0425, .108), (.038, .111), (.037, .118), (0, .117)], INK, r=.0014)
    c.box((0, -.024, .1185), (.014, .005, .0015), 0x141010, .0006); printed(c, 'HOT', .051, .013, RED, cone_(.0321, .0432, .104))
@piece('slush', 2100, .0011)
def _(c): c.cup((0, 0, 0), .043, .112, lambda x, y, z: mix(paint(len(x), 0xE4EEF0), 0x5AA0C8, 1.0 * ((np.abs(z - .030) < .004) | (np.abs(z - .044) < .002))), wall=.004, r0=.030); straw(c, (.004, .008, .02), (.024, .022, .175)); printed(c, 'SLUSH', .072, .0115, 0x35688A, cone_(.030, .0430, .112))
@fill('slush', 1100)
def _(c): c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .100), (.0385, .0385, .034)) - .0022 * noise(x, y, z, 210), .092 - z, .003), lumpy(0xD8283A, 0xF0808A, .7, 190), (-.043, .043, -.043, .043, .090, .138), .002)
@piece('soda', 1900)
def _(c):
    c.lathe([(0, 0), (.031, 0), (.043, .120), (0, .120)], lambda x, y, z: np.where((np.sin(np.arctan2(y, x) * 9) > 0)[:, None], rgb(0x8A2433), rgb(WHITE)), r=.002); c.lathe([(0, .118), (.0455, .118), (.0455, .125), (0, .127)], WHITE, r=.0014)
    straw(c, (0, 0, .12), (.014, .004, .182)); c.torus((0, 0, .062), .0368, .0045, BRASS, flat=3.0)
def glass(c, col=GLASS, r=.043, h=.150): c.lathe([(0, 0), (.034, 0), (.034, .006), (.011, .015), (.011, .024), (.027, .042), (r, h), (r - .0055, h), (.022, .050), (0, .046)], col, r=.0018, ribs=12, rib=.0020)
@piece('shake', 2300)
def _(c): glass(c, lambda x, y, z: mix(paint(len(x), GLASS), 0xDDB07A, .8 * ss(z, .040, .050))); straw(c, (.010, .010, .06), (.026, .020, .222), 0xC97A2E)
@fill('shake', 1200)
def _(c): pool(c, .0355, .138, 0xE4BC86); cream(c, (0, 0, .150), .034); cherry(c, (-.002, -.002, .184)); c.line([(-.018, -.022, .152), (.0, -.026, .160), (.016, -.020, .154)], .0028, 0xB8702A)
@piece('float', 2300)
def _(c): mug(c, lambda x, y, z: mix(paint(len(x), GLASS), 0x7A4022, .85 * ss(z, .014, .020) * ss(-z, -.112, -.106)), .043, .124); straw(c, (.010, .012, .04), (.026, .022, .196))
@fill('float', 1200)
def _(c): c.P(lambda x, y, z: smax(np.hypot(x, y) - .0355, np.abs(z - .106) - .007, .004) - .002 * noise(x, y, z, 170), lumpy(0xE8CFA0, 0xC9A060, .5, 150), (-.038, .038, -.038, .038, .096, .117), .003); scoop(c, (-.002, -.002, .121), .026, VAN, VAN2)
@piece('chili', 2000)
def _(c): c.cup((0, 0, 0), .066, .056, lambda x, y, z: mix(paint(len(x), RED), WHITE, 1.0 * (np.abs(z - .044) < .003)), wall=.007, r0=.036); c.rod((.018, .012, .040), (.058, .044, .082), .0035, STEEL); c.ball((.066, .050, .090), (.012, .010, .007), STEEL)
@fill('chili', 1300)
def _(c):
    pool(c, .0530, .038, lumpy(0x8E2E18, 0x5E1A0E, .6, 110)); rng = random.Random(5)
    for i in range(20): a = i * 2.4; q = .0105 * math.sqrt(i + .3); c.ball((q * math.cos(a), q * math.sin(a), .0435), (.0060, .0042, .0036), rng.choice((0x6A2418, 0x4A1810, 0xB8482A)), k=.001)
    c.ball((-.010, -.012, .047), (.014, .012, .006), 0xFBF6EA)
    for i in range(9): a = i * 2.4; c.rod((-.010 + .016 * math.cos(a), -.012 + .013 * math.sin(a), .050), (-.004 + .016 * math.cos(a), -.010 + .013 * math.sin(a), .050), .0018, CHEESE, k=.0004)


# ---------------------------------------------------------------- eaten out of the hand, or off a plate in it
@piece('pancakes', 2600, stages=3)
def _(c, s):
    n = (3, 3, 1)[s]
    plate(c, .090)
    def cut(x, y): return np.full(np.shape(x), -1.0) if s == 0 else -wedge(x, -y, 0, 1, .62) if s == 1 else -(y + .004)
    for i in range(n):
        X, Y, z0 = .003 * math.sin(i * 2.2), .003 * math.cos(i * 3.1), .007 + i * .0115
        c.P(lambda x, y, z, X=X, Y=Y, z0=z0: smax(smax(np.hypot(x - X, y - Y) - .060 - .0015 * np.sin(np.arctan2(y, x) * 5 + z0 * 400), np.abs(z - z0 - .0055) - .0055, .005), cut(x, y), .0015), lambda x, y, z, z0=z0: mix(mix(paint(len(x), 0xF0D08C), 0xC07A34, .95 * ss(np.abs(z - z0 - .0055), .0026, .0048)), 0xA8602A, .3 * ss(noise(x, y, z, 60), .1, 1)), (-.068, .068, -.068, .068, z0, z0 + .012), .001)
    top = .007 + n * .0115
    syr = lambda x, y, z: smax(smax(np.hypot(x, y) - .040 - .011 * np.sin(np.arctan2(y, x) * 5 + .5) - .004 * np.sin(np.arctan2(y, x) * 8), np.abs(z - top) - .0022, .002), cut(x, y), .001)
    c.P(syr, 0x8A4214, (-.060, .060, -.060, .060, top - .003, top + .003), .002)
    if s == 0: [c.line([(.052 * math.cos(a), .052 * math.sin(a), top), (.0645 * math.cos(a), .0645 * math.sin(a), top - .008), (.0650 * math.cos(a), .0650 * math.sin(a), top - h)], .0034, 0x8A4214, .0044) for a, h in ((-1.2, .024), (-2.1, .018), (.2, .022), (2.4, .02))]
    if s < 2:
        with c.at((0, .010, top + .001), az=18): c.box((0, 0, 0), (.020, .020, .008), 0xFBE08A, .003)
@piece('grilledcheese', 2400, stages=3)
def _(c, s):   # half a sandwich in its paper, the cheese getting away
    tri = [(-.060, -.036), (.060, -.036), (0, .050)]
    for z in (0, .021): c.flat(tri, .015, lambda x, y, z_, z=z: mix(lumpy(0xDE9E44, 0x9A5A20, .7, 80)(x, y, z_), 0xF3DFAE, ss(np.abs(z_ - z - .0075), .0062, .0040)), (0, 0, z + .004), .006, k=.001)
    c.flat([(-.058, -.037), (.058, -.037), (0, .046)], .007, CHEESE, (0, 0, .0185), .005); [c.line([(x, -.040, .022), (x, -.046, .017), (x, -.046, .017 - h)], .0044, CHEESE, .0055) for x, h in ((-.024, .008), (.018, .013))]
    if s: bite(c, [((-.004, .050, .02), .024), ((.018, .030, .02), .018)] + ([((-.022, .020, .02), .022), ((.006, .012, .02), .022), ((.034, .006, .02), .018)] if s == 2 else []))
    c.flat([(-.072, -.052), (.072, -.052), (.060, -.006), (.020, -.014), (-.024, -.008), (-.062, -.012)], .003, check(WHITE, RED, .018), (0, 0, 0), .002)
@piece('pieslice', 2600, stages=3)
def _(c, s):
    plate(c, .080); T, R, H = -.058, .112, .40; w = lambda x, y, g=0.0: wedge(x, y, T, R + g, H)
    c.P(lambda x, y, z: smax(w(x, y), np.abs(z - .011) - .005, .002), crust(), (-.05, .05, -.06, .06, .005, .017), .001); c.P(lambda x, y, z: smax(w(x, y, -.006), np.abs(z - .024) - .011, .003) - .0012 * noise(x, y, z, 240), lumpy(CHERRY, CHERRY2, .6, 150), (-.05, .05, -.06, .06, .012, .038), .001)
    for i, (x, y) in enumerate(((0, -.022), (-.012, .006), (.012, .002), (-.020, .030), (.004, .026), (.024, .030))): c.ball((x, y, .034), .0085, 0xB0202A, k=.001)
    for o in (-.024, 0, .024): c.P(lambda x, y, z, o=o: smax(smax(np.abs(x * .8 + y * .6 - o) - .0052, np.abs(z - .041) - .0036, .002), w(x, y), .001), crust(), (-.05, .05, -.06, .06, .036, .046), .001); c.P(lambda x, y, z, o=o: smax(smax(np.abs(x * .8 - y * .6 - o + .006) - .0052, np.abs(z - .0435) - .0036, .002), w(x, y), .001), crust(), (-.05, .05, -.06, .06, .038, .049), .001)
    c.P(lambda x, y, z: smax(np.hypot(np.hypot(x, y - T) - R + .001, z - .036) - .0095 - .0016 * np.sin(np.arctan2(x, y - T) * 44), np.abs(x) * math.cos(H) - (y - T) * math.sin(H), .002), crust(), (-.052, .052, .03, .066, .024, .048), .002)
    dish, c.parts = c.parts[:2], c.parts[2:]   # (nobody bites the plate)
    if s: bite(c, [((0, -.058, .03), .034), ((-.012, -.034, .03), .014), ((.012, -.034, .03), .014)] if s == 1 else [((0, -.040, .03), .046), ((-.022, -.002, .03), .017), ((.0, .008, .03), .015), ((.022, -.002, .03), .017)], None)
    c.parts = dish + c.parts
    if s == 0: cream(c, (0, .014, .050), .015)
@piece('muffin', 2200, stages=3)
def _(c, s):
    c.P(lambda x, y, z: smin(ell(x, y, z, (0, 0, .046), (.040, .040, .026)), np.hypot(np.hypot(x, y) - .031, z - .044) - .0085, .008) - .0014 * noise(x, y, z, 130), crust(60, .7), (-.044, .044, -.044, .044, .034, .076), .002); c.cyl((0, 0, .004), .029, .040, CRUMB, .002)
    for i in range(13): a = i * 2.4; q = .0088 * math.sqrt(i + .3); c.ball((q * math.cos(a), q * math.sin(a), .046 + .0245 * math.sqrt(max(0, 1 - (q / .041) ** 2))), .0052, 0x3E3A6E, k=.001)
    if s: bite(c, [((-.016, -.034, .062), .020), ((.012, -.036, .062), .019)] + ([((-.018, -.016, .066), .030), ((.020, -.018, .066), .030)] if s == 2 else []))
    liner(c, .024, .033, .040, 0xC9685A)
@piece('cinnamonroll', 2600, stages=3)
def _(c, s):
    def swirl(x, y): r = np.hypot(x, y); return ((r - .0092 * np.arctan2(y, x) / tau) / .0092) % 1
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .046 - .0024 * np.sin(np.arctan2(y, x)), np.abs(z - .018) - .018, .010) + .0040 * bump(swirl(x, y), .5, .13) * ss(z, .026, .034), lambda x, y, z: mix(crust(60, .4)(x, y, z), 0x6A3414, .95 * bump(swirl(x, y), .5, .16) * ss(z, .024, .032)), (-.052, .052, -.052, .052, 0, .038), .002)
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .034 - .007 * np.sin(np.arctan2(y, x) * 5 + 1) - .003 * np.sin(np.arctan2(y, x) * 9), np.abs(z - .0365 + .004 * bump(swirl(x, y), .5, .2)) - .0030, .003), 0xFFF6E6, (-.046, .046, -.046, .046, .028, .044), .002)
    for a, h in ((-1.4, .020), (-2.3, .013), (.3, .016), (2.0, .018)): c.line([(.036 * math.cos(a), .036 * math.sin(a), .037), (.0465 * math.cos(a), .0465 * math.sin(a), .031), (.0480 * math.cos(a), .0480 * math.sin(a), .032 - h)], .0040, 0xFFF6E6, .0046)
    if s: bite(c, [((-.020, -.046, .02), .021), ((.010, -.048, .02), .020)] + ([((-.040, -.026, .02), .030), ((-.010, -.030, .02), .032), ((.022, -.032, .02), .030), ((.046, -.036, .02), .024)] if s == 2 else []))
@piece('croissant', 2400, stages=3)
def _(c, s):
    n = 9
    for i in range(n):
        t = (i - (n - 1) / 2) / ((n - 1) / 2); a = t * 1.15; r = .0255 * (1 - .62 * abs(t) ** 1.6); x, y = .062 * math.sin(a), .046 * (1 - math.cos(a)) * -1.6 + .010
        with c.at((x, y, r * .86), az=-math.degrees(a) * .9): c.ball((0, 0, 0), (.0105, r, r * .86), lambda X, Y, Z: mix(lumpy(0xDE9E44, 0xA8602A, .5, 90)(X, Y, Z), 0x8E4E1C, .6 * ss(np.abs(X), .005, .010)), k=.003)
    if s: bite(c, [((.064, -.020, .02), .022), ((.050, .008, .02), .017)] + ([((.046, -.012, .02), .038), ((.022, .022, .02), .018), ((.018, -.006, .02), .016)] if s == 2 else []))
@piece('donut', 2200, stages=3)
def _(c, s):
    c.torus((0, 0, .016), .029, .0165, crust(60, .4)); c.P(lambda x, y, z: smax(np.hypot(np.hypot(x, y) - .029, z - .0165) - .0182, .0185 + .0035 * np.sin(np.arctan2(y, x) * 7) - z, .002), lumpy(0xB8702A, 0x9A5820, .3, 60), (-.05, .05, -.05, .05, .012, .037), .001)
    rng = random.Random(8); P = [((.029 + o) * math.cos(a), (.029 + o) * math.sin(a), .0165 + math.sqrt(.0182 ** 2 - o * o)) for a, o in ((i * tau / 26 + rng.uniform(-.1, .1), rng.uniform(-.011, .011)) for i in range(26))]; sprinkles(c, P)
    if s: bite(c, [((-.014, -.046, .016), .018), ((.012, -.046, .016), .018)] + ([((-.038, -.024, .016), .030), ((.038, -.030, .016), .030), ((0, -.028, .016), .024)] if s == 2 else []))
def printed(c, txt, z, size, col, skin, box=(-.06, .06, -.06, 0)):   # words painted on a curved front: skin(x, y, z) is the distance to it
    f = word(txt, size, os.path.join(HERE, 'fonts', FONTS['round'])); hue = col if callable(col) else lambda x, y, z: paint(len(x), col)
    c.ink(lambda X, Y, Z: np.column_stack((hue(X, Y, Z), (np.abs(skin(X, Y, Z)) < .004) * (1 - ss(f(X, Z - z), -.0003, .0004)))), (*box, z - size, z + size))
def cone_(r0, r1, h): return lambda x, y, z: np.hypot(x, y) - r0 - (r1 - r0) * z / h
def waffle(c, r, h):
    def pat(x, y, z): t = np.arctan2(y, x); v = z / h; return np.maximum(np.abs(np.sin(t * 5 + v * 8)) ** 12, np.abs(np.sin(t * 5 - v * 8)) ** 12)
    c.P(lambda x, y, z: smax((np.hypot(x, y) - .006 - (r - .006) * np.clip(z / h, 0, 1)) * .95, np.abs(z - h / 2) - h / 2, .002) + .0012 * pat(x, y, z), lambda x, y, z: mix(paint(len(x), 0xDDA452), 0xA86A28, .75 * pat(x, y, z)), (-r - .002, r + .002, -r - .002, r + .002, 0, h), .002)
@piece('cone', 2400, stages=3)
def _(c, s):   # soft serve, a turn less of it each time
    waffle(c, .029, .105); c.torus((0, 0, .103), .0275, .0048, 0xC98A3E)
    for i in range((4, 2, 1)[s]):
        r, z = .029 - .0066 * i, .113 + .0165 * i
        with c.at((0, 0, z), ax=7, az=i * 70): c.ball((0, 0, 0), (r, r, .0115), VAN, k=.004); c.torus((0, 0, 0), r * .72, .0090, VAN, k=.004)
    if s == 0: c.line([(0, 0, .172), (.002, -.001, .186), (.009, -.002, .190)], .0075, VAN, .0030)
@piece('sundae', 2700, stages=3)
def _(c, s):
    c.lathe([(0, 0), (.036, 0), (.035, .006), (.010, .014), (.010, .032), (.030, .046), (.054, .086), (.050, .086), (.028, .052), (0, .048)], GLASS, r=.002, ribs=10, rib=.0024); c.cyl((0, 0, .046), (.040, .036, .030)[s], (.032, .024, .012)[s], VAN, .006)
    if s < 2: scoop(c, (-.018, -.008, .094 - .010 * s), .0265, VAN, VAN2)
    if s < 1: scoop(c, (.020, -.006, .094), .0265, PINK, 0xE08A9A); scoop(c, (0, .018, .098), .0265, CHOC, CHOC2)
    if s == 0:
        c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .112), (.038, .034, .020)) - .004 * np.sin(np.arctan2(y, x) * 5), .100 + .008 * np.sin(np.arctan2(y, x) * 5 + 1) - z, .004), 0x4A2412, (-.046, .046, -.042, .042, .088, .138), .003); cream(c, (0, 0, .132), .020); cherry(c, (0, -.001, .155))
        with c.at((.026, .018, .10), ay=22, ax=-10): c.box((0, 0, 0), (.022, .005, .062), check(0xDDA452, 0xB0742E, .009, (0, 2)), .0015)
    elif s == 1: c.ball((-.018, -.010, .103), (.020, .018, .009), 0x4A2412, k=.003)
    else: c.ball((.004, 0, .058), (.022, .018, .004), 0x4A2412, k=.003)
@piece('burger', 2800, stages=3)
def _(c, s):
    c.lathe([(0, 0), (.044, 0), (.049, .006), (.048, .014), (0, .014)], crust(50, .4), r=.003); c.P(lambda x, y, z: smax(np.hypot(x, y) - .051 - .0012 * np.sin(np.arctan2(y, x) * 11), np.abs(z - .021) - .0068, .005) - .0012 * noise(x, y, z, 230), lumpy(0x6A3A20, 0x43200F, .7, 150), (-.055, .055, -.055, .055, .012, .030), .001)
    with c.at((0, 0, .0265), az=20): c.P(lambda x, y, z: smax(np.maximum(np.abs(x), np.abs(y)) - .047, np.abs(z + .30 * np.maximum(np.maximum(np.abs(x), np.abs(y)) - .036, 0)) - .0024, .002), CHEESE, (-.050, .050, -.050, .050, -.008, .004), .001)
    [c.cyl((x, y, .0285), .024, .0055, TOMATO, .002) for x, y in ((-.022, -.018), (.024, -.014), (0, .024))]
    c.P(lambda x, y, z: smax(np.hypot(x, y) - .053 - .003 * np.sin(np.arctan2(y, x) * 9), np.abs(z - .0365 - .0032 * np.sin(np.arctan2(y, x) * 14) * ss(np.hypot(x, y), .03, .052)) - .0021, .002), lumpy(0x7FB24A, LEAF, .5, 90), (-.058, .058, -.058, .058, .030, .043), .001)
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .040), (.0505, .0505, .034)), .0390 - z, .004), crust(45, .35), (-.052, .052, -.052, .052, .038, .076), .001)
    for i in range(20): a = i * 2.4; q = .0086 * math.sqrt(i + .4); z = .040 + .034 * math.sqrt(max(0, 1 - (q / .0505) ** 2)); c.ball((q * math.cos(a), q * math.sin(a), z), (.0026, .0018, .0014), 0xF8E8C0, k=.0005)
    if s: bite(c, [((-.022, -.050, .035), .024), ((.010, -.054, .035), .023)] + ([((-.046, -.030, .035), .032), ((-.014, -.034, .035), .036), ((.022, -.036, .035), .034), ((.050, -.042, .035), .026)] if s == 2 else []), None)
@piece('fries', 2600, stages=3)
def _(c, s):
    rng = random.Random(4)
    for i in range((26, 13, 5)[s]):
        x, y = rng.uniform(-.027, .027), rng.uniform(-.011, .013); a = x * 420 + rng.uniform(-6, 6); h = rng.uniform(.066, .088) + (.008 if y > 0 else 0)
        with c.at((x, y, .012), ay=a, ax=rng.uniform(-6, 6), az=rng.uniform(-10, 10)): c.box((0, 0, 0), (.0088, .0088, h), rng.choice((0xE9BE5C, 0xDDA944, 0xF0CC78)), .0022, k=.0006)
    def carton(x, y, z): w, d = .027 + .11 * z, .013 + .05 * z; e = rbox2(x, y, w, d, .006); return smax(np.abs(e) - .0018, smax(z - .054 - .016 * np.where(y > 0, 1, 0) + .010 * np.where(y > 0, -1, 1) * np.cos(x / .034 * 1.5), -z, .001), .001)
    col = lambda x, y, z: mix(paint(len(x), 0xD8621E), 0xF6EBCF, 1.0 * (np.abs(z - .012) < .004))
    c.P(carton, col, (-.040, .040, -.022, .022, 0, .082), .001); c.box((0, 0, 0), (.054, .026, .004), 0xD8621E, .001)
    c.ball((0, -.0165, .030), (.0085, .0030, .0075), 0x6A3A20, k=.0008); [c.line([(g * .005, -.0172, .035), (g * .012, -.0178, .040), (g * .017, -.0186, .036 + .010)], .0021, 0x6A3A20) for g in (-1, 1)]; [c.line([(g * .012, -.0178, .040), (g * .011, -.0182, .047)], .0018, 0x6A3A20) for g in (-1, 1)]
def rbox2(x, y, w, d, r): a, b = np.abs(x) - w + r, np.abs(y) - d + r; return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0) - r
@piece('hotdog', 2400, stages=3)
def _(c, s):
    for g in (-1, 1): c.rod((-.060, g * .0135, .020), (.060, g * .0135, .020), .0165, crust(45, .35), k=.004)
    c.rod((-.070, 0, .030), (.070, 0, .030), .0130, lumpy(0xA8482A, 0x7A2C18, .4, 60), k=.0006); c.line([(-.060 + i * .0150, (.0055 if i % 2 else -.0055), .0432) for i in range(9)], .0026, 0xF0C02E)
    if s: bite(c, [((-.074, -.008, .028), .024), ((-.074, .012, .028), .024)] + ([((-.030, -.010, .028), .026), ((-.030, .012, .028), .026), ((-.052, 0, .028), .030)] if s == 2 else []), None)
    c.P(lambda x, y, z: smax(np.abs(smax(np.abs(x) - .066, np.hypot(y, z - .030) - .034, .003)) - .0016, z - .019 - .003 * np.sin(x * 160), .001), check(WHITE, 0x35688A, .014), (-.070, .070, -.036, .036, -.006, .024), .001)
@piece('slice', 2600, stages=3)
def _(c, s):
    T, R, H = -.085, .165, .36; w = lambda x, y, g=0.0: wedge(x, y, T, R + g, H)
    c.P(lambda x, y, z: smax(w(x, y), np.abs(z - .006) - .005, .002), crust(60, .5), (-.065, .065, -.09, .09, 0, .012), .001); c.P(lambda x, y, z: smax(w(x, y, -.014) + .0015 * noise(x, y, z * 0, 120), np.abs(z - .0125) - .0032, .002), lambda x, y, z: mix(lumpy(0xF4CE62, 0xE09A30, .6, 60)(x, y, z), TOMATO, .7 * ss(w(x, y, -.014), -.006, -.001)), (-.065, .065, -.09, .09, .008, .018), .001)
    for x, y in ((0, -.030), (-.016, .010), (.018, .004), (-.030, .044), (.004, .038), (.034, .042)): c.cyl((x, y, .0140), .0115, .0040, lumpy(0xB8382A, 0x8A2018, .6, 160), .0014)
    for x, y, a in ((.010, -.012, 30), (-.012, .028, -40), (.020, .024, 10)):
        with c.at((x, y, .0175), az=a): c.ball((0, 0, 0), (.0090, .0045, .0018), LEAF, k=.0006)
    c.P(lambda x, y, z: smax(np.hypot(np.hypot(x, y - T) - R + .004, z - .0125) - .0125 - .0014 * noise(x, y, z, 90), np.abs(x) * math.cos(H) - (y - T) * math.sin(H), .003), crust(50, .6), (-.068, .068, .05, .096, -.002, .028), .002)
    if s == 0: c.line([(-.004, -.076, .012), (-.004, -.088, .006), (-.004, -.090, -.012)], .0042, 0xF4CE62, .0055)
    if s: bite(c, [((0, -.086, .01), .036), ((-.012, -.056, .01), .014), ((.012, -.056, .01), .014)] if s == 1 else [((0, -.060, .01), .056), ((-.026, -.006, .01), .018), ((0, .002, .01), .017), ((.026, -.006, .01), .018)])
def boat(c, w, d, h, col): c.P(lambda x, y, z: smax(np.abs(smax(rbox2(x, y, w * (.80 + .20 * z / h), d * (.72 + .28 * z / h), .008), -z, .002)) - .0017, z - h, .001), col, (-w - .004, w + .004, -d - .004, d + .004, -.002, h + .002), .001); c.box((0, 0, 0), (w * 1.6, d * 1.44, .004), col, .001)
@piece('knots', 2600, stages=3)
def _(c, s):
    for x, y, z, a in ((-.034, -.004, .022, 20), (.036, .002, .022, -30), (.000, .012, .024, 80), (-.016, -.010, .046, -50), (.020, .004, .046, 10))[:(5, 3, 1)[s]]:
        with c.at((x, y, z), az=a):
            c.torus((0, 0, 0), .0110, .0098, lumpy(0xE0A450, 0xA8642A, .6, 80)); c.line([(-.014, -.010, .002), (0, .000, .012), (.013, .011, .002)], .0092, lumpy(0xE0A450, 0xA8642A, .6, 80)); rng = random.Random(int(a) + 90)
            for _ in range(8): t = rng.uniform(0, tau); c.ball((.012 * math.cos(t), .012 * math.sin(t), .0100), (.0024, .0018, .0014), rng.choice((LEAF, WHITE, LEAF)), k=.0004)
    boat(c, .066, .040, .030, check(WHITE, 0x4F7A3C, .014))
@piece('popcorn', 3200, stages=3)
def _(c, s):
    rng = random.Random(12); top = (.120, .098, .056)[s]
    c.lathe([(0, 0), (.036, 0), (.050, .112), (.046, .112), (.034, .006), (0, .006)], lambda x, y, z: np.where((np.sin(np.arctan2(y, x) * 8) > 0)[:, None], rgb(RED), rgb(WHITE)), r=.0016); c.cyl((0, 0, .006), .034 + .10 * (top - .02) * .12, top - .016, 0xF2DFA0, .004)
    for i in range((46, 30, 22)[s]):
        a = i * 2.4; R = .043 if s == 0 else .038 if s == 1 else .033; q = R * math.sqrt((i + .5) / (46, 30, 22)[s]); z = top + (.022 * (1 - (q / R) ** 2) if s == 0 else 0) + rng.uniform(-.003, .003); r = rng.uniform(.0068, .0086)
        x, y = q * math.cos(a), q * math.sin(a); k = rng.choice((0xFBF0CC, 0xF6DE94, 0xFFF8E4)); c.ball((x, y, z), r, k, k=.001); c.ball((x + rng.uniform(-.006, .006), y + rng.uniform(-.006, .006), z + .004), r * .66, k, k=.001)
@piece('lolly', 1200, stages=3)
def _(c, s): r = (.0185, .0145, .0095)[s]; c.rod((0, 0, 0), (0, 0, .088), .0032, WHITE); c.P(lambda x, y, z: ell(x, y, z, (0, 0, .090 + r), (r, r * .8, r)), lambda x, y, z: mix(paint(len(x), 0xC01E2E), 0xF6B8BE, .9 * ss(np.sin(np.arctan2(z - .090 - r, x) * 2 + np.hypot(x, z - .090 - r) * 420), .3, .7)), (-r, r, -r, r, .090, .090 + 2 * r), .001)


# ---------------------------------------------------------------- to carry home to the pantry
@piece('pie', 3000, .0018)
def _(c):
    c.lathe([(0, 0), (.080, 0), (.104, .032), (.110, .033), (.108, .036), (0, .034)], STEEL, r=.002); c.cyl((0, 0, .030), .096, .012, lumpy(CHERRY, CHERRY2, .6, 130), .004)
    for i in range(30): a = i * 2.4; q = .0165 * math.sqrt(i + .5); c.ball((q * math.cos(a), q * math.sin(a), .043), (.0090, .0090, .0065), 0xB0202A, k=.001)
    for i in range(-2, 3):
        for ax_ in (0, 1): c.P(lambda x, y, z, i=i, ax_=ax_: smax(smax(np.abs((x, y)[ax_] - i * .037) - .0080, np.abs(z - .050 - .003 * np.sin((x, y)[1 - ax_] * 85 + pi * (i + ax_))) - .0040, .002), np.hypot(x, y) - .097, .002), crust(), (-.10, .10, -.10, .10, .042, .060), .001)
    c.P(lambda x, y, z: np.hypot(np.hypot(x, y) - .099, z - .046) - .0105 - .0024 * np.sin(np.arctan2(y, x) * 28), crust(), (-.114, .114, -.114, .114, .032, .060), .001)
def twine(c, w, d, h, col=RED):
    c.box((0, 0, -.001), (.006, d + .004, h + .004), col, .002, k=.0006); c.box((0, 0, -.001), (w + .004, .006, h + .004), col, .002, k=.0006)
    for g in (-1, 1): c.line([(0, 0, h + .003), (g * .020, .006, h + .014), (g * .026, -.006, h + .010), (0, 0, h + .003)], .0030, col); c.line([(0, 0, h + .003), (g * .012, -.018, h + .004), (g * .018, -.030, h + .003)], .0026, col)
@piece('pies', 2600, .0017)
def _(c):
    for i in range(3):
        with c.at((0, 0, i * .056), az=(-3, 4, -1)[i]): c.box((0, 0, 0), (.22, .22, .054), 0xF4E6D8, .004, k=.001); c.box((0, 0, .040), (.224, .224, .014), (0xE8B4A8, WHITE, 0xE8B4A8)[i], .003, k=.001); c.text('PIE', (0, -.1105, .020), .017, RED, th=.003)
    twine(c, .224, .224, .168)
def openbox(c, w, d, h, col, col2):   # a baker's box, its lid folded back
    c.P(lambda x, y, z: smax(np.abs(smax(rbox2(x, y, w / 2, d / 2, .004), -z, .001)) - .0018, z - h, .001), col, (-w / 2 - .003, w / 2 + .003, -d / 2 - .003, d / 2 + .003, -.002, h + .002), .001); c.box((0, 0, 0), (w - .004, d - .004, .004), col2, .001)
    with c.at((0, d / 2, h), ax=-68): c.box((0, d / 2, -.002), (w, d, .004), col, .0015); c.box((0, d - .002, -.022), (w, .004, .022), col, .0015)
@piece('pastries', 4200, .0018)
def _(c):
    openbox(c, .200, .150, .050, 0xF0B8BE, WHITE); bun = lumpy(0xDE9E44, 0xA8602A, .5, 90)
    for x, y in ((-.052, .030), (.052, .032)):
        for i in range(5): t = (i - 2) / 2; c.ball((x + t * .030, y - .012 * t * t, .030), (.0110, .024 * (1 - .4 * t * t), .020 * (1 - .4 * t * t)), bun, k=.003)
    for x, y in ((-.062, -.036), (.002, -.038)): c.torus((x, y, .024), .0170, .0125, bun); c.P(lambda X, Y, z, x=x, y=y: smax(np.hypot(np.hypot(X - x, Y - y) - .0170, z - .0245) - .0138, .028 - z, .002), PINK if x < 0 else CHOC, (x - .034, x + .034, y - .034, y + .034, .024, .042), .001)
    c.ball((.062, -.036, .026), (.028, .026, .021), bun, k=.002); c.ball((.062, -.036, .046), (.014, .013, .005), 0xB0202A)
@piece('cookies', 4200, .0018)
def _(c):
    openbox(c, .170, .150, .040, 0xD9C08C, WHITE); rng = random.Random(6)
    for i, (x, y, z) in enumerate([(-.050, -.036, .012), (.002, -.038, .012), (.052, -.034, .012), (-.050, .030, .012), (.004, .032, .012), (.052, .034, .012), (-.026, -.006, .024), (.028, -.002, .025), (.0, .034, .025), (-.052, -.040, .024), (.048, -.040, .024)]):
        with c.at((x, y, z), ax=rng.uniform(-10, 10), ay=rng.uniform(-10, 10)):
            c.P(lambda X, Y, Z: smax(np.hypot(X, Y) - .027, np.abs(Z) - .0055, .005) - .0010 * noise(X, Y, Z, 160), lumpy(0xD9A050, 0xA8682A, .6, 90), (-.031, .031, -.031, .031, -.008, .008), .001)
            for k in range(7): a = k * 2.4; q = .0085 * math.sqrt(k + .3); c.ball((q * math.cos(a), q * math.sin(a), .0055), (.0036, .0036, .0026), CHOC2, k=.0005)
@piece('loaf', 3000, .0013)
def _(c):   # half out of its paper sleeve
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .036), (.125, .046, .044)), -z, .004) + .0050 * sum(bump(x * .9 + y * .55, o, .0050) for o in (-.070, -.035, 0, .035, .070)) * ss(z, .045, .065), lambda x, y, z: mix(crust(45, .6)(x, y, z), 0xF6E2B4, .9 * sum(bump(x * .9 + y * .55, o, .0060) for o in (-.070, -.035, 0, .035, .070)) * ss(z, .045, .062)), (-.13, .13, -.05, .05, 0, .084), .002)
    c.P(lambda x, y, z: smax(np.abs(ell(x, y, z, (.02, 0, .034), (.140, .0500, .0465))) - .0018, smax(-x + .010 + .005 * np.sin(y * 210 + z * 180), x - .122, .001), .001), lambda x, y, z: mix(paint(len(x), KRAFT), KRAFT2, .3 * ss(np.sin(x * 260 + y * 60), .2, 1)), (.0, .126, -.054, .054, -.016, .084), .001); c.text('BAKERY', (.062, 0, .0790), .013, RED, th=.006, up=True)
@piece('pint', 1900, .0011)
def _(c):
    c.lathe([(0, 0), (.039, 0), (.047, .086), (0, .086)], lambda x, y, z: mix(paint(len(x), MINT), WHITE, 1.0 * (np.abs(z - .044) < .020)), r=.002); c.lathe([(0, .084), (.0505, .084), (.0505, .097), (.047, .100), (0, .099)], PINK, r=.002)
    printed(c, 'SCOOP', .044, .0125, 0xB3324A, cone_(.041, .049, .086))
@piece('sack', 2600, .0011)
def _(c):   # Burger Moose's, its top rolled over, grease coming through
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .078), (.066 - .010 * ss(z, .10, .16), .040 * (1 - .55 * ss(z, .09, .165)), .078), .006) - .0022 * noise(x, y, z, 48), lambda x, y, z: mix(lumpy(KRAFT, KRAFT2, .4, 40)(x, y, z), 0x8E6434, .6 * ss(noise(x, y, z, 24), .35, .7) * ss(-z, -.05, -.01)), (-.072, .072, -.046, .046, 0, .160), .001); c.box((0, -.004, .146), (.122, .030, .024), KRAFT2, .008)
    c.ball((0, -.041, .066), (.013, .0045, .012), 0x7A3E1C, k=.001); [(c.line([(g * .008, -.040, .074), (g * .022, -.040, .082), (g * .032, -.0385, .096)], .0036, 0x7A3E1C), c.line([(g * .022, -.040, .082), (g * .020, -.0385, .096)], .0030, 0x7A3E1C)) for g in (-1, 1)]; c.text('BURGER', (0, -.0400, .040), .0125, 0x7A3E1C, th=.003); c.text('MOOSE', (0, -.0400, .022), .0125, 0x7A3E1C, th=.003)
def pizzabox(c, z, az):
    with c.at((0, 0, z), az=az):
        c.box((0, 0, 0), (.27, .27, .034), KRAFT, .003, k=.001); c.box((0, 0, .018), (.274, .274, .018), WHITE, .003, k=.001)
        return .036
@piece('pizzabox', 2600, .0015)
def _(c):
    h = pizzabox(c, 0, 0); c.flat([(-.085, -.020), (-.030, .062), (-.008, .034), (.026, .080), (.090, -.020)], .003, 0x3E5A2C, (0, .012, h), .002); c.flat([(-.046, .038), (-.030, .062), (-.012, .038), (-.026, .044)], .005, WHITE, (0, .012, h), .001); c.flat([(.008, .054), (.026, .080), (.050, .046), (.030, .056)], .005, WHITE, (0, .012, h), .001)
    c.text('SUMMIT PIES', (0, -.040, h), .021, RED, th=.004, up=True); c.text('AVALANCHE', (0, -.078, h), .012, 0x3E5A2C, th=.004, up=True)
@piece('pizzaboxes', 2800, .0017)
def _(c): [pizzabox(c, i * .037, (2, -4, 1)[i]) for i in range(3)]; c.flat([(-.085, -.040), (-.020, .050), (.0, .020), (.030, .066), (.090, -.040)], .004, 0x3E5A2C, (0, .02, .110), .002); c.text('SUMMIT PIES', (0, -.055, .110), .021, RED, th=.005, up=True)
@piece('caramels', 2200, .0011)
def _(c):
    c.box((0, 0, 0), (.120, .080, .024), 0x8A2433, .004, k=.001); c.box((0, 0, .014), (.124, .084, .014), 0x8A2433, .004, k=.001); c.text('CARAMELS', (0, -.006, .028), .012, 0xF2D27A, th=.003, up=True)
    for x, y, a in ((-.036, .024, 20), (.0, .026, -12), (.036, .024, 30)):
        with c.at((x, y, .028), az=a): c.box((0, 0, 0), (.015, .015, .010), 0xC07A34, .003); [c.ball((g * .0115, 0, .005), (.0048, .0066, .0034), WHITE, k=.001) for g in (-1, 1)]
@piece('snackbag', 2200, .0011)
def _(c):
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .076), (.058, .030, .098)), smax(np.abs(x) - .052 - .0015 * np.sin(z * 240), np.abs(z - .076) - .074, .003), .012) - .0020 * noise(x, y, z, 60), lambda x, y, z: mix(paint(len(x), 0xE2A02E), 0xB3271E, 1.0 * ((z < .020) | (z > .128))), (-.060, .060, -.034, .034, 0, .152), .001)
    for z in (.0, .140): c.box((0, 0, z), (.104, .007, .012), 0xB3271E, .002)
    bag = lambda x, y, z: ell(x, y, z, (0, 0, .076), (.058, .030, .098)); printed(c, 'ROAD', .101, .018, 0xB3271E, bag); printed(c, 'SNACKS', .075, .0135, 0xB3271E, bag); [c.ball((x, -.0290, .044), (.012, .004, .010), 0xF2D27A, k=.001) for x in (-.018, .002, .022)]


# ---------------------------------------------------------------- the menus, lying face up
W, H, TH = .230, .330, .010                     # the board
PAGE = (0, -.030, .196, .236)                   # the list's middle and size (menu_page.gd lays its quad here, TH + .003 up)
MENUS = {}
def menu(name):
    def reg(f): MENUS['Menu_' + name] = (f, .0013, 5200); return f
    return reg
def page(c, col=0xF6EBD0): c.box((PAGE[0], PAGE[1], TH - .004), (PAGE[2] + .004, PAGE[3] + .004, .0058), col, .002, k=.0006)
def head(c, txt, y, col, w=.196, h=.024, th=.0045):
    size = min(h, h * w / word(txt, h, os.path.join(HERE, 'fonts', FONTS['round'])).w); c.text(txt, (0, y, TH), size, col, th=th, up=True)
def backing(c, col, w=W, h=H, r=.008): c.box((0, 0, 0), (w, h, TH), col, r)
@menu('diner')
def _(c):   # red vinyl, steel corners
    backing(c, lumpy(RED, RED2, .3, 40)); page(c)
    for x in (-1, 1):
        for y in (-1, 1): c.flat([(x * W / 2 + x * .001, y * H / 2 + y * .001), (x * (W / 2 - .032), y * H / 2 + y * .001), (x * W / 2 + x * .001, y * (H / 2 - .032))], .004, 0xC8CED2, (0, 0, TH - .002), .0015)
    head(c, 'MAPLE DINER', .109, CREAM, .175, .021)
    half = [(0, .017), (.0040, .0095), (.0068, .0112), (.0060, .0030), (.0098, .0070), (.0112, .0045), (.0165, .0050), (.0142, .0002), (.0165, -.0020), (.0085, -.0078), (.0092, -.0108), (.0014, -.0098), (.0012, -.0170)]
    c.flat(half + [(-x, y) for x, y in reversed(half[1:])], .005, 0xF0A03A, (0, .1455, TH - .001), .0005)
@menu('cafe')
def _(c):   # a walnut clipboard, a cup over the clip
    backing(c, grain(0x7A4E30, 0x4E2E1A, 1, 160, .6)); page(c); c.box((0, .140, TH - .002), (.120, .022, .009), BRASS, .004); c.rod((-.045, .154, TH + .004), (.045, .154, TH + .004), .005, BRASS)
    head(c, 'COFFEE HOUSE', .107, CREAM, .190, .020)
    with c.at((0, .172, .003)): c.flat([(-.020, .012), (-.015, -.012), (.015, -.012), (.020, .012)], .012, CREAM, r=.002); c.torus((.022, .002, .006), .008, .0028, CREAM); [c.line([(x, .017, .006), (x + .004, .023, .006), (x - .002, .030, .006)], .0024, 0xD8CDB8) for x in (-.008, .006)]
@menu('bakery')
def _(c):   # a pink card with a scalloped edge, a rolling pin along the top
    c.P(lambda x, y, z: smax(rbox2(x, y, W / 2 - .004, H / 2 - .004, .006) - .0045 * np.abs(np.sin(x * pi / .023)) * (np.abs(y) > H / 2 - .02) - .0045 * np.abs(np.sin(y * pi / .0236)) * (np.abs(x) > W / 2 - .02), np.abs(z - TH / 2) - TH / 2, .003), 0xEBB2AC, (-W / 2 - .004, W / 2 + .004, -H / 2 - .004, H / 2 + .004, 0, TH), .001); page(c, 0xFBF3E2)
    head(c, 'BAKERY', .111, 0x8A3A34, .150, .026); g = grain(0xD3A266, 0x9A6A38, 0, 200, .5); c.rod((-.052, .148, .017), (.052, .148, .017), .0125, g); [c.rod((s * .064, .148, .017), (s * .084, .148, .017), .0065, 0xC9685A, .0080) for s in (-1, 1)]
@menu('icecream')
def _(c):   # mint, vanilla running down from the top, a cone standing over it
    backing(c, lumpy(MINT, 0x7ABE9C, .3, 30)); page(c, 0xFFF8EA)
    c.P(lambda x, y, z: smax(smax(np.abs(x) - W / 2 - .002, .136 - .009 * np.sin(x * 105 + .6) - .004 * np.sin(x * 210) - y, .003), smax(y - H / 2 - .003, np.abs(z - TH - .001) - .0040, .003), .003), 0xFFF6E0, (-W / 2 - .003, W / 2 + .003, .105, H / 2 + .004, TH - .004, TH + .006), .001); sprinkles(c, [(x, .152 + .006 * math.sin(x * 300), TH + .0050) for x in np.linspace(-.104, .104, 17) if abs(x) > .026], .0020)
    head(c, 'THE SCOOP', .104, 0xB3324A, .170, .0185)
    with c.at((0, .150, TH)): c.flat([(-.014, .006), (.014, .006), (0, -.026)], .010, check(0xDDA452, 0xA86A28, .007), r=.002); c.ball((0, .015, .006), (.0175, .0165, .0095), PINK, lump=.0008, f=140); c.ball((0, .032, .008), .0052, 0xB3181E)
@menu('burger')
def _(c):   # an orange board with antlers
    backing(c, lumpy(0xD8621E, 0xAE4812, .3, 36)); page(c); head(c, 'BURGER MOOSE', .107, CREAM, .192, .022)
    for g in (-1, 1): c.line([(g * .012, .150, .006), (g * .045, .166, .007), (g * .080, .190, .007)], .0072, 0x6A3A20, .0045); [c.line([(g * x, y, .007), (g * (x + .002), y + .024, .007)], .0052, 0x6A3A20, .0032) for x, y in ((.034, .160), (.054, .171))]
    c.ball((0, .146, TH), (.018, .021, .009), 0x7A4426); c.ball((0, .134, TH + .004), (.013, .010, .008), 0x9A6238); [(c.ball((g * .007, .152, TH + .008), .0022, INK, k=.0005), c.ball((g * .0045, .133, TH + .011), .0016, INK, k=.0004)) for g in (-1, 1)]
@menu('pizza')
def _(c):   # a pizza peel's wood under green, mountains along the top
    c.flat([(-W / 2, -H / 2), (W / 2, -H / 2), (W / 2, .128), (.082, .160), (.052, .140), (.006, .196), (-.040, .146), (-.070, .172), (-W / 2, .128)], TH, lumpy(0x4F6F3A, 0x3A5429, .35, 36), r=.004)
    for P in ([(-.020, .166), (.006, .196), (.028, .170), (.014, .176), (.004, .168), (-.008, .176)], [(-.084, .160), (-.070, .172), (-.056, .160), (-.070, .164)], [(.070, .152), (.082, .160), (.095, .152), (.082, .154)]): c.flat(P, .005, WHITE, (0, 0, TH - .001), .0014)
    page(c); head(c, 'SUMMIT PIES', .110, 0xF6D27A, .186, .024)
@menu('cinema')
def _(c):   # the marquee: gold trim and bulbs
    backing(c, lumpy(0x8A2433, 0x641824, .3, 36)); page(c); c.box((0, .124, TH - .002), (W + .012, .064, .006), 0xF2E6C8, .004); head(c, 'PICTURE HOUSE', .134, 0x8A2433, .200, .018, .0085); head(c, 'NOW SERVING', .108, INK, .110, .009, .0070)
    for i in range(11): [c.ball((-.112 + i * .0224, y, TH + .003), .0052, 0xF6C84E, k=.0008) for y in (.160, .091)]
    c.box((0, .124, TH - .004), (W + .018, .078, .006), BRASS, .004)
@menu('gas')
def _(c):   # a number plate, bolted to a board
    backing(c, lumpy(0x35688A, 0x264E6A, .3, 36)); page(c); c.box((0, .124, TH - .002), (.206, .060, .006), 0xF2EEE0, .006); head(c, 'HOLLIS OIL & GAS', .133, 0xB3271E, .176, .017, .0085); head(c, 'HOT COFFEE - COLD ROADS', .108, 0x35688A, .160, .009, .0070)
    [c.ball((x, y, TH + .004), (.0045, .0045, .0028), STEEL, k=.0008) for x in (-.095, .095) for y in (.145, .103)]


# ---------------------------------------------------------------- the carnival's (`fair`: carnival_food.glb, food and menus in one)
HAVE = len(MAKE), len(MENUS)
@piece('corndog', 1500, stages=3)
def _(c, s):
    z1 = (.196, .158, .124)[s]; c.rod((0, 0, 0), (0, 0, z1 - .012), .0036, 0xE8D2A0); c.P(lambda x, y, z: smax(cap(x, y, z, (0, 0, .096), (0, 0, .180), .0200, .0205) - .0012 * noise(x, y, z, 120), z - z1, .003), lambda x, y, z: np.where((z > z1 - .0022)[:, None] & (s > 0), np.where((np.hypot(x, y) < .0125)[:, None], rgb(0xC0563A), rgb(CRUMB)), lumpy(0xCF8A40, 0x9A5C28, .6, 70)(x, y, z)), (-.024, .024, -.024, .024, .074, .204), .002)
    P = [((.011 if i % 2 else -.011), -.0185, .092 + i * .0135) for i in range(8)]; P = [p for p in P if p[2] < z1 - .006]; c.line(P, .0030, 0xEAB02E)
@piece('funnelcake', 3400, stages=3)
def _(c, s):
    c.lathe([(0, 0), (.066, 0), (.088, .012), (.086, .014), (.064, .003), (0, .003)], WHITE, r=.0014, ribs=30, rib=.0016); rng = random.Random(6)
    for k, (z, R) in enumerate(((.011, .062), (.020, .052), (.028, .038))):
        L = [((R * (.62 + .38 * math.sin(i * 1.9 + k))) * math.cos(i * .74 + k), (R * (.62 + .38 * math.sin(i * 1.9 + k))) * math.sin(i * .74 + k), z + .003 * math.sin(i * 2.3)) for i in range(26)]; c.line(L, .0062, lumpy(0xDE9E48, 0xAE6A2C, .6, 90), n=3, k=.002)
    dust = lambda col: lambda x, y, z: mix(col(x, y, z), 0xFFFAF0, .85 * ss(noise(x, y, z, 95) + (z - .02) * 34, .05, .6))
    c.parts = c.parts[:1] + [(d, dust(col), b, k) for d, col, b, k in c.parts[1:]]
    for x, y in ((-.012, .006), (.012, -.004), (.002, .018)): c.ball((x, y, .040), (.0085, .0085, .010), 0xC22230, k=.001); c.ball((x, y, .049), (.006, .006, .0022), LEAF, k=.0006)
    if s: head_ = c.parts[0]; c.parts = c.parts[1:]; bite(c, [((-.034, -.060, .02), .036), ((.014, -.066, .02), .034)] + ([((-.050, -.030, .02), .046), ((.010, -.030, .02), .042), ((.052, -.030, .02), .034)] if s == 2 else [])); c.parts.insert(0, head_)
@piece('cottoncandy', 1900, stages=3)
def _(c, s):
    c.lathe([(0, 0), (.0030, 0), (.0125, .115), (0, .115)], lambda x, y, z: np.where((np.sin(np.arctan2(y, x) + z * 90) > .2)[:, None], rgb(RED), rgb(WHITE)), r=.001); fl = lambda x, y, z: mix(paint(len(x), 0xF4A8C0), 0xF9D2DE, ss(noise(x, y, z, 46), -.3, .8))
    for (x, y, z), r in ((((0, 0, .150), .050), ((-.018, .006, .186), .042), ((.020, -.004, .182), .040), ((.002, 0, .216), .032)), (((0, 0, .146), .044), ((.014, 0, .172), .034)), (((0, 0, .134), .028),))[s]: c.P(lambda X, Y, Z, x=x, y=y, z=z, r=r: ell(X, Y, Z, (x, y, z), (r, r, r * .92)) - .0034 * noise(X, Y, Z, 85) - .0014 * noise(X, Y, Z, 210), fl, (x - r - .005, x + r + .005, y - r - .005, y + r + .005, z - r, z + r), .010)
@piece('candyapple', 1500, stages=3)
def _(c, s):
    c.rod((0, 0, 0), (0, 0, .088), .0038, 0xE8D2A0); c.P(lambda x, y, z: ell(x, y, z, (0, 0, .112), (.0375, .0375, .0335)) - .0035 * np.cos(np.arctan2(y, x) * 5) * ss(z, .112, .144), lambda x, y, z: mix(lumpy(0xBE1822, 0x8A0E16, .5, 40)(x, y, z), 0xF0707A, .75 * np.exp(-(((x + .015) / .009) ** 2 + ((z - .128) / .009) ** 2)) * (y < 0)), (-.042, .042, -.042, .042, .074, .150), .002)
    if s: bite(c, [((-.012, -.044, .11), .022), ((.014, -.044, .11), .021)] + ([((-.036, -.018, .11), .027), ((.036, -.022, .11), .026), ((0, -.022, .11), .020)] if s == 2 else []), 0xF8F0D4); c.rod((0, 0, 0), (0, 0, .106), .0038, 0xE8D2A0)
@piece('pretzel', 2400, stages=3)
def _(c, s):
    c.box((0, 0, 0), (.150, .120, .003), check(WHITE, 0xC8463A, .018), .0012); L = [(-.020, -.040, .013), (.012, -.012, .022), (.046, .022, .014), (.052, .046, .013), (.020, .052, .013), (0, .036, .013), (-.020, .052, .013), (-.052, .046, .013), (-.046, .022, .014), (-.012, -.012, .014), (.020, -.040, .013)]
    n = len(c.parts); c.line(L, .0105, lumpy(0xA85E26, 0x7A3E16, .6, 70), n=6, k=.002); rng = random.Random(4)
    for p in curve(L, 4)[3:-3]: c.box((p[0] + rng.uniform(-.004, .004), p[1] + rng.uniform(-.004, .004), p[2] + .0092), (.0032, .0030, .0026), WHITE, .0008, k=.0004)
    if s: keep = c.parts[:n]; c.parts = c.parts[n:]; bite(c, [((-.034, -.052, .015), .026), ((.022, -.054, .015), .022)] + ([((-.058, .012, .015), .034), ((-.030, .050, .015), .030), ((0, -.016, .015), .036)] if s == 2 else []), 0xF0DCAE); c.parts = keep + c.parts
@piece('cider', 1800)
def _(c):
    c.cup((0, 0, 0), .041, .096, lambda x, y, z: np.where((np.abs(z - .048) < .020)[:, None], rgb(0xC23A2E), rgb(CREAM)), wall=.0040, r0=.030); printed(c, 'CIDER', .048, .0125, WHITE, cone_(.0300, .0410, .096)); c.rod((.008, .012, .02), (.028, .024, .128), .0052, lumpy(0x9A5428, 0x6A3416, .6, 120))
@fill('cider', 700)
def _(c): pool(c, .0345, .076, lumpy(0xC98A34, 0xA8661E, .4, 60)); c.ball((-.010, -.006, .0815), (.013, .013, .0022), 0xF0C86A, k=.001); c.torus((-.010, -.006, .0820), .0125, .0014, 0xC8382A)
@piece('kettlecorn', 3200, stages=3)
def _(c, s):
    rng = random.Random(21); top = (.120, .098, .056)[s]
    c.lathe([(0, 0), (.036, 0), (.050, .112), (.046, .112), (.034, .006), (0, .006)], lambda x, y, z: np.where((np.sin(np.arctan2(y, x) * 8) > 0)[:, None], rgb(0x3E7F86), rgb(WHITE)), r=.0016); c.cyl((0, 0, .006), .034 + .10 * (top - .02) * .12, top - .016, 0xD89A44, .004)
    for i in range((46, 30, 22)[s]):
        a = i * 2.4; q = (.043, .038, .033)[s] * math.sqrt((i + .5) / (46, 30, 22)[s]); z = top + (.022 * (1 - (q / .043) ** 2) if s == 0 else 0) + rng.uniform(-.003, .003); r = rng.uniform(.0068, .0086)
        x, y = q * math.cos(a), q * math.sin(a); k = rng.choice((0xE8B04E, 0xF2CE7C, 0xC88436)); c.ball((x, y, z), r, k, k=.001); c.ball((x + rng.uniform(-.006, .006), y + rng.uniform(-.006, .006), z + .004), r * .66, k, k=.001)
@menu('fair')
def _(c):   # red and cream stripes, bulbs along the top
    backing(c, stripes(WHITE, RED, .0288)); page(c); c.box((0, .124, TH - .002), (W + .010, .062, .006), 0x3E7F86, .005); head(c, 'FAIR FOOD', .132, 0xF4E9D2, .200, .020, .0085); head(c, 'HOT, SWEET, ON A STICK', .107, 0xF6C84E, .170, .009, .0070); [c.ball((-.104 + i * .0231, .160, TH + .003), .0050, 0xF6C84E, k=.0008) for i in range(10)]
@menu('popcart')
def _(c): backing(c, lumpy(0xB8322A, 0x8A2019, .3, 40)); page(c); c.box((0, .124, TH - .002), (.208, .060, .006), 0xF2E6C8, .010); head(c, 'POPCORN', .131, 0xB3271E, .180, .021, .0085); head(c, 'POPPED WHILE YOU WAIT', .106, INK, .160, .009, .0070); [c.ball((x, y, TH + .004), (.0085, .0085, .006), 0xFBF0CC, k=.002) for x, y in ((-.098, .150), (-.090, .157), (-.101, .160), (.098, .150), (.090, .157), (.101, .160))]
FAIR = {**{k: MAKE.pop(k) for k in list(MAKE)[HAVE[0]:]}, **{k: MENUS.pop(k) for k in list(MENUS)[HAVE[1]:]}}


# ---------------------------------------------------------------- build
def sheet(his, path):   # every piece side by side, before the bake
    from mathutils import Vector
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'VERTEX'; sc.render.resolution_x, sc.render.resolution_y = 1900, 1100
    n = math.ceil(math.sqrt(len(his) * 1.7)); d = .30 if A[0] != 'menus' else .30; rows = math.ceil(len(his) / n); dy = d * (.95 if A[0] != 'menus' else 1.5)
    for i, o in enumerate(his): k = min(1.6, .24 / max(o.dimensions)) if A[0] != 'menus' else 1; o.scale = (k,) * 3; o.location = ((i % n) * d, -(i // n) * dy, 0)
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); bpy.context.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'
    e = Vector((0, -.75, 1)) if A[0] != 'menus' else Vector((0, -.05, 1)); mid = Vector(((n - 1) * d / 2, -(rows - 1) * dy / 2, .04)); cam.location = mid + e * 3; cam.rotation_euler = (-e).to_track_quat('-Z', 'Y').to_euler(); cam.data.ortho_scale = max(n * d * 1.03, rows * dy * 1.9)
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)
def crumbs(o):   # a mouthful can cut a scrap loose: it goes too
    import bmesh
    bm = bmesh.new(); bm.from_mesh(o.data); seen, lots = set(), []
    for v in bm.verts:
        if v in seen: continue
        lot, todo_ = [], [v]; seen.add(v)
        while todo_:
            a = todo_.pop(); lot.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in seen: seen.add(b); todo_.append(b)
        lots.append(lot)
    most = max(map(len, lots)); bmesh.ops.delete(bm, geom=[v for l in lots if len(l) < most * .15 for v in l], context='VERTS'); bm.to_mesh(o.data); bm.free()
bpy.ops.wm.read_factory_settings(use_empty=True)
t0 = time.time(); foods = A[0] != 'menus'; todo = {'food': MAKE, 'menus': MENUS, 'fair': FAIR}[A[0]]; only_ = opt('--only'); his, tris = [], []
for n, (f, vox, tr) in todo.items():
    if only_ and not any(n.replace('Menu_', '').startswith(w) for w in only_.split(',')): continue
    c = Clay(n, vox, tr); f(c); o = sculpt(c)
    if getattr(c, 'bitten', False): crumbs(o)
    his.append(o); tris.append(tr); print('sculpted %-18s %7d faces %4.0fs' % (n, len(o.data.polygons), time.time() - t0), flush=True)
if opt('--preview'): sheet(his, opt('--preview')); sys.exit(0)
low = {o.name: o['low'] for o in his}
los = bake(his, tris, 2048, {'food': 'Food', 'menus': 'Menus', 'fair': 'FairFood'}[A[0]])
for name, o in los.items():
    for v in o.data.vertices: v.co.z += low[name]   # sculpt() stands a thing on the ground: back to its own origin
    o.name = o.data.name = name
only(*los.values())
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, {'food': 'food', 'menus': 'menus', 'fair': 'carnival_food'}[A[0]] + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
print('FOOD OK: %d things, %d triangles, %.0f s' % (len(los), sum(len(o.data.polygons) for o in los.values()), time.time() - t0))
