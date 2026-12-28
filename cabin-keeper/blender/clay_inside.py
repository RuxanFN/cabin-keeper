"""
The cabin's inside (Kevin, 2026-12-28; docs/superpowers/specs/2026-12-28-cabin-inside-design.md): the furniture sculpted again, fat and
hand-pressed, for build_cabin_clay.py -- --set inside (clay_inside.glb) and --set beds (clay_beds.glb), side by side.

Each root is a piece InnDress.PLACES sets down: metres, Blender's axes, its front facing -Y (the game's +Z), z 0 the floor, unless a
note says otherwise. Colours are slots, as in build_cabin_clay.py, so decor.gd's finishes repaint them: 'green:WoodDark' is a material
named WoodDark with a colour of its own. What has many colours (a patchwork, gingham, books) is 'Paint': white, its colours in the map.
"""
from build_cabin_clay import *
from build_cabin_clay import PIECES as _ALL
import clay_furniture
from clay_props_lib import patchwork
_shell = set(_ALL)

COLOURS = {   # slot -> (colour, roughness)
    'green:WoodDark': (0x5E6B45, .85), 'green:Beam': (0x4B5738, .85), 'green:Wood': (0x5E6B45, .85), 'oak:Wood': (0xB07A46, .8), 'oak:WoodLight': (0xB5814E, .8),
    'red:Fabric': (0x96302C, .95), 'berry:Fabric': (0x8E3530, .95), 'cream:Cushion': (0xE9DABD, .95), 'red:Cushion': (0x9C332E, .95), 'knit:Throw': (0xEBDDC2, .95), 'knit:ThrowStripe': (0xB4483C, .95),
    'China': (0xEFE6D6, .5), 'Copper': (0xB8683A, .5), 'Paint': (0xFFFFFF, .9), 'Jute': (0xC99A4E, .95), 'ShadeGlow': (0xFFC766, .7),
    'olive:RugA': (0x6B7355, .95), 'red:RugB': (0x9A3A35, .95), 'cream:RugC': (0xE0CFAE, .95), 'gold:RugD': (0xC2924C, .95), 'red:Curtain': (0x9A2E2D, .95), 'red:CurtainD': (0x7E2424, .95), 'cream:Valance': (0xE6D7B8, .95), 'Plaster': (0xB4694A, .9)}
def slot_colours(): return {k: (tuple(rgb(h)), r, 0.0) for k, (h, r) in COLOURS.items()}

def W(slot, axis=0, seed=0.0, amt=.42, f=26): return (slot, woodtone(axis, f, amt, seed))   # wood, its grain along an axis
def painted(slot, axis=0, seed=0.0): return (slot, woodtone(axis, 30, .20, seed))          # wood under paint: the grain only just shows
def cloth(slot, amt=.22, f=30): return (slot, mottle(f, amt))
def many(col): return ('Paint', col)
CLAY_RED, CREAM_, DEEP, OLIVE, GOLD_, BLUE_, PLUM = 0xA5352F, 0xEEDFC2, 0x6E2220, 0x6B7A4C, 0xD39A3C, 0x3F6076, 0x6A4470

def knit(u, v, w=.052, h=.034):
    """The lie of thick wool: columns of plaited stitches, + where it stands proud. u across, v along."""
    a = u / w; col = np.abs(a % 1 - .5) * 2; side = np.where(a % 1 < .5, 1, -1); s = (v / h + side * col * .55) % 1
    return (1 - col ** 2) * .55 + .45 * np.sin(s * pi) - .35
def woolly(slot, uv, w=.052, h=.034, amt=.42): return (slot, lambda x, y, z: tone(len(x), (.60, .52, .44), amt * (1 - ss(knit(*uv(x, y, z), w, h), -.35, .25))))
def path_dist(x, y, P):   # nearest point on a line of 2D points: (distance, how far along, which side)
    P = np.asarray(P, float); best = np.full(x.shape, 1e9); along = np.zeros(x.shape); side = np.zeros(x.shape); run = 0.0
    for (ax, ay), (bx, by) in zip(P[:-1], P[1:]):
        dx, dy = bx - ax, by - ay; L = math.hypot(dx, dy); t = np.clip(((x - ax) * dx + (y - ay) * dy) / max(L * L, 1e-12), 0, 1); e = np.hypot(x - ax - dx * t, y - ay - dy * t); m = e < best
        best = np.where(m, e, best); along = np.where(m, run + t * L, along); side = np.where(m, np.sign(dx * (y - ay) - dy * (x - ax)), side); run += L
    return best, along, side, run
def blanket(c, pts, x0, x1, th, slot, wool=True, axis='x', k=.004, soft=0.0):
    """A cloth lying along a line of (y, z) points (axis 'x': as wide as x0..x1), thick and knitted."""
    P = curve([(0, a, b) for a, b in pts], 7)[:, 1:]; lo, hi = P.min(0) - th * 2.2, P.max(0) + th * 2.2; L = path_dist(np.zeros(1), np.zeros(1), P)[3]
    def d(x, y, z):
        e, s, g, _ = path_dist(y, z, P); q = smax(e - th, np.maximum(x0 - x, x - x1) + th * .7, th * .8)
        return q - (.0062 * knit(x - x0, s) if wool else .003 * noise(x, s, z, 14)) - soft * np.sin(x * 21 + s * 3)
    t = woolly(slot, lambda x, y, z: (x - x0, path_dist(y, z, P)[1])) if wool and isinstance(slot, str) else slot
    c.P(d, t, (x0 - th, x1 + th, lo[0], hi[0], lo[1], hi[1]), k)
def fringe(c, x0, x1, y, z, n, L, slot, r=.0125):
    for i in range(n): x = x0 + (x1 - x0) * (i + .5) / n; c.ball((x, y, z), (.015, .015, .013), cloth(slot, .3, 60)); c.rod((x, y, z - .012), (x + .004 * math.sin(i * 2.1), y - .004, z - L), r * .8, cloth(slot, .4, 90), r)
def cushion(c, at, w, d, h, slot, r=None, seed=0.0, pipe=None):
    """A stuffed cushion: fat in the middle, its corners drawn out a little, a seam round it."""
    X, Y, Z = at
    def f(x, y, z):
        u, v = np.clip(np.abs(x - X) / (w / 2), 0, 1.2), np.clip(np.abs(y - Y) / (d / 2), 0, 1.2); full = .42 + .58 * np.sqrt(np.clip((1 - u ** 3) * (1 - v ** 3), 0, 1))
        e = rbox(x, y, z, (X, Y, Z + h / 2), (w / 2, d / 2, h / 2 * 1.0), r or h * .48); return smax(e, np.abs(z - Z - h / 2) - h / 2 * full, .03) - .0035 * noise(x + seed, y, z, 11)
    c.P(f, slot, (X - w / 2 - .01, X + w / 2 + .01, Y - d / 2 - .01, Y + d / 2 + .01, Z - .01, Z + h + .012))
    if pipe:
        def g(x, y, z): q = np.hypot(np.maximum(np.abs(x - X) - w / 2 + .05, 0), np.maximum(np.abs(y - Y) - d / 2 + .05, 0)); q = np.where((np.abs(x - X) < w / 2 - .05) & (np.abs(y - Y) < d / 2 - .05), np.maximum(np.abs(x - X) - w / 2 + .05, np.abs(y - Y) - d / 2 + .05), q); return np.hypot(q - .049, z - Z - h / 2) - .0085
        c.P(g, pipe, (X - w / 2 - .02, X + w / 2 + .02, Y - d / 2 - .02, Y + d / 2 + .02, Z + h / 2 - .012, Z + h / 2 + .012), .002)
def knob(c, x, y, z, r=.021, slot='Brass'): c.rod((x, y, z), (x, y - r, z), r * .45, slot, k=.002); c.ball((x, y - r * 1.35, z), (r, r * .85, r), slot)
def plank_panel(c, x0, x1, y, z0, z1, slot, seed=0, pull=None, r=.016):   # a drawer or door front standing proud of a face at y, a sunk field in it
    cx, cz, w, h = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    def f(x, y_, z): fld = np.minimum(w / 2 - np.abs(x - cx), h / 2 - np.abs(z - cz)); return rbox(x, y_, z, (cx, y - .008, cz), (w / 2, .026, h / 2), r) + .011 * ss(fld, .040, .056) - .0035 * noise(x + seed, y_, z, 7)
    c.P(f, painted(slot, 0 if w > h else 2, seed), (x0 - .006, x1 + .006, y - .042, y + .024, z0 - .006, z1 + .006), .0025)
    if pull: c.slab([(-.030, 0), (0, -.030), (.030, 0), (0, .030)], .012, 'Brass', (pull[0], y - .026, pull[1]), .003); knob(c, pull[0], y - .026, pull[1])
def jar(c, x, y, z, r, h, slot, lid=None, lean=0):   # a fat crock, a rolled lip
    c.lathe([(0, 0), (r * .80, 0), (r, h * .22), (r * 1.02, h * .55), (r * .80, h * .86), (r * .78, h * .96), (r * .88, h), (r * .70, h), (0, h * .97)], slot, (x, y, z), .004)
    if lid: c.P(lambda a, b, d: smax(ell(a, b, d, (x, y, z + h * .99), (r * 1.02, r * 1.02, r * .52)), z + h * .93 - d - .006 * np.abs(np.sin(np.arctan2(b - y, a - x) * 5)), .004), lid, (x - r * 1.1, x + r * 1.1, y - r * 1.1, y + r * 1.1, z + h * .84, z + h * 1.6)); c.torus((x, y, z + h * .95), r * .84, .0048, cloth('cream:Cushion'))
def mug_(c, x, y, z, slot, turn=0, k=1.0, fill=None):
    c.cup((x, y, z), .040 * k, .078 * k, slot, .008 * k, .036 * k, fill=fill, level=.86) if fill else c.cup((x, y, z), .040 * k, .078 * k, slot, .008 * k, .036 * k)
    a = math.radians(turn); q = lambda r, h: (x + math.cos(a) * r * k, y + math.sin(a) * r * k, z + h * k); c.line([q(.036, .060), q(.060, .062), q(.068, .042), q(.056, .020), q(.034, .018)], .0072 * k, slot)
def sprig(x0, z0, k=1.0):   # a little painted sprig on a face: 1 where it is
    def m(x, z):
        u, v = (x - x0) / k, (z - z0) / k; e = np.abs(u) - .0022 - .05 * np.maximum(np.abs(v) - .018, 0)
        for s in (-1, 1):
            for h in (-.010, .002): p, q = u * s - .008, v - h - .006; e = np.minimum(e, np.hypot((p * .8 - q * .6) / 1.0, (p * .6 + q * .8) / .45) - .0085)
        return 1 - ss(e, -.001, .001)
    return m
ROOM = lambda x, y, z=0, a=0: AT(x, y, z) @ RZ(math.radians(a))   # in the room's own space, the game's z is -y

# ================================================================ the kitchen
TOP = .86   # the worktop: Cooking.BLOCK_AT, Cocoa.KIT_AT, Treats.*_AT
SINK = -.515   # the basin's middle along the left run
def butcher(axis, seed): return ('oak:Wood', lambda x, y, z: woodtone(axis, 40, .5, seed)(x, y, z) * (1 + .10 * np.sin(np.floor((x, y)[1 - axis] / .075 + seed) * 2.4))[:, None])
@piece('inside', 'counter_back', 4200, [('In_counter', AT(-3.45, 2.33, 0), None)], S=1.6, vox=.0032, hide=lambda x, y, z, n: (y > .585) | (z < .004) | (x < -.47))
def _(c):   # the short run on the back wall: x -.48 the corner .. .50 the dresser
    c.box((0, .315, .0), (.98, .50, .09), W('WoodDark'), .012); c.box((.01, .30, .07), (.98, .57, .745), painted('green:Beam', 2), .022)
    for i, (a, b) in enumerate(((.12, .49),)):
        plank_panel(c, a, b, .02, .60, .79, 'green:WoodDark', i, ((a + b) / 2, .695)); plank_panel(c, a, b, .02, .11, .575, 'green:WoodDark', i + 3, (a + .06, .50))
    c.box((0, .30, .80), (1.02, .64, .060), butcher(0, .3), .020, .003, .003)
    c.box((.0, .575, .855), (.98, .035, .10), butcher(0, 1.3), .014)
@piece('inside', 'counter_left', 11000, [('In_counter', ROOM(-3.33, 1.815, 0, 90), None)], S=2.4, vox=.0028, hide=lambda x, y, z, n: (y > .585) | (z < .004) | (x > .55) & (z < .78))
def _(c):   # the long run on the left wall, seen from the room: x -1.115 its end by the cot .. 1.115 the corner
    c.box((-.02, .315, 0), (2.17, .50, .09), W('WoodDark'), .012)
    body = lambda x, y, z: np.maximum(rbox(x, y, z, (0, .30, .4425), (1.10, .285, .3725), .022), -rbox(x, y, z, (SINK, .235, .70), (.268, .235, .215), .02))
    c.P(body, painted('green:Beam', 2), (-1.11, 1.11, 0, .60, .07, .82))
    for i, (a, b) in enumerate(((-1.085, -.81), (-.225, .165), (.185, .545))):
        plank_panel(c, a, b, .02, .60, .79, 'green:WoodDark', i, ((a + b) / 2, .695)); plank_panel(c, a, b, .02, .11, .575, 'green:WoodDark', i + 3, (b - .06 if i == 0 else a + .06, .50))
    for g in (-1, 1): plank_panel(c, SINK + g * .135 - .128, SINK + g * .135 + .128, .02, .11, .455, 'green:WoodDark', 7 + g, (SINK + g * .045, .39))
    top = lambda x, y, z: smax(rbox(x, y, z, (0, .30, .83), (1.135, .32, .030), .020) - .002 * noise(x, y, z, 6), -rbox(x, y, z, (SINK, .17, .83), (.276, .255, .20), .02), .008)
    c.P(top, butcher(0, .8), (-1.15, 1.15, -.03, .63, .79, .87)); c.box((0, .575, .855), (2.18, .035, .10), butcher(0, 1.9), .014)
    # the farmhouse sink: fat china, its apron out past the doors
    bowl = lambda x, y, z: smax(rbox(x, y, z, (SINK, .195, .735), (.272, .240, .138), .045), -rbox(x, y, z, (SINK, .200, .82), (.222, .182, .165), .060), .016) - .0015 * noise(x, y, z, 9)
    c.P(bowl, ('China', mottle(8, .10)), (SINK - .29, SINK + .29, -.06, .45, .58, .885)); c.torus((SINK, .20, .660), .026, .007, 'Brass'); c.cyl((SINK, .20, .652), .022, .006, 'IronHi')
    c.cyl((SINK, .505, .858), .034, .020, 'Brass', .006); c.line([(SINK, .505, .87), (SINK, .507, 1.05), (SINK, .47, 1.135), (SINK, .385, 1.145), (SINK, .335, 1.085), (SINK, .332, 1.045)], .0165, 'Brass', .0150); c.torus((SINK, .332, 1.046), .0145, .006, 'Brass')
    for g in (-1, 1): c.cyl((SINK + g * .105, .505, .858), .022, .045, 'Brass', .005); c.rod((SINK + g * .105 - .030, .505, .915), (SINK + g * .105 + .030, .505, .915), .009, 'Brass'); c.ball((SINK + g * .105, .505, .918), .013, 'China')
@piece('inside', 'counter_things', 3600, [('In_counter', ROOM(-3.33, 1.815, TOP, 90), None)], S=.9, vox=.0026)
def _(c):   # a tea towel over the end drawer, soap, a crock of wooden spoons and a flower pot by the wall
    blanket(c, [(.10, .008), (.0, .010), (-.040, -.004), (-.047, -.06), (-.049, -.28)], .235, .435, .0065, many(lambda x, y, z: mix(paint(len(x), CREAM_), CLAY_RED, 1.0 * (((z < -.20) & (z > -.215)) | ((z < -.225) & (z > -.255))))), wool=False)
    x, y = -.93, .47; jar(c, x, y, 0, .058, .125, ('China', mottle(9, .15)))
    for i, (dx, dy, h) in enumerate(((-.03, .01, .30), (.028, .012, .27), (.0, -.018, .32), (.012, .03, .25))): c.rod((x + dx * .4, y + dy * .4, .06), (x + dx * 1.7, y + dy, h - .05), .0068, W('oak:WoodLight', 2)); c.ball((x + dx * 1.95, y + dy * 1.1, h - .02), (.022, .010, .032), W('oak:WoodLight', 2, i))
    x, y = -.12, .465; c.lathe([(0, 0), (.040, 0), (.060, .085), (.066, .088), (.066, .102), (.052, .102), (.048, .09), (0, .088)], ('Plaster', mottle(20, .25)), (x, y, 0), .004); q = np.random.default_rng(5)
    for i in range(26):
        a, r = q.uniform(0, tau), q.uniform(.012, .072); h = .175 + .070 * (1 - r / .072) + q.uniform(-.02, .02); p = (x + math.cos(a) * r, y + math.sin(a) * r, h); c.line([(x + math.cos(a) * r * .3, y + math.sin(a) * r * .3, .09), p], .0032, many(lambda u, v, w: paint(len(u), 0x4F6B3A)), n=2)
        if i % 5 < 2: c.ball((p[0] * 1.0, p[1], h - .035), (.022, .010, .017), many(lambda u, v, w: paint(len(u), 0x5E7D45)))
        else: [c.ball((p[0] + .0135 * math.cos(b), p[1] + .0135 * math.sin(b) * .8, h + .003), (.0105, .0105, .0065), many(lambda u, v, w: paint(len(u), 0xF6F0E2))) for b in np.arange(5) * tau / 5 + i]; c.ball((p[0], p[1], h + .007), (.0075, .0075, .006), many(lambda u, v, w: paint(len(u), 0xE2A93A)))
    c.box((SINK - .20, .50, 0), (.082, .050, .010), 'China', .005); c.box((SINK - .20, .50, .010), (.058, .034, .021), many(lambda u, v, w: paint(len(u), 0xD9C8E0)), .009)
@piece('inside', 'mugshelf', 4600, [('In_mugshelf', Matrix.Identity(4), None)], S=1.0, vox=.0030)
def _(c):   # two boards on iron brackets: jam above, mugs below. Back against the wall at y 0, z 0 the lower board
    for z in (0, .30): c.box((0, -.085, z - .030), (1.02, .17, .034), W('oak:Wood', 0, z), .012, .002, .003); [c.box((g * .40, -.012, z - .13), (.026, .018, .11), 'IronHi', .005) or c.line([(g * .40, -.018, z - .12), (g * .40, -.060, z - .085), (g * .40, -.135, z - .034)], .0080, 'IronHi') for g in (-1, 1)]
    for i, x in enumerate((-.39, -.23, -.07, .09)): mug_(c, x, -.085, .004, ('China', mottle(9, .15)) if i % 2 else ('Paint', lambda u, v, w: mix(paint(len(u), CREAM_), OLIVE, 1.0 * (w < .034))), -60 + i * 12)
    jar(c, .33, -.09, .004, .072, .145, ('Paint', lambda u, v, w: mix(paint(len(u), CREAM_), OLIVE, sprig(.33, .075, 1.25)(u, w))))
    jam = ('JamRed', 'JamAmber', 'JamRed', 'JamAmber', 'JamRed')
    for i, x in enumerate((-.40, -.255, -.11, .06, .21)): jar(c, x, -.085, .304, .050, .092, (jam[i], mottle(20, .2)), many(dots(CLAY_RED, CREAM_, .020, .28, (0, 1)) if i % 2 == 0 else check(CREAM_, CLAY_RED, .022)))
    c.box((.39, -.08, .304), (.13, .10, .055), many(lambda u, v, w: mix(paint(len(u), 0x4F6B52), CREAM_, 1.0 * (np.abs(w - .333) < .008))), .012)
@piece('inside', 'panrail', 3600, [('In_panrail', Matrix.Identity(4), None)], S=.9, vox=.0028)
def _(c):   # an oak rail on the wall, two copper pans and a ladle on hooks. Back at y 0, z 0 the rail's middle
    c.box((0, -.016, -.030), (.84, .032, .060), W('oak:Wood', 0, 2), .012, .002, .003)
    for x, r in ((-.27, .098), (.0, .078)):
        c.line([(x, -.030, .010), (x, -.056, .004), (x, -.058, -.022), (x, -.046, -.030)], .0062, 'IronHi'); c.rod((x, -.048, -.045), (x, -.048, -.150), .0125, 'IronHi', .010); c.torus((x, -.048, -.036), .012, .0052, 'IronHi', axis=1)
        pan = lambda X, Y, Z, x=x, r=r: smax(np.hypot(X - x, Z + .150 + r) - r, np.abs(Y + .042) - .022, .012)
        c.P(pan, ('Copper', mottle(12, .30)), (x - r, x + r, -.068, -.016, -.152 - 2 * r, -.146)); c.torus((x, -.066, -.150 - r), r - .008, .0095, ('Copper', mottle(12, .15)), axis=1); c.P(lambda X, Y, Z, x=x, r=r: smax(np.hypot(X - x, Z + .150 + r) - r + .014, np.abs(Y + .064) - .004, .002), ('Copper', lambda u, v, w: tone(len(u), (.40, .32, .28), np.full(len(u), .75))), (x - r, x + r, -.070, -.056, -.152 - 2 * r, -.146), .001)
    x = .25; c.line([(x, -.030, .010), (x, -.056, .004), (x, -.058, -.022), (x, -.046, -.030)], .0062, 'IronHi'); c.torus((x, -.048, -.036), .012, .0052, W('oak:WoodLight', 2), axis=1); c.rod((x, -.048, -.045), (x, -.048, -.245), .0095, W('oak:WoodLight', 2)); c.ball((x, -.052, -.275), (.036, .020, .042), W('oak:WoodLight', 2))
S1, S2, S3, S4 = .139, .639, 1.139, 1.639   # what stands on the shelves stands on these (cooking.gd _stock_pantry)
@piece('inside', 'dresser', 11500, [('Item_shelf', RZ(pi / 2), None)], S=2.2, vox=.0029, hide=lambda x, y, z, n: (y > .285) | (z < .004))
def _(c):   # Ada's dresser: dark wood, an arched crown, a painted flower on it. 1.44 m wide; it faces +X on its own (the goods lie along the game's z)
    D, U, K = W('WoodDark', 2, 1), W('WoodDark', 0, 2), painted('WoodDark', 2)
    for g in (-1, 1):
        c.box((g * .690, .0, .0), (.070, .58, 2.0), W('WoodDark', 2, g), .020, .003, .004); c.box((g * .690, -.02, 0), (.096, .60, .115), U, .022); c.rod((g * .690, -.292, .16), (g * .690, -.292, 1.80), .024, D, k=.004); [c.torus((g * .690, -.292, z), .022, .012, D) for z in (.19, .24, 1.72, 1.77)]
    c.box((0, .274, .06), (1.34, .018, 1.93), U, .004)   # no light between its boards
    for i in range(8): c.box((-.60 + i * .1714, .262, .08), (.160, .036, 1.90), W('Plank' if i % 2 else 'Plank2', 2, i), .010)
    for z in (S1, S2, S3, S4): c.box((0, -.015, z - .045), (1.33, .53, .045), W('Wood', 0, z), .010); c.box((0, -.275, z - .050), (1.32, .030, .052), W('Wood', 0, z + 2), .012)
    c.box((0, -.28, .0), (1.32, .040, .10), U, .014)
    # the crown: a rail cut to a shallow arch, a moulding, and dentils
    def crown(x, y, z): edge = 1.862 + .050 * np.cos(np.clip(x / .62, -1, 1) * pi / 2) - .016 * np.abs(np.sin(x / .62 * pi * 2.5)); return smax(rbox(x, y, z, (0, -.272, 1.930), (.66, .024, .105), .012), edge - z, .012)
    vine = lambda x, y, z: 1 - ss(np.abs(z - 1.945 - .014 * np.sin(x * 21)) - .0035, 0, .003)
    c.P(crown, ('green:WoodDark', lambda x, y, z: woodtone(0, 30, .2, 2)(x, y, z) * (1 + 1.5 * vine(x, y, z))[:, None]), (-.67, .67, -.30, -.24, 1.82, 2.04))
    c.box((0, -.01, 1.985), (1.50, .62, .040), U, .016); c.box((0, -.015, 2.022), (1.58, .67, .050), W('WoodDark', 0, 5), .022, .003, .004)
    for x, k in ((-.44, .8), (-.22, .62), (0, 1.0), (.22, .62), (.44, .8)):   # painted daisies along it
        z = 1.945 + .014 * math.sin(x * 21)
        for b in np.arange(8) * tau / 8: c.ball((x + .027 * k * math.cos(b), -.297, z + .027 * k * math.sin(b)), (.0135 * k, .006, .0135 * k), 'China')
        c.ball((x, -.300, z), (.0155 * k, .009, .0155 * k), many(lambda u, v, w: paint(len(u), GOLD_)))
@piece('inside', 'dresserplates', 4200, [('Item_shelf', RZ(pi / 2), None)], S=1.6, vox=.0028)
def _(c):   # Ada's plates, stood up along the back behind the food, so the shelves look lived in before you stock them
    q = np.random.default_rng(6)
    for z, r, xs in ((S2, .125, (-.50, -.25, 0, .25, .50)), (S3, .115, (-.52, -.26, 0, .26, .52))):
        for i, x in enumerate(xs):
            rim = (CLAY_RED, OLIVE, BLUE_)[(i + (z == S3)) % 3]
            with c.at((x, .222 - r * .20, z + r * .985), ax=102):
                def dye(u, v, w, r=r, rim=rim): d = np.hypot(u, v) / r; a = np.arctan2(v, u); return mix(mix(paint(len(u), CREAM_), rim, 1.0 * (np.abs(d - .88) < .055)), rim, 1.0 * (np.hypot(d - .26 - .10 * np.cos(a * 5), 0) < .06) * (d < .42))
                c.P(lambda u, v, w, r=r: np.maximum(np.hypot(u, v) - r, np.abs(w - .020 * ss(np.hypot(u, v) / r, .55, .95)) - .0065) * .8, many(dye), (-r - .01, r + .01, -r - .01, r + .01, -.012, .032), .002)
@piece('inside', 'dressertop', 2200, [('Item_shelf', RZ(pi / 2) @ AT(0, 0, 2.070), None)], S=1.2, vox=.0030)
def _(c):   # crocks on top
    for x, r, h, k in ((-.42, .100, .175, 1.7), (-.17, .078, .135, 1.3)): jar(c, x, .02, 0, r, h, ('Paint', lambda u, v, w, x=x, k=k, h=h: mix(paint(len(u), CREAM_), OLIVE, sprig(x, h * .5, k)(u, w))))
    c.P(lambda x, y, z: smax(ell(x, y, z, (.38, .02, .07), (.20, .15, .11)), .004 - z, .01) - .007 * np.sin(np.arctan2(y - .02, x - .38) * 22 + (z // .024) * pi) * np.sin(z / .024 * pi), W('Jute', 0), (.17, .59, -.14, .18, 0, .19)); c.line([(.20, .02, .12), (.22, .02, .22), (.38, .02, .275), (.54, .02, .22), (.56, .02, .12)], .011, W('Jute', 0))

# ================================================================ the hearth
@piece('inside', 'armchair', 7000, [('Item_armchair', Matrix.Identity(4), None)], S=1.35, vox=.0034, hide=lambda x, y, z, n: z < .004)
def _(c):   # a fat wing chair; the seat's top at .50, sat on at y .06 .. -.10
    F = cloth('red:Fabric', .26, 13); seam = cloth('berry:Fabric', .1)
    for x, y in ((-.33, -.28), (.33, -.28), (-.31, .30), (.31, .30)): c.lathe([(0, 0), (.030, 0), (.044, .035), (.040, .075), (.052, .13), (0, .13)], W('Wood', 2), (x, y, 0), .006)
    c.P(lambda x, y, z: rbox(x, y, z, (0, .01, .235), (.42, .36, .130), .06) - .005 * noise(x, y, z, 5), F, (-.44, .44, -.37, .39, .09, .38), .012)
    # the back and its wings: a thick shell bent round, leaning, its top rolled
    def back(x, y, z):
        t = ss(z, .30, 1.05); yy = y - .10 * t; w = .400 - .015 * np.sin(np.clip((z - .3) / .75, 0, 1) * pi); wing = np.maximum(np.abs(x) - .27, 0); reach = ss(z, .52, .86) * .20 + .02
        b = rbox(x, yy, z, (0, .265, .70), (w, .085, .425), .080); g = rbox(np.abs(x), yy, z, (.385, .265 - reach / 2, .78), (.055, .085 + reach / 2, .29 - .0), .052); top = 1.115 + .035 * np.cos(np.clip(x / .42, -1, 1) * pi)
        return smax(smin(b, g, .07), z - top, .06) - .006 * noise(x, y, z, 5)
    c.P(back, F, (-.47, .47, -.02, .50, .24, 1.18), .014)
    for g in (-1, 1):
        c.P(lambda x, y, z, g=g: rbox(x, y, z, (g * .385, -.055, .42), (.062, .300, .165), .050) - .004 * noise(x, y, z, 6), F, (g * .385 - .08, g * .385 + .08, -.37, .26, .24, .60), .012)
        c.rod((g * .395, -.300, .600), (g * .395, .20, .620), .088, F, .080, k=.02); c.ball((g * .395, -.368, .600), (.058, .030, .058), seam)
        c.ball((g * .395, -.394, .600), (.015, .010, .015), 'Brass')
    cushion(c, (0, -.055, .345), .625, .60, .165, cloth('red:Fabric', .18, 12), pipe=seam)
    for x, z in ((-.17, .93), (0, .95), (.17, .93), (-.09, .79), (.09, .79)): c.ball((x, .262 - .085 + .10 * float(ss(np.array(z), .30, 1.05)), z), (.021, .014, .021), seam)
    for x in np.arange(-.36, .37, .06): c.ball((x, -.350, .125), (.011, .008, .011), 'Brass')
@piece('inside', 'armchair_throw', 3000, [('Item_armchair', Matrix.Identity(4), None)], S=.95, vox=.0032)
def _(c):   # cream wool over the back, off to one side
    blanket(c, [(.185, .66), (.225, .85), (.262, 1.02), (.300, 1.125), (.375, 1.175), (.450, 1.120), (.470, 1.0), (.462, .80), (.452, .62)], -.235, .115, .020, 'knit:Throw'); fringe(c, -.235, .115, .452, .615, 8, .085, 'knit:Throw'); fringe(c, -.235, .115, .178, .655, 8, .075, 'knit:Throw')
@piece('inside', 'rocker', 8000, [('Item_rocker', Matrix.Identity(4), None)], S=1.45, vox=.0032, hide=lambda x, y, z, n: z < .002)
def _(c):   # olive paint, fat rails; the seat's top at .47
    G = lambda a, s=0: painted('green:Wood', a, s); tilt = lambda z: .245 + .165 * (z - .42)
    for g in (-1, 1):
        x = g * .315; c.line([(x, -.56, .125), (x, -.36, .050), (x, -.05, .030), (x, .25, .052), (x, .50, .135)], .034, G(1, g), n=8); c.ball((x, -.565, .130), (.040, .036, .036), G(1)); c.ball((x, .505, .140), (.040, .036, .036), G(1))
        c.rod((x, -.25, .055), (x, -.27, .665), .034, G(2, g))
        c.rod((x, .20, .055), (x, tilt(1.10) + .0, 1.10), .038, G(2, g + 3), .034); c.lathe([(0, 0), (.030, .0), (.026, .016), (.044, .040), (.040, .068), (0, .082)], G(2), (x, tilt(1.13), 1.115), .005)
        c.P(lambda X, Y, Z, x=x, g=g: rbox(X, Y, Z - .035 * np.sin((Y + .36) * 4.0), (x + g * .012, -.06, .675), (.055, .315, .026), .022), G(1, g), (x - .07, x + .07, -.39, .28, .62, .76), .008); c.ball((x + g * .012, -.365, .672), (.062, .045, .034), G(1))
        c.rod((x, -.24, .20), (x, .22, .20), .020, G(1)); c.box((x, -.02, .355), (.050, .50, .070), G(1, g), .020)
    c.rod((-.31, -.245, .245), (.31, -.245, .245), .021, G(0)); c.rod((-.31, .205, .245), (.31, .205, .245), .021, G(0))
    c.P(lambda x, y, z: rbox(x, y, z, (0, -.03, .400), (.330, .295, .028), .024) + .012 * np.exp(-(x / .20) ** 2 - ((y + .02) / .17) ** 2) * (z > .40), G(0, 1), (-.35, .35, -.34, .28, .36, .44), .008)
    def slat(x, y, z): return smax(smax(np.abs(y - tilt(z)) - .030, np.abs(x) - .33, .02), np.maximum(.965 - z, z - 1.115 - .045 * np.cos(np.clip(x / .33, -1, 1) * pi / 2)), .026)
    c.P(slat, G(0, 2), (-.36, .36, .30, .42, .94, 1.18), .008); c.P(lambda x, y, z: rbox(x, y - tilt(z), z, (0, 0, .555), (.32, .024, .036), .018), G(0, 3), (-.33, .33, .22, .32, .51, .60), .008)
    for i in range(6): x = -.215 + i * .086; c.P(lambda X, Y, Z, x=x: rbox(X, Y - tilt(Z), Z, (x, 0, .77), (.024, .015, .235), .013), G(2, i), (x - .03, x + .03, .24, .40, .53, 1.01), .004)
    cushion(c, (0, -.035, .418), .565, .52, .085, cloth('red:Cushion', .25, 14), pipe=cloth('cream:Cushion', .1)); [c.ball((x, y, .497), (.013, .013, .007), cloth('cream:Cushion')) for x in (-.13, .13) for y in (-.15, .09)]
    with c.at((0, tilt(.76) - .055, .575), ax=80): cushion(c, (0, .18, 0), .40, .35, .085, cloth('red:Cushion', .25, 14), pipe=cloth('cream:Cushion', .1), seed=3)
@piece('inside', 'stump', 5200, [('In_sidetable', Matrix.Identity(4), None)], S=.8, vox=.0030, hide=lambda x, y, z, n: z < .003)
def _(c):   # a slice of trunk for a table: a lamp, a mug and two books on it
    bark = lambda x, y, z: tone(len(x), (.45, .38, .34), ss(np.sin(np.arctan2(y, x) * 15 + 1.8 * np.sin(z * 14)), -.2, .9) * .8)
    def trunk(x, y, z): a = np.arctan2(y, x); q = np.hypot(x, y); r = .185 + .022 * (1 - ss(z, 0, .14)) + .007 * np.sin(a * 3 + 1); return smax(q - r - .0065 * np.abs(np.sin(a * 7.5 + .9 * np.sin(z * 14))), np.abs(z - .205) - .205, .012)
    c.P(trunk, ('Wood', bark), (-.23, .23, -.23, .23, 0, .415)); rings = lambda x, y, z: tone(len(x), (.62, .48, .36), .55 * ss(np.sin(np.hypot(x + .02, y) * 210 + 1.2 * np.sin(np.arctan2(y, x) * 3)), .1, .9))
    c.cyl((0, 0, .395), .176, .025, ('oak:WoodLight', rings), .008)
    c.lathe([(0, 0), (.046, 0), (.050, .012), (.022, .030), (.018, .075), (.030, .10), (0, .10)], ('China', mottle(12, .12)), (-.045, .055, .420), .004)
    for i, (dx, dy, a, col) in enumerate(((.075, .035, 14, 0x97332E), (.070, .030, -6, 0x4C6350))):
        with c.at((dx, dy, .420 + i * .031), az=a): c.box((0, 0, 0), (.120, .165, .030), many(lambda x, y, z, col=col: mix(paint(len(x), col), 0xF2E7CF, 1.0 * ((x > -.050) & (np.abs(z - .015) < .0095)))), .006); c.box((-.056, 0, 0), (.016, .166, .031), many(lambda x, y, z, col=col: paint(len(x), col)), .007)
    mug_(c, .015, -.105, .420, ('Paint', lambda u, v, w: mix(paint(len(u), CREAM_), OLIVE, sprig(.015, .458, .95)(u, w))), 200, 1.0, many(lambda u, v, w: paint(len(u), 0x5A3320)))
@piece('inside', 'stump_shade', 900, [('In_sidetable', Matrix.Identity(4), None)], S=.4, vox=.0040)
def _(c):   # the lamp's toadstool shade, lit; its spots are lighter
    c.P(lambda x, y, z: smax(ell(x, y, z, (-.045, .055, .515), (.098, .098, .080)), .505 - z, .014), ('ShadeGlow', lambda x, y, z: tone(len(x), (.92, .62, .40), 1 - np.minimum(1, sum(1 - ss(np.sqrt((x + .045 - .09 * math.cos(b) * s) ** 2 + (y - .055 - .09 * math.sin(b) * s) ** 2 + (z - .515 - .075 * math.sqrt(max(0, 1 - .84 * s * s))) ** 2), .014, .019) for b, s in [(k * tau / 7, .92) for k in range(7)] + [(k * tau / 4 + .4, .52) for k in range(4)] + [(0, 0)])))), (-.145, .055, -.045, .155, .50, .60))
def braid(c, a, b, rows, h=.030, z0=0.0, S=None):
    """An oval rug: rows of plaited wool from the middle out, (slot, width). a, b its half lengths."""
    total = sum(w for _, w in rows); e = a - b
    def rim(x, y): q = np.maximum(np.abs(x) - e, 0) * np.sign(x); return np.hypot(q, y), np.where(np.abs(x) > e, np.arctan2(y, np.abs(q) + 1e-9) * b * .8 + e, np.abs(x)) * np.where(x < 0, -1, 1)
    r0 = 0.0
    for i, (slot, w) in enumerate(rows):
        r1 = r0 + w * b / total; m, half = (r0 + r1) / 2, (r1 - r0) / 2
        def f(x, y, z, m=m, half=half, i=i):
            r, s = rim(x, y); u = np.clip((r - m) / half, -1.4, 1.4); pl = np.abs(np.sin(s / .046 * pi / 2 + u * 1.15 * (1 if i % 2 else -1)))
            return smax(np.abs(r - m) - half * .97, z - z0 - h * (.62 + .30 * np.sqrt(np.clip(1 - u * u, 0, 1)) + .16 * pl), .006)
        def t(x, y, z, m=m, half=half, i=i): r, s = rim(x, y); u = np.clip((r - m) / half, -1.4, 1.4); return tone(len(x), (.52, .46, .42), .72 * (1 - ss(np.abs(np.sin(s / .046 * pi / 2 + u * 1.15 * (1 if i % 2 else -1))), .05, .42)))
        c.P(lambda x, y, z, f=f: np.maximum(f(x, y, z), z0 - z), (slot, t), (-e - r1 - .005, e + r1 + .005, -r1 - .005, r1 + .005, z0, z0 + h * 1.15), .002); r0 = r1
RUGS = {'olive': 'olive:RugA', 'red': 'red:RugB', 'cream': 'cream:RugC', 'gold': 'gold:RugD'}
flat = lambda x, y, z, n: (n[:, 2] < -.5) & (z < .006)
@piece('inside', 'rug_big', 9000, [('In_rugbig', Matrix.Identity(4), None)], S=2.6, vox=.0026, hide=flat)
def _(c): braid(c, 1.50, 1.06, [(RUGS[k], w) for k, w in (('cream', 1.1), ('olive', .9), ('gold', .9), ('cream', .9), ('red', .9), ('gold', .9), ('olive', .9), ('cream', .9), ('red', .9), ('cream', .9), ('olive', 1.0))], .032)
@piece('inside', 'rug_plain', 5200, [('In_rugplain', Matrix.Identity(4), None)], S=2.2, vox=.0027, hide=flat)
def _(c): braid(c, 1.22, .82, [(RUGS[k], 1) for k in ('gold', 'cream', 'gold', 'cream', 'cream', 'gold', 'cream', 'olive')], .030)
@piece('inside', 'rug_runner', 3600, [('In_rugrunner', Matrix.Identity(4), None)], S=1.4, vox=.0028, hide=flat)
def _(c): braid(c, .62, .36, [(RUGS[k], 1) for k in ('red', 'red', 'cream', 'olive', 'cream', 'red')], .028)
@piece('inside', 'rug_round', 3600, [('In_ruground', Matrix.Identity(4), None)], S=1.4, vox=.0028, hide=flat)
def _(c): braid(c, .53, .5299, [(RUGS[k], 1) for k in ('cream', 'cream', 'red', 'cream', 'cream', 'olive', 'cream', 'red')], .028)
@piece('inside', 'logholder', 6500, [('In_logs', Matrix.Identity(4), None)], S=1.3, vox=.0032, hide=lambda x, y, z, n: (y > .145) | (z < .003))
def _(c):   # an arched niche of logs, its back to the wall at y .15
    w, h = .235, .74; D = W('WoodDark', 2)
    arch = lambda x, z, r, top: np.where(z > top, np.hypot(x, z - top) - r, np.abs(x) - r)
    c.P(lambda x, y, z: smax(smax(np.abs(arch(x, z, w - .022, h)) - .022, np.abs(y) - .145, .012), -z, .01) - .002 * noise(x, y, z, 9), D, (-w - .01, w + .01, -.15, .15, 0, h + w + .02)); c.P(lambda x, y, z: smax(arch(x, z, w - .02, h), np.abs(y - .13) - .015, .004), W('Plank2', 2), (-w, w, .11, .15, 0, h + w))
    c.box((0, 0, 0), (w * 2 + .05, .32, .075), W('WoodDark'), .018); q = np.random.default_rng(4)
    spots = [(-.135 + i * .135 if r % 2 == 0 else -.0675 + i * .135, .142 + r * .1165) for r in range(7) for i in range(3 - r % 2)]
    for i, (x, z) in enumerate(spots):
        r = .0615 + q.uniform(-.004, .003); y = -.105 + q.uniform(-.015, .015); s = q.uniform(0, 9)
        c.P(lambda X, Y, Z, x=x, z=z, r=r, y=y: smax(np.hypot(X - x, Z - z) - r - .003 * np.sin(np.arctan2(Z - z, X - x) * 5 + x * 40), np.abs(Y - (y + .10) / 2) - (.10 - y) / 2, .007), ('LogC' if i % 3 else 'Wood', lambda X, Y, Z, x=x, z=z, s=s: tone(len(X), (.50, .44, .40), .7 * ss(np.sin(np.arctan2(Z - z, X - x) * 9 + s + 2 * np.sin(Y * 20)), .0, 1))), (x - r - .004, x + r + .004, y, .10, z - r - .004, z + r + .004), .003)
        c.P(lambda X, Y, Z, x=x, z=z, r=r, y=y: smax(np.hypot(X - x, Z - z) - r * .87, np.abs(Y - y - .004) - .012, .005), ('LogEnd', lambda X, Y, Z, x=x, z=z, s=s: tone(len(X), (.60, .46, .34), .7 * ss(np.sin(np.hypot(X - x + .006 * math.sin(s), Z - z) * 380), .15, .9))), (x - r, x + r, y - .02, y + .03, z - r, z + r), .002)
@piece('inside', 'stove', 8000, [('Item_stove', Matrix.Identity(4), None)], S=1.7, vox=.0030, hide=lambda x, y, z, n: z < .003)
def _(c):   # a potbelly on bowed feet; its pipe goes on through the roof
    I, H_ = ('StoveIron', mottle(9, .35)), ('StoveIronHi', mottle(9, .3))
    for a in (45, 135, 225, 315): b = math.radians(a); p = lambda r, z: (math.cos(b) * r, math.sin(b) * r, z); c.line([p(.17, .17), p(.235, .12), p(.225, .05), p(.255, .016)], .030, H_, .024); c.ball(p(.258, .018), (.036, .036, .018), H_)
    c.lathe([(0, .13), (.20, .13), (.225, .17), (.225, .20), (.205, .23), (.235, .36), (.242, .46), (.222, .62), (.190, .74), (.205, .765), (.205, .79), (0, .79)], I, r=.008); c.torus((0, 0, .195), .222, .017, H_); c.torus((0, 0, .765), .198, .016, H_); c.torus((0, 0, .225), .206, .008, 'Brass')
    c.lathe([(0, .79), (.225, .79), (.235, .805), (.225, .825), (.13, .85), (.10, .90), (0, .90)], H_, r=.006); c.cyl((0, .02, .84), .080, 2.46, I, .006); [c.torus((0, .02, z), .080, .014, H_) for z in (.90, 1.55, 2.20)]
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, -.215, .46), (.122, .052, .135), .030), -rbox(x, y, z, (0, -.27, .475), (.080, .040, .078), .020), .008), H_, (-.13, .13, -.28, -.15, .32, .60), .004)
    for x in (-.040, .0, .040): c.rod((x, -.255, .39), (x, -.255, .56), .0085, H_)
    c.rod((-.085, -.255, .475), (.085, -.255, .475), .0085, H_); c.rod((.098, -.262, .47), (.098, -.302, .47), .008, 'Brass'); c.ball((.098, -.312, .47), (.017, .017, .017), 'Brass'); [c.rod((-.126, -.235, z - .022), (-.126, -.235, z + .022), .013, 'Brass') for z in (.40, .54)]
    c.box((0, -.245, .235), (.17, .10, .030), H_, .010)
@piece('inside', 'stove_glow', 120, [('Item_stove', Matrix.Identity(4), None)], S=.5, vox=.005)
def _(c): c.box((0, -.232, .392), (.17, .018, .165), ('StoveGlow', lambda x, y, z: tone(len(x), (1, .55, .25), ss(noise(x, y, z, 26), -.4, .9))), .006)

# ================================================================ the bed, the table and the door
CAL = [0xA5352F, 0xE9D9B6, 0x5F7A4C, 0xD39A3C, 0x3F6076, 0xF3E9D2, 0x8A4B3A, 0x7B8F5A]   # the quilt's calicoes
def patches(s, seed=0, ax=(0, 1), pal=CAL):
    """Sewn squares of many cloths: plain, gingham, dotted; a dark seam between them. ax: the two axes the squares lie on."""
    q = np.random.default_rng(seed); grid = q.integers(0, len(pal), (24, 24)); kind = q.integers(0, 4, (24, 24)); P_ = np.array([rgb(h) for h in pal])
    for i in range(24):
        for j in range(24):
            while (i and grid[i, j] == grid[i - 1, j]) or (j and grid[i, j] == grid[i, j - 1]): grid[i, j] = q.integers(0, len(pal))
    def c(x, y, z):
        p = (x, y, z); u, v = p[ax[0]] / s + 9, p[ax[1]] / s + 9; i, j = np.floor(u).astype(int) % 24, np.floor(v).astype(int) % 24; g = grid[i, j]; base = P_[g]; light = base.mean(1) > .45; other = np.where(light[:, None], np.array(rgb(CLAY_RED)), np.array(rgb(CREAM_)))
        fu, fv = u % 1, v % 1; k = kind[i, j]; f = np.where(k == 1, .32 * (np.abs(fu * 4 % 1 - .5) < .25) + .32 * (np.abs(fv * 4 % 1 - .5) < .25), np.where(k == 2, .75 * (np.hypot(fu * 5 % 1 - .5, fv * 5 % 1 - .5) < .24), np.where(k == 3, .5 * (np.abs(fu * 5 % 1 - .5) < .12), 0)))
        col = base * (1 - f[:, None]) + other * f[:, None]; seam = np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv)); return col * (.62 + .38 * ss(seam, .0, .055))[:, None]
    return c
def puff(x, y, s): return np.sqrt(np.clip(np.abs(np.sin((x / s + 9) * pi)) * np.abs(np.sin((y / s + 9) * pi)), 0, 1))
def quilted(c, x0, x1, y0, y1, top, th, slot, s, drop=((0, 0), (0, 0)), seed=0):
    """A puffy quilt on a mattress, z `top` its upper face; drop: how far it hangs over (-x, +x), (-y, +y)."""
    (dxa, dxb), (dya, dyb) = drop; r = .055
    def f(x, y, z):
        gx, gy = (x0 + x1) / 2, (y0 + y1) / 2; ex, ey = np.abs(x - gx) - (x1 - x0) / 2, np.abs(y - gy) - (y1 - y0) / 2; out = np.hypot(np.maximum(ex + r, 0), np.maximum(ey + r, 0)) + np.minimum(np.maximum(ex + r, ey + r), 0) - r
        low = np.where(ex > ey, np.where(x < gx, dxa, dxb), np.where(y < gy, dya, dyb)); u = np.where((ex > ey) & (z < top - r), z, x); w = np.where((ex <= ey) & (z < top - r), z, y); p = .014 * puff(np.where(ex > ey, w * 0 + y, x), np.where(z < top - r, z, y), s)
        shell = smax(out, z - top, r); wave = .006 * np.sin((x + y) * 17) * ss(top - z, .03, .15); return smax(np.abs(shell + th / 2 - p * .5 - wave) - th / 2 - p * .5, (top - np.maximum(low, .02)) - z, .012)
    c.P(f, slot, (x0 - .05, x1 + .05, y0 - .05, y1 + .05, top - max(dxa, dxb, dya, dyb) - .02, top + .04), .004)
def gather(c, x, y, z0, z1, w, d, folds, tie, slot, ax=0, dark=None, seed=0.0):
    """A curtain drawn to one side and tied: w wide at its top (and its foot), pinched at z `tie`."""
    def f(X, Y, Z):
        p, q = (X - x, Y - y) if ax == 0 else (Y - y, X - x); t = np.abs(Z - tie); pin = .40 + .60 * ss(t, .02, .34); hw = w / 2 * pin; u = np.clip(p / hw, -1.3, 1.3); fold = np.cos(u * pi * folds + seed + .5 * np.sin(Z * 5 + seed)); th = d * (.50 + .28 * fold) * (.75 + .25 * pin)
        return smax(smax(np.abs(q) - th, np.abs(p) - hw * .97, .022), np.maximum(z0 + .006 * np.sin(p * 60) - Z, Z - z1), .010) * .8
    m = (w / 2 + .02, d + .03) if ax == 0 else (d + .03, w / 2 + .02)
    def t(X, Y, Z): p = (X - x) if ax == 0 else (Y - y); T_ = np.abs(Z - tie); hw = w / 2 * (.40 + .60 * ss(T_, .02, .34)); u = np.clip(p / hw, -1.3, 1.3); return tone(len(X), (.50, .40, .40), .75 * (1 - ss(np.cos(u * pi * folds + seed + .5 * np.sin(Z * 5 + seed)), -.9, .2)))
    c.P(f, (slot, t), (x - m[0], x + m[0], y - m[1], y + m[1], z0 - .01, z1 + .01), .004)
def cream_tie(c, x, y, z, w, d, ax=0):
    a, b = (w, d) if ax == 0 else (d, w); T_ = cloth('cream:Cushion', .2, 40); c.P(lambda X, Y, Z: smax(np.abs(np.hypot((X - x) / a, (Y - y) / b) - 1) * min(a, b) - .011, np.abs(Z - z) - .022, .008), T_, (x - a - .02, x + a + .02, y - b - .02, y + b + .02, z - .03, z + .03))

# ---- the keeper's bed: built in under the loft. The game's place is (3.35, 0, .55); local x -.79 the room side .. .60 the wall, y 1.17 the head
BX0, BX1, BY0, BY1 = -.76, .60, -.93, 1.17
@piece('inside', 'bed', 9500, [('Item_bed', Matrix.Identity(4), None)], S=2.4, vox=.0030, hide=lambda x, y, z, n: (z < .003) | (x > .585) | (y > 1.165))
def _(c):
    mid, L = (BY0 + BY1) / 2, BY1 - BY0
    c.box((-.08, mid, 0), (1.26, L - .06, .10), W('WoodDark', 1), .014); c.box((-.08, mid, .08), (1.32, L - .04, .32), W('Wood', 1, 1), .018)
    c.box((BX0 + .035, mid, .355), (.075, L, .085), W('Wood', 1, 4), .022, .003, .004)
    for i in (-1, 1):   # two deep green drawers, gold knobs
        y0 = mid + i * (L / 4 - .015); w = L / 2 - .16
        with c.at((BX0 + .025, y0, 0), az=-90):
            c.box((0, .01, .105), (w, .045, .235), painted('green:WoodDark', 0, i), .018); c.box((0, -.010, .140), (w - .12, .012, .165), painted('green:WoodDark', 0, i + 5), .010); [knob(c, k * w * .27, -.018, .222, .024) for k in (-1, 1)]
    c.box((-.08, mid, .38), (1.24, L - .10, .19), ('Linen', mottle(9, .15)), .06, .003, .006)   # the mattress
    for x in (-.39, .23):
        with c.at((x, .86, .540), ax=9): cushion(c, (0, 0, 0), .58, .40, .165, cloth('Pillow', .16, 10), pipe=cloth('red:Cushion', .1), seed=x)
    with c.at((-.07, .60, .565), ax=30): cushion(c, (0, 0, 0), .42, .32, .125, many(check(CREAM_, CLAY_RED, .062)), seed=2)
@piece('inside', 'bedquilt', 7000, [('Item_bed', Matrix.Identity(4), None)], S=1.9, vox=.0032, hide=lambda x, y, z, n: (x > .57) | (z < .56) & (n[:, 2] < -.7))
def _(c):
    quilted(c, -.715, .555, -.865, .42, .605, .040, many(patches(.158, 4)), .158, ((.20, .10), (.14, .0)))
    c.P(lambda x, y, z: rbox(x, y, z, (-.08, .415, .605), (.645, .085, .034), .032) - .004 * noise(x, y, z, 12), many(lambda x, y, z: paint(len(x), CREAM_)), (-.74, .58, .32, .51, .56, .66))
    blanket(c, [(-.40, .650), (-.62, .652), (-.86, .640), (-.912, .600), (-.922, .52), (-.925, .43)], -.60, .36, .020, 'knit:Throw')
@piece('inside', 'bedframe', 9000, [('Item_bed/NoColFrame', Matrix.Identity(4), None)], S=2.6, vox=.0032, hide=lambda x, y, z, n: (z < .003) | (x > .59) | (y > 1.168))
def _(c):   # posts and a rail that carry the loft one day, a panelled head with a shelf, a low foot
    for y in (BY0 + .045, BY1 - .045): c.box((BX0 + .045, y, 0), (.105, .105, 2.17), W('WoodDark', 2, y), .020, .003, .005); c.box((BX0 + .045, y, 0), (.135, .135, .10), W('WoodDark', 2, y + 1), .018)
    c.box((BX0 + .045, (BY0 + BY1) / 2, 2.045), (.085, BY1 - BY0 + .06, .115), W('WoodDark', 1, 3), .022, .003, .005)
    for y in (BY0 + .045, BY1 - .045): c.box((-.08, y, 2.055), (1.30, .080, .095), W('WoodDark', 0, y), .020, .003, .004)
    for i in range(7): c.box((-.585 + i * .178, BY1 - .040, .38), (.170, .040, .84), W('Wood', 2, i), .012)
    c.box((-.06, BY1 - .100, 1.200), (1.29, .17, .038), W('oak:Wood', 0, 2), .014, .002, .003); c.box((-.06, BY1 - .180, 1.225), (1.28, .014, .034), W('oak:Wood', 0, 4), .006)
    for i in range(5): c.box((-.50 + i * .230, BY0 + .040, .10), (.220, .044, .64), W('Wood', 2, i + 9), .012)
    c.box((-.06, BY0 + .040, .715), (1.30, .080, .060), W('WoodDark', 0, 8), .024, .003, .004)
    # books, a sprig in a jar
    q = np.random.default_rng(8); x = -.60
    for i, col in enumerate((0x97332E, 0x4C6350, 0xC98F3A, 0x3F6076, 0x7A4A56, 0xB5673A, 0x5F7A4C)):
        w, h = q.uniform(.030, .046), q.uniform(.150, .205); c.box((x + w / 2, BY1 - .085, 1.238), (w, .115, h), many(lambda X, Y, Z, col=col, z=1.238 + h * .78: mix(paint(len(X), col), 0xE9C97A, 1.0 * (np.abs(Z - z) < .007))), .008); x += w + .003
    jar(c, .06, BY1 - .09, 1.238, .042, .085, ('Paint', lambda u, v, w: mix(paint(len(u), CREAM_), OLIVE, sprig(.06, 1.28, .9)(u, w)))); [c.line([(.06, BY1 - .09, 1.31), (.06 + dx, BY1 - .09 + dy, 1.31 + h)], .003, many(lambda u, v, w: paint(len(u), 0x4F6B3A)), n=2) or c.ball((.06 + dx, BY1 - .09 + dy, 1.31 + h), (.014, .014, .014), many(lambda u, v, w: paint(len(u), CLAY_RED))) for dx, dy, h in ((-.03, 0, .09), (.0, .015, .115), (.032, -.005, .085), (.014, -.02, .07))]
@piece('inside', 'bedcurtains', 6500, [('Item_bed/NoColCurtains', Matrix.Identity(4), None)], S=2.2, vox=.0032)
def _(c):
    x = BX0 + .045; c.rod((x - .072, BY0 + .06, 2.000), (x - .072, BY1 - .06, 2.000), .0125, 'Brass')
    for y, sd in ((BY0 + .235, 0), (BY1 - .235, 1.3)): gather(c, x - .072, y, .44, 1.995, .36, .036, 4, 1.10, 'red:Curtain', 1, seed=sd); cream_tie(c, x - .072, y, 1.10, .080, .042, 1); [c.torus((x - .072, y + k * .06, 2.000), .020, .0055, 'Brass', axis=1) for k in (-2, -1, 0, 1, 2)]
    for y, s in ((BY0 + .235, 1), (BY1 - .235, -1)):   # the bow
        T_ = cloth('cream:Cushion', .2, 40); X = x - .124
        for g in (-1, 1): c.P(lambda a, b, d, g=g, y=y: np.abs(ell(a, b, d, (X, y + g * .036, 1.108), (.015, .036, .024))) - .005, T_, (X - .025, X + .025, y + min(0, g * .08), y + max(0, g * .08), 1.07, 1.15)); c.line([(X, y, 1.10), (X - .004, y + g * .022, 1.05), (X + .002, y + g * .030, .985)], .0085, T_, .0105)
        c.ball((X - .006, y, 1.105), (.014, .014, .014), T_)
@piece('inside', 'bedlamp', 1500, [('Item_bed/NoColLamp', Matrix.Identity(4), None)], S=.6, vox=.0032)
def _(c):
    x, y, z = .36, BY1 - .105, 1.238; c.lathe([(0, 0), (.044, 0), (.050, .014), (.022, .030), (.030, .062), (.040, .092), (.020, .118), (.012, .135), (0, .135)], ('Plaster', mottle(14, .2)), (x, y, z), .003); c.P(lambda X, Y, Z: smax(np.hypot(X - x, Y - y) - (.092 - .36 * (Z - z - .125)) - .002 * np.sin(np.arctan2(Y - y, X - x) * 18), np.abs(Z - z - .180) - .055, .010), ('ShadeGlow', mottle(6, .1)), (x - .1, x + .1, y - .1, y + .1, z + .12, z + .24))

# ---- the loft over it (an upgrade). In the room's own space: guests_data.gd LOFT is its deck, ladder and mattress
RM = lambda c, x, y, z, sx, sy, sz, slot, r=.016: c.box((x, -z, y), (sx, sz, sy), slot, r, .003, .003)   # the game's own axes: middle x, foot y, middle z; size x, y, z
@piece('inside', 'loftdeck', 6000, [('Prop_loft/LoftDeck', Matrix.Identity(4), None)], S=4.2, vox=.0036, hide=lambda x, y, z, n: (x > 3.99) & (n[:, 0] > .5))
def _(c):
    for i in range(16): RM(c, 3.25, 2.285, -2.472 + i * .2585, 1.49, .055, .248, W(('Plank', 'Plank2', 'Wood')[i % 3], 0, i))
    for z in (-2.50, -1.50, -.75, .31, 1.10): RM(c, 3.25, 2.185, z, 1.46, .10, .075, W('Beam', 0, z))
    RM(c, 2.485, 2.165, -.55, .062, .185, 4.12, W('Beam', 1, 3), .022); RM(c, 3.24, 2.165, 1.505, 1.52, .185, .060, W('Beam', 0, 5), .022)
def loft_rail(name, posts, z0, z1):
    @piece('inside', name, 1700, [('Prop_loft/' + name, Matrix.Identity(4), None)], S=2.0, vox=.0034)
    def _(c):   # between the tie beam and the rail: round posts, a rolled rail; boards close the gap under the beam
        zm = (z0 + z1) / 2
        for z in posts: c.lathe([(0, 0), (.034, 0), (.030, .02), (.024, .07), (.034, .13), (.024, .19), (.030, .24), (0, .24)], W('Wood', 2, z), (2.605, -z, 2.85), .004)
        c.rod((2.605, -z0 - .0, 3.115), (2.605, -z1, 3.115), .036, W('oak:Wood', 1, z0)); [c.ball((2.605, -z, 3.115), (.042, .042, .042), W('oak:Wood', 1)) for z in (z0, z1)]; RM(c, 2.60, 2.338, zm, .070, .295, z1 - z0, W('Plank', 1, z1))
loft_rail('LoftRailA', (-2.48, -2.0, -1.52, -1.04, -.56), -2.56, -.53); loft_rail('LoftRailB', (.16, .59, 1.02, 1.44), .13, 1.48)
@piece('inside', 'loftend', 1700, [('Prop_loft/LoftRailEnd', Matrix.Identity(4), None)], S=1.6, vox=.0034)
def _(c):
    for x in (2.74, 3.04, 3.34, 3.64, 3.93): c.lathe([(0, 0), (.036, 0), (.030, .10), (.024, .30), (.036, .40), (.024, .50), (.030, .76), (0, .76)], W('Wood', 2, x), (x, -1.465, 2.335), .004)
    c.rod((2.70, -1.465, 3.115), (3.96, -1.465, 3.115), .036, W('oak:Wood', 0)); c.box((3.33, -1.465, 2.42), (1.24, .045, .045), W('Wood', 0, 2), .014)
@piece('inside', 'ladder', 6500, [('Prop_loft/LoftLadder', Matrix.Identity(4), None)], S=3.1, vox=.0036, hide=lambda x, y, z, n: z < .003)
def _(c):   # it leans on the deck's edge from the room, so you climb with your back to the hearth, clear of the front door
    lean = lambda h: 2.030 + (h / 3.15) * .425
    for z in (-.425, .025): c.rod((lean(0), -z, .03), (lean(3.13), -z, 3.13), .036, W('oak:Wood', 2, z), .031); c.ball((lean(0), -z, .03), (.044, .044, .034), W('oak:Wood', 2)); c.ball((lean(3.14), -z, 3.14), (.038, .038, .034), W('oak:Wood', 2))
    for i in range(9): h = .30 + i * .29; c.box((lean(h) + .004, .200, h - .020), (.086, .46, .038), W('oak:WoodLight', 1, i), .016)
@piece('inside', 'loftbed', 6500, [('Prop_loft/LoftBed', Matrix.Identity(4), None)], S=2.1, vox=.0032, hide=lambda x, y, z, n: (z < 2.342) | (x > 3.985))
def _(c):
    for x in (3.10, 3.94):
        for z, h in ((-1.38, .60), (.58, .42)): c.box((x, -z, 2.335), (.082, .082, h), W('WoodDark', 2, x + z), .018); c.ball((x, -z, 2.345 + h), (.050, .050, .042), W('WoodDark', 2))
        c.box((x, .40, 2.42), (.050, 1.92, .125), W('Wood', 1, x), .016)
    c.box((3.52, 1.385, 2.50), (.80, .042, .36), W('Wood', 0, 1), .016); c.box((3.52, 1.385, 2.845), (.86, .062, .055), W('WoodDark', 0, 1), .022); c.box((3.52, -.58, 2.48), (.80, .040, .22), W('Wood', 0, 2), .014)
    c.box((3.52, .40, 2.45), (.78, 1.88, .235), ('Linen', mottle(9, .15)), .055, .003, .005)
    with c.at((3.52, 1.10, 2.675), ax=7): cushion(c, (0, 0, 0), .56, .34, .140, cloth('Pillow', .16, 10), pipe=cloth('red:Cushion', .1))
@piece('inside', 'loftquilt', 4500, [('Prop_loft/LoftBed', Matrix.Identity(4), None)], S=1.6, vox=.0032, hide=lambda x, y, z, n: (z < 2.66) & (n[:, 2] < -.7))
def _(c):
    q = patches(.150, 11, pal=[0xA5352F, 0xEEDFC2, 0xB9534A, 0xF3E9D2, 0xD39A3C, 0xC77468]); quilted(c, 3.115, 3.925, -.545, .76, 2.735, .038, many(q), .150, ((.17, .12), (.0, .0)))
    c.P(lambda x, y, z: rbox(x, y, z, (3.52, .745, 2.728), (.425, .075, .032), .030) - .004 * noise(x, y, z, 12), many(lambda x, y, z: paint(len(x), CREAM_)), (3.08, 3.96, .66, .83, 2.69, 2.78))
@piece('inside', 'loftthings', 2600, [('Prop_loft/LoftThings', Matrix.Identity(4), None)], S=1.0, vox=.0030, hide=lambda x, y, z, n: z < 2.342)
def _(c):   # a crate for a night table, books and a mug on it
    x, y, z = 3.52, 1.80, 2.338
    for k in range(3): c.box((x, y - .15, z + .012 + k * .100), (.38, .026, .090), W('Wood', 0, k), .010); [c.box((x + g * .18, y, z + .012 + k * .100), (.026, .30, .090), W('Wood', 1, k), .010) for g in (-1, 1)]
    for g in (-1, 1): c.box((x + g * .165, y - .160, z), (.040, .030, .31), W('WoodDark', 2, g), .010)
    c.box((x, y, z + .298), (.41, .33, .030), W('oak:Wood', 0, 7), .012)
    for i, (a, col) in enumerate(((8, 0x3F6076), (-9, 0x97332E))):
        with c.at((x - .085, y + .02, z + .328 + i * .030), az=a): c.box((0, 0, 0), (.150, .115, .029), many(lambda X, Y, Z, col=col: mix(paint(len(X), col), 0xF2E7CF, 1.0 * ((Y > -.045) & (np.abs(Z - .0145) < .0088)))), .006)
    mug_(c, x + .105, y - .04, z + .328, ('Paint', lambda u, v, w: mix(paint(len(u), CREAM_), CLAY_RED, 1.0 * (w > z + .385))), -60, .95)

# ================================================================ the table, the seats and the door
@piece('inside', 'table', 5200, [('Item_table', Matrix.Identity(4), None)], S=1.4, vox=.0032, hide=lambda x, y, z, n: z < .003)
def _(c):   # round, on one fat turned leg and three bowed feet; its top at .80
    def top(x, y, z): r = np.hypot(x, y); return smax(r - .505 - .003 * np.sin(np.arctan2(y, x) * 5), np.abs(z - .772) - .028, .018) + .004 * (1 - ss(np.abs((x / .168 + .5) % 1 - .5) * .168, .001, .006)) * (z > .77)
    c.P(top, ('Wood', lambda x, y, z: woodtone(1, 40, .45, 3)(x, y, z) * (1 + .10 * np.sin(np.floor(x / .168 + .5) * 2.7))[:, None]), (-.52, .52, -.52, .52, .74, .805)); c.cyl((0, 0, .690), .30, .055, W('WoodDark'), .02)
    c.lathe([(0, .16), (.075, .16), (.100, .20), (.070, .26), (.092, .36), (.105, .44), (.075, .54), (.060, .60), (.095, .655), (.110, .70), (0, .70)], W('Wood', 2, 1), r=.008)
    for a in (90, 210, 330): b = math.radians(a); p = lambda r, z: (math.cos(b) * r, math.sin(b) * r, z); c.line([p(.05, .24), p(.20, .235), p(.315, .105), p(.375, .040)], .044, W('Wood', 0, a), .036); c.ball(p(.385, .034), (.052, .052, .034), W('WoodDark'))
@piece('inside', 'tablecloth', 3000, [('In_tabledress', Matrix.Identity(4), None)], S=.9, vox=.0026, hide=lambda x, y, z, n: (z < .0035) & (n[:, 2] < -.6))
def _(c):   # a crochet doily; a china vase of red berries and twigs. z 0 the tabletop
    def lace(x, y, z): a, r = np.arctan2(y, x), np.hypot(x, y); rim = .285 + .016 * np.abs(np.cos(a * 9)); return smax(smax(r - rim, np.abs(z - .0045) - .0045 - .0012 * np.sin(r * 160), .003), -(np.hypot(r - .235, .235 * (((a * 18 / tau) % 1) - .5) * tau / 18) - .017), .003)
    c.P(lace, ('cream:Cushion', lambda x, y, z: tone(len(x), (.66, .58, .50), .55 * ss(np.sin(np.hypot(x, y) * 160), .2, 1))), (-.305, .305, -.305, .305, 0, .012), .001)
    c.lathe([(0, 0), (.044, 0), (.064, .035), (.066, .070), (.040, .115), (.030, .140), (.040, .158), (.030, .158), (.022, .14), (0, .13)], ('Paint', lambda u, v, w: mix(paint(len(u), CREAM_), OLIVE, sprig(0, .062, 1.2)(u, w))), (0, 0, .007), .003); q = np.random.default_rng(3)
    for i in range(11):
        a, r, h = q.uniform(0, tau), q.uniform(.03, .11), q.uniform(.25, .36); P0, P1 = (0, 0, .15), (math.cos(a) * r, math.sin(a) * r, h); m = (P1[0] * .35, P1[1] * .35, .15 + (h - .15) * .55); c.line([P0, m, P1], .0034, W('Wood', 2, i), n=3)
        for t in (.45, .62, .80, 1.0): p = [m[k] + (P1[k] - m[k]) * (t * 2 - 1) if t > .5 else P0[k] + (m[k] - P0[k]) * t * 2 for k in range(3)]; b = q.uniform(0, tau); c.ball((p[0] + .012 * math.cos(b), p[1] + .012 * math.sin(b), p[2]), (.0115, .0115, .0115), many(lambda u, v, w: paint(len(u), 0xB5302A)), k=.001)
@piece('inside', 'stool', 3600, [('In_stool', Matrix.Identity(4), None)], S=.95, vox=.0030, hide=lambda x, y, z, n: z < .003)
def _(c):   # a round stool, its cushion sewn with a daisy; sat on at .47
    for a in (45, 135, 225, 315): b = math.radians(a); p = lambda r, z: (math.cos(b) * r, math.sin(b) * r, z); c.rod(p(.185, .018), p(.125, .37), .025, W('Wood', 2, a), .029); c.ball(p(.186, .014), (.030, .030, .014), W('WoodDark')); b2 = math.radians(a + 90); c.rod(p(.165, .15), (math.cos(b2) * .165, math.sin(b2) * .165, .15), .0145, W('WoodLight', 0, a))
    c.cyl((0, 0, .355), .192, .040, W('Wood', 0, 1), .014)
    def daisy(x, y, z): r, a = np.hypot(x, y), np.arctan2(y, x); pet = 1 - ss(r - .048 - .034 * np.abs(np.cos(a * 4)), -.004, .004); ring = 1 - ss(np.abs(r - .128) - .0045, 0, .003); lv = 1 - ss(np.abs(r - .106) - .010 * np.abs(np.sin(a * 6)), 0, .004); q = mix(mix(mix(paint(len(x), CLAY_RED), CREAM_, ring), 0x9DB07A, lv * .9), CREAM_, pet); return mix(q, GOLD_, 1 - ss(r, .021, .025))
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, .418), (.200, .200, .056)) - .004 * noise(x, y, z, 14), many(daisy), (-.21, .21, -.21, .21, .36, .48)); c.torus((0, 0, .404), .193, .010, cloth('cream:Cushion', .1))
@piece('inside', 'windowseat', 11000, [('Item_bench', RZ(pi), None)], S=2.3, vox=.0030, hide=lambda x, y, z, n: (z < .003) | (y > .275))
def _(c):   # the front window's seat: a panelled box, a gingham cushion (sat on at .52), pillows. 2 m wide, its back to the wall at y .28
    c.box((0, .02, 0), (1.96, .48, .08), W('WoodDark'), .014); c.box((0, .02, .06), (2.0, .50, .33), painted('green:Beam', 0), .020); c.box((0, .005, .370), (2.06, .56, .050), W('oak:Wood', 0), .020, .003, .003)
    for i in (-1, 0, 1): plank_panel(c, i * .645 - .300, i * .645 + .300, -.215, .095, .355, 'green:WoodDark', i, None); knob(c, i * .645, -.240, .225, .020)
    G = many(check(CREAM_, CLAY_RED, .070)); cushion(c, (0, -.005, .415), 1.98, .53, .110, G, .045, pipe=cloth('red:Cushion', .1))
    for x, y, a, w, col, sd in ((.82, .10, 20, .40, many(patches(.105, 21)), 1), (.52, .13, -10, .34, cloth('cream:Cushion', .2), 4), (-.82, .11, -18, .40, many(check(CREAM_, OLIVE, .062)), 7)):
        with c.at((x, y, .505 + w * .48), ax=72, az=0):
            with c.at(az=a * .4): cushion(c, (0, 0, -.06), w, w, .135, col, seed=sd)
@piece('inside', 'windowthrow', 1900, [('Item_bench', RZ(pi), None)], S=.8, vox=.0032)
def _(c): blanket(c, [(.18, .535), (.0, .545), (-.18, .545), (-.265, .515), (-.300, .44), (-.306, .30), (-.308, .20)], .03, .33, .017, 'knit:Throw'); fringe(c, .03, .33, -.308, .205, 7, .075, 'knit:Throw')
@piece('inside', 'daybed', 10500, [('Item_cot', Matrix.Identity(4), None)], S=2.2, vox=.0031, hide=lambda x, y, z, n: (z < .003) | (x < -.365))
def _(c):   # the guests' cot: a small spindled daybed, head at the game's -z; lain on at .41
    for y, h in ((-.955, .66), (.955, .86)):
        for x in (-.33, .33): c.lathe([(0, 0), (.026, 0), (.036, .04), (.034, .20), (.040, .28), (.032, .34), (.034, h - .08), (.044, h - .05), (.030, h - .02), (.042, h + .02), (.028, h + .055), (0, h + .06)], W('Wood', 2, x + y), (x, y, 0), .004)
        c.rod((-.33, y, h - .09), (.33, y, h - .09), .029, W('Wood', 0, y)); c.rod((-.33, y, .28), (.33, y, .28), .026, W('Wood', 0, y + 1)); [c.rod((x, y, .28), (x, y, h - .09), .0135, W('WoodLight', 2, x)) for x in (-.22, -.11, 0, .11, .22)]
    for x in (-.335, .335): c.box((x, 0, .205), (.050, 1.88, .095), W('Wood', 1, x), .018)
    c.box((0, 0, .245), (.66, 1.86, .135), ('Linen', mottle(9, .15)), .045, .003, .005)
    with c.at((0, .715, .378), ax=8): cushion(c, (0, 0, 0), .50, .31, .130, cloth('Pillow', .16, 10), pipe=cloth('red:Cushion', .1))
@piece('inside', 'daybedquilt', 4500, [('Item_cot', Matrix.Identity(4), None)], S=1.6, vox=.0032, hide=lambda x, y, z, n: (z < .37) & (n[:, 2] < -.7))
def _(c):
    quilted(c, -.345, .345, -.905, .42, .412, .034, many(patches(.138, 31, pal=[0x5F7A4C, 0xEEDFC2, 0x8AA06A, 0xF3E9D2, 0xD39A3C, 0x3F6076])), .138, ((.06, .17), (.0, .0))); c.P(lambda x, y, z: rbox(x, y, z, (0, .41, .405), (.352, .065, .028), .026), many(lambda x, y, z: paint(len(x), CREAM_)), (-.37, .37, .33, .49, .37, .44))
@piece('inside', 'pouf', 2600, [('In_pouf', Matrix.Identity(4), None)], S=.8, vox=.0030, hide=lambda x, y, z, n: z < .003)
def _(c):   # a red plaid pouf
    def plaid(x, y, z): a = np.arctan2(y, x) * .26; top = z > .285; t = np.where(top, x - .035, a); v = np.where(top, y - .035, z); g = lambda q, s, w: 1 - ss(np.abs((q / s) % 1 - .5) * s - w, 0, .003); k = mix(paint(len(x), CLAY_RED), DEEP, .55 * np.maximum(g(t, .13, .020), g(v, .13, .020))); return mix(k, CREAM_, .8 * np.maximum(g(t + .035, .13, .0045), g(v + .035, .13, .0045)))
    c.P(lambda x, y, z: rbox(np.hypot(x, y), 0 * x, z, (0, 0, .165), (.262 - .012 * np.sin(np.arctan2(y, x) * 0), 1, .162), .085) - .005 * noise(x, y, z, 8) + .016 * np.exp(-(np.hypot(x, y) / .05) ** 2) * (z > .2), many(plaid), (-.27, .27, -.27, .27, 0, .335)); c.ball((0, 0, .312), (.024, .024, .012), cloth('cream:Cushion')); [c.torus((0, 0, z), .246, .008, cloth('berry:Fabric')) for z in (.262, .070)]
@piece('inside', 'yarnbasket', 3600, [('In_yarn', Matrix.Identity(4), None)], S=.9, vox=.0030, hide=lambda x, y, z, n: z < .003)
def _(c):   # a woven basket of wool
    def weave(x, y, z): a = np.arctan2(y, x); return .007 * np.sin(a * 20 + np.floor(z / .030) * pi) * np.abs(np.sin(z / .030 * pi))
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - .185 - .16 * z * (1 - z / .5)) - .016 - weave(x, y, z), np.abs(z - .125) - .125, .01), ('Jute', lambda x, y, z: tone(len(x), (.55, .46, .38), .8 * (1 - ss(np.abs(np.sin(z / .030 * pi)), .1, .6)))), (-.25, .25, -.25, .25, 0, .255)); c.cyl((0, 0, .02), .19, .10, 'Jute'); c.torus((0, 0, .250), .213, .019, ('Jute', lambda x, y, z: tone(len(x), (.55, .46, .38), .7 * ss(np.sin(np.arctan2(y, x) * 26 + z * 90), .2, 1))))
    for (x, y, z, r), col, b in zip(((-.075, -.065, .225, .098), (.090, -.050, .215, .088), (.0, .085, .230, .100), (-.12, .075, .20, .07), (.11, .09, .20, .07)), (CLAY_RED, CREAM_, OLIVE, GOLD_, BLUE_), (.4, 1.4, 2.2, .9, 0)):
        def ball(X, Y, Z, x=x, y=y, z=z, r=r, b=b): u, v, w = (X - x) / r, (Y - y) / r, (Z - z) / r; s = np.where(np.sin(u * 2.1 + b) + np.cos(w * 1.7 - b) > .5, u * math.cos(b) + w * math.sin(b), v * math.cos(b) + u * math.sin(b)); return ell(X, Y, Z, (x, y, z), (r, r, r)) - .0040 * np.abs(np.sin(s * 22))
        c.P(ball, many(lambda X, Y, Z, x=x, y=y, z=z, r=r, col=col: paint(len(X), col)), (x - r - .006, x + r + .006, y - r - .006, y + r + .006, z - r - .006, z + r + .006))
@piece('inside', 'boottray', 4200, [('In_boots', Matrix.Identity(4), None)], S=.9, vox=.0028, hide=lambda x, y, z, n: z < .003)
def _(c):   # a copper tray, a pair of boots, one leaning
    c.P(lambda x, y, z: smax(rbox(x, y, z, (0, 0, .022), (.285, .165, .022), .018), -rbox(x, y, z, (0, 0, .045), (.262, .142, .030), .014), .006), ('Copper', mottle(10, .3)), (-.29, .29, -.17, .17, 0, .046))
    for x, a, lean, g in ((-.115, 6, 0, 1), (.085, -9, 5, -1)):
        with c.at((x, .01, .016), az=a, ay=lean):
            L_ = ('Wood', lambda X, Y, Z: tone(len(X), (.55, .46, .42), .5 * ss(noise(X, Y, Z, 16), -.1, 1))); c.box((0, -.030, 0), (.108, .262, .026), 'WoodDark', .012); c.P(lambda X, Y, Z: smin(ell(X, Y, Z, (0, -.075, .052), (.054, .092, .050)), ell(X, Y, Z, (0, .045, .050), (.048, .062, .052)), .04), L_, (-.06, .06, -.17, .11, 0, .11), .01)
            c.P(lambda X, Y, Z: smax(np.hypot(X / 1.0, (Y - .045) / 1.12) - .054 - .008 * ss(Z, .10, .25) + .004 * np.sin(Z * 95) * ss(.18 - Z, 0, .06), np.maximum(.04 - Z, Z - .262), .010), L_, (-.07, .07, -.03, .12, .04, .27), .016); c.torus((0, .045, .262), .056, .018, cloth('cream:Cushion', .4, 60)); c.cyl((0, .045, .250), .042, .008, 'WoodDark')
            for k in range(4): z = .108 + k * .036; c.rod((-.026, -.016 - .002 * k, z), (.026, -.016 - .002 * k, z + .010), .0065, cloth('red:Cushion', .1))
@piece('inside', 'doormat', 2600, [('In_doormat', Matrix.Identity(4), None)], S=1.1, vox=.0028, hide=flat)
def _(c): braid(c, .50, .30, [('gold:RugD', 1), ('Jute', 1), ('gold:RugD', 1), ('Jute', 1), ('gold:RugD', 1.1)], .030)
@piece('inside', 'stringplant', 2600, [('In_shelfplant', Matrix.Identity(4), None)], S=.8, vox=.0026)
def _(c):   # ivy in a hanging pot: trails down over the dresser's side or the shelf. z 0 its foot
    c.lathe([(0, 0), (.046, 0), (.070, .080), (.078, .084), (.078, .102), (.062, .102), (.056, .09), (0, .088)], ('Plaster', mottle(14, .25)), (0, 0, 0), .004); q = np.random.default_rng(12); lf = many(lambda x, y, z: mix(paint(len(x), 0x55733C), 0x8AA35C, .6 * ss(noise(x, y, z, 30), 0, 1)))
    for i in range(12):
        a = -pi / 2 + (i - 5.5) * .30; L_ = q.uniform(.12, .34) if i % 3 else .07; p = [(math.cos(a) * .04, math.sin(a) * .04, .095), (math.cos(a) * .095, math.sin(a) * .095, .125), (math.cos(a) * .125, math.sin(a) * .115, .06), (math.cos(a + .10) * .128, math.sin(a + .10) * .118, .06 - L_)]; c.line(p, .0036, lf, n=5); Q = curve(p, 9)
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]
        for t, u in enumerate(np.arange(.03, d[-1] + .001, .021)): m = [float(np.interp(u, d, Q[:, k])) for k in range(3)]; g = (1 if t % 2 else -1) * .013; c.ball((m[0] - math.sin(a) * g, m[1] + math.cos(a) * g, m[2]), (.018, .012, .0165), lf, k=.002)
    for i in range(9): a = i * tau / 9; c.ball((math.cos(a) * .035, math.sin(a) * .035, .115 + .015 * (i % 2)), (.024, .022, .016), lf)

# ---- the windows' curtains, for a 1.3 m window (inn_dress.gd scales them): thick cloth on fabric tabs over an iron rod. Each panel hangs from its outer end, so
# scaling it in x draws it; curtain.gdshader gathers an open one to its tie. Origin: the middle of the rod; the room is on the -Y side
@piece('beds', 'curtainrod', 1100, [('Decor_curtains/CurtainRod', Matrix.Identity(4), None)], S=1.2, vox=.0026)
def _(c):
    c.rod((-.95, 0, 0), (.95, 0, 0), .0135, 'Iron')
    for g in (-1, 1): c.ball((g * .965, 0, 0), (.032, .032, .032), 'Iron'); c.torus((g * .925, 0, 0), .016, .007, 'Iron', axis=0); c.box((g * .90, .105, -.012), (.020, .21, .024), 'Iron', .007); c.ball((g * .90, .205, 0), (.030, .014, .036), 'Iron')   # back to the logs
for side_, g_ in (('CurtL', 1), ('CurtR', -1)):
    clay_furniture.PIVOTS['Decor_curtains/' + side_] = AT(-g_ * .87, 0, 0)
    def _(c, g=g_):
        W_, n = .85, 5.5; X0 = -.87 * g; along = lambda x: (x - X0) * g / W_   # 0 at the rod's end .. 1 at the window's middle
        def f(x, y, z):
            u = along(x); v = np.clip(-z / 1.22, 0, 1); fold = .034 * (.55 + .45 * ss(v, 0, .2)) * (1 + .25 * v) * np.sin(u * tau * n + .5 * np.sin(v * 4 + g)); hem = .004 * bump(-z, 1.165, .012)
            return np.maximum(smax((np.abs(y - fold) - .0105 - hem) * .60, np.maximum(np.maximum(-u, u - 1) * W_, np.maximum(z + .055, -1.235 - z)), .010), -9)
        def dye(x, y, z): v = np.clip(-z / 1.22, 0, 1); return tone(len(x), (.48, .38, .38), .8 * ss(np.sin(along(x) * tau * n + .5 * np.sin(v * 4 + g)), -.35, .95) + .15 * ss(noise(x, y, z, 26), 0, 1))
        c.P(lambda x, y, z: np.maximum(f(x, y, z), -1.150 - z), ('red:Curtain', dye), (min(X0, X0 + g * W_) - .02, max(X0, X0 + g * W_) + .02, -.075, .075, -1.16, -.04), .002)
        c.P(lambda x, y, z: np.maximum(f(x, y, z), z + 1.150), ('red:CurtainD', dye), (min(X0, X0 + g * W_) - .02, max(X0, X0 + g * W_) + .02, -.080, .080, -1.25, -1.14), .002)
        for k in range(6):   # the tabs
            x = X0 + g * W_ * (k + .5) / 6; c.P(lambda a, b, d, x=x: smax(np.maximum(np.abs(np.hypot(b, np.maximum(d, 0) + np.minimum(d + .085, 0)) - .024) - .006, -.105 - d), np.abs(a - x) - .034, .006), ('red:Curtain', mottle(20, .2)), (x - .045, x + .045, -.036, .036, -.11, .036), .002)
    piece('beds', side_.lower(), 4200, [('Decor_curtains/' + side_, Matrix.Identity(4), None)], S=1.3, vox=.0030)(_)
    def _(c, g=g_):   # the tie, a plump cream cord with a knot, round the gathered cloth
        x = -g * .775; T_ = ('cream:Valance', mottle(40, .3)); c.P(lambda a, b, d: smax(np.abs(np.hypot((a - x) / .098, b / .066) - 1) * .066 - .011, np.abs(d + .74 + .12 * (a - x) * g) - .021, .010), T_, (x - .125, x + .125, -.09, .09, -.80, -.68), .003)
        c.ball((x + g * .02, -.078, -.742), (.022, .018, .022), T_)
        for h in (-1, 1): c.line([(x + g * .02, -.080, -.745), (x + g * .02 + h * .018, -.086, -.80), (x + g * .02 + h * .024, -.084, -.865 - .02 * h)], .0095, T_, .013)
    piece('beds', 'tie' + side_[-1], 700, [('Decor_curtains/Tie' + side_[-1], Matrix.Identity(4), None)], S=.8, vox=.0026)(_)

# 1.0's small things, resculpted part by part as clay_furniture.py does (what is glass or a printed picture stays as it was)
if opt('--set') == 'inside': clay_furniture.ROOTS = {'extras': ('Deco_corkboard', 'Deco_herbs', 'Deco_visitorShelf', 'Item_slowpot', 'Up_firedogs'), 'decor': ('Decor_candleL', 'Decor_candleM', 'Decor_candleS')}
BEDS = ('Item_bed', 'Item_cot', 'Prop_loft', 'Item_bench', 'Decor_curtains')   # clay_beds.glb; the rest is clay_inside.glb
def pieces_of(room): return {k: v for k, v in _ALL.items() if k not in _shell and v[5][0][0].startswith(BEDS) == (room == 'beds')}

def sheet(nodes, path, cols=4, px=460):
    """A look without baking: each root by itself from its front, three quarters on, in one picture."""
    from mathutils import Vector
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'VERTEX'; sh.show_cavity = True; sc.render.resolution_x = sc.render.resolution_y = px; sc.view_settings.view_transform = 'Standard'
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'; cam.data.clip_end = 60; roots = {}
    for n, obs in nodes.items(): roots.setdefault(n.split('/')[0], []).extend(obs)
    every = [o for q in roots.values() for o in q]; tiles = []; bpy.context.view_layer.update()
    for r, obs in roots.items():
        for o in every: o.hide_render = o not in obs
        P = np.concatenate([np.array([v.co for v in o.data.vertices][::7]) for o in obs]); lo, hi = P.min(0), P.max(0); mid = Vector((lo + hi) / 2)
        d = {'Item_shelf': (.9, -.35, .25), 'Item_bed': (-.8, -.45, .45), 'Prop_loft': (-.8, -.5, .45), 'In_counter': (.75, -.7, .6), 'Item_bench': (-.4, .85, .45), 'Item_cot': (.8, -.5, .5)}.get(r, (.45, -.85, .5)); cam.location = mid + Vector(d).normalized() * 12; cam.rotation_euler = (-Vector(d)).to_track_quat('-Z', 'Y').to_euler(); cam.data.ortho_scale = float(np.linalg.norm(hi - lo)) * .95
        f = path + '_' + r + '.png'; sc.render.filepath = f; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(f); a = np.empty(px * px * 4, np.float32); im.pixels.foreach_get(a); tiles.append(a.reshape(px, px, 4)); print('tile', len(tiles), r, np.round(hi - lo, 2))
    while len(tiles) % cols: tiles.append(np.ones((px, px, 4), np.float32) * .2)
    rows = [np.concatenate(tiles[i:i + cols], 1) for i in range(0, len(tiles), cols)][::-1]; A_ = np.concatenate(rows, 0); im = bpy.data.images.new('sheet', A_.shape[1], A_.shape[0]); im.pixels.foreach_set(A_.ravel()); im.filepath_raw = path + '.png'; im.file_format = 'PNG'; im.save()
