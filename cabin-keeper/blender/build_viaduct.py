"""
The valley train's viaduct and its two tunnel mouths (2.0, docs/superpowers/specs/2026-12-24-valley-train-design.md): 42 round arches on
tapering stone piers along godot/data/valley_track.json, the line the train runs on, standing on the ground in viaduct_ground.json
(heights by metres along the line and metres to its right, taken out of the game). Every stone is its own, laid along the curve, so
nothing repeats and nothing kinks. Made twice: ViaductN* with raised stones, ViaductF* flat for far away. Faceted and coloured from one
palette texture, like the train. String lights along both faces; their light on the stone is baked into the second UV map (`lit`). Modelled live through the Blender MCP; this script is that model, run it there or alone:

  blender.exe -b --factory-startup --python build_viaduct.py -- <out_dir>
"""
import bpy, bisect, json, math, os, random, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from train_kit import swatch
REPO = os.path.join(HERE, '..', '..')

PAL = {
    'S0': 'A19EA3', 'S1': '918F96', 'S2': 'B0ACAC', 'S3': '85828A', 'S4': 'BCB6B1', 'Joint': '625F66', 'T0': 'CDC5BC', 'T1': 'C0B9B1', 'T2': 'D8D0C5',
    'D0': '3A373C', 'D1': '2F2C31', 'Black': '060507', 'Snow': 'E8E6F0', 'Ice': 'BCD6E6', 'Iron': '2E2A31', 'Steel': '8D878B', 'Wood': '5A3D2C', 'Gravel': '5E5A60',
}
NAMES = list(PAL)
LAMP, BULB_GLASS = 'ViaductLamp', 'ViaductBulb'   # the tunnel mouths' lanterns, the string lights' glass: materials of their own
STONES, TRIM, DARK = ('S0', 'S0', 'S1', 'S1', 'S2', 'S3', 'S4'), ('T0', 'T1', 'T2'), ('D0', 'D1')

TRACK = json.load(open(os.path.join(REPO, 'godot', 'data', 'valley_track.json'))); PTS = [Vector((p[0], -p[2], p[1])) for p in TRACK['pts']]
ACC = [0.0]
for _a, _b in zip(PTS, PTS[1:]): ACC.append(ACC[-1] + (_b - _a).length)
GR = json.load(open(os.path.join(HERE, 'viaduct_ground.json')))

FACE_N, FACE_E = 112.0, 793.0            # the portals' faces; the dark starts where the mountain's own skin comes into the bore (`mouths` in the track's file)
DARK_N, DARK_E = TRACK['mouths']
BAYS = 42; P = (FACE_E - FACE_N) / BAYS
HALF = 2.7                               # half the bridge's width
PIER = 1.5; RI = P / 2 - PIER; RE = RI + .85; CROWN = -2.0; YC = CROWN - RI     # pier's half thickness, the arches' radii, their springing (0: the rail's top)
CORNICE = -.85; BATTER = 1 / 28


def at(s):
    i = min(max(bisect.bisect(ACC, s), 1), len(PTS) - 1); return PTS[i - 1].lerp(PTS[i], (s - ACC[i - 1]) / (ACC[i] - ACC[i - 1]))
_fr = {}
def frame(s):
    k = round(s, 3)
    if k not in _fr:
        d = at(s + 2) - at(s - 2); d.z = 0; d.normalize(); _fr[k] = (at(s), d, Vector((d.y, -d.x, 0)))
    return _fr[k]
def pt(q):   # (m along, m to the right, m over the rail) -> the world
    o, d, r = frame(q[0]); return o + r * q[1] + Vector((0, 0, q[2]))
def vec(n, s): o, d, r = frame(s); return d * n[0] + r * n[1] + Vector((0, 0, n[2]))
def ground(s, x):   # over the rail (so below it, mostly)
    h = GR['h']; a = min(max((s - GR['s0']) / GR['ds'], 0), len(h) - 1.001); b = min(max((x - GR['x0']) / GR['dx'], 0), len(h[0]) - 1.001); i, j = int(a), int(b); a -= i; b -= j
    return (h[i][j] * (1 - a) + h[i + 1][j] * a) * (1 - b) + (h[i][j + 1] * (1 - a) + h[i + 1][j + 1] * a) * b - at(s).z


class Mesh:
    def __init__(s, name, near, seed): s.name, s.near, s.V, s.F, s.M, s.rng = name, near, [], [], [], random.Random(seed); s.N = {}   # N: a point's own normal, where not its face's
    def poly(s, pts, m, n=None):   # world points; n: which way it looks
        if n is not None:
            a = Vector((0, 0, 0))
            for p, q in zip(pts, pts[1:] + pts[:1]): a += p.cross(q)
            if a.dot(n) < 0: pts = pts[::-1]
        k = len(s.V); s.V += pts; s.F.append(tuple(range(k, k + len(pts)))); s.M.append(m)
    def stone(s, q, n, m, d=.07, g=.035):
        """One stone of a wall: q its four corners (track space), n which way it looks. Its edges slope back into the joints."""
        c = sum((Vector(a) for a in q), Vector((0, 0, 0))) / 4; w = vec(n, c.x); Q = [pt(a) for a in q]
        if not s.near: s.poly([p + w * d * .6 for p in Q], m, w); return
        d *= s.rng.uniform(.6, 1.45); mid = sum(Q, Vector((0, 0, 0))) / 4; T = []
        for p in Q: e = mid - p; T.append(p + e * min(.4, g * 1.9 / max(e.length, .01)) + w * d * s.rng.uniform(.8, 1.2))
        s.poly(T, m, w)
        for i in range(4): j = (i + 1) % 4; s.poly([Q[i], Q[j], T[j], T[i]], 'Joint' if m not in ('D0', 'D1') else 'Black', (Q[i] + Q[j]) / 2 - mid + w * .3)
    def box(s, a, b, m, top=None, skip=()):   # lo and hi in track space; bends only at its ends
        (s0, x0, y0), (s1, x1, y1) = [min(p, q) for p, q in zip(a, b)], [max(p, q) for p, q in zip(a, b)]
        c = {(i, j, k): pt((S, X, Y)) for i, S in enumerate((s0, s1)) for j, X in enumerate((x0, x1)) for k, Y in enumerate((y0, y1))}; sm = (s0 + s1) / 2
        for nm, n, q in (('-s', (-1, 0, 0), [(0, 0, 0), (0, 1, 0), (0, 1, 1), (0, 0, 1)]), ('+s', (1, 0, 0), [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)]), ('-x', (0, -1, 0), [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)]),
                         ('+x', (0, 1, 0), [(0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1)]), ('-y', (0, 0, -1), [(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)]), ('+y', (0, 0, 1), [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)])):
            if nm not in skip: s.poly([c[i] for i in q], top if top and nm == '+y' else m, vec(n, sm))
    def snow(s, s0, s1, x0, x1, y, h, step=1.3):
        """Snow lying along a ledge: a soft lumpy ridge with sloping sides, hanging a little over the edges."""
        n = max(1, round((s1 - s0) / (step if s.near else step * 2.4))); R = []
        for i in range(n + 1):
            S = s0 + (s1 - s0) * i / n; end = i in (0, n); k = h * s.rng.uniform(.65, 1.25) * (.45 if end else 1); w = (x1 - x0); o = s.rng.uniform(-.02, .05)
            R.append([pt((S, x0 - o, y - .03)), pt((S, x0 + w * .22, y + k * .8)), pt((S, x0 + w * .7, y + k)), pt((S, x1 + o, y - .03))])
        up = Vector((0, 0, 1))
        for a, b in zip(R, R[1:]):
            for j in range(3): s.poly([a[j], b[j], b[j + 1], a[j + 1]], 'Snow', up)
        for r, t in ((R[0], -1), (R[-1], 1)): s.poly(list(r), 'Snow', vec((t, 0, 0), s0 if t < 0 else s1))
    def ice(s, q, L, r=.07):   # an icicle hanging from q
        if not s.near: return
        o = pt(q); a = s.rng.uniform(0, 6); V = [o + Vector((math.cos(a + i * 2.094) * r, math.sin(a + i * 2.094) * r, .04)) for i in range(3)]; t = o - Vector((0, 0, L))
        for i in range(3): s.poly([V[i], V[(i + 1) % 3], t], 'Ice', V[i] + V[(i + 1) % 3] - 2 * o)
    def rock(s, q, r, up=.45):   # a boulder: the slope's own rock, snow on what looks up
        import bmesh
        t = bmesh.new(); bmesh.ops.create_icosphere(t, subdivisions=2 if s.near else 1, radius=1); o = pt(q); k = [r * s.rng.uniform(.8, 1.3) for _ in range(3)]; P_ = {}
        for v in t.verts:
            f = 1 + .28 * math.sin(v.co.x * 3.1 + o.x) * math.cos(v.co.y * 2.7 + o.y) + s.rng.uniform(-.16, .16); P_[v] = o + Vector((v.co.x * k[0], v.co.y * k[1], v.co.z * k[2] * .8)) * f
        for f in t.faces:
            q_ = [P_[v] for v in f.verts]; n = (q_[1] - q_[0]).cross(q_[2] - q_[0]).normalized()
            if n.dot(sum(q_, Vector((0, 0, 0))) / 3 - o) < 0: n = -n
            s.poly(q_, 'Snow' if n.z > up else s.rng.choice(('S1', 'S3', 'S3')), n)
        t.free()
    def done(s):
        me = bpy.data.meshes.new(s.name); o0 = s.V[len(s.V) // 2].copy(); o0.z = 0; me.from_pydata([v - o0 for v in s.V], [], s.F); uv = me.uv_layers.new(name='UVMap'); own = [m for m in (LAMP, BULB_GLASS) if m in s.M]
        for m in ['Viaduct'] + own: me.materials.append(bpy.data.materials[m])
        for f, m in zip(me.polygons, s.M):
            if m in own: f.material_index = 1 + own.index(m)
            else: swatch(me, f, uv, NAMES.index(m), len(NAMES))
        glow = me.uv_layers.new(name='Lamplight'); uv = me.uv_layers['UVMap']; uv.active = uv.active_render = True
        for f in me.polygons:
            for l, v in zip(f.loop_indices, f.vertices): glow.data[l].uv = (lit(s.V[v], s.N.get(v, f.normal)), 0)
        me.update()
        if s.N:
            for f in me.polygons: f.use_smooth = True
            me.normals_split_custom_set([s.N.get(v, f.normal) for f in me.polygons for v in f.vertices])
        o = bpy.data.objects.new(s.name, me); o.location = o0; bpy.context.scene.collection.objects.link(o); return o


def cuts(rng, n, odd):   # where a course's stones end, as fractions: running bond, never quite regular
    return [0.0] + sorted(min(.97, max(.03, (i + (.5 if odd else 0) + rng.uniform(-.14, .14)) / n)) for i in range(0 if odd else 1, n)) + [1.0]
def course(M, lo, hi, n, odd, size=1.3, pal=STONES, d=.07):
    """A course of stones: lo = (its two bottom corners), hi = (its two top corners)."""
    a0, a1, b0, b1 = map(Vector, (*lo, *hi)); L = ((a1 - a0).length + (b1 - b0).length) / 2
    if L < .12: return
    c = cuts(M.rng, max(1, round(L / size)), odd)
    for u, v in zip(c, c[1:]):
        q = [a0.lerp(a1, u), a0.lerp(a1, v), b0.lerp(b1, v), b0.lerp(b1, u)]; m = sum(q, Vector((0, 0, 0))) / 4
        M.stone(q, n, M.rng.choice(pal(m) if callable(pal) else pal), d)

def spandrel_half(y):   # from an arch's middle to its ring's back, at height y
    t = RE * RE - (y - YC) ** 2; return math.sqrt(t) if t > 0 else 0.0

FX = 3.0   # how far out from the middle a pier feels for the ground; build_highway.py, wider, sets its own
SINK, ROCKS = 0.0, 12   # how much deeper its stones go in, where the slope is steeper; boulders along each side of a portal

def pier(M, k):
    c = FACE_N + k * P; ends = k in (0, BAYS); heavy = k % 6 == 0 and not ends
    # ---- the wall between the arches, up to the cornice
    rows = 10; ys = [YC + (CORNICE - YC) * i / rows for i in range(rows + 1)]
    for sd in (-1, 1):
        for i, (a, b) in enumerate(zip(ys, ys[1:])):
            f = lambda y: P / 2 - spandrel_half(y); L0, L1, R0, R1 = -f(a), -f(b), f(a), f(b)
            if k == 0: L0 = L1 = 0
            if k == BAYS: R0 = R1 = 0
            course(M, ((c + L0, sd * HALF, a), (c + R0, sd * HALF, a)), ((c + L1, sd * HALF, b), (c + R1, sd * HALF, b)), (0, sd, 0), i % 2)
    # ---- the pier itself, wider toward its foot, into the ground
    foot = min(ground(c + a, b) for a in (-2.4, 0, 2.4) for b in (-FX - .6, 0, FX + .6)) - 2.0 - SINK; H = YC - .42 - foot
    if H > 0:
        w = lambda y: (YC - y) * BATTER; n = max(1, round(H / .92)); yy = [YC - .42 - H * i / n for i in range(n + 1)]
        for i, (t, b) in enumerate(zip(yy, yy[1:])):
            g = max(ground(c, x) for x in (-FX, 0, FX)) + .2
            if t < min(ground(c + a, x) for a in (-2, 2) for x in (-FX, FX)) - 1.2 - SINK: break
            wt, wb = w(t), w(b)
            for sd in (-1, 1): course(M, ((c - PIER - wb, sd * (HALF + wb), b), (c + PIER + wb, sd * (HALF + wb), b)), ((c - PIER - wt, sd * (HALF + wt), t), (c + PIER + wt, sd * (HALF + wt), t)), (0, sd, 0), i % 2)
            for sd in (-1, 1):
                if (k == 0 and sd < 0) or (k == BAYS and sd > 0): continue
                course(M, ((c + sd * (PIER + wb), -HALF - wb, b), (c + sd * (PIER + wb), HALF + wb, b)), ((c + sd * (PIER + wt), -HALF - wt, t), (c + sd * (PIER + wt), HALF + wt, t)), (sd, 0, 0), i % 2)
        # the impost: a band the arches stand on, snow on its ledge
        M.box((c - PIER - .20, -HALF - .20, YC - .42), (c + PIER + .20, HALF + .20, YC), M.rng.choice(TRIM), 'Snow')
        for x in (-HALF - .22, HALF + .02): M.snow(c - PIER - .2, c + PIER + .2, x, x + .2, YC, .12)
        if M.near:
            for sd in (-1, 1):
                for _ in range(4): M.ice((c + M.rng.uniform(-1.5, 1.5), sd * (HALF + .17), YC - .42), M.rng.uniform(.25, .8), .05)
        drift(M, c, PIER + w(ground(c, 0)), HALF + w(ground(c, 0)))
    if heavy: buttress(M, c, foot, k)

def drift(M, c, a, b):   # snow blown up round a foot
    n = 32 if M.near else 10; R = []; v0, f0 = len(M.V), len(M.F)
    for i in range(n):
        t = i / n * math.tau; cs, sn = math.cos(t), math.sin(t); k = (cs ** 4 + sn ** 4) ** -.25; r = []
        for f, h in ((.88, .55), (1.3, .26), (1.75, .06), (2.3, -.35)):
            f *= M.rng.uniform(.96, 1.06); s_, x_ = c + cs * k * a * f, sn * k * b * (f * .75 + .25); r.append(pt((s_, x_, ground(s_, x_) + h * M.rng.uniform(.7, 1.3))))
        R.append(r)
    for p, q in zip(R, R[1:] + R[:1]):
        for j in (0, 1, 2): M.poly([p[j], q[j], q[j + 1], p[j + 1]], 'Snow', Vector((0, 0, 1)))
    if M.near:   # soft: each point looks the way its faces do on average
        key = lambda v: tuple(round(x, 3) for x in M.V[v]); sums = {}
        for f in M.F[f0:]:
            a, b, c_, d = (M.V[v] for v in f); m = (c_ - a).cross(d - b)
            for v in f: sums[key(v)] = sums.get(key(v), Vector((0, 0, 0))) + m
        for v in range(v0, len(M.V)): M.N[v] = sums[key(v)].normalized()

def buttress(M, c, foot, k):
    """Every sixth pier: a buttress up each side to a refuge beside the track."""
    for sd in (-1, 1):
        w = lambda y: .75 + (CORNICE - y) * BATTER * .9; o = lambda y: HALF + .55 + (CORNICE - y) * BATTER * 1.35
        n = round((CORNICE - .55 - foot) / .92); yy = [CORNICE - .55 - (CORNICE - .55 - foot) * i / n for i in range(n + 1)]
        for i, (t, b) in enumerate(zip(yy, yy[1:])):
            if t < ground(c, sd * (FX + 1)) - 1.2 - SINK: break
            course(M, ((c - w(b), sd * o(b), b), (c + w(b), sd * o(b), b)), ((c - w(t), sd * o(t), t), (c + w(t), sd * o(t), t)), (0, sd, 0), i % 2)
            for e in (-1, 1): course(M, ((c + e * w(b), sd * HALF, b), (c + e * w(b), sd * o(b), b)), ((c + e * w(t), sd * HALF, t), (c + e * w(t), sd * o(t), t)), (e, 0, 0), 0)
        for j, (y0, y1, out, wide) in enumerate(((CORNICE - .55, CORNICE - .25, .75, .95), (CORNICE - .25, CORNICE + .05, 1.0, 1.2), (CORNICE + .05, CORNICE + .45, 1.3, 1.5))): M.box((c - wide, sd * HALF, y0), (c + wide, sd * (HALF + out), y1), TRIM[j], 'Snow' if j == 2 else None)
        y = CORNICE + .45; e = HALF + 1.3
        for a, b in (((c - 1.5, sd * (e - .28), y), (c + 1.5, sd * e, .15)), ((c - 1.5, sd * HALF, y), (c - 1.22, sd * (e - .28), .15)), ((c + 1.22, sd * HALF, y), (c + 1.5, sd * (e - .28), .15))): M.box(a, b, M.rng.choice(TRIM), 'Snow')
        x0, x1 = sorted((sd * (e - .30), sd * (e + .02))); M.snow(c - 1.5, c + 1.5, x0, x1, .15, .16, .7)

LAMPS = []   # where a light shows from afar (valley_train.gd)
REACH = 5.0    # m a bulb's light carries
STRING_X, STRING_Y, BULB = HALF + .50, CORNICE + .12, .17
PLATE = HALF + .34    # the inner face of the wire's iron plates
def swags(k, sd):
    """Side sd's two swags over bay k, pier to keystone to pier, no two alike: each its points along the wire and its bulbs' cords, [(way along, height, cord or None)]."""
    rng = random.Random(k * 2 + (sd > 0)); a = FACE_N + k * P; e = lambda n: .55 if n in (0, BAYS) else 1.62 if n % 6 == 0 else 0   # clear of the tunnel mouths and the refuges
    for s0, s1 in ((a + e(k), a + P / 2), (a + P / 2, a + P - e(k + 1))):
        n = 3 * round((s1 - s0) / 1.2); sag = rng.uniform(1.15, 1.75) * (s1 - s0) / (P / 2); lean = rng.uniform(-.12, .12); row = []
        for i in range(n + 1):
            t = i / n; u = t + lean * t * (1 - t); row.append((s0 + (s1 - s0) * t, STRING_Y - sag * 4 * u * (1 - u), rng.uniform(.05, .20) if i % 3 == 0 and 0 < i < n else None))
        yield row
def string(M, k):
    """String lights: round glass bulbs on cords from a wire, hung in swags off both faces of the bridge, under the deck so they never cover the train."""
    if not M.near: return   # from afar the game draws each bulb as a point of light (LAMPS)
    z = Vector((0, 0, 1))
    def turned(c, rows, m, n, ball=None):   # rings (height, radius) down from c; ball: its middle, for a ball's normals
        R = [[c + Vector((math.cos((i + .5) / n * math.tau) * r, math.sin((i + .5) / n * math.tau) * r, h)) for i in range(n)] for h, r in rows]; mid = (sum(R[0] + R[-1], Vector((0, 0, 0)))) / (2 * n)
        F = [[a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]] for a, b in zip(R, R[1:]) for i in range(n)]
        for f in F + [R[-1]]:
            k0 = len(M.V); M.poly(f, m, -z if f is R[-1] else sum(f, Vector((0, 0, 0))) / 4 - (ball or mid))
            if ball:
                for v in range(k0, len(M.V)): M.N[v] = (M.V[v] - ball).normalized()
    def wire(a, b, r):
        d = (b - a).normalized(); u = d.cross(z if abs(d.z) < .9 else Vector((1, 0, 0))).normalized(); v = u.cross(d); ring = [(u * math.cos(t) + v * math.sin(t)) * r for t in (0, 1.571, 3.142, 4.712)]
        for i in range(4): p, q = ring[i], ring[(i + 1) % 4]; M.poly([a + p, a + q, b + q, b + p], 'Iron', p + q)
    for sd in (-1, 1):
        for row in swags(k, sd):
            Q = [pt((s_, sd * STRING_X, y)) for s_, y, _ in row]
            for a, b in zip(Q, Q[1:]): wire(a, b, .022)
            for s_, y, _ in (row[0], row[-1]):   # an iron eye on a plate at each end
                M.box((s_ - .07, sd * PLATE, y - .09), (s_ + .07, sd * (PLATE + .05), y + .09), 'Iron'); M.box((s_ - .025, sd * (PLATE + .04), y - .025), (s_ + .025, sd * (STRING_X + .05), y + .025), 'Iron')
            for q, (_, _, cord) in zip(Q, row):
                if cord is None: continue
                c = q - z * cord; wire(q, c, .014); turned(c, ((.0, .025), (-.02, .06), (-.10, .075), (-.13, .112), (-.17, .112)), 'Iron', 8)
                o = c - z * (.14 + BULB * 1.3); turned(o, [(h * BULB, r * BULB) for h, r in ((1.35, .46), (1.0, .62), (.55, .88), (.05, 1.0), (-.42, .9), (-.78, .62), (-.97, .22))], BULB_GLASS, 12, o); LAMPS.append(o)

LIT = None
def bulbs():   # where they hang
    return [pt((s_, sd * STRING_X, y - .4)) for k in range(BAYS) for sd in (-1, 1) for row in swags(k, sd) for s_, y, cord in row if cord]
def lit(p, n):
    """How much of the bulbs' light falls on a point of the stone that looks along n, 0-1: baked into the second UV map, the game turns it up at night."""
    global LIT
    if LIT is None:
        from mathutils.kdtree import KDTree
        L = bulbs(); LIT = KDTree(len(L))
        for i, q in enumerate(L): LIT.insert(q, i)
        LIT.balance()
    t = 0
    for q, _, d in LIT.find_range(p, REACH): t += max(0, ((q - p).dot(n) / max(d, .01) + .12) / 1.12) * (1 - (d / REACH) ** 2) ** 2 / (1 + (d / .8) ** 2)
    return min(1, t * .55)

def bay(M, k):
    a0 = FACE_N + k * P; mid = a0 + P / 2; n = 23
    ring = lambda r, t: (mid - math.cos(t) * r, YC + math.sin(t) * r)
    for i in range(n):
        t0, t1 = i / n * math.pi, (i + 1) / n * math.pi; key = i == n // 2; r1 = RE + (.28 if key else 0); tm = (t0 + t1) / 2
        for sd in (-1, 1):
            q = [(ring(r, t)[0], sd * HALF, ring(r, t)[1]) for r, t in ((RI, t0), (RI, t1), (r1, t1), (r1, t0))]; M.stone(q, (0, sd, 0), 'T2' if key else M.rng.choice(TRIM), .20 if key else .13)
        e = [-HALF - .1, -1.0, .9, HALF + .1] if i % 2 else [-HALF - .1, .0, HALF + .1]                                                      # the vault's underside
        for x0, x1 in zip(e, e[1:]):
            p, q = ring(RI, t0), ring(RI, t1); M.stone([(p[0], x0, p[1]), (q[0], x0, q[1]), (q[0], x1, q[1]), (p[0], x1, p[1])], (math.cos(tm), 0, -math.sin(tm)), M.rng.choice(('S1', 'S3', 'S0')), .03)
    for sd in (-1, 1):
        for _ in range(M.rng.randint(5, 9)):
            t = math.pi * M.rng.uniform(.22, .78); s_, y = ring(RI, t); M.ice((s_, sd * (HALF + M.rng.uniform(-.25, .06)), y + .03), M.rng.uniform(.3, 1.5) * (1.2 if .4 < t / math.pi < .6 else .8), M.rng.uniform(.05, .10))
        # ---- cornice on its little corbels, the kerb, the railing
        m = 10
        for i in range(m):
            s0, s1 = a0 + P * i / m, a0 + P * (i + 1) / m; M.box((s0 + .012, sd * (HALF - .1), CORNICE), (s1 - .012, sd * (HALF + .36), CORNICE + .30), M.rng.choice(TRIM), skip=('-x' if sd > 0 else '+x',))
            M.box((s0 + .012, sd * (HALF - .15), CORNICE + .30), (s1 - .012, sd * (HALF + .24), .10), M.rng.choice(STONES))
            if M.near:
                for f in (.25, .75): c = s0 + (s1 - s0) * f; M.box((c - .13, sd * HALF, CORNICE - .26), (c + .13, sd * (HALF + .27), CORNICE), M.rng.choice(TRIM), skip=('+y',))
        lo, hi = sorted((sd * (HALF - .17), sd * (HALF + .27))); M.snow(a0, a0 + P, lo, hi, .10, .17)
        lo, hi = sorted((sd * (HALF + .23), sd * (HALF + .40))); M.snow(a0, a0 + P, lo, hi, CORNICE + .30, .10)
        x = sd * (HALF + .05)
        for i in range(8): c = a0 + P * (i + .5) / 8; M.box((c - .035, x - .035, .1), (c + .035, x + .035, 1.12), 'Iron')
        for y in (.62, 1.10):
            for i in range(4): M.box((a0 + P * i / 4, x - .025, y - .025), (a0 + P * (i + 1) / 4, x + .025, y + .03), 'Iron', 'Snow' if y > 1 else None, skip=('-s', '+s'))
    track(M, a0, a0 + P)

def track(M, s0, s1, dark=False):
    n = max(1, round((s1 - s0) / 2.05)); up = Vector((0, 0, 1)); xs = [-HALF + .1, -1.75, -1.28, 1.28, 1.75, HALF - .1]
    prof = lambda: [.02, -.10 + M.rng.uniform(-.05, .05), -.17, -.17, -.10 + M.rng.uniform(-.05, .05), .02]; R = [(s0 + (s1 - s0) * i / n, prof()) for i in range(n + 1)]
    R[0] = (s0, [.02, -.10, -.17, -.17, -.10, .02]); R[-1] = (s1, R[0][1])
    for (a, pa), (b, pb) in zip(R, R[1:]):
        for j in range(5): M.poly([pt((a, xs[j], pa[j])), pt((b, xs[j], pb[j])), pt((b, xs[j + 1], pb[j + 1])), pt((a, xs[j + 1], pa[j + 1]))], 'D1' if dark else 'Gravel' if j == 2 else 'Snow', up)
        for x in (-.745, .745): M.box((a, x - .05, -.14), (b, x + .05, 0), 'Iron', 'Steel', skip=('-s', '+s', '-y'))
    if M.near:
        m = round((s1 - s0) / .68)
        for i in range(m): c = s0 + (s1 - s0) * (i + .5) / m; j = M.rng.uniform(-.05, .05); M.box((c - .12, -1.2 + j, -.2), (c + .12, 1.2 + j, -.115), 'Wood', skip=('-y',))

BR, BS, BW, TOP = 2.35, 2.55, 5.2, 8.0    # the bore's radius and springing; the portal's half width and its height over the rail
def portal(M, face, body, dark):
    """A tunnel mouth: a block of masonry standing out of the mountain from its face back to `body`, the bore dark inside it."""
    t = 1 if body < face else -1; n_ = (t, 0, 0); re = BR + .8; ring = lambda r, a: (math.cos(a) * r, BS + math.sin(a) * r); hy = lambda y: BR if y < BS else 0   # t: which way it looks along the line
    w_ = BW / 5.2   # its half width against the train's
    def back(y):   # the ring's back, from the bore's middle
        return re if y <= BS else math.sqrt(max(0, re * re - (y - BS) ** 2))
    floor = min(ground(face, x * w_) for x in (-6, -3, 0, 3, 6)) - 2.0 - SINK; ys = [-.45 + (TOP + .45) * i / 11 for i in range(12)]; n = max(1, round((-.45 - floor) / .95)); low = [-.45 - (-.45 - floor) * i / n for i in range(n + 1)]
    soot = lambda q: STONES if abs(q.y) > 2.6 or q.z < BS + 1.8 else ('S3',) if abs(q.y) < 1.5 else ('S3', 'S1')      # smoke has blackened the stones over the arch
    for i, (a, b) in enumerate(zip(ys, ys[1:])):
        for sd in (-1, 1):
            course(M, ((face, sd * back(a), a), (face, sd * BW, a)), ((face, sd * back(b), b), (face, sd * BW, b)), n_, i % 2, pal=soot)
    for i, (b, a) in enumerate(zip(low, low[1:])):
        if b < min(ground(face, x * w_) for x in (-5, 0, 5)) - 1.3 - SINK: break
        course(M, ((face, -BW, a), (face, BW, a)), ((face, -BW, b), (face, BW, b)), n_, i % 2)
    m = 17
    for i in range(m):
        a0, a1 = i / m * math.pi, (i + 1) / m * math.pi; key = i == m // 2; r1 = re + (.35 if key else 0)
        M.stone([(face, *ring(r, a)) for r, a in ((BR, a0), (BR, a1), (r1, a1), (r1, a0))], n_, 'T2' if key else M.rng.choice(TRIM), .30 if key else .18)
    for sd in (-1, 1):   # the jambs
        for i in range(3): y0, y1 = -.45 + (BS + .45) * i / 3, -.45 + (BS + .45) * (i + 1) / 3; M.stone([(face, sd * BR, y0), (face, sd * re, y0), (face, sd * re, y1), (face, sd * BR, y1)], n_, M.rng.choice(TRIM), .18)
    # ---- the bore, darker the deeper, and black where it ends
    deep = abs(dark - face); k = 4
    for j in range(k):
        s0, s1 = face - t * (deep * j / k - (.18 if j == 0 else 0)), face - t * deep * (j + 1) / k; pal = (('S3', 'S1'), ('D0', 'S3'), ('D0', 'D1'), ('D1', 'Black'))[j]
        for sd in (-1, 1):
            for i in range(3): y0, y1 = -.45 + (BS + .45) * i / 3, -.45 + (BS + .45) * (i + 1) / 3; M.stone([(s0, sd * BR, y0), (s1, sd * BR, y0), (s1, sd * BR, y1), (s0, sd * BR, y1)], (0, -sd, 0), M.rng.choice(pal), .04)
        for i in range(m): a0, a1 = i / m * math.pi, (i + 1) / m * math.pi; am = (a0 + a1) / 2; p, q = ring(BR, a0), ring(BR, a1); M.stone([(s0, *p), (s1, *p), (s1, *q), (s0, *q)], (0, -math.cos(am), -math.sin(am)), M.rng.choice(pal), .04)
    M.poly([pt((dark, x, y)) for x, y in [(-BR - .1, -.5), (BR + .1, -.5)] + [ring(BR + .1, i / 12 * math.pi) for i in range(13)]], 'Black', vec(n_, dark)); track(M, min(face, dark), max(face, dark), True)
    # ---- its sides back into the mountain, the top, the crest
    L = abs(face - body); parts = max(1, round(L / 5))
    for sd in (-1, 1):
        for j in range(parts):
            s0, s1 = face - t * L * j / parts, face - t * L * (j + 1) / parts; lo = min(ground(s0, sd * 6 * w_), ground(s1, sd * 6 * w_)) - 1.5 - SINK
            y, i = TOP, 0
            while y > lo: course(M, ((s0, sd * BW, y - .9), (s1, sd * BW, y - .9)), ((s0, sd * BW, y), (s1, sd * BW, y)), (0, sd, 0), i % 2); y -= .9; i += 1
    a, b = sorted((face + t * .35, body)); M.box((a, -BW - .30, TOP), (b, BW + .30, TOP + .40), 'T1', 'Snow')
    st = 8
    for i in range(st): x0, x1 = -BW - .38 + (2 * BW + .76) * i / st, -BW - .38 + (2 * BW + .76) * (i + 1) / st; hi = TOP + .40 + (.95 if i in (3, 4) else .60); q = sorted((face + t * .45, face - t * .35)); M.box((q[0], x0 + .015, TOP + .40), (q[1], x1 - .015, hi), M.rng.choice(TRIM), 'Snow'); cap(M, q[0] - .03, q[1] + .03, x0, x1, hi, .24)
    nx, ns = 7, max(3, round(L / 2)); G = [[pt((a + (b - a) * i / ns, -BW - .3 + (2 * BW + .6) * j / nx, TOP + .38 + (.0 if j in (0, nx) or i in (0, ns) else M.rng.uniform(.35, .75)))) for j in range(nx + 1)] for i in range(ns + 1)]
    for i in range(ns):
        for j in range(nx): M.poly([G[i][j], G[i + 1][j], G[i + 1][j + 1]], 'Snow', Vector((0, 0, 1))); M.poly([G[i][j], G[i + 1][j + 1], G[i][j + 1]], 'Snow', Vector((0, 0, 1)))
    # ---- two square piers at the face's corners, a lantern on each side of the mouth
    for sd in (-1, 1):
        x0, x1 = sd * (BW - .55), sd * (BW + .5); y, i = TOP + .1, 0; lo = min(ground(face + t, sd * 5 * w_), ground(face, sd * 6 * w_)) - 1.5 - SINK; f = lambda y: .45 + (TOP - y) * .02
        while y > lo:
            b = y - .9; course(M, ((face + t * f(b), x0, b), (face + t * f(b), x1, b)), ((face + t * f(y), x0, y), (face + t * f(y), x1, y)), n_, i % 2, .8)
            for x, w in ((x0, -sd), (x1, sd)): course(M, ((face - t * .1, x, b), (face + t * f(b), x, b)), ((face - t * .1, x, y), (face + t * f(y), x, y)), (0, w, 0), 0)
            y = b; i += 1
        q = sorted((face - t * .3, face + t * .75)); lo_, hi_ = sorted((x0 - sd * .15, x1 + sd * .15)); M.box((q[0], lo_, TOP + .1), (q[1], hi_, TOP + 1.15), 'T0', 'Snow'); cap(M, q[0], q[1], lo_, hi_, TOP + 1.15, .4)
        c = face + t * .55; x = sd * (BR + 1.45); M.box((c - .55, x - .03, 3.55), (c, x + .03, 3.61), 'Iron') if t > 0 else M.box((c, x - .03, 3.55), (c + .55, x + .03, 3.61), 'Iron')
        if M.near: LAMPS.append(pt((c, x, 3.25)))
        M.box((c - .13, x - .13, 3.05), (c + .13, x + .13, 3.45), LAMP); M.box((c - .19, x - .19, 3.45), (c + .19, x + .19, 3.53), 'Iron'); M.box((c - .16, x - .16, 2.99), (c + .16, x + .16, 3.05), 'Iron')
    for i in range(11): am = math.pi * M.rng.uniform(.15, .85); x, y = ring(BR, am); M.ice((face + t * M.rng.uniform(.0, .15), x, y), M.rng.uniform(.2, .6), .06)
    for i in range(12): M.ice((face + t * .42, M.rng.uniform(-4.4, 4.4), TOP), M.rng.uniform(.3, 1.1), .07)
    # ---- the slope's own rock, broken where the masonry goes in: sunk in the slope, against the wall
    for sd in (-1, 1):
        for i in range(ROCKS):
            s_ = face - t * (L * i / ROCKS + M.rng.uniform(-.8, .8)); x = sd * (BW + M.rng.uniform(.3, 1.5)); g = ground(s_, x)
            if g < TOP + 2:
                r = M.rng.uniform(1.1, 2.4); n = Vector((ground(s_ - 1, x) - ground(s_ + 1, x), ground(s_, x - 1) - ground(s_, x + 1), 2)).normalized()
                if n.z > .6: M.rock(Vector((s_, x, g)) - n * r * .5, r)   # only at the foot: on the steep they hung like balls

def cap(M, s0, s1, x0, x1, y, h):   # snow on one block
    c = [pt((s, x, y - .02)) for s, x in ((s0, x0), (s1, x0), (s1, x1), (s0, x1))]; e = .16; t = [pt((s, x, y + h * M.rng.uniform(.75, 1.2))) for s, x in ((s0 + e, x0 + e), (s1 - e, x0 + e), (s1 - e, x1 - e), (s0 + e, x1 - e))]; up = Vector((0, 0, 1)); M.poly(t, 'Snow', up); mid = sum(c, Vector((0, 0, 0))) / 4
    for i in range(4): j = (i + 1) % 4; M.poly([c[i], c[j], t[j], t[i]], 'Snow', (c[i] + c[j]) / 2 - mid + up * .3)


def solid():
    """What the keeper bumps into, never seen: the deck, the kerbs, the piers, the portals as plain boxes."""
    M = Mesh('ViaductCol', False, 0); n = 84
    for i in range(n):
        s0, s1 = FACE_N + (FACE_E - FACE_N) * i / n, FACE_N + (FACE_E - FACE_N) * (i + 1) / n; M.box((s0, -HALF - .3, CORNICE - 1), (s1, HALF + .3, -.17), 'S0')
        for sd in (-1, 1): M.box((s0, sd * (HALF - .1), -.17), (s1, sd * (HALF + .3), 1.12), 'S0')
    for k in range(1, BAYS): c = FACE_N + k * P; g = min(ground(c + a, b) for a in (-2, 2) for b in (-3, 3)) - 2; w = (YC - g) * BATTER * .6; e = 1.3 if k % 6 == 0 else w; M.box((c - PIER - w, -HALF - e, g), (c + PIER + w, HALF + e, CORNICE), 'S0')
    for face, body in ((FACE_N, 88), (FACE_E, 814)):
        g = min(ground(face, x) for x in (-5, 0, 5)) - 2
        M.box((body, -BW, g), (face, BW, -.17), 'S0'); M.box((body, -BW, BS + BR), (face, BW, TOP + .5), 'S0')
        for sd in (-1, 1): M.box((body, sd * BR, -.17), (face, sd * BW, BS + BR), 'S0')
    M.done()

CHUNK = 6
def build():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for d in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras, bpy.data.images):
        for x in list(d): d.remove(x)
    c = 16; im = bpy.data.images.new('viaduct_palette', len(NAMES) * c, c); row = []
    for k in NAMES: row += ([int(PAL[k][i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1]) * c
    im.pixels[:] = row * c; im.pack(); m = bpy.data.materials.new('Viaduct'); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); t = nt.nodes.new('ShaderNodeTexImage'); t.image = im
    nt.links.new(t.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .85
    m = bpy.data.materials.new(LAMP); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = b.inputs['Emission Color'].default_value = (1, .55, .2, 1); b.inputs['Emission Strength'].default_value = 1.5
    m = bpy.data.materials.new(BULB_GLASS); m.use_nodes = True
    LAMPS.clear()
    for near in (True, False):
        for i in range(BAYS // CHUNK):
            M = Mesh('Viaduct%s%d' % ('NF'[not near], i), near, 40 + i); first, last = i == 0, i == BAYS // CHUNK - 1
            for k in range(i * CHUNK, (i + 1) * CHUNK): bay(M, k); pier(M, k)
            if first: portal(M, FACE_N, 88, DARK_N)
            if last: pier(M, BAYS); portal(M, FACE_E, 814, DARK_E)
            for k in range(i * CHUNK, (i + 1) * CHUNK): string(M, k)
            M.done()
    me = bpy.data.meshes.new('LampAt'); me.from_pydata([q + Vector(d) for q in LAMPS for d in ((.02, 0, 0), (-.01, .017, 0), (-.01, -.017, 0))], [], [(i, i + 1, i + 2) for i in range(0, len(LAMPS) * 3, 3)])   # a speck of a triangle at each light, for the game to read
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('LampAt', me))
    solid(); bpy.context.view_layer.update()
    print({o.name: sum(len(f.vertices) - 2 for f in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'})

def export(out):
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'valley_viaduct.glb'), use_selection=True, export_yup=True, export_apply=True)


if __name__ == '__main__' and '--' in sys.argv: build(); export(sys.argv[sys.argv.index('--') + 1])
