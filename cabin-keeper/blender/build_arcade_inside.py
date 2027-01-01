"""
Pixel Pines Arcade's inside in clay: the space carpet, dark walls with their neon, twenty-two cabinets, the claw machine, the
prize counter under its wall of plushies. The layout and measurements are the ones the plain one had; arcade.py keeps the
colliders, the glass, the cabinets' screens and the claw that moves, and the lists both use (ARC_CABS, ARC_PLUSH).
See clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_arcade_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *
from arcade import ARC_CABS, ARC_CLAW, ARC_PLUSH
from clay_kit import word, FONTS

IX, IY0, IY1, FL, CH = 7.78, .22, 11.78, .35, 3.85
WALL, WALL2, NAVY, NAVY2, FRAME, FRAME2, PURP, PURP2, PINK, PINK2, WHITE = 0x3A3468, 0x292450, 0x2C3570, 0x1C2350, 0x34363F, 0x212329, 0x7A48BC, 0x502C86, 0xE4609F, 0xB03A78, 0xF0ECE2
N_PURP, N_PINK, N_TEAL, N_BLUE, N_RED, N_YEL, N_GREEN = 0xB04CFF, 0xFF4FB0, 0x3FF0E0, 0x8FD8FF, 0xFF4030, 0xFFD040, 0x5CF07A
SHOP = Shop('ArcadeIn'); piece, glows = SHOP.piece, SHOP.glows
navy, dark, purp, pink, white, chrome = wood(NAVY, NAVY2, 6, .5), wood(FRAME, FRAME2, 7, .5), wood(PURP, PURP2, 6, .45), wood(PINK, PINK2, 6, .45), wood(WHITE, 0xD2CCBE, 6, .4), wood(CHROME, 0x98A2AA, 14, .4)
WIN = [(-6.9, -1.3, FL + .55, FL + 2.75), (1.3, 6.9, FL + .55, FL + 2.75), (-.7, .7, FL - .3, FL + 2.5)]
def neon(name, col, S, tris, *places, power=2.6): return glows('Arc' + name, col, power, S, tris, *places)
def fit(t, w, h): f = word(t, h, os.path.join(HERE, 'fonts', FONTS['round'])); return h * min(1, w / f.w)   # a letter size that keeps t within w

# ---------------------------------------------------------------- the room
R = Room(SHOP, IX, IY0, IY1, FL, CH, WIN)
R.casings(dark, t=.12)
def wall(c, L, cut=None):   # a length of dark plaster: skirting, a purple rail, a cove at the top
    plastering(c, L, FL, CH, WALL, WALL2, cut); no = lambda x, z: cut(x, z) if cut else -9
    for z, t, o, col in ((FL + .08, .08, .05, wood(0x221E30, 0x15131E)), (FL + 1.02, .022, .040, purp), (CH - .06, .06, .06, dark)): c.P(lambda x, y, zz, z=z, t=t, o=o: np.maximum(np.maximum(soft([np.abs(y) - o + .012, np.abs(zz - z) - t + .012], .012), np.abs(x) - L / 2), no(x, zz)), col, (-L / 2, L / 2, -o - .01, .03, z - t - .01, z + t + .01), .005)
back = lambda x, y, z, n: y > .055
piece('wall_side', 3.8, 420, *[(g * IX, IY0 + 2.312 * (k + .5), 0, -90 * g) for g in (-1, 1) for k in range(5)], hide=back)(lambda c: wall(c, 2.312))
piece('wall_back', 3.8, 420, *[(-IX + 2.5934 * (k + .5), IY1, 0, 0) for k in range(6)], hide=back)(lambda c: wall(c, 2.5934))
piece('wall_front', 15.6, 1500, (0, IY0, 0, 180), vox=.0017, hide=back)(lambda c: wall(c, 2 * IX, lambda x, z: np.max([np.minimum(np.minimum(-x - a, b + x), np.minimum(z - lo, hi - z)) for a, b, lo, hi in WIN], 0)))
@piece('ceiling', 5.4, 2400, *[(-IX + 5.187 * (i + .5), IY0 + 2.89 + 5.78 * j, CH, 0) for i in range(3) for j in range(2)], vox=.0026, hide=lambda x, y, z, n: n[:, 2] > .3)
def _(c):   # soft tiles in a grid
    a, b = 5.187 / 4, 5.78 / 8; e = lambda x, y: np.minimum(a / 2 - np.abs(((x + 2.5935) / a) % 1 - .5) * a, b / 2 - np.abs(((y + 2.89) / b) % 1 - .5) * b)
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - 2.594, np.abs(y) - 2.89), np.maximum(z - .07, -z - .012 - .022 * (1 - ss(e(x, y), .018, .030)) - .003 * noise(x, y, z * 0, 9))), lambda x, y, z: np.where((e(x, y) < .024)[:, None], rgb(0x9298A6), mix(paint(len(x), 0x4A4A5C), 0x363646, .5 * hash2(np.floor((x + 2.5935) / a), np.floor((y + 2.89) / b)))), (-2.6, 2.6, -2.89, 2.89, -.05, .08), .004)
PAN = [(-IX + 5.187 * i + .648 + 1.29675, IY0 + .7225 * j + .36125, CH - .030, 0) for i in range(3) for j in (2, 7, 11)]   # nine lit panels, each in a tile
@neon('Panel', 0xBFD4FF, 2, 40, *PAN, power=1.3)
def _(c): c.box((0, 0, 0), (1.20, .625, .014), 0, .006)

# the carpet: a night sky of toys, its prints glowing a little
TX, TY = 15.56 / 6, 11.56 / 5; TILES = [(-IX + (i + .5) * TX, IY0 + (j + .5) * TY, FL, 0) for i in range(6) for j in range(5)]
@piece('carpet', 2.8, 120, *TILES, hide=lambda x, y, z, n: n[:, 2] < .7)   # the tiles lap a little
def _(c): c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - TX / 2 - .04, np.abs(y) - TY / 2 - .04), np.abs(z + .02) - .022), lambda x, y, z: mix(mix(paint(len(x), 0x1E1A48), 0x14123A, ss(noise(x, y, z * 0, 5), -.4, .8)), 0x4A3C8A, .45 * ss(noise(x + 9, y, z * 0, 21), .5, 1)), (-TX / 2 - .05, TX / 2 + .05, -TY / 2 - .05, TY / 2 + .05, -.05, .006), .003)
rng = np.random.default_rng(21); SPOT = []
while len(SPOT) < 26:   # where the prints lie on a tile, clear of each other
    q = (rng.uniform(-TX / 2 + .17, TX / 2 - .17), rng.uniform(-TY / 2 + .17, TY / 2 - .17))
    if all(math.hypot(q[0] - a, q[1] - b) > .335 for a, b in SPOT) or rng.random() < .0004: SPOT.append(q)
PRINT = {k: [] for k in range(6)}
for i, q in enumerate(SPOT): PRINT[i % 6].append((*q, rng.uniform(0, tau), i // 6))
def star(c, x, y, a, r): P = [((r if k % 2 == 0 else r * .46) * math.cos(a + k * pi / 5), (r if k % 2 == 0 else r * .46) * math.sin(a + k * pi / 5)) for k in range(10)]; c.flat(P, .010, 0, (x, y, 0), .006)
for k, (n, q) in enumerate((('CarpetYellow', 0xF7CC3A), ('CarpetGreen', 0x4EDC6A), ('CarpetPink', 0xF45AA8), ('CarpetTeal', 0x3FD8E0), ('CarpetOrange', 0xF7873A), ('CarpetPurple', 0xA070F4))):
    @neon(n, q, 1.8, 560, *TILES, power=.55)
    def _(c, k=k):
        for x, y, a, i in PRINT[k]:
            m = (i + k) % 4
            if m == 0: star(c, x, y, a, .115)
            elif m == 1: c.cyl((x, y, 0), .062, .011, 0, .004); c.torus((x, y, .003), .112, .009, 0, flat=.5)                                  # a ringed planet
            elif m == 2: c.line([(x + r * math.cos(a + t), y + r * math.sin(a + t), .003) for t, r in zip(np.linspace(0, 8.4, 15), np.linspace(.015, .115, 15))], .010, 0, n=2)   # a swirl
            else: star(c, x + .05 * math.cos(a), y + .05 * math.sin(a), a, .062); c.line([(x + .02 * math.cos(a), y + .02 * math.sin(a), .003), (x - .15 * math.cos(a), y - .15 * math.sin(a), .003)], .016, 0, .005)   # a comet

# neon round the walls, slogans, strings of lights, the mirror ball
for n, q, z in (('Teal', N_TEAL, FL + 2.3), ('Pink', N_PINK, FL + 3.32)):
    @neon(n, q, 2.8, 90, *[(g * (IX - .06), 1.99 + 2.674 * k, z, 90) for g in (-1, 1) for k in range(4)])
    def _(c): c.rod((-1.38, 0, 0), (1.38, 0, 0), .030, 0)
piece('clips', 11.6, 900, *[(g * (IX - .03), 6.0, z, 90 * -g) for g in (-1, 1) for z in (FL + 2.3, FL + 3.32)])(lambda c: [c.box((x, -.01, -.055), (.09, .07, .11), dark, .015) for x in np.linspace(-5.4, 5.4, 10)])
def slogan(name, glow_, q, t, w, h, at, sub=None):
    s = fit(t, w, h); L = min(w, word(t, s, os.path.join(HERE, 'fonts', FONTS['round'])).w)
    piece(name, max(w, 1.6), 900, at)(lambda c: (c.box((0, -.005, -h * .95), (L + .30, .05, h * 1.9), navy, .05), [c.rod((g * L * .4, .0, 0), (g * L * .4, -.045, 0), .02, chrome) for g in (-1, 1)]))
    neon(glow_, q, max(w, 1.6), 260 + 90 * len(t), at)(lambda c: c.text(t, (0, -.050, 0), s, 0, .028, wall=-.030))
slogan('slogan', 'Blue', N_BLUE, "DON'T GIVE UP, LEVEL UP", 5.4, .30, (-IX + .03, 5.7, FL + 2.82, 90)); slogan('gameon', 'Pink', N_PINK, 'GAME ON', 2.4, .38, (IX - .03, 6.9, FL + 2.82, -90))
STR = [(x, y, CH - .02, 40 * i) for i, (x, y) in enumerate(((-5.6, 2.3), (5.6, 4.4), (-5.6, 9.3), (5.6, 9.4), (0, 7.0), (-1.6, 2.4), (1.6, 2.4)))]
helix = lambda t: (.10 * math.cos(t * 1.6), .10 * math.sin(t * 1.6), -t * .1)
@piece('string', 1.4, 500, *STR)
def _(c): c.line([helix(t) for t in np.linspace(0, 10, 40)], .009, INK, n=2); c.lathe([(0, -.03), (.03, -.03), (.04, 0), (0, 0)], dark, r=.004)
@neon('String', 0xC060FF, 1.4, 700, *STR, power=3.0)
def _(c): [c.ball(helix(t), .027, 0) for t in np.linspace(.4, 10, 17)]
@piece('mirrorball', 1.4, 1900, (0, 5.2, CH - .01, 0))
def _(c):
    c.rod((0, 0, 0), (0, 0, -.36), .008, IRON); c.cyl((0, 0, -.385), .045, .035, chrome, .008); a = lambda x, y: np.arctan2(y, x) / (tau / 20); b = lambda z: np.arcsin(np.clip((z + .60) / .22, -1, 1)) / (pi / 13)
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.60), (.22, .22, .22)) - .005 * np.minimum(ss(.5 - np.abs(a(x, y) % 1 - .5), .04, .16), ss(.5 - np.abs(b(z) % 1 - .5), .04, .16)), lambda x, y, z: pick((0xE4EAEE, 0xB8C6E2, 0xE0B8E0, 0xB0E4E4, 0xF4F4F0), hash2(np.floor(a(x, y)), np.floor(b(z)) + 5)), (-.23, .23, -.23, .23, -.83, -.37), .002)
@piece('dome', 1, 300, (-3.0, 8.8, CH - .02, 0), (3.4, 1.6, CH - .02, 0))
def _(c): c.cyl((0, 0, -.03), .11, .03, white, .01); c.ball((0, 0, -.035), (.085, .085, .065), INK)

# ---------------------------------------------------------------- the cabinets: arcade.gd puts a picture on each one's screen
SIDES = ((0x33343E, 0x212229), (0xD8483A, 0xA02E26), (0x3C70CC, 0x284C94), (0xF0C040, 0xBE8C26), (0x48A85A, 0x2F7A40), (0x8A50C0, 0x5E3090), (0x9C683C, 0x6C4424))
ARTS, BTN = (0xF7CC3A, 0xE8463A, 0x36BCEC, 0xF47AB4, 0x9CE86A, 0xF6F0E4), (0xF0443A, 0x3A84F0, 0xF7C83A, 0x48C868)
MARQ = (0xFFD36A, 0x7FD8FF, 0xFF7AB8, 0x9CFF8A, 0xFFA34A, 0xC79BFF)
PROF = [(-.30, 0), (.40, 0), (.40, 1.86), (-.40, 1.86), (-.40, 1.58), (-.25, 1.53), (-.36, 1.02), (-.54, .97), (-.54, .86), (-.31, .80)]
def cabinet(c, k):
    a, b = SIDES[k]; body = wood(a, b, 6, .45)
    for g in (-1, 1):
        with c.at((g * .355, 0, 0), az=90): c.slab(PROF, .036, body, r=.016)
        c.ball((g * .374, .06, 1.20), (.012, .20, .20), ARTS[(k + (g > 0)) % 6], .004); c.ball((g * .380, .06, 1.20), (.012, .115, .115), ARTS[(k + 3) % 6], .004)
        for z, t in ((.60, .075), (.49, .045)): c.box((g * .374, .05, z), (.016, .66, t), ARTS[(k + 2) % 6], .006)
    c.box((0, .15, .02), (.68, .50, 1.82), 0x1C1B22, .02); c.box((0, -.20, .05), (.68, .20, .77), body, .02); c.box((0, -.10, 1.80), (.70, .58, .065), body, .025); c.box((0, -.25, 1.585), (.68, .28, .25), 0x1C1B22, .015)
    for z in (1.578, 1.815): c.box((0, -.395, z), (.68, .035, .030), chrome, .010)
    with c.at((0, -.299, 1.28), ax=-13.2):   # the screen's hood; the picture lies on y 0
        c.box((0, .018, -.30), (.68, .026, .60), 0x141318, .006)
        for g in (-1, 1): c.box((g * .302, -.010, -.29), (.075, .055, .58), dark, .018)
        for z in (-.285, .213): c.box((0, -.010, z), (.66, .055, .072), dark, .018)
    with c.at((0, -.415, .945), ax=12.6):
        c.box((0, 0, -.03), (.685, .27, .075), dark, .022); c.box((0, 0, .040), (.62, .22, .010), ARTS[(k + 1) % 6], .004); c.cyl((-.17, -.01, .047), .042, .012, INK, .004); c.rod((-.17, -.01, .05), (-.17, -.01, .125), .013, CHROME); c.ball((-.17, -.01, .145), .036, BTN[k % 4])
        for j, (x, y) in enumerate(((.03, -.02), (.12, .01), (.21, .01), (.12, -.075))): c.cyl((x, y, .046), .034, .010, INK, .003); c.cyl((x, y, .050), .026, .020, BTN[(k + j + 1) % 4], .008)
    c.box((0, -.310, .36), (.28, .024, .34), wood(0x8A909A, 0x5E646C, 20, .5), .010); [c.box((x, -.326, .555), (.050, .012, .085), INK, .004) for x in (-.055, .055)]; c.box((0, -.326, .41), (.12, .012, .055), INK, .005); c.box((0, -.305, .02), (.68, .02, .09), INK, .008)
CAB = {k: [] for k in range(7)}; MQ = {k: [] for k in range(6)}
for k, (x, y, a, t, sid) in enumerate(ARC_CABS):
    at = (x, y, FL, a); CAB[k % 7].append(at); MQ[(k * 5 + 1) % 6].append(at)
    piece('title%02d' % k, 1, 40 + 26 * len(t), at)(lambda c, t=t: c.text(t, (0, -.404, 1.712), fit(t, .60, .115), INK, .008, wall=-.402))
for k, p in CAB.items(): piece('cab%d' % k, 2.1, 2300, *p, vox=.0022, hide=lambda x, y, z, n: (y > .38) | (z < .012))(lambda c, k=k: cabinet(c, k))
for k, p in MQ.items(): neon('Marq%d' % k, MARQ[k], 1, 60, *p, power=1.3)(lambda c: c.box((0, -.394, 1.612), (.67, .016, .20), 0, .006))
@neon('Red', N_RED, 1, 40, *[(x, y, FL, a) for x, y, a, *_ in ARC_CABS])
def _(c): [c.box((x, -.332, .575), (.022, .008, .045), 0, .003) for x in (-.055, .055)]
@piece('spine', 3.4, 500, *[(g * 3.0, 4.95, FL, 90) for g in (-1, 1)])
def _(c): c.box((0, 0, 0), (3.0, .05, 1.98), dark, .015); c.box((0, 0, 1.90), (3.02, .12, .09), dark, .03)
for g, n, q in ((-1, 'Purple', N_PURP), (1, 'Teal', N_TEAL)):
    @neon(n, q, 3.4, 90, (g * 3.0, 4.95, FL + 2.02, 90))
    def _(c): c.rod((-1.48, 0, 0), (1.48, 0, 0), .034, 0)
@piece('stool', 1, 800, (-6.55, 4.25, FL, 10), (-6.60, 7.1, FL, 50), (-1.80, 4.95, FL, 0), (1.78, 5.9, FL, 30), (6.55, 7.3, FL, 0))
def _(c): c.lathe([(0, 0), (.19, 0), (.18, .03), (.05, .06), (.032, .10), (.032, .50), (0, .50)], chrome, r=.008); c.torus((0, 0, .20), .13, .012, chrome); [c.rod((0, 0, .20), (.13 * math.cos(a), .13 * math.sin(a), .20), .010, CHROME) for a in (0, tau / 3, 2 * tau / 3)]; c.lathe([(0, .50), (.17, .50), (.19, .54), (.17, .60), (0, .61)], pink, r=.012); c.torus((0, 0, .525), .185, .012, chrome)   # new

# ---------------------------------------------------------------- plushies: seven animals, for the claw and the wall
def eyes(c, y, z, w=.018, r=.0075): [c.ball((g * w, y, z), r, 0x17131A, .001) for g in (-1, 1)]
def plush(c, k):
    A_, B_ = ((0xA8713F, 0x84532A), (0xF4EEE4, 0xD8CCBC), (0xF494BC, 0xD86A9A), (0x84CE82, 0x58A25E), (0xF7CE58, 0xD8A030), (0x78A8EA, 0x4E7EC4), (0xBC88E4, 0x9060BC))[k]; f = wood(A_, B_, 34, .5); pale = 0xFBF3E4 if k != 1 else 0xF4B8C4
    c.ball((0, 0, .046), (.052, .047, .050), f, .008); c.ball((0, -.030, .046), (.034, .022, .036), pale, .004); c.ball((0, -.008, .118), (.047, .043, .042), f, .010)
    for g in (-1, 1): c.ball((g * .030, -.040, .014), (.020, .026, .016), f, .006); c.rod((g * .042, -.005, .070), (g * .058, -.030, .046), .014, f, k=.006)
    if k in (0, 1): [c.ball((g * .034, 0, .152), (.017, .010, .017), f, .004) for g in (-1, 1)]; [c.ball((g * .034, -.008, .152), (.009, .005, .009), pale, .002) for g in (-1, 1)]; c.ball((0, -.045, .108), (.020, .015, .015), pale, .004); c.ball((0, -.060, .114), (.008, .006, .006), 0x2A1A18, .002)     # bears
    elif k == 2: [c.ball((g * .020, .002, .182), (.012, .009, .036), f, .005) for g in (-1, 1)]; [c.ball((g * .020, -.006, .182), (.006, .004, .024), 0xFBD8E4, .002) for g in (-1, 1)]; c.ball((0, -.050, .110), (.006, .005, .005), 0xC84A7A, .002)                                                   # a rabbit
    elif k == 3: [c.ball((g * .024, -.012, .156), .018, f, .004) for g in (-1, 1)]; [c.ball((g * .024, -.026, .158), .010, 0xFBF8F0, .002) for g in (-1, 1)]; [c.ball((g * .024, -.035, .159), .005, INK, .001) for g in (-1, 1)]; c.line([(-.024, -.046, .108), (0, -.052, .101), (.024, -.046, .108)], .004, 0x2E5E36)   # a frog
    elif k == 4: c.ball((0, -.054, .110), (.020, .020, .008), 0xF08A34, .003); c.ball((0, .046, .070), (.014, .022, .020), f, .008); [c.ball((g * .055, .004, .060), (.010, .030, .026), f, .005) for g in (-1, 1)]                                                                                            # a duck
    elif k == 5: [c.ball((g * .056, .004, .120), (.028, .010, .034), f, .005) for g in (-1, 1)]; [c.ball((g * .056, -.005, .120), (.018, .005, .023), 0xF4B8D0, .003) for g in (-1, 1)]; c.line([(0, -.045, .108), (0, -.070, .095), (0, -.074, .068), (0, -.086, .060)], .012, f, .009, k=.005)          # an elephant
    else: [c.slab([(g * .012, .148), (g * .044, .140), (g * .036, .180)], .014, f, (0, 0, 0), .005, .004) for g in (-1, 1)]; [c.rod((g * .014, -.050, .108), (g * .046, -.044, .108 + .008 * j), .0022, 0x4A2E66, k=.001) for g in (-1, 1) for j in (-1, 1)]; c.ball((0, -.052, .112), (.006, .005, .005), PINK, .002)   # a cat
    if k != 3: eyes(c, -.045, .126)
    c.torus((0, -.004, .082), .036, .007, (0xD8483A, 0x3A84F0, 0xF7F0E0, 0xF7C83A, 0x3A84F0, 0xF7C83A, 0x48C868)[k], flat=1.2)
def in_claw(lx, ly, lz, a): t = math.radians(ARC_CLAW[2]); return (ARC_CLAW[0] + lx * math.cos(t) - ly * math.sin(t), ARC_CLAW[1] + lx * math.sin(t) + ly * math.cos(t), FL + lz, ARC_CLAW[2] + a)
TOY = {k: [] for k in range(7)}
for i, (lx, ly, lz) in enumerate(ARC_PLUSH): TOY[(i * 3) % 7].append((*in_claw(lx, ly, lz, (i * 47) % 70 - 35), 1.5))
for row, z in enumerate((FL + 1.18, FL + 1.88, FL + 2.58)):
    for i, x in enumerate(np.arange(-5.0, 5.05, .62 if row < 2 else .78)): TOY[(i * 3 + row) % 7].append((x, IY1 - .22, z, (i * 31) % 24 - 12, 2.6 if row == 2 else 2.0))
for k, p in TOY.items(): piece('plush%d' % k, .5, 520, *p, vox=.0032)(lambda c, k=k: plush(c, k))

# ---------------------------------------------------------------- the claw machine
CLAW = (ARC_CLAW[0], ARC_CLAW[1], FL, ARC_CLAW[2])
@piece('claw', 2.6, 5200, CLAW, vox=.0026, hide=lambda x, y, z, n: (y > .44) | (z < .012))
def _(c):
    y = wood(0xF7C832, 0xD09A1C, 6, .45); blue = wood(0x68AAE4, 0x4480BC, 6, .45); grey = wood(0x9CA2AC, 0x6E747E, 14, .4)
    c.box((0, 0, 0), (1.0, .90, .95), y, .035); c.box((0, -.455, .02), (.98, .03, .12), INK, .01); c.box((0, 0, .945), (.94, .84, .012), 0x5A468C, .004)
    with c.at((0, -.50, .935), ax=11.5): c.box((0, 0, -.04), (.98, .23, .09), blue, .03); c.lathe([(0, .05), (.060, .05), (.035, .075), (0, .08)], INK, (.25, 0, 0), .004); c.rod((.25, 0, .07), (.25, 0, .15), .015, CHROME); c.ball((.25, 0, .175), .044, 0xF0443A); c.cyl((-.20, 0, .047), .060, .012, INK, .004); c.cyl((-.20, 0, .053), .047, .032, 0xF0443A, .012); [c.ball((x, -.06, .050), (.014, .014, .008), 0xF7F0E0, .002) for x in (-.02, .04, .10)]
    c.box((.12, -.458, .36), (.44, .028, .38), grey, .015); [c.box((x, -.476, .57), (.06, .012, .11), INK, .005) for x in (.03, .20)]
    c.box((-.29, -.456, .14), (.36, .034, .33), grey, .02); c.box((-.29, -.472, .175), (.27, .016, .25), 0x141218, .012); c.text('PRIZE', (-.29, -.475, .505), .050, 0xD8382E, .008)
    for g in (-1, 1): [c.box((g * .475, q, .94), (.060, .060, 1.10), y, .022) for q in (-.425, .425)]; c.box((0, g * .38, 1.94), (.92, .035, .035), grey, .010)
    c.box((0, 0, 2.00), (1.04, .94, .21), y, .035); c.box((0, 0, 1.985), (.94, .84, .03), INK, .006); c.text('PLUSH GRAB', (0, -.490, 2.105), fit('PLUSH GRAB', .84, .105), 0xD8322A, .012); c.box((0, 0, 2.20), (.90, .80, .05), y, .02); c.ball((0, 0, 2.27), (.12, .12, .09), 0xF0443A, .01)
@neon('ClawLit', 0xFFF0A0, 1.4, 60, CLAW, power=1.4)
def _(c): c.box((0, -.476, 2.018), (.94, .016, .17), 0, .006)
@neon('Red', N_RED, 1, 60, CLAW)
def _(c): [c.box((x, -.484, .585), (.022, .008, .075), 0, .003) for x in (.03, .20)]
@neon('Bulb', 0xFFE6B0, 1.4, 420, CLAW, power=2.2)
def _(c): [c.ball((g * .475, -.460, 1.06 + .115 * k), .016, 0) for g in (-1, 1) for k in range(8)]

# ---------------------------------------------------------------- tables, the token machine, the popcorn cart
@piece('table', 2.2, 3800, *[(x, 1.45, FL, 0) for x in (-4.4, 4.4)])
def _(c):
    c.box((0, 0, .71), (1.52, .74, .05), wood(0x7E9CD8, 0x5C78B4, 6, .4), .024); c.box((0, 0, .722), (1.545, .765, .024), chrome, .010); c.box((0, 0, .66), (1.2, .08, .05), dark, .015); c.rod((0, 0, .02), (0, 0, .70), .045, dark); c.cyl((0, 0, 0), .24, .03, dark, .012)
    for g in (-1, 1):
        c.box((g * .45, 0, .21), (.055, 1.30, .055), dark, .02); c.box((0, 0, .21), (.95, .055, .055), dark, .02)
        for s in (-1, 1): c.rod((g * .45, s * .64, 0), (g * .45, s * .64, .44), .030, dark); c.cyl((g * .45, s * .64, 0), .085, .025, dark, .010); c.lathe([(0, .43), (.19, .43), (.21, .465), (.19, .505), (0, .505)], wood(0x3C62B8, 0x284688, 7, .4), (g * .45, s * .66, 0), .012); c.P(lambda x, y, z, g=g, s=s: soft([np.abs(x - g * .45) - .15, np.abs(y - s * .87 + .5 * (x - g * .45) ** 2 * s) - .010, np.abs(z - .67) - .11], .025), wood(0x3C62B8, 0x284688, 7, .4), (g * .45 - .19, g * .45 + .19, min(s * .80, s * .92), max(s * .80, s * .92), .52, .82), .008); [c.rod((g * .45 + q, s * .80, .47), (g * .45 + q, s * .865, .60), .012, chrome) for q in (-.08, .08)]
@piece('snacks', 1.6, 2800, (4.05, 1.45, FL + .76, 10), (-4.75, 1.50, FL + .76, 130))
def _(c):
    c.box((0, 0, 0), (.42, .30, .018), wood(0xD8483A, 0xA02E26), .008); c.cyl((.13, .05, .016), .038, .125, wood(0xE0403A, 0xB02A26), .010); c.cyl((.13, .05, .139), .030, .006, CHROME, .002); c.box((.13, .013, .055), (.05, .006, .035), CREAM, .002)
    c.P(lambda x, y, z: soft([np.abs(x + .09) - .055 - .02 * (z / .13), np.abs(y - .02) - .035 - .012 * (z / .13), np.abs(z - .075) - .06], .006), stripes(0xF0443A, 0xFBF5E8, .034, 0), (-.19, .01, -.05, .09, .01, .145), .003); rng = np.random.default_rng(3); [c.ball((-.09 + rng.uniform(-.065, .065), .02 + rng.uniform(-.04, .04), .148 + rng.uniform(0, .03)), rng.uniform(.013, .019), (0xFFF6DC, 0xF7DC90)[i % 2], .004) for i in range(20)]; [c.ball((x, y, .024), .013, 0xFFF6DC, .003) for x, y in ((.02, -.08), (-.02, -.10), (.08, -.09))]
@piece('tokens', 2, 3000, (-IX + .30, 1.1, FL, 90))
def _(c):
    c.box((0, 0, 0), (.62, .50, 1.65), navy, .04); c.box((0, 0, 0), (.66, .54, .10), dark, .02); c.box((0, -.02, 1.60), (.68, .56, .09), purp, .035); c.box((0, -.252, .62), (.46, .02, .60), wood(0x4A58A8, 0x333E80), .015); c.box((-.10, -.268, 1.06), (.22, .024, .085), INK, .010); c.box((-.10, -.279, 1.095), (.17, .010, .014), N_GREEN, .003); c.box((.14, -.268, 1.02), (.08, .024, .13), chrome, .010); c.box((.14, -.279, 1.06), (.012, .008, .055), INK, .002)
    c.box((0, -.30, .66), (.28, .12, .035), chrome, .012); [c.box((g * .13, -.30, .66), (.025, .12, .11), chrome, .008) for g in (-1, 1)]; c.box((0, -.355, .66), (.28, .020, .075), chrome, .008); c.box((0, -.262, .71), (.20, .016, .10), INK, .010); [c.cyl((x, -.30 + y, .695 + .010 * k), .022, .009, 0xE8B83A, .002) for k, (x, y) in enumerate(((-.06, 0), (.03, .02), (.0, -.02), (-.03, .01)))]; c.text('TOKENS', (0, -.268, 1.42), fit('TOKENS', .47, .105), INK, .014)
@neon('Yellow', N_YEL, 1.4, 60, (-IX + .30, 1.1, FL, 90), power=1.6)
def _(c): c.box((0, -.254, 1.28), (.54, .022, .28), 0, .010)
@piece('popcorn', 2.6, 4600, (IX - .42, 1.42, FL, -90))
def _(c):   # new: a popcorn cart
    r = wood(0xE0403A, 0xAA2822, 6, .4); c.box((0, 0, .22), (.78, .52, .62), r, .03); c.box((0, 0, .82), (.86, .60, .05), CREAM, .018); c.text('POPCORN', (0, -.262, .56), .125, 0xF7CC3A, .014); c.box((0, -.262, .34), (.60, .012, .05), 0xF7CC3A, .006)
    for g in (-1, 1): c.torus((g * .41, .04, .22), .19, .020, INK, axis=0); [c.rod((g * .41, .04, .22), (g * .41, .04 + .18 * math.cos(a), .22 + .18 * math.sin(a)), .010, 0xF7CC3A) for a in np.arange(0, tau, tau / 8)]; c.ball((g * .415, .04, .22), .035, 0xF7CC3A); [c.rod((g * .36, y, .86), (g * .36, y, 1.46), .017, BRASS) for y in (-.23, .23)]
    c.box((-.30, -.20, 0), (.05, .05, .24), dark, .012); c.box((.30, -.20, 0), (.05, .05, .24), dark, .012); c.box((0, 0, 1.45), (.84, .58, .06), r, .022); c.P(lambda x, y, z: smax(np.maximum(np.abs(x) - .46 + (z - 1.50) * .9, np.abs(y) - .33 + (z - 1.50) * .9), np.maximum(1.50 - z, z - 1.70), .02), stripes(0xF0443A, 0xFBF5E8, .153, 0), (-.47, .47, -.34, .34, 1.49, 1.71), .006); c.ball((0, 0, 1.74), .05, 0xF7CC3A)
    c.cyl((0, .02, 1.17), .11, .13, chrome, .02); c.rod((0, .02, 1.29), (0, .02, 1.46), .012, CHROME); rng = np.random.default_rng(5); c.ball((0, .0, .87), (.33, .20, .14), 0xF7E2A8, .02)
    for i in range(110): x, y = rng.uniform(-.33, .33), rng.uniform(-.20, .20); c.ball((x, y, .88 + .15 * max(0, 1 - (x / .36) ** 2 - (y / .25) ** 2) + rng.uniform(-.01, .015)), rng.uniform(.020, .028), (0xFFF6DC, 0xF7DC90, 0xFFFBEC)[i % 3], .005)
@piece('trash', 1.4, 1300, (-2.0, .72, FL, 0), (6.95, 9.0, FL, 40))
def _(c): c.lathe([(0, 0), (.19, 0), (.22, .62), (0, .62)], lambda x, y, z: mix(purp(x, y, z), 0x3C2468, .7 * ss(np.sin(np.arctan2(y, x) * 14), .1, .5)), r=.010); c.lathe([(0, .62), (.23, .62), (.22, .70), (.13, .80), (0, .82)], pink, r=.012); c.box((0, -.175, .665), (.20, .10, .07), INK, .02)   # new
@piece('mat', 2, 500, (0, 1.05, FL, 0), hide=lambda x, y, z, n: n[:, 2] < .1)
def _(c): c.box((0, 0, -.004), (1.7, 1.0, .026), wood(0x3A3450, 0x262238, 20, .5), .012); c.text('PLAYER 1', (0, .12, .022), .20, N_TEAL, .005, up=True); c.text('ENTER', (0, -.20, .022), .15, PINK, .005, up=True)   # new

# ---------------------------------------------------------------- the prize counter
CY0, CY1, CX = 9.55, 10.15, 3.4; CM = (CY0 + CY1) / 2; TOP = FL + 1.025
@piece('case', 7, 3800, (0, CM, FL, 0), vox=.0026)
def _(c):
    c.box((0, 0, 0), (6.84, .64, .35), navy, .03); c.box((0, 0, 0), (6.90, .70, .09), dark, .025); [c.box((-3.4 + 6.8 * (k + .5) / 8, -.325, .125), (.70, .03, .17), purp, .02) for k in range(8)]; c.box((0, 0, .345), (6.76, .56, .018), 0xE8E0F0, .005)
    for x in (-3.4, -1.7, 0, 1.7, 3.4): [c.box((x, y, .34), (.040, .040, .68), chrome, .012) for y in (-.30, .30)]
    for y in (-.30, .30): c.box((0, y, .995), (6.86, .046, .040), chrome, .014); c.box((0, y, .335), (6.86, .046, .035), chrome, .012)
    [c.box((x, 0, .995), (.046, .62, .040), chrome, .014) for x in (-3.4, 3.4)]
SMALL = {k: [] for k in range(10)}; rng = np.random.default_rng(4)
for i, x in enumerate(np.arange(-CX + .25, CX - .1, .3)):
    for lvl, z in enumerate((FL + .364, FL + .672)): SMALL[(i * 3 + lvl) % 5 + 5 * ((i + lvl) % 2)].append((x, CM + rng.uniform(-.10, .10), z, rng.uniform(-25, 25)))
TCOL = (0xF0443A, 0x3A84F0, 0xF7C83A, 0x48C868, 0xF47AB4, 0xBC7AE8, 0xF7873A)
def small(c, k):
    t, a, b = k % 5, TCOL[(k * 2 + k // 5) % 7], TCOL[(k * 2 + 3) % 7]
    if t == 0: c.ball((0, 0, .055), .055, lambda x, y, z: np.where((np.abs(z - .055 + .3 * x) < .016)[:, None], rgb(CREAM), paint(len(x), a)))
    elif t == 1: c.box((0, 0, 0), (.16, .055, .115), wood(a, mixhex(a, .8)), .008); c.box((0, -.029, .03), (.12, .006, .05), CREAM, .003); [c.ball((x, -.033, .055), (.013, .005, .013), b, .002) for x in (-.035, 0, .035)]
    elif t == 2: c.box((0, 0, 0), (.09, .08, .045), INK, .010); c.torus((0, 0, .075), .034, .009, 0xF7CC3A, axis=1); c.ball((0, 0, .120), (.020, .015, .017), a, .003)
    elif t == 3: c.box((0, 0, .018), (.17, .085, .045), a, .018); c.box((-.01, 0, .055), (.095, .075, .040), b, .016); [c.torus((x, y, .022), .015, .009, INK, axis=1) for x in (-.05, .05) for y in (-.042, .042)]; c.box((-.01, -.036, .062), (.07, .008, .022), 0xBFE4F4, .003)
    else: [c.P(lambda x, y, z, g=g: soft([np.hypot(x, z - .05) - .038, np.abs(y - g * .016) - .003], .010), a, (-.052, .052, g * .016 - .015, g * .016 + .015, 0, .10), .002) for g in (-1, 1)]; c.ball((0, -.028, .05), (.020, .006, .020), b, .002); c.line([(0, 0, .09), (.03, -.01, .115), (.055, 0, .06), (.07, -.01, .006)], .004, CREAM)
for k, p in SMALL.items(): piece('small%d' % k, .6, 260, *p)(lambda c, k=k: small(c, k))
@piece('eater', 1.4, 1700, (-2.4, CM, TOP, 0), vox=.0022)
def _(c): c.box((0, 0, 0), (.40, .34, .34), navy, .035); c.box((0, -.17, .19), (.27, .024, .055), INK, .012); c.box((0, -.17, .265), (.23, .022, .062), INK, .008); c.text('FEED ME', (0, -.172, .11), .050, 0xF7CC3A, .008); [c.box((0, -.20 - .055 * k, .185 - .030 * k * k), (.11, .062, .012), 0xF7943A, .004) for k in range(3)]; [c.ball((g * .10, -.12, .345), .040, CREAM, .006) for g in (-1, 1)]; [c.ball((g * .10, -.155, .352), .017, INK, .002) for g in (-1, 1)]
@neon('Red', N_RED, .5, 260, (-2.4, CM, TOP, 0))
def _(c): c.text('0850', (0, -.182, .296), .038, 0, .006, wall=-.181)
piece('register', 1.7, 2200, (2.2, CM + .02, TOP, 0, .82))(made(DINER, 'register'))
@piece('tickets', 1.2, 1100, (1.25, CM, TOP, 0))
def _(c):
    for k in range(4): c.lathe([(.03, 0), (.085, 0), (.085, .055), (.03, .055)], lambda x, y, z: mix(paint(len(x), 0xF7943A), 0xC0661E, .5 * ss(np.sin(np.hypot(x, y) * 500), 0, 1)), (.010 * math.sin(k * 2), .010 * math.cos(k * 2), .062 * k), .004)
    c.line([(.085, 0, .03), (.15, -.06, .008), (.20, -.16, .008), (.26, -.20, .008)], .012, 0xF7943A, n=5)
@piece('trophy', 1.2, 1500, (.35, CM + .02, TOP, 0))
def _(c): g_ = wood(0xF7CC4A, 0xBE8C26, 14, .5); c.box((0, 0, 0), (.20, .18, .07), INK, .012); c.box((0, -.092, .018), (.13, .008, .035), g_, .003); c.lathe([(0, .07), (.055, .07), (.022, .11), (.022, .15), (.065, .20), (.095, .32), (.085, .32), (.055, .21), (0, .19)], g_, r=.006); [c.torus((g * .098, 0, .265), .036, .010, g_, axis=1) for g in (-1, 1)]; star3 = [((.045 if k % 2 == 0 else .021) * math.sin(k * pi / 5), (.045 if k % 2 == 0 else .021) * math.cos(k * pi / 5)) for k in range(10)]; c.slab(star3, .014, 0xF0443A, (0, -.090, .265), .003)   # new: the high scorer's cup
@piece('prizewall', 11.2, 3600, (0, IY1 - .02, FL, 0), vox=.0026, hide=lambda x, y, z, n: y > -.002)
def _(c):
    c.P(lambda x, y, z: soft([np.abs(x) - 5.47, np.abs(y + .02) - .010, np.abs(z - 1.98) - 1.12], .02), lambda x, y, z: mix(purp(x, y, z), 0x2E1A56, .85 * (np.hypot((x / .10) % 1 - .5, (z / .10) % 1 - .5) < .14)), (-5.5, 5.5, -.06, .02, .84, 3.12), .004); [c.box((0, -.03, z), (11.06, .07, .07), pink, .025) for z in (.80, 3.08)]; [c.box((g * 5.50, -.03, .80), (.07, .07, 2.35), pink, .025) for g in (-1, 1)]
@piece('prizeshelf', 11, 1300, *[(0, IY1 - .20, FL + z, 0) for z in (1.15, 1.85, 2.55)], vox=.0026)
def _(c): c.box((0, 0, -.01), (10.8, .34, .038), white, .014); c.box((0, -.17, -.022), (10.84, .03, .062), white, .014); [c.box((x, .06, -.12), (.035, .22, .12), white, .012) for x in np.linspace(-5.2, 5.2, 7)]
for k, x in enumerate((-5.2, 5.2)):
    @piece('giftbox%d' % k, 1.3, 1500, (x, IY1 - .32, FL, 8 - 16 * k))
    def _(c, k=k): q, q2 = ((0xF0443A, 0xF7CC3A), (0x3A84F0, 0xFBF5E8))[k]; c.box((0, 0, 0), (.50, .40, .56), wood(q, mixhex(q, .75), 9, .35), .02); c.box((0, 0, .54), (.54, .44, .11), wood(q, mixhex(q, .75), 9, .35), .02); c.box((0, 0, 0), (.08, .412, .558), q2, .005); c.box((0, 0, .54), (.08, .452, .114), q2, .005); c.box((0, 0, .54), (.552, .08, .114), q2, .005); [c.ball((g * .085, 0, .70), (.09, .04, .05), q2, .012) for g in (-1, 1)]; c.ball((0, 0, .685), .035, q2)
slogan('prizes', 'Pink', N_PINK, 'PRIZES', 2.6, .28, (0, IY1 - .02, FL + 3.29, 0))
@piece('redeem', 3.6, 1100, (0, CY0 - .55, CH - .38, 0))
def _(c): c.box((0, 0, -.21), (3.5, .06, .42), navy, .04); [c.box((0, -.02, z), (3.54, .05, .035), pink, .014) for z in (-.225, .19)]; [c.rod((g * 1.5, 0, .18), (g * 1.5, 0, .37), .008, IRON) for g in (-1, 1)]
@neon('Yellow', N_YEL, 3.6, 1500, (0, CY0 - .55, CH - .38, 0), power=1.6)
def _(c): c.text('TICKET REDEMPTION', (0, -.034, 0), fit('TICKET REDEMPTION', 3.1, .2), 0, .024, wall=-.030)
@piece('gumball', 1.8, 2300, (5.95, 10.95, FL, 0), (6.55, 10.95, FL, 0))
def _(c):
    r = wood(0xE0403A, 0xAA2822, 7, .4); c.lathe([(0, 0), (.15, 0), (.14, .035), (.05, .07), (.035, .12), (.035, .72), (.06, .78), (.14, .82), (.15, .98), (.12, 1.0), (0, 1.0)], r, r=.010); c.box((0, -.145, .85), (.10, .035, .11), chrome, .012); c.box((0, -.17, .90), (.055, .02, .016), CHROME, .005); c.lathe([(0, 1.28), (.075, 1.28), (.09, 1.30), (.05, 1.36), (0, 1.37)], r, r=.008); c.ball((0, 0, 1.385), .022, CHROME); rng = np.random.default_rng(8)
    for i in range(80): a, h, q = i * 2.4, rng.uniform(1.03, 1.18), 0; m = .125 * math.sqrt(max(0, 1 - ((h - 1.13) / .16) ** 2)); q = m * math.sqrt(rng.uniform(.1, 1)); c.ball((q * math.cos(a), q * math.sin(a), h), .024, TCOL[i % 7], .002)

def glass():
    x, y, t = ARC_CLAW; a, b, h, z = 1.0, .90, 1.03, FL + .955   # the claw's case, turned to face the room (its x along the wall)
    G = [(x - b / 2 + .015, y, z, .010, a - .06, h), (x + b / 2 - .015, y, z, .010, a - .06, h), (x, y - a / 2 + .015, z, b - .06, .010, h), (x, y + a / 2 - .015, z, b - .06, .010, h)]
    c1, c2 = in_claw(-.30, -.28, .96, 0), in_claw(-.16, -.36, .96, 0); G += [(c1[0], c1[1], c1[2], .012, .28, .24), (c2[0], c2[1], c2[2], .17, .012, .24)]
    G += [*panes(0, CM, FL + .36, 6.80, .60, .665), (0, CM + .285, FL + .36, 6.74, .006, .64), (0, CM, FL + .66, 6.72, .54, .010), (IX - .42, 1.42, FL + .88, .46, .72, .56)]
    out = [boxes('case', G)]
    for x in (5.95, 6.55): bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=.165, location=(x, 10.95, FL + 1.14)); o = bpy.context.object; bpy.ops.object.transform_apply(location=True); [setattr(p, 'use_smooth', True) for p in o.data.polygons]; out.append(o)
    return out
def solids():
    turned = lambda x, y, w, d, a: (d, w) if round(a / 90) % 2 else (w, d)
    B = [R.floor()] + [(x + (-.07 if a > 0 else .07) * -1, y, FL, .92, .74, 1.88) for x, y, a, *_ in ARC_CABS] + [(ARC_CLAW[0], ARC_CLAW[1], FL, 1.0, 1.0, 2.2), (0, CM, FL, 6.84, .64, 1.03), (-2.4, CM, TOP, .40, .34, .34), (2.2, CM, TOP, .40, .38, .4), (0, IY1 - .20, FL + 1.0, 10.9, .36, 1.9)]
    B += [(x, 1.45, FL, 1.5, .74, .76) for x in (-4.4, 4.4)] + [(x + g * .45, 1.45 + s * .70, FL, .40, .42, .50) for x in (-4.4, 4.4) for g in (-1, 1) for s in (-1, 1)] + [(x + g * .45, 1.45 + s * .88, FL + .5, .36, .08, .30) for x in (-4.4, 4.4) for g in (-1, 1) for s in (-1, 1)]
    B += [(-IX + .30, 1.1, FL, .56, .66, 1.68), (IX - .42, 1.42, FL, .60, .86, 1.75), (-2.0, .72, FL, .42, .42, .8), (6.95, 9.0, FL, .42, .42, .8), *[(x, IY1 - .32, FL, .52, .42, .7) for x in (-5.2, 5.2)], *[(x, 10.95, FL, .30, .30, 1.4) for x in (5.95, 6.55)], *[(x, y, FL, .34, .34, .6) for x, y in ((-6.55, 4.25), (-6.60, 7.1), (-1.80, 4.95), (1.78, 5.9), (6.55, 7.3))]]
    return boxes('ArcadeInside-colonly', B)
VIEWS = {'in': ((.2, .7, 2.1), (0, 10, 1.6)), 'left': ((-4.6, 1.4, 2.1), (-7.2, 6.5, 1.4)), 'cab': ((-5.9, 4.6, 1.9), (-7.3, 5.2, 1.4)), 'island': ((.2, 3.0, 2.0), (-2.6, 5.2, 1.2)), 'right': ((3.9, 7.6, 2.1), (7.6, 3.6, 1.3)), 'claw': ((5.6, 3.0, 1.9), (7.3, 3.2, 1.6)), 'counter': ((.6, 7.6, 2.1), (.1, 10.4, 1.8)), 'prizes': ((-2.4, 9.0, 1.9), (-3.4, 11.7, 2.0)), 'case': ((-1.0, 8.9, 1.75), (-1.9, 9.9, 1.0)),
    'tables': ((2.6, 3.1, 2.2), (4.8, 1.2, 1.0)), 'tokens': ((-6.0, 2.4, 2.0), (-7.6, 1.0, 1.4)), 'ceiling': ((-2, 2, 1.9), (.4, 6, 3.9)), 'carpet': ((-.6, 1.6, 1.9), (.1, 3.4, .3)), 'gum': ((5.0, 9.6, 1.9), (6.4, 11.2, 1.3))}
if __name__ == '__main__': SHOP.build('clay_arcade_in', glass, solids, views=VIEWS)
