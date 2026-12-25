"""
What the seven east side buildings share (east_shops.py has their measurements): tiled, bricked and boarded walls, glass doors, flat and gabled roofs,
light bulbs, posters, vehicles, and plain furniture. On top of clay_front.py and clay_room.py.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_room import *
from east_shops import EAST, T
BLACK, WHITE, RED, RED2, YEL, LEATHER, LEATHER2 = 0x26242A, 0xF1EDE2, 0xB9372F, 0x7E231F, 0xE9B53E, 0x7A3B2A, 0x51241A
def oak(ax=0, a=OAK, b=OAK2): return grain(a, b, ax, 40, .5)
def outside(key):   # its measurements, its Shop, its walls
    E = EAST[key]; return E, Shop(E.name + 'Out'), Walls(E.w / 2, E.d, [(a, b, z0 - (.3 if z0 <= E.FL else 0), z1) for a, b, z0, z1 in (*E.panes, *E.gaps, E.door)])
def inside(key):
    E = EAST[key]; s = Shop(E.name + 'In'); return E, s, Room(s, E.w / 2 - T, T, E.d - T, E.FL, E.CH, [(a, b, z0 - (.3 if z0 <= E.FL else 0), z1) for a, b, z0, z1 in (*E.panes, *E.gaps, E.door)])
def swing(E): x0, x1, _, z1 = E.door; F = E.FL; return ((x0 + .01, T / 2, F), (x0 + .13, T / 2 - .008, F + .30), (x1 - .13, T / 2 + .008, z1 - .15), (x0 + .02, T / 2 - .04, F), (x1 - .02, T / 2 + .04, z1 - .02))
def at_door(E): return ((E.door[0] + E.door[1]) / 2, T / 2, E.FL, 0)

# ---------------------------------------------------------------- walls
def coursed(cols, mortar, bw, bh, z0=0, bond=.5, out=.03, gap=.016, var=.014):   # (relief, colour) of bricks or tiles for Walls.skin and Room.skin
    def cell(u, z): r = np.floor((z - z0) / bh); q = u / bw + bond * (r % 2); return q, r, hash2(np.floor(q), r + 7)
    def edge(u, z): q, r, h = cell(u, z); return np.minimum((.5 - np.abs(q % 1 - .5)) * bw, (.5 - np.abs((z - z0) / bh - r - .5)) * bh)
    return (lambda u, z: .024 + (out + var * cell(u, z)[2]) * ss(edge(u, z), gap * .3, gap * 1.4)), (lambda u, z: mix(pick(cols, cell(u, z)[2]), mortar, 1 - ss(edge(u, z), gap * .35, gap)))
def tiled(c, x0, x1, z0, z1, out, a, b, ts=.40, top=None):   # glazed squares on a slab standing `out` from the wall
    t = top or (lambda x: z1 + 0 * x); w = (x1 - x0) / max(1, round((x1 - x0) / ts)); e = lambda x, z: np.minimum((.5 - np.abs(((x - x0) / w) % 1 - .5)) * w, (.5 - np.abs(((z - z0) / ts) % 1 - .5)) * ts)
    c.P(lambda x, y, z: smax(np.maximum(np.maximum(-y - out + .016 * (1 - ss(e(x, z), .004, .024)), y - .06), np.maximum(x0 - x, x - x1)), np.maximum(z0 - z, z - t(x)), .02),
        lambda x, y, z: mix(mix(paint(len(x), a), b, .75 * hash2(np.floor((x - x0) / w), np.floor((z - z0) / ts) + 3)), mixhex(b, .62), 1 - ss(e(x, z), .006, .016)), (x0, x1, -out - .01, .07, z0, z1 + .02), .004)
def flat_roof(shop, E, trim, y0=.28, snow=.24):
    X, D, RF = E.w / 2, E.d, E.RF
    @shop.piece('roof', max(E.w, D) * .9, 2600, (0, 0, 0, 0), vox=.003)
    def _(c):
        c.box((0, D / 2 + .1, RF - .10), (2 * X - .1, D - .3, .16), 0x4A4440, .03); snowcap(c, -X + .1, X - .1, y0, D - .08, RF + .03, snow, .10, .05, 1.4)
        for g in (-1, 1): c.box((g * (X - .02), D / 2 + .1, RF - .06), (.18, D, .26), trim, .04); snowcap(c, g * X - .10, g * X + .10, .35, D, RF + .17, .10, .05, .015, 5)
        c.box((0, D - .02, RF - .06), (2 * X, .18, .26), trim, .04); icicles(c, -X + .2, X - .2, D + .07, RF - .04, .42, .10, .32, .036, 9)
def gable_roof(shop, E, pitch, cols=SHINGLE, ov=.45, bare=.34):
    """Two shingled slopes, the ridge running front to back; returns the wall's top as a function of x, and the ridge's height."""
    X, D = E.w / 2, E.d; p = math.radians(pitch); L = (X + ov) / math.cos(p); rise = X * math.tan(p)
    for g in (-1, 1):
        m = g * (X + ov) / 2
        @shop.piece('slope%d' % (g > 0), 7, 5200, (m, D / 2, E.RF + rise / 2 - ov * math.tan(p) / 2 + .10, -90 if g < 0 else 90), vox=.0027)
        def _(c, g=g):
            with c.at((0, 0, 0), ax=pitch): slope(c, D / 2 + ov, L, bare, cols)
    @shop.piece('ridge', 7, 700, (0, 0, 0, 0))
    def _(c): c.rod((0, .1 - ov, E.RF + rise + .20), (0, D + ov - .1, E.RF + rise + .20), .13, snowy, k=.12)
    return (lambda x, y: np.where((y < .1) | (y > D - .1), E.RF + (X - np.abs(x)) * math.tan(p) - .02, E.RF)), E.RF + rise

# ---------------------------------------------------------------- doors, windows, lights, signs
def leaf(c, w, h, col, kick=None, pull=CHROME):   # a glass door, its bottom middle on the origin; build() hangs it
    for g in (-1, 1): c.box((g * (w / 2 - .065), 0, .005), (.13, .062, h - .005), col, .02)
    c.box((0, 0, .005), (w - .02, .06, .29), kick or col, .02); c.box((0, 0, h - .14), (w - .02, .06, .14), col, .02)
    for y in (-1, 1): c.rod((w / 2 - .075, y * .075, .90), (w / 2 - .075, y * .075, 1.35), .016, pull); [c.rod((w / 2 - .075, y * .03, z), (w / 2 - .075, y * .075, z), .012, pull) for z in (.95, 1.30)]
def door(shop, E, col, kick=None, pull=CHROME): shop.piece('door', 2.3, 2200, at_door(E), vox=.0026)(lambda c: leaf(c, E.door[1] - E.door[0] - .03, E.door[3] - E.FL - .025, col, kick, pull))
def frames(c, holes, col, t=.09, y=.09, d=.20):   # a slim metal or wood frame round each opening
    for a, b, z0, z1 in holes:
        for x in (a, b): c.box((x, y, z0), (t, d, z1 - z0 + t / 2), col, .02)
        c.box(((a + b) / 2, y, z1 - t / 2), (b - a + t, d, t), col, .02)
        if z0 > .2: c.box(((a + b) / 2, y, z0 - t / 2), (b - a + t, d + .06, t), col, .02)
def bulb(c, r=.050): c.ball((0, 0, 0), (r, r, r), 0)
def ring_of(w, h, step):   # points round a w x h rectangle, evenly, in order: the running lights
    n, m = max(2, round(w / step)), max(2, round(h / step)); return [(-w / 2 + w * i / n, h / 2) for i in range(n)] + [(w / 2, h / 2 - h * i / m) for i in range(m)] + [(w / 2 - w * i / n, -h / 2) for i in range(n)] + [(-w / 2, -h / 2 + h * i / m) for i in range(m)]
def on_wall(P, x, y, z, yaw):   # those points on a board standing at (x, y, z), turned yaw
    a = math.radians(yaw); return [(x + u * math.cos(a), y + u * math.sin(a), z + v, yaw) for u, v in P]
def label(c, w, h, bg, lines, edge=None, t=.05, r=.03):   # a painted board, its middle on the origin. lines: (words, x, z, size, colour[, font])
    if edge is not None: c.box((0, .005, -h / 2 - .05), (w + .10, t, h + .10), edge, r)
    c.box((0, -.02, -h / 2), (w, t, h), bg, r * .8)
    for q in lines: c.text(q[0], (q[1], -.02 - t / 2, q[2]), q[3], q[4], max(.007, q[3] * .08), *q[5:])
def tube_lights(shop, E, name, places, L=2.4, power=2.2, col=0xF6F0E2):
    shop.piece('tubes', 2.6, 600, *places)(lambda c: (c.box((0, 0, -.055), (L, .28, .06), WHITE, .02), [c.box((x, 0, -.10), (.05, .24, .07), WHITE, .015) for x in (-L / 2 + .03, L / 2 - .03)]))
    shop.glows(name, col, power, 2.6, 260, *places)(lambda c: [c.rod((-L / 2 + .06, y, -.082), (L / 2 - .06, y, -.082), .026, 0) for y in (-.065, .065)])
def globes(shop, name, places, L=.55, col=0xFFE2B0, power=1.8, rim=BRASS):
    shop.piece('globes', 1.6, 420, *places)(lambda c: (c.lathe([(0, -.05), (.07, -.05), (.08, 0), (0, 0)], rim, r=.008), c.rod((0, 0, -.03), (0, 0, -L), .011, rim), c.lathe([(0, -L - .05), (.07, -L - .05), (.05, -L), (0, -L)], rim, r=.008)))
    shop.glows(name, col, power, 1.6, 200, *places)(lambda c: c.ball((0, 0, -L - .16), (.14, .14, .135), 0))

# ---------------------------------------------------------------- walls inside, thick enough for a room this size
def room_walls(R, wa, wb_, pa, pb, h=1.0, board=.16, t=.026, tris=(8000, 7000), rail=None):
    j = lambda u: np.abs(u / board % 1 - .5) * board
    R.skin('wains', R.FL, R.FL + h, lambda u, z: t + .014 - .016 * (1 - ss(board / 2 - j(u), .002, .016)), rows(lambda u, z: mix(mix(paint(len(u), wa), wb_, .30 * hash2(np.floor(u / board), 3)), wb_, .8 * (1 - ss(board / 2 - j(u), .002, .012))), 0, board, True), tris[0])
    R.skin('plaster', R.FL + h - .02, R.CH, lambda u, z: t + .004 * noise(u, z * 0, z, 3), lambda u, z: mix(paint(len(u), pa), pb, .45 * ss(noise(u, z * 0, z, 2.4), -.1, 1)), tris[1])
    q = rail or wood(wa, wb_); R.rails((R.FL + h + .01, .035, .062, q), (R.FL + .07, .07, .052, q), (R.CH - .07, .06, .085, q))
def patterned(R, col, tx, ty, name='floor'):   # a floor of square carpet pieces about tx x ty, each with the same whole pattern: col(u, v) of it, u and v 0..1; each laps 1 cm over the next, or the ground shows between them
    nx, ny = max(1, round(2 * R.IX / tx)), max(1, round((R.Y1 - R.Y0) / ty)); w, h = 2 * R.IX / nx, (R.Y1 - R.Y0) / ny
    @R.shop.piece(name, max(w, h) * 1.05, 40, *[(-R.IX + (i + .5) * w, R.Y0 + (k + .5) * h, R.FL - .03, 0) for i in range(nx) for k in range(ny)], vox=.0024, hide=lambda x, y, z, n: n[:, 2] < .5)
    def _(c): c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - w / 2 - .01, np.abs(y) - h / 2 - .01), np.abs(z - .016) - .016), lambda x, y, z: col(np.clip(x / w + .5, 0, .9999), np.clip(y / h + .5, 0, .9999)), (-w / 2 - .01, w / 2 + .01, -h / 2 - .01, h / 2 + .01, 0, .032), .002)
def checks(a, b, ts, grout=0x8A7E70, g=.006):   # painted on a small thing (a mat); floors use Room.checker
    def col(x, y, z): k = (np.floor(x / ts) + np.floor(y / ts)) % 2; e = np.minimum(.5 - np.abs((x / ts) % 1 - .5), .5 - np.abs((y / ts) % 1 - .5)) * ts; h = hash2(np.floor(x / ts), np.floor(y / ts)); return mix(mix(mix(paint(len(x), a), b, k), grout, .16 * h + .10 * ss(noise(x, y, z, 5), 0, 1)), grout, .7 * (1 - ss(e, g * .4, g)))
    return col

# ---------------------------------------------------------------- posters (0.32 x 0.46, its middle on the origin; places give the size): build_records_inside.py's covers have the pictures
def poster(c, bg, art, title, sub, ink=CREAM):
    c.box((0, -.004, -.23), (.32, .012, .46), wood(bg, INK, 9, .12), .003); c.box((0, -.008, -.225), (.29, .010, .43), mixhex(bg, .82), .003); f = c.at((0, 0, .035)); f.__enter__(); art(c, -.018); f.__exit__()
    c.text(title, (0, -.014, -.115), .034 if len(title) < 9 else .025, ink, .005); c.text(sub, (0, -.014, -.165), .016, ink, .004); c.box((0, -.014, -.200), (.22, .006, .008), ink, .002)

# ---------------------------------------------------------------- furniture and creatures
def counter(c, w, d, h, body, body2, top, n=4, toe=IRON):   # its middle on the origin, panels to the customers
    c.box((0, 0, 0), (w - .06, d - .08, .10), toe, .02); c.box((0, 0, .08), (w, d, h - .13), wood(body, body2, 6, .4), .025); panels(c, -w / 2 + .05, w / 2 - .05, n, -d / 2 + .005, .16, h - .32, body, body2); c.box((0, -.02, h - .05), (w + .08, d + .10, .055), top, .022)
def desk(c, w=1.5, d=.72, a=OAK, b=OAK2):   # the chair's side at +Y
    g = grain(a, b, 0, 40, .5); c.box((0, 0, .70), (w, d, .05), g, .018); c.box((0, -d / 2 + .05, .12), (w - .10, .035, .58), g, .01)
    for s in (-1, 1):
        c.box((s * (w / 2 - .22), .02, .06), (.38, d - .10, .65), g, .018)
        for k in range(3): c.box((s * (w / 2 - .22), d / 2 - .035, .12 + k * .195), (.32, .04, .17), wood(a, b, 9, .4), .012); c.ball((s * (w / 2 - .22), d / 2 - .008, .205 + k * .195), .016, BRASS)
def office_chair(c, col=0x3C5A48):   # sits facing -Y
    for k in range(5): a = k * tau / 5; c.rod((0, 0, .09), (.26 * math.cos(a), .26 * math.sin(a), .05), .020, IRON); c.ball((.26 * math.cos(a), .26 * math.sin(a), .032), .030, BLACK)
    c.rod((0, 0, .08), (0, 0, .43), .028, STEEL2); c.box((0, 0, .42), (.46, .45, .09), col, .04); c.box((0, .21, .60), (.42, .08, .40), col, .04); c.rod((0, .20, .46), (0, .24, .66), .020, IRON)
def side_chair(c, col, legs=OAK2):   # a padded waiting-room chair, its back on +Y
    w = wood(legs, mixhex(legs, .7)); [c.rod((x, y, 0), (x * .95, y * .95, .42), .024, w) for x in (-.21, .21) for y in (-.2, .2)]; c.box((0, 0, .40), (.50, .48, .10), col, .04); c.box((0, .22, .54), (.48, .09, .42), col, .04)
    for x in (-.255, .255): c.rod((x, .2, .62), (x, -.18, .62), .022, w); c.rod((x, -.18, .62), (x * .85, -.2, .40), .020, w)
def telephone(c, col=BLACK): c.box((0, 0, 0), (.20, .19, .06), col, .025); c.lathe([(0, .05), (.07, .05), (.045, .10), (0, .10)], col, r=.008); c.torus((0, -.055, .080), .042, .010, CHROME); c.rod((-.11, .03, .125), (.11, .03, .125), .017, col); [c.ball((g * .11, .03, .112), (.032, .034, .026), col) for g in (-1, 1)]
def desk_lamp(c, col=0x3F6B4A): c.cyl((0, 0, 0), .075, .02, BRASS); c.rod((0, 0, .01), (0, 0, .30), .011, BRASS); c.lathe([(0, .38), (.03, .38), (.12, .27), (.11, .26), (.02, .34), (0, .34)], col, (0, -.03, 0), .006)
def cabinet(c, n=4, col=0x6E7B6E, w=.46, d=.56, h=1.32):   # filing drawers
    c.box((0, 0, 0), (w, d, h), wood(col, mixhex(col, .75), 5, .3), .02); k = h / n
    for i in range(n): c.box((0, -d / 2, i * k + .025), (w - .05, .03, k - .045), mixhex(col, 1.0), .012); c.rod((-.06, -d / 2 - .035, (i + .62) * k), (.06, -d / 2 - .035, (i + .62) * k), .012, CHROME); c.box((0, -d / 2 - .016, (i + .80) * k - .02), (.12, .008, .04), CREAM, .003)
def pot_plant(c, seed=2, r=.17, pcol=0xB4694A): c.lathe([(0, 0), (r * .8, 0), (r, r * 1.6), (0, r * 1.6)], wood(pcol, mixhex(pcol, .7)), r=.014); rng = np.random.default_rng(seed); [c.line([(0, 0, r * 1.5), (.5 * L * math.cos(a), .5 * L * math.sin(a), r * 1.5 + H), (L * math.cos(a), L * math.sin(a), r * 1.5 + H * .75)], .026, (GREEN, GREEN2, GREEN3)[i % 3], .010) for i in range(22) for a, L, H in ((rng.uniform(0, tau), rng.uniform(.10, .30), rng.uniform(.22, .55)),)]
def creature(c, fur, fur2=None, belly=CREAM, ears='flop', s=1.0, spots=None, collar=RED, tail=True, muzzle=.055):
    """A small sitting animal facing -Y, about 0.5 m tall at s 1: ears flop (dog), point (cat), long (rabbit)."""
    B = lambda p, r, q, k=.03: c.ball(tuple(v * s for v in p), tuple(v * s for v in r), q, k * s)
    f = wood(fur, fur2 or mixhex(fur, .75), 14, .5) if spots is None else (lambda x, y, z: mix(paint(len(x), fur), spots, ss(noise(x, y, z, 26 / s) + .5 * noise(x, y, z, 41 / s), .42, .55)))
    B((0, .05, .15), (.125, .14, .155), f); B((0, -.03, .24), (.095, .095, .13), f); B((0, -.07, .20), (.06, .06, .10), belly, .01); B((0, -.07, .395), (.108, .102, .098), f, .02); B((0, -.07 - .07 - muzzle * .4, .368), (.052, muzzle, .040), belly, .012); B((0, -.13 - muzzle * 1.25, .385), (.019, .014, .014), BLACK if ears != 'long' else 0xD88A92, .002)
    for g in (-1, 1):
        B((g * .043, -.160, .415), (.0145, .010, .0185), BLACK, .001); B((g * .046, -.169, .421), (.0045, .003, .0050), 0xFFFFFF, .001); B((g * .058, -.10, .022), (.036, .060, .026), f, .02); c.rod((g * .056 * s, -.085 * s, .20 * s), (g * .058 * s, -.095 * s, .03 * s), .034 * s, f, k=.02 * s); B((g * .105, .07, .065), (.055, .10, .062), f)
        if ears == 'flop': B((g * .108, -.055, .385), (.028, .048, .078), mixhex(fur2 or fur, .8), .01)
        elif ears == 'point': c.rod((g * .058 * s, -.055 * s, .46 * s), (g * .076 * s, -.05 * s, .535 * s), .036 * s, f, .008 * s, k=.01 * s)
        else: c.line([(g * .04 * s, -.05 * s, .46 * s), (g * .05 * s, -.03 * s, .57 * s), (g * .062 * s, -.015 * s, .67 * s)], .030 * s, f, .020 * s, k=.01 * s)
    if collar is not None: c.torus((0, -.055 * s, .312 * s), .083 * s, .013 * s, collar); B((0, -.145, .298), (.015, .008, .017), BRASS, .001)
    if tail: c.line([(0, .17 * s, .06 * s), (.09 * s, .23 * s, .05 * s), (.17 * s, .15 * s, .06 * s)], .026 * s, f, .016 * s, k=.02 * s)
def wheel(c, at, r, w, hub=CREAM):   # lying on its axle along x
    x, y, z = at; c.P(lambda X, Y, Z: smax(np.hypot(Y - y, Z - z) - r + .012 * (np.abs(((np.arctan2(Z - z, Y - y) / tau * 26) % 1) - .5) < .22), np.abs(X - x) - w / 2, .04), 0x2A282A, (x - w / 2, x + w / 2, y - r, y + r, z - r, z + r), .006); g = 1 if x > 0 else -1
    c.P(lambda X, Y, Z: smax(np.hypot(Y - y, Z - z) - r * .60, np.abs(X - x - g * w * .5) - .025, .012), hub, (x + g * w * .5 - .03, x + g * w * .5 + .03, y - r * .62, y + r * .62, z - r * .62, z + r * .62), .004); c.ball((x + g * (w * .5 + .025), y, z), (.035, r * .22, r * .22), CHROME); [c.ball((x + g * (w * .5 + .028), y + r * .42 * math.cos(a), z + r * .42 * math.sin(a)), .020, STEEL2) for a in np.arange(6) * tau / 6]

# ---------------------------------------------------------------- counters' and rooms' small things
def again(shop, room, name, S, tris, *places, as_=None): shop.piece(as_ or name, S, tris, *places)(made(room, name))   # another shop's piece, sculpted here
def stanchion(c): c.lathe([(0, 0), (.15, 0), (.14, .03), (.03, .05), (.022, .08), (.022, .90), (.034, .92), (.030, .97), (0, .99)], wood(BRASS, 0x86622A, 12, .5), r=.006)
def rope(c, L, col=RED): c.line([(-L / 2, 0, .90), (-L / 4, 0, .72), (0, 0, .66), (L / 4, 0, .72), (L / 2, 0, .90)], .022, wood(col, mixhex(col, .6), 20, .5), n=6)
def exit_sign(c): c.box((0, -.04, -.11), (.44, .08, .22), IRON, .02)
def fountain(c, cols=(0x7A3B22, 0xE9B53E, 0xB9372F, 0x4E9A5A)):   # soda taps, on a counter
    c.box((0, .05, 0), (.62, .34, .10), wood(STEEL, STEEL2), .02); c.box((0, .12, .08), (.62, .20, .56), wood(STEEL, STEEL2), .03); c.box((0, -.02, .50), (.66, .36, .20), wood(RED, RED2), .04); c.box((0, -.10, .095), (.54, .16, .02), IRON, .006)
    for k, q in enumerate(cols): x = -.225 + k * .15; c.box((x, -.205, .53), (.12, .02, .13), q, .015); c.lathe([(0, 0), (.018, 0), (.026, .10), (0, .10)], IRON, (x, -.10, .40), .004); c.box((x, -.14, .40), (.035, .02, .10), BLACK, .008)
def boxes_of(c, n, w, h, d, cols, gap=.012, z=0): [c.box(((k - (n - 1) / 2) * (w + gap), 0, z), (w, d, h), cols[k % len(cols)], .006) for k in range(n)]
def mug(c, col): c.cup((0, 0, 0), .042, .09, col, .006, .038, fill=0x4A2A1A); c.torus((.052, 0, .045), .026, .008, col, axis=1)
def flag(c, H, cols, cloth=(.62, 1.05)):   # an indoor flag on its stand; cols: three stripes
    c.lathe([(0, 0), (.16, 0), (.15, .05), (.03, .07), (0, .07)], wood(BRASS, 0x86622A), r=.008); c.rod((0, 0, .05), (0, 0, H), .018, wood(OAK, OAK2)); c.ball((0, 0, H + .03), .040, BRASS); w, h = cloth
    c.P(lambda x, y, z: soft([np.abs(x - w * .38) - w * .36 + .10 * ss(H - z, 0, h), np.abs(y + .052 * np.sin(x * 26 + z * 2.6) + .012 * np.sin(x * 57)) * .62 - .010, np.abs(z - H + h / 2 + .05 + x * .25) - h / 2], .012), lambda x, y, z: pick(cols, np.clip((x + .02) / w * 1.25, 0, .999)), (-.02, w, -.085, .085, H - h - .35, H), .003)
def cot(c, blanket=0x6E7B86): [c.rod((x, y, 0), (x, y, .42), .022, IRON) for x in (-.93, .93) for y in (-.33, .33)]; c.box((0, 0, .36), (1.92, .70, .05), IRON, .015); c.box((0, 0, .40), (1.86, .66, .13), CREAM, .05); c.box((.22, 0, .42), (1.40, .70, .13), wood(blanket, mixhex(blanket, .7)), .05); c.box((-.70, 0, .50), (.36, .50, .11), 0xF6F2EA, .05)
def couch(c, L, col, dark):
    q = wood(col, dark, 7, .5); c.box((0, 0, .08), (L, .82, .26), q, .06); c.box((0, .32, .20), (L, .22, .66), q, .09); n = max(2, round(L / .72)); w = (L - .40) / n
    [c.box(((k - (n - 1) / 2) * w, -.06, .30), (w - .02, .66, .18), q, .06) for k in range(n)]; [c.box((g * (L / 2 - .10), -.02, .10), (.22, .80, .52), q, .09) for g in (-1, 1)]; [c.box((x, y, 0), (.07, .07, .10), OAK2, .01) for x in (-L / 2 + .12, L / 2 - .12) for y in (-.32, .32)]
def bin_(c, col=BLACK, top=None): c.lathe([(0, 0), (.20, 0), (.23, .74), (.20, .80), (0, .80)], col, r=.012, ribs=18, rib=.012); c.torus((0, 0, .80), .20, .025, top or col); c.ball((0, 0, .80), (.19, .19, .05), 0x1C1A1E, .01)
def donuts(c): c.box((0, 0, 0), (.42, .30, .035), 0xF0A8B8, .006); [(c.torus(((i - 1) * .125, (j - .5) * .125, .058), .036, .023, 0xC98A4A), c.torus(((i - 1) * .125, (j - .5) * .125, .068), .036, .019, ((0xF08AA8, 0x5A3420, 0xF4EAD8)[(i + j) % 3]))) for i in range(3) for j in range(2)]
def typewriter(c, col=0x4F6E62): c.box((0, .02, 0), (.36, .32, .10), col, .03); c.rod((-.20, .10, .145), (.20, .10, .145), .028, BLACK); c.box((0, .12, .13), (.22, .012, .19), 0xF6F2EA, .003); [c.cyl((-.13 + i * .029 + j * .008, -.10 + j * .035, .085 + j * .012), .010, .014, CREAM, .003) for i in range(9) for j in range(3)]
def paperstack(c, seed=1): rng = np.random.default_rng(seed); [c.box((rng.uniform(-.012, .012), rng.uniform(-.012, .012), k * .014), (.22, .30, .013), 0xF6F0E0 if k % 2 else 0xE9DEC2, .002) for k in range(6)]
