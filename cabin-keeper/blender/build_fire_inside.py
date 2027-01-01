"""
Inside the fire station in clay: the red engine in its bay, coats and helmets on their hooks, hoses, the pole down from the bunk room, the bell, the
dalmatian; and through the wall the crew's room with chili on the stove. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_fire_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from clay_pictures import *

E, SHOP, R = inside('fire'); piece, glows = SHOP.piece, SHOP.glows; IX, FL, CH, Y1 = R.IX, E.FL, E.CH, R.Y1; WX, WY0, WY1 = 2.0, 5.10, 6.20   # the wall between the bay and the crew's room, and the way through
RD, RD2, TILE, TILE2, YL = 0xC2342A, 0x8E221A, 0xB4483A, 0x923628, 0xEFC13C; rd = wood(RD, RD2, 4, .35)
R.checker(0xA9A49A, 0x928D84, 0x9C978D, 0x87827A, .90); BRK = coursed((TILE, 0xA84032, 0xC05444), 0xC9BBA4, .30, .13, FL)
R.skin('tiles', FL, FL + 1.3, *BRK, 14000); R.skin('plaster', FL + 1.28, CH, lambda u, z: .030 + .004 * noise(u, z * 0, z, 3), lambda u, z: mix(paint(len(u), 0xF0E6CC), 0xDFD0AA, .45 * ss(noise(u, z * 0, z, 2.4), -.1, 1)), 7000); R.rails((FL + 1.32, .04, .07, wood(OAK, OAK2)), (FL + .06, .06, .052, IRON), (CH - .07, .06, .085, wood(OAK, OAK2))); R.casings(wood(OAK, OAK2), skip=(1,)); R.ceiling(0xEDE4CE, 0xD6CAAC); R.beams((2.2, 4.6, 7.0, 9.4))
@piece('partition', 10, 9000, (0, 0, 0, 0), vox=.0025)
def _(c):
    no = lambda y, z: np.minimum(np.minimum(y - WY0, WY1 - y), FL + 2.35 - z); c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x - WX) - .055 - np.where(z < FL + 1.3, BRK[0](y, z), .022), np.maximum(FL - z, z - CH)), np.maximum(no(y, z), np.abs(y - (R.Y0 + Y1) / 2) - (Y1 - R.Y0) / 2)), lambda x, y, z: np.where((z < FL + 1.3)[:, None], BRK[1](y, z), shade(0xF0E6CC, 0xDFD0AA, 2.4, .45)(x, y, z)), (WX - .16, WX + .16, R.Y0, Y1, FL, CH), .004)
    o = wood(OAK, OAK2); [c.box((WX, y, FL), (.28, .12, 2.42), o, .025) for y in (WY0, WY1)]; c.box((WX, (WY0 + WY1) / 2, FL + 2.33), (.30, 1.36, .15), o, .03)
    for a, b in ((R.Y0, WY0 - .06), (WY1 + .06, Y1)): c.box((WX, (a + b) / 2, FL + 1.28), (.25, b - a, .08), o, .025)
tube_lights(SHOP, E, 'FireTube', [(x, y, CH - .16, 90) for x in (-4.0, -.3) for y in (3.4, 8.2)] + [(4.05, y, CH - .16, 90) for y in (3.4, 8.2)], power=1.9)
# ---------------------------------------------------------------- the engine, nose to the door
EX, EY = -4.0, 4.95
def rounded(c, x0, x1, y0, y1, z0, z1, col, r=.06): c.box(((x0 + x1) / 2, (y0 + y1) / 2, z0), (x1 - x0, y1 - y0, z1 - z0), col, r)
@piece('engine', 7.2, 15000, (EX, EY, FL, 0), vox=.0021)
def _(c):
    HW, L2 = 1.12, 3.55; ax = (-2.15, 1.75); arch = lambda y, z: np.minimum(np.hypot(y - ax[0], z - .52) - .62, np.hypot(y - ax[1], z - .52) - .62); band = lambda q: (lambda x, y, z: np.where((np.abs(z - 1.10) < .10)[:, None], rgb(CREAM), np.where((np.abs(z - .975) < .018)[:, None], rgb(YL), q(x, y, z))))
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .93), (HW, L2, .47), .08), -np.maximum(arch(y, z), .66 - np.abs(x)), .03), band(rd), (-HW - .02, HW + .02, -L2 - .02, L2 + .02, .44, 1.42), .01)
    rounded(c, -HW, HW, -L2, -1.35, 1.35, 2.42, rd, .12); c.box((0, -2.45, 2.40), (2.1, 2.05, .10), CREAM, .05); rounded(c, -HW, HW, -1.0, L2, 1.36, 2.10, rd, .07); rounded(c, -.92, .92, -.9, L2 - .1, 2.05, 2.14, IRON, .02)
    gl = 0x33414C; c.box((0, -L2 + .01, 1.62), (1.96, .06, .60), gl, .05); c.box((0, -L2 - .02, 1.60), (.05, .05, .64), RD2, .01)
    for g in (-1, 1):
        for y, w in ((-2.95, .72), (-1.98, .78)): c.box((g * HW, y, 1.62), (.05, w, .58), gl, .05); c.box((g * (HW + .012), y + w * .36, 1.40), (.03, .14, .035), CHROME, .008)
        c.box((g * (HW + .006), -2.46, 1.24), (.02, .025, 1.1), RD2, .005)
        for k, y in enumerate((-.45, .40, 2.72)): c.box((g * HW, y, 1.42), (.06, .74, .58), wood(STEEL, STEEL2, 5, .5), .02); [c.box((g * (HW + .032), y, 1.47 + j * .085), (.015, .70, .02), STEEL2, .004) for j in range(6)]
        c.box((g * HW, 1.60, 1.42), (.06, 1.35, .58), CHROME, .02); [c.torus((g * (HW + .05), 1.15 + k * .30, 1.78), .085, .018, IRON, axis=0) for k in range(4)]; [c.ball((g * (HW + .05), 1.15 + k * .30, 1.78), (.02, .075, .075), CREAM) for k in range(4)]; [c.ball((g * (HW + .06), 1.25 + k * .35, 1.53), (.07, .062, .062), (BRASS, RD, 0x4E8FB8)[k]) for k in range(3)]
        [wheel(c, (g * .93, y, .50), .50, .34) for y in ax]; c.box((g * (HW + .06), -.40, .50), (.22, 1.95, .07), wood(STEEL, STEEL2), .015); c.box((g * (HW + .16), -3.32, 1.72), (.10, .07, .34), IRON, .03); c.rod((g * HW, -3.36, 1.9), (g * (HW + .16), -3.32, 1.9), .014, IRON)
        c.ball((g * .82, -L2 - .02, .98), (.13, .06, .13), 0xFFF3D0); c.torus((g * .82, -L2 - .02, .98), .135, .022, CHROME, axis=1); c.box((g * .86, L2 + .0, .98), (.16, .05, .28), 0xC2362C, .02); c.rod((g * .98, -.9, 2.20), (g * .98, L2 - .1, 2.20), .022, CHROME); [c.rod((g * .98, y, 2.08), (g * .98, y, 2.20), .016, CHROME) for y in np.linspace(-.85, L2 - .15, 6)]
    c.box((0, -L2 - .12, .50), (2.30, .32, .26), CHROME, .05); c.box((0, L2 + .08, .50), (2.20, .22, .20), wood(STEEL, STEEL2), .03); c.box((0, -L2 - .01, .84), (1.10, .05, .40), IRON, .03); [c.box((0, -L2 - .035, .88 + k * .075), (1.04, .025, .028), CHROME, .008) for k in range(5)]
    c.box((0, -2.75, 2.48), (1.5, .30, .06), IRON, .02); c.ball((0, -L2 - .16, .80), (.10, .10, .13), BRASS)
    q = wood(0xC9A15A, 0x8E6A34); [c.box((x, 1.25, 2.30), (.06, 4.4, .09), q, .015) for x in (-.30, .30)]; [c.rod((-.30, y, 2.345), (.30, y, 2.345), .022, q) for y in np.linspace(-.8, 3.3, 14)]; [c.box((0, y, 2.10), (.80, .10, .21), STEEL2, .02) for y in (-.5, 3.0)]
    [c.torus((.68, .45 + k * .52, 2.25), .19, .055, 0xE6D8B4, flat=1.1) for k in range(4)]
    for k in range(9):   # red and yellow chevrons on the back
        x = -1.0 + k * .25; c.P(lambda X, Y, Z, x=x: np.maximum(np.maximum(np.abs(X - x + (1 if x < 0 else -1) * (Z - 1.75) * .7) - .062, np.abs(Y - L2) - .02), np.maximum(np.abs(Z - 1.75) - .28, np.abs(X) - 1.03)), YL, (x - .30, x + .30, L2 - .03, L2 + .03, 1.46, 2.04), .003)
for g in (-1, 1): piece('name%d' % (g > 0), 3, 1700, (EX + g * 1.128, EY + .02, FL + 1.10, 90 * g))(lambda c: c.text('MAPLEWOOD FALLS', (0, 0, 0), .115, RD2, .010, wall=.008))
piece('number', 1.4, 700, (EX, EY - 3.560, FL + 2.262, 0))(lambda c: c.text('ENGINE 1', (0, 0, 0), .075, CREAM, .014, wall=.010))
for g, n, q in ((-1, 'FireRed', 0xFF4A3A), (1, 'FireBlue', 0x5AA8FF)): glows(n, q, 1.6, 1.5, 120, (EX + g * .40, EY - 2.75, FL + 2.54, 0))(lambda c: c.box((0, 0, 0), (.62, .24, .15), 0, .05))
# ---------------------------------------------------------------- coats, hoses, the pole, the bell, the dog
@piece('gear', 3.2, 4200, (-.30, Y1 - .05, FL, 0))
def _(c):   # an open wooden locker for five
    q = wood(OAK, OAK2); c.box((0, -.03, .10), (3.5, .04, 2.05), wood(PINE, PINE2), .01); [c.box((x, -.24, 0), (.05, .46, 2.15), q, .015) for x in np.linspace(-1.75, 1.75, 6)]; [c.box((0, -.24, z), (3.5, .46, .05), q, .015) for z in (.06, .36, 1.78, 2.13)]
    for k in range(5): c.box((-1.4 + k * .70, -.475, 2.12), (.44, .02, .10), CREAM, .01); c.text(('IVY', 'GUS', 'MAE', 'OLE', 'PIP')[k], (-1.4 + k * .70, -.488, 2.17), .058, RD2, .005)
SL = [(-.30 - 1.4 + k * .70, Y1 - .28) for k in range(5)]
@piece('coat', 1.4, 2000, *[(x, y, FL, 0) for x, y in SL])
def _(c):
    t = 0xD6AE4E; f = lambda x, y, z: np.where(((np.abs(z - .78) < .035) | (np.abs(z - 1.18) < .035))[:, None], rgb(0xF2F06A), mix(paint(len(x), t), 0xA9822E, .4 * ss(noise(x, y, z, 11), -.2, 1)))
    c.P(lambda x, y, z: soft([np.abs(x) - .13 - .05 * (1.62 - z), np.abs(y) - .06 - .012 * np.sin(x * 40), np.abs(z - 1.12) - .46], .05), f, (-.22, .22, -.1, .1, .64, 1.62), .006); [c.line([(g * .13, 0, 1.52), (g * .215, -.01, 1.28), (g * .20, -.02, .96)], .055, f, .050) for g in (-1, 1)]; c.torus((0, 0, 1.60), .06, .022, 0x5A3A28); c.rod((0, .1, 1.70), (0, -.02, 1.62), .010, IRON); c.rod((0, -.075, .70), (0, -.075, 1.50), .008, STEEL2)
@piece('helmet', .9, 900, *[(x, y - .02, FL + 1.83, 0) for x, y in SL])
def _(c): c.ball((0, 0, .06), (.13, .15, .13), rd, .01); c.ball((0, .02, .045), (.17, .22, .025), rd, .02); c.slab([(-.05, .0), (.05, .0), (.06, .11), (0, .15), (-.06, .11)], .02, YL, (0, -.155, .06), .008); c.rod((0, -.13, .12), (0, .14, .12), .016, RD2)
@piece('boots', .9, 900, *[(x, y - .02, FL + .41, 0) for x, y in SL])
def _(c): [(c.cyl((g * .085, .05, 0), .062, .30, 0x2E2C2E, .02), c.ball((g * .085, -.03, .045), (.062, .13, .050), 0x2E2C2E, .02), c.torus((g * .085, .05, .28), .060, .012, YL)) for g in (-1, 1)]
@piece('hoses', 2.0, 2600, (WX - .10, 3.55, FL, -90))
def _(c): c.box((0, -.02, 1.35), (1.75, .06, .16), wood(OAK, OAK2), .02); [(c.rod((x, -.02, 1.43), (x, -.20, 1.46), .022, BRASS), [c.torus((x, -.09 - .045 * j, 1.20), .22 - .015 * j, .030, (0xE6D8B4, 0xD8C69A)[j % 2], axis=1, flat=1.2) for j in range(3)], c.cyl((x + .14, -.17, .80), .028, .16, BRASS, .008)) for x in (-.55, 0, .55)]
@piece('pole', 4.6, 1500, (.55, 6.9, FL, 0))
def _(c): c.cyl((0, 0, 0), .34, .08, 0x2E3A44, .03); c.rod((0, 0, .02), (0, 0, CH - FL), .042, wood(BRASS, 0x9C7430, 6, .4)); c.torus((0, 0, CH - FL - .03), .52, .055, BRASS); c.cyl((0, 0, CH - FL - .035), .50, .03, 0x2A2220, .005)
@piece('baydoor', 4, 2600, (-.20, R.Y0 + .05, 0, 180))
def _(c): [(c.box((0, 0, FL + k * .835), (3.40, .07, .835), rd, .02), [c.box(((j - 1.5) * .85, -.028, FL + k * .835 + .13), (.68, .05, .57), 0x34424E if k in (1, 2) else wood(RD2, 0x6A1C16), .02) for j in range(4)]) for k in range(4)]; [c.box((g * 1.78, -.02, FL), (.14, .12, 3.44), wood(OAK, OAK2), .02) for g in (-1, 1)]; c.box((0, -.02, FL + 3.32), (3.7, .13, .16), wood(OAK, OAK2), .02)
@piece('bell', 1.3, 1500, (WX - .10, 4.72, FL + 1.75, -90))
def _(c): c.box((0, -.02, .0), (.22, .05, .46), wood(OAK, OAK2), .02); c.line([(0, -.03, .38), (0, -.15, .42), (0, -.20, .34)], .018, IRON); c.lathe([(0, .30), (.05, .30), (.085, .20), (.13, .06), (.145, .04), (.12, .05), (0, .05)], wood(BRASS, 0x9C7430), (0, -.20, 0), .008); c.ball((0, -.20, .03), .026, IRON); c.rod((0, -.20, .02), (0, -.20, -.30), .010, 0xE6D8B4)
piece('dog', 1.1, 3000, (-.75, 3.0, FL, -38, 1.35))(lambda c: creature(c, 0xF6F3EA, 0x2A282A, ears='flop', spots=0x2A282A, collar=RD, muzzle=.055))
piece('dogbed', 1.3, 900, (.55, 2.2, FL, 0, 1.1))(lambda c: (c.torus((0, 0, .10), .30, .095, wood(RD, RD2, 9, .5)), c.cyl((0, 0, .02), .28, .09, lumpy(0xF4EDDC, 0xD8CCB2, .5, 40), .03)))
@piece('cones', 1.1, 900, (1.45, .75, FL, 0), (1.12, .62, FL, 30))
def _(c): c.box((0, 0, 0), (.34, .34, .03), 0x2E2C2E, .01); c.lathe([(0, .02), (.13, .02), (.035, .58), (0, .58)], lambda x, y, z: np.where((np.abs(z - .34) < .06)[:, None], rgb(CREAM), rgb(0xE8752C)), r=.008)
@piece('axes', 1.6, 1500, (-IX + .05, 8.4, FL + 1.75, 90))
def _(c): c.box((0, -.01, -.35), (1.1, .04, .75), wood(PINE, PINE2), .02); [(c.rod((g * .34, -.06, -.28), (-g * .30, -.06, .26), .018, wood(0xC89A62, 0x96683A)), c.slab([(-.02, -.07), (.13, -.10), (.13, .08), (-.02, .05), (-.08, .0)], .03, rd, (-g * .30, -.075, .26), .006)) for g in (-1, 1)]
@piece('tools', 2.2, 2600, (-IX + .36, 9.55, FL, 90))
def _(c): counter(c, 1.3, .60, .86, RD, RD2, wood(OAK, OAK2), 3); c.box((-.30, .02, .87), (.42, .22, .20), wood(0x4E8FB8, 0x35688A), .02); c.rod((-.46, .02, 1.12), (-.14, .02, 1.12), .014, IRON); [c.rod((x, .02, 1.05), (x, .02, 1.12), .012, IRON) for x in (-.46, -.14)]; c.cyl((.30, 0, .87), .10, .26, rd, .03); c.cyl((.30, 0, 1.12), .035, .05, BRASS, .008); c.line([(.30, 0, 1.15), (.20, -.02, 1.14), (.17, -.06, .98)], .014, BLACK)
@piece('bayboard', 3, 2600, (-4.0, Y1 - .05, FL + 3.15, 0))
def _(c): label(c, 3.1, .56, 0x2F3A38, [('DAYS SINCE LAST', -.28, .12, .125, CREAM), ('CAT IN TREE', -.28, -.10, .125, CREAM)], wood(OAK, OAK2), .06, .03); c.box((1.17, -.05, -.20), (.42, .03, .40), CREAM, .02); c.text('2', (1.17, -.07, 0), .26, RD, .010)
# ---------------------------------------------------------------- the crew's room
again(SHOP, DINER, 'range', 2.8, 3000, (4.95, Y1 - .42, FL, 0), as_='stove')
@piece('chili', 1.1, 1100, (3.10, Y1 - .36, FL + .93, 20))
def _(c): c.cyl((0, 0, 0), .19, .24, wood(RD, RD2, 12, .4), .015); c.cyl((0, 0, .235), .165, .012, 0x8E3A1C, .003); [c.rod((g * .19, 0, .19), (g * .25, 0, .19), .018, IRON) for g in (-1, 1)]; c.rod((.05, .03, .22), (.16, .08, .44), .012, wood(PINE, PINE2)); [c.ball((.09 * math.cos(a), .09 * math.sin(a), .247), .022, 0x6A2414) for a in np.arange(5) * 1.3]
piece('cupboard', 2.3, 2200, (3.05, Y1 - .34, FL, 0))(lambda c: counter(c, 1.45, .62, .92, CREAM, 0xD6CAAC, wood(OAK, OAK2), 3))
@piece('mugs', 1.4, 1500, (3.05, Y1 - .05, FL + 1.72, 0))
def _(c): c.box((0, -.09, 0), (1.3, .20, .04), wood(OAK, OAK2), .01); [(c.rod((x, -.12, .0), (x, -.12, -.05), .006, BRASS), c.cyl((x, -.12, -.155), .042, .09, q, .008), c.torus((x + .055, -.12, -.11), .026, .008, q, axis=1)) for x, q in zip((-.5, -.25, 0, .25, .5), (RD, YL, 0x4E8FB8, CREAM, 0x4E9A6A))]; [c.cyl((x, -.09, .04), .07, .17, q, .01) for x, q in ((-.45, 0xE6D8B4), (-.25, 0x4E8A8A), (.1, 0xC9843E))]
TX, TY = 4.15, 7.55
@piece('table', 2.2, 1900, (TX, TY, FL, 0))
def _(c): q = grain(PINE, PINE2, 0, 30, .5); c.box((0, 0, .72), (1.75, .90, .055), q, .02); [c.box((x, y, 0), (.08, .08, .73), q, .02) for x in (-.76, .76) for y in (-.34, .34)]; c.box((0, -.40, .62), (1.6, .03, .10), q, .008); c.box((0, .40, .62), (1.6, .03, .10), q, .008)
piece('chair', 1.4, 1300, *[(TX + x, TY + g * .72, FL, 0 if g > 0 else 180) for x in (-.42, .42) for g in (-1, 1)])(lambda c: side_chair(c, RD))
@piece('cards', 1.2, 1500, (TX, TY, FL + .777, 0))
def _(c):
    rng = np.random.default_rng(4)
    for i in range(11):
        with c.at((rng.uniform(-.5, .5), rng.uniform(-.28, .28), .001 * i), az=rng.uniform(0, 90)): c.box((0, 0, 0), (.065, .095, .007), CREAM if i % 3 else RD, .002)
    [c.cyl((x, y, 0), .035, .012 * n, q, .003) for x, y, n, q in ((-.55, .2, 5, RD), (.55, -.22, 7, 0x4E8FB8), (.12, .02, 3, YL))]
piece('bowl', .9, 500, (TX - .38, TY - .30, FL + .777, 0), (TX + .45, TY + .28, FL + .777, 0))(lambda c: c.cup((0, 0, 0), .085, .06, CREAM, .008, .05, fill=0x8E3A1C))
piece('couch', 2.4, 2600, (IX - .50, 4.15, FL, -90))(lambda c: couch(c, 1.95, 0x5A7A8E, 0x3E5868))
piece('desk', 1.8, 2600, (4.95, 1.12, FL, 180))(lambda c: desk(c, 1.45, .70)); piece('dchair', 1.4, 1500, (4.9, 1.88 - .02, FL, 10))(lambda c: office_chair(c, RD2))
@piece('dispatch', 1.6, 2200, (4.95, .98, FL + .75, 180))
def _(c):
    c.box((.10, .06, 0), (.62, .30, .30), wood(0x5A6A5C, 0x424E44), .03)
    with c.at((0, 0, 0), az=180): c.box((.02, -.225, .05), (.24, .02, .20), BLACK, .01); [c.ball((-.18 - .11 * i, -.22, .10), (.030, .025, .030), CREAM) for i in range(2)]; c.box((-.24, -.22, .17), (.22, .02, .08), 0xF2D27A, .008)
    c.rod((-.12, .06, .28), (-.14, .06, .80), .007, CHROME); c.cyl((-.40, .12, 0), .05, .02, BLACK); c.rod((-.40, .12, .01), (-.40, .10, .20), .010, CHROME); c.ball((-.40, .10, .23), (.035, .035, .045), IRON)
@piece('town', 1.8, 2200, (IX - .045, 6.55 - .1, FL + 2.15, -90))
def _(c):
    def land(p):
        x, z = p.x, p.z; p.col = mix(paint(len(x), 0xDDE6C8), 0xBCD0A0, ss(noise(x, x * 0, z, 5), -.2, .8)); p.lay(np.abs(x + .52 - .10 * np.sin(z * 5)) - .035, 0x7AB4D4)
        for q, w in ((0x8A7A64, .026), (0xF6EFDC, .019)): p.lay(np.minimum.reduce([seg(x, z, m, n, w) for m, n in (((-.75, 0), (.75, 0)), ((-.25, -.5), (-.25, .5)), ((.15, -.5), (.15, .5)), ((.50, -.3), (.50, .5)), ((-.25, .26), (.75, .26)), ((-.25, -.28), (.50, -.28)))]), q)
        rng = np.random.default_rng(7)
        for u, v, w, h in ((-.25, 0, .40, .26), (.15, 0, .35, .26), (-.25, -.28, .40, .28), (.15, -.28, .35, .28), (.15, .26, .35, .20), (-.25, .26, .40, .20)):
            for i in range(4): p.lay(np.maximum(np.abs(x - u - w * (.24 + .52 * (i % 2))) - .045, np.abs(z - v - h * (.28 + .46 * (i // 2))) - .032), (0xB4523E, 0xE0B45A, 0x5E7E8E, 0xC98A6A)[int(rng.integers(4))])
        firs(p, [(-.70, .20, .14), (-.62, .28, .11), (-.70, -.35, .13), (.66, -.40, .14), (.60, -.46, .10), (.64, .08, .11)], 0x3E6A4A)
    with painted(c, 1.5, 1.0): canvas(c, 1.5, 1.0, land)
    moulded(c, 1.5, 1.0, OAK, OAK2, .05, carved=False); [(c.rod((x, -.012, z), (x, -.045, z + .01), .004, CHROME), c.ball((x, -.052, z + .012), .018, q)) for x, z, q in ((-.3, .1, RD), (.35, -.2, RD), (.1, .3, 0x2F5C8A), (.5, .25, YL))]
    c.box((0, -.03, .55), (.94, .04, .13), RD, .015); c.text('WHERE THE CATS ARE', (0, -.052, .615), .058, CREAM, .005)
piece('clock', 1.2, 800, (4.95, Y1 - .04, FL + 2.02, 0))(lambda c: clock(c, .20, wood(RD, RD2)))
piece('plant', 1.5, 1500, (IX - .40, 2.55, FL, 30, 1.3))(lambda c: pot_plant(c, 11, .16))
piece('mat', 1.8, 300, (3.55, .72, FL + .002, 0))(lambda c: c.box((0, 0, 0), (1.05, .66, .018), checks(RD2, 0x5E1A14, .14, CREAM, .010), .008))
# ---------------------------------------------------------------- every cat they ever got down
CATS = (('PICKLES', 0x8A8E96, 0x5E626A, None), ('MOTH', 0xD8D2C6, 0xB9B0A0, None), ('SIR TOM', 0xE59A4A, 0xB86A24, None), ('GRAVY', 0x7A5238, 0x563622, None), ('OLIVE', 0x3E3A42, 0x2A272E, None), ('BEANS', 0xF4EEE4, None, 0xC98A4A), ('TURNIP', 0xC9A06A, 0x9A7444, None), ('GRAVY AGAIN', 0x7A5238, 0x563622, None))
def puss(i):
    def f(c):
        _, a, b, sp = CATS[i]; s = Sitter(c, 0, -.005, .92, turn=(-14, 8, -6, 12, -10, 6, 14, -20)[i], tilt=(0, 6, -5, 0, 8, -6, 0, 14)[i])
        with s.head(): s.kitty(a, b, spots=sp)
        with s.body(): s.furry(s.coat_of(a, b, sp), (RD, 0x4E8FB8, YL, 0x4E9A6A)[i % 4])
    return f
for i, (n, *_) in enumerate(CATS): piece('puss%d' % i, .62, 1500, (WX - .083, .98 + .60 * (i % 4), FL + 2.60 - .62 * (i // 4), -90))(lambda c, i=i, n=n: portrait(c, .38, .42, puss(i), ((0x6E8EA0, 0x34485A, 0xB4CCD4), (0x8A9A6A, 0x4A5636, 0xC6D0A0), (0xA87A62, 0x5A3A2E, 0xDDB89A))[i % 3], (OAK, OAK2), n, .045, plate_w=.16 + .022 * len(n), carved=False))
piece('catsign', 1.6, 1600, (WX - .087, 1.88, FL + 3.06, -90))(lambda c: label(c, 1.85, .20, 0x2F3A38, [('CATS WE GOT DOWN', 0, 0, .110, CREAM)], wood(OAK, OAK2), .04))
@piece('tree', 2.6, 6500, (1.12, 8.45, FL, 0), vox=.0023)
def _(c):   # they keep in practice
    b = grain(0x7A5A40, 0x4E3626, 2, 60, .6); c.lathe([(0, 0), (.27, 0), (.31, .26), (.28, .50), (.25, .50), (.24, .44), (0, .44)], grain(0xA8764A, 0x70482A, 2, 40, .6), r=.012, ribs=18, rib=.008); [c.torus((0, 0, z), rr, .013, IRON) for z, rr in ((.10, .295), (.40, .305))]; c.ball((0, 0, .44), (.23, .23, .05), SOIL, .01)
    c.line([(0, 0, .42), (.03, .02, 1.0), (-.02, 0, 1.6), (.02, 0, 2.25)], .060, b, .030, .01)
    for z, a, l, up in ((1.05, .4, .42, .20), (1.25, 2.7, .46, .22), (1.55, 4.3, .40, .22), (1.75, 1.2, .38, .24), (1.98, 3.3, .30, .20)):
        p = (l * math.cos(a), l * math.sin(a), z + up); c.line([(0, 0, z), (p[0] * .55, p[1] * .55, z + up * .35), p], .032, b, .014, .012); q = (p[0] * .62, p[1] * .62, z + up * .45); c.rod(q, (q[0] * 1.2 - .10 * math.sin(a), q[1] * 1.2 + .10 * math.cos(a), q[2] + .13), .014, b, .008); [c.ball((p[0] + .05 * math.cos(j * 2.1), p[1] + .05 * math.sin(j * 2.1), p[2] + .02 * j), (.050, .045, .016), (GREEN3, 0x7AA04A)[j % 2], .004) for j in range(3)]
piece('plushcat', .9, 2200, (1.12 - .235, 8.45 + .12, FL + 1.345, 200, .85))(lambda c: creature(c, 0xE59A4A, 0xB86A24, ears='point', s=.62, collar=RD, muzzle=.026))
piece('treesign', .9, 1300, (1.12, 8.45 - .335, FL + .26, 0))(lambda c: label(c, .44, .20, CREAM, [('PRACTICE', 0, .036, .058, BLACK), ('TREE', 0, -.040, .058, RD)], None, .02))
# ---------------------------------------------------------------- the chief who stood too close, and today's crew
def ansel(c):
    s = Sitter(c, turn=-8, z=.02)
    with s.head(): s.face('fair', 1.1, brow=0x9A4A20, old=True); s.beard(0xB4602C, 1.2, side=1); s.tache(0xB4602C); s.hair(0xB4602C); s.helmet()
    with s.body(): s.dressed(0x3A3430, buttons=BRASS)
piece('ansel', .95, 3600, (-.30, Y1 - .036, FL + 3.02, 0))(lambda c: portrait(c, .60, .68, ansel, (0x6E4A3A, 0x321E18, 0xC08A62), name='CHIEF ANSEL, 1899', plate_w=.56))
def crew(c):
    for i, (nm, sk, h, st, x, z, j) in enumerate((('IVY', 'brown', 0x2A1D18, 'waves', -.62, -.06, .95), ('GUS', 'tan', 0x4A2B17, 'short', -.31, .04, 1.1), ('MAE', 'fair', 0xA4522A, 'bob', .0, -.08, .95), ('OLE', 'fair', 0xC9A050, 'short', .31, .05, 1.12), ('PIP', 'dark', 0x1E1410, 'curly', .62, -.05, .95))):
        s = Sitter(c, x, z, .86, turn=(10, 4, 0, -4, -10)[i]); c.t = c.t + np.array([0, -.16 if z < 0 else 0, 0]) / c.S
        with s.head(): s.face(sk, j, brow=mixhex(h, .8)); s.hair(h, st); (s.beard(h, .5), s.tache(h, 1.05)) if nm in ('GUS', 'OLE') else None; s.helmet(n=str(i + 1)) if st != 'curly' else None
        with s.body(): s.dressed(0xD6AE4E, 0xB08A34, neck=sk, lapels=False, open_=False); [s.on([(-.20, v), (.20, v), (.20, v - .022), (-.20, v - .022)], .006, 0xF2F06A) for v in (-.225,)]
        c.t = c.t - np.array([0, -.16 if z < 0 else 0, 0]) / c.S
@piece('crew', 1.8, 4200, (WX + .083, 3.05, FL + 2.18, 90), vox=.0023)
def _(c):
    with painted(c, 1.60, .74):
        with c.at((0, .26, 0)): canvas(c, 1.60, .74, lambda p: (p.tone((-.37, 0xB4483A), (.37, 0x8E3428)), p.lay(.008 - (.5 - np.abs((p.z / .075) % 1 - .5)) * .075, 0xC9BBA4, a=.5), p.lay(np.maximum(.008 - (.5 - np.abs((p.x / .16 + .5 * (np.floor(p.z / .075) % 2)) % 1 - .5)) * .16, 0 * p.x), 0xC9BBA4, a=.4)), .02)
        crew(c)
    moulded(c, 1.60, .74, OAK, OAK2, .055); plate(c, .86, -.395, 'IVY  GUS  MAE  OLE  PIP', .032, -.044)
@piece('cookoff', 1.7, 5500, (WX + .085, 8.05, FL + 1.78, 90), vox=.0022)
def _(c):   # four years running
    w = wood(OAK, OAK2); c.box((0, -.11, 0), (1.50, .24, .04), w, .012); [c.box((x, -.06, -.13), (.04, .13, .14), w, .012) for x in (-.6, .6)]; c.box((0, -.235, -.035), (1.30, .012, .075), CREAM, .004); c.text('CHILI COOK-OFF:  SECOND PLACE', (0, -.244, .003), .046, RD2, .004)
    s_ = wood(0xC9D0D4, 0x8E989E, 20, .4)
    for i, x in enumerate((-.54, -.18, .18, .54)):
        z = .04; c.box((x, -.11, z), (.13, .13, .07), 0x3A2A22, .01); c.lathe([(0, 0), (.040, 0), (.014, .03), (.014, .07), (.060, .11), (.072, .20 + .02 * (i % 2)), (0, .20 + .02 * (i % 2))], s_, (x, -.11, z + .07), .004); [c.line([(x + g * .060, -.11, z + .25), (x + g * .105, -.11, z + .245), (x + g * .095, -.11, z + .19), (x + g * .052, -.11, z + .175)], .009, s_) for g in (-1, 1)]; c.box((x, -.180, z + .018), (.09, .010, .034), BRASS, .002); c.text('2', (x, -.183, z + .205), .050, 0x5A646A, .005)
@piece('drawings', 1.5, 2200, (IX - .040, 4.15, FL + 1.98, -90))
def _(c):   # thank-you letters
    P_ = ((-.62, .02, -4), (-.12, .05, 3), (.42, .0, -2)); kid = lambda p, d, q: p.lay(d + .003 * noise(p.x, p.x * 0, p.z, 60), q)
    def truck(p): x, z = p.x, p.z; kid(p, np.maximum(np.abs(x + .02) - .13, np.abs(z) - .045), RD); kid(p, np.maximum(np.abs(x - .13) - .045, np.abs(z - .02) - .065), RD); [kid(p, blob(x, z, u, -.055, .032), 0x3A3434) for u in (-.09, .10)]; kid(p, seg(x, z, (-.14, .06), (.09, .095), .008), 0xE9A23E); kid(p, np.maximum(np.abs(x - .135) - .022, np.abs(z - .04) - .022), 0x9CC4D8); kid(p, z + .095, 0x7AB05A)
    def cat_(p): x, z = p.x, p.z; kid(p, seg(x, z, (0, -.13), (0, .02), .018), 0x8A5C3A); kid(p, np.minimum(blob(x, z, 0, .06, .11, .08), blob(x, z, -.07, .03, .06)), 0x6AA84F); kid(p, np.minimum.reduce([blob(x, z, .02, .10, .035), seg(x, z, (-.005, .12), (-.008, .145), .008), seg(x, z, (.045, .12), (.05, .145), .008), blob(x, z, .03, .055, .030, .040)]), 0xE8883A); [kid(p, blob(x, z, .02 + g * .013, .105, .005), BLACK) for g in (-1, 1)]; kid(p, np.minimum(seg(x, z, (-.10, -.13), (-.05, .05), .006), seg(x, z, (-.07, -.13), (-.02, .04), .006)), 0xC9A24A)
    def hero(p): x, z = p.x, p.z; kid(p, blob(x, z, 0, .035, .050), 0xF0C4A0); kid(p, np.maximum(blob(x, z, 0, .055, .062, .050), .050 - z), RD); kid(p, seg(x, z, (0, -.03), (0, -.08), .035), YL); [kid(p, seg(x, z, (g * .03, -.03), (g * .095, .02), .012), YL) for g in (-1, 1)]; [kid(p, seg(x, z, (g * .015, -.11), (g * .02, -.14), .012), 0x3A3434) for g in (-1, 1)]; [kid(p, blob(x, z, g * .017, .032, .006), BLACK) for g in (-1, 1)]; kid(p, np.abs(np.hypot(x, z - .035) - .022) - .004 + 9 * (z > .025), 0xC2342A); kid(p, np.minimum(blob(x, z, .11, .10, .018), blob(x, z, .135, .10, .018)), 0xE0787C); kid(p, np.maximum(np.abs(x - .1225) - .030 + (.10 - z) * .8, np.maximum(z - .098, .06 - z)), 0xE0787C)
    for (x, z, a), f, q in zip(P_, (truck, cat_, hero), (0xFBF6E8, 0xEAF1F6, 0xFBF0DC)):
        with c.at((x, 0, z), ay=a):
            with painted(c, .42, .34, -.006, .3): canvas(c, .42, .34, lambda p, f=f, q=q: (setattr(p, 'col', paint(len(p.x), q)), f(p)))
            [c.box((g * .17, -.004, .145), (.07, .006, .026), 0xE8D8A0, .001) for g in (-1, 1)]
@piece('throw', 1.5, 2600, (IX - .50, 4.15 + .72, FL, -90), vox=.0023)
def _(c):   # somebody's grandmother is grateful
    q = lambda x, y, z: pick((RD, CREAM, 0x4E8FB8, YL, 0x4E9A6A), hash2(np.floor(x / .11), np.floor((y + z) / .11) + 2)); c.box((0, .33, .855), (.50, .27, .030), q, .012); c.box((0, .205, .52), (.50, .030, .36), q, .012); [c.rod((-.22 + .055 * j, .195, .525), (-.22 + .055 * j, .185, .475), .009, CREAM) for j in range(9)]
@piece('sockline', 3.4, 5200, ((WX + IX) / 2 + .05, 9.12, FL + 2.72, 0), vox=.0024)
def _(c):
    L_ = (IX - WX) / 2 - .10; P = [(x, 0, -.10 * (1 - (x / L_) ** 2)) for x in np.linspace(-L_, L_, 13)]; c.line(P, .006, 0xD9BE8C, n=3); [c.ball((g * L_, 0, 0), .022, IRON) for g in (-1, 1)]
    for k, x in enumerate(np.linspace(-1.65, 1.65, 10)):
        z = -.10 * (1 - (x / L_) ** 2); a, b = ((RD, CREAM), (0x4E8FB8, YL), (0x4E9A6A, CREAM), (0x6A5A78, 0xE58A5A), (YL, RD))[k // 2 if k != 7 else 0]; q = stripes(a, b, .032, 2)
        with c.at((x, 0, z), ay=(k * 31) % 11 - 5): c.line([(0, 0, -.01), (0, 0, -.16), (.012, 0, -.215), (.085, 0, -.232)], .036, q, .034); c.box((0, -.006, -.025), (.014, .05, .055), PINE, .004)
def solids():
    return boxes('FireInside-colonly', [R.floor(), (EX, EY, FL, 2.40, 7.45, 2.5), (-.30, Y1 - .27, FL, 3.55, .52, 2.2), (.55, 6.9, FL, .14, .14, 4.0), (WX - .24, 3.55, FL + .9, .30, 1.8, .7), (-.75, 3.0, FL, .42, .5, .7), (.55, 2.2, FL, .8, .8, .2), (1.30, .68, FL, .7, .5, .6), (-IX + .36, 9.55, FL, .66, 1.36, 1.2), (4.95, Y1 - .42, FL, 1.95, .84, 1.0), (3.05, Y1 - .34, FL, 1.5, .68, 1.2), (TX, TY, FL, 1.8, .95, .8), (IX - .50, 4.15, FL, .9, 2.0, .85), (4.95, 1.12, FL, 1.5, .75, 1.1), (4.9, 1.86, FL, .5, .5, .9), (IX - .40, 2.55, FL, .42, .42, .9), (1.12, 8.45, FL, .62, .62, 2.2)] + [(TX + x, TY + g * .72, FL, .5, .46, .9) for x in (-.42, .42) for g in (-1, 1)])
VIEWS = {'in': ((-1.4, .5, 1.75), (-1.4, 8, 1.4)), 'engine': ((-.9, 1.0, 1.7), (-4.2, 4.0, 1.2)), 'gear': ((-1.0, 6.4, 1.75), (-.3, 10.2, 1.2)), 'dog': ((-1.8, 1.4, 1.6), (.8, 4.0, .9)), 'crew': ((3.4, .6, 1.75), (4.4, 9, 1.0)), 'crewback': ((5.6, 9.0, 1.9), (3.0, 3.2, .9)), 'cats': ((-.4, 1.9, 1.9), (2.0, 1.9, 2.3)), 'tree': ((-.2, 6.9, 1.8), (1.0, 8.9, 1.5)), 'chief': ((-.3, 7.6, 1.9), (-.3, 10.2, 2.9)), 'crewpic': ((4.4, 3.1, 1.9), (2.0, 3.1, 2.1)), 'chilli': ((4.6, 6.4, 1.8), (2.4, 8.6, 1.9)), 'couch': ((3.0, 4.9, 1.8), (6.0, 4.6, 1.5)), 'rear': ((-1.4, 9.0, 1.8), (-4.2, 7.6, 1.4))}
if __name__ == '__main__': SHOP.build('clay_fire_in', None, solids, views=VIEWS, size=2048)
