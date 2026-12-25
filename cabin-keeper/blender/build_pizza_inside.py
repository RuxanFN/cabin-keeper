"""
Inside Summit Pies in clay: the brick oven with its fire, the counter with today's pies under glass, checked tablecloths, strings of coloured lights,
the chalk menu, old skis on the wall, a jukebox. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_pizza_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

E, SHOP, R = inside('pizza'); piece, glows = SHOP.piece, SHOP.glows; IX, FL, CH, Y1 = R.IX, E.FL, E.CH, R.Y1
GRN, GRN2, CRUST, CRUST2, CHZ, TOM = 0x3C7A56, 0x28563C, 0xD99A4A, 0xA86A2A, 0xF2C44E, 0xB8382A
R.planks((0xA8794E, 0x9C6E46, 0xB48558), 0x6E4A2C); room_walls(R, GRN, GRN2, 0xF2E2BC, 0xE2CB96, rail=wood(OAK, OAK2)); R.casings(wood(OAK, OAK2)); R.ceiling(0xE9DCC0, 0xD0BE98); R.beams((1.9, 4.2, 6.5))
# ---------------------------------------------------------------- the oven
OX, OY = -2.55, Y1 - .95; OB = ((0xA5503C, 0x8E4030, 0xB86048, 0x9A4836), 0xC4B49C)
@piece('oven', 3.6, 9500, (OX, OY, FL, 0), vox=.0022)
def _(c):
    q = coursed(*OB, .24, .09, 0); dome = lambda x, y, z: np.hypot(np.hypot(x / 1.12, (y - .05) / .88), np.maximum(z - 1.30, 0) / .92) - 1; ang = lambda x, y: np.arctan2(y - .05, x)
    c.box((0, 0, 0), (2.55, 1.86, .10), stony(STONES[1], STONES[0]), .03); hole = lambda x, y, z: np.minimum(np.minimum(.36 - np.hypot(x, np.maximum(z - 1.18, 0) * 1.05), z - 1.06), -.1 - y)
    side = lambda x, y: np.where(1.22 - np.abs(x) < y + .90, y, x)
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - 1.19 - q[0](y, z), np.maximum(-.87 - q[0](x, z) - y, y - .92)), np.maximum(.05 - z, z - 1.0)), of(lambda x, y, z: q[1](side(x, y), z), 'stone'), (-1.27, 1.27, -.95, .93, .05, 1.0), .004)
    c.box((0, -.04, .98), (2.62, 1.92, .09), stony(STONES[2], STONES[0]), .03)
    c.P(lambda x, y, z: smax(np.maximum(dome(x, y, z) * .85 - .02 * noise(x, y, z, 5), 1.04 - z), hole(x, y, z), .02), of(lambda x, y, z: np.where((hole(x, y, z) > -.03)[:, None], rgb(0x2A1E1A), shade(0xE6D3AE, 0xC7AE80, 4, .6)(x, y, z)), 'stone'), (-1.15, 1.15, -.92, .95, 1.04, 2.26), .01)
    for a in np.linspace(0, pi, 9): x, z = .44 * math.cos(a), 1.18 + .42 * math.sin(a); c.box((x, -.80, z - .07), (.15, .20, .14), (0xA5503C, 0x8E4030, 0xB86048)[int(a * 3) % 3], .02)
    for g in (-1, 1): c.box((g * .44, -.80, 1.06), (.15, .20, .12), 0x9A4836, .02)
    c.box((0, -.86, 1.05), (.95, .30, .05), stony(STONES[0], STONES[1]), .02); c.P(lambda x, y, z: smax(np.hypot(x, z - .42) - .40, np.maximum(.10 - z, np.abs(y + .93) - .03), .01), 0x2A1E1A, (-.42, .42, -.97, -.89, .10, .84), .004)
    bricks(c, (0, .35, 2.0), (.62, .62, CH - FL - 2.02), *OB, .20, .09)
glows('PizzaFire', 0xFF8A30, 3.0, 1.5, 420, (OX, OY, FL, 0))(lambda c: [c.rod((x, -.20 + .1 * (i % 2), 1.06), (x + .03 * (-1) ** i, -.18, 1.06 + h), .065, 0, .008, k=.05) for i, (x, h) in enumerate(((-.24, .20), (-.14, .32), (-.03, .40), (.09, .34), (.20, .22)))])
glows('PizzaEmber', 0xD84A18, 1.6, 1.5, 120, (OX, OY, FL, 0))(lambda c: c.box((0, -.20, 1.055), (.62, .40, .03), 0, .012))
@piece('logs', 2.0, 2400, (OX, OY - .90, FL + .11, 0))
def _(c): [(c.rod((x, -.02, .075 + z), (x, .25, .075 + z), .072, wood(0x8A6444, 0x5E4028)), c.ball((x, -.085, .075 + z), (.055, .016, .055), 0xE0BE8A)) for z, xs in ((0, (-.24, -.08, .08, .24)), (.135, (-.16, 0, .16)), (.27, (-.08, .08))) for x in xs]
@piece('peel', 2.2, 1200, (-IX + .30, OY - 1.15, FL, 20))
def _(c):
    with c.at((0, .02, 0), ax=-7): c.rod((0, 0, .02), (0, 0, 1.35), .020, wood(PINE, PINE2)); c.box((0, 0, 1.32), (.36, .02, .40), wood(STEEL, STEEL2), .010)
# ---------------------------------------------------------------- pies
def pie(c, kind=0, r=.21):   # a whole pizza on its pan
    c.lathe([(0, 0), (r + .02, 0), (r + .035, .015), (0, .012)], 0x5A5E62, r=.004); c.P(lambda x, y, z: smax(np.maximum(np.hypot(x, y) - r, 0) * 1.0 - .001 + np.maximum(-z + .014, 0), z - .032 - .016 * bump(np.hypot(x, y), r * .92, .022) - .003 * noise(x, y, z * 0, 40), .004), lambda x, y, z: np.where((np.hypot(x, y) > r * .84)[:, None], mix(paint(len(x), CRUST), CRUST2, .6 * ss(noise(x, y, z, 30), -.2, 1)), mix(paint(len(x), CHZ), TOM, .55 * ss(noise(x, y, z * 0, 34), .15, .8))), (-r, r, -r, r, .010, .055), .003)
    rng = np.random.default_rng(kind + 3); P = [(d * math.cos(a), d * math.sin(a)) for d, n in ((.055, 3), (.125, 8)) for a in np.arange(n) * tau / n + rng.uniform(0, 1)]
    for i, (x, y) in enumerate(P):
        if kind == 0: c.ball((x, y, .036), (.026, .026, .007), TOM)
        elif kind == 1: c.ball((x, y, .036), (.026, .015, .007), (0x5C8A3E, 0xF1E7CE)[i % 2])
        else: c.ball((x, y, .037), (.020, .024, .010), (0x3A3034, 0xD8483A, 0x5C8A3E)[i % 3])
    for a in np.arange(4) * tau / 8: c.rod((-r * .95 * math.cos(a), -r * .95 * math.sin(a), .040), (r * .95 * math.cos(a), r * .95 * math.sin(a), .040), .0028, CRUST2)
CX, CY = 1.05, 6.25; TB = [(-3.1, 1.35), (-.75, 1.75), (-3.1, 3.95), (-.55, 4.15)]; TZ = FL + .765
for k, pl in enumerate(([(TB[0][0], TB[0][1], TZ, 0), (CX - 1.2, CY, FL + 1.10, 0)], [(TB[3][0], TB[3][1], TZ, 30), (CX - .68, CY, FL + 1.10, 0)], [(TB[2][0], TB[2][1], TZ, 60), (CX - .16, CY, FL + 1.10, 0)])): piece('pie%d' % k, 1, 2200, *pl)(lambda c, k=k: pie(c, k))
# ---------------------------------------------------------------- the counter
@piece('counter', 4.4, 5200, (CX, CY, FL, 0))
def _(c): counter(c, 3.6, .74, 1.05, GRN, GRN2, wood(OAK, OAK2), 5)
@piece('case', 2, 1200, (CX - .68, CY, FL + 1.055, 0))
def _(c): c.box((0, 0, 0), (1.66, .56, .035), wood(OAK, OAK2), .01); case_frame(c, 1.66, .56, .40, OAK, OAK2)
again(SHOP, DINER, 'register', 1.7, 2200, (CX + .62, CY + .06, FL + 1.05, 0)); again(SHOP, DINER, 'gumball', 1.5, 4200, (3.85, 3.35, FL, -90))
@piece('boxes', 1.1, 900, (CX + 1.35, CY + .02, FL + 1.055, 0), (2.9, Y1 - .34, FL + .925, 8))
def _(c):
    for k in range(6):
        with c.at((0, 0, k * .052), az=(0, 4, -3, 2, -5, 1)[k]): c.box((0, 0, 0), (.44, .44, .048), 0xF1E9D8 if k % 2 else 0xE4D8BE, .006)
    c.text('PIE', (0, 0, .313), .13, TOM, .004, up=True)
@piece('back', 4, 4200, (1.65, Y1 - .34, FL, 0))
def _(c): counter(c, 3.9, .62, .92, GRN, GRN2, wood(0xE6DCC4, 0xC6B896), 6)
@piece('dough', 1.4, 1500, (.55, Y1 - .36, FL + .925, 0))
def _(c): c.box((0, 0, 0), (.85, .46, .03), wood(PINE, PINE2), .01); [c.ball((x, y, .055), (.075, .075, .042), 0xF0DFB8, .01) for x in (-.30, -.10) for y in (-.10, .10)]; c.lathe([(0, .03), (.15, .03), (.16, .045), (0, .045)], 0xF0DFB8, (.20, .02, 0), .006); c.rod((.02, -.17, .065), (.36, -.13, .065), .028, wood(PINE, PINE2)); [c.rod((.19 - g * .22, -.15 - g * .024, .065), (.19 - g * .28, -.15 - g * .031, .065), .013, OAK2) for g in (-1, 1)]
@piece('cans', 2.4, 2600, (1.65, Y1 - .16, FL + 1.62, 0))
def _(c): c.box((0, -.02, 0), (3.2, .28, .045), wood(OAK, OAK2), .012); [c.box((x, .06, -.18), (.04, .12, .20), OAK2, .01) for x in (-1.3, 1.3)]; [(c.cyl((-1.45 + k * .20, -.03, .045), .080, .20, STEEL, .008), c.cyl((-1.45 + k * .20, -.03, .075), .083, .13, (TOM, TOM, GRN)[k % 3], .004)) for k in range(8)]; [(c.lathe([(0, 0), (.055, 0), (.055, .20), (.02, .27), (.02, .33), (0, .33)], 0x3E5A2C, (.35 + k * .16, -.03, .045), .005)) for k in range(5)]; [c.rod((1.25 + .06 * k, -.13, -.02), (1.22 + .06 * k, -.13, -.24), .026, 0xF0E4CC, .014) for k in range(4)]
@piece('menu', 3.4, 5600, (1.45, Y1 - .05, FL + 2.36, 0))
def _(c):
    hungboard(c, 2.9, .74, [('PIES', -.95, .20, .14, 0xF2CE5A)] + [(t, x, z, .070, CREAM) for t, x, z in (('THE AVALANCHE', .02, .24), ('GREEN SLOPE', .02, .10), ('BASE CAMP', .02, -.04), ('MOUSE TRAP', .02, -.18))] + [(p, .98, z, .078, 0xF2CE5A) for p, z in (('8', .24), ('7', .10), ('5', -.04), ('6', -.18))])
    with c.at((-.95, -.022, -.10)): c.slab([(-.22, -.11), (-.10, .08), (-.04, .0), (.05, .14), (.22, -.11)], .008, CREAM, r=.003); c.slab([(-.19, -.10), (-.10, .055), (-.04, -.02), (.05, .11), (.19, -.10)], .010, 0x303634, r=.002)
# ---------------------------------------------------------------- the tables
@piece('table', 2.0, 3000, *[(x, y, FL, 0) for x, y in TB])
def _(c):   # a checked cloth falling in folds
    c.lathe([(0, 0), (.26, 0), (.24, .03), (.05, .07), (.04, .70), (0, .70)], IRON, r=.008); red = check(0xF6F0E2, 0xC2382C, .15); c.cyl((0, 0, .735), .50, .03, red, .014); a = lambda x, y: np.arctan2(y, x)
    c.P(lambda x, y, z: np.maximum(np.abs(np.hypot(x, y) - .50 - (.012 + .20 * np.clip(.76 - z, 0, 1)) * (.35 + .5 * np.sin(a(x, y) * 14)) * np.clip((.76 - z) * 5, 0, 1)) - .011, np.maximum(.50 + .015 * np.sin(a(x, y) * 7) - z, z - .76)), lambda x, y, z: mix(paint(len(x), 0xF6F0E2), 0xC2382C, .5 * (np.abs((a(x, y) * .5 / .15) % 1 - .5) < .25) + .5 * (np.abs((z / .15) % 1 - .5) < .25)), (-.62, .62, -.62, .62, .48, .77), .004)
CH_AIR = [(TB[i][0] + .80 * math.cos(math.radians(a)), TB[i][1] + .80 * math.sin(math.radians(a)), FL, a - 90) for i, q in enumerate(((20, 160), (0, 180), (20, 200), (0, 180))) for a in q]
again(SHOP, CAFE, 'chair', 2, 1500, *CH_AIR)
@piece('shakers', .9, 1100, *[(x + .20, y + .30, TZ, 0) for x, y in TB])
def _(c): c.lathe([(0, 0), (.032, 0), (.028, .08), (0, .08)], 0xF4EDDC, r=.004); c.lathe([(0, .08), (.030, .08), (.018, .115), (0, .115)], CHROME, r=.004); c.lathe([(0, 0), (.032, 0), (.028, .08), (0, .08)], TOM, (.085, 0, 0), .004); c.lathe([(0, .08), (.030, .08), (.018, .115), (0, .115)], CHROME, (.085, 0, 0), .004)
@piece('candle', .9, 900, (TB[1][0], TB[1][1], TZ, 0), (TB[2][0] - .28, TB[2][1] - .20, TZ, 0))
def _(c): c.lathe([(0, 0), (.050, 0), (.052, .13), (.018, .20), (.018, .26), (0, .26)], 0x3E5A2C, r=.005); c.cyl((0, 0, .25), .013, .11, CREAM, .003); [c.line([(.017 * math.cos(a), .017 * math.sin(a), .265), (.030 * math.cos(a), .030 * math.sin(a), .20), (.054 * math.cos(a), .054 * math.sin(a), .12 + .02 * (i % 3))], .009, CREAM) for i, a in enumerate(np.arange(5) * tau / 5)]
glows('PizzaCandle', 0xFFC060, 3.0, .9, 80, (TB[1][0], TB[1][1], TZ, 0), (TB[2][0] - .28, TB[2][1] - .20, TZ, 0))(lambda c: c.ball((0, 0, .385), (.010, .010, .024), 0))
# ---------------------------------------------------------------- lights, the walls, corners
STR = [((-IX + .05, y0, CH - .30), (0, (y0 + y1) / 2, CH - .52), (IX - .05, y1, CH - .30)) for y0, y1 in ((1.2, 2.6), (3.4, 2.4), (5.4, 4.6))]
@piece('strings', 9, 1500, (0, 0, 0, 0), vox=.0016)
def _(c): [c.line(list(s), .012, IRON, n=10) for s in STR]
BU = [tuple(p) for s in STR for p in curve(s, 9)[1:-1]]
for k, (n, q) in enumerate((('PizzaRed', 0xFF4A3A), ('PizzaGold', 0xFFC44A), ('PizzaGreen', 0x5ADA6A), ('PizzaBlue', 0x5AA8FF))): glows(n, q, 2.4, 1, 60, *[(x, y, z - .05, 0) for x, y, z in BU[k::4]])(lambda c: c.ball((0, 0, 0), (.036, .036, .055), 0))
piece('pendant', 1.5, 700, *[(x, y, CH, 0) for x, y in TB])(lambda c: pendant(c, .72, 0xB8382A)); glows('PizzaLamp', 0xFFD79A, 2.4, 1, 90, *[(x, y, CH - .82, 0) for x, y in TB])(lambda c: c.ball((0, 0, 0), .045, 0))
again(SHOP, DINER, 'jukebox', 2.2, 4200, (IX - .40, 4.62, FL, -90)); again(SHOP, CAFE, 'coats', 1.9, 2300, (3.6, .62, FL, 180))
@piece('skis', 2.6, 1900, (-IX + .06, 2.65, FL + 1.98, 90))
def _(c):
    for g in (-1, 1):
        with c.at((0, -.03 - .03 * (g > 0), 0), ay=g * 62): c.box((0, 0, -.92), (.10, .03, 1.70), wood(0xC2382C if g > 0 else 0x3A6EA0, 0x7E241C if g > 0 else 0x284E74), .012); c.line([(0, 0, .76), (0, -.02, .86), (0, -.09, .95)], .040, 0xC2382C if g > 0 else 0x3A6EA0, .020); c.box((0, -.02, -.08), (.09, .04, .20), IRON, .012)
@piece('photo', 1.4, 1500, (IX - .045, 2.05, FL + 1.95, -90), (-IX + .045, 5.35, FL + 1.98, 90))
def _(c):
    frame(c, 1.0, .72, lambda x, y, z: mix(paint(len(x), 0x9CC8E0), 0xF6E2B8, ss(-z, -.15, .3)))
    with c.at((0, -.024, -.05)): c.slab([(-.44, -.22), (-.20, .18), (-.06, .02), (.14, .30), (.44, -.22)], .012, 0x6A7A94, r=.004); c.slab([(-.27, .06), (-.20, .18), (-.13, .09), (-.20, .05)], .016, SNOW, (0, -.004, 0), .003); c.slab([(.04, .16), (.14, .30), (.23, .15), (.15, .11), (.10, .17)], .016, SNOW, (0, -.004, 0), .003)
piece('clock', 1.2, 800, (3.55, Y1 - .04, FL + 2.30, 0))(lambda c: clock(c, .20, wood(GRN, GRN2)))
piece('plant', 1.5, 1500, (.62, .52, FL, 0, 1.2))(lambda c: pot_plant(c, 15, .16))
piece('mat', 1.8, 300, (1.85, .75, FL + .002, 0))(lambda c: c.box((0, 0, 0), (1.15, .68, .018), checks(GRN2, 0x1E4230, .14, CHZ, .010), .008))
def glass(): return [boxes('case', panes(CX - .68, CY, FL + 1.09, 1.66, .56, .36))]
def solids():
    return boxes('PizzaInside-colonly', [R.floor(), (OX, OY, FL, 2.66, 1.96, 2.7), (CX, CY, FL, 3.7, .86, 1.45), (1.65, Y1 - .34, FL, 3.95, .68, 1.2), (IX - .40, 4.62, FL, .76, 1.0, 1.6), (3.85, 3.35, FL, .42, .42, 1.3), (3.6, .62, FL, .5, .5, 1.8), (.62, .52, FL, .4, .4, .8)] + [(x, y, FL, .98, .98, .8) for x, y in TB] + [(x, y, FL, .46, .46, .9) for x, y, _, _ in CH_AIR])
VIEWS = {'in': ((1.8, .5, 2.0), (-.8, 6, 1.4)), 'oven': ((-1.2, 4.9, 2.0), (-2.7, 8, 1.4)), 'counter': ((1.8, 4.2, 2.0), (1.2, 7.4, 1.6)), 'tables': ((1.6, 3.6, 2.1), (-2.4, 2.2, 1.0)), 'right': ((-1.4, 3.2, 2.0), (4.2, 3.6, 1.2)), 'back': ((3.4, 7.3, 2.1), (-1.0, 2.2, 1.2))}
if __name__ == '__main__': SHOP.build('clay_pizza_in', glass, solids, views=VIEWS, size=2048)
