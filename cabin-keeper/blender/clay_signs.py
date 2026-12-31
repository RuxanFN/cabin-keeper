"""
The shops' signs (Kevin, 2026-12-30): each its own shape and lettering, painted flat. The pictures and outlines are in signs/, drawn by
signs/draw_signs.py. A shop's script calls hang(shop, key) for the snow and the iron behind its board; Shop.build adds board(key), the painted
board: NoColSign, its own material (SignPaint) with its own picture, a little of it its own light so it reads at night.
"""
import bpy, json, os
import numpy as np
from mathutils import Matrix
from clay_kit import HERE, ss, smax, noise
IRON, SNOWY = 0x2A2A30, 0xF4F6F8
OUTLINES = json.load(open(os.path.join(HERE, 'signs', 'outlines.json')))
# the board's middle x and z, its width, its front's y, its thickness, how much it shines by itself, how it is held: 'wall' ('far' from it), 'posts' (on a flat roof, from that height) or 'roof' (on a slope)
AT = {
    'bakery': (0, 3.78, 2.95, -.25, .09, .20, 'wall'), 'cafe': (0, 3.87, 4.3, -.25, .09, .20, 'wall'), 'diner': (.25, 5.05, 6.3, 2.2, .10, .55, 3.45),
    'burger': (0, 4.2, 4.6, -.70, .12, .50, 'roof'), 'pizza': (0, 4.08, 3.7, -.24, .09, .25, 'wall'), 'icecream': (0, 6.05, 5.6, .85, .10, .45, 4.7),
    'grocery': (0, 3.93, 3.9, -.27, .09, .20, 'wall'), 'hardware': (0, 3.5, 3.0, -.47, .07, .20, 'far'), 'clothing': (0, 4.62, 3.9, -.28, .09, .20, 'wall'),
    'records': (0, 3.72, 2.9, -.50, .08, .25, 'far'), 'music': (.1, 4.15, 5.5, -.28, .09, .25, 'wall'), 'pets': (0, 3.84, 5.0, -1.46, .10, .45, 'wall'),
    'arcade': (0, 3.74, 3.75, -1.98, .16, .75, 'wall'), 'cinema': (0, 6.95, 1.6, -2.80, .20, .70, 'far'), 'gas': (0, 5.16, 2.45, -.28, .09, .25, 'wall'),
    'syrup': (0, 3.5, 4.1, -.28, .09, .20, 'wall'), 'bait': (0, 3.98, 3.0, -.42, .08, .20, 'far'), 'smoke': (0, 3.28, 1.2, -.24, .07, .20, 'wall'), 'gems': (-.95, 3.2, 2.6, -.28, .09, .30, 'wall')}


def top_of(key, n=400):   # the board's upper edge: x (from its middle) and z, in metres
    cx, cz, w = AT[key][:3]; h = OUTLINES[key]['a'] * w; xs = np.linspace(-w / 2, w / 2, n); z = np.full(n, -1e3)
    for L in OUTLINES[key]['loops']:
        P = np.array(L); a = np.column_stack(((P[:, 0] - .5) * w, h / 2 - P[:, 1] * w)); b = np.roll(a, -1, 0)
        for (x0, z0), (x1, z1) in zip(a, b):
            if abs(x1 - x0) > 1e-6: m = (xs >= min(x0, x1)) & (xs <= max(x0, x1)); z[m] = np.maximum(z[m], z0 + (z1 - z0) * (xs[m] - x0) / (x1 - x0))
    return xs, z


class Grouped:   # hang() for the diner and the grocery, whose parts are groups in the building's own space
    def __init__(s, group): s.group = group
    def piece(s, name, S, tris, at, vox):
        def reg(f):
            def put(c):
                with c.at(at[:3]): f(c)
            return s.group(name, S, vox, tris)(put)
        return reg


def hang(shop, key):
    cx, cz, w, y, th, _shine, held = AT[key]; h = OUTLINES[key]['a'] * w; shop.sign = key; xs, z = top_of(key); d = xs[1] - xs[0]
    k = max(3, int(.05 / d)); even = np.convolve(np.pad(z, k, 'edge'), np.ones(2 * k + 1) / (2 * k + 1), 'valid'); lies = (np.abs(np.gradient(even, d)) < .55).astype(float); lies = np.minimum.reduce([np.roll(lies, i) for i in range(-k, k + 1)])
    runs = [r for r in np.split(np.arange(len(lies)), np.flatnonzero(np.diff(lies)) + 1) if lies[r[0]]]; most = max(map(len, runs))
    for r in runs: lies[r] = len(r) == most or len(r) * d > .22   # no lone specks
    lies = np.convolve(lies, np.ones(2 * k + 1) / (2 * k + 1), 'same')   # snow only where it would stay
    deep = .075 if held not in ('wall', 'far') else .055
    @shop.piece('signsnow', max(w, h) * 1.05, 2600, (cx, y + th / 2, cz, 0), vox=.0026)
    def _(c):
        def f(x, Y, Z): t = np.interp(x, xs, z); u = deep * np.interp(x, xs, lies) - .02; return smax(np.abs(Z - t) - u - .010 * noise(x, Y, Z * 0, 9), np.abs(Y) - th / 2 - .012, .04)
        ok = z[lies > .5]; c.P(f, SNOWY, (-w / 2, w / 2, -th / 2 - .04, th / 2 + .04, ok.min() - .1, ok.max() + .14), .01)
    @shop.piece('signiron', max(w, h) * 1.05, 700, (cx, y + th, cz, 0), vox=.003)
    def _(c):
        low = 0 if key in ('music', 'hardware', 'bait') else h * .22   # behind the board, never past its edge
        for g in (-1, 1):
            x = g * w * (.20 if key == 'diner' else .28)
            if held in ('wall', 'far'): c.rod((x, -.01, -low), (x, .22 if held == 'wall' else .42, -low), .026, IRON)
            elif held == 'roof': c.rod((x, -.01, -h * .30), (x, 1.2, -h * .30), .045, IRON); c.rod((x, -.01, h * .05), (x, 1.4, -h * .28), .030, IRON)
            else: c.rod((x, .05, held - cz), (x, .05, h * .05), .055, IRON); c.rod((x, .05, 0), (x, 1.0, held - cz), .035, IRON)


def board(key):   # the painted board itself, as a mesh in the shop's own space
    cx, cz, w, y, th, shine, _ = AT[key]; h = OUTLINES[key]['a'] * w; bev = .008; cu = bpy.data.curves.new('sign', 'CURVE'); cu.dimensions = '2D'; cu.fill_mode = 'BOTH'; cu.extrude = th / 2 - bev; cu.bevel_depth = bev; cu.bevel_resolution = 1
    for L in OUTLINES[key]['loops']:
        s = cu.splines.new('POLY'); s.points.add(len(L) - 1); s.use_cyclic_u = True
        for p, (a, b) in zip(s.points, L): p.co = ((a - .5) * w, h / 2 - b * w, 0, 1)
    t = bpy.data.objects.new('t', cu); bpy.context.collection.objects.link(t); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(t); bpy.data.objects.remove(t)
    uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UVMap')
    for l in me.loops: v = me.vertices[l.vertex_index].co; uv.data[l.index].uv = (v.x / w + .5, v.y / h + .5)
    paint = bpy.data.materials.new('SignPaint'); paint.use_nodes = True; nt = paint.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); im = nt.nodes.new('ShaderNodeTexImage')
    im.image = bpy.data.images.load(os.path.join(HERE, 'signs', key + '.png')); b.inputs['Roughness'].default_value = .68; b.inputs['Emission Strength'].default_value = shine
    nt.links.new(im.outputs['Color'], b.inputs['Base Color']); nt.links.new(im.outputs['Color'], b.inputs['Emission Color'])
    me.materials.clear(); me.materials.append(paint); e = OUTLINES[key]['loops'][0][0]
    for p in me.polygons:
        p.material_index = 0; p.use_smooth = False
        if p.normal.z < -.5: [setattr(uv.data[i], 'uv', (e[0], 1 - e[1] * w / h)) for i in p.loop_indices]   # the back is all the colour of its edge
    me.transform(Matrix.Translation((cx, y + th / 2, cz)) @ Matrix.Rotation(np.pi / 2, 4, 'X'))
    o = bpy.data.objects.new('NoColSign', me); me.name = 'NoColSign'; bpy.context.collection.objects.link(o); return o
