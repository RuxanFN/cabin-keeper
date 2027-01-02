"""
The valley train's coach in clay, with windows you see through and an inside to ride in (the intro cutscene, godot/scripts/arrival.gd). The outside follows
build_train.py's carriage (charcoal, brass lines, the same roof and platforms); its trucks' wheels stay that model's own.
Blender's axes: the rails' top is z 0, the coach's middle y 0, its front +Y (Godot -Z, as valley_train.glb), its right side +X.
    blender -b --factory-startup --python blender/build_coach.py -- [--out dir] [--preview prefix --only a,b --views aisle]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

FL, EV, W, PITCH = 1.10, 3.22, 1.14, 1.16                # floor, eaves, the body's half width, one window's length of it
END, PLAT, Z0, Z1, HW = 3.48, 4.25, 1.88, 2.86, .45      # the side walls' half length, the platforms' ends, a window's sill, top and half width
WINS = [-2.9 + PITCH * i for i in range(6)]
SHOP = Shop('Coach'); piece, glows = SHOP.piece, SHOP.glows
COAL, COAL2, HONEY, HONEY2, PLUSH, PLUSH2 = 0x474149, 0x322D34, 0xA8703F, 0x80502B, 0x35604F, 0x24463A
arch = lambda x: EV - .06 + .44 * (1 - (x / 1.30) ** 2)
coal, dark, honey, plush = wood(COAL, COAL2, 5, .3), wood(COAL2, 0x262229, 5, .3), grain(HONEY, HONEY2, 2, 40, .5), wood(PLUSH, PLUSH2, 9, .45)

@piece('bay', 2.6, 3400, *[(g * W, y, 0, 90 * g) for g in (1, -1) for y in WINS], vox=.0026, hide=lambda x, y, z, n: np.abs(n[:, 0]) > .95)
def _(c):   # one window's length of a side: -Y looks out. Charcoal panels and brass outside, honey boards inside
    f = PITCH / 2
    def d(x, y, z):
        w = np.maximum(np.maximum(np.abs(x) - f - .01, np.abs(y - .035) - .035), np.maximum(FL - z, z - EV)); hole = np.maximum(np.abs(x) - HW, np.maximum(Z0 - z, z - Z1)); groove = .010 * (1 - ss(np.abs((x / .116) % 1 - .5) * .116, .003, .012)) * (y > .04) * (z < Z0 - .1)
        return smax(w + groove, -hole, .012)
    c.P(d, lambda x, y, z: np.where((y > .035)[:, None], honey(x, y, z), coal(x, y, z)), (-f, f, -.005, .075, FL, EV), .004)
    for g in (-1, 1): c.box((g * f / 2, -.012, FL + .20), (f - .12, .030, .52), dark, .02); c.box((g * f / 2, -.026, FL + .26), (f - .24, .022, .40), coal, .03)
    for y, col in ((-.022, dark), (.082, honey)):   # the casing, both sides
        for g in (-1, 1): c.box((g * (HW + .035), y, Z0 - .05), (.08, .035, Z1 - Z0 + .11), col, .012)
        c.box((0, y, Z1), (2 * HW + .15, .035, .07), col, .012); c.box((0, y + (.012 if y > 0 else -.012), Z0 - .07), (2 * HW + .18, .075, .06), col, .014)
    for g in (-1, 1): c.box((g * (HW - .012), .03, Z0), (.026, .035, Z1 - Z0), COAL2, .006)
    c.box((0, .03, Z1 - .25), (2 * HW, .030, .026), COAL2, .006); c.box((0, .03, Z0), (2 * HW, .035, .024), COAL2, .006)
    for z in (Z0 - .115, Z1 + .10): c.box((0, -.012, z), (PITCH, .030, .024), BRASS, .006)
    c.box((0, -.016, FL), (PITCH, .036, .14), dark, .01); c.box((0, -.016, EV - .11), (PITCH, .05, .11), dark, .012); c.box((0, .085, FL), (PITCH, .03, .13), HONEY2, .01); c.box((0, .085, EV - .16), (PITCH, .04, .07), HONEY2, .012)
@piece('snowsill', 1.4, 260, *[(g * (W + .02), y, Z0 - .012, 90 * g) for g in (1, -1) for y in WINS])
def _(c): c.ball((0, -.045, 0), (HW * .98, .035, .040), snowy, .02); c.ball((-.2, -.04, .012), (.16, .035, .045), snowy, .02)
@piece('wallend', 2.6, 5200, (0, END, 0, 180), (0, -END, 0, 0), vox=.0026)
def _(c):   # an end wall, -Y looks out: the doorway, a small window each side of it
    def d(x, y, z):
        w = np.maximum(np.maximum(np.abs(x) - W, np.abs(y - .035) - .035), np.maximum(FL - z, z - arch(x))); hole = np.minimum(np.maximum(np.abs(x) - .36, z - 3.0), np.maximum(np.abs(np.abs(x) - .75) - .17, np.maximum(Z0 + .10 - z, z - 2.74)))
        return smax(w + .010 * (1 - ss(np.abs((x / .116) % 1 - .5) * .116, .003, .012)) * (y > .04) * (z < Z0 + .05), -hole, .012)
    c.P(d, lambda x, y, z: np.where((y > .035)[:, None], honey(x, y, z), coal(x, y, z)), (-W, W, -.005, .075, FL, EV + .40), .004)
    for y, col in ((-.022, dark), (.082, honey)):
        for g in (-1, 1): c.box((g * .40, y, FL), (.08, .04, 1.94), col, .012); [c.box((g * .75 + s * .19, y, Z0 + .05), (.05, .03, .87), col, .01) for s in (-1, 1)]; [c.box((g * .75, y, z), (.42, .035, .05), col, .01) for z in (Z0 + .05, 2.74)]
        c.box((0, y, 3.0), (.90, .045, .08), col, .012)
    for g in (-1, 1): c.box((g * (W - .03), -.01, FL), (.09, .09, EV - FL), dark, .015); c.box((g * .77, -.014, FL + .18), (.54, .028, .50), dark, .02)
def door_(c, y=0):
    for g in (-1, 1): c.box((g * .31, y, 0), (.10, .045, 1.88), honey, .015)
    for z, t in ((0, .20), (.72, .14), (1.76, .12)): c.box((0, y, z), (.70, .045, t), honey, .015)
    c.box((0, y, .15), (.54, .025, .62), HONEY2, .01); c.box((0, y, .24), (.40, .040, .42), honey, .03)
    for q in (-.045, .045): c.ball((.27, y + q, .92), .030, BRASS); c.rod((-.22, y + q * .7, .82), (.22, y + q * .7, .82), .012, BRASS)
piece('door', 1.7, 1600, (0, END - .115, FL + .015, 180))(door_)     # the front one slides aside (arrival.gd)
piece('backdoor', 1.7, 1600, (0, -END + .115, FL + .015, 0))(door_)
@piece('floor', 2.8, 1500, *[(0, y, 0, 0) for y in WINS], vox=.0028, hide=lambda x, y, z, n: np.abs(n[:, 1]) > .95)
def _(c):
    def col(x, y, z): q = honey(x, y, z); q = mix(mix(q, HONEY2, .55), 0x3E2616, .8 * (1 - ss(np.abs((x / .13) % 1 - .5) * .13, .003, .009))); r = np.abs(x); return np.where((r < .235)[:, None], mix(paint(len(x), 0x8E2F2C), 0x6E2220, .5 * hash2(np.floor(x / .02), np.floor(y / .02))), np.where((r < .27)[:, None], rgb(0xD9A84E), q))
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - W + .01, np.abs(y) - PITCH / 2), np.maximum(z - FL - .014 * (np.abs(x) < .27), FL - .14 - z)), of(col), (-W, W, -PITCH / 2, PITCH / 2, FL - .14, FL + .02), .004)
@piece('ceiling', 2.8, 2500, *[(0, y, 0, 0) for y in WINS], vox=.0028, hide=lambda x, y, z, n: np.abs(n[:, 1]) > .95)
def _(c):   # cream boards on the arch
    a = lambda x: arch(x) - .03
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(z - a(x)) - .022 + .008 * (1 - ss(np.abs((x / .14) % 1 - .5) * .14, .003, .012)), np.abs(y) - PITCH / 2), np.abs(x) - W + .01), wood(0xEADFC4, 0xD8C9A6, 5, .4), (-W, W, -PITCH / 2, PITCH / 2, EV - .1, EV + .40), .004)
@piece('rib', 2.2, 1800, *[(0, WINS[0] + PITCH * (i - .5), 0, 0) for i in range(7)], vox=.0028)
def _(c): c.P(lambda x, y, z: soft([np.abs(z - arch(x) + .075) - .035, np.abs(y) - .035, np.abs(x) - W + .05], .008), honey, (-W, W, -.04, .04, EV - .15, EV + .40), .008)   # one timber over the joint: as two halves, one on each length, they left a ragged gap
@piece('bench', 2.0, 2600, *[(g * .63, y - .30, FL, 0) for g in (1, -1) for y in WINS], vox=.0026)
def _(c):   # looks forward (+Y): plush in a honey frame, a brass grip at the aisle
    b = lambda z: -.13 - .16 * (z - .40)
    c.box((0, .08, .30), (.86, .50, .10), honey, .02); c.box((0, .10, .38), (.82, .48, .12), plush, .05); [c.ball((x, .30, .455), (.12, .08, .035), plush, .06) for x in (-.27, 0, .27)]
    c.P(lambda x, y, z: soft([np.abs(x) - .40, np.abs(y - b(z)) - .055 + .018 * (1 - ss(np.hypot((np.abs(x) - .17), (z - .66) % .2 - .1), .01, .06)), np.abs(z - .74) - .34], .03), plush, (-.41, .41, -.30, -.02, .40, 1.10), .01)
    for g in (-1, 1): c.line([(g * .425, .28, 0), (g * .425, .30, .34), (g * .425, .22, .60), (g * .425, .02, .62)], .026, honey); c.line([(g * .425, -.10, 0), (g * .425, b(.5), .5), (g * .425, b(1.12), 1.12)], .030, honey)
    c.rod((-.425, b(1.12), 1.12), (.425, b(1.12), 1.12), .032, honey); c.P(lambda x, y, z: soft([np.abs(x) - .41, np.abs(y - b(z) + .068) - .020, np.abs(z - .75) - .33], .010), honey, (-.42, .42, -.38, -.06, .41, 1.09), .008);   # leans with the plush, or the plush came through it
    [c.line([(s * .37, b(1.12), 1.13), (s * .40, b(1.12), 1.20), (s * .44, b(1.12), 1.13)], .014, BRASS) for s in (-1, 1)]
def curtain_(c):   # tied back at the sides, a pelmet over them
    for g in (-1, 1): c.P(lambda x, y, z, g=g: soft([np.abs(x - g * (HW + .02 - .10 * ss(z, .28, .95))) - .035 - .085 * ss(np.abs(z - .28), .02, .75), np.abs(y) - .016 - .010 * np.sin(x * 95), np.abs(z - .46) - .52], .010), wood(0xA33A32, 0x7A2622, 20, .4), (min(g * .22, g * .56), max(g * .22, g * .56), -.04, .04, -.08, 1.0), .003); c.torus((g * (HW + .02), 0, .28), .045, .012, BRASS, axis=2)
    c.rod((-HW - .10, 0, .985), (HW + .10, 0, .985), .012, BRASS)
piece('curtain', 1.6, 900, *[(g * (W - .125), y, Z0, 90 * g) for g in (1, -1) for y in WINS])(curtain_)
@piece('rack', 2.6, 2000, *[(g * W, y, 0, 90 * g) for g in (1, -1) for y in WINS])
def _(c):   # a brass luggage rack over the window
    for k in range(5): c.rod((-PITCH / 2, .12 + k * .06, 3.075), (PITCH / 2, .12 + k * .06, 3.075), .008, BRASS)
    c.rod((-PITCH / 2, .37, 3.12), (PITCH / 2, .37, 3.12), .012, BRASS); c.line([(.50, .08, 2.93), (.50, .22, 2.99), (.50, .37, 3.09), (.50, .37, 3.13)], .014, BRASS)
BAGX, BAGZ = W - .235, 3.084   # on the rack's rods, between the wall and the front rail (.358 from W): deeper, or turned, they went through it
@piece('bags', 1.8, 1400, (BAGX, .56, BAGZ, -90), (-BAGX, -1.72, BAGZ, 90), (-BAGX, 1.80, BAGZ, 90), vox=.0028)
def _(c): q = wood(0x9A6238, 0x6E4023, 9, .5); c.box((0, 0, 0), (.62, .21, .17), q, .03); [c.box((x, 0, 0), (.045, .22, .176), 0x4A2E1C, .008) for x in (-.18, .18)]; c.line([(-.07, -.105, .09), (0, -.135, .085), (.07, -.105, .09)], .010, 0x4A2E1C)
LAMPS = [(0, y, 3.55, 0) for y in (-2.32, 0, 2.32)]
piece('lamp', 1.2, 900, *LAMPS)(lambda c: (c.lathe([(0, 0), (.09, 0), (.07, -.03), (0, -.03)], BRASS, r=.006), c.rod((0, 0, 0), (0, 0, -.16), .012, BRASS), c.lathe([(0, -.14), (.05, -.14), (.125, -.24), (.125, -.255), (.04, -.165), (0, -.16)], BRASS, r=.006)))
glows('CoachLamp', 0xFFCE85, 1.9, 1.2, 160, *LAMPS)(lambda c: c.ball((0, 0, -.235), (.075, .075, .06), 0))
@piece('garland', 2.2, 2200, (0, END - .10, 3.03, 0), (0, -END + .10, 3.03, 180))
def _(c):   # over each door, inside
    rng = np.random.default_rng(8)
    for i in range(80): t = i / 79 * 2 - 1; p = (t * .52, 0, .06 - .14 * (1 - t * t)); a = rng.uniform(0, tau); c.rod(p, (p[0] + rng.uniform(-.05, .05), .05 * math.cos(a) - .01, p[2] + .055 * math.sin(a)), .019, (GREEN, GREEN2, GREEN3)[i % 3], .007, k=.005)
    [c.ball((s * .06, -.06, -.06), (.055, .022, .04), 0xB0302A) for s in (-1, 1)]; c.ball((0, -.07, -.06), .024, 0xB0302A)
# ---------------------------------------------------------------- the roof, from outside, and the raised deck along it
@piece('roof', 4.6, 3000, *[(0, y, 0, 0) for y in (-3.225, -1.075, 1.075, 3.225)], vox=.0026, hide=lambda x, y, z, n: (np.abs(n[:, 1]) > .95) & (np.abs(y) > 1.06))
def _(c):
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(z - arch(x) - .045) - .035, np.abs(x) - 1.30), np.abs(y) - 1.08), 0x413B44, (-1.30, 1.30, -1.08, 1.08, EV - .10, EV + .48), .01)
    c.P(lambda x, y, z: smax(np.abs(z - arch(x) - .13 - .02 * np.sin(x * 6 + 1) - .015 * np.sin(y * tau / 2.15 * 2)) - .075, np.maximum(np.abs(np.abs(x) - .915) - .465 - .025 * np.sin(y * tau / 2.15 * 3), np.abs(y) - 1.14), .05), snowy, (-1.45, 1.45, -1.17, 1.17, EV - .16, EV + .60), .03)   # and each length runs into the next: end to end, their rounded ends drew a line across   # out over the eaves' edge: short of it, it thinned into the roof in black scribbles
@piece('deck', 4.6, 3400, (0, -1.65, 0, 0), (0, 1.65, 0, 180), vox=.0026, hide=lambda x, y, z, n: y > 1.64)
def _(c):
    c.box((0, 0, EV + .42), (.92, 3.30, .24), dark, .02); c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(z - EV - .73 + .18 * x * x) - .03, np.abs(x) - .62), np.abs(y - 0) - 1.78 * (y < 0) - 1.66 * (y >= 0)), 0x413B44, (-.62, .62, -1.78, 1.65, EV + .55, EV + .78), .01)
    c.P(lambda x, y, z: smax(np.abs(z - EV - .80 + .22 * x * x - .02 * np.sin(y * 5)) - .06, np.maximum(np.abs(x) - .55 - .03 * np.sin(y * 7), -y - 1.72), .06), snowy, (-.62, .62, -1.78, 1.65, EV + .60, EV + .95), .03)
    for g in (-1, 1): [c.box((g * .455, y, EV + .46), (.03, .66, .17), COAL, .012) for y in (-1.2, -.4, .4, 1.2)]
glows('CoachWindow', 0xE8932F, .9, 2, 12, *[(g * .474, y + h, EV + .48, 90) for g in (-1, 1) for h in (-1.65, 1.65) for y in (-1.2, -.4, .4, 1.2)])(lambda c: c.box((0, 0, 0), (.58, .012, .13), 0, .004))
piece('stove', 1.6, 600, (-.80, 1.9, 3.36, 0))(lambda c: (c.lathe([(0, 0), (.085, 0), (.085, .82), (.10, .83), (0, .84)], 0x575159, r=.006), c.lathe([(0, .90), (.17, .90), (.05, 1.0), (0, 1.01)], 0x413B44, r=.006), [c.rod((.07 * math.cos(a), .07 * math.sin(a), .8), (.09 * math.cos(a), .09 * math.sin(a), .92), .010, IRON) for a in (0, 2.1, 4.2)], c.torus((0, 0, .06), .11, .04, snowy, k=.03)))
# ---------------------------------------------------------------- the platforms at its ends, and under the floor
@piece('platform', 2.8, 4600, (0, END, 0, 180), (0, -END, 0, 0), vox=.0026)
def _(c):   # -Y looks out of the end: boards, two steps each side, posts, brass rails
    D_ = PLAT - END; q = wood(0x6B4630, 0x4A2F20, 8, .5); c.box((0, -D_ / 2, FL - .10), (1.40, D_, .06), dark, .015)
    for k in range(6): c.box((0, -.07 - k * .127, FL - .05), (2 * W + .04 if k in (0, 5) else 1.42, .118, .052), q, .012)   # a stairwell each side
    c.box((0, -D_ + .01, FL - .18), (2.0, .06, .19), wood(0x84282A, 0x5E1C1E), .015); c.box((0, -D_ - .04, FL - .28), (.18, .26, .16), IRON, .02)
    for g in (-1, 1):
        for z, x, w in ((.80, .84, .28), (.50, 1.10, .28)): c.box((g * x, -.39, z), (w, .46, .05), q, .012); c.box((g * (x + w / 2), -.39, z - .005), (.025, .47, .06), IRON, .008); c.box((g * (x - w / 2 + .01), -.39, z), (.02, .46, .27), dark, .008)
        for y in (-.155, -.63): c.box((g * .97, y, .50), (.54, .025, .56), dark, .01)
        c.rod((g * 1.08, -D_ + .06, FL), (g * 1.08, -D_ + .06, arch(1.08)), .030, 0x413B44); c.line([(g * 1.08, -D_ + .06, 1.95), (g * .46, -D_ + .06, 1.95), (g * .42, -D_ + .06, 1.90), (g * .42, -D_ + .06, FL)], .024, BRASS); c.box((g * .75, -D_ + .06, 1.24), (.66, .02, .025), IRON, .006)
        for i in range(4): c.rod((g * (.53 + .13 * i), -D_ + .06, FL), (g * (.53 + .13 * i), -D_ + .06, 1.95), .012, 0x575159)
        c.line([(g * 1.10, -.02, FL + .30), (g * 1.10, -.09, FL + .34), (g * 1.10, -.09, 2.30), (g * 1.10, -.02, 2.34)], .014, BRASS)
    with c.at((.56, -.14, 2.80)): c.box((0, .05, .12), (.05, .10, .03), BRASS, .008); c.lathe([(0, -.13), (.06, -.13), (.075, -.10), (.075, -.09), (0, -.09)], BRASS, r=.004); c.lathe([(0, .06), (.09, .06), (.03, .13), (0, .14)], BRASS, r=.004)
glows('CoachLamp', 0xFFCE85, 1.9, 1, 60, (-.56, END + .14, 2.80, 0), (.56, -END - .14, 2.80, 0))(lambda c: c.lathe([(0, -.09), (.055, -.09), (.062, .06), (0, .06)], 0, r=.006))
@piece('under', 5, 3600, (0, 0, 0, 0), (0, 0, 0, 180), vox=.0028, hide=lambda x, y, z, n: y > .01)
def _(c):
    c.box((0, -1.74, FL - .34), (1.0, 3.50, .20), IRON, .03); c.box((0, -1.74, FL - .16), (2 * W - .1, 3.50, .05), dark, .02); [c.box((g * (W - .03), -1.74, FL - .20), (.07, 3.50, .20), 0x575159, .015) for g in (-1, 1)]
    for g in (-1, 1): c.line([(g * .92, -1.75, .92), (g * .92, -1.0, .55), (g * .92, 0, .55)], .026, 0x575159); c.box((g * .92, -1.0, .55), (.07, .09, .42), IRON, .01)
    c.box((.64, -.45, .52), (.40, 1.0, .46), 0x413B44, .03); c.cyl((-.55, -.70, .74), .001, .001, IRON); c.rod((-.55, -1.15, .74), (-.55, -.25, .74), .15, 0x575159)
    for s in (-1, 1):   # the truck's frame, over the wheels
        c.box((s * .90, -2.75, .50), (.09, 1.40, .12), 0x575159, .02); c.P(lambda x, y, z, s=s: soft([np.abs(x - s * .90) - .035, np.abs(y + 2.75) - .56 + .20 * ss(.52 - z, 0, .26), np.abs(z - .39) - .13], .02), 0x413B44, (s * .90 - .05, s * .90 + .05, -3.35, -2.15, .24, .54), .01)
        for q in (-.5, .5): c.box((s * .955, -2.75 + q, .29), (.13, .20, .24), 0x575159, .02); c.ball((s * 1.03, -2.75 + q, .41), (.03, .06, .06), 0xA89D9C)
        [c.torus((s * .92, -2.75, .34 + k * .05), .07, .018, IRON) for k in range(4)]
    c.box((0, -2.75, .46), (1.75, .26, .16), IRON, .02)
# ---------------------------------------------------------------- the glass
def glass():
    out = [boxes('G', [(g * (W - .03), y, Z0, .008, 2 * HW, Z1 - Z0) for g in (-1, 1) for y in WINS] + [(g * .75, e * (END - .03), Z0 + .10, .34, .008, .76) for g in (-1, 1) for e in (-1, 1)] + [(0, -END + .115, FL + .87, .52, .008, .92)])]; return out
VIEWS = {'aisle': ((0, -3.2, 2.75), (0, 3, 2.1)), 'seat': ((-.55, -1.3, 2.55), (.9, .2, 2.2)), 'window': ((.55, -.95, 2.25), (1.4, -.5, 2.2)), 'side': ((8, 5, 3.2), (0, 0, 2.0)), 'end': ((3.0, 7.0, 2.4), (0, 3.6, 1.9)), 'steps': ((3.6, 5.0, 2.0), (.6, 3.9, 1.4)), 'top': ((5, 6, 8), (0, 0, 2.6)), 'front': ((0, .6, 2.6), (0, 3.6, 2.2)), 'close': ((3.4, .2, 2.5), (1.1, -.5, 2.2))}
if __name__ == '__main__': SHOP.build('clay_coach', glass=glass, movers={'door': 'CoachDoor'}, views=VIEWS, size=4096)
