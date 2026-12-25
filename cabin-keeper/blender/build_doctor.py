"""
Dr. Brandt's practice, outside, in clay: a white clapboard cottage with sage trim, a little porch roof over the door, a green heart on the board, window
boxes and a warm lamp. No photo for this one; it borrows the town's cottages. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_doctor.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

E, SHOP, WALL = outside('doctor'); piece, glows = SHOP.piece, SHOP.glows; X2, D, FL, RF, FH = E.w / 2, E.d, E.FL, E.RF, E.FH
SAGE, SAGE2, WH = 0x7C9C84, 0x587660, 0xF1EDE2; sage = wood(SAGE, SAGE2, 6, .4); PIT = 30; SLATE = (0x55606A, 0x46505A, 0x64707A, 0x4E5862); TOP, RIDGE = gable_roof(SHOP, E, PIT, SLATE); tp = math.tan(math.radians(PIT))
@piece('siding', 8, 14000, (0, 0, 0, 0), vox=.0026, hide=WALL.hidden(RF - .1))
def _(c): WALL.boards(c, WH, 0xD8D2C2, 0xE6D8B8, .28, TOP, RIDGE + .05, .18); [c.slab([(-X2, RF - .05), (X2, RF - .05), (0, RIDGE - .03)], .10, 0xD8D2C2, (0, y, 0), .01) for y in (.07, D - .07)]
@piece('footing', 7, 6000, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: WALL.off(x, y) < -.015)
def _(c): WALL.footing(c, .30)
@piece('trim', 8, 6000, (0, 0, 0, 0), vox=.0025)
def _(c):
    for y in (-.47, D + .47):
        for g in (-1, 1):
            with c.at((g * (X2 + .45) / 2, y, RF + X2 * tp / 2 - .45 * tp / 2 + .05), ay=g * PIT): c.box((0, 0, -.13), ((X2 + .45) / math.cos(math.radians(PIT)) + .06, .08, .25), sage, .025)
        c.box((0, y, RIDGE - .16), (.18, .10, .36), sage, .03)
    for g in (-1, 1): [c.box((g * (X2 - .02), y, .02), (.19, .19, RF - .06), sage, .03) for y in (0, D)]
    c.box((0, -.06, RF - .10), (2 * X2 + .1, .15, .16), sage, .03); c.box((0, D + .03, RF - .10), (2 * X2, .12, .14), sage, .03)
@piece('gablewin', 1.6, 1500, (0, -.03, RF + .75, 0))
def _(c): c.torus((0, 0, .28), .36, .06, sage, axis=1); c.box((0, 0, .0), (.045, .05, .60), SAGE, .01); c.box((0, 0, .26), (.66, .05, .045), SAGE, .01)
glows('DoctorWarm', 0xFFD08A, .9, 1.6, 120, (0, -.035, RF + .75, 0))(lambda c: c.ball((0, 0, .28), (.34, .025, .34), 0))
@piece('window', 2.8, 3000, *[((a + b) / 2, 0, z, 0) for a, b, z, _ in E.panes], vox=.0025)
def _(c): sash(c, 1.70, 1.45, 3, .10, .24, WH); c.box((0, .105, .95), (1.7, .16, .055), WH, .02); casing(c, 1.70, 1.45, sage)
@piece('box', 2.2, 2600, *[((a + b) / 2, -.30, .56, 0) for a, b, _, _ in E.panes])
def _(c):
    c.box((0, 0, 0), (1.66, .32, .26), sage, .03); c.box((0, 0, .235), (1.72, .38, .05), sage, .02); rng = np.random.default_rng(4)
    for i in range(110): x = rng.uniform(-.76, .76); y = rng.uniform(-.13, .13); c.rod((x, y, .24), (x + rng.uniform(-.07, .07), y * 1.25, .33 + rng.uniform(0, .10)), .022, (GREEN, GREEN2, GREEN3)[i % 3], .008, k=.006)
    [c.ball((-.70 + .127 * i, -.15 - .02 * (i % 2), .31 + .03 * (i % 3)), .019, BERRY) for i in range(12)]; [c.ball((x, .02, .385), (.19, .12, .040), snowy, .03) for x in (-.5, .05, .55)]
@piece('porch', 3.4, 5200, (0, 0, 0, 0), vox=.0025)
def _(c):
    for g in (-1, 1): c.box((g * .60, .02, FL - .2), (.15, .30, 2.40), sage, .03); c.line([(g * .74, -.02, 2.22), (g * .74, -.30, 2.42), (g * .74, -.66, 2.62)], .045, sage); c.box((g * .74, -.42, 2.62), (.09, .82, .09), sage, .02)
    c.box((0, .02, 2.44), (1.38, .32, .16), sage, .035)
    for g in (-1, 1):
        with c.at((g * .52, -.42, 2.90), ay=g * 28): c.box((0, 0, -.03), (1.20, 1.0, .07), wood(SLATE[0], SLATE[1]), .02); c.box((0, .02, .03), (1.12, .92, .11), snowy, .05)
    c.slab([(-.84, 2.71), (.84, 2.71), (0, 3.13)], .06, WH, (0, -.80, 0), .02); c.P(lambda x, y, z: np.maximum(((x / .085) ** 2 + ((z - 2.87) / .085 - .75 * np.sqrt(np.abs(x) / .085)) ** 2 - 1) * .035, np.abs(y + .84) - .02), GREEN3, (-.10, .10, -.87, -.81, 2.76, 3.02), .004)
    steps(c, 1.04, FL)
@piece('door', 2.2, 2600, at_door(E), vox=.0026)
def _(c):
    w, h = 1.01, E.door[3] - FL - .025; q = wood(GREEN3, GREEN2, 6, .4); leaf(c, w, h, q, q, BRASS); c.box((0, 0, .26), (w - .1, .05, .66), q, .02); [c.box((g * .19, 0, .34), (.28, .07, .48), wood(GREEN, GREEN2), .025) for g in (-1, 1)]; c.box((0, 0, .9), (.045, .05, h - 1.0), GREEN3, .01)
@piece('sign', 3.4, 4600, (0, -.12, 3.62, 0))
def _(c): label(c, 3.3, .60, WH, [('DR. BRANDT', .22, .115, .21, GREEN2), ('FAMILY DOCTOR', .22, -.150, .135, GREEN3)], sage, .07, .04); c.P(lambda x, y, z: np.maximum((((x + 1.32) / .17) ** 2 + ((z + .05) / .17 - .75 * np.sqrt(np.abs(x + 1.32) / .17)) ** 2 - 1) * .06, np.abs(y + .065) - .03), GREEN3, (-1.52, -1.12, -.10, -.03, -.25, .26), .006)
piece('lamp', 1.4, 700, (.98, -.04, 2.0, 0, 1.2))(lambda c: lantern(c)); glows('DoctorLamp', 0xFFD79A, 2.4, 1.4, 60, (.98, -.04, 2.0, 0, 1.2))(lambda c: lantern_flame(c))
@piece('hours', 1.2, 900, (-1.02, -.07, 1.62, 0))
def _(c): label(c, .42, .56, GREEN2, [('HOURS', 0, .19, .055, CREAM), ('9 TO 5', 0, .07, .050, 0xF2CE5A), ('OR KNOCK', 0, -.05, .042, CREAM), ('LOUDLY', 0, -.14, .042, CREAM)], WH, .03, .015)
@piece('chimney', 2.6, 1700, (2.2, 5.6, RF + 1.0, 0))
def _(c): bricks(c, (0, 0, 0), (.60, .60, 1.65), (0xA5604A, 0x8E4E3C, 0xB56E56), 0xB8A790, .25, .12); c.box((0, 0, 1.63), (.76, .76, .11), stony(STONES[1], STONES[0]), .03); snowcap(c, -.34, .34, -.34, .34, 1.73, .13, .06, .015, 7)
piece('bush', 1.2, 900, *[(g * x, -.46, 0, 50 * x) for g in (-1, 1) for x in (1.65, 2.35, 3.05, 3.7)])(boxbush)
DRIFTS = drifts_at(X2, D); piece('drift', 3, 260, *DRIFTS)(drift)
VIEWS = {'front': ((0, -10, 2.3), (0, 0, 2.7)), 'left': ((-7, -7, 2.6), (0, 0, 2.4)), 'door': ((.6, -4.0, 1.9), (.2, 0, 1.9)), 'back': ((10, D + 8, 7), (0, D / 2, 2))}
if __name__ == '__main__': SHOP.build('clay_doctor', solids=lambda: drift_solids('DoctorDrifts-colonly', DRIFTS), door=swing(E), views=VIEWS, size=2048)
