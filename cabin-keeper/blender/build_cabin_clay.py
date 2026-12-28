"""
The mountain inn in clay (Christian, 2026-12-22): the 1.0 cabin on the same measurements, modelled the way the town's stores are.

  blender.exe -b --factory-startup --python blender/build_cabin_clay.py -- --set shell   (and --set furn, side by side: 3 to 4 minutes)
  a look without baking: --only porch,door,Item_bed --preview <path> --views porch,f0

Writes godot/assets/models/clay_cabin.glb (shell) and clay_furniture.glb (furn). The shell, porch, door, window frames, peg rail, skirt and woodpile slats are
sculpted here (clay_kit.py); the furniture (clay_furniture.py) is resculpted part by part from the 1.0 models.

Unlike the stores (one baked material each), every surface keeps the 1.0 material NAME (LogA, Floor1, WoodDark, RugC...), because
decor.gd repaints the cabin by those names. A material is its plain colour times a shared grey map (`...Clay`: grain, creases,
thumb marks) plus a shared normal map, so a bought colour or pattern keeps the clay under it.
Blender's axes, the cabin's own space: x right, z up, the front door faces -Y (the game's z is -y).
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *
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
WOODS = ('LogA', 'LogB', 'LogC', 'LogEnd', 'Floor1', 'Floor2', 'Floor3', 'Plank', 'Plank2', 'Beam', 'Wood', 'WoodLight', 'WoodDark', 'DoorWood', 'DoorWood2')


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
WIN_FRONT, DOOR, WIN_LEFT, WIN_RIGHT = (-1.7, 1.3, 1.0, 2.05), (2.0, 1.1, 0, 2.15), (.3, 1.3, 1.0, 2.05), (-1.9, 1.0, 1.1, 1.95)   # centre, width, y0, y1 along the game's x or z: build_cabin.py, inn_dress.gd WINDOWS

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
lay('Cabin_porch', 'x', 5.1, 2.45, -4.4, 4.4, .1)
for (L, r), P in LOGS.items():
    n = min(3, (len(P) + 3) // 4)
    for v in range(n): piece('shell' if P[0][0] == 'Cabin_shell' else 'porch', 'log%d_%d_%d' % (L * 1000, r * 1000, v), 70 + 120 * L, P[v::n])(lambda c, L=L, r=r, v=v: log(c, L, r, v * 3.3 + L + r * 10))
@piece('porch', 'post', 420, [('Cabin_porch', AT(x, -5.1, 1.285) @ RZ(t), s) for x, t, s in ((-4.25, 0, 'LogA'), (-1.4, 2, 'LogB'), (1.4, 4, 'LogA'), (4.25, 1, 'LogB'))])
def _(c):
    with c.at((0, 0, 0), ay=90): log(c, 2.43, .092, 5.5)
@piece('shell', 'logend', 300, ENDS, S=1.5)
def _(c):   # the sawn end, its rings a rolled string
    c.P(lambda x, y, z: smax(np.hypot(y, z) - .122 - .004 * noise(x, y, z, 9), np.abs(x - .002) - .013, .012), ('LogEnd', mottle(20, .25)), (-.02, .02, -.14, .14, -.14, .14))
    c.line([(.016, t * .0135 * math.cos(t * 1.15), t * .0135 * math.sin(t * 1.15)) for t in np.linspace(.6, 7.6, 34)], .0065, 'LogRing', n=2)

for i, (lo, hi) in enumerate(((0, 1.2), (1.2, 2.6), (2.6, 5.9), (5.9, 9))):   # the clay between the logs: ropes pressed into the grooves
    P = [q for q in ROPES if lo < q[4] - q[3] <= hi]
    if not P: continue
    L = max(q[4] - q[3] for q in P)
    pl = [('Cabin_shell', (AT((u + v) / 2, -f, y) if a == 'x' else AT(f, -(u + v) / 2, y) @ RZ(pi / 2)) @ RZ(pi * int(rng.integers(2))) @ Matrix.Diagonal(((v - u) / L, 1, 1, 1)), None) for a, f, y, u, v in P]
    piece('shell', 'rope%d' % i, 40 + 50 * L, pl)(lambda c, L=L, i=i: c.P(lambda x, y, z: smax(np.hypot(y, z * 1.15) - .034 - .005 * noise(x + i, y, z, 9) - .003 * noise(x, y, z, 23), np.abs(x) - L / 2, .02), ('Chink', mottle(12, .35)), (-L / 2, L / 2, -.045, .045, -.045, .045)))

def board(c, L, w, t, seed, slot='Floor1', amt=.45, r=.018):   # a fat plank along x, its middle on the origin
    g = woodtone(0, 34, amt, seed)
    c.P(lambda x, y, z: rbox(x, y, z, (0, 0, 0), (L / 2, w / 2, t / 2), min(r, t * .45)) - .0016 * noise(x + seed, y, z, 11) + .001, (slot, g), (-L / 2, L / 2, -w / 2, w / 2, -t / 2, t / 2))
def floor(node, group, tag, x0, rows, w, z0, top, t, runs, slots, lengths, tris):
    P = {(L, v): [] for L in lengths for v in range(2)}
    for r in range(rows):
        x = x0
        for L in runs[r % len(runs)]: P[L, int(rng.integers(2))].append((node, AT(x + L / 2, -(z0 + (r + .5) * w), top - t / 2) @ RZ(pi * int(rng.integers(2))), any_of(*slots))); x += L
    for (L, v), pl in P.items():
        if pl: piece(group, '%s%d_%d' % (tag, L * 100, v), tris * L, pl, S=2.4)(lambda c, L=L, v=v: board(c, L - .010, w - .010, t, L + v * 5))
floor('Cabin_shell', 'shell', 'board', -4.2, 20, .32, -3.2, -.001, .05, [(2.8, 2.8, 2.8), (1.4, 2.8, 2.1, 2.1), (2.1, 2.8, 2.1, 1.4), (2.8, 1.4, 1.4, 2.8), (1.4, 2.1, 2.1, 2.8)], ('Floor1', 'Floor2', 'Floor3'), (1.4, 2.1, 2.8), 40)
floor('Cabin_porch', 'porch', 'deck', -4.4, 7, .28, 3.22, .075, .055, [(4.4, 4.4), (2.2, 4.4, 2.2), (4.4, 2.2, 2.2)], ('Floor1', 'Floor2', 'Plank'), (2.2, 4.4), 40)
piece('shell', 'subfloor', 40, [('Cabin_shell', AT(0, 0, -.13), None)], S=8)(lambda c: c.box((0, 0, .005), (8.4, 6.4, .08), 'FloorDark', .02))
piece('porch', 'subdeck', 40, [('Cabin_porch', AT(0, -4.2, 0), None)], S=8)(lambda c: c.box((0, 0, -.04), (8.8, 2.0, .06), 'FloorDark', .02))

# ---- gables and roof
def gable(c, odd):
    for i in range(25):
        a = -3.25 + i * .26; top = 1.55 * (1 - abs(a + .13) / 3.3)
        if i % 2 == odd and top > .05: c.box((a + .125, 0, -.03), (.252, .18, top + .03), ('Plank2' if odd else 'Plank', woodtone(2, 24, .45, i * 1.3)), .03, .003, .004)
for odd in (0, 1): piece('shell', 'gable%d' % odd, 1000, [('Cabin_shell', AT(g * 4.1, 0, H) @ RZ(g * pi / 2), None) for g in (-1, 1)])(lambda c, odd=odd: gable(c, odd))
piece('shell', 'gableback', 60, [('Cabin_shell', AT(g * 4.1, 0, H) @ RZ(g * pi / 2), None) for g in (-1, 1)], S=3)(lambda c: c.P(lambda x, y, z: smax(poly2(x, z, ((-3.2, -.03), (3.2, -.03), (0, 1.50))), np.abs(y) - .035, .01), 'Plank2', (-3.25, 3.25, -.05, .05, -.05, 1.55)))   # behind the boards: daylight came through between them
PEAK, RUN = H + 1.55, 3.75
RISE = 1.55 * RUN / 3.3; SL, ANG = math.hypot(RUN, RISE) + .12, math.atan2(RISE, RUN)
SLOPE = lambda front, up=0: AT(0, -RUN / 2 if front else RUN / 2, PEAK - RISE / 2 + .08 + up) @ RX(ANG if front else -ANG)   # a slope's own frame: y up the roof (or down it), z out of it
def planks(node, group, tag, L, w, t, frames, n=3):
    P = [(node, F @ AT(-4.5 + (i + .5) * .75, 0, 0) @ RZ(pi / 2 + pi * int(rng.integers(2))), any_of('Plank', 'Plank2')) for F in frames for i in range(12)]
    for v in range(n): piece(group, '%s%d' % (tag, v), 260 if L > 3 else 160, P[v::n])(lambda c, v=v: board(c, L, w, t, v * 4.1 + L, 'Plank', .5, .035))
planks('Cabin_shell', 'shell', 'roofplank', SL, .738, .14, [SLOPE(True), SLOPE(False)])
piece('shell', 'roofdeck', 30, [('Cabin_shell', SLOPE(f), None) for f in (True, False)], S=8)(lambda c: c.box((0, 0, -.03), (9.0, SL - .02, .07), 'Plank2', .01))
def snowroof(c, lx, ly, th, roll, up=1):   # up: which end of y is the eave
    e = up * (ly / 2 - .03)
    c.P(lambda x, y, z: smin(rbox(x, y, z, (0, 0, 0), (lx / 2, ly / 2, th / 2), th * .48), cap(x, y, z, (-lx / 2 + roll, e, .01), (lx / 2 - roll, e, .01), roll, roll), .12) - .032 * noise(x, y, z * 0, 1.5) - .012 * noise(x + 3, y, z * 0, 4.3), 'Snow', (-lx / 2 - .06, lx / 2 + .06, -ly / 2 - roll - .06, ly / 2 + roll + .06, -th / 2 - roll, th / 2 + roll + .05), .02)
piece('shell', 'snowback', 2600, [('Cabin_shell', SLOPE(False, .19), None)], S=5)(lambda c: snowroof(c, 9.2, SL + .10, .24, .17))
piece('shell', 'snowfront', 1800, [('Cabin_shell', SLOPE(True, .19), None)], S=5)(lambda c: snowroof(c, 9.2, SL + .10, .24, .11, -1))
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

# ---- clay pressed into what the logs leave open: under the eaves, and over and under a window whose frame falls short of the next log
def fill(name, axis, fixed, c0, w, y0, y1):
    piece('shell', name, 90, [('Cabin_shell', AT(c0, -fixed, y0) if axis == 'x' else AT(fixed, -c0, y0) @ RZ(pi / 2), None)], S=2)(lambda c: c.box((0, 0, 0), (w, .19, y1 - y0), ('Chink', mottle(12, .35)), .03, .003, .005))
for g in (-1, 1): fill('eave%d' % g, 'x', g * 3.1, 0, 8.5, 2.78, 2.90)
fill('sillfront', 'x', 3.1, WIN_FRONT[0], WIN_FRONT[1] + .30, .81, .91); fill('headfront', 'x', 3.1, WIN_FRONT[0], WIN_FRONT[1] + .30, 2.10, 2.27); fill('headright', 'z', 4.1, WIN_RIGHT[0], WIN_RIGHT[1] + .30, 2.00, 2.12)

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
piece('shell', 'hearth', 1500, [('Cabin_shell', AT(0, 2.5, 0), None)], S=2.5, hide=lambda x, y, z, n: (z < .004) & (n[:, 2] < -.5))(lambda c: stones(c, -1.4, 1.4, 0, .142, -.5, .5, .142, 3, True))
@piece('shell', 'breast', 6500, [('Cabin_shell', AT(0, 2.68, 0), None)], S=2.5)
def _(c):   # the piers, the lintel course and the chimney breast; its back is against the wall
    for a, b in ((-1.2, -.71), (.71, 1.2)): stones(c, a, b, .13, 1.14, -.32, .32, .2, int(a * 10) + 40)
    stones(c, -1.2, 1.2, 1.14, 1.5, -.32, .32, .18, 8); stones(c, -.95, .95, 1.6, 2.86, -.22, .32, .21, 9)
@piece('shell', 'chimney', 4200, [('Cabin_shell', AT(0, 3.45, 0), None)], S=3)
def _(c):
    stones(c, -.65, .65, -.1, 5.6, -.25, .25, .285, 12, back=.035)
    c.box((0, 0, 5.54), (1.56, .74, .20), 'Stone3', .07, .004, .010); c.P(lambda x, y, z: np.maximum(rbox(x, y, z, (0, 0, 5.77), (.70, .30, .085), .075) + .02 * noise(x, y, z, 5), .07 - rbox(x, y, z * 0, (0, 0, 0), (.30, .13, 1), .05)), 'Snow', (-.74, .74, -.34, .34, 5.68, 5.88), .01); c.box((0, 0, 5.70), (.64, .30, .05), 'Soot', .02)
@piece('shell', 'mantel', 700, [('Cabin_shell', AT(0, 2.59, 0), None)], S=2)
def _(c):
    g = ('WoodDark', woodtone(0, 30, .4, 2)); c.box((0, 0, 1.49), (2.94, .84, .13), g, .045, .004, .006)
    for x in (-1.05, 1.05): c.box((x, -.17, 1.29), (.15, .26, .22), g, .05); c.ball((x, -.26, 1.33), (.075, .08, .075), g, .03)
# the firebox (Christian, 2026-12-27: "the plain blackness"): brick on its back and sides, black where the smoke goes up, an iron plate behind the fire and a bed of ash
def sooted(t): return lambda x, y, z: t(x, y, z) * tone(len(x), (.10, .085, .08), .30 + .62 * np.exp(-((x + .12) / (.20 + .34 * np.clip(z, 0, 1.1))) ** 2) * ss(z, .02, .55) + .45 * ss(z, .55, 1.05))
def bricks(c, u0, u1, h, place, seed):   # courses in a running bond; place(u, z, du, dz, out) -> the brick's middle and size
    q = np.random.default_rng(seed); n = round(h / .072); dz = h / n
    for k in range(n):
        e = u0 - (.095 if k % 2 else 0)
        while e < u1 - .01:
            a, b = max(e, u0), min(e + .19, u1); e += .19
            if b - a < .025: continue
            C, S = place((a + b) / 2, (k + .5) * dz, b - a - .010, dz - .010, q.uniform(0, .010)); sd = q.uniform(0, 9)
            c.P(lambda x, y, z, C=C, S=S, sd=sd: rbox(x, y, z, C, S, .009) - .0025 * noise(x + sd, y, z, 26), (str(q.choice(('BrickA', 'BrickA', 'BrickB'))), sooted(mottle(24, .45))), (C[0] - S[0] - .008, C[0] + S[0] + .008, C[1] - S[1] - .008, C[1] + S[1] + .008, C[2] - S[2] - .008, C[2] + S[2] + .008), .002)
@piece('shell', 'firebox', 4200, [('Cabin_shell', AT(0, 2.68, .142), None)], S=1.6)
def _(c):   # its floor on z 0, the room toward -Y
    m = ('Mortar', sooted(mottle(20, .3))); h = 1.02
    c.box((0, .285, -.01), (1.44, .05, h + .02), m, .01); bricks(c, -.69, .69, h, lambda u, z, du, dz, o: ((u, .262 - o / 2, z), (du / 2, .020 + o / 2, dz / 2)), 5)
    for g in (-1, 1):
        c.box((g * .712, .02, -.01), (.030, .56, h + .02), m, .008); bricks(c, -.24, .24, h, lambda u, z, du, dz, o, g=g: ((g * (.700 - o / 2), u, z), (.014 + o / 2, du / 2, dz / 2)), 7 + g)
    c.box((0, 0, h - .045), (1.44, .60, .05), 'Soot', .01); c.box((0, .02, -.012), (1.42, .58, .014), m, .004)
    iron = ('Iron', mottle(30, .5)); arch = lambda x, z, w, r: np.maximum(np.where(z > r, np.hypot(x, z - r), np.abs(x)) - w, -z)   # the plate: an arch with a pine on it
    F = lambda x, z: arch(x + .12, z - .03, .235, .30)
    c.P(lambda x, y, z: smax(F(x, z), np.abs(y - .222) - .016, .006), iron, (-.37, .13, .20, .245, .02, .58))
    c.P(lambda x, y, z: smax(np.abs(F(x, z) + .020) - .010, np.abs(y - .204) - .010, .006), iron, (-.37, .13, .19, .22, .02, .58), .004)
    for k in range(3): c.P(lambda x, y, z, k=k: smax(poly2(x + .12, z, ((-.125 + .028 * k, .16 + .085 * k), (.125 - .028 * k, .16 + .085 * k), (0, .30 + .085 * k))) - .006, np.abs(y - .203) - .011, .006), iron, (-.26, .02, .188, .218, .14, .50), .004)
    c.box((-.12, .203, .105), (.034, .022, .065), iron, .006)
@piece('shell', 'ash', 1500, [('Cabin_shell', AT(0, 2.68, .142), None)], S=1.2)
def _(c):   # a drift of ash, deepest under the fire and against the back, with charcoal in it
    top = lambda x, y: .012 + .034 * np.exp(-((x + .12) / .30) ** 2 - ((y - .06) / .20) ** 2) + .022 * ss(y, .02, .24) * (1 - .5 * ss(np.abs(x), .4, .68)) + .006 * noise(x, y, x * 0, 13) + .003 * noise(x, y, x * 0, 41)
    c.P(lambda x, y, z: smax(z - top(x, y) + .5 * np.maximum(ss(np.abs(x), .60, .70), ss(-y, .15 + .03 * np.sin(x * 11), .24)) * .06, -z - .004, .003), ('Ash', lambda x, y, z: tone(len(x), (.34, .31, .30), .75 * ss(noise(x, y, z, 17) + .5 * noise(x, y, z, 47), .25, .9))), (-.69, .69, -.26, .25, -.006, .085))
    q = np.random.default_rng(21)
    for i in range(34):
        x, y = q.uniform(-.60, .60), q.uniform(-.17, .20); r = q.uniform(.009, .021); c.ball((x, y, float(top(np.array([x]), np.array([y]))[0]) + r * .25), (r * q.uniform(.9, 1.5), r, r * .7), ('Char', mottle(60, .4)), .002, .004, 50)
@piece('shell', 'doorframe', 700, [('Cabin_shell', AT(2.0, -3.1, 0), None)], S=2)
def _(c):   # fat posts and a lintel over the logs' cut ends; the leaf's own opening stays 1.1 m
    for g in (-1, 1): c.box((g * .6175, 0, -.01), (.145, .37, 2.20), ('Beam', woodtone(2, 30, .4, g)), .035, .003, .004)
    c.box((0, 0, 2.140), (1.52, .41, .178), ('Beam', woodtone(0, 30, .4, 3)), .045, .003, .005)

# ---- the porch roof
PORCH = lambda up, z=4.25: AT(0, -z, up) @ RX(.18)
planks('Cabin_porch', 'porch', 'porchplank', 2.3, .738, .12, [PORCH(2.62)])
piece('porch', 'snowporch', 1800, [('Cabin_porch', PORCH(2.775, 4.27), None)], S=5)(lambda c: snowroof(c, 9.1, 2.34, .19, .105, -1))
ice_run('Cabin_porch', 'porch', 'pice', -4.35, 4.35, -5.42, 2.565, .2)

# ---- the front door: hinge at x 0, spans +x, its outside faces -Y
@piece('door', 'door', 5200, [('Item_door', Matrix.Identity(4), None)], S=1.1, vox=.0034)
def _(c):
    W, DH = 1.1, 2.15
    for i in range(5): c.box(((i + .5) * W / 5, 0, .004), (W / 5 - .004, .072, DH - .01), (('DoorWood', 'DoorWood2')[i % 2], woodtone(2, 60, .45, i * 2.1)), .018, .0015, .002)
    c.box((W / 2, .002, .015), (W - .03, .034, DH - .04), 'DoorWood', .005)   # no light between the boards
    g = ('DoorWood2', woodtone(0, 60, .45, 4))
    for z in (.45, 1.65): c.box((W / 2, .050, z - .065), (1.0, .036, .13), g, .015)
    with c.at((W / 2, .049, 1.05), ay=-math.degrees(math.atan2(1.08, .95))): c.box((0, 0, -.05), (1.30, .030, .10), g, .014)
    for z in (.45, 1.65):
        c.rod((.03, -.040, z), (.50, -.040, z), .024, 'Iron', .016); c.torus((.55, -.040, z), .036, .012, 'Iron', axis=1); [c.ball((x, -.062, z), .015, 'Iron') for x in (.08, .26, .42)]
    c.box((W - .125, -.042, .93), (.11, .022, .16), 'Iron', .010); c.ball((W - .12, -.078, 1.0), .042, 'Brass'); c.ball((W - .12, .070, 1.0), .042, 'Brass'); c.rod((W - .12, -.07, 1.0), (W - .12, .06, 1.0), .018, 'Brass')
    r = np.random.default_rng(3)
    with c.at((W / 2, -.075, 1.62)):
        q = ('Wreath', mottle(60, .45)); c.torus((0, 0, 0), .20, .042, q, axis=1)
        for i in range(120): a = i * tau / 120; e = a + r.uniform(.5, 1.3) * (1 if i % 2 else -1); p = (.20 * math.cos(a), -.014, .20 * math.sin(a)); l = r.uniform(.05, .085); c.rod(p, (p[0] + l * math.cos(e), -.014 - r.uniform(0, .05), p[2] + l * math.sin(e)), .015, q, .006, k=.003)
        for i in range(9): a = i * tau / 9 + .3; c.ball((.20 * math.cos(a), -.062, .20 * math.sin(a)), .020, 'Berry')
        for g in (-1, 1): c.ball((g * .052, -.066, -.205), (.055, .022, .034), 'Bow', .006); c.rod((g * .012, -.06, -.22), (g * .055, -.058, -.33), .017, 'Bow', .022)
        c.ball((0, -.078, -.205), .022, 'Bow')

# ---- window frames: origin at the middle of the opening's foot, in the wall's middle, the outside to -Y (inn_dress.gd _windows)
for tag, w, h in (('w130', 1.3, 1.05), ('w100', 1.0, .85)):
    def _(c, w=w, h=h):
        g, u = ('Beam', woodtone(0, 34, .4, w)), ('Beam', woodtone(2, 34, .4, w))
        c.box((0, 0, -.07), (w + .22, .31, .10), g, .032, .003, .003); c.box((0, 0, h - .025), (w + .22, .31, .10), g, .032, .003, .003); c.box((0, 0, h / 2 - .032), (w, .26, .064), g, .024)
        for x in (-w / 2 - .025, w / 2 + .025): c.box((x, 0, -.05), (.095, .29, h + .10), u, .030, .003, .003)
        c.box((0, 0, 0), (.072, .26, h), u, .026); c.box((0, .215, -.032), (w + .32, .21, .042), g, .018)
    piece('windows', 'frame_' + tag, 1500, [('Cabin_window_' + tag, Matrix.Identity(4), None)], S=1.4)(_)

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
def _(c):   # the woodpile's sides, its middle on the origin
    for k in range(4):
        z = .22 + k * .27; a, b = ('Plank', 'Plank2') if k % 2 else ('Plank2', 'Plank')
        c.box((0, .5, z - .07), (1.88, .040, .14), (a, woodtone(0, 40, .45, k)), .017); [c.box((g * .94, .02, z - .07), (.040, .97, .14), (b, woodtone(1, 40, .45, k)), .017) for g in (-1, 1)]


# ---------------------------------------------------------------- build
VIEWS = {'out': ((9, -15, 4.5), (0, 0, 1.6)), 'porch': ((-2.5, -9.5, 1.7), (1.5, -3.5, 1.4)), 'back': ((-8, 11, 5), (0, 0, 2)), 'in': ((2.5, -2.4, 1.7), (-.8, 2.6, 1.1)), 'hearth': ((.4, -.6, 1.6), (.1, 2.7, 1.0)),
         'indoor': ((-1.0, 1.6, 1.6), (1.6, -2.9, 1.2)), 'door': ((2.0, -6.3, 1.5), (2.0, -3.1, 1.2)), 'corner': ((6.6, -5.4, 1.8), (4.2, -3.0, 1.3)), **{'f%d' % i: ((12.5 + 5.1 * i + 1.7, -3.4, 1.7), (12.5 + 5.1 * i + 1.7, 0, .55)) for i in range(9)}, 'small': ((10.2, -2.2, .6), (10.2, 0, .1))}
NEW = {'ScarfGreen': (0x3F6B55, .95), 'ScarfCream': (0xE8DCC7, .95), 'HatRed': (0x8E3B35, .95), 'BrickA': (0x8A4B36, .95), 'BrickB': (0x74402F, .95), 'Ash': (0xA39C94, 1.0), 'Char': (0x221D1B, .95)}   # the peg rail's wool, which 1.0 built in code

def source_colours():   # name -> (linear rgb, roughness, metallic), read off the 1.0 models: one place holds the colours
    out = {k: (tuple(rgb(h)), r, 0.0) for k, (h, r) in NEW.items()}
    for f in ('cabin', 'furniture', 'decor'):   # 'Wood' is the cabin's own, 'furniture:Wood' the armchair's
        import json, struct
        b = open(os.path.join(ASSETS, f + '.glb'), 'rb').read(); j = json.loads(b[20:20 + struct.unpack_from('<I', b, 12)[0]])
        for m in j['materials']:
            p = m.get('pbrMetallicRoughness', {}); out[m['name'] if f == 'cabin' else f + ':' + m['name']] = (tuple(p.get('baseColorFactor', (1, 1, 1, 1))[:3]), p.get('roughnessFactor', 1), p.get('metallicFactor', 1))
    return out
def matte(name, rough): name = name.split(':')[-1]; return .30 if name == 'Ice' else .5 if name in ('Brass', 'Nail') else max(rough, .74)   # clay, not plastic

def main():
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); clay_words.clear(); prev = opt('--preview'); want = opt('--only'); want = want.split(',') if want else None; which = opt('--set', 'shell,furn')
    COL = source_colours(); mats, nodes = {}, {}
    sets = {'CabinShell': [], 'CabinFurn': []}   # his, tris, places: each set shares one pair of maps
    from clay_furniture import furniture, PIVOTS
    for n, (group, f, S, vox, tris, places, hide) in PIECES.items():
        if 'shell' not in which or want and group not in want and n not in want or not places: continue
        c = Part(n, S, vox, tris); f(c); slots = [q or places[0][2] for q in c.slots]; c.slots = slots; obs = sculpt_slots(c)
        areas = [sum(p.area for p in o.data.polygons) for _, o in obs]; print('%-14s %7d faces x%-3d %4.0fs' % (n, sum(len(o.data.polygons) for _, o in obs), len(places), time.time() - t0), flush=True)
        for (slot, o), a in zip(obs, areas):
            low = o['low'] * S
            if hide: cull(o, lambda q, nn: hide(q[:, 0] * S, q[:, 1] * S, q[:, 2] * S + low, nn))
            sets['CabinShell'].append((o, max(24, tris * (a / sum(areas)) ** .8), [(node, M @ AT(0, 0, low) @ Matrix.Scale(S, 4), s or slot) for node, M, s in places]))
    if 'furn' in which and (not want or any(w.startswith(('Item_', 'Decor_')) for w in want)): sets['CabinFurn'] = furniture(want, nodes); print('furniture %.0fs' % (time.time() - t0), flush=True)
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
    for key, L in sets.items():
        if not L: continue
        if prev:
            for o, _, pl in L:   # the colour itself, for Workbench
                a = o.data.color_attributes['Col']; v = np.empty(len(o.data.vertices) * 4, np.float32); a.data.foreach_get('color', v); v = v.reshape(-1, 4)
                by = {}; [by.setdefault(p[2], []).append(p) for p in pl]
                for s, q in by.items(): d = o.copy(); d.data = o.data.copy(); bpy.context.collection.objects.link(d); w = v.copy(); w[:, :3] *= COL[s][0]; d.data.color_attributes['Col'].data.foreach_set('color', w.ravel()); spread(d, q, key)
                bpy.data.objects.remove(o)
            continue
        for i, q in enumerate(L): q[0].name = 'p%03d' % i
        lo = bake([q[0] for q in L], [q[1] for q in L], 4096, key); print('baked %s %.0fs' % (key, time.time() - t0), flush=True); img = bpy.data.materials[key + 'Clay']
        for i, (_, _, pl) in enumerate(L): spread(lo['p%03d' % i], pl, key, img)
    if prev:
        row = sorted({n.partition('/')[0] for n in nodes if n.startswith(('Item_', 'Decor_')) and n != 'Item_door'})
        for n, obs in nodes.items():
            for o in obs: o.location.x += 10.2 if n == 'Cabin_pegrail' else 12.5 + 1.7 * row.index(n.partition('/')[0]) if n.partition('/')[0] in row else 0
        for o in nodes.get('Item_door', []): o.location += Vector((1.45, -3.08, 0))
        return preview([o for q in nodes.values() for o in q], [], prev, VIEWS)
    for file, mine in (('clay_cabin', lambda n: n.startswith('Cabin_') or n == 'Item_door'), ('clay_furniture', lambda n: n.startswith(('Item_', 'Decor_')) and n != 'Item_door')):
        part = {n: o for n, o in nodes.items() if mine(n)}
        if part: export(file, part, COL, PIVOTS, t0)

def export(file, nodes, COL, pivots, t0):
    """Joins each node ('Item_bed', or 'Item_bed/Post.001' for a part that keeps its own name and pivot) and writes the glb."""
    import json, struct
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
    only(*all_); path = os.path.join(OUT, file + '.glb'); bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
    b = open(path, 'rb').read(); n = struct.unpack_from('<I', b, 12)[0]; j = json.loads(b[20:20 + n]); rest = b[20 + n:]   # the slot's colour multiplies the shared map: the exporter only writes one or the other
    for m in j['materials']: q = m['name'].split('@')[0]; m['name'] = q.split(':')[-1]; m['pbrMetallicRoughness']['baseColorFactor'] = [*COL[q][0], 1]
    s = json.dumps(j, separators=(',', ':')).encode(); s += b' ' * (-len(s) % 4); open(path, 'wb').write(struct.pack('<4sIIII', b'glTF', 2, 20 + len(s) + len(rest), len(s), 0x4E4F534A) + s + rest)
    print('CABIN CLAY OK: %s, %d nodes, %d triangles %s, %.0f s' % (file, len(nodes), sum(tris.values()), {k: v for k, v in tris.items() if '/' not in k and v > 4000}, time.time() - t0), flush=True)

if __name__ == '__main__': main()
