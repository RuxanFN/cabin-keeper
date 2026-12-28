"""
The valley train in clay (Christian, 2026-12-27; docs/superpowers/specs/2026-12-24-valley-train-design.md): the black ten-wheeler with a diamond stack, brass bands
and a maple leaf on its nose, laid out as Kevin's reference had it, now with a cab you see into and somebody can drive from. Its five carriages are all
clay_coach.glb (build_coach.py), put behind it by godot/scripts/valley_train.gd; what they need beyond that is here: a wheelset, and the last one's lamps.
Blender's axes: the rails' top is z 0, the train's front +Y (Godot -Z), its right side +X.
    blender -b --factory-startup --python blender/build_train.py -- [--out dir] [--preview prefix --only a,b --views side]
Writes valley_train.glb: NoColEngine (+Glow, Glass); Driver0-2, PilotWheels, SideRodL/R (they turn); CoachAxle, CoachTail and TrainTail (its lamps), which the game copies.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *
from train_kit import Y, Z, LEAF                        # the reference picture's pixels, in metres

BY, BR = Z(806), .74                                    # the boiler's middle and radius
DRIVE_R, DRIVE_Z, CRANK, GAUGE = .735, .735, .27, .76   # the driving wheels, how far out their rods are pinned, a wheel's middle
DRIVERS = [Y(407), Y(535), Y(663)]                      # their flanges just clear one another
C0, C1, ZB, ZT, CW = Y(778), Y(602), Z(840), Z(694), 1.10   # the cab: its back and front, floor, eaves, half width
SIDES = (-1, 1)
SHOP = Shop('Engine'); piece, glows = SHOP.piece, SHOP.glows
iron, edge, black, steel, red = wood(0x454049, 0x332F38, 5, .4), wood(0x5E5862, 0x474249, 6, .4), wood(0x322E36, 0x25222A, 6, .4), wood(0xB0A6A4, 0x8A817F, 8, .4), wood(0x96302E, 0x6E2224, 6, .4)
brass, honey = wood(BRASS, 0x9C7030, 9, .45), grain(0xA8703F, 0x80502B, 2, 40, .5)

# ---------------------------------------------------------------- shapes along the train, on top of Clay's
def bx(c, lo, hi, col, r=.018):   # between two corners
    a, b = np.minimum(lo, hi), np.maximum(lo, hi); c.box(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, a[2]), tuple(b - a), col, r)
def turned(c, prof, col, axis='Y', at=(0, 0, 0), r=.010):   # a lathe round any axis: prof is (radius, along) from one end to the other
    P = np.array([(0, prof[0][1]), *prof, (0, prof[-1][1])], float); m = P[:, 0].max() + r; i = 'XYZ'.index(axis); j, k = [q for q in range(3) if q != i]; lo, hi = P[:, 1].min() - r, P[:, 1].max() + r; box = [0] * 6
    for q in range(3): box[2 * q], box[2 * q + 1] = (at[q] + lo, at[q] + hi) if q == i else (at[q] - m, at[q] + m)
    c.P(lambda x, y, z: (lambda p: poly2(np.hypot(p[j], p[k]), p[i], P) - r)((x - at[0], y - at[1], z - at[2])), col, tuple(box), .004)
def hoop(c, r0, r1, t0, t1, col, axis='Y', at=(0, 0, 0), r=.008):
    i = 'XYZ'.index(axis); j, k = [q for q in range(3) if q != i]; box = [0] * 6
    for q in range(3): box[2 * q], box[2 * q + 1] = (at[q] + min(t0, t1), at[q] + max(t0, t1)) if q == i else (at[q] - r1, at[q] + r1)
    c.P(lambda x, y, z: (lambda p: soft([np.abs(np.hypot(p[j], p[k]) - (r0 + r1) / 2) - (r1 - r0) / 2 + r, np.abs(p[i] - (t0 + t1) / 2) - abs(t1 - t0) / 2 + r], r))((x - at[0], y - at[1], z - at[2])), col, tuple(box), .004)
def plate(c, pts, lo, hi, col, axis='X', r=.012):   # an outline pushed along an axis: (y, z) for X, (x, z) for Y, (x, y) for Z
    P = np.array(pts, float); a, b = min(lo, hi), max(lo, hi); u0, v0 = P.min(0); u1, v1 = P.max(0); r = min(r, (b - a) * .45); i = 'XYZ'.index(axis); j, k = [q for q in range(3) if q != i]; box = [0] * 6
    box[2 * i], box[2 * i + 1], box[2 * j], box[2 * j + 1], box[2 * k], box[2 * k + 1] = a, b, u0, u1, v0, v1
    c.P(lambda x, y, z: (lambda p: soft([poly2(p[j], p[k], P) + r, np.abs(p[i] - (a + b) / 2) - (b - a) / 2 + r], r))((x, y, z)), col, tuple(box), .004)
def pipe(c, pts, r, col): [c.rod(a, b, r, col) for a, b in zip(pts, pts[1:])]
def rivets(c, pts, r=.014, col=edge): [c.ball(p, r, col, .002) for p in pts]
def leafy(at, r): return [(at[0] + x * r, at[1] + z * r) for x, z in LEAF + [(-x, z) for x, z in reversed(LEAF[1:])]]
def snowy_on(c, top, x0, x1, y0, y1, z0, z1, th=.10):   # a lumpy layer on a curved top(x)
    w = lambda x, y: np.maximum(np.abs(x - (x0 + x1) / 2) - (x1 - x0) / 2 + .05 + .04 * np.sin(y * 6 + x * 3), np.abs(y - (y0 + y1) / 2) - (y1 - y0) / 2 + .05 + .03 * np.sin(x * 9))
    c.P(lambda x, y, z: smax(np.abs(z - top(x) - th * .45 - .022 * np.sin(x * 6 + 1) - .018 * np.sin(y * 5)) - th * .55, w(x, y), .07), snowy, (x0, x1, y0, y1, z0, z1), .03)
roof = lambda x: Z(703) + .37 * (1 - (x / 1.33) ** 2)

# ---------------------------------------------------------------- the boiler and what stands on it
@piece('boiler', 4.6, 7600, (0, 0, 0, 0), vox=.0022)
def _(c):
    turned(c, [(BR, Y(612)), (BR, Y(212))], iron, 'Y', (0, 0, BY)); turned(c, [(BR + .03, Y(214)), (BR + .05, Y(208)), (BR + .05, Y(168)), (BR - .01, Y(158))], iron, 'Y', (0, 0, BY))   # the barrel, the smokebox
    turned(c, [(BR - .10, Y(162)), (BR - .10, Y(152)), (BR - .15, Y(148)), (BR - .30, Y(146.5))], edge, 'Y', (0, 0, BY)); turned(c, [(BR - .27, Y(150)), (BR - .27, Y(143)), (BR - .31, Y(140))], iron, 'Y', (0, 0, BY))
    plate(c, leafy((0, BY + .015), .27), Y(141), Y(141) + .035, brass, 'Y', .010)
    rivets(c, [(math.cos(a) * (BR - .035), Y(157), BY + math.sin(a) * (BR - .035)) for a in np.arange(.5, 18) / 18 * tau], .024)
    for z in (.27, -.27): bx(c, (.40, Y(152), BY + z - .045), (.70, Y(140), BY + z + .045), edge, .015)
    bx(c, (-.60, Y(149), BY - .035), (-.46, Y(136), BY + .035), edge, .015)
    for px in (287, 427, 580): hoop(c, BR - .02, BR + .030, Y(px + 7), Y(px - 7), brass, 'Y', (0, 0, BY))
    for px in (227, 357, 505): rivets(c, [(math.cos(a) * BR, Y(px), BY + math.sin(a) * BR) for a in np.linspace(-.35, pi + .35, 26)], .016, iron)
    plate(c, [(-.62, Z(878)), (.62, Z(878)), (.50, BY - .55), (-.50, BY - .55)], Y(262), Y(178), iron, 'Y', .03)   # the saddle it sits on
@piece('ontop', 3.4, 7000, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: z < BY + BR - .16)
def _(c):   # the diamond stack, the two domes, the bell in its yoke
    top = BY + BR; at = (0, Y(229), 0)
    turned(c, [(.46, top - .14), (.45, Z(742)), (.39, Z(735)), (.325, Z(731)), (.325, Z(700)), (.745, Z(651)), (.745, Z(647)), (.62, Z(626)), (.52, Z(626)), (.46, Z(640))], iron, 'Z', at, .014); hoop(c, .30, .365, Z(706), Z(698), brass, 'Z', at); hoop(c, .70, .772, Z(652), Z(645), edge, 'Z', at)
    for px, w, t in ((369, .43, 685), (538, .38, 692)):
        q = (0, Y(px), 0); turned(c, [(w + .06, top - .16), (w + .05, Z(741)), (w, Z(736)), (w, Z(t + 18)), (w * .92, Z(t + 9)), (w * .62, Z(t + 2)), (.05, Z(t))], iron, 'Z', q, .012); hoop(c, w - .02, w + .038, Z(t + 21), Z(t + 15), brass, 'Z', q)
        turned(c, [(.10, Z(t + 3)), (.10, Z(t - 5)), (.135, Z(t - 6)), (.135, Z(t - 11)), (.09, Z(t - 13))], brass, 'Z', q)
    B = Y(457); bx(c, (-.13, B - .40, top - .05), (.13, B + .40, top + .045), iron)
    c.line([(0, B - .34, top), (0, B - .27, Z(720)), (0, B - .13, Z(696)), (0, B, Z(692)), (0, B + .13, Z(696)), (0, B + .27, Z(720)), (0, B + .34, top)], .032, edge)
    turned(c, [(.215, Z(738)), (.205, Z(734)), (.165, Z(729)), (.135, Z(716)), (.10, Z(706)), (.045, Z(702)), (.045, Z(696))], brass, 'Z', (0, B, 0)); c.ball((0, B, Z(740)), .05, black)
@piece('headlamp', 1.6, 1900, (0, Y(168), Z(722), 0), vox=.003)
def _(c):
    c.box((0, .0, -.55), (.32, .42, .34), black, .03); c.box((0, 0, -.27), (.54, .46, .54), iron, .06); f = Y(150) - Y(168)
    hoop(c, .205, .30, f, f + .17, brass, 'Y', r=.02); turned(c, [(.20, f - .02), (.20, f + .03)], CREAM, 'Y')
    c.lathe([(0, .25), (.14, .25), (.14, .30), (.09, .32), (.09, .38), (0, .39)], edge, r=.01); rivets(c, [(x, f + .005, z) for x in (-.235, .235) for z in (-.235, .235)], .018, brass)
glows('TrainLamp', 0xFFCF70, 1.6, 1, 220, (0, Y(148), Z(722), 0))(lambda c: c.ball((0, 0, 0), (.20, .07, .20), 0))
# ---------------------------------------------------------------- running boards, handrails, pipes, cylinders
def side(g):
    @piece('side%s' % 'LR'[g > 0], 4.6, 7000, (0, 0, 0, 0), vox=.0021)
    def _(c):
        a, b = g * .66, g * 1.16; bx(c, (a, Y(770), Z(840)), (b, Y(325), Z(828)), edge); bx(c, (g * 1.06, Y(770), Z(850)), (g * 1.13, Y(326), Z(838)), iron)
        plate(c, [(Y(332), Z(828)), (Y(332), Z(842)), (Y(318), Z(860)), (Y(212), Z(862)), (Y(206), Z(885)), (Y(194), Z(885)), (Y(202), Z(849)), (Y(314), Z(847))], a, b - g * .03, edge)
        for q, z in ((.09, .12),): pipe(c, [(g * (BR + q), Y(600), BY + z), (g * (BR + q), Y(212), BY + z)], .022, brass); [c.rod((g * (BR - .06), Y(px), BY + z), (g * (BR + .10), Y(px), BY + z), .030, edge) for px in (240, 315, 400, 490, 595)]
        pipe(c, [(g * (BR + .08), Y(612), BY - .10), (g * (BR + .08), Y(566), BY - .10), (g * (BR + .08), Y(566), Z(834))], .036, wood(0x9A5A38, 0x6E3D26, 9, .5)); pipe(c, [(g * (BR + .04), Y(420), BY - .16), (g * (BR + .06), Y(300), BY - .16), (g * (BR + .02), Y(290), Z(872))], .040, iron)
        c.rod((g * .93, Y(468), Z(816)), (g * .93, Y(397), Z(816)), .145, iron); [hoop(c, .13, .162, Y(px) - .03, Y(px) + .03, brass, 'Y', (g * .93, 0, Z(816))) for px in (452, 412)]   # the air pump's tank and its straps
        plate(c, [(g * 1.17, Z(886)), (g * 1.17, Z(914)), (g * 1.06, Z(925)), (g * .72, Z(925)), (g * .62, Z(912)), (g * .62, Z(872)), (g * 1.06, Z(872))], Y(346), Y(284), iron, 'Y', .04)     # the cylinder
        for px in (289, 341): plate(c, [(g * 1.195, Z(884)), (g * 1.195, Z(916)), (g * 1.07, Z(928)), (g * .70, Z(928)), (g * .70, Z(869)), (g * 1.07, Z(869))], Y(px + 5), Y(px - 5), brass if px < 300 else edge, 'Y', .014)
        turned(c, [(.13, Y(284)), (.12, Y(279)), (.05, Y(276))], edge, 'Y', (g * .97, 0, Z(900))); rivets(c, [(g * .95 + .20 * math.cos(t), Y(283), Z(898) + .20 * math.sin(t)) for t in np.arange(8) / 8 * tau], .018)
        c.rod((g * .92, Y(346), Z(900)), (g * .92, Y(382), Z(900)), .035, steel); bx(c, (g * .84, Y(396), Z(894)), (g * 1.0, Y(376), Z(911)), steel, .02); [bx(c, (g * .87, Y(425), Z(z)), (g * .97, Y(343), Z(z - 3)), edge) for z in (916, 892)]   # the piston rod in its guides
        bx(c, (g * .50, Y(745), Z(905)), (g * .62, Y(200), Z(872)), black)
        bx(c, (g * .70, Y(764), Z(920)), (g * 1.08, Y(734), Z(840)), iron, .03); bx(c, (g * .78, Y(768), Z(938)), (g * 1.16, Y(730), Z(930)), edge); bx(c, (g * .82, Y(764), Z(932)), (g * .90, Y(734), Z(912)), black)   # the step under the cab
        [snowcap(c, min(g * .80, g * 1.05), max(g * .80, g * 1.05), a, b, Z(828) - .01, .07, .05, .02, 7) for a, b in ((Y(395), Y(330)), (Y(600), Y(480)))]
side(-1); side(1)
@piece('frame', 4.6, 2600, (0, 0, 0, 0), vox=.0026)
def _(c):
    bx(c, (-.5, Y(745), Z(896)), (.5, Y(230), Z(866)), black, .03); plate(c, [(Y(612), Z(872)), (Y(612), Z(815)), (Y(560), Z(815)), (Y(560), Z(872))], -.62, .62, iron, 'X', .04)
    bx(c, (-.10, Y(818), Z(908)), (.10, Y(745), Z(890)), edge, .03); bx(c, (-.30, Y(782), Z(920)), (.30, Y(755), Z(870)), black, .03)   # the coupling to the first carriage
    for y in DRIVERS: bx(c, (-.60, y - .13, DRIVE_Z - .14), (.60, y + .13, DRIVE_Z + .16), black, .03)
# ---------------------------------------------------------------- the front: red beam and cowcatcher
front = lambda x: Y(62) - abs(x) * .42
@piece('front', 2.9, 6400, (0, 0, 0, 0), vox=.0026)
def _(c):
    bx(c, (-1.13, Y(210), Z(911)), (1.13, Y(122), Z(881)), red, .035); bx(c, (-.95, Y(205), Z(884)), (.95, Y(130), Z(876)), black)
    for x in (-.62, .62): bx(c, (x - .085, Y(150), Z(914)), (x + .085, Y(114), Z(877)), edge, .02); c.rod((x, Y(116), Z(896)), (x, Y(107), Z(896)), .035, brass)
    turned(c, [(.07, Y(122)), (.07, Y(104)), (.11, Y(103)), (.11, Y(97)), (.05, Y(95))], edge, 'Y', (0, 0, Z(897))); bot, top = Z(971), Z(909)
    for g in SIDES:
        for z, r in ((bot + .045, .060), (bot + .13, .030)): c.rod((0, front(0) - .05, z), (g * 1.10, front(1.10) - .05, z), r, edge)
        bx(c, (g * .02, Y(150), top - .02), (g * 1.05, Y(136), top + .05), black)
        for i in range(8): c.rod((g * i * .139, Y(140), top + .02), (g * i * .150, front(i * .150) - .05, bot + .08), .046, edge if i % 2 else iron, .040)
        c.rod((g * .7, Y(190), Z(890)), (g * .8, front(.8) - .16, bot + .08), .036, black)
    snowcap(c, -1.04, 1.04, Y(203), Y(128), Z(876) - .02, .10, .06, .02, 5); c.rod((0, front(0) - .06, bot), (0, front(0) - .10, bot + .2), .06, edge)
# ---------------------------------------------------------------- the cab: iron outside, honey boards and brass inside, its windows open to look in by
WIN = [(Y(734), Y(694)), (Y(685), Y(645))]; W0, W1 = Z(785), Z(727)   # each side's two windows; their sill and top
@piece('cab', 3.2, 12500, (0, 0, 0, 0), vox=.0024)
def _(c):
    th = .035
    def d(x, y, z):   # a hollow box: side walls, a front beside the boiler, a low back with a wide opening over it
        ax = np.abs(x); out = np.maximum(np.maximum(ax - CW, np.abs(y - (C0 + C1) / 2) - (C1 - C0) / 2), np.maximum(ZB - z, z - roof(x) - .02)); inn = np.maximum(np.maximum(ax - CW + th * 2, np.abs(y - (C0 + C1) / 2) - (C1 - C0) / 2 + th * 2), ZB + .07 - z)
        hole = np.minimum.reduce([np.maximum(np.maximum(a - y, y - b), np.maximum(np.maximum(W0 - z, z - W1), .9 - ax)) for a, b in WIN]); hole = np.minimum(hole, np.maximum(np.maximum(np.abs(ax - .93) - .09, np.maximum(Z(783) - z, z - Z(729))), C1 - .2 - y)); hole = np.minimum(hole, np.maximum(np.maximum(ax - .80, y - C0 - .2), W0 - .35 - z)); hole = np.minimum(hole, np.maximum(np.maximum(ax - .42, y - C0 - .2), ZB + .07 - z))
        return smax(np.maximum(out, -inn), -hole, .012)
    def col(x, y, z): inside = (np.abs(x) < CW - th) & (y > C0 + th) & (y < C1 - th); return np.where(inside[:, None], honey(x, y, z), iron(x, y, z))
    c.P(d, col, (-CW, CW, C0, C1, ZB, roof(0) + .03), .004)
    for g in SIDES:
        x = g * CW
        for a, b in ((778, 768), (741, 734), (694, 685), (645, 638), (612, 602)): bx(c, (x - g * .02, Y(a), ZB), (x + g * .030, Y(b), ZT), edge, .010)
        for z in (840, 791, 724): bx(c, (x - g * .02, C0, Z(z)), (x + g * .040, C1, Z(z - 6)), brass if z == 791 else edge, .012)
        for a, b in WIN: bx(c, (x - g * .10, a - .01, W0 - .035), (x + g * .055, b + .01, W0 + .01), honey, .015)   # the arm rests
        bx(c, (x - g * .02, Y(765), Z(720)), (x + g * .10, Y(615), Z(716)), edge, .012); rivets(c, [(x + g * .012, y, z) for z in (ZB + .13, W0 - .10) for y in np.linspace(Y(730), Y(650), 12)], .013, iron)
        for q in ((.81, .845), (1.02, 1.055)): bx(c, (g * q[0], C1 - .02, Z(787)), (g * q[1], C1 + .03, Z(725)), edge, .010)
        for z in (787, 728): bx(c, (g * .81, C1 - .02, Z(z)), (g * 1.055, C1 + .03, Z(z - 4)), edge, .010)
        c.line([(g * 1.08, C0 + .06, Z(834)), (g * 1.17, C0 - .02, Z(830)), (g * 1.17, C0 - .02, Z(744)), (g * 1.08, C0 + .06, Z(740))], .020, brass)
    c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(z - roof(x) - .045) - .040, np.abs(x) - 1.33), np.abs(y - (Y(812) + Y(588)) / 2) - (Y(588) - Y(812)) / 2), iron, (-1.33, 1.33, Y(812), Y(588), ZT - .1, roof(0) + .09), .008)
    snowy_on(c, lambda x: roof(x) + .085, -1.31, 1.31, Y(810), Y(592), ZT - .1, roof(0) + .32, .20)
@piece('backhead', 1.9, 5200, (0, C1 - .06, 0, 0), vox=.0026)
def _(c):   # what the driver works with, facing -Y: the boiler's end, the fire door, gauges, the throttle and the brake; two seats
    copper = wood(0xA8623C, 0x7A4128, 9, .5); z = ZB + .07
    turned(c, [(.66, .02), (.66, -.10), (.60, -.14)], black, 'Y', (0, 0, BY + .02), .02); rivets(c, [(.61 * math.cos(a), -.145, BY + .02 + .61 * math.sin(a)) for a in np.arange(20) / 20 * tau], .018)
    c.box((0, -.17, z + .16), (.44, .06, .36), iron, .04); c.box((.0, -.205, z + .20), (.36, .03, .27), edge, .03); [c.box((.20, -.21, z + q), (.10, .04, .05), edge, .012) for q in (.23, .40)]
    for x, zz, r in ((-.20, .62, .095), (.06, .70, .115), (.30, .58, .080)):   # the dials
        q = (x, 0, BY + zz - .36); turned(c, [(r, -.13), (r, -.185)], brass, 'Y', q); turned(c, [(r * .82, -.18), (r * .82, -.200)], CREAM, 'Y', q, .003); c.rod((x, -.205, q[2]), (x + r * .5, -.205, q[2] + r * .45), .008, 0x2A2420)
    c.rod((-.34, -.19, BY + .12), (.46, -.27, BY + .20), .022, brass); c.ball((.46, -.27, BY + .20), .040, 0x9A2E2A); c.rod((.52, -.16, BY - .30), (.52, -.40, BY - .10), .018, brass); c.ball((.52, -.40, BY - .10), .032, 0x2A2420)
    pipe(c, [(-.42, -.12, BY + .45), (-.42, -.22, BY + .30), (-.42, -.22, BY - .35), (-.42, -.12, BY - .45)], .020, copper); pipe(c, [(.42, -.12, BY + .45), (.42, -.20, BY + .38), (.42, -.20, BY - .02)], .016, copper); c.rod((-.33, -.20, BY + .05), (-.33, -.20, BY + .26), .020, ICE)
    [turned(c, [(.045, -.22), (.045, -.24)], 0x9A2E2A, 'Y', (x, 0, BY + q)) for x, q in ((-.42, .10), (.42, .22), (-.42, -.15))]; c.line([(.66, -.30, ZT + .12), (.0, -.42, ZT + .10), (-.66, -.30, ZT + .12)], .010, 0x8A6A42); c.rod((.45, -.34, ZT + .10), (.45, -.34, ZT - .10), .009, 0x8A6A42); c.ball((.45, -.34, ZT - .12), .026, 0x9A2E2A)   # the whistle's cord
    for g in SIDES: c.box((g * .78, -1.05, z), (.36, .40, .42), honey, .03); c.box((g * .78, -1.05, z + .40), (.42, .46, .09), wood(0x35604F, 0x24463A, 9, .45), .04)   # the seats: the driver's on the right
    c.box((-.25, -1.62, z), (.62, .34, .44), honey, .03); [c.ball((-.25 + .13 * i - .20, -1.60 + .05 * (i % 2), z + .46), (.10, .09, .07), 0x2C282E) for i in range(4)]   # the coal box
glows('TrainFire', 0xFF8A3A, 1.4, 1, 40, (0, C1 - .275, ZB + .30, 0))(lambda c: c.box((0, 0, 0), (.26, .012, .13), 0, .02))
glows('TrainLamp', 0xFFCF70, 1.6, 1, 60, (.0, (C0 + C1) / 2, ZT + .17, 0))(lambda c: c.ball((0, 0, 0), (.06, .06, .05), 0))
piece('cablamp', 1, 260, (0, (C0 + C1) / 2, ZT + .17, 0))(lambda c: (c.rod((0, 0, .03), (0, 0, .16), .012, BRASS), c.lathe([(0, .05), (.05, .05), (.12, -.01), (.11, -.02), (.04, .035), (0, .035)], BRASS, r=.006)))
# ---------------------------------------------------------------- what turns: built about their own axles
def tyre(c, x, g, r, spokes, weight=False, crank=False):   # g: which side its outer face looks to
    w = .065; hoop(c, r * .80, r, x - w, x + w, edge, 'X', r=.012); hoop(c, r * .86, r * 1.05, x - g * (w + .03), x - g * (w - .012), black, 'X'); hoop(c, r * .74, r * .84, x - w * .7, x + w * .7, red if crank else iron, 'X'); turned(c, [(r * .15, x - w - .02), (r * .20, x - w + .02), (r * .20, x + w - .02), (r * .15, x + w + .02)], iron, 'X')
    for i in range(spokes): t = (i + .5) / spokes * tau; c.rod((x, r * .14 * math.cos(t), r * .14 * math.sin(t)), (x, r * .80 * math.cos(t), r * .80 * math.sin(t)), r * .050, iron, r * .036)
    if weight: plate(c, [(r * k * math.cos(t), r * k * math.sin(t)) for k, ts in ((.80, np.radians(np.arange(45, 136, 15))), (.52, np.radians(np.arange(135, 44, -15)))) for t in ts], x - w * .7, x + w * .7, iron, 'X')
@piece('driver', 2.4, 2600, *[(0, y, DRIVE_Z, 0) for y in DRIVERS], vox=.0028)
def _(c):
    c.rod((-GAUGE, 0, 0), (GAUGE, 0, 0), .085, black)
    for g in SIDES: tyre(c, g * GAUGE, g, DRIVE_R, 12, True, True); c.rod((g * GAUGE, 0, -CRANK), (g * 1.0, 0, -CRANK), .058, steel); plate(c, [(-.10, .11), (.10, .11), (.085, -CRANK - .09), (-.085, -CRANK - .09)], g * (GAUGE + .05), g * (GAUGE + .105), iron, 'X')
@piece('pilot', 2.2, 1500, (0, Y(254), .47, 0), vox=.003)
def _(c): c.rod((-GAUGE, 0, 0), (GAUGE, 0, 0), .065, black); [tyre(c, g * GAUGE, g, .47, 9) for g in SIDES]
@piece('axle', 2.2, 1100, (0, 0, .355, 0), vox=.003)
def _(c): c.rod((-GAUGE, 0, 0), (GAUGE, 0, 0), .055, black); [tyre(c, g * GAUGE, g, .355, 8) for g in SIDES]
def rod_(g):
    zc = DRIVE_Z - CRANK; m = DRIVERS[1]
    @piece('rod%s' % 'LR'[g > 0], 3.2, 700, (0, m, zc, 0), vox=.0026)
    def _(c): bx(c, (g * .885, DRIVERS[2] - m, -.065), (g * .945, DRIVERS[0] - m, .065), steel, .02); [(turned(c, [(.14, g * .875), (.14, g * .965)], steel, 'X', (0, y - m, 0)), turned(c, [(.06, g * .96), (.05, g * 1.0)], brass, 'X', (0, y - m, 0))) for y in DRIVERS]
rod_(-1); rod_(1)
@piece('tail', 2.6, 2000, (0, 0, 0, 0), vox=.003)
def _(c):   # on the last carriage's back rail (its middle's space, looking back along -Y): a leaf in a brass ring, two lamps
    y = -4.19; turned(c, [(.34, y - .02), (.34, y - .07), (.31, y - .09)], red, 'Y', (0, 0, 1.55)); hoop(c, .32, .38, y - .10, y, brass, 'Y', (0, 0, 1.55), .016); plate(c, leafy((0, 1.57), .24), y - .125, y - .085, brass, 'Y', .01)
    for g in SIDES: bx(c, (g * 1.0 - .09, y - .12, 2.0), (g * 1.0 + .09, y + .05, 2.24), iron, .03); c.lathe([(0, 2.23), (.075, 2.23), (.03, 2.31), (0, 2.32)], edge, (g * 1.0, y - .035, 0), .008); hoop(c, .062, .084, y - .15, y - .11, brass, 'Y', (g * 1.0, 0, 2.12))
glows('TrainTail', 0xFF3A2A, 1.6, 1, 120, *[(g * 1.0, -4.325, 2.12, 0) for g in SIDES])(lambda c: c.ball((0, 0, 0), (.058, .03, .058), 0))
def glass(): return [boxes('G', [(g * (CW - .03), (a + b) / 2, W0 + .02, .008, (b - a) * .5, W1 - W0) for g in SIDES for a, b in (WIN[0],)] + [(g * .93, C1 - .035, Z(783), .18, .008, Z(729) - Z(783)) for g in SIDES])]
VIEWS = {'side': ((9.5, 0, 2.2), (0, 0, 1.7)), 'front': ((3.6, 8.5, 2.6), (0, 2.6, 1.5)), 'nose': ((.6, 7.5, 2.0), (0, 3, 1.6)), 'cab': ((3.6, -2.6, 2.9), (0, -3.2, 2.5)), 'inside': ((-.1, -5.6, 3.0), (.1, -2.0, 2.3)), 'top': ((5, 4, 7), (0, 0, 2)), 'back': ((3.0, -8.0, 3.2), (0, -3.4, 2.2))}
MOVE = {'driver': ['Driver0', 'Driver1', 'Driver2'], 'pilot': 'PilotWheels', 'axle': 'CoachAxle', 'rodL': 'SideRodL', 'rodR': 'SideRodR', 'tail': 'CoachTail', 'TrainTail': 'TrainTail'}
if __name__ == '__main__': SHOP.build('valley_train', glass=glass, movers=MOVE, views=VIEWS, size=2048)
