"""
Loose Strings Music, outside, in clay: plum brick under a stepped parapet, a mustard sign with a guitar as long as a car leaning across it, a striped
awning, the best of the stock in the window and a neon guitar over it. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_music.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
import clay_music as M

E, SHOP, WALL = outside('music'); piece, glows = SHOP.piece, SHOP.glows; X2, D, FL, RF, FH = E.w / 2, E.d, E.FL, E.RF, E.FH
PLUM, PLUM2, MUST, MUST2, TEAL, TEAL2 = 0x5B3A5E, 0x3E2742, 0xE3A83A, 0xB47A22, 0x2F7F80, 0x1F5A5E; teal = wood(TEAL, TEAL2, 6, .4); must = wood(MUST, MUST2, 5, .3)
BR = ((0x7A4A52, 0x68404C, 0x8A5658, 0x704650), 0xB9A79E); brick = coursed(*BR, .34, .13)
top = lambda x, y: np.where(y < .26, FH + .55 * ss(3.05 - np.abs(x), -.04, .04), RF + .15)
@piece('brick', 12, 13000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (WALL.off(x, y) < -.02) & (z < RF))
def _(c): WALL.skin(c, *brick, -.25, top, FH + .6)
@piece('parapet', 10, 1500, (0, 0, 0, 0), vox=.0028)
def _(c): [c.box((x, .12, z0), (w, .20, z1 - z0), of(lambda x, y, z: brick[1](x, z), 'stone'), .02) for x, w, z0, z1 in ((0, 2 * X2 - .06, RF - .1, FH - .01), (0, 6.02, FH - .02, FH + .53))]
flat_roof(SHOP, E, wood(0x8E8A84, 0x6E6A64), .30)
@piece('coping', 10, 3000, (0, 0, 0, 0), vox=.0026)
def _(c):
    s = stony(0xD8CDB8, 0xB0A48E)
    for x, w, z in ((0, 6.30, FH + .53), (-4.10, 2.05, FH - .02), (4.10, 2.05, FH - .02)): c.box((x, .11, z), (w, .42, .13), s, .03); snowcap(c, x - w / 2 + .05, x + w / 2 - .05, -.08, .30, z + .15, .11, .05, .025, 4)
    c.box((0, -.03, 2.98), (2 * X2 + .06, .16, .10), s, .02); icicles(c, -4.9, -3.2, -.07, FH - .02, .41, .06, .20, .026, 5); icicles(c, 3.2, 4.9, -.07, FH - .02, .37, .06, .22, .026, 8)
# ---------------------------------------------------------------- the sign
SY, SZ = -.12, 4.12
@piece('sign', 8, 3200, (0, 0, 0, 0), vox=.0022)
def _(c): c.box((.55, SY + .02, SZ - .62), (7.5, .16, 1.24), teal, .05); c.box((.55, SY - .06, SZ - .53), (7.30, .08, 1.06), must, .04); [c.box((.55, SY - .10, SZ + z), (7.0, .03, .035), TEAL, .01) for z in (-.45, .42)]
@piece('words', 6, 5600, (0, 0, 0, 0), vox=.0018)
def _(c): c.text('LOOSE STRINGS', (.72, SY - .12, SZ + .12), .56, wood(PLUM, PLUM2, 9, .3), .05); c.text('GUITARS + DRUMS + LESSONS', (.72, SY - .11, SZ - .28), .185, 0xA8322C, .025)
@piece('bigguitar', 4, 9000, (-3.30, SY - .13, 3.42, 0, 1.0), vox=.0016)   # as long as a car, its neck up past the parapet
def _(c):
    with c.at((0, 0, 0), ay=-14):
        s = 2.35; k = _Scaled(c, s); M.electric(k, 'strat', (0xE2543A, 0x7E1E22), CREAM, M.MAPLE, M.MAPLE, .055)
class _Scaled:   # the same guitar, s times as big
    def __init__(k, c, s): k.c, k.s = c, s
    def __getattr__(k, n):
        return getattr(Clay, n).__get__(k)
    def at(k, t=(0, 0, 0), ax=0, ay=0, az=0): return k.c.at(tuple(v * k.s for v in t), ax, ay, az)
    def P(k, d, col, box, kk=.003, **q): s = k.s; col = dress(col, box); kk = q.get('k', kk); k.c.P(lambda x, y, z: d(x / s, y / s, z / s) * s, lambda x, y, z: col(x / s, y / s, z / s), tuple(v * s for v in box), kk * s)
GN = [(x, -.02, 4.98, 0) for x in (-1.0, 1.4, 3.6)]
piece('gooseneck', 1.6, 1300, *GN)(lambda c: gooseneck(c, TEAL)); glows('MusicLamp', 0xFFE2A8, 2.4, 1.2, 120, *GN)(lambda c: c.ball((0, -.44, -.035), (.085, .085, .075), 0))
# ---------------------------------------------------------------- the front
@piece('awning', 6.4, 4200, (0, 0, 0, 0), vox=.0024)
def _(c): awning(c, -4.70, 1.58, 3.30, 2.86, .95, 17, PLUM, CREAM, .20, .55); icicles(c, -4.5, 1.4, -.96, 2.70, .47, .04, .14, .018, 3)
@piece('front', 9, 5600, (0, 0, 0, 0), vox=.0024)
def _(c):
    frames(c, [*E.panes, E.door], teal, .095, .09, .26); [c.box((x, .06, .45), (.15, .30, 2.42), teal, .02) for x in (-2.56, -.56)]
    c.box((-1.56, -.02, -.05), (6.25, .16, .52), teal, .03); panels(c, -4.6, 1.48, 6, -.10, .06, .34, TEAL, TEAL2); c.box((-1.56, -.06, .44), (6.4, .30, .08), stony(0xD8CDB8, 0xB0A48E), .02)
    c.box((3.45, .00, 2.46), (1.24, .30, .40), teal, .03); c.text('OPEN LATE', (3.45, -.155, 2.67), .105, CREAM, .010); c.box((3.45, -.05, -.05), (1.3, .40, .10), stony(STONES[1], STONES[0]), .03)
door(SHOP, E, teal, must, BRASS)
# ---------------------------------------------------------------- the window: neon, bills, and what everybody stops to look at
@piece('neonback', 1.9, 700, (-3.56, .26, 1.98, 0))
def _(c): [c.rod((x, 0, .52), (x, 0, .80), .006, IRON) for x in (-.55, .55)]; [c.box((x, .015, -.02), (.05, .03, .05), IRON, .008) for x in (-.5, .5)]
def ngt(c, r=.017):
    with c.at((-.05, 0, 0), ay=62):
        P = [(-.07, .10), (-.115, .02), (-.075, -.06), (-.135, -.14), (-.15, -.26), (-.07, -.345), (.07, -.345), (.15, -.26), (.135, -.14), (.075, -.06), (.115, .02), (.07, .10)]
        c.line([(x, 0, z) for x, z in P], r, 0, n=5)
glows('MusicNeonA', 0xFF5A9A, 2.6, 1.9, 1200, (-3.56, .24, 2.02, 0))(ngt)
glows('MusicNeonB', 0x4FE0E0, 2.4, 1.9, 900, (-3.56, .24, 2.02, 0))(lambda c: c.at((-.05, 0, 0), ay=62).__enter__() and [c.line([(x, 0, .10), (x, 0, .52), (x * 2.1, 0, .56), (x * 2.1, 0, .70)], .014, 0, n=3) for x in (-.025, .025)] + [c.torus((0, 0, -.12), .055, .013, 0, axis=1)])
glows('MusicNeonC', 0xFFD45A, 2.2, 1.6, 700, (.44, .24, 2.42, 0))(lambda c: c.text('PLAY', (0, 0, 0), .30, 0, .014))
BILLS = (('BAND', 'WANTED', 0xE3A83A, -2.10, 1.0), ('LESSONS', '5 COINS', 0x4FA3A5, -.98, 1.0), ('BARN', 'DANCE SAT', 0xD9534F, 1.02, .98))
for k, (a, b, q, x, z) in enumerate(BILLS): piece('bill%d' % k, 1, 650, (x, .070, z, 0))(lambda c, a=a, b=b, q=q: (c.box((0, 0, -.20), (.44, .012, .40), wood(q, INK, 9, .12), .004), c.text(a, (0, -.007, .09), .088 if len(a) < 6 else .066, CREAM, .006), c.text(b, (0, -.007, -.02), .056 if len(b) < 8 else .046, INK, .005), [c.box((-.13 + i * .052, -.007, -.17), (.026, .006, .06 + .03 * (i % 3)), CREAM, .002) for i in range(6)]))
# ---------------------------------------------------------------- the pavement
@piece('board', 1.4, 1600, (2.30, -.80, 0, -12), block=True)
def _(c): chalkboard(c, [('COME IN', .70, .076, CREAM), ('AND PLAY', .57, .066, 0xF2C53A), ('SOMETHING', .45, .054, CREAM), ('WE LIKE NOISE', .30, .038, 0x9FD0D0)], frame=(TEAL, TEAL2))
@piece('crate', 1.4, 2200, (4.50, -.48, 0, 8), block=True)
def _(c): crate(c, .62, .46, .36); [c.box((-.24 + i * .043, 0, .05), (.030, .38, .40 + .02 * (i % 3)), (0xD9534F, 0x34587E, 0xE8AE44, CREAM, 0x4FA3A5, PLUM)[i % 6], .004) for i in range(12)]; c.box((0, -.25, .10), (.44, .012, .17), CREAM, .004); c.text('FREE', (0, -.258, .185), .10, 0xA8322C, .007)
piece('bush', 1.6, 2400, (-4.55, -.62, 0, 0), block=True)(boxbush)
piece('mat', 1.8, 300, (3.45, -.62, .012, 0))(lambda c: c.box((0, 0, 0), (1.10, .62, .022), checks(PLUM, MUST, .155, CREAM, .010), .008))
piece('lantern', 1.2, 900, (2.55, -.02, 2.30, 0), (4.42, -.02, 2.30, 0))(lambda c: lantern(c)); glows('MusicLantern', 0xFFC873, 2.6, 1.2, 60, (2.55, -.02, 2.30, 0), (4.42, -.02, 2.30, 0))(lambda c: lantern_flame(c))
DRIFTS = drifts_at(X2, D); piece('drift', 3, 260, *DRIFTS)(drift)
VIEWS = {'front': ((-1.0, -10.5, 2.2), (-.1, 0, 2.7)), 'left': ((-7.0, -6, 2.4), (-1.5, 0, 2.4)), 'sign': ((-2.4, -4.6, 3.6), (-1.6, 0, 4.0)), 'window': ((-2.0, -3.4, 1.7), (-1.8, 0, 1.5)), 'right': ((4.6, -4.4, 1.8), (2.4, 0, 1.7)), 'back': ((11, D + 8, 7), (0, D / 2, 2))}
if __name__ == '__main__': SHOP.build('clay_music', solids=lambda: drift_solids('MusicDrifts-colonly', DRIFTS), door=swing(E), views=VIEWS, size=2048)
