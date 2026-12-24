"""
What the clay store fronts have in common: walls of boards, brick or stone cut round their openings, awnings, sash windows,
chimneys, roof snow, icicles, drifts, a chalk board. Used by build_bakery.py, build_icecream.py, build_hardware.py,
build_records.py, build_post.py and build_gas.py; a whole shop is put together by clay_shop.py.
Metres, Blender's axes, the shop's own space: the front wall at y 0 facing -Y, z 0 the ground.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_shop import *

CREAM, IRON, BRASS, SNOW, SNOW2, ICE = 0xF2EAD8, 0x34302E, 0xC99A48, 0xEEF2F8, 0xD5DFEC, 0xCFE2EE
STONES, MORTAR = (0x8E8880, 0x7C7873, 0xA0988C, 0x857A6E), 0x5E5A56
GREEN, GREEN2, GREEN3, SOIL, BERRY = 0x3F6B4A, 0x2C4E36, 0x55825A, 0x5A3822, 0xC2362C
def wood(a, b, f=6, t=.35): return of(shade(a, b, f, t), 'wood', None)   # anything painted or turned: clay_kit.dress() gives bare wood its grain, along its length, and paint a trace of it
def rows(f, z0, bh, up=False): return lambda u, z: (lambda r: woody(f(u, z), z if up else u + 3.1 * r, (u if up else z) + .83 * r, r * .37))(np.floor(((u if up else z) - z0) / bh))   # boards bh wide from z0, colours f(run, z), each with its own grain
def pick(cols, h):
    out = np.empty((len(h), 3)); i = (h * len(cols)).astype(int) % len(cols)
    for k, q in enumerate(cols): out[i == k] = rgb(q)
    return out
def hash2(a, b): return np.abs(np.sin(a * 12.9898 + b * 78.233) * 43758.5453) % 1
def snowy(x, y, z): return mix(paint(len(x), SNOW), SNOW2, .35 * ss(noise(x, y, z, 7), 0, 1))
def soft(q, r): return np.sqrt(sum(np.maximum(t, 0) ** 2 for t in q)) + np.minimum(np.maximum.reduce(q), 0) - r


# ---------------------------------------------------------------- walls
class Walls:
    """The outside of a box: x -X2..X2, y 0..D. front: openings (x0, x1, z0, z1); sides: (which side -1 or 1, y0, y1, z0, z1)."""
    def __init__(s, X2, D, front=(), sides=()): s.X2, s.D, s.front, s.sides = X2, D, front, sides
    def off(s, x, y): return np.maximum(np.abs(x) - s.X2, np.maximum(-y, y - s.D))                         # how far outside the walls' line
    def run(s, x, y): return np.where(np.abs(x) - s.X2 > np.maximum(-y, y - s.D), y, x)                     # metres along whichever wall this is
    def cut(s, x, y, z):   # + inside an opening
        h = np.full(np.shape(x), -9.0)
        for a, b, z0, z1 in s.front: h = np.maximum(h, np.minimum(np.minimum(np.minimum(x - a, b - x), np.minimum(z - z0, z1 - z)), .3 - y))
        for g, a, b, z0, z1 in s.sides: h = np.maximum(h, np.minimum(np.minimum(np.minimum(y - a, b - y), np.minimum(z - z0, z1 - z)), g * x - s.X2 + .3))
        return h
    def box(s, z0, z1, m=.08): return (-s.X2 - m, s.X2 + m, -m, s.D + m, z0, z1)
    def hidden(s, top=99): return lambda x, y, z, n: (s.off(x, y) < -.02) & (z < top)                       # Shop.piece's hide: the inside of the skin
    def skin(s, c, relief, col, z0, top, zmax, k=.004):
        """A skin on the walls from z0 to top(x, y): relief(run, z) metres out, colour col(run, z)."""
        c.P(lambda x, y, z: np.maximum(smax(np.maximum(s.off(x, y) - relief(s.run(x, y), z), -s.off(x, y) - .05), np.maximum(z0 - z, z - top(x, y)), .01), s.cut(x, y, z)),
            lambda x, y, z: col(s.run(x, y), z), s.box(z0 - .01, zmax), k)
    def boards(s, c, a, b, warm, z0, top, zmax, bh=.2, seam=3.1):   # fat clapboards, each its own shade
        def relief(u, z):
            r = (z - z0) / bh; t = r % 1; j = np.abs((u / seam + .37 * np.floor(r) + .5) % 1 - .5) * seam
            return .044 - .030 * t - .02 * ss(t, .9, 1) - .02 * (1 - ss(t, 0, .1)) - .008 * (1 - ss(j, .004, .02))
        def col(u, z):
            r = np.floor((z - z0) / bh); q = mix(paint(len(u), a), b, .5 * hash2(r, np.floor(u / seam + .37 * r)))
            return mix(q, warm, .25 * ss(noise(u * .25, z * 0, z * 3, 9), .1, .9))
        s.skin(c, relief, rows(col, z0, bh), z0, top, zmax)
    def footing(s, c, z1, z0=-.25, cols=STONES, mortar=MORTAR):   # round fieldstones in mortar
        def cell(x, y, z): r = np.floor((z - z0) / .2); u = s.run(x, y) / .40 + .47 * r + .16 * np.sin(s.run(x, y) * 3.1 + r * 2); return u, r, hash2(np.floor(u), r + 3)
        def d(x, y, z):
            u, r, h = cell(x, y, z); q = [np.abs(u % 1 - .5) * .40 - (.115 - .045 * h), np.abs(s.off(x, y) - .005) - (.015 + .025 * h), np.abs((z - z0 + .018 * np.sin(s.run(x, y) * 4.3)) % .2 - .1) - (.030 + .008 * h)]
            return np.maximum(smax(soft(q, .058), np.maximum(z0 - z, z - z1), .01), s.cut(x, y, z))
        def col(x, y, z): u, r, h = cell(x, y, z); return mix(pick(cols, h), 0x6A655F, .35 * ss(noise(x, y, z, 14), 0, 1))
        c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(s.off(x, y) + .01) - .03, z - z1 + .015), s.cut(x, y, z)), mortar, s.box(z0, z1, .1), .004)
        c.P(d, of(col, 'stone'), s.box(z0 - .01, z1 + .01, .1), .008)
def bricks(c, at, size, cols, mortar, bw=.22, bh=.085):   # a brick block (a chimney): `at` the middle of its bottom
    X, Y, Z = at; hx, hy = size[0] / 2, size[1] / 2
    off = lambda x, y: np.maximum(np.abs(x - X) - hx, np.abs(y - Y) - hy)
    def cell(x, y, z): r = np.floor((z - Z) / bh); u = np.where(np.abs(x - X) - hx > np.abs(y - Y) - hy, y - Y, x - X) / bw + .5 * (r % 2); return u, r, hash2(np.floor(u), r + 7)
    def d(x, y, z): u, r, h = cell(x, y, z); return np.maximum(soft([np.abs(u % 1 - .5) * bw - bw / 2 + .024, np.abs(off(x, y)) - .006 - .010 * h, np.abs((z - Z) / bh - r - .5) * bh - bh / 2 + .021], .015), np.maximum(Z - z, z - Z - size[2]))
    c.box(at, (size[0] - .01, size[1] - .01, size[2]), mortar, .02)
    c.P(d, of(lambda x, y, z: (lambda q: mix(pick(cols, q[2]), cols[1], .3 * ss(noise(x, y, z, 30), 0, 1)))(cell(x, y, z)), 'stone'), (X - hx - .04, X + hx + .04, Y - hy - .04, Y + hy + .04, Z, Z + size[2]), .004)


# ---------------------------------------------------------------- snow and ice
def snowcap(c, x0, x1, y0, y1, z, th=.15, r=.07, lump=.03, f=2.6):   # a rounded, lumpy layer lying on z
    c.P(lambda x, y, zz: rbox(x, y, zz, ((x0 + x1) / 2, (y0 + y1) / 2, z + th / 2 - .02), ((x1 - x0) / 2, (y1 - y0) / 2, th / 2 + .02), min(r, th / 2)) - lump * noise(x, y, zz * 0, f), snowy, (x0 - .06, x1 + .06, y0 - .06, y1 + .06, z - .05, z + th + lump), .02)
def icicles(c, x0, x1, y, z, step=.31, lo=.10, hi=.30, r=.036, seed=5):
    for x, l in zip(np.arange(x0, x1, step), np.random.default_rng(seed).uniform(lo, hi, 80)): c.rod((x, y, z), (x + .01, y, z - .05 - l), r, ICE, .011, k=.03)
def drift(c): c.P(lambda x, y, z: ell(x, y, z, (0, .05, -.02), (.80, .40, .20)) - .03 * noise(x, y, z * 0, 6), snowy, (-.9, .9, -.45, .5, -.08, .24), .03)
def drifts_at(X2, D): return [(g * (X2 + .3), D * t, 0, 90 * g) for g in (-1, 1) for t in (.3, .75)] + [(2 * X2 * t, D + .3, 0, 180) for t in (-.25, .25)]
def drift_solids(name, P): return boxes(name, [(x, y, -.05, *((.62, 1.4) if a % 180 else (1.4, .62)), .19) for x, y, _, a in P])   # they steer the townsfolk's paths


# ---------------------------------------------------------------- woodwork
def moulding(c, w, h, s, t=.09):   # a raised panel's frame, its middle on the origin
    for g in (-1, 1): c.box((g * w / 2, -.03, -h / 2 - t / 2), (t, .10, h + t), s, .03); c.box((0, -.03, g * h / 2 - t / 2), (w + t, .10, t), s, .03)
def sash(c, w, h, panes, y=.065, t=.19, col=CREAM):   # a window's own frame, seen from both sides; its bottom middle on the origin
    for g in (-1, 1): c.box((g * (w / 2 - .04), y, 0), (.10, t, h), col, .025)
    c.box((0, y, 0), (w, t, .09), col, .025); c.box((0, y, h - .08), (w, t, .09), col, .025)
    for k in range(1, panes): c.box((w * (k / panes - .5), y + .005, .02), (.065, t - .05, h - .04), col, .025)
def casing(c, w, h, s, sill=True):   # the boards round a window; a sill with snow on it
    for g in (-1, 1): c.box((g * (w / 2 + .05), -.03, -.02), (.12, .11, h + .08), s, .03)
    c.box((0, -.035, h - .01), (w + .22, .13, .17), s, .035); c.box((0, -.055, h + .14), (w + .28, .18, .05), s, .022)
    if sill: c.box((0, -.08, -.085), (w + .26, .22, .075), s, .03); snowcap(c, -w / 2 - .06, w / 2 + .06, -.175, -.025, -.015, .06, .03, .010, 9)
def awning(c, x0, x1, zw, ze, out, n, a, b, drop=.22, snow=.6):
    """Striped cloth from the wall at zw down to ze, `out` metres out, each stripe a soft roll with its own scallop; snow lies on its upper part."""
    w = (x1 - x0) / n; s = (zw - ze) / out; k = 1 / math.hypot(1, s); u = lambda x: ((x - x0) / w % 1) * 2 - 1
    ends = lambda x: np.maximum(x0 - x, x - x1); col = lambda x, y, z: mix(paint(len(x), a), b, np.floor((x - x0) / w) % 2)
    c.P(lambda x, y, z: smax(np.maximum(np.abs(z - zw - s * y) * k - .022 - .016 * (1 - u(x) ** 2), ends(x)), np.maximum(y, -out - y), .02), col, (x0, x1, -out, .01, ze - .06, zw + .06), .004)
    c.P(lambda x, y, z: smax(np.maximum(np.abs(y + out) - .018 - .014 * (1 - u(x) ** 2), ends(x)), np.maximum(z - ze - .02, ze - drop * (.55 + .45 * np.sqrt(np.maximum(1 - u(x) ** 2, 0))) - z), .015), col, (x0, x1, -out - .04, -out + .04, ze - drop - .01, ze + .03), .006)
    for g in (x0 + .03, x1 - .03): c.rod((g, -.01, ze - .12), (g, -out + .02, ze - .06), .014, IRON)
    if snow: c.P(lambda x, y, z: smax(np.abs(z - zw - s * y - .055) * k - .045 - .015 * noise(x, y, z * 0, 5), np.maximum(ends(x) + .05, np.maximum(y, -out * (snow + .10 * np.sin(x * 2.3) + .06 * np.sin(x * 6.1 + 1)) - y)), .05), snowy, (x0, x1, -out, .01, ze - .02, zw + .13), .015)
def steps(c, w, FL, t=.44):   # two broad stone steps up to a door, trodden snow at their ends, the threshold
    s = stony(STONES[0], STONES[1], 9, .6); c.box((0, -.20, -.15), (w + .62, t, FL + .15), s, .045, .01, .006); c.box((0, -.55, -.15), (w + .92, .34, FL / 2 + .15), s, .045, .01, .006)
    c.box((0, .06, FL - .06), (w + .10, .24, .065), stony(STONES[2], STONES[0]), .02); q = w / 2 + .30
    for x, y, z, r in ((-q, -.60, FL / 2, .17), (q + .03, -.57, FL / 2, .19), (q - .1, -.28, FL, .13), (.08 - q, -.27, FL, .12)): c.ball((x, y, z - .01), (r, r * .8, .05), snowy, .03)
def doormat(c, y, z, w=.72, a=0xA57C48, b=0x7E3C1E): c.box((0, y, z), (w, .32, .026), lambda X, Y, Z: mix(paint(len(X), a), b, 1 - ss(np.abs(np.maximum(np.abs(X) - w / 2 + .06, np.abs(Y - y) - .10)), .012, .02)), .012)


# ---------------------------------------------------------------- things that stand about
def sprigs(c, at, r, n, seed, cols=(GREEN, GREEN2, GREEN3), long=(.055, .105)):   # a clipped ball of green
    rng = np.random.default_rng(seed); X = np.array(at); c.ball(at, r * 1.15, cols[1])
    for i in range(n): u, a = rng.uniform(-1, 1), rng.uniform(0, tau); q = math.sqrt(1 - u * u); d = np.array((q * math.cos(a), q * math.sin(a), u)); c.rod(tuple(X + d * r), tuple(X + d * (r + rng.uniform(*long))), .022, cols[i % 3], .009, k=.006)
def pot(c, col, col2, r=.145, h=.38): c.lathe([(0, 0), (r, 0), (r * 1.31, h * .79), (r * 1.48, h * .79), (r * 1.48, h), (r * 1.24, h), (r * 1.17, h * .84), (0, h * .84)], wood(col, col2, 12, .5), r=.010); c.ball((0, 0, h * .87), (r * 1.17, r * 1.17, .04), SOIL)
def chalkboard(c, lines, art=None, frame=(0x8A5C38, 0x5E3A20)):
    """A folding board. lines: (words, height up the board, letter size, colour); art(c): more on its face, which is y -0.012."""
    w = grain(*frame, 2, 40, .5)
    for g in (-1, 1):
        with c.at((0, g * .20, 0), ax=g * 12.5):
            for x in (-.27, .27): c.box((x, 0, 0), (.055, .045, .88), w, .014)
            c.box((0, 0, .10), (.56, .045, .055), w, .014); c.box((0, 0, .82), (.60, .05, .065), w, .018); c.box((0, 0, .13), (.52, .022, .72), 0x34393A, .006)
    with c.at((0, -.20, 0), ax=-12.5):
        for t, z, s, q in lines: c.text(t, (0, -.012, z), s, q, .007)
        if art: art(c)
    c.ball((0, 0, .885), (.29, .055, .03), snowy, .015)
def gooseneck(c, col, col2=CREAM):   # an iron arm off the wall with an enamel shade; its bulb hangs at (0, -.44, -.035)
    c.box((0, -.11, -.07), (.09, .07, .15), IRON, .025); c.line([(0, -.12, .0), (0, -.24, .11), (0, -.38, .13), (0, -.44, .07)], .018, IRON, n=6)
    c.lathe([(0, .09), (.04, .09), (.06, .05), (.17, -.05), (.175, -.07), (.15, -.06), (.05, .02), (0, .02)], col, (0, -.44, 0), .010); c.torus((0, -.44, -.065), .172, .012, col2)
def leaf_wreath(c, r=.17, seed=3, bow=0xB0302A):   # hangs on a door; its middle on the origin, facing -Y
    rng = np.random.default_rng(seed); c.torus((0, 0, 0), r, .032, GREEN2, axis=1)
    for i in range(110): a = i * tau / 110; e = a + rng.uniform(.5, 1.3) * (1 if i % 2 else -1); p = (r * math.cos(a), -.012, r * math.sin(a)); q = rng.uniform(.045, .075); c.rod(p, (p[0] + q * math.cos(e), -.012 - rng.uniform(0, .04), p[2] + q * math.sin(e)), .013, (GREEN, GREEN2, GREEN3)[i % 3], .005, k=.003)
    for i in range(9): a = i * tau / 9 + .3; c.ball((r * math.cos(a), -.045, r * math.sin(a)), .015, BERRY)
    for g in (-1, 1): c.ball((g * .042, -.055, -r + .005), (.045, .018, .028), bow, .006); c.rod((g * .01, -.05, -r - .01), (g * .045, -.05, -r - .11), .014, bow, .018)
    c.ball((0, -.066, -r + .005), .018, bow)
def shrub(c, at, r, seed):   # a snowy evergreen bush
    x, y, z = at; sprigs(c, at, r, int(150 * r / .15), seed, long=(.035, .075)); c.ball((x, y, z + r * 1.02), (r * .9, r * .8, r * .34), snowy, .03)
def boxbush(c):   # a clipped bush on z 0: leafy lumps, snow on its crown
    leaf = lambda x, y, z: .022 * np.maximum(noise(x, y, z, 15), -.4) + .016 * noise(x, y, z, 34)
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, .29), (.29, .28, .30)) - leaf(x, y, z), lambda x, y, z: mix(mix(paint(len(x), GREEN), GREEN2, ss(-noise(x, y, z, 15), -.1, .5)), GREEN3, .7 * ss(noise(x, y, z, 34), .1, .7)), (-.36, .36, -.36, .36, -.05, .66), .01)
    c.P(lambda x, y, z: ell(x, y, z, (.01, 0, .545), (.225, .215, .075)) - .02 * noise(x, y, z * 0, 9), snowy, (-.3, .3, -.3, .3, .42, .68), .03)
def lantern(c, at=(0, 0, 0)):   # an iron porch lamp on a wall; its flame is lantern_flame
    with c.at(at):
        c.box((0, -.02, -.10), (.11, .04, .26), IRON, .015); c.line([(0, -.03, .10), (0, -.12, .16), (0, -.15, .10)], .012, IRON); c.lathe([(0, .02), (.10, .02), (.03, .09), (0, .10)], IRON, (0, -.15, 0), .008); c.box((0, -.15, -.20), (.13, .13, .03), IRON, .01)
        for x in (-.055, .055): [c.rod((x, -.15 + y, -.19), (x, -.15 + y, .02), .008, IRON) for y in (-.055, .055)]
def lantern_flame(c, at=(0, 0, 0)): c.box((at[0], at[1] - .15, at[2] - .17), (.085, .085, .17), 0, .02)
def rope(c, pts, r, col=0xC9A66A): c.line(pts, r, lambda x, y, z: mix(paint(len(x), col), 0x8A6A3A, .6 * ss(np.sin((x + y + z) * 160), .1, .9)), k=.004)
def bench(c, w, a, b):   # planks on two turned legs, its back to the wall
    q = grain(a, b, 0, 50, .5)
    for k in range(3): c.box((0, -.15 + k * .14, .41), (w, .125, .045), q, .015, .003, .003)
    for z in (.60, .75): c.box((0, .19, z), (w, .04, .11), q, .015)
    for g in (-1, 1): x = g * (w / 2 - .14); c.box((x, 0, 0), (.06, .36, .42), q, .018); c.box((x, .20, .30), (.06, .05, .56), q, .015)


# ---------------------------------------------------------------- the two gabled shops on the square (hardware, records): build_town.py's build_shop
CW, CD, CH_, CRISE, COV, CT = 3.0, 5.0, 3.2, 1.3, .35, .2      # half width, depth, wall height, the gable's rise, the eaves' overhang, wall thickness
CWIN, CDOOR = [(-2.6, -1.2, .8, 2.2), (1.2, 2.6, .8, 2.2)], (-.6, .6, 0, 2.3)
CSL = math.atan2(CRISE, CW); CHALF = CW + COV; CSPAN = CHALF / math.cos(CSL); CMID = CH_ + CRISE - math.tan(CSL) * CHALF / 2
CLEAF = ((-.6, CT / 2, 0), (-.37, CT / 2 - .008, 1.10), (.37, CT / 2 + .008, 2.04), (-.58, CT / 2 - .04, .1), (.58, CT / 2 + .04, 2.28))
def cottage(shop, name, siding, trim, awn, doorc, title, emblem, chimney_cols=STONES):
    """The parts both share: siding (a, b, warm), footing, shingled roof under snow, chimney, trim, sash windows with boxes of greenery, door,
    lantern, and the carved sign: title, emblem(c) round the origin on the board's left end."""
    piece, glows = shop.piece, shop.glows; wall = Walls(CW, CD, [*CWIN, (-.65, .65, -.3, 2.33)]); tr, dr = wood(trim, mixhex(trim, .82), 6, .4), grain(doorc, mixhex(doorc, .68), 2, 26, .5)
    gable = lambda x, y: np.where((y < .1) | (y > CD - .1), CH_ + CRISE * (1 - np.abs(x) / CW) - .02, CH_)
    @piece('siding', 6, 12500, (0, 0, 0, 0), vox=.0026, hide=wall.hidden(CH_ - .1))
    def _(c): wall.boards(c, *siding, .28, gable, CH_ + CRISE); [c.slab([(-CW, CH_ - .05), (CW, CH_ - .05), (0, CH_ + CRISE - .03)], .10, siding[1], (0, y, 0), .01) for y in (.07, CD - .07)]
    @piece('footing', 5, 5200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: wall.off(x, y) < -.015)
    def _(c): wall.footing(c, .30)
    @piece('roof', 6, 8200, (0, 0, 0, 0), vox=.0027, hide=lambda x, y, z, n: (n[:, 2] < -.3) & (wall.off(x, y) < -.05))
    def _(c):
        for g in (-1, 1):
            nx, nz = g * math.sin(CSL), math.cos(CSL); L, Y = CSPAN, CD / 2 + COV; row = .27
            with c.at((g * CHALF / 2 + nx * .07, CD / 2, CMID + nz * .07), ay=g * math.degrees(CSL)):
                down = lambda x, g=g: g * x + L / 2   # metres down from the ridge
                def d(x, y, z, down=down):
                    s = down(x) / row; q = np.abs((y / .30 + .5 * np.floor(s)) % 1 - .5) * .30; return soft([np.abs(x) - L / 2, np.abs(y) - Y, np.abs(z) - .045 - .030 * (s % 1) + .018 * (1 - ss(.15 - q, .003, .02))], .02)
                def col(x, y, z, down=down): s = np.floor(down(x) / row); return pick((0x54423C, 0x463632, 0x62504A, 0x4C3C3A), hash2(s, np.floor(y / .30 + .5 * s)))
                c.P(d, col, (-L / 2 - .02, L / 2 + .02, -Y - .02, Y + .02, -.08, .11), .004)
                c.P(lambda x, y, z, down=down: smax(np.abs(z - .115) - .055 - .025 * noise(x, y, z * 0, 2.2), np.maximum(np.abs(y) - Y - .03 - .02 * np.sin(x * 5), down(x) - L + .42 + .16 * np.sin(y * 2.1) + .09 * np.sin(y * 4.7 + 1)), .07), snowy, (-L / 2 - .02, L / 2 + .02, -Y - .1, Y + .1, .02, .24), .02)
            icicles_y(c, g * (CHALF - .02), -COV + .1, CD + COV, CMID * 2 - CH_ - CRISE + .02, .33, 3 + g)
        c.rod((0, .11 - COV, CH_ + CRISE + .23), (0, CD + COV - .11, CH_ + CRISE + .23), .11, snowy, k=.12)
    @piece('chimney', 2.6, 1500, (1.5, CD * .65, CH_ + CRISE - math.tan(CSL) * 1.85, 0))
    def _(c): h = math.tan(CSL) * 1.85 + .75; bricks(c, (0, 0, 0), (.60, .60, h), chimney_cols, MORTAR, .27, .13); c.box((0, 0, h - .02), (.74, .74, .11), STONES[1], .03); snowcap(c, -.34, .34, -.34, .34, h + .08, .13, .06, .015, 8); c.torus((0, 0, .85), .34, .07, snowy, k=.05)
    @piece('trim', 5, 5200, (0, 0, 0, 0), vox=.0026)
    def _(c):
        for y in (-COV - .02, CD + COV + .02):   # barge boards up the rakes
            for g in (-1, 1):
                with c.at((g * CHALF / 2, y, CMID + .05), ay=g * math.degrees(CSL)): c.box((0, 0, -.11), (CSPAN + .08, .07, .22), tr, .025)
            c.box((0, y, CH_ + CRISE - .16), (.16, .09, .34), tr, .03)
        for g in (-1, 1):
            for y in (.0, CD): c.box((g * (CW - .02), y, .02), (.17, .17, CH_ - .06), tr, .03)
            c.box((g * CW, CD / 2, CH_ - .16), (.12, CD, .14), tr, .03)
            with c.at((g * (CW - .22), -.17, CH_ - .30), ay=-g * 40): c.box((0, 0, -.26), (.09, .09, .56), tr, .025)
        c.box((0, -.05, CH_ - .10), (2 * CW + .1, .13, .13), tr, .03); c.box((0, CD + .03, CH_ - .10), (2 * CW, .12, .13), tr, .03)
    @piece('window', 2.6, 3000, *[((a + b) / 2, 0, z, 0) for a, b, z, _ in CWIN])
    def _(c): w, h = 1.4, 1.4; sash(c, w, h, 2, .10, .24, trim); c.box((0, .105, h * .5 - .03), (w, .16, .06), trim, .02); casing(c, w, h, tr)
    @piece('greens', 2, 2600, *[((a + b) / 2, -.33, .35, 0) for a, b, _, _ in CWIN])
    def _(c):   # a window box
        q = wood(awn, mixhex(awn, .7), 8, .5); c.box((0, 0, 0), (1.48, .34, .26), q, .03); c.box((0, 0, .235), (1.54, .40, .05), q, .02)
        for x in (-.5, 0, .5): c.box((x, -.165, .06), (.34, .03, .12), wood(trim, mixhex(trim, .8)), .015)
        rng = np.random.default_rng(9)
        for i in range(120): x = rng.uniform(-.68, .68); y = rng.uniform(-.14, .14); c.rod((x, y, .24), (x + rng.uniform(-.07, .07), y * 1.25, .33 + rng.uniform(0, .10)), .022, (GREEN, GREEN2, GREEN3)[i % 3], .008, k=.006)
        for i in range(12): c.ball((-.62 + .113 * i, -.15 - .02 * (i % 2), .30 + .03 * (i % 3)), .019, BERRY)
        for x in (-.45, .05, .5): c.ball((x, .02, .385), (.19, .12, .040), snowy, .03)
    @piece('doorcase', 2.6, 1200, (0, 0, 0, 0))
    def _(c):
        for g in (-1, 1): c.box((g * .66, .03, 0), (.12, .28, 2.33), tr, .03)
        c.box((0, .03, 2.28), (1.46, .30, .15), tr, .035); c.box((0, -.02, 2.42), (1.56, .24, .05), tr, .02); c.box((0, .08, .045), (1.2, .26, .05), stony(STONES[2], STONES[0]), .015)
    @piece('door', 2.2, 3000, (0, CT / 2, .1, 0), vox=.0026)
    def _(c):   # shut; build() hangs it on its hinge
        w, h = 1.16, 2.17
        for g in (-1, 1): c.box((g * (w / 2 - .105), 0, .005), (.21, .062, h - .005), dr, .02)
        for z, t in ((.005, .22), (.80, .20), (h - .23, .23)): c.box((0, 0, z), (w - .02, .060, t), dr, .02)
        c.box((0, 0, .15), (w - .2, .030, .70), mixhex(doorc, .68), .01)
        for g in (-1, 1): c.box((g * .19, 0, .27), (.27, .066, .48), dr, .026)
        c.box((0, -.032, .04), (w - .16, .014, .12), wood(BRASS, 0x9C6E2C, 20), .006)
        for y in (-1, 1): c.box((w / 2 - .10, y * .034, .84), (.065, .014, .22), BRASS, .006); c.rod((w / 2 - .10, y * .03, .95), (w / 2 - .10, y * .08, .95), .012, BRASS); c.ball((w / 2 - .10, y * .09, .95), (.034, .026, .034), BRASS)
    @piece('lamp', 1.4, 700, (0, -.03, 2.70, 0))
    def _(c): lantern(c)
    @glows(name + 'Lamp', 0xFFD79A, 2.4, 1.4, 60, (0, -.03, 2.70, 0))
    def _(c): lantern_flame(c)
    @piece('sign', 3.2, 3800, (0, 0, CH_ + .33, 0))
    def _(c):
        c.box((0, -.09, -.36), (3.14, .10, .72), tr, .04); c.box((0, -.13, -.30), (3.0, .11, .60), grain(0x6B4630, 0x452A1B, 0, 40, .5), .04); c.text(title, (.20, -.19, 0), .30, trim, .028)
        with c.at((-1.15, -.185, 0)): emblem(c)
        snowcap(c, -1.5, 1.5, -.17, -.05, .355, .07, .03, .012, 6)
    @piece('wreath', 1.8, 2400, (0, -.05, CH_ + .92, 0, 1.0))
    def _(c): leaf_wreath(c, .165)
    @piece('drift', 3, 260, *CDRIFTS)
    def _(c): drift(c)
def mixhex(h, k): return sum(int((h >> i & 255) * k) << i for i in (0, 8, 16))   # a colour made darker
def icicles_y(c, x, y0, y1, z, step, seed):
    for y, l in zip(np.arange(y0, y1, step), np.random.default_rng(seed).uniform(.08, .26, 60)): c.rod((x, y, z), (x, y, z - .05 - l), .034, ICE, .010, k=.03)
CDRIFTS = [(-3.3, 1.2, 0, -90), (-3.3, 3.5, 0, -90), (-1.5, 5.3, 0, 180), (1.4, 5.3, 0, 180)]
SHINGLE = (0x54423C, 0x463632, 0x62504A, 0x4C3C3A)
def slope(c, X, L, bare=.34, cols=SHINGLE, row=.28, wide=.30, th=.022, snow=.045):
    """A shingled roof slope lying flat in its own space: x across (half width X), y up the slope (length L, the eave at -L/2); snow from `bare` metres up."""
    def d(x, y, z): s = (L / 2 - y) / row; q = np.abs((x / wide + .5 * np.floor(s)) % 1 - .5) * wide; return soft([np.abs(x) - X, np.abs(y) - L / 2, np.abs(z) - th - .024 * (s % 1) + .014 * (1 - ss(wide / 2 - q, .003, .02))], .016)
    def col(x, y, z): s = np.floor((L / 2 - y) / row); return pick(cols, hash2(s, np.floor(x / wide + .5 * s)))
    c.P(d, col, (-X - .02, X + .02, -L / 2 - .02, L / 2 + .02, -th - .05, th + .06), .004)
    if snow: c.P(lambda x, y, z: smax(np.abs(z - th - .013 - snow) - snow - .02 * noise(x, y, z * 0, 2.6), np.maximum(np.abs(x) - X + .02, np.maximum(y - L / 2 - .02, -y - L / 2 + bare + .13 * np.sin(x * 2.2) + .07 * np.sin(x * 5.1 + 2))), .06), snowy, (-X, X, -L / 2, L / 2 + .03, .0, th + 2 * snow + .07), .02)
