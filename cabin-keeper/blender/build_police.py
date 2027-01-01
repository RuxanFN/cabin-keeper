"""
Maplewood Falls Police Department, outside, in clay: a low brown office with a flat roof, a portico with its cream letters over red wood doors, brick
steps, a flag, a round stone, and the blue 4x4 parked beside it. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_police.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

E, SHOP, WALL = outside('police'); piece, glows = SHOP.piece, SHOP.glows; X2, D, FL, RF, FH = E.w / 2, E.d, E.FL, E.RF, E.FH
BRN, BRN2, TRIM, TRIM2, REDW, REDW2 = 0x8A7A5A, 0x695B40, 0x5E4632, 0x42301F, 0x9A4630, 0x6E2E1E; trim, redw = wood(TRIM, TRIM2, 5, .4), grain(REDW, REDW2, 2, 30, .5); BR = ((0x9C4E3A, 0x86402E, 0xAE5E46, 0x924836), 0xB0A08A)
bw = .24; jo = lambda u: np.abs(u / bw % 1 - .5) * bw
@piece('siding', 12, 9000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: WALL.off(x, y) < -.02)
def _(c): WALL.skin(c, lambda u, z: .045 - .026 * (1 - ss(bw / 2 - jo(u), .004, .026)), rows(lambda u, z: mix(mix(paint(len(u), BRN), BRN2, .4 * hash2(np.floor(u / bw), 3)), BRN2, .8 * (1 - ss(bw / 2 - jo(u), .004, .018))), 0, bw, True), .30, lambda x, y: RF + .05 + 0 * x, RF + .1)
@piece('footing', 12, 6000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: WALL.off(x, y) < -.02)
def _(c): WALL.skin(c, *coursed(*BR, .30, .12, -.3), -.3, lambda x, y: .34 + 0 * x, .36)
@piece('roof', 12, 7000, (0, 0, 0, 0), vox=.0026)
def _(c): c.box((0, D / 2, RF - .02), (E.w + 1.1, D + 1.1, .16), trim, .03); c.box((0, D / 2, RF + .10), (E.w + 1.3, D + 1.3, .26), wood(0x7A6248, TRIM), .04); snowcap(c, -X2 - .55, X2 + .55, -.55, D + .55, RF + .36, .24, .11, .05, 1.3); icicles(c, -X2 - .4, X2 + .5, -.62, RF + .13, .41, .08, .30, .032, 8)
@piece('portico', 5.6, 7000, (0, 0, 0, 0), vox=.0024)
def _(c):
    b = coursed(*BR, .26, .10); q = of(lambda x, y, z: b[1](np.where(np.abs(x) > 2.0, y, x), z), 'stone')
    c.box((0, -.70, -.3), (4.5, 1.40, FL + .3), q, .02); c.box((0, -1.55, -.3), (4.1, .34, .54), q, .02); c.box((0, -1.87, -.3), (4.1, .34, .42), q, .02)
    for g in (-1, 1): bricks(c, (g * 2.0, -1.12, FL - .02), (.42, .42, 1.0), *BR, .22, .10); c.box((g * 2.0, -1.12, FL + .97), (.52, .52, .07), stony(STONES[2], STONES[0]), .02); c.box((g * 2.0, -1.12, FL + 1.0), (.24, .24, 1.75), trim, .03); snowcap(c, *sorted((g * 1.76, g * 2.24)), -1.36, -.90, FL + 1.03, .05, .02, .008, 9)
    c.box((0, -.78, 3.05), (4.8, 1.60, .16), trim, .03); c.box((0, -.80, 3.18), (5.0, 1.72, .84), wood(0x7A6248, TRIM), .05); c.box((0, -1.665, 3.26), (4.6, .05, .66), grain(TRIM, TRIM2, 0, 30, .5), .02); snowcap(c, -2.45, 2.45, -1.62, .0, 4.02, .20, .09, .03, 2.4); icicles(c, -2.3, 2.4, -1.63, 3.20, .37, .08, .22, .028, 3)
@piece('words', 4.6, 4600, (0, -1.695, 0, 0))
def _(c): c.text('MAPLEWOOD FALLS', (0, 0, 3.75), .235, CREAM, .022, wall=.005); c.text('POLICE DEPARTMENT', (0, 0, 3.42), .235, CREAM, .022, wall=.005)
@piece('star', 1.1, 900, (-2.02, -1.70, 3.59, 0), (2.02, -1.70, 3.59, 0))
def _(c): c.slab([(r * math.sin(k * tau / 12), r * math.cos(k * tau / 12)) for k in range(12) for r in (.20 if k % 2 == 0 else .115,)], .04, wood(0xE0B048, 0xA87A28), r=.012); c.ball((0, -.02, 0), (.070, .022, .070), wood(0xE8C46A, 0xB98A34))
@piece('windows', 11, 6500, (0, 0, 0, 0), vox=.0023)
def _(c):
    frames(c, [*E.panes, E.door], wood(REDW, REDW2, 8, .4), .10, .07, .24)
    for a, b, z0, z1 in E.panes[2:]:
        for k in (1, 2): c.box((a + (b - a) * k / 3, .07, z0), (.06, .12, z1 - z0), REDW, .015)
        c.box(((a + b) / 2, .15, z1 - .40), (b - a - .06, .03, .38), shade(0xD9BF8E, 0xBFA26E, 9, .4), .008); snowcap(c, a - .04, b + .04, -.08, .04, z0 - .01, .07, .03, .012, 7)
    for a, b, z0, z1 in E.panes[:2]: c.box(((a + b) / 2, .07, z0 + .60), (b - a, .10, .05), REDW, .012); c.box(((a + b) / 2, .07, z0 + 1.2), (b - a, .10, .05), REDW, .012); c.box(((a + b) / 2, -.02, .36), (b - a + .1, .12, .40), redw, .02)
@piece('door', 2.3, 2600, at_door(E), vox=.0026)
def _(c):
    w, h = E.door[1] - E.door[0] - .03, E.door[3] - FL - .025; leaf(c, w, h, redw, redw, BRASS); c.box((0, 0, .28), (w - .1, .045, .32), redw, .02)
    [c.box((0, 0, z), (w - .1, .05, .045), REDW, .01) for z in (1.02, 1.55)]; c.box((0, 0, .5), (.045, .05, h - .55), REDW, .01)
LAMP = [(g * .92 * 2.17, -1.12 - .16, 2.62, 0) for g in (-1, 1)]
@piece('lamps', 1.2, 700, *LAMP)
def _(c): c.box((0, .05, -.10), (.09, .10, .16), IRON, .02); c.rod((0, .03, 0), (0, -.10, -.02), .016, IRON); c.lathe([(0, .13), (.05, .13), (.08, .10), (0, .10)], IRON, (0, -.12, 0), .008); c.cyl((0, -.12, -.14), .055, .03, IRON)
glows('PoliceLamp', 0x5AA8FF, 2.6, 1.2, 160, *LAMP)(lambda c: c.ball((0, -.12, -.01), (.105, .105, .115), 0))
@piece('pole', 6.5, 2600, (3.35, -1.35, 0, 0), block=True)
def _(c): c.cyl((0, 0, -.1), .22, .22, stony(STONES[0], STONES[1]), .03); c.rod((0, 0, 0), (0, 0, 6.2), .045, wood(0xD8DADA, 0xA8ACAE), .030); c.ball((0, 0, 6.26), .075, BRASS)
@piece('flag', 2, 1600, (3.35, -1.35, 5.45, 0))
def _(c): c.P(lambda x, y, z: soft([np.abs(x - .62) - .57, np.abs(y - .06 * np.sin(x * 6.5)) - .012, np.abs(z + .06 * x) - .37], .012), lambda x, y, z: np.where((np.abs(z + .06 * x) < .15)[:, None], rgb(0xF1EDE2), rgb(0x2F6B45)), (.03, 1.22, -.08, .08, -.50, .42), .003); c.slab([(0, .13), (.05, .03), (.13, .04), (.07, -.03), (.09, -.10), (.012, -.07), (.012, -.14), (-.012, -.14), (-.012, -.07), (-.09, -.10), (-.07, -.03), (-.13, .04), (-.05, .03)], .05, RED, (.60, .06 * math.sin(.6 * 6.5), -.036), .004)
@piece('stone', 1.6, 900, (-3.35, -1.15, 0, 0), block=True)
def _(c): c.ball((0, 0, .26), (.42, .36, .36), stony(0x9A948A, 0x76716A, 5, .6), lump=.02, f=7); c.ball((0, .02, .57), (.30, .26, .07), snowy, .03)
@piece('hedge', 1.2, 900, *[(x, -.48, 0, 40 * i) for i, x in enumerate((-5.3, -4.6, -3.9 + .0, 4.3, 5.0, 5.6))])
def _(c): boxbush(c)
@piece('truck', 5.0, 9000, (-7.85, 2.35, 0, 0), vox=.0023, block=True)
def _(c):   # its nose to the street
    N, N2, W = 0x2E4F7E, 0x203A60, 0xEDE9DE; blue = wood(N, N2, 3, .35); L2, HW = 2.10, .88
    arch = lambda y, z: np.minimum.reduce([np.hypot(y - q, z - .42) - .47 for q in (-1.32, 1.28)])
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .74), (HW, L2, .34), .10), -np.maximum(arch(y, z), .52 - np.abs(x)), .03), lambda x, y, z: np.where(((np.abs(z - .83) < .075) & (np.abs(y) < 1.95) & (np.abs(x) > .7))[:, None], rgb(W), blue(x, y, z)), (-HW - .02, HW + .02, -L2 - .02, L2 + .02, .38, 1.10), .01)
    c.box((0, -1.30, 1.02), (1.62, 1.50, .12), blue, .05); cab = lambda z: .10 * ss(z, 1.05, 1.75); c.P(lambda x, y, z: smax(smax(np.abs(x) - .82 + cab(z), np.maximum(-.62 + 1.9 * cab(z) - y, y - 2.02 + .5 * cab(z)), .06), np.maximum(1.0 - z, z - 1.80), .06), lambda x, y, z: np.where((z > 1.68)[:, None], rgb(W), blue(x, y, z)), (-.84, .84, -.64, 2.04, 1.0, 1.82), .01)
    gl = 0x2A3440; c.P(lambda x, y, z: soft([np.abs(x) - .64, np.abs(y + .62 - 1.9 * cab(z)) - .018, np.abs(z - 1.40) - .22], .03), gl, (-.68, .68, -.68, -.2, 1.14, 1.66), .004)
    for g in (-1, 1): [c.P(lambda x, y, z, a=a, b=b, g=g: soft([np.abs(g * x - .825 + cab(z)) - .014, np.abs(y - a) - b, np.abs(z - 1.40) - .20], .04), gl, (*sorted((g * .68, g * .86)), a - b - .02, a + b + .02, 1.16, 1.64), .004) for a, b in ((.13, .36), (1.12, .52))]
    c.box((0, 1.985, 1.20), (1.12, .04, .40), gl, .04)
    for y, z in ((-2.14, .44), (2.14, .44)): c.box((0, y, z), (1.72, .14, .16), CHROME, .04)
    c.box((0, -2.10, .68), (1.40, .05, .30), IRON, .03); [c.box((0, -2.125, .73 + k * .08), (.90, .02, .03), CHROME, .008) for k in range(3)]
    for g in (-1, 1): c.ball((g * .58, -2.12, .83), (.125, .05, .125), 0xFFF3D0); c.torus((g * .58, -2.12, .83), .125, .018, CHROME, axis=1); c.box((g * .74, 2.10, .70), (.12, .04, .24), 0xC2362C, .02); c.box((g * .95, -.42, 1.12), (.14, .05, .16), IRON, .03)
    [wheel(c, (g * .76, y, .40), .40, .27) for g in (-1, 1) for y in (-1.32, 1.28)]; c.box((0, .35, 1.79), (1.16, .26, .05), IRON, .02)
    snowcap(c, -.60, .60, .62, 1.75, 1.79, .09, .04, .015, 5); snowcap(c, -.62, .62, -1.90, -.85, 1.13, .06, .03, .012, 5); [c.rod((g * .30, -2.20, .30), (g * .30, -2.20, .95), .022, IRON) for g in (-1, 1)]; c.rod((-.45, -2.20, .92), (.45, -2.20, .92), .022, IRON)
@piece('trucksign', 1.8, 1100, (-7.85 - .895, 2.42, .83, -90), (-7.85 + .895, 2.42, .83, 90))
def _(c): c.text('POLICE', (.15, 0, 0), .105, 0x24446E, .012, wall=.015); c.slab([(r * math.sin(k * tau / 10), r * math.cos(k * tau / 10)) for k in range(10) for r in (.15 if k % 2 == 0 else .062,)], .024, wood(0xE0B048, 0xA87A28), (-.42, 0, 0), .006)
for g, n, q in ((-1, 'PoliceRed', 0xFF4A3A), (1, 'PoliceLamp', 0x5AA8FF)): glows(n, q, 1.4, 1.5, 120, (-7.85 + g * .29, 2.70, 1.83, 0))(lambda c: c.box((0, 0, 0), (.50, .22, .13), 0, .04))
DRIFTS = [d for d in drifts_at(X2, D) if d[0] > -X2 or d[1] > 5]; piece('drift', 3, 260, *DRIFTS)(drift)
VIEWS = {'front': ((-1.5, -12, 2.4), (-1.2, 0, 2.2)), 'left': ((-12, -5.5, 2.6), (-5, 1.5, 1.3)), 'door': ((1.3, -5.2, 1.9), (0, 0, 2.0)), 'truck': ((-10.8, -2.6, 1.7), (-7.6, 2.4, .9)), 'back': ((12, D + 9, 7), (0, D / 2, 2))}
if __name__ == '__main__': SHOP.build('clay_police', solids=lambda: drift_solids('PoliceDrifts-colonly', DRIFTS), door=swing(E), views=VIEWS, size=2048)
