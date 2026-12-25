"""
Inside Tall Pines Pets in clay: a wall of lit fish tanks, puppies and rabbits in straw pens, kittens on a climbing tree, birds, hamsters, shelves of
food, and the till. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_pets_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

E, SHOP, R = inside('pets'); piece, glows = SHOP.piece, SHOP.glows; IX, FL, CH, Y1 = R.IX, E.FL, E.CH, R.Y1
MINT, MINT2, ORANGE, ORANGE2, STRAW = 0xA9CDBB, 0x82AE99, 0xE27A34, 0xB85A22, 0xE3BE68; orange = wood(ORANGE, ORANGE2, 5, .4)
R.checker(0xEFE8D6, 0xDDD2BA, 0x9CC2B0, 0x82AC98, .60); room_walls(R, MINT, MINT2, 0xF6EDD6, 0xE8DAB8, rail=orange); R.casings(wood(0xF1EDE2, 0xD4CCBA), sill=False); R.ceiling(0xF6F0E0, 0xE4DAC2)
tube_lights(SHOP, E, 'PetsTube', [(x, y, CH, 0) for x in (-3.2, 0, 3.2) for y in (2.4, 5.6)])
# ---------------------------------------------------------------- the fish
TK = [(-4.55 + i * 1.12, z) for z in (.62, 1.40) for i in range(4)]; TW, TD, TH = 1.02, .46, .56; TY = Y1 - .32
@piece('rack', 5, 3600, (-2.87, TY, FL, 0))
def _(c):
    q = wood(0x3E5B66, 0x2B424C); [c.box((x, 0, 0), (.07, .54, 2.12), q, .015) for x in (-2.29, -1.12, 0, 1.12, 2.29)]; [c.box((0, 0, z), (4.62, .56, .07), q, .02) for z in (.05, .54, 1.32, 2.08)]; c.box((0, -.02, .10), (4.55, .46, .42), wood(0x4B6D7A, 0x36525E), .02)
    c.box((0, -.26, 2.12), (2.3, .06, .34), orange, .03); c.text('FISH', (0, -.30, 2.29), .20, CREAM, .014)
FC = (0xF0803A, 0xF2C53A, 0x4E9AD8, 0xE8556A, 0xF4F0E6, 0x8E6AC8, 0x4EB08A, 0xF0803A)
for k, (x, z) in enumerate(TK):
    @piece('tank%d' % k, 1.2, 1500, (x, TY, FL + z, 0))
    def _(c, k=k):
        rng = np.random.default_rng(k); c.box((0, 0, 0), (TW, TD, .07), lumpy((0xE8DCC0, 0xB9C8D0, 0xD8B090)[k % 3], 0x8A7A60, .5, 60), .01); [c.box((x, y, 0), (.025, .025, TH + .04), IRON, .005) for x in (-TW / 2, TW / 2) for y in (-TD / 2, TD / 2)]; [c.box((0, y, TH + .02), (TW, .03, .03), IRON, .006) for y in (-TD / 2, TD / 2)]
        for i in range(4): x = rng.uniform(-.44, .44); [c.line([(x, .10, .05), (x + .03 * g, .10, .18), (x + rng.uniform(-.07, .07), .10, rng.uniform(.26, .44))], .014, (GREEN3, GREEN, 0x7AB05A)[i % 3], .006) for g in (-1, 1)]
        if k % 3 == 0: c.lathe([(0, .06), (.09, .06), (.10, .16), (.06, .24), (0, .24)], 0xB86A48, (.25, .06, 0), .01)
        elif k % 3 == 1: c.ball((-.22, .05, .10), (.12, .08, .10), stony(STONES[0], STONES[1]), .02)
        for i in range(4):
            x, y, zz, g, s = rng.uniform(-.38, .38), rng.uniform(-.14, .02), .16 + .085 * i + rng.uniform(-.02, .02), rng.choice((-1, 1)), rng.uniform(.8, 1.25); q = FC[(k + i // 2) % 8]
            c.ball((x, y, zz), (.050 * s, .018 * s, .030 * s), q, .004); c.slab([(0, 0), (.045 * s * g, .032 * s), (.045 * s * g, -.032 * s)][:: int(g)], .008, q, (x + g * .042 * s, y, zz), .003); c.ball((x - g * .028 * s, y - .015 * s, zz + .008), .0055, BLACK, .001)
glows('PetsTank', 0x5AB8E8, 1.1, 1.2, 60, *[(x, TY, FL + z, 0) for x, z in TK])(lambda c: c.box((0, TD / 2 - .012, .07), (TW - .03, .012, TH - .06), 0, .003))
# ---------------------------------------------------------------- the pens
PENS = ((-.55, 4.0), (2.05, 4.0)); PW, PD = 1.9, 1.5
@piece('pen', 2.2, 4200, *[(x, y, FL, 0) for x, y in PENS])
def _(c):
    q = grain(0xC89A62, 0x96683A, 2, 40, .5); h = .58; c.box((0, 0, 0), (PW - .04, PD - .04, .05), lumpy(STRAW, 0xB98E3E, .6, 40), .02); rng = np.random.default_rng(1)
    for i in range(70): x, y, a = rng.uniform(-.85, .85), rng.uniform(-.65, .65), rng.uniform(0, tau); c.rod((x, y, .055), (x + .10 * math.cos(a), y + .10 * math.sin(a), .065), .007, (STRAW, 0xF0D48C, 0xC99A48)[i % 3])
    for x in np.linspace(-PW / 2, PW / 2, 11): [c.box((x, g * PD / 2, 0), (.085, .035, h), q, .012) for g in (-1, 1)]
    for y in np.linspace(-PD / 2, PD / 2, 9)[1:-1]: [c.box((g * PW / 2, y, 0), (.035, .085, h), q, .012) for g in (-1, 1)]
    for z in (.12, .44): [c.box((0, g * (PD / 2 - .025), z), (PW, .03, .06), q, .008) for g in (-1, 1)]; [c.box((g * (PW / 2 - .025), 0, z), (.03, PD, .06), q, .008) for g in (-1, 1)]
    c.cup((.62, .42, .05), .12, .07, 0x4E8FB8, .014, .13, fill=0x9A6A3A)
for k, (t, q) in enumerate((('PUPPIES', ORANGE), ('BUNNIES', 0x8E5AA8))): piece('pensign%d' % k, 1.2, 700, (PENS[k][0], PENS[k][1] - PD / 2 - .03, FL + .36, 0))(lambda c, t=t, q=q: label(c, .74, .20, q, [(t, 0, 0, .105, CREAM)], CREAM, .03))
PUP = ((-.45, -.18, 15, 0xD9A05A, 0xA8703A, None), (.10, .22, -40, 0x6E4A32, 0x4E3222, None), (.48, -.25, 30, 0xF4EFE4, None, 0x3A322E))
for k, (x, y, a, f, g, sp) in enumerate(PUP): piece('pup%d' % k, .9, 2400, (PENS[0][0] + x, PENS[0][1] + y, FL + .05, a))(lambda c, f=f, g=g, sp=sp, k=k: creature(c, f, g, ears='flop', s=.88, spots=sp, collar=(RED, 0x4E8FB8, 0x4E9A6A)[k], muzzle=.05))
for k, (x, y, a, f) in enumerate(((-.42, .10, 25, 0xF4EEE4), (.08, -.28, -15, 0xA8876A), (.45, .20, 50, 0x8A8E96))): piece('bun%d' % k, .8, 2000, (PENS[1][0] + x, PENS[1][1] + y, FL + .05, a, .82))(lambda c, f=f: creature(c, f, None, ears='long', s=.72, collar=None, tail=False, muzzle=.028))
# ---------------------------------------------------------------- the kittens' tree by the window
TX, TYY = 1.55, 1.25
@piece('cattree', 2, 3200, (TX, TYY, FL, 0))
def _(c):
    car = lumpy(0xC9B490, 0x9A8560, .4, 45); rp = lambda x, y, z: mix(paint(len(x), 0xD9BE8C), 0xA88A54, .6 * ss(np.sin(z * 210), -.1, .8)); c.box((0, 0, 0), (1.05, .62, .08), car, .03)
    for x, h in ((-.34, 1.15), (.32, .62)): c.rod((x, 0, .05), (x, 0, h), .060, rp)
    c.box((-.34, 0, 1.14), (.50, .46, .08), car, .035); c.box((.32, 0, .60), (.50, .46, .08), car, .035); c.box((-.30, .02, .08), (.42, .44, .36), car, .04); c.ball((-.30, -.20, .24), (.12, .03, .12), 0x2E2822, .004); c.rod((.50, -.18, .60), (.50, -.18, .36), .005, CREAM); c.ball((.50, -.18, .33), .035, RED)
for k, (x, z, a, f, sp) in enumerate(((-.34, 1.22, 12, 0xE59A4A, 0xB86A24), (.32, .68, -25, 0x5A5660, None), (.05, .08, 20, 0xF4EEE4, 0xC98A4A))): piece('kit%d' % k, .8, 2000, (TX + x, TYY - .02, FL + z, a))(lambda c, f=f, sp=sp, k=k: creature(c, f, None, ears='point', s=.68, spots=sp, collar=(0x4E8FB8, RED, 0x8E5AA8)[k], muzzle=.026))
# ---------------------------------------------------------------- birds and hamsters on the back wall's right
BX = [1.05, 1.95]
@piece('stand', 5, 2600, (3.0, Y1 - .34, FL, 0))
def _(c): counter(c, 4.9, .60, .82, 0xF1EDE2, 0xD8D0BE, wood(OAK, OAK2), 7)
@piece('birdcage', 1.3, 2600, *[(x, Y1 - .34, FL + .84, 0) for x in BX])
def _(c):
    c.cyl((0, 0, 0), .27, .06, BRASS, .015); [c.line([(.255 * math.cos(a), .255 * math.sin(a), .05), (.255 * math.cos(a), .255 * math.sin(a), .55), (.16 * math.cos(a), .16 * math.sin(a), .74), (0, 0, .82)], .0075, BRASS, n=4) for a in np.arange(16) * tau / 16]; c.torus((0, 0, .55), .255, .011, BRASS); c.torus((0, 0, .87), .045, .010, BRASS, axis=1); c.rod((-.24, 0, .26), (.24, 0, .26), .012, wood(OAK, OAK2))
@piece('bird', .7, 900, *[(x + dx, Y1 - .34, FL + 1.11, a) for x in BX[:1] for dx, a in ((-.08, 20), (.09, -30))])
def _(c): c.ball((0, 0, .055), (.042, .055, .058), 0x5AB06A, .008); c.ball((0, -.018, .125), .037, 0xF2D25A, .008); c.ball((0, -.056, .118), (.010, .016, .012), 0xE8813A); [c.ball((g * .024, -.040, .134), .006, BLACK, .001) for g in (-1, 1)]; c.rod((0, .04, .04), (0, .10, -.05), .015, 0x3F7FB8, .008); [c.ball((g * .038, .012, .06), (.012, .040, .036), 0x3F8E54) for g in (-1, 1)]
@piece('bird2', .7, 900, (BX[1], Y1 - .34, FL + 1.11, 15))
def _(c): c.ball((0, 0, .065), (.050, .062, .070), 0xF4F0E6, .008); c.ball((0, -.018, .150), .044, 0xF4F0E6, .008); [c.rod((0, .0 + k * .012, .18), (0, .02 + k * .025, .24 - k * .01), .010, 0xF2C53A, .005) for k in range(3)]; c.ball((0, -.060, .142), (.012, .018, .016), 0x4A4440); [c.ball((g * .028, -.046, .162), .006, BLACK, .001) for g in (-1, 1)]; [c.ball((g * .040, -.030, .142), (.010, .012, .012), 0xF0955A) for g in (-1, 1)]; c.rod((0, .05, .04), (0, .11, -.06), .017, 0xE4DED0, .010)
@piece('hamster', 1.4, 3000, (3.15, Y1 - .34, FL + .84, 0), (4.35, Y1 - .34, FL + .84, 0))
def _(c):
    c.box((0, 0, 0), (1.0, .46, .12), 0x4E8FB8, .03); c.box((0, 0, .10), (.94, .40, .03), lumpy(STRAW, 0xB98E3E, .6, 60), .01); [c.rod((x, y, .1), (x, y, .56), .0065, CHROME) for x in np.linspace(-.48, .48, 17) for y in (-.21, .21)]; [c.rod((g * .48, y, .1), (g * .48, y, .56), .0065, CHROME) for g in (-1, 1) for y in np.linspace(-.14, .14, 5)]; [c.rod((-.48, y, .56), (.48, y, .56), .010, CHROME) for y in (-.21, 0, .21)]
    c.torus((.24, .02, .29), .13, .012, 0xE8556A, axis=1); [c.rod((.24, .02, .29), (.24 + .13 * math.cos(a), .02, .29 + .13 * math.sin(a)), .006, 0xE8556A) for a in np.arange(6) * tau / 6]; c.box((-.28, .06, .11), (.20, .18, .15), wood(OAK, OAK2), .02)
    for x, y, q in ((-.05, -.08, 0xE0A860), (.24, 0, 0xC98A54)): z = .165; c.ball((x, y, z), (.058, .040, .042), q, .008); c.ball((x - .05, y, z + .012), (.032, .030, .030), CREAM, .010); [c.ball((x - .045, y + g * .020, z + .042), .011, q) for g in (-1, 1)]; [c.ball((x - .070, y + g * .017, z + .020), .0055, BLACK, .001) for g in (-1, 1)]
@piece('petsign', 3.2, 2600, (3.0, Y1 - .05, FL + 2.45, 0))
def _(c): label(c, 3.0, .38, ORANGE, [('SMALL AND FEATHERED', 0, 0, .155, CREAM)], CREAM, .06, .04)
# ---------------------------------------------------------------- food, beds, toys
@piece('shelf', 3.6, 2600, (IX - .28, 5.15, FL, -90))
def _(c): shelves(c, 3.3, .46, (.12, .72, 1.30, 1.84), 2.0, 3, 0xF1EDE2, 0xD8D0BE, 0xDCE8DF)
BAGS = [(IX - .28, 5.15 + g * (.25 + .37 * i), FL + z, -90) for z in (.12, .72) for g in (-1, 1) for i in range(4)]
for k, (q, q2, t) in enumerate(((0x4E8FB8, 0x35688A, 'CHOW'), (0xC8463A, 0x92281E, 'BARK'), (0x6A9A4A, 0x4A7232, 'OINK'))):
    piece('bag%d' % k, 1, 900, *[p for i, p in enumerate(BAGS) if (i // 2 + i // 8) % 3 == k])(lambda c, q=q, q2=q2, t=t: (c.box((0, 0, 0), (.33, .19, .46), wood(q, q2, 12, .4), .05, sag=.005), c.box((0, 0, .44), (.31, .06, .05), q2, .02), c.ball((0, -.093, .24), (.115, .014, .115), CREAM), c.text(t, (0, -.105, .24), .062, q2, .006)))
rng = np.random.default_rng(5); TIN = [(IX - .30 + dx, 3.62 + .125 * i, FL + z + s * .118, rng.uniform(0, 360)) for z in (1.30, 1.84) for dx in (-.08, .08) for s in (0, 1) for i in range(25) if rng.random() < (.95 if s == 0 else .55) and (s == 0 or z < 1.5) and abs(3.62 + .125 * i - 5.15) > .085]
for k, q in enumerate((0xE27A34, 0x8E5AA8, 0x4E9A6A)): piece('tin%d' % k, 1, 90, *[p for i, p in enumerate(TIN) if (i // 4) % 3 == k])(lambda c, q=q: (c.cyl((0, 0, 0), .052, .115, STEEL, .006), c.cyl((0, 0, .015), .054, .085, q, .004)))
@piece('bed', 1.3, 1100, *[(IX - .55, y, FL + z, a) for y, z, a in ((1.05, 0, 0), (1.05, .17, 30), (2.05, 0, 60))])
def _(c): c.torus((0, 0, .10), .29, .095, wood(0x7A8EA8, 0x58708C, 9, .5)); c.cyl((0, 0, .02), .27, .10, lumpy(0xF4EDDC, 0xD8CCB2, .5, 40), .03)
@piece('toys', 1.6, 3000, (3.95, 2.05, FL, 0))
def _(c):   # a barrel of balls, bones and rubber ducks
    c.lathe([(0, 0), (.30, 0), (.34, .30), (.31, .58), (0, .58)], grain(0xA8764A, 0x70482A, 2, 40, .6), r=.012, ribs=20, rib=.008); [c.torus((0, 0, z), r, .013, IRON) for z, r in ((.12, .335), (.46, .345))]; rng = np.random.default_rng(6)
    for i in range(17): a, r = rng.uniform(0, tau), rng.uniform(0, .24); c.ball((r * math.cos(a), r * math.sin(a), .61 + (.26 - r) * .28), rng.uniform(.058, .075), FC[i % 8], .004)
    c.rod((-.12, -.10, .74), (.10, -.14, .77), .025, CREAM); [c.ball((x + dx, y, z), .034, CREAM) for x, y, z in ((-.13, -.10, .74), (.11, -.14, .77)) for dx in (-.02, .02)]
piece('toysign', 1.1, 600, (3.95, 1.70, FL + .22, 0))(lambda c: label(c, .42, .20, CREAM, [('TOYS', 0, 0, .10, 0xC8463A)], None, .03))
# ---------------------------------------------------------------- the till, and leads on the wall behind it
CX, CY = -4.35, 4.55
piece('counter', 2.6, 3600, (CX, CY, FL, 90))(lambda c: counter(c, 2.2, .66, 1.0, ORANGE, ORANGE2, wood(OAK, OAK2), 4))
again(SHOP, DINER, 'register', 1.7, 2200, (CX, CY + .45, FL + 1.0, 90))
@piece('treats', 1.1, 1500, (CX + .02, CY - .25, FL + 1.005, 90))
def _(c): c.cup((0, 0, 0), .11, .20, 0xDCEBEC, .012, .11, fill=0xB4773A, level=.9); rng = np.random.default_rng(2); [(c.rod((x, y, .19), (x + .05, y + .02, .21), .014, 0xC98A4A)) for x, y in rng.uniform(-.07, .05, (8, 2))]; c.box((0, -.118, .06), (.15, .012, .07), CREAM, .004); c.text('TREATS', (0, -.126, .095), .021, RED, .004)
again(SHOP, DINER, 'stool', 2.2, 900, (-5.15, CY + .2, FL, 0, .95))
@piece('leads', 2.6, 4600, (-IX + .04, CY, FL + 1.75, 90))
def _(c):
    c.box((0, -.01, -.50), (2.3, .04, 1.0), wood(0xE2C79A, 0xBE9C68), .02); c.box((0, -.03, .50), (2.4, .06, .06), orange, .02)
    for k in range(9): x = -1.0 + k * .25; q = FC[k % 8]; c.rod((x, -.03, .32), (x, -.10, .33), .010, CHROME); c.line([(x - .03, -.075, .31), (x - .055, -.07, .0), (x - .02, -.07, -.32 + .05 * (k % 3)), (x + .035, -.07, -.05), (x + .03, -.075, .31)], .011, q, n=5) if k % 2 == 0 else (c.torus((x, -.075, .22), .085, .015, q, axis=1), c.ball((x, -.08, .125), (.018, .010, .022), BRASS))
@piece('board', 1.5, 1900, (-1.0, .22 + .035, 2.93, 180))
def _(c): label(c, 2.9, .30, GREEN2, [('ASK TO HOLD A BUNNY', 0, 0, .15, CREAM)], wood(OAK, OAK2), .05, .03)
piece('mat', 1.8, 300, (-4.1, .78, FL + .002, 0))(lambda c: c.box((0, 0, 0), (1.25, .74, .018), checks(ORANGE2, 0x7E3A2C, .16, CREAM, .010), .008))
piece('plant', 1.5, 1500, (-IX + .38, 2.0, FL, 20, 1.3))(lambda c: pot_plant(c, 7, .16))
def glass(): return [boxes('tanks', [(x, TY - TD / 2 + .004, FL + z + .06, TW - .03, .006, TH - .03) for x, z in TK])]
def solids():
    return boxes('PetsInside-colonly', [R.floor(), (-2.87, TY, FL, 4.66, .60, 2.2), (3.0, Y1 - .34, FL, 4.95, .64, 1.6), (IX - .28, 5.15, FL, .5, 3.35, 2.0), (TX, TYY, FL, 1.08, .66, 1.5), (3.95, 2.05, FL, .7, .7, .8), (IX - .55, 1.05, FL, .8, .8, .36), (IX - .55, 2.05, FL, .8, .8, .2), (CX, CY, FL, .72, 2.26, 1.3), (-IX + .38, 2.0, FL, .42, .42, .9), (-5.15, CY + .2, FL, .36, .36, .7)] + [(x, y, FL, PW + .06, PD + .06, .62) for x, y in PENS])
VIEWS = {'in': ((-4.1, .5, 1.75), (.6, 5.2, 1.1)), 'fish': ((-2.6, 6.2, 1.7), (-3.0, 8.6, 1.3)), 'pens': ((.7, 2.2, 1.75), (.6, 4.2, .4)), 'tree': ((.3, 2.9, 1.6), (1.8, 1.1, .8)), 'back': ((1.6, 6.3, 1.75), (3.4, 8.6, 1.3)), 'till': ((-2.7, 3.2, 1.7), (-5.2, 4.8, 1.3)), 'right': ((2.9, 3.0, 1.7), (5.6, 4.6, 1.0))}
if __name__ == '__main__': SHOP.build('clay_pets_in', glass, solids, views=VIEWS, size=2048)
