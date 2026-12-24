"""
Maplewood Falls Fire Station, outside, in clay: two storeys of pale stone, a row of wood windows, a dark carved board, one red bay door shut and one
rolled up with the engine in it, lanterns, a chimney and a flag. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_fire.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

E, SHOP, WALL = outside('fire'); piece, glows = SHOP.piece, SHOP.glows; X2, D, FL, RF, FH = E.w / 2, E.d, E.FL, E.RF, E.FH
WD, WD2, RD, RD2 = 0x8A5C3A, 0x5E3A22, 0xB4342A, 0x84241C; wd, rd = wood(WD, WD2, 6, .4), wood(RD, RD2, 5, .4); BAY = (-1.90, 1.50, -.24, 3.40); WALL.front.append(BAY); UP = [(-5.15 + k * 2.06, 4.95) for k in range(6)]
@piece('stone', 12.5, 15000, (0, 0, 0, 0), vox=.0025, hide=lambda x, y, z, n: WALL.off(x, y) < -.02)
def _(c): WALL.skin(c, *coursed((0xDCCFB0, 0xCBBB98, 0xE6DBC0, 0xD0C2A4, 0xC4B48E), 0xA99C82, .62, .27, 0, .43, .036, .020, .022), -.25, lambda x, y: RF + .15 + 0 * x, RF + .2)
flat_roof(SHOP, E, wood(0xC9BB9A, 0xA8997A), .30)
@piece('cornice', 12.5, 4200, (0, 0, 0, 0), vox=.0025)
def _(c):
    st = stony(0xD6C9A8, 0xB8AA88); c.box((0, -.02, RF + .06), (E.w + .34, .40, .20), st, .04); c.box((0, -.02, RF - .10), (E.w + .18, .28, .17), st, .04); c.box((0, -.05, 4.36), (E.w + .14, .22, .14), st, .03); snowcap(c, -X2 - .12, X2 + .12, -.20, .16, RF + .25, .13, .06, .02, 3); snowcap(c, -X2 - .03, X2 + .03, -.15, -.02, 4.49, .06, .03, .01, 5)
@piece('board', 5.6, 4600, (-1.0, -.06, 3.98, 0))
def _(c): label(c, 5.3, .46, grain(0x4E3626, 0x34221A, 0, 30, .5), [('MAPLEWOOD FALLS FIRE STATION', 0, 0, .205, 0xE9C982)], wd, .07, .04)
@piece('upstairs', 2.0, 1500, *[(x, 0, z, 0) for x, z in UP])
def _(c): frames(c, [(-.55, .55, 0, 1.12)], wd, .11, -.08, .16); c.box((0, -.10, 0), (.07, .08, 1.12), WD, .015); c.box((0, -.10, .55), (1.1, .07, .05), WD, .012); c.box((0, -.09, -.13), (1.34, .22, .09), stony(0xD6C9A8, 0xB8AA88), .025); snowcap(c, -.60, .60, -.18, -.08, -.05, .06, .03, .01, 7)
glows('FireUpstairs', 0xFFCE8A, .8, 1.6, 40, *[(x, -.085, z + .02, 0) for i, (x, z) in enumerate(UP) if i not in (2, 5)])(lambda c: c.box((0, 0, 0), (1.06, .03, 1.08), 0, .01))
piece('dark', 1.6, 60, *[(UP[i][0], -.085, UP[i][1] + .02, 0) for i in (2, 5)])(lambda c: c.box((0, 0, 0), (1.06, .03, 1.08), 0x3A4654, .01))
def panel(c, y, z, w=3.36, h=.80, glass=False):   # one panel of a rolling door
    c.box((0, y, z + .01), (w, .07, h), rd, .02); n = 4
    for k in range(n): c.box(((k - (n - 1) / 2) * w / n, y - .028, z + .13), (w / n - .16, .05, h - .26), 0x34424E if glass else wood(RD2, 0x6A1C16), .02)
@piece('baydoor', 4, 4200, (-.20, .10, 0, 0))
def _(c): [panel(c, 0, FL + k * .835, 3.36, .835, k in (1, 2)) for k in range(4)]; c.box((0, -.05, FL + .30), (.30, .05, .05), IRON, .015)
@piece('bayopen', 4, 2200, (-4.0, .30, 0, 0))
def _(c): panel(c, 0, 3.14, 3.36, .30)
@piece('jambs', 9, 5200, (0, 0, 0, 0), vox=.0023)
def _(c):
    for a, b, z0, z1 in (E.gaps[0], BAY):
        for x in (a - .07, b + .07): c.box((x, .06, 0), (.20, .40, z1 + .06), wd, .03)
        c.box(((a + b) / 2, .06, z1 - .02), (b - a + .5, .42, .20), wd, .04)
    frames(c, [E.door, *E.panes], wd, .12, .05, .34); c.box((5.15, .07, 1.0), (.06, .12, 1.35), WD, .012); c.box((5.15, .07, 1.72), (1.2, .12, .05), WD, .012); snowcap(c, 4.5, 5.8, -.09, .02, .98, .07, .03, .01, 7)
    c.box((3.55, -.42, 2.62), (1.7, .95, .10), wd, .03); snowcap(c, 2.74, 4.36, -.85, .02, 2.71, .14, .06, .02, 4); [c.rod((x, -.80, 2.66), (x, -.02, 3.10), .018, IRON) for x in (2.85, 4.25)]
door(SHOP, E, rd, RD2, BRASS)
@piece('nums', 1.2, 500, (-4.0, -.17, 3.51, 0))
def _(c): c.ball((0, 0, 0), (.17, .04, .17), CREAM); c.text('1', (0, -.04, 0), .17, RD, .012)
@piece('num2', 1.2, 500, (-.20, -.17, 3.51, 0))
def _(c): c.ball((0, 0, 0), (.17, .04, .17), CREAM); c.text('2', (0, -.04, 0), .17, RD, .012)
LN = [(x, -.04, 2.45, 0, 1.5) for x in (-6.02, -2.10, 1.86, 2.62)]
piece('lamp', 1.4, 700, *LN)(lambda c: lantern(c)); glows('FireLamp', 0xFFD08A, 2.6, 1.4, 60, *LN)(lambda c: lantern_flame(c))
glows('FireRed', 0xFF4A3A, 2.4, 1, 120, (3.55, -.44, 2.60, 0))(lambda c: c.ball((0, 0, -.06), (.10, .10, .085), 0))
@piece('apron', 8, 900, (-2.1, -.55, 0, 0))
def _(c): c.box((0, 0, -.06), (7.9, 1.06, .085), stony(0x9A968E, 0x7C7870, 3, .4), .02); [c.box((g * 3.80, 0, .015), (.10, 1.0, .015), 0xE3B53A, .004) for g in (-1, 0, 1)]
@piece('chimney', 2.6, 1600, (4.6, 7.2, RF, 0))
def _(c): bricks(c, (0, 0, -.1), (.75, .75, 1.5), (0xA5604A, 0x8E4E3C, 0xB56E56), 0xB8A790, .27, .13); c.box((0, 0, 1.38), (.92, .92, .12), stony(STONES[1], STONES[0]), .03); snowcap(c, -.42, .42, -.42, .42, 1.49, .13, .06, .015, 7)
@piece('pole', 3.4, 1200, (-2.1, -.12, 5.0, 0))
def _(c): c.rod((0, 0, 0), (0, -1.0, 1.9), .035, wood(0xD8DADA, 0xA8ACAE)); c.ball((0, -1.02, 1.95), .06, BRASS); c.box((0, .02, -.12), (.16, .14, .24), IRON, .03)
@piece('flag', 1.8, 1500, (-2.1, -.12, 5.0, 0))
def _(c): c.P(lambda x, y, z: soft([np.abs(x - .035 * np.sin(y * 9 + z * 2)) - .012, np.abs(y + .58) - .40, np.abs(z - 1.22 - (-y - .58) * 1.2) - .32], .012), lambda x, y, z: np.where((np.abs(z - 1.22 - (-y - .58) * 1.2) < .12)[:, None], rgb(0xF1EDE2), rgb(RD)), (-.07, .07, -1.0, -.16, .38, 2.05), .003)
@piece('hydrant', 1.2, 1500, (6.0, -.62, 0, 0), block=True)
def _(c): r = wood(RD, RD2, 9, .5); c.cyl((0, 0, 0), .16, .06, r, .02); c.cyl((0, 0, .05), .11, .46, r, .02); c.lathe([(0, .5), (.14, .5), (.14, .54), (.10, .62), (0, .66)], r, r=.01); c.ball((0, 0, .69), .035, 0xE3B53A); [c.rod((g * .08, 0, .36), (g * .19, 0, .36), .052, 0xE3B53A) for g in (-1, 1)]; c.rod((0, -.08, .33), (0, -.19, .33), .065, 0xE3B53A); c.ball((0, 0, .70), (.12, .11, .055), snowy, .02)
piece('shrub', 1.2, 900, (5.15, -.50, 0, 20), (5.65 - 1.1, -.50, 0, 70))(boxbush)
DRIFTS = drifts_at(X2, D); piece('drift', 3, 260, *DRIFTS)(drift)
VIEWS = {'front': ((0, -13, 2.8), (0, 0, 3.0)), 'left': ((-10, -8, 2.6), (-2, 0, 2.6)), 'door': ((3.4, -4.6, 1.8), (3.8, 0, 1.8)), 'bay': ((-3.0, -5.2, 1.8), (-3.0, 0, 2.0)), 'back': ((13, D + 9, 9), (0, D / 2, 3))}
if __name__ == '__main__': SHOP.build('clay_fire', solids=lambda: drift_solids('FireDrifts-colonly', DRIFTS), door=swing(E), views=VIEWS, size=2048)
