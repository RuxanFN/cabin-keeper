"""
Glimmer Hollow, the crystal mine above Birch Hill, and the yeti's den, in clay (Christian, 2026-12-26). clay_shop.py explains how a building
is built, build_village.py's huts and clay_rock.py's rock are borrowed.
    blender -b --factory-startup --python blender/build_mine.py -- <key> [--out dir] [--preview prefix --only a,b --views front]
Keys, each written to mine_<key>.glb: tower (the headframe over the shaft), cage (the lift), shop (the gem trader's), caba, cabb, yard (what
stands about, each its own mesh), works (timber, track and lanterns down in the mine), cave (the rock itself), gems (crystals, gems, the pick), den.
Everything faces -Y, z 0 the ground. The cave, the works and the shaft share one space: z 0 the cavern's floor, the cage at CAGE;
godot/scripts/mine.gd hangs it all under the tower, SHAFT m down.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_village import *
from clay_rock import *

CAGE, SHAFT = (-9.0, -4.0), 26.4        # where the cage lands; the deck's height over the cavern's floor
LOOP = [(13, -6), (21, -9), (29, -5), (31, 4), (26, 12), (16, 15.5), (7, 13), (4, 8)]
POCKETS = [((29, -5), (37, -9), 3.1), ((-13, 3), (-23, 7), 3.0)]   # (from, to, the room's radius at its end)
LAKE = (5.5, 3.0, 7.2, 4.6)
MINER, PLUM, TEAL_, OCHRE = 0x8A4A3A, 0x6E4A6E, 0x3F6E70, 0xC9893A


# ---------------------------------------------------------------- the headframe
if KEY == 'tower':
    SIZE = 4096; TOPZ = 10.6; DECKZ = .46
    leg = lambda z: 2.05 - .085 * z   # half the tower's width at height z
    @piece('deck', 6, 6000, (0, 0, 0, 0))
    def _(c):   # boards round the shaft, a ramp up to them
        q = weathered(0)
        for i, y in enumerate(np.arange(-2.6, 2.61, .29)):
            for a, b in (((-2.6, 2.6),) if abs(y) > 1.24 else ((-2.6, -1.16), (1.16, 2.6))): c.box(((a + b) / 2, y, DECKZ - .08), (b - a - .012 * (i % 2), .275, .08), q, .012)
        for g in (-1, 1): c.box((g * 2.45, 0, -.5), (.18, 5.2, DECKZ + .42), tar(1), .03); c.box((0, g * 2.55, -.5), (5.2, .16, DECKZ + .42), tar(0), .03)
        for g in (-1, 1): c.box((g * 1.2, 0, DECKZ), (.12, 2.5, .10), tar(1), .02)
        c.box((0, 1.24, DECKZ), (2.5, .12, .10), tar(0), .02)
        with c.at((0, -3.55, .0), ax=0):
            for k in range(9):
                t = (k + .5) / 9; c.box((0, -.95 + 1.9 * t, DECKZ * t - .07), (2.1, .20, .07), q, .012)
            for g in (-1, 1): c.P(lambda x, y, z, g=g: np.maximum(np.maximum(np.abs(x - g * 1.0) - .05, np.abs(y) - .98), np.maximum(z - (y + .95) / 1.9 * DECKZ + .06, -.4 - z)), tar(1), (g * 1.0 - .06, g * 1.0 + .06, -1, 1, -.4, DECKZ), .01)
        for x, y, r in ((-2.1, 2.2, .45), (2.2, 2.1, .4), (2.25, -2.1, .3)): c.ball((x, y, DECKZ), (r, r * .8, .13), snowy, .03)
    RAMPS.append(([(x, y, z) for x in (-1.05, 1.05) for y, z in ((-4.5, 0), (-2.6, DECKZ), (-2.6, -.6), (-4.5, -.6))], [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]))
    SOLID += [(-1.9, 0, -.5, 1.4, 5.2, DECKZ + .5), (1.9, 0, -.5, 1.4, 5.2, DECKZ + .5), (0, 1.9, -.5, 5.2, 1.36, DECKZ + .5), (0, -1.9, -.5, 5.2, 1.36, DECKZ + .5),
              (-1.24, 0, 0, .12, 2.5, 3.0), (1.24, 0, 0, .12, 2.5, 3.0), (0, 1.26, 0, 2.6, .12, 3.0)] + [(g * 1.95, h * 1.95, 0, .34, .34, 4) for g in (-1, 1) for h in (-1, 1)]
    @piece('frame', 12, 14000, (0, 0, 0, 0), vox=.0024)
    def _(c):
        q = grain(0x7A5236, 0x4E3322, 2, 30, .55); H = TOPZ
        for g in (-1, 1):
            for h in (-1, 1): c.line([(g * leg(-.4), h * leg(-.4), -.4), (g * leg(H), h * leg(H), H)], .15, q, .125, n=2)
        lv = [2.95, 5.2, 7.4, 9.4]
        for z in lv:
            w = leg(z)
            for g in (-1, 1): c.rod((-w - .15, g * w, z), (w + .15, g * w, z), .10, tar(0)); c.rod((g * w, -w - .15, z), (g * w, w + .15, z), .10, tar(1))
        for a, b in zip(lv, lv[1:]):   # crossed braces on every side
            for g in (-1, 1):
                p, r = leg(a), leg(b)
                c.rod((-p, g * p, a), (r, g * r, b), .062, q); c.rod((p, g * p, a), (-r, g * r, b), .062, q); c.rod((g * p, -p, a), (g * r, r, b), .062, q); c.rod((g * p, p, a), (g * r, -r, b), .062, q)
        for g in (-1, 1): c.line([(g * .95, 5.6, -.4), (g * .92, 1.15, 9.5)], .15, q, .12, n=2)   # the raking legs back toward the hoist
        for t in (.28, .55, .8): y, z = 5.6 + (1.15 - 5.6) * t, -.4 + 9.9 * t; c.rod((-1.0, y, z), (1.0, y, z), .08, tar(0))
        for g in (-1, 1): c.rod((g * 1.0, -1.35, H), (g * 1.0, 1.35, H), .13, tar(1)); c.box((g * .32, 0, H + .06), (.12, 2.2, .20), tar(1), .02)
        for g in (-1, 1): c.rod((g * 1.02, -1.02, .3), (g * .96, -.96, 3.0), .075, tar(2))
    @piece('fence', 5, 5200, (0, 0, DECKZ, 0))
    def _(c):   # boards round the shaft on three sides
        q = grain(MINER, tone(MINER, .7), 2, 26, .5)
        for i, u in enumerate(np.arange(-1.10, 1.11, .20)):
            h = 2.25 + .05 * math.sin(i * 2.7)
            for g in (-1, 1): c.box((g * 1.26, u, 0), (.05, .185, h), q, .012)
            c.box((u, 1.30, 0), (.185, .05, h), q, .012)
        for z in (.35, 1.9):
            for g in (-1, 1): c.box((g * 1.315, 0, z), (.06, 2.55, .12), tar(1), .015)
            c.box((0, 1.355, z), (2.6, .06, .12), tar(0), .015)
    @piece('wheels', 4, 6200, (0, 0, TOPZ + .86, 0), vox=.0026)
    def _(c):   # the sheave the rope runs over, spoked
        c.torus((0, 0, 0), .80, .075, IRON, axis=0, flat=1.2); c.torus((0, 0, 0), .70, .035, 0x6B3A2A, axis=0); c.rod((-.46, 0, 0), (.46, 0, 0), .07, IRON); c.ball((0, 0, 0), .16, 0x6B3A2A, .02)
        for k in range(8): a = k * tau / 8; c.rod((0, 0, 0), (0, .74 * math.cos(a), .74 * math.sin(a)), .034, 0x6B3A2A)
        for g in (-1, 1): c.box((g * .34, 0, -.78), (.14, .55, .86), tar(2), .03)
        c.ball((0, 0, .85), (.10, .34, .06), snowy, .03)
    @piece('cap', 5, 3200, (0, 0, TOPZ + 1.75, 0))
    def _(c):   # a little snowy roof over the wheel
        for g in (-1, 1):
            for h in (-1, 1): c.box((g * .9, h * 1.05, -1.75), (.12, .12, 1.85), tar(2), .02)
            with c.at((g * .62, 0, .28), ay=g * 32): c.box((0, 0, -.05), (1.5, 2.9, .09), grain(0x54423C, 0x3A2E2A, 1, 20, .5), .02); snowcap(c, -.70, .70, -1.40, 1.40, .04, .20, .09, .03, 3)
        c.rod((0, -1.38, .74), (0, 1.38, .74), .12, snowy, k=.1)
    @piece('board', 3, 3600, (0, -2.02, 3.42, 0))
    def _(c):
        c.box((0, 0, 0), (3.3, .10, .74), wood(0x2F4A4C, 0x22383A, 9, .5), .04); c.text('GLIMMER HOLLOW', (0, -.055, .45), .25, 0xF2E2B8, .022); c.text('CRYSTALS SINCE 1911', (0, -.055, .17), .105, 0xE0A94C, .014)
        snowcap(c, -1.6, 1.6, -.06, .06, .74, .10, .045, .015, 6)
    @piece('rope', 12, 900, (0, 0, 0, 0), vox=.002)
    def _(c): c.line([(0, .80, TOPZ + .86), (0, 3.6, 6.4), (0, 6.3, 2.2)], .035, hemp, n=2)
    @piece('hoist', 5, 6400, (0, 6.9, 0, 0))
    def _(c):   # the hoist's shed at the foot of the raking legs
        q = grain(MINER, tone(MINER, .72), 2, 24, .5)
        for i, x in enumerate(np.arange(-1.45, 1.46, .29)):
            for y in (-1.05, 1.05): (abs(x) > .5 or y > 0) and c.box((x, y, -.4), (.275, .07, 2.6), q, .014)
        for i, y in enumerate(np.arange(-.9, .91, .30)): [c.box((g * 1.55, y, -.4), (.07, .285, 2.6), q, .014) for g in (-1, 1)]
        c.box((0, 0, -.3), (3.0, 2.0, .36), 0x2A2320, .02); c.rod((-1.0, -.2, .95), (1.0, -.2, .95), .42, hemp); [c.cyl((g * .9 - .05 * g, -.2, .95), .02, .02, IRON) for g in (-1, 1)]
        with c.at((0, 0, 2.32), ax=-14): c.box((0, 0, -.04), (3.7, 2.9, .10), grain(0x54423C, 0x3A2E2A, 0, 20, .5), .02); snowcap(c, -1.8, 1.8, -1.40, 1.40, .05, .26, .12, .04, 2.4)
    SOLID.append((0, 6.9, -.4, 3.2, 2.3, 3.0))
    for g in (-1, 1): SOLID.append((g * .95, 5.4, 0, .4, .5, 2.2))
    @piece('lantern', 1.5, 900, (-1.62, -2.0, 2.62, 0), (1.62, -2.0, 2.62, 0))
    def _(c): lantern(c)
    @glows('VillageLamp', 0xFFC878, 3.0, 1.5, 160, (-1.62, -2.0, 2.62, 0), (1.62, -2.0, 2.62, 0))
    def _(c): lantern_flame(c)
    LAMPS += [(-1.62, -2.3, 2.5), (1.62, -2.3, 2.5)]
    EXTRA['Shaft'] = [(0, 0, DECKZ)]; EXTRA['Wheel'] = [(0, 0, TOPZ + .86)]
    MOVERS = {'wheels': 'NoColWheel'}
    VIEWS = {'front': ((6, -15, 5), (0, 1, 5.4)), 'near': ((2.6, -6.4, 1.9), (0, 0, 1.6)), 'back': ((-9, 13, 7), (0, 2, 4)), 'top': ((3, -5, 15), (0, 0, 10))}

if KEY == 'cage':
    MOVERS = {'gate': 'NoColGate'}
    @piece('box', 3.4, 9000, (0, 0, 0, 0), vox=.0028)
    def _(c):
        q = weathered(1); W = .98
        for i in range(8): c.box((-.86 + .246 * i, 0, -.07), (.235, 2.0, .07), q, .01)
        for g in (-1, 1): c.box((0, g * .97, -.17), (2.05, .11, .14), IRON, .02); c.box((g * .97, 0, -.17), (.11, 2.05, .14), IRON, .02)
        for g in (-1, 1):
            for h in (-1, 1): c.box((g * .95, h * .95, -.05), (.10, .10, 2.52), tar(2), .018)
        for g in (-1, 1):
            c.box((g * .95, 0, 2.38), (.10, 2.0, .10), tar(1), .018); c.box((0, g * .95, 2.38), (2.0, .10, .10), tar(0), .018); c.box((g * .95, 0, 1.02), (.06, 1.9, .10), oak(1), .015); c.box((g * .95, 0, .50), (.05, 1.9, .16), oak(1), .015)
        c.box((0, .95, 1.02), (1.9, .06, .10), oak(0), .015); c.box((0, .95, .50), (1.9, .05, .16), oak(0), .015)
        for i in range(6): c.box((-.84 + .336 * i, 0, 2.48), (.32, 2.0, .05), q, .01)
        c.line([(-.9, 0, 2.52), (-.3, 0, 2.95), (0, 0, 3.10), (.3, 0, 2.95), (.9, 0, 2.52)], .04, IRON, n=4); c.torus((0, 0, 3.16), .08, .025, IRON, axis=1); c.rod((.30, .30, 2.48), (.30, .30, 2.32), .010, IRON)
        with c.at((.30, .30, 2.10)): c.lathe([(0, .18), (.13, .18), (.05, .26), (0, .27)], IRON, r=.008); c.cyl((0, 0, -.06), .09, .035, IRON, .008); [c.rod((.074 * math.cos(a), .074 * math.sin(a), -.04), (.074 * math.cos(a), .074 * math.sin(a), .19), .009, IRON) for a in (.8, 2.4, 3.9, 5.5)]
        c.box((-.86, .60, 1.12), (.10, .16, .26), 0xB8433A, .02); c.rod((-.82, .60, 1.28), (-.68, .60, 1.42), .018, IRON); c.ball((-.67, .60, 1.43), .038, BRASS)   # the lever
    @piece('gate', 2.6, 1800, (0, -.95, .12, 0))
    def _(c): [c.box((0, 0, z), (1.80, .045, .09), oak(0), .012) for z in (.05, .42, .82)]; [c.box((x, -.03, .02), (.08, .035, .94), oak(2), .01) for x in (-.7, 0, .7)]
    @glows('VillageLamp', 0xFFC878, 3.0, 1.2, 160, (.30, .30, 2.05, 0))
    def _(c): c.ball((0, 0, .06), (.048, .048, .075), 0)
    LAMPS.append((.30, .30, 2.0))
    VIEWS = {'front': ((2.4, -4.6, 2.4), (0, 0, 1.3))}


# ---------------------------------------------------------------- the gem trader's shop, the miners' cabins
def shelfgems(c, at, w, seed):   # a row of crystals, geodes and little boxes on a shelf
    rng = np.random.default_rng(seed); x = at[0] - w / 2
    while x < at[0] + w / 2 - .1:
        q = (0xA070D0, 0x5FB6D8, 0xE8A040, 0xE88CA8, 0x58B884, 0xD84C50, 0xF0EAE0)[rng.integers(7)]; k = rng.integers(3); s = rng.uniform(.09, .14)
        if k == 0: [c.rod((x + s * .5, at[1], at[2]), (x + s * (.5 + .55 * math.cos(a)), at[1] + .3 * s * math.sin(a), at[2] + s * r), s * .20, lumpy(q, tone(q, 1.25), .5, 40), s * .05) for a, r in ((.3, 1.1), (2.0, 1.7), (3.4, 1.0), (1.2, 1.35))]
        elif k == 1: c.ball((x + s * .5, at[1], at[2] + s * .42), (s * .5, s * .45, s * .45), 0x8E8880, .01, .006, 40); c.ball((x + s * .5, at[1] - s * .22, at[2] + s * .45), (s * .33, s * .26, s * .30), q, .004)
        else: c.box((x + s * .5, at[1], at[2]), (s, s, s * .5), oak(), .008); c.ball((x + s * .5, at[1], at[2] + s * .55), s * .26, q)
        x += s + .045
if KEY == 'shop':
    SIZE = 4096; W2, D, H, FL = 2.9, 4.4, 2.9, .45; HX0, HX1, HZ0, HZ1 = -2.2, .55, FL + .95, FL + 2.16
    wall, RIDGE, TOP = hut(S_, W2, D, H, FL, 44, PLUM, 0x4A3E44, (1.80, .95, 2.05), [('x', 0, 0, FL + H + .52, .7, .7), ('y', 2.6, -1, FL + .9, 1.15, 1.1), ('y', 2.6, 1, FL + .9, 1.15, 1.1), ('b', 0, 0, FL + .9, 1.15, 1.1)],
                           doorcol=OCHRE, curtain=0x4F8F8A, sills=('jar', 'lamp', 'plant', 'cat'), chim=(1.5, 3.0), open_front=[(HX0, HX1, HZ0, HZ1)], box=False)
    SOLID += [(0, D / 2 + .1, -1, 2 * W2 + .1, D - .1, H + FL + 1), (0, .05, -1, 2 * W2 + .1, .25, FL + 1.95), (-.8, -.25, 0, 3.0, .5, FL + .95)]
    @piece('booth', 4, 6000, (0, 0, 0, 0))
    def _(c):
        a = grain(0xC99A62, 0x9A6C42, 2, 20, .45); x0, x1, y1 = HX0 - .35, HX1 + .30, 1.95; m = (x0 + x1) / 2
        for k in range(12): c.box((x0 + .14 + k * (x1 - x0) / 12, y1, FL), ((x1 - x0) / 12 - .012, .07, 2.6), a, .012)
        for x in (x0, x1): c.box((x, y1 / 2 + .06, FL), (.07, y1 - .10, 2.6), a, .015)
        c.box((m, y1 / 2, FL), (x1 - x0, y1 + .05, .05), weathered(), .01); c.box((m, y1 / 2, FL + 2.55), (x1 - x0, y1 + .05, .07), a, .01)
        for z in (1.0, 1.42, 1.84): c.box((m, y1 - .17, FL + z), (x1 - x0 - .08, .30, .045), oak(), .012)
    @piece('goods', 2.6, 11000, ((HX0 + HX1) / 2, 1.76, FL + 1.045, 0), vox=.0026)
    def _(c): [shelfgems(c, (0, 0, r * .42), 2.9, 5 + r) for r in range(3)]
    @piece('counter', 3.2, 2600, ((HX0 + HX1) / 2, 0, HZ0 - .07, 0))
    def _(c): c.box((0, -.13, 0), (2.95, .64, .075), oak(), .025); [c.line([(x, -.02, -.36), (x, -.16, -.26), (x, -.36, -.02)], .035, cream) for x in (-1.2, 0, 1.2)]; [c.box((g * 1.42, -.02, .05), (.13, .15, 1.22), cream, .03) for g in (-1, 1)]; c.box((0, -.02, 1.26), (3.0, .15, .13), cream, .03)
    @piece('ontop', 2, 6400, ((HX0 + HX1) / 2, -.14, HZ0, 0))
    def _(c):   # a scale, a velvet tray of gems, a loupe, a bell
        c.box((.95, 0, 0), (.34, .16, .04), oak(), .01); c.rod((.95, 0, .04), (.95, 0, .36), .014, BRASS); c.rod((.76, 0, .34), (1.14, 0, .34), .010, BRASS)
        for g in (-1, 1): c.lathe([(0, 0), (.07, .02), (.075, .03), (0, .012)], BRASS, (.95 + g * .19, 0, .10), .004); [c.rod((.95 + g * .19 + .06 * math.cos(a), .06 * math.sin(a), .12), (.95 + g * .19, 0, .34), .003, BRASS) for a in (0, 2.1, 4.2)]
        c.ball((.76, 0, .14), .035, 0xA070D0); c.box((-.35, -.02, 0), (.62, .32, .05), oak(), .012); c.box((-.35, -.02, .035), (.56, .27, .025), 0x6A2438, .008)
        for i in range(12): c.ball((-.56 + .14 * (i % 4), -.11 + .09 * (i // 4), .07), .027, (0xA070D0, 0x5FB6D8, 0xE8A040, 0xE88CA8, 0x58B884, 0xD84C50)[i * 5 % 6])
        c.torus((.28, -.10, .015), .045, .010, BRASS); c.rod((.32, -.07, .015), (.42, .02, .015), .010, oak()); c.lathe([(0, .02), (.055, .02), (.05, .06), (.02, .085), (0, .09)], BRASS, (-1.05, 0, 0), .004); c.ball((-1.05, 0, .10), .012, BRASS); c.box((-1.05, 0, 0), (.14, .14, .02), oak(), .005)
    @piece('sign', 2.6, 4200, (-.82, -.12, FL + 2.52, 0))
    def _(c): c.box((0, 0, 0), (2.7, .09, .52), wood(0x2F4A4C, 0x22383A, 9, .5), .04); c.text('GEMS & GEODES', (-.02, -.05, .27), .215, 0xF2E2B8, .02); snowcap(c, -1.3, 1.3, -.05, .05, .52, .08, .035, .012, 7)
    @glows('VillageLamp', 0xFFC878, 3.0, 1.2, 160, (-.8, .9, FL + 2.32, 0))
    def _(c): c.ball((0, 0, 0), (.06, .06, .08), 0)
    LAMPS.append((-.8, .75, FL + 2.1))
    m = (HX0 + HX1) / 2; EXTRA['Counter'] = [(m, -.95, 0)]; EXTRA['Clerk'] = [(m, .75, FL + .05)]
    VIEWS['hatch'] = ((-.8, -3.0, 2.0), (-.8, 0, 1.7))
CABS = {'caba': dict(W2=2.5, D=4.4, H=2.3, FL=.45, pitch=44, col=TEAL_, roofcol=0x54423C, door=(1.05, .95, 2.0), doorcol=OCHRE, ridge='y', curtain=0xC98E4E, chim=(-1.15, 3.0), sills=('lamp', 'jar', 'plant', 'mug'),
                     wins=[('x', -.95, 0, 1.25, 1.3, 1.1), ('x', 0, 0, 3.2, .7, .75), ('y', 2.2, -1, 1.3, .85, 1.1), ('y', 2.2, 1, 1.3, .85, 1.1), ('b', 0, 0, 1.3, .85, 1.1)]),
        'cabb': dict(W2=2.9, D=3.9, H=2.3, FL=.45, pitch=40, col=OCHRE, roofcol=0x4A3E44, door=(-.2, .95, 2.0), doorcol=PLUM, ridge='x', curtain=0x8E3A2C, chim=(1.9, 2.6), sills=('cat', 'lamp', 'mug', 'plant'),
                     wins=[('x', -1.75, 0, 1.25, 1.1, 1.1), ('x', 1.6, 0, 1.25, 1.1, 1.1), ('y', 1.95, -1, 1.3, .85, 1.1), ('y', 1.95, 1, 1.3, .85, 1.1), ('b', .4, 0, 1.3, .85, 1.1)])}
def pickaxe(c):   # its handle along Z, the head on top, its long point toward -Y
    c.line([(0, 0, 0), (0, .004, .35), (0, 0, .80)], .019, grain(0xB98652, 0x84592E, 2, 40, .5), .021, n=4); c.torus((0, 0, .03), .018, .006, 0xB8433A); c.box((0, 0, .745), (.052, .085, .075), IRON, .012)
    c.line([(0, -.02, .785), (0, -.16, .775), (0, -.29, .715)], .024, 0x5E5A60, .006, k=.006); c.P(lambda x, y, z: smax(np.abs(z - .782 + .9 * np.maximum(y - .06, 0) ** 2 * 2) - .017 + .05 * np.maximum(y - .1, 0), smax(np.abs(x) - .018 - .12 * np.maximum(y - .06, 0), np.maximum(y - .245, .02 - y), .006), .006), 0x5E5A60, (-.05, .05, .02, .25, .70, .81), .006)
if KEY in CABS:
    hut(S_, **CABS[KEY])
    @piece('own', 2.6, 6000, ((-2.0, -.62, 0, 0) if KEY == 'caba' else (2.0, -.75, 0, 0)), block=True)
    def _(c):   # by the door: split logs and a pick leant on them, or a tub of ore and boots
        if KEY == 'caba':
            for r in range(3):
                for k in range(5 - r): c.rod((-.42 + k * .21 + .1 * r, -.20, .10 + r * .175), (-.42 + k * .21 + .1 * r, .30, .10 + r * .175), .095, grain(0x8A7A68, 0x5A4C40, 1, 50, .6))
            c.ball((.05, .08, .56), (.30, .22, .05), snowy, .03)
            with c.at((.62, -.10, 0), ax=-14): pickaxe(c)
        else:
            barrel(c, (0, .10, 0), .30, .52, snow=False); rng = np.random.default_rng(4); [c.ball((rng.uniform(-.16, .16), .10 + rng.uniform(-.16, .16), .52 + rng.uniform(-.02, .05)), rng.uniform(.06, .10), (0x8E8880, 0xA070D0, 0x7C7873, 0x5FB6D8)[k % 4], .01) for k in range(11)]
            for g in (-1, 1): c.ball((.56 + g * .08, -.08, .05), (.055, .13, .055), 0x5A3E2A, .01); c.cyl((.56 + g * .08, -.01, .05), .055, .24, 0x5A3E2A, .015)


# ---------------------------------------------------------------- what stands about, up in the yard and down below
if KEY == 'yard':
    SIZE = 4096; at = iter([(i * 7.0, 0, 0, 0) for i in range(40)])
    def gear(name, S, tris, vox=.003): MOVERS[name] = 'NoColGear_' + name; return piece(name, S, tris, next(at), vox=vox)
    ORE = lambda c, w, d, z, n, seed: [c.ball((rx, ry, z + rz), r, (0x6A6670, 0x8E8880, 0x5A5662, 0xA070D0, 0x7C7873, 0x5FB6D8, 0x6A6670)[k % 7], .02, r * .10, 14) for rng in [np.random.default_rng(seed)] for k in range(n) for rx, ry, rz, r in [(rng.uniform(-w, w), rng.uniform(-d, d), rng.uniform(-.03, .10), rng.uniform(.09, .15))]]
    def cart(c, full):
        for g in (-1, 1):
            for h in (-1, 1): c.cyl((0, 0, 0), .001, .002, IRON); c.torus((g * .36, h * .38, .19), .13, .035, IRON, axis=0); c.ball((g * .36, h * .38, .19), (.035, .11, .11), 0x5E5A60, .01)
            c.rod((-.40, g * .38, .19), (.40, g * .38, .19), .03, IRON)
        c.box((0, 0, .27), (.74, 1.30, .09), tar(1), .02)
        def tub(x, y, z, o=0.0): f = .40 + .10 * (z - .36) / .62; return np.maximum(np.maximum(np.abs(x) - f + o, np.abs(y) - f * 1.55 + o), np.maximum(.36 + o * 1.5 - z, z - .98))
        c.P(lambda x, y, z: smax(tub(x, y, z), -np.maximum(tub(x, y, z, .05), -9), .012), grain(0x7E5A3E, 0x54382A, 1, 26, .5), (-.55, .55, -.85, .85, .34, 1.0), .008)
        for z in (.46, .90): f = .40 + .10 * (z - .36) / .62 + .012; [c.box((g * f, 0, z - .035), (.025, 3.1 * f, .07), IRON, .008) for g in (-1, 1)]; [c.box((0, g * f * 1.55, z - .035), (2 * f, .025, .07), IRON, .008) for g in (-1, 1)]
        c.torus((0, -.82, .42), .05, .014, IRON, axis=0)
        if full: c.box((0, 0, .40), (.78, 1.25, .42), 0x4A4650, .05); ORE(c, .30, .55, .88, 26, 3)
    @gear('cartfull', 3, 8200)
    def _(c): cart(c, True)
    @gear('cart', 3, 6200)
    def _(c): cart(c, False)
    @gear('track', 3.2, 3600)
    def _(c):   # two metres of it, along Y
        for y in (-.75, -.25, .25, .75): c.box((0, y, -.06), (1.15, .19, .09), weathered(0), .025)
        for g in (-1, 1): c.box((g * .36, 0, .03), (.045, 2.0, .075), 0x6E5A50, .010); c.box((g * .36, 0, .02), (.10, 2.0, .02), 0x6E5A50, .006)
    @gear('buffer', 3, 2400)
    def _(c): [c.rod((g * .4, .3, -.2), (g * .4, -.05, .95), .07, tar(2)) for g in (-1, 1)]; c.box((0, -.08, .62), (1.3, .14, .26), stripes(0xE0A62C, 0x4A3A30, .30), .03); snowcap(c, -.62, .62, -.14, 0, .88, .07, .03, .012, 7)
    @gear('lamp', 2.6, 2600)
    def _(c):
        q = tar(2); c.box((0, 0, -.3), (.15, .15, 2.75), q, .03); c.line([(0, 0, 2.25), (0, -.22, 2.40), (0, -.42, 2.35)], .035, q); c.ball((0, 0, 2.47), (.11, .11, .06), snowy, .02); c.rod((0, -.42, 2.35), (0, -.42, 2.24), .010, IRON); c.ball((0, 0, -.02), (.34, .32, .13), snowy, .04)
        with c.at((0, -.42, 1.98)): c.lathe([(0, .20), (.15, .20), (.05, .30), (0, .31)], IRON, r=.008); c.cyl((0, 0, -.06), .10, .035, IRON, .008); [c.rod((.082 * math.cos(a), .082 * math.sin(a), -.04), (.082 * math.cos(a), .082 * math.sin(a), .21), .009, IRON) for a in (.8, 2.4, 3.9, 5.5)]; c.ball((0, 0, .07), (.055, .055, .085), 0xFFE0A0)
    @gear('heap', 5, 7600)
    def _(c):   # waste rock with a glint in it, snow on its back
        rng = np.random.default_rng(9)
        for k in range(60): a, r = rng.uniform(0, tau), 1.7 * math.sqrt(rng.uniform(0, 1)); h = .95 * (1 - (r / 1.8) ** 1.3); q = rng.uniform(.16, .34); c.ball((r * math.cos(a) * 1.2, r * math.sin(a), h - .1), (q, q * rng.uniform(.8, 1.1), q * .8), (0x6A6670, 0x8E8880, 0x5A5662, 0x7C7873)[k % 4], .04, .02, 9)
        c.P(lambda x, y, z: ell(x, y, z, (0, 0, -.1), (1.9, 1.5, 1.0)), 0x5A5662, (-2, 2, -1.6, 1.6, -.3, 1), .08); c.ball((.1, .5, .72), (1.0, .6, .28), snowy, .08, .04, 3)
        for x, y, z, q in ((.6, -.9, .52, 0xA070D0), (-.7, -.8, .55, 0x5FB6D8), (1.3, -.4, .42, 0xE88CA8)): [c.rod((x, y, z), (x + .22 * math.cos(a), y - .12, z + .22 * r), .035, q, .008) for a, r in ((.4, .7), (1.5, 1.1), (2.6, .6))]
    @gear('timbers', 4.4, 5200)
    def _(c):   # pit props stacked for the tunnels
        for r in range(3):
            for k in range(6 - r): c.rod((-1.6, -.62 + k * .25 + .125 * r, .13 + r * .215), (1.6, -.62 + k * .25 + .125 * r, .13 + r * .215), .118, lambda x, y, z: mix(grain(0x8A6A4C, 0x5E4430, 0, 40, .6)(x, y, z), 0xD9B27C, (np.abs(x) > 1.66).astype(float)))
        snowcap(c, -1.55, 1.55, -.42, .42, .66, .14, .07, .03, 3); [c.rod((g * 1.1, -.85, -.3), (g * 1.1, -.80, .85), .05, tar(2)) for g in (-1, 1)]
    @gear('rack', 3, 7600)
    def _(c):   # picks to borrow
        for g in (-1, 1): c.box((g * .72, .08, -.2), (.10, .10, 1.55), tar(2), .02)
        c.box((0, .08, .92), (1.62, .09, .10), oak(), .02); c.box((0, .08, .20), (1.62, .20, .08), oak(), .02); c.box((0, .02, 1.12), (1.2, .06, .24), wood(0x2F4A4C, 0x22383A), .02); c.text('BORROW A PICK', (0, -.015, 1.24), .10, 0xF2E2B8, .010)
        for k, x in enumerate((-.48, -.16, .16, .48)):
            if k == 2: continue   # one is out
            with c.at((x, -.08, .28), ax=-7, az=90 * 0): pickaxe(c)
    @gear('bench', 3, 9000)
    def _(c):   # the workbench: a vise for geodes at the left, a cutting wheel at the right
        for g in (-1, 1): [c.box((g * .82, h * .28, 0), (.10, .10, .84), tar(2), .02) for h in (-1, 1)]
        c.box((0, 0, .82), (1.95, .74, .08), oak(), .02); c.box((0, 0, .22), (1.7, .55, .05), oak(), .015); crate(c, (-.4, 0, .27), (.5, .4, .28)); ORE(c, .12, .1, .5, 5, 2) if False else None
        c.box((-.52, -.05, .90), (.30, .30, .07), IRON, .02); c.lathe([(0, 0), (.15, 0), (.17, .08), (.12, .08), (.08, .03), (0, .03)], 0x5E5A60, (-.52, -.05, .97), .008)   # the cradle
        c.line([(-.22, -.18, .92), (-.08, -.22, .93)], .016, oak(), n=2); c.box((-.05, -.23, .90), (.07, .13, .07), 0x5E5A60, .012)   # a hammer
        c.box((.55, .08, .90), (.40, .22, .10), tar(0), .02); c.torus((.55, -.02, 1.16), .14, .045, 0x8E8880, axis=1, flat=1.1); c.ball((.55, -.02, 1.16), (.13, .04, .13), 0x8E8880, .01); c.rod((.55, -.12, 1.16), (.55, .22, 1.16), .018, IRON); [c.box((.55 + g * .0, .13 * g + .02, .98), (.06, .04, .22), IRON, .01) for g in (-1, 1)]; c.line([(.55, .22, 1.16), (.63, .24, 1.16), (.68, .30, 1.16)], .012, IRON, n=2)
        c.cup((.86, -.18, .90), .05, .10, 0x7FA0A8, .008, fill=0x9FC8DA); c.line([(-.9, .30, .90), (-.9, .30, 1.42), (-.72, .10, 1.52)], .014, IRON, n=4); c.lathe([(0, .10), (.02, .10), (.10, 0), (.09, 0), (0, .08)], 0x2E5E5A, (-.70, .08, 1.42), .005)
    @gear('barrow', 3, 6000)
    def _(c):
        c.torus((0, -.78, .20), .17, .035, tar(0), axis=0); c.ball((0, -.78, .20), (.04, .06, .06), IRON); [c.rod((0, -.78, .20), (0, -.78 + .16 * math.cos(a), .20 + .16 * math.sin(a)), .015, oak()) for a in np.arange(6) * tau / 6]
        for g in (-1, 1): c.line([(g * .07, -.80, .20), (g * .22, -.2, .36), (g * .30, .95, .50)], .030, oak(1), n=4); c.rod((g * .25, .35, .40), (g * .27, .42, .0), .028, oak(2))
        c.P(lambda x, y, z: (lambda f, d: np.maximum(np.maximum(np.maximum(np.abs(x) - f, np.abs(y - .02) - f * 1.5), z - .72), np.maximum(.38 - z, -np.maximum(np.maximum(np.abs(x) - f + .035, np.abs(y - .02) - f * 1.5 + .035), .42 - z))))(.26 + .30 * (z - .38), 0), grain(0x7E5A3E, 0x54382A, 1, 26, .5), (-.4, .4, -.6, .65, .36, .74), .008); ORE(c, .20, .30, .60, 14, 6)
    @gear('sign', 3.4, 5600)
    def _(c):   # at the turnaround: which way to what
        c.box((0, 0, -.4), (.16, .16, 2.75), tar(2), .03); c.ball((0, 0, 2.36), (.13, .13, .07), snowy, .02)
        for z, w, t, g, q in ((1.86, 1.55, 'THE MINE', 1, 0x2F4A4C), (1.46, 1.40, 'GEM SHOP', 1, PLUM), (1.06, 1.45, 'SHH, SLEEPING', 1, 0x5A6A80)):
            c.P(lambda x, y, zz, z=z, w=w: smax(poly2(x, zz, [(-w / 2, z), (w / 2 - .14, z), (w / 2 + .05, z + .15), (w / 2 - .14, z + .30), (-w / 2, z + .30)]) - .008, np.abs(y + .10) - .03, .01), wood(q, tone(q, .75)), (-w / 2 - .02, w / 2 + .08, -.14, -.06, z - .02, z + .32), .004)
            c.text(t, (-.04, -.132, z + .15), .135, 0xF2E2B8, .012)
    @gear('fire', 3, 6200)
    def _(c):   # a brazier to stand round
        c.lathe([(.10, .32), (.30, .38), (.42, .72), (.40, .74), (.28, .43), (0, .40), (0, .32)], IRON, r=.012, ribs=14, rib=.012); [c.line([(.24 * math.cos(a), .24 * math.sin(a), .40), (.36 * math.cos(a), .36 * math.sin(a), 0)], .025, IRON, n=2) for a in (.5, 2.6, 4.7)]
        for k in range(7): a = k * 2.1; c.rod((.24 * math.cos(a), .24 * math.sin(a), .60), (-.18 * math.cos(a + .4), -.18 * math.sin(a + .4), .78), .045, grain(0x4A3528, 0x201814, 2, 40, .7))
    @gear('seat', 2.8, 2600)
    def _(c): c.rod((-.75, 0, .34), (.75, 0, .34), .165, grain(0x7A5236, 0x4A301E, 0, 40, .6)); c.box((0, 0, .44), (1.36, .30, .06), oak(), .02); [c.rod((g * .5, 0, -.2), (g * .5, 0, .24), .13, oak(2)) for g in (-1, 1)]
    @gear('lunch', 1.6, 3600)
    def _(c):   # a miner's lunch: a tin pail, an enamel mug, half a sandwich on its paper, a helmet set down
        c.cup((-.22, 0, 0), .085, .15, 0x8A9498, .008, .08); c.line([(-.30, 0, .13), (-.27, 0, .23), (-.17, 0, .23), (-.14, 0, .13)], .006, IRON); c.cup((-.02, -.10, 0), .042, .085, 0xF0E8D8, .008, fill=0x5A3420); c.box((.02, .10, 0), (.24, .20, .008), 0xF0E8D8, .003); c.slab([(-.07, .012), (.07, .012), (0, .012), (-.07, .10)], .07, 0xD9A860, (.02, .10, 0), .01)
        c.P(lambda x, y, z: smax(ell(x, y, z, (.30, 0, .01), (.13, .155, .14)), -z, .01), 0xE0A62C, (.15, .45, -.18, .18, 0, .17), .01); c.torus((.30, 0, .015), .15, .012, 0xE0A62C); c.cyl((.30, -.15, .06), .035, .04, 0xFFE7B0, .01)
    @piece('rest', 2, 100, (0, 8, 0, 0))
    def _(c): c.ball((0, 0, .1), .1, SNOW)


# ---------------------------------------------------------------- the cavern
def ways():   # the tunnels' centre lines, with their radius
    out = [(curve(LOOP, 6), 2.05)]
    for a, b, r in POCKETS: out.append((np.array([a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + .8), b], float), 1.95))
    return out
WAYS = ways()
def near2(x, y, P):   # flat distance to a line
    d = np.full(np.shape(x), 1e9)
    for a, b in zip(P[:-1], P[1:]):
        u, v = b[0] - a[0], b[1] - a[1]; t = np.clip(((x - a[0]) * u + (y - a[1]) * v) / (u * u + v * v), 0, 1); d = np.minimum(d, np.hypot(x - a[0] - u * t, y - a[1] - v * t))
    return d
def lake_d(x, y): return np.hypot((x - LAKE[0]) / LAKE[2], (y - LAKE[1]) / LAKE[3]) - 1 + .10 * np.sin(np.arctan2(y - LAKE[1], x - LAKE[0]) * 3 + 1)
def floor_(x, y): return .07 * noise(x, y, x * 0, .8) + .03 * noise(x, y, x * 0, 2.4) - .85 * ss(-lake_d(x, y), -.02, .32)
def air(x, y, z):   # negative in the open
    room = ell(x, y, z, (0, 0, .2), (17.0, 12.6, 11.2)); room = smin(room, ell(x, y, z, (-9.5, -4, .2), (7.5, 7.0, 8.6)), 2)
    for P, r in WAYS: d = near2(x, y, P); room = smin(room, np.maximum(np.hypot(d, np.maximum(z - 1.25, 0) * 1.15) - r, -9), 1.0)
    for a, b, r in POCKETS: room = smin(room, ell(x, y, z, (b[0], b[1], .6), (r + .5, r + .3, r + .4)), .8)
    room = smin(room, np.maximum(np.hypot(x - CAGE[0], y - CAGE[1]) - 1.62, -z), .5)   # the shaft goes up through the roof
    return room
def cave_d(x, y, z):   # the rock's face, as a thick shell round the open
    a = air(x, y, z); near_floor = ss(z, .25, 1.4); rough = near_floor * (carve(x, y, z, (3.0, 3.0, 2.6), .42, .34, 5) + .35 * carve(x, y, z, (1.1, 1.1, .9), .28, .30, 11)) + .10 * noise(x, y, z, 1.1) * near_floor
    shaft = ss(np.hypot(x - CAGE[0], y - CAGE[1]), 2.6, 1.7) * ss(z, 6.0, 8.5)
    open_ = smax(a + rough * (1 - shaft), floor_(x, y) - z, .25)
    return np.maximum(-open_, open_ - 1.6)
def cave_col(x, y, z):
    R_, RD, RL = 0x5E5A72, 0x3A3850, 0x7E7A92; j, r = cells(x, y, z, (3.0, 3.0, 2.6), 5)
    q = mix(mix(paint(len(x), R_), RD, .75 * ss(r, .45, 1)), RL, .55 * ss(r, .4, 0)); q = q * stone_tone_(x * 1.6, y * 1.6, z * 2.6, 1.2)[:, None]; q = mix(q, RD, .55 * (1 - ss(j, 0, .5)))
    vein = np.abs(noise(x, y, z, .55) + .35 * noise(x, y, z, 1.7)); q = mix(q, 0x8E78C0, .55 * ss(vein, .05, .0) * ss(z, .4, 1.2)); q = mix(q, 0xB98A5C, .35 * ss(noise(x + 9, y, z * 2, .7), .25, .9))   # a mineral seam, rust stains
    f = 1 - ss(z - floor_(x, y), .10, .45); g = mix(mix(paint(len(x), 0x8A7A6C), 0x6A5C54, ss(noise(x, y, z * 0, 1.3), -.2, .8)), 0xA89882, .5 * ss(noise(x, y, z * 0, 6), .1, .8)); d = np.minimum.reduce([near2(x, y, P) for P, _ in WAYS])
    q = mix(q, 0, 0) * (1 - f[:, None]) + g * f[:, None]; w = ss(-lake_d(x, y), -.10, .05); return mix(q, 0x4A5A78, .75 * w * f)
if KEY == 'cave' and __name__ == '__main__':
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); prev = opt('--preview'); Sc = 60.0
    c = Big('MineRock', Sc, .0042 if prev else .0021, 60000)
    X = np.arange(-30, 46, 12.0)
    for i, a in enumerate(X):
        for y0 in (-15.5, 3.5): c.P(lambda x, y, z, a=a, y0=y0: np.maximum(cave_d(x, y, z), np.maximum(np.maximum(a - x, x - a - 12), np.maximum(y0 - y, y - y0 - 19)) - .4), cave_col, (a - .5, a + 12.5, y0 - .5, y0 + 19.5, -1.5, 18), .15)
    spots = [(-13.5, -6.5, .1, .9), (-3.5, -10.2, .1, 1.1), (3.5, -10.4, 0, .8), (12.4, -1.6, 0, 1.0), (13.2, 4.6, 0, .8), (-2.8, 9.8, 0, 1.1), (-9.5, 7.4, 0, .9), (-1.9, 4.2, -.1, .5), (7.5, -2.5, -.1, .45), (-14.6, -1.2, 0, .8), (34.8, -11, 0, .6), (-25, 9, 0, .55)]
    boulders(c, spots, 3, 9)
    old = c.parts[-len(spots):]; c.parts[-len(spots):] = [(d, (lambda x, y, z: mix(cave_col(x, y, z + .5), 0x3A3850, .1)), b, k) for d, _, b, k in old]   # no snow down here
    hi = sculpt(c); low = hi['low'] * Sc; print('cave', len(hi.data.polygons), '%.0fs' % (time.time() - t0), flush=True)
    def hidden(q, nn): p = q * Sc; return air(p[:, 0], p[:, 1], p[:, 2] + low) > 1.05
    cull(hi, hidden)
    if prev:
        hi.scale = (Sc,) * 3; hi.location.z = low
        preview([hi], [], prev, {'cage': ((-9, -4, 6), (6, 3, 1.5)), 'station': ((-12, -5, 1.7), (6, 3, 2)), 'back': ((13, -3, 1.7), (-9, -3, 3)), 'loop': ((23, -8.7, 1.7), (31, 0, 1.5)), 'pocket': ((-16, 4, 1.7), (-24, 7, 1.4)), 'up': ((-9, -3, 1.6), (-9, -4.4, 10))}); sys.exit()
    lo = bake([hi], [100000], 8192, 'MineRock')['MineRock']; lo.data = lo.data.copy(); lo.data.transform(Matrix.Translation((0, 0, low)) @ Matrix.Scale(Sc, 4)); lo.location = (0, 0, 0); lo.name = lo.data.name = 'NoColRock'; crumbs(lo)
    col = lo.copy(); col.data = lo.data.copy(); bpy.context.collection.objects.link(col); cut(col, 14000); col.data.materials.clear(); col.name = col.data.name = 'RockCol'
    w = disc('NoColWater', (LAKE[0], LAKE[1], -.17), (LAKE[2] * 1.12, LAKE[3] * 1.12), 48); looks(w, 'CaveWater', 0x3E6FA8)
    only(lo, col, w); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'mine_cave.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('SHOP OK: mine_cave %.0fs' % (time.time() - t0)); sys.exit()

def along(P, step, start=0.0):   # places every `step` m along a line: (x, y, 0, yaw that points -Y down it)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P[:, :2], axis=0).T))]); out = []
    for t in np.arange(start, s[-1], step):
        i = min(int(np.searchsorted(s, t, 'right')) - 1, len(P) - 2); k = (t - s[i]) / (s[i + 1] - s[i]); p = P[i] * (1 - k) + P[i + 1] * k; d = P[i + 1] - P[i]; out.append((float(p[0]), float(p[1]), 0, math.degrees(math.atan2(d[0], -d[1]))))
    return out
if KEY == 'works':
    SIZE = 4096; loop = WAYS[0][0]; sets = along(loop, 3.6, 2.6)[:-1] + along(WAYS[1][0], 3.4, 2.4)[:1] + along(WAYS[2][0], 3.4, 2.6)[:2]
    @piece('set', 4.4, 2600, *sets)
    def _(c):   # two props and a cap, a wedge at each end
        q = grain(0x8A6A4C, 0x5E4430, 2, 30, .55)
        for g in (-1, 1): c.rod((g * 1.62, 0, -.3), (g * 1.38, 0, 2.62), .125, q); c.rod((g * 1.43, 0, 2.05), (g * .95, 0, 2.62), .06, q); c.box((g * 1.36, 0, 2.60), (.34, .20, .06), oak(), .015)
        c.rod((-1.68, 0, 2.76), (1.68, 0, 2.76), .135, grain(0x8A6A4C, 0x5E4430, 0, 30, .55)); [c.box((x, 0, 2.86), (.24, .8, .05), weathered(1), .015) for x in (-1.0, -.5, 0, .5, 1.0)]
    SOLID += [(x + g * 1.52 * math.cos(math.radians(a)), y + g * 1.52 * math.sin(math.radians(a)), 0, .28, .28, 2.6) for x, y, _, a in sets for g in (-1, 1)]
    @piece('track', 3.2, 2600, *along(loop, 2.0, 1.0)[:-1], *along(np.array([(-6.6, -5.4), (0, -6.6), (7, -7), (13, -6)], float), 2.0, 1.0))
    def _(c):
        for y in (-.75, -.25, .25, .75): c.box((0, y, -.05), (1.15, .19, .09), weathered(0), .025)
        for g in (-1, 1): c.box((g * .36, 0, .04), (.045, 2.04, .075), 0x6E5A50, .010); c.box((g * .36, 0, .03), (.10, 2.04, .02), 0x6E5A50, .006)
    lamps = [(x, y, 2.62, a) for x, y, _, a in sets[::2]]
    @piece('lantern', 1.6, 1200, *lamps)
    def _(c):
        c.rod((0, 0, 0), (0, 0, -.20), .010, IRON)
        with c.at((0, 0, -.46)): c.lathe([(0, .20), (.15, .20), (.05, .28), (0, .29)], IRON, r=.008); c.cyl((0, 0, -.06), .10, .035, IRON, .008); [c.rod((.082 * math.cos(a), .082 * math.sin(a), -.04), (.082 * math.cos(a), .082 * math.sin(a), .21), .009, IRON) for a in (.8, 2.4, 3.9, 5.5)]
    @glows('VillageLamp', 0xFFC878, 3.0, 1.2, 160, *[(x, y, 2.23, a) for x, y, _, a in lamps], (-7.35, -5.6, 2.13, 0), (-10.6, -5.6, 2.13, 0))
    def _(c): c.ball((0, 0, 0), (.055, .055, .085), 0)
    LAMPS += [(x, y, 2.2, a) for x, y, _, a in lamps] + [(-7.35, -5.6, 2.1), (-10.6, -5.6, 2.1)]
    X, Y = CAGE
    @piece('station', 6, 9000, (X, Y, 0, 0))
    def _(c):   # where the cage lands: a kerb of timber, two guides up to the roof, a lamp each side of the way out
        for g in (-1, 1): c.box((g * 1.22, 0, -.1), (.16, 2.6, .22), tar(1), .02); c.box((g * 1.20, 0, 0), (.12, .12, 9.4), tar(2), .02)
        c.box((0, 1.24, -.1), (2.6, .16, .22), tar(0), .02)
        for g in (-1, 1): c.rod((g * 1.63, -1.6, -.2), (g * 1.63, -1.6, 2.75), .09, oak(2)); c.line([(g * 1.63, -1.6, 2.55), (g * 1.63, -1.62, 2.62), (g * 1.62, -1.6, 2.52)], .02, IRON, n=2)
        c.rod((-1.85, -1.6, 2.72), (1.85, -1.6, 2.72), .09, oak(0)); c.box((0, -1.72, 2.74), (1.9, .07, .36), wood(0x2F4A4C, 0x22383A), .025); c.text('UP AND OUT', (0, -1.76, 2.92), .17, 0xF2E2B8, .014)
        for g in (-1, 1): 
            with c.at((g * 1.63, -1.6, 2.10)): c.rod((0, 0, .55), (0, 0, .28), .010, IRON); c.lathe([(0, .20), (.15, .20), (.05, .28), (0, .29)], IRON, r=.008); c.cyl((0, 0, -.06), .10, .035, IRON, .008); [c.rod((.082 * math.cos(a), .082 * math.sin(a), -.04), (.082 * math.cos(a), .082 * math.sin(a), .21), .009, IRON) for a in (.8, 2.4, 3.9, 5.5)]
    SOLID += [(X + g * 1.63, Y - 1.6, 0, .2, .2, 2.7) for g in (-1, 1)] + [(X + g * 1.24, Y, 0, .16, 2.5, 2.4) for g in (-1, 1)] + [(X, Y + 1.24, 0, 2.5, .16, 2.4)]
    @piece('lining', 4, 9000, *[(X, Y, 9.2 + 2.0 * k, 0) for k in range(9)])
    def _(c):   # the shaft's boards, two metres of them, a ladder up one side
        q = grain(0x7A5C44, 0x4E3A2C, 2, 24, .55)
        for g in (-1, 1): c.box((g * 1.47, 0, 0), (.08, 3.0, 2.02), tar(1), .01); c.box((0, g * 1.47, 0), (3.0, .08, 2.02), tar(0), .01)   # no daylight between the boards
        for i, u in enumerate(np.arange(-1.2, 1.21, .30)):
            for g in (-1, 1): c.box((g * 1.42, u, 0), (.07, .285, 2.02), q, .012); c.box((u, g * 1.42, 0), (.285, .07, 2.02), q, .012)
        for z in (.35, 1.35):
            for g in (-1, 1): c.box((g * 1.34, 0, z), (.09, 2.7, .14), tar(1), .015); c.box((0, g * 1.34, z), (2.7, .09, .14), tar(0), .015)
        for g in (-1, 1): c.box((.5 + g * .2, 1.24, 0), (.05, .05, 2.02), oak(2), .01)
        [c.rod((.3, 1.24, .15 + .33 * k), (.7, 1.24, .15 + .33 * k), .018, oak(0)) for k in range(6)]; [c.box((g * 1.20, 0, 0), (.12, .12, 2.02), tar(2), .015) for g in (-1, 1)]
    @piece('walk', 5, 3600, (1.0, .2, 0, 14))
    def _(c): [c.box((0, -.9 + .225 * k, .02), (1.3, .21, .06), weathered(0), .014) for k in range(9)]; [c.rod((g * .55, 1.0, -.5), (g * .55, 1.0, .75), .05, tar(2)) for g in (-1, 1)]; [c.rod((g * .55, -.4, -.3), (g * .55, -.4, .75), .05, tar(2)) for g in (-1, 1)]; [rope(c, [(g * .55, 1.0, .68), (g * .56, .3, .55), (g * .55, -.4, .68)], .018) for g in (-1, 1)]   # a little jetty over the water's edge
    SOLID.append((1.0, .2, -.6, 1.3, 1.9, .68))
    def wall(x, y, deg, back):   # from (x, y) toward deg until the rock, then `back` m off it, turned to face the way it came
        a = math.radians(deg); t = 0.
        while t < 20 and air(*(np.array([v]) for v in (x + math.cos(a) * t, y + math.sin(a) * t, .7)))[0] < -.05: t += .05
        t -= back; px, py = x + math.cos(a) * t, y + math.sin(a) * t; return (px, py, float(floor_(np.array([px]), np.array([py]))[0]) - .03, deg - 90)
    mid = lambda k: tuple(loop[int(len(loop) * k)][:2])
    EXTRA['Vein'] = [wall(*q, .75) for q in ((0, -4, -88), (7, -4, -62), (8, 0, -14), (-6, 4, 108), (1, 7, 92), (-8, 3, 160), (-7, -6, -72), (9, 5, 38), (*mid(.22), -70), (*mid(.42), 20), (*mid(.62), 60), (37, -9, -20), (37, -9, 60), (-23, 7, 170), (-23, 7, 80))]
    EXTRA['Great'] = [wall(-2, 3, 128, 2.1), wall(10, 2, 22, 1.5), wall(2, -5, -76, 1.4), wall(-23, 7, 230, 1.0), wall(37, -9, -80, 1.0), wall(-9, -4, 200, 1.4)]
    EXTRA['Digger'] = [(11.2, -8.6, 0, 40)]; EXTRA['Rest'] = [(-4.6, -8.4, 0, 150)]; EXTRA['Station'] = [(X, Y, 0)]; EXTRA['Out'] = [(X, Y - 2.4, 0)]
    for k, L in EXTRA.items(): print(k, [(round(q[0], 1), round(q[1], 1), round(q[2], 2)) for q in L])
    VIEWS = {'station': ((-9, -11, 2.0), (-9, -4, 2.0)), 'loop': ((20, -8.8, 1.7), (30, -4, 1.4)), 'all': ((3, -30, 38), (3, 0, 0))}


# ---------------------------------------------------------------- crystals, gems, and what you hold: flat facets, coloured in the game
def crystal(V, F, C, base, d, L, r, seed, flat=1.0):   # a six-sided column with a slanted point, growing from `base` along d
    rng = np.random.default_rng(seed); d = np.array(d, float); d /= np.linalg.norm(d); u = np.cross(d, (0, 0, 1) if abs(d[2]) < .9 else (1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(d, u); b = len(V); base = np.array(base, float); n = 6; rr = r * rng.uniform(.82, 1.15, n)
    rings = [(-.12 * L, 1.0), (.10 * L, 1.06), (L * rng.uniform(.70, .80), .92)]
    for s, k in rings:
        for i in range(n): a = i * tau / n; V.append(tuple(base + d * s + (u * math.cos(a) + v * math.sin(a) * flat) * rr[i] * k)); C.append(max(0, s / L))
    tip = base + d * L + (u * rng.uniform(-.25, .25) + v * rng.uniform(-.25, .25)) * r; V.append(tuple(tip)); C.append(1.0)
    for q in range(len(rings) - 1):
        for i in range(n): j = (i + 1) % n; F.append((b + q * n + i, b + q * n + j, b + (q + 1) * n + j, b + (q + 1) * n + i))
    t = b + (len(rings) - 1) * n; F.extend((t + i, t + (i + 1) % n, b + len(rings) * n) for i in range(n))
def glassy(name, V, F, C, mat='Crystal'):   # flat-shaded; vertex colour r: how far up the crystal
    o = mesh_of(name, V, F); a = o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', np.array([(q, q, q, 1) for q in C], np.float32).ravel()); m = bpy.data.materials.get(mat) or principled(mat, 0xFFFFFF, .15)[0]; o.data.materials.append(m); o.data.shade_flat(); import bmesh; bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); return o
def gem(name, table, girdle, crown, pav, n, sq=1.0, step=False):   # a cut stone about 1 across: table and girdle radii, heights over and under it
    V, F, C = [], [], []; ring = lambda r, z, o=0.0: [V.append((r * math.cos((i + o) * tau / n), r * sq * math.sin((i + o) * tau / n), z)) or C.append(.5 + z) or len(V) - 1 for i in range(n)]
    h = 0 if step else .5; T, M, G, G2 = ring(table, crown), ring((table + girdle) * .53, crown * .55, h), ring(girdle, .03), ring(girdle, -.03); F.append(tuple(T))
    if step: [F.append((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n])) for a, b in ((T, M), (M, G)) for i in range(n)]
    else: [F.extend([(T[i], M[i], T[(i + 1) % n]), (M[i], G[(i + 1) % n], T[(i + 1) % n]), (M[i], T[i], G[i]), (G[i], G[(i + 1) % n], M[i])]) for i in range(n)]
    [F.append((G[i], G2[i], G2[(i + 1) % n], G[(i + 1) % n])) for i in range(n)]; P_ = ring(girdle * .52, -pav * .58, h); V.append((0, 0, -pav)); C.append(0); t = len(V) - 1
    if step: [F.append((G2[i], P_[i], P_[(i + 1) % n], G2[(i + 1) % n])) for i in range(n)]
    else: [F.extend([(G2[i], P_[i], G2[(i + 1) % n]), (P_[i], P_[(i + 1) % n], G2[(i + 1) % n])]) for i in range(n)]
    [F.append((P_[i], t, P_[(i + 1) % n])) for i in range(n)]; return glassy(name, V, F, C, 'Gem')
if KEY == 'gems' and __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True); obs = []; rng = np.random.default_rng(12)
    # veins you mine: grown on a rock face, +Z out of it here (the game turns it), in four parts that break off one by one
    for k in range(4):
        parts = [([], [], []) for _ in range(4)]; r2 = np.random.default_rng(40 + k)
        for i in range(26):
            a, r = r2.uniform(0, tau), .42 * math.sqrt(r2.uniform(0, 1)); x, y = r * math.cos(a) * 1.25, r * math.sin(a); L = (.52 - .62 * r) * r2.uniform(.6, 1.15) + .10; q = parts[int((a / tau) * 3) + 1 if r > .15 else 0]; crystal(*q, (x, y, 0), (x * 1.3 + r2.normal(0, .12), y * 1.3 + r2.normal(0, .12), .62), L, L * r2.uniform(.13, .19) + .012, 100 * k + i)
        for j, q in enumerate(parts): q[0] and obs.append(glassy('Vein%d_%d' % (k, j), *q))
    # the great ones that light the cavern
    for k, spec in enumerate(([((0, 0, 0), (.10, .05, 1), 5.4, .62), ((.7, .1, 0), (.55, .1, 1), 3.4, .42), ((-.6, .2, 0), (-.5, .1, 1), 3.9, .46), ((.1, -.7, 0), (.05, -.7, 1), 2.6, .34), ((-.4, -.5, 0), (-.6, -.7, 1), 1.9, .28), ((.6, -.5, 0), (.8, -.5, 1), 1.7, .25), ((.1, .7, 0), (.2, .8, 1), 2.2, .30)],
                              [((0, 0, 0), (.35, 0, 1), 3.1, .40), ((-.5, 0, 0), (-.4, .1, 1), 2.4, .33), ((.3, -.5, 0), (.4, -.6, 1), 1.6, .24), ((-.2, -.5, 0), (-.3, -.8, 1), 1.3, .20), ((.6, .3, 0), (1, .4, 1), 1.5, .20), ((-.2, .5, 0), (-.1, .7, 1), 1.8, .25)],
                              [((.35 * math.cos(a) * s, .35 * math.sin(a) * s, 0), (math.cos(a) * s * .8, math.sin(a) * s * .8, 1), 1.25 - .5 * s + .2 * math.sin(a * 5), .15 - .04 * s) for s in (.15, 1.0) for a in np.arange(7) * tau / 7 + s])):
        q = ([], [], []); [crystal(*q, *p, 900 + 10 * k + i) for i, p in enumerate(spec)]; obs.append(glassy('Great%d' % k, *q))
    q = ([], [], []); crystal(*q, (0, 0, -.5), (.05, .02, 1), 1.0, .36, 77); obs.append(glassy('Rough', *q, 'Gem'))
    obs += [gem('Cut_round', .30, .50, .17, .42, 8), gem('Cut_emerald', .30, .50, .15, .34, 8, .74, True), gem('Cut_oval', .28, .50, .16, .38, 10, .72), gem('Cut_square', .34, .52, .15, .40, 4, 1.0, True), gem('Cut_star', .26, .50, .20, .44, 12)]
    c = Clay('PickClay', .0030, 2600); pickaxe(c)
    g = Clay('GeodeClay', .0032, 1500); g.ball((0, 0, .10), (.115, .105, .10), stony(0x8E8078, 0x6A5E58, 24, .6), .01, .008, 34)
    h = Clay('HalfClay', .0032, 1800); h.P(lambda x, y, z: smax(smax(ell(x, y, z, (0, 0, .10), (.115, .105, .10)) - .006 * noise(x, y, z, 34), z - .105, .004), -ell(x, y, z, (0, 0, .115), (.080, .072, .078)), .004), lambda x, y, z: mix(stony(0x8E8078, 0x6A5E58, 24, .6)(x, y, z), 0xF0EAE0, ss(z, .096, .102)), (-.13, .13, -.12, .12, 0, .11))
    n = Clay('NightLampClay', .0030, 2600); n.lathe([(0, 0), (.095, 0), (.10, .02), (.07, .045), (.075, .07), (0, .075)], oak(), r=.006); n.torus((0, 0, .062), .072, .008, BRASS); n.torus((0, 0, .012), .098, .006, BRASS)
    his = [sculpt(v) for v in (c, g, h, n)]; lows = {o.name: o['low'] for o in his}; los = bake(his, [2600, 1500, 1800, 2600], 1024, 'MineSmall')
    for k, o in los.items(): o.data = o.data.copy(); o.data.transform(Matrix.Translation((0, 0, lows[k]))); o.location = (0, 0, 0); o.name = o.data.name = k; obs.append(o)
    q = ([], [], []); r2 = np.random.default_rng(5)   # what lines a geode's hollow, and the lamp's crystal
    for i in range(46): a, e = r2.uniform(0, tau), r2.uniform(.15, 1.35); d = np.array((math.cos(a) * math.sin(e), math.sin(a) * math.sin(e), -math.cos(e))); crystal(*q, d * .076 + (0, 0, .112), -d + r2.normal(0, .25, 3), r2.uniform(.018, .034), .0075, i)
    obs.append(glassy('GeodeHeart', *q)); q = ([], [], []); [crystal(*q, (.022 * math.cos(a) * s, .022 * math.sin(a) * s, .07), (math.cos(a) * s * .5, math.sin(a) * s * .5, 1), .25 - .11 * s, .030 - .010 * s, 60 + i) for i, (s, a) in enumerate([(0, 0)] + [(1, k * tau / 6) for k in range(6)])]; obs.append(glassy('LampHeart', *q))
    only(*obs); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'mine_gems.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('SHOP OK: mine_gems', len(obs)); sys.exit()


# ---------------------------------------------------------------- the yeti's den: a hollow in a heap of great rocks, its mouth toward -Y
DEN = dict(mound=(7.2, 6.6, 5.0), hollow=(4.3, 4.2, 3.3))
def den_air(x, y, z): return smin(ell(x, y, z, (0, .4, .1), DEN['hollow']), np.maximum(np.hypot(x / 1.0 - .25 * np.sin(y * .5), np.maximum(z - 1.2, 0) * 1.05) - 1.75, y - .5), .8)
if KEY == 'den' and __name__ == '__main__':
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); prev = opt('--preview'); Sd = 16.0
    c = Big('DenRock', Sd, .0062 if prev else .0042, 30000); rr = lambda x, y, z: carve(x, y, z, (4.2, 4.2, 2.3), .60, .36, 21) + .3 * carve(x, y, z, (1.5, 1.5, .9), .4, .35, 4) + .5 * noise(x, y, z, .55)   # great slabs, not cobbles
    f = lambda x, y, z: smax(smax(ell(x, y, z, (0, .6, -.2), DEN['mound']) + rr(x, y, z), -.9 - z, .1), -smax(den_air(x, y, z) + .55 * rr(x + 5, y, z) * ss(z, .2, 1.2), .02 * noise(x, y, z * 0, 2) - z, .12), .15)
    def col(x, y, z):
        inside = ss(-den_air(x, y, z), -.75, -.35) * ss(y, -5.6, -4.6); q = rocky(f, .16, .74, warm=.4, seed=21, size=(4.2, 4.2, 2.3))(x, y, z); s = mix(mix(paint(len(x), 0x6E6A72), 0x4C4A54, ss(noise(x, y, z, 1.4), -.1, .9)), 0x8E7C6C, .5 * ss(noise(x + 3, y, z, .9), .1, .8)); fl = (1 - ss(z, .12, .35)) * inside
        q = q * (1 - inside[:, None]) + s * inside[:, None]; return mix(q, 0x7A6654, .8 * fl)
    c.P(f, col, (-8, 8, -7.6, 7.8, -1, 5.6), .06); boulders(c, [(-3.3, -5.7, .1, 1.35, .95), (3.4, -5.3, .1, 1.5, .9), (-5.7, -3.8, .0, 1.4, .8), (5.9, -2.8, .0, 1.3, .85), (2.7, -6.8, -.05, .55), (-2.7, -7.0, -.05, .4), (-6.9, .5, .0, 1.3, .9)], 5, .78)
    for i, (x, l) in enumerate(((-1.3, .5), (-.9, .85), (-.5, .55), (.1, .4), (.55, .9), (.95, .6), (1.3, .35))): c.rod((x, -5.45 + .1 * (i % 2), 3.15 - .25 * abs(x)), (x, -5.45 + .1 * (i % 2), 3.0 - .25 * abs(x) - l), .075, ICE, .02, k=.06)
    b = Big('DenHome', 5.0, .0026, 14000)   # what he keeps: a bed of furs and quilts, bowls licked clean, a lamp, a shelf of lost mittens
    fur = lambda a, d: (lambda x, y, z: mix(paint(len(x), a), d, .55 * ss(noise(x * .5, y * 2, z, 19) + .6 * noise(x, y, z, 38), -.1, .8)))
    with b.at((0, 1.6, 0)):
        for (x, y, z), r, a, d, t in (((0, 0, .06), (2.25, 1.35, .20), 0x8A6A50, 0x5E4634, 0), ((-.5, .2, .16), (1.7, 1.1, .17), 0xC9B49A, 0x9A8468, 14), ((.55, -.1, .20), (1.6, 1.0, .16), 0x6E5A4C, 0x4A3A30, -10)):
            with b.at((x, y, z), az=t): b.P(lambda X, Y, Z, r=r: ell(X, Y, Z, (0, 0, 0), r) - .05 * noise(X, Y, Z, 4) - .020 * noise(X * .5, Y * 2, Z, 19) - .012 * noise(X, Y, Z, 38), fur(a, d), (-r[0] - .1, r[0] + .1, -r[1] - .1, r[1] + .1, -.15, r[2] + .1), .03)
        b.ball((-1.55, .15, .42), (.42, .62, .20), check(0xB8433A, 0xF0E8D8, .16), .02, .02, 6); b.ball((-1.70, -.05, .60), (.34, .50, .15), 0x5F8C7C, .02, .015, 7)
    with b.at((-2.7, -.9, 0)): [b.cup((x, y, z), .19, .13, q, .02, .12) for x, y, z, q in ((0, 0, 0, 0xB4663E), (0, 0, .055, 0x4F6F88), (.02, 0, .11, 0xC99A62), (.42, .15, 0, 0xB4663E))]; b.rod((.38, .10, .10), (.72, -.08, .22), .02, oak()); b.ball((.36, .11, .10), (.05, .035, .02), oak())
    with b.at((2.75, .1, 0)):
        b.cyl((0, 0, 0), .42, .50, lambda x, y, z: mix(grain(0x7A5236, 0x4A301E, 2, 40, .6)(x, y, z), 0xD9B27C, (z > .47).astype(float)), .02); b.lathe([(0, .50), (.11, .50), (.10, .54), (.03, .56), (.10, .60), (0, .60)], BRASS, r=.008); b.lathe([(0, .82), (.12, .82), (.04, .92), (0, .92)], IRON, r=.008); [b.rod((.08 * math.cos(a), .08 * math.sin(a), .60), (.08 * math.cos(a), .08 * math.sin(a), .83), .008, IRON) for a in (.8, 2.4, 3.9, 5.5)]
        b.ball((-.26, .1, .53), (.10, .07, .05), 0xE0A62C); b.ball((.24, -.16, .54), (.09, .07, .055), 0xE88CA8)
    for i, (x, q) in enumerate(((-1.5, 0xB8433A), (-1.0, 0x5F8C7C), (-.45, 0xE0A62C), (.1, 0x4F6F88), (.65, 0xB8433A), (1.15, 0xF0E8D8))): b.box((x, 3.55, 1.72), (.03, .04, .09), 0xD8B47A, .006); b.ball((x, 3.55, 1.60), (.075, .035, .11), q, .01); b.ball((x + .075, 3.55, 1.57), (.03, .028, .05), q, .01)
    rope(b, [(-2.75, 3.45, 2.0), (-1.9, 3.56, 1.84), (-.2, 3.55, 1.72), (1.7, 3.56, 1.84), (2.6, 3.45, 2.0)], .014)
    his = [sculpt(c), sculpt(b)]; lows = [his[0]['low'] * Sd, his[1]['low'] * 5.0]; print('den', '%.0fs' % (time.time() - t0), flush=True)
    if prev:
        for o, s, l in zip(his, (Sd, 5.0), lows): o.scale = (s,) * 3; o.location.z = l
        preview(his, [], prev, {'front': ((3, -15, 3.2), (0, 0, 2)), 'mouth': ((0, -8, 1.7), (0, 1, 1.4)), 'in': ((0, -3.4, 1.8), (0, 2, 1.0)), 'back': ((-10, 10, 7), (0, 0, 1.5))}); sys.exit()
    los = {**bake([his[0]], [34000], 4096, 'DenRock'), **bake([his[1]], [14000], 2048, 'DenHome')}; out = []
    for nm, s, l in (('DenRock', Sd, lows[0]), ('DenHome', 5.0, lows[1])): o = los[nm]; o.data = o.data.copy(); o.data.transform(Matrix.Translation((0, 0, l)) @ Matrix.Scale(s, 4)); o.location = (0, 0, 0); o.name = o.data.name = 'NoCol' + nm; out.append(o)
    crumbs(out[0], 400, 3.0); col = out[0].copy(); col.data = out[0].data.copy(); bpy.context.collection.objects.link(col); cut(col, 5000); col.data.materials.clear(); col.name = col.data.name = 'DenCol'
    fl = mesh_of('NoColDenFlame', *(lambda s: ([(0, 0, .085), (0, 0, -.06), *[(.045 * math.cos(a), .045 * math.sin(a), 0) for a in np.arange(8) * tau / 8]], [(0, 2 + i, 2 + (i + 1) % 8) for i in range(8)] + [(1, 2 + (i + 1) % 8, 2 + i) for i in range(8)]))(0)); fl.data.transform(Matrix.Translation((2.75, .1, .69))); fl.data.materials.append(glowmat('VillageLamp', 0xFFC878, 3.0))
    EXTRA.update({'Bed': [(0, 1.5, .36)], 'Lamp': [(2.75, .1, .75)], 'Mouth': [(0, -6.2, 0)]}); only(*out, col, fl, *marks()); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'mine_den.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP'); print('SHOP OK: mine_den %.0fs' % (time.time() - t0)); sys.exit()

if KEY == 'yardglow':   # what shines in the yard's lamps and brazier: Glow_<gear>, laid over NoColGear_<gear>
    bpy.ops.wm.read_factory_settings(use_empty=True); rng = np.random.default_rng(12)
    def turned(prof, at, lean=(0, 0), n=10):   # a flame or a coal: a small lathe that leans as it rises
        v = [(at[0] + r * math.cos(k * tau / n) + lean[0] * (z / prof[-1][1]) ** 2, at[1] + r * math.sin(k * tau / n) + lean[1] * (z / prof[-1][1]) ** 2, at[2] + z) for r, z in prof for k in range(n)]
        return v, [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(len(prof) - 1) for k in range(n)]
    def join(parts):
        V, F = [], []
        for v, f in parts: F += [tuple(q + len(V) for q in g) for g in f]; V += v
        return V, F
    flame = lambda h, w: [(.001, 0), (w * .7, h * .08), (w, h * .26), (w * .78, h * .50), (w * .36, h * .78), (.001, h)]
    coal = lambda r: [(.001, 0), (r * .8, r * .2), (r, r * .7), (r * .7, r * 1.2), (.001, r * 1.4)]
    lamp = join([turned(flame(.17, .048), (0, -.42, 1.99))])
    fire = join([turned(coal(rng.uniform(.05, .085)), (r * math.cos(a), r * math.sin(a), .50), n=8) for k in range(20) for r, a in [(.30 * math.sqrt((k + .5) / 20), k * 2.4)]]
                + [turned(flame(h, w), (x, y, .56), (lx, ly)) for x, y, h, w, lx, ly in ((0, 0, .52, .115, .05, .02), (.13, .06, .36, .080, .03, .06), (-.12, .08, .40, .085, -.06, .03), (.03, -.14, .34, .080, .02, -.06), (-.10, -.09, .27, .065, -.05, -.03))])
    out = []
    for nm, (v, f), m in (('NoColGlow_lamp', lamp, glowmat('VillageLamp', 0xFFC878, 3.0)), ('NoColGlow_fire', fire, glowmat('VillageEmber', 0xFF8A3A, 3.0))):
        o = mesh_of(nm, v, f); o.data.materials.append(m); [setattr(q, 'use_smooth', True) for q in o.data.polygons]; out.append(o)
    only(*out); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'mine_yardglow.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False); print('SHOP OK: mine_yardglow'); sys.exit()

if __name__ == '__main__':
    S_.build('mine_' + KEY, views=VIEWS, movers=MOVERS, size=SIZE, solids=lambda: [*rooms(), *marks()])
