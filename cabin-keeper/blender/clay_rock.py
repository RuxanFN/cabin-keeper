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
def stone_look(f, cut, e, snow=.60, line=None, wet=None):
    """The colour of hewn rock: f(x, y, z) its distance, cut(x, y, z) -> (how deep in a hollow it lies 0..1, its flat face's number -1..1), so the paint follows the shape (hew.py).
    The close surface (chips, cracks) is build_cliff_rock.py's tile, laid on by the game. line: more (+) or less snow. wet: 0..1, darkened by spray."""
    def c(x, y, z):
        gx, gy, gz = (f(x + e, y, z) - f(x - e, y, z)), (f(x, y + e, z) - f(x, y - e, z)), (f(x, y, z + e) - f(x, y, z - e)); up = gz / np.maximum(np.sqrt(gx * gx + gy * gy + gz * gz), 1e-9)
        near, r = cut(x, y, z); q = mix(mix(paint(len(x), 0x7C7E88), 0x5E606C, .7 * ss(r, 0, 1)), 0x9A9AA0, .6 * ss(r, 0, -1)); bed = soft_noise(x * .05, y * .05, z * .55 + .5 * soft_noise(x * .12, y * .12, z * .1))   # beds running through all the blocks
        q = mix(q, 0x8B7F74, .45 * ss(bed, .1, .9)); q = mix(q, 0x55596A, .35 * ss(-bed, .2, .9)); q = mix(q, 0x3E404C, .6 * near); q = q * (1 + .10 * np.clip(up, -1, 0) + .05 * soft_noise(x * .9, y * .9, z * .9))[:, None]
        if wet is not None: q = mix(q, 0x3F4552, .6 * wet(x, y, z))
        up = up + (line(x, y, z) if line else 0) + .05 * soft_noise(x * 1.1, y * 1.1, z * 1.1) + .03 * soft_noise(x * 3.3, y * 3.3, z * 3.3); return mix(mix(q, SNOWB, ss(up, snow - .03, snow + .03)), SNOWC, ss(up, snow + .01, snow + .10))
    return c
def rocky(f, e, snow=.62, line=None, warm=0, seed=0, size=(6, 6, 4)):
    """The colour of rock f(x, y, z): snow where it faces up enough, blue at the snow's edge, each block its own tone. line(x, y, z): more (+) or less snow."""
    def c(x, y, z):
        gx, gy, gz = (f(x + e, y, z) - f(x - e, y, z)), (f(x, y + e, z) - f(x, y - e, z)), (f(x, y, z + e) - f(x, y, z - e))
        up = gz / np.maximum(np.sqrt(gx * gx + gy * gy + gz * gz), 1e-9) + (line(x, y, z) if line else 0) + .06 * noise(x, y, z, 1.2 / e)
        j, r = cells(x, y, z, size, seed); q = mix(mix(paint(len(x), ROCK), ROCKD, .75 * ss(r, .45, 1)), ROCKL, .6 * ss(r, .4, 0)); g = min(size) / 1.6; q = q * stone_tone_(x / g, y / g, z / g * 1.8, 1.25)[:, None]; q = mix(q, ROCKD, .55 * (1 - ss(j, 0, .5)))
        q = mix(q, 0x7A6A5E, warm * ss(noise(x, y, z, .7 / e), 0, 1)); s = ss(up, snow - .07, snow + .07)
        return mix(mix(q, SNOWB, s), SNOWC, ss(up, snow + .02, snow + .2))
    return c
def boulders(c, spots, seed=0, snow=.55, k=.06, cuts=0):
    """Round-shouldered rocks: (x, y, z of its middle, radius[, squash]). cuts: broken flat on this many sides instead."""
    for i, q in enumerate(spots):
        X, Y, Z, r = q[:4]; sq = q[4] if len(q) > 4 else .72; a = 1 + .25 * (h3(i, seed, 1, 3) - .5); b = 1 + .3 * (h3(i, seed, 2, 3) - .5)
        cap = lambda x, y, z, X=X, Y=Y, Z=Z, r=r, sq=sq, i=i: ss((z - Z) / (r * sq) + .22 * noise(x + i * 5, y, z * 0, 1.6 / r) - .12 * np.hypot(x - X, y - Y) / r, snow - .28, snow - .16)   # one smooth cap of snow, not flecks
        f = lambda x, y, z, X=X, Y=Y, Z=Z, r=r, a=a, b=b, sq=sq, i=i, cap=cap: (lambda s: ell(x, y, z, (X, Y, Z), (r * a, r * b, r * sq)) + (1 - s) * carve(x + i * 7, y, z, (r * .9, r * .9, r * .7), r * .09, r * .07, seed + i) - .07 * r * s)(cap(x, y, z))
        if cuts:
            q_ = np.random.default_rng(seed * 100 + i); nn = q_.standard_normal((cuts, 3)); nn[:, 2] = np.abs(nn[:, 2]) * .8; nn /= np.linalg.norm(nn, axis=1)[:, None]; dd = r * q_.uniform(.62, .86, cuts) * np.sqrt(nn[:, 0] ** 2 + nn[:, 1] ** 2 + (nn[:, 2] * sq) ** 2)
            f = lambda x, y, z, X=X, Y=Y, Z=Z, r=r, a=a, b=b, sq=sq, nn=nn, dd=dd: np.maximum(ell(x, y, z, (X, Y, Z), (r * a, r * b, r * sq)), np.max([n[0] * (x - X) + n[1] * (y - Y) + n[2] * (z - Z) - d for n, d in zip(nn, dd)], 0))
            c.P(f, stone_look(f, lambda x, y, z, i=i: (x * 0, x * 0 + 2 * h3(i, seed, 5, 1) - 1), r * .12, snow + .08), (X - r * 1.35, X + r * 1.35, Y - r * 1.35, Y + r * 1.35, Z - r, Z + r), k * r); continue
        c.P(f, lambda x, y, z, f=f, r=r, i=i, cap=cap: mix(rocky(f, r * .08, 9, seed=seed + i, size=(r * .9,) * 3, warm=.3)(x, y, z), SNOWC, cap(x, y, z)), (X - r * 1.35, X + r * 1.35, Y - r * 1.35, Y + r * 1.35, Z - r * 1.0, Z + r * 1.0), k * r)
def cliff(u, v, z, top, foot=0.0, lean=.16, steps=3, amp=1.0, seed=0):
    """A cliff: u runs along it, v goes into the rock (0 its foot line), z up; `top` its height. Steps back in ledges, breaks into tall blocks."""
    t = (z - foot) / np.maximum(top - foot, .1); s = t * steps + .35 * np.sin(u * .09 / amp + seed) + .2 * np.sin(u * .23 / amp); st = np.floor(s) + ss(s - np.floor(s), .72, 1.0)
    H = top - foot; back = lean * H * (st / steps + .25 * t) + amp * (1.5 * np.sin(u * .13 / amp + seed) + .9 * np.sin(u * .31 / amp + 2 * seed))   # buttresses and bays
    d = (back - v) * .8 + carve(u, v, z, (4.6 * amp, 4.0 * amp, 7.5 * amp), .85 * amp, .55 * amp, seed) + .35 * carve(u, v, z, (1.9 * amp, 1.9 * amp, 1.5 * amp), .5 * amp, .5 * amp, seed + 9)
    return smax(d, (z - top - .5 * amp * noise(u, v, z * 0, .22 / amp)) * .8, 1.1 * amp)
def waterfall(name, pts, w0, w1, deep, strands=6, rows=56, seed=0):
    """A fall with a body to it (Christian, 2026-12-23: "make sure the water fall actual splashes the water and is not just a moving texture"): a rounded
    mass of water going over the line pts (3D, top to bottom, its first points lying in the stream), w0 wide at the lip and w1 at the foot, `deep` thick, and
    loose strands leaping off in front of it. UV: metres / 6 across and down; UV2: how far it has dropped (0..1), how far in from its edge (0..1).
    falls_water.gdshader makes it fall, bulge and tear."""
    Q = curve(pts, 12); s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]); L = np.linspace(0, s[-1], rows + 1); P = np.stack([np.interp(L, s, Q[:, k]) for k in range(3)], 1)
    T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; N = np.cross(np.array([1.0, 0, 0]), T); N *= np.where((N[:, 1] > .05) | ((np.abs(N[:, 1]) <= .05) & (N[:, 2] < 0)), -1, 1)[:, None]
    drop = np.clip((P[0, 2] - P[:, 2]) / (P[0, 2] - P[-1, 2]), 0, 1); V, Fc, uv, uv2 = [], [], [], []; W = w0 + (w1 - w0) * drop
    def sheet(mid, half, thick, out, r0, nc):   # each of these per row: its middle, half width, thickness, how far it stands off the line
        b0 = len(V)
        for i in range(r0, rows + 1):
            for j in range(nc + 1):
                a = (j / nc - .5) * pi * 1.12; x = mid[i] + math.sin(a) * half[i]; V.append(tuple(P[i] + np.array([x, 0, 0]) + N[i] * (out[i] + thick[i] * math.cos(a)))); uv.append((x / 6 + 4, L[i] / 6)); uv2.append((drop[i], 1 - abs(2 * j / nc - 1)))
        for i in range(rows - r0):
            for j in range(nc): q = b0 + i * (nc + 1) + j; Fc.append((q, q + nc + 1, q + nc + 2, q + 1))
    away = ss(drop, .02, .30); sheet(W * 0, W / 2, deep * (.12 + .88 * away), W * 0, 0, 30)
    for k in range(strands):
        h = [h3(k, seed, m, 5) for m in range(4)]; m = ((k + .5) / strands - .5) * 1.04 + .06 * (h[0] - .5); start = int(np.searchsorted(drop, .05 + .16 * h[1])); go = ss(drop, drop[start], min(1, drop[start] + .45))
        sheet(W * m * (1 + .10 * go), W * (.05 + .05 * h[2]) * (.35 + .65 * go), deep * .30 * go, deep * (.55 + (.55 + .5 * h[3]) * go) * np.sqrt(np.maximum(1 - (2 * m) ** 2 * .9, .05)), start, 6)
    o = uved(name, V, Fc, uv); l = o.data.uv_layers.new(name='Fall'); [setattr(l.data[i], 'uv', uv2[lp.vertex_index]) for i, lp in enumerate(o.data.loops)]; return o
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
