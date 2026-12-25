"""
The mountain highway's traffic (2.0, docs/superpowers/specs/2026-12-25-mountain-highway-design.md): seven small vehicles in rounded old shapes,
seen from the town and through the binoculars. Sedan, wagon with skis, pickup with a tree, camper van, coach, log truck,
snow plow, some in more than one paint. One mesh each, one shared palette; the second UV map is 1 on windows that are lit after dark. Written in real metres (x forward,
y left, z up, the origin on the road in the middle), made SCALE times as big, as the road is. Where their lights are and how long they are goes in
godot/data/highway_cars.json (highway_traffic.gd). Modelled live through the Blender MCP:

  blender.exe -b --factory-startup --python build_highway_cars.py -- <out_dir>
"""
import bpy, json, math, os, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from train_kit import swatch

SCALE = 1.6
PAL = dict(Tyre='2E2C33', Under='26252B', Hub='D9D4C8', Chrome='C3C6CC', Glass='4A5A6C', Lit='7E6C52', Head='FFF3D2', Tail='B8362C', Snow='EEF2F8', Cream='EFE4CC', Black='35333A',
           Blue='7FA3B8', Sage='9DB08A', Red='B9594A', Teal='6FA8A0', Mustard='D9A94A', Green='5F7F62', Orange='DE8A3C', Wood='A9764A', WoodDark='7C5233', Bark='6B4C39', Cut='DDB983', Ring='BD9560',
           Pine='3F6350', PineLit='547A60', Rope='D8C49A', Steel='8C929C', SteelDark='5F656F', Amber='FFB23A', SkiA='C9533F', SkiB='3F7F9C', Sand='B79C77', Rose='C99A92', Grey='9AA3AD', Rust='B5744F')
NAMES = list(PAL)


class Car:
    def __init__(s, name): s.name, s.V, s.F, s.M, s.front, s.rear = name, [], [], [], [], []
    def add(s, pts, faces, out=None):
        """faces: (indices, colour). out: a point inside the part, which every face looks away from."""
        k = len(s.V); P = [Vector(p) for p in pts]; s.V += P
        for f, m in faces:
            f = list(f)
            if out is not None:
                n = Vector((0, 0, 0)); c = sum((P[i] for i in f), Vector((0, 0, 0))) / len(f)
                for i, j in zip(f, f[1:] + f[:1]): n += P[i].cross(P[j])
                if n.dot(c - Vector(out)) < 0: f = f[::-1]
            s.F.append([i + k for i in f]); s.M.append(m)
    def box(s, c, d, m, top=None, taper=1.0, lean=0.0, turn=0.0):
        """taper: the top's size against the bottom's; lean: the top moved forward; turn: about the vertical, degrees."""
        P = []; t = math.radians(turn)
        for z in (-1, 1):
            for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                k = taper if z > 0 else 1; X, Y = x * d[0] / 2 * k + (lean if z > 0 else 0), y * d[1] / 2 * k
                P.append((c[0] + X * math.cos(t) - Y * math.sin(t), c[1] + X * math.sin(t) + Y * math.cos(t), c[2] + z * d[2] / 2))
        s.add(P, [((0, 1, 2, 3), m), ((4, 5, 6, 7), top or m)] + [((i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4), m) for i in range(4)], c)
    def tube(s, rows, n, axis, mats, turn=0.0):
        """Rings (middle, radius) one after the other round `axis`; mats: a colour a band, then the two ends' (None: open)."""
        a = Vector(axis).normalized(); u = (Vector((0, 0, 1)) if abs(a.z) < .9 else Vector((1, 0, 0))).cross(a).normalized(); v = a.cross(u); P = []
        for c, r in rows: P += [Vector(c) + (u * math.cos(turn + i * math.tau / n) + v * math.sin(turn + i * math.tau / n)) * r for i in range(n)]
        mid = sum((Vector(c) for c, _ in rows), Vector((0, 0, 0))) / len(rows); F = []
        for b in range(len(rows) - 1): F += [((b * n + i, b * n + (i + 1) % n, (b + 1) * n + (i + 1) % n, (b + 1) * n + i), mats[b]) for i in range(n)]
        if mats[-2]: F.append((tuple(range(n)), mats[-2]))
        if mats[-1]: F.append((tuple(range((len(rows) - 1) * n, len(rows) * n)), mats[-1]))
        s.add(P, F, mid)
    def wheel(s, x, y, r=.33, w=.2, hub='Hub', n=12):
        o = 1 if y > 0 else -1; Y = lambda k: (x, y + o * k, r)
        s.tube([(Y(-w / 2), r), (Y(w / 2), r), (Y(w / 2), r * .62)], n, (0, o, 0), ['Tyre', 'Tyre', 'Tyre', 'Tyre'])
        s.tube([(Y(w / 2 - .01), r * .62), (Y(w / 2 + .035), r * .34)], n, (0, o, 0), [hub, None, hub])

    def body(s, st, wheels, paint, r=.42, wz=.33, square=False, low=None, sill=.30):
        """The shell up to the belt. st: (x, height, half width) from the nose back; the wheel arches are cut into it. low: a second colour under the shoulder."""
        st = [(round(p[0], 3), p[1], p[2]) for p in st]; s.st = st
        def at(x):
            for a, b in zip(st, st[1:]):
                if a[0] >= x >= b[0]: t = (a[0] - x) / max(a[0] - b[0], 1e-6); return [a[i] + (b[i] - a[i]) * t for i in (1, 2)]
        xs = {round(p[0], 3) for p in st}
        for w in wheels:
            arch = {round(w + r * k, 3) for k in (-1, -.8, -.4, 0, .4, .8, 1)}; xs = {x for x in xs if not (w - r < x < w + r) or x in (st[0][0], st[-1][0])} | arch
        xs = sorted(xs, reverse=True); P = []; F = []
        for x in xs:
            h, w = at(x); zb = sill + (.08 if x in (xs[0], xs[-1]) else 0)
            for c in wheels:
                if abs(x - c) < r: zb = max(zb, wz + math.sqrt(r * r - (x - c) ** 2))
            half = [(0, h), (.7 * w, h), (w - .015, h - .015), (w, max(h - .16, zb + .05)), (w, max((h + zb) / 2 - .06, zb + .03)), (w * .97, zb)] if square else \
                   [(0, h), (.58 * w, h - .015), (.86 * w, h - .08), (w * .985, max(h - .2, zb + .1)), (w, max(h - .36, zb + .05)), (w * .96, zb)]
            P += [(x, -y, z) for y, z in half[::-1]] + [(x, y, z) for y, z in half[1:]]
        n = 11; col = lambda j: low if low and j in (0, 1, 8, 9) else paint
        for i in range(len(xs) - 1):
            a, b = i * n, (i + 1) * n
            F += [((a + j, a + j + 1, b + j + 1, b + j), col(j)) for j in range(n - 1)] + [((a + n - 1, a, b, b + n - 1), 'Under')]
        z = len(P) - n; caps = [((0, 1, 2, 8, 9, 10), low), (tuple(range(2, 9)), paint)] if low else [(tuple(range(n)), paint)]
        F += [(f, m) for f, m in caps] + [(tuple(i + z for i in f), m) for f, m in caps]; e = len(caps)
        k = len(s.F); s.add(P, F)
        for i in range(k, len(s.F)):   # each face away from the middle line at its own x
            f = s.F[i]; c = sum((s.V[v] for v in f), Vector((0, 0, 0))) / len(f); m = Vector((0, 0, 0))
            for a, b in zip(f, f[1:] + f[:1]): m += s.V[a].cross(s.V[b])
            flat = i >= len(s.F) - 2 * e; want = Vector((1 if i < len(s.F) - e else -1, 0, 0)) if flat else Vector((0, 0, -1)) if s.M[i] == 'Under' else Vector((0, c.y, c.z - .45))
            if m.dot(want) < 0: s.F[i] = f[::-1]

        for c in wheels: s.box((c, 0, (sill + wz + r) / 2), (2 * r + .1, 1.0, wz + r - sill - .04), 'Under')   # or the sky shows through under the arches

    def cabin(s, rings, splits, roof, pillar=None, glass='Glass', solid=(), rear=True, snow=.0, front=True):
        """Glass house and roof. rings, from the belt up: (z, front x, rear x, half width, corner); the glass is between the 2nd and 3rd. splits:
        window posts along the side, fractions from the front; solid: which side panes are panelled."""
        pillar = pillar or roof; P = []; cuts = [t for q in splits for t in (q - .022, q + .022)]
        def ring(z, f, b, w, c):
            q = [(f - c * .02, 0), (f - c * .05, w - c), (f - c * .32, w - c * .3), (f - c, w)] + [(f - c + (b - f + 2 * c) * t, w) for t in cuts] + [(b + c, w), (b + c * .32, w - c * .3), (b + c * .05, w - c), (b, 0)]
            return [(x, y, z) for x, y in q] + [(x, -y, z) for x, y in q[-2:0:-1]]
        R = [ring(*r) for r in rings]; n = len(R[0]); h = n // 2; F = []
        for r in R: P += r
        for k in range(len(R) - 1):
            for i in range(n):
                j = min(i, n - 1 - i); m = pillar if k < 2 else roof   # j: this pane's place, the same on both sides
                if k == 1:
                    if j == 0: m = glass if front else pillar
                    elif j == h - 1: m = glass if rear else pillar
                    elif 3 <= j <= h - 4 and (j - 3) % 2 == 0 and (j - 3) // 2 not in solid: m = glass
                F.append(((k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i), m))
        F.append((tuple(range(len(P) - n, len(P))), roof)); z, f, b, w, c = rings[-1]; s.add(P, F, ((f + b) / 2, 0, (rings[0][0] + z) / 2))
        if snow: s.snow((f + b) / 2, 0, z, (f - b) + .22, 2 * w + .2, snow)
    def snow(s, x, y, z, l, w, h, flat=False):
        """A soft cushion of snow, laid down on whatever is under it (flat: on a level top at z)."""
        T = None if flat else BVHTree.FromPolygons(s.V, s.F); P = []; sq = lambda v: math.copysign(abs(v) ** .5, v)
        def on(px, py):
            hit = T.ray_cast(Vector((px, py, z + .35)), Vector((0, 0, -1)), 1.0)[0] if T else None
            return hit.z if hit else z
        for k, g in ((1, -.012), (.95, h * .6), (.72, h), (.36, h * 1.1)):
            for i in range(14): a = i * math.tau / 14; px, py = x + sq(math.cos(a)) * l / 2 * k * (1 - .06 * (i % 3 == 1)), y + sq(math.sin(a)) * w / 2 * k * (1 - .07 * (i % 4 == 2)); P.append((px, py, on(px, py) + g))
        P.append((x, y, on(x, y) + h * 1.1)); s.add(P, [((k * 14 + i, k * 14 + (i + 1) % 14, k * 14 + 14 + (i + 1) % 14, k * 14 + 14 + i), 'Snow') for k in range(3) for i in range(14)] + [((42 + i, 42 + (i + 1) % 14, 56), 'Snow') for i in range(14)], (x, y, z - .4))
    def lamps(s, x, y, z, r=.1, ring='Chrome'):
        for sd in (-1, 1):
            s.tube([((x - .07, sd * y, z), r * 1.22), ((x + .02, sd * y, z), r * 1.18), ((x + .02, sd * y, z), r)], 8, (1, 0, 0), [ring, ring, None, None], .39)
            s.tube([((x + .015, sd * y, z), r), ((x + .05, sd * y, z), r * .55)], 8, (1, 0, 0), ['Head', None, 'Head'], .39); s.front.append((x + .06, sd * y, z))
    def tails(s, x, y, z, d=(.05, .1, .16)):
        for sd in (-1, 1): s.box((x, sd * y, z), d, 'Tail'); s.rear.append((x - d[0] / 2 - .01, sd * y, z))
    def bumper(s, x, w, z, m='Chrome', h=.11):   # its ends swept back round the corners
        o = 1 if x > 0 else -1; [s.box((x - o * .16, sd * w * .5, z), (.24, .07, h * .6), 'Black') for sd in (-1, 1)]; q = [(x - o * .2, -w), (x, -w * .8), (x, w * .8), (x - o * .2, w)]; P = []
        for t in (0, -.06):
            for zz in (z - h / 2, z + h / 2): P += [(a + o * t, b * (1 + t * .5), zz) for a, b in q]
        F = [((i, i + 1, i + 5, i + 4), m) for i in range(3)] + [((i + 4, i + 5, i + 13, i + 12), m) for i in range(3)] + [((i, i + 1, i + 9, i + 8), m) for i in range(3)]; s.add(P, F, (x - o * .25, 0, z))
    def grille(s, x, w, z0, z1, bars=4, m='Chrome', back='Black'):
        s.box((x, 0, (z0 + z1) / 2), (.05, 2 * w, z1 - z0), m); s.box((x + .012, 0, (z0 + z1) / 2), (.05, 2 * w - .07, z1 - z0 - .06), back)
        for i in range(bars): s.box((x + .025, 0, z0 + (z1 - z0) * (i + 1) / (bars + 1)), (.05, 2 * w - .07, (z1 - z0) * .32 / bars), m)
    def rail(s, x0, x1, y, z, m='Chrome', h=.035, d=.035):   # straight, both sides
        for sd in (-1, 1): s.box(((x0 + x1) / 2, sd * y, z), (abs(x1 - x0), d, h), m)
    def strip(s, x0, x1, z, m='Chrome', h=.035, k=1.0, d=.014):
        """Trim along the body's side, bending in with it. k: the body's width at this height against its widest."""
        X = [x0] + [p[0] for p in s.st if x1 < p[0] < x0] + [x1]
        def w(x):
            for a, b in zip(s.st, s.st[1:]):
                if a[0] >= x >= b[0]: return a[2] + (b[2] - a[2]) * (a[0] - x) / max(a[0] - b[0], 1e-6)
        for sd in (-1, 1):
            P = [(x, sd * (w(x) * k + o), zz) for x in X for o, zz in ((-.02, z - h / 2), (d, z - h / 2), (d, z + h / 2), (-.02, z + h / 2))]; n = len(X)
            for i in range(n - 1): c = sum((Vector(q) for q in P[i * 4:i * 4 + 8]), Vector((0, 0, 0))) / 8; s.add(P[i * 4:i * 4 + 8], [((e, (e + 1) % 4, (e + 1) % 4 + 4, e + 4), m) for e in range(3)] + ([((0, 1, 2, 3), m)] if i == 0 else []) + ([((4, 5, 6, 7), m)] if i == n - 2 else []), c)

    def done(s, at=(0, 0, 0)):
        me = bpy.data.meshes.new(s.name); me.from_pydata([v * SCALE for v in s.V], [], s.F); uv = me.uv_layers.new(name='UVMap'); me.materials.append(bpy.data.materials['HighwayCars'])
        for f, m in zip(me.polygons, s.M): swatch(me, f, uv, NAMES.index(m), len(NAMES))
        glow = me.uv_layers.new(name='Lamplight'); me.uv_layers['UVMap'].active = me.uv_layers['UVMap'].active_render = True
        for f, m in zip(me.polygons, s.M):
            for l in f.loop_indices: glow.data[l].uv = (float(m in ('Lit', 'Head', 'Tail', 'Amber')), 0)
        me.validate(); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(38)); me.update()
        o = bpy.data.objects.new(s.name, me); o.location = at; bpy.context.scene.collection.objects.link(o); return o


def sedan():
    c = Car('Sedan'); W = (1.32, -1.28)
    c.body([(2.2, .66, .60), (2.12, .78, .74), (1.85, .88, .82), (1.3, .93, .86), (.7, .96, .84), (-.6, .97, .84), (-1.3, .94, .86), (-1.85, .86, .82), (-2.12, .76, .72), (-2.2, .64, .60)], W, 'Blue')
    c.cabin([(.90, .98, -1.22, .74, .22), (1.0, .88, -1.12, .72, .22), (1.33, .48, -.80, .62, .20), (1.41, .38, -.70, .57, .20), (1.46, .18, -.50, .40, .16)], (.47,), 'Cream', 'Cream', snow=.07)
    for x in W: [c.wheel(x, sd * .74) for sd in (-1, 1)]
    c.grille(2.17, .36, .46, .70, 3); c.lamps(2.12, .56, .68, .105); c.bumper(2.34, .84, .42); c.bumper(-2.34, .84, .42); c.tails(-2.17, .54, .60, (.07, .13, .12)); c.strip(1.95, -1.95, .70, k=.995); c.snow(1.42, 0, .925, .75, 1.05, .05); c.snow(-1.72, 0, .87, .55, 1.0, .05); return c

def wagon():
    c = Car('Wagon'); W = (1.30, -1.25)
    c.body([(2.15, .68, .62), (2.06, .80, .76), (1.8, .90, .82), (1.3, .95, .86), (.75, .98, .84), (-1.9, .99, .84), (-2.12, .96, .80), (-2.18, .90, .76)], W, 'Sage')
    c.cabin([(.92, 1.02, -2.10, .76, .16), (1.02, .92, -2.07, .745, .16), (1.38, .56, -1.95, .67, .14), (1.47, .48, -1.90, .62, .14), (1.51, .3, -1.75, .48, .12)], (.34, .66), 'Cream', 'WoodDark')
    for x in W: [c.wheel(x, sd * .74) for sd in (-1, 1)]
    for sd in (-1, 1):   # the timber sides
        c.box((.25, sd * .835, .66), (1.05, .035, .34), 'Wood')
        for z in (.49, .83): c.box((.25, sd * .845, z), (1.13, .045, .05), 'WoodDark')
        for x in (-.29, .25, .79): c.box((x, sd * .845, .66), (.05, .045, .34), 'WoodDark')
    c.box((-2.185, 0, .72), (.04, 1.1, .28), 'Wood')
    for x in (.12, -1.5): c.box((x, 0, 1.56), (.05, 1.16, .04), 'Chrome'); [c.box((x, sd * .55, 1.51), (.05, .05, .10), 'Chrome') for sd in (-1, 1)]
    for y, m in ((-.40, 'SkiA'), (-.27, 'SkiA'), (.24, 'SkiB'), (.37, 'SkiB')):
        c.box((-.65, y, 1.595), (2.3, .09, .03), m); P = [(.5, y - .045, 1.58), (.5, y + .045, 1.58), (.5, y + .045, 1.61), (.5, y - .045, 1.61), (.78, y - .02, 1.70), (.78, y + .02, 1.70), (.77, y + .02, 1.725), (.77, y - .02, 1.725)]
        c.add(P, [((0, 1, 5, 4), m), ((3, 2, 6, 7), m), ((1, 2, 6, 5), m), ((0, 3, 7, 4), m), ((4, 5, 6, 7), m)], (.6, y, 1.62)); c.box((-.7, y, 1.63), (.26, .08, .05), 'Black')
    c.grille(2.12, .40, .48, .72, 3); c.lamps(2.06, .58, .72, .105); c.bumper(2.28, .84, .42); c.bumper(-2.32, .84, .42); c.tails(-2.19, .64, .72, (.06, .1, .2)); c.snow(1.42, 0, .945, .75, 1.05, .05); return c

def pickup():
    c = Car('Pickup'); W = (1.32, -1.28)
    c.body([(2.05, .74, .50), (1.95, .90, .62), (1.7, .97, .80), (1.3, 1.00, .84), (.85, 1.03, .80), (.55, 1.04, .80), (-.42, 1.04, .80), (-.46, .74, .78), (-2.1, .74, .78)], W, 'Red', square=False)
    c.cabin([(.98, .80, -.40, .74, .16), (1.08, .74, -.39, .73, .16), (1.46, .50, -.34, .65, .15), (1.56, .42, -.30, .60, .15), (1.61, .28, -.18, .46, .12)], (), 'Red', snow=.08)
    for x in W: [c.wheel(x, sd * .75, .35, .2, 'Cream') for sd in (-1, 1)]
    for sd in (-1, 1):   # the stake bed over round back wings
        for z in (.86, 1.02, 1.18): c.box((-1.28, sd * .80, z), (1.66, .05, .11), 'Wood')
        for x in (-.50, -1.28, -2.06): c.box((x, sd * .835, .98), (.08, .05, .52), 'WoodDark')
    c.box((-2.1, 0, .92), (.05, 1.6, .24), 'Wood'); c.box((-.48, 0, .98), (.05, 1.6, .5), 'WoodDark')
    # the tree: tip out over the tail, its boughs bound
    ax = Vector((-1, 0, .16)).normalized(); o = Vector((-.72, 0, 1.06)); at = lambda t: tuple(o + ax * t)
    c.tube([(at(-.18), .07), (at(.12), .07)], 6, ax, ['Bark', 'Cut', None])
    for t0, r0, t1, r1, m in ((.02, .30, .78, .17, 'Pine'), (.50, .37, 1.32, .13, 'PineLit'), (1.06, .29, 1.80, .08, 'Pine'), (1.58, .20, 2.30, .01, 'PineLit')): c.tube([(at(t0 + .10), r0 * .3), (at(t0), r0), (at(t1), r1)], 9, ax, ['Pine', m, None, None], t0)
    for t, r in ((.42, .275), (1.02, .30)): c.tube([(at(t - .02), r), (at(t + .02), r)], 9, ax, ['Rope', 'Rope', 'Rope'])
    c.grille(2.02, .30, .50, .86, 5); c.lamps(1.92, .60, .82, .11); c.bumper(2.24, .84, .44); c.bumper(-2.26, .80, .46); c.tails(-2.13, .70, .72, (.05, .1, .12)); c.snow(1.34, 0, .995, .75, .95, .05); return c

def camper():
    c = Car('Camper'); W = (1.30, -1.25)
    c.body([(2.12, 1.02, .58), (2.06, 1.04, .76), (1.88, 1.05, .85), (1.3, 1.05, .87), (-1.7, 1.05, .87), (-1.98, 1.04, .84), (-2.1, 1.02, .72)], W, 'Teal', square=True)
    c.cabin([(1.02, 2.07, -2.05, .845, .22), (1.16, 2.03, -2.04, .84, .22), (1.56, 1.84, -1.97, .79, .22), (1.72, 1.72, -1.90, .74, .22), (1.80, 1.5, -1.7, .58, .2)], (.23, .50, .76), 'Cream', 'Cream', 'Lit', snow=.0)
    for x in W: [c.wheel(x, sd * .76) for sd in (-1, 1)]
    c.box((2.0, 0, 1.36), (.09, .05, .42), 'Cream', lean=-.19)
    # luggage and a rolled awning on the roof
    c.box((-.45, 0, 1.86), (1.9, 1.0, .04), 'WoodDark')
    for x in (.45, -.45, -1.35): [c.box((x, sd * .5, 1.90), (.05, .04, .18), 'Chrome') for sd in (-1, 1)]
    c.rail(.5, -1.4, .5, 1.99); c.box((.08, .1, 1.99), (.5, .62, .22), 'Wood'); c.box((-.62, -.12, 2.02), (.6, .5, .28), 'Red'); c.box((-1.12, .12, 1.98), (.3, .6, .2), 'Mustard'); c.snow(-.62, -.12, 2.16, .56, .46, .05, True); c.snow(.08, .1, 2.10, .46, .58, .045, True); c.snow(-1.12, .12, 2.08, .26, .54, .04, True)
    c.tube([((.7, -.80, 1.73), .065), ((-1.5, -.80, 1.73), .065)], 8, (-1, 0, 0), ['Mustard', 'Cream', 'Cream'])
    c.lamps(2.09, .55, .78, .12); c.tube([((2.10, 0, .84), .15), ((2.145, 0, .84), .13)], 10, (1, 0, 0), ['Chrome', None, 'Cream']); c.bumper(2.28, .87, .42, 'Cream', .13); c.bumper(-2.26, .87, .42, 'Cream', .13); c.tails(-2.10, .62, .74); c.strip(2.06, -2.05, 1.01, 'Cream', .10); c.snow(1.12, 0, 1.80, .85, 1.35, .05); return c

def coach():
    c = Car('Coach'); W = (2.55, -2.35); r = .52
    c.body([(4.05, 1.22, .56), (3.98, 1.25, .76), (3.75, 1.26, .92), (3.3, 1.27, .97), (-3.3, 1.27, .97), (-3.75, 1.26, .90), (-3.98, 1.24, .72), (-4.05, 1.2, .56)], W, 'Cream', r=r, wz=.42, square=True, low='Green', sill=.38)
    c.cabin([(1.24, 4.00, -4.00, .95, .34), (1.42, 3.95, -3.96, .945, .34), (1.98, 3.72, -3.78, .90, .34), (2.18, 3.55, -3.62, .82, .32), (2.30, 3.25, -3.3, .60, .28)], (.10, .235, .37, .505, .64, .775, .91), 'Cream', 'Cream', 'Lit', snow=.0)
    for x in W: [c.wheel(x, sd * .85, .42, .24, 'Hub') for sd in (-1, 1)]
    c.box((3.95, 0, 1.70), (.07, .06, .56), 'Cream', lean=-.23); c.strip(3.98, -3.98, .80, 'Mustard', .07)
    c.box((3.62, 0, 2.17), (.16, .8, .17), 'Lit', taper=.92)   # the destination sign
    c.box((-1.6, 0, 2.33), (2.6, .95, .05), 'WoodDark'); c.rail(-.3, -2.9, .5, 2.47)
    for x in (-.35, -1.6, -2.85): [c.box((x, sd * .5, 2.39), (.05, .04, .16), 'Chrome') for sd in (-1, 1)]
    for x, y, d, m in ((-.72, .1, (.55, .6, .26), 'Red'), (-1.36, -.12, (.6, .52, .2), 'Wood'), (-2.0, .08, (.5, .66, .28), 'Blue'), (-2.55, -.08, (.42, .6, .22), 'Mustard')): c.box((x, y, 2.35 + d[2] / 2), d, m); c.snow(x, y, 2.35 + d[2], d[0] - .04, d[1] - .04, .05, True)
    c.snow(1.55, 0, 2.30, 3.2, 1.5, .07)
    c.grille(4.05, .40, .56, .86, 4); c.lamps(3.98, .64, .84, .13); c.bumper(4.24, .97, .48, h=.14); c.bumper(-4.22, .97, .48, h=.14); c.tails(-4.02, .62, .84, (.06, .12, .2)); return c

def cab(c, x, paint, roof=None, snow=.08):
    """The trucks' front end: a long snout between round wings, a tall cab. x: the front axle."""
    c.body([(x + .95, .98, .40), (x + .85, 1.18, .50), (x + .5, 1.26, .56), (x - .1, 1.31, .62), (x - .62, 1.34, .86), (x - 1.75, 1.34, .88)], (), paint, square=False, sill=.55)
    for sd in (-1, 1):   # wings, over the tyres and down to the step
        q = [(.60, .62), (.55, .84), (.36, .99), (.08, 1.05), (-.24, 1.0), (-.52, .80), (-.78, .56), (-1.6, .52)]; P = [(x + a, sd * y, z - dz) for a, z in q for y, dz in ((.50, 0), (.93, .015), (.965, .08), (.955, .13), (.50, .13))]
        F = [((i * 5 + j, i * 5 + (j + 1) % 5, i * 5 + 5 + (j + 1) % 5, i * 5 + 5 + j), 'Under' if j == 3 else 'Black' if i == 6 else paint) for i in range(7) for j in range(5)] + [(tuple(range(5)), paint), (tuple(range(35, 40)), 'Black')]; k = len(c.F); c.add(P, F)
        for i in range(k, len(c.F)):
            f = c.F[i]; j = (i - k) % 5; m = Vector((0, 0, 0)); C = sum((c.V[v] for v in f), Vector((0, 0, 0))) / len(f); seg = (i - k) // 5
            for a, b in zip(f, f[1:] + f[:1]): m += c.V[a].cross(c.V[b])
            mid = sum((c.V[v] for v in range(len(c.V) - 40 + min(seg, 6) * 5, len(c.V) - 40 + min(seg, 6) * 5 + 10)), Vector((0, 0, 0))) / 10
            if m.dot(C - mid) < 0: c.F[i] = f[::-1]
    c.cabin([(1.28, x - .60, x - 1.74, .82, .14), (1.42, x - .64, x - 1.74, .81, .14), (1.90, x - .82, x - 1.70, .75, .14), (2.02, x - .88, x - 1.66, .69, .14), (2.08, x - 1.02, x - 1.54, .54, .12)], (), roof or paint, paint, snow=snow)
    c.grille(x + .95, .27, .62, 1.12, 5); c.lamps(x + .66, .66, .98, .12); c.wheel(x, -.80, .42, .24, 'Cream'); c.wheel(x, .80, .42, .24, 'Cream')
    c.tube([((x - 1.82, .72, .7), .055), ((x - 1.82, .72, 2.3), .055)], 6, (0, 0, 1), ['Chrome', 'Chrome', 'Black'])

def logtruck():
    c = Car('LogTruck'); x = 3.15; cab(c, x, 'Mustard', 'Cream'); c.bumper(x + 1.10, .90, .60, h=.15); c.box((x + .82, 0, .58), (.36, .6, .12), 'Black')
    c.box((-.95, 0, .80), (6.3, .62, .18), 'Black'); W = (-1.55, -2.55)
    for w in W: [c.wheel(w, sd * .80, .42, .26, 'Cream') for sd in (-1, 1)]
    for sd in (-1, 1): c.box((-2.05, sd * .80, .93), (1.95, .30, .05), 'Black'); c.box((-3.05, sd * .80, .72), (.04, .3, .42), 'Black')
    for px in (.75, -1.2, -3.35):   # bolsters and their stakes
        c.box((px, 0, .96), (.18, 1.86, .16), 'SteelDark'); [c.box((px, sd * .90, 1.42), (.12, .08, .86), 'SteelDark') for sd in (-1, 1)]
    n = 0; L = [(y, 1.25, .205) for y in (-.63, -.21, .21, .63)] + [(y, 1.61, .205) for y in (-.42, 0, .42)] + [(y, 1.96, .20) for y in (-.2, .21)]
    for y, z, rr in L:
        n += 1; e = .16 * math.sin(n * 2.3); a, b = 1.12 + e, -4.0 + e * .8
        c.tube([((b, y, z), rr * .62), ((b, y, z), rr), ((a, y, z), rr * .94), ((a, y, z), rr * .58)], 9, (1, 0, 0), ['Cut', 'Bark', 'Cut', 'Ring', 'Ring'], n * .7)
    for sx in (-.2, -2.6):   # chains over the load
        q = [(-.90, 1.10), (-.85, 1.36), (-.62, 1.74), (-.36, 2.12), (0, 2.195), (.36, 2.12), (.62, 1.74), (.85, 1.36), (.90, 1.10)]; P = [(sx + dx, y, z) for y, z in q for dx in (-.03, .03)]; c.add(P, [((i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2), 'Steel') for i in range(8)], (sx, 0, 1.0))
    c.snow(-1.4, 0, 2.14, 2.0, .62, .06); c.tails(-4.02, .62, .80, (.06, .14, .12)); c.box((-3.97, 0, .80), (.06, 1.5, .16), 'Black'); return c

def plow():
    c = Car('Plow'); x = 1.35; cab(c, x, 'Orange', snow=.05); W = (-1.85,)
    c.box((-1.27, 0, .76), (3.46, .62, .2), 'Black')
    for w in W: [c.wheel(w, sd * .80, .42, .28, 'Cream') for sd in (-1, 1)]
    for sd in (-1, 1):   # mudguards
        for a, b in ((-1.32, .60), (-1.50, .86)), ((-1.50, .86), (-1.68, .925)), ((-1.68, .925), (-2.02, .925)), ((-2.02, .925), (-2.20, .86)), ((-2.20, .86), (-2.38, .60)): c.add([(q[0], sd * y, q[1] + dz) for q in (a, b) for y, dz in ((.62, 0), (.97, 0), (.97, .035), (.62, .035))], [((e, (e + 1) % 4, (e + 1) % 4 + 4, e + 4), 'Black') for e in range(4)], ((a[0] + b[0]) / 2, sd * .8, (a[1] + b[1]) / 2 + .017))
    for px in (-.75, -1.45, -2.75): c.box((px, 0, .90), (.12, 1.3, .12), 'Black')   # what the box stands on
    # the sand box: flared sides, ribs, its load under a little snow
    X0, X1 = -.52, -2.95; lo, hi = .72, .93; P = [(X0, -lo, .95), (X0, lo, .95), (X1, lo, .95), (X1, -lo, .95), (X0, -hi, 1.55), (X0, hi, 1.55), (X1 - .08, hi, 1.55), (X1 - .08, -hi, 1.55)]
    c.add(P, [((0, 1, 2, 3), 'Under')] + [((i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4), 'Orange') for i in range(4)], (-1.7, 0, 1.2)); c.rail(X0 + .03, X1 - .1, .93, 1.57, 'Black', .07, .07)
    for e in (X0, X1 - .08): c.box((e, 0, 1.57), (.07, 1.9, .07), 'Black')
    for px in (-1.1, -1.72, -2.35):
        for sd in (-1, 1): c.add([(px + dx, sd * (y + o), z) for y, z in ((lo, .95), (hi, 1.53)) for dx, o in ((-.05, 0), (-.05, .05), (.05, .05), (.05, 0))], [((0, 1, 5, 4), 'Black'), ((1, 2, 6, 5), 'Black'), ((2, 3, 7, 6), 'Black')], (px, 0, 1.2))
    c.box((-1.75, 0, 1.46), (2.4, 1.76, .1), 'Sand'); c.snow(-1.75, 0, 1.51, 2.2, 1.6, .16, True)
    # the blade, curled and turned to throw the snow off the road's outer side
    q = [(.10, .10), (-.02, .24), (-.06, .46), (.0, .68), (.14, .84)]; t = math.radians(-14); P = []; g = Vector((x + 1.52, 0, 0))
    for off in (0, -.05):
        for y in (-1.06, 1.06):
            for a, z in q: P.append(g + Vector(((a + off) * math.cos(t) - y * math.sin(t), (a + off) * math.sin(t) + y * math.cos(t), z)))
    F = [((i, i + 1, i + 6, i + 5), 'SteelDark' if i == 0 else 'Mustard') for i in range(4)] + [((i + 10, i + 15, i + 16, i + 11), 'Orange') for i in range(4)] + [((4, 9, 19, 14), 'Black'), ((0, 5, 15, 10), 'Black')] + [((i + k, i + 1 + k, i + 11 + k, i + 10 + k), 'Black') for i in range(4) for k in (0, 5)]
    k = len(c.F); c.add(P, F); fw = Vector((math.cos(t), math.sin(t), 0))
    for i in range(k, len(c.F)):
        f = c.F[i]; m = Vector((0, 0, 0)); j = i - k
        for a, b in zip(f, f[1:] + f[:1]): m += c.V[a].cross(c.V[b])
        side = Vector((-fw.y, fw.x, 0)); want = fw if j < 4 else -fw if j < 8 else Vector((0, 0, 1)) if j == 8 else Vector((0, 0, -1)) if j == 9 else side * (-1 if (j - 10) % 2 == 0 else 1)
        if m.dot(want) < 0: c.F[i] = f[::-1]
    for sd in (-1, 1): c.box((x + 1.02, sd * .30, .50), (.56, .10, .10), 'Black')
    c.box((x + .98, 0, .56), (.10, 1.3, .20), 'Black')
    c.tube([((x - 1.28, 0, 2.10), .13), ((x - 1.28, 0, 2.18), .13)], 8, (0, 0, 1), ['Black', None, 'Black']); c.tube([((x - 1.28, 0, 2.17), .10), ((x - 1.28, 0, 2.32), .095), ((x - 1.28, 0, 2.37), .05)], 8, (0, 0, 1), ['Amber', 'Amber', None, 'Amber']); c.beacon = (x - 1.28, 0, 2.27)
    c.tails(-3.03, .66, .80, (.06, .14, .12)); c.box((-2.98, 0, .80), (.06, 1.6, .16), 'Black'); return c


KINDS = (sedan, wagon, pickup, camper, coach, logtruck, plow)
PAINTS = {'Sedan': (('Blue', 'Rose'), ('Blue', 'Sage')), 'Wagon': (('Sage', 'Rust'),), 'Pickup': (('Red', 'Grey'),), 'Camper': (('Teal', 'Orange'),)}   # the same again in another colour

def build(row=False):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for d in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras, bpy.data.images):
        for x in list(d): d.remove(x)
    c = 16; im = bpy.data.images.new('highway_cars_palette', len(NAMES) * c, c); px = []
    for k in NAMES: px += ([int(PAL[k][i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1]) * c
    im.pixels[:] = px * c; im.pack(); m = bpy.data.materials.new('HighwayCars'); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); t = nt.nodes.new('ShaderNodeTexImage'); t.image = im
    nt.links.new(t.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .7
    out = {}; cars = []
    for k in KINDS:
        c = k(); cars.append(c)
        for j, (a, b) in enumerate(PAINTS.get(c.name, ())): d = k(); d.name += str(j + 2); d.M = [b if m == a else m for m in d.M]; cars.append(d)
    for i, c in enumerate(cars):
        o = c.done((0, i * -6.0 if row else 0, 0)); d = [max(v[a] for v in c.V) - min(v[a] for v in c.V) for a in range(3)]; out[c.name] = c
        print(c.name, sum(len(f) - 2 for f in c.F), 'triangles', [round(v * SCALE, 2) for v in d], 'lowest', round(min(v.z for v in c.V), 3))
    bpy.context.view_layer.update(); return out

def export(out):
    q = lambda p: [round(p[0] * SCALE, 3), round(p[2] * SCALE, 3), round(-p[1] * SCALE, 3)]   # the game's axes
    json.dump({n: {'half': round(max(abs(v.x) for v in c.V) * SCALE, 2), 'wide': round(max(abs(v.y) for v in c.V) * SCALE, 2), 'front': [q(p) for p in c.front], 'rear': [q(p) for p in c.rear], 'beacon': [q(c.beacon)] if hasattr(c, 'beacon') else []} for n, c in CARS.items()},
              open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'data', 'highway_cars.json'), 'w'), indent=1)
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'highway_cars.glb'), use_selection=True, export_yup=True, export_apply=True)


if __name__ == '__main__' and '--' in sys.argv: CARS = build(); export(sys.argv[sys.argv.index('--') + 1])
