"""
The Scoop's inside in clay: the room, the long counter under its red canopy, the ice cream and machines behind it, stools,
tables and what hangs on the walls. The same layout the plain one had (town_map.py's icecream_bld keeps the glass, the
ceiling's collider and the walls); see clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_icecream_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *

X2, D, T, FL = 5.0, 9.0, .22, .35
IX, Y0, Y1, CH = X2 - T, T, D - T, FL + 3.4
MINT, MINT2, RED, RED2, WHITE, BLUE, WAFFLE, WAFFLE2, YEL = 0xA6DCC6, 0x74B49C, 0xD2483E, 0x9A2A26, 0xF7F3EA, 0x3E8EC8, 0xDDA45A, 0xA96E30, 0xEAB844
FLAV = ((0xF6E6B8, 'VANILLA'), (0xF2A0B6, 'BERRY'), (0x7A4A30, 'COCOA'), (0x9EDCB0, 'MINT'), (0xE9A24A, 'MAPLE'), (0xB79ADC, 'PLUM'))
SHOP = Shop('IceCreamIn'); piece, glows = SHOP.piece, SHOP.glows
R = Room(SHOP, IX, Y0, Y1, FL, CH, [(-X2 + .5, -1.15, FL + .8, FL + 2.6), (1.15, X2 - .5, FL + .8, FL + 2.6), (-.8, .8, FL - .3, FL + 2.45)])
CX, CY0, CY1, CT, BKY = 3.4, 5.0, 5.75, FL + 1.07, Y1 - .45; BT = FL + .9; CYM = (CY0 + CY1) / 2
STOOLS, TABLES = (-2.8, -1.7, -.6, 1.4, 2.5), ((-2.9, 1.7), (2.9, 1.7), (-2.9, 3.2), (2.9, 3.2))
LIGHTS = ((-2.6, 2.0), (2.6, 2.0), (-2.6, 4.2), (2.6, 4.2), (0, 3.2), (0, 7.2), (-3.0, 7.2), (3.0, 7.2))
mint, red, white, chrome, steel = wood(MINT, MINT2, 6, .4), wood(RED, RED2, 7, .4), wood(WHITE, 0xDCD5C4, 6, .4), wood(CHROME, STEEL2, 10, .5), wood(STEEL, STEEL2, 7, .4)
behind = lambda x, y, z: (y > Y1 - .2) & (z < FL + 2.55) & (np.abs(x) < IX - .1)

R.brick('wains', FL, FL + 1.0, WHITE, 0xE2DCCB, .30, .15, 0xB9C4BC, hide=behind); R.plaster(FL + .98, MINT, MINT2, hide=behind)
R.rails((FL + 1.02, .035, .055, red), (FL + .06, .06, .045, red), (CH - .08, .06, .10, white), hide=behind)
R.casings(white); R.ceiling(0xF6F0E2, 0xD8CEB8, .36); R.checker(0x35322F, 0x1F1D1C, 0xF1ECDF, 0xD6CDB9, .40)

# ---------------------------------------------------------------- the counter
RUN = [(-CX, CY0), (CX, CY0)]
def run(c, y0, y1, z0, z1, col, r, grow=0.0):   # the counter's shape: a long run, its ends turned 45 degrees toward the room
    m, h = (y0 + y1) / 2, (y1 - y0) / 2
    def d(x, y, z): q = np.minimum(np.maximum(np.abs(x) - CX, np.abs(y - m) - h), np.maximum(np.abs((np.abs(x) - CX - .32) * .7071 + (y - CY0 - .35) * .7071) - .45 - grow, np.abs(-(np.abs(x) - CX - .32) * .7071 + (y - CY0 - .35 - (m - CYM)) * .7071) - h)); return soft([q + r, np.abs(z - (z0 + z1) / 2) - (z1 - z0) / 2 + r], r)
    c.P(d, col, (-CX - 1.1, CX + 1.1, CY0 - .55, CY1 + .55, z0 - .01, z1 + .01), .006)
@piece('counter', 8, 14000, (0, 0, 0, 0), vox=.0021)
def _(c):
    w = .16; g = lambda x: w / 2 - np.abs(x / w % 1 - .5) * w
    run(c, CY0, CY1, FL, CT - .07, lambda x, y, z: mix(mix(paint(len(x), MINT), MINT2, .35 * hash2(np.floor(x / w), 2)), MINT2, 1 - ss(g(x), .004, .018)), .02); run(c, CY0 - .03, CY1 + .03, FL, FL + .14, red, .02); run(c, CY0 - .025, CY1 + .025, CT - .19, CT - .12, red, .02); run(c, CY0 - .09, CY1 + .09, CT - .085, CT, white, .035, .05)
@piece('rail', 7, 1800, (0, 0, 0, 0))
def _(c): c.rod((-CX, CY0 - .22, FL + .2), (CX, CY0 - .22, FL + .2), .032, chrome); [(c.rod((x, CY0 - .22, FL + .2), (x, CY0 + .02, FL + .2), .024, chrome), c.ball((x, CY0 - .22, FL + .2), .048, chrome)) for x in (-3.2, -1.6, 0, 1.6, 3.2)]
piece('stool', 2.2, 900, *[(x, CY0 - .45, FL, i * 37, 1.02) for i, x in enumerate(STOOLS)])(made(DINER, 'stool'))
piece('register', 1.7, 2200, (.4, CY0 + .42, CT, 180, .92))(made(DINER, 'register'))
@piece('napkins', 1.1, 700, (-2.2, CY0 + .3, CT, 0), (1.9, CY0 + .3, CT, 0), *[(x + .1, y, FL + .775, 0, .85) for x, y in TABLES])
def _(c): c.box((0, 0, 0), (.15, .10, .15), chrome, .025); c.box((0, -.046, .035), (.10, .02, .085), STEEL2, .012); c.box((0, 0, .135), (.10, .052, .045), 0xFCFAF4, .012)
@piece('cones', 1.3, 1500, (-1.70, CY0 + .34, CT, 0))
def _(c):   # new: cones standing in a rack
    c.box((0, 0, .13), (.46, .17, .018), white, .007); [c.rod((x, y, 0), (x, y, .135), .010, chrome) for x in (-.21, .21) for y in (-.065, .065)]
    for i, x in enumerate((-.15, -.05, .05, .15)):
        c.lathe([(0, .055), (.012, .055), (.046, .205), (.050, .205), (.050, .222), (0, .222)], lambda a, b, z: mix(paint(len(a), WAFFLE), WAFFLE2, .7 * np.maximum(ss(np.sin((np.arctan2(b, a) * 1.0 + z * 40) * 4), .75, 1), ss(np.sin((np.arctan2(b, a) - z * 40) * 4), .75, 1))), (x, 0, 0), .004)
        if i % 2: c.ball((x, 0, .25), (.056, .056, .050), FLAV[i][0], lump=.004, f=40); c.torus((x, 0, .222), .044, .013, FLAV[i][0], k=.004)
@piece('sprinkles', 1.1, 700, *[(x, CY0 + .32, CT, a) for x, a in ((.95, 0), (-.30, 60))])
def _(c):   # new: three jars of sprinkles
    rng = np.random.default_rng(2)
    for i, x in enumerate((-.07, 0, .07)):
        cols = ((0xF2A0B6, 0xEAB844, 0x3E8EC8), (0x7A4A30, 0x54301E, 0x8E5A3A), (0xD2483E, 0xF7F3EA, 0x9EDCB0))[i]; c.lathe([(0, 0), (.029, 0), (.031, .075), (0, .075)], lambda a, b, z, q=cols: pick(q, hash2(np.floor(a * 140), np.floor(b * 140) + 9 * np.floor(z * 140))), (x, 0, 0), .005); c.cyl((x, 0, .075), .030, .024, (RED, WHITE, MINT2)[i], .007); [c.ball((x + .012 * math.cos(t), .012 * math.sin(t), .100), .0035, INK) for t in (0, 2.1, 4.2)]

# ---------------------------------------------------------------- the canopy over it
KZ0, KZ1 = FL + 2.75, FL + 2.45; KA = math.degrees(math.atan2(KZ0 - KZ1, 1.4)); KL = math.hypot(1.4, KZ0 - KZ1)
@piece('canopy', 8.4, 9000, (0, 0, 0, 0), vox=.0022)
def _(c):
    s = lambda x, y, z: np.where((np.floor(x / .42 + .5) % 2 == 0)[:, None], rgb(RED), rgb(WHITE)); W = CX + .8
    with c.at((0, CY0 + .2, (KZ0 + KZ1) / 2 - .03), ax=KA): c.box((0, 0, 0), (2 * W, KL, .07), s, .03, .006)
    c.P(lambda x, y, z: smax(np.abs(y - CY0 + .52) - .026, np.maximum(np.abs(x) - W, np.maximum(z - KZ1 + .03, KZ1 - .16 - .07 * np.abs(np.cos(x / .42 * pi)) - z)), .02), s, (-W, W, CY0 - .56, CY0 - .48, KZ1 - .25, KZ1 + .05), .006)
    c.box((0, CY1 + .15, KZ0 - .03), (2 * W, .08, CH - KZ0 + .02), mint, .02)
@piece('post', 2.4, 1500, *[(g * (CX + .55), CY0 + .2, CT - .01, 0) for g in (-1, 1)])
def _(c):   # striped like candy
    h = CH - CT + .005; c.P(lambda x, y, z: np.maximum(np.hypot(x, y) - .062, np.abs(z - h / 2) - h / 2), lambda x, y, z: mix(paint(len(x), RED), WHITE, ss(np.sin(np.arctan2(y, x) + z * 14), -.12, .12)), (-.07, .07, -.07, .07, 0, h), .008); [c.torus((0, 0, z), .072, .020, chrome) for z in (.03, h - .03)]
@piece('board', 2.8, 5200, (0, CY0 - .53, KZ1 + .30, 0))
def _(c):
    c.box((0, 0, -.30), (2.75, .07, .64), red, .035); c.box((0, -.024, -.26), (2.62, .05, .56), white, .025); c.text('ICE CREAM', (0, -.048, .085), .285, RED, .024)
    for k, (t, h) in enumerate((('CONES', 0xE0603A), ('SUNDAES', BLUE), ('SHAKES', 0xDDA02A), ('SPLITS', 0x4E9A5E))): x = -.96 + k * .64; c.box((x, -.040, -.225), (.59, .035, .16), h, .02); c.text(t, (x, -.058, -.145), .078, WHITE, .010)
CONE_AT = [(g * 1.72, CY0 - .52, KZ1 + .02, 0) for g in (-1, 1)]
@piece('cone_sign', 1.6, 1500, *CONE_AT)
def _(c):   # new: a cone either side of the board
    c.lathe([(0, 0), (.02, 0), (.115, .30), (.125, .30), (.125, .345), (0, .345)], lambda a, b, z: mix(paint(len(a), WAFFLE), WAFFLE2, .75 * np.maximum(ss(np.sin((a + z * .45) * 80), .7, 1), ss(np.sin((a - z * .45) * 80), .7, 1))), r=.010, k=.004)
    for z, r, h in ((.39, .135, 0xF2A0B6), (.52, .115, 0xF6E6B8), (.63, .090, 0x9EDCB0)): c.ball((0, 0, z), (r, r, r * .80), h, .01, .006, 26)
    c.ball((0, 0, .72), .034, 0xC2242A); c.line([(0, 0, .74), (.02, 0, .79), (.05, 0, .81)], .006, 0x4E7A3A)

# ---------------------------------------------------------------- behind it
@piece('steelwall', 9, 1600, (0, 0, 0, 0), vox=.0022, hide=lambda x, y, z, n: y > Y1 - .01)
def _(c):
    c.box((0, Y1 - .025, FL + .90), (2 * IX - .12, .03, 1.70), STEEL2, .006)
    c.P(lambda x, y, z: np.maximum(np.abs(x) - IX + .05, soft([np.abs((x / 1.592 + .5) % 1 - .5) * 1.592 - .780, np.abs(z - FL - 1.75) - .86, np.abs(y - Y1 + .03) - .018], .012)), steel, (-IX, IX, Y1 - .07, Y1, FL + .85, FL + 2.63), .004)
@piece('backbar', 8.6, 9000, (0, 0, 0, 0), vox=.0021, hide=lambda x, y, z, n: y > Y1 - .02)
def _(c):
    w = 2 * IX - .3; c.box((0, BKY, FL), (w, .76, .86), steel, .03); c.box((0, BKY - .01, BT - .06), (w + .05, .84, .06), chrome, .025); c.box((0, BKY - .02, FL), (w + .02, .78, .12), wood(0x4A4644, 0x2E2B2A), .02)
    for i in range(9): x = -w / 2 + (i + .5) * w / 9; c.box((x, BKY - .385, FL + .18), (w / 9 - .07, .05, .62), mint, .025); c.rod((x - .13, BKY - .435, FL + .70), (x + .13, BKY - .435, FL + .70), .016, chrome); [c.rod((x + g * .13, BKY - .39, FL + .70), (x + g * .13, BKY - .435, FL + .70), .012, chrome) for g in (-1, 1)]
DIPS = (-3.3, -2.2)
@piece('dip', 2, 1500, *[(x, BKY, BT, 0) for x in DIPS])
def _(c):
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .07), (.50, .38, .07), .02), .135 - np.sqrt((np.abs((x + .48) % .24 - .12)) ** 2 + (np.minimum(np.abs(y + .15), np.abs(y - .15))) ** 2) + np.where(np.abs(x) > .48, 1, 0) * 0 - .03, .01), steel, (-.52, .52, -.40, .40, 0, .15), .005); [c.rod((g * .50, -.34, .13), (g * .50, .34, .40), .018, chrome) for g in (-1, 1)]; c.rod((-.50, .34, .40), (.50, .34, .40), .018, chrome); c.rod((-.50, -.34, .135), (.50, -.34, .135), .018, chrome)
TUB = {k: [] for k in range(6)}
for i, x in enumerate(DIPS):
    for j in range(4):
        for r, y in enumerate((-.15, .15)): TUB[(j + i * 2 + r * 3) % 6].append((x - .36 + j * .24, BKY + y, BT + .035, j * 77 + r * 40))
for k, pl in TUB.items():
    if pl: piece('tub%d' % k, 1.1, 500, *pl)(lambda c, h=FLAV[k][0]: (c.torus((0, 0, .095), .104, .010, chrome), c.P(lambda x, y, z: smax(np.hypot(x, y) - .100, np.abs(z - .06 - .018 * noise(x, y, 0 * z, 16) - .010 * np.sin(np.arctan2(y, x) * 2 + np.hypot(x, y) * 70)) - .05, .012), lambda x, y, z: mix(paint(len(x), h), 0xFFFFFF, .30 * ss(np.sin(np.arctan2(y, x) * 2 + np.hypot(x, y) * 70), .2, 1)), (-.105, .105, -.105, .105, 0, .15), .005)))
@piece('machine', 2, 3000, (.2, BKY, BT, 0))
def _(c):   # soft serve, three taps
    c.box((0, 0, 0), (.76, .60, .82), steel, .05); c.box((0, 0, .79), (.80, .64, .11), red, .045); c.box((0, -.285, .44), (.68, .06, .32), mint, .03); c.text('SOFT SERVE', (0, -.318, .665), .078, RED, .010); c.box((0, -.36, .02), (.60, .16, .035), chrome, .012); [c.box((x, -.37, .048), (.035, .13, .010), STEEL2, .004) for x in np.linspace(-.24, .24, 7)]
    for i, x in enumerate((-.2, 0, .2)): c.cyl((x, -.345, .33), .034, .19, chrome, .010); c.lathe([(0, .27), (.018, .27), (.030, .34), (0, .34)], chrome, (x, -.345, 0), .004, ribs=6, rib=.004); c.rod((x, -.345, .50), (x, -.42, .60), .014, INK); c.ball((x, -.43, .61), .027, (0xF6E6B8, 0xF2A0B6, 0x7A4A30)[i])
    with c.at((.2, -.37, .055)): c.lathe([(0, 0), (.008, 0), (.032, .10), (0, .10)], WAFFLE, r=.004); [c.torus((0, 0, .11 + k * .022), .024 - k * .009, .016, 0xF2A0B6) for k in range(3)]
piece('mixer', 1.5, 1000, (1.40, BKY - .02, BT, 0, 1.12), (1.78, BKY - .02, BT, 0, 1.12))(made(DINER, 'mixer')); piece('glasses', 1.2, 900, (2.25, BKY - .08, BT, 0))(made(DINER, 'glasses'))
@piece('cups', 1.5, 1100, (2.85, BKY - .06, BT, 0))
def _(c):   # paper cups in striped stacks
    for k, x in enumerate((-.16, 0, .16)):
        h = (.30, .38, .24)[k]; c.lathe([(0, 0), (.043, 0), (.056, .07), (.058, h), (.050, h), (.046, h - .05), (0, h - .05)], stripes((RED, BLUE, 0x4E9A5E)[k], WHITE, .034, 0), (x, 0, 0), .004); [c.torus((x, 0, z), .058, .0045, WHITE) for z in np.arange(.08, h, .035)]
@piece('conestack', 1.5, 1300, (3.40, BKY - .06, BT, 0))
def _(c):
    for k, x in enumerate((-.13, 0, .13)):
        for j in range(5 - k): c.lathe([(0, 0), (.045, 0), (.050, .030), (0, .030)] if j < 4 - k else [(0, 0), (.050, 0), (.046, .02), (.012, .15), (0, .155)], lambda a, b, z: mix(paint(len(a), WAFFLE), WAFFLE2, .6 * ss(np.sin(np.arctan2(b, a) * 10), .5, 1)), (x, 0, j * .046), .005); c.torus((x, 0, j * .046 + .008), .050, .006, WAFFLE2)
@piece('waffle', 1.5, 1500, (4.05, BKY - .04, BT, -8))
def _(c):   # new: the waffle iron, one just done
    c.cyl((0, 0, 0), .17, .06, INK, .02); c.cyl((0, 0, .055), .155, .035, chrome, .012); wf = lambda x, y, z: mix(paint(len(x), WAFFLE), WAFFLE2, .8 * np.maximum(ss(np.cos(x * 130), .5, .9), ss(np.cos(y * 130), .5, .9))); c.cyl((0, 0, .085), .140, .026, wf, .010)
    with c.at((0, .16, .09), ax=-68): c.cyl((0, .16, 0), .165, .05, chrome, .02); c.rod((0, .30, .025), (0, .42, .025), .018, INK)
    with c.at((-.30, -.02, .012), az=20): c.lathe([(0, 0), (.09, 0), (.14, .012), (0, .012)], WHITE, r=.004); [c.cyl((.01 * k, 0, .012 + k * .026), .105, .025, wf, .010) for k in range(2)]; c.box((.0, 0, .066), (.035, .035, .016), 0xF6DE8A, .006)
@piece('flavours', 2.8, 5600, (-2.7, Y1 - .055, FL + 2.72, 0))
def _(c):
    c.box((0, 0, -.40), (2.5, .05, .80), red, .03); c.box((0, -.018, -.36), (2.38, .04, .72), white, .02); c.text('TODAYS FLAVOURS', (0, -.036, .235), .135, RED, .014)
    for j, (h, t) in enumerate(FLAV): x, z = -.80 + (j % 3) * .78, .02 - (j // 3) * .22; c.ball((x - .24, -.042, z), (.062, .024, .058), h, lump=.004, f=30); c.text(t, (x + .07, -.036, z), .066, BLUE if j % 2 else RED2, .009)

# ---------------------------------------------------------------- the walls and the tables
@piece('eat', 2.6, 2800, (IX - .02, 2.6, FL + 2.2, -90))
def _(c): c.box((0, -.02, -.33), (2.0, .05, .66), mint, .035); c.box((0, -.038, -.29), (1.88, .04, .58), white, .025); c.text('EAT MORE', (0, -.056, .13), .19, 0x2F7F68, .018); c.text('ICE CREAM', (0, -.056, -.13), .19, RED, .018)
@piece('cola', 1.8, 1500, (-IX + .02, 2.8, FL + 2.2, 90))
def _(c): c.P(lambda x, y, z: soft([np.hypot(x, z) - .42, np.abs(y + .03) - .02 - .02 * ss(.42 - np.hypot(x, z), 0, .3)], .012), red, (-.45, .45, -.10, .01, -.45, .45), .004); c.torus((0, -.045, 0), .42, .032, WHITE, axis=1); c.text('COLA', (0, -.074, .02), .195, WHITE, .018); c.line([(-.25, -.07, -.14), (-.08, -.075, -.17), (.08, -.075, -.13), (.25, -.07, -.16)], .012, WHITE)
@piece('clock', 1.4, 900, (-IX + .02, 3.85, FL + 2.35, 90))
def _(c): clock(c, .23, RED, at=(3, 10))
@piece('poster', 1.7, 1700, (-IX + .02, 1.05, FL + 1.75, 90), (IX - .02, 4.55, FL + 1.75, -90))
def _(c):   # new: a sundae, framed
    frame(c, .62, .82, 0xF6C9D2, MINT2, 0x4E8E78); y = -.03; c.slab([(-.13, .02), (-.04, -.20), (.04, -.20), (.13, .02)], .03, 0xCFE6EC, (0, y, 0), .01); c.box((0, y, -.28), (.17, .03, .03), 0xCFE6EC, .01); c.rod((0, y, -.27), (0, y, -.19), .012, 0xCFE6EC)
    for x, z, h in ((-.07, .06, 0xF2A0B6), (.07, .06, 0x7A4A30), (0, .13, 0xF6E6B8)): c.ball((x, y - .004, z), (.080, .022, .072), h, .01)
    c.line([(-.06, y - .02, .17), (0, y - .025, .15), (.06, y - .02, .17)], .016, 0x54301E); c.ball((0, y - .01, .225), .026, 0xC2242A); c.rod((.06, y, .15), (.14, y, .28), .012, WAFFLE)
@piece('table', 1.9, 1300, *[(x, y, FL, 0) for x, y in TABLES])
def _(c): c.lathe([(0, .725), (.375, .725), (.385, .75), (.375, .772), (0, .772)], white, r=.012); c.torus((0, 0, .748), .384, .018, chrome); c.lathe([(0, 0), (.26, 0), (.24, .025), (.07, .06), (.040, .12), (.038, .62), (.10, .70), (0, .72)], chrome, r=.010)
SEATS = [(x + g * .62, y, FL, -90 * g) for x, y in TABLES for g in (-1, 1)]
@piece('chair', 1.8, 1300, *SEATS)
def _(c):   # the sitter looks to -Y
    c.cyl((0, 0, .42), .215, .075, red, .03); c.torus((0, 0, .455), .216, .014, chrome)
    for x, y in ((-.14, -.13), (.14, -.13), (-.14, .13), (.14, .13)): c.rod((x, y, .43), (x * 1.25, y * 1.25, 0), .016, chrome)
    c.line([(-.15, .15, .43), (-.16, .20, .70), (-.13, .225, .92), (0, .235, .97), (.13, .225, .92), (.16, .20, .70), (.15, .15, .43)], .015, chrome); c.box((0, .205, .74), (.27, .05, .17), red, .022)
@piece('mat', 2, 900, (0, .72, FL, 180))
def _(c): c.box((0, 0, 0), (1.2, .62, .022), wood(RED, RED2, 20, .5), .009); c.box((0, 0, .004), (1.08, .50, .022), WHITE, .008); c.text('SCOOP', (0, 0, .025), .20, BLUE, .008, up=True)
@piece('bunting', 5, 5200, (0, Y0 + .05, FL + 3.12, 180), vox=.0024)
def _(c):   # new: flags over the windows
    n = 21; W = 9.2; z = lambda x: -.10 * (1 - (abs(x) % (W / 3) / (W / 6) - 1) ** 2) if abs(x) < W / 2 else 0; z = lambda x: .09 * math.cos(x / (W / 6) * pi) - .06; c.line([(x, 0, z(x)) for x in np.linspace(-W / 2, W / 2, 25)], .012, WHITE)
    for i in range(n): x = (i - (n - 1) / 2) * W / n; c.slab([(-.13, .0), (.13, .0), (0, -.24)], .022, (RED, WHITE, 0x4FAE92, 0xF2A0B6, BLUE)[i % 5], (x, -.004, z(x)), .010)
piece('light', 1.4, 300, *[(x, y, CH - .012, 0) for x, y in LIGHTS])(lambda c: disc_light(c, .24))
@glows('IceLight', 0xFFF4DE, 2.0, 1.4, 160, *[(x, y, CH - .012, 0) for x, y in LIGHTS])
def _(c): c.ball((0, 0, -.045), (.195, .195, .038), 0)

def glass():   # the lids over the tubs
    out = []
    for x in DIPS: V = [(x - .48, BKY - .34, BT + .135), (x + .48, BKY - .34, BT + .135), (x + .48, BKY + .34, BT + .40), (x - .48, BKY + .34, BT + .40)]; out.append(mesh_of('lid', V, [(0, 1, 2, 3)]))
    return out
def solids():
    B = [R.floor(), (0, CYM - .02, FL, 2 * CX, .84, CT - FL), (0, BKY, FL, 2 * IX - .3, .82, .9), (.2, BKY, BT, .8, .64, .9), *[(x, BKY, BT, 1.0, .78, .15) for x in DIPS], (.4, CY0 + .42, CT, .42, .40, .5)] + [(g * (CX + .36), CY0 + .32, FL, .72, .80, CT - FL) for g in (-1, 1)] + [(g * (CX + .55), CY0 + .2, CT, .14, .14, CH - CT) for g in (-1, 1)]
    B += [(x, CY0 - .45, FL, .36, .36, .80) for x in STOOLS] + [(x, y, FL + .70, .70, .70, .07) for x, y in TABLES] + [(x, y, FL, .24, .24, .7) for x, y in TABLES] + [(x, y, FL, .38, .38, .49) for x, y, _, _ in SEATS] + [(x + (.21 if a < 0 else -.21), y, FL + .49, .05, .32, .46) for x, y, _, a in SEATS]
    return boxes('IceCreamInside-colonly', B)
VIEWS = {'in': ((0, .9, 2.0), (0, 6, 1.7)), 'left': ((1.5, 2.6, 2.0), (-4.7, 2.4, 1.6)), 'right': ((-1.5, 2.6, 2.0), (4.7, 2.6, 1.6)), 'counter': ((-.8, 3.7, 1.95), (-.8, 5.4, 1.4)), 'dips': ((-2.7, 6.7, 2.1), (-2.7, 8.4, 1.5)), 'machines': ((.9, 6.6, 2.0), (1.0, 8.5, 1.6)), 'cups': ((3.4, 6.7, 2.0), (3.5, 8.5, 1.5)), 'end': ((3.0, 3.9, 2.1), (3.9, 5.5, 1.2)), 'front': ((0, 6.7, 2.2), (0, 0, 1.6)), 'table': ((-1.9, 2.4, 1.9), (-3.0, 1.6, 1.0))}
if __name__ == '__main__': SHOP.build('clay_icecream_in', glass, solids, views=VIEWS)
