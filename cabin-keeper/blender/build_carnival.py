"""
The winter carnival outside town (godot/scripts/carnival.gd), in clay: `rides` is the wheel, the carousel and the chair swing,
`stalls` the gate, the stands, the water game and everything that stands about. What the stands sell is in build_food.py (`fair`).
See fair_kit.py for how to run it.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fair_kit import *
KEY = next(a for a in A if not a.startswith('--'))
K = Kit({'rides': 'FairRides', 'stalls': 'FairStalls'}[KEY]); part, node, bulbs = K.part, K.node, K.bulbs

def sign(c, txt, w, h, at=(0, 0, 0), size=.2, back=None, col=WHITE, edge=GOLD, th=.07, txt2=None):   # a painted board with a rounded gold edge, facing -Y; at: its middle
    x, y, z = at; c.box((x, y, z - h / 2), (w, th, h), wood(edge, GOLD2, 5, .3), .05); c.box((x, y - th * .32, z - h / 2 + .06), (w - .12, th * .6, h - .12), back or red(), .03)
    c.text(txt, (x, y - th * .62, z + (.0 if not txt2 else h * .15)), size, col, .022)
    if txt2: c.text(txt2, (x, y - th * .62, z - h * .25), size * .52, GOLD, .020)
def flag(c, at, col, h=.9, l=.62):
    x, y, z = at; c.rod(at, (x, y, z + h), .022, IRON); c.ball((x, y, z + h), .05, gold())
    c.P(lambda X, Y, Z: smax(poly2(X, Z, [(x, z + h - .06), (x + l, z + h - .24), (x, z + h - .42)]) - .012, np.abs(Y - y - .05 * np.sin((X - x) * 9)) - .016, .01), col, (x - .02, x + l + .03, y - .09, y + .09, z + h - .46, z + h - .02), .006)
def scallops(c, x0, x1, y, z, n, a, b, drop=.24, th=.03):   # a cloth edge hanging from z along x
    w = (x1 - x0) / n; u = lambda x: ((x - x0) / w % 1) * 2 - 1
    c.P(lambda x, y_, z_: smax(np.maximum(np.abs(y_ - y) - th / 2 - .012 * (1 - u(x) ** 2), np.maximum(x0 - x, x - x1)), np.maximum(z_ - z, z - drop * (.55 + .45 * np.sqrt(np.maximum(1 - u(x) ** 2, 0))) - z_), .012), lambda x, y_, z_: mix(paint(len(x), a), b, np.floor((x - x0) / w) % 2), (x0, x1, y - .06, y + .06, z - drop - .02, z + .01), .005)

if KEY == 'rides':
    # ------------------------------------------------------------ the wheel: its axle along X, its twelve cars on the rim between the spokes
    R, HX, N = 9.0, 1.15, 12; H = 15.0
    @part('wheel_slice', 7, 1700, .0034, node=False)
    def _(c):
        w = wedge('X', H)
        for g in (-1, 1):
            c.P(lambda x, y, z, g=g: smax(np.hypot(np.hypot(y, z) - R, x - g * HX) - .085, w(x, y, z), .004), cream(), (g * HX - .1, g * HX + .1, -2.45, 2.45, 8.55, 9.1), .01)
            c.P(lambda x, y, z, g=g: smax(np.hypot(np.hypot(y, z) - 6.2, x - g * .98) - .060, w(x, y, z), .004), gold(), (g * .98 - .08, g * .98 + .08, -1.7, 1.7, 5.9, 6.3), .01)
            c.rod((g * .62, 0, .45), (g * HX, 0, R), .085, red(), .070, k=.02)
            for s in (-1, 1): a = math.radians(H * s * .98); c.rod((g * .98, 0, 6.2), (g * HX, R * math.sin(a), R * math.cos(a)), .045, teal(), k=.02)
            c.ball((g * 1.0, 0, 6.2), (.10, .22, .22), gold(), .02)
        c.rod((-.98, 0, 6.2), (.98, 0, 6.2), .040, IRON, k=.01); a = math.radians(H); c.rod((-HX, R * math.sin(a), R * math.cos(a)), (HX, R * math.sin(a), R * math.cos(a)), .048, IRON, k=.01)
    @part('wheel_hub', 3, 1600, .0034, node=False)
    def _(c):
        c.rod((-1.95, 0, 0), (1.95, 0, 0), .16, IRON); c.P(lambda x, y, z: smax(np.hypot(y, z) - .56, np.abs(x) - .86, .04), red(), (-.95, .95, -.62, .62, -.62, .62), .02)
        for g in (-1, 1):
            star = [((1.05 if i % 2 == 0 else .52) * math.sin(i * tau / 16), (1.05 if i % 2 == 0 else .52) * math.cos(i * tau / 16)) for i in range(16)]
            c.P(lambda x, y, z, g=g: smax(poly2(y, z, star) - .03, np.abs(x - g * .92) - .06, .03), gold(), (g * .92 - .08, g * .92 + .08, -1.1, 1.1, -1.1, 1.1), .02); c.ball((g * 1.0, 0, 0), (.16, .40, .40), cream(), .02)
    node('Wheel', ('wheel_hub', Matrix()), *[('wheel_slice', turn('X', i * 30)) for i in range(N)])
    for i in range(N):
        for g in (-1, 1):
            for j in range(6): a = math.radians(i * 30 - 12.5 + j * 5); bulbs('Wheel', [(g * (HX + .11), -R * math.sin(a), R * math.cos(a), .075, LAMPS[(i // 2) % 5] if j % 2 else WARM, (i * 6 + j) % 12 / 12)])
            for j in range(7): r = 1.6 + j * 1.05; a = math.radians(i * 30); x = .62 + (HX - .62) * (r - .45) / 8.55; bulbs('Wheel', [(g * (x + .11), -r * math.sin(a), r * math.cos(a), .060, WARM, j / 7)])
    HUB = 11.75
    @part('wheel_leg', 9, 2600, .0034, node=False)   # one side's A, on +X, its foot on the ground
    def _(c):
        for s in (-1, 1):
            c.rod((1.78, s * 4.5, 0), (1.72, s * .14, HUB), .20, red(), .15, k=.03); c.cyl((1.78, s * 4.5, -.6), .62, .86, stony(0x8E8880, 0x6C6862), .08); c.ball((1.78, s * 4.5, .28), (.56, .56, .13), snowy, .05)
        for z, w in ((3.9, 1.0), (7.6, 1.0)): y = 4.5 * (1 - z / HUB); c.rod((1.76, -y, z), (1.76, y, z), .10, cream(), k=.02)
        for s in (-1, 1): c.rod((1.76, s * 4.5 * (1 - 3.9 / HUB), 3.9), (1.76, -s * 4.5 * (1 - 7.6 / HUB), 7.6), .060, teal(), k=.02)
        c.P(lambda x, y, z: smax(np.hypot(y, z - HUB) - .42, np.abs(x - 1.74) - .20, .05), gold(), (1.5, 2.0, -.46, .46, HUB - .46, HUB + .46), .03)
    @part('wheel_deck', 5, 3600, .0034, node=False)
    def _(c):
        n = 11
        for i in range(n): x = -3.6 + (i + .5) * 2.64 / n; c.box((x, 0, .48), (2.64 / n - .018, 3.4, .12), oak(1), .02)
        for y in (-1.6, 0, 1.6): c.box((-2.28, y, -.3), (2.5, .14, .80), oak(0), .03)
        for g in (-1, 1): c.box((-2.28, g * 1.71, -.3), (2.62, .06, .82), red(), .02); [c.box((x, g * 1.62, .58), (.09, .09, 1.0), cream(), .02) for x in (-3.5, -2.3, -1.1)]; c.rod((-3.55, g * 1.62, 1.56), (-1.05, g * 1.62, 1.56), .052, red()); c.rod((-3.5, g * 1.62, 1.08), (-1.1, g * 1.62, 1.08), .030, cream())
        for k in range(3): c.box((-3.78 - .32 * k, 0, -.3), (.34, 2.3, .74 - .19 * k), oak(1), .03)
        for g in (-1, 1): c.ball((-4.1, g * 1.45, .02), (.62, .34, .24), snowy, .06)
    node('WheelFrame', ('wheel_leg', Matrix()), ('wheel_leg', turn('Z', 180)), ('wheel_deck', Matrix()))
    bulbs('WheelFrame', [(g * 2.0, s * 4.5 * (1 - z / HUB), z, .06, WARM, k % 8 / 8) for g in (-1, 1) for s in (-1, 1) for k, z in enumerate(np.arange(1.2, 11.2, .8))] + [(-1.06 - i * .5, g * 1.62, 1.66, .045, WARM, i / 5) for g in (-1, 1) for i in range(6)])
    for nm, (ca, cb) in {'Red': (RED, RED2), 'Teal': (TEAL, TEAL2), 'Gold': (GOLD, GOLD2)}.items():
        @part('Car' + nm, 1.6, 2600, .0036)
        def _(c, ca=ca, cb=cb):   # hangs from its pin at the origin
            body = wood(ca, cb, 4, .3); ang = lambda x, y: np.arctan2(y, x)
            c.lathe([(0, -2.20), (.62, -2.20), (.80, -1.98), (.85, -1.30), (.80, -1.30), (.75, -1.94), (.58, -2.10), (0, -2.10)], lambda x, y, z: np.where(((z > -1.72) & (z < -1.60) | (np.abs(np.sin(ang(x, y) * 6)) < .10) & (z < -1.72))[:, None], rgb(WHITE), body(x, y, z)), r=.012); c.cyl((0, 0, -2.12), .50, .05, oak(1), .01)
            c.torus((0, 0, -1.28), .83, .036, gold()); c.lathe([(.47, -2.1), (.77, -2.1), (.77, -1.66), (.47, -1.66)], oak(0), r=.010); c.lathe([(.46, -1.66), (.76, -1.66), (.76, -1.60), (.46, -1.60)], wood(0x8A3A44, 0x6E2C36, 6, .4), r=.018)   # a round bench with a cushion
            for i in range(4): a = math.radians(45 + 90 * i); c.rod((.81 * math.cos(a), .81 * math.sin(a), -1.30), (.80 * math.cos(a), .80 * math.sin(a), -.36), .026, BRASS)
            c.lathe([(0, -.10), (.99, -.40), (.99, -.36), (.45, -.14), (.10, -.02), (0, -.02)], lambda x, y, z: np.where((np.sin(ang(x, y) * 6) > 0)[:, None], body(x, y, z), rgb(WHITE)), r=.016)
            c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .995) - .016, np.maximum(z + .37, -.46 - .09 * np.abs(np.sin(ang(x, y) * 6)) - z), .008), lambda x, y, z: np.where((np.sin(ang(x, y) * 6) > 0)[:, None], rgb(WHITE), body(x, y, z)), (-1.03, 1.03, -1.03, 1.03, -.57, -.35), .004)
            c.rod((-.42, 0, 0), (.42, 0, 0), .085, IRON); [c.rod((g * .34, 0, 0), (g * .40, 0, -.22), .036, IRON) for g in (-1, 1)]
        bulbs('Car' + nm, [(1.0 * math.cos(i * tau / 12), 1.0 * math.sin(i * tau / 12), -.36, .032, WARM, i / 12) for i in range(12)])

    # ------------------------------------------------------------ the carousel
    CR, n = 5.3, 12; H2 = 15.0
    side = lambda x, y, z, nn: np.abs(np.abs(x) * math.cos(math.radians(H2)) + y * math.sin(math.radians(H2))) < .012
    cutp = lambda x, y, z, nn: side(x, y, z, nn) & (np.abs(np.abs(nn[:, 0]) * math.cos(math.radians(H2)) + nn[:, 1] * math.sin(math.radians(H2))) > .8)
    @part('car_slice', 4.5, 3000, .0036, node=False, hide=cutp)
    def _(c):
        w = wedge('Z', H2)
        def ring(prof, col, k=.004, r=.02):
            P_ = np.asarray(prof, float); R_ = P_[:, 0].max() + r; s = math.sin(math.radians(H2))
            c.P(lambda x, y, z: np.maximum(poly2(np.hypot(x, y), z, P_) - r, w(x, y, z)), col, (-R_ * s - .02, R_ * s + .02, -R_, -max(P_[:, 0].min() - r, 0) * .9, P_[:, 1].min() - r, P_[:, 1].max() + r), k)
        deg = lambda x, y: np.degrees(np.arctan2(x, -y))
        def planks(x, y, z): r = np.hypot(x, y); q = woody(np.where((np.floor(r / .22) % 2 == 0)[:, None], rgb(0xB07C4C), rgb(0x9C6A3E)), x, r, z); return np.where(((r > CR - .14))[:, None], rgb(GOLD), q)
        ring([(0, .28), (CR, .28), (CR, .40), (0, .40)], planks)
        ring([(CR - .06, .10), (CR - .02, .10), (CR - .02, .30), (CR - .06, .30)], red())
        # the rounding board: cream, a gold moulding above and below, a picture in an oval
        def face(x, y, z): a = deg(x, y) / 9.5; b = (z - 3.86) / .27; q = a * a + b * b; r = np.where((q < 1)[:, None], rgb(0x9CC4CE), rgb(WHITE)); r = np.where(((q > .80) & (q < 1.12))[:, None], rgb(GOLD), r); return np.where(((q < .62) & (b < -.05 + .30 * np.sin(a * 5)))[:, None], rgb(0xEAF1F6), r)
        ring([(CR - .02, 3.52), (CR + .06, 3.52), (CR + .06, 4.20), (CR - .02, 4.20)], face); [ring([(CR + .02, z), (CR + .11, z), (CR + .11, z + .05), (CR + .02, z + .05)], gold()) for z in (3.50, 4.19)]
        c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - CR - .03) - .022, np.maximum(np.maximum(z - 3.51, 3.26 - .13 * np.abs(np.cos(np.radians(deg(x, y) * 18))) - z), w(x, y, z)), .01), lambda x, y, z: np.where((np.floor((deg(x, y) + 15) / 10) % 2 == 0)[:, None], rgb(RED), rgb(GOLD)), (-1.45, 1.45, -CR - .1, -CR + .25, 3.10, 3.52), .006)
        ring([(1.1, 3.46), (CR, 3.46), (CR, 3.54), (1.1, 3.54)], cream())
        ring([(.30, 6.02), (.42, 6.02), (2.6, 5.02), (CR + .12, 4.24), (CR + .08, 4.16), (2.5, 4.92), (.30, 5.94)], lambda x, y, z: np.where((deg(x, y) > 0)[:, None], red()(x, y, z), cream()(x, y, z)), .006)
        # the drum in the middle: a painted arch in every bay
        def bay(x, y, z): a = np.hypot(x, y) * np.sin(np.radians(deg(x, y))); z0 = np.maximum(z - 2.35, 0) / .52; q = (np.abs(a) / .22) ** 2 + z0 ** 2; r = np.where((q < 1)[:, None], mix(paint(len(x), 0xCFE2E6), 0x8FB4C2, ss(np.sin((a + z) * 9), .2, .8)), teal()(x, y, z)); return np.where(((q > 1) & (q < 1.55))[:, None], rgb(GOLD), r)
        ring([(0, .40), (1.16, .40), (1.16, 3.48), (0, 3.48)], bay); [ring([(1.1, z), (1.24, z), (1.24, z + .10), (1.1, z + .10)], gold()) for z in (.42, .80, 3.02, 3.34)]
        a = math.radians(H2); c.rod((0, -CR - .13, 4.26), (0, -.42, 6.06), .035, gold(), k=.01)
    @part('car_top', 1.6, 900, .0034, node=False)
    def _(c): c.lathe([(0, 5.85), (.46, 5.95), (.50, 6.05), (.30, 6.22), (.16, 6.4), (0, 6.4)], gold(), r=.03); c.ball((0, 0, 6.52), .20, red()); flag(c, (0, 0, 6.66), GOLD, .95, .62)
    @part('car_pole', 2.4, 260, .0034, node=False)
    def _(c): c.P(lambda x, y, z: np.hypot(x, y) - .026, BRASS, (-.04, .04, -.04, .04, .40, 3.5), .002); c.cyl((0, 0, .40), .085, .05, gold(), .015)
    SEATS = [(4.35, i * 36) for i in range(10)] + [(2.75, 18 + i * 45) for i in range(8)]   # carnival.gd has the same list
    node('Carousel', ('car_top', Matrix()), *[('car_slice', turn('Z', i * 30)) for i in range(n)], *[('car_pole', turn('Z', a) @ to(0, -r, 0)) for r, a in SEATS])
    P_ = lambda r, a, z: (r * math.sin(math.radians(a)), -r * math.cos(math.radians(a)), z)
    bulbs('Carousel', [(*P_(CR + .13, i * 5 + 2.5, 3.52), .046, WARM, i % 6 / 6) for i in range(72)] + [(*P_(CR + .13, i * 10 + 5, 4.22), .050, LAMPS[i % 5], i % 6 / 6) for i in range(36)]
        + [(*P_(r, i * 30 + 15, 4.24 + (6.02 - 4.24) * (1 - (r - .42) / (CR - .3)) * .98 + .06), .050, WARM, j / 6) for i in range(12) for j, r in enumerate((4.7, 3.9, 3.1, 2.3, 1.5))] + [(*P_(1.27, i * 30 + 15, z), .040, WARM, j / 4) for i in range(12) for j, z in enumerate((1.2, 1.8, 2.4, 2.9))])
    @part('car_step', 4.5, 700, .0036, node=False, hide=cutp)
    def _(c):
        w = wedge('Z', H2); s = math.sin(math.radians(H2))
        for r, z, col in ((5.98, .13, two(lambda x, y, z: np.hypot(x, y) > 5.86, GOLD, 0xA87A4C)), (5.35, .22, oak(0))): c.P(lambda x, y, zz, r=r, z=z: np.maximum(np.maximum(np.hypot(x, y) - r, np.maximum(zz - z, -.5 - zz)), np.maximum(w(x, y, zz), 4.2 - np.hypot(x, y))), col, (-r * s - .02, r * s + .02, -r, -4.0, -.5, z), .01)
        c.P(lambda x, y, z: np.maximum(ell(x, y, z, (0, -6.16, .0), (2.4, .30, .10)) - .02 * noise(x, y, z * 0, 5), w(x, y, z)), snowy, (-1.7, 1.7, -6.52, -5.7, -.1, .16), .03)
    node('CarouselBase', *[('car_step', turn('Z', i * 30)) for i in range(n)])

    def horse(c, coat, coat2, mane, tack, tack2, antlers=False):   # its pole down through the saddle at x 0, y 0; z 0 is the middle of its travel, .95 over the deck; it looks -Y
        body = lambda x, y, z: mix(paint(len(x), coat), coat2, .6 * ss(-z + .05 * noise(x, y, z, 9), .02, .30))
        c.ball((0, .02, .02), (.215, .52, .25), body, .06); c.ball((0, -.36, .07), (.20, .25, .27), body, .08); c.ball((0, .42, .06), (.215, .26, .255), body, .08)
        c.rod((0, -.46, .16), (0, -.74, .62), .165, body, .115, k=.08); c.rod((0, -.75, .66), (0, -1.03, .47), .115, body, .075, k=.05); c.ball((0, -1.05, .455), (.078, .085, .075), coat2 if not antlers else 0x4A3228, .02)
        for g in (-1, 1):
            c.rod((g * .058, -.70, .74), (g * .070, -.69, .87), .038, body, .014, k=.02); c.ball((g * .098, -.835, .655), (.022, .030, .032), 0x2A201C, .002); c.ball((g * .106, -.845, .668), (.008, .010, .010), 0xFFFFFF, .001); c.ball((g * .040, -1.115, .465), (.014, .012, .014), 0x3A2A26, .002)
            # galloping: the front pair tucked and reaching, the back pair thrown out
            f = 1 if g > 0 else 0
            c.line([(g * .13, -.42, -.08), (g * .135, -.60 - .10 * f, -.26 + .06 * f), (g * .13, -.52 - .22 * f, -.50 + .08 * f)], .068, body, .044, k=.03); c.rod((g * .13, -.52 - .22 * f, -.50 + .08 * f), (g * .13, -.50 - .24 * f, -.58 + .08 * f), .052, 0x5A4030, .060)
            c.line([(g * .13, .48, -.04), (g * .135, .56 + .10 * f, -.26), (g * .13, .74 + .10 * f, -.44)], .078, body, .044, k=.03); c.rod((g * .13, .74 + .10 * f, -.44), (g * .13, .80 + .10 * f, -.49), .052, 0x5A4030, .060)
        if antlers:
            for g in (-1, 1): c.line([(g * .05, -.70, .78), (g * .16, -.62, .98), (g * .24, -.66, 1.16)], .026, 0x8A6442, .014, k=.01); c.rod((g * .16, -.62, .98), (g * .13, -.76, 1.08), .020, 0x8A6442, .011); c.rod((g * .21, -.63, 1.06), (g * .31, -.58, 1.13), .018, 0x8A6442, .010)
            c.ball((0, -1.12, .49), .045, 0xC8322A, .004); c.ball((0, .70, .20), (.07, .10, .07), mane, .03)
        else:
            c.P(lambda x, y, z: cap(x, y, z, (0, -.68, .80), (0, -.34, .30), .060, .085) - .020 * np.sin(z * 60 + y * 20), mane, (-.12, .12, -.80, -.22, .18, .90), .02); c.ball((0, -.80, .77), (.045, .08, .05), mane, .02)
            c.line([(0, .64, .16), (0, .84, .16), (.03, .94, -.08), (0, .90, -.32)], .070, mane, .025, k=.02)
        c.P(lambda x, y, z: smax(np.abs(ell(x, y, z, (0, .04, .03), (.235, .60, .275))) - .012, np.maximum(np.abs(y - .04) - .24 + .10 * ss(-z, -.1, .25), -.16 - z), .02), two(lambda x, y, z: (np.abs(np.abs(y - .04) - .20 + .10 * ss(-z, -.1, .25)) < .022) | (z < -.13), wood(tack, tone_(tack, .75), 5, .3), GOLD), (-.27, .27, -.26, .34, -.19, .32), .006)
        c.ball((0, .06, .285), (.15, .24, .055), wood(0x7A4630, 0x5A3020, 7, .4), .03); c.ball((0, .28, .33), (.14, .05, .085), wood(0x7A4630, 0x5A3020, 7, .4), .03); c.ball((0, -.15, .325), (.06, .04, .06), wood(0x7A4630, 0x5A3020, 7, .4), .02)
        c.P(lambda x, y, z: np.abs(ell(x, y, z, (0, -.36, .07), (.21, .26, .28))) - .010 + .5 * np.maximum(np.abs(z - .02 - .25 * (y + .60)) - .028, 0), tack2, (-.24, .24, -.66, -.3, -.12, .22), .004)
        c.torus((0, -.93, .54), .100, .012, tack2, axis=1, k=.004); c.line([(.09, -.92, .54), (.16, -.62, .40), (.10, -.20, .36)], .012, tack2); c.line([(-.09, -.92, .54), (-.16, -.62, .40), (-.10, -.20, .36)], .012, tack2)
        for y in (-.62, -.50): c.ball((0, y, .02 + (y + .62) * .3), .030, gold())
    def tone_(c, t): return sum(int(max(0, min(255, ((c >> s) & 255) * t))) << s for s in (16, 8, 0))
    @part('HorseWhite', 1.3, 2600, .0040)
    def _(c): horse(c, 0xF2EADB, 0xD8C8B4, 0xE0B45E, RED, TEAL)
    @part('HorseChestnut', 1.3, 2600, .0040)
    def _(c): horse(c, 0xA8683E, 0x7C4628, 0xF0E2C4, TEAL, RED)
    @part('HorseDeer', 1.3, 2700, .0040)
    def _(c): horse(c, 0x9C7450, 0xD8C0A0, 0xF2EADB, GREENF, GOLD, True)

    # ------------------------------------------------------------ the chair swing: the crown turns and rises, twelve chairs on chains
    @part('swing_base', 4, 1700, .0034, node=False)
    def _(c):
        c.lathe([(0, -.5), (1.75, -.5), (1.75, .20), (1.55, .30), (0, .30)], stony(0x8E8880, 0x6C6862), r=.05); a_ = lambda x, y: np.arctan2(y, x)
        def panel(x, y, z): u = (a_(x, y) / tau * 8) % 1 - .5; q = (np.abs(u) < .36) & (z > .62) & (z < 3.5); d = np.abs(u) * 2.2 + np.abs(z - 2.05) / 1.35; r = np.where(q[:, None], teal()(x, y, z), cream()(x, y, z)); r = np.where((q & (d < .86))[:, None], rgb(GOLD), r); return np.where((q & (d < .70))[:, None], rgb(RED), r)
        c.lathe([(0, .3), (.86, .3), (.86, 4.0), (.60, 4.0), (.60, 3.6), (0, 3.6)], panel, r=.03); [c.lathe([(.8, z), (.97, z), (.97, z + .14), (.8, z + .14)], gold(), r=.03) for z in (.34, 3.62, 3.92)]
        for i in range(14): a = i * tau / 14; c.ball((1.62 * math.cos(a), 1.62 * math.sin(a), .27), (.36, .36, .10 + .04 * math.sin(i * 5)), snowy, .08)
    node('SwingBase', ('swing_base', Matrix())); bulbs('SwingBase', [(1.0 * math.cos(i * tau / 16), 1.0 * math.sin(i * tau / 16), z, .05, LAMPS[i % 5] if z > 2 else WARM, i % 8 / 8) for i in range(16) for z in (.41, 3.86)])
    SR = 3.3
    @part('swing_slice', 3.6, 1500, .0034, node=False, hide=cutp)
    def _(c):
        w = wedge('Z', H2); s = math.sin(math.radians(H2)); deg = lambda x, y: np.degrees(np.arctan2(x, -y))
        def ring(prof, col, k=.004, r=.02):
            P_ = np.asarray(prof, float); R_ = P_[:, 0].max() + r; c.P(lambda x, y, z: np.maximum(poly2(np.hypot(x, y), z, P_) - r, w(x, y, z)), col, (-R_ * s - .02, R_ * s + .02, -R_, -max(P_[:, 0].min() - r, 0) * .9, P_[:, 1].min() - r, P_[:, 1].max() + r), k)
        ring([(.3, .20), (3.7, .20), (3.7, .28), (.3, .28)], lambda x, y, z: mix(cream()(x, y, z), 0x9CC4CE, .8 * (np.abs(np.hypot(x, y) - 2.2) < .45)))
        ring([(3.70, .02), (3.78, .02), (3.78, .72), (3.70, .72)], lambda x, y, z: np.where((np.abs(deg(x, y)) / 11 + np.abs(z - .37) / .26 < 1)[:, None], rgb(GOLD), red()(x, y, z)))
        [ring([(3.74, z), (3.84, z), (3.84, z + .05), (3.74, z + .05)], cream()) for z in (0, .70)]
        ring([(.3, 2.30), (.42, 2.28), (1.6, 1.30), (3.80, .78), (3.76, .70), (1.6, 1.20), (.3, 2.20)], lambda x, y, z: np.where((deg(x, y) > 0)[:, None], teal()(x, y, z), cream()(x, y, z)), .006)
        c.rod((0, -.4, .14), (0, -SR - .1, .14), .070, gold(), k=.02); c.box((0, -SR, -.10), (.34, .14, .20), IRON, .04); c.rod((-.16, -SR, -.03), (.16, -SR, -.03), .035, IRON)
    @part('swing_mid', 3, 700, .0034, node=False)
    def _(c): c.rod((0, 0, -4.3), (0, 0, .3), .44, cream()); [c.torus((0, 0, z), .44, .05, red(), k=.01) for z in np.arange(-4.0, 0, .55)]; c.lathe([(0, 2.1), (.46, 2.2), (.50, 2.34), (.22, 2.62), (0, 2.62)], gold(), r=.03); flag(c, (0, 0, 2.6), RED, 1.0, .66)
    node('SwingCrown', ('swing_mid', Matrix()), *[('swing_slice', turn('Z', i * 30)) for i in range(12)])
    bulbs('SwingCrown', [(*P_(3.86, i * 6 + 3, .02), .048, WARM, i % 6 / 6) for i in range(60)] + [(*P_(3.86, i * 10 + 5, .74), .052, LAMPS[i % 5], i % 6 / 6) for i in range(36)] + [(*P_(r, i * 30 + 15, z), .05, WARM, j / 5) for i in range(12) for j, (r, z) in enumerate(((3.1, 1.00), (2.4, 1.17), (1.7, 1.34), (1.2, 1.72), (.8, 2.06)))] + [(*P_(2.2, i * 30, .17), .05, WARM, i / 12) for i in range(12)])
    @part('SwingChair', 1.9, 1700, .0036)   # hangs from its hook at the origin; the seat 5.2 down; it flies -Y first
    def _(c):
        z = -5.20
        c.box((0, .02, z - .05), (.50, .44, .07), oak(0), .025); c.box((0, .02, z + .015), (.44, .38, .045), wood(0x8A3A44, 0x6E2C36, 6, .4), .02)
        c.P(lambda x, y, zz: rbox(x, y - .24 - .10 * (zz - z), zz, (0, 0, z + .33), (.25, .025, .30), .02), red(), (-.27, .27, .15, .38, z, z + .66), .01); c.ball((0, .235, z + .42), (.09, .02, .09), GOLD, .004)
        for g in (-1, 1): c.rod((g * .25, .22, z + .26), (g * .25, -.17, z + .26), .024, gold()); c.rod((g * .25, -.17, z + .26), (g * .25, -.17, z - .02), .020, gold()); [c.P(lambda x, y, zz, g=g, y1=y1: cap(x, y, zz, (g * .13, 0, 0), (g * .25, y1, z + .27), .011, .011) - .006 * np.abs(np.sin(zz * 34)), IRON, (min(g * .12, g * .27), max(g * .12, g * .27), min(0, y1) - .02, max(0, y1) + .02, z + .26, .02), .002) for y1 in (.20, -.16)]
        c.rod((-.25, -.17, z + .27), (.25, -.17, z + .27), .018, BRASS); c.rod((-.17, 0, 0), (.17, 0, 0), .026, IRON); c.box((0, -.22, z - .30), (.40, .10, .03), oak(0), .01); [c.rod((g * .17, -.18, z - .03), (g * .17, -.21, z - .28), .014, IRON) for g in (-1, 1)]
    AT.update({'Wheel': (0, 0, HUB), 'Carousel': (16, 0, 0), 'CarouselBase': (16, 0, 0), 'HorseWhite': (16, -4.35, 1.35), 'HorseChestnut': (14, -10, 1.4), 'HorseDeer': (17, -10, 1.4), 'SwingBase': (30, 0, 0), 'SwingCrown': (30, 0, 5.9), 'SwingChair': (30, -SR, 5.87),
        'CarRed': (0, R * math.sin(math.radians(195)), HUB + R * math.cos(math.radians(195))), 'CarTeal': (22, -9, 2.4), 'CarGold': (0, R * math.sin(math.radians(165)), HUB + R * math.cos(math.radians(165)))})
    K.build('carnival_rides', 2048, {'all': ((14, -34, 11), (14, 0, 6)), 'wheel': ((-15, -9, 5), (0, 0, 8)), 'deck': ((-8, -5, 3.2), (-1, 0, 1.6)), 'car': ((16, -10.5, 2.8), (16, 0, 2.4)), 'horses': ((15.6, -13.6, 2.0), (15.5, -10, 1.4)), 'swing': ((25, -9, 2.5), (30, 0, 4.4)), 'chair': ((28.6, -5.6, 1.6), (30, -3.3, .9)), 'gond': ((19.5, -10.5, 1.4), (22, -9, .9))})

if KEY == 'stalls':
    # ------------------------------------------------------------ the gate
    @part('Gate', 7.5, 9000, .0034)
    def _(c):
        for g in (-1, 1):
            c.box((g * 3.6, 0, -.4), (1.15, 1.15, .95), stony(0x8E8880, 0x6C6862), .08); X = g * 3.6
            c.P(lambda x, y, z, X=X: np.maximum(np.hypot(x - X, y) - .36, np.maximum(.5 - z, z - 4.6)), lambda x, y, z, X=X: np.where((np.sin(np.arctan2(y, x - X) + z * 3.2) > 0)[:, None], red()(x, y, z), cream()(x, y, z)), (X - .4, X + .4, -.4, .4, .5, 4.6), .02)
            c.torus((X, 0, .60), .40, .08, gold(), k=.02); c.torus((X, 0, 4.55), .42, .10, gold(), k=.02)
            c.P(lambda x, y, z, X=X: smax((np.hypot(x - X, y) - .62 * (1 - (z - 4.62) / 1.35)) * .9, 4.62 - z, .03), lambda x, y, z, X=X: np.where((np.sin(np.arctan2(y, x - X) * 5) > 0)[:, None], teal()(x, y, z), cream()(x, y, z)), (X - .66, X + .66, -.66, .66, 4.6, 5.99), .02)
            c.ball((X, 0, 5.98), .11, gold()); flag(c, (X, 0, 6.05), RED if g < 0 else GOLD, .95, .62); [c.ball((X + .50 * a, .50 * b, .56), (.26, .26, .09), snowy, .06) for a in (-1, 1) for b in (-1, 1)]
        arch = lambda x: .55 * (1 - (x / 3.3) ** 2)
        for y0, y1, m, col in ((-.10, .10, 0, gold()), (-.15, .15, .10, red())): c.P(lambda x, y, z, m=m, y1=y1: smax(np.maximum(np.abs(x) - 3.3 + m * 1.5, np.maximum(3.55 + m + arch(x) * .8 - z, z - 4.72 + m - arch(x))), np.abs(y) - y1, .02), col, (-3.3, 3.3, -.18, .18, 3.5, 5.3), .01)
        for sd in (0, 180):
            with c.at(az=sd):
                for i, ch in enumerate('CARNIVAL'): x = (i - 3.5) * .68; c.text(ch, (x, -.155, 4.10 + arch(x) * .9), .62, WHITE, .045)
        c.P(lambda x, y, z: smax(np.abs(z - 4.76 - arch(x)) - .055 - .02 * noise(x, y, z * 0, 3), np.maximum(np.abs(x) - 3.1, np.abs(y) - .15), .05), snowy, (-3.1, 3.1, -.2, .2, 4.6, 5.45), .02)
    arch = lambda x: .55 * (1 - (x / 3.3) ** 2)
    bulbs('Gate', [(x, sd * .17, z, .050, LAMPS[k % 5] if up else WARM, k % 8 / 8) for sd in (-1, 1) for up in (0, 1) for k, x in enumerate(np.linspace(-2.95, 2.95, 17)) for z in ((4.66 + arch(x)) if up else (3.61 + arch(x) * .8),)] + [(g * 3.6 + .47 * math.cos(a), .47 * math.sin(a), 4.56, .045, WARM, i / 10) for g in (-1, 1) for i in range(10) for a in (i * tau / 10,)])

    # ------------------------------------------------------------ the food stand: open to -Y over its counter, the seller inside
    @part('stand_body', 5, 7000, .0034, node=False)
    def _(c):
        W, D = 2.4, 1.35
        c.box((0, 0, -.3), (2 * W + .1, 2 * D + .1, .42), oak(0), .03)
        def panel(x, y, z): return np.where((np.floor((x + 9.8) / .30) % 2 == 0)[:, None], red()(x, y, z), cream()(x, y, z))
        c.box((0, -D + .05, .1), (2 * W, .10, .94), panel, .02); c.box((0, -D + .12, 1.02), (2 * W + .16, .56, .075), oak(0), .03); c.box((0, -D - .01, .10), (2 * W + .04, .06, .12), teal(), .02)
        c.box((0, D - .05, .1), (2 * W, .10, 2.55), rows_(teal(), .22), .02)
        for g in (-1, 1):
            c.box((g * (W - .05), 0, .1), (.10, 2 * D, 1.0), rows_(teal(), .22, 1), .02); c.box((g * (W - .05), .75, .1), (.10, 1.2, 2.5), rows_(teal(), .22, 1), .02); c.box((g * (W - .07), -D + .07, 1.0), (.14, .14, 1.75), cream(), .03)
        for z, w in ((1.35, 1.7), (1.85, 1.7)): c.box((-1.0, D - .24, z), (w, .30, .05), oak(0), .015)
        rng = np.random.default_rng(4)   # jars of colour and boxes on the shelves
        for i in range(12): x = -1.72 + (i % 6) * .29; z = 1.40 if i < 6 else 1.90; col = (RED, GOLD, GREENF, PINK, 0x7FB0D8, WHITE)[(i * 5 + i // 6) % 6]; c.cyl((x, D - .25, z), .095, .22, 0xD8E4E4, .02); c.cyl((x, D - .25, z + .015), .099, .15, lumpy(col, tone_(col, .7), .6, 60), .02); c.cyl((x, D - .25, z + .215), .075, .05, IRON if i % 2 else GOLD, .012)
        # the fryer and its hood, a hot plate, the cotton candy drum
        c.box((1.15, D - .42, .12), (1.3, .62, .86), 0xA8ACAE, .03); c.box((1.15, D - .45, .98), (1.2, .50, .06), 0x4A4442, .015); c.box((.86, D - .45, 1.0), (.42, .36, .07), 0xC98E2E, .02); c.rod((.86, D - .62, 1.08), (.86, D - .92, 1.16), .016, IRON)
        for i in range(3): c.rod((1.30 + i * .15, D - .45, 1.06), (1.30 + i * .15, D - .45, 1.24), .045, lumpy(0xC98440, 0x8E5226, .5, 60)); c.rod((1.30 + i * .15, D - .45, 1.24), (1.30 + i * .15, D - .45, 1.38), .010, 0xE8D2A0)
        c.box((1.15, D - .28, 1.9), (1.3, .46, .30), 0xA8ACAE, .05); c.box((1.15, D - .22, 2.15), (.42, .30, .45), 0xA8ACAE, .04); c.box((1.15, D - .52, 1.90), (1.34, .03, .06), gold(), .01)
        # on the counter: mustard and ketchup, napkins, candy apples in a rack
        for x, col in ((-1.95, GOLD), (-1.82, RED)): c.cyl((x, -D + .20, 1.095), .042, .15, col, .015); c.rod((x, -D + .20, 1.24), (x, -D + .20, 1.30), .018, col, .006)
        c.box((-1.62, -D + .20, 1.095), (.16, .12, .13), 0xA8ACAE, .015); c.box((-1.62, -D + .20, 1.13), (.13, .13, .08), WHITE, .01); c.box((1.72, -D + .18, 1.095), (.86, .34, .03), WHITE, .012)
        for i in range(8): x, y = 1.42 + (i % 4) * .20, -D + .09 + (i // 4) * .17; c.ball((x, y, 1.19), .068, lumpy(0xB01C22, 0x7A1014, .4, 30), .004); c.rod((x, y, 1.24), (x + .008, y, 1.37), .010, 0xE8D2A0)
    def rows_(col, bh, ax=0):   # upright boards, a dark seam between
        return lambda x, y, z: mix(col(x, y, z), 0x24484E, .75 * (np.abs(((x, y)[ax] / bh) % 1 - .5) > .455))
    def tone_(c, t): return sum(int(max(0, min(255, ((c >> s) & 255) * t))) << s for s in (16, 8, 0))
    def canopy(c, W, y0, y1, z0, z1, n, a, b, snow=True):   # striped cloth from its low front edge (y0, z0) up to the back (y1, z1), a scalloped edge in front and down the sides
        w = 2 * W / n; s = (z1 - z0) / (y1 - y0); k = 1 / math.hypot(1, s); u = lambda x: ((x + W) / w % 1) * 2 - 1; col = lambda x, y, z: np.where((np.floor((x + W) / w) % 2 == 0)[:, None], rgb(a), rgb(b))
        c.P(lambda x, y, z: smax(np.abs(z - z0 - s * (y - y0)) * k - .030 - .018 * (1 - u(x) ** 2), np.maximum(np.abs(x) - W, np.maximum(y0 - y, y - y1)), .02), col, (-W, W, y0, y1, z0 - .1, z1 + .1), .005)
        scallops(c, -W, W, y0 + .01, z0 + .02, n, a, b, .30)
        for g in (-1, 1): c.P(lambda x, y, z, g=g: smax(np.abs(x - g * (W - .02)) - .02, np.maximum(np.maximum(y0 - y, y - y1), np.maximum(z - z0 - s * (y - y0), z0 + s * (y - y0) - .10 - .12 * np.abs(np.sin((y - y0) * pi / w)) - z)), .01), two(lambda x, y, z: np.floor((y - y0) / w) % 2 == 0, lambda *q: paint(len(q[0]), b), a), (g * (W - .02) - .05, g * (W - .02) + .05, y0, y1, z0 - .25, z1 + .02), .005)
        if snow: c.P(lambda x, y, z: smax(np.abs(z - z0 - s * (y - y0) - .075) * k - .055 - .02 * noise(x, y, z * 0, 3), np.maximum(np.abs(x) - W + .06, np.maximum(y1 - (y1 - y0) * (.45 + .10 * np.sin(x * 2.1) + .05 * np.sin(x * 5.3 + 1)) - y, y - y1 + .02)), .06), snowy, (-W, W, y0, y1, z0, z1 + .25), .02)
    @part('stand_roof', 5, 4200, .0034, node=False)
    def _(c):
        canopy(c, 2.75, -2.1, 1.45, 2.62, 3.25, 11, RED, WHITE); [c.rod((g * 2.33, -1.28, 2.70), (g * 2.70, -2.05, 2.62), .025, IRON) for g in (-1, 1)]
        c.box((0, -1.30, 2.60), (4.8, .10, .13), cream(), .02); c.box((0, 1.28, 2.62), (4.8, .10, .60), rows_(teal(), .22), .02)
        [c.rod((g * 1.0, -1.35, 2.75), (g * 1.0, -1.35, 3.2), .035, IRON) for g in (-1, 1)]; sign(c, 'FAIR FOOD', 3.0, .82, (0, -1.38, 3.50), .36, teal()); snowcap(c, -1.42, 1.42, -1.42, -1.34, 3.91, .08, .035, .012, 6)
        with c.at((2.0, -1.2, 2.82), ay=16):   # the great corn dog on the roof
            c.rod((0, 0, 0), (0, 0, .60), .05, 0xE8D2A0); c.rod((0, 0, .68), (0, 0, 1.42), .21, lumpy(0xCF8A40, 0x9A5C28, .5, 9), .20, k=.02); c.line([(.10, -.185, .72), (-.10, -.19, .84), (.10, -.20, .98), (-.10, -.20, 1.12), (.09, -.19, 1.26), (-.04, -.17, 1.40)], .032, GOLD)
    node('Stand', ('stand_body', Matrix()), ('stand_roof', Matrix()))
    bulbs('Stand', [(x, -2.10, 2.30, .045, WARM, k % 6 / 6) for k, x in enumerate(np.linspace(-2.5, 2.5, 12))] + [(-1.62 + i * .27, -1.44, 3.50 + g * .46, .040, LAMPS[i % 5], i % 6 / 6) for i in range(13) for g in (-1,)] + [(g * 1.55, -1.44, 3.50 + q, .040, LAMPS[k % 5], k / 4) for g in (-1, 1) for k, q in enumerate((-.28, 0, .28))] + [(x, -.3, 2.62, .085, WARM, 0) for x in (-1.2, 1.2)])

    @part('PopCart', 2.6, 6000, .0034)
    def _(c):   # its glass case faces -Y; the seller stands behind
        c.box((0, 0, .52), (1.25, .72, .42), red(), .04); sign(c, 'POPCORN', 1.05, .28, (0, -.37, .73), .115, red(), th=.04); c.box((0, 0, .93), (1.32, .80, .05), oak(0), .02)
        for g in (-1, 1): [c.box((g * .56, d * .30, .98), (.045, .045, .80), gold(), .012) for d in (-1, 1)]
        c.box((0, 0, 1.76), (1.24, .72, .07), gold(), .02); rng = np.random.default_rng(3)
        c.P(lambda x, y, z: smax(ell(x, y, z, (-.17, .02, .98), (.41, .33, .34)) - .016 * np.abs(noise(x, y, z, 55)) - .010 * noise(x, y, z, 23), .97 - z, .01), lambda x, y, z: mix(paint(len(x), 0xF8E8B8), 0xE0B050, .55 * ss(noise(x, y, z, 48), .1, .9)), (-.55, .55, -.31, .33, .96, 1.40), .006)
        c.rod((0, .0, 1.76), (0, .0, 1.60), .02, IRON); c.lathe([(0, 1.44), (.13, 1.44), (.17, 1.62), (0, 1.62)], 0xA8ACAE, r=.015)
        for x in (-.52, .52): c.box((x, -.30, 1.0), (.02, .02, .7), gold(), .005)
        c.P(lambda x, y, z: smax((np.abs(x) - .78 * (1 - (z - 1.86) / .75)), np.maximum(np.maximum(1.86 - z, z - 2.36), np.abs(y) - .52 * (1 - (z - 1.86) / 1.0)), .03), lambda x, y, z: np.where((np.floor((x + 5) / .19) % 2 == 0)[:, None], rgb(RED), rgb(WHITE)), (-.80, .80, -.54, .54, 1.84, 2.40), .01)
        [scallops(c, -.78, .78, y, 1.88, 8, WHITE, RED, .14, .02) for y in (-.50, .50)]; c.ball((0, 0, 2.42), .07, gold()); c.ball((0, .02, 2.36), (.30, .24, .06), snowy, .03)
        for g in (-1, 1): c.box((g * .56, 0, 1.82), (.05, .7, .06), gold(), .01)
        for g in (-1, 1):   # spoked wheels, a leg at the other end
            c.torus((.34, g * .42, .34), .31, .032, IRON, axis=1); [c.rod((.34, g * .42, .34), (.34 + .30 * math.cos(k * tau / 8), g * .42, .34 + .30 * math.sin(k * tau / 8)), .016, gold()) for k in range(8)]; c.ball((.34, g * .42, .34), (.06, .05, .06), gold()); c.rod((-.48, g * .28, 0), (-.48, g * .28, .54), .035, IRON)
        c.rod((.34, -.42, .34), (.34, .42, .34), .025, IRON); [c.rod((-.60, g * .30, .82), (-1.0, g * .30, .92), .024, oak(0)) for g in (-1, 1)]; c.rod((-1.0, -.32, .92), (-1.0, .32, .92), .026, oak(1))
    bulbs('PopCart', [(x, -.53, 1.75, .030, WARM, k % 4 / 4) for k, x in enumerate(np.linspace(-.70, .70, 9))] + [(0, 0, 1.70, .055, WARM, 0)])

    # ------------------------------------------------------------ the water game: guns on the rail, ducks on three painted waves
    BW, BD = 3.0, 1.75
    @part('water_booth', 6, 8600, .0034, node=False)
    def _(c):
        c.box((0, 0, -.3), (2 * BW + .1, 2 * BD + .1, .40), oak(0), .03)
        c.box((0, -BD + .05, .1), (2 * BW, .10, .80), lambda x, y, z: np.where((z - .48 > .10 * np.sin(x * 5.2))[:, None], cream()(x, y, z), rgb(0x3F7FA6)), .02); c.box((0, -BD + .08, .88), (2 * BW + .14, .42, .075), oak(0), .03)
        def sky(x, y, z): q = mix(paint(len(x), 0x8FC4D8), 0xD8EAEE, ss(z, .6, 2.6)); h = 1.95 + .30 * np.sin(x * 1.3 + 1) + .10 * np.sin(x * 3.7); q = np.where((z < h)[:, None], rgb(0xC4DCE6), q); h = 1.45 + .20 * np.sin(x * 2.1 + 4); q = np.where((z < h)[:, None], rgb(0x6FA6BE), q); s = np.hypot(x - 1.9, z - 2.36); return np.where((s < .24)[:, None], rgb(0xF4C85A), q)
        c.box((0, BD - .05, .1), (2 * BW, .10, 2.75), sky, .02)
        for g in (-1, 1): c.box((g * (BW - .05), 0.1, .1), (.10, 2 * BD - .2, 2.6), rows_(wood(0x3F7FA6, 0x2F6284, 3, .3), .24, 1), .02); c.box((g * (BW - .07), -BD + .07, .9), (.15, .15, 1.95), cream(), .03)
        for z, y, ph, col in ((.80, .20, 0, 0x2F6E94), (1.28, .70, 1.4, 0x3F86AC), (1.76, 1.20, 2.9, 0x5CA2C0)):   # a wave's crest hides each row's track
            c.P(lambda x, y_, zz, z=z, y=y, ph=ph: smax(np.maximum(np.abs(x) - BW + .11, np.abs(y_ - y) - .035), np.maximum(zz - z - .055 * np.sin(x * 6.5 + ph) - .02 * np.sin(x * 13 + ph), .1 - zz), .012), lambda x, y_, zz, z=z, ph=ph, col=col: np.where((zz > z + .055 * np.sin(x * 6.5 + ph) + .02 * np.sin(x * 13 + ph) - .065)[:, None], rgb(0xF0F5F6), wood(col, tone_(col, .82), 4, .3)(x, y_, zz)), (-BW, BW, y - .05, y + .05, .08, z + .10), .004)
        c.box((0, -BD + .10, 2.45), (2 * BW, .06, .10), oak(0), .02); c.rod((-BW + .1, -.9, 2.52), (BW - .1, -.9, 2.52), .025, IRON)
        for x in (-2.1, -.7, .7, 2.1): c.cyl((x, -BD + .06, .955), .085, .10, IRON, .02); c.rod((x, -BD + .06, 1.05), (x, -BD + .06, 1.14), .035, gold())
    @part('water_roof', 6, 4600, .0034, node=False)
    def _(c):
        canopy(c, 3.35, -2.35, 1.85, 2.74, 3.38, 13, 0x3F7FA6, WHITE); [c.rod((g * 2.93, -1.68, 2.80), (g * 3.30, -2.30, 2.74), .025, IRON) for g in (-1, 1)]; c.box((0, -1.68, 2.70), (6.0, .10, .14), cream(), .02); c.box((0, 1.70, 2.75), (6.0, .10, .60), wood(0x3F7FA6, 0x2F6284, 3, .3), .02)
        [c.rod((g * 1.3, -1.72, 2.85), (g * 1.3, -1.72, 3.3), .035, IRON) for g in (-1, 1)]; sign(c, 'SPLASH ALLEY', 3.9, .84, (0, -1.76, 3.62), .31, wood(0x2F6E94, 0x234F6C, 3, .3)); snowcap(c, -1.85, 1.85, -1.80, -1.72, 4.04, .08, .035, .012, 6)
        for g in (-1, 1): c.ball((g * 2.35, -1.70, 3.46), (.20, .10, .20), 0x7FC4E4, .01); c.rod((g * 2.35, -1.70, 3.52), (g * 2.35, -1.70, 3.82), .15, 0x7FC4E4, .02, k=.05); c.rod((g * 2.35, -1.68, 2.9), (g * 2.35, -1.68, 3.4), .025, IRON)
    node('WaterBooth', ('water_booth', Matrix()), ('water_roof', Matrix()))
    bulbs('WaterBooth', [(x, -2.35, 2.42, .045, WARM, k % 6 / 6) for k, x in enumerate(np.linspace(-3.1, 3.1, 14))] + [(-1.80 + i * .30, -1.82, 3.14, .040, LAMPS[i % 5], i % 6 / 6) for i in range(13)] + [(x, -1.0, 2.70, .085, WARM, 0) for x in (-1.8, 0, 1.8)])
    @part('WaterGun', .9, 1500, .0036)   # turns on its post at the origin; the muzzle at (0, -.42, .11)
    def _(c):
        c.ball((0, 0, .0), .045, gold()); c.box((0, 0, 0), (.05, .07, .09), IRON, .01); c.rod((0, .16, .11), (0, -.24, .11), .062, wood(RED, RED2, 9, .3)); c.rod((0, -.24, .11), (0, -.42, .11), .030, gold(), .024); [c.torus((0, y, .11), .064, .010, GOLD, axis=1) for y in (-.20, .02, .16)]
        c.ball((0, .02, .215), (.075, .11, .075), 0x8CC8E0, .006); c.line([(0, .15, .09), (0, .21, .02), (0, .20, -.07)], .026, IRON); c.line([(0, .02, .05), (0, .07, .01), (0, .13, .03)], .010, IRON)
    def duck(c, a, b, beak=0xE8842A):   # a wooden cut-out swimming to -X, its foot on the origin, painted both sides
        body = lambda x, z: smin(ell(x, x * 0, z, (.02, 0, .20), (.20, 1, .115)), smin(ell(x, x * 0, z, (-.10, 0, .345), (.088, 1, .085)), poly2(x, z, [(.12, .20), (.28, .33), (.20, .14)]) - .01, .03), .05)
        c.P(lambda x, y, z: smax(body(x, z), np.abs(y) - .020, .010), lambda x, y, z: np.where((ell(x, x * 0, z, (.07, 0, .21), (.095, 1, .055)) < 0)[:, None], rgb(b), wood(a, tone_(a, .85), 9, .25)(x, y, z)), (-.22, .32, -.03, .03, .07, .45), .004)
        c.slab([(-.17, .37), (-.27, .335), (-.26, .31), (-.165, .315)], .032, beak, r=.006); c.box((0, 0, -.30), (.035, .022, .42), oak(2), .006)
        for g in (-1, 1): c.ball((-.115, g * .020, .365), (.016, .006, .018), 0x241C1A, .001)
        for q in (.5, .72, .94): c.rod((.02 + q * .12, -.026, .155 + q * .02), (.07 + q * .10, -.026, .215 + q * .03), .004, tone_(b, .8))
    @part('Duck', 1.1, 900, .0034)
    def _(c): duck(c, 0xF2C53A, 0xE09A28)
    @part('DuckBlue', 1.1, 900, .0034)
    def _(c): duck(c, 0x4F93B8, 0xF4E9D2)
    @part('DuckGold', 1.1, 900, .0034)
    def _(c): duck(c, 0xD8A018, 0xFFE48A, RED); c.ball((-.10, 0, .445), (.05, .02, .02), RED, .004); c.slab([(-.16, .43), (-.15, .52), (-.125, .47), (-.10, .54), (-.075, .47), (-.05, .52), (-.04, .43)], .03, GOLD, r=.006)
    @part('Plush', 1.0, 1500, .0036)
    def _(c):   # a moose plush on a string (the arcade's prize too), its loop at the origin
        f = lumpy(0xB07C4C, 0x8A5A34, .5, 60); c.rod((0, 0, 0), (0, .01, -.12), .006, WHITE); c.ball((0, 0, -.22), (.10, .09, .092), f, .01); c.ball((0, 0, -.42), (.115, .10, .135), f, .02); c.ball((0, -.082, -.24), (.045, .035, .035), 0xE8CFA0, .004); c.ball((0, -.115, -.228), (.014, .010, .011), 0x2A1C18, .001); c.ball((0, -.075, -.42), (.075, .04, .09), 0xE8CFA0, .01)
        for g in (-1, 1): c.ball((g * .075, 0, -.145), (.036, .025, .036), f, .008); c.ball((g * .037, -.082, -.205), .011, 0x2A1C18, .001); c.ball((g * .125, -.02, -.37), (.038, .045, .080), f, .012); c.ball((g * .065, -.05, -.54), (.050, .070, .050), f, .012); c.ball((g * .032, -.085, -.315), (.035, .018, .026), RED, .003)
        c.ball((0, -.09, -.315), .014, RED2, .002); c.ball((0, -.115, -.262), (.052, .050, .042), 0xD9B485, .012)
        for g in (-1, 1):   # felt antlers
            c.rod((g * .045, 0, -.150), (g * .125, 0, -.105), .015, 0xE8CFA0); c.ball((g * .155, 0, -.090), (.052, .014, .030), 0xE8CFA0, .008); [c.ball((g * x, 0, z), (.014, .012, .026), 0xE8CFA0, .008) for x, z in ((.125, -.062), (.155, -.055), (.188, -.062))]

    # ------------------------------------------------------------ what stands about
    @part('Pole', 3, 700, .0034)
    def _(c):
        c.box((0, 0, -.4), (.44, .44, .55), oak(2), .04); c.rod((0, 0, .1), (0, 0, 4.0), .060, lambda x, y, z: np.where((np.sin(np.arctan2(y, x) + z * 5) > 0)[:, None], rgb(RED), rgb(WHITE)), .048); c.ball((0, 0, 4.05), .085, gold()); c.torus((0, 0, 3.86), .055, .018, IRON); c.ball((0, 0, .16), (.24, .24, .06), snowy, .03)
    def sagged(x, L=8.0, s=.55): return -s * (1 - (2 * x / L) ** 2)
    @part('String', 4.5, 420, .0030)   # 8 m from hook to hook along X, the hooks at z 0
    def _(c):
        c.line([(x, 0, sagged(x)) for x in np.linspace(-4, 4, 9)], .014, IRON, n=2); [c.cyl((x, 0, sagged(x) - .075), .024, .07, IRON, .006) for x in np.arange(-3.5, 3.6, .5)]
    bulbs('String', [(x, 0, sagged(x) - .115, .055, WARM if i % 3 else LAMPS[(i // 3) % 4 + 1], i % 5 / 5) for i, x in enumerate(np.arange(-3.5, 3.6, .5))])
    @part('Bunting', 4.5, 900, .0030)
    def _(c):
        c.line([(x, 0, sagged(x)) for x in np.linspace(-4, 4, 9)], .012, WHITE, n=2)
        for i, x in enumerate(np.arange(-3.6, 3.7, .48)): z = sagged(x); col = (RED, GOLD, TEAL, WHITE, GREENF)[i % 5]; c.slab([(x - .16, z + .01), (x + .16, z + .01), (x, z - .36)], .022, col, r=.006)
    @part('Fence', 2.1, 800, .0034)
    def _(c):   # 2 m along X
        for x in (-.95, .95): c.box((x, 0, -.25), (.10, .10, 1.15), red(), .02); c.ball((x, 0, .95), .065, gold()); c.ball((x, 0, .05), (.17, .15, .06), snowy, .03)
        for z in (.28, .72): c.box((0, 0, z), (1.9, .045, .08), cream(), .015)
        for i in range(8): x = -.77 + i * .22; c.box((x, -.032, .14), (.085, .03, .68), cream() if i % 2 else red(), .012); c.ball((x, -.032, .82), (.045, .016, .045), WHITE if i % 2 else RED, .003)
        c.P(lambda x, y, z: smax(np.abs(z - .815) - .028 - .008 * noise(x, y, z * 0, 9), np.maximum(np.abs(x) - .9, np.abs(y - .012) - .03), .02), snowy, (-.92, .92, -.03, .05, .77, .87), .01)
    @part('Table', 2.4, 1700, .0034)
    def _(c):   # a picnic table along X, benches at y +-.72, their tops at .45
        for y in (-.27, 0, .27): c.box((0, y, .70), (1.9, .25, .055), oak(0), .015)
        for g in (-1, 1): c.box((0, g * .72, .40), (1.9, .30, .055), oak(0), .015); c.box((g * .68, 0, .62), (.08, .74, .08), oak(1), .015); c.box((g * .68, 0, .33), (.08, 1.66, .08), oak(1), .015); [c.rod((g * .68, s * .24, .66), (g * .68, s * .62, 0), .050, oak(2)) for s in (-1, 1)]
        c.ball((.66, .10, .755), (.24, .22, .05), snowy, .02); c.ball((-.74, -.74, .455), (.17, .12, .04), snowy, .02)
    @part('Bin', 1.4, 900, .0034)
    def _(c): c.lathe([(0, 0), (.26, 0), (.31, .45), (.27, .86), (.23, .86), (.23, .70), (0, .70)], lambda x, y, z: np.where((np.sin(np.arctan2(y, x) * 7) > 0)[:, None], teal()(x, y, z), cream()(x, y, z)), r=.012); [c.torus((0, 0, z), r, .018, IRON, flat=1.4) for z, r in ((.14, .285), (.70, .295))]; c.ball((0, 0, .72), (.22, .22, .06), snowy, .02); c.box((.08, -.02, .73), (.10, .10, .10), RED, .02)
    @part('Lever', 1.9, 1800, .0034)
    def _(c):   # the operator's box: a big lever and two lamps
        c.box((0, 0, -.1), (.66, .46, 1.02), red(), .04); c.box((0, 0, .90), (.74, .54, .07), gold(), .025); c.box((0, -.235, .22), (.44, .03, .46), cream(), .02); c.slab([(math.cos(math.radians(90 + 72 * i + (36 if j else 0))) * (.075 if j else .17), math.sin(math.radians(90 + 72 * i + (36 if j else 0))) * (.075 if j else .17)) for i in range(5) for j in (0, 1)], .02, GOLD, (0, -.255, .45), .008)
        c.box((.10, 0, .96), (.10, .26, .04), IRON, .01); c.rod((.10, 0, .98), (.10, .12, 1.32), .020, IRON); c.ball((.10, .125, 1.35), .050, RED2); c.cyl((-.18, -.08, .96), .05, .035, IRON, .01); c.cyl((-.18, .10, .96), .05, .035, IRON, .01); c.ball((.30, .12, .0), (.34, .22, .09), snowy, .04)
    bulbs('Lever', [(-.18, -.08, 1.015, .042, 0x7FD6A0, 0), (-.18, .10, 1.015, .042, 0xFF6A4A, .5)])
    for nm, a, b, col in (('Wheel', 'SKY WHEEL', '2 COINS', RED), ('Carousel', 'CAROUSEL', '1 COIN', TEAL), ('Swing', 'CHAIR SWING', '2 COINS', NAVY)):
        @part('Sign' + nm, 2.4, 1500, .0030)
        def _(c, a=a, b=b, col=col):
            for g in (-1, 1): c.box((g * .62, .03, -.3), (.09, .09, 1.95), oak(2), .02); c.ball((g * .62, .03, 1.67), .062, gold()); c.ball((g * .62, 0, .03), (.20, .18, .07), snowy, .03)
            sign(c, a, 1.42, .66, (0, -.03, 1.22), .128, wood(col, tone_(col, .75), 4, .3), txt2=b); snowcap(c, -.64, .64, -.07, .01, 1.545, .06, .028, .008, 9)
        bulbs('Sign' + nm, [(-.66 + i * .22, -.09, z, .024, WARM, i % 4 / 4) for i in range(7) for z in (.90, 1.54)])
    @part('ParkSign', 2.0, 900, .0032)
    def _(c): c.box((0, .04, -.3), (.10, .08, 2.1), oak(2), .02); sign(c, 'PARKING', 1.1, .38, (0, -.03, 1.55), .138, teal(), th=.06); snowcap(c, -.5, .5, -.06, .0, 1.735, .055, .026, .008, 9); c.ball((0, 0, .02), (.24, .20, .08), snowy, .03)
    @part('Log', 2.4, 500, .0036)
    def _(c): c.rod((-1.0, 0, .11), (1.0, 0, .11), .13, grain(0x7A5638, 0x4E3422, 0, 30, .5)); [c.ball((g * 1.09, 0, .11), (.03, .10, .10), 0xD0A070, .01) for g in (-1, 1)]; c.P(lambda x, y, z: smax(np.hypot(y, z - .13) - .155 - .012 * noise(x, y * 0, z * 0, 7), np.maximum(np.abs(x) - .92, .19 + .02 * np.sin(x * 5) - z), .03), snowy, (-.98, .98, -.17, .17, .15, .32), .02)
    @part('Bale', 1.7, 700, .0036)
    def _(c): c.box((0, 0, 0), (.95, .48, .42), lambda x, y, z: mix(paint(len(x), 0xD8B25A), 0xA87E34, .7 * ss(noise(x * .4, y, z, 60), -.1, .9)), .05, sag=.010); [c.box((g * .24, 0, -.004), (.022, .50, .435), 0x9C5A34, .008) for g in (-1, 1)]; c.ball((.14, .02, .42), (.30, .18, .05), snowy, .03)
    @part('Lamppost', 3, 1000, .0034)
    def _(c): c.cyl((0, 0, -.2), .16, .42, IRON, .04); c.rod((0, 0, .2), (0, 0, 2.5), .045, IRON, .036); c.torus((0, 0, 1.4), .05, .02, gold()); [c.rod((g * .10, d * .10, 2.52), (g * .14, d * .14, 2.86), .014, IRON) for g in (-1, 1) for d in (-1, 1)]; c.lathe([(0, 2.48), (.15, 2.50), (.15, 2.54), (0, 2.54)], IRON, r=.01); c.lathe([(0, 2.86), (.24, 2.86), (.05, 3.04), (0, 3.04)], IRON, r=.015); c.ball((0, 0, 3.0), (.19, .19, .07), snowy, .03)
    bulbs('Lamppost', [(0, 0, 2.70, .10, WARM, 0)])
    AT.update({'Gate': (0, 0, 0), 'Stand': (9, 0, 0), 'PopCart': (14, 0, 0), 'WaterBooth': (20, 0, 0), 'WaterGun': (19.3, -1.69, 1.16), 'Duck': (19, .30, .83), 'DuckBlue': (20.4, .80, 1.3), 'DuckGold': (21.4, 1.3, 1.8), 'Plush': (18.4, -.9, 2.5), 'Pole': (0, -8, 0), 'String': (4, -8, 3.9), 'Bunting': (12, -8, 3.4), 'Fence': (1.4, -8, 0), 'Table': (4, -8, 0), 'Bin': (5.8, -8, 0), 'Lever': (7, -8, 0), 'SignWheel': (8.6, -8, 0), 'SignCarousel': (10.3, -8, 0), 'SignSwing': (12, -8, 0), 'ParkSign': (13.6, -8, 0), 'Log': (15.4, -8, 0), 'Bale': (17.2, -8, 0), 'Lamppost': (18.6, -8, 0)})
    K.build('carnival_stalls', 2048, {'gate': ((-1.5, -7.5, 2.0), (0, 0, 3.1)), 'stand': ((8, -5.0, 1.8), (9, 0, 1.9)), 'inside': ((9, -2.3, 1.8), (9, 1, 1.4)), 'cart': ((13, -2.2, 1.7), (14, 0, 1.2)), 'water': ((19.2, -5.6, 1.7), (20, 0, 2.0)), 'ducks': ((19.3, -1.9, 1.7), (20, 1, 1.4)), 'props': ((5, -12.6, 1.8), (6, -8, 1.6)), 'props2': ((14, -12.4, 1.8), (14, -8, 1.4))})
