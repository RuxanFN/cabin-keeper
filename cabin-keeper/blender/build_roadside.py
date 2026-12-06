"""
Props beside the mountain road for the Godot 2.0 drive (godot/WORLD_DESIGN.md, "The road"). build_road.py places them with
PropAt_<kind>_<n> empties; godot/scripts/mountain_road.gd plants them.

  blender.exe -b --factory-startup --python build_roadside.py -- <out_dir> [--preview <preview_dir>]

Writes <out_dir>/roadside.glb. Each prop is an empty at the origin with its parts under it, standing on z 0 and facing -Y
(Godot +Z, toward the road):
  Road_snowman   three packed snowballs, coal face and buttons, a carrot nose, stick arms, a knitted hat and scarf
  Road_shrine    a wayside lantern shrine: stacked stones, a timber post, a little gabled house with a lit lantern
                 ("ShrineLamp" at the flame), a pine sprig and a red ribbon
  Road_bench     a log bench for the lookout, snow on the seat
  Road_cabinA/B  small log cabins for the town's edge and the far village: lit windows ("WindowGlow"), a porch lamp
                 ("Lamp"), a stone chimney ("Smoke" at its top); B has a steeper roof, a lean-to woodshed and its door on the side
  Road_cabinC/D  the far village's other two: C wider with a covered front porch (deck, rails, step), D small and steep with a
                 rust-red tin roof and its chimney on the left (`cabin(porch=, roofm=, chs=)`)
  Road_dock, Road_rowboat, Road_icehut, Road_firepit, Road_lantern, Road_fence, Road_barrels, Road_signpost, Road_driftlog,
  Road_shed, Road_outhouse   the far village's yards and shore (build_road.py lays them out): a fishing dock with a lantern,
                 an upturned rowboat, a red ice-fishing hut ("Smoke" on its stovepipe) with a drilled hole and tip-up, a fire ring
                 with log benches and a pot on a tripod, lantern posts, split-rail fence sections, barrels and crates, a fingerpost,
                 a fallen trunk, an open woodshed with a chopping block, an outhouse
  Road_outcropA/B/C  granite outcrops for the hillsides: A a broad stepped shelf, B a tall crag, C a low scatter for banks
                 and shores. Faceted slabs (convex hulls) tilted like bedding planes, sunk 0.5 m so they rise out of any
                 slope; the faces that look up carry the snow, so it never floats
Reuses the helpers in build_models.py (above the Biscuit marker).
"""
import bpy, bmesh, math, os, sys, random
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
def glow(name, hexcol, strength):
    m = mat(name, hexcol, .4)
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Emission Color'].default_value = (*lin(hexcol), 1); b.inputs['Emission Strength'].default_value = strength
    return m
def tube(name, pts, r, m, seg=6):
    vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.cross(Vector((0, 0, 1))); a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a).normalized()
        rr = r[i] if isinstance(r, (list, tuple)) else r
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * rr))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    fs.append(tuple(range(seg))[::-1]); fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p in me.polygons: p.use_smooth = False
    return o
def tri_mesh(name, pts, m):   # one flat polygon
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in pts], [], [tuple(range(len(pts)))]); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m); return o
def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); j = bpy.context.active_object; j.name = name
    for p in j.data.polygons: p.use_smooth = False
    return j

SNOW = mat('Snow', 0xEEF2F8, .9)
SNOWS = mat('SnowShade', 0xDCE3EE, .92)
COAL, CARROT, TWIG = mat('Coal', 0x2A2726, .7), mat('Carrot', 0xE8792B, .6), mat('Twig', 0x5B4230, .9)
WOOL1, WOOL2, WOOL3 = mat('WoolRed', 0xB8423A, .95), mat('WoolCream', 0xEFE2C6, .95), mat('WoolGreen', 0x4E7A56, .95)
LOG, LOGD, LOGE = mat('CabinLog', 0x80603F, .85), mat('CabinLogDark', 0x664A31, .88), mat('LogEnd', 0xC9A777, .8)
STONE, STONED = mat('Stone', 0x8E8C90, .9), mat('StoneDark', 0x6D6B70, .92)
ROOF, DOOR, TRIM = mat('RoofShingle', 0x5A4438, .9), mat('CabinDoor', 0x7B3B2C, .8), mat('WindowTrim', 0xE9DFC8, .7)
GLASS = glow('WindowGlow', 0xFFC46B, 3.0)
FLAME = glow('LanternGlow', 0xFFB45A, 5.0)
IRON, PINE, BRASS = mat('Iron', 0x2F3033, .6), mat('PineSprig', 0x3E6A4A, .9), mat('Brass', 0xC79A48, .45)

# ---- the snowman: three hand-packed balls (lumpy, not spheres), a drift round his base, coal face, carrot, sticks, hat, scarf
x = 0
sm_ = item('Road_snowman', x)
put(blob('SnowBase', [{'co': (x, 0, .36), 'r': .43, 'size': (1.0, .96, .86)}, {'co': (x + .1, -.05, .42), 'r': .3}, {'co': (x - .12, .08, .3), 'r': .32}], SNOW, res=.06, ratio=.4), sm_)
mid = put(blob('SnowMid', [{'co': (x, 0, .94), 'r': .31, 'size': (1.0, .95, .9)}, {'co': (x - .06, -.04, 1.0), 'r': .22}, {'co': (x + .08, .05, .9), 'r': .22}], SNOW, res=.05, ratio=.4), sm_)
head = put(blob('SnowHead', [{'co': (x, 0, 1.36), 'r': .22, 'size': (1.0, .96, .95)}, {'co': (x + .04, -.03, 1.39), 'r': .15}], SNOW, res=.04, ratio=.45), sm_)
put(blob('SnowDrift', [{'co': (x + a, b, .02), 'r': r, 'size': (1.6, 1.3, .35)} for a, b, r in ((0, 0, .45), (.3, -.18, .26), (-.26, .22, .28), (-.22, -.26, .22))], SNOWS, res=.09, ratio=.35), sm_)
for sx in (-1, 1):
    p = surf(head, (x + sx * .075, -.5, 1.42), (0, 1, 0)); put(ico('CoalEye', .026, p, COAL, sub=1), sm_)
for k in range(5):   # a coal smile
    a = math.radians(-50 + k * 25); p = surf(head, (x + math.sin(a) * .1, -.5, 1.31 - math.cos(a) * .04 + .04), (0, 1, 0))
    put(ico('CoalSmile', .016, p, COAL, sub=1), sm_)
p = surf(head, (x, -.5, 1.37), (0, 1, 0))
put(cone('Carrot', .035, .004, .2, p + Vector((0, -.09, -.01)), CARROT, verts=6, rot=(math.radians(97), 0, 0)), sm_)
for k, z in enumerate((1.04, .92, .8)):
    p = surf(mid, (x, -.6, z), (0, 1, 0)); put(ico('CoalButton', .025, p, COAL, sub=1), sm_)
for sx in (-1, 1):   # stick arms with a twig fork
    a0 = Vector((x + sx * .24, 0, 1.0)); a1 = Vector((x + sx * .62, -.04, 1.2)); a2 = Vector((x + sx * .78, -.06, 1.34))
    put(tube('StickArm', [a0, a1, a2], [.022, .018, .012], TWIG), sm_)
    put(tube('StickTwig', [a1 + (a2 - a1) * .3, Vector((x + sx * .76, -.05, 1.12))], [.012, .007], TWIG, seg=5), sm_)
    put(tube('StickTwig', [a1 + (a2 - a1) * .7, Vector((x + sx * .9, -.02, 1.3))], [.01, .006], TWIG, seg=5), sm_)
# scarf: a ring round the neck in red with a cream stripe, two tails hanging down the front
put(torus('Scarf', .19, .055, (x, 0, 1.17), WOOL1, seg=14, ring=6), sm_)
put(torus('ScarfStripe', .195, .03, (x, 0, 1.2), WOOL2, seg=14, ring=5), sm_)
put(tube('ScarfTail', [(x + .1, -.18, 1.16), (x + .13, -.27, 1.02), (x + .15, -.3, .86)], [.05, .05, .045], WOOL1, seg=5), sm_)
put(box('ScarfFringe', (.09, .02, .05), (x + .15, -.31, .82), WOOL2, rot=(math.radians(-14), 0, 0)), sm_)
# knitted hat: a dome with a folded brim and a pompom, tipped back a little
hz = 1.5
put(blob('HatDome', [{'co': (x, .02, hz + .04), 'r': .17, 'size': (1.0, 1.0, .85)}], WOOL3, res=.03, ratio=.45), sm_)
put(torus('HatBrim', .165, .04, (x, .02, hz - .02), WOOL2, seg=14, ring=5, rot=(math.radians(-8), 0, 0)), sm_)
put(ico('Pompom', .06, (x, .04, hz + .2), WOOL2, sub=1), sm_)

# ---- the wayside lantern shrine
x = 3
sh = item('Road_shrine', x)
for k, (a, b, z, r, sx, sy, sz) in enumerate(((0, 0, .14, .34, 1.2, 1.0, .5), (.08, .04, .34, .26, 1.1, 1.0, .5), (-.05, -.02, .5, .2, 1.1, 1.0, .5))):
    put(ico('ShrineStone', r, (x + a, b, z), STONE if k % 2 == 0 else STONED, scale=(sx, sy, sz), sub=1, rot=(0, 0, k * 1.1)), sh)
put(blob('ShrineDrift', [{'co': (x + a, b, .03), 'r': r, 'size': (1.6, 1.3, .3)} for a, b, r in ((0, 0, .5), (.3, .25, .3), (-.3, -.2, .25))], SNOW, res=.09, ratio=.35), sh)
put(turned('ShrinePost', (x, .02, .45), (x, .02, 1.5), [(0, .075), (1, .07)], LOGD, seg=6, smooth=False), sh)
HW, HD, HH, HZ = .5, .4, .52, 1.48     # the little house: width, depth, wall height, floor height
put(box('ShrineFloor', (HW + .06, HD + .06, .05), (x, 0, HZ), LOG, bevel=.008), sh)
put(box('ShrineBack', (HW, .04, HH), (x, HD / 2 - .02, HZ + HH / 2), LOGD, bevel=.005), sh)
for sx in (-1, 1):
    put(box('ShrineSide', (.04, HD, HH), (x + sx * (HW / 2 - .02), 0, HZ + HH / 2), LOG, bevel=.005), sh)
    put(box('ShrineRoof', (HW / 2 + .2, HD + .26, .05), (x + sx * (HW / 4 + .06), 0, HZ + HH + .13), ROOF, rot=(0, sx * math.radians(38), 0), bevel=.01), sh)
    put(box('ShrineRoofSnow', (HW / 2 + .16, HD + .22, .07), (x + sx * (HW / 4 + .065), 0, HZ + HH + .19), SNOW, rot=(0, sx * math.radians(38), 0), bevel=.025), sh)
put(tri_mesh('ShrineGable', [(x - HW / 2, HD / 2, HZ + HH), (x + HW / 2, HD / 2, HZ + HH), (x, HD / 2, HZ + HH + .2)], LOGD), sh)
put(tri_mesh('ShrineGable', [(x - HW / 2, -HD / 2, HZ + HH), (x, -HD / 2, HZ + HH + .2), (x + HW / 2, -HD / 2, HZ + HH)], LOG), sh)
put(turned('ShrineRidge', (x, -HD / 2 - .13, HZ + HH + .3), (x, HD / 2 + .13, HZ + HH + .3), [(0, .03), (1, .03)], LOGD, seg=5, smooth=False), sh)
# the lantern: base, four corner posts, warm glass, a pyramid cap and a ring
lz = HZ + .03
put(box('LanternBase', (.15, .15, .03), (x, 0, lz + .015), IRON), sh)
put(box('LanternGlass', (.11, .11, .17), (x, 0, lz + .115), FLAME), sh)
for sx in (-1, 1):
    for sy in (-1, 1):
        put(box('LanternPost', (.016, .016, .19), (x + sx * .062, sy * .062, lz + .115), IRON), sh)
put(cone('LanternCap', .12, .02, .07, (x, 0, lz + .245), IRON, verts=4, rot=(0, 0, math.radians(45))), sh)
put(torus('LanternRing', .025, .006, (x, 0, lz + .3), IRON, rot=(math.radians(90), 0, 0), seg=10, ring=4), sh)
empty('ShrineLamp', (x, 0, lz + .12), sh)
# a pine sprig and a red ribbon tied to the post; a little wooden plaque
for k in range(5):
    a = -.6 + k * .3
    put(cone('Sprig', .045, 0, .2, (x + math.sin(a) * .09, -.08, 1.28 + math.cos(a) * .04), PINE, verts=5, rot=(math.radians(100), 0, a)), sh)
put(torus('Ribbon', .08, .014, (x, .02, 1.27), WOOL1, seg=10, ring=4), sh)
put(box('RibbonTail', (.03, .01, .14), (x + .03, -.075, 1.19), WOOL1, rot=(0, math.radians(12), 0)), sh)
put(box('Plaque', (.26, .03, .15), (x, -.07, 1.02), LOG, bevel=.01), sh)

# ---- a log bench for the lookout (the sitter faces -Y)
x = 6
bn = item('Road_bench', x)
for sx in (-1, 1):
    put(turned('BenchLeg', (x + sx * .6, -.05, -.1), (x + sx * .6, -.05, .4), [(0, .13), (.85, .12), (1, .11)], LOGD, seg=7, smooth=False), bn)
    put(turned('BenchBackPost', (x + sx * .6, .22, -.1), (x + sx * .6, .24, .92), [(0, .065), (1, .055)], LOG, seg=6, smooth=False), bn)
    put(ico('BenchLegSnow', .14, (x + sx * .6, .23, .93), SNOW, scale=(.6, .6, .3), sub=1), bn)
put(box('BenchSeat', (1.5, .4, .08), (x, -.02, .44), LOG, bevel=.02), bn)
put(turned('BenchBack', (x - .72, .26, .74), (x + .72, .26, .74), [(0, .075), (1, .075)], LOGD, seg=6, smooth=False), bn)
put(turned('BenchBack', (x - .72, .25, .52), (x + .72, .25, .52), [(0, .06), (1, .06)], LOG, seg=6, smooth=False), bn)
put(plump('BenchSnow', (1.3, .32, .07), (x - .05, -.03, .5), SNOW, crown=.03, bevel=.03), bn)
put(turned('BenchBackSnow', (x - .66, .26, .82), (x + .66, .26, .82), [(0, .035), (.5, .045), (1, .035)], SNOW, seg=5, smooth=False), bn)

# ---- log cabins
def cabin(name, x, W, D, WH, pitch, door_side=False, shed=False, seed=1, porch=False, roofm=None, chs=1):
    roofm = roofm or ROOF
    rnd = random.Random(seed)
    cb = item(name, x)
    logs, roof, snow, stone, trim, glass = [], [], [], [], [], []
    R_ = .13
    # stone footing, sunk so a slope never shows a gap under the logs
    stone.append(box('Footing', (W + .3, D + .3, .7), (x, 0, -.2), STONED, bevel=.04))
    n = int(WH / (R_ * 1.85))
    for row in range(n):
        z = .2 + row * R_ * 1.85
        long_ = row % 2 == 0
        for sy in (-1, 1):   # front and back logs run along X, poke past the corners
            o = .28 if long_ else .1
            logs.append(turned('Log', (x - W / 2 - o, sy * D / 2, z), (x + W / 2 + o, sy * D / 2, z), [(0, R_), (1, R_)], LOG if (row + (sy > 0)) % 3 else LOGD, seg=6, smooth=False))
        for sx in (-1, 1):
            o = .1 if long_ else .28
            logs.append(turned('Log', (x + sx * W / 2, -D / 2 - o, z + R_ * .9), (x + sx * W / 2, D / 2 + o, z + R_ * .9), [(0, R_), (1, R_)], LOGD if (row + (sx > 0)) % 3 else LOG, seg=6, smooth=False))
    top = .2 + n * R_ * 1.85
    # log ends showing at the corners
    for row in range(n):
        z = .2 + row * R_ * 1.85
        for sx in (-1, 1):
            for sy in (-1, 1):
                if row % 2 == 0: logs.append(turned('LogEnd', (x + sx * (W / 2 + .281), sy * D / 2, z), (x + sx * (W / 2 + .29), sy * D / 2, z), [(0, R_ * .9), (1, R_ * .9)], LOGE, seg=6, smooth=False))
    # gables (front and back) and the roof: two sloped slabs, snow on each, a ridge log
    rise = (W / 2 + .4) * math.tan(pitch)
    for sy in (-1, 1):
        y = sy * (D / 2 + .02)
        pts = [(x - W / 2 - .1, y, top), (x + W / 2 + .1, y, top), (x, y, top + (W / 2) * math.tan(pitch))]
        roof.append(tri_mesh('Gable', pts if sy > 0 else pts[::-1], LOGD))
        for k in range(1, 4):   # board seams on the gable
            hz = top + k * (W / 2) * math.tan(pitch) / 4.2; hw = (W / 2) * (1 - k / 4.2)
            trim.append(box('GableBoard', (hw * 2, .03, .03), (x, y + sy * .01, hz), LOG))
    L = (W / 2 + .45) / math.cos(pitch)
    for sx in (-1, 1):
        ang = sx * pitch
        cx = x + sx * (W / 4 + .225); cz = top + (W / 4 - .225) * math.tan(pitch) + .1
        roof.append(box('Roof', (L, D + .8, .1), (cx, 0, cz), roofm, rot=(0, ang, 0), bevel=.02))
        nrm = Vector((sx * math.sin(pitch), 0, math.cos(pitch)))
        snow.append(box('RoofSnow', (L - .05, D + .7, .16), Vector((cx, 0, cz)) + nrm * .12, SNOW, rot=(0, ang, 0), bevel=.06))
        # a soft lip of snow hanging over the eave
        ex = x + sx * (W / 2 + .45); ez = top - .45 * math.tan(pitch) + .16
        snow.append(turned('EaveSnow', (ex, -D / 2 - .4, ez), (ex, D / 2 + .4, ez), [(0, .08), (.5, .1), (1, .08)], SNOW, seg=6, smooth=False))
        for k in range(int((D + .6) / .35)):   # icicles under the eave
            iy = -D / 2 - .25 + k * .35 + rnd.uniform(-.05, .05)
            snow.append(cone('Icicle', .025, .002, rnd.uniform(.12, .3), (ex - sx * .02, iy, ez - .14), mat('Ice', 0xCFE3F0, .2), verts=4, rot=(math.pi, 0, 0)))
    ridge_z = top + (W / 2) * math.tan(pitch) + .17
    roof.append(turned('Ridge', (x, -D / 2 - .42, ridge_z), (x, D / 2 + .42, ridge_z), [(0, .08), (1, .08)], LOGD, seg=6, smooth=False))
    snow.append(turned('RidgeSnow', (x, -D / 2 - .4, ridge_z + .08), (x, D / 2 + .4, ridge_z + .08), [(0, .09), (.5, .12), (1, .09)], SNOW, seg=6, smooth=False))
    # stone chimney on the right gable wall, above the ridge, snow on its cap
    chx = x + chs * (W / 2 + .2); ch_top = ridge_z + .55
    zz = 0
    while zz < ch_top:
        for k in range(2):
            stone.append(box('ChimStone', (.36 + rnd.uniform(0, .06), .28, .24), (chx + rnd.uniform(-.02, .02), (k - .5) * .3, zz + .12), STONE if (k + int(zz * 4)) % 2 else STONED, bevel=.03))
        zz += .25
    stone.append(box('ChimCap', (.5, .7, .07), (chx, 0, ch_top + .04), STONED, bevel=.02))
    snow.append(box('ChimSnow', (.44, .64, .07), (chx, 0, ch_top + .1), SNOW, bevel=.03))
    empty('Smoke', (chx, 0, ch_top + .25), cb)
    # windows: trim frame, a warm pane, a cross bar, a snow sill
    def window(cx, cy, cz, wx, along_x=True, face=-1):
        sz = (wx, .06, .62) if along_x else (.06, wx, .62)
        off = Vector((0, face * .16, 0)) if along_x else Vector((face * .16, 0, 0))
        c = Vector((cx, cy, cz)) + off
        glass.append(box('Pane', (sz[0] - .1, sz[1], sz[2] - .1) if along_x else (sz[0], sz[1] - .1, sz[2] - .1), c, GLASS))
        fr = .05
        if along_x:
            for dz in (-1, 1): trim.append(box('Frame', (wx, .08, fr), c + Vector((0, face * .01, dz * .31)), TRIM))
            for dx in (-1, 1): trim.append(box('Frame', (fr, .08, .62), c + Vector((dx * wx / 2, face * .01, 0)), TRIM))
            trim.append(box('Mullion', (.03, .08, .55), c + Vector((0, face * .015, 0)), TRIM)); trim.append(box('Mullion', (wx - .05, .08, .03), c + Vector((0, face * .015, 0)), TRIM))
            snow.append(box('Sill', (wx + .12, .14, .05), c + Vector((0, face * .06, -.35)), SNOW, bevel=.02))
        else:
            for dz in (-1, 1): trim.append(box('Frame', (.08, wx, fr), c + Vector((face * .01, 0, dz * .31)), TRIM))
            for dy in (-1, 1): trim.append(box('Frame', (.08, fr, .62), c + Vector((face * .01, dy * wx / 2, 0)), TRIM))
            trim.append(box('Mullion', (.08, .03, .55), c + Vector((face * .015, 0, 0)), TRIM)); trim.append(box('Mullion', (.08, wx - .05, .03), c + Vector((face * .015, 0, 0)), TRIM))
            snow.append(box('Sill', (.14, wx + .12, .05), c + Vector((face * .06, 0, -.35)), SNOW, bevel=.02))
    wz = .2 + WH * .52
    if door_side:   # B: the door on the left gable end, two windows on the front
        window(x - W / 4, -D / 2, wz, .7); window(x + W / 4, -D / 2, wz, .7)
        dpos, along = Vector((x - W / 2 - .16, 0, .2 + .95)), False
    else:
        window(x + W / 4 + .1, -D / 2, wz, .75)
        dpos, along = Vector((x - W / 4 + .05, -D / 2 - .16, .2 + .95)), True
    window(x - W / 2, D / 4 - .2 if door_side else 0, wz, .6, along_x=False, face=-1) if not door_side else window(x, D / 2, wz, .7, face=1)
    dsz = (.85, .08, 1.9) if along else (.08, .85, 1.9)
    trim.append(box('Door', dsz, dpos, DOOR, bevel=.015))
    for k in range(3):   # plank seams
        o = Vector(((k - 1) * .21, -.045, 0)) if along else Vector((-.045, (k - 1) * .21, 0))
        trim.append(box('DoorSeam', (.02, .02, 1.75) if along else (.02, .02, 1.75), dpos + o, LOGD))
    knob = dpos + (Vector((.3, -.07, -.05)) if along else Vector((-.07, .3, -.05)))
    trim.append(ico('Knob', .03, knob, BRASS, sub=1))
    step = dpos + (Vector((0, -.35, -1.08)) if along else Vector((-.35, 0, -1.08)))
    stone.append(box('Step', (1.1, .5, .22) if along else (.5, 1.1, .22), step, STONE, bevel=.03))
    snow.append(box('StepSnow', (1.0, .42, .05) if along else (.42, 1.0, .05), step + Vector((0, 0, .13)), SNOW, bevel=.02))
    # porch lamp beside the door
    lp = dpos + (Vector((-.65, -.08, .55)) if along else Vector((-.08, -.65, .55)))
    trim.append(box('LampArm', (.04, .2, .04) if along else (.2, .04, .04), lp + (Vector((0, .08, .1)) if along else Vector((.08, 0, .1))), IRON))
    glass.append(box('LampGlass', (.1, .1, .14), lp, GLASS))
    trim.append(cone('LampCap', .1, .02, .06, lp + Vector((0, 0, .1)), IRON, verts=4, rot=(0, 0, math.radians(45))))
    empty('Lamp', lp + (Vector((0, -.25, 0)) if along else Vector((-.25, 0, 0))), cb)
    if porch:   # a deck along the front under a lean-to roof on two posts, a step at its edge, snow blown onto its ends
        py0, py1, pz = -D / 2 - .05, -D / 2 - 1.5, .32
        for k in range(int((W + .2) / .26)):
            logs.append(box('PorchBoard', (.24, 1.45, .06), (x - W / 2 - .1 + .13 + k * .26, (py0 + py1) / 2, pz), LOG if k % 3 else LOGD))
        logs.append(box('PorchBeam', (W + .3, .14, .2), (x, py1 + .07, pz - .14), LOGD))
        for sx in (-1, 1):
            px = x + sx * (W / 2 - .05)
            logs.append(turned('PorchPost', (px, py1 + .1, -.2), (px, py1 + .1, 2.0), [(0, .08), (1, .07)], LOGD, seg=6, smooth=False))
            snow.append(ico('PorchDrift', .5, (px - sx * .35, py1 + .45, pz + .02), SNOWS, scale=(1.3, 1.0, .3), sub=1))
            logs.append(turned('Rail', (px, py1 + .1, .85), (px - sx * (W / 2 - .65), py1 + .1, .85), [(0, .045), (1, .045)], LOG, seg=5, smooth=False))
            snow.append(turned('RailSnow', (px, py1 + .1, .9), (px - sx * (W / 2 - .65), py1 + .1, .9), [(0, .03), (.5, .04), (1, .03)], SNOW, seg=5, smooth=False))
        roof.append(turned('PorchHeader', (x - W / 2 - .15, py1 + .1, 2.02), (x + W / 2 + .15, py1 + .1, 2.02), [(0, .08), (1, .08)], LOGD, seg=6, smooth=False))
        tilt = math.atan2(top - .05 - 2.08, -(py1 - .25 - py0))
        cy, cz2 = (py0 + py1 - .25) / 2, (top - .05 + 2.08) / 2
        roof.append(box('PorchRoof', (W + .5, abs(py1 - .25 - py0) / math.cos(tilt), .08), (x, cy, cz2), roofm, rot=(tilt, 0, 0), bevel=.01))
        snow.append(box('PorchRoofSnow', (W + .4, abs(py1 - .25 - py0) / math.cos(tilt) - .05, .12), (x, cy - .03, cz2 + .1), SNOW, rot=(tilt, 0, 0), bevel=.05))
        stone.append(box('PorchStep', (1.0, .45, .18), (x - W / 4 + .05, py1 - .3, .08), STONE, bevel=.03))
        snow.append(box('PorchStepSnow', (.9, .38, .05), (x - W / 4 + .05, py1 - .3, .19), SNOW, bevel=.02))
    # drifts against the walls
    for k in range(5):
        a = rnd.uniform(-W / 2, W / 2)
        snow.append(ico('WallDrift', rnd.uniform(.3, .45), (x + a, (D / 2 + .15) * (1 if k % 2 else -1), .05), SNOWS, scale=(1.8, .8, .45), sub=1))
    if shed:   # a lean-to woodshed on the back with split logs stacked
        sx0 = x - W / 2 + .3
        for k in range(2):
            logs.append(turned('ShedPost', (sx0 + k * 1.6, D / 2 + 1.0, -.1), (sx0 + k * 1.6, D / 2 + 1.0, 1.5), [(0, .06), (1, .06)], LOGD, seg=6, smooth=False))
        roof.append(box('ShedRoof', (2.1, 1.3, .07), (sx0 + .8, D / 2 + .6, 1.65), ROOF, rot=(math.radians(-14), 0, 0), bevel=.01))
        snow.append(box('ShedSnow', (2.0, 1.2, .1), (sx0 + .8, D / 2 + .62, 1.74), SNOW, rot=(math.radians(-14), 0, 0), bevel=.04))
        for row in range(4):
            for k in range(7):
                p0 = (sx0 + .1 + k * .2 + (row % 2) * .1, D / 2 + .3, .1 + row * .17); p1 = (p0[0], D / 2 + .85, p0[2])
                logs.append(turned('Split', p0, p1, [(0, .08), (1, .08)], LOG if (k + row) % 3 else LOGD, seg=5, smooth=False))
                logs.append(turned('SplitEnd', (p0[0], D / 2 + .29, p0[2]), (p0[0], D / 2 + .3, p0[2]), [(0, .072), (1, .072)], LOGE, seg=5, smooth=False))
    for parts, nm in ((logs, 'CabinLogs'), (roof, 'CabinRoof'), (snow, 'CabinSnow'), (stone, 'CabinStone'), (trim, 'CabinTrim'), (glass, 'CabinGlow')):
        put(join(parts, nm), cb)
    return cb
# ---- granite outcrops: each slab is the convex hull of points in a tilted, squashed ellipsoid; up-facing faces are snow
def slab(name, ctr, size, tilt, yaw, rnd, pts=13):
    bm = bmesh.new()
    from mathutils import Euler
    e = Euler((tilt[0], tilt[1], yaw))
    cs = [(a, b, c) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]   # a jittered, chamfered block: granite, not shards
    cs += [tuple(rnd.choice((-1, 1)) if i == ax else rnd.uniform(-.7, .7) for i in range(3)) for ax in (0, 1, 2) for _ in range(pts // 6)]
    for c in cs:
        k = .72 if all(abs(t) == 1 for t in c) else 1.0   # pull the corners in
        kt = k * (.7 if c[2] > 0 else 1.0)                 # and narrow the top, so a slab tapers like weathered granite
        v = Vector((c[0] * size[0] * kt * rnd.uniform(.85, 1.1), c[1] * size[1] * kt * rnd.uniform(.85, 1.1), c[2] * size[2] * k * rnd.uniform(.9, 1.05)))
        v.rotate(e); bm.verts.new(Vector(ctr) + v)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); coll().objects.link(o)
    for m in (STONE, STONED, SNOW): me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = False
        p.material_index = 2 if p.normal.z > .6 else (1 if p.normal.z < -.2 or rnd.random() < .35 else 0)
    return o
def outcrop(name, x, slabs, seed):
    rnd = random.Random(seed); oc = item(name, x)
    for k, (dx, dy, z, sx, sy, sz) in enumerate(slabs):
        bed = (rnd.uniform(-.25, -.12), rnd.uniform(-.1, .1))   # bedding planes dip the same way across the outcrop
        put(slab('Rock', (x + dx, dy, z), (sx, sy, sz), bed, rnd.uniform(-.3, .3), rnd), oc)
    # a drift banked against the uphill (back, +Y) side, sunk so its edge meets the ground
    put(ico('RockDrift', 1, (x, max(s[1] + s[4] for s in slabs) * .6, -.25), SNOW,
            scale=(max(abs(s[0]) + s[3] for s in slabs) * .9, 1.1, .55), sub=1), oc)
    return oc
outcrop('Road_outcropA', 28, [(0, 0, .2, 2.4, 1.5, .9), (-1.6, .9, .9, 1.4, 1.1, .8), (1.4, .7, .7, 1.3, 1.0, .7), (.3, -1.3, -.1, 1.0, .8, .5)], 11)
outcrop('Road_outcropB', 36, [(0, .3, .9, 1.2, 1.0, 1.9), (.9, -.4, .4, .9, .8, 1.1), (-.9, .6, .3, .8, .9, .9), (.2, 1.1, 2.1, .7, .6, .8)], 12)
outcrop('Road_outcropC', 42, [(-1.1, 0, .05, .7, .55, .55), (.4, .5, .1, .9, .7, .6), (1.4, -.4, -.05, .5, .45, .45), (-.2, -.9, -.1, .45, .4, .4), (.9, 1.2, -.05, .4, .4, .35)], 13)

cabin('Road_cabinA', 12, 4.4, 3.6, 2.2, math.radians(32), seed=1)
cabin('Road_cabinB', 20, 3.8, 4.4, 2.0, math.radians(42), door_side=True, shed=True, seed=2)
cabin('Road_cabinC', 50, 5.2, 4.0, 2.4, math.radians(30), seed=3, porch=True)
cabin('Road_cabinD', 58, 3.2, 3.0, 1.9, math.radians(46), seed=4, roofm=mat('RoofTin', 0x7C3D33, .7), chs=-1)

# ---- the far village's yards and shore (build_road.py lays them out round the frozen lake). Seen from the lookout 60-110 m away,
# so the shapes are chunky and the snow sits on every top; up close they still hold together.
HUT, HUTD = mat('HutRed', 0x9A3B2E, .85), mat('HutRedDark', 0x7E3028, .88)
BOAT, CHAR, PAIL = mat('BoatGreen', 0x3F6650, .8), mat('Char', 0x2E2622, .95), mat('Pail', 0x8A9198, .5)
PACK, HOLE = mat('PackedSnow', 0xC6D0DE, .95), mat('HoleWater', 0x1B2733, .2)
EMBER = glow('Ember', 0xFF6A2A, 4.0)
def prism(name, pts, th, m, loc, rot=(0, 0, 0)):   # a flat outline (x, z) given a thickness along y
    vs = [(px, -th / 2, pz) for px, pz in pts] + [(px, th / 2, pz) for px, pz in pts]; n = len(pts)
    fs = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    o.location = loc; o.rotation_euler = rot; return o
def capsnow(r, loc, rr=1.0):   # a soft cap of snow on a post top
    return ico('Cap', r, loc, SNOW, scale=(rr, rr, .45), sub=1)

# fishing dock: runs out from the shore (y 0) over the ice (to y -7); snow swept off a path down the middle
x = 66
dk = item('Road_dock', x); drng = random.Random(5)
for y in (-.3, -2.6, -4.9, -7.0):
    for sx in (-1, 1):
        tall = y == -7.0 or (y == -.3 and sx > 0)
        put(turned('Post', (x + sx * .78, y, -.9), (x + sx * .78, y, 1.05 if tall else .58), [(0, .1), (1, .09)], LOGD, seg=7, smooth=False), dk)
        put(capsnow(.13, (x + sx * .78, y, 1.1 if tall else .63)), dk)
        put(ico('PostDrift', .32, (x + sx * .78, y, -.12 if y < -2 else .0), SNOWS, scale=(1.3, 1.3, .35), sub=1), dk)
for sx in (-1, 1):
    put(turned('Stringer', (x + sx * .62, .1, .42), (x + sx * .62, -7.2, .42), [(0, .08), (1, .08)], LOG, seg=6, smooth=False), dk)
for k in range(24):
    if k == 19: continue   # one plank gone near the end
    put(box('Plank', (1.75 + drng.uniform(-.06, .06), .27, .06), (x + drng.uniform(-.04, .04), -.05 - k * .3, .53), LOG if k % 4 else LOGD, rot=(0, 0, math.radians(drng.uniform(-2.5, 2.5))), bevel=.01), dk)
for sx in (-1, 1):   # snow along both edges, the middle swept
    put(plump('DeckSnow', (.5, 7.0, .1), (x + sx * .62, -3.6, .6), SNOW, crown=.04, bevel=.04), dk)
lpx, lpy = x + .78, -7.0
put(turned('LampArm', (lpx, lpy, 1.0), (lpx - .45, lpy - .05, 1.0), [(0, .03), (1, .03)], IRON, seg=5, smooth=False), dk)
put(box('LampGlass', (.16, .16, .22), (lpx - .45, lpy - .05, .8), FLAME), dk)
put(cone('LampCap', .14, .02, .09, (lpx - .45, lpy - .05, .95), IRON, verts=4, rot=(0, 0, math.radians(45))), dk)
put(box('LampBase', (.18, .18, .03), (lpx - .45, lpy - .05, .68), IRON), dk)
put(turned('Rod', (lpx - .3, lpy + .4, .58), (lpx - .1, lpy + .05, 2.3), [(0, .018), (1, .006)], mat('RodCane', 0xB08A55, .6), seg=4, smooth=False), dk)
put(cone('Bucket', .15, .19, .3, (x - .45, -6.3, .72), PAIL, verts=10), dk)
put(torus('BucketRim', .19, .015, (x - .45, -6.3, .87), IRON, seg=10, ring=4), dk)
put(box('Crate', (.5, .4, .38), (x - .5, -5.5, .75), LOGE, rot=(0, 0, .2), bevel=.02), dk)
put(plump('CrateSnow', (.46, .36, .06), (x - .5, -5.5, .96), SNOW, crown=.02, bevel=.02, rot=(0, 0, .2)), dk)
put(ico('ShoreDrift', .9, (x, .6, .2), SNOWS, scale=(1.6, .9, .4), sub=1), dk)

# an upturned rowboat, laid up on the shore for the winter: keel to the sky, snow along its back
x = 76
rb = item('Road_rowboat', x)
vs, fs = [], []; NS, NP = 11, 7
for i in range(NS):
    t = i / (NS - 1); yy = (t - .5) * 3.4
    w = .72 * math.sin(math.pi * (.08 + .84 * t)) ** .7; dd = .5 * (.55 + .45 * math.sin(math.pi * t))
    for j in range(NP):   # the hull's cross-section, keel up: a U turned over
        a = math.pi * j / (NP - 1); vs.append((x + math.cos(a) * w, yy, .08 + math.sin(a) * dd + .12 * abs(t - .5) ** 2 * 4))
for i in range(NS - 1):
    for j in range(NP - 1): fs.append((i * NP + j, i * NP + j + 1, (i + 1) * NP + j + 1, (i + 1) * NP + j))
fs.append(tuple(j for j in range(NP))); fs.append(tuple((NS - 1) * NP + j for j in range(NP))[::-1])
me = bpy.data.meshes.new('Hull'); me.from_pydata(vs, [], fs); me.update(); hull = bpy.data.objects.new('Hull', me); coll().objects.link(hull); hull.data.materials.append(BOAT)
put(hull, rb)
put(turned('Keel', (x, -1.75, .45), (x, 1.75, .45), [(0, .04), (.5, .06), (1, .04)], LOGD, seg=5, smooth=False), rb)
put(turned('Gunwale', (x - .62, -1.5, .1), (x - .62, 1.5, .1), [(0, .04), (1, .04)], LOGD, seg=5, smooth=False), rb)
put(turned('Gunwale', (x + .62, -1.5, .1), (x + .62, 1.5, .1), [(0, .04), (1, .04)], LOGD, seg=5, smooth=False), rb)
put(turned('BoatSnow', (x, -1.5, .6), (x, 1.5, .6), [(0, .1), (.5, .2), (1, .1)], SNOW, seg=6, smooth=False), rb)
put(ico('BoatDrift', .6, (x + .7, .4, .1), SNOWS, scale=(.8, 2.2, .45), sub=1), rb)
put(turned('Oar', (x - .9, -1.2, .04), (x - .75, 1.0, .1), [(0, .025), (.85, .025), (.9, .07), (1, .06)], LOG, seg=4, smooth=False), rb)

# ice-fishing hut out on the lake: red boards on skids, a stovepipe ("Smoke"), a lit window; outside, a drilled hole with a tip-up
x = 86
ih = item('Road_icehut', x); hr = random.Random(8)
HW, HD, HF, HB = 1.8, 2.2, 1.95, 1.6   # width, depth, front and back wall height
for sx in (-1, 1):
    put(box('Skid', (.1, HD + .5, .1), (x + sx * .7, 0, .05), LOGD, bevel=.02), ih)
for k in range(9):   # front and back boards
    bx = x - HW / 2 + .1 + k * .2
    for sy, hh in ((-1, HF), (1, HB)):
        put(box('Board', (.19, .06, hh), (bx, sy * HD / 2, .1 + hh / 2), HUT if (k + (sy > 0)) % 3 else HUTD), ih)
for k in range(11):   # side boards, the tops follow the roof's slope
    by = -HD / 2 + .1 + k * .2; hh = HF + (HB - HF) * (by + HD / 2) / HD
    for sx in (-1, 1):
        put(box('Board', (.06, .19, hh), (x + sx * HW / 2, by, .1 + hh / 2), HUT if (k + (sx > 0)) % 3 else HUTD), ih)
for sx in (-1, 1):
    for sy in (-1, 1):
        put(box('Corner', (.09, .09, HF if sy < 0 else HB), (x + sx * (HW / 2 + .02), sy * (HD / 2 + .02), .1 + (HF if sy < 0 else HB) / 2), TRIM), ih)
slope = math.atan2(HF - HB, HD)
put(box('HutRoof', (HW + .35, HD / math.cos(slope) + .3, .08), (x, 0, .1 + (HF + HB) / 2 + .06), ROOF, rot=(slope, 0, 0), bevel=.01), ih)
put(plump('HutRoofSnow', (HW + .25, HD / math.cos(slope) + .2, .14), (x, 0, .1 + (HF + HB) / 2 + .16), SNOW, crown=.05, bevel=.05, rot=(slope, 0, 0)), ih)
put(box('HutDoor', (.62, .05, 1.5), (x - .35, -HD / 2 - .04, .9), DOOR, bevel=.01), ih)
put(ico('HutKnob', .03, (x - .1, -HD / 2 - .08, .9), BRASS, sub=1), ih)
put(box('HutPane', (.06, .45, .35), (x + HW / 2 + .03, -.2, 1.25), GLASS), ih)
for dz in (-1, 1): put(box('HutFrame', (.07, .55, .05), (x + HW / 2 + .05, -.2, 1.25 + dz * .2), TRIM), ih)
for dy in (-1, 1): put(box('HutFrame', (.07, .05, .45), (x + HW / 2 + .05, -.2 + dy * .27, 1.25), TRIM), ih)
put(turned('Stovepipe', (x + .5, .6, 1.5), (x + .5, .6, 2.55), [(0, .06), (1, .06)], IRON, seg=8, smooth=False), ih)
put(cone('PipeCap', .13, .03, .1, (x + .5, .6, 2.62), IRON, verts=8), ih)
empty('Smoke', (x + .5, .6, 2.75), ih)
for k in range(6):   # snow banked against the walls
    sx, sy = ((-1, 0), (1, 0), (0, 1), (-1, .6), (1, .7), (.6, 1))[k]
    put(ico('HutDrift', hr.uniform(.35, .5), (x + sx * (HW / 2 + .1), sy * (HD / 2 + .1), .02), SNOWS, scale=(1.2 if sy else .7, .7 if sy else 1.4, .5), sub=1), ih)
hx, hy = x - 1.3, -2.0   # the hole, its slush ring and the chips round it
put(cone('Hole', .26, .26, .02, (hx, hy, .015), HOLE, verts=10), ih)
put(torus('Slush', .3, .07, (hx, hy, .02), SNOWS, seg=10, ring=4), ih)
for k in range(5): put(ico('Chip', .1, (hx + math.cos(k * 1.3) * .5, hy + math.sin(k * 1.3) * .5, .02), SNOW, scale=(1, 1, .5), sub=1), ih)
put(turned('TipUp', (hx - .25, hy, .03), (hx + .25, hy, .03), [(0, .015), (1, .015)], LOG, seg=4, smooth=False), ih)
put(turned('TipUpMast', (hx + .2, hy, .03), (hx + .2, hy, .6), [(0, .012), (1, .01)], LOG, seg=4, smooth=False), ih)
put(box('Flag', (.16, .01, .11), (hx + .29, hy, .54), CARROT), ih)
put(cone('Stool', .17, .14, .32, (hx + .55, hy - .3, .16), PAIL, verts=10, rot=(math.pi, 0, 0)), ih)

# a fire ring where the village sits out: cleared snow, stones, a log teepee with embers, a pot on a tripod, log benches round it
x = 96
fp = item('Road_firepit', x); frng = random.Random(9)
put(cone('Cleared', 2.5, 2.4, .04, (x, 0, .01), PACK, verts=14), fp)
for k in range(10):
    a = k / 10 * math.tau + frng.uniform(-.1, .1)
    put(ico('RingStone', .17, (x + math.cos(a) * .7, math.sin(a) * .7, .07), STONE if k % 3 else STONED, scale=(1.2, 1, .7), sub=1, rot=(0, 0, a)), fp)
    if k % 3 == 1: put(capsnow(.11, (x + math.cos(a) * .72, math.sin(a) * .72, .16)), fp)
put(ico('Embers', .38, (x, 0, .04), EMBER, scale=(1, 1, .25), sub=1), fp)
for k in range(5):
    a = k / 5 * math.tau + .3
    put(turned('FireLog', (x + math.cos(a) * .45, math.sin(a) * .45, .03), (x + math.cos(a) * .05, math.sin(a) * .05, .65), [(0, .06), (1, .045)], CHAR if k % 2 else LOGD, seg=5, smooth=False), fp)
put(cone('Flame', .22, .0, .55, (x, 0, .32), FLAME, verts=5), fp)
put(cone('Flame', .14, .0, .4, (x + .1, .08, .26), EMBER, verts=5, rot=(0, 0, .6)), fp)
for k in range(3):   # tripod and pot
    a = k / 3 * math.tau + .5
    put(turned('Tripod', (x + math.cos(a) * .85, math.sin(a) * .85, 0), (x, 0, 1.35), [(0, .025), (1, .02)], LOGD, seg=4, smooth=False), fp)
put(turned('PotChain', (x, 0, 1.33), (x, 0, .95), [(0, .008), (1, .008)], IRON, seg=4, smooth=False), fp)
put(turned('Pot', (x, 0, .7), (x, 0, .95), [(0, .12), (.4, .17), (1, .15)], IRON, seg=10, smooth=False), fp)
for a in (math.radians(25), math.radians(155)):   # log benches on two stumps each, facing the fire
    cxb, cyb = x + math.cos(a) * 1.85, math.sin(a) * 1.85; tx, ty = -math.sin(a), math.cos(a)
    for sgn in (-1, 1):
        put(turned('Stump', (cxb + tx * sgn * .55, cyb + ty * sgn * .55, -.05), (cxb + tx * sgn * .55, cyb + ty * sgn * .55, .3), [(0, .13), (1, .12)], LOGD, seg=7, smooth=False), fp)
    put(turned('BenchLog', (cxb - tx * .85, cyb - ty * .85, .4), (cxb + tx * .85, cyb + ty * .85, .4), [(0, .14), (1, .13)], LOG, seg=7, smooth=False), fp)
    put(turned('BenchSnow', (cxb - tx * .8, cyb - ty * .8, .52), (cxb - tx * .35, cyb - ty * .35, .52), [(0, .05), (.5, .07), (1, .04)], SNOW, seg=5, smooth=False), fp)
put(turned('Stump', (x, -1.9, -.05), (x, -1.9, .42), [(0, .2), (1, .19)], LOGD, seg=8, smooth=False), fp)
put(cone('StumpTop', .19, .19, .02, (x, -1.9, .43), LOGE, verts=8), fp)
put(capsnow(.16, (x + .05, -1.85, .46)), fp)

# a lantern post for the village lane and the dock path
x = 104
lt = item('Road_lantern', x)
put(box('Post', (.12, .12, 1.95), (x, 0, .9), LOGD, bevel=.015), lt)
put(box('PostCap', (.18, .18, .05), (x, 0, 1.9), LOGD), lt)
put(capsnow(.13, (x, 0, 1.95)), lt)
put(box('Arm', (.06, .5, .06), (x, -.22, 1.78), LOGD), lt)
put(box('Brace', (.04, .3, .04), (x, -.12, 1.64), LOGD, rot=(math.radians(45), 0, 0)), lt)
put(turned('ArmSnow', (x, -.05, 1.83), (x, -.45, 1.83), [(0, .02), (1, .025)], SNOW, seg=4, smooth=False), lt)
put(box('LampGlass', (.16, .16, .22), (x, -.42, 1.5), FLAME), lt)
put(cone('LampCap', .15, .02, .1, (x, -.42, 1.66), IRON, verts=4, rot=(0, 0, math.radians(45))), lt)
put(box('LampBase', (.19, .19, .03), (x, -.42, 1.38), IRON), lt)
put(ico('PostDrift', .3, (x, 0, 0), SNOWS, scale=(1.3, 1.1, .4), sub=1), lt)

# a split-rail fence section, 4 m along x: three posts, two rails sagging a little, snow on the rails and caps, a drift on its foot
x = 112
fe = item('Road_fence', x); fer = random.Random(10)
for k, px in enumerate((-2, 0, 2)):
    h = 1.05 + fer.uniform(-.08, .08)
    put(turned('FencePost', (x + px, 0, -.3), (x + px + fer.uniform(-.03, .03), fer.uniform(-.03, .03), h), [(0, .08), (1, .065)], LOGD, seg=6, smooth=False), fe)
    put(capsnow(.09, (x + px, 0, h + .04)), fe)
for z0 in (.45, .85):
    for a, b in ((-2, 0), (0, 2)):
        pts = [(x + a + (b - a) * t, .07, z0 - .05 * math.sin(math.pi * t)) for t in (0, .5, 1)]
        put(tube('Rail', pts, .045, LOG, seg=5), fe)
        if z0 > .5: put(tube('RailSnow', [(p[0], p[1], p[2] + .055) for p in pts], .035, SNOW, seg=4), fe)
put(ico('FenceDrift', .55, (x - .3, .25, -.05), SNOWS, scale=(3.4, 1.0, .5), sub=1), fe)

# barrels and crates stacked against a wall
x = 120
br = item('Road_barrels', x)
for k, (bx, by) in enumerate(((-.35, 0), (.35, .1))):
    put(turned('Barrel', (x + bx, by, 0), (x + bx, by, .85), [(0, .24), (.5, .29), (1, .24)], LOG if k else LOGD, seg=10, smooth=False), br)
    for hz in (.12, .73): put(torus('Hoop', .265, .018, (x + bx, by, hz), IRON, seg=10, ring=4), br)
    put(ico('BarrelSnow', .23, (x + bx, by, .87), SNOW, scale=(1, 1, .3), sub=1), br)
put(box('Crate', (.6, .55, .5), (x + .1, -.65, .25), LOGE, rot=(0, 0, .15), bevel=.02), br)
put(box('Crate', (.5, .45, .42), (x + .15, -.6, .71), LOG, rot=(0, 0, -.2), bevel=.02), br)
put(plump('CrateSnow', (.46, .4, .07), (x + .15, -.6, .95), SNOW, crown=.03, bevel=.02, rot=(0, 0, -.2)), br)
for k in range(4): put(box('Slat', (.62, .02, .03), (x + .1, -.93, .1 + k * .12), LOGD, rot=(0, 0, .15)), br)
put(ico('BarrelDrift', .4, (x - .2, -.3, 0), SNOWS, scale=(2.0, 1.4, .35), sub=1), br)

# a fingerpost where the lane forks: two arrow boards and a third pointing back, snow on their tops
x = 128
sp = item('Road_signpost', x)
put(box('SignPost', (.11, .11, 2.1), (x, 0, .95), LOGD, bevel=.015), sp)
put(capsnow(.11, (x, 0, 2.02)), sp)
for k, (z0, yaw, ln) in enumerate(((1.7, .5, .9), (1.4, -2.3, .8), (1.12, 1.6, .7))):
    arrow = [(0, -.1), (ln - .15, -.1), (ln, 0), (ln - .15, .1), (0, .1)]
    put(prism('Board', arrow, .04, LOG if k != 1 else LOGE, (x, 0, z0), (0, 0, yaw)), sp)
    put(turned('BoardSnow', (x + math.cos(yaw) * .05, math.sin(yaw) * .05, z0 + .12), (x + math.cos(yaw) * (ln - .2), math.sin(yaw) * (ln - .2), z0 + .12), [(0, .02), (.5, .03), (1, .02)], SNOW, seg=4, smooth=False), sp)
put(ico('PostDrift', .35, (x, 0, 0), SNOWS, scale=(1.4, 1.2, .45), sub=1), sp)

# a fallen spruce trunk on the shore: root flare at one end, broken branch stubs, a ridge of snow on top
x = 136
dl = item('Road_driftlog', x); dr_ = random.Random(11)
put(turned('Trunk', (x - 2.4, 0, .22), (x + 2.2, .2, .14), [(0, .3), (.15, .22), (1, .13)], LOGD, seg=8, smooth=False), dl)
for k in range(5):   # root stubs
    a = k / 5 * math.tau
    put(turned('Root', (x - 2.4, 0, .22), (x - 2.75, math.cos(a) * .45, .22 + math.sin(a) * .4), [(0, .1), (1, .03)], LOGD, seg=5, smooth=False), dl)
for k in range(5):
    t = .25 + k * .15; px = x - 2.4 + 4.6 * t; side = 1 if k % 2 else -1
    put(turned('Stub', (px, .1 * t, .2), (px + .15, side * .45, .3 + dr_.uniform(0, .25)), [(0, .04), (1, .015)], TWIG, seg=4, smooth=False), dl)
put(turned('LogSnow', (x - 2.2, .0, .45), (x + 2.0, .2, .28), [(0, .1), (.4, .16), (1, .08)], SNOW, seg=6, smooth=False), dl)
put(ico('LogDrift', .5, (x - .4, -.3, .02), SNOWS, scale=(3.0, 1.0, .45), sub=1), dl)

# a woodshed: open front, plank back and sides, a lean-to roof, full of split logs; a chopping block with the axe left in it
x = 146
ws = item('Road_shed', x)
SW_, SD_, SF, SB = 2.4, 1.4, 1.9, 1.5
for sx in (-1, 1):
    for sy, hh in ((-1, SF), (1, SB)):
        put(turned('ShedPost', (x + sx * SW_ / 2, sy * SD_ / 2, -.1), (x + sx * SW_ / 2, sy * SD_ / 2, hh), [(0, .07), (1, .065)], LOGD, seg=6, smooth=False), ws)
for k in range(12):
    put(box('BackBoard', (.2, .05, SB), (x - SW_ / 2 + .1 + k * .2, SD_ / 2 + .04, SB / 2), LOG if k % 3 else LOGD), ws)
for k in range(7):
    by = -SD_ / 2 + .1 + k * .2; hh = SF + (SB - SF) * (by + SD_ / 2) / SD_
    for sx in (-1, 1): put(box('SideBoard', (.05, .19, hh), (x + sx * (SW_ / 2 + .04), by, hh / 2), LOG if (k + sx) % 3 else LOGD), ws)
sl = math.atan2(SF - SB, SD_)
put(box('ShedRoof', (SW_ + .4, SD_ / math.cos(sl) + .45, .07), (x, -.1, (SF + SB) / 2 + .05), ROOF, rot=(sl, 0, 0), bevel=.01), ws)
put(plump('ShedRoofSnow', (SW_ + .3, SD_ / math.cos(sl) + .35, .13), (x, -.1, (SF + SB) / 2 + .15), SNOW, crown=.05, bevel=.05, rot=(sl, 0, 0)), ws)
for row in range(7):
    for k in range(11):
        px = x - SW_ / 2 + .2 + k * .2 + (row % 2) * .09
        if px > x + SW_ / 2 - .15: continue
        put(turned('Split', (px, -SD_ / 2 + .2, .1 + row * .17), (px, SD_ / 2 - .05, .1 + row * .17), [(0, .08), (1, .08)], LOG if (k + row) % 3 else LOGD, seg=5, smooth=False), ws)
        put(turned('SplitEnd', (px, -SD_ / 2 + .19, .1 + row * .17), (px, -SD_ / 2 + .2, .1 + row * .17), [(0, .072), (1, .072)], LOGE, seg=5, smooth=False), ws)
put(turned('Block', (x - .9, -1.5, -.05), (x - .9, -1.5, .45), [(0, .24), (1, .22)], LOGD, seg=8, smooth=False), ws)
put(cone('BlockTop', .22, .22, .02, (x - .9, -1.5, .46), LOGE, verts=8), ws)
put(turned('AxeHandle', (x - .85, -1.5, .5), (x - .55, -1.7, .95), [(0, .025), (1, .022)], LOG, seg=4, smooth=False), ws)
put(box('AxeHead', (.16, .04, .1), (x - .88, -1.48, .5), IRON, rot=(0, .5, -.6)), ws)
for k in range(3): put(turned('Chunk', (x - .4 + k * .25, -1.8 - k * .1, .06), (x - .2 + k * .25, -1.95 - k * .1, .1), [(0, .07), (1, .07)], LOG, seg=5, smooth=False), ws)
put(ico('ShedDrift', .5, (x + .9, -.9, .0), SNOWS, scale=(1.4, 1.0, .4), sub=1), ws)

# an outhouse behind the cabins: plank box, a moon cut in the door, a snow cap, a path trodden to it (build_road.py)
x = 154
oh = item('Road_outhouse', x)
OW, OD = 1.15, 1.15
for k in range(6):
    for sy, hh in ((-1, 2.1), (1, 1.9)):
        put(box('Board', (.19, .05, hh), (x - OW / 2 + .1 + k * .19, sy * OD / 2, hh / 2), LOG if (k + (sy > 0)) % 3 else LOGD), oh)
    for sx in (-1, 1):
        by = -OD / 2 + .1 + k * .19; hh = 2.1 - .2 * (by + OD / 2) / OD
        put(box('Board', (.05, .19, hh), (x + sx * OW / 2, by, hh / 2), LOG if (k + (sx > 0)) % 3 else LOGD), oh)
put(box('Door', (.75, .04, 1.75), (x, -OD / 2 - .04, .92), DOOR, bevel=.01), oh)
put(prism('Moon', [(math.cos(a) * .09, math.sin(a) * .09) for a in [k * .5 - 1.2 for k in range(7)]] + [(math.cos(a) * .06 + .03, math.sin(a) * .06) for a in [1.2 - k * .4 for k in range(7)]], .02, CHAR, (x, -OD / 2 - .065, 1.55)), oh)
ol = math.atan2(.2, OD)
put(box('OhRoof', (OW + .3, OD + .35, .06), (x, 0, 2.05), ROOF, rot=(ol, 0, 0), bevel=.01), oh)
put(plump('OhSnow', (OW + .2, OD + .25, .14), (x, 0, 2.15), SNOW, crown=.05, bevel=.05, rot=(ol, 0, 0)), oh)
put(ico('OhDrift', .45, (x + .5, .4, 0), SNOWS, scale=(1.2, 1.4, .45), sub=1), oh)

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'MATERIAL'; shd.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 420
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for rt in roots:
        k, tz = {'Road_snowman': (.9, .8), 'Road_shrine': (.9, 1.1), 'Road_bench': (.8, .4), 'Road_outcropA': (2.2, .8), 'Road_outcropB': (2.2, 1.4), 'Road_outcropC': (1.6, .3)}.get(rt.name, (3.2, 1.8))
        for tag, off in (('', Vector((1.4 * k, -2.6 * k, tz + .6 * k))), ('_back', Vector((-1.8 * k, 2.4 * k, tz + .9 * k)))):
            cam.location = rt.location + off; cam.rotation_euler = (rt.location + Vector((0, 0, tz)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
            sc.render.filepath = os.path.join(PREVIEW, rt.name + tag + '.png'); bpy.ops.render.render(write_still=True)

for rt in roots:   # one mesh per prop (several materials): one collider in the game, not one per stone and button
    parts = [c for c in rt.children_recursive if c.type == 'MESH']
    for c in parts:
        mw = c.matrix_world.copy(); c.parent = None; c.matrix_world = mw
    j = join(parts, rt.name + '_mesh'); parent_keep(j, rt)
for rt in roots: rt.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'roadside.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('ROADSIDE_OK', len(roots))
