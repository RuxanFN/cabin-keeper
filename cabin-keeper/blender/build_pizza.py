"""
Summit Pies, the pizza restaurant, outside, in clay: blue clapboard and green trim under a low gable, coloured scales up in the gable, a string of
coloured lights along the eaves, the hanging sign with a mountain and a pie, OPEN in a green oval. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_pizza.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

E, SHOP, WALL = outside('pizza'); piece, glows = SHOP.piece, SHOP.glows; X2, D, FL, RF, FH = E.w / 2, E.d, E.FL, E.RF, E.FH
BLUE, BLUE2, GRN, GRN2 = 0x5E8CB4, 0x44688C, 0x3C7A56, 0x28563C; grn = wood(GRN, GRN2, 6, .4); PIT = 24; SCALES = (0xD8483A, 0xE9A23C, 0xF2CE5A, 0x4E9A6A, 0x4A86B8, 0x8E5AA8)
TOP, RIDGE = gable_roof(SHOP, E, PIT); tp = math.tan(math.radians(PIT))
@piece('siding', 9, 14000, (0, 0, 0, 0), vox=.0026, hide=WALL.hidden(RF - .1))
def _(c): WALL.boards(c, BLUE, BLUE2, 0x7AA4C4, .28, TOP, RIDGE + .05, .20); [c.slab([(-X2, RF - .05), (X2, RF - .05), (0, RIDGE - .03)], .10, BLUE2, (0, y, 0), .01) for y in (.07, D - .07)]
@piece('footing', 8, 6000, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: WALL.off(x, y) < -.015)
def _(c): WALL.footing(c, .30)
@piece('scales', 6.4, 9000, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: y > .0)
def _(c):   # round-ended shingles, every colour the paint shop had left
    w, h = .27, .20; z0 = RF + .06
    def near(x, z):   # the scale that shows at (x, z): its middle, its row, how deep it lies
        best = np.full(x.shape, 9.0); hh = np.zeros(x.shape); up = np.zeros(x.shape)
        for k in range(3):
            r = np.floor((z - z0) / h) + 1 - k; X = x / w + .5 * (r % 2); u = (X % 1 - .5) * w; b = z - z0 - r * h; e = np.where(b < 0, np.hypot(u, b) - w * .49, np.maximum(np.abs(u) - w * .49, b - 1.9 * h)); m = (e < 0) & (best > 8); best = np.where(m, e, best); hh = np.where(m, hash2(np.floor(X), r + 5), hh); up = np.where(m, np.clip(1 - (b + w * .5) / (h * 2.4), 0, 1), up)
        return best, hh, up
    c.P(lambda x, y, z: np.maximum(np.maximum(-y - .055 - .045 * near(x, z)[2] * (near(x, z)[0] < 0), y - .02), np.maximum(z0 - .04 - z, (z - RF - (X2 - np.abs(x)) * tp + .16) * math.cos(math.radians(PIT)))), lambda x, y, z: (lambda q: mix(pick(SCALES, q[1]), 0x4A4038, .55 * (1 - ss(-q[0], .004, .020))))(near(x, z)), (-X2, X2, -.12, .03, z0 - .05, RIDGE), .003)
@piece('trim', 9, 6500, (0, 0, 0, 0), vox=.0025)
def _(c):
    for y in (-.47, D + .47):
        for g in (-1, 1):
            with c.at((g * (X2 + .45) / 2, y, RF + X2 * tp / 2 - .45 * tp / 2 + .05), ay=g * PIT): c.box((0, 0, -.13), ((X2 + .45) / math.cos(math.radians(PIT)) + .06, .08, .25), grn, .025)
        c.box((0, y, RIDGE - .16), (.18, .10, .36), grn, .03)
    for g in (-1, 1): [c.box((g * (X2 - .02), y, .02), (.19, .19, RF - .06), grn, .03) for y in (0, D)]
    c.box((0, -.06, RF - .10), (2 * X2 + .1, .15, .16), grn, .03); c.box((0, D + .03, RF - .10), (2 * X2, .12, .14), grn, .03)
@piece('window', 2.6, 2600, *[((a + b) / 2, 0, z, 0) for a, b, z, _ in E.panes[1:2]], vox=.0024)
def _(c): sash(c, 1.25, 1.65, 1, .10, .24, 0xE9E2CE); c.box((0, .105, 1.10), (1.25, .16, .055), 0xE9E2CE, .02)
piece('window2', 2.6, 2600, *[((a + b) / 2, 0, z, 0) for a, b, z, _ in (E.panes[0], E.panes[2])], vox=.0024)(lambda c: (sash(c, 1.25, 1.65, 1, .10, .24, 0xE9E2CE), c.box((0, .105, 1.10), (1.25, .16, .055), 0xE9E2CE, .02)))
@piece('casings', 5, 3600, (0, 0, 0, 0), vox=.0024)
def _(c):
    a, b, z0, z1 = E.panes[0][0], E.panes[2][1], .95, 2.60
    for x in (a - .05, -2.60, -1.25, b + .05): c.box((x, -.03, z0 - .02), (.13, .11, z1 - z0 + .08), grn, .03)
    c.box(((a + b) / 2, -.035, z1 - .01), (b - a + .26, .13, .17), grn, .035); c.box(((a + b) / 2, -.08, z0 - .085), (b - a + .28, .22, .075), grn, .03); snowcap(c, a, b, -.175, -.025, z0 - .015, .07, .03, .012, 6)
@piece('doorcase', 2.8, 2600, (0, 0, 0, 0))
def _(c):
    a, b, _, z1 = E.door
    for x in (a - .06, b + .06): c.box((x, .02, FL - .2), (.14, .30, z1 - FL + .2), grn, .03)
    c.box(((a + b) / 2, .02, z1 - .02), (b - a + .40, .32, .17), grn, .035)
    with c.at(((a + b) / 2, 0, 0)): steps(c, b - a, FL)
door(SHOP, E, wood(0xB4472F, 0x842E1E, 6, .4), None, BRASS)
@piece('hang', 2.8, 5200, (3.45, -.95, 0, 0), vox=.0023)
def _(c):   # an iron arm off the wall; the board swings under it, across the walk
    c.box((0, .90, 3.02), (.12, .07, .30), IRON, .02); c.rod((0, .90, 3.12), (0, -.62, 3.12), .026, IRON); c.line([(0, .88, 2.92), (0, .45, 2.98), (0, .10, 3.10)], .018, IRON); [c.rod((0, y, 3.12), (0, y, 2.98), .012, IRON) for y in (-.45, .35)]; snowcap(c, -.03, .03, -.60, .80, 3.13, .05, .025, .008, 9)
@piece('signboard', 1.9, 5200, (3.45, -1.0, 2.42, 90), (3.45, -1.0, 2.42, -90), vox=.0022)
def _(c):
    O = [(math.sin(a) * .56, math.cos(a) * .54) for a in np.arange(28) * tau / 28]; c.slab(O, .035, grn, (0, -.002, 0), .02); c.slab([(x * .91, z * .91) for x, z in O], .03, 0x9CC8E0, (0, -.022, 0), .008)
    c.slab([(-.42, -.10), (-.20, .20), (-.10, .08), (.06, .36), (.22, .10), (.30, .18), (.43, -.10)], .03, 0x6A7A94, (0, -.036, 0), .008); c.slab([(-.02, .22), (.06, .36), (.135, .235), (.08, .20), (.05, .25), (.01, .19)], .02, SNOW, (0, -.052, 0), .006); c.slab([(-.255, .12), (-.20, .20), (-.145, .135), (-.20, .10)], .02, SNOW, (0, -.052, 0), .006)
    c.P(lambda x, y, z: np.maximum(np.hypot(x, (z + .13) / .62) - .30, np.abs(y + .052) - .02), wood(0xD99A4A, 0xA86A2A), (-.32, .32, -.08, -.03, -.33, .07), .008); c.P(lambda x, y, z: np.maximum(np.hypot(x, (z + .13) / .62) - .245, np.abs(y + .060) - .022), 0xF2C44E, (-.26, .26, -.09, -.03, -.29, .03), .006)
    [c.ball((x, -.084, z), (.036, .010, .026), 0xB8382A) for x, z in ((-.13, -.10), (.02, -.05), (.13, -.13), (-.03, -.18), (-.17, -.17), (.15, -.05))]
    c.text('SUMMIT PIES', (0, -.045, -.335), .066, 0x8E241C, .012); c.text('EST. 1963', (0, -.045, -.425), .044, GRN2, .010)
@piece('name', 5, 4200, (-1.20, -.13, 3.02, 0))
def _(c): label(c, 3.9, .42, GRN, [('SUMMIT PIES', 0, 0, .27, CREAM)], 0xE9A23C, .06, .04)
@piece('open', 1.2, 900, (-1.925, .085, 1.35, 0))
def _(c): c.P(lambda x, y, z: soft([np.maximum(np.hypot(x / .34, z / .17) - 1, -1) * .17, np.abs(y) - .015], .01), GRN, (-.36, .36, -.03, .03, -.19, .19), .004); [c.rod((g * .2, 0, .12), (g * .1, .02, 1.2), .005, IRON) for g in (-1, 1)]
glows('PizzaOpen', 0xFFE7A0, 1.9, 1.2, 420, (-1.925, .085, 1.35, 0))(lambda c: c.text("OPEN", (0, -.032, 0), .15, 0, .010))
EV = [(g * (X2 + .45) * (1 - t), -.54, RF - .45 * tp + (X2 + .45) * tp * t - .16) for g in (-1, 1) for t in np.linspace(.02, .98, 17)]
@piece('wire', 9.6, 1800, (0, 0, 0, 0), vox=.0016)
def _(c): [c.rod(p, q, .014, IRON) for A_ in (EV[:17], EV[17:]) for p, q in zip([(x, y, z + .05) for x, y, z in A_], [(x, y, z + .05) for x, y, z in A_[1:]])]
for k, (n, q) in enumerate((('PizzaRed', 0xFF4A3A), ('PizzaGold', 0xFFC44A), ('PizzaGreen', 0x5ADA6A), ('PizzaBlue', 0x5AA8FF))): glows(n, q, 2.4, 1, 60, *[(x, y, z, 0) for x, y, z in EV[k::4]])(lambda c: c.ball((0, 0, 0), (.040, .040, .060), 0))
piece('lamp', 1.4, 700, (1.02, -.04, 2.05, 0, 1.2))(lambda c: lantern(c)); glows('PizzaLamp', 0xFFD79A, 2.4, 1.4, 60, (1.02, -.04, 2.05, 0, 1.2))(lambda c: lantern_flame(c))
@piece('chimney', 2.6, 1700, (2.4, 6.6, RF + .8, 0))
def _(c): bricks(c, (0, 0, 0), (.62, .62, 1.75), (0xA5604A, 0x8E4E3C, 0xB56E56), 0xB8A790, .25, .12); c.box((0, 0, 1.73), (.78, .78, .11), stony(STONES[1], STONES[0]), .03); snowcap(c, -.35, .35, -.35, .35, 1.83, .13, .06, .015, 7)
piece('bush', 1.2, 900, *[(x, -.50, 0, 50 * i) for i, x in enumerate((-3.7, -3.0, -2.3, -1.6, -.9, -.2))])(boxbush)
@piece('chalk', 1.8, 2200, (3.30, -.55, 0, 6), block=True)
def _(c): chalkboard(c, [('TODAY', .70, .075, CREAM), ('MOUSE TRAP', .57, .048, 0xF2CE5A), ('FOUR CHEESES', .48, .044, CREAM), ('NO MICE', .39, .044, CREAM)])
DRIFTS = drifts_at(X2, D); piece('drift', 3, 260, *DRIFTS)(drift)
VIEWS = {'front': ((0, -10.5, 2.3), (0, 0, 2.7)), 'left': ((-7.5, -7.5, 2.6), (0, 0, 2.4)), 'door': ((1.2, -4.2, 1.9), (1.8, 0, 1.9)), 'sign': ((.9, -2.6, 2.1), (3.5, -1.0, 2.4)), 'back': ((10, D + 8, 7), (0, D / 2, 2))}
if __name__ == '__main__': SHOP.build('clay_pizza', solids=lambda: drift_solids('PizzaDrifts-colonly', DRIFTS), door=swing(E), views=VIEWS, size=2048)
