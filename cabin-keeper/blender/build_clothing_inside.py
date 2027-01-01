"""
Flannel & Fur's inside in clay: coats and flannels on their rails, boots and hats up the walls, a table of folded woollens, the
fitting room, the tailor's corner and the counter. The glass, the ceiling's collider and the walls are town_map.py's clothing_bld,
the show windows build_clothing.py's; see clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_clothing_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *
from build_clothing import LW, RW, DR, PINE_, PINE2 as PINE_D, OX, OX2, MUST, NAVY, PLAID, LINEN, plaid, folded, form, torso

IX, Y0, Y1, FL, CH = 4.28, .22, 7.78, .30, 3.55
SHOP = Shop('ClothingIn'); piece, glows = SHOP.piece, SHOP.glows
R = Room(SHOP, IX, Y0, Y1, FL, CH, [LW, RW, (DR[0], DR[1], FL - .3, DR[3])])
oak, dark, brass = lambda ax=0: grain(0x9A6840, 0x6A4428, ax, 30, .5), lambda ax=0: grain(0x6B4630, 0x452A1B, ax, 30, .5), wood(BRASS, 0x96692A, 14, .5)
GOLDY = 0xD6B060; cream, green, WOOL, INKY = wood(CREAM, 0xDDCFB2, 6, .4), wood(PINE_, PINE_D, 8, .5), 0xE8DCC2, 0x2A2226
CX, CY, CT, CL = 1.9, 5.85, FL + .98, 2.3                                   # the counter; the clerk stands at (1.9, 6.75)
SX0, SX1, SY = .62, IX - .02, Y1 - .20                                       # the shelves behind it
RZ = FL + 1.72                                                               # the rails along the walls
FX, FY = -2.86, 6.42                                                         # the fitting room's corner
TX, TY, RX, RY = -1.75, 3.25, 1.85, 3.20                                     # the table of knits, the round rack
def tartan(a, b, l, s=.30):   # across x and y, for a rug
    k = lambda t: np.abs((t / s) % 1 - .5); return lambda x, y, z: mix(mix(mix(paint(len(x), a), b, .5 * (k(x) < .15)), b, .5 * (k(y) < .15)), l, .75 * np.maximum(np.abs(k(x) - .32) < .022, np.abs(k(y) - .32) < .022))
def fur(a, b): return lambda x, y, z: mix(paint(len(x), a), b, ss(noise(x, y, z, 45), -.1, .8))
stage = lambda x, y, z: (y < Y0 + .3) & (z < 1.08) & (np.abs(x) > .98)
shelf = lambda x, y, z: (y > Y1 - .12) & (x > SX0 + .06) & (z < FL + 2.1)
gone = lambda x, y, z: stage(x, y, z) | shelf(x, y, z)

# ---------------------------------------------------------------- the room
R.bead(PINE_, PINE_D, 1.0, w=.14, tris=9000, hide=gone)
def paper(u, z):   # a faint plaid on the plaster
    k = lambda t, s: np.abs((t / s) % 1 - .5); q = mix(paint(len(u), 0xF1E6CE), 0xDFCFAC, .4 * ss(noise(u, z * 0, z, 2.4), -.1, 1)); q = mix(q, 0xCBB98E, .34 * (k(u, .42) < .13)); q = mix(q, 0xCBB98E, .34 * (k(z, .42) < .13)); return mix(q, OX, .20 * np.maximum(np.abs(k(u, .42) - .33) < .014, np.abs(k(z, .42) - .33) < .014))
R.skin('plaster', FL + .98, CH, lambda u, z: np.maximum(.016 + .005 * noise(u, z * 0, z, 3), .011), paper, 7000, gone)
R.rails((FL + 1.0, .035, .060, oak()), (FL + .08, .08, .050, wood(PINE_D, 0x223A30)), (CH - .09, .07, .10, oak()), hide=gone)
R.casings(cream, t=.12, sill=False); R.planks((0xB07C4C, 0xA06E42, 0xBC8A58), 0x6A4428, n=4); R.ceiling(0xEFE4CC, 0xCDBD9A, .30); R.beams((2.35, 4.55, 6.75))
LAMPS = [(x, y, CH - .01, 0) for x, y in ((-2.6, 3.35), (2.6, 3.35), (0, 3.35), (-1.7, 5.6), (1.15, 5.75), (2.65, 5.75))]
@piece('pendant', 1.6, 700, *LAMPS)
def _(c): pendant(c, .62, OX)
@glows('ClothingInBulb', 0xFFE0AE, 2.2, 1.4, 90, *[(x, y, z - .73, 0) for x, y, z, _ in LAMPS])
def _(c): c.ball((0, 0, 0), (.055, .055, .065), 0)
@piece('stagein', 3.4, 2400, (-2.6, 0, 0, 0), (2.6, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (n[:, 2] < -.6) | (y < Y0 + .02))
def _(c):   # what the show windows stand on, seen from the shop
    c.box((0, .84, FL), (3.36, 1.22, .535), green, .02); c.box((0, 1.44, FL), (3.36, .07, .82), green, .02); c.box((0, 1.44, FL + .80), (3.40, .13, .05), oak(), .018); c.box((0, 1.47, FL), (3.36, .06, .11), wood(PINE_D, 0x223A30), .015)
    panels(c, -1.66, 1.66, 5, 1.472, FL + .15, .60, PINE_, PINE_D, 1)
    for g in (-1, 1): c.box((g * 1.655, .84, FL), (.05, 1.22, .82), green, .018); c.box((g * 1.655, .82, FL + .80), (.11, 1.22, .05), oak(1), .018)
@piece('rug', 4, 900, (.05, 3.45, FL + .002, 0), vox=.0024, hide=lambda x, y, z, n: n[:, 2] < -.5)
def _(c):
    c.box((0, 0, 0), (1.50, 2.9, .022), tartan(PLAID, INKY, WOOL), .01)
    for g in (-1, 1): [c.rod((x, g * 1.44, .010), (x + .01, g * 1.53, .008), .013, WOOL) for x in np.linspace(-.72, .72, 25)]

# ---------------------------------------------------------------- what hangs on the rails: a garment on its hanger, the rail at z 0 running along Y
def garment(c, col, l=.92, w=.21, cuff=None, collar=None, front=None):
    c.line([(.022, 0, .012), (0, 0, .032), (-.022, 0, .010), (0, 0, -.030), (0, 0, -.055)], .0055, STEEL, n=6)
    for g in (-1, 1): c.rod((0, 0, -.055), (g * w * .86, 0, -.115), .013, oak())
    half = lambda z: np.interp(-z, [.06, .10, .15, .30, l], [.045, w * .72, w * .92, w * .84, w * .98])
    c.P(lambda x, y, z: smax(soft([np.abs(x) - half(z) + .03, np.abs(y) - .022 - .010 * np.sin(z * 9)], .032) - .006 * np.sin(x * 60 + z * 5) * ss(-z, .3, .8), np.maximum(z + .062, -l - z), .02), col, (-w - .04, w + .04, -.075, .075, -l - .01, -.05), .012)
    for g in (-1, 1):   # sleeves, hanging
        c.line([(g * w * .80, 0, -.135), (g * w * 1.06, -.012, -.32), (g * w * 1.04, -.020, -.62)], .044, col, .036, k=.012)
        c.rod((g * w * 1.04, -.020, -.600), (g * w * 1.04, -.020, -.645), .040, cuff or col, k=.006)
    if collar: c.torus((0, 0, -.075), .060, .030, collar, flat=.9)
    if front: front(c, l)
def buttoned(q): return lambda c, l: [c.ball((.02, -.058, -.2 - k * .13), .012, q) for k in range(int((l - .25) / .13))]
WEAR = {'parka': (shade(MUST, 0xB07F2C, 9, .5), .98, .22, 0x8A5C24, fur(0xF3EAD8, 0xCDBB9C), None), 'navy': (shade(NAVY, 0x22364C, 9, .5), 1.10, .21, None, fur(0xC9B49A, 0x8E7456), buttoned(BRASS)),
    'ox': (shade(OX, OX2, 9, .5), 1.14, .21, None, plaid(WOOL, PINE_, .06), buttoned(BRASS)), 'pine': (shade(0x55805E, PINE_D, 9, .5), .94, .22, WOOL, fur(0xF3EAD8, 0xCDBB9C), None), 'camel': (shade(0xC49A66, 0x9A7240, 9, .5), 1.12, .21, None, None, buttoned(INKY)),
    'red': (plaid(PLAID, INKY, .10), .82, .20, PLAID, None, buttoned(CREAM)), 'green': (plaid(0x5C8A62, 0x23402F, .10), .80, .20, None, None, buttoned(CREAM)), 'blue': (plaid(0x5B82A8, 0x22364C, .10), .82, .20, None, None, buttoned(CREAM)), 'gold': (plaid(0xDDAE55, 0x7A3E22, .10), .80, .20, None, None, buttoned(INKY)), 'grey': (plaid(0xCFC6B6, 0x5A5450, .10), .82, .20, None, None, buttoned(INKY))}
COATS, SHIRTS = ('parka', 'navy', 'ox', 'pine', 'camel'), ('red', 'green', 'blue', 'gold', 'grey')
HUNG = {k: [] for k in WEAR}; rng = np.random.default_rng(11)
def hang(kinds, n, at, yaw):   # never two alike side by side
    last = None
    for i in range(n):
        k = [q for q in kinds if q != last][int(rng.integers(len(kinds) - 1))]; last = k; HUNG[k].append((*at(i), yaw(i) + rng.uniform(-5, 5)))
RAILS = ((-1, 3.95, 6.15, COATS, .175), (1, 1.95, 4.35, SHIRTS, .150)); OFF = .30     # side, from, to, what, how close
for g, a, b, kinds, gap in RAILS: n = int((b - a - .24) / gap); hang(kinds, n, lambda i, g=g, a=a, gap=gap: (g * (IX - OFF), a + .17 + i * gap, RZ), lambda i, g=g: 0 if g > 0 else 180)
RR, RH = .40, 1.30; hang(SHIRTS + COATS[:2], 13, lambda i: (RX + RR * math.cos(i * tau / 13), RY + RR * math.sin(i * tau / 13), FL + RH), lambda i: i * 360 / 13)
for k, p in HUNG.items(): piece('hung_' + k, 1.3, 720, *p, vox=.0028)(lambda c, k=k: garment(c, WEAR[k][0], *WEAR[k][1:3], *WEAR[k][3:]))
for i, (g, a, b, *_) in enumerate(RAILS):
    @piece('rail%d' % i, 2.8, 1700, (g * IX, (a + b) / 2, 0, -90 * g), vox=.0026)
    def _(c, L=b - a):   # wall at y 0: a shelf over a brass rail
        c.rod((-L / 2, -OFF, RZ), (L / 2, -OFF, RZ), .018, brass); c.box((0, -.21, RZ + .16), (L + .06, .40, .042), oak(), .015); c.box((0, -.035, RZ + .04), (L, .035, .12), oak(), .012)
        for x in (-L / 2 + .02, 0, L / 2 - .02): c.box((x, -.21, RZ + .10), (.045, .36, .065), oak(1), .015); c.rod((x, -OFF, RZ), (x, -OFF, RZ + .12), .014, brass); c.line([(x, -.05, RZ - .16), (x, -.14, RZ - .02), (x, -.30, RZ + .10)], .016, brass)
@piece('roundrack', 1.6, 1100, (RX, RY, FL, 0))
def _(c):
    c.torus((0, 0, RH), RR, .015, brass); c.lathe([(0, 0), (.24, 0), (.25, .03), (.05, .06), (0, .06)], IRON, r=.010); c.rod((0, 0, .04), (0, 0, RH + .10), .020, brass); c.ball((0, 0, RH + .13), .040, brass); [c.rod((0, 0, RH), (RR * math.cos(a), RR * math.sin(a), RH), .012, brass) for a in np.arange(4) * tau / 4 + .24]
    c.box((0, 0, RH + .16), (.030, .030, .10), oak(2), .008); c.box((0, 0, RH + .24), (.44, .030, .17), cream, .012)
    for f in (0, 180):
        with c.at((0, 0, 0), az=f): c.text('SALE', (0, -.015, RH + .325), .105, OX, .010)

# ---------------------------------------------------------------- hats
def beanie(c, q, q2, pom=CREAM):
    kn = lambda x, y, z: mix(paint(len(x), q), q2, .6 * ss(np.sin(np.arctan2(y, x) * 26), .1, .9)); c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .045), (.105, .105, .125)), -z, .012), kn, (-.12, .12, -.12, .12, -.01, .18), .006); c.torus((0, 0, .026), .098, .026, wood(q2, mixhex(q2, .8), 30, .5), flat=1.2); c.ball((0, 0, .175), .038, fur(pom, 0xCDBB9C), lump=.004, f=60)
def trapper(c, q, q2):   # leather, fur turned up all round, its ear flaps down
    f = fur(q2, mixhex(q2, .72)); c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .04), (.108, .108, .115)), -z, .012), wood(q, mixhex(q, .7), 14, .5), (-.12, .12, -.12, .12, -.01, .17), .006); c.torus((0, 0, .040), .103, .034, f, flat=1.25); c.ball((0, -.108, .065), (.070, .024, .046), f, .01)
    for g in (-1, 1): c.ball((g * .118, .01, -.035), (.026, .050, .075), f, .015)
def felt(c, q, band):   # a brimmed hat
    w_ = wood(q, mixhex(q, .74), 12, .4); c.P(lambda x, y, z: np.maximum(np.hypot(x, y) - .175, np.abs(z - .012 - .9 * np.maximum(np.abs(x) - .06, 0) ** 1.6) - .008), w_, (-.18, .18, -.18, .18, -.01, .07), .006); c.P(lambda x, y, z: smax(np.hypot(x, y * .9) - .100 + .16 * np.maximum(z - .06, 0), np.maximum(z - .135 + .030 * bump(x, 0, .03), -z), .02), w_, (-.12, .12, -.13, .13, 0, .15), .006); c.torus((0, 0, .032), .098, .014, band, flat=1.4)
HATS = {'red': lambda c: beanie(c, 0xC9453A, 0x8E2A24), 'mustard': lambda c: beanie(c, MUST, 0xA8752A, 0x5E7A5E), 'pine': lambda c: beanie(c, 0x5C8A62, PINE_D), 'navy': lambda c: beanie(c, NAVY, WOOL, 0xC9453A), 'trapper': lambda c: trapper(c, 0x8A5232, 0xE8D8BC), 'trapper2': lambda c: trapper(c, 0x4A5A4E, 0xB08A62), 'felt': lambda c: felt(c, 0x8E6A48, OX), 'felt2': lambda c: felt(c, 0x4A4644, MUST)}
PEGS = [(x, z) for z in (FL + 1.36, FL + 1.80) for x in np.linspace(-1.95, .15, 6)]; ON = {k: [] for k in HATS}; names = list(HATS)
for i, (x, z) in enumerate(PEGS): ON[names[(i * 5 + (i >= 6) * 5) % 8]].append((x, Y1 - .175, z + .035, 0))
for g, a, b, *_ in RAILS:   # and along the shelves over the rails
    for i, y in enumerate(np.arange(a + .25, b - .1, .46)): ON[names[(i * 3 + (g > 0) * 4) % 8]].append((g * (IX - .23), y, RZ + .204, -90 * g))
for k, p in ON.items(): piece('hat_' + k, 1, 460, *p)(lambda c, k=k: HATS[k](c))
@piece('pegs', 2.6, 1500, (-.90, Y1, 0, 0), vox=.0026)
def _(c):   # turned pegs with a wooden head on each, for the hats
    for z in (FL + 1.36, FL + 1.80):
        c.box((0, -.03, z - .07), (2.44, .035, .11), oak(), .014)
        for x in np.linspace(-1.05, 1.05, 6): c.rod((x, -.03, z - .015), (x, -.175, z + .01), .017, oak(1)); c.ball((x, -.175, z + .030), (.060, .060, .030), oak(1))

# ---------------------------------------------------------------- boots
BY0, BY1, BZ = 1.78, 3.62, (.10, .54, .98)
def boot(c, q, sole, cuff, tall=.24):
    w_ = shade(q, mixhex(q, .72), 16, .5); c.box((0, -.032, 0), (.104, .262, .034), sole, .016)
    c.ball((0, -.075, .060), (.050, .088, .048), w_, .012); c.rod((0, .045, .055), (0, .050, tall - .03), .050, w_, .055, k=.03); c.torus((0, .050, tall - .012), .052, .022, cuff, flat=1.1); [c.rod((-.026, .000 - .022 * (2 - k), .10 + k * .035), (.026, .000 - .022 * (2 - k), .10 + k * .035), .006, CREAM) for k in range(3)]
PAIRS = ((0xA0683A, 0x3A2A20, fur(0xF0E6D2, 0xCDBB9C), .25), (0x6E3A2A, 0x2E2420, 0x4A2A20, .21), (0x3E4A44, 0xD8C49A, fur(0xB08A62, 0x7E5E40), .27), (0xC9943E, 0x4A3222, 0x8A5C24, .20))
SPOT = {k: [] for k in range(4)}
for j, z in enumerate(BZ):
    for i, y in enumerate(np.arange(BY0 + .19, BY1 - .1, .292)): SPOT[(i + 2 * j + (i * j) % 3) % 4].append((-IX + .21, y, FL + z, 90))
for k, p in SPOT.items():
    @piece('boots%d' % k, 1, 620, *p)
    def _(c, k=k):
        for x, a in ((-.064, 4), (.064, -5)):
            with c.at((x, 0, 0), az=a): boot(c, *PAIRS[k])
@piece('bootcase', 2.2, 1500, (-IX + .20, (BY0 + BY1) / 2, FL, 90), hide=lambda x, y, z, n: y > .175)
def _(c): shelves(c, BY1 - BY0, .37, BZ, 1.46, 3, 0x9A6840, 0x6A4428, back=green)
def sheet(q): return shade(q, mixhex(q, .8), 9, .3)
@piece('boxes', 1.6, 1500, (-IX + .20, (BY0 + BY1) / 2, FL + 1.49, 90))
def _(c):   # shoe boxes and a round hat box on top
    for x, z, a, q, l in ((-.66, 0, 4, 0xB9653F, CREAM), (-.65, .135, -6, 0x5C7E6A, CREAM), (-.22, 0, -3, 0x46607C, MUST), (.62, 0, 5, MUST, CREAM)):
        with c.at((x, 0, z), az=a): c.box((0, 0, 0), (.36, .23, .125), sheet(q), .010); c.box((0, 0, .085), (.376, .246, .045), sheet(mixhex(q, .86)), .010); c.box((0, -.117, .025), (.12, .006, .042), l, .002)
    c.cyl((.20, 0, 0), .155, .17, lambda x, y, z: mix(paint(len(x), OX), WOOL, np.floor(np.arctan2(y, x - .20) / tau * 18) % 2), .010); c.cyl((.20, 0, .14), .165, .045, OX2, .012); bow(c, (.20, -.02, .205), .8, MUST)

# ---------------------------------------------------------------- folded woollens: on the round table, and up the shelves behind the counter
KNITS = ((0xC9553F, WOOL, 0x5C8A62, MUST), (NAVY, 0x9AB0C2, WOOL), (0x8E4438, 0xD98F6A, 0x6E3029, WOOL), (PINE_, MUST, 0xA8BFA0, PINE_D), (plaid(PLAID, INKY, .07), plaid(0x5B82A8, 0x22364C, .07), plaid(0xDDAE55, 0x7A3E22, .07)))
FOLD = {k: [] for k in range(5)}; rng = np.random.default_rng(3); SZ = (.10, .52, .94, 1.36, 1.78)
for j, z in enumerate(SZ[:-1]):
    for i, x in enumerate(np.arange(SX0 + .27, SX1 - .15, .425)): FOLD[(i * 2 + j * 3) % 5].append((x + rng.uniform(-.012, .012), SY - .01, FL + z, rng.uniform(-4, 4)))
for i in range(6): a = i * tau / 6 + .3; FOLD[(i * 2) % 5].append((TX + .40 * math.cos(a), TY + .40 * math.sin(a), FL + .765, math.degrees(a) + 90, .92))
for k, p in FOLD.items(): piece('fold%d' % k, 1.1, 460, *p, vox=.0028)(lambda c, k=k: folded(c, (0, 0, 0), KNITS[k], .33, .27))
@piece('backshelf', 4, 3000, ((SX0 + SX1) / 2, SY, FL, 0), vox=.0025, hide=lambda x, y, z, n: y > .175)
def _(c): L = SX1 - SX0; shelves(c, L, .37, SZ, 2.18, 5, 0x9A6840, 0x6A4428, back=green); c.box((0, -.17, 0), (L - .06, .03, .085), dark(), .01)
@piece('shelfthings', 3.6, 3400, ((SX0 + SX1) / 2, SY, FL + SZ[-1], 0), vox=.0022)
def _(c):   # the top row: yarn, a wrapped parcel, baskets
    for x, qs in ((-1.45, (0xC9453A, MUST, WOOL)), (.62, (0x5C8A62, NAVY, 0xD98F6A))):
        c.lathe([(0, 0), (.15, 0), (.18, .15), (.165, .15), (.14, .02), (0, .02)], lambda x_, y, z: mix(paint(len(x_), 0xC79A5C), 0x8A6232, .7 * ss(np.sin(z * 190) * np.sin(np.arctan2(y, x_ - x) * 16), -.1, .7)), (x, 0, 0), .010)
        for k, q in enumerate(qs): a = k * tau / 3 + .5; c.ball((x + .075 * math.cos(a), .075 * math.sin(a), .165), .078, stripes(q, mixhex(q, .78), .020, k % 3, .5), .004)
    for x, q, q2 in ((-.72, 0xB98E5E, OX), (1.40, 0x5C7E6A, CREAM)): c.box((x, 0, 0), (.38, .26, .17), sheet(q), .012); c.box((x, 0, -.001), (.040, .268, .178), q2, .004); c.box((x, 0, -.001), (.388, .040, .178), q2, .004); bow(c, (x, -.02, .20), .8, q2)
    c.lathe([(0, 0), (.09, 0), (.10, .02), (.09, .03), (0, .03)], oak(2), (-.10, 0, 0), .006); c.rod((-.10, 0, .02), (-.10, 0, .13), .020, oak(2)); c.ball((-.10, 0, .17), (.055, .055, .065), LINEN)   # a hat stand
piece('standhat', 1, 700, ((SX0 + SX1) / 2 - .10, SY, FL + SZ[-1] + .175, 0))(HATS['trapper'])
@piece('table', 2, 2000, (TX, TY, FL, 0))
def _(c):
    c.lathe([(0, .70), (.66, .70), (.68, .73), (.66, .765), (0, .765)], oak(), r=.012); c.lathe([(0, .60), (.50, .60), (.50, .70), (0, .70)], dark(), r=.01); c.lathe([(0, .10), (.09, .10), (.06, .20), (.10, .34), (.07, .52), (.13, .60), (0, .60)], dark(2), r=.012)
    for a in np.arange(4) * tau / 4 + .5: c.line([(.04 * math.cos(a), .04 * math.sin(a), .20), (.24 * math.cos(a), .24 * math.sin(a), .13), (.42 * math.cos(a), .42 * math.sin(a), .035)], .036, dark())
@piece('tabletop', 1.2, 1700, (TX, TY, FL + .765, 0))
def _(c):   # a twig tree hung with mittens
    c.lathe([(0, 0), (.09, 0), (.075, .06), (0, .06)], oak(2), r=.01); c.rod((0, 0, .04), (0, 0, .56), .018, dark(2), .012)
    for k, (q, q2) in enumerate(((0xC9453A, CREAM), (NAVY, WOOL), (0x5C8A62, CREAM), (MUST, OX))):
        a = k * tau / 4 + .5; C, S_, z = math.cos(a), math.sin(a), .40 + .07 * (k % 2); c.rod((0, 0, z - .06), (.15 * C, .15 * S_, z), .010, dark(2)); X, Y = .145 * C, .145 * S_
        c.ball((X, Y, z - .125), (.036, .036, .058), wood(q, mixhex(q, .8), 40, .4), .006); c.ball((X - .034 * S_, Y + .034 * C, z - .110), (.016, .016, .030), q, .008); c.torus((X, Y, z - .066), .030, .013, q2)

# ---------------------------------------------------------------- the fitting room, its curtain half drawn; the mirror, the bench under the hats
FW, FD, FH = FX + IX, Y1 - FY, 2.12
@piece('booth', 2.8, 3400, (0, 0, 0, 0), vox=.0026)
def _(c):
    c.box((FX, (FY + Y1) / 2, FL), (.07, FD, FH), green, .02); m = (FX - IX) / 2
    for y in np.linspace(FY + .30, Y1 - .30, 3): c.box((FX + .035, y, FL + .16), (.030, .34, FH - .34), wood(PINE_, PINE_D, 6, .4), .012)
    c.box((FX, FY, FL), (.11, .11, FH + .02), oak(2), .02); c.box((-IX + .045, FY, FL), (.09, .11, FH + .02), oak(2), .02); c.box((m, FY, FL + FH), (FW + .10, .13, .24), oak(), .025); c.box((FX, (FY + Y1) / 2, FL + FH - .02), (.12, FD, .07), oak(1), .018)
    c.text('FITTING ROOM', (m, FY - .066, FL + FH + .12), .125, CREAM, .014); c.rod((-IX + .06, FY, FL + FH - .09), (FX, FY, FL + FH - .09), .018, brass)
    c.box((-IX + .55, Y1 - .17, FL + .42), (.62, .32, .045), oak(), .015); [c.box((-IX + .55 + g * .27, Y1 - .17, FL), (.05, .28, .43), oak(2), .012) for g in (-1, 1)]; c.box((-IX + .72, Y1 - .025, FL + 1.55), (.84, .04, .09), oak(), .012)
    for x in (-IX + .42, -IX + .72, -IX + 1.02): c.line([(x, Y1 - .05, FL + 1.60), (x, Y1 - .13, FL + 1.58), (x, Y1 - .14, FL + 1.64)], .010, brass)
@piece('curtain', 2, 1900, (-IX + .48, FY, FL + .06, 0), vox=.0026)
def _(c):   # heavy plaid wool in deep folds
    h = FH - .20; fold = lambda x: .050 * np.sin(x * 38) + .012 * np.sin(x * 17 + 1); pl = plaid(OX, INKY, .20); c.P(lambda x, y, z: smax(np.abs(y - fold(x) * (1 - .25 * z / h)) * .62 - .014, np.maximum(np.abs(x) - .40, np.maximum(-z, z - h)), .012), pl, (-.42, .42, -.09, .09, -.01, h + .01), .004)
    [c.torus((x, 0, h + .042), .026, .007, brass, axis=0) for x in np.linspace(-.36, .36, 6)]
@piece('mirror', 2, 1700, (-2.38, 7.28, FL, -14))
def _(c):   # a tall mirror in a swinging frame
    for g in (-1, 1): c.lathe([(0, 0), (.028, 0), (.022, .30), (.032, .60), (.020, 1.10), (.026, 1.24), (0, 1.30)], dark(2), (g * .34, 0, .05), .008); c.rod((g * .34, -.20, .03), (g * .34, .20, .03), .030, dark(1)); c.ball((g * .30, 0, .98), .028, brass)
    c.rod((-.34, 0, .20), (.34, 0, .20), .020, dark())
    with c.at((0, 0, .98), ax=6):
        f = lambda x, z: soft([np.abs(x) - .17, np.abs(z) - .62], .10)
        c.P(lambda x, y, z: smax(np.abs(f(x, z)) - .032, np.abs(y) - .030, .012), oak(2), (-.32, .32, -.05, .05, -.77, .77), .004); c.P(lambda x, y, z: np.maximum(f(x, z), np.abs(y - .004) - .010), lambda x, y, z: mix(mix(paint(len(x), 0xBFD3DA), 0xE8F1F2, ss(np.sin((x * 1.0 + z * .55) * 11), .55, .7)), 0x93AEB9, .5 * ss(-z, 0, .8)), (-.28, .28, -.02, .02, -.73, .73), .003)
@piece('bench', 2.2, 1800, (-.90, Y1 - .30, FL, 0))
def _(c):
    c.box((0, 0, .36), (1.56, .40, .055), oak(), .018); [c.lathe([(0, 0), (.030, 0), (.022, .08), (.036, .22), (.028, .36), (0, .36)], dark(2), (x, y, 0), .008) for x in (-.70, .70) for y in (-.14, .14)]; c.box((0, 0, .41), (1.48, .38, .085), wood(0xA8433A, 0x7A2A24, 9, .4), .035)
    [c.ball((x, -.02, .490), (.014, .014, .007), BRASS) for x in (-.45, 0, .45)]
    with c.at((.52, .08, .60), ax=-14): c.ball((0, 0, 0), (.17, .065, .16), plaid(WOOL, PINE_, .09), .03)
@piece('sheepskin', 1.8, 900, (-.88, 6.62, FL + .004, 8), vox=.0026, hide=lambda x, y, z, n: n[:, 2] < -.6)
def _(c): c.P(lambda x, y, z: smax(np.hypot(x / .62, y / .40) - 1 - .10 * np.cos(4 * np.arctan2(y / .4, x / .62)), 0 * x - 1, .02) * .40 + np.maximum(np.abs(z - .015) - .022, 0) - .016 * noise(x, y, z * 0, 13) - .007 * noise(x, y, z * 0, 31), shade(0xF6EFE0, 0xDCCDB0, 9, .5), (-.76, .76, -.52, .52, -.005, .075), .01)
@piece('moose', 1.7, 3400, (-.90, Y1 - .02, FL + 2.52, 0))
def _(c):   # a knitted moose's head on a shield, in a scarf
    m = lambda x, y, z: mix(paint(len(x), 0x9A6E4A), 0x6E4A2E, .55 * ss(np.sin((z + .5 * np.abs(x)) * 120), .1, .9)); c.P(lambda x, y, z: np.maximum(soft([np.abs(x) - .15 + .30 * np.maximum(-z, 0), np.abs(z) - .20], .05), np.abs(y + .02) - .022), dark(2), (-.24, .24, -.05, .01, -.27, .27), .004)
    c.rod((0, -.04, -.05), (0, -.20, .03), .105, m, .095, k=.03); c.ball((0, -.24, .06), (.092, .10, .095), m, .03); c.ball((0, -.36, -.015), (.078, .105, .072), wood(0xB98C64, 0x8E6440, 20, .4), .04)
    for g in (-1, 1): c.ball((g * .068, -.305, .090), .016, INKY); c.ball((g * .034, -.452, .005), (.013, .010, .015), 0x4A2E20); c.ball((g * .135, -.205, .105), (.060, .022, .034), m, .012); c.line([(g * .05, -.20, .140), (g * .17, -.19, .185), (g * .27, -.19, .215)], .028, 0xC2A478, k=.01); c.ball((g * .33, -.19, .275), (.105, .024, .070), 0xC2A478, .02); [c.rod((g * (.27 + k * .055), -.19, .31), (g * (.275 + k * .070), -.195, .385 - .012 * k), .021, 0xC2A478, .012, k=.012) for k in range(4)]
    c.torus((0, -.115, -.030), .118, .038, stripes(PLAID, CREAM, .06, 2), axis=1); c.box((.06, -.165, -.25), (.075, .032, .20), stripes(PLAID, CREAM, .06, 2), .014)

# ---------------------------------------------------------------- the counter
@piece('counter', 2.8, 3800, (CX, CY, 0, 0), vox=.0026)
def _(c):
    c.box((0, 0, FL), (CL - .10, .52, .92), dark(2), .025); c.box((0, 0, FL), (CL - .03, .60, .11), dark(), .022); c.box((0, 0, CT - .065), (CL + .06, .70, .065), oak(), .022); panels(c, -CL / 2 + .06, CL / 2 - .06, 4, -.265, FL + .15, .72, PINE_, PINE_D); panels(c, -CL / 2 + .06, CL / 2 - .06, 3, .265, FL + .15, .72, 0x9A6840, 0x6A4428, 1)
    c.box((-.18, -.355, CT - .050), (1.60, .012, .036), MUST, .004); [c.box((-.98 + k * .10, -.362, CT - .050), (.007, .010, .036 if k % 5 == 0 else .020), INKY, .001) for k in range(17)]   # a yard measure along its edge
piece('register', 1.7, 2200, (CX + .62, CY + .04, CT, 180, .90))(made(DINER, 'register'))
@piece('counterthings', 1.9, 5200, (CX - .30, CY, CT, 0), vox=.0024)
def _(c):
    c.box((-.52, .02, 0), (.40, .28, .16), sheet(0xC39A66), .010); [c.rod(p, q, .008, PLAID) for p, q in (((-.725, .02, .163), (-.315, .02, .163)), ((-.52, -.125, .163), (-.52, .165, .163)), ((-.52, -.123, 0), (-.52, -.123, .16)), ((-.725, .02, 0), (-.725, .02, .16)))]; bow(c, (-.52, .01, .185), .75, PLAID)   # a parcel in brown paper
    c.line([(-.16, -.14, .012), (-.04, -.20, .012), (.08, -.12, .012), (.20, -.17, .012), (.29, -.10, .012)], .014, MUST, n=8); c.cyl((.33, -.06, 0), .046, .040, 0xC9453A, .010); c.cyl((.33, -.06, .036), .018, .008, BRASS, .003)   # a tape measure run out
    c.ball((.02, .10, .035), (.060, .060, .042), 0xC9453A, .004); c.torus((.02, .10, .020), .058, .014, PINE_); [c.rod((.02 + .02 * math.cos(a), .10 + .02 * math.sin(a), .06), (.02 + .042 * math.cos(a), .10 + .042 * math.sin(a), .115), .003, STEEL) for a in (0, 1.7, 3.1, 4.6)]; [c.ball((.02 + .042 * math.cos(a), .10 + .042 * math.sin(a), .118), .010, q) for a, q in ((0, CREAM), (1.7, MUST), (3.1, NAVY), (4.6, CREAM))]
    c.lathe([(0, 0), (.040, 0), (.046, .10), (.039, .10), (.034, .02), (0, .02)], 0x5B82A8, (.30, .16, 0), .005); c.torus((.350, .16, .052), .028, .009, 0x5B82A8, axis=1); c.ball((.30, .16, .080), (.035, .035, .006), 0x6A3E20)   # her tea
    with c.at((.16, .19, 0), ax=-10, az=180): c.box((0, 0, 0), (.15, .020, .19), brass, .010); c.box((0, -.011, .020), (.112, .008, .150), 0x9CB8C0, .003); [c.ball((x, -.018, .085 + .012 * (x > 0)), (.020, .008, .022), q) for x, q in ((-.026, 0xE0AE88), (.026, 0xC98E66))]; [c.ball((x, -.018, .050), (.026, .008, .026), q) for x, q in ((-.026, 0xC9453A), (.026, NAVY))]   # a photograph, turned to the clerk
@piece('bags', 1.4, 1500, (CX - CL / 2 - .02, CY + .60, FL, 24))
def _(c):   # paper bags by the counter's end, ready to go
    for x, y, a, q, q2, s in ((0, 0, 0, 0xC39A66, OX, 1), (-.05, .24, 30, PINE_, CREAM, .82)):
        with c.at((x, y, 0), az=a): c.box((0, 0, 0), (.30 * s, .16 * s, .36 * s), sheet(q), .010); c.box((0, 0, .33 * s), (.26 * s, .12 * s, .04 * s), mixhex(q, .55), .004); [c.line([(-.07 * s, y_ * s, .34 * s), (-.06 * s, y_ * s, .46 * s), (.06 * s, y_ * s, .46 * s), (.07 * s, y_ * s, .34 * s)], .007, q2, n=6) for y_ in (-.065, .065)]; c.text('F&F', (0, -.080 * s, .19 * s), .085 * s, q2, .008)
@piece('nameboard', 3, 2600, ((SX0 + SX1) / 2, Y1 - .034, FL + 2.58, 0), vox=.0024)
def _(c): frame(c, 2.75, .50, wood(NAVY, 0x22364C, 7, .5), 0x9A6840, 0x6A4428); c.text('FLANNEL & FUR', (0, -.036, .055), .185, CREAM, .022, 'slab'); c.text('MENDED FREE, ALWAYS', (0, -.036, -.145), .088, MUST, .012)

# ---------------------------------------------------------------- the tailor's corner
MX, MY = IX - .32, 5.12
@piece('sewing', 1.9, 4200, (MX, MY, FL, -90), vox=.0024)
def _(c):   # a treadle table and its machine
    c.box((0, 0, .72), (.98, .50, .045), oak(), .016); c.box((0, -.235, .62), (.90, .03, .10), dark(), .012); [c.ball((x, -.258, .67), .014, brass) for x in (-.28, .28)]
    for g in (-1, 1): c.line([(g * .40, -.20, .70), (g * .34, -.05, .38), (g * .40, -.20, .03)], .020, IRON); c.line([(g * .40, .20, .70), (g * .34, .05, .38), (g * .40, .20, .03)], .020, IRON); c.rod((g * .40, -.22, .025), (g * .40, .22, .025), .024, IRON)
    c.rod((-.36, 0, .38), (.36, 0, .38), .016, IRON); c.box((0, -.04, .08), (.36, .26, .025), IRON, .010); c.rod((-.40, 0, .09), (.40, 0, .09), .014, IRON)
    ink = wood(0x2E3034, 0x1C1D20, 9, .4); c.box((0, .04, .765), (.44, .20, .045), ink, .018); c.rod((.155, .04, .80), (.155, .04, .985), .042, ink, .036, k=.02); c.rod((.155, .04, 1.00), (-.135, .04, 1.00), .040, ink, .034, k=.02); c.rod((-.135, .04, 1.00), (-.135, .04, .90), .034, ink, .024, k=.02); c.rod((-.135, .04, .90), (-.135, .04, .82), .006, STEEL); c.torus((.225, .04, .985), .058, .014, brass, axis=0); c.rod((.18, .04, .985), (.24, .04, .985), .014, brass)
    c.box((.01, .0, 1.0), (.14, .006, .012), GOLDY, .002); c.rod((.06, .04, 1.03), (.06, .04, 1.075), .020, 0xC9453A); c.line([(-.08, -.02, .815), (-.20, -.08, .800), (-.34, -.16, .785), (-.42, -.235, .74), (-.42, -.262, .56)], .012, PLAID, n=5)
    c.P(lambda x, y, z: smax(np.abs(z - .815 + .10 * np.maximum(-x - .22, 0) + .006 * np.sin(x * 40)) - .010, np.maximum(np.abs(x + .26) - .20, np.abs(y + .02) - .14), .008), tartan(PLAID, INKY, WOOL, .11), (-.48, -.05, -.18, .14, .76, .85), .004)   # the shirt being hemmed
@piece('stool', 1.4, 800, (MX - .56, MY, FL, 0))
def _(c): c.lathe([(0, .42), (.17, .42), (.18, .45), (.17, .47), (0, .47)], oak(), r=.008); c.ball((0, 0, .475), (.160, .160, .035), plaid(PINE_, WOOL, .08), .01); [c.rod((.17 * math.cos(a), .17 * math.sin(a), 0), (.10 * math.cos(a), .10 * math.sin(a), .43), .020, dark(2)) for a in np.arange(4) * tau / 4 + .4]
@piece('spools', 1.5, 3000, (IX - .02, MY, FL + 1.25, -90))
def _(c):   # thread, every colour she has
    c.box((0, -.02, 0), (1.02, .03, .66), wood(0xE6D3AE, 0xC9B084, 5, .4), .012); [c.box((0, -.05, z), (1.02, .08, .024), oak(), .008) for z in (.02, .23, .44)]; c.box((0, -.03, .64), (1.08, .07, .035), oak(), .012)
    q = (0xC9453A, 0xD98F3E, MUST, 0x84A85E, PINE_, 0x4FA3A5, NAVY, 0x7B5A80, WOOL, OX)
    for j in range(3):
        for i in range(8): x, z = -.42 + i * .12, .044 + j * .21; c.rod((x, -.055, z + .012), (x, -.055, z + .108), .031, q[(i + j * 3) % 10]); [c.cyl((x, -.055, z + h), .036, .014, 0xC79A5C, .004) for h in (0, .106)]
@piece('dummy', 2.6, 5200, (3.72, 6.10, FL, -62), vox=.0024)
def _(c):   # a coat half made, pinned and chalked
    form(c, lambda c: (torso(c, lambda x, y, z: shade(0xB9A88C, 0x8E7C62, 14, .5)(x, y, z), .62, .195), [c.line([(g * .10, -.150, 1.28), (g * .115, -.165, 1.05), (g * .12, -.165, .78)], .005, WOOL) for g in (-1, 1)], c.line([(-.13, -.06, 1.385), (-.10, -.155, 1.22), (-.115, -.180, .95), (-.105, -.180, .84)], .013, MUST), c.line([(.13, -.06, 1.385), (.10, -.155, 1.22), (.105, -.180, 1.02)], .013, MUST)))

# ---------------------------------------------------------------- on the walls
for n, t, at in (('coats', 'COATS', (-IX + .02, 5.05, FL + 2.52, 90)), ('flannel', 'FLANNELS', (IX - .02, 3.15, FL + 2.52, -90)), ('boots', 'BOOTS', (-IX + .02, 2.70, FL + 2.24, 90))):
    piece('board_' + n, 1.3, 800, at)(lambda c, t=t: hungboard(c, .16 * len(t) + .16, .30, [(t, 0, 0, .16, CREAM)], OX, 0x9A6840, 0x6A4428))
piece('clock', 1.5, 1300, (0, Y0 + .03, FL + 2.72, 180))(lambda c: clock(c, .17, brass, at=(2, 10)))
@piece('garland', 3.2, 2600, *[(g * 2.52, Y0 + .10, CH - .40, 180) for g in (-1, 1)], vox=.0026)
def _(c):   # paper mittens and stars on a string over the windows
    P = [(x, 0, -.12 * (1 - (x / 1.45) ** 2)) for x in np.linspace(-1.45, 1.45, 13)]; c.line(P, .008, WOOL, n=3)
    for k, x in enumerate(np.linspace(-1.2, 1.2, 9)):
        z, q = -.12 * (1 - (x / 1.45) ** 2), (0xC9453A, CREAM, PINE_, MUST)[k % 4]
        if k % 2: c.slab([(r * math.sin(a), r * math.cos(a)) for i in range(10) for a in (i * tau / 10,) for r in ((.075, .034)[i % 2],)], .014, q, (x, -.004, z - .085), .005)
        else: c.ball((x, -.004, z - .095), (.042, .012, .060), q, .004); c.ball((x + .042, -.004, z - .090), (.018, .011, .032), q, .008); c.box((x, -.004, z - .050), (.066, .024, .026), CREAM if q != CREAM else 0xC9453A, .008)
@piece('fern', 1.4, 2200, (-1.0 + .02, 1.80, FL, 0, .9), (3.90, 1.72, FL, 60, .9))
def _(c):   # little firs in pots, for the winter
    c.lathe([(0, 0), (.13, 0), (.165, .24), (.18, .25), (.18, .28), (.15, .28), (.14, .24), (0, .24)], wood(OX, OX2, 12, .5), r=.010); c.ball((0, 0, .25), (.15, .15, .03), SOIL); c.rod((0, 0, .24), (0, 0, .95), .022, 0x6A4A30, .01)
    for k in range(5): z, r = .36 + k * .125, .21 - k * .037; c.P(lambda x, y, zz, z=z, r=r: smax(np.hypot(x, y) - np.clip(r * (1 - (zz - z) / .20), 0, 9) - .016 * np.sin(np.arctan2(y, x) * 9 + k), np.maximum(z - .01 - zz, zz - z - .20), .02) * .8, wood(GREEN, GREEN2, 24, .7), (-r - .03, r + .03, -r - .03, r + .03, z - .02, z + .20), .015)
    for i in range(9): a, h = i * 2.4, .42 + i * .055; r = .20 - .26 * (h - .36); c.ball((r * math.cos(a), r * math.sin(a), h), .016, (BERRY, MUST)[i % 2])

def solids():
    B = [R.floor(), (CX, CY, FL, CL + .04, .68, CT - FL), (CX + .62, CY + .04, CT, .40, .38, .45), ((SX0 + SX1) / 2, SY, FL, SX1 - SX0, .38, 2.3), (-IX + .20, (BY0 + BY1) / 2, FL, .38, BY1 - BY0, 1.75), (-.90, Y1 - .30, FL, 1.56, .42, .50), (-2.38, 7.28, FL, .74, .42, 1.75)]
    B += [(g * (IX - .27), (a + b) / 2, FL + .5, .54, b - a, 1.4) for g, a, b, *_ in RAILS] + [(TX, TY, FL, 1.0, 1.32, .77), (TX, TY, FL, 1.32, 1.0, .77), (RX, RY, FL, 1.12, 1.12, 1.45)]
    B += [(FX, (FY + Y1) / 2, FL, .10, FD, FH), (-IX + .48, FY, FL, .82, .14, FH), (MX, MY, FL, .52, .98, 1.05), (MX - .56, MY, FL, .34, .34, .48), (3.72, 6.10, FL, .44, .44, 1.5), (-.98, 1.80, FL, .30, .30, .8), (3.90, 1.72, FL, .30, .30, .8), (CX - CL / 2 - .06, CY + .68, FL, .34, .42, .4)]
    return boxes('ClothingInside-colonly', B)
VIEWS = {'in': ((0, .6, 2.0), (.1, 7, 1.6)), 'left': ((.6, 3.0, 1.95), (-4.2, 4.2, 1.5)), 'right': ((-.6, 2.6, 1.95), (4.2, 3.9, 1.5)), 'counter': ((.6, 4.3, 1.95), (2.2, 6.4, 1.35)), 'back': ((.1, 4.2, 1.95), (-1.6, 7.7, 1.6)), 'fit': ((-1.9, 4.9, 1.95), (-3.7, 7.2, 1.3)), 'front': ((.2, 6.0, 2.1), (0, .3, 1.6)), 'boots': ((-2.2, 2.4, 1.9), (-4.2, 2.8, 1.2)), 'sew': ((2.2, 4.55, 1.95), (4.0, 5.4, 1.3)), 'behind': ((1.2, 6.9, 1.95), (2.6, 5.4, 1.2)), 'things': ((1.5, 5.0, 1.95), (1.6, 5.9, 1.3)), 'knits': ((-.4, 2.6, 1.9), (-1.8, 3.3, 1.0)), 'shelf': ((1.9, 6.2, 1.9), (2.0, 7.6, 1.9))}
if __name__ == '__main__': SHOP.build('clay_clothing_in', None, solids, views=VIEWS)
