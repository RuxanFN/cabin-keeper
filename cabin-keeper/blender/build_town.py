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
# A plowed winter street. The asphalt has a texture set made here (asphalt_tex: albedo, roughness and normal, 2048 px
# for 4 m, tileable along the street, the whole 6.4 m across): aggregate grain, darker fresh patches, tar-sealed cracks. The mesh is crowned (5 cm at the
# centre), with a gutter channel at each kerb. The tile spans the whole width, so it carries the lighter worn tyre lanes and
# the frosty edges too, and reads mid-grey, not black. On top: wet ruts that catch the lamps, faded and chipped lane paint, snow in the
# gutters and against the kerbs, bevelled stone kerbs, two manhole covers and four storm drains, all modelled (no decals).
# Its west end meets the mountain road (build_road.py), whose last 40 m wear from packed snow to slush over this asphalt.
import numpy as np
x = 0
st = item('Town_street', x)
DASH, CURB, WALK = mat('LaneDash', 0xC9B470, .75), mat('Curb', 0x8B8A88, .85), mat('Sidewalk', 0x9C9792, .9)
IRON = mat('Iron', 0x4E5056, .45)
EDGE = mat('EdgeLine', 0xD8D5CC, .75)   # the centre dash is LaneDash, faded yellow
L = 40.0
TEX = 2048
def asphalt_tex(n=TEX, seed=3):
    # The tile is 4 m along the street (u, 2048 px) by the whole 6.4 m width (v, 3276 px, same texel size): it repeats along
    # the street only, so the worn tyre lanes, the frosty edges and the cracks across can sit where they belong.
    nv = int(n * 6.4 / 4.0)
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(nv)[:, None] * nv; fx = np.fft.fftfreq(n)[None, :] * n; k = np.sqrt(fx * fx + fy * fy)
    def fnoise(scale):   # periodic (tileable) noise, features about n / scale px, -1..1
        f = np.fft.ifft2(np.fft.fft2(rng.standard_normal((nv, n))) * np.exp(-(k / scale) ** 2)).real
        return f / (np.abs(f).max() + 1e-9)
    grain = fnoise(900) * .6 + fnoise(1400) * .4           # aggregate: a few px
    stones = fnoise(500)
    patch = np.clip((fnoise(4) * 1.0 + fnoise(10) * .5 - .3) * 5, 0, 1)   # fresh patches, a metre or so across
    macro = fnoise(2.5) * .06                               # big soft blotches, so the 4 m repeat does not show
    y = (np.arange(nv)[:, None] + .5) / nv * 6.4 - 3.2       # metres across the street (v runs -Y to +Y)
    lane = np.minimum(np.abs(np.abs(y) - .85), np.abs(np.abs(y) - 2.35))
    worn = np.exp(-(lane / .42) ** 2)                       # the tyre-polished band, soft at its edges
    wet = np.exp(-(lane / .2) ** 2) * np.clip(.75 + fnoise(3) * .4 + fnoise(40) * .15, 0, 1)   # wet wheel tracks: blurred, broken up along the street
    edge = np.clip((np.abs(y) - 2.45) / .6, 0, 1)            # frost toward the gutters
    alb = .5 + grain * .06                                  # sRGB: frosted winter asphalt reads mid-grey
    alb = np.where(stones > .45, .64 + stones * .1, alb)    # pale stones
    alb = np.where(stones < -.5, .34, alb)                  # dark stones
    alb = alb * (1 - .08 * patch) * (1 + macro) * (1 + .08 * worn) * (1 - .17 * wet) + .22 * edge * (1 - alb)
    rough = .86 + grain * .04 - .1 * patch - .08 * worn - .42 * wet
    height = (grain * .35 + np.clip(stones, .3, 1) * .6 - patch * .25) * (1 - .6 * wet)   # wet tracks are smoother
    tar = np.zeros((nv, n))
    yy, xx = np.mgrid[-4:5, -4:5]; dist = np.sqrt(yy * yy + xx * xx)
    for c in range(5):   # tar-sealed cracks: a few wandering lines, thickest in the middle and tapering to nothing
        p = rng.uniform(0, (nv, n), 2); a = rng.uniform(0, math.tau); steps = int(rng.uniform(150, 520)); wid = rng.uniform(1.6, 3.4)
        for step in range(steps):
            a += rng.normal(0, .05); p += (math.cos(a) * 2.0, math.sin(a) * 2.0)
            r = wid * math.sin(math.pi * step / steps) ** .6 * (.75 + .25 * math.sin(step * .07))   # 3 mm px: up to ~2 cm
            ix = (np.arange(-4, 5) + int(p[0])) % nv; iy = (np.arange(-4, 5) + int(p[1])) % n
            tar[np.ix_(ix, iy)] = np.maximum(tar[np.ix_(ix, iy)], np.clip(r + .5 - dist, 0, 1))   # anti-aliased disc
    alb = alb + (.36 - alb) * tar; rough = rough + (.45 - rough) * tar; height = height + tar * .12   # dark grey tar, not black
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
DRAINS = ((-12.0, -1), (4.0, -1), (-2.0, 1), (14.0, 1))
def near_drain(px, s, r=.55): return any(sd == s and abs(px - dx) < r for dx, sd in DRAINS)
def crown(px, py):   # the road's top at street (x, Blender y): 5 cm crown, a gutter channel at each kerb, flat where it meets the road
    e = float(np.clip((px + L / 2) / 5.0, 0, 1)); e = e * e * (3 - 2 * e)
    ay = abs(py)
    z = .05 * max(0.0, 1 - (ay / 2.9) ** 2)
    if ay > 2.9: z = -.035 * min(1.0, (ay - 2.9) / .15)
    return z * e
def vnz(a, b): return math.sin(a * 1.7 + b * .9) * .5 + math.sin(a * .37 - b * 1.3) * .5
YS = [-3.2, -3.05, -2.9, -2.7, -2.35, -2.0, -1.6, -1.2, -.85, -.5, 0, .5, .85, 1.2, 1.6, 2.0, 2.35, 2.7, 2.9, 3.05, 3.2]
DW, DY0 = .31, 2.9   # a drain's hole in the road: x +-DW round its centre, from |y| DY0 to the kerb
XS = np.array(sorted(set(np.arange(-L / 2, L / 2 + .01, 1.0)) | {d + e for d, _ in DRAINS for e in (-DW, DW)}))
rv, rf = [], []
for px in XS:
    for py in YS: rv.append((x + px, py, crown(px, py)))
NY = len(YS)
for i in range(len(XS) - 1):
    for j in range(NY - 1):
        xm, ym = (XS[i] + XS[i + 1]) / 2, (YS[j] + YS[j + 1]) / 2
        if any(abs(xm - d) < DW and sd * ym > DY0 for d, sd in DRAINS): continue   # the drain's grate sits in this hole
        a = i * NY + j; rf.append((a, a + NY, a + NY + 1, a + 1))
road = poly('Road', rv, rf, ASPH)
me = road.data
uv = me.uv_layers.new(name='UVMap')
for li, lp in enumerate(me.loops):   # 4 m a repeat along the street, the whole width across
    v = me.vertices[lp.vertex_index].co
    uv.data[li].uv = (v.x / 4.0, (v.y + 3.2) / 6.4)
for p_ in me.polygons: p_.use_smooth = False
put(road, st)
# lane paint: faded, chipped dashes on the crown, two of them under snow
pv, pf = [], []
def flat_quad(v, f, x0, x1, y0, y1, dz):
    n = len(v); v += [(x0, y0, crown(x0 - x, y0) + dz), (x1, y0, crown(x1 - x, y0) + dz), (x1, y1, crown(x1 - x, y1) + dz), (x0, y1, crown(x0 - x, y1) + dz)]
    f.append((n, n + 1, n + 2, n + 3))
import random as _r
rr = _r.Random(9)
for k in range(14):
    if k in (4, 10): continue
    x0 = x - L / 2 + 1.5 + k * 2.9 - .7; t = x0
    while t < x0 + 1.4:   # chips: short pieces with gaps
        seg = rr.uniform(.15, .5); 
        if rr.random() > .2: flat_quad(pv, pf, t, min(t + seg, x0 + 1.4), -.06 + rr.uniform(0, .015), .06 - rr.uniform(0, .015), .003)
        t += seg + rr.uniform(.02, .08)
put(poly('Dash', pv, pf, DASH), st)
ev, ef = [], []
for sy in (-1, 1):   # white edge lines, chipped, and lost under the plowed snow in places
    t = x - L / 2
    while t < x + L / 2 - .1:
        seg = rr.uniform(.3, 1.6)
        if rr.random() > .3 and not near_drain(t - x, sy, .9): flat_quad(ev, ef, t, min(t + seg, x + L / 2), sy * 2.72 - .05, sy * 2.72 + .05, .003)
        t += seg + (rr.uniform(.6, 2.2) if rr.random() < .25 else rr.uniform(.02, .1))
put(poly('EdgeLine', ev, ef, EDGE), st)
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
        prof = [(3.2, -.04), (3.2, .135), (3.235, .17), (3.4, .17), (3.4, -.04)]
        n = len(kv)
        for xx in (x0, x1):
            kv += [(xx, s * py, pz + dz) for py, pz in prof]
        m_ = len(prof)
        for q in range(m_ - 1):
            f_ = (n + q, n + q + 1, n + m_ + q + 1, n + m_ + q); kf.append(f_ if s > 0 else f_[::-1])
        e0, e1 = tuple(range(n, n + m_)), tuple(range(n + m_, n + 2 * m_))
        kf += [e0[::-1] if s > 0 else e0, e1 if s > 0 else e1[::-1]]
    put(poly('Curb', kv, kf, CURB), st)
    put(box('Sidewalk', (L, 2.4, .15), (x, s * 4.6, .075), WALK), st)
    put(box('Ground', (L, 10, .12), (x, s * 10.8, .06), SNOW), st)
    # snow in the gutter, packed against the kerb (thin on the parking side, deeper on the far side)
    sv2, sf2 = [], []
    cols_ = [c for c in np.arange(-L / 2, L / 2 + .01, .5)]
    for c in cols_:   # snow packed into the gutter against the kerb: a lumpy wedge, open over the drains
        dd = min([abs(c - d) for d, sd in DRAINS if sd == s] + [9.0])
        f = float(np.clip((dd - .45) / 1.2, 0, 1)); f = f * f * (3 - 2 * f)   # the wedge thins to nothing at a drain: no hard slab end
        h = f * ((.07 if s < 0 else .12) + .06 * vnz(c * 1.9, s) + .03 * rr.random())
        w = f * (.18 + .12 * max(0.0, vnz(c * .7, s + 2)))
        sv2 += [(x + c, s * (3.2 - w - .06), crown(c, 3.2 - w - .06) + .002), (x + c, s * (3.2 - w * .45), -.03 + h * .8), (x + c, s * 3.2, -.035 + h)]
    for c in range(len(cols_) - 1):
        if near_drain((cols_[c] + cols_[c + 1]) / 2, s, .6): continue   # clear over the drains
        for r_ in range(2):
            a_ = c * 3 + r_; f_ = (a_, a_ + 3, a_ + 4, a_ + 1); sf2.append(f_ if s < 0 else f_[::-1])
    put(poly('GutterSnow', sv2, sf2, SNOW), st)
    # plowed banks along the far curb only, so the parking bays stay clear on the shop side
    if s > 0:
        put(blob('Bank', [{'co': (x - L / 2 + .8 + k * 1.3, s * 2.98, .0), 'r': .3 + .06 * ((k * 7) % 3), 'size': (2.2, .7, .55)} for k in range(30)
                          if not near_drain(-L / 2 + .8 + k * 1.3, s, 1.1)], SNOW, res=.06, ratio=.5), st)   # inside the kerb face (y 3.2): nothing pokes out over it
    else:
        put(blob('Bank', [{'co': (x + sx * (L / 2 - .8 - k * 1.2), s * 2.98, .0), 'r': .26 + .05 * (k % 2), 'size': (2.0, .7, .55)}
                          for sx in (-1, 1) for k in range(3)], SNOW, res=.06, ratio=.5), st)
    if s > 0: put(blob('WalkDrift', [{'co': (x - L / 2 + 1 + k * 2.6, s * 5.85, .15), 'r': .22 + .06 * ((k * 5) % 3), 'size': (2.6, 1.0, .45)} for k in range(15)], SNOW, res=.05, ratio=.5), st)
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
    y0, y1 = s * DY0, s * 3.2; yc = (y0 + y1) / 2; ztop = crown(dx_, 3.05 * s)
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
    put(box('DoorSeam', (.012, .02, .5), (x + s * .905, .15, .7), mat('Seam', 0x5A221C, .8)), car)
    put(box('DoorSeam', (.012, .02, .5), (x + s * .905, -.75, .7), mat('Seam', 0x5A221C, .8)), car)
    put(box('Handle', (.02, .14, .03), (x + s * .91, .0, .84), CHROME), car)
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
x = 70
sh = item('Town_shop', x)
SIDING, TRIM, FLOOR, ROOF, WOOD, AWN = mat('ShopSiding', 0x4F6B5A, .8), mat('ShopTrim', 0xEFE3C8, .7), mat('ShopFloor', 0x7A5234, .8), mat('ShopRoof', 0x3E2B23, .85), mat('ShopWood', 0x8A5A36, .75), mat('Awning', 0xB0413A, .8)
WGLASS = mat('ShopGlass', 0x3A4A58, .08)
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
    put(box('Mullion', (.05, .06, WZ1 - WZ0), (x + (a + b) / 2, .03, (WZ0 + WZ1) / 2), TRIM), sh)
    for zz in (WZ0, WZ1): put(box('Frame', (b - a + .08, .06, .06), (x + (a + b) / 2, .02, zz), TRIM), sh)
    for xx in (a, b): put(box('Frame', (.06, .06, WZ1 - WZ0), (x + xx, .02, (WZ0 + WZ1) / 2), TRIM), sh)
    # a striped awning over each window
    for k in range(4):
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
    put(box('Roof', (span, SD + OV * 2, .14), (x + s * half / 2 + nx * .07, SD / 2, zc + nz * .07), ROOF, rot=(0, s * slope, 0)), sh)
    put(box('RoofSnow', (span - .1, SD + OV * 2 - .1, .1), (x + s * half / 2 + nx * .18, SD / 2, zc + nz * .18), SNOW, rot=(0, s * slope, 0)), sh)
for yy, n in ((0, 'GableF'), (SD, 'GableB')):
    put(poly(n, [(x - SW / 2, yy - T / 2, H), (x + SW / 2, yy - T / 2, H), (x, yy - T / 2, H + RISE), (x - SW / 2, yy + T / 2, H), (x + SW / 2, yy + T / 2, H), (x, yy + T / 2, H + RISE)],
             [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], SIDING), sh)
put(box('Fascia', (SW + .1, .08, .12), (x, -.05, H), TRIM), sh)
# the sign: a carved board with a little lantern-and-parcel emblem
put(box('Sign', (2.0, .08, .6), (x, -.12, H + .45), WOOD, bevel=.02), sh)
put(box('SignEdge', (2.1, .05, .68), (x, -.09, H + .45), TRIM, bevel=.01), sh)
put(box('Emblem', (.34, .04, .26), (x, -.17, H + .45), TRIM, bevel=.01), sh)
put(box('EmblemTie', (.04, .045, .28), (x, -.175, H + .45), AWN), sh)
put(box('EmblemTie', (.36, .045, .04), (x, -.175, H + .45), AWN), sh)
# the door: a hinged panel with a window, hinge on the left (x = -DW/2)
dp = empty('ShopDoor', (x - DW / 2, T / 2, 0), sh)
put(box('DoorPanel', (DW - .04, .06, DH - .02), (x, T / 2, DH / 2), WOOD, bevel=.01), dp)
put(box('DoorGlass', (.6, .07, .6), (x, T / 2, 1.6), WGLASS), dp)
put(box('DoorKnob', (.06, .12, .06), (x + DW / 2 - .15, T / 2, 1.05), mat('Brass', 0xC9A15A, .3)), dp)
# inside: a counter, shelves on the back wall with crates and jars
put(box('Counter', (2.2, .6, 1.0), (x + 1.4, 3.3, .5), WOOD, bevel=.02), sh)
put(box('CounterTop', (2.3, .7, .05), (x + 1.4, 3.3, 1.02), TRIM), sh)
for k, zz in enumerate((.6, 1.3, 2.0)):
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

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 480
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for rt in roots:
        k, tz = {'Town_street': (6, 0), 'Town_car': (1.6, .7), 'Town_lamp': (1.3, 1.8), 'Town_streetlight': (3.2, 5.5), 'Town_shop': (3.2, 2)}[rt.name]
        cam.location = rt.location + Vector((1.6 * k, -2.6 * k, tz + .9 * k)); cam.rotation_euler = (rt.location + Vector((0, 0, tz)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)

for rt in roots:
    rt.location = (0, 0, 0)
    bpy.ops.object.select_all(action='DESELECT')
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, rt.name.lower() + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False,
                              export_image_format='WEBP')   # Godot's JPEG decoder refused Blender's albedo/roughness
print('TOWN_OK', len(roots))
