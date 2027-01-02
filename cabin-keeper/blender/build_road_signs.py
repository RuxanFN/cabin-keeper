"""
The road's signs (Kevin, 2026-12-31, "own boards"): every place the side roads lead to has its own board, painted on both sides.
    blender.exe -b --factory-startup --python build_road_signs.py -- <out dir>
Writes <out dir>/road_signs.glb: Sign_<key>, its foot at 0 0 0, read from Godot's +Z, pointing to +X. build_road.py leaves a
SignAt_<key>_<n> where each stands (mountain_road.gd plants them). The pictures are signs/road (signs/draw_road_signs.py).
Only Post* gets a collider.
"""
import bpy, bmesh, json, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); ART = os.path.join(HERE, 'signs', 'road', ''); OUT = sys.argv[sys.argv.index('--') + 1]
O = json.load(open(ART + 'outlines.json')); MM = .00112   # metres to a unit of the drawings
bpy.ops.wm.read_factory_settings(use_empty=True)
mats = {}
def lin(h): return tuple(((c / 12.92) if c <= .04045 else ((c + .055) / 1.055) ** 2.4) for c in [((h >> s) & 255) / 255 for s in (16, 8, 0)]) + (1,)
def mat(name, col, rough=.75, emit=0, metal=0, pic=None):
    if name in mats: return mats[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = lin(col); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if emit: b.inputs['Emission Color'].default_value = lin(col); b.inputs['Emission Strength'].default_value = emit
    if pic:
        im = nt.nodes.new('ShaderNodeTexImage'); im.image = pic if not isinstance(pic, str) else bpy.data.images.load(pic); nt.links.new(im.outputs['Color'], b.inputs['Base Color'])
        if emit: nt.links.new(im.outputs['Color'], b.inputs['Emission Color'])
    mats[name] = m; return m
def bark(name, lo, hi, birch=False, w=256, h=1024):   # a tiling picture for the posts: long grain, or birch bark with its dark dashes
    r = np.random.default_rng(3); fy, fx = np.meshgrid(np.fft.fftfreq(h), np.fft.fftfreq(w), indexing='ij'); a = np.zeros((h, w))
    for sy, sx, g in ((60, 2.2, 1), (160, 7, .8), (12, 1.2, .35)): n = np.fft.ifft2(np.fft.fft2(r.standard_normal((h, w))) * np.exp(-2 * np.pi ** 2 * ((fy * sy) ** 2 + (fx * sx) ** 2))).real; a += g * n / n.std()
    a = np.clip(a / a.std() * .24 + .5, 0, 1)[..., None]; c = np.array(lo[:3]) ** (1 / 2.2) * (1 - a) + np.array(hi[:3]) ** (1 / 2.2) * a
    if birch:
        Y, X = np.mgrid[0:h, 0:w]
        for _ in range(46):
            cx, cy, l, t = r.uniform(0, w), r.uniform(0, h), r.uniform(10, 38), r.uniform(2, 5.5); dx = (X - cx + w / 2) % w - w / 2; dy = (Y - cy + h / 2) % h - h / 2; k = np.clip(1.6 - np.hypot(dx / l, dy / t) * 1.6, 0, 1)[..., None]; c = c * (1 - k) + np.array((.16, .14, .13)) * k
    im = bpy.data.images.new(name, w, h); im.pixels.foreach_set(np.concatenate([np.clip(c, 0, 1), np.ones((h, w, 1))], 2).astype('f4').ravel()); im.filepath_raw = os.path.join(bpy.app.tempdir, name + '.png'); im.file_format = 'PNG'; im.save(); return im
SNOW = lambda: mat('SignSnow', 0xEEF3F9, .85)   # SnowLook dresses it
IRON = lambda: mat('SignIron', 0x2A2C31, .5, metal=.5)
def obj(name, v, f, m, smooth=True, loc=(0, 0, 0)):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, p)) for p in v], [], [tuple(int(i) for i in q) for q in f]); me.update()
    if smooth: me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    o = bpy.data.objects.new(name, me); o.location = loc; bpy.context.collection.objects.link(o); me.materials.append(m); return o
def lathe(name, prof, m, loc, n=28, wob=0, seed=0):   # (radius, z) pairs
    r = random.Random(seed); ph = [r.uniform(0, 6) for _ in range(4)]; v, f = [], []
    for k, (q, z) in enumerate(prof):
        for i in range(n): a = i * math.tau / n; w = 1 + wob * (math.sin(2 * a + ph[0] + z * 1.7) * .5 + math.sin(3 * a + ph[1] - z * 2.3) * .5 + math.sin(z * 6 + ph[2]) * .4); v.append((q * w * math.cos(a), q * w * math.sin(a), z))
    for k in range(len(prof) - 1):
        for i in range(n): j = (i + 1) % n; f.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
    f.append(tuple(range(n))[::-1]); f.append(tuple((len(prof) - 1) * n + i for i in range(n))); o = obj(name, v, f, m, True, loc); uv = o.data.uv_layers.new(name='UVMap')
    for p in o.data.polygons:
        q = [math.atan2(v[i][1], v[i][0]) / math.tau for i in p.vertices]
        for l, i, a in zip(p.loop_indices, p.vertices, q): uv.data[l].uv = (a + (1 if max(q) - a > .5 else 0), v[i][2] / 1.6)
    return o
def ball(c, r, m, sq=1, n=14): return lathe('ball', [(max(r * math.sin(a), r * .02), -r * math.cos(a) * sq) for a in np.linspace(0, math.pi, n)], m, c, 16)
def top_of(key, w, n=700):
    h = O[key]['a'] * w; xs = np.linspace(-w / 2, w / 2, n); z = np.full(n, -1e3)
    for L in O[key]['loops']:
        P = np.array(L); a = np.column_stack(((P[:, 0] - .5) * w, h / 2 - P[:, 1] * w)); b = np.roll(a, -1, 0)
        for (x0, z0), (x1, z1) in zip(a, b):
            if abs(x1 - x0) > 1e-6: m = (xs >= min(x0, x1)) & (xs <= max(x0, x1)); z[m] = np.maximum(z[m], z0 + (z1 - z0) * (xs[m] - x0) / (x1 - x0))
    return xs, z
def snowcap(key, w, th, c, deep, keep=None):
    xs, z = top_of(key, w); d = xs[1] - xs[0]; k = max(3, int(.035 / d)); ev = np.convolve(np.pad(z, k, 'edge'), np.ones(2 * k + 1) / (2 * k + 1), 'valid')
    ok = (np.abs(np.gradient(ev, d)) < .75) & (z > -900)
    if keep: ok &= (xs > keep[0]) & (xs < keep[1])
    runs = [r for r in np.split(np.arange(len(xs)), np.flatnonzero(np.diff(ok.astype(int))) + 1) if ok[r[0]] and len(r) * d > .09]
    for r in runs:
        x = np.linspace(xs[r[0]] - .012, xs[r[-1]] + .012, max(10, int(len(r) * d / .012))); t = np.interp(x, xs[r], ev[r]); L = x[-1] - x[0]; e = np.minimum(x - x[0], x[-1] - x)
        dp = min(deep, L * .30); hgt = dp * np.sqrt(np.clip(1 - (1 - np.clip(e / (dp * 1.3), 0, 1)) ** 2, 0, 1)); s = w * 3.1 + c[2] * 5
        hgt = hgt * (1 + .20 * np.sin(x * 6.1 + s) + .12 * np.sin(x * 13.7 + s * 2)) ; v, f = [], []; na = 13
        for i in range(len(x)):
            q = max(hgt[i], .002); half = (th / 2 + .022) * (.35 + .65 * min(1, q / (dp * .75)))
            drop = .018 + .016 * (.5 + .5 * math.sin(x[i] * 9 + s)); drop *= min(1, q / dp)
            for j in range(na): a = math.pi * j / (na - 1); ca, sa = math.cos(a), math.sin(a); v.append((x[i], -math.copysign(abs(ca) ** .6, ca) * half, t[i] - drop + (q + drop) * sa ** .8 if sa > 1e-6 else t[i] - drop))
        for i in range(len(x) - 1):
            for j in range(na - 1): f.append((i * na + j, i * na + j + 1, (i + 1) * na + j + 1, (i + 1) * na + j))
            f.append((i * na, (i + 1) * na, (i + 1) * na + na - 1, i * na + na - 1))
        f.append(tuple(range(na))[::-1]); f.append(tuple((len(x) - 1) * na + j for j in range(na))); o = obj('snowcap', v, f, SNOW(), True, c); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
def board(key, c, w=None, th=.045, shine=.4, back=None):   # its middle at c, facing -Y; its back is a flat colour unless `back` is a picture
    w = w or SIZE[key.replace('_l', '')] * MM; h = O[key]['a'] * w; bev = .008
    cu = bpy.data.curves.new('b', 'CURVE'); cu.dimensions = '2D'; cu.fill_mode = 'BOTH'; cu.extrude = th / 2 - bev; cu.bevel_depth = bev; cu.bevel_resolution = 1; cu.offset = -bev
    for L in O[key]['loops']:
        s = cu.splines.new('POLY'); s.points.add(len(L) - 1); s.use_cyclic_u = True
        for p, (a, b) in zip(s.points, L): p.co = ((a - .5) * w, h / 2 - b * w, 0, 1)
    t = bpy.data.objects.new('t', cu); bpy.context.collection.objects.link(t); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(t); bpy.data.objects.remove(t)
    uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UVMap')
    for l in me.loops: v = me.vertices[l.vertex_index].co; uv.data[l.index].uv = (v.x / w + .5, v.y / h + .5)
    me.materials.clear(); me.materials.append(mat('SignPaint_' + key, 0xFFFFFF, .68, shine, pic=ART + key + '.png'))
    if back == 'plain': me.materials.append(mat('SignBack', 0x9EA2A8, .5))
    for p in me.polygons: p.use_smooth = False; p.material_index = 1 if back == 'plain' and p.normal.z < -.5 else 0
    o = bpy.data.objects.new(key, me); o.rotation_euler = (math.pi / 2, 0, 0); o.location = c; bpy.context.collection.objects.link(o); return o
def pair(key, c, gap, snow=.05):   # one board on each side of the posts, the back one reading the right way round too, one cap of snow over both
    back = key[:-2] if key.endswith('_l') else key + '_l'; board(key, (c[0], -gap, c[2])); o = board(back, (c[0], gap, c[2])); o.rotation_euler = (math.pi / 2, 0, math.pi)
    snowcap(key, SIZE[key.replace('_l', '')] * MM, gap * 2 + .045, (c[0], 0, c[2]), snow)
def mound(x, r=.42, h=.17, seed=1): lathe('mound', [(r * 1.9, -.45), (r * 1.35, -.05), (r, h * .18), (r * .72, h * .55), (r * .42, h * .92), (r * .12, h * 1.06)], SNOW(), (x, 0, 0), 40, .10, seed)
def post(x, top, r=.062, kind='wood', seed=1, cap=True, y=0):
    g = -.9; H = top - g
    m = mat('SignBirch', 0xFFFFFF, .8, pic=BIRCH) if kind == 'birch' else mat('SignPoleRed', 0xA92A2A, .55) if kind == 'red' else mat('SignSteel', 0x9CA3AB, .45, metal=.6) if kind == 'steel' else mat('SignTimber', 0xFFFFFF, .85, pic=TIMBER)
    lathe('Post', [(r * 1.08, 0), (r * 1.04, H * .3), (r, H * .7), (r * .97, H - .02), (r * .82, H)], m, (x, y, g), 16, .035 if kind in ('wood', 'birch') else 0, seed)
    if kind == 'red':   # a cream ribbon winding up it
        v, n = [], 120
        for i in range(n + 1):
            a = i / n * math.tau * 5.5; z = .9 + (H - 1.0) * i / n
            for dz in (0, .11): v.append(((r * 1.09) * math.cos(a), (r * 1.09) * math.sin(a), z + dz))
        obj('ribbon', v, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(n)], mat('SignCream', 0xF6EBD2, .6), True, (x, y, g))
    if cap and kind == 'red': ball((x, y, top + .055), .075, mat('SignBrass', 0xE9B949, .35, metal=.5))
    elif cap: lathe('cap', [(r * 1.25, -.02), (r * 1.42, .015), (r * 1.25, .06), (r * .8, .095), (r * .1, .11)], SNOW(), (x, y, top), 18, .05, seed)
    mound(x, seed=seed)
def strap(x, z, r, w=.05): lathe('strap', [(r * 1.0, 0), (r * 1.16, .003), (r * 1.16, w - .003), (r, w)], IRON(), (x, 0, z - w / 2), 20)
SIZE = {'carnival': 2140, 'pine': 2120, 'birch': 2110, 'ski': 2340, 'cabins': 2160, 'ridge': 2120, 'mine': 2120, 'pass': 2180, 'stop': 680, 'junction': 800}   # the drawings' widths
TIMBER, BIRCH = bark('road_sign_timber', lin(0x4A301D), lin(0x86603F)), bark('road_sign_birch', lin(0xC6BBA8), lin(0xF0EADC), True)
def rel(key, c, px, py, H0): return c[0] + (px - SIZE[key] / 2) * MM, c[2] + (H0 / 2 - py) * MM   # where a point of the drawing lies

def carnival():
    G = .085; c = (0, 0, 2.0); pair('carnival', c, G); wx, wz = rel('carnival', c, 400, -20, 620); board('carnival_wheel', (wx, 0, wz), 1.16, .05); snowcap('carnival_wheel', 1.16, .05, (wx, 0, wz), .03)
    for i, px in enumerate((400, 1420)): post(rel('carnival', c, px, 0, 620)[0], 2.45 if i else 1.95, .058, 'red', 3 + i, cap=i == 1)
    b = mat('SignBulb', 0xFFD98A, .3, 5); pts = [(100, 89), (1640, 89), (1668, 100), (2022, 310), (1668, 520), (1640, 531), (100, 531), (89, 520), (89, 100)]
    seg = [(p, pts[(i + 1) % len(pts)]) for i, p in enumerate(pts)]; L = sum(math.dist(*s) for s in seg); n = 46
    for k in range(n):
        d = L * k / n
        for p, q in seg:
            l = math.dist(p, q)
            if d <= l: break
            d -= l
        X, Z = rel('carnival', c, p[0] + (q[0] - p[0]) * d / l, p[1] + (q[1] - p[1]) * d / l, 620)
        for s in (-1, 1): ball((X, s * (G + .028), Z), .0175, b, n=6)
    for k in range(24):
        a = k * math.tau / 24; r = .352 * 1.16
        if wz + r * math.sin(a) > c[2] + .36: [ball((wx + r * math.cos(a), s * .032, wz + r * math.sin(a)), .015, b, n=6) for s in (-1, 1)]
def pine():
    c = (0, 0, 1.9); pair('pine', c, .09); X, Z = rel('pine', c, 330, 70, 610); board('pine_trees', (X + .02, 0, Z + .32), 1.02, .05)
    for i, px in enumerate((420, 1450)): post(rel('pine', c, px, 0, 610)[0], 2.35 if i else 1.95, .066, 'wood', 5 + i, cap=i == 1)
def birch():
    c = (0, 0, 1.9); pair('birch', c, .095)
    for i, px in enumerate((420, 1500)): post(rel('birch', c, px, 0, 650)[0], 2.42, .07, 'birch', 7 + i)
def tee(up, down, zs, top, r=.075):   # two places, one each way
    post(0, top, r, 'wood', 11); out = []
    for key, z, s in ((up, zs[0], -1), (down, zs[1], 1)):
        c = (s * SIZE[key] * MM * .20, 0, z); pair(key + ('_l' if s < 0 else ''), c, r + .027); out.append(c)
    return out
def ski_cabins(): tee('ski', 'cabins', (2.44, 1.72), 2.86)
def ridge_mine():
    a, b = tee('ridge', 'mine', (2.36, 1.58), 2.72); board('ridge_peaks', (a[0] + .10, 0, a[2] + .44), 1.62, .04); X, Z = rel('mine', b, 1390, 62, 630)
    for i, (dx, h, r, t) in enumerate(((-.20, .17, .034, -.45), (-.11, .27, .043, -.22), (0, .36, .054, .03), (.10, .25, .043, .25), (.19, .16, .034, .48))):
        o = lathe('crystal', [(r * .9, -.05), (r, h * .7), (.002, h)], mat('SignCrystal%d' % (i % 3), (0xA77BDA, 0x6CCDBF, 0xC7A3EE)[i % 3], .22, .55), (X + dx, 0, Z), 6); o.data.polygons.foreach_set('use_smooth', [False] * len(o.data.polygons)); o.rotation_euler = (0, t, .3 * i)
def high_pass():
    c = (0, 0, 1.85); pair('pass', c, .085)
    for i, px in enumerate((410, 1560)): post(rel('pass', c, px, 0, 820)[0], 2.05 + .27 * i, .062, 'wood', 15 + i, cap=i == 1)
    q = random.Random(8); X = rel('pass', c, 410, 0, 820)[0]; m = [mat('SignRock%d' % i, h, .9) for i, h in enumerate((0x7C8087, 0x6A6E76, 0x8D8F92))]
    for k in range(20):
        a = q.uniform(0, math.tau); l = k // 7; d = .27 - l * .075; o = ball((X + d * math.cos(k * .9 + l), d * math.sin(k * .9 + l), .10 + l * .125), q.uniform(.10, .135), m[k % 3], .62, 9); o.rotation_euler = (q.uniform(-.25, .25), q.uniform(-.25, .25), a)
def traffic(key, w):
    z = 2.12; r = .042; board(key, (0, -r - .012, z), w, .022, .06, 'plain'); snowcap(key, w, .022, (0, -r - .012, z), .045); post(0, z + w * .30, r, 'steel', 31, cap=False)
    for d in (-.22, .22): ball((0, -r - .026, z + d * w * 1.5), .017, IRON(), .8, 6)

SIGNS = {'fair': carnival, 'stemA': pine, 'stemB': birch, 'pass': high_pass, 'hollow': ski_cabins, 'birch': ridge_mine, 'stop': lambda: traffic('stop', .78), 'junction': lambda: traffic('junction', .92), 'junctionL': lambda: traffic('junction_l', .92)}
for k, make in SIGNS.items():
    old = set(bpy.data.objects); make(); new = [o for o in bpy.data.objects if o not in old]; root = bpy.data.objects.new('Sign_' + k, None); bpy.context.collection.objects.link(root)
    for nm, part in (('Post_' + k, [o for o in new if o.name.startswith('Post')]), ('NoCol_' + k, [o for o in new if not o.name.startswith('Post')])):
        bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in part]; bpy.context.view_layer.objects.active = part[0]; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = o.data.name = nm; o.parent = root
        print('SIGN', nm, len(o.data.polygons), 'faces', [round(d, 2) for d in o.dimensions])
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'road_signs.glb'), export_format='GLB', export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('SIGNS_OK')
