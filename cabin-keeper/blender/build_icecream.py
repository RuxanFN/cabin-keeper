"""
The Scoop's outside in clay: a cream stucco parlour on a red base, the striped awning, the lit name with ice cream melting
over it, the roof sign and its giant cone, and what stands on the patio. The glass and the colliders are town_map.py's
icecream_bld, on the same measurements; clay_shop.py explains how a shop in clay is built, clay_front.py what fronts share.
    blender -b --factory-startup --python blender/build_icecream.py -- [--out dir] [--preview prefix --only a,b --views front,door]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

STUC, STUC2, RED, RED2, MINT, MINT2, WHITE = 0xF3E7CF, 0xE2CFAC, 0xC43C34, 0x932620, 0xA4DCC6, 0x74B79C, 0xF8F2E6
PINK, FUDGE, VAN, WAF, WAF2, BLUE, OAK, OAK2, STEEL = 0xF2A2B4, 0x5E3622, 0xFBF1DC, 0xD79A52, 0xA0662E, 0x2E6E9E, 0x9A6A40, 0x6A4326, 0xAEB6BC
X2, D, T, FL = 5.0, 9.0, .22, .35
RZ = FL + 3.9; PT = RZ + .5                               # the roof, the parapet's top
DR = (-.8, .8, FL, FL + 2.45)
WIN = [(-X2 + .5, -1.15, FL + .8, FL + 2.6), (1.15, X2 - .5, FL + .8, FL + 2.6)]
WALL = Walls(X2, D, [*WIN, (DR[0], DR[1], FL - .3, DR[3])])
OUTSIDE = Shop('IceCreamOut'); piece, glows = OUTSIDE.piece, OUTSIDE.glows
red, mint, white = wood(RED, RED2, 5, .45), wood(MINT, MINT2, 6, .45), wood(WHITE, 0xE2D8C4, 5, .4)

# ---------------------------------------------------------------- the body
@piece('stucco', 8, 9000, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (WALL.off(x, y) < -.02) & (z < PT - .05))
def _(c):   # trowelled on by hand
    WALL.skin(c, lambda u, z: .018 + .012 * noise(u, z * 0, z, 2.1) + .007 * noise(u, z * 0 + 3, z, 7), lambda u, z: mix(paint(len(u), STUC), STUC2, .55 * ss(noise(u * .6, z * 0, z, 2.6), .0, 1)), .40, lambda x, y: x * 0 + PT, PT)
@piece('base', 8, 6500, (0, 0, 0, 0), vox=.0026, hide=WALL.hidden())
def _(c):   # red tiles round the foot of it, a rolled edge on top
    W_, H_ = .5, .25
    def relief(u, z): a, b = np.abs((u / W_ + .5 * np.floor((z + .25) / H_)) % 1 - .5) * W_, np.abs((z + .25) / H_ % 1 - .5) * H_; return .055 - .022 * (1 - ss(np.minimum(W_ / 2 - a, H_ / 2 - b), .004, .035))
    WALL.skin(c, relief, lambda u, z: mix(paint(len(u), RED), RED2, .6 * hash2(np.floor(u / W_ + .5 * np.floor((z + .25) / H_)), np.floor((z + .25) / H_))), -.25, lambda x, y: x * 0 + .47, .48)
    c.P(lambda x, y, z: np.maximum(np.hypot(WALL.off(x, y) - .03, z - .49) - .045, WALL.cut(x, y, z)), white, WALL.box(.43, .55, .1), .02)
@piece('parapet', 8, 4600, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: (n[:, 2] < -.5) & (WALL.off(x, y) < -T))
def _(c):
    c.P(lambda x, y, z: soft([np.abs(WALL.off(x, y) + .07) - .13, np.abs(z - PT - .05) - .03], .045), white, WALL.box(PT - .04, PT + .14, .16), .02)
    c.P(lambda x, y, z: soft([np.abs(WALL.off(x, y) + .07) - .06, np.abs(z - PT - .13 - .02 * noise(x, y, z * 0, 2.2)) - .02], .06), snowy, WALL.box(PT + .02, PT + .26, .12), .03)
    snowcap(c, -X2 + T, X2 - T, T, D - T, RZ - .02, .16, .05, .04, 1.4)
@piece('steps', 3, 1100, (0, 0, 0, 0))
def _(c): steps(c, 1.36, FL); doormat(c, -.215, FL - .01, .9, 0xB8906A, RED2)

# ---------------------------------------------------------------- the fascia, its letters and the ice cream melting over it
@piece('fascia', 6, 4600, (0, 0, RZ + .05, 0), vox=.0026)
def _(c):
    c.box((0, -.08, -.375), (2 * X2 + .12, .17, .75), red, .05)
    for z in (-.30, .30): c.rod((-X2 - .02, -.17, z), (X2 + .02, -.17, z), .022, WHITE)
@piece('melt', 5, 5200, (0, -.10, RZ + .40, 0), vox=.0026)
def _(c):   # new: vanilla, strawberry and mint running down off the top of the board, a cherry where each begins
    rng = np.random.default_rng(12); xs = np.arange(-X2 + .12, X2, .235)
    for i, x in enumerate(xs):
        q = (VAN, PINK, MINT)[0 if abs(x) < 1.7 else 1 if x < 0 else 2]; far = abs(x) > 3.05; l = (rng.uniform(.18, .56) if far else rng.uniform(.03, .085)); r = rng.uniform(.062, .092)
        c.rod((x, -.075, .02), (x, -.085, -l), r, wood(q, WHITE, 5, .35), r * .86, k=.09); c.ball((x, -.09, -l - .01), r * 1.04, wood(q, WHITE, 5, .35), .04)
    for a, b, q in ((-X2 - .04, -1.7, PINK), (-1.7, 1.7, VAN), (1.7, X2 + .04, MINT)): c.box(((a + b) / 2, .0, -.05), (b - a + .1, .28, .14), wood(q, WHITE, 5, .35), .07, .05, .01)
    for x in (-4.1, -2.7, 2.7, 4.1): c.ball((x, -.07, .13), .085, 0xB81E34, .004); c.line([(x, -.07, .20), (x + .02, -.07, .28), (x + .08, -.07, .33)], .010, 0x4E6B36); c.ball((x - .03, -.135, .165), (.018, .008, .014), 0xF6C9C4, .003)
    for i in range(90): x = rng.uniform(-X2 + .1, X2 - .1); c.rod((x, -.145, .03 + rng.uniform(-.04, .03)), (x + rng.uniform(-.03, .03), -.15, .03 + rng.uniform(-.05, .05)), .011, (0xE04A48, 0xF6C945, 0x4FA3C8, FUDGE)[i % 4], k=.002)
@glows('IceCreamName', 0xC9ECF6, 1.5, 4, 3400, (0, -.185, RZ + .02, 0))
def _(c): c.text('THE SCOOP', (0, 0, 0), .46, 0, .035)

# ---------------------------------------------------------------- windows, door, awning
@piece('window', 3.8, 3600, *[((a + b) / 2, 0, z, 0) for a, b, z, _ in WIN])
def _(c):
    w, h = WIN[0][1] - WIN[0][0], WIN[0][3] - WIN[0][2]; sash(c, w, h, 2, .09, .22, WHITE)
    for g in (-1, 1): c.box((g * (w / 2 + .05), -.03, -.02), (.13, .12, h + .08), mint, .035)
    c.box((0, -.03, h - .01), (w + .23, .12, .15), mint, .035); c.box((0, -.08, -.085), (w + .28, .22, .085), mint, .035); snowcap(c, -w / 2 - .06, w / 2 + .06, -.175, -.03, -.005, .06, .03, .010, 9)
    for k in range(8):   # mint tiles under the glass
        c.box(((k - 3.5) * w / 8, -.02, -.30), (w / 8 - .03, .09, .20), wood(MINT, MINT2, 4 + k % 3, .3 + .08 * (k % 4)), .03)
@piece('awning', 6, 9500, (0, 0, 0, 0), vox=.0025)
def _(c): awning(c, -X2 - .1, X2 + .1, FL + 3.05, FL + 2.55, 1.6, 25, RED, WHITE, .30, .62); icicles(c, -X2 + .1, X2, -1.6, FL + 2.36, .47, .04, .17, .024, 4)
@piece('doorcase', 3, 1300, (0, 0, FL, 0))
def _(c):
    w, h = DR[1] - DR[0], DR[3] - FL
    for g in (-1, 1): c.box((g * (w / 2 + .05), .06, -.01), (.12, .32, h + .04), mint, .035)
    c.box((0, .05, h - .01), (w + .24, .34, .15), mint, .035)
@piece('door', 2.2, 2600, (0, T / 2, FL, 0), vox=.0026)
def _(c):   # shut; build() hangs it on its hinge
    w, h = 1.57, 2.41
    for g in (-1, 1): c.box((g * (w / 2 - .065), 0, .005), (.13, .062, h - .005), red, .022)
    for z, t in ((.005, .30), (h - .14, .14)): c.box((0, 0, z), (w - .02, .060, t), red, .022)
    c.box((0, -.032, .05), (w - .20, .014, .18), wood(STEEL, 0x7E878E, 20), .006); c.box((0, 0, 1.02), (w - .1, .05, .06), red, .02)
    for y in (-1, 1):   # the pull is a little cone
        x = w / 2 - .20; Y = y * .085; c.lathe([(0, .82), (.012, .82), (.052, 1.10), (0, 1.10)], lambda X, Z, z: mix(paint(len(X), WAF), WAF2, .8 * ss(np.abs(np.sin((X * 1.6 + z) * 55)), .75, 1)), (x, Y, 0), .006); c.ball((x, Y, 1.14), .058, PINK, .006); c.ball((x, Y, 1.205), .044, VAN, .008)
        for z in (.94, 1.14): c.rod((x, y * .02, z), (x, Y, z), .013, STEEL)

# ---------------------------------------------------------------- up on the roof
BZ = RZ + 2.3
@piece('board', 4.4, 5200, (0, 1.2, 0, 0), vox=.0027)
def _(c):
    for x in (-1.6, 1.6): c.rod((x, .04, RZ - .02), (x, .04, BZ), .07, wood(STEEL, 0x7E878E, 5)); c.torus((x, .04, RZ + .14), .10, .07, snowy, k=.05); c.rod((x, .04, RZ + 1.2), (x, .75, RZ + .04), .035, wood(STEEL, 0x7E878E, 5))
    c.box((0, .02, BZ - .73), (4.36, .14, 1.46), red, .06); c.box((0, -.04, BZ - .62), (4.10, .12, 1.24), white, .05)
    c.text('SOFT SERVE', (0, -.105, BZ + .22), .43, RED, .02); c.text('SHAKES CONES SUNDAES', (0, -.105, BZ - .34), .185, BLUE, .016)
    c.rod((-1.75, -.10, BZ - .10), (1.75, -.10, BZ - .10), .014, MINT2); snowcap(c, -2.14, 2.14, -.09, .10, BZ + .72, .15, .07, .035, 2.4); icicles(c, -2.0, 2.1, -.03, BZ - .72, .37, .05, .2, .026, 9)
BULBS = [(x, BZ + z) for x in np.linspace(-2.05, 2.05, 12) for z in (-.665, .665)] + [(g * 2.10, BZ + z) for g in (-1, 1) for z in (-.33, 0, .33)]
@glows('IceCreamBulbs', 0xFFD89A, 2.2, 4.4, 1500, (0, 1.2, 0, 0))
def _(c):   # new: bulbs round the sign's edge
    for x, z in BULBS: c.ball((x, -.075, z), .036, 0, .002)
@piece('cone', 3, 5200, (2.95, 1.2, RZ + .1, -8), vox=.0026)
def _(c):   # the giant soft serve, stood in an iron ring
    def waffle(x, y, z): a = np.arctan2(y, x) * 8; return mix(paint(len(x), WAF), WAF2, .85 * np.maximum(ss(np.cos(a + z * 13), .80, .97), ss(np.cos(a - z * 13), .80, .97)))
    def d(x, y, z):
        q = np.hypot(x, y); r = .06 + (z - .15) * .285; a = np.arctan2(y, x) * 8; g = np.maximum(ss(np.cos(a + z * 13), .80, .97), ss(np.cos(a - z * 13), .80, .97))
        return smax((q - r) * .95 - .014 * (1 - g), np.maximum(.15 - z, z - 1.72), .04)
    c.P(d, waffle, (-.56, .56, -.56, .56, .12, 1.74), .01); c.torus((0, 0, 1.70), .50, .055, wood(WAF, WAF2, 9, .6)); vanilla = wood(VAN, 0xEAD8B4, 5, .5)
    n = 150; P = [(R * math.cos(t), R * math.sin(t), z) for i in range(n) for f in (i / (n - 1),) for t in (f * tau * 4.2,) for R in (.36 * (1 - f) ** .85,) for z in (1.84 + .92 * f,)]
    for i in range(0, n - 5, 5): f = i / n; c.rod(P[i], P[i + 5], .185 * (1 - .62 * f), vanilla, .185 * (1 - .62 * (f + 5 / n)), k=.03)
    c.ball((0, 0, 1.95), (.34, .34, .3), vanilla, .03); c.lathe([(0, 2.70), (.10, 2.70), (.035, 2.92), (0, 3.0)], vanilla, r=.02, k=.05); c.ball((.02, -.02, 2.76), (.10, .10, .05), snowy, .05)
    rng = np.random.default_rng(3)
    for i in range(46):
        a, f = rng.uniform(0, tau), rng.uniform(.02, .62); R = .36 * (1 - f) ** .85 + .165 * (1 - .62 * f); p = np.array((R * math.cos(a), R * math.sin(a), 1.84 + .92 * f)); t = rng.uniform(-1, 1, 3) * .045; c.rod(tuple(p - t), tuple(p + t), .017, (0xE04A48, 0xF6C945, 0x4FA3C8, FUDGE, PINK)[i % 5], k=.003)
    c.torus((0, 0, .72), .27, .030, IRON)
    for k in range(3): a = k * tau / 3 + .5; c.rod((.27 * math.cos(a), .27 * math.sin(a), .72), (.46 * math.cos(a), .46 * math.sin(a), -.10), .028, IRON); c.ball((.46 * math.cos(a), .46 * math.sin(a), -.05), (.13, .13, .05), snowy, .03)
@piece('medal', 2.6, 1800, (-X2 - .02, 4.5, 2.55, -90), (X2 + .02, 4.5, 2.55, 90))
def _(c):   # new: a round enamel sign on each side wall, two scoops in a cone
    c.P(lambda x, y, z: soft([np.hypot(x, z) - .66, np.abs(y + .02) - .02], .03), mint, (-.72, .72, -.08, .06, -.72, .72), .004)
    c.torus((0, -.05, 0), .66, .04, red, axis=1); wf = lambda x, y, z: mix(paint(len(x), WAF), WAF2, .8 * ss(np.maximum(np.abs(np.sin((x + z) * 34)), np.abs(np.sin((x - z) * 34))), .86, 1))
    c.slab([(-.20, .02), (.20, .02), (0, -.50)], .10, wf, (0, -.06, 0), .03); c.ball((0, -.07, .13), (.225, .07, .17), PINK, .02); c.ball((0, -.075, .32), (.18, .07, .15), VAN, .02); c.ball((0, -.11, .49), (.05, .045, .05), 0xB81E34, .004); c.line([(0, -.11, .53), (.02, -.11, .57), (.06, -.11, .60)], .009, 0x4E6B36)
    for x, z in ((-.16, .03), (-.05, -.01), (.09, .01)): c.ball((x, -.10, z), (.05, .035, .06), PINK, .02)
    c.box((0, -.05, .66), (.60, .12, .05), snowy, .025, .02)

# ---------------------------------------------------------------- on the patio
@piece('picnic', 2.6, 3000, (-3.0, -2.9, 0, 0), (3.0, -2.9, 0, 180), block=True)
def _(c):
    w, r = grain(WHITE, 0xCDBFA2, 0, 40, .5), grain(RED, RED2, 0, 40, .6)
    for k in range(5): c.box((0, (k - 2) * .165, .715), (1.84, .15, .055), r, .02, .003, .004)
    for g in (-1, 1):
        for k in (0, 1): c.box((0, g * (.56 + k * .135), .42), (1.84, .122, .05), w, .018, .003, .004)
        c.box((g * .7, 0, .65), (.07, .80, .07), w, .018); c.box((g * .7, 0, .35), (.07, 1.36, .07), w, .018)
        for s in (-1, 1): c.rod((g * .7, s * .22, .68), (g * .7, s * .56, .02), .040, w)
    for x, y, a, b in ((-.45, .05, .42, .30), (.35, -.06, .48, .27), (.02, .16, .4, .2)): c.ball((x, y, .775), (a, b, .055), snowy, .05)
    for g, x in ((-1, -.4), (-1, .5), (1, .1), (1, -.6)): c.ball((x, g * .63, .47), (.32, .12, .035), snowy, .03)
@piece('chalk', 1.7, 1700, (1.72, -.98, 0, 8), block=True)
def _(c):
    def art(c):   # a slice of pie, steaming, a scoop on it
        c.slab([(-.12, 0), (.12, 0), (.12, .055), (-.12, .055)], .012, 0xE0A860, (0, -.012, .235), .008); c.ball((.02, -.016, .325), (.05, .012, .04), VAN, .004)
        for x in (-.09, .10): c.line([(x, -.013, .32), (x + .014, -.013, .345), (x - .010, -.013, .375)], .006, CREAM)
    chalkboard(c, [('COLD DAY?', .765, .060, WHITE), ('WARM PIE', .655, .054, 0xF2A7B8), ('A LA MODE 4', .545, .046, 0x9ED8A8)], art)
@piece('bin', 1.7, 1700, (-1.75, -.62, 0, 0), block=True)
def _(c):
    c.cyl((0, 0, 0), .21, .1, IRON, .02); c.cyl((0, 0, .06), .235, .80, wood(STEEL, 0x7E878E, 9), .03)
    for k in range(14): a = k * tau / 14; c.rod((.25 * math.cos(a), .25 * math.sin(a), .13), (.25 * math.cos(a), .25 * math.sin(a), .82), .033, red)
    for z in (.19, .76): c.torus((0, 0, z), .272, .018, IRON)
    c.lathe([(0, .86), (.29, .86), (.29, .90), (.24, .99), (.12, 1.06), (0, 1.08)], wood(IRON, 0x5A5450, 9), r=.012); c.box((0, -.235, .885), (.22, .10, .11), 0x15120F, .02); c.ball((0, 0, 1.075), (.20, .20, .05), snowy, .04)
@piece('penguin', 1.9, 2600, (2.65, -.42, 0, -10), block=True)
def _(c):   # new: a clay penguin with a double scoop, watching the door
    K, W_ = wood(0x34424E, 0x1F2A33, 9, .5), wood(WHITE, 0xDCD6CC, 9, .4); c.cyl((0, 0, 0), .30, .06, snowy, .028)
    c.ball((0, 0, .40), (.255, .225, .36), K); c.ball((0, -.055, .37), (.205, .19, .305), W_, .012); c.ball((0, 0, .84), (.195, .185, .185), K, .02)
    for g in (-1, 1): c.ball((g * .075, -.09, .85), (.095, .105, .105), W_, .012); c.ball((g * .075, -.187, .875), (.021, .014, .027), 0x17120E); c.ball((g * .083, -.199, .885), .007, 0xFFFFFF); c.ball((g * .125, -.165, .815), (.030, .015, .020), 0xF0A89C, .005); c.ball((g * .10, -.14, .085), (.095, .13, .035), 0xE8963C, .006)
    c.ball((0, -.215, .825), (.042, .055, .026), 0xE8963C); c.rod((-.24, .0, .55), (-.33, -.06, .28), .062, K, .040, .02); c.rod((.23, -.02, .56), (.27, -.21, .50), .062, K, .042, .02)
    s = stripes(RED, WHITE, .07); c.torus((0, 0, .665), .165, .050, s, flat=.9); c.rod((-.10, -.165, .64), (-.14, -.235, .40), .050, stripes(RED, WHITE, .07, 2), .056, .01)
    X, Y = .27, -.265; c.lathe([(0, .40), (.010, .40), (.062, .61), (0, .61)], lambda x, y, z: mix(paint(len(x), WAF), WAF2, .8 * ss(np.abs(np.sin((x * 1.6 + z) * 60)), .75, 1)), (X, Y, 0), .006); c.ball((X, Y, .65), .070, PINK, .006); c.ball((X, Y, .745), .058, MINT, .006); c.ball((X, Y, .81), .020, 0xB81E34)
    c.ball((0, .01, 1.005), (.13, .12, .035), snowy, .03)
@piece('milk', 1.8, 2500, (4.45, -.40, 0, 5), block=True)
def _(c):   # new: this morning's milk: a churn and a crate of bottles
    z = wood(0xBFC6C9, 0x848D93, 12, .5); c.lathe([(0, 0), (.15, 0), (.16, .03), (.16, .42), (.095, .53), (.095, .60), (.125, .63), (.125, .66), (0, .68)], z, (-.24, .06, 0), .012)
    for h in (.10, .36): c.torus((-.24, .06, h), .163, .012, z)
    for g in (-1, 1): c.torus((-.24 + g * .115, .06, .52), .045, .012, z, axis=1)
    c.ball((-.24, .06, .69), (.11, .11, .03), snowy, .02); b = grain(MINT, MINT2, 0, 60, .6)
    for y in (-.16, .16): [c.box((.17, y - .02, .02 + k * .105), (.42, .026, .09), b, .01) for k in range(2)]
    for x in (-.20, .20): [c.box((.17 + x, -.02, .02 + k * .105), (.026, .32, .09), b, .01) for k in range(2)]
    c.box((.17, -.02, .01), (.40, .30, .03), b, .006)
    for i in range(3):
        for j in range(2): p = (.17 + (i - 1) * .128, -.09 + j * .145, .035); c.lathe([(0, 0), (.050, 0), (.050, .20), (.026, .28), (.030, .31), (0, .31)], 0xFBF7EE, p, .007); c.cyl((p[0], p[1], .345), .034, .022, (RED, BLUE, MINT2)[i], .006)
@piece('tree', 1.9, 2700, (-4.55, -.42, 0, 0), block=True)
def _(c):   # new: a little spruce in a mint tub, hung with lollipops
    pot(c, MINT, MINT2, .16, .34); rng = np.random.default_rng(5); c.lathe([(0, .32), (.26, .36), (0, 1.16)], GREEN2, r=.01)
    for i in range(230): f = rng.uniform(0, 1) ** 1.3; a = rng.uniform(0, tau); r = .27 * (1 - f) + .015; z = .38 + .80 * f; c.rod((r * .7 * math.cos(a), r * .7 * math.sin(a), z + .02), ((r + .06) * math.cos(a), (r + .06) * math.sin(a), z - .035), .022, (GREEN, GREEN2, GREEN3)[i % 3], .008, k=.006)
    for i, (a, z) in enumerate(((-2.0, .52), (-1.2, .60), (-1.65, .78), (-.75, .47), (-2.5, .70), (-1.35, .98), (-.6, .80), (-2.1, .93))): r = .27 * (1 - (z - .38) / .8) + .085; p = (r * math.cos(a), r * math.sin(a), z); c.ball(p, .038, (RED, PINK, 0xF6C945, WHITE)[i % 4], .003)
    for a, z in ((-1.0, .72), (-2.2, .46), (.6, .6), (2.2, .8), (3.0, .55)): r = .27 * (1 - (z - .38) / .8) + .02; c.ball((r * math.cos(a), r * math.sin(a), z), (.09, .09, .03), snowy, .03)
    c.ball((0, 0, 1.19), (.05, .05, .045), snowy, .02)

DRIFTS = drifts_at(X2, D)
@piece('drift', 3, 260, *DRIFTS)
def _(c): drift(c)
def solids(): return drift_solids('IceCreamDrifts-colonly', DRIFTS)
VIEWS = {'front': ((.3, -10.5, 3.0), (0, 0, 3.4)), 'left': ((-8.5, -6.5, 3.4), (-.5, 1, 2.8)), 'right': ((8.5, -6.5, 3.0), (.5, 1, 2.8)), 'door': ((.1, -3.3, 1.7), (.1, 0, 1.6)),
    'walk': ((3.0, -2.6, 1.4), (3.2, -.2, .7)), 'walk2': ((-2.6, -2.4, 1.4), (-3.2, -.2, .7)), 'name': ((-2.6, -3.6, 5.0), (-1.8, 0, 4.2)), 'top': ((1.6, -4.4, 6.6), (1.2, 1.2, 6.4)), 'back': ((9, 16, 7), (0, 4, 2.5))}
if __name__ == '__main__':
    OUTSIDE.build('clay_icecream', solids=solids, door=((DR[0] + .01, T / 2, FL), (DR[0] + .14, T / 2 - .008, FL + .28), (DR[1] - .14, T / 2 + .008, FL + 2.29), (DR[0] + .02, T / 2 - .04, FL), (DR[1] - .02, T / 2 + .04, FL + 2.41)), views=VIEWS)
