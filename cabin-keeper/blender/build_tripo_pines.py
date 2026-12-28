"""
Kevin's Tripo Studio pine, and a family of pines grown from it. The paint and the facets stay as he made them.

  blender.exe -b --factory-startup --python build_tripo_pines.py -- prep <raw.glb> <name>
      a raw Studio download (up to 5M faces) to tripo/<name>.glb: cut to PREP_TRIS, unwrapped afresh, its colour baked on
  blender.exe -b --factory-startup --python build_tripo_pines.py -- build <out_dir> [--preview <png>]
      tripo/pine_kevin1.glb to pines_tripo.glb (copy it to godot/assets/models)
  blender.exe -b --factory-startup --python build_tripo_pines.py -- yard <out_dir>
      the pines the keeper can fell (felling.gd): yard_pines.glb (each a Foot and a Crown, the trunk between them left out; the
      Crown again in Bough pieces, which come off when it is cut up; and the clumps of snow the boughs drop)
      and yard_boles.json (that missing trunk as a grid of radii and colours, which trunk_cut.gd builds and the axe carves)

Node names and foot-at-the-origin follow build_trees.py, so the scatterers need no change. Every kind shares one texture;
how much snow each carries is Pines.TRIPO_SNOW (pine_tripo.gdshader).

  Tree_pine1  his tree as it is            Tree_pine5  a full, round fir
  Tree_pine2  tall and slender             Tree_pine6  twin-topped
  Tree_pine3  short and wide               Tree_pine7  wind-swept
  Tree_pine4  old: a bare, crooked trunk   Tree_pine8  squat, its boughs weighed down with snow
  Tree_young  a sapling                    Tree_far    the distant stand-in; Tree_pine1_far to 8: the same, grown into each kind
"""
import bpy, bmesh, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
A = sys.argv[sys.argv.index('--') + 1:]
PREVIEW = os.path.abspath(A[A.index('--preview') + 1]) if '--preview' in A else None
TEX = 2048
PREP_TRIS = 7000
FAR_TRIS = 1300
CROWN = .12   # where the lowest bough tips hang, in the 1 m tree


def only(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def load(path):
    """The download as one mesh, 1 m tall, the trunk's foot at the origin."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    ms = [o for o in new if o.type == 'MESH']
    only(ms[0])
    for o in ms: o.select_set(True)
    if len(ms) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
    only(o); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for x in new:   # its empties would keep the names the new trees need
        try:
            if x != o: bpy.data.objects.remove(x)
        except ReferenceError: pass   # joined into o
    o.name = o.data.name = 'source'
    co = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    z0, h = co[:, 2].min(), np.ptp(co[:, 2])
    foot = co[co[:, 2] < z0 + h * .04]
    c = (foot.max(0) + foot.min(0)) / 2
    o.data.vertices.foreach_set('co', ((co - [c[0], c[1], z0]) / h).ravel()); o.data.update()
    return o


def light(hi, name, tris):
    lo = hi.copy(); lo.data = hi.data.copy(); lo.name = lo.data.name = name + 'Mesh'
    bpy.context.collection.objects.link(lo); only(lo)
    if lo.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.remove_doubles(threshold=1e-6)   # Tripo splits its UV seams: weld them, or the cut tears holes
    bpy.ops.object.mode_set(mode='OBJECT')
    d = lo.modifiers.new('d', 'DECIMATE'); d.ratio = min(1, tris / len(lo.data.polygons)); d.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier='d')
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.003)
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(25))   # keeps the model's facets crisp
    return lo


def bake(hi, lo, name, size=TEX):
    """The download's colour, copied without light."""
    for m in hi.data.materials:
        nt = m.node_tree
        b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
        e = nt.nodes.new('ShaderNodeEmission')
        nt.links.new(b.inputs['Base Color'].links[0].from_socket, e.inputs['Color']); nt.links.new(e.outputs[0], out.inputs['Surface'])
    lo.data.materials.clear()
    m = bpy.data.materials.new('TripoPine'); m.use_nodes = True; lo.data.materials.append(m)
    img = bpy.data.images.new('TripoPine_' + name, size, size, alpha=False)
    nt = m.node_tree; t = nt.nodes.new('ShaderNodeTexImage'); t.image = img; nt.nodes.active = t
    only(lo); hi.select_set(True)
    bpy.ops.object.bake(type='EMIT', use_selected_to_active=True, cage_extrusion=.015, max_ray_distance=.04, margin=8)
    img.pack()
    b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Roughness'].default_value = .92
    nt.links.new(t.outputs['Color'], b.inputs['Base Color'])


# ------------------------------------------------------------------------------------------------- the family

def ramp(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def grow(P, rad=lambda z: 1.0, trunk=1.0, lift=0.0, twist=(0, 0, 0), uneven=0.0, seed=0, wind=0.0, bend=0.0, crook=0.0, droop=0.0):
    """The 1 m tree's points P, reshaped. rad(z): crown width by height; lift: bare trunk grown in under the crown;
    twist: (amount, waves, phase) turns the tiers against each other; uneven: boughs longer and shorter round the tree;
    wind: boughs stream toward +X; bend, crook: the trunk's curve; droop: boughs weighed down toward their tips."""
    x, y, z = P.T.copy(); r = np.hypot(x, y); a = np.arctan2(y, x)
    bough = ramp(.05, .10, r) * ramp(CROWN - .02, CROWN + .03, z)   # 0 on the trunk and its roots, 1 out on the boughs
    up = np.clip((z - CROWN) / (1 - CROWN), 0, 1)
    if uneven:   # smooth round the tree and up it, so a bough stretches whole
        f = sum(np.sin(a * k + z * m + seed * n) for k, m, n in ((1, 9, 1.7), (2, -14, 2.9), (3, 21, 4.3))) / 3
        r = r * (1 + bough * uneven * f)
    r = r * (trunk + (rad(up) - trunk) * bough)
    z = z - droop * r * bough
    a = a + twist[0] * np.sin(up * twist[1] + twist[2]) * ramp(CROWN, CROWN + .1, z)
    x, y = r * np.cos(a), r * np.sin(a)
    if wind:
        x = x * (1 + bough * wind * np.tanh(x * 12)) + bough * wind * .10 * up
    if lift: z = np.where(z < .05, z, z + lift * ramp(.05, CROWN, np.maximum(z, 0)))
    h = z / max(z.max(), 1e-6)
    x = x + bend * h ** 2 + crook * np.sin(h * 7.5) * h
    y = y + crook * .7 * np.sin(h * 5.2 + 1) * h
    return np.stack([x, y, z], 1)


def brown_trunk(o):
    """Paints the snow on the trunk and its roots, and the near-black paint up under the boughs, the trunk's own brown
    (on the sparse-snow kinds the snow came out green, and the old pine's bare trunk shows its upper part)."""
    me = o.data; img = next(n.image for n in me.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE'); w, h = img.size
    px = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(h, w, 4)
    trunk, edge, other = np.zeros((3, h, w), bool); uvs = me.uv_layers.active.data
    for f in me.polygons:
        wood = all(math.hypot(*me.vertices[i].co[:2]) < (.16 if me.vertices[i].co.z < .112 else .065) and me.vertices[i].co.z < .34 for i in f.vertices)
        t = np.array([uvs[i].uv for i in f.loop_indices]) * (w, h) - .5; grow_px = 3 if wood else 0   # its bleed margin too
        x0, y0 = np.maximum(np.floor(t.min(0)).astype(int) - grow_px, 0); x1, y1 = np.ceil(t.max(0)).astype(int) + grow_px + 1
        Y, X = np.mgrid[y0:min(y1, h), x0:min(x1, w)]; depth = np.full(X.shape, np.inf)   # px inside the face
        (ax, ay), (bx, by), (cx, cy) = t; turn = 1 if (bx - ax) * (cy - ay) - (by - ay) * (cx - ax) > 0 else -1
        for (px0, py0), (px1, py1) in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            e = math.hypot(px1 - px0, py1 - py0) or 1
            depth = np.minimum(depth, turn * ((px1 - px0) * (Y - py0) - (py1 - py0) * (X - px0)) / e)
        at = np.s_[y0:y0 + X.shape[0], x0:x0 + X.shape[1]]
        (trunk if wood else other)[at] |= depth >= 0
        if wood: edge[at] |= depth >= -grow_px
    print('shared texels', (trunk & other).sum()); trunk |= edge & ~other; c = px[trunk][:, :3]; red = c[:, 0] / np.maximum(c[:, 1:].max(1), 1e-3)
    brown = np.median(c[red > 1.5], 0); t = (ramp(1.15, 1.5, red) * ramp(.16, .28, c[:, 0]))[:, None]
    px[trunk, :3] = c * t + brown * (1 - t)
    img.pixels.foreach_set(px.ravel()); img.update(); img.pack()
    print('trunk: %d of %d texels painted brown %s' % ((red < 1.3).sum(), len(c), brown.round(2)))
    assert (red < 1.3).any() and brown[0] > 1.4 * brown[1]


def mesh_of(base, name, P=None, keep=None):
    """A copy of the base tree's mesh with its points moved to P; only faces with every corner in `keep`."""
    o = base.copy(); o.data = base.data.copy(); o.name = o.data.name = name
    bpy.context.collection.objects.link(o)
    if P is not None: o.data.vertices.foreach_set('co', np.asarray(P, np.float64).ravel()); o.data.update()
    if keep is not None:
        bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[v for v, k in zip(bm.verts, keep) if not k], context='VERTS'); bm.to_mesh(o.data); bm.free()
    return o


def joined(a, b):
    only(a); b.select_set(True); bpy.ops.object.join(); return a


def family(base):
    """[(node, height in metres, mesh object in the 1 m tree)]"""
    full = mesh_of(base, 'full'); full.data.materials[0] = base.data.materials[0].copy()   # bake() rewires its material
    far = light(full, 'Tree_far', FAR_TRIS); bake(full, far, 'far', 512); bpy.data.objects.remove(full)
    points = lambda o: np.array([v.co for v in o.data.vertices], np.float64)
    KINDS = [
        ('Tree_pine1', 4.8, dict()),
        ('Tree_pine2', 5.9, dict(rad=lambda u: .60 + .1 * u, trunk=.72, twist=(.9, 9, .4), uneven=.16, seed=2)),
        ('Tree_pine3', 3.8, dict(rad=lambda u: 1.5 - .15 * u, trunk=1.2, twist=(-.8, 7, 1.1), uneven=.14, seed=3, droop=.06)),
        ('Tree_pine4', 5.6, dict(rad=lambda u: .92, trunk=.95, lift=.22, twist=(.8, 8, 2.0), uneven=.22, seed=4, crook=.035)),
        ('Tree_pine5', 4.6, dict(rad=lambda u: .92 + .75 * np.sin(np.pi * np.clip(u, 0, 1)) ** 1.2, trunk=1.0, twist=(.45, 11, .2), uneven=.08, seed=5)),
        ('Tree_pine7', 4.7, dict(rad=lambda u: .95, twist=(-.5, 8, .9), uneven=.12, seed=7, wind=.6, bend=.2)),
        ('Tree_pine8', 3.3, dict(rad=lambda u: 1.6 + .2 * u, trunk=1.4, twist=(.8, 6, 2.6), uneven=.12, seed=8, droop=.24)),
    ]
    # every kind as it is near by, and its distant stand-in: the light tree (Tree_far) grown by the same recipe, so it keeps its shape as you come closer
    out = []
    for src, end in ((base, ''), (far, '_far')):
        P = points(src)
        out += [(name + end, h, mesh_of(src, name + end + 'Mesh', grow(P, **k))) for name, h, k in KINDS]
        # twin-topped: the crown's upper half again, smaller, leaning out of the main one's shoulder
        Q = grow(P, rad=lambda u: 1.0, twist=(1.0, 8, 3.1), uneven=.12, seed=6, bend=-.05)
        top = P[:, 2] > .50; k = .70; T = grow(P, twist=(-1.0, 10, .5), uneven=.15, seed=16)
        T = np.stack([T[:, 0] * k, T[:, 1] * k, (T[:, 2] - .50) * k], 1)
        T = np.stack([T[:, 0] + T[:, 2] * .22 + .10, T[:, 1] + .02, T[:, 2] + .44], 1)
        out.append(('Tree_pine6' + end, 5.0, joined(mesh_of(src, 'Tree_pine6%sMesh' % end, Q), mesh_of(src, 'twin' + end, T, top))))
    P = points(base); r = np.hypot(P[:, 0], P[:, 1]); z = P[:, 2]
    # a sapling: the top few tiers of the tree, on a short thin trunk of its own
    cut = .56; Y = grow(P, rad=lambda u: 1.12, twist=(.6, 12, 1.7), uneven=.2, seed=9)
    Y = np.stack([Y[:, 0], Y[:, 1], Y[:, 2] - cut + .07], 1)
    S = np.stack([P[:, 0] * .42, P[:, 1] * .42, z * .62], 1)
    stem = (z < .30) & (r < np.where(z < .06, .2, .062))
    out.append(('Tree_young', 2.0, joined(mesh_of(base, 'Tree_youngMesh', Y, z > cut), mesh_of(base, 'stem', S, stem))))
    out.append(('Tree_far', 4.8, far))
    return out


# -------------------------------------------------------------------------------- the yard pines, made to be felled

BOLE = (.38, 1.30)      # metres up the trunk: the part the axe can reach
SEG, ROWS = 72, 64      # the bole's grid, round and up


def yard(base):
    """[(node, height in metres, mesh object)]: his tree and the short wide one, the crown carried up on a longer bare trunk so
    the axe and the eye get in under the boughs."""
    P = np.empty(len(base.data.vertices) * 3); base.data.vertices.foreach_get('co', P); P = P.reshape(-1, 3)
    return [('Tree_yard1', 5.6, mesh_of(base, 'Tree_yard1Mesh', grow(P, lift=.29))),
            ('Tree_yard2', 4.9, mesh_of(base, 'Tree_yard2Mesh', grow(P, rad=lambda u: 1.4 - .15 * u, trunk=1.05, lift=.37, twist=(-.8, 7, 1.1), uneven=.14, seed=3)))]


BANDS = 3


def clumps():
    """Three lumps of packed snow, as they slide off a bough: rounded, uneven, a little flat. About .12 m across."""
    from mathutils import Vector, noise
    root = bpy.data.objects.new('SnowClumps', None); bpy.context.collection.objects.link(root)
    m = bpy.data.materials.new('ClumpSnow'); m.use_nodes = True
    for k, sc_ in enumerate(((1.25, .95, .7), (1.0, 1.1, .8), (1.5, .8, .6))):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=.06)
        for v in bm.verts:
            d = v.co.normalized(); off = Vector((k * 7.3, 0, 0))
            lump = noise.noise(d * 1.6 + off) * .45 + noise.noise(d * 4.0 + off) * .16 + noise.noise(d * 9.0 + off) * .05
            v.co = Vector(c * q for c, q in zip(v.co * (1 + lump), sc_))
        for f in bm.faces: f.smooth = True
        me = bpy.data.meshes.new('SnowClump%d' % k); bm.to_mesh(me); bm.free(); me.materials.append(m)
        o = bpy.data.objects.new('SnowClump%d' % k, me); bpy.context.collection.objects.link(o); o.parent = root
    return root


def cut_out_bole(root):
    """Takes the bole out of the tree under `root`; returns the grid it was."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    o = root.children[0]; me = o.data; y0, y1 = BOLE
    co = np.array([v.co for v in me.vertices]); band = (co[:, 2] > y0 - .05) & (co[:, 2] < y1 + .05)
    assert np.hypot(co[band, 0], co[band, 1]).max() < .4, 'a bough hangs in the bole: lift the crown more'
    img = next(n.image for n in me.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE'); w, h = img.size
    px = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(h, w, 4)[:, :, :3]
    me.calc_loop_triangles(); tris = [t for t in me.loop_triangles]; uvs = me.uv_layers.active.data
    tree = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(t.vertices) for t in tris])
    R, C = [], []
    for j in range(ROWS + 1):
        z = y0 + (y1 - y0) * j / ROWS
        for i in range(SEG):
            a = i / SEG * math.tau; d = Vector((math.cos(a), math.sin(a), 0))
            at, _, f, _ = tree.ray_cast(d * .45 + Vector((0, 0, z)), -d)
            assert at and at.xy.length > .05, 'no trunk at %.2f m' % z
            t = tris[f]; A, B_, D = (me.vertices[k].co for k in t.vertices)
            n = (B_ - A).cross(D - A); k = n.length_squared
            wb = (at - A).cross(D - A).dot(n) / k; wc = (B_ - A).cross(at - A).dot(n) / k
            ua, ub, uc = (np.array(uvs[q].uv) for q in t.loops); u = ua * (1 - wb - wc) + ub * wb + uc * wc
            c = px[int(u[1] * h) % h, int(u[0] * w) % w]; c = np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
            R.append(round(at.xy.length, 4)); C += [round(float(q), 3) for q in c]
    parts = []
    for part, z, up in (('Foot', y0, True), ('Crown', y1, False)):
        q = o.copy(); q.data = me.copy(); q.name = q.data.name = root.name + part
        bpy.context.collection.objects.link(q); q.parent = root
        bm = bmesh.new(); bm.from_mesh(q.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, 1), clear_outer=up, clear_inner=not up)
        bm.to_mesh(q.data); bm.free(); parts.append(q)
        print('  %s%s %d tris' % (root.name, part, len(q.data.polygons)))
    # the crown in pieces, by height and side: whole facets, so together they are the crown
    crown = parts[1]; ctr = np.array([f.center for f in crown.data.polygons]); top = co[:, 2].max()
    up = np.clip(((ctr[:, 2] - y1) / (top - y1) * BANDS).astype(int), 0, BANDS - 1); side = ((np.arctan2(ctr[:, 1], ctr[:, 0]) / math.tau % 1) * 3).astype(int)
    for b in range(BANDS):
        for k in range(3):
            q = crown.copy(); q.data = crown.data.copy(); q.name = q.data.name = '%sBough%d' % (root.name, b * 3 + k)
            bpy.context.collection.objects.link(q); q.parent = root
            bm = bmesh.new(); bm.from_mesh(q.data); bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if up[f.index] != b or side[f.index] != k], context='FACES')
            mid = sum((v.co for v in bm.verts), Vector()) / len(bm.verts); bmesh.ops.translate(bm, vec=-mid, verts=bm.verts)
            bm.to_mesh(q.data); bm.free(); q.location = mid   # it turns about its own middle
    bpy.data.objects.remove(o)
    lo = min(v.co.z for v in parts[1].data.vertices if v.co.xy.length > .5)
    print('  bole radius %.3f-%.3f, lowest bough %.2f m' % (min(R), max(R), lo))
    return {'y0': y0, 'y1': y1, 'seg': SEG, 'rows': ROWS, 'r': R, 'c': C}


def finish(name, height, o):
    """Metres, the foot at the origin, crisp facets, under its node."""
    c = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get('co', c); c = c.reshape(-1, 3)
    c = (c - [0, 0, c[:, 2].min()]) * height / np.ptp(c[:, 2])
    o.data.vertices.foreach_set('co', c.ravel()); o.data.update()
    only(o); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(25))
    root = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(root); o.parent = root
    n = len(o.data.polygons); w = np.ptp(c[:, :2], axis=0)
    print('%-11s %5d tris  h %.2f  w %.2f x %.2f' % (name, n, height, *w))
    assert 300 < n < 12000 and w.max() < height * 1.25, name
    return root


def export(roots, path, images='AUTO'):
    assert all('.' not in r.name + ''.join(c.name for c in r.children) for r in roots), 'a name was taken: the game finds trees by name'
    bpy.ops.object.select_all(action='DESELECT')
    for r in roots:
        for o in [r, *r.children]: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_image_format=images, export_cameras=False, export_lights=False)
    print('PINES_OK %d' % len(roots))


bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 4
if A[0] == 'prep':
    hi = load(os.path.abspath(A[1])); lo = light(hi, A[2], PREP_TRIS); bake(hi, lo, A[2]); bpy.data.objects.remove(hi)
    export([finish(A[2], 1.0, lo)], os.path.join(HERE, 'tripo', A[2] + '.glb'))
    sys.exit()
base = load(os.path.join(HERE, 'tripo', 'pine_kevin1.glb')); only(base)
if base.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=1e-5)
bpy.ops.object.mode_set(mode='OBJECT')
base.data.materials[0].name = 'TripoPine'
brown_trunk(base)
if A[0] == 'yard':
    import json
    roots = [finish(*t) for t in yard(base)]; bpy.data.objects.remove(base)
    out = os.path.abspath(A[1])
    with open(os.path.join(out, 'yard_boles.json'), 'w') as f: json.dump({r.name: cut_out_bole(r) for r in roots}, f, separators=(',', ':'))
    roots.append(clumps())
    export(roots, os.path.join(out, 'yard_pines.glb'), 'NONE')   # the game paints them with pines_tripo.glb's texture: it is the same one
    sys.exit()
roots = [finish(*t) for t in family(base)]
bpy.data.objects.remove(base)
export(roots, os.path.join(os.path.abspath(A[1]), 'pines_tripo.glb'))
if PREVIEW:
    sc.cycles.samples = 32; sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[0].default_value = (.32, .4, .55, 1)
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); bpy.context.collection.objects.link(sun)
    sun.data.energy = 3; sun.rotation_euler = (math.radians(55), 0, math.radians(35))
    for i, r in enumerate(roots): r.location = ((i % 5) * 5.2, 0, -(i // 5) * 6.4)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); bpy.context.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 26
    cam.location = (10.4, -30, -.2); cam.rotation_euler = (math.radians(90), 0, 0)
    sc.render.resolution_x = 1500; sc.render.resolution_y = 780
    sc.render.filepath = PREVIEW; bpy.ops.render.render(write_still=True)
