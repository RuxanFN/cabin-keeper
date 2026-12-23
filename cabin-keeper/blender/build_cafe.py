"""
The coffee house's outside in clay: the false front, windows, door, signs and what stands before it. The room, the glass and
the colliders are town_map.py's cafe_bld, on the same measurements; clay_shop.py explains how a shop in clay is built.
    blender -b --factory-startup --python blender/build_cafe.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_shop import *

BUTTER, BUTTER2, SLATE, SLATE2, CREAM = 0xECD892, 0xDDC478, 0x768C9C, 0x5C7181, 0xF2EAD8
RUST, RUST2, IRON, BRASS, SNOW, ICE = 0xA8562E, 0x7E3C1E, 0x34302E, 0xC99A48, 0xEEF2F8, 0xCFE2EE
STONES, MORTAR = (0x8E8880, 0x7C7873, 0xA0988C, 0x857A6E), 0x5E5A56
GREEN, GREEN2, MAROON, BURLAP, COCOA = 0x3F6B4A, 0x2C4E36, 0x5A2622, 0xB89868, 0x5A3822
X2, D, T, FL = 3.5, 8.0, .16, .35
RF, FH = FL + 3.4, FL + 4.4       # the flat roof, the false front's top
LW, RW = (-3.05, -1.95, FL + .8, FL + 2.45), (-.15, 3.05, FL + .8, FL + 2.45)       # openings: x0, x1, z0, z1
DR, TRAN = (-1.55, -.55, FL, FL + 2.15), (-1.55, -.55, FL + 2.22, FL + 2.45)
DX = (DR[0] + DR[1]) / 2
OUTSIDE = Shop('CafeOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
wood = lambda a, b, f=6, t=.35: shade(a, b, f, t)
def pick(cols, h): out = np.empty((len(h), 3)); i = (h * len(cols)).astype(int) % len(cols); [out.__setitem__(i == k, rgb(q)) for k, q in enumerate(cols)]; return out
def hash2(a, b): return np.abs(np.sin(a * 12.9898 + b * 78.233) * 43758.5453) % 1
def off(x, y): return np.maximum(np.abs(x) - X2, np.maximum(-y, y - D))      # how far outside the walls' line
def run(x, y): return np.where(np.abs(x) - X2 > np.maximum(-y, y - D), y, x)   # metres along whichever wall this is

# ---------------------------------------------------------------- the body
BH = .2
@piece('siding', 7, 16000, (0, 0, 0, 0), vox=.0025, hide=lambda x, y, z, n: (off(x, y) < -.02) & (z < RF - .1))
def _(c):   # fat clapboards, each its own shade
    def row(z): return (z - FL) / BH
    def d(x, y, z):
        e = off(x, y); t = row(z) % 1; lap = .044 - .030 * t - .02 * ss(t, .9, 1) - .02 * (1 - ss(t, 0, .1))
        joint = np.abs((run(x, y) / 3.1 + .37 * np.floor(row(z)) + .5) % 1 - .5) * 3.1; lap = lap - .008 * (1 - ss(joint, .004, .02))
        w = smax(np.maximum(e - lap, -e - .05), np.maximum(FL - .05 - z, z - np.where(y < .9, FH - .1, RF + .02)), .01)
        for a, b, z0, z1 in (LW, RW, (DR[0], DR[1], FL - .2, TRAN[3])): w = np.maximum(w, np.minimum(np.minimum(np.minimum(x - a, b - x), np.minimum(z - z0, z1 - z)), .3 - y))
        return w
    def col(x, y, z):
        h = hash2(np.floor(row(z)), np.floor(run(x, y) / 3.1 + .37 * np.floor(row(z)))); q = mix(paint(len(x), BUTTER), BUTTER2, .5 * h)
        return mix(q, 0xC8A860, .25 * ss(noise(run(x, y) * .25, z * 0, z * 3, 9), .1, .9))
    c.P(d, col, (-X2 - .06, X2 + .06, -.06, D + .06, FL - .06, FH - .09), .004)
    c.P(lambda x, y, z: rbox(x, y, z, (0, .47, (RF + FH) / 2 - .05), (X2 - .03, .43, (FH - RF) / 2 - .06), .02), BUTTER2, (-X2, X2, .03, .91, RF - .02, FH - .09), .01)
@piece('footing', 6, 7000, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: off(x, y) < -.015)
def _(c):
    def cell(x, y, z): r = np.floor((z + .25) / .2); u = run(x, y) / .40 + .47 * r + .16 * np.sin(run(x, y) * 3.1 + r * 2); return u, r, hash2(np.floor(u), r + 3)
    def d(x, y, z):
        u, r, h = cell(x, y, z); q = [np.abs(u % 1 - .5) * .40 - (.115 - .045 * h), np.abs(off(x, y) - .005) - (.015 + .025 * h), np.abs((z + .25 + .018 * np.sin(run(x, y) * 4.3)) % .2 - .1) - (.030 + .008 * h)]
        return smax(np.sqrt(sum(np.maximum(t, 0) ** 2 for t in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - .058, np.maximum(-.25 - z, z - FL), .01)
    def col(x, y, z): u, r, h = cell(x, y, z); return mix(pick(STONES, h), 0x6A655F, .35 * ss(noise(x, y, z, 14), 0, 1))
    box = (-X2 - .1, X2 + .1, -.1, D + .1, -.26, FL + .01)
    c.P(lambda x, y, z: np.maximum(np.abs(off(x, y) + .01) - .03, z - FL + .015), MORTAR, box, .004); c.P(d, col, box, .008)
@piece('steps', 3, 900, (DX, 0, 0, 0))
def _(c):
    s = stony(STONES[0], STONES[1], 9, .6); c.box((0, -.20, -.15), (1.62, .44, FL + .15), s, .045, .01, .006); c.box((0, -.55, -.15), (1.92, .34, FL / 2 + .15), s, .045, .01, .006)
    c.box((0, .06, FL - .06), (1.10, .24, .065), stony(STONES[2], STONES[0]), .02)
    c.box((0, -.215, FL - .01), (.72, .32, .026), lambda x, y, z: mix(paint(len(x), 0xA57C48), RUST2, 1 - ss(np.abs(np.maximum(np.abs(x) - .30, np.abs(y + .215) - .10)), .012, .02)), .012)   # new: a coir mat
    for x, y, z, r in ((-.80, -.60, FL / 2, .17), (.83, -.57, FL / 2, .19), (.70, -.28, FL, .13), (-.72, -.27, FL, .12)): c.ball((x, y, z - .01), (r, r * .8, .05), SNOW, .03)
@piece('roof', 8, 2600, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (n[:, 2] < -.5) & (off(x, y) < -.05))
def _(c):
    c.box((0, D / 2 + .42, RF), (2 * X2 + .22, D - .62, .16), 0x4A4644, .05)
    c.P(lambda x, y, z: rbox(x, y, z, (0, D / 2 + .45, RF + .22), (X2 + .06, D / 2 - .36, .13), .11) - .035 * noise(x, y, z * 0, 1.7), SNOW, (-X2 - .16, X2 + .16, .8, D + .3, RF + .1, RF + .42), .03)
    c.rod((-X2 + .3, .95, RF + .30), (X2 - .3, .95, RF + .30), .14, SNOW, k=.12)   # drifted against the false front
@piece('stovepipe', 3, 700, (X2 - 1.2, D - 1.0, RF + .15, 0))
def _(c):
    c.cyl((0, 0, 0), .10, .98, IRON, .01); c.torus((0, 0, .42), .10, .018, 0x4A4543); c.torus((0, 0, .80), .10, .018, 0x4A4543)
    for a in (0, 2.1, 4.2): c.rod((.08 * math.cos(a), .08 * math.sin(a), .95), (.11 * math.cos(a), .11 * math.sin(a), 1.10), .012, IRON)
    c.lathe([(0, 1.09), (.21, 1.09), (.04, 1.24), (0, 1.24)], IRON, r=.014); c.ball((0, 0, 1.215), (.15, .15, .07), SNOW, .02); c.torus((0, 0, .15), .15, .05, SNOW, k=.04)

# ---------------------------------------------------------------- the slate-blue trim
@piece('trim', 5.5, 8000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (off(x, y) < -.02) & (z < FH) & (n[:, 2] < .5))
def _(c):
    s = stony(SLATE, SLATE2, 5); w = 2 * X2
    c.box((0, -.06, FL + 2.77), (w + .16, .16, .24), s, .03); c.box((0, -.09, FL + 2.98), (w + .24, .24, .07), s, .03); c.rod((-X2 - .06, -.145, FL + 2.80), (X2 + .06, -.145, FL + 2.80), .018, CREAM)
    c.box((0, -.05, FH - .36), (w + .18, .16, .10), s, .03); c.box((0, -.13, FH - .20), (w + .32, .32, .19), s, .045); c.box((0, -.17, FH - .03), (w + .46, .42, .10), s, .045)
    c.rod((-X2 - .14, -.295, FH - .12), (X2 + .14, -.295, FH - .12), .018, CREAM)
    for x in np.linspace(-X2 + .02, X2 - .02, 29): c.box((x, -.19, FH - .285), (.12, .14, .10), CREAM, .03, .01)
    for g in (-1, 1):   # corner boards, a band along each side and under its eaves
        c.box((g * (X2 - .06), D - .06, FL - .02), (.24, .24, RF - FL), s, .03); c.box((g * (X2 - .06), .06, RF - .1), (.24, .22, FH - RF - .15), s, .03)
        c.box((g * X2, D / 2, (FL + RF) / 2 - .04), (.13, D, .08), s, .03); c.box((g * X2, D / 2 + .4, RF - .10), (.14, D - .8, .12), s, .03)
    c.box((0, D, RF - .10), (w, .14, .12), s, .03)
@piece('pilaster', 3, 1300, *[(x, 0, FL, 0) for x in (-X2 + .12, -1.75, -.35, X2 - .12)])
def _(c):
    s = stony(SLATE, SLATE2, 7); c.box((0, -.05, 0), (.32, .16, 2.78), s, .03)
    c.box((0, -.065, -.02), (.40, .20, .30), s, .035); c.box((0, -.07, .27), (.37, .19, .06), s, .025)
    for x in (-.075, .075): c.rod((x, -.128, .48), (x, -.128, 2.36), .021, CREAM)
    c.box((0, -.06, 2.46), (.37, .18, .05), s, .022); c.box((0, -.07, 2.64), (.40, .20, .13), s, .035)
    for a in range(6): c.ball((.045 * math.cos(a * pi / 3), -.137, 2.575 + .045 * math.sin(a * pi / 3)), (.026, .014, .026), CREAM, .008)
    c.ball((0, -.146, 2.575), (.022, .018, .022), BRASS)
def frame(c, w, h, s):   # a raised panel's moulding, its middle on the origin
    for g in (-1, 1): c.box((g * w / 2, -.03, -h / 2 - .045), (.09, .10, h + .09), s, .03); c.box((0, -.03, g * h / 2 - .045), (w + .09, .10, .09), s, .03)
@piece('panel_cup', 2.6, 1500, (-2.55, 0, FL + 3.575, 0))
def _(c):   # new: a cup of coffee and its steam, modelled on the panel
    frame(c, 1.12, .72, stony(SLATE, SLATE2, 7)); c.box((0, .01, -.33), (1.08, .11, .66), wood(CREAM, 0xE0D2B0, 6), .02); y = -.045
    c.lathe([(0, 0), (.10, 0), (.17, .20), (.17, .22), (0, .22)], RUST, (0, y, -.19), .012, sq=.42); c.torus((.20, y, -.075), .065, .021, RUST, axis=1); c.ball((0, y, -.215), (.27, .05, .026), RUST)
    c.ball((0, y - .012, .03), (.155, .062, .016), COCOA)
    for x in (-.09, 0, .09): c.line([(x, y, .07), (x + .035, y, .12), (x - .03, y, .19), (x + .02, y, .26)], .017, SLATE, .009)
@piece('panel_beans', 2.6, 1500, (2.55, 0, FL + 3.575, 0))
def _(c):   # new: a sprig of coffee, red cherries and two roasted beans
    frame(c, 1.12, .72, stony(SLATE, SLATE2, 7)); c.box((0, .01, -.33), (1.08, .11, .66), wood(CREAM, 0xE0D2B0, 6), .02); y = -.05
    c.line([(-.40, y, -.12), (-.12, y, .02), (.12, y, .06), (.40, y, .20)], .015, COCOA, .008)
    for x, z, a in ((-.28, .10, 62), (-.02, .19, 70), (.24, .24, 50), (-.10, -.13, -34), (.20, -.05, -30)):
        with c.at((x, y, z), ay=-a): c.ball((0, 0, 0), (.115, .022, .046), GREEN, .006); c.rod((-.09, -.021, 0), (.09, -.021, 0), .005, 0x7BA070)
    for x, z in ((-.20, -.05), (.06, .13), (.11, .0), (.33, .10)): c.ball((x, y - .01, z), .040, 0xB23A2C)
    for x, z, a in ((-.33, -.23, 25), (.36, -.20, -30)):
        with c.at((x, y, z), ay=a): c.ball((0, 0, 0), (.095, .05, .064), COCOA); c.line([(-.09, -.032, .0), (-.03, -.052, .010), (.03, -.052, -.010), (.09, -.032, 0)], .008, 0x2E1A10)
@piece('name', 3, 4200, (0, 0, FL + 3.58, 0))
def _(c):
    c.box((0, -.03, -.46), (3.78, .11, .92), CREAM, .05); c.box((0, -.07, -.39), (3.62, .12, .78), stony(SLATE, SLATE2, 5, .5), .05)
    c.text('COFFEE HOUSE', (0, -.14, 0), .285, CREAM, .035, 'slab')
@piece('snow', 6, 3000, (0, 0, 0, 0), vox=.0026)
def _(c):
    c.P(lambda x, y, z: rbox(x, y, z, (0, .26, FH + .11), (X2 + .16, .60, .075), .07) - .03 * noise(x, y, z * 0, 2.6), SNOW, (-X2 - .26, X2 + .26, -.42, .95, FH + .0, FH + .25), .03)
    for x, l in zip(np.arange(-X2 - .05, X2 + .1, .31), np.random.default_rng(5).uniform(.10, .30, 40)): c.rod((x, -.34, FH - .01), (x + .01, -.34, FH - .06 - l), .040, ICE, .012, k=.03)

# ---------------------------------------------------------------- windows and the doorway
def sash(c, w, h, panes, s):   # the white frame, both sides; its bottom middle on the origin
    y, t = .065, .19
    for g in (-1, 1): c.box((g * (w / 2 - .04), y, 0), (.10, t, h), CREAM, .025)
    c.box((0, y, 0), (w, t, .09), CREAM, .025); c.box((0, y, h - .08), (w, t, .09), CREAM, .025)
    for k in range(1, panes): c.box((w * (k / panes - .5), y + .005, .02), (.075, t - .05, h - .04), CREAM, .025)
def window(c, w, h, panes):
    s = stony(SLATE, SLATE2, 7); sash(c, w, h, panes, s); m = h * .58; c.box((0, .05, m - .04), (w, .13, .08), CREAM, .025)
    if panes < 3: c.box((0, .05, m), (.045, .06, h - m), CREAM, .018)
    for g in (-1, 1): c.box((g * (w / 2 + .05), -.03, -.02), (.12, .11, h + .08), s, .03)
    c.box((0, -.035, h - .01), (w + .22, .13, .17), s, .035); c.box((0, -.055, h + .14), (w + .28, .18, .05), s, .022)
    c.box((0, -.08, -.085), (w + .26, .22, .075), s, .03)
    c.P(lambda x, y, z: rbox(x, y, z, (0, -.10, .012), (w / 2 + .06, .075, .036), .034) - .014 * noise(x, y * 0, z * 0, 9), SNOW, (-w / 2 - .1, w / 2 + .1, -.20, -.01, -.03, .07), .02)
    c.box((0, -.03, -.74), (w + .16, .11, .68), s, .03); n = panes if panes > 2 else 1
    for k in range(n): q = (w - .06) / n; c.box((((k + .5) / n - .5) * w, -.075, -.64), (q - .10, .05, .46), wood(0x8499A8, SLATE, 7), .024, .006)
@piece('window_l', 3, 2600, ((LW[0] + LW[1]) / 2, 0, LW[2], 0))
def _(c): window(c, LW[1] - LW[0], LW[3] - LW[2], 2)
@piece('window_r', 3.4, 4200, ((RW[0] + RW[1]) / 2, 0, RW[2], 0))
def _(c): window(c, RW[1] - RW[0], RW[3] - RW[2], 3)
@piece('doorcase', 3, 1500, (DX, 0, FL, 0))
def _(c):
    s = stony(SLATE, SLATE2, 7); w, h = DR[1] - DR[0], TRAN[3] - FL
    for g in (-1, 1): c.box((g * (w / 2 + .05), .03, -.01), (.10, .25, h + .04), s, .025)
    c.box((0, -.02, h - .01), (w + .22, .15, .17), s, .035); c.box((0, .05, 2.145), (w + .04, .21, .085), s, .02)
    for g in (-1, 1): c.box((g * (w / 2 - .03), .07, 2.2), (.07, .17, .27), CREAM, .02)
    c.box((0, .07, 2.40), (w, .17, .07), CREAM, .02)
@piece('door', 2, 3000, (DX, T / 2, FL, 0), vox=.0026)
def _(c):   # shut; build() hangs it on its hinge
    w, h = .96, 2.11; r = grain(RUST, RUST2, 2, 26, .5)
    for g in (-1, 1): c.box((g * (w / 2 - .06), 0, .005), (.125, .062, h - .005), r, .018)
    for z, t in ((.005, .22), (.78, .13), (h - .13, .13)): c.box((0, 0, z), (w - .02, .060, t), r, .018)
    c.box((0, 0, .15), (w - .16, .030, .70), RUST2, .01); c.box((0, 0, .27), (w - .36, .068, .46), r, .026)
    c.box((0, -.031, .035), (w - .14, .014, .12), wood(BRASS, 0x9C6E2C, 20), .006)
    for y in (-1, 1): c.box((w / 2 - .08, y * .034, .90), (.065, .014, .24), BRASS, .006); c.rod((w / 2 - .08, y * .03, 1.03), (w / 2 - .08, y * .075, 1.03), .012, BRASS); c.ball((w / 2 - .08, y * .088, 1.03), (.034, .026, .034), BRASS)
    for g in (-1, 1): c.rod((g * .17, -.030, 1.66), (g * .17, -.030, 1.63), .006, IRON)
    c.box((0, -.022, 1.50), (.44, .024, .135), CREAM, .010); c.text('WELCOME', (0, -.036, 1.567), .052, SLATE2, .008)

# ---------------------------------------------------------------- signs, neon and lamps
NX, NZ, NY = (RW[0] + RW[1]) / 2, FL + 1.75, T + .14
RED, PINK, AMBER, LAMP = ('CafeNeonRed', 0xFF4A38, 2.4), ('CafeNeonPink', 0xFFD9CC, 1.7), ('CafeNeonAmber', 0xFFC24A, 2.0), ('CafeLamp', 0xFFD79A, 2.4)
@glows(*RED, 2, 1300, (NX, NY, NZ, 0))
def _(c): c.line([(.78 * math.cos(a), 0, .42 * math.sin(a)) for a in np.linspace(0, tau, 33)], .017, 0, n=2)
@glows(*PINK, 1.6, 2600, (NX, NY, NZ + .13, 0))
def _(c): c.text('CAPPUCCINO', (0, 0, 0), .115, 0, .014)
@glows(*AMBER, 1.2, 1300, (NX, NY, NZ - .16, 0))
def _(c):   # a cup in bent tube
    r = .012; c.line([(-.15, 0, .09), (-.14, 0, .0), (-.08, 0, -.08), (.08, 0, -.08), (.14, 0, .0), (.15, 0, .09), (.0, 0, .092), (-.15, 0, .09)], r, 0); c.line([(.145, 0, .06), (.22, 0, .055), (.21, 0, -.02), (.125, 0, -.03)], r, 0); c.line([(-.20, 0, -.125), (0, 0, -.14), (.20, 0, -.125)], r, 0)
    for x in (-.05, .05): c.line([(x, 0, .12), (x + .02, 0, .15), (x - .015, 0, .18), (x + .01, 0, .21)], .010, 0)
@piece('neon_frame', 1.8, 500, (NX, NY, NZ, 0))
def _(c):
    for g in (-1, 1):
        c.rod((g * .5, .0, .33), (g * .5, 0, RW[3] - NZ - .02), .009, IRON); c.box((g * .5, 0, .30), (.05, .06, .05), IRON, .012); c.box((g * .5, 0, -.36), (.05, .06, .05), IRON, .012)
    c.rod((-.5, .022, -.33), (.5, .022, -.33), .010, IRON); c.rod((-.5, .022, .32), (.5, .022, .32), .010, IRON); c.rod((0, .022, -.33), (0, .022, .32), .010, IRON); c.rod((-.62, .022, .13), (.62, .022, .13), .010, IRON)
OX, OZ = (LW[0] + LW[1]) / 2, FL + 1.12
@piece('open_board', 1.6, 500, (OX, T + .13, OZ, 0))
def _(c):
    c.box((0, 0, -.14), (.68, .045, .28), 0x2C2A2C, .018)
    for g in (-1, 1): c.rod((g * .26, 0, .13), (g * .26, 0, LW[3] - OZ - .02), .007, IRON)
@glows(*RED, 1.2, 700, (OX, T + .10, OZ, 0))
def _(c): c.text('OPEN', (0, 0, 0), .15, 0, .014)
BX, BY, BZ0, BZ1 = -X2 + .14, -.62, FL + 2.0, FL + 4.15
@piece('blade', 2.4, 2200, (BX, BY, BZ0, 0))
def _(c):   # the sign out over the sidewalk; new: a cup of coffee standing on it
    h = BZ1 - BZ0; b = wood(MAROON, 0x431A18, 6); c.box((0, 0, 0), (.15, .74, h), b, .05); c.box((0, 0, -.03), (.17, .50, .09), b, .035)
    for z in (.22, h - .22): c.rod((0, .34, z), (0, .60, z), .030, IRON); c.ball((0, .52, z), (.07, .035, .07), IRON)
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, h + .025), (.085, .36, .045), .043) - .014 * noise(x * 0, y, z * 0, 9), SNOW, (-.11, .11, -.40, .40, h - .03, h + .09), .02)
    c.cup((0, 0, h + .045), .155, .20, CREAM, .022, .095, fill=COCOA, level=.88); c.torus((0, -.175, h + .15), .055, .019, CREAM, axis=0); c.torus((0, 0, h + .185), .140, .010, RUST); c.ball((0, 0, h + .045), (.18, .18, .022), CREAM)
    for x, y in ((-.03, -.05), (.03, .05)): c.line([(x, y, h + .22), (x, y + .035, h + .28), (x, y - .03, h + .34), (x, y + .015, h + .40)], .020, 0xF4F1EA, .010)
for g_ in (-1, 1):
    @glows(*RED, 2, 3000, (BX + g_ * .083, BY, BZ0, g_ * 90))
    def _(c):
        for i, ch in enumerate('COFFEE'): c.text(ch, (0, 0, BZ1 - BZ0 - .28 - i * .32), .235, 0, .018)
    @glows(*PINK, 2.4, 900, (BX + g_ * .080, BY, BZ0, g_ * 90))
    def _(c):
        h = BZ1 - BZ0; a, b, r = .31, .07, .06
        for p, q in (((-a, b + r), (-a, h - b - r)), ((a, b + r), (a, h - b - r)), ((-a + r, b), (a - r, b)), ((-a + r, h - b), (a - r, h - b))): c.rod((p[0], 0, p[1]), (q[0], 0, q[1]), .015, 0)
        for x, z in ((-a, b), (a, b), (-a, h - b), (a, h - b)): i, j = -np.sign(x), 1 if z < 1 else -1; c.line([(x, 0, z + j * r), (x + i * r * .3, 0, z + j * r * .3), (x + i * r, 0, z)], .015, 0)
GOOSE = [(x, 0, FH - .45, 0) for x in (-1.2, 1.2)]
@piece('gooseneck', 1.6, 900, *GOOSE)
def _(c):
    c.box((0, -.11, -.07), (.09, .07, .15), IRON, .025); c.line([(0, -.12, .0), (0, -.24, .11), (0, -.38, .13), (0, -.44, .07)], .018, IRON, n=6)
    c.lathe([(0, .09), (.04, .09), (.06, .05), (.17, -.05), (.175, -.07), (.15, -.06), (.05, .02), (0, .02)], GREEN2, (0, -.44, 0), .010); c.torus((0, -.44, -.065), .172, .012, CREAM)
@glows(*LAMP, 1.2, 160, *GOOSE)
def _(c): c.ball((0, -.44, -.035), (.075, .075, .06), 0)
HOOKS = (-X2 + .16, -1.75, -.35, 1.45, X2 - .16)     # string lights, swagged from pilaster to pilaster
def cord():
    for a, b in zip(HOOKS, HOOKS[1:]):
        n = round((b - a) / .36)
        for i in range(n): t = (i + .5) / n; yield a + (b - a) * t, FL + 2.76 - .13 * 4 * t * (1 - t)
@piece('cord', 4, 900, (0, -.20, 0, 0), vox=.0026)
def _(c):
    for a, b in zip(HOOKS, HOOKS[1:]): c.line([(a + (b - a) * t, 0, FL + 2.76 - .13 * 4 * t * (1 - t)) for t in np.linspace(0, 1, 9)], .013, IRON, n=2)
    for x in HOOKS: c.ball((x, .02, FL + 2.765), (.028, .05, .028), IRON)
@piece('socket', 1.1, 60, *[(x, -.20, z, 0) for x, z in cord()])
def _(c): c.cyl((0, 0, -.045), .019, .05, IRON, .005)
@glows('CafeBulb', 0xFFC873, 2.2, 1.1, 90, *[(x, -.20, z, 0) for x, z in cord()])
def _(c): c.ball((0, 0, -.075), (.031, .031, .040), 0)

# ---------------------------------------------------------------- on the sidewalk
@piece('bench', 2.4, 2600, (1.6, -.55, 0, 0), block=True)
def _(c):
    w = 1.5; g = wood(GREEN, GREEN2, 9, .5)
    for k in range(3): c.box((0, -.15 + k * .14, .43), (w, .125, .05), g, .022)
    with c.at((0, .20, .50), ax=-8):
        for k in range(3): c.box((0, 0, .06 + k * .135), (w, .042, .11), g, .02)
    for x in (-.64, .64):
        c.line([(x, -.20, .0), (x, -.18, .20), (x, -.17, .42)], .030, IRON, .024); c.line([(x, .27, 0), (x, .20, .30), (x, .23, .60), (x, .29, .97)], .030, IRON, .022); c.rod((x, -.18, .40), (x, .22, .40), .024, IRON)
        c.line([(x, .22, .66), (x, .0, .70), (x, -.20, .67), (x, -.22, .60), (x, -.17, .57)], .024, IRON); c.line([(x, -.20, .60), (x, -.20, .5), (x, -.17, .43)], .020, IRON)
    c.P(lambda x, y, z: ell(x, y, z, (-.30, -.01, .485), (.36, .17, .055)) - .010 * noise(x, y, z, 14), SNOW, (-.70, .10, -.2, .18, .45, .56), .02)
    c.rod((-.62, .285, .955), (.62, .285, .955), .028, SNOW, k=.02)
@piece('cat', 1.4, 1500, (2.03, -.56, .485, -12))
def _(c):   # new: June's tabby, asleep on a folded blanket
    f = lambda x, y, z: mix(paint(len(x), 0xC98A4A), 0x8E5526, .8 * ss(np.sin(np.arctan2(y, x) * 9 + 2 * z * 20), .35, .8) * ss(z, .06, .1)); b = check(0x8E2F2A, CREAM, .07)
    c.box((0, 0, -.005), (.50, .32, .045), b, .02); c.box((.0, .0, .035), (.47, .30, .03), b, .014)
    c.ball((.02, .02, .125), (.185, .125, .082), f, .02); c.ball((-.13, -.05, .115), (.072, .066, .062), f, .012)
    for x in (-.165, -.10): c.lathe([(0, 0), (.022, 0), (.003, .045), (0, .045)], 0x8E5526, (x, -.03, .160), .003)
    c.line([(.18, .02, .09), (.16, -.09, .085), (.03, -.135, .085), (-.05, -.13, .085)], .026, f, .017); c.ball((-.145, -.112, .10), (.028, .014, .02), 0xF0DFC0, .008); c.ball((-.145, -.124, .110), (.008, .006, .006), 0xC46A5A)
    for x in (-.175, -.112): c.line([(x - .014, -.107, .124), (x, -.112, .119), (x + .014, -.107, .124)], .0035, 0x3A2010)
@piece('aboard', 1.7, 1700, (-2.55, -1.05, 0, -8), block=True)
def _(c):
    w = grain(0x8A5C38, 0x5E3A20, 2, 40, .5)
    for g in (-1, 1):
        with c.at((0, g * .20, 0), ax=g * 12.5):
            for x in (-.27, .27): c.box((x, 0, 0), (.055, .045, .88), w, .014)
            c.box((0, 0, .10), (.56, .045, .055), w, .014); c.box((0, 0, .82), (.60, .05, .065), w, .018); c.box((0, 0, .13), (.52, .022, .72), 0x34393A, .006)
    with c.at((0, -.20, 0), ax=-12.5):
        for t, z, s, q in (('HOT', .765, .062, CREAM), ('COFFEE', .675, .062, CREAM), ('COME IN', .215, .044, 0xE9C46A)): c.text(t, (0, -.012, z), s, q, .007)
        c.lathe([(0, 0), (.055, 0), (.10, .12), (0, .12)], CREAM, (0, -.012, .33), .005, sq=.12); c.torus((.118, -.012, .40), .034, .010, CREAM, axis=1); c.box((0, -.012, .305), (.26, .014, .018), CREAM, .006)
        for x in (-.045, 0, .045): c.line([(x, -.013, .485), (x + .014, -.013, .52), (x - .012, -.013, .56), (x + .008, -.013, .60)], .0075, 0xE9C46A)
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, .885), (.29, .055, .03)), SNOW, (-.3, .3, -.06, .06, .85, .92), .015)
def sack(c, at, yaw, s=1.0, label=None):
    with c.at(at, az=yaw):
        b = lambda x, y, z: mix(mix(paint(len(x), BURLAP), 0x8E6E42, .35 * ss(np.sin(x * 190) * np.sin(z * 190), 0, .8)), 0x8E6E42, .3 * ss(noise(x, y, z, 16), 0, 1))
        c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .21 * s), (.20 * s, .145 * s, .21 * s), .12 * s) - .014 * noise(x, y, z, 13), b, (-.24 * s, .24 * s, -.18 * s, .18 * s, 0, .45 * s), .01)
        c.lathe([(0, .38 * s), (.10 * s, .38 * s), (.045 * s, .45 * s), (.09 * s, .53 * s), (0, .51 * s)], b, r=.012, ribs=9, rib=.012, k=.02); c.torus((0, 0, .45 * s), .055 * s, .013, 0x7E3C1E)
        if label: c.text(label, (0, -.150 * s, .22 * s), .060 * s, COCOA, .020)
@piece('sacks', 1.8, 1900, (-2.42, -.33, 0, 0), block=True)
def _(c):   # new: this morning's beans, just dropped off
    sack(c, (-.13, .02, 0), 14, 1.0, 'BEANS'); sack(c, (.22, -.03, 0), -18, .82); c.ball((-.13, .02, .53), (.09, .08, .03), SNOW, .02); c.ball((.22, -.03, .43), (.08, .07, .028), SNOW, .02)
    for x, y in ((.02, -.24), (.08, -.20), (.05, -.29), (.36, -.22)): c.ball((x, y, .012), (.020, .014, .012), COCOA, .004)
@piece('planter', 1.7, 2600, (-X2 + .35, -.42, 0, 0), block=True)
def _(c):
    t = wood(0xB4663E, 0x8E4A2C, 12, .5); c.lathe([(0, 0), (.145, 0), (.19, .30), (.215, .30), (.215, .38), (.18, .38), (.17, .32), (0, .32)], t, r=.010); c.ball((0, 0, .33), (.17, .17, .04), COCOA)
    rng = np.random.default_rng(8)
    for i in range(150):
        u, a = rng.uniform(-.45, 1), rng.uniform(0, tau); r = math.sqrt(1 - u * u); n = np.array((r * math.cos(a), r * math.sin(a), u)); p = np.array((0, 0, .60)) + n * .16; q = np.array((0, 0, .60)) + n * rng.uniform(.215, .265); c.rod(tuple(p), tuple(q), .022, (GREEN, GREEN2, 0x55825A)[i % 3], .009, k=.006)
    c.ball((0, 0, .60), .19, GREEN2)
    for i in range(12): a = i * 2.4; u = -.2 + .07 * i; r = math.sqrt(1 - u * u); c.ball((.245 * r * math.cos(a), .245 * r * math.sin(a), .60 + .245 * u), .022, 0xC2362C)
    c.ball((0, .01, .82), (.15, .15, .05), SNOW, .03)

DRIFTS = [(g * (X2 + .3), D * t, 0, 90 * g) for g in (-1, 1) for t in (.3, .75)] + [(2 * X2 * t, D + .3, 0, 180) for t in (-.25, .25)]
@piece('drift', 3, 260, *DRIFTS)
def _(c):   # snow blown against the sides and the back
    c.P(lambda x, y, z: ell(x, y, z, (0, .05, -.02), (.80, .40, .20)) - .03 * noise(x, y, z * 0, 6), SNOW, (-.9, .9, -.45, .5, -.08, .24), .03)
def solids(): return boxes('CafeDrifts-colonly', [(x, y, -.05, *((.62, 1.4) if x_ else (1.4, .62)), .19) for x, y, _z, a in DRIFTS for x_ in [a % 180]])
VIEWS = {'front': ((.3, -7.6, 2.4), (0, 0, 2.4)), 'left': ((-5.8, -5.0, 2.2), (-.5, 1, 2.0)), 'right': ((6.0, -5.0, 2.4), (.5, 1, 2.0)), 'door': ((-1.0, -2.6, 1.7), (-1.1, 0, 1.4)), 'sign': ((.6, -3.4, 3.4), (0, 0, 3.9)),
    'bench': ((1.8, -2.4, 1.5), (1.6, 0, 1.0)), 'blade': ((-1.6, -2.6, 2.8), (-3.4, -.3, 3.5)), 'walk': ((-2.2, -2.6, 1.3), (-2.6, -.3, .5)), 'back': ((6, 14, 4), (0, 5, 2))}
if __name__ == '__main__':
    OUTSIDE.build('clay_cafe', solids=solids, door=((DR[0] + .02, T / 2, FL), (DR[0] + .13, T / 2 - .008, FL + .90), (DR[1] - .13, T / 2 + .008, FL + 1.99), (DR[0] + .02, T / 2 - .04, FL), (DR[1] - .02, T / 2 + .04, FL + 2.11)), views=VIEWS)
