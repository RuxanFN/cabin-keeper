"""
The mountain inn in clay (Christian, 2026-12-22): the 1.0 cabin on the same measurements, modelled the way the town's stores are.

  blender.exe -b --factory-startup --python blender/build_cabin_clay.py -- --set shell   (and --set furn, side by side: 4 to 10 minutes; --set firebox: 1)
  a look without baking: --only porch,door,Item_bed --preview <path> --views porch,f0

Only what changed is made again (clay_cache.py): the shell is four maps, baked apart (map_of) and put in the one glb,
so a change to a window bakes the windows' map alone. `--colours`: only the slots' colours, straight into the built glbs, in
seconds. `--draft`: a quick coarse build into blender/draft/, never into the game. `--fresh`: ignore the cache. `--gpu`.

Writes godot/assets/models/clay_cabin.glb (shell), clay_furniture.glb (furn) and clay_firebox.glb (firebox: a map of its own, you look at it from close by). The shell, porch, door, window frames, peg rail, skirt and woodpile slats are
sculpted here (clay_kit.py); the furniture (clay_furniture.py) is resculpted part by part from the 1.0 models.

Unlike the stores (one baked material each), every surface keeps the 1.0 material NAME (LogA, Floor1, WoodDark, RugC...), because
decor.gd repaints the cabin by those names. A material is its plain colour times a shared grey map (`...Clay`: grain, creases,
thumb marks) plus a shared normal map, so a bought colour or pattern keeps the clay under it.
Blender's axes, the cabin's own space: x right, z up, the front door faces -Y (the game's z is -y).

The outside was redesigned on 2026-12-28 (Kevin; cabin_rough.py is the plain study of it): a 2 m front window, three square posts
on fieldstone feet, a timber gable over the door, green trim, a mended place in the roof, snow the wind has shaped and a taller
chimney that leans. Footprint, log rows, floor, roof slopes, door and side windows are as they were.
"""
import json, os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *
import clay_cache
from mathutils import Matrix, Vector
ASSETS = os.path.join(HERE, '..', 'assets')
RX = lambda a: Matrix.Rotation(a, 4, 'X')
RZ = lambda a: Matrix.Rotation(a, 4, 'Z')
AT = lambda x, y, z: Matrix.Translation((x, y, z))

# ---------------------------------------------------------------- tones: what multiplies a slot's colour (1 = as it is)
SHADE = (.50, .43, .38)   # a wood's dark streaks
def tone(n, dark, t): t = np.clip(t, 0, 1).reshape(-1, 1); return np.ones((n, 3)) * (1 - t) + np.array(dark) * t
def woodtone(axis=0, f=26, amt=.42, seed=0.0):
    """Long wandering streaks along an axis, over broad soft patches."""
    def c(x, y, z):
        a = [x + seed, y + seed * .7, z - seed]; l = a.pop(axis)
        return tone(len(x), SHADE, .16 * ss(noise(x + seed, y, z, 2.3), 0, 1)) * wood_tone(l, a[0], a[1], amt / .42)[:, None]
    return c
def mottle(f=9, amt=.3, dark=(.62, .58, .55)): return lambda x, y, z: tone(len(x), dark, amt * ss(noise(x, y, z, f), -.1, 1))
SNOWTONE = lambda x, y, z: tone(len(x), (.80, .86, .94), .45 * ss(noise(x, y, z, 5), 0, 1))
WOODS = ('LogA', 'LogB', 'LogC', 'LogEnd', 'Floor1', 'Floor2', 'Floor3', 'Plank', 'Plank2', 'Beam', 'Wood', 'WoodLight', 'WoodDark', 'DoorWood', 'DoorWood2',
         'RoofA', 'RoofB', 'DeckA', 'DeckB', 'Timber', 'TrimGreen', 'DoorGreen', 'DoorGreen2')


class Part(Big):
    """A Big whose colours are slots: 'Beam', or ('Beam', tone function)."""
    def __init__(s, name, S=3.0, vox=.004, tris=600): super().__init__(name, S, vox, tris); s.slots = []
    def P(s, d, col, box, k=.003):
        slot, t = col if isinstance(col, tuple) else (col, None)
        if t is None: t = SNOWTONE if slot == 'Snow' else woodtone() if slot in WOODS else mottle()
        s.slots.append(slot); super().P(d, t, box, k)

def sculpt_slots(c):
    """One dense mesh per slot of a Part, shaded by all of it; what is buried in the other slots is dropped."""
    out = []
    for slot in dict.fromkeys(c.slots):
        sub = Clay('%s|%s' % (c.name, slot), c.vox, c.tris); sub.parts = [p for p, q in zip(c.parts, c.slots) if q == slot]
        other = [p for p, q in zip(c.parts, c.slots) if q != slot]; o = sculpt(sub); low = o['low']; me = o.data; n = len(me.vertices)
        if other:
            co, nn = np.empty(n * 3, np.float32), np.empty(n * 3, np.float32); me.vertices.foreach_get('co', co); me.vertices.foreach_get('normal', nn)
            co, nn = co.reshape(-1, 3), nn.reshape(-1, 3); co[:, 2] += low; order = np.lexsort((co[:, 0] // .1, co[:, 1] // .1, co[:, 2] // .1)); dark, deep = np.ones(n, np.float32), np.zeros(n, bool)
            def look(ii):
                deep[ii] = scene(other, *co[ii].T) < -.004
                for h, w in ((.006, .34), (.022, .30)): dark[ii] *= 1 - w * (1 - ss(scene(other, *(co[ii] + nn[ii] * h).T) / h, .1, .95))
            with ThreadPoolExecutor(CPU) as ex: list(ex.map(look, np.array_split(order, max(1, n // 4000))))
            a = me.color_attributes['Col']; v = np.empty(n * 4, np.float32); a.data.foreach_get('color', v); v = v.reshape(-1, 4); v[:, :3] *= dark[:, None]; a.data.foreach_set('color', v.ravel()); a = me.attributes['Dark']; v = np.empty(n, np.float32); a.data.foreach_get('value', v); a.data.foreach_set('value', v * dark)
            q = np.empty(len(me.polygons) * 4, np.int32); me.loops.foreach_get('vertex_index', q); gone = deep[q.reshape(-1, 4)].all(1); it = iter(gone); cull(o, lambda c_, n_: gone)
        o['S'] = c.S; out.append((slot, o))
    return out


# ---------------------------------------------------------------- the pieces
PIECES = {}   # name -> (group, build(Part), S, vox, triangles, [(node, matrix, slot or None)], hide)
def piece(group, name, tris, places, S=3.0, vox=.004, hide=None):
    def reg(f): PIECES[name] = (group, f, S, vox, tris, places, hide); return f
    return reg
rng = np.random.default_rng(11)
def any_of(*s): return s[int(rng.integers(len(s)))]

H, ROW, R = 2.8, .28, .150
WIN_FRONT, DOOR, WIN_LEFT, WIN_RIGHT = (-2.05, 2.0, 1.0, 2.05), (2.0, 1.1, 0, 2.15), (.3, 1.3, 1.0, 2.05), (-1.9, 1.0, 1.1, 1.95)   # centre, width, y0, y1 along the game's x or z: build_cabin.py, inn_dress.gd WINDOWS

def log(c, L, r, seed, ends=.03):   # a rolled log along x: lumps, thumb dents, a few knots
    q = np.random.default_rng(int(seed * 1000)); K = [(q.uniform(-L / 2 + .3, L / 2 - .3), q.choice([-1, 1]) * q.uniform(.7, 1.3) + (0 if q.random() < .5 else pi), q.uniform(.030, .045)) for _ in range(max(1, int(L / 1.1)))]
    t = woodtone(0, 24, .40, seed * 1.7)
    def knot(x, y, z): a = np.arctan2(y, z); return [(np.hypot(x - kx, (((a - ka + pi) % tau) - pi) * r) / kr) for kx, ka, kr in K]
    def d(x, y, z):
        e = np.hypot(y, z) - r - .0045 * noise(x + seed, y, z, 5) - .002 * noise(x - seed, y, z, 15)
        for k in knot(x, y, z): e = e - .007 * bump(k, 0, .9) + .005 * bump(k, 1.25, .28)
        return smax(e, np.abs(x) - L / 2, ends)
    def col(x, y, z):
        q = t(x, y, z)
        for k in knot(x, y, z): q = q * tone(len(x), (.50, .42, .36), .75 * bump(k, 0, .55) + .5 * bump(k, 1.25, .22))
        return q * tone(len(x), (.45, .40, .37), .55 * ss(np.abs(z) / r, .80, .97))   # dark where it lies on the next one
    c.P(d, (None, col), (-L / 2, L / 2, -r - .015, r + .015, -r - .015, r + .015))

LOGS, ENDS, ROPES = {}, [], []   # length -> places
def lay(node, axis, fixed, y, s, e, r=R, end=(True, True), slot=None):   # axis 'x' or 'z' in the game's frame
    L = round(e - s, 3); m = (s + e) / 2; turn = (pi if rng.random() < .5 else 0); roll = pi if rng.random() < .5 else 0
    M = (AT(m, -fixed, y) if axis == 'x' else AT(fixed, -m, y) @ RZ(pi / 2)) @ RZ(turn) @ RX(roll)
    LOGS.setdefault((L, r), []).append((node, M, slot or any_of('LogA', 'LogB', 'LogC')))
    for on, p, g in ((end[0], s, -1), (end[1], e, 1)):
        if on:
            B = AT(p, -fixed, y) @ RZ(0 if g > 0 else pi) if axis == 'x' else AT(fixed, -p, y) @ RZ(-pi / 2 if g > 0 else pi / 2)
            ENDS.append((node, B @ RX(rng.uniform(0, tau)) @ Matrix.Scale(r / R, 4), None))
def wall(axis, fixed, a0, a1, openings, even):
    def spans(y):
        S = [(a0 - .27, a1 + .27)]
        for c, w, y0, y1 in openings:
            if y0 - .05 <= y <= y1 + .05: S = [q for s, e in S for q in ((s, min(e, c - w / 2 - .03)), (max(s, c + w / 2 + .03), e)) if q[1] - q[0] > .05]   # cut behind the frame
        return S
    ys = [(.14 + k * ROW + (0 if even else ROW / 2), R) for k in range(10)]; ys = [q for q in ys if q[0] <= H + .1]
    if not even: ys.insert(0, (.075, .095))
    for y, r in ys:
        for s, e in spans(y): lay('Cabin_shell', axis, fixed, y, s, e, r, (s < a0, e > a1))
    for (y, r), (y2, r2) in zip(ys, ys[1:]):
        for s, e in spans(y):
            for s2, e2 in spans(y2):
                u, v = max(s, s2, a0 + .05), min(e, e2, a1 - .05)
                if v - u > .1: ROPES.extend((axis, fixed + g * .078, (y + r + y2 - r2) / 2, u, v) for g in (-1, 1))
wall('x', 3.1, -4.2, 4.2, [WIN_FRONT, DOOR], True); wall('x', -3.1, -4.2, 4.2, [], True)
wall('z', -4.1, -3.0, 3.0, [WIN_LEFT], False); wall('z', 4.1, -3.0, 3.0, [WIN_RIGHT], False)
for bx in (-2.6, 0, 2.6): lay('Cabin_shell', 'z', bx, 2.73, -3.05, 3.05, .1, (False, False))
lay('Cabin_shell', 'x', 0, 4.16, -4.3, 4.3, .11)
for (L, r), P in LOGS.items():
    n = min(3, (len(P) + 3) // 4)
    for v in range(n): piece('shell' if P[0][0] == 'Cabin_shell' else 'porch', 'log%d_%d_%d' % (L * 1000, r * 1000, v), 70 + 120 * L, P[v::n])(lambda c, L=L, r=r, v=v: log(c, L, r, v * 3.3 + L + r * 10))
@piece('shell', 'logend', 300, ENDS, S=1.5)
def _(c):   # the sawn end, its rings a rolled string
    c.P(lambda x, y, z: smax(np.hypot(y, z) - .122 - .004 * noise(x, y, z, 9), np.abs(x - .002) - .013, .012), ('LogEnd', mottle(20, .25)), (-.02, .02, -.14, .14, -.14, .14))
    c.line([(.016, t * .0135 * math.cos(t * 1.15), t * .0135 * math.sin(t * 1.15)) for t in np.linspace(.6, 7.6, 34)], .0065, 'LogRing', n=2)

for i, (lo, hi) in enumerate(((0, 1.2), (1.2, 2.6), (2.6, 5.9), (5.9, 9))):   # the clay between the logs: ropes pressed into the grooves
    P = [q for q in ROPES if lo < q[4] - q[3] <= hi]
    if not P: continue
    L = max(q[4] - q[3] for q in P)
    pl = [('Cabin_shell', (AT((u + v) / 2, -f, y) if a == 'x' else AT(f, -(u + v) / 2, y) @ RZ(pi / 2)) @ RZ(pi * int(rng.integers(2))) @ Matrix.Diagonal(((v - u) / L, 1, 1, 1)), 'in:Chink' if abs(f) < (3.1 if a == 'x' else 4.1) else None) for a, f, y, u, v in P]   # dark in the room, pale outside
    piece('shell', 'rope%d' % i, 40 + 50 * L, pl)(lambda c, L=L, i=i: c.P(lambda x, y, z: smax(np.hypot(y, z * 1.15) - .034 - .005 * noise(x + i, y, z, 9) - .003 * noise(x, y, z, 23), np.abs(x) - L / 2, .02), ('Chink', mottle(12, .35)), (-L / 2, L / 2, -.045, .045, -.045, .045)))

def board(c, L, w, t, seed, slot='Floor1', amt=.45, r=.018):   # a fat plank along x, its middle on the origin
    g = woodtone(0, 34, amt, seed)
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, 0), (L / 2, w / 2, t / 2), min(r, t * .45)) - .0016 * noise(x + seed, y, z, 11) + .001, (slot, g), (-L / 2, L / 2, -w / 2, w / 2, -t / 2, t / 2))
def floor(node, group, tag, x0, rows, w, z0, top, t, runs, slots, lengths, tris, amt=.45):
    P = {(L, v): [] for L in lengths for v in range(2)}
    for r in range(rows):
        x = x0
        for L in runs[r % len(runs)]: P[L, int(rng.integers(2))].append((node, AT(x + L / 2, -(z0 + (r + .5) * w), top - t / 2) @ RZ(pi * int(rng.integers(2))), any_of(*slots))); x += L
    for (L, v), pl in P.items():
        if pl: piece(group, '%s%d_%d' % (tag, L * 100, v), tris * L, pl, S=2.4)(lambda c, L=L, v=v: board(c, L - .010, w - .010, t, L + v * 5, amt=amt))
for _ in range(76): rng.integers(2), rng.integers(2), any_of(0, 0, 0)   # what the 20 wide boards of before drew, so everything made after them stays as it was
kept = rng.bit_generator.state
floor('Cabin_shell', 'shell', 'board', -4.2, 30, 6.4 / 30, -3.2, -.001, .05, [(2.8, 2.8, 2.8), (1.4, 2.8, 2.1, 2.1), (2.1, 2.8, 2.1, 1.4), (2.8, 1.4, 1.4, 2.8), (1.4, 2.1, 2.1, 2.8)], ('in:Floor1', 'in:Floor2', 'in:Floor3'), (1.4, 2.1, 2.8), 40, .7)
rng.bit_generator.state = kept
floor('Cabin_porch', 'porch', 'deck', -4.4, 7, .28, 3.22, .075, .055, [(4.4, 4.4), (2.2, 4.4, 2.2), (4.4, 2.2, 2.2)], ('DeckA', 'DeckB', 'DeckA'), (2.2, 4.4), 40)
piece('shell', 'subfloor', 40, [('Cabin_shell', AT(0, 0, -.13), None)], S=8)(lambda c: c.box((0, 0, .005), (8.4, 6.4, .08), 'FloorDark', .02))
piece('porch', 'subdeck', 40, [('Cabin_porch', AT(0, -4.2, 0), None)], S=8)(lambda c: c.box((0, 0, -.04), (8.8, 2.0, .06), 'FloorDark', .02))

# ---- gables and roof
def gable(c, odd):
    for i in range(25):
        a = -3.25 + i * .26; top = 1.55 * (1 - abs(a + .13) / 3.3)
        if i % 2 == odd and top > .05: c.box((a + .125, 0, -.03), (.252, .18, top + .03), ('Plank2' if odd else 'Plank', woodtone(2, 24, .45, i * 1.3)), .03, .003, .004)
for odd in (0, 1): piece('shell', 'gable%d' % odd, 1000, [('Cabin_shell', AT(g * 4.1, 0, H) @ RZ(g * pi / 2), None) for g in (-1, 1)])(lambda c, odd=odd: gable(c, odd))
PEAK, RUN = H + 1.55, 3.75
RISE = 1.55 * RUN / 3.3; SL, ANG = math.hypot(RUN, RISE) + .12, math.atan2(RISE, RUN)
SLOPE = lambda front, up=0: AT(0, -RUN / 2 if front else RUN / 2, PEAK - RISE / 2 + .08 + up) @ RX(ANG if front else -ANG)   # a slope's own frame: y up the roof (or down it), z out of it
def planks(node, group, tag, L, w, t, frames, n=3):
    P = [(node, F @ AT(-4.5 + (i + .5) * .75, 0, 0) @ RZ(pi / 2 + pi * int(rng.integers(2))), any_of('RoofA', 'RoofB')) for F in frames for i in range(12)]
    for v in range(n): piece(group, '%s%d' % (tag, v), 260 if L > 3 else 160, P[v::n])(lambda c, v=v: board(c, L, w, t, v * 4.1 + L, 'RoofA', .5, .035))
planks('Cabin_shell', 'shell', 'roofplank', SL, .738, .14, [SLOPE(True), SLOPE(False)])
piece('shell', 'roofdeck', 30, [('Cabin_shell', SLOPE(f), None) for f in (True, False)], S=8)(lambda c: c.box((0, 0, -.03), (9.0, SL - .02, .07), 'Plank2', .01))
CEIL = 3.16 * (SL - .12) / RUN   # the ceiling: narrow boards under the roof's own planks, inside the walls only
CEILING = [('Cabin_shell', SLOPE(f) @ AT(-4 + (i + .5) * .25, (1 if f else -1) * (SL - .12) / RUN * .295, -.088) @ RZ(pi / 2), ('in:Plank', 'in:Plank2', 'in:Plank')[(i * 7 + f) % 3]) for f in (True, False) for i in range(32)]
for v in range(4): piece('shell', 'ceiling%d' % v, 90, CEILING[v::4], S=2.4)(lambda c, v=v: board(c, CEIL, .242, .04, v * 3.7 + 11, amt=.6))
def snowroof(c, lx, ly, th, roll, up=1):   # up: which end of y is the eave
    e = up * (ly / 2 - .03)
    c.P(lambda x, y, z: smin(rbox(x, y, z, (0, 0, 0), (lx / 2, ly / 2, th / 2), th * .48), cap(x, y, z, (-lx / 2 + roll, e, .01), (lx / 2 - roll, e, .01), roll, roll), .12) - .032 * noise(x, y, z * 0, 1.5) - .012 * noise(x + 3, y, z * 0, 4.3), 'Snow', (-lx / 2 - .06, lx / 2 + .06, -ly / 2 - roll - .06, ly / 2 + roll + .06, -th / 2 - roll, th / 2 + roll + .05), .02)
piece('shell', 'snowback', 2600, [('Cabin_shell', SLOPE(False, .19), None)], S=5)(lambda c: snowroof(c, 9.2, SL + .10, .24, .17))

# ---- the front of the roof: one height for boards and snow (main slope, porch roof, gable)
SL_, PT = 1.55 / 3.3, math.tan(.18)
GX, GHALF, GEAVE, GP, GFRONT = 2.0, 2.55, 2.50, math.tan(math.radians(23.5)), -5.50   # the gable: middle (the door's), half width, eave, slope, front edge
POSTS, POST_Y = (-4.25, -.25, 4.25), -4.98   # the two right ones stand evenly either side of the door
porch_top = lambda y: 2.681 + PT * (y + 4.25)
under = lambda y: np.maximum(4.507 - SL_ * np.abs(y), porch_top(y))   # the boards' top without the gable
gable_top = lambda x: GEAVE + (GHALF - np.abs(x - GX)) * GP
BARE = ((-1.62, -3.30, .92, .50),)   # x, y, half sizes: the mended place, where the snow slid off
def snow_depth(x, y):   # the wind comes from the right: thin there, banked up over the left eave
    d = .205 - .020 * x + .060 * noise(x, y * 1.4, 0 * x, 1.1) + .028 * noise(x + 5, y, 0 * x, 2.9) + .010 * noise(x, y + 3, 0 * x, 7) + .10 * ss(-y, 3.0, 4.6) * ss(-x, .8, 2.4)
    for bx, by, a, b in BARE:
        e = np.hypot((x - bx) / a, (y - by) / b) + .30 * noise(x, y, 0 * x, 2.3) + .14 * noise(x + 2, y, 0 * x, 6); d = np.minimum(d, d * ss(e, .90, 1.5) - .07 * (1 - ss(e, .80, 1.05)))
    edge = np.minimum(4.62 - np.abs(x), y + 5.42 + .11 * ss(x, -.75, -.45))
    return np.where(d > 0, d * np.sqrt(np.clip(edge / .15, 0, 1)), d)
def snowfront(c):
    def d(x, y, z):
        base = np.maximum(under(y), gable_top(x)); top = smax(under(y), gable_top(x), .42) + snow_depth(x, y)
        return np.maximum(np.maximum((z - top) * .88, (base - .035 - z) * .88), np.maximum(np.maximum(np.abs(x) - 4.62, y - .14), -5.42 - .11 * ss(x, -.75, -.45) - y))
    c.P(d, 'Snow', (-4.64, 4.64, -5.56, .16, 2.30, 4.95))
piece('shell', 'snowfront', 5200, [('Cabin_shell', Matrix.Identity(4), None)], S=5)(snowfront)
def bar(c, p, q, w, h, col, r=.022, up=(0, -1, 0), sag=.002):   # a squared timber from p to q: h thick along `up`, w across
    p, q = Vector(p), Vector(q); X = (q - p).normalized(); Y = Vector(up); Y = (Y - X * Y.dot(X)).normalized(); L = (q - p).length; old = c.R, c.t
    c.t = c.R @ (np.array((p + q) / 2) / c.S) + c.t; c.R = c.R @ np.array(Matrix((X, Y, X.cross(Y))).transposed())
    c.box((0, 0, -w / 2), (L, h, w), col, r, .003, sag); c.R, c.t = old
TRIM = lambda i: ('TrimGreen', woodtone(0, 34, .34, i * 2.3))
@piece('shell', 'rakes', 900, [('Cabin_shell', Matrix.Identity(4), None)], S=3)
def _(c):   # green boards up the roof's ends
    for g in (-1, 1):
        for i, y in enumerate((-3.80, 3.80)): bar(c, (g * 4.545, 0, 4.375), (g * 4.545, y, 4.375 - 3.80 * SL_), .25, .075, TRIM(i + g), up=(1, 0, 0))
        c.box((g * 4.555, 0, 4.225), (.09, .20, .26), TRIM(5), .03)   # the peak's block
    bar(c, (-4.54, 3.84, 4.385 - 3.8 * SL_), (4.54, 3.84, 4.385 - 3.8 * SL_), .20, .06, TRIM(7))
@piece('shell', 'mended', 420, [('Cabin_shell', AT(-1.75, 0, 0), None)], S=2)
def _(c):   # three odd boards nailed over a leak
    for k, (dx, l, a) in enumerate(((-.05, 1.02, 1.6), (.06, .88, -2.0), (-.02, 1.0, 1.0))):
        y = -3.45 + k * .245
        with c.at((dx, y, 4.507 + SL_ * y + .024), ax=math.degrees(math.atan(SL_))):
            with c.at(az=a): c.box((0, 0, -.024), (l, .215, .048), ('Timber', woodtone(0, 34, .55, k * 3.1)), .016, .002, .003); [c.ball((g * (l / 2 - .07), e, .026), .013, 'Iron') for g in (-1, 1) for e in (-.055, .055)]
piece('shell', 'rafter', 60, [('Cabin_shell', AT(-3.9 + i * 1.56, -g * 3.25, PEAK - RISE + .0) @ RZ(0 if g > 0 else pi), None) for i in range(6) for g in (1, -1)], S=1.5)(lambda c: c.box((0, 0, -.07), (.13, .42, .13), ('Beam', woodtone(1, 40)), .03))
def icicle(c, L, r):   # a fat drip with a waist, its root in the eave
    c.lathe([(0, .05), (r * 1.5, .05), (r * 1.15, -.02), (r * .82, -L * .35), (r * .62, -L * .62), (r * .25, -L * .92), (0, -L)], ('Ice', mottle(14, .2, (.75, .84, .92))), r=.006)
def ice_run(node, group, tag, x0, x1, y, z, base):
    P = {k: [] for k in range(4)}; x = x0 + .1
    while x < x1:
        edge = 1 - min(x - x0, x1 - x) / ((x1 - x0) / 2); lead = 1 + .5 * edge * edge
        for j in range(int(rng.integers(1, 4))):
            k = int(rng.integers(4)); P[k].append((node, AT(x + j * .085, y + rng.uniform(-.012, .012), z) @ RZ(rng.uniform(0, tau)) @ Matrix.Diagonal((1, 1, lead * rng.uniform(.85, 1.1), 1)), None))
        x += rng.uniform(.34, .72)
    for k, L in enumerate((1.25, .8, .55, .38)): piece(group, '%s%d' % (tag, k), 64, P[k], S=1.2, vox=.0032)(lambda c, L=L: icicle(c, base * L, .017 + .014 * L))
ice_run('Cabin_shell', 'shell', 'ice', -4.4, 4.4, 3.80, PEAK - RISE - .03, .26)

# ---- the fireplace: plump fieldstones in mortar
STONE = ('Stone1', 'Stone2', 'Stone3', 'Stone4')
def stones(c, x0, x1, z0, z1, y0, y1, row, seed, flat=False, back=0):   # y0 the face (toward -Y), y1 the back; `back` stands its stones proud there too
    q = np.random.default_rng(seed); n = max(1, round((z1 - z0) / row)); h = (z1 - z0) / n; last = None
    c.box(((x0 + x1) / 2, (y0 + y1) / 2 + .012, z0), (x1 - x0 - .05, y1 - y0 - .02, z1 - z0 - (.012 if flat else 0)), ('Mortar', mottle(20, .3)), .02)
    for k in range(n):
        m = max(1, round((x1 - x0) / (row * q.uniform(1.25, 1.75)))); w = q.uniform(.75, 1.25, m); e = x0 + (x1 - x0) * np.concatenate([[0], np.cumsum(w / w.sum())])
        for a, b in zip(e, e[1:]):
            s = q.choice([v for v in STONE if v != last]); last = s; out = q.uniform(.012, .045); hh = h - .012 - (0 if flat else q.uniform(0, .02)); ww = b - a - .014; sd = q.uniform(0, 9)
            C = ((a + b) / 2, (y0 - out + y1 + back) / 2, z0 + (k + .5) * h); rr = min(ww, hh) * (.30 if flat else .42)
            c.P(lambda x, y, z, C=C, ww=ww, hh=hh, rr=rr, d=y1 + back - y0 + out, sd=sd: rbox(x, y, z, C, (ww / 2, d / 2, hh / 2), rr) - .005 * noise(x + sd, y, z, 9), (str(s), mottle(11, .4)), (a, b, y0 - out - .01, y1 + back + .01, z0 + k * h, z0 + (k + 1) * h), .002)
def cobbles(c, region, box, size, face, seed, depth, out, clip=None, dome=None, slots=('in:Stone1', 'in:Stone2', 'in:Stone3', 'in:Stone4'), gap=-.004, soft=.062):
    """Round field stones packed over a face, big and small. region(u, v): the face's outline, negative inside; face(x, y, z) -> u, v along it and n out of it."""
    q = np.random.default_rng(seed); u0, u1, v0, v1 = box; T = q.uniform((u0, v0), (u1, v1), (9000, 2)); T = T[region(T[:, 0], T[:, 1]) < -.02]; P, R = [], []
    for t in T:
        r = size * q.uniform(.62, 1.30) / 2
        if all(math.hypot(*(t - o)) > (r + e) * .96 for o, e in zip(P, R)): P.append(t); R.append(r)
    P, R = np.array(P), np.array(R)
    for _ in range(3):   # settle them: each to the middle of what is nearest to it
        near = ((T[:, None] - P[None]) ** 2).sum(2) / R[None] ** 2; own = near.argmin(1); P = np.array([T[own == i].mean(0) if (own == i).any() else P[i] for i in range(len(P))])
    last = None
    for i, (o, r) in enumerate(zip(P, R)):
        D = P - o; L = np.hypot(*D.T); N = [(D[j] / L[j], L[j] * r / (r + R[j])) for j in np.argsort(L)[1:12]]; slot = str(q.choice([e for e in slots if e != last])); last = slot; sd = q.uniform(0, 9); up = q.uniform(.75, 1.15); inr = min(e for _, e in N)
        def f(x, y, z, o=o, N=N, sd=sd, up=up, inr=inr):
            u, v, n = face(x, y, z); d = region(u, v)
            for g, e in N: d = smax(d, (u - o[0]) * g[0] + (v - o[1]) * g[1] - e + gap, soft)
            d = d - .005 * noise(x + sd, y, z, 7)
            h = out * up * np.sqrt(np.clip(1 - (1 - np.clip(-d / (inr * .95), 0, 1)) ** 2, 0, 1)) if dome is None else dome * (np.sqrt(np.clip(1 - (1 - np.clip(-d / .045, 0, 1)) ** 2, 0, 1)) - 1)
            d = np.maximum(np.maximum(d, (n - h - .003 * noise(x, y + sd, z, 15)) * .7), -(n + depth))
            return d if clip is None else np.maximum(d, clip(x, y, z))
        m = max(e for _, e in N) * 1.25 + .03; yield o, m, f, (slot, mottle(9, .5, (.60, .57, .55)))
def arch(u, v, r=.30): a, b = np.abs(u) - .71 + r, v - 1.14 + r; return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0) - r   # the fire's opening, its upper corners round
def wide(z): return np.where(z < 1.55, 1.19 + .05 * (1 - ss(z, .14, .60)), .77 + .27 * (1 - ss(z, 1.60, 2.45)))   # the breast draws in like a bottle above the mantel
UNDER = lambda x, y, z: (z - (H + 1.55 * (1 - (y + 2.68) / 3.3)) - .05) * .9   # up to the ceiling, and no further
@piece('shell', 'hearth', 3400, [('Cabin_shell', AT(0, 2.5, 0), None)], S=2.5, hide=lambda x, y, z, n: (z < .004) & (n[:, 2] < -.5))
def _(c):   # big flat stones, worn round at the edge
    reg = lambda u, v: rbox(u, v, 0 * u, (0, 0, 0), (1.43, .51, 1), .10); c.box((0, 0, 0), (2.78, .94, .115), ('in:Mortar', mottle(20, .3)), .04)
    for o, m, f, col in cobbles(c, reg, (-1.43, 1.43, -.51, .51), .40, lambda x, y, z: (x, y, z - .142), 5, .16, 0, dome=.030, gap=.005, soft=.035): c.P(f, col, (o[0] - m, o[0] + m, o[1] - m, o[1] + m, 0, .16), .002)
@piece('shell', 'breast', 17000, [('Cabin_shell', AT(0, 2.68, 0), None)], S=2.5)
def _(c):   # round field stones: the piers and the arch over the fire, then the breast up to the ceiling; its back is against the wall
    low = lambda u, v: smax(smax(np.abs(u) - wide(v), np.maximum(v - 1.51, .135 - v), .02), -arch(u, v), .02); top = lambda u, v: smax(np.abs(u) - wide(v), 1.60 - v, .02)
    M = ('in:Mortar', mottle(20, .3))
    c.P(lambda x, y, z: np.maximum(low(x, z) + .035, np.abs(y - .02) - .30), M, (-1.3, 1.3, -.30, .34, .12, 1.54), .003)
    c.P(lambda x, y, z: np.maximum(np.maximum(top(x, z) + .035, np.abs(y - .07) - .25), UNDER(x, y, z)), M, (-1.1, 1.1, -.20, .34, 1.58, 3.3), .003)
    for reg, box, y0, sd in ((low, (-1.26, 1.26, .13, 1.51), -.32, 3), (top, (-1.06, 1.06, 1.60, 3.24), -.21, 4)):
        for o, m, f, col in cobbles(c, reg, box, .215, lambda x, y, z, y0=y0: (x, z, y0 - y), sd, .16, .075, UNDER): c.P(f, col, (o[0] - m, o[0] + m, y0 - .10, y0 + .17, o[1] - m, o[1] + m), .002)
        for g in (-1, 1):
            side = lambda u, v, y0=y0, box=box: smax(np.maximum(y0 + .165 - u, u - .33), np.maximum(box[2] - v, v - box[3]), .02)
            for o, m, f, col in cobbles(c, side, (y0 + .165, .33, box[2], box[3]), .20, lambda x, y, z, g=g: (y, z, g * x - wide(z) + .03), sd * 7 + g, .12, .055, UNDER):
                X = sorted((g * (float(wide(np.array(o[1]))) - .22), g * (float(wide(np.array(o[1]))) + .12))); c.P(f, col, (X[0], X[1], o[0] - m, o[0] + m, o[1] - m, o[1] + m), .002)
@piece('shell', 'chimney', 5200, [('Cabin_shell', AT(0, 3.45, -.1), None)], S=3)
def _(c):   # taller than 1.0's (5.6 m), so it shows over the roof from the path; it leans a little. chimney_smoke.gd CHIMNEY is its mouth
    with c.at(ay=1.3):
        stones(c, -.65, .65, 0, 6.30, -.25, .25, .29, 12, back=.035)
        c.box((0, 0, 6.24), (1.52, .74, .17), ('Stone3', mottle(8, .7, (.42, .38, .36))), .07, .004, .012); c.box((0, 0, 6.38), (.74, .42, .13), 'Soot', .04)
        for g in (-1, 1): c.P(lambda x, y, z, g=g: smax(ell(x, y, z, (g * .56, 0, 6.42), (.25, .40, .13)) - .02 * noise(x + g, y, z, 6), 6.40 - z, .02), 'Snow', (g * .56 - .28, g * .56 + .28, -.42, .42, 6.38, 6.58))
@piece('shell', 'mantel', 1800, [('Cabin_shell', AT(0, 2.59, 0), None)], S=2)
def _(c):   # one thick slab with the tree's own edge in front, on two round brackets. Its top is at 1.62: what stands on it counts on that
    g = ('in:Beam', woodtone(0, 34, .75, 2))
    c.P(lambda x, y, z: rbox(x, y - .014 * noise(x, 0 * y, 0 * z, 2.6) - .05 * ss(np.abs(z - 1.54), .02, .10) * (y < 0), z, (0, 0, 1.54), (1.47, .42, .080), .034) - .003 * noise(x * .3, y, z, 20), g, (-1.50, 1.50, -.47, .45, 1.44, 1.64), .003)
    for m in (-1, 1): c.P(lambda x, y, z, m=m: smax(np.abs(x - m * 1.0) - .075, np.maximum((np.hypot((y + .18) / .22, (1.47 - z) / .29) - 1) * .2, z - 1.475), .022), ('in:Beam', woodtone(2, 34, .7, m)), (m * 1.0 - .09, m * 1.0 + .09, -.42, .05, 1.16, 1.49), .003)
# the firebox (Kevin, 2026-12-28): old brick, scorched up the middle where the fire burns. A node of its own, so the room's light can skip it (fire.gd). The logs and coals are build_kitchen.py's
def scorch(x, y, z, seed=0.0):   # 0 clean brick, 1 black: a plume over the fire that spreads as it climbs, ragged at its edge
    up = np.clip((z - .14) / 1.0, 0, 1); w = .36 + .50 * up; ragged = .16 * noise(x + seed, y, z, 5) + .06 * noise(x, y + seed, z, 17)
    clean = np.exp(-((x + .12) / .30) ** 2 - ((z - .44) / .25) ** 2)   # right behind the flames the heat burns the soot off again
    return np.clip(1.05 - ss(np.abs(x) / w + ragged, .55, 1.35) + .75 * ss(up, .55, 1), 0, 1) * (1 - .9 * clean)
def sooty(seed, amt=.80): return lambda x, y, z: tone(len(x), (.60, .52, .50), .45 * ss(noise(x + seed, y, z, 13), -.1, 1)) * (1 - amt * scorch(x, y, z, seed))[:, None]
@piece('firebox', 'brickwork', 9000, [('Cabin_firebox', AT(0, 0, 0), None)], S=1.5)
def _(c):
    q = np.random.default_rng(31); H = .0915; L = .270; g = .013
    def brick(C, h, s): c.P(lambda x, y, z: rbox(x, y, z, C, h, .017) - .006 * noise(x + s, y, z, 17), (str(q.choice(['Brick', 'Brick', 'Brick2'])), sooty(s)), sum(((C[i] - h[i] - .006, C[i] + h[i] + .006) for i in range(3)), ()), .0015)
    joint = ('Mortar', sooty(4.0, .86))
    c.box((0, 2.958, .13), (1.44, .06, 1.03), joint, .01)   # (its face well clear of the log wall behind, or that shows in the joints)
    for m in (-1, 1): c.box((m * .715, 2.68, .13), (.04, .60, 1.03), joint, .01)
    for k in range(11):
        z = .14 + (k + .5) * H; e = -.70 - (k % 2) * L / 2
        while e < .70:   # the back, in running bond
            a, b = max(e, -.70), min(e + L, .70); e += L
            if b - a > .05: brick(((a + b) / 2, 2.932 - q.uniform(0, .010), z), ((b - a - g) / 2, .022, (H - g) / 2), q.uniform(0, 9))
        for m in (-1, 1):   # and the two cheeks
            e = 2.40 - (1 - k % 2) * L / 2
            while e < 2.93:
                a, b = max(e, 2.40), min(e + L, 2.93); e += L
                if b - a > .05: brick((m * (.699 - q.uniform(0, .007)), (a + b) / 2, z), (.016, (b - a - g) / 2, (H - g) / 2), q.uniform(0, 9))
    c.box((0, 2.66, 1.115), (1.44, .60, .04), 'Soot', .01)   # the throat
@piece('firebox', 'hearthfloor', 2600, [('Cabin_firebox', AT(0, 0, 0), None)], S=1.0, vox=.0032)
def _(c):   # its floor: the same brick laid flat, blackened under the fire (Kevin, 2026-12-28: no ash, "just keep a brick on the bottom")
    q = np.random.default_rng(8); W = .0975; L = .20
    black = lambda x, y, z: np.clip(.25 + .85 * np.exp(-((x + .08) / .42) ** 2 - ((y - 2.70) / .20) ** 2) + .16 * noise(x, y, 0 * z, 11) + .3 * ss(y, 2.80, 2.95), 0, 1)
    soot = lambda amt: lambda x, y, z: (1 - amt * black(x, y, z))[:, None] * np.ones((len(x), 3))
    c.box((0, 2.66, .105), (1.42, .60, .036), ('Mortar', soot(.86)), .006)
    for r in range(6):
        y0 = 2.372 + r * W; e = -.70 - (r % 2) * L / 2
        while e < .70:
            a, b = max(e, -.70), min(e + L, .70); e += L
            if b - a < .05: continue
            C = ((a + b) / 2, y0 + W / 2, .130 + q.uniform(-.003, .002)); h = ((b - a) / 2 - .005, W / 2 - .005, .024); sd = q.uniform(0, 9)
            c.P(lambda x, y, z, C=C, h=h, sd=sd: rbox(x, y, z, C, h, .010) - .004 * noise(x + sd, y, z, 21), (str(q.choice(['Brick', 'Brick', 'Brick2'])), soot(.80)), (a, b, y0, y0 + W, .10, .165), .0015)
# the fire's wood (Kevin, 2026-12-28), laid on the firedogs, its origin the middle of the two lower logs. One slot, 'LogWood', plain white: the whole colour is painted here.
# The burnt part's cracks are painted a red nothing else has (EMBER): godot/shaders/hearth.gdshader finds them by it and makes them glow.
EMBER = np.array((1.0, .06, .0))
def cells(p, seed=0.0):   # the two nearest of a scatter of points, one a cell: f2 - f1 is 0 on the cracks between them; and a number of its own for each
    i = [np.floor(v) for v in p]; f1 = np.full(p[0].shape, 9.0); f2 = f1.copy(); own = np.zeros(p[0].shape)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for g in (-1, 0, 1):
                q = (i[0] + a, i[1] + b, i[2] + g); n = q[0] * 127.1 + q[1] * 311.7 + q[2] * 74.7 + seed * 13.3
                r = [(np.sin(n + k) * 43758.5453) % 1 * .8 + .1 for k in (0, 37.2, 91.7)]; d = np.sqrt(sum((q[k] + r[k] - p[k]) ** 2 for k in range(3))); m = d < f1
                f2 = np.where(m, f1, np.minimum(f2, d)); f1 = np.where(m, d, f1); own = np.where(m, r[0], own)
    return f1, f2, own
def firewood(c, at, L, R, turn, burn, seed, split=None, bark=0x5A4030, wood=0xB98A56):
    """A log along x. turn: degrees about x, y and z. burn: (where along it, how far each way) it is charred. split: the angles it was split at, its bark side left round."""
    def burnt(x, y, z): return 1 - ss(np.abs(x - burn[0]) / burn[1] + .22 * noise(x + seed, y, z, 21) + .10 * noise(x, y + seed, z, 55), .72, 1.12)
    def bend(x): return .10 * R * np.sin(x * 9 + seed), .08 * R * np.sin(x * 7 + seed * 2)
    def cut(x, y, z):   # how far inside the split faces (negative: inside the wood)
        e = np.full(x.shape, -9.0)
        for a in split or (): a = math.radians(a); e = np.maximum(e, y * math.cos(a) + z * math.sin(a) - .10 * R - .0035 * noise(x * .18, y, z, 150) - .0045 * noise(x, y + seed, z, 12))
        return e
    def d(x, y, z):
        o, u = bend(x); y, z = y - o, z - u; r = np.hypot(y, z) + 1e-6; k = burnt(x, y, z); near = np.abs(r - R) < .02
        f1, f2, own = cells((x / .085, y / .021, z / .021), seed); plates = (.0055 * ss(f2 - f1, .02, .30) + .0025 * own) * near   # bark: long plates with furrows between
        g1, g2, _ = cells((x / .027, y / .019, z / .019), seed + 5); scales = .0060 * ss(g2 - g1, .02, .26)   # charred wood breaks into blocks
        body = r - R * (1 + .05 * noise(x, 0 * y, 0 * z, 13)) - plates * (1 - k) - (scales - .004) * k + .006 * k
        e = np.maximum(body, np.abs(x + .010 * noise(x * 0, y + seed, z, 30)) - L / 2 - .004 * noise(x * 0, y, z, 90)); s_ = cut(x, y, z)
        return smax(e, s_ - (scales - .003) * k, .005) if split else e
    def col(x, y, z):
        o, u = bend(x); y, z = y - o, z - u; r = np.hypot(y, z); n = len(x); k = burnt(x, y, z); s_ = cut(x, y, z)
        f1, f2, own = cells((x / .085, y / .021, z / .021), seed); C = mix(paint(n, bark), 0x2B1C15, 1 - ss(f2 - f1, .02, .28)); C = mix(C, 0x8A6B50, .45 * ss(own, .55, .9) * ss(f2 - f1, .2, .5)) * (1 + .12 * noise(x * .3, y, z, 160))[:, None]
        rings = .5 + .5 * np.sin(r / .0042 + 1.6 * noise(x * 0, y, z, 40)); rays = ss(np.sin(np.arctan2(z, y) * 7 + seed + 2 * noise(x * 0, y, z, 30)), .955, .995) * ss(r / R, .25, .6)
        end = mix(paint(n, wood), 0x8D6238, .55 * rings); end = mix(end, 0x3A2417, rays); C = np.where((np.abs(x) > L / 2 - .010)[:, None] & (r < R * .93)[:, None], end, C)
        if split:   # the split face: long fibres, paler where they stand up
            fib = .5 + .3 * noise(x * .10, y + seed, z, 210) + .3 * noise(x * .16, y, z, 95); face = mix(paint(n, wood), 0x6E4522, 1.25 * fib); face = mix(face, 0xD9B27C, .5 * ss(noise(x * .2, y, z + seed, 60), .3, .9)); C = np.where((s_ > -.007)[:, None] & (np.abs(x) < L / 2 - .008)[:, None], face, C)
        g1, g2, gid = cells((x / .027, y / .019, z / .019), seed + 5); crack = g2 - g1
        C = mix(C, 0x3A2216, .85 * ss(k, .02, .35)); char = np.array((.020, .017, .016)) * (1 + 1.1 * gid)[:, None]; char = char + np.array((.10, .095, .09)) * (.8 * ss(crack, .30, .62) * ss(gid, .45, .9))[:, None]   # scorched brown, then black, greyed on the proudest blocks
        t = ss(k, .28, .62)[:, None]; C = C * (1 - t) + char * t
        patch = ss(.75 * noise(x + seed, y, z, 19) + .45 * noise(x, y + seed, z, 47) - .35 * y / R * math.copysign(1, at[1]) , -.05, .55); hot = (1 - ss(crack, .02, .05 + .10 * patch)) * ss(k, .70, .92) * patch   # only the cracks, only in patches, most on the side toward the middle of the fire
        return np.where((hot > .30)[:, None], EMBER * (.5 + .5 * hot)[:, None], C)
    m = R * 1.25 + .012
    with c.at(at, *turn): c.P(d, ('LogWood', col), (-L / 2 - .02, L / 2 + .02, -m, m, -m, m), .001)
@piece('firebox', 'logs', 11000, [('Hearth_logs', AT(0, 0, 0), None)], S=1.0, vox=.0028)
def _(c):   # two on the firedogs, one across them, a branch on top; all clear of the pot, which hangs from x .30 on
    firewood(c, (.0, -.095, .040), .50, .058, (15, 0, 2), (.0, .17), 1.3)
    firewood(c, (-.02, .085, .044), .47, .064, (-20, 0, -4), (.03, .19), 4.1, split=(60,), bark=0x4E382B)
    firewood(c, (-.02, -.015, .122), .43, .062, (150, -4, 27), (.02, .16), 7.7, split=(20, 118), bark=0x614536, wood=0xC4935C)
    firewood(c, (-.045, .035, .196), .37, .034, (0, 9, -33), (.05, .13), 9.2, bark=0x6B5140)
@piece('firebox', 'coals', 5200, [('Hearth_coals', AT(0, 0, 0), None)], S=1.0, vox=.0028)
def _(c):   # the firedogs, and what has dropped through onto the brick
    iron = ('LogWood', lambda x, y, z: paint(len(x), 0x2A2628) * (1 + .5 * ss(noise(x, y, z, 45), 0, 1))[:, None])
    for x in (-.165, .165):
        c.line([(x, .18, -.080), (x, .175, -.045), (x, .14, -.032), (x, -.12, -.032), (x, -.185, -.032)], .0095, iron); c.line([(x, -.188, -.080), (x, -.186, -.02), (x, -.186, .045)], .0105, iron); c.ball((x, -.186, .062), .020, iron, .003)
        for y in (-.188, .18): c.ball((x, y, -.078), (.018, .018, .008), iron, .004)
    c.line([(-.165, -.186, -.004), (0, -.190, -.010), (.165, -.186, -.004)], .007, iron)
    q = np.random.default_rng(12); put = []
    while len(put) < 30:
        a, k = q.uniform(0, tau), math.sqrt(q.random()); r = q.uniform(.013, .027) * (1.15 - .4 * k); x, y = math.cos(a) * k * .25, .01 + math.sin(a) * k * .115
        if any(math.hypot(x - u, y - v) < (r + w) * .82 for u, v, w in put): q.random(); r *= .6; 
        put.append((x, y, r)); sd = q.uniform(0, 9); h = (r * q.uniform(.95, 1.35), r * q.uniform(.8, 1.05), r * q.uniform(.6, .85)); cold = k > q.uniform(.55, 1.2)
        def coal(u, v, w, h=h, sd=sd): g1, g2, _ = cells((u / .015, v / .015, w / .015), sd); return rbox(u, v, w, (0, 0, 0), h, min(h) * .55) - .0030 * noise(u + sd, v, w, 70) - .0022 * ss(g2 - g1, .02, .3)
        def tint(u, v, w, h=h, sd=sd, cold=cold):
            g1, g2, gid = cells((u / .015, v / .015, w / .015), sd); C = np.array((.022, .019, .018)) * (1 + 1.2 * gid)[:, None] + np.array((.09, .085, .08)) * (ss(w / h[2], .4, 1) * ss(gid, .4, .9))[:, None]
            return C if cold else np.where((g2 - g1 < .13)[:, None], EMBER * (1 - 3 * (g2 - g1).clip(0, .13))[:, None], C)
        with c.at((x, y, -.081 + h[2] * .85), q.uniform(-20, 20), q.uniform(-20, 20), q.uniform(0, 180)): c.P(coal, ('LogWood', tint), sum(((-v - .005, v + .005) for v in h), ()), .001)
@piece('shell', 'doorframe', 700, [('Cabin_shell', AT(2.0, -3.1, 0), None)], S=2)
def _(c):   # fat posts and a lintel over the logs' cut ends; the leaf's own opening stays 1.1 m
    for g in (-1, 1): c.box((g * .6175, -.10, -.01), (.150, .19, 2.20), ('TrimGreen', woodtone(2, 30, .34, g)), .035, .003, .004); c.box((g * .6175, .09, -.01), (.145, .20, 2.20), ('Beam', woodtone(2, 30, .4, g)), .035, .003, .004)
    c.box((0, -.105, 2.140), (1.58, .22, .185), TRIM(3), .045, .003, .005); c.box((0, .095, 2.140), (1.52, .22, .178), ('Beam', woodtone(0, 30, .4, 3)), .045, .003, .005)

# ---- the porch roof
for x0, x1, y0, n in ((-4.5, -.45, -5.38, 6), (-.45, 4.5, -4.80, 7)):   # under the gable the boards stop behind its truss
    w = (x1 - x0) / n; L = round((-3.12 - y0) / math.cos(.18), 3)
    P = [('Cabin_porch', AT(x0 + (i + .5) * w, (y0 - 3.12) / 2, porch_top((y0 - 3.12) / 2) - .061) @ RX(.18) @ RZ(pi / 2 + pi * int(rng.integers(2))), any_of('RoofA', 'RoofB')) for i in range(n)]
    for v in range(2): piece('porch', 'porchplank%d_%d' % (n, v), 170, P[v::2])(lambda c, v=v, w=w, L=L: board(c, L, w - .012, .12, v * 4.1 + L, 'RoofA', .5, .035))
g_in = lambda x: float(gable_top(x)) - .11   # the gable roof's underside
@piece('porch', 'gableroof', 1500, [('Cabin_porch', Matrix.Identity(4), None)], S=3)
def _(c):   # boards running down each side, trimmed where they meet the roof behind
    for g in (-1, 1):
        def d(x, y, z, g=g):
            t = (z - gable_top(x) + .055) * math.cos(math.atan(GP)); e = np.abs(t) - .055 + .010 * bump(np.abs((y / .26) % 1 - .5) * .26, .13, .010)
            return np.maximum(np.maximum(np.maximum(e, (under(y) - .09 - z) * .9), np.maximum(GFRONT - y, y + .6)), np.maximum(-g * (x - GX) - .01, np.abs(x - GX) - GHALF))
        c.P(d, ('RoofA' if g < 0 else 'RoofB', woodtone(0, 34, .5, g)), (min(GX, GX + g * GHALF), max(GX, GX + g * GHALF), GFRONT, -.6, 2.35, 3.65))
@piece('porch', 'gabletrim', 700, [('Cabin_porch', Matrix.Identity(4), None)], S=2.5)
def _(c):
    for g in (-1, 1): bar(c, (GX - g * .02, GFRONT - .025, float(gable_top(GX)) - .075), (GX + g * (GHALF + .03), GFRONT - .025, GEAVE - .085), .215, .07, TRIM(g))
    c.box((GX, GFRONT - .035, float(gable_top(GX)) - .27), (.20, .09, .27), TRIM(4), .03)
    z = porch_top(-5.38) - .055; bar(c, (-4.56, -5.405, z), (GX - GHALF + .06, -5.405, z), .19, .065, TRIM(6))
    for g, y in ((-1, -5.42), (1, -4.95)): bar(c, (g * 4.545, -3.45, porch_top(-3.45) - .06), (g * 4.545, y, porch_top(y) - .06), .19, .07, TRIM(8 + g), up=(1, 0, 0))
T = lambda i, ax=0: ('Timber', woodtone(ax, 30, .48, i * 1.7))
def peg(c, x, z, y=POST_Y - .115): c.rod((x, y + .03, z), (x, y - .012, z), .017, 'LogEnd', .014)
@piece('porch', 'truss', 5200, [('Cabin_porch', Matrix.Identity(4), None)], S=2.4)
def _(c):   # the beams the posts carry, and the open gable on them
    bar(c, (-4.47, POST_Y, 2.34), (-.30, POST_Y, 2.34), .20, .18, T(1), .03, sag=.005); bar(c, (GX - 2.40, POST_Y, 2.34), (GX + 2.40, POST_Y, 2.34), .22, .22, T(2), .03, sag=.005)
    for i, (x, g) in enumerate(((-4.25, 1), (-.25, -1), (-.25, 1), (4.25, -1))): bar(c, (x + g * .06, POST_Y, 1.80), (x + g * .50, POST_Y, 2.28), .11, .11, T(3 + i), .022, sag=.003); peg(c, x + g * .16, 1.91, POST_Y - .06); peg(c, x + g * .42, 2.20, POST_Y - .06)
    for i, x in enumerate((-4.12, -.25, 4.12)): bar(c, (x, -3.10, 2.35), (x, -4.95, 2.35), .14, .13, T(8 + i), .025, up=(0, 0, 1))
    for g in (-1, 1):
        bar(c, (GX - g * .04, POST_Y, g_in(GX) - .08), (GX + g * 2.38, POST_Y, g_in(GX + 2.38) - .08), .17, .18, T(12 + g), .028, sag=.004)
        bar(c, (GX + g * .74, POST_Y, 2.42), (GX + g * 1.16, POST_Y, g_in(GX + 1.16) - .13), .12, .12, T(15 + g), .022, sag=.003); peg(c, GX + g * .74, 2.36); peg(c, GX + g * 2.15, 2.36)
    bar(c, (GX, POST_Y, 2.42), (GX, POST_Y, g_in(GX) - .02), .20, .20, T(18), .03, sag=.004); peg(c, GX - .045, 2.35); peg(c, GX + .045, 2.35)
    for i in range(17):   # the gable's back boards
        x = GX - 2.24 + i * .28; h = g_in(GX + abs(x - GX) + .14) + .05 - 2.36
        if h > .04: c.box((x, -4.865, 2.36), (.274, .05, h), ('RoofB', woodtone(2, 34, .5, i * 1.3)), .012, .002, .002)
@piece('porch', 'post', 620, [('Cabin_porch', AT(x, POST_Y, 0) @ RZ(t), None) for x, t in zip(POSTS, (0, pi, pi / 2))], S=2)
def _(c): c.box((0, 0, .50), (.20, .20, 1.75), T(21, 2), .03, .003, .006)
@piece('porch', 'foot', 1500, [('Cabin_porch', AT(x, POST_Y, .07) @ RZ(t), None) for x, t in zip(POSTS, (0, pi / 2, pi))], S=1.6)
def _(c):   # fieldstones laid round the post's foot, snow on their shoulders
    c.box((0, 0, 0), (.32, .32, .45), ('Mortar', mottle(20, .3)), .04)
    for k, (a, z, w, h, R0) in enumerate(((.35, .13, .40, .27, .135), (2.10, .10, .34, .21, .145), (3.55, .14, .39, .28, .130), (5.05, .11, .36, .23, .145),   # four big ones, no two alike
                                          (1.15, .335, .39, .22, .118), (2.80, .315, .31, .25, .125), (4.10, .345, .36, .19, .115), (5.70, .320, .34, .24, .125))):
        with c.at((R0 * math.cos(a), R0 * math.sin(a), z), ax=(-7, 5, -3, 8)[k % 4], ay=(5, -8, 9, -4, -6, 7, -3, 10)[k], az=math.degrees(a) + 90): c.P(lambda x, y, z, w=w, h=h, k=k: rbox(x, y, z, (0, 0, 0), (w / 2, .10, h / 2), .052) - .022 * noise(x + k * 3, y, z + k, 6) - .006 * noise(x + k, y, z, 19), (STONE[(k * 3 + k // 4) % 4], mottle(11, .5)), (-w / 2 - .03, w / 2 + .03, -.13, .13, -h / 2 - .03, h / 2 + .03))
    c.P(lambda x, y, z: np.maximum(ell(x, y, z, (0, 0, .43), (.225, .215, .095)) - .014 * noise(x, y, z, 14), .425 - z), 'Snow', (-.25, .25, -.24, .24, .41, .55))
ice_run('Cabin_porch', 'porch', 'pice', -4.4, -3.2, -5.415, porch_top(-5.38) - .135, .17); ice_run('Cabin_porch', 'porch', 'gice', -1.6, -.62, -5.415, porch_top(-5.38) - .135, .17)

# ---- the front door: hinge at x 0, spans +x, its outside faces -Y
@piece('door', 'door', 5200, [('Item_door', Matrix.Identity(4), None)], S=1.1, vox=.0034)
def _(c):
    W, DH = 1.1, 2.15; worn = lambda i: (lambda x, y, z: woodtone(2, 60, .38, i * 2.1)(x, y, z) * tone(len(x), (.62, .55, .46), .8 * ss(noise(x + i, y, z, 21) + 1.0 - z / .16, .1, .9)))   # boots have scuffed its foot
    for i in range(5): c.box(((i + .5) * W / 5, 0, .004), (W / 5 - .004, .072, DH - .01), (('DoorGreen', 'DoorGreen2')[i % 2], worn(i)), .018, .0015, .002)
    c.box((W / 2, .002, .015), (W - .03, .034, DH - .04), 'DoorGreen', .005)   # no light between the boards
    g = ('DoorGreen2', woodtone(0, 60, .38, 4))
    for z in (.45, 1.65): c.box((W / 2, .050, z - .065), (1.0, .036, .13), g, .015)
    with c.at((W / 2, .049, 1.05), ay=-math.degrees(math.atan2(1.08, .95))): c.box((0, 0, -.05), (1.30, .030, .10), g, .014)
    for z in (.45, 1.985):
        c.rod((.03, -.040, z), (.50, -.040, z), .024, 'Iron', .016); c.torus((.55, -.040, z), .036, .012, 'Iron', axis=1); [c.ball((x, -.062, z), .015, 'Iron') for x in (.08, .26, .42)]
    c.box((W - .125, -.042, .93), (.11, .022, .16), 'Iron', .010); c.ball((W - .12, -.078, 1.0), .042, 'Brass'); c.ball((W - .12, .070, 1.0), .042, 'Brass'); c.rod((W - .12, -.07, 1.0), (W - .12, .06, 1.0), .018, 'Brass')
    with c.at((W / 2, 0, 1.62), ay=45):   # a small pane, set through the boards
        for g in (-1, 1): c.box((g * .145, 0, -.170), (.05, .165, .34), ('TrimGreen', woodtone(2, 60, .3, g)), .014); c.box((0, 0, g * .145 - .025), (.34, .165, .05), ('TrimGreen', woodtone(0, 60, .3, g)), .014)
        c.box((0, 0, -.125), (.25, .125, .25), 'DoorGlow', .004); c.box((0, 0, -.125), (.022, .145, .25), 'TrimGreen', .006); c.box((0, 0, -.011), (.25, .145, .022), 'TrimGreen', .006)

# ---- window frames: origin at the middle of the opening's foot, in the wall's middle, the outside to -Y (inn_dress.gd _windows)
# lo, hi: how far its sill and lintel reach past the opening, to the logs' cut rows (inn_dress.gd HEAD_AT)
for tag, w, h, bars, lo, hi in (('w200', 2.0, 1.05, 3, .17, .20), ('w130', 1.3, 1.05, 2, .07, .075), ('w100', 1.0, .85, 2, .07, .075)):
    def _(c, w=w, h=h, bars=bars, lo=lo, hi=hi):
        b, u = ('Beam', woodtone(0, 34, .4, w)), ('Beam', woodtone(2, 34, .4, w)); G, U = ('TrimGreen', woodtone(0, 34, .34, w)), ('TrimGreen', woodtone(2, 34, .34, w))
        b, u = ('in:Beam', woodtone(0, 34, .7, w)), ('in:Beam', woodtone(2, 34, .7, w))   # green outside, warm wood in the room
        c.box((0, -.085, -lo), (w + .26, .17, lo + .03), G, .032, .003, .003); c.box((0, -.085, h - .025), (w + .26, .17, hi + .025), G, .032, .003, .003)
        c.box((0, .075, -lo), (w + .20, .16, lo + .03), b, .032, .003, .003); c.box((0, .095, h - .030), (w + .24, .19, hi + .025), b, .036, .003, .004); c.box((0, .110, h + hi - .035), (w + .34, .24, .050), b, .022, .003, .004)   # the head and its cap
        for g in (-1, 1):
            x = g * (w / 2 + .025); c.box((x, -.08, -.05), (.10, .15, h + .10), U, .030, .003, .003); c.box((g * (w / 2 + .040), .092, -.02), (.135, .185, h + .06), u, .036, .003, .004)
            c.box((g * (w / 2 - .16), .175, -.155), (.075, .13, .135), u, .034, .003, .003)   # the sill's brackets
        def bar(at, size, axis):   # each bar green on its outer half
            for y, t in ((-size[1] / 4, G if axis == 0 else U), (size[1] / 4, b if axis == 0 else u)): c.box((at[0], y, at[2]), (size[0], size[1] / 2 + .004, size[2]), t, .015)
        bar((0, 0, h / 2 - .022), (w, .10, .044), 0)
        for i in range(1, bars): bar((-w / 2 + w * i / bars, 0, 0), (.066, .16, h), 2)
        c.box((0, .200, -.040), (w + .34, .24, .050), b, .024)   # the sill, its nose round
    piece('windows', 'frame_' + tag, 2000 if w > 1.5 else 1500, [('Cabin_window_' + tag, Matrix.Identity(4), None)], S=1.4)(_)
    def _(c, w=w, h=h, bars=bars):   # the double window (gate `windows`): a second sash of honey wood on the room side (Kevin, 2026-12-28: wood, not white), small panes along its top
        g, v = ('Sash', woodtone(0, 34, .65, w)), ('Sash', woodtone(2, 34, .65, w)); y = .118; q = h * .30
        for z in (0, h - .066): c.box((0, y, z), (w, .046, .066), g, .016)
        for x in (-w / 2 + .033, w / 2 - .033): c.box((x, y, 0), (.066, .046, h), v, .016)
        c.box((0, y, h - q), (w - .06, .036, .032), g, .012); c.box((0, y, (h - q) / 2 - .014), (w - .06, .032, .028), g, .010)
        for i in range(1, bars * 2): c.box((-w / 2 + w * i / bars / 2, y, 0 if i % 2 == 0 else h - q), (.036 if i % 2 == 0 else .024, .034, h - .02 if i % 2 == 0 else q - .02), v, .010)
        c.ball((0, y + .034, .035), (.026, .016, .016), 'Brass')
    piece('windows', 'sash_' + tag, 1500, [('Cabin_sash_' + tag, Matrix.Identity(4), None)], S=1.4)(_)

@piece('small', 'pegrail', 3000, [('Cabin_pegrail', Matrix.Identity(4), None)], S=.6, vox=.0032)
def _(c):   # the rail by the door (facing -Y here), Ada's scarf and a wool hat
    g = ('Wood', woodtone(0, 120)); c.box((0, 0, -.045), (.92, .036, .09), g, .017)
    for x in (-.36, -.12, .12, .36): c.rod((x, -.01, -.012), (x, -.105, .012), .017, g, .014); c.ball((x, -.112, .014), .024, g)
    knit = lambda x, y, z: tone(len(x), (.55, .55, .55), .55 * ss(np.sin(z * 260) * np.sin(x * 260), 0, 1))
    c.torus((-.36, -.060, .012), .034, .024, ('ScarfGreen', knit), axis=1)
    for k in range(5):
        for dx, l in ((-.022, 5), (.026, 4)):
            if k < l: c.box((-.36 + dx, -.078 - .012 * (dx > 0), -.105 - k * .088), (.058, .030, .094), (('ScarfGreen', 'ScarfCream')[k % 2], knit), .013, .004)
    c.P(lambda x, y, z: smax(ell(x, y, z, (.36, -.115, -.135), (.098, .075, .130)), -.19 - z, .02), ('HatRed', knit), (.26, .47, -.20, -.03, -.20, 0), .006); c.torus((.36, -.115, -.185), .076, .026, ('ScarfCream', knit)); c.ball((.36, -.115, -.012), .038, ('ScarfCream', mottle(90, .5)), .006, .004, 90)
@piece('small', 'skirt', 500, [('Cabin_skirt', Matrix.Identity(4), None)], S=6, vox=.004)
def _(c):
    t = lambda a: ('WoodDark', woodtone(a, 20)); c.box((0, -5.2, -.19), (8.9, .10, .26), t(0), .035, .003, .006); [c.box((g * 4.42, -4.2, -.19), (.10, 2.05, .26), t(1), .035, .003, .006) for g in (-1, 1)]
@piece('small', 'slats', 1300, [('Cabin_shelter', Matrix.Identity(4), None)], S=1.6)
def _(c):   # the woodpile's sides, its middle on the origin: narrower than 1.0's, it stands across the porch's end (inn_dress.gd WOODPILE_AT)
    for k in range(4):
        z = .22 + k * .27; a, b = ('Plank', 'Plank2') if k % 2 else ('Plank2', 'Plank')
        c.box((0, .43, z - .07), (1.30, .040, .14), (a, woodtone(0, 40, .45, k)), .017); [c.box((g * .665, .0, z - .07), (.040, .86, .14), (b, woodtone(1, 40, .45, k)), .017) for g in (-1, 1)]


# ---------------------------------------------------------------- build
VIEWS = {'out': ((9, -15, 4.5), (0, 0, 1.6)), 'porch': ((-2.5, -9.5, 1.7), (1.5, -3.5, 1.4)), 'back': ((-8, 11, 5), (0, 0, 2)), 'in': ((2.5, -2.4, 1.7), (-.8, 2.6, 1.1)), 'hearth': ((.4, -.6, 1.6), (.1, 2.7, 1.0)), 'fire': ((-.35, 1.55, .95), (.1, 2.9, .45)), 'logs': ((-.25, -.72, .42), (0, 0, .05)), 'logs2': ((.45, -.55, .30), (0, 0, .06)),
         'indoor': ((-1.0, 1.6, 1.6), (1.6, -2.9, 1.2)), 'door': ((2.0, -6.3, 1.5), (2.0, -3.1, 1.2)), 'corner': ((6.6, -5.4, 1.8), (4.2, -3.0, 1.3)), **{'f%d' % i: ((12.5 + 5.1 * i + 1.7, -3.4, 1.7), (12.5 + 5.1 * i + 1.7, 0, .55)) for i in range(9)}, 'small': ((10.2, -2.2, .6), (10.2, 0, .1))}
NEW = {'ScarfGreen': (0x3F6B55, .95), 'ScarfCream': (0xE8DCC7, .95), 'HatRed': (0x8E3B35, .95),
       'RoofA': (0x5F4A3A, .85), 'RoofB': (0x6B5442, .85), 'DeckA': (0x85735F, .85), 'DeckB': (0x776653, .85), 'Timber': (0xA8743F, .8), 'TrimGreen': (0x35523C, .8),   # the outside of 2026-12-28
       'in:Stone1': (0x948A80, .9), 'in:Stone2': (0x847A71, .9), 'in:Stone3': (0xA4998D, .9), 'in:Stone4': (0x766E67, .9), 'in:Mortar': (0x453D36, .95), 'in:Beam': (0x70402A, .85), 'Sash': (0x9A6238, .85),
       'in:Chink': (0x4A2B1C, .95), 'in:Floor1': (0x814A31, .8), 'in:Floor2': (0x8A5136, .8), 'in:Floor3': (0x74402B, .8), 'in:Plank': (0x7C4D34, .85), 'in:Plank2': (0x6C422C, .85),   # the room of 2026-12-28
       'DoorGreen': (0x34503B, .8), 'DoorGreen2': (0x3C5A43, .8), 'DoorGlow': (0xFFB75A, .6),
       'Brick': (0x96604A, .92), 'Brick2': (0x7F4E3E, .92), 'LogWood': (0xFFFFFF, .9)}   # the firebox   # the peg rail's wool, which 1.0 built in code

GLOWS = {'DoorGlow': [.95, .50, .16], 'ShadeGlow': [.80, .46, .15]}   # lit from inside

def source_colours():   # name -> (linear rgb, roughness, metallic), read off the 1.0 models: one place holds the colours
    out = {k: (tuple(rgb(h)), r, 0.0) for k, (h, r) in NEW.items()}
    for f in ('cabin', 'furniture', 'decor', 'extras'):   # 'Wood' is the cabin's own, 'furniture:Wood' the armchair's
        b = open(os.path.join(ASSETS, f + '.glb'), 'rb').read(); j = json.loads(b[20:20 + struct.unpack_from('<I', b, 12)[0]])
        for m in j['materials']:
            p = m.get('pbrMetallicRoughness', {}); out[m['name'] if f == 'cabin' else f + ':' + m['name']] = (tuple(p.get('baseColorFactor', (1, 1, 1, 1))[:3]), p.get('roughnessFactor', 1), p.get('metallicFactor', 1))
    return out
def matte(name, rough): name = name.split(':')[-1]; return .30 if name == 'Ice' else .5 if name in ('Brass', 'Nail') else max(rough, .74)   # clay, not plastic

# ---------------------------------------------------------------- which map a piece is baked onto, and how big (bake() doubles it)
DRAFT = '--draft' in sys.argv
if DRAFT: OUT = os.path.join(HERE, 'draft')   # never the game's own folder
MAP_RES = {'CabinShell': 4096, 'CabinWindows': 1024, 'CabinHearth': 2048, 'CabinRoom': 2048, 'CabinFirebox': 2048, 'Inside': 4096, 'Beds': 4096}
def map_of(name, group, room):
    if room: return 'Beds' if room == 'beds' else 'Inside'
    if group == 'firebox': return 'CabinFirebox'
    if group == 'windows': return 'CabinWindows'
    if name in ('hearth', 'breast', 'mantel'): return 'CabinHearth'
    if group == 'shell' and (name == 'subfloor' or name.startswith(('board', 'ceiling'))): return 'CabinRoom'   # the floor and ceiling indoors
    return 'CabinShell'   # the outside

def sculpted(n, c, S, vox, tris):
    """sculpt_slots(c), from the cache where the piece is as it was."""
    file = clay_cache.path('piece', n + ('-draft' if DRAFT else ''), clay_cache.digest(c.parts, c.slots, S, vox, tris, sculpt_slots), 'npz')
    if not clay_cache.hit(file):
        obs = sculpt_slots(c); clay_cache.save_meshes(file, obs); return obs
    obs = clay_cache.load_meshes(file)
    for slot, o in obs: o['clay'] = len(SCULPTED); SCULPTED.append([p for p, q in zip(c.parts, c.slots) if q == slot])
    return obs

def dense(todo, t0):
    """Each slot of each piece: (dense mesh, its triangles, [(node, matrix, slot)])."""
    out = []
    for n, c, S, vox, tris, places, hide in todo:
        obs = sculpted(n, c, S, vox, tris)
        areas = [sum(p.area for p in o.data.polygons) for _, o in obs]; print('%-14s %7d faces x%-3d %4.0fs' % (n, sum(len(o.data.polygons) for _, o in obs), len(places), time.time() - t0), flush=True)
        for (slot, o), a in zip(obs, areas):
            low = o['low'] * S
            if hide: cull(o, lambda q, nn: hide(q[:, 0] * S, q[:, 1] * S, q[:, 2] * S + low, nn))
            out.append((o, max(24, tris * (a / sum(areas)) ** .8), [(node, M @ AT(0, 0, low) @ Matrix.Scale(S, 4), s or slot) for node, M, s in places]))
    return out

def baked(key, todo, t0):
    """A map's pieces, thinned and baked, each with where it goes: from the cache if none of them changed."""
    res = MAP_RES[key] // (4 if DRAFT else 1)
    file = clay_cache.path('map', key + ('-draft' if DRAFT else ''), clay_cache.digest([(n, c.parts, c.slots, S, vox, tris, places, hide) for n, c, S, vox, tris, places, hide in todo], res, sculpt_slots, sculpted, dense, bake, cull), 'blend')
    if clay_cache.hit(file):
        print('%s: unchanged, from the cache %.0fs' % (key, time.time() - t0), flush=True)
        return [(o, [(node, Matrix(M), slot) for node, M, slot in json.loads(o['places'])]) for o in clay_cache.load_baked(file)]
    L = dense(todo, t0)
    area = sum(sum(p.area for p in o.data.polygons) * pl[0][1].to_scale()[0] ** 2 for o, _, pl in L)
    for i, q in enumerate(L): q[0].name = 'p%03d' % i
    lo = bake([q[0] for q in L], [q[1] for q in L], res, key)
    out = []
    for i, (_, _, places) in enumerate(L):
        o = lo['p%03d' % i]; o['places'] = json.dumps([(node, [list(r) for r in M], slot) for node, M, slot in places]); out.append((o, places))
    clay_cache.save_baked(file, [o for o, _ in out])
    print('baked %s: %.0f m2 on a %d map, %.0f texels/m, %.0fs' % (key, area, min(res * 2, 8192), min(res * 2, 8192) / max(area, 1) ** .5, time.time() - t0), flush=True)
    return out

def main():
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); clay_words.clear(); prev = opt('--preview'); want = opt('--only'); want = want.split(',') if want else None; which = opt('--set', 'shell,furn,firebox')
    if '--check-cache' in A: return clay_cache.check()
    COL = source_colours(); mats, nodes = {}, {}
    from clay_furniture import furniture, PIVOTS
    room = which if which in ('inside', 'beds') else None   # the furniture of 2026-12-28 (clay_inside.py), in two files
    if room or '--colours' in A: import clay_inside; COL.update(clay_inside.slot_colours())
    if '--colours' in A: return recolour(COL)
    if room: PIECES.clear(); PIECES.update(clay_inside.pieces_of(room)); [PIVOTS.setdefault(p[0], Matrix.Identity(4)) for q in PIECES.values() for p in q[5]]
    maps = {}   # map -> [(name, Part, S, vox, tris, places, hide)]
    for n, (group, f, S, vox, tris, places, hide) in PIECES.items():
        if not room and ('firebox' if group == 'firebox' else 'shell') not in which or want and group not in want and n not in want or not places: continue
        if DRAFT: vox = vox * 2
        c = Part(n, S, vox, tris); f(c); c.slots = [q or places[0][2] for q in c.slots]
        maps.setdefault(map_of(n, group, room), []).append((n, c, S, vox, tris, places, hide))
    old = furniture(None, nodes) if room == 'inside' and (not want or 'old' in want) else []
    furn = furniture(want, nodes) if 'furn' in which and (not want or any(w.startswith(('Item_', 'Decor_')) for w in want)) else []
    def material(slot, key, img=None):
        k = slot + '@' + key
        if k not in mats:
            m = mats[k] = img.copy() if img else bpy.data.materials.new(k); m.name = k; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); q = COL[slot]
            b.inputs['Roughness'].default_value = matte(slot, q[1]); b.inputs['Metallic'].default_value = min(q[2], .3)
        return mats[k]
    def spread(o, places, key, img=None):
        for node, M, slot in places:
            q = o.copy(); q.data = o.data.copy(); q.data.materials.clear(); q.data.materials.append(material(slot, key, img)); bpy.context.collection.objects.link(q); q.data.transform(M)
            q.matrix_world = Matrix.Identity(4); nodes.setdefault(node, []).append(q)
        bpy.data.objects.remove(o)
    plain = {'InsideOld': old, 'CabinFurn': furn}   # the 1.0 models resculpted: baked every time
    if prev:
        for key, L in [(k, dense(v, t0)) for k, v in maps.items()] + list(plain.items()):
            for o, _, pl in L:   # the colour itself, for Workbench
                a = o.data.color_attributes['Col']; v = np.empty(len(o.data.vertices) * 4, np.float32); a.data.foreach_get('color', v); v = v.reshape(-1, 4)
                by = {}; [by.setdefault(p[2], []).append(p) for p in pl]
                for s, q in by.items(): d = o.copy(); d.data = o.data.copy(); bpy.context.collection.objects.link(d); w = v.copy(); w[:, :3] *= COL[s][0]; d.data.color_attributes['Col'].data.foreach_set('color', w.ravel()); spread(d, q, key)
                bpy.data.objects.remove(o)
        if room: return clay_inside.sheet(nodes, prev)
        row = sorted({n.partition('/')[0] for n in nodes if n.startswith(('Item_', 'Decor_')) and n != 'Item_door'})
        for n, obs in nodes.items():
            for o in obs: o.location.x += 10.2 if n == 'Cabin_pegrail' else 12.5 + 1.7 * row.index(n.partition('/')[0]) if n.partition('/')[0] in row else 0
        for o in nodes.get('Item_door', []): o.location += Vector((1.45, -3.08, 0))
        return preview([o for q in nodes.values() for o in q], [], prev, VIEWS)
    done = [(k, baked(k, v, t0)) for k, v in maps.items()]
    for key, L in plain.items():
        if not L: continue
        for i, q in enumerate(L): q[0].name = 'p%03d' % i
        lo = bake([q[0] for q in L], [q[1] for q in L], (2048 if key == 'InsideOld' else 4096) // (4 if DRAFT else 1), key); print('baked %s %.0fs' % (key, time.time() - t0), flush=True)
        done.append((key, [(lo['p%03d' % i], pl) for i, (_, _, pl) in enumerate(L)]))
    for key, L in done:
        for o, pl in L: spread(o, pl, key, o.data.materials[0])
    if room: return export('clay_' + room, nodes, COL, PIVOTS, t0)
    for file, mine in (('clay_cabin', lambda n: n.startswith('Cabin_') and n != 'Cabin_firebox' or n == 'Item_door'), ('clay_firebox', lambda n: n == 'Cabin_firebox' or n.startswith('Hearth_')), ('clay_furniture', lambda n: n.startswith(('Item_', 'Decor_')) and n != 'Item_door')):
        part = {n: o for n, o in nodes.items() if mine(n)}
        if part: export(file, part, COL, PIVOTS, t0)

def glb_edit(path, edit):
    """edit(json) on a glb's JSON chunk; the geometry and pictures stay byte for byte."""
    b = open(path, 'rb').read(); n = struct.unpack_from('<I', b, 12)[0]; j = json.loads(b[20:20 + n]); rest = b[20 + n:]
    edit(j)
    s = json.dumps(j, separators=(',', ':')).encode(); s += b' ' * (-len(s) % 4); open(path, 'wb').write(struct.pack('<4sIIII', b'glTF', 2, 20 + len(s) + len(rest), len(s), 0x4E4F534A) + s + rest)

def colour(m, q, COL):   # the slot's colour multiplies the shared map: the exporter only writes one or the other
    p = m.setdefault('pbrMetallicRoughness', {}); p['baseColorFactor'] = [*COL[q][0], 1]; p['roughnessFactor'] = matte(q, COL[q][1])
    if q in GLOWS: m['emissiveFactor'] = GLOWS[q]

def recolour(COL):
    """--colours: the built glbs take today's colours. A colour painted into a map ('Paint', and tones) needs a bake."""
    for file in ('clay_cabin', 'clay_firebox', 'clay_furniture', 'clay_inside', 'clay_beds'):
        path = os.path.join(OUT, file + '.glb')
        if not os.path.exists(path): continue
        def edit(j):
            for m in j['materials']:
                q = m.get('extras', {}).get('slot')
                if q is None: sys.exit('%s.glb was built before --colours: build it once' % file)
                colour(m, q, COL)
        glb_edit(path, edit); print('CABIN CLAY COLOURS OK: ' + file)

def export(file, nodes, COL, pivots, t0):
    """Joins each node ('Item_bed', or 'Item_bed/Post.001' for a part that keeps its own name and pivot) and writes the glb."""
    made, all_ = {}, []
    for n in sorted(nodes, key=lambda n: n.count('/')):   # parents first
        obs = nodes[n]; up, _, name = n.rpartition('/')
        if obs:
            only(*obs)
            if len(obs) > 1: bpy.ops.object.join()
            o = bpy.context.view_layer.objects.active
        else: o = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(o)
        if up and up not in made: made[up] = e = bpy.data.objects.new(up, None); bpy.context.collection.objects.link(e); all_.append(e)
        made[n] = o; all_.append(o); o.name = name
        if up:
            W = Matrix.Identity(4); k = n
            while '/' in k: W = pivots[k] @ W; k = k.rpartition('/')[0]
            if obs: o.data.transform(W.inverted()); o.data.name = name
            o.parent = made[up]; o.matrix_parent_inverse = Matrix.Identity(4); o.matrix_basis = pivots[n]
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in all_ if o.type == 'MESH'}
    only(*all_); os.makedirs(OUT, exist_ok=True); path = os.path.join(OUT, file + ('_DRAFT' if DRAFT else '') + '.glb'); bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
    def edit(j):
        for m in j['materials']: q = m['name'].split('@')[0]; m['name'] = q.split(':')[-1]; m['extras'] = {'slot': q}; colour(m, q, COL)
    glb_edit(path, edit)
    print('CABIN CLAY OK: %s, %d nodes, %d triangles %s, %.0f s' % (file, len(nodes), sum(tris.values()), {k: v for k, v in tris.items() if '/' not in k and v > 4000}, time.time() - t0), flush=True)

if __name__ == '__main__': main()
