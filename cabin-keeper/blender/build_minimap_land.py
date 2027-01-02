"""
The land of the car's minimap (godot/scripts/minimap_world.gd): the valley's real heights, and its real cliffs, crags, mountains and wild rivers
cut down to miniatures. Nothing is placed by eye: it all comes from the running game.

  godot_console --headless --path godot -- --inn --ground-dump <work dir>                         (tools/dump_ground.gd, a minute)
  blender.exe -b --factory-startup --python build_minimap_land.py -- <godot/assets> <work dir>    (a minute)

Writes models/minimap_land.glb (the snow, the rock and the water, in squares of CELL metres, their inks in the corners' colours),
ui/map/minimap_height.png (a height every STEP metres: each pixel's four bytes are one float) and ui/map/minimap_light.png (the snow's sunlight and shadow).
Run both again when the terrain, or a cliff changes; then import.
The highway's and the railway's viaducts are left out: from no road do they come into the picture.
"""
import bpy, bmesh, json, math, os, re, sys, time
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A, WORK = sys.argv[sys.argv.index('--') + 1:][:2]
X0, Z0, NX, NZ, STEP = -480, -260, 560, 632, 2.0   # minimap_world.gd LAND
CELL, FINE = 110.0, 2   # FINE: pixels a metre of the light
SUN = np.array([.50, .76, -.42]); SUN /= np.linalg.norm(SUN)   # minimap_mini.gdshader
T0 = time.time(); say = lambda *a: print('[%5.1f]' % (time.time() - T0), *a, flush=True)
IX = json.load(open(os.path.join(WORK, 'ground.json'))); RAW = np.memmap(os.path.join(WORK, 'ground.bin'), 'f4', 'r')

LAND = r'Road_terrain|Road_apron|Vista_ridge|Ground/Model/.*Ground|Street/Road|Yard_terrain|SledRunSnow|Ground/Road/Road_surface|Ground/Road/Road_lane$|Ground/Road/Road_bridge$|RiverBank|Vista_drifts|Vista_shore|Vista_lake|SledHill|RiverWater'
# what is rock: where it is, and how many triangles it may have
ROCK = [(r'village_cliffs/VCliff$', 20000), (r'village_bowl/VBowl$', 21000), (r'RockCuts/Cut_', 1500), (r'mine_cave/NoColRock$', 5000), (r'maplewood_falls/FallsMount$', 7000),
        (r'ranges/Vista_peak[QM]_', 3200), (r'Falls_rocks/Rocks$', 1500), (r'NoColRiver_b\d+$', 900), (r'outcrop|V_rock', 130)]
WATER = r'FallsPool|FallsRiver|FallsWater|VPool|VRiverWater|VFallsWater|Road_creekice|TownFalls$|RiverIce$'
PATHS = r'SledTrail$|Look_towertrail|Look_waydrives|VillageStones\d*$|Yard_path|Yard_drive$|Yard_layby'   # trodden and ploughed snow, and the village's stones
PAINT = {'VCliff': 'village_cliffs', 'VBowl': 'village_bowl', 'FallsMount': 'maplewood_falls', 'Cut_0': 'rock_cuts', 'Cut_1': 'rock_cuts', 'Cut_2': 'rock_cuts', 'Cut_3': 'rock_cuts'}   # whose own paint says where the snow lies
WHITE = {'VCliff': .70, 'VBowl': .74, 'FallsMount': .68}   # how bright its snow is
SNOW, STONE = (243, 246, 252), [(176, 173, 197), (150, 147, 176), (196, 192, 212), (132, 128, 160)]


def tris(rule, glow=False):
    """[(path, its triangles)] of what `rule` names. Shadow copies and lamps are left out."""
    out = []
    for g in IX:
        if re.search(rule, g['path']) and not re.search('Shad', g['path']) and not re.search('Bulb|Lamp|Glow', g['mat'][1]): out.append((g, RAW[g['from'] * 9:(g['from'] + g['n']) * 9].reshape(-1, 3, 3)))
    return out


def tree(T):
    T = T.reshape(-1, 3).astype(float); return BVHTree.FromPolygons(T.tolist(), np.arange(len(T)).reshape(-1, 3).tolist(), all_triangles=True)


def heights(bvh, xs, zs, none):
    down = Vector((0, -1, 0)); H = np.full((len(zs), len(xs)), none, 'f4')
    for j, z in enumerate(zs):
        for i, x in enumerate(xs):
            p = bvh.ray_cast(Vector((x + .037, 400, z + .053)), down)[0]   # not on the grid itself: a ray down a corner slips between its triangles
            if p: H[j, i] = p.y
    return H


def lay(H, x, z, step=STEP):
    """Between the points of H."""
    u, v = np.clip((x - X0) / step, 0, H.shape[1] - 1.001), np.clip((z - Z0) / step, 0, H.shape[0] - 1.001); i, j = u.astype(int), v.astype(int); u, v = u - i, v - j
    return (H[j, i] * (1 - u) + H[j, i + 1] * u) * (1 - v) + (H[j + 1, i] * (1 - u) + H[j + 1, i + 1] * u) * v


def thin(T, most, weld=.01):
    """Triangles cut down to `most`."""
    V, ix = np.unique(np.round(T.reshape(-1, 3) / weld).astype(np.int64), axis=0, return_inverse=True); F = ix.reshape(-1, 3); F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    me = bpy.data.meshes.new('t'); me.from_pydata((V * weld).tolist(), [], F.tolist()); o = bpy.data.objects.new('t', me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o
    if len(F) > most: m = o.modifiers.new('D', 'DECIMATE'); m.ratio = most / len(F); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='D')
    me = o.data; me.calc_loop_triangles(); v = np.array([q.co for q in me.vertices]); f = np.array([t.vertices for t in me.loop_triangles]); bpy.data.objects.remove(o)
    if len(f) > most * 1.3: say('   only thinned to', len(f), 'of', len(F), 'not', most)
    return v[f]


normal = lambda T: (lambda n: n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9))(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]))
wave = lambda p, k: np.sin(p[:, 0] * k + 1.3 * np.sin(p[:, 2] * k * .7)) + np.sin(p[:, 2] * k * 1.1 + 2 * np.sin(p[:, 1] * k * .9))

def painted(name):
    """A model's own paint: its triangles' middles in a tree, the brightness of each and how much snow lies there."""
    bpy.ops.import_scene.gltf(filepath=os.path.join(A, 'models', PAINT[name] + '.glb')); me = bpy.data.objects[name].data; M = bpy.data.objects[name].matrix_world; me.calc_loop_triangles(); L = np.array([t.loops for t in me.loop_triangles]); vi = np.array([l.vertex_index for l in me.loops]); V = np.array([M @ v.co for v in me.vertices])
    if me.uv_layers and 'Cut' not in name:
        im = next(q.image for q in me.materials[0].node_tree.nodes if q.type == 'TEX_IMAGE' and 'Normal' not in q.image.name); w, h = im.size; px = np.empty(w * h * 4, 'f4'); im.pixels.foreach_get(px); px = px.reshape(h, w, 4)[..., :3]
        uv = np.empty(len(me.loops) * 2, 'f4'); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)[L].mean(1) % 1; c = px[(uv[:, 1] * (h - 1)).astype(int), (uv[:, 0] * (w - 1)).astype(int)]; lum = c.mean(1); snow = None
    else:
        ca = me.color_attributes[0]; c = np.empty(len(ca.data) * 4, 'f4'); ca.data.foreach_get('color', c); c = c.reshape(-1, 4); c = c[L].mean(1) if ca.domain == 'CORNER' else c[vi[L]].mean(1); lum, snow = c[:, :3].mean(1), c[:, 3]
    at = V[vi[L]].mean(1); bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(); return at, lum, snow


def near_mean(at, val, c, size):
    """The mean of `val` round each of c: by cubes of `size`, and the cubes beside them."""
    key = lambda p: np.floor(p / size).astype(np.int64) @ np.array([1, 10007, 100140049]); k = key(at); u, ix = np.unique(k, return_inverse=True); s, n = np.bincount(ix, val), np.bincount(ix); S, N = np.zeros(len(c)), np.zeros(len(c))
    for d in np.ndindex(3, 3, 3):
        q = key(c) + (np.array(d) - 1) @ np.array([1, 10007, 100140049]); i = np.clip(np.searchsorted(u, q), 0, len(u) - 1); hit = u[i] == q; w = .5 ** abs(np.array(d) - 1).sum(); S += np.where(hit, s[i] * w, 0); N += np.where(hit, n[i] * w, 0)
    return S / np.maximum(N, 1e-9), N > 0


# ---------------------------------------------------------------- the heights
xs, zs = X0 + np.arange(NX) * STEP, Z0 + np.arange(NZ) * STEP
in_reach = lambda T: T[((T[:, :, 0].max(1) > X0 - 9) & (T[:, :, 0].min(1) < X0 + NX * STEP + 9) & (T[:, :, 2].max(1) > Z0 - 9) & (T[:, :, 2].min(1) < Z0 + NZ * STEP + 9))]
land = np.concatenate([in_reach(t) for g, t in tris(LAND)]); say('land', len(land))
H = heights(tree(land), xs, zs, np.nan); say('heights', np.isnan(H).sum(), 'missing', np.nanmin(H), np.nanmax(H)); H = np.where(np.isnan(H) | (H < -30), np.nanmedian(H), H)
rock = [(g['path'], t, n) for rule, n in ROCK for g, t in tris(rule) if g['n'] > 20]; stone = np.concatenate([t for _, t, _ in rock]); say('rock', len(rock), len(stone))
up = tree(stone[::1]); TOP = np.maximum(H, heights(up, xs, zs, -999)); say('tops')

# ---------------------------------------------------------------- the rock: only what shows, its snow where it lies, its stone in a few tones
out = {}
def give(kind, T, C):
    c = T.mean(1); k = np.stack([np.floor((c[:, 0] - X0) / CELL), np.floor((c[:, 2] - Z0) / CELL)], 1).astype(int); k = k[:, 0] * 100 + k[:, 1]
    for q in np.unique(k): m = k == q; out.setdefault('%s_%04d' % (kind, q), []).append((T[m], C[m]))
for path, t, n in rock:
    c = t.mean(1); seen = c[:, 1] > lay(H, c[:, 0], c[:, 2]) - 1.5; seen &= (c[:, 0] > 168) | ('NoColRiver' not in path); t = t[seen]   # the mine's cave and the cliffs' backs are under the ground; of the town's river only the ridge it falls from is rock
    if len(t) < 12: continue
    T = thin(np.asarray(t, float), n, .02); c = T.mean(1); nn = normal(T)
    keep = (c[:, 0] > X0) & (c[:, 0] < X0 + NX * STEP) & (c[:, 2] > Z0) & (c[:, 2] < Z0 + NZ * STEP); T, c, nn = T[keep], c[keep], nn[keep]
    if not len(T): continue
    big = 'peak' in path or 'FallsMount' in path; tone = np.clip(((wave(c, .06 if big else .5) + wave(c[:, [1, 0, 2]], .11 if big else .9)) * .5 + 2).astype(int), 0, 3)
    C = np.array(STONE)[tone]; C[nn[:, 1] > (.66 if big else .60)] = SNOW; name = path.split('/')[-1]
    if name in PAINT:
        at, lum, snow = painted(name); q = c @ np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]])
        a, _ = near_mean(at, lum if snow is None else snow, q, 9. if big else .7)
        if snow is None:   # a stone's tone is the real one's; the lightest is its snow
            white = WHITE[name]; cut = np.percentile(a[a < white], [22, 55, 82]); C = np.array([STONE[3], STONE[1], STONE[0], STONE[2]])[np.searchsorted(cut, a)]; C[(a > white) & (nn[:, 1] > .05) | (nn[:, 1] > .72)] = SNOW
        else:   # a few metres high, among trees and a truck drawn larger than life: as much taller as they are, from its own foot
            foot = np.array([t[(abs(t[:, :, 0] - p[0]) < 5) & (abs(t[:, :, 2] - p[2]) < 5)][:, 1].min() for p in T.reshape(-1, 3)]).reshape(-1, 3); T[:, :, 1] = foot + (T[:, :, 1] - foot) * 1.7; C[(nn[:, 1] > .7) | (a > .5)] = SNOW
    give('peak' if big else 'rock', T, C)   # apart: the paper map (tools/bake_tourist_map.py) has the rock and no mountains
say('rock thinned')
for g, t in tris(WATER):
    if 'RiverIce' in g['path'] and 'Tunnel' not in g['path']: continue
    T = np.asarray(t, float) if 'FallsWater' in g['path'] else thin(np.asarray(t, float), 1400, .02); c = T.mean(1); fall = abs(normal(T)[:, 1]) < .6   # a fall comes down in streaks
    C = np.where(fall[:, None], np.array([(188, 200, 244), (226, 233, 251), (160, 174, 236), (251, 251, 246)])[((c[:, 2] + .6 * c[:, 0]) / (1.1 if 'VFalls' in g['path'] else 4.)).astype(int) % 4], (140, 155, 226)); give('water', T, C)

# ---------------------------------------------------------------- the snow: few triangles where it is flat, many where it bends
V = np.stack([np.repeat(xs[None], NZ, 0), H, np.repeat(zs[:, None], NX, 1)], -1).reshape(-1, 3); q = (np.arange(NZ - 1)[:, None] * NX + np.arange(NX - 1)).ravel(); F = np.stack([q, q + NX, q + 1, q + 1, q + NX, q + NX + 1], 1).reshape(-1, 3)
me = bpy.data.meshes.new('snow'); me.from_pydata(V.tolist(), [], F.tolist()); o = bpy.data.objects.new('snow', me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o
m = o.modifiers.new('D', 'DECIMATE'); m.ratio = 76000 / len(F); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='D'); me = o.data; me.calc_loop_triangles()
v = np.array([p.co for p in me.vertices]); T = v[np.array([t.vertices for t in me.loop_triangles])]; give('snow', T, np.full((len(T), 3), 255)); bpy.data.objects.remove(o); say('snow', len(T), 'off by', np.abs(lay(H, v[:, 0], v[:, 2]) - v[:, 1]).max().round(2))

# ---------------------------------------------------------------- its light: three flat tones, and the long shadows of the cliffs and mountains
w, h = int(NX * STEP * FINE), int(NZ * STEP * FINE); px, pz = np.meshgrid(X0 + (np.arange(w) + .5) / FINE, Z0 + (np.arange(h) + .5) / FINE); px, pz = px.ravel().astype('f4'), pz.ravel().astype('f4'); y = lay(H, px, pz)
dark = np.zeros(len(px), bool)
for d in np.r_[np.arange(2, 40, 2), np.arange(40, 180, 6)]:
    f = d / SUN[1] * 1.0; dark |= lay(TOP, px + SUN[0] * f, pz + SUN[2] * f) > y + d + .6
gx, gz = (lay(H, px + 2, pz) - lay(H, px - 2, pz)) / 4, (lay(H, px, pz + 2) - lay(H, px, pz - 2)) / 4; lean = (-gx * SUN[0] + SUN[1] - gz * SUN[2]) / np.sqrt(1 + gx * gx + gz * gz); steep = np.sqrt(gx * gx + gz * gz)
band = lambda a, lo, hi: np.clip((a - lo) / (hi - lo), 0, 1)
L = 1 - .28 * (1 - band(lean, .60, .64)) - .30 * (1 - band(lean, .42, .46)); L = np.where(dark, np.minimum(L, .42), L); L = L.reshape(h, w)
for g, t in tris(PATHS):
    b = g['box']; i0, i1, j0, j1 = (int(max((b[k] - o) * FINE, 0)) for k, o in ((0, X0), (3, X0), (2, Z0), (5, Z0))); up = tree(t); down = Vector((0, -1, 0))
    for j in range(j0, min(j1 + 1, h)):
        for i in range(i0, min(i1 + 1, w)):
            if up.ray_cast(Vector((X0 + (i + .5) / FINE, 400, Z0 + (j + .5) / FINE)), down)[0]: L[j, i] = min(L[j, i], .70)
L = (L + np.roll(L, 1, 0) + np.roll(L, 1, 1) + np.roll(np.roll(L, 1, 0), 1, 1)) / 4; say('light')


def save(path, a, alpha=False):
    from struct import pack; import zlib; h, w, n = a.shape; raw = np.concatenate([np.zeros((h, 1), 'u1'), a.reshape(h, -1)], 1).tobytes(); part = lambda k, d: pack('>I', len(d)) + k + d + pack('>I', zlib.crc32(k + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + part(b'IHDR', pack('>IIBBBBB', w, h, 8, {1: 0, 3: 2, 4: 6}[n], 0, 0, 0)) + part(b'IDAT', zlib.compress(raw, 9)) + part(b'IEND', b''))
save(os.path.join(A, 'ui/map/minimap_light.png'), (L * 255).astype('u1')[..., None])
save(os.path.join(A, 'ui/map/minimap_height.png'), (np.round(H * 32) / 32 + 256).astype('<f4').view('u1').reshape(NZ, NX, 4))   # +256: its top byte is never 0, so no importer takes it for clear

mat = bpy.data.materials.new('Land'); n = {}
for k, P in out.items():
    T = np.concatenate([p[0] for p in P]); C = np.concatenate([p[1] for p in P]).astype(float) / 255; n[k[:4]] = n.get(k[:4], 0) + len(T); smooth = k.startswith('snow')
    V = T.reshape(-1, 3)[:, [0, 2, 1]] * (1, -1, 1); ix = np.arange(len(V))
    if smooth: V, ix = np.unique(V.round(3), axis=0, return_inverse=True)
    me = bpy.data.meshes.new(k); me.from_pydata(V.tolist(), [], ix.reshape(-1, 3).tolist()); me.materials.append(mat)
    if not smooth: ca = me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER'); ca.data.foreach_set('color_srgb', np.c_[np.repeat(C, 3, 0), np.ones(len(C) * 3)].astype('f4').ravel())
    me.polygons.foreach_set('use_smooth', [smooth] * len(me.polygons)); bpy.context.scene.collection.objects.link(bpy.data.objects.new(k, me))
kw = {'export_vertex_color': 'ACTIVE'} if 'export_vertex_color' in bpy.ops.export_scene.gltf.get_rna_type().properties else {}
bpy.ops.export_scene.gltf(filepath=os.path.join(A, 'models/minimap_land.glb'), export_materials='NONE', export_normals=False, export_yup=True, **kw); say('done', n, {f: os.path.getsize(os.path.join(A, f)) // 1024 for f in ('models/minimap_land.glb', 'ui/map/minimap_height.png', 'ui/map/minimap_light.png')})
