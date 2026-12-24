"""
The record shop's outside in clay: plum boards, teal striped awnings, the sign in its neon, the big record on its arm, and the
bins on the sidewalk. The glass and the colliders are build_town.py's, on the same measurements; clay_front.py has the gabled
shop it shares with the hardware store (cottage), clay_shop.py explains how a shop in clay is built.
    blender -b --factory-startup --python blender/build_records.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

PLUM, PLUM2, TEAL, TEAL2, VINYL, VINYL2, CRATE, CRATE2 = 0x86608C, 0x64456B, 0x46A096, 0x2C746C, 0x262328, 0x3A363E, 0xB98A58, 0x80582F
COV_ = ((0xE0A23A, 0x2E4E6E), (0xD9534F, 0xF4E8D4), (0x4FA3A5, 0x1C1A1C), (0xF4E8D4, 0x6B4C6F), (0x7FA35A, 0xE0A23A), (0x2E4E6E, 0xD9534F))
OUTSIDE = Shop('RecordsOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
crate_ = grain(CRATE, CRATE2, 0, 50, .5)
def disc(c, r, th, label, y=0.0):   # a record facing the street
    c.P(lambda x, Y, z: soft([np.hypot(x, z) - r + .012, np.abs(Y - y) - th / 2 + .012], .012) + .0035 * r / .2 * ss(np.abs(np.sin(np.hypot(x, z) / r * 42)), .5, 1) * (np.hypot(x, z) > r * .40), lambda x, Y, z: mix(paint(len(x), VINYL), 0x6E6878, .55 * ss(np.sin(np.arctan2(z, x) * 2 + .6), .80, 1)), (-r, r, y - th, y + th, -r, r), .003)
    if label: c.P(lambda x, Y, z: soft([np.hypot(x, z) - r * .32, np.abs(Y - y) - th / 2 - .002], .008), label, (-r * .4, r * .4, y - th, y + th, -r * .4, r * .4), .003); c.ball((0, y - th / 2 - .010, 0), (r * .05, .008, r * .05), VINYL, .002)
def emblem(c): disc(c, .225, .05, TEAL)
cottage(OUTSIDE, 'Records', (PLUM, PLUM2, 0xA07A9A), CREAM, TEAL, 0x7A4A34, 'RECORDS', emblem)
@glows('RecordsNeon', 0x5FE0D2, 2.4, 3.2, 700, (0, -.17, CH_ + .33, 0))
def _(c): w = 1.61; c.line([(-w, 0, .20), (-w, 0, -.36), (-w + .05, 0, -.41), (w - .05, 0, -.41), (w, 0, -.36), (w, 0, .20)], .019, 0, n=3)
@piece('step', 2.6, 700, (0, 0, 0, 0))
def _(c): c.box((0, -.28, -.12), (1.7, .52, .22), stony(STONES[0], STONES[1], 9, .6), .04, .01, .006); doormat(c, -.26, .095, .8, 0x4A4550, TEAL2); c.ball((-.72, -.40, .10), (.15, .11, .035), snowy, .03); c.ball((.74, -.34, .10), (.12, .13, .03), snowy, .03)
@piece('awning', 3, 3000, *[((a + b) / 2, 0, 0, 0) for a, b, _, _ in CWIN], vox=.0025)
def _(c): awning(c, -.82, .82, 2.72, 2.32, .78, 7, TEAL, CREAM, .19, .55); icicles(c, -.7, .8, -.79, 2.18, .36, .03, .13, .018, 7)

# ---------------------------------------------------------------- the big record on its arm
RX, RY_, RZ_ = CW + .75, .55, 2.3
@piece('record', 2.4, 3400, (RX, RY_, RZ_, 0))
def _(c):
    disc(c, .56, .085, None); c.box((-.36, 0, .62), (.82, .05, .05), IRON, .015); c.rod((0, 0, .54), (0, 0, .66), .018, IRON); c.line([(-.72, 0, .28), (-.60, 0, .50), (-.30, 0, .61)], .016, IRON); c.box((-.74, 0, .20), (.05, .10, .50), IRON, .015)
    c.P(lambda x, y, z: soft([np.abs(np.hypot(x, z) - .575) - .012, np.abs(y) - .030, .36 + .03 * np.sin(x * 9) - z], .025), snowy, (-.50, .50, -.07, .07, .28, .64), .02); c.box((-.34, 0, .665), (.70, .07, .035), snowy, .017, .01, .005)
@glows('RecordsLabel', 0x4FC2B8, 1.6, 2.4, 600, (RX, RY_, RZ_, 0))
def _(c): c.P(lambda x, y, z: np.maximum(soft([np.hypot(x, z) - .165, np.abs(y) - .042], .012), .028 - np.hypot(x, z)), 0, (-.19, .19, -.07, .07, -.19, .19), .002)
@piece('notes', 1.6, 700, (-.88, -.055, 2.72, 6), (.90, -.055, 2.66, -4))
def _(c):   # new: brass notes either side of the lantern
    b = wood(BRASS, 0x9C6E2C, 20)
    for x, z in ((-.09, -.12), (.09, -.08)): c.ball((x, -.02, z), (.055, .030, .042), b); c.rod((x + .045, -.02, z), (x + .045, -.02, z + .27), .014, b)
    c.slab([(-.055, .11), (.145, .15), (.145, .21), (-.055, .17)], .035, b, (0, -.02, 0), .006)

# ---------------------------------------------------------------- posters and sleeves taped inside the panes
def cover(c, w, h, k, th=.014):
    bg, fg = COV_[k % 6]; c.box((0, 0, -h / 2), (w, th, h), bg, .006); y = -th / 2 - .002
    if k % 3 == 0: c.ball((0, y, h * .10), (w * .27, .008, w * .27), fg, .002); c.ball((0, y - .006, h * .10), (w * .10, .006, w * .10), bg, .002)
    elif k % 3 == 1: [c.box((0, y, -h * .10 + j * h * .15), (w * (.70 - .16 * j), .012, h * .08), fg, .004) for j in range(3)]
    else: c.slab([(0, .30 * h), (.30 * w, -.05 * h), (-.30 * w, -.05 * h)], .012, fg, (0, y, 0), .004)
    c.box((0, y, -h * .40), (w * .62, .010, h * .07), fg, .003)
for g in (-1, 1):
    @piece('posters%d' % (g > 0), 1.8, 1000, ((-1.9 if g < 0 else 1.9), CT / 2 + .03, .86, 0))
    def _(c, g=g):
        for k, (u, w, h, a) in enumerate(((-.36, .40, .52, 2), (.20, .30, .34, -2), (.50, .20, .30, 1))):
            with c.at((u, 0, .02 + h / 2), ay=a): cover(c, w, h, k + (g > 0) * 3)

# ---------------------------------------------------------------- on the sidewalk
def sleeves(c, w, d, z, n, seed):   # records stood in a box, each leaning its own way
    rng = np.random.default_rng(seed)
    for k in range(n):
        a = rng.uniform(-9, 9); q = COV_[int(rng.integers(6))][k % 2]; h = .30 + rng.uniform(0, .02)
        with c.at((-w / 2 + (k + .5) * w / n, 0, z), ay=a): c.box((0, 0, 0), (min(w / n * .75, .030), d, h), wood(q, mixhex(q, .8), 20), .005); c.box((0, 0, h - .045), (min(w / n * .8, .032), d * .5, .016), CREAM if k % 2 else VINYL, .003)
@piece('bin', 2.4, 4300, (-2.2, -.84, 0, 0), block=True)
def _(c):   # the dollar bin on its trestle
    for x in (-.45, .45): [c.rod((x, g * .18, .60), (x, g * .24, .02), .028, crate_) for g in (-1, 1)]; c.box((x, 0, .24), (.04, .42, .05), crate_, .012)
    c.box((0, 0, .58), (1.10, .56, .05), crate_, .015)
    for y in (-.225, .225): [c.box((0, y, .64 + k * .115), (1.02, .030, .10), crate_, .012) for k in range(2)]
    for x in (-.50, .50): [c.box((x, 0, .64 + k * .115), (.030, .46, .10), crate_, .012) for k in range(2)]
    c.box((0, 0, .63), (.98, .42, .03), CRATE2, .005); sleeves(c, .92, .32, .66, 21, 4); c.box((0, -.250, .655), (.44, .020, .15), 0xF4E8D4, .008); c.text('1 COIN', (0, -.264, .73), .070, 0xB8322B, .008)
    for x, a in ((-.40, .10), (.38, .11)): c.ball((x, -.20, .885), (a, .05, .022), snowy, .012)
@piece('box', 1.7, 2300, (-1.28, -.92, 0, 9), block=True)
def _(c):   # a carton of the ones nobody wants yet
    k = wood(0xCFAA70, 0xA07C46, 9, .5); c.box((0, 0, 0), (.46, .36, .025), k, .008)
    for g in (-1, 1): c.box((0, g * .17, 0), (.46, .020, .30), k, .008); c.box((g * .22, 0, 0), (.020, .36, .30), k, .008)
    for g in (-1, 1):
        with c.at((0, g * .18, .30), ax=g * -118):
            c.box((0, 0, 0), (.45, .016, .15), k, .006)
            if g < 0:
                with c.at((0, .008, .080), ax=180): c.text('FREE', (0, 0, 0), .085, 0x5A3A22, .006)
    sleeves(c, .40, .30, .03, 11, 9)
@piece('boombox', 1.6, 2700, (1.30, -.90, 0, -8), block=True)
def _(c):   # new: a boombox playing to the street from a milk crate
    t = wood(TEAL, TEAL2, 10, .4)
    for y in (-.15, .15): [c.box((0, y, .01 + k * .10), (.36, .022, .075), t, .010) for k in range(3)]
    for x in (-.17, .17): [c.box((x, 0, .01 + k * .10), (.022, .32, .075), t, .010) for k in range(3)]
    for x in (-.165, .165): [c.box((x, y, 0), (.035, .035, .31), t, .010) for y in (-.145, .145)]
    c.box((0, 0, .285), (.34, .30, .02), TEAL2, .006); r = wood(0xD9534F, 0xA8322E, 10, .4); c.box((0, 0, .31), (.56, .15, .29), r, .030)
    for g in (-1, 1): c.P(lambda x, y, z, g=g: soft([np.hypot(x - g * .175, z - .43) - .080, np.abs(y + .078) - .008], .012), VINYL, (g * .175 - .1, g * .175 + .1, -.10, -.05, .33, .53), .002); c.torus((g * .175, -.092, .43), .085, .012, CREAM, axis=1); c.ball((g * .175, -.090, .43), (.034, .020, .034), VINYL2, .004)
    c.box((0, -.078, .36), (.13, .022, .085), 0x2A2628, .008); [c.torus((x, -.090, .405), .017, .006, CREAM, axis=1) for x in (-.03, .03)]
    c.box((0, -.078, .53), (.44, .016, .035), CREAM, .006); [c.box((-.13 + k * .052, -.088, .470), (.036, .020, .026), (CREAM, TEAL, 0xE0A23A)[k % 3], .006) for k in range(6)]
    c.line([(-.24, 0, .59), (-.23, 0, .68), (.23, 0, .68), (.24, 0, .59)], .016, VINYL2, n=4); c.rod((.20, .05, .59), (.34, .06, .92), .006, ZINC_, .004); c.ball((.34, .06, .92), .011, ZINC_); c.box((-.05, .0, .597), (.30, .11, .022), snowy, .011, .006, .006)
ZINC_ = 0xB4BBBF
@piece('board', 1.7, 1900, (2.35, -1.5, 0, 6), block=True)
def _(c):
    def art(c):
        with c.at((0, -.012, .30)): disc(c, .085, .014, 0xD9534F)
    chalkboard(c, [('NEW IN', .765, .066, CREAM), ('WINTER LOFI', .665, .044, 0x8FD8CE), ('ALSO TAPES', .575, .042, 0xF2B8C0)], art, (0x7A4A34, 0x4E2C1E))

def solids(): return drift_solids('RecordsDrifts-colonly', CDRIFTS)
VIEWS = {'front': ((.3, -7.6, 2.4), (.2, 0, 2.3)), 'left': ((-6.4, -5.2, 2.8), (-.3, 0, 1.9)), 'right': ((7.0, -5.0, 2.8), (.8, 1, 2.0)), 'bin': ((-1.8, -2.9, 1.5), (-1.8, -.5, .7)),
    'goods2': ((1.7, -3.2, 1.4), (1.8, -.6, .7)), 'name': ((0, -4.4, 4.0), (0, 0, 3.6)), 'door': ((0, -2.6, 1.6), (0, .2, 1.4)), 'record': ((4.4, -1.8, 2.3), (3.6, .5, 2.4)), 'back': ((6, 11, 5), (0, 3, 2))}
if __name__ == '__main__': OUTSIDE.build('clay_records', solids=solids, door=CLEAF, views=VIEWS)
