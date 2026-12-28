"""
The mountain highway beyond the town (2.0, docs/superpowers/specs/2026-12-25-mountain-highway-design.md): a two-lane road along the south
range on godot/data/highway_line.json, seen and never driven. Retaining walls where the slope is close under it, stone arches over the
gullies, a tunnel mouth at each end, open all the way between them (Kevin, 2026-12-25). The stonework is the valley
train's (build_viaduct.py), laid along this line with this road's measures. Right of travel is uphill, left faces the town. The slope under
it is highway_ground.json (heights by metres along the line and metres to its right, out of road_vista.glb and maplewood_falls.glb).
Made twice: HighwayN* with raised stones, HighwayF* flat for far away. Modelled live through the Blender MCP; this script is that model:

  blender.exe -b --factory-startup --python build_highway.py -- <out_dir>
"""
import bpy, json, math, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import build_viaduct as V
REPO = os.path.join(HERE, '..', '..')

LINE = json.load(open(os.path.join(REPO, 'godot', 'data', 'highway_line.json')))
V.PTS[:] = [Vector((p[0], -p[2], p[1])) for p in LINE['pts']]; V.ACC[:] = [0.0]; V._fr.clear()
for a, b in zip(V.PTS, V.PTS[1:]): V.ACC.append(V.ACC[-1] + (b - a).length)
V.GR = json.load(open(os.path.join(HERE, 'highway_ground.json')))
V.PAL.update(Asphalt='6A6870', Rut='64626A', Yellow='D9A93F', White='D8D5CC', Rail='8A6446', RailDark='6E4D37'); V.NAMES[:] = list(V.PAL)

HALF = V.HALF = 5.0                       # half the deck: two lanes of 3.7 m, the cars being 1.6 times life size, and the snow at the edges
V.PIER = 2.1; V.CROWN = -1.9; V.STRING_X = HALF + 1.0; V.PLATE = HALF + .40; V.FX = 6.2; V.SINK = 6.5; V.ROCKS = 0
V.BR, V.BS, V.BW, V.TOP = 4.5, 2.6, 7.0, 9.4   # the bores
WEST, EAST = LINE['mouths']
SKIN_W, SKIN_E = 70.0, 684.0   # where the mountain's own skin comes into the bores: the dark ends just before it
LANE = 3.7
pt, ground, course, TRIM, STONES = V.pt, V.ground, V.course, V.TRIM, V.STONES
UP = Vector((0, 0, 1))


bulb_light = V.lit
def lit(p, n):   # the string lights' and the lanterns' light on the stone (the second UV map)
    t = bulb_light(p, n)
    for q in V.LAMPS:
        d = (q - p).length
        if d < 9: t += max(0, ((q - p).dot(n) / max(d, .01) + .15) / 1.15) * (1 - (d / 9) ** 2) ** 2 / (1 + (d / 2) ** 2)
    return min(1, t)
V.lit = lit

def ridge(M, s0, s1, x0, x1, y, h, step=1.3):
    """Snow along a ledge, kept inside the ledge's own snowy top: hung over its edges, as on the train's bridge, it cut through them in slivers."""
    n = max(1, round((s1 - s0) / (step if M.near else step * 2.4))); w = x1 - x0; R = []
    for i in range(n + 1): s = s0 + (s1 - s0) * i / n; k = h * M.rng.uniform(.65, 1.25) * (.45 if i in (0, n) else 1); R.append([pt((s, x0 + w * f, y + g)) for f, g in ((.06, .006), (.28, k * .8), (.7, k), (.94, .006))])
    for a, b in zip(R, R[1:]):
        for j in range(3): M.poly([a[j], b[j], b[j + 1], a[j + 1]], 'Snow', UP)
    for e, t in ((R[0], -1), (R[-1], 1)): M.poly(list(e), 'Snow', V.vec((t, 0, 0), s0 if t < 0 else s1))
V.Mesh.snow = ridge

def wave(s, k):   # snow's unevenness, 0-1: the same at the same place in every stretch, so its pieces meet
    return .5 + .22 * math.sin(s * .71 + k * 1.9) + .17 * math.sin(s * 1.63 + k * 4.1) + .11 * math.sin(s * 3.1 + k * 2.7)
def ends(s):   # 1 out in the open, going to 0 at a mouth's face: the snow thins out before the stone
    return max(0.0, min(1.0, min(abs(s - f) for f in (WEST, EAST)) / 2.6 - .15))
def sheet(M, s0, s1, sd, prof, step=1.1):
    """One unbroken sheet of snow along the road: prof(s) its section, (metres out from the middle, height)."""
    n = max(1, round((s1 - s0) / (step if M.near else step * 2.5))); R = [[pt((s, sd * x, y)) for x, y in prof(s)] for s in (s0 + (s1 - s0) * i / n for i in range(n + 1))]
    for a, b in zip(R, R[1:]):
        for j in range(len(a) - 1):
            for q in ((a[j], b[j], b[j + 1]), (a[j], b[j + 1], a[j + 1])): M.poly(list(q), 'Snow', UP)

def road(M, s0, s1, dark=False):
    """The carriageway: asphalt with paler ruts, a double yellow line, white edge lines, the ploughed snow along both sides."""
    n = max(1, round((s1 - s0) / (2.0 if M.near else 4.0)))
    band = [(-HALF + .15, -LANE, 'Snow'), (-LANE, -LANE + .35, 'Asphalt'), (-LANE + .35, -LANE + .5, 'White'), (-LANE + .5, -2.6, 'Asphalt'), (-2.6, -1.5, 'Rut'), (-1.5, -.24, 'Asphalt'), (-.24, -.09, 'Yellow'), (-.09, .09, 'Asphalt')]
    band += [(-b, -a, m) for a, b, m in reversed(band[:-1])]
    for i in range(n):
        a, b = s0 + (s1 - s0) * i / n, s0 + (s1 - s0) * (i + 1) / n
        for x0, x1, m in band: M.poly([pt((a, x0, 0)), pt((b, x0, 0)), pt((b, x1, 0)), pt((a, x1, 0))], ('D1' if m == 'Snow' else m) if dark else m, UP)
    if not dark:   # ploughed up against the kerb and over it, down its far edge
        for sd in (-1, 1):
            def bank(s, k=3 + sd):
                h = .05 + .95 * ends(s); w = lambda j: wave(s, k + j)
                return [(LANE - .02 + .12 * w(0), -.02), (LANE + .32, h * (.14 + .14 * w(1))), (LANE + .72, h * (.30 + .22 * w(2))), (HALF - .16, .16 + h * (.12 + .16 * w(3))), (HALF + .12, .17 + h * (.06 + .09 * w(4))), (HALF + .30, .16 + .02 * w(5)), (HALF + .35, .09), (HALF + .27, .04)]
            sheet(M, s0, s1, sd, bank)
V.track = road
V.drift = lambda *a: None   # no snow of its own at the feet: the mountain's is lit by another shader, and a drift lay on it as a blue patch

def rod(M, P, R, m, n, a0=0.0, a1=math.tau, shift=0.0):
    """A round timber along the world points P, R its thickness at each: rounded by its own normals. a0..a1: only that much of the way round
    (0 is up, or along the road for a post). A ring of no thickness closes an end."""
    full = a1 - a0 > 6.2; k = n if full else n + 1; rings = []
    for i, (p, r) in enumerate(zip(P, R)):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); u = (UP - t * t.z) if abs(t.z) < .9 else Vector((1, 0, 0)); u.normalize(); v = t.cross(u); row = []
        for j in range(k):
            a = a0 + (a1 - a0) * j / n; d = u * math.cos(a) + v * math.sin(a); slope = (R[min(i + 1, len(P) - 1)] - R[max(i - 1, 0)]) / max((P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).length, .01)
            M.N[len(M.V)] = (d - t * slope).normalized(); row.append(len(M.V)); M.V.append(p + d * r + UP * shift)
        rings.append(row)
    for A, B in zip(rings, rings[1:]):
        for j in range(n): M.F.append((A[j], A[(j + 1) % k], B[(j + 1) % k], B[j])); M.M.append(m)

def fence(M, s0, s1, sd):
    """The guardrail: peeled log posts, two log rails bolted to them on the road's side under iron straps, snow lying on all of it."""
    k = max(1, round((s1 - s0) / 3.4)); near = M.near; n = 8 if near else 5; x = sd * (HALF + .02); xr = x - sd * .29; U = M.rng.uniform
    at = [s0 + (s1 - s0) * i / k for i in range(k + 1)]
    for c in at[:-1] + ([s1] if s1 > EAST - .5 else []):
        f = pt((c, x, 0)); lean = Vector((U(-.02, .02), U(-.02, .02), 0)) if near else Vector((0, 0, 0)); up = lambda y: f + UP * y + lean * y; r = U(.16, .185)
        rod(M, [up(-.1), up(.7), up(1.36), up(1.44), up(1.44)] if near else [up(-.1), up(1.44)], [r * 1.06, r, r * .97, r * .8, 0] if near else [r, r], 'RailDark', n)
        h = U(.12, .2); rod(M, [up(y) for y in (1.34, 1.37, 1.42 + h * .45, 1.42 + h * .8, 1.42 + h)], [r * .99, r + .03, r + .02, r * .62, 0], 'Snow', n)
        if near:
            for y, q in ((1.08, .13), (.62, .115)):
                a, b = pt((c - .06, xr, y)), pt((c + .06, xr, y)); rod(M, [a, a, b, b], [q, q + .016, q + .016, q], 'Iron', n)
                for g in (-.085, .085):   # the bolts' heads, toward the road
                    e, o = pt((c, xr - sd * (q * .75), y + g)), pt((c, xr - sd * (q + .045), y + g * 1.05)); rod(M, [e, o, o], [.026, .024, 0], 'Steel', 6)
    for a, b in zip(at, at[1:]):
        for y, q in ((1.08, .13), (.62, .115)):
            j = 4 if near else 1; d = [U(-.018, .018) if near else 0 for _ in range(j + 1)]; ss = [a + .008 + (b - a - .016) * i / j for i in range(j + 1)]
            P = [pt((s, xr, y + e)) for s, e in zip(ss, d)]; R = [q * (U(.93, 1.05) if near else 1) for _ in ss]
            rod(M, [P[0]] + P + [P[-1]], [0] + R + [0], M.rng.choice(('Rail', 'Rail', 'RailDark')) if y > 1 else 'Rail', n)
            if near or y > 1:   # snow along it, thick and thin, blown off here and there
                i = 8 if near else 2; ss = [a + (b - a) * e / i for e in range(i + 1)]; T = [max(.004, (wave(s, y * 3 + sd) - .30) * .19) if near else .06 for s in ss]
                rod(M, [pt((s, xr, y + d[min(j, round(e / i * j))])) for e, s in enumerate(ss)], [q * .97 + t for t in T], 'Snow', 5 if near else 3, -1.0, 1.0)

def edge(M, s0, s1):
    """What shows from the town: the cornice on its corbels, the kerb with its snow, the log guardrail."""
    C = V.CORNICE; m = max(2, round((s1 - s0) / 1.7))
    for sd in (-1, 1):
        for i in range(m):
            a, b = s0 + (s1 - s0) * i / m, s0 + (s1 - s0) * (i + 1) / m
            M.box((a + .015, sd * (HALF - .1), C), (b - .015, sd * (HALF + .42), C + .34), M.rng.choice(TRIM), skip=('-x' if sd > 0 else '+x',))
            M.box((a + .015, sd * (HALF - .2), C + .34), (b - .015, sd * (HALF + .28), .14), M.rng.choice(STONES))
            if M.near:
                c = (a + b) / 2; M.box((c - .2, sd * HALF, C - .36), (c + .2, sd * (HALF + .33), C), M.rng.choice(TRIM), skip=('+y',))
        sheet(M, s0, s1, sd, lambda s: [(HALF + .26, C + .44 + .05 * wave(s, 9 + sd)), (HALF + .37, C + .40 + .05 * wave(s, 11 + sd)), (HALF + .47, C + .32), (HALF + .41, C + .29)])
        fence(M, s0, s1, sd)
        if M.near:
            for _ in range(int((s1 - s0) / 2.2)): M.ice((M.rng.uniform(s0, s1), sd * (HALF + .40), C), M.rng.uniform(.25, 1.0), .07)

def wall(M, s0, s1):
    """A retaining wall, down to the slope: battered courses between flat buttresses, weep holes with ice under them."""
    k = max(1, round((s1 - s0) / 5)); H = .95; bat = lambda y: (V.CORNICE - y) * .05
    for sd in (-1, 1):
        for j in range(k):
            a, b = s0 + (s1 - s0) * j / k, s0 + (s1 - s0) * (j + 1) / k; g = min(ground(a, sd * HALF), ground(b, sd * HALF), ground((a + b) / 2, sd * HALF), ground(a, sd * (HALF + 1)), ground(b, sd * (HALF + 1))) - 3
            y, i = V.CORNICE, 0
            while y > g:
                course(M, ((a, sd * (HALF + bat(y - H)), y - H), (b, sd * (HALF + bat(y - H)), y - H)), ((a, sd * (HALF + bat(y)), y), (b, sd * (HALF + bat(y)), y)), (0, sd, 0), i % 2, 1.6); y -= H; i += 1
            y, i = V.CORNICE - .5, 0; w = .75; foot = [ground(a + d, sd * (HALF + q)) for d in (-1.2, 0, 1.2) for q in (.5, 2)]
            short = max(foot) - min(foot) > 2.2; end = -5.2 if short else g   # on steep ground it stops on a corbel: carried down, its foot was a fang
            if short and max(foot) > end - 1.5: end = 99
            while y > end:   # the buttress between two panels
                o0, o1 = HALF + .35 + (V.CORNICE - y) * .10, HALF + .35 + (V.CORNICE - y + H) * .10
                course(M, ((a - w, sd * o1, y - H), (a + w, sd * o1, y - H)), ((a - w, sd * o0, y), (a + w, sd * o0, y)), (0, sd, 0), i % 2, 1.2, TRIM if i == 0 else STONES)
                for e in (-1, 1): course(M, ((a + e * w, sd * HALF, y - H), (a + e * w, sd * o1, y - H)), ((a + e * w, sd * HALF, y), (a + e * w, sd * o0, y)), (e, 0, 0), 0)
                y -= H; i += 1
            if short and end < 0:
                for j, q in enumerate((1.0, .66, .33)): lo, hi = sorted((sd * (HALF - .1), sd * (HALF + (o1 - HALF) * q + .06))); M.box((a - w * (1.1 - .1 * j), lo, y - .38 * (j + 1)), (a + w * (1.1 - .1 * j), hi, y - .38 * j), TRIM[j % len(TRIM)])
            if V.CORNICE - 1 > g and end < 90: lo, hi = sorted((sd * (HALF + .02), sd * (HALF + .42))); M.box((a - w, lo, V.CORNICE - .5), (a + w, hi, V.CORNICE - .32), 'T1', 'Snow')
            c = (a + b) / 2; y = V.CORNICE - 3.1
            if y > ground(c, sd * (HALF + .4)) + 1.2:
                o = HALF + bat(y); lo, hi = sorted((sd * (o - .1), sd * (o + .14))); M.box((c - .28, lo, y - .28), (c + .28, hi, y + .28), 'D1')
                for q in (-.14, .02, .16): M.ice((c + q, sd * (o + .16), y - .22), M.rng.uniform(.5, 1.6), .09)

def arch(M, k):
    """One arch of the run V is set to (use): its ring, its vault, icicles, the wall over it is the piers'."""
    a0 = V.FACE_N + k * V.P; mid = a0 + V.P / 2; n = 21; RI, RE, YC = V.RI, V.RE, V.YC; ring = lambda r, t: (mid - math.cos(t) * r, YC + math.sin(t) * r)
    for i in range(n):
        t0, t1 = i / n * math.pi, (i + 1) / n * math.pi; key = i == n // 2; r1 = RE + (.35 if key else 0); tm = (t0 + t1) / 2
        for sd in (-1, 1): M.stone([(ring(r, t)[0], sd * HALF, ring(r, t)[1]) for r, t in ((RI, t0), (RI, t1), (r1, t1), (r1, t0))], (0, sd, 0), 'T2' if key else M.rng.choice(TRIM), .28 if key else .18)
        e = [-HALF - .14, -1.8, 1.6, HALF + .14] if i % 2 else [-HALF - .14, .0, HALF + .14]
        for x0, x1 in zip(e, e[1:]): p, q = ring(RI, t0), ring(RI, t1); M.stone([(p[0], x0, p[1]), (q[0], x0, q[1]), (q[0], x1, q[1]), (p[0], x1, p[1])], (math.cos(tm), 0, -math.sin(tm)), M.rng.choice(('S1', 'S3', 'S0')), .04)
    for sd in (-1, 1):
        for _ in range(M.rng.randint(5, 9)): t = math.pi * M.rng.uniform(.22, .78); s, y = ring(RI, t); M.ice((s, sd * (HALF + M.rng.uniform(-.3, .08)), y + .03), M.rng.uniform(.5, 2.0), M.rng.uniform(.07, .13))

def use(s0, s1, bays):   # point build_viaduct's piers at one run of arches
    V.FACE_N, V.FACE_E, V.BAYS, V.P = s0, s1, bays, (s1 - s0) / bays; V.RI = V.P / 2 - V.PIER; V.RE = V.RI + 1.0; V.YC = V.CROWN - V.RI

SPANS = []   # (s0, s1, arched?) every bay of the road between the mouths
def plan():
    SPANS.clear()
    n = 39
    for i in range(n):
        s0, s1 = WEST + (EAST - WEST) * i / n, WEST + (EAST - WEST) * (i + 1) / n; q = [s0 + (s1 - s0) * j / 6 for j in range(7)]
        SPANS.append((s0, s1, sum(ground(s, -HALF) for s in q) / 7 < -9.5 and max(ground(s, x) for s in q[2:5] for x in (-4, 0, 4)) < -4.5))   # an arch needs air under it, right through
def runs():   # neighbours of one kind together
    out = []
    for s0, s1, k in SPANS:
        if out and out[-1][2] == k and abs(out[-1][1] - s0) < .01 and out[-1][3] == round(s1 - s0, 3): out[-1][1] = s1; out[-1][4] += 1
        else: out.append([s0, s1, k, round(s1 - s0, 3), 1])
    return out

swags = V.swags
def clear(k, sd):
    """The train bridge's swags, pulled tighter where the slope comes up under them, left out where it is at the wire."""
    for row in swags(k, sd):
        if sd < 0 and row[0][0] < 644.3 < row[-1][0]: continue   # a ridge too sharp for highway_ground.json stands up through the wire here
        for f in (1, .7, .45, .25):
            r = [(s, V.STRING_Y - (V.STRING_Y - y) * f, c) for s, y, c in row]
            if all(y - 1.2 > max(ground(s + d, sd * (V.STRING_X + x)) for d in (-1, 0, 1) for x in (-.5, .5, 1.5)) for s, y, _ in r): yield r; break
V.swags = clear
BULBS = []
def string(M, k):   # its lights kept apart from the lanterns, which light more of the stone (lit)
    n = len(V.LAMPS); V.string(M, k); BULBS.extend(V.LAMPS[n:]); del V.LAMPS[n:]
def bulbs():
    out = []
    for s0, s1, _, _, n in runs(): use(s0, s1, n); out += own_bulbs()
    return out
own_bulbs, V.bulbs = V.bulbs, bulbs

CHUNKS = [(WEST - 30, 180.0), (180.0, 270.0), (270.0, 360.0), (360.0, 450.0), (450.0, 540.0), (540.0, 720.0)]
def solid():
    """What the keeper bumps into, never seen: the walls, the arches as solid blocks, the deck, the kerbs, the mouths closed."""
    M = V.Mesh('HighwayCol', False, 0)
    for s0, s1, _ in SPANS:
        for j in range(3):
            a, b = s0 + (s1 - s0) * j / 3, s0 + (s1 - s0) * (j + 1) / 3; g = min(ground(s, x) for s in (a, b) for x in (-HALF, HALF)) - 2; M.box((a, -HALF - .3, min(g, -2)), (b, HALF + .3, 0), 'S0')
            for sd in (-1, 1): M.box((a, sd * (HALF - .42), 0), (b, sd * (HALF + .3), 1.3), 'S0')
    for a, b in ((WEST - 24, WEST), (EAST, EAST + 24)): g = min(ground(s, x) for s in (a, b) for x in (-7, 0, 7)) - 2; M.box((a, -V.BW, max(g, -45)), (b, V.BW, V.TOP + .5), 'S0')
    M.done()

def build():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for d in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras, bpy.data.images):
        for x in list(d): d.remove(x)
    c = 16; im = bpy.data.images.new('highway_palette', len(V.NAMES) * c, c); row = []
    for k in V.NAMES: row += ([int(V.PAL[k][i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1]) * c
    im.pixels[:] = row * c; im.pack(); m = bpy.data.materials.new('Viaduct'); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); t = nt.nodes.new('ShaderNodeTexImage'); t.image = im
    nt.links.new(t.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .85
    m = bpy.data.materials.new(V.LAMP); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = b.inputs['Emission Color'].default_value = (1, .55, .2, 1); b.inputs['Emission Strength'].default_value = 1.5
    m = bpy.data.materials.new(V.BULB_GLASS); m.use_nodes = True
    V.LAMPS.clear(); BULBS.clear(); V.LIT = None; plan(); R = runs(); print('runs', [(round(r[0]), round(r[1]), 'arch' if r[2] else 'wall') for r in R])
    for near in (True, False):
        for i, (lo, hi) in enumerate(CHUNKS):
            M = V.Mesh('Highway%s%d' % ('NF'[not near], i), near, 70 + i); inside = lambda s: lo <= s < hi
            for s0, s1, arched, _, n in R:
                use(s0, s1, n)
                for k in range(n):
                    a = s0 + (s1 - s0) * k / n; b = s0 + (s1 - s0) * (k + 1) / n
                    if not inside((a + b) / 2): continue
                    edge(M, a, b); road(M, a, b); string(M, k)
                    if arched:
                        arch(M, k); V.pier(M, k)
                        if k == n - 1: V.pier(M, n)
                    else: wall(M, a, b)
            for face, body, dark in ((WEST, WEST - 22, SKIN_W), (EAST, EAST + 22, SKIN_E)):
                if inside(face): V.portal(M, face, body, dark)
            M.done()
    me = bpy.data.meshes.new('LampAt'); me.from_pydata([q + Vector(d) for q in V.LAMPS + BULBS for d in ((.02, 0, 0), (-.01, .017, 0), (-.01, -.017, 0))], [], [(i, i + 1, i + 2) for i in range(0, len(V.LAMPS + BULBS) * 3, 3)])
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('LampAt', me))
    solid(); bpy.context.view_layer.update()
    print({o.name: sum(len(f.vertices) - 2 for f in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'})

def export(out):
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'mountain_highway.glb'), use_selection=True, export_yup=True, export_apply=True)


if __name__ == '__main__' and '--' in sys.argv: build(); export(sys.argv[sys.argv.index('--') + 1])
