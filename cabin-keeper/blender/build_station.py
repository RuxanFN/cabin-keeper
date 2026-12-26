"""
Maplewood Falls Station in clay, where the railway ends (the intro cutscene, godot/scripts/arrival.gd): a stone platform, the depot with its canopy
and clock, the track to its buffer stop, the tunnel in the hill the train comes out of, and a water tower.
Blender's axes, the station's own space: the depot's front wall at y 0 looks over the platform at the track (-Y), x runs along the line with the tunnel
at +x. Heights are the town's (ground .12, platform DECK). station.gd sets it down in town and knows the same numbers.
    blender -b --factory-startup --python blender/build_station.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

GROUND, DECK, EDGE, TRACK, RAIL = .12, .80, -4.5, -5.9, .50     # platform top, its edge, the track's middle, the rails' top
X0, X1, MOUTH, BUFFER = -19.0, 11.0, 24.0, -30.0               # the platform's ends (steps at X0), the tunnel's face, the buffer stop
W2, D, EAVE, PITCH = 5.0, 6.0, 4.35, 33                        # the depot: half width, depth, wall height, roof
TP = math.tan(math.radians(PITCH)); RIDGE = EAVE + D / 2 * TP
SHOP = Shop('Station'); piece, glows = SHOP.piece, SHOP.glows
RD, RD2, TR, GR, GR2 = 0xA8473A, 0x86342B, 0xEADFC6, 0x2F5B49, 0x1F4033
tr, gr = wood(TR, mixhex(TR, .82), 6, .4), wood(GR, GR2, 6, .4); st = stony(STONES[2], STONES[0], 5, .4)
DOOR, WIN = (-.75, .75, DECK, 3.10), [(-3.85, -2.05, 1.60, 3.02), (2.05, 3.85, 1.60, 3.02)]
SIDE = [(g, a, b, 1.60, 3.02) for g in (-1, 1) for a, b in ((.75, 2.05), (3.95, 5.25))]
WALL = Walls(W2, D, [DOOR, *WIN], SIDE)
gable = lambda x, y: np.where(np.abs(x) > W2 - .1, EAVE + (D / 2 - np.abs(y - D / 2)) * TP - .02, EAVE)

# ---------------------------------------------------------------- the platform
SPAN = 3.0; DECKS = [(X0 + SPAN * (k + .5), 0, 0, 0) for k in range(round((X1 - X0) / SPAN))]
@piece('deck', 5, 5200, *DECKS, vox=.0028, hide=lambda x, y, z, n: (z < .02) | (np.abs(n[:, 0]) > .9) | (y > -.02))
def _(c):
    def flag_(x, y):   # flagstones in courses along the platform; coping stones at the edge
        cope = y < EDGE + .55; w = np.where(cope, 1.0, .75); r = np.floor((y - EDGE - .55) / .66); u = x / w + np.where(cope, 0, .5 * (r % 2))
        e = np.minimum((.5 - np.abs(u % 1 - .5)) * w, np.where(cope, np.minimum(y - EDGE + .1, EDGE + .55 - y), (.5 - np.abs(((y - EDGE - .55) / .66) % 1 - .5)) * .66)); return e, hash2(np.floor(u) % (SPAN / .75), r + 9)
    def wall_(x, z): r = np.floor(z / .23); u = x / .5 + .5 * (r % 2); return np.minimum((.5 - np.abs(u % 1 - .5)) * .5, (.5 - np.abs((z / .23) % 1 - .5)) * .23), hash2(np.floor(u) % 6, r)
    def d(x, y, z):
        e, h = flag_(x, y); f, _h = wall_(x, z); return smax(z - DECK + .014 * (1 - ss(e, .004, .028)) + .008 * h, np.maximum(np.maximum(EDGE - y + .10 * (z < DECK - .16) + .02 * (1 - ss(f, .004, .024)), y), np.abs(x) - SPAN / 2), .02)
    def col(x, y, z):
        e, h = flag_(x, y); f, g = wall_(x, z); top = mix(pick((0xA39C93, 0x958F88, 0xB0A79B, 0x8C8780), h), MORTAR, .8 * (1 - ss(e, .004, .024)))
        top = np.where(((y > EDGE + .60) & (y < EDGE + .72))[:, None], rgb(0xE7C265), top); return np.where((z > DECK - .10)[:, None], top, mix(pick(STONES, g), MORTAR, 1 - ss(f, .004, .022)))
    c.P(d, of(col, 'stone'), (-SPAN / 2, SPAN / 2, EDGE - .02, 0, -.2, DECK + .02), .004)
@piece('decksnow', 5, 700, *[(x, 0, 0, 0) for x, *_ in DECKS if abs(x) > 8.5], vox=.0028, hide=lambda x, y, z, n: z < DECK - .02)
def _(c):   # swept to the back of the platform, where the canopy does not reach
    c.P(lambda x, y, z: smax(z - DECK - .13 - .06 * np.sin(x * tau / SPAN + 1) * ss(y, -1.4, -.2) - .015 * noise(x, y, z * 0, 5), np.maximum(-y - 1.05 - .22 * np.sin(x * tau / SPAN * 2) - .10 * np.sin(x * tau / SPAN * 5 + 2), y), .16), snowy, (-SPAN / 2, SPAN / 2, -1.6, 0, DECK - .05, DECK + .24), .02)
@piece('steps', 5, 2600, (X0, 0, 0, 0), vox=.0028)
def _(c):
    for k in range(3): c.box((-.20 - .36 * k, EDGE / 2, -.1), (.42, -EDGE - .5, DECK - .17 * (k + 1) + .1), st, .035, .01, .006)
    for y in (EDGE + .14, -.14): c.box((-.60, y, -.1), (1.25, .30, .62), st, .04); snowcap(c, -1.18, -.02, y - .13, y + .13, .51, .10, .05, .015, 6)
    c.ball((-1.05, EDGE + .75, .29), (.17, .26, .06), snowy, .03); c.ball((-1.05, -.75, .29), (.17, .30, .06), snowy, .03)
@piece('deckend', 5, 900, (X1, 0, 0, 0), vox=.0028)
def _(c): bricks(c, (.12, EDGE / 2, -.1), (.24, -EDGE, DECK + .02), STONES, MORTAR, .5, .23); c.box((.12, EDGE / 2, DECK - .10), (.30, -EDGE + .04, .11), st, .03); snowcap(c, -.02, .26, EDGE + .1, -.1, DECK + .0, .12, .06, .02, 4)

# ---------------------------------------------------------------- the depot
@piece('siding', 10, 11000, (0, 0, 0, 0), vox=.0024, hide=WALL.hidden(EAVE - .1))
def _(c): WALL.boards(c, RD, RD2, 0xC2604C, 1.45, gable, RIDGE); [c.P(lambda x, y, z, g=g: smax(np.abs(x - g * (W2 - .07)) - .05, np.maximum(EAVE - .05 - z, z - EAVE - (D / 2 - np.abs(y - D / 2)) * TP + .03), .01), RD2, (min(g * (W2 - .13), g * W2), max(g * (W2 - .13), g * W2), 0, D, EAVE - .06, RIDGE), .004) for g in (-1, 1)]
@piece('footing', 9, 6400, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: WALL.off(x, y) < -.015)
def _(c): WALL.footing(c, 1.46, -.1)
L_ = (D / 2 + .55) / math.cos(math.radians(PITCH))
@piece('roof', 11, 4600, *[(0, D / 2 - g * (D / 2 + .55) / 2, EAVE + (D / 2 - .55) / 2 * TP + .10, 0 if g > 0 else 180) for g in (1, -1)], vox=.0025)
def _(c):
    with c.at((0, 0, 0), ax=PITCH): slope(c, W2 + .5, L_, .40, SHINGLE)
@piece('ridge', 10, 1000, (0, 0, 0, 0))
def _(c): c.rod((-W2 - .40, D / 2, RIDGE + .21), (W2 + .40, D / 2, RIDGE + .21), .13, snowy, k=.12); icicles(c, -W2 - .4, W2 + .4, D + .53, EAVE - .30, .37, .10, .34, .036, 4)
@piece('trim', 10, 7600, (0, 0, 0, 0), vox=.0024)
def _(c):
    for g in (-1, 1):
        for y in (0, D): c.box((g * W2, y, .3), (.20, .20, EAVE - .3), tr, .03)
        for s in (-1, 1):   # the rakes
            with c.at((g * (W2 + .52), D / 2 + s * (D / 2 + .55) / 2, EAVE + (D / 2 - .55) / 2 * TP + .04), ax=-s * PITCH): c.box((0, 0, -.13), (.08, L_ + .06, .26), tr, .025)
        c.box((g * (W2 + .53), D / 2, RIDGE - .22), (.11, .20, .46), tr, .03); c.box((g * (W2 + .02), D / 2, EAVE - .10), (.12, D, .16), tr, .03); c.box((g * (W2 + .02), D / 2, 1.42), (.14, D + .1, .10), tr, .02)
    c.box((0, D + .02, 1.42), (2 * W2, .14, .10), tr, .02); c.box((0, D + .03, EAVE - .14), (2 * W2, .12, .16), tr, .03)
    for a, b in ((-W2, DOOR[0] - .1), (DOOR[1] + .1, W2)): c.box(((a + b) / 2, -.02, 1.42), (b - a, .14, .10), tr, .02)
def window_(w, h):
    def f(c): sash(c, w, h, 3, .10, .22, TR); c.box((0, .105, h * .62), (w, .15, .055), TR, .02); casing(c, w, h, tr)
    return f
piece('window', 3, 3000, *[((a + b) / 2, 0, z, 0) for a, b, z, _ in WIN])(window_(1.8, 1.42))
piece('window2', 3, 2600, *[(g * W2, (a + b) / 2, z, 90 * g) for g, a, b, z, _ in SIDE])(window_(1.3, 1.42))
glows('StationWindow', 0xFFC070, 1.15, 3, 40, *[((a + b) / 2, .16, z + .02, 0) for a, b, z, _ in WIN])(lambda c: c.box((0, 0, 0), (1.78, .03, 1.38), 0, .01))
glows('StationWindow', 0xFFC070, 1.15, 3, 40, *[(g * (W2 - .16), (a + b) / 2, z + .02, 90) for g, a, b, z, _ in SIDE])(lambda c: c.box((0, 0, 0), (1.28, .03, 1.38), 0, .01))
@piece('curtain', 3, 700, *[((a + b) / 2, .13, z, 0, 1.0) for a, b, z, _ in WIN])
def _(c):   # tied back; a potted fern between them
    for g in (-1, 1): c.P(lambda x, y, z, g=g: soft([np.abs(x - g * (.86 - .22 * ss(z, .35, 1.3))) - .05 - .16 * ss(np.abs(z - .35), 0, .9), np.abs(y) - .012 - .01 * np.sin(x * 60), np.abs(z - .70) - .68], .01), wood(GR, GR2, 20, .4), (-.95 if g < 0 else .40, -.40 if g < 0 else .95, -.04, .04, 0, 1.40), .003)
@piece('doors', 3, 3800, (0, .10, DECK, 0), vox=.0026)
def _(c):   # two leaves, each with its lit pane, and the frame round them
    for g in (-1, 1):
        x = g * .355
        for s in (-1, 1): c.box((x + s * .29, 0, 0), (.12, .07, 2.20), gr, .02)
        for z, t in ((0, .24), (.86, .16), (2.04, .16)): c.box((x, 0, z), (.70, .07, t), gr, .02)
        c.box((x, 0, .2), (.52, .04, .70), GR2, .01); c.box((x, -.01, .32), (.36, .06, .46), gr, .03); c.rod((g * .08, -.06, .95), (g * .08, -.06, 1.25), .016, BRASS)
        c.box((g * .80, -.06, 0), (.14, .28, 2.34), tr, .03)
    c.box((0, -.06, 2.26), (1.80, .30, .16), tr, .035); c.box((0, -.10, -.01), (1.5, .30, .04), stony(STONES[2], STONES[0]), .015)
glows('StationWindow', 0xFFC070, 1.15, 2, 40, *[(g * .355, .12, DECK + 1.0, 0) for g in (-1, 1)])(lambda c: c.box((0, 0, 0), (.48, .03, 1.08), 0, .01))
piece('wreath', 1.8, 2400, (0, -.02, 3.42, 0, 1.25), (-W2 - .02, D / 2, 4.95, -90, 1.7))(lambda c: leaf_wreath(c, .165))
piece('mat', 2, 200, (0, -.42, DECK, 0))(lambda c: doormat(c, 0, 0, 1.3))
@piece('chimney', 3, 1700, (3.1, 4.1, RIDGE - 1.1 * TP - .15, 0))
def _(c): bricks(c, (0, 0, 0), (.75, .60, 1.75), (0xA5604A, 0x8E4E3C, 0xB56E56), 0xB8A790, .27, .13); c.box((0, 0, 1.70), (.92, .78, .12), stony(STONES[1], STONES[0]), .03); snowcap(c, -.42, .42, -.34, .34, 1.81, .13, .06, .015, 7); c.torus((0, 0, .72), .46, .07, snowy, k=.05)

# ---------------------------------------------------------------- the clock tower on the ridge
CZ = RIDGE - .35
@piece('tower', 4, 4200, (-1.4, D / 2, CZ, 0), vox=.0026)
def _(c):
    c.box((0, 0, 0), (1.50, 1.50, 2.05), wood(RD, RD2, 5, .4), .03); [c.box((x, y, 0), (.16, .16, 2.05), tr, .02) for x in (-.72, .72) for y in (-.72, .72)]
    c.box((0, 0, 1.98), (1.80, 1.80, .13), tr, .03); c.box((0, 0, .60), (1.66, 1.66, .09), tr, .02); T_ = 1.25
    c.P(lambda x, y, z: smax(np.maximum(np.abs(x), np.abs(y)) * .80 + (z - 2.10 - T_) * .60, 2.08 - z, .03), lambda x, y, z: pick(SHINGLE, hash2(np.floor(z / .16), np.floor((x + y) / .22))), (-.98, .98, -.98, .98, 2.08, 2.12 + T_), .004)
    c.P(lambda x, y, z: smax(np.maximum(np.abs(x), np.abs(y)) * .80 + (z - 2.24 - T_) * .60 - .012 * noise(x, y, z, 6), 2.26 - z + .05 * np.sin(x * 7) + .04 * np.sin(y * 6), .05), snowy, (-1.0, 1.0, -1.0, 1.0, 2.18, 2.36 + T_), .02)
    c.rod((0, 0, 2.2 + T_), (0, 0, 2.85 + T_), .022, IRON); c.ball((0, 0, 2.45 + T_), .055, BRASS); c.rod((-.34, 0, 2.70 + T_), (.34, 0, 2.70 + T_), .014, IRON); c.slab([(.30, -.09), (.50, 0), (.30, .09)], .02, IRON, (0, 0, 2.70 + T_)); c.slab([(-.44, -.10), (-.28, 0), (-.44, .10), (-.36, 0)], .02, IRON, (0, 0, 2.70 + T_))
FACES = [(-1.4 + math.sin(math.radians(a)) * .77, D / 2 - math.cos(math.radians(a)) * .77, CZ + 1.32, a, 1.0) for a in (0, 90, 180, 270)]
piece('clockface', 1.6, 900, *FACES)(lambda c: (c.torus((0, -.01, 0), .52, .045, BRASS, axis=1), [c.box((.42 * math.sin(k * tau / 12), -.035, .42 * math.cos(k * tau / 12) - .03), (.026, .02, .06), INK, .004) for k in range(12)],
    c.rod((0, -.045, 0), (-.23, -.045, -.135), .020, INK), c.rod((0, -.045, 0), (0, -.045, .37), .014, INK), c.ball((0, -.05, 0), .035, BRASS)))
glows('StationClock', 0xFFF0CC, .9, 1.6, 120, *FACES)(lambda c: c.P(lambda x, y, z: np.maximum(np.hypot(x, z) - .50, np.abs(y) - .018), 0, (-.51, .51, -.02, .02, -.51, .51)))

# ---------------------------------------------------------------- the canopy over the platform
CX, CO, CZ0, CZ1 = 8.0, 3.55, 3.86, 3.52                       # half length, how far out, its height at the wall and at its edge
CA = math.degrees(math.atan2(CZ0 - CZ1, CO)); POSTS = (-7.6, -2.55, 2.55, 7.6)
@piece('canopy', 15, 5400, (0, -CO / 2, (CZ0 + CZ1) / 2, 0), vox=.0022)
def _(c):
    with c.at((0, 0, 0), ax=CA): slope(c, CX, CO / math.cos(math.radians(CA)), .30, SHINGLE, snow=.06)
@piece('rafters', 10, 4600, (0, 0, 0, 0), vox=.0024)
def _(c):
    for x in np.linspace(-CX + .15, CX - .15, 17): c.rod((x, -.05, CZ0 - .15), (x, -CO + .06, CZ1 - .15), .045, tr)
    c.box((0, -CO + .35, CZ1 - .30), (2 * CX, .14, .18), gr, .03)
SC = .32; NS = int(2 * CX / SC)
@piece('valance', 10, 5200, (0, 0, 0, 0), vox=.0023)
def _(c):   # a scalloped board along the edge and round both ends, a pierced hole in each scallop
    def board(L, x0): return lambda u, z: smax(np.maximum(z - .02, np.abs(u - x0) - L / 2), np.maximum(-z - .20 - .10 * np.sqrt(np.maximum(1 - (((u - x0 + L / 2) / SC % 1) * 2 - 1) ** 2, 0)), .045 - np.hypot(((u - x0 + L / 2) / SC % 1 - .5) * SC, z + .19)), .012)
    f = board(2 * CX, 0); c.P(lambda x, y, z: np.maximum(f(x, z - CZ1), np.abs(y + CO + .02) - .030), tr, (-CX, CX, -CO - .06, -CO + .02, CZ1 - .33, CZ1 + .03), .003)
    for g in (-1, 1):
        q = board(CO, -CO / 2); c.P(lambda x, y, z, g=g: np.maximum(q(y, z - CZ1 - (y + CO) / CO * (CZ0 - CZ1)), np.abs(x - g * (CX + .01)) - .030), tr, (g * CX - .05, g * CX + .05, -CO, 0, CZ1 - .33, CZ0 + .03), .003)
    icicles(c, -CX + .2, CX - .2, -CO - .02, CZ1 - .20, .53, .08, .24, .028, 8)
@piece('post', 4, 1900, *[(x, -CO + .35, DECK, 0) for x in POSTS], vox=.0026)
def _(c):
    c.box((0, 0, 0), (.34, .34, .32), st, .03); c.box((0, 0, .30), (.24, .24, .10), gr, .02); c.box((0, 0, .3), (.16, .16, 2.35), gr, .03); c.box((0, 0, 2.05), (.24, .24, .08), gr, .02)
    for g in (-1, 1): c.line([(g * .06, 0, 1.75), (g * .20, 0, 2.10), (g * .58, 0, 2.34)], .040, gr, n=6)
    c.line([(0, .06, 1.75), (0, .20, 2.12), (0, .56, 2.42)], .040, gr, n=6)
SWAG = [(a, b) for a, b in zip(POSTS, POSTS[1:])]
@piece('garland', 6, 11000, *[((a + b) / 2, -CO + .24, CZ1 - .36, 0) for a, b in SWAG], vox=.0024)
def _(c):   # evergreen swags between the posts, red bows where they meet
    rng = np.random.default_rng(4)
    for i in range(150): t = i / 149 * 2 - 1; p = (t * 2.5, 0, -.36 * (1 - t * t)); a = rng.uniform(0, tau); c.rod(p, (p[0] + rng.uniform(-.09, .09), .10 * math.cos(a), p[2] + .10 * math.sin(a)), .034, (GREEN, GREEN2, GREEN3)[i % 3], .012, k=.008)
    for g in (-1, 1): c.ball((g * 2.40, -.07, -.03), (.06, .045, .06), 0xB0302A); [c.ball((g * 2.40 + s * .10, -.07, .0), (.09, .03, .06), 0xB0302A) for s in (-1, 1)]
glows('StationBulb', 0xFFD48A, 2.2, 3, 90, *[((a + b) / 2 + t * 2.3, -CO + .15, CZ1 - .47 - .36 * (1 - t * t * .85), 0) for a, b in SWAG for t in (-.8, -.4, 0, .4, .8)])(lambda c: c.ball((0, 0, 0), .040, 0))
PEND = [(x, -1.7, 3.55, 0) for x in (-5.1, 0, 5.1)]
piece('pendant', 1.6, 500, *PEND)(lambda c: (c.rod((0, 0, .06), (0, 0, -.32), .012, IRON), c.lathe([(0, -.30), (.05, -.30), (.24, -.46), (.24, -.48), (.05, -.34), (0, -.34)], gr, r=.008)))
glows('StationBulb', 0xFFD48A, 2.2, 1.6, 200, *PEND)(lambda c: c.ball((0, 0, -.44), .065, 0))

# ---------------------------------------------------------------- signs
@piece('sign', 6, 4200, (0, -CO - .10, CZ1 + .42, 0))
def _(c): label(c, 5.0, .62, grain(0x4E3626, 0x34221A, 0, 30, .5), [('MAPLEWOOD FALLS', 0, 0, .32, 0xF1E2BC)], tr, .09, .05); snowcap(c, -2.5, 2.5, -.09, .06, .34, .10, .05, .02, 4); [c.rod((x, .02, -.42), (x, .02, .1), .03, IRON) for x in (-2.1, 2.1)]
NAMES = [(-14.0, -.30, DECK, 0), (9.6, -.30, DECK, 0)]
@piece('nameboard', 3.4, 2600, *NAMES)
def _(c):   # on two posts, read from the train
    for g in (-1, 1): c.box((g * 1.30, 0, 0), (.12, .12, 2.35), gr, .025); c.ball((g * 1.30, 0, 2.41), .085, gr)
    with c.at((0, -.05, 1.80)): label(c, 2.75, .52, wood(GR, GR2, 6, .3), [('MAPLEWOOD FALLS', 0, .07, .19, 0xF6EBCF), ('END OF THE LINE', 0, -.15, .085, 0xE7C265)], tr, .06, .04); snowcap(c, -1.38, 1.38, -.07, .07, .29, .08, .04, .015, 6)
@piece('sidesign', 5, 3200, (-W2 - .03, D / 2, 3.86, -90))
def _(c): label(c, 4.2, .50, grain(0x4E3626, 0x34221A, 0, 30, .5), [('MAPLEWOOD FALLS STATION', 0, 0, .195, 0xF1E2BC)], tr, .07, .04); snowcap(c, -2.1, 2.1, -.08, .03, .28, .07, .035, .015, 6)
@piece('times', 2.2, 1800, (1.38, -.05, 2.30, 0))
def _(c): label(c, .62, .92, 0x2C3532, [('TRAINS', 0, .34, .085, 0xF6EBCF), ('8 AM', 0, .19, .062, CREAM), ('1 PM', 0, .07, .062, CREAM), ('4 PM', 0, -.05, .062, CREAM), ('10 PM', 0, -.17, .062, CREAM), ('1 AM', 0, -.29, .062, CREAM)], wood(OAK, OAK2), .04, .02)
@piece('tickets', 2.4, 900, (2.95, -.06, 3.24, 0))
def _(c): label(c, 1.1, .22, wood(GR, GR2, 6, .3), [('TICKETS', 0, 0, .12, 0xF6EBCF)], tr, .04, .02)

# ---------------------------------------------------------------- what stands on the platform
piece('bench', 2, 1500, (-3.0, -.42, DECK, 0), (4.6, -.42, DECK, 0), (-11.2, -.62, DECK, 0), block=True)(lambda c: bench(c, 1.7, OAK, OAK2))
def trunk(c, at, w, d, h, col, col2, yaw=0):
    with c.at(at, az=yaw):
        q = wood(col, col2, 9, .5); c.box((0, 0, 0), (w, d, h), q, .03); [c.box((x, 0, -.002), (.05, d + .02, h + .012), 0x6A4326, .01) for x in (-w * .3, w * .3)]; c.box((0, -d / 2, h * .62), (.09, .03, .09), BRASS, .01); c.box((0, 0, h * .66), (w + .012, d + .012, .018), 0x4A2E1C, .004); c.line([(-.09, -d / 2 - .01, h * .4), (0, -d / 2 - .05, h * .34), (.09, -d / 2 - .01, h * .4)], .013, 0x4A2E1C)
@piece('cart', 3, 4600, (-5.45, -.72, DECK, 0), block=True)
def _(c):   # a luggage barrow with somebody's holiday on it
    q = grain(OAK, OAK2, 0, 40, .5)
    for k in range(4): c.box((0, -.33 + k * .22, .36), (1.55, .20, .05), q, .012)
    for x in (-.52, .52):
        for y in (-.40, .40): c.torus((x, y, .20), .175, .026, IRON, axis=1); [c.rod((x + .16 * math.cos(a), y, .20 + .16 * math.sin(a)), (x - .16 * math.cos(a), y, .20 - .16 * math.sin(a)), .013, 0xA8473A) for a in (0, pi / 3, 2 * pi / 3)]
        c.rod((x, -.42, .20), (x, .42, .20), .022, IRON); c.box((x, 0, .22), (.08, .6, .15), q, .015)
    for y in (-.36, .36): c.rod((-.75, y, .38), (-.92, y, 1.05), .026, q)
    c.rod((-.92, -.40, 1.05), (-.92, .40, 1.05), .028, q); trunk(c, (.18, 0, .41), .95, .56, .40, 0x5E7A6B, 0x3F5A4C); trunk(c, (.12, .03, .82), .68, .42, .24, 0xB4875A, 0x80582F, 8); trunk(c, (-.50, .02, .41), .36, .50, .30, 0x8E3A34, 0x642622, -6)
    c.lathe([(0, 0), (.17, 0), (.18, .16), (0, .16)], 0xE8D3C0, (.22, .02, 1.07), .01); c.torus((.22, .02, 1.15), .178, .012, 0xB0302A)
@piece('milk', 1.4, 900, (7.0, -.45, DECK, 0), (6.55, -.55, DECK, 40), (6.85, -.90, DECK, 90, .9), block=True)
def _(c): s_ = wood(0xB9C1C6, 0x8B949A, 10, .5); c.lathe([(0, 0), (.16, 0), (.165, .42), (.09, .54), (.09, .62), (.115, .63), (.115, .68), (0, .69)], s_, r=.012); [c.line([(g * .15, 0, .40), (g * .22, 0, .47), (g * .12, 0, .55)], .014, s_) for g in (-1, 1)]
@piece('sacks', 2, 1500, (2.0, -.50, DECK, 0), block=True)
def _(c):
    for x, y, r, h in ((-.22, 0, .24, .32), (.24, .03, .22, .28), (.02, -.20, .20, .24)): q = wood(0xC9B48C, 0x9C8660, 8, .5); c.ball((x, y, h * .8), (r, r * .85, h), q, .02); c.torus((x, y, h * 1.58), .06, .02, 0x6A4326); c.ball((x, y, h * 1.72), (.085, .075, .05), q)
    c.text('MAIL', (-.22, -.195, .30), .085, 0x8E3A34, .02)
@piece('tub', 1.6, 2400, (-1.32, -.36, DECK, 0), (.0 + 1.0, -.36, DECK, 0, .85), (-15.9, -.45, DECK, 0), block=True)
def _(c): c.lathe([(0, 0), (.20, 0), (.25, .34), (0, .34)], wood(OAK, OAK2), r=.012); [c.torus((0, 0, z), r, .013, IRON) for z, r in ((.08, .222), (.27, .252))]; shrub(c, (0, 0, .52), .20, 6)
LAMPS = [(x, -.55, DECK, 0) for x in (-17.6, -9.2, 10.4)] + [(-20.9, -.2, GROUND, 0)]
@piece('lamppost', 3.4, 1700, *LAMPS, block=True)
def _(c):
    c.lathe([(0, 0), (.15, 0), (.14, .10), (.07, .18), (.055, .60), (.035, .66), (.035, 2.55), (.06, 2.60), (0, 2.62)], gr, r=.010); c.rod((-.20, 0, 2.28), (.20, 0, 2.28), .016, gr)
    for x in (-.12, .12): [c.rod((x * .8, y * .8, 2.62), (x, y, 2.98), .012, gr) for y in (-.12, .12)]
    c.lathe([(0, 2.97), (.21, 2.97), (.10, 3.12), (.03, 3.20), (0, 3.22)], gr, r=.010); c.ball((0, 0, 3.10), (.17, .17, .08), snowy, .02); c.ball((0, 0, 3.25), .035, gr)
glows('StationLamp', 0xFFCE85, 2.6, 2, 160, *LAMPS)(lambda c: c.lathe([(0, 2.65), (.075, 2.65), (.10, 2.93), (0, 2.93)], 0, r=.01))

# ---------------------------------------------------------------- fences: the platform's back, and between the line and the turnaround
BACK = [(x, -.08, DECK, 0) for x in (-18.0, -16.0, -14.0, -12.0, -10.0, -8.0, -6.2)] + [(x, -.08, DECK, 0) for x in (6.2, 8.2, 10.0)]
SOUTH = [(X0 - 2.2 - 2 * k, EDGE + .02, GROUND, 0) for k in range(6)] + [(BUFFER - 2.4, EDGE - .9, GROUND, 90), (BUFFER - 2.4, EDGE - 2.9, GROUND, 90)]
@piece('fence', 2.6, 1500, *BACK, *SOUTH, vox=.0027)
def _(c):
    for x in (-1.0, 1.0): c.box((x, 0, -.1), (.11, .11, 1.18), tr, .02); c.ball((x, 0, 1.11), (.075, .075, .05), snowy, .01)
    for z in (.28, .80): c.box((0, .03, z), (2.0, .045, .08), tr, .015)
    for k in range(9): x = -.80 + k * .20; c.slab([(-.045, .08), (.045, .08), (.045, .88), (0, .97), (-.045, .88)], .035, tr, (x, -.01, 0), .008)
    c.ball((0, .03, .885), (.95, .04, .025), snowy, .01)

# ---------------------------------------------------------------- the line: rails on their sleepers, the buffer stop, the water tower, the signal
TIES = [(x, TRACK, 0, 0) for x in np.arange(BUFFER + 1, MOUTH + 11, 2.0)]
@piece('track', 4.4, 1500, *TIES, vox=.0028, hide=lambda x, y, z, n: (z < .06) | (np.abs(n[:, 0]) > .93) & (np.abs(x) > .98))
def _(c):
    c.P(lambda x, y, z: smax(z - .30 - .018 * noise(x * pi, y, z * 0, 5) + .55 * ss(np.abs(y), 1.20, 2.1) * .55, np.maximum(np.abs(x) - 1, np.abs(y) - 1.95), .03), lambda x, y, z: mix(snowy(x, y, z), 0x6E675F, .75 * ss(.98 - np.abs(y) + .16 * noise(x * pi, y, z * 0, 8), 0, .22)), (-1, 1, -1.95, 1.95, -.02, .38), .01)
    for x in (-.667, 0, .667): c.box((x, 0, .20), (.24, 2.35, .16), grain(0x5A4232, 0x3A2A20, 1, 40, .5), .025); [c.ball((x, g * 1.05, .365), (.10, .13, .035), snowy, .01) for g in (-1, 1)]
    for g in (-1, 1): c.box((0, g * .76, .355), (2.0, .13, .03), 0x4A4244, .008); c.box((0, g * .76, .37), (2.0, .035, .09), 0x4A4244, .006); c.box((0, g * .76, RAIL - .045), (2.0, .07, .045), wood(0xB4B2B4, 0x8A8486, 9, .3), .012)
@piece('buffer', 3, 2200, (BUFFER, TRACK, 0, 0))
def _(c):
    q = grain(0x6B4630, 0x452A1B, 1, 40, .5); c.box((0, 0, .98), (.34, 2.5, .34), wood(0xB4342A, 0x84241C), .04); snowcap(c, -.15, .15, -1.2, 1.2, 1.31, .12, .05, .015, 6)
    for g in (-1, 1): c.box((-.05, g * .76, .3), (.26, .24, 1.0), q, .03); c.rod((-1.35, g * .76, .42), (-.10, g * .76, 1.10), .10, q); c.cyl((.16, g * .76, 1.15), .001, .001, IRON); c.rod((.16, g * .76, 1.15), (.40, g * .76, 1.15), .07, IRON); c.rod((.39, g * .76, 1.15), (.43, g * .76, 1.15), .17, IRON)
    c.ball((0, 0, 1.52), (.09, .09, .13), IRON); c.ball((-1.0, 0, .30), (1.1, 1.3, .34), snowy, .05)
glows('StationRed', 0xFF4A3A, 2.4, 1.4, 80, (BUFFER + .08, TRACK, 1.53, 0))(lambda c: c.ball((0, 0, 0), (.06, .075, .085), 0))
TOWER = (-24.0, TRACK - 3.15, 0, 0)
@piece('water', 7, 6200, TOWER, vox=.0026)
def _(c):
    q = grain(0x7A5238, 0x523322, 2, 30, .5); R_ = 1.15
    for x in (-.8, .8):
        for y in (-.8, .8): c.box((x, y, 0), (.20, .20, 3.4), q, .03); c.box((x, y, -.1), (.42, .42, .36), st, .04)
        c.rod((x, -.8, .7), (x, .8, 2.9), .05, q); c.rod((x, .8, .7), (x, -.8, 2.9), .05, q)
    for y in (-.8, .8): c.rod((-.8, y, .7), (.8, y, 2.9), .05, q); c.rod((.8, y, .7), (-.8, y, 2.9), .05, q)
    c.box((0, 0, 3.35), (2.5, 2.5, .16), q, .03)
    c.P(lambda x, y, z: smax(np.hypot(x, y) - R_ + .022 * (1 - ss(.5 - np.abs((np.arctan2(y, x) / tau * 26) % 1 - .5), .02, .12)), np.abs(z - 4.45) - .95, .02), grain(0x8E6243, 0x5E3A22, 2, 30, .5), (-R_, R_, -R_, R_, 3.48, 5.42), .004)
    for z in (3.75, 4.45, 5.15): c.torus((0, 0, z), R_ + .005, .026, IRON)
    c.lathe([(0, 5.38), (R_ + .20, 5.38), (.12, 6.15), (0, 6.17)], 0x4C3C3A, r=.03); c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) * .55 + (z - 6.30) * .83) - .06 - .015 * noise(x, y, z * 0, 5), np.maximum(np.hypot(x, y) - R_ - .06 - .05 * np.sin(np.arctan2(y, x) * 5), 0 * x - .1), .05), snowy, (-1.4, 1.4, -1.4, 1.4, 5.4, 6.42), .03)
    c.rod((0, 1.0, 3.75), (0, 1.55, 3.65), .085, IRON); c.rod((0, 1.55, 3.65), (0, 1.72, 2.95), .10, IRON, .12)
    [c.rod((x + .015, -.3 + .0, 3.3), (x, -.3, 3.0 - l), .035, ICE, .010) for x, l in ((-1.2, .1), (-1.15, .3), (1.2, .2))]
@piece('signal', 4.6, 1700, (-21.6, TRACK - 1.95, 0, 0))
def _(c):   # a semaphore, its arm across for "stop"
    c.box((0, 0, 0), (.30, .30, .35), st, .04); c.box((0, 0, .3), (.14, .14, 4.0), wood(CREAM, 0xCFC6B0), .025); c.lathe([(0, 4.28), (.10, 4.28), (0, 4.55)], IRON, r=.01); c.box((.46, -.02, 3.74), (.98, .05, .20), wood(0xB4342A, 0x84241C), .02); c.box((.74, -.05, 3.74), (.10, .03, .205), CREAM, .006); c.box((-.16, -.04, 3.66), (.18, .10, .34), IRON, .03); [c.rod((-.10, .10, .5 + k * .32), (.10, .10, .5 + k * .32), .014, IRON) for k in range(10)]
glows('StationRed', 0xFF4A3A, 2.4, 1.4, 60, (-21.76, TRACK - 2.05, 3.86, 0))(lambda c: c.ball((0, 0, 0), (.065, .04, .065), 0))

# ---------------------------------------------------------------- the tunnel: a stone mouth in a snowy hill, black inside
BR_, SP, DEEP = 2.15, 3.05, 11.0                                 # the bore's half width, where its arch springs, how far in it goes
bore = lambda y, z: np.where(z < SP, np.abs(y - TRACK) - BR_, np.hypot(y - TRACK, z - SP) - BR_)
soot = lambda c, x: mix(c, 0x040305, ss(x - MOUTH, .3, 4.5))
@piece('mouth', 11, 9000, (0, 0, 0, 0), vox=.0024)
def _(c):
    def cell(y, z): r = np.floor(z / .42); u = (y - TRACK) / .80 + .5 * (r % 2); return np.minimum((.5 - np.abs(u % 1 - .5)) * .80, (.5 - np.abs((z / .42) % 1 - .5)) * .42), hash2(np.floor(u), r)
    def ring(y, z): a = np.arctan2(z - SP, y - TRACK) / pi * 13; return np.minimum(.5 - np.abs(a % 1 - .5), 9) * .52, hash2(np.floor(a), 5)
    inring = lambda y, z: (bore(y, z) < .62) & (z >= SP) | (bore(y, z) < .50) & (z < SP)
    def d(x, y, z):
        e, h = cell(y, z); a, _h = ring(y, z); on = inring(y, z); e = np.where(on & (z >= SP), a, e); out = .025 + .035 * h + .10 * on
        return np.maximum(smax(np.maximum(MOUTH - out * ss(e, .01, .05) - x, x - MOUTH - 1.4), np.maximum(np.abs(y - TRACK) - 4.1, z - 6.55), .03), -bore(y, z))
    def col(x, y, z): e, h = cell(y, z); a, g = ring(y, z); on = inring(y, z); q = np.where(on[:, None], pick((0xA79D8E, 0x978D80, 0xB3A999), np.where(z >= SP, g, h)), pick(STONES, h)); q = mix(q, 0x3A3534, .55 * ss(z - SP, .8, 2.6) * ss(1.6 - np.abs(y - TRACK), 0, 1.4)); return soot(mix(q, MORTAR, .8 * (1 - ss(np.where(on & (z >= SP), a, e), .006, .03))), x)
    c.P(d, of(col, 'stone'), (MOUTH - .2, MOUTH + 1.4, TRACK - 4.2, TRACK + 4.2, -.2, 6.6), .006)
    for g in (-1, 1): c.box((MOUTH + .15, TRACK + g * 4.0, -.2), (1.1, .9, 6.75), stony(STONES[0], STONES[1], 4, .6), .05, .01, .02); c.box((MOUTH + .15, TRACK + g * 4.0, 6.52), (1.35, 1.12, .24), st, .05); c.ball((MOUTH + .15, TRACK + g * 4.0, 6.80), (.56, .48, .20), snowy, .04)
    c.box((MOUTH + .30, TRACK, 6.45), (1.4, 7.4, .28), st, .05); snowcap(c, MOUTH - .3, MOUTH + 1.0, TRACK - 3.5, TRACK + 3.5, 6.72, .26, .12, .05, 2); c.box((MOUTH - .12, TRACK, SP + BR_ - .02), (.42, .52, .78), st, .04)
    [c.rod((MOUTH - .02, TRACK + y, 5.92 + .0), (MOUTH - .02, TRACK + y, 5.70 - l), .05, ICE, .012) for y, l in ((-3.2, .3), (-2.9, .1), (2.75, .25), (3.1, .45), (3.4, .1))]
@piece('hill', 24, 15000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: z < -.05)
def _(c):
    def top(x, y):
        a = np.clip((x - MOUTH - .9) / 1.6, 0, 1) ** .5; u = np.hypot((y - TRACK) / 11.5, np.maximum(x - MOUTH - 7, 0) / 15.0); q = np.clip(1 - u * u, 0, 1) ** .8
        return q * (6.55 + 3.0 * ss(x, MOUTH + 1.5, MOUTH + 9) + .55 * np.sin(x * .55 + y * .4) + .35 * np.sin(y * .9 - x * .3)) * (.86 + .14 * a) - .35
    f = lambda x, y, z: .7 * np.sin(z * 1.9 + .8 * np.sin(x * .7 + y)) + .4 * noise(x, y, z, 1.4)
    def d(x, y, z): return np.maximum(smax((z - top(x, y)) * .62 - .12 * f(x, y, z) * ss(np.abs(y - TRACK), 3.6, 6), (MOUTH + .9 + .55 * np.maximum(z, 0) * ss(np.abs(y - TRACK), 3.9, 5.6) - x) * .88, .6), -np.maximum(bore(y, z), x - MOUTH - DEEP))
    def col(x, y, z):
        steep = lambda e=.12: np.abs(top(x + e, y) - top(x - e, y)) / (2 * e) + np.abs(top(x, y + e) - top(x, y - e)) / (2 * e)
        rock = mix(mix(paint(len(x), 0x7A7672), 0x5C5854, ss(f(x, y, z), -.2, .8)), 0x918B84, .5 * ss(noise(x, y, z, 3), .2, 1)); q = np.where((ss(steep(), 1.9, 2.6) * ss(x, MOUTH + 4, MOUTH + 7) > .5)[:, None], rock, snowy(x, y, z)); inside = bore(y, z) < .10; return np.where(inside[:, None], soot(paint(len(x), 0x4E4A46), x), q)
    c.P(d, col, (MOUTH + .6, MOUTH + 23, TRACK - 12.5, TRACK + 12.5, -.4, 10.6), .03)

glows('StationDark', 0x030204, 0, 6, 40, (MOUTH + 3.4, TRACK, 2.6, 0))(lambda c: c.box((0, 0, -2.5), (.05, 4.4, 5.2), 0, .01))   # the dark in the tunnel: the train comes through it, and nothing of the outside shows

# ---------------------------------------------------------------- what you walk on and into
def solids():
    out = [boxes('StationSolid-colonly', [((X0 + X1 + .24) / 2, EDGE / 2, -.1, X1 - X0 + .24, -EDGE, DECK + .1), (0, D / 2, 0, 2 * W2, D, EAVE), ((BUFFER + MOUTH) / 2, TRACK, -.1, MOUTH - BUFFER, 2.4, .43), (BUFFER - .4, TRACK, 0, 1.6, 2.4, 1.4),
        (TOWER[0], TOWER[1], 0, 1.9, 1.9, 5.4), ((X0 - 1.2 + MOUTH) / 2, EDGE - .05, 0, MOUTH - X0 + 1.2, .1, DECK + 2.6), (BUFFER - 2.4, EDGE - 3.3, 0, .14, 6.6, 3.0), (-21.6, TRACK - 1.95, 0, .3, .3, 4.0), *[(x, -CO + .35, DECK, .30, .30, 2.6) for x in POSTS], *[(x, y, z, *((2.0, .14) if a == 0 else (.14, 2.0)), 1.3) for x, y, z, a in BACK + SOUTH], *[(X0 - .60, y, 0, 1.25, .30, .62) for y in (EDGE + .14, -.14)], *[(x, y, z, 2.8, .16, 2.4) for x, y, z, _ in NAMES]])]
    a, b, y0, y1 = X0 - 1.14, X0, EDGE + .28, -.28   # up the steps: a slope, so nobody trips
    out.append(mesh_of('StationRamp-colonly', [(a, y0, GROUND), (a, y1, GROUND), (b, y1, DECK), (b, y0, DECK), (b, y0, 0), (b, y1, 0)], [(0, 3, 2, 1), (3, 4, 5, 2), (0, 4, 3), (1, 2, 5), (0, 1, 5, 4)])); return out
VIEWS = {'front': ((-2, -17, 4.0), (-1, 0, 3.0)), 'south': ((-27, 8, 4.0), (-6, -1, 2.6)), 'platform': ((-17, -3.0, 2.4), (0, -1.4, 2.5)), 'tunnel': ((2, -4.4, 2.6), (18, -6, 3.4)), 'top': ((-16, -16, 13), (0, 0, 2)), 'door': ((-1.6, -3.4, 2.4), (.6, 0, 2.2)), 'end': ((-27, -3.2, 2.0), (-19, -7, 2.6)), 'hill': ((8, -26, 10), (24, -6, 3))}
if __name__ == '__main__': SHOP.build('clay_station', solids=solids, views=VIEWS, size=4096)
