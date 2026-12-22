# The town's clay streets: the look and the building blocks. Run by build_town.py before the street, with its helpers in
# scope (bpy, bmesh, math, np, Vector, poly, put, mat); town_map.py lays the streets with them, gas_station.py its frontage.
#
# Everything is a real, soft-edged piece: kerb stones about 1 m long, pavers about 1.2 m square, paint rolled out as thin
# strips. Each kerb stone and paver wears one cell of an atlas (its lumps, thumb dents and dark creases), and the asphalt
# is one lumpy tile in world space, so no texture ever crosses a corner and none can stretch, mirror or end in a seam.
ASPH_TILE = 8.0   # metres a repeat of the asphalt, both ways: the town's roads and the mountain road (mountain_road.gd) share it
WALK_W = 2.6      # the sidewalk's back edge, out from the kerb's face
KERB_W, WALK_TOP, KERB_TOP = .2, .15, .17

# ---- textures
def _noise(n, seed):
    """Tileable noise maker for an n px square: f(scale) has features about n / scale px across, scaled to -1..1."""
    rng = np.random.default_rng(seed); q = np.fft.fftfreq(n) * n; k2 = q[:, None] ** 2 + q[None, :] ** 2
    def f(scale):
        a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * np.exp(-k2 / scale ** 2)).real; return a / (np.abs(a).max() + 1e-9)
    return rng, f
def _clay_mat(name, srgb, rough, height, m_px):
    """A material from a colour (h, w, 3), a roughness map and a height map in metres (m_px metres a pixel)."""
    h, w = height.shape
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * m_px[0]); gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * m_px[1])
    nrm = np.stack([-gx, -gy, np.ones_like(gx)], -1); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)   # rows run bottom up: row 0 is v 0
    def image(kind, rgb, data):
        im = bpy.data.images.new(name + kind, w, h, alpha=False, is_data=data)
        if data: im.colorspace_settings.name = 'Non-Color'   # before the pixels, or the exporter reads the data maps back as black
        px = np.ones((h, w, 4), np.float32); px[..., :3] = rgb
        im.pixels.foreach_set(px.ravel()); im.update(); im.file_format = 'WEBP'; im.pack(); return im
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); T = []
    for im in (image('Albedo', np.clip(srgb, 0, 1), False), image('Rough', np.clip(rough, 0, 1)[..., None].repeat(3, -1), True), image('Normal', nrm * .5 + .5, True)):
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; T.append(t)
    sep = nt.nodes.new('ShaderNodeSeparateColor'); nm = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(T[0].outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(T[1].outputs['Color'], sep.inputs['Color']); nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness'])
    nt.links.new(T[2].outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    return m
def asphalt_mat(n=2048):
    """Rolled-out blue-grey clay: broad soft lumps, finger dimples, pebbles pressed in, the hollows a little darker."""
    rng, f = _noise(n, 3); px = ASPH_TILE / n
    lump, mid, fine = f(14), f(46), f(170)
    h = lump * .010 + mid * .0045 + fine * .0009
    dents, peb = np.zeros((n, n)), np.zeros((n, n)); tone = np.zeros((n, n))
    def stamp(A, cy, cx, r, fn, val=None):   # a round mark of radius r px, wrapped round the tile's edges
        R = int(r * 2.2) + 1; yy, xx = np.mgrid[-R:R + 1, -R:R + 1]; g = fn(np.sqrt(yy * yy + xx * xx) / r)
        ix = np.ix_((np.arange(-R, R + 1) + cy) % n, (np.arange(-R, R + 1) + cx) % n); A[ix] = np.maximum(A[ix], g)
        if val is not None: tone[ix] = np.where(g > .15, val, tone[ix])
    for _ in range(420): stamp(dents, *rng.integers(0, n, 2), rng.uniform(.035, .075) / px, lambda q: np.exp(-q * q * 1.6))
    for _ in range(1500): stamp(peb, *rng.integers(0, n, 2), rng.uniform(.012, .026) / px, lambda q: np.sqrt(np.clip(1 - q * q, 0, 1)), rng.uniform(-.05, .09))
    h = h - dents * .0035 + peb * .003
    v = .475 + lump * .035 + mid * .03 + fine * .012 - dents * .035 + (peb > .15) * tone
    warm = f(5) * .5 + .5   # the clay's colour drifts between cool and warm grey
    rgb = v[..., None] * (np.array([.95, .99, 1.07]) * (1 - warm[..., None]) + np.array([1.02, 1.0, 1.0]) * warm[..., None])
    return _clay_mat('Asphalt', rgb, .86 - mid * .05 - peb * .06, h, (px, px))
def _atlas(name, n, rows, cols, size, tones, seed, dents):
    """rows x cols cells, each one soft clay piece `size` (v, u) metres: pillowed, lumpy, thumbed, its edges a dark crease."""
    rng, f = _noise(n, seed); ch, cw = n // rows, n // cols; px = (size[0] / ch, size[1] / cw)
    lump, mid, fine = f(9 * 2), f(60), f(220)
    y = (np.arange(n) % ch + .5) * px[0]; x_ = (np.arange(n) % cw + .5) * px[1]
    ey, ex = np.minimum(y, size[0] - y)[:, None], np.minimum(x_, size[1] - x_)[None, :]
    e = np.minimum(ex, ey) + mid * .006; crease = np.exp(-(np.clip(e, 0, None) / .028) ** 2); rim = np.exp(-((e - .07) / .03) ** 2)
    h = lump * .008 + mid * .003 + fine * .0008 - crease * .006
    dent = np.zeros((n, n)); tone = np.zeros((n, n, 3))
    for r in range(rows):
        for c in range(cols):
            s_ = np.s_[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]; tone[s_] = tones[(r * cols + c) % len(tones)]
            for _ in range(int(rng.integers(*dents))):   # a thumb pressed in, off the edges
                cy, cx, rr_ = rng.uniform(.25, .75) * size[0], rng.uniform(.18, .82) * size[1], rng.uniform(.035, .06)
                g = np.exp(-(((y[:ch, None] - cy) / rr_) ** 2 + ((x_[None, :cw] - cx) / (rr_ * 1.25)) ** 2)); dent[s_] = np.maximum(dent[s_], g)
    h = h - dent * .004
    shade = (1 + lump * .07 + mid * .05 + fine * .02 + rim * .05 - dent * .07) * (1 - .5 * crease)
    return _clay_mat(name, tone * shade[..., None], .84 - mid * .05 + crease * .08, h, px)
_c = lambda *hx: [np.array([(q >> 16 & 255) / 255, (q >> 8 & 255) / 255, (q & 255) / 255]) for q in hx]
# the paver atlas: its lower two rows the sidewalk's warm greys, its upper two the square's cooler, browner flags
WALK = _atlas('Sidewalk', 2048, 4, 4, (1.2, 1.2), _c(0xA39C93, 0x9B968F, 0xAAA196, 0x969189, 0x9F9A95, 0xA69B8E, 0x9A9690, 0xADA59B,
                                                     0x8C8F97, 0x9A8E82, 0x858A94, 0xA39789, 0x92908F, 0x8A8178, 0x979BA3, 0xA0917F), 9, (1, 4))
CURB = _atlas('Curb', 1024, 8, 2, (.46, 1.0), _c(0xB4AEA6, 0xABA69F, 0xBBB3A8, 0xA6A29D, 0xB0A89D, 0xB7B2AC), 21, (0, 2))
ASPH = asphalt_mat()
MORTAR = mat('SidewalkBed', 0x5E5953, .95)

# ---- pieces
def gutter(d): return -.03 * (1 - np.clip(np.asarray(d, float) / .6, 0, 1)) ** 2   # the road dips a little into the kerb (d: metres in from it)
class Clay:
    """Soft pieces gathered into one mesh. Points are plan (x east, z south) and a height above `base(x, z)`, which out()
    works out for them all at once."""
    def __init__(self): self.P, self.N, self.F, self.U = [], [], [], []
    def grid(self, rows, nrm, uv, closed=False):
        """A sheet from rows of (x, z, h) with their normals and UVs; its faces turn to agree with the normals."""
        b, m = len(self.P), len(rows[0])
        for r, n_, u in zip(rows, nrm, uv): self.P += r; self.N += n_; self.U += u
        for i in range(len(rows) - 1):
            for j in range(m - 1): self._face([b + i * m + j, b + (i + 1) * m + j, b + (i + 1) * m + j + 1, b + i * m + j + 1])
    def _face(self, f):
        p = [np.array(self.P[k]) for k in f]; q = np.zeros(3)   # Newell, in (x, z, h): a plan view, so up is +h with z flipped
        for a, c in zip(p, p[1:] + p[:1]):
            a, c = (a[0], -a[1], a[2]), (c[0], -c[1], c[2]); q += ((a[1] - c[1]) * (a[2] + c[2]), (a[2] - c[2]) * (a[0] + c[0]), (a[0] - c[0]) * (a[1] + c[1]))
        if np.linalg.norm(q) < 1e-9: return
        n = sum(np.array(self.N[k]) for k in f); self.F.append(f if q[0] * n[0] - q[1] * n[1] + q[2] * n[2] >= 0 else f[::-1])
    def paver(self, pts, top, cell, rings, turn=None, small=False):
        """A soft-edged piece over the outline pts (x, z), its top at `top`: rings are (inset, drop, how far its normal
        leans out). False if the outline is too small for them (small: an iron bar, not a slip of paving to leave out)."""
        for near in (.004,) if small else (.05, .1, .16, .25, .4):   # a side too short for the soft edge (a tight bend, a trimmed corner) is cut off
            P = _tidy(pts, near, .0005 if small else .03); R = [None] if P is None else [_inset(P, i) for i, _, _ in rings]
            if all(r is not None for r in R): break
        else: return False
        c = R[-1].mean(0); a = turn if turn is not None else 0.0; ax = np.array([[math.cos(a), math.sin(a)], [-math.sin(a), math.cos(a)]])
        L = (R[0] - c) @ ax.T; half = np.abs(L).max(0) + 1e-6; T = (R[-1] - c) @ ax.T / half
        s = 1 / np.abs(L / half).max(1)      # every outline point goes out to its cell's dark border, however the piece is cut
        b, n = len(self.P), len(P)
        E = np.roll(P, -1, 0) - P; E /= np.linalg.norm(E, axis=1)[:, None]; O = np.stack([E[:, 1], -E[:, 0]], 1); O = O + np.roll(O, 1, 0); O /= np.linalg.norm(O, axis=1)[:, None] + 1e-9
        for k, (r, (i, dz, lean)) in enumerate(zip(R, rings)):
            t = 1 if len(rings) == 1 else k / (len(rings) - 1)
            for j in range(n):
                q = (L[j] / half * s[j]) * (1 - t) + T[j] * s[j] * t; self.P.append((r[j][0], r[j][1], top + dz))
                self.N.append((O[j][0] * lean, O[j][1] * lean, math.sqrt(1 - lean * lean)))
                self.U.append(((cell[1] + .5 + .5 * q[0]) / cell[3], (cell[0] + .5 + .5 * q[1]) / cell[2]) if cell else (0, 0))
        for k in range(len(rings) - 1):
            for j in range(n): self._face([b + k * n + j, b + (k + 1) * n + j, b + (k + 1) * n + (j + 1) % n, b + k * n + (j + 1) % n])
        self._face([b + (len(rings) - 1) * n + j for j in range(n)]); return True
    def out(self, name, m, root, base=None, to=None):
        if not self.F: return None
        P = np.array(self.P, float); N = np.array(self.N, float)
        if base is not None: P[:, 2] += base(P[:, 0], P[:, 1])
        V = np.stack([P[:, 0], -P[:, 1], P[:, 2]], 1); N = np.stack([N[:, 0], -N[:, 1], N[:, 2]], 1)
        if to is not None: V, N = to(V, N)
        o = poly(name, [tuple(q) for q in V], [tuple(f) for f in self.F], m); me_ = o.data
        uvl = me_.uv_layers.new(name='UVMap'); idx = np.empty(len(me_.loops), int); me_.loops.foreach_get('vertex_index', idx)
        uvl.data.foreach_set('uv', np.array(self.U, np.float32)[idx].ravel())
        me_.polygons.foreach_set('use_smooth', np.ones(len(me_.polygons), bool)); me_.normals_split_custom_set_from_vertices([tuple(q) for q in N])
        return put(o, root)
def _area(P): return .5 * float(np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1]))
def _tidy(pts, near, least):
    """The outline counter-clockwise in (x, z) with doubled and in-line points dropped, or None if nothing is left of it."""
    P = [np.array(p, float) for p in pts]; go = True
    while go and len(P) > 2:
        go = False
        for k in range(len(P)):
            a, b, c = P[k - 1], P[k], P[(k + 1) % len(P)]; u, w = b - a, c - b; lu, lw = np.linalg.norm(u), np.linalg.norm(w)
            if lu < near or lw < 1e-6 or (u @ w) / (lu * lw) > .99985 or (u @ w) / (lu * lw) < -.97: P.pop(k); go = True; break
    if len(P) < 3: return None
    P = np.array(P); A = _area(P)
    return None if abs(A) < least else P if A > 0 else P[::-1]
def _inset(P, d):
    """P (counter-clockwise) moved in by d on every side, or None if a side turns round (no room)."""
    E = np.roll(P, -1, 0) - P; L = np.linalg.norm(E, axis=1); E = E / L[:, None]; I = np.stack([-E[:, 1], E[:, 0]], 1)
    I0, E0 = np.roll(I, 1, 0), np.roll(E, 1, 0); k = 1 + (I0 * I).sum(1)
    Q = P + (I0 + I) * (d / np.maximum(k, .12))[:, None]; F = np.roll(Q, -1, 0) - Q
    return None if ((F * E).sum(1) <= 0).any() else Q
def clip_convex(P, C):
    """The part of outline P inside the convex outline C (lists of (x, z))."""
    C = np.array(C, float); C = C if _area(C) > 0 else C[::-1]; out = [np.array(p, float) for p in P]
    for a, b in zip(C, np.roll(C, -1, 0)):
        n = np.array([-(b - a)[1], (b - a)[0]]); src, out = out, []
        for p, q in zip(src, src[1:] + src[:1]):
            dp, dq = (p - a) @ n, (q - a) @ n
            if dp >= 0: out.append(p)
            if (dp > 0) != (dq > 0) and dp != dq: out.append(p + (q - p) * dp / (dp - dq))
        if not out: return []
    return out
PAVER = ((.006, -.075, .95), (.009, -.024, .85), (.024, -.007, .5), (.055, 0, .06))   # soft shoulders, sunk into the bed
PAINT_EDGE = ((0, -.002, .8), (.016, .009, .15))                                            # rolled flat and stuck on
KPROF = ((0, -.10, -1, 0), (0, .115, -1, .1), (.013, .148, -.8, .6), (.045, .168, -.25, .97), (.1, KERB_TOP, 0, 1), (.158, .168, .25, .97), (.19, .148, .8, .6), (KERB_W, .1, 1, .1))
def kerb_stones(M, run, spans, rng, dz=0.0, length=1.0):
    """Kerb stones along a run (points, outward normals, arc lengths) over the arc spans: rounded all round, a joint between."""
    Q, Nn, S = run; arc = np.concatenate([[0], np.cumsum([math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(KPROF, KPROF[1:])])]); arc /= arc[-1]
    for a, b in spans:
        k = max(1, int(round((b - a) / length))); cuts = np.linspace(a, b, k + 1); cuts[1:-1] += rng.uniform(-.09, .09, k - 1) * min(1.0, (b - a) / k)
        for s0, s1 in zip(cuts, cuts[1:]):
            s0, s1 = s0 + .005, s1 - .005; cell = (int(rng.integers(8)), int(rng.integers(2))); lift = rng.uniform(-.004, .004) + dz
            na, nb = (_at(Q * 0 + Nn, S, s) for s in (s0, s1)); bend = math.acos(max(-1, min(1, na @ nb / (np.linalg.norm(na) * np.linalg.norm(nb) + 1e-9))))
            inner = list(np.linspace(s0 + .03, s1 - .03, 2 + int(math.ceil(max(bend / .16, 1.0)))))
            rows, nrm, uvs = [], [], []
            for s, shr, end in [(s0, .022, -1), (s0 + .008, .007, -.6)] + [(s, 0, 0) for s in inner] + [(s1 - .008, .007, .6), (s1, .022, 1)]:
                p = _at(Q, S, s); n = _at(Nn, S, s); n = n / np.linalg.norm(n); t = np.array([n[1], -n[0]]); t = t if t @ (_at(Q, S, s1) - _at(Q, S, s0)) > 0 else -t
                r, m_ = [], []
                for (d, h, no, nu) in KPROF:
                    d2 = min(max(d, shr), KERB_W - shr); h2 = min(h, KERB_TOP - shr) if h > 0 else h
                    r.append((p[0] + n[0] * d2, p[1] + n[1] * d2, h2 + lift)); f = 1 - abs(end); v = np.array([n[0] * no * f + t[0] * end, n[1] * no * f + t[1] * end, nu * f + .001]); m_.append(tuple(v / np.linalg.norm(v)))
                u = (cell[1] + (s - s0) / (s1 - s0)) / 2; rows.append(r); nrm.append(m_); uvs.append([(u, (cell[0] + .02 + .96 * q) / 8) for q in arc])
            M.grid(rows, nrm, uvs)
            b0 = len(M.P)   # the two ends
            for r, n_, u in ((rows[0], nrm[0], uvs[0]), (rows[-1], nrm[-1], uvs[-1])):
                M.P += r; M.N += n_; M.U += u; M._face(list(range(b0, b0 + len(r)))); b0 = len(M.P)
def _at(A, S, s): return np.array([np.interp(s, S, A[:, 0]), np.interp(s, S, A[:, 1])])
def pavers(M, run, D, spans, rng, first=KERB_W, cells=(0, 2)):
    """The sidewalk along a run: columns about 1.2 m wide, square to the kerb and fanning round its corners, two pavers
    deep, each cut back to D (how far out the walk reaches at each of the run's points). Returns how many had no room."""
    Q, Nn, S = run; lost = 0; col0 = 0
    for a, b in spans:
        k = max(1, int(round((b - a) / 1.2))); cuts = np.linspace(a, b, k + 1)
        for s0, s1 in zip(cuts, cuts[1:]):
            ss_ = np.concatenate([[s0], S[(S > s0 + .02) & (S < s1 - .02)], [s1]]); q = np.array([_at(Q, S, s) for s in ss_]); n = np.array([_at(Nn, S, s) for s in ss_])
            n /= np.linalg.norm(n, axis=1)[:, None]; far = np.interp(ss_, S, D); top = float(far.max())
            mid_ = (first + WALK_W) / 2 + rng.uniform(-.05, .05); rows = [(first, mid_), (mid_, top)] if top > mid_ + .35 else [(first, top)]
            t = q[-1] - q[0]; turn = math.atan2(t[1], t[0])
            for r0, r1 in rows:
                lo, hi = np.minimum(r0, np.maximum(far, first)), np.minimum(r1, np.maximum(far, first))
                pts = list(q + n * lo[:, None]) + list((q + n * hi[:, None])[::-1]); cell = (int(rng.integers(*cells)), int(rng.integers(4)), 4, 4)
                if not M.paver(pts, WALK_TOP + rng.uniform(-.003, .003), cell, PAVER, turn): lost += 1
    return lost
def bed(M, run, D, spans, extra=.05):
    """The mortar under a run's stones and pavers, from just inside the kerb's face (it fills the stones' joints) out past the walk, closed down into the ground."""
    Q, Nn, S = run
    for a, b in spans:
        k = np.where((S >= a - 1e-6) & (S <= b + 1e-6))[0]; rows, nrm, uv = [], [], []
        for i in k:
            n = Nn[i]; p = Q[i]; far = max(D[i], KERB_W - .04) + (extra if D[i] > KERB_W else 0)
            rows.append([(p[0] + n[0] * d, p[1] + n[1] * d, h) for d, h in ((.03, -.1), (.03, WALK_TOP - .028), (far, WALK_TOP - .028), (far, -.1))])
            nrm.append([(-n[0], -n[1], .01), (0, 0, 1), (0, 0, 1), (n[0], n[1], .01)]); uv.append([(0, 0)] * 4)
        if len(k) > 1: M.grid(rows, nrm, uv)
def flags(M, outline, rng, row=(.5, .72), wide=(.55, 1.05), grow=.0):
    """Hand-cut flagstones over a convex outline: staggered rows, trimmed to its edge."""
    C = np.array(outline); x0, z0 = C.min(0); x1, z1 = C.max(0); z = z0; lost = 0
    while z < z1 - .02:
        h = rng.uniform(*row); h = z1 - z if z1 - z - h < .35 else h; xx = x0 - rng.uniform(0, .6)
        while xx < x1:
            w = rng.uniform(*wide); w = x1 - xx if x1 - xx - w < .4 else w
            P = clip_convex([(xx, z), (xx + w, z), (xx + w, z + h), (xx, z + h)], C)
            if len(P) > 2 and not M.paver(P, WALK_TOP + rng.uniform(-.004, .004), (int(rng.integers(2, 4)), int(rng.integers(4)), 4, 4), PAVER): lost += 1
            xx += w
        z += h
    return lost
def paint_strip(M, C, Nn, hw):
    """A strip of paint along centre points C with side normals Nn, hw m either side: thin rolled clay, its edges pressed down."""
    C, Nn = np.array(C, float), np.array(Nn, float); e = min(.014, hw * .4)
    T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    C = np.vstack([C[:1], C[:1] + T[:1] * e, C[1:-1], C[-1:] - T[-1:] * e, C[-1:]]); Nn = np.vstack([Nn[:1], Nn, Nn[-1:]])
    L = [-hw, -hw + e] + list(np.linspace(-hw + e, hw - e, 2 + int((2 * hw - .01) / .3))[1:-1]) + [hw - e, hw]; rows, nrm, uv = [], [], []
    for i, (c, n) in enumerate(zip(C, Nn)):
        tip = i in (0, len(C) - 1); rows.append([(c[0] + n[0] * l, c[1] + n[1] * l, -.002 if tip or abs(abs(l) - hw) < 1e-9 else .01) for l in L])
        nrm.append([(0, 0, 1) for l in L]); uv.append([(0, 0)] * len(L))
    M.grid(rows, nrm, uv)
