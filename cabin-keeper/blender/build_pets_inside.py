"""
Inside Tall Pines Pets in clay: a wall of lit fish tanks, puppies and rabbits in straw pens, kittens on a climbing tree, birds, hamsters, shelves of
food, and the till. Measurements: east_shops.py.
    blender -b --factory-startup --python blender/build_pets_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from clay_pictures import *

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
        if k % 4 == 0:   # a castle
            q = stony(0xC9A0A8, 0x94707C); c.box((.20, .06, .05), (.20, .10, .13), q, .008); [c.cyl((.20 + g * .10, .06, .05), .038, .21 - .03 * (g > 0), q, .005) for g in (-1, 1)]; [c.lathe([(0, 0), (.050, 0), (.004, .09), (0, .09)], (0x8E5AA8, 0x4E8FB8)[g > 0], (.20 + g * .10, .06, .26 - .03 * (g > 0)), .003) for g in (-1, 1)]; [c.box((.14 + j * .04, .015, .17), (.022, .02, .026), q, .003) for j in range(4)]; c.ball((.20, .012, .085), (.026, .012, .042), 0x3A2A34)
        elif k % 4 == 1:   # a treasure chest, open
            w = wood(0x8A5C3A, 0x5E3A22, 20, .5); c.box((.18, .04, .06), (.19, .11, .08), w, .01); [c.ball((.18 + dx, .04 + dy, .145), .020, YEL) for dx in (-.06, -.02, .02, .06) for dy in (-.025, .02)]; [c.box((.18 + g * .07, -.018, .06), (.015, .012, .08), BRASS, .003) for g in (-1, 1)]
            with c.at((.18, .10, .145), ax=-55): c.rod((-.09, -.045, 0), (.09, -.045, 0), .048, w)
        elif k % 4 == 2: c.lathe([(0, .06), (.09, .06), (.10, .16), (.06, .24), (0, .24)], 0xB86A48, (.25, .06, 0), .01); c.ball((.25, -.04, .15), (.035, .02, .035), 0x3A2420)
        else: c.ball((-.22, .05, .10), (.12, .08, .10), stony(STONES[0], STONES[1]), .02)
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
    piece('bag%d' % k, 1, 900, *[p for i, p in enumerate(BAGS) if (i // 2 + i // 8) % 3 == k])(lambda c, q=q, q2=q2, t=t: (c.box((0, 0, 0), (.33, .19, .46), wood(q, q2, 12, .4), .05, sag=.005), c.box((0, 0, .44), (.31, .06, .05), q2, .02), c.ball((0, -.093, .24), (.115, .014, .115), CREAM), c.text(t, (0, -.105, .24), .046, q2, .006)))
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
# ---------------------------------------------------------------- who has been here: portraits, and everybody who found a home
def waffles(c):
    s = Sitter(c, z=.02, k=1.15, turn=-10)
    with s.head(): s.dog(0xC98A4A)
    with s.body(): s.furry(s.coat_of(0xC98A4A), 0x4E8FB8)
def duchess(c):
    s = Sitter(c, z=.0, k=1.2, turn=8)
    with s.head(): s.kitty(0x8A8E96, 0x5E626A)
    with s.body(): s.furry(s.coat_of(0x8A8E96, 0x6A6E76), RED)
def crumb(c):
    s = Sitter(c, z=-.02, k=1.25)
    with s.head(): s.nibbler(0xD9A25E)
    with s.body(): s.furry(s.coat_of(0xD9A25E, 0xC08A48), None)
for k, (f, n, g) in enumerate(((waffles, 'WAFFLES', (0x5E7E8E, 0x2C404A, 0xA9C8CE)), (duchess, 'DUCHESS', (0x8A4A56, 0x3E1E28, 0xD09A92)), (crumb, 'CRUMB', (0x6E7E52, 0x343E28, 0xB9C48A)))): piece('pet%d' % k, .85, 3000, (IX - .036, 2.80 - .95 * k, FL + 2.05, -90))(lambda c, f=f, n=n, g=g: portrait(c, .54, .62, f, g, name=n, plate_w=.34))
piece('petsofyear', 1.6, 1500, (IX - .04, 1.85, FL + 2.68, -90))(lambda c: label(c, 1.75, .22, ORANGE, [('PETS OF THE YEAR', 0, 0, .115, CREAM)], CREAM, .04))
HOME = (('fair', 0x7A4A2A, 'part', 'dog'), ('brown', 0x2A1D18, 'curly', 'cat'), ('tan', 0xB9B2A4, 'bun', 'bird'), ('dark', 0x241A15, 'back', 'cat'), ('fair', 0xA4522A, 'waves', 'dog'), ('tan', 0x3A2A1E, 'short', 'bird'))
def home(i):
    sk, h, st, pet = HOME[i]
    def f(c):
        s = Sitter(c, -.035, .025, .50, turn=8)
        with s.head(): s.face(sk, 1.0, brow=mixhex(h, .8)); s.hair(h, st)
        with s.body(): s.dressed((0x4E8FB8, 0xD9A441, 0x8E5AA8, 0x3E7A5A, 0xC8463A, 0x33527E)[i], neck=sk, lapels=False, open_=False)
        s = Sitter(c, .065, -.060, .30, turn=-8); c.t = c.t + np.array([0, -.10, 0]) / c.S
        with s.head(): s.dog(0xE0B070) if pet == 'dog' else s.kitty((0xE59A4A, 0x5A5660)[i % 2]) if pet == 'cat' else (s.B((0, 0, 0), (.085, .08, .10), 0x5AB06A), s.B((0, -.02, .07), (.075, .07, .07), 0xF2D25A), s.B((0, -.095, .055), (.022, .03, .024), 0xE8813A), s.eyes(.035, -.080, .085))
        if pet != 'bird':
            with s.body(): s.furry(0xE0B070 if pet == 'dog' else (0xE59A4A, 0x5A5660)[i % 2])
        c.t = c.t + np.array([0, .10, 0]) / c.S
    return f
@piece('homeboard', 1.5, 5200, (-IX + .04, 1.42, FL + 1.95, 90), vox=.0022)
def _(c):
    frame(c, 1.24, .98, lumpy(0xC99A62, 0x9A6E3C, .5, 40)); c.box((0, -.032, .325), (.98, .010, .12), CREAM, .003); c.text('WENT HOME HAPPY', (0, -.041, .385), .075, ORANGE2, .004)
    for i in range(6): snap(c, -.38 + .38 * (i % 3), .14 - .36 * (i // 3), home(i), (0x9CC4D8, 0xE8D8A8, 0xB9C8B0)[i % 3], (-5, 3, -2, 4, -4, 6)[i], .27, -.030, (RED, 0x4E8FB8, YEL)[i % 3])
# ---------------------------------------------------------------- the derby: two tortoises, day three
@piece('derby', 1.9, 7500, (-2.45, 1.70, FL, 8), vox=.0022)
def _(c):
    w = wood(PINE, PINE2, 10, .5); c.box((0, 0, 0), (1.70, .64, .20), wood(0x5E8A54, 0x44683E), .02); c.box((0, 0, .19), (1.62, .56, .02), lumpy(0x8AB060, 0x5E8A44, .5, 50), .006); [c.box((0, y, .19), (1.70, .04, .10), w, .010) for y in (-.31, .31)]; [c.box((x, 0, .19), (.04, .64, .10), w, .010) for x in (-.84, .84)]; c.box((0, 0, .205), (1.60, .012, .012), CREAM, .003)
    c.box((.66, 0, .206), (.09, .54, .006), checks(CREAM, BLACK, .045, CREAM, .001), .001); [c.rod((.66, y, .2), (.66, y, .56), .012, CREAM) for y in (-.27, .27)]; c.box((.66, 0, .50), (.025, .58, .12), RED, .008)
    with c.at((.646, 0, .56), az=-90): c.text('FINISH', (0, 0, 0), .085, CREAM, .005)
    for x, y, a, sh, num in ((-.10, -.14, 0, 0x7A8A3E, '1'), (.02, .14, 4, 0xA8763E, '2')):
        with c.at((x, y, .205), az=a):
            sk = wood(0xB9B070, 0x8A8448, 30, .5); c.P(lambda X, Y, Z: smax(ell(X, Y, Z, (0, 0, .035), (.115, .090, .085)) - .004 * np.abs(np.sin(X * 48)) * np.abs(np.sin(Y * 48)), .030 - Z, .01), lambda X, Y, Z, sh=sh: mix(paint(len(X), sh), mixhex(sh, .55), 1 - ss(np.abs(np.sin(X * 48)) * np.abs(np.sin(Y * 48)), .08, .30)), (-.12, .12, -.10, .10, .02, .13), .004); c.box((0, 0, .022), (.21, .165, .022), sk, .010)
            [c.ball((u, v, .022), (.030, .026, .024), sk, .006) for u in (-.075, .075) for v in (-.075, .075)]; c.line([(.10, 0, .045), (.135, 0, .062), (.150, 0, .072)], .022, sk, k=.004); c.ball((.165, 0, .080), (.030, .026, .025), sk, .006); [c.ball((.177, g * .020, .090), .0055, BLACK, .001) for g in (-1, 1)]; c.cyl((0, 0, .117), .034, .006, CREAM, .002); c.text(num, (0, 0, .123), .040, RED, .003, up=True)
    c.ball((.42, -.13, .225), (.035, .030, .018), 0x6AA84F, .004, .006, 60); c.ball((.45, .15, .225), (.040, .032, .018), 0x6AA84F, .004, .006, 60)
piece('derbysign', 1.0, 1700, (-2.45 - .06, 1.70 - .345, FL + .10, 8))(lambda c: label(c, .92, .13, CREAM, [('TORTOISE DERBY.  DAY 3', 0, 0, .046, RED2)], None, .02))
cardbacks(SHOP, ((-2.55, 1.10, 'COME BACK SOON', 0xE27A34), (-.45, 1.62, 'BYE, FISH', 0x4E8FB8), (1.35, 1.10, 'NO TAPPING', 0x8E5AA8)), .86, .34, .125)
# ---------------------------------------------------------------- bath day
@piece('tub', 2.0, 7500, (2.05, 6.35, FL, -12), vox=.0022)
def _(c):
    e = lambda x, y: np.hypot(x / .62, y / .34); c.P(lambda x, y, z: smax(smax((e(x, y) - .74 - .26 * np.clip((z - .14) / .42, 0, 1) ** .6) * .34, np.maximum(.14 - z, z - .58), .02), -np.maximum((e(x, y) - .90) * .34, .42 - z), .01), lambda x, y, z: np.where(((e(x, y) > .80 + .0 * z) & (z < .53))[:, None], rgb(0x4E8FB8), rgb(0xF4F0E6)), (-.66, .66, -.38, .38, .12, .60), .006)
    c.P(lambda x, y, z: np.abs(e(x, y) - .99) * .30 + np.abs(z - .575) * .7 - .030, 0xF4F0E6, (-.70, .70, -.42, .42, .52, .63), .01); [c.line([(x, y, .20), (x * 1.18, y * 1.25, .10), (x * 1.22, y * 1.3, .025)], .032, BRASS, .042) for x in (-.36, .36) for y in (-.19, .19)]
    rng = np.random.default_rng(12); [c.ball((.52 * r * math.cos(a), .27 * r * math.sin(a), .53 + .03 * (1 - r)), rng.uniform(.060, .095), 0xFAFCFF, .02) for r in (.35, .8) for a in np.linspace(0, tau, 11 if r > .5 else 6, endpoint=False) + r]
    f = wood(0xD9A05A, 0xA8703A, 14, .5); c.ball((-.12, 0, .66), (.15, .14, .15), f, .02); [c.ball(p, q, 0xFAFCFF, .01) for p, q in (((-.13, -.02, 1.005), .060), ((-.09, .01, 1.055), .042), ((-.12, 0, 1.095), .026), ((-.24, -.05, .70), .055), ((.0, -.08, .68), .060))]; c.ball((-.12, -.03, .88), (.115, .108, .105), f, .02); c.ball((-.12, -.150, .850), (.055, .060, .042), CREAM, .012); c.ball((-.12, -.208, .868), (.020, .015, .015), BLACK, .002)
    for g in (-1, 1): c.ball((-.12 + g * .046, -.128, .902), (.0155, .010, .020), BLACK, .001); c.ball((-.12 + g * .046 + .005, -.138, .909), .0050, 0xFFFFFF, .001); c.ball((-.12 + g * .115, -.010, .865), (.030, .050, .082), 0xA8703A, .01)
    c.ball((.30, -.08, .66), (.070, .052, .045), 0xF2C53A, .006); c.ball((.255, -.08, .725), .036, 0xF2C53A, .006); c.ball((.215, -.08, .722), (.018, .014, .008), 0xE8813A); [c.ball((.238, -.08 + g * .024, .735), .0055, BLACK, .001) for g in (-1, 1)]; c.ball((.365, -.08, .685), (.022, .018, .020), 0xF2C53A, .01)
    c.rod((.56, .06, .60), (.56, .06, .80), .020, BRASS); c.line([(.56, .06, .80), (.53, .06, .86), (.46, .06, .85), (.44, .06, .79)], .020, BRASS); [c.rod((.56, .06 + g * .02, .72), (.56, .06 + g * .085, .74), .012, BRASS) for g in (-1, 1)]
piece('bathsign', 1.0, 1300, (2.05 - .07, 6.35 - .39, FL + .36, -12))(lambda c: label(c, .52, .15, CREAM, [('BATH DAY', 0, 0, .064, 0x35688A)], None, .02))
@piece('towels', 1.0, 1600, (2.92, 6.55, FL, 18))
def _(c): w = wood(OAK, OAK2); c.cyl((0, 0, .38), .19, .035, w, .01); [c.rod((.12 * math.cos(a), .12 * math.sin(a), .39), (.17 * math.cos(a), .17 * math.sin(a), 0), .018, w) for a in (.5, 2.6, 4.7)]; [c.box((0, 0, .415 + k * .058), (.27, .22, .056), wood(q, mixhex(q, .8), 40, .5), .022) for k, q in enumerate((0xE58AB0, 0xF4F0E6, 0x4E8FB8))]; c.box((.02, -.02, .59), (.10, .06, .035), 0xF2C53A, .015)
# ---------------------------------------------------------------- the parrot who has heard too much
@piece('perch', 1.6, 4600, (-5.20, 3.00, FL, 62), vox=.0022)
def _(c):
    w = wood(OAK, OAK2); c.lathe([(0, 0), (.22, 0), (.21, .035), (.04, .06), (0, .06)], w, r=.01); c.rod((0, 0, .04), (0, 0, 1.22), .024, w); c.rod((-.24, 0, 1.22), (.24, 0, 1.22), .020, w); [c.cup((g * .22, 0, 1.235), .042, .045, STEEL, .005, .036, fill=(0x4E8FB8, 0xC98A4A)[g > 0]) for g in (-1, 1)]
    q = wood(0xD0382E, 0x8E221A, 34, .5); c.ball((0, .010, 1.37), (.070, .075, .115), q, .02); c.ball((0, -.020, 1.500), (.062, .064, .060), q, .02); [c.ball((g * .036, -.055, 1.505), (.026, .020, .030), CREAM, .006) for g in (-1, 1)]; [c.ball((g * .040, -.074, 1.512), (.0085, .006, .011), BLACK, .001) for g in (-1, 1)]; [c.ball((g * .040 + .003, -.080, 1.517), .003, 0xFFFFFF, .0005) for g in (-1, 1)]
    c.line([(0, -.070, 1.508), (0, -.112, 1.500), (0, -.118, 1.468)], .021, 0x3A3434, .006, .004); [(c.ball((g * .066, .025, 1.375), (.020, .055, .090), YEL, .01), c.ball((g * .070, .045, 1.325), (.016, .042, .070), 0x2F6FB0, .01)) for g in (-1, 1)]; c.line([(0, .055, 1.30), (0, .085, 1.15), (0, .095, .98)], .034, q, .012, .01); c.line([(.018, .062, 1.28), (.022, .092, 1.12), (.022, .10, 1.00)], .016, 0x2F6FB0, .008); [c.ball((g * .028, -.012, 1.245), (.018, .026, .012), 0x5A5250) for g in (-1, 1)]
piece('perchsign', .9, 1500, (-5.20 + .20 * math.cos(math.radians(-28)), 3.00 + .20 * math.sin(math.radians(-28)), FL + .72, 62))(lambda c: (c.rod((0, .19, .05), (0, .0, .05), .008, IRON), label(c, .46, .26, CREAM, [('DO NOT TEACH', 0, .050, .041, BLACK), ('HIM WORDS', 0, -.040, .052, RED)], None, .02)))
def glass(): return [boxes('tanks', [(x, TY - TD / 2 + .004, FL + z + .06, TW - .03, .006, TH - .03) for x, z in TK])]
def solids():
    return boxes('PetsInside-colonly', [R.floor(), (-2.87, TY, FL, 4.66, .60, 2.2), (3.0, Y1 - .34, FL, 4.95, .64, 1.6), (IX - .28, 5.15, FL, .5, 3.35, 2.0), (TX, TYY, FL, 1.08, .66, 1.5), (3.95, 2.05, FL, .7, .7, .8), (IX - .55, 1.05, FL, .8, .8, .36), (IX - .55, 2.05, FL, .8, .8, .2), (CX, CY, FL, .72, 2.26, 1.3), (-IX + .38, 2.0, FL, .42, .42, .9), (-5.15, CY + .2, FL, .36, .36, .7), (-2.45, 1.70, FL, 1.76, .84, .45), (2.05, 6.35, FL, 1.36, .90, .95), (2.92, 6.55, FL, .38, .38, .6), (-5.20, 3.00, FL, .46, .46, 1.5)] + [(x, y, FL, PW + .06, PD + .06, .62) for x, y in PENS])
VIEWS = {'in': ((-4.1, .5, 1.75), (.6, 5.2, 1.1)), 'fish': ((-2.6, 6.2, 1.7), (-3.0, 8.6, 1.3)), 'pens': ((.7, 2.2, 1.75), (.6, 4.2, .4)), 'tree': ((.3, 2.9, 1.6), (1.8, 1.1, .8)), 'back': ((1.6, 6.3, 1.75), (3.4, 8.6, 1.3)), 'till': ((-2.7, 3.2, 1.7), (-5.2, 4.8, 1.3)), 'gallery': ((3.0, 1.9, 1.9), (5.8, 1.9, 1.95)), 'homes': ((-3.9, 1.6, 1.9), (-5.8, 1.5, 1.9)), 'derby': ((-2.0, 3.0, 1.6), (-2.5, 1.6, .2)), 'bath': ((1.3, 5.0, 1.6), (2.2, 6.5, .6)), 'parrot': ((-4.0, 2.3, 1.75), (-5.3, 3.1, 1.3)), 'right': ((2.9, 3.0, 1.7), (5.6, 4.6, 1.0))}
if __name__ == '__main__': SHOP.build('clay_pets_in', glass, solids, views=VIEWS, size=2048)
