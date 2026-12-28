"""
The new outside of the mountain cabin as a ROUGH model (Kevin, 2026-12-28): plain colours, real sizes, to judge the design
from eye level before any clay. Not exported, not used by the game.

Run it in the open Blender (Blender MCP):  exec(compile(open(PATH).read(), PATH, 'exec'), {'__file__': PATH, '__name__': 'cabin_rough'})
Blender's axes, the cabin's own space, as build_cabin_clay.py: x right, z up, the front door faces -Y (the game's z is -y).
Unchanged from the game: footprint, log rows, floor, roof slopes, door, side windows, porch depth. New: the 2 m front window
(grown to the left), three square posts, the gable over the door (no sign: Kevin, 2026-12-28), the taller chimney.
"""
import bpy, math, os, random
from mathutils import Matrix, Vector, noise
HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
rnd = random.Random(7)

H, ROW, R = 2.8, .28, .150                       # build_cabin_clay.py
WIN_FRONT, DOOR = (-2.05, 2.0, 1.0, 2.05), (2.0, 1.1, 0, 2.15)      # centre, width, z0, z1 (the game's front window is -1.7, 1.3)
WIN_LEFT, WIN_RIGHT = (-.3, 1.3, 1.0, 2.05), (1.9, 1.0, 1.1, 1.95)  # centre along Blender's y
SLOPE, PORCH_A = 1.55 / 3.3, .18
GX, GHALF, GEAVE, GPITCH, GFRONT = 2.0, 2.55, 2.50, math.tan(math.radians(23.5)), -5.50   # the gable: middle (the door's), half width, eave, slope, front edge
POSTS, POST_Y = (-4.25, -.25, 4.25), -4.98       # the two right ones stand evenly either side of the door
GROUND = -.06

COLS = {'Log': 0x7A4527, 'Log2': 0x86502E, 'Log3': 0x6E3D22, 'LogEnd': 0xD3A46A, 'Chink': 0xB9A584, 'Timber': 0xC08A50, 'Deck': 0x857868, 'Deck2': 0x776B5D,
        'Green': 0x2F4A35, 'Green2': 0x3A5840, 'Patch': 0xA8794B, 'Roof': 0x5F4A3A, 'Roof2': 0x6B5442, 'Snow': 0xEEF2F8, 'Stone': 0x8C8278, 'Stone2': 0x9B9086, 'Stone3': 0x766D64, 'Mortar': 0x4B4540,
        'Soot': 0x2A2422, 'Iron': 0x2A2725, 'Brass': 0xC9A04F, 'Red': 0xB03A30, 'Dark': 0x3A2416, 'Floor': 0x6B4226, 'Ice': 0xCFE7FB, 'Person': 0x5A7FA8, 'Glow': 0xF2A03C}
lin = lambda v: v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4
def mat(k, glow=0):
    m = bpy.data.materials.get('Rough_' + k) or bpy.data.materials.new('Rough_' + k); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); h = COLS.get(k, 0xFFC56A)
    c = [lin(((h >> s) & 255) / 255) for s in (16, 8, 0)] + [1]
    b.inputs['Base Color'].default_value = c; b.inputs['Roughness'].default_value = .85; m.diffuse_color = c
    if glow: b.inputs['Emission Color'].default_value = c; b.inputs['Emission Strength'].default_value = glow
    return m

old = bpy.data.collections.get('CabinRough')
if old:
    for o in list(old.objects): bpy.data.objects.remove(o)
    bpy.data.collections.remove(old)
C = bpy.data.collections.new('CabinRough'); bpy.context.scene.collection.children.link(C)

def mesh(name, vs, fs, m, M=None, smooth=False, bevel=0):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in vs], [], fs); me.validate(); me.materials.append(mat(m))
    if M: me.transform(M)
    if smooth: me.shade_smooth()
    o = bpy.data.objects.new(name, me); C.objects.link(o)
    if bevel: b = o.modifiers.new('Bevel', 'BEVEL'); b.width = bevel; b.segments = 2; b.limit_method = 'ANGLE'
    return o
AT = lambda x, y, z: Matrix.Translation((x, y, z))
def box(name, at, size, m, bevel=.02, M=None):   # at: its middle
    a, b, c = (s / 2 for s in size)
    vs = [(x, y, z) for x in (-a, a) for y in (-b, b) for z in (-c, c)]
    return mesh(name, vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], m, AT(*at) @ (M or Matrix()), bevel=bevel)
def beam(name, p, q, w, h, m, up=(0, -1, 0), bevel=.02):   # a timber from p to q; h is its thickness along `up`
    p, q = Vector(p), Vector(q); d = q - p; x = d.normalized(); y = Vector(up); y = (y - x * y.dot(x)).normalized(); z = x.cross(y)
    return box(name, (p + q) / 2, (d.length, h, w), m, bevel, Matrix((x, y, z)).transposed().to_4x4())
def rod(name, p, q, r, m, n=16, r2=None):
    p, q = Vector(p), Vector(q); r2 = r if r2 is None else r2; M = AT(*p) @ Vector((0, 0, 1)).rotation_difference(q - p).to_matrix().to_4x4(); L = (q - p).length
    vs = [(rr * math.cos(i * math.tau / n), rr * math.sin(i * math.tau / n), z) for z, rr in ((0, r), (L, r2)) for i in range(n)]
    o = mesh(name, vs, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n))[::-1], tuple(range(n, 2 * n))], m, M)
    for f in o.data.polygons: f.use_smooth = len(f.vertices) == 4
    return o
def blob(name, at, size, m, seed=0, rough=.10, n=14):   # a river stone
    vs, k = [], n // 2
    for j in range(k + 1):
        for i in range(n):
            a, b = i * math.tau / n, -math.pi / 2 + j * math.pi / k; d = Vector((math.cos(b) * math.cos(a), math.cos(b) * math.sin(a), math.sin(b)))
            d = Vector([math.copysign(abs(v) ** .72, v) for v in d]); d *= 1 + rough * noise.noise(d * 1.3 + Vector((seed, 0, 0))); vs.append([d[q] * size[q] / 2 for q in range(3)])
    return mesh(name, vs, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(k) for i in range(n)], m, AT(*at) @ Matrix.Rotation(seed * .3, 4, 'Z'), True)

# ---------------------------------------------------------------- log walls
def wall(axis, fixed, a0, a1, openings, even):
    P = (lambda u, z: (u, fixed, z)) if axis == 'x' else (lambda u, z: (fixed, u, z))
    rows = [(.14 + k * ROW + (0 if even else ROW / 2), R) for k in range(10)]; rows = [q for q in rows if q[0] <= H + .1]
    if not even: rows.insert(0, (.075, .095))
    for z, r in rows:
        S = [(a0 - .27, a1 + .27)]
        for c, w, z0, z1 in openings:
            if z0 - .05 <= z <= z1 + .05: S = [q for s, e in S for q in ((s, min(e, c - w / 2 - .03)), (max(s, c + w / 2 + .03), e)) if q[1] - q[0] > .05]
        for s, e in S:
            rod('Log', P(s, z), P(e, z), r, rnd.choice(('Log', 'Log2', 'Log3')))
            for on, u, g in ((s < a0, s, -1), (e > a1, e, 1)):
                if on: rod('LogEnd', P(u, z), P(u + g * .012, z), r * .88, 'LogEnd')
    cur = a0
    for c, w, z0, z1 in openings + [(a1, 0, 0, H)]:   # the clay between the logs
        for s, e, lo, hi in ((cur, c - w / 2, 0, H), (c - w / 2, c + w / 2, 0, z0), (c - w / 2, c + w / 2, z1, H)):
            if e - s > .02 and hi - lo > .02: box('Chink', P((s + e) / 2, (lo + hi) / 2), (e - s, .15, hi - lo) if axis == 'x' else (.15, e - s, hi - lo), 'Chink', 0)
        cur = c + w / 2
wall('x', -3.1, -4.2, 4.2, [WIN_FRONT, DOOR], True); wall('x', 3.1, -4.2, 4.2, [], True)
wall('y', -4.1, -3.0, 3.0, [WIN_LEFT], False); wall('y', 4.1, -3.0, 3.0, [WIN_RIGHT], False)
for g in (-1, 1):   # the gable ends in logs, shorter row by row
    for k in range(6):
        z = 3.08 + k * ROW - (.14 if k == 0 else .14); half = (4.353 - z - .13) / SLOPE
        if half > .2: rod('GableLog', (g * 4.1, -half, z), (g * 4.1, half, z), R, rnd.choice(('Log', 'Log2', 'Log3')))
for x in (-2.6, 0, 2.6): rod('Tie', (x, -3.05, 2.73), (x, 3.05, 2.73), .1, 'Log3')
box('Floor', (0, 0, -.03), (8.4, 6.4, .06), 'Floor', 0)

# ---------------------------------------------------------------- roof: one height for boards and snow
main_top = lambda y: 4.507 - SLOPE * abs(y)
porch_top = lambda y: 2.681 + math.tan(PORCH_A) * (y + 4.25)
gable_top = lambda x: GEAVE + (GHALF - abs(x - GX)) * GPITCH
def under(x, y):   # the boards' top, gable left out
    return max(main_top(y) if abs(y) <= 3.80 else -9, porch_top(y) if -5.38 <= y <= -3.1 else -9)
def base(x, y): return max(under(x, y), gable_top(x) if abs(x - GX) <= GHALF and y < 0 else -9)
RX = lambda a: Matrix.Rotation(a, 4, 'X')
ANG, SL = math.atan(SLOPE), math.hypot(3.75, 3.75 * SLOPE) + .12
for g in (-1, 1):
    for i in range(12): box('RoofPlank', (-4.125 + i * .75, g * 1.875, 4.43 - 1.875 * SLOPE), (.74, SL, .14), ('Roof', 'Roof2')[i % 2], .012, RX(-g * ANG))
for g in (-1, 1): box('RoofLining', (0, g * 1.56, 4.43 - 1.56 * SLOPE - .085), (8.98, 3.12 * math.hypot(1, SLOPE), .05), 'Dark', 0, RX(-g * ANG))   # brown boards over the room, no daylight between the green ones
for i in range(12):   # the porch roof; under the gable it stops behind the truss
    x = -4.125 + i * .75; y0 = -5.38 if x < GX - GHALF - .2 else -4.78; y1 = -3.12
    box('PorchPlank', (x, (y0 + y1) / 2, porch_top((y0 + y1) / 2) - .061), (.74, (y1 - y0) / math.cos(PORCH_A), .12), ('Roof', 'Roof2')[i % 2], .012, RX(PORCH_A))
def valley(x):   # where the gable's roof runs into the boards behind it
    y = GFRONT
    while y < 0 and under(x, y) < gable_top(x): y += .01
    return y
for g in (-1, 1):
    n = 24; vs = []
    for k in range(n + 1):
        x = GX + g * GHALF * k / n; z = gable_top(x); yb = max(valley(x), GFRONT + .05)
        vs += [(x, GFRONT, z), (x, yb, z), (x, yb, z - .11), (x, GFRONT, z - .11)]
    fs = [(4 * k + a, 4 * k + (a + 1) % 4, 4 * k + 4 + (a + 1) % 4, 4 * k + 4 + a) for k in range(n) for a in range(4)] + [(0, 1, 2, 3), (4 * n + 3, 4 * n + 2, 4 * n + 1, 4 * n)]
    mesh('GableRoof', vs, fs, 'Roof')
    beam('GableTrim', (GX - g * .03, GFRONT - .02, gable_top(GX) - .07), (GX + g * (GHALF + .02), GFRONT - .02, GEAVE - .08), .20, .06, 'Green2')
    for y in (-3.80, 3.80): beam('RoofTrim', (g * 4.54, 0, 4.42), (g * 4.54, y, 4.42 - 3.80 * SLOPE), .24, .07, 'Green2', (1, 0, 0))
    beam('PorchTrim', (g * 4.54, -3.5, porch_top(-3.5) - .06), (g * 4.54, -5.40 if g < 0 else -4.95, porch_top(-5.40 if g < 0 else -4.95) - .06), .18, .07, 'Green2', (1, 0, 0))
beam('Fascia', (-4.55, -5.40, porch_top(-5.38) - .05), (GX - GHALF + .05, -5.40, porch_top(-5.38) - .05), .18, .06, 'Green2')
beam('Fascia', (-4.55, 3.84, main_top(3.8) - .08), (4.55, 3.84, main_top(3.8) - .08), .2, .06, 'Green2')
for k in range(3):   # the mended place
    y = -3.45 + k * .24; box('Patch', (-1.75 + (-.05, .06, -.02)[k], y, main_top(y) + .025), (1.0 - .12 * (k == 1), .21, .045), 'Patch', .01, RX(ANG) @ Matrix.Rotation((.02, -.03, .015)[k], 4, 'Z'))

ss = lambda v, a, b: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (v - a) / (b - a))))
BARE = ((-1.65, -3.25, .95, .46), (-.95, -3.75, .60, .50), (0, 3.45, 1.0, .85))   # x, y, half sizes: the patch and the slide below it into the valley, the warm chimney
def depth(x, y):
    n = noise.noise(Vector((x * .55, y * .8, 3))) * .11 + noise.noise(Vector((x * 1.5, y * 1.9, 8))) * .035
    d = .20 - .022 * x + n + .10 * ss(-y, 3.0, 4.6) * ss(-x, .8, 2.4)   # the wind blows from the right; it slides down and banks over the left eave
    for bx, by, a, b in BARE:
        e = math.hypot((x - bx) / a, (y - by) / b) + .55 * noise.noise(Vector((x * 1.5, y * 1.5, 1))); d = min(d, d * ss(e, .92, 1.5) - .07 * (1 - ss(e, .80, 1.05)))
    front = GFRONT - .03 if abs(x - GX) < GHALF else -5.42
    edge = min(4.62 - abs(x), y - front, 3.88 - y)
    return d * max(0, min(1, edge / .13)) ** .5 if d > 0 else d
def snow():
    s = .065; X = [-4.62 + i * s for i in range(int(9.24 / s) + 2)]; Y = [-5.54 + j * s for j in range(int(9.42 / s) + 2)]; top, vs, fs = {}, [], []
    def roof(x, y):
        x = max(-4.5, min(4.5, x)); yy = max(y, -5.38 if abs(x - GX) > GHALF else GFRONT); yy = min(yy, 3.8); q = [(yy, w) for w in (0,)]
        a = sum(base(x + dx, min(3.8, max(yy + dy, -5.38 if abs(x - GX) > GHALF else GFRONT))) for dx in (-.13, 0, .13) for dy in (-.13, 0, .13)) / 9   # the valleys fill in
        return max(base(x, yy), a)
    for i, x in enumerate(X):
        for j, y in enumerate(Y):
            d = depth(x, y)
            if d > -.066 and min(4.62 - abs(x), 3.88 - y, y - (GFRONT - .03 if abs(x - GX) < GHALF else -5.42)) > 0: z = roof(x, y); top[i, j] = len(vs); vs += [(x, y, z + d), (x, y, base(max(-4.5, min(4.5, x)), min(3.8, max(y, -5.38 if abs(x - GX) > GHALF else GFRONT))) - .08)]
    cells = {(i, j) for (i, j) in top if all(q in top for q in ((i + 1, j), (i, j + 1), (i + 1, j + 1)))}
    for i, j in cells:
        a, b, c, d = top[i, j], top[i + 1, j], top[i + 1, j + 1], top[i, j + 1]; fs += [(a, b, c, d), (d + 1, c + 1, b + 1, a + 1)]
        for (p, q), nb in (((a, b), (i, j - 1)), ((b, c), (i + 1, j)), ((c, d), (i, j + 1)), ((d, a), (i - 1, j))):
            if nb not in cells: fs.append((q, p, p + 1, q + 1))
    mesh('Snow', vs, fs, 'Snow', smooth=True)
snow()
for x0, y, z, L in ((-4.35, -5.42, porch_top(-5.38) - .13, .30), (-4.22, -5.42, porch_top(-5.38) - .13, .17), (-3.1, -5.42, porch_top(-5.38) - .13, .14), (-2.98, -5.42, porch_top(-5.38) - .13, .22),
                    (-.42, GFRONT, GEAVE - .10, .30), (-.33, GFRONT, GEAVE - .06, .16), (4.42, GFRONT, GEAVE - .10, .26)): rod('Icicle', (x0, y, z), (x0, y, z - L), .028, 'Ice', 10, .002)

# ---------------------------------------------------------------- porch
for k in range(7): box('Deck', (0, -3.36 - k * .28, .047), (8.8, .27, .055), ('Deck', 'Deck2')[k % 2], .008)
box('SubDeck', (0, -4.2, -.01), (8.7, 1.9, .05), 'Dark', 0)
box('Skirt', (0, -5.17, -.10), (8.78, .07, .24), 'Deck2', .01)
for g in (-1, 1): box('Skirt', (g * 4.36, -4.2, -.10), (.07, 1.95, .24), 'Deck2', .01)
box('Step', (2.0, -5.40, -.02), (1.7, .36, .07), 'Deck', .015)
for i, x in enumerate(POSTS):
    box('Post', (x, POST_Y, 1.40), (.20, .20, 1.72), 'Timber', .025)
    box('FootCore', (x, POST_Y, .29), (.30, .30, .44), 'Mortar', .04)
    for r, (z, h, w) in enumerate(((.18, .24, .25), (.40, .21, .22))):   # two courses of wide stones
        for q in range(4): a = q * math.pi / 2 + (math.pi / 4 if r else 0); d = .125 if r == 0 else .105; blob('Foot', (x + d * 1.15 * math.cos(a), POST_Y + d * 1.15 * math.sin(a), z), (w, w, h), ('Stone', 'Stone2', 'Stone3')[(q + r + i) % 3], q + r * 4 + i * 9)
    blob('FootSnow', (x, POST_Y, .535), (.44, .44, .13), 'Snow', i, .12, 20)
Z0, Z1 = 2.24, 2.44
box('PlateLeft', ((-4.45 - .25) / 2, POST_Y, 2.34), (4.2, .18, .20), 'Timber', .025)
box('TieBeam', (GX, POST_Y, 2.34), (4.76, .22, .22), 'Timber', .025)
for x, g in ((-4.25, 1), (-.25, -1), (-.25, 1), (4.25, -1)): beam('Brace', (x + g * .05, POST_Y, 1.80), (x + g * .50, POST_Y, 2.27), .11, .11, 'Timber', bevel=.018)
for x in (-4.12, -.25, 4.12): box('CrossBeam', (x, -4.08, 2.35), (.13, 1.75, .14), 'Timber', .02)
under_g = lambda dx: GEAVE + (GHALF - abs(dx)) * GPITCH - .11
mesh('GableBack', [(GX - 2.35, -4.90, 2.40), (GX + 2.35, -4.90, 2.40), (GX + 2.35, -4.90, under_g(2.35)), (GX, -4.90, under_g(0)), (GX - 2.35, -4.90, under_g(2.35))], [(0, 1, 2, 3, 4)], 'Dark')
for g in (-1, 1):
    beam('Rafter', (GX, POST_Y, under_g(0) - .085), (GX + g * 2.38, POST_Y, under_g(2.38) - .085), .17, .18, 'Timber')
    beam('Strut', (GX + g * .75, POST_Y, 2.42), (GX + g * 1.18, POST_Y, under_g(1.18) - .12), .12, .12, 'Timber')
beam('King', (GX, POST_Y, 2.42), (GX, POST_Y, under_g(0)), .20, .20, 'Timber')

# ---------------------------------------------------------------- windows and door
def window(M, w, z0, z1, bars, name):   # M: the opening's middle on the wall, outside to -Y
    h = z1 - z0
    def b(x, y, z, sx, sy, sz, m='Green', bev=.015): box(name, (0, 0, 0), (sx, sy, sz), m, bev).data.transform(M @ AT(x, y, z))
    for z, over in ((z0 - .07, .34), (z1 + .08, .26)): b(0, -.02, z, w + over, .42, .19)   # deep enough to cover the cut row's clay
    for g in (-1, 1): b(g * (w / 2 + .03), -.02, (z0 + z1) / 2, .11, .38, h)
    for i in range(1, bars): b(-w / 2 + w * i / bars, -.05, (z0 + z1) / 2, .07, .12, h)
    b(0, -.05, z0 + h * .5, w, .07, .04)
    for g in (-1, 1):   # drapes tied back at the far ends, inside
        n = 24; vs = []
        for k in range(9):
            t = k / 8; z = z1 + .05 - t * (h + .12); ww = .34 * (1 - .55 * math.exp(-((t - .62) / .2) ** 2))
            for i in range(n + 1): u = i / n; vs.append((g * (w / 2 + .10 - u * ww), .27 + .025 * math.sin(u * 22), z))
        o = mesh(name + 'Drape', vs, [(k * (n + 1) + i, k * (n + 1) + i + 1, (k + 1) * (n + 1) + i + 1, (k + 1) * (n + 1) + i) for k in range(8) for i in range(n)], 'Red', M, True)
    rod(name + 'Rod', M @ Vector((-w / 2 - .2, .27, z1 + .09)), M @ Vector((w / 2 + .2, .27, z1 + .09)), .016, 'Iron', 8)
RZ = lambda a: Matrix.Rotation(a, 4, 'Z')
window(AT(WIN_FRONT[0], -3.1, 0), *WIN_FRONT[1:], 3, 'WinFront')
window(AT(-4.1, WIN_LEFT[0], 0) @ RZ(-math.pi / 2), *WIN_LEFT[1:], 2, 'WinLeft'); window(AT(4.1, WIN_RIGHT[0], 0) @ RZ(math.pi / 2), *WIN_RIGHT[1:], 2, 'WinRight')
for g in (-1, 1): box('DoorPost', (2 + g * .6175, -3.1, 1.09), (.145, .37, 2.20), 'Green', .03)
box('DoorHead', (2, -3.1, 2.23), (1.52, .41, .178), 'Green', .03)
for i in range(5): box('DoorBoard', (1.56 + i * .22, -3.1, 1.08), (.214, .07, 2.13), ('Green', 'Green2')[i % 2], .012)
D = Matrix.Rotation(math.pi / 4, 4, 'Y'); box('DoorPaneFrame', (2, -3.14, 1.62), (.32, .04, .32), 'Green', .012, D); box('DoorPane', (2, -3.155, 1.62), (.23, .03, .23), 'Glow', 0, D); mat('Glow', 1.6)
for M in (D, D @ Matrix.Rotation(math.pi / 2, 4, 'Y')): box('DoorPaneBar', (2, -3.175, 1.62), (.24, .015, .02), 'Green', 0, M)
box('Latch', (2.43, -3.15, 1.0), (.055, .03, .20), 'Brass', .01); rod('Handle', (2.43, -3.20, 1.03), (2.30, -3.20, 1.03), .014, 'Brass', 10); rod('HandleNeck', (2.43, -3.14, 1.03), (2.43, -3.205, 1.03), .012, 'Brass', 8)
for i, h in enumerate((.10, .16, .07, .13, .09)): box('Scuff', (1.56 + i * .22, -3.137, .04 + h / 2), (.13, .004, h), 'Patch', 0)
LX, LY = 1.12, -3.44   # the lantern, off its hook by the door
box('LampPlate', (LX, -3.255, 1.98), (.10, .03, .20), 'Iron', .01); rod('LampArm', (LX, -3.25, 2.02), (LX, LY, 2.02), .014, 'Iron', 8); rod('LampHook', (LX, LY, 2.02), (LX, LY, 1.94), .01, 'Iron', 8)
rod('LampHat', (LX, LY, 1.86), (LX, LY, 1.95), .115, 'Iron', 8, .03); rod('LampGlass', (LX, LY, 1.65), (LX, LY, 1.86), .062, 'Glow', 8, .08); rod('LampBase', (LX, LY, 1.62), (LX, LY, 1.65), .08, 'Iron', 8)
for q in range(4): a = q * math.pi / 2 + math.pi / 4; rod('LampBar', (LX + .068 * math.cos(a), LY + .068 * math.sin(a), 1.65), (LX + .088 * math.cos(a), LY + .088 * math.sin(a), 1.86), .009, 'Iron', 6)

# ---------------------------------------------------------------- chimney: taller than the game's (5.6 m), leaning a little
def chimney():
    top = 6.35; lean = lambda z: .045 * max(0, z - 2.5) ** 1.15; z, r = -.1, 0
    beam('ChimneyCore', (0, 3.45, -.1), (0, 3.45, 2.5), 1.14, .40, 'Mortar'); beam('ChimneyCore', (0, 3.45, 2.5), (lean(top), 3.45, top), 1.10, .40, 'Mortar')
    while z < top - .05:
        h = rnd.uniform(.24, .31); w = 1.24 if z > 2.6 else 1.30; cuts = 3 + r % 2; xs = [-w / 2 + w * k / cuts for k in range(cuts + 1)]; m = lambda: 'Stone3' if z > top - .55 else rnd.choice(('Stone', 'Stone2', 'Stone3'))
        for a, b in zip(xs, xs[1:]):
            for y in (3.27, 3.63): blob('ChimneyStone', ((a + b) / 2 + lean(z), y, z + h / 2), (b - a + .03, .32, h + .03), m(), rnd.uniform(0, 40), .12)
        z += h; r += 1
    x = lean(top); box('ChimneyCap', (x, 3.45, z + .06), (1.50, .80, .15), 'Soot', .04); box('ChimneyHole', (x, 3.45, z + .16), (.62, .30, .10), 'Soot', .02)
    for g in (-1, 1): blob('ChimneySnow', (x + g * .53, 3.45, z + .16), (.52, .86, .26), 'Snow', 3 + g, .15, 20)
chimney()

# ---------------------------------------------------------------- the yard, and what the porch and room hold now, to judge the space
def ground():
    s = .15; n = 200; vs, fs = [], []
    for i in range(n + 1):
        for j in range(n + 1):
            x, y = (i - n / 2) * s, (j - n / 2) * s - 3; out = max(abs(x) - 4.4, y - 3.3, -5.2 - y); path = ss(abs(x - 2), .9, 1.7) if y < -5 else 1
            vs.append((x, y, GROUND - .3 * (out < -.15) + path * ((.06 if y < -5.2 else .13) * math.exp(-(max(out, 0) - .25) ** 2 / .3) + .10 * noise.noise(Vector((x * .5, y * .5, 5))) * ss(out, 0, 1.5))))
    mesh('Ground', vs, [(i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1) for i in range(n) for j in range(n)], 'Snow', smooth=True)
ground()
def furniture():   # the game's own pieces, where inn_dress.gd stands them (its x, z, yaw)
    import logging; logging.disable(logging.INFO); f = os.path.join(MODELS, 'clay_furniture.glb')
    if not os.path.exists(f): print('no clay_furniture.glb'); return
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f); new = [o for o in bpy.data.objects if o not in before]
    def tree(o): return [o] + [q for c in o.children for q in tree(c)]
    #            the bench moves under the wide window; the woodpile moves from in front of it to the wall by the door
    WANT = {'Item_table': [(-2.75, 1.7, 0)], 'Item_chair': [(-2.75, .95, 0), (-2.75, 2.45, math.pi)], 'Item_bench': [(-2.05, 2.62, 0)], 'Item_armchair': [(1.45, -.85, -2.42)], 'Item_rocker': [(-1.8, -.7, 2.36)],
            'Item_shelf': [(-3.72, -2.15, 0)], 'Item_bed': [(3.35, .55, 0)], 'Item_coattree': [(1.12, 2.48, .3)]}
    bpy.context.view_layer.update()
    for name, places in WANT.items():
        root = next((o for o in new if o.name.split('.')[0] == name), None)
        if not root: print('missing', name); continue
        inv = root.matrix_world.inverted(); parts = [(q, inv @ q.matrix_world) for q in tree(root) if q.type == 'MESH']
        for x, z, yaw in places:
            for q, M in parts:
                d = bpy.data.objects.new('Prop_' + name, q.data); C.objects.link(d); d.matrix_world = AT(x, -z, 0) @ RZ(yaw) @ M
    for o in new: bpy.data.objects.remove(o)
furniture()
box('PorchBenchTop', (-2.05, -3.62, .50), (1.45, .36, .07), 'Timber', .02); box('Blanket', (-2.35, -3.64, .47), (.42, .41, .16), 'Red', .03)
for g in (-1, 1): box('PorchBenchLeg', (-2.05 + g * .55, -3.62, .27), (.11, .30, .40), 'Timber', .015)
# the woodpile: today's stands at the porch edge in front of the wide window; the same 25 logs in an open crib by the wall
for k in range(5):
    for i in range(7 - k): x = .02 + (i - (6 - k) / 2) * .185; rod('PileLog', (x, -3.78, .20 + k * .16), (x, -3.32, .20 + k * .16), .09, 'Log2', 12); rod('PileEnd', (x, -3.79, .20 + k * .16), (x, -3.78, .20 + k * .16), .078, 'LogEnd', 12)
for g in (-1, 1): box('CribPost', (.02 + g * .70, -3.55, .40), (.07, .40, .65), 'Timber', .012)
box('Corkboard', (-.52, -2.93, 1.58), (.62, .03, .46), 'Patch', .01)
def person(x, y, z=0):   # 1.72 m, for size
    rod('Person', (x, y, z), (x, y, z + .75), .15, 'Person', 14, .17); rod('Person', (x, y, z + .75), (x, y, z + 1.38), .20, 'Person', 14, .15); blob('Person', (x, y, z + 1.58), (.25, .25, .29), 'Person', 0, 0, 18)
person(3.35, -3.85, .075)

# ---------------------------------------------------------------- light and eyes
def light(name, kind, at, e, col, **kw):
    l = bpy.data.lights.new(name, kind); l.energy = e; l.color = col; o = bpy.data.objects.new(name, l); C.objects.link(o); o.location = at
    for k, v in kw.items(): setattr(l, k, v)
    return o
light('Sun', 'SUN', (0, 0, 9), 3.0, (1, .95, .88), angle=.25).rotation_euler = (math.radians(48), 0, math.radians(38))
for x, y in ((-2, -.6), (1.6, 0)): light('Room', 'POINT', (x, y, 2.2), 70, (1, .62, .28), shadow_soft_size=.3)
light('Lantern', 'POINT', (LX, LY - .02, 1.75), 9, (1, .6, .25), shadow_soft_size=.12)
W = bpy.context.scene.world or bpy.data.worlds.new('World'); bpy.context.scene.world = W; W.use_nodes = True
bg = next(n for n in W.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs['Color'].default_value = (.42, .55, .74, 1); bg.inputs['Strength'].default_value = 1.1
EYES = {'path': ((7.2, -11.6, 1.6), (.2, -3.0, 1.95), 30), 'front': ((2.0, -13.0, 1.6), (.1, -3, 2.1), 30), 'porch': ((3.7, -7.0, 1.6), (.2, -3.4, 1.55), 24), 'porch_along': ((3.9, -4.35, 1.68), (-3.4, -3.75, 1.35), 22),
        'door': ((2.0, -6.7, 1.6), (1.6, -3.1, 1.9), 22), 'inside': ((-1.5, .7, 1.62), (-2.0, -3.1, 1.45), 22), 'corner': ((-7.6, -8.2, 1.6), (-2.2, -3.2, 1.7), 28), 'back': ((-7.5, 9.5, 1.6), (0, 2.5, 2.6), 26)}
for n, (at, to, lens) in EYES.items():
    c = bpy.data.cameras.new('Eye_' + n); c.lens = lens; o = bpy.data.objects.new('Eye_' + n, c); C.objects.link(o); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler()
S = bpy.context.scene; S.camera = bpy.data.objects['Eye_path']; S.render.resolution_x, S.render.resolution_y = 1280, 800
print('cabin_rough: %d objects' % len(C.objects))
