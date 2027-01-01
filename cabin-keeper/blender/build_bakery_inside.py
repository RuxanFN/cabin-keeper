"""
The bakery's inside in clay: the room, the counter with its glass case, the brick oven, racks of bread and Rosie's corner. The
same layout the plain one had (town_map.py's bakery_bld keeps the glass, the ceiling's collider and the walls).
    blender -b --factory-startup --python blender/build_bakery_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *
from build_bakery import X2, D, T, FL, BAY, RW, DR, TRAN, DX, ROSE, ROSE2, CRUST, CRUST2, CRUSTL

IX, Y0, Y1, CH = X2 - T, T, D - T, FL + 3.0
SHOP = Shop('BakeryIn'); piece, glows = SHOP.piece, SHOP.glows
R = Room(SHOP, IX, Y0, Y1, FL, CH, [(BAY[0], BAY[1], BAY[2], BAY[3]), RW, (DR[0], DR[1], FL - .3, TRAN[3])])
CX0, CX1, CY0, CY1, CT = -2.7, 1.5, 3.0, 3.65, FL + .99; CM, CYM = (CX0 + CX1) / 2, (CY0 + CY1) / 2
KX, KW, KD = -1.45, 2.2, .55                              # the pastry case
OX, OY, OH = 1.3, Y1 - .95, FL + 2.3                      # the oven's half width, front and top
RACKS, RZ = ((-IX + .05, -OX - .15), (OX + .45, IX - .05)), (.3, .75, 1.2, 1.65)
TB, CHAIRS = (2.45, 1.35), ((1.83, 1.35, 90), (3.07, 1.35, -90))
PENDS = ((-1.6, 1.7), (1.2, 1.7), (-1.6, 3.3), (.2, 3.3), (0, 4.9))
rose, cream = wood(ROSE, ROSE2, 7, .4), wood(CREAM, 0xDDCFB2, 6, .4)
behind = lambda x, y, z: (y > Y1 - .2) & (np.abs(x) < OX) & (z < OH)

R.bead(ROSE, ROSE2, hide=behind); R.plaster(FL + .98, 0xF3E6CC, 0xE0C79C, hide=behind)
R.rails((FL + 1.02, .032, .055, cream), (FL + .07, .07, .045, rose), (CH - .09, .07, .10, cream), hide=behind)
R.casings(cream); R.ceiling(0xF3E8D2, 0xCFBC98); R.beams([Y0 + .7 + 1.2 * k for k in range(5)]); R.checker(0xB8623E, 0x93482C, 0xEEE2C8, 0xD8C6A2, .37)

# ---------------------------------------------------------------- the counter and what is on it
@piece('counter', 4.6, 7000, (0, 0, 0, 0), vox=.0025)
def _(c):
    w = CX1 - CX0; c.box((CM, CYM, FL), (w, CY1 - CY0, CT - FL - .04), grain(OAK, OAK2, 0, 34, .4), .03); c.box((CM, CYM, FL), (w + .05, CY1 - CY0 + .05, .13), OAK2, .03); c.box((CM, CYM, CT - .06), (w + .12, CY1 - CY0 + .12, .06), wood(0xF1E8D8, 0xD6C7AC, 5, .5), .028)
    panels(c, CX0 + .04, CX1 - .04, 7, CY0 - .003, FL + .17, .70, ROSE, ROSE2); panels(c, CX0 + .04, CX1 - .04, 6, CY1 + .003, FL + .17, .70, OAK, OAK2, 1)
@piece('garland', 1.9, 2600, *[(CX0 + .50 + k * .80, CY0 - .085, CT - .06, 0, .952) for k in range(5)])
def _(c):   # new: gingerbread people on a ribbon along the counter
    z = lambda x: -.02 - .10 * (1 - (x / .42) ** 2); c.line([(x, 0, z(x)) for x in np.linspace(-.42, .42, 9)], .009, 0xB0302A)
    for i, x in enumerate((-.28, 0, .28)):
        with c.at((x, -.006, z(x) - .075), ay=x * 40):
            g = wood(0xB4703A, 0x8E5226, 30, .4); c.ball((0, 0, .043), (.030, .012, .030), g); c.ball((0, 0, -.010), (.026, .013, .038), g); [c.rod((0, 0, .008), (s * .052, 0, .014), .0135, g) for s in (-1, 1)]; [c.rod((s * .010, 0, -.03), (s * .030, 0, -.075), .0145, g) for s in (-1, 1)]
            for s in (-1, 1): c.ball((s * .010, -.012, .050), .0042, CREAM); c.rod((s * .046, -.013, .006), (s * .046, -.013, .022), .0032, CREAM); c.rod((s * .019, -.013, -.066), (s * .036, -.013, -.060), .0032, CREAM)
            [c.ball((0, -.014, q), .0052, 0xC2362C) for q in (.002, -.018)]
@piece('case', 2.8, 2000, (KX, CYM, CT, 0))
def _(c):
    c.box((0, 0, 0), (KW, KD, .06), grain(OAK, OAK2, 0, 40, .4), .022); case_frame(c, KW, KD, .55, BRASS, 0x9C6E2C); c.box((0, .06, .262), (KW - .08, KD - .22, .016), CREAM, .006); [c.rod((x, y, .05), (x, y, .27), .010, BRASS) for x in (-.7, 0, .7) for y in (-.04, .16)]
    for k in range(4): c.box(((k - 1.5) * .53, .0, .058), (.50, .46, .012), 0xD9DDDE, .005)
    for x, t in ((-.78, '1'), (0, '2'), (.78, '1')): c.box((x, -.215, .066), (.09, .012, .055), CREAM, .004); c.text(t, (x, -.222, .094), .036, ROSE2, .004)
XS = [KX + x for x in np.linspace(-.92, .92, 9)]
piece('croissant', 1, 420, *[(x, CYM - .09, CT + .070, (i * 37) % 30 - 15, 1.12) for i, x in enumerate(XS)])(made(CAFE, 'croissant'))
@piece('bun', 1, 260, *[(x, CYM + .09, CT + .070, i * 50) for i, x in enumerate(XS)])
def _(c): c.ball((0, 0, .034), (.060, .060, .036), wood(0xD9A057, 0xA86A2C, 40, .6)); [c.ball((.036 * math.cos(a), .036 * math.sin(a), .062 - .006 * (i % 2)), .0062, 0xFBF3DF) for i, a in enumerate(np.arange(0, 6, .9))]
@piece('roll', 1, 380, *[(x, CYM + .06, CT + .278, i * 63) for i, x in enumerate(XS[::2])])
def _(c): c.line([((.012 + .0065 * t) * math.cos(t * 1.25), (.012 + .0065 * t) * math.sin(t * 1.25), .022) for t in np.linspace(0, 6.6, 15)], .0165, lambda x, y, z: mix(paint(len(x), 0xD9A057), 0xFBF3E6, ss(z + .006 * np.sin(np.arctan2(y, x) * 5), .026, .034)), k=.001)
@piece('cupcake', 1, 320, *[(x, CYM + .06, CT + .278, i * 40) for i, x in enumerate(XS[1::2])])
def _(c): c.lathe([(0, 0), (.030, 0), (.042, .045), (0, .045)], 0xE7B7BE, r=.003, ribs=14, rib=.004); [c.torus((0, 0, z), r, .018, 0xFBF3E6) for z, r in ((.054, .024), (.072, .013))]; c.ball((0, 0, .086), .015, 0xFBF3E6); c.ball((0, 0, .106), .012, 0xC2242A)
@piece('cake', 1.5, 1700, (.56, CYM, CT, 0))
def _(c):
    c.lathe([(0, 0), (.075, 0), (.05, .02), (.022, .05), (.03, .15), (.205, .165), (.205, .18), (0, .18)], CREAM, r=.007); c.torus((0, 0, .175), .203, .010, ROSE)
    c.cyl((0, 0, .18), .152, .165, lambda x, y, z: np.where((np.abs(z - .262) < .012)[:, None], rgb(0xB8404E), rgb(0xF6DDE0)), .02); c.P(lambda x, y, z: smax(np.hypot(x, y) - .160, np.abs(z - .345 + .018 * np.maximum(0, np.sin(np.arctan2(y, x) * 9)) * ss(np.hypot(x, y), .13, .16)) - .016, .014), 0xFCF6EE, (-.17, .17, -.17, .17, .29, .375), .01)
    for k in range(9): a = k * tau / 9; c.ball((.115 * math.cos(a), .115 * math.sin(a), .368), (.022, .022, .015), 0xFCF6EE); c.ball((.115 * math.cos(a), .115 * math.sin(a), .388), .015, 0xC2242A)
piece('register', 1.7, 2200, (1.10, CYM + .02, CT, 180))(made(DINER, 'register'))
@piece('bell', 1, 260, (.73, CY0 + .10, CT, 0))
def _(c): c.cyl((0, 0, 0), .040, .012, OAK2, .004); c.lathe([(0, .012), (.036, .012), (.030, .034), (0, .046)], BRASS, r=.004); c.ball((0, 0, .050), .007, BRASS)

# ---------------------------------------------------------------- the oven
BRK = (0x9E4E38, 0x7E3A2A, 0xB0604A, 0x8A4432); arch = lambda x, z, r: np.where(z > FL + 1.25, np.hypot(x, z - FL - 1.25) - r, np.maximum(np.abs(x) - r, FL + .82 - z))
@piece('oven', 4.2, 15000, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: (y > Y1 - .03) | (z < FL + .005) & (n[:, 2] < -.5))
def _(c):
    bh, bw = .115, .27
    def face(x, y, z): return np.maximum(np.maximum(np.abs(x) - OX, OY - y), z - OH)
    def cell(x, y, z): r = np.floor((z - FL) / bh); u = np.where(np.abs(x) - OX > OY - y, y - OY, x) / bw + .5 * (r % 2); return u, r
    def d(x, y, z): u, r = cell(x, y, z); j = np.minimum(bw / 2 - np.abs(u % 1 - .5) * bw, bh / 2 - np.abs((z - FL) / bh % 1 - .5) * bh); return smax(smax(face(x, y, z) - .026 * ss(j, .004, .018) + .012, np.maximum(FL - z, y - Y1), .004), .10 - np.maximum(arch(x, z, .46) + .10, y - OY - .55), .01)
    def col(x, y, z): u, r = cell(x, y, z); j = np.minimum(bw / 2 - np.abs(u % 1 - .5) * bw, bh / 2 - np.abs((z - FL) / bh % 1 - .5) * bh); return mix(mix(pick(BRK, hash2(np.floor(u), r + 2)), 0xC2B49C, 1 - ss(j, .004, .011)), 0x2A1A14, .9 * ss(y, OY + .06, OY + .30) * (arch(x, z, .5) < .05))
    c.P(d, col, (-OX - .03, OX + .03, OY - .03, Y1, FL, OH), .004)
    for k in range(11):   # the arch's stones
        a = pi * k / 10
        with c.at((.565 * math.cos(a), OY - .02, FL + 1.25 + .565 * math.sin(a)), ay=90 - math.degrees(a)): c.box((0, 0, -.085), (.155, .10, .17), stony(BRK[k % 4], 0x6A3020, 20, .4), .022)
    for g in (-1, 1): [c.box((g * .565, OY - .02, FL + .83 + k * .142), (.17, .10, .134), stony(BRK[(k + g) % 4], 0x6A3020, 20, .4), .022) for k in range(3)]
    st = shade(0xA8A096, 0x857C72, 9, .6); c.box((0, OY - .10, FL + .73), (1.55, .30, .085), st, .03); [c.box((g * .6, OY - .06, FL + .56), (.13, .18, .18), st, .03) for g in (-1, 1)]
    c.box((0, (OY + .28 + Y1) / 2, OH - .02), (1.42, Y1 - OY - .30, CH - OH + .02), wood(0xA85A42, 0x7E3A2A, 9, .5), .04); c.box((0, OY - .02, OH - .01), (2 * OX + .18, .30, .10), grain(0x7A5234, 0x4E3320, 0, 30, .6), .035)
@glows('OvenEmber', 0xFF7A2A, 2.6, 2, 500, (0, OY + .42, FL + .84, 0))
def _(c): rng = np.random.default_rng(3); [c.ball((rng.uniform(-.34, .34), rng.uniform(-.08, .08), rng.uniform(.0, .10)), rng.uniform(.05, .09), 0) for _ in range(20)]
@piece('logs', 1.8, 900, (0, OY + .36, FL + .84, 0))
def _(c):
    for x0, y0, z0, x1, y1, z1 in ((-.34, -.08, .06, .30, .06, .10), (-.28, .08, .05, .34, -.10, .07), (-.22, .0, .16, .26, .02, .15)): c.rod((x0, y0, z0), (x1, y1, z1), .042, wood(0x4A3226, 0x241610, 30, .8))
@piece('irondoor', 2, 1300, (-.98, OY - .05, FL + 1.32, 0))
def _(c):   # its iron door, swung open and flat on the bricks
    c.P(lambda x, y, z: soft([np.where(z > .0, np.hypot(x, z) - .27, np.maximum(np.abs(x) - .27, -.38 - z)), np.abs(y) - .008], .014), shade(IRON, 0x54504C, 20, .5), (-.30, .30, -.03, .03, -.42, .31), .004); [c.rod((-.21, -.026, z), (.24, -.026, z), .015, 0x54504C) for z in (.05, -.26)]; c.line([(-.10, -.02, -.10), (-.10, -.07, -.10), (.04, -.07, -.10), (.04, -.02, -.10)], .013, BRASS)
@piece('ledge_bread', 1.3, 500, *[(x, OY - .12, FL + .815, a) for x, a in ((-.46, 20), (.0, 75), (.45, -30))])
def _(c): loaf(c, 'boule')
@piece('peel', 2.2, 900, (OX + .24, OY - .04, FL, 0))
def _(c):
    with c.at((0, 0, .01), ay=7): g = grain(0xC39A66, 0x8E6A3E, 2, 40, .5); c.rod((0, 0, .30), (0, 0, 1.72), .019, g); c.P(lambda x, y, z: soft([np.where(z > .14, np.hypot(x, np.minimum(z - .14, 0) + np.maximum(z - .14, 0) * .9) - .14, np.abs(x) - .14), np.abs(y) - .006, -z], .012), g, (-.17, .17, -.02, .02, 0, .32), .02)
@piece('clock', 1.4, 900, (0, OY + .27, OH + .40, 0))
def _(c):   # new: a clock with a rolling pin over it
    clock(c, .20, ROSE); g = grain(0xC39A66, 0x8E6A3E, 0, 40, .4); c.rod((-.16, -.045, .285), (.16, -.045, .285), .036, g); [c.rod((s * .16, -.045, .285), (s * .25, -.045, .285), .015, ROSE, .019) for s in (-1, 1)]
for i, (a, b) in enumerate(RACKS):
    @piece('rack%d' % i, 2.6, 2600, ((a + b) / 2, Y1 - .21, FL, 0), vox=.0028)
    def _(c, L=b - a):
        g = lambda ax: grain(OAK, OAK2, ax, 40, .5)
        for x in (-L / 2 + .03, L / 2 - .03): [c.box((x, y, 0), (.055, .055, 2.0), g(2), .018) for y in (-.17, .17)]; c.ball((x, -.17, 2.02), .034, OAK); c.ball((x, .17, 2.02), .034, OAK)
        for z in RZ: [c.box((0, y, z - .02), (L, .088, .03), g(0), .012) for y in np.linspace(-.15, .15, 4)]; c.box((0, -.20, z + .005), (L, .022, .05), g(0), .009)
B = {'boule': [], 'tin': [], 'bag': []}
for i, (a, b) in enumerate(RACKS):
    for j, z in enumerate(RZ):
        for k, x in enumerate(np.linspace(a + .20, b - .20, 7 if i == 0 else 6)): n = ('boule', 'tin', 'bag')[(k // 2 + j + i) % 3]; B[n].append((x, Y1 - .21, FL + z + .012, {'boule': k * 50, 'tin': 4 * (k % 3) - 4, 'bag': 5 * (k % 3) - 5}[n]))
for n, pl in B.items(): piece('loaf_' + n, 1.2, 240, *pl)(lambda c, n=n: loaf(c, n))
@piece('sack', 1.7, 1700, (IX - .30, 4.25, FL, -80), (IX - .30, 4.80, FL, -104))
def _(c):
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .22), (.17 + .03 * np.sin(z * 7), .13, .22), .09) - .010 * noise(x, y, z, 14), wood(0xE4D8BC, 0xBFAF8A, 16, .5), (-.24, .24, -.17, .17, 0, .47), .01); c.lathe([(0, .42), (.075, .42), (.045, .475), (.080, .56), (.06, .565), (0, .52)], 0xE4D8BC, r=.012, ribs=9, rib=.010); c.torus((0, 0, .475), .050, .013, 0x9C6E3E); c.text('FLOUR', (0, -.135, .235), .082, ROSE2, .016)
@piece('sack_top', 1.5, 1000, (IX - .31, 4.52, FL + .46, -92))
def _(c): c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .11), (.26, .15, .10 + .015 * np.cos(x * 9)), .085) - .010 * noise(x, y, z, 14), wood(0xE4D8BC, 0xBFAF8A, 16, .5), (-.29, .29, -.18, .18, -.01, .24), .01); c.text('RYE', (0, -.150, .105), .080, ROSE2, .016)

# ---------------------------------------------------------------- the customers' side
@piece('menu', 1.8, 5200, (-IX + .025, 2.0, FL + 1.85, 90))
def _(c):
    hungboard(c, 1.40, 1.0, [('FROM THE OVEN', 0, .33, .092, 0xF0C66E), *[(t, -.12, .13 - k * .17, .062, CREAM) for k, t in enumerate(('CINNAMON ROLL', 'LOAF OF BREAD', 'BOX OF COOKIES'))], *[(t, .53, .13 - k * .17, .066, 0xF0C66E) for k, t in enumerate('249')]])
    c.line([(-.52, -.02, .235), (-.2, -.02, .255), (.2, -.02, .23), (.52, -.02, .25)], .006, CREAM); [c.ball((x, -.018, -.385), (.050, .008, .022), 0xD9A057) for x in (-.14, 0, .14)]
@piece('table', 1.9, 1300, (*TB, FL, 0))
def _(c): c.lathe([(0, .72), (.385, .72), (.395, .74), (.385, .76), (0, .76)], wood(0xF1E8D8, 0xD6C7AC, 9, .5), r=.012); c.torus((0, 0, .738), .390, .012, ROSE); c.lathe([(0, 0), (.23, 0), (.215, .022), (.06, .06), (.032, .14), (.030, .60), (.10, .70), (0, .72)], IRON, r=.008)
piece('chair', 2, 1500, *[(x, y, FL, a) for x, y, a in CHAIRS])(made(CAFE, 'chair'))
@piece('snack', 1.1, 900, (2.30, 1.26, FL + .765, 0))
def _(c): c.lathe([(0, 0), (.070, 0), (.105, .014), (.075, .008), (0, .008)], CREAM, r=.003); c.torus((0, 0, .014), .100, .005, ROSE); c.line([((.008 + .0072 * t) * math.cos(t * 1.25), (.008 + .0072 * t) * math.sin(t * 1.25), .028) for t in np.linspace(0, 6.6, 15)], .018, lambda x, y, z: mix(paint(len(x), 0xC98A44), 0xFBF3E6, ss(z, .033, .040)), k=.001)
@piece('mat', 2, 700, (DX, .62, FL, 180))
def _(c): c.box((0, 0, 0), (.95, .56, .022), wood(0xA57C48, 0x7E5A30, 20, .6), .009); c.text('FRESH BREAD', (0, 0, .022), .080, 0xF4E8D4, .008, up=True)
@piece('pic', 1.4, 1100, (IX - .025, 3.45, FL + 1.80, -90))
def _(c):   # new: the bakery on the day it opened
    frame(c, .62, .50, 0xBFD9DF); c.box((0, -.024, -.20), (.54, .012, .12), 0xF4F2EC, .005); c.box((0, -.032, -.12), (.26, .02, .20), 0xF0E2C6, .008); c.box((0, -.040, -.12), (.27, .02, .09), ROSE, .006); c.slab([(-.16, .08), (.16, .08), (0, .155)], .03, ROSE, (0, -.032, 0), .006); c.box((-.0, -.050, -.12), (.045, .012, .075), OAK2, .004); [c.box((x, -.048, -.095), (.06, .012, .045), 0xFFDFA0, .004) for x in (-.085, .085)]; [c.ball((x, -.045, -.135), (.012, .010, .024), h) for x, h in ((-.17, 0xB0302A), (.17, 0x3A6EA8))]; c.ball((.19, -.026, .13), (.030, .006, .030), 0xF6D67A)
piece('pendant', 1.5, 700, *[(x, y, CH - (.0 if y != 3.3 else .0), 0) for x, y in PENDS])(lambda c: pendant(c, .46, ROSE))
@glows('BakeBulb', 0xFFE2B0, 2.4, 1.2, 120, *[(x, y, CH, 0) for x, y in PENDS])
def _(c): c.ball((0, 0, -.575), (.050, .050, .055), 0)

def glass(): return [boxes('case', panes(KX, CYM, CT + .06, KW, KD, .47))]
def solids():
    B = [R.floor(), (CM, CYM, FL, CX1 - CX0 + .1, CY1 - CY0 + .1, CT - FL), (KX, CYM, CT, KW, KD, .55), (1.10, CYM + .05, CT, .44, .40, .5), (0, (OY + Y1) / 2, FL, 2 * OX, Y1 - OY, OH - FL), (0, OY - .1, FL + .7, 1.5, .28, .1), (IX - .30, 4.52, FL, .40, 1.05, .70), (TB[0], TB[1], FL + .70, .70, .70, .06), (TB[0], TB[1], FL, .2, .2, .7)]
    B += [((a + b) / 2, Y1 - .21, FL, b - a, .42, 2.0) for a, b in RACKS] + [(x, y, FL, .36, .36, .48) for x, y, _ in CHAIRS] + [(x + (-.19 if a > 0 else .19), y, FL + .48, .05, .32, .40) for x, y, a in CHAIRS]
    return boxes('BakeryInside-colonly', B)
VIEWS = {'in': ((-.3, .7, 2.0), (-.3, 5.5, 1.5)), 'left': ((1.2, 2.2, 2.0), (-3.5, 1.7, 1.6)), 'right': ((-.6, 2.0, 2.0), (3.5, 2.0, 1.4)), 'counter': ((-.5, 1.9, 1.95), (-.5, 3.3, 1.3)), 'case': ((-1.9, 2.4, 1.75), (-1.5, 3.3, 1.5)), 'behind': ((-3.0, 4.4, 2.1), (1.0, 5.6, 1.2)), 'oven': ((.6, 4.2, 2.0), (0, 6, 1.4)), 'till': ((.9, 2.2, 1.9), (.9, 3.3, 1.5)), 'front': ((.5, 5.6, 2.2), (0, 0, 1.3)), 'up': ((0, 3.4, 1.2), (.3, 6.0, 3.2))}
if __name__ == '__main__': SHOP.build('clay_bakery_in', glass, solids, views=VIEWS)
