"""
The valley train (2.0, Kevin's reference picture, 2026-12-24; docs/superpowers/specs/2026-12-24-valley-train-design.md): a black
ten-wheeler with a diamond stack, brass bands and a maple leaf on its nose, and five black carriages. No coal tender: Kevin had it
replaced by a carriage like the others.
Its shapes come from train_kit.py. Modelled live through the Blender MCP; this script is that model, run it there or alone:

  blender.exe -b --factory-startup --python build_train.py -- <out_dir>
"""
import bpy, math, os, random, sys
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import importlib, train_kit; importlib.reload(train_kit)
from train_kit import *

BY, BR = Z(806), .74                    # the boiler's middle and radius
DRIVE_R, DRIVE_Z = .765, .765
DRIVERS = [Y(407), Y(535), Y(657)]
CRANK = .27                             # how far out the rods are pinned
GAUGE_X = .76                           # a wheel's middle
SIDES = (-1, 1)


def grab(p, at, z0, z1, wall):   # an upright brass handrail, held to the wall top and bottom
    p.rod((*at, z0), (*at, z1), .02, 'Brass')
    for z in (z0 + .05, z1 - .05): p.rod((*wall, z), (*at, z), .016, 'Brass', 5)

def engine():
    root = empty('Engine'); p = Part('EngineBody', parent=root); n = 16
    # ---- frame and boiler
    for s in SIDES: p.box((s * .50, Y(745), Z(905)), (s * .62, Y(200), Z(872)), 'IronDark'); p.box((s * .60, Y(756), Z(950)), (s * .67, Y(300), Z(936)), 'IronDark', .008)
    p.box((-.5, Y(745), Z(896)), (.5, Y(230), Z(866)), 'IronDark')
    p.lathe([(BR, Y(650)), (BR, Y(212))], 'Iron', 'Y', (0, 0, BY), n)
    p.lathe([(BR + .05, Y(214)), (BR + .05, Y(168)), (BR - .01, Y(158))], 'Iron', 'Y', (0, 0, BY), n)                          # the smokebox
    p.lathe([(BR - .10, Y(162)), (BR - .10, Y(152)), (BR - .15, Y(148)), (BR - .30, Y(147))], 'IronEdge', 'Y', (0, 0, BY), n)   # its door
    p.lathe([(BR - .27, Y(150)), (BR - .27, Y(143)), (BR - .31, Y(140))], 'Iron', 'Y', (0, 0, BY), n)
    maple(p, (0, Y(141), BY + .015), .27)
    p.prism([(-.62, Z(878)), (.62, Z(878)), (.50, BY - .55), (-.50, BY - .55)], Y(262), Y(178), 'Iron', 'Y', .02)                                # the saddle it sits on
    for i in range(14):
        a = (i + .5) / 14 * math.tau; p.lathe([(.032, 0), (.032, .025), (.018, .04)], 'IronEdge', 'Y', (math.cos(a) * (BR - .035), Y(158), BY + math.sin(a) * (BR - .035)), 6)
    for z in (.27, -.27): p.box((.40, Y(152), BY + z - .045), (.70, Y(140), BY + z + .045), 'IronEdge', .012)                  # the door's hinges
    p.box((-.60, Y(149), BY - .035), (-.46, Y(136), BY + .035), 'IronEdge', .01)
    for px in (287, 427, 580):
        p.ring(BR - .02, BR + .028, Y(px + 7), Y(px - 7), 'Brass', 'Y', (0, 0, BY), n, bevel=.006)
    p.prism([(Y(650), Z(872)), (Y(650), Z(800)), (Y(560), Z(800)), (Y(560), Z(872))], -.62, .62, 'Iron')                       # the firebox, down between the wheels
    # ---- on top: stack, domes, bell, lamp
    ST = Y(229)
    p.lathe([(.44, BY + BR - .13), (.44, Z(742)), (.39, Z(735)), (.325, Z(733)), (.325, Z(700)), (.745, Z(651)), (.745, Z(647)), (.62, Z(626)), (.52, Z(626)), (.46, Z(640)), (0, Z(642))], 'Iron', 'Z', (0, ST, 0), 10)
    p.lathe([(.36, Z(706)), (.36, Z(699))], 'IronEdge', 'Z', (0, ST, 0), 10)
    for c, w, top in ((369, .43, 685), (538, .38, 692)):
        p.lathe([(w + .05, BY + BR - .14), (w + .05, Z(741)), (w, Z(737)), (w, Z(top + 18)), (w + .035, Z(top + 16)), (w + .035, Z(top + 13)), (w * .95, Z(top + 9)), (w * .82, Z(top + 5)), (w * .60, Z(top + 2)), (w * .32, Z(top + .5)), (0, Z(top))], 'Iron', 'Z', (0, Y(c), 0), 10)
        p.lathe([(.10, Z(top + 3)), (.10, Z(top - 5)), (.135, Z(top - 6)), (.135, Z(top - 11)), (.09, Z(top - 13)), (0, Z(top - 13))], 'Brass', 'Z', (0, Y(c), 0), 8)
    B = Y(457)                                                                                                                 # the bell in its yoke
    p.box((-.13, B - .40, BY + BR - .03), (.13, B + .40, BY + BR + .045), 'Iron')
    p.pipe([(0, B - .34, BY + BR), (0, B - .27, Z(720)), (0, B - .16, Z(698)), (0, B, Z(693)), (0, B + .16, Z(698)), (0, B + .27, Z(720)), (0, B + .34, BY + BR)], .030, 'IronEdge')
    p.lathe([(.215, Z(738)), (.215, Z(736)), (.165, Z(730)), (.135, Z(716)), (.10, Z(706)), (.045, Z(702)), (.045, Z(696)), (0, Z(695))], 'Brass', 'Z', (0, B, 0), 10)
    p.lump((0, B, Z(740)), .05, 'IronDark', 0)
    L = Z(722)                                                                                                                 # the headlamp
    p.box((-.17, Y(196), BY + BR - .06), (.17, Y(152), L - .24), 'IronDark'); p.box((-.27, Y(188), L - .28), (.27, Y(150), L + .26), 'Iron', .05)
    p.lathe([(.29, Y(152)), (.30, Y(136)), (.23, Y(135)), (.22, Y(141)), (0, Y(141))], 'Brass', 'Y', (0, 0, L), 12)
    p.lathe([(.225, Y(142)), (.20, Y(136)), (.12, Y(133)), (0, Y(132))], 'TrainLamp', 'Y', (0, 0, L), 12)
    p.lathe([(.14, L + .25), (.14, L + .30), (.09, L + .32), (.09, L + .38), (0, L + .39)], 'IronEdge', 'Z', (0, Y(168), 0), 8)
    # ---- running boards, handrails, pipes
    for s in SIDES:
        a, b = s * .66, s * 1.16
        p.box((a, Y(782), Z(840)), (b, Y(325), Z(828)), 'IronEdge'); p.box((s * 1.06, Y(782), Z(848)), (s * 1.13, Y(326), Z(838)), 'Iron', .006)
        p.prism([(Y(332), Z(829)), (Y(332), Z(842)), (Y(318), Z(860)), (Y(212), Z(862)), (Y(206), Z(885)), (Y(194), Z(885)), (Y(202), Z(850)), (Y(314), Z(848))], a, b - s * .03, 'IronEdge')
        p.pipe([(s * (BR + .09), Y(600), BY + .12), (s * (BR + .09), Y(300), BY + .12)], .022, 'IronEdge')
        for px in (315, 400, 490, 595): p.rod((s * (BR - .06), Y(px), BY + .12), (s * (BR + .12), Y(px), BY + .12), .03, 'IronEdge')
        p.pipe([(s * (BR + .10), Y(640), BY - .10), (s * (BR + .10), Y(566), BY - .10), (s * (BR + .10), Y(566), Z(832))], .035, 'Iron')
        p.box((s * .78, Y(470), Z(828)), (s * 1.08, Y(395), Z(806)), 'Iron', .03)                                               # the air pump's tank and its straps
        for px in (410, 455): p.box((s * .77, Y(px + 3), Z(828)), (s * 1.095, Y(px - 3), Z(805)), 'IronEdge', .01)
        # the cylinder
        p.prism([(s * 1.17, Z(886)), (s * 1.17, Z(914)), (s * 1.06, Z(925)), (s * .72, Z(925)), (s * .62, Z(912)), (s * .62, Z(872)), (s * 1.06, Z(872))], Y(346), Y(284), 'Iron', 'Y', .07, seg=4)
        for px in (290, 340): p.prism([(s * 1.195, Z(884)), (s * 1.195, Z(916)), (s * 1.07, Z(928)), (s * .70, Z(928)), (s * .70, Z(869)), (s * 1.07, Z(869))], Y(px + 5), Y(px - 5), 'IronEdge', 'Y', .024, seg=3)
        p.lathe([(.12, Y(284)), (.12, Y(279)), (.05, Y(276))], 'IronEdge', 'Y', (s * .97, 0, Z(900)), 8)
        # the frame's end and steps under the cab
        p.box((s * .70, Y(757), Z(920)), (s * 1.08, Y(722), Z(840)), 'Iron', .02); p.box((s * .78, Y(762), Z(936)), (s * 1.16, Y(716), Z(929)), 'IronEdge', .008); p.box((s * .82, Y(757), Z(930)), (s * .90, Y(722), Z(912)), 'IronDark', .008)
    # ---- the front: red beam and cowcatcher
    p.box((-1.13, Y(210), Z(911)), (1.13, Y(122), Z(881)), 'Red', .025); p.box((-.95, Y(205), Z(884)), (.95, Y(130), Z(876)), 'IronDark', .01)
    for x in (-.62, .62): p.box((x - .085, Y(150), Z(914)), (x + .085, Y(114), Z(877)), 'IronEdge', .015); p.box((x - .05, Y(118), Z(902)), (x + .05, Y(111), Z(888)), 'Iron', .01)
    p.lathe([(.07, Y(122)), (.07, Y(104)), (.11, Y(103)), (.11, Y(97)), (.05, Y(95))], 'IronEdge', 'Y', (0, 0, Z(897)), 8)      # the coupler's pocket
    front = lambda x: Y(62) - abs(x) * .42                                                                                      # a blunt plough, not a flat rake
    bot, top_ = Z(971), Z(909)
    p.prism([(-.085, front(0) - .10), (0, front(0) + .05), (.085, front(0) - .10), (.085, front(0) - .2), (-.085, front(0) - .2)], bot - .025, bot + .13, 'IronEdge', 'Z', .012)   # the nose, over the two halves' joint
    for s in SIDES:
        V = [(0, front(0) + .02, bot - .02), (s * 1.12, front(1.12), bot - .02), (s * 1.12, front(1.12) - .17, bot - .02), (0, front(0) - .17, bot - .02)]
        p.solid(V + [(x, y - .03, bot + .10) for x, y, _ in V], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], 'IronEdge', .012)
        p.box((s * .02, Y(150), top_ - .02), (s * 1.05, Y(136), top_ + .05), 'IronDark', .01)
        for i in range(8):
            x0, x1 = i * .139, i * .150; w = .058; a = Vector((s * x0, Y(138), top_ + .02)); b = Vector((s * x1, front(x1) - .07, bot + .08)); V = []
            for q in (a, b):
                for dx, dy in ((-w, .0), (w, .0), (w, -.12), (-w, -.12)): V.append((q.x + dx, q.y + dy, q.z))
            p.solid(V, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], 'IronEdge' if i % 2 else 'Iron', .008)
        p.solid([(0, Y(142), top_), (s * 1.0, Y(142), top_), (s * 1.05, front(1.05) - .20, bot + .06), (0, front(0) - .20, bot + .06), (0, Y(146), top_), (s * 1.0, Y(146), top_), (s * 1.05, front(1.05) - .24, bot + .06), (0, front(0) - .24, bot + .06)], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], 'IronDark')
        p.rod((s * .7, Y(190), Z(890)), (s * .8, front(.8) - .12, bot + .05), .035, 'IronDark')
    # ---- the cab
    c0, c1, zb, zt, W = Y(778), Y(602), Z(840), Z(694), 1.10
    p.box((-W, c0 + .06, zb), (W, c1, zt), 'Iron', .015)
    for s in SIDES:
        x = s * W
        for a, b in ((778, 768), (741, 734), (694, 685), (645, 638), (612, 602)): p.box((x - s * .02, Y(a), zb), (x + s * .035, Y(b), zt), 'IronEdge', .008)
        for z in (840, 791, 724): p.box((x - s * .02, c0, Z(z)), (x + s * .042, c1, Z(z - 6)), 'IronEdge', .008)
        for b in (694, 645):
            p.box((x - s * .05, Y(b + 40), Z(785)), (x + s * .012, Y(b), Z(727)), 'TrainWindow', 0)
        p.box((x - s * .02, Y(765), Z(720)), (x + s * .10, Y(615), Z(716)), 'IronEdge', .008)                                  # the windows' drip rail
        p.box((s * .84, c1 - .02, Z(783)), (s * 1.02, c1 + .012, Z(729)), 'TrainWindow', 0)                                       # the front windows, beside the boiler
        for q in ((.81, .845), (1.02, 1.055)): p.box((s * q[0], c1 - .02, Z(787)), (s * q[1], c1 + .035, Z(725)), 'IronEdge', .006)
        for z in (787, 728): p.box((s * .81, c1 - .02, Z(z)), (s * 1.055, c1 + .035, Z(z - 4)), 'IronEdge', .006)
        grab(p, (s * 1.17, c0 - .02), Z(834), Z(740), (s * 1.08, c0 + .08))
    p.box((-.42, c0 - .02, zb), (.42, c0 + .1, Z(722)), 'IronDark', .01); p.box((-.36, c0 - .03, Z(815)), (.36, c0 + .0, Z(740)), 'TrainWindow', 0)   # open at the back: the fire's light
    arch = lambda x, lift=0.0: Z(703) + .37 * (1 - (x / 1.33) ** 2) + lift
    xs = [-1.33 + 2.66 * i / 8 for i in range(9)]
    p.prism([(x, arch(x)) for x in xs] + [(x, arch(x) + .085) for x in reversed(xs)], Y(812), Y(588), 'Iron', 'Y', .012)
    p.prism([(x * .82, min(arch(x * .82), 9)) for x in xs] + [(1.09, zt - .05), (-1.09, zt - .05)], c0 + .08, c1 - .01, 'Iron', 'Y', .0)
    p.snow(lambda u, v: (u, v, arch(u, .08)), [-1.31 + 2.62 * i / 7 for i in range(8)], [Y(810) + (Y(592) - Y(810)) * i / 6 for i in range(7)], .30, 4, .03)
    # ---- coupling to the first carriage
    p.box((-.10, Y(826), Z(908)), (.10, Y(745), Z(890)), 'IronEdge', .02); p.box((-.30, Y(782), Z(920)), (.30, Y(755), Z(870)), 'IronDark', .02)
    body = p.done()
    # ---- what turns
    for k, y in enumerate(DRIVERS):
        w = Part('Driver%d' % k, (0, y, DRIVE_Z), root); w.rod((-GAUGE_X, y, DRIVE_Z), (GAUGE_X, y, DRIVE_Z), .09, 'IronDark', 8)
        for s in SIDES:
            spoked(w, s * GAUGE_X, s, DRIVE_R); w.rod((s * GAUGE_X, y, DRIVE_Z - CRANK), (s * 1.0, y, DRIVE_Z - CRANK), .06, 'Steel', 8)
            w.box((s * (GAUGE_X + .04), y - .085, DRIVE_Z - CRANK - .09), (s * (GAUGE_X + .095), y + .085, DRIVE_Z + .1), 'Iron', .02)
        w.done()
    w = Part('PilotWheels', (0, Y(254), .47), root); w.rod((-GAUGE_X, Y(254), .47), (GAUGE_X, Y(254), .47), .07, 'IronDark', 8)
    for s in SIDES: spoked(w, s * GAUGE_X, s, .47, spokes=10, weight=False, n=18)
    w.done()
    for s, nm in ((-1, 'L'), (1, 'R')):
        zc = DRIVE_Z - CRANK; r = Part('SideRod' + nm, (0, DRIVERS[1], zc), root)   # its middle pin: it circles with the cranks and stays level
        r.box((s * .885, DRIVERS[2], zc - .07), (s * .945, DRIVERS[0], zc + .07), 'Steel', .012)
        for y in DRIVERS: r.lathe([(.155, .88), (.155, .955), (.11, .975)] if s > 0 else [(.11, -.975), (.155, -.955), (.155, -.88)], 'Steel', 'X', (0, y, zc), 6); r.lathe([(.07, .97), (.05, 1.0)] if s > 0 else [(.05, -1.0), (.07, -.97)], 'IronEdge', 'X', (0, y, zc), 6)
        r.done()
    return root


def bogie(root, name, y, r=.355, half=.365):
    """A four-wheel truck: its two wheelsets turn, its side frames do not."""
    b = Part(name, (0, y, r), root)
    for s in SIDES:
        x = s * .90; b.box((x - .05, y - half - .20, r + .10), (x + .05, y + half + .20, r + .22), 'IronEdge', .015)
        b.prism([(y - half - .08, r + .12), (y - half + .10, r - .14), (y + half - .10, r - .14), (y + half + .08, r + .12)], x - .04, x + .04, 'Iron', 'X', .012)
        for q in (-half, half): b.box((x - .02, y + q - .10, r - .11), (x + s * .11, y + q + .10, r + .13), 'IronEdge', .02); b.box((x + s * .10, y + q - .055, r - .055), (x + s * .135, y + q + .055, r + .055), 'Steel', .01)
        b.box((x - .03, y - .09, r - .12), (x + s * .07, y + .09, r + .27), 'IronDark', .02)
    b.box((-.9, y - .13, r + .06), (.9, y + .13, r + .22), 'IronDark', .02); b.done()
    for k, q in enumerate((half, -half)):
        w = Part('%sAxle%d' % (name, k), (0, y + q, r), root); w.rod((-GAUGE_X, y + q, r), (GAUGE_X, y + q, r), .06, 'IronDark', 8)
        for s in SIDES: spoked(w, s * GAUGE_X, s, r, spokes=8, weight=False, n=16)
        w.done()


ROOF_E, ROOF_C = 3.22, .44              # a carriage's eaves, and how far its roof rises over them
def carriage(k, y0, kind, seed):
    """A carriage 8.6 m long, its middle at y0. kind: 'coach', 'baggage' (a sliding door), 'saloon' (the last: an open balcony behind).
    The engine's charcoal black (Kevin, 2026-12-24), brass lines, amber windows; the same roof, snow and garland as the engine's."""
    rng = random.Random(seed); root = empty('Coach%d' % k, (0, y0, 0)); p = Part('Coach%dBody' % k, (0, y0, 0), root); W = 1.14; F0, WT = 1.10, ROOF_E
    b0, b1 = y0 - (2.75 if kind == 'saloon' else 3.55), y0 + 3.55; e0, e1 = y0 - 4.25, y0 + 4.25                                                # the body's ends, the platforms' ends
    at = lambda y: y0 + y
    # ---- under the floor
    p.box((-W - .05, e0, F0 - .14), (W + .05, e1, F0), 'IronEdge', .02); p.box((-.5, e0 + .1, F0 - .34), (.5, e1 - .1, F0 - .14), 'IronDark', .02)
    for s in SIDES:
        p.pipe([(s * .92, at(-1.75), F0 - .14), (s * .92, at(-1.0), .55), (s * .92, at(1.0), .55), (s * .92, at(1.75), F0 - .14)], .028, 'IronEdge')
        for y in (-1.0, 1.0): p.box((s * .88, at(y) - .05, .55), (s * .96, at(y) + .05, F0 - .14), 'IronDark', .008)
        p.box((s * .45, at(-.75), .52), (s * .84, at(.45), F0 - .14), 'Iron', .03); p.box((s * .84, at(-.68), .60), (s * .86, at(.38), F0 - .22), 'IronEdge', .008)      # the battery box
    p.lathe([(.0, -.6), (.14, -.56), (.17, -.45), (.17, .45), (.14, .56), (0, .6)], 'IronEdge', 'Y', (0, at(1.05), .74), 10)                       # the brake's air tank
    for e, t in ((e0, -1), (e1, 1)): p.box((-.09, e - t * .1, F0 - .26), (.09, e + t * .22, F0 - .10), 'IronEdge', .02); p.box((-1.0, e - t * .02, F0 - .16), (1.0, e + t * .05, F0 + .01), 'Red', .015)
    # ---- the body: dark base boards, panels under the windows, a letter board over them
    p.box((-W, b0, F0), (W, b1, WT), 'Coach', .02)
    p.prism([(x, roof_z(x) - .01) for x in [-W + 2 * W * i / 8 for i in range(9)]] + [(W, WT - .04), (-W, WT - .04)], b0, b1, 'Coach', 'Y', 0)
    win = {'coach': [-2.9 + 1.16 * i for i in range(6)], 'baggage': [-2.75, 2.75], 'saloon': [-2.1 + 1.24 * i for i in range(5)]}[kind]; hw, z0, z1 = .36, 1.96, 2.80
    for s in SIDES:
        x = s * W; o = lambda a, b, c, d, m, th, bv=.006, sink=.03: p.box((x - s * sink, a, c), (x + s * th, b, d), m, bv)
        o(b0, b1, F0, F0 + .14, 'CoachDark', .035); o(b0, b1, 1.80, 1.86, 'CoachDark', .045); o(b0, b1, 1.865, 1.895, 'Brass', .030, .004); o(b0, b1, 2.93, 2.96, 'Brass', .030, .004); o(b0, b1, WT - .08, WT + .02, 'CoachDark', .05)
        for y in (b0, b1): o(y - .05 * (y > y0) - .0, y + .05 * (y < y0), F0, WT, 'CoachDark', .04)
        cuts = sorted([b0 + .05] + [at((a + b) / 2) for a, b in zip(win, win[1:])] + [b1 - .05])
        for a, b in zip(cuts, cuts[1:]):                                                                                                              # raised panels under the windows
            if kind == 'baggage' and b - a > 2: continue
            for c, d in ((a + .07, (a + b) / 2 - .035), ((a + b) / 2 + .035, b - .07)): o(c, d, F0 + .20, 1.74, 'CoachDark', .018, .012); o(c + .05, d - .05, F0 + .25, 1.69, 'Coach', .03, .012)
        for i, wy in enumerate(win):
            a, b = at(wy) - hw, at(wy) + hw; o(a, b, z0, z1, 'TrainWindow', .010, 0)
            for q in ((a - .055, a + .01), (b - .01, b + .055)): o(q[0], q[1], z0 - .05, z1 + .06, 'CoachDark', .04)
            o(a - .055, b + .055, z1, z1 + .06, 'CoachDark', .04); o(a - .08, b + .08, z0 - .07, z0, 'CoachDark', .07); o(at(wy) - .018, at(wy) + .018, z0, z1, 'CoachDark', .03, 0); o(a, b, z1 - .24, z1 - .21, 'CoachDark', .03, 0)
            p.snow(lambda u, v: (u, v, z0), [x + s * .02, x + s * .045, x + s * .075] if s > 0 else [x + s * .075, x + s * .045, x + s * .02], [a - .06, at(wy) - .1, at(wy) + .15, b + .06], .045, seed * 31 + i, .01)
            for q, t in ((a, 1), (b, -1)): p.prism([(q, z1 - .21), (q + t * .17, z1 - .21), (q + t * .05, z0 + .30), (q, z0 + .22)], x + s * .0, x + s * .017, 'Shade', 'X', 0)   # curtains, tied back
            if rng.random() < .62 and kind != 'baggage':                                                                                              # someone sitting by the window
                y = at(wy) + rng.choice((-.18, .18)); h = rng.uniform(-.04, .05)
                p.prism([(y - .14, z0), (y - .13, z0 + .20 + h), (y - .05, z0 + .27 + h), (y + .05, z0 + .27 + h), (y + .13, z0 + .20 + h), (y + .14, z0)], x, x + s * .014, 'Shade', 'X', 0)
                p.prism([(y + .095 * math.cos(t), z0 + .36 + h + .11 * math.sin(t)) for t in [i_ / 8 * math.tau for i_ in range(8)]], x, x + s * .014, 'Shade', 'X', 0)
                if rng.random() < .5: p.prism([(y - .15, z0 + .41 + h), (y + .15, z0 + .41 + h), (y + .08, z0 + .44 + h), (y + .07, z0 + .53 + h), (y - .07, z0 + .53 + h), (y - .08, z0 + .44 + h)], x, x + s * .0145, 'Shade', 'X', 0)   # with a hat
        if kind == 'baggage':
            o(at(-1.05), at(1.05), F0 + .06, 2.88, 'CoachDark', .05, .012); o(at(-2.1), at(1.25), 2.88, 2.95, 'IronEdge', .10, .01); o(at(-1.1), at(1.1), F0 - .0, F0 + .06, 'IronEdge', .10, .01)
            for y in (-.98, -.04, .90): o(at(y), at(y + .08), F0 + .10, 2.84, 'Coach', .08, .01)
            for z in (F0 + .10, 1.94, 2.76): o(at(-.98), at(.98), z, z + .08, 'Coach', .08, .01)
            for q in (0, 1): p.solid([(x + s * t, at(y), z) for t in (.045, .072) for y, z in (((-.90, F0 + .20), (-.90, F0 + .28), (-.06, 1.92), (-.06, 1.84)) if q == 0 else ((.88, F0 + .20), (.88, F0 + .28), (.06, 1.92), (.06, 1.84)))], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], 'Coach', .006)
            p.pipe([(x + s * .09, at(.80), 1.75), (x + s * .13, at(.80), 1.75), (x + s * .13, at(.80), 2.1), (x + s * .09, at(.80), 2.1)], .02, 'Brass')
            wreath(p, x + s * .085, s, at(0), 2.40, .27, seed + s)
        else:
            c = (at(win[2]) + at(win[3])) / 2 if kind == 'coach' else at(win[2]); lo = 1.66
            garland(p, x + s * .035, s, [(c + 1.5, 1.72), (c + .16, 1.74)], .15, seed + 5 + s, .22, .055); garland(p, x + s * .035, s, [(c - 1.5, 1.72), (c - .16, 1.74)], .15, seed + 9 + s, .22, .055); bow(p, x + s * .045, s, c, 1.74, .22)
    # ---- the ends: door, its window, a lamp beside it; steps, railing
    for e, end, t in ((b0, e0, -1), (b1, e1, 1)):
        o = lambda a, b, c, d, m, th, bv=.006: p.box((a, e - t * .03, c), (b, e + t * th, d), m, bv)
        o(-.40, .40, F0, 2.86, 'CoachDark', .03, .01); o(-.33, .33, F0 + .10, 1.85, 'Coach', .045, .012); o(-.27, .27, 1.98, 2.70, 'TrainWindow', .036, 0); o(-.02, .02, 1.98, 2.70, 'CoachDark', .05, 0)
        for sx in SIDES: o(sx * .27, sx * .33, 1.92, 2.76, 'CoachDark', .055); o(sx * .92, sx * .60, 1.98, 2.70, 'TrainWindow', .012, 0); o(sx * .98, sx * .92, 1.92, 2.76, 'CoachDark', .035); o(sx * .60, sx * .54, 1.92, 2.76, 'CoachDark', .035); o(sx * .98, sx * .54, 1.90, 1.97, 'CoachDark', .05); o(sx * .98, sx * .54, 2.70, 2.76, 'CoachDark', .04)
        o(-.33, .33, 1.92, 1.98, 'CoachDark', .055); o(-.33, .33, 2.70, 2.76, 'CoachDark', .055); p.lump((.25, e + t * .07, 1.88), .03, 'Brass', 0)
        ye = end - t * .06
        for sx in SIDES:
            p.rod((sx * 1.08, ye, F0), (sx * 1.08, ye, roof_z(1.08) - .02), .035, 'Iron', 6)                                                        # the posts under the roof's end
            p.box((sx * .74, end - t * .55, F0 - .30), (sx * 1.18, end - t * .10, F0 - .25), 'IronEdge', .01); p.box((sx * .84, end - t * .55, .50), (sx * 1.24, end - t * .10, .55), 'IronEdge', .01)
            for q in (.52, .13): p.box((sx * .80, end - t * q - .02, .50), (sx * 1.2, end - t * q + .02, F0 - .10), 'IronDark', .008)
            p.pipe([(sx * 1.08, ye, 1.95), (sx * .42, ye, 1.95), (sx * .42, ye, F0)], .028, 'Brass')
            for i in range(4): p.rod((sx * (.55 + .13 * i), ye, F0), (sx * (.55 + .13 * i), ye, 1.95), .016, 'IronEdge', 5)
            grab(p, (sx * 1.09, e + t * .09), F0 + .28, 2.35, (sx * 1.09, e - t * .02))
        lamp(p, (-.72 if t > 0 else .72, e + t * .16, 2.96 - .12), t)
    if kind == 'saloon':                                                                                                                              # the last carriage: a full railing, a leaf on it, red lamps
        ye = e0 + .06; p.pipe([(-1.08, ye, 1.95), (1.08, ye, 1.95)], .032, 'Brass'); p.pipe([(-1.08, ye, 1.25), (1.08, ye, 1.25)], .02, 'IronEdge')
        for i in range(7): p.rod((-.36 + .12 * i, ye, F0), (-.36 + .12 * i, ye, 1.95), .016, 'IronEdge', 5)
        for sx in SIDES:
            p.pipe([(sx * 1.08, ye, 1.95), (sx * 1.08, b0, 1.95)], .032, 'Brass')
            for i in range(9): p.rod((sx * 1.08, ye + (b0 - ye) * (i + .5) / 9, F0), (sx * 1.08, ye + (b0 - ye) * (i + .5) / 9, 1.95), .016, 'IronEdge', 5)
            p.box((sx * 1.0 - .09, ye - .16, 2.02), (sx * 1.0 + .09, ye + .02, 2.26), 'Iron', .02); p.lathe([(.075, -.0), (.075, -.02), (.05, -.05), (0, -.055)], 'TrainTail', 'Y', (sx * 1.0, ye - .16, 2.14), 8); p.lathe([(.07, 2.26), (.03, 2.33), (0, 2.34)], 'IronEdge', 'Z', (sx * 1.0, ye - .07, 0), 6)
        p.lathe([(.36, 0), (.36, -.05), (.32, -.07)], 'Red', 'Y', (0, ye - .03, 1.58), 14); p.ring(.33, .38, ye - .115, ye - .03, 'Brass', 'Y', (0, 0, 1.58), 14); maple_back(p, (0, ye - .10, 1.58), .26)
    # ---- roof: the engine cab's arch, a raised deck down its middle with little windows, stovepipes, snow
    xs = [-1.30 + 2.60 * i / 10 for i in range(11)]; r0, r1 = e0 - .06, e1 + .06
    p.prism([(x, roof_z(x)) for x in xs] + [(x, roof_z(x) + .08) for x in reversed(xs)], r0, r1, 'Iron', 'Y', .012)
    d0, d1 = b0 + .25, b1 - .25; p.box((-.46, d0, ROOF_E + .30), (.46, d1, ROOF_E + .66), 'CoachDark', .015)
    nd = 7 if kind != 'saloon' else 6
    for s in SIDES:
        for i in range(nd): c = d0 + (d1 - d0) * (i + .5) / nd; p.box((s * .44, c - .30, ROOF_E + .47), (s * .468, c + .30, ROOF_E + .60), 'TrainWindow', 0)
    p.prism([(-.62, ROOF_E + .64), (-.36, ROOF_E + .73), (0, ROOF_E + .77), (.36, ROOF_E + .73), (.62, ROOF_E + .64), (.62, ROOF_E + .70), (.36, ROOF_E + .79), (0, ROOF_E + .83), (-.36, ROOF_E + .79), (-.62, ROOF_E + .70)], d0 - .14, d1 + .14, 'Iron', 'Y', .01)
    n = 13; vs = [d0 - .10 + (d1 - d0 + .20) * i / (n - 1) for i in range(n)]
    p.snow(lambda u, v: (u, v, ROOF_E + .82 - .13 * (abs(u) / .6) ** 1.6), [-.58, -.3, 0, .3, .58], vs, .17, seed, .03)
    vs = [r0 + .05 + (r1 - r0 - .10) * i / 15 for i in range(16)]
    for s in SIDES: us = [s * q for q in (.50, .74, 1.0, 1.26)]; p.snow(lambda u, v: (u, v, roof_z(u) + .075), us if s > 0 else us[::-1], vs, .15, seed + 40 + s, .03)
    for e, end, t in ((d0, r0, -1), (d1, r1, 1)): p.snow(lambda u, v: (u, v, roof_z(u) + .075), [-.48, -.16, .16, .48], sorted([end - t * .06, (e + end) / 2, e + t * .16]), .15, seed + 50 + t, .03)
    for x, y in (((-.80, 1.9),) if kind != 'baggage' else ((.80, 2.3),)):
        p.lathe([(.085, roof_z(x)), (.085, ROOF_E + .98), (.10, ROOF_E + .98), (.10, ROOF_E + 1.0)], 'IronEdge', 'Z', (x, at(y), 0), 8); p.lathe([(.17, ROOF_E + 1.04), (.05, ROOF_E + 1.16), (0, ROOF_E + 1.17)], 'Iron', 'Z', (x, at(y), 0), 8)
        for a in range(3): p.rod((x + .08 * math.cos(a * 2.1), at(y) + .08 * math.sin(a * 2.1), ROOF_E + .98), (x + .11 * math.cos(a * 2.1), at(y) + .11 * math.sin(a * 2.1), ROOF_E + 1.06), .012, 'IronEdge', 4)
    p.done()
    for nm, q in (('F', 2.75), ('B', -2.75)): bogie(root, 'Coach%dTruck%s' % (k, nm), at(q), .40, .50)
    return root

def roof_z(x): return ROOF_E - .06 + ROOF_C * (1 - (x / 1.30) ** 2)
def lamp(p, c, t):   # a brass carriage lamp on its bracket, t: which way it looks (+Y or -Y)
    x, y, z = c; p.box((x - .02, y - t * .16, z + .13), (x + .02, y + .02, z + .16), 'Brass', .004); p.lathe([(.045, z - .13), (.07, z - .11), (.07, z - .09)], 'Brass', 'Z', (x, y, 0), 6)
    p.lathe([(.058, z - .09), (.066, z + .06)], 'TrainLamp', 'Z', (x, y, 0), 6); p.lathe([(.09, z + .06), (.03, z + .13), (0, z + .14)], 'Brass', 'Z', (x, y, 0), 6)
def maple_back(p, c, r):   # the leaf on a face that looks back, along -Y
    pts = LEAF + [(-x, z) for x, z in reversed(LEAF[1:])]; p.prism([(c[0] + x * r, c[2] + z * r) for x, z in pts], c[1] - .03, c[1], 'Brass', 'Y', bevel=.008)
def wreath(p, x, sd, y, z, r, seed):
    n = 14; P = [(y + r * math.cos(i / n * math.tau), z + r * math.sin(i / n * math.tau)) for i in range(n + 1)]; garland(p, x, sd, P, 0, seed, .20, .055); bow(p, x + sd * .06, sd, y, z - r * .95, .17)

TRAIN = ['baggage', 'coach', 'coach', 'coach', 'saloon']
def carriages(kinds=TRAIN):
    y = -9.30                          # the first one's middle, close behind the cab
    for k, kind in enumerate(kinds): carriage(k, y, kind, 100 + 17 * k); y -= 8.95


def clear():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for d in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras):
        for x in list(d): d.remove(x)

def build():
    clear(); engine(); carriages(); bpy.context.view_layer.update()
    print({o.name: len(o.data.loop_triangles) or sum(len(f.vertices) - 2 for f in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'})

def pack():
    """Fewer draw calls: the trucks' frames join their carriage's body, and every colour that is not a light goes into one palette texture."""
    for o in [o for o in bpy.data.objects if 'Truck' in o.name and 'Axle' not in o.name]:
        body = bpy.data.objects[o.name.split('Truck')[0] + 'Body']; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body; bpy.ops.object.join()
    names = [n for n in PAL if not n.startswith('Train')]; n, c = len(names), 16; im = bpy.data.images.new('train_palette', n * c, c); px = []
    for _ in range(c):
        for k in names: px += ([int(PAL[k][0][i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1]) * c
    im.pixels[:] = px; im.pack(); m = bpy.data.materials.new('Train'); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; nt.links.new(t.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .62
    for me in {o.data for o in bpy.data.objects if o.type == 'MESH'}:
        old = [x.name for x in me.materials]; lights = [x for x in old if x.startswith('Train')]; uv = me.uv_layers.new(name='UVMap'); new = []
        for f in me.polygons:
            k = old[f.material_index]; new.append(1 + lights.index(k) if k in lights else 0)
            if k not in lights: swatch(me, f, uv, names.index(k), n)
        me.materials.clear()
        for x in [m] + [bpy.data.materials[k] for k in lights]: me.materials.append(x)
        me.polygons.foreach_set('material_index', new); me.update()

def export(out):
    bpy.ops.object.select_all(action='DESELECT')
    for o in bpy.data.objects: o.select_set(o.type in ('MESH', 'EMPTY'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'valley_train.glb'), use_selection=True, export_yup=True, export_apply=True)


if __name__ == '__main__' and '--' in sys.argv: build(); pack(); export(sys.argv[sys.argv.index('--') + 1])
