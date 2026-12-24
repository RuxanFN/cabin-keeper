"""The snow along the two rivers you walk by (Christian, 2026-12-24: "the river snow is still not being affected like normal snow and i can clip
through it, its also levitating"). The clay banks (build_river.py, build_village_cliffs.py VRiver) are thin shelves over a dug bed. This lays one
sheet of ordinary snow over them, from the ice's edge out into the ground beyond, and what you stand on is that same sheet. The village's
footbridges rest in it.
Writes assets/models/river_snow.glb: Village (the road's space) and Town (the town's), each RiverBank<n> (HillSnow, drawn and dented: SnowTrails.NARROW)
and RiverBankCol (what you stand on, never drawn; Town's has the bare rocks too).
Run from godot/ after either river, the road's or the town's ground, or the footbridges change:  python tools/bake_river_snow.py"""
import json, math, os, struct
import numpy as np
from bake_clay_snow import HERE, accessor, load, matrix, snow_of

CELL = .125
WATER = -.55      # the town's river (town_map.py WATER_Y)
COVER = .075     # over the clay's own snow: a boot's dent (SnowTrails.DEPTH) never reaches it
M = os.path.join(HERE, 'assets/models/')


def tris(path, want):
    """World triangles of the meshes `want(name)` picks."""
    j, blob = load(M + path); out = []
    def walk(i, m):
        n = j['nodes'][i]; m = m @ matrix(n)
        if 'mesh' in n and want(n.get('name', '')):
            for p in j['meshes'][n['mesh']]['primitives']:
                v = accessor(j, blob, p['attributes']['POSITION']) @ m[:3, :3].T + m[:3, 3]
                out.append(v[accessor(j, blob, p['indices']).reshape(-1, 3).astype(np.int64)])
        for c in n.get('children', []): walk(c, m)
    for r in j['scenes'][0]['nodes']: walk(r, np.eye(4))
    return np.concatenate(out)


def spots(path, prefix):
    j, _ = load(M + path); return [matrix(n) for n in j['nodes'] if n.get('name', '').startswith(prefix)]


class Grid:
    def __init__(g, x0, x1, z0, z1): g.x0, g.z0, g.nx, g.nz = x0, z0, int((x1 - x0) / CELL) + 1, int((z1 - z0) / CELL) + 1; g.X, g.Z = np.meshgrid(x0 + np.arange(g.nx) * CELL, z0 + np.arange(g.nz) * CELL, indexing='ij')
    def top(g, T, below=1e9):   # the highest of the triangles at every point
        H = np.full((g.nx, g.nz), -np.inf); T = T[(T[:, :, 1].min(1) < below)]
        for a, b, c in T:
            i0, i1 = max(math.ceil((min(a[0], b[0], c[0]) - g.x0) / CELL), 0), min(math.floor((max(a[0], b[0], c[0]) - g.x0) / CELL), g.nx - 1)
            k0, k1 = max(math.ceil((min(a[2], b[2], c[2]) - g.z0) / CELL), 0), min(math.floor((max(a[2], b[2], c[2]) - g.z0) / CELL), g.nz - 1)
            if i1 < i0 or k1 < k0: continue
            d = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2])
            if abs(d) < 1e-12: continue
            x, z = g.X[i0:i1 + 1, k0:k1 + 1] - c[0], g.Z[i0:i1 + 1, k0:k1 + 1] - c[2]
            u = ((b[2] - c[2]) * x + (c[0] - b[0]) * z) / d; v = ((c[2] - a[2]) * x + (a[0] - c[0]) * z) / d; w = 1 - u - v
            q = H[i0:i1 + 1, k0:k1 + 1]; ok = (u >= -1e-6) & (v >= -1e-6) & (w >= -1e-6); q[ok] = np.maximum(q[ok], (u * a[1] + v * b[1] + w * c[1])[ok])
        return H


def shift(a, i, k, fill):
    b = np.full_like(a, fill); n, m = a.shape
    b[max(i, 0):n + min(i, 0), max(k, 0):m + min(k, 0)] = a[max(-i, 0):n + min(-i, 0), max(-k, 0):m + min(-k, 0)]; return b


def grow(m, n):
    for _ in range(n): m = m | shift(m, 1, 0, False) | shift(m, -1, 0, False) | shift(m, 0, 1, False) | shift(m, 0, -1, False)
    return m


def shrink(m, n): return ~grow(~m, n)


def blur(h, m, n):   # inside m only
    for _ in range(n):
        s, w = np.where(m, h, 0) * 2, m * 2.0
        for i, k in ((1, 0), (-1, 0), (0, 1), (0, -1)): q = shift(m, i, k, False); s += np.where(q, shift(np.where(m, h, 0), i, k, 0.), 0); w += q
        h = np.where(m, s / np.maximum(w, 1e-9), h)
    return h


def ease(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def sheet(g, ground, clay, snow, keep, water, bridges=()):
    """(height, where it lies): over the clay's snow and a metre and a half of the ground beyond."""
    wet = np.isfinite(water) & (water > np.where(np.isfinite(clay), clay, -99.) - .01); keep = keep & ~wet   # it never hangs down into the river off a rock
    m = shrink(grow(np.isfinite(snow) & keep, 3), 3) & keep                      # its specks and the cracks round its rocks closed
    dry = np.isfinite(ground) & (ground > np.where(np.isfinite(clay), clay, -np.inf) - .10)   # not out over the ice: there the ground is the bed
    m = m | (grow(m, 12) & dry & keep)
    m |= shrink(grow(m, 2), 2) & ~wet & np.isfinite(np.maximum(np.where(np.isfinite(clay), clay, -np.inf), np.where(np.isfinite(ground), ground, -np.inf)))   # no pinholes
    m = mainland(m)                                                       # a rock out in the water keeps its own cap
    h = np.where(np.isfinite(snow), snow, -np.inf); h = np.maximum(h, np.where(dry, ground, -np.inf)); lay = np.where(np.isfinite(h), h, np.where(np.isfinite(clay), clay, -99.))
    for (o, ax, L, w, z0) in bridges:   # the snow heaped up to the bridge's beams at each end, down to the bank round it
        x, z = g.X - o[0], g.Z - o[2]; u, v = np.abs(x * ax[0] + z * ax[1]), np.abs(-x * ax[1] + z * ax[0])
        off = np.hypot(np.maximum(np.maximum(L - .75 - u, (u - L - .9) * .6), 0), np.maximum(v - w / 2 - .5, 0)); y = o[1] + z0 + np.where(u > L + .05, .0, -.13)
        near = (off < 2.4) & (u > L - 1.1) & keep; m |= near; lay = np.where(near, np.maximum(lay, y - off * .62 - ease(.0, 1.2, off) * .1), lay)
    low = lay.copy()
    for _ in range(14):   # no cliffs in it: a drift runs down from every hump at 45 degrees or less
        for i, k, d in ((1, 0, 1), (-1, 0, 1), (0, 1, 1), (0, -1, 1), (1, 1, 1.41), (1, -1, 1.41), (-1, 1, 1.41), (-1, -1, 1.41)): lay = np.where(m, np.maximum(lay, shift(np.where(m, lay, -99.), i, k, -99.) - d * CELL * .85), lay)
    m &= lay > -50; lay = blur(lay, m, 5)
    peak = snow; over = np.max([shift(peak, i, k, -np.inf) for i in (-1, 0, 1) for k in (-1, 0, 1)], 0) + COVER   # its peaks between two points too
    over = np.where(np.isfinite(snow), over, -np.inf); lay = np.where(m, np.maximum(lay, np.maximum(over, np.where(dry, ground + .02, -np.inf))), lay); lay = blur(lay, m, 2)
    for (o, ax, L, w, z0) in bridges:   # never up through its boards
        x, z = g.X - o[0], g.Z - o[2]; u, v = np.abs(x * ax[0] + z * ax[1]), np.abs(-x * ax[1] + z * ax[0]); under = (u < L + .05) & (v < w / 2 + .3)
        lay = np.where(under & m, np.minimum(lay, o[1] + z0 - .08), lay)
    edge = np.full(m.shape, 9.0)   # the rim goes down into whatever it ends on
    for k in range(4): edge[shrink(m, k) & ~shrink(m, k + 1)] = k
    base = np.maximum(np.where(np.isfinite(ground), ground, -99.), np.where(np.isfinite(clay), clay, -99.)); base = np.where(base < -50, lay, base)
    base = np.where(np.isfinite(snow) & (edge > 0), snow + .09, base)      # over the clay's snow only its very last step goes down: that snow is whiter and showed
    lay = np.where(m, lay + (np.minimum(np.where(np.isfinite(snow), np.maximum(base - .06, lay - .16), base - .06), lay) - lay) * (1 - ease(0, 4, edge)), lay)   # (down a rock's side no farther than a hand: it hung there in teeth)
    under = np.zeros_like(m)
    for (o, ax, L, w, z0) in bridges: x, z = g.X - o[0], g.Z - o[2]; under |= (np.abs(x * ax[0] + z * ax[1]) < L + .05) & (np.abs(-x * ax[1] + z * ax[0]) < w / 2 + .3)
    lip = np.max([shift(np.where(np.isfinite(snow), snow, -np.inf), i, k, -np.inf) for i in range(-2, 3) for k in range(-2, 3)], 0)   # and the lip of it, which hangs out between two points
    lay = np.where(m & (edge > 0) & ~under & np.isfinite(lip), np.maximum(lay, lip + .04), lay)   # what the smoothing shaved off: the clay came through
    poke = m & (edge > 0) & ~under & np.isfinite(snow) & (lay < snow + .03); assert not poke.any(), 'the clay comes through at %d spots' % poke.sum()
    assert np.isfinite(lay[m]).all(); return lay, m


def mainland(m, least=6.0):
    """`m` without its islands under `least` square metres."""
    left, out = m.copy(), np.zeros_like(m)
    while left.any():
        part = np.zeros_like(m); part[tuple(np.argwhere(left)[0])] = True
        while True:
            more = part
            for _ in range(24): more = grow(more, 1) & left
            if more.sum() == part.sum(): break
            part = more
        left &= ~part
        if part.sum() * CELL ** 2 >= least: out |= part
    return out


def surface(g, h, m, step=1):
    X, Z, H, q = g.X[::step, ::step], g.Z[::step, ::step], h[::step, ::step], m[::step, ::step]
    c = q[:-1, :-1] & q[1:, :-1] & q[:-1, 1:] & q[1:, 1:]; ids = np.arange(q.size).reshape(q.shape)
    gx, gz = np.gradient(np.where(q, H, np.nan), CELL * step); n = np.stack([-np.nan_to_num(gx), np.ones_like(H), -np.nan_to_num(gz)], -1); n /= np.linalg.norm(n, axis=-1)[..., None]
    i, k = np.nonzero(c); a, b, d, e = ids[i, k], ids[i + 1, k], ids[i + 1, k + 1], ids[i, k + 1]
    v, t = np.stack([X, H, Z], -1).reshape(-1, 3), np.concatenate([np.stack([a, d, b], 1), np.stack([a, e, d], 1)])
    e = np.sort(np.concatenate([t[:, :2], t[:, 1:], t[:, ::2]]), 1); e, count = np.unique(e, axis=0, return_counts=True); e = e[count == 1]   # its rim is a line, not the grid's steps
    for _ in range(8):
        s, w = np.zeros_like(v), np.zeros(len(v))
        for p, q in ((0, 1), (1, 0)): np.add.at(s, e[:, p], v[e[:, q]]); np.add.at(w, e[:, p], 1)
        r = w > 0; v[r] = v[r] * .5 + s[r] / w[r][:, None] * .5
    return v, n.reshape(-1, 3), t


OUT = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'accessors': [], 'bufferViews': [], 'buffers': [{}],
       'materials': [{'name': 'HillSnow', 'pbrMetallicRoughness': {'baseColorFactor': [.79, .83, .90, 1], 'metallicFactor': 0, 'roughnessFactor': 1}}]}
BLOB = bytearray()


def add(name, v, n, t, mat=True):
    used, inv = np.unique(t, return_inverse=True); at = {}
    for key, a, kind, comp in (('POSITION', v[used].astype('<f4'), 'VEC3', 5126), ('NORMAL', n[used].astype('<f4'), 'VEC3', 5126), ('i', inv.ravel().astype('<u4'), 'SCALAR', 5125)):
        OUT['bufferViews'].append({'buffer': 0, 'byteOffset': len(BLOB), 'byteLength': a.nbytes}); BLOB.extend(a.tobytes()); at[key] = len(OUT['accessors'])
        acc = {'bufferView': len(OUT['bufferViews']) - 1, 'componentType': comp, 'count': len(a), 'type': kind}
        if key == 'POSITION': acc['min'], acc['max'] = a.min(0).tolist(), a.max(0).tolist()
        OUT['accessors'].append(acc)
    p = {'attributes': {'POSITION': at['POSITION'], 'NORMAL': at['NORMAL']}, 'indices': at['i']}
    if mat: p['material'] = 0
    OUT['meshes'].append({'name': name, 'primitives': [p]}); OUT['nodes'].append({'name': name, 'mesh': len(OUT['meshes']) - 1}); return len(OUT['nodes']) - 1


def place(name, g, h, m, rocks=None, more=()):
    v, n, t = surface(g, h, m); kids = []; c = v[t].mean(1); key = np.floor(c[:, 0] / 16).astype(int) * 1000 + np.floor(c[:, 2] / 16).astype(int)
    for i, k in enumerate(np.unique(key)): kids.append(add('RiverBank%s%d' % (name[0], i), v, n, t[key == k]))   # in 16 m pieces, so only those in view are drawn
    v2, n2, t2 = surface(g, h, m); kids.append(add('RiverBankCol' + name[0], v2, n2, t2, False))
    if rocks is not None: v3, n3, t3 = surface(g, *rocks); kids.append(add('RiverRockCol' + name[0], v3, n3, t3, False)); print(name, 'rocks', len(t3))
    OUT['nodes'].append({'name': name, 'children': kids + list(more)}); OUT['scenes'][0]['nodes'].append(len(OUT['nodes']) - 1)
    print('%s: %.0f m2, %d triangles in %d pieces, %d to stand on' % (name, m.sum() * CELL ** 2, len(t), len(kids) - 1, len(t2)))


def village():
    g = Grid(97, 149, 129, 166)
    ground = g.top(tris('mountain_road.glb', lambda n: n in ('Road_terrain', 'Road_terrainvalley'))); clay = g.top(tris('village_cliffs.glb', lambda n: n == 'VRiver')); wall = g.top(tris('village_cliffs.glb', lambda n: n == 'VCliffCol'), -13)
    v, t, *_ = snow_of(M + 'village_cliffs.glb', True, 'VRiver'); f = v[t]; nn = np.cross(f[:, 1] - f[:, 0], f[:, 2] - f[:, 0]); snow = g.top(f[nn[:, 1] > .25 * np.linalg.norm(nn, axis=1)])
    keep = (np.hypot(g.X - 80, g.Z - 166) > 23.6) & ~(wall > np.maximum(ground, clay) + .3)
    bridges = []
    for pre, L, w, z0 in (('PropAt_vbridge', 3.7, 2.1, .28), ('PropAt_vfallsbridge', 8.0, 1.7, .62)):   # build_falls_village.py
        for m in spots('mountain_road.glb', pre): bridges.append((m[:3, 3], (m[0, 0], m[2, 0]), L, w, z0))
    assert len(bridges) == 2, bridges
    water = g.top(tris('village_cliffs.glb', lambda n: n in ('VRiverWater', 'VPool')))
    h, m = sheet(g, ground, clay, snow, keep, water, bridges); j, _ = load(M + 'mountain_road.glb'); up = []
    for n in j['nodes']:   # what stands in it comes up with it (mountain_road.gd reads On_<its empty>)
        if not n.get('name', '').startswith('PropAt_') or 'bridge' in n['name'] or 'wrock' in n['name']: continue
        p = matrix(n)[:3, 3]; i, k = round((p[0] - g.x0) / CELL), round((p[2] - g.z0) / CELL)
        if 0 <= i < g.nx and 0 <= k < g.nz and m[i, k] and .04 < h[i, k] - p[1] < 1.2: up.append(len(OUT['nodes'])); OUT['nodes'].append({'name': 'On_' + n['name'], 'translation': [float(p[0]), float(h[i, k] - .04), float(p[2])]})
    print('props lifted', len(up)); place('Village', g, h, m, None, up)


def town():
    g = Grid(24, 75, -78, 43)
    ground = g.top(tris('town_ground.glb', lambda n: n.startswith('Ground'))); clay = g.top(tris('clay_river.glb', lambda n: n == 'NoColRiver'))
    v, t, *_ = snow_of(M + 'clay_river.glb', False); f = v[t]; nn = np.cross(f[:, 1] - f[:, 0], f[:, 2] - f[:, 0]); snow = g.top(f[nn[:, 1] > .25 * np.linalg.norm(nn, axis=1)])
    keep = np.ones(g.X.shape, bool)
    for (a, e), (tx, ty), L, W in (((32.94, .81), (.969, .246), 7.4, 6.0), ((36.40, 41.10), (1.0, .030), 6.9, 5.5)):   # build_river.py ROADS_ (y = -z): nothing under the road bridges
        x, y = g.X - a, -g.Z - e; keep &= np.maximum(np.abs(x * tx + y * ty) - L, np.abs(y * tx - x * ty) - W) > .5
    keep &= ~grow(snow > 1.8, 3)   # the frozen wall by the falls is not a bank
    pond = np.hypot((g.X - 55) / 12, (g.Z - 30.5) / 8) < 1.06; keep &= ~pond & (ground < 1.5)   # the pond's ice keeps its own thin snow
    hard = g.top(tris('town_ground.glb', lambda n: any(n.startswith(k) for k in ('Sidewalk', 'Curb', 'Road', 'Dock', 'Park', 'Square', 'Round', 'Bridge')))); keep &= ~grow(hard > -.4, 2)
    h, m = sheet(g, ground, clay, snow, keep, g.top(tris('town_ground.glb', lambda n: n in ('NoColRiverWater', 'NoColStreamWater', 'NoColPoolWater'))))
    # all of the clay that shows and the sheet does not cover, ice shelves and rocks: the old ice under them is 20 cm down, and boots sank to it
    r = np.isfinite(clay) & (clay > WATER + .03) & ~shrink(m, 3) & (g.Z > -77); rh = np.where(r, clay, -np.inf)
    out, low = r, np.where(r, np.minimum(clay, WATER + .2), -np.inf)   # and a slope under the water at its edge, to wade out by
    for _ in range(7): low = np.maximum(low, np.max([shift(low, i, k, -np.inf) for i, k in ((1, 0), (-1, 0), (0, 1), (0, -1))], 0) - CELL * .7); out = grow(out, 1)
    r1 = out & ~shrink(m, 3); rh = np.where(r, rh, np.where(np.isfinite(low), low, -.9))
    place('Town', g, h, m, (rh, r1))


if __name__ == '__main__':
    village(); town(); OUT['buffers'][0]['byteLength'] = len(BLOB); js = json.dumps(OUT).encode(); js += b' ' * (-len(js) % 4)
    with open(M + 'river_snow.glb', 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(BLOB)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(BLOB), 0x004E4942) + BLOB)
    print('river_snow.glb %.1f MB' % (len(BLOB) / 1e6))
