"""
What build_carnival.py and build_balloons.py share: a set of clay pieces (clay_kit.py, clay_front.py), some made of one slice
turned round, with their lit bulbs, baked onto one map and written as one glb, every piece its own node at its own origin.
    blender -b --factory-startup --python blender/build_carnival.py -- rides [--only Wheel,Pole] [--preview prefix] [--out dir]
Metres, Z up, fronts face -Y (Godot +Z). Bulbs are the material FairBulb: colour in vertex colour, its turn in the chase in alpha.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_front import *

RED, RED2, WHITE, TEAL, TEAL2, GOLD, GOLD2, NAVY, PINK, GREENF, OAK, OAK2 = 0xB4322C, 0x8C2420, 0xF4E9D2, 0x3E7F86, 0x2C5F68, 0xE2A63A, 0xB97E22, 0x33507A, 0xE0909A, 0x4F8A5C, 0x9A6C42, 0x6A4526
WARM, LAMPS = 0xFFD27A, (0xFFD27A, 0xFF6A4A, 0x7FD6A0, 0x7FB8FF, 0xFFB03A)
def red(f=3): return wood(RED, RED2, f, .3)
def cream(f=4): return wood(WHITE, 0xDCCDAE, f, .3)
def teal(f=3): return wood(TEAL, TEAL2, f, .35)
def gold(f=5): return wood(GOLD, GOLD2, f, .35)
def oak(ax=0): return grain(OAK, OAK2, ax, 40, .5)
def two(f, a, b):   # one of two colours where f(x, y, z) is true, its edge sharp
    return lambda x, y, z: np.where(f(x, y, z)[:, None], b(x, y, z) if callable(b) else rgb(b), a(x, y, z) if callable(a) else rgb(a))
def turn(ax, deg): return Matrix.Rotation(math.radians(deg), 4, ax)
def to(x, y, z): return Matrix.Translation((x, y, z))
def wedge(ax, half):   # outside a slice `half` degrees either side of +Z (ax X) or -Y (ax Z), for smax with a turned shape
    s, k = math.sin(math.radians(half)), math.cos(math.radians(half))
    return (lambda x, y, z: np.abs(y) * k - z * s) if ax == 'X' else (lambda x, y, z: np.abs(x) * k + y * s)

class Kit:
    def __init__(s, name): s.name, s.parts, s.nodes, s.lamps, s.extra = name, {}, {}, {}, {}   # extra: node name -> what makes it, already meshed
    def part(s, name, S, tris, vox=.0032, node=True, hide=None):
        def reg(f): s.parts[name] = (f, S, tris, vox, hide); s.nodes.update({name: [(name, Matrix())]} if node else {}); return f
        return reg
    def node(s, name, *what): s.nodes[name] = list(what)   # what: (part, matrix), ...
    def bulbs(s, name, pts): s.lamps.setdefault(name, []).extend(pts)   # (x, y, z, radius, colour, phase 0-1) on a node
    def build(s, file, res, views):
        t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); clay_words.clear(); w = opt('--only'); prev = opt('--preview')
        names = [n for n in s.nodes if not w or any(n.startswith(q) for q in w.split(','))]; need = {p for n in names for p, _ in s.nodes[n]}; his, tris, low = [], [], {}
        for n in [p for p in s.parts if p in need]:
            f, S, tr, vox, hide = s.parts[n]; c = Big(n, S, vox, tr); f(c); o = sculpt(c); low[n] = o['low'] * S
            if hide: cull(o, lambda q, nn: hide(q[:, 0] * S, q[:, 1] * S, q[:, 2] * S + low[n], nn))
            his.append(o); tris.append(tr); print('sculpted %-14s %7d faces %.0fs' % (n, len(o.data.polygons), time.time() - t0), flush=True)
        los = {o.name: o for o in his} if prev else bake(his, tris, res, s.name)
        for n, o in los.items(): o.data.transform(Matrix.Translation((0, 0, low[n])) @ Matrix.Scale(s.parts[n][1], 4))
        out = {}
        for n in names:
            obs = []
            for p, m in s.nodes[n]: q = los[p].copy(); q.data = los[p].data.copy(); q.data.transform(m); q.data.update(); bpy.context.collection.objects.link(q); obs.append(q)
            if n in s.lamps: obs.append(lamps(s.lamps[n]))
            only(*obs)
            if len(obs) > 1: bpy.ops.object.join()
            o = bpy.context.view_layer.objects.active; out[n] = o
        for o in los.values(): bpy.data.objects.remove(o)
        out.update({n: f() for n, f in s.extra.items()})
        for n, o in out.items(): o.name = o.data.name = n
        if prev:
            for n, o in out.items(): o.location = AT.get(n, (0, 0, 0))
            return preview(list(out.values()), [], prev, views)
        only(*out.values())
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, file + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
        print('FAIR OK: %s, %s, %.0f s' % (file, ', '.join('%s %d' % (n, sum(len(p.vertices) - 2 for p in o.data.polygons)) for n, o in out.items()), time.time() - t0), flush=True)
AT = {}   # where a node stands in the preview

def lampmat():
    m = bpy.data.materials.get('FairBulb')
    if m: return m
    m, b = principled('FairBulb', 0xFFFFFF, .4); v = m.node_tree.nodes.new('ShaderNodeVertexColor'); v.layer_name = 'Col'; m.node_tree.links.new(v.outputs['Color'], b.inputs['Base Color']); m.node_tree.links.new(v.outputs['Color'], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1; return m
def lamps(pts):   # round bulbs, one mesh: 20 faces each
    g = (1 + 5 ** .5) / 2; P = np.array([(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)]) / math.hypot(1, g)
    T = ((0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)); V, F, C = [], [], []
    for x, y, z, r, h, ph in pts: n = len(V); V += [tuple(p * r + (x, y, z)) for p in P]; F += [tuple(n + i for i in t) for t in T]; C += [(*rgb(h), ph)] * 12
    o = mesh_of('bulbs', V, F); o.data.shade_smooth(); a = o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', np.array(C, np.float32).ravel()); o.data.materials.append(lampmat()); return o
