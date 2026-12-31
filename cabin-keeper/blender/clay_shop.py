"""
A whole shop in clay: big pieces (Big), and a Shop that sculpts each thing once, copies it to its places, bakes the lot onto
one map and writes the glb. Used by build_diner.py, build_diner_inside.py and build_cafe.py; the clay itself is clay_kit.py.
Metres, Blender's axes, the shop's own space (front wall at y 0 facing -Y, z 0 the ground); a piece is built facing -Y.
"""
import bpy, math, os, sys, time
import numpy as np
from clay_kit import *
from clay_kit import _words as clay_words
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
def opt(k, d=None): return A[A.index(k) + 1] if k in A else d
OUT = opt('--out', os.path.join(HERE, '..', '..', 'godot', 'assets', 'models'))

class Big(Clay):
    """A Clay whose parts are given in real metres and sculpted at 1/S, so lumps, soft edges and creases grow with it."""
    def __init__(s, name, S, vox, tris): super().__init__(name, vox, tris); s.S = S
    def at(s, t=(0, 0, 0), ax=0, ay=0, az=0): return super().at(tuple(v / s.S for v in t), ax, ay, az)
    def P(s, d, col, box, k=.003):
        S = s.S; c = dress(col, box)
        super().P(lambda x, y, z: d(x * S, y * S, z * S) / S, lambda x, y, z: c(x * S, y * S, z * S), tuple(v / S for v in box), max(k / S, .0022))
def shade(a, b, f=5, t=.4): return lambda x, y, z: mix(paint(len(x), a), b, t * ss(noise(x, y, z, f), -.1, 1))
def stony(a, b, f=6, t=.35): return of(shade(a, b, f, t), 'stone')
def cull(o, bad):   # drop the faces nobody can see: bad(centres, normals) -> mask, in the mesh's own metres
    import bmesh
    me = o.data; n = len(me.polygons); c, nn = np.empty(n * 3), np.empty(n * 3); me.polygons.foreach_get('center', c); me.polygons.foreach_get('normal', nn)
    m = bad(c.reshape(-1, 3), nn.reshape(-1, 3)); bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(m)[0]], context='FACES'); bm.to_mesh(me); bm.free()
def principled(name, h, rough):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*rgb(h), 1); b.inputs['Roughness'].default_value = rough; return m, b
def glowmat(name, h, s): m, b = principled(name, h, .4); b.inputs['Emission Color'].default_value = (*rgb(h), 1); b.inputs['Emission Strength'].default_value = s; return m
def clearglass(): return bpy.data.materials.get('ClearGlass') or principled('ClearGlass', 0xCFE3EA, .05)[0]   # shop.gd makes it see-through
def mesh_of(name, V, Fc):
    me = bpy.data.meshes.new(name); me.from_pydata(V, [], Fc); me.update(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o
def boxes(name, B):   # (centre x, y, bottom z, size x, y, z)
    V, Fc = [], []
    for x, y, z, a, b, h in B: n = len(V); V += [(x + i * a / 2, y + j * b / 2, z + k * h) for i in (-1, 1) for j in (-1, 1) for k in (0, 1)]; Fc += [tuple(n + i for i in f) for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3))]
    return mesh_of(name, V, Fc)

class Shop:
    def __init__(s, name): s.name, s.pieces, s.glow, s.sign = name, {}, [], None
    def piece(s, name, S, tris, *places, vox=.003, hide=None, block=False):
        """places: (x, y, z, yaw[, scale]). hide(x, y, z, normals): faces to drop. block: it stands on the ground outside, with a hull."""
        def reg(f): s.pieces[name] = (f, S, tris, places, vox, hide, block); return f
        return reg
    def glows(s, name, col, power, S, tris, *places):
        def reg(f): s.glow.append((name, col, power, S, tris, places, f)); return f
        return reg
    def build(s, file, glass=None, solids=None, door=None, views=None, movers={}, size=4096):
        """Writes <file>.glb: NoCol<name> (one baked material), NoCol<name>Glow, NoCol<name>Glass, `solids()` for what you walk
        into, Block_ hulls. door: (hinge, pane from, pane to, leaf from, leaf to): the piece 'door' hangs on ShopDoor (pane None, None: a solid one).
        movers: piece -> node name: a piece the game moves, its own mesh with its origin at its place; a list of names, one a place, shares it. A glow's material -> node name: that glow by itself."""
        t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); clay_words.clear(); only_ = opt('--only'); want = only_.split(',') if only_ else None; prev = opt('--preview'); his, tris, info = [], [], {}
        for n, (f, S, tr, places, vox, hide, block) in s.pieces.items():
            if want and not any(n.startswith(w) for w in want): continue
            c = Big(n, S, vox, tr); f(c); o = sculpt(c); low = o['low'] * S
            if hide: cull(o, lambda q, nn: hide(q[:, 0] * S, q[:, 1] * S, q[:, 2] * S + low, nn))
            his.append(o); tris.append(tr); info[n] = (S, low, places); print('sculpted %-12s %7d faces x%d  %.0fs' % (n, len(o.data.polygons), len(places), time.time() - t0), flush=True)
        glow, mats = [], {}
        for i, (n, h, p, S, tr, places, f) in enumerate(s.glow):
            if want and 'glow' not in want: continue
            c = Big('glow%d' % i, S, .0032, tr); f(c); o = sculpt(c); only(o); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tr / 2 / len(o.data.polygons)); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
            if n not in mats: mats[n] = glowmat(n, h, p)
            o.data.color_attributes.remove(o.data.color_attributes['Col']); o.data.materials.append(mats[n]); info[o.name] = (S, o['low'] * S, places); glow.append(o)
        def spread(o, key):   # a copy of the piece in each of its places
            S, low, places = info[key]; out = []
            for p in places:
                k = p[4] if len(p) > 4 else 1; q = o.copy(); bpy.context.collection.objects.link(q); q.location = (p[0], p[1], p[2] + low * k); q.rotation_euler = (0, 0, math.radians(p[3])); q.scale = (S * k,) * 3; out.append(q)
            bpy.data.objects.remove(o); return out
        if prev: return preview([q for o in his for q in spread(o, o.name)], [q for o in glow for q in spread(o, o.name)], prev, views)
        los = bake(his, tris, size, s.name); print('baked %.0fs' % (time.time() - t0), flush=True); out, blocks, near = [], [], []
        def join(obs, name):
            for o in obs: o.data = o.data.copy()
            only(*obs); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = o.data.name = name; return o
        if door:
            at, a, b, la, lb = door; hinge = bpy.data.objects.new('ShopDoor', None); bpy.context.collection.objects.link(hinge); hinge.location = at
            leaf = join(spread(los.pop('door'), 'door'), 'NoColDoor'); cube = lambda n, a, b: boxes(n, [((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, a[2], b[0] - a[0], b[1] - a[1], b[2] - a[2])])
            wall = cube('Block_door-convcolonly', la, lb); pane = [cube('NoColDoorGlass', a, b)] if a else []; [q.data.materials.append(clearglass()) for q in pane]; bpy.context.view_layer.update()
            for o in (leaf, *pane, wall): o.parent = hinge; o.matrix_parent_inverse = hinge.matrix_world.inverted()
            near = [hinge, leaf, *pane, wall]
        all_ = []
        for n, node in movers.items():
            if n in mats: continue
            S, low, places = info[n]; o, *more = spread(los.pop(n), n); [bpy.data.objects.remove(q) for q in more]; o.data = o.data.copy(); only(o); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); names = [node] if isinstance(node, str) else node
            at = places[0][:3]; o.data.transform(Matrix.Translation([-v for v in at])); o.location = at; o.name = o.data.name = names[0]; near.append(o)
            for p, m in zip(places[1:], names[1:]): q = o.copy(); bpy.context.collection.objects.link(q); q.name = m; q.location = p[:3]; near.append(q)   # the same mesh, not turned
        for n, o in list(los.items()):
            q = spread(o, n)
            if s.pieces[n][6]:
                from build_shop_props import hull
                for p in q: only(p); p.data = p.data.copy(); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); p.name = n; b = hull(p); b.name = 'Block_%s-convcolonly' % n; blocks.append(b)
            all_ += q
        for o in [o for o in glow if o.data.materials[0].name in movers]: glow.remove(o); n = movers[o.data.materials[0].name]; near.append(join(spread(o, o.name), n))   # a glow the game moves
        out = ([join(all_, 'NoCol' + s.name)] if all_ else []) + ([join([q for o in list(glow) for q in spread(o, o.name)], 'NoCol%sGlow' % s.name)] if glow else [])
        if glass: g = glass(); [o.data.materials.append(clearglass()) for o in g]; out.append(join(g, 'NoCol%sGlass' % s.name))
        if s.sign: from clay_signs import board; out.append(board(s.sign))
        more = solids() if solids else []   # one object, or a list (build_village.py)
        only(*out, *near, *blocks, *(more if isinstance(more, list) else [more]))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, file + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
        print('SHOP OK: %s, %s triangles, %.0f s' % (file, ' + '.join(str(sum(len(p.vertices) - 2 for p in o.data.polygons)) for o in out), time.time() - t0), flush=True)

def preview(his, glow, path, views):   # views: {name: (eye, look)}
    from mathutils import Vector
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'VERTEX'; sh.show_shadows = False; sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    for o in glow:
        if 'Col' not in o.data.color_attributes: a = o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); b = next(n for n in o.data.materials[0].node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); a.data.foreach_set('color', list(b.inputs['Base Color'].default_value) * len(o.data.vertices))
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); bpy.context.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 22; cam.data.clip_start = .02
    for k in opt('--views', ','.join(views)).split(','):
        e, l = views[k]; cam.location = e; cam.rotation_euler = (Vector(l) - Vector(e)).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = path + '_' + k + '.png'; bpy.ops.render.render(write_still=True)
