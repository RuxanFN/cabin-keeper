"""
Inside Summit Pies in clay: the brick oven with its fire, the counter with today's pies under glass, checked tablecloths, strings of coloured lights,
the chalk menu, old skis on the wall, a jukebox. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_pizza_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from clay_pictures import *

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
@piece('skis', 2.2, 5200, (-IX + .06, 2.65, FL + 2.02, 90), vox=.0022)
def _(c):   # grandfather's, crossed, and his poles
    for g in (-1, 1):
        a, b = ((0xC2382C, 0x7E241C) if g > 0 else (0x3A6EA0, 0x284E74)); q = lambda x, y, z, a=a, b=b: np.where((np.abs(x) < .010)[:, None], rgb(CREAM), wood(a, b, 9, .4)(x, y, z))
        with c.at((0, -.030 - .035 * (g > 0), 0), ay=g * 60): c.P(lambda x, y, z: smax(np.abs(x) - (.040 + .012 * ss(np.abs(z), .4, .9)) * np.sqrt(np.clip((1.02 - z) / .16, 0, 1)), np.maximum(np.abs(y + .11 * np.clip(z - .74, 0, 1) ** 1.5 * 2.6) - .011, np.maximum(-.94 - z, z - 1.02)), .006), q, (-.06, .06, -.12, .02, -.95, 1.03), .003); c.box((0, -.016, -.13), (.075, .022, .22), wood(OAK, OAK2), .006); c.box((0, -.030, .02), (.085, .030, .05), STEEL, .008); c.torus((0, -.028, -.10), .040, .009, LEATHER, 1); c.ball((0, -.030, -.18), (.024, .012, .018), STEEL2)
        with c.at((0, -.105, -.06), ay=g * 20): c.rod((0, 0, -.55), (0, 0, .56), .010, wood(PINE, PINE2)); c.rod((0, 0, .46), (0, 0, .60), .017, LEATHER); c.torus((0, 0, -.44), .055, .007, wood(PINE, PINE2)); [c.rod((-.055 * math.cos(u), -.055 * math.sin(u), -.44), (.055 * math.cos(u), .055 * math.sin(u), -.44), .004, LEATHER) for u in (0, pi / 2)]; c.line([(0, 0, .59), (.045, -.01, .53), (.020, -.01, .46), (0, 0, .47)], .006, LEATHER)
@piece('avalanche', 1.5, 4200, (IX - .036, 2.06, FL + 2.18, -90))
def _(c):   # painted by somebody who got out of the way
    def art(p):
        x, z = p.x, p.z; p.tone((-.36, 0xE8F0F6), (-.05, 0xF2C8A0), (.12, 0xF0A878), (.36, 0x5E7AA8)); p.lay(blob(x, z, -.36, .10, .055), 0xFBEBC0)
        p.lay(z - ridge(x, .16, .34, 1.7, .9), 0x8A9ABA); m = np.maximum(z - .33 + 1.05 * np.abs(x - .12) ** 1.12 + .02 * noise(x, z * 0, z, 24), -.36 - z); p.lay(m, 0x5E6E92); p.lay(np.maximum(m, x - .10 - .10 * np.sin(z * 14)), 0xF6F9FC); p.lay(np.maximum(m, .20 - z + .03 * np.sin(x * 40)), 0xFFFFFF)
        for i, (u, v, w) in enumerate(((-.02, .02, .10), (-.13, -.07, .12), (.05, -.10, .13), (-.25, -.17, .13), (-.08, -.19, .15), (.13, -.20, .13), (-.38, -.25, .12), (.28, -.26, .12))): p.lay(blob(x, z, u, v, w, w * .75) + .012 * noise(x, z * 0, z, 30), 0xDCE8F2); p.lay(blob(x, z, u - .02, v + .025, w * .8, w * .55) + .012 * noise(x, z * 0, z, 34), 0xFFFFFF)
        firs(p, [(.36, -.20, .22), (.44, -.24, .26), (.50, -.28, .20), (.28, -.30, .13), (-.50, -.32, .20)], 0x2F5C46)
        u, v = -.44, -.255; p.lay(np.minimum(seg(x, z, (u - .05, v - .032), (u + .05, v - .015), .004), blob(x, z, u + .012, v + .040, .012)), 0x2A2A32); p.lay(np.minimum(seg(x, z, (u, v - .02), (u + .010, v + .026), .011), seg(x, z, (u + .008, v + .018), (u + .034, v + .010), .005)), TOM); p.lay(seg(x, z, (u + .008, v + .030), (u - .035, v + .040), .005), CHZ)
    with painted(c, 1.10, .72): canvas(c, 1.10, .72, art)
    moulded(c, 1.10, .72); plate(c, .56, -.395, 'THE AVALANCHE, 1968', .032, -.046)
@piece('chairlift', 2.3, 5200, (IX - .46, 2.06, FL, -90), vox=.0022)
def _(c):   # chair nine, retired
    g, w = wood(0x3C7A56, 0x28563C, 8, .4), wood(OAK, OAK2); [c.box((0, -.18 + k * .105, .44), (1.10, .085, .035), w, .010) for k in range(4)]; [c.box((0, .235 + .02 * k, .56 + k * .125), (1.10, .030, .09), w, .010) for k in range(3)]
    for s in (-1, 1): c.line([(s * .56, -.22, .43), (s * .56, .20, .42), (s * .56, .25, .52), (s * .56, .32, .92)], .022, g, n=4); c.line([(s * .56, .30, .84), (s * .56, .10, .86), (s * .56, -.16, .74), (s * .56, -.20, .45)], .018, g, n=4); c.rod((s * .56, .20, .42), (s * .40, .20, .03), .020, g); c.rod((s * .56, -.20, .42), (s * .40, -.20, .03), .020, g); c.rod((s * .40, -.26, .025), (s * .40, .26, .025), .022, g)
    c.box((0, .335, .90), (.36, .03, .17), CHZ, .012); c.text('CHAIR 9', (0, .318, .985), .054, BLACK, .005); c.ball((.30, .02, .52), (.17, .14, .075), check(0xF6F0E2, 0xC2382C, .05), .02)
def patrol(c):
    for i, (sk, h, st, hat, x, z, j) in enumerate((('fair', 0x7A4A2A, 'short', TOM, -.29, -.02, 1.1), ('brown', 0x2A1D18, 'waves', CHZ, .0, .03, .95), ('tan', 0xB9B2A4, 'short', 0x3A6EA0, .29, -.03, 1.12))):
        s = Sitter(c, x, z, .80, turn=(8, 0, -8)[i])
        with s.head(): s.face(sk, j, brow=mixhex(h, .8), old=i == 2); s.hair(h, st); (s.beard(h, .5), s.tache(h, 1.1)) if i == 2 else None; s.beanie(hat, CREAM, CREAM)
        with s.body(): s.dressed(TOM, 0x7E241C, neck=sk, lapels=False, open_=False); s.on([(.052, -.200), (.082, -.200), (.082, -.260), (.052, -.260)], .010, CREAM); s.on([(.037, -.215), (.097, -.215), (.097, -.245), (.037, -.245)], .010, CREAM)
@piece('patrol', 1.4, 3600, (-IX + .036, 5.28, FL + 2.0, 90))
def _(c):
    def ground(p): p.tone((-.32, 0xE8F0F6), (-.1, 0xBCD6E6), (.32, 0x6E9AC0)); p.lay(p.z - ridge(p.x, .06, .26, 2.0, .4), 0x7E8EAA); p.lay(p.z - ridge(p.x, .0, .16, 2.6, 1.4), 0xEFF5FA)
    with painted(c, .96, .64): canvas(c, .96, .64, ground, .3); patrol(c)
    moulded(c, .96, .64, OAK, OAK2, .055, carved=False); plate(c, .56, -.345, 'SKI PATROL, HUNGRY', .032, -.042)
def nonna(c):
    s = Sitter(c, z=.03, turn=-8)
    with s.head(): s.face('tan', 1.02, brow=0x8A8680, old=True, lip=0x8A2C26); s.hair(0xC9C6C0, 'bun'); s.glasses(0x6B4526)
    with s.body(): s.dressed(0x2C4A3A, neck='tan', lapels=False, open_=False); s.on([(-.070, -.170), (.070, -.170), (.105, -.420), (-.105, -.420)], .010, 0xF6F0E2); [s.on([(g * .055, -.120), (g * .085, -.120), (g * .080, -.180), (g * .050, -.180)][::g], .012, 0xF6F0E2) for g in (-1, 1)]
piece('nonna', .95, 3600, (IX - .036, 5.85, FL + 1.98, -90))(lambda c: portrait(c, .58, .68, nonna, (0x7A4A32, 0x3A2018, 0xD09A62), name='NONNA PIA', plate_w=.40))
@piece('stuck', 1.1, 2600, (1.20, 4.20, CH - .165, 0), vox=.0021)
def _(c):   # thrown a little too well
    d = wood(0xF0DFB8, 0xD2B888, 12, .5); c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .0), (.20, .16, .035)) - .008 * noise(x, y, z * 0, 16), z - .02, .01), d, (-.23, .23, -.19, .19, -.06, .03), .01); [c.line([(x, y, -.015), (x + .008, y, -.015 - h * .6), (x, y, -.015 - h)], .030, d, .013, .02) for x, y, h in ((-.10, .02, .13), (.03, -.05, .19), (.11, .05, .09))]
@piece('stucksign', 1.0, 1500, (1.20, 4.20 - .095, CH - .080, 0))
def _(c): label(c, .62, .115, CREAM, [('STILL UP: SINCE 1983', 0, 0, .036, TOM)], None, .02)
@piece('hanging', 1.5, 5200, (-.45, 6.50, CH - .165, 0), (3.40, 6.50, CH - .165, 180), vox=.0022)
def _(c):   # garlic, salami, peppers
    [c.rod((x, 0, .01), (x, 0, -.05), .006, IRON) for x in (-.30, -.10, .10, .30)]
    c.rod((-.30, 0, -.05), (-.30, 0, -.36), .012, 0xD9C79A); [c.ball((-.30 + .040 * math.cos(k * 2.2), .040 * math.sin(k * 2.2), -.09 - k * .036), (.036, .036, .032), 0xF4EDDC, .004) for k in range(8)]
    for x, h in ((-.10, .34), (.10, .28)): c.rod((x, 0, -.09), (x, 0, -.06 - h), .040, wood(0x8E3A2C, 0xC98A72, 60, .8), .036); [c.torus((x, 0, -.10 - j * .06), .040, .0045, CREAM) for j in range(int(h / .062))]; c.ball((x, 0, -.075), .016, CREAM)
    c.rod((.30, 0, -.05), (.30, 0, -.30), .008, 0x8A7A4A); [c.line([(.30, 0, -.08 - k * .026), (.30 + .035 * math.cos(k * 2.4), .035 * math.sin(k * 2.4), -.11 - k * .026), (.30 + .045 * math.cos(k * 2.4), .045 * math.sin(k * 2.4), -.17 - k * .026)], .015, (TOM, 0xD8582E)[k % 2], .005) for k in range(9)]
@piece('sacks', 1.4, 4200, (3.78, 6.35, FL, -58), vox=.0022)
def _(c):
    for x, y, z, a in ((-.18, .05, 0, 5), (.20, .06, 0, -7), (.02, .06, .40, 3)):
        with c.at((x, y, z), az=a): c.box((0, 0, 0), (.36, .26, .42), wood(0xEFE4CC, 0xCDBB94, 14, .5), .07, sag=.02); c.ball((0, 0, .44), (.10, .06, .035), 0xE0D0AC, .02); c.text('FLOUR', (0, -.132, .23), .080, GRN, .006)
    crate_ = c.at((.02, -.36, 0), az=8); crate_.__enter__(); crate(c, .46, .30, .20); rng = np.random.default_rng(3); [c.ball((x, y, .185 + .035 * ((i * 3) % 2)), .052, wood(0xD0382A, 0xA0261C, 20, .4), .003) for i, (x, y) in enumerate([(a, b) for a in (-.15, -.05, .05, .15) for b in (-.07, .05)])]; crate_.__exit__()
@piece('mousedoor', .5, 1500, (-IX + .058, 4.72, FL + .14, 90), vox=.0021)
def _(c):   # the reason there is a pie called MOUSE TRAP
    q = wood(TOM, 0x7E241C, 20, .4); arch = lambda r, y0, y1, h: c.P(lambda x, y, z: smax(np.maximum(np.where(z > .115, np.hypot(x, z - .115), np.abs(x)) - r, -z), np.maximum(y0 - y, y - y1), .004), h, (-r, r, y0, y1, 0, .115 + r), .003); arch(.056, -.012, .004, OAK2); arch(.043, -.019, -.004, q); c.ball((.026, -.022, .062), .006, BRASS); c.box((0, -.030, -.004), (.14, .05, .012), OAK, .003); c.slab([(-.030, 0), (.030, 0), (.030, .026)], .024, CHZ, (.075, -.032, .010), .003); c.text('NO. 1/2', (0, -.020, .092), .016, CREAM, .002)
WIN = max((h for h in R.holes if h[2] > FL + .3), key=lambda h: h[1] - h[0])
@piece('basil', .7, 1700, *[(x, R.Y0 + .055, WIN[2] + .006, a) for x, a in ((WIN[0] + .22, 0), (WIN[0] + .42, 70), (WIN[1] - .24, 140))], vox=.0021)
def _(c): c.lathe([(0, 0), (.040, 0), (.052, .075), (.056, .075), (.056, .092), (0, .092)], wood(0xB4694A, 0x82462E, 24, .5), r=.004); rng = np.random.default_rng(9); [c.ball((r_ * math.cos(a), r_ * math.sin(a), z), (.026, .022, .012), (0x5C9A3E, 0x77B04E, 0x4A8232)[i % 3], .003) for i in range(26) for a, r_, z in ((rng.uniform(0, tau), rng.uniform(0, .055), rng.uniform(.10, .19)),)]
piece('clock', 1.2, 800, (3.55, Y1 - .04, FL + 2.30, 0))(lambda c: clock(c, .20, wood(GRN, GRN2)))
piece('plant', 1.5, 1500, (.62, .52, FL, 0, 1.2))(lambda c: pot_plant(c, 15, .16))
piece('mat', 1.8, 300, (1.85, .75, FL + .002, 0))(lambda c: c.box((0, 0, 0), (1.15, .68, .018), checks(GRN2, 0x1E4230, .14, CHZ, .010), .008))
def glass(): return [boxes('case', panes(CX - .68, CY, FL + 1.09, 1.66, .56, .36))]
def solids():
    return boxes('PizzaInside-colonly', [R.floor(), (OX, OY, FL, 2.66, 1.96, 2.7), (CX, CY, FL, 3.7, .86, 1.45), (1.65, Y1 - .34, FL, 3.95, .68, 1.2), (IX - .40, 4.62, FL, .76, 1.0, 1.6), (3.85, 3.35, FL, .42, .42, 1.3), (3.6, .62, FL, .5, .5, 1.8), (.62, .52, FL, .4, .4, .8), (IX - .46, 2.06, FL, .72, 1.24, 1.0), (3.78, 6.35, FL, .85, .85, .8)] + [(x, y, FL, .98, .98, .8) for x, y in TB] + [(x, y, FL, .46, .46, .9) for x, y, _, _ in CH_AIR])
VIEWS = {'in': ((1.8, .5, 2.0), (-.8, 6, 1.4)), 'oven': ((-1.2, 4.9, 2.0), (-2.7, 8, 1.4)), 'counter': ((1.8, 4.2, 2.0), (1.2, 7.4, 1.6)), 'tables': ((1.6, 3.6, 2.1), (-2.4, 2.2, 1.0)), 'right': ((-1.4, 3.2, 2.0), (4.2, 3.6, 1.2)), 'lift': ((1.9, 2.4, 2.05), (4.2, 2.0, 1.8)), 'nonna': ((2.6, 5.0, 2.0), (4.3, 6.0, 2.2)), 'skis': ((-2.0, 3.0, 2.1), (-4.2, 2.6, 2.2)), 'patrol': ((-2.6, 4.4, 2.0), (-4.3, 5.3, 2.2)), 'mouse': ((-2.9, 4.2, 1.3), (-4.3, 4.72, .5)), 'stuck': ((1.5, 2.6, 2.0), (1.2, 4.2, 2.9)), 'back': ((3.4, 7.3, 2.1), (-1.0, 2.2, 1.2))}
if __name__ == '__main__': SHOP.build('clay_pizza_in', glass, solids, views=VIEWS, size=2048)
