"""
Clay rock: cliffs and boulders carved in blocks, with ledges, dark joints between the blocks and snow lying only where it is level enough
to lie. Used by build_falls.py (Maplewood Falls' mountain, the fishing village's cliffs) and build_river.py (the town's cliff and river).
Everything takes arrays in metres and gives a distance, negative inside, like clay_kit.py.
"""
from clay_shop import *
ROCK, ROCKD, ROCKL, SNOWC, SNOWB = 0x747886, 0x474A58, 0x9196A2, 0xF1F4F9, 0xC4D2E6
def h3(i, j, k, s): v = np.sin(i * 127.1 + j * 311.7 + k * 74.7 + s * 19.19) * 43758.5453; return v - np.floor(v)
def cells(x, y, z, size, seed=0):
    """Blocks: (0 at a joint .. 1 well inside a block, the block's own number 0..1)."""
    p = [np.asarray(v, float) / s for v, s in zip((x, y, z), size)]; c = [np.floor(v) for v in p]
    f1 = np.full(p[0].shape, 1e9); f2 = f1.copy(); r = np.zeros(p[0].shape)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for e in (-1, 0, 1):
                i, j, k = c[0] + a, c[1] + b, c[2] + e
                d = (i + .15 + .7 * h3(i, j, k, seed) - p[0]) ** 2 + (j + .15 + .7 * h3(i, j, k, seed + 1) - p[1]) ** 2 + (k + .15 + .7 * h3(i, j, k, seed + 2) - p[2]) ** 2
                m = d < f1; f2 = np.where(m, f1, np.minimum(f2, d)); r = np.where(m, h3(i, j, k, seed + 3), r); f1 = np.where(m, d, f1)
    return np.clip((np.sqrt(f2) - np.sqrt(f1)) / .22, 0, 1), r
def carve(x, y, z, size, amp, groove, seed=0):   # what to add to a distance so its face stands in blocks
    w = .18 * size[0] * noise(x, y, z, 1.7 / size[0]); e, r = cells(x + w, y - w, z + .5 * w, size, seed)
    return amp * (1 - 2 * r) * ss(e, 0, .8) + groove * (1 - ss(e, 0, .75))
def rocky(f, e, snow=.62, line=None, warm=0, seed=0, size=(6, 6, 4)):
    """The colour of rock f(x, y, z): snow where it faces up enough, blue at the snow's edge, each block its own tone. line(x, y, z): more (+) or less snow."""
    def c(x, y, z):
        gx, gy, gz = (f(x + e, y, z) - f(x - e, y, z)), (f(x, y + e, z) - f(x, y - e, z)), (f(x, y, z + e) - f(x, y, z - e))
        up = gz / np.maximum(np.sqrt(gx * gx + gy * gy + gz * gz), 1e-9) + (line(x, y, z) if line else 0) + .06 * noise(x, y, z, 1.2 / e)
        j, r = cells(x, y, z, size, seed); q = mix(mix(paint(len(x), ROCK), ROCKD, .75 * ss(r, .45, 1)), ROCKL, .6 * ss(r, .4, 0)); q = mix(q, ROCKD, .55 * (1 - ss(j, 0, .5)))
        q = mix(q, 0x7A6A5E, warm * ss(noise(x, y, z, .7 / e), 0, 1)); s = ss(up, snow - .07, snow + .07)
        return mix(mix(q, SNOWB, s), SNOWC, ss(up, snow + .02, snow + .2))
    return c
def boulders(c, spots, seed=0, snow=.55, k=.06):
    """Round-shouldered rocks: (x, y, z of its middle, radius[, squash])."""
    for i, q in enumerate(spots):
        X, Y, Z, r = q[:4]; sq = q[4] if len(q) > 4 else .72; a = 1 + .25 * (h3(i, seed, 1, 3) - .5); b = 1 + .3 * (h3(i, seed, 2, 3) - .5)
        cap = lambda x, y, z, X=X, Y=Y, Z=Z, r=r, sq=sq, i=i: ss((z - Z) / (r * sq) + .22 * noise(x + i * 5, y, z * 0, 1.6 / r) - .12 * np.hypot(x - X, y - Y) / r, snow - .28, snow - .16)   # one smooth cap of snow, not flecks
        f = lambda x, y, z, X=X, Y=Y, Z=Z, r=r, a=a, b=b, sq=sq, i=i, cap=cap: (lambda s: ell(x, y, z, (X, Y, Z), (r * a, r * b, r * sq)) + (1 - s) * carve(x + i * 7, y, z, (r * .9, r * .9, r * .7), r * .09, r * .07, seed + i) - .07 * r * s)(cap(x, y, z))
        c.P(f, lambda x, y, z, f=f, r=r, i=i, cap=cap: mix(rocky(f, r * .08, 9, seed=seed + i, size=(r * .9,) * 3, warm=.3)(x, y, z), SNOWC, cap(x, y, z)), (X - r * 1.35, X + r * 1.35, Y - r * 1.35, Y + r * 1.35, Z - r * 1.0, Z + r * 1.0), k * r)
def cliff(u, v, z, top, foot=0.0, lean=.16, steps=3, amp=1.0, seed=0):
    """A cliff: u runs along it, v goes into the rock (0 its foot line), z up; `top` its height. Steps back in ledges, breaks into tall blocks."""
    t = (z - foot) / np.maximum(top - foot, .1); s = t * steps + .35 * np.sin(u * .09 / amp + seed) + .2 * np.sin(u * .23 / amp); st = np.floor(s) + ss(s - np.floor(s), .72, 1.0)
    H = top - foot; back = lean * H * (st / steps + .25 * t) + amp * (1.5 * np.sin(u * .13 / amp + seed) + .9 * np.sin(u * .31 / amp + 2 * seed))   # buttresses and bays
    d = (back - v) * .8 + carve(u, v, z, (4.6 * amp, 4.0 * amp, 7.5 * amp), .85 * amp, .55 * amp, seed) + .35 * carve(u, v, z, (1.9 * amp, 1.9 * amp, 1.5 * amp), .5 * amp, .5 * amp, seed + 9)
    return smax(d, (z - top - .5 * amp * noise(u, v, z * 0, .22 / amp)) * .8, 1.1 * amp)
def curtain(name, pts, w0, w1, ropes=9, rows=26, seed=0, out=.28):
    """Falling water: ropes of clay side by side down the line pts (3D, top to bottom), w0 wide at the lip, w1 at the foot. UV v runs down it in
    metres / 6, u across; run_water.gdshaderinc pours it."""
    P = curve(pts, max(2, rows // max(1, len(pts) - 1))); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); nc = ropes * 6
    T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; side = np.array([1.0, 0, 0]); V, Fc, uv = [], [], []
    for i in range(len(P)):
        t = i / (len(P) - 1); w = w0 + (w1 - w0) * t; N = np.cross(side, T[i]); N /= np.linalg.norm(N); N = -N if N[1] > 0 or (abs(N[1]) < .05 and N[2] < 0) else N
        for j in range(nc + 1):
            u = j / nc; a = u * ropes + .35 * math.sin(t * 5 + u * 7 + seed); r = w / ropes * out * (abs(math.sin(math.pi * a)) ** .7) * (1 + .5 * math.sin(2.7 * math.floor(a) + seed)) * min(1, .35 + t * 4)
            edge = -w * .06 * (abs(2 * u - 1) ** 6); V.append(tuple(P[i] + side * (u - .5) * w * (1 + .04 * math.sin(t * 9 + seed + (6 if u > .5 else 0))) + N * (r + edge))); uv.append((u * w / 6, L[i] / 6))
    for i in range(len(P) - 1):
        for j in range(nc): a = i * (nc + 1) + j; Fc.append((a, a + nc + 1, a + nc + 2, a + 1))
    return uved(name, V, Fc, uv)
def uved(name, V, Fc, uv):
    o = mesh_of(name, V, Fc); l = o.data.uv_layers.new(name='UVMap'); [setattr(l.data[i], 'uv', uv[lp.vertex_index]) for i, lp in enumerate(o.data.loops)]; o.data.shade_smooth(); return o
def ribbon(name, P, w, cols=6):
    """Flowing water lying along P (3D points), w wide (a number or one per point). UV v = metres / 6 downstream, u 0..1 across."""
    P = np.asarray(P, float); T = np.gradient(P[:, :2], axis=0); T /= np.maximum(np.linalg.norm(T, axis=1), 1e-9)[:, None]; N = np.stack([-T[:, 1], T[:, 0]], 1); W = np.broadcast_to(w, len(P))
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); V, Fc, uv = [], [], []
    for i in range(len(P)):
        for j in range(cols + 1): q = P[i, :2] + N[i] * (.5 - j / cols) * W[i]; V.append((q[0], q[1], P[i, 2])); uv.append((j / cols, L[i] / 6))
    for i in range(len(P) - 1):
        for j in range(cols): a = i * (cols + 1) + j; Fc.append((a, a + 1, a + cols + 2, a + cols + 1))
    o = uved(name, V, Fc, uv)
    if o.data.polygons[0].normal.z < 0: o.data.flip_normals()
    return o
def disc(name, c, r, n=40):   # still water: no flow in it (UV 0)
    V = [tuple(c)] + [(c[0] + r[0] * math.cos(k * tau / n), c[1] + r[1] * math.sin(k * tau / n), c[2]) for k in range(n)]
    return uved(name, V, [(0, 1 + k, 1 + (k + 1) % n) for k in range(n)], [(0, 0)] * (n + 1))
def looks(o, name, h): o.data.materials.clear(); o.data.materials.append(bpy.data.materials.get(name) or principled(name, h, .2)[0]); return o
def cut(o, tris):   # thin a dense mesh to about this many triangles
    only(o); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tris / 2 / len(o.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d'); return o
def crumbs(o, least=40, above=1e9):   # drop the chips the carving leaves in the air: pieces under `least` triangles, and any small one wholly over height `above`
    import bmesh
    bm = bmesh.new(); bm.from_mesh(o.data); seen, bad = set(), []
    for f in bm.faces:
        if f in seen: continue
        seen.add(f); piece = [f]
        for q in piece:
            for v in q.verts:
                for g in v.link_faces:
                    if g not in seen: seen.add(g); piece.append(g)
        if len(piece) < 1000 and (len(piece) < least or min(v.co.z for q in piece for v in q.verts) > above): bad += piece
    bmesh.ops.delete(bm, geom=bad, context='FACES'); bm.to_mesh(o.data); bm.free(); print('crumbs', o.name, len(bad)); return o
