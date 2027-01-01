"""
Hollis Oil & Gas inside, in clay: the red and cream floor, two aisles of snacks, the lit coolers, the coffee and slush corner and
the counter. The same layout the plain one had (gas_station.py keeps the glass, the markers and the walls); the service bay is
build_garage_inside.py. See clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_gas_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *
from build_grocery_inside import GOODF, STOCK

IX, Y0, Y1, FL, CH = 3.95, .10, 5.18, .22, 2.95
SHOP = Shop('GasIn'); piece, glows = SHOP.piece, SHOP.glows
WZ, HOLES = (.82, 2.70), [(-3.93, -.68, .84, 2.68), (-.57, .57, FL - .3, 2.68), (.68, 3.93, .84, 2.68)]
R = Room(SHOP, IX, Y0, Y1, FL, CH, HOLES)
RED, RED2, WHITE, WHITE2, BLUE, BLUE2, YEL, YEL2, GRN, ORG, PLUM, WAL, WAL2, BLACK = 0xC63B31, 0x93261F, 0xF2ECDC, 0xD6CCB6, 0x3A6EA8, 0x264C7A, 0xEDBB3E, 0xB98A24, 0x4E8A4E, 0xD8742A, 0x8A3A8E, 0x7A4E2E, 0x4E3019, 0x2E2C30
white, red, blue, yel, walnut, steel = wood(WHITE, WHITE2, 6, .4), wood(RED, RED2, 6, .45), wood(BLUE, BLUE2, 8, .45), wood(YEL, YEL2, 8, .45), lambda ax=2: grain(WAL, WAL2, ax, 26, .6), wood(0xC9CED2, 0x959CA2, 12, .4)
KX, KY0, KY1, CT = -2.75, .95, 3.2, FL + 1.045
CX0, CX1, CD, CF = -.9, 2.7, .72, Y1 + .02 - .72                      # the coolers: x, depth, their front
SX1, BT, MX = -1.15, FL + .97, -1.8
def behind(x, y, z): return (y > Y1 - .1) & (x > CX0 + .1) & (x < CX1 - .1) & (z < FL + 2.2) | (y > Y1 - .1) & (x < SX1 - .1) & (z < FL + .85)
@piece('wains', 7.2, 9500, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: (R.inn(x, y) < .004) | behind(x, y, z))
def _(c):   # walnut boards, a groove between two
    j = lambda x, y: .10 - np.abs((R.run(x, y) / .20) % 1 - .5) * .20; g = grain(0x9A6A42, 0x6A4326, 2, 22, .55)
    c.P(lambda x, y, z: smax(smax(R.inn(x, y) - .012 - .018 * ss(j(x, y), .002, .014), np.maximum(FL - z, z - FL - 1.10), .008), R.cut(x, y, z), .008), lambda x, y, z: mix(g(x, y, z), WAL2, .8 * (1 - ss(j(x, y), .002, .012))), R.box(FL - .01, FL + 1.12), .004)
R.plaster(FL + 1.08, 0xF0E8D4, 0xDCCFB0, hide=behind)
R.rails((FL + 1.12, .032, .05, white), (FL + .07, .07, .045, wood(WAL2, 0x352010)), (CH - .06, .05, .06, red), hide=lambda x, y, z: behind(x, y, z) | (z < FL + 1.9) & ((x > IX - .1) & (y > 1.12) & (y < 3.38) | (x < -IX + .1) & (y > KY0 + .03) & (y < KY1 - .03) & (z > FL + .9)))
@piece('ceiling', 7.2, 2600, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: n[:, 2] > .3)
def _(c):   # soft square tiles in a grid
    e = lambda x, y: np.minimum(.31 - np.abs((x / .62) % 1 - .5) * .62, .31 - np.abs((y / .62) % 1 - .5) * .62); c.P(lambda x, y, z: np.maximum(-R.inn(x, y), np.abs(z - CH + .008) - .014 - .014 * ss(e(x, y), .012, .035) + .010 * (e(x, y) < .008)), lambda x, y, z: mix(mix(paint(len(x), 0xF0EADB), 0xD9CFBA, .35 * hash2(np.floor(x / .62), np.floor(y / .62))), 0xB9AF9A, .7 * bump(e(x, y), .016, .010)), R.box(CH - .06, CH + .02), .004)
R.checker(0xC2443A, 0x9A2E28, 0xF0E8D6, 0xD8CCB2, .36)
@piece('sills', 5, 1700, (0, 0, 0, 0))
def _(c):   # the storefront's inner board, and the header over the glass
    for g in (-1, 1): c.box((g * 2.29, Y0 + .05, .775), (3.32, .16, .06), white, .024); c.box((g * .625, Y0 + .02, FL), (.10, .07, 2.46), white, .025)
    c.box((0, Y0 + .02, 2.665), (2 * IX, .08, .08), white, .025)

# ---------------------------------------------------------------- what they sell
GOODS = {}
def good(name, w, h, tris, S=1.0):
    def reg(f): GOODS[name] = (w, h, S, tris, f); return f
    return reg
for f_ in GOODF:   # some of what Walt sells, too
    n_, S_, t_, v_ = f_.args
    if n_ in ('box_flakes', 'box_cocoa', 'box_tea', 'jar_jam', 'jar_honey', 'bag_coffee', 'bottle_syrup') or n_.startswith('tin') and len([k for k in GOODS if k.startswith('tin')]) < 3: GOODS[n_] = (*STOCK[n_], S_, t_, f_)
CHIPS = ((RED, YEL, 'CHIPS'), (YEL, RED, 'CORN'), (0x3F7A52, WHITE, 'NUTS'), (BLUE, YEL, 'PUFFS'))
def chips(c, a, b, t): c.P(lambda x, y, z: smax(np.abs(y) - .008 - .040 * np.sqrt(np.clip(1 - (x / .080) ** 2, 0, 1) * np.clip(1 - ((z - .105) / .098) ** 2, 0, 1)), np.maximum(np.abs(x) - .076, np.abs(z - .105) - .104), .006), lambda x, y, z: np.where((np.abs(z - .105) > .088)[:, None], rgb(0xD5DBDE), mix(paint(len(x), a), 0x3A2020, .12 * ss(noise(x, y, z, 30), 0, 1))), (-.08, .08, -.055, .055, 0, .212), .003); c.ball((0, -.040, .112), (.052, .014, .036), b); c.text(t, (0, -.050, .112), .0225 if len(t) < 5 else .0185, a if a != YEL else CREAM, .006)
for k, q in enumerate(CHIPS): good('chips%d' % k, .162, .212, 260)(lambda c, q=q: chips(c, *q))
POPS = ((RED, WHITE), (GRN, YEL), (ORG, WHITE), (0x5A3A86, 0xF0C860))
for k, (a, b) in enumerate(POPS):
    @good('pop%d' % k, .074, .124, 110)
    def _(c, a=a, b=b): c.lathe([(0, 0), (.026, 0), (.034, .010), (.034, .108), (.027, .120), (0, .120)], lambda x, y, z, a=a, b=b: np.where((np.abs(z - .06 - .012 * np.sin(np.arctan2(y, x) * 2)) < .014)[:, None], rgb(b), np.where(((z < .009) | (z > .110))[:, None], rgb(0xD5DBDE), rgb(a))), r=.003); c.torus((0, 0, .120), .026, .003, 0xD5DBDE)
    @good('sodab%d' % k, .078, .27, 130)
    def _(c, a=a, b=b): c.lathe([(0, 0), (.032, 0), (.034, .11), (.028, .15), (.013, .20), (.013, .25), (0, .25)], wood(a, 0x2A1A14, 14, .35), r=.004); c.cyl((0, 0, .248), .017, .016, b, .004); c.lathe([(0, .055), (.0365, .055), (.0365, .105), (0, .105)], CREAM, r=.002); c.ball((0, -.036, .080), (.016, .006, .016), a)
@good('oilcan', .115, .175, 200)
def _(c): c.cyl((0, 0, 0), .050, .165, red, .006); c.lathe([(0, .045), (.0525, .045), (.0525, .125), (0, .125)], CREAM, r=.003); c.text('OIL', (0, -.052, .085), .044, RED, .016); [c.torus((0, 0, z), .050, .005, 0xD5DBDE) for z in (.004, .164)]
@good('coolant', .16, .25, 240)
def _(c): c.box((0, 0, 0), (.145, .08, .20), blue, .022); c.cyl((.035, 0, .195), .020, .045, YEL, .006); c.rod((-.055, 0, .20), (-.055, 0, .225), .010, BLUE); c.rod((-.055, 0, .225), (.02, 0, .225), .010, BLUE); c.box((0, -.040, .05), (.105, .010, .095), CREAM, .008); c.text('FREEZE', (0, -.045, .098), .0165, BLUE, .004)
@good('warmers', .115, .15, 160)
def _(c): c.box((0, 0, 0), (.105, .07, .145), wood(ORG, 0xA8521A, 12), .008); c.ball((0, -.035, .088), (.034, .008, .034), YEL); c.text('WARM', (0, -.036, .030), .021, CREAM, .012)
@good('battery', .12, .13, 160)
def _(c): c.box((0, 0, 0), (.108, .015, .125), CREAM, .004); [c.cyl((x, -.018, .022), .014, .060, BLACK, .003) for x in (-.032, 0, .032)]; [c.cyl((x, -.018, .080), .014, .018, YEL, .003) for x in (-.032, 0, .032)]; c.box((0, -.010, .106), (.10, .010, .016), RED, .003)
G = {k: v[:2] for k, v in GOODS.items()}; PL, rng = {}, np.random.default_rng(17)
SNACK, DRINK, MOTOR, PANTRY = ('chips',), ('pop', 'sodab'), ('oil', 'cool', 'warm', 'batt'), ('box', 'jar', 'tin', 'bag', 'bottle')
GXS, GY0, GY1, GZ = (-.85, 1.15), 1.6, 3.4, (.18, .52, .86, 1.2)
for g, gx in enumerate(GXS):
    for s in (-1, 1):
        for i, z in enumerate(GZ): fill(PL, G, rng, (gx + s * .23, GY0 + .03, FL + z + .010), (0, 1), GY1 - GY0 - .06, 90 * s, .31 if i < 3 else .24, (PANTRY, SNACK, PANTRY, SNACK)[(i + g + (s > 0)) % 4])
    for ey, s in ((GY0, -1), (GY1, 1)):
        for i, z in enumerate((.18, .55, .92)): fill(PL, G, rng, (gx - .36, ey + s * .21, FL + z + .010), (1, 0), .72, 0 if s < 0 else 180, .30, (MOTOR if g else PANTRY, SNACK, ('pop',) if s < 0 else SNACK)[i])
WSZ = (.15, .55, .95, 1.35, 1.75)
for i, z in enumerate(WSZ):
    for y in (1.13, 2.27): fill(PL, G, rng, (IX - .20, y, FL + z + .001), (0, 1), 1.10, -90, .36, (MOTOR, MOTOR, PANTRY, MOTOR, ('box', 'warm', 'bag'))[i])
for z in (.9, 1.3, 1.7): fill(PL, G, rng, (-IX + .17, KY0 + .06, FL + z + .011), (0, 1), KY1 - KY0 - .12, 90, .33, ('tin', 'jar', 'batt', 'warm', 'oil', 'box_t'))
DW = (CX1 - CX0) / 3
for k in range(3):
    for r in range(5): fill(PL, G, rng, (CX0 + k * DW + .09, CF + .17, FL + .205 + r * .38), (1, 0), DW - .18, 0, .34, ('pop',) if r % 2 else ('sodab',))
for n, p in PL.items(): piece(n, GOODS[n][2], GOODS[n][3], *p)(GOODS[n][4])

# ---------------------------------------------------------------- the aisles and the shelves
@piece('gondola', 2.4, 3400, *[(gx, (GY0 + GY1) / 2, FL, 90) for gx in GXS])
def _(c):
    L = GY1 - GY0; c.box((0, 0, 0), (L, .78, .14), red, .03); c.box((0, 0, .1), (L, .045, 1.34), white, .010); c.box((0, 0, 1.42), (L + .06, .10, .055), red, .022)
    for g in (-1, 1):
        c.box((g * L / 2, 0, 0), (.05, .80, 1.40), red, .022)
        for z in GZ: c.box((0, g * .215, z - .018), (L - .05, .37, .028), white, .008); c.box((0, g * .402, z - .034), (L - .05, .020, .060), yel, .008)
        for z in (.18, .55, .92): c.box((g * (L / 2 + .20), 0, z - .018), (.36, .76, .028), white, .008); c.box((g * (L / 2 + .385), 0, z - .034), (.020, .76, .060), yel, .008)
for i, t in enumerate(('SNACKS', 'TREATS')):
    piece('header%d' % i, 1.2, 700, (GXS[i], GY0 - .03, FL + 1.22, 0), (GXS[i], GY1 + .03, FL + 1.22, 180))(lambda c, t=t: (c.box((0, -.02, 0), (.70, .035, .22), yel, .03), c.text(t, (0, -.037, .11), .115, RED, .012)))
@piece('clip', 1.2, 900, *[(gx + .30, GY0 - .405, FL + .87, 0) for gx in GXS])
def _(c):   # a strip of peanuts and jerky off the shelf's edge
    c.box((0, 0, -.60), (.022, .012, .62), 0xD5DBDE, .003)
    for k in range(5): c.ball((.0, -.026, -.09 - k * .118), (.052, .018, .046), (RED, YEL, GRN, ORG, BLUE)[k]); c.ball((0, -.040, -.09 - k * .118), (.028, .008, .020), CREAM)
@piece('wallshelf', 2.6, 2000, (IX - .19, 2.25, FL, -90), hide=lambda x, y, z, n: x > IX - .012)
def _(c): shelves(c, 2.34, .36, WSZ, 2.02, 3, 0xA87648, 0x6E4826, back=wood(0x8A6240, 0x5E4026, 6, .5))
@piece('backshelf', 2.6, 1500, (-IX + .16, (KY0 + KY1) / 2, FL + .84, 90), hide=lambda x, y, z, n: x < -IX + .012)
def _(c): shelves(c, KY1 - KY0, .30, (.06, .46, .86), 1.20, 3, 0xA87648, 0x6E4826, back=wood(0x8A6240, 0x5E4026, 6, .5))

# ---------------------------------------------------------------- the coolers, the ice
@piece('cooler', 3.4, 5200, ((CX0 + CX1) / 2, CF, FL, 0), vox=.0026)
def _(c):
    W = CX1 - CX0; c.box((0, CD / 2 + .02, 0), (W, CD - .04, .14), red, .02); c.box((0, CD / 2, 2.12), (W, CD, .18), white, .03); c.box((0, CD - .03, .1), (W - .04, .04, 2.05), 0xDCE8EE, .006)
    for x in (-W / 2 + .03, W / 2 - .03): c.box((x, CD / 2, 0), (.06, CD, 2.28), white, .02)
    for k in range(3):
        a = -W / 2 + k * DW; m = a + DW / 2
        for r in range(5): c.box((m, CD / 2 - .02, .19 + r * .38), (DW - .05, CD - .16, .016), steel, .005); c.box((m, .075, .168 + r * .38), (DW - .08, .018, .040), yel, .006)
        for x in (a + .035, a + DW - .035): c.box((x, -.005, .12), (.065, .055, 2.04), steel, .018)
        for z in (.10, 2.09): c.box((m, -.005, z), (DW - .01, .055, .075), steel, .018)
        c.rod((a + DW - .10, -.065, .92), (a + DW - .10, -.065, 1.42), .016, red); [c.rod((a + DW - .10, -.065, z), (a + DW - .10, -.01, z), .012, steel) for z in (.95, 1.39)]
@piece('coldsign', 2.6, 1500, ((CX0 + CX1) / 2, CF - .01, FL + 2.45, 0))
def _(c): c.box((0, 0, -.155), (CX1 - CX0 + .04, .10, .31), red, .035); c.text('COLD DRINKS', (0, -.052, 0), .185, CREAM, .018); [c.box((0, -.05, z), (CX1 - CX0 - .06, .014, .018), CREAM, .006) for z in (-.128, .112)]; [snowflake(c, (g * 1.42, -.052, 0), .085) for g in (-1, 1)]
def snowflake(c, p, r, col=CREAM, w=.010):
    for k in range(3):
        a = k * pi / 3; d = np.array((math.cos(a), 0, math.sin(a))); q = np.array(p); c.rod(q - d * r, q + d * r, w, col)
        for g in (-1, 1):
            for h in (-1, 1): b = a + h * .8; c.rod(q + g * d * r * .55, q + g * d * r * .55 + g * np.array((math.cos(b), 0, math.sin(b))) * r * .34, w * .8, col)
@piece('ice', 1.6, 1500, (3.25, Y1 - .38, FL, 0))
def _(c): c.box((0, 0, .04), (.95, .70, .80), white, .05); c.box((0, 0, 0), (.90, .64, .06), BLACK, .02); c.box((0, 0, .825), (.99, .74, .085), blue, .035); c.rod((-.14, -.385, .865), (.14, -.385, .865), .016, steel); c.text('ICE', (0, -.350, .50), .24, BLUE, .022); [snowflake(c, (g * .33, -.352, .50), .075, 0x8FBAD8) for g in (-1, 1)]; c.box((0, -.350, .20), (.80, .012, .03), blue, .008)

# ---------------------------------------------------------------- the counter
@piece('counter', 2.8, 3600, (KX, (KY0 + KY1) / 2, FL, 90), vox=.0027)
def _(c):
    L = KY1 - KY0; c.box((0, 0, 0), (L, .60, .98), walnut(2), .03); c.box((0, 0, 0), (L + .02, .66, .11), BLACK, .025); c.box((0, 0, .975), (L + .10, .76, .07), white, .028, .008); c.box((0, 0, .985), (L + .115, .775, .028), red, .012); panels(c, -L / 2 + .04, L / 2 - .04, 4, -.302, .16, .74, RED, RED2)
piece('register', 1.7, 2200, (KX - .05, 2.56, CT, -90, .90))(made(DINER, 'register'))
@piece('candyrack', 1.8, 1600, (KX + .47, 1.90, FL, 90))
def _(c):
    for g in (-1, 1): c.box((g * .67, .04, .02), (.03, .24, .80), steel, .012)
    for k in range(3): z, y = .26 + k * .22, -.02 + k * .045; c.box((0, y, z), (1.32, .18, .020), steel, .006); c.box((0, y - .088, z), (1.32, .014, .055), yel, .006)
BARS = {k: [] for k in range(4)}; rng = np.random.default_rng(3)
for k in range(3):
    last = -1
    for j in range(12):
        n = [m for m in range(4) if m != last][int(rng.integers(3))] if j % 2 == 0 else last; last = n; BARS[n].append((KX + .50 - k * .045, 1.90 - .605 + j * .11, FL + .281 + k * .22, 90 + rng.uniform(-3, 3)))
for k, (a, b, t) in enumerate(((RED, CREAM, 'NUTTY'), (BLUE, YEL, 'MOON'), (0x6A3A22, YEL, 'FUDGE'), (YEL, RED, 'CHEW'))):
    @piece('bar%d' % k, 1, 260, *BARS[k])
    def _(c, a=a, b=b, t=t): [c.box((0, .035 * j, .022 * (j + 1) - .022), (.095, .13, .024), wood(a, BLACK, 20, .15), .008) for j in range(2)]; c.box((0, -.065, .001), (.080, .010, .030), a, .004); c.text(t, (0, -.045, .025), .016, b, .004, up=True) ; c.box((0, .035, .044), (.075, .07, .006), b, .003)
@piece('gum', 1.1, 1500, (KX + .05, 1.25, CT, 90))
def _(c):
    c.lathe([(0, 0), (.075, 0), (.060, .05), (.050, .10), (0, .10)], red, r=.008); c.box((0, -.060, .035), (.035, .03, .035), steel, .006); rng = np.random.default_rng(2)
    for i in range(46):
        a, b = rng.uniform(0, tau), rng.uniform(-1, .75); r = math.sqrt(1 - b * b) * .068; c.ball((r * math.cos(a), r * math.sin(a), .175 + .068 * b), .0165, (RED, YEL, GRN, BLUE, ORG, CREAM, 0xE08AAE)[i % 7])
    c.lathe([(0, .245), (.052, .245), (.040, .275), (.012, .29), (0, .29)], red, r=.006)
@piece('lottery', 1.1, 1000, (KX + .05, 1.72, CT, 90))
def _(c):
    c.box((0, 0, 0), (.26, .16, .04), blue, .012)
    with c.at((0, .02, .03), ax=-14): c.box((0, 0, 0), (.25, .04, .27), blue, .014); [c.box((-.075 + i * .075, -.024, .035 + j * .10), (.062, .012, .085), (YEL, GRN, ORG, RED, CREAM, 0x8FBAD8)[i + 3 * j], .004) for i in range(3) for j in range(2)]; c.text('LUCKY', (0, -.020, .245), .042, YEL, .006)
@piece('priceboard', 2.4, 2200, (-IX, (KY0 + KY1) / 2, FL + 2.42, 90))
def _(c): hungboard(c, 2.0, .54, (('HOT COFFEE  1', 0, .15, .105, CREAM), ('HAND WARMERS  1', 0, .005, .105, YEL), ('BAIT - MAPS - ICE', 0, -.145, .105, CREAM)), 0x2E3A34)
@piece('phone', 1.2, 1300, (-IX, .56, 1.62, 90))
def _(c):   # new: a pay phone, for whoever's car didn't make it
    c.box((0, -.05, -.22), (.27, .10, .46), wood(BLACK, 0x1C1A1E, 12), .03); c.box((0, -.105, .02), (.22, .02, .17), steel, .010); c.torus((.02, -.118, .10), .050, .010, BLACK, axis=1); c.ball((.02, -.118, .10), (.018, .010, .018), CREAM)
    for k in range(8): a = k * tau / 9 + .5; c.ball((.02 + .049 * math.cos(a), -.128, .10 + .049 * math.sin(a)), .0075, CREAM)
    c.box((.03, -.105, -.16), (.10, .02, .05), steel, .006); c.rod((-.175, -.085, -.02), (-.175, -.085, .17), .020, BLACK); [c.ball((-.175, -.095, z), (.034, .040, .030), BLACK) for z in (-.035, .185)]; c.box((-.14, -.06, .05), (.05, .05, .05), steel, .01); c.line([(-.175, -.09, -.06), (-.17, -.08, -.32), (-.06, -.08, -.36), (.02, -.07, -.21)], .009, 0x9AA0A6); c.box((0, -.03, .26), (.34, .05, .13), blue, .015); c.text('PHONE', (0, -.056, .325), .066, CREAM, .008)

# ---------------------------------------------------------------- coffee and slush
@piece('coffeebar', 3, 3000, ((-IX + SX1) / 2, Y1 - .30, FL, 0), vox=.0028)
def _(c): L = SX1 + IX; c.box((0, 0, 0), (L, .60, .90), walnut(2), .03); c.box((0, 0, 0), (L, .64, .11), BLACK, .02); c.box((0, -.01, .895), (L + .03, .66, .075), white, .028, .008); c.box((0, -.01, .91), (L + .045, .675, .028), red, .012); panels(c, -L / 2 + .05, L / 2 - .05, 4, -.302, .16, .66, WHITE, WHITE2)
@piece('brewer', 1.5, 2000, (-IX + .52, Y1 - .27, BT, 0))
def _(c):
    k_ = wood(0x3A383C, BLACK, 10); c.box((0, 0, 0), (.78, .42, .055), k_, .018); c.box((0, .12, .04), (.76, .18, .46), k_, .03); c.box((0, 0, .40), (.78, .42, .16), k_, .03); c.box((0, -.205, .435), (.66, .02, .085), red, .012); c.text('COFFEE', (0, -.216, .478), .060, CREAM, .008)
    for x in (-.25, 0, .25): c.cyl((x, -.08, .05), .085, .014, 0x5A3028, .005); c.lathe([(0, .36), (.045, .36), (.060, .41), (0, .41)], steel, (x, -.08, 0), .006); c.lathe([(0, .062), (.070, .062), (.082, .11), (.074, .165), (.050, .205), (0, .205)], lambda X, Y, Z: np.where((Z > .165)[:, None], rgb(0xC9D3D6), mix(paint(len(X), 0x4A2A18), 0x2A160C, .5)), (x, -.08, 0), .006); c.torus((x, -.08, .205), .050, .010, (ORG if x == 0 else k_)); c.line([(x + .055, -.10, .195), (x + .125, -.125, .185), (x + .120, -.125, .10), (x + .078, -.105, .095)], .011, BLACK)
@piece('cups', 1.3, 900, (-IX + 1.17, Y1 - .42, BT, 0))
def _(c):
    for i, x in enumerate((-.12, 0, .12)): n = 9 - 2 * i; c.lathe([(0, 0), (.034, 0), (.045, .10), (0, .10)], CREAM, (x, 0, 0), .003); [c.torus((x, 0, .10 + j * .022), .045, .0065, CREAM if j % 3 else RED) for j in range(n)]
@piece('creamer', 1.1, 700, (-IX + 1.45, Y1 - .44, BT, 0))
def _(c): crate(c, .30, .15, .08, PINE, PINE2, 1); [c.box((-.10 + k * .028, 0, .025), (.020, .085, .085), (CREAM, 0xE08AAE, 0x8FBAD8)[k % 3], .004) for k in range(5)]; [c.cyl((.07 + .038 * (k % 2), -.025 + .05 * (k // 2), .025), .017, .045, CREAM, .004) for k in range(4)]
@piece('slush', 1.7, 2600, (MX, Y1 - .32, BT, 0))
def _(c):
    c.box((0, 0, 0), (.64, .46, .34), steel, .035); c.box((0, -.225, .05), (.50, .05, .05), BLACK, .012); c.box((0, 0, .885), (.70, .44, .21), yel, .05); c.text('SLUSH', (0, -.220, .99), .135, RED, .018)
    for x, h in ((-.155, BLUE), (.155, RED)): c.cyl((x, -.02, .33), .140, .03, steel, .01); c.cyl((x, -.02, .858), .140, .035, steel, .01); c.box((x, -.245, .20), (.075, .07, .08), steel, .015); c.rod((x, -.26, .20), (x, -.26, .165), .016, steel, .012); c.rod((x, -.265, .28), (x, -.285, .355), .013, h); c.ball((x, -.287, .365), .022, h); c.torus((x, -.02, .60), .132, .008, CREAM)
for n, col, x in (('GasSlushBlueClay', 0x2A8AE8, -.155), ('GasSlushRedClay', 0xE0303A, .155)): glows(n, col, .55, 1.4, 300, (MX + x, Y1 - .34, BT, 0))(lambda c: c.P(lambda x, y, z: np.maximum(np.hypot(x, y) - .125 + .004 * np.sin(np.arctan2(y, x) * 3 + z * 40), np.abs(z - .61) - .26), 0, (-.13, .13, -.13, .13, .34, .88), .003))

# ---------------------------------------------------------------- about the room
@piece('mapspinner', 1.8, 2400, (3.0, .95, FL, 0))
def _(c):
    c.lathe([(0, 0), (.23, 0), (.21, .035), (.03, .06), (0, .06)], BLACK, r=.01); c.rod((0, 0, .02), (0, 0, 1.70), .017, steel)
    for t in range(3):
        z = .62 + t * .33; [c.torus((0, 0, z + d), .125, .008, steel) for d in (.0, .16)]
        for k in range(8):
            with c.at((0, 0, z), az=k * 45 + t * 10):
                with c.at((0, -.138, .010), ax=-7): h = (0x7FA35A, 0x9FC0D6, YEL, 0xD9534F, 0xE9D9AE)[(k + 2 * t) % 5]; c.box((0, 0, 0), (.100, .016, .215), h, .004); c.box((0, -.007, .13), (.080, .008, .060), CREAM, .003); c.line([(-.034, -.010, .03), (-.01, -.010, .07), (.012, -.010, .05), (.036, -.010, .10)], .005, RED if h != 0xD9534F else CREAM, n=3)
    c.box((0, 0, 1.63), (.38, .03, .16), blue, .02)
    for f in (0, 180):
        with c.at((0, 0, 1.71), az=f): c.text('MAPS', (0, -.015, 0), .085, CREAM, .010)
@piece('trash', 1.3, 900, (-1.15, .45, FL, 0))
def _(c): c.lathe([(0, 0), (.175, 0), (.200, .56), (0, .56)], wood(0x3F7A52, 0x2A5638, 8), r=.012, ribs=14, rib=.006); c.torus((0, 0, .56), .198, .018, steel); c.lathe([(0, .57), (.195, .57), (.13, .68), (0, .70)], wood(0x3F7A52, 0x2A5638, 8), r=.012); c.box((0, -.150, .60), (.17, .06, .055), BLACK, .012); c.text('THANKS', (0, -.196, .32), .040, CREAM, .030)
@piece('mat', 1.8, 900, (0, .66, FL, 0))
def _(c): c.box((0, 0, -.004), (1.10, .80, .022), wood(BLACK, 0x1C1A1E, 14), .010); c.box((0, 0, .004), (.98, .68, .020), wood(0x9A3A30, 0x6E2620, 16, .6), .009); c.text('MIND THE SNOW', (0, 0, .023), .095, CREAM, .006, up=True)
@piece('shovels', 2.0, 2000, (-3.60, .46, FL, 0))
def _(c):   # new: snow shovels in a keg
    st = wood(0x9A6B40, 0x6B4423, 10, .5); c.lathe([(0, 0), (.150, 0), (.180, .17), (.155, .36), (.135, .36), (.135, .32), (0, .32)], st, r=.01, ribs=12, rib=.005); [c.torus((0, 0, z), r, .011, IRON) for z, r in ((.07, .168), (.28, .172))]
    for x, y, a, b, h in ((-.05, .03, -6, 4, RED), (.06, .02, 7, 3, BLUE), (.0, -.05, 1, -5, YEL)):
        with c.at((x, y, .30), ax=b, ay=a): c.rod((0, 0, 0), (0, 0, .82), .014, grain(0xC9A06A, 0x9A7444, 2, 40)); c.slab([(-.11, .78), (.11, .78), (.12, 1.02), (.09, 1.07), (-.09, 1.07), (-.12, 1.02)], .022, h, (0, 0, 0), .010); c.rod((0, -.012, .78), (0, -.012, .94), .013, h)
@piece('moose', 1.5, 1400, (IX, .60, 2.32, -90))
def _(c):   # new: a road sign that came off a bad week
    with c.at((0, -.016, 0), ay=45): c.box((0, 0, -.24), (.48, .022, .48), yel, .010); c.P(lambda x, y, z: np.maximum(np.abs(np.maximum(np.abs(x), np.abs(z)) - .212) - .007, np.abs(y + .011) - .004), BLACK, (-.23, .23, -.018, -.006, -.23, .23), .002)
    with c.at((0, -.030, -.01)): c.ball((-.01, 0, .0), (.095, .010, .055), BLACK); c.ball((-.075, 0, .045), (.045, .010, .050), BLACK); c.ball((-.135, 0, .065), (.045, .010, .024), BLACK); [c.rod((x, 0, -.03), (x + d, 0, -.135), .013, BLACK) for x, d in ((-.075, -.01), (-.045, .01), (.050, -.01), (.075, .012))]; c.line([(-.10, 0, .10), (-.04, 0, .125), (.03, 0, .13)], .014, BLACK); [c.rod((x, 0, .12), (x, 0, .165), .009, BLACK) for x in (-.07, -.03, .01, .03)]
@piece('neonback', 1.8, 900, (-IX + .72, Y1, FL + 2.18, 0))
def _(c): c.box((0, -.02, -.17), (1.16, .04, .34), wood(BLACK, 0x1C1A1E, 14), .03)
@piece('neonback2', 1.8, 900, (IX, 2.25, FL + 2.38, -90))
def _(c): c.box((0, -.02, -.155), (1.20, .04, .31), wood(BLACK, 0x1C1A1E, 14), .03)
@piece('neonback3', 1.4, 500, (2.3, Y0 + .10, FL + 2.0, 0))
def _(c): c.box((0, 0, -.14), (.66, .03, .28), wood(BLACK, 0x1C1A1E, 14), .03); [c.rod((g * .26, 0, .12), (g * .26, 0, .50), .006, steel) for g in (-1, 1)]
glows('GasNeonOrangeClay', 0xFF8A3A, 3.0, 1.6, 900, (-IX + .72, Y1 - .042, FL + 2.18, 0))(lambda c: c.text('COFFEE', (0, 0, 0), .23, 0, .016, wall=.002))
glows('GasNeonBlueClay', 0x5AB4FF, 3.0, 1.6, 900, (IX - .042, 2.25, FL + 2.38, -90))(lambda c: c.text('SNACKS', (0, 0, 0), .22, 0, .016, wall=.002))
glows('GasNeonRedClay', 0xFF3A30, 3.0, 1.2, 700, (2.3, Y0 + .083, FL + 2.0, 0))(lambda c: c.text('OPEN', (0, 0, 0), .19, 0, .014, wall=.002))
TUBES = [(x, y, CH - .012, 0) for x, y in ((-1.7, 1.5), (1.4, 1.5), (-1.7, 3.6), (1.4, 3.6))]
piece('fixture', 1.8, 600, *TUBES)(lambda c: (c.box((0, 0, -.055), (1.28, .34, .06), white, .02), [c.box((g * .62, 0, -.10), (.045, .30, .07), white, .015) for g in (-1, 1)]))
glows('GasShopLitClay', 0xF4F8FF, 2.2, 1.8, 260, *TUBES)(lambda c: [c.rod((-.60, y, -.082), (.60, y, -.082), .026, 0) for y in (-.085, 0, .085)])
glows('GasCoolLitClay', 0xCFE2F2, .8, 2.4, 60, *[(CX0 + (k + .5) * DW, CF + .06, FL + 2.075, 0) for k in range(3)])(lambda c: c.rod((-DW / 2 + .10, 0, 0), (DW / 2 - .10, 0, 0), .020, 0))

def glass(): return [boxes('cooler', [((CX0 + CX1) / 2 + (k - 1) * DW, CF + .005, FL + .17, DW - .12, .006, 1.93) for k in range(3)])]
def solids():
    B = [R.floor(), (KX, (KY0 + KY1) / 2, FL, .72, KY1 - KY0 + .06, 1.045), (KX - .05, 2.56, CT, .38, .40, .48), (KX + .47, 1.90, FL, .22, 1.34, .80), ((-IX + SX1) / 2, Y1 - .31, FL, SX1 + IX, .64, .97), ((CX0 + CX1) / 2, CF + CD / 2, FL, CX1 - CX0, CD, 2.6), (3.25, Y1 - .38, FL, .97, .72, .90)]
    B += [(gx, (GY0 + GY1) / 2, FL, .80, GY1 - GY0, 1.45) for gx in GXS] + [(gx, y, FL, .74, .36, 1.0) for gx in GXS for y in (GY0 - .2, GY1 + .2)]
    B += [(IX - .19, 2.25, FL, .36, 2.34, 2.0), (-IX + .16, (KY0 + KY1) / 2, FL + .84, .30, KY1 - KY0, 1.2), (3.0, .95, FL, .30, .30, 1.7), (-1.15, .45, FL, .36, .36, .68), (-3.60, .46, FL, .32, .32, .8), (-IX + .52, Y1 - .20, BT, .74, .30, .52), (MX, Y1 - .32, BT, .60, .42, 1.05)]
    return boxes('GasInside-colonly', B)
VIEWS = {'in': ((.1, .4, 2.0), (.2, 5.0, 1.4)), 'left': ((-.9, 1.2, 1.9), (-3.9, 2.1, 1.4)), 'right': ((2.3, .7, 1.9), (3.6, 4.0, 1.3)), 'aisle': ((.15, 1.0, 1.7), (.15, 4.8, 1.2)), 'coffee': ((-2.1, 3.4, 1.9), (-2.7, 5.0, 1.4)), 'counter': ((-1.4, 2.0, 1.8), (-2.8, 2.0, 1.0)), 'behind': ((-3.5, 3.6, 2.0), (-2.4, 1.2, 1.1)), 'front': ((.1, 4.2, 2.0), (.1, 0, 1.6)), 'cool': ((1.2, 3.75, 1.8), (1.6, 5.1, 1.3)), 'corner': ((1.9, 2.2, 1.9), (3.6, .5, 1.3))}
if __name__ == '__main__': SHOP.build('clay_gas_in', glass, solids, views=VIEWS)
