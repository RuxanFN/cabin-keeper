"""
Kevin's Tripo Studio props (2026-12-19): the axe, the lantern, the snow shovel, Biscuit's basket and the journal, fitted to
the frames of the 1.0 models they replace, so the holds, hooks and spots in the game need no new numbers.

  blender.exe -b --factory-startup --python build_tripo_items.py -- <godot/assets/models>

Reads tripo/raw/{axe,lantern,shovel,catbed,journal}.glb (Studio exports, 4K textures) and writes tripo_items.glb:
  Item_axe       AxeHandle, Wrap (the leather grip: Hands.SEATS_FP), AxeHead (material slot `Edge` is the glint)
  Item_lantern   LanternBail, LanternBody, LanternGlobe (LanternGlass), LanternFlameMesh (LanternFlame, made here)
  Item_shovel    ShovelBody, and empties on it: ShovelFerrule, ShovelYoke, ShovelGripBar, ShovelLoad (where the snow lies)
  Decor_catbed   CatBedBasket
  Item_journal   JournalL, JournalR: the leather cover and page block, bent to lie just under the notebook's live pages
"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[sys.argv.index('--') + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
COL = bpy.context.scene.collection


def load(name, tris, color_px):
    """One raw model as a single mesh at the origin, cut to `tris` with the full mesh's normals kept."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, 'tripo', 'raw', name + '.glb'))
    new = [o for o in bpy.data.objects if o not in before]
    o = next(x for x in new if x.type == 'MESH')
    o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
    for x in new:
        if x is not o: bpy.data.objects.remove(x)
    m = o.data.materials[0]; m.name = 'Tripo' + name.capitalize()
    for n in m.node_tree.nodes:
        if n.type == 'TEX_IMAGE':
            kind = next(k for k in ('basecolor', 'normal', 'rm') if k in n.image.name)
            px = color_px if kind == 'basecolor' else 2048
            if kind == 'basecolor':
                im = n.image; w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a)
                o['_tex'] = name; TEX[name] = a.reshape(h, w, 4)[..., :3].copy()
                if name in ('axe', 'lantern'):     # the dark metal goes black under the cabin's light: lift it, the bright paint stays
                    rgb = a.reshape(-1, 4)[:, :3]; l = rgb.max(1, keepdims=True); dark = l < .62
                    a.reshape(-1, 4)[:, :3] = np.where(dark, rgb * (.62 * (l / .62) ** .6) / np.maximum(l, 1e-4), rgb)
                    im.pixels.foreach_set(a); im.update()
            if n.image.size[0] != px: n.image.scale(px, px)
            n.image.name = f'{name}_{kind}'
    bsdf = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); met = bsdf.inputs['Metallic']
    for l in list(met.links): m.node_tree.links.remove(l)
    met.default_value = .15 if name in ('axe', 'lantern') else 0     # little to mirror at night: full metal reads as a hole
    full = o.copy(); full.data = o.data.copy(); COL.objects.link(full)
    if len(o.data.polygons) > tris:
        d = o.modifiers.new('d', 'DECIMATE'); d.ratio = tris / len(o.data.polygons); d.use_collapse_triangulate = True
    t = o.modifiers.new('n', 'DATA_TRANSFER'); t.object = full; t.use_loop_data = True
    t.data_types_loops = {'CUSTOM_NORMAL'}; t.loop_mapping = 'POLYINTERP_NEAREST'
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear(); o.data = me; bpy.data.objects.remove(full)
    return o


TEX = {}


def faces(o):
    """Per face: its centre, and the paint under it (display values, the mean of its corners and middle)."""
    me = o.data; n = len(me.polygons)
    c = np.empty(n * 3, np.float32); me.polygons.foreach_get('center', c)
    uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 3, 2)
    T = TEX[o['_tex']]; h, w, _ = T.shape; mid = uv.mean(1, keepdims=True)
    P = np.concatenate([uv * .7 + mid * .3, mid], 1)
    x = np.clip((P[..., 0] * w).astype(int), 0, w - 1); y = np.clip((P[..., 1] * h).astype(int), 0, h - 1)
    return c.reshape(-1, 3), T[y, x].mean(1)


def smooth_mask(o, mask, rounds=2):
    """Majority vote over edge neighbours, so a part's border runs clean and no stray triangle is left in it."""
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bm.faces.ensure_lookup_table()
    if len(bm.faces) != len(mask): bm.free(); return mask
    nb = [[g.index for e in f.edges for g in e.link_faces if g is not f] for f in bm.faces]; bm.free()
    for _ in range(rounds):
        mask = np.array([(sum(mask[j] for j in n) * 2 > len(n)) if n and sum(mask[j] for j in n) * 2 != len(n) else mask[i] for i, n in enumerate(nb)])
    return mask


def split(o, parts, root):
    """Cut `o` into {name: mask} (a face goes to the first that claims it); each keeps its custom normals."""
    owner = np.full(len(o.data.polygons), -1)
    for i, (_, m) in enumerate(parts): owner[(owner < 0) & m] = i
    out = {}
    for i, (name, _) in enumerate(parts):
        d = o.copy(); d.data = o.data.copy(); COL.objects.link(d); d.name = d.data.name = name
        keep = owner == i
        # delete the other faces through a modifier-free path that keeps the normals: to bmesh and back loses them
        loops = np.repeat(keep, 3); nor = np.empty(len(d.data.loops) * 3, np.float32)
        d.data.corner_normals.foreach_get('vector', nor); nor = nor.reshape(-1, 3)[loops]
        bm = bmesh.new(); bm.from_mesh(d.data); bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep[f.index]], context='FACES'); bm.to_mesh(d.data); bm.free()
        d.data.normals_split_custom_set(nor.tolist())
        if '_tex' in d: del d['_tex']
        d.parent = root; out[name] = d
        print('  part', name, len(d.data.polygons))
    bpy.data.objects.remove(o)
    return out


def root(name):
    r = bpy.data.objects.new(name, None); COL.objects.link(r); return r


def empty(name, at, parent, rot=None):
    e = bpy.data.objects.new(name, None); COL.objects.link(e); e.parent = parent; e.location = at
    if rot is not None: e.rotation_mode = 'QUATERNION'; e.rotation_quaternion = rot
    return e


def move(o, mat):
    """Turn, scale and shift the mesh itself, its custom normals with it."""
    nor = np.empty(len(o.data.loops) * 3, np.float32); o.data.corner_normals.foreach_get('vector', nor)
    R = np.array(mat.to_3x3().inverted().transposed()); nor = nor.reshape(-1, 3) @ R.T
    o.data.transform(mat); o.data.normals_split_custom_set((nor / np.maximum(1e-9, np.linalg.norm(nor, axis=1, keepdims=True))).tolist())


def extra_slot(o, name, mask):
    m = o.data.materials[0].copy(); m.name = name; o.data.materials.append(m)
    o.data.polygons.foreach_set('material_index', mask.astype(np.int32))


# ----- the axe: handle up +Z, blade toward +X, its grip on the axis (1.0: .76 m)
o = load('axe', 30000, 4096)
c, p = faces(o); S = .76
grip = c[(c[:, 2] > .12) & (c[:, 2] < .32)]; gx = (grip[:, 0].min() + grip[:, 0].max()) / 2
move(o, Matrix.Scale(S, 4) @ Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Translation((-gx, 0, 0)))
c, p = faces(o); sat = p.max(1) - p.min(1); lum = p.mean(1); z = c[:, 2] / S
head = smooth_mask(o, (z > .68) & (sat < .2), 4)
wrap = smooth_mask(o, (z > .09) & (z < .36) & (p[:, 0] < .56), 4) & (z > .09) & (z < .36)
R = root('Item_axe')
P = split(o, [('AxeHead', head), ('Wrap', wrap), ('AxeHandle', np.ones(len(c), bool))], R)
h = P['AxeHead']; h['_tex'] = 'axe'; hc, hp = faces(h); del h['_tex']
extra_slot(h, 'Edge', smooth_mask(h, (hp.mean(1) > .42) & (hc[:, 0] > hc[:, 0].max() - .075), 2))

# ----- the lantern: foot at the origin, the top of its bail at .293, where every hook expects it
o = load('lantern', 30000, 2048); S = .293
move(o, Matrix.Scale(S, 4)); c, p = faces(o); q = c / S; r = np.hypot(q[:, 0], q[:, 1])
bail = (q[:, 2] > .835) | ((q[:, 2] > .63) & (np.abs(q[:, 0]) > .152) & (np.abs(q[:, 1]) < .04))
sat = p.max(1) - p.min(1)
glass = smooth_mask(o, (q[:, 2] > .2) & (q[:, 2] < .5) & (r < .156) & (sat < .13) & (p.mean(1) > .4), 4)
R = root('Item_lantern')
P = split(o, [('LanternBail', bail), ('LanternGlobe', glass), ('LanternBody', np.ones(len(c), bool))], R)
g = P['LanternGlobe'].data; g.materials[0] = g.materials[0].copy(); g.materials[0].name = 'LanternGlass'
prof = [(0, .225), (.030, .235), (.040, .262), (.036, .295), (.022, .335), (.010, .370), (0, .395)]     # a still flame, on a wick
vs, fs, N = [], [], 12
for rr, zz in prof:
    for k in range(N): vs.append((math.cos(k / N * 2 * math.pi) * rr * S, math.sin(k / N * 2 * math.pi) * rr * S, zz * S))
for i in range(len(prof) - 1):
    for k in range(N): fs.append((i * N + k, i * N + (k + 1) % N, (i + 1) * N + (k + 1) % N, (i + 1) * N + k))
me = bpy.data.meshes.new('LanternFlameMesh'); me.from_pydata(vs, [], fs); me.shade_smooth()
m = bpy.data.materials.new('LanternFlame'); m.use_nodes = True
b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (1, .78, .36, 1)
me.materials.append(m); f = bpy.data.objects.new('LanternFlameMesh', me); COL.objects.link(f); f.parent = R

# ----- the shovel: standing on its blade, scoop toward -Y (the game's +Z), its shaft where the 1.0 one ran
o = load('shovel', 30000, 4096)
c, _ = faces(o)
def mid(lo, hi): s = c[(c[:, 1] > lo) & (c[:, 1] < hi)]; return Vector((s.min(0) + s.max(0)) / 2)
a, b_ = mid(-.12, -.08), mid(.2, .24)                      # two rings of the shaft
d = (b_ - a).normalized(); old = Vector((0, .0998, .995))  # 1.0's shaft, leaning 5.7 degrees back
turn = d.rotation_difference(old).to_matrix().to_4x4()
pts = np.array([turn @ v.co for v in o.data.vertices]); S = 1.247 / (pts[:, 2].max() - pts[:, 2].min())
tip = pts[pts[:, 2] < pts[:, 2].min() + .03].mean(0)
M = Matrix.Scale(S, 4) @ Matrix.Translation((-(a.x + b_.x) / 2, -tip[1], -pts[:, 2].min())) @ turn
bar = c[c[:, 1] > .455]; bar = Vector((bar.min(0) + bar.max(0)) / 2)
yoke, ferrule = mid(.26, .29), mid(-.2, -.17)
bed = c[(c[:, 1] > -.47) & (c[:, 1] < -.27) & (np.abs(c[:, 0]) < .03)]      # along the middle of the blade: its slope
tree = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
hit = lambda y, x=.06: tree.ray_cast(Vector((x, y, 2)), Vector((0, 0, -1)))[0]
p0, p1 = M @ hit(-.46), M @ hit(-.3)
move(o, M)
R = root('Item_shovel'); o.name = o.data.name = 'ShovelBody'; o.parent = R; del o['_tex']
empty('ShovelFerrule', M @ ferrule, R); empty('ShovelYoke', M @ yoke, R); empty('ShovelGripBar', M @ bar, R)
up = (p1 - p0); up.x = 0; up.normalize()
print('SHOVEL blade tip', p0, 'top', p1, 'bar', M @ bar, 'ferrule', M @ ferrule, 'scale', S)
# the 1.0 snow load sits on a blade that ran from (z .03, y 0) up to (z .30, y .075): lay it along this one
old_up = Vector((0, .075, .27)).normalized(); rot = old_up.rotation_difference(up)
mid_new = (p0 + p1) / 2; mid_new.x = 0
empty('ShovelLoad', mid_new - rot @ Vector((0, .0375, .165)), R, rot)

# ----- Biscuit's basket
o = load('catbed', 40000, 4096); S = 1.0
move(o, Matrix.Scale(S, 4)); R = root('Decor_catbed'); o.name = o.data.name = 'CatBedBasket'; o.parent = R; del o['_tex']
tree = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
print('CATBED cushion heights', [(x / 10, y / 10, round(tree.ray_cast(Vector((x / 10, y / 10, 2)), Vector((0, 0, -1)))[0].z, 3)) for x in (-3, -2, -1, 0, 1, 2, 3) for y in (-2, 0, 2)])

# ----- the journal: each half flat in the frame of the notebook's live page (gutter at x 0, up the page +Z, toward you -Y).
# Its paper is bent to lie PAPER_GAP under that page (rise(), as build_notebook.py and nb_sheet.gdshader have it), so the
# writing sits on it and a turning sheet clears it; the block and cover behind are pressed to THICK.
G0, PW, PH, T = .003, .150, .210, .0075
GUTTER, PAGE_W, PAGE_Y = -.040, .426, (-.270, .304)     # read off the raw model: the gutter, a page's width, foot and head
PAPER_GAP, THICK, PAGE_US = .0010, .0135, np.arange(29) / 28
def rise(u):
    a = np.minimum(1.0, np.maximum(0, u) / .2)
    return T * (1 - (1 - a) ** 3) * (1 + .12 * np.sin(np.pi * np.minimum(1, u))) * (1 - .05 * np.minimum(1.1, u))
o = load('journal', 40000, 4096)
tree = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
def ray(x, y, up):
    h = tree.ray_cast(Vector((x, y, -1 if up else 2)), Vector((0, 0, 1 if up else -1)))[0]
    return h.z if h else np.nan
ys = [y for y in np.linspace(PAGE_Y[0] + .04, PAGE_Y[1] - .04, 15)]
us = np.linspace(-1, 1, 81)                               # across the spread, +-1 at the pages' fore-edges
IN = .965
topz = np.array([np.nanmedian([ray(GUTTER + np.clip(u, -IN, IN) * PAGE_W, y, False) for y in ys]) for u in us])
botz = np.array([np.nanmedian([ray(GUTTER + np.clip(u, -IN, IN) * PAGE_W, y, True) for y in ys]) for u in us])
ker = np.array([1, 2, 1]) / 4
for a in (topz, botz): a[1:-1] = np.convolve(a, ker, 'valid')
print('JOURNAL top', topz[::8].round(3), 'bottom', botz[::8].round(3))
me = o.data; nv = len(me.vertices); co = np.empty(nv * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3).astype(float)
KY = PH / (PAGE_Y[1] - PAGE_Y[0]); Y0 = sum(PAGE_Y) / 2; KX = (G0 + PW) / PAGE_W
def bend(v):
    u = (v[:, 0] - GUTTER) / PAGE_W; t = np.interp(u, us, topz); b = np.interp(u, us, botz)
    # (the live page is 28 flat strips, a hair under the true curve; and the paper dives into the gutter, where no page covers it)
    front = np.interp(np.abs(u) * PAGE_W * KX, G0 + PAGE_US * PW, rise(PAGE_US)) - PAPER_GAP - .004 * np.exp(-(u * PAGE_W * KX / .011) ** 2); back = -THICK + T
    x, h, y = u * PAGE_W * KX, back + (v[:, 2] - b) / (t - b) * (front - back), (v[:, 1] - Y0) * KY
    under = (np.abs(x) < G0 + PW) & (np.abs(y) < PH / 2)       # nothing of it through the live page
    return np.stack([x, -np.where(under, np.minimum(h, front), h), y], 1)
ln = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get('vector', ln); ln = ln.reshape(-1, 3)
lv = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', lv)
e = 1e-4; J = np.stack([(bend(co + np.eye(3)[k] * e) - bend(co - np.eye(3)[k] * e)) / (2 * e) for k in range(3)], 2)   # its stretch at each vertex, for the normals
J += np.eye(3) * 1e-5
nn = np.einsum('nij,nj->ni', np.linalg.pinv(J).transpose(0, 2, 1)[lv], ln); nn /= np.maximum(1e-9, np.linalg.norm(nn, axis=1, keepdims=True))
me.vertices.foreach_set('co', bend(co).astype(np.float32).ravel()); me.update(); me.normals_split_custom_set(nn.tolist())
c, _ = faces(o); R = root('Item_journal')
split(o, [('JournalL', c[:, 0] < 0), ('JournalR', np.ones(len(c), bool))], R)

for r in COL.objects:
    if r.parent is None:
        P = np.array([v.co for k in r.children if k.type == 'MESH' for v in k.data.vertices]); print('SIZE', r.name, P.min(0).round(3), P.max(0).round(3))

bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'tripo_items.glb'), export_format='GLB', export_yup=True, export_apply=False, export_animations=False)
print('WROTE', os.path.getsize(os.path.join(OUT, 'tripo_items.glb')))
