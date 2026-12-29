"""
The pines modelled one by one, in the manner of Kevin's own tree (tripo/pine_kevin1.glb): a faceted trunk with root flares,
separate boughs that hang as folded fans with jagged tips, a darker layer under each, and a ragged cap of snow lying on top.
No tree shares a mesh with another: each function below sets out its own trunk and places its own boughs, and every bough is cut afresh.

Used by build_tripo_pines.py. Measures are metres, z up, the foot at the origin.
"""
import bpy, math, random
import numpy as np
from mathutils import Vector

# sRGB, measured off Kevin's paint
UNDER, INNER, MID, TIP = (.080, .100, .088), (.105, .135, .115), (.155, .210, .160), (.285, .365, .265)
BARK_LO, BARK_HI, WOOD = (.34, .185, .150), (.55, .305, .235), (.56, .38, .27)
SNOW, SNOW_LOW = (.915, .885, .895), (.80, .795, .875)


def mix(a, b, t): return tuple(p + (q - p) * t for p, q in zip(a, b))
def ease(a, b, x): t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)


class Tree:
    def __init__(self, seed, tone=(1, 1, 1), far=False):
        self.v, self.f, self.c = [], [], []   # points, triangles, a colour for each corner
        self.trunks, self.far, self.tone = [], far, tone
        self.rng = random.Random(seed); self.n = 0

    def tri(self, a, b, c, ca, cb, cc):
        A, B, C = self.v[a], self.v[b], self.v[c]
        if (B - A).cross(C - A).length > 1e-7: self.f.append((a, b, c)); self.c += [ca, cb, cc]

    def add(self, p): self.v.append(Vector(p)); return len(self.v) - 1

    # ---------------------------------------------------------------- wood

    def trunk(self, path, sides=9, roots=5, flare=1.0, seed=0):
        """path: [(x, y, z, radius)] from the ground up. Round the foot it spreads into `roots` toes."""
        g = random.Random(seed + 77); P = [np.array(p, float) for p in path]; self.trunks.append(P)
        zs = [0, .09, .20, .36] if roots else [P[0][2]]
        z = zs[-1]; step = .8 if self.far else .42
        while z + step < P[-1][2]: z += step; zs.append(z)
        zs.append(P[-1][2]); n = 6 if self.far else 3 * roots if roots > 2 else sides; turn = g.random() * 6; rings = []
        for z in zs:
            c, r = self.at(z); ring = []
            low = (1 - ease(0, .40, z)) if roots else 0
            for i in range(n):
                a = (i / n * math.tau + turn * bool(roots)) + (g.random() - .5) * .14
                toe = max(0, math.cos((a - turn) * roots) * .5 + .5) ** .7 if roots else 0   # rounded, three corners to a toe
                q = r * (1 + (g.random() - .5) * .16) * (1 + low ** 1.9 * flare * (.30 + 1.05 * toe))
                ring.append(self.add((c[0] + math.cos(a) * q, c[1] + math.sin(a) * q, z)))
            rings.append(ring)
        for k in range(len(rings) - 1):
            for i in range(n):
                j = (i + 1) % n; a, b, c, d = rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]
                col = mix(BARK_LO, BARK_HI, g.random() ** 1.4)
                self.tri(a, b, c, col, col, col); col = mix(col, BARK_LO, g.random() * .4); self.tri(a, c, d, col, col, col)
        top = self.add((*self.at(zs[-1])[0], zs[-1] + self.at(zs[-1])[1] * .4))
        for i in range(n): self.tri(rings[-1][i], rings[-1][(i + 1) % n], top, WOOD, WOOD, WOOD)

    def at(self, z, k=-1):
        """Centre and radius of trunk k at height z."""
        P = self.trunks[k]; h = [p[2] for p in P]
        return np.array([np.interp(z, h, [p[0] for p in P]), np.interp(z, h, [p[1] for p in P])]), float(np.interp(z, h, [p[3] for p in P]))

    def limb(self, z, az, length, r=.045, rise=.2, k=-1, kink=.12):
        """A dead branch, snapped off."""
        c, tr = self.at(z, k); a = math.radians(az); d = Vector((math.cos(a), math.sin(a), rise)).normalized()
        s = d.cross(Vector((0, 0, 1))).normalized(); u = s.cross(d); o = Vector((c[0], c[1], z)) + d * tr * .5
        rings = []
        for t, q in ((0, 1.25), (.5, .8), (1, .5)):
            m = o + d * (length * t + tr * .5 * t) + u * kink * length * math.sin(t * 3.4) + s * kink * .7 * length * t * t
            rings.append([self.add(m + (s * math.cos(b) + u * math.sin(b)) * r * q) for b in (0, 1.57, 3.14, 4.71)])
        tip = self.add(m + d * r * 1.1 + u * r * .5)
        for x, y in zip(rings, rings[1:]):
            for i in range(4):
                j = (i + 1) % 4; col = mix(BARK_LO, BARK_HI, self.rng.random() * .7)
                self.tri(x[i], x[j], y[j], col, col, col); self.tri(x[i], y[j], y[i], col, col, col)
        for i in range(4): self.tri(rings[-1][i], rings[-1][(i + 1) % 4], tip, WOOD, WOOD, WOOD)

    # ---------------------------------------------------------------- one bough

    def bough(self, z, az, length, width, lift=5, droop=55, tips=3, snow=.8, load=.05, curl=0, k=-1, under=True):
        """Grows from trunk k at height z toward az (degrees). It leaves at `lift` degrees above level and has bent `droop` degrees down by
        its tip. width: the half-width of the fan; tips: jagged points each side; snow: how far out the cap reaches (0 none);
        load: how deep it lies; curl: sweeps the bough sideways (degrees)."""
        g = random.Random(self.rng.random()); self.n += 1
        c, tr = self.at(z, k); start = Vector((c[0], c[1], z)); a0 = math.radians(az); lift -= 12
        L = length; STEPS = 24; spine = [start + Vector((math.cos(a0), math.sin(a0), 0)) * tr * .35]; dirs = []
        for i in range(STEPS + 8):
            t = i / STEPS; e = math.radians(lift - droop * min(t, 1.1) ** 1.15); a = a0 + math.radians(curl) * t
            d = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))); dirs.append(d); spine.append(spine[-1] + d * L / STEPS)
        fall = g.uniform(.34, .52); roll = g.uniform(-.13, .13)

        def place(u, v, up=0.0):
            """u along the bough (1 = its length), v to the side in metres, up off its face."""
            q = max(0, min(u * STEPS, STEPS + 6.99)); i = int(q); d = dirs[i]; p = spine[i].lerp(spine[i + 1], q - i)
            s = d.cross(Vector((0, 0, 1))).normalized(); n = s.cross(d)
            return p + s * v + n * up - Vector((0, 0, 1)) * (fall * v * v / max(width, .05) + roll * v)

        def fan(tips, scale, sink, seed):
            """One jagged sheet: [(on the spine, half way, at the edge, is it a tip)] for each side."""
            h = random.Random(seed); sides = []
            for side in (-1, 1):
                rows = [(.0, (.02, .13 * width), .0, False)]; pts = []
                for j in range(tips):
                    t = .20 + .58 * (j + h.uniform(-.12, .22)) / max(tips - 1, 1) if tips > 1 else .45
                    prof = (.62 + .55 * math.sin(math.pi * min(t * 1.12, 1) ** .9)) * (1.12 - .5 * t)
                    d = width * scale * prof * h.uniform(.82, 1.16); yaw = math.radians(68 - 40 * t + h.uniform(-9, 9))
                    pts.append((t, (min(t + d * math.cos(yaw) / L, .50 + .52 * t), d * math.sin(yaw))))   # never past the bough's own tip
                end = (.93, (1 + h.uniform(-.03, .05), side * h.uniform(-.02, .05) * width))
                for j, (t, e) in enumerate(pts):
                    b = width * scale * h.uniform(.15, .24); k_ = h.uniform(.80, .96)   # blunt: a second corner, a little short of the first
                    if not self.far: rows.append((max(t - .035, .05), (t + (e[0] - b / L - t) * k_, e[1] * k_), 0.5, True))
                    rows.append((t, e, 1.0, True))
                    t2, e2 = pts[j + 1] if j + 1 < len(pts) else end
                    cut = h.uniform(.66, .80); tm = (t + t2) / 2; m = ((e[0] + e2[0]) / 2, (e[1] + abs(e2[1])) / 2)
                    rows.append((tm, (tm + (m[0] - tm) * cut, m[1] * cut), 0, False))
                rows.append((end[0], end[1], 1.0, True)); sides.append((side, rows, h.random()))
            return sides

        def sheet(tips, scale, sink, seed, dark, bury=0):
            """Builds a fan: folded face above, plain face beneath. Returns what the snow lies on."""
            h = random.Random(seed + 1); lay = []; thick = .035 + .03 * width
            for side, rows, _ in fan(tips, scale, sink, seed):
                S, M, E, D = [], [], [], []
                for t, (u, v), _, tip in rows:
                    vv = v if abs(t - .93) < 1e-6 else side * v
                    fold = (.034 if tip else -.004) * (.5 + width)
                    S.append(place(t, 0, .030 + sink)); M.append(place(t + (u - t) * .52, vv * .52, fold * h.uniform(.7, 1.3) + sink))
                    E.append(place(u, vv, (-.045 if tip else -.02) * (.4 + width) + sink)); D.append(place(t * .96, 0, -thick + sink))
                iS, iM, iE, iD = ([self.add(p) for p in q] for q in (S, M, E, D))
                cs, cm, ce = [], [], []
                for (t, _, _, tip) in rows:
                    q = h.uniform(.75, 1.2); cs.append(mix(INNER, MID, ease(.1, .9, t) * .6))
                    cm.append(mix(INNER, MID, min(1, (.35 + .8 * t) * q))); ce.append(mix(MID, TIP, min(1, (.30 + .75 * t) * q)) if tip else MID)
                if dark: cs, cm, ce = ([mix(c_, UNDER, .62) for c_ in q] for q in (cs, cm, ce))
                for j in range(len(rows) - 1):
                    def quad(a, b, c_, d, ca, cb, cc, cd):
                        k_ = 1 + (h.random() - .5) * .34; ca, cb, cc, cd = (mix((0, 0, 0), x, k_) for x in (ca, cb, cc, cd))
                        T = ((a, b, c_, ca, cb, cc), (a, c_, d, ca, cc, cd)) if rows[j][3] else ((a, b, d, ca, cb, cd), (b, c_, d, cb, cc, cd))
                        for A, B, C, x, y, w in T: self.tri(*((A, B, C, x, y, w) if side < 0 else (A, C, B, x, w, y)))
                    if self.far: quad(iS[j], iS[j + 1], iE[j + 1], iE[j], cs[j], cs[j + 1], ce[j + 1], ce[j])
                    elif not (bury and rows[j][0] > bury + .04): quad(iS[j], iS[j + 1], iM[j + 1], iM[j], cs[j], cs[j + 1], cm[j + 1], cm[j])
                    e1, e2 = mix(UNDER, MID, .35), UNDER
                    for A, B, C, x, y, w in ((iE[j], iE[j + 1], iD[j + 1], e1, e1, e2), (iE[j], iD[j + 1], iD[j], e1, e2, e2)):
                        self.tri(*((A, B, C, x, y, w) if side < 0 else (A, C, B, x, w, y)))
                    if not self.far: quad(iM[j], iM[j + 1], iE[j + 1], iE[j], cm[j], cm[j + 1], ce[j + 1], ce[j])
                lay.append((side, rows, S, M, E))
            return lay

        if under and not self.far: sheet(max(2, tips - 1), .97, -.10 - .10 * width, g.random() * 1e6, True)
        first = g.uniform(.04, .18)   # near the trunk the bough above keeps it bare
        lay = sheet(max(1, tips - 1) if self.far else tips, 1.0, 0, g.random() * 1e6, False, first if snow > .6 and not self.far else 0)
        if snow <= 0 or self.far: return
        for side, rows, S, M, E in lay:
            T, H, X, B = [], [], [], []
            for j, (t, _, _, tip) in enumerate(rows):
                up = (place(t, 0, 1) - place(t, 0) + Vector((0, 0, .5))).normalized()   # off the bough's face, a little toward the sky
                far_out = max(.56 if snow > .6 else .3, min(.94, snow * (g.uniform(.78, 1.0) if tip else g.uniform(.80, 1.0))))
                lie = load * (.55 + .75 * math.sin(math.pi * min(1, max(.05, t)) ** .8))
                s0 = S[j]
                if t < first: s0 = S[j].lerp(S[j + 1], min(1, (first - t) / max(rows[j + 1][0] - t, .01))) if j + 1 < len(rows) else s0
                T.append(s0 + up * (lie + .012)); m = S[j].lerp(M[j], 1)
                x = m.lerp(E[j], max(0, (far_out - .5) * 2)) if far_out > .5 else S[j].lerp(m, max(far_out * 2, .3))
                h_ = m if far_out > .6 else s0.lerp(x, .85)
                H.append(h_ + up * (lie * .95 + .014)); X.append(x + up * (.020 + lie * .42)); B.append(x.lerp(s0, .05) - up * .022)
            iT, iH, iX, iB = ([self.add(p) for p in q] for q in (T, H, X, B))
            for j in range(len(rows) - 1):
                if rows[j + 1][0] < first: continue
                w = [mix(SNOW_LOW, SNOW, g.uniform(.55, 1)) for _ in range(2)]
                F = []
                for (p, q, c1, c2) in ((iT, iH, w[0], w[0]), (iH, iX, w[0], w[1]), (iX, iB, w[1], SNOW_LOW)):
                    F += [(p[j], p[j + 1], q[j + 1], c1, c1, c2), (p[j], q[j + 1], q[j], c1, c2, c2)] if rows[j][3] else [(p[j], p[j + 1], q[j], c1, c1, c2), (p[j + 1], q[j + 1], q[j], c1, c2, c2)]
                for A, B_, C, x, y, z_ in F: self.tri(*((A, B_, C, x, y, z_) if side < 0 else (A, C, B_, x, z_, y)))

    def tier(self, z, boughs, width, **kw):
        """boughs: [(azimuth, length)] or [(azimuth, length, dz)], set out by hand; width: of the fan, as a share of its length."""
        for b in boughs:
            q = dict(kw); q.setdefault('tips', 4 if b[1] > 1.45 else 3 if b[1] > .68 else 2); q.setdefault('under', b[1] > .42)
            self.bough(z + (b[2] * 2.2 if len(b) > 2 else 0), b[0], b[1], width * 1.18 * b[1] ** .8, **q)

    def spire(self, z, top, r, n=6, snow=.75, load=.035, k=-1, lean=(0, 0)):
        """The leader: a pointed hood of needles round the trunk's end, snow on its crown."""
        g = random.Random(self.rng.random()); z -= .20 * (top - z) + .05; r *= 1.3; c, _ = self.at(z, k); apex = Vector((c[0] + lean[0], c[1] + lean[1], top)); base = Vector((c[0], c[1], z))
        n = 4 if self.far else n; ring, mid, cols = [], [], []; turn = g.random() * 6
        for i in range(n * 2):
            tip = i % 2 == 0; a = turn + i / (2 * n) * math.tau + g.uniform(-.1, .1); q = r * (g.uniform(.9, 1.15) if tip else .66)
            d = Vector((math.cos(a), math.sin(a), 0))
            ring.append(base + d * q + Vector((0, 0, (-.10 if tip else .06) * (top - z) * g.uniform(.7, 1.3)))); mid.append(base.lerp(apex, .5) + d * q * (.50 if tip else .38))
        iA = self.add(apex); iR = [self.add(p) for p in ring]; iM = [self.add(p) for p in mid]; iB = self.add(base + Vector((0, 0, .02)))
        for i in range(2 * n):
            j = (i + 1) % (2 * n); q = g.uniform(.8, 1.15); m, e = mix((0, 0, 0), MID, q), mix((0, 0, 0), mix(MID, TIP, .7), q)
            self.tri(iA, iM[i], iM[j], m, m, m); self.tri(iM[i], iR[i], iR[j], m, e, e); self.tri(iM[i], iR[j], iM[j], m, e, m); self.tri(iB, iR[j], iR[i], UNDER, UNDER, UNDER)
        if self.far or snow <= 0: return
        up = Vector((0, 0, load)); sA = self.add(apex + up * 1.3); M, X, Y = [], [], []
        for i in range(2 * n):
            f = snow * g.uniform(.75, 1.15); p = mid[i].lerp(ring[i], max(0, f - .35)); out = Vector((p.x - base.x, p.y - base.y, 0)).normalized()
            M.append(self.add(mid[i] + up * .7 + out * load * .7)); X.append(self.add(p + up * .35 + out * load * .6)); Y.append(self.add(p - up * .5 - out * .012))
        for i in range(2 * n):
            j = (i + 1) % (2 * n); w = mix(SNOW_LOW, SNOW, g.uniform(.5, 1))
            self.tri(sA, M[i], M[j], SNOW, w, w)
            for p, q, c2 in ((M, X, w), (X, Y, SNOW_LOW)): self.tri(p[i], q[i], q[j], w, c2, c2); self.tri(p[i], q[j], p[j], w, c2, w)

    # ---------------------------------------------------------------- the mesh

    def mesh(self, name):
        me = bpy.data.meshes.new(name); me.from_pydata([v[:] for v in self.v], [], self.f); me.update()
        at = me.color_attributes.new('paint', 'FLOAT_COLOR', 'CORNER')
        c = np.array(self.c, float).clip(0, 1); green = (c[:, 1] >= c[:, 0]) & (c.min(1) < .6)
        c[green] *= self.tone; c = np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
        at.data.foreach_set('color', np.c_[c, c.min(1) > .5].astype(np.float32).ravel())
        o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o


# ==================================================================== the trees, one by one

def pine2(far):
    """A tall, slender mountain fir: short boughs hanging close, a gap where one tier was lost, a long bare leader."""
    t = Tree(2, (.92, 1.0, 1.02), far)
    t.trunk([(0, 0, 0, .15), (.03, .02, 1.6, .125), (-.02, .05, 3.4, .085), (.02, .02, 5.0, .045), (.03, .01, 5.75, .02)], roots=4, flare=.9, seed=2)
    kw = dict(lift=-12, droop=48, snow=.72)
    t.tier(1.12, [(20, .78), (112, .70, -.10), (205, .88, .04), (290, .74, -.06)], .46, **kw)
    t.tier(1.62, [(62, .96, .05), (150, 1.02), (246, .88, .08), (338, 1.04, -.05)], .46, **kw)
    t.tier(2.18, [(10, .88, .06), (95, .70), (178, .96, -.05), (262, .88, .04)], .48, **kw)
    t.tier(2.78, [(48, .82), (140, .74, .06), (222, .86, -.04), (305, .70, .05)], .48, **kw)
    t.tier(3.42, [(40, .60), (128, .68, .05), (215, .62, -.06), (300, .56, .04)], .48, **kw)
    t.tier(3.92, [(350, .54, .04), (78, .50), (165, .58, -.03), (250, .46, .05)], .48, **kw)
    t.tier(4.34, [(30, .44), (120, .40, .05), (210, .46, -.03), (298, .38, .03)], .5, **kw)
    t.tier(4.72, [(75, .33), (190, .36, .04), (310, .32, -.02)], .52, **kw)
    t.tier(5.05, [(20, .24), (140, .26, .04), (255, .23)], .55, **kw)
    t.spire(5.36, 5.9, .125, n=4, snow=.5)
    return t


def pine3(far):
    """Short and broad, open-grown: long low skirts that sweep up at the ends, wide-set and heavy on one side."""
    t = Tree(3, (1.05, 1.03, .92), far)
    t.trunk([(0, 0, 0, .20), (-.03, .02, .9, .17), (.02, -.02, 2.2, .10), (.04, 0, 3.4, .035)], roots=5, flare=1.0, seed=3)
    low = dict(lift=4, droop=22, snow=.82, load=.065); mid = dict(lift=4, droop=32, snow=.84, load=.06)
    t.tier(.92, [(8, 1.78), (72, 1.52, .06), (131, 1.84, -.03), (205, 1.60, .05), (268, 1.86), (322, 1.44, .07)], .37, **low)
    t.tier(1.28, [(38, 1.50, .04), (102, 1.36), (168, 1.56, .06), (236, 1.42, -.03), (300, 1.54, .04)], .41, **low)
    t.tier(1.74, [(10, 1.22), (78, 1.28, .05), (140, 1.08, -.04), (206, 1.26, .04), (272, 1.10)], .45, **mid)
    t.tier(2.12, [(45, .90), (116, .94, .05), (180, .80, -.03), (240, .92, .04), (306, .78)], .46, **mid)
    t.tier(2.52, [(8, .66, .03), (84, .62), (158, .70, .04), (232, .60, -.03), (300, .64)], .48, **mid)
    t.tier(2.88, [(48, .46), (130, .42, .04), (214, .48), (296, .40, .03)], .52, **mid)
    t.tier(3.16, [(10, .28), (130, .30, .03), (250, .27)], .56, **mid)
    t.spire(3.34, 3.75, .17, n=5, snow=.55, lean=(-.06, .03))
    return t


def pine4(far):
    """Old: a bare, crooked trunk with snapped limbs, a few heavy clumps of boughs high up, one long low arm, a flattened top."""
    t = Tree(4, (.95, .95, .90), far)
    t.trunk([(0, 0, 0, .21), (.10, .02, .9, .175), (.20, .10, 1.8, .155), (.06, .14, 2.8, .13), (-.10, .04, 3.7, .10), (.02, -.04, 4.6, .065), (.10, -.02, 5.25, .03)], roots=5, flare=1.15, seed=4)
    for z, az, l, r in ((1.18, 200, .42, .040), (1.52, 48, .26, .045), (1.95, 285, .55, .038), (2.30, 120, .34, .035), (2.62, 215, .30, .03), (3.32, 330, .30, .03)): t.limb(z, az, l, r)
    kw = dict(lift=8, droop=52, snow=.62)
    t.tier(2.28, [(18, 1.42, 0)], .34, lift=2, droop=40, snow=.6)
    t.tier(2.74, [(150, 1.12), (196, .82, .10), (62, .74, .06)], .44, **kw)
    t.tier(3.12, [(262, 1.22), (310, .94, -.10), (12, .86, .10), (100, .62)], .42, **kw)
    t.tier(3.62, [(135, 1.06), (182, .92, .10), (228, .60, .02), (55, .80, .06)], .44, **kw)
    t.tier(4.02, [(345, .92), (290, .82, .08), (30, .60, .12)], .46, **kw)
    t.tier(4.38, [(98, .78), (160, .72, .06), (222, .80, -.03), (318, .52, .05)], .48, **kw)
    t.tier(4.76, [(20, .60), (84, .46, .05), (190, .54), (262, .58, .04)], .52, lift=14, droop=48, snow=.66)
    t.tier(5.05, [(320, .40), (60, .36, .03), (150, .40), (235, .34, .04)], .56, lift=16, droop=48, snow=.7)
    t.spire(5.18, 5.45, .19, n=5, snow=.5, lean=(.12, .05))
    return t


def pine5(far):
    """A full, round fir, thick to the ground: many short boughs shingled over each other, widest at its waist."""
    t = Tree(5, (.90, .98, .95), far)
    t.trunk([(0, 0, 0, .19), (.01, -.02, 1.2, .16), (-.02, .01, 2.8, .10), (0, 0, 4.2, .03)], roots=5, flare=.8, seed=5)
    kw = dict(droop=52, snow=.66, load=.045)
    t.tier(.92, [(0, 1.10), (70, 1.18, .05), (140, 1.08, -.04), (212, 1.20, .03), (286, 1.12)], .50, lift=-4, **kw)
    t.tier(1.30, [(34, 1.42), (106, 1.30, .06), (176, 1.44, -.03), (248, 1.34, .05), (320, 1.44)], .49, lift=-4, **kw)
    t.tier(1.78, [(4, 1.46, .03), (72, 1.36), (142, 1.48, .06), (214, 1.38, -.03), (284, 1.48, .03)], .50, lift=2, **kw)
    t.tier(2.26, [(38, 1.30), (110, 1.22, .05), (178, 1.32, -.03), (252, 1.20, .04), (322, 1.28)], .51, lift=6, **kw)
    t.tier(2.72, [(4, 1.02, .03), (70, 1.06), (138, .98, .05), (204, 1.06, -.02), (276, .98, .04)], .50, lift=8, **kw)
    t.tier(3.16, [(44, .80), (134, .86, .04), (226, .78, -.02), (314, .84, .03)], .58, lift=8, **kw)
    t.tier(3.54, [(8, .58), (98, .62, .03), (184, .56), (274, .62, .04)], .60, lift=6, **kw)
    t.tier(3.86, [(50, .38), (170, .41, .03), (290, .37)], .62, lift=2, **kw)
    t.spire(4.06, 4.55, .19, n=6, snow=.6, lean=(.03, -.04))
    return t


def pine6(far):
    """Twin-topped: lost its leader young, so the trunk forks and two crowns race each other, the right one behind."""
    t = Tree(6, (1.0, 1.0, 1.0), far)
    t.trunk([(0, 0, 0, .21), (-.02, .02, 1.2, .185), (-.06, 0, 2.0, .15), (-.30, -.04, 3.0, .095), (-.36, -.02, 4.2, .05), (-.34, 0, 4.75, .02)], roots=5, seed=6)
    t.trunk([(-.02, 0, 1.75, .11), (.26, .05, 2.4, .10), (.44, .08, 3.2, .065), (.46, .06, 4.1, .02)], roots=0, sides=7, seed=61)
    kw = dict(lift=0, droop=46, snow=.76)
    t.tier(1.10, [(14, 1.52), (84, 1.30, .06), (156, 1.48, -.04), (228, 1.54, .04), (300, 1.40)], .45, k=0, **kw)
    t.tier(1.56, [(48, 1.34), (120, 1.22, .05), (190, 1.38, -.03), (264, 1.28, .04), (336, 1.36)], .46, k=0, **kw)
    # the left crown, the taller
    t.tier(2.08, [(118, 1.02), (172, 1.14, .05), (228, 1.06, -.03), (282, .84, .06)], .43, k=0, **kw)
    t.tier(2.66, [(84, .76), (150, .98, .05), (214, 1.04, -.04), (278, .84, .04)], .48, k=0, **kw)
    t.tier(3.22, [(110, .78), (184, .86, .04), (256, .76)], .51, k=0, **kw)
    t.tier(3.76, [(60, .52), (152, .60, .04), (236, .56, -.02), (322, .50, .03)], .54, k=0, **kw)
    t.tier(4.28, [(0, .27), (120, .29, .02), (240, .28)], .57, k=0, **kw)
    t.spire(4.52, 5.0, .145, n=5, snow=.6, k=0)
    # the right crown, shorter and leaning away
    t.tier(2.14, [(338, 1.02), (32, .98, .05), (72, .72, .10), (300, .74, .06)], .43, k=1, **kw)
    t.tier(2.60, [(0, .92), (56, .78, .05), (310, .80, -.03), (110, .44, .05)], .46, k=1, **kw)
    t.tier(3.12, [(24, .68), (96, .50, .03), (318, .70, .04)], .52, k=1, **kw)
    t.tier(3.58, [(50, .42), (170, .36, .02), (290, .42)], .56, k=1, **kw)
    t.spire(3.86, 4.3, .135, n=4, snow=.6, k=1, lean=(.03, 0))
    return t


def pine7(far):
    """Wind-swept, off a ridge: the trunk bows to +X, long boughs stream that way, only stubs and snapped limbs face the wind."""
    t = Tree(7, (.96, 1.0, .98), far)
    t.trunk([(0, 0, 0, .20), (.02, .02, .9, .17), (.14, .03, 1.9, .14), (.38, .02, 2.9, .10), (.74, 0, 3.8, .06), (1.02, 0, 4.35, .025)], roots=5, flare=1.1, seed=7)
    for z, az, l in ((1.05, 176, .36), (1.62, 200, .30), (2.18, 164, .34), (2.75, 190, .22)): t.limb(z, az, l, .036, rise=.05)
    kw = dict(droop=34, snow=.70)
    t.tier(1.24, [(4, 1.62), (46, 1.20, .05), (318, 1.28, -.04)], .33, lift=0, **kw)
    t.tier(1.36, [(98, .74), (262, .80, .04), (150, .42, .1)], .42, lift=-6, **kw)
    t.tier(1.74, [(342, 1.58), (24, 1.50, .06), (72, .90, .02), (292, .92, .04)], .34, lift=4, **kw)
    t.tier(2.20, [(8, 1.46), (50, 1.06, .05), (316, 1.12, -.03), (248, .56, .05)], .38, lift=6, **kw)
    t.tier(2.66, [(346, 1.24), (28, 1.14, .05), (84, .62), (282, .66, .03)], .41, lift=6, **kw)
    t.tier(3.08, [(6, 1.02), (54, .70, .04), (310, .74, -.02), (180, .40, .03)], .45, lift=4, **kw)
    t.tier(3.46, [(350, .78), (34, .66, .03), (90, .42), (278, .46, .02)], .46, lift=0, **kw)
    t.tier(3.80, [(8, .56), (66, .38, .02), (304, .40)], .52, lift=-4, **kw)
    t.tier(4.08, [(345, .36), (60, .27), (290, .26, .02)], .54, lift=-8, **kw)
    t.spire(4.22, 4.7, .13, n=4, snow=.5, lean=(.20, 0))
    return t


def pine8(far):
    """Squat, half buried in snow: boughs pressed down against each other under deep pillows, the tip bent over by its load."""
    t = Tree(8, (.95, 1.0, 1.0), far)
    t.trunk([(0, 0, 0, .24), (.02, 0, .8, .20), (-.02, .03, 1.8, .12), (.05, .02, 2.8, .045)], roots=5, flare=.9, seed=8)
    kw = dict(droop=42, snow=.90)
    t.tier(1.06, [(16, 1.62), (78, 1.48, .05), (138, 1.66, -.03), (202, 1.50, .04), (262, 1.64), (324, 1.52, .05)], .44, lift=6, load=.13, **kw)
    t.tier(1.44, [(44, 1.24), (108, 1.30, .04), (170, 1.20, -.03), (230, 1.32, .03), (296, 1.24)], .52, lift=0, load=.13, **kw)
    t.tier(1.84, [(12, .98), (82, 1.04, .04), (150, .96, -.02), (218, 1.06, .03), (292, 1.00)], .56, lift=-4, load=.12, **kw)
    t.tier(2.22, [(48, .74), (124, .78, .03), (200, .70), (276, .76, .04), (345, .66)], .58, lift=-8, load=.105, **kw)
    t.tier(2.56, [(10, .46), (100, .50, .03), (190, .45), (280, .48, .02)], .62, lift=-12, load=.08, **kw)
    t.spire(2.80, 3.26, .20, n=5, snow=.85, load=.05, lean=(.15, .05))
    return t


def young(far):
    """A sapling: a thin stem, few boughs that still reach upward, a leader too long for it."""
    t = Tree(9, (1.12, 1.12, .98), far)
    t.trunk([(0, 0, 0, .05), (.02, .01, .5, .042), (-.01, .02, 1.2, .026), (.01, 0, 1.75, .01)], roots=3, sides=6, flare=.6, seed=9)
    kw = dict(lift=16, droop=46, load=.032)
    t.tier(.46, [(24, .52), (108, .46, .04), (188, .56, -.02), (272, .48, .03), (330, .40, .06)], .42, snow=.55, tips=3, **kw)
    t.tier(.66, [(60, .44), (150, .48, .03), (232, .40), (318, .46, .04)], .43, snow=.7, tips=3, **kw)
    t.tier(.96, [(10, .34), (100, .30, .03), (196, .36), (284, .31, .02)], .45, snow=0, tips=2, **kw)
    t.tier(1.22, [(55, .23), (170, .25, .02), (290, .22)], .48, snow=.7, tips=2, **kw)
    t.tier(1.42, [(0, .14), (130, .15, .02), (240, .13)], .52, snow=0, tips=2, **kw)
    t.spire(1.56, 2.0, .06, n=4, snow=.35, load=.015)
    return t


def yard2(far=False):
    """For the yard, to be felled: a stout, shaggy pine, its lowest boughs well above the axe. The trunk is bare from BOLE's foot to its top."""
    t = Tree(12, (1.0, 1.02, .95), far)
    t.trunk([(0, 0, 0, .22), (.01, .01, 1.0, .20), (.0, .0, 1.6, .18), (-.04, .03, 3.0, .11), (.02, 0, 4.4, .03)], sides=11, roots=5, flare=1.0, seed=12)
    kw = dict(lift=6, droop=32, snow=.78, load=.055)
    t.tier(2.36, [(28, 1.44), (96, 1.26, .05), (164, 1.50, -.02), (236, 1.32, .04), (306, 1.46)], .45, **kw)
    t.tier(2.72, [(62, 1.24, .04), (134, 1.34), (204, 1.20, .05), (272, 1.32, -.02), (344, 1.22, .03)], .47, **kw)
    t.tier(3.08, [(16, 1.06), (98, 1.00, .04), (174, 1.08, -.03), (252, .96, .04), (322, .84)], .50, **kw)
    t.tier(3.44, [(54, .82), (142, .88, .03), (226, .78, -.02), (304, .84, .03)], .53, **kw)
    t.tier(3.78, [(8, .58, .03), (100, .62), (192, .56, .03), (284, .60)], .56, **kw)
    t.tier(4.10, [(50, .38), (170, .40, .03), (290, .37)], .60, **kw)
    t.spire(4.30, 4.78, .18, n=5, snow=.55, lean=(.06, .02))
    return t


MODELS = [('Tree_pine2', 5.9, pine2), ('Tree_pine3', 3.8, pine3), ('Tree_pine4', 5.6, pine4), ('Tree_pine5', 4.6, pine5),
          ('Tree_pine6', 5.0, pine6), ('Tree_pine7', 4.7, pine7), ('Tree_pine8', 3.3, pine8), ('Tree_young', 2.0, young)]
