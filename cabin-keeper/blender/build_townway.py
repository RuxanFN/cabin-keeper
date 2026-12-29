"""
The way into Maplewood Falls, in clay (docs/superpowers/specs/2026-12-28-town-entrance-design.md): the gate over the road, seven
homes and the lights strung across the road between them, and the things in their yards. build_village.py has the hut they start from.
    blender -b --factory-startup --python blender/build_townway.py -- farm [--out dir] [--preview prefix --only a,b --views front]
Writes way_<key>.glb. build_road.py sets them down (PropAt_tw<key>_<n>), godot/scripts/town_way.gd loads them.
Every model faces -Y (the road), z 0 the ground of its lot; the gate and the lights stand across the road, z 0 its asphalt.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_village import *

def annex(pre, dx, dy, **K):
    """A second, smaller hut on the same house, its front wall's middle at (dx, dy): a wing, a garage, a room with its own roof."""
    t = Shop('tmp'); was = [len(q) for q in (ROOMS, LAMPS, SMOKE, SOLID)]; out = hut(t, **K)
    move = lambda p: (p[0] + dx, p[1] + dy, *p[2:])
    for n, (f, S, tr, places, *rest) in t.pieces.items():
        if n == 'drift': continue   # they would lie inside the house
        S_.pieces[pre + n] = (f, S, tr, [move(p) for p in places], *rest)
    S_.glow += [(n, h, p, S, tr, [move(q) for q in places], f) for n, h, p, S, tr, places, f in t.glow]
    ROOMS[was[0]:] = [((r[0][0], r[0][1], move(r[0][2])), r[1]) for r in ROOMS[was[0]:]]
    for L, n in ((LAMPS, was[1]), (SMOKE, was[2]), (SOLID, was[3])): L[n:] = [move(p) for p in L[n:]]
    return out


def painted(base, *lines):
    """The colour `base` with words painted on it, flat: (words, middle x, middle z, letter height, colour). Never raised letters (Kevin)."""
    W = [(word(s, h, os.path.join(HERE, 'fonts', FONTS['round'])), x, z, h, q) for s, x, z, h, q in lines]
    def col(x, y, z):
        out = base(x, y, z)
        for f, a, b, h, q in W: out = mix(out, q, 1 - ss(f(x - a, z - b), -h * .012, h * .012))
        return out
    if hasattr(base, 'stuff'): col.stuff = base.stuff
    return col


def no_drift_right():   # something is built on that side
    f, S, tr, places, *rest = S_.pieces['drift']; S_.pieces['drift'] = (f, S, tr, [q for q in places if q[0] < 2], *rest)


def posts_and_rail(c, xs, y, z, h, s, rail=True, gaps=()):
    """Porch posts at xs with a cap and foot, a rail and its balusters between them except in the gaps (pairs of x)."""
    for x in xs:
        c.box((x, y, z), (.15, .15, h), s, .025); c.box((x, y, z), (.21, .21, .14), s, .025); c.box((x, y, z + h - .13), (.21, .21, .13), s, .025)
    if not rail: return
    for a, b in zip(xs, xs[1:]):
        if any(p < (a + b) / 2 < q for p, q in gaps): continue
        m, w = (a + b) / 2, b - a - .12
        c.box((m, y, z + .78), (w, .11, .07), s, .02); c.box((m, y, z + .12), (w, .08, .06), s, .02)
        n = max(2, round(w / .19)); [c.box((m - w / 2 + (k + .5) * w / n, y, z + .15), (.045, .045, .66), s, .012) for k in range(n)]
        snowcap(c, a + .1, b - .1, y - .05, y + .05, z + .85, .05, .025, .012, 8)


def porch(x0, x1, dp, z, top, roofcol, xs, gaps, steps_at, floor=0x8A7660, w=1.3):
    """A porch along the front wall from x0 to x1, dp deep: boards on a skirt, posts and rail, a low snowy roof, its steps."""
    m, W_ = (x0 + x1) / 2, x1 - x0
    @piece('porchfloor', 5, 5200, (0, 0, 0, 0), block=False)
    def _(c):
        q = grain(floor, tone(floor, .7), 1, 24, .5); n = round(W_ / .20)
        for k in range(n): c.box((x0 + (k + .5) * W_ / n, -dp / 2, z - .07), (W_ / n - .012, dp, .07), q, .014)
        c.box((m, -dp + .05, z - .23), (W_, .09, .17), cream, .02)
        for k in range(round(W_ / .16)): c.box((x0 + .08 + k * .16, -dp + .08, -.4), (.10, .035, z + .18), cream, .012)   # the skirt under it
        for g, x in ((-1, x0 + .04), (1, x1 - .04)): [c.box((x, -dp + .15 + k * .16, -.4), (.035, .10, z + .30), cream, .012) for k in range(round(dp / .16))]
    @piece('porchposts', 5, 6400, (0, 0, 0, 0))
    def _(c):
        posts_and_rail(c, xs, -dp + .14, z, top - z - .20, cream, True, gaps); c.box((m, -dp + .14, top - .24), (W_, .16, .22), cream, .03)
        for x in xs:
            for g in (-1, 1):
                if x0 < x + g * .3 < x1: c.line([(x + g * .06, -dp + .14, top - .62), (x + g * .16, -dp + .14, top - .38), (x + g * .40, -dp + .14, top - .25)], .034, cream)
        for x in (x0 + .07, x1 - .07): c.box((x, -dp / 2, z + .78), (.10, dp - .3, .07), cream, .02); [c.box((x, -.25 - k * .2, z), (.045, .045, .80), cream, .012) for k in range(int((dp - .35) / .2))]
    a = 13.0
    @piece('porchroof', 5, 4200, (0, 0, 0, 0))
    def _(c):
        L = (dp + .35) / math.cos(math.radians(a))
        with c.at((m, -(dp + .35) / 2, top + .06 + math.tan(math.radians(a)) * (dp + .35) / 2), ax=a): slope(c, W_ / 2 + .22, L, .16, (roofcol, tone(roofcol, 1.2), tone(roofcol, .82)), snow=.07)
        c.box((m, -dp - .31, top - .10), (W_ + .40, .06, .16), cream, .02); icicles(c, x0 - .1, x1 + .1, -dp - .32, top - .08, .27, .05, .26, .030, int(W_ * 9))
    @piece('porchsteps', 3, 2200, (steps_at, -dp, 0, 0))
    def _(c):
        n = max(2, round(z / .17))
        for k in range(n): c.box((0, -.16 - k * .30, -.4), (w, .32, z - (k + 1) * z / (n + .4) + .4), grain(floor, tone(floor, .7), 0, 24, .5), .025)
        for g in (-1, 1): c.ball((g * (w / 2 - .06), -.45, z * .42), (.15, .22, .05), snowy, .03)
    SOLID.append((m, -dp / 2, -1.0, W_, dp, z + 1.0)); ramp(steps_at - w / 2, steps_at + w / 2, -dp - .95, 0, -dp, z)


def chair(c, at, yaw_, col):   # a slatted porch chair, wide arms
    s = wood(col, tone(col, .78))
    with c.at(at, az=yaw_):
        for g in (-1, 1): c.box((g * .27, -.28, 0), (.06, .06, .56), s, .014); c.box((g * .27, .22, 0), (.06, .06, .52), s, .014); c.box((g * .29, -.05, .55), (.12, .66, .035), s, .012)
        with c.at((0, -.05, .34), ax=-9): [c.box((0, -.22 + k * .115, 0), (.50, .10, .03), s, .01) for k in range(5)]
        with c.at((0, .22, .32), ax=-20): [c.box((-.21 + k * .105, 0, 0), (.092, .03, .68 - .05 * abs(k - 2)), s, .012) for k in range(5)]


def doubledoors(c, w, h, col, bright, open_=0.0):   # carriage doors, a brace on each, a row of lights along the top
    s = grain(col, tone(col, .74), 2, 26, .5); n = 4
    for g in (-1, 1):
        for k in range(n): c.box((g * w / 2 * (k + .5) / n, -.03, .02), (w / 2 / n - .012, .09, h - .04), s, .018)
        for z in (.10, h * .52, h - .20): c.box((g * w / 4, -.09, z), (w / 2 - .06, .05, .13), bright, .02)
        for x in (.06, w / 2 - .06): c.box((g * x, -.09, .10), (.11, .05, h - .16), bright, .02)
        c.line([(g * .14, -.09, .26), (g * (w / 2 - .14), -.09, h * .50)], .046, bright, n=1)
        for k in range(3): c.box((g * w * (.105 + k * .13), -.085, h * .63), (w * .10, .03, h * .22), 0xF6C873, .01)
        c.box((g * (w / 2 - .16), -.13, .13), (.30, .02, .06), IRON, .01); c.box((g * (w / 2 - .16), -.13, h - .17), (.30, .02, .06), IRON, .01); c.box((g * (w / 2 + .09), -.03, -.02), (.17, .15, h + .05), bright, .03)
    c.box((.10, -.125, h * .40), (.05, .03, .20), IRON, .01); c.box((0, -.04, h), (w + .42, .18, .18), bright, .035); c.box((0, -.09, h + .16), (w + .54, .28, .06), bright, .022); snowcap(c, -w / 2 - .24, w / 2 + .24, -.21, .0, h + .21, .08, .04, .014, 6)


def logs(c, n, rows_, x0=0, l=.24, seed=5):   # split firewood stacked between two stakes, its ends to the front
    rng = np.random.default_rng(seed)
    for r in range(rows_):
        for k in range(n - (r % 2)):
            c.rod((x0 + k * .20 + .10 * (r % 2), -l, .10 + r * .172), (x0 + k * .20 + .10 * (r % 2), l, .10 + r * .172), .088 + rng.uniform(-.014, .008),
                  lambda x, y, z: mix(grain(0x7A5236, 0x4A301E, 1, 50, .6)(x, y, z), 0xD9B27C, (np.abs(y) > l - .02).astype(float)))
    for x in (x0 - .13, x0 + (n - 1) * .20 + .13): c.box((x, 0, -.2), (.08, .10, .24 + rows_ * .172 + .12), oak(2), .015)
    snowcap(c, x0 - .06, x0 + (n - 1) * .20 + .06, -l, l, .10 + rows_ * .172 - .07, .13, .06, .025, 6)


def squash(c, at, r, col, seed=0):   # a ribbed pumpkin or squash with its stalk
    x, y, z = at
    c.P(lambda X, Y, Z: ell(X, Y, Z, (x, y, z + r * .74), (r, r, r * .76)) + .055 * r * np.abs(np.cos(np.arctan2(Y - y, X - x) * 4.5 + seed)) - .02 * r,
        lambda X, Y, Z: mix(paint(len(X), col), tone(col, .62), .75 * ss(np.abs(np.cos(np.arctan2(Y - y, X - x) * 4.5 + seed)), .72, 1)), (x - r * 1.1, x + r * 1.1, y - r * 1.1, y + r * 1.1, z - .02, z + r * 1.6), .008)
    c.line([(x, y, z + r * 1.40), (x + r * .06, y, z + r * 1.62), (x + r * .24, y - r * .06, z + r * 1.76)], r * .10, 0x6E7A46, r * .13)


def planter(c, w, col, seed):   # a window box: winter greens and red berries
    c.box((0, -.17, -.30), (w, .24, .22), wood(col, tone(col, .8)), .025)
    for i, x in enumerate(np.linspace(-w / 2 + .12, w / 2 - .12, max(3, round(w / .24)))): sprigs(c, (x, -.17, -.05 + .02 * (i % 2)), .075, 34, seed + i, long=(.05, .10))
    rng = np.random.default_rng(seed); [c.ball((rng.uniform(-w / 2 + .1, w / 2 - .1), -.17 + rng.uniform(-.12, .02), .03 + rng.uniform(0, .05)), .020, BERRY) for _ in range(round(w * 12))]
    snowcap(c, -w / 2 + .02, w / 2 - .02, -.27, -.23, -.09, .04, .02, .010, 9)


# ---------------------------------------------------------------- the seven homes
if KEY == 'farm':   # a cream farmhouse: a wing with its gable to the road, a porch along the rest
    C1 = dict(col=0xEBE0CB, roofcol=0x3E4B47, doorcol=0x8E3A2C, curtain=0xB8433A)
    hut(S_, W2=4.1, D=5.4, H=3.0, FL=.55, pitch=38, ridge='x', door=(.75, 1.0, 2.05), chim=(2.7, 3.4), sills=('plant', 'lamp', 'jar', 'cat', None), **C1,
        wins=[('x', -.62, 0, 1.35, .85, 1.15), ('x', 2.55, 0, 1.30, 1.45, 1.20), ('y', 1.5, 1, 1.35, .85, 1.15), ('y', 3.8, 1, 1.35, .85, 1.15), ('y', 2.7, 1, 3.75, .75, .85), ('y', 3.6, -1, 1.35, .85, 1.15), ('b', -1.5, 0, 1.35, .85, 1.15), ('b', 1.5, 0, 1.35, .85, 1.15)])
    annex('wing_', -2.75, -1.55, W2=1.75, D=4.6, H=3.75, FL=.55, pitch=44, ridge='y', door=None, sills=('lamp', 'cat', 'plant'), box=True, **C1,
          wins=[('x', 0, 0, 1.20, 1.75, 1.35), ('x', 0, 0, 3.55, .95, 1.05), ('y', .8, -1, 1.30, .85, 1.15), ('y', 2.9, -1, 1.30, .85, 1.15)])
    S_.pieces.pop('step')
    porch(-.98, 4.15, 1.85, .55, 3.05, 0x3E4B47, (-.86, .10, 1.42, 2.75, 4.03), ((.1, 1.42),), .76)
    @piece('fan', 2.6, 2600, (-2.75, -1.62, 5.75, 0))
    def _(c):   # sawn shingles and a sunburst in the wing's gable
        for k in range(9): a = math.radians(18 + k * 18); c.line([(.10 * math.cos(a), -.02, .10 * math.sin(a) - .22), (.56 * math.cos(a), -.02, .50 * math.sin(a) - .22)], .022, cream, n=1)
        c.line([(.60 * math.cos(math.radians(t)), -.02, .54 * math.sin(math.radians(t)) - .22) for t in range(0, 181, 20)], .036, cream); c.box((0, -.03, -.28), (1.34, .10, .08), cream, .02); c.ball((0, -.05, -.20), (.10, .05, .09), 0x8E3A2C)
    @piece('sitting', 2.8, 7200, (2.75, -.95, .55, 0))
    def _(c):   # two chairs with a blanket on one, a barrel for a table, mugs
        chair(c, (-.62, .10, 0), 14, 0x5F8C7C); chair(c, (.78, .10, 0), -14, 0x5F8C7C); barrel(c, (.08, .02, 0), .20, .50, None, False); c.cup((.02, -.02, .47), .045, .09, 0xB8433A, .010, fill=0x3A2014); c.cup((.14, .06, .47), .045, .09, 0xE0A62C, .010, fill=0x3A2014)
        c.P(lambda x, y, z: smax(np.abs(y - .27 - (z - .6) * .36) - .045, np.maximum(np.abs(x + .66) - .24, np.abs(z - .82) - .24), .02), check(0xB8433A, 0xF0E8D8, .11, (0, 2)), (-.95, -.38, .0, .55, .54, 1.10), .012)
    @piece('greens', 2.4, 3600, (.05, -2.0, .55, 0), (1.47, -2.0, .55, 0), block=True)
    def _(c):
        with c.at((0, -.42, -.55)): pot(c, 0x6A7A80, 0x4E5C62, .15, .36); shrub(c, (0, 0, .56), .20, 4)
    @piece('own', 3, 5200, (3.55, -2.75, 0, 0), block=True)
    def _(c): [squash(c, *q) for q in (((-.35, 0, 0), .24, 0xD9772B, 0), ((.10, -.16, 0), .17, 0xE0A040, 1), ((.12, .22, 0), .21, 0xC9602A, 2), ((.48, -.02, 0), .15, 0x8FA08A, 3))]; [c.ball((x, y, z), (r, r, .035), snowy, .02) for x, y, z, r in ((-.36, .02, .34, .15), (.11, .23, .30, .12))]
    VIEWS = {'front': ((0, -13, 4), (0, 0, 2.6)), 'left': ((-10, -9, 5), (0, 1, 2.2)), 'right': ((10, -8, 4), (0, 1, 2.2)), 'back': ((7, 15, 6), (0, 2, 2)), 'door': ((2.2, -5.2, 2.2), (1.2, 0, 1.6))}

if KEY == 'barn':   # the farm stand: a red barn, its doors thrown open on a lit room of shelves, the day's harvest out in front
    BW, BH = 2.7, 2.55
    hut(S_, W2=3.3, D=6.4, H=3.05, FL=.16, pitch=45, ridge='y', col=0x9A382B, roofcol=0x4B403E, door=None, sills=(None,), curtain=0xE6DAC0, box=False, open_front=[(-BW / 2, BW / 2, .16, .16 + BH)],
        wins=[('y', 1.6, -1, 1.3, .85, 1.0), ('y', 4.6, -1, 1.3, .85, 1.0), ('y', 1.6, 1, 1.3, .85, 1.0), ('y', 4.6, 1, 1.3, .85, 1.0), ('b', 0, 0, 1.3, .85, 1.0)])
    SOLID += [(g * 2.35, 3.2, -.6, 2.0, 6.5, 5.4) for g in (-1, 1)] + [(0, 4.6, -.6, 2.8, 3.7, 5.4), (0, 1.4, 2.8, 2.8, 2.8, 2.4)]
    ROOMS.append(((BW, BH, (0, .10, .22, 0)), dict(deep=2.3, m=.0, wall=0xE0A050)))
    @piece('frame', 3.4, 3600, (0, 0, .16, 0))
    def _(c):   # white boards round the opening, the leaves folded back against the wall
        for g in (-1, 1): c.box((g * (BW / 2 + .09), -.03, -.1), (.18, .16, BH + .1), cream, .03)
        c.box((0, -.04, BH), (BW + .5, .19, .20), cream, .035)
    @piece('leaf', 3, 3200, (-BW / 2 - .10, -.10, .18, -152), (BW / 2 + .10, -.10, .18, -28))
    def _(c):   # one leaf, standing open: its hinge on the origin, running along +X
        s = grain(0x9A382B, 0x6E281E, 2, 26, .5); w = BW / 2 - .05
        for k in range(4): c.box((w * (k + .5) / 4, 0, .0), (w / 4 - .012, .07, BH - .06), s, .016)
        for y in (-.05, .05):
            for z in (.10, BH - .28): c.box((w / 2, y, z), (w - .04, .04, .13), cream, .016)
            c.line([(.10, y, .24), (w - .10, y, BH - .30)], .045, cream, n=1)
    @piece('shelves', 4, 9000, (0, 1.95, .20, 0))
    def _(c):   # jars, loaves, squash and apples on boards at the back of the room
        for z in (.55, 1.10, 1.65): c.box((0, 0, z), (2.5, .36, .05), oak(), .012)
        for x in (-1.24, 0, 1.24): c.box((x, .06, 0), (.06, .30, 1.95), oak(2), .012)
        J = (0xC98E4E, 0xB8433A, 0xE0A62C, 0x8A4A2A, 0x7F9474)
        for k in range(16): x = -1.12 + k * .15 + (.05 if k > 7 else 0); c.cyl((x, -.03, 1.70), .050, .15, J[k % 5], .01); c.cyl((x, -.03, 1.85), .043, .03, 0xE6DAC0, .008)
        for k in range(6): x = -1.0 + k * .40; c.ball((x, -.02, 1.22), (.15, .10, .085), lumpy(0xC98A4A, 0x9A5E2C, .5, 14), .01)
        for k in range(6): squash(c, (-1.0 + k * .40, -.02, .60), .12 + .02 * (k % 2), (0xD9772B, 0xE0A040, 0x8FA08A)[k % 3], k)
        for k in range(9): c.ball((-1.05 + k * .26, -.02, .13), (.13, .15, .13), (0xB8433A, 0xD9772B, 0xC9602A)[k % 3], .02)
    @piece('sign', 2.8, 4200, (0, -.10, 3.12, 0), vox=.0018)
    def _(c):   # the board over the doors
        c.box((0, -.03, 0), (2.9, .10, .66), cream, .035); c.box((0, -.07, .06), (2.74, .07, .54), painted(grain(0x2F4A3E, 0x20342C, 0, 40, .5), ('FARM STAND', 0, .33, .25, 0xF2EAD8)), .03)
        snowcap(c, -1.42, 1.42, -.09, .03, .67, .08, .04, .016, 7)
    @piece('hayloft', 2.4, 2600, (0, -.02, 4.35, 0))
    def _(c):
        s = grain(0x9A382B, 0x6E281E, 2, 26, .5); [c.box((-.36 + k * .24, -.03, 0), (.228, .08, 1.15), s, .016) for k in range(4)]
        for z in (.06, .94): c.box((0, -.08, z), (.96, .05, .12), cream, .018)
        for g in (-1, 1): c.box((g * .54, -.03, -.05), (.13, .12, 1.28), cream, .025); c.line([(g * .42, -.08, .20), (0, -.08, .56), (-g * .42, -.08, .92)], .042, cream, n=1)
        c.box((0, -.04, 1.18), (1.34, .15, .13), cream, .025); snowcap(c, -.62, .62, -.11, .02, 1.31, .06, .03, .012, 7)
    for g in (-1, 1): S_.pieces['goose%d' % g] = (lambda c: gooseneck(c, 0x2F4A3E), 1.7, 1500, [(g * .95, -.02, 3.98, 0)], .003, None, False); LAMPS.append((g * .95, -.50, 3.80))
    @glows('VillageLamp', 0xFFC878, 3.0, 1.5, 120, (-.95, -.02, 3.98, 0), (.95, -.02, 3.98, 0))
    def _(c): c.ball((0, -.44, -.045), (.055, .055, .055), 0)
    @piece('table', 3.6, 9500, (2.55, -1.55, 0, -8), block=True)
    def _(c):   # the harvest table under its striped cloth
        for x in (-1.05, 1.05): [c.box((x, y, 0), (.09, .09, .82), oak(2), .015) for y in (-.36, .36)]
        c.box((0, 0, .80), (2.4, .95, .06), oak(), .015)
        c.P(lambda x, y, z: smax(np.abs(np.maximum(np.maximum(np.abs(x) - 1.21, np.abs(y) - .49), z - .885)) - .018 - .012 * np.sin(x * 21 + y * 17) * (z < .84), .56 - z, .01), stripes(0xF0E8D8, 0x5F8C7C, .20), (-1.27, 1.27, -.55, .55, .55, .93), .01)
        for k, (x, y, r, q) in enumerate(((-.95, .1, .19, 0xD9772B), (-.60, -.18, .15, 0xE0A040), (-.58, .22, .17, 0xC9602A), (-.28, .0, .13, 0x8FA08A))): squash(c, (x, y, .89), r, q, k)
        for i, (x, q) in enumerate(((.18, 0xB8433A), (.72, 0x9FA646))):
            crate(c, (x, -.05, .89), (.46, .54, .20)); [c.ball((x - .14 + .14 * (k % 3), -.22 + .17 * (k // 3), 1.09), .078, q, .008) for k in range(9)]
        for k in range(3): c.cyl((1.08, -.22 + k * .20, .89), .055, .17, 0xC98E4E, .012); c.cyl((1.08, -.22 + k * .20, 1.06), .047, .03, 0xB8433A, .008)
    @piece('heap', 3.4, 7600, (-2.55, -1.35, 0, 6), block=True)
    def _(c):   # two hay bales, pumpkins heaped on and round them
        hay = lambda x, y, z: mix(mix(paint(len(x), 0xD4B060), 0xA8843A, .7 * ss(noise(x * .4, y * 2, z * 2.4, 24), -.1, .7)), 0xEBD594, .4 * ss(noise(x, y, z, 40), .3, 1))
        for x, y, z, a in ((-.42, .10, 0, 4), (.60, .16, 0, -7), (.05, .14, .44, 12)):
            with c.at((x, y, z), az=a): c.P(lambda X, Y, Z: rbox(X, Y, Z, (0, 0, .22), (.49, .27, .22), .05) - .014 * noise(X, Y, Z, 26), hay, (-.56, .56, -.34, .34, -.05, .50), .01); [c.box((g * .24, 0, -.002), (.022, .565, .452), hemp, .008) for g in (-1, 1)]
        for k, (x, y, z, r, q) in enumerate(((-.95, -.42, 0, .26, 0xD9772B), (-.42, -.52, 0, .20, 0xE0A040), (.08, -.50, 0, .25, 0xC9602A), (.60, -.46, 0, .18, 0x8FA08A), (1.0, -.40, 0, .22, 0xD9772B), (-.55, .08, .44, .17, 0xC9602A), (.10, .10, .88, .20, 0xD9772B))): squash(c, (x, y, z), r, q, k)
        for x, y, z, r in ((-.95, -.42, .37, .15), (.09, -.50, .36, .14), (.72, .18, .45, .24)): c.ball((x, y, z), (r, r * .8, .04), snowy, .03)
    @piece('board', 1.8, 3000, (1.35, -2.9, 0, -14), block=True, vox=.0020)
    def _(c):
        chalkboard(c, ())
        with c.at((0, -.20, 0), ax=-12.5): c.box((0, -.006, .14), (.51, .022, .69), painted(shade(0x34393A, 0x3E4445), *((s, 0, z, h, q) for s, z, h, q in (('TODAY', .71, .085, 0xF2EAD8), ('Squash', .55, .070, 0xE8A050), ('Apples', .42, .070, 0xD9685A), ('Honey', .29, .070, 0xE8C860)))), .006)
    EXTRA['Clerk'] = [(-.15, .95, .20, 0)]
    VIEWS = {'front': ((0, -11, 3.2), (0, 0, 2.2)), 'left': ((-9, -8, 4.6), (0, 1, 2)), 'right': ((9, -8, 4.6), (0, 1, 2)), 'board': ((.9, -4.6, 1.0), (1.35, -2.9, .5)), 'sign': ((1.4, -2.6, 3.6), (0, 0, 3.4)), 'door': ((1.6, -5.6, 2.0), (0, 0, 1.4)), 'back': ((7, 15, 5), (0, 2, 2))}

if KEY == 'teal':   # a narrow two-storey house, its gable to the road, a balcony over the door
    hut(S_, W2=2.85, D=5.6, H=5.15, FL=.50, pitch=48, ridge='y', col=0x3E7D7E, roofcol=0x4A3E44, door=(-1.35, .98, 2.05), doorcol=0xD9983A, chim=(1.3, 4.0), curtain=0xE0B45C, sills=('cat', 'plant', 'lamp', 'mug', 'boat'),
        wins=[('x', 1.0, 0, 1.25, 1.75, 1.35), ('x', -1.35, 0, 3.95, .85, 1.25), ('x', 1.1, 0, 3.95, 1.15, 1.20), ('x', 0, 0, 6.35, .80, .90), ('y', 1.5, 1, 1.35, .85, 1.15), ('y', 3.9, 1, 1.35, .85, 1.15), ('y', 1.5, 1, 3.95, .85, 1.15), ('y', 3.9, 1, 3.95, .85, 1.15),
              ('y', 2.7, -1, 1.35, .85, 1.15), ('y', 1.5, -1, 3.95, .85, 1.15), ('y', 3.9, -1, 3.95, .85, 1.15), ('b', 0, 0, 1.35, 1.15, 1.15), ('b', 0, 0, 3.95, 1.15, 1.15)])
    @piece('balcony', 4, 7600, (-1.35, 0, 0, 0))
    def _(c):   # on two carved brackets, its rail hung with a rug airing in the cold
        z = 3.30; q = grain(0x8A7660, 0x5E4E3C, 1, 24, .5)
        for k in range(10): c.box((-.97 + (k + .5) * .194, -.62, z), (.182, 1.24, .07), q, .014)
        c.box((0, -1.22, z - .14), (2.0, .09, .20), cream, .025); [c.box((g * .97, -.62, z - .14), (.09, 1.24, .20), cream, .025) for g in (-1, 1)]
        for g in (-1, 1): c.line([(g * .90, -.03, z - 1.05), (g * .90, -.22, z - .82), (g * .90, -.52, z - .52), (g * .90, -1.10, z - .16)], .058, cream); c.box((g * .90, -.05, z - 1.15), (.13, .10, 1.05), cream, .025); c.line([(g * .90, -.06, z - .30), (g * .90, -.55, z - .28)], .05, cream, n=1)
        for x in (-.93, 0, .93): c.box((x, -1.18, z), (.10, .10, 1.02), cream, .02); c.ball((x, -1.18, z + 1.05), .065, cream)
        c.box((0, -1.18, z + .86), (1.95, .09, .07), cream, .02); [c.box((g * .93, -.60, z + .86), (.08, 1.15, .07), cream, .02) for g in (-1, 1)]
        for k in range(11): c.slab([(-.045, 0), (.045, 0), (.030, .20), (.055, .42), (.030, .62), (.045, .84), (-.045, .84), (-.030, .62), (-.055, .42), (-.030, .20)], .03, cream, (-.80 + k * .16, -1.18, z + .06), .008) if k != 5 else None
        for g in (-1, 1): [c.box((g * .93, -.18 - k * .19, z + .06), (.035, .06, .82), cream, .01) for k in range(5)]
        c.P(lambda x, y, Z: smax(np.abs(np.abs(y + 1.18) - .068) - .016, np.maximum(np.abs(x + .46) - .30, np.maximum(z + .26 - Z, Z - z - .96)), .01) , stripes(0xB8433A, 0xE8D3A0, .13, 2), (-.80, -.12, -1.30, -1.06, z + .22, z + 1.0), .008); c.box((-.46, -1.18, z + .935), (.60, .17, .035), 0xB8433A, .015)
        snowcap(c, .06, .88, -1.21, -1.15, z + .93, .05, .025, .012, 9); c.ball((.55, -.45, z + .08), (.34, .30, .06), snowy, .03); icicles(c, -.9, .95, -1.24, z - .12, .24, .04, .20, .026, 8)
    @piece('boxes', 2.4, 4200, (1.0, 0, 1.25 - .02, 0))
    def _(c): planter(c, 1.75, 0xD9983A, 3)
    @piece('boxesup', 2.2, 3200, (1.1, 0, 3.95 - .02, 0))
    def _(c): planter(c, 1.15, 0xD9983A, 11)
    @piece('own', 2.8, 5600, (.95, -.95, 0, 0), block=True)
    def _(c): bench(c, 1.6, 0x9A6C42, 0x6A4526); snowcap(c, .15, .74, -.18, .16, .455, .06, .035, .016, 8); c.ball((-.35, .02, .52), (.19, .08, .17), stripes(0x3E7D7E, 0xE8D3A0, .07), .02)
    @piece('skis', 2.6, 3600, (-2.42, -.10, 0, 0))
    def _(c):   # two pairs of skis and their poles leaning by the door
        for x, q, h in ((-.12, 0xB8433A, 1.85), (-.02, 0xB8433A, 1.82), (.14, 0xE0A62C, 1.62), (.23, 0xE0A62C, 1.65)):
            with c.at((x, -.36, 0), ax=-9): c.box((0, 0, 0), (.075, .022, h), wood(q, tone(q, .75)), .010); c.line([(0, 0, h - .02), (0, -.03, h + .10), (0, -.10, h + .18)], .024, q, .014)
        for x in (.36, .42): c.rod((x, -.38, 0), (x - .02, -.08, 1.30), .011, 0x8A8E90); c.rod((x - .02, -.08, 1.20), (x - .02, -.06, 1.34), .017, IRON); c.torus((x, -.37, .08), .05, .008, IRON)
    VIEWS = {'front': ((0, -12, 4.4), (0, 0, 3.4)), 'left': ((-9, -9, 5), (0, 1, 3)), 'right': ((9, -9, 5), (0, 1, 3)), 'back': ((6, 15, 6), (0, 2, 3)), 'door': ((-.6, -4.6, 3.2), (-.9, 0, 2.8))}

if KEY == 'gold':   # a long low house: a fieldstone chimney up its middle, a deep roof over a bench, wood stacked for the winter
    hut(S_, W2=4.3, D=4.8, H=2.35, FL=.42, pitch=36, ridge='x', col=0xC48A34, roofcol=0x5A4438, door=(1.35, 1.0, 1.98), doorcol=0x2F5A5E, OV=.62, curtain=0x9C3B2C, sills=('lamp', 'plant', 'boat', 'cat', 'jar'),
        wins=[('x', -2.75, 0, 1.12, 1.75, 1.20), ('x', 3.05, 0, 1.15, 1.10, 1.15), ('y', 2.4, -1, 1.2, .85, 1.1), ('y', 2.4, 1, 1.2, .85, 1.1), ('y', 2.4, -1, 3.10, .75, .75), ('y', 2.4, 1, 3.10, .75, .75), ('b', -2, 0, 1.2, .85, 1.1), ('b', 2, 0, 1.2, .85, 1.1)])
    @piece('stack', 4.4, 9800, (-.72, -.30, 0, 0))
    def _(c):   # the chimney stands on the front wall, broad at its foot, stepping in at the eaves
        def course(z0, z1, w, d): bricks(c, (0, 0, z0), (w, d, z1 - z0), STONES, MORTAR, .36, .19)
        course(-.4, 1.9, 1.55, .85); course(1.9, 5.15, 1.02, .72); c.box((0, 0, 1.86), (1.50, .80, .14), stony(STONES[2], STONES[0]), .06); c.box((0, 0, 5.12), (1.22, .92, .13), stony(STONES[2], STONES[0]), .04)
        snowcap(c, -.72, -.54, -.36, .36, 1.99, .10, .05, .02, 7); snowcap(c, .54, .72, -.36, .36, 1.99, .10, .05, .02, 7); snowcap(c, -.56, .56, -.42, .42, 5.24, .13, .06, .02, 7)
        for g in (-1, 1): c.lathe([(0, 0), (.12, 0), (.10, .30), (.13, .34), (.10, .34), (.08, .30), (0, .28)], 0xA0583A, (g * .24, 0, 5.30), .01)
    SMOKE.append((-.96, -.30, 5.75)); SOLID.append((-.72, -.30, -.4, 1.6, .9, 5.6))
    @piece('firewood', 3.2, 7800, (-3.55, -.46, 0, 0), block=True)
    def _(c): logs(c, 9, 4)
    @piece('own', 2.6, 5200, (3.05, -.62, 0, 0), block=True)
    def _(c): bench(c, 1.55, 0x2F5A5E, 0x1F3E42); c.P(lambda x, y, z: smax(np.abs(np.maximum(np.abs(y + .02) - .21, z - .47)) - .018, np.maximum(np.abs(x + .42) - .22, .20 - z), .01), stripes(0xE8D3A0, 0x9C3B2C, .09), (-.68, -.16, -.28, .24, .16, .53), .01); snowcap(c, .1, .72, -.18, .16, .455, .06, .035, .016, 8)
    @piece('shoes', 2, 2600, (2.12, -.06, 1.62, 0))
    def _(c):   # a pair of snowshoes crossed on the wall between the door and the window
        for g in (-1, 1):
            with c.at((0, -.05 - .03 * (g > 0), 0), ay=g * 24): P = [(.15 * math.sin(t) * (1 - .25 * math.cos(t)), 0, .34 * math.cos(t)) for t in np.linspace(0, tau, 15)]; c.line(P, .017, oak(), n=3); c.rod((0, 0, -.33), (0, 0, -.52), .017, oak(2)); [c.rod((-.12, 0, z), (.12, 0, z + .06 * g), .006, hemp) for z in np.arange(-.20, .24, .07)]; [c.box((0, 0, z), (.24, .03, .03), oak(), .008) for z in (-.12, .10)]
    VIEWS = {'front': ((0, -12, 3.6), (0, 0, 2.2)), 'left': ((-10, -8, 4), (0, 1, 2)), 'right': ((10, -8, 4), (0, 1, 2)), 'back': ((7, 15, 6), (0, 2, 2)), 'door': ((1.2, -4.8, 2.0), (1.2, 0, 1.5))}

if KEY == 'slate':   # a blue house with its garage, hockey going on in the drive
    C2 = dict(col=0x54708A, roofcol=0x3C4046, curtain=0xE6DAC0)
    hut(S_, W2=3.0, D=5.6, H=2.85, FL=.45, pitch=46, ridge='y', door=(.95, .98, 2.02), doorcol=0xB5452F, chim=(-1.5, 3.9), sills=('mug', 'plant', 'lamp', 'cat', 'jar'), **C2,
        wins=[('x', -1.15, 0, 1.22, 1.75, 1.25), ('x', 0, 0, 4.05, 1.45, 1.05), ('y', 1.5, -1, 1.3, .85, 1.1), ('y', 3.9, -1, 1.3, .85, 1.1), ('b', 0, 0, 1.3, 1.15, 1.1)])
    annex('garage_', 4.95, .95, W2=1.98, D=4.4, H=2.55, FL=.10, pitch=30, ridge='x', door=None, sills=(None,), **C2, wins=[('y', 2.2, 1, 1.3, .95, .85), ('b', 0, 0, 1.3, .95, .85)])
    @piece('garagedoors', 3.4, 5600, (4.95, .95, .06, 0))
    def _(c): doubledoors(c, 2.75, 2.12, 0xE6DCC6, wood(0xF2EAD8, 0xD8CDB4))
    no_drift_right(); S_.pieces['garagelamp'] = (lambda c: lantern(c), 1.5, 900, [(6.66, .95, 1.85, 0)], .003, None, False); LAMPS.append((6.66, .70, 1.72))
    @glows('VillageLamp', 0xFFC878, 3.0, 1.5, 120, (6.66, .95, 1.85, 0))
    def _(c): lantern_flame(c)
    @piece('hood', 3, 5200, (.95, 0, 0, 0))
    def _(c):   # a curved hood on brackets over the front door
        z = 2.86; arc = [(math.cos(t) * .92, z + .10 + math.sin(t) * .40) for t in np.linspace(math.pi, 0, 13)]
        c.P(lambda x, y, Z: smax(np.abs(np.hypot(x / .95, (Z - z) / .52) - 1) * .5 - .035, np.maximum(np.maximum(-1.0 - y, y), z - Z), .015), wood(0x3C4046, 0x2A2E33), (-1.05, 1.05, -1.02, .02, z - .02, z + .62), .01)
        c.P(lambda x, y, Z: smax(np.abs(np.hypot(x / 1.0, (Z - z) / .58) - 1) * .5 - .045 - .02 * noise(x, y, Z * 0, 5), np.maximum(np.maximum(-1.03 - y, y), z + .20 - Z), .04), snowy, (-1.12, 1.12, -1.08, .02, z + .12, z + .78), .02)
        for g in (-1, 1): c.box((g * .93, -.50, z - .10), (.10, 1.0, .12), cream, .02); c.line([(g * .93, -.04, z - .80), (g * .93, -.30, z - .62), (g * .93, -.88, z - .12)], .05, cream); c.box((g * .93, -.04, z - .90), (.12, .09, .85), cream, .02)
        icicles(c, -.90, .92, -1.0, z - .02, 1.78, .08, .20, .028, 4)
    @piece('own', 3.2, 6800, (5.7, -1.75, 0, 24), block=True)
    def _(c):   # the goal
        R = 0xB5392E
        for g in (-1, 1): c.rod((g * .90, 0, 0), (g * .90, 0, 1.12), .032, R); c.line([(g * .90, 0, 1.12), (g * .84, .30, 1.06), (g * .80, .62, .50), (g * .80, .70, .03)], .022, R); c.rod((g * .90, 0, .03), (g * .80, .70, .03), .022, R)
        c.rod((-.90, 0, 1.12), (.90, 0, 1.12), .032, R); c.rod((-.80, .70, .03), (.80, .70, .03), .022, R)
        net(c, lambda x, y, z: (y - .70 + .62 * ss(z, .35, 1.12) ** 1.3), (-.82, .82, .0, .74, .04, 1.12), 0xE8E4DA, .13, .010)
        for g in (-1, 1): net(c, lambda x, y, z, g=g: g * x - .83, (g * .83 - .02, g * .83 + .02, .02, .55, .04, .70), 0xE8E4DA, .13, .010)
        c.cyl((.35, -.62, .0), .055, .035, 0x242428, .008)
    @piece('sticks', 2.4, 3600, (3.12, .10, 0, 0))
    def _(c):   # sticks leaning in the corner, a shovel among them
        for i, (x, q) in enumerate(((.05, 0xD9B27C), (.20, 0x34302E), (.34, 0xD9B27C))):
            with c.at((x, -.10, .10), ax=-6, ay=3 - i * 3): c.box((0, 0, 0), (.032, .022, 1.35), q, .007); c.box((.10, 0, -.06), (.26, .026, .085), (0xB5392E, 0x34302E, 0x3E6FA8)[i], .010)
        with c.at((.66, -.16, .06), ax=-8): c.rod((0, 0, .30), (0, 0, 1.30), .018, oak(2)); c.P(lambda x, y, z: smax(np.abs(y + .06 * (1 - (x / .24) ** 2)) - .012, np.maximum(np.abs(x) - .22, np.abs(z - .18) - .20), .01), 0x3E6FA8, (-.25, .25, -.10, .05, -.04, .40), .006)
    VIEWS = {'front': ((1.8, -13, 3.8), (1.8, 0, 2.2)), 'left': ((-8, -9, 4.4), (0, 1, 2)), 'right': ((12, -8, 4.4), (2.5, 1, 2)), 'back': ((9, 15, 6), (1.5, 2, 2)), 'door': ((1.6, -5, 2.0), (1.2, 0, 1.7)), 'top': ((3, -7, 13), (1.5, 1, 0))}

if KEY == 'sage':   # a green cottage with a glasshouse on its side, everything in it still growing
    hut(S_, W2=3.1, D=5.0, H=2.5, FL=.45, pitch=42, ridge='x', col=0x7E9270, roofcol=0x6A3E30, door=(-1.55, .98, 2.02), doorcol=0xE6D5A8, chim=(-1.9, 3.2), curtain=0xC98E4E, sills=('plant', 'cat', 'jar', 'lamp'),
        wins=[('x', 1.15, 0, 1.18, 1.75, 1.25), ('y', 2.5, -1, 1.3, .85, 1.1), ('y', 2.5, -1, 3.25, .75, .75), ('y', 2.5, 1, 3.55, .75, .65), ('b', 0, 0, 1.3, 1.15, 1.1)])
    no_drift_right()
    GX, GY, GZ, GD = 3.15, 1.0, .62, 3.1   # the glasshouse: its near corner on the wall, how high its brick base is, how long
    @piece('glassbase', 3.6, 3600, (0, 0, 0, 0))
    def _(c): bricks(c, (GX + 1.05, GY + GD / 2, -.5), (2.1, GD, GZ + .5), (0x9A5A44, 0x8A4E3A, 0xA86850, 0x7E4836), MORTAR, .24, .09); c.box((GX + 1.05, GY + GD / 2, GZ - .02), (2.2, GD + .1, .07), cream, .02)
    @piece('glassframe', 4, 8600, (0, 0, 0, 0))
    def _(c):
        lo, hi = 1.95, 3.0; x1 = GX + 2.06
        for y in np.linspace(GY + .05, GY + GD - .05, 6): c.box((x1, y, GZ), (.07, .06, lo - GZ), cream, .012); c.line([(x1 + .04, y, lo + .02), (GX, y, hi)], .036, cream, n=1)
        for y in (GY + .04, GY + GD - .04):
            for x in np.linspace(GX + .05, x1, 5): c.box((x, y, GZ), (.06, .07, lo - GZ + (hi - lo) * (x1 - x) / (x1 - GX)), cream, .012)
            c.box(((GX + x1) / 2, y, 1.32), (x1 - GX, .06, .05), cream, .01)
        c.box((x1, GY + GD / 2, lo - .02), (.11, GD + .1, .09), cream, .02); c.box((x1, GY + GD / 2, 1.32), (.06, GD, .05), cream, .01); c.box((GX + .02, GY + GD / 2, hi - .02), (.10, GD + .1, .10), cream, .02)
        c.P(lambda x, y, z: smax(np.abs(z - hi - .05 + (x - GX) * (hi - lo) / 2.1) - .05 - .02 * noise(x, y, z * 0, 4), np.maximum(np.abs(y - GY - GD / 2) - GD / 2 + .1, np.maximum(GX - x, x - GX - 1.0 - .25 * np.sin(y * 3))), .04), snowy, (GX, GX + 1.4, GY, GY + GD, hi - .75, hi + .15), .02)
    @piece('growing', 3.4, 9500, (0, 0, 0, 0))
    def _(c):   # tomatoes up strings, trays of greens, a citrus in a pot
        for x in (GX + .45, GX + 1.62): c.box((x, GY + GD / 2, GZ + .06), (.62, GD - .3, .07), oak(1), .012)
        for k, y in enumerate(np.linspace(GY + .30, GY + GD - .30, 7)):
            sprigs(c, (GX + 1.62, y, GZ + .24), .11, 46, 20 + k, (0x5E8A46, 0x466E36, 0x86A85A), (.06, .13))
            c.rod((GX + .45, y, GZ + .1), (GX + .45, y, 2.55), .008, hemp); [sprigs(c, (GX + .45 + .05 * (-1) ** j, y, GZ + .30 + j * .34), .10, 34, 50 + k * 5 + j, (0x5E8A46, 0x466E36, 0x86A85A), (.06, .14)) for j in range(4)]
            [c.ball((GX + .45 + .13 * math.cos(j * 2 + k), y + .13 * math.sin(j * 2 + k), GZ + .36 + j * .33), .045, (0xC8402E, 0xE08A34)[(j + k) % 3 == 0]) for j in range(4)]
    ROOMS += [((GD - .1, 1.15, (GX + 1.96, GY + GD / 2, GZ + .12, 90)), dict(deep=1.85, m=.0, wall=0xDDB866)), ((1.85, 1.25, (GX + 1.05, GY + .10, GZ + .12, 0)), dict(deep=2.8, m=.0, wall=0xDDB866))]
    SOLID.append((GX + 1.05, GY + GD / 2, -.6, 2.2, GD + .1, 3.2)); LAMPS.append((GX + 2.4, GY + GD / 2, 1.7))
    @piece('boxes', 2.4, 4200, (1.15, 0, 1.18 - .02, 0))
    def _(c): planter(c, 1.75, 0x6A3E30, 7)
    @piece('arbour', 3.4, 5600, (-1.55, -1.35, 0, 0))
    def _(c):   # an arch over the path to the door, last summer's vine on it
        for g in (-1, 1): [c.box((g * .82, y, -.4), (.09, .09, 2.65), cream, .02) for y in (-.28, .28)]; [c.box((g * .82, 0, z), (.04, .56, .04), cream, .01) for z in np.arange(.4, 2.2, .3)]
        for y in (-.28, .28): c.P(lambda x, Y, z, y=y: smax(np.abs(np.hypot(x, (z - 2.2) * 1.15) - .82) - .05, np.maximum(np.abs(Y - y) - .045, 2.2 - z), .01), cream, (-.95, .95, y - .06, y + .06, 2.15, 3.05), .008)
        for t in np.linspace(.35, math.pi - .35, 7): c.box((.86 * math.cos(t), 0, 2.18 + .75 * math.sin(t)), (.05, .70, .05), cream, .012)
        rng = np.random.default_rng(8)
        for g in (-1, 1): c.line([(g * (.88 + .05 * math.sin(k * 2)), .10 * math.sin(k * 1.7), .1 + k * .32) for k in range(7)] + [(g * .62, .05, 2.86), (g * .20, -.05, 3.02)], .020, 0x6A4A34); [c.ball((g * .92 + rng.uniform(-.05, .05), rng.uniform(-.25, .25), rng.uniform(.5, 2.4)), .024, BERRY) for _ in range(12)]
        c.P(lambda x, y, z: smax(np.abs(np.hypot(x, (z - 2.2) * 1.12) - .92) - .045 - .02 * noise(x, y, z * 0, 6), np.maximum(np.abs(y) - .33, 2.62 - z), .03), snowy, (-.8, .8, -.4, .4, 2.6, 3.15), .02)
    VIEWS = {'front': ((1, -12, 3.6), (1, 0, 2.0)), 'left': ((-9, -8, 4), (0, 1, 2)), 'right': ((11, -7, 4), (2, 1, 1.8)), 'back': ((7, 15, 6), (0, 2, 2)), 'door': ((-.6, -5.4, 2.1), (-1.2, 0, 1.6)), 'glass': ((8, -2.4, 2.2), (4.2, 2.4, 1.5))}

if KEY == 'rose':   # a two-storey house in faded brick red, a dormer in its roof, a room built out over the front door
    C3 = dict(col=0xB87058, roofcol=0x4E4448, curtain=0x5F8C7C)
    hut(S_, W2=3.7, D=5.2, H=4.75, FL=.50, pitch=36, ridge='x', door=None, chim=(-2.6, 3.4), sills=('lamp', 'plant', 'boat', 'cat', None, 'mug'), **C3,
        wins=[('x', -2.35, 0, 1.25, 1.35, 1.30), ('x', 2.35, 0, 1.25, 1.35, 1.30), ('x', -2.35, 0, 3.65, .95, 1.20), ('x', 2.35, 0, 3.65, .95, 1.20), ('y', 1.5, 1, 1.35, .85, 1.15), ('y', 3.7, 1, 1.35, .85, 1.15), ('y', 2.6, 1, 3.65, .85, 1.15), ('y', 1.5, -1, 1.35, .85, 1.15), ('y', 3.7, -1, 1.35, .85, 1.15), ('y', 2.6, -1, 3.65, .85, 1.15), ('b', -1.5, 0, 1.35, 1.15, 1.15), ('b', 1.5, 0, 1.35, 1.15, 1.15)])
    annex('bay_', 0, -1.25, W2=1.22, D=3.4, H=5.15, FL=.50, pitch=48, ridge='y', door=(0, 1.02, 2.10), doorcol=0x2F4A5E, sills=('cat', None), **C3, wins=[('x', 0, 0, 3.55, 1.35, 1.35), ('y', .62, -1, 1.45, .55, 1.05), ('y', .62, 1, 1.45, .55, 1.05)])
    @piece('hood', 2.8, 3800, (0, -1.25, 2.98, 0))
    def _(c):   # a little shingled hood over the door
        with c.at((0, -.40, .16), ax=30): slope(c, .98, .98, .14, (0x4E4448, 0x5C5256, 0x403840), snow=.05)
        c.box((0, -.80, -.12), (1.98, .06, .12), cream, .02); icicles(c, -.9, .95, -.81, -.08, .24, .04, .16, .024, 6)
        for g in (-1, 1): c.line([(g * .82, -.03, -.62), (g * .82, -.22, -.46), (g * .82, -.66, -.10)], .045, cream); c.box((g * .82, -.35, -.10), (.08, .74, .09), cream, .018)
    @piece('boxes', 2.2, 3600, (-2.35, 0, 1.25 - .02, 0), (2.35, 0, 1.25 - .02, 0))
    def _(c): planter(c, 1.35, 0x2F4A5E, 5)
    @piece('own', 3, 6400, (-2.45, -1.05, 0, 8), block=True)
    def _(c):   # a sled, boots kicked off beside it, a bucket of kindling
        for g in (-1, 1): c.line([(-.62, g * .20, .05), (.45, g * .20, .05), (.72, g * .20, .13), (.86, g * .19, .30)], .024, IRON); [c.rod((x, g * .20, .05), (x, g * .18, .24), .020, oak(2)) for x in (-.45, .0, .42)]
        [c.box((.06, y, .24), (1.35, .105, .035), wood(0xB5392E, 0x86281F), .012) for y in (-.18, -.06, .06, .18)]; rope(c, [(.86, -.17, .28), (1.10, -.05, .10), (1.16, .10, .04), (.98, .20, .16), (.86, .18, .28)], .014); c.ball((-.2, 0, .29), (.36, .18, .05), snowy, .03)
        for x, y in ((1.42, -.18), (1.62, -.08)): c.ball((x, y - .07, .05), (.055, .12, .055), 0x5A3E2A, .02); c.cyl((x, y, .04), .055, .22, 0x5A3E2A, .012, r1=.062); c.torus((x, y, .26), .058, .016, 0xE8E0CC)
        c.cup((-1.15, .05, 0), .19, .30, 0x6A7A80, .02, .15); rng = np.random.default_rng(3); [c.rod((-1.15 + rng.uniform(-.08, .08), .05 + rng.uniform(-.08, .08), .1), (-1.15 + rng.uniform(-.2, .2), .05 + rng.uniform(-.2, .2), .62), .020, oak(2)) for _ in range(9)]
    VIEWS = {'front': ((0, -13, 4.4), (0, 0, 3.2)), 'left': ((-10, -9, 5), (0, 1, 3)), 'right': ((10, -9, 5), (0, 1, 3)), 'back': ((7, 16, 6), (0, 2, 3)), 'door': ((1.4, -5.6, 2.3), (0, -1, 1.9))}


# ---------------------------------------------------------------- over the road
if KEY == 'gate':   # two fieldstone feet, timber posts and a roofed beam: the town's name, lamps hung under it
    GW, GH = 6.3, 5.35   # half its width, how high the beam's underside is
    @piece('feet', 3.6, 8200, (-GW, 0, 0, 0), (GW, 0, 0, 180))
    def _(c):
        with c.at((0, -.64, 0)): Walls(.64, 1.28).footing(c, 1.54, z0=-.9)
        c.box((0, 0, -.8), (1.20, 1.20, 2.3), MORTAR, .05)
        c.box((0, 0, 1.52), (1.52, 1.52, .15), stony(STONES[2], STONES[0], 8, .5), .05); snowcap(c, -.72, .72, -.72, .72, 1.66, .15, .07, .03, 4)
    @piece('posts', 6, 9800, (0, 0, 0, 0))
    def _(c):
        q = grain(0x7A5A3C, 0x4E3826, 2, 28, .55); h = grain(0x7A5A3C, 0x4E3826, 0, 28, .55)
        for g in (-1, 1):
            c.box((g * GW, 0, 1.6), (.44, .44, GH - 1.6 + .1), q, .05); c.line([(g * (GW - .1), 0, GH - 1.45), (g * (GW - .55), 0, GH - .75), (g * (GW - 1.5), 0, GH + .02)], .14, h); c.box((g * GW, 0, GH - .10), (.62, .62, .16), q, .04)
        c.box((0, 0, GH), (2 * GW + 1.3, .40, .42), h, .05); c.box((0, 0, GH + 1.22), (2 * GW - 2.2, .26, .24), h, .04)
        for x in (-4.75, -2.78, 2.78, 4.75): c.box((x, 0, GH + .40), (.24, .24, .85), q, .03)
        for g in (-1, 1): c.line([(g * 4.6, 0, GH + .42), (g * 3.4, 0, GH + 1.24)], .10, h, n=1)
    @piece('name', 4, 6000, (0, 0, GH + .44, 0), (0, 0, GH + .44, 180), vox=.0014)
    def _(c):   # the board, a face each way
        c.box((0, -.10, .02), (5.30, .12, .78), cream, .035); c.box((0, -.15, .09), (5.13, .08, .64), painted(grain(0x2F4A3E, 0x20342C, 0, 40, .5), ('MAPLEWOOD FALLS', 0, .41, .34, 0xF4E9CF)), .03)
    @piece('leaves', 3, 5200, (0, 0, GH + 1.98, 0))
    def _(c):   # a carved maple leaf on the ridge
        L = [(0, -.42), (.05, -.10), (.34, -.16), (.30, -.03), (.56, .14), (.46, .19), (.50, .36), (.33, .33), (.29, .41), (.15, .27), (.19, .56), (.09, .51), (0, .70)]; P = L + [(-x, z) for x, z in L[::-1][1:-1]]
        c.slab(P, .13, lambda x, y, z: mix(paint(len(x), 0xC8502C), 0xE08A34, ss(z + np.abs(x) * .6, -.1, .7)), (0, 0, .28), .03); c.line([(0, -.07, -.10), (0, -.075, .85)], .018, 0x9A3820, n=1); [c.line([(0, -.075, .15 + .10 * k), (g * (.38 - .06 * k), -.07, .36 + .16 * k)], .014, 0x9A3820, n=1) for g in (-1, 1) for k in range(3)]
        snowcap(c, -.24, .24, -.08, .08, -.16, .09, .04, .02, 7)
    @piece('roof', 6, 6200, (0, 0, 0, 0), (0, 0, 0, 180))
    def _(c):
        with c.at((0, -.46, GH + 1.52), ax=34): slope(c, GW - .75, 1.12, .20, (0x54423C, 0x463632, 0x62504A), snow=.09)
        c.rod((-GW + .85, 0, GH + 1.92), (GW - .85, 0, GH + 1.92), .11, snowy, k=.10); c.box((0, -.92, GH + 1.10), (2 * GW - 1.5, .06, .14), grain(0x7A5A3C, 0x4E3826, 0, 28, .5), .02); icicles(c, -GW + .9, GW - .85, -.93, GH + 1.14, .34, .03, .13, .026, 21)
        [snowcap(c, g * 5.9 - .55, g * 5.9 + .55, -.17, .17, GH + .41, .12, .06, .02, 5) for g in (-1, 1)]
    @piece('hung', 2.2, 2600, (-3.3, 0, GH, 0), (3.3, 0, GH, 0))
    def _(c):   # a big iron lantern on a chain
        [c.torus((0, 0, -.05 - k * .085), .034, .010, IRON, axis=k % 2) for k in range(4)]; c.lathe([(0, -.36), (.04, -.38), (.24, -.50), (.25, -.54), (0, -.54)], IRON, r=.010); c.box((0, 0, -1.03), (.36, .36, .05), IRON, .012)
        for x in (-.155, .155): [c.rod((x, y, -1.0), (x, y, -.52), .015, IRON) for y in (-.155, .155)]
        c.ball((0, 0, -.42), (.15, .15, .05), snowy, .02)
    @glows('VillageLamp', 0xFFC878, 3.0, 2.0, 260, (-3.3, 0, GH, 0), (3.3, 0, GH, 0))
    def _(c): c.box((0, 0, -.96), (.26, .26, .40), 0, .03)
    LAMPS += [(-3.3, 0, GH - .8), (3.3, 0, GH - .8)]
    @piece('drift', 3, 700, (-GW, -.75, 0, 0), (GW, -.75, 0, 0), (-GW, .75, 0, 180), (GW, .75, 0, 180))
    def _(c): drift(c)
    SOLID += [(g * GW, 0, -.8, 1.35, 1.35, 7.0) for g in (-1, 1)]
    VIEWS = {'front': ((0, -14, 2.2), (0, 0, 4.2)), 'left': ((-9, -7, 2.4), (-2, 0, 4)), 'foot': ((-4, -4, 1.8), (-6.2, 0, 1.4)), 'name': ((2.4, -4, 6.0), (0, 0, 6.2))}

if KEY == 'string':   # warm bulbs slung over the road between two poles
    PW, PH = 6.0, 5.5
    def sag(u): return PH - .12 - .95 * (1 - (2 * u - 1) ** 2)
    @piece('poles', 4, 3600, (-PW, 0, 0, 0), (PW, 0, 0, 180))
    def _(c):
        q = grain(0x6A5340, 0x46362A, 2, 28, .5); c.rod((0, 0, -.7), (0, 0, PH + .15), .095, q, .070); c.ball((0, 0, PH + .19), (.11, .11, .06), snowy, .02); c.torus((0, 0, PH - .12), .095, .016, IRON); c.torus((0, 0, .55), .102, .020, IRON); c.rod((-.05, 0, PH - .12), (.14, 0, PH - .12), .014, IRON)
        c.line([(0, 0, PH - .85), (-.28, 0, PH - .55), (-.30, 0, PH - .12), (0, 0, PH - .02)], .018, IRON); c.ball((0, .05, .02), (.42, .40, .16), snowy, .04, .02, 5)
    @piece('cord', 6, 5200, (0, 0, 0, 0), vox=.0020)
    def _(c):
        N = 40; c.line([(-PW + .1 + (2 * PW - .2) * k / N, 0, sag(k / N)) for k in range(N + 1)], .013, 0x2A2A2C, n=1)
        for k in range(19): u = (k + .5) / 19; x = -PW + .1 + (2 * PW - .2) * u; c.cyl((x, 0, sag(u) - .13), .028, .11, 0x2A2A2C, .006)
    @glows('VillageLamp', 0xFFC878, 3.0, 1.2, 90, *[(-PW + .1 + (2 * PW - .2) * (k + .5) / 19, 0, sag((k + .5) / 19) - .19, 0) for k in range(19)])
    def _(c): c.ball((0, 0, 0), (.055, .055, .070), 0)
    LAMPS += [(x, 0, sag((x / PW + 1) / 2) - .35) for x in (-3.0, 3.0)]
    SOLID += [(g * PW, 0, -.5, .24, .24, 6.0) for g in (-1, 1)]
    VIEWS = {'front': ((0, -11, 2.2), (0, 0, 3.4))}


# ---------------------------------------------------------------- the yards: each its own mesh, one map for all (NoColYard_<name>)
if KEY == 'yard':
    SIZE = 2048; at = iter([(i * 7.0, 0, 0, 0) for i in range(40)])
    def yard(name, S, tris, vox=.003): MOVERS[name] = 'NoColYard_' + name; return piece(name, S, tris, next(at), vox=vox)
    @yard('fence', 3.6, 4200)
    def _(c):   # three metres of split rail
        q = weathered(0); rng = np.random.default_rng(3)
        for x in (-1.5, 0): c.box((x, 0, -.5), (.13, .12, 1.52), weathered(2), .03); c.ball((x, 0, 1.03), (.10, .09, .055), snowy, .02)
        for z in (.36, .72): c.rod((-1.55, .03, z + rng.uniform(-.03, .03)), (.04, -.03, z + rng.uniform(-.03, .03)), .052, q, .044); c.rod((-.04, .03, z + rng.uniform(-.03, .03)), (1.53, -.03, z + rng.uniform(-.03, .03)), .050, q, .046)
        for a, b in ((-1.40, -.15), (.12, 1.42)): snowcap(c, a, b, -.035, .035, .765, .06, .03, .018, 6)
    for name, col, flag in (('postred', 0xB5452F, 0xE0A62C), ('postblue', 0x3E6480, 0xB5452F), ('postgreen', 0x4E7A5E, 0xE0A62C)):
        @yard(name, 2, 2600)
        def _(c, col=col, flag=flag):   # a letter box on a post, its flag, its hat of snow
            c.box((0, .05, -.4), (.11, .11, 1.42), oak(2), .02); c.line([(0, .05, .62), (0, -.12, .86), (0, -.16, 1.0)], .035, oak(2)); c.box((0, -.06, 1.0), (.28, .52, .05), oak(1), .012)
            c.P(lambda x, y, z: smax(np.maximum(np.hypot(x, np.maximum(z - 1.19, 0)) - .125, 1.05 - z), np.abs(y + .06) - .23, .015), wood(col, tone(col, .78)), (-.15, .15, -.31, .19, 1.03, 1.34), .008); c.box((0, -.295, 1.09), (.21, .02, .17), wood(tone(col, 1.15), col), .012); c.ball((0, -.31, 1.24), .016, BRASS)
            c.box((.135, -.02, 1.16), (.014, .025, .22), flag, .005); c.box((.137, -.065, 1.31), (.014, .11, .075), flag, .006); c.ball((0, -.05, 1.33), (.12, .23, .055), snowy, .025)
    @yard('snowman', 3, 5200)
    def _(c):   # built by children: he leans, one arm up, a paint tin on his head
        c.ball((0, 0, .40), (.50, .47, .44), snowy, .03, .025, 7); c.ball((.03, 0, 1.02), (.36, .34, .32), snowy, .03, .02, 8); c.ball((.07, -.01, 1.47), (.25, .24, .235), snowy, .02, .014, 10)
        for g in (-1, 1): c.ball((.07 + g * .085, -.225, 1.52), .025, 0x2A2320)
        [c.ball((.07 + .035 * k, -.232 + .006 * k * k, 1.375 + .010 * k * k), .013, 0x2A2320) for k in range(-3, 4)]; c.rod((.07, -.22, 1.45), (.11, -.45, 1.42), .034, 0xE0762C, .007); [c.ball((.03, -.335 + .02 * k, .92 + .12 * k), .026, 0x2A2320) for k in range(3)]
        c.torus((.055, 0, 1.25), .235, .055, stripes(0x3E7D7E, 0xE8D3A0, .09), k=.01); c.box((-.13, -.27, .88), (.12, .035, .36), stripes(0x3E7D7E, 0xE8D3A0, .09, 2), .012)
        c.rod((.32, 0, 1.12), (.80, -.05, 1.62), .020, 0x5A3E2A, .012); c.line([(.62, -.03, 1.43), (.66, -.06, 1.62)], .012, 0x5A3E2A); c.rod((-.28, 0, 1.08), (-.72, -.10, .80), .020, 0x5A3E2A, .012)
        with c.at((.09, 0, 1.66), ay=9): c.lathe([(0, 0), (.17, 0), (.185, .30), (.17, .30), (.16, .04), (0, .04)], 0x8A9498, r=.008); c.torus((0, 0, .29), .18, .012, 0x6A7478); c.ball((0, 0, .27), (.15, .15, .06), snowy, .02)
    @yard('fort', 4.2, 8200)
    def _(c):   # a wall of snow bricks in a half ring, a gap to throw from, a flag of dish towel, a pile of snowballs
        for r in range(4):
            n = 11
            for k in range(n):
                a = math.radians(200 + (k + .5 * (r % 2)) * 140 / (n - 1));
                if a > math.radians(345) or (r == 3 and k % 3 == 1): continue
                with c.at((1.55 * math.cos(a), 1.55 * math.sin(a), r * .24), az=math.degrees(a) + 90): c.P(lambda x, y, z: rbox(x, y, z, (0, 0, .12), (.185, .15, .118), .045) - .016 * noise(x, y, z, 9), snowy, (-.23, .23, -.20, .20, -.02, .27), .012)
        [c.ball((-.35 + .17 * (k % 4) + .08 * (k // 4), .12 + .15 * (k // 4 % 2), .08 + .13 * (k // 7)), .092, snowy, .01, .008, 18) for k in range(11)]
        c.rod((1.42, -.55, 0), (1.46, -.58, 1.85), .022, oak(2)); c.P(lambda x, y, z: smax(np.abs(y + .58 + .05 * np.sin((x - 1.46) * 9)) - .016, np.maximum(np.abs(x - 1.80) - .32, np.abs(z - 1.60) - .20), .01), check(0xB8433A, 0xF0E8D8, .10, (0, 2)), (1.44, 2.14, -.68, -.48, 1.38, 1.82), .008)
    @yard('table', 3.4, 5600)
    def _(c):   # a picnic table: a flask, mugs, a tin of biscuits
        q = weathered(0)
        for k in range(5): c.box((0, -.32 + k * .16, .72), (1.9, .145, .05), q, .014)
        for g in (-1, 1): [c.box((0, g * (.66 + .15 * k), .42), (1.9, .135, .045), q, .014) for k in range(2)]; c.box((g * .68, 0, .37), (.08, 1.62, .06), weathered(1), .014); c.box((g * .68, 0, .66), (.08, .80, .07), weathered(1), .014); [c.line([(g * .68, s * .62, -.1), (g * .68, s * .22, .70)], .045, weathered(2), n=1) for s in (-1, 1)]
        snowcap(c, -.92, -.15, -.36, .36, .77, .08, .04, .02, 5); snowcap(c, .1, .9, .62, .84, .465, .06, .03, .015, 7)
        c.cyl((.32, .05, .77), .055, .26, 0x4E7A5E, .012); c.cyl((.32, .05, 1.03), .042, .07, 0xC0C4C6, .01); [c.cup((x, y, .77), .042, .085, col, .009, fill=0x3A2014) for x, y, col in ((.10, -.12, 0xB8433A), (.52, -.18, 0xE0A62C), (.62, .12, 0x3E6480))]; c.cyl((.78, -.05, .77), .10, .07, 0xB5452F, .01)
    @yard('woodpile', 3, 6400)
    def _(c): logs(c, 9, 5, -.8, .24, 9)
    @yard('haybale', 2.6, 3200)
    def _(c):
        hay = lambda x, y, z: mix(mix(paint(len(x), 0xD4B060), 0xA8843A, .7 * ss(noise(x * .4, y * 2, z * 2.4, 24), -.1, .7)), 0xEBD594, .4 * ss(noise(x, y, z, 40), .3, 1))
        c.P(lambda X, Y, Z: rbox(X, Y, Z, (0, 0, .24), (.56, .30, .24), .06) - .014 * noise(X, Y, Z, 26), hay, (-.64, .64, -.38, .38, -.05, .54), .01); [c.box((g * .27, 0, -.002), (.022, .625, .492), hemp, .008) for g in (-1, 1)]; snowcap(c, -.44, .30, -.20, .22, .47, .07, .035, .02, 6)
    @yard('sleds', 3, 5600)
    def _(c):   # a toboggan stood up in a drift, a saucer leaning on it
        with c.at((0, .10, -.1), ax=-10): [c.box((-.18 + k * .09, 0, 0), (.082, .025, 1.45), oak(2), .010) for k in range(5)]; [c.box((0, -.02, z), (.46, .03, .05), oak(), .010) for z in (.35, .80, 1.25)]; c.P(lambda x, y, z: smax(np.abs(np.hypot(y + .13, z - 1.43) - .13) - .014, np.maximum(np.abs(x) - .225, np.maximum(1.42 - z, y - .02)), .006), oak(), (-.25, .25, -.30, .04, 1.40, 1.60), .006)
        with c.at((.42, -.20, .42), ax=74): c.P(lambda x, y, z: smax(np.abs(z - .55 * (x * x + y * y)) - .014, np.hypot(x, y) - .38, .01), 0x3E6FA8, (-.41, .41, -.41, .41, -.04, .14), .006); c.torus((0, 0, .08), .375, .020, 0x2E5480)
        c.ball((.05, .05, 0), (.60, .42, .20), snowy, .04, .02, 6)
    @yard('birdhouse', 2, 3000)
    def _(c):
        c.box((0, 0, -.5), (.10, .10, 2.35), weathered(2), .02); c.box((0, 0, 1.80), (.30, .26, .34), wood(0xD9983A, 0xB07A28), .015); c.slab([(-.15, 0), (.15, 0), (0, .15)], .26, wood(0xD9983A, 0xB07A28), (0, 0, 2.13), .01)
        c.ball((0, -.125, 1.98), (.045, .02, .045), 0x201C1A); c.rod((0, -.13, 1.88), (0, -.22, 1.88), .010, oak(1))
        for g in (-1, 1):
            with c.at((g * .115, 0, 2.215), ay=g * 45): c.box((0, 0, 0), (.31, .36, .028), 0x5A4438, .008); c.box((0, 0, .02), (.29, .34, .045), snowy, .02)
    @piece('rest', 2, 100, (0, 8, 0, 0))   # what build() joins into the one mesh the game never shows
    def _(c): c.ball((0, 0, .1), .1, SNOW)
    VIEWS = {'a': ((10, -13, 6), (10, 0, .5)), 'b': ((31, -13, 6), (31, 0, .5)), 'c': ((52, -13, 6), (52, 0, .5)), 'd': ((73, -13, 6), (73, 0, .5))}


if __name__ == '__main__':
    S_.build('way_' + KEY, views=VIEWS, movers=MOVERS, size=SIZE, solids=lambda: [*rooms(), *marks()])
