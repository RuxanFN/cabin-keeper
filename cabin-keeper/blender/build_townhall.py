"""
The town hall's outside in clay: soft red brick on limestone blocks, six fluted columns under a pediment, tall windows in white
surrounds, a slate hip roof under snow and the clock cupola with its gilt dome. The colliders and the clear glass are
town_map.py's townhall_bld, on the same measurements; clay_shop.py explains how a building in clay is built.
    blender -b --factory-startup --python blender/build_townhall.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *
from build_post import OUTSIDE as POST

INK = 0x2A2422
WHITE, WHITE2, LIME, LIME2, GOLD, GOLD2, DOOR, DOOR2 = 0xF6F1E6, 0xD8D0C0, 0xE0D7C4, 0xB9AE98, 0xD6A648, 0x9C7028, 0x35604C, 0x21402F
BRICK, SLATE = (0xA44E3C, 0x944232, 0xB25A45, 0x8A3C2E, 0x9E4838), (0x5E6672, 0x525A66, 0x69717D, 0x4A525E)
BMORT, OAK, OAK2 = 0xCDBFA8, 0x8A5A34, 0x5C3820
X2, D, FL = 7.0, 11.0, .9                                   # townhall_bld's: half width, depth, floor
Z1, E0, RZ = FL + 3.9, FL + 6.5, FL + 7.5; CT = RZ + .15    # string course, entablature, eaves, cornice top
PX, PD = 4.6, 2.8; CY = -PD + .5; CXS = (-4.1, -2.46, -.82, .82, 2.46, 4.1)
DW, DH, T = 1.7, 2.9, .3; GZ, GH, UZ, UH = FL + .7, 2.4, Z1 + .5, 1.9
FW, SW, BWX = (-5.6, -3.28, 3.28, 5.6), (2.0, 4.35, 6.7, 9.05), (-4.5, -1.5, 1.5, 4.5)
OUTSIDE = Shop('HallOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
white, lime, gold, green = wood(WHITE, WHITE2, 6, .4), wood(LIME, LIME2, 5, .5), wood(GOLD, GOLD2, 9, .5), grain(DOOR, DOOR2, 2, 26, .5)

# ---------------------------------------------------------------- brick, in bays that repeat
BW, BH = 2.35 / 7, .155
def brick(c, x0, x1, z0, z1, cut=None, y=0, out=.0, n=7):
    """A brick face looking -Y, its mortar at y; cut(x, z): + inside an opening."""
    cut = cut or (lambda x, z: np.full(np.shape(x), -9.0))
    def cell(x, z): r = np.floor((z - FL) / BH); u = x / BW + .5 * (r % 2); return u, r, hash2(np.floor(u) % n, r % 41 + 7)
    lim = lambda x, z: np.maximum(np.maximum(np.maximum(x0 - x, x - x1), np.maximum(z0 - z, z - z1)), cut(x, z))
    def d(x, y_, z): u, r, h = cell(x, z); return np.maximum(soft([np.abs(u % 1 - .5) * BW - BW / 2 + .034, np.abs(y_ - y + .006 + .010 * h) - .014, np.abs((z - FL) / BH - r - .5) * BH - BH / 2 + .030], .021), lim(x, z))
    c.P(lambda x, y_, z: np.maximum(np.abs(y_ - y - .02) - .02, lim(x, z)), BMORT, (x0, x1, y - .01, y + .05, z0, z1), .004)
    c.P(d, of(lambda x, y_, z: (lambda q: mix(pick(BRICK, q[2]), 0x6E2E24, .3 * ss(noise(x, y_, z, 14), 0, 1)))(cell(x, z)), 'stone'), (x0, x1, y - .06, y + .05, z0, z1), .004)
hole = lambda a, b, z0, z1: (lambda x, z: np.minimum(np.minimum(x - a, b - x), np.minimum(z - z0, z1 - z)))
fan = lambda f, r, h, z0: (lambda x, z: np.maximum(f(x, z), np.where(z > z0 - .03, r - np.hypot(x, (z - z0) * r / h), -9.0)))   # and the half round over it
BAYS = [(u, 0, 0, 0) for u in FW] + [(g * X2, u, 0, g * 90) for g in (-1, 1) for u in SW] + [(u, D, 0, 180) for u in BWX]
@piece('bay', 5, 3000, *BAYS, vox=.0026, hide=lambda x, y, z, n: y > .035)
def _(c): brick(c, -1.18, 1.18, FL, E0 + .1, fan(hole(-.5, .5, GZ, GZ + GH), .52, .52, GZ + GH))
@piece('middle', 5, 4200, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: y > .035)
def _(c): brick(c, -2.12, 2.12, FL, E0 + .1, fan(hole(-DW / 2, DW / 2, FL - .1, FL + DH + .1), .87, .82, FL + DH + .07))
PIL = [(g * X2, y, 0, g * 90) for g in (-1, 1) for y in (3.175, 7.875)] + [(x, D, 0, 180) for x in (-6.0, -3.0, 0, 3.0, 6.0)]
@piece('pilaster', 5, 1700, *PIL, hide=lambda x, y, z, n: y > -.005)
def _(c):
    brick(c, -.335, .335, FL + .3, E0 - .2, y=-.09)
    for g in (-1, 1): c.box((g * .325, -.05, FL + .3), (.03, .11, E0 - FL - .5), BRICK[1], .008)
    c.box((0, -.07, FL - .02), (.78, .17, .34), white, .03); c.box((0, -.07, E0 - .24), (.78, .17, .10), white, .03); c.box((0, -.08, E0 - .15), (.86, .20, .18), white, .035)
@piece('corner', 5, 2600, (-X2, 0, 0, 0), (X2, 0, 0, 90), (X2, D, 0, 180), (-X2, D, 0, -90), hide=lambda x, y, z, n: (x > .02) & (y > .02))
def _(c):   # two brick faces round each corner of the hall
    brick(c, -.09, .72, FL + .3, E0 - .2, y=-.09)
    with c.at((0, 0, 0), az=-90): brick(c, -.72, .09, FL + .3, E0 - .2, y=-.09)
    c.box((.70, -.05, FL + .3), (.03, .11, E0 - FL - .5), BRICK[1], .008); c.box((-.05, .70, FL + .3), (.11, .03, E0 - FL - .5), BRICK[1], .008)
    for z, h, m in ((FL - .02, .34, .15), (E0 - .24, .10, .15), (E0 - .15, .18, .19)): c.box((.36 - m / 2, .36 - m / 2, z), (.78 + m, .78 + m, h), white, .035)

# ---------------------------------------------------------------- limestone below, the white entablature above
W0 = Walls(X2, D, [(-DW / 2 - .3, DW / 2 + .3, FL - .02, 9)])
@piece('base', 8, 5200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (W0.off(x, y) < .03) | (y < .05) & (np.abs(x) < PX))
def _(c):   # rough blocks in three courses, a white water table over them
    def cell(x, y, z): r = np.floor((z + .3) / .4); u = W0.run(x, y) / .92 + .5 * (r % 2) + .13; return u, r, hash2(np.floor(u), r + 3 + np.sign(x - y))
    def d(x, y, z): u, r, h = cell(x, y, z); return np.maximum(soft([np.abs(u % 1 - .5) * .92 - .405, np.abs(W0.off(x, y) - .05) - .030 - .02 * h, np.abs((z + .3) % .4 - .2) - .135], .045) - .008 * noise(x, y, z, 7), z - FL + .02)
    c.P(lambda x, y, z: np.maximum(np.abs(W0.off(x, y) - .02) - .045, z - FL + .02), LIME2, W0.box(-.3, FL, .12), .004)
    c.P(d, lambda x, y, z: mix(pick((LIME, 0xD3C8B2, 0xE8E0CF, 0xCBBFA8), cell(x, y, z)[2]), LIME2, .4 * ss(noise(x, y, z, 9), 0, 1)), W0.box(-.3, FL, .15), .006)
    ring(c, .13, FL - .02, FL + .12, cut=True)
def ring(c, out, z0, z1, r=.022, cut=False):   # a moulding right round the hall, `out` metres proud of the wall
    c.P(lambda x, y, z: np.maximum(soft([np.abs(W0.off(x, y) - out / 2 + .05) - out / 2 - .05 + r, np.abs(z - (z0 + z1) / 2) - (z1 - z0) / 2 + r], r), W0.cut(x, y, z) if cut else -9), white, W0.box(z0 - .01, z1 + .01, out + .03), .006)
@piece('string', 8, 1500, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: W0.off(x, y) < -.03)
def _(c): ring(c, .16, Z1 - .11, Z1 + .07); ring(c, .20, Z1 + .05, Z1 + .12)
@piece('entablature', 8, 9000, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (W0.off(x, y) < -.03) | (y < .02) & (np.abs(x) < PX - .1))
def _(c):
    ring(c, .12, E0 - .02, E0 + .17); ring(c, .17, E0 + .16, E0 + .36); ring(c, .22, E0 + .34, E0 + .42); ring(c, .09, E0 + .40, E0 + .84); ring(c, .20, E0 + .74, E0 + .80)
    ring(c, .46, RZ - .10, RZ + .06); ring(c, .54, RZ + .04, RZ + .16)
    c.P(lambda x, y, z: soft([np.abs(W0.run(x, y) % .30 - .15) - .052, np.abs(W0.off(x, y) - .23) - .10, np.abs(z - RZ + .15) - .05], .018), white, W0.box(RZ - .24, RZ - .06, .38), .004)   # dentils

# ---------------------------------------------------------------- windows
def bars(c, w, h, y=.0, rows=4, t=.05):
    c.box((0, y, 0), (.065, t, h), WHITE, .018); [c.box((0, y, h * k / rows - (.03 if k == rows / 2 else .02)), (w, t, .06 if k == rows / 2 else .04), WHITE, .014) for k in range(1, rows)]
@piece('win_low', 3.4, 3000, *[(p[0], p[1], GZ, p[3]) for p in BAYS], vox=.0026)
def _(c):   # its glass is the shell's; a round head of voussoirs and a keystone over it
    w, h = 1.0, GH
    for g in (-1, 1): c.box((g * (w / 2 + .08), -.045, -.02), (.18, .15, h + .02), white, .03); c.box((g * (w / 2 - .02), T / 2, 0), (.05, T + .02, h), white, .015)
    for z in (0, h - .05): c.box((0, T / 2, z), (w, T + .02, .05), white, .015)
    bars(c, w, h, .02)
    R = .59; F = np.asarray([(-.5, 0), (.5, 0)] + [(.5 * math.cos(a), .5 * math.sin(a)) for a in np.linspace(.12, pi - .12, 11)])
    c.box((0, -.045, h - .02), (w + .36, .15, .10), white, .025); c.slab([(x, z + h + .06) for x, z in F], .03, 0x8FA6BC, (0, -.02, 0), .006)
    for k in range(9):
        a = pi * (k + .5) / 9; q = k == 4
        with c.at((R * math.cos(a), -.05, h + .07 + R * math.sin(a)), ay=90 - math.degrees(a)): c.box((0, 0, -.10), (.205, .16 + .06 * q, .22 + .14 * q), wood(WHITE, WHITE2, 5, .25 + .25 * (k % 2)), .03)
    for a in (45, 90, 135): c.rod((0, -.045, h + .08), (.48 * math.cos(math.radians(a)), -.045, h + .08 + .48 * math.sin(math.radians(a))), .020, WHITE)
    c.ball((0, -.045, h + .08), (.11, .035, .11), WHITE, .01)
    c.box((0, -.10, -.13), (w + .42, .28, .12), white, .035); snowcap(c, -w / 2 - .15, w / 2 + .15, -.22, -.03, -.02, .07, .03, .012, 7)
UPS = [(u, 0, UZ, 0) for u in (-5.6, -3.28, -1.64, 0, 1.64, 3.28, 5.6)] + [(p[0], p[1], UZ, p[3]) for p in BAYS[4:]]
@piece('win_up', 3, 2300, *UPS, vox=.0026)
def _(c):
    w, h = 1.0, UH
    for g in (-1, 1): c.box((g * (w / 2 + .07), -.05, -.02), (.16, .16, h + .02), white, .03)
    bars(c, w, h, -.05, 4, .06); c.box((0, -.055, h - .02), (w + .42, .18, .23), white, .035); c.box((0, -.08, h + .20), (w + .50, .25, .06), white, .022)
    c.slab([(-.10, h - .06), (.10, h - .06), (.15, h + .27), (-.15, h + .27)], .24, white, (0, -.09, 0), .025)
    c.box((0, -.10, -.12), (w + .36, .27, .11), white, .03)
    for x0, x1, z in ((-.62, .62, -.02), (-.70, -.16, h + .25), (.16, .70, h + .25)): snowcap(c, x0, x1, -.20, -.03, z, .06, .028, .010, 8)
LIT = np.random.default_rng(4).random(40) < .72
@glows('HallPaneLit', 0xFFCF8C, 1.0, 3, 14, *[p for p, l in zip(UPS, LIT) if l], *[(p[0], p[1], GZ, 180, 1.26) for p in BAYS[-4:]])
def _(c): c.box((0, -.035, .0), (1.0, .04, UH), 0, .004)
@piece('pane_dark', 3, 14, *[p for p, l in zip(UPS, LIT) if not l])
def _(c): c.box((0, -.035, .0), (1.0, .04, UH), lambda x, y, z: mix(paint(len(x), 0x3E5068), 0x8FA6BC, .7 * ss(np.sin((x + z) * 4), .4, .9)), .004)

# ---------------------------------------------------------------- the door
@piece('doorcase', 4, 4200, (0, 0, FL, 0), vox=.0026)
def _(c):
    for g in (-1, 1): c.box((g * (DW / 2 + .20), -.08, 0), (.32, .22, DH + .90), white, .04); c.box((g * (DW / 2 + .20), -.10, 0), (.40, .28, .28), white, .035); c.box((g * (DW / 2 + .20), -.10, DH + .74), (.40, .28, .16), white, .035); c.box((g * (DW / 2 - .01), T / 2, 0), (.05, T + .02, DH), white, .015); c.box((g * (DW / 2 + .20), -.20, .42), (.17, .03, DH - .1), white, .02)
    c.box((0, -.10, DH + .88), (DW + .92, .26, .24), white, .04); c.box((0, -.15, DH + 1.10), (DW + 1.14, .38, .09), white, .03); c.box((0, .02, DH - .02), (DW, .26, .10), white, .025); snowcap(c, -1.3, 1.3, -.32, -.02, DH + 1.17, .09, .04, .015, 5)
    F = [(.86 * math.cos(a), .80 * math.sin(a) + DH + .07) for a in np.linspace(0, pi, 25)]; c.line([(x, -.07, z) for x, z in F], .055, white, n=2); c.slab([(-.95, DH + .05), (-.95, DH + .92), (.95, DH + .92), (.95, DH + .05)], .03, white, (0, .01, 0), .008)
    for a in range(30, 180, 30): c.rod((0, -.075, DH + .08), (.80 * math.cos(math.radians(a)), -.075, DH + .08 + .76 * math.sin(math.radians(a))), .022, WHITE)
    c.ball((0, -.075, DH + .08), (.17, .045, .17), white, .01); c.box((0, .05, -.05), (DW, .34, .075), lime, .02)
@glows('HallFanGlow', 0xFFD9A0, 1.8, 3, 60, (0, 0, FL, 0))
def _(c): c.slab([(.84 * math.cos(a), .78 * math.sin(a) + DH + .07) for a in np.linspace(0, pi, 25)], .03, 0, (0, -.03, 0), .004)
def leaf(c, g):   # a green panelled leaf, its middle on x 0; g: the side its handle is on
    w, h = DW / 2 - .02, DH - .03
    for s in (-1, 1): c.box((s * (w / 2 - .065), 0, .005), (.13, .076, h - .005), green, .02)
    for z, t in ((.005, .24), (.96, .16), (h - .18, .18)): c.box((0, 0, z), (w - .02, .074, t), green, .02)
    c.box((0, 0, .15), (w - .15, .036, h - .3), DOOR2, .01); c.box((0, 0, .30), (w - .33, .080, .60), green, .03); c.box((0, 0, 1.17), (w - .33, .080, h - 1.42), green, .03)
    c.box((0, -.040, .045), (w - .14, .014, .15), wood(BRASS, 0x9C6E2C, 20), .006)
    for y in (-1, 1): c.box((g * (w / 2 - .065), y * .041, .93), (.075, .014, .28), BRASS, .008); c.rod((g * (w / 2 - .065), y * .04, 1.06), (g * (w / 2 - .065), y * .10, 1.06), .014, BRASS); c.ball((g * (w / 2 - .065), y * .105, 1.06), (.042, .030, .042), BRASS)
@piece('door', 2.7, 2000, (-DW / 4, .06, FL + .01, 0), vox=.0026)
def _(c): leaf(c, 1)
@piece('door_fixed', 2.7, 3400, (DW / 4, .06, FL + .01, 0), vox=.0026)
def _(c):
    leaf(c, -1)
    with c.at((0, -.055, 1.95)): leaf_wreath(c, .24)
LAMPS = [(g * 1.45, -.02, FL + 2.3, 0, 1.4) for g in (-1, 1)]
@piece('lamp', 1.4, 700, *LAMPS)
def _(c): lantern(c)
@glows('HallLamp', 0xFFD79A, 2.4, 1.4, 60, *LAMPS)
def _(c): lantern_flame(c)

# ---------------------------------------------------------------- the portico
NS, SD = 5, .36
@piece('steps', 6, 5200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (n[:, 2] < -.5) | (y > -.02))
def _(c):
    c.box((0, -PD / 2, -.2), (2 * PX + .3, PD, FL + .2), lime, .04, .01, .004)
    for k in range(NS): zt = FL * (NS - k) / NS - (.004 if k == 0 else 0); c.box((0, -PD - k * SD - SD / 2 + .03, -.2), (2 * PX - .55, SD + .06, zt + .2), wood(LIME, LIME2, 4, .35 + .2 * (k % 2)), .04, .008, .005)
    rng = np.random.default_rng(3)
    for k in range(NS):   # snow swept to the ends
        for g in (-1, 1): r = rng.uniform(.22, .42); c.ball((g * (3.95 - r * .5), -PD - k * SD - .16, FL * (NS - k) / NS - .01), (r, .15, .055), snowy, .03)
    for g in (-1, 1):
        x, y = g * (PX - .05), -PD - NS * SD / 2 + .1; c.box((x, y, -.2), (.62, NS * SD + .2, FL + .66), lime, .05, .01, .006); c.box((x, y, FL + .45), (.78, NS * SD + .36, .13), white, .04); snowcap(c, x - .33, x + .33, y - .1, y + 1.0, FL + .56, .10, .05, .018, 5)
    doormat(c, -.55, FL - .002, 1.5, 0x8A6A46, DOOR2)
@piece('urn', 2.6, 2900, *[(g * (PX - .05), -PD - NS * SD + .40, FL + .57, 0) for g in (-1, 1)])
def _(c):
    c.box((0, 0, 0), (.42, .42, .08), white, .025); c.lathe([(0, .06), (.17, .06), (.18, .11), (.09, .18), (.10, .24), (.27, .36), (.34, .54), (.40, .60), (.40, .66), (.32, .66), (0, .62)], white, r=.014); [c.ball((.31 * math.cos(a), .31 * math.sin(a), .44), (.045, .045, .06), white, .02) for a in np.arange(8) * tau / 8]
    sprigs(c, (0, 0, .86), .24, 420, 8, long=(.07, .13)); [c.ball((.27 * math.cos(a), .27 * math.sin(a), .80 + .08 * math.sin(3 * a)), .030, BERRY) for a in np.arange(7) * tau / 7]; c.ball((0, 0, 1.10), (.20, .19, .07), snowy, .03)
CH = E0 - FL
@piece('column', 7, 4200, *[(x, CY, FL, 0) for x in CXS], vox=.0021)
def _(c):   # fluted, swelling a little; leaves and curls under a square top
    c.box((0, 0, 0), (.96, .96, .15), white, .035); c.torus((0, 0, .22), .37, .085, white); c.torus((0, 0, .36), .34, .050, white)
    R = lambda z: .335 - .045 * np.clip((z - .3) / (CH - 1.0), 0, 1) ** 1.6
    c.P(lambda x, y, z: np.maximum(np.hypot(x, y) - R(z) + .026 * ss(np.cos(np.arctan2(y, x) * 14), -.1, .8) * ss(z, .42, .55) * (1 - ss(z, CH - .86, CH - .74)), np.maximum(.2 - z, z - CH + .66)), white, (-.36, .36, -.36, .36, .2, CH - .6), .006)
    z = CH - .70; c.torus((0, 0, z), .31, .042, white); c.lathe([(0, z), (.29, z), (.31, z + .2), (.40, z + .50), (.43, z + .57), (0, z + .57)], white, r=.02)
    for w, (zl, hl, rl) in enumerate(((.03, .24, .33), (.20, .26, .37))):
        for k in range(8):
            a = (k + .5 * w) * tau / 8; C, S_ = math.cos(a), math.sin(a); c.rod((rl * C, rl * S_, z + zl), ((rl + .045) * C, (rl + .045) * S_, z + zl + hl), .062, white, .045, k=.012); c.ball(((rl + .085) * C, (rl + .085) * S_, z + zl + hl), (.050, .050, .034), white, .015)
    for a in (45, 135, 225, 315):
        with c.at((0, 0, z + .49), az=a): c.torus((.50, 0, 0), .062, .036, white, axis=1); c.ball((.50, 0, 0), .034, white)
    c.box((0, 0, CH - .14), (.94, .94, .15), white, .035)
@piece('beam', 7, 6200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (y > -.02) | (n[:, 2] > .9) & (z > RZ + .1) & (y > -2.6))
def _(c):   # the entablature the columns carry, its underside the porch's ceiling
    U = lambda o, z0, z1, r=.03: c.box((0, (-PD - o) / 2, z0), (2 * PX + .3 + 2 * o, PD + o, z1 - z0), white, r)
    U(0, E0, E0 + .18); U(.04, E0 + .16, E0 + .36); U(.09, E0 + .34, E0 + .41); U(0, E0 + .38, RZ); U(.36, RZ - .10, RZ + .06); U(.44, RZ + .04, RZ + .15)
    for t in np.arange(-PX - .3, PX + .35, .27): c.box((t, -PD - .19, RZ - .22), (.14, .28, .13), white, .022)
    for g in (-1, 1): [c.box((g * (PX + .28), y, RZ - .22), (.24, .14, .13), white, .022) for y in np.arange(-PD + .1, -.5, .27)]
    for k in range(5): c.box((-3.28 + 1.64 * k, -1.45, E0 - .03), (1.30, 1.9, .05), wood(WHITE2, 0xC4BBA8), .02)
@piece('name', 5, 2400, (0, -PD, E0 + .60, 0), vox=.0022)
def _(c): c.text('TOWN HALL', (0, 0, 0), .40, gold, .045, 'slab', wall=0); [c.ball((g * 2.1, -.02, 0), (.09, .04, .09), gold, .01) for g in (-1, 1)]
@piece('balcony', 6, 9000, (0, 0, 0, 0), vox=.0024)
def _(c):   # an iron rail with a garland swagged along it
    c.box((0, -.56, Z1 - .11), (2 * PX - .4, 1.12, .19), white, .04)
    for x in np.arange(-PX + .3, PX - .2, .16): c.rod((x, -1.05, Z1 + .05), (x, -1.05, Z1 + .95), .016, IRON)
    for z, r in ((Z1 + .14, .022), (Z1 + .95, .034)): c.rod((-PX + .25, -1.05, z), (PX - .25, -1.05, z), r, IRON); [c.rod((g * (PX - .25), -1.05, z), (g * (PX - .25), -.03, z), r, IRON) for g in (-1, 1)]
    for g in (-1, 1): [c.rod((g * (PX - .25), y, Z1 + .05), (g * (PX - .25), y, Z1 + .95), .016, IRON) for y in np.arange(-.9, -.1, .16)]; c.ball((g * (PX - .25), -1.05, Z1 + 1.03), .055, GOLD)
    c.P(lambda x, y, z: rbox(x, y, z, (0, -.45, Z1 + .11), (PX - .35, .38, .06), .05) - .025 * noise(x, y, z * 0, 3), snowy, (-PX, PX, -1.0, .0, Z1 + .02, Z1 + .24), .02)
    W = (2 * PX - .6) / 8; at = lambda x: -.24 * math.sin(pi * (((x + PX - .3) / W) % 1)); rng = np.random.default_rng(11); X = PX - .3
    for i in range(80): a, b = -X + 2 * X * i / 80, -X + 2 * X * (i + 1) / 80; c.rod((a, -1.10, Z1 + .90 + at(a + 1e-4)), (b, -1.10, Z1 + .90 + at(b - 1e-4)), .045, GREEN2, k=.02)
    for i in range(520): x = rng.uniform(-X, X); t = rng.uniform(-2.8, 2.8); c.rod((x, -1.10, Z1 + .90 + at(x)), (x + rng.uniform(-.08, .08), -1.10 - .11 * abs(math.cos(t / 2)), Z1 + .90 + at(x) + .10 * math.sin(t)), .021, (GREEN, GREEN2, GREEN3)[i % 3], .009, k=.005)
    for i in range(64): x = -X + .07 + i * (2 * X - .1) / 64; c.ball((x, -1.19, Z1 + .90 + at(x) + .04 * math.sin(i * 2.4)), .024, (BERRY, 0xE8B84A, BERRY)[i % 3], .003)
    for k in range(9):
        x = -X + k * W; r = 0xB0302A
        for g in (-1, 1): c.ball((x + g * .085, -1.18, Z1 + .95), (.085, .040, .055), r, .01); c.rod((x + g * .02, -1.18, Z1 + .92), (x + g * .085, -1.19, Z1 + .70), .024, r, .034)
        c.ball((x, -1.21, Z1 + .945), .036, r)
PA = 22; PR = (PX + .5) * math.tan(math.radians(PA)); YF = -PD - .25; LS = (PX + .5) / math.cos(math.radians(PA)); OZ = CT + PR * .40
@piece('pediment', 7, 6800, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: y > YF + .42)
def _(c):
    tri = lambda x, z: -(CT + PR - .16 - np.abs(x) * math.tan(math.radians(PA)) - z) * math.cos(math.radians(PA))
    brick(c, -PX - .2, PX + .2, CT - .02, CT + PR, lambda x, z: np.maximum(tri(x, z), .50 - np.hypot(x, z - OZ)), YF + .10, n=29)
    c.torus((0, YF + .03, OZ), .53, .085, white, axis=1); [c.ball((.53 * math.cos(a), YF - .05, OZ + .53 * math.sin(a)), (.085, .05, .085), white, .02) for a in np.arange(4) * pi / 2]
    for a in (0, 45, 90, 135): c.rod((-.46 * math.cos(math.radians(a)), YF - .005, OZ - .46 * math.sin(math.radians(a))), (.46 * math.cos(math.radians(a)), YF - .005, OZ + .46 * math.sin(math.radians(a))), .024, WHITE)
    for g in (-1, 1):
        with c.at((g * (PX + .5) / 2, YF + .06, CT + PR / 2), ay=g * PA):
            c.box((0, -.02, -.10), (LS + .10, .50, .16), white, .035); c.box((0, -.06, .04), (LS + .16, .60, .10), white, .035); [c.box((t, -.16, -.20), (.14, .16, .11), white, .02) for t in np.arange(-LS / 2 + .35, LS / 2 - .3, .28)]
    c.ball((0, YF - .14, CT + PR + .10), (.20, .14, .20), gold, .02)
@glows('HallOculus', 0xFFD9A0, 1.8, 3, 60, (0, YF, OZ, 0))
def _(c): c.P(lambda x, y, z: np.maximum(np.hypot(x, z) - .48, np.abs(y - .03) - .02), 0, (-.5, .5, 0, .06, -.5, .5))

# ---------------------------------------------------------------- roofs
HP = math.radians(26); OV = .5; RISE = (D / 2 + OV) * math.tan(HP); RY_ = 3.9
inset = lambda x, y: np.minimum(X2 + OV - np.abs(x), np.minimum(y + OV, D + OV - y))
@piece('roof_porch', 7, 5200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (n[:, 2] < -.2) | (y > .2) & (z < CT + inset(x, y) * math.tan(HP) - .05))
def _(c):
    Y0 = YF - .12
    for g in (-1, 1):
        with c.at((g * (PX + .5) / 2, (Y0 + RY_) / 2, CT + PR / 2 + .16), az=g * 90):
            with c.at((0, 0, 0), ax=PA): slope(c, (RY_ - Y0) / 2, LS + .1, .55, SLATE, .30, .36)
    c.rod((0, Y0 + .1, CT + PR + .27), (0, RY_, CT + PR + .27), .13, snowy, k=.12)
    icicles_y(c, -PX - .52, Y0 + .1, -.6, CT + .02, .33, 5); icicles_y(c, PX + .52, Y0 + .1, -.6, CT + .02, .33, 6)
@piece('roof', 11, 9500, (0, 0, 0, 0), vox=.0028, hide=lambda x, y, z, n: (n[:, 2] < -.2) & (inset(x, y) > .5) | (np.abs(x) < 1.42) & (np.abs(y - D / 2) < 1.42) | (y < 1.5) & (np.abs(x) < PX) & (z < CT + PR - (np.abs(x) + .5) * math.tan(math.radians(PA))))
def _(c):   # a slate hip, snow drawn back from the eaves
    H = lambda x, y: CT + .06 + inset(x, y) * math.tan(HP); C = math.cos(HP); run = lambda x, y: np.where(X2 + OV - np.abs(x) < np.minimum(y + OV, D + OV - y), y, x)
    def d(x, y, z): s = inset(x, y) / .30; q = np.abs((run(x, y) / .38 + .5 * np.floor(s)) % 1 - .5) * .38; return np.maximum((np.abs(z - H(x, y)) - .035 - .034 * (1 - s % 1) + .018 * (1 - ss(.19 - q, .004, .024))) * C, -inset(x, y))
    col = lambda x, y, z: pick(SLATE, hash2(np.floor(run(x, y) / .38 + .5 * np.floor(inset(x, y) / .30)), np.floor(inset(x, y) / .30)))
    c.P(d, col, (-X2 - OV, X2 + OV, -OV, D + OV, CT - .06, CT + RISE + .16), .005)
    c.P(lambda x, y, z: smax((np.abs(z - H(x, y) - .12) - .075 - .035 * noise(x, y, z * 0, 1.4)) * C, .75 + .20 * np.sin(run(x, y) * 1.7) + .11 * np.sin(run(x, y) * 4.1 + 1) - inset(x, y), .09), snowy, (-X2 - OV, X2 + OV, -OV, D + OV, CT, CT + RISE + .36), .03)
    icicles(c, -X2 - .4, -PX - .7, -OV + .03, CT + .02, .32, .10, .34, .036, 3); icicles(c, PX + .8, X2 + .5, -OV + .03, CT + .02, .32, .10, .34, .036, 4); icicles(c, -X2 - .3, X2 + .4, D + OV - .03, CT + .02, .43, .10, .30, .036, 5)
    for g in (-1, 1): icicles_y(c, g * (X2 + OV - .03), -.3, D + .4, CT + .02, .43, 8 + g)
@piece('chimney', 3, 1500, *[(g * 4.2, D * .8, CT + 1.0, 0) for g in (-1, 1)])
def _(c): bricks(c, (0, 0, 0), (.74, .74, 2.4), BRICK, BMORT, .31, .15); c.box((0, 0, 2.16), (.90, .90, .10), white, .03); c.box((0, 0, 2.38), (.92, .92, .13), white, .03); snowcap(c, -.42, .42, -.42, .42, 2.50, .16, .07, .02, 7)

# ---------------------------------------------------------------- the cupola
CZ = CT + RISE - .6; CC = (0, D / 2, CZ, 0); FOUR = [(0, D / 2, CZ, a) for a in (0, 90, 180, 270)]
@piece('cupola', 5, 5200, CC, vox=.0026, hide=lambda x, y, z, n: z < .15)
def _(c):
    c.box((0, 0, 0), (3.0, 3.0, 2.62), white, .05); c.box((0, 0, .92), (3.20, 3.20, .16), white, .04); c.box((0, 0, 2.52), (3.24, 3.24, .10), white, .035); c.box((0, 0, 2.60), (3.46, 3.46, .15), white, .045)
    for gx in (-1, 1):
        for gy in (-1, 1): c.box((gx * 1.42, gy * 1.42, 1.0), (.34, .34, 1.54), white, .035); c.ball((gx * 1.58, gy * 1.58, 2.88), .12, gold, .01)
    for a in range(4):
        with c.at((0, 0, 0), az=90 * a): snowcap(c, -1.68, 1.68, -1.68, -1.0, 2.73, .13, .06, .02, 4); icicles(c, -1.55, 1.65, -1.69, 2.62, .31, .08, .22, .030, 7 + a); [c.box((t, -1.60, 2.42), (.13, .16, .11), white, .02) for t in np.arange(-1.45, 1.5, .29)]
@glows('HallClock', 0xF8E8C4, 1.2, 3, 80, *FOUR)
def _(c): c.P(lambda x, y, z: np.maximum(np.hypot(x, z - 1.78) - .60, np.abs(y + 1.52) - .03), 0, (-.62, .62, -1.56, -1.48, 1.16, 2.40))
@piece('clock', 2.8, 1900, *FOUR)
def _(c):   # five to nine: nearly closing time
    with c.at((0, -1.55, 1.78)):
        c.torus((0, 0, 0), .63, .070, gold, axis=1)
        for k in range(12): a = k * tau / 12; c.rod((.50 * math.sin(a), -.015, .50 * math.cos(a)), ((.40 if k % 3 == 0 else .45) * math.sin(a), -.015, (.40 if k % 3 == 0 else .45) * math.cos(a)), .022 if k % 3 == 0 else .014, INK)
        for t, L, r in ((8.92 / 12, .29, .030), (55 / 60, .43, .021)): a = t * tau; c.rod((-.08 * math.sin(a), -.035, -.08 * math.cos(a)), (L * math.sin(a), -.035, L * math.cos(a)), r, INK, r * .55)
        c.ball((0, -.045, 0), .045, gold)
ZB = 2.78
@piece('belfry', 4.6, 7600, CC, vox=.0026)
def _(c):
    oct_ = lambda r: [(r * math.cos((k + .5) * tau / 8), r * math.sin((k + .5) * tau / 8)) for k in range(8)]
    c.flat(oct_(1.46), .13, white, (0, 0, ZB - .06), .03)
    for x, y in oct_(1.15): c.lathe([(0, 0), (.15, 0), (.15, .10), (.10, .14), (.095, 1.52), (.15, 1.60), (.15, 1.70), (0, 1.70)], white, (x, y, ZB + .04), .014)
    P = oct_(1.15)
    for (x, y), (u, v) in zip(P, P[1:] + P[:1]):
        for z, r in ((ZB + .56, .040), (ZB + .16, .030)): c.rod((x, y, z), (u, v, z), r, white)
        for t in (.25, .5, .75): c.rod((x + (u - x) * t, y + (v - y) * t, ZB + .14), (x + (u - x) * t, y + (v - y) * t, ZB + .56), .022, white)
        c.line([(x + (u - x) * t, y + (v - y) * t, ZB + 1.48 + .20 * math.sin(pi * t)) for t in np.linspace(0, 1, 7)], .045, white, n=2)
    for r, z, h in ((1.30, 1.70, .12), (1.44, 1.80, .10), (1.52, 1.88, .11), (1.12, 1.96, .20)): c.flat(oct_(r), h, white, (0, 0, ZB + z), .03)
    c.torus((0, 0, ZB + 2.05), 1.28, .10, snowy, flat=.7, k=.03)
    b = wood(0xB48A48, 0x7A5828, 7, .55); z = ZB + .62; c.lathe([(0, .82), (.10, .82), (.22, .74), (.27, .50), (.33, .24), (.45, .06), (.45, 0), (.37, .02), (0, .10)], b, (0, 0, z), .014); c.torus((0, 0, z + .04), .435, .026, b); c.rod((0, 0, z + .8), (0, 0, ZB + 1.75), .045, IRON); c.ball((0, 0, z - .02), .075, IRON)   # new: a bell to call the town
    c.lathe([(1.00 * math.cos(t), ZB + 2.12 + 1.10 * math.sin(t)) for t in np.linspace(0, pi / 2 - .15, 12)] + [(0, ZB + 3.21), (0, ZB + 2.12)], gold, r=.012, ribs=16, rib=.030)
    c.P(lambda x, y, z: smax(np.abs(np.sqrt(x * x + y * y + ((z - ZB - 2.12) / 1.10) ** 2) - 1.035) - .055 - .02 * noise(x, y, z, 4), ZB + 2.88 + .10 * np.sin(np.arctan2(y, x) * 5) + .07 * np.sin(np.arctan2(y, x) * 3 + 1) - z, .06), snowy, (-.9, .9, -.9, .9, ZB + 2.6, ZB + 3.4), .03)
    c.lathe([(0, 3.18), (.20, 3.18), (.19, 3.58), (.26, 3.62), (.24, 3.67), (.06, 3.88), (0, 3.88)], white, (0, 0, ZB), .014); c.ball((0, 0, ZB + 3.96), .13, gold); c.rod((0, 0, ZB + 4.0), (0, 0, ZB + 4.72), .034, gold, .010)
@glows('HallBelfryGlow', 0xFFC978, 2.0, 3, 60, CC)
def _(c): c.P(lambda x, y, z: np.maximum(np.hypot(x, y) - .80, np.abs(z - ZB - 1.68) - .03), 0, (-.82, .82, -.82, .82, ZB + 1.64, ZB + 1.72))

# ---------------------------------------------------------------- on the lawn
@piece('flag', 5, 2900, (X2 + 2.0, -2.4, 0, 0, 1.35), vox=.0024)
def _(c): POST.pieces['flag'][0](c)
@piece('shrub', 2.2, 1500, *[(g * x, -.75, .02, a, k) for g in (-1, 1) for x, a, k in ((PX + 1.2, 20, 1.05), (X2 - .6, 80, .92))])
def _(c): sprigs(c, (0, 0, .32), .33, 620, 4, long=(.07, .13)); c.ball((0, 0, .68), (.30, .28, .10), snowy, .04)
@piece('notice', 2.8, 3000, (6.35, -2.75, 0, -14), block=True)
def _(c):   # new: what the town is up to
    w = grain(OAK, OAK2, 2, 40, .5)
    for g in (-1, 1): c.box((g * .68, 0, 0), (.12, .12, 1.80), w, .025); c.ball((g * .68, 0, .03), (.22, .18, .07), snowy, .04)
    c.box((0, 0, .72), (1.40, .08, .98), w, .025); c.box((0, -.035, .78), (1.26, .03, .86), 0xB98A58, .01)
    for g in (-1, 1):
        with c.at((g * .42, 0, 1.90), ay=g * 22): c.box((0, 0, -.03), (.98, .40, .06), w, .02); snowcap(c, -.46, .46, -.18, .18, .02, .10, .045, .014, 6)
    for x, z, a, b, t, q in ((-.36, 1.36, .46, .42, 'TREE', 0xF6EFE2), (.20, 1.38, .52, .36, 'DANCE', 0xF0C870), (-.34, .97, .50, .30, 'LOST CAT', 0xE8D8C0), (.26, .98, .44, .36, 'SKATE', 0xBFD8E8)):
        with c.at((x, -.055, z), ay=4 * math.sin(x * 9)): c.box((0, 0, -b / 2), (a, .014, b), q, .006); c.text(t, (0, -.008, b / 2 - .11), .075 if len(t) < 6 else .058, INK if q != 0xF0C870 else 0xA6302A, .006); [c.box((0, -.010, b / 2 - .20 - .055 * k), (a * (.7 - .15 * (k % 2)), .006, .018), 0x8A7E70, .003) for k in range(2)]; c.ball((0, -.014, b / 2 - .03), .018, RED_)
RED_ = 0xB0302A
@piece('snowman', 2.6, 3600, (-6.2, -2.55, 0, 16), block=True)
def _(c):   # new: the mayor, in a top hat and a sash
    for z, r in ((.36, .44), (.96, .33), (1.42, .235)): c.ball((0, 0, z), (r, r, r * .95), snowy, .05, .008, 9)
    for g in (-1, 1): c.ball((g * .08, -.205, 1.49), .027, INK); c.rod((g * .26, -.03, 1.06), (g * .60, -.10, 1.24), .022, 0x6A4630, .014); c.rod((g * .50, -.08, 1.19), (g * .60, -.05, 1.34), .013, 0x6A4630, .009)
    c.rod((0, -.21, 1.42), (0, -.40, 1.40), .035, 0xE07A30, .008); [c.ball((.105 * math.sin(a), -.205 + .02 * abs(a), 1.36 - .06 * math.cos(a)), .015, INK) for a in np.linspace(-1, 1, 5)]
    c.cyl((0, 0, 1.60), .27, .035, INK, .012); c.cyl((0, 0, 1.62), .165, .30, INK, .02, r1=.185); c.torus((0, 0, 1.67), .170, .022, RED_); c.ball((.02, 0, 1.93), (.16, .16, .045), snowy, .02)
    c.P(lambda x, y, z: np.maximum(np.abs(np.sqrt(x * x + y * y + ((z - .96) / .95) ** 2) - .335) - .016, np.abs((x * .75 + (z - .96)) * .8) - .062), lambda x, y, z: mix(paint(len(x), 0x35704E), GOLD, ss(np.abs((x * .75 + (z - .96)) * .8), .040, .046)), (-.37, .37, -.37, .37, .62, 1.30), .004)
    c.ball((-.02, -.345, .985), (.055, .022, .055), gold); c.torus((0, 0, 1.225), .20, .040, RED_); c.rod((.12, -.19, 1.20), (.15, -.32, .94), .040, RED_, .050)
@piece('bench', 2.2, 1800, (-6.2, -.62, 0, 0), block=True)
def _(c): bench(c, 1.0, OAK, OAK2)
DRIFTS = [(g * (X2 + .35), y, 0, g * 90, 1.3) for g in (-1, 1) for y in (2.6, 5.4, 8.2)] + [(x, D + .35, 0, 180, 1.2) for x in (-5, -1.7, 1.9, 5.2)] + [(g * (PX + 1.1), -.22, 0, 0, 1.0) for g in (1,)]
@piece('drift', 3, 260, *DRIFTS)
def _(c): drift(c)
VIEWS = {'front': ((0, -19, 4.5), (0, 0, 8.0)), 'left': ((-16, -13, 5.5), (-.6, 3, 6.5)), 'right': ((17, -9, 5.0), (0, 4, 6.0)), 'door': ((-1.3, -4.6, 2.3), (0, 0, 3.0)), 'cap': ((-4.6, -7.6, 6.0), (-2.6, -2.3, 7.4)), 'balcony': ((3.4, -7.4, 5.8), (1.0, -1, 5.6)), 'cupola': ((4.8, -4.6, 15.0), (0, 5.5, 14.2)),
    'window': ((-6.4, -4.4, 2.6), (-5.0, 0, 3.4)), 'yard': ((-4.6, -6.6, 1.8), (-6.2, -1.5, .9)), 'notice': ((5.6, -5.6, 1.6), (6.4, -2.7, 1.2)), 'steps': ((-7.4, -7.6, 2.6), (-3.0, -3, 1.6)), 'back': ((-13, 22, 7), (0, 11, 5.0))}
if __name__ == '__main__':
    x = -DW / 2 + .005; OUTSIDE.build('clay_townhall', door=((x, .06, FL), (x + .30, .058, FL + 1.5), (x + .31, .062, FL + 1.51), (x + .01, .02, FL), (x + DW / 2 - .02, .10, FL + DH - .02)), views=VIEWS)
