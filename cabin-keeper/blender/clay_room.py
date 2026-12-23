"""
What the clay shop interiors have in common: a Room (wainscot, plaster, ceiling, floor, window boards on a Shop) and furniture
used in more than one of them. The bakery, The Scoop, the hardware and record stores, the post office and the gas station.
Metres, Blender's axes, the shop's own space (front wall at y 0, z 0 the ground); a piece is built facing -Y.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *
from build_diner_inside import ROOM as DINER, tuft, bow
from build_cafe_inside import ROOM as CAFE
def made(room, name): return room.pieces[name][0]   # another shop's piece, to sculpt again here
OAK, OAK2, PINE, PINE2, INK, CHROME, STEEL, STEEL2 = 0x8A5C3A, 0x5E3A22, 0xB4875A, 0x80582F, 0x3A3632, 0xD5DBDE, 0xB4BCC2, 0x7E878E

class Room:
    """A room x -IX..IX, y Y0..Y1, z FL..CH; holes: openings in its front wall (x0, x1, z0, z1); sides: in a side wall (-1 left, 1 right, y0, y1, z0, z1)."""
    def __init__(s, shop, IX, Y0, Y1, FL, CH, holes, sides=()): s.sides, s.shop, s.IX, s.Y0, s.Y1, s.FL, s.CH, s.holes = sides, shop, IX, Y0, Y1, FL, CH, holes; s.S = max(2 * IX, Y1 - Y0) * .92
    def inn(s, x, y): return np.minimum(s.IX - np.abs(x), np.minimum(y - s.Y0, s.Y1 - y))                    # how far in from the walls
    def run(s, x, y): return np.where(s.IX - np.abs(x) < np.minimum(y - s.Y0, s.Y1 - y), y, x)              # metres along the nearest wall
    def cut(s, x, y, z, m=0):   # + inside an opening
        q = lambda u, a, b, z0, z1: np.minimum(np.minimum(u - a + m, b + m - u), np.minimum(z - z0 + m, z1 + m - z))
        return np.maximum.reduce([np.minimum(q(x, *h), s.Y0 + .6 - y) for h in s.holes] + [np.minimum(q(y, *h), g * x - s.IX + .6) for g, *h in s.sides])
    def box(s, z0, z1): return (-s.IX - .05, s.IX + .05, s.Y0 - .05, s.Y1 + .05, z0, z1)
    def skin(s, name, z0, z1, relief, col, tris, hide=None):
        """The four walls from z0 to z1, relief(along, z) metres thick, colour col(along, z)."""
        @s.shop.piece(name, s.S, tris, (0, 0, 0, 0), vox=.0024, hide=lambda x, y, z, n: (s.inn(x, y) < .004) | (hide(x, y, z) if hide else False))
        def _(c): c.P(lambda x, y, z: smax(smax(np.abs(s.inn(x, y)) - relief(s.run(x, y), z), np.maximum(z0 - z, z - z1), .008), s.cut(x, y, z), .008), lambda x, y, z: col(s.run(x, y), z), s.box(z0 - .01, z1 + .01), .004)
    def band(s, c, z, h, t, col, m=.02): c.P(lambda x, y, zz: smax(smax(s.inn(x, y) - t, np.abs(zz - z) - h, min(h, t) * .8), s.cut(x, y, zz, m), .012), col, s.box(z - h - .02, z + h + .02), .008)   # a moulding along the walls
    def bead(s, a, b, h=1.0, w=.115, tris=9000, hide=None):   # fat beadboard
        j = lambda u: np.abs(u / w % 1 - .5) * w
        s.skin('wains', s.FL, s.FL + h, lambda u, z: .030 - .016 * (1 - ss(w / 2 - j(u), .002, .014)), rows(lambda u, z: mix(mix(paint(len(u), a), b, .30 * hash2(np.floor(u / w), 3)), b, .8 * (1 - ss(w / 2 - j(u), .002, .012))), 0, w, True), tris, hide)
    def brick(s, name, z0, z1, a, b, w=.22, h=.11, g=0xB8B2A4, tris=9000, hide=None):   # fat glazed tiles, or painted block
        def q(u, z): r = np.floor((z - z0) / h); return np.minimum(w / 2 - np.abs((u / w + .5 * r) % 1 - .5) * w, h / 2 - np.abs((z - z0) / h % 1 - .5) * h), r
        s.skin(name, z0, z1, lambda u, z: .022 + .012 * ss(q(u, z)[0], .003, .016), lambda u, z: mix(mix(paint(len(u), a), b, .4 * hash2(np.floor(u / w + .5 * q(u, z)[1]), q(u, z)[1])), g, 1 - ss(q(u, z)[0], .003, .009)), tris, hide)
    def plaster(s, z0, a, b, tris=6000, hide=None): s.skin('plaster', z0, s.CH, lambda u, z: np.maximum(.016 + .005 * noise(u, z * 0, z, 3), .011), lambda u, z: mix(paint(len(u), a), b, .45 * ss(noise(u, z * 0, z, 2.4), -.1, 1)), tris, hide)
    def rails(s, *R, tris=3600, hide=None):   # R: (z, half height, how far it stands out, colour[, how clear of the openings])
        @s.shop.piece('rails', s.S, tris, (0, 0, 0, 0), vox=.0025, hide=lambda x, y, z, n: (s.inn(x, y) < .004) | (hide(x, y, z) if hide else False))
        def _(c): [s.band(c, *q) for q in R]
    def casings(s, col, t=.10, sill=True, skip=()):   # boards round the windows and the door, inside
        @s.shop.piece('casings', s.S * .8, 1500 + 500 * len(s.holes), (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: s.inn(x, y) < -.005)
        def _(c):
            y = s.Y0 + .022
            for i, (a, b, z0, z1) in enumerate(s.holes):
                if i in skip: continue
                floor = z0 < s.FL + .1; z = s.FL if floor else z0
                for x in (a - t / 2 + .005, b + t / 2 - .005): c.box((x, y, z - (0 if floor else .02)), (t, .075, z1 - z + .04), col, .025)
                c.box(((a + b) / 2, y, z1 - .005), (b - a + 2 * t + .03, .09, t + .02), col, .03)
                if sill and not floor: c.box(((a + b) / 2, s.Y0 + .05, z0 - .055), (b - a + 2 * t + .08, .17, .06), col, .025)
            for g, a, b, z0, z1 in s.sides:
                x = g * (s.IX - .022); [c.box((x, y_, z0 - .02), (.075, t, z1 - z0 + .04), col, .025) for y_ in (a - t / 2 + .005, b + t / 2 - .005)]; c.box((x, (a + b) / 2, z1 - .005), (.09, b - a + 2 * t + .03, t + .02), col, .03); c.box((g * (s.IX - .05), (a + b) / 2, z0 - .055), (.17, b - a + 2 * t + .08, .06), col, .025)
    def ceiling(s, a, b, w=.30, tris=2600):   # painted boards
        @s.shop.piece('ceiling', s.S, tris, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: n[:, 2] > .3)
        def _(c): c.P(lambda x, y, z: np.maximum(-s.inn(x, y), np.abs(z - s.CH + .008) - .016 - .012 * ss(w / 2 - np.abs(x / w % 1 - .5) * w, .003, .014)), lambda x, y, z: rows(lambda u, v: mix(mix(paint(len(u), a), b, .35 * hash2(np.floor(u / w), 5)), b, 1 - ss(w / 2 - np.abs(u / w % 1 - .5) * w, .003, .012)), 0, w, True)(x, y), s.box(s.CH - .05, s.CH + .02), .004)
    def beams(s, ys, a=0x7A5234, b=0x4E3320, w=.16, h=.17):
        @s.shop.piece('beam', 2 * s.IX * .7, 800, *[(0, y, s.CH - h + .005, 0) for y in ys], vox=.0028, hide=lambda x, y, z, n: n[:, 2] > .6)
        def _(c): c.box((0, 0, 0), (2 * s.IX, w, h), grain(a, b, 0, 22, .6), .035, .01, .002)
    def checker(s, a, a2, b, b2, ts=.36):   # two colours tile by tile, each turned and picked at random
        nx, ny = round(2 * s.IX / ts), round((s.Y1 - s.Y0) / ts); w, h = 2 * s.IX / nx, (s.Y1 - s.Y0) / ny; rng = np.random.default_rng(4); P = {k: [] for k in ('a0', 'a1', 'b0', 'b1')}
        for i in range(nx):
            for j in range(ny): P['ab'[(i + j) % 2] + str(rng.integers(2))].append((-s.IX + (i + .5) * w, s.Y0 + (j + .5) * h, s.FL - .012, 180 * int(rng.integers(2))))
        for k, pl in P.items():
            col, dark = (a, a2) if k[0] == 'a' else (b, b2); f = 3.7 * int(k[1])
            def _(c, col=col, dark=dark, f=f): c.P(lambda x, y, z: rbox(x, y, z, (0, 0, 0), (w / 2 - .004, h / 2 - .004, .014), .009) + .0014 * noise(x + f, y, z, 12), lambda x, y, z: mix(paint(len(x), col), dark, .5 * ss(noise(x + f, y - f, z, 9), -.2, 1)), (-w / 2, w / 2, -h / 2, h / 2, -.017, .017))
            s.shop.piece('tile_' + k, 2.4, 40, *pl, hide=lambda x, y, z, n: n[:, 2] < .1)(_)
        s.under()
    def planks(s, hues, dark, rows=None, n=4, pre=''):   # n whole boards end to end
        rows = rows or round(2 * s.IX / .20); w, L = 2 * s.IX / rows, (s.Y1 - s.Y0) / n; rng = np.random.default_rng(6); P = {(k, i): [] for k in 'fh' for i in range(3)}
        for r in range(rows):
            y = s.Y0
            for k in ('f' * n, 'h' + 'f' * (n - 1) + 'h', 'fh' + 'f' * (n - 2) + 'h')[r % 3]: l = L if k == 'f' else L / 2; P[k, int(rng.integers(3))].append((-s.IX + (r + .5) * w, y + l / 2, s.FL - .012, 180 * int(rng.integers(2)))); y += l
        for (k, i), pl in P.items():
            def _(c, l=L if k == 'f' else L / 2, h=hues[i], e=i * 3.7): g = grain(h, dark, 1, 60, .35); c.P(lambda x, y, z: rbox(x, y, z, (0, 0, 0), (w / 2 - .003, l / 2 - .003, .014), .010) + .0014 * noise(x + e, y, z, 13), lambda x, y, z: woody(g(x + e, y + e, z), y + e, x + e, z * 0), (-w / 2, w / 2, -l / 2, l / 2, -.017, .017))
            if pl: s.shop.piece('%splank_%s%d' % (pre, k, i), 2.6, 60, *pl, hide=lambda x, y, z, n: n[:, 2] < .1)(_)
        s.under(pre)
    def under(s, pre=''):   # what shows between the tiles or planks
        @s.shop.piece(pre + 'under', s.S * 1.1, 40, (0, 0, 0, 0), vox=.0026, hide=lambda x, y, z, n: n[:, 2] < .5)
        def _(c): c.box((0, (s.Y0 + s.Y1) / 2, s.FL - .072), (2 * s.IX + .06, s.Y1 - s.Y0 + .06, .053), 0x4A3A30, .01)
    def floor(s): return (0, (s.Y0 + s.Y1) / 2, s.FL - .03, 2 * s.IX, s.Y1 - s.Y0, .03)                      # for solids()

# ---------------------------------------------------------------- big rooms (the church, the town hall): walls in lengths, set side by side
def ptd(u, z, a, h):   # < 0 inside a pointed opening: half width a, z up from its spring, h its point's rise
    c = (h * h - a * a) / (2 * a); return np.where(z > 0, np.hypot(np.abs(u) + c, np.maximum(z, 0)) - a - c, np.abs(u) - a)
def beading(c, L, z0, h, a, b, w=.16, cut=None):   # L metres of fat beadboard on a wall at y 0, its cap rail and skirting
    n = max(1, round(L / w)); w = L / n; j = lambda x: w / 2 - np.abs(((x + L / 2) / w) % 1 - .5) * w; no = lambda x, z: cut(x, z) if cut else -9
    c.P(lambda x, y, z: np.maximum(np.maximum(np.maximum(np.maximum(-y - .032 + .016 * (1 - ss(j(x), .002, .014)), y - .07), np.abs(x) - L / 2), np.maximum(z0 - z, z - z0 - h)), no(x, z)), lambda x, y, z: rows(lambda u, v: mix(mix(paint(len(u), a), b, .35 * hash2(np.floor((u + L / 2) / w), 3)), b, .8 * (1 - ss(j(u), .002, .012))), -L / 2, w, True)(x, z), (-L / 2, L / 2, -.04, .08, z0, z0 + h), .004)
    for z, t, o in ((z0 + h - .03, .035, .075), (z0 + .08, .08, .055)): c.P(lambda x, y, zz, z=z, t=t, o=o: np.maximum(np.maximum(soft([np.abs(y) - o + .015, np.abs(zz - z) - t + .015], .015), np.abs(x) - L / 2), no(x, zz)), wood(a, b, 5, .5), (-L / 2, L / 2, -o - .01, .02, z - t - .01, z + t + .01), .006)
def plastering(c, L, z0, z1, a, b, cut=None, seam=True):   # L metres of lumpy plaster; the lumps die away at its ends so lengths meet
    e = lambda x: ss(L / 2 - np.abs(x), 0, .35) if seam else 1
    c.P(lambda x, y, z: np.maximum(np.maximum(np.maximum(np.maximum(-y - .017 - .005 * noise(x, y * 0, z, 3) * e(x), y - .07), np.abs(x) - L / 2), np.maximum(z0 - z, z - z1)), cut(x, z) if cut else -9), lambda x, y, z: mix(paint(len(x), a), b, .45 * ss(noise(x, y * 0, z, 2.4), -.1, 1) * e(x)), (-L / 2, L / 2, -.035, .08, z0, z1), .004)

# ---------------------------------------------------------------- furniture and fittings
def panels(c, x0, x1, n, y, z0, h, a, b, face=-1, t=.05):   # raised panels in a row on a counter's face
    w = (x1 - x0) / n; g = wood(a, b, 7, .4)
    for i in range(n): x = x0 + (i + .5) * w; c.box((x, y, z0), (w - .05, t, h), g, .02, .006); c.box((x, y + face * .018, z0 + .07), (w - .19, t, h - .14), g, .022, .005)
def shelves(c, L, dep, zs, H, posts, a=OAK, a2=OAK2, back=None, top=True):
    """Shelves lying along X, open to -Y, their middle on the origin; each top at a z of zs."""
    o = lambda ax: grain(a, a2, ax, 30, .5); c.box((0, dep / 2 - .02, 0), (L - .02, .035, H), back if back is not None else grain(a, a2, 0, 18, .75), .012)
    for z in zs: c.box((0, 0, z - .036), (L - .03, dep, .036), o(0), .014, .006)
    for x in (np.linspace(-L / 2 + .025, L / 2 - .025, posts) if isinstance(posts, int) else posts): c.box((x, 0, 0), (.05, dep + .01, H), o(2), .018, .008)
    if top: c.box((0, -.012, H - .012), (L + .06, dep + .045, .05), o(0), .022, .008)
def case_frame(c, w, d, h, a, a2):   # a glass counter case's frame on z 0; its panes are case_glass
    g = wood(a, a2, 12, .4)
    for x in (-w / 2 + .02, w / 2 - .02):
        for y in (-d / 2 + .02, d / 2 - .02): c.box((x, y, 0), (.045, .045, h), g, .014)
        c.box((x, 0, h - .03), (.05, d, .045), g, .016)
    for y in (-d / 2 + .02, d / 2 - .02): c.box((0, y, h - .03), (w, .05, .045), g, .016)
def panes(x, y, z, w, d, h): return [(x, y - d / 2 + .015, z, w - .06, .006, h), (x - w / 2 + .015, y, z, .006, d - .06, h), (x + w / 2 - .015, y, z, .006, d - .06, h), (x, y, z + h, w - .06, d - .06, .006)]   # front, sides, top
def frame(c, w, h, col, a=OAK, a2=OAK2):   # a picture's frame hung on a wall behind it (y 0), its middle on the origin
    g = grain(a, a2, 0, 40, .5); c.box((0, -.012, -h / 2 + .02), (w - .04, .02, h - .04), col, .004)
    for z in (-h / 2, h / 2 - .045): c.box((0, -.02, z), (w, .045, .045), g, .014)
    for x in (-w / 2 + .022, w / 2 - .022): c.box((x, -.02, -h / 2), (.045, .045, h), g, .014)
def hungboard(c, w, h, lines, col=0x303634, a=OAK, a2=OAK2):
    """A lettered board. lines: (text, x, z, size, colour); x, z from its middle."""
    frame(c, w, h, lambda x, y, z: mix(paint(len(x), col), 0x8A8A80, .18 * ss(noise(x, y, z, 8), 0, 1)), a, a2)
    for t, x, z, s, q in lines: c.text(t, (x, -.020, z), s, q, max(.006, s * .09))
def clock(c, r, rim, face=CREAM, hands=INK, at=(10, 9)):
    c.P(lambda x, y, z: soft([np.hypot(x, z) - r, np.abs(y + .03) - .028], .008), face, (-r - .02, r + .02, -.07, .01, -r - .02, r + .02), .003); c.torus((0, -.055, 0), r, r * .13, rim, axis=1)
    for i in range(12): t = i * tau / 12; c.ball((r * .76 * math.sin(t), -.068, r * .76 * math.cos(t)), (r * .055, .006, r * .055), hands)
    for t, l, w in ((at[0] * tau / 12 + at[1] * tau / 144, .48, .055), (at[1] * tau / 12, .68, .04)): c.rod((0, -.070, 0), (r * l * math.sin(t), -.070, r * l * math.cos(t)), r * w, hands)
    c.ball((0, -.074, 0), r * .08, rim)
def pendant(c, L, shade_, inside=CREAM):   # an enamel shade on a cord, z 0 the ceiling; its bulb hangs at (0, 0, -L - .11)
    c.lathe([(0, -.05), (.05, -.05), (.06, 0), (0, 0)], IRON, r=.008); c.rod((0, 0, -.03), (0, 0, -L), .009, IRON); c.lathe([(.0, -L - .045), (.035, -L - .045), (.035, -L + .02), (0, -L + .02)], BRASS, r=.008)
    c.P(lambda x, y, z: smax(np.abs(np.hypot(x, y) - (.045 + .165 * np.clip((-L - .03 - z) / .10, 0, 1) ** .8)) - .009, np.abs(z + L + .08) - .055, .006), lambda x, y, z: np.where((np.hypot(x, y) < .045 + .165 * np.clip((-L - .03 - z) / .10, 0, 1) ** .8)[:, None], rgb(inside), rgb(shade_)), (-.24, .24, -.24, .24, -L - .15, -L - .02), .003); c.torus((0, 0, -L - .133), .212, .011, shade_)
def disc_light(c, r, rim=CHROME): c.lathe([(0, -.045), (r * .86, -.045), (r, -.035), (r, 0), (0, 0)], rim, r=.012)       # a round ceiling light's rim; its glass is a ball at z -.05
def carton(c, w, d, h, col=0xC39A66, tape=0x9C7440, ink=0x5A4432, mark=0):   # a cardboard box, taped shut
    c.box((0, 0, 0), (w, d, h), shade(col, 0x8E6A3E, 12, .4), .010, .003, .003); c.box((0, 0, h - .004), (w + .004, .045, .008), tape, .003); [c.box((g * w / 2, 0, h - .07), (.007, .045, .072), tape, .002) for g in (-1, 1)]
    if mark == 0: c.box((-w * .16, -d / 2, h * .52), (w * .36, .007, h * .15), ink, .002); c.box((-w * .16, -d / 2, h * .34), (w * .26, .007, h * .06), ink, .002)
    else: c.box((0, -d / 2, h * .28), (w * .66, .008, h * .46), CREAM, .004); c.box((0, -d / 2 - .004, h * .46), (w * .50, .008, h * .11), mark, .002)
def crate(c, w, d, h, a=PINE, a2=PINE2, n=3):   # slatted, open on top, its floor at z .03
    g = grain(a, a2, 0, 50, .5); c.box((0, 0, 0), (w - .02, d - .02, .03), g, .008)
    for k in range(n):
        z, t = k * h / n + .008, h / n - .014
        for y in (-d / 2, d / 2): c.box((0, y, z), (w, .022, t), g, .008)
        for x in (-w / 2, w / 2): c.box((x, 0, z), (.022, d, t), g, .008)
    for x in (-w / 2 + .03, w / 2 - .03):
        for y in (-d / 2 + .022, d / 2 - .022): c.box((x, y, .01), (.035, .035, h - .02), g, .008)
def loaf(c, kind):   # bread, lying on z 0
    if kind == 'boule': c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, .035), (.115, .105, .072)), -z, .012) + .005 * bump(np.abs(x + y * .3), 0, .006) + .005 * bump(np.abs(y - x * .3), 0, .006), lambda x, y, z: mix(mix(paint(len(x), 0xCB8A42), 0x8E5226, .5 * ss(noise(x, y, z, 22), 0, 1)), 0xF0D8A8, .8 * np.maximum(bump(x + y * .3, 0, .010), bump(y - x * .3, 0, .010)) * ss(z, .05, .09)), (-.13, .13, -.12, .12, -.005, .115), .004)
    elif kind == 'tin': c.box((0, 0, 0), (.12, .24, .085), wood(0xB87434, 0x8E5226, 18, .5), .02); c.P(lambda x, y, z: ell(x, y, z, (0, 0, .085), (.075, .130, .050)), wood(0xD9A057, 0xA86A2C, 22, .5), (-.08, .08, -.135, .135, .04, .14), .02)
    else:
        for k in range(3):
            x = (k - 1) * .062; c.P(lambda X, Y, Z, x=x: ell(X, Y, Z, (x, 0, .035), (.032, .185, .034)) - .004 * np.maximum(0, np.sin((Y + X) * 75)), lambda X, Y, Z: mix(paint(len(X), 0xE2B064), 0xB4712C, .7 * ss(np.sin((Y + X) * 75), -.6, .6)), (x - .04, x + .04, -.195, .195, 0, .075), .003)
def record(c, r, label, vinyl=0x1C1A1E, th=.007):   # standing against y 0, its middle on the origin
    c.P(lambda x, y, z: np.maximum(np.hypot(x, z) - r, np.abs(y + th / 2) - th / 2 - .0012 * np.sin(np.hypot(x, z) * 500)), lambda x, y, z: mix(paint(len(x), vinyl), 0x6A6670, .35 * ss(np.sin(np.hypot(x, z) * 500), .2, 1)), (-r, r, -th - .003, .003, -r, r), .002); c.P(lambda x, y, z: np.maximum(np.hypot(x, z) - r * .34, np.abs(y + th) - .004), label, (-r * .36, r * .36, -th - .006, 0, -r * .36, r * .36), .002); c.ball((0, -th - .003, 0), .006, INK)
def fill(out, goods, rng, at, along, L, yaw, room, like=None, gap=.010):
    """One bay of a shelf filled with runs of one thing. goods: name -> (width, height); out: name -> places (added to)."""
    t, last = .01, None
    for _ in range(40):
        n = [m for m in goods if m != last and goods[m][1] < room and (like is None or m.startswith(like))]; n = n[int(rng.integers(len(n)))]; last = n; w, h = goods[n]
        for k in range(int(rng.integers(1, 5))):
            if t + w > L: return
            p = (at[0] + along[0] * (t + w / 2), at[1] + along[1] * (t + w / 2)); out.setdefault(n, []).append((*p, at[2], yaw + rng.uniform(-6, 6)))
            if 2 * h < room and n.startswith(('tin', 'small')) and rng.random() < .5: out[n].append((*p, at[2] + h - .002, yaw + rng.uniform(-14, 14)))
            t += w + gap
        t += rng.uniform(.0, .05)
