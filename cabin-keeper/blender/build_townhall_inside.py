"""
The town hall's lobby in clay: marble checker and a red runner, oak wainscot under cream plaster, a coffered ceiling with two
candle chandeliers, the clerk's counter with its brass grille, pigeonholes, the seal, flags, mayors' portraits, the notice board,
the clock, the charter in its case and the tree. The layout and measurements are the ones the plain one had (town_map.py's
townhall_bld keeps the colliders and the window glass); see clay_shop.py and clay_room.py.
    blender -b --factory-startup --python blender/build_townhall_inside.py -- [--out dir] [--preview prefix --only a,b --views in]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *

IX, IY0, IY1, FL, CH, GZ, GT = 6.7, .3, 10.7, .9, 4.65, 1.6, 4.0      # the room; the windows' sills and tops
SIDE_Y, FRONT_X = (2.0, 4.35, 6.7, 9.05), (-5.6, -3.28, 3.28, 5.6)
OAK, OAK2, PLA, PLA2, WHITE, WHITE2, RED, RED2, GOLD, GOLD2 = 0x8E5E38, 0x56351F, 0xF0E4C8, 0xDCC8A0, 0xF4EEE0, 0xD8CDB8, 0xA03230, 0x6E1E20, 0xDCAA40, 0x9C6E22
PAPER, PARCH = 0xF6F0E0, 0xE8D4A2
SHOP = Shop('HallIn'); piece, glows = SHOP.piece, SHOP.glows
white, gold, red, brass = wood(WHITE, WHITE2, 5, .35), wood(GOLD, GOLD2, 14, .5), wood(RED, RED2, 6, .45), wood(BRASS, 0x86622A, 12, .5)
oak = lambda ax=0: grain(OAK, OAK2, ax, 26, .5)
dark = lambda ax=0: grain(0x6A4228, 0x41261A, ax, 26, .5)
back = lambda x, y, z, n: y > -.002
LEAF = [(0, .235), (.045, .145), (.095, .165), (.085, .075), (.20, .105), (.165, .045), (.215, -.005), (.10, -.075), (.115, -.115), (.012, -.100), (.012, -.205)]; LEAF = np.asarray(LEAF + [(-x, z) for x, z in LEAF[::-1][:-1]])   # the town's maple leaf
PINE = np.asarray([(0, .23), (.09, .09), (.05, .09), (.14, -.03), (.08, -.03), (.18, -.15), (.03, -.15), (.03, -.22), (-.03, -.22), (-.03, -.15), (-.18, -.15), (-.08, -.03), (-.14, -.03), (-.05, .09), (-.09, .09)])

# ---------------------------------------------------------------- floor and runner
R = Room(SHOP, IX, IY0, IY1, FL, CH, [(-.85, .85, FL - .3, 3.8)]); R.checker(0xEDE7DA, 0xC9BFAE, 0x45403E, 0x2A2726, .70)
@piece('runner', 2.6, 300, *[(0, .55 + 1.2 + 2.4 * k, FL + .008, 0) for k in range(3)], hide=lambda x, y, z, n: n[:, 2] < .1)
def _(c):
    def col(x, y, z):
        e = .75 - np.abs(x); q = red(x, y, z); q = np.where((((e > .06) & (e < .12)) | (np.abs(e - .165) < .012))[:, None], rgb(GOLD), q); w = np.abs(np.abs(x) / .16 + np.abs((y / .6 + .5) % 1 - .5) * .6 / .16 - .8)
        return np.where(((w < .14) & (e > .25))[:, None], mix(q, GOLD, .8), q)
    c.P(lambda x, y, z: soft([np.abs(x) - .74, np.abs(y) - 1.22, np.abs(z - .008) - .002], .010) + .0015 * noise(x, y, z, 14), col, (-.75, .75, -1.2, 1.2, -.006, .022), .003)

# ---------------------------------------------------------------- the walls, in lengths
def panelling(c, L, n, cut=None):   # raised oak panels up to the rail
    no = lambda x, z: cut(x, z) if cut else -9; w = L / n; z0, z1 = FL, FL + 1.0
    def d(x, y, z): u = np.abs(((x + L / 2) / w) % 1 - .5) * w; q = np.minimum(w / 2 - .075 - u, np.minimum(z - z0 - .24, z1 - .11 - z)); return np.maximum(np.maximum(np.maximum(-y - .030 + .020 * ss(q, 0, .012) - .026 * ss(q, .030, .062), y - .07), np.maximum(np.abs(x) - L / 2, np.maximum(z0 - z, z - z1))), no(x, z))
    c.P(d, oak(2), (-L / 2, L / 2, -.045, .08, z0, z1), .004)
    for z, t, o in ((z1 + .01, .040, .085), (z0 + .09, .09, .06)): c.P(lambda x, y, zz, z=z, t=t, o=o: np.maximum(np.maximum(soft([np.abs(y) - o + .02, np.abs(zz - z) - t + .02], .02), np.abs(x) - L / 2), no(x, zz)), oak(0), (-L / 2, L / 2, -o - .01, .02, z - t - .01, z + t + .01), .006)
def crown(c, L): c.P(lambda x, y, z: np.maximum(np.minimum(soft([np.abs(y) - .12, np.abs(z - CH + .06) - .05], .03), soft([np.abs(y) - .06, np.abs(z - CH + .17) - .06], .03)), np.abs(x) - L / 2), white, (-L / 2, L / 2, -.16, .02, CH - .27, CH + .01), .006)
def length(c, L, n=3, cut=None):   # a batten covers each join
    panelling(c, L, n, cut); plastering(c, L, FL + .98, CH, PLA, PLA2, cut); crown(c, L); [c.P(lambda x, y, z, g=g: np.maximum(np.maximum(soft([np.abs(x - g * L / 2) - .030, np.abs(y) - .018], .012), np.abs(x) - L / 2), np.maximum(FL + 1.03 - z, z - CH + .2)), white, (g * L / 2 - .05, g * L / 2 + .05, -.04, .03, FL + 1.0, CH), .005) for g in (-1, 1)]
def window_wall(c, L):
    length(c, L, 3, lambda x, z: np.minimum(.50 - np.abs(x), np.minimum(z - GZ, GT - z)))
    for g in (-1, 1): c.box((g * .555, -.035, GZ - .04), (.13, .08, GT - GZ + .10), white, .025); c.box((g * .485, .12, GZ), (.045, .30, GT - GZ), white, .012)
    c.box((0, -.04, GT), (1.32, .10, .15), white, .03); c.box((0, -.06, GT + .14), (1.42, .15, .06), white, .022); c.box((0, .12, GT - .04), (1.0, .30, .05), white, .012); c.box((0, .03, GZ - .05), (1.30, .40, .07), white, .025)
for n, L, at in (('bay', 2.35, [(g * IX, y, 0, -90 * g) for g in (-1, 1) for y in SIDE_Y]), ('bayf', 2.32, [(x, IY0, 0, 180) for x in FRONT_X])): piece(n, 4.0, 3600, *at, vox=.0026, hide=lambda x, y, z, n: y > .27)(lambda c, L=L: window_wall(c, L))
CURT = [(x, IY0, 180, g) for x in FRONT_X for g in (-1, 1)] + [(w * IX, y, -90 * w, g) for w in (-1, 1) for y in SIDE_Y for g in (-1, 1) if (w, y, g) not in ((-1, 4.35, 1), (-1, 6.7, -1))]   # none beside the notice board
@piece('rod', 2.4, 260, *[(x, IY0, 0, 180) for x in FRONT_X], *[(w * IX, y, 0, -90 * w) for w in (-1, 1) for y in SIDE_Y])
def _(c): c.rod((-.72, -.12, GT + .06), (.72, -.12, GT + .06), .020, brass); [c.ball((g * .74, -.12, GT + .06), .036, brass) for g in (-1, 1)]
for g in (-1, 1):   # new: green curtains, tied back
    @piece('curtain%d' % (g > 0), 3.2, 700, *[(x, y, 0, a) for x, y, a, k in CURT if k == g])
    def _(c, g=g): c.P(lambda x, y, z: soft([np.abs(x - g * (.63 - .05 * bump(z, 2.15, .25))) - (.10 - .055 * bump(z, 2.15, .22)), np.abs(y + .115) - .012 - .016 * np.sin((x - g * .63) * 75), np.abs(z - 2.62) - 1.40], .022), wood(0x3F6B50, 0x274634, 6, .5), (g * .63 - .17, g * .63 + .17, -.19, -.05, 1.18, 4.06), .006); c.box((g * .60, -.115, 2.12), (.13, .115, .05), gold, .02)
piece('end0', 3.8, 500, *[(g * IX, .5625, 0, -90 * g) for g in (-1, 1)], hide=back)(lambda c: length(c, .525, 1)); piece('end1', 3.8, 500, *[(g * IX, 10.4625, 0, -90 * g) for g in (-1, 1)], hide=back)(lambda c: length(c, .475, 1))
piece('plain', 3.8, 1500, *[(g * x, IY1, 0, 0) for g in (-1, 1) for x in (3.25, 5.55)], hide=back)(lambda c: length(c, 2.3, 3))
@piece('behind', 4.6, 900, (0, IY1, 0, 0), hide=back)
def _(c): plastering(c, 4.2, FL, CH, PLA, PLA2); crown(c, 4.2)
@piece('entry', 4.4, 2600, (0, IY0, 0, 180), hide=lambda x, y, z, n: y > .24)
def _(c):
    length(c, 4.24, 5, lambda x, z: np.minimum(.86 - np.abs(x), 3.81 - z))
    for g in (-1, 1): c.box((g * .97, -.03, FL), (.17, .08, 2.98), white, .03); c.box((g * .97, -.045, FL), (.21, .11, .26), white, .03)
    c.box((0, -.035, 3.82), (2.12, .10, .20), white, .035); c.box((0, -.06, 4.01), (2.26, .16, .07), white, .025)
    c.box((0, -.03, 4.13), (1.7, .05, .22), dark(0), .02); c.text('MIND THE ICE', (0, -.058, 4.24), .115, GOLD, .010, 'slab')

# ---------------------------------------------------------------- the coffers and the chandeliers
def coffer(c, w, h=2.08):
    e = lambda x, y: np.minimum(w / 2 - np.abs(x), h / 2 - np.abs(y)); c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - w / 2, np.abs(y) - h / 2), np.maximum(z - .02, -z - .012 - .19 * ss(.125 - e(x, y), 0, .03) - .06 * ss(.24 - e(x, y), 0, .04))), lambda x, y, z: np.where((z < -.03)[:, None], white(x, y, z), mix(paint(len(x), 0xE4E9E0), 0xCFDACF, .4 * ss(noise(x, y, z * 0, 3), 0, 1))), (-w / 2, w / 2, -h / 2, h / 2, -.27, .03), .004)
    c.ball((0, 0, -.02), (.09, .09, .055), gold, .01); [c.ball((.20 * math.cos(k * tau / 8), .20 * math.sin(k * tau / 8), -.012), (.10, .10, .032), white, .02) for k in range(8)]; c.torus((0, 0, -.012), .36, .026, white)
hide_up = lambda x, y, z, n: n[:, 2] > .3
piece('coffer', 2.6, 700, *[(x, 1.34 + 2.08 * j, CH, 0) for x in (-3.3, -1.1, 1.1, 3.3) for j in range(5)], hide=hide_up)(lambda c: coffer(c, 2.2)); piece('coffer_e', 2.6, 700, *[(g * 5.55, 1.34 + 2.08 * j, CH, 0) for g in (-1, 1) for j in range(5)], hide=hide_up)(lambda c: coffer(c, 2.3))
CHAND = [(0, y, CH - 1.2, 0) for y in (3.4, 6.5)]
@piece('chandelier', 2, 3600, *CHAND)
def _(c):
    [c.ball((0, 0, .34 + .058 * k), (.024 if k % 2 else .012, .012 if k % 2 else .024, .036), brass, .004) for k in range(12)]; c.lathe([(0, .92), (.10, .92), (.07, 1.00), (0, 1.0)], brass, r=.006)
    c.lathe([(0, -.34), (.03, -.32), (.04, -.26), (.11, -.18), (.13, -.10), (.06, -.02), (.12, .05), (.12, .10), (.045, .18), (.035, .30), (0, .33)], brass, r=.008); c.ball((0, 0, -.36), .040, brass)
    for k in range(8):
        a = k * tau / 8; p = lambda r, z, a=a: (r * math.cos(a), r * math.sin(a), z); c.line([p(.08, .02), p(.24, -.12), p(.42, -.12), p(.55, -.01)], .020, brass, n=5); c.line([p(.42, -.12), p(.47, -.02), p(.38, .02)], .012, brass, .007, n=4); c.lathe([(0, 0), (.035, 0), (.068, .022), (.068, .034), (.030, .034), (.030, .06), (0, .06)], brass, p(.55, 0), .004); c.cyl(p(.55, .05), .024, .13, CREAM, .006)
@glows('HallCandle', 0xFFD9A0, 2.6, 2, 420, *CHAND)
def _(c): [c.ball((.55 * math.cos(k * tau / 8), .55 * math.sin(k * tau / 8), .215), (.024, .024, .046), 0) for k in range(8)]

# ---------------------------------------------------------------- the clerk's counter
CY0, CY1, CT = 8.0, 8.7, FL + 1.05; EZ = CT + .06; GY = CY1 - .12
@piece('counter', 5.4, 5200, (0, 0, 0, 0), vox=.0026)
def _(c):
    c.box((0, 8.35, FL), (5.2, .66, 1.05), dark(2), .02); c.box((0, 8.35, CT - .01), (5.36, .84, .07), dark(0), .03); c.box((0, CY0 + .01, FL), (5.24, .06, .16), dark(0), .02); c.box((0, CY0, CT - .10), (5.24, .06, .09), oak(0), .025)
    for x in np.linspace(-2.15, 2.15, 6): c.box((x, CY0 + .01, FL + .20), (.72, .05, .70), oak(0), .02); c.box((x, CY0 - .01, FL + .29), (.52, .05, .52), oak(2), .025)
    for x in np.linspace(-2.58, 2.58, 7): c.box((x, CY0 - .005, FL + .16), (.10, .07, .80), oak(2), .025)
@piece('grille', 5.4, 5200, (0, GY, EZ, 0), vox=.0024)
def _(c):
    for x in (-2.56, -.5, .5, 2.56): c.rod((x, 0, 0), (x, 0, .86), .030, brass); c.ball((x, 0, .92), .050, brass)
    c.rod((-2.56, 0, .84), (2.56, 0, .84), .026, brass); [c.rod((g * .5, 0, .28), (g * 2.56, 0, .28), .016, brass) for g in (-1, 1)]; c.rod((-.5, 0, .70), (.5, 0, .70), .018, brass)
    for g in (-1, 1):
        for k in range(16): x = g * (.62 + .122 * k); c.rod((x, 0, 0), (x, 0, .84), .0125, brass)
        for k in range(8): c.torus((g * (.68 + .244 * k), 0, .56), .052, .011, brass, axis=1)
@piece('clerk_sign', 1.8, 1400, (0, GY, EZ + 1.03, 0))
def _(c): c.box((0, 0, -.13), (1.40, .06, .27), dark(0), .03); c.box((0, -.02, -.105), (1.30, .04, .22), oak(0), .02); c.text('TOWN CLERK', (0, -.042, .005), .125, GOLD, .012, 'slab')
@piece('garland', 2.6, 2600, (-1.32, CY0 - .06, CT - .03, 0), (1.32, CY0 - .06, CT - .03, 0))
def _(c):   # new: evergreen along the counter's edge
    f = lambda x: -.16 * (1 - (np.abs((x / 1.22 + 1) % 1 - .5) * 2) ** 2); X = np.linspace(-1.22, 1.22, 25); c.line([(x, 0, float(f(x))) for x in X], .035, GREEN2, n=2); rng = np.random.default_rng(3)
    for i in range(260): x = rng.uniform(-1.24, 1.24); z = float(f(x)); a = rng.uniform(0, tau); q = rng.uniform(.06, .09); c.rod((x, 0, z), (x + rng.uniform(-.05, .05), min(q * math.sin(a), .03), z + q * math.cos(a)), .014, (GREEN, GREEN2, GREEN3)[i % 3], .005, k=.003)
    for x in (-1.22, 0, 1.22): [c.ball((x + g * .055, -.05, .02), (.055, .025, .038), RED, .006) for g in (-1, 1)]; [c.rod((x, -.05, .01), (x + g * .05, -.055, -.15), .016, RED, .021) for g in (-1, 1)]; c.ball((x, -.07, .02), .024, RED)
    [c.ball((x, -.055, float(f(x)) + .01), .017, BERRY if i % 2 else GOLD) for i, x in enumerate(np.linspace(-1.05, 1.05, 14))]
@piece('desk', 1.9, 3400, (0, CY0 + .30, EZ, 0))
def _(c):   # the bell, the ledger, the inkwell and pen
    c.cyl((.30, -.08, 0), .075, .022, dark(0), .008); c.lathe([(0, .02), (.062, .02), (.056, .055), (.030, .078), (0, .082)], brass, (.30, -.08, 0), .004); c.ball((.30, -.08, .092), .012, brass); c.box((-.18, 0, 0), (.50, .35, .016), 0x6E2E26, .006)
    for g in (-1, 1): c.box((-.18 + g * .115, 0, .012), (.225, .31, .030), PAPER, .012); [c.box((-.18 + g * .115, .11 - .036 * k, .0425), (.17 if k % 3 else .11, .008, .002), 0x4A5470, .001) for k in range(7)]
    c.box((-.17, -.10, .038), (.022, .22, .008), RED, .002); c.lathe([(0, 0), (.040, 0), (.044, .035), (.020, .055), (.026, .062), (0, .062)], 0x2E3A5C, (.08, .14, 0), .004); c.line([(.08, .14, .05), (.12, .16, .16), (.19, .18, .25)], .010, PAPER, .016, n=5)
    c.lathe([(0, 0), (.05, 0), (.055, .09), (.048, .09), (.045, .012), (0, .012)], 0x4F8E8A, (.55, .02, 0), .004); c.torus((.612, .02, .048), .024, .008, 0x4F8E8A, axis=1); c.cyl((.55, .02, .02), .044, .055, 0x5A3420, .003)
@piece('stamps', 1.4, 1700, (-1.55, CY0 + .30, EZ, 0))
def _(c):
    c.box((0, 0, 0), (.44, .15, .035), dark(0), .010)
    for k in range(4): x = -.15 + .10 * k; c.box((x, 0, .035), (.055, .045, .030), dark(0), .006); c.lathe([(0, .06), (.012, .06), (.012, .10), (.026, .13), (.020, .16), (0, .165)], (0xA03230, 0x2E5C8A, 0x3F7A4E, 0xD89A2A)[k], (x, 0, 0), .003)
    c.box((.36, .02, 0), (.16, .11, .022), IRON, .006); c.box((.36, .02, .018), (.13, .08, .012), 0x7A2A3E, .004)
@piece('papers', 1.4, 1200, (1.60, CY0 + .30, EZ, 0))
def _(c):
    rng = np.random.default_rng(3)
    for k in range(7):
        with c.at((rng.uniform(-.015, .015), rng.uniform(-.015, .015), k * .013), az=rng.uniform(-8, 8)): c.box((0, 0, 0), (.23, .31, .012), PAPER if k % 2 else PARCH, .002)
    c.ball((.02, .03, .115), (.055, .045, .032), 0x8E9298, .004); c.box((-.36, 0, 0), (.26, .33, .06), dark(0), .010); c.box((-.36, 0, .05), (.215, .285, .016), PAPER, .002); c.box((.36, .02, 0), (.24, .20, .26), wood(0x3F6B50, 0x274634), .02); c.box((.36, .02, .258), (.13, .018, .006), INK, .002); c.text('IDEAS', (.36, -.081, .14), .042, CREAM, .007)   # new: a box for ideas

# ---------------------------------------------------------------- the pigeonholes and what is over them
PX, PY, PZ1 = 2.3, IY1 - .42, 2.3; NC, NR, CW, Z0 = 10, 5, .46, .92; RH = (PZ1 - .08 - Z0) / NR
@piece('pigeonholes', 4.9, 7600, (0, 0, FL, 0), vox=.0026, hide=lambda x, y, z, n: y > IY1 - .008)
def _(c):
    c.box((0, IY1 - .03, 0), (4.6, .04, PZ1), dark(0), .005); c.box((0, IY1 - .21, 0), (4.6, .40, .86), dark(2), .015); c.box((0, IY1 - .23, .84), (4.70, .46, .055), oak(0), .02); c.box((0, IY1 - .23, PZ1 - .06), (4.76, .48, .11), oak(0), .035)
    for i in range(6):
        for z in (.05, .46): x = -PX + (i + .5) * 4.6 / 6; c.box((x, PY + .005, z), (.70, .045, .365), oak(0), .022); c.box((x, PY - .03, z + .15), (.17, .04, .035), brass, .014)
    for i in range(NC + 1): c.box((-PX + .02 + i * (4.56 / NC), IY1 - .21, .88), (.036, .41, PZ1 - .92), oak(2), .012)
    for j in range(1, NR): c.box((0, IY1 - .21, Z0 + j * RH - .015), (4.56, .40, .030), oak(0), .011)
def files(c, k):
    rng = np.random.default_rng(k); z = 0
    for i in range((2, 4, 6, 3)[k % 4]):
        h = rng.uniform(.020, .038)
        with c.at((rng.uniform(-.015, .015), rng.uniform(-.02, .02), z), az=rng.uniform(-5, 5)): c.box((0, 0, 0), (rng.uniform(.27, .35), .28, h), (PAPER, PARCH, 0xD8B070, 0xB8C8C0, 0xD89A88)[int(rng.integers(5))], .005)
        z += h
    if k == 3: c.box((0, -.145, 0), (.035, .012, z), RED, .003)
def rolls(c): [c.rod((x, -.13, z), (x, .12, z), .036, PAPER if i % 2 else PARCH) for i, (x, z) in enumerate(((-.10, .036), (-.02, .036), (.06, .036), (-.06, .10), (.02, .10)))]; c.torus((.02, -.06, .10), .038, .007, RED, axis=1)
CELL = {k: [] for k in range(5)}; rng = np.random.default_rng(11)
for i in range(NC):
    for j in range(NR):
        if rng.random() < .86: CELL[int(rng.integers(5))].append((-PX + .02 + (i + .5) * 4.56 / NC, IY1 - .23, FL + Z0 + j * RH + .015, 0))
for k, p in CELL.items(): piece('files%d' % k, 1, 260, *p, hide=lambda x, y, z, n: (y > .10) | (z < .003))((lambda c, k=k: files(c, k)) if k < 4 else rolls)
@piece('seal', 1.6, 2600, (0, IY1 - .02, FL + 2.72, 0))
def _(c):   # the town's seal, a gilt maple leaf
    c.P(lambda x, y, z: soft([np.hypot(x, z) - .33, np.abs(y + .03) - .02], .015), wood(0x2F5E46, 0x1E3E2E, 5, .5), (-.36, .36, -.08, .01, -.36, .36), .004); c.torus((0, -.055, 0), .335, .032, gold, axis=1); c.torus((0, -.062, 0), .265, .010, gold, axis=1); [c.ball((.30 * math.cos(k * tau / 20), -.062, .30 * math.sin(k * tau / 20)), .010, gold, .003) for k in range(20)]
    c.slab(LEAF.tolist(), .030, gold, (0, -.065, -.005), .010, .004)
@piece('name', 4.2, 2600, (0, IY1 - .02, FL + 3.22, 0), vox=.0026)
def _(c): c.box((0, -.03, -.22), (4.0, .06, .44), dark(0), .03); c.box((0, -.05, -.18), (3.88, .05, .36), oak(0), .02); c.text('MAPLEWOOD FALLS', (0, -.077, 0), .245, GOLD, .020, 'slab')

# ---------------------------------------------------------------- flags, clock, notice board, portraits
for g, col, col2, mk in ((-1, 0x34704A, 0x224C32, GOLD), (1, 0x35588E, 0x223A60, CREAM)):   # a gold leaf on green, a white pine on blue
    @piece('flag%d' % (g > 0), 3.1, 2400, (g * 3.3, 9.6, FL, 0))
    def _(c, g=g, col=col, col2=col2, mk=mk):
        c.lathe([(0, 0), (.23, 0), (.23, .04), (.14, .09), (.06, .18), (.045, .30), (0, .30)], brass, r=.01); c.rod((0, 0, .2), (0, 0, 2.86), .024, dark(2)); c.ball((0, 0, 2.92), .055, gold); c.rod((0, 0, 2.95), (0, 0, 3.08), .026, gold, .006)
        u = lambda x: -g * x; f = lambda x: .055 * np.sin(u(x) * 15); cloth = wood(col, col2, 4, .5); lo = lambda x: 1.66 + .22 * u(x) / .72
        def dye(x, y, z): q = cloth(x, y, z); q = np.where((z < lo(x) + .055)[:, None], rgb(GOLD), q); return np.where((poly2((x + g * .36) * 1.15, z - 2.32, LEAF if g < 0 else PINE) < 0)[:, None], rgb(mk), q)
        c.P(lambda x, y, z: smax(np.abs(y - f(x)) * .75 - .016, np.maximum(np.maximum(-u(x) - .01, u(x) - .74), np.maximum(lo(x) - z, z - 2.80 + .10 * u(x))), .015), dye, (-.76, .76, -.08, .08, 1.62, 2.82), .004); c.line([(0, -.03, 2.75), (g * .07, -.05, 2.3), (g * .06, -.05, 2.05)], .012, gold); c.lathe([(0, 0), (.026, 0), (.014, .09), (0, .09)], gold, (g * .06, -.05, 1.96), .003)
@piece('clock', 2.6, 3800, (IX - .02, 5.525, FL, -90))
def _(c):   # the grandfather clock
    c.box((0, -.18, 0), (.60, .36, .50), dark(2), .03); c.box((0, -.18, .46), (.54, .33, .06), dark(0), .02); c.box((0, -.17, .50), (.44, .30, 1.06), dark(2), .02); c.box((0, -.19, 1.52), (.58, .36, .62), dark(2), .03); c.slab([(-.32, 0), (.32, 0), (.30, .08), (.12, .13), (0, .24), (-.12, .13), (-.30, .08)], .38, dark(0), (0, -.19, 2.12), .02); c.ball((0, -.19, 2.42), .045, gold)
    c.box((0, -.365, .13), (.42, .03, .27), oak(0), .02); c.box((0, -.318, .62), (.25, .02, .82), 0x2E1E16, .01)
    for g in (-1, 1): c.box((g * .145, -.33, .58), (.045, .035, .90), oak(2), .012); c.rod((g * .245, -.35, 1.60), (g * .245, -.35, 2.08), .028, oak(2))
    for z in (.58, 1.44): c.box((0, -.33, z), (.33, .035, .045), oak(0), .012)
    c.rod((0, -.335, 1.42), (0, -.335, .84), .009, brass); c.ball((0, -.340, .82), (.085, .020, .085), brass)
    with c.at((0, -.365, 1.83)): clock(c, .20, BRASS, at=(4, 20))
@piece('notice', 1.9, 3800, (-IX + .03, 5.525, FL + 1.78, 90, .76))
def _(c):
    c.box((0, -.03, -.50), (1.46, .04, 1.0), wood(0xC29A62, 0x94703E, 26, .6), .01); [c.box((0, -.04, z), (1.50, .07, .075), oak(0), .025) for z in (-.525, .445)]; [c.box((g * .715, -.04, -.50), (.075, .07, 1.0), oak(2), .025) for g in (-1, 1)]; c.box((0, -.05, .515), (.62, .06, .16), dark(0), .03); c.text('NOTICES', (0, -.080, .595), .080, GOLD, .010, 'slab')
    for i, (x, z, w, h, q) in enumerate(((-.50, .20, .27, .32, PAPER), (-.17, .24, .23, .24, 0xF6E48E), (.16, .20, .32, .21, 0xC4DCEC), (.50, .16, .22, .30, PAPER), (-.52, -.22, .24, .22, 0xF2BEB8), (-.20, -.18, .26, .32, PAPER), (.15, -.21, .27, .28, PARCH), (.49, -.24, .24, .22, 0xC8E0B8))):
        with c.at((x, -.055, z), ay=(-4, 3, -2, 5, 3, -3, 4, -5)[i]):
            c.box((0, 0, -h / 2), (w, .010, h), q, .003); c.ball((0, -.012, h / 2 - .025), .014, (RED, 0x2E5C8A, GOLD, 0x3F7A4E)[i % 4]); [c.box(((-.01 if k % 2 else 0), -.006, h / 2 - .075 - .040 * k), (w * (.74 if k % 3 else .5), .005, .010), (0x4A5470, 0x7A4A40)[i % 2], .001) for k in range(int(h / .042) - 2)]
FACES = ((0x3A3A48, 0xE8B890, 0xA8A8A4, 0x3F5A4A), (0x5A3428, 0xC88E68, 0x33201A, 0x4A5A74), (0x2E4460, 0xF2CCAC, 0xBC6A38, 0x6A5236), (0x5A4A3A, 0xDCA884, 0xECE8DC, 0x5A3E4E))
for k, (g, y) in enumerate(((-1, 3.175), (-1, 7.875), (1, 3.175), (1, 7.875))):
    @piece('mayor%d' % k, 1.5, 2600, (g * (IX - .035), y, FL + 2.02, -90 * g))
    def _(c, k=k):
        coat, skin, hair, bg = FACES[k]; c.box((0, -.02, -.50), (.70, .03, 1.0), lambda x, y, z: mix(mix(paint(len(x), bg), 0xC9BE98, .55 * np.exp(-(x ** 2 + (z - .06) ** 2) / .06)), 0x1E1A18, .3 * ss(np.hypot(x, z), .3, .6)), .005)
        for z in (-.52, .44): c.box((0, -.04, z), (.84, .085, .09), gold, .035); c.box((0, -.03, z + (.055 if z < 0 else -.012)), (.70, .06, .04), dark(0), .012)
        for s in (-1, 1): c.box((s * .375, -.04, -.52), (.09, .085, 1.05), gold, .035); [c.ball((s * .375, -.075, z), (.060, .028, .060), gold, .012) for z in (-.475, .485)]
        c.P(lambda x, y, z: smax(ell(x, y, z, (0, -.045, -.38), (.27, .055, .24)), -.46 - z, .01), wood(coat, 0x1E1A1E, 10, .4), (-.28, .28, -.11, .01, -.47, -.13), .02); c.slab([(-.07, -.12), (.07, -.12), (0, -.33)], .03, CREAM, (0, -.092, 0), .008); c.rod((0, -.06, -.16), (0, -.06, -.05), .055, skin); c.ball((0, -.07, .06), (.112, .062, .140), skin, .012); c.ball((0, -.135, .045), (.022, .020, .030), skin, .010); [c.ball((s * .040, -.128, .085), .012, 0x1E1614, .002) for s in (-1, 1)]; [c.ball((s * .112, -.065, .055), (.020, .02, .032), skin, .006) for s in (-1, 1)]
        if k == 0: c.ball((0, -.05, .165), (.120, .055, .058), hair, .012); [c.ball((s * .10, -.065, .0), (.030, .035, .075), hair, .012) for s in (-1, 1)]; [c.rod((s * .012, -.140, .018), (s * .075, -.120, -.002), .017, hair, .007) for s in (-1, 1)]; c.torus((.042, -.135, .085), .028, .005, GOLD, axis=1)
        elif k == 1: c.ball((0, -.05, .175), (.128, .060, .062), hair, .012); c.ball((0, -.05, .255), (.060, .045, .055), hair, .010); [c.torus((s * .042, -.134, .085), .028, .005, INK, axis=1) for s in (-1, 1)]; c.box((0, -.128, .0), (.05, .012, .010), 0xA04A40, .004); [c.ball((s * .118, -.075, .0), .014, GOLD) for s in (-1, 1)]
        elif k == 2: c.ball((0, -.05, .165), (.125, .060, .060), hair, .012); c.ball((0, -.095, -.055), (.100, .055, .095), hair, .015); c.box((0, -.148, .000), (.045, .012, .010), 0x8E3A30, .004)
        else: c.ball((0, -.045, .13), (.150, .055, .105), hair, .015); c.ball((0, -.09, .06), (.105, .055, .120), skin, .010); [c.ball((s * .040, -.140, .085), .012, 0x1E1614, .002) for s in (-1, 1)]; c.ball((0, -.145, .045), (.020, .02, .026), skin, .008); c.box((0, -.138, .000), (.05, .012, .010), 0xA04A40, .004); [c.ball((x, -.115, -.17 + .02 * abs(x) * 10), .014, CREAM) for x in (-.06, -.03, 0, .03, .06)]
        c.box((0, -.088, -.515), (.26, .012, .055), brass, .006)

# ---------------------------------------------------------------- round the room
@piece('radiator', 1.6, 2400, *[(g * (IX - .12), y, FL, -90 * g) for g in (-1, 1) for y in (2.0, 6.7)])
def _(c):
    m = wood(0xDCD4C2, 0xA89E8A, 7, .4)
    for k in range(11): c.P(lambda x, y, z, k=k: soft([np.abs(x + .45 - .09 * k) - .012, np.abs(y) - .045, np.abs(z - .36) - .22], .026), m, (-.50 + .09 * k, -.40 + .09 * k, -.08, .08, .10, .62), .008)
    [c.rod((-.47, 0, z), (.47, 0, z), .028, m) for z in (.18, .54)]; [c.box((x, 0, 0), (.06, .12, .13), m, .02) for x in (-.45, .45)]; c.cyl((.54, 0, .16), .025, .05, m, .008); c.torus((.54, 0, .235), .032, .010, RED2)
@piece('bench', 2, 2600, *[(g * 1.90, IY0 + .34, FL, 180) for g in (-1, 1)])
def _(c):
    c.box((0, -.02, .42), (1.5, .44, .055), oak(0), .022); c.box((0, -.02, .465), (1.38, .38, .05), wood(0x3F6B50, 0x274634), .024); c.box((0, .19, .54), (1.44, .045, .50), oak(0), .016); c.box((0, .19, 1.01), (1.54, .08, .075), oak(0), .03); [c.box((x, .165, .60), (.40, .035, .34), oak(2), .018) for x in (-.46, 0, .46)]
    for g in (-1, 1): c.box((g * .74, .02, 0), (.065, .44, .70), oak(2), .02); c.box((g * .74, 0, .68), (.10, .50, .055), oak(1), .025)
    c.box((0, -.17, .30), (1.42, .035, .11), oak(0), .012)
@piece('hat', 1, 900, (2.30, IY0 + .36, FL + .515, 200))
def _(c): c.lathe([(0, 0), (.17, 0), (.17, .012), (.10, .02), (.095, .10), (.06, .115), (0, .10)], wood(0x6A5A4A, 0x4A3E32, 12, .5), r=.006); c.torus((0, 0, .032), .101, .013, RED); c.ball((-.28, .02, .03), (.060, .09, .026), 0x3F6E9A, .014); c.ball((-.24, -.05, .03), (.020, .045, .020), 0x3F6E9A, .01)   # new: left on the bench
@piece('charter', 1.8, 3200, (-2.3, 4.7, FL, 90))
def _(c):
    c.box((0, 0, .84), (.94, .64, .055), dark(0), .02); c.box((0, 0, .72), (.82, .52, .13), dark(0), .012); c.box((0, 0, .885), (.80, .50, .018), wood(0x7A2632, 0x521820, 14, .5), .006)
    for x in (-.38, .38):
        for y in (-.23, .23): c.lathe([(0, 0), (.026, 0), (.020, .05), (.036, .18), (.024, .34), (.038, .56), (.030, .74), (0, .74)], dark(2), (x, y, 0), .006); c.box((x * 1.04, y * 1.06, .89), (.026, .026, .24), brass, .008)
    for y in (-.246, .246): c.box((0, y, 1.115), (.82, .026, .026), brass, .008)
    for x in (-.397, .397): c.box((x, 0, 1.115), (.026, .50, .026), brass, .008)
    c.box((0, .01, .90), (.52, .38, .010), lambda x, y, z: mix(paint(len(x), PARCH), 0xB88E50, .6 * ss(np.maximum(np.abs(x) / .26, np.abs(y - .01) / .19), .75, 1)), .004); [c.rod((x, -.18, .915), (x, .20, .915), .018, PARCH) for x in (-.262, .262)]; c.text('CHARTER', (0, .135, .911), .050, 0x5A2A22, .003, 'slab', up=True); [c.box((0, .075 - .030 * k, .909), (.38 - .10 * (k == 6), .007, .003), 0x4A3A2E, .001) for k in range(7)]; c.cyl((.17, -.135, .908), .034, .012, 0xB02E26, .004); [c.box((.17 + g * .015, -.18, .908), (.018, .07, .004), 0x2E5C8A, .001) for g in (-1, 1)]
@piece('lectern', 1.6, 2200, (2.1, 2.9, FL, -90))
def _(c):
    c.lathe([(0, 0), (.27, 0), (.27, .035), (.10, .09), (.055, .16), (.075, .50), (.050, .80), (.09, 1.00), (0, 1.0)], dark(2), r=.01)
    with c.at((0, -.03, 1.03), ax=20):
        c.box((0, 0, 0), (.54, .42, .04), dark(0), .016); c.box((0, -.20, .03), (.52, .03, .04), dark(0), .01); c.box((0, .01, .035), (.44, .33, .012), 0x6E2E26, .004); [c.box((g * .10, .01, .040), (.195, .30, .032), PAPER, .012) for g in (-1, 1)]; [c.box((g * .10, .11 - .038 * k, .0725), (.14 if k % 2 else .10, .007, .002), 0x4A5470, .001) for g in (-1, 1) for k in range(6)]; c.line([(.05, -.03, .08), (.14, .03, .12), (.24, .06, .19)], .008, PAPER, .018, n=5)
@piece('potfir', 1.6, 2800, *[(g * 6.12, .87, FL, 50 * g) for g in (-1, 1)])
def _(c):
    pot(c, 0xB0643E, 0x7E4428, .19, .46); c.lathe([(0, .40), (.27, .48), (0, 1.28)], GREEN2, r=.01); rng = np.random.default_rng(5)
    for i in range(300): f = rng.uniform(0, 1) ** 1.3; a = rng.uniform(0, tau); q = .29 * (1 - f) + .012; z = .50 + .82 * f; c.rod((q * .7 * math.cos(a), q * .7 * math.sin(a), z + .02), ((q + .06) * math.cos(a), (q + .06) * math.sin(a), z - .035), .022, (GREEN, GREEN2, GREEN3)[i % 3], .008, k=.006)
TREE = (-5.5, 9.6, FL, 0)
@piece('tree', 3.2, 9000, TREE, vox=.0026)
def _(c):
    c.lathe([(0, 0), (.30, 0), (.36, .30), (.38, .30), (.38, .36), (.32, .36), (.30, .28), (0, .28)], wood(RED, RED2, 7, .5), r=.01); c.torus((0, 0, .17), .345, .018, gold); c.ball((0, 0, .29), (.30, .30, .05), SOIL); c.rod((0, 0, .2), (0, 0, .7), .065, 0x5E3A22); rng = np.random.default_rng(7)
    for r, h, z in ((.90, .95, .48), (.74, .85, .95), (.57, .78, 1.40), (.40, .70, 1.85), (.23, .55, 2.28)):
        c.lathe([(0, 0), (r * .82, .04), (0, h)], GREEN2, (0, 0, z), .02); n = int(260 * r)
        for i in range(n): f = rng.uniform(0, .85) ** 1.5; a = rng.uniform(0, tau); q = r * .84 * (1 - f); Z = z + .05 + h * f; c.rod((q * .75 * math.cos(a), q * .75 * math.sin(a), Z + .04), ((q + .12) * math.cos(a), (q + .12) * math.sin(a), Z - .05), .034, (GREEN, GREEN2, GREEN3)[i % 3], .010, k=.008)
        for i in range(int(4 + 9 * r)): a = i * tau / int(4 + 9 * r) + z * 3; f = .12 + .25 * (i % 2); q = r * .84 * (1 - f) + .11; c.ball((q * math.cos(a), q * math.sin(a), z + h * f - .02), .046, (0xC8342E, GOLD, 0x35588E, CREAM)[i % 4], .004)
    c.P(lambda x, y, z: smax(np.hypot(x, z - 2.96) - .13 * (.52 + .48 * np.cos(5 * np.arctan2(x, z - 2.96))) - .01, np.abs(y) - .025, .02), gold, (-.16, .16, -.05, .05, 2.80, 3.12), .006)
@glows('HallFairy', 0xFFD070, 3.0, 3.2, 900, TREE)
def _(c):
    for i in range(46): f = i / 46; a = i * 2.1; r = (.90 - .72 * f) * .90; c.ball((r * math.cos(a), r * math.sin(a), .56 + 2.10 * f), .021, 0)
for k, (x, y, s, q, q2) in enumerate(((-6.05, 9.05, .32, RED, GOLD), (-5.05, 8.98, .26, 0x34704A, CREAM), (-5.62, 8.72, .21, 0x35588E, 0xE8E0C8), (-4.82, 9.42, .19, GOLD, RED))):
    @piece('gift%d' % k, 1, 700, (x, y, FL, 15 * k - 12))
    def _(c, s=s, q=q, q2=q2): h = s * .8; c.box((0, 0, 0), (s, s, h), wood(q, mixhex(q, .75), 12, .3), .014); c.box((0, 0, 0), (s + .008, .045, h + .006), q2, .004); c.box((0, 0, 0), (.045, s + .008, h + .006), q2, .004); [c.ball((g * .042, 0, h + .022), (.045, .020, .024), q2, .006) for g in (-1, 1)]; c.ball((0, 0, h + .018), .018, q2)
@piece('stand', 1.4, 2000, (2.92, IY0 + .36, FL, 0))
def _(c):   # new: umbrellas in a brass pot by the door
    c.lathe([(0, 0), (.125, 0), (.135, .50), (.115, .50), (.108, .03), (0, .03)], brass, r=.008); [c.torus((0, 0, z), .136, .012, brass) for z in (.06, .44)]
    for x, y, tx, ty, q in ((-.04, .02, -.09, .03, 0x35588E), (.05, .03, .11, .02, RED), (0, -.05, .02, -.10, 0xE0B040)): c.rod((x, y, .05), (tx, ty, .72), .020, q, .046); c.rod((tx, ty, .70), (tx * 1.15, ty * 1.15, .86), .011, 0x5E3A22); c.line([(tx * 1.15, ty * 1.15, .86), (tx * 1.2, ty * 1.2, .93), (tx * 1.2 + .05, ty * 1.2, .945), (tx * 1.2 + .08, ty * 1.2, .90)], .013, 0x5E3A22)
@piece('lost', 1.4, 2600, (-4.45, 10.36, FL, 0))
def _(c):   # new: the lost and found
    crate(c, .74, .44, .40); c.box((0, -.235, .13), (.50, .014, .16), CREAM, .008); c.text('LOST & FOUND', (0, -.243, .21), .048, RED2, .006); rng = np.random.default_rng(2)
    for x, y, q in ((-.22, .02, 0xC0392B), (.02, .08, 0x3F6E9A), (.22, -.02, 0xE0B040), (-.05, -.10, 0x4E8A5E)): c.ball((x, y, .38), (.15, .11, .09), wood(q, mixhex(q, .7), 16, .5), .02)
    c.line([(.20, -.12, .42), (.26, -.25, .40), (.27, -.27, .22)], .034, stripes(0xC0392B, CREAM, .07, 2), n=5); c.ball((-.24, -.16, .45), (.045, .065, .025), 0x6A4A8E, .016)
@piece('model', 2, 5200, (4.55, 4.35, FL, -90))
def _(c):   # new: the town hall in small, under its own snow, on a table
    c.box((0, 0, .76), (1.0, .72, .05), dark(0), .018); [c.box((x, y, 0), (.06, .06, .77), dark(2), .014) for x in (-.43, .43) for y in (-.29, .29)]; c.box((0, 0, .66), (.88, .60, .11), dark(0), .01)
    with c.at((0, 0, .81)):
        c.P(lambda x, y, z: soft([np.abs(x) - .45, np.abs(y) - .31, np.abs(z - .005) - .005], .012) - .012 * noise(x, y, z * 0, 9), snowy, (-.48, .48, -.34, .34, -.01, .05), .004); b = wood(0xA84A38, 0x7E3226, 30, .5); c.box((0, .08, .01), (.46, .26, .24), b, .008); c.box((0, .08, .24), (.50, .30, .025), white, .008)
        c.P(lambda x, y, z: smax(np.maximum(np.abs(x) - .24, np.abs(y - .08) - .15 + (z - .26) * 1.4), .25 - z, .012), snowy, (-.27, .27, -.10, .25, .25, .39), .008); [c.cyl((x, -.115, .02), .013, .20, white, .004) for x in (-.13, -.078, -.026, .026, .078, .13)]; c.box((0, -.09, .01), (.32, .11, .02), white, .004); c.box((0, -.09, .215), (.32, .12, .03), white, .006); c.slab([(-.17, 0), (.17, 0), (0, .075)], .12, white, (0, -.09, .245), .006)
        c.box((0, .08, .33), (.09, .09, .10), white, .006); c.ball((0, .08, .44), (.045, .045, .042), gold); c.rod((0, .08, .47), (0, .08, .53), .006, gold, .002); [c.box((x, -.052, z), (.036, .008, .06), 0xF6D890, .003) for x in (-.19, .19) for z in (.05, .15)]; c.box((0, -.052, .03), (.045, .010, .10), 0x2E4A3E, .003)
        for x, y, h in ((-.36, -.16, .15), (-.33, .12, .19), (.36, -.12, .17), (.37, .16, .13), (.24, -.22, .10)): c.lathe([(0, .02), (h * .33, .03), (h * .16, h * .5), (h * .22, h * .5), (0, h)], GREEN, (x, y, .01), .004); c.ball((x, y, h), (.020, .020, .012), SNOW, .006)
        c.box((0, -.30, .012), (.34, .03, .045), brass, .006)

def glass():
    w, d, z, h = .80, .50, FL + .90, .22; x, y = -2.3, 4.7   # the charter's case, turned
    return [boxes('case', [(x + g * d / 2, y, z, .006, w, h) for g in (-1, 1)] + [(x, y + g * w / 2, z, d, .006, h) for g in (-1, 1)] + [(x, y, z + h, d, w, .006)])]
def solids():
    B = [R.floor(), (0, 8.35, FL, 5.3, .80, 1.1), (0, GY, EZ, 5.2, .06, .95), (0, IY1 - .21, FL, 4.7, .44, 2.3), *[(g * 3.3, 9.6, FL, .44, .44, 1.6) for g in (-1, 1)], (IX - .2, 5.525, FL, .40, .60, 2.3), *[(g * (IX - .12), y, FL, .18, 1.10, .66) for g in (-1, 1) for y in (2.0, 6.7)], *[(g * 1.90, IY0 + .32, FL, 1.56, .50, 1.0) for g in (-1, 1)]]
    B += [(-2.3, 4.7, FL, .64, .94, 1.13), (2.1, 2.9, FL, .50, .56, 1.15), *[(g * 6.12, .87, FL, .56, .56, 1.2) for g in (-1, 1)], (-5.5, 9.6, FL, 1.3, 1.3, 2.9), (-5.55, 8.95, FL, 1.4, .60, .28), (-4.45, 10.36, FL, .76, .46, .46), (4.55, 4.35, FL, .72, 1.0, 1.1), (2.92, IY0 + .36, FL, .28, .28, .8)]
    return boxes('HallInside-colonly', B)
VIEWS = {'in': ((.4, .8, 2.7), (0, 10, 2.5)), 'clerk': ((.7, 6.0, 2.6), (0, 9, 2.4)), 'desk': ((.5, 7.2, 2.7), (.1, 8.4, 1.9)), 'left': ((1.5, 3.2, 2.6), (-6.7, 5.4, 2.3)), 'right': ((-1.5, 3.4, 2.6), (6.7, 5.2, 2.3)), 'tree': ((-2.8, 7.0, 2.6), (-5.6, 9.8, 2.2)), 'door': ((-.8, 7, 2.6), (0, .3, 2.5)), 'ceiling': ((1.6, 2.2, 2.4), (-.4, 6.2, 4.6)), 'charter': ((-1.0, 4.2, 2.7), (-2.4, 4.8, 1.6)), 'model': ((3.2, 4.0, 2.7), (4.7, 4.4, 1.7)), 'mayor': ((-4.6, 2.6, 2.9), (-6.7, 3.3, 2.8)), 'mayor2': ((4.6, 7.4, 2.9), (6.7, 7.9, 2.8))}
if __name__ == '__main__': SHOP.build('clay_townhall_in', glass, solids, views=VIEWS)
