"""
The fishing village's stone paths (Christian, 2026-12-24: "add a stone path like the cabin throughout the fishing village"): the cabin's flagstones
(build_props.py Prop_pathstones: its shapes, joints, wear and colours) laid along build_road.py's Village_paths, on the ground and on the snow at
the rivers' bridges. Run after build_road.py or godot/tools/bake_river_snow.py:
    blender -b --factory-startup --python-exit-code 1 --python blender/build_village_stones.py
Writes village_stones.glb in the road's space: VillageStones<n> (material Flagstone: SnowTrails keeps the snow off it) and VillageStonesCol.
"""
import bpy, math, os, random, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__)); MODELS = os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
sys.path.insert(0, os.path.join(HERE, '..', '..', 'godot', 'tools'))
rnd = random.Random(23)
SHADES = (0xA4A6B0, 0xB2AEA6, 0x9498A2, 0xBAB2A8, 0xA8ABB4, 0x929196, 0xC2C2C6, 0xAEA296)   # build_props.py STONES
lin = lambda h: tuple(((c / 255 + .055) / 1.055) ** 2.4 if c > 10 else c / 3294.6 for c in (h >> 16, h >> 8 & 255, h & 255)) + (1.0,)
bpy.ops.wm.read_factory_settings(use_empty=True)
def load(name, want):   # its meshes, in the road's space (Blender's axes)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, name)); got = [o for o in bpy.context.selected_objects if o.type == 'MESH' and want(o.name)]; return got
V, F = [], []
for o in load('mountain_road.glb', lambda n: n.startswith(('Road_terrain', 'Road_terrainvalley')) and 'far' not in n and 'upland' not in n) + load('river_snow.glb', lambda n: n.startswith('RiverBankColV')):
    k = len(V); V += [o.matrix_world @ v.co for v in o.data.vertices]; F += [[k + i for i in p.vertices] for p in o.data.polygons]
GROUND = BVHTree.FromPolygons(V, F)
def ground(x, y):
    p, n, _i, _d = GROUND.ray_cast(Vector((x, y, 5)), Vector((0, 0, -1))); return (p.z, n) if p else (None, None)

# the paths' middles, back out of the mesh: five points across, u in UV.x
vp = load('road_vista.glb', lambda n: n.startswith('Village_paths'))[0]; me = vp.data; uv = me.uv_layers[0].data; at = {}; near = {}
key = lambda i: tuple(round(c, 3) for c in vp.matrix_world @ me.vertices[i].co)
for p in me.polygons:
    ks = [(key(me.loops[l].vertex_index), round(uv[l].uv[0] * 4), uv[l].uv[1]) for l in p.loop_indices]
    for a in ks:
        at.setdefault((a[0], a[1]), a[2])
        for b in ks:
            if a[1] == b[1] and a[0] != b[0]: near.setdefault((a[0], a[1]), set()).add((b[0], b[1]))
            if abs(a[1] - b[1]) == 1 and abs(a[2] - b[2]) < 1e-3: near.setdefault(('x', a[0], a[1]), set()).add((b[0], b[1]))
seen, LINES = set(), []
for s in [k for k in at if k[1] == 2 and len(near.get(k, ())) == 1]:   # from each end of a middle line, along it
    if s in seen: continue
    line, k = [], s
    while k and k not in seen: seen.add(k); line.append(k[0]); k = next((q for q in near[k] if q not in seen), None)
    if len(line) < 3: continue
    mid = (line[len(line) // 2], 2); side = [math.dist(q[0][:2], mid[0][:2]) for q in near[('x', *mid)]]; LINES.append((max(side) * 4 / 1.5, line))
LINES.sort(key=lambda q: -q[0]); print('paths', [(round(w, 2), len(q)) for w, q in LINES]); assert len(LINES) >= 12 and 1.4 < LINES[0][0] < 2.1, 'the paths did not come out of road_vista.glb'

LAID, GRID = [], {}
def free(x, y, r):
    i, j = math.floor(x), math.floor(y)
    return all(math.hypot(x - a, y - b) > (r + q) * .86 for di in (-1, 0, 1) for dj in (-1, 0, 1) for a, b, q in GRID.get((i + di, j + dj), ()))
def flag(x, y, w, d, rot):   # build_props.py flag(): few corners, uneven sides, pushed out toward a rectangle, a chipped corner here and there
    z, n = ground(x, y)
    if z is None or n.z < .8 or not free(x, y, min(w, d) / 2): return
    t = math.hypot(n.x, n.y)
    if t > .3: n = Vector((n.x * .3 / t, n.y * .3 / t, .954))   # up a drift it lies flatter than the snow, like a step
    k_ = rnd.choice((6, 7, 7, 8)); a0 = rnd.uniform(0, 1); o = []
    for k in range(k_):
        a = (k + a0) / k_ * math.tau + rnd.uniform(-.2, .2); c, s = math.cos(a), math.sin(a); r = rnd.uniform(.95, 1.08) / max(abs(c), abs(s)) ** .55; o.append((c * w / 2 * r, s * d / 2 * r))
    if rnd.random() < .3: k = rnd.randrange(k_); q = o[(k + 1) % k_]; o.insert(k + 1, ((o[k][0] + q[0]) * .465, (o[k][1] + q[1]) * .465))
    c, s = math.cos(rot), math.sin(rot); LAID.append((x, y, z, n, [(p * c - q * s, p * s + q * c) for p, q in o], rnd.choice(SHADES), rnd.uniform(.035, .05), rnd.uniform(-.012, .012), rnd.uniform(-.012, .012))); GRID.setdefault((math.floor(x), math.floor(y)), []).append((x, y, min(w, d) / 2))
for W, line in LINES:
    P = np.array(line)[:, :2]; S = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); s = .1; last = None
    while s < S[-1] - .1:
        n = max(1, round(W / .5)); n = rnd.choice([q for q in (n - 1, n, n + 1) if q >= 1 and q != last]); last = n; L = rnd.uniform(.34, .52); t = min(s + L / 2, S[-1]); i = min(max(int(np.searchsorted(S, t)), 1), len(P) - 1); e = (P[i] - P[i - 1]) / (S[i] - S[i - 1]); p = P[i - 1] + e * (t - S[i - 1]); side = np.array((-e[1], e[0])); rot = math.atan2(side[1], side[0])
        cut = [rnd.uniform(.75, 1.25) for _ in range(n)]; full = W * rnd.uniform(.88, 1.04); cut = [q * full / sum(cut) for q in cut]; u = -full / 2 + rnd.uniform(-.05, .05)
        for w in cut: q = p + side * (u + w / 2) + e * rnd.uniform(-.035, .035); flag(q[0], q[1], w - .055, L * rnd.uniform(.86, 1.0), rot + rnd.uniform(-.1, .1)); u += w
        s += L + rnd.uniform(.05, .09)
print('stones', len(LAID))

m = bpy.data.materials.new('Flagstone'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .92; ca = m.node_tree.nodes.new('ShaderNodeVertexColor'); ca.layer_name = 'Col'; m.node_tree.links.new(ca.outputs['Color'], b.inputs['Base Color'])
OUTS = []
def mesh(name, v, f, col=None):
    q = bpy.data.meshes.new(name); q.from_pydata(v, [], f); q.update(); o = bpy.data.objects.new(name, q); bpy.context.collection.objects.link(o); OUTS.append(o)
    if col: q.materials.append(m); a = q.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', [c for r in col for c in r])
    return o
piece = {}; cv, cf = [], []
for x, y, z, n, o, shade, up, tx, ty in LAID:
    v, f, col = piece.setdefault((math.floor(x / 16), math.floor(y / 16)), ([], [], [])); k, N = len(v), len(o); base = [q * .85 for q in lin(shade)]
    lay = lambda px, py, h: (x + px, y + py, z - (n.x * px + n.y * py) / max(n.z, .5) + h + tx * px + ty * py)   # it lies with the slope
    for scale, h, tone in ((1.0, -.12, .55), (1.0, up - .014, .82), (.95, up - .003, 1.0), (.55, up + .004, 1.03)):   # foot, side, worn edge, the gentle dome of its top
        for p, q in o: g = tone * rnd.uniform(.97, 1.03); v.append(lay(p * scale, q * scale, h + (rnd.uniform(-.002, .002) if scale < 1 else 0))); col.append(tuple(min(c * g, 1) for c in base[:3]) + (1.0,))
    f += [(k + r * N + i, k + r * N + (i + 1) % N, k + (r + 1) * N + (i + 1) % N, k + (r + 1) * N + i) for r in range(3) for i in range(N)]; f.append(tuple(k + 3 * N + i for i in range(N)))
    c = len(cv); cv += [lay(p, q, up) for p, q in o]; cf.append(tuple(range(c, c + N)))
for i, (v, f, col) in enumerate(piece.values()):
    o = mesh('VillageStones%d' % i, v, f, col)
    for p in o.data.polygons: p.use_smooth = False
mesh('VillageStonesCol', cv, cf)
if '--preview' in sys.argv:
    sc = bpy.context.scene; [bpy.data.objects.remove(o) for o in list(sc.objects) if o not in OUTS]; L0 = max(LAID, key=lambda q: 0 if q[2] is None else -math.hypot(q[0] - 118, q[1] + 158)); cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); cam.location = (L0[0] + 3, L0[1] - 3, L0[2] + 2.2); cam.rotation_euler = (Vector(L0[:3]) - cam.location).to_track_quat('-Z', 'Y').to_euler(); sc.camera = cam
    sun = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN')); sun.data.energy = 3; sun.rotation_euler = (.8, .3, 0); sc.collection.objects.link(sun); sc.render.engine = 'BLENDER_WORKBENCH'; sc.display.shading.color_type = 'VERTEX'; sc.render.resolution_x, sc.render.resolution_y = 900, 600; sc.render.filepath = sys.argv[sys.argv.index('--preview') + 1]; bpy.ops.render.render(write_still=True)
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in OUTS]
bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS, 'village_stones.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_vertex_color='MATERIAL'); print('STONES_OK')
