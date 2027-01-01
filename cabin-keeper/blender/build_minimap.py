"""
The car's minimap in 3D (godot/scripts/hud_minimap.gd): the game's own buildings cut down to miniatures, in the tourist map's inks.

  blender.exe -b --factory-startup --python build_minimap.py -- <godot/assets/models> <work dir> mini [key ...]     each model's mini (npz and pictures)
  blender.exe -b --factory-startup --python build_minimap.py -- <godot/assets/models> <work dir> join                all of them: minimap.glb, minimap_ink.png, minimap_normal.png

A mini is the model's outside, a few thousand triangles, with the real one's colours and its normals baked onto it; `join` turns the colours into the inks
of godot/tools/bake_tourist_map.py and puts all on one sheet. The pine, the flag and the keeper's truck are modelled here. Where they stand: data/drive_map.json.
"""
import bpy, bmesh, json, math, os, random, sys
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
M, WORK, STEP, *ONLY = sys.argv[sys.argv.index('--') + 1:]
T = 256   # a mini's tile on the sheet
RIM, N = 9.0, 10   # fair_ride.gd
WHEEL = [('WheelFrame', (0, 0, 0)), ('Wheel', (0, 11.75, 0))] + [(('CarRed', 'CarTeal', 'CarGold', 'CarTeal')[i % 4], (0, 11.75 + RIM * math.cos(i * math.tau / N), RIM * math.sin(i * math.tau / N))) for i in range(N)]
one = lambda *n: [(k, (0, 0, 0)) for k in n]
WANT = {k: ('clay_' + k, None, 4500) for k in 'cabin arcade gas bakery cafe grocery diner post hardware records townhall inn library church icecream mill boathouse clothing cinema pets police fire burger pizza doctor music forsale syrup station'.split()}
WANT |= {'townhall': ('clay_townhall', None, 9000), 'inn': ('clay_inn', None, 7000), 'station': ('clay_station', None, 8000)}
WANT |= {'house%02d' % n: ('clay_house%02d' % n, None, 3200) for n in (1, 2, 3, 4, 6, 8, 9, 12, 14, 15)}
WANT |= {k: (k, None, 5000) for k in 'village_cota village_cotb village_cotc village_cotd village_netloft village_trawler village_bait village_sauna village_smoke way_farm way_barn way_rose way_teal way_sage way_slate way_gold mine_shop mine_caba mine_cabb'.split()}
WANT |= {'village_netloft': ('village_netloft', None, 12000), 'mine_tower': ('mine_tower', None, 4500), 'mine_den': ('mine_den', one('NoColDenRock', 'NoColDenHome'), 2200), 'wheel': ('carnival_rides', WHEEL, 7000), 'carousel': ('carnival_rides', one('CarouselBase', 'Carousel'), 3200),
         'stand': ('carnival_stalls', one('Stand'), 1800), 'splash': ('carnival_stalls', one('WaterBooth'), 1800), 'lodge': ('clay_ski_lodge', one('Lodge'), 3200), 'skitower': ('clay_ski', one('Tower'), 900),
         'hut': ('roadside', 'Road_passhut', 1800), 'tower': ('roadside', 'Road_tower', 4500)}
WANT |= {'balloon_' + n.lower(): ('carnival_balloons', [('Basket', (0, 0, 0)), ('Envelope_' + n, (0, 3.45, 0))], 1800) for n in ('Sunrise', 'Quilt', 'Stars', 'Pines')}
LAMPLIT = ('Glass', 'Glow', 'Lit', 'Lamp', 'Flame', 'Room', 'WinDark', 'BedDark', 'Pane')



def read(key):
    src, part, tris = WANT[key]; bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=os.path.join(M, src + '.glb'))
    def chain(o):
        while o: yield o.name; o = o.parent
    if isinstance(part, list):
        src_ = {n: sc.objects[n] for n, _ in part}; put = []
        for n, (x, y, z) in part:
            o = src_[n].copy(); o.parent = None; o.matrix_world = Matrix.Translation(Vector((x, -z, y))) @ Matrix.Translation(-src_[n].matrix_world.translation) @ src_[n].matrix_world; put.append(o)
        for o in list(sc.objects): bpy.data.objects.remove(o)
        for o in put: sc.collection.objects.link(o)
    elif part:
        root = next(o for o in sc.objects if o.name == part); back = Matrix.Translation(-root.matrix_world.translation)
        keep = [o for o in sc.objects if o.type == 'MESH' and part in chain(o)]
        for o in keep: w = back @ o.matrix_world; o.parent = None; o.matrix_world = w
        for o in list(sc.objects):
            if o not in keep: bpy.data.objects.remove(o)
    bpy.context.view_layer.update(); hi = []
    for o in list(sc.objects):
        if o.type != 'MESH' or 'colonly' in o.name or 'Room' in o.name or o.name.startswith(('Smoke', 'Mouth')): continue
        w = o.matrix_world.copy(); o.parent = None; o.data = o.data.copy(); o.matrix_world = w; hi.append(o)
    for o in list(sc.objects):
        if o not in hi: bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in hi: o.select_set(True)
    bpy.context.view_layer.objects.active = hi[0]; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -6 or v.co.xy.length > 60], context='VERTS'); bm.to_mesh(o.data); bm.free()   # the diner hides a few points a kilometre down
    return o, tris


def mini(key):
    hi, tris = read(key); sc = bpy.context.scene
    hi.shape_key_clear()
    lo = hi.copy(); lo.data = hi.data.copy(); lo.data.materials.clear(); sc.collection.objects.link(lo); bpy.context.view_layer.objects.active = lo
    def thin(n):
        k = n / max(len(lo.data.polygons), 1)
        if k < 1: m = lo.modifiers.new('D', 'DECIMATE'); m.ratio = k; m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='D')
    bm = bmesh.new(); bm.from_mesh(lo.data); bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.004)
    seen = set()   # drop what is too small to show: leaves, nails, knobs
    for v in bm.verts:
        if v in seen: continue
        isle, todo = [v], [v]; seen.add(v)
        while todo:
            for e in todo.pop().link_edges:
                for q in e.verts:
                    if q not in seen: seen.add(q); isle.append(q); todo.append(q)
        P = np.array([q.co for q in isle]); s = np.sort(np.ptp(P, axis=0))
        if s[2] < .5 or s[1] < .09: [setattr(q, 'tag', True) for q in isle]
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.tag], context='VERTS'); bm.to_mesh(lo.data); bm.free(); thin(60000)
    bm = bmesh.new(); bm.from_mesh(lo.data); tree = BVHTree.FromBMesh(bm); R = random.Random(3); dirs = []   # only what can be seen from above or beside
    for i in range(40):
        z = (i + .5) / 40; a = i * 2.39996; r = math.sqrt(1 - z * z); dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
    hid = []
    for f in bm.faces:
        c = f.calc_center_median(); n = f.normal
        if not any(tree.ray_cast(c + n * .02 * (1 if d.dot(n) > 0 else -1), d)[0] is None for d in dirs if d.dot(n) > .05): hid.append(f)
    bmesh.ops.delete(bm, geom=hid, context='FACES'); bm.to_mesh(lo.data); bm.free(); thin(tris)
    for p in lo.data.polygons: p.use_smooth = False
    bpy.ops.object.select_all(action='DESELECT'); lo.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    while lo.data.uv_layers: lo.data.uv_layers.remove(lo.data.uv_layers[0])
    lo.data.uv_layers.new(name='U'); bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.006, scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
    for m in hi.data.materials:
        if not m or not m.node_tree: continue
        t = m.node_tree; b = next((n for n in t.nodes if n.type == 'BSDF_PRINCIPLED'), None); out = next((n for n in t.nodes if n.type == 'OUTPUT_MATERIAL'), None)
        if not out: continue
        e = t.nodes.new('ShaderNodeEmission')
        if any(w in m.name for w in LAMPLIT): e.inputs[0].default_value = (1, .645, .095, 1)
        elif b:
            bc = b.inputs['Base Color']; e.inputs[0].default_value = bc.default_value
            if bc.links: t.links.new(bc.links[0].from_socket, e.inputs[0])
        t.links.new(e.outputs[0], out.inputs[0])
    m = bpy.data.materials.new('Lo'); m.use_nodes = True; lo.data.materials.append(m); nt = m.node_tree; sc.render.engine = 'CYCLES'; sc.cycles.samples = 8; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 4
    hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active = lo
    for kind, name in (('EMIT', 'c'), ('NORMAL', 'n')):
        im = bpy.data.images.new(name, T, T, float_buffer=False); im.colorspace_settings.name = 'sRGB' if name == 'c' else 'Non-Color'; tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = im; nt.nodes.active = tn
        kw = dict(normal_space='OBJECT') if kind == 'NORMAL' else {}
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=.3, max_ray_distance=.9, margin=4, **kw)
        im.filepath_raw = os.path.join(WORK, '%s_%s.png' % (key, name)); im.file_format = 'PNG'; im.save()
    d = lo.data; d.calc_loop_triangles(); L = np.array([t.loops for t in d.loop_triangles]).ravel(); V = np.array([v.co for v in d.vertices]); vi = np.array([l.vertex_index for l in d.loops]); U = np.array([u.uv for u in d.uv_layers[0].data])
    np.savez(os.path.join(WORK, key + '.npz'), v=V[vi[L]], uv=U[L]); print('MINI', key, len(L) // 3, 'tris, size', np.ptp(V, axis=0).round(1), flush=True)


# ---------------------------------------------------------------- the pine, as the map draws it, and the rest of what is not a building
INK = dict(PINE='#1F7F78', PINE2='#155E62', PINE3='#4FA897', WHITE='#FBFBF6', BROWN='#8A5038', RED='#D9533F', CREAM='#F6EFD9', GOLD='#FFD257', DARK='#8F2F4E', PAINT='#4C8DC0', GREY='#A9A7BE', GLASS='#2B2F63', RUST='#E8894A')
SWATCH = list(INK)


def pine(seed, tiers=4):
    """A snowy pine 1 m high: jagged skirts of boughs, snow lying on the upper half of every other bough. Triangles (corner, ink)."""
    R = random.Random(seed); F = []; n = 9; lean = Vector((R.uniform(-.02, .02), R.uniform(-.02, .02), 0))
    for k in range(5): a, b = k * math.tau / 5, (k + 1) * math.tau / 5; p = lambda a, z: Vector((.035 * math.cos(a), .035 * math.sin(a), z)); F += [((p(a, 0), p(b, 0), p(b, .2)), 'BROWN'), ((p(a, 0), p(b, .2), p(a, .2)), 'BROWN')]
    for t in range(tiers):
        z0, z1 = .10 + .205 * t, .46 + .18 * t; r = .30 * (1 - .22 * t); tip = Vector((0, 0, min(z1, 1))) + lean * (t + 1); off = R.uniform(0, 1)
        rim = []
        for i in range(n * 2): a = (i + off) * math.tau / (n * 2); q = r * (1 if i % 2 == 0 else .72) * R.uniform(.9, 1.1); rim.append(Vector((q * math.cos(a), q * math.sin(a), z0 + (0 if i % 2 == 0 else .045) + R.uniform(-.012, .012))) + lean * t)
        for i in range(n * 2):
            a, b = rim[i], rim[(i + 1) % (n * 2)]; j = i // 2; ink = 'PINE3' if j % 4 == 1 else 'PINE'; L = lambda s: (tip.lerp(a, s), tip.lerp(b, s))
            bands = [(0, .5, 'WHITE'), (.5, 1, ink)] if t == tiers - 1 else [(0, .5, ink), (.5, R.uniform(.78, .9), 'WHITE'), (.9, 1, ink)] if (j + t) % 2 == 0 else [(0, 1, ink)]
            s = 0
            for k, (_, e, col) in enumerate(bands):
                e = 1 if k == len(bands) - 1 else e; (a0, b0), (a1, b1) = L(s), L(e); F += [((a0, a1, b1), col)] + ([((a0, b1, b0), col)] if s else []); s = e
            F.append(((a, Vector((0, 0, z0 + .05)) + lean * t, b), 'PINE2'))
    return F


def birch():
    """A bare birch 1 m high: a pale trunk, boughs reaching up, snow along them."""
    F = []; R = random.Random(5)
    def limb(a, b, r0, r1, ink):
        d = (b - a).normalized(); u = d.orthogonal().normalized(); v = d.cross(u); P = lambda c, r, k: c + (u * math.cos(k * math.tau / 5) + v * math.sin(k * math.tau / 5)) * r
        for k in range(5): F.extend([((P(a, r0, k), P(a, r0, k + 1), P(b, r1, k + 1)), ink), ((P(a, r0, k), P(b, r1, k + 1), P(b, r1, k)), ink)])
    limb(Vector((0, 0, 0)), Vector((.02, 0, .5)), .030, .022, 'CREAM'); limb(Vector((.02, 0, .5)), Vector((0, .02, 1)), .022, .006, 'CREAM')
    for i in range(9):
        z = .32 + i * .068; a = i * 2.4; n = .30 * (1.1 - z * .7); p = Vector((.015, 0, z)); q = p + Vector((math.cos(a) * n, math.sin(a) * n, n * .95)); limb(p, q, .014, .005, 'BROWN' if i % 3 else 'CREAM'); limb(p.lerp(q, .35) + Vector((0, 0, .012)), q + Vector((0, 0, .008)), .012, .006, 'WHITE')
    return F


def maple():
    """A red maple 1 m high: a brown trunk under a crown of five leafy lumps with snow on them."""
    F = []; R = random.Random(9)
    for k in range(6): a, b = (Vector((math.cos(j * math.tau / 6) * .05, math.sin(j * math.tau / 6) * .05, 0)) for j in (k, k + 1)); up = Vector((0, 0, .5)); F.extend([((a, b, b + up), 'BROWN'), ((a, b + up, a + up), 'BROWN')])
    for x, y, z, r in ((0, 0, .74, .25), (.2, .04, .55, .19), (-.17, .12, .57, .19), (-.06, -.2, .54, .18), (.1, .2, .6, .17)):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)
        for v in bm.verts: v.co *= R.uniform(.9, 1.08); v.co += Vector((x, y, z))
        for f in bm.faces: F.append((tuple(v.co.copy() for v in f.verts), 'WHITE' if f.normal.z > .8 else 'RED' if R.random() > .25 else 'RUST'))
        bm.free()
    return F


def truck():
    """The keeper's pickup, its front to +y, at its real size: blue with a cream band, dark glass, an open bed, wheels that show, snow on hood and roof."""
    F = []; V3 = lambda x, y, z: Vector((x, y, z))
    def quad(a, b, c, d, ink): F.extend([((a, b, c), ink), ((a, c, d), ink)])
    def box(x0, x1, y0, y1, z0, z1, ink):
        P = [V3(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
        for q in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): quad(*(P[i] for i in q), ink)
    def slab(P, h, ink):   # a patch of snow, `h` thick, its edge sloping
        c = sum(P, Vector()) / len(P); T = [p.lerp(c, .12) + V3(0, 0, h) for p in P]
        for i in range(len(P)): j = (i + 1) % len(P); quad(P[i], P[j], T[j], T[i], ink); F.append(((T[i], T[j], c + V3(0, 0, h)), ink))
    side = [(.90, .34), (.96, .50), (.97, .90), (.95, 1.10)]; inks = ('PAINT', 'CREAM', 'PAINT', 'PAINT')
    ring = [(2.02, .93, 1.16), (1.92, .98, 1.20), (.50, 1, 1.33), (-.82, 1, 1.33), (-2.30, 1, 1.28), (-2.36, .97, 1.26)]   # along it: y, how wide, how high its shoulders
    for s in (1, -1):
        for (y0, w0, t0), (y1, w1, t1) in zip(ring, ring[1:]):
            a = [V3(s * x * w0, y0, z) for x, z in side] + [V3(s * .84 * w0, y0, t0)]; b = [V3(s * x * w1, y1, z) for x, z in side] + [V3(s * .84 * w1, y1, t1)]
            for k in range(4): quad(a[k], b[k], b[k + 1], a[k + 1], inks[k])
    for y, w, t in (ring[0], ring[-1]):   # nose and tailgate
        for (x0, z0), (x1, z1), ink in zip(side + [(.84, t)], (side + [(.84, t)])[1:], inks): quad(V3(-x0 * w, y, z0), V3(x0 * w, y, z0), V3(x1 * w, y, z1), V3(-x1 * w, y, z1), ink)
    for (y0, w0, t0), (y1, w1, t1) in zip(ring[:2], ring[1:3]): quad(V3(-.84 * w0, y0, t0), V3(.84 * w0, y0, t0), V3(.84 * w1, y1, t1), V3(-.84 * w1, y1, t1), 'PAINT')   # the hood
    box(-.74, .74, -2.26, -.84, .70, .74, 'GREY')   # the bed: its floor, then its walls inside and their rims
    for s in (1, -1): quad(V3(s * .74, -.84, .74), V3(s * .74, -2.24, .74), V3(s * .74, -2.24, 1.28), V3(s * .74, -.84, 1.32), 'PAINT'); quad(V3(s * .74, -.84, 1.32), V3(s * .74, -2.24, 1.28), V3(s * .84, -2.30, 1.28), V3(s * .84, -.82, 1.33), 'PAINT'); box(s * .74 if s < 0 else .5, -.5 if s < 0 else .74, -2.0, -1.4, .74, 1.0, 'PAINT')
    quad(V3(-.74, -2.24, .74), V3(.74, -2.24, .74), V3(.74, -2.24, 1.28), V3(-.74, -2.24, 1.28), 'PAINT'); quad(V3(-.84, -2.36, 1.26), V3(.84, -2.36, 1.26), V3(.74, -2.24, 1.28), V3(-.74, -2.24, 1.28), 'PAINT')
    low = [V3(-.86, .52, 1.32), V3(.86, .52, 1.32), V3(.86, -.82, 1.32), V3(-.86, -.82, 1.32)]; top = [V3(-.69, -.06, 1.84), V3(.69, -.06, 1.84), V3(.69, -.72, 1.84), V3(-.69, -.72, 1.84)]   # the cab
    mid = V3(0, -.3, 1.5)
    for i in range(4):
        j = (i + 1) % 4; q = [low[i], low[j], top[j], top[i]]; quad(*q, 'PAINT'); c = sum(q, Vector()) / 4; n = (q[1] - q[0]).cross(q[3] - q[0]).normalized(); n = n if n.dot(c - mid) > 0 else -n
        quad(*(c + (p - c) * .80 + n * .015 for p in q), 'GLASS')
    quad(*top, 'PAINT'); quad(V3(-.97, -.80, 1.33), V3(.97, -.80, 1.33), V3(.97, -.86, 1.33), V3(-.97, -.86, 1.33), 'PAINT'); quad(V3(-.84, -.84, .74), V3(.84, -.84, .74), V3(.84, -.84, 1.33), V3(-.84, -.84, 1.33), 'PAINT')
    for y in (1.22, -1.62):
        for s in (1, -1):
            n = 14; R = lambda k, r, x: V3(s * x, y + r * math.cos(k * math.tau / n), .40 + r * math.sin(k * math.tau / n))
            for k in range(n): quad(R(k, .41, .70), R(k + 1, .41, .70), R(k + 1, .41, 1.03), R(k, .41, 1.03), 'GLASS'); F.append(((R(k, .41, 1.03), R(k + 1, .41, 1.03), V3(s * 1.03, y, .40)), 'GLASS')); F.append(((R(k, .23, 1.045), R(k + 1, .23, 1.045), V3(s * 1.045, y, .40)), 'CREAM'))
    box(-.96, .96, 2.02, 2.20, .42, .64, 'GREY'); box(-.96, .96, -2.54, -2.36, .42, .64, 'GREY'); box(-.52, .52, 2.0, 2.05, .74, 1.02, 'GREY')
    for s in (1, -1): box(*sorted((s * .58, s * .84)), 2.0, 2.06, .76, 1.02, 'GOLD'); box(*sorted((s * .74, s * .95)), -2.40, -2.3, .72, 1.02, 'RED'); box(*sorted((s * .96, s * 1.20)), .30, .42, 1.28, 1.48, 'GREY')
    blob = lambda cx, cy, rx, ry, z, seed: [V3(cx + rx * math.cos(a) * r, cy + ry * math.sin(a) * r, z(cy + ry * math.sin(a) * r)) for i in range(12) for a, r in [(i * math.tau / 12, random.Random(seed * 50 + i).uniform(.78, 1.05))]]
    slab(blob(-.06, -.40, .56, .27, lambda y: 1.84, 1), .07, 'WHITE'); slab(blob(-.22, 1.22, .56, .54, lambda y: 1.335 - (y - .5) * .0915, 2), .06, 'WHITE'); slab(blob(.1, -1.02, .52, .14, lambda y: .745, 3), .12, 'WHITE')
    return F


def flag():
    """The flag at the end of the way, 1 m high: a pole with a knob and a red pennant that waves."""
    F = []; n = 8
    for k in range(n): a, b = k * math.tau / n, (k + 1) * math.tau / n; p = lambda a, z, r=.028: Vector((r * math.cos(a), r * math.sin(a), z)); F += [((p(a, 0), p(b, 0), p(b, .96)), 'CREAM'), ((p(a, 0), p(b, .96), p(a, .96)), 'CREAM'), ((p(a, .96, .055), p(b, .96, .055), Vector((0, 0, 1.05))), 'GOLD'), ((p(b, .96, .055), p(a, .96, .055), Vector((0, 0, .9))), 'GOLD')]
    w = lambda x: .05 * math.sin(x * 9); S = 8; top, low = lambda x: .93 - x * .22, lambda x: .42 + x * .24
    for i in range(S):
        a, b = .62 * i / S, .62 * (i + 1) / S
        for s in (.022, -.022): q = [Vector((a, w(a) + s, low(a))), Vector((b, w(b) + s, low(b))), Vector((b, w(b) + s, top(b))), Vector((a, w(a) + s, top(a)))]; q = q if s < 0 else q[::-1]; F += [((q[0], q[1], q[2]), 'RED'), ((q[0], q[2], q[3]), 'RED')]
        for f, d in ((top, 1), (low, -1)): q = [Vector((a, w(a) - .022, f(a))), Vector((b, w(b) - .022, f(b))), Vector((b, w(b) + .022, f(b))), Vector((a, w(a) + .022, f(a)))][::d]; F += [((q[0], q[1], q[2]), 'RED'), ((q[0], q[2], q[3]), 'RED')]
    return F


def join():
    sys.path.insert(0, os.path.join(M, '..', '..', 'tools')); src = open(os.path.join(M, '..', '..', 'tools', 'bake_tourist_map.py'), encoding='utf8').read(); g = {'np': np}
    exec(src[src.index('rgb = lambda h'):src.index('M = 6.9')], g); LIT, LAB, lab = g['LIT'], g['LITLAB'], g['lab']
    keys = [k for k in WANT if os.path.exists(os.path.join(WORK, k + '.npz'))]; n = 8; rows = math.ceil((len(keys) + 1) / n); S = n * T; H = rows * T; C = np.zeros((H, S, 3)); Q = np.full((H, S, 3), 128.); missing = [k for k in WANT if k not in keys]; print('missing:', missing)
    def load(f): im = bpy.data.images.load(f); im.colorspace_settings.name = 'Non-Color'; a = np.empty(T * T * 4, 'f4'); im.pixels.foreach_get(a); return a.reshape(T, T, 4)[..., :3] * 255
    def soft(a, r=1):   # a median, so the inks fall in patches and not in specks
        k = np.stack([np.roll(np.roll(a, i, 0), j, 1) for i in range(-r, r + 1) for j in range(-r, r + 1)]); return np.median(k, 0)
    bpy.ops.wm.read_factory_settings(use_empty=True); objs = []
    mat = bpy.data.materials.new('Mini')
    def put(name, V, U, soft=True):   # a building's corners are shared, its light is on the sheet; what is modelled here has its own flat faces
        V, U = np.asarray(V, float), np.asarray(U, float); ix = np.arange(len(V))
        if soft: _, first, ix = np.unique(np.c_[V, U].round(5), axis=0, return_index=True, return_inverse=True); ix = ix.ravel(); V, U = V[first], U[first]
        T3 = [t for t in ix.reshape(-1, 3).tolist() if len(set(t)) == 3]; me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], T3); uv = me.uv_layers.new(name='U').data; uv.foreach_set('uv', U[[l.vertex_index for l in me.loops]].astype('f4').ravel())
        me.polygons.foreach_set('use_smooth', [soft] * len(me.polygons)); me.materials.append(mat); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for i, k in enumerate(keys):
        x, y = i % n * T, i // n * T; c = soft(load(os.path.join(WORK, k + '_c.png'))); hi, lo = c.max(-1), c.min(-1); gold = (abs(c - np.array([210, 168, 88])).sum(-1) < 0)
        lamp = (c[..., 0] > 245) & (abs(c[..., 1] - 209) < 14) & (c[..., 2] < 110)
        glass = (hi - lo < 44) & (c[..., 1] >= c[..., 0] + 8) & (c[..., 1] >= c[..., 2] + 3) & (hi > 112) & (hi < 205)
        if k == 'cabin': c = np.where((hi < 170)[..., None], np.clip(c * 1.75 + 14, 0, 255), c)
        m = c.mean(-1, keepdims=True); L = lab(np.clip(m + (c - m) * 1.35, 0, 255)); L[..., 0] = L[..., 0] * .92 + 6
        ink = LIT[((L[..., None, :] - LAB) ** 2 * np.array([.7, 1.3, 1.3])).sum(-1).argmin(-1)].copy(); ink[glass | lamp] = (255, 210, 87); C[y:y + T, x:x + T] = ink; Q[y:y + T, x:x + T] = load(os.path.join(WORK, k + '_n.png'))
        z = np.load(os.path.join(WORK, k + '.npz')); put(k, z['v'], (z['uv'] * T + (x, y)) / (S, H))
    i = len(keys); x, y = i % n * T, i // n * T; cell = T // 4   # the plain inks, for what is modelled here; its light comes from its own faces (a grey of 128 says so)
    for j, k in enumerate(SWATCH): C[y + j // 4 * cell:y + (j // 4 + 1) * cell, x + j % 4 * cell:x + (j % 4 + 1) * cell] = [int(INK[k][q:q + 2], 16) for q in (1, 3, 5)]
    at = lambda k: ((x + (SWATCH.index(k) % 4 + .5) * cell) / S, (y + (SWATCH.index(k) // 4 + .5) * cell) / H)
    for name, F in [('pine%d' % s, pine(s + 2)) for s in range(3)] + [('flag', flag()), ('car', truck()), ('birch', birch()), ('maple', maple())]: put(name, [v for f, _ in F for v in f], [at(k) for _, k in F for _ in range(3)], False)
    for a, f in ((C, 'minimap_ink'), (Q, 'minimap_normal')):
        im = bpy.data.images.new(f, S, H); im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_set(np.dstack([a / 255, np.ones((H, S))]).astype('f4').ravel()); im.filepath_raw = os.path.join(WORK, f + '.png'); im.file_format = 'PNG'; im.save()
    bpy.ops.export_scene.gltf(filepath=os.path.join(WORK, 'minimap.glb'), export_materials='NONE', export_normals=True, export_yup=True); print('JOINED', len(keys), 'minis', S, H)


if STEP == 'join': join()
else:
    for k in ONLY or WANT: mini(k)
