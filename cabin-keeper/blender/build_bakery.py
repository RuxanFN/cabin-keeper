"""
The bakery's outside in clay: cream boards and rose trim, the bay window full of bread, the pretzel, and what stands before it.
The glass and the colliders are town_map.py's bakery_bld, on the same measurements; clay_shop.py explains how a shop in clay
is built, clay_front.py has what the store fronts share.
    blender -b --factory-startup --python blender/build_bakery.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

CRM, CRM2, ROSE, ROSE2, DOORC, DOORC2 = 0xF0E2C6, 0xDCC8A2, 0xC87684, 0xA35868, 0x9A4656, 0x74303F
CRUST, CRUST2, CRUSTL, OAK, OAK2, BRICK = 0xCB8A42, 0x93551F, 0xE6B96C, 0x8A5C3A, 0x5E3A22, (0x9E4E38, 0x7E3A2A, 0xB0604A, 0x8A4432)
X2, D, T, FL = 3.75, 7.0, .16, .35
RF, FH, PK = FL + 3.4, FL + 5.2, .8                       # the flat roof, the false front's top, the pediment over it
BAY, RW = (-X2 + .5, -.95, FL + .75, FL + 2.35), (.95, X2 - .5, FL + .8, FL + 2.4)       # openings: x0, x1, z0, z1
DR, TRAN = (-.55, .45, FL, FL + 2.15), (-.55, .45, FL + 2.22, FL + 2.45)
DX, BD, BX = (DR[0] + DR[1]) / 2, .55, (BAY[0] + BAY[1]) / 2       # the door's middle; how far the bay stands out, its middle
WALL = Walls(X2, D, (BAY, RW, (DR[0], DR[1], FL - .2, TRAN[3])))
OUTSIDE = Shop('BakeryOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
rose = wood(ROSE, ROSE2, 6, .4)

# ---------------------------------------------------------------- the body
@piece('siding', 7, 17000, (0, 0, 0, 0), vox=.0025, hide=WALL.hidden(RF - .1))
def _(c):
    WALL.boards(c, CRM, CRM2, 0xD9BE8C, FL, lambda x, y: np.where(y < .1, np.maximum(FH - .1, FH + PK * (1 - np.abs(x) / (X2 + .1)) - .05), np.where(y < .9, FH - .1, RF + .02)), FH + PK)
    c.P(lambda x, y, z: rbox(x, y, z, (0, .47, (RF + FH) / 2 - .05), (X2 - .03, .43, (FH - RF) / 2 - .06), .02), CRM2, (-X2, X2, .03, .91, RF - .02, FH - .09), .01)
    c.slab([(-X2 - .02, FH - .15), (X2 + .02, FH - .15), (0, FH + PK - .06)], .14, CRM2, (0, .09, 0), .02)
@piece('footing', 6, 7000, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: WALL.off(x, y) < -.015)
def _(c): WALL.footing(c, FL)
@piece('steps', 3, 1000, (DX, 0, 0, 0))
def _(c): steps(c, DR[1] - DR[0], FL); doormat(c, -.215, FL - .01, a=0xB8906A, b=ROSE2)
@piece('roof', 8, 2600, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (n[:, 2] < -.5) & (WALL.off(x, y) < -.05))
def _(c):
    c.box((0, D / 2 + .42, RF), (2 * X2 + .22, D - .62, .16), 0x4A4442, .05); snowcap(c, -X2 - .04, X2 + .04, .84, D + .06, RF + .1, .24, .11, .035, 1.7)
    c.rod((-X2 + .3, .95, RF + .30), (X2 - .3, .95, RF + .30), .14, snowy, k=.12)
@piece('chimney', 3, 1900, (0, D - .55, RF + .1, 0))
def _(c):   # the bread oven's: a corbelled brick stack, two clay pots
    bricks(c, (0, 0, 0), (.60, .50, 1.36), BRICK, 0xB8AE9C); bricks(c, (0, 0, 1.34), (.72, .62, .17), BRICK, 0xB8AE9C); snowcap(c, -.34, .34, -.29, .29, 1.50, .09, .04, .012, 9)
    for g in (-1, 1): c.lathe([(0, 1.5), (.085, 1.5), (.07, 1.72), (.092, 1.75), (.092, 1.79), (.06, 1.79), (.055, 1.70), (0, 1.70)], 0xB4663E, (g * .15, 0, 0), r=.008)
    c.torus((0, 0, .20), .36, .06, snowy, k=.05)

# ---------------------------------------------------------------- the rose trim
@piece('trim', 5.5, 9500, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (WALL.off(x, y) < -.02) & (z < FH) & (n[:, 2] < .5))
def _(c):
    w = 2 * X2; c.box((0, -.06, FL + 2.88), (w + .10, .16, .19), rose, .03); c.box((0, -.09, FL + 3.045), (w + .20, .22, .07), rose, .03); c.rod((-X2 - .03, -.145, FL + 2.93), (X2 + .03, -.145, FL + 2.93), .018, CREAM)
    c.box((0, -.05, FH - .38), (w + .18, .16, .10), rose, .03); c.box((0, -.13, FH - .21), (w + .32, .32, .19), rose, .045); c.box((0, -.17, FH - .03), (w + .44, .40, .09), rose, .045)
    c.rod((-X2 - .14, -.295, FH - .13), (X2 + .14, -.295, FH - .13), .018, CREAM)
    for x in np.linspace(-X2 + .02, X2 - .02, 31): c.box((x, -.19, FH - .30), (.12, .14, .10), CREAM, .03, .01)
    a = math.atan2(PK, X2 + .1); L = math.hypot(PK, X2 + .1)
    for g in (-1, 1):
        with c.at((g * (X2 + .1) / 2, -.07, FH + PK / 2 + .02), ay=g * math.degrees(a)): c.box((0, 0, -.06), (L + .16, .24, .13), rose, .04); c.box((0, -.05, .05), (L + .20, .30, .06), rose, .028)
        c.box((g * (X2 - .06), D - .06, FL - .02), (.24, .24, RF - FL), rose, .03); c.box((g * (X2 - .06), .06, RF - .1), (.24, .22, FH - RF - .15), rose, .03)
        c.box((g * X2, D / 2, (FL + RF) / 2 - .04), (.13, D, .08), rose, .03); c.box((g * X2, D / 2 + .4, RF - .10), (.14, D - .8, .12), rose, .03)
    c.box((0, D, RF - .10), (w, .14, .12), rose, .03)
@piece('wheat', 2, 1500, (0, -.02, FH + .33, 0))
def _(c):   # new: a sheaf of wheat in the pediment's roundel
    c.torus((0, -.04, 0), .235, .035, rose, axis=1); c.ball((0, -.005, 0), (.225, .035, .225), CREAM)
    for x in (-.115, -.06, 0, .06, .115):
        t = (x * 1.05, -.062, .125 - 2.6 * x * x); c.line([(-x * .55, -.05, -.165), (0, -.058, -.055), t], .009, 0xC9963C)
        for k in range(4):
            q = np.array(t) + np.array((x * .30, 0, .055)) * (k / 2 - .9)
            for g in (-1, 1): c.ball((q[0] + g * .016, -.066, q[2] + .008), (.013, .012, .022), 0xE0B04C, .003)
    c.torus((0, -.055, -.055), .026, .012, ROSE2, axis=2); c.ball((-.03, -.07, -.075), (.026, .012, .016), ROSE2); c.ball((.03, -.07, -.075), (.026, .012, .016), ROSE2)
PIL = [(-X2 + .14, 1), ((BAY[1] + DR[0]) / 2, .9), ((DR[1] + RW[0]) / 2, 1), (X2 - .14, 1)]
@piece('pilaster', 3, 1300, *[(x, 0, FL, 0) for x, _ in PIL])
def _(c):
    c.box((0, -.05, 0), (.29, .15, 2.78), rose, .03); c.box((0, -.065, -.02), (.37, .19, .30), rose, .035); c.box((0, -.07, .27), (.34, .18, .06), rose, .025)
    for x in (-.07, .07): c.rod((x, -.124, .48), (x, -.124, 2.30), .020, CREAM)
    c.box((0, -.06, 2.42), (.34, .17, .05), rose, .022); c.box((0, -.07, 2.63), (.37, .19, .15), rose, .035)
    c.ball((0, -.13, 2.545), (.085, .025, .05), CRUST); [c.rod((x - .012, -.158, 2.525), (x + .012, -.158, 2.57), .006, CRUST2) for x in (-.04, 0, .04)]   # a loaf carved on each
@piece('name', 3, 3600, (0, 0, FL + 3.44, 0))
def _(c): c.box((0, -.03, -.345), (3.02, .11, .69), CREAM, .05); c.box((0, -.07, -.285), (2.88, .12, .57), wood(ROSE2, DOORC2, 5, .5), .05); c.text('BAKERY', (0, -.14, 0), .33, CREAM, .035, 'slab')
@piece('snow', 6, 3400, (0, 0, 0, 0), vox=.0026)
def _(c):
    a = math.atan2(PK, X2 + .1); L = math.hypot(PK, X2 + .1)
    for g in (-1, 1):
        with c.at((g * (X2 + .1) / 2, -.03, FH + PK / 2 + .14), ay=g * math.degrees(a)): c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .02), (L / 2 + .05, .17, .06), .055) - .025 * noise(x, y, z * 0, 2.6), snowy, (-L / 2 - .1, L / 2 + .1, -.24, .24, -.08, .14), .03)
        snowcap(c, *sorted((g * (X2 + .16), g * (X2 - 1.15))), -.33, .30, FH + .04, .10, .05, .02)
    icicles(c, -X2 - .05, X2 + .1, -.33, FH - .02)
UPS = (-1.9, 1.9); UZ, UH, UW = FL + 3.95, .80, 1.0
@piece('upstairs', 2.8, 2600, *[(x, 0, UZ, 0) for x in UPS])
def _(c):   # the baker's rooms: a sash with drawn-back curtains, a window box of greens under snow
    sash(c, UW, UH, 2, -.055, .09); c.box((0, -.06, UH * .5 - .03), (UW, .08, .06), CREAM, .02)
    for g in (-1, 1): c.box((g * (UW / 2 + .06), -.07, -.04), (.12, .14, UH + .09), rose, .03); c.ball((g * .36, -.032, .44), (.12, .02, .34), 0xF7E9E4, .01)
    c.box((0, -.075, UH - .01), (UW + .24, .16, .14), rose, .035)
    b = grain(OAK, OAK2, 0, 60, .5); c.box((0, -.19, -.20), (1.12, .27, .19), b, .03); [c.box((g * .56, -.19, -.215), (.05, .30, .22), b, .015) for g in (-1, 1)]
    rng = np.random.default_rng(4)
    for i in range(26): x = -.48 + .96 * i / 25; c.rod((x, -.19, -.03), (x + rng.uniform(-.05, .05), -.19 + rng.uniform(-.13, .10), .05 + rng.uniform(0, .08)), .026, (GREEN, GREEN2, GREEN3)[i % 3], .010, k=.008)
    for i in range(9): c.ball((-.44 + .11 * i, -.29 - .02 * (i % 2), .02 + .03 * (i % 3)), .017, BERRY)
    for x in (-.28, .10, .36): c.ball((x, -.18, .06), (.15, .10, .035), snowy, .02)
@glows('BakeryUpstairs', 0xFFD08A, 1.3, 2.8, 60, *[(x, 0, UZ, 0) for x in UPS])
def _(c): c.box((0, -.012, .03), (UW - .1, .03, UH - .08), 0, .008)

# ---------------------------------------------------------------- the bay window, its roof and the morning's bread
W3, ZB, ZT = BAY[1] - BAY[0], BAY[2], BAY[3]
@piece('bay', 3, 5200, (BX, 0, 0, 0), hide=lambda x, y, z, n: y > T + .3)
def _(c):
    c.box((0, -BD / 2 + .02, -.1), (W3 + .10, BD, ZB + .10), rose, .035); c.box((0, -BD / 2 + .02, -.1), (W3 + .18, BD + .08, .26), rose, .04); c.box((0, -BD / 2, ZB - .07), (W3 + .22, BD + .14, .08), rose, .03)
    for k in range(3):
        q = W3 / 3
        with c.at(((k - 1) * q, -BD + .02, .63)): moulding(c, q - .24, .56, CREAM, .035); c.box((0, -.02, -.21), (q - .36, .06, .42), wood(ROSE, ROSE2, 9), .02)
    for g in (-1, 1):
        for y in (-BD + .045, -.03): c.box((g * (W3 / 2 - .04), y, ZB), (.085, .085, ZT - ZB), CREAM, .02)
    for g in (-1, 1): c.box((g * W3 / 6, -BD + .035, ZB), (.055, .06, ZT - ZB), CREAM, .018)
    for z in (ZB, ZB + (ZT - ZB) * .66, ZT - .08):
        c.box((0, -BD + .035, z), (W3, .07, .075), CREAM, .02); [c.box((g * (W3 / 2 - .04), -BD / 2, z), (.07, BD, .075), CREAM, .02) for g in (-1, 1)]
    c.box((0, (T + .25 - BD) / 2, ZB + .0), (W3 - .10, BD + T + .20, .045), grain(OAK, OAK2, 0, 40, .5), .012); c.box((0, -BD / 2, ZT), (W3 + .16, BD + .12, .10), rose, .03)
@piece('bay_roof', 3.4, 3200, (BX, 0, ZT + .08, 0))
def _(c):   # round-ended shingles in three rows, snow over most of it
    w = W3 + .34; s = .40; zw = .36
    for r in range(4):
        n = 9; q = w / n
        for i in range(n + (r % 2)):
            x = -w / 2 + (i + (.5 if not r % 2 else 0)) * q
            if abs(x) > w / 2 - .02: continue
            y = -.74 + r * .20
            with c.at((x, y, zw + s * y), ax=math.degrees(math.atan(s))): c.P(lambda X, Y, Z: rbox(X, Y, Z, (0, .10, 0), (q / 2 - .006, .14, .022), .02), (0x6E3F48, 0x7C4A52, 0x643840)[(i * 2 + r) % 3], (-q / 2, q / 2, -.06, .26, -.03, .03), .004)
    c.P(lambda x, y, z: smax(np.abs(z - zw - s * y + .03) - .03, np.maximum(np.abs(x) - w / 2 + .01, np.maximum(y, -.76 - y)), .01), 0x5E343C, (-w / 2, w / 2, -.78, .01, -.02, zw + .03), .004)
    c.P(lambda x, y, z: smax(np.abs(z - zw - s * y - .055) - .045 - .016 * noise(x, y, z * 0, 6), np.maximum(np.abs(x) - w / 2 + .03, np.maximum(y, -.52 - .07 * np.sin(x * 4.3) - .04 * np.sin(x * 9 + 1) - y)), .05), snowy, (-w / 2, w / 2, -.66, .01, .06, zw + .14), .015)
    c.box((0, -.03, zw - .02), (w, .10, .10), rose, .03); icicles(c, -w / 2 + .08, w / 2, -.79, .055, .23, .04, .16, .022, 8)
def boule(c, at, r, col=CRUST, cuts=3):
    f = lambda x, y, z: mix(mix(paint(len(x), col), CRUSTL, .7 * ss(z - at[2], r * .1, r * .55)), CRUST2, .35 * ss(noise(x, y, z, 26), 0, 1)); c.ball(at, (r, r * .94, r * .66), f, .006)
    for k in range(cuts): u = (k - (cuts - 1) / 2) * r * .42; c.line([(at[0] + u - r * .16, at[1] - r * .48, at[2] + r * .50), (at[0] + u, at[1] - r * .1, at[2] + r * .66), (at[0] + u + r * .16, at[1] + r * .34, at[2] + r * .58)], r * .055, 0xF3DDB0, k=.004)
def baguette(c, a, b, r=.036):
    a, b = np.array(a), np.array(b); c.rod(tuple(a), tuple(b), r, wood(CRUSTL, CRUST, 30, .7), k=.006)
    for k in range(5): q = a + (b - a) * (.14 + .18 * k); d = (b - a) / np.linalg.norm(b - a); c.rod(tuple(q - d * .022 + (0, -.4 * r, r * .82)), tuple(q + d * .022 + (0, .3 * r, r * .92)), r * .20, 0xF6E3BC, k=.004)
@piece('bread', 1.5, 7200, (BX, -.18, ZB + .045, 0))
def _(c):
    for x, y in ((-.98, -.12), (-.72, .10), (-.46, -.13)): boule(c, (x, y, .085), .125)
    b = grain(OAK, OAK2, 0, 90, .5); c.box((-.02, .02, 0), (.40, .34, .16), lambda x, y, z: mix(paint(len(x), 0xB98A52), 0x8E6234, .8 * ss(np.sin(z * 210) * np.sin((x + y) * 90), -.2, .6)), .05, sag=.004)   # a basket of baguettes
    for k in range(5): baguette(c, (-.16 + k * .07, .06 - .02 * (k % 2), .10), (-.20 + k * .10, .02, .50 + .03 * (k % 3)), .034)
    for k in range(4):   # a plaited loaf
        x = .36 + k * .10; c.ball((x, -.05 - .02 * (k % 2), .06), (.085, .085, .058), wood(CRUST, CRUST2, 30, .5), .008); c.ball((x + .05, .01, .065), (.07, .07, .055), wood(CRUSTL, CRUST, 30, .6), .008)
    c.lathe([(0, 0), (.085, 0), (.03, .03), (.028, .13), (.17, .15), (.17, .165), (0, .165)], CREAM, (.96, 0, 0), .005)   # a layer cake on its stand
    c.cyl((.96, 0, .165), .135, .14, 0xF6D7DC, .02); c.torus((.96, 0, .235), .135, .010, CREAM); c.cyl((.96, 0, .29), .138, .03, CREAM, .012)
    for k in range(9): a = k * tau / 9; c.ball((.96 + .105 * math.cos(a), .105 * math.sin(a), .33), .020, 0xB01E34); c.ball((.96 + .138 * math.cos(a + .3), .138 * math.sin(a + .3), .285), (.022, .022, .03), CREAM, .006)

# ---------------------------------------------------------------- the big window, the awning and the door
@piece('window', 3.4, 4300, ((RW[0] + RW[1]) / 2, 0, RW[2], 0))
def _(c):
    w, h = RW[1] - RW[0], RW[3] - RW[2]; sash(c, w, h, 3); c.box((0, .05, h * .58 - .04), (w, .13, .075), CREAM, .025); casing(c, w, h, rose)
    c.box((0, -.03, -.76), (w + .16, .11, .70), rose, .03)
    for k in range(3): q = (w - .06) / 3; c.box(((k - 1) / 3 * w, -.075, -.65), (q - .10, .05, .46), wood(0xD6909C, ROSE, 7), .024, .006)
@piece('gold', 1.7, 2600, ((RW[0] + RW[1]) / 2, .052, 0, 0))
def _(c):   # a word to a pane
    for k, (a, b) in enumerate((('FRESH', 'CAKES'), ('BREAD', 'PIES'), ('DAILY', 'ROLLS'))): x = (k - 1) * (RW[1] - RW[0] - .05) / 3; c.text(a, (x, 0, FL + 2.06), .135, 0xDDB048, .012, 'slab'); c.text(b, (x, 0, FL + 1.60), .080, 0xDDB048, .010)
@piece('awning', 4, 5200, (0, 0, 0, 0), vox=.0026)
def _(c): awning(c, DR[0] - .2, X2 - .2, FL + 2.83, FL + 2.46, .84, 10, ROSE, CREAM, .19); icicles(c, DR[0], X2 - .25, -.85, FL + 2.31, .42, .02, .12, .018, 2)
@piece('doorcase', 3, 1500, (DX, 0, FL, 0))
def _(c):
    w, h = DR[1] - DR[0], TRAN[3] - FL
    for g in (-1, 1): c.box((g * (w / 2 + .05), .03, -.01), (.10, .25, h + .04), rose, .025); c.box((g * (w / 2 - .03), .07, 2.2), (.07, .17, .27), CREAM, .02)
    c.box((0, -.02, h - .01), (w + .22, .15, .14), rose, .035); c.box((0, .05, 2.145), (w + .04, .21, .085), rose, .02); c.box((0, .07, 2.40), (w, .17, .07), CREAM, .02)
@piece('door', 2, 3600, (DX, T / 2, FL, 0), vox=.0026)
def _(c):   # shut; build() hangs it on its hinge
    w, h = .96, 2.11; r = grain(DOORC, DOORC2, 2, 26, .5)
    for g in (-1, 1): c.box((g * (w / 2 - .06), 0, .005), (.125, .062, h - .005), r, .018)
    for z, t in ((.005, .22), (.78, .13), (h - .13, .13)): c.box((0, 0, z), (w - .02, .060, t), r, .018)
    c.box((0, 0, .15), (w - .16, .030, .70), DOORC2, .01); c.box((0, 0, .27), (w - .36, .068, .46), r, .026); c.box((0, -.031, .035), (w - .14, .014, .12), wood(BRASS, 0x9C6E2C, 20), .006)
    for y in (-1, 1): c.box((w / 2 - .08, y * .034, .90), (.065, .014, .24), BRASS, .006); c.rod((w / 2 - .08, y * .03, 1.03), (w / 2 - .08, y * .075, 1.03), .012, BRASS); c.ball((w / 2 - .08, y * .088, 1.03), (.034, .026, .034), BRASS)
    with c.at((0, -.055, 1.50)): leaf_wreath(c, .165)
@piece('pretzel', 1.9, 2600, (PIL[0][0], 0, 0, 0))
def _(c):   # the baker's sign, over the bay's roof
    z = FL + 3.42; c.box((0, -.11, z - .19), (.09, .06, .34), IRON, .02); c.rod((0, -.12, z), (0, -1.16, z), .022, IRON); c.line([(0, -.13, z - .16), (0, -.34, z - .13), (0, -.52, z - .015)], .015, IRON); c.ball((0, -1.17, z), .036, IRON); c.torus((0, -.32, z + .055), .045, .011, IRON, axis=0)
    c.P(lambda x, y, zz: rbox(x, y, zz, (0, -.66, z + .038), (.035, .46, .028), .026), snowy, (-.05, .05, -1.14, -.18, z, z + .075), .015); Y, Z = -.74, z - .43
    for g in (-1, 1): c.rod((0, Y + g * .20, z), (0, Y + g * .20, Z + .20), .009, IRON)
    k = 1.42; half = [(-.115, -.165), (-.03, -.06), (.03, .02), (.105, .135), (.185, .150), (.235, .06), (.205, -.08), (.11, -.185), (0, -.215)]; col = lambda x, y, zz: mix(mix(paint(len(x), 0xC27C30), 0x8A4A1A, .5 * ss(noise(x, y, zz, 18), 0, 1)), 0xE8B868, .45 * ss(np.abs(x), .035, .06))
    for g in (-1, 1):
        L = [(g * .022 * math.cos(min(i, 4) * pi / 2.2) if i < 4 else 0, Y + g * u * k, Z + v * k) for i, (u, v) in enumerate(half)]; c.line(L, .050, col, .064, k=.008, n=6)
    rng = np.random.default_rng(6)
    for g in (-1, 1):
        for u, v in half[2:]:
            for s in (-1, 1): c.ball((s * (.058 + .004 * rng.random()), Y + g * u * k + rng.uniform(-.03, .03), Z + v * k + rng.uniform(-.03, .03)), .013, 0xFBF6EA, .003)
GOOSE = [(x, 0, FL + 4.02, 0, .9) for x in (-.72, .72)]
@piece('gooseneck', 1.6, 900, *GOOSE)
def _(c): gooseneck(c, DOORC2)
@glows('BakeryLamp', 0xFFD79A, 2.4, 1.2, 160, *GOOSE)
def _(c): c.ball((0, -.44, -.035), (.075, .075, .06), 0)

# ---------------------------------------------------------------- on the sidewalk
@piece('crate', 1.7, 2900, (2.62, -.62, 0, 6), block=True)
def _(c):   # today's baguettes in a crate on a crate, under gingham
    b = grain(0xB4875A, 0x80582F, 0, 60, .5)
    for z in (0, .25):
        for y in (-.19, .19): [c.box((0, y, z + .02 + k * .105), (.64, .028, .092), b, .01) for k in range(2)]
        for x in (-.30, .30): [c.box((x, 0, z + .02 + k * .105), (.028, .38, .092), b, .01) for k in range(2)]
        for x in (-.285, .285): [c.box((x, y, z), (.045, .045, .24), b, .01) for y in (-.165, .165)]
    c.box((0, 0, .02), (.58, .34, .40), 0x6E4A2A, .01); q = check(0xC4384A, CREAM, .075); c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .47), (.30, .185, .035), .03) - .018 * noise(x, y, z, 17), q, (-.33, .33, -.22, .22, .40, .53), .01)
    c.P(lambda x, y, z: smax(np.abs(y + .212 + .006 * np.sin(x * 40)) - .009, np.maximum(np.abs(x - .05) - .16 - .3 * (z - .48), np.maximum(.30 - z, z - .49)), .008), q, (-.2, .3, -.235, -.19, .29, .5), .006)
    for k in range(4): baguette(c, (-.20 + .13 * k, -.12, .54), (-.24 + .15 * k, .15, .60), .046)
    boule(c, (.17, .02, .62), .10)
@piece('board', 1.7, 1900, (-2.0, -1.15, 0, -7), block=True)
def _(c):
    def art(c):   # a chalked loaf, steaming
        c.ball((0, -.010, .40), (.13, .012, .055), 0xE9C46A, .004); [c.rod((x - .012, -.022, .385), (x + .012, -.022, .425), .006, 0x34393A) for x in (-.06, 0, .06)]; [c.line([(x, -.013, .485), (x + .014, -.013, .52), (x - .012, -.013, .555)], .007, CREAM) for x in (-.05, .05)]
    chalkboard(c, [('WARM', .765, .062, CREAM), ('BREAD', .675, .062, 0xF2B8C0), ('TILL ITS GONE', .24, .036, 0xE9C46A)], art)
@piece('gingerbread', 1.7, 1500, (1.32, -.20, 0, 4), block=True)
def _(c):   # new: a gingerbread man as big as a child, waving by the window
    g = wood(0xB4703A, 0x8A4F22, 12, .5); I = 0xFBF3E8; c.cyl((0, -.02, 0), .24, .055, snowy, .025)
    with c.at((0, -.03, .02), ax=-6):
        def flat(p, q, r): c.P(lambda x, y, z: smax(cap(x, y * 0, z, (p[0], 0, p[1]), (q[0], 0, q[1]), r, r), np.abs(y) - .042, .03), g, (min(p[0], q[0]) - r, max(p[0], q[0]) + r, -.05, .05, min(p[1], q[1]) - r, max(p[1], q[1]) + r), .03)
        flat((0, .86), (0, .87), .175); flat((0, .42), (0, .58), .150); flat((-.08, .40), (-.15, .10), .088); flat((.08, .40), (.15, .10), .088); flat((-.09, .60), (-.30, .52), .075); flat((.09, .60), (.30, .74), .075); y = -.046
        for x in (-.06, .06): c.ball((x, y, .90), (.017, .012, .022), 0x3A2014); c.ball((x * 1.75, y, .835), (.028, .008, .020), 0xE79A92, .004)
        c.line([(-.06, y, .825), (0, y, .795), (.06, y, .825)], .009, I); [c.ball((0, y, z), (.026, .016, .026), q) for z, q in ((.62, 0xC4384A), (.52, 0x4E8A5A), (.42, 0xC4384A))]
        for p in ([(-.225, .13), (-.18, .165), (-.13, .13), (-.085, .165)], [(.085, .165), (.13, .13), (.18, .165), (.225, .13)], [(-.29, .455), (-.255, .49), (-.27, .54), (-.235, .585)], [(.265, .655), (.235, .69), (.262, .73), (.225, .775)], [(-.12, .985), (-.06, .965), (0, .99), (.06, .965), (.12, .985)]): c.line([(x, y, z) for x, z in p], .010, I)
        for s in (-1, 1): c.ball((s * .05, y - .006, .715), (.05, .018, .032), 0xC4384A, .006)
        c.ball((0, y - .014, .715), .020, 0xC4384A); c.ball((0, 0, 1.045), (.11, .045, .03), snowy, .015)
@piece('topiary', 1.7, 2700, (X2 - .36, -.36, 0, 0), block=True)
def _(c):   # new: a clipped bay tree in a rose pot
    pot(c, ROSE, ROSE2); c.rod((0, 0, .30), (0, 0, .78), .022, OAK2); sprigs(c, (0, 0, .92), .15, 190, 8, long=(.045, .080)); c.ball((0, .01, 1.12), (.14, .14, .045), snowy, .03); c.ball((0, 0, .345), (.15, .15, .03), snowy, .02)
    for g in (-1, 1): c.ball((g * .055, -.20, .30), (.055, .022, .034), CREAM, .006); c.rod((g * .015, -.20, .29), (g * .05, -.205, .17), .015, CREAM, .02)
    c.ball((0, -.215, .30), .024, CREAM)
@piece('flour', 1.8, 1900, (2.02, -.26, 0, 0), block=True)
def _(c):   # new: two sacks of flour just dropped off
    from build_cafe import sack
    sack(c, (0, .03, 0), 8, .86, 'FLOUR'); c.ball((0, .03, .46), (.07, .06, .025), snowy, .02)

DRIFTS = drifts_at(X2, D)
@piece('drift', 3, 260, *DRIFTS)
def _(c): drift(c)
def solids(): return drift_solids('BakeryDrifts-colonly', DRIFTS)
VIEWS = {'front': ((.3, -8.4, 2.6), (0, 0, 3.0)), 'left': ((-6.2, -5.2, 2.4), (-.5, 1, 2.6)), 'right': ((6.4, -5.2, 2.6), (.5, 1, 2.6)), 'bay': ((-2.4, -2.6, 1.8), (-2.1, 0, 1.7)), 'door': ((.1, -2.9, 1.7), (.1, 0, 1.5)),
    'walk': ((2.3, -2.7, 1.3), (2.2, -.3, .7)), 'sign': ((-1.2, -3.0, 3.6), (-3.4, -.5, 3.4)), 'top': ((.6, -4.2, 4.6), (0, 0, 5.0)), 'back': ((6, 14, 5), (0, 4, 2.5))}
if __name__ == '__main__':
    OUTSIDE.build('clay_bakery', solids=solids, door=((DR[0] + .02, T / 2, FL), (DR[0] + .13, T / 2 - .008, FL + .90), (DR[1] - .13, T / 2 + .008, FL + 1.99), (DR[0] + .02, T / 2 - .04, FL), (DR[1] - .02, T / 2 + .04, FL + 2.11)), views=VIEWS)
