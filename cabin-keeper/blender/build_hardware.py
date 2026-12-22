"""
The hardware store's outside in clay: navy boards, the plank porch under its shed roof, the lumber lean-to, and the goods set out.
The glass and the colliders are build_town.py's, on the same measurements; clay_front.py has the gabled shop it shares with the
record store (cottage), clay_shop.py explains how a shop in clay is built.
    blender -b --factory-startup --python blender/build_hardware.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

NAVY, NAVY2, ORANGE, ORANGE2, PLANK, PLANK2, ASH, ASH2, ZINC, ZINC2 = 0x55738A, 0x3E5870, 0xD9753A, 0xA9501F, 0x9A704A, 0x6E4C30, 0xD2A871, 0xA67C48, 0xB4BBBF, 0x7D868C
DK, PY, W0, H = .2, -1.7, 3.15, CH_          # the deck's top, its front edge, its half width
OUTSIDE = Shop('HardwareOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
cream, plank, ash, zinc = wood(CREAM, 0xD6C8AC, 6, .4), grain(PLANK, PLANK2, 0, 30, .5), grain(ASH, ASH2, 2, 60, .5), wood(ZINC, ZINC2, 14, .5)
def hammer(c):
    with c.at((0, 0, -.03), ay=-35): c.rod((0, 0, -.20), (0, 0, .16), .024, ash, .020); c.box((.0, 0, .13), (.10, .06, .08), ZINC2, .02); c.rod((.04, 0, .17), (.14, 0, .17), .034, ZINC2, .038); c.line([(-.03, 0, .17), (-.11, 0, .18), (-.17, 0, .13)], .026, ZINC2, .012)
cottage(OUTSIDE, 'Hardware', (NAVY, NAVY2, 0x6F8FA0), CREAM, ORANGE, 0x8E4A2A, 'HARDWARE', hammer)

# ---------------------------------------------------------------- the porch
@piece('deck', 4.6, 5200, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (n[:, 2] < -.5) & (z < .1))
def _(c):
    for k in range(9): c.box((0, PY * (k + .5) / 9 - .005, DK - .07), (2 * W0, -PY / 9 - .012, .07), grain(PLANK if k % 2 else 0xA67C54, PLANK2, 0, 26, .5), .018, .003, .006)
    c.box((0, PY - .02, -.50), (2 * W0, .06, DK + .44), cream, .02); c.box((0, PY / 2, -.05), (2 * W0 - .1, -PY - .06, .18), PLANK2, .01)
    for g in (-1, 1): c.box((g * W0, PY / 2, -.30), (.05, -PY, DK + .24), cream, .015)
    c.box((0, PY - .20, -.50), (1.7, .36, .60), plank, .03, .003, .006)
    for x, y, a in ((-2.7, PY + .15, .30), (2.75, PY + .17, .28), (-1.45, PY + .08, .22)): c.ball((x, y, DK + .005), (a, .13, .035), snowy, .03)
@piece('posts', 4.4, 5200, (0, 0, 0, 0), vox=.0026)
def _(c):
    y = PY + .1
    for x in (-W0 + .08, -.95, .95, W0 - .08):
        c.box((x, y, DK), (.13, .13, 2.46), cream, .025); c.box((x, y, DK - .01), (.21, .21, .16), cream, .03); c.box((x, y, DK + 2.33), (.21, .21, .10), cream, .03)
        for g in (-1, 1):
            if abs(x + g * .3) < W0 - .1: c.line([(x + g * .05, y, DK + 2.02), (x + g * .11, y, DK + 2.25), (x + g * .30, y, DK + 2.40)], .032, cream, k=.01)
    c.box((0, y, DK + 2.44), (2 * W0, .15, .16), cream, .03)
    for g in (-1, 1):
        x = g * (W0 - .08); c.box((x, PY / 2 + .05, DK + .865), (.10, -PY - .2, .07), cream, .025); c.box((x, PY / 2 + .05, DK + .09), (.07, -PY - .2, .06), cream, .02)
        for k in range(7): c.rod((x, PY + .3 + k * .2, DK + .12), (x, PY + .3 + k * .2, DK + .88), .024, cream); c.ball((x, PY + .3 + k * .2, DK + .50), .036, cream, .01)
        c.box((x, PY / 2 + .05, DK + .925), (.11, -PY - .3, .045), snowy, .02, .01, .006)
ZW, ZF = H - .18, DK + 2.62; PSL = math.atan2(ZW - ZF, -PY + .25); PL = math.hypot(ZW - ZF, -PY + .25)
@piece('porch_roof', 5.4, 6200, (0, 0, 0, 0), vox=.0026)
def _(c):
    with c.at((0, (PY - .25) / 2, (ZW + ZF) / 2 + .04), ax=math.degrees(PSL)): slope(c, W0 + .15, PL)
    icicles(c, -W0, W0 + .1, PY - .23, ZF + .02, .39, .05, .20, .028, 6)
@piece('valance', 4.6, 4200, (0, PY - .03, 0, 0), vox=.0025)
def _(c):   # orange and cream under the porch's edge, a scallop to a stripe
    n = 15; w = 2 * W0 / n; u = lambda x: ((x + W0) / w % 1) * 2 - 1; z1 = DK + 2.47
    c.P(lambda x, y, z: smax(np.maximum(np.abs(y) - .016 - .014 * (1 - u(x) ** 2), np.abs(x) - W0), np.maximum(z - z1, z1 - .26 * (.62 + .45 * np.sqrt(np.maximum(1 - u(x) ** 2, 0))) - z), .015), lambda x, y, z: mix(paint(len(x), ORANGE), CREAM, np.floor((x + W0) / w) % 2), (-W0, W0, -.05, .05, z1 - .30, z1 + .02), .006)

# ---------------------------------------------------------------- the goods on the porch
def keg(c, r, h, f=None):   # staves and hoops
    q = f or (lambda x, y, z: mix(mix(paint(len(x), 0xA8743F), 0x6E4726, .5 * hash2(np.floor(np.arctan2(y, x) * 14 / tau + 20), 2)), 0x4A2E18, 1 - ss(np.abs(np.sin(np.arctan2(y, x) * 7)), .03, .22)))
    c.lathe([(0, 0), (r * .86, 0), (r, h * .5), (r * .86, h), (r * .78, h), (r * .80, h * .90), (0, h * .90)], q, r=.012)
    for t in (.12, .30, .70, .88): c.torus((0, 0, h * t), r * (.86 + .14 * (1 - (2 * t - 1) ** 2)) + .012, .014, IRON, flat=1.7)
@piece('barrel', 2.2, 2900, (-W0 + .50, -1.15, DK, 0), block=True)
def _(c):   # axe handles, a rake and a broom
    keg(c, .26, .70)
    for i, (a, b, l) in enumerate(((-.08, -.06, 1.0), (.06, .05, 1.12), (0, .10, .95), (.10, -.08, 1.05), (-.10, .07, 1.15), (.03, -.10, .92))): c.rod((a, b, .5), (a * 2.3, b * 2.3, .5 + l * .62), .020, ash, .026)
    c.rod((-.02, .02, .5), (-.05, .06, 1.42), .017, ash); c.box((-.05, .06, 1.40), (.34, .04, .045), ZINC2, .012)
    for k in range(6): c.rod((-.20 + k * .06, .06, 1.42), (-.20 + k * .06, .03, 1.52), .008, ZINC2)
    c.rod((.05, 0, .5), (.16, .02, 1.30), .017, ash); c.box((.165, .02, 1.28), (.20, .06, .05), ORANGE, .015); [c.rod((.08 + k * .028, .02, 1.32), (.06 + k * .036, .02, 1.50), .015, 0xD9B35E, .012) for k in range(7)]
@piece('salt', 2, 1800, (-1.78, -1.22, DK, 0), block=True)
def _(c):   # rock salt, three bags in a heap
    for k, (x, y, z, a) in enumerate(((-.23, 0, 0, 5), (.23, .02, 0, -7), (.0, .01, .13, 4))):
        with c.at((x, y, z), az=a):
            c.P(lambda X, Y, Z: rbox(X, Y, Z, (0, 0, .075), (.21, .15, .075), .065) - .010 * noise(X, Y, Z, 13), lambda X, Y, Z: mix(paint(len(X), 0xD6C39A), ORANGE, ss(.062 - np.abs(X), 0, .008)), (-.24, .24, -.18, .18, -.01, .17), .006)
            [c.box((g * .215, 0, .055), (.05, .22, .04), 0xC2A878, .015) for g in (-1, 1)]
    c.text('SALT', (0, -.150, .205), .060, CREAM, .010); c.ball((.02, .02, .285), (.15, .10, .025), snowy, .02)
@piece('bench', 2, 2100, (1.85, -.84, DK, 0), block=True)
def _(c): bench(c, 1.25, 0x9A6238, 0x6A3E20)
@piece('toolbox', 1.6, 1500, (1.62, -.86, DK + .455, 8))
def _(c):   # new: a red toolbox left open on the bench, spanners sticking out
    r = wood(0xC43C34, 0x8E2620, 12, .5); c.box((0, 0, 0), (.40, .20, .13), r, .015); c.box((0, 0, .10), (.35, .15, .035), 0x2A2422, .006); c.box((0, .145, .11), (.40, .10, .10), r, .015)
    for g in (-1, 1): c.box((g * .12, -.105, .07), (.045, .015, .05), BRASS, .005)
    for x, h, q in ((-.12, .10, ZINC), (-.03, .13, ORANGE), (.05, .09, ZINC), (.12, .12, 0x3E6EA0)): c.rod((x, -.02, .10), (x + .03, -.04, .12 + h), .014, q, .018)
@piece('pails', 1.8, 2100, (2.72, -1.30, DK, 0), block=True)
def _(c):   # new: galvanised pails, one full of kindling
    c.cup((0, 0, 0), .165, .26, zinc, .012, .125); c.cup((0, 0, .045), .17, .26, zinc, .012, .13); c.cup((0, 0, .09), .175, .26, zinc, .014, .135, fill=0x5A3A22, level=.6)
    for z in (.26, .305, .35): c.torus((0, 0, z), .172, .012, zinc)
    rng = np.random.default_rng(2)
    for i in range(11): a = rng.uniform(0, tau); c.rod((.05 * math.cos(a), .05 * math.sin(a), .24), (.15 * math.cos(a), .15 * math.sin(a), .52 + rng.uniform(0, .12)), .020, ash)
    c.line([(-.17, 0, .34), (-.12, -.16, .26), (0, -.20, .235), (.12, -.16, .26), (.17, 0, .34)], .008, IRON)
@piece('coil', 1.4, 1100, (-.95, PY + .02, DK + 1.42, 0), (.95, PY + .02, DK + 1.42, 0))
def _(c):   # new: rope for sale, coiled on the posts
    c.rod((0, .02, .15), (0, -.09, .17), .012, IRON); q = lambda x, y, z: mix(paint(len(x), 0xD2B071), 0x8A6A3A, .6 * ss(np.sin(np.arctan2(z, x) * 30 + y * 130), .1, .9))
    for y, R in ((-.025, .135), (-.055, .150), (-.080, .130)): c.P(lambda x, Y, z, y=y, R=R: np.hypot(np.hypot(x, (z + .01) / 1.25) - R, Y - y) - .021, q, (-.19, .19, -.11, .01, -.25, .23), .003)
    [c.torus((0, -.052, .155 + k * .022), .052, .013, q) for k in (-1, 0, 1)]
@piece('shovels', 2.4, 2700, *[(-W0 - .30, -1.35 + k * .42, 0, 0) for k in range(3)])
def _(c):   # snow shovels leaning on the rail
    with c.at((0, 0, 0), ay=12):
        c.rod((0, 0, .30), (0, 0, 1.22), .019, ash); c.torus((0, 0, 1.28), .058, .018, wood(ORANGE, ORANGE2), axis=0)
        c.P(lambda x, y, z: smax(np.abs(x + .9 * (y * y) - .02) - .014, np.maximum(np.abs(y) - .165, np.abs(z - .20) - .21), .012), wood(0xC43C34, 0x8E2620, 10), (-.06, .06, -.18, .18, -.03, .43), .008); c.box((.0, 0, -.02), (.035, .34, .035), ZINC, .01)
@piece('board', 1.7, 1900, (1.2, -2.42, 0, -6), block=True)
def _(c):
    def art(c): c.box((0, -.012, .33), (.20, .016, .03), 0xE9C46A, .006); c.rod((-.10, -.014, .345), (-.16, -.014, .345), .012, 0xE9C46A); c.box((.11, -.012, .315), (.03, .016, .06), 0xC8CDD0, .006)
    chalkboard(c, [('SHOVELS', .765, .066, CREAM), ('IN STOCK', .665, .054, 0xF2A35C), ('ROPE  SALT', .54, .044, 0xBFD8E6), ('NAILS', .455, .044, CREAM)], art)

# ---------------------------------------------------------------- the lumber lean-to on the east side
SX = CW + .78
@piece('shed', 5, 4600, (0, 0, 0, 0), vox=.0027)
def _(c):
    t = grain(0x7A5638, 0x4E3420, 2, 30, .5)
    for y in (.3, CD / 2, CD - .3): c.box((CW + 1.3, y, -.1), (.14, .14, 2.32), t, .03); c.ball((CW + 1.3, y, .02), (.18, .18, .08), snowy, .05)
    c.box((CW + 1.3, CD / 2, 2.16), (.15, CD - .4, .13), t, .03)
    with c.at((SX, CD / 2, 2.55), ay=18):
        X, Y = .87, CD / 2 + .05
        for k in range(17): c.box((0, -Y + (k + .5) * 2 * Y / 17, -.045), (2 * X, 2 * Y / 17 - .015, .075), grain((0x54423C, 0x62504A, 0x4C3C3A)[k % 3], 0x3A2C28, 0, 30, .5), .02)
        c.P(lambda x, y, z: smax(np.abs(z - .085) - .05 - .02 * noise(x, y, z * 0, 2.4), np.maximum(np.abs(y) - Y - .02, np.maximum(x - X + .16 + .10 * np.sin(y * 2.7) + .05 * np.sin(y * 6), -X + .06 - x)), .06), snowy, (-X, X, -Y - .05, Y + .05, .0, .19), .02)
    icicles_y(c, CW + 1.60, .1, CD, 2.27, .36, 4)
@piece('lumber', 4.4, 3600, (0, 0, 0, 0), vox=.0026)
def _(c):
    rng = np.random.default_rng(5)
    for y in (.9, CD - .9): c.box((CW + .66, y, .0), (1.1, .14, .12), PLANK2, .02)
    for k in range(7):
        for j in range(3):
            q = grain((0xE0BC86, 0xD2A871, 0xC89B62)[(k * 2 + j) % 3], ASH2, 1, 26, .5)
            with c.at((CW + .33 + j * .32, CD / 2 + rng.uniform(-.15, .15), .125 + k * .078), az=rng.uniform(-1, 1)): c.box((0, 0, 0), (.29, CD - 1.2, .066), q, .014, .003, .004)
LOGS = [(CW + .52, .35, 0, 0)]
@piece('logs', 2, 2000, *LOGS, block=True)
def _(c):   # new: firewood by the bundle, at the lean-to's mouth
    rng = np.random.default_rng(8)
    for j, n in enumerate((4, 3, 2)):
        for i in range(n):
            x, z = (i - (n - 1) / 2) * .165, .085 + j * .143; r = .078 + rng.uniform(-.006, .008); c.rod((x, -.20, z), (x, .20, z), r, grain(0x7A5638, 0x4E3420, 1, 40, .6), k=.004); c.P(lambda X, Y, Z, x=x, z=z, r=r: np.maximum(np.hypot(X - x, Z - z) - r * .9, np.abs(Y + .245) - .040), lambda X, Y, Z, x=x, z=z: mix(paint(len(X), 0xE2BE86), 0xB08148, .6 * ss(np.sin(np.hypot(X - x, Z - z) * 230), .2, .9)), (x - r, x + r, -.29, -.20, z - r, z + r), .004)
    for y in (-.10, .12): rope(c, [(-.34, y, .02), (-.35, y, .12), (-.17, y, .39), (0, y, .46), (.17, y, .39), (.35, y, .12), (.34, y, .02)], .012)
    c.ball((0, 0, .46), (.17, .18, .035), snowy, .03)

def solids(): return drift_solids('HardwareDrifts-colonly', CDRIFTS)
VIEWS = {'front': ((.3, -7.6, 2.4), (.3, 0, 2.2)), 'left': ((-6.4, -5.2, 2.8), (-.3, 0, 1.9)), 'right': ((7.4, -5.0, 3.0), (1.0, 1, 1.8)), 'goods': ((-2.0, -3.8, 1.7), (-2.0, -.8, .9)),
    'goods2': ((2.0, -3.7, 1.7), (2.0, -.6, .9)), 'name': ((0, -4.4, 4.0), (0, 0, 3.7)), 'door': ((0, -1.6, 1.6), (0, .2, 1.4)), 'lumber': ((6.2, -1.8, 1.7), (3.6, 1.4, 1.0)), 'back': ((-6, 11, 5), (0, 3, 2))}
if __name__ == '__main__': OUTSIDE.build('clay_hardware', solids=solids, door=CLEAF, views=VIEWS)
