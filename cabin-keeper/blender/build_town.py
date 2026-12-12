"""
Town pieces for the Godot 2.0 spike (godot/): a street, a car that parks, a street lamp and one small shop.

  blender.exe -b --factory-startup --python build_town.py -- <out_dir> [--preview <preview_dir>]

<out_dir> is normally godot/assets/models. Writes one .glb per piece (town_street.glb, town_car.glb, town_lamp.glb,
town_shop.glb), so each Godot scene instances only its own model. Godot imports the .glb directly (no glb_to_json step). Metres, Blender Z up; the glTF export turns
+Z into Godot's up and -Y into Godot's +Z.

  Town_street  40 m of plowed winter street along X: crowned asphalt with its own texture set (albedo, roughness, normal),
               gutters, bevelled kerbs, manholes and drains, wet ruts, faded lane paint, parking bays on the -Y side (Godot +Z,
               the building side), sidewalks (top at .15), snow in the gutters, plowed banks and the snowy ground beyond.
  Town_car     a little station wagon, front toward Blender +Y (Godot -Z, Godot's forward). "WheelFL/FR/BL/BR" are
               pivots at each axle so the game can spin them; "DriverOut" marks where the driver steps out (right side, by the curb).
  Town_lamp    a street lamp; "LampLight" marks the bulb.
  Town_shop    a small general store, origin at the middle of its front wall on the ground, front facing Blender -Y
               (Godot +Z, toward the street). "ShopDoor" is the hinge pivot (left side); "ShopLight" the ceiling lamp;
               "Shopkeeper" the spot behind the counter; "ShopFloor" the walkable floor.
"""
import bpy, math, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', 'assets')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)

roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o
def poly(name, verts, faces, m):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m); return o
def wheel(name, at, r, w, m, verts=12):
    return cone(name, r, r, w, at, m, verts=verts, rot=(0, math.pi / 2, 0))

SNOW, SNOWD = mat('Snow', 0xEEF2F8, .9), mat('SnowDirty', 0xC9CCD2, .95)

# ---------------------------------------------------------------- the street
# A plowed winter street. The asphalt has a texture set made here (asphalt_tex: albedo, roughness and normal, a square
# tile, ASPH_TILE m each way, mapped in world space like town_map.py's road network, so every road matches): aggregate grain, darker fresh patches, tar-sealed cracks. The mesh is crowned (5 cm at the
# centre), with a gutter channel at each kerb. The tile has no lanes or edges of its own (they
# showed as a repeating watermark), and reads mid-grey, not black. On top: wet ruts that catch the lamps, faded and chipped lane paint, snow in the
# gutters and against the kerbs, bevelled stone kerbs, two manhole covers and four storm drains, all modelled (no decals).
# Its west end meets the mountain road (build_road.py), whose last 40 m wear from packed snow to slush over this asphalt.
import numpy as np
x = 0
st = item('Town_street', x)
DASH, CURB = mat('LaneDash', 0xC9B470, .75), mat('Curb', 0x8B8A88, .85)
IRON = mat('Iron', 0x4E5056, .45)
L = 40.0
TEX = 2048
ASPH_TILE = 8.0   # metres a repeat of the asphalt texture, both ways: the street and every town road map it in world space
def asphalt_tex(n=TEX, seed=3):
    # Christian: the roads should read as one network. So the tile has no direction (no lanes or frosty edges, which
    # crossed at odd angles where roads met) and repeats every ASPH_TILE m both ways; the street and the town's roads
    # all take their UVs from world x and y, so the texture runs on across every join. Aggregate grain, a few pale and
    # dark stones, soft blotches, tar-sealed cracks, and wet patches (dark and glossy, for the lamps to shine in).
    nv = n
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(nv)[:, None] * nv; fx = np.fft.fftfreq(n)[None, :] * n; k = np.sqrt(fx * fx + fy * fy)
    def fnoise(scale):   # periodic (tileable) noise, features about n / scale px, -1..1
        f = np.fft.ifft2(np.fft.fft2(rng.standard_normal((nv, n))) * np.exp(-(k / scale) ** 2)).real
        return f / (np.abs(f).max() + 1e-9)
    grain = fnoise(900) * .6 + fnoise(1400) * .4           # aggregate: a few px
    stones = fnoise(500)
    macro = fnoise(3) * .05 + fnoise(7) * .03               # big soft variation, so the repeat does not show
    wetn = fnoise(4) * .8 + fnoise(12) * .35 + fnoise(40) * .1
    wet = np.clip((wetn - .3) * 2.5, 0, 1) ** 1.5           # a few puddled patches with soft, broken edges
    alb = .5 + grain * .06                                  # sRGB: frosted winter asphalt reads mid-grey
    alb = np.where(stones > .45, .63 + stones * .08, alb)   # pale stones
    alb = np.where(stones < -.5, .36, alb)                  # dark stones
    alb = alb * (1 + macro) * (1 - .06 * wet)   # wet shows mostly as gloss: darkened, the patches read as camouflage
    rough = .86 + grain * .04 - .44 * wet
    height = (grain * .35 + np.clip(stones, .3, 1) * .6) * (1 - .6 * wet)   # water fills the texture
    tar = np.zeros((nv, n))
    yy, xx = np.mgrid[-4:5, -4:5]; dist = np.sqrt(yy * yy + xx * xx)
    for c in range(7):   # tar-sealed cracks: a few wandering lines, thickest in the middle and tapering to nothing
        p = rng.uniform(0, (nv, n), 2); a = rng.uniform(0, math.tau); steps = int(rng.uniform(150, 520)); wid = rng.uniform(1.6, 3.2)
        for step in range(steps):
            a += rng.normal(0, .05); p += (math.cos(a) * 2.0, math.sin(a) * 2.0)
            r = wid * math.sin(math.pi * step / steps) ** .6 * (.75 + .25 * math.sin(step * .07))
            ix = (np.arange(-4, 5) + int(p[0])) % nv; iy = (np.arange(-4, 5) + int(p[1])) % n
            tar[np.ix_(ix, iy)] = np.maximum(tar[np.ix_(ix, iy)], np.clip(r + .5 - dist, 0, 1))   # anti-aliased disc
    alb = alb + (.38 - alb) * tar; rough = rough + (.45 - rough) * tar; height = height + tar * .12   # dark grey tar, not black
    gx = np.roll(height, -1, 0) - np.roll(height, 1, 0); gy = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    nrm = np.stack([-gx * 1.6, -gy * 1.6, np.ones_like(gx)], -1); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    def image(name, rgb, data):
        im = bpy.data.images.new(name, n, nv, alpha=False, is_data=data)   # Blender rows run bottom up: row 0 is v 0 (-Y)
        if data: im.colorspace_settings.name = 'Non-Color'   # before the pixels, or the exporter reads the data maps back as black
        px = np.ones((nv, n, 4), np.float32); px[..., :3] = rgb
        im.pixels.foreach_set(px.ravel()); im.update()
        im.file_format = 'WEBP'; im.pack(); return im
    srgb = np.clip(alb, 0, 1)[..., None].repeat(3, -1) * np.array([.98, 1.0, 1.04])
    return (image('AsphaltAlbedo', srgb, False), image('AsphaltRough', np.clip(rough, 0, 1)[..., None].repeat(3, -1), True),
            image('AsphaltNormal', nrm * .5 + .5, True))
def asphalt_mat():
    alb, rough, nrm = asphalt_tex()
    m = bpy.data.materials.new('Asphalt'); m.use_nodes = True
    nt = m.node_tree; bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    ta = nt.nodes.new('ShaderNodeTexImage'); ta.image = alb
    tr = nt.nodes.new('ShaderNodeTexImage'); tr.image = rough
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = nrm
    sep = nt.nodes.new('ShaderNodeSeparateColor'); nm = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(ta.outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(tr.outputs['Color'], sep.inputs['Color']); nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness'])
    nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    return m
ASPH = asphalt_mat()
def sidewalk_tex(n=1024, seed=9):
    """Concrete sidewalk slabs, 2.4 m square (u along the walk, v across it from the kerb out): 1.2 m slabs with saw-cut
    joints, broom lines, a little aggregate and staining, and the wet: damp patches (darker, glossier, more of them by the
    kerb where the road splashes), shallow puddles that are almost mirrors, water in the joints, and frost on the far edge."""
    rng = np.random.default_rng(seed)
    f_ = np.fft.fftfreq(n) * n; k = np.sqrt(f_[:, None] ** 2 + f_[None, :] ** 2)
    def fnoise(scale):   # tileable noise, features about n / scale px, -1..1
        q = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * np.exp(-(k / scale) ** 2)).real
        return q / (np.abs(q).max() + 1e-9)
    c = (np.arange(n) + .5) / n * 2.4
    U, V = c[None, :], c[:, None]                       # rows are v (across), columns u (along)
    ja = np.minimum(U % 1.2, 1.2 - U % 1.2); jc = np.abs(V - 1.2)
    joint = np.exp(-(np.minimum(ja, jc) / .007) ** 2)   # saw cuts, about 1.5 cm
    edge = np.exp(-(np.minimum(V, 2.4 - V) / .012) ** 2) * .6   # the arrises along both long edges
    sid = (np.floor(U / 1.2) * 3 + np.floor(V / 1.2)).astype(int); tint = np.array([1.0, .96, 1.03, .98, 1.02, .97])[sid % 6]
    grain = fnoise(420) * .6 + fnoise(260) * .4
    broom = np.repeat((np.sin(c * 2600.0 + fnoise(60)[0] * 3) * .5 + fnoise(500)[0] * .5)[None, :], n, 0)   # lines across the walk
    stain = fnoise(3) * .5 + fnoise(9) * .3
    damp = np.clip((fnoise(2) + fnoise(6) * .45) * 1.4 + .3 - .45 * V / 2.4, 0, 1)
    puddle = np.clip((fnoise(4) + fnoise(14) * .35 - .42) * 7, 0, 1) * np.clip(damp * 2 - .4, 0, 1)
    frost = np.clip((V - 2.0) / .35, 0, 1) * np.clip(.55 + fnoise(10) * .7, 0, 1) * (1 - damp)
    alb = (.6 + grain * .035 + broom * .012 + stain * .03) * tint
    alb = alb * (1 - .3 * damp) * (1 - .18 * puddle) * (1 - .45 * joint) * (1 - .15 * edge)
    alb = alb + frost * (.86 - alb) * .7
    rough = np.clip(.9 + grain * .03 - .5 * damp - .34 * puddle - .2 * joint * damp + .05 * frost, .05, 1)
    height = (grain * .25 + broom * .2) * (1 - puddle) - joint * 1.2 - edge * .5
    gx = np.roll(height, -1, 0) - np.roll(height, 1, 0); gy = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    nrm = np.stack([-gy * 1.4, -gx * 1.4, np.ones_like(gx)], -1); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    def image(name, rgb, data):
        im = bpy.data.images.new(name, n, n, alpha=False, is_data=data)
        if data: im.colorspace_settings.name = 'Non-Color'
        px = np.ones((n, n, 4), np.float32); px[..., :3] = rgb
        im.pixels.foreach_set(px.ravel()); im.update(); im.file_format = 'WEBP'; im.pack(); return im
    srgb = np.clip(alb, 0, 1)[..., None] * np.array([1.0, .99, .97])
    return (image('SidewalkAlbedo', srgb, False), image('SidewalkRough', np.clip(rough, 0, 1)[..., None].repeat(3, -1), True),
            image('SidewalkNormal', nrm * .5 + .5, True))
def sidewalk_mat():
    alb, rough, nrm = sidewalk_tex()
    m = bpy.data.materials.new('Sidewalk'); m.use_nodes = True
    nt = m.node_tree; bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    ta = nt.nodes.new('ShaderNodeTexImage'); ta.image = alb
    tr = nt.nodes.new('ShaderNodeTexImage'); tr.image = rough
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = nrm
    sep = nt.nodes.new('ShaderNodeSeparateColor'); nm = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(ta.outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(tr.outputs['Color'], sep.inputs['Color']); nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness'])
    nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    return m
WALK = sidewalk_mat()
def walk_slab(name, x0, x1, y0, y1, z1, m, parent):
    """A sidewalk block with UVs for the slab texture: u along x, v across from the kerb (|y| = 3.4) out."""
    v = [(x, y, z) for z in (-.02, z1) for (x, y) in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
    f = [(4, 5, 6, 7), (0, 3, 2, 1), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    o = poly(name, v, f, m); me_ = o.data
    for p_ in me_.polygons:   # outward: the middle of the block is inside
        cen = sum((me_.vertices[i].co for i in p_.vertices), Vector()) / len(p_.vertices); mid = Vector(((x0 + x1) / 2, (y0 + y1) / 2, z1 / 2))
        if p_.normal.dot(cen - mid) < 0: p_.flip()
    uvl = me_.uv_layers.new(name='UVMap')
    for li, lp in enumerate(me_.loops):
        co = me_.vertices[lp.vertex_index].co; uvl.data[li].uv = (co.x / 2.4, (abs(co.y) - 3.4) / 2.4)
    return put(o, parent)
DRAINS = ((-12.0, -1), (4.0, -1), (-2.0, 1), (14.0, 1))
def walk_strip(name, x, a_, b_, s, z1, m, parent, in_=.2, far=None):
    """The sidewalk along street x a_..b_ on side s: 2.4 m wide from the kerb's back (ke + .2), following the kerb in where
    the parking lane ends. UVs for the slab texture: u along x, v across from the kerb out. in_/far: a strip from ke + in_ out
    to |y| = far instead (the snow ground beyond the walk)."""
    xs = list(np.arange(a_, b_, .5)) + [b_]; v, f, uvs = [], [], []
    for px in xs:
        y0, y1 = ke(px) + in_, (far if far else ke(px) + 2.6)
        v += [(x + px, s * y0, z1), (x + px, s * y1, z1), (x + px, s * y1, -.02), (x + px, s * y0, -.02)]
    for i in range(len(xs) - 1):
        a = 4 * i
        for q in range(4):
            fc = (a + q, a + (q + 1) % 4, a + 4 + (q + 1) % 4, a + 4 + q); f.append(fc if s < 0 else fc[::-1])
    f.append((3, 2, 1, 0) if s < 0 else (0, 1, 2, 3)); e = 4 * (len(xs) - 1); f.append((e, e + 1, e + 2, e + 3) if s < 0 else (e + 3, e + 2, e + 1, e))
    o = poly(name, v, f, m); me_ = o.data
    for p_ in me_.polygons:   # outward, whatever the winding came out as (end caps: away from the strip's middle)
        cen = sum((me_.vertices[i].co for i in p_.vertices), Vector()) / len(p_.vertices)
        mx = x + (a_ + b_) / 2 if abs(p_.normal.x) > .9 else cen.x
        k_ = ke(cen.x - x); out = cen - Vector((mx, s * (k_ + in_ + (far if far else k_ + 2.6)) / 2, z1 / 2))   # from the strip's middle
        if p_.normal.dot(out) < 0: p_.flip()
    uvl = me_.uv_layers.new(name='UVMap')
    for li, lp in enumerate(me_.loops):
        co = me_.vertices[lp.vertex_index].co; uvl.data[li].uv = (co.x / 2.4, (abs(co.y) - ke(co.x - x) - .2) / 2.4)
    return put(o, parent)
# Maplewood Falls (town_map.py): Maple Lane leaves the street's +Y side (Godot -Z) here, so that side's kerb, sidewalk,
# ground, banks and gutter snow stop at this gap (street x, the lane's asphalt and kerbs).
GAPS = ((0.9, 7.3),)
GROUND_GAP = (-2.4, 10.0)   # the snow boxes beyond the sidewalk leave room for the lane's own walks as it bends (town_map.py's ground fills it)
# Hollis Oil & Gas (gas_station.py) stands on the -Y side (Godot +Z) by the town's entrance: its forecourt meets the street
# at a dropped kerb over GAS_GAP (street x), the sidewalk stops there. GAS_AT: the house's front-wall middle (town x, z).
GAS_AT = (-12.5, 17.2)
GAS_GAP = (-18.0, -3.4)   # clear of LampNear2 (street.tscn, x -2.75)
def gas_drop(px):   # 0..1: how far the -Y kerb is dropped at street x (down to a 3 cm lip, eased over the gap's first metre)
    e = min(px - GAS_GAP[0], GAS_GAP[1] - px)
    if e <= 0: return 0.0
    e = min(e / 1.0, 1.0); return e * e * (3 - 2 * e)
def in_gap(px, m=0.0): return any(a - m < px < b + m for a, b in GAPS)
def near_drain(px, s, r=.55): return any(sd == s and abs(px - dx) < r for dx, sd in DRAINS)
PK, PK_TAPER = 3.4, 4.0   # a parking lane each side (Christian: widen the street for the angled bays, don't paint them into the lanes)
def ke(px):   # |y| of the kerb face at street x: the lanes' 3.2 plus the parking lane, narrowing to 3.2 over the last PK_TAPER m of each end
    e = float(np.clip(min(px + L / 2, L / 2 - px) / PK_TAPER, 0, 1)); return 3.2 + PK * e * e * (3 - 2 * e)
def crown(px, py):   # the road's top at street (x, Blender y): 5 cm crown over the lanes, the parking lane flat, a gutter channel at each kerb
    e = float(np.clip((px + L / 2) / 5.0, 0, 1)); e = e * e * (3 - 2 * e)
    ay = abs(py); g = ke(px) - .3
    z = .05 * max(0.0, 1 - (ay / 2.9) ** 2)
    if ay > g: z = -.035 * min(1.0, (ay - g) / .15)
    elif ay > 2.9: z = 0.0
    return z * e
def vnz(a, b): return math.sin(a * 1.7 + b * .9) * .5 + math.sin(a * .37 - b * 1.3) * .5
YIN = [-2.7, -2.35, -2.0, -1.6, -1.2, -.85, -.5, 0, .5, .85, 1.2, 1.6, 2.0, 2.35, 2.7]
def ys_at(px):   # the cross-section at street x: the lanes, then the parking lane and gutter out to the kerb each side
    k = ke(px); g = k - .3; tail = [2.9 + (g - 2.9) / 3, 2.9 + (g - 2.9) * 2 / 3, g, k - .15, k]
    return [-t for t in reversed(tail)] + [-2.9] + YIN + [2.9] + tail
YS = ys_at(0.0)
DW = .31   # a drain's hole in the road: x +-DW round its centre, from the gutter (|y| ke - .3) to the kerb
def dy0(px): return ke(px) - .3
XS = np.array(sorted(set(np.arange(-L / 2, L / 2 + .01, 1.0)) | {d + e for d, _ in DRAINS for e in (-DW, DW)}))
rv, rf = [], []
for px in XS:
    for py in ys_at(px): rv.append((x + px, py, crown(px, py)))
NY = len(YS)
for i in range(len(XS) - 1):
    ya, yb = ys_at(XS[i]), ys_at(XS[i + 1])
    for j in range(NY - 1):
        if ya[j + 1] - ya[j] < 1e-4 and yb[j + 1] - yb[j] < 1e-4: continue   # the parking lane gone at the ends: no sliver faces
        xm, ym = (XS[i] + XS[i + 1]) / 2, (ya[j] + ya[j + 1] + yb[j] + yb[j + 1]) / 4
        if any(abs(xm - d) < DW and sd * ym > dy0(d) for d, sd in DRAINS): continue   # the drain's grate sits in this hole
        a = i * NY + j; rf.append((a, a + NY, a + NY + 1, a + 1))
road = poly('Road', rv, rf, ASPH)
me = road.data
uv = me.uv_layers.new(name='UVMap')
for li, lp in enumerate(me.loops):   # world space, as the town's roads (asphalt_tex)
    v = me.vertices[lp.vertex_index].co
    uv.data[li].uv = (v.x / ASPH_TILE, v.y / ASPH_TILE)
for p_ in me.polygons: p_.use_smooth = False
put(road, st)
# lane paint: faded, chipped dashes on the crown, two of them under snow
pv, pf = [], []
def flat_quad(v, f, x0, x1, y0, y1, dz):
    n = len(v); v += [(x0, y0, crown(x0 - x, y0) + dz), (x1, y0, crown(x1 - x, y0) + dz), (x1, y1, crown(x1 - x, y1) + dz), (x0, y1, crown(x0 - x, y1) + dz)]
    f.append((n, n + 1, n + 2, n + 3))
import random as _r
rr = _r.Random(9)
for k in range(14):   # clean, even centre dashes (Christian: no chipped or missing ones)
    x0 = x - L / 2 + 1.5 + k * 2.9 - .7; flat_quad(pv, pf, x0, x0 + 1.4, -.06, .06, .003)
put(poly('Dash', pv, pf, DASH), st)
# bevelled stone kerbs, a block a metre long, joined into one mesh a side
def joined(parts, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name; return o
for s in (-1, 1):
    kv, kf = [], []
    for k in range(int(L)):   # bevelled stone kerb blocks (a chamfer on the street-side top edge), small joints between them
        x0, x1 = x - L / 2 + k + .008, x - L / 2 + k + .992; dz = rr.uniform(-.004, .004)
        if s > 0:   # cut back at the side roads: the block's end face is the kerb's end
            for a_, b_ in GAPS:
                if x1 - x > a_ and x0 - x < b_:
                    if x0 - x >= a_ and x1 - x <= b_: x1 = x0
                    elif x0 - x < a_: x1 = x + a_
                    else: x0 = x + b_
            if x1 - x0 < .05: continue
        prof = [(0, -.04), (0, .135), (.035, .17), (.2, .17), (.2, -.04)]   # out from the kerb face (ke)
        n = len(kv)
        for xx in (x0, x1):
            k_ = 1 - (.17 - .03) / .17 * gas_drop(xx - x) if s < 0 else 1.0   # the gas station's dropped kerb: its tops come down to 3 cm
            kv += [(xx, s * (ke(xx - x) + py), (pz * k_ if pz > 0 else pz) + dz) for py, pz in prof]
        m_ = len(prof)
        for q in range(m_ - 1):
            f_ = (n + q, n + q + 1, n + m_ + q + 1, n + m_ + q); kf.append(f_ if s > 0 else f_[::-1])
        e0, e1 = tuple(range(n, n + m_)), tuple(range(n + m_, n + 2 * m_))
        kf += [e0[::-1] if s > 0 else e0, e1 if s > 0 else e1[::-1]]
    put(poly('Curb', kv, kf, CURB), st)
    spans = [(-L / 2, GAS_GAP[0]), (GAS_GAP[1], L / 2)] if s < 0 else [(-L / 2, GAPS[0][0]), (GAPS[0][1], L / 2)]   # the forecourt takes the walk's place
    for a_, b_ in spans:
        walk_strip('Sidewalk', x, a_, b_, s, .15, WALK, st)
    for a_, b_ in ([(-L / 2, L / 2)] if s < 0 else [(-L / 2, GROUND_GAP[0]), (GROUND_GAP[1], L / 2)]):
        walk_strip('Ground', x, a_, b_, s, .12, SNOW, st, in_=2.5, far=15.8 + PK)   # behind the kerb all along: a flat box from 5.8 lay in the parking lane
    # no snow in the gutters or along the kerbs (Christian): the parking stalls run along both kerbs and the heaps blocked the car
    for c in np.arange(-L / 2, L / 2 + .01, .5): rr.random()   # the draws the gutter snow made, so the shelves' stock below stays the same
    if s > 0: put(blob('WalkDrift', [{'co': (x - L / 2 + 1 + k * 2.6, s * (ke(-L / 2 + 1 + k * 2.6) + 2.65), .15), 'r': .22 + .06 * ((k * 5) % 3), 'size': (2.6, 1.0, .45)} for k in range(15) if not in_gap(-L / 2 + 1 + k * 2.6, 1.6)], SNOW, res=.05, ratio=.5), st)
# manhole covers, flush with the crown (tilted to its slope): a cast ring, cross bars and a lifting slot
BARS = mat('IronWorn', 0x6E7076, .35)   # the raised pattern is polished by tyres
for (mx, my) in ((-6.0, 1.6), (9.0, -1.6)):
    z0 = crown(mx, my); tilt = math.atan2(crown(mx, my + .1) - crown(mx, my - .1), .2)
    parts = [cone('Manhole', .33, .33, .03, (x + mx, my, z0 - .013), IRON, verts=20), cone('ManholeRing', .29, .29, .004, (x + mx, my, z0 + .003), IRON, verts=20)]
    parts += [box('ManholeBar', (.5, .05, .004), (x + mx, my + d, z0 + .003), BARS) for d in (-.09, .09)]
    parts += [box('ManholeBar', (.05, .5, .004), (x + mx + d, my, z0 + .003), BARS) for d in (-.09, .09)]
    for o in parts: o.rotation_euler.x += tilt
    put(joined(parts, 'Manhole'), st)
# storm drains in the gutters: a hole in the road (above), a cast frame round it, a dark well under it and a grate of
# bars with real gaps, the bars' tops flush with the gutter
DARK = mat('DrainDark', 0x111214, .9)
for (dx_, s) in DRAINS:
    y0, y1 = s * dy0(dx_), s * ke(dx_); yc = (y0 + y1) / 2; ztop = crown(dx_, (ke(dx_) - .15) * s)
    wv, wf = [], []   # the well: four walls and a floor, open at the top
    c = [(x + dx_ - DW, min(y0, y1)), (x + dx_ + DW, min(y0, y1)), (x + dx_ + DW, max(y0, y1)), (x + dx_ - DW, max(y0, y1))]
    for (cx, cy) in c: wv += [(cx, cy, crown(cx - x, abs(cy) * .999) - .002), (cx, cy, ztop - .22)]   # walls meet the road's own edge: no slit
    for k in range(4):
        a_, b_ = 2 * k, 2 * ((k + 1) % 4); wf.append((a_, b_, b_ + 1, a_ + 1))
    wf.append((7, 5, 3, 1))
    parts = [poly('DrainWell', wv, wf, DARK)]
    for ex in (-1, 1):   # the frame: a cast rim round the hole, its top just proud of the asphalt
        parts.append(box('DrainFrame', (.05, abs(y1 - y0), .05), (x + dx_ + ex * (DW - .025), yc, ztop - .02), IRON, bevel=.006))
    for ey in (y0, y1):
        parts.append(box('DrainFrame', (DW * 2, .05, .05), (x + dx_, ey - s * .025 * (1 if ey == y1 else -1), ztop - .02), IRON, bevel=.006))
    parts += [box('DrainBar', (.03, abs(y1 - y0) - .08, .04), (x + dx_ - DW + .07 + k * .068, yc, ztop - .02), IRON) for k in range(8)]
    put(joined(parts, 'Drain'), st)

# ---------------------------------------------------------------- the car
x = 50
car = item('Town_car', x)
PAINT, CREAM, GLASS, TIRE, HUB, CHROME = mat('CarPaint', 0x9B3A2E, .45), mat('CarCream', 0xEADFC4, .55), mat('CarGlass', 0x2B3440, .1), mat('Tire', 0x1E1E22, .9), mat('Hub', 0xB8B6B0, .35), mat('Chrome', 0xCFCFD2, .25)
LAMP_Y, TAIL = mat('Headlight', 0xFFF1C4, .2), mat('Taillight', 0xB0221E, .3)
put(box('Body', (1.8, 4.0, .58), (x, 0, .62), PAINT, bevel=.08), car)
put(box('Cabin', (1.62, 2.4, .58), (x, -.3, 1.18), CREAM, bevel=.09), car)
put(box('SideGlass', (1.64, 2.16, .36), (x, -.3, 1.2), GLASS), car)
put(box('Windshield', (1.44, .04, .38), (x, .91, 1.2), GLASS), car)
put(box('RearGlass', (1.44, .04, .36), (x, -1.51, 1.2), GLASS), car)
for py in (.15, -.75):
    put(box('Pillar', (1.66, .09, .4), (x, py, 1.2), CREAM), car)
put(box('Stripe', (1.82, 3.6, .06), (x, 0, .82), CREAM), car)
put(box('Grille', (.9, .03, .2), (x, 2.0, .66), CHROME), car)
for s in (-1, 1):
    put(ico('Headlight', .1, (x + s * .62, 1.99, .72), LAMP_Y, scale=(1, .4, 1)), car)
    put(box('Taillight', (.24, .03, .12), (x + s * .68, -2.0, .74), TAIL), car)
    put(box('Mirror', (.14, .06, .1), (x + s * .88, .78, 1.0), PAINT, bevel=.02), car)
# the two front doors (guest_car.gd swings them): DoorL / DoorR are hinge pivots on the front edge (y .15), the door runs
# back to y -.75. Each is a painted skin proud of the body, the cream stripe, a cream window frame round its own pane and a
# chrome handle at the back edge. DoorHoleL/R is the dark opening behind it (floor, seat cushion and seat back), hidden
# under the closed door, so an open door shows into the car instead of onto solid paint.
INSIDE, SEAT = mat('CarInside', 0x1E1B1A, .9), mat('CarSeat', 0x6B4A3A, .85)
for s, sd in ((-1, 'L'), (1, 'R')):
    hinge = empty('Door' + sd, (x + s * .905, .15, 0), car)
    put(box('DoorSkin', (.05, .88, .54), (x + s * .925, -.3, .63), PAINT, bevel=.02), hinge)
    put(box('DoorStripe', (.012, .86, .06), (x + s * .955, -.3, .82), CREAM), hinge)
    put(box('DoorSill', (.15, .88, .04), (x + s * .885, -.3, .93), CREAM, bevel=.01), hinge)
    put(box('DoorFrame', (.04, .88, .05), (x + s * .835, -.3, 1.42), CREAM), hinge)
    for py in (.12, -.72):
        put(box('DoorFrame', (.04, .06, .5), (x + s * .835, py, 1.18), CREAM), hinge)
    put(box('DoorPane', (.01, .78, .44), (x + s * .84, -.3, 1.18), GLASS), hinge)
    put(box('Handle', (.02, .14, .03), (x + s * .96, -.6, .84), CHROME), hinge)
    hole = empty('DoorHole' + sd, (x + s * .9, -.3, .6), car)
    put(box('HoleLow', (.004, .86, .52), (x + s * .914, -.3, .63), INSIDE), hole)   # outside the body's stripe (.91), inside the shut door's skin
    put(box('HoleHigh', (.004, .84, .5), (x + s * .825, -.3, 1.17), INSIDE), hole)
    put(box('SeatCushion', (.004, .62, .12), (x + s * .918, -.4, .72), SEAT, bevel=.001), hole)
    put(box('SeatBack', (.004, .3, .42), (x + s * .828, -.62, 1.12), SEAT), hole)
for py in (2.03, -2.03):
    put(box('Bumper', (1.86, .12, .14), (x, py, .4), CHROME, bevel=.03), car)
put(box('Plate', (.5, .02, .14), (x, -2.1, .52), CREAM), car)
for (wx, wy, n) in ((-.84, 1.3, 'WheelFL'), (.84, 1.3, 'WheelFR'), (-.84, -1.3, 'WheelBL'), (.84, -1.3, 'WheelBR')):
    w = empty(n, (x + wx, wy, .34), car)
    put(wheel(n + 'Tire', (x + wx, wy, .34), .34, .24, TIRE), w)
    put(wheel(n + 'Hub', (x + wx + (.01 if wx > 0 else -.01), wy, .34), .17, .24, HUB, verts=8), w)
# a roof rack with a pair of wooden skis, and snow on the roof
RACK, SKI = mat('Rack', 0x2E2A28, .5), mat('SkiWood', 0x8A5A36, .7)
for py in (.35, -.95):
    put(box('RackBar', (1.5, .05, .05), (x, py, 1.51), RACK), car)
for s in (-.3, .3):
    put(box('Ski', (.09, 2.1, .03), (x + s, -.3, 1.555), SKI, bevel=.01), car)
put(blob('RoofSnow', [{'co': (x + a, -.3 + b, 1.5), 'r': .3, 'size': (1.6, 2.2, .3)} for (a, b) in ((-.35, .5), (.35, .5), (-.35, -.6), (.35, -.6), (0, 0))], SNOW, res=.04, ratio=.5), car)
put(blob('HoodSnow', [{'co': (x + a, 1.45, .92), 'r': .22, 'size': (2.0, 1.4, .25)} for a in (-.4, .4)], SNOW, res=.04, ratio=.5), car)
empty('DriverOut', (x + 1.4, .1, 0), car)   # curb side, so they never walk through the car

# ---------------------------------------------------------------- the street lamp
x = 60
lp = item('Town_lamp', x)
IRON, LGLASS = mat('LampIron', 0x2A2826, .5), mat('LampGlass', 0xFFE6A8, .2)
put(cone('LampBase', .16, .11, .35, (x, 0, .175), IRON, verts=8), lp)
put(cone('LampPost', .06, .045, 3.0, (x, 0, 1.85), IRON, verts=8), lp)
put(box('LampArm', (.05, .5, .05), (x, .22, 3.3), IRON), lp)
put(cone('LampHood', .02, .26, .2, (x, .45, 3.24), IRON, verts=8), lp)
put(ico('LampBulb', .12, (x, .45, 3.05), LGLASS, sub=2), lp)
put(blob('LampSnow', [{'co': (x, .45, 3.36), 'r': .14, 'size': (1.4, 1.4, .4)}], SNOW, res=.02, ratio=.5), lp)
empty('LampLight', (x, .45, 3.0), lp)

# ---------------------------------------------------------------- the road's streetlight: a full-size highway light
# An 8 m galvanised pole on a concrete footing, a davit arm curving out 2.7 m over the lane (+Y, Godot -Z) and a cobra-head
# luminaire with a flat glass lens underneath ("LampGlass", lit by lamp.gd) and a photocell on top. "LampLight" marks the lens.
x = 80
sl = item('Town_streetlight', x)
STEEL, CONC = mat('PoleSteel', 0x8C9296, .45), mat('Footing', 0x8E8A84, .9)
HEAD, SGLASS = mat('HeadGrey', 0x6E7378, .5), LGLASS   # one LampGlass: a second mat() of that name would become LampGlass.001
put(box('PoleFooting', (.5, .5, .5), (x, 0, 0), CONC, bevel=.03), sl)
put(turned('PoleBase', (x, 0, .24), (x, 0, .5), [(0, .17), (.35, .16), (.5, .13), (1, .12)], STEEL, seg=10), sl)
put(turned('Pole', (x, 0, .45), (x, 0, 7.75), [(0, .12), (1, .07)], STEEL, seg=10), sl)
put(ico('PoleCap', .075, (x, 0, 7.75), STEEL, sub=1), sl)
arc = [(0, 7.5), (.18, 7.95), (.6, 8.25), (1.25, 8.4), (2.0, 8.45), (2.55, 8.45)]   # (out, up): leaves the pole, curves to level
for k in range(len(arc) - 1):
    (y0, z0), (y1, z1) = arc[k], arc[k + 1]
    r0, r1 = .062 - k * .004, .058 - k * .004
    put(turned('Arm%d' % k, (x, y0, z0), (x, y1, z1), [(-.03, r0), (1.03, r1)], STEEL, seg=8), sl)
hy, hz = 2.95, 8.4
put(ico('LampHead', 1, (x, hy, hz), HEAD, scale=(.21, .5, .1), sub=2), sl)
put(ico('LampHeadNeck', 1, (x, hy - .48, hz + .02), HEAD, scale=(.09, .12, .07), sub=1), sl)
put(ico('LampBulb', 1, (x, hy + .04, hz - .065), SGLASS, scale=(.16, .36, .045), sub=2), sl)
put(cone('Photocell', .035, .03, .05, (x, hy - .25, hz + .11), HEAD, verts=8), sl)
put(blob('LampSnow', [{'co': (x, hy, hz + .085), 'r': .14, 'size': (1.3, 3.0, .45)}], SNOW, res=.02, ratio=.5), sl)
put(blob('ArmSnow', [{'co': (x, 1.6, 8.47), 'r': .07, 'size': (.9, 6.0, .5)}], SNOW, res=.02, ratio=.5), sl)
empty('LampLight', (x, hy + .04, hz - .12), sl)

# ---------------------------------------------------------------- the shop
from mathutils import Euler
def glow(name, hexcol, strength=1.0, rough=.4):
    """A material that gives its own light (lanterns, lit windows, bulbs): glTF emissive, so Godot shows it at night."""
    m = mat(name, hexcol, rough); b = m.node_tree.nodes.get('Principled BSDF')
    b.inputs['Emission Color'].default_value = (*lin(hexcol), 1); b.inputs['Emission Strength'].default_value = strength
    return m
def darker(hexcol, k=.8): return sum(int(((hexcol >> s_) & 255) * k) << s_ for s_ in (16, 8, 0))
class Mesher:
    """Many small boxes as ONE mesh (siding boards, stones, slats): an object each made thousands of nodes and colliders
    in Godot. box() takes an optional (rx, ry, rz) rotation about the box's centre."""
    def __init__(self): self.v, self.f = [], []
    def box(self, c, size, rot=None):
        R = Euler(rot).to_matrix() if rot else None; n = len(self.v)
        for (a, b, cc) in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
            o = Vector((a * size[0] / 2, b * size[1] / 2, cc * size[2] / 2))
            if R: o = R @ o
            self.v.append((c[0] + o.x, c[1] + o.y, c[2] + o.z))
        self.f += [(n, n + 3, n + 2, n + 1), (n + 4, n + 5, n + 6, n + 7), (n, n + 1, n + 5, n + 4), (n + 1, n + 2, n + 6, n + 5), (n + 2, n + 3, n + 7, n + 6), (n + 3, n, n + 4, n + 7)]
    def cyl(self, c, r, h, n=10):   # an upright n-sided cylinder centred on c
        k = len(self.v)
        for zz in (-h / 2, h / 2):
            for i in range(n): a = i * math.tau / n; self.v.append((c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2] + zz))
        self.f += [tuple(k + i for i in range(n))[::-1], tuple(k + n + i for i in range(n))] + [(k + i, k + (i + 1) % n, k + n + (i + 1) % n, k + n + i) for i in range(n)]
    def out(self, name, m, parent):
        if self.v: put(poly(name, self.v, self.f, m), parent)
TAU_ = math.tau
STONE, STONE2, TIMBER = mat('Stone', 0x8E8A84, .9), mat('StoneDark', 0x6F6A64, .9), mat('Timber', 0x5A3A26, .8)
EVER, BERRY, BOW = mat('Evergreen', 0x3E5A3C, .85), mat('Berry', 0xB8322E, .5), mat('Bow', 0xB0302A, .6)
LANTERN, IRONK = glow('LanternGlow', 0xFFC978, 3.0), mat('LanternIron', 0x2A2826, .5)
def stones(M, x0, x1, y, z0, z1, d=.06, axis='x', rows=2, seed=0):
    """A band of fitted stones along a wall face (axis 'x': the face at y; axis 'y': the face at x = y)."""
    r_ = _r.Random(seed); h = (z1 - z0) / rows
    for k in range(rows):
        t = x0 + (r_.uniform(0, .2) if k % 2 else 0)
        while t < x1 - .05:
            w = min(r_.uniform(.25, .45), x1 - t); hh = h * r_.uniform(.82, .95); zc = z0 + h * (k + .5) + r_.uniform(-.01, .01)
            dd = d * r_.uniform(.7, 1.1)
            M.box((t + w / 2, y, zc) if axis == 'x' else (y, t + w / 2, zc), (w - .03, dd, hh) if axis == 'x' else (dd, w - .03, hh))
            t += w
def lap(M, x0, x1, y, z0, z1, holes=(), axis='x', step=.24, width=None):
    """Lap siding: a board edge every `step` up a wall, round the window and door `holes` (a, b, za, zb).
    `width(z)` gives a gable's half width with height instead of x0..x1."""
    z = z0 + step
    while z < z1 - .03:
        segs = [(x0, x1) if width is None else (-width(z), width(z))]
        for a, b, za, zb in holes:
            if za - .02 < z < zb + .02:
                segs = [q for (p_, r2) in segs for q in ((p_, min(r2, a)), (max(p_, b), r2)) if q[1] - q[0] > .05]
        for a, b in segs:
            M.box(((a + b) / 2, y, z) if axis == 'x' else (y, (a + b) / 2, z), (b - a, .025, .03) if axis == 'x' else (.025, b - a, .03))
        z += step
def chimney(parent, cx, cy, z0, z1, w=.62, seed=1):
    """A stone chimney from z0 (inside the roof) to z1: a core, fitted stones on all four faces, a cap and snow."""
    put(box('ChimneyCore', (w - .04, w - .04, z1 - z0), (cx, cy, (z0 + z1) / 2), STONE2), parent)
    M = Mesher(); rows = max(2, int((z1 - z0) / .17))
    for sy in (-1, 1):
        stones(M, cx - w / 2, cx + w / 2, cy + sy * (w / 2 - .02), z0, z1, d=.06, rows=rows, seed=seed + sy)
        stones(M, cy - w / 2, cy + w / 2, cx + sy * (w / 2 - .02), z0, z1, d=.06, axis='y', rows=rows, seed=seed + 5 + sy)
    M.out('ChimneyStone', STONE, parent)
    put(box('ChimneyCap', (w + .14, w + .14, .1), (cx, cy, z1 + .05), STONE2, bevel=.02), parent)
    put(blob('ChimneySnow', [{'co': (cx, cy, z1 + .12), 'r': .2, 'size': (1.7, 1.7, .55)}], SNOW, res=.025, ratio=.5), parent)
def wreath(parent, cx, cy, cz, r=.2):
    """An evergreen wreath on a front wall (facing -Y): berries round it, a red bow at the bottom."""
    put(torus('Wreath', r, r * .32, (cx, cy, cz), EVER, rot=(math.pi / 2, 0, 0), seg=16, ring=6), parent)
    M = Mesher()
    for k in range(9):
        a = k * TAU_ / 9 + .3
        if not 4.2 < a % TAU_ < 5.2: M.box((cx + r * math.cos(a), cy - r * .3, cz + r * math.sin(a)), (.035, .035, .035))
    M.out('WreathBerries', BERRY, parent)
    B = Mesher()
    for sx in (-1, 1):
        B.box((cx + sx * .06, cy - r * .35, cz - r), (.1, .03, .06), rot=(0, sx * .5, 0))
        B.box((cx + sx * .04, cy - r * .35, cz - r - .1), (.04, .02, .14), rot=(0, sx * .3, 0))
    B.out('WreathBow', BOW, parent)
def lantern(parent, cx, cy, cz, out=-1):
    """A wall lantern on a bracket: out -1 sticks out toward -Y (a front wall), -2 toward -X, 2 toward +X."""
    M = Mesher(); ax = abs(out) == 2; sg = 1 if out == 2 else -1
    arm = (sg * .14, 0) if ax else (0, sg * .14)
    M.box((cx + arm[0] * .7, cy + arm[1] * .7, cz + .2), (.2, .03, .03) if ax else (.03, .2, .03))
    lx, ly = cx + arm[0] * 1.6, cy + arm[1] * 1.6
    M.box((lx, ly, cz - .12), (.17, .17, .03)); M.box((lx, ly, cz + .12), (.19, .19, .03))
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)): M.box((lx + a * .075, ly + b * .075, cz), (.02, .02, .24))
    M.box((lx, ly, cz + .18), (.04, .04, .08))
    M.out('LanternFrame', IRONK, parent)
    put(box('LanternGlass', (.13, .13, .22), (lx, ly, cz), LANTERN), parent)
    put(blob('LanternSnow', [{'co': (lx, ly, cz + .15), 'r': .07, 'size': (1.4, 1.4, .5)}], SNOW, res=.015, ratio=.5), parent)
def barrel(parent, cx, cy, h=.7, r=.26, snow=True):
    W_ = mat('BarrelWood', 0x8A5A36, .8)
    put(cone('Barrel', r * .9, r * .9, h, (cx, cy, h / 2), W_, verts=12), parent)
    put(cone('BarrelBulge', r, r, h * .5, (cx, cy, h / 2), W_, verts=12), parent)
    for zz in (h * .18, h * .82): put(torus('BarrelHoop', r * .93, .018, (cx, cy, zz), IRONK, seg=14, ring=4), parent)
    if snow: put(blob('BarrelSnow', [{'co': (cx, cy, h + .02), 'r': r * .75, 'size': (1.4, 1.4, .4)}], SNOW, res=.02, ratio=.5), parent)
def shrub(parent, cx, cy, cz, r=.3, name='Shrub'):
    put(blob(name, [{'co': (cx + a * r, cy + b * r, cz + c * r), 'r': r * .75} for a, b, c in ((0, 0, 0), (.5, .1, -.15), (-.5, -.1, -.1), (.1, .4, .2))], EVER, res=.04, ratio=.5), parent)
    put(blob(name + 'Snow', [{'co': (cx + a * r * .3, cy, cz + r * .62), 'r': r * .45, 'size': (1.2, 1.2, .55)} for a in (-1, 1)], SNOW, res=.025, ratio=.5), parent)
def bench(parent, cx, cy, w=1.3):
    M = Mesher()
    for k in range(3): M.box((cx, cy - .12 + k * .13, .45), (w, .11, .04))
    for k in range(2): M.box((cx, cy + .2, .62 + k * .16), (w, .03, .1), rot=(-.15, 0, 0))
    for sx in (-1, 1):
        M.box((cx + sx * (w / 2 - .1), cy - .1, .22), (.06, .06, .45)); M.box((cx + sx * (w / 2 - .1), cy + .18, .4), (.06, .06, .8))
    M.out('Bench', mat('BenchWood', 0x6E4A2E, .8), parent)
    put(blob('BenchSnow', [{'co': (cx + a * w * .3, cy + .02, .47), 'r': .09, 'size': (2.6, 1.6, .4)} for a in (-1, 0, 1)], SNOW, res=.02, ratio=.5), parent)
def aboard(parent, cx, cy, lines=3):
    """A chalk sandwich board on the sidewalk, a few lines chalked on its front."""
    M, C, L = Mesher(), Mesher(), Mesher()
    for sy, a in ((-1, -.22), (1, .22)):
        M.box((cx, cy + sy * .1, .42), (.56, .035, .84), rot=(a, 0, 0))
        C.box((cx, cy + sy * .12, .47), (.46, .02, .6), rot=(a, 0, 0))
    for k in range(lines):   # on the front face, which leans back: its y follows the lean with height
        zz = .66 - k * .15
        L.box((cx - .04 + (k % 2) * .05, cy - .1 - .028 + (zz - .42) * math.tan(.22), zz), (.28 - (k % 2) * .1, .012, .025), rot=(-.22, 0, 0))
    M.out('BoardFrame', mat('BenchWood', 0x6E4A2E, .8), parent); C.out('Chalk', mat('Chalk', 0x2B2E2C, .9), parent)
    L.out('ChalkWriting', mat('ChalkLines', 0xE8E2D4, .9), parent)
def crate(M, cx, cy, cz, w=.55, d=.4, h=.3):
    for sy in (-1, 1): M.box((cx, cy + sy * (d / 2 - .015), cz), (w, .03, h))
    for sx in (-1, 1): M.box((cx + sx * (w / 2 - .015), cy, cz), (.03, d, h))
    M.box((cx, cy, cz - h / 2 + .015), (w, d, .03))
def hang_sign(parent, emblem, AWN, bx, by, bz, w=.6, h=.55, board=None):
    """A sign hung from an iron arm out of a side wall (the wall at bx - .8, the arm along +X), carved with `emblem`
    on both faces."""
    M = Mesher()
    M.box((bx - .38, by, bz + h / 2 + .14), (.85, .035, .035)); M.box((bx - .62, by, bz + h / 2 - .05), (.03, .03, .4), rot=(0, .9, 0))
    for sy in (-1, 1): M.box((bx + sy * w * .3, by, bz + h / 2 + .07), (.015, .015, .14))
    M.out('SignArm', IRONK, parent)
    g = empty('HangSign', (bx, by, bz), parent)
    put(box('HangBoard', (w, .05, h), (bx, by, bz), board or mat('ShopWood', 0x8A5A36, .75), bevel=.012), g)
    put(box('HangEdge', (w + .06, .035, h + .06), (bx, by, bz), mat('ShopTrim', 0xEFE3C8, .7), bevel=.01), g)
    for turn in (0, math.pi):
        e = empty('HangFace', (bx, by, bz), g)
        emblem(bx, by - .045, bz, e, AWN)
        e.rotation_euler.z = turn
    g.rotation_euler.z = math.pi / 2
    put(blob('SignArmSnow', [{'co': (bx - .38, by, bz + h / 2 + .17), 'r': .03, 'size': (14.0, 1.4, .6)}], SNOW, res=.012, ratio=.5), parent)
SHOP_COMMON = dict(TRIM=mat('ShopTrim', 0xEFE3C8, .7), FLOOR=mat('ShopFloor', 0x7A5234, .8), ROOF=mat('ShopRoof', 0x3E2B23, .85),
                   WOOD=mat('ShopWood', 0x8A5A36, .75), WGLASS=glow('ShopGlass', 0x6E5A3E, 2.0, .08))   # lit from inside: warm at night
def parcel(x, y, z, sh, AWN):   # the general store's lantern-and-parcel: a parcel tied with string
    put(box('Emblem', (.34, .04, .26), (x, y, z), SHOP_COMMON['TRIM'], bevel=.01), sh)
    put(box('EmblemTie', (.04, .045, .28), (x, y - .005, z), AWN), sh)
    put(box('EmblemTie', (.36, .045, .04), (x, y - .005, z), AWN), sh)
def cash_register(parent_, cx, cy, cz, s=1.0):
    """An old brass cash register on a wooden cash drawer, keys toward -Y: a sloped bed of round keys in rows, a crank on
    its right side, and the tall back with the sale tabs showing in a little window. Built facing -Y, then turned round
    so the keys face the keeper behind the counter (+Y; Christian: it stood backwards in the hardware store and diner)."""
    parent = empty('Register', (cx, cy, cz), parent_)
    BR, BRD = mat('RegBrass', 0xC9A15A, .3), mat('RegBrassDark', 0x8A6A32, .4)
    KEY, TAB = mat('RegKey', 0xF2EAD6, .4), mat('RegTab', 0xF4EBD8, .5)
    put(box('RegisterDrawer', (.46 * s, .44 * s, .1 * s), (cx, cy, cz + .05 * s), mat('RegWood', 0x5A3A26, .6), bevel=.01 * s), parent)
    put(box('RegisterPull', (.08 * s, .02 * s, .025 * s), (cx, cy - .225 * s, cz + .05 * s), BR), parent)
    put(box('RegisterBody', (.42 * s, .3 * s, .2 * s), (cx, cy + .06 * s, cz + .2 * s), BR, bevel=.025 * s), parent)
    a = math.radians(32)
    put(box('RegisterBed', (.4 * s, .2 * s, .04 * s), (cx, cy - .13 * s, cz + .17 * s), BRD, rot=(a, 0, 0)), parent)
    K = Mesher()
    for r_ in range(3):
        for c_ in range(7):
            t = -.07 + r_ * .07
            K.box((cx + (-.15 + c_ * .05) * s, cy + (-.13 + t * math.cos(a)) * s, cz + (.2 + t * math.sin(a)) * s), (.03 * s, .03 * s, .03 * s), rot=(a, 0, 0))
    K.out('RegisterKeys', KEY, parent)
    put(box('RegisterBack', (.34 * s, .12 * s, .22 * s), (cx, cy + .13 * s, cz + .4 * s), BR, bevel=.02 * s), parent)
    put(box('RegisterCrest', (.24 * s, .1 * s, .06 * s), (cx, cy + .13 * s, cz + .54 * s), BR, bevel=.02 * s), parent)
    put(box('RegisterWindow', (.24 * s, .01 * s, .08 * s), (cx, cy + .068 * s, cz + .43 * s), mat('RegGlass', 0x2A2420, .2)), parent)
    T_ = Mesher()
    for k in range(3): T_.box((cx + (-.07 + k * .07) * s, cy + .06 * s, cz + .43 * s), (.05 * s, .01 * s, .06 * s))
    T_.out('RegisterTabs', TAB, parent)
    put(cone('RegisterCrankHub', .035 * s, .035 * s, .03 * s, (cx + .225 * s, cy + .05 * s, cz + .22 * s), BRD, verts=10, rot=(0, math.pi / 2, 0)), parent)
    put(box('RegisterCrank', (.02 * s, .02 * s, .14 * s), (cx + .245 * s, cy + .05 * s, cz + .16 * s), BRD), parent)
    put(cone('RegisterCrankKnob', .02 * s, .02 * s, .05 * s, (cx + .27 * s, cy + .05 * s, cz + .1 * s), mat('RegWood', 0x5A3A26, .6), verts=8, rot=(0, math.pi / 2, 0)), parent)
    parent.rotation_euler.z = math.pi
def hardware_porch(sh, x, SW, SD, H, T, DW, half, AWN, TRIM):
    """The hardware store's front porch (Christian's country-store references, in the shop's own navy, cream and orange):
    a plank deck with a step at the door, four posts under a shed roof with snow on it and an orange-and-cream valance,
    side rails, and the goods set out: a barrel of axe handles, rock salt, snow shovels leaning on the rail, a bench, a
    chalk board on the walk. The lumber lean-to stands on the east side, away from the post office."""
    PW, PR, DK = mat('PorchWood', 0x7A5638, .8), mat('ShopRoof', 0x3E2B23, .85), .2
    W0, PY = half + .15, -1.7
    put(box('PorchDeck', (2 * W0, -PY, DK), (x, PY / 2, DK / 2), PW), sh)
    PL = Mesher()   # plank seams across the deck
    for k in range(1, 12): PL.box((x, PY * k / 12, DK + .001), (2 * W0 - .02, .008, .002))
    PL.out('PorchSeams', mat('PorchGap', 0x2E2018, .9), sh)
    put(box('PorchSkirt', (2 * W0, .04, DK + .5), (x, PY - .02, (DK - .5) / 2), TRIM), sh)   # down past the walk, which drops away here
    put(box('PorchStep', (1.7, .36, DK / 2 + .6), (x, PY - .2, (DK / 2 - .6) / 2), PW), sh)   # sunk into the walk, so it never floats over it
    PO = Mesher()
    for px in (-W0 + .08, -.95, .95, W0 - .08):
        PO.box((x + px, PY + .1, DK + 1.23), (.12, .12, 2.46)); PO.box((x + px, PY + .1, DK + .06), (.18, .18, .12)); PO.box((x + px, PY + .1, DK + 2.4), (.18, .18, .1))
    PO.box((x, PY + .1, DK + 2.52), (2 * W0, .14, .16))
    for sx in (-1, 1):   # side rails from the end posts to the wall, with balusters
        PO.box((x + sx * (W0 - .08), PY / 2 + .05, DK + .9), (.07, -PY - .2, .07)); PO.box((x + sx * (W0 - .08), PY / 2 + .05, DK + .12), (.07, -PY - .2, .06))
        for k in range(7): PO.box((x + sx * (W0 - .08), PY + .3 + k * .2, DK + .5), (.04, .04, .76))
    PO.out('PorchPosts', TRIM, sh)
    zw, zf = H - .18, DK + 2.62   # the shed roof: from under the fascia down to the beam
    a = math.atan2(zw - zf, -PY + .25); L_ = math.hypot(zw - zf, -PY + .25)
    put(box('PorchRoof', (2 * W0 + .3, L_, .08), (x, (PY - .25) / 2, (zw + zf) / 2 + .04), PR, rot=(a, 0, 0)), sh)
    put(box('PorchRoofSnow', (2 * W0 + .2, L_ - .1, .07), (x, (PY - .25) / 2 - .05 * math.sin(a), (zw + zf) / 2 + .1), SNOW, rot=(a, 0, 0)), sh)
    put(blob('PorchSnowEdge', [{'co': (x - W0 + .1 + k * .42, PY - .2, zf + .06), 'r': .07 + .015 * (k % 3), 'size': (2.2, 1.2, .8)} for k in range(int(2 * W0 / .42) + 1)], SNOW, res=.025, ratio=.5), sh)
    VA, VB = Mesher(), Mesher(); n_ = 14
    for k in range(n_):   # the valance under the roof's edge: orange and cream stripes with a scalloped hem
        cx = x - W0 + (k + .5) * 2 * W0 / n_
        Q = VA if k % 2 == 0 else VB
        Q.box((cx, PY - .02, DK + 2.37), (2 * W0 / n_ + .003, .02, .18)); Q.box((cx, PY - .02, DK + 2.27), (2 * W0 / n_ * .6, .02, .05))
    VA.out('Valance', AWN, sh); VB.out('ValanceStripe', TRIM, sh)
    # the goods on the porch, on an empty raised to the deck
    up = empty('PorchGoods', (x, 0, 0), sh)
    barrel(up, x - half + .35, -1.15, snow=False)
    H2 = Mesher()
    for a_, b_ in ((-.08, -.06), (.06, .05), (0, .1), (.1, -.08), (-.1, .07), (.03, -.1)):
        H2.box((x - half + .35 + a_, -1.15 + b_, 1.0), (.03, .03, 1.1), rot=(b_ * 1.5, a_ * 1.5, 0))
    H2.out('BarrelHandles', mat('HandleWood', 0xC89B62, .7), up)
    for k, (bx_, bz_, r_) in enumerate(((-.6, .07, .05), (-.15, .07, -.06), (-.38, .19, .03))):   # rock salt bags
        put(box('SaltBag', (.42, .3, .14), (x - 1.75 + bx_ * .4, -1.25, bz_ + .01), mat('Burlap', 0xC2A878, .9), rot=(0, 0, r_), bevel=.05), up)
        put(box('SaltBagBand', (.43, .31, .03), (x - 1.75 + bx_ * .4, -1.25, bz_ + .01), AWN, rot=(0, 0, r_)), up)
    bench(up, x + 1.85, -.8, w=1.2)
    up.location.z = DK
    S_, B_ = Mesher(), Mesher()
    for k in range(3):   # snow shovels leaning on the west rail, blades in the snow
        yy = -1.35 + k * .4
        S_.box((x - W0 - .28, yy, .62), (.035, .035, 1.2), rot=(0, math.radians(-12), 0))
        B_.box((x - W0 - .4, yy, .2), (.03, .3, .36), rot=(0, math.radians(-12), 0))
    S_.out('ShovelHandles', mat('HandleWood', 0xC89B62, .7), sh); B_.out('ShovelBlades', mat('ShovelRed', 0xB0413A, .5), sh)
    aboard(sh, x + 1.2, -2.35)
    # the lumber lean-to on the east side: posts, a shed roof under snow, stacked boards on bearers
    L, P2 = Mesher(), Mesher()
    for yy in (.3, SD - .3): P2.box((x + half + 1.3, yy, 1.1), (.12, .12, 2.2))
    P2.box((x + half + 1.3, SD / 2, 2.22), (.14, SD - .4, .12))
    P2.out('ShedPosts', TIMBER, sh)
    sl = math.radians(18)
    put(box('ShedRoof', (1.75, SD + .1, .1), (x + half + .78, SD / 2, 2.55), PR, rot=(0, sl, 0)), sh)
    put(box('ShedSnow', (1.65, SD, .06), (x + half + .78 + .06 * math.sin(sl), SD / 2, 2.55 + .06 * math.cos(sl) + .02), SNOW, rot=(0, sl, 0)), sh)
    put(blob('ShedSnowEdge', [{'co': (x + half + .78 + .82 * math.cos(sl), .1 + k * .45, 2.55 - .82 * math.sin(sl) + .07), 'r': .07 + .02 * (k % 2), 'size': (1.2, 2.0, .9)} for k in range(12)], SNOW, res=.025, ratio=.5), sh)
    rr3 = _r.Random(5)
    for k in range(7):
        for j in range(3):
            L.box((x + half + .3 + j * .32 + rr3.uniform(-.02, .02), SD / 2 + rr3.uniform(-.15, .15), .18 + k * .07), (.28, SD - 1.2, .05), rot=(0, 0, rr3.uniform(-.04, .04) * (k > 4)))
    for yy in (.9, SD - .9): L.box((x + half + .62, yy, .07), (1.1, .12, .1))
    L.out('Lumber', mat('Lumber', 0xD9B47E, .8), sh)
def hardware_inside(sh, x, SW, SD, H, T, WOOD, TRIM, AWN):
    """Inside the hardware store (Christian's 1970s references): worn plank floor, wooden shelving to the ceiling on the
    left wall and the back, packed with paint and oil cans, boxes and jars; a pegboard of hand tools behind the counter
    and on the right wall; a glass display counter of bolts with a brass register, a bell and a calendar; a table of
    slanted nail bins with price cards; section signs hung from the ceiling; buckets, rope and a lantern on hooks;
    toolboxes and a sled by the window; schoolhouse lamps overhead."""
    SH, PEG, INK = mat('ShelfWood', 0x9A6A40, .75), mat('Pegboard', 0x8E6A44, .85), mat('SignInk', 0x2A2220, .6)
    STEEL, IRN, RED = mat('ToolSteel', 0x9AA0A6, .35), mat('LanternIron', 0x2A2826, .5), mat('ToolRed', 0xB0302A, .45)
    HW = mat('HandleWood', 0xC89B62, .7)
    X0, X1, Y0, Y1, Z0 = x - SW / 2 + T, x + SW / 2 - T, T, SD - T, .05
    rr = _r.Random(77)
    CAN_C = [0xC0392B, 0x2E5A8C, 0xE0B23A, 0x3F7F4A, 0xEFE3C8, 0x6B4C6F, 0xD9772E, 0x4C6577]
    cans, TIN = {}, Mesher()
    def can(cx, cy, cz, r=.065, h=.15):   # a tin can with a paper label round its middle
        TIN.cyl((cx, cy, cz + h / 2), r * .9, h, 10)
        c = rr.choice(CAN_C); cans.setdefault(c, Mesher()).cyl((cx, cy, cz + h * .48), r * .92, h * .62, 10)
    boxes, TAPE, PRINT, INKB = {}, Mesher(), Mesher(), Mesher()
    KRAFT_C = (0xC9A46A, 0xB88A52, 0xE0C890, 0xD8C8A8)
    def carton(cx, cy, cz, w, d, h, face):
        """A cardboard box (Christian: make the boxes look like boxes): packing tape over the flap seam along its long
        side and down both ends; shipping cartons get a stencilled mark on the front, printed product boxes a label.
        `face` is the side toward the room: 'x' (+X, the left wall) or 'y' (-Y, the back wall)."""
        c = rr.choice(KRAFT_C + (0xC0392B, 0xE0B23A))
        boxes.setdefault(c, Mesher()).box((cx, cy, cz + h / 2), (w, d, h))
        tw, top = .045, cz + h
        if w >= d:
            TAPE.box((cx, cy, top + .002), (w + .006, tw, .004))
            for s_ in (-1, 1): TAPE.box((cx + s_ * (w / 2 + .002), cy, top - .035), (.004, tw, .07))
        else:
            TAPE.box((cx, cy, top + .002), (tw, d + .006, .004))
            for s_ in (-1, 1): TAPE.box((cx, cy + s_ * (d / 2 + .002), top - .035), (tw, .004, .07))
        fw = d if face == 'x' else w
        def on_front(u, v, sw, sh_, M):   # a flat patch on the front face, u across it, v up from the box's bottom
            if face == 'x': M.box((cx + w / 2 + .002, cy + u, cz + v), (.004, sw, sh_))
            else: M.box((cx + u, cy - d / 2 - .002, cz + v), (sw, .004, sh_))
        if c in KRAFT_C:
            on_front(-fw * .18, h * .62, fw * .34, h * .16, INKB)   # a stencilled block of maker's marks
            on_front(-fw * .18, h * .38, fw * .26, h * .07, INKB)
        else:
            on_front(0, h * .5, fw * .62, h * .42, PRINT)            # the product label
            on_front(0, h * .5, fw * .5, h * .08, INKB)
    def clear_of(a, ln, ups, m=.04):
        """Slide an item spanning [a, a + ln] past any shelf upright it would cut through."""
        moved = True
        while moved:
            moved = False
            for u in ups:
                if a < u + m and a + ln > u - m: a, moved = u + m, True
        return a
    # ---- shelving: the left wall (y .5..4.6) and the back wall's left half, four shelves to near the ceiling
    S = Mesher(); levels = (.12, .62, 1.12, 1.62, 2.12)
    sx0 = X0 + .22
    for z_ in levels: S.box((sx0, (.55 + Y1) / 2, z_), (.42, Y1 - .55, .03))
    ups_y = list(np.arange(.55, Y1 + .01, 1.03))
    for yy in ups_y: S.box((sx0, yy, 1.3), (.42, .04, 2.6))
    S.box((X0 + .01, (.55 + Y1) / 2, 1.3), (.02, Y1 - .55, 2.6))
    bx1 = x + .1
    for z_ in levels: S.box(((X0 + .44 + bx1) / 2, Y1 - .22, z_), (bx1 - X0 - .44, .42, .03))
    ups_x = list(np.arange(X0 + .44, bx1 + .01, (bx1 - X0 - .44) / 2))
    for xx in ups_x: S.box((xx, Y1 - .22, 1.3), (.04, .42, 2.6))
    S.box(((X0 + bx1) / 2, Y1 - .22, 2.62), (bx1 - X0, .46, .05))   # the top board ends with the shelving (it ran on past it)
    S.out('Shelving', SH, sh)
    for li, z_ in enumerate(levels):   # stock: rows of cans and cartons on every shelf, never through an upright
        zt = z_ + .015
        y = .62
        while True:
            if rr.random() < .55:
                y = clear_of(y, .2, ups_y)
                if y + .2 > Y1 - .45: break
                for k in range(rr.randint(2, 4)): can(sx0 + rr.uniform(-.1, .1), y + .1, zt, r=rr.choice((.05, .065, .08)), h=rr.choice((.12, .16, .2)))
                y += .26
            else:
                w_ = rr.uniform(.2, .34); y = clear_of(y, w_, ups_y)
                if y + w_ > Y1 - .45: break
                carton(sx0, y + w_ / 2, zt, .3, w_, rr.uniform(.12, .3), 'x'); y += w_ + .05
        xx = X0 + .47
        while True:
            if rr.random() < .6:
                xx = clear_of(xx, .17, ups_x)
                if xx + .17 > bx1 - .04: break
                can(xx + .085, Y1 - .22 + rr.uniform(-.08, .08), zt, r=rr.choice((.06, .08)), h=rr.choice((.13, .18))); xx += .18
            else:
                w_ = rr.uniform(.2, .32); xx = clear_of(xx, w_, ups_x)
                if xx + w_ > bx1 - .04: break
                carton(xx + w_ / 2, Y1 - .22, zt, w_, .3, rr.uniform(.12, .28), 'y'); xx += w_ + .04
    TIN.out('CanTins', mat('Galvanised', 0xA8AEB2, .35), sh)
    for c, m_ in cans.items(): m_.out('CanLabels', mat('Can%06X' % c, c, .6), sh)
    for c, m_ in boxes.items(): m_.out('Cartons', mat('Carton%06X' % c, c, .8), sh)
    TAPE.out('CartonTape', mat('PackTape', 0x9C7440, .35), sh); PRINT.out('CartonLabels', mat('PriceCard', 0xF4EBD8, .7), sh)
    INKB.out('CartonPrint', INK, sh)
    # ---- pegboard behind the counter (the back wall's right half) and on the right wall by the door, hung with tools
    PB = Mesher(); HO = Mesher()
    pegs = (((bx1 + .2 + X1) / 2, Y1 - .012, 1.6, X1 - bx1 - .3, 1.5, 'y'), (X1 - .012, 1.4, 1.55, 1.6, 1.4, 'x'))
    for cx, cy, cz, w_, h_, ax in pegs:
        PB.box((cx, cy, cz), (w_, .02, h_) if ax == 'y' else (.02, w_, h_))
        for i in range(int(w_ / .1)):
            for j in range(int(h_ / .1)):
                u = -w_ / 2 + .05 + i * .1; v = cz - h_ / 2 + .05 + j * .1
                HO.box((cx + u, cy - .011, v) if ax == 'y' else (cx - .011, cy + u, v), (.012, .003, .012) if ax == 'y' else (.003, .012, .012))
    PB.out('Pegboard', PEG, sh); HO.out('PegHoles', mat('PegHole', 0x3A2A1C, .9), sh)
    HM, ST, YL = Mesher(), Mesher(), Mesher()
    def tool_wall(cx, cy, cz, w_, ax):   # hammers, wrenches in a fan, saws, screwdrivers, a level, pliers
        def B(M, u, v, size, rot=0.0):
            if ax == 'y': M.box((cx + u, cy - .04, v), (size[0], .02, size[1]), rot=(0, rot, 0))
            else: M.box((cx - .04, cy + u, v), (.02, size[0], size[1]), rot=(rot, 0, 0))
        u = -w_ / 2 + .15
        for k in range(4):   # hammers: handle and head
            B(HM, u + k * .14, cz + .35, (.03, .3)); B(ST, u + k * .14, cz + .52, (.12, .04))
        u += .65
        for k in range(7): B(ST, u + k * .05, cz + .32 + k * .015, (.022, .2 + k * .03))   # wrenches, smallest first
        u += .45
        if u < w_ / 2 - .3:
            B(ST, u + .15, cz + .32, (.42, .16)); B(HM, u - .1, cz + .32, (.1, .12))   # a handsaw
        u = -w_ / 2 + .15
        for k in range(8): B(HM if k % 2 else RD, u + k * .06, cz - .12, (.025, .2))   # screwdrivers: handle colours alternate
        for k in range(8): B(ST, u + k * .06, cz - .28, (.008, .12))
        B(YL, u + .78, cz - .15, (.6, .06))   # a yellow level
        for k in range(3): B(ST, u + .65 + k * .12, cz - .4, (.04, .18), rot=.12 * (k - 1))   # pliers
    RD = Mesher()
    tool_wall(pegs[0][0], pegs[0][1], pegs[0][2], pegs[0][3], 'y')
    tool_wall(pegs[1][0], pegs[1][1], pegs[1][2], pegs[1][3], 'x')
    HM.out('ToolHandles', HW, sh); ST.out('ToolSteel', STEEL, sh); YL.out('ToolLevel', mat('LevelYellow', 0xE0B23A, .5), sh); RD.out('ToolGrips', RED, sh)
    # ---- the glass display counter, bolts in trays inside, a brass register, a bell, a calendar on the wall
    cx_, cy_ = x + 1.4, 3.3
    put(box('CaseBase', (2.2, .6, .5), (cx_, cy_, .3), WOOD, bevel=.015), sh)
    put(box('CaseKick', (2.22, .62, .08), (cx_, cy_, .09), mat('Timber', 0x5A3A26, .8)), sh)
    CF = Mesher()
    for sx in (-1, 1):
        for sy in (-1, 1): CF.box((cx_ + sx * 1.08, cy_ + sy * .28, .78), (.04, .04, .46))
    CF.box((cx_, cy_ - .28, 1.0), (2.2, .05, .04)); CF.box((cx_, cy_ + .28, 1.0), (2.2, .05, .04))
    for sx in (-1, 1): CF.box((cx_ + sx * 1.08, cy_, 1.0), (.05, .6, .04))
    CF.out('CaseFrame', WOOD, sh)
    GL = mat('ClearGlass', 0xCFE3EA, .05)
    put(box('CaseFront', (2.12, .01, .42), (cx_, cy_ - .285, .78), GL), sh)
    put(box('CaseTop', (2.12, .54, .01), (cx_, cy_, 1.01), GL), sh)
    put(box('CaseShelf', (2.1, .5, .02), (cx_, cy_, .7), mat('CaseFelt', 0x2E4A3E, .9)), sh)
    TR, BO = Mesher(), Mesher()
    for k in range(8):
        tx = cx_ - .9 + k * .26
        TR.box((tx, cy_ - .05, .73), (.22, .3, .03))
        for q in range(9): BO.box((tx + rr.uniform(-.08, .08), cy_ - .05 + rr.uniform(-.11, .11), .745), (.025, .025, .015), rot=(0, 0, rr.uniform(0, 3)))
    TR.out('BoltTrays', mat('Carton%06X' % 0xC9A46A, 0xC9A46A, .8), sh); BO.out('Bolts', STEEL, sh)
    cash_register(sh, cx_ + .55, cy_ + .05, 1.015)
    put(cone('CounterBell', .05, .01, .05, (cx_ - .3, cy_ - .12, 1.04), mat('RegBrass', 0xC9A15A, .3), verts=12), sh)
    put(box('CounterBellBase', (.08, .08, .015), (cx_ - .3, cy_ - .12, 1.017), mat('Timber', 0x5A3A26, .8)), sh)
    put(cone('CandyJar', .06, .06, .16, (cx_ - .75, cy_ + .05, 1.095), GL, verts=12), sh)
    CJ = Mesher()
    for k in range(7): CJ.box((cx_ - .75 + rr.uniform(-.03, .03), cy_ + .05 + rr.uniform(-.03, .03), 1.12), (.012, .012, .16), rot=(rr.uniform(-.2, .2), rr.uniform(-.2, .2), 0))
    CJ.out('CandySticks', mat('Candy', 0xD9534F, .4), sh)
    put(box('Calendar', (.38, .01, .5), (x + .55, Y1 - .025, 1.55), mat('CalPaper', 0xF2EAD6, .8)), sh)
    put(box('CalendarTop', (.38, .012, .17), (x + .55, Y1 - .028, 1.72), mat('CalPic', 0x4C6577, .6)), sh)
    CG = Mesher()
    for k in range(6): CG.box((x + .55, Y1 - .032, 1.35 + k * .045), (.32, .004, .006))
    for k in range(7): CG.box((x + .4 + k * .05, Y1 - .032, 1.46), (.006, .004, .25))
    CG.out('CalendarGrid', INK, sh)
    # ---- the nail table in the middle: slanted bins of nails and screws, price cards
    nx, ny = x - .85, 2.25
    NT = Mesher()
    for sx in (-1, 1):
        for sy in (-1, 1): NT.box((nx + sx * .7, ny + sy * .36, .36), (.06, .06, .62))
    NT.box((nx, ny, .66), (1.5, .82, .04))
    a = math.radians(16)
    for row in (-1, 1):
        for k in range(4):
            bx_, by_ = nx - .54 + k * .36, ny + row * .2
            crate(NT, bx_, by_, .76 + (row > 0) * .05, w=.34, d=.36, h=.14)
    NT.out('NailTable', SH, sh)
    NL = {}
    for row in (-1, 1):
        for k in range(4):
            # the bin's floor: crate() centres the bin on .76 (+.05 for the back row), 14 cm deep, with a 3 cm bottom board
            bx_, by_, bz_ = nx - .54 + k * .36, ny + row * .2, .76 + (row > 0) * .05 - .07 + .03
            c = (0x8A8E92, 0x6E7378, 0xA8A196, 0x5E5A54)[(k + row) % 4]
            for q in range(70):   # a heap lying on the bin's floor, deepest in the middle (Christian: they floated above it)
                u_, v_ = rr.uniform(-.13, .13), rr.uniform(-.13, .13)
                heap = .045 * (1 - max(abs(u_), abs(v_)) / .14)
                NL.setdefault(c, Mesher()).box((bx_ + u_, by_ + v_, bz_ + .004 + rr.uniform(0, heap)), (.06, .007, .007), rot=(0, rr.uniform(-.15, .15), rr.uniform(0, 3.1)))
    for c, m_ in NL.items(): m_.out('Nails', mat('Nail%06X' % c, c, .4), sh)
    CARD = mat('PriceCard', 0xF4EBD8, .7)
    for k, (txt, px) in enumerate((('NAILS 25C LB', -.36), ('SCREWS 35C LB', .36))):
        put(box('PriceCard', (.3, .01, .14), (nx + px, ny - .43, .86), CARD, rot=(-.25, 0, 0)), sh)
        letters('PriceText', txt, 'Bungee-Regular.ttf', 1.0, .004, (nx + px, ny - .44, .86), INK, sh, width=.26, height=.05)
    # ---- section signs fixed flat to the walls above the shelving and the pegboard (Christian: the ones hung on chains
    # in the middle of the room crossed each other and looked odd); the store's name over the back shelves
    SIGNB = mat('SectionBoard', 0xEFE3C8, .7)
    for txt, (sx_, sy_), on_left, w_, h_, m_ in (('PAINT', (X0 + .02, 3.5), True, 1.0, .26, mat('SignRedInk', 0xA8322A, .6)),
                                                  ('PLUMBING', (X0 + .02, 1.6), True, 1.3, .26, mat('SignNavyInk', 0x2E4064, .6)),
                                                  ('HAND TOOLS', ((bx1 + .2 + X1) / 2, Y1 - .02), False, 1.4, .26, INK),
                                                  ('MAPLEWOOD HARDWARE', (x - 1.35, Y1 - .02), False, 2.5, .34, mat('SignRedInk', 0xA8322A, .6))):
        zz = 2.86 if on_left or txt != 'HAND TOOLS' else 2.62
        if on_left:
            put(box('SectionSign', (.03, w_, h_), (sx_ + .015, sy_, zz), SIGNB, bevel=.008), sh)
            letters('SectionText', txt, 'Bungee-Regular.ttf', 1.0, .004, (sx_ + .033, sy_, zz), m_, sh, width=w_ - .16, height=h_ * .58, turn=math.pi / 2)
        else:
            put(box('SectionSign', (w_, .03, h_), (sx_, sy_ - .015, zz), SIGNB, bevel=.008), sh)
            letters('SectionText', txt, 'Bungee-Regular.ttf', 1.0, .004, (sx_, sy_ - .033, zz), m_, sh, width=w_ - .16, height=h_ * .58)    # ---- hanging from a beam over the left aisle: galvanised buckets, a coil of rope, a lantern
    GAL = mat('Galvanised', 0xA8AEB2, .35)
    hx = x - .25
    put(box('HangBeam', (.08, 1.6, .1), (hx, 2.05, H - .12), mat('Timber', 0x5A3A26, .8)), sh)
    for k, yy in enumerate((1.4, 1.75, 2.1)):
        put(box('BucketHook', (.01, .01, .3), (hx, yy, H - .32), IRN), sh)
        put(cone('Bucket', .1, .13, .22, (hx, yy, H - .6), GAL, verts=12), sh)
        put(torus('BucketBail', .12, .006, (hx, yy, H - .5), IRN, rot=(0, math.pi / 2, 0), seg=10, ring=3), sh)
    put(torus('RopeCoil', .16, .035, (hx, 2.5, H - .65), mat('Rope', 0xC9B07A, .9), rot=(0, math.pi / 2, 0), seg=16, ring=6), sh)
    put(box('RopeHook', (.01, .01, .35), (hx, 2.5, H - .33), IRN), sh)
    # ---- by the window: toolboxes on the floor, a sled leaning on the right wall
    for k, (tx, c) in enumerate(((x - 2.0, 0xB0302A), (x - 1.45, 0x3F7F4A))):
        put(box('Toolbox', (.48, .24, .22), (tx, .55, Z0 + .11), mat('Toolbox%06X' % c, c, .45), bevel=.015), sh)
        put(box('ToolboxLid', (.5, .26, .03), (tx, .55, Z0 + .235), mat('Toolbox%06X' % c, c, .45), bevel=.01), sh)
        put(box('ToolboxHandle', (.2, .02, .04), (tx, .55, Z0 + .27), IRN), sh)
    # a wooden ladder leaning on the right wall between the pegboard and the counter (the old leaning sled read as a
    # broken ladder): two rails from the floor to the wall, rungs set between them along the same slope
    lb, lt = Vector((X1 - .58, 2.62, Z0)), Vector((X1 - .05, 2.62, 2.35))   # foot and top of the ladder's centre line
    ln_ = (lt - lb).length; th_ = math.atan2(lt.x - lb.x, lt.z - lb.z); mid_ = (lb + lt) / 2
    LD = Mesher()
    for sy in (-1, 1): LD.box((mid_.x, mid_.y + sy * .19, mid_.z), (.06, .04, ln_), rot=(0, th_, 0))
    for k in range(1, 8):
        p_ = lb + (lt - lb) * (k / 8)
        LD.box((p_.x, p_.y, p_.z), (.035, .34, .035), rot=(0, th_, 0))
    LD.out('ShopLadder', mat('SledWood', 0xA0703E, .8), sh)
    # ---- lamps: schoolhouse globes on short rods, and a runner mat inside the door
    for lx, ly in ((x - 1.2, 1.4), (x + 1.2, 1.4), (x, 3.2)):
        put(box('LampRod', (.015, .015, .25), (lx, ly, H - .17), IRN), sh)
        put(cone('LampFitter', .05, .07, .06, (lx, ly, H - .32), mat('RegBrass', 0xC9A15A, .3), verts=12), sh)
        put(ico('LampGlobe', .13, (lx, ly, H - .45), glow('SchoolGlobe', 0xFFE2B0, 1.6, .4), scale=(1, 1, 1.1), sub=2), sh)
    put(box('DoorRunner', (1.0, 1.5, .012), (x, .95, Z0 + .006), mat('RunnerRed', 0x7A2A26, .95), bevel=.01), sh)
REC_PAL = (0xD9534F, 0xE0A23A, 0x2E4E6E, 0x4FA3A5, 0x1C1A1C, 0xF4E8D4, 0x6B4C6F, 0x7FA35A, 0xC0392B, 0x3F8C86, 0xE07A2E, 0x8A6A9A)
def open_box(K, R_, rr, cx, cy, w=.5, d=.36, h=.32, n=16, pal=REC_PAL):
    """An open cardboard box of records on the floor: thin walls and bottom, the four flaps folded up and out, sleeves
    standing in it (K: the cardboard mesher; R_: a dict of colour -> mesher for the sleeves)."""
    t_ = .008
    for sy in (-1, 1): K.box((cx, cy + sy * (d / 2 - t_ / 2), h / 2), (w, t_, h))
    for sx in (-1, 1): K.box((cx + sx * (w / 2 - t_ / 2), cy, h / 2), (t_, d, h))
    K.box((cx, cy, t_ / 2), (w, d, t_))
    a, hf = math.radians(28), h * .48
    for sx in (-1, 1): K.box((cx + sx * (w / 2 + math.sin(a) * hf / 2), cy, h + math.cos(a) * hf / 2), (t_, d, hf), rot=(0, sx * a, 0))
    for sy in (-1, 1): K.box((cx, cy + sy * (d / 2 + math.sin(a) * hf / 2), h + math.cos(a) * hf / 2), (w, t_, hf), rot=(-sy * a, 0, 0))
    for k in range(n):
        c = rr.choice(pal); R_.setdefault(c, Mesher()).box((cx - w / 2 + .03 + k * (w - .06) / n, cy, h * .55), (.012, d - .04, .31), rot=(0, .12 * math.sin(k * 1.7), 0))
def records_inside(sh, x, SW, SD, H, T, WOOD, TRIM, AWN):
    """Inside the record shop (Christian's references: a crowded city record store): checker vinyl tiles, cream walls,
    white cubbies packed with LP spines behind the counter, album covers propped face-out on ledges up both side walls,
    waist-high white browsing bins (one along the left wall, two double-sided islands) with genre headers, a glass
    cashier counter with the register and a turntable under a hanging yellow CASHIER sign, open boxes of records on the
    floor, posters, 45s and picture discs along the top of the back wall, and fluorescent tubes in the ceiling."""
    X0, X1, Y0, Y1, Z0 = x - SW / 2 + T, x + SW / 2 - T, T, SD - T, .05
    rr = _r.Random(141)
    WHITE, EDGE = mat('BinWhite', 0xEDE8DC, .6), mat('BinEdge', 0xC9C3B4, .7)
    SLV, ART = {}, {}   # colour -> mesher: record sleeves and the art printed on them
    def M_(d_, c): return d_.setdefault(c, Mesher())
    def cover(cx, cy, cz, s, face, tilt=.12):
        """An album cover facing `face` ('x+', 'x-' or 'y-'), leaning back by `tilt`, with a printed shape on it."""
        bg = rr.choice(REC_PAL); fg = rr.choice([p_ for p_ in REC_PAL if p_ != bg]); k = rr.randrange(4)
        if face == 'x+': n_, rot, sz_, u_ = (1, 0), (0, -tilt, 0), lambda a, b: (.006, a, b), lambda o: (0, o)
        elif face == 'x-': n_, rot, sz_, u_ = (-1, 0), (0, tilt, 0), lambda a, b: (.006, a, b), lambda o: (0, o)
        else: n_, rot, sz_, u_ = (0, -1), (-tilt, 0, 0), lambda a, b: (a, .006, b), lambda o: (o, 0)
        M_(SLV, bg).box((cx, cy, cz), sz_(s, s), rot=rot)
        ax, ay = cx + n_[0] * .005, cy + n_[1] * .005
        for (ou, oz, aw, ah) in (((0, 0, s * .5, s * .5),), ((0, -s * .1, s * .9, s * .16),), ((-s * .2, s * .15, s * .3, s * .3), (s * .2, -s * .15, s * .3, s * .3)), ((0, 0, s * .18, s * .9),))[k]:
            o_ = u_(ou); M_(ART, fg).box((ax + o_[0], ay + o_[1], cz + oz), sz_(aw, ah), rot=rot)
    # ---- the floor: checker vinyl tiles over the boards
    TA, TB = Mesher(), Mesher(); ts = .3
    for i in range(int((X1 - X0) / ts) + 1):
        for j in range(int((Y1 - Y0) / ts) + 1):
            x0_, y0_ = X0 + i * ts, Y0 + j * ts; x1_, y1_ = min(x0_ + ts, X1), min(y0_ + ts, Y1)
            if x1_ - x0_ > .01 and y1_ - y0_ > .01: ((TA, TB)[(i + j) % 2]).box(((x0_ + x1_) / 2, (y0_ + y1_) / 2, Z0 + .003), (x1_ - x0_ - .004, y1_ - y0_ - .004, .006))
    TA.out('RecTileA', mat('RecTileA', 0xE8E2D2, .5), sh); TB.out('RecTileB', mat('RecTileB', 0xA8A69E, .5), sh)
    # ---- cream walls inside (the siding's purple stays outside)
    WL = Mesher(); d_ = .012; WX0, WX1, WZ0, WZ1, DW, DH = 1.2, 2.6, .8, 2.2, 1.2, 2.3
    WL.box((X0 + d_ / 2, (Y0 + Y1) / 2, H / 2), (d_, Y1 - Y0, H)); WL.box((X1 - d_ / 2, (Y0 + Y1) / 2, H / 2), (d_, Y1 - Y0, H))
    WL.box((x, Y1 - d_ / 2, H / 2), (X1 - X0, d_, H))
    for s in (-1, 1):
        for a, b, z0, z1 in ((WX1, SW / 2 - T, 0, H), (DW / 2, WX0, 0, H), (WX0, WX1, 0, WZ0), (WX0, WX1, WZ1, H)):
            lo, hi = sorted((s * a, s * b)); WL.box((x + (lo + hi) / 2, Y0 + d_ / 2, (z0 + z1) / 2), (hi - lo, d_, z1 - z0))
    WL.box((x, Y0 + d_ / 2, (DH + H) / 2), (DW, d_, H - DH))
    WL.out('RecWalls', mat('RecWall', 0xE9E2D0, .85), sh)
    # ---- the back wall behind the counter: white cubbies to 2.6 m, packed with LP spines
    CB = Mesher(); cx0, cx1, cyb, dep = X0 + .7, X1 - .02, Y1 - .19, .36
    for z_ in np.arange(0, 2.61, .38): CB.box(((cx0 + cx1) / 2, cyb, z_ + .015), (cx1 - cx0, dep, .03))
    nc = int((cx1 - cx0) / .4)
    for k in range(nc + 1): CB.box((cx0 + k * (cx1 - cx0) / nc, cyb, 1.3), (.03, dep, 2.62))
    CB.box(((cx0 + cx1) / 2, Y1 - .01, 1.3), (cx1 - cx0, .02, 2.62))
    CB.out('RecCubbies', WHITE, sh)
    for row in range(6):
        z_ = row * .38 + .03
        for k in range(nc):
            a_, b_ = cx0 + k * (cx1 - cx0) / nc + .02, cx0 + (k + 1) * (cx1 - cx0) / nc - .02
            xx = a_ + .005; full = rr.uniform(.6, 1.0)
            while xx < a_ + (b_ - a_) * full:
                th_ = rr.uniform(.012, .022); M_(SLV, rr.choice(REC_PAL)).box((xx + th_ / 2, cyb + .01, z_ + .17), (th_, .31, .32)); xx += th_ + .002
            if full < .8:   # the last one leans over into the gap
                M_(SLV, rr.choice(REC_PAL)).box((xx + .05, cyb + .01, z_ + .16), (.014, .31, .32), rot=(0, .35, 0))
    # 45s and picture discs along the top of the back wall, over the cubbies
    for k in range(11):
        dx = cx0 + .25 + k * (cx1 - cx0 - .5) / 10; big = k % 2 == 0
        put(cone('WallDisc', .15 if big else .09, .15 if big else .09, .008, (dx, Y1 - .02, 2.9), mat('Vinyl', 0x1C1A1C, .25) if not big or k % 4 == 0 else mat('Cover%06X' % REC_PAL[k % 12], REC_PAL[k % 12], .5), verts=18, rot=(math.pi / 2, 0, 0)), sh)
        put(cone('WallDiscLabel', .045 if big else .035, .045 if big else .035, .012, (dx, Y1 - .022, 2.9), mat('Cover%06X' % REC_PAL[(k * 5) % 12], REC_PAL[(k * 5) % 12], .5), verts=12, rot=(math.pi / 2, 0, 0)), sh)
    # ---- ledges up both side walls, covers propped face-out on them
    LG = Mesher()
    for wx_, face, y0_, y1_ in ((X0, 'x+', .5, 4.35), (X1, 'x-', .45, 2.75)):
        sg = 1 if face == 'x+' else -1
        for z_ in (1.25, 1.7, 2.15, 2.6):   # the lowest clears the bin's sleeves
            LG.box((wx_ + sg * .04, (y0_ + y1_) / 2, z_), (.08, y1_ - y0_, .02)); LG.box((wx_ + sg * .078, (y0_ + y1_) / 2, z_ + .025), (.008, y1_ - y0_, .04))
            yy = y0_ + .2
            while yy < y1_ - .17:
                if rr.random() < .9: cover(wx_ + sg * .05, yy, z_ + .175, .31, face)
                yy += .34
    LG.out('CoverLedges', WHITE, sh)
    # posters above the front windows and door, a few overlapping, slightly askew
    PO = {}
    for k in range(9):
        px_ = X0 + .35 + k * (X1 - X0 - .7) / 8; pw, ph = rr.uniform(.4, .55), rr.uniform(.5, .7); bg = rr.choice(REC_PAL)
        M_(PO, bg).box((px_, Y0 + .02 + (k % 2) * .004, 2.75 + rr.uniform(-.05, .05)), (pw, .004, min(ph, .8)), rot=(0, rr.uniform(-.05, .05), 0))
        fg = rr.choice(REC_PAL); M_(ART, fg).box((px_, Y0 + .026 + (k % 2) * .004, 2.82), (pw * .7, .004, ph * .35), rot=(0, rr.uniform(-.05, .05), 0))
    for c, m_ in PO.items(): m_.out('Posters', mat('Cover%06X' % c, c, .7), sh)
    # ---- browsing bins: a white cabinet, a slanted well of sleeves standing in sections, divider cards
    BN = Mesher()
    def bin_run(cx, cy, length, along, sides, depth=.5):
        """A bin of `length` along 'y' or 'x', its browsers on `sides` (+1/-1 across it)."""
        w_ = depth * len(sides) + (.04 if len(sides) == 2 else 0)
        if along == 'y': BN.box((cx, cy, .4), (w_, length, .8)); BN.box((cx, cy, .815), (w_ + .04, length + .04, .03))
        else: BN.box((cx, cy, .4), (length, w_, .8)); BN.box((cx, cy, .815), (length + .04, w_ + .04, .03))
        for sd in sides:
            off = sd * (depth / 2 + (.02 if len(sides) == 2 else 0)) if len(sides) == 2 else 0
            k = 0; t_ = -length / 2 + .2
            while t_ < length / 2 - .18:
                for j in range(13):   # a section of sleeves, stacked toward the browser, leaning back
                    q = off - sd * (depth / 2 - .05) + sd * j * (depth - .1) / 13
                    c = rr.choice(REC_PAL); lean = -sd * (.28 + .05 * math.sin(j + k))
                    if along == 'y': M_(SLV, c).box((cx + q, cy + t_, .97), (.01, .31, .31), rot=(0, lean, 0))
                    else: M_(SLV, c).box((cx + t_, cy + q, .97), (.31, .01, .31), rot=(-lean, 0, 0))
                if along == 'y': BN.box((cx + off, cy + t_ + .18, .9), (depth - .04, .01, .2))
                else: BN.box((cx + t_ + .18, cy + off, .9), (.01, depth - .04, .2))
                t_ += .36; k += 1
    bin_run(X0 + .3, 2.4, 3.6, 'y', (1,))                           # along the left wall, under the ledges
    bin_run(x - .75, 2.15, 2.4, 'y', (-1, 1), depth=.45)          # the long island down the middle
    bin_run(x + 1.6, 1.25, 1.5, 'x', (-1, 1), depth=.38)          # the short island by the right window
    BN.out('RecordBins', WHITE, sh)
    GEN = mat('SignNavyInk', 0x2E4064, .6); HB = mat('GenreCard', 0xE0B23A, .6)
    for txt, at_, turn in (('POP / ROCK', (x - .75, 2.15 - 1.23, 1.0), 0.0), ('JAZZ', (x - .75, 2.15 + 1.23, 1.0), math.pi),
                           ('SOUL', (x + 1.6 - .78, 1.25, 1.0), -math.pi / 2), ('FOLK', (X0 + .3, .58, 1.0), 0.0)):
        if turn == 0.0: put(box('GenreHeader', (.6, .02, .18), (at_[0], at_[1], at_[2]), HB), sh)
        elif abs(turn) == math.pi: put(box('GenreHeader', (.6, .02, .18), (at_[0], at_[1], at_[2]), HB), sh)
        else: put(box('GenreHeader', (.02, .6, .18), (at_[0], at_[1], at_[2]), HB), sh)
        off_ = {0.0: (0, -.012), math.pi: (0, .012), -math.pi / 2: (-.012, 0)}[turn]
        letters('GenreText', txt, 'Bungee-Regular.ttf', 1.0, .004, (at_[0] + off_[0], at_[1] + off_[1], at_[2]), GEN, sh, width=.52, height=.1, turn=turn)
    # ---- the cashier counter: a glass case of 45s on a white base, the register, a turntable, a stack of new arrivals
    cx_, cy_ = x + 1.4, 3.3
    put(box('RecCaseBase', (2.2, .6, .5), (cx_, cy_, .3), WHITE, bevel=.01), sh)
    CF = Mesher()
    for sx in (-1, 1):
        for sy in (-1, 1): CF.box((cx_ + sx * 1.08, cy_ + sy * .28, .78), (.04, .04, .46))
    for sy in (-1, 1): CF.box((cx_, cy_ + sy * .28, 1.0), (2.2, .05, .04))
    for sx in (-1, 1): CF.box((cx_ + sx * 1.08, cy_, 1.0), (.05, .6, .04))
    CF.out('RecCaseFrame', EDGE, sh)
    GL = mat('ClearGlass', 0xCFE3EA, .05)
    put(box('RecCaseFront', (2.12, .01, .42), (cx_, cy_ - .285, .78), GL), sh)
    put(box('RecCaseTop', (2.12, .54, .01), (cx_, cy_, 1.01), GL), sh)
    put(box('RecCaseShelf', (2.1, .5, .02), (cx_, cy_, .7), mat('CaseFelt', 0x2E4A3E, .9)), sh)
    for k in range(9):   # 45s in their paper sleeves, propped in the case
        c = REC_PAL[(k * 7) % 12]; M_(SLV, c).box((cx_ - .9 + k * .22, cy_ - .05, .8), (.18, .01, .18), rot=(-.3, 0, 0))
    cash_register(sh, cx_ + .55, cy_ + .05, 1.015)
    TT = Mesher(); tx_, ty_ = cx_ - .45, cy_ + .02
    TT.box((tx_, ty_, 1.05), (.46, .36, .07))
    TT.out('TurntablePlinth', mat('TurntableWood', 0x5A3A26, .6), sh)
    put(cone('TurntablePlatter', .15, .15, .02, (tx_ - .05, ty_, 1.095), mat('LanternIron', 0x2A2826, .5), verts=24), sh)
    put(cone('TurntableRecord', .148, .148, .006, (tx_ - .05, ty_, 1.108), mat('Vinyl', 0x1C1A1C, .25), verts=24), sh)
    put(cone('TurntableLabel', .045, .045, .008, (tx_ - .05, ty_, 1.11), mat('Cover%06X' % 0xE0A23A, 0xE0A23A, .5), verts=12), sh)
    put(box('TonearmPost', (.03, .03, .06), (tx_ + .17, ty_ + .12, 1.115), mat('ToolSteel', 0x9AA0A6, .35)), sh)
    put(box('Tonearm', (.24, .012, .012), (tx_ + .07, ty_ + .08, 1.14), mat('ToolSteel', 0x9AA0A6, .35), rot=(0, 0, .5)), sh)
    for k in range(6): M_(SLV, rr.choice(REC_PAL)).box((cx_ - .05, cy_ + .05, 1.02 + .006 + k * .012), (.31, .31, .01), rot=(0, 0, rr.uniform(-.12, .12)))
    # the CASHIER sign: yellow board on two short wires from the ceiling, lettered on both faces
    sgy, sgz = cy_ - .1, 2.55
    put(box('CashierSign', (.9, .02, .3), (cx_, sgy, sgz), mat('CashierYellow', 0xF2C230, .55), bevel=.005), sh)
    for face in (-1, 1): letters('CashierText', 'CASHIER', 'Bungee-Regular.ttf', 1.0, .004, (cx_, sgy + face * .012, sgz), INK, sh, width=.76, height=.16, turn=0.0 if face < 0 else math.pi)
    W2 = Mesher()
    for sx in (-1, 1): W2.box((cx_ + sx * .38, sgy, (sgz + .15 + H) / 2), (.008, .008, H - sgz - .15))
    W2.out('CashierWires', IRONK, sh)
    # ---- open boxes of records on the floor, and fluorescent tubes overhead
    KB = Mesher()
    open_box(KB, SLV, rr, X1 - .4, .55, w=.5, d=.36)
    open_box(KB, SLV, rr, x - .05, 3.75, w=.44, d=.36, n=13)
    KB.out('RecordBoxes', mat('Carton%06X' % 0xC9A46A, 0xC9A46A, .8), sh)
    for lx in (x - .75, x + 1.4):
        put(box('TubeHousing', (.26, 2.4, .06), (lx, 2.4, H - .055), WHITE), sh)
        for sx in (-1, 1): put(box('Tube', (.05, 2.3, .04), (lx + sx * .06, 2.4, H - .1), glow('FluoroTube', 0xF4F2E8, 2.4, .3)), sh)
    for c, m_ in SLV.items(): m_.out('Sleeves', mat('Cover%06X' % c, c, .7), sh)
    for c, m_ in ART.items(): m_.out('CoverArt', mat('Cover%06X' % c, c, .7), sh)
def build_shop(name, x, p, siding, awning, emblem, sign_w=2.0, ex=0.0, style=None, sz=.45):
    """A small shop (see Town_shop above): `p` prefixes its own siding and awning materials, `emblem` draws the sign's
    carving at the sign's x + ex; with ex the shop's name (SignText) sits beside it."""
    sh = item(name, x)
    TRIM, FLOOR, ROOF, WOOD, WGLASS = (SHOP_COMMON[k] for k in ('TRIM', 'FLOOR', 'ROOF', 'WOOD', 'WGLASS'))
    SIDING, AWN = mat(p + 'Siding', siding, .8), mat(p + 'Awning', awning, .8)
    if style in ('hardware', 'records'): WGLASS = mat('ClearGlass', 0xCFE3EA, .05)   # real windows: shop.gd makes ClearGlass see-through
    SW, SD, H, T = 6.0, 5.0, 3.2, .2   # width, depth, wall height, wall thickness
    DW, DH = 1.2, 2.3                  # door
    WX0, WX1, WZ0, WZ1 = 1.2, 2.6, .8, 2.2   # each front window spans |x| WX0..WX1, z WZ0..WZ1
    def wall(name, x0, x1, z0, z1, y, d=T, m=SIDING): return put(box(name, (x1 - x0, d, z1 - z0), (x + (x0 + x1) / 2, y, (z0 + z1) / 2), m), sh)
    # front wall, built round the door and the two windows
    for s in (-1, 1):
        a, b = sorted((s * WX1, s * SW / 2)); wall('Front', a, b, 0, H, T / 2)
        a, b = sorted((s * WX0, s * WX1)); wall('Front', a, b, 0, WZ0, T / 2); wall('Front', a, b, WZ1, H, T / 2)
        a, b = sorted((s * DW / 2, s * WX0)); wall('Front', a, b, 0, H, T / 2)
        a, b = sorted((s * WX0, s * WX1))
        put(box('ShopGlass', (b - a, .03, WZ1 - WZ0), (x + (a + b) / 2, T / 2, (WZ0 + WZ1) / 2), WGLASS), sh)
        put(box('Sill', (b - a + .16, .18, .06), (x + (a + b) / 2, -.04, WZ0 - .03), TRIM), sh)
        if style in ('hardware', 'records'):   # one muntin cross through the wall's depth, so inside and out show the same single bars
            put(box('Mullion', (.05, T + .06, WZ1 - WZ0), (x + (a + b) / 2, T / 2, (WZ0 + WZ1) / 2), TRIM), sh)
            put(box('Mullion', (b - a, T + .06, .05), (x + (a + b) / 2, T / 2, (WZ0 + WZ1) / 2), TRIM), sh)
        else: put(box('Mullion', (.05, .06, WZ1 - WZ0), (x + (a + b) / 2, .03, (WZ0 + WZ1) / 2), TRIM), sh)
        for zz in (WZ0, WZ1): put(box('Frame', (b - a + .08, .06, .06), (x + (a + b) / 2, .02, zz), TRIM), sh)
        for xx in (a, b): put(box('Frame', (.06, .06, WZ1 - WZ0), (x + xx, .02, (WZ0 + WZ1) / 2), TRIM), sh)
        if style in ('hardware', 'records'):   # the window from inside: a cream casing and a stool to set things on
            F_ = Mesher(); yi = T + .015
            for zz in (WZ0, WZ1): F_.box((x + (a + b) / 2, yi, zz), (b - a + .16, .03, .08))
            for xx in (a, b): F_.box((x + xx, yi, (WZ0 + WZ1) / 2), (.08, .03, WZ1 - WZ0 + .16))
            F_.box((x + (a + b) / 2, T + .06, WZ0 - .05), (b - a + .24, .14, .04))
            F_.out('WindowCasingIn', TRIM, sh)
        # a striped awning over each window (the grocery has one across the whole front)
        for k in range(0 if style in ('grocery', 'hardware') else 4):
            put(box('Awning', ((b - a) / 4 + .01, .8, .03), (x + a + (k + .5) * (b - a) / 4, -.36, 2.42), AWN if k % 2 == 0 else TRIM, rot=(math.radians(35), 0, 0)), sh)
        put(box('Corner', (.14, .14, H), (x + s * (SW / 2 - .02), 0, H / 2), TRIM), sh)
        put(box('Corner', (.14, .14, H), (x + s * (SW / 2 - .02), SD, H / 2), TRIM), sh)
    wall('Front', -DW / 2, DW / 2, DH, H, T / 2)
    for xx in (-DW / 2, DW / 2): put(box('DoorFrame', (.08, .08, DH), (x + xx, 0, DH / 2), TRIM), sh)
    put(box('DoorFrame', (DW + .16, .08, .08), (x, 0, DH + .04), TRIM), sh)
    # side and back walls
    for s in (-1, 1): put(box('Side', (T, SD, H), (x + s * (SW / 2 - T / 2), SD / 2, H / 2), SIDING), sh)
    wall('Back', -SW / 2, SW / 2, 0, H, SD - T / 2)
    put(box('ShopFloor', (SW - T * 2, SD - T * 2, .05), (x, SD / 2, .025), FLOOR), sh)
    put(box('Ceiling', (SW - T * 2, SD - T * 2, .05), (x, SD / 2, H - .025), mat('ShopCeiling', 0xD9C9A8, .9)), sh)
    # gabled roof, ridge running front to back, with snow on both slopes
    RISE, OV = 1.3, .35
    half = SW / 2 + OV; slope = math.atan2(RISE, SW / 2); span = half / math.cos(slope)
    zc = H + RISE - math.tan(slope) * half / 2   # roof height above the middle of each slab
    for s in (-1, 1):
        nx, nz = -s * math.sin(slope), math.cos(slope)   # outward normal of this slope
        fo = 0 if style == 'grocery' else OV   # the grocery's false front stands where the front overhang would be
        put(box('Roof', (span, SD + OV + fo, .14), (x + s * half / 2 + nx * .07, (SD + OV - fo) / 2, zc + nz * .07), ROOF, rot=(0, s * slope, 0)), sh)
        put(box('RoofSnow', (span - .1, SD + OV + fo - .1, .1), (x + s * half / 2 + nx * .18, (SD + OV - fo) / 2, zc + nz * .18), SNOW, rot=(0, s * slope, 0)), sh)
    for yy, n in ((0, 'GableF'), (SD, 'GableB'))[1 if style == 'grocery' else 0:]:   # the grocery's false front hides its front gable
        put(poly(n, [(x - SW / 2, yy - T / 2, H), (x + SW / 2, yy - T / 2, H), (x, yy - T / 2, H + RISE), (x - SW / 2, yy + T / 2, H), (x + SW / 2, yy + T / 2, H), (x, yy + T / 2, H + RISE)],
                 [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], SIDING), sh)
    put(box('Fascia', (SW + .1, .08, .12), (x, -.05, H), TRIM), sh)
    # the sign: a carved board with a little lantern-and-parcel emblem
    put(box('Sign', (sign_w, .08, .6), (x, -.12, H + sz), WOOD, bevel=.02), sh)
    put(box('SignEdge', (sign_w + .1, .05, .68), (x, -.09, H + sz), TRIM, bevel=.01), sh)
    emblem(x + ex, -.17, H + sz, sh, AWN)
    empty('SignText', (x + (ex + sign_w / 2) / 2 if ex else x, -.17, H + sz), sh)   # where the game writes the shop's name
    # the door: a hinged panel with a window, hinge on the left (x = -DW/2)
    dp = empty('ShopDoor', (x - DW / 2, T / 2, 0), sh)
    put(box('DoorPanel', (DW - .04, .06, DH - .12), (x, T / 2, DH / 2 + .05), WOOD, bevel=.01), dp)   # clears the threshold (shop_details)
    put(box('DoorGlass', (.6, .07, .6), (x, T / 2, 1.6), WGLASS), dp)
    put(box('DoorKnob', (.06, .12, .06), (x + DW / 2 - .15, T / 2, 1.05), mat('Brass', 0xC9A15A, .3)), dp)
    # inside: a counter, shelves on the back wall with crates and jars (the hardware store has its own: hardware_inside)
    if style == 'hardware': hardware_inside(sh, x, SW, SD, H, T, WOOD, TRIM, AWN)
    elif style == 'records': records_inside(sh, x, SW, SD, H, T, WOOD, TRIM, AWN)
    else: put(box('Counter', (2.2, .6, 1.0), (x + 1.4, 3.3, .5), WOOD, bevel=.02), sh)
    if style not in ('hardware', 'records'): put(box('CounterTop', (2.3, .7, .05), (x + 1.4, 3.3, 1.02), TRIM), sh)
    for k, zz in enumerate((.6, 1.3, 2.0) if style not in ('hardware', 'records') else ()):
        put(box('Shelf', (4.6, .4, .04), (x, SD - T - .2, zz), WOOD), sh)
        for j in range(6):
            if (j + k) % 3 == 0:
                put(box('Crate', (.36, .3, .26), (x - 2 + j * .8, SD - T - .2, zz + .15), mat('Crate', 0xA77A4E, .8), bevel=.01), sh)
            else:
                put(cone('Jar', .08, .08, .22, (x - 2.1 + j * .8, SD - T - .22, zz + .13), mat('Jar', 0xC8D6CF, .2), verts=8), sh)
                put(cone('Jar', .08, .08, .22, (x - 1.9 + j * .8, SD - T - .2, zz + .13), mat('JarAmber', 0xC98A3A, .25), verts=8), sh)
    empty('ShopLight', (x, SD / 2, H - .3), sh)
    empty('Shopkeeper', (x + 1.4, 4.1, 0), sh)
    # drifts banked against the outside walls, stretched along them and kept outside (a round drift poked into the room)
    put(blob('ShopDrift', [{'co': (x + a, b, 0), 'r': r, 'size': sz} for (a, b, r, sz) in (
        (-SW / 2 - .3, 1.2, .3, (1.2, 2.4, .5)), (-SW / 2 - .3, 3.4, .25, (1.2, 2.4, .5)), (SW / 2 + .3, 2.2, .3, (1.2, 2.4, .5)),
        (-2.6, SD + .3, .25, (2.4, 1.2, .5)), (1.4, SD + .3, .3, (2.4, 1.2, .5)))], SNOW, res=.03, ratio=.45), sh)

    if style: shop_details(sh, x, p, SW, SD, H, T, DW, DH, WX0, WX1, WZ0, WZ1, RISE, slope, siding, AWN, WOOD, TRIM, emblem, sign_w, style)
    return sh
build_shop('Town_shop', 70, 'Shop', 0x4F6B5A, 0xB0413A, parcel)

# ---------------------------------------------------------------- Maplewood Falls: the shops round the square
# Three shops on the square's north side, each the general store's build in its own colours, with a carved emblem on the
# sign and the shop's name written beside it by the game (SignText). Their interiors are the same shelves and counter.
INK = mat('SignInk', 0x2A2220, .6)
def apple(x, y, z, sh, AWN):
    put(ico('EmblemApple', .15, (x, y, z - .02), mat('AppleRed', 0xB8322E, .5), scale=(1, .35, .92), sub=2), sh)
    put(box('EmblemStem', (.025, .03, .09), (x + .01, y - .01, z + .14), INK), sh)
    put(box('EmblemLeaf', (.11, .03, .05), (x + .07, y - .01, z + .15), mat('LeafGreen', 0x4E7A4F, .6), rot=(0, math.radians(-25), 0)), sh)
def hammer(x, y, z, sh, AWN):
    a = math.radians(-35)
    put(box('EmblemHandle', (.045, .03, .42), (x, y, z), mat('HandleWood', 0xC89B62, .7), rot=(0, a, 0)), sh)
    put(box('EmblemHead', (.28, .04, .08), (x + .17 * math.sin(a), y - .01, z + .17 * math.cos(a)), mat('HeadIron', 0x6E7378, .4), bevel=.01, rot=(0, a, 0)), sh)
def record(x, y, z, sh, AWN):
    put(cone('EmblemDisc', .21, .21, .03, (x, y, z), mat('Vinyl', 0x1C1A1C, .25), verts=20, rot=(math.pi / 2, 0, 0)), sh)
    put(cone('EmblemGroove', .16, .16, .034, (x, y, z), mat('VinylGroove', 0x2C292C, .35), verts=20, rot=(math.pi / 2, 0, 0)), sh)
    put(cone('EmblemLabel', .07, .07, .04, (x, y, z), AWN, verts=14, rot=(math.pi / 2, 0, 0)), sh)
def shop_details(sh, x, p, SW, SD, H, T, DW, DH, WX0, WX1, WZ0, WZ1, RISE, slope, siding, AWN, WOOD, TRIM, emblem, sign_w, style):
    """What makes each Maplewood shop its own (Christian: more detail and personality, each recognizable): every one gets
    lap siding, a stone foundation, a stone chimney, snow rolled over the eaves and ridge, a stone door step and corner
    downpipes. Then by `style`:
      grocery   a tall false front over the gable with a cornice and wreath, one green awning the width of the shop,
                produce stands of apples, oranges and cabbages under it, a bushel basket, a side lantern
      hardware  barge boards and eave brackets, a gable wreath, a door lantern, window boxes, a hanging hammer sign, an
                open lumber lean-to on its west side, snow shovels on a wall rack, a barrel of handles, a bench, a chalk board
      records   the same gable trim, a big vinyl record hung at the corner with a glowing label, a neon edge round the
                sign, album covers in the windows, a dollar bin of records, a chalk board"""
    if style is None: return
    LAP = mat(p + 'Lap', darker(siding, .78), .85)
    half = SW / 2
    holes = [(x + a, x + b, za, zb) for a, b, za, zb in ((-WX1 - .08, -WX0 + .08, WZ0 - .1, WZ1 + .08), (WX0 - .08, WX1 + .08, WZ0 - .1, WZ1 + .08), (-DW / 2 - .1, DW / 2 + .1, 0, DH + .12))]
    M = Mesher()
    lap(M, x - half, x + half, -.012, .3, H + (1.7 if style == 'grocery' else 0), holes)
    for sx in (-1, 1): lap(M, 0, SD, x + sx * (half + .012), .3, H, axis='y')
    lap(M, x - half, x + half, SD + .012, .3, H)
    if style != 'grocery':   # the front gable's boards narrow toward the ridge
        G = Mesher()
        lap(G, 0, 0, -.11, H, H + RISE - .15, width=lambda z: half * (1 - (z - H) / RISE) - .05)
        n0 = len(M.v)
        M.f += [tuple(i + n0 for i in f) for f in G.f]; M.v += [(vx + x, vy, vz) for vx, vy, vz in G.v]
    M.out('LapSiding', LAP, sh)
    # stone foundation (not across the door) and a stone step
    S = Mesher()
    for a, b in ((-half - .02, -DW / 2 - .08), (DW / 2 + .08, half + .02)): stones(S, x + a, x + b, -.03, 0, .3, seed=int(x) + int(a * 10))
    for sx in (-1, 1): stones(S, 0, SD, x + sx * (half + .03), 0, .3, axis='y', seed=int(x) + 7 * sx)
    stones(S, x - half, x + half, SD + .03, 0, .3, seed=int(x) + 3)
    S.box((x, -.28, .05), (DW + .5, .5, .1))
    S.box((x, T / 2 - .02, .045), (DW - .02, T + .06, .09))   # the threshold through the doorway, step to floor with no gap
    S.out('Foundation', STONE, sh)
    # timber: barge boards up each rake and brackets under the front eaves (not behind a false front), corner downpipes
    W = Mesher()
    if style != 'grocery':
        rl = math.hypot(half, RISE) + .3
        for sx in (-1, 1): W.box((x + sx * half / 2, -.2, H + RISE / 2 + .05), (rl, .06, .16), rot=(0, sx * slope, 0))
        for sx in (-1, 1): W.box((x + sx * (half - .25), -.14, H - .25), (.08, .08, .5), rot=(0, -sx * .6, 0))
    for sx in (-1, 1): W.box((x + sx * (half + .05), .25, H / 2), (.06, .06, H))
    W.out('Timber', TIMBER, sh)
    # snow rolled over both eaves and along the ridge; the chimney on the east slope
    for sx in (-1, 1):
        put(blob('EaveSnow', [{'co': (x + sx * (half + .32), (.15 if style == 'grocery' else -.3) + k * .45, H - .05 + .03 * math.sin(k * 1.7)), 'r': .11 + .02 * (k % 3), 'size': (1.0, 2.0, .9)} for k in range(12 if style == 'grocery' else 13)], SNOW, res=.035, ratio=.5), sh)
    put(blob('RidgeSnow', [{'co': (x, (.15 if style == 'grocery' else -.3) + k * .5, H + RISE + .2), 'r': .13 + .02 * (k % 2), 'size': (1.6, 2.0, .7)} for k in range(12)], SNOW, res=.035, ratio=.5), sh)
    cxr = 1.5
    chimney(sh, x + cxr, SD * .65, H + RISE - math.tan(slope) * (cxr + .35), H + RISE + .75, seed=int(x))
    if style == 'grocery':
        # the false front: a square parapet over the gable, a cornice with snow, the wreath on it
        put(box('FalseFront', (SW + .1, .22, 1.7), (x, .06, H + .85), mat(p + 'Siding', siding, .8)), sh)
        put(box('Cornice', (SW + .4, .4, .14), (x, .02, H + 1.75), TRIM, bevel=.02), sh)
        put(box('CorniceBase', (SW + .2, .3, .08), (x, .02, H + 1.64), TIMBER), sh)
        for sx in (-1, 1): put(box('Pilaster', (.18, .1, 1.7 + H), (x + sx * (half - .02), -.05, (1.7 + H) / 2), TRIM), sh)
        put(blob('CorniceSnow', [{'co': (x - half + .3 + k * .55, .02, H + 1.84), 'r': .1 + .02 * (k % 3), 'size': (2.0, 1.8, .6)} for k in range(11)], SNOW, res=.03, ratio=.5), sh)
        wreath(sh, x, -.12, H + 1.2, r=.18)
        # one awning the width of the shop: stripes, a valance, an iron rail and snow on top
        A, B_ = Mesher(), Mesher(); n_ = 12; ang = math.radians(28)
        for k in range(n_):
            cx = x - half + (k + .5) * SW / n_
            Q = A if k % 2 == 0 else B_
            Q.box((cx, -.5, 2.55), (SW / n_ + .005, 1.05, .03), rot=(ang, 0, 0))
            Q.box((cx, -.98, 2.22), (SW / n_ + .005, .02, .16))
        A.out('Awning', AWN, sh); B_.out('AwningStripe', TRIM, sh)
        put(box('AwningRail', (SW, .04, .04), (x, -.98, 2.31), IRONK), sh)
        put(box('AwningSnow', (SW - .12, .95, .05), (x, -.5 - .045 * math.sin(ang), 2.55 + .045 * math.cos(ang)), SNOW, rot=(ang, 0, 0)), sh)   # a sheet on the slope
        put(blob('AwningSnowEdge', [{'co': (x - half + .2 + k * .4, -.5 - .47 * math.cos(ang), 2.55 - .47 * math.sin(ang) + .05), 'r': .06 + .015 * (k % 3), 'size': (2.2, 1.2, .9)} for k in range(15)], SNOW, res=.025, ratio=.5), sh)
        lantern(sh, x - half - .02, .6, 2.5, out=-2)
        # produce stands under the awning: slanted crate tables of apples, oranges and cabbages, and a bushel basket
        C, fruit = Mesher(), {'apple': [], 'orange': [], 'cabbage': []}
        rr2 = _r.Random(int(x))
        for sx in (-1, 1):
            cx0 = x + sx * (WX0 + WX1) / 2
            C.box((cx0, -.55, .4), (1.5, .6, .04), rot=(-.25, 0, 0))
            for lx in (-.65, .65):
                for ly in (-.25, .2): C.box((cx0 + lx, -.55 + ly, .2 + (ly > 0) * .06), (.05, .05, .4 + (ly > 0) * .12))
            for j, kind in enumerate(('apple', 'orange' if sx < 0 else 'cabbage')):
                ccx = cx0 + (j - .5) * .72; zb = .5 - (-.55 + .55) * .25
                crate(C, ccx, -.56, zb + .08, w=.66, d=.5, h=.16)
                for q in range(14):
                    fy = rr2.uniform(-.17, .17)
                    fruit[kind].append((ccx + rr2.uniform(-.25, .25), -.56 + fy, zb + .14 - fy * .25 + rr2.uniform(0, .03)))
        C.out('ProduceStand', mat('CrateWood', 0xA77A4E, .8), sh)
        for kind, m, r in (('apple', mat('AppleRed', 0xB8322E, .5), .045), ('orange', mat('Orange', 0xE08A2E, .55), .045), ('cabbage', mat('Cabbage', 0x7FA35A, .7), .07)):
            if fruit[kind]: put(blob(kind.title() + 's', [{'co': q, 'r': r} for q in fruit[kind]], m, res=.012, ratio=.6), sh)
        put(cone('Bushel', .2, .26, .32, (x + 2.75, -1.2, .16), mat('Basket', 0xC79A5C, .8), verts=12), sh)
        put(blob('BushelApples', [{'co': (x + 2.75 + rr2.uniform(-.12, .12), -1.2 + rr2.uniform(-.12, .12), .33), 'r': .05} for _ in range(9)], mat('AppleRed', 0xB8322E, .5), res=.012, ratio=.6), sh)
        return
    wreath(sh, x, -.18, H + .88, r=.17)
    lantern(sh, x, -.02, DH + .42)
    P = Mesher()   # window boxes with snowy shrubs
    for sx in (-1, 1): P.box((x + sx * (WX0 + WX1) / 2, -.33, .5), (WX1 - WX0 + .1, .36, .3))
    P.out('WindowBox', mat('CrateWood', 0xA77A4E, .8), sh)
    for sx in (-1, 1): shrub(sh, x + sx * (WX0 + WX1) / 2, -.33, .68, r=.22, name='WindowShrub')
    if style == 'hardware':
        hardware_porch(sh, x, SW, SD, H, T, DW, half, AWN, TRIM)
        return
    # records: the big record at the corner, a disc on an iron arm with its label glowing teal
    rx, ry, rz = x + half + .75, .55, 2.3
    for nm, rad, ln, m in (('BigRecord', .55, .05, mat('Vinyl', 0x1C1A1C, .25)), ('BigGroove', .46, .056, mat('VinylGroove', 0x2C292C, .35)),
                           ('BigGroove', .34, .058, mat('Vinyl', 0x1C1A1C, .25)), ('BigLabel', .17, .062, glow('RecordLabel', 0x4FC2B8, 1.6)), ('BigHole', .025, .07, IRONK)):
        put(cone(nm, rad, rad, ln, (rx, ry, rz), m, verts=28 if rad > .1 else 12, rot=(math.pi / 2, 0, 0)), sh)   # face the street: the disc sticks out from the wall
    A2 = Mesher(); A2.box((x + half + .35, ry, rz + .62), (.8, .04, .04)); A2.box((rx, ry, rz + .58), (.02, .02, .06)); A2.out('RecordArm', IRONK, sh)
    put(blob('RecordSnow', [{'co': (rx, ry, rz + .56), 'r': .05, 'size': (1.0, 1.4, .6)}], SNOW, res=.015, ratio=.5), sh)
    N_ = Mesher(); zc = H + .33   # a neon edge round the sign
    N_.box((x, -.15, zc - .37), (sign_w + .2, .03, .03))   # under it and up its sides (the top would cross the rakes)
    for sx in (-1, 1): N_.box((x + sx * (sign_w / 2 + .1), -.15, zc - .1), (.03, .03, .57))
    N_.out('NeonEdge', glow('Neon', 0x5FE0D2, 2.2, .3), sh)
    # posters and album covers taped inside the lower panes (Christian's reference: a record shop window papered with
    # posters), the top panes left clear so you still see in; each its own colours with a printed shape
    covers = ((0xE0A23A, 0x2E4E6E), (0xD9534F, 0xF4E8D4), (0x4FA3A5, 0x1C1A1C), (0xF4E8D4, 0x6B4C6F), (0x7FA35A, 0xE0A23A), (0x2E4E6E, 0xD9534F))
    rp_ = _r.Random(8)
    for sx in (-1, 1):
        a_, b_ = sorted((sx * WX0, sx * WX1))
        for k, (u0, w_, h_) in enumerate(((.08, .42, .58), (.52, .36, .36), (.92, .4, .52))):
            bg, fg = covers[(k + (sx > 0) * 3) % 6]
            cx = x + a_ + u0 + w_ / 2; cz = WZ0 + .06 + h_ / 2 + rp_.uniform(0, .05); tl = rp_.uniform(-.04, .04)
            put(box('Cover', (w_, .004, h_), (cx, T / 2 + .027, cz), mat('Cover%06X' % bg, bg, .7), rot=(0, tl, 0)), sh)
            put(box('CoverArt', (w_ * .6, .004, h_ * .3), (cx, T / 2 + .022, cz + h_ * .12), mat('Cover%06X' % fg, fg, .7), rot=(0, tl, 0)), sh)
            put(cone('CoverDisc', w_ * .16, w_ * .16, .004, (cx, T / 2 + .021, cz - h_ * .2), mat('Vinyl', 0x1C1A1C, .25), verts=14, rot=(math.pi / 2, 0, 0)), sh)    # the dollar bin: a crate of records on a trestle, sleeves in many colours
    D = Mesher(); bx, by = x - 2.2, -.8
    for lx in (-.45, .45): D.box((bx + lx, by, .3), (.05, .5, .6))
    D.box((bx, by, .62), (1.05, .55, .04))
    crate(D, bx, by, .78, w=1.0, d=.45, h=.28)
    D.out('DollarBin', mat('CrateWood', 0xA77A4E, .8), sh)
    byc = {}
    for k in range(14):
        bg = covers[k % 6][k % 2]
        byc.setdefault(bg, Mesher()).box((bx - .42 + k * .061, by, .86), (.012, .3, .3), rot=(0, .15 * math.sin(k), 0))
    for bg, m_ in byc.items(): m_.out('Sleeves', mat('Cover%06X' % bg, bg, .7), sh)
    aboard(sh, x + 2.2, -1.5)
    KB, RB = Mesher(), {}   # a box of records on the sidewalk beside the dollar bin
    open_box(KB, RB, _r.Random(9), bx + .9, by - .1, w=.46, d=.34, n=14)
    KB.out('RecordBoxes', mat('Carton%06X' % 0xC9A46A, 0xC9A46A, .8), sh)
    for c, m_ in RB.items(): m_.out('Sleeves', mat('Cover%06X' % c, c, .7), sh)
build_shop('Town_grocery', 120, 'Grocery', 0xD8B76A, 0x4E7A4F, apple, sign_w=3.0, ex=-1.15, style='grocery', sz=.33)

# ---------------------------------------------------------------- the town inn (for sale)
# The bigger inn the keeper can buy one day: two storeys of barn-red siding with cream trim and green shutters, a
# side-gabled roof under snow, a brick chimney and a deep front porch. Closed up for now (no inside): the windows are
# dark and the door is shut. Origin at the middle of its front wall on the ground, front facing Blender -Y (Godot +Z).
x = 160
inn = item('Town_inn', x)
IW, ID, IH, RISE, OV = 12.0, 9.0, 6.0, 2.6, .4
ISID, ITRIM, IROOF, IWOOD = mat('InnSiding', 0x8E3B32, .85), mat('InnTrim', 0xEFE3C8, .7), mat('InnRoof', 0x3A2A24, .85), mat('InnWood', 0x7A5234, .8)
IGLASS, SHUT, BRICK = glow('InnGlass', 0x6E5A3E, 2.0, .1), mat('Shutter', 0x3E5A44, .75), mat('Brick', 0x7A4436, .9)
put(box('InnBody', (IW, ID, IH), (x, ID / 2, IH / 2), ISID), inn)
for sx in (-1, 1):
    for yy in (0, ID): put(box('InnCorner', (.18, .18, IH), (x + sx * (IW / 2 - .03), yy, IH / 2), ITRIM), inn)
for yy in (-.02, ID + .02): put(box('InnBand', (IW + .06, .06, .14), (x, yy, IH / 2), ITRIM), inn)
# a wall face: its origin, the axis along it (u) and the way out of it (d), in the inn's own x and y
FACES = {'f': ((0, 0), (1, 0), (0, -1)), 'b': ((0, ID), (-1, 0), (0, 1)), 'w': ((-IW / 2, 0), (0, 1), (-1, 0)), 'e': ((IW / 2, 0), (0, 1), (1, 0))}
def fpos(face, u, d, z, back=0.0):
    (ox, oy), U, O = FACES[face]; d -= back
    return (x + ox + U[0] * u + O[0] * d, oy + U[1] * u + O[1] * d, z)
def fsize(face, su, sd, sz): return (su, sd, sz) if FACES[face][1][0] else (sd, su, sz)
def fbox(name, size, at, m, face='f', back=0.0, **kw): return put(box(name, fsize(face, *size), fpos(face, *at, back=back), m, **kw), inn)
CURT = Mesher()
def window(wx, wz, w=1.0, h=1.4, face='f', back=0.0, shutters=True, curtains=False):
    fbox('InnGlass', (w, .04, h), (wx, .02, wz), IGLASS, face, back)
    for zz in (wz - h / 2, wz + h / 2): fbox('InnFrame', (w + .14, .08, .08), (wx, .04, zz), ITRIM, face, back)
    for xx in (wx - w / 2, wx + w / 2): fbox('InnFrame', (.08, .08, h), (xx, .04, wz), ITRIM, face, back)
    fbox('InnMullion', (.04, .06, h), (wx, .04, wz), ITRIM, face, back)
    fbox('InnMullion', (w, .06, .04), (wx, .04, wz + h * .12), ITRIM, face, back)
    fbox('InnSill', (w + .3, .16, .06), (wx, .10, wz - h / 2 - .05), ITRIM, face, back)
    if shutters:
        for sx in (-1, 1): fbox('Shutter', (.42, .05, h + .05), (wx + sx * (w / 2 + .3), .05, wz), SHUT, face, back)
    if curtains:
        for sx in (-1, 1): CURT.box(fpos(face, wx + sx * (w * .38), .045, wz + .05, back), fsize(face, w * .2, .015, h * .9))
for wx in (-4.4, -2.3, 2.3, 4.4): window(wx, 1.55)
for wx in (-4.4, -2.2, 0.0, 2.2, 4.4): window(wx, 4.55, h=1.2)
for f_ in ('w', 'e'):   # the sides: shutters and curtains like the front
    for wy in (2.6, 6.4):
        window(wy, 1.55, face=f_, curtains=True); window(wy, 4.55, h=1.2, face=f_, curtains=True)
for wx in (-4.4, -2.3, 2.3, 4.4): window(wx, 1.55, face='b', curtains=True)   # the back: four down, five up, a door in the middle
for wx in (-4.4, -2.2, 0.0, 2.2, 4.4): window(wx, 4.55, h=1.2, face='b', curtains=True)
# double front door with a transom
put(box('InnDoorFrame', (1.9, .1, 2.65), (x, -.03, 1.33), ITRIM), inn)
for sx in (-1, 1):
    put(box('InnDoor', (.78, .08, 2.35), (x + sx * .41, -.07, 1.18), mat('InnDoorGreen', 0x34503D, .7), bevel=.01), inn)
    put(box('InnDoorGlass', (.44, .09, .7), (x + sx * .41, -.07, 1.75), IGLASS), inn)
    put(box('InnKnob', (.06, .1, .06), (x + sx * .12, -.12, 1.1), mat('InnBrass', 0xC9A15A, .3)), inn)
put(box('InnTransom', (1.6, .09, .3), (x, -.05, 2.48), IGLASS), inn)
# side-gabled roof, ridge along X, snow on both slopes
slope = math.atan2(RISE, ID / 2); half = ID / 2 + OV; span = half / math.cos(slope)
zc = IH + RISE - math.tan(slope) * half / 2
for s in (-1, 1):
    ny, nz = s * math.sin(slope), math.cos(slope)
    put(box('InnRoof', (IW + OV * 2, span, .16), (x, ID / 2 + s * half / 2 + ny * .08, zc + nz * .08), IROOF, rot=(-s * slope, 0, 0)), inn)
    put(box('InnRoofSnow', (IW + OV * 2 - .1, span - .1, .12), (x, ID / 2 + s * half / 2 + ny * .2, zc + nz * .2), SNOW, rot=(-s * slope, 0, 0)), inn)
for sx in (-1, 1):
    xx = x + sx * IW / 2
    put(poly('InnGable', [(xx - .1, 0, IH), (xx - .1, ID, IH), (xx - .1, ID / 2, IH + RISE), (xx + .1, 0, IH), (xx + .1, ID, IH), (xx + .1, ID / 2, IH + RISE)],
             [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], ISID), inn)
    put(box('InnRake', (.1, span + .05, .14), (xx + sx * .06, ID / 2 - half / 2 + .2, IH + RISE / 2 - .1), ITRIM, rot=(slope, 0, 0)), inn)
    put(box('InnRake', (.1, span + .05, .14), (xx + sx * .06, ID / 2 + half / 2 - .2, IH + RISE / 2 - .1), ITRIM, rot=(-slope, 0, 0)), inn)
# the porch: a deck the whole way along, posts, a rail and a shed roof with snow
PD = 2.4
put(box('PorchDeck', (IW - .6, PD, .32), (x, -PD / 2, .16), IWOOD), inn)
for k in range(3): put(box('PorchStep', (2.6, .36, .32 - k * .1 - .1), (x, -PD - .18 - k * .34, (.32 - k * .1 - .1) / 2), IWOOD), inn)
for px in (-(IW / 2 - .5), -1.7, 1.7, IW / 2 - .5):
    put(box('PorchPost', (.16, .16, 2.56), (x + px, -PD + .15, .32 + 1.28), ITRIM), inn)   # under the sloping porch roof
for a_, b_ in ((-(IW / 2 - .5), -1.7), (1.7, IW / 2 - .5)):
    put(box('PorchRail', (b_ - a_, .08, .08), (x + (a_ + b_) / 2, -PD + .15, 1.2), ITRIM), inn)
    put(box('PorchRail', (b_ - a_, .06, .06), (x + (a_ + b_) / 2, -PD + .15, .45), ITRIM), inn)
    n_ = int((b_ - a_) / .35)
    for k in range(1, n_): put(box('Baluster', (.04, .04, .72), (x + a_ + k * (b_ - a_) / n_, -PD + .15, .82), ITRIM), inn)
pr = math.radians(14)
put(box('PorchRoof', (IW - .2, PD + .6, .12), (x, -PD / 2 - .1, 3.2 - math.tan(pr) * 0), IROOF, rot=(pr, 0, 0)), inn)
put(box('PorchRoofSnow', (IW - .3, PD + .45, .1), (x, -PD / 2 - .1, 3.31), SNOW, rot=(pr, 0, 0)), inn)
put(box('PorchFascia', (IW - .2, .08, .16), (x, -PD - .37, 2.88), ITRIM), inn)
empty('InnPorchLight', (x, -.6, 2.85), inn)
put(blob('InnDrift', [{'co': (x + a, b, 0), 'r': r, 'size': sz} for (a, b, r, sz) in (
    (-IW / 2 - .35, 2.0, .3, (1.2, 3.0, .55)), (-IW / 2 - .35, 6.5, .28, (1.2, 3.0, .5)), (IW / 2 + .35, 3.2, .3, (1.2, 3.0, .55)),
    (IW / 2 + .35, 7.4, .25, (1.2, 2.6, .5)), (-3.5, ID + .35, .28, (3.0, 1.2, .5)), (2.5, ID + .35, .3, (3.0, 1.2, .55)),
    (-4.2, -PD - .3, .2, (2.6, 1.0, .4)), (4.2, -PD - .3, .2, (2.6, 1.0, .4)))], SNOW, res=.035, ratio=.45), inn)
# the inn's detail (Christian: like the concept sheet): lap siding, a stone foundation, lit windows with curtains, a
# stone chimney, snow rolled over the eaves, a garland of lights along the porch, porch brackets and lanterns, a wreath
# on the door, a hanging sign with a pine, a sled against the side and snowy shrubs
M = Mesher()
lap(M, x - IW / 2, x + IW / 2, -.012, .32, IH)
lap(M, x - IW / 2, x + IW / 2, ID + .012, .32, IH)
for sx in (-1, 1): lap(M, 0, ID, x + sx * (IW / 2 + .012), .32, IH, axis='y')
M.out('InnLap', mat('InnLap', darker(0x8E3B32, .78), .85), inn)
S = Mesher()
for sx in (-1, 1): stones(S, 0, ID, x + sx * (IW / 2 + .03), 0, .32, axis='y', seed=40 + sx)
stones(S, x - IW / 2, x + IW / 2, ID + .03, 0, .32, seed=44)
S.out('InnFoundation', STONE, inn)
C = Mesher()   # curtains tied back inside every front window
for wx, wz, h in [(w, 1.55, 1.4) for w in (-4.4, -2.3, 2.3, 4.4)] + [(w, 4.55, 1.2) for w in (-4.4, -2.2, 0.0, 2.2, 4.4)]:
    for sx in (-1, 1): C.box((x + wx + sx * .38, -.045, wz + .05), (.2, .015, h * .9))
C.out('InnCurtains', mat('InnCurtain', 0xF2E2C4, .9), inn)
for sy in (-1, 1):   # snow rolled over the front and back eaves, a ridge line of snow
    put(blob('InnEaveSnow', [{'co': (x - IW / 2 - .2 + k * .55, ID / 2 + sy * (ID / 2 + OV - .05), IH - OV * math.tan(slope) + .12 + .03 * math.sin(k * 1.3)), 'r': .13 + .02 * (k % 3), 'size': (2.0, 1.0, .9)} for k in range(24)], SNOW, res=.04, ratio=.5), inn)
put(blob('InnRidgeSnow', [{'co': (x - IW / 2 - .2 + k * .6, ID / 2, IH + RISE + .2), 'r': .15, 'size': (2.0, 1.6, .7)} for k in range(22)], SNOW, res=.04, ratio=.5), inn)
chimney(inn, x + 3.6, ID * .68, IH + RISE * .3, IH + RISE + 1.6, w=.8, seed=9)
# the porch: brackets from each post to the fascia, a garland with coloured lights swagged between the posts
B = Mesher(); posts = (-(IW / 2 - .5), -1.7, 1.7, IW / 2 - .5)
for px in posts:
    for sx in (-1, 1):
        if abs(px + sx * .3) < IW / 2 - .3: B.box((x + px + sx * .2, -PD + .15, 2.68), (.36, .08, .08), rot=(0, -sx * .7, 0))
B.out('PorchBrackets', ITRIM, inn)
gar, bulbs = [], {}
BULBS = [glow('BulbWarm', 0xFFC978, 3.0), glow('BulbRed', 0xFF5A4A, 2.5), glow('BulbGreen', 0x6FE07A, 2.5), glow('BulbBlue', 0x6FA8FF, 2.5)]
k_ = 0
for a, b in zip(posts[:-1], posts[1:]):
    n = int((b - a) / .16)
    for i in range(n + 1):
        t = i / n; gx = a + (b - a) * t; gz = 2.78 - .18 * math.sin(math.pi * t)
        gar.append({'co': (x + gx, -PD - .44, gz), 'r': .07})
        if i % 3 == 1:
            bulbs.setdefault(k_ % 4, Mesher()).box((x + gx, -PD - .5, gz - .07), (.035, .035, .05)); k_ += 1
put(blob('PorchGarland', gar, EVER, res=.035, ratio=.4), inn)
for k, m_ in bulbs.items(): m_.out('PorchBulbs', BULBS[k], inn)
for sx in (-1, 1): lantern(inn, x + sx * 1.12, -.02, 2.15)
wreath(inn, x + .41, -.14, 1.75, r=.16)
# the inn's sign hung from the west corner: a pine on a cream board
def pine_emblem(cx, cy, cz, parent, _a):
    v, f = [], []
    for k, (w, z0, z1) in enumerate(((.36, -.16, .02), (.28, -.04, .13), (.18, .07, .22))):
        n = len(v); v += [(cx - w / 2, cy, cz + z0), (cx + w / 2, cy, cz + z0), (cx, cy, cz + z1)]; f.append((n, n + 1, n + 2))
    put(poly('PineEmblem', v, f, mat('PineGreen', 0x3E5A3C, .7)), parent)
    put(box('PineTrunk', (.05, .01, .08), (cx, cy, cz - .2), TIMBER), parent)
hang_sign(inn, pine_emblem, None, x + IW / 2 + .62, 1.0, 4.0, board=mat('InnSignBoard', 0xEFE3C8, .7))
# a sled leaning on the east wall and snowy shrubs by the porch steps
sled = empty('Sled', (x + IW / 2 + .28, 4.5, .55), inn)
SL = Mesher()
for sy in (-1, 1): SL.box((x + IW / 2 + .28, 4.5 + sy * .2, .55), (.04, .03, 1.1))
for k in range(5): SL.box((x + IW / 2 + .32, 4.5, .2 + k * .19), (.025, .48, .1))
SL.out('SledWood', mat('SledWood', 0xA8673C, .7), sled)
sled.rotation_euler.y = -.25
for sx in (-1, 1): shrub(inn, x + sx * 2.0, -PD - .5, .3, r=.35, name='InnShrub')
# the richer outside (Kevin, 2026-12-12): three dormers on the front slope, a cupola with a weathervane on the ridge, a
# stone chimney up the west gable, a round attic window and fish-scale shingles in the gables, a band round the sides,
# window boxes of greenery, two rockers on the porch, icicles along the eaves, and round the back a door with a hood and
# a stoop and a woodpile under the windows
tan_ = math.tan(slope)
def roof_top(yy): return IH + yy * tan_ + .30   # the front slope's snow top at y (0..ID/2)
DY0, DY1, DW_, DTOP, DRZ = .5, 3.9, 1.5, 7.75, 8.4
da = math.atan2(DRZ - DTOP - .06, DW_ / 2); dl = (DW_ / 2 + .2) / math.cos(da)
for dx in (-3.6, 0.0, 3.6):
    put(box('DormerBody', (DW_, DY1 - DY0, DTOP - IH), (x + dx, (DY0 + DY1) / 2, (IH + DTOP) / 2), ISID), inn)
    put(poly('DormerGable', [(x + dx - DW_ / 2, DY0, DTOP), (x + dx + DW_ / 2, DY0, DTOP), (x + dx, DY0, DRZ - .02),
                             (x + dx - DW_ / 2, DY1, DTOP), (x + dx + DW_ / 2, DY1, DTOP), (x + dx, DY1, DRZ - .02)],
             [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], ISID), inn)
    for sx in (-1, 1):
        put(box('DormerCorner', (.1, .1, DTOP - roof_top(DY0) + .15), (x + dx + sx * (DW_ / 2 - .03), DY0 - .03, (roof_top(DY0) - .15 + DTOP) / 2), ITRIM), inn)
        c_ = (x + dx + sx * (dl * math.cos(da) / 2), (DY0 - .15 + DY1) / 2, DRZ - dl * math.sin(da) / 2)
        n_ = Vector((sx * math.sin(da), 0, math.cos(da)))
        put(box('DormerRoof', (dl, DY1 - DY0 + .15, .12), Vector(c_) + n_ * .02, IROOF, rot=(0, sx * da, 0)), inn)
        put(box('DormerSnow', (dl - .04, DY1 - DY0 + .1, .1), Vector(c_) + n_ * .13, SNOW, rot=(0, sx * da, 0)), inn)
        put(box('DormerRake', (dl, .08, .12), (c_[0] - sx * .02, DY0 - .17, c_[2] - .02), ITRIM, rot=(0, sx * da, 0)), inn)
    put(blob('DormerRidgeSnow', [{'co': (x + dx, DY0 + k * .45, DRZ + .16), 'r': .1, 'size': (1.6, 2.4, .6)} for k in range(6)], SNOW, res=.025, ratio=.5), inn)
    window(dx, 7.12, w=.8, h=.7, back=DY0, shutters=False, curtains=True)
CURT.out('InnCurtains', mat('InnCurtain', 0xF2E2C4, .9), inn)
# cupola on the ridge: louvered white base, a copper roof, a weathervane
CZ = IH + RISE + .2
put(box('Cupola', (.9, .9, 1.15), (x, ID / 2, CZ + .05), ITRIM), inn)
L_ = Mesher(); K_ = Mesher()
for sx in (-1, 1):
    K_.box((x, ID / 2 + sx * .455, CZ + .35), (.56, .02, .5)); K_.box((x + sx * .455, ID / 2, CZ + .35), (.02, .56, .5))
    for k in range(5):
        zz = CZ + .15 + k * .1
        L_.box((x, ID / 2 + sx * .47, zz), (.56, .04, .025), rot=(sx * .6, 0, 0)); L_.box((x + sx * .47, ID / 2, zz), (.04, .56, .025), rot=(0, -sx * .6, 0))
K_.out('CupolaVoid', mat('CupolaDark', 0x2A2220, .9), inn); L_.out('CupolaLouvers', ITRIM, inn)
put(box('CupolaCornice', (1.06, 1.06, .1), (x, ID / 2, CZ + .66), ITRIM, bevel=.02), inn)
COPPER = mat('CupolaCopper', 0x4F8A74, .55)
put(cone('CupolaRoof', .8, .03, .62, (x, ID / 2, CZ + 1.02), COPPER, verts=4, rot=(0, 0, math.pi / 4)), inn)
put(cone('CupolaSnow', .62, .03, .5, (x, ID / 2, CZ + 1.13), SNOW, verts=4, rot=(0, 0, math.pi / 4)), inn)   # a cap of snow on the top of the copper roof
V_ = Mesher(); VZ = CZ + 1.33
V_.cyl((x, ID / 2, VZ + .35), .015, .7, n=6)
V_.box((x, ID / 2, VZ + .25), (.5, .015, .015)); V_.box((x, ID / 2, VZ + .25), (.015, .5, .015))
for k, (a_, b_) in enumerate(((.26, 0), (-.26, 0), (0, .26), (0, -.26))): V_.box((x + a_, ID / 2 + b_, VZ + .25), (.04, .04, .04))
V_.box((x, ID / 2, VZ + .52), (.7, .015, .02))
V_.box((x + .33, ID / 2, VZ + .52), (.1, .012, .1), rot=(0, math.pi / 4, 0))
V_.box((x - .33, ID / 2, VZ + .55), (.14, .01, .14), rot=(0, .3, 0))
V_.out('Weathervane', IRONK, inn)
put(blob('VaneBall', [{'co': (x, ID / 2, VZ + .08), 'r': .06}], mat('InnBrass', 0xC9A15A, .3), res=.01, ratio=.5), inn)
# a fieldstone chimney up the west gable: a wide stack to the shoulder, a narrow one clear of the eave above the ridge
chimney(inn, x - IW / 2 - .66, ID / 2, 0, 5.4, w=1.3, seed=21)
chimney(inn, x - IW / 2 - .84, ID / 2, 5.4, IH + RISE + 1.1, w=.8, seed=23)
# the gables: fish-scale shingles, a cream band along each side wall at the eave, a round attic window on the east
GS = Mesher()
for sx in (-1, 1):
    put(box('InnBand', (.06, ID + .06, .14), (x + sx * (IW / 2 + .03), ID / 2, IH), ITRIM), inn)
    k = 0; z = IH + .16
    while z < IH + RISE - .3:
        hw = (ID / 2) * (1 - (z + .1 - IH) / RISE) - .3; yy = ID / 2 - hw + (.12 if k % 2 else 0)
        while yy < ID / 2 + hw - .1:
            if not (sx == 1 and (yy - ID / 2) ** 2 + (z - 7.15) ** 2 < .55 ** 2):
                GS.box((x + sx * (IW / 2 + .115), yy, z), (.03, .22, .2), rot=(sx * .12, 0, 0))
            yy += .24
        z += .17; k += 1
GS.out('GableShingles', mat('InnLap', darker(0x8E3B32, .78), .85), inn)
put(torus('AtticFrame', .42, .05, (x + IW / 2 + .14, ID / 2, 7.15), ITRIM, rot=(0, math.pi / 2, 0), seg=20, ring=6), inn)
put(cone('AtticGlass', .4, .4, .04, (x + IW / 2 + .12, ID / 2, 7.15), IGLASS, verts=20, rot=(0, math.pi / 2, 0)), inn)
for r_ in (0, math.pi / 2): put(box('AtticMuntin', (.04, .8, .04), (x + IW / 2 + .15, ID / 2, 7.15), ITRIM, rot=(r_, 0, 0)), inn)
# window boxes of fir boughs and berries under the front windows
for wx in (-4.4, -2.3, 2.3, 4.4):
    put(box('WindowBox', (1.1, .26, .2), (x + wx, -.16, .64), SHUT, bevel=.015), inn)
    put(blob('WindowBoughs', [{'co': (x + wx - .45 + k * .15, -.17 + (.04 if k % 2 else -.04), .76 + .02 * (k % 3)), 'r': .08} for k in range(7)], EVER, res=.025, ratio=.45), inn)
    B2 = Mesher()
    for k in range(5): B2.box((x + wx - .36 + k * .18, -.25 - (.03 if k % 2 else 0), .8 + .02 * (k % 2)), (.035, .035, .035))
    B2.out('WindowBerries', BERRY, inn)
# two rockers on the porch, turned a little toward each other, a cushion on each
GREENP = mat('RockerGreen', 0x34503D, .7)
for sx in (-1, 1):
    cx, cy, z0 = x + sx * 3.35, -.95, .32
    ch = empty('Rocker', (cx, cy, z0), inn); R_ = Mesher()
    for ex in (-1, 1):
        R_.box((cx + ex * .22, cy, z0 + .04), (.04, .56, .04))
        R_.box((cx + ex * .22, cy - .33, z0 + .07), (.04, .14, .04), rot=(.45, 0, 0)); R_.box((cx + ex * .22, cy + .33, z0 + .07), (.04, .14, .04), rot=(-.45, 0, 0))
        for ey in (-1, 1): R_.box((cx + ex * .2, cy + ey * .18, z0 + .25), (.04, .04, .4))
        R_.box((cx + ex * .2, cy + .25, z0 + .78), (.04, .04, .72), rot=(-.22, 0, 0))
        R_.box((cx + ex * .25, cy - .02, z0 + .66), (.06, .5, .03)); R_.box((cx + ex * .25, cy - .2, z0 + .56), (.03, .03, .2))
    R_.box((cx, cy, z0 + .45), (.46, .44, .04))
    R_.box((cx, cy + .33, z0 + 1.12), (.46, .05, .07), rot=(-.22, 0, 0))
    for k in range(4): R_.box((cx - .15 + k * .1, cy + .27, z0 + .8), (.03, .025, .6), rot=(-.22, 0, 0))
    R_.out('RockerWood', GREENP, ch)
    put(box('RockerCushion', (.4, .38, .06), (cx, cy - .01, z0 + .5), BOW, bevel=.02), ch)
    ch.rotation_euler.z = sx * .3
# icicles hanging from the front and back eaves
ICE = mat('Icicle', 0xD9ECF7, .12)
def icicles(name, y, ztop, x0, x1, seed):
    r_ = _r.Random(seed); v, f = [], []; t = x0
    while t < x1:
        if r_.random() < .75:
            L = r_.uniform(.08, .45) * (1.4 if r_.random() < .15 else 1); w = r_.uniform(.025, .05); n = len(v)
            v += [(t - w, y - w, ztop), (t + w, y - w, ztop), (t + w, y + w, ztop), (t - w, y + w, ztop), (t, y, ztop - L)]
            f += [(n, n + 1, n + 2, n + 3), (n, n + 4, n + 1), (n + 1, n + 4, n + 2), (n + 2, n + 4, n + 3), (n + 3, n + 4, n)]
        t += r_.uniform(.1, .28)
    put(poly(name, v, f, ICE), inn)
icicles('InnIcicles', -OV + .07, IH - (OV - .07) * tan_ + .03, x - IW / 2 - .3, x + IW / 2 + .3, 5)
icicles('InnIcicles', ID + OV - .07, IH - (OV - .07) * tan_ + .03, x - IW / 2 - .3, x + IW / 2 + .3, 6)
# the back door: a green door under a little gabled hood on brackets, a stoop of two steps, a boot scraper
fbox('BackDoorFrame', (1.14, .1, 2.3), (0, .03, 1.15), ITRIM, 'b')
fbox('BackDoor', (.92, .08, 2.12), (0, .07, 1.06), mat('InnDoorGreen', 0x34503D, .7), 'b', bevel=.01)
fbox('BackDoorGlass', (.5, .09, .55), (0, .08, 1.68), IGLASS, 'b')
fbox('InnKnob', (.06, .1, .06), (.33, .12, 1.0), mat('InnBrass', 0xC9A15A, .3), 'b')
SD_ = 1.1
fbox('BackStoop', (1.7, SD_, .32), (0, SD_ / 2, .16), IWOOD, 'b')
fbox('BackStep', (1.3, .34, .16), (0, SD_ + .17, .08), IWOOD, 'b')
ha = math.radians(32); hw_ = .8
for sx in (-1, 1):
    put(box('HoodRoof', (hw_ / math.cos(ha) + .05, .9, .08), (x - sx * hw_ / 2, ID + .45, 2.62 + hw_ / 2 * math.tan(ha)), IROOF, rot=(0, -sx * ha, 0)), inn)
    put(box('HoodSnow', (hw_ / math.cos(ha), .86, .08), (x - sx * (hw_ / 2 - .04), ID + .45, 2.62 + hw_ / 2 * math.tan(ha) + .09), SNOW, rot=(0, -sx * ha, 0)), inn)
    fbox('HoodBracket', (.06, .5, .06), (sx * .62, .3, 2.42), ITRIM, 'b', rot=(.7, 0, 0))
put(poly('HoodGable', [(x - hw_, ID + .88, 2.62), (x + hw_, ID + .88, 2.62), (x, ID + .88, 2.62 + hw_ * math.tan(ha)),
                       (x - hw_, ID + .02, 2.62), (x + hw_, ID + .02, 2.62), (x, ID + .02, 2.62 + hw_ * math.tan(ha))],
         [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], ITRIM), inn)
put(blob('StoopSnow', [{'co': (x + a, ID + SD_ + .45, .0), 'r': .16, 'size': (2.2, 1.4, .5)} for a in (-.75, .8)], SNOW, res=.025, ratio=.45), inn)
# a woodpile against the back wall under the east windows: split logs end-on, snow on top
LOGW, LOGE = mat('LogBark', 0x5A4030, .9), mat('LogEnd', 0xC9A06A, .8)
W_ = Mesher(); E_ = Mesher(); r_ = _r.Random(31)
for row in range(4):
    zz = .12 + row * .15; t = x + 1.55 + (.07 if row % 2 else 0)
    while t < x + 5.25 - (.3 if row == 3 else 0):
        rr = r_.uniform(.055, .075)
        n0, a0 = len(W_.v), r_.uniform(0, 1)   # a split log: a 7-sided prism along y, its pale cut end facing out
        for yy in (ID + .08, ID + .56): W_.v += [(t + rr * math.cos(a0 + i * TAU_ / 7), yy, zz + rr * math.sin(a0 + i * TAU_ / 7)) for i in range(7)]
        W_.f += [(n0 + i, n0 + (i + 1) % 7, n0 + 7 + (i + 1) % 7, n0 + 7 + i) for i in range(7)]
        E_.v += [(t + rr * .92 * math.cos(a0 + i * TAU_ / 7), ID + .565, zz + rr * .92 * math.sin(a0 + i * TAU_ / 7)) for i in range(7)]; E_.f.append(tuple(range(len(E_.v) - 7, len(E_.v))))
        t += rr * 2 + .01
W_.out('Woodpile', LOGW, inn); E_.out('WoodpileEnds', LOGE, inn)
put(blob('WoodpileSnow', [{'co': (x + 1.7 + k * .5, ID + .32, .65), 'r': .12, 'size': (2.2, 2.0, .5)} for k in range(7)], SNOW, res=.025, ratio=.5), inn)


# ---------------------------------------------------------------- the for-sale sign
# An estate agent's sign in the inn's front yard: a post with an arm and a board hung from two rings (text by the game).
x = 170
fs = item('Town_forsale', x)
FWOOD, FBOARD, FRED = mat('FsPost', 0xEFE3C8, .7), mat('FsBoard', 0xF4EFE4, .6), mat('FsRed', 0xB8322E, .6)
put(box('FsPost', (.1, .1, 1.8), (x - .62, 0, .9), FWOOD), fs)
put(box('FsArm', (1.3, .08, .08), (x - .05, 0, 1.72), FWOOD), fs)
put(box('FsBoardEdge', (1.08, .05, .66), (x, 0, 1.22), FRED, bevel=.01), fs)
put(box('FsBoard', (.98, .06, .56), (x, 0, 1.22), FBOARD), fs)
for sx in (-.38, .38): put(box('FsRing', (.03, .03, .16), (x + sx, 0, 1.6), IRON), fs)
put(blob('FsSnow', [{'co': (x - .05, 0, 1.77), 'r': .05, 'size': (12.0, 1.4, .6)}], SNOW, res=.015, ratio=.5), fs)
put(blob('FsDrift', [{'co': (x - .62, 0, 0), 'r': .22, 'size': (1.6, 1.4, .5)}], SNOW, res=.03, ratio=.45), fs)
S = Mesher()   # a little stone pillar at the post's foot
for sy in (-1, 1):
    stones(S, x - .62 - .17, x - .62 + .17, sy * .17, 0, .42, d=.07, rows=3, seed=70 + sy)
    stones(S, -.17, .17, x - .62 + sy * .17, 0, .42, d=.07, axis='y', rows=3, seed=72 + sy)
S.out('FsFooting', STONE, fs)
put(blob('FsRock', [{'co': (x + .3, -.15, .06), 'r': .14, 'size': (1.3, 1.0, .8)}], STONE2, res=.025, ratio=.4), fs)
empty('SignText', (x, -.04, 1.22), fs)

# ---------------------------------------------------------------- lettering
# Signs carry real modelled letters cut from two display fonts in blender/fonts (Ultra: Apache 2.0, Bungee: OFL; their
# licences sit beside them), not the game's pixel font.
from mathutils import Matrix
FONT_DIR, _fonts = os.path.join(HERE, 'fonts'), {}
def letters(name, txt, fnt, size, depth, at, m, parent, width=None, height=None, tilt=0.0, res=3, space=1.0, grow=0.0, turn=0.0):
    """`txt` as one mesh standing up and facing -Y, its box centred on `at`, scaled to fit `width` and `height` if given;
    `tilt` turns it in its own plane (radians, anticlockwise as you read it). `grow` fattens every stroke by that much (font
    units) but scales as the plain text would, so a grown copy behind the text is its outline."""
    if fnt not in _fonts: _fonts[fnt] = bpy.data.fonts.load(os.path.join(FONT_DIR, fnt))
    cu = bpy.data.curves.new(name, 'FONT'); cu.body = txt; cu.font = _fonts[fnt]; cu.size = size; cu.extrude = depth / 2
    cu.align_x = 'CENTER'; cu.resolution_u = res; cu.space_character = space; cu.offset = grow
    tmp = bpy.data.objects.new(name, cu); coll().objects.link(tmp); bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp); bpy.data.curves.remove(cu)
    xs, ys = [v.co.x for v in me.vertices], [v.co.y for v in me.vertices]
    fit = ([width / (max(xs) - min(xs) - 2 * grow)] if width else []) + ([height / (max(ys) - min(ys) - 2 * grow)] if height else [])
    k = min(fit) if fit else 1.0
    me.transform(Matrix.Translation(at) @ Matrix.Rotation(turn, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X') @ Matrix.Rotation(tilt, 4, 'Z')
                 @ Matrix.Diagonal((k, k, 1, 1)) @ Matrix.Translation((-(max(xs) + min(xs)) / 2, -(max(ys) + min(ys)) / 2, 0)))
    me.materials.append(m)
    o = bpy.data.objects.new(name, me); coll().objects.link(o); return put(o, parent)
def paint(M, pts, y):
    """A flat painted shape (x, z outline) on a board face at y, facing -Y, added to the lists M = (verts, faces)."""
    n = len(M[0]); M[0].extend((px, y, pz) for px, pz in pts)
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    M[1].append(tuple(range(n, n + len(pts)))[::(1 if area > 0 else -1)])   # anticlockwise in x-z faces -Y

# ---------------------------------------------------------------- the town sign
# The old roadside kind (Christian's reference): a painted plank board between two square posts. Twin snowy peaks with
# shaded flanks over a row of pines on a pale winter sky, a dark forest band across the bottom, WELCOME TO and
# MAPLEWOOD FALLS in cream Ultra and "Population 1,887" between two little red maple leaves. Snow along the top, stone
# footings, shrubs, and two ground uplights (Uplight empties: town.gd puts a spotlight in each, in the street lamps'
# tint, aimed at the SignAim empty).
x = 180
wl = item('Town_welcome', x)
POSTW, SKY, TRIMW = mat('SignPost', 0x5E432F, .9), mat('SignSky', 0xB4C4D0, .85), mat('SignTrim', 0x46311F, .85)
CHAIN = mat('LanternIron', 0x2A2826, .5)
BW, BH, BZ = 4.6, 2.3, .8    # the board: width, height, bottom edge
FY = -.045                   # its front face
PX = BW / 2 + .12
for sx in (-PX, PX):
    put(box('SignPost', (.22, .22, BZ + BH + .45), (x + sx, 0, (BZ + BH + .45) / 2 - .15), POSTW, bevel=.025), wl)
    put(box('SignPostCap', (.28, .28, .05), (x + sx, 0, BZ + BH + .32), TRIMW, bevel=.01), wl)
    put(ico('SignPostSnow', .15, (x + sx, 0, BZ + BH + .37), SNOW, scale=(1, 1, .45), sub=2), wl)
P = Mesher()   # seven upright planks with hairline gaps, a little uneven top and bottom
for k in range(7):
    pw = BW / 7; cx = x - BW / 2 + pw * (k + .5); j = ((k * 37) % 5 - 2) * .006
    P.box((cx, 0, BZ + BH / 2 + j), (pw - .012, .08, BH))
P.out('SignPlanks', SKY, wl)
T = Mesher()   # a dark frame round the face and two battens behind, bolted to the posts
for z_ in (BZ - .03, BZ + BH + .03): T.box((x, FY + .01, z_), (BW + .12, .05, .08))
for s_ in (-1, 1): T.box((x + s_ * (BW / 2 + .03), FY + .01, BZ + BH / 2), (.08, .05, BH + .14))
for z_ in (BZ + .45, BZ + BH - .45): T.box((x, .07, z_), (BW + .4, .06, .16))
for s_ in (-1, 1):
    for z_ in (BZ + .45, BZ + BH - .45): T.box((x + s_ * PX, -.12, z_), (.06, .03, .06))
T.out('SignFrame', TRIMW, wl)
# the painting, layer by layer, each a hair in front of the last
L0, R0, B0, T0 = x - BW / 2 + .02, x + BW / 2 - .02, BZ + .02, BZ + BH - .02
def lerp(a, b, t): return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
PKL, PKR, SAD = (x - .95, BZ + 2.02), (x + .7, BZ + 2.14), (x - .18, BZ + 1.52)
RIDGE = [(L0, BZ + 1.2), (x - 1.75, BZ + 1.5), PKL, SAD, PKR, (x + 1.45, BZ + 1.62), (R0, BZ + 1.3)]
MT = ([], []); paint(MT, RIDGE + [(R0, BZ + .9), (L0, BZ + .9)], FY - .002)
SH = ([], [])   # the shaded east flank of each peak
paint(SH, [PKL, lerp(PKL, SAD, .55), (x - .75, BZ + 1.0), (x - .95, BZ + 1.0)], FY - .003)
paint(SH, [PKR, (x + 1.45, BZ + 1.62), (R0, BZ + 1.3), (R0, BZ + 1.0), (x + .75, BZ + 1.0)], FY - .003)
SC = ([], [])   # snow caps with ragged hems
for pk, a, b in ((PKL, (x - 1.75, BZ + 1.5), SAD), (PKR, SAD, (x + 1.45, BZ + 1.62))):
    l_, r_ = lerp(pk, a, .45), lerp(pk, b, .45); hem = []
    for i, dz in enumerate((-.07, .04, -.09, .03, -.06)):   # a ragged hem between them, dipping into the rock
        t = (i + 1) / 6; hem.append((l_[0] + (r_[0] - l_[0]) * t, l_[1] + (r_[1] - l_[1]) * t + dz))
    paint(SC, [pk, l_] + hem + [r_], FY - .004)
FB = ([], []); paint(FB, [(L0, B0), (R0, B0), (R0, BZ + 1.0), (L0, BZ + 1.0)], FY - .005)   # the forest band
PN = ([], [])   # a row of pines along the band's top, three tiers each
rp = _r.Random(11); px_ = L0 + .08
while px_ < R0 - .1:
    h = .32 + rp.random() * .28; hw = h * .32; base = BZ + .96
    for tier in range(3):
        zb = base + h * tier * .26; zt = base + h * (.55 + tier * .22); ww = hw * (1 - tier * .25)
        paint(PN, [(px_ - ww, zb), (px_ + ww, zb), (px_, zt)], FY - .006 - tier * .0005)
    px_ += .13 + rp.random() * .12
for nm, M_, col in (('SignMountains', MT, 0x726F8C), ('SignMountainShade', SH, 0x5B5875), ('SignSnowcaps', SC, 0xF1F3F6),
                    ('SignForest', FB, 0x24392D), ('SignPines', PN, 0x2B4434)):
    put(poly(nm, M_[0], M_[1], mat(nm + 'Paint', col, .8)), wl)
CREAMP = mat('SignLetters', 0xF3EAD6, .7)
letters('SignWelcome', 'WELCOME TO', 'Ultra-Regular.ttf', .3, .006, (x, FY - .01, BZ + 1.33), CREAMP, wl, width=2.0, height=.2)
letters('SignName', 'MAPLEWOOD FALLS', 'Ultra-Regular.ttf', .5, .008, (x, FY - .011, BZ + .66), CREAMP, wl, width=BW - .45, height=.36)
letters('SignPopulation', 'Population 1,887', 'Ultra-Regular.ttf', .2, .006, (x, FY - .01, BZ + .25), CREAMP, wl, height=.1)
def leaf(name, cx, cz, R, y, m, spin=0.0, th=.03):
    pts = [(90, 1.0), (62, .42), (35, .9), (8, .45), (-20, .7), (-55, .35), (-90, .25), (-125, .35), (-160, .7), (172, .45), (145, .9), (118, .42)]
    lv = [(cx, y, cz)] + [(cx + R * r * math.cos(math.radians(a + spin)), y, cz + R * r * math.sin(math.radians(a + spin))) for a, r in pts]
    lv += [(vx, y + th, vz) for (vx, _, vz) in lv]
    n_ = len(pts); lf = []
    for k in range(n_):
        a_, b_ = 1 + k, 1 + (k + 1) % n_
        lf += [(0, b_, a_), (n_ + 1, n_ + 1 + a_, n_ + 1 + b_), (a_, b_, n_ + 1 + b_, n_ + 1 + a_)]
    put(poly(name, lv, lf, m), wl)
LEAF = mat('MapleRed', 0xC4572E, .6)
for s_ in (-1, 1): leaf('SignLeaf', x + s_ * .78, BZ + .25, .085, FY - .012, LEAF, spin=-s_ * 15, th=.005)
empty('SignAim', (x, FY, BZ + BH * .5), wl)
put(blob('BoardSnow', [{'co': (x + a, -.01, BZ + BH + .07), 'r': .08, 'size': (3.2, 1.6, .7)} for a in np.linspace(-BW / 2 + .15, BW / 2 - .15, 11)], SNOW, res=.02, ratio=.5), wl)
put(blob('SignDrift', [{'co': (x + a, 0, 0), 'r': .25, 'size': (1.8, 1.4, .5)} for a in (-PX, PX)] + [{'co': (x, .1, 0), 'r': .3, 'size': (5.0, 1.6, .4)}], SNOW, res=.03, ratio=.45), wl)
S = Mesher()   # stone footings round both posts
for sx in (-PX, PX):
    for sy in (-1, 1):
        stones(S, x + sx - .27, x + sx + .27, sy * .27, 0, .45, d=.08, rows=3, seed=60 + int(sx) + sy)
        stones(S, -.27, .27, x + sx + sy * .27, 0, .45, d=.08, axis='y', rows=3, seed=64 + int(sx) + sy)
S.out('SignFooting', STONE, wl)
for sx in (-1, 1):   # little snowy shrubs outside each post
    cx = x + sx * (PX + .65)
    put(blob('SignShrub', [{'co': (cx + a, b, .2 + c), 'r': .2, 'size': (1, 1, .9)} for a, b, c in ((0, 0, 0), (.18, .1, .1), (-.15, -.08, .05), (0, .05, .3))], EVER, res=.03, ratio=.5), wl)
    put(blob('SignShrubSnow', [{'co': (cx + a, b, .42 + c), 'r': .14, 'size': (1.2, 1.2, .5)} for a, b, c in ((0, 0, 0), (.15, .05, -.05), (-.12, -.06, -.06))], SNOW, res=.025, ratio=.5), wl)
for (a, b, r) in ((-1.0, -.6, .17), (1.15, -.55, .14)):
    put(blob('SignRock', [{'co': (x + a, b, r * .3), 'r': r, 'size': (1.3, 1.0, .8)}], STONE2, res=.03, ratio=.4), wl)
    put(blob('SignRockSnow', [{'co': (x + a, b, r * .75), 'r': r * .8, 'size': (1.3, 1.0, .45)}], SNOW, res=.025, ratio=.5), wl)
for sx in (-1, 1):   # the uplights: small iron cans on a stake, tilted up at the board
    ux, uy = x + sx * 1.2, -1.35; tilt = math.radians(-35)
    put(box('UplightStake', (.04, .04, .18), (ux, uy, .09), CHAIN), wl)
    put(cone('UplightCan', .085, .075, .2, (ux, uy, .24), CHAIN, verts=10, rot=(tilt, 0, 0)), wl)
    ay, az = -math.sin(tilt), math.cos(tilt)   # the can's axis: up and back toward the board
    put(cone('UplightLens', .07, .07, .015, (ux, uy + .1 * ay, .24 + .1 * az), glow('UplightGlow', 0xFFE2B0, 3.0, .3), verts=10, rot=(tilt, 0, 0)), wl)
    empty('Uplight', (ux, uy + .13 * ay, .24 + .13 * az), wl)

# built here, after letters(), which its section signs use
REC_ROOT = build_shop('Town_records', 140, 'Records', 0x6B4C6F, 0x3F8C86, record, sign_w=3.0, ex=-1.15, style='records', sz=.33)   # after letters(), like the hardware store
HW_ROOT = build_shop('Town_hardware', 130, 'Hardware', 0x4C6577, 0xC8662F, hammer, sign_w=3.0, ex=-1.15, style='hardware', sz=.33)
exec(compile(open(os.path.join(HERE, 'post_office.py'), encoding='utf8').read(), os.path.join(HERE, 'post_office.py'), 'exec'))
print('HW_TEXTURED', weather(HW_ROOT, 130.0, 'Hw'), 'materials')
exec(compile(open(os.path.join(HERE, 'gas_station.py'), encoding='utf8').read(), os.path.join(HERE, 'gas_station.py'), 'exec'))
print('REC_TEXTURED', weather(REC_ROOT, 140.0, 'Rec'), 'materials')

# ---------------------------------------------------------------- Maplewood Falls: the whole town (town_map.py)
exec(compile(open(os.path.join(HERE, 'town_map.py'), encoding='utf8').read(), os.path.join(HERE, 'town_map.py'), 'exec'))

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 480
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for rt in roots:
        k, tz = {'Town_street': (6, 0), 'Town_car': (1.6, .7), 'Town_lamp': (1.3, 1.8), 'Town_streetlight': (3.2, 5.5), 'Town_shop': (3.2, 2)}.get(rt.name, (4, 2))
        cam.location = rt.location + Vector((1.6 * k, -2.6 * k, tz + .9 * k)); cam.rotation_euler = (rt.location + Vector((0, 0, tz)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)

ONLY = ARGS[ARGS.index('--only') + 1].split(',') if '--only' in ARGS else None   # e.g. --only Town_car: write just those
for rt in roots:
    if ONLY and rt.name not in ONLY:
        continue
    rt.location = (0, 0, 0)
    bpy.ops.object.select_all(action='DESELECT')
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, rt.name.lower() + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False,
                              export_image_format='WEBP')   # Godot's JPEG decoder refused Blender's albedo/roughness
print('TOWN_OK', len(roots))
