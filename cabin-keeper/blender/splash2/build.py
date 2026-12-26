"""KC Interactive splash, second version: the game's own room, cat, cabin and pines. Run inside Blender: builds the whole scene.
Heights are metres, as in the game. The camera looks along +Y; the globe stands at x 0, y 0 on the table."""
import bpy, json, math, random, os
import numpy as np
from mathutils import Vector, Matrix, noise
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../../..'); M = ROOT + '/godot/assets/models/'
sc = bpy.context.scene; sc.timeline_markers.clear(); R = random.Random(7)
for c in list(bpy.data.collections): bpy.data.collections.remove(c)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for _ in range(3): bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
def coll(n, parent=None):
    c = bpy.data.collections.new(n); (parent or sc.collection).children.link(c); return c
C = {k: coll(k) for k in ('01 Room', '02 Table and props', '03 Globe', '04 Logo', '05 Mini world', '06 Biscuit', '07 Snow', '08 Lights', '09 Camera', '90 Library')}
def into(o, k):
    for u in list(o.users_collection): u.objects.unlink(o)
    C[k].objects.link(o); return o
def empty(n, k, loc=(0, 0, 0), size=.1):
    o = bpy.data.objects.new(n, None); o.empty_display_size = size; o.location = loc; C[k].objects.link(o); return o
def pbsdf(m): return next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
def mat(n, hexcol, rough=.8, **kw):
    m = bpy.data.materials.new(n); m.use_nodes = True; p = pbsdf(m)
    c = [int(hexcol[i:i + 2], 16) / 255 for i in (0, 2, 4)]; p.inputs['Base Color'].default_value = (*[((x + .055) / 1.055) ** 2.4 if x > .04 else x / 12.92 for x in c], 1); p.inputs['Roughness'].default_value = rough
    for k, v in kw.items(): p.inputs[k.replace('_', ' ')].default_value = v
    return m
def mesh(n, v, f, m, k, smooth=False):
    me = bpy.data.meshes.new(n); me.from_pydata(v, [], f); me.update(); o = bpy.data.objects.new(n, me)
    for x in (m if isinstance(m, (list, tuple)) else [m]): me.materials.append(x)
    me.polygons.foreach_set('use_smooth', [smooth] * len(f)); C[k].objects.link(o); return o
def bevel(o, w, seg=2, ang=40):
    b = o.modifiers.new('Bevel', 'BEVEL'); b.width = w; b.segments = seg; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(ang); return o
def par(o, p): o.parent = p; return o
def curves(o):
    """Its own animation curves."""
    a = o.animation_data; return [c for l in a.action.layers for st in l.strips for c in st.channelbag(a.action_slot).fcurves]

# ------------------------------------------------------------ the game's models, kept once in the library
LIB = {}
def lib(f, want):
    a = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=M + f); new = [o for o in bpy.data.objects if o not in a]; keep = {}
    def sub(o, r): keep[o] = r; [sub(c, r) for c in o.children]
    for o in new:
        if o.name.split('.')[0] in want and (o.parent is None or o.parent.name.split('.')[0] not in want): sub(o, o)
    for r in set(keep.values()):
        if r.parent: w = r.matrix_world.copy(); r.parent = None; r.matrix_world = w
    for o in new:
        if o not in keep: bpy.data.objects.remove(o)
        else: into(o, '90 Library')
    for r in set(keep.values()): LIB[r.name.split('.')[0]] = r
lib('clay_cabin.glb', ['Cabin_porch', 'Cabin_shell', 'Cabin_skirt', 'Cabin_shelter', 'Cabin_window_w130', 'Cabin_window_w100', 'Item_door'])
lib('clay_furniture.glb', ['Item_table', 'Decor_curtains', 'Item_chair'])
lib('items.gltf', ['Item_mug']); lib('decor.gltf', ['Decor_books', 'Decor_frame', 'Decor_candleM', 'Decor_candleS', 'Decor_flame']); lib('tripo_items.glb', ['Item_lantern'])
lib('pines_tripo.glb', ['Tree_pine1', 'Tree_pine2', 'Tree_pine3', 'Tree_pine4', 'Tree_pine5', 'Tree_young']); lib('furniture.gltf', ['Item_snowman'])
def put(name, k, mw, parent=None, skip=(), tag=''):
    """A linked copy of a library model: same mesh, its own place."""
    top = empty(tag or name, k, size=.05)
    if parent: top.parent = parent
    top.matrix_basis = mw
    r = LIB[name]; inv = r.matrix_world.inverted() if r.type == 'EMPTY' else Matrix()
    def go(o):
        if o.type == 'MESH' and not any(o.name.startswith(s) for s in skip):
            q = o.copy(); q.parent = top; q.matrix_parent_inverse = Matrix(); q.matrix_basis = inv @ o.matrix_world if r.type == 'EMPTY' else o.matrix_world; C[k].objects.link(q); q.hide_render = q.hide_viewport = False
        for c in o.children: go(c)
    go(r); return top
T, RZ, S = Matrix.Translation, lambda a: Matrix.Rotation(a, 4, 'Z'), lambda s: Matrix.Scale(s, 4)
def game(x, y, z, yaw=0): return T((x, -z, y)) @ RZ(yaw)     # a place written in the game's coordinates

def dress(top, k, inside):
    """The cabin as the game stands it: shell, porch, door, windows."""
    for n in ('Cabin_shell', 'Cabin_porch', 'Cabin_skirt'): put(n, k, Matrix(), top)
    put('Item_door', k, game(2.0, 0, 3.1), top)
exec(open(HERE + '/room.py').read()); exec(open(HERE + '/globe.py').read()); exec(open(HERE + '/cozy.py').read()); exec(open(HERE + '/biscuit.py').read()); exec(open(HERE + '/shot.py').read())
C['90 Library'].hide_render = True; bpy.context.view_layer.layer_collection.children['90 Library'].exclude = True
